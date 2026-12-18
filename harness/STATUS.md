# STATUS

| 항목 | 값 |
|---|---|
| 상태 | **Ready for verification** |
| 빌드 | b5 (v1.0.0) — 2026-12-18 |
| 작성 | Claude Code |
| 설치 파일 | `artifacts\installer\UsageTray-Setup-1.0.0.exe` (49.3 MB, package.ps1로 재생성) |
| 최신 보고서 | `harness/reports/20261203-1637-b2.md` (PASS(조건부), 새 결함 0, DEF-001 해결 확인) |
| 이전 보고서 | `harness/reports/20261203-1547-b1.md` (FAIL, DEF-001) |
| macOS판 | **mac-b6 — Ready for verification** (U-06: 개발 빌드가 로그인 항목을 가져감, U-07: 우클릭 메뉴의 첫 항목이 가려짐, 보이는 이름 변경). 이 문서 맨 아래 "macOS판" 절 |

## b5 변경 요약 (공개 준비, ADR-015)

| 구분 | 변경 | 근거 |
|---|---|---|
| 앱 | 보이는 이름을 "Usage Tray for Claude Code"로 변경: 메인 창 제목, 머리글 "Usage Tray", 트레이 툴팁·풍선 알림 제목, 패널 창 제목. 실행 파일 속성의 제품 이름·회사(freehoon)·저작권 | ADR-015 |
| 설치 | 이름·게시자·바로가기 이름 변경, 설치 파일 `UsageTray-Setup-<버전>.exe`. 예전 이름의 바로가기를 설치 때 지움. `AppId`·설치 폴더·실행 파일·자동 실행 값은 그대로라 b4 설치본 위에 업그레이드된다 | ADR-015 |
| 하네스 | G4 기준 이미지를 Claude 앱 화면 캡처에서 이 앱의 카드 렌더링 `harness/reference/panel-golden.png`로 교체(맥 `verify.sh`도). `package.ps1`·`verify.ps1`·`e2e-install.ps1`의 설치 파일 이름과 바로가기 경로 변경 | ADR-015 |
| 저장소 | `LICENSE`(MIT, freehoon) 추가, 공개용 `README.md`와 화면 캡처 `docs/images/` | ADR-015 |

카드·패널 레이아웃은 바꾸지 않았다. 새 기준 이미지는 교체 직전에 옛 기준과 비교해 G4를 통과한 렌더링이다(284x258, 바 y=71/143/215, 색 `#181818`/`#454545`/`#0078D4`).

## Claude가 직접 확인한 것 (b5)

| 항목 | 결과 |
|---|---|
| `verify.ps1 -SkipLive -SkipPackage` (이름 변경 후, 옛 기준 이미지) | G1–G4, G7 PASS. G4 284x258로 b4와 같음 |
| `verify.ps1 -SkipLive` (새 기준 이미지, 2026-12-18 10:33) | G1–G5, G7 PASS. G2 63개, G5 `UsageTray-Setup-1.0.0.exe` 49.3 MB, 메모리 백그라운드 127 MB / 메인 창 154 MB(기준 200) |
| 실행 파일 속성 | 제품 `Usage Tray for Claude Code`, 회사 `freehoon`, 저작권 `Copyright © 2026 freehoon` |
| 메인 창 (예시 데이터) | 제목 표시줄 "Usage Tray for Claude Code", 머리글 "Usage Tray" (`docs/images/windows-main.png`) |
| 설치본 업그레이드(b4 → b5) | 미확인. 사용자가 설치할 때 확인: 설정(새로고침 간격·자동 실행) 유지, 시작 메뉴에 새 이름 바로가기 하나만 남음 |

## 검증 요청 범위 (b5)

- 자동 게이트 G1–G7(새 기준 이미지로 G4)
- TC-24(툴팁 첫 줄 "Usage Tray"), TC-30(메인 창 제목·머리글), TC-50·TC-53(설치 프로그램 이름, 새 이름의 바로가기 생성·삭제). TC-50·53은 G8이라 사용자 승인 때만
- `harness/reference/`에 Claude 앱 화면 캡처가 없고, 저장소에 실제 계정 정보가 없는지(G7 + 눈으로)

## b4 변경 요약 (지난 빌드)

| 구분 | 변경 | 근거 |
|---|---|---|
| 앱 | 조회할 때 토큰이 만료돼 있으면 설치된 Claude Code(`claude -p /usage`)를 창 없이 한 번 실행해 Claude Code가 자기 토큰을 갱신하게 하고, 같은 조회 안에서 바로 다시 읽는다. 실패하면 b3과 같은 만료 안내, 2·4·8·16·30분 간격으로 재시도(수동 새로고침은 즉시) | 사용자 보고 U-04, FR-17, ADR-014, 설계 §3.4 |
| Core | `Credentials/ClaudeCodeCli`(실행 파일 찾기·옵션), `Credentials/TokenRenewer`(재시도 간격·성공 판단), `UsageProbe`에 연결. `--selftest`는 전과 같이 읽기만 한다 | — |
| 앱 | `Services/ClaudeCodeRunner`: 프로세스 실행. 강제 종료하지 않고, 출력은 버린다 | 설계 §3.4 |
| 로그 | `Claude Code run: …` 줄 추가. `Usage state:`의 `detail`에 `renewal=…`가 붙는다 | TC-15 판정 근거 |
| 체크리스트 | TC-14(A), TC-15(M) 추가. TC-61에 FR-17이 동작한 경우의 주의 추가 | — |

## 해결한 문제 (b4)

| ID | 심각도(추정) | 내용 | 조치 |
|---|---|---|---|
| U-04 | S2 | 사용자 보고(2026-12-16): PC를 켠 직후 사용량을 읽어 오지 못함. 설치본 로그(2026-12-04~16)의 자동 시작 14번 중 7번이 `TokenExpired`로 시작했고, 앱 시작 후 3~58분 뒤 Claude Code가 토큰을 갱신하고서야 값이 나왔다. 시작 직후 네트워크 오류는 0건 | FR-17. **실제로 만료된 토큰이 갱신되는지는 아래 "Claude가 직접 확인한 것 (b4)" 참고** |

## Claude가 직접 확인한 것 (b4, 참고용 — 판정은 검증자 몫)

