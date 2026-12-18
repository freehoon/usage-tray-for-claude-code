#!/bin/bash
# Automated verification gates G1-G7 for the macOS build (harness/verification-checklist-mac.md).
#
#   G1 build | G2 unit tests | G3 snapshots | G4 pixel compare vs reference
#   G5 package (zip + memory of the packaged app, NFR-04) | G6 live self-test | G7 secret scan
#
# Writes harness/out/verify-result.json and prints a summary. Exit 0 = no FAIL.
# App data (settings/cache/logs) goes to harness/out/data, so the user's real settings are not
# touched. G5 shows a fixture instance in the menu bar and its main window for a few seconds.
# The live self-test makes ONE call to the usage API.
#
#   harness/scripts-mac/verify.sh                 # everything
#   harness/scripts-mac/verify.sh --skip-live     # no network call (G6 = SKIP)
#   harness/scripts-mac/verify.sh --skip-package  # no zip, no memory run (G5 = SKIP)
. "$(dirname "$0")/common.sh"
set +e

SKIP_LIVE=0
SKIP_PACKAGE=0
for arg in "$@"; do
    case "$arg" in
        --skip-live) SKIP_LIVE=1 ;;
        --skip-package) SKIP_PACKAGE=1 ;;
        *) echo "unknown option: $arg"; exit 2 ;;
    esac
done

DATA="$OUT/data"
SNAPS="$OUT/snapshots"
mkdir -p "$OUT" "$DATA" "$SNAPS"
export CLAUDE_USAGE_TRAY_DATA_DIR="$DATA"
MEMORY_LIMIT_MB=150   # NFR-04 (macOS), ADR-013

GATES=""
FAILED=0
add_gate() { # id name status detail seconds
    local color=""
    case "$3" in PASS) color="\033[32m" ;; FAIL) color="\033[31m"; FAILED=$((FAILED + 1)) ;; BLOCKED) color="\033[33m" ;; *) color="\033[90m" ;; esac
    printf "${color}[%s] %s %s - %s\033[0m\n" "$3" "$1" "$2" "$4"
    [ -n "$GATES" ] && GATES="$GATES,"
    GATES="$GATES
    {\"id\": \"$1\", \"name\": \"$(json_escape "$2")\", \"status\": \"$3\", \"detail\": \"$(json_escape "$4")\", \"seconds\": $5}"
}
elapsed() { echo $(( $(date +%s) - $1 )); }

# ---------------- G1 build ----------------
step "G1 build (clean)"
t=$(date +%s)
swift package --package-path "$MAC" clean >/dev/null 2>&1
LOG="$OUT/build.log"
swift_build_release "$LOG"; code=$?
warnings=$(count_warnings "$LOG")
if [ $code -eq 0 ]; then assemble_app "$BIN_DIR/ClaudeUsageTray"; code=$?; fi
archs=$(lipo -archs "$APP_BIN" 2>/dev/null | tr ' ' '+')
if [ $code -eq 0 ] && [ "$warnings" = "0" ]; then status=PASS; else status=FAIL; sed 's/\x1b\[[0-9;]*m//g' "$LOG" | grep -E 'error|warning:' | sort -u | head -20; fi
add_gate G1 "Build (Release)" "$status" "exit=$code warnings=$warnings archs=$archs" "$(elapsed $t)"

# ---------------- G2 tests ----------------
step "G2 unit tests"
t=$(date +%s)
TESTLOG="$OUT/test-results/core-tests.log"
code=0
swift_test_run "$TESTLOG" || code=$?
summary=$(sed 's/\x1b\[[0-9;]*m//g' "$TESTLOG" | grep -E 'Test run with' | tail -1 | sed 's/^[^T]*//')
if [ $code -eq 0 ]; then status=PASS; else status=FAIL; sed 's/\x1b\[[0-9;]*m//g' "$TESTLOG" | grep -E '✘|error:' | head -20; fi
add_gate G2 "Unit tests" "$status" "${summary:-exit=$code}" "$(elapsed $t)"

# ---------------- G3 snapshots ----------------
step "G3 snapshots"
t=$(date +%s)
COMMON=(--now "2026-12-03T13:00:00+09:00" --tz "Asia/Seoul")
failures=""
count=0
snap() { # name args...
    local name="$1"; shift
    local png="${SNAPS:?}/${name:?}.png"
    count=$((count + 1))
    : >"$png"   # empty it, so a stale image can never pass for a new one
    "$APP_BIN" --snapshot "$png" "$@" "${COMMON[@]}" >/dev/null 2>&1
    local code=$?
    if [ $code -ne 0 ] || [ ! -s "$png" ]; then failures="$failures $name(exit $code)"; fi
}
if [ ! -x "$APP_BIN" ]; then
    failures=" app missing"
