"""The installed Pebble SDK, for both kinds of tests."""

import subprocess
import sys
import tempfile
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


def prepare():
    """waf unpacks itself and `pebble` makes its folders the first time they
    run. Builds that start together on a new machine get in each other's way,
    so have both done before them."""
    unpack_waf(find() / "sdk-core/pebble/waf")
    with tempfile.TemporaryDirectory() as empty:
        # Fails for want of a project, after making the folders. On a new
        # machine the first run can also fail while making them, before it links
        # /var/tmp/pebble-sdk. The second one gets there.
        for _ in range(2):
            subprocess.run(["pebble", "build"], cwd=empty, capture_output=True)


def unpack_waf(waf):
    subprocess.run([sys.executable, str(waf), "--version"], cwd=waf.parent, check=True, capture_output=True)
