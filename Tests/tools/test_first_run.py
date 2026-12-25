"""The way the README starts: the template downloads the package by itself."""

import os
import shutil
import subprocess
import uuid

import pytest
from conftest import ROOT, build, built


@pytest.fixture
def fresh(project, tmp_path):
    """A template in a folder with a space, and the environment in which its
    package's address leads to a copy of this repository."""
    remote = tmp_path / "remote"
    for name in ("Package.swift", "Sources", "Tools"):
        source = ROOT / name
        remote.mkdir(exist_ok=True)
        if source.is_dir():
            shutil.copytree(source, remote / name, ignore=shutil.ignore_patterns("__pycache__"))
        else:
            shutil.copy(source, remote)
    git = ["git", "-c", "user.name=test", "-c", "user.email=test@example.invalid"]
    for command in (["init", "-q"], ["add", "."], ["commit", "-qm", "test"], ["tag", "0.1.0"]):
        subprocess.run([*git, *command], cwd=remote, check=True)

    path = project(name="my face")
    # SwiftPM remembers what each address held, so use a new one.
    url = f"https://example.invalid/{uuid.uuid4()}/pebble-swift"
    package = path / "Package.swift"
    text = package.read_text()
    assert "https://github.com/sGerli/pebble-swift" in text
    package.write_text(text.replace("https://github.com/sGerli/pebble-swift", url))
    return path, {
        "PEBBLE_SWIFT_PATH": "",
        "GIT_CONFIG_COUNT": "1",
        "GIT_CONFIG_KEY_0": f"url.{remote.as_uri()}.insteadOf",
        "GIT_CONFIG_VALUE_0": url,
    }


def path_without_swift():
    folders = os.environ["PATH"].split(os.pathsep)
    return os.pathsep.join(f for f in folders if not os.path.exists(os.path.join(f, "swift")))


def test_downloads_the_package_and_builds(fresh):
    path, env = fresh
    built(path, **env)
    assert (path / "build/my face.pbw").exists()


def test_swiftc_names_the_swift_that_downloads(fresh):
    path, env = fresh
    swiftc = os.environ.get("SWIFTC") or shutil.which("swiftc")
    built(path, **env, SWIFTC=swiftc, PATH=path_without_swift())


def explains(result):
    assert result.returncode != 0
    assert "Swift 6.4" in result.stdout and "swift.org" in result.stdout
    assert "Traceback" not in result.stdout


def test_no_swift(fresh):
    path, env = fresh
    explains(build(path, **env, SWIFTC="", PATH=path_without_swift()))


def test_failed_download(fresh):
    path, env = fresh
    explains(build(path, **{**env, "GIT_CONFIG_KEY_0": "url.file:///nowhere.insteadOf"}))
