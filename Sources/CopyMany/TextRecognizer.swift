import Foundation
import Vision

/// Reads text in copied images with Apple's Vision framework, so screenshots can be searched
/// and pasted as text. Everything happens on this Mac.
@MainActor
final class TextRecognizer {
    static let shared = TextRecognizer()

    private let queue = DispatchQueue(label: "copymany.ocr", qos: .utility)

    func read(_ item: ClipItem) {
        guard AppSettings.shared.readTextInImages, item.kind == .image, item.ocrText == nil,
              let url = HistoryStore.shared.imageURL(for: item) else { return }
        let id = item.id
        queue.async {
            guard let text = Self.recognize(url) else { return }
            Task { @MainActor in HistoryStore.shared.setRecognizedText(text, for: id) }
        }
    }

    /// Reads images saved before this feature existed, or while it was turned off.
    func readUnreadImages() {
        HistoryStore.shared.items.forEach(read)
    }

    nonisolated static func recognize(_ url: URL) -> String? {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        do { try VNImageRequestHandler(url: url).perform([request]) } catch { return nil }
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}
