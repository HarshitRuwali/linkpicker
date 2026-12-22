import AppKit

// MARK: - Finding links

func isWeb(_ url: URL) -> Bool {
    ["http", "https"].contains(url.scheme?.lowercased()) && url.host?.isEmpty == false
}

/// Any web page can trigger `linkpicker:<url>`, so only http(s) is accepted inside it.
/// `file:` is only accepted directly, for .html files opened from Finder.
func openable(_ url: URL) -> URL? {
    if url.scheme?.lowercased() == "linkpicker" {
        let inner = URL(string: String(url.absoluteString.dropFirst("linkpicker:".count)))
        return inner.flatMap { isWeb($0) ? $0 : nil }
    }
    return isWeb(url) || url.isFileURL ? url : nil
}

/// A right-clicked link arrives as rich text (the URL is an attribute, not the visible text);
/// a plain selection arrives as a string.
func links(in pasteboard: NSPasteboard) -> [URL] {
    var found: [URL] = []
    if let url = NSURL(from: pasteboard) as URL? { found.append(url) }
    if let rtf = pasteboard.data(forType: .rtf), let text = NSAttributedString(rtf: rtf, documentAttributes: nil) {
        text.enumerateAttribute(.link, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            if let url = value as? URL ?? (value as? String).flatMap(URL.init(string:)) { found.append(url) }
        }
    }
    if !found.contains(where: isWeb), let text = pasteboard.string(forType: .string),
       let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
        found = detector.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap(\.url)
    }
    var seen = Set<URL>()
    return found.filter { isWeb($0) && seen.insert($0).inserted }
}

// MARK: - Finding browsers

/// Apps like iTerm also claim https; only real browsers declare the web-browsing activity.
func installedBrowsers() -> [URL] {
    NSWorkspace.shared.urlsForApplications(toOpen: URL(string: "https://example.com")!)
        .filter {
            let bundle = Bundle(url: $0)
            let activities = bundle?.object(forInfoDictionaryKey: "NSUserActivityTypes") as? [String] ?? []
            return activities.contains(NSUserActivityTypeBrowsingWeb)
                && bundle?.bundleIdentifier != Bundle.main.bundleIdentifier
        }
        .sorted { appName($0).localizedStandardCompare(appName($1)) == .orderedAscending }
}

