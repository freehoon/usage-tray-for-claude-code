# SPEC — Usage Tray for Claude Code 사양서

확정된 내용만 적는다. 검토 중인 안·논의 과정은 `docs/WORKLOG.md`, 만든 이력은 `docs/HISTORY.md`에 있다.
이 문서는 사양의 **입구**다. 하네스(검증 체크리스트·스크립트)가 참조하는 세부 사양은 아래 세 문서에 그대로 두고, 여기에는 한눈에 볼 요약과 위치만 적는다. 세 문서와 이 문서가 다르면 세 문서가 맞고, 이 문서를 고친다.

| 세부 문서 | 내용 |
|---|---|
| `docs/01-requirements.md` | 요구사항 FR/NFR 원문. §8은 macOS판에서 달라지는 점 |
| `docs/02-design.md` | 설계, API 계약, UI 실측값, 명령줄 옵션. §10은 macOS판 |
| `docs/03-decisions.md` | 설계 결정(ADR-001~014) |

## 1. 제품

Claude Code 구독 사용량(5시간 세션, 주간 전체, 모델별 주간 한도)을 Windows 트레이 / macOS 메뉴 막대에서 기준 이미지(`harness/reference/panel-golden.png`)와 같은 카드로 보여 주는 상주 앱.

| | Windows판 | macOS판 |
|---|---|---|
| 코드 | `src/` (C# .NET 10, WPF + WinForms) | `mac/` (Swift, AppKit + SwiftUI) |
| 지원 환경 | Windows 10 1809+ / 11, x64 | macOS 13 이상(권장 최신), Apple 실리콘 |
| 배포 | Inno Setup 설치 파일(사용자 단위) | 개인용 빌드: ad-hoc 서명 `.app`, `install.sh` |
| 로그인 정보 | `%USERPROFILE%\.claude\.credentials.json` | 키체인 `Claude Code-credentials`, 없으면 `~/.claude/.credentials.json` |
| 자동 실행 | HKCU Run `--background` | 로그인 항목(`SMAppService`) |
| 현재 빌드 | b5 | mac-b6 |

버전(1.0.0)·픽스처(`harness/fixtures/`)·요구사항은 두 판이 함께 쓴다.

## 2. 기능 (FR)

| ID | 내용 |
|---|---|
| FR-01~04 | 사용량 API의 `limits`를 순서대로 표시. 항목 이름(Session (5hr) / Weekly (7 day) / {모델} limit), 퍼센트, 진행 바, 리셋 문구("Resets at 5:30 PM" / "Resets Mon, Dec 7 at 4:00 PM") |
| FR-05 | 트레이(메뉴 막대) 아이콘에 5시간 사용률 링, 툴팁에 요약 |
| FR-06 | 좌클릭 → 패널. Windows는 작업표시줄 쪽에서 슬라이드, 맥은 아이콘 바로 아래로 짧게 내려옴. 바깥 클릭·재클릭·Esc로 닫힘 |
| FR-07 | 우클릭 메뉴: 사용량 창 열기 / 지금 새로고침 / 자동 실행(체크) / 종료 |
| FR-08 | 메인 창(ACCOUNT / USAGE / SETTINGS). 닫으면 숨김(종료 아님). 맥은 Dock 아이콘 없음, ⌘W/⌘R/⌘Q |
| FR-09 | 계정 정보: 이름·이메일·조직·플랜, 로그인 상태 |
| FR-10 | 로그인 시 창 없이 시작(맥은 시작 Apple 이벤트 또는 로그인 후 120초 안 시작으로 판단). 설치 시(맥은 설치본 첫 실행 시) 기본 켬 |
| FR-11 | 자동 새로고침 기본 5분(1/2/5/10/15분) + 수동. 패널을 열 때 1분 넘게 지났으면 갱신. 맥은 네트워크 오류면 1분 뒤 한 번 더 조회 |
| FR-12 | 오류(미로그인, 토큰 만료, 401, 403, 429, 네트워크, 서버, 형식)를 한국어로 안내. 마지막 정상 값은 "오래된 데이터"로 표시 |
| FR-13 | 단일 인스턴스. 다시 실행하면 기존 메인 창이 앞으로 |
| FR-14 | 관리자 권한 없는 설치·제거. 제거 시 자동 실행·캐시 삭제, 설정은 남김 |
| FR-15 | 검증 훅: `--selftest`, `--snapshot`, `--fixture`, `--simulate`, `--show-flyout` (맥은 `--now`, `--tz`도) |
| FR-16 | 맥 전용: 메뉴 막대 아이콘 옆에 5시간 사용률 숫자. 설정에서 끔 |
| FR-17 | 토큰이 만료돼 있으면 설치된 Claude Code를 창 없이 실행해 갱신하게 한 뒤 바로 다시 조회. 실패하면 FR-12의 만료 안내, 2~30분 간격으로 재시도 |

## 3. 비기능 (NFR)

| ID | 내용 |
|---|---|
| NFR-01 보안 | 토큰은 **읽기만** 한다(파일·키체인에 쓰지 않음). refresh token을 읽거나 보내지 않는다. 토큰을 로그·화면·파일·오류 메시지에 남기지 않는다. 보고서 출력의 이메일은 마스킹 |
| NFR-02 API 부하 | 자동 최소 1분, 수동 10초 간격. 429는 `Retry-After`, 없으면 지수 백오프(최대 30분) |
| NFR-03 견고성 | API 형식이 바뀌어도 죽지 않고 "형식 오류"로 표시 |
| NFR-04 자원 | 유휴 CPU ≈ 0%. 메모리: Windows 작업 집합 200 MB 이하, 맥 RSS 150 MB 이하 |
| NFR-06 시작 | 2초 안에 아이콘 표시, 캐시된 값 즉시 표시 |
| NFR-07 개인정보 | 앱의 외부 전송은 Anthropic 사용량 API 호출뿐(FR-17로 실행한 Claude Code는 스스로 접속). 설정·캐시·로그는 로컬에만 |

## 4. 화면 기준

- 사용량 카드와 패널 하단 문구는 영어(기준 이미지와 같게), 계정·설정·오류 안내는 한국어.
- 카드: 폭 284, 높이 259(오류 없음, 3개 항목), 바 y=71/143/216 ±3, 색 `#181818`(배경) / `#454545`(바 바탕) / `#0078D4`(바). 다크 고정, 모서리 8.

## 5. 검증 구조 (하네스)

- 구현은 Claude Code, 검증은 Antigravity. 운영 방식은 `docs/00-harness.md`.
- 게이트: G1 빌드, G2 단위 테스트, G3 스냅샷, G4 기준 이미지 비교, G5 패키지·메모리, G6 실제 계정 셀프테스트(API 1회), G7 비밀 값 검사. Windows는 G8(설치·제거)까지.
- 체크리스트: Windows `harness/verification-checklist.md`(TC-##), 맥 `harness/verification-checklist-mac.md`(MTC-##).
- 빌드 상태와 검증 요청 범위는 `harness/STATUS.md`, 검증 결과는 `harness/reports/`.

## 6. 범위 밖과 제약

- 앱이 토큰을 직접 갱신하지 않는다. 만료되면 Claude Code CLI를 실행해 갱신하게 하고(ADR-014), CLI가 없는 컴퓨터에서는 사용자가 Claude Code를 한 번 실행해야 다시 조회된다.
- 밝은 모드 화면은 없다.
- 공개: GitHub 저장소 `usage-tray-for-claude-code`, MIT 라이선스(저작권자 freehoon). 보이는 이름은 "Usage Tray for Claude Code", 내부 이름은 `ClaudeUsageTray`(ADR-015). Anthropic의 회신은 받지 못했고, README에 비공식 고지와 약관 안내를 둔다. 판매는 하지 않는다.
