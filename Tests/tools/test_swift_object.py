import re
import struct
import subprocess

import pytest
from conftest import SWIFTC, arm

from swift_object import UnsupportedRelocation, clean

NM_LINE = re.compile(r"([0-9a-f]{8}| {8}) [A-Za-z] \S+")

SWIFT = """
@_extern(c, "sink") func sink(_ s: UnsafePointer<CChar>)
class Base { func f() -> Int { 1 } }
final class Derived: Base { override func f() -> Int { 2 } }
@c public func entry(_ flag: Bool) -> Int {
  sink("Hello\\nWorld é")
  let b: Base = flag ? Base() : Derived()
  return b.f()
}
"""


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


@pytest.fixture
def swift_obj(tmp_path):
    src, obj = tmp_path / "a.swift", tmp_path / "a.o"
    src.write_text(SWIFT)
    run(
        SWIFTC, "-enable-experimental-feature", "Embedded",
        "-enable-experimental-feature", "Extern",
        "-target", "armv7em-none-none-eabi", "-wmo", "-Osize", "-parse-as-library",
        "-Xfrontend", "-function-sections", "-c", str(src), "-o", str(obj),
    )  # fmt: skip
    return str(obj)


def sections(path):
    """[(name, type, offset, size, link, info)]"""
    data = open(path, "rb").read()
    (shoff,) = struct.unpack_from("<I", data, 32)
    size, count, strndx = struct.unpack_from("<HHH", data, 46)
    raw = [struct.unpack_from("<10I", data, shoff + i * size) for i in range(count)]
    base = raw[strndx][4]

    def name(off):
        start = base + off
        return data[start : data.index(b"\0", start)].decode()

    return data, [(name(s[0]), s[1], s[4], s[5], s[6], s[7]) for s in raw]


def relocations(path):
    data, secs = sections(path)
    found = {}
    for name, kind, off, size, _, _ in secs:
        if kind == 9 and not name.startswith(".rel.ARM.exidx"):
            entries = [struct.unpack_from("<II", data, off + i) for i in range(0, size, 8)]
            found[name] = [(where, info & 0xFF) for where, info in entries]
    return found


def test_literal_text_leaves_one_line_per_symbol(swift_obj):
    before = run(arm("nm"), swift_obj)
    assert not all(NM_LINE.fullmatch(line) for line in before.splitlines()), "not a repro"
    clean(swift_obj, arm("objcopy"))
    out = run(arm("nm"), swift_obj)
    assert all(NM_LINE.fullmatch(line) for line in out.splitlines())
    assert out.isascii()


def test_unplaced_sections_removed(swift_obj):
    clean(swift_obj, arm("objcopy"))
    names = [s[0] for s in sections(swift_obj)[1]]
    assert not [n for n in names if n.startswith((".ARM.exidx", ".rel.ARM.exidx"))]
    assert ".swift_modhash" not in names


def test_relocations_unchanged(swift_obj):
    before = relocations(swift_obj)
    clean(swift_obj, arm("objcopy"))
    assert before and relocations(swift_obj) == before


def test_absolute_movw_is_refused(tmp_path):
    src, obj = tmp_path / "m.c", tmp_path / "m.o"
    src.write_text("extern int target; int *f(void) { return &target; }")
    run(arm("gcc"), "-mcpu=cortex-m3", "-mthumb", "-mslow-flash-data", "-Os", "-c", str(src), "-o", str(obj))
    with pytest.raises(UnsupportedRelocation, match=r"R_ARM_THM_MOVW_ABS_NC.*target"):
        clean(str(obj), arm("objcopy"))


def test_unused_method_in_both_objects_links(tmp_path):
    """Swift gives each object its own stub for a class's unused method. The
    object that has the method, if one does, has to win."""
    stub = """
      .syntax unified; .thumb; .global method; .thumb_func
      .section .text._swift_dead_method_stub,"ax"
      method: udf #0
    """
    real = stub.replace("_swift_dead_method_stub", "method").replace("udf #0", "bx lr")
    objects = []
    for name, text in {"stub1": stub, "stub2": stub, "real": real}.items():
        (tmp_path / f"{name}.s").write_text(text)
        objects.append(str(tmp_path / f"{name}.o"))
        run(arm("gcc"), "-mcpu=cortex-m3", "-c", str(tmp_path / f"{name}.s"), "-o", objects[-1])
        clean(objects[-1], arm("objcopy"))
    out = str(tmp_path / "out.elf")
    run(arm("ld"), "-e", "method", *objects, "-o", out)
    assert "bx\tlr" in run(arm("objdump"), "-d", "--disassemble=method", out)
