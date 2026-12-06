//
//  NotchSettingsView.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import SwiftUI

/// Settings › Notch: size, text and position. The notch shows sample text
/// while this window is open, so you see each change as you make it.
struct NotchSettingsView: View {
    @Bindable var style: NotchStyle

    var body: some View {
        Form {
            Section {
                slider("Width", value: $style.width, in: NotchStyle.widthRange, step: 10, unit: "pt")
                LabeledContent("Lines of text") {
                    HStack(spacing: 8) {
                        Text("\(style.lines)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Stepper("Lines of text", value: $style.lines, in: NotchStyle.linesRange)
                            .labelsHidden()
                    }
                }
                slider("Text size", value: $style.textSize, in: NotchStyle.textSizeRange, step: 1, unit: "pt")
            } header: {
                Text("Size")
            }

            Section {
                slider("Left – right", value: $style.horizontalOffset, in: NotchStyle.horizontalRange, step: 10, unit: "pt")
                slider("From the top", value: $style.verticalOffset, in: NotchStyle.verticalRange, step: 10, unit: "pt")
            } header: {
                Text("Position")
            } footer: {
                Text((style.isAttached
                      ? "At 0 from the top, it hangs from the top edge like the camera notch."
                      : "Moved down from the top, it floats as a card.")
                     + " You can also drag the notch itself. Keep it close to the camera so your eyes stay near it.")
            }

            Section {
                HStack {
                    Spacer()
                    Button("Reset to Default", action: style.reset)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .background(WindowLifecycle { isOpen in style.isPreviewing = isOpen })
        .onDisappear { style.isPreviewing = false }
    }

    private func slider(_ title: String, value: Binding<Double>, in range: ClosedRange<Double>,
                        step: Double, unit: String) -> some View {
        LabeledContent {
            HStack(spacing: 10) {
                Slider(value: value, in: range, step: step)
                    .labelsHidden()
                    .accessibilityLabel(title)
                Text("\(Int(value.wrappedValue)) \(unit)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .trailing)
            }
            .frame(width: 260)
        } label: {
            Text(title)
        }
    }
}
