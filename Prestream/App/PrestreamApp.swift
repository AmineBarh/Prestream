//
//  PrestreamApp.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import SwiftUI

@main
struct PrestreamApp: App {
    @State private var session = LiveSession()
    @State private var notch = NotchPanelController()

    var body: some Scene {
        WindowGroup("Prestream", id: "home") {
            HomeView(session: session)
                .frame(minWidth: 560, minHeight: 460)
                .onAppear { notch.attach(to: session) }
        }
        .defaultSize(width: 720, height: 720)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Prestream") {
                    NSApplication.shared.orderFrontStandardAboutPanel(options: [
                        .credits: Authorship.credits,
                        NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): Authorship.copyright,
                    ])
                }
            }
            CommandMenu("Session") {
                Button("Start Session") { session.start() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(session.isRunning)

                Button("Send Question") { session.sendQuestion() }
                    .keyboardShortcut("k", modifiers: .command)
                    .disabled(session.phase != .listening)

                Button(session.isPaused ? "Resume Reading" : "Pause Reading") { session.togglePause() }
                    .keyboardShortcut("p", modifiers: [.command, .shift])
                    .disabled(!session.isReading)

                Divider()

                Button("Stop Session") { session.stop() }
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(!session.isRunning)
            }
        }

        Settings {
            NotchSettingsView(style: notch.style)
        }
    }
}
