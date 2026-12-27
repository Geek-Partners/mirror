// Mirror: a menu bar button that shows the camera, like a hand mirror.
// The camera part runs as a second, short-lived process of this same app. When the picture closes, that
// process ends, so the camera is off and all its memory is given back. Nothing is recorded, saved or sent.
import AppKit
import AVFoundation
import ServiceManagement

let args = CommandLine.arguments
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

if let at = args.firstIndex(of: "--self-test"), args.count > at + 1 {
    exit(selfTest(pictures: URL(fileURLWithPath: args[at + 1])))
} else if let at = args.firstIndex(of: "--view"), args.count > at + 1, let icon = Place.read(args[at + 1]) {
    let viewer = Viewer(icon: icon, useCamera: !args.contains("--no-camera"))
    app.delegate = viewer
    app.run()
} else {
    let button = MenuButton()
    app.delegate = button
    app.run()
}
