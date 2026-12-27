# Keeping Apps Small

Know what takes memory, and save battery.

## Overview

The code of an app and everything it creates share the same memory: 24 KB on the
original Pebble, 128 KB on Pebble Time 2 and Pebble Round 2, and 64 KB on the
others. The build
shows what the code takes, and `heap_bytes_free()` what is left while the app
runs.

The build leaves out what an app does not use, also single methods of a type that
it does use. A watchface with the time takes about 3.3 KB. This is what the first
use of other parts adds to the code:

| | Bytes |
| --- | --- |
| ``Health/today(_:)`` | 100 |
| ``Accelerometer/onTap(_:)`` | 150 |
| ``Storage/value(_:as:)`` and ``Storage/set(_:value:)`` | 180 |
| ``Battery/onChange(_:)`` | 220 |
| ``QuickView/onChange(_:)`` | 270 |
| ``Layer/animate(to:duration:delay:curve:)`` | 290 |
| ``Timer`` | 310 |
| ``Animation/run(duration:delay:curve:_:onEnd:)`` | 690 |
| ``Phone``, to send and receive | 900 |
| ``MenuLayer`` | 2,450 |
| `String` | 10,500 |

## Save memory

- Use ``FixedString`` in place of `String`. See <doc:WritingText>.
- A ``TextLayer`` that only shows literals, `setText("Steps")`, needs no memory
  for its text. For other text, give a `capacity` that fits it.
- Open ``Phone`` with the sizes your messages need. That memory is taken all the
  time.
- Work out positions from ``Platform/screenWidth`` and ``Platform/screenHeight``
  in place of `window.bounds`. The build then knows them, and puts in the results
  rather than the code.
- A ``VectorImage`` is often much smaller than a ``Bitmap``.

## Save battery

- Use ``Clock/everyMinute(_:)``, unless the app shows seconds. A ``Timer`` that
  repeats every second costs as much as a clock that does.
- When anything in a window changes, the watch draws all of the window again.
  Setting the text that a ``TextLayer`` already shows does not count as a change.
- Ask the phone for something new at most every half hour.
