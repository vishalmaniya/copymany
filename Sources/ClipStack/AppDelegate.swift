import AppKit
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var cancellables = Set<AnyCancellable>()
    private var pruneTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 {
            NSApp.terminate(nil)
            return
        }

        installMainMenu()
        setupStatusItem()

        let store = HistoryStore.shared
        let settings = AppSettings.shared
        store.trim()

        ClipboardMonitor.shared.onCapture = { PasteQueue.shared.captured($0) }
        ClipboardMonitor.shared.start()

        HotKeyManager.shared.onPress = { PanelController.shared.toggle() }
        if !HotKeyManager.shared.register(settings.shortcut) {
            Toast.show("\(settings.shortcut.display) is already used by another app",
                       subtitle: "Pick a different shortcut in ClipStack Settings",
                       symbol: "exclamationmark.triangle.fill")
        }

        settings.$shortcut.dropFirst().removeDuplicates()
            .sink { HotKeyManager.shared.register($0) }
            .store(in: &cancellables)
        settings.$maxItems.merge(with: settings.$retentionDays).dropFirst()
            .receive(on: RunLoop.main)
            .sink { _ in HistoryStore.shared.trim() }
            .store(in: &cancellables)
        PasteQueue.shared.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.updateStatusIcon() }
            .store(in: &cancellables)

        let timer = Timer(timeInterval: 3600, repeats: true) { _ in
            MainActor.assumeIsolated { HistoryStore.shared.trim() }
        }
        RunLoop.main.add(timer, forMode: .common)
        pruneTimer = timer

        if !settings.hasLaunchedBefore {
            settings.hasLaunchedBefore = true
            SettingsWindowController.shared.show()
            Toast.show("ClipStack is running",
                       subtitle: "Press \(settings.shortcut.display) to see everything you've copied",
                       symbol: "doc.on.clipboard.fill")
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        HistoryStore.shared.saveNow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindowController.shared.show()
        return true
    }

    // MARK: Menus

    /// LSUIElement apps have no visible menu bar, but text fields still need Edit menu
    /// key equivalents (⌘A, ⌘C, ⌘V, ⌘Z) to work.
    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        updateStatusIcon()
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }
        let queue = PasteQueue.shared
        let name: String
        if ClipboardMonitor.shared.isPaused {
            name = "pause.circle"
        } else if queue.isActive {
            name = "list.number"
        } else {
            name = "doc.on.clipboard"
        }
        let image = NSImage(systemSymbolName: name, accessibilityDescription: "ClipStack")
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageLeading
        button.title = queue.isActive ? " \(queue.items.count)" : ""
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let settings = AppSettings.shared
        let queue = PasteQueue.shared
        let monitor = ClipboardMonitor.shared

        let open = ActionMenuItem("Open Clipboard History") { PanelController.shared.show() }
        open.keyEquivalent = settings.shortcut.key.count == 1 ? settings.shortcut.key.lowercased() : ""
        open.keyEquivalentModifierMask = Self.menuModifiers(settings.shortcut.modifiers)
        menu.addItem(open)

        let recent = HistoryStore.shared.items.prefix(8)
        if !recent.isEmpty {
            menu.addItem(.separator())
            menu.addItem(.sectionHeader(title: "Recent"))
            for item in recent {
                let title = item.title.isEmpty ? "(whitespace)" : item.title
                let menuItem = ActionMenuItem(title.count > 48 ? String(title.prefix(47)) + "…" : title) {
                    PasteService.paste(item)
                }
                if item.kind == .image, let thumb = ImageCache.image(for: item, maxPixel: 96) {
                    menuItem.image = Self.resized(thumb, to: 16)
                } else if let id = item.sourceBundleID, let icon = IconCache.appIcon(id) {
                    menuItem.image = Self.resized(icon, to: 16)
                }
                menu.addItem(menuItem)
            }
        }

        menu.addItem(.separator())
        let queueTitle = queue.isActive ? "Paste Queue (\(queue.items.count) queued)" : "Paste Queue"
        let queueItem = ActionMenuItem(queueTitle) { PasteQueue.shared.toggle() }
        queueItem.state = queue.isActive ? .on : .off
        menu.addItem(queueItem)

        let pause = ActionMenuItem("Pause Saving Copies") { [weak self] in
            ClipboardMonitor.shared.isPaused.toggle()
            self?.updateStatusIcon()
            Toast.show(ClipboardMonitor.shared.isPaused ? "Saving copies is paused" : "Saving copies again",
                       symbol: ClipboardMonitor.shared.isPaused ? "pause.circle.fill" : "play.circle.fill")
        }
        pause.state = monitor.isPaused ? .on : .off
        menu.addItem(pause)

        menu.addItem(.separator())
        menu.addItem(ActionMenuItem("Clear History…") { Self.confirmClear() })
        let prefs = ActionMenuItem("Settings…") { SettingsWindowController.shared.show() }
        prefs.keyEquivalent = ","
        menu.addItem(prefs)
        let quit = ActionMenuItem("Quit ClipStack") { NSApp.terminate(nil) }
        quit.keyEquivalent = "q"
        menu.addItem(quit)
    }

    private static func confirmClear() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Clear clipboard history?"
        alert.informativeText = "Everything except pinned items is deleted. This can't be undone."
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn {
            HistoryStore.shared.clear(keepPinned: true)
        }
    }

    private static func menuModifiers(_ carbon: UInt32) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if carbon & 256 != 0 { flags.insert(.command) }
        if carbon & 512 != 0 { flags.insert(.shift) }
        if carbon & 2048 != 0 { flags.insert(.option) }
        if carbon & 4096 != 0 { flags.insert(.control) }
        return flags
    }

    private static func resized(_ image: NSImage, to side: CGFloat) -> NSImage {
        let copy = image.copy() as! NSImage
        copy.size = NSSize(width: side, height: side)
        return copy
    }
}

final class ActionMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    @objc private func fire() {
        handler()
    }
}
