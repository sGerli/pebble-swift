# pebble-swift Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Swift package and starter for writing Pebble apps in Embedded Swift on the unmodified SDK.

**Architecture:** A waf tool shipped in the package compiles the `Pebble` module and the app with `swiftc`, cleans the objects, and links them through the SDK's own `pbl_build`. `CPebble` maps the installed SDK's `pebble.h`; `Pebble` is a thin owning layer over it.

**Tech Stack:** Swift 6.4 (Embedded), Python 3, waf (inside the Pebble SDK), pytest, pebble-tool, QEMU.

**Spec:** `docs/superpowers/specs/2026-12-23-pebble-swift-design.md`

## Global Constraints

- Never modify the Pebble SDK, pebble-tool or PebbleOS.
- Minimum Swift 6.4. Tested pins: Swift 6.4.4, pebble-tool 5.5.1, SDK 4.44.
- C flags, defines and include paths come from the SDK's waf environment. No hardcoded platform tables.
- No C source files in the package; C helpers are `static inline` in `Sources/CPebble/shim.h`.
- `import Pebble` re-exports `CPebble`.
- Default text APIs must not pull in `String`.
- Emery, flint and gabbro must pass in emulators; aplite, basalt, chalk and diorite must build.
- Licence MIT.

## Review Focus

1. Text longer than the layer's buffer, cut inside a multi-byte character: show the longest whole-character prefix (Task 5).
2. `swiftc` missing or older than 6.4: stop at configure with a message naming the version and swift.org, no traceback (Task 2).
3. A window popped from inside its own button handler: closes and frees once, no fault (Task 7).
4. Project folder with a space in its path: builds (Task 2).
5. Reading a stored value never written, or a string over 256 bytes: `nil`, and a write that reports `false` (Task 8).

## File Structure

| Path | Responsibility |
| --- | --- |
| `Package.swift` | Product `Pebble`; targets `CPebble` (system library), `Pebble` |
| `Sources/CPebble/{module.modulemap,shim.h}` | `pebble.h` as a module, inline helpers |
| `Sources/Pebble/*.swift` | One file per type, named in the tasks |
| `Tools/swift_object.py` | Clean and check a compiled object; no waf dependency |
| `Tools/pebble_swift.py` | The waf tool |
| `Tools/gen_colors.py` | Writes `Sources/Pebble/Colors.swift` from the SDK header |
| `Template/` | The starter project |
| `Tests/tools/` | pytest: object cleaner, builds, colours, sizes |
| `Tests/emulator/run.py`, `Harness.swift`, `apps/<name>/App.swift` | Self-checking apps and their runner |
| `.github/workflows/ci.yml` | CI |

---

### Task 1: Object cleaner

**Files:** Create `Tools/swift_object.py`; Test `Tests/tools/test_swift_object.py`

**Interfaces:**
- Produces: `clean(path: str, objcopy: str) -> None`; `class UnsupportedRelocation(Exception)`

- [ ] **Step 1: Write the failing tests.** Compile fixtures with `swiftc` and the SDK's `arm-none-eabi-gcc` in a `tmp_path`.

```python
def test_newline_literal_leaves_one_line_per_symbol():
    # Swift: a used literal "Hello\nWorld é"
    clean(obj, OBJCOPY)
    out = nm(obj)
    assert all(len(line.split()) >= 2 for line in out.splitlines())

def test_unplaced_sections_removed():
    clean(obj, OBJCOPY)
    names = section_names(obj)
    assert not [n for n in names if n.startswith((".ARM.exidx", ".rel.ARM.exidx"))]
    assert ".swift_modhash" not in names

def test_relocations_unchanged():
    # (type, offset) pairs outside removed sections are the same before and after

def test_absolute_movw_is_refused():
    # C fixture: extern int x; int *f(void){return &x;}  built with -mslow-flash-data
    with pytest.raises(UnsupportedRelocation, match="MOVW_ABS"):
        clean(obj, OBJCOPY)
```

