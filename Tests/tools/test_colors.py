from conftest import ROOT, SDK

import gen_colors


def test_committed_colors_match_the_sdk():
    header = SDK / "sdk-core/pebble/emery/include/gcolor_definitions.h"
    text = gen_colors.generate(header.read_text())
    assert text.count("static var") == 65
    assert (ROOT / "Sources/Pebble/Colors.swift").read_text() == text
