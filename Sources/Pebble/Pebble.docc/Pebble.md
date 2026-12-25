# ``Pebble``

Write Pebble watchapps and watchfaces in Swift.

## Overview

Your app is compiled with Embedded Swift and packaged by the ordinary Pebble
SDK. This is a complete watchface:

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

To make your own, start with <doc:GettingStarted>.

## Topics

### Essentials

- <doc:GettingStarted>
- <doc:WritingText>
- <doc:UsingTheSDK>
- ``PebbleApp``

### Screens

- ``Window``
- ``Layer``
- ``TextLayer``
- ``BitmapLayer``
- ``Canvas``

### Drawing

- ``Graphics``
- ``Bitmap``
- ``Font``
- ``GColor8``

### Geometry

- ``GRect``
- ``GPoint``
- ``GSize``

### Buttons

- ``Button``
- ``Window/onClick(_:_:)``
- ``Window/onLongClick(_:after:_:)``

### Time

- ``Clock``
- ``Time``

### Text

- ``FixedString``
- ``TextBuffer``
- ``GTextAlignment``
- ``GTextAlignmentLeft``
- ``GTextAlignmentCenter``
- ``GTextAlignmentRight``

### Storage

- ``Storage``

### The watch

- ``Platform``

### Logging

- ``print(_:terminator:file:)``
- ``print(_:terminator:)``
- ``print()``
- ``log(_:file:line:)-(StaticString,_,_)``
- ``log(_:file:line:)-(FixedString<>,_,_)``
- ``log(_:_:file:line:)``
