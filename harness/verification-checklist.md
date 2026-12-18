# 검증 체크리스트 (Antigravity용)

> 기준 문서: `docs/01-requirements.md`(FR/NFR), `docs/02-design.md`(명세)
> 실행 위치: 저장소 루트. 모든 스크립트는 Windows PowerShell 5.1/7 둘 다 동작한다.
> 종류: **A** 자동(스크립트 판정) · **V** 시각(이미지 보고 판정) · **R** 런타임(앱을 띄워 캡처) · **M** 수동(사람 손이 필요 — 사용자에게 요청)

공통 준비:

```powershell
$env:CLAUDE_USAGE_TRAY_DATA_DIR = "$PWD\harness\out\data"   # 사용자 실제 설정 보호
$exe = "$PWD\src\ClaudeUsageTray\bin\Release\net10.0-windows\ClaudeUsageTray.exe"
```

## 1. 자동 게이트 (verify.ps1)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\verify.ps1
```

| Gate | 내용 | PASS 기준 | 요구사항 |
|---|---|---|---|
| G1 | Release 빌드 | exit 0, 경고 0 | — |
| G2 | 단위 테스트(xUnit) | 실패 0 | FR-01, FR-03, FR-04, FR-12, FR-17, NFR-01, NFR-03 |
| G3 | 스냅샷 11종 렌더링 | 모든 PNG 생성 | FR-02, FR-07, FR-12, FR-15 |
| G4 | 카드 vs 참조 픽셀 비교 | 크기 ±3px, 바 y ±3px, 색 `#181818/#454545/#0078D4` | FR-02 |
| G5 | publish + 설치 파일 + 배포 exe 메모리 | `artifacts\installer\UsageTray-Setup-<ver>.exe` 생성, 배포 exe(픽스처)의 작업 집합이 `--background` 유휴·메인 창 표시 모두 200 MB 미만 | FR-14, NFR-04 |
| G6 | 실제 계정 셀프테스트 | exit 0 (`2`·`3`은 BLOCKED = 환경 문제, 결함 아님) | FR-01, FR-09 |
| G7 | 비밀 스캔 | 산출물·로그·보고서에 토큰 값 없음(필드 이름만 언급하는 것은 허용) | NFR-01 |

## 2. 테스트 케이스

### 2.1 표시 (기준 이미지 일치)

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| TC-01 | V | FR-02 | `harness\out\snapshots\card.png`와 `harness\reference\panel-golden.png`를 나란히 비교 | 제목 "USAGE", 3행(Session (5hr) 14% / Weekly (7 day) 55% / Fable limit 75%), 바 길이 비율, 리셋 문구 "Resets at 5:30 PM", "Resets Mon, Dec 7 at 4:00 PM"이 같다. 글꼴 렌더링(ClearType 색 번짐) 차이는 허용 |
| TC-02 | V | FR-02, 설계 §5.2 | `flyout.png` 확인 | 카드 + 구분선 + 하단 바("Updated …", 새로고침·창 열기 아이콘), 둥근 모서리 8, 그림자 |
| TC-03 | V | FR-08, FR-09 | `main.png` 확인 | ACCOUNT(이름·이메일·조직·플랜·"로그인됨"), USAGE, SETTINGS(자동 실행 토글, 1/2/5/10/15분), 하단 버전·링크 |
| TC-04 | V | FR-03, NFR-03 | `card-critical.png` | 100% 행은 빨간 바, "Cowork limit"(surface 범위), "Monthly credits"(모르는 kind)도 표시, 리셋 시각 없는 행은 빈 줄 없이 접힘 |
| TC-05 | V | FR-01 | `card-legacy.png` | 구버전 응답 → Session 42% / Weekly 61% / Opus limit 12% |
| TC-06 | V | FR-12 | `card-empty.png` | "표시할 사용량 한도 정보가 없습니다." |