| 항목 | 결과 |
|---|---|
| `verify.ps1 -SkipLive` (b4 최종 코드, 2026-12-16 14:01) | G1–G5, G7 PASS. G2 63개(`TokenRenewalTests` 포함), G5 메모리 백그라운드 128 MB / 메인 창 155 MB(기준 200) |
| `claude -p /usage` 단독 실행 (2.1.332) | 4.1초, 턴 0, 토큰 0, 비용 0, 세션 파일 없음 |
| `ClaudeCodeRunner`로 실제 Claude Code 실행 (토큰이 유효한 상태) | `Completed (exit=0, 3.3 s)`, 창 없음, 실행 중 다시 부르면 `StillRunning`, 자격 증명 파일 변화 없음 |
| 실제로 만료된 토큰의 갱신 | **확인됨 (설치본 로그, 2026-12-17·18 부팅)**. 두 번 모두 자동 시작 후 `Claude Code run: Completed (exit=0, 4.1 s / 3.9 s)` → 5초 안에 `Usage state: Ok (… detail=renewal=Renewed)`. 12-18에는 자격 증명 파일이 06:57:11(Claude Code 실행 중)에 바뀌었다. 앞서 12-16 15:05의 만료 시각 시험은 다른 Claude Code가 먼저 갱신해 판정 불가였다 |

## 검증 요청 범위 (b4)

- **U-04**: TC-14(A), TC-15(M — b4 설치 후 사용자가 다음 날 PC를 켤 때 확인)
- 회귀: 자동 게이트 G1–G7, TC-10(만료 안내), TC-60 ~ TC-62. 화면 코드는 바꾸지 않았다
- G8은 b3과 같은 이유로 건너뛴다(설치본 사용 중, 설치 관련 변경 없음)
- 아래 b3 범위(U-01 등)는 아직 검증 전이므로 함께 본다

## b3 변경 요약

| 구분 | 변경 | 근거 |
|---|---|---|
| 앱 | 트레이 우클릭 메뉴의 선택(마우스 올림) 배경을 렌더러가 직접 `#0078D4`로 칠하고, 선택 항목 글자·체크를 흰색으로. 전에는 하늘색 시스템 강조색 위에 밝은 글자라 읽기 어려웠다 | 사용자 보고 U-01, 설계 §5.5 |
| 앱 | 메뉴 구성 코드를 `TrayIconController.BuildMenu`로 분리(실제 앱과 스냅샷이 같은 메뉴를 쓴다). 동작 변화 없음 | — |
| 검증 훅 | `--snapshot <png> --target traymenu`: 메뉴를 "지금 새로고침" 선택·자동 실행 체크 상태로 PNG 렌더링(화면에 띄우지 않음) | ADR-006, 설계 §8 |
| 게이트 | G3 스냅샷 10 → 11장(`traymenu.png`). TC-23을 V+M으로 | 체크리스트 |
| 체크리스트·워크플로 | 런타임 점검 후 앱 종료를 개발 빌드 경로의 프로세스로 한정. 사용자가 설치본을 쓰는 중에도 검증할 수 있게 | 운영 |

## 해결한 문제 (b3)

| ID | 심각도(추정) | 내용 | 조치 |
|---|---|---|---|
| U-01 | S3 | b2 설치본 사용자 확인: 우클릭 메뉴 항목에 마우스를 올리면 하늘색 배경에 흰 글자가 돼 읽기 어려움(사용자 스크린샷). 원인: WPF 앱에서는 WinForms 비주얼 스타일이 꺼져 있어 `ToolStripProfessionalRenderer`가 색표(`#333333`) 대신 시스템 강조색으로 칠함 | 선택 배경을 직접 칠함. 스냅샷 픽셀: 선택 `#0078D4`, 배경 `#202020` |

> U-01은 검증 보고서가 아니라 사용자 확인에서 나온 문제라 DEF 번호 대신 U 번호를 붙였다. 검증자가 DEF로 관리하려면 다음 보고서에서 번호를 매기면 된다.

## Claude가 직접 확인한 것 (b3, 참고용 — 판정은 검증자 몫)

| 항목 | 결과 |
|---|---|
| `verify.ps1 -SkipLive` (b3 최종 코드) | G1–G5, G7 PASS. G3 11장, G5 메모리 백그라운드 128 MB / 메인 창 154 MB (기준 200) |
| `traymenu.png` | 메뉴 220×104, "지금 새로고침" 행 `#0078D4` 배경 + 흰 글자, 나머지 `#202020`, 자동 실행 체크 표시 |

## 검증 요청 범위 (b3)

- **U-01**: TC-23 — V(`traymenu.png`) + M(실제 메뉴에서 항목에 마우스 올리기)
- 회귀: 자동 게이트 G1–G7, TC-01 ~ TC-12, TC-20, TC-34, TC-40, TC-41, TC-60 ~ TC-62
- 사용자 확인 결과 표(아래)를 반영하고, 아직 미확인인 수동 항목은 사용자에게 요청
- **G8은 이번에는 건너뛴다**: 사용자가 설치본을 실제로 쓰는 중이고, G8은 설치본을 덮어쓴 뒤 제거한다. b3에는 설치 관련 변경이 없고 b2에서 G8 PASS. 사용자가 원하면 실행하되, 끝난 뒤 설치 파일로 다시 설치해야 한다고 알릴 것
- 런타임 점검 뒤 앱을 끌 때는 체크리스트의 명령(개발 빌드 경로만 종료)을 쓴다. 설치본 프로세스(`%LOCALAPPDATA%\Programs\ClaudeUsageTray`)는 끄지 않는다

## 사용자 확인 결과 (검증자 참고용 — 판정과 보고서 반영은 Antigravity)

- 환경: 이 PC에 실제 설치(`%LOCALAPPDATA%\Programs\ClaudeUsageTray`), 실제 계정·실제 설정 폴더. TC-21~23은 b2 설치본(16:30 빌드), TC-24부터는 b3 설치본(17:06 빌드)
- 전달: 사용자가 Claude Code 대화에서 알려 준 결과를 Claude가 옮겨 적음

