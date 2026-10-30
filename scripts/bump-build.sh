#!/bin/sh
# Raises the build number (CURRENT_PROJECT_VERSION) of every target by one
# before an App Store Connect upload; the version (MARKETING_VERSION) stays.
# Usage: scripts/bump-build.sh   (then commit the project file)
set -e
cd "$(dirname "$0")/.."
xcrun agvtool next-version -all >/dev/null
xcrun agvtool what-version -terse