- [ ] **Step 2:** Run `pytest Tests/tools/test_swift_object.py -v`. Expected: FAIL, no module `swift_object`. Read relocation types as numbers from the ELF: `readelf -r` cuts long names short.
- [ ] **Step 3: Implement `clean`.** Parse ELF32 little-endian with `struct`. In string tables linked from `SHT_SYMTAB` sections only, replace each non-NUL byte outside 33–126 with `_`, keeping length. Refuse relocation types 43, 44, 47 and 48 (`R_ARM_MOVW_ABS_NC`, `R_ARM_MOVT_ABS`, `R_ARM_THM_MOVW_ABS_NC`, `R_ARM_THM_MOVT_ABS`), naming the type and symbol. Then run `objcopy` once with `--remove-section` for `.ARM.exidx*`, `.rel.ARM.exidx*`, `.swift_modhash`.
- [ ] **Step 4:** Run the same command. Expected: 4 passed.
- [ ] **Step 5:** Commit: `add Swift object cleaner`

### Task 2: Build tool, minimal package and template

**Files:**
- Create: `Package.swift`, `LICENSE`, `.gitignore`, `Sources/CPebble/module.modulemap`, `Sources/CPebble/shim.h`, `Sources/Pebble/PebbleApp.swift`, `Sources/Pebble/Runtime.swift`, `Tools/pebble_swift.py`
- Create: `Template/{package.json,wscript,Package.swift,.gitignore,src/swift/App.swift}`
- Test: `Tests/tools/conftest.py`, `Tests/tools/test_build.py`

**Interfaces:**
- Consumes: `swift_object.clean`
- Produces, waf: `ctx.load('pebble_swift', tooldir=...)`; `ctx.pebble_swift(source: list[Node]) -> str`, a task-generator name for `use=`
- Produces, Swift:
  - `public protocol PebbleApp { init(); func launch() }` with `public static func main()` that calls `launch()`, then `app_event_loop()`, and keeps the app value alive until it returns
- Produces, pytest fixture: `project(app_source: str, platforms: list[str], name="demo") -> Path`, a copy of `Template/` with that source, a fresh UUID and `PEBBLE_SWIFT_PATH` set to this repo; `build(path) -> CompletedProcess`

- [ ] **Step 1: Write the failing tests**

```python
ALL = ["aplite", "basalt", "chalk", "diorite", "emery", "flint", "gabbro"]

def test_builds_for_every_platform(project):        # .pbw contains a pebble-app.bin per platform
def test_second_build_does_not_recompile_swift(project):  # App.o mtime unchanged
def test_editing_app_recompiles(project):            # App.o mtime changes
def test_new_resource_id_is_visible(project):
    # build; add media {"type":"bitmap","name":"DOT","file":"dot.png"} and use RESOURCE_ID_DOT; build succeeds
def test_path_with_space(project):                   # name="my face"; .pbw exists
def test_missing_swiftc(project):
    # SWIFTC=/nonexistent: nonzero exit, output has "Swift 6.4" and "swift.org", no "Traceback"
def test_old_swiftc(project):                        # stub script printing "Swift version 6.3.1": same
def test_swift_error_shows_file_and_line(project):   # output has "src/swift/App.swift:3"
def test_sdk_untouched(project):                     # hash of sdk-core/ (except __pycache__, .waf3-*) same before and after a build
```

- [ ] **Step 2:** Run `pytest Tests/tools/test_build.py -v`. Expected: all FAIL.
- [ ] **Step 3: Write the package sources.** `module.modulemap`: module `CPebble`, header `shim.h`, `export *`. `shim.h` includes `<pebble.h>`. `PebbleApp.swift` has `@_exported import CPebble`. `Runtime.swift` exports `posix_memalign`: alignment above 16 returns 22; otherwise store `malloc(size)`; on nil, log `pebble-swift: out of memory (N bytes)` and return 12. Add `pebble_swift_log(uint8_t level, const char *file, int line, const char *msg)` and `pebble_swift_log_oom(size_t)` to `shim.h` for this, since Swift cannot call variadic `app_log`.
- [ ] **Step 4: Implement `Tools/pebble_swift.py`.**
  - `configure(ctx)`: find `$SWIFTC` or `swiftc` on PATH, require 6.4, else `ctx.fatal`.
  - A `TaskGen` feature `pebble_swift` creates one task whose inputs are the app sources, the package sources, `env.RESOURCE_ID_HEADER` and `env.MESSAGE_KEYS_HEADER`, and whose outputs are `<platform>/Pebble.o` and `<platform>/App.o`. Set `self.compiled_tasks` so `use=` links them.
  - Compile `Pebble` first with `-emit-module`, then the app. Clean both objects.
  - C flags, each behind `-Xcc`: every `-m*` and `-D*` in `env.CFLAGS`, `-fshort-enums`, `-D` each of `env.DEFINES`, `-isystem <toolchain>/arm-none-eabi/include`, and `-I` for `find_sdk_component(bld, env, 'include')`, the build's `include/` and `<platform>/`.
  - Pass `env.DEFINES` entries without `=` to Swift as `-D` too, so `#if PBL_COLOR` works.
  - Swift flags, exactly:

```
-enable-experimental-feature Embedded -target armv7em-none-none-eabi -wmo -Osize
-parse-as-library -Xfrontend -target-cpu -Xfrontend cortex-m3
-Xfrontend -function-sections -Xfrontend -disable-stack-protector
```

- [ ] **Step 5: Write the template.** `wscript` is the SDK default, with `src/c` replaced by `ctx.pbl_build(source=[], use=ctx.pebble_swift(ctx.path.ant_glob('src/swift/**/*.swift')), target=app_elf, bin_type='app')`. The tool directory is `$PEBBLE_SWIFT_PATH/Tools` if set, else `.build/checkouts/pebble-swift/Tools`; when that is missing, run `swift package resolve` first. `targetPlatforms`: emery, flint, gabbro. `App.swift` for now pushes a window with the C API.
- [ ] **Step 6:** Run `pytest Tests/tools -v`. Expected: all pass.
- [ ] **Step 7:** Commit: `build Swift apps with the stock Pebble SDK`

### Task 3: Emulator test runner

**Files:** Create `Tests/emulator/run.py`, `Tests/emulator/Harness.swift`, `Tests/emulator/apps/{smoke,selftest_fail,selftest_crash}/App.swift`, `Tests/emulator/README.md`

**Interfaces:**
- Consumes: the template and `PEBBLE_SWIFT_PATH`
- Produces, Swift, compiled into each test app: `func check(_ name: StaticString, _ ok: Bool)`, `func wantClick(_ button: StaticString)`, `func done()`
- Produces, CLI: `python Tests/emulator/run.py [app ...] [--platforms emery,flint,gabbro]`; exit 0 only if every app passed on every platform

- [ ] **Step 1: Write the apps.** `smoke`: classes with overrides, a protocol existential, an escaping closure, array growth, `"n=\(7)"` compared with `"n=7"`, and a `deinit` that must run; one `check` each. `selftest_fail` checks `false`. `selftest_crash` force-unwraps nil.
- [ ] **Step 2: Implement the harness.** Log lines are `PASS <name>`, `FAIL <name>`, `WANT <button>`, `DONE`.
- [ ] **Step 3: Implement the runner.** Build each app once for all platforms. Run platforms in parallel and apps in sequence on each. Use `pebble install --emulator P --logs`; on `WANT b` run `pebble emu-button click b --emulator P`. An app fails on any `FAIL`, on `App fault!`, or without `DONE` in 30 seconds; print its log. Save a screenshot per app to `Tests/emulator/out/`. Retry installation once, only on `Connection refused`. Stop only the emulators the runner started. Set `SDL_VIDEODRIVER=dummy`.
- [ ] **Step 4:** Run `python Tests/emulator/run.py smoke`. Expected: `smoke` passes on 3 platforms, exit 0.
- [ ] **Step 5:** Run with `selftest_fail`, then `selftest_crash`. Expected: exit 1 both times, the second showing `App fault!`. The default run skips `selftest_*`.
- [ ] **Step 6:** In the README, note that a container without IPv6 makes `pypkjs` fail with `Address family not supported`, because it binds to `""`; such an environment needs IPv6 loopback.
- [ ] **Step 7:** Commit: `run test apps in emulators`

### Task 4: Values: geometry, colour, font, platform, log

**Files:** Create `Sources/Pebble/{Geometry,Colors,Font,Platform,Log}.swift`, `Tools/gen_colors.py`; modify `shim.h`; Test `Tests/emulator/apps/values/App.swift`, `Tests/tools/test_colors.py`

