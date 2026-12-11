import AppKit

/// Menu bar glyph matching the app icon: a menu bar strip above a 2x2 grid of windows.
/// Drawn as a template image so macOS tints it for light/dark menu bars.
enum MenuBarIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.withAlphaComponent(0.55).setFill()
            NSBezierPath(roundedRect: NSRect(x: 1, y: 1.5, width: 16, height: 2.5), xRadius: 1.25, yRadius: 1.25).fill()

            let gap: CGFloat = 1.5, top: CGFloat = 5.5
            let w = (16 - gap) / 2, h = (17 - top - gap) / 2
            for row in 0..<2 {
                for col in 0..<2 {
                    NSColor.black.withAlphaComponent(row == 0 && col == 0 ? 1 : 0.7).setFill()
                    let r = NSRect(x: 1 + CGFloat(col) * (w + gap), y: top + CGFloat(row) * (h + gap), width: w, height: h)
                    NSBezierPath(roundedRect: r, xRadius: 1.5, yRadius: 1.5).fill()
                }
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "TileHere"
        return image
    }
}
