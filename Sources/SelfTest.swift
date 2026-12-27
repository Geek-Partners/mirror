import AppKit

// Checks everything that does not need the camera, and saves pictures of the text states.
func selfTest(pictures: URL) -> Int32 {
    var failed = 0
    func check(_ name: String, _ ok: Bool) { print(ok ? "ok  " : "FAIL", name); if !ok { failed += 1 } }
    let screen = NSRect(x: 0, y: 0, width: 1512, height: 944), icon = NSRect(x: 1000, y: 950, width: 30, height: 30)
    let small = Place.size(.standard, .small, in: screen)
    let middle = Place.frame(under: icon, in: screen, size: small)
    check("centered under the icon", middle.midX == icon.midX && middle.maxY <= screen.maxY)
    check("whole on the screen at the right edge", screen.contains(Place.frame(under: icon.offsetBy(dx: 500, dy: 0), in: screen, size: small)))
    check("whole on the screen at the left edge", screen.contains(Place.frame(under: icon.offsetBy(dx: -1000, dy: 0), in: screen, size: small)))
    let second = NSRect(x: -1920, y: 200, width: 1920, height: 1050)
    check("whole on a second screen", second.contains(Place.frame(under: NSRect(x: -400, y: 1255, width: 30, height: 30), in: second, size: small)))
    check("the place survives the trip to the second process", Place.read(Place.write(NSRect(x: -400.5, y: 12, width: 30, height: 24))) == NSRect(x: -400.5, y: 12, width: 30, height: 24))
    let tiny = NSRect(x: 0, y: 0, width: 1280, height: 700)
    var fits = true, ratios = true
    for shape in Shape.allCases { for scale in Scale.allCases { for area in [screen, tiny, second] {
        let size = Place.size(shape, scale, in: area)
        fits = fits && area.contains(Place.frame(under: NSRect(x: area.maxX - 40, y: area.maxY + 4, width: 30, height: 30), in: area, size: size))
        ratios = ratios && abs(size.width / size.height - shape.small.width / shape.small.height) < 0.02
    } } }
    check("all nine windows are whole on every screen", fits)
    check("and keep their shape", ratios)
    check("bigger is bigger", Shape.allCases.allSatisfy { shape in let w = Scale.allCases.map { Place.size(shape, $0, in: screen).width }; return w[0] < w[1] && w[1] < w[2] })
    check("a click goes round the choices", Shape.standard.next == .wide && Shape.tall.next == .standard && Scale.big.next == .small)
    check("a broken place is refused", Place.read("1,2,x") == nil && Place.read("nan,1,2,3") == nil)
    try? FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
    for (name, text, settings) in [("ask", "Allow the camera to see yourself here.", false), ("denied", "Mirror may not use the camera. Switch it on in Settings.", true), ("none", "No camera found.", false)] {
        let view = MirrorView(frame: NSRect(origin: .zero, size: small))
        view.say(text, settings: settings)
        view.bar.setCamera(name == "none" ? nil : name == "denied" ? "A camera with a very long name that cannot fit" : "FaceTime HD Camera", canSwitch: name != "none")
        view.bar.setMicrophone(name == "none" ? nil : name == "denied" ? "A microphone with a very long name that cannot fit" : "MacBook Pro Microphone")
        view.layoutSubtreeIfNeeded()
        guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { check("picture \(name)", false); continue }
        view.cacheDisplay(in: view.bounds, to: image)
        check("picture \(name)", (try? image.representation(using: .png, properties: [:])?.write(to: pictures.appendingPathComponent("mirror-\(name).png"))) != nil)
    }
    for shape in Shape.allCases { for scale in Scale.allCases {
        let view = MirrorView(frame: NSRect(origin: .zero, size: Place.size(shape, scale, in: screen)))
        view.setChoices(shape, scale)
        view.bar.setCamera("MacBook Air Camera", canSwitch: true)
        view.bar.setMicrophone("MacBook Air Microphone")
        view.layoutSubtreeIfNeeded()
        guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
        view.cacheDisplay(in: view.bounds, to: image)
        try? image.representation(using: .png, properties: [:])?.write(to: pictures.appendingPathComponent("size-\(shape.rawValue.replacingOccurrences(of: ":", with: "x"))-\(scale.rawValue).png"))
    } }
    print("     microphone now:", Microphone.name() ?? "none", "| cameras:", Camera.all().map(\.localizedName).joined(separator: ", "))
    print(failed == 0 ? "ALL PASSED" : "\(failed) FAILED")
    return failed == 0 ? 0 : 1
}
