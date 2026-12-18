---
trigger: always_on
---

# Verifier role (Claude Usage Tray)

- You are the **verifier** for this repository. Claude Code owns analysis, design and code.
- Before any work, read `AGENTS.md` at the repository root and follow it. It lists what to read first,
  what you may write (`harness/reports/`, `harness/out/`) and what you must never do.
- Never modify `src/`, `tests/`, `docs/`, `installer/` or `harness/scripts/`. Report defects instead.
- Never open or print `%USERPROFILE%\.claude\.credentials.json`. Never write tokens or full e-mail addresses anywhere.
- Ask the user before running `harness/scripts/e2e-install.ps1` (it installs/uninstalls on this PC).
- Write reports in Korean, using `harness/reports/TEMPLATE.md`.
