"""Builds the documentation website: python Tools/build_docs.py [folder]

Needs swiftc (or $SWIFTC) and an SDK installed by pebble-tool. SwiftPM and
Xcode cannot build it: the package only compiles against the Pebble SDK.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "Tests"))

import sdk  # noqa: E402

CATALOG = ROOT / "Sources/Pebble/Pebble.docc"
REPOSITORY = "https://github.com/sGerli/pebble-swift"
# GitHub Pages serves the site from a folder with the repository's name.
BASE_PATH = "pebble-swift"
# From the SDK, but part of this package's own API.
SDK_SYMBOLS = {
    "AnimationCurve", "BatteryChargeState",
    "GTextAlignment", "GTextAlignmentLeft", "GTextAlignmentCenter", "GTextAlignmentRight",
}  # fmt: skip

INDEX = f"""<!DOCTYPE html>
<meta charset="utf-8">
<title>Pebble</title>
<meta http-equiv="refresh" content="0; url=/{BASE_PATH}/documentation/pebble/">
<a href="/{BASE_PATH}/documentation/pebble/">Documentation</a>
"""


def compile_command(folder):
    """How the Pebble SDK's build compiles the package, from the template app."""
    sdk.prepare()
    app = folder / "app"
    shutil.copytree(ROOT / "Template", app, ignore=shutil.ignore_patterns("build", ".build", ".lock*"))
    package = json.loads((app / "package.json").read_text())
    package["pebble"]["targetPlatforms"] = ["emery"]
    (app / "package.json").write_text(json.dumps(package))
    subprocess.run(["pebble", "build"], cwd=app, env={**os.environ, "PEBBLE_SWIFT_PATH": str(ROOT)}, check=True)
    commands = json.loads((app / "build/compile_commands.json").read_text())
    return next(c for c in commands if Path(c["file"]).parent == ROOT / "Sources/Pebble")


def is_ours(symbol):
    return "/Sources/Pebble/" in symbol.get("location", {}).get("uri", "")


def keep_own_symbols(path):
    """The module exports the whole SDK. Leaves that out, except for the types
    the package extends, and the functions only the Swift runtime calls."""
    graph = json.loads(path.read_text())
    documented = SDK_SYMBOLS | {s["pathComponents"][0] for s in graph["symbols"] if is_ours(s)}
    documented = {name for name in documented if not name.startswith("pebble")}
    graph["symbols"] = [s for s in graph["symbols"] if s["pathComponents"][0] in documented]
    kept = {s["identifier"]["precise"] for s in graph["symbols"]}
    graph["relationships"] = [r for r in graph["relationships"] if r["source"] in kept]
    path.write_text(json.dumps(graph))


def main(site):
    site.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        folder = Path(folder).resolve()
        command = compile_command(folder)
        graphs = folder / "graphs"
        graphs.mkdir()
        arguments = [*command["arguments"], "-emit-symbol-graph", "-emit-symbol-graph-dir", str(graphs)]
        arguments += ["-symbol-graph-minimum-access-level", "public", "-symbol-graph-skip-synthesized-members"]
        subprocess.run(arguments, cwd=command["directory"], check=True)
        keep_own_symbols(graphs / "Pebble.symbols.json")

        docc = Path(shutil.which(command["arguments"][0])).with_name("docc")
        subprocess.run(
            [docc, "convert", CATALOG, "--additional-symbol-graph-dir", graphs, "--output-dir", site,
             "--transform-for-static-hosting", "--hosting-base-path", BASE_PATH,
             "--fallback-default-module-kind", "Package",
             "--source-service", "github", "--source-service-base-url", f"{REPOSITORY}/blob/main",
             "--checkout-path", ROOT, "--warnings-as-errors"],
            check=True,
        )  # fmt: skip
    (site / "index.html").write_text(INDEX)


if __name__ == "__main__":
    main(Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "_site").resolve())
