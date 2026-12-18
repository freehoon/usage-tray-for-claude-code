# 02. 설계

> 작성: Claude Code (설계) · 요구사항: `docs/01-requirements.md` · 결정 기록: `docs/03-decisions.md`

## 1. 구성

```
ClaudeUsageTray.sln
├─ src/ClaudeUsageTray.Core      (net10.0, UI 없음 → 단위 테스트 대상)
│   ├─ ClaudePaths               설정 폴더·파일 경로 해석 (CLAUDE_CONFIG_DIR 지원)
│   ├─ Credentials/              .credentials.json 읽기 (토큰은 ToString에서 가림)
│   ├─ Account/                  .claude.json → oauthAccount, 플랜 표기
│   ├─ Usage/                    API 클라이언트, 응답 파서, 리셋 문구 포매터
│   └─ UsageProbe, UsageState    "자격 증명 → API → 파싱" 1회 실행과 결과 상태
├─ src/ClaudeUsageTray           (net10.0-windows, WPF + WinForms NotifyIcon)
│   ├─ App.xaml.cs               인자 분기, 단일 인스턴스, 구성 조립
│   ├─ Services/UsageMonitor     주기 갱신, 백오프, 자격 증명 파일 감시, 절전 복귀
│   ├─ Tray/                     트레이 아이콘(동적 링), 우클릭 메뉴, 패널 위치 계산
│   ├─ Views/                    MainWindow(확인창), FlyoutWindow(슬라이드 패널), UsageCard(공용)
│   ├─ ViewModels/               MVVM (외부 라이브러리 없이 최소 구현)
│   ├─ Infrastructure/           자동 실행(레지스트리), 설정, 캐시, 로그, Win32
│   └─ Diagnostics/              --selftest, --snapshot (검증 훅)
├─ tests/ClaudeUsageTray.Core.Tests   (xUnit, harness/fixtures 공유)
├─ installer/ClaudeUsageTray.iss      (Inno Setup 6)
└─ harness/                           검증 하네스 (docs/00-harness.md)
```

의존 방향: `App → Core`. Core는 WPF·레지스트리·파일 쓰기에 의존하지 않는다(읽기 전용).

## 2. 데이터 흐름

```
 ┌──────────── UsageMonitor (UI 스레드, DispatcherTimer) ────────────┐
 │  tick / 수동 / 패널 열기 / 자격 증명 변경 / 절전 복귀              │
 │        │                                                          │
 │        ▼                                                          │
 │  IUsageSource.FetchAsync ──► LiveUsageSource ──► UsageProbe        │
 │        │                   (또는 FixtureUsageSource: --fixture)    │
 │        │                         1) CredentialReader (읽기 전용)   │
 │        │                         2) AccountReader                  │
 │        │                         3) 만료면 TokenRenewer (§3.4),    │
 │        │                            그래도 만료면 API 호출 생략    │
 │        │                         4) UsageApiClient → UsageParser   │
 │        ▼                                                          │
 │  ProbeResult ─► 상태 병합(실패 시 이전 값 유지·IsStale) ─► 캐시 저장 │
 │        │                                                          │
 └────────┼──────────────────────────────────────────────────────────┘
          ▼ StateChanged
   MainViewModel ──► UsageCardViewModel ──► UsageCard (메인 창, 패널)
          └────────► TrayIconController (아이콘 링·툴팁)
```

## 3. 외부 계약

### 3.1 사용량 API

- `GET https://api.anthropic.com/api/oauth/usage`
- 헤더: `Authorization: Bearer {claudeAiOauth.accessToken}`, `anthropic-beta: oauth-2025-04-20`, `Accept: application/json`, `User-Agent: ClaudeUsageTray/{version}`
- 타임아웃 20초, 시스템 프록시 사용

사용하는 필드 (나머지는 무시):

| 경로 | 용도 |
|---|---|
| `limits[].kind` | 항목 이름 결정 (`session`, `weekly_all`, `weekly_scoped`, 그 외) |
| `limits[].percent` | 퍼센트 텍스트 (정수) |
| `limits[].percent_precise` | 진행 바 길이 (없으면 `percent`) |
| `limits[].resets_at` | 리셋 문구 |
| `limits[].severity` | `critical`이면 바 색상을 위험색으로 |
| `limits[].scope.model.display_name` / `scope.surface` | "{이름} limit" |
| (대체) `five_hour`, `seven_day`, `seven_day_opus`, `seven_day_sonnet` → `utilization`, `resets_at` | `limits`가 없거나 비었을 때 |

