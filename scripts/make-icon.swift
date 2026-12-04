// Draws the app icon (a black notch island holding a note, on yellow) and writes Resources/AppIcon.icns.
// Run: swift scripts/make-icon.swift
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func roundedRect(_ r: NSRect, tl: CGFloat, tr: CGFloat, bl: CGFloat, br: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: r.minX + bl, y: r.minY))
    p.line(to: NSPoint(x: r.maxX - br, y: r.minY))
    p.appendArc(withCenter: NSPoint(x: r.maxX - br, y: r.minY + br), radius: br, startAngle: 270, endAngle: 360)
    p.line(to: NSPoint(x: r.maxX, y: r.maxY - tr))
    p.appendArc(withCenter: NSPoint(x: r.maxX - tr, y: r.maxY - tr), radius: tr, startAngle: 0, endAngle: 90)
    p.line(to: NSPoint(x: r.minX + tl, y: r.maxY))
    p.appendArc(withCenter: NSPoint(x: r.minX + tl, y: r.maxY - tl), radius: tl, startAngle: 90, endAngle: 180)
    p.line(to: NSPoint(x: r.minX, y: r.minY + bl))
    p.appendArc(withCenter: NSPoint(x: r.minX + bl, y: r.minY + bl), radius: bl, startAngle: 180, endAngle: 270)
    p.close()
    return p
}

func drawIcon(size: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)

    // macOS icon grid: 824 pt body inside a 1024 canvas.
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

    NSGraphicsContext.saveGraphicsState()
    let drop = NSShadow()
    drop.shadowColor = color(0x000000, 0.28)
    drop.shadowBlurRadius = 24
    drop.shadowOffset = NSSize(width: 0, height: -10)
    drop.set()
    color(0xFFD60A).setFill()
    squircle.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    squircle.addClip()
    NSGradient(starting: color(0xFFE566), ending: color(0xFFC400))!.draw(in: body, angle: -90)

    // The island: notch row at the top edge, note body opening below it.
    let island = NSBezierPath()
    island.append(roundedRect(NSRect(x: 352, y: 780, width: 320, height: 200), tl: 0, tr: 0, bl: 0, br: 0))
    island.append(roundedRect(NSRect(x: 212, y: 300, width: 600, height: 490), tl: 56, tr: 56, bl: 96, br: 96))
    // Concave fillets where the notch row meets the body.
    for (x, dir) in [(352.0, -1.0), (672.0, 1.0)] {
        let f = NSBezierPath()
        f.move(to: NSPoint(x: x, y: 830))
        f.line(to: NSPoint(x: x, y: 790))
        f.line(to: NSPoint(x: x + dir * 40, y: 790))
        f.curve(to: NSPoint(x: x, y: 830), controlPoint1: NSPoint(x: x + dir * 18, y: 790), controlPoint2: NSPoint(x: x, y: 808))
        f.close()
        island.append(f)
    }
    NSGraphicsContext.saveGraphicsState()
    let lift = NSShadow()
    lift.shadowColor = color(0x000000, 0.3)
    lift.shadowBlurRadius = 30
    lift.shadowOffset = NSSize(width: 0, height: -14)
    lift.set()
    color(0x0B0B0C).setFill()
    island.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Note lines: a pinned first line, then two quieter ones.
    color(0xFFD60A).setFill()
    NSBezierPath(ovalIn: NSRect(x: 268, y: 652, width: 50, height: 50)).fill()
    color(0xF5F5F7).setFill()
    NSBezierPath(roundedRect: NSRect(x: 346, y: 658, width: 380, height: 38), xRadius: 19, yRadius: 19).fill()
    color(0xF5F5F7, 0.42).setFill()
    NSBezierPath(roundedRect: NSRect(x: 268, y: 562, width: 488, height: 34), xRadius: 17, yRadius: 17).fill()
    NSBezierPath(roundedRect: NSRect(x: 268, y: 476, width: 340, height: 34), xRadius: 17, yRadius: 17).fill()
    // Resize grip.
    color(0xF5F5F7, 0.3).setFill()
    NSBezierPath(roundedRect: NSRect(x: 452, y: 352, width: 120, height: 18), xRadius: 9, yRadius: 9).fill()

    NSGraphicsContext.restoreGraphicsState()

    // Faint rim so the yellow edge reads on light backgrounds.
    color(0x000000, 0.08).setStroke()
    squircle.lineWidth = 2
    squircle.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let iconset = root.appendingPathComponent("build/AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        let png = drawIcon(size: base * scale).representation(using: .png, properties: [:])!
        try png.write(to: iconset.appendingPathComponent(name))
    }
}
try drawIcon(size: 1024).representation(using: .png, properties: [:])!
    .write(to: root.appendingPathComponent("build/AppIcon-preview.png"))

let out = root.appendingPathComponent("Resources/AppIcon.icns")
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", out.path]
try task.run()
task.waitUntilExit()
print(task.terminationStatus == 0 ? "Wrote \(out.path)" : "iconutil failed")
