# 04. macOS판 인수인계 (Windows PC → 맥북)

작성: 2026-12-04, Windows PC의 Claude Code 세션.

> **2026-12-04 맥북 세션에서 덧붙임**: 이 문서의 제안을 바탕으로 맥판 `mac-b1`을 구현했다. §3의 확정 사항은 `docs/01-requirements.md` §8.1, 기술 결정은 ADR-009~013(§4의 `MenuBarExtra` 제안은 채택하지 않았다), 현재 상태는 `harness/STATUS.md`의 "macOS판" 절에 있다. §2(배포 보류)는 그대로 유효하다. 아래 내용은 인수인계 당시의 기록이다.

> **2026-12-18 Windows PC 세션에서 덧붙임 — 공개 준비(ADR-015)**
>
> - 저장소가 바뀐다. 새 저장소 `freehoon/usage-tray-for-claude-code`에 이력 없이 올리고, 지금 저장소(`claude-usage-tray`)는 비공개 보관용으로 남긴다. 맥북에서는 새 저장소를 따로 clone해서 작업한다. 커밋 이메일은 반드시 GitHub noreply 주소로 설정한다(맥북의 예전 커밋에는 개인 Gmail 주소가 들어 있었다).
> - 맥에서 할 일(`docs/WORKLOG.md` 문제 15번): 보이는 이름만 "Usage Tray for Claude Code"로 바꾼다(창 제목, 머리글 "Usage Tray", 툴팁, 앱 이름 표시). 번들 ID·앱 폴더 이름·설정 폴더는 그대로 둔다. 그다음 `verify.sh --skip-live`로 G4가 새 기준 이미지(`harness/reference/panel-golden.png`, Windows 렌더링)와 허용 오차 안인지 본다. 넘으면 맥 렌더링으로 맥용 기준 이미지를 만든다.
> - **2026-12-19 맥북 세션에서 처리**: 새 저장소를 `~/projects/usage-tray-for-claude-code`에 받았고(커밋 이메일 noreply), mac-b6(U-06, U-07)을 옮기고 보이는 이름을 바꿨다. 맥 G4는 새 기준 이미지로 통과해 맥용 기준 이미지를 따로 만들지 않았다. 남은 일은 `docs/WORKLOG.md`의 문제 16~18번(Antigravity 검증 보고서, 설치본 재설치, 예전 폴더 정리).
> - §2의 "공개하기 전에 할 일" 가운데 이름, 비공식 고지·라이선스, Claude 앱 화면 캡처 제거는 처리했다. 고유 디자인은 정하지 않았다.

> **2026-12-17 맥북 세션에서 덧붙임**: 아래 FR-17을 `mac-b5`에 구현했다(설계 §10.9). 실제로 만료된 토큰의 갱신 확인(MTC-15)만 남았다.

