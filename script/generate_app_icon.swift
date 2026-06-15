import AppKit
import Foundation

// Generates the OWLMsg app icon as a full .iconset directory.
// Usage: swift generate_app_icon.swift <output.iconset-dir>
// Theme: an owl whose face sits inside a chat bubble — owl + messaging.

guard CommandLine.arguments.count == 2 else {
    fputs("usage: generate_app_icon.swift <output.iconset-dir>\n", stderr)
    exit(2)
}
let outDir = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
    NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: 1)
}

let bgTop = color(40, 170, 255)     // light blue
let bgMid = color(92, 104, 255)     // blue-violet
let bgBot = color(176, 75, 255)     // purple
let bubbleWhite = NSColor.white
let eyeBlue = color(58, 120, 255)
let pupil = color(24, 32, 74)
let beak = color(255, 178, 44)

func drawIcon(pixel S: CGFloat) -> Data? {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(S), pixelsHigh: Int(S),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ), let ctx = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx

    // Rounded-rect (squircle-ish) gradient background.
    let rect = NSRect(x: 0, y: 0, width: S, height: S)
    let bg = NSBezierPath(roundedRect: rect, xRadius: S * 0.225, yRadius: S * 0.225)
    NSGradient(colors: [bgTop, bgMid, bgBot])?.draw(in: bg, angle: -55)

    // Chat bubble.
    let bw = S * 0.64, bh = S * 0.52
    let bx = (S - bw) / 2, by = S * 0.30
    let bubble = NSBezierPath(roundedRect: NSRect(x: bx, y: by, width: bw, height: bh),
                              xRadius: S * 0.15, yRadius: S * 0.15)
    // Bubble tail (bottom-left).
    let tail = NSBezierPath()
    tail.move(to: NSPoint(x: bx + bw * 0.20, y: by + S * 0.02))
    tail.line(to: NSPoint(x: bx + bw * 0.07, y: by - S * 0.11))
    tail.line(to: NSPoint(x: bx + bw * 0.44, y: by + S * 0.02))
    tail.close()
    // Ear tufts (owl).
    func ear(centerX cx: CGFloat) -> NSBezierPath {
        let t = NSBezierPath()
        let topY = by + bh
        t.move(to: NSPoint(x: cx - S * 0.055, y: topY - S * 0.02))
        t.line(to: NSPoint(x: cx, y: topY + S * 0.085))
        t.line(to: NSPoint(x: cx + S * 0.055, y: topY - S * 0.02))
        t.close()
        return t
    }
    bubbleWhite.setFill()
    ear(centerX: bx + bw * 0.34).fill()
    ear(centerX: bx + bw * 0.66).fill()
    bubble.fill()
    tail.fill()

    // Owl eyes.
    let eyeR = S * 0.125
    let eyeY = by + bh * 0.54
    for cx in [bx + bw * 0.34, bx + bw * 0.66] {
        let outer = NSBezierPath(ovalIn: NSRect(x: cx - eyeR, y: eyeY - eyeR, width: eyeR * 2, height: eyeR * 2))
        eyeBlue.setFill(); outer.fill()
        let pr = eyeR * 0.52
        let pupilPath = NSBezierPath(ovalIn: NSRect(x: cx - pr, y: eyeY - pr, width: pr * 2, height: pr * 2))
        pupil.setFill(); pupilPath.fill()
        let hr = eyeR * 0.18
        let hx = cx + pr * 0.35, hy = eyeY + pr * 0.35
        let hi = NSBezierPath(ovalIn: NSRect(x: hx - hr, y: hy - hr, width: hr * 2, height: hr * 2))
        bubbleWhite.setFill(); hi.fill()
    }

    // Beak between/below the eyes.
    let bkx = bx + bw * 0.50
    let bky = eyeY - eyeR * 0.95
    let beakPath = NSBezierPath()
    beakPath.move(to: NSPoint(x: bkx - S * 0.045, y: bky))
    beakPath.line(to: NSPoint(x: bkx + S * 0.045, y: bky))
    beakPath.line(to: NSPoint(x: bkx, y: bky - S * 0.075))
    beakPath.close()
    beak.setFill(); beakPath.fill()

    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])
}

// macOS iconset: (logical size, scale) -> filename.
let entries: [(Int, Int, String)] = [
    (16, 1, "icon_16x16.png"),
    (16, 2, "icon_16x16@2x.png"),
    (32, 1, "icon_32x32.png"),
    (32, 2, "icon_32x32@2x.png"),
    (128, 1, "icon_128x128.png"),
    (128, 2, "icon_128x128@2x.png"),
    (256, 1, "icon_256x256.png"),
    (256, 2, "icon_256x256@2x.png"),
    (512, 1, "icon_512x512.png"),
    (512, 2, "icon_512x512@2x.png")
]

for (size, scale, name) in entries {
    guard let data = drawIcon(pixel: CGFloat(size * scale)) else {
        fputs("failed to render \(name)\n", stderr); exit(1)
    }
    try data.write(to: outDir.appendingPathComponent(name))
}
fputs("wrote \(entries.count) icon images to \(outDir.path)\n", stderr)
