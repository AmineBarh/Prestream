//
//  WindowLifecycle.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import AppKit
import SwiftUI

/// Tells you when the window holding this view opens and closes. SwiftUI keeps
/// the Settings window's views alive after it closes, so onDisappear isn't
/// enough to know it's gone.
struct WindowLifecycle: NSViewRepresentable {
    let onChange: (_ isOpen: Bool) -> Void

    func makeNSView(context: Context) -> WatcherView {
        WatcherView(onChange: onChange)
    }

    func updateNSView(_ view: WatcherView, context: Context) {
        view.onChange = onChange
    }

    final class WatcherView: NSView {
        var onChange: (Bool) -> Void
        private var observers: [NSObjectProtocol] = []

        init(onChange: @escaping (Bool) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }
            let center = NotificationCenter.default
            let open: [Notification.Name] = [NSWindow.didBecomeKeyNotification, NSWindow.didDeminiaturizeNotification]
            let closed: [Notification.Name] = [NSWindow.willCloseNotification, NSWindow.didMiniaturizeNotification]
            for name in open {
                observers.append(center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.onChange(true) }
                })
            }
            for name in closed {
                observers.append(center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.onChange(false) }
                })
            }
            onChange(window.isVisible)
        }
    }
}
