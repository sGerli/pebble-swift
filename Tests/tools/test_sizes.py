import re
import subprocess

from conftest import ROOT, arm, built

BUILDER = """import Pebble

@main struct Demo: PebbleApp {
  func launch() {
    let window = Window()
    let text = TextLayer(frame: window.bounds)
    window.add(text)
    text.setText { $0.append(1) }
    window.push()
  }
}
"""


def elf(path, platform="emery"):
    return str(path / f"build/{platform}/pebble-app.elf")


def test_sizes(project):
    path = project()
    built(path)
    out = subprocess.run([arm("size"), elf(path)], check=True, capture_output=True, text=True).stdout
    # text, data and bss: all of it is loaded to memory.
    assert int(out.splitlines()[1].split()[3]) <= 3584


def test_no_atomics(project):
    """There is one thread. See Tools/swift_ir.py."""
    path = project()
    built(path)
    code = subprocess.run([arm("objdump"), "-d", elf(path)], check=True, capture_output=True, text=True).stdout
    assert "swift_release" in code
    assert not re.search(r"\t(ldrex|strex|dmb)", code)


def test_memory_covers_got(project):
    """Else older watches give the end of the app's data to its heap. An address
    that the code uses more than once is in `.got`."""
    fonts = ", ".join(f"Font.{name}.raw" for name in ("gothic14", "gothic18", "gothic24", "gothic28"))
    path = project(f"import Pebble\n\n@main struct Demo: PebbleApp {{\n  func launch() {{ _ = ({fonts}) }}\n}}\n", ("aplite",))
    built(path)
    command = [arm("readelf"), "-SW", elf(path, "aplite")]
    out = subprocess.run(command, check=True, capture_output=True, text=True).stdout
    names = re.findall(r"^ *\[ *\d+\] (\.\S+)", out, re.M)
    assert names.index(".got") < names.index(".bss")


def test_text_builder_avoids_string(project):
    path = project(BUILDER)
    built(path)
    symbols = subprocess.run([arm("nm"), elf(path)], check=True, capture_output=True, text=True).stdout
    assert "text_layer_set_text" in symbols
    assert "_StringGuts" not in symbols


def test_interpolation_avoids_string(project):
    path = project(BUILDER.replace("{ $0.append(1) }", '("n = \\(window.bounds.size.w == 0 ? 0 : 7)")'))
    assert "\\(" in (path / "src/swift/App.swift").read_text()
    built(path)
    symbols = subprocess.run([arm("nm"), elf(path)], check=True, capture_output=True, text=True).stdout
    assert "_StringGuts" not in symbols


def test_print_avoids_string(project):
    prints = 'print("plain"); print(window.bounds.size.w); print("n = \\(window.bounds.size.w == 0 ? 0 : 7)")'
    path = project(BUILDER.replace("text.setText { $0.append(1) }", prints))
    built(path)
    symbols = subprocess.run([arm("nm"), elf(path)], check=True, capture_output=True, text=True).stdout
    assert "putchar" in symbols
    assert "_StringGuts" not in symbols


def test_unused_classes_are_left_out(project):
    path = project(BUILDER)
    built(path)
    with open(elf(path), "rb") as f:
        data = f.read()
    assert b"BitmapLayer" not in data
    assert b"RESOURCE_ID_GOTHIC_24\0" in data
    assert b"RESOURCE_ID_GOTHIC_14\0" not in data


def test_unused_methods_are_left_out(project):
    """Also those of a class that the app does use."""
    path = project(BUILDER)
    built(path)
    symbols = subprocess.run([arm("nm"), elf(path)], check=True, capture_output=True, text=True).stdout
    assert "Pebble5Layer" in symbols
    assert "removeFromParent" not in symbols


def test_launch_gives_its_stack_back(project):
    """In main, its text would stay on the stack for as long as the app runs."""
    path = project(BUILDER.replace("window.push()", 'print("\\(window.bounds.size.w) wide")'))
    built(path)
    code = subprocess.run([arm("objdump"), "-d", elf(path)], check=True, capture_output=True, text=True).stdout
    main = code.partition(" <main>:")[2].partition("\n\n")[0]
    assert main
    assert sum(map(int, re.findall(r"\tsubw?\t(?:sp, )?sp, #(\d+)", main))) <= 64


def test_readme_example_builds(project):
    example = re.search(r"```swift\n(.*?)```", (ROOT / "README.md").read_text(), re.S)[1]
    assert "@main" in example
    built(project(example))