**Interfaces, produced:**
- `extension GRect { init(x: Int, y: Int, width: Int, height: Int); func inset(by: Int) -> GRect; var center: GPoint }`; `GPoint(x: Int, y: Int)`; `GSize(width: Int, height: Int)`; all three `Equatable`. Values outside `Int16` clamp.
- `extension GColor8`: one static per SDK colour in lower camel case (`.red`, `.oxfordBlue`, `.clear`); `init(red: UInt8, green: UInt8, blue: UInt8)` keeping the top 2 bits of each
- `public final class Font`: a static per `FONT_KEY_*` (`.gothic24Bold`, `.bitham42Bold`), `convenience init(resource: UInt32)`, which unloads in `deinit`; `var raw: GFont?`
- `enum Platform { static var isColor, isRound: Bool }`
- `func log(_ message: StaticString, file: StaticString = #fileID, line: Int = #line)`, `func log(_ label: StaticString, _ value: Int, ...)`

- [ ] **Step 1: Write the tests.** `values` checks: `GRect(x: 0, y: 0, width: 100, height: 50).center == GPoint(x: 50, y: 25)`; `inset(by: 10)` is `(10,10,80,30)`; `GPoint(x: 100_000, y: 0).x == Int16.max`; `GColor8.red.argb == 0b11110000`; `GColor8(red: 255, green: 0, blue: 0) == .red`; `GColor8.clear.argb == 0`; `Font.bitham42Bold.raw != nil`; `Platform.isRound` only on gabbro; `Platform.isColor` false only on flint. `test_colors.py`: regenerating gives the committed file, with 65 colours.
- [ ] **Step 2:** Run both. Expected: FAIL to compile, and file missing.
- [ ] **Step 3: Implement.** The generator reads `GColor<Name>ARGB8` from `gcolor_definitions.h`. `Platform` uses static inline functions in `shim.h`.
- [ ] **Step 4:** Run both. Expected: pass on 3 platforms.
- [ ] **Step 5:** Commit: `add geometry, colours, fonts, platform and log`

### Task 5: Window, Layer, TextLayer

**Files:** Create `Sources/Pebble/{Window,Layer,TextLayer,TextBuffer}.swift`; Test `Tests/emulator/apps/{text,windows}/App.swift`

**Interfaces, produced:**
- `open class Layer { public let raw: OpaquePointer; var frame: GRect {get set}; var bounds: GRect {get}; var isHidden: Bool {get set}; func add(_: Layer); func removeFromParent(); func setNeedsDisplay() }`
- `final class TextLayer: Layer { init(frame: GRect, font: Font = .gothic24, capacity: Int = 64); func setText(_: StaticString); func setText(_ build: (inout TextBuffer) -> Void); func setText(string: String); var text: UnsafePointer<CChar> {get}; var font: Font; var color, backgroundColor: GColor8; var alignment: GTextAlignment }`
- `struct TextBuffer { mutating func append(_: StaticString); mutating func append(_: Int, minimumDigits: Int = 1); mutating func append(cString: UnsafePointer<CChar>) }`
- `final class Window { init(); let raw: OpaquePointer; var bounds: GRect {get}; var backgroundColor: GColor8; func add(_: Layer); func push(animated: Bool = true); func pop(animated: Bool = true); var onAppear, onDisappear, onClose: (() -> Void)? }`

- [ ] **Step 1: Write the tests.** Compare text with `strcmp`.
  - `text`: `"Hi"` round-trips; builder `append("n="); append(-7)` gives `n=-7`; `append(5, minimumDigits: 2)` gives `05`; `append(Int.min)` gives `-2147483648`; capacity 6 (5 bytes and a NUL) with `"abcdé!"` gives `abcd`; capacity 6 with `"abcdef"` gives `abcde`; `setText(string: "a\(1)")` gives `a1`; literal `setText("x")` uses the `StaticString` form.
  - `windows`: push a second window that holds a layer, pop it, and after 1 second both have been freed, `onClose` ran once, and `heap_bytes_used()` equals its value before the push. Repeat 20 times; heap use must not grow.
- [ ] **Step 2:** Run `python Tests/emulator/run.py text windows`. Expected: FAIL to compile.
- [ ] **Step 3: Implement.** `push` retains the window with `Unmanaged`, stored as window user data; the C `unload` handler calls `onClose`, then releases it. `Window.add` and `Layer.add` hold children in an array; `removeFromParent` drops that reference. Truncate by backing up over UTF-8 continuation bytes (`0b10xxxxxx`) at the cut. A failed SDK create call logs and traps.
- [ ] **Step 4:** Run again. Expected: pass on 3 platforms.
- [ ] **Step 5:** Commit: `add windows, layers and text`

