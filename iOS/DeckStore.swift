import Foundation
import SwiftUI

/// Holds the user's button grid and persists it to UserDefaults as JSON.
@MainActor
final class DeckStore: ObservableObject {
    @Published var buttons: [DeckButton] {
        didSet { save() }
    }

    private let key = "imacro.buttons.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([DeckButton].self, from: data) {
            buttons = saved
        } else {
            buttons = []   // start empty — the user adds their own
        }
        let didClose = seedOnce("imacro.seeded.closeWindow.v1", .closeWindow)
        let didMC = seedOnce("imacro.seeded.missionControl.v1", .missionControl)
        let didCmdTab = seedOnce("imacro.seeded.commandTab.v1", .commandTab)
        let didMigrate = restyleCloseWindow()
        if didClose || didMC || didCmdTab || didMigrate { save() }
    }

    /// Adds a built-in preset exactly once (per flag). Honors later deletion.
    private func seedOnce(_ flag: String, _ button: DeckButton) -> Bool {
        guard !UserDefaults.standard.bool(forKey: flag) else { return false }
        UserDefaults.standard.set(true, forKey: flag)
        buttons.append(button)
        return true
    }

    /// One-time refresh of any existing ⌘W key to the new label-less gray design.
    private func restyleCloseWindow() -> Bool {
        let flag = "imacro.migrated.closeWindowStyle.v2"
        guard !UserDefaults.standard.bool(forKey: flag) else { return false }
        UserDefaults.standard.set(true, forKey: flag)
        var changed = false
        for i in buttons.indices {
            guard case .hotkey(let hk) = buttons[i].action,
                  hk.keyCode == VK.w, hk.modifiers == .command else { continue }
            buttons[i].title = ""
            buttons[i].systemImage = "xmark"
            buttons[i].colorHex = "8E8E93"
            changed = true
        }
        return changed
    }

    func add(_ button: DeckButton) {
        buttons.append(button)
    }

    func update(_ button: DeckButton) {
        guard let idx = buttons.firstIndex(where: { $0.id == button.id }) else { return }
        buttons[idx] = button
    }

    func delete(_ button: DeckButton) {
        buttons.removeAll { $0.id == button.id }
    }

    func move(from source: IndexSet, to destination: Int) {
        buttons.move(fromOffsets: source, toOffset: destination)
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(buttons) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

// MARK: - Color <-> Hex

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var value: UInt64 = 0
        Scanner(string: s).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

enum DeckPalette {
    static let swatches = [
        "3478F6", "34C759", "FF9500", "AF52DE",
        "FF2D55", "5856D6", "00C7BE", "007AFF",
        "FF3B30", "FFCC00", "8E8E93", "1C1C1E",
    ]
}
