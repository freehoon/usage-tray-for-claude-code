#!/bin/bash
# G5 (first half): build the app and zip it for hand-over: artifacts/mac/ClaudeUsageTray-<ver>-mac.zip
# The bundle is ad-hoc signed and not notarised (personal build, ADR-012).
. "$(dirname "$0")/common.sh"

"$(dirname "$0")/build.sh"
rm -f "${ZIP:?}"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
echo "Package OK: $ZIP ($(du -h "$ZIP" | cut -f1 | tr -d ' '))"