> **2026-12-17 Windows PC 세션에서 덧붙임 — 다음 맥 작업은 FR-17**
>
> Windows판 b4에서 "PC를 켠 직후 사용량이 나오지 않는 문제"(U-04)를 고쳤다. 원인은 밤사이 만료된 로그인 토큰이다(8시간짜리). 맥판에도 같은 문제가 있다(`docs/WORKLOG.md` 처리해야 할 문제 11번).
>
> - **할 일**: 조회할 때 토큰이 만료돼 있으면 설치된 Claude Code를 `claude -p /usage …`로 한 번 실행한다. 그러면 Claude Code가 자기 토큰을 갱신하고, 앱은 바로 다시 읽는다. 앱은 여전히 키체인에 쓰지 않고 refresh token을 읽지 않는다(ADR-010).
> - **읽을 곳**: `docs/01-requirements.md` FR-17, `docs/02-design.md` §3.4, ADR-014. Windows 구현은 `src/ClaudeUsageTray.Core/Credentials/ClaudeCodeCli.cs`, `TokenRenewer.cs`, `src/ClaudeUsageTray/Services/ClaudeCodeRunner.cs`이고 테스트는 `tests/ClaudeUsageTray.Core.Tests/TokenRenewalTests.cs`다.
> - **맥에서 정할 것** (Windows에서는 확인할 수 없었다)
>   - `claude` 실행 파일 위치. 후보는 `~/.local/bin/claude`(공식 설치 스크립트), Homebrew(`/opt/homebrew/bin`, `/usr/local/bin`), npm 전역 설치다. 로그인 항목으로 시작한 앱은 셸의 PATH를 물려받지 않으므로 PATH에 기대지 않는다. `/Applications/Claude.app`(데스크톱 앱)은 실행하지 않는다.
>   - 성공 판단은 Claude Code가 끝난 뒤 키체인 항목을 다시 읽어서 한다. 파일은 키체인에 항목이 없을 때만 본다.
>   - 맥에서도 `claude -p /usage`가 턴 0, 비용 0으로 끝나는지 한 번 실측한다(Windows 실측은 2.1.332).
> - **결과** (2026-12-18 갱신): 실제로 만료된 토큰이 이 방법으로 갱신되는 것을 두 판 모두 설치본 로그로 확인했다. Windows는 b4가 12-17, 12-18 부팅 때 Claude Code를 약 4초 실행한 뒤 첫 조회에서 정상 값을 받았다(TC-15). 맥은 mac-b5가 12-18 새벽에 갱신했다(MTC-15). 자세한 내용은 `harness/STATUS.md`.

맥북에서 새로 시작하는 Claude Code가 이 문서를 먼저 읽는다. 지금까지의 대화와 Claude 메모리는 Windows PC에만 있어서 맥북으로 넘어가지 않으므로, 필요한 맥락은 모두 여기에 적었다.

## 1. 지금 상태

- **Windows판**: b3까지 완성했고 사용자가 이 PC에 설치해서 쓰는 중이다.
  - 수동 확인은 대부분 OK다(`harness/STATUS.md`의 "사용자 확인 결과").
  - Antigravity의 b3 검증은 아직 기다리는 중이다.
  - TC-54는 다음 Windows 로그인 때 확인한다.
- **저장소**: GitHub `freehoon/claude-usage-tray`, **비공개**. main 브랜치만 올라가 있다.
- **커밋 이메일**: GitHub noreply 주소 `20221659+freehoon@users.noreply.github.com`.
  - 회사 이메일이 들어가지 않게 맥북에서도 이 주소로 설정한다(§7).
- **사용자 문구**: 모든 안내와 질문은 한국어로 쓴다. 단, 사용량 카드와 패널 하단은 참조 이미지처럼 영어로 둔다(CLAUDE.md).

## 2. 배포는 보류 중 (중요)

사용자는 판매나 무료 공개를 원했지만, 아래 약관 문제 때문에 보류했다.

