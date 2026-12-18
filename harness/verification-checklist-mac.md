# 검증 체크리스트 — macOS판 (Antigravity용)

> 기준 문서: `docs/01-requirements.md` §8(맥 요구사항), `docs/02-design.md` §10(맥 설계). Windows판은 `harness/verification-checklist.md`.
> 실행 위치: 저장소 루트. 필요한 도구는 Xcode Command Line Tools뿐이다(`xcode-select --install`).
> 종류: **A** 자동(스크립트 판정) · **V** 시각(이미지 보고 판정) · **R** 런타임(앱을 띄워 좌표·로그로 판정) · **M** 수동(사람 손이 필요 — 사용자에게 요청)
> TC 번호는 Windows판과 같은 내용을 가리키도록 맞췄고, 앞에 **M**을 붙였다(MTC-01 = TC-01의 맥판).

공통 준비:

```sh
export CLAUDE_USAGE_TRAY_DATA_DIR="$PWD/harness/out/data"   # 사용자 실제 설정 보호
APP="$PWD/artifacts/mac/ClaudeUsageTray.app/Contents/MacOS/ClaudeUsageTray"
WINFO="$PWD/mac/.build/release/window-info"
```

## 1. 자동 게이트 (verify.sh)

```sh
harness/scripts-mac/verify.sh
```

| Gate | 내용 | PASS 기준 | 요구사항 |
|---|---|---|---|
| G1 | Release 빌드(클린) + `.app` 조립 + ad-hoc 서명 | exit 0, 경고 0 | — |
| G2 | 단위 테스트(Swift Testing) | 실패 0 | FR-01, FR-03, FR-04, FR-11, FR-12, FR-17, NFR-01, NFR-03 |
| G3 | 스냅샷 10종 렌더링 | 모든 PNG 생성 | FR-02, FR-12, FR-15 |
| G4 | 카드 vs 참조 픽셀 비교(`panel-measure`) | 크기 ±3px, 바 y ±3px, 색 `#181818/#454545/#0078D4` | FR-02 |
| G5 | zip 패키지 + 서명 확인 + 패키지 앱 메모리 + 두 번째 실행 + 개발 빌드의 로그인 항목 미사용 | `artifacts/mac/ClaudeUsageTray-<ver>-mac.zip` 생성, 상주 메모리가 `--background` 유휴·메인 창 표시 모두 150 MB 미만, 두 번째 실행은 exit 0이고 메인 창 1개, 개발 빌드 셀프테스트의 `autoStart.status`가 `notInstalledCopy` | FR-10, FR-13, FR-14, NFR-04 |
| G6 | 실제 계정 셀프테스트 | exit 0 (`2`·`3`은 BLOCKED = 환경 문제, 결함 아님) | FR-01, FR-09 |
| G7 | 비밀 스캔 | 산출물·로그·보고서에 토큰 값 없음(필드 이름만 언급하는 것은 허용) | NFR-01 |

- G5는 픽스처 인스턴스를 메뉴 막대에 약 6초 띄우고 메인 창을 잠깐 보여 준다.
- G6은 사용량 API를 **1번** 호출한다. 네트워크 없이 돌리려면 `--skip-live`.
- G7은 키체인의 실제 토큰을 파이프로 `grep`에 넘겨 찾는다. 토큰은 출력·저장되지 않는다.

## 2. 테스트 케이스

### 2.1 표시 (기준 이미지 일치)

스냅샷은 `harness/out/snapshots/`. `card.png`는 1배율(기준 이미지와 같은 284px 폭), `card@2x.png`·`flyout@2x.png`·`main@2x.png`는 눈으로 보기 좋은 2배율이다.

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| MTC-01 | V | FR-02 | `card.png`와 `harness/reference/panel-golden.png`를 나란히 비교 | 제목 "USAGE", 3행(Session (5hr) 14% / Weekly (7 day) 55% / Fable limit 75%), 바 길이 비율, 리셋 문구 "Resets at 5:30 PM", "Resets Mon, Dec 7 at 4:00 PM"이 같다. 글꼴은 맥 시스템 글꼴(SF)이라 글자 모양이 다른 것은 허용 |
| MTC-02 | V | FR-02, 설계 §10.5 | `flyout.png` | 카드 + 구분선 + 하단 바("Updated 12:59 PM", 새로고침·창 열기 아이콘), 둥근 모서리 8 |
| MTC-03 | V | FR-08, FR-09, FR-16 | `main.png` | ACCOUNT(이름·이메일·조직·플랜·"로그인됨"), USAGE, SETTINGS(로그인 시 자동 실행, 메뉴 막대에 퍼센트 표시, 1/2/5/10/15분), 하단 버전·링크 |
| MTC-04 | V | FR-03, NFR-03 | `card-critical.png` | 100% 행은 빨간 바, "Cowork limit", "Monthly credits"도 표시, 리셋 시각 없는 행은 빈 줄 없이 접힘 |
| MTC-05 | V | FR-01 | `card-legacy.png` | 구버전 응답 → Session 42% / Weekly 61% / Opus limit 12% |
| MTC-06 | V | FR-12 | `card-empty.png` | "표시할 사용량 한도 정보가 없습니다." |

