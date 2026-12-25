import Pebble

nonisolated(unsafe) var seconds = 0
nonisolated(unsafe) var minutes = 0
nonisolated(unsafe) var before = 0

@main struct ClockTest: PebbleApp {
  func launch() {
    let window = Window()
    let text = TextLayer(frame: window.bounds, capacity: 6)
    window.add(text)
    window.push()

    let now = Clock.now
    check("month", (1...12).contains(now.month))
    check("year", now.year >= 2025)
    check("day", (1...31).contains(now.day) && (0...6).contains(now.weekday))
    check("time", (0...23).contains(now.hour) && (0...59).contains(now.minute) && (0...60).contains(now.second))

    text.setText(now, format: "%H:%M")
    check("formatted", strlen(text.text) == 5 && text.text[2] == 58)
    text.setText(now, format: "%H:%M:%S")
    check("format that does not fit", strlen(text.text) == 0)
    text.setText(now, format: Clock.hourMinuteFormat)
    check("user's format", strlen(text.text) == 5)

    Clock.everySecond { _ in seconds += 1 }
    check("at once", seconds == 1)
    _ = app_timer_register(4000, { _ in
      check("every second", (3...6).contains(seconds))
      before = seconds
      Clock.everyMinute { time in
        minutes += 1
        if minutes == 1 { check("same clock", time.year == Clock.now.year) }
      }
      check("every minute, at once", minutes == 1)
      _ = app_timer_register(2500, { _ in
        check("replaced", seconds == before && minutes <= 2)
        Clock.everySecond { _ in seconds += 1 }
        Clock.stop()
        before = seconds
        _ = app_timer_register(2500, { _ in
          check("stopped", seconds == before)
          done()
        }, nil)
      }, nil)
    }, nil)
  }
}
