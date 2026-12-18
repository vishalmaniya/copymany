import Foundation

enum ClipKind: String, Codable {
    case text, link, image, file

    var label: String {
        switch self {
        case .text: return "Text"
        case .link: return "Link"
        case .image: return "Image"
        case .file: return "File"
        }
    }

    var symbol: String {
        switch self {
        case .text: return "text.alignleft"
        case .link: return "link"
        case .image: return "photo"
        case .file: return "doc"
        }
    }
}

struct ClipItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var kind: ClipKind
    var text: String?
    var rtf: Data?
    var imageFile: String?
    var imageWidth: Int?
    var imageHeight: Int?
    var filePaths: [String]?
    var sourceBundleID: String?
    var sourceAppName: String?
    var copiedAt: Date = Date()
    var pinned: Bool = false
    var contentHash: String
    /// A name the user gave this item. Shown instead of the content in the list.
    var name: String?
    /// Text found in an image. nil means the image hasn't been read yet; "" means it has no text.
    var ocrText: String?

    var title: String {
        if let name, !name.isEmpty { return name }
        switch kind {
        case .text, .link:
            let head = (text ?? "").prefix(2000)
            let line = head.split(whereSeparator: \.isNewline)
                .first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) ?? ""
            return String(line.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\t", with: " ").prefix(300))
        case .image:
            if let w = imageWidth, let h = imageHeight, w > 0 { return "Image  \(w) × \(h)" }
            return "Image"
        case .file:
            let names = (filePaths ?? []).map { ($0 as NSString).lastPathComponent }
            if names.count > 1 { return "\(names[0]) + \(names.count - 1) more" }
            return names.first ?? "File"
        }
    }

    /// What a plain-text paste of this item produces, or nil if it has no text.
    var plainText: String? {
        switch kind {
        case .text, .link: return text
        case .file: return (filePaths ?? []).joined(separator: "\n")
        case .image: return (ocrText ?? "").isEmpty ? nil : ocrText
        }
    }

    func matches(_ terms: [String]) -> Bool {
        terms.allSatisfy { term in
            let opts: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
            if let text, text.range(of: term, options: opts) != nil { return true }
            if let name, name.range(of: term, options: opts) != nil { return true }
            if let ocrText, ocrText.range(of: term, options: opts) != nil { return true }
            if let app = sourceAppName, app.range(of: term, options: opts) != nil { return true }
            if kind.label.range(of: term, options: opts) != nil { return true }
            return false
        }
    }
}

enum ClipFilter: String, CaseIterable, Identifiable {
    case all, text, links, images, files, pinned

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .text: return "Text"
        case .links: return "Links"
        case .images: return "Images"
        case .files: return "Files"
        case .pinned: return "Pinned"
        }
    }

    var symbol: String {
        switch self {
        case .all: return "square.stack"
        case .text: return "text.alignleft"
        case .links: return "link"
        case .images: return "photo"
        case .files: return "doc"
        case .pinned: return "pin"
        }
    }

    func includes(_ item: ClipItem) -> Bool {
        switch self {
        case .all: return true
        case .text: return item.kind == .text
        case .links: return item.kind == .link
        case .images: return item.kind == .image
        case .files: return item.kind == .file
        case .pinned: return item.pinned
        }
    }
}
