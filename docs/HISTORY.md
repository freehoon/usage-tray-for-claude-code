# HISTORY — 개발 및 수정 이력

무엇을 만들고 고쳤는지 결과만 적는다. 논의와 결정 이유는 `docs/WORKLOG.md`, 현재 빌드 상태는 `harness/STATUS.md`에 있다.

## 2026.12.19(토)

- macOS판 `mac-b6` 보완: 우클릭 메뉴의 첫 항목이 가려지는 문제 수정 (U-07)
  - 달라진 점: 메뉴를 아이콘 아래 4pt에 띄움 → 메뉴 막대 아래로 내려서 띄움(아이콘 아래 4pt와 메뉴 막대 아래 1pt 중 더 낮은 쪽)
  - 체크리스트 MTC-23에 "첫 항목이 가려지지 않음" 추가
- 맥판 재설치: mac-b6(U-06, U-07 수정 포함. 예전 저장소에서 만든 빌드라 예전 이름) (08:21, 사용자 승인)
- 맥북 작업을 새 저장소(`usage-tray-for-claude-code`)로 옮김
  - 맥북에 새 저장소를 따로 받고(`~/projects/usage-tray-for-claude-code`) 커밋 이메일을 GitHub noreply 주소로 설정
  - 예전 저장소의 작업 폴더에 있던 mac-b6 변경(U-06, U-07)과 기록을 옮김
- macOS판 `mac-b6` 보완: 보이는 이름 변경 (ADR-015, 처리해야 할 문제 15번)
  - 달라진 점: Claude Usage Tray → **Usage Tray for Claude Code**(메인 창 제목, 종료 메뉴, 앱 표시 이름), 머리글·툴팁 "Claude Usage" → "Usage Tray"
  - 번들 ID, 앱 폴더 이름(`ClaudeUsageTray.app`), 설정·캐시·로그 폴더는 그대로
  - 맥 G4가 새 기준 이미지(`harness/reference/panel-golden.png`)로 통과. 맥용 기준 이미지는 따로 만들지 않음
  - 검증: `verify.sh --skip-live` G1~G5, G7 PASS(G2 60개, 메모리 85/98 MB)
- 맥판 화면 캡처 추가: `docs/images/mac-panel.png`(사용량 패널), `mac-main.png`(메인 창), `mac-menu.png`(우클릭 메뉴), `mac-menubar-icon.png`(메뉴 막대 아이콘). 예시 데이터로 찍어 개인 정보 없음
- README의 macOS 절에 맥 화면을 넣음
  - 달라진 점: "맥 화면 캡처도 그때 함께 올립니다. 그전까지 맥판은 예전 이름으로 표시됩니다" 삭제. 정식 공개 일정(2026.12.21 이후) 안내는 그대로

## 2026.12.18(금)

- macOS판 mac-b5 설치본 확인: 만료된 토큰이 자동으로 갱신됨(MTC-15, 로그 03:59 `renewal=Renewed`)
- mac-b5 보완: 잠자기에서 깨어나면 네트워크 오류 재시도 횟수를 처음으로 돌림
  - 달라진 점: 잠든 동안의 오류가 재시도 한 번을 써 버림 → 맥을 열 때마다 다시 한 번 재시도
- 맥판 재설치: 보완한 mac-b5 (07:54, 사용자 승인)
- macOS판 mac-b5 검증(Antigravity, 08:15): PASS(조건부), 새 결함 0, U-05 해결 확인
  - 테스트 헬퍼의 Swift 6 경고 2건 정리(보고서 제안)
- GitHub: `mac-b5-token-renewal` 브랜치 push, `main`에 fast-forward로 합침(비공개 저장소)
- 합쳐진 브랜치 정리: GitHub의 `macos-port`, `b4-token-renewal`, `mac-b5-token-renewal` 삭제
- macOS판 `mac-b6`: 로그인 때 설치본 대신 개발 빌드가 켜지는 문제 수정 (U-06)
  - 달라진 점: 개발 빌드도 로그인 항목 상태를 조회 → 설치본만 로그인 항목 API를 사용
  - 검증 게이트 G5에 확인 항목 추가, 체크리스트 MTC-55 추가
  - 로그인 항목을 설치본으로 되돌림
