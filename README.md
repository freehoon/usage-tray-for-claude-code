# Usage Tray for Claude Code

Claude Code 구독 사용량(5시간 세션, 주간, 모델별 주간 한도)을 Windows 트레이와 macOS 메뉴 막대에서 바로 보여 주는 작은 프로그램입니다.

> **비공식 프로그램입니다.** Anthropic이 만들거나 보증한 프로그램이 아닙니다. 쓰기 전에 아래 [알아 두실 점](#알아-두실-점)을 먼저 읽어 주세요.

> **지금은 Windows판을 먼저 공개합니다.** macOS판은 마지막 검증 중이며, 2026년 12월 21일 이후에 정식으로 올릴 예정입니다.

<p align="center">
  <img src="docs/images/windows-tray.png" alt="트레이 아이콘을 클릭하면 작업표시줄 위로 열리는 사용량 패널" width="388">
  &nbsp;
  <img src="docs/images/windows-main.png" alt="메인 창: 계정, 사용량, 설정" width="406">
</p>
<p align="center"><sub>왼쪽: 트레이 아이콘을 클릭하면 열리는 패널 · 오른쪽: 메인 창 (화면의 계정과 수치는 예시입니다)</sub></p>

## 주요 기능

- **세 가지 한도를 한눈에**: Session (5hr), Weekly (7 day), 모델별 주간 한도(예: Fable limit)의 사용률과 리셋 시각을 보여 줍니다. 한도에 거의 닿으면 막대가 빨간색으로 바뀝니다.
- **트레이 아이콘**: 5시간 세션 사용률을 링 모양으로 보여 줍니다. 마우스를 올리면 세 한도가 툴팁으로 나오고, 클릭하면 작업표시줄 위로 사용량 패널이 열립니다.
- **메인 창**: 계정 정보, 사용량, 설정(Windows 시작 시 자동 실행, 새로고침 간격)을 한 화면에서 봅니다.
- **조용한 자동 실행**: Windows에 로그인하면 창 없이 트레이에서 시작합니다.
- **로그인이 만료돼도 바로 표시**: PC를 켰을 때 Claude Code 로그인이 만료돼 있으면, 설치된 Claude Code가 스스로 갱신하게 한 뒤 바로 사용량을 읽어 옵니다.
- **오류에 강함**: 네트워크가 끊기거나 API가 응답하지 않으면 마지막 값을 유지하고 안내 문구를 보여 줍니다.

## Windows

### 필요한 것

- Windows 10(1809 이상) 또는 Windows 11, 64비트(x64)
- Claude 구독 계정(Pro, Max 등)으로 로그인한 **Claude Code**. 터미널에서 `claude`를 실행한 뒤 `/login`으로 로그인해 두면 됩니다.
- .NET은 따로 설치하지 않아도 됩니다(설치 파일에 들어 있습니다).

### 설치

1. [Releases](https://github.com/freehoon/usage-tray-for-claude-code/releases) 페이지에서 `UsageTray-Setup-<버전>.exe`를 받습니다.
2. 받은 파일을 실행합니다. 관리자 권한은 필요 없습니다.
   - 코드 서명이 없는 프로그램이라 "Windows의 PC 보호" 창이 뜰 수 있습니다. **추가 정보 → 실행**을 누르면 설치가 계속됩니다.
3. "Windows 시작 시 자동 실행"은 기본으로 켜져 있습니다.
4. 설치가 끝나면 메인 창이 열리고 트레이에 아이콘이 생깁니다.

**트레이 아이콘이 보이지 않을 때**: Windows 11은 새로 설치한 프로그램의 아이콘을 작업표시줄의 **^**(숨겨진 아이콘) 안에 넣습니다. ^를 눌러 아이콘을 작업표시줄로 끌어 놓거나, **설정 › 개인 설정 › 작업 표시줄 › 기타 시스템 트레이 아이콘**에서 Usage Tray for Claude Code를 켜면 항상 보입니다.

**제거**: 설정 › 앱 › 설치된 앱 › Usage Tray for Claude Code › 제거. 자동 실행 항목과 캐시도 함께 지워집니다.

### 사용

| 동작 | 결과 |
|---|---|
| 트레이 아이콘 클릭 | 사용량 패널 열기/닫기 |
| 트레이 아이콘 우클릭 | 사용량 창 열기 · 지금 새로고침 · 자동 실행 켜기/끄기 · 종료 |
| 트레이 아이콘에 마우스 올리기 | 요약 툴팁 (예: Session 15% · Weekly 56% · Fable 75%) |
| 패널 아래 버튼 | 지금 새로고침 · 웹에서 사용량 페이지 열기 |
| 메인 창 닫기(X) | 트레이로 숨김(종료되지 않음) |

새로고침 간격은 메인 창의 SETTINGS에서 1, 2, 5, 10, 15분 중에 고릅니다(기본 5분). 패널을 열 때 마지막 조회가 1분 넘게 지났으면 바로 다시 조회합니다.

## macOS

> **맥판은 지금 마지막 검증 중이며, 2026년 12월 21일 이후에 정식으로 올릴 예정입니다.**

<p align="center">
  <img src="docs/images/mac-panel.png" alt="메뉴 막대 아이콘을 클릭하면 열리는 사용량 패널" width="330">
  &nbsp;
  <img src="docs/images/mac-main.png" alt="메인 창: 계정, 사용량, 설정" width="400">
</p>
<p align="center"><sub>왼쪽: 메뉴 막대 아이콘을 클릭하면 열리는 패널 · 오른쪽: 메인 창 (화면의 계정과 수치는 예시입니다)</sub></p>

<p align="center">
  <img src="docs/images/mac-menubar-icon.png" alt="메뉴 막대의 링 아이콘과 5시간 세션 사용률" width="70">
  &nbsp;
  <img src="docs/images/mac-menu.png" alt="우클릭 메뉴: 사용량 창 열기, 지금 새로고침, 로그인 시 자동 실행, 종료" width="283">
</p>
<p align="center"><sub>왼쪽: 메뉴 막대 아이콘(숫자는 5시간 세션 사용률) · 오른쪽: 아이콘을 우클릭하면 나오는 메뉴</sub></p>

macOS 13 이상, Apple 실리콘 맥에서 동작합니다(최신 macOS 권장). 지금은 **개인용 빌드**만 있습니다. 쓰려는 맥에서 직접 빌드해 설치하는 방식이라 Apple 개발자 계정이 필요 없습니다.

### 설치

1. Xcode Command Line Tools를 설치합니다(이미 있으면 건너뜁니다).

   ```sh
   xcode-select --install
   ```

2. 저장소 루트에서 설치 스크립트를 실행합니다. 빌드한 뒤 `/Applications/ClaudeUsageTray.app`으로 복사하고 실행합니다.

   ```sh
   harness/scripts-mac/install.sh
   ```

3. 미리 Claude Code에 로그인해 두어야 합니다(터미널에서 `claude` 실행 후 `/login`).

설치본을 처음 실행하면 "로그인 시 자동 실행"이 한 번 켜집니다. 메인 창의 SETTINGS나 시스템 설정 › 일반 › 로그인 항목에서 끌 수 있습니다.

제거:

```sh
harness/scripts-mac/uninstall.sh
```

앱, 로그인 항목, 캐시, 로그를 지웁니다. 설정(`~/Library/Application Support/ClaudeUsageTray`)은 남깁니다.

다른 맥으로 `artifacts/mac/ClaudeUsageTray-<버전>-mac.zip`을 옮겨 쓸 수도 있지만, Apple 공증을 받지 않은 앱이라 처음 열 때 macOS가 막습니다. 시스템 설정 › 개인정보 보호 및 보안에서 "그래도 열기"를 눌러야 합니다.

### 사용

| 동작 | 결과 |
|---|---|
| 메뉴 막대 아이콘 클릭 | 사용량 패널 열기/닫기 (바깥을 클릭하거나 Esc를 눌러도 닫힘) |
| 메뉴 막대 아이콘 우클릭 또는 control+클릭 | 사용량 창 열기 · 지금 새로고침 · 로그인 시 자동 실행 · 종료 |
| 메뉴 막대 아이콘에 마우스 올리기 | 요약 툴팁 |
| 메인 창 닫기(빨간 버튼, ⌘W) | 창만 닫힘. 앱은 메뉴 막대에 남음 |
| ⌘R / ⌘Q (메인 창이 앞에 있을 때) | 새로고침 / 종료 |

아이콘 옆의 숫자는 5시간 세션 사용률입니다. 메인 창 SETTINGS의 "메뉴 막대에 퍼센트 표시"로 끌 수 있습니다. Dock에는 아이콘이 나오지 않습니다.

### Windows판과 다른 점

- 로그인 정보는 파일이 아니라 **키체인**(항목 이름 `Claude Code-credentials`)에서 읽습니다. 읽기만 하고 고치지 않습니다. 키체인에 없으면 `~/.claude/.credentials.json`을 읽습니다.
- 설정은 `~/Library/Application Support/ClaudeUsageTray`, 캐시는 `~/Library/Caches/ClaudeUsageTray`, 로그는 `~/Library/Logs/ClaudeUsageTray`에 저장합니다.
- 네트워크 오류가 나면 1분 뒤 한 번 더 조회합니다. 맥을 잠자기에서 깨운 직후처럼 Wi-Fi가 아직 붙지 않았을 때를 위해서입니다.

## 동작 방식과 개인정보

- Claude Code가 저장해 둔 로그인 정보(Windows: `%USERPROFILE%\.claude\.credentials.json`, macOS: 키체인)의 액세스 토큰으로 Anthropic 사용량 API(`api.anthropic.com/api/oauth/usage`)를 조회합니다. Claude 앱의 사용량 화면과 같은 데이터입니다.
- 로그인 정보는 **읽기만** 합니다. 앱이 토큰을 직접 갱신하거나 파일에 쓰지 않습니다.
- 토큰이 만료돼 있으면 설치된 Claude Code를 `claude -p /usage`로 창 없이 한 번 실행합니다. 그러면 Claude Code가 자기 로그인을 갱신하고, 앱은 바로 다시 조회합니다. 이 명령은 모델을 부르지 않아 사용량 한도를 쓰지 않습니다. `claude` 명령이 설치돼 있지 않으면 Claude Code나 Claude 앱을 한 번 실행해야 다시 조회됩니다.
- 앱이 바깥으로 보내는 것은 위 사용량 조회뿐입니다. 설정·캐시·로그는 이 컴퓨터(Windows: `%APPDATA%\ClaudeUsageTray`, `%LOCALAPPDATA%\ClaudeUsageTray`, macOS: `~/Library` 아래)에만 저장되고, 토큰은 어디에도 기록하지 않습니다.

## 알아 두실 점

- **비공식 프로그램입니다.** Anthropic과 관계가 없고 Anthropic이 지원하지 않습니다. Claude와 Claude Code는 Anthropic의 상표입니다.
- **공개 문서가 없는 API를 씁니다.** 예고 없이 바뀌거나 막힐 수 있습니다. 응답을 해석하지 못하면 패널에 안내 문구가 나옵니다.
- **Anthropic 약관을 직접 확인해 주세요.** Claude Code [Legal and compliance](https://code.claude.com/docs/en/legal-and-compliance) 문서의 "Authentication and credential use" 절은 외부 도구가 구독 로그인 정보를 쓰는 것을 제한합니다. 이 프로그램은 내 컴퓨터에 저장된 내 로그인 정보로 내 사용량만 조회하고, 그 정보를 다른 곳으로 보내지 않습니다. 그래도 쓸지는 약관을 읽고 각자 판단해 주세요.

## 만든 방법

이 프로그램은 Anthropic의 AI 코딩 도구인 **Claude Code**로 만들었습니다. 요구사항 정리, 설계, 코드 작성, 문서화까지 Claude가 했고, 검증은 Antigravity가 따로 맡아 두 AI가 역할을 나눠 진행했습니다. 그 과정은 `docs/`(요구사항, 설계, 결정 기록, 날짜별 작업 기록)와 `harness/`(검증 체크리스트와 보고서)에 모두 남아 있습니다.

## 개발

| 문서 | 내용 |
|---|---|
| `docs/SPEC.md` | 사양 요약(먼저 읽을 문서) |
| `docs/00-harness.md` | Claude(분석·설계·구현) ↔ Antigravity(검증) 운영 방식 |
| `docs/01-requirements.md` | 요구사항(FR/NFR) |
| `docs/02-design.md` | 설계, API 계약, UI 실측값, 명령줄 옵션 |
| `docs/03-decisions.md` | 설계 결정(ADR) |
| `CLAUDE.md` / `AGENTS.md` | 각 에이전트 작업 규칙 |
| `harness/verification-checklist.md` | 검증 게이트와 테스트 케이스 (Windows) |
| `harness/verification-checklist-mac.md` | 검증 게이트와 테스트 케이스 (macOS) |
| `docs/HISTORY.md` / `docs/WORKLOG.md` | 날짜별 개발 이력 / 논의와 결정 과정, 처리해야 할 문제 |

### Windows

필요 도구: .NET SDK 10, Inno Setup 6

```powershell
winget install Microsoft.DotNet.SDK.10 --source winget
```

```powershell
winget install JRSoftware.InnoSetup --source winget --scope user
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File harness\scripts\package.ps1
```

설치 파일은 `artifacts\installer\UsageTray-Setup-<버전>.exe`에 만들어집니다.

> 코드와 폴더에는 예전 이름인 `ClaudeUsageTray`가 그대로 남아 있습니다. 보이는 이름만 바꿔서 기존 설치본이 설정을 그대로 유지한 채 업그레이드되도록 했습니다(`docs/03-decisions.md` ADR-015).

### macOS

필요 도구: Xcode Command Line Tools (Xcode 본체는 필요 없습니다)

```sh
harness/scripts-mac/build.sh                  # 빌드 + artifacts/mac/ClaudeUsageTray.app
harness/scripts-mac/test.sh                   # 단위 테스트
harness/scripts-mac/verify.sh --skip-live     # 검증 게이트 (실제 API 호출 생략)
harness/scripts-mac/package.sh                # artifacts/mac/ClaudeUsageTray-<버전>-mac.zip
```

## 라이선스

[MIT](LICENSE) © 2026 freehoon