HTTP 결과 매핑: 200→Ok, 401→Unauthorized, 403→Forbidden, 429→RateLimited(+Retry-After), 기타 비 2xx→ApiError, 연결 실패→NetworkError, 타임아웃→NetworkError, JSON/형식 오류→ParseError.

### 3.2 로컬 파일 (모두 읽기 전용)

| 파일 | 읽는 키 |
|---|---|
| `{config}\.credentials.json` | `claudeAiOauth.accessToken`, `expiresAt`(ms), `subscriptionType`, `rateLimitTier` |
| `.claude.json` | `oauthAccount.displayName`(없으면 `fullName`), `emailAddress`, `organizationName` |

`{config}` = `%CLAUDE_CONFIG_DIR%` 또는 `%USERPROFILE%\.claude`. `.claude.json`은 `CLAUDE_CONFIG_DIR`이 있으면 그 안, 없으면 `%USERPROFILE%\.claude.json`.

### 3.3 앱이 쓰는 파일

| 경로 | 내용 |
|---|---|
| `%APPDATA%\ClaudeUsageTray\settings.json` | 새로고침 간격 등 |
| `%LOCALAPPDATA%\ClaudeUsageTray\last-usage.json` | 마지막 정상 응답(사용량만, 토큰 없음) + 시각 |
| `%LOCALAPPDATA%\ClaudeUsageTray\logs\app.log` | 1 MB 순환, 토큰 기록 금지 |
| `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` → `ClaudeUsageTray` | `"…\ClaudeUsageTray.exe" --background` |

`CLAUDE_USAGE_TRAY_DATA_DIR` 환경변수가 있으면 설정·캐시·로그를 모두 그 폴더에 둔다(검증 격리용).

### 3.4 Claude Code 실행 (FR-17, ADR-014)

토큰이 만료돼 있을 때만 실행한다. `claude.exe -p /usage --safe-mode --no-session-persistence --strict-mcp-config --max-budget-usd 0.01`

| 항목 | 내용 |
|---|---|
| 실행 파일 찾기 | ① `%USERPROFILE%\.local\bin\claude.exe` ② `%APPDATA%\npm\node_modules\@anthropic-ai\claude-code\bin\claude.exe` ③ `PATH`의 절대 경로 폴더에 있는 `claude.exe`. ③에서 `AnthropicClaude`(데스크톱 앱, 실행하면 창이 뜸)와 `WindowsApps` 폴더는 건너뛴다 |
| 옵션의 뜻 | `/usage`는 모델을 호출하지 않는 명령(실측: 턴 0, 토큰 0, 비용 0). 훅·플러그인·MCP 서버를 끄고 세션을 저장하지 않는다. 금액 상한은 `/usage`를 모르는 버전이 프롬프트로 보낼 때의 안전장치 |
| 실행 환경 | 창 없음, 작업 폴더는 앱의 로컬 폴더. 저장된 로그인을 쓰도록 `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN`, `ANTHROPIC_BASE_URL`, `CLAUDE_CODE_OAUTH_TOKEN`을 뺀다 |
| 출력 | 읽어서 버린다. 로그에는 결과 이름과 종료 코드, 걸린 시간만 남긴다 |
| 성공 판단 | 종료 후 자격 증명 파일을 다시 읽어 만료되지 않았으면 성공(`Renewed`). 종료 코드는 보지 않는다 |
| 기다리는 시간 | 최대 60초. 넘으면 기다리지 않고 만료로 표시한다. **프로세스를 강제 종료하지 않는다**(갱신 도중에 끊으면 로그아웃될 수 있다). 아직 실행 중이면 새로 실행하지 않는다 |
| 재시도 | 실패하면 2, 4, 8, 16, 30분 뒤부터. 성공하면 초기화. 수동 새로고침은 기다리지 않는다 |
| 실행하지 않는 경우 | `--selftest`, `--snapshot`, `--fixture` |

## 4. 상태 모델

