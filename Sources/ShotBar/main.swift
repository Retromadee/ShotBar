// ShotBar: take screenshots from the menu bar.
// https://github.com/Retromadee/ShotBar  (MIT License)

import Cocoa
import Security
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

// MARK: - Updates

/// Checks GitHub for a newer release at launch and once a day, and installs it in place: downloads the
/// DMG, checks the app inside is ShotBar at the expected version, swaps it in and reopens it.
/// The only requests are for the public release page and DMG; nothing about the user is sent.
final class Updater {
    static let repo = "https://github.com/Retromadee/ShotBar"
    static let bundleID = "io.github.retromadee.shotbar"

    enum State: Equatable { case idle, available(String), downloading, installing }

    private(set) var state = State.idle
    private(set) var notes = ""
    private var timer: Timer?
    private let defaults = UserDefaults.standard

    static var current: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    func start() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in self?.check(userInitiated: false) }
        let t = Timer.scheduledTimer(withTimeInterval: 24 * 3600, repeats: true) { [weak self] _ in
            self?.check(userInitiated: false)
        }
        t.tolerance = 3600
        timer = t
    }

    /// One HEAD request: GitHub redirects …/releases/latest to …/releases/tag/vX.Y.Z.
    /// (Not the GitHub API, which rate-limits shared networks.)
    func check(userInitiated: Bool) {
        guard state != .downloading, state != .installing else { return }
        var req = URLRequest(url: URL(string: Self.repo + "/releases/latest")!, timeoutInterval: 20)
        req.httpMethod = "HEAD"
        req.setValue("ShotBar/\(Self.current)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { _, resp, _ in
            let http = resp as? HTTPURLResponse
            let tag = http?.statusCode == 200 ? http?.url.flatMap(Self.tag(fromReleasePage:)) : nil
            DispatchQueue.main.async { self.finishCheck(tag: tag, userInitiated: userInitiated) }
        }.resume()
    }

    private func finishCheck(tag: String?, userInitiated: Bool) {
        guard let tag else {
            if userInitiated { Self.say("Couldn't check for updates", "ShotBar couldn't reach GitHub. Check your internet connection and try again.") }
            return
        }
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        guard Self.isNewer(version, than: Self.current) else {
            state = .idle
            if userInitiated { Self.say("You're up to date", "ShotBar \(Self.current) is the newest version.") }
            return
        }
        let isNew = state != .available(version)
        state = .available(version)
        // Pop up once per new version (or whenever asked); after that it waits in the menu.
        let skipped = defaults.string(forKey: "skippedVersion") == version
        let shown = defaults.string(forKey: "offeredVersion") == version
        guard userInitiated || (isNew && !skipped && !shown) else { return }
        defaults.set(version, forKey: "offeredVersion")
        fetchNotes(tag: tag) { self.offer() }
    }

    /// The release notes from GitHub's API, if it answers. The update works without them.
    private func fetchNotes(tag: String, then done: @escaping () -> Void) {
        let url = URL(string: "https://api.github.com/repos/Retromadee/ShotBar/releases/tags/\(tag)")!
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: req) { data, _, _ in
            let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            let body = Self.plain(json?["body"] as? String ?? "")
            DispatchQueue.main.async {
                self.notes = body.count > 1200 ? String(body.prefix(1200)) + "…" : body
                done()
            }
        }.resume()
    }

    func offer() {
        guard case .available(let version) = state else { return }
        if #available(macOS 14, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
        let alert = NSAlert()
        alert.messageText = "ShotBar \(version) is available"
        var text = "You have version \(Self.current)."
        if !notes.isEmpty { text += "\n\n" + notes }
        let app = Bundle.main.bundleURL
        if app.pathExtension != "app" {
            // Built from source by the Homebrew formula: Homebrew does the update.
            alert.informativeText = text + "\n\nYou installed ShotBar with Homebrew. To update, run this in Terminal:\n\nbrew upgrade shotbar"
            alert.addButton(withTitle: "OK")
            alert.runModal()
            return
        }
        alert.informativeText = text
        alert.addButton(withTitle: "Install and Relaunch")
        alert.addButton(withTitle: "Later")
        alert.addButton(withTitle: "Skip This Version")
        switch alert.runModal() {
        case .alertFirstButtonReturn: install(version)
        case .alertThirdButtonReturn:
            defaults.set(version, forKey: "skippedVersion")
            state = .idle
        default: break
        }
    }

    // MARK: Installing

    private func install(_ version: String) {
        let dmg = URL(string: "\(Self.repo)/releases/download/v\(version)/ShotBar-\(version).dmg")!
        let app = Bundle.main.bundleURL
        // Can't replace an app run from the DMG or from a folder we can't write to: download it instead.
        guard !app.path.hasPrefix("/Volumes/"),
              FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path) else {
            NSWorkspace.shared.open(dmg)
            return
        }
        state = .downloading
        URLSession.shared.downloadTask(with: dmg) { file, resp, _ in
            var staged: URL?
            if let file, (resp as? HTTPURLResponse)?.statusCode == 200 {
                let kept = FileManager.default.temporaryDirectory.appendingPathComponent("ShotBar-update.dmg")
                try? FileManager.default.removeItem(at: kept)
                if (try? FileManager.default.moveItem(at: file, to: kept)) != nil {
                    DispatchQueue.main.async { self.state = .installing }
                    staged = Self.stage(dmg: kept, version: version)
                    try? FileManager.default.removeItem(at: kept)
                }
            }
            DispatchQueue.main.async {
                guard let staged else {
                    self.state = .available(version)
                    Self.say("The update couldn't be installed", "You can download ShotBar \(version) from GitHub instead.")
                    NSWorkspace.shared.open(URL(string: "\(Self.repo)/releases/latest")!)
                    return
                }
                self.relaunch(replacing: app, with: staged)
            }
        }.resume()
    }

    /// Mounts the DMG, checks the app inside is ShotBar at the expected version with a valid
    /// signature, and copies it out next to the temp folder.
    static func stage(dmg: URL, version: String) -> URL? {
        let fm = FileManager.default
        let mount = fm.temporaryDirectory.appendingPathComponent("shotbar-mount-\(UUID().uuidString)")
        guard (try? fm.createDirectory(at: mount, withIntermediateDirectories: true)) != nil,
              run("/usr/bin/hdiutil", ["attach", dmg.path, "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path])
        else { return nil }
        defer {
            run("/usr/bin/hdiutil", ["detach", mount.path, "-force"])
            try? fm.removeItem(at: mount)
        }
        let src = mount.appendingPathComponent("ShotBar.app")
        guard let info = Bundle(url: src)?.infoDictionary,
              info["CFBundleIdentifier"] as? String == bundleID,
              info["CFBundleShortVersionString"] as? String == version,
              sameSigner(src) else { return nil }
        let staged = fm.temporaryDirectory.appendingPathComponent("ShotBar-\(version).app")
        try? fm.removeItem(at: staged)
        return run("/usr/bin/ditto", [src.path, staged.path]) ? staged : nil
    }

    /// A small script waits for this app to quit, swaps in the new one and opens it.
    private func relaunch(replacing old: URL, with new: URL) {
        let script = """
        while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.2; done
        rm -rf "$1" && mv "$2" "$1" && xattr -dr com.apple.quarantine "$1" 2>/dev/null; open "$1"
        """
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", script, "sh", old.path, new.path]
        do { try p.run() } catch {
            state = .idle
            return
        }
        NSApp.terminate(nil)
    }

    // MARK: Helpers

    /// The new app must have a valid signature and, when this one is signed with a certificate (not ad-hoc),
    /// satisfy this app's own signing requirement: only builds signed with the same certificate are accepted,
    /// and macOS keeps the Screen Recording permission.
    static func sameSigner(_ app: URL) -> Bool {
        var newCode: SecStaticCode?, me: SecCode?, meStatic: SecStaticCode?, req: SecRequirement?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &newCode) == errSecSuccess, let newCode,
              SecCodeCopySelf([], &me) == errSecSuccess, let me,
              SecCodeCopyStaticCode(me, [], &meStatic) == errSecSuccess, let meStatic,
              SecCodeCopyDesignatedRequirement(meStatic, [], &req) == errSecSuccess, let req else { return false }
        var text: CFString?
        SecRequirementCopyString(req, [], &text)
        let adHoc = (text as String?)?.contains("cdhash") ?? true
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(newCode, flags, adHoc ? nil : req) == errSecSuccess
    }

    /// "…/releases/tag/v1.4.0" → "v1.4.0".
    static func tag(fromReleasePage url: URL) -> String? {
        let parts = url.pathComponents
        guard let i = parts.lastIndex(of: "tag"), i + 1 < parts.count else { return nil }
        return parts[i + 1]
    }

    /// "1.10.0" is newer than "1.9.2".
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }

    /// Release notes are Markdown; an alert shows plain text. Drops the install line (the button does that).
    static func plain(_ md: String) -> String {
        md.components(separatedBy: "\n")
            .filter { !$0.hasPrefix("**Install") }
            .joined(separator: "\n")
            .replacingOccurrences(of: #"\[([^\]]+)\]\([^)]+\)"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"(?m)^#+ +"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "\n- ", with: "\n• ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @discardableResult
    static func run(_ exe: String, _ args: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    static func say(_ title: String, _ text: String) {
        if #available(macOS 14, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()
    var capturing = false
    let isBundled = Bundle.main.bundleURL.pathExtension == "app"
    let updater = Updater()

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
        updater.start()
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
        switch updater.state {
        case .available(let v):
            let up = add(m, "Update Available: Version \(v)…", #selector(offerUpdate))
            up.attributedTitle = NSAttributedString(string: up.title,
                attributes: [.font: NSFontManager.shared.convert(NSFont.menuFont(ofSize: 0), toHaveTrait: .boldFontMask)])
            m.addItem(.separator())
        case .downloading: header(m, "Downloading Update…"); m.addItem(.separator())
        case .installing: header(m, "Installing Update…"); m.addItem(.separator())
        case .idle: break
        }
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
        add(m, "Check for Updates…", #selector(checkForUpdates))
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

    @objc func offerUpdate() { updater.offer() }
    @objc func checkForUpdates() { updater.check(userInitiated: true) }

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
