# Using the SDK's C Functions

Call the Pebble SDK directly for what this package does not cover.

## Overview

`import Pebble` brings the SDK's C functions too. Objects have a `raw` property
to pass to them:

```swift
vibes_short_pulse()
window_set_background_color(window.raw, .blue)
```

These are described in the
[Pebble SDK's documentation](https://developer.repebble.com/docs/c/).

C macros that build a struct, and functions with `...`, do not come over. Write
`GRect(x: 0, y: 0, width: 10, height: 10)`, `GColor8.red` and `print("...")`.

## C files of your own

To add C files to an app, give them to `pbl_build` in `wscript`:
`source=ctx.path.ant_glob('src/c/*.c')`. They can call Swift functions that are
marked `@c`, and use the SDK's functions, but no others of this package or of
Swift:

```swift
@c func next(_ number: Int32) -> Int32 { number + 1 }
```

## Differences between watches

``Platform`` tells what the watch has. The SDK's defines without a value work
too:

```swift
#if PBL_ROUND
let margin = 20
#else
let margin = 4
#endif
```

## Handlers and memory

Embedded Swift has no `weak` or `unowned`. A ``Window`` drops its handlers when
it closes, so using the window in them is fine. Do not use a layer or window
inside its own ``Canvas`` drawing closure, or a ``MenuLayer`` or its window in the
menu's closures: they would keep each other forever.

What the closure of ``Clock``, ``Phone``, ``Battery``, ``Accelerometer``,
``Health`` or ``QuickView`` uses stays until you set another one or call `stop()`.
That is fine for a watchface. In an app, call `stop()` in ``Window/onClose`` if
the closure uses the window or its layers. A ``Timer`` or ``Animation`` lets go of
its closures by itself when it ends.