| TC | 결과 | 확인 시각 | 사용자 메모 |
|---|---|---|---|
| TC-21 | OK | 2026-12-03 16:51 | 패널이 잘 열림 |
| TC-22 | OK | 2026-12-03 16:51 | 깜빡임 없음 |
| TC-23 | 메뉴 OK / 선택 색 문제 → U-01 (b3에서 수정, b3 설치본으로 재확인 필요) | 2026-12-03 17:00 | 메뉴 4개 잘 나옴. 항목에 마우스를 올리면 하늘색 음영에 글자가 하얘져 안 보임(스크린샷 있음) |
| TC-23 (재확인) | OK — U-01 해결 확인 | 2026-12-03 17:48 | 메뉴 선택 색이 진한 파랑으로 잘 보임 (b3 설치본) |
| TC-24 | OK | 2026-12-03 17:45 | 트레이 아이콘에 마우스를 올리면 툴팁이 보이고, 아이콘의 파란 링도 잘 보임 (b3 설치본) |
| TC-30 | OK | 2026-12-03 17:49 | 메인 창 제목 표시줄이 어두움 (b3 설치본) |
| TC-31 | OK | 2026-12-03 17:52 | X를 누르면 트레이로 숨음. 첫 숨김 알림은 16:46(b2 설치 직후 첫 숨김)에 나갔고 Windows 알림 센터에 남아 있음을 사용자가 확인. 설정 파일 `TrayHintShown: true`(16:46:30 저장)와 일치. 이후에는 설계대로 다시 뜨지 않음 |
| TC-32 | OK | 2026-12-03 17:55 | 자동 실행 토글이 잘 동작. 앱 로그 `AutoStart set to False/True/False`(17:54:58~17:55:16)와 HKCU Run 값이 함께 바뀜. 이어서 사용자가 다시 켬: 로그 `AutoStart set to True`(17:55:45), Run 값이 설치본 exe `--background`를 가리킴(Claude 확인) |
| TC-33 | OK | 2026-12-03 17:55 | 새로고침 간격 변경이 재실행 뒤에도 유지됨(사용자 확인). 현재 값은 5분(`settings.json` 17:52:58 저장) |
| TC-42 | OK | 2026-12-03 17:59 | 패널 값이 사용량 페이지 값과 같음 (b3 설치본, 실제 계정). 검증자의 `--selftest` 대조는 별도 |
| TC-54 | 로그상 자동 시작 OK, 화면은 미확인 | 2026-12-16 | b3 설치본 로그에 부팅 후 자동 시작이 14번 있고 모두 `background=True`(2026-12-04~16). 창 없이 트레이 아이콘만 나오는지는 사용자에게 확인 |
| TC-15 | 로그상 OK, 화면은 미확인 | 2026-12-17, 12-18 | b4 설치본. 두 번의 부팅 모두 `background=True` 시작 → `Claude Code run: Completed` → 첫 `Usage state:`가 `Ok`(`detail=renewal=Renewed`), 시작 후 5초. 콘솔 창이 깜빡이지 않았는지와 패널에 만료 안내가 없었는지는 사용자에게 확인. 참고: 같은 로그의 12-18 10:16~10:17 `fixture=True` 시작 3줄은 README 캡처용 예시 실행이다 |
| TC-13, TC-25 | 미확인 | — | 확인되는 대로 추가. TC-13은 검증자가 R로 실행 가능, TC-25는 작업표시줄을 옮길 수 있을 때만 |

## 다음 계획

- **macOS판**: `mac-b3` 검증 PASS(조건부), 이 맥에 설치해 사용 중. 아래 "macOS판" 절
- **배포 보류**: Anthropic 약관(구독 자격 증명의 외부 사용 금지) 때문에 공개·판매는 Anthropic 허가 답변을 받을 때까지 보류. GitHub 저장소는 비공개 유지(자세한 내용은 위 문서 §2)

## 지난 빌드 기록

- **b3**: 트레이 메뉴 선택 색 수정(U-01). 검증 전
- **b2**: DEF-001(메모리) 해결 — 단일 파일 압축 끔(ADR-005), 소프트웨어 렌더링(ADR-007), NFR-04 200 MB(ADR-008, 사용자 결정). G5 메모리 측정·G8 E9 추가, G7 오탐 수정, 대체 검증 절차. 검증 결과 PASS(조건부), G1–G8 PASS
- **b1**: 최초 구현. 검증 결과 FAIL(DEF-001)

## 알려진 제약 (결함 아님)

- 사용량 API는 비공개라 형식이 바뀔 수 있다 → ParseError 문구로 표시(ADR-001)
- 앱은 토큰을 직접 갱신하지 않는다(ADR-002). Claude Code CLI가 없는 PC에서는 Claude Code를 오래 실행하지 않으면 "토큰 만료"와 함께 마지막 값이 표시된다(ADR-014)
- 투명 창(패널)은 ClearType 대신 회색조 글꼴 렌더링을 쓴다(WPF `AllowsTransparency` 제약) → 참조 이미지의 색 번짐과 다를 수 있음
- 코드 서명이 없어 설치 시 SmartScreen 경고가 뜰 수 있다(ADR-005)
- 배율이 다른 보조 모니터에서는 메인 창이 약간 흐릴 수 있다(ADR-004)
- 메모리는 PC마다 다르다. 보안 프로그램이 모든 프로세스에 DLL을 주입하는 PC에서는 수십 MB 더 나올 수 있다(ADR-008)
- 셸이나 스크립트에서 앱을 띄우면 Windows 포커스 제한 때문에 메인 창이 다른 창 뒤에 뜰 수 있다. 사용자가 직접 실행할 때는 앞에 뜬다

## 열린 결함

없음 (U-01은 b3에서 수정, 사용자가 b3 설치본에서 해결 확인 — 검증자 판정 대기. U-04는 b4에서 수정 — 설치본 확인 대기)

---

# macOS판

| 항목 | 값 |
|---|---|
| 상태 | **Ready for verification** |
| 빌드 | mac-b6 (v1.0.0) — 2026-12-18, 2026-12-19 보완(U-07, 보이는 이름 변경). 2026-12-19부터 새 저장소(`usage-tray-for-claude-code`)에서 작업 |
| 작성 | Claude Code (맥북 세션) |
| 산출물 | `artifacts/mac/ClaudeUsageTray.app`, `artifacts/mac/ClaudeUsageTray-1.0.0-mac.zip` (436 KB, `harness/scripts-mac/package.sh`로 재생성) |
| 최신 보고서 | `harness/reports/20261218-0815-mac-b5.md` (PASS(조건부), 새 결함 0, U-05 해결 확인, G6 포함 G1~G7 PASS) |
| 이전 보고서 | `harness/reports/20261205-0815-mac-b4.md` (PASS(조건부), U-03 해결), `harness/reports/20261205-0012-mac-b3.md` (PASS(조건부), U-02 해결), `harness/reports/20261204-2356-mac-b2.md` (PASS(조건부), DEF-002 해결), `harness/reports/20261204-2346-mac-b1.md` (PASS(조건부), DEF-002(S4)) |
| 검증 방법 | Antigravity에서 `/verify-mac` (`.agent/workflows/verify-mac.md`), 체크리스트 `harness/verification-checklist-mac.md` |
| 개발 환경 | macOS 27.2.1(2026-12-19 기준. mac-b1 때는 27.0.1), Apple 실리콘(arm64), Xcode Command Line Tools(Swift 6.4). Xcode 본체는 쓰지 않는다 |

## mac-b6 변경 요약

