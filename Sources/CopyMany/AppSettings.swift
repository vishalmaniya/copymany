import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var key: String

    static let standard = Shortcut(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey | shiftKey), key: "V")

    var display: String {
        var s = ""
        if modifiers & UInt32(controlKey) != 0 { s += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { s += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { s += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { s += "⌘" }
        return s + key
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var m: UInt32 = 0
        if flags.contains(.command) { m |= UInt32(cmdKey) }
        if flags.contains(.shift) { m |= UInt32(shiftKey) }
        if flags.contains(.option) { m |= UInt32(optionKey) }
        if flags.contains(.control) { m |= UInt32(controlKey) }
        return m
    }

    static func keyName(for event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_Home: return "↖"
        case kVK_End: return "↘"
        case kVK_PageUp: return "⇞"
        case kVK_PageDown: return "⇟"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default:
            return KeyboardLayout.character(for: event.keyCode)
                ?? event.charactersIgnoringModifiers?.uppercased()
                ?? "?"
        }
    }
}

enum KeyboardLayout {
    static func character(for keyCode: UInt16) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let ptr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
        var deadKeyState: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = data.withUnsafeBytes { raw -> OSStatus in
            guard let layout = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return -1 }
            return UCKeyTranslate(layout, keyCode, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                  OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState, 4, &length, &chars)
        }
        guard status == noErr, length > 0 else { return nil }
        let s = String(utf16CodeUnits: chars, count: length).uppercased()
        return s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : s
    }
}

/// What goes between items when several are pasted together.
enum JoinStyle: String, CaseIterable, Identifiable {
    case newline, blankLine, space, comma, tab

    var id: String { rawValue }

    var separator: String {
        switch self {
        case .newline: return "\n"
        case .blankLine: return "\n\n"
        case .space: return " "
        case .comma: return ", "
        case .tab: return "\t"
        }
    }

    var label: String {
        switch self {
        case .newline: return "New line"
        case .blankLine: return "Blank line"
        case .space: return "Space"
        case .comma: return "Comma"
        case .tab: return "Tab (fills spreadsheet columns)"
        }
    }
}

enum PopupPosition: String, CaseIterable, Identifiable {
    case center, cursor

    var id: String { rawValue }

    var label: String {
        switch self {
        case .center: return "In the center of the screen"
        case .cursor: return "Next to the text cursor"
        }
    }
}

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    static let builtInExcludedApps: Set<String> = [
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.agilebits.onepassword-osx",
        "com.bitwarden.desktop",
        "com.apple.keychainaccess",
        "com.apple.Passwords",
        "com.lastpass.LastPass",
        "com.dashlane.dashlanephonefinal",
        "org.keepassxc.keepassxc",
    ]

    private enum Keys {
        static let shortcut = "shortcut"
        static let maxItems = "maxItems"
        static let retentionDays = "retentionDays"
        static let captureImages = "captureImages"
        static let pasteDirectly = "pasteDirectly"
        static let popupPosition = "popupPosition"
        static let excludedApps = "excludedApps"
        static let joinStyle = "joinStyle"
        static let readTextInImages = "readTextInImages"
        static let hasLaunchedBefore = "hasLaunchedBefore"
    }

    private let defaults = UserDefaults.standard

    @Published var shortcut: Shortcut {
        didSet { if let data = try? JSONEncoder().encode(shortcut) { defaults.set(data, forKey: Keys.shortcut) } }
    }
    @Published var maxItems: Int { didSet { defaults.set(maxItems, forKey: Keys.maxItems) } }
    @Published var retentionDays: Int { didSet { defaults.set(retentionDays, forKey: Keys.retentionDays) } }
    @Published var captureImages: Bool { didSet { defaults.set(captureImages, forKey: Keys.captureImages) } }
    @Published var pasteDirectly: Bool { didSet { defaults.set(pasteDirectly, forKey: Keys.pasteDirectly) } }
    @Published var popupPosition: PopupPosition { didSet { defaults.set(popupPosition.rawValue, forKey: Keys.popupPosition) } }
    @Published var joinStyle: JoinStyle { didSet { defaults.set(joinStyle.rawValue, forKey: Keys.joinStyle) } }
    @Published var readTextInImages: Bool { didSet { defaults.set(readTextInImages, forKey: Keys.readTextInImages) } }
    @Published var excludedApps: [String] { didSet { defaults.set(excludedApps, forKey: Keys.excludedApps) } }

    var hasLaunchedBefore: Bool {
        get { defaults.bool(forKey: Keys.hasLaunchedBefore) }
        set { defaults.set(newValue, forKey: Keys.hasLaunchedBefore) }
    }

    private init() {
        defaults.register(defaults: [
            Keys.maxItems: 200,
            Keys.retentionDays: 30,
            Keys.captureImages: true,
            Keys.pasteDirectly: true,
            Keys.popupPosition: PopupPosition.center.rawValue,
            Keys.joinStyle: JoinStyle.newline.rawValue,
            Keys.readTextInImages: true,
            Keys.excludedApps: [String](),
        ])
        if let data = defaults.data(forKey: Keys.shortcut),
           let saved = try? JSONDecoder().decode(Shortcut.self, from: data) {
            shortcut = saved
        } else {
            shortcut = .standard
        }
        maxItems = defaults.integer(forKey: Keys.maxItems)
        retentionDays = defaults.integer(forKey: Keys.retentionDays)
        captureImages = defaults.bool(forKey: Keys.captureImages)
        pasteDirectly = defaults.bool(forKey: Keys.pasteDirectly)
        popupPosition = PopupPosition(rawValue: defaults.string(forKey: Keys.popupPosition) ?? "") ?? .center
        joinStyle = JoinStyle(rawValue: defaults.string(forKey: Keys.joinStyle) ?? "") ?? .newline
        readTextInImages = defaults.bool(forKey: Keys.readTextInImages)
        excludedApps = defaults.stringArray(forKey: Keys.excludedApps) ?? []
    }

    func isExcluded(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return Self.builtInExcludedApps.contains(bundleID) || excludedApps.contains(bundleID)
    }
}
