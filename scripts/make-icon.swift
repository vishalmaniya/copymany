// Draws the ClipStack app icon as a 1024×1024 PNG.
// Usage: swift scripts/make-icon.swift <output.png>
import AppKit

let side = 1024
let output = CommandLine.arguments.dropFirst().first ?? "icon_1024.png"

guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)

NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
shadow.shadowBlurRadius = 28
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()
NSColor.black.setFill()
bodyPath.fill()
NSGraphicsContext.restoreGraphicsState()

let gradient = NSGradient(colors: [
    NSColor(srgbRed: 0.27, green: 0.38, blue: 0.99, alpha: 1),
    NSColor(srgbRed: 0.55, green: 0.30, blue: 0.96, alpha: 1),
    NSColor(srgbRed: 0.80, green: 0.32, blue: 0.86, alpha: 1),
])!
gradient.draw(in: bodyPath, angle: -55)

// Soft top highlight
let highlight = NSGradient(colors: [NSColor.white.withAlphaComponent(0.18), NSColor.white.withAlphaComponent(0)])!
highlight.draw(in: bodyPath, angle: -90)

func card(_ rect: NSRect, alpha: CGFloat, shadowed: Bool = false) -> NSBezierPath {
    let path = NSBezierPath(roundedRect: rect, xRadius: 52, yRadius: 52)
    NSGraphicsContext.saveGraphicsState()
    if shadowed {
        let s = NSShadow()
        s.shadowColor = NSColor(srgbRed: 0.15, green: 0.05, blue: 0.4, alpha: 0.35)
        s.shadowBlurRadius = 30
        s.shadowOffset = NSSize(width: 0, height: -14)
        s.set()
    }
    NSColor.white.withAlphaComponent(alpha).setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
    return path
}

let front = NSRect(x: 262, y: 218, width: 430, height: 500)
_ = card(front.offsetBy(dx: 76, dy: 76), alpha: 0.28)
_ = card(front.offsetBy(dx: 38, dy: 38), alpha: 0.5)
_ = card(front, alpha: 1, shadowed: true)

// Text lines on the front card
let lineColor = NSColor(srgbRed: 0.40, green: 0.33, blue: 0.95, alpha: 1)
let widths: [CGFloat] = [300, 340, 250, 320, 190]
for (i, w) in widths.enumerated() {
    let y = front.maxY - 100 - CGFloat(i) * 72
    let alpha: CGFloat = i == 0 ? 0.95 : 0.28
    lineColor.withAlphaComponent(alpha).setFill()
    NSBezierPath(roundedRect: NSRect(x: front.minX + 56, y: y, width: w, height: 30), xRadius: 15, yRadius: 15).fill()
}

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
