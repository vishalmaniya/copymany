import AppKit
import SwiftUI

/// Shown once, on first launch: how it works, and why it asks for Accessibility access.
@MainActor
final class WelcomeWindowController {
    static let shared = WelcomeWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let view = WelcomeView { [weak self] in self?.window?.close() }
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Welcome to CopyMany"
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct WelcomeView: View {
    let close: () -> Void
    @ObservedObject private var settings = AppSettings.shared
    @State private var trusted = Permissions.isTrusted
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 76, height: 76)
                    .padding(.leading, -7)
                Text(Brand.tagline)
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundStyle(Brand.ink)
            }
            .padding(.horizontal, 30)
            .padding(.top, 44)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Brand.yellow)

            VStack(alignment: .leading, spacing: 18) {
                step(1, "Copy as usual", "Every ⌘C is kept: text, links, images and files.")
                step(2, "Press \(settings.shortcut.display)", "Type to search, then press ↩ to paste.")
                step(3, "Pick several", "⌘-click items to number them, then press ↩ to paste them all in that order.")
                Divider()
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: trusted ? "checkmark.circle.fill" : "hand.raised.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(trusted ? Color.green : Color.primary)
                        .frame(width: 20)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(trusted ? "Accessibility access is on" : "Let CopyMany press ⌘V for you")
                            .font(.system(size: 13, weight: .semibold))
                        Text(trusted ? "CopyMany can paste straight into the app you're using."
                             : "macOS calls this Accessibility access. CopyMany uses it to paste, and never records what you type. Without it, you press ⌘V yourself.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack {
                    Text("Your history never leaves this Mac.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if trusted {
                        Button("Start Copying", action: close).keyboardShortcut(.defaultAction)
                    } else {
                        Button("Not Now", action: close)
                        Button("Allow Access…") {
                            Permissions.prompt()
                            Permissions.openAccessibilitySettings()
                        }
                        .keyboardShortcut(.defaultAction)
                    }
                }
                .controlSize(.large)
            }
            .padding(30)
        }
        .frame(width: 480)
        .ignoresSafeArea()
        .onReceive(timer) { _ in trusted = Permissions.isTrusted }
    }

    private func step(_ number: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            OrderBadge(number: number)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
