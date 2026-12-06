//
//  NotchView.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import SwiftUI

/// The black notch. While idle it's exactly the size of the camera notch, so
/// you can't see it. During a session it grows out of the notch: the status
/// sits beside the camera, and your text sits right under it. Moved down from
/// the top edge (in Settings), it becomes a floating card instead.
struct NotchView: View {
    let session: LiveSession
    let style: NotchStyle
    /// The camera notch. Width is 0 on screens without one.
    let notchSize: CGSize

    @State private var isHovering = false
    /// Where the pointer and the notch were when a drag began.
    @State private var dragStart: (mouse: CGPoint, offset: CGSize)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let shoulder: CGFloat = 12
    private let earPadding: CGFloat = 12

    private var isPreview: Bool { session.phase == .idle && style.isPreviewing }
    private var isExpanded: Bool { session.phase != .idle || style.isPreviewing }
    private var hasNotch: Bool { notchSize.width > 0 }
    private var width: CGFloat { CGFloat(style.width) }
    private var offset: CGSize { CGSize(width: style.horizontalOffset, height: style.verticalOffset) }
    /// Collapsed, it only blends in when it sits exactly on the camera notch.
    private var blendsIntoNotch: Bool { hasNotch && style.isAttached && style.horizontalOffset == 0 }
    private var topRowHeight: CGFloat { style.isAttached ? notchSize.height : 34 }

