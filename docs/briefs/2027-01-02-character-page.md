# 이달의 향기 캐릭터 화면 다시 만들기 + 취향 카드 (2027-01-02)

승인된 시안: `D:\ComfyUI_dl\scent_character_v2\v5\concept5.html` (브라우저로 열어 만져 볼 수 있음).
옛 설계 `docs/briefs/2026-12-26-scent-character.md`의 **캐릭터를 정하는 법, 이름, 보이는 곳은 그대로**이고 결과 화면만 바뀝니다.

사용자가 정한 중심: **"이 앱은 결국 향으로 나를 표현하는 걸 기록하는 거야. 향은 나를 드러내는 도구."**
주인공은 사람(마음, 만난 사람, 간 곳, 옷차림, 내가 쓴 말)이고 향수 이름과 노트는 받쳐 주는 정보입니다.
**일기에 적힌 것만 셉니다.** 등수, "100명 중 몇 명", 다른 사용자 통계, 지어낸 사실은 쓰지 않습니다. 적은 것이 없으면 그 칸은 나오지 않습니다.
계산과 저장은 기기 안에서만 합니다. 서버·분석·충돌 보고로 보내지 않습니다.

맡는 순서: **A. 계산과 취향 카드 저장(Astra)** → **B. 화면과 움직임(Neon)** → 검수·문구(Opus).

---

# A. 계산과 취향 카드 저장 (Astra, high)

화면은 만들지 않습니다. B가 이 API만 보고 화면을 만들 수 있게 이름과 뜻을 지킵니다. 더 나은 이름이 있으면 바꾸되 보고서에 적습니다.

## A-1. 취향 카드

`lib/data/taste_card.dart`

```dart
class TasteCard {
  const TasteCard({this.wish = const [], this.when = const [], this.looks = const [], this.notes = const [], this.brands = const []});
  final List<String> wish;        // 되고 싶은 나: kTasteWishes 가운데 2개까지
  final List<Occasion> when;      // 자주 뿌리는 때: 3개까지(Occasion.custom 제외)
  final List<LookCategory> looks; // 평소 옷차림: 3개까지
  final List<String> notes;       // 좋아하는 노트: 카탈로그 노트 이름(한국어 열쇠) 5개까지
  final List<String> brands;      // 좋아하는 브랜드: Perfume.brand 값 5개까지
}
const kTasteWishes = ['자신감', '차분함', '행복함', '상쾌함', '설레임', '힐링']; // 기분 태그와 같은 열쇠
```

- `isEmpty`, `copyWith`, `toJson`, `fromJson`. 모르는 값, 중복, 한도를 넘는 값은 읽을 때 조용히 뺍니다(예전 앱·새 앱이 백업을 주고받아도 깨지지 않게).
- `tasteCardProvider`(`NotifierProvider<…, TasteCard>`, `save(TasteCard)`, `clear()`)와 `tasteCardHiddenProvider`(기다리는 화면의 권유를 닫았는지). 위치는 `lib/state/`의 지금 방식(`diary_prompts.dart`, `sticker_book.dart`)을 따릅니다.
- **백업**: `DiaryBackupData.extraKeys`에 취향 카드를 넣습니다(권유를 닫았는지는 기기 상태라 넣지 않음). 복원할 때 크기·형식을 검사하고, 이 값이 없던 예전 백업을 불러오면 지금 기기의 카드를 지우지 않습니다.
  `currentVersion`은 올리지 않습니다.
- 답은 캐릭터 계산에 **절대 쓰지 않습니다**(결과 옆에서 견주기만 함). 테스트로 지킵니다.

## A-2. 캐릭터의 세 갈래 수치

`CharacterResult.measures` → `({double warmShare, double spread, double? forMeShare})`.
`characterFor`가 쓰는 값과 **같은 계산 한 곳**에서 나와야 합니다(두 번 적지 않음). 기준(50%, 3병, 40%)과 결과는 바뀌지 않습니다.

## A-3. 보고서 계산

`lib/data/character_report.dart`: `CharacterReport(CharacterResult result)`. 순수 계산, 글 없음(이름표만), `late final`로 한 번만 계산.
모든 숫자는 **기록 목록**으로 돌려줘서, 화면이 누르면 그날들을 펼칠 수 있게 합니다.

