"""Compiles Embedded Swift in a Pebble project's wscript.

    ctx.load('pebble_swift', tooldir=[...])     in configure() and build()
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

import swift_ir  # noqa: E402
import swift_object  # noqa: E402

MINIMUM = (6, 4)
# Swift has no library for the SDK's armv7m; -target-cpu keeps the code to it.
TARGET = "armv7em-none-none-eabi"
SWIFT_FLAGS = [
    "-enable-experimental-feature", "Embedded",
    "-target", TARGET,
    "-wmo", "-Osize", "-parse-as-library",
    "-Xfrontend", "-target-cpu", "-Xfrontend", "cortex-m3",
    "-Xfrontend", "-disable-stack-protector",
    # Copies of small functions in place of calls to them add up.
    "-Xllvm", "-inline-threshold=0",
]  # fmt: skip
# swiftc puts all data in one section, so an app that uses one class would get
# the code of every class in the package. Its clang can give each its own.
CLANG_FLAGS = [
    "--target=" + TARGET, "-mcpu=cortex-m3", "-mfloat-abi=soft", "-fPIC", "-Oz",
    "-ffunction-sections", "-fdata-sections", "-mno-global-merge",
    "-Wno-override-module", "-flto",
]  # fmt: skip
# Links the package and the app into one object file, knowing all that calls
# them: what nothing uses is left out, also from classes that an app does use.
LLD_FLAGS = [
    "-pie", "--entry=0", "--gc-sections", "--unresolved-symbols=ignore-all",
    "--lto-O2", "-plugin-opt=mcpu=cortex-m3",
    # Only functions that take less room than a call to them.
    "-mllvm", "-inline-threshold=-10",
    # What launch() keeps on the stack would stay there, in main, while the app
    # runs. Older watches have 2 KB of stack in all.
    "-mllvm", "-inline-max-stacksize=16",
]  # fmt: skip


def _output(command):
    try:
        return subprocess.run(command, capture_output=True, text=True, check=True).stdout
    except (OSError, subprocess.CalledProcessError):
        return None


def _lld(clang):
    return os.path.join(os.path.dirname(clang), "ld.lld")


def _check(swiftc):
    """Returns what is wrong with a compiler, or None, its version and clang."""
    text = _output([swiftc, "--version"])
    match = re.search(r"Swift version (\d+)\.(\d+)\S*", text or "")
    if not match:
        return f"{swiftc} was not found or does not run", None, None
    if (int(match[1]), int(match[2])) < MINIMUM:
        return f"{swiftc} is Swift {match[1]}.{match[2]}", None, None
    info = _output([swiftc, "-print-target-info"])
    try:
        resources = json.loads(info or "")["paths"]["runtimeResourcePath"]
    except (ValueError, KeyError):
        resources = ""
    library = os.path.join(resources, "embedded", "Swift.swiftmodule", TARGET + ".swiftmodule")
    clang = os.path.normpath(os.path.join(resources, "..", "..", "bin", "clang"))
    if not os.path.exists(library) or not os.path.exists(clang):
        return f"{swiftc} has no Embedded Swift for ARM, as the one in Xcode", None, None
    if not os.path.exists(_lld(clang)):
        return f"{swiftc} has no ld.lld next to its clang", None, None
    return None, match[0], clang


def configure(ctx):
    swiftc = ctx.environ.get("SWIFTC") or "swiftc"
    problem, version, clang = _check(swiftc)
    if problem:
        ctx.fatal(
            f"{problem}. Pebble apps in Swift need Swift 6.4 or newer from "
            "https://swift.org/install, on PATH or named by SWIFTC."
        )
    ctx.msg("Checking for Swift", version)
    # The platforms' environments were made before this one was loaded.
    for env in {id(e): e for e in [ctx.env, *ctx.all_envs.values()]}.values():
        env.SWIFTC = swiftc
        env.SWIFT_CLANG = clang
        env.SWIFT_VERSION = version


class swift(Task.Task):
    """The Pebble module, then the app that imports it."""

    color = "CYAN"
    vars = ["SWIFT_COMMANDS", "SWIFT_VERSION", "SWIFT_CLANG"]

    def run(self):
        # Clang does not notice new resource IDs and message keys in a header
        # it has already made a module of.
        shutil.rmtree(self.env.SWIFT_MODULE_CACHE, ignore_errors=True)
        output = self.outputs[0].abspath()
        if any(subprocess.run(command).returncode for command in self.env.SWIFT_COMMANDS):
            return 1
        if self.assemble(self.env.SWIFT_CODE, output):
            return 1
        try:
            swift_object.clean(output, self.env.SWIFT_OBJCOPY)
        except swift_object.UnsupportedRelocation as error:
            self.generator.bld.fatal(f"{self.outputs[0].name}: {error}")
        return 0

    def assemble(self, files, output):
        """Turns the LLVM code that swiftc wrote into one object file."""
        clang, link = self.env.SWIFT_CLANG, []
        for file in files:
            with open(file, encoding="utf-8", errors="surrogateescape") as f:
                code = swift_ir.rewrite(f.read())
            if file == files[-1]:
                code = swift_ir.with_bss(code)
                link += [f"--undefined={name}" for name in swift_ir.names_for_c(code)]
            with open(file, "w", encoding="utf-8", errors="surrogateescape") as f:
                f.write(code)
            if subprocess.run([clang, *CLANG_FLAGS, "-c", file, "-o", file + ".bc"]).returncode:
                return 1
            link.append(file + ".bc")
        # The program itself is of no use: the SDK links its own, with the C code.
        return subprocess.run(
            [_lld(clang), *LLD_FLAGS, *link, "--lto-obj-path=" + output, "-o", output + ".elf"]
        ).returncode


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


def _editor_platform(bld):
    platforms = bld.env.TARGET_PLATFORMS or bld.all_envs[""].TARGET_PLATFORMS
    return "emery" if "emery" in platforms else platforms[0]


def _write_compile_commands(bld, compiled):
    """For editors: how each file is compiled."""
    entries = [
        {"directory": bld.path.abspath(), "file": file.abspath(), "arguments": command}
        for command, files in compiled
        for file in files
    ]
    bld.path.get_bld().make_node("compile_commands.json").write(json.dumps(entries, indent=1))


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
    app_object = out.make_node("App.o")
    env.SWIFT_CODE = [out.make_node(name).abspath() for name in ("Pebble.ll", "App.ll")]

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
         "-emit-ir", *(n.abspath() for n in library), "-o", env.SWIFT_CODE[0]],
        [*compiler, "-module-name", "App",
         "-emit-ir", *(n.abspath() for n in app), "-o", env.SWIFT_CODE[1]],
    ]  # fmt: skip
    if env.PLATFORM_NAME == _editor_platform(bld):
        _write_compile_commands(bld, zip(env.SWIFT_COMMANDS, (library, app)))
    env.SWIFT_OBJCOPY = re.sub(r"gcc$", "objcopy", env.CC[0])

    inputs = [*app, *library, c_module.find_node("shim.h"), c_module.find_node("module.modulemap")]
    # A new version of the package may change only how things are compiled.
    tools = bld.root.find_node(TOOLS)
    inputs += [tools.find_node("pebble_swift.py"), tools.find_node("swift_object.py"), tools.find_node("swift_ir.py")]
    inputs += [
        get_node_from_abspath(bld, header)
        for header in (env.RESOURCE_ID_HEADER, env.MESSAGE_KEYS_HEADER)
    ]
    task = self.create_task("swift", inputs, [app_object])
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
