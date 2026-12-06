//
//  AudioSource.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import AVFoundation

/// Receives mono audio buffers on a background queue.
typealias AudioSink = @Sendable (AVAudioPCMBuffer) -> Void

/// Somewhere live audio comes from: your microphone, or what your Mac plays.
protocol AudioSource: AnyObject {
    /// Asks for permission. Returns a message to show when it's denied.
    func requestAccess() async -> String?
    /// Starts sending mono buffers to `sink`.
    func start(sink: @escaping AudioSink) throws
    func stop()
    /// Called when the device changes and capture has to start over.
    var onInterrupted: (() -> Void)? { get set }
}

struct AudioSourceError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
