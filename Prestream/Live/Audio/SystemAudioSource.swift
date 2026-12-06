//
//  SystemAudioSource.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import AVFoundation
import CoreAudio

/// Everything your Mac plays: the other people in Zoom, Teams, Meet or any
/// other app. Uses a Core Audio tap, so macOS asks once for "System Audio
/// Recording" permission instead of screen recording.
final class SystemAudioSource: AudioSource {
    var onInterrupted: (() -> Void)?

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "dev.prestream.system-audio", qos: .userInitiated)

    /// macOS asks the first time capture starts; there's nothing to ask upfront.
    func requestAccess() async -> String? { nil }

    func start(sink: @escaping AudioSink) throws {
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.name = "Prestream call audio"
        description.isPrivate = true
        description.muteBehavior = .unmuted

        do {
            try check(AudioHardwareCreateProcessTap(description, &tapID), "Couldn't listen to your Mac's audio")

            var streamFormat = try Self.property(of: tapID, kAudioTapPropertyFormat, initial: AudioStreamBasicDescription())
            guard let format = AVAudioFormat(streamDescription: &streamFormat),
                  let converter = MonoConverter(input: format, sink: sink) else {
                throw AudioSourceError("Your Mac's audio format isn't supported.")
            }

            let output = try Self.property(of: AudioObjectID(kAudioObjectSystemObject),
                                           kAudioHardwarePropertyDefaultOutputDevice,
                                           initial: AudioObjectID(kAudioObjectUnknown))
            let outputUID = try Self.property(of: output, kAudioDevicePropertyDeviceUID, initial: "" as CFString) as String

            let configuration: [String: Any] = [
                kAudioAggregateDeviceNameKey: "Prestream Call Audio",
                kAudioAggregateDeviceUIDKey: UUID().uuidString,
                kAudioAggregateDeviceMainSubDeviceKey: outputUID,
                kAudioAggregateDeviceIsPrivateKey: true,
                kAudioAggregateDeviceIsStackedKey: false,
                kAudioAggregateDeviceTapAutoStartKey: true,
                kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
                kAudioAggregateDeviceTapListKey: [[
                    kAudioSubTapDriftCompensationKey: true,
                    kAudioSubTapUIDKey: description.uuid.uuidString,
                ]],
            ]
            try check(AudioHardwareCreateAggregateDevice(configuration as CFDictionary, &aggregateID),
                      "Couldn't set up call audio capture")
            try check(AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, queue, Self.ioBlock(converter)),
                      "Couldn't read call audio")
            try check(AudioDeviceStart(aggregateID, procID), "Couldn't start call audio capture")
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        if aggregateID != kAudioObjectUnknown {
            if let procID {
                AudioDeviceStop(aggregateID, procID)
                AudioDeviceDestroyIOProcID(aggregateID, procID)
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
        }
        procID = nil
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
    }

    private func check(_ status: OSStatus, _ message: String) throws {
        guard status == noErr else { throw AudioSourceError("\(message) (error \(status)).") }
    }

    private static func property<Value>(
        of object: AudioObjectID, _ selector: AudioObjectPropertySelector, initial: Value
    ) throws -> Value {
        var address = AudioObjectPropertyAddress(mSelector: selector,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var value = initial
        var size = UInt32(MemoryLayout<Value>.size)
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0)
        }
        guard status == noErr else { throw AudioSourceError("Couldn't read your audio devices (error \(status)).") }
        return value
    }

    /// Made off the main actor: Core Audio calls it on `queue`.
    nonisolated private static func ioBlock(_ converter: MonoConverter) -> AudioDeviceIOBlock {
        { _, input, _, _, _ in converter.process(input) }
    }
}

/// Copies each tap buffer into a mono buffer the speech recognizer can keep.
nonisolated private final class MonoConverter: @unchecked Sendable {
    private let input: AVAudioFormat
    private let output: AVAudioFormat
    private let converter: AVAudioConverter
    private let sink: AudioSink

    init?(input: AVAudioFormat, sink: @escaping AudioSink) {
        guard let output = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: input.sampleRate,
                                         channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: input, to: output) else { return nil }
        converter.downmix = true
        self.input = input
        self.output = output
        self.converter = converter
        self.sink = sink
    }

    func process(_ list: UnsafePointer<AudioBufferList>) {
        guard let source = AVAudioPCMBuffer(pcmFormat: input, bufferListNoCopy: list, deallocator: nil),
              source.frameLength > 0,
              let mono = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: source.frameLength) else { return }
        do {
            try converter.convert(to: mono, from: source)
            sink(mono)
        } catch {
            return
        }
    }
}
