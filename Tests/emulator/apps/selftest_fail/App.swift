import Pebble

// run.py has to report this one as failed.
@main struct Fails: PebbleApp {
  func launch() {
    window_stack_push(window_create(), false)
    check("always false", false)
    done()
  }
}
