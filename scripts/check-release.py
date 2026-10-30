#!/usr/bin/env python3
"""Fails if a Release build could honour a test launch argument or reach a
DEBUG-only screen.

Unit tests always build in Debug, so this reads the sources instead. Every
line that reads launch arguments, or names a DEBUG-only screen or the
sample data, must sit inside `#if DEBUG` (or the `#else` of `#if !DEBUG`).
The one exception is `-launchTiming`: timing only, never user data, for
measuring cold launch on a Release build.

Usage: scripts/check-release.py   (exit 0 = clean)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "VESS"

# What may only exist in DEBUG code.
PATTERNS = [
    re.compile(r"ProcessInfo\.processInfo\.arguments"),
    re.compile(r"\barguments\.contains\("),
    re.compile(r"\bDesignSystemGallery\b"),
    re.compile(r"\bTabBarTrace\b"),
    re.compile(r"\bstore\.seed\("),
]
# Allowed in Release, with the reason.
ALLOWED = {'"-launchTiming"': "timing only; measures cold launch on Release"}


def lines_outside_debug(lines):
    """Yields (number, text) for each line compiled into Release."""
    # One entry per open #if: (condition, is this branch DEBUG-only?).
    stack = []
    for number, line in enumerate(lines, 1):
        stripped = line.strip()
        if stripped.startswith("#if"):
            condition = stripped[3:].strip()
            stack.append((condition, condition == "DEBUG"))
        elif stripped.startswith("#elseif"):
            stack[-1] = (stack[-1][0], False)
        elif stripped.startswith("#else"):
            condition = stack[-1][0]
            stack[-1] = (condition, condition == "!DEBUG")
        elif stripped.startswith("#endif"):
            stack.pop()
        elif not any(is_debug for _, is_debug in stack) and not stripped.startswith("//"):
            yield number, stripped


problems = []
for path in sorted(ROOT.rglob("*.swift")):
    if path.name == "DesignSystemGallery.swift":
        continue  # the gallery itself; its uses elsewhere are checked
    lines = path.read_text(encoding="utf-8").splitlines()
    for number, text in lines_outside_debug(lines):
        if any(p.search(text) for p in PATTERNS) and not any(a in text for a in ALLOWED):
            problems.append(f"{path.relative_to(ROOT.parent)}:{number}: {text}")

if problems:
    print("Reachable in Release (wrap in #if DEBUG):")
    print("\n".join(problems))
    sys.exit(1)
print("Release check passed: no launch arguments or DEBUG-only screens outside "
      f"#if DEBUG (allowed: {', '.join(ALLOWED)}).")
