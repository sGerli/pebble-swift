# Emulator tests

    python Tests/emulator/run.py                       # everything
    python Tests/emulator/run.py text --platforms emery

Each folder in `apps/` is an app that checks itself. `run.py` builds it with
`Harness.swift`, runs it on emery, flint and gabbro, and reads its checks from
the log. What an app prints has to be what its `expected.txt` says, if it has
one. Logs and screenshots go to `out/`.

`selftest_*` have to fail, and only run when named: they show that the runner
notices.

The emulator's phone (`pypkjs`) needs IPv6. In a container without it, it stops
with `Address family not supported by protocol` and nothing installs. Turn IPv6
loopback on.
