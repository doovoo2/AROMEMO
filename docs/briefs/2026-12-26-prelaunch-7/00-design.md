# 출시 전 7가지 — 공통 설계 (2026-12-26, Opus)

사용자가 12-26에 승인한 일입니다. 시안: `mockup.png`(같은 폴더), 원본 `mockup-template.html`.
기준 커밋은 `944b4e3`. 작업 전에 저장소의 `AGENTS.md`를 읽습니다.

## 확정한 것
1. 첫 화면은 로그인이 아니라 **가진 향수 고르기**. 고르고 → 시작 → 기록하기, 세 번이면 첫 기록이 끝남.
2. 무료: **본품 5병 + 샘플 8개**(처음에는 10개였고, 시향 세트 하나가 보통 6~8개라 같은 날 8개로 바꿈). "살까 말까" 결과는 향수 **2개까지** 무료, 그다음은 PRO. 통계 1주일·레이어링 잠금·가격·체험 없음·환불 문구는 지금 그대로.
3. 결과 화면은 **A안(일기장 종이)**.
4. 로그인은 창으로 묻지 않음. 기록이 3개가 되면 홈에 **닫을 수 있는 작은 카드**로만 보여 줌. 첫 화면 오른쪽 위와 설정에서도 로그인할 수 있음.
5. **배너 광고 없이 출시**. 원격 스위치(`ads_enabled`)만 두고 기본값은 꺼짐.
6. 동의한 사람만 보내는 숫자 10개. 위치·일기·사진·향수 이름·계정·기기 식별자는 절대 보내지 않음.
7. "기록했어요"는 기기에 저장이 끝난 뒤에만 보임. 백업 권유는 기록 10개째, 그다음은 30일마다.

## 데이터(새 표 없음, drift schemaVersion 1 유지)
기록과 병 설정은 JSON이라 칸만 더합니다. **모르는 값·깨진 값은 그 칸만 비우고 나머지는 살립니다.** 옛 백업은 100% 열려야 하고, 백업 `currentVersion`은 1 그대로입니다(뜻이 바뀌는 칸이 없음).

`lib/data/bottle_supply.dart`
```dart
enum BottleKind { full, sample }                       // json 'kind': sample일 때만 씀. 없으면 full
enum BottleDecision { buy, sampleEnough, notForMe }    // json 'decision'
enum PriceCurrency { krw, usd, jpy, eur, gbp }         // json 'currency'
class BottlePrice { final double amount; final PriceCurrency currency; }  // json 'price' + 'currency'
// BottleSetting에 추가: kind, price?, boughtOn?(날짜만 'yyyy-MM-dd'), decision?, rebuy?(bool)
```
- `copyWith`·`newBottle`·`countingAllLogs`·`==`·`hashCode`·`toJson`에 모두 반영(값을 비우는 길도 필요).
- 샘플의 기본 용량은 2ml. `bottleSizeChoices` 맨 앞에 2를 더함.
- 값은 0보다 크고 1억 이하인 유한한 수만 받음.

`lib/data/models.dart`
```dart
enum ScentStay { strong, soft, gone }   // 잘 나요 / 은은해요 / 안 나요
enum WearAgain { yes, maybe, no }       // 네 / 글쎄요 / 아니요
class WearCheck { final ScentStay stay; final WearAgain again; final DateTime answeredAt; }
// SprayLog.check (WearCheck?), withCheck(WearCheck?) ; json 'check': {'stay','again','at'}
```
- `_with`·`edited`에도 넣음. 고치기에서 향수가 바뀌거나 레이어링이 되면 답을 비움. 뿌린 시각만 바뀌면 답을 남기고, 고친 시각으로는 답할 수 없던 때의 답이면 비움(12-28에 바꿈).

`lib/data/sample_verdict.dart`(새 파일, 순수 함수)
```dart
const kVerdictWears = 3;      // 결과가 나오는 답 개수
const kFreeVerdicts = 2;      // 무료로 여는 향수 수
class SampleVerdict { perfumeId, wears(답이 있는 기록, 오래된 순), yes, no, total, stayed(향이 남았다고 답한 가장 긴 시간), ready }
SampleVerdict sampleVerdictFor(String perfumeId, List<SprayLog> logs);
SprayLog? pendingWearCheck(logs, bottleSettings, now, {String? dismissedLogId});
```
- 묻는 대상: `kind == sample`인 향수 하나만 뿌린 기록 중 답이 없는 가장 최근 기록. 뿌린 지 **2시간 이상 24시간 미만**.
- 레이어링 기록은 묻지도 세지도 않음. 답이 3개보다 많으면 모두 셈("다섯 번 중 네 번").
- 본품으로 바뀐 뒤에도 지난 결과는 볼 수 있음.

