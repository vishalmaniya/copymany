import AppKit
import SwiftUI

/// CopyMany's colors and marks. See docs/BRAND.md.
enum Brand {
    /// Marker yellow, #FFD02E. Always carries ink text, never white.
    static let yellow = Color(red: 1.0, green: 0.816, blue: 0.180)
    /// Ink, #16161A.
    static let ink = Color(red: 0.086, green: 0.086, blue: 0.102)

    static let tagline = "Copy many. Paste in order."
    static let website = URL(string: "https://github.com/vishalmaniya/copymany")!
    static let releases = URL(string: "https://github.com/vishalmaniya/copymany/releases/latest")!

    /// The menu bar mark: three stepped cards, the front one solid.
    static let menuBarIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let card = NSSize(width: 9, height: 10.5)
            NSBezierPath(roundedRect: NSRect(x: 1.5, y: 1.5, width: card.width, height: card.height),
                         xRadius: 2.2, yRadius: 2.2).fill()
            // Only the visible top and right edges of the two cards behind.
            for step in [CGFloat(3), 6] {
                let left = 1.5 + step, bottom = 1.5 + step
                let right = left + card.width - 0.6, top = bottom + card.height - 0.6
                let edge = NSBezierPath()
                edge.move(to: NSPoint(x: left + 0.4, y: top))
                edge.line(to: NSPoint(x: right - 2, y: top))
                edge.curve(to: NSPoint(x: right, y: top - 2),
                           controlPoint1: NSPoint(x: right - 0.9, y: top), controlPoint2: NSPoint(x: right, y: top - 0.9))
                edge.line(to: NSPoint(x: right, y: bottom + 0.4))
                edge.lineWidth = 1.4
                edge.lineCapStyle = .round
                edge.stroke()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "CopyMany"
        return image
    }()
}

/// The numbered square that shows an item's place in the paste order.
struct OrderBadge: View {
    let number: Int
    var inverted = false

    var body: some View {
        Text("\(number)")
            .font(.system(size: 11.5, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(inverted ? Brand.yellow : Brand.ink)
            .frame(minWidth: 20, minHeight: 20)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(inverted ? Brand.ink : Brand.yellow))
            .accessibilityLabel("Number \(number) in paste order")
    }
}
