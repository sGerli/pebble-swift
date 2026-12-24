import json
import os
import shutil
import subprocess
import threading

import pytest
from conftest import ROOT, SWIFTC, built


def test_compile_commands(project):
    path = project(platforms=("flint", "emery"))
    built(path)
    commands = json.loads((path / "build/compile_commands.json").read_text())
    library = sorted(str(f) for f in (ROOT / "Sources/Pebble").glob("*.swift"))
    assert sorted(c["file"] for c in commands) == sorted([str(path / "src/swift/App.swift"), *library])
    for command in commands:
        assert os.path.basename(command["arguments"][0]) == "swiftc"
        assert command["file"] in command["arguments"]
        assert command["directory"] == str(path)
        # Emery's, though it is not the first platform.
        assert "PBL_PLATFORM_EMERY" in " ".join(command["arguments"])


def test_one_platform_without_emery(project):
    path = project(platforms=("flint", "gabbro"))
    built(path)
    commands = (path / "build/compile_commands.json").read_text()
    assert ("PBL_PLATFORM_FLINT" in commands) != ("PBL_PLATFORM_GABBRO" in commands)


class Editor:
    """Talks to sourcekit-lsp the way an editor does."""

    def __init__(self, path):
        server = shutil.which("sourcekit-lsp", path=os.path.dirname(shutil.which(SWIFTC)))
        if not server:
            pytest.skip("this Swift has no sourcekit-lsp")
        self.process = subprocess.Popen(
            [server], cwd=path, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL
        )
        self.timer = threading.Timer(60, self.process.kill)
        self.timer.start()
        self.request("initialize", {"rootUri": path.as_uri(), "capabilities": {}, "processId": None})
        self.send({"method": "initialized", "params": {}})

    def send(self, message):
        body = json.dumps({"jsonrpc": "2.0", **message}).encode()
        self.process.stdin.write(b"Content-Length: %d\r\n\r\n" % len(body) + body)
        self.process.stdin.flush()

    def receive(self):
        length = 0
        while line := self.process.stdout.readline().strip():
            name, value = line.split(b":")
            if name.lower() == b"content-length":
                length = int(value)
        assert length, "sourcekit-lsp stopped"
        return json.loads(self.process.stdout.read(length))

    def request(self, method, params):
        self.send({"id": 1, "method": method, "params": params})
        while True:
            message = self.receive()
            if message.get("id") == 1 and "method" not in message:
                return message
            if "id" in message:
                self.send({"id": message["id"], "result": None})

    def close(self):
        self.timer.cancel()
        self.process.kill()
        self.process.wait()


def test_editor_hover(project):
    path = project()
    built(path)
    file = path / "src/swift/App.swift"
    text = file.read_text()
    line = next(i for i, l in enumerate(text.splitlines()) if "TextLayer(" in l)
    column = text.splitlines()[line].index("TextLayer(") + 2
    editor = Editor(path)
    try:
        document = {"uri": file.as_uri(), "languageId": "swift", "version": 1, "text": text}
        editor.send({"method": "textDocument/didOpen", "params": {"textDocument": document}})
        hover = editor.request(
            "textDocument/hover",
            {"textDocument": {"uri": file.as_uri()}, "position": {"line": line, "character": column}},
        )
    finally:
        editor.close()
    assert "final class TextLayer" in json.dumps(hover)
