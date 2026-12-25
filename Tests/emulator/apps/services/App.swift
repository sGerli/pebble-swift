import Pebble

nonisolated(unsafe) var batteryCalls = 0
nonisolated(unsafe) var taps = 0

func tryTaps() {
  Accelerometer.onTap {
    taps += 1
    check("tap", taps == 1)
    Accelerometer.stop()
    want("emu-tap")
    Timer.after(milliseconds: 1500) {
      check("stopped", taps == 1)
      done()
    }
  }
  want("emu-tap")
}

@main struct Services: PebbleApp {
  func launch() {
    Window().push()
    check("no steps, or some", (Health.today(.steps) ?? 0) >= 0)
    check("no heart rate, or a real one", (Health.heartRate ?? 60) > 0)
    #if PBL_HEALTH
    check("health changes", Health.onChange {})
    Health.stop()
    #endif

    Battery.onChange { battery in
      batteryCalls += 1
      if batteryCalls == 1 {
        check("battery at once", Int(battery.charge_percent) == Battery.percent)
        want("emu-battery --percent 40")
      } else if battery.charge_percent == 40 {
        check("battery", Battery.percent == 40 && !Battery.isCharging)
        Battery.stop()
        tryTaps()
      }
    }
  }
}
