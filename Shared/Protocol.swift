import Foundation

// MARK: - Wire protocol
//
// Phone ⇄ Mac speak newline-delimited JSON over a plain TCP connection.
// Each message is one JSON object followed by "\n". Both apps compile these
// exact types, so Codable's synthesized format is the contract.

/// Bonjour service type advertised by the Mac host and browsed by the phone.
public enum Service {
    public static let type = "_imacro._tcp"
}

/// phone → Mac
public enum ClientMessage: Codable, Hashable {
    case run(DeckAction)
    case ping
    case listApps
    case requestIcon(bundleID: String)
}

/// Mac → phone
public enum ServerMessage: Codable, Hashable {
    case hello(host: String, version: String)
    case ack(ok: Bool, detail: String?)
    case pong
    case apps([AppInfo])
    case icon(bundleID: String, pngBase64: String)
}

// MARK: - Newline-delimited framing helpers

public enum Wire {
    private static let newline = UInt8(0x0A)

    /// Encode a message to a single JSON line (terminated with "\n").
    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        var data = try JSONEncoder().encode(value)
        data.append(newline)
        return data
    }

    /// Split an accumulating buffer into complete lines, returning the
    /// decoded payloads and the leftover bytes that form a partial line.
    public static func drainLines(from buffer: inout Data) -> [Data] {
        var lines: [Data] = []
        while let idx = buffer.firstIndex(of: newline) {
            let line = buffer.subdata(in: buffer.startIndex..<idx)
            buffer.removeSubrange(buffer.startIndex...idx)
            if !line.isEmpty { lines.append(line) }
        }
        return lines
    }
}
