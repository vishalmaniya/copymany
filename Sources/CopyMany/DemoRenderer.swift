#if DEBUG
import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Draws the README and website screenshots from sample data (`make screenshots`).
/// Debug builds only. It never reads the clipboard or the real history.
@MainActor
enum DemoRenderer {
    private static let scale: CGFloat = 2
    private static let yellow = NSColor(srgbRed: 1.0, green: 0.816, blue: 0.180, alpha: 1)
    private static let ink = NSColor(srgbRed: 0.086, green: 0.086, blue: 0.102, alpha: 1)

    static func run(output: URL) {
        NSApplication.shared.setActivationPolicy(.prohibited)
        NSApp.applicationIconImage = NSImage(contentsOfFile: "Resources/AppIcon.icns")
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        seed()
        let store = HistoryStore.shared
        func id(_ s: String) -> UUID { store.items.first { $0.title.hasPrefix(s) || ($0.text ?? "").hasPrefix(s) }!.id }
        let dark = NSAppearance(named: .darkAqua)!, light = NSAppearance(named: .aqua)!

        func model(_ setup: (PanelModel) -> Void = { _ in }) -> PanelModel {
            let m = PanelModel(); setup(m); return m
        }
        let picks = ["Alex Morgan", "alex.morgan", "221 Harbor"]

        write(panel(model { m in picks.forEach { m.togglePick(id($0)) }; m.selectedID = id("221 Harbor") }, light), to: output, "01-pick-several")
        write(panel(model { $0.query = "invoice" }, light), to: output, "02-search-images")
        write(panel(model(), dark), to: output, "03-dark")
        write(panel(model { $0.filter = .pinned }, light), to: output, "04-snippets")
        let welcome = render(AnyView(WelcomeView(close: {})), NSSize(width: 480, height: 560), light, fit: true)
        write(framed(welcome, radius: 12), to: output, "05-welcome")

        // README animation: open, pick three, paste.
        var frames: [(CGImage, Double)] = []
        frames.append((captioned(shot(model(), light), "Press ⇧⌘V"), 1.4))
        for n in 1...3 {
            let m = model { m in picks.prefix(n).forEach { m.togglePick(id($0)) }; m.selectedID = id(picks[n - 1]) }
            frames.append((captioned(shot(m, light), "⌘-click in the order you want"), n == 3 ? 1.3 : 0.75))
        }
        frames.append((captioned(render(AnyView(PastedNote(lines: store.demoTexts(picks.map(id)))), PanelController.size, light), "Press ↩. All pasted, in order."), 2.4))
        writeGIF(frames, to: output.appendingPathComponent("demo.gif"))
        previousCopy(output, light)
    }

    /// Copy one thing, then copy something else, then paste the first. Runs last because it adds items.
    private static func previousCopy(_ output: URL, _ light: NSAppearance) {
        let tracking = "1Z 4F7 208 63 1140 5526", lunch = "Tuesday 12:30, the cafe downstairs"
        func note(_ title: String, _ lines: [String], highlight: String? = nil) -> CGImage {
            render(AnyView(DemoNote(title: title, lines: lines, highlight: highlight)), PanelController.size, light)
        }
        let store = HistoryStore.shared
        for (text, app, bundle, minutes) in [(tracking, "Mail", "com.apple.mail", 2.0), (lunch, "Notes", "com.apple.Notes", 0)] {
            var item = ClipItem(kind: .text, text: text, contentHash: text)
            item.sourceAppName = app
            item.sourceBundleID = bundle
            item.copiedAt = Date().addingTimeInterval(-minutes * 60)
            store.add(item)
        }
        let open = PanelModel()
        let chosen = PanelModel()
        chosen.selectedID = store.items.first { $0.text == tracking }?.id
        let panelFrame = captioned(shot(chosen, light), "Press ⌘2 to paste the one before")
        writeGIF([
            (captioned(note("Your order has shipped", ["Tracking number", tracking], highlight: tracking), "Copy a tracking number"), 1.7),
            (captioned(note("Team lunch", ["When and where", lunch], highlight: lunch), "Then copy something else"), 1.7),
            (captioned(shot(open, light), "Need the first one? Press ⇧⌘V"), 1.6),
            (panelFrame, 1.5),
            (captioned(note("Message to Sam", ["Here's the tracking number:", tracking]), "It was never lost"), 2.4),
        ], to: output.appendingPathComponent("previous-copy.gif"))
        write(panelFrame, to: output, "06-previous-copy")
    }

