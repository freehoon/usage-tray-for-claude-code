---
description: Verify the current macOS build of Usage Tray for Claude Code and write a report to harness/reports/
---

# /verify-mac — Usage Tray for Claude Code (macOS) 검증 워크플로

1. Read `harness/STATUS.md`, section "macOS판". Note the build number (`mac-b<N>`) and the "검증 요청 범위". If it does not say "Ready for verification", stop and tell the user.

2. Read the newest `*-mac-b*.md` file in `harness/reports/` (if any) and list its open DEF items for re-verification.

3. Run the automated gates (one live API call happens in G6; G5 shows a fixture instance in the menu bar for a few seconds):
// turbo
```sh
harness/scripts-mac/verify.sh
```
   Then read `harness/out/verify-result.json`. Any `FAIL` is a defect (S1 for G7, S2 for G1/G2/G5/G6, S3 for G4).
   `BLOCKED` on G6 means this Mac is not logged in to Claude Code or the token expired: record it, it is not a product defect.

4. Visual checks: open each PNG in `harness/out/snapshots/` and compare with `harness/reference/panel-golden.png`
   following MTC-01..MTC-12 in `harness/verification-checklist-mac.md`.

5. Runtime checks MTC-20, MTC-21, MTC-30 using the commands in the checklist
   (always `export CLAUDE_USAGE_TRAY_DATA_DIR="$PWD/harness/out/data"` first, and stop only the dev build afterwards with
   `pkill -f "$PWD/artifacts/mac/ClaudeUsageTray.app/Contents/MacOS/ClaudeUsageTray"`).
   The user may be running the installed copy (`/Applications/ClaudeUsageTray.app`): never stop that one.
   Judge placement by coordinates (`window-info` output and the `Flyout shown` / `Main window shown` log lines).

6. Manual checks (M): first read the "사용자 확인 결과" table in the macOS section of `harness/STATUS.md` (results the user already gave).
   For the rest (MTC-22..MTC-25, MTC-31..MTC-35, MTC-42), give the user short numbered steps and ask for the result or a screenshot.
   Mark as BLOCKED if the user skips them.

7. Ask the user whether to run the install checks MTC-50..MTC-54 (`harness/scripts-mac/install.sh`). Only run it on an explicit yes.
   Tell them first that it replaces an installed copy in /Applications and turns on "open at login" on first run.
   Do not run `uninstall.sh` unless the user asks: they may want to keep using the installed app.

8. Security checks MTC-61, MTC-62 (never print the keychain secret: no `-w`, no `-g`).

9. Write the report `harness/reports/<YYYYMMDD-HHmm>-mac-b<build>.md` from `harness/reports/TEMPLATE.md`
   (환경 줄에는 macOS 버전, 칩, 모니터 수를 적는다). Number new defects after the last DEF id in all previous reports. Include evidence paths.

10. Re-run only the secret scan so the report itself is checked:
// turbo
```sh
harness/scripts-mac/verify.sh --skip-live --skip-package
```
   (G7 must still be PASS.)

11. Tell the user the verdict in 3 lines and the report path.
