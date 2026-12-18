# 00. 하네스 엔지니어링 운영 방식

이 프로젝트는 **두 에이전트의 역할을 나누고, 그 사이를 파일로 된 계약(문서·스크립트·보고서)으로 잇는** 방식으로 개발한다.
에이전트가 대화 기억에 기대지 않고 저장소 안의 파일만 보고도 같은 판단을 내리게 하는 것이 목표다.

## 1. 역할

| 역할 | 담당 | 소유(쓰기 권한) | 읽기 |
|---|---|---|---|
| 분석·설계·구현 | **Claude Code** | `docs/`, `src/`, `tests/`, `installer/`, `harness/scripts/`, `harness/fixtures/`, `harness/STATUS.md`, `CLAUDE.md`, `AGENTS.md` | 전부 |
| 검증 | **Antigravity** | `harness/reports/`, `harness/out/`(실행 산출물) | 전부 |
| 결정 | **사용자** | 요구사항 확정, 결함 우선순위, 설치형 E2E 실행 승인 | 전부 |

- Antigravity는 제품 코드를 고치지 않는다. 결함은 재현 절차와 증거를 담아 보고서로 남긴다.
- Claude는 보고서의 결함 ID(`DEF-###`)를 기준으로 고치고, `harness/STATUS.md`에 해결 내역을 적는다.

## 2. 루프

```
 ┌──────────────────────────── Claude Code ────────────────────────────┐
 │ 1. 최신 보고서(harness/reports/) 읽기 → DEF 목록 파악               │
 │ 2. 설계 변경이면 docs/ 먼저 갱신 → 코드·테스트 수정                  │
 │ 3. build.ps1 + test.ps1 통과 확인                                    │
 │ 4. harness/STATUS.md 갱신: 빌드 번호, 변경 요약, 해결 DEF, 검증 요청 범위 │
 └───────────────────────────────┬─────────────────────────────────────┘
                                 ▼  (STATUS.md: "Ready for verification")
 ┌──────────────────────────── Antigravity ────────────────────────────┐
 │ 5. /verify 워크플로 실행 (.agent/workflows/verify.md)                │
 │    - 자동 게이트 G1–G7: harness/scripts/verify.ps1                   │
 │    - 시각 비교: snapshots vs reference                              │
 │    - 수동/런타임 체크: verification-checklist.md의 TC                 │
 │    - (사용자 승인 시) G8 설치 E2E: e2e-install.ps1                    │
 │ 6. harness/reports/<날짜>-b<빌드>.md 작성 (TEMPLATE.md 형식)          │
 └───────────────────────────────┬─────────────────────────────────────┘
                                 ▼
                           1번으로 돌아감
```

## 3. 계약 파일

| 파일 | 내용 | 작성자 |
|---|---|---|
| `docs/01-requirements.md` | FR/NFR와 수용 기준 | Claude |
| `docs/02-design.md` | 구조, API 계약, UI 실측값, 명령줄 훅 | Claude |
| `docs/03-decisions.md` | ADR | Claude |
| `harness/verification-checklist.md` | TC ↔ FR/NFR 추적표, 실행 방법, 기대 결과 (Windows) | Claude (Antigravity가 보완 제안 가능) |
| `harness/verification-checklist-mac.md` | 같은 내용의 macOS판(MTC) | Claude (Antigravity가 보완 제안 가능) |
| `harness/STATUS.md` | 현재 빌드 상태와 검증 요청 | Claude |
| `harness/reports/*.md` | 검증 결과, DEF 목록 | Antigravity |
| `harness/out/verify-result.json` | 자동 게이트 결과(기계 판독용) | verify.ps1 (macOS: verify.sh) |
| `harness/reference/panel-golden.png` | UI 기준 이미지(이 앱의 카드 렌더링, G4 비교 대상) | Claude(`--snapshot`, ADR-015) |
| `harness/fixtures/*.json` | 테스트·검증 공용 데이터 | Claude |

## 4. 검증을 쉽게 만드는 장치 (ADR-006)