`lib/data/wear_cost.dart`(새 파일, 순수 함수)
```dart
class WearCost { final int uses; final double perUse; final double? lastMonthPerUse; final PriceCurrency currency; }
WearCost? wearCostFor(String perfumeId, List<SprayLog> logs, BottleSetting setting, DateTime now);
```
- 쓴 횟수는 분사 수가 아니라 **그 향수가 든 기록 수**(레이어링 포함). `openedAt`이 있으면 그 뒤만.
- `lastMonthPerUse`: 이번 달 1일 전까지의 횟수로 나눈 값. 그때 횟수가 0이면 null. 내려갔을 때만 문구를 보임.
- 산 값이 없거나 횟수가 0이면 null. 앞날의 기록은 세지 않음.
- 표시는 `lib/core/format.dart`에 통화별 함수(원·엔은 소수 없음, 달러·유로·파운드는 두 자리, 천 단위 쉼표). 새 패키지 금지.

`lib/data/pro_membership.dart`
- `kFreeCollectionLimit = 5`는 본품, `kFreeSampleLimit = 10` 추가. 담기·종류 바꾸기 모두 종류별로 셈(샘플→본품으로 바꿀 때도 본품이 5병이면 막힘).
- PRO가 끝나면 가장 최근에 담은 본품 5병과 샘플 8개를 남김. 풀린 목록·되돌리기 규칙은 지금 그대로.
- `PaywallFeature.verdict` 추가.

기기 설정(shared_preferences, 백업에 넣지 않음)
- 연 결과 목록 `opened_verdicts_v1`, 다시 묻기를 닫은 기록 `wear_check_dismissed_v1`, 마지막 백업 `last_backup_at_v1`, 백업 권유를 닫은 때 `backup_reminder_dismissed_at_v1`, 로그인 카드를 닫음 `login_nudge_closed_v1`.

## 공통 규칙
- 담당 지시서에 적힌 파일만 고칩니다. 다른 파일이 꼭 필요하면 최소로 고치고 보고서에 적습니다.
- 문구는 `tr(한국어, 영어, 일본어)` 세 언어. 화면 파일은 `material_ui`를 `hide Text`로, `widgets/app_text.dart`의 `Text`를 씀. 짧은 꼬리 줄 금지.
- 앱 화면에 향수 개수를 자랑하는 문구를 쓰지 않음. "법률 자문", "문의하기" 단추를 새로 만들지 않음.
- 새 패키지·새 이미지·배포·콘솔 변경·커밋·push 금지. 하위 에이전트 금지. `adb`·폰 사용 금지.
- 좌표를 서버·로그·숫자 수집에 넣지 않음(`test/location_privacy_test.dart`).
- 포맷은 바꾼 파일만 `dart format -l 100 <파일>`. 폴더 전체 포맷 금지, 줄 끝(LF/CRLF) 유지.
- 새 동작은 테스트를 먼저 쓰고 고칩니다. 기존 테스트가 새 결정과 부딪히면 이유를 적고 고칩니다(지우지 않음).
- 끝내기 전: `flutter analyze --no-pub lib tool` 0건, 전체 분석은 기존 20건에서 늘지 않음, `flutter test --no-pub -j 4` 전부 통과(기준 1,293 통과·3 건너뜀). 전체 테스트는 마지막에 한 번, 그 전에는 관련 파일만.
- PC에서 다른 작업도 함께 돌고 있습니다. 전체 테스트를 겹쳐 돌리지 않습니다.
- 보고: 작업 폴더의 절대 경로, 바꾼 파일과 이유, 테스트 수와 분석 범위, 확인하지 못한 것, 사용자가 정할 것, 설계와 다르게 한 것. **변경은 커밋하지 않고 작업 폴더에 그대로 둡니다.**
