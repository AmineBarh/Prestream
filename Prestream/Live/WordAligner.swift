//
//  WordAligner.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import Foundation

/// Matches what the speech recognizer heard against the script, so the
/// highlight follows your voice. It only ever moves forward, tolerates small
/// recognition mistakes ("Prestreem" for "Prestream"), and lets you skip a few
/// words. Short words like "a" or "the" can't cause a jump, because they only
/// match the next word or the one after it.
nonisolated struct WordAligner {
    /// How many words you've read so far. The highlight sits on this word.
    private(set) var position = 0

    private var script: [String]
    /// Indexes of script words that have letters or digits ("—" is skipped).
    private var speakable: [Int]

    private var segment: Int
    private var ignoredWords: Int
    private var segmentStart = 0

    /// - Parameters:
    ///   - words: the script, as shown on screen.
    ///   - segment: the recognizer's current segment. Each recognition task is
    ///     a segment and sends its whole transcript with every update.
    ///   - alreadyHeard: words of that segment spoken before this script began.
    ///   - start: words already read, when picking up partway through.
    init(words: [String], segment: Int = 0, alreadyHeard: Int = 0, start: Int = 0) {
        let normalized = words.map(Self.normalize)
        script = normalized
        speakable = normalized.indices.filter { !normalized[$0].isEmpty }
        self.segment = segment
        ignoredWords = alreadyHeard
        position = min(max(start, 0), words.count)
        segmentStart = position
    }

    var isFinished: Bool { position >= script.count }

    /// Swaps in a longer script (an answer still being written), keeping your place.
    mutating func extend(to words: [String]) {
        let normalized = words.map(Self.normalize)
        script = normalized
        speakable = normalized.indices.filter { !normalized[$0].isEmpty }
        position = min(position, words.count)
    }

    /// Feeds the latest transcript of a segment and returns the new position.
    @discardableResult
    mutating func update(transcript: String, segment newSegment: Int) -> Int {
        if newSegment != segment {
            segment = newSegment
            segmentStart = position
            ignoredWords = 0
        }
        let spoken = Self.words(in: transcript).dropFirst(ignoredWords)
        position = max(position, align(spoken, from: segmentStart))
        return position
    }

    /// Re-aligns the whole segment each time, because partial results revise
    /// their last words ("for" → "follow").
    private func align(_ spoken: ArraySlice<String>, from start: Int) -> Int {
        // Position in `speakable` of the first word not yet read.
        var cursor = speakable.firstIndex(where: { $0 >= start }) ?? speakable.count
        var recent: [String] = []
        var misses = 0
        for word in spoken where !word.isEmpty {
            recent.append(word)
            if recent.count > 3 { recent.removeFirst() }
            let reach = word.count <= 3 ? 2 : 6
            let end = min(cursor + reach, speakable.count)
            guard cursor < end else { break }
            if let hit = (cursor..<end).first(where: { Self.isMatch(word, script[speakable[$0]]) }) {
                cursor = hit + 1
                misses = 0
            } else {
                misses += 1
                // Lost you: if your last three words appear together further on,
                // you skipped ahead (or the recognizer dropped words). Catch up.
                if misses >= 3, let found = catchUp(recent, from: cursor) {
                    cursor = found
                    misses = 0
                }
            }
        }
        guard cursor > 0 else { return start }
        // The next word to say, stepping over unspeakable ones like "—".
        return max(start, cursor < speakable.count ? speakable[cursor] : script.count)
    }

    /// Looks up to 40 words ahead for the last three spoken words in a row and
    /// returns the position just after them. At least one must be a real word
    /// (4+ letters), so "of the a" can't cause a jump.
    private func catchUp(_ recent: [String], from cursor: Int) -> Int? {
        guard recent.count == 3, recent.contains(where: { $0.count >= 4 }) else { return nil }
        let last = min(cursor + 40, speakable.count) - 3
        guard cursor <= last else { return nil }
        for i in cursor...last where (0..<3).allSatisfy({ Self.isMatch(recent[$0], script[speakable[i + $0]]) }) {
            return i + 3
        }
        return nil
    }

    // MARK: - Text

    static func words(in text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map { normalize(String($0)) }
    }

    /// Lowercase, no accents, letters and digits only: "Hello," → "hello".
    static func normalize(_ word: String) -> String {
        let folded = word.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return String(folded.unicodeScalars.filter(CharacterSet.alphanumerics.contains).map(Character.init))
    }

    static func isMatch(_ heard: String, _ expected: String) -> Bool {
        if heard == expected { return true }
        let shorter = min(heard.count, expected.count)
        guard shorter >= 4 else { return false }
        // "prestream" heard for "prestreams", "engineer" for "engineering".
        if expected.hasPrefix(heard) || heard.hasPrefix(expected) { return true }
        let allowed = max(heard.count, expected.count) / 4
        return editDistance(heard, expected, limit: allowed) <= allowed
    }

    /// Levenshtein distance, stopping early once it's over `limit`.
    static func editDistance(_ a: String, _ b: String, limit: Int) -> Int {
        let a = Array(a), b = Array(b)
        if abs(a.count - b.count) > limit { return limit + 1 }
        var previous = Array(0...b.count)
        for i in 1...max(a.count, 1) where !a.isEmpty {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...max(b.count, 1) where !b.isEmpty {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            if current.min() ?? 0 > limit { return limit + 1 }
            previous = current
        }
        return previous[b.count]
    }
}