### 2.2 오류 상태

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| TC-10 | V | FR-12 | `flyout-token-expired.png` | 이전 값 3행 유지 + 노란 문구 "로그인 토큰이 만료되었습니다…(표시 값: … 기준)" |
| TC-11 | V | FR-09, FR-12 | `main-not-logged-in.png` | 계정 칸 "—", 배지 "로그인 필요", USAGE에 `/login` 안내 |
| TC-12 | V | FR-12, NFR-02 | `card-rate-limited.png` | "요청이 많아 2분 후 다시 시도합니다." |
| TC-13 | R+M | FR-12 | `& $exe --background --fixture harness\fixtures\usage-live-2026-12-03.json --simulate NetworkError --show-flyout` 실행 → 3초 뒤 `capture-screen.ps1 -CornerWidth 500 -CornerHeight 500` → (사용자에게 요청) 10초 뒤 패널의 새로고침 아이콘 클릭 | 처음엔 이전 값 + "사용량 서버에 연결할 수 없습니다" 문구, 새로고침 후 정상 값. 앱은 종료되지 않음 |
| TC-14 | A | FR-17, ADR-014 | G2의 `TokenRenewalTests` | 만료 → Claude Code 실행 → 갱신되면 같은 조회에서 Ok. 실패하면 TokenExpired로 남고 API를 부르지 않음. 재시도 간격 2·4·8·16·30분, 수동 새로고침은 즉시. 실행 파일 찾기에서 데스크톱 앱(`AnthropicClaude`)을 고르지 않음 |
| TC-15 | M | FR-17, FR-10 | b4 설치본에서 PC를 끄고 8시간 넘게 지난 뒤 켠다. Claude Code·Claude 앱은 열지 않는다. 로그(`%LOCALAPPDATA%\ClaudeUsageTray\logs\app.log`, 읽기만)에서 부팅 직후 줄을 본다 | `Claude Code run: Completed`에 이어 첫 `Usage state:`가 `Ok`(`detail=renewal=Renewed`). 패널에 만료 안내가 없고, 콘솔 창이 깜빡이지 않음 |

### 2.3 트레이 · 슬라이드 패널 (런타임)

```powershell
# 패널 자동 열기 + 연속 캡처 (슬라이드 확인)
Start-Process $exe -ArgumentList '--background','--fixture',"`"$PWD\harness\fixtures\usage-live-2026-12-03.json`"",'--show-flyout'
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\capture-screen.ps1 -Out harness\out\screens\slide.png -Frames 40 -IntervalMs 25 -CornerWidth 500 -CornerHeight 450
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\capture-screen.ps1 -Out harness\out\screens\flyout-final.png -DelayMs 800 -CornerWidth 500 -CornerHeight 450
# Stop only the dev build: the user's installed copy (%LOCALAPPDATA%\Programs\ClaudeUsageTray) may be running
Get-Process ClaudeUsageTray -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$PWD\*" } | Stop-Process
```

> **화면 캡처가 안 되는 셸**: `capture-screen.ps1`이 `CopyFromScreen ... "The handle is invalid"`로 실패하면 검증 셸이 대화형 데스크톱 화면을 읽을 수 없는 환경이다(제품 결함 아님).
> 이때 판정을 이렇게 나눈다.
> - **좌표로 판정(PASS/FAIL 가능)**: TC-20, TC-30의 위치·크기. `GetWindowRect` 좌표와 작업 영역(`SystemInformation.WorkingArea`)을 비교해 근거로 적는다.
> - **사용자에게 넘김(M)**: TC-21 슬라이드 동작, TC-30 제목 표시줄 색. 사용자 스크린샷이 없으면 BLOCKED.

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| TC-20 | R | FR-06 | 위 명령 후 `flyout-final.png` (캡처 불가 시 창 좌표) | 패널이 작업표시줄 **바로 위 오른쪽 모서리**에 온전히 보임(작업표시줄을 덮거나 화면 밖으로 잘리지 않음) |
| TC-21 | R | FR-06 | `slide-XX.png` 프레임들 (캡처 불가 시 M) | 앞쪽 프레임에서 패널이 아래(작업표시줄 쪽)에서 위로 이동하며 나타남. 소프트웨어 렌더링(ADR-007)에서도 끊김 없이 260ms 안에 끝남 |
| TC-22 | M | FR-06 | 사용자에게 요청: 트레이 아이콘 좌클릭 → 바깥 클릭 → 아이콘 다시 클릭 두 번 | 열림(슬라이드 인) → 닫힘(슬라이드 아웃) → 한 번 클릭에 다시 열림, 두 번째 클릭에 닫힘. 닫히자마자 다시 열리는 깜빡임 없음 |
| TC-23 | V+M | FR-07, 설계 §5.5 | V: `harness\out\snapshots\traymenu.png`. M: 실제 트레이 아이콘 우클릭 후 항목에 마우스 올리기 | 다크 메뉴: 사용량 창 열기 / 지금 새로고침 / Windows 시작 시 자동 실행(체크 상태가 실제와 일치) / 종료. 선택 항목은 파란 배경(`#0078D4`)에 흰 글자로 읽힘(하늘색 배경 아님) |
| TC-24 | M | FR-05 | 트레이 아이콘에 마우스 올리기 | 툴팁 "Usage Tray" + "Session 15% · Weekly 56% · Fable 75%". 아이콘에 5시간 사용률만큼 파란 호 |
| TC-25 | M | FR-06 | 작업표시줄을 위/왼쪽으로 옮긴 경우(가능하면) | 패널이 해당 모서리에 붙고 그쪽에서 슬라이드 |

