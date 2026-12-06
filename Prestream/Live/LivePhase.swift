//
//  LivePhase.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import SwiftUI

/// Where the live session is: what the glass notch shows right now.
enum LivePhase: Equatable {
    case idle
    case intro      // you read your introduction
    case listening  // the others are asking; Prestream collects the question
    case thinking   // the question went to the model
    case answer     // you read the answer

    var title: String {
        switch self {
        case .idle: "Ready"
        case .intro: "Your intro"
        case .listening: "Listening"
        case .thinking: "Writing your answer"
        case .answer: "Answer ready"
        }
    }

    var tint: Color {
        switch self {
        case .idle: .secondary
        case .intro: .blue
        case .listening: .green
        case .thinking: .orange
        case .answer: .mint
        }
    }

    var symbol: String {
        switch self {
        case .idle: "circle"
        case .intro: "person.wave.2"
        case .listening: "waveform"
        case .thinking: "sparkles"
        case .answer: "text.bubble"
        }
    }
}
