//
//  NotchStyle.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import Foundation
import Observation

private let defaults = UserDefaults.standard

/// How big the notch is and where it sits. Saved between launches.
@Observable
final class NotchStyle {
    static let widthRange: ClosedRange<Double> = 380...900
    static let linesRange: ClosedRange<Int> = 2...8
    static let textSizeRange: ClosedRange<Double> = 13...28
    static let horizontalRange: ClosedRange<Double> = -600...600
    static let verticalRange: ClosedRange<Double> = 0...500

    var width = defaults.object(forKey: "notch.width") as? Double ?? 500 {
        didSet { defaults.set(width, forKey: "notch.width") }
    }
    /// Lines of text you see at once.
    var lines = defaults.object(forKey: "notch.lines") as? Int ?? 3 {
        didSet { defaults.set(lines, forKey: "notch.lines") }
    }
    var textSize = defaults.object(forKey: "notch.textSize") as? Double ?? 16 {
        didSet { defaults.set(textSize, forKey: "notch.textSize") }
    }
    /// Distance from the centre of the screen. Negative moves it left.
    var horizontalOffset = defaults.object(forKey: "notch.x") as? Double ?? 0 {
        didSet { defaults.set(horizontalOffset, forKey: "notch.x") }
    }
    /// Distance from the top of the screen. At 0 it hangs from the top edge.
    var verticalOffset = defaults.object(forKey: "notch.y") as? Double ?? 0 {
        didSet { defaults.set(verticalOffset, forKey: "notch.y") }
    }

    /// Shows the notch with sample text while you adjust it.
    var isPreviewing = false

    /// Hangs from the top edge of the screen, shaped like the notch.
    var isAttached: Bool { verticalOffset < 1 }

    func reset() {
        width = 500
        lines = 3
        textSize = 16
        horizontalOffset = 0
        verticalOffset = 0
    }
}
