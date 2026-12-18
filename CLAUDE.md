# CLAUDE.md — Claude Code (분석·설계·구현) 작업 규칙

Windows 트레이 / macOS 메뉴 막대 상주 앱 **Usage Tray for Claude Code**(내부 이름 `ClaudeUsageTray`, ADR-015): Claude Code 구독 사용량(5시간·주간·모델별 주간 한도)을 기준 이미지(`harness/reference/panel-golden.png`, 이 앱의 카드 렌더링)와 같은 패널로 보여준다.
공개 저장소다(MIT). 커밋·문서·이미지에 개인 정보(실명 이메일, 실제 계정 화면)와 Anthropic 앱 화면 캡처를 넣지 않는다.
Windows판(C#, `src/`)과 macOS판(Swift, `mac/`)이 한 저장소에 있고 요구사항·픽스처·버전을 함께 쓴다.
검증은 Antigravity가 한다. 운영 방식은 `docs/00-harness.md`.

## 작업 시작 시

1. `harness/STATUS.md`와 `harness/reports/`의 최신 보고서를 읽는다. 열린 `DEF-###`이 있으면 그것부터. **macOS판 작업이나 맥북에서 시작했다면 `docs/04-macos-handoff.md`를 먼저 읽는다**(배포 보류 상태, 맥판 계획, 키체인 주의 사항).
2. 요구사항·설계를 바꾸는 변경은 `docs/01-requirements.md` / `docs/02-design.md` / `docs/03-decisions.md`를 **먼저** 고친다. 새 FR/NFR이면 `harness/verification-checklist.md`에 TC를 추가한다.
3. 끝나면 `harness/scripts/build.ps1`, `harness/scripts/test.ps1`(UI를 건드렸으면 `verify.ps1 -SkipLive -SkipPackage`)을 통과시키고 `harness/STATUS.md`를 갱신한다(빌드 번호 +1, 변경 요약, 해결한 DEF, 검증 요청 범위). **macOS판은 `harness/scripts-mac/verify.sh --skip-live`를 통과시키고 STATUS.md의 "macOS판" 절(빌드 번호 `mac-b<N>`)을 갱신한다.**
4. 사양 요약은 `docs/SPEC.md`(입구, 확정 내용만)에 있고 세부는 `docs/01`~`03`이다. 사양을 바꾸면 둘을 함께 고친다. 작업한 날의 기록을 `docs/HISTORY.md`(무엇을 만들고 고쳤는지)와 `docs/WORKLOG.md`(논의·결정 이유·버린 방법)에 날짜별로 남긴다. 바로 처리하지 않은 문제는 `docs/WORKLOG.md` 맨 위 "처리해야 할 문제" 표에 적고, 작업을 시작할 때 그 표를 먼저 읽는다. 기록은 작업을 마치기 전에 끝낸다.

## 구조

| 경로 | 내용 |
|---|---|
| `src/ClaudeUsageTray.Core` | net10.0. 경로 해석, 자격 증명·계정 읽기, API 클라이언트, 파서, 포매터, `UsageProbe`. UI·레지스트리 의존 금지 |
| `src/ClaudeUsageTray` | net10.0-windows WPF + WinForms NotifyIcon. `App.xaml.cs`(조립), `Services/UsageMonitor`, `Tray/`, `Views/`, `ViewModels/`, `Infrastructure/`, `Diagnostics/`(--selftest, --snapshot) |
| `tests/ClaudeUsageTray.Core.Tests` | xUnit. 픽스처는 `harness/fixtures/*.json`을 링크해 공유 |
| `installer/ClaudeUsageTray.iss` | Inno Setup 6, 사용자 단위 설치 |
| `mac/Sources/UsageCore` | macOS. Swift 패키지의 Core(Foundation + Security). 경로, 키체인·파일 자격 증명 읽기, 계정, API 클라이언트, 파서, 포매터, `UsageProbe`. AppKit·SwiftUI 의존 금지 |
| `mac/Sources/ClaudeUsageTray` | macOS 앱(AppKit + SwiftUI). `Entry`/`AppDelegate`(조립), `Services/UsageMonitor`, `MenuBar/`, `Views/`, `ViewModels/`, `Infrastructure/`, `Diagnostics/`(--selftest, --snapshot) |
| `mac/Sources/PanelMeasure`, `mac/Sources/WindowInfo` | 검증 도구: 기준 이미지 픽셀 비교(`panel-measure`), 실행 중인 앱의 창 좌표(`window-info`) |
| `mac/Tests/UsageCoreTests` | Swift Testing. Windows 테스트와 같은 `harness/fixtures/*.json`·같은 기대값 |
| `harness/` | 검증 하네스(스크립트, 체크리스트, 기준 이미지, 픽스처, 보고서). Windows는 `scripts/`·`verification-checklist.md`, 맥은 `scripts-mac/`·`verification-checklist-mac.md` |

## 명령

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\build.ps1          # G1
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\test.ps1           # G2
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\verify.ps1 -SkipLive -SkipPackage   # G1-G4, G7
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\package.ps1        # publish + setup.exe
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\measure-panel.ps1 -Candidate harness\out\snapshots\card.png
```

UI 레이아웃을 바꾸면 `--snapshot` → `measure-panel.ps1`로 기준 이미지와의 차이를 수치로 확인한다(G4 기준: 크기 ±3px, 바 y ±3px, 색 일치).

macOS (Xcode Command Line Tools만 필요, 저장소 루트에서 실행):

```sh
harness/scripts-mac/build.sh                       # G1: 빌드 + artifacts/mac/ClaudeUsageTray.app 조립·서명
harness/scripts-mac/test.sh                        # G2
harness/scripts-mac/verify.sh --skip-live          # G1-G5, G7 (G6 실제 API 호출 생략)
harness/scripts-mac/package.sh                     # 빌드 + artifacts/mac/ClaudeUsageTray-<ver>-mac.zip
mac/.build/release/panel-measure --candidate harness/out/snapshots/card.png --reference harness/reference/panel-golden.png
harness/scripts-mac/install.sh                     # /Applications 에 설치 (사용자 승인 후에만)
```

## 불변 조건 (깨면 S1)

- **토큰은 읽기만 한다.** `.credentials.json`(Windows)과 키체인 항목 `Claude Code-credentials`(macOS)에 쓰지 않고, refresh token을 읽거나 보내지 않는다(ADR-002, ADR-010). 갱신하면 Claude Code가 로그아웃될 수 있다.
- 토큰이 만료돼 앱이 실행한 Claude Code(`claude -p /usage`, ADR-014)는 **강제 종료하지 않는다**. 새 토큰을 받고 저장하기 전에 끊기면 로그아웃될 수 있다.
- 토큰을 로그·예외 메시지·화면·파일에 남기지 않는다. 토큰을 담는 형식은 `record`가 아닌 `class`로 만들고 `ToString()`에서 가린다(`OAuthCredentials` 참고). `JsonException.Message`처럼 원문을 인용할 수 있는 메시지를 그대로 기록하지 않는다. Swift에서는 `description`·`debugDescription`·`customMirror`를 모두 가리고, 오류는 형식 이름과 코드만 기록한다.
- 맥에서 키체인의 비밀 값을 터미널에 출력하지 않는다(`security … -w`의 결과를 화면이나 파일로 보내지 않는다). 있는지 확인할 때는 옵션 없이 속성만 본다.
- 보고서용 출력(`--selftest`)에서는 이메일을 마스킹한다(`AccountInfo.MaskEmail`, `MaskEmailsIn`).
- 사용량 API 호출 간격: 자동 최소 1분, 수동 10초, 429는 `Retry-After` 준수.

## 관례와 함정

- PowerShell 스크립트는 **ASCII만** 쓴다(Windows PowerShell 5.1은 BOM 없는 UTF-8을 ANSI로 읽는다). param 기본값에서 `$PSScriptRoot`를 쓰지 말고 본문에서 처리한다.
- `installer/*.iss`는 한국어가 들어 있으므로 **UTF-8 BOM**으로 저장한다.
- 앱 csproj는 `System.Windows.Forms`/`System.Drawing` 전역 using을 제거하고 `System.IO`를 추가해 두었다(ADR-003). WinForms 형식은 `Forms = System.Windows.Forms` 별칭으로 쓴다.
- DPI는 시스템 인식(ADR-004). 화면 좌표 → DIP는 `NativeMethods.SystemDpiScale`로 나눈다.
- 패널은 열린 동안 `FlyoutAnchor`에 붙어 있어 내용이 커져도 작업표시줄을 덮지 않는다. 위치 로직을 바꾸면 TC-20을 다시 캡처해 확인한다.
- 사용자에게 보이는 문구: 사용량 카드(USAGE)와 패널 하단은 기준 이미지처럼 영어, 계정·설정·오류 안내는 한국어.
- NuGet 의존성을 추가하지 않는다(테스트 프로젝트 제외). 필요하면 ADR을 먼저 쓴다.

### macOS

- Swift 패키지에 외부 패키지를 추가하지 않는다. Xcode 프로젝트도 만들지 않는다(ADR-009). 빌드는 Command Line Tools만으로 되어야 한다.
- **`@State`를 쓰지 않는다.** 최신 SDK에서 매크로이고 그 플러그인이 Xcode에만 있어 Command Line Tools로는 컴파일되지 않는다. 뷰 안의 상태는 `@StateObject`로 둔다.
- 화면의 컨트롤(스위치, 버튼)은 SwiftUI 도형으로 그린다. AppKit 컨트롤(`Toggle` 기본 스타일 등)은 `--snapshot`의 창 없는 렌더링에 그려지지 않는다.
- 셸 스크립트에서 변수로 된 경로를 지울 때는 `"${VAR:?}"`로 쓴다(변수가 비면 지우지 않고 멈춘다). 함수 안에서 `set +e`/`set -e`를 바꾸지 않는다(호출한 쪽 설정이 바뀐다).
- zsh는 변수에 담은 여러 인자를 쪼개지 않는다. 명령을 조합할 때는 bash 배열을 쓰거나 인자를 직접 적는다.
- 테스트는 `harness/scripts-mac/test.sh`로 돌린다. `swift test`를 직접 실행하면 `plugin for module 'TestingMacros' not found`로 실패할 때가 있다(Command Line Tools가 플러그인 경로를 가끔 빠뜨린다. 스크립트는 경로를 직접 넘긴다).
- 패널은 열린 동안 위쪽 가장자리가 고정된다. 위치 로직을 바꾸면 MTC-20을 좌표로 다시 확인한다.
- 사용자에게 보이는 문구: Windows와 같다. "트레이" 대신 "메뉴 막대", "Windows 시작 시" 대신 "로그인 시"를 쓴다.
- 인텔 맥용 슬라이스(`UNIVERSAL=1`)는 검증되지 않았다. 기본 빌드에 넣지 않는다(ADR-012).