| 구분 | 내용 | 근거 |
|---|---|---|
| 앱 | 응용 프로그램 폴더에 설치된 앱만 로그인 항목 API(`SMAppService`)를 쓴다. 그 밖의 위치(개발 빌드)에서는 조회·등록·해제를 모두 건너뛰고 `--selftest`의 `autoStart.status`를 `notInstalledCopy`로 보고한다. 설치본의 동작은 바뀌지 않았다 | U-06, ADR-011 보완, 설계 §10.3 |
| 앱 | 우클릭 메뉴를 띄우는 위치를 메뉴 막대 아래로 맞춤. 메뉴 윗변은 아이콘 아래 4pt와 메뉴 막대 아래 1pt 중 더 낮은 쪽(`StatusItemController.menuDrop`). 2026-12-19 보완 | U-07, 설계 §10.4 |
| 게이트 | G5에 "개발 빌드 셀프테스트의 `autoStart.status`가 `notInstalledCopy`" 추가(빈 설정 폴더로 실행하므로 API 호출 없음) | — |
| 체크리스트 | MTC-55(A) 추가: 전체 검증 전후로 로그인 항목의 URL·Generation이 그대로인지. MTC-23(M)에 "첫 항목이 가려지지 않음" 추가 | — |
| 앱 | 보이는 이름을 Windows판과 같게 바꿈: 메인 창 제목·종료 메뉴·앱 표시 이름 "Usage Tray for Claude Code", 머리글·툴팁 "Usage Tray". 번들 ID, 앱 폴더·실행 파일 이름, 설정·캐시·로그 폴더는 그대로. 2026-12-19 보완 | ADR-015, 설계 §10.4 |
| 문서 | 맥 화면 캡처 4장을 `docs/images/mac-*.png`에 추가(예시 계정·예시 사용량, 개발 빌드 `--fixture`). README의 macOS 절에 넣음 | 사용자 요청(2026-12-19) |

## 해결한 문제 (mac-b6)

| ID | 심각도(추정) | 내용 | 조치 |
|---|---|---|---|
| U-06 | S2 | 2026-12-18 08:22 재시동 뒤 로그인 때 설치본 대신 개발 빌드(`artifacts/mac/ClaudeUsageTray.app`)가 켜짐(`installed=false`). 로그인 항목의 URL이 개발 빌드 경로였다. 개발 빌드는 빌드할 때 지워지고 검증 스크립트가 종료시키므로, 쓰던 앱이 꺼지거나 자동 실행이 끊길 수 있다 | 원인: 개발 빌드가 `SMAppService.mainApp.status`를 읽으면 시스템이 로그인 항목을 그 빌드로 옮긴다(G6의 `--selftest`). 개발 빌드가 이 API를 부르지 않게 함. 로그인 항목은 설치본을 다시 실행해 되돌림 |
| U-07 | S3 | macOS 27.2.1에서 아이콘을 우클릭하면 메뉴의 첫 항목 "사용량 창 열기"가 스크롤 화살표 아래로 가려짐(2026-12-19 캡처 3회 연속). 메뉴 윗변이 메뉴 막대에 걸치면 시스템이 메뉴를 내리지 않고 스크롤시킨다 | 메뉴 윗변을 메뉴 막대 아래 1pt보다 높지 않게 계산해 띄움. 수정 뒤 캡처에서 네 항목이 모두 보임(`docs/images/mac-menu.png`). 설치본에는 2026-12-19 08:21 재설치로 반영 |

## mac-b5 변경 요약 (지난 빌드)

| 구분 | 내용 | 근거 |
|---|---|---|
| 앱 | 조회할 때 토큰이 만료돼 있으면 설치된 Claude Code(`claude -p /usage`)를 창 없이 한 번 실행해 Claude Code가 자기 토큰을 갱신하게 하고, 같은 조회 안에서 키체인을 다시 읽는다. 실패하면 전과 같은 만료 안내, 2·4·8·16·30분 간격으로 재시도(수동 새로고침은 즉시) | U-05, FR-17, ADR-014, 설계 §10.9 |
| 앱 | 네트워크 오류면 1분 뒤 한 번 더 조회. 다음 주기가 2분 안이면 하지 않음. 잠자기에서 깨면 재시도 횟수를 처음으로 돌림(2026-12-18 보완) | FR-11(맥), 설계 §10.10 |
| Core | `ClaudeCodeCli`, `TokenRenewer`, `ClaudeCodeRunner`, `NetworkRetry`. `--selftest`는 전과 같이 읽기만 한다 | — |
| 로그 | `Claude Code run: …`, `Network error: one retry in 60 s`, `Usage state:`의 `detail`에 `renewal=…` | MTC-15·16 판정 근거 |
| 하네스 | 맥 스크립트가 항상 Command Line Tools로 빌드하고(`DEVELOPER_DIR`), SDK 버전을 못 읽으면 빌드를 실패로 끝낸다. `xcode-select`가 Xcode로 바뀐 뒤 앱의 SDK 표기가 비는 문제가 있었다 | ADR-009 |
| 테스트·체크리스트 | `TokenRenewalTests`, `ClaudeCodeRunnerTests`. MTC-14(A), MTC-15(M), MTC-16(R) 추가, MTC-61에 FR-17 주의 추가 | — |

## 해결한 문제 (mac-b5)

| ID | 심각도(추정) | 내용 | 조치 |
|---|---|---|---|
| U-05 | S2 | 설치본 로그(2026-12-04~17): 만료 상태가 네 번, 약 10시간·39시간·31시간·4일 15시간 이어져 그동안 이전 값만 보임(Windows U-04와 같은 원인) | FR-17. **실제로 만료된 토큰의 갱신은 미확인**(MTC-15) |

## mac-b4 변경 요약 (지난 빌드)

| 구분 | 내용 | 근거 |
|---|---|---|
| 앱 | 로그인 실행 판단에 "콘솔 로그인 후 120초 안에 시작"을 더함(`UsageCore/LoginSession`). 전에는 시작 Apple 이벤트의 `keyAELaunchedAsLogInItem`만 봤는데, 설치본에서 재로그인했을 때 이 표시가 오지 않아 메인 창이 열렸다 | U-03, ADR-011, 설계 §10 |
| 로그 | 시작할 때 `Login launch check (event=…, sinceLogin=…s, session=…)`를 남김. MTC-54 판정 근거 | — |
| 테스트 | `LoginSessionTests` 5개(창 안·경계·utmpx 초 단위 오차·로그인 시각 없음) | — |
| 체크리스트 | MTC-54에 판단 방식 주석 | — |

## 해결한 문제 (mac-b4)

