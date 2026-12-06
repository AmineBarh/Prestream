//
//  NotchPanelController.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import AppKit
import Observation
import SwiftUI

/// A borderless panel that can never take focus, so clicking it doesn't steal
/// the call window's keyboard.
final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Puts the notch at the top centre of the screen with the camera, above the
/// menu bar, on every Space, and hidden from screen sharing and recording. The
/// panel is just big enough for the notch at its current size and position.
final class NotchPanelController {
    let style = NotchStyle()

    private var panel: NotchPanel?
    private var session: LiveSession?
    private var screenObserver: NSObjectProtocol?

    func attach(to session: LiveSession) {
        guard panel == nil else { return }
        self.session = session

        let panel = NotchPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 300),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        // Invisible in Zoom/Teams/Meet screen share and recordings. Launch with
        // PRESTREAM_CAPTURABLE=1 to record a demo or take screenshots.
        panel.sharingType = ProcessInfo.processInfo.environment["PRESTREAM_CAPTURABLE"] == "1" ? .readOnly : .none
        panel.appearance = NSAppearance(named: .darkAqua) // white text on the black notch
        panel.acceptsMouseMovedEvents = true
        panel.ignoresMouseEvents = true
        self.panel = panel

        place()
        panel.orderFrontRegardless()

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.place() }
        }
        observePhase()
        observeStyle()
    }

    private var screen: NSScreen {
        NSScreen.screens.first(where: { $0.notchWidth != nil }) ?? NSScreen.main ?? NSScreen.screens[0]
    }

    /// Builds the view for the current screen (its notch size can differ).
    private func place() {
        guard let panel, let session else { return }
        let screen = screen
        panel.contentView = NSHostingView(rootView: NotchView(
            session: session,
            style: style,
            notchSize: CGSize(width: screen.notchWidth ?? 0,
                              height: screen.safeAreaInsets.top > 0 ? screen.safeAreaInsets.top : screen.menuBarHeight)
        ))
        resize()
    }

    /// Fits the panel around the notch, keeping it centred on the screen so
    /// the notch's offset works from the middle.
    private func resize() {
        guard let panel else { return }
        let frame = screen.frame
        // Keep the notch on screen.
        let maxOffset = max(0, (frame.width - style.width) / 2 - 8)
        if abs(style.horizontalOffset) > maxOffset {
            style.horizontalOffset = style.horizontalOffset < 0 ? -maxOffset : maxOffset
        }
        let textSize = style.textSize
        let reading = Double(style.lines) * textSize * 1.65
        let listening = 3 * (textSize + 2) * 1.35 + 20
        let height = style.verticalOffset + max(screen.menuBarHeight, 34) + max(reading, listening) + 120
        let width = min(frame.width, style.width + 2 * abs(style.horizontalOffset) + 80)
        panel.setFrame(NSRect(x: frame.midX - width / 2, y: frame.maxY - height, width: width, height: height),
                       display: true)
    }

    /// Lets clicks pass through the panel while nothing is shown.
    private func observePhase() {
        guard let session else { return }
        withObservationTracking {
            _ = (session.phase, style.isPreviewing)
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, let session = self.session else { return }
                self.panel?.ignoresMouseEvents = session.phase == .idle && !self.style.isPreviewing
                self.observePhase()
            }
        }
    }

    private func observeStyle() {
        withObservationTracking {
            _ = (style.width, style.lines, style.textSize, style.horizontalOffset, style.verticalOffset)
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.resize()
                self?.observeStyle()
            }
        }
    }
}

extension NSScreen {
    /// Width of the camera housing, or nil on screens without a notch.
    var notchWidth: CGFloat? {
        guard safeAreaInsets.top > 0,
              let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea else { return nil }
        return frame.width - left.width - right.width
    }

    var menuBarHeight: CGFloat {
        max(safeAreaInsets.top, frame.maxY - visibleFrame.maxY, 24)
    }
}