`UsageStatus`: `Loading, Ok, NotLoggedIn, TokenExpired, Unauthorized, Forbidden, RateLimited, NetworkError, ApiError, ParseError`

| 상태 | 사용자 문구(요지) | 다음 시도 |
|---|---|---|
| NotLoggedIn | Claude Code 로그인 정보 없음 → `claude` 실행 후 `/login` | 다음 주기 + 자격 증명 파일 생성 감지 시 즉시 |
| TokenExpired | 토큰 만료 → Claude Code 실행 시 자동 갱신. 자동 복구(§3.4)까지 실패했을 때만 나온다 | 다음 주기(복구 재시도 간격은 §3.4) + 파일 변경 감지 시 즉시 |
| Unauthorized | 인증 거부(401) → 다시 로그인 | 동일 |
| RateLimited | 요청이 많음, N분 후 재시도 | `Retry-After` 또는 2^n분(최대 30분) 이후 |
| NetworkError / ApiError | 연결 불가 / 서버 오류 | 다음 주기 |
| ParseError | 응답 형식 변경 → 업데이트 필요 | 다음 주기 |

실패 시 `Limits`는 마지막 정상 값을 유지하고 `IsStale = true`. 화면에는 값과 함께 경고 문구를 보인다.

## 5. UI 명세

### 5.1 UsageCard (기준 이미지 실측, 1x 기준)

| 요소 | 값 |
|---|---|
| 카드 폭 / 배경 | 284 DIP / `#181818` |
| 안쪽 여백 | 좌우 16, 위 15, 아래 13 |
| 제목 "USAGE" | Segoe UI 13 SemiBold, `#969696`, 아래 여백 13 |
| 항목명 · 퍼센트 | Segoe UI 14, `#CCCCCC`, 퍼센트는 오른쪽 정렬 |
| 진행 바 | 높이 7, 모서리 3.5, 트랙 `#454545`, 채움 `#0078D4`, 위아래 여백 6 |
| 리셋 문구 | Segoe UI 12, `#727272` |
| 항목 간격 | 18 |
| 위험(critical 또는 ≥100%) | 채움 `#E5534B` |
| 오래된 데이터 / 오류 | 카드 아래 `#D7A64A` 문구(줄바꿈 허용) |

### 5.2 FlyoutWindow (슬라이드 패널)

- 테두리 없는 투명 창(`AllowsTransparency`), 항상 위, 작업표시줄·Alt+Tab에 표시 안 함(WS_EX_TOOLWINDOW)
- 카드 + 1px 구분선 + 하단 바("Updated 4:57 PM" · 새로고침 · 창 열기). 모서리 8, 그림자
- 위치: `SHAppBarMessage(ABM_GETTASKBARPOS)`로 작업표시줄 가장자리를 구해, 커서가 있는 모니터 작업 영역의 해당 모서리에 붙임(창 안쪽 여백 12가 간격 역할)
- 애니메이션: 작업표시줄 쪽에서 패널 크기만큼 이동해 들어옴(260 ms, CubicEase Out) + 투명도 0→1(160 ms). 닫을 때는 반대로 160 ms 뒤 숨김
- 닫힘 조건: 창 비활성화(다른 곳 클릭), 트레이 아이콘 재클릭, Esc. 비활성화로 닫힌 직후 350 ms 안의 트레이 클릭은 무시(닫자마자 다시 열리는 문제 방지)

### 5.3 MainWindow (확인창)

- 폭 420, 높이는 내용에 맞춤, 다크 제목 표시줄(DWM), 배경 `#141414`, 섹션 카드 `#181818`
- 섹션: 헤더(앱 이름·새로고침) → ACCOUNT(이름/이메일/조직/플랜 + 로그인 상태 배지) → USAGE(UsageCard) → SETTINGS(자동 실행 토글, 새로고침 간격 1/2/5/10/15분) → 하단(마지막 확인 시각, 버전, "웹에서 사용량 보기")
- 닫기(X) → 숨김 + 처음 한 번 트레이 풍선 알림 "트레이에서 계속 실행됩니다"

### 5.4 트레이 아이콘