- (Windows PC) U-04 해결 확인: b4 설치본이 12-17, 12-18 부팅 때 만료된 토큰을 갱신하고 시작 5초 안에 사용량을 표시함(TC-15 로그 부분)
- (Windows PC) 공개 준비: `README.md`를 공개용으로 다시 씀(화면, 기능, 설치, 개인정보, 비공식 고지와 약관 안내, 만든 방법). 맥판 갱신 기능(mac-b5)도 반영
- (Windows PC) 화면 캡처 추가: `docs/images/windows-main.png`(메인 창), `docs/images/windows-tray.png`(트레이 패널). 예시 데이터로 찍어 개인 정보 없음
- (Windows PC) 블로그 소개 글 초안 작성(`artifacts/blog/`, 저장소 밖)
- (Windows PC) Windows판 `b5`: 공개 준비(ADR-015)
  - 보이는 이름 변경: Claude Usage Tray → **Usage Tray for Claude Code**(메인 창 제목·머리글, 툴팁, 설치 프로그램, 설치 파일 `UsageTray-Setup-<버전>.exe`). 내부 이름은 그대로라 기존 설치본 위에 업그레이드됨
  - G4 기준 이미지를 Claude 앱 화면 캡처에서 이 앱의 렌더링(`harness/reference/panel-golden.png`)으로 교체
  - `LICENSE`(MIT, freehoon) 추가, README에 라이선스·새 저장소 주소 반영
  - 검증: G1–G5, G7 PASS(G2 63개, 설치 파일 49.3 MB, 메모리 127/154 MB)
- (Windows PC) 새 저장소 `usage-tray-for-claude-code`에 이력 없이 첫 커밋(비공개). README·블로그 초안에 맥판 일정(마지막 검증 중, 2026.12.21 이후 정식 공개) 추가
- (Windows PC) 새 저장소 `freehoon/usage-tray-for-claude-code`를 **공개**로 전환(사용자 승인). Releases에 `v1.0.0` 게시: `UsageTray-Setup-1.0.0.exe`(SHA-256 `81e387ba…9277`), 설치 파일은 `verify.ps1 -SkipLive`(G5)에서 만든 것

## 2026.12.17(목)

- macOS판 `mac-b5`
  - FR-17을 맥판에 구현: 토큰이 만료돼 있으면 설치된 Claude Code를 창 없이 실행해 갱신하게 하고 바로 다시 조회
    - 달라진 점: 만료되면 Claude Code가 갱신할 때까지 이전 값 표시 → 앱이 Claude Code를 실행해 복구
    - Core에 `ClaudeCodeCli`, `TokenRenewer`, `ClaudeCodeRunner` 추가
  - 네트워크 오류면 1분 뒤 한 번 더 조회(`NetworkRetry`)
    - 달라진 점: 다음 주기(기본 5분)까지 기다림 → 1분 뒤 한 번 재시도
  - 테스트 15개 추가, 체크리스트 MTC-14·15·16 추가
  - 맥 빌드 스크립트: 항상 Command Line Tools를 쓰고, SDK 버전을 못 읽으면 실패로 끝냄
  - 맥판 설치: mac-b5 (사용자 승인)
- 맥판 인수인계 보강: `docs/04-macos-handoff.md` 맨 위에 다음 맥 작업(FR-17)과 맥에서 정할 것을 덧붙임
- b4 변경을 GitHub에 올림(맥북에서 이어서 작업하기 위해)

## 2026.12.16(수)

- Windows판 `b4`: PC를 켠 직후 사용량이 나오지 않는 문제 수정 (U-04)
  - 달라진 점: 토큰이 만료돼 있으면 안내만 하고 Claude Code가 갱신할 때까지 기다림 → 설치된 Claude Code를 창 없이 실행해 갱신하게 하고 바로 다시 조회(FR-17)
  - Core에 `ClaudeCodeCli`, `TokenRenewer` 추가, 앱에 `ClaudeCodeRunner` 추가
  - 테스트 `TokenRenewalTests` 추가(전체 63개 통과), 체크리스트 TC-14·TC-15 추가
  - 설치 파일을 새로 만듦(`artifacts/installer/ClaudeUsageTray-Setup-1.0.0.exe`)
- 문서: FR-17, 설계 §3.4, ADR-014 추가. `README.md`의 로그인 정보 설명 수정

## 2026.12.04(금)

- macOS판 `mac-b1` 구현 (맥북, Swift)
  - Core(`mac/Sources/UsageCore`)
    - 경로 해석, 자격 증명 읽기(키체인 → `.credentials.json` 순), 계정 정보, 사용량 API 클라이언트, 파서, 리셋 시각 포매터, `UsageProbe`
    - Windows Core와 같은 규칙으로 옮겼고, 같은 픽스처(`harness/fixtures/*.json`)와 같은 기대값으로 테스트한다
  - 앱(`mac/Sources/ClaudeUsageTray`)
    - 메뉴 막대 아이콘: 5시간 사용률 링과 퍼센트 숫자, 툴팁
    - 사용량 패널: 아이콘 아래로 내려오는 284pt 폭 패널. 카드는 참조 이미지와 같은 크기·색
    - 메인 창: ACCOUNT / USAGE / SETTINGS
    - 우클릭 메뉴: 사용량 창 열기, 지금 새로고침, 로그인 시 자동 실행, 종료
    - 로그인 시 자동 실행(`SMAppService`), 단일 인스턴스, 설정·캐시·로그 저장
    - 검증 훅: `--selftest`, `--snapshot`, `--fixture`, `--simulate`, `--now`, `--tz`, `--show-flyout`
  - 검증 도구
    - `panel-measure`: 카드 스냅샷과 참조 이미지의 픽셀 비교
    - `window-info`: 실행 중인 앱의 창 좌표 조회
  - 하네스(`harness/scripts-mac/`)
    - `build.sh`, `test.sh`, `verify.sh`(게이트 G1~G7), `package.sh`, `install.sh`, `uninstall.sh`
    - 체크리스트 `harness/verification-checklist-mac.md`(MTC-01~62), Antigravity 워크플로 `/verify-mac`
  - 결과: `verify.sh --skip-live` 전체 PASS, 실제 셀프테스트(G6) PASS. 수치는 `harness/STATUS.md`의 "macOS판" 절