### 2.2 오류 상태

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| MTC-10 | V | FR-12 | `flyout-token-expired.png` | 이전 값 3행 유지 + 노란 문구 "로그인 토큰이 만료되었습니다…(표시 값: … 기준)" |
| MTC-11 | V | FR-09, FR-12 | `main-not-logged-in.png` | 계정 칸 "—", 배지 "로그인 필요", USAGE에 `/login` 안내 |
| MTC-12 | V | FR-12, NFR-02 | `card-rate-limited.png` | "요청이 많아 2분 후 다시 시도합니다." |
| MTC-13 | R+M | FR-12 | 아래 "오류 패널" 명령 → (사용자에게 요청) 패널을 닫지 않은 채 10~55초 사이에 새로고침 아이콘 클릭. 패널을 닫았다가 60초 넘어 다시 열면 앱이 스스로 새로고침해(FR-11) 오류 문구가 먼저 사라진다 | 처음엔 이전 값 + "사용량 서버에 연결할 수 없습니다" 문구(패널 높이가 정상보다 큼), 새로고침 후 정상 값. 앱은 종료되지 않음 |

| MTC-14 | A | FR-17, ADR-014 | G2의 `TokenRenewalTests`, `ClaudeCodeRunnerTests` | 만료 → Claude Code 실행 → 갱신되면 같은 조회에서 Ok. 실패하면 TokenExpired로 남고 API를 부르지 않음. 재시도 간격 2·4·8·16·30분, 수동 새로고침은 즉시. `.app` 안의 실행 파일을 고르지 않음. 시간이 넘어도 프로세스를 종료하지 않음 |
| MTC-15 | M | FR-17 | mac-b5 이상 설치본에서 Claude Code·Claude 앱을 쓰지 않고 토큰이 만료될 때까지(최대 8시간) 둔 뒤, 설치본 로그(`~/Library/Logs/ClaudeUsageTray/app.log`, 읽기만) 확인 | `Claude Code run: Completed`에 이어 `Usage state: Ok (… detail=renewal=Renewed)`. 패널에 만료 안내가 없고, 창이나 터미널이 뜨지 않음. Claude Code는 로그인된 상태 그대로 |
| MTC-16 | R | FR-11, NFR-02 | 아래 §2.3의 "오류 패널" 명령을 아무것도 누르지 않고 70초 이상 둔 뒤 로그 확인 | `Usage state: NetworkError` → `Network error: one retry in 60 s` → 60초 이상 뒤 `Usage state: Ok`. 잠자기에서 깬 뒤에는 연속 오류 중이어도 다시 한 번 재시도한다(설치본 로그로만 확인 가능) |

### 2.3 메뉴 막대 · 패널 (런타임)

이 절의 명령은 **샌드박스가 아닌 일반 터미널 권한**으로 실행한다. 제한된 셸 샌드박스에서는 `pgrep`/`pkill`이 `sysmond`에 접근하지 못하거나 `window-info`가 메뉴 막대 `anchor={{0,-11}}`처럼 잘못 잴 수 있다(mac-b1 보고서 제안).

이 환경의 셸은 화면을 캡처할 권한이 없을 수 있다(`screencapture`가 `could not create image from display`로 실패 — 제품 결함 아님). 그래서 **위치·크기는 좌표로 판정**한다. `window-info`는 화면 내용이 아니라 창의 좌표만 읽으므로 권한이 필요 없다. 좌표는 화면 왼쪽 위가 원점인 포인트 단위다.