- `SystemInformation.SmallIconSize` 크기로 GDI+로 그림: 회색 트랙 링 + 5시간 사용률만큼 파란 호(critical이면 빨강, 데이터 없음/오래됨이면 회색)
- 툴팁(최대 127자): `Usage Tray` + 줄바꿈 + `Session 15% · Weekly 56% · Fable 75%` 또는 상태 문구
- 이전 HICON은 교체 후 `DestroyIcon`으로 해제(GDI 핸들 누수 방지)

### 5.5 트레이 우클릭 메뉴 (FR-07)

| 요소 | 값 |
|---|---|
| 배경 / 테두리 / 구분선 | `#202020` / `#3A3A3A` / `#3A3A3A` |
| 글자 | `#E6E6E6`, Segoe UI 9pt. 비활성 항목은 회색 |
| 선택(마우스 올림) | 배경 **`#0078D4`**(사용량 막대와 같은 파랑), 글자·체크 표시 흰색. 흰 글자 대비 4.5:1 |

- 선택 배경은 렌더러가 직접 칠한다(`OnRenderMenuItemBackground`). WPF 앱에서는 WinForms 비주얼 스타일이 켜지지 않아 `ToolStripProfessionalRenderer`가 색표 대신 시스템 강조색(하늘색)을 쓰기 때문이다. b2 사용자 확인에서 하늘색 배경에 흰 글자로 읽기 어렵다는 보고가 있었다.

## 6. 동시성

- 모든 UI·상태 변경은 UI 스레드. API 호출만 `await`(ConfigureAwait 기본값 → UI 스레드로 복귀)
- 갱신 중 재진입 금지(`_busy` 플래그). 앱 종료 시 `CancellationToken` 취소
- 단일 인스턴스: `Local\ClaudeUsageTray.Mutex` + `Local\ClaudeUsageTray.Show` 이벤트. 두 번째 인스턴스는 `AllowSetForegroundWindow(ASFW_ANY)` 후 이벤트 Set → 종료

## 7. 자동 실행

- 켜기: Run 키에 `"{exe}" --background` 기록, `Explorer\StartupApproved\Run`의 같은 이름 값(작업 관리자에서 "사용 안 함"으로 바꾼 흔적)을 삭제
- 끄기: Run 값 삭제
- 상태 읽기: Run 값이 있고 StartupApproved에서 비활성(첫 바이트 홀수)이 아니면 켜짐
- 설치 프로그램의 "자동 실행" 작업과 같은 값 이름을 쓴다. 제거 시 `[Code]`에서 값 삭제
- 시작 시 Run 값이 가리키는 exe가 없으면(설치 경로 이동) 현재 exe로 고친다

## 8. 명령줄 인자 (검증 훅 포함)

| 인자 | 동작 |
|---|---|
| (없음) | 메인 창 표시 + 트레이 상주 |
| `--background` | 창 없이 트레이만(자동 실행용). 이미 실행 중이면 조용히 종료 |
| `--show-flyout` | 시작 직후 슬라이드 패널을 연다(화면 캡처 검증용) |
| `--fixture <json>` | API 대신 픽스처 파일로 동작. 캐시를 쓰지 않으며 별도 뮤텍스를 써서 실제 인스턴스와 공존 |
| `--simulate <Status>` | `--fixture`와 함께: 첫 조회 결과를 지정 상태로(예: `TokenExpired`) → 오류 UI 검증 |
| `--selftest [--out <json>]` | 창 없이 실제 경로로 1회 조회 후 결과 JSON(토큰 없음, 이메일 마스킹) 기록, 종료 코드 반환 |
| `--snapshot <png> --fixture <json> [--target card\|flyout\|main\|traymenu] [--now <ISO8601>] [--tz <id>] [--scale <n>]` | 창을 띄우지 않고 해당 화면을 PNG로 렌더링. `traymenu`는 픽스처 없이 우클릭 메뉴를 "지금 새로고침" 선택·자동 실행 체크 상태로 그린다(§5.5) |

`--selftest` 종료 코드: 0 Ok, 2 NotLoggedIn, 3 TokenExpired, 4 Unauthorized/Forbidden, 5 RateLimited, 6 NetworkError, 7 ApiError, 8 ParseError, 9 기타, 10 내부 예외.

## 9. 설치 패키지

