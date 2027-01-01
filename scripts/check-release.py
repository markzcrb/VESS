#!/usr/bin/env python3
"""Fails if a Release build could honour a test launch argument or reach a
DEBUG-only screen.

Unit tests always build in Debug, so this reads the sources instead. Every
line that reads launch arguments, or names a DEBUG-only screen or the
sample data, must sit inside `#if DEBUG` (or the `#else` of `#if !DEBUG`).
There are no exceptions: `-launchTiming` is DEBUG only too.

Usage: scripts/check-release.py   (exit 0 = clean)
"""
import pathlib
import re
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
# The app, the Live Activity extension and the code they share.
ROOTS = [REPO / "VESS", REPO / "VESSRestActivity", REPO / "VESSShared"]

# What may only exist in DEBUG code.
PATTERNS = [
    re.compile(r"ProcessInfo\.processInfo\.arguments"),
    re.compile(r"\barguments\.contains\("),
    re.compile(r"\bDesignSystemGallery\b"),
    re.compile(r"\bTabBarTrace\b"),
    re.compile(r"\bstore\.seed\("),
]
# Allowed in Release, with the reason.
ALLOWED = {}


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
for path in sorted(p for root in ROOTS for p in root.rglob("*.swift")):
    if path.name == "DesignSystemGallery.swift":
        continue  # the gallery itself; its uses elsewhere are checked
    lines = path.read_text(encoding="utf-8").splitlines()
    for number, text in lines_outside_debug(lines):
        if any(p.search(text) for p in PATTERNS) and not any(a in text for a in ALLOWED):
            problems.append(f"{path.relative_to(REPO)}:{number}: {text}")

if problems:
    print("Reachable in Release (wrap in #if DEBUG):")
    print("\n".join(problems))
    sys.exit(1)
print("Release check passed: no launch arguments or DEBUG-only screens outside "
      "#if DEBUG.")

# The Release binary itself: capture switches must not be in it at all.
# Pass the built app with --app PATH; otherwise the newest Release build in
# Xcode's DerivedData is used. No Release build found: the check says so.
BINARY_STRINGS = [b"-siteCaptures", b"-strengthDemo", b"-strengthRestDemo", b"-strengthRestEnding", b"-strengthStatsDemo", b"-strengthScreen", b"-strengthUnit", b"-strengthStatsScroll", b"-strengthPlanDemo", b"-planTraining", b"-strengthShareDemo", b"-strengthWarmUpDemo", b"-strengthSessionScroll", b"-strengthTimeEditDemo", b"-strengthInfoDemo", b"-pushDemo", b"-headerTrace", b"-swipeDemo", b"-swipeTrace", b"-planSegmentDemo", b"-planWeekOffset", b"-openDrinksDay", b"-captureEditDrink", b"-captureEditEntry",
                  b"-launchTiming",
                  # Polish round capture switches.
                  b"-captureSheet", b"-captureRoute", b"-captureTarget", b"-capturePantry", b"-captureReceiptReview", b"-captureReceiptCamera", b"-strengthFoldDemo", b"-planMonth", b"-planGrocery", b"-planGrocery40", b"-planRecipes", b"-demoWeekday", b"-captureCreateFood", b"-captureNewDrink", b"-capturePickIngredient", b"-captureRecipeNew", b"-captureRecipeEditorBottom", b"-capturePhotoResult", b"-capturePhotoResultBottom", b"-captureChef",
                  # The swipe clip's frame and event logs.
                  b"swipe-frames.txt", b"swipe-events.txt", b"swipe-trace.txt", b"SWIPE-TRACE-BEGIN"]


def release_app():
    if "--app" in sys.argv:
        return pathlib.Path(sys.argv[sys.argv.index("--app") + 1])
    derived = pathlib.Path.home() / "Library/Developer/Xcode/DerivedData"
    apps = [app for app in derived.glob("VESS-*/Build/Products/Release-*/*.app")
            if app.is_dir()]
    return max(apps, key=lambda app: app.stat().st_mtime) if apps else None


app = release_app()
if app is None or not app.exists():
    print("Binary check skipped: no Release build found (build Release, or pass --app PATH).")
    sys.exit(0)
found = []
for path in sorted(app.rglob("*")):
    if path.is_file() and not path.is_symlink():
        data = path.read_bytes()
        found += [f"{path.relative_to(app)}: {s.decode()}" for s in BINARY_STRINGS if s in data]
if found:
    print(f"Capture switches in the Release build {app}:")
    print("\n".join(found))
    sys.exit(1)
print(f"Binary check passed: {', '.join(s.decode() for s in BINARY_STRINGS)} not in {app.name}.")
