// Draws the CopyMany app icon as a 1024×1024 PNG: three numbered cards, pasted in order.
// Usage: swift scripts/make-icon.swift <output.png> [--mark]
// --mark leaves out the Dock margin and shadow, for favicons and avatars.
import AppKit

let side = 1024
let output = CommandLine.arguments.dropFirst().first ?? "icon_1024.png"
let markOnly = CommandLine.arguments.contains("--mark")

guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let yellow = NSColor(srgbRed: 1.0, green: 0.816, blue: 0.180, alpha: 1)
let ink = NSColor(srgbRed: 0.086, green: 0.086, blue: 0.102, alpha: 1)

if markOnly {
    let t = NSAffineTransform()
    t.scale(by: 1024.0 / 824.0)
    t.translateX(by: -100, yBy: -100)
    t.concat()
}

let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)
NSGraphicsContext.saveGraphicsState()
if !markOnly {
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
}
yellow.setFill()
bodyPath.fill()
NSGraphicsContext.restoreGraphicsState()

func number(_ text: String, size: CGFloat, color: NSColor, center: NSPoint) {
    let base = NSFont.systemFont(ofSize: size, weight: .heavy)
    let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    let string = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
    let line = CTLineCreateWithAttributedString(string)
    let context = NSGraphicsContext.current!.cgContext
    context.textPosition = .zero  // bounds are measured from here
    let bounds = CTLineGetImageBounds(line, context)
    context.textPosition = CGPoint(x: center.x - bounds.midX, y: center.y - bounds.midY)
    CTLineDraw(line, context)
}

let cardSide: CGFloat = 384
let step: CGFloat = 116
let start = NSPoint(x: 512 - (cardSide + 2 * step) / 2, y: 512 - (cardSide + 2 * step) / 2)

// Back to front: 3, 2, 1. Each card is cut away from the one behind it by a yellow edge.
for index in [2, 1, 0] {
    let rect = NSRect(x: start.x + CGFloat(index) * step, y: start.y + CGFloat(index) * step,
                      width: cardSide, height: cardSide)
    let gap: CGFloat = 22
    yellow.setFill()
    NSBezierPath(roundedRect: rect.insetBy(dx: -gap, dy: -gap), xRadius: 78 + gap, yRadius: 78 + gap).fill()
    ink.setFill()
    NSBezierPath(roundedRect: rect, xRadius: 78, yRadius: 78).fill()
    if index == 0 {
        number("1", size: 290, color: yellow, center: NSPoint(x: rect.midX - 6, y: rect.midY))
    } else {
        number("\(index + 1)", size: 92, color: yellow, center: NSPoint(x: rect.maxX - 62, y: rect.maxY - 60))
    }
}

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