- `dotnet publish -c Release -r win-x64 --self-contained -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=false` — 압축하면 작업 집합이 약 130 MB 늘어난다(ADR-005)
- 렌더링은 소프트웨어 고정(ADR-007). NFR-04는 G5(배포 exe, 픽스처)와 G8(설치본 E8·E9)에서 잰다
- Inno Setup: `PrivilegesRequired=lowest`, 설치 경로 `{localappdata}\Programs\ClaudeUsageTray`, 작업 "Windows 시작 시 자동 실행"(기본 체크), 설치 후 실행, 제거 시 프로세스 종료·Run 값·`%LOCALAPPDATA%\ClaudeUsageTray` 삭제(설정은 `%APPDATA%`에 남김)
- 산출물: `artifacts\installer\UsageTray-Setup-{version}.exe`. 보이는 이름 "Usage Tray for Claude Code", 게시자 freehoon. 예전 이름("Claude Usage Tray")의 바로가기는 설치 때 지운다(ADR-015)

## 10. macOS판

요구사항은 `docs/01-requirements.md` §8, 결정은 ADR-009~014. 여기 적지 않은 것(§2 데이터 흐름, §3.1 API 계약, §4 상태 모델, §5.1 카드 명세)은 Windows판과 같다.

### 10.1 구성

```
mac/                                Swift 패키지 (Xcode 프로젝트 없음, 외부 패키지 0개)
├─ Package.swift                    macOS 13 이상
├─ Sources/UsageCore                Foundation + Security만 사용 → 단위 테스트 대상
│   ├─ ClaudePaths                  설정 폴더·파일 경로, 키체인 서비스 이름
│   ├─ Credentials/                 키체인·파일 읽기(읽기 전용), 토큰을 가리는 OAuthCredentials, Claude Code 실행(§10.9)
│   ├─ Account/                     ~/.claude.json → oauthAccount, 플랜 표기, 이메일 마스킹
│   ├─ Usage/                       API 클라이언트, 응답 파서, 리셋 문구 포매터
│   └─ UsageProbe, UsageState       "자격 증명 → API → 파싱" 1회 실행과 결과 상태
├─ Sources/ClaudeUsageTray          AppKit + SwiftUI 앱
│   ├─ Entry, AppDelegate           인자 분기, 단일 인스턴스, 구성 조립
│   ├─ Services/                    UsageMonitor(주기 갱신·백오프·키체인 변경 확인·잠자기 복귀), UsageSources
│   ├─ MenuBar/                     메뉴 막대 아이콘(링)·메뉴, 패널 창과 위치·애니메이션
│   ├─ Views/                       UsageCardView(공용), FlyoutView, MainView, MainWindowController
│   ├─ ViewModels/                  MainViewModel, UsageCardModel
│   ├─ Infrastructure/              로그인 항목, 설정, 캐시, 로그, 단일 인스턴스
│   └─ Diagnostics/                 --selftest, --snapshot (검증 훅)
├─ Sources/PanelMeasure             panel-measure: 카드 스냅샷과 기준 이미지 픽셀 비교(G4)
├─ Sources/WindowInfo               window-info: 실행 중인 앱의 창 좌표 조회(화면 캡처 권한 불필요)
├─ Tests/UsageCoreTests             Swift Testing. 픽스처는 harness/fixtures/*.json(Windows 테스트와 공유)
├─ Resources/                       Info.plist, AppIcon.icns
└─ tools/make-icon.swift            AppIcon.icns 생성(Windows 아이콘과 같은 디자인)
harness/scripts-mac/                build.sh, test.sh, verify.sh, package.sh, install.sh, uninstall.sh
```

의존 방향: `ClaudeUsageTray → UsageCore`. UsageCore는 AppKit·SwiftUI에 의존하지 않고, Claude Code의 키체인 항목과 파일에 쓰지 않는다.

Windows판 소스와의 대응: `src/ClaudeUsageTray.Core` → `mac/Sources/UsageCore`, `src/ClaudeUsageTray` → `mac/Sources/ClaudeUsageTray`, `tests/ClaudeUsageTray.Core.Tests` → `mac/Tests/UsageCoreTests`. 같은 픽스처에서 같은 기대값이 나오는지 테스트로 확인한다.

### 10.2 자격 증명 읽기 (ADR-010)

