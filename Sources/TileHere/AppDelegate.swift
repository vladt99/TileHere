import AppKit
import Carbon
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var layoutItem: NSMenuItem!
    private var loginItem: NSMenuItem!
    private var shortcutItem: NSMenuItem!
    private var hotKey: HotKey?
    private static let shortcutKey = "shortcutEnabled"
    /// The screen whose menu bar was clicked to open the menu.
    private var target: Tiler.Target?
    /// All window work runs here, in order, so the menu bar never freezes on a slow app.
    private let queue = DispatchQueue(label: "TileHere.tiling", qos: .userInitiated)
    /// Windows found while the menu was open (only touched on `queue`).
    private var prefetched: [Tiler.Window]?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = MenuBarIcon.make()

        let menu = NSMenu()
        menu.delegate = self

        layoutItem = NSMenuItem(title: "Auto Layout", action: #selector(autoLayout), keyEquivalent: "")
        layoutItem.target = self
        menu.addItem(layoutItem)

        menu.addItem(.separator())

        // Off by default: as a global shortcut, ⌘T replaces "New Tab" in every app.
        shortcutItem = NSMenuItem(title: "Shortcut \u{2318}T", action: #selector(toggleShortcut), keyEquivalent: "")
        shortcutItem.target = self
        shortcutItem.toolTip = "Tile the screen under the mouse with \u{2318}T. While on, \u{2318}T no longer opens new tabs in other apps."
        menu.addItem(shortcutItem)

        loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit TileHere", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu
        applyShortcut()

        // Ask for Accessibility permission up front (needed to move other apps' windows).
        _ = Tiler.isTrusted(prompt: true)
        Tiler.limitAXTimeout()
    }

    func menuWillOpen(_ menu: NSMenu) {
        // The mouse is on the menu bar that was just clicked: that's the screen to tile.
        guard let screen = Tiler.screenUnderMouse() else { return }
        let target = Tiler.Target(screen)
        self.target = target
        layoutItem.title = NSScreen.screens.count > 1 ? "Auto Layout \u{201C}\(screen.localizedName)\u{201D}" : "Auto Layout"
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off

        // Find the windows while the menu is open, so the click only has to move them.
        guard AXIsProcessTrusted() else { return }
        queue.async { self.prefetched = Tiler.windows(on: target) }
    }

    @objc private func autoLayout() {
        guard Tiler.isTrusted(prompt: true) else { return }
        guard let target = target ?? Tiler.screenUnderMouse().map(Tiler.Target.init) else { return }
        queue.async {
            Tiler.tile(target, windows: self.prefetched)
            self.prefetched = nil
        }
    }

    @objc private func toggleShortcut() {
        let defaults = UserDefaults.standard
        defaults.set(!defaults.bool(forKey: Self.shortcutKey), forKey: Self.shortcutKey)
        applyShortcut()
    }

    private func applyShortcut() {
        let enabled = UserDefaults.standard.bool(forKey: Self.shortcutKey)
        shortcutItem.state = enabled ? .on : .off
        // Show ⌘T next to Auto Layout only while the shortcut is active.
        layoutItem.keyEquivalent = enabled ? "t" : ""
        layoutItem.keyEquivalentModifierMask = .command
        hotKey = enabled ? HotKey(keyCode: kVK_ANSI_T, modifiers: cmdKey) { [weak self] in self?.tileUnderMouse() } : nil
    }

    /// Shortcut path: no menu, so tile the screen the mouse is on.
    private func tileUnderMouse() {
        guard Tiler.isTrusted(prompt: true), let screen = Tiler.screenUnderMouse() else { return }
        let target = Tiler.Target(screen)
        queue.async { Tiler.tile(target) }
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not change Launch at Login"
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
