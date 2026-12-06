//
//  MicrophoneSource.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//
//  Adapted from Textream's SpeechRecognizer
//  (MIT License, Copyright (c) 2026 Fatih Kadir Akin).
//

import AVFoundation

/// Your voice, from the selected microphone.
final class MicrophoneSource: AudioSource {
    var onInterrupted: (() -> Void)?

    private var engine: AVAudioEngine?
    private var observer: NSObjectProtocol?

    func requestAccess() async -> String? {
        await AVCaptureDevice.requestAccess(for: .audio)
            ? nil
            : "Prestream can't hear you. Allow the microphone in System Settings › Privacy & Security."
    }

    func start(sink: @escaping AudioSink) throws {
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let hardware = input.outputFormat(forBus: 0)
        guard hardware.sampleRate > 0, hardware.channelCount > 0,
              let format = Self.monoFormat(for: hardware) else {
            throw AudioSourceError("No microphone input is available.")
        }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: AVAudioFrameCount(max(1024, format.sampleRate / 40)),
                         format: format, block: Self.tapBlock(sink))
        do {
            engine.prepare()
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw AudioSourceError("The microphone couldn't start: \(error.localizedDescription)")
        }
        self.engine = engine
        // Another mic plugged in or picked: start over with its format.
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.onInterrupted?() }
        }
    }

    func stop() {
        if let engine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        engine = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }

    /// Made off the main actor: the tap runs on the audio thread.
    nonisolated private static func tapBlock(_ sink: @escaping AudioSink) -> AVAudioNodeTapBlock {
        { buffer, _ in sink(buffer) }
    }

    /// A tap must keep the hardware sample rate, so only the channel count changes.
    nonisolated private static func monoFormat(for hardware: AVAudioFormat) -> AVAudioFormat? {
        guard hardware.channelCount > 1 else { return hardware }
        return AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: hardware.sampleRate,
                             channels: 1, interleaved: false)
    }
}
