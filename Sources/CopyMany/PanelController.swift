import AppKit
import SwiftUI
import Carbon.HIToolbox

/// A floating panel that takes keyboard focus without activating CopyMany,
/// so the app you were typing in stays frontmost and receives the paste.
final class ClipPanel: NSPanel {
    var onResignKey: (() -> Void)?

    init(contentRect: NSRect) {
        super.init(contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }
}

@MainActor
final class PanelModel: ObservableObject {
    @Published var query = "" { didSet { if query != oldValue { selectedID = nil } } }
    @Published var filter: ClipFilter = .all { didSet { if filter != oldValue { selectedID = nil } } }
    @Published var selectedID: UUID?
    @Published private(set) var focusToken = UUID()
    /// Items picked to paste together, in paste order. Picks survive searching and filtering.
    @Published private(set) var picked: [UUID] = []

    var pickedItems: [ClipItem] {
        picked.compactMap { id in HistoryStore.shared.items.first { $0.id == id } }
    }

    func togglePick(_ id: UUID) {
        if let index = picked.firstIndex(of: id) { picked.remove(at: index) } else { picked.append(id) }
    }

    func clearPicks() { picked = [] }

    /// ⇧↓ and ⇧↑: pick the current item, move, and pick the next one.
    func extendPick(_ delta: Int) {
        let items = visibleItems
        guard let current = selected(in: items) else { return }
        if !picked.contains(current.id) { picked.append(current.id) }
        move(delta)
        if let next = selected(in: items), !picked.contains(next.id) { picked.append(next.id) }
    }

    var visibleItems: [ClipItem] {
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        return HistoryStore.shared.items.filter { filter.includes($0) && (terms.isEmpty || $0.matches(terms)) }
    }

    func selected(in items: [ClipItem]) -> ClipItem? {
        items.first(where: { $0.id == selectedID }) ?? items.first
    }

    func prepareForShow() {
        query = ""
        filter = .all
        selectedID = nil
        picked = []
        focusToken = UUID()
    }

    func move(_ delta: Int) {
        let items = visibleItems
        guard !items.isEmpty else { return }
        let current = items.firstIndex(where: { $0.id == selectedID }) ?? 0
        selectedID = items[max(0, min(items.count - 1, current + delta))].id
    }

    func cycleFilter(_ delta: Int) {
        let all = ClipFilter.allCases
        let index = all.firstIndex(of: filter) ?? 0
        filter = all[(index + delta + all.count) % all.count]
    }

    func deleteSelected() {
        let items = visibleItems
        guard let item = selected(in: items), let index = items.firstIndex(of: item) else { return }
        let neighbour = index + 1 < items.count ? items[index + 1] : (index > 0 ? items[index - 1] : nil)
        HistoryStore.shared.delete(item.id)
        picked.removeAll { $0 == item.id }
        selectedID = neighbour?.id
    }

    func togglePinSelected() {
        guard let item = selected(in: visibleItems) else { return }
        HistoryStore.shared.togglePin(item.id)
        selectedID = item.id
    }
}

@MainActor
final class PanelController {
    static let shared = PanelController()
    static let size = NSSize(width: 800, height: 480)

    let model = PanelModel()
    private var panel: ClipPanel?
    private var keyMonitor: Any?

    var isVisible: Bool { panel?.isVisible == true }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        let panel = self.panel ?? makePanel()
        model.prepareForShow()
        panel.setFrameOrigin(origin())
        panel.orderFrontRegardless()
        panel.makeKey()
        installKeyMonitor()
    }

    func hide() {
        removeKeyMonitor()
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
    }

    func pick(_ item: ClipItem, plain: Bool, copyOnly: Bool = false) {
        hide()
        PasteService.paste(item, plain: plain, copyOnly: copyOnly)
    }

    func pastePicked(copyOnly: Bool = false) {
        let items = model.pickedItems
        hide()
        if items.count == 1 { PasteService.paste(items[0], copyOnly: copyOnly) }
        else { PasteService.pasteTogether(items, copyOnly: copyOnly) }
    }

    func queuePicked() {
        let items = model.pickedItems
        hide()
        PasteQueue.shared.start(with: items)
    }

    func editSnippet(_ item: ClipItem?) {
        hide()
        SnippetEditorController.shared.show(editing: item)
    }

    private func makePanel() -> ClipPanel {
        let panel = ClipPanel(contentRect: NSRect(origin: .zero, size: Self.size))
        let root = PanelView(
            model: model,
            onPick: { [weak self] item, plain in self?.pick(item, plain: plain) },
            onPastePicked: { [weak self] in self?.pastePicked() },
            onQueuePicked: { [weak self] in self?.queuePicked() },
            onEdit: { [weak self] in self?.editSnippet($0) },
            onOpenSettings: { [weak self] in
                self?.hide()
                SettingsWindowController.shared.show()
            }
        )
        let host = NSHostingView(rootView: root)
        host.frame = NSRect(origin: .zero, size: Self.size)
        host.wantsLayer = true
        host.layer?.cornerRadius = 16
        host.layer?.cornerCurve = .continuous
        host.layer?.masksToBounds = true
        panel.contentView = host
        panel.onResignKey = { [weak self] in self?.hide() }
        self.panel = panel
        return panel
    }

