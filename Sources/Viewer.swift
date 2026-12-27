import AppKit
import AVFoundation

enum Shape: String, CaseIterable {
    case standard = "4:3", wide = "16:9", tall = "3:4"
    static var chosen: Shape {
        get { UserDefaults.standard.string(forKey: "shape").flatMap(Shape.init) ?? .standard }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "shape") }
    }
    var small: NSSize {
        switch self {
        case .standard: NSSize(width: 400, height: 300)
        case .wide: NSSize(width: 464, height: 261)
        case .tall: NSSize(width: 300, height: 400)
        }
    }
}

enum Scale: String, CaseIterable {
    case small = "Small", medium = "Medium", big = "Big"
    static var chosen: Scale {
        get { UserDefaults.standard.string(forKey: "size").flatMap(Scale.init) ?? .small }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "size") }
    }
    var factor: CGFloat { self == .small ? 1 : self == .medium ? 1.6 : 2.4 }
}

extension CaseIterable where Self: Equatable {
    var next: Self { let all = Array(Self.allCases); return all[(all.firstIndex(of: self)! + 1) % all.count] }
}

enum Place {
    // The big sizes shrink, in the same shape, when the screen is too small for them.
    static func size(_ shape: Shape, _ scale: Scale, in screen: NSRect) -> NSSize {
        let full = NSSize(width: shape.small.width * scale.factor, height: shape.small.height * scale.factor)
        let fit = min(1, (screen.width - 16) / full.width, (screen.height - 16) / full.height)
        return NSSize(width: (full.width * fit).rounded(.down), height: (full.height * fit).rounded(.down))
    }

    static func write(_ rect: NSRect) -> String { [rect.minX, rect.minY, rect.width, rect.height].map { "\(Double($0))" }.joined(separator: ",") }
    static func read(_ text: String) -> NSRect? {
        let n = text.split(separator: ",").compactMap { Double($0) }
        return n.count == 4 && n.allSatisfy(\.isFinite) ? NSRect(x: n[0], y: n[1], width: n[2], height: n[3]) : nil
    }
    // Centered under the icon, and always whole on the screen.
    static func frame(under icon: NSRect, in screen: NSRect, size: NSSize) -> NSRect {
        let x = min(max(icon.midX - size.width / 2, screen.minX + 8), screen.maxX - size.width - 8)
        let y = max(min(icon.minY - 6, screen.maxY - 6) - size.height, screen.minY + 8)
        return NSRect(origin: NSPoint(x: x, y: y), size: size)
    }
}

enum Camera {
    static func all() -> [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera], mediaType: .video, position: .unspecified).devices
    }
    // The chosen camera if it is connected, else the one macOS would pick.
    static func current() -> AVCaptureDevice? {
        if let id = UserDefaults.standard.string(forKey: "camera"), let chosen = AVCaptureDevice(uniqueID: id) { return chosen }
        return AVCaptureDevice.default(for: .video) ?? all().first
    }
}

final class MirrorPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { NSApp.terminate(nil) }
}

