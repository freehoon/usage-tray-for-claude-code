---
description: Verify the current build of Usage Tray for Claude Code and write a report to harness/reports/
---

# /verify — Usage Tray for Claude Code 검증 워크플로

1. Read `harness/STATUS.md`. Note the build number and the "검증 요청" scope. If it does not say "Ready for verification", stop and tell the user.

2. Read the newest file in `harness/reports/` (if any) and list its open DEF items for re-verification.

3. Run the automated gates (one live API call happens in G6):
// turbo
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\verify.ps1
```
   Then read `harness/out/verify-result.json`. Any `FAIL` is a defect (S1 for G7, S2 for G1/G2/G5/G6, S3 for G4).
   `BLOCKED` on G6 means the PC is not logged in to Claude Code or the token expired: record it, it is not a product defect.

4. Visual checks: open each PNG in `harness/out/snapshots/` and compare with `harness/reference/panel-golden.png`
   following TC-01..TC-12 in `harness/verification-checklist.md`, and check `traymenu.png` for TC-23.

5. Runtime checks TC-20, TC-21, TC-30, TC-40 using the commands in the checklist
   (always set `$env:CLAUDE_USAGE_TRAY_DATA_DIR = "$PWD\harness\out\data"` first, and stop only the dev build afterwards with
   `Get-Process ClaudeUsageTray -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$PWD\*" } | Stop-Process`).
   The user may be running the installed copy (`%LOCALAPPDATA%\Programs\ClaudeUsageTray`): never stop that one.
   Look at the captured PNGs in `harness/out/screens/`.

6. Manual checks (M): first read the "사용자 확인 결과" table in `harness/STATUS.md` (results the user already gave).
   For the rest of TC-22..TC-25, TC-31..TC-33, TC-54, give the user short numbered steps and ask for the result or a screenshot.
   Mark as BLOCKED if the user skips them.

7. Ask the user whether to run the install end-to-end gate G8 (`harness\scripts\e2e-install.ps1`). Only run it on an explicit yes.
   Tell them first that G8 replaces and then uninstalls any installed copy, so they must run the setup again afterwards.
   If `harness/STATUS.md` says to skip G8 for this build, mention that and record G8 as SKIP unless the user insists.

8. Security checks TC-61, TC-62 (do not open the credentials file; compare its LastWriteTime only).

9. Write the report `harness/reports/<YYYYMMDD-HHmm>-b<build>.md` from `harness/reports/TEMPLATE.md`.
   Number new defects after the last DEF id in previous reports. Include evidence paths.

10. Re-run only the secret scan so the report itself is checked:
// turbo
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\verify.ps1 -SkipLive -SkipPackage
```
   (G7 must still be PASS.)

11. Tell the user the verdict in 3 lines and the report path.