| 순서 | 출처 | 방법 |
|---|---|---|
| 1 | 로그인 키체인 generic password, 서비스 `Claude Code-credentials` | `/usr/bin/security find-generic-password -s <서비스> -w`를 하위 프로세스로 실행하고 표준 출력을 파이프로 읽는다. 15초 안에 끝나지 않으면 종료시킨다 |
| 2 | `{config}/.credentials.json` | 키체인에 항목이 없을 때만 읽는다 |

- 꺼내는 값은 `claudeAiOauth.accessToken`, `expiresAt`, `subscriptionType`, `rateLimitTier`뿐이다. 나머지(refresh token 포함)는 파싱 직후 버린다.
- 종료 코드 44(항목 없음)는 NotFound, 그 밖의 실패는 Unreadable. 둘 다 화면에서는 NotLoggedIn으로 안내한다.
- **변경 감지**: 항목의 수정 시각(`kSecAttrModificationDate`)을 `SecItemCopyMatching`으로 읽는다. 속성만 요청하므로 비밀 값을 건드리지 않고 확인창도 뜨지 않는다. 상태가 NotLoggedIn·TokenExpired·Unauthorized일 때만 30초마다 확인해, 바뀌었으면 바로 다시 조회한다(Windows의 파일 감시에 해당).
- `CLAUDE_CONFIG_DIR`이 있으면 서비스 이름 뒤에 `-<경로의 SHA-256 앞 8자리>`를 붙인다. 이 규칙은 실제 환경에서 확인하지 못했다(`docs/WORKLOG.md`의 처리해야 할 문제).
- 시작할 때 계정 정보는 `~/.claude.json`에서만 읽는다(키체인 접근 없이 바로 표시). 플랜은 첫 조회 결과로 채운다.

### 10.3 앱이 쓰는 위치

| 경로 | 내용 |
|---|---|
| `~/Library/Application Support/ClaudeUsageTray/settings.json` | `RefreshIntervalMinutes`, `ShowPercentInMenuBar`, `AutoStartInitialized` |
| `~/Library/Caches/ClaudeUsageTray/last-usage.json` | 마지막 정상 응답(사용량만, 토큰 없음) + 시각 |
| `~/Library/Logs/ClaudeUsageTray/app.log` | 1 MB 순환, 토큰 기록 금지 |
| 시스템 로그인 항목 | `SMAppService.mainApp` 등록(ADR-011). **설치본만** 이 API를 부른다. 개발 빌드는 조회도 하지 않는다(조회만 해도 로그인 항목이 그 빌드로 옮겨 간다) |
| 로그인 실행 판단 | 시작 Apple 이벤트 `keyAELaunchedAsLogInItem` 또는 콘솔 로그인 후 120초 안에 시작(`LoginSession`, ADR-011). 맞으면 창 없이 시작 |
| `$TMPDIR/ClaudeUsageTray.lock` | 단일 인스턴스 잠금 파일(내용 없음) |

`CLAUDE_USAGE_TRAY_DATA_DIR`이 있으면 설정·캐시·로그를 모두 그 폴더에 둔다(로그는 `logs/` 아래). 검증 격리용.

### 10.4 메뉴 막대 아이콘 · 메뉴

- 18pt 이미지를 직접 그린다: 회색 트랙 링 + 5시간 사용률만큼 파란 호(`#2B8AF0`, critical이면 `#E5534B`, 데이터 없음/오래됨이면 회색) + 가운데 점. 색은 밝은 메뉴 막대와 어두운 메뉴 막대 양쪽에서 읽힌다.
- FR-16: 설정이 켜져 있고 값이 있으면 아이콘 오른쪽에 ` 8%`(고정폭 숫자 12pt)를 붙인다.
- 툴팁: `Usage Tray` + 줄바꿈 + `Session 8% · Weekly 77% · Fable 92%` 또는 상태 문구. 보이는 이름은 Windows판과 같다(ADR-015): 메인 창 제목 "Usage Tray for Claude Code", 머리글 "Usage Tray", 앱 표시 이름(`CFBundleDisplayName`) "Usage Tray for Claude Code", `CFBundleName` "Usage Tray". 번들 ID, 앱 폴더 이름(`ClaudeUsageTray.app`), 설정·캐시·로그 폴더는 그대로다.
- 클릭: 패널 열기/닫기. 우클릭 또는 control+클릭: 시스템 메뉴(사용량 창 열기 / 지금 새로고침 / 로그인 시 자동 실행 / 종료). 메뉴는 `NSMenu.popUp(positioning:at:in:)`으로 아이콘 바로 아래에 직접 띄운다. 메뉴 윗변은 아이콘 아래 4pt와 메뉴 막대 아래 1pt 중 더 낮은 쪽이다. 윗변이 메뉴 막대에 걸치면 macOS 27.2.1은 메뉴를 내리지 않고 스크롤시켜 첫 항목이 가려진다(U-07). 상태 항목에 메뉴를 붙이지 않으므로 일반 클릭은 그대로 패널을 연다.
  - 버린 방법: 클릭하는 동안만 `statusItem.menu`를 붙이고 `performClick`으로 다시 누르기. macOS 27에서는 다시 누른 동작이 메뉴를 띄우지 않고 클릭 처리를 한 번 더 불러, 우클릭에 패널이 열렸다(U-02).

