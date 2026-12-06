//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//
import AppKit

// Prestream icon: a dark square (macOS adds the rounded corners) with the black notch hanging from its top edge,
// showing lines of text with one word highlighted, like the app while you read.
func render(size px: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    let cg = context.cgContext
    let s = CGFloat(px) / 1024
    cg.scaleBy(x: s, y: s)
    // Full bleed: the artwork was laid out on Apple's 824-point tile; stretch
    // that tile to the whole square. macOS 26+ rounds the corners itself, and
    // puts icons that come with their own rounded tile (transparent margin)
    // on a light plate, which looks white in the Dock.
    cg.scaleBy(x: 1024 / 824, y: 1024 / 824)
    cg.translateBy(x: -100, y: -100)

    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = NSBezierPath(rect: tile)

    cg.saveGState()
    tilePath.addClip()
    NSGradient(colors: [NSColor(red: 0.20, green: 0.25, blue: 0.48, alpha: 1),
                        NSColor(red: 0.05, green: 0.06, blue: 0.12, alpha: 1)])!
        .draw(in: tile, angle: -90)
    // Blue glow under the notch.
    let glow = NSGradient(colors: [NSColor(red: 0.04, green: 0.52, blue: 1, alpha: 0.55), .clear])!
    glow.draw(fromCenter: CGPoint(x: 512, y: 540), radius: 0, toCenter: CGPoint(x: 512, y: 540), radius: 400, options: [])

    // The notch: flat on the top edge, curved shoulders, rounded bottom.
    let top: CGFloat = 924, width: CGFloat = 470, height: CGFloat = 330
    let shoulder: CGFloat = 56, bottom: CGFloat = 90
    let left = 512 - width / 2 + shoulder, right = 512 + width / 2 - shoulder, base = top - height
    // A round corner from the current point to `end`, bending around `corner`.
    func corner(_ path: NSBezierPath, to end: CGPoint, via corner: CGPoint) {
        let start = path.currentPoint
        path.curve(to: end,
                   controlPoint1: CGPoint(x: start.x + (corner.x - start.x) * 0.55, y: start.y + (corner.y - start.y) * 0.55),
                   controlPoint2: CGPoint(x: end.x + (corner.x - end.x) * 0.55, y: end.y + (corner.y - end.y) * 0.55))
    }
    let notch = NSBezierPath()
    notch.move(to: CGPoint(x: left - shoulder, y: top))
    corner(notch, to: CGPoint(x: left, y: top - shoulder), via: CGPoint(x: left, y: top))
    notch.line(to: CGPoint(x: left, y: base + bottom))
    corner(notch, to: CGPoint(x: left + bottom, y: base), via: CGPoint(x: left, y: base))
    notch.line(to: CGPoint(x: right - bottom, y: base))
    corner(notch, to: CGPoint(x: right, y: base + bottom), via: CGPoint(x: right, y: base))
    notch.line(to: CGPoint(x: right, y: top - shoulder))
    corner(notch, to: CGPoint(x: right + shoulder, y: top), via: CGPoint(x: right, y: top))
    notch.close()
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -14), blur: 40, color: NSColor.black.withAlphaComponent(0.6).cgColor)
    NSColor.black.setFill(); notch.fill()
    cg.restoreGState()

    // Camera.
    let camera = CGRect(x: 512 - 15, y: top - 62, width: 30, height: 30)
    NSColor(white: 0.13, alpha: 1).setFill(); NSBezierPath(ovalIn: camera).fill()
    NSColor(red: 0.15, green: 0.2, blue: 0.4, alpha: 1).setFill(); NSBezierPath(ovalIn: camera.insetBy(dx: 9, dy: 9)).fill()

    // Text lines: read, current (with the highlighted word), upcoming.
    func bar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ color: NSColor) {
        color.setFill()
        NSBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: 34), xRadius: 17, yRadius: 17).fill()
    }
    let x0 = left + 40
    bar(x0, top - 136, 170, NSColor(white: 1, alpha: 0.28))
    bar(x0 + 190, top - 136, 100, NSColor(white: 1, alpha: 0.28))
    // highlighted word
    NSColor(red: 0.04, green: 0.52, blue: 1, alpha: 1).setFill()
    NSBezierPath(roundedRect: CGRect(x: x0 - 14, y: top - 218, width: 158, height: 62), xRadius: 22, yRadius: 22).fill()
    bar(x0 + 6, top - 204, 118, .white)
    bar(x0 + 164, top - 204, 126, NSColor(white: 1, alpha: 0.92))
    bar(x0, top - 272, 216, NSColor(white: 1, alpha: 0.92))
    bar(x0 + 236, top - 272, 54, NSColor(white: 1, alpha: 0.92))
    cg.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let out = CommandLine.arguments[1]
let sizes: [(String, Int)] = [("16", 16), ("16@2x", 32), ("32", 32), ("32@2x", 64), ("128", 128),
                              ("128@2x", 256), ("256", 256), ("256@2x", 512), ("512", 512), ("512@2x", 1024)]
for (name, px) in sizes {
    try! render(size: px).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: "\(out)/icon_\(name).png"))
}
print("done")