    // MARK: Keyboard

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let handled = MainActor.assumeIsolated { self.handle(event) }
            return handled ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    private static let digitKeys: [Int] = [
        kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
        kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
    ]

    private func handle(_ event: NSEvent) -> Bool {
        guard let panel, panel.isKeyWindow else { return false }
        let mods = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let code = Int(event.keyCode)

        switch code {
        case kVK_Escape:
            if !model.query.isEmpty { model.query = "" }
            else if !model.picked.isEmpty { model.clearPicks() }
            else { hide() }
            return true
        case kVK_DownArrow where mods == .shift:
            model.extendPick(1)
            return true
        case kVK_UpArrow where mods == .shift:
            model.extendPick(-1)
            return true
        case kVK_DownArrow:
            model.move(mods.contains(.command) ? 10_000 : 1)
            return true
        case kVK_UpArrow:
            model.move(mods.contains(.command) ? -10_000 : -1)
            return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if !model.pickedItems.isEmpty {
                if mods.contains(.option) { queuePicked() } else { pastePicked(copyOnly: mods.contains(.command)) }
            } else if let item = model.selected(in: model.visibleItems) {
                pick(item, plain: mods.contains(.shift), copyOnly: mods.contains(.command))
            }
            return true
        case kVK_Tab:
            model.cycleFilter(mods.contains(.shift) ? -1 : 1)
            return true
        case kVK_Delete where mods.contains(.command):
            model.deleteSelected()
            return true
        default:
            break
        }

        guard mods.contains(.command) else { return false }

        if let n = Self.digitKeys.firstIndex(of: code) {
            let items = model.visibleItems
            if n < items.count { pick(items[n], plain: mods.contains(.shift)) }
            return true
        }
        switch code {
        case kVK_ANSI_P:
            model.togglePinSelected()
            return true
        case kVK_ANSI_S:
            if let item = model.selected(in: model.visibleItems) { model.togglePick(item.id) }
            return true
        case kVK_ANSI_N:
            editSnippet(nil)
            return true
        case kVK_ANSI_E:
            if let item = model.selected(in: model.visibleItems) { editSnippet(item) }
            return true
        case kVK_ANSI_Comma:
            hide()
            SettingsWindowController.shared.show()
            return true
        case kVK_ANSI_W:
            hide()
            return true
        default:
            return false
        }
    }

    // MARK: Placement

    private func origin() -> NSPoint {
        let size = Self.size
        let mouse = NSEvent.mouseLocation
        let anchor: NSRect? = AppSettings.shared.popupPosition == .cursor
            ? (CaretLocator.caretRect() ?? NSRect(origin: mouse, size: .zero))
            : nil
        let reference = anchor.map { NSPoint(x: $0.midX, y: $0.midY) } ?? mouse
        let screen = NSScreen.screens.first(where: { NSMouseInRect(reference, $0.frame, false) })
            ?? NSScreen.main ?? NSScreen.screens[0]
        let frame = screen.visibleFrame

        var point: NSPoint
        if let anchor {
            point = NSPoint(x: anchor.minX - 24, y: anchor.minY - size.height - 8)
            if point.y < frame.minY { point.y = anchor.maxY + 8 }
        } else {
            point = NSPoint(x: frame.midX - size.width / 2,
                            y: frame.midY - size.height / 2 + frame.height * 0.1)
        }
        point.x = min(max(point.x, frame.minX + 8), frame.maxX - size.width - 8)
        point.y = min(max(point.y, frame.minY + 8), frame.maxY - size.height - 8)
        return point
    }
}

/// Finds the text caret in the frontmost app through the Accessibility API.
/// Many native apps support it; when one doesn't, we fall back to the mouse position.
enum CaretLocator {
    static func caretRect() -> NSRect? {
        guard Permissions.isTrusted else { return nil }
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.15)

        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        let element = focused as! AXUIElement

        var range: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &range) == .success,
              let range else { return nil }

        var bounds: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString,
                                                          range, &bounds) == .success,
              let bounds, CFGetTypeID(bounds) == AXValueGetTypeID() else { return nil }

        var rect = CGRect.zero
        guard AXValueGetValue(bounds as! AXValue, .cgRect, &rect), rect.height > 0,
              rect.origin != .zero else { return nil }

        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let converted = NSRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
        guard NSScreen.screens.contains(where: { $0.frame.intersects(converted.insetBy(dx: -1, dy: -1)) }) else { return nil }
        return converted
    }
}