// The dark strip at the bottom: the camera in use (click to change it) and the microphone's name.
final class InfoBar: NSView {
    let camera = NSButton(title: "", target: nil, action: nil)
    private let microphone = NSTextField(labelWithString: "")
    private let microphoneIcon = NSImageView()
    private lazy var microphoneWidth = microphone.widthAnchor.constraint(equalToConstant: 0)

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor(white: 0, alpha: 0.55).cgColor
        camera.isBordered = false
        camera.imagePosition = .imageLeading
        camera.imageHugsTitle = true
        camera.lineBreakMode = .byTruncatingTail
        camera.contentTintColor = .white
        microphone.font = .systemFont(ofSize: 12)
        microphone.textColor = .white
        microphone.lineBreakMode = .byTruncatingTail
        microphoneIcon.contentTintColor = .white
        for view in [camera, microphone, microphoneIcon] as [NSView] { view.translatesAutoresizingMaskIntoConstraints = false; addSubview(view) }
        camera.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        microphone.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        NSLayoutConstraint.activate([
            camera.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14), camera.centerYAnchor.constraint(equalTo: centerYAnchor),
            camera.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.45),
            microphone.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14), microphone.centerYAnchor.constraint(equalTo: centerYAnchor),
            microphoneWidth,
            microphoneIcon.trailingAnchor.constraint(equalTo: microphone.leadingAnchor, constant: -5), microphoneIcon.centerYAnchor.constraint(equalTo: centerYAnchor)])
    }
    required init?(coder: NSCoder) { nil }

    func setCamera(_ name: String?, canSwitch: Bool) {
        let small = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        camera.image = NSImage(systemSymbolName: canSwitch ? "arrow.triangle.2.circlepath.camera" : "web.camera", accessibilityDescription: "Camera")?.withSymbolConfiguration(small)
        camera.attributedTitle = NSAttributedString(string: " " + (name ?? "No camera"), attributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12)])
        camera.toolTip = canSwitch ? "Switch camera" : name
        camera.isEnabled = canSwitch
    }
    override func setFrameSize(_ size: NSSize) { super.setFrameSize(size); fitMicrophone() }

    // The label asks for a little less than its text needs, so the width is set by hand.
    private func fitMicrophone() {
        microphoneWidth.constant = min(ceil(microphone.attributedStringValue.size().width) + 6, max(bounds.width * 0.42 - 22, 60))
    }
    func setMicrophone(_ name: String?) {
        microphoneIcon.image = NSImage(systemSymbolName: name == nil ? "mic.slash.fill" : "mic.fill", accessibilityDescription: "Microphone")?.withSymbolConfiguration(.init(pointSize: 11, weight: .medium))
        microphone.stringValue = name ?? "No microphone"
        fitMicrophone()
        microphone.toolTip = name.map { "Microphone in use: \($0)" } ?? "No microphone"
    }
}

// The picture, or one line of text when there is no picture.
final class MirrorView: NSView {
    private let label = NSTextField(wrappingLabelWithString: "")
    private let button = NSButton(title: "Open Settings", target: nil, action: nil)
    let bar = InfoBar()
    let shape = MirrorView.pill("Change the shape"), scale = MirrorView.pill("Change the size")

    // A small dark button that says what is chosen now. A click moves to the next choice.
    private static func pill(_ tip: String) -> NSButton {
        let button = NSButton(title: "", target: nil, action: nil)
        button.isBordered = false
        button.wantsLayer = true
        button.layer?.backgroundColor = NSColor(white: 0, alpha: 0.55).cgColor
        button.layer?.cornerRadius = 11
        button.toolTip = tip
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }
    func setChoices(_ shape: Shape, _ scale: Scale) {
        for (button, text) in [(self.shape, shape.rawValue), (self.scale, scale.rawValue)] {
            button.attributedTitle = NSAttributedString(string: text, attributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 11, weight: .medium)])
        }
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        preview?.frame = bounds
        CATransaction.commit()
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor(white: 0.11, alpha: 1).cgColor
        layer?.cornerRadius = 16
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = NSColor(white: 1, alpha: 0.18).cgColor
        label.alignment = .center
        label.textColor = NSColor(white: 1, alpha: 0.85)
        label.font = .systemFont(ofSize: 14)
        button.bezelStyle = .rounded
        button.target = self
        button.action = #selector(openSettings)
        button.appearance = NSAppearance(named: .darkAqua)
        let stack = NSStackView(views: [label, button])
        stack.orientation = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo: centerXAnchor), stack.centerYAnchor.constraint(equalTo: centerYAnchor), label.widthAnchor.constraint(equalToConstant: 260)])
        bar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bar)
        NSLayoutConstraint.activate([bar.leadingAnchor.constraint(equalTo: leadingAnchor), bar.trailingAnchor.constraint(equalTo: trailingAnchor), bar.bottomAnchor.constraint(equalTo: bottomAnchor), bar.heightAnchor.constraint(equalToConstant: 34)])
        addSubview(shape)
        addSubview(scale)
        NSLayoutConstraint.activate([
            scale.topAnchor.constraint(equalTo: topAnchor, constant: 10), scale.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            scale.widthAnchor.constraint(equalToConstant: 60), scale.heightAnchor.constraint(equalToConstant: 22),
            shape.topAnchor.constraint(equalTo: scale.topAnchor), shape.trailingAnchor.constraint(equalTo: scale.leadingAnchor, constant: -6),
            shape.widthAnchor.constraint(equalToConstant: 46), shape.heightAnchor.constraint(equalToConstant: 22)])
        setChoices(.standard, .small)
        say("")
    }
    required init?(coder: NSCoder) { nil }

    func say(_ text: String, settings: Bool = false) {
        label.stringValue = text
        label.isHidden = text.isEmpty
        button.isHidden = !settings
    }

    func show(_ session: AVCaptureSession) {
        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = bounds
        layer?.insertSublayer(preview, at: 0)
        self.preview = preview
        mirror()
    }
    private var preview: AVCaptureVideoPreviewLayer?

    // Every camera gets a new connection, so this is set again after a switch.
    func mirror() {
        guard let connection = preview?.connection, connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = true
    }

    @objc private func openSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
        NSApp.terminate(nil)
    }
}

