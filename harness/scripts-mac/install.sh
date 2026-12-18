#!/bin/bash
# Installs the personal build into /Applications (or ~/Applications when that is not writable)
# and starts it. Run only with the user's approval: it replaces an installed copy, and the
# first run of an installed copy turns on "open at login" (ADR-011).
. "$(dirname "$0")/common.sh"

# Always build first, so that an old build left in artifacts/ is never installed.
"$(dirname "$0")/build.sh"

DEST_DIR="/Applications"
[ -w "$DEST_DIR" ] || DEST_DIR="${HOME:?}/Applications"
mkdir -p "$DEST_DIR"
DEST="$DEST_DIR/ClaudeUsageTray.app"

if [ -d "$DEST" ]; then
    pkill -f "$DEST/Contents/MacOS/ClaudeUsageTray" 2>/dev/null || true
    sleep 1
    rm -rf "${DEST:?}"
fi
ditto "$APP" "$DEST"
codesign --verify --strict "$DEST"
open "$DEST"
echo "Installed: $DEST (version $(app_version)). The ring icon is now in the menu bar."
