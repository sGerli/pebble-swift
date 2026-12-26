# pebble-swift: design

Write Pebble watchapps and watchfaces in Embedded Swift, on unmodified
PebbleOS and the unmodified Pebble SDK.

## Why

Pebble apps are written in C or JavaScript today. Embedded Swift can target the
same binaries, with automatic memory management and a safer API. The one public
attempt, [swift-embedded-pebble](https://github.com/MillerTechnologyPeru/swift-embedded-pebble),
is a demo for one watch with hand-copied headers and hardcoded paths.

*Assumption, not yet confirmed by the owner:* this is for other Swift
developers as well as the owner, so setup and docs matter as much as the API.

## Goals

- Copy a template, run `pebble build` and `pebble install --emulator emery`,
  and see a Swift app.
- The whole C API is available from the installed SDK, with no copied headers.
- A thin Swift layer, `Pebble`, that frees what it creates.
- Correct on emery, flint and gabbro, checked in emulators on every change.
- A clock face costs a few KB. Expensive features are opt-in by name.

This compiles and runs as written:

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

## Non-goals for the first version

Phone messaging, menus and health (next); a SwiftUI-style API; background
workers; `aplite`, `basalt`, `chalk` and `diorite` beyond "it builds";
flexible binaries and the CMake build (added once a released SDK has them).

## Would make it a failure

- Any patch to the SDK, its tools or PebbleOS, or a requirement to fork them.
- A build that succeeds and an app that crashes on launch.
- Setup steps that only work on one person's machine.

## Constraints found by testing

Tested with Swift 6.4.4, pebble-tool 5.5.1 and SDK 4.44, on Linux, in
emulators. **Not tested: a real watch, macOS.**

| Fact | Consequence |
| --- | --- |
| The watch relocates only 32-bit address words. Swift's default output for `armv7em-none-none-eabi` uses only those and PC-relative ones. | No special relocation flags. The build refuses any other absolute relocation. |
| App ABI is Cortex-M3, Thumb, soft float, short enums. Swift ships no `armv7m` library. | Target `armv7em-none-none-eabi` with `-target-cpu cortex-m3`. |
| `time_t` is 32-bit in SDK 4.44 and 64-bit on the PebbleOS main branch. | C flags and defines come from the installed SDK, never from us. |
| Swift puts string contents in symbol names. A `\n` in a literal crashes the SDK's `nm` parser. | Rewrite unprintable bytes in the object's symbol names. |
| Swift emits `.ARM.exidx*` and `.swift_modhash`, which the SDK's linker script does not place. | Remove them from the object. |
| The Swift runtime calls `posix_memalign`, with alignment 16 for raw buffers. Pebble has only `malloc`. | We provide it on top of `malloc`, accepting alignments up to 16. Refusing 16 crashed the app. |
| The SDK opens every listed source before building. | Swift objects are linked through waf's `use=`, not `source=`. |
| SwiftPM's default build system cannot link for this target, even for indexing. | SwiftPM distributes the package. waf compiles it. Editors use `compile_commands.json`. |
| `swiftc` puts all data in one section, so one used class kept every class. | `swiftc` writes LLVM code and its `clang` turns that into an object with a section for each. This halved the example. |
| Swift's Unicode tables take 30 KB and more. | We answer its lookups with "no other spelling": strings compare by code point. |
| Embedded Swift links a stub for unused methods into every object. | Make those symbols weak. |
| `String` formatting took a demo to about 19 KB. The example above, plus a log line, is about 3 KB. | The default text calls take `StaticString` or a small buffer. `String` has its own labelled call. |

## Approaches considered

1. **Swift package plus template, compiled by the SDK's own build (chosen).**
   One small waf tool in the package. Follows SDK updates. Costs us a second
   integration when CMake arrives.
2. **SwiftPM does everything**, through a command plugin that also packages the
   `.pbw`. Feels most native, but SwiftPM cannot link for this target today and
   we would reimplement resources, JS and packaging.
3. **Starter only**, with sources copied into each project. Simplest, but fixes
   never reach existing apps.

The owner approved approach 1.

## Design

**Package.** `CPebble` is a module map over the SDK's `pebble.h`, plus static
inline helpers for C that Swift cannot import. `Pebble` is the Swift layer and
re-exports `CPebble`, so apps can always drop to C. Neither contains C source
files.

**Build tool.** `ctx.load('pebble_swift')` adds one call, `ctx.pebble_swift()`,
which compiles `Pebble` and then the app for each platform, optimizes them
together into one object, cleans it, and hands it to the SDK's link step. It also writes `compile_commands.json`.

**Template.** A normal Pebble project with a `Package.swift` naming the
dependency. `pebble build` runs `swift package resolve` if the package is not
there yet.

**Ownership.** A pushed window keeps itself alive until it leaves the stack. A
window keeps its layers alive. A layer keeps its font, bitmap and text alive.
Handlers are closures. Embedded Swift has no `weak` or `unowned`, so a window
drops its handlers when it closes; otherwise one that uses its window would keep
it forever.

**Text.** `setText` copies into a buffer the layer owns, with a fixed capacity
of 64 bytes unless given. Longer text is cut at a character boundary.
`FixedString<n>` is the recommended replacement for `String`: inline storage,
string interpolation, no heap. The same label costs 4.4 KB with it and 19.6 KB
with `String`.

**Errors.** Out of memory logs the size requested before the app dies. Missing
stored values are `nil`. A missing or old Swift compiler stops the build with
the version needed and where to get it.

## Testing

Unit tests for the object cleaner. Build tests against the real SDK for all
seven platforms. Small test apps that check themselves and log the result, run
in the emery, flint and gabbro emulators. Size limits checked in CI.

## Left to the builder

Internal file layout beyond the plan, the exact wording of messages, and
private helpers.

**Calls made here, open to change:** name `pebble-swift`; MIT licence; minimum
Swift 6.4; 64-byte text default.