else
    snap card                 --target card   --fixture "$FIXTURES/usage-reference-image.json"
    snap flyout               --target flyout --fixture "$FIXTURES/usage-reference-image.json"
    snap main                 --target main   --fixture "$FIXTURES/usage-reference-image.json"
    snap card-live            --target card   --fixture "$FIXTURES/usage-live-2026-12-03.json"
    snap card-critical        --target card   --fixture "$FIXTURES/usage-critical.json"
    snap card-legacy          --target card   --fixture "$FIXTURES/usage-legacy.json"
    snap card-empty           --target card   --fixture "$FIXTURES/usage-empty.json"
    snap flyout-token-expired --target flyout --fixture "$FIXTURES/usage-live-2026-12-03.json" --simulate TokenExpired
    snap main-not-logged-in   --target main   --simulate NotLoggedIn
    snap card-rate-limited    --target card   --fixture "$FIXTURES/usage-live-2026-12-03.json" --simulate RateLimited
    # Retina copies for visual review (2x); not counted as gate snapshots.
    for name in card flyout main; do
        "$APP_BIN" --snapshot "$SNAPS/$name@2x.png" --target "$name" --fixture "$FIXTURES/usage-reference-image.json" --scale 2 "${COMMON[@]}" >/dev/null 2>&1
    done
fi
if [ -z "$failures" ]; then add_gate G3 "Snapshots ($count)" PASS "harness/out/snapshots/*.png" "$(elapsed $t)"
else add_gate G3 "Snapshots ($count)" FAIL "failed:$failures" "$(elapsed $t)"; fi

# ---------------- G4 pixel compare ----------------
step "G4 pixel compare vs reference"
t=$(date +%s)
result=$("$MEASURE" --candidate "$SNAPS/card.png" --reference "$ROOT/harness/reference/panel-golden.png" 2>&1); code=$?
detail=$(printf '%s' "$result" | grep -E 'candidate|RESULT|  - ' | tr '\n' '|' | sed 's/|/ | /g')
if [ $code -eq 0 ]; then status=PASS; else status=FAIL; fi
add_gate G4 "Pixel compare (card vs reference)" "$status" "$detail" "$(elapsed $t)"

# ---------------- G5 package + memory ----------------
step "G5 package"
t=$(date +%s)
if [ $SKIP_PACKAGE -eq 1 ]; then
    add_gate G5 "Package (zip + memory)" SKIP "--skip-package" 0
else
    ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"; code=$?   # ditto replaces an existing zip
    codesign --verify --strict "$APP" >/dev/null 2>&1; signed=$?
    detail="$(basename "$ZIP") ($(du -h "$ZIP" 2>/dev/null | cut -f1 | tr -d ' ')), codesign verify exit=$signed"
    ok=1
    if [ $code -ne 0 ] || [ ! -s "$ZIP" ] || [ $signed -ne 0 ]; then ok=0; fi
    if [ $ok -eq 1 ]; then
        # NFR-04 in fixture mode (no API call, own instance lock): idle in the menu bar, then with the main window.
        stop_dev_app
        "$APP_BIN" --background --fixture "$FIXTURES/usage-live-2026-12-03.json" >/dev/null 2>&1 &
        pid=$!
        sleep 3
        bg=$(rss_mb $pid)
        # A second launch without --background asks the first instance to show its main window (FR-13).
        "$APP_BIN" --fixture "$FIXTURES/usage-live-2026-12-03.json" >/dev/null 2>&1
        second=$?
        sleep 3
        main=$(rss_mb $pid)
        windows=$("$WINDOW_INFO" --pid $pid | grep -c '"layer":0,')
        kill $pid 2>/dev/null
        wait $pid 2>/dev/null
        # A development build must leave the login item alone (ADR-011, U-06). Its self-test, run
        # against an empty config folder (no login -> no API call), has to report that it did not ask.
        probe_dir="$OUT/loginitem-probe"
        rm -rf "${probe_dir:?}"; mkdir -p "$probe_dir"
        CLAUDE_CONFIG_DIR="$probe_dir" "$APP_BIN" --selftest --out "$probe_dir/selftest.json" >/dev/null 2>&1 || true
        loginitem=$(grep -c '"status" : "notInstalledCopy"' "$probe_dir/selftest.json" 2>/dev/null || true)
        detail="$detail; memory bg=${bg} MB, main window=${main} MB (limit $MEMORY_LIMIT_MB, NFR-04); second launch exit=$second, main windows=$windows; dev build login item untouched=${loginitem:-0}"
        if [ "${loginitem:-0}" != "1" ]; then ok=0; fi
        if [ "$bg" -le 0 ] || [ "$bg" -ge $MEMORY_LIMIT_MB ] || [ "$main" -le 0 ] || [ "$main" -ge $MEMORY_LIMIT_MB ] || [ $second -ne 0 ] || [ "$windows" != "1" ]; then ok=0; fi
    fi
    if [ $ok -eq 1 ]; then status=PASS; else status=FAIL; fi
    add_gate G5 "Package (zip + memory)" "$status" "$detail" "$(elapsed $t)"
