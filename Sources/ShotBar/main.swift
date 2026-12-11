// ShotBar: take screenshots from the menu bar.
// https://github.com/Retromadee/ShotBar  (MIT License)

import Cocoa
import ServiceManagement

enum Kind {
    case selection, window, fullScreen

    var title: String {
        switch self {
        case .selection:  return "Capture Selection"
        case .window:     return "Capture Window"
        case .fullScreen: return "Capture Full Screen"
        }
    }

    var symbol: String {
        switch self {
        case .selection:  return "rectangle.dashed"
        case .window:     return "macwindow"
        case .fullScreen: return "display"
        }
    }

    /// screencapture flags. Selection mode also lets you press Space to pick a window, like ⌘⇧4.
    var flags: [String] {
        switch self {
        case .selection:  return ["-i"]
        case .window:     return ["-i", "-W"]
        case .fullScreen: return []
        }
    }
}

enum Settings {
    static let d = UserDefaults.standard

    /// true = copy to clipboard (like ⌘⌃⇧4), false = save a file (like ⌘⇧4)
    static var toClipboard: Bool {
        get { d.object(forKey: "toClipboard") as? Bool ?? true }
        set { d.set(newValue, forKey: "toClipboard") }
    }

    static var delay: Int {
        get { d.integer(forKey: "delay") }
        set { d.set(newValue, forKey: "delay") }
    }

    /// Our own folder if chosen, otherwise the system screenshot location, otherwise the Desktop.
    static var folder: URL {
        get {
            if let p = d.string(forKey: "folder") { return URL(fileURLWithPath: p) }
            if let p = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") {
                return URL(fileURLWithPath: (p as NSString).expandingTildeInPath)
            }
            return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")
        }
        set { d.set(newValue.path, forKey: "folder") }
    }

    /// Same pattern macOS uses: "Screenshot 2026-12-11 at 09.41.05.png"
    static func fileURL() -> URL {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return folder.appendingPathComponent("Screenshot \(f.string(from: Date())).png")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()
    var capturing = false
    let isBundled = Bundle.main.bundleURL.pathExtension == "app"

    func applicationDidFinishLaunching(_ n: Notification) {
        guard let button = item.button else { return }
        button.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "ShotBar")
        button.toolTip = "Click to capture a selection · Right-click for options"
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        menu.delegate = self

        if isBundled && !Settings.d.bool(forKey: "didOfferLogin") {
            Settings.d.set(true, forKey: "didOfferLogin")
            try? SMAppService.mainApp.register()
        }
    }

    // MARK: Clicks

    @objc func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true {
            item.menu = menu
            item.button?.performClick(nil)
            item.menu = nil
        } else {
            capture(.selection)
        }
    }

    // MARK: Capture

    func capture(_ kind: Kind) {
        guard !capturing, ensurePermission() else { return }
        capturing = true

        var args = kind.flags
        let delay = Settings.delay
        if delay > 0 { args += ["-T", String(delay)] }
        let file: URL? = Settings.toClipboard ? nil : Settings.fileURL()
        if let file { args.append(file.path) } else { args.append("-c") }

        // Let the menu finish closing so it isn't in the shot.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            DispatchQueue.global(qos: .userInitiated).async {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                p.arguments = args
                try? p.run()
                p.waitUntilExit()
                DispatchQueue.main.async { self.capturing = false }
            }
        }
    }

    /// screencapture runs as our child, so macOS asks *this app* for Screen Recording permission.
    func ensurePermission() -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        let asked = Settings.d.bool(forKey: "askedPermission")
        Settings.d.set(true, forKey: "askedPermission")
        if !asked && CGRequestScreenCaptureAccess() { return true }   // first time: system prompt

        activate()
        let alert = NSAlert()
        alert.messageText = "ShotBar needs Screen Recording permission"
        alert.informativeText = """
        Without it, screenshots only show your desktop picture.

        Open System Settings › Privacy & Security › Screen & System Audio Recording, \
        turn on ShotBar, then quit and reopen ShotBar.
        """
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
        return false
    }

    func activate() {
        if #available(macOS 14, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        for kind in [Kind.selection, .window, .fullScreen] {
            let mi = add(m, kind.title, #selector(captureFromMenu(_:)))
            mi.representedObject = kind
            mi.image = NSImage(systemSymbolName: kind.symbol, accessibilityDescription: nil)
        }
        add(m, "Screenshot Toolbar…", #selector(openToolbar)).image =
            NSImage(systemSymbolName: "camera.on.rectangle", accessibilityDescription: nil)

        m.addItem(.separator())
        header(m, "Save To")
        add(m, "Clipboard", #selector(setClipboard)).state = Settings.toClipboard ? .on : .off
        let folderItem = add(m, Settings.folder.lastPathComponent, #selector(setFile))
        folderItem.state = Settings.toClipboard ? .off : .on
        folderItem.toolTip = Settings.folder.path
        add(m, "Choose Folder…", #selector(chooseFolder))
        add(m, "Show Folder in Finder", #selector(showFolder))

        m.addItem(.separator())
        header(m, "Timer")
        for (title, secs) in [("None", 0), ("5 Seconds", 5), ("10 Seconds", 10)] {
            let mi = add(m, title, #selector(setDelay(_:)))
            mi.tag = secs
            mi.state = Settings.delay == secs ? .on : .off
        }

        m.addItem(.separator())
        if isBundled {
            add(m, "Open at Login", #selector(toggleLogin)).state =
                SMAppService.mainApp.status == .enabled ? .on : .off
        }
        add(m, "Quit ShotBar", #selector(NSApplication.terminate(_:)), key: "q").target = NSApp
    }

    func header(_ m: NSMenu, _ title: String) {
        let h = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        h.isEnabled = false
        m.addItem(h)
    }

    @discardableResult
    func add(_ m: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let mi = NSMenuItem(title: title, action: action, keyEquivalent: key)
        mi.target = self
        m.addItem(mi)
        return mi
    }

    @objc func captureFromMenu(_ sender: NSMenuItem) {
        if let kind = sender.representedObject as? Kind { capture(kind) }
    }

    @objc func openToolbar() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Screenshot.app"))
    }

    @objc func setClipboard() { Settings.toClipboard = true }
    @objc func setFile() { Settings.toClipboard = false }
    @objc func setDelay(_ sender: NSMenuItem) { Settings.delay = sender.tag }

    @objc func chooseFolder() {
        activate()
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = Settings.folder
        panel.prompt = "Save Screenshots Here"
        if panel.runModal() == .OK, let url = panel.url {
            Settings.folder = url
            Settings.toClipboard = false
        }
    }

    @objc func showFolder() { NSWorkspace.shared.open(Settings.folder) }

    @objc func toggleLogin() {
        let svc = SMAppService.mainApp
        do {
            if svc.status == .enabled { try svc.unregister() } else { try svc.register() }
        } catch {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
