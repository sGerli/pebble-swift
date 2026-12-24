import Pebble

@main struct MyApp: PebbleApp {
  func launch() {
    window_stack_push(window_create(), true)
  }
}
