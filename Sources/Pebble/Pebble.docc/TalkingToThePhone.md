# Talking to the Phone

Exchange messages with the JavaScript that runs on the phone.

## Overview

A watch gets the weather, or anything else from the internet, through
`src/pkjs/index.js`, which runs in the Pebble app on the phone. List the names of
the values you exchange in `package.json`:

```json
"messageKeys": ["Request", "Temperature", "Place"]
```

Each is a `MESSAGE_KEY_` constant in Swift after the next build. Open ``Phone``
once, at launch:

```swift
Phone.open { message in
  guard let degrees = message.int(MESSAGE_KEY_Temperature) else { return }
  let place: FixedString<32>? = message.fixedString(MESSAGE_KEY_Place)
  label.setText("\(degrees)° \(place ?? "")")
}
```

and send what the phone should know, such as every half hour:

```swift
Phone.send { $0.set(MESSAGE_KEY_Request, 1) } onResult: { succeeded in
  if !succeeded { label.setText("No phone") }
}
```

In JavaScript, the names are those of `package.json`. Wait for `ready` before
sending:

```javascript
Pebble.addEventListener('ready', function () {
  Pebble.sendAppMessage({Temperature: 21, Place: 'Lima'});
});
Pebble.addEventListener('appmessage', function (event) {
  if (event.payload.Request) { /* fetch, then send */ }
});
```

## Choose the sizes

``Phone/open(inbox:outbox:onReceive:)`` takes memory for the largest message each
way, 256 and 128 bytes unless you say otherwise. Count 1 byte for a message, and
for each value 7 more than its own size: 4 for a number, or the bytes of a text
and 1.

A message that is too large does not arrive. The log then shows `message lost:`
or `message not sent:` with an
[`AppMessageResult`](https://developer.repebble.com/docs/c/Foundation/AppMessage/#AppMessageResult).

Only one message can be on its way to the phone. To send several, send the next
one in `onResult`.
