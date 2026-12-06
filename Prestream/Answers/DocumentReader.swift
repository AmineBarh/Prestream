//
//  DocumentReader.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import AppKit
import PDFKit
import UniformTypeIdentifiers

/// Reads your CV, cover letter and notes as plain text for the model.
/// A CV and a letter fit in the prompt whole, which is more reliable than
/// picking pieces.
nonisolated enum DocumentReader {
    static let types: [UTType] = [.pdf, .plainText, .rtf, .html]
        + ["md", "docx"].compactMap { UTType(filenameExtension: $0) }

    /// Most local models handle this much context comfortably.
    static let characterLimit = 24_000

    static func text(of urls: [URL], limit: Int = characterLimit) -> String {
        let parts = urls.compactMap { url -> String? in
            guard let text = read(url), !text.isEmpty else { return nil }
            return "### \(url.deletingPathExtension().lastPathComponent)\n\(text)"
        }
        return String(parts.joined(separator: "\n\n").prefix(limit))
    }

    static func read(_ url: URL) -> String? {
        let raw: String?
        switch url.pathExtension.lowercased() {
        case "pdf":
            raw = PDFDocument(url: url)?.string
        case "txt", "md":
            raw = try? String(contentsOf: url, encoding: .utf8)
        default:
            raw = (try? NSAttributedString(url: url, options: [:], documentAttributes: nil))?.string
        }
        return raw.map(withoutBlanks).map(clean)
    }

    /// Drops what a template still asks you to write: comments, lines marked
    /// "(to fill)", and sections left with nothing true in them.
    static func withoutBlanks(_ text: String) -> String {
        let uncommented = text.replacingOccurrences(of: "<!--[\\s\\S]*?-->", with: "", options: .regularExpression)
        var sections: [[String]] = [[]]
        for line in uncommented.components(separatedBy: .newlines) where !line.contains("(to fill)") {
            if line.hasPrefix("## ") { sections.append([]) }
            sections[sections.count - 1].append(line)
        }
        return sections.filter { section in
            guard section.first?.hasPrefix("## ") == true else { return true }
            // A heading and its "Good for" line alone say nothing about you.
            return section.dropFirst().contains {
                let line = $0.trimmingCharacters(in: .whitespaces)
                return !line.isEmpty && !line.hasPrefix("Good for")
            }
        }
        .map { $0.joined(separator: "\n") }
        .joined(separator: "\n")
    }

    private static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "[ \t\u{00A0}]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\n\\s*\n+", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
