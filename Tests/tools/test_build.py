import hashlib
import json
import os
import shutil
import struct
import subprocess
import zipfile
import zlib

from conftest import ROOT, SDK, arm, build, built

ALL = ["aplite", "basalt", "chalk", "diorite", "emery", "flint", "gabbro"]

APP = """import Pebble

@main struct Demo: PebbleApp {
  func launch() {
    window_stack_push(window_create(), true)
  }
}
"""


def test_builds_for_every_platform(project):
    path = project(APP, ALL)
    built(path)
    names = zipfile.ZipFile(path / "build/demo.pbw").namelist()
    assert {f"{p}/pebble-app.bin" for p in ALL} <= set(names)


def test_template_builds(project):
    built(project())


def test_only_changes_recompile(project):
    path = project(APP)
    built(path)
    obj, app = path / "build/emery/App.o", path / "src/swift/App.swift"
    first = obj.stat().st_mtime_ns
    built(path)
    assert obj.stat().st_mtime_ns == first
    app.write_text(APP.replace("true", "false"))
    built(path)
    assert obj.stat().st_mtime_ns != first


def test_c_can_call_swift(project):
    path = project(APP + """
@c func from_swift(_ n: Int32) -> Int32 { n + 1 }
@c public func too(_ n: Int32) -> Int32 { n + 2 }
""")
    (path / "src/c").mkdir()
    (path / "src/c/a.c").write_text(
        "int from_swift(int n), too(int n);\n"
        "__attribute__((constructor)) void from_c(void) { from_swift(too(1)); }\n"
    )
    script = path / "wscript"
    before = script.read_text()
    script.write_text(before.replace("source=[]", "source=ctx.path.ant_glob('src/c/*.c')"))
    assert script.read_text() != before
    built(path)
    names = subprocess.run([arm("nm"), path / "build/emery/pebble-app.elf"], capture_output=True, text=True).stdout
    assert " from_c\n" in names and " from_swift\n" in names


def png(size):
    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    rows = b"".join(b"\0" + b"\0\0\0\xff" * size for _ in range(size))
    header = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")


def test_new_resource_id_is_visible(project):
    path = project(APP)
    built(path)
    (path / "resources").mkdir(exist_ok=True)
    (path / "resources/dot.png").write_bytes(png(16))
    package = json.loads((path / "package.json").read_text())
    package["pebble"]["resources"] = {"media": [{"type": "bitmap", "name": "DOT", "file": "dot.png"}]}
    (path / "package.json").write_text(json.dumps(package))
    use = "gbitmap_destroy(gbitmap_create_with_resource(UInt32(RESOURCE_ID_DOT)))"
    (path / "src/swift/App.swift").write_text(APP.replace("window_stack", f"{use}\n    window_stack"))
    built(path)


def test_platform_conditions(project):
    source = APP + '#if PBL_ROUND\n#error("is round")\n#endif\n'
    built(project(source, name="rect"))
    result = build(project(source, ["gabbro"], name="round"))
    assert result.returncode != 0 and "is round" in result.stdout


def test_path_with_space(project):
    path = project(APP, name="my face")
    built(path)
    assert (path / "build/my face.pbw").exists()


def refused(result):
    assert result.returncode != 0
    assert "Swift 6.4" in result.stdout and "swift.org" in result.stdout
    assert "Traceback" not in result.stdout


def test_missing_swiftc(project):
    refused(build(project(APP), SWIFTC="/nonexistent/swiftc"))


def test_old_swiftc(project, tmp_path):
    old = tmp_path / "swiftc"
    old.write_text("#!/bin/sh\necho 'Swift version 6.3.1 (swift-6.3.1-RELEASE)'\n")
    old.chmod(0o755)
    refused(build(project(APP), SWIFTC=str(old)))


def test_swiftc_without_embedded_arm(project, tmp_path):
    # Xcode's own toolchain, for one
    other = tmp_path / "swiftc"
    other.write_text(
        "#!/bin/sh\ncase \"$1\" in --version) echo 'Swift version 6.4.4';;"
        f" *) echo '{{\"paths\": {{\"runtimeResourcePath\": \"{tmp_path}\"}}}}';; esac\n"
    )
    other.chmod(0o755)
    refused(build(project(APP), SWIFTC=str(other)))


def test_swiftc_without_lld(project, tmp_path):
    swiftc, resources = tmp_path / "usr/bin/swiftc", tmp_path / "usr/lib/swift"
    library = resources / "embedded/Swift.swiftmodule/armv7em-none-none-eabi.swiftmodule"
    for file in (swiftc.with_name("clang"), library):
        file.parent.mkdir(parents=True)
        file.touch()
    swiftc.write_text(
        "#!/bin/sh\ncase \"$1\" in --version) echo 'Swift version 6.4.4';;"
        f" *) echo '{{\"paths\": {{\"runtimeResourcePath\": \"{resources}\"}}}}';; esac\n"
    )
    swiftc.chmod(0o755)
    result = build(project(APP), SWIFTC=str(swiftc))
    refused(result)
    assert "ld.lld" in result.stdout


def test_swift_error_shows_file_and_line(project):
    result = build(project(APP.replace("@main", "let x: Int = true\n@main")))
    assert result.returncode != 0
    assert "src/swift/App.swift:3" in result.stdout


def fingerprint():
    digest = hashlib.sha256()
    for folder, dirs, files in os.walk(SDK / "sdk-core"):
        dirs[:] = sorted(d for d in dirs if d != "__pycache__" and not d.startswith(".waf3-"))
        for name in sorted(files):
            path = os.path.join(folder, name)
            digest.update(path.encode())
            with open(path, "rb") as f:
                digest.update(hashlib.file_digest(f, "sha256").digest())
    return digest.hexdigest()


def test_sdk_untouched(project):
    before = fingerprint()
    built(project(APP))
    assert fingerprint() == before


def test_new_build_tool_recompiles(project, tmp_path):
    """An app has to get a fix in a new version's tools without `pebble clean`."""
    package = tmp_path / "package"
    for name in ("Sources", "Tools"):
        shutil.copytree(ROOT / name, package / name, ignore=shutil.ignore_patterns("__pycache__"))
    path = project(APP)
    obj = path / "build/emery/App.o"
    built(path, PEBBLE_SWIFT_PATH=str(package))
    for name in ("pebble_swift.py", "swift_object.py", "swift_ir.py"):
        before = obj.stat().st_mtime_ns
        with open(package / "Tools" / name, "a") as f:
            f.write("# changed\n")
        built(path, PEBBLE_SWIFT_PATH=str(package))
        assert obj.stat().st_mtime_ns != before, name
