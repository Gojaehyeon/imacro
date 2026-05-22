import Foundation

// MARK: - Virtual key codes
//
// macOS hardware-independent virtual key codes (Carbon HIToolbox `kVK_*`).
// Kept here so both apps share one source of truth without importing Carbon.

public enum VK {
    // Letters
    public static let a: UInt16 = 0,  s: UInt16 = 1,  d: UInt16 = 2,  f: UInt16 = 3
    public static let h: UInt16 = 4,  g: UInt16 = 5,  z: UInt16 = 6,  x: UInt16 = 7
    public static let c: UInt16 = 8,  v: UInt16 = 9,  b: UInt16 = 11, q: UInt16 = 12
    public static let w: UInt16 = 13, e: UInt16 = 14, r: UInt16 = 15, y: UInt16 = 16
    public static let t: UInt16 = 17, o: UInt16 = 31, u: UInt16 = 32, i: UInt16 = 34
    public static let p: UInt16 = 35, l: UInt16 = 37, j: UInt16 = 38, k: UInt16 = 40
    public static let n: UInt16 = 45, m: UInt16 = 46

    // Digits
    public static let one: UInt16 = 18, two: UInt16 = 19, three: UInt16 = 20, four: UInt16 = 21
    public static let six: UInt16 = 22, five: UInt16 = 23, nine: UInt16 = 25, seven: UInt16 = 26
    public static let eight: UInt16 = 28, zero: UInt16 = 29

    // Named keys
    public static let returnKey: UInt16 = 36, tab: UInt16 = 48, space: UInt16 = 49
    public static let delete: UInt16 = 51, escape: UInt16 = 53
    public static let leftArrow: UInt16 = 123, rightArrow: UInt16 = 124
    public static let downArrow: UInt16 = 125, upArrow: UInt16 = 126

    // Function keys
    public static let f1: UInt16 = 122, f2: UInt16 = 120, f3: UInt16 = 99, f4: UInt16 = 118
    public static let f5: UInt16 = 96,  f6: UInt16 = 97,  f7: UInt16 = 98, f8: UInt16 = 100
    public static let f9: UInt16 = 101, f10: UInt16 = 109, f11: UInt16 = 103, f12: UInt16 = 111
}

// MARK: - Catalog (for the editor's key picker + labels)

public struct KeyDefinition: Identifiable, Hashable {
    public var id: UInt16 { keyCode }
    public let label: String
    public let keyCode: UInt16
    public init(_ label: String, _ keyCode: UInt16) {
        self.label = label
        self.keyCode = keyCode
    }
}

public enum KeyCatalog {
    public static let letters: [KeyDefinition] = [
        .init("A", VK.a), .init("B", VK.b), .init("C", VK.c), .init("D", VK.d),
        .init("E", VK.e), .init("F", VK.f), .init("G", VK.g), .init("H", VK.h),
        .init("I", VK.i), .init("J", VK.j), .init("K", VK.k), .init("L", VK.l),
        .init("M", VK.m), .init("N", VK.n), .init("O", VK.o), .init("P", VK.p),
        .init("Q", VK.q), .init("R", VK.r), .init("S", VK.s), .init("T", VK.t),
        .init("U", VK.u), .init("V", VK.v), .init("W", VK.w), .init("X", VK.x),
        .init("Y", VK.y), .init("Z", VK.z),
    ]

    public static let digits: [KeyDefinition] = [
        .init("1", VK.one), .init("2", VK.two), .init("3", VK.three), .init("4", VK.four),
        .init("5", VK.five), .init("6", VK.six), .init("7", VK.seven), .init("8", VK.eight),
        .init("9", VK.nine), .init("0", VK.zero),
    ]

    public static let named: [KeyDefinition] = [
        .init("Return", VK.returnKey), .init("Tab", VK.tab), .init("Space", VK.space),
        .init("Delete", VK.delete), .init("Esc", VK.escape),
        .init("←", VK.leftArrow), .init("→", VK.rightArrow),
        .init("↑", VK.upArrow), .init("↓", VK.downArrow),
    ]

    public static let functionKeys: [KeyDefinition] = [
        .init("F1", VK.f1), .init("F2", VK.f2), .init("F3", VK.f3), .init("F4", VK.f4),
        .init("F5", VK.f5), .init("F6", VK.f6), .init("F7", VK.f7), .init("F8", VK.f8),
        .init("F9", VK.f9), .init("F10", VK.f10), .init("F11", VK.f11), .init("F12", VK.f12),
    ]

    public static let all: [KeyDefinition] = letters + digits + named + functionKeys

    private static let labelByCode: [UInt16: String] =
        Dictionary(uniqueKeysWithValues: all.map { ($0.keyCode, $0.label) })

    public static func label(for keyCode: UInt16) -> String? {
        labelByCode[keyCode]
    }
}
