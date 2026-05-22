import AppKit
import CoreGraphics

/// Performs deck actions on this Mac: synthesizes key chords, launches apps, opens URLs.
final class ActionExecutor {

    /// Posting key events to other apps requires the Accessibility permission.
    @discardableResult
    func ensureAccessibility(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }

    var isTrusted: Bool { AXIsProcessTrusted() }

    func run(_ action: DeckAction) {
        switch action {
        case .hotkey(let hk):    postHotkey(hk)
        case .launchApp(let id): launchApp(bundleID: id)
        case .openURL(let str):  openURL(str)
        }
    }

    // MARK: - Hotkey

    private func postHotkey(_ hk: Hotkey) {
        let source = CGEventSource(stateID: .combinedSessionState)
        let flags = cgFlags(from: hk.modifiers)

        guard let down = CGEvent(keyboardEventSource: source, virtualKey: hk.keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: hk.keyCode, keyDown: false)
        else { return }

        down.flags = flags
        up.flags = flags
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private func cgFlags(from mods: KeyModifiers) -> CGEventFlags {
        var flags: CGEventFlags = []
        if mods.contains(.command) { flags.insert(.maskCommand) }
        if mods.contains(.shift)   { flags.insert(.maskShift) }
        if mods.contains(.option)  { flags.insert(.maskAlternate) }
        if mods.contains(.control) { flags.insert(.maskControl) }
        return flags
    }

    // MARK: - App / URL

    private func launchApp(bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config)
    }

    private func openURL(_ string: String) {
        guard let url = URL(string: string) else { return }
        NSWorkspace.shared.open(url)
    }
}
