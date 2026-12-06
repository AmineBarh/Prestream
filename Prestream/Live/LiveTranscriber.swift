//
//  LiveTranscriber.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//
//  Restart handling adapted from Textream's SpeechRecognizer
//  (MIT License, Copyright (c) 2026 Fatih Kadir Akin).
//

import AVFoundation
import Observation
import Speech
import os

/// Turns live audio (your mic or the call) into text as it's spoken.
/// Recognition runs on this Mac when the language supports it, so nothing
/// leaves it.
///
/// Apple's recognizer ends a task about once a minute; each task is a
/// "segment", and a new one starts right away while audio keeps flowing.
@Observable
final class LiveTranscriber {
    enum State: Equatable {
        case off, starting, listening
        case failed(String)
    }

    private(set) var state: State = .off {
        didSet { if state != oldValue { log.info("\(self.name, privacy: .public): \(String(describing: self.state), privacy: .public)") } }
    }

    /// Called with the whole transcript of a segment each time it changes.
    @ObservationIgnored var onTranscript: ((_ transcript: String, _ segment: Int) -> Void)?
    /// Words to help the recognizer with names and rare words.
    @ObservationIgnored var hints: [String] = []
    @ObservationIgnored private(set) var segment = 0
    @ObservationIgnored private(set) var lastTranscript = ""

    @ObservationIgnored private let source: any AudioSource
    @ObservationIgnored private let name: String
    @ObservationIgnored private let log = Logger(subsystem: "dev.prestream.app", category: "speech")
    @ObservationIgnored private var recognizer: SFSpeechRecognizer?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private let requests = RequestBox()
    @ObservationIgnored private var taskID = 0
    @ObservationIgnored private var retries = 0
    @ObservationIgnored private var taskStarted = Date.distantPast
    @ObservationIgnored private var quickEnds = 0

    init(source: any AudioSource, name: String) {
        self.source = source
        self.name = name
        source.onInterrupted = { [weak self] in self?.restartAudio() }
    }

    var isActive: Bool { state == .starting || state == .listening }

    /// Where the transcript stands now, to tell later words apart.
    var mark: (segment: Int, words: Int) {
        (segment, lastTranscript.split(whereSeparator: \.isWhitespace).count)
    }

    func start(locale: Locale) async {
        guard !isActive else { return }
        state = .starting
        if let message = await source.requestAccess() {
            return fail(message)
        }
        guard await Self.requestSpeechAccess() == .authorized else {
            return fail("Allow Speech Recognition for Prestream in System Settings › Privacy & Security.")
        }
        guard state == .starting else { return } // stopped while asking
        guard let recognizer = SFSpeechRecognizer(locale: locale) else {
            return fail("Speech recognition doesn't support \(Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier).")
        }
        self.recognizer = recognizer
        startAudio()
    }

    func stop() {
        taskID &+= 1
        task?.cancel()
        task = nil
        requests.set(nil)
        source.stop()
        recognizer = nil
        retries = 0
        state = .off
    }

    private func startAudio() {
        do {
            try source.start(sink: requests.appender)
            startTask()
        } catch {
            log.error("\(self.name, privacy: .public): audio failed: \(error.localizedDescription, privacy: .public)")
            retries += 1
            guard retries <= 3 else { return fail(error.localizedDescription) }
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                guard state == .starting else { return }
                startAudio()
            }
        }
    }

    private func restartAudio() {
        guard isActive else { return }
        log.info("\(self.name, privacy: .public): audio device changed, restarting")
        source.stop()
        state = .starting
        startAudio()
    }

    private func startTask() {
        guard let recognizer else { return }
        task?.cancel()
        taskID &+= 1
        segment += 1
        lastTranscript = ""
        taskStarted = .now

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.addsPunctuation = false
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        let rareWords = Set(hints.map(WordAligner.normalize).filter { $0.count >= 5 })
        request.contextualStrings = Array(rareWords.prefix(80))
        requests.set(request)

        task = recognizer.recognitionTask(with: request,
                                          resultHandler: Self.resultHandler(for: self, taskID: taskID))
        state = .listening
    }

    private func handle(transcript: String?, isFinal: Bool, errorCode: Int?, taskID: Int) {
        guard taskID == self.taskID, isActive else { return }
        if let errorCode { log.info("\(self.name, privacy: .public): recognition error \(errorCode)") }
        if isFinal { log.info("\(self.name, privacy: .public): segment \(self.segment) final") }
        if let transcript {
            // After a pause the recognizer starts a fresh transcript in the same
            // task. Treat that as a new segment so earlier words aren't lost.
            if Self.startsNewUtterance(transcript, after: lastTranscript) { segment += 1 }
            log.debug("\(self.name, privacy: .public) [\(self.segment)]: \(transcript.split(separator: " ").suffix(6).joined(separator: " "), privacy: .public)")
            retries = 0
            lastTranscript = transcript
            onTranscript?(transcript, segment)
        }
        if isFinal || errorCode == 1110 || errorCode == 216 {
            // The task ended normally (silence or the one-minute limit). If it
            // keeps ending right away, wait a little instead of spinning.
            quickEnds = Date.now.timeIntervalSince(taskStarted) < 1 ? quickEnds + 1 : 0
            guard quickEnds > 2 else { return startTask() }
            let currentTask = taskID
            Task {
                try? await Task.sleep(for: .milliseconds(min(quickEnds * 200, 2_000)))
                guard currentTask == self.taskID, isActive else { return }
                startTask()
            }
        } else if errorCode != nil {
            retries += 1
            if retries <= 3 {
                startTask()
            } else {
                stop()
                fail("Speech recognition stopped working. Stop and start the session to try again.")
            }
        }
    }

    private func fail(_ message: String) {
        state = .failed(message)
    }

    /// True when `transcript` isn't a revision of `previous` but new speech:
    /// its first word is unrelated to the previous first word.
    nonisolated static func startsNewUtterance(_ transcript: String, after previous: String) -> Bool {
        guard let old = WordAligner.words(in: previous).first(where: { !$0.isEmpty }),
              let new = WordAligner.words(in: transcript).first(where: { !$0.isEmpty }) else { return false }
        return !(old.hasPrefix(new) || new.hasPrefix(old) || WordAligner.isMatch(old, new))
    }

    // MARK: - Off the main actor

    nonisolated private static func resultHandler(
        for transcriber: LiveTranscriber, taskID: Int
    ) -> @Sendable (SFSpeechRecognitionResult?, (any Error)?) -> Void {
        { [weak transcriber] result, error in
            let transcript = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let code = (error as NSError?)?.code
            Task { @MainActor in
                transcriber?.handle(transcript: transcript, isFinal: isFinal, errorCode: code, taskID: taskID)
            }
        }
    }

    nonisolated private static func requestSpeechAccess() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
    }
}

/// The current recognition request, shared with the audio thread.
nonisolated private final class RequestBox: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    var appender: AudioSink {
        { [self] buffer in lock.withLock { request?.append(buffer) } }
    }

    func set(_ newRequest: SFSpeechAudioBufferRecognitionRequest?) {
        lock.withLock {
            request?.endAudio()
            request = newRequest
        }
    }
}