| ID | 심각도(추정) | 내용 | 조치 |
|---|---|---|---|
| U-03 | S3 | 사용자 재로그인(2026-12-05 07:18, 07:30) 뒤 설치본 로그: `Menu bar app started (quiet=false, loginItem=false, installed=true)` → `Main window shown`. 앱은 로그인할 때 자동으로 켜졌지만 메인 창이 열렸다(FR-10 위반). `who`의 콘솔 로그인 07:30, 앱 시작 07:30:57 | Apple 이벤트 또는 로그인 후 120초 안 시작이면 창 없이 시작. 설치본에서 확인하려면 재설치(사용자 승인) 후 재로그인이 필요 |

> U-03은 사용자 확인 뒤 Claude가 로그에서 찾았다. 앞서 사용자가 "모두 OK"라고 한 MTC-54와 로그가 달라 아래 표에 고쳐 적었다.

## mac-b3 변경 요약 (지난 빌드)

| 구분 | 내용 | 근거 |
|---|---|---|
| 앱 | 우클릭(control+클릭) 메뉴를 `NSMenu.popUp`으로 아이콘 바로 아래에 직접 띄움. 전에는 클릭 동안만 메뉴를 붙이고 `performClick`으로 다시 눌렀는데, macOS 27에서는 그 동작이 클릭 처리를 한 번 더 불러 메뉴 대신 패널이 열렸다 | U-02, 설계 §10.4 |
| 검증 훅 | `--show-menu`: 시작 직후 우클릭 메뉴를 띄움. 로그 `Status menu shown (items=…)` / `Status menu closed` | 설계 §10.7 |
| 체크리스트 | MTC-23을 R+M으로: `--show-menu` 좌표·로그(R) + 실제 우클릭(M) | — |

## 해결한 문제 (mac-b3)

| ID | 심각도(추정) | 내용 | 조치 |
|---|---|---|---|
| U-02 | S2 | 사용자 확인(설치본 mac-b1): 아이콘을 우클릭해도 메뉴 4개가 나오지 않고 사용량 패널이 열림(스크린샷) | 메뉴를 직접 띄움. 개발 빌드 `--show-menu`에서 메뉴 창 layer 101, x=1174, y=34(메뉴 막대 아래), 133×121, 패널 창 없음, 로그 `Status menu shown (items=6)` (Claude 확인) |

> U-02는 검증 보고서가 아니라 사용자 확인에서 나와 Windows의 U-01처럼 U 번호를 붙였다. 검증자가 DEF로 관리하려면 다음 보고서에서 번호를 매기면 된다.

## mac-b2 변경 요약 (지난 빌드)

| 구분 | 내용 | 근거 |
|---|---|---|
| 앱 | 미로그인 안내 문구의 `/login`이 `/` 뒤에서 줄바꿈되지 않게 함. 화면에 보내는 문구에서만 `/` 뒤에 보이지 않는 단어 결합 문자(U+2060)를 넣는다(`MainViewModel.keepCommandsTogether`). Core 문구는 Windows와 같게 둔다 | DEF-002 |
| 체크리스트 | §2.3에 "샌드박스가 아닌 일반 터미널 권한으로 실행" 전제 추가. MTC-34는 설치본 로그(읽기만) 또는 2분 간격 5분 이상 실행으로 확인하도록 명시 | mac-b1 보고서 §6 제안 |

## 해결한 결함 (mac-b2)

| ID | 심각도 | 내용 | 조치 |
|---|---|---|---|
| DEF-002 | S4 | `main-not-logged-in.png`에서 "…claude를 실행해 /" 뒤 줄바꿈, 다음 줄에 "login 하세요." | 줄바꿈 금지 문자 삽입. 스냅샷에서 "실행해 /login 하세요."가 한 줄에 붙어 나옴(Claude 확인) |

## mac-b1 변경 요약 (지난 빌드)

| 구분 | 내용 | 근거 |
|---|---|---|
| 앱 | Windows판과 같은 기능을 Swift(AppKit + SwiftUI)로 새로 구현. 메뉴 막대 아이콘(사용률 링 + 퍼센트), 사용량 패널(참조 이미지와 같은 카드), 메인 창(ACCOUNT / USAGE / SETTINGS), 로그인 시 자동 실행, 단일 인스턴스 | 요구사항 §8, 설계 §10, ADR-009 |
| Core | `mac/Sources/UsageCore`: 경로, 자격 증명(키체인 → 파일 순), 계정, API 클라이언트, 파서, 포매터, `UsageProbe`. Windows Core와 같은 규칙·같은 픽스처·같은 기대값 | ADR-010 |
| 자격 증명 | 키체인 항목 `Claude Code-credentials`를 **읽기만** 한다. 없으면 `~/.claude/.credentials.json` | ADR-002, ADR-010 |
| 자동 실행 | `SMAppService.mainApp`(시스템 설정 › 일반 › 로그인 항목). 설치본 첫 실행 때 한 번 켠다 | ADR-011 |
| 배포 형태 | 개인용 빌드: ad-hoc 서명한 `.app`과 zip. Apple 실리콘 전용 | ADR-012 |
| 맥 스타일 조정 | 패널은 메뉴 막대 아이콘 아래로 내려옴, 우클릭 메뉴는 시스템 메뉴, 메뉴 막대에 퍼센트 숫자(FR-16), ⌘Q/⌘R/⌘W, Dock 아이콘 없음 | ADR-013 |
| 검증 훅 | `--selftest`, `--snapshot <png> --target card\|flyout\|main`, `--fixture`, `--simulate`, `--now`, `--tz`, `--show-flyout` | 설계 §10.7 |
| 검증 도구 | `panel-measure`(참조 이미지 픽셀 비교), `window-info`(실행 중인 창의 좌표. 화면 기록 권한이 필요 없다) | 설계 §10.1 |
| 하네스 | `harness/scripts-mac/`(build, test, verify, package, install, uninstall), 체크리스트 MTC-01~62, 워크플로 `/verify-mac` | `docs/00-harness.md` §7 |

## Claude가 직접 확인한 것 (참고용 — 판정은 검증자 몫)

