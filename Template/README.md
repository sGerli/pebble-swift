# My Pebble app

A Pebble app in Swift, made with
[pebble-swift](https://github.com/sGerli/pebble-swift).

    pebble build
    pebble install --emulator emery

- `src/swift/` is the app.
- `package.json` has its name, `uuid`, watches and resources. Give each app its
  own `uuid`: `uuidgen` makes one.
- `Package.swift` says which version of pebble-swift to use. After changing it,
  delete `.build` and build again.
