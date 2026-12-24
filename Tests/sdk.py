"""The installed Pebble SDK, for both kinds of tests."""

import subprocess
import sys
from pathlib import Path


def find():
    for base in (
        Path.home() / ".local/share/pebble-sdk",
        Path.home() / "Library/Application Support/Pebble SDK",
    ):
        sdk = base / "SDKs/current"
        if sdk.exists():
            return sdk.resolve()
    sys.exit("No Pebble SDK found: run `pebble sdk install latest`")


def unpack_waf(waf):
    """waf unpacks itself the first time it runs. Builds that start together
    on a new SDK get in each other's way, so do that before them."""
    subprocess.run([sys.executable, str(waf), "--version"], cwd=waf.parent, check=True, capture_output=True)