- **근거**: Claude Code [Legal and compliance](https://code.claude.com/docs/en/legal-and-compliance) 문서의 "Authentication and credential use" 절. 내용은 다음과 같다.
  - 외부 개발자는 Free/Pro/Max/Ultra 구독 자격 증명을 통해 사용자 대신 요청을 보낼 수 없다.
  - Claude.ai 자격 증명이나 세션 토큰을 수집·저장·중개할 수도 없다.
  - Anthropic은 사전 통지 없이 이 제한을 집행할 수 있다.
  - 무료와 유료를 구분하지 않는다.
- **문의**: 사용자가 Anthropic Contact Sales 양식으로 허가를 문의하기로 했다. 문의 내용은 무료 오픈소스 공개 허용 여부, 공식 지원 방법, 지켜야 할 조건이다. 실제로 보냈는지와 답이 왔는지는 사용자에게 확인한다.
- **답을 받기 전까지**: 저장소를 비공개로 유지하고, 공개 배포와 판매를 하지 않는다.
- **공개하기 전에 할 일**
  - 앱 이름에서 "Claude"를 뺀다(Anthropic 상표 가이드라인).
  - "비공식 도구이며 Anthropic과 관계없음" 고지와 라이선스(MIT 예정)를 넣는다.
  - `harness/reference/usage-panel-reference.png`를 공개 저장소에서 뺀다. Claude 앱 화면 캡처이기 때문이다. 이 이미지를 쓰는 G4 비교도 대체한다.
  - 공식 앱과 똑같아 보이지 않도록 고유한 디자인을 검토한다.

## 3. 맥판 목표 (제안이며 사용자와 확정해야 한다)

- **기본 형태**: 메뉴 막대 앱.
  - 메뉴 막대 아이콘이 5시간 사용률을 보여 준다.
  - 아이콘을 누르면 사용량 카드(Session 5hr / Weekly / 모델별 weekly)가 펼쳐진다.
  - 데이터와 문구는 Windows판과 같다.
- **사용자에게 물어 확정할 것**
  - Windows판의 메인 창(계정·사용량·설정)이 맥에서도 필요한가, 아니면 메뉴 안의 설정으로 충분한가
  - 로그인할 때 자동으로 실행할 것인가
  - 배포 방식: 개인용 빌드만 할지, 서명·공증된 dmg까지 만들지. 서명·공증에는 유료 Apple Developer 계정이 필요하고, 배포는 §2에 따라 보류 중이다.
  - 지원할 최소 macOS 버전

## 4. 기술 제안

- **Swift + SwiftUI `MenuBarExtra`** (macOS 13 이상). Xcode 프로젝트는 저장소의 `mac/` 아래에 둔다.
  - 외부 패키지 없이 Foundation, Security, ServiceManagement만 쓴다. Windows판의 "NuGet 의존성 추가 금지" 원칙과 같다.
  - 이유: 맥에서 가장 자연스럽고 가볍다. 키체인과 로그인 항목 API도 바로 쓸 수 있다.
  - 대안: .NET Core 라이브러리를 재사용하는 Avalonia가 있지만, NuGet 의존성이 생기고 무겁다.
- **자동 실행**: `SMAppService.mainApp.register()` (macOS 13 이상).
- **결정 기록**: 구현에 들어가기 전에 `docs/03-decisions.md`에 ADR을 쓴다. 예: ADR-009 macOS UI 기술, ADR-010 키체인 읽기 방식.

## 5. Windows판과 달라지는 점

| 항목 | Windows | macOS |
|---|---|---|
| 토큰 위치 | `%USERPROFILE%\.claude\.credentials.json` 파일 | 로그인 키체인의 generic password, 서비스 이름 `Claude Code-credentials`(커뮤니티 자료 기준이라 맥에서 직접 확인). 값은 파일과 같은 JSON(`{"claudeAiOauth": {...}}`)으로 알려져 있다 |
| 토큰 변경 감지 | 자격 증명 파일 감시 → 바로 다시 시도 | 키체인은 파일 감시를 할 수 없다. 주기적 확인과 메뉴를 열 때 다시 시도하는 방식으로 대체(설계 결정 필요) |
| 계정 정보 | `%USERPROFILE%\.claude.json`의 `oauthAccount` | `~/.claude.json`, 같은 키. `CLAUDE_CONFIG_DIR` 규칙도 같다(설계 §3.2) |
| 설정·캐시·로그 | `%APPDATA%`, `%LOCALAPPDATA%` | `~/Library/Application Support/<앱>/`, `~/Library/Logs/<앱>/` |
| 자동 실행 | HKCU Run 레지스트리 | `SMAppService` 로그인 항목 |
| 설치 | Inno Setup setup.exe | 미정(§3) |
| 검증 하네스 | `harness/scripts/*.ps1` (Windows 전용) | 맥용 스크립트를 새로 만들어야 한다. 예: `harness/scripts-mac/*.sh`에 xcodebuild 빌드·테스트, SwiftUI `ImageRenderer` 스냅샷. Antigravity를 맥에서도 쓸지 사용자에게 확인 |

### 키체인 읽기 주의

- **읽는 방법 두 가지** (맥에서 실험한 뒤 ADR로 정한다)
  1. Security 프레임워크의 `SecItemCopyMatching`. 처음 읽을 때 "키체인 접근 허용" 창이 뜬다. Claude Code가 토큰을 갱신하면서 항목을 다시 쓰면 또 물을 수 있다(확인 필요).
  2. `/usr/bin/security find-generic-password -s "Claude Code-credentials" -w`를 하위 프로세스로 실행. 커뮤니티 도구들이 많이 쓰는 방식이다.
- **refresh token 처리**: 키체인 항목에는 refresh token도 들어 있다. `accessToken`, `expiresAt`, `subscriptionType`만 꺼내고 나머지는 바로 버린다. 키체인에는 절대 쓰지 않는다(ADR-002와 같다).
- **실험할 때 토큰 값을 출력하지 않는다.** 항목이 있는지만 볼 때는 `-w` 없이 `security find-generic-password -s "Claude Code-credentials"`를 쓴다. 이 명령은 속성만 보여 준다.

## 6. 그대로 가져다 쓸 것

- **API 계약**: `docs/02-design.md` §3.1. 엔드포인트, 헤더(`anthropic-beta: oauth-2025-04-20`), 쓰는 필드, HTTP 결과 매핑.
- **상태 모델과 문구**: 같은 문서 §4.
- **사용량 카드 명세**(크기·색·간격): §5.1. 맥의 라이트 모드도 지원할지는 정해야 한다.
- **로직**: `src/ClaudeUsageTray.Core`를 Swift로 옮긴다.
  - `Usage/UsageParser.cs`: limits 해석과 대체 필드
  - `Usage/ResetTimeFormatter.cs`: "Resets at 5:30 PM" 같은 리셋 문구
  - `Account/PlanFormatter.cs`, `Account/AccountInfo.cs`: 플랜 이름, 이메일 마스킹
- **테스트 픽스처**: `harness/fixtures/*.json`. Swift 테스트에서도 같은 파일을 읽어 `tests/ClaudeUsageTray.Core.Tests`와 같은 기대값이 나오는지 확인한다.
- **불변 조건**: CLAUDE.md의 "불변 조건"을 전부 지킨다.
  - 토큰은 읽기만 한다.
  - 토큰을 로그·화면·파일에 남기지 않는다.
  - 보고서용 출력에서는 이메일을 마스킹한다.
  - 호출 간격: 자동 최소 1분, 수동 10초, 429 응답이면 `Retry-After`를 지킨다.

## 7. 맥북 준비 절차 (사용자가 직접 한다)

1. App Store에서 Xcode를, [brew.sh](https://brew.sh)에서 Homebrew를 설치한다.
2. GitHub 로그인과 저장소 받기(비공개라 로그인이 필요하다):
   ```sh
   brew install gh
   gh auth login
   gh repo clone freehoon/claude-usage-tray
   ```
3. 커밋 이메일을 noreply 주소로 맞춘다:
   ```sh
   git config --global user.email "20221659+freehoon@users.noreply.github.com"
   ```
4. Claude Code를 설치하고 Claude 계정으로 로그인한다. 그래야 키체인에 토큰이 생긴다.
5. 저장소 폴더에서 Claude Code를 시작하고, 이 문서부터 읽게 한다.

## 8. 맥 세션의 첫 작업 순서 (제안)

1. 이 문서와 `CLAUDE.md`, `harness/STATUS.md`를 읽는다.
2. §3의 확정 사항을 사용자에게 묻는다.
3. 키체인 접근을 실험한다(토큰 값 출력 금지).
4. `docs/01-requirements.md`, `docs/02-design.md`, `docs/03-decisions.md`에 macOS 절(FR/NFR/ADR)을 추가하고, `harness/verification-checklist.md`에 TC를 추가한다.
5. `mac/` 프로젝트를 만든다. Core 로직을 옮기고 픽스처 테스트를 통과시킨 다음 UI를 만든다.
6. `CLAUDE.md`의 구조·명령 표에 맥 항목을 추가하고 `harness/STATUS.md`를 갱신한다.