// The short-lived process: shows the camera under the icon, and ends when it is closed.
final class Viewer: NSObject, NSApplicationDelegate {
    private let icon: NSRect, useCamera: Bool
    private var panel: MirrorPanel?
    private var session: AVCaptureSession?
    private var view: MirrorView?
    private let microphone = Microphone()
    private let work = DispatchQueue(label: "camera")
    private var visible = NSRect.zero
    private var monitors: [Any] = []
    private var parent: DispatchSourceProcess?
    private var signalSource: DispatchSourceSignal?

    init(icon: NSRect, useCamera: Bool) { self.icon = icon; self.useCamera = useCamera }

    func applicationDidFinishLaunching(_ note: Notification) {
        // End together with the menu bar button, however it ended, so the camera is never left on.
        let owner = getppid()
        guard owner > 1 else { exit(0) }
        let parent = DispatchSource.makeProcessSource(identifier: owner, eventMask: .exit, queue: .main)
        parent.setEventHandler { NSApp.terminate(nil) }
        parent.resume()
        self.parent = parent
        signal(SIGTERM, SIG_IGN)
        let stop = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        stop.setEventHandler { NSApp.terminate(nil) }
        stop.resume()
        signalSource = stop

        let screen = NSScreen.screens.first { $0.frame.contains(NSPoint(x: icon.midX, y: icon.midY)) } ?? NSScreen.main
        visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let place = Place.frame(under: icon, in: visible, size: Place.size(.chosen, .chosen, in: visible))
        let view = MirrorView(frame: NSRect(origin: .zero, size: place.size))
        let panel = MirrorPanel(contentRect: place, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = view
        panel.makeKeyAndOrderFront(nil)
        self.panel = panel
        self.view = view
        view.bar.camera.target = self
        view.bar.camera.action = #selector(pickCamera)
        for button in [view.shape, view.scale] { button.target = self }
        view.shape.action = #selector(nextShape)
        view.scale.action = #selector(nextScale)
        view.setChoices(.chosen, .chosen)
        showNames()
        microphone.watch { [weak self] in self?.showNames() }
        for name in [AVCaptureDevice.wasConnectedNotification, AVCaptureDevice.wasDisconnectedNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.camerasChanged() }
        }

        // A click anywhere else closes it. A click on the icon is left to the button, which closes it too.
        if let clicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [icon, useCamera] _ in
            // While macOS asks about the camera, a click is the answer to that question.
            if useCamera, AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined { return }
            if !icon.insetBy(dx: -2, dy: -4).contains(NSEvent.mouseLocation) { NSApp.terminate(nil) }
        }) { monitors.append(clicks) }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.willSleepNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in NSApp.terminate(nil) }
        }

        guard useCamera else { return view.say("Camera is off for this test.") }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: start(view)
        case .notDetermined:
            view.say("Allow the camera to see yourself here.")
            AVCaptureDevice.requestAccess(for: .video) { allowed in
                DispatchQueue.main.async { if allowed { view.say(""); self.start(view) } else { self.denied(view) } }
            }
        default: denied(view)
        }
    }

    private func denied(_ view: MirrorView) { view.say("Mirror may not use the camera. Switch it on in Settings.", settings: true) }

    private func start(_ view: MirrorView) {
        let session = AVCaptureSession()
        self.session = session
        view.show(session)
        use(Camera.current())
        work.async { session.startRunning() }
    }

    // Puts one camera in the session in place of the one before. The picture stays open.
    @discardableResult private func use(_ camera: AVCaptureDevice?) -> Bool {
        guard let session, let view else { return false }
        guard let camera else { view.say("No camera found."); return false }
        guard let input = try? AVCaptureDeviceInput(device: camera) else { view.say("This camera could not be opened."); return false }
        session.beginConfiguration()
        let before = session.inputs
        before.forEach(session.removeInput)
        session.sessionPreset = .high
        let fits = session.canAddInput(input)
        if fits { session.addInput(input) } else { before.forEach { if session.canAddInput($0) { session.addInput($0) } } }
        sharpness(session)
        session.commitConfiguration()
        view.mirror()
        view.say(fits ? "" : "This camera could not be opened.")
        showNames()
        return fits
    }

    @objc private func nextShape() { Shape.chosen = Shape.chosen.next; resize() }
    @objc private func nextScale() { Scale.chosen = Scale.chosen.next; resize() }

    private func resize() {
        view?.setChoices(.chosen, .chosen)
        panel?.setFrame(Place.frame(under: icon, in: visible, size: Place.size(.chosen, .chosen, in: visible)), display: true, animate: true)
        panel?.invalidateShadow()
        if let session { session.beginConfiguration(); sharpness(session); session.commitConfiguration() }
    }

    // A small window does not need every pixel of the camera. A big one gets full HD when the camera has it.
    private func sharpness(_ session: AVCaptureSession) {
        let wanted: [AVCaptureSession.Preset] = Scale.chosen == .small ? [.hd1280x720, .high] : [.hd1920x1080, .hd1280x720, .high]
        if let preset = wanted.first(where: session.canSetSessionPreset), session.sessionPreset != preset { session.sessionPreset = preset }
    }

    private var inUse: AVCaptureDevice? { (session?.inputs.first as? AVCaptureDeviceInput)?.device }

    private func showNames() {
        view?.bar.setCamera((inUse ?? Camera.current())?.localizedName, canSwitch: Camera.all().count > 1)
        view?.bar.setMicrophone(Microphone.name())
    }

    // A camera was plugged in or pulled out: move to another one when the one in use is gone.
    private func camerasChanged() {
        if session != nil, inUse?.isConnected != true { use(Camera.current()) }
        showNames()
    }

    // With two cameras a click goes straight to the other one. With more, it opens a list.
    @objc private func pickCamera(_ button: NSButton) {
        let cameras = Camera.all(), now = (inUse ?? Camera.current())?.uniqueID
        if cameras.count == 2, let other = cameras.first(where: { $0.uniqueID != now }) { return choose(other) }
        let menu = NSMenu()
        for camera in cameras {
            let line = menu.addItem(withTitle: camera.localizedName, action: #selector(chosen), keyEquivalent: "")
            line.target = self
            line.representedObject = camera
            line.state = camera.uniqueID == now ? .on : .off
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: button)
    }
    @objc private func chosen(_ line: NSMenuItem) { if let camera = line.representedObject as? AVCaptureDevice { choose(camera) } }

    private func choose(_ camera: AVCaptureDevice) {
        if use(camera) || !useCamera { UserDefaults.standard.set(camera.uniqueID, forKey: "camera"); showNames() }
    }
}
