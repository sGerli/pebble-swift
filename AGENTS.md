# pebble-swift

A Swift package for writing Pebble watchapps and watchfaces in Embedded Swift,
on the unmodified Pebble SDK. This file is for work on the package itself. For
work on an app, see `Template/AGENTS.md`. `README.md` has the setup and the API,
and `docs/superpowers/specs/` has the design and the reasons for it.

## Layout

| Path | What it is |
| --- | --- |
| `Sources/CPebble/` | The installed SDK's `pebble.h` as a module. `shim.h` wraps C that Swift cannot import |
| `Sources/Pebble/` | The Swift layer over it, about one file per type |
| `Sources/Pebble/Pebble.docc/` | The documentation website's landing page and articles |
| `Tools/pebble_swift.py` | The waf tool that compiles the package and the app, and optimizes them together |
| `Tools/swift_object.py` | Cleans the compiled object so that the SDK can link them |
| `Tools/swift_ir.py` | Changes the LLVM code in between: no atomics, a section for each string, some `.bss`, weak stubs |
| `Tools/gen_colors.py` | Writes `Sources/Pebble/Colors.swift`; do not edit that by hand |
| `Tools/build_docs.py` | Builds the documentation website |
| `Template/` | The starter project that users copy. The tests build their apps from it too |
| `Tests/tools/` | pytest: builds, sizes, editor support, the object cleaner |
| `Tests/emulator/` | Apps that check themselves in the emulators |

## Commands

These need Swift 6.4 or newer from swift.org (not Xcode's) on `PATH` or in
`SWIFTC`, `pebble-tool` with an SDK installed, and pytest with pytest-xdist.

    pytest -n4 Tests/tools                              # all build tests
    pytest Tests/tools/test_sizes.py                    # one file
    python Tests/emulator/run.py                        # all apps, three watches
    python Tests/emulator/run.py text --platforms emery # one app, one watch
    python Tools/build_docs.py                          # the website, in _site

`swift build` and `swift test` do not work here: SwiftPM only distributes the
package, and the SDK's waf build compiles it. To try a change in an app, build
the app with this copy:

    PEBBLE_SWIFT_PATH=/path/to/pebble-swift pebble build

The emulators need IPv6 on loopback; see `Tests/emulator/README.md`.

## Rules

- Never patch the Pebble SDK, pebble-tool or PebbleOS, or need a fork of them.
- C flags, defines and include paths come from the installed SDK. Do not copy
  its headers or hardcode what differs between watches.
- No C source files. C helpers are `static inline` in `Sources/CPebble/shim.h`.
- Everything has to build for all seven platforms, and to pass in the emulators
  on emery, flint and gabbro.
- Do not raise the minimum Swift version (6.4) without being asked.

## Writing Swift here

- **Size matters.** The template's app has to stay within 3584 bytes, which
  `test_sizes.py` checks. Code that every app links has to be small: `Layer`
  keeps its children in a linked list because an `Array` adds a kilobyte.
- **No `String` by default.** It adds about 10 KB to an app. Take
  `StaticString` and `FixedString`, and give `String` its own labelled call,
  like `setText(string:)`.
- **No `weak` or `unowned`** in Embedded Swift. Whatever owns closures has to
  drop them at a clear time, as `Window` does when it closes.
- **Closures get copied.** The compiler makes a copy of a function for each
  closure passed to it. Put the work in `@inline(never)` functions that do not
  take the closure, as `TextLayer.setText` and `Phone.send` do. Compare sizes with
  `arm-none-eabi-nm -S --size-sort` before and after.
- **The stack is small**, about 2 KB on older watches, and the system needs much of
  it to draw. `MenuLayer` keeps its texts on the heap for that reason, and
  `LLD_FLAGS` keeps `launch()` out of `main`, whose stack is never given back.
- **One thread.** The build makes reference counting not atomic, so nothing here
  may run Swift code outside of the app's own task, such as in a worker.
- **Free what you create.** A type that wraps an SDK object destroys it in
  `deinit`, keeps what the SDK object points to, and exposes it as `raw`.
- Wrap only what gains from it. Apps can call the SDK's C functions directly.
- Public API has a short `///` comment that says what a caller cannot guess:
  limits, ownership, what happens on failure.

## Tests

- Behaviour on the watch: add to an app in `Tests/emulator/apps/`, or add a
  folder there with an `App.swift`. Use `check("name", condition)` and end with
  `done()`. An `expected.txt` lists what the app has to print.
- Building, size or tools: add to `Tests/tools/`. The `project` fixture gives
  a copy of the template.
- `selftest_*` apps fail on purpose and only run when named.

## Documentation

The website is made with DocC from the `///` comments and
`Sources/Pebble/Pebble.docc/`. CI publishes it from `main`. Keep it true in the
same change as the code:

- **Adding public API:** list the new type or global function under `Topics` in
  `Pebble.md`. Nothing fails if you forget: it only ends up outside the groups.
- **Changing or removing public API:** correct its `///` comment, and search
  `Pebble.docc/` for its name. Links in double backticks are checked, but code
  samples and prose are not, so read those and build the samples you change.
- **Changing setup, limits or sizes:** update the articles that state them,
  `GettingStarted.md`, `WritingText.md` and `UsingTheSDK.md`. `README.md` says
  many of the same things; keep both alike.
- **Extending another SDK type:** its C declaration has no comment, so describe
  it in a file of its own, like `GColor8.md`. If the package only uses the type,
  also add it to `SDK_SYMBOLS` in `Tools/build_docs.py`.
- Run `python Tools/build_docs.py` before you finish. Warnings, such as a link
  to something that is gone, stop it and fail CI.

When the public API or the setup changes, also update `README.md`, and
`Template/README.md` and `Template/AGENTS.md` where they mention it.
