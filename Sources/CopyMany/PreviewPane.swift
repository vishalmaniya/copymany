import SwiftUI
import AppKit

struct PreviewPane: View {
    let item: ClipItem?
    let historyIsEmpty: Bool
    let shortcut: String

    private static let previewLimit = 30_000

    var body: some View {
        if let item {
            VStack(spacing: 0) {
                content(for: item)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider().opacity(0.5)
                MetadataView(item: item)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
            }
        } else {
            emptyState
        }
    }

    @ViewBuilder
    private func content(for item: ClipItem) -> some View {
        switch item.kind {
        case .text:
            let text = item.text ?? ""
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(text.count > Self.previewLimit ? String(text.prefix(Self.previewLimit)) : text)
                        .font(Self.looksLikeCode(text) ? .system(size: 12, design: .monospaced) : .system(size: 13))
                        .lineSpacing(2)
                        .textSelection(.enabled)
                    if text.count > Self.previewLimit {
                        Text("Preview cut short. The full text is pasted.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(18)
            }
        case .link:
            linkPreview(item)
        case .image:
            if let image = ImageCache.image(for: item, maxPixel: 1400) {
                VStack(spacing: 12) {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                    if let text = item.plainText {
                        HStack(spacing: 8) {
                            Image(systemName: "text.viewfinder").foregroundStyle(.secondary)
                            Text(text.replacingOccurrences(of: "\n", with: " "))
                                .lineLimit(1)
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 8)
                            KeyHint(keys: "⇧↩", label: "Paste this text")
                        }
                        .font(.system(size: 11))
                    }
                }
                .padding(18)
            } else {
                Text("Image file is missing").foregroundStyle(.secondary)
            }
        case .file:
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(item.filePaths ?? [], id: \.self) { path in
                        HStack(spacing: 10) {
                            Image(nsImage: IconCache.fileIcon(path))
                                .resizable()
                                .frame(width: 34, height: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text((path as NSString).lastPathComponent)
                                    .font(.system(size: 13, weight: .medium))
                                Text((path as NSString).deletingLastPathComponent)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(18)
            }
        }
    }

    private func linkPreview(_ item: ClipItem) -> some View {
        let text = (item.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let url = URL(string: text)
        return VStack(spacing: 12) {
            Image(systemName: url?.scheme == "mailto" ? "envelope.fill" : "link.circle.fill")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text(url?.host ?? url?.scheme ?? "Link")
                .font(.system(size: 16, weight: .semibold))
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(6)
                .textSelection(.enabled)
            if let url {
                Button("Open Link") { NSWorkspace.shared.open(url) }
                    .controlSize(.small)
            }
        }
        .padding(28)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: historyIsEmpty ? "clipboard" : "magnifyingglass")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(.tertiary)
            Text(historyIsEmpty ? "Nothing copied yet" : "No matches")
                .font(.system(size: 15, weight: .semibold))
            Text(historyIsEmpty
                 ? "Copy anything with ⌘C and it shows up here.\nPress \(shortcut) anytime to open this list."
                 : "Try another search or filter.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    static func looksLikeCode(_ text: String) -> Bool {
        let sample = text.prefix(3000)
        guard sample.contains("\n") else { return sample.contains("{") && sample.contains("}") }
        let markers = ["{", "}", ";", "=>", "()", "</", "  ", "\t", "$ ", "import ", "const ", "func ", "def "]
        return markers.filter { sample.contains($0) }.count >= 2
    }
}

struct MetadataView: View {
    let item: ClipItem

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
            if item.name != nil, let text = item.text, item.kind == .file { row("File", (text as NSString).lastPathComponent) }
            row("Source", item.sourceAppName ?? (item.pinned ? "Snippet" : "Unknown"))
            row("Copied", item.copiedAt.formatted(date: .abbreviated, time: .shortened))
            row("Content", details)
        }
        .font(.system(size: 11))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).lineLimit(1).truncationMode(.middle)
        }
    }

    private var details: String {
        switch item.kind {
        case .text, .link:
            let text = item.text ?? ""
            let chars = text.count
            let words = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
            let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).count
            var parts = [Self.count(chars, "character"), Self.count(words, "word")]
            if lines > 1 { parts.append(Self.count(lines, "line")) }
            if item.rtf != nil { parts.append("formatted") }
            return parts.joined(separator: " · ")
        case .image:
            var parts: [String] = []
            if let w = item.imageWidth, let h = item.imageHeight { parts.append("\(w) × \(h) px") }
            if let url = HistoryStore.shared.imageURL(for: item),
               let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                parts.append(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
            }
            return parts.isEmpty ? "Image" : parts.joined(separator: " · ")
        case .file:
            return Self.count(item.filePaths?.count ?? 0, "file")
        }
    }

    private static func count(_ n: Int, _ noun: String) -> String {
        "\(n.formatted()) \(noun)\(n == 1 ? "" : "s")"
    }
}