    // MARK: Sample data

    private static func seed() {
        let store = HistoryStore.shared
        store.clear(keepPinned: false)
        func add(_ kind: ClipKind, _ text: String, _ app: String, _ bundle: String, minutes: Double, pinned: Bool = false, name: String? = nil) {
            var item = ClipItem(kind: kind, text: text, contentHash: UUID().uuidString)
            if kind == .file { item.filePaths = [text] }
            item.sourceAppName = app
            item.sourceBundleID = bundle
            item.copiedAt = Date().addingTimeInterval(-minutes * 60)
            item.pinned = pinned
            item.name = name
            store.add(item)
        }
        add(.text, "Thanks for getting in touch! I'll look into this today and reply by tomorrow morning.", "Mail", "com.apple.mail", minutes: 1500, pinned: true, name: "Support reply")
        add(.text, "SELECT id, email, created_at\nFROM users\nWHERE created_at > now() - interval '7 days'\nORDER BY created_at DESC;", "Terminal", "com.apple.Terminal", minutes: 300, pinned: true, name: "New users this week")
        add(.text, "git fetch origin && git rebase origin/main", "Terminal", "com.apple.Terminal", minutes: 62)
        add(.link, "https://developer.apple.com/design/human-interface-guidelines", "Safari", "com.apple.Safari", minutes: 31)
        if let png = invoicePNG(), let saved = store.saveImage(png) {
            var item = ClipItem(kind: .image, imageFile: saved.name, imageWidth: saved.width, imageHeight: saved.height, contentHash: "invoice")
            item.sourceAppName = "Preview"
            item.sourceBundleID = "com.apple.Preview"
            item.copiedAt = Date().addingTimeInterval(-18 * 60)
            // Real recognition, not a canned string.
            item.ocrText = store.imageURL(for: item).flatMap(TextRecognizer.recognize)
            store.add(item)
        }
        add(.text, "221 Harbor Street, Portland, OR 97209", "Notes", "com.apple.Notes", minutes: 6)
        add(.text, "alex.morgan@example.com", "Mail", "com.apple.mail", minutes: 4)
        add(.text, "Alex Morgan", "Contacts", "com.apple.AddressBook", minutes: 3)
    }