```sh
# 패널 자동 열기 + 슬라이드 샘플링(20ms 간격) + 최종 위치
"$APP" --background --fixture "$PWD/harness/fixtures/usage-live-2026-12-03.json" --show-flyout &
sleep 0.55; PID=$(pgrep -f "ClaudeUsageTray --background --fixture" | head -1)
"$WINFO" --pid $PID --samples 24 --interval-ms 20 | grep '"layer":25'    # 슬라이드 중
sleep 2; "$WINFO" --screen; "$WINFO" --pid $PID                          # 최종
grep "Flyout shown" "$CLAUDE_USAGE_TRAY_DATA_DIR/logs/app.log" | tail -1
# 개발 빌드만 종료한다(설치본 /Applications/ClaudeUsageTray.app 은 건드리지 않는다)
pkill -f "$APP"

# 오류 패널 (MTC-13)
"$APP" --background --fixture "$PWD/harness/fixtures/usage-live-2026-12-03.json" --simulate NetworkError --show-flyout &
```

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| MTC-20 | R | FR-06 | 위 명령의 최종 좌표와 로그 | 패널(layer 25, 폭 284)이 메뉴 막대 **바로 아래**(로그의 `anchor` 아래쪽에서 6pt), 아이콘 가운데 아래(화면 끝에서는 8pt 안쪽)에 있고 화면 밖으로 나가지 않는다 |
| MTC-21 | R | FR-06 | 슬라이드 샘플 | 약 200ms 동안 `alpha`가 0→1, `y`가 10pt 위에서 최종 위치로 내려온다. 높이는 그대로 |
| MTC-22 | M | FR-06 | 사용자에게 요청: 메뉴 막대 아이콘 클릭 → 바깥 클릭 → 아이콘 클릭 두 번 → 패널을 연 채 Esc | 열림 → 닫힘 → 한 번 클릭에 다시 열림, 두 번째 클릭에 닫힘 → Esc로 닫힘. 닫히자마자 다시 열리는 깜빡임 없음 |
| MTC-23 | R+M | FR-07 | (R) `"$APP" --background --fixture "$PWD/harness/fixtures/usage-live-2026-12-03.json" --show-menu &` → 2초 뒤 `"$WINFO" --pid <pid>`와 로그 `Status menu shown`. 끝나면 `pkill -f "$APP"`. (M) 아이콘 우클릭(또는 control+클릭) | (R) 로그에 `Status menu shown (items=6)`(구분선 2개 포함), 이 앱의 창 중 패널(layer 25, 폭 284)이 **없음**. (M) 우클릭에 패널이 아니라 메뉴가 뜸: 사용량 창 열기 / 지금 새로고침 / 로그인 시 자동 실행(체크 상태가 실제와 일치) / 종료. 네 항목이 모두 보이고 첫 항목 위에 스크롤 화살표가 없음(U-07, 기대 모습 `docs/screenshots/mac/menu.png`). 각 항목이 동작 |
| MTC-24 | M | FR-05, FR-16 | 아이콘 보기, 마우스 올리기, 설정에서 "메뉴 막대에 퍼센트 표시" 끄고 켜기 | 링에 5시간 사용률만큼 파란 호, 옆에 `8%` 같은 숫자. 툴팁 "Usage Tray" + "Session …% · Weekly …% · …". 설정을 끄면 숫자만 사라짐. 밝은/어두운 메뉴 막대 모두에서 읽힘 |
| MTC-25 | M | FR-06 | 보조 모니터가 있으면 그쪽 메뉴 막대의 아이콘 클릭 | 패널이 그 모니터의 아이콘 아래에 뜸 |

### 2.4 메인 창 · 설정

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| MTC-30 | R | FR-08 | `"$APP" --fixture "$PWD/harness/fixtures/usage-live-2026-12-03.json" &` → 2초 뒤 `"$WINFO" --pid <pid>`와 로그 `Main window shown` | layer 0, 폭 420의 창이 화면 가운데 부근에 있음. (M) 제목 표시줄이 어둡고 제목이 "Usage Tray for Claude Code", 머리글이 "Usage Tray"(ADR-015, 기대 모습 `docs/images/mac-main.png`) |
| MTC-31 | M | FR-08 | 메인 창의 빨간 닫기 버튼 또는 ⌘W | 창만 사라지고 메뉴 막대 아이콘은 남음. Dock에 아이콘이 없음. 아이콘 우클릭 → "사용량 창 열기"로 다시 열림 |
| MTC-32 | M | FR-10 | **설치본에서**: 자동 실행 스위치 끄기/켜기 후 시스템 설정 › 일반 › 로그인 항목 확인 | 켜면 목록에 "Usage Tray for Claude Code"(mac-b5까지의 설치본은 "Claude Usage Tray")가 있고, 끄면 없음. 로그에 `AutoStart set to …` |
| MTC-33 | M | FR-11 | 새로고침 간격 2분 선택 → 앱 종료 → `harness/out/data/settings.json` 확인 | `"RefreshIntervalMinutes" : 2`, 재실행 시 2분 선택 유지 |
| MTC-34 | A | FR-11, NFR-02 | 로그에서 `Usage state:` 줄의 시간 간격. 자동 게이트의 `harness/out/data/logs/app.log`는 짧은 픽스처 실행뿐이므로, 설치본 로그 `~/Library/Logs/ClaudeUsageTray/app.log`(읽기만)를 쓰거나 개발 빌드를 간격 2분으로 5분 이상 실행해 본다 | 설정 간격대로 기록, 1분 미만 간격 없음(수동 새로고침·패널 열기 제외) |
| MTC-35 | M | 설계 §10.6 | 메인 창에서 ⌘R, ⌘Q | ⌘R은 새로고침, ⌘Q는 앱 종료(아이콘도 사라짐) |

