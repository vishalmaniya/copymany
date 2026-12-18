import SwiftUI
import AppKit

struct PanelView: View {
    @ObservedObject var model: PanelModel
    @ObservedObject var store: HistoryStore = .shared
    @ObservedObject var queue: PasteQueue = .shared
    @ObservedObject var settings: AppSettings = .shared
    @FocusState private var searchFocused: Bool

    let onPick: (ClipItem, Bool) -> Void
    let onPastePicked: () -> Void
    let onQueuePicked: () -> Void
    let onEdit: (ClipItem?) -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        let items = model.visibleItems
        let selected = model.selected(in: items)

        VStack(spacing: 0) {
            header
            filterBar
            Divider().opacity(0.5)
            HStack(spacing: 0) {
                list(items, selected: selected)
                    .frame(width: 330)
                Divider().opacity(0.5)
                PreviewPane(item: selected, historyIsEmpty: store.items.isEmpty, shortcut: settings.shortcut.display)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider().opacity(0.5)
            footer(count: items.count)
        }
        .frame(width: PanelController.size.width, height: PanelController.size.height)
        .background(VisualEffectView(material: .popover))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        )
        .onAppear(perform: focusSearch)
        .onChange(of: model.focusToken) { _, _ in focusSearch() }
    }

    private func focusSearch() {
        DispatchQueue.main.async { searchFocused = true }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("Search clipboard history", text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 19))
                .focused($searchFocused)

            Button(action: { queue.toggle() }) {
                HStack(spacing: 5) {
                    Image(systemName: "list.number")
                    Text(queue.isActive ? "Queue · \(queue.items.count)" : "Queue")
                }
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(queue.isActive ? Brand.yellow : Color.primary.opacity(0.07)))
                .foregroundStyle(queue.isActive ? Brand.ink : Color.secondary)
            }
            .buttonStyle(.plain)
            .help("Paste Queue: copy several things, then paste them in order with ⌘V")

            Button { onEdit(nil) } label: {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("New snippet (⌘N)")

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Settings (⌘,)")
        }
        .padding(.horizontal, 18)
        .padding(.top, 15)
        .padding(.bottom, 11)
    }

    private var filterBar: some View {
        HStack(spacing: 6) {
            ForEach(ClipFilter.allCases) { filter in
                let active = model.filter == filter
                Button { model.filter = filter } label: {
                    HStack(spacing: 4) {
                        Image(systemName: filter.symbol).font(.system(size: 10, weight: .semibold))
                        Text(filter.title)
                    }
                    .font(.system(size: 11.5, weight: .medium))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(active ? Color.primary.opacity(0.85) : Color.primary.opacity(0.05)))
                    .foregroundStyle(active ? Color(nsColor: .windowBackgroundColor) : Color.secondary)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 11)
    }

    // MARK: List

    private func list(_ items: [ClipItem], selected: ClipItem?) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ClipRow(item: item, index: index, isSelected: item.id == selected?.id,
                                order: model.picked.firstIndex(of: item.id).map { $0 + 1 })
                            .id(item.id)
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) { onPick(item, false) }
                            .onTapGesture {
                                model.selectedID = item.id
                                if NSEvent.modifierFlags.contains(.command) { model.togglePick(item.id) }
                            }
                            .contextMenu { contextMenu(for: item) }
                    }
                }
                .padding(8)
            }
            .onChange(of: model.selectedID) { _, id in
                if let id { proxy.scrollTo(id) }
            }
            .onChange(of: model.focusToken) { _, _ in
                if let first = items.first { proxy.scrollTo(first.id, anchor: .top) }
            }
        }
    }

    @ViewBuilder
    private func contextMenu(for item: ClipItem) -> some View {
        Button(settings.pasteDirectly ? "Paste" : "Copy") { onPick(item, false) }
        if item.plainText != nil {
            Button(Self.plainPasteTitle(item.kind)) { onPick(item, true) }
        }
        Button(model.picked.contains(item.id) ? "Remove from Selection" : "Add to Selection") { model.togglePick(item.id) }
        Divider()
        Button(item.kind == .text || item.kind == .link ? "Edit…" : "Rename…") { onEdit(item) }
        if item.kind == .image {
            Button("Save Image As…") { ImageExporter.save(item) }
        }
        Button(item.pinned ? "Unpin" : "Pin") { store.togglePin(item.id) }
        Button("Delete", role: .destructive) { store.delete(item.id) }
    }

    private static func plainPasteTitle(_ kind: ClipKind) -> String {
        switch kind {
        case .text, .link: return "Paste as Plain Text"
        case .file: return "Paste Path as Text"
        case .image: return "Paste Text in Image"
        }
    }

    // MARK: Footer

    @ViewBuilder
    private func footer(count: Int) -> some View {
        if model.pickedItems.isEmpty { hints(count: count) } else { pickedBar(model.pickedItems) }
    }

    private func pickedBar(_ items: [ClipItem]) -> some View {
        let together = items.allSatisfy { $0.kind == .file }
            || PasteService.joinedText(items, separator: "") != nil
        return HStack(spacing: 14) {
            Text("\(items.count) selected").font(.system(size: 11, weight: .bold))
            Button(action: onPastePicked) {
                KeyHint(keys: "↩", label: together ? "Paste together" : "Paste one by one")
            }
            if together {
                Button(action: onQueuePicked) { KeyHint(keys: "⌥↩", label: "Paste one by one") }
            }
            Button(action: model.clearPicks) { KeyHint(keys: "Esc", label: "Clear") }
            Spacer()
            if PasteService.joinedText(items, separator: "") != nil {
                Text("Joined with: \(settings.joinStyle.label.components(separatedBy: " (")[0].lowercased())")
            }
        }
        .buttonStyle(.plain)
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Brand.ink)
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Brand.yellow)
    }

    private func hints(count: Int) -> some View {
        HStack(spacing: 14) {
            KeyHint(keys: "↩", label: settings.pasteDirectly ? "Paste" : "Copy")
            KeyHint(keys: "⇧↩", label: "Plain text")
            KeyHint(keys: "⌘1–9", label: "Quick pick")
            KeyHint(keys: "⌘S", label: "Select several")
            KeyHint(keys: "⌘P", label: "Pin")
            KeyHint(keys: "⌘⌫", label: "Delete")
            Spacer()
            if queue.isActive {
                Label("\(queue.items.count) queued. Paste with ⌘V", systemImage: "list.number")
                    .foregroundStyle(Color.primary)
            } else {
                Text("\(count) item\(count == 1 ? "" : "s")")
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }
}

// MARK: - Row

struct ClipRow: View {
    let item: ClipItem
    let index: Int
    let isSelected: Bool
    var order: Int?

    var body: some View {
        HStack(spacing: 10) {
            ClipIcon(item: item)
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title.isEmpty ? "(whitespace)" : item.title)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text("\(item.sourceAppName ?? item.kind.label) · \(RelativeTime.short(item.copiedAt))")
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .foregroundStyle(isSelected ? Brand.ink.opacity(0.7) : Color.secondary)
            }
            Spacer(minLength: 6)
            if item.pinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(isSelected ? Brand.ink : Color.secondary)
            }
            if let order {
                OrderBadge(number: order, inverted: isSelected)
            } else if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(isSelected ? Brand.ink.opacity(0.7) : Color.secondary.opacity(0.7))
            }
        }
        .foregroundStyle(isSelected ? Brand.ink : Color.primary)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isSelected ? Brand.yellow : order != nil ? Brand.yellow.opacity(0.16) : Color.clear)
        )
    }
}

