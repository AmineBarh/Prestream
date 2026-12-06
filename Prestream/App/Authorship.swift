//
//  Authorship.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import AppKit

/// Who made Prestream.
///
/// The author is written on purpose in several places: here, in the About window,
/// in the app's copyright string (Info.plist), in LICENSE and NOTICE, and in the
/// header of every source file. Under the Apache License 2.0, anyone who shares a
/// copy or a changed version must keep these notices (LICENSE, section 4).
enum Authorship {
    static let author = "Mohamed Amine Barhoumi"
    static let handle = "AmineBarh"
    static let year = "2026"
    static let license = "Apache-2.0"
    static let repository = URL(string: "https://github.com/AmineBarh/Prestream")!

    static var copyright: String { "Copyright \(year) \(author)" }
    static var line: String { "Prestream is open source (\(license)). Made by \(author)." }

    /// The text of the About window, under the app's name.
    static var credits: NSAttributedString {
        let text = NSMutableAttributedString(
            string: "Made by \(author) (\(handle)).\nOpen source under the \(license) license.\n",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor])
        text.append(NSAttributedString(
            string: repository.absoluteString,
            attributes: [.font: NSFont.systemFont(ofSize: 11), .link: repository]))
        return text
    }
}