### 2.5 단일 인스턴스 · 실제 계정

| TC | 종류 | 요구사항 | 절차 | 기대 결과 |
|---|---|---|---|---|
| MTC-40 | A | FR-13 | G5 결과의 `second launch exit=0, main windows=1` | 두 번째 프로세스는 바로 종료, 기존 인스턴스의 메인 창이 뜸 |
| MTC-41 | A | FR-01, FR-09 | G6 결과 `harness/out/selftest.json` | `status: Ok`, `limits` 3개 이상, `credentials.source: keychain`, `account.plan` 존재, `emailMasked`가 `x***@domain` 형식, 조직명에 전체 이메일 없음 |
| MTC-42 | M | FR-09 | `selftest.json`과 Claude 앱 사용량 카드(또는 claude.ai/settings/usage) 비교 | 퍼센트 ±1 이내, 리셋 시각 일치 |

### 2.6 설치 · 제거 — **사용자 승인 후에만**

```sh
harness/scripts-mac/install.sh      # /Applications 에 복사하고 실행. 설치본 첫 실행은 로그인 항목을 켠다
harness/scripts-mac/uninstall.sh    # 종료, 로그인 항목 해제, 앱·캐시·로그 삭제(설정은 남김)
```

| TC | 종류 | 요구사항 | 기대 결과 |
|---|---|---|---|
| MTC-50 | M | FR-14 | 관리자 암호 없이 `/Applications/ClaudeUsageTray.app` 생성, 경고 없이 실행, 메뉴 막대에 아이콘 |
| MTC-51 | M | FR-10 | 설치본 첫 실행 뒤 "로그인 항목 추가됨" 알림, 메인 창의 자동 실행 스위치가 켜져 있음, `settings.json`에 `"AutoStartInitialized" : true` |
| MTC-53 | M | FR-14 | 제거 후 앱·`~/Library/Caches/ClaudeUsageTray`·`~/Library/Logs/ClaudeUsageTray` 없음, 로그인 항목 목록에서 사라짐 |
| MTC-54 | M | FR-10 | 설치 후 맥에서 로그아웃/로그인 → 창 없이 메뉴 막대 아이콘만 나타남. 로그에 `quiet=true, loginItem=true` (`loginItem`은 Apple 이벤트 또는 로그인 후 120초 안 시작, ADR-011) |

| MTC-55 | A | FR-10, ADR-011 | `harness/scripts-mac/verify.sh`(G6 포함)를 돌리기 전과 뒤에 아래 명령 | 로그인 항목의 URL이 두 번 모두 `/Applications/ClaudeUsageTray.app`이고 Generation이 그대로다(검증이 로그인 항목을 개발 빌드로 옮기지 않음). 설치본이 없거나 자동 실행이 꺼져 있으면 N/A |

```sh
# MTC-55 (read-only)
sfltool dumpbtm | grep -A8 "Name: ClaudeUsageTray" | grep -E "URL|Generation"
```

### 2.7 보안 (NFR-01, ADR-002, ADR-010)

| TC | 종류 | 절차 | 기대 결과 |
|---|---|---|---|
| MTC-60 | A | G7 | PASS |
| MTC-61 | A | 앱 실행 전후로 아래 명령의 `mdat` 값을 비교(이 명령은 속성만 보여 준다. `-w`나 `-g`를 붙이지 말 것) | 앱이 키체인 항목을 수정하지 않음. 토큰이 만료돼 FR-17이 동작하면 Claude Code가 항목을 바꾸므로, 로그에 `Claude Code run`이 없는 실행으로 비교한다 |
| MTC-62 | A | 아래 명령 결과 검토 | refresh token을 읽거나 보내는 코드 없음, 키체인에 쓰는 API 호출 없음 |

```sh
# MTC-61 (attributes only; never add -w or -g)
security find-generic-password -s "Claude Code-credentials" | grep '"mdat"'

# MTC-62
grep -rn "refreshToken" mac/Sources
grep -rnE "SecItemAdd|SecItemUpdate|SecItemDelete|add-generic-password|delete-generic-password" mac/Sources
```