- 문서
  - `docs/01-requirements.md` §8, `docs/02-design.md` §10, `docs/03-decisions.md` ADR-009~013 추가
  - `docs/00-harness.md` §7, `AGENTS.md`·`CLAUDE.md`의 macOS 절, `README.md`의 macOS 설치·사용 절 추가
  - `harness/STATUS.md`에 "macOS판" 절 추가
  - `docs/HISTORY.md`, `docs/WORKLOG.md` 새로 만듦
    - 달라진 점: 이력을 `harness/STATUS.md`의 "지난 빌드 기록"에만 적음 → 날짜별 이력은 이 문서, 과정은 `WORKLOG.md`에 적음
  - `docs/SPEC.md` 새로 만듦: 두 판의 확정 사양 요약과 세부 문서(`01`~`03`) 위치
- 맥판 설치: 이 맥의 `/Applications/ClaudeUsageTray.app` (mac-b1), 로그인 시 자동 실행 켜짐
- macOS판 첫 검증(Antigravity, 23:46): PASS(조건부), 새 결함 DEF-002(S4)
- macOS판 `mac-b2`
  - DEF-002 수정: 미로그인 안내의 `/login`이 줄바꿈으로 나뉘지 않게 함
  - 맥 체크리스트 보완: 런타임 점검은 일반 터미널 권한으로, MTC-34는 설치본 로그로 확인
- macOS판 mac-b2 검증(Antigravity, 23:56): PASS(조건부), 새 결함 0, DEF-002 해결 확인
- macOS판 mac-b3 (2026.12.05 00시대 작업)
  - U-02 수정: 메뉴 막대 아이콘 우클릭에 패널 대신 메뉴(사용량 창 열기 / 지금 새로고침 / 로그인 시 자동 실행 / 종료)가 뜨게 함
  - 검증 훅 `--show-menu` 추가, MTC-23을 R+M으로
- macOS판 mac-b3 검증(Antigravity, 2026.12.05 00:12): PASS(조건부), 새 결함 0, U-02 해결 확인
- macOS판 mac-b4 (2026.12.05 07시대 작업)
  - U-03 수정: 재로그인 때 메인 창이 열리던 문제. 로그인 후 120초 안에 시작하면 창 없이 시작(`LoginSession`)
    - 달라진 점: 로그인 실행 판단 Apple 이벤트만 → Apple 이벤트 또는 로그인 직후 시작
  - 시작 로그에 `Login launch check` 추가, 테스트 `LoginSessionTests` 5개
- 맥판 재설치: mac-b4 (2026.12.05 07:37, 사용자 승인)
- 재로그인 확인(07:39): 로그인 시 창 없이 시작 정상(MTC-54, U-03 해결)
- macOS판 mac-b4 검증(Antigravity, 08:15): PASS(조건부), 새 결함 0, U-03 해결 확인
  - 맥 체크리스트 MTC-13 절차 보완(새로고침 아이콘을 누르는 시점)
- GitHub: `macos-port` 브랜치 push, `main`에 fast-forward로 합침(비공개 저장소). 이제 `main` 하나에 Windows판(`src/`)과 macOS판(`mac/`)이 함께 있다
- 그 밖에
  - `.gitignore`에 `.build/`, `.swiftpm/`, `.DS_Store` 추가
  - `docs/04-macos-handoff.md`(인수인계 문서) 추가 — Windows PC 세션에서 작성

## 2026.12.03(목)

이 문서를 만들기 전의 기록이다. `harness/STATUS.md`와 커밋 이력에서 옮겼다.

- Windows판 v1.0.0
  - b1: 트레이 앱, 설치 프로그램, 검증 하네스 최초 구현. 검증 결과 FAIL(DEF-001: 메모리가 NFR-04 초과)
  - b2: DEF-001 해결. 단일 파일 압축 끔(ADR-005), 소프트웨어 렌더링(ADR-007), 메모리 기준 200 MB(ADR-008). 검증 결과 PASS(조건부)
  - b3: 트레이 우클릭 메뉴의 선택 색이 읽기 어려운 문제(U-01) 수정, 메뉴 스냅샷 훅 추가. 사용자가 설치본에서 해결 확인
