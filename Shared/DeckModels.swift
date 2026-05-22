import Foundation

// MARK: - Modifiers

/// Keyboard modifier flags, kept platform-neutral (mapped to CGEventFlags on the host).
public struct KeyModifiers: OptionSet, Codable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let command = KeyModifiers(rawValue: 1 << 0)
    public static let shift   = KeyModifiers(rawValue: 1 << 1)
    public static let option  = KeyModifiers(rawValue: 1 << 2)
    public static let control = KeyModifiers(rawValue: 1 << 3)

    /// "⌃⌥⇧⌘" style label for display.
    public var symbols: String {
        var s = ""
        if contains(.control) { s += "⌃" }
        if contains(.option)  { s += "⌥" }
        if contains(.shift)   { s += "⇧" }
        if contains(.command) { s += "⌘" }
        return s
    }
}

// MARK: - Hotkey

/// A key chord: a macOS virtual key code plus modifier flags.
public struct Hotkey: Codable, Hashable {
    public var keyCode: UInt16
    public var modifiers: KeyModifiers

    public init(keyCode: UInt16, modifiers: KeyModifiers = []) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public var label: String {
        modifiers.symbols + (KeyCatalog.label(for: keyCode) ?? "?")
    }
}

// MARK: - Action

/// What a button does when tapped.
public enum DeckAction: Codable, Hashable {
    case hotkey(Hotkey)
    case launchApp(bundleID: String)
    case openURL(String)

    public var summary: String {
        switch self {
        case .hotkey(let hk):       return hk.label
        case .launchApp(let id):    return id
        case .openURL(let url):     return url
        }
    }
}

// MARK: - Button

/// A single configurable button on the phone's grid.
public struct DeckButton: Codable, Identifiable, Hashable {
    public var id: UUID
    public var title: String
    public var systemImage: String   // SF Symbol name (fallback when no real icon)
    public var colorHex: String      // e.g. "3478F6"
    public var action: DeckAction
    /// Real app icon (PNG), embedded so it travels with the button and shows offline.
    public var iconPNG: Data?

    public init(id: UUID = UUID(),
                title: String,
                systemImage: String,
                colorHex: String = "3478F6",
                action: DeckAction,
                iconPNG: Data? = nil) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.colorHex = colorHex
        self.action = action
        self.iconPNG = iconPNG
    }
}

/// One installed application on the Mac, used by the editor's app picker.
public struct AppInfo: Codable, Identifiable, Hashable {
    public var bundleID: String
    public var name: String
    public var id: String { bundleID }

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

// MARK: - Built-in presets

public extension DeckButton {
    /// Closes the Mac's frontmost window (⌘W). Label-less gray key.
    static var closeWindow: DeckButton {
        DeckButton(title: "",
                   systemImage: "xmark",
                   colorHex: "8E8E93",
                   action: .hotkey(Hotkey(keyCode: VK.w, modifiers: .command)))
    }

    /// Opens Mission Control (⌃↑).
    static var missionControl: DeckButton {
        DeckButton(title: "미션 컨트롤",
                   systemImage: "rectangle.3.group",
                   colorHex: "00C7BE",
                   action: .hotkey(Hotkey(keyCode: VK.upArrow, modifiers: .control)))
    }

    /// Switches apps (⌘⇥). Label-less gray key.
    static var commandTab: DeckButton {
        DeckButton(title: "",
                   systemImage: "command",
                   colorHex: "8E8E93",
                   action: .hotkey(Hotkey(keyCode: VK.tab, modifiers: .command)))
    }
}
