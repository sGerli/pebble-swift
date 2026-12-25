#!/usr/bin/env python3
"""Runs the apps in apps/ in the Pebble emulators and reads their checks from
the log. Each app calls check() and, at the end, done(); see Harness.swift."""

import argparse
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "Tests"))

import sdk  # noqa: E402

APPS = HERE / "apps"
OUT = HERE / "out"
PLATFORMS = ["emery", "flint", "gabbro"]
TIMEOUT = 30
LINE = re.compile(r"> (PASS|FAIL|WANT|DONE)\s*(.*)")
ENV = {**os.environ, "PEBBLE_SWIFT_PATH": str(ROOT), "PYTHONUNBUFFERED": "1"}
ENV.setdefault("SDL_VIDEODRIVER", "dummy")


def make_project(app, platforms):
    """A project out of the template, the harness and the app. Files in the
    app's resources/ become bitmaps named after them, or raw resources if they
    are .pdc files. Its pkjs/ runs on the phone. What its pebble.json has goes into
    the "pebble" part of package.json."""
    path = OUT / "build" / app
    shutil.rmtree(path, ignore_errors=True)
    shutil.copytree(ROOT / "Template", path, ignore=shutil.ignore_patterns("build", ".build", ".lock*"))
    shutil.rmtree(path / "src/swift")
    other = shutil.ignore_patterns("resources", "pkjs", "expected.txt", "pebble.json")
    shutil.copytree(APPS / app, path / "src/swift", ignore=other)
    if (APPS / app / "pkjs").is_dir():
        shutil.copytree(APPS / app / "pkjs", path / "src/pkjs")
    shutil.copy(HERE / "Harness.swift", path / "src/swift")
    media = []
    if (APPS / app / "resources").is_dir():
        shutil.copytree(APPS / app / "resources", path / "resources")
        for file in sorted((path / "resources").iterdir()):
            kind = "raw" if file.suffix == ".pdc" else "bitmap"
            media.append({"type": kind, "name": file.stem.upper(), "file": file.name})
    package = json.loads((path / "package.json").read_text())
    package["name"] = app.replace("_", "-")
    package["pebble"].update(
        displayName=app,
        uuid=str(uuid.uuid5(uuid.NAMESPACE_URL, "pebble-swift/" + app)),
        targetPlatforms=platforms,
        watchapp={"watchface": False},
        resources={"media": media},
    )
    if (APPS / app / "pebble.json").exists():
        package["pebble"].update(json.loads((APPS / app / "pebble.json").read_text()))
    (path / "package.json").write_text(json.dumps(package, indent=2))
    return path


def build(app, platforms):
    path = make_project(app, platforms)
    result = subprocess.run(
        ["pebble", "build"], cwd=path, env=ENV, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT
    )
    return path if result.returncode == 0 else None, result.stdout


class Emulator:
    """One platform's emulator. pebble-tool finds its emulators through the
    temporary folder, so with one of our own we neither use nor stop others."""

    def __init__(self, platform):
        self.platform = platform
        self.temp = tempfile.mkdtemp(prefix=f"pebble-{platform}-")
        self.env = {**ENV, "TMPDIR": self.temp}

    def pebble(self, *args, **kwargs):
        return subprocess.run(
            ["pebble", *args, "--emulator", self.platform],
            env=self.env, capture_output=True, text=True, **kwargs,
        )  # fmt: skip

    def run(self, app, project):
        """Returns what went wrong, or None, and the log."""
        for attempt in range(2):
            problem, log = self._run_once(app, project)
            if not (problem == "did not finish" and "Connection refused" in log):
                break
        return problem, log

    def _run_once(self, app, project):
        process = subprocess.Popen(
            ["pebble", "install", "--emulator", self.platform, "--logs"],
            cwd=project, env=self.env, text=True, errors="replace",
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True,
        )  # fmt: skip
        timer = threading.Timer(TIMEOUT, process.kill)
        timer.start()
        log, failed, passed, problem = [], [], 0, "did not finish"
        try:
            for line in process.stdout:
                log.append(line)
                if "App fault!" in line:
                    problem = "crashed"
                    break
                match = LINE.search(line)
                if not match:
                    continue
                kind, name = match[1], match[2].strip()
                if kind == "PASS":
                    passed += 1
                elif kind == "FAIL":
                    failed.append(name)
                elif kind == "WANT" and name.startswith("emu-"):
                    self.pebble(*name.split(), timeout=TIMEOUT)
                elif kind == "WANT":
                    duration = "1000" if name.startswith("long ") else "100"
                    button = name.removeprefix("long ")
                    self.pebble("emu-button", "click", button, "--duration", duration, timeout=TIMEOUT)
                else:
                    problem = None if passed or failed else "checked nothing"
                    break
            self._screenshot(app)
        finally:
            timer.cancel()
            process.kill()
            process.wait()
        expected = APPS / app / "expected.txt"
        if not problem and expected.exists():
            printed = [line.rstrip("\n").partition("print:0> ")[2] for line in log if "print:0>" in line]
            if printed != expected.read_text().splitlines():
                problem = f"printed {printed}"
        if failed:
            problem = "failed: " + ", ".join(failed)
        return problem, "".join(log)

    def _screenshot(self, app):
        try:
            self.pebble("screenshot", "--no-open", str(OUT / f"{app}-{self.platform}.png"), timeout=10)
        except subprocess.TimeoutExpired:
            pass

    def stop(self):
        try:
            info = json.loads(Path(self.temp, "pb-emulator.json").read_text())
        except OSError:
            info = {}
        for version in info.get(self.platform, {}).values():
            for process in version.values():
                if isinstance(process, dict) and process.get("pid"):
                    try:
                        os.kill(process["pid"], signal.SIGTERM)
                    except ProcessLookupError:
                        pass
        time.sleep(0.5)
        shutil.rmtree(self.temp, ignore_errors=True)


def main():
    known = sorted(p.name for p in APPS.iterdir() if p.is_dir())
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apps", nargs="*", metavar="app", help="default: all but selftest_*")
    parser.add_argument("--platforms", default=",".join(PLATFORMS))
    args = parser.parse_args()
    apps = args.apps or [a for a in known if not a.startswith("selftest_")]
    platforms = args.platforms.split(",")
    if unknown := set(apps) - set(known):
        parser.error(f"no such app: {', '.join(sorted(unknown))}")

    OUT.mkdir(exist_ok=True)
    sdk.prepare()
    problems = 0
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        builds = dict(zip(apps, pool.map(lambda a: build(a, platforms), apps)))
    for app, (project, log) in builds.items():
        if not project:
            problems += 1
            print(f"FAILED {app}: does not build\n{log}")

    output = threading.Lock()

    def run_platform(platform):
        emulator, bad = Emulator(platform), 0
        try:
            for app, (project, _) in builds.items():
                if not project:
                    continue
                problem, log = emulator.run(app, project)
                (OUT / f"{app}-{platform}.log").write_text(log)
                with output:
                    print(f"{'FAILED' if problem else 'ok    '} {app} on {platform}" + (f": {problem}" if problem else ""))
                    if problem:
                        print(log[-3000:])
                    sys.stdout.flush()
                bad += bool(problem)
        finally:
            emulator.stop()
        return bad

    with ThreadPoolExecutor(len(platforms)) as pool:
        problems += sum(pool.map(run_platform, platforms))
    print(f"{problems} problems" if problems else "all passed")
    return bool(problems)


if __name__ == "__main__":
    sys.exit(main())
