# pebble-swift

Write Pebble watchapps and watchfaces in Swift. Your app is compiled with
Embedded Swift and packaged by the ordinary Pebble SDK. Neither the SDK nor
PebbleOS is modified.

```swift
import Pebble

@main struct MyFace: PebbleApp {
  func launch() {
    let window = Window()
    let time = TextLayer(frame: window.bounds, font: .bitham42Bold)
    window.add(time)
    Clock.everyMinute { time.setText($0, format: "%H:%M") }
    window.push()
  }
}
```

That is a complete watchface. It takes about 4 KB of the watch's memory.

**Status:** early. Tested in the emulators, not yet on a watch. Developed on
Linux; macOS is untested.

## Start

1. Install Swift 6.4 or newer from [swift.org](https://swift.org/install). The
   Swift inside Xcode cannot build for the watch.
2. Install [uv](https://docs.astral.sh/uv/), and with it the Pebble SDK:

       uv tool install pebble-tool
       pebble sdk install latest

3. Copy the starter project, and give it its own name and `uuid` (from
   `uuidgen`) in `package.json`:

       git clone https://github.com/sGerli/pebble-swift
       cp -r pebble-swift/Template my-face
       cd my-face

4. Build and run it:

       pebble build
       pebble install --emulator emery

The first build downloads the version of this package that `Package.swift` asks
for. To use a copy you are working on instead, set `PEBBLE_SWIFT_PATH` to its
folder. `SWIFTC` picks a compiler that is not first on `PATH`.

Resources, message keys and phone JavaScript work as in any Pebble project.

## What there is

| | |
| --- | --- |
| Screens | `Window`, `Layer`, `TextLayer`, `BitmapLayer`, `Canvas` |
| Drawing | `Graphics`, `Bitmap`, `Font`, `GColor8.red` and the other 64 |
| Input | `window.onClick(.select) { }`, `window.onLongClick(.up) { }` |
| Time | `Clock.everyMinute`, `Clock.everySecond`, `Clock.now` |
| Storage | `Storage.set(1, 42)`, `Storage.int(1)` |
| Other | `Platform.isRound`, `log("message")` |

What these create is freed when nothing uses it any more. A window stays while
it is pushed.

For everything else, the SDK's C functions are there too:

```swift
vibes_short_pulse()
window_set_background_color(window.raw, .blue)
```

C macros that build a struct, and functions with `...`, do not come over: write
`GRect(x: 0, y: 0, width: 10, height: 10)`, `GColor8.red` and `log(...)`.

`#if PBL_ROUND`, `#if PBL_COLOR` and the SDK's other defines without a value
work in Swift.

## Good to know

**`String` is expensive.** Setting the time with `setText(string:)` makes the
app above 19 KB instead of 4. These do not use `String`:

```swift
label.setText("Hello")
label.setText {
  $0.append("Steps: ")
  $0.append(steps)
}
```

**Text has a fixed capacity,** 64 bytes unless you give another:
`TextLayer(frame: frame, capacity: 200)`. Longer text is cut after a whole
character.

**Strings compare by code point.** Swift's Unicode tables do not fit on the
watch. "é" as one character does not equal "e" with a combining accent, and an
emoji joined from several counts as several characters.

**There is no `weak` or `unowned`** in Embedded Swift. A window drops its
handlers when it closes, so using the window in them is fine. Do not use a
layer or window inside its own `Canvas` drawing closure: they would keep each
other forever.

## Watches

| Platform | Watch | |
| --- | --- | --- |
| emery | Pebble Time 2 | tested in the emulator |
| flint | Pebble 2 Duo | tested in the emulator |
| gabbro | Pebble Round 2 | tested in the emulator |
| aplite, basalt, chalk, diorite | older watches | builds |

Tested with Swift 6.4.4, pebble-tool 5.5.1 and SDK 4.44.

## Editors

After the first `pebble build`, editors that use SourceKit-LSP, such as VS Code
with the Swift extension, complete and check your code. Build again after
adding files or resources.

## Working on this package

    pip install pytest pytest-xdist
    pytest -n4 Tests/tools
    python Tests/emulator/run.py

The design is in [docs/superpowers/specs](docs/superpowers/specs).

## Before this

[swift-embedded-pebble](https://github.com/MillerTechnologyPeru/swift-embedded-pebble)
by MillerTechnologyPeru first showed Embedded Swift running on a Pebble.

MIT licence.
