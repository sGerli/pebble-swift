"""Prepares an object file from swiftc for the Pebble SDK's link and packaging."""

import struct
import subprocess

SHT_SYMTAB = 2
SHT_REL = 9
SHF_ALLOC = 2
STB_GLOBAL = 1
STB_WEAK = 2

# The watch moves an app by adding its load address to 32-bit words. It cannot
# move an address that is split over two instructions.
UNSUPPORTED = {
    43: "R_ARM_MOVW_ABS_NC",
    44: "R_ARM_MOVT_ABS",
    47: "R_ARM_THM_MOVW_ABS_NC",
    48: "R_ARM_THM_MOVT_ABS",
}

# The SDK's linker script has no place for these. Apps do not unwind.
UNPLACED = (".ARM.exidx*", ".rel.ARM.exidx*", ".swift_modhash")


class UnsupportedRelocation(Exception):
    pass


def _sections(data):
    if data[:6] != b"\x7fELF\x01\x01":
        raise ValueError("not a 32-bit little-endian ELF file")
    (offset,) = struct.unpack_from("<I", data, 32)
    size, count = struct.unpack_from("<HH", data, 46)
    # name, type, flags, addr, offset, size, link, info, align, entsize
    return [struct.unpack_from("<10I", data, offset + i * size) for i in range(count)]


def _symbol_name(data, sections, symtab, index):
    (name,) = struct.unpack_from("<I", data, symtab[4] + index * 16)
    start = sections[symtab[6]][4] + name
    return data[start : data.index(b"\0", start)].decode("utf-8", "replace")


def _check_relocations(data, sections):
    for section in sections:
        # Relocations of debug information are never loaded.
        if section[1] != SHT_REL or not sections[section[7]][2] & SHF_ALLOC:
            continue
        for offset in range(section[4], section[4] + section[5], 8):
            (info,) = struct.unpack_from("<I", data, offset + 4)
            kind = UNSUPPORTED.get(info & 0xFF)
            if kind:
                symbol = _symbol_name(data, sections, sections[section[6]], info >> 8)
                raise UnsupportedRelocation(
                    f"{kind} for {symbol}: the watch cannot relocate this address"
                )


def _rename_symbols(data, sections):
    """Swift names a string literal's symbol after its text. The SDK reads nm's
    output line by line, so a newline in a name breaks packaging."""
    for section in sections:
        if section[1] != SHT_SYMTAB:
            continue
        strings = sections[section[6]]
        for i in range(strings[4], strings[4] + strings[5]):
            if data[i] and not 33 <= data[i] <= 126:
                data[i] = ord("_")


def _weaken_dead_methods(data, sections):
    """Where a class's method is unused, Swift points it at a stub that stops the
    app. The app and the library may both do that for the same method, or only
    one of them: a weak symbol gives way to the other object's."""
    (names,) = struct.unpack_from("<H", data, 50)
    stubs = {
        i
        for i, section in enumerate(sections)
        if data.startswith(b".text._swift_dead_method_stub\0", sections[names][4] + section[0])
    }
    for section in sections:
        if section[1] != SHT_SYMTAB:
            continue
        for symbol in range(section[4], section[4] + section[5], 16):
            info, _, index = struct.unpack_from("<BBH", data, symbol + 12)
            if index in stubs and info >> 4 == STB_GLOBAL:
                data[symbol + 12] = STB_WEAK << 4 | info & 0xF


def clean(path, objcopy):
    with open(path, "rb") as f:
        data = bytearray(f.read())
    sections = _sections(data)
    _check_relocations(data, sections)
    _rename_symbols(data, sections)
    _weaken_dead_methods(data, sections)
    with open(path, "wb") as f:
        f.write(data)
    subprocess.run(
        [objcopy, *(f"--remove-section={name}" for name in UNPLACED), path], check=True
    )
