# Emulator tests

    python Tests/emulator/run.py                       # everything
    python Tests/emulator/run.py text --platforms emery

Each folder in `apps/` is an app that checks itself. `run.py` builds it with
`Harness.swift`, runs it on emery, flint and gabbro, and reads its checks from
the log. What an app prints has to be what its `expected.txt` says, if it has
one. Logs and screenshots go to `out/`.

An app can also have `resources/`, a `pkjs/` folder that runs on the phone, and a
`pebble.json` with more for the `"pebble"` part of its `package.json`. It asks
the runner to press a button with `wantClick("up")`, and to run any other `pebble`
command with `want("emu-tap")`.

`selftest_*` have to fail, and only run when named: they show that the runner
notices.

The emulator's phone (`pypkjs`) needs IPv6. In a container without it, it stops
with `Address family not supported by protocol` and nothing installs. Turn IPv6
loopback on.
