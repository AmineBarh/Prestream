//
//  MixedAudioSource.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import AVFoundation
import Observation

/// Your microphone and everything your Mac plays, mixed into one stream.
/// macOS runs only one speech recognizer per app at a time (two knock each
/// other out), so Prestream listens to one mix: your reading, the question
/// and your "okay" all land in the same transcript.
@Observable
final class MixedAudioSource: AudioSource {
    /// Why the call audio can't be heard, if it can't. Your mic still works.
    private(set) var callAudioProblem: String?

    @ObservationIgnored var onInterrupted: (() -> Void)?
    @ObservationIgnored private let microphone = MicrophoneSource()
    @ObservationIgnored private let system = SystemAudioSource()
    @ObservationIgnored private let mixer = AudioMixer()

    init() {
        microphone.onInterrupted = { [weak self] in self?.onInterrupted?() }
    }

    func requestAccess() async -> String? {
        await microphone.requestAccess()
    }

    func start(sink: @escaping AudioSink) throws {
        mixer.reset(output: sink)
        // Call audio first: creating its capture device changes the device
        // list, which would otherwise restart the microphone.
        do {
            try system.start(sink: mixer.callSink)
            callAudioProblem = nil
        } catch {
            callAudioProblem = error.localizedDescription
        }
        do {
            try microphone.start(sink: mixer.microphoneSink)
        } catch {
            system.stop()
            throw error
        }
    }

    /// When someone last spoke in the call (Zoom, Teams, Meet…), and for how
    /// long in total, measured from the call audio alone, never your mic.
    var callSpeech: CallSpeech { mixer.callSpeech }

    func stop() {
        microphone.stop()
        system.stop()
        mixer.reset(output: nil)
    }
}

struct CallSpeech: Sendable {
    /// When the call audio last had someone speaking.
    var lastHeard: Date?
    /// Seconds of speech in the call audio since the session started.
    var total: TimeInterval = 0
}

/// Sums the two streams at 16 kHz mono. The microphone sets the pace: each
/// mic buffer takes the same number of call samples (silence if none came).
nonisolated private final class AudioMixer: @unchecked Sendable {
    private let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000,
                                       channels: 1, interleaved: false)!
    private let lock = NSLock()
    private var output: AudioSink?
    private var callSamples: [Float] = []
    private var micConverter: AVAudioConverter?
    private var callConverter: AVAudioConverter?
    private var speech = CallSpeech()

    /// Call audio is digital: silence is near zero, so a low level is speech.
    private let speechLevel: Float = 0.008

    /// Half a second of call audio waiting for the mic, at most.
    private let maxBacklog = 8_000

    func reset(output: AudioSink?) {
        lock.withLock {
            self.output = output
            callSamples.removeAll()
            speech = CallSpeech()
            micConverter = nil
            callConverter = nil
        }
    }

    var callSpeech: CallSpeech { lock.withLock { speech } }

    var microphoneSink: AudioSink { { [self] buffer in mixMicrophone(buffer) } }
    var callSink: AudioSink { { [self] buffer in addCall(buffer) } }

    private func addCall(_ buffer: AVAudioPCMBuffer) {
        lock.withLock {
            let samples = Self.resample(buffer, to: format, using: &callConverter)
            if !samples.isEmpty {
                let level = (samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)).squareRoot()
                if level > speechLevel {
                    speech.lastHeard = .now
                    speech.total += Double(samples.count) / format.sampleRate
                }
            }
            callSamples += samples
            if callSamples.count > maxBacklog {
                callSamples.removeFirst(callSamples.count - maxBacklog)
            }
        }
    }

    private func mixMicrophone(_ buffer: AVAudioPCMBuffer) {
        let (mixed, output): ([Float], AudioSink?) = lock.withLock {
            var samples = Self.resample(buffer, to: format, using: &micConverter)
            let taken = min(samples.count, callSamples.count)
            for index in 0..<taken {
                samples[index] = max(-1, min(1, samples[index] + callSamples[index]))
            }
            callSamples.removeFirst(taken)
            return (samples, self.output)
        }
        guard let output, !mixed.isEmpty,
              let result = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(mixed.count)),
              let channel = result.floatChannelData?[0] else { return }
        result.frameLength = AVAudioFrameCount(mixed.count)
        mixed.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: mixed.count) }
        output(result)
    }

    private static func resample(_ buffer: AVAudioPCMBuffer, to format: AVAudioFormat,
                                 using converter: inout AVAudioConverter?) -> [Float] {
        if converter?.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: format)
            converter?.downmix = true
        }
        guard let converter, buffer.frameLength > 0 else { return [] }
        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let converted = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return [] }

        nonisolated(unsafe) let input = buffer
        nonisolated(unsafe) var supplied = false
        var error: NSError?
        converter.convert(to: converted, error: &error) { _, status in
            if supplied {
                status.pointee = .noDataNow
                return nil
            }
            supplied = true
            status.pointee = .haveData
            return input
        }
        guard error == nil, let channel = converted.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: channel, count: Int(converted.frameLength)))
    }
}
