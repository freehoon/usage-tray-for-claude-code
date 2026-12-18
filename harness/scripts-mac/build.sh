#!/bin/bash
# G1: release build + app bundle at artifacts/mac/ClaudeUsageTray.app (ad-hoc signed).
#   UNIVERSAL=1 harness/scripts-mac/build.sh   adds an unverified Intel slice (see common.sh)
#   harness/scripts-mac/build.sh [--clean]
. "$(dirname "$0")/common.sh"

if [ "${1:-}" = "--clean" ]; then swift package --package-path "$MAC" clean; fi

LOG="$OUT/build.log"
if ! swift_build_release "$LOG"; then
    sed 's/\x1b\[[0-9;]*m//g' "$LOG" | grep -E 'error|warning:' | sort -u
    echo "BUILD FAILED (log: $LOG)"
    exit 1
fi
assemble_app "$BIN_DIR/ClaudeUsageTray"
echo "Build OK: warnings=$(count_warnings "$LOG") archs=$(lipo -archs "$APP_BIN" | tr ' ' '+') app=$APP version=$(app_version)"
