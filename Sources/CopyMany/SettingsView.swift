import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers
import Carbon.HIToolbox

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            window.title = "CopyMany Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var store = HistoryStore.shared
    @State private var trusted = Permissions.isTrusted
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var confirmClear = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section { permissionRow }

            Section("Shortcut") {
                LabeledContent("Open clipboard history") {
                    ShortcutRecorder(shortcut: $settings.shortcut)
                }
                if settings.shortcut == .standard {
                    Text("Many apps use ⌘⇧V for “Paste and Match Style”. While CopyMany runs it opens the list instead, and ⇧↩ in the list gives you a plain-text paste.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Behavior") {
                Toggle("Paste right away after choosing an item", isOn: $settings.pasteDirectly)
                Picker("Show the list", selection: $settings.popupPosition) {
                    ForEach(PopupPosition.allCases) { Text($0.label).tag($0) }
                }
                Picker("Between items pasted together", selection: $settings.joinStyle) {
                    ForEach(JoinStyle.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Open at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in setLaunchAtLogin(on) }
            }

            Section("History") {
                Picker("Keep up to", selection: $settings.maxItems) {
                    ForEach([50, 100, 200, 500, 1000], id: \.self) { Text("\($0) items").tag($0) }
                }
                Picker("Delete items older than", selection: $settings.retentionDays) {
                    Text("1 day").tag(1)
                    Text("7 days").tag(7)
                    Text("30 days").tag(30)
                    Text("90 days").tag(90)
                    Text("Never").tag(0)
                }
                Toggle("Save copied images", isOn: $settings.captureImages)
                Toggle("Find text in images (on this Mac)", isOn: $settings.readTextInImages)
                    .disabled(!settings.captureImages)
                    .onChange(of: settings.readTextInImages) { _, on in if on { TextRecognizer.shared.readUnreadImages() } }
                HStack {
                    Text("\(store.items.count) saved · pinned items are always kept")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Clear History…") { confirmClear = true }
                }
            }

            Section {
                ForEach(settings.excludedApps, id: \.self) { bundleID in
                    HStack(spacing: 8) {
                        if let icon = IconCache.appIcon(bundleID) {
                            Image(nsImage: icon).resizable().frame(width: 18, height: 18)
                        }
                        Text(AppInfo.name(for: bundleID) ?? bundleID)
                        Spacer()
                        Button {
                            settings.excludedApps.removeAll { $0 == bundleID }
                        } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Button("Add App…", action: addExcludedApp)
            } header: {
                Text("Never save copies from")
            } footer: {
                Text("Passwords from password managers (1Password, Bitwarden, Apple Passwords, Keychain Access and others) are never saved. History stays on this Mac, in a folder only your user account can read.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("About") {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev")
                LabeledContent("Updates") {
                    Link("See the latest release", destination: Brand.releases)
                }
                LabeledContent("Source code") {
                    Link("GitHub", destination: Brand.website)
                }
                LabeledContent("History folder") {
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([store.directory])
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 680)
        .onReceive(timer) { _ in trusted = Permissions.isTrusted }
        .alert("Clear clipboard history?", isPresented: $confirmClear) {
            Button("Clear", role: .destructive) { store.clear(keepPinned: true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Everything except pinned items is deleted. This can't be undone.")
        }
    }

    private var permissionRow: some View {
        HStack(spacing: 12) {
            Image(systemName: trusted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                .font(.system(size: 24))
                .foregroundStyle(trusted ? Color.green : Color.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(trusted ? "Accessibility access is on" : "Allow Accessibility access")
                    .font(.headline)
                Text(trusted
                     ? "CopyMany can paste straight into the app you're using."
                     : "CopyMany needs this to paste for you and to run the Paste Queue. Without it, CopyMany copies the item and you press ⌘V yourself.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !trusted {
                Button("Open Settings") {
                    Permissions.prompt()
                    Permissions.openAccessibilitySettings()
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
            let alert = NSAlert()
            alert.messageText = "Couldn't change the login setting"
            alert.informativeText = "\(error.localizedDescription)\n\nMove CopyMany to the Applications folder and try again."
            alert.runModal()
        }
    }

    private func addExcludedApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            if let id = Bundle(url: url)?.bundleIdentifier, !settings.excludedApps.contains(id) {
                settings.excludedApps.append(id)
            }
        }
    }
}

struct ShortcutRecorder: View {
    @Binding var shortcut: Shortcut
    @State private var recording = false
    @State private var monitor: Any?
    @State private var failed = false

    var body: some View {
        HStack(spacing: 6) {
            Button(action: { recording ? stop() : start() }) {
                Text(recording ? "Press keys…" : shortcut.display)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .frame(minWidth: 110)
            }
            .help(recording ? "Press Esc to cancel" : "Click, then press your new shortcut")
            if shortcut != .standard && !recording {
                Button {
                    shortcut = .standard
                    failed = !HotKeyManager.shared.register(shortcut)
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .buttonStyle(.borderless)
                .help("Reset to ⌘⇧V")
            }
            if failed {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.orange)
                    .help("Another app is already using this shortcut")
            }
        }
        .onDisappear { if recording { stop() } }
    }

    private func start() {
        recording = true
        HotKeyManager.shared.unregister()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                MainActor.assumeIsolated { stop() }
                return nil
            }
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            guard mods.contains(.command) || mods.contains(.control) || mods.contains(.option) else {
                NSSound.beep()
                return nil
            }
            MainActor.assumeIsolated {
                shortcut = Shortcut(keyCode: UInt32(event.keyCode),
                                    modifiers: Shortcut.carbonModifiers(from: mods),
                                    key: Shortcut.keyName(for: event))
                stop()
            }
            return nil
        }
    }

    private func stop() {
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        failed = !HotKeyManager.shared.register(shortcut)
    }
}
