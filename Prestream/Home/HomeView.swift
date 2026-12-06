//
//  HomeView.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import SwiftUI

/// The main window: prepare your intro and documents, then start the session.
/// During the interview you only look at the notch.
struct HomeView: View {
    @Bindable var session: LiveSession
    @State private var isPickingFiles = false
    /// Which list the file picker adds to.
    @State private var pickingForJob = false
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextEditor(text: $session.introText)
                        .font(.system(.body, design: .rounded))
                        .frame(minHeight: 110)
                        .accessibilityLabel("Your intro")
                } header: {
                    Label("Your intro", systemImage: "person.wave.2")
                } footer: {
                    Text("Prestream shows this first and follows along as you read it.")
                }

                Section {
                    Toggle("Follow my voice", isOn: $session.followsVoice)
                    Picker("Language", selection: $session.speechLanguage) {
                        Text("English").tag("en-US")
                        Text("French").tag("fr-FR")
                    }
                    if case .failed(let message) = session.listener.state {
                        problem(message)
                    }
                } header: {
                    Label("Reading", systemImage: "waveform")
                } footer: {
                    Text(session.followsVoice
                         ? "The highlight moves as you speak. Recognition runs on this Mac."
                         : "The highlight moves at a steady pace.")
                }

                questionsSection

                jobSection
                answersSection
                interviewSection

                Section {
                } footer: {
                    Text(Authorship.line)
                }
            }
            .formStyle(.grouped)

            Divider()
            footer
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
        }
        .navigationTitle("Prestream")
        .task { await session.refreshModels() }
        .fileImporter(isPresented: $isPickingFiles, allowedContentTypes: DocumentReader.types,
                      allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            if pickingForJob { session.addJobFiles(urls) } else { session.addDocuments(urls) }
        }
    }

    private var answersSection: some View {
        Section {
            TextField("Your first name", text: $session.yourName, prompt: Text("Your first name"))
            if let models = session.availableModels {
                Picker("Model", selection: $session.answerModel) {
                    ForEach(models, id: \.self) { Text($0).tag($0) }
                    if !models.contains(session.answerModel) {
                        Text(session.answerModel).tag(session.answerModel)
                    }
                }
            } else {
                LabeledContent("Model") {
                    HStack {
                        Text("Ollama isn't running")
                            .foregroundStyle(.orange)
                        Button("Check Again") { Task { await session.refreshModels() } }
                    }
                }
            }
            ForEach(session.documents, id: \.self) { url in
                fileRow(url) { session.removeDocument(url) }
            }
            Button("Add Documents…", systemImage: "plus") {
                pickingForJob = false
                isPickingFiles = true
            }
        } header: {
            Label("Answers", systemImage: "sparkles")
        } footer: {
            Text(session.documents.isEmpty
                 ? "Add your CV and cover letter. Answers only use facts from them."
                 : "Answers only use facts from these documents, written by a model running on this Mac.")
        }
    }

    private var questionsSection: some View {
        Section {
            Picker("Send when", selection: $session.sendMethod) {
                Text("Everyone stops talking").tag(LiveSession.SendMethod.silence)
                Text("I touch my face").tag(LiveSession.SendMethod.gesture)
                Text("I say a word").tag(LiveSession.SendMethod.word)
            }
            .pickerStyle(.radioGroup)

            switch session.sendMethod {
            case .silence:
                LabeledContent("Wait for") {
                    HStack {
                        Slider(value: $session.silenceDelay, in: 1...4, step: 0.5)
                            .labelsHidden()
                            .frame(maxWidth: 200)
                        Text("\(session.silenceDelay, format: .number.precision(.fractionLength(1))) s")
                            .monospacedDigit()
                    }
                }
            case .gesture:
                if case .failed(let message) = session.faceTouch.state {
                    problem(message)
                }
            case .word:
                TextField("Word", text: $session.endPhrase, prompt: Text("okay"))
            }
            if let message = session.audio.callAudioProblem {
                problem(message)
            }
        } header: {
            Label("Send the question", systemImage: "paperplane")
        } footer: {
            Text(methodFooter)
        }
    }

    private var methodFooter: String {
        let detail = switch session.sendMethod {
        case .silence:
            "Sends after the interviewer speaks in the call and then nobody talks. Your own talking never sends. If they keep talking, it waits for the full question."
        case .gesture:
            "Hold a hand on your chin, mouth, cheek or ear for half a second, like you're thinking. Uses the camera on this Mac only; nothing is recorded."
        case .word:
            "Say the word into your mic when the question is done. Pick one the interviewer is unlikely to say."
        }
        return detail + " ⌘K always sends."
    }

    private var interviewSection: some View {
        Section {
            if session.memory.turns.isEmpty {
                Text("Nothing yet. Questions and answers appear here as you go.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(session.memory.turns) { turn in
                    DisclosureGroup {
                        Text(turn.answer)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    } label: {
                        Text(turn.question)
                            .lineLimit(2)
                    }
                }
            }
            Button("Start a Fresh Interview", systemImage: "arrow.counterclockwise",
                   role: .destructive, action: session.startFreshInterview)
                .disabled(session.memory.turns.isEmpty)
        } header: {
            Label("This interview", systemImage: "text.bubble")
        } footer: {
            Text("Saved on this Mac, even after Stop. Answers build on what you already said and avoid repeating the same story. Start fresh before your next interview.")
        }
    }

    private var jobSection: some View {
        Section {
            TextEditor(text: $session.jobText)
                .font(.body)
                .frame(minHeight: 90)
                .overlay(alignment: .topLeading) {
                    if session.jobText.isEmpty {
                        Text("Paste the job offer here, or add it as a file below.")
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityLabel("Job description")
            ForEach(session.jobFiles, id: \.self) { url in
                fileRow(url) { session.removeJobFile(url) }
            }
            Button("Add Job Description File…", systemImage: "plus") {
                pickingForJob = true
                isPickingFiles = true
            }
        } header: {
            Label("Job description", systemImage: "briefcase")
        } footer: {
            Text(session.hasJobDescription
                 ? "Answers pick the experience that fits this role and use its words, without claiming skills you don't have."
                 : "Add the offer so answers match what the company is looking for.")
        }
    }

    private func fileRow(_ url: URL, remove: @escaping () -> Void) -> some View {
        LabeledContent {
            Button("Remove", systemImage: "minus.circle.fill", action: remove)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        } label: {
            Label(url.deletingPathExtension().lastPathComponent, systemImage: "doc.text")
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func problem(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if session.isRunning {
                Label(session.phase.title, systemImage: session.phase.symbol)
                    .foregroundStyle(session.phase.tint)
                    .font(.subheadline.weight(.medium))
            } else {
                Text("Built to stay out of screen sharing.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Notch Size & Position…", systemImage: "rectangle.topthird.inset.filled") { openSettings() }
                .controlSize(.large)
            if session.isRunning {
                Button("Stop", systemImage: "stop.fill", action: session.stop)
                    .controlSize(.large)
            } else {
                Button("Start", systemImage: "play.fill", action: session.start)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}