| 장치 | 왜 필요한가 |
|---|---|
| `--snapshot` | 트레이 클릭 없이 패널·메인 창을 PNG로 받아 기준 이미지와 비교 |
| `measure-panel.ps1` | "비슷해 보인다" 대신 크기·바 위치·색상을 수치로 판정 |
| `--fixture` / `--simulate` | 토큰 만료, 미로그인, 429 같은 상태를 마음대로 재현 |
| `--show-flyout` + `capture-screen.ps1` | 실제 창이 작업표시줄 위 올바른 위치에 뜨는지, 슬라이드되는지 캡처 |
| `--selftest` | 실제 계정 경로 전체(파일 → API → 파싱)를 창 없이 1회 실행하고 JSON으로 결과 확인 |
| `CLAUDE_USAGE_TRAY_DATA_DIR` | 검증 중 사용자 실제 설정·캐시·로그를 건드리지 않음 |
| G7 비밀 스캔 | 산출물·로그·보고서에 토큰이 새지 않았는지 기계적으로 확인 |

## 5. 대체 검증 (Antigravity를 쓸 수 없을 때)

Antigravity가 실행되지 않으면(모델 API 429 반복 등) 사용자 결정으로 **Claude Code가 띄운 별도 검증 에이전트**가 대신 검증한다.

- 구현 대화와 맥락을 공유하지 않는 새 에이전트로 띄우고, `AGENTS.md`와 `.agent/workflows/verify.md`를 그대로 따르게 한다. 금지 사항(제품 코드 수정, 자격 증명 파일 열람, G8 무단 실행, API 반복 호출, commit)도 같다.
- 검증 에이전트는 사용자에게 직접 물을 수 없으므로 수동 TC(M)와 G8은 `BLOCKED`로 두고, 사용자가 할 절차를 보고서에 적는다. 구현 쪽 Claude가 그 절차를 사용자에게 전달하고 결과를 받으면 보고서에 덧붙인다.
- 보고서 머리말의 작성자를 `Claude 검증 에이전트 (Antigravity 대체)`로 적는다. 다음 빌드부터 Antigravity가 다시 되면 원래 루프로 돌아간다.
- 같은 회사 모델이 만들고 검증하는 셈이라 독립성이 약하다. 판정 근거는 스크립트 출력과 `harness/out/`의 PNG·JSON 같은 기계적 증거를 우선한다.

## 6. 결함 심각도

| 등급 | 기준 | 예 |
|---|---|---|
| S1 | 데이터 손상·보안·크래시·설치 불가 | 토큰이 로그에 기록됨, Claude Code 로그아웃 유발 |
| S2 | 핵심 기능 오동작 | 퍼센트가 틀림, 패널이 화면 밖에 뜸, 자동 실행 안 됨 |
| S3 | 기능은 되지만 명세와 다름 | 여백·색상이 참조와 다름, 문구 오류 |
| S4 | 개선 제안 | 애니메이션 속도 취향 |

## 7. macOS판

역할과 루프는 같다. 달라지는 것만 적는다.

| 항목 | Windows | macOS |
|---|---|---|
| 소스 | `src/`, `tests/`, `installer/` | `mac/` |
| 스크립트 | `harness/scripts/*.ps1` | `harness/scripts-mac/*.sh` |
| 체크리스트 / 워크플로 | `verification-checklist.md` / `.agent/workflows/verify.md` | `verification-checklist-mac.md` / `.agent/workflows/verify-mac.md` |
| 빌드 번호 / 보고서 | `b<N>` / `<날짜>-b<N>.md` | `mac-b<N>` / `<날짜>-mac-b<N>.md` |
| 결함 번호 | `DEF-###`을 두 플랫폼이 이어서 쓴다 | 같음 |
| 화면 검증 | `--show-flyout` + `capture-screen.ps1` | `--show-flyout` + `window-info`(창 좌표). 터미널에 화면 기록 권한이 없어도 된다 |
| 픽셀 비교 | `measure-panel.ps1` | `panel-measure` (같은 측정, 같은 허용 오차) |
| 설치 E2E | `e2e-install.ps1` (G8) | `install.sh` / `uninstall.sh` + 수동 TC. 사용자 승인 후에만 |

`harness/STATUS.md`는 한 파일에 두 플랫폼의 절을 따로 둔다. 픽스처(`harness/fixtures/`)와 기준 이미지는 함께 쓴다.