struct ClipIcon: View {
    let item: ClipItem

    var body: some View {
        if item.kind == .image, let image = ImageCache.image(for: item, maxPixel: 96) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 28, height: 28)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
        } else if item.kind == .file, let path = item.filePaths?.first {
            Image(nsImage: IconCache.fileIcon(path)).resizable().scaledToFit()
        } else if let bundleID = item.sourceBundleID, let icon = IconCache.appIcon(bundleID) {
            Image(nsImage: icon).resizable().scaledToFit()
        } else {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.08))
                .overlay(Image(systemName: item.kind.symbol).font(.system(size: 13)).foregroundStyle(.secondary))
        }
    }
}

@MainActor
enum ImageExporter {
    static func save(_ item: ClipItem) {
        guard let source = HistoryStore.shared.imageURL(for: item) else { return }
        NSApp.activate()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = (item.name ?? "Image \(item.copiedAt.formatted(.iso8601.year().month().day()))") + ".png"
        guard panel.runModal() == .OK, let target = panel.url else { return }
        do { try Data(contentsOf: source).write(to: target, options: .atomic) }
        catch { NSAlert(error: error).runModal() }
    }
}

struct KeyHint: View {
    let keys: String
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            Text(keys)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.08)))
            Text(label)
        }
    }
}

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
    }
}
