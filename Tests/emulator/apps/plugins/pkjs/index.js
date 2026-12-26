// The emulator's weather plugin has sample weather. This is the code of the
// article TalkingToThePhone.md.
Pebble.addEventListener('ready', function () {
  Pebble.subscribeToSource({
    category: 'weather',
    item: 'location',
    properties: ['temperature', 'condition_code'],
    onData: function (update) {
      var here = update.instances[0];
      var temperature = here && here.properties.temperature;
      var code = here && here.properties.condition_code;
      if (!temperature || !temperature.numericValue || !code || !code.longText) return;
      var degrees = temperature.numericValue.value;
      if (temperature.numericValue.unit === '°F') degrees = (degrees - 32) * 5 / 9;
      Pebble.sendAppMessage({Celsius: Math.round(degrees), Condition: code.longText.text});
    },
    onError: function (error) {
      console.log('No weather: ' + error.code);
    }
  });
});
