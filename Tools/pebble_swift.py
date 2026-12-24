"""Compiles Embedded Swift in a Pebble project's wscript.

    ctx.load('pebble_swift', tooldir=...)     in configure() and build()
    ctx.pbl_build(source=[], use=ctx.pebble_swift(sources), ...)
"""

import json
import os
import re
import shutil
import subprocess
import sys

from waflib import Task, TaskGen
from waflib.Configure import conf

TOOLS = os.path.dirname(os.path.abspath(__file__))
PACKAGE = os.path.dirname(TOOLS)
if TOOLS not in sys.path:
    sys.path.insert(0, TOOLS)

import swift_object  # noqa: E402

MINIMUM = (6, 4)
# Swift has no library for the SDK's armv7m; -target-cpu keeps the code to it.
TARGET = "armv7em-none-none-eabi"
SWIFT_FLAGS = [
    "-enable-experimental-feature", "Embedded",
    "-target", TARGET,
    "-wmo", "-Osize", "-parse-as-library",
    "-Xfrontend", "-target-cpu", "-Xfrontend", "cortex-m3",
    "-Xfrontend", "-function-sections",
    "-Xfrontend", "-disable-stack-protector",
]  # fmt: skip


def _output(command):
    try:
        return subprocess.run(command, capture_output=True, text=True, check=True).stdout
    except (OSError, subprocess.CalledProcessError):
        return None


def _problem(swiftc):
    """What is wrong with a compiler, or None, and its version."""
    text = _output([swiftc, "--version"])
    match = re.search(r"Swift version (\d+)\.(\d+)\S*", text or "")
    if not match:
        return f"{swiftc} was not found or does not run", None
    if (int(match[1]), int(match[2])) < MINIMUM:
        return f"{swiftc} is Swift {match[1]}.{match[2]}", None
    info = _output([swiftc, "-print-target-info"])
    try:
        resources = json.loads(info or "")["paths"]["runtimeResourcePath"]
    except (ValueError, KeyError):
        resources = ""
    library = os.path.join(resources, "embedded", "Swift.swiftmodule", TARGET + ".swiftmodule")
    if not os.path.exists(library):
        return f"{swiftc} has no Embedded Swift for ARM, as the one in Xcode", None
    return None, match[0]


def configure(ctx):
    swiftc = ctx.environ.get("SWIFTC") or "swiftc"
    problem, version = _problem(swiftc)
    if problem:
        ctx.fatal(
            f"{problem}. Pebble apps in Swift need Swift 6.4 or newer from "
            "https://swift.org/install, on PATH or named by SWIFTC."
        )
    ctx.msg("Checking for Swift", version)
    # The platforms' environments were made before this one was loaded.
    for env in {id(e): e for e in [ctx.env, *ctx.all_envs.values()]}.values():
        env.SWIFTC = swiftc
        env.SWIFT_VERSION = version


class swift(Task.Task):
    """The Pebble module, then the app that imports it."""

    color = "CYAN"
    vars = ["SWIFT_COMMANDS", "SWIFT_VERSION"]

    def run(self):
        # Clang does not notice new resource IDs and message keys in a header
        # it has already made a module of.
        shutil.rmtree(self.env.SWIFT_MODULE_CACHE, ignore_errors=True)
        for command, output in zip(self.env.SWIFT_COMMANDS, self.outputs):
            if subprocess.run(command).returncode:
                return 1
            try:
                swift_object.clean(output.abspath(), self.env.SWIFT_OBJCOPY)
            except swift_object.UnsupportedRelocation as error:
                self.generator.bld.fatal(f"{output.name}: {error}")
        return 0


def _clang_flags(bld, env):
    """The flags the SDK compiles C with for this platform, as far as they
    decide what the headers mean."""
    from sdk_helpers import find_sdk_component

    binaries = os.path.dirname(env.CC[0])
    out = bld.path.get_bld()
    flags = [f for f in env.CFLAGS if f.startswith(("-m", "-D"))]
    flags += ["-fshort-enums", *(f"-D{d}" for d in env.DEFINES)]
    flags += ["-isystem", os.path.join(os.path.dirname(binaries), "arm-none-eabi", "include")]
    for folder in (
        find_sdk_component(bld, env, "include"),
        out.make_node("include"),
        out.make_node(env.BUILD_DIR),
    ):
        flags.append("-I" + folder.abspath())
    return flags


@TaskGen.feature("pebble_swift")
@TaskGen.before_method("process_source")
def make_swift_task(self):
    from sdk_helpers import get_node_from_abspath

    bld, env = self.bld, self.env.derive()
    app, self.source = self.to_nodes(self.source), []
    if not app:
        bld.fatal("pebble_swift() was given no Swift files")
    library = bld.root.find_node(PACKAGE).find_node("Sources/Pebble").ant_glob("**/*.swift")
    c_module = bld.root.find_node(PACKAGE).find_node("Sources/CPebble")
    out = bld.path.get_bld().make_node(env.BUILD_DIR)
    library_object, app_object = out.make_node("Pebble.o"), out.make_node("App.o")

    env.SWIFT_MODULE_CACHE = out.make_node("swift-module-cache").abspath()
    compiler = [env.SWIFTC, *SWIFT_FLAGS, "-module-cache-path", env.SWIFT_MODULE_CACHE]
    compiler += ["-I", c_module.abspath(), "-I", out.abspath()]
    for define in env.DEFINES:
        if "=" not in define:
            compiler.append("-D" + define)
    for flag in _clang_flags(bld, env):
        compiler += ["-Xcc", flag]

    module = out.make_node("Pebble.swiftmodule").abspath()
    env.SWIFT_COMMANDS = [
        [*compiler, "-module-name", "Pebble", "-emit-module", "-emit-module-path", module,
         "-c", *(n.abspath() for n in library), "-o", library_object.abspath()],
        [*compiler, "-module-name", "App",
         "-c", *(n.abspath() for n in app), "-o", app_object.abspath()],
    ]  # fmt: skip
    env.SWIFT_OBJCOPY = re.sub(r"gcc$", "objcopy", env.CC[0])

    inputs = [*app, *library, c_module.find_node("shim.h"), c_module.find_node("module.modulemap")]
    inputs += [
        get_node_from_abspath(bld, header)
        for header in (env.RESOURCE_ID_HEADER, env.MESSAGE_KEYS_HEADER)
    ]
    task = self.create_task("swift", inputs, [library_object, app_object])
    task.env = env
    # What `use` links into the program.
    self.compiled_tasks = [task]


@conf
def pebble_swift(ctx, source):
    """Compiles an app's Swift for the current platform. Returns the name to
    give to pbl_build() as `use`."""
    name = "swift_" + ctx.env.PLATFORM_NAME
    ctx(features="pebble_swift", source=source, name=name)
    return name
