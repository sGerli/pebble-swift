"""Shared paths. Needs swiftc (or $SWIFTC) and an SDK installed by pebble-tool."""

import os
import shutil
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "Tools"))

SWIFTC = os.environ.get("SWIFTC") or shutil.which("swiftc")


def sdk_root() -> Path:
    for base in (
        Path.home() / ".local/share/pebble-sdk",
        Path.home() / "Library/Application Support/Pebble SDK",
    ):
        sdk = base / "SDKs/current"
        if sdk.exists():
            return sdk.resolve()
    pytest.exit("No Pebble SDK found: run `pebble sdk install latest`", 2)


SDK = sdk_root()
TOOLCHAIN = SDK / "toolchain/arm-none-eabi/bin"


def arm(tool: str) -> str:
    return str(TOOLCHAIN / f"arm-none-eabi-{tool}")
