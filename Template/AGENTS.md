# Pebble app in Swift

A Pebble watchapp or watchface in Embedded Swift, made with
[pebble-swift](https://github.com/sGerli/pebble-swift) and built by the ordinary
Pebble SDK.

## Commands

    pebble build
    pebble install --emulator emery --logs     # run it and show its log
    pebble screenshot --no-open --emulator emery screen.png
    pebble emu-button click select --emulator emery

- Build with `pebble build`, never `swift build`, which cannot link for the
  watch. There are no unit tests: build, run in the emulator, and look at a
  screenshot and the log.
- `--logs` keeps running until it is stopped.
- This needs Swift 6.4 or newer from swift.org, not Xcode's. `SWIFTC` names a
  compiler that is not first on `PATH`.

## Files

- `src/swift/` is the app. All `.swift` files in it are compiled together.
- `package.json` has the name, `uuid`, watches (`targetPlatforms`), resources
  and message keys. `watchapp.watchface` is `true` for a watchface and `false`
  for an app. Never change the `uuid` of an app that has been released.
- `src/pkjs/index.js`, if there is one, runs on the phone.
  For the weather, the calendar or the phone's battery, read the Pebble app's
  [plugins](https://developer.repebble.com/guides/plugins/) there, rather than a
  web service that needs a key.
- `Package.swift` says which version of pebble-swift to use. After changing it,
  delete `.build` and build again.
- `wscript` is the build. It rarely needs changes.
- `build/` and `.build/` are generated. The source of the `Pebble` module is in
  `.build/checkouts/pebble-swift/Sources/Pebble`, or in the folder that
  `PEBBLE_SWIFT_PATH` names: read it to see what there is.

## Writing the app

```swift
import Pebble

@main struct Counter: PebbleApp {
  func launch() {
    let window = Window()
    let label = TextLayer(frame: window.bounds, font: .gothic28Bold)
    label.alignment = .center
    window.add(label)

    var count = Storage.int(1) ?? 0
    label.setText("Count: \(count)")
    window.onClick(.select) {
      count += 1
      Storage.set(1, count)
      label.setText("Count: \(count)")
    }
    window.push()
  }
}
```

- **Use `FixedString<32>`, not `String`.** `String` adds about 10 KB, and
  memory is scarce. `setText("Steps: \(n)")`, `print` and `log` already avoid it.
  Numbers, `StaticString` and `FixedString` can go in `\( )`;
  `\(minute, digits: 2)` pads with zeros.
- **Text is cut to fit.** A `TextLayer` holds 64 bytes unless it is given a
  `capacity`.
- **There is no `weak` or `unowned`.** Using a window in its own handlers is
  fine, because it drops them when it closes. Do not use a layer or window
  inside its own `Canvas` drawing closure, or a `MenuLayer` or its window in the
  menu's closures: neither would ever be freed.
- **There is a Swift type for most services**, which takes a closure:
  `Timer.after(milliseconds: 500) { }`, `layer.animate(to: frame)`,
  `Phone.open { message in }` and `Phone.send { $0.set(MESSAGE_KEY_Request, 1) }`,
  `Battery.onChange { }`, `Health.today(.steps)`, `QuickView.onChange { }`.
  `Storage.set(1, value: settings)` stores a whole struct.
- **`uppercased()` and `lowercased()` do not link**, and strings compare by
  code point.
- **Any function of the SDK's C API can be called directly**, such as
  `vibes_short_pulse()`. Swift types give the C object as `raw`:
  `window_set_background_color(window.raw, .blue)`. C macros that build a
  struct do not exist here: write `GRect(x: 0, y: 0, width: 10, height: 10)` and
  `GColor8.red`.
- **Resources** are listed in `package.json` and used by their C name:
  `Bitmap(resource: RESOURCE_ID_LOGO)`, `Font(resource: RESOURCE_ID_MY_FONT)`.
- **Watches differ in size, shape and colour.** Lay out from
  `Platform.screenWidth` and `Platform.screenHeight`, not fixed numbers. Use `Platform.isRound` and `Platform.isColor`, or
  `#if PBL_ROUND` and `#if PBL_COLOR`. Check every watch in `targetPlatforms`.
- **Save the battery.** Use `Clock.everyMinute` unless seconds are shown.
- A watchface gets no button clicks.