### 2.4 메인 창 · 설정

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| TC-30 | R | FR-08 | `Start-Process $exe -ArgumentList '--fixture',"`"$PWD\harness\fixtures\usage-live-2026-12-03.json`""` → 2초 뒤 전체 화면 캡처 | 메인 창이 화면 가운데 다크 제목 표시줄로 표시 |
| TC-31 | M | FR-08 | 메인 창 X 클릭 | 프로세스 유지, 트레이 아이콘 유지, 처음 한 번 풍선 알림 "트레이에서 계속 실행됩니다" |
| TC-32 | M | FR-10 | 자동 실행 토글 끄기/켜기 후 `Get-ItemProperty HKCU:\Software\Microsoft\Windows\CurrentVersion\Run` | 끄면 `ClaudeUsageTray` 값 없음, 켜면 `"…\ClaudeUsageTray.exe" --background` |
| TC-33 | M | FR-11 | 새로고침 간격 2분 선택 → 앱 종료 → `harness\out\data\settings.json` 확인 | `"RefreshIntervalMinutes": 2`, 재실행 시 2분 선택 유지 |
| TC-34 | A | FR-11, NFR-02 | 로그(`harness\out\data\logs\app.log`)에서 `Usage state:` 줄 시간 간격 | 설정 간격대로 기록, 1분 미만 간격 없음 |

### 2.5 단일 인스턴스 · 실제 계정

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| TC-40 | R | FR-13 | 실제 모드로 `$exe` 실행 → 메인 창 닫기 → `$exe` 다시 실행. 설치본이 이미 실행 중이면 그것이 첫 인스턴스가 되므로 `$exe` 한 번 실행으로 판정 | 두 번째 프로세스는 바로 종료, 기존 인스턴스의 메인 창이 앞으로 나옴, 실제 모드 `ClaudeUsageTray` 프로세스 1개 |
| TC-41 | A | FR-01, FR-09 | G6 결과 `harness\out\selftest.json` | `status: Ok`, `limits` 3개 이상, `account.plan` 존재, `emailMasked`가 `x***@domain` 형식, 조직명에 전체 이메일 없음 |
| TC-42 | A | FR-09 | `--selftest` 결과와 Claude 데스크톱 앱 사용량 카드(또는 claude.ai/settings/usage) 비교 | 퍼센트 ±1 이내, 리셋 시각 일치 |

### 2.6 설치 · 제거 (G8) — **사용자 승인 후에만**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\e2e-install.ps1
```

| TC | 요구사항 | 기대 결과 (`harness\out\e2e-install.json`) |
|---|---|---|
| TC-50 | FR-14 | E1–E4: 관리자 권한 없이 설치, exe·Run 값·시작 메뉴 바로가기 생성 |
| TC-51 | FR-10, FR-13 | E5–E7: `--background` 실행 시 1개 프로세스, 두 번째 실행은 스스로 종료 |
| TC-52 | NFR-04 | E8: `--background` 3초 뒤 작업 집합 200 MB 미만. E9: 같은 인스턴스에 메인 창을 띄운 3초 뒤에도 200 MB 미만 (ADR-008) |
| TC-53 | FR-14 | U1–U5: 제거 시 프로세스 종료, exe·Run 값·캐시 폴더 삭제 |
| TC-54 | FR-10 | M: 설치 후 Windows 로그아웃/로그인 → 창 없이 트레이 아이콘만 나타남 (사용자에게 요청) |

### 2.7 보안 (NFR-01, ADR-002)

| TC | 종류 | 절차 | 기대 결과 |
|---|---|---|---|
| TC-60 | A | G7 | PASS |
| TC-61 | A | 앱 실행 전후 `%USERPROFILE%\.claude\.credentials.json`의 수정 시각 비교(내용은 열지 말 것) | 앱이 파일을 수정하지 않음. 토큰이 만료돼 FR-17이 동작하면 Claude Code가 파일을 바꾸므로, 로그에 `Claude Code run`이 없는 실행으로 비교한다 |
| TC-62 | A | 아래 명령 결과 검토 | refresh token을 읽거나 보내는 코드 없음(주석·문서 언급만 허용) |

```powershell
# TC-62 (Select-String has no -Recurse; enumerate files first, skip bin/obj)
Get-ChildItem src -Recurse -File -Include *.cs, *.xaml |
    Where-Object { $_.FullName -notmatch '\\(bin|obj)\\' } |
    Select-String -Pattern 'refreshToken'
```
