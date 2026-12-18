# Shared helpers for the macOS harness scripts. Source it: . "$(dirname "$0")/common.sh"
# Needs only the Xcode Command Line Tools (xcode-select --install). Xcode itself is not required.

set -euo pipefail

# Always build with the Command Line Tools (ADR-009), also when xcode-select points to Xcode:
# mixing the two made "xcrun --show-sdk-version" fail and left the app without an SDK version.
CLT="/Library/Developer/CommandLineTools"
if [ -d "$CLT" ]; then export DEVELOPER_DIR="$CLT"; fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MAC="$ROOT/mac"
OUT="$ROOT/harness/out"
ARTIFACTS="$ROOT/artifacts/mac"
APP="$ARTIFACTS/ClaudeUsageTray.app"
APP_BIN="$APP/Contents/MacOS/ClaudeUsageTray"
FIXTURES="$ROOT/harness/fixtures"
BUNDLE_ID="com.freehoon.ClaudeUsageTray"
MIN_MACOS="13.0"   # keep in step with mac/Package.swift and mac/Resources/Info.plist

# The version is shared with the Windows build (Directory.Build.props).
app_version() {
    sed -n 's:.*<Version>\(.*\)</Version>.*:\1:p' "$ROOT/Directory.Build.props" | head -1
}

BIN_DIR="$MAC/.build/release"
MEASURE="$BIN_DIR/panel-measure"
WINDOW_INFO="$BIN_DIR/window-info"
ZIP="$ARTIFACTS/ClaudeUsageTray-$(app_version)-mac.zip"

step() { printf '\n==> %s\n' "$*"; }

# Unit tests (Swift Testing). Writes the log; returns swift's exit code.
#   swift_test_run <logfile>
# With the Command Line Tools, "swift test" sometimes leaves out the search path of the Swift Testing
# macro plugin (same command, different result from run to run: "plugin for module 'TestingMacros'
# not found"). Passing the path ourselves makes the build repeatable; it is harmless when SwiftPM
# adds it too.
swift_test_run() {
    local log="$1"
    mkdir -p "$(dirname "$log")"
    local plugin_args=()
    local plugin_dir
    plugin_dir="$(dirname "$(xcrun --find swiftc)")/../lib/swift/host/plugins/testing"
    if [ -d "$plugin_dir" ]; then
        plugin_args=(-Xswiftc -plugin-path -Xswiftc "$(cd "$plugin_dir" && pwd)")
    fi
    if swift test --package-path "$MAC" ${plugin_args[@]+"${plugin_args[@]}"} >"$log" 2>&1; then return 0; else return $?; fi
}

# Release build for this Mac's architecture (Apple silicon). Writes the log; returns swift's exit code.
# UNIVERSAL=1 adds an Intel slice. That slice is NOT verified (no Intel Mac, no Rosetta here) and
# the toolchain warns about it, so it is off by default (ADR-012).
#   swift_build_release <logfile>
swift_build_release() {
    local log="$1"; shift
    mkdir -p "$(dirname "$log")"
    # No "set +e / set -e" here: that would switch errexit back on for callers that turned it off.
    local archs=()
    if [ "${UNIVERSAL:-0}" = "1" ]; then archs=(--arch arm64 --arch x86_64); fi
    if swift build -c release ${archs[@]+"${archs[@]}"} --package-path "$MAC" >"$log" 2>&1; then return 0; else return $?; fi
}

# Compiler warnings in a build log (the linker's note about a missing search path is not ours).
count_warnings() {
    { grep -E 'warning:' "$1" || true; } | { grep -vE "search path|ld: warning" || true; } | sed 's/\x1b\[[0-9;]*m//g' | sort -u | wc -l | tr -d ' '
}

# Puts the release binary into artifacts/mac/ClaudeUsageTray.app and signs it ad hoc (ADR-012).
#   assemble_app <path to ClaudeUsageTray binary>
assemble_app() {
    local binary="$1" version sdk
    version="$(app_version)"
    sdk="$(xcrun --show-sdk-version 2>/dev/null || true)"
    case "$sdk" in
        [0-9]*) ;;
        *) echo "Cannot read the macOS SDK version (xcrun --show-sdk-version)" >&2; return 1 ;;
    esac
    rm -rf "${APP:?}"
    mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
    # SwiftPM stamps the binary as built with the macOS 13 SDK (= the deployment target) although it
    # compiles against the installed SDK. Record the real SDK, as a plain swiftc or Xcode build does,
    # so the app gets current system behaviour on new macOS versions (minimum stays 13.0).
    vtool -set-build-version macos "$MIN_MACOS" "$sdk" -replace -output "$APP_BIN" "$binary" 2>/dev/null
    sed "s/__VERSION__/$version/g" "$MAC/Resources/Info.plist" >"$APP/Contents/Info.plist"
    if [ -f "$MAC/Resources/AppIcon.icns" ]; then cp "$MAC/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"; fi
    printf 'APPL????' >"$APP/Contents/PkgInfo"
    codesign --force --sign - --identifier "$BUNDLE_ID" "$APP" >/dev/null 2>&1
    codesign --verify --strict "$APP"
}

# Minimal JSON string escaping for result files.
json_escape() {
    printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr '\n\t' '  '
}

# Resident memory of a process in MB (-1 if it is gone).
rss_mb() {
    local kb
    kb="$(ps -o rss= -p "$1" 2>/dev/null | tr -d ' ')"
    if [ -z "$kb" ]; then echo -1; else echo $(( (kb + 512) / 1024 )); fi
}

# Stops only the development build under this repository; an installed copy keeps running.
stop_dev_app() {
    pkill -f "$APP_BIN" 2>/dev/null || true
}
