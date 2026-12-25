# Getting Started

Install the tools, copy the starter project and run it in an emulator.

## Install the tools

You need Swift 6.4 or newer from [swift.org](https://swift.org/install). The
Swift inside Xcode cannot build for the watch.

Install [uv](https://docs.astral.sh/uv/), and with it the Pebble SDK:

```
uv tool install pebble-tool
pebble sdk install latest
```

## Make a project

Copy the starter project:

```
git clone https://github.com/sGerli/pebble-swift
cp -r pebble-swift/Template my-face
cd my-face
```

In `package.json`, give it its own name and a `uuid` from `uuidgen`. The app is
in `src/swift`.

## Build and run it

```
pebble build
pebble install --emulator emery
```

The first build downloads the version of this package that `Package.swift` asks
for. After it, editors that use SourceKit-LSP complete and check your code.

## Respond to a button

The starter project is a watchface, and a watchface gets no button clicks. To make
an app, set `watchface` to `false` in `package.json`:

```json
"watchapp": { "watchface": false },
```

Handlers belong to a ``Window``. This app counts clicks:

```swift
import Pebble

@main struct Counter: PebbleApp {
  func launch() {
    let window = Window()
    let label = TextLayer(frame: window.bounds, font: .gothic28Bold)
    label.setText("Press select")
    window.add(label)

    var count = 0
    window.onClick(.select) {
      count += 1
      label.setText("\(count) clicks")
    }
    window.push()
  }
}
```

A window stays while it is pushed, and keeps its layers. What you create is
freed when nothing uses it any more.
