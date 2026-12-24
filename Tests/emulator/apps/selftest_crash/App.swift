import Pebble

// run.py has to report this one as crashed.
@inline(never) func nothing() -> Int? { nil }

@main struct Crashes: PebbleApp {
  func launch() {
    window_stack_push(window_create(), false)
    check("before the crash", true)
    if nothing()! == 1 { done() }
  }
}
