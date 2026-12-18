#!/bin/bash
# G2: unit tests (Swift Testing). Fixtures are shared with the Windows tests: harness/fixtures/*.json.
. "$(dirname "$0")/common.sh"

LOG="$OUT/test-results/core-tests.log"
code=0
swift_test_run "$LOG" || code=$?
sed 's/\x1b\[[0-9;]*m//g' "$LOG" | grep -E '✘|error:|Test run with' || true
if [ $code -ne 0 ]; then echo "TESTS FAILED (log: $LOG)"; exit 1; fi
echo "Tests OK"