    var body: some View {
        VStack(spacing: 0) {
            topRow
                .frame(height: topRowHeight)
            if isExpanded {
                VStack(alignment: .leading, spacing: 12) {
                    content
                    if session.isReading || isPreview {
                        ReadingProgressBar(progress: isPreview ? 0.3 : session.progress,
                                           tint: isPreview ? .blue : session.phase.tint)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, style.isAttached ? 10 : 2)
                .padding(.bottom, 18)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, isExpanded && style.isAttached ? shoulder : 0)
        .frame(width: isExpanded ? width : notchSize.width, alignment: .top)
        .background(.black)
        .clipShape(shape)
        .overlay {
            if !style.isAttached { shape.stroke(.white.opacity(0.12)) }
        }
        .shadow(color: .black.opacity(isExpanded ? 0.4 : 0), radius: 16, y: 8)
        .opacity(isExpanded || blendsIntoNotch ? 1 : 0)
        .onHover { isHovering = $0 }
        .pointerStyle(dragStart == nil ? .grabIdle : .grabActive)
        .gesture(moveGesture)
        .offset(isExpanded ? offset : .zero)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.22), value: isExpanded)
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.22), value: session.phase)
        .animation(.easeOut(duration: 0.15), value: isHovering)
        .environment(\.colorScheme, .dark)
    }

    /// Drag the notch to move it. It snaps back to the centre and to the top
    /// edge when you get close. Screen coordinates are used because the panel
    /// itself resizes while you drag.
    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { _ in
                let mouse = NSEvent.mouseLocation
                let start = dragStart ?? (mouse, offset)
                dragStart = start
                var x = start.offset.width + (mouse.x - start.mouse.x)
                var y = start.offset.height - (mouse.y - start.mouse.y) // screen y grows upwards
                if abs(x) < 16 { x = 0 }
                if y < 16 { y = 0 }
                style.horizontalOffset = x.rounded()
                style.verticalOffset = min(y, NotchStyle.verticalRange.upperBound).rounded()
            }
            .onEnded { _ in dragStart = nil }
    }

    private var shape: AnyShape {
        if style.isAttached {
            AnyShape(NotchShape(shoulderRadius: isExpanded ? shoulder : 0, bottomRadius: isExpanded ? 26 : 10))
        } else {
            AnyShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    // MARK: - Beside the camera

    /// Where the camera notch falls across the top row, so nothing hides behind it.
    private var cameraGap: (leading: CGFloat, width: CGFloat)? {
        guard style.isAttached, hasNotch else { return nil }
        let rowWidth = width - 2 * shoulder
        let start = rowWidth / 2 - CGFloat(style.horizontalOffset) - notchSize.width / 2 - 8
        let end = start + notchSize.width + 16
        guard end > 0, start < rowWidth else { return nil }
        return (max(0, start), min(end, rowWidth) - max(0, start))
    }

    @ViewBuilder
    private var topRow: some View {
        if isExpanded {
            let gap = cameraGap
            let leadingRoom = (gap?.leading ?? .infinity) - earPadding
            HStack(spacing: 0) {
                if leadingRoom >= 110 {
                    status
                        .frame(width: gap.map { $0.leading - earPadding }, alignment: .leading)
                    if let gap { Color.clear.frame(width: gap.width) }
                } else if let gap {
                    Color.clear.frame(width: gap.leading + gap.width - earPadding)
                }
                Spacer(minLength: 8)
                if leadingRoom < 110 { status }
                if isHovering && !isPreview {
                    NotchControls(session: session)
                        .padding(.leading, 8)
                        .transition(.opacity)
                } else {
                    NotchIndicators(session: session)
                        .padding(.leading, 8)
                }
            }
            .padding(.horizontal, earPadding)
            .transition(.opacity)
        } else {
            Color.clear
        }
    }

    private var status: some View {
        HStack(spacing: 7) {
            StatusDot(color: isPreview ? .blue : session.phase.tint,
                      isPulsing: session.phase == .listening || session.phase == .thinking)
            Text(isPreview ? "Preview" : session.phase.title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var previewWords: [String] {
        let intro = session.introText.split(whereSeparator: \.isWhitespace).map(String.init)
        let sample = "Your answers appear here, right under your camera, so you can keep looking at the people you're talking to while you read them out loud."
        return intro.count >= 30 ? intro : intro + sample.split(separator: " ").map(String.init)
    }

    @ViewBuilder
    private var content: some View {
        let textSize = CGFloat(style.textSize)
        switch session.phase {
        case .intro, .answer:
            ReadingText(words: session.words, readCount: session.readWordCount, scriptID: session.scriptID,
                        visibleLines: style.lines, textSize: textSize, onJump: session.jump(toWord:))
        case .listening:
            ListeningContent(question: session.question, hint: session.sendHint,
                             isTouching: session.faceTouch.isTouching, textSize: textSize)
        case .thinking:
            ThinkingContent(question: session.question, error: session.answerError, textSize: textSize)
        case .idle:
            if isPreview {
                ReadingText(words: previewWords, readCount: min(5, previewWords.count),
                            visibleLines: style.lines, textSize: textSize)
            }
        }
    }
}

/// What Prestream is hearing right now, as small icons beside the camera.
private struct NotchIndicators: View {
    let session: LiveSession

    var body: some View {
        HStack(spacing: 8) {
            if session.isPaused {
                Text("Paused")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(.orange.opacity(0.3), in: Capsule())
            }
            if session.phase == .listening {
                if let problem = session.audio.callAudioProblem {
                    indicator(.failed(problem), on: "speaker.wave.2.fill", off: "speaker.slash.fill", label: "Hearing the call")
                } else {
                    indicator(session.listener.state, on: "speaker.wave.2.fill", off: "speaker.slash.fill",
                              label: "Hearing the call")
                }
            }
            if session.followsVoice || session.phase == .listening {
                indicator(session.listener.state, on: "mic.fill", off: "mic.slash.fill",
                          label: session.isReading ? "Following your voice" : "Hearing your microphone")
            }
        }
        .font(.caption)
    }

    @ViewBuilder
    private func indicator(_ state: LiveTranscriber.State, on: String, off: String, label: String) -> some View {
        switch state {
        case .listening:
            Image(systemName: on)
                .foregroundStyle(.secondary)
                .accessibilityLabel(label)
        case .failed(let message):
            Image(systemName: off)
                .foregroundStyle(.orange)
                .help(message)
                .accessibilityLabel(message)
        case .off, .starting:
            EmptyView()
        }
    }
}

private struct NotchControls: View {
    let session: LiveSession

    var body: some View {
        HStack(spacing: 3) {
            if session.isReading {
                Button(session.isPaused ? "Resume" : "Pause",
                       systemImage: session.isPaused ? "play.fill" : "pause.fill",
                       action: session.togglePause)
                Button("Skip to End", systemImage: "forward.end.fill", action: session.skipReading)
            }
            if session.phase == .listening {
                Button("Send Question", systemImage: "arrow.up", action: session.sendQuestion)
            }
            Button("Stop Session", systemImage: "xmark", action: session.stop)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(NotchIconButtonStyle())
    }
}

private struct NotchIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption2.weight(.bold))
            .foregroundStyle(.secondary)
            .frame(width: 24, height: 20)
            .background(.white.opacity(configuration.isPressed ? 0.25 : 0.12), in: Capsule())
            .contentShape(Capsule())
    }
}

private struct ListeningContent: View {
    let question: String
    let hint: String
    var isTouching = false
    let textSize: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(question.isEmpty ? "Waiting for the question…" : question)
                .font(.system(size: textSize + 2, weight: .medium, design: .rounded))
                .foregroundStyle(question.isEmpty ? .tertiary : .primary)
                .lineLimit(3)
                .truncationMode(.head) // keep the latest words in view
                .frame(maxWidth: .infinity, alignment: .leading)
            Label(isTouching ? "Hold to send…" : hint,
                  systemImage: isTouching ? "hand.raised.fill" : "paperplane")
                .font(.caption)
                .foregroundStyle(isTouching ? AnyShapeStyle(.orange) : AnyShapeStyle(.tertiary))
        }
    }
}

private struct ThinkingContent: View {
    let question: String
    let error: String?
    let textSize: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: error == nil ? "sparkles" : "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(.orange)
                .symbolEffect(.pulse, isActive: error == nil && !reduceMotion)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("\u{201C}\(question)\u{201D}")
                    .font(.system(size: textSize - 1, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(error == nil ? 3 : 2)
                if let error {
                    Text(error)
                        .font(.callout)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
