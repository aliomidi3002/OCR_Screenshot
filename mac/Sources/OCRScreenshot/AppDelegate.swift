import AppKit
import ScreenText
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var watcher: ClipboardWatcher!
    private let message = MessagePanel()
    private let settings = UserDefaults.standard
    /// Newest first. Only in memory: screenshots can contain private things.
    private var recent: [String] = []
    private var lastPicture: Data?

    private var paused: Bool {
        get { settings.bool(forKey: "paused") }
        set { settings.set(newValue, forKey: "paused"); showState() }
    }
    private var joinLines: Bool {
        get { settings.bool(forKey: "joinLines") }
        set { settings.set(newValue, forKey: "joinLines") }
    }

    func applicationDidFinishLaunching(_: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        showState()
        watcher = ClipboardWatcher { [weak self] picture, count in self?.read(picture, count) }
        if !settings.bool(forKey: "welcomed") {
            settings.set(true, forKey: "welcomed")
            message.show("Ready", "Press ⌃⇧⌘4 and select some text. Click Use Text to get the text.", seconds: 8)
        }
    }

    /// Opened again from Finder or Launchpad: there is no window, so say where the app is.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        message.show("Already running", "Press ⌃⇧⌘4 and select some text. The menu is at the top right of the screen.", seconds: 5)
        return false
    }

    private func read(_ picture: Data, _ count: Int) {
        guard !paused else { return }
        let join = joinLines
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { () throws -> String in
                guard let image = NSBitmapImageRep(data: picture)?.cgImage else { throw CocoaError(.fileReadCorruptFile) }
                let text = try TextReader.read(image)
                return join ? TextReader.joinLines(text) : text
            }
            DispatchQueue.main.async { self.finish(result, picture, count) }
        }
    }

    private func finish(_ result: Result<String, Error>, _ picture: Data, _ count: Int) {
        switch result {
        case .failure(let error):
            message.show("Couldn’t read the screenshot", error.localizedDescription)
        case .success(""):
            break // an ordinary picture; it is on the clipboard as usual
        case .success(let text):
            lastPicture = picture
            remember(text)
            if watcher.isStill(count) { offerText(text, picture) }
        }
    }

    /// The picture is on the clipboard; one click swaps it for its text, and back.
    private func offerText(_ text: String, _ picture: Data) {
        message.show("Picture copied", text, seconds: 5, button: "Use Text") { [weak self] in self?.useText(text, picture) }
    }

    private func useText(_ text: String, _ picture: Data) {
        watcher.put { $0.setString(text, forType: .string) }
        message.show("Text copied", text, seconds: 4, button: "Use Picture") { [weak self] in
            self?.watcher.putPicture(picture)
            self?.offerText(text, picture)
        }
    }

    private func remember(_ text: String) {
        recent.removeAll { $0 == text }
        recent.insert(text, at: 0)
        recent = Array(recent.prefix(10))
    }

    private func showState() {
        let image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: "OCR Screenshot")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.appearsDisabled = paused
    }

    // MARK: menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        note(menu, paused ? "Paused" : "Press ⌃⇧⌘4 and select text")
        menu.addItem(.separator())
        if !recent.isEmpty {
            note(menu, "Copy again")
            for text in recent {
                let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
                add(menu, line.count > 48 ? line.prefix(48) + "…" : line) { [weak self] in self?.copy(text) }.toolTip = String(text.prefix(1000))
            }
            menu.addItem(.separator())
            if let picture = lastPicture { add(menu, "Copy Last Picture") { [weak self] in self?.watcher.putPicture(picture) } }
            add(menu, "Translate Last Text in Google") { [weak self] in self?.translate() }
            add(menu, "Clear List") { [weak self] in self?.recent = []; self?.lastPicture = nil }
            menu.addItem(.separator())
        }
        add(menu, "Join Lines into Paragraphs", on: joinLines) { [weak self] in self?.joinLines.toggle() }
        add(menu, "Open at Login", on: SMAppService.mainApp.status == .enabled) { [weak self] in self?.toggleLogin() }
        add(menu, "Pause", on: paused) { [weak self] in self?.paused.toggle() }
        menu.addItem(.separator())
        add(menu, "Quit") { NSApp.terminate(nil) }
    }

    private func note(_ menu: NSMenu, _ text: String) {
        let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        item.isEnabled = false
        menu.addItem(item)
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, on: Bool = false, _ run: @escaping () -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(choose(_:)), keyEquivalent: "")
        item.target = self
        item.state = on ? .on : .off
        item.representedObject = run
        menu.addItem(item)
        return item
    }

    @objc private func choose(_ item: NSMenuItem) { (item.representedObject as? () -> Void)?() }

    private func copy(_ text: String) {
        watcher.put { $0.setString(text, forType: .string) }
        message.show("Text copied", text)
    }

    private func translate() {
        guard let text = recent.first else { return }
        var link = URLComponents(string: "https://translate.google.com/")!
        link.queryItems = [URLQueryItem(name: "sl", value: "en"), URLQueryItem(name: "op", value: "translate"), URLQueryItem(name: "text", value: String(text.prefix(4000)))]
        // URLComponents leaves "+" alone, but a website reads it as a space
        link.percentEncodedQuery = link.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        if let url = link.url { NSWorkspace.shared.open(url) }
    }

    private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            message.show("Couldn’t change this", error.localizedDescription, seconds: 6)
        }
    }
}
