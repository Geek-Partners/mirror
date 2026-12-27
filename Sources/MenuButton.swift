import AppKit
import AVFoundation
import ServiceManagement

// The part that is always there: one icon. It never touches the camera itself.
final class MenuButton: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var viewer: Process?
    private var opensAgain = false
    private let started = Date()

    func applicationDidFinishLaunching(_ note: Notification) {
        let icon = NSImage(systemSymbolName: "web.camera", accessibilityDescription: "Mirror")
        icon?.isTemplate = true
        item.button?.image = icon
        item.button?.toolTip = "Mirror. Right-click for more."
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
    }

    func applicationWillTerminate(_ note: Notification) { viewer?.terminate() }

    // Opening the app again (Spotlight, Finder) shows the mirror too.
    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        // macOS can send this right after a start too, and the camera must never open by itself.
        if viewer == nil, Date().timeIntervalSince(started) > 5 { show() }
        return false
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true { return showMenu() }
        if let viewer { viewer.terminate() } else { show() }
    }

    private func show() {
        guard let button = item.button, let window = button.window, let program = Bundle.main.executableURL else { return }
        let process = Process()
        process.executableURL = program
        process.arguments = ["--view", Place.write(window.convertToScreen(button.convert(button.bounds, to: nil)))]
        process.terminationHandler = { [weak self] ended in
            DispatchQueue.main.async {
                guard let self, self.viewer === ended else { return }
                self.viewer = nil
                self.item.button?.highlight(false)
                if self.opensAgain { self.opensAgain = false; self.show() }
            }
        }
        do { try process.run() } catch { NSSound.beep(); return }
        viewer = process
        // After the click itself is over, because the button clears its own highlight then.
        DispatchQueue.main.async { [weak self] in if self?.viewer != nil { self?.item.button?.highlight(true) } }
    }

    private func showMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: viewer == nil ? "Show Mirror" : "Hide Mirror", action: #selector(toggle), keyEquivalent: "").target = self
        let cameras = NSMenuItem(title: "Camera", action: nil, keyEquivalent: "")
        cameras.submenu = NSMenu()
        cameras.submenu?.delegate = self
        menu.addItem(cameras)
        menu.addItem(choices("Shape", Shape.allCases.map(\.rawValue), now: Shape.chosen.rawValue, #selector(chooseShape)))
        menu.addItem(choices("Size", Scale.allCases.map(\.rawValue), now: Scale.chosen.rawValue, #selector(chooseScale)))
        menu.addItem(.separator())
        let login = menu.addItem(withTitle: "Open at Login", action: #selector(login), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(withTitle: "Quit Mirror", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    private func choices(_ title: String, _ names: [String], now: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: ""), menu = NSMenu()
        for name in names {
            let line = menu.addItem(withTitle: name, action: action, keyEquivalent: "")
            line.target = self
            line.state = name == now ? .on : .off
        }
        item.submenu = menu
        return item
    }
    @objc private func chooseShape(_ line: NSMenuItem) { if let shape = Shape(rawValue: line.title) { Shape.chosen = shape; reopen() } }
    @objc private func chooseScale(_ line: NSMenuItem) { if let scale = Scale(rawValue: line.title) { Scale.chosen = scale; reopen() } }

    // A choice in this menu shows at once: an open mirror closes and opens again with it.
    private func reopen() {
        guard let viewer else { return }
        opensAgain = true
        viewer.terminate()
    }

    // The cameras are looked up only when this submenu opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let chosen = UserDefaults.standard.string(forKey: "camera")
        let automatic = menu.addItem(withTitle: "Automatic", action: #selector(choose), keyEquivalent: "")
        automatic.target = self
        automatic.state = chosen == nil ? .on : .off
        for camera in Camera.all() {
            let line = menu.addItem(withTitle: camera.localizedName, action: #selector(choose), keyEquivalent: "")
            line.target = self
            line.representedObject = camera.uniqueID
            line.state = chosen == camera.uniqueID ? .on : .off
        }
    }

    @objc private func toggle() { if let viewer { viewer.terminate() } else { show() } }

    @objc private func choose(_ line: NSMenuItem) {
        UserDefaults.standard.set(line.representedObject as? String, forKey: "camera")
        reopen()
    }

    @objc private func login() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch { NSSound.beep() }
    }
}
