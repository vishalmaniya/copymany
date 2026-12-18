import AppKit
import Foundation
import Testing
@testable import CopyMany

private func text(_ s: String, kind: ClipKind = .text) -> ClipItem {
    ClipItem(kind: kind, text: s, contentHash: s)
}

@MainActor
@Suite struct PastingTogether {
    @Test func joinsInTheOrderGiven() {
        let items = [text("C"), text("A"), text("https://b.example", kind: .link)]
        #expect(PasteService.joinedText(items, separator: "\n") == "C\nA\nhttps://b.example")
        #expect(PasteService.joinedText(items, separator: JoinStyle.tab.separator) == "C\tA\thttps://b.example")
    }

    @Test func refusesMixesThatCannotBeOneClipboardItem() {
        let image = ClipItem(kind: .image, contentHash: "i")
        #expect(PasteService.joinedText([text("A"), image], separator: "\n") == nil)
        #expect(PasteService.joinedText([], separator: "\n") == nil)
    }
}

@Suite struct Searching {
    @Test func findsTextInsideImages() {
        var image = ClipItem(kind: .image, contentHash: "i")
        #expect(!image.matches(["invoice"]))
        image.ocrText = "Invoice 2071\nTotal $184.50"
        #expect(image.matches(["invoice", "184.50"]))
        #expect(image.plainText == "Invoice 2071\nTotal $184.50")
    }

    @Test func findsAndShowsNames() {
        var item = text("221 Harbor Street")
        item.name = "Home address"
        #expect(item.title == "Home address")
        #expect(item.matches(["home"]))
        #expect(item.matches(["harbor"]))
    }

    @Test func imageWithoutTextHasNoPlainText() {
        var image = ClipItem(kind: .image, contentHash: "i")
        image.ocrText = ""
        #expect(image.plainText == nil)
    }
}

@Suite struct OldHistory {
    /// Version 1.0 files have no name or ocrText. They must keep loading.
    @Test func versionOneItemsStillDecode() throws {
        let json = #"[{"id":"6F1B3E0C-4B0E-4B0B-9A53-0E5C0C6C7A11","kind":"text","text":"hi","copiedAt":0,"pinned":true,"contentHash":"x"}]"#
        let items = try JSONDecoder().decode([ClipItem].self, from: Data(json.utf8))
        #expect(items.first?.text == "hi")
        #expect(items.first?.name == nil)
    }
}

@MainActor
@Suite struct Links {
    @Test(arguments: [("https://example.com/a?b=1", true), ("mailto:a@example.com", true),
                      ("example.com", false), ("see https://example.com", false)])
    func detectsLinks(_ input: String, _ expected: Bool) {
        #expect(ClipboardMonitor.isLink(input) == expected)
    }
}

/// Runs against a throwaway folder: `make test` sets COPYMANY_DATA_DIR.
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["COPYMANY_DATA_DIR"] != nil), .serialized)
struct Store {
    @Test func unreadableHistoryIsSetAsideAndImagesSurvive() throws {
        let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["COPYMANY_DATA_DIR"]!)
        // `make test` plants a broken history.json and an image before the app code runs.
        let store = HistoryStore.shared
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(files.contains { $0.hasPrefix("history-unreadable-") })
        #expect(FileManager.default.fileExists(atPath: store.imagesDirectory.appendingPathComponent("keep.png").path))
    }

    @Test func snippetsAreCreatedPinnedAndEditable() {
        let store = HistoryStore.shared
        store.saveSnippet(id: nil, name: " Greeting ", text: "Hello")
        let item = store.items.first { $0.text == "Hello" }
        #expect(item?.pinned == true)
        #expect(item?.name == "Greeting")

        store.saveSnippet(id: item!.id, name: "", text: "https://example.com")
        let edited = store.items.first { $0.id == item!.id }
        #expect(edited?.name == nil)
        #expect(edited?.kind == .link)
        #expect(edited?.contentHash != item?.contentHash)
    }

    @Test func picksKeepTheirOrderAcrossSearches() {
        let store = HistoryStore.shared
        for s in ["one", "two", "three"] { store.add(text(s)) }
        let id = { (s: String) in store.items.first { $0.text == s }!.id }
        let model = PanelModel()
        model.togglePick(id("three"))
        model.query = "one"
        model.togglePick(id("one"))
        model.query = ""
        #expect(model.pickedItems.map(\.text) == ["three", "one"])
        model.togglePick(id("three"))
        #expect(model.pickedItems.map(\.text) == ["one"])
        store.delete(id("one"))
        #expect(model.pickedItems.isEmpty)
    }
}
