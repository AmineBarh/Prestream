//
//  InterviewMemory.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import Foundation
import Observation

/// Every question and answer of the current interview, saved on this Mac so
/// it survives Stop, Start and quitting the app. The model sees the whole
/// conversation, so follow-up questions build on what you already said and
/// you don't tell the same story twice. Start a fresh interview to clear it.
@Observable
final class InterviewMemory {
    struct Turn: Codable, Identifiable, Hashable {
        var id = UUID()
        var date = Date.now
        let question: String
        let answer: String
    }

    private(set) var turns: [Turn] = []

    private let file: URL

    init(file: URL = InterviewMemory.defaultFile) {
        self.file = file
        if let data = try? Data(contentsOf: file),
           let saved = try? JSONDecoder().decode([Turn].self, from: data) {
            turns = saved
        }
    }

    func add(question: String, answer: String) {
        turns.append(Turn(question: question, answer: answer))
        save()
    }

    func clear() {
        turns = []
        save()
    }

    /// The most recent turns that fit in `characters`, oldest first. The
    /// model reads them as the conversation so far.
    func recent(fitting characters: Int) -> [(question: String, answer: String)] {
        var budget = characters
        var picked: [(question: String, answer: String)] = []
        for turn in turns.reversed() {
            budget -= turn.question.count + turn.answer.count
            guard budget >= 0 else { break }
            picked.insert((turn.question, turn.answer), at: 0)
        }
        return picked
    }

    private func save() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? JSONEncoder().encode(turns).write(to: file, options: .atomic)
    }

    static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "Prestream/interview.json")
    }
}
