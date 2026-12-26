"""Changes the LLVM code from swiftc, before it is made into an object file."""

import re

_ORDER = r"(?:unordered|monotonic|acquire|release|acq_rel|seq_cst)"
_ADD = re.compile(
    r"^  (%\S+) = atomicrmw (add|sub) ptr (.+?), (i\d+) ([^ ,\n]+) " + _ORDER + r"(, align \d+)", re.M
)
_EXCHANGE = re.compile(
    r"^  (%\S+) = cmpxchg (?:weak )?ptr (.+?), (i\d+) ([^,\n]+), i\d+ ([^ ,\n]+) "
    + _ORDER + " " + _ORDER + r"(, align \d+)", re.M,
)  # fmt: skip
_LOAD_STORE = re.compile(r"^(  (?:%\S+ = )?(?:load|store)) atomic (.*) " + _ORDER + r"(, align \d+)", re.M)


def _plain_add(match):
    result, operation, pointer, kind, value, align = match.groups()
    # A name, because LLVM wants its numbers to be in order.
    new = "%plain." + result[1:]
    return (
        f"  {result} = load {kind}, ptr {pointer}{align}\n"
        f"  {new} = {operation} {kind} {result}, {value}\n"
        f"  store {kind} {new}, ptr {pointer}{align}"
    )


def _plain_exchange(match):
    result, pointer, kind, expected, value, align = match.groups()
    name = "%plain." + result[1:]
    pair = f"{{ {kind}, i1 }}"
    return (
        f"  {name}.old = load {kind}, ptr {pointer}{align}\n"
        f"  {name}.same = icmp eq {kind} {name}.old, {expected}\n"
        f"  {name}.new = select i1 {name}.same, {kind} {value}, {kind} {name}.old\n"
        f"  store {kind} {name}.new, ptr {pointer}{align}\n"
        f"  {name}.pair = insertvalue {pair} poison, {kind} {name}.old, 0\n"
        f"  {result} = insertvalue {pair} {name}.pair, i1 {name}.same, 1"
    )


def without_atomics(code):
    """Swift counts references so that threads can share objects. An app has one
    thread, and interrupts never run its code, so ordinary loads and stores do.
    They are smaller and faster. What this does not know stays atomic, which is
    also right."""
    code = _ADD.sub(_plain_add, code)
    code = _EXCHANGE.sub(_plain_exchange, code)
    code = _LOAD_STORE.sub(r"\1 \2\3", code)
    return re.sub(r"^  fence .*\n", "", code, flags=re.M)


def with_separate_strings(code):
    """Strings marked `unnamed_addr` share a section, used or not."""
    return re.sub(r"^(@.* = private) unnamed_addr constant \[", r"\1 constant [", code, flags=re.M)


def with_bss(code):
    """The SDK counts an app's memory up to the end of `.bss`. In an app without
    one it leaves out the addresses in `.got` that come after `.data`, and older
    watches then give their memory to the heap. `R` keeps it in the app."""
    return code + (
        '\nmodule asm ".section .bss.pebble_swift,\\22awR\\22,%nobits"\n'
        'module asm ".balign 4"\nmodule asm ".space 4"\nmodule asm ".text"\n'
    )


def with_weak_stubs(code):
    """Where a class's method is unused, Swift points it at a stub that stops the
    app. The app and the package may both do that for the same method, or only
    one of them: a weak symbol gives way to the other's."""
    return re.sub(
        r"^(@.+? = )((?:\w+ )*?alias .*@_swift_dead_method_stub)$", r"\1weak \2", code, flags=re.M
    )


def names_for_c(code):
    """The names of functions and variables that C may use. Those that Swift
    code has for itself have a `$`. What is not public is `hidden`, but C in the
    same app can use it."""
    local = r"(?!(?:internal|private|linkonce|linkonce_odr|weak|weak_odr|available_externally|external) )"
    return re.findall(rf"^define {local}[^@]*@([A-Za-z_]\w*)\(", code, re.M) + re.findall(
        rf"^@([A-Za-z_]\w*) = {local}(?:\w+ )*(?:global|constant) ", code, re.M
    )


def rewrite(code):
    return with_weak_stubs(without_atomics(with_separate_strings(code)))
