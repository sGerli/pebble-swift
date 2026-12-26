# Writing Text

Show text without the memory that `String` takes.

## Overview

An app that shows a label takes 3.1 KB with ``FixedString`` and 13.6 KB with
`String`. Text written in place looks the same:

```swift
label.setText("Steps: \(steps)")
label.setText("\(hour):\(minute, digits: 2)")
```

To keep text, say how many bytes it may take, with one for the end:

```swift
var name: FixedString<32> = "Lap \(lap)"
name.append("!")
Storage.set(1, name)
```

Numbers, `StaticString` and other `FixedString`s can go in `\( )`. If you have a
`String` already, use ``TextLayer/setText(string:)``.

## Text that does not fit

Text is cut after the last whole character that fits. A ``TextLayer`` holds 64
bytes unless you give it another `capacity`. Text written in place can be 127
bytes long; the form with a closure has no such limit:

```swift
let label = TextLayer(frame: window.bounds, capacity: 200)
label.setText {
  $0.append("Steps: ")
  $0.append(steps)
}
```

## What is different from other Swift

- `uppercased()` and `lowercased()` stop the build with `undefined reference`.
- `String`s compare by code point: "é" as one character does not equal "e" with
  a combining accent.
