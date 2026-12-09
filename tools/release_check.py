#!/usr/bin/env python3
"""Checks whether the package is ready for a release.

The script reads the sources of the toolkit and the staging folder of the
built libraries and prints a checklist: every line is one condition of a
release. The exit code is 1 when a condition fails, so the script can be the
first step of a release.

    python tools/release_check.py            # the checklist
    python tools/release_check.py --online   # plus the check of pub.dev
    python tools/release_check.py --gate     # plus the analyzer and the format

The script changes nothing. The runbook of the release is `doc/release.md`.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STAGING = ROOT / "build" / "dist"

# The libraries of the platforms that the package ships.
LIBRARIES = {
    "windows-x64": "dui_native.dll",
    "macos-arm64": "libdui_native.dylib",
    "linux-x64": "libdui_native.so",
}

# The platforms that the package does not ship yet. They are not a fault of
# the release, the package is published without them.
OPTIONAL_PLATFORMS = ("windows-arm64", "macos-x64", "linux-arm64")

ABI_PATTERN = re.compile(r"dui_abi_version\(void\)\s*\{\s*return\s+(\d+)\s*;")
DART_ABI_PATTERN = re.compile(r"expectedAbiVersion\s*=\s*(\d+)")
HARDCODED_ABI_PATTERN = re.compile(r"abi\s*!=\s*(\d+)")


class Report:
    """Collects the lines of the checklist and counts the failures."""

    def __init__(self) -> None:
        self.items: list[tuple[str, str, list[str]]] = []
        self.failures = 0

    def add(self, level: str, title: str, details: list[str] | None = None) -> None:
        self.items.append((level, title, details or []))
        if level == "FAIL":
            self.failures += 1

    def ok(self, title: str, details: list[str] | None = None) -> None:
        self.add("ok", title, details)

    def warn(self, title: str, details: list[str] | None = None) -> None:
        self.add("warn", title, details)

    def fail(self, title: str, details: list[str] | None = None) -> None:
        self.add("FAIL", title, details)

    def info(self, title: str, details: list[str] | None = None) -> None:
        self.add("info", title, details)

    def render(self) -> None:
        for level, title, details in self.items:
            print(f"[{level:<6}] {title}")
            for detail in details:
                print(f"        {detail}")


def run(arguments: list[str]) -> subprocess.CompletedProcess:
    # The program is looked up in the PATH with its own rules: on Windows the
    # Dart SDK is reached through a batch file, and a program without a path
    # is not found by the system the way a shell finds it.
    program = shutil.which(arguments[0]) or arguments[0]
    return subprocess.run(
        [program, *arguments[1:]],
        cwd=ROOT,
        capture_output=True,
        text=True,
        check=False,
    )


def git(*arguments: str) -> str:
    result = run(["git", *arguments])
    return result.stdout if result.returncode == 0 else ""


def read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except OSError:
        return ""


def source_abi() -> int | None:
    """Reads the ABI that the native part promises."""
    match = ABI_PATTERN.search(read(ROOT / "native" / "src" / "dui_native.cpp"))
    return int(match.group(1)) if match else None


def dart_abi() -> int | None:
    """Reads the ABI that the Dart part expects."""
    match = DART_ABI_PATTERN.search(
        read(ROOT / "lib" / "src" / "native" / "native_bindings.dart")
    )
    return int(match.group(1)) if match else None


def abi_bump() -> tuple[str, int, str] | None:
    """Finds the commit that raised the ABI last.

    The commit is the boundary of the libraries: a library that was built
    before it carries an older ABI, and the Dart part refuses to load it.
    """
    output = git(
        "log",
        "-p",
        "--format=@@@%H %ct %ad",
        "--date=short",
        "--",
        "native/src/dui_native.cpp",
    )
    commit: tuple[str, int, str] | None = None
    for line in output.splitlines():
        if line.startswith("@@@"):
            sha, timestamp, date = line[3:].split(" ", 2)
            commit = (sha, int(timestamp), date)
            continue
        if commit and re.match(r"^[+-].*dui_abi_version\(void\)", line):
            return commit
    return None


def pubspec_version() -> str | None:
    match = re.search(r"^version:\s*(\S+)", read(ROOT / "pubspec.yaml"), re.MULTILINE)
    return match.group(1) if match else None


def changelog_heading() -> str | None:
    for line in read(ROOT / "CHANGELOG.md").splitlines():
        if line.startswith("## "):
            return line[3:].strip()
    return None


def check_version(report: Report) -> str | None:
    version = pubspec_version()
    if not version:
        report.fail("the package has no version in pubspec.yaml")
        return None

    heading = changelog_heading()
    if heading is None:
        report.fail("the changelog has no version heading")
        return version
    if heading.lower() == "unreleased":
        report.fail(
            "the changelog still holds an open 'Unreleased' section",
            [
                f"the version of the package is {version}",
                "rename the heading of the section to the version of the release",
            ],
        )
        return version
    if heading != version:
        report.fail(
            "the version of the changelog and of the package differ",
            [f"pubspec.yaml: {version}", f"CHANGELOG.md: {heading}"],
        )
        return version

    report.ok(f"the version of the package is {version}")
    return version


def check_abi(report: Report) -> int | None:
    native = source_abi()
    dart = dart_abi()
    if native is None or dart is None:
        report.fail(
            "the ABI could not be read from the sources",
            [f"native/src/dui_native.cpp: {native}", f"native_bindings.dart: {dart}"],
        )
        return None
    if native != dart:
        report.fail(
            "the native part and the Dart part promise different ABIs",
            [
                f"native/src/dui_native.cpp: {native}",
                f"lib/src/native/native_bindings.dart: {dart}",
            ],
        )
        return native
    report.ok(f"the native part and the Dart part both speak the ABI {native}")

    tool = read(ROOT / "tool" / "verify_published.dart")
    if "expectedAbiVersion" in tool:
        report.ok("tool/verify_published.dart follows the ABI of the Dart part")
    else:
        match = HARDCODED_ABI_PATTERN.search(tool)
        if match and int(match.group(1)) != dart:
            report.fail(
                "tool/verify_published.dart waits for another ABI",
                [
                    f"the file waits for the ABI {match.group(1)}, the sources have {dart}",
                    "let the tool read NativeBindings.expectedAbiVersion",
                ],
            )
        elif match:
            report.ok(f"tool/verify_published.dart waits for the ABI {match.group(1)}")
        else:
            report.warn("tool/verify_published.dart does not name its ABI")

    documentation = re.search(
        r"ABI is version (\d+)", read(ROOT / "doc" / "deployment.md")
    )
    if documentation and int(documentation.group(1)) != dart:
        report.warn(
            "doc/deployment.md names another ABI",
            [
                f"the page names the ABI {documentation.group(1)}, the sources have {dart}",
            ],
        )
    return dart


def check_libraries(report: Report) -> None:
    bump = abi_bump()
    if bump is None:
        report.warn("the commit that raised the ABI last could not be found")
    else:
        sha, timestamp, date = bump
        report.info(
            f"the ABI grew in the commit {sha[:7]} of {date}",
            ["a library that is older than this commit carries an older ABI"],
        )

    for platform, name in LIBRARIES.items():
        library = STAGING / platform / name
        if not library.exists():
            report.fail(
                f"the staging folder has no library for {platform}",
                [f"expected: {library.relative_to(ROOT)}"],
            )
            continue

        stat = library.stat()
        details = [
            f"{library.relative_to(ROOT)} ({stat.st_size} bytes)",
        ]
        if bump is not None:
            sha, timestamp, date = bump
            if stat.st_mtime <= timestamp:
                details.append(
                    f"the file is older than the commit {sha[:7]} of {date} that raised the ABI"
                )
                report.fail(f"the library of {platform} is older than the ABI", details)
                continue
        report.ok(f"the library of {platform} is in the staging folder", details)

    missing = [
        platform
        for platform in OPTIONAL_PLATFORMS
        if not (STAGING / platform).exists()
    ]
    if missing:
        report.info(
            "the platforms that the package does not ship yet",
            [f"{', '.join(missing)} — the package goes out without them"],
        )


def check_tree(report: Report) -> None:
    changes = git("status", "--porcelain").strip()
    if changes:
        report.warn(
            "the working tree holds changes",
            [line for line in changes.splitlines()[:10]],
        )
    else:
        report.ok("the working tree is clean")


def check_published(report: Report, version: str | None) -> None:
    if version is None:
        return
    try:
        with urllib.request.urlopen(
            "https://pub.dev/api/packages/duix", timeout=20
        ) as response:
            payload = json.load(response)
    except Exception as error:  # noqa: BLE001 - the network may be down
        report.warn("pub.dev could not be asked", [str(error)])
        return

    versions = [entry["version"] for entry in payload.get("versions", [])]
    latest = payload.get("latest", {}).get("version")
    if version in versions:
        report.fail(
            f"the version {version} is already on pub.dev",
            ["raise the version in pubspec.yaml before the release"],
        )
    else:
        report.ok(
            f"the version {version} is free on pub.dev",
            [f"the latest version there is {latest}"],
        )


def check_gate(report: Report) -> None:
    analyzer = run(["dart", "analyze"])
    if analyzer.returncode == 0:
        report.ok("the analyzer is clean")
    else:
        report.fail("the analyzer has issues", [analyzer.stdout.strip()[-2000:]])

    formatter = run(
        [
            "dart",
            "format",
            "--output=none",
            "--set-exit-if-changed",
            "lib",
            "example",
            "test",
            "tool",
        ]
    )
    if formatter.returncode == 0:
        report.ok("the formatting is clean")
    else:
        report.fail(
            "the formatting is not clean",
            [formatter.stdout.strip()[-2000:]],
        )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--online",
        action="store_true",
        help="also ask pub.dev whether the version is free",
    )
    parser.add_argument(
        "--gate",
        action="store_true",
        help="also run the analyzer and the check of the formatting",
    )
    args = parser.parse_args()

    report = Report()
    version = check_version(report)
    check_abi(report)
    check_libraries(report)
    check_tree(report)
    if args.online:
        check_published(report, version)
    if args.gate:
        check_gate(report)

    report.render()
    print()
    if report.failures:
        print(f"{report.failures} conditions of the release are not met.")
        return 1
    print("Every condition of the release is met.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