| 항목 | 결과 |
|---|---|
| `verify.sh --skip-live` (mac-b6 + U-07 + 이름 변경, 새 저장소, 2026-12-19 08:30경) | G1~G5, G7 PASS. G2 60개, **G4는 새 기준 이미지 `panel-golden.png`(Windows 렌더링)와 비교해 PASS**(284×259, 바 y=71·143·215, 색 일치), G5 유휴 85 MB / 메인 창 98~99 MB, zip 436 KB, `dev build login item untouched=1`, G7 13개 파일(문서를 고친 뒤 한 번 더 돌려 같은 결과). 끝난 뒤 로그인 항목 URL `/Applications/…`, Generation 18 그대로 |
| 이름 변경 확인 (2026-12-19, 개발 빌드 `--fixture`, 창 캡처) | 메인 창 제목 "Usage Tray for Claude Code", 머리글 "Usage Tray"(`docs/images/mac-main.png`). 툴팁과 시스템 설정 › 로그인 항목의 이름은 보지 못했다(M 항목, 설치본을 바꾼 뒤 확인) |
| `verify.sh --skip-live` (mac-b6 + U-07 보완, 예전 저장소, 2026-12-19 07:50경) | G1~G5, G7 PASS. G2 60개, G4 284×259, G5 유휴 85 MB / 메인 창 98 MB, `dev build login item untouched=1`, G7 58개 파일. 끝난 뒤 로그인 항목 URL `/Applications/…`, Generation 18 그대로 |
| U-07 수정 확인 (2026-12-19, 개발 빌드 `--show-menu`, 메뉴 창만 캡처) | 수정 전 3회 모두 첫 항목이 화살표로 가려짐. 수정 뒤 2회 모두 사용량 창 열기 / 지금 새로고침 / 로그인 시 자동 실행 / 종료가 보임. 실제 우클릭은 하지 않았다(M 항목) |
| 재설치 (2026-12-19 08:21, 사용자 승인, `install.sh`) | 설치 전 갱신용 Claude Code 프로세스 없음 확인. 설치본과 개발 빌드의 실행 파일 일치(`cmp`), 서명 검증 통과, 로그 `Menu bar app started (quiet=false, loginItem=false, installed=true)` → `Usage state: Ok (limits=3, http=200)`. 로그인 항목 URL·Generation 18 그대로 |
| `verify.sh --skip-live` (mac-b6, 2026-12-18 08:40경) | G1~G5, G7 PASS. G2 60개, G5 유휴 85 MB / 메인 창 98 MB, `dev build login item untouched=1`, G7 57개 파일 |
| U-06 원인 실험 (`sfltool dumpbtm`, 읽기 전용 관찰) | 설치본 실행 → URL `/Applications/…`, Generation 16. 개발 빌드 픽스처 실행 → 변화 없음. 수정 전 개발 빌드 `--selftest`(빈 설정 폴더, API 호출 없음) → URL이 개발 빌드 경로로, Generation 17 |
| U-06 수정 확인 | 설치본을 다시 실행해 URL `/Applications/…`, Generation 18. 그 뒤 `verify.sh --skip-live` 전체와 개발 빌드 `--selftest`를 돌려도 URL·Generation 18 그대로. 셀프테스트 `autoStart: {enabled: false, status: notInstalledCopy}` |
| `verify.sh --skip-live` (mac-b5 최종 코드·스크립트, 2026-12-17 20시경) | G1~G5, G7 PASS. G2 60개, G4 284×259, G5 유휴 86 MB / 메인 창 99 MB, 앱의 SDK 표기 27.2, zip 436 KB, G7 41개 파일 |
| `ClaudeCodeRunner`로 실제 Claude Code 실행 (2.1.337, 토큰이 유효한 상태) | `Completed (exit=0, 1.9 s)`. 단독 실행 실측은 턴 0, 토큰 0, 비용 0, 키체인 `mdat` 변화 없음. 다시 하려면 `CUT_LIVE_CLI=1 harness/scripts-mac/test.sh` |
| 앱이 먼저 끝났을 때 (시험용 앱) | 자식 프로세스는 별도 그룹으로 남아 끝까지 실행됨 |
| 네트워크 재시도 (MTC-16) | `NetworkError`(19:46:04.3) → `one retry in 60 s` → `Ok`(19:47:04.6) |
| 실제로 만료된 토큰의 갱신 (MTC-15) | **확인 (2026-12-18, 설치본 로그)**: 03:42 백그라운드 깨어남에서 만료를 발견해 Claude Code 실행 → 맥이 11초 뒤 다시 잠들어 프로세스가 멈춤 → 03:59 다음 깨어남에서 `Claude Code run: Completed (exit=0, 1013.8 s)` → `Usage state: Ok (limits=3, http=200, detail=renewal=Renewed)`. 1013.8초는 `pmset` 기록의 잠든 시간(1013초)과 같다. 강제 종료하지 않아 갱신이 끝까지 됐고, Claude Code는 로그인 상태 그대로(07:47에 이 세션이 정상 동작) |
| 네트워크 재시도, 잠자기 뒤 (설치본 로그 2026-12-18) | 06:30~07:34 백그라운드 깨어남에는 네트워크가 없어 `URLError -1009`가 8번. 06:32의 오류가 재시도 한 번을 썼고, 07:44:52에 사용자가 맥을 연 직후(07:44:57)의 오류에는 재시도가 예약되지 않았다 → 깨어날 때 횟수를 돌리도록 보완. 보완한 빌드를 2026-12-18 07:54에 설치(사용자 승인). 잠자기 뒤 동작은 다음에 맥을 열 때의 로그로 확인 |
| 재설치 (사용자 승인, 2026-12-05 07:37) | `/Applications`에 mac-b4 설치, 실행 중. 손으로 연 시작이라 로그 `Login launch check (event=false, sinceLogin=414s, session=false)`, `quiet=false`, 메인 창 표시(정상). MTC-54는 다음 재로그인 때 확인 |
| `verify.sh --skip-live` (mac-b4 최종 코드, 2026-12-05 07:36) | G1~G5, G7 PASS. G2 45개(`LoginSessionTests` 5개 추가), G4 284×259, G5 유휴 84 MB / 메인 창 97 MB, zip 436 KB, G7 29개 파일. G5 실행 로그 `Login launch check (event=false, sinceLogin=288s, session=false)`: 콘솔 로그인 시각을 읽어 경과 시간을 맞게 계산했다(07:30 로그인) |
| `verify.sh --skip-live` (mac-b2 최종 코드, 2026-12-04 23:54) | G1~G5, G7 PASS. G2 40개, G4 284×259, G5 유휴 82 MB / 메인 창 95 MB, G7 22개 파일. `main-not-logged-in.png`에서 "실행해 /login 하세요."가 한 줄 |
| `verify.sh --skip-live` (mac-b1 최종 코드, 2026-12-04 23:16) | G1 PASS(경고 0, arm64) / G2 PASS(40개) / G3 PASS(10장) / G4 PASS(284×259, 바 y=71·143·215, 색 `#181818`·`#454545`·`#0078D4`) / G5 PASS(zip 372 KB, 유휴 83 MB, 메인 창 96 MB, 두 번째 실행 exit 0) / G7 PASS(10개 파일) |
| G6 실제 셀프테스트 (같은 날 앞선 실행, 그 뒤 Core 변경 없음) | PASS: `status: Ok`, 한도 3개, `credentials.source: keychain`, 요금제 Max 5x, 이메일 마스킹됨 |
| 패널 위치 (MTC-20) | 화면 1728×1117에서 x=1105, y=39, 284×293. 메뉴 막대 아이콘 가운데 아래 6pt. 7초 뒤에도 그대로 떠 있음 |
| 슬라이드 (MTC-21) | 약 180ms 동안 alpha 0→1, y 29→39 |
| 오류 패널 (MTC-13) | `--simulate NetworkError`에서 높이 338, 위쪽 y는 그대로(아래로만 늘어남) |
| 메인 창 (MTC-30) | 420×799~803, 화면 가운데 부근 |
| 실제 모드 | 로그 `Usage state: Ok (limits=3, http=200)`. RSS 86 MB(유휴) / 99 MB(메인 창), 유휴 CPU 0.0% |
| 보안 (MTC-61, 62) | 앱 실행 전후 키체인 항목의 `mdat` 동일. `mac/Sources`에 `refreshToken`·키체인 쓰기 API 없음 |
| 설치 (사용자 승인, 23:25) | `/Applications/ClaudeUsageTray.app` 실행 중. 로그 `AutoStart set to true (status enabled)`, `installed=true`, `Usage state: Ok (limits=3, http=200)`. `settings.json`의 `AutoStartInitialized: true`. MTC-50·51의 앱 쪽 근거이며, 경고창·알림 표시 여부는 사용자 확인 대상 |
| 사용량 API 호출 횟수 | 이 세션에서 3회(셀프테스트 1, 실제 모드 실행 1, 설치본 첫 실행 1) |

