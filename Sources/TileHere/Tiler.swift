import AppKit
import ApplicationServices

enum Tiler {
    static let gap: CGFloat = 4

    // MARK: - Permission

    /// A hung app must not freeze tiling for the default 6 s.
    static func limitAXTimeout() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0)
    }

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

    /// Screen geometry in AX coordinates, captured on the main thread so tiling can run off it.
    struct Target {
        let frame: CGRect   // whole screen: decides which windows belong to it
        let area: CGRect    // visible frame: excludes menu bar and Dock

        init(_ screen: NSScreen) {
            frame = Tiler.toAX(screen.frame)
            area = Tiler.toAX(screen.visibleFrame)
        }
    }

    /// Tiles `windows` (or, if nil, the windows currently on the target screen). Safe off the main thread.
    static func tile(_ target: Target, windows found: [Window]? = nil) {
        let area = target.area
        let windows = (found ?? windows(on: target))
            .sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }
        guard !windows.isEmpty else { return }

        let targets = zip(windows, cells(count: windows.count, in: area)).map { ($0.0, $0.1) }
        // Apps resize their windows independently, so move each app's windows in parallel.
        let byApp = Array(Dictionary(grouping: targets, by: { $0.0.pid }).values)
        DispatchQueue.concurrentPerform(iterations: byApp.count) { i in
            let group = byApp[i]
            withoutEnhancedUI(pid: group[0].0.pid) {
                for (window, cell) in group { set(window.element, frame: cell) }
            }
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
        let pid: pid_t
        let element: AXUIElement
        let frame: CGRect
    }

    /// Standard windows of regular apps that are visible on `screen` in the current Space.
    /// The window server tells us cheaply which apps have windows there, so only those apps
    /// are asked over Accessibility (asking every app is slow: napping apps take ~1.5 s to answer).
    static func windows(on target: Target) -> [Window] {
        let screenRect = target.frame
        let me = ProcessInfo.processInfo.processIdentifier
        let candidates = onScreenWindowFrames()
            .mapValues { $0.filter { screenRect.contains(CGPoint(x: $0.midX, y: $0.midY)) } }
            .filter { pid, frames in
                guard !frames.isEmpty, pid != me,
                      let app = NSRunningApplication(processIdentifier: pid) else { return false }
                return app.activationPolicy == .regular && !app.isHidden
            }
        let pids = Array(candidates.keys)

        var perApp = [[Window]](repeating: [], count: pids.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: pids.count) { i in
            let found = windows(pid: pids[i], matching: candidates[pids[i]]!)
            lock.lock(); perApp[i] = found; lock.unlock()
        }
        return perApp.flatMap { $0 }
    }

    private static func windows(pid: pid_t, matching frames: [CGRect]) -> [Window] {
        let axApp = AXUIElementCreateApplication(pid)
        guard let axWindows = attribute(axApp, kAXWindowsAttribute) as? [AXUIElement] else { return [] }
        return axWindows.compactMap { w in
            // Frame first: it filters out windows on other screens/Spaces before more queries.
            guard let frame = frame(of: w),
                  frames.contains(where: { approximatelyEqual($0, frame) }),
                  (attribute(w, kAXSubroleAttribute) as? String) == kAXStandardWindowSubrole
            else { return nil }
            return Window(pid: pid, element: w, frame: frame)
        }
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
        AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, sizeValue)
        AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, posValue)
        // Only if the window got clamped by the screen edge while moving.
        if let now = self.frame(of: w), now.size != frame.size {
            AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, sizeValue)
        }
    }

    /// Some apps (Chrome, Electron, ...) animate every AX move while "enhanced UI" is on,
    /// which makes tiling crawl. Turn it off for the duration, like other window managers do.
    private static func withoutEnhancedUI(pid: pid_t, _ body: () -> Void) {
        let axApp = AXUIElementCreateApplication(pid)
        let key = "AXEnhancedUserInterface" as CFString
        let wasOn = (attribute(axApp, key as String) as? Bool) == true
        if wasOn { AXUIElementSetAttributeValue(axApp, key, kCFBooleanFalse) }
        body()
        if wasOn { AXUIElementSetAttributeValue(axApp, key, kCFBooleanTrue) }
    }
}
