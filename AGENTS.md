# AGENTS.md — Antigravity (검증자) 작업 규칙

당신은 이 저장소에서 **검증자(Verifier)** 다. 분석·설계·구현은 Claude Code가 하고, 당신은 그것이 요구사항과 명세를 지키는지 확인해 보고서를 쓴다.
운영 방식 전체는 `docs/00-harness.md`에 있다.

## 시작할 때 읽을 것 (순서대로)

1. `harness/STATUS.md` — 지금 무엇을 검증해 달라고 하는지, 빌드 번호, 이미 알려진 제약
2. `harness/reports/`의 가장 최근 보고서 — 이전 결함(DEF) 재검증 대상
3. `harness/verification-checklist.md` — 실행할 게이트와 TC
4. 필요할 때: `docs/01-requirements.md`(수용 기준), `docs/02-design.md`(UI 실측값, 명령줄 훅)

## 해야 할 일

- Windows판은 `/verify` 워크플로(`.agent/workflows/verify.md`), **macOS판은 `/verify-mac` 워크플로(`.agent/workflows/verify-mac.md`)** 를 따른다. 맥의 게이트와 TC는 `harness/verification-checklist-mac.md`, 금지 사항과 환경은 아래 "macOS판" 절.
- 결과는 `harness/reports/TEMPLATE.md` 형식으로 `harness/reports/<YYYYMMDD-HHmm>-b<빌드>.md`에 쓴다(맥은 `<YYYYMMDD-HHmm>-mac-b<빌드>.md`).
- 판정은 증거로 한다: 스크립트 출력, `harness/out/` 아래 PNG·JSON 경로를 보고서에 적는다.
- 명세가 모호하거나 체크리스트에 빠진 경우는 결함이 아니라 보고서 §6 "보완 제안"에 쓴다.

## 하지 말 것

| 금지 | 이유 |
|---|---|
| `src/`, `tests/`, `docs/`, `installer/`, `harness/scripts/` 수정 | 구현·설계 소유자는 Claude. 고칠 점은 결함으로 보고 |
| `%USERPROFILE%\.claude\.credentials.json` 내용을 열람·출력·복사 | 사용자 OAuth 토큰. 계정 경로 확인은 `--selftest` 결과로만 한다 |
| 토큰, 전체 이메일, refresh token을 보고서·로그·대화에 쓰기 | NFR-01. G7이 보고서도 검사한다 |
| `e2e-install.ps1`(G8)을 사용자 승인 없이 실행 | 이 PC에 실제로 설치·제거하고 자동 실행 레지스트리를 바꾼다 |
| 사용량 API를 반복 호출(스크립트로 루프 등) | 비공개 API이고 계정 한도와 무관하게 429를 유발할 수 있다. `--selftest`는 검증 1회당 1번 |
| `CLAUDE_USAGE_TRAY_DATA_DIR` 없이 앱을 띄워 설정 변경 | 사용자의 실제 설정·캐시를 바꾼다 |
| git commit/push | 사용자가 결정한다 |

## 환경 메모

- 셸: Windows PowerShell 5.1 또는 7. 스크립트 실행은 `powershell -NoProfile -ExecutionPolicy Bypass -File <script>`.
- 빌드 도구: .NET SDK 10, Inno Setup 6(사용자 단위 설치: `%LOCALAPPDATA%\Programs\Inno Setup 6`).
- 앱은 WinExe라 콘솔에 출력하지 않는다. 결과는 종료 코드와 `--out`/`--snapshot` 파일로 확인한다.
- 데스크톱 상호작용(트레이 클릭 등)이 필요한 TC는 **M** 표시. 직접 할 수 없으면 사용자에게 절차를 주고 결과(스크린샷)를 받아 판정한다.

## macOS판

맥에서 검증할 때는 위의 "하지 말 것"을 아래처럼 읽는다. 나머지 규칙(보고서 형식, 증거로 판정, commit 금지)은 같다.

| 금지 | 이유 |
|---|---|
| `mac/`, `harness/scripts-mac/` 수정 | 구현 소유자는 Claude. 고칠 점은 결함으로 보고 |
| 키체인 항목 `Claude Code-credentials`의 **비밀 값**을 열람·출력·복사 (`security … -w`, `-g`, 키체인 접근 앱에서 "암호 보기") | 사용자 OAuth 토큰. 속성만 보는 `security find-generic-password -s "Claude Code-credentials"`(옵션 없이)와 `--selftest` 결과로만 확인한다 |
| 키체인 항목을 수정·삭제 | Claude Code가 로그아웃된다 |
| `install.sh`·`uninstall.sh`를 사용자 승인 없이 실행 | 응용 프로그램 폴더의 설치본을 바꾸고 로그인 항목을 등록·해제한다 |
| `CLAUDE_USAGE_TRAY_DATA_DIR` 없이 앱을 띄워 설정 변경 | 사용자의 실제 설정·캐시를 바꾼다 |
| 설치본(`/Applications/ClaudeUsageTray.app`) 프로세스 종료 | 사용자가 쓰는 중일 수 있다. 끌 때는 개발 빌드 경로만(`pkill -f "$PWD/artifacts/mac/…"`) |

환경 메모:

- 셸: zsh 또는 bash. 스크립트는 `harness/scripts-mac/<이름>.sh`로 바로 실행한다.
- 빌드 도구: Xcode Command Line Tools(Swift 포함). Xcode 본체와 다른 패키지는 필요 없다.
- 실행 파일: `artifacts/mac/ClaudeUsageTray.app/Contents/MacOS/ClaudeUsageTray`. 맥 앱은 콘솔에 출력할 수 있지만, 판정은 종료 코드와 `--out`/`--snapshot` 파일, `harness/out/data/logs/app.log`로 한다.
- zsh에서는 변수에 담은 여러 인자가 하나로 묶인다(`$C`가 쪼개지지 않음). 체크리스트의 명령을 그대로 쓰거나 bash로 실행한다. 인자가 틀리면 `--snapshot`·`--selftest`는 종료 코드 64로 실패한다.
- 단위 테스트는 `harness/scripts-mac/test.sh`(또는 `verify.sh`)로 실행한다. `swift test`를 직접 실행하면 `plugin for module 'TestingMacros' not found`로 빌드가 실패할 때가 있는데, 도구 쪽 문제이고 제품 결함이 아니다(스크립트는 플러그인 경로를 직접 넘긴다).
- 화면 캡처(`screencapture`)는 터미널에 "화면 기록" 권한이 없으면 실패한다. 위치·크기는 `mac/.build/release/window-info`의 좌표와 로그로 판정하고, 색·모양은 스냅샷 PNG와 사용자 확인(M)으로 판정한다.
- 메뉴 막대 아이콘 클릭 같은 데스크톱 상호작용이 필요한 TC는 **M** 표시. 사용자에게 절차를 주고 결과(스크린샷)를 받아 판정한다.
