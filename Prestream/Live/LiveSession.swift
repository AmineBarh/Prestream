//
//  LiveSession.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import Foundation
import Observation

private let defaults = UserDefaults.standard

/// The live interview session: you read your intro, the others ask, and once
/// they're done (silence, a hand on your face, a word or ⌘K) a local model
/// (Ollama) writes your answer from your documents and the interview so far.
/// Reading follows your voice; questions come from the call audio and your mic.
@Observable
final class LiveSession {
    private(set) var phase: LivePhase = .idle
    /// The text being read (your intro or an answer).
    private(set) var script = ""
    private(set) var words: [String] = []
    private(set) var readWordCount = 0
    /// Changes each time a new text starts (not when an answer grows).
    private(set) var scriptID = 0
    /// Why the last answer couldn't be written.
    private(set) var answerError: String?
    /// What was said since you finished reading.
    private(set) var question = ""
    private(set) var isPaused = false

    var introText = defaults.string(forKey: "introText") ?? LiveSession.sampleIntro {
        didSet { defaults.set(introText, forKey: "introText") }
    }
    var endPhrase = defaults.string(forKey: "endPhrase") ?? "okay" {
        didSet { defaults.set(endPhrase, forKey: "endPhrase") }
    }

    // MARK: Sending the question

    /// How the question gets sent (⌘K always works too).
    enum SendMethod: String, CaseIterable, Identifiable {
        /// Once the interviewer spoke and then everyone was quiet.
        case silence
        /// When you hold a hand on your face (camera).
        case gesture
        /// When you say the end phrase.
        case word
        var id: Self { self }
    }

    var sendMethod = SendMethod(rawValue: defaults.string(forKey: "sendMethod") ?? "") ?? .silence {
        didSet {
            defaults.set(sendMethod.rawValue, forKey: "sendMethod")
            guard isRunning, sendMethod != oldValue else { return }
            if sendsOnGesture { Task { await faceTouch.start() } } else { faceTouch.stop() }
            if phase == .listening, collector != nil { startCollecting() } // pick up the word or drop it
        }
    }
    var sendsOnSilence: Bool { sendMethod == .silence }
    var sendsOnGesture: Bool { sendMethod == .gesture }
    var sendsOnWord: Bool { sendMethod == .word }
    /// Seconds of quiet before sending.
    var silenceDelay = defaults.object(forKey: "silenceDelay") as? Double ?? 1.5 {
        didSet { defaults.set(silenceDelay, forKey: "silenceDelay") }
    }
    /// The hint under the question in the notch.
    var sendHint: String {
        switch sendMethod {
        case .silence: "Sends when everyone is quiet"
        case .gesture: "Touch your face to send"
        case .word: "Say \u{201C}\(endPhrase)\u{201D} to send"
        }
    }
    /// Move the highlight as you speak instead of at a fixed pace.
    var followsVoice = defaults.object(forKey: "followsVoice") as? Bool ?? true {
        didSet {
            defaults.set(followsVoice, forKey: "followsVoice")
            if !followsVoice { aligner = nil }
        }
    }
    /// The language spoken, for speech recognition and answers.
    var speechLanguage = defaults.string(forKey: "speechLanguage") ?? "en-US" {
        didSet {
            defaults.set(speechLanguage, forKey: "speechLanguage")
            if speechLanguage != oldValue, isRunning { restartListeners() }
        }
    }

    // MARK: Answers

    /// Your first name, so answers are written as you.
    var yourName = defaults.string(forKey: "yourName") ?? "" {
        didSet { defaults.set(yourName, forKey: "yourName") }
    }
    /// The Ollama model that writes your answers.
    var answerModel = defaults.string(forKey: "answerModel") ?? "qwen3:8b" {
        didSet { defaults.set(answerModel, forKey: "answerModel") }
    }
    /// Your CV, cover letter and notes.
    var documents: [URL] = LiveSession.savedDocuments() {
        didSet { defaults.set(documents.map(\.path), forKey: "documents") }
    }
    /// The job you're interviewing for: files (a PDF of the offer) and/or pasted text.
    var jobFiles: [URL] = (defaults.stringArray(forKey: "jobFiles") ?? []).map { URL(fileURLWithPath: $0) } {
        didSet { defaults.set(jobFiles.map(\.path), forKey: "jobFiles") }
    }
    var jobText = defaults.string(forKey: "jobText") ?? "" {
        didSet { defaults.set(jobText, forKey: "jobText") }
    }
    /// Models installed in Ollama, or nil when Ollama isn't running.
    private(set) var availableModels: [String]?

