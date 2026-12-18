# 검증 보고서 — 빌드 b<번호> (<YYYY-MM-DD HH:mm>)

> 작성: Antigravity (또는 `Claude 검증 에이전트 (Antigravity 대체)`, docs/00-harness.md §5) · 파일명: `harness/reports/<YYYYMMDD-HHmm>-b<번호>.md`
> 기준: `harness/STATUS.md`의 "검증 요청" 범위, `harness/verification-checklist.md`

## 1. 요약

| 항목 | 값 |
|---|---|
| 판정 | PASS / PASS(조건부) / FAIL |
| 대상 버전 | 1.0.0 (STATUS.md 빌드 b<번호>) |
| 환경 | Windows <버전>, 배율 <100%>, 작업표시줄 <아래/위/…>, 모니터 <개수> |
| 자동 게이트 | G1 ✅ G2 ✅ G3 ✅ G4 ✅ G5 ✅ G6 ✅ G7 ✅ (G8 미실행/✅) |
| 새 결함 | S1 0 · S2 0 · S3 0 · S4 0 |

## 2. 자동 게이트

`harness/out/verify-result.json` 요약을 표로 옮긴다(상태, detail).

| Gate | 상태 | 비고 |
|---|---|---|
| G1 | | |

## 3. 테스트 케이스 결과

| TC | 결과 | 증거(파일 경로) | 메모 |
|---|---|---|---|
| TC-01 | PASS / FAIL / BLOCKED / N/A | harness/out/snapshots/card.png | |

## 4. 결함

각 결함은 아래 형식. ID는 보고서를 넘어 이어서 매긴다(이전 보고서의 마지막 번호 + 1).

### DEF-001 <한 줄 요약>

- 심각도: S1 / S2 / S3 / S4 (기준: docs/00-harness.md §6)
- 관련: TC-xx, FR-xx
- 재현 절차:
  1. …
- 기대 결과: …
- 실제 결과: …
- 증거: `harness/out/...png`, 로그 발췌(토큰·이메일 전체는 넣지 말 것)
- 추정 원인(선택): …

## 5. 이전 결함 재검증

| DEF | 이전 상태 | 이번 결과 |
|---|---|---|

## 6. 체크리스트 보완 제안 (선택)

검증하며 빠졌다고 느낀 TC가 있으면 제안한다. 체크리스트 파일은 Claude가 반영한다.
