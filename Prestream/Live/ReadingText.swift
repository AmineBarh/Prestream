//
//  ReadingText.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import SwiftUI

/// The text you read, three lines at a glance. The layout is fixed: words never
/// move while you read, only their colour changes. When you reach a new line the
/// whole block slides up by one line, keeping the line you just read above.
///
/// Approach adapted from Textream's SpeechScrollView
/// (MIT License, Copyright (c) 2026 Fatih Kadir Akin).
struct ReadingText: View {
    let words: [String]
    let readCount: Int
    /// Changes when a new text starts, but not when an answer grows.
    var scriptID = 0
    var visibleLines = 3
    var textSize: CGFloat = 16
    /// Called with a word to jump to when you scroll the text. Nil turns scrolling off.
    var onJump: ((Int) -> Void)?

    @State private var scroller = ReadingScroller()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var font: NSFont { NSFont.rounded(size: textSize, weight: .medium) }
    private var lineSpacing: CGFloat { (textSize * 0.375).rounded() }

    private var lineHeight: CGFloat {
        ceil(font.ascender - font.descender + font.leading) + lineSpacing
    }

    var body: some View {
        GeometryReader { proxy in
            let lines = WordLines(words: words, font: font, width: proxy.size.width)
            let _ = scroller.update(words: words, readCount: readCount, font: font,
                                    width: proxy.size.width, onJump: onJump)
            let currentLine = lines.line(ofWord: min(readCount, max(words.count - 1, 0)))
            // The current line sits on the second row once you're past the first line.
            let topLine = max(0, min(currentLine - 1, lines.count - visibleLines))

            VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<lines.count, id: \.self) { line in
                    Text(attributed(lines.wordRange(ofLine: line)))
                        .font(Font(font))
                        .lineLimit(1)
                        .fixedSize()
                        .frame(height: lineHeight, alignment: .leading)
                }
            }
            .offset(y: -CGFloat(topLine) * lineHeight)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: topLine)
            .id(scriptID) // a new text starts at its first line instead of sliding back
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .clipped()
            .mask(edgeFade(showTop: topLine > 0, showBottom: topLine + visibleLines < lines.count))
        }
        .frame(height: lineHeight * CGFloat(visibleLines))
        .onAppear(perform: scroller.start)
        .onDisappear(perform: scroller.stop)
        .accessibilityElement()
        .accessibilityLabel(words.dropFirst(readCount).joined(separator: " "))
    }

    private func attributed(_ range: Range<Int>) -> AttributedString {
        var result = AttributedString()
        for index in range {
            var word = AttributedString(words[index])
            if index < readCount {
                word.foregroundColor = .primary.opacity(0.35)
            } else if index == readCount {
                word.foregroundColor = .primary
                word.backgroundColor = .accentColor.opacity(0.35)
            } else {
                word.foregroundColor = .primary
            }
            result += word
            if index < range.upperBound - 1 { result += AttributedString(" ") }
        }
        return result
    }

    private func edgeFade(showTop: Bool, showBottom: Bool) -> some View {
        LinearGradient(
            stops: [
                .init(color: showTop ? .clear : .black, location: 0),
                .init(color: .black, location: 0.18),
                .init(color: .black, location: 0.82),
                .init(color: showBottom ? .clear : .black, location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }
}

/// Turns trackpad or mouse-wheel scrolling over the notch into moving the
/// highlight a line at a time, for when it lost track of you. The panel never
/// takes focus, so scrolling is picked up with an event monitor.
final class ReadingScroller {
    private var words: [String] = []
    private var readCount = 0
    private var font = NSFont.systemFont(ofSize: 16)
    private var width: CGFloat = 0
    private var onJump: ((Int) -> Void)?
    private var monitor: Any?
    private var pending: CGFloat = 0

    /// Scrolling this far (in points) moves one line.
    private let lineStep: CGFloat = 26

    func update(words: [String], readCount: Int, font: NSFont, width: CGFloat, onJump: ((Int) -> Void)?) {
        self.words = words
        self.readCount = readCount
        self.font = font
        self.width = width
        self.onJump = onJump
    }

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            nonisolated(unsafe) let scroll = event
            let consumed = MainActor.assumeIsolated { self?.consumes(scroll) ?? false }
            return consumed ? nil : event
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        pending = 0
    }

    /// Returns true when the scroll was over the notch and moved the highlight.
    private func consumes(_ event: NSEvent) -> Bool {
        guard event.window is NotchPanel, let onJump, !words.isEmpty, width > 0 else { return false }
        guard event.momentumPhase.isEmpty else { return true } // no runaway after a flick
        pending += event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * lineStep
        let moved = Int(pending / lineStep)
        guard moved != 0 else { return true }
        pending -= CGFloat(moved) * lineStep

        // Scrolling up (positive) goes back, down goes forward, like any text.
        let lines = WordLines(words: words, font: font, width: width)
        let current = lines.line(ofWord: min(readCount, words.count - 1))
        let target = min(max(current - moved, 0), lines.count - 1)
        if target != current { onJump(lines.wordRange(ofLine: target).lowerBound) }
        return true
    }
}

/// Breaks words into lines once, measured with the same font the view draws with,
/// so a line never re-wraps while its colours change.
struct WordLines {
    private var lineStarts: [Int] = []
    private let wordCount: Int

    init(words: [String], font: NSFont, width: CGFloat) {
        wordCount = words.count
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let spaceWidth = (" " as NSString).size(withAttributes: attributes).width
        let maxWidth = max(width - 4, 1)
        var lineWidth: CGFloat = 0
        for (index, word) in words.enumerated() {
            let wordWidth = (word as NSString).size(withAttributes: attributes).width
            if index == 0 || lineWidth + spaceWidth + wordWidth > maxWidth {
                lineStarts.append(index)
                lineWidth = wordWidth
            } else {
                lineWidth += spaceWidth + wordWidth
            }
        }
    }

    var count: Int { lineStarts.count }

    func wordRange(ofLine line: Int) -> Range<Int> {
        let end = line + 1 < lineStarts.count ? lineStarts[line + 1] : wordCount
        return lineStarts[line]..<end
    }

    func line(ofWord word: Int) -> Int {
        guard !lineStarts.isEmpty else { return 0 }
        return (lineStarts.lastIndex(where: { $0 <= word }) ?? 0)
    }
}

extension NSFont {
    static func rounded(size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded),
              let font = NSFont(descriptor: descriptor, size: size) else { return base }
        return font
    }
}

struct ReadingProgressBar: View {
    let progress: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.1))
                Capsule().fill(tint.opacity(0.8))
                    .frame(width: proxy.size.width * min(max(progress, 0), 1))
            }
        }
        .frame(height: 3)
        .accessibilityElement()
        .accessibilityLabel("Reading progress")
        .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
    }
}

struct StatusDot: View {
    let color: Color
    var isPulsing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .overlay {
                Circle()
                    .stroke(color.opacity(0.6), lineWidth: 2)
                    .scaleEffect(pulse ? 2.2 : 1)
                    .opacity(pulse ? 0 : 1)
            }
            .onAppear(perform: updatePulse)
            .onChange(of: isPulsing) { updatePulse() }
            .accessibilityHidden(true)
    }

    private func updatePulse() {
        guard isPulsing, !reduceMotion else {
            pulse = false
            return
        }
        pulse = false
        withAnimation(.easeOut(duration: 1.2).repeatForever(autoreverses: false)) {
            pulse = true
        }
    }
}