    /// Your mic and the call, mixed: what you read, the question and your "okay".
    let audio = MixedAudioSource()
    let listener: LiveTranscriber
    let faceTouch = FaceTouchDetector()
    /// Questions and answers of this interview, kept until you start a fresh one.
    let memory = InterviewMemory()

    private var task: Task<Void, Never>?
    private var answerTask: Task<Void, Never>?
    private var answerIsStreaming = false
    private var documentText = ""
    private var jobDescription = ""
    /// When the question last changed, and the call's speech total when
    /// listening began and when the question was sent.
    private var lastQuestionChange = Date.now
    private var callSpeechAtListen: TimeInterval = 0
    private var callSpeechAtSend: TimeInterval = 0
    private let ollama = OllamaClient()
    private var questionSent = false
    private var aligner: WordAligner?
    private var collector: QuestionCollector?
    private var lastProgress = Date.now

    init() {
        listener = LiveTranscriber(source: audio, name: "audio")
        listener.onTranscript = { [weak self] transcript, segment in
            self?.heard(transcript, segment: segment)
        }
        faceTouch.onTouch = { [weak self] in self?.sendQuestion() }
    }

    var isRunning: Bool { phase != .idle }
    var isReading: Bool { phase == .intro || phase == .answer }
    var progress: Double { words.isEmpty ? 0 : Double(readWordCount) / Double(words.count) }

    // MARK: - Controls

    func start() {
        stop()
        listener.hints = Self.splitWords(introText)
        documentText = DocumentReader.text(of: Self.cvFirst(documents))
        jobDescription = Self.jobDescription(files: jobFiles, text: jobText)
        warmUpModel()
        phase = .intro
        startListeners()
        if sendsOnGesture { Task { await faceTouch.start() } }
        task = Task { await run() }
    }

    func stop() {
        task?.cancel()
        task = nil
        answerTask?.cancel()
        answerTask = nil
        answerIsStreaming = false
        answerError = nil
        listener.stop()
        faceTouch.stop()
        aligner = nil
        collector = nil
        phase = .idle
        setScript("")
        question = ""
        isPaused = false
    }

    /// Sends what was heard to the model (⌘K, the gesture or the end phrase).
    func sendQuestion() {
        guard phase == .listening, !question.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        markSent()
    }

    /// Clears the saved questions and answers, for a new interview.
    func startFreshInterview() {
        memory.clear()
        warmUpModel()
    }

    private func markSent() {
        questionSent = true
        callSpeechAtSend = audio.callSpeech.total
    }

    func togglePause() {
        guard isReading else { return }
        isPaused.toggle()
        // Ignore whatever you said while paused.
        if !isPaused { aligner = nil }
    }

    /// Moves the highlight to a word when it lost track of you (by scrolling).
    /// Following your voice picks up from there.
    func jump(toWord index: Int) {
        guard isReading, !words.isEmpty else { return }
        readWordCount = min(max(index, 0), words.count - 1)
        aligner = nil // starts again from here, ignoring what was already said
        lastProgress = .now
    }

    /// Jump to the end of what you're reading.
    func skipReading() {
        guard isReading else { return }
        readWordCount = words.count
    }

    // MARK: - Flow

    private func run() async {
        await read(introText, as: .intro)
        var turn = 0
        var resuming = false
        while !Task.isCancelled {
            await listen(simulating: Self.sampleQuestions[turn % Self.sampleQuestions.count], continuing: resuming)
            guard !Task.isCancelled else { return }
            resuming = await answer(question) == .interrupted
            if !resuming { turn += 1 }
        }
    }

    /// Asks the model, and starts showing the answer as soon as its first
    /// sentence is ready, so you can start speaking while the rest arrives.
    private enum AnswerOutcome { case done, interrupted }

    /// The intro you read, then the saved interview, as much as fits.
    private var conversation: [(question: String, answer: String)] {
        let intro = introText.trimmingCharacters(in: .whitespacesAndNewlines)
        let introTurn = intro.isEmpty ? [] : [(question: "Can you introduce yourself?", answer: intro)]
        return introTurn + memory.recent(fitting: 16_000)
    }