### Task 6: Drawing and bitmaps

**Files:** Create `Sources/Pebble/{Canvas,Graphics,Bitmap}.swift`; Test `Tests/emulator/apps/drawing/{App.swift,resources/dot.png}`

**Interfaces, produced:**
- `final class Canvas: Layer { init(frame: GRect, draw: @escaping (Graphics, GRect) -> Void) }`
- `struct Graphics { let raw: OpaquePointer; func setFill(_: GColor8); func setStroke(_: GColor8, width: Int = 1); func fill(_: GRect, cornerRadius: Int = 0); func stroke(_: GRect); func line(from: GPoint, to: GPoint); func fillCircle(_: GPoint, radius: Int); func strokeCircle(_: GPoint, radius: Int); func text(_: StaticString, in: GRect, font: Font, color: GColor8, alignment: GTextAlignment = GTextAlignmentCenter); func draw(_: Bitmap, in: GRect) }`
- `final class Bitmap { init?(resource: UInt32); var bounds: GRect {get} }`
- `final class BitmapLayer: Layer { init(frame: GRect, bitmap: Bitmap?); var bitmap: Bitmap? }`

- [ ] **Step 1: Write the test.** The draw closure runs, and gets bounds matching the frame's size. `Bitmap(resource: RESOURCE_ID_DOT)` has 16×16 bounds. `Bitmap(resource: 9999)` is nil. After filling `(0,0,20,20)` black on white, `graphics_capture_frame_buffer` reads black at (10,10) and white at (30,30); on gabbro shift both by (120,120). Popping the window frees the canvas.
- [ ] **Step 2:** Run `python Tests/emulator/run.py drawing`. Expected: FAIL to compile.
- [ ] **Step 3: Implement.** `Canvas` uses `layer_create_with_data` and stores an unretained pointer to itself in the layer's data.
- [ ] **Step 4:** Run again. Expected: pass on 3 platforms.
- [ ] **Step 5:** Commit: `add drawing and bitmaps`

### Task 7: Buttons

**Files:** Create `Sources/Pebble/Buttons.swift`; modify `Window.swift`; Test `Tests/emulator/apps/buttons/App.swift`

**Interfaces, produced:** `enum Button { case back, up, select, down }`; `Window.onClick(_: Button, _ action: @escaping () -> Void)`; `Window.onLongClick(_: Button, after milliseconds: Int = 500, _ action: @escaping () -> Void)`

- [ ] **Step 1: Write the test.** Using `wantClick`: up, select and down each reach only their own handler; a handler added after `push` works; a second handler for a button replaces the first; a handler that calls `window.pop()` closes the window, runs `onClose` once and frees it.
- [ ] **Step 2:** Run `python Tests/emulator/run.py buttons`. Expected: FAIL to compile.
- [ ] **Step 3: Implement.** Register with `window_set_click_config_provider_with_context`, using the window as context, and set the provider again when handlers change. Hold a strong reference to the window during each handler. Document that the system reserves long press on back.
- [ ] **Step 4:** Run again. Expected: pass on 3 platforms.
- [ ] **Step 5:** Commit: `add buttons`

### Task 8: Clock and storage

**Files:** Create `Sources/Pebble/{Clock,Storage}.swift`; modify `TextLayer.swift`; Test `Tests/emulator/apps/{clock,storage}/App.swift`

**Interfaces, produced:**
- `struct Time { var hour, minute, second, day, month, year, weekday: Int {get} }`; month 1–12, full year, weekday 0 is Sunday; it copies the C `tm`
- `enum Clock { static var now: Time; static func everySecond(_: @escaping (Time) -> Void); static func everyMinute(_: @escaping (Time) -> Void); static func stop(); static var hourMinuteFormat: StaticString }`; the format is `%H:%M` or `%I:%M` by the user's setting
- `TextLayer.setText(_: Time, format: StaticString)`
- `enum Storage { static func int(_ key: UInt32) -> Int?; static func bool(_ key: UInt32) -> Bool?; static func string(_ key: UInt32) -> String?; @discardableResult static func set(_ key: UInt32, _: Int) -> Bool`, the same for `Bool` and `String`, and `static func remove(_ key: UInt32) }`

