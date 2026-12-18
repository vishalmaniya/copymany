import AppKit
import SwiftUI

/// A small window for writing a pinned snippet, or renaming and editing a saved item.
@MainActor
final class SnippetEditorController {
    static let shared = SnippetEditorController()
    private var window: NSWindow?

    func show(editing item: ClipItem? = nil) {
        window?.close()
        let view = SnippetEditorView(item: item) { [weak self] in self?.window?.close() }
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = item == nil ? "New Snippet" : "Edit Item"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}

struct SnippetEditorView: View {
    let item: ClipItem?
    let close: () -> Void
    @State private var name: String
    @State private var text: String
    @FocusState private var nameFocused: Bool

    init(item: ClipItem?, close: @escaping () -> Void) {
        self.item = item
        self.close = close
        _name = State(initialValue: item?.name ?? "")
        _text = State(initialValue: item?.text ?? "")
    }

    private var editsText: Bool { item.map { $0.kind == .text || $0.kind == .link } ?? true }
    private var canSave: Bool { !editsText || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Name").font(.system(size: 12, weight: .medium))
                TextField("Optional, for example “Home address”", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .focused($nameFocused)
            }
            if editsText {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Text").font(.system(size: 12, weight: .medium))
                    TextEditor(text: $text)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.15)))
                        .frame(height: 170)
                }
            }
            HStack {
                Text(item == nil ? "Snippets are pinned, so they're never deleted automatically."
                     : (item?.rtf != nil ? "Changing the text removes its formatting." : ""))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", role: .cancel, action: close).keyboardShortcut(.cancelAction)
                Button("Save") {
                    HistoryStore.shared.saveSnippet(id: item?.id, name: name, text: text)
                    close()
                }
                .keyboardShortcut("s")
                .disabled(!canSave)
            }
        }
        .padding(18)
        .frame(width: 460)
        .onAppear { nameFocused = true }
    }
}
