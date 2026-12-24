"""Shared paths. Needs swiftc (or $SWIFTC) and an SDK installed by pebble-tool."""

import json
import os
import shutil
import subprocess
import sys
import uuid
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "Tools"), str(ROOT / "Tests")]

import sdk  # noqa: E402

SWIFTC = os.environ.get("SWIFTC") or shutil.which("swiftc")


SDK = sdk.find()
TOOLCHAIN = SDK / "toolchain/arm-none-eabi/bin"


def pytest_sessionstart(session):
    if not hasattr(session.config, "workerinput"):  # not in pytest-xdist's workers
        sdk.unpack_waf(SDK / "sdk-core/pebble/waf")


def arm(tool: str) -> str:
    return str(TOOLCHAIN / f"arm-none-eabi-{tool}")


def build(path, **env):
    return subprocess.run(
        ["pebble", "build"],
        cwd=path,
        env={**os.environ, "PEBBLE_SWIFT_PATH": str(ROOT), **env},
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )


def built(path, **env):
    result = build(path, **env)
    assert result.returncode == 0, result.stdout[-4000:]
    return result.stdout


@pytest.fixture
def project(tmp_path):
    """Copies the template, with another app or other platforms if given."""

    def make(source=None, platforms=("emery",), name="demo") -> Path:
        path = tmp_path / name
        shutil.copytree(ROOT / "Template", path, ignore=shutil.ignore_patterns("build", ".build", ".lock*"))
        package = json.loads((path / "package.json").read_text())
        package["pebble"]["uuid"] = str(uuid.uuid4())
        package["pebble"]["targetPlatforms"] = list(platforms)
        (path / "package.json").write_text(json.dumps(package))
        if source is not None:
            (path / "src/swift/App.swift").write_text(source)
        return path

    return make
