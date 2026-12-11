import AppKit
import ApplicationServices

enum Tiler {
    static let gap: CGFloat = 4

    // MARK: - Permission

    static func isTrusted(prompt: Bool) -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    // MARK: - Screens

    static func screenUnderMouse() -> NSScreen? {
        let p = NSEvent.mouseLocation
        return NSScreen.screens.first {
            p.x >= $0.frame.minX && p.x <= $0.frame.maxX && p.y >= $0.frame.minY && p.y <= $0.frame.maxY
        } ?? NSScreen.main
    }

    /// Converts an AppKit rect (bottom-left origin) to Accessibility/CG coordinates (top-left origin).
    static func toAX(_ r: CGRect) -> CGRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? r.height
        return CGRect(x: r.minX, y: primaryHeight - r.maxY, width: r.width, height: r.height)
    }

    // MARK: - Tiling

    static func tile(screen: NSScreen) {
        let screenRect = toAX(screen.frame)
        let area = toAX(screen.visibleFrame)   // excludes menu bar and Dock

        let windows = visibleWindows()
            .filter { screenRect.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
            .sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }

        guard !windows.isEmpty else { return }

        for (window, cell) in zip(windows, cells(count: windows.count, in: area)) {
            set(window.element, frame: cell)
        }
    }

    /// Grid with roughly sqrt(n) rows; every row fills the full width.
    /// 1 -> full, 2 -> halves, 3 -> thirds, 4 -> 2x2, 5 -> 3+2, 8 -> 4+4 ...
    /// Portrait screens get the same grid rotated (columns instead of rows).
    static func cells(count n: Int, in rect: CGRect) -> [CGRect] {
        let portrait = rect.height > rect.width
        let r = portrait ? CGRect(x: rect.minY, y: rect.minX, width: rect.height, height: rect.width) : rect

        let rows = max(1, Int(Double(n).squareRoot()))
        let rowHeight = (r.height - gap * CGFloat(rows + 1)) / CGFloat(rows)
        var result: [CGRect] = []
        var remaining = n

        for row in 0..<rows {
            let cols = Int((Double(remaining) / Double(rows - row)).rounded(.up))
            let colWidth = (r.width - gap * CGFloat(cols + 1)) / CGFloat(cols)
            let y = r.minY + gap + CGFloat(row) * (rowHeight + gap)
            for col in 0..<cols {
                let x = r.minX + gap + CGFloat(col) * (colWidth + gap)
                result.append(CGRect(x: x, y: y, width: colWidth, height: rowHeight))
            }
            remaining -= cols
        }

        return portrait
            ? result.map { CGRect(x: $0.minY, y: $0.minX, width: $0.height, height: $0.width) }
            : result
    }

    // MARK: - Windows

    struct Window {
        let element: AXUIElement
        let frame: CGRect
    }

    /// Standard, non-minimized windows of regular apps that are actually on screen
    /// in the current Space (cross-checked with the window server).
    static func visibleWindows() -> [Window] {
        let onScreen = onScreenWindowFrames()
        let me = ProcessInfo.processInfo.processIdentifier
        var result: [Window] = []

        for app in NSWorkspace.shared.runningApplications
        where app.activationPolicy == .regular && !app.isHidden && app.processIdentifier != me {
            let pid = app.processIdentifier
            guard let frames = onScreen[pid] else { continue }
            let axApp = AXUIElementCreateApplication(pid)
            guard let axWindows = attribute(axApp, kAXWindowsAttribute) as? [AXUIElement] else { continue }

            for w in axWindows {
                guard (attribute(w, kAXSubroleAttribute) as? String) == kAXStandardWindowSubrole,
                      (attribute(w, kAXMinimizedAttribute) as? Bool) != true,
                      (attribute(w, "AXFullScreen") as? Bool) != true,
                      let frame = frame(of: w),
                      frames.contains(where: { approximatelyEqual($0, frame) })
                else { continue }
                result.append(Window(element: w, frame: frame))
            }
        }
        return result
    }

    private static func onScreenWindowFrames() -> [pid_t: [CGRect]] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [:] }
        var map: [pid_t: [CGRect]] = [:]
        for info in list {
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict)
            else { continue }
            map[pid, default: []].append(bounds)
        }
        return map
    }

    private static func approximatelyEqual(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 2 && abs(a.minY - b.minY) < 2 &&
        abs(a.width - b.width) < 2 && abs(a.height - b.height) < 2
    }

    // MARK: - AX helpers

    private static func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private static func frame(of w: AXUIElement) -> CGRect? {
        guard let posValue = attribute(w, kAXPositionAttribute),
              let sizeValue = attribute(w, kAXSizeAttribute) else { return nil }
        var pos = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(posValue as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        return CGRect(origin: pos, size: size)
    }

    private static func set(_ w: AXUIElement, frame: CGRect) {
        var pos = frame.origin
        var size = frame.size
        guard let posValue = AXValueCreate(.cgPoint, &pos),
              let sizeValue = AXValueCreate(.cgSize, &size) else { return }
        // size -> position -> size: avoids the window being clamped by the screen edge mid-move.
        AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, sizeValue)
        AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, posValue)
        AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, sizeValue)
    }
}
