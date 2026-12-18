import AppKit

@MainActor
final class HistoryStore: ObservableObject {
    static let shared = HistoryStore()

    @Published private(set) var items: [ClipItem] = []

    let directory: URL
    let imagesDirectory: URL
    private let historyFile: URL
    private var pendingSave: DispatchWorkItem?

    private init() {
        directory = Self.dataDirectory()
        imagesDirectory = directory.appendingPathComponent("images", isDirectory: true)
        historyFile = directory.appendingPathComponent("history.json")

        let fm = FileManager.default
        try? fm.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
        try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        // Only tidy images when the history was read: otherwise every image looks unused.
        if load() { removeOrphanImages() }
    }

    private static func dataDirectory() -> URL {
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["COPYMANY_DATA_DIR"] {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        #endif
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = support.appendingPathComponent("CopyMany", isDirectory: true)
        // Version 1.0 was called ClipStack. Bring its history along.
        let old = support.appendingPathComponent("ClipStack", isDirectory: true)
        if !fm.fileExists(atPath: directory.path), fm.fileExists(atPath: old.appendingPathComponent("history.json").path) {
            try? fm.moveItem(at: old, to: directory)
        }
        return directory
    }

    // MARK: Persistence

    /// Returns false if a history file exists but can't be read. That file is set aside, never overwritten.
    private func load() -> Bool {
        guard FileManager.default.fileExists(atPath: historyFile.path) else { return true }
        do {
            items = try JSONDecoder().decode([ClipItem].self, from: Data(contentsOf: historyFile))
            return true
        } catch {
            let stamp = Int(Date().timeIntervalSince1970)
            let backup = directory.appendingPathComponent("history-unreadable-\(stamp).json")
            try? FileManager.default.moveItem(at: historyFile, to: backup)
            return false
        }
    }

    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: historyFile, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: historyFile.path)
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.saveNow() }
        }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    private func removeOrphanImages() {
        let referenced = Set(items.compactMap(\.imageFile))
        let files = (try? FileManager.default.contentsOfDirectory(atPath: imagesDirectory.path)) ?? []
        for file in files where !referenced.contains(file) {
            try? FileManager.default.removeItem(at: imagesDirectory.appendingPathComponent(file))
        }
    }

    // MARK: Mutations

    /// If an item with this content already exists, move it to the top and return it.
    func bump(hash: String) -> ClipItem? {
        guard let index = items.firstIndex(where: { $0.contentHash == hash }) else { return nil }
        var item = items.remove(at: index)
        item.copiedAt = Date()
        items.insert(item, at: 0)
        scheduleSave()
        return item
    }

    func add(_ item: ClipItem) {
        items.insert(item, at: 0)
        trim()
        scheduleSave()
    }

    func markUsed(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items.remove(at: index)
        item.copiedAt = Date()
        items.insert(item, at: 0)
        scheduleSave()
    }

    func togglePin(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].pinned.toggle()
        scheduleSave()
    }

    func setRecognizedText(_ text: String, for id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].ocrText = text
        scheduleSave()
    }

    /// Adds a pinned snippet, or changes the name and text of an existing item.
    func saveSnippet(id: UUID?, name: String, text: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let storedName = name.isEmpty ? nil : name
        if let id, let index = items.firstIndex(where: { $0.id == id }) {
            items[index].name = storedName
            let editable = items[index].kind == .text || items[index].kind == .link
            if editable, items[index].text != text {
                items[index].text = text
                items[index].rtf = nil
                items[index].kind = ClipboardMonitor.isLink(text) ? .link : .text
                items[index].contentHash = ClipboardMonitor.textHash(text)
            }
        } else {
            let hash = ClipboardMonitor.textHash(text)
            if let index = items.firstIndex(where: { $0.contentHash == hash }) {
                items[index].name = storedName
                items[index].pinned = true
            } else {
                var item = ClipItem(kind: ClipboardMonitor.isLink(text) ? .link : .text, text: text, contentHash: hash)
                item.name = storedName
                item.pinned = true
                items.insert(item, at: 0)
            }
        }
        scheduleSave()
    }

    func delete(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        removeFiles(of: items[index])
        items.remove(at: index)
        scheduleSave()
    }

    func clear(keepPinned: Bool) {
        let removed = items.filter { !keepPinned || !$0.pinned }
        removed.forEach(removeFiles(of:))
        items = keepPinned ? items.filter(\.pinned) : []
        saveNow()
    }

    /// Applies the item limit and the age limit. Pinned items are never removed.
    func trim() {
        let settings = AppSettings.shared
        let cutoff = settings.retentionDays > 0
            ? Date().addingTimeInterval(-Double(settings.retentionDays) * 86_400)
            : nil
        var kept: [ClipItem] = []
        var unpinnedCount = 0
        var changed = false
        for item in items {
            if item.pinned { kept.append(item); continue }
            let expired = cutoff.map { item.copiedAt < $0 } ?? false
            if expired || unpinnedCount >= settings.maxItems {
                removeFiles(of: item)
                changed = true
                continue
            }
            unpinnedCount += 1
            kept.append(item)
        }
        if changed {
            items = kept
            scheduleSave()
        }
    }

    // MARK: Images

    func saveImage(_ png: Data) -> (name: String, width: Int, height: Int)? {
        let name = UUID().uuidString + ".png"
        let url = imagesDirectory.appendingPathComponent(name)
        do { try png.write(to: url, options: .atomic) } catch { return nil }
        let rep = NSBitmapImageRep(data: png)
        return (name, rep?.pixelsWide ?? 0, rep?.pixelsHigh ?? 0)
    }

    func imageURL(for item: ClipItem) -> URL? {
        item.imageFile.map { imagesDirectory.appendingPathComponent($0) }
    }

    private func removeFiles(of item: ClipItem) {
        guard let file = item.imageFile else { return }
        try? FileManager.default.removeItem(at: imagesDirectory.appendingPathComponent(file))
        ImageCache.evict(file)
    }
}