### 10.5 패널 (FlyoutView)

- 테두리 없는 투명 `NSPanel`(비활성화 패널, 상태 막대 레벨, 모든 Space에 표시). 창 그림자는 시스템 그림자.
- 내용: 카드 + 1px 구분선 + 하단 바(`Updated 4:57 PM` · 새로고침 · 창 열기). 폭 284, 모서리 8, 테두리 `#2E2E2E`.
- 위치: 아이콘 가운데 아래, 메뉴 막대에서 6pt 띄움. 화면 좌우 끝에서 8pt 안쪽으로 밀어 넣는다. 열린 동안 내용 높이가 바뀌면 **위쪽 가장자리를 고정**하고 아래로 늘린다.
- 애니메이션: 10pt 위에서 내려오며 투명도 0→1(200 ms, ease-out). 닫을 때는 6pt 올라가며 사라짐(140 ms).
- 닫힘 조건: 다른 앱·바탕화면 클릭(전역 이벤트 감시), 이 앱의 다른 창 클릭, 아이콘 재클릭, Esc.
- 열릴 때 로그에 `Flyout shown frame=… anchor=… visibleFrame=…`을 남긴다(좌표 검증용).

### 10.6 메인 창 (MainView)

- 폭 420, 높이는 내용에 맞춤. 다크 고정(`#141414`), 제목 표시줄도 어둡게.
- 섹션: 헤더(앱 이름·새로고침) → ACCOUNT(이름/이메일/조직/플랜 + 로그인 상태 배지) → USAGE(UsageCardView) → SETTINGS(로그인 시 자동 실행, 메뉴 막대에 퍼센트 표시, 새로고침 간격 1/2/5/10/15분) → 하단(마지막 확인 시각, 버전, "웹에서 사용량 보기", 안내 문구).
- 스위치와 간격 버튼은 SwiftUI 도형으로 직접 그린다. AppKit 컨트롤은 `--snapshot`(창 없는 렌더링)에 그려지지 않기 때문이다.
- 닫기 → 숨김. 앱은 Dock 아이콘 없는 메뉴 막대 앱(`LSUIElement`)이라 창을 닫아도 계속 실행된다.

### 10.7 명령줄 인자

§8과 같다. 다른 점:

| 인자 | macOS |
|---|---|
| `--snapshot … --target` | `card` / `flyout` / `main` (`traymenu` 없음) |
| `--tz <id>` | IANA 이름. 예: `Asia/Seoul` |
| `--uninstall-cleanup` | 로그인 항목 등록을 해제하고 종료(`uninstall.sh`가 쓴다) |
| `--show-menu` | 시작 직후 우클릭 메뉴를 띄우고, 메뉴가 열리면 로그에 `Status menu shown (items=…)`, 닫히면 `Status menu closed`를 남긴다(MTC-23 좌표 검증용). 메뉴는 Esc나 바깥 클릭으로 닫힌다 |
| (인자 오류) | `--selftest`·`--snapshot`에서 인자를 잘못 주면 결과를 만들지 않고 종료 코드 64로 끝난다 |