    @discardableResult
    private func answer(_ question: String) async -> AnswerOutcome {
        phase = .thinking
        answerError = nil
        answerIsStreaming = true
        let messages = AnswerPrompt.messages(
            question: question, documents: documentText, job: jobDescription, name: yourName,
            language: speechLanguage.hasPrefix("fr") ? "French" : "English",
            history: conversation
        )
        let model = answerModel
        var reply = ""
        answerTask = Task {
            do {
                for try await piece in ollama.chat(model: model, messages: messages) {
                    reply += piece
                    showAnswer(AnswerPrompt.visibleText(reply), isFinished: false)
                }
                showAnswer(AnswerPrompt.visibleText(reply), isFinished: true)
                // Saved as soon as it's written, even if you stop mid-answer.
                let text = AnswerPrompt.visibleText(reply)
                if phase == .answer, !text.isEmpty, !AnswerPrompt.isNothing(text) {
                    memory.add(question: question, answer: text)
                }
            } catch is CancellationError {
                return
            } catch let error as URLError where error.code == .cannotConnectToHost || error.code == .networkConnectionLost {
                answerError = "Ollama isn't running. Open the Ollama app, then ask again."
            } catch {
                answerError = error.localizedDescription
            }
            answerIsStreaming = false
        }

        while phase == .thinking && answerIsStreaming && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(50))
            // They weren't done: the interviewer kept talking before the
            // answer showed. Drop it and keep listening to the same question.
            if audio.callSpeech.total - callSpeechAtSend > 0.7 {
                answerTask?.cancel()
                answerTask = nil
                answerIsStreaming = false
                return .interrupted
            }
        }
        guard !Task.isCancelled else { return .done }
        if phase == .answer {
            await followReading()
        } else if answerError != nil {
            try? await Task.sleep(for: .seconds(5)) // time to read the error
        }
        // Otherwise it wasn't a question: go straight back to listening.
        answerError = nil
        return .done
    }

    private func showAnswer(_ text: String, isFinished: Bool) {
        guard let ready = AnswerPrompt.readyText(text, isFinished: isFinished, alreadyShowing: phase == .answer)
        else { return }
        if phase == .thinking {
            beginReading(ready, as: .answer)
        } else if phase == .answer {
            words = Self.splitWords(ready)
            script = ready
            aligner?.extend(to: words)
            listener.hints = words
        }
    }

    private func read(_ text: String, as readingPhase: LivePhase) async {
        beginReading(text, as: readingPhase)
        await followReading()
    }

    private func beginReading(_ text: String, as readingPhase: LivePhase) {
        setScript(text)
        scriptID += 1
        listener.hints = words
        isPaused = false
        aligner = nil
        phase = readingPhase
        lastProgress = .now
    }

    private func followReading() async {
        while readWordCount < words.count || (phase == .answer && answerIsStreaming) {
            let following = followsVoice && listener.isActive
            try? await Task.sleep(for: .milliseconds(following ? 100 : 320))
            if Task.isCancelled { return }
            if isPaused {
                lastProgress = .now
            } else if following {
                if aligner == nil { startAligning() }
                // The last word or two are often misheard: finish after a short pause.
                if !answerIsStreaming, words.count - readWordCount <= 2,
                   Date.now.timeIntervalSince(lastProgress) > 2 {
                    readWordCount = words.count
                }
            } else if readWordCount < words.count {
                readWordCount += 1 // steady pace, or the mic isn't available
            }
        }
        aligner = nil
        try? await Task.sleep(for: .milliseconds(700))
    }

    /// - Parameter continuing: the interviewer kept talking after a send, so
    ///   keep what was already heard.
    private func listen(simulating sample: String, continuing: Bool = false) async {
        phase = .listening
        questionSent = false
        if !continuing || collector == nil {
            question = ""
            startCollecting()
            callSpeechAtListen = audio.callSpeech.total
        }
        lastQuestionChange = .now

        guard listener.isActive else {
            // No audio at all: play the sample question so the demo still runs.
            try? await Task.sleep(for: .seconds(1.2))
            for word in sample.split(separator: " ") {
                if Task.isCancelled || questionSent { break }
                try? await Task.sleep(for: .milliseconds(240))
                question += (question.isEmpty ? "" : " ") + word
            }
            for _ in 0..<12 where !questionSent && !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
            }
            return
        }
        while !questionSent && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            if sendsOnSilence && everyoneWentQuiet() { markSent() }
        }
    }

    /// The interviewer spoke, then nobody said anything for `silenceDelay`.
    /// Only the call audio counts as the interviewer, so your own talking
    /// (finishing an answer) never sends itself. Without call audio (an
    /// interview in the room), a longer stretch of speech is needed instead.
    private func everyoneWentQuiet() -> Bool {
        let wordCount = question.split(whereSeparator: \.isWhitespace).count
        guard wordCount >= 3 else { return false }
        let call = audio.callSpeech
        let interviewerSpoke = audio.callAudioProblem == nil
            ? call.total - callSpeechAtListen >= 0.6
            : wordCount >= 5
        guard interviewerSpoke else { return false }
        let lastSound = max(lastQuestionChange, call.lastHeard ?? .distantPast)
        return Date.now.timeIntervalSince(lastSound) >= silenceDelay
    }

    // MARK: - Ollama

    /// Looks up which models Ollama has. Leaves the list nil if it isn't running.
    func refreshModels() async {
        availableModels = try? await ollama.models()
        if let models = availableModels, !models.isEmpty, !models.contains(answerModel) {
            answerModel = models.contains("qwen3:8b") ? "qwen3:8b" : models[0]
        }
    }

    /// Gets the model ready while you read your intro.
    private func warmUpModel() {
        let messages = AnswerPrompt.messages(
            question: "Hello.", documents: documentText, job: jobDescription, name: yourName,
            language: speechLanguage.hasPrefix("fr") ? "French" : "English", history: conversation
        )
        let model = answerModel
        let ollama = ollama
        Task.detached { await ollama.warmUp(model: model, messages: messages) }
    }

    func addDocuments(_ urls: [URL]) {
        documents += urls.filter { !documents.contains($0) }
    }

    func removeDocument(_ url: URL) {
        documents.removeAll { $0 == url }
    }

    func addJobFiles(_ urls: [URL]) {
        jobFiles += urls.filter { !jobFiles.contains($0) }
    }

    func removeJobFile(_ url: URL) {
        jobFiles.removeAll { $0 == url }
    }

    var hasJobDescription: Bool {
        !jobFiles.isEmpty || !jobText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The CV goes first, so the model reads your experience before the letter.
    private static func cvFirst(_ urls: [URL]) -> [URL] {
        let isCV = { (url: URL) -> Bool in
            let name = url.lastPathComponent.lowercased()
            return ["cv", "resume", "résumé", "curriculum"].contains { name.contains($0) }
        }
        return urls.filter(isCV) + urls.filter { !isCV($0) }
    }

    /// Pasted text first, then the files, up to about two pages.
    private static func jobDescription(files: [URL], text: String) -> String {
        let pasted = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let fromFiles = DocumentReader.text(of: files, limit: 10_000)
        let all = [pasted, fromFiles].filter { !$0.isEmpty }.joined(separator: "\n\n")
        return String(all.prefix(10_000))
    }

    /// Saved documents. On first launch there are none: you add your own.
    private static func savedDocuments() -> [URL] {
        (defaults.stringArray(forKey: "documents") ?? []).map { URL(fileURLWithPath: $0) }
    }

    // MARK: - Hearing

    private func startListeners() {
        // PRESTREAM_SILENT=1 runs the session on sample text, for recording demos.
        guard ProcessInfo.processInfo.environment["PRESTREAM_SILENT"] != "1" else { return }
        let locale = Locale(identifier: speechLanguage)
        Task { await listener.start(locale: locale) }
    }

    private func restartListeners() {
        listener.stop()
        startListeners()
    }

    private func startAligning() {
        aligner = WordAligner(
            words: words,
            segment: listener.segment,
            alreadyHeard: listener.mark.words,
            start: readWordCount
        )
    }

    private func startCollecting() {
        collector = QuestionCollector(
            endPhrase: sendsOnWord ? endPhrase : "",
            includesMe: true,
            marks: [.me: listener.mark]
        )
    }

    private func heard(_ transcript: String, segment: Int) {
        switch phase {
        case .intro, .answer:
            guard !isPaused, var aligner else { return }
            let position = aligner.update(transcript: transcript, segment: segment)
            self.aligner = aligner
            if position > readWordCount {
                readWordCount = min(position, words.count)
                lastProgress = .now
            }
        case .listening:
            collect(transcript, from: .me, segment: segment)
        default:
            break
        }
    }

    private func collect(_ transcript: String, from source: QuestionCollector.Source, segment: Int) {
        guard var collector else { return }
        collector.add(transcript, from: source, segment: segment)
        self.collector = collector
        if collector.question != question {
            question = collector.question
            lastQuestionChange = .now
        }
        guard collector.isComplete else { return }
        if question.isEmpty {
            startCollecting() // "okay" before anyone asked anything: keep listening
        } else {
            markSent()
        }
    }

    private static func splitWords(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    private func setScript(_ text: String) {
        script = text
        words = Self.splitWords(text)
        readWordCount = 0
    }
}

extension LiveSession {
    static let sampleIntro = """
    Hello, thank you for having me today. \
    Replace this text with your own introduction. Prestream follows along as you read it, \
    word by word, right under your camera, so you can keep eye contact the whole time.
    """

    /// Played when no audio is available, so the flow can still be tried.
    static let sampleQuestions = [
        "So tell us, why do you want to join our team?",
        "What project are you most proud of?",
    ]
}
