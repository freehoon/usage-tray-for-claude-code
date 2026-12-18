#!/bin/bash
# Removes the installed copy: quits it, removes the login item, deletes the app, its cache and
# logs. Settings (~/Library/Application Support/ClaudeUsageTray) are kept, like on Windows.
. "$(dirname "$0")/common.sh"

removed=0
for DEST in "/Applications/ClaudeUsageTray.app" "${HOME:?}/Applications/ClaudeUsageTray.app"; do
    [ -d "$DEST" ] || continue
    pkill -f "$DEST/Contents/MacOS/ClaudeUsageTray" 2>/dev/null || true
    sleep 1
    "$DEST/Contents/MacOS/ClaudeUsageTray" --uninstall-cleanup || true
    rm -rf "${DEST:?}"
    echo "Removed: $DEST"
    removed=1
done
rm -rf "${HOME:?}/Library/Caches/ClaudeUsageTray" "${HOME:?}/Library/Logs/ClaudeUsageTray"
[ $removed -eq 1 ] || echo "No installed copy found."
echo "Uninstall done (settings kept in ~/Library/Application Support/ClaudeUsageTray)."
