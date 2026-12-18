import AppKit
import Carbon.HIToolbox

@MainActor
enum PasteService {
    private(set) static var lastSyntheticPaste = Date.distantPast

    /// Puts an item on the system clipboard without touching history order.
    static func copy(_ item: ClipItem, plain: Bool = false) {
        let pb = NSPasteboard.general
        pb.clearContents()
        switch item.kind {
        case .text, .link:
            if !plain, let rtf = item.rtf { pb.setData(rtf, forType: .rtf) }
            pb.setString(item.text ?? "", forType: .string)
        case .image:
            if plain, let text = item.plainText {
                pb.setString(text, forType: .string)
            } else if let url = HistoryStore.shared.imageURL(for: item), let data = try? Data(contentsOf: url) {
                pb.setData(data, forType: .png)
                if let tiff = NSImage(data: data)?.tiffRepresentation { pb.setData(tiff, forType: .tiff) }
            }
        case .file:
            let paths = item.filePaths ?? []
            if plain {
                pb.setString(paths.joined(separator: "\n"), forType: .string)
            } else {
                pb.writeObjects(paths.map { URL(fileURLWithPath: $0) as NSURL })
            }
        }
        ClipboardMonitor.shared.syncChangeCount()
    }

    /// Puts several items on the clipboard as one. Returns false if they can't be combined,
    /// for example a screenshot together with text.
    static func copyTogether(_ items: [ClipItem], separator: String) -> Bool {
        if items.allSatisfy({ $0.kind == .file }) {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.writeObjects(items.flatMap { $0.filePaths ?? [] }.map { URL(fileURLWithPath: $0) as NSURL })
        } else if let text = joinedText(items, separator: separator) {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(text, forType: .string)
        } else {
            return false
        }
        ClipboardMonitor.shared.syncChangeCount()
        return true
    }

    /// Text and links joined in order, or nil if any item isn't text.
    static func joinedText(_ items: [ClipItem], separator: String) -> String? {
        guard !items.isEmpty, items.allSatisfy({ $0.kind == .text || $0.kind == .link }) else { return nil }
        return items.map { $0.text ?? "" }.joined(separator: separator)
    }

    /// Pastes several items at once, in the order they were picked. A mix that can't be
    /// combined goes to the Paste Queue instead, one ⌘V per item.
    static func pasteTogether(_ items: [ClipItem], copyOnly: Bool) {
        guard copyTogether(items, separator: AppSettings.shared.joinStyle.separator) else {
            PasteQueue.shared.start(with: items)
            return
        }
        finish(copyOnly: copyOnly, label: "Copied \(items.count) items")
    }

    /// Copies the item, moves it to the top of history, then pastes it into the frontmost app.
    static func paste(_ item: ClipItem, plain: Bool = false, copyOnly: Bool = false) {
        copy(item, plain: plain)
        HistoryStore.shared.markUsed(item.id)

        finish(copyOnly: copyOnly, label: "Copied")
    }

    private static func finish(copyOnly: Bool, label: String) {
        if copyOnly || !AppSettings.shared.pasteDirectly {
            Toast.show(label, subtitle: "Press ⌘V to paste", symbol: "doc.on.doc.fill")
            return
        }
        guard Permissions.isTrusted else {
            Toast.show("\(label). Press ⌘V to paste",
                       subtitle: "Allow Accessibility in Settings so CopyMany can paste for you",
                       symbol: "exclamationmark.triangle.fill")
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            sendCommandV()
        }
    }

    static func sendCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        source?.setLocalEventsFilterDuringSuppressionState(
            [.permitLocalMouseEvents, .permitSystemDefinedEvents],
            state: .eventSuppressionStateSuppressionInterval
        )
        let key = CGKeyCode(kVK_ANSI_V)
        let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        lastSyntheticPaste = Date()
        down?.post(tap: .cgSessionEventTap)
        up?.post(tap: .cgSessionEventTap)
    }
}

enum Permissions {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func prompt() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