- [ ] **Step 1: Write the tests.**
  - `clock`: `everySecond` calls back at once and at least twice more in 4 seconds; a later `everyMinute` replaces it; none arrive after `stop()`; `now.month` is in 1...12; format `"%H:%M"` gives 5 characters; a format that does not fit leaves empty text.
  - `storage`: an unset key is nil for all three types; `-5`, `false` and `"héllo"` round-trip; `remove` makes a key nil; a 300-byte string returns `false` and leaves the old value.
- [ ] **Step 2:** Run `python Tests/emulator/run.py clock storage`. Expected: FAIL to compile.
- [ ] **Step 3: Implement.** The SDK has one tick subscription, so the latest call wins; document that. `Storage.set` for `String` checks the UTF-8 length plus NUL against `PERSIST_STRING_MAX_LENGTH` before writing.
- [ ] **Step 4:** Run again. Expected: pass on 3 platforms.
- [ ] **Step 5:** Commit: `add clock and storage`

### Task 9: Starter, editor support, docs, sizes

**Files:** Modify `Template/src/swift/App.swift`, `Tools/pebble_swift.py`; create `Template/.sourcekit-lsp/config.json`, `Template/README.md`, `README.md`; Test `Tests/tools/{test_editor,test_sizes}.py`

- [ ] **Step 1: Write the tests.**

```python
def test_compile_commands(project):   # one entry per app source and per Pebble source, "arguments" starting with swiftc
def test_editor_hover(project):       # sourcekit-lsp hover on TextLayer in App.swift contains "final class TextLayer"
def test_sizes(project):              # emery RAM footprint: template app <= 4096 bytes
def test_text_builder_avoids_string(project):  # app using only setText { $0.append(1) } has no "_StringGuts" symbol
def test_readme_example_builds(project):       # first swift block in README.md builds for emery
```

- [ ] **Step 2:** Run `pytest Tests/tools -v`. Expected: the new tests FAIL.
- [ ] **Step 3: Implement.** The build writes `build/compile_commands.json`, using emery when it is a target, else the first platform. `config.json` is exactly `{"defaultWorkspaceType": "compilationDatabase", "compilationDatabase": {"searchPaths": ["build"]}}`. The template app is the spec's example, using `Clock.hourMinuteFormat`.
- [ ] **Step 4: Write `README.md`:** what it is; install Swift 6.4 and pebble-tool; copy the template; build and run; the spec's example; dropping to C; the cost of `String`; platform table; "tested in emulators, not yet on a watch"; "macOS untested" unless Task 10 shows otherwise; credit to swift-embedded-pebble as prior art.
- [ ] **Step 5:** Run `pytest Tests/tools -v`. Expected: all pass. If the size limit fails, find the cause before changing the number.
- [ ] **Step 6:** Commit: `add starter app, editor support and docs`

### Task 10: CI and first release

**Files:** Create `.github/workflows/ci.yml`; modify `Template/Package.swift`, `README.md`

- [ ] **Step 1: Write the workflow.** On `ubuntu-24.04`: install the pinned versions, cached by version; run `pytest Tests/tools`, and `python Tests/emulator/run.py` in a separate parallel job; upload `Tests/emulator/out/` on failure. On `macos-latest`: `pytest Tests/tools/test_build.py` only, allowed to fail until it first passes.
- [ ] **Step 2: Ask the owner for the GitHub address.** Put it in `Template/Package.swift` (`from: "0.1.0"`) and the README. The repo must be named `pebble-swift`, because the template looks in `.build/checkouts/pebble-swift`.
- [ ] **Step 3:** With the owner's go-ahead, push. Expected: both Linux jobs pass. Record the macOS result in the README.
- [ ] **Step 4:** With the owner's go-ahead, tag `0.1.0`. Then copy `Template/` elsewhere with `PEBBLE_SWIFT_PATH` unset and run `pebble build`. Expected: the package resolves and a `.pbw` is written.
- [ ] **Step 5:** Ask the owner to install the `.pbw` on a real watch. Record the watch and result in the README.