| 이름 | 뜻 |
| --- | --- |
| `List<ReportDay> days` | 기간의 기록이 있는 날(오래된 순). `date`, `logs`, `mood`(그날 마지막으로 적은 기분, 없으면 null) |
| `List<(String mood, List<SprayLog> logs)> moods` | 기분 태그별 기록. 많은 순, 같으면 먼저 나온 순. 한 기록에 기분이 둘이면 둘 다 셈 |
| `List<StoryFact> facts` | 아래 표. 해당하는 것만 |
| `List<ReportScene> scenes` | 자리마다의 나. 4개까지 |
| `List<SprayLog> lines` | 한 줄을 적은 기록(최근 순) |
| `List<ReportRank> top(ReportTop kind)` | 5개까지: `mood`, `place`, `moment`(목적 태그), `look`(그날 입힌 옷), `scent`. 각 항목은 이름표(지금 언어), 기록 목록, 향수면 `Perfume`, 기분이면 기분 열쇠 |
| `List<String> moodsAt(ReportTime t)` | `morning` 5~11시 · `day` 11~21시 · `night` 21~5시에 가장 많이 적은 기분. 같으면 여럿. 없으면 빈 목록 |
| `List<(String wish, List<SprayLog> logs, DiaryPlace? place)> wishes(TasteCard)` | 되고 싶은 나마다, 그 기분을 적은 기록과 그때 가장 자주 간 곳. 0번이어도 돌려줌 |

`StoryFact(kind, logs, total, {mood, purpose, look, warmSide, weather})` — `logs`는 해당 기록, `total`은 견주는 전체 수.

| kind | 나오는 조건 |
| --- | --- |
| `people` | `isForMe == false`인 기록이 1개 이상(출근·외출·약속처럼 사람들 앞에 서는 길). total = 전체 |
| `forMe` | `people`이 없을 때만. `isForMe == true`인 기록 |
| `impression` | 캐릭터의 포근/산뜻 쪽과 같은 향을 고른 기록. total = 전체 |
| `moodWith` | 2번 이상 적은 기분 가운데, 한 목적 태그가 60% 이상이고 2번 이상 겹치는 것. 많은 기분부터 2개까지. total = 그 기분의 기록 수 |
| `night` | 21시~4시에 뿌리고 `isForMe == true`인 기록 2개 이상 |
| `look` | 그날의 아바타(`log.avatar`)가 입은 옷 가운데 가장 많은 것이 3번 이상. total = 아바타가 있는 기록 수 |
| `weather` | 지금 `_weatherLine`과 같은 묶음(추운 날 10도 아래, 더운 날 25도 이상, 비, 눈, 맑음, 흐림)과 같은 고르는 법. 3번 이상. total = 그 날씨의 기록 수, logs = 그중 많은 쪽(포근/산뜻) |

`ReportScene`: 장소 태그가 있는 기록을 장소로 묶습니다(2번 이상, 많은 순). 그런 장소가 2곳이 안 되면 대신 뿌린 때(`Occasion`, custom 제외, 2번 이상)로 묶습니다.
한 화면에 두 가지를 섞지 않습니다. 항목: `place`(장면 그림용, 때로 묶었으면 `DiaryPlace.fromTags`와 같은 대응), `occasion`, `label`, `logs`, `moods`, `avatar`(그 자리에서 가장 자주 입은 옷을 입은 가장 최근 기록의 아바타, 없으면 null), `look`, `phase`(가장 많은 시간대), `scents`(향수와 횟수 2개까지), `line`(가장 최근의 한 줄).
아바타 옷 이름은 `avatar_legacy.dart`를 거쳐 지금 옷으로 이어집니다.

태그는 늘 `normalizeRecordTag`를 거칩니다. 장소 이름표는 `characterPlaceLabel`을 씁니다('내 방'이 아니라 '집').

## A-4. 완료 기준

- `test/taste_card_test.dart`, `test/character_report_test.dart`: 위 표의 조건마다 있을 때와 없을 때. 빈 태그만 있는 기록 15개에서도 안전하게 계산됨. 기간이 두 달로 합쳐진 결과, 하루에 기록 여러 개, 삭제한 향수의 기록, 3개 언어 이름표에 한국어가 섞이지 않음.
- 손으로 셀 수 있는 작은 예시 하나를 만들어 모든 숫자를 글자 그대로 확인합니다(계산 코드를 테스트에서 다시 쓰지 않음).
- 50,000개 기록에서도 화면이 끊기지 않게 기간의 기록만 씁니다.
- `flutter analyze lib tool test`(lib·tool 0건), `flutter test --concurrency=6` 전체 한 번. 한국어 한 줄 커밋, push 없음.
- `AGENTS.md` 4장을 지킵니다. 새 패키지 없음. 지금 화면(`scent_character_screen.dart`)은 건드리지 않습니다.
