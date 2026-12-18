import AppKit
import Carbon.HIToolbox

/// Paste Queue: copy A, B, C, then each ⌘V pastes the next one in order.
///
/// The clipboard always holds the head of the queue. When we see the user press ⌘V
/// in another app, we wait for that app to read the clipboard and then load the next item.
@MainActor
final class PasteQueue: ObservableObject {
    static let shared = PasteQueue()

    @Published private(set) var isActive = false
    @Published private(set) var items: [ClipItem] = []

    private var keyMonitor: Any?

    func toggle() {
        isActive ? stop(announce: true) : start()
    }

    /// Starts the queue with items already picked from the history.
    func start(with picked: [ClipItem]) {
        guard let head = picked.first else { return }
        if isActive { stop(announce: false) }
        start(announce: false)
        guard isActive else { return }
        items = picked
        PasteService.copy(head)
        Toast.show("\(picked.count) items queued",
                   subtitle: "Press ⌘V once for each item", symbol: "list.number")
    }

    func start(announce: Bool = true) {
        guard Permissions.isTrusted else {
            Permissions.prompt()
            Toast.show("Paste Queue needs Accessibility access",
                       subtitle: "Turn on CopyMany in System Settings › Privacy & Security › Accessibility",
                       symbol: "exclamationmark.triangle.fill")
            return
        }
        items = []
        isActive = true
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { PasteQueue.shared.handle(event) }
        }
        guard announce else { return }
        Toast.show("Paste Queue on",
                   subtitle: "Copy items in order, then paste them one by one with ⌘V",
                   symbol: "list.number")
    }

    func stop(announce: Bool) {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        isActive = false
        items = []
        if announce { Toast.show("Paste Queue off", symbol: "list.number") }
    }

    func captured(_ item: ClipItem) {
        guard isActive else { return }
        items.append(item)
        if items.count > 1, let head = items.first {
            PasteService.copy(head)
        }
    }

    private func handle(_ event: NSEvent) {
        guard isActive, !items.isEmpty, !event.isARepeat else { return }
        let mods = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard mods == .command, event.keyCode == UInt16(kVK_ANSI_V) else { return }
        guard Date().timeIntervalSince(PasteService.lastSyntheticPaste) > 0.4 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.advance()
        }
    }

    private func advance() {
        guard isActive, !items.isEmpty else { return }
        let pasted = items.removeFirst()
        HistoryStore.shared.markUsed(pasted.id)
        if let next = items.first {
            PasteService.copy(next)
        } else {
            stop(announce: false)
            Toast.show("Queue finished", subtitle: "All items pasted", symbol: "checkmark.circle.fill")
        }
    }
}