## 검증 요청 범위 (mac-b6)

- **U-06**: MTC-55(A) — 전체 `verify.sh`(G6 포함) 전후로 로그인 항목 URL·Generation 비교. G5의 `dev build login item untouched=1`
- **U-07**: MTC-23(R+M) — 개발 빌드에서 아이콘을 우클릭해 네 항목이 모두 보이는지(첫 항목 위에 스크롤 화살표가 없어야 함). 기대 모습은 `docs/images/mac-menu.png`
- **이름 변경(ADR-015)**: MTC-30(메인 창 제목·머리글), MTC-24(툴팁 "Usage Tray"), MTC-01·G4(새 기준 이미지와 비교). 검증은 새 저장소 폴더(`~/projects/usage-tray-for-claude-code`)에서 한다
- 회귀: 자동 게이트 G1~G7, MTC-32(설치본의 자동 실행 스위치는 전처럼 동작. 사용자 확인 필요), MTC-41(`autoStart.status`가 이제 `notInstalledCopy`인 것이 정상), MTC-54
- 설치본(`/Applications`)은 2026-12-19 08:21에 사용자 승인으로 다시 설치한 mac-b6(U-06·U-07 포함)이다. 예전 저장소에서 만든 빌드라 이름 변경은 들어 있지 않다(예전 이름으로 보이는 것이 정상). **다시 설치하거나 제거하지 말 것**
- 런타임 점검 뒤에는 전처럼 개발 빌드 경로의 프로세스만 종료한다

## 검증 요청 범위 (mac-b5, 참고)

- **U-05**: MTC-14(A), MTC-15(M — 2026-12-18 설치본 로그에 근거가 있다. 아래 "사용자 확인 결과"와 `~/Library/Logs/ClaudeUsageTray/app.log`의 03:59 줄)
- **FR-11**: MTC-16(R)
- 회귀: 자동 게이트 G1~G7, MTC-10(만료 안내), MTC-13, MTC-34, MTC-60 ~ MTC-62. 화면 코드는 바꾸지 않았다
- 앱이 실행한 `claude` 프로세스를 강제 종료하지 말 것. 키체인 항목이나 만료 시각을 바꿔 시험하지 말 것(로그인이 끊길 수 있다)

## 검증 요청 범위 (mac-b4, 참고)

- **U-03**: MTC-54 — 개발 빌드에서는 재로그인을 할 수 없다. 대신 (1) G2의 `LoginSessionTests` 통과, (2) 개발 빌드를 그냥 실행했을 때 로그 `Login launch check (event=false, sinceLogin=<120보다 큰 값>s, session=false)`와 `quiet=false`(손으로 연 경우에는 창이 뜬다)를 확인한다. 설치본에서의 최종 확인(M)은 사용자가 재설치·재로그인한 뒤 `~/Library/Logs/ClaudeUsageTray/app.log`의 `loginItem=true`, `quiet=true`, `Main window shown`이 없음
- 회귀: 자동 게이트 G1~G7, MTC-01 ~ MTC-12, MTC-30(메인 창. 시작 경로를 건드렸다)
- 사용자 확인 결과 표(아래)를 반영한다. MTC-54는 mac-b4 설치본 재로그인(07:39) 로그로 OK

## 검증 요청 범위 (mac-b3, 참고)

- **U-02**: MTC-23 — R(`--show-menu`, 체크리스트 명령) + M(설치본에서 실제 우클릭). 사용자 승인으로 2026-12-05 00:08에 mac-b3를 `/Applications`에 다시 설치했다(`verify.sh --skip-live` 통과 후)
- 회귀: 자동 게이트 G1~G7, MTC-01 ~ MTC-12, MTC-20(패널 위치. 메뉴 코드와 같은 파일을 고쳤다)
- 사용자 확인 결과 표(아래)를 반영한다

## 검증 요청 범위 (mac-b2, 참고)

- **DEF-002 재검증**: MTC-11 (`harness/out/snapshots/main-not-logged-in.png`에서 `/login`이 한 줄)
- 회귀: 자동 게이트 G1~G7, MTC-01 ~ MTC-12
- mac-b1에서 PASS한 R·A 항목(MTC-13 R, 20, 21, 30 R, 34, 40, 41, 60~62)은 mac-b2에서 패널·창·Core를 건드리지 않았으므로 다시 하지 않아도 된다
- M 항목(아래 "사용자 확인 결과" 표 참고)과 설치 항목에 대한 규칙은 아래 mac-b1 범위와 같다
- 설치본(`/Applications`)은 mac-b1 코드다. DEF-002 수정을 설치본에서 보려면 사용자 승인 후 `install.sh`로 다시 설치해야 한다

## 검증 요청 범위 (mac-b1, 참고)