`--selftest` 결과에는 `paths.keychainService`, `paths.keychainItemExists`, `credentials.source`(`keychain` 또는 `file`), `autoStart.status`가 들어간다. 설치본이 아니면 `autoStart.status`는 `notInstalledCopy`다. 실행 파일은 `artifacts/mac/ClaudeUsageTray.app/Contents/MacOS/ClaudeUsageTray`.

### 10.8 빌드 · 패키지 (ADR-009, ADR-012)

- `swift build -c release --package-path mac` → 실행 파일을 `artifacts/mac/ClaudeUsageTray.app`으로 조립(Info.plist, 아이콘) → ad-hoc 서명.
- 조립할 때 실행 파일의 SDK 표기를 설치된 SDK 버전으로 바로잡는다(`vtool`). SwiftPM이 배포 대상(13.0)을 SDK 버전으로 기록하기 때문이다.
- 버전은 `Directory.Build.props`의 `<Version>`을 Windows판과 함께 쓴다.
- 산출물: `artifacts/mac/ClaudeUsageTray.app`, `artifacts/mac/ClaudeUsageTray-{version}-mac.zip`.
- 필요한 도구: Xcode Command Line Tools. Xcode 본체는 필요 없다.

### 10.9 만료된 토큰 복구 (FR-17, ADR-014)

규칙은 §3.4와 같다(명령과 옵션, 빼는 환경 변수, 최대 60초 대기, 강제 종료하지 않음, 재시도 2·4·8·16·30분, 수동 새로고침은 즉시). 맥에서 다른 점:

| 항목 | macOS |
|---|---|
| 실행 파일 찾기 | ① `~/.local/bin/claude`(공식 설치 스크립트) ② `~/.claude/local/claude`(예전 로컬 설치) ③ `/opt/homebrew/bin/claude` ④ `/usr/local/bin/claude` ⑤ `PATH`의 절대 경로 폴더. 로그인 항목으로 시작한 앱은 셸의 PATH를 물려받지 않으므로 PATH는 마지막이다. 경로에 `.app` 폴더가 있으면 건너뛴다(파일 이름의 대소문자를 구분하지 않아 데스크톱 앱의 `Claude`가 잡힐 수 있다) |
| 자식의 PATH | `claude`가 있는 폴더, `/opt/homebrew/bin`, `/usr/local/bin`을 앞에 붙인다. 예전 npm 설치본은 `node`가 필요하다 |
| 출력 | 표준 입출력을 모두 `/dev/null`로 연결한다. 파이프를 쓰면 앱이 먼저 끝났을 때 Claude Code가 쓰기 오류로 끊길 수 있다 |
| 작업 폴더 | 앱의 캐시 폴더 |
| 성공 판단 | 끝난 뒤 자격 증명을 §10.2의 순서로 다시 읽어 만료되지 않았으면 성공 |
| 60초를 넘긴 경우 | 만료로 표시한다. 나중에 Claude Code가 끝나 키체인이 바뀌면 30초 확인(§10.2)이 알아채 다시 조회한다 |
| 로그 | `Claude Code run: Completed (exit=0, 1.2 s)` / `NotFound` / `StartFailed` / `StillRunning after 60 s`. `Usage state:`의 `detail`에 `renewal=…` |

코드는 `UsageCore/Credentials`의 `ClaudeCodeCli`(위치·옵션), `TokenRenewer`(재시도 간격·성공 판단), `ClaudeCodeRunner`(프로세스 실행). Windows와 달리 실행 부분도 Core에 둔다. Foundation만 쓰고, 가짜 실행 파일로 단위 테스트할 수 있기 때문이다.

### 10.10 네트워크 오류 재시도 (FR-11)

조회가 NetworkError로 끝나면 1분 뒤 한 번 더 조회한다(`NetworkRetry`). 연속 오류에서는 처음 한 번만 하고, 이후는 설정한 주기를 따른다. 맥이 잠자기에서 깨어나면 이 횟수를 처음으로 돌린다(잠든 동안의 백그라운드 깨어남에서 난 오류가 한 번을 써 버려, 정작 사용자가 맥을 열었을 때 재시도하지 않는 일을 막는다). 다음 주기가 2분 안이면 하지 않는다(자동 조회 간격이 1분보다 짧아지지 않게). 그 사이 다른 조회가 시작되면 예약을 취소한다. 로그: `Network error: one retry in 60 s`.