    private static func invoicePNG() -> Data? {
        let view = VStack(alignment: .leading, spacing: 16) {
            Text("Invoice 2071").font(.system(size: 34, weight: .bold))
            Text("Northwind Studio").font(.system(size: 18)).foregroundStyle(.gray)
            Divider()
            HStack { Text("Design review"); Spacer(); Text("$120.00") }
            HStack { Text("Icon set"); Spacer(); Text("$64.50") }
            Divider()
            HStack { Text("Total").bold(); Spacer(); Text("$184.50").bold() }
        }
        .font(.system(size: 20)).foregroundStyle(.black).padding(40).frame(width: 560, height: 360).background(Color.white)
        guard let image = render(AnyView(view), NSSize(width: 560, height: 360), NSAppearance(named: .aqua)!) as CGImage? else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    // MARK: Drawing

    private static func shot(_ model: PanelModel, _ appearance: NSAppearance) -> CGImage {
        render(AnyView(PanelView(model: model, onPick: { _, _ in }, onPastePicked: {}, onQueuePicked: {},
                                 onEdit: { _ in }, onOpenSettings: {})), PanelController.size, appearance)
    }

    private static func panel(_ model: PanelModel, _ appearance: NSAppearance) -> CGImage {
        framed(shot(model, appearance), radius: 16)
    }

    private static func render(_ view: AnyView, _ size: NSSize, _ appearance: NSAppearance, fit: Bool = false) -> CGImage {
        let host = NSHostingView(rootView: view)
        host.appearance = appearance
        let size = fit ? host.fittingSize : size
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = appearance
        window.contentView = host
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        window.makeFirstResponder(nil)
        hideVibrancy(in: host)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        // Window vibrancy isn't part of the view, so put a plain window color behind it.
        let isDark = appearance.name == .darkAqua
        return draw(size) { _ in
            (isDark ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.97, alpha: 1)).setFill()
            NSRect(origin: .zero, size: size).fill()
            rep.draw(in: NSRect(origin: .zero, size: size), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
        }
    }

    private static func hideVibrancy(in view: NSView) {
        if view is NSVisualEffectView { view.isHidden = true }
        view.subviews.forEach(hideVibrancy)
    }

    private static func framed(_ image: CGImage, radius: CGFloat, caption: String? = nil) -> CGImage {
        let inner = NSSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
        let pad: CGFloat = 56, top: CGFloat = caption == nil ? 56 : 96
        let size = NSSize(width: inner.width + pad * 2, height: inner.height + pad + top)
        return draw(size) { _ in
            yellow.setFill()
            NSRect(origin: .zero, size: size).fill()
            let rect = NSRect(x: pad, y: pad, width: inner.width, height: inner.height)
            let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor(srgbRed: 0.35, green: 0.25, blue: 0, alpha: 0.35)
            shadow.shadowBlurRadius = 34
            shadow.shadowOffset = NSSize(width: 0, height: -14)
            shadow.set()
            NSColor.white.setFill()
            path.fill()
            NSGraphicsContext.restoreGraphicsState()
            NSGraphicsContext.saveGraphicsState()
            path.addClip()
            NSImage(cgImage: image, size: inner).draw(in: rect)
            NSGraphicsContext.restoreGraphicsState()
            if let caption {
                let text = NSAttributedString(string: caption, attributes: [.font: NSFont.systemFont(ofSize: 27, weight: .heavy), .foregroundColor: ink])
                text.draw(at: NSPoint(x: pad, y: size.height - 69))
            }
        }
    }

    private static func captioned(_ image: CGImage, _ caption: String) -> CGImage { framed(image, radius: 16, caption: caption) }

    private static func draw(_ size: NSSize, _ body: (NSGraphicsContext) -> Void) -> CGImage {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        let context = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        body(context)
        NSGraphicsContext.restoreGraphicsState()
        return rep.cgImage!
    }

    private static func write(_ image: CGImage, to folder: URL, _ name: String) {
        let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        try? data?.write(to: folder.appendingPathComponent(name + ".png"))
        print("Wrote \(name).png")
    }

    private static func writeGIF(_ frames: [(CGImage, Double)], to url: URL) {
        guard let target = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else { return }
        CGImageDestinationSetProperties(target, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for (image, delay) in frames {
            CGImageDestinationAddImage(target, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
        }
        print(CGImageDestinationFinalize(target) ? "Wrote \(url.lastPathComponent)" : "Couldn't write \(url.lastPathComponent)")
    }
}

private extension HistoryStore {
    func demoTexts(_ ids: [UUID]) -> [String] { ids.compactMap { id in items.first { $0.id == id }?.text } }
}

/// A plain document, with one line optionally shown as selected text.
private struct DemoNote: View {
    let title: String
    let lines: [String]
    let highlight: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.system(size: 26, weight: .bold)).padding(.bottom, 6)
            ForEach(lines, id: \.self) { line in
                Text(line).font(.system(size: 20))
                    .background(line == highlight ? Color(red: 0.70, green: 0.84, blue: 1) : .clear)
            }
            Spacer()
        }
        .foregroundStyle(.black)
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white)
    }
}

private struct PastedNote: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ship to").font(.system(size: 26, weight: .bold)).padding(.bottom, 6)
            ForEach(lines, id: \.self) { Text($0).font(.system(size: 20)) }
            Spacer()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white)
    }
}
#endif
