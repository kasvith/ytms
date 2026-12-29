#!/bin/bash
#
# The window tests (Tests/ytmsUITests), several at once: they mostly wait, and `swift test` runs one after another. Each
# share is a process with a name of its own, which is what macOS keeps settings by, and a home of its own for the
# account's files. Who runs which test is settled as they go (Shares, in TestWindow.swift), so no list needs keeping.
# Usage: scripts/window-tests.sh [how many at once, 3 if not said]   (build first: swift build --build-tests)
#
set -euo pipefail
cd "$(dirname "$0")/.."

SHARES="$(mktemp -d)"
trap 'rm -rf "$SHARES"' EXIT
mkdir "$SHARES/taken"

# What `swift test` starts, and what it starts it with. Xcode 26 puts all the tests in one bundle, 27 each target's in its own.
RUNNER="$(dirname "$(xcrun --find swift)")/../libexec/swift/pm/swiftpm-testing-helper"
PLATFORM="$(xcrun --sdk macosx --show-sdk-platform-path)/Developer"
BIN="$PWD/.build/debug"
for name in ytmsUITests ytmsPackageTests; do
    TESTS="$BIN/$name.xctest/Contents/MacOS/$name"
    [ -f "$TESTS" ] && break
done

pids=()
for n in $(seq "${1:-3}"); do
    mkdir "$SHARES/home-$n"
    cp "$RUNNER" "$SHARES/ytms-window-tests-$n"
    YTMS_SHARES="$SHARES/taken" CFFIXED_USER_HOME="$SHARES/home-$n" \
        DYLD_FRAMEWORK_PATH="$PLATFORM/Library/Frameworks:$PLATFORM/Library/PrivateFrameworks" \
        DYLD_LIBRARY_PATH="$BIN:$PLATFORM/usr/lib" \
        "$SHARES/ytms-window-tests-$n" --test-bundle-path "$TESTS" --filter ytmsUITests "$TESTS" \
        --testing-library swift-testing > "$SHARES/$n.log" 2>&1 &
    pids+=($!)
done

failed=0
for n in $(seq "${1:-3}"); do
    wait "${pids[$((n - 1))]}" || failed=1
    echo "▸ Share $n"
    # Without the ones another share had.
    grep -vE "passed after 0\.00[0-9] seconds|^. Test( case)? .* started\.$" "$SHARES/$n.log" || true
    defaults delete "ytms-window-tests-$n" 2>/dev/null || true
    rm -f ~/Library/Preferences/"ytms-window-tests-$n.plist"
done
ran="$(find "$SHARES/taken" -type f | wc -l | tr -d ' ')"
[ "$ran" -gt 0 ] || { echo "No window test ran" >&2; exit 1; }
[ "$failed" = 0 ] || { echo "✘ A window test failed" >&2; exit 1; }
echo "✓ $ran window tests passed, each argument counted as one"
