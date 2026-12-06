//
//  QuestionCollector.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import Foundation

/// Builds the question from everything said after you finished reading: the
/// call audio and, optionally, your own microphone, in the order it was
/// spoken. Saying the end phrase into your mic closes the question; the
/// phrase itself is left out.
nonisolated struct QuestionCollector {
    enum Source: Hashable { case call, me }
    typealias Mark = (segment: Int, words: Int)

    private struct Part {
        let source: Source
        let segment: Int
        var text: String
    }

    /// True once you've said the end phrase.
    private(set) var isComplete = false

    private var parts: [Part] = []
    private let marks: [Source: Mark]
    private let endPhrase: [String]
    private let includesMe: Bool

    /// - Parameter marks: where each transcript stood when listening began.
    init(endPhrase: String, includesMe: Bool, marks: [Source: Mark]) {
        self.endPhrase = WordAligner.words(in: endPhrase).filter { !$0.isEmpty }.map(Self.canonical)
        self.includesMe = includesMe
        self.marks = marks
    }

    var question: String {
        parts.map(\.text).filter { !$0.isEmpty }.joined(separator: " ")
    }

    mutating func add(_ transcript: String, from source: Source, segment: Int) {
        guard !isComplete else { return }
        var words = transcript.split(whereSeparator: \.isWhitespace).map(String.init)
        if let mark = marks[source], mark.segment == segment {
            words = Array(words.dropFirst(mark.words))
        }
        if source == .me, let end = Self.firstIndex(of: endPhrase, in: words) {
            words = Array(words[..<end])
            isComplete = true
        }
        guard source == .call || includesMe else { return }

        let text = words.joined(separator: " ")
        if let index = parts.firstIndex(where: { $0.source == source && $0.segment == segment }) {
            parts[index].text = text
        } else if !text.isEmpty {
            parts.append(Part(source: source, segment: segment, text: text))
        }
    }

    /// The recognizer writes "okay" as "OK" just as often.
    private static func canonical(_ word: String) -> String {
        word == "ok" ? "okay" : word
    }

    static func firstIndex(of phrase: [String], in words: [String]) -> Int? {
        guard !phrase.isEmpty, words.count >= phrase.count else { return nil }
        let normalized = words.map { canonical(WordAligner.normalize($0)) }
        return (0...(normalized.count - phrase.count)).first {
            Array(normalized[$0..<$0 + phrase.count]) == phrase
        }
    }
}