func appName(_ app: URL) -> String {
    let name = FileManager.default.displayName(atPath: app.path)
    return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ note: Notification) {
        NSApp.servicesProvider = self
        // True only when opened by hand, not when launched to handle a link or a service.
        if note.userInfo?[NSApplication.launchIsDefaultUserInfoKey] as? Bool == true { showSetup() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSetup()
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        pick(urls.compactMap(openable))
    }

    /// Right-click > Services > Open Link With… (NSMessage in Info.plist)
    @objc func openLink(_ pasteboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        let urls = links(in: pasteboard)
        if urls.isEmpty { error.pointee = "No web link found in the selection." }
        pick(urls)
    }

    private func pick(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        // Default mode doesn't run while a menu is open, so links arriving meanwhile wait their turn.
        RunLoop.main.perform(inModes: [.default]) { self.showMenu(urls) }
    }

    private func showMenu(_ urls: [URL]) {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let first = urls[0]
        let title = urls.count > 1 ? "Open \(urls.count) links in" : "Open \(first.host ?? first.lastPathComponent) in"
        let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let full = first.absoluteString
        header.subtitle = full.count > 70 ? full.prefix(69) + "…" : full
        header.toolTip = urls.map(\.absoluteString).joined(separator: "\n")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        for (index, app) in installedBrowsers().enumerated() {
            let item = NSMenuItem(title: appName(app), action: #selector(open(_:)), keyEquivalent: index < 9 ? "\(index + 1)" : "")
            item.keyEquivalentModifierMask = []
            item.target = self
            item.representedObject = (app, urls)
            let icon = NSWorkspace.shared.icon(forFile: app.path)
            icon.size = NSSize(width: 20, height: 20)
            item.image = icon
            if #available(macOS 27, *) { item.preferredImageVisibility = .visible }  // hidden by default there
            menu.addItem(item)
        }

        NSApp.activate(ignoringOtherApps: true)
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    @objc private func open(_ item: NSMenuItem) {
        guard let (app, urls) = item.representedObject as? (URL, [URL]) else { return }
        NSWorkspace.shared.open(urls, withApplicationAt: app, configuration: .init()) { _, error in
            guard let error else { return }
            DispatchQueue.main.async { NSAlert(error: error).runModal() }
        }
    }

    private func showSetup() {
        let workspace = NSWorkspace.shared
        let isDefault = workspace.urlForApplication(toOpen: URL(string: "https://example.com")!)
            .flatMap { Bundle(url: $0)?.bundleIdentifier } == Bundle.main.bundleIdentifier

        let alert = NSAlert()
        alert.messageText = isDefault ? "LinkPicker is ready" : "Ask which browser to use for every link?"
        alert.informativeText = isDefault
            ? "Click a link in any app and choose a browser."
            : "Make LinkPicker your default browser, and links clicked in other apps will show a list of your browsers. Right-click > Services > Open Link With… works either way."
        if !isDefault { alert.addButton(withTitle: "Make Default…") }
        alert.addButton(withTitle: "Close")
        alert.addButton(withTitle: "Quit LinkPicker")

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == (isDefault ? .alertSecondButtonReturn : .alertThirdButtonReturn) {
            NSApp.terminate(nil)
        } else if !isDefault, response == .alertFirstButtonReturn {
            // macOS shows its own confirmation, and changes https along with http.
            workspace.setDefaultApplication(at: Bundle.main.bundleURL, toOpenURLsWithScheme: "http") { error in
                if let error { NSLog("Default browser not changed: \(error)") }
            }
        }
    }
}

// MARK: - Self-check (LinkPicker --self-check)

func selfCheck() {
    func open(_ s: String) -> String? { openable(URL(string: s)!)?.absoluteString }
    precondition(open("https://a.com/x?q=1#f") == "https://a.com/x?q=1#f")
    precondition(open("linkpicker:https://a.com/x?q=%20b&u=http://c.d#f") == "https://a.com/x?q=%20b&u=http://c.d#f")
    precondition(open("linkpicker:file:///etc/passwd") == nil)
    precondition(open("linkpicker:javascript:alert(1)") == nil)
    precondition(open("linkpicker:linkpicker:https://a.com") == nil)
    precondition(open("mailto:a@b.com") == nil)

    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    func paste(_ s: String) -> [String] {
        pasteboard.clearContents()
        pasteboard.setString(s, forType: .string)
        return links(in: pasteboard).map(\.absoluteString)
    }
    precondition(paste("see https://a.com/x, and https://a.com/x or https://b.com") == ["https://a.com/x", "https://b.com"])
    precondition(paste("mail me@b.com") == [])
    precondition(paste("nothing here") == [])

    let rich = NSAttributedString(string: "click here", attributes: [.link: URL(string: "https://hidden.com/y")!])
    pasteboard.clearContents()
    pasteboard.setData(rich.rtf(from: NSRange(location: 0, length: rich.length), documentAttributes: [:]), forType: .rtf)
    pasteboard.setString("click here", forType: .string)
    precondition(links(in: pasteboard).map(\.absoluteString) == ["https://hidden.com/y"])

    precondition(!installedBrowsers().isEmpty)
    print("ok; browsers:", installedBrowsers().map(appName).joined(separator: ", "))
}

if CommandLine.arguments.contains("--self-check") {
    selfCheck()
} else {
    let delegate = AppDelegate()
    NSApplication.shared.delegate = delegate
    NSApplication.shared.run()
}