- 자동 게이트 G1~G7 (`harness/scripts-mac/verify.sh`. G6에서 실제 API를 1회 호출한다)
- V: MTC-01 ~ MTC-12 (스냅샷과 참조 이미지 비교)
- R: MTC-13, MTC-20, MTC-21, MTC-30 (좌표와 로그로 판정. `screencapture`는 화면 기록 권한이 없으면 실패하며 결함이 아니다)
- A: MTC-34, MTC-40, MTC-41, MTC-60 ~ MTC-62
- M: MTC-22 ~ MTC-25, MTC-31 ~ MTC-35, MTC-42 — 아래 "사용자 확인 결과" 표를 먼저 보고, 비어 있는 항목은 사용자에게 요청
- **설치 항목(MTC-50 ~ MTC-54)은 사용자 승인 후에만**. 사용자 승인으로 2026-12-04 23:25에 설치했다(사용 중이므로 `install.sh`를 다시 돌리거나 `uninstall.sh`를 실행하지 말 것). MTC-53(제거)은 사용자가 원할 때만
- 런타임 점검 뒤에는 개발 빌드 경로의 프로세스만 종료한다(체크리스트의 `pkill -f "$APP"`)

## 사용자 확인 결과 (검증자 참고용 — 판정과 보고서 반영은 Antigravity)

| TC | 결과 | 확인 시각 | 사용자 메모 |
|---|---|---|---|
| MTC-24 | OK (스크린샷) | 2026-12-05 00:03 | 설치본(mac-b1). 메뉴 막대에 링 아이콘과 `23%`, 패널 값 Session 23% / Weekly 79% / Fable 95%(빨간 바) |
| MTC-23 | 문제 → U-02 (mac-b3에서 수정, 재설치 후 재확인 필요) | 2026-12-05 00:03 | "우클릭했을 때 4개의 메뉴가 나오지 않고 사용량만 나와" |
| MTC-23 (재확인) | OK — U-02 해결 확인 | 2026-12-05 00:10 | "응 4개 메뉴가 열려" (mac-b3 설치본) |
| 그 밖의 수동 항목 | 사용자 말: "저 내용(우클릭 메뉴)만 빼면 다 되는 것 같아" | 2026-12-05 00:06 | 어느 항목을 해 봤는지는 따로 말하지 않았다. 검증자는 항목별로 다시 묻는다(MTC-22, 25, 31~35, 42, 50~54) |
| MTC-22, 31, 32, 33, 35, 42 | OK (사용자 말 "모두 OK") | 2026-12-05 07시대 | mac-b3 설치본. Claude가 제시한 항목별 목록(패널 열고 닫기·Esc / 퍼센트가 Claude 앱과 같음 / 닫기 버튼 / 새로고침 간격 유지 / ⌘R·⌘Q)에 대한 답. 로그 근거: `AutoStart set to false` → `true`(07:14:55, 07:15:01, MTC-32), 07:18 재시작 |
| MTC-54 | **실패 → U-03** (mac-b4에서 수정, 재설치·재로그인 후 재확인 필요) | 2026-12-05 07:18, 07:30 | 사용자는 "모두 OK"라고 했지만 로그는 두 번 모두 `quiet=false, loginItem=false` 뒤 `Main window shown`. 자동 실행 자체는 됐다(로그인 직후 시작) |
| MTC-54 (재확인) | OK — U-03 해결 (로그 근거) | 2026-12-05 07:39 | mac-b4 설치본, 사용자 재로그인. 로그 `Login launch check (event=false, sinceLogin=3s, session=true)` → `Menu bar app started (quiet=true, loginItem=true, installed=true)`, `Main window shown` 없음. Apple 이벤트 표시는 이번에도 오지 않았고 로그인 시각 판단으로 잡혔다 |
| MTC-15 | OK (로그 근거) | 2026-12-18 07:45 | mac-b5 설치본. 사용자 말: "8시간 후 다시 들어와서 확인해 봤어 잘 나오는거 같아". 로그 03:59 `Claude Code run: Completed (exit=0, 1013.8 s)` → `renewal=Renewed`. 사용자가 패널을 연 07:45:39에는 네트워크 오류 안내가 보였고(패널 높이 321) 07:46:09에 정상 값으로 바뀌었다 |
| MTC-25 | 해당 없음 | — | 보조 모니터 없음 |

## 알려진 제약 (결함 아님)

- 사용량 API가 비공개인 점, 토큰을 갱신하지 않는 점은 Windows판과 같다(ADR-001, ADR-002)
- ad-hoc 서명이라 **다른 맥으로 옮기면** Gatekeeper가 막는다(시스템 설정 › 개인정보 보호 및 보안 › "그래도 열기"). 이 맥에서 빌드해 설치한 앱은 경고 없이 열린다(ADR-012)
- Apple 실리콘 전용. 인텔 슬라이스(`UNIVERSAL=1`)는 빌드 경고가 나고 실행 확인을 못 했다(ADR-012)
- 어두운 화면만 있다. 밝은 모드용 색은 없다(Windows판과 같음)
- `CLAUDE_CONFIG_DIR`를 쓰는 환경에서의 키체인 항목 이름 규칙은 확인하지 못했다. 항목을 못 찾으면 파일로 넘어간다
- Command Line Tools의 `swift test`가 Swift Testing 매크로 플러그인 경로를 가끔 빠뜨린다. 스크립트(`swift_test_run`)가 경로를 직접 넘긴다. `swift test`를 손으로 실행했을 때 `plugin for module 'TestingMacros' not found`가 나오면 `harness/scripts-mac/test.sh`를 쓴다

## 열린 결함

U-06, U-07은 mac-b6에서 수정, 검증 대기. 그 밖에 없음 (DEF-002는 mac-b2, U-02는 mac-b3, U-03은 mac-b4, U-05는 mac-b5 보고서에서 해결 확인)

## 다음 계획

- mac-b6: Antigravity 검증 대기. 2026-12-18의 검증은 Antigravity 사용 한도로 중단돼 보고서가 없다(자동 게이트 결과만 남음). 검증은 새 저장소 폴더에서 한다
- 설치본은 2026-12-19 08:21에 다시 설치한 mac-b6(U-06·U-07 포함, 예전 이름). 새 이름을 넣으려면 새 폴더에서 다시 설치해야 한다(사용자 승인 후). 로그인 항목은 `/Applications`, Generation 18 그대로
- 맥판 정식 공개(Releases에 zip)는 검증 보고서 뒤에 사용자와 정한다(예정: 2026-12-21 이후)
- 남은 확인: 설치본에서 아이콘을 우클릭해 메뉴 네 항목이 모두 보이는지(MTC-23, 사용자)
- 남은 확인: 잠자기에서 깬 직후 네트워크 오류가 나면 1분 뒤 재시도하는지(설치본 로그의 `Network error: one retry in 60 s`)
- 처리하지 않은 문제는 `docs/WORKLOG.md` 맨 위 표에 있다

