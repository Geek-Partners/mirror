<p align="center"><img src="docs/icon.png" alt="The Mirror icon" width="128"></p>

<h1 align="center">Mirror</h1>

**One click in the Mac's menu bar, and you see yourself.** A quick look before a video call.

<p align="center"><img src="docs/mirror.png" alt="The Mirror window, with a drawn person who fixes their hair in front of the camera" width="480"></p>

- **Click the icon** to open the camera, mirrored. Click again, click elsewhere or press Esc to close it.
- **Shape and size:** 4:3, 16:9 or 3:4, in Small, Medium or Big.
- **Switch cameras** with a click on the camera's name.
- **See which microphone** your Mac uses now, before the call and not during it.

## Private and light

Nothing is recorded, saved or sent, and there is no network code. The microphone is never opened; Mirror only reads its name.

The camera runs in a second process that ends when the window closes. So the camera is really off, its memory is given back, and only a small icon of about 15 MB stays. It also closes when the screen sleeps.

## Install

You need macOS 14 or newer and Apple's Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Geek-Partners/mirror.git
cd mirror
./build.sh
cp -R build/Mirror.app /Applications/
open /Applications/Mirror.app
```

macOS asks to allow the camera the first time. It asks again after you build a new version, unless you sign it with a certificate of your own (see `build.sh`).

## Tests

```bash
build/Mirror.app/Contents/MacOS/Mirror --self-test /tmp/mirror-pictures
```

It checks the window's shapes, sizes and places without opening the camera.

## License

[MIT](LICENSE). Made with care by [Geek Partners](https://geek.partners) 🐙