fi

# ---------------- G6 live self-test ----------------
step "G6 live self-test"
t=$(date +%s)
SELFTEST="$OUT/selftest.json"
if [ $SKIP_LIVE -eq 1 ]; then
    add_gate G6 "Live self-test" SKIP "--skip-live" 0
else
    : >"$SELFTEST"
    "$APP_BIN" --selftest --out "$SELFTEST" >/dev/null 2>&1; code=$?
    state=$(sed -n 's/.*"status" : "\([A-Za-z]*\)".*/\1/p' "$SELFTEST" 2>/dev/null | tail -1)
    # 2 = not logged in, 3 = token expired: environment, not a product defect.
    case $code in 0) status=PASS ;; 2|3) status=BLOCKED ;; *) status=FAIL ;; esac
    add_gate G6 "Live self-test" "$status" "exit=$code status=${state:-?} -> harness/out/selftest.json" "$(elapsed $t)"
fi

# ---------------- G7 secret scan ----------------
step "G7 secret scan (NFR-01)"
t=$(date +%s)
leaks=""
files=$(find "$OUT" "$ROOT/harness/reports" -type f \( -name '*.json' -o -name '*.log' -o -name '*.txt' -o -name '*.md' \) 2>/dev/null)
nfiles=$(printf '%s\n' "$files" | grep -c .)
# Token VALUES only: a report may name the fields (e.g. "no refreshToken in mac/Sources") without leaking anything.
for pattern in 'sk-ant-[A-Za-z0-9_-]{10,}' 'Bearer[[:space:]]+[A-Za-z0-9_.-]{20,}' '(access|refresh)Token"?[[:space:]]*[:=][[:space:]]*"?[A-Za-z0-9_.-]{16,}'; do
    hits=$(printf '%s\n' "$files" | tr '\n' '\0' | xargs -0 grep -lE -- "$pattern" 2>/dev/null)
    [ -n "$hits" ] && leaks="$leaks $(printf '%s\n' "$hits" | xargs -n1 basename | tr '\n' ' ')(pattern)"
done
# Also look for the real tokens themselves. They go from the keychain straight into grep through
# a pipe: never printed, never stored, never on a command line.
service="Claude Code-credentials"
hits=$(printf '%s\n' "$files" | tr '\n' '\0' | xargs -0 grep -lF -f <(
    security find-generic-password -s "$service" -w 2>/dev/null |
        grep -oE '"(accessToken|refreshToken)"[[:space:]]*:[[:space:]]*"[^"]{20,}"' |
        sed -E 's/^"[A-Za-z]+"[[:space:]]*:[[:space:]]*"//; s/"$//'
) 2>/dev/null)
[ -n "$hits" ] && leaks="$leaks $(printf '%s\n' "$hits" | xargs -n1 basename | tr '\n' ' ')(contains a real token)"
if [ -z "$leaks" ]; then add_gate G7 "Secret scan" PASS "$nfiles files clean" "$(elapsed $t)"
else add_gate G7 "Secret scan" FAIL "leaks:$leaks" "$(elapsed $t)"; fi

# ---------------- summary ----------------
RESULT="$OUT/verify-result.json"
passed=true; [ $FAILED -eq 0 ] || passed=false
cat >"$RESULT" <<JSON
{
  "platform": "macOS $(sw_vers -productVersion) ($(uname -m))",
  "version": "$(app_version)",
  "finishedAt": "$(date +%Y-%m-%dT%H:%M:%S%z)",
  "passed": $passed,
  "gates": [$GATES
  ]
}
JSON
echo
if [ $FAILED -eq 0 ]; then printf "\033[32mVerification PASSED: %s\033[0m\n" "$RESULT"; exit 0; fi
printf "\033[31mVerification FAILED: %s\033[0m\n" "$RESULT"
exit 1
