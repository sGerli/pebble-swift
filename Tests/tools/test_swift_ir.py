import subprocess
from pathlib import Path

import pytest
from conftest import SWIFTC

from swift_ir import names_for_c, with_separate_strings, with_weak_stubs, without_atomics

# Runs on this computer: the changes are the same for every target.
PROGRAM = """
#include <stdio.h>
struct { int before, value; } shared = {0, 5};
int main(void) {
  int *value = &shared.value, expected = 7, seen;
  seen = __atomic_fetch_add(value, 3, __ATOMIC_RELAXED);
  printf("%d %d\\n", seen, *value);
  seen = __atomic_fetch_sub(&shared.value, 1, __ATOMIC_ACQ_REL);
  printf("%d %d\\n", seen, *value);
  _Bool same = __atomic_compare_exchange_n(value, &expected, 9, 0, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE);
  printf("%d %d %d\\n", same, expected, *value);
  same = __atomic_compare_exchange_n(value, &expected, 1, 0, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE);
  printf("%d %d %d\\n", same, expected, *value);
  __atomic_store_n(value, 4, __ATOMIC_RELEASE);
  __atomic_thread_fence(__ATOMIC_SEQ_CST);
  printf("%d\\n", __atomic_load_n(value, __ATOMIC_ACQUIRE));
}
"""


def run(*args):
    return subprocess.run([str(a) for a in args], check=True, capture_output=True, text=True).stdout


@pytest.mark.parametrize("level", ["-O0", "-O1"])
def test_plain_code_does_the_same(tmp_path, level):
    clang = Path(SWIFTC).resolve().with_name("clang")
    source, code, program = tmp_path / "a.c", tmp_path / "a.ll", tmp_path / "a"
    source.write_text(PROGRAM)
    run(clang, level, "-S", "-emit-llvm", source, "-o", code)
    before = code.read_text()
    for operation in ("atomicrmw add", "atomicrmw sub", "cmpxchg", "load atomic", "store atomic", "fence"):
        assert operation in before
    after = without_atomics(before)
    for operation in ("atomicrmw", "cmpxchg", " atomic ", "fence "):
        assert operation not in after
    code.write_text(after)
    run(clang, "-Wno-override-module", code, "-o", program)
    assert run(program) == "5 8\n8 7\n1 7 9\n0 9 9\n4\n"


def test_pointer_with_commas():
    line = '  %3 = atomicrmw add ptr getelementptr inbounds (i8, ptr @"a", i32 4), i32 1 monotonic, align 4\n'
    assert without_atomics(line) == (
        '  %3 = load i32, ptr getelementptr inbounds (i8, ptr @"a", i32 4), align 4\n'
        "  %plain.3 = add i32 %3, 1\n"
        '  store i32 %plain.3, ptr getelementptr inbounds (i8, ptr @"a", i32 4), align 4\n'
    )


def test_unknown_operations_stay():
    line = "  %3 = atomicrmw umax ptr %1, i32 1 monotonic, align 4\n"
    assert without_atomics(line) == line


def test_strings_get_sections():
    line = '@".str" = private unnamed_addr constant [2 x i8] c"a\\00"'
    assert with_separate_strings(line) == '@".str" = private constant [2 x i8] c"a\\00"'


def test_stubs_give_way():
    line = '@"$e1A1BC1fyyF" = alias void (), ptr @_swift_dead_method_stub'
    assert with_weak_stubs(line) == '@"$e1A1BC1fyyF" = weak alias void (), ptr @_swift_dead_method_stub'
    other = '@"$e1A1BC1fyyF" = alias void (), ptr @"$e1A1BC1gyyF"'
    assert with_weak_stubs(other) == other


def test_names_for_c():
    code = """
define protected i32 @from_swift(i32 %0) local_unnamed_addr #0 {
define hidden void @"$e1A1fyyF"() #0 {
define linkonce_odr hidden void @swift_release(ptr %0) #0 {
define protected swiftcc void @"$e1A1gyyF"() #0 {
define internal void @only_here() #0 {
define hidden range(i32 -5, 6) i32 @not_public(i32 %0) local_unnamed_addr #0 {
define hidden swiftcc void @"$e1A1hyyF"() #0 {
declare void @from_c()
@variable = protected local_unnamed_addr global i32 5, align 4
@hidden_one = hidden constant i32 5, align 4
@.str = private constant [2 x i8] c"a\\00"
@only_here_too = internal global i32 0
@runtime = weak_odr protected global i32 0
@in_c = external global i32
"""
    assert names_for_c(code) == ["from_swift", "not_public", "variable", "hidden_one"]
