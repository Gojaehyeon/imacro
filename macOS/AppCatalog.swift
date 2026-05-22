import AppKit

/// Enumerates installed apps and extracts their real icons as PNG.
enum AppCatalog {

    private static let searchDirs: [String] = [
        "/Applications",
        "/Applications/Utilities",
        "/System/Applications",
        "/System/Applications/Utilities",
        (NSString(string: "~/Applications").expandingTildeInPath),
    ]

    /// Installed apps (name + bundle id), de-duplicated and sorted by name.
    static func installedApps() -> [AppInfo] {
        let fm = FileManager.default
        var seen = Set<String>()
        var result: [AppInfo] = []

        for dir in searchDirs {
            guard let items = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for item in items where item.hasSuffix(".app") {
                let path = "\(dir)/\(item)"
                guard let bundle = Bundle(path: path),
                      let id = bundle.bundleIdentifier,
                      !seen.contains(id) else { continue }
                seen.insert(id)
                let name = fm.displayName(atPath: path)
                    .replacingOccurrences(of: ".app", with: "")
                result.append(AppInfo(bundleID: id, name: name))
            }
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// The app's real icon, rendered to `size`×`size` PNG and base64-encoded.
    static func iconPNGBase64(bundleID: String, size: CGFloat = 256) -> String? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        return icon.pngBase64(side: size)
    }
}

private extension NSImage {
    func pngBase64(side: CGFloat) -> String? {
        let target = NSSize(width: side, height: side)
        let canvas = NSImage(size: target)
        canvas.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        draw(in: NSRect(origin: .zero, size: target),
             from: NSRect(origin: .zero, size: size),
             operation: .copy,
             fraction: 1.0)
        canvas.unlockFocus()

        guard let tiff = canvas.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return nil }
        return png.base64EncodedString()
    }
}
