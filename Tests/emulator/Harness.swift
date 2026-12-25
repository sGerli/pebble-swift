import Pebble

// What run.py reads from the log.

private func report(_ kind: StaticString, _ name: StaticString) {
  let line = UnsafeMutablePointer<CChar>.allocate(capacity: 96)
  defer { line.deallocate() }
  var length = 0
  for part in [kind, name] {
    for i in 0..<min(part.utf8CodeUnitCount, 46) {
      line[length] = CChar(bitPattern: part.utf8Start[i])
      length += 1
    }
  }
  line[length] = 0
  "test".withCString { pebble_swift_log(100, $0, 0, line) }
}

func check(_ name: StaticString, _ ok: Bool) { report(ok ? "PASS " : "FAIL ", name) }

/// Has the runner click a button: back, up, select or down, or
/// "long up" to hold it.
func wantClick(_ button: StaticString) { report("WANT ", button) }

/// Has the runner run a `pebble` command, such as "emu-tap".
func want(_ command: StaticString) { report("WANT ", command) }

/// Every check has run.
func done() { report("DONE", "") }
