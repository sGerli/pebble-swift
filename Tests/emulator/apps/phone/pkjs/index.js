// Answers every message with what came.
Pebble.addEventListener('ready', function () {
  Pebble.sendAppMessage({Ready: 1});
});

Pebble.addEventListener('appmessage', function (event) {
  var got = event.payload;
  if (got.Large) {
    Pebble.sendAppMessage({Text: new Array(300).join('x')});
    return;
  }
  Pebble.sendAppMessage({
    Number: got.Number + 1,
    Negative: got.Negative - 1,
    Text: got.Text + '!',
    Flag: got.Flag,
    Bytes: [1, 2, 255]
  });
});
