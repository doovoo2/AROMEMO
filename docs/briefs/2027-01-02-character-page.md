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

---

# B. 화면과 움직임 (Neon, high)

먼저 여는 것: 시안 `D:\ComfyUI_dl\scent_character_v2\v5\concept5.html`(브라우저로 만져 보기), 읽기 쉬운 원본은 같은 폴더의 `template5.html`
(90~180줄 모양, 180줄 뒤 동작, 235~283줄이 병). **시안의 구성·순서·움직임을 앱의 지금 디자인(밝은·어두운 모드, `AppPalette`, `SurfaceCard`, 손글씨 글꼴)으로 옮깁니다.** 웹 색을 그대로 베끼지 않습니다.

쓰는 것(이미 들어 있음)
- 계산: `lib/data/character_report.dart`, `CharacterResult.measures`, `lib/data/taste_card.dart`, `tasteCardProvider`, `tasteCardHiddenProvider`
- 문구: `lib/data/character_report_text.dart`의 `ReportText`, `TasteText`, `storyParts`. **화면 글은 여기 있는 것을 씁니다.** 이야기 문장은 `ReportText.story(report.facts)`. 모자란 글만 세 언어로 더 넣고 보고서에 모두 적습니다(Opus가 다듬음).
- 그림: `assets/character/`와 치수 `lib/widgets/scent_globe_art.dart`. 새 그림을 만들거나 고치지 않습니다.

## B-1. 파일

`scent_character_screen.dart`(831줄)에 더 쌓지 말고 나눕니다. 한 파일 500줄 안쪽.

| 파일 | 내용 |
| --- | --- |
| `lib/features/character/scent_character_screen.dart` | 화면 틀, 결과 화면의 순서, 기다리는 화면 |
| `lib/features/character/report/` | 칸마다 하나: `story_section.dart`, `scenes_section.dart`, `character_map.dart`, `mood_calendar.dart`, `wish_section.dart`, `lines_section.dart`, `top_section.dart`, `bottle_section.dart`, `locked_section.dart`, `reveal.dart`(열리는 움직임), `day_strip.dart`(숫자를 누르면 펼쳐지는 날들) |
| `lib/widgets/scent_globe.dart` | 병 위젯(흔들림·불빛·언덕·펌프·여는 움직임) |
| `lib/features/character/taste_survey_screen.dart` | 취향 카드 |

## B-2. 결과 화면의 순서

| | 칸 | 무료 | PRO | 내용 |
| --- | --- | --- | --- | --- |
| 1 | 머리 | ✓ | ✓ | 지금의 `CharacterPaperCard`(내 사진 바꾸기 포함)와 공유 버튼을 그대로 둡니다. 그림을 누르면 향 방울이 피어오르는 움직임만 더합니다 |
| 2 | 이렇게 지냈어요 | 앞의 두 문장 | 모두 | `report.facts`를 문장으로. 숫자를 누르면 그 자리에서 그날들이 펼쳐짐(날짜, 작은 아바타, 기분). 날을 누르면 그날 일기 상세로 |
| 3 | 여덟 사람 가운데 내 자리 | ✓(발자국 없이) | ✓ | 시안의 지도. 가로 = 산뜻↔포근, 세로 = 한결같은↔변화, 안쪽/바깥쪽 = 나를 위해/만남을 위해. `measures`로 핀이 내려앉음. 캐릭터를 누르면 이름, 나와 다른 점, 잘 맞음·상극 한 줄. 발자국은 지난 결과들 |
| 4 | 자리마다 다른 나 | | ✓ | `report.scenes`를 옆으로 미는 장면(`DiarySceneView.at`)과 마음·옷차림·향·내가 쓴 말 |
| 5 | 마음 달력 | | ✓ | 기간의 날들. 색은 `kMoodHills[기분]!.fill`. 기분 이름표로 거르기, 날짜를 누르면 그날의 나. 기간이 두 달이면 달마다 나눔 |
| 6 | 되고 싶은 나, 지금의 나 | | ✓ | `report.wishes(taste)`. 답이 없으면 한 줄 권유와 취향 카드 버튼. 때·옷차림·노트·브랜드 답은 아래 작은 줄로(`ReportText.answersTitle`, `answerCount`, 계산은 `report.answers(taste)`) |
| 7 | 내가 쓴 말 | | ✓ | `report.lines`를 손글씨로 |
| 8 | 나의 Top 5 | | ✓ | 이름표 다섯 개(마음·자리·순간·옷차림·향). 막대는 길이만, 줄을 누르면 그날들이 펼쳐짐. 비어 있는 이름표는 숨김 |
| 9 | 나와의 궁합 | | ✓ | 지금의 `_Chemistry` |
| 10 | 나를 한 병에 담으면 | | ✓ | B-3. 아래에 아침·낮·밤의 기분 세 줄, 달마다 모이는 선반(누르면 그달의 캐릭터로) |
| 11 | 잠긴 칸 | ✓ | | `ReportText.locked` 여섯 줄, `showPaywallSheet(trigger: PaywallFeature.character)`, 키 `character_locked`·`character_unlock` |
| 12 | 다음 캐릭터 안내 | ✓ | ✓ | 지금의 `_NextLine` |

- 지금의 `_Personality`(소개 글과 성격 세 줄)는 PRO의 2번 칸 안, 문장들 위에 둡니다. `_Reasons`는 2번 칸이 대신하니 지웁니다(무료에게 보이던 이유 한 줄도 앞의 두 문장으로). `_Change`는 PRO 3번 칸 아래 한 줄로 합칩니다.
- **해당하는 기록이 없으면 그 칸은 통째로 나오지 않습니다.** 빈 칸·0번만 늘어선 표를 보이지 않습니다.
- 잠긴 내용은 무료 화면의 위젯 트리에도 없어야 합니다(흐리게 가리는 방식 금지). 지금의 테스트가 지킵니다.
- 등수, 백분위, 다른 사용자와의 비교, 지어낸 문장 금지. 지도의 %는 내 기록에서 센 값입니다.
- "MBTI"라는 말과 병원 검사표처럼 보이는 숫자판은 쓰지 않습니다. 사람과 손글씨가 먼저 보이게 합니다.

## B-3. 병 (`ScentGlobe`)

- 그림 겹침 순서: 하늘 → 불빛(뒤) → 언덕(많은 기분이 아래) → 아바타 → 불빛(앞) → 병 그림 → 펌프. 둥근 창 안은 원으로 자릅니다.
  치수는 시안과 같습니다: 병 340×340 안에서 창 반지름은 `kFlaconWindowRadius/kFlaconSize`, 언덕 높이는 누적 비율 × 창 지름의 0.415, 아바타는 창 지름의 0.77 높이.
- 불빛 하나 = 기록이 있는 하루(`report.days`). 가장자리가 부드러운 빛, 가운데는 흰색. 아바타 얼굴과 해·달 위에 놓이지 않게 합니다. 자리는 날짜로 정해져 다시 열어도 같습니다.
- 언덕은 `kMoodHills`, 하늘은 `globeSky(그 기간의 마지막 달)`. 기분 태그가 하나도 없으면 언덕 없이 `ReportText.bottleNoMood`.
- 움직임
  - 처음 보이면: 언덕이 아래에서 차례로 올라오고, 불빛이 하나씩 켜짐(2초 안).
  - 끌면 병이 −14°~+8°로 기울고 놓으면 흔들리다 멈춤. 불빛은 떠밀렸다가 제자리로. 세로 스크롤을 막지 않게 가로로 끌 때만 잡습니다.
  - 불빛을 누르면 그날의 나(`ReportText.meOn`), 언덕을 누르면 그 기분의 날들만 밝아지고 `hillPicked`, 펌프를 누르면 눌렸다 펴지며 향 방울.
- **멈춤이 기본**입니다: 움직임이 끝나면 Ticker를 멈춥니다. `test/idle_frames_test.dart`에 이 화면(병이 보이는 자리까지 내린 상태)을 넣습니다. 반짝임이 필요하면 `GentleLoop`만 씁니다.
- '동작 줄이기'(`MediaQuery.disableAnimationsOf`)면 모든 움직임 없이 마지막 모습으로 바로 보입니다. 열리는 움직임(`reveal.dart`)도 같습니다.
- 그리는 부분은 `RepaintBoundary` + `CustomPainter`(또는 겹친 위젯)로 나눠, 움직일 때 화면 전체를 다시 그리지 않게 합니다. 그림은 보이는 크기로 읽습니다(`cacheWidth`).
- 접근성: 병 전체에 `bottleSemantics`, 펌프와 언덕은 버튼으로 읽힘. 작은 불빛은 누르는 자리를 32dp 이상으로 넓히고, 화면 읽기에서는 달력이 같은 일을 하므로 하나씩 읽지 않아도 됩니다.

## B-4. 열리는 움직임

칸이 화면에 들어올 때 한 번만 열립니다(0.6초 안, 아래에서 18dp). 숫자는 0에서 올라가고, 달력 동그라미는 차례로 튀어나오고, 막대는 길어집니다.
스크롤을 빨리 내려도 빈 칸이 보이지 않게 미리 준비합니다. 한 번 열린 칸은 위로 갔다 와도 다시 움직이지 않습니다. 테스트와 화면 읽기에서 글자는 처음부터 최종 값이어야 합니다.

## B-5. 취향 카드

- 묻는 순서(한 화면에 하나씩, 모두 건너뛸 수 있음): 어떤 사람으로 기억되고 싶은지(2) → 언제 입는지(3) → 평소 옷차림(3) → 좋아하는 향(5) → 좋아하는 브랜드(5).
- 옷차림 선택지는 아바타의 성별(`Avatar`)에 맞는 `LookCategory`만. 노트와 브랜드는 `tasteNotes`·`tasteBrands`(브랜드 이름은 `kTasteBrandNames`)에서만 고르고, **컬렉션과 기록에 있는 것을 먼저** 보여 주고 검색을 붙입니다(지금 있는 노트·브랜드 검색을 다시 씀).
- 들어가는 곳 둘: 첫 캐릭터를 기다리는 화면의 작은 카드("나중에 할게요"로 닫으면 다시 나오지 않음), 설정의 한 줄("취향 카드"). 앱 첫 실행 때나 팝업으로는 묻지 않습니다. 무료도 씁니다.
- 저장은 마지막이나 도중에 나갈 때(고른 것이 있으면 `discard_guard` 방식으로 물음). 설정에서 "답 모두 지우기".
- 답은 기기와 백업 파일에만 있다는 한 줄(`TasteText.privacy`)을 첫 화면에 보입니다.

## B-6. 완료 기준

- 3개 언어 × 밝은·어두운 모드 × 너비 320/360/390/600/840 × 글자 1.0/1.3/2.0배에서 넘침 없음. 접고 펴는 폰(`test/iphone_duo_test.dart`, `test/foldable_layout_test.dart` 방식)과 가로 태블릿에서도.
- `test/scent_character_screen_test.dart`를 새 화면에 맞게 고칩니다. **무료에 PRO 내용이 없는지 보는 검사는 약하게 만들지 않습니다.** 새 테스트: 숫자를 누르면 맞는 날이 펼쳐짐, 기록이 없으면 칸이 없음, 달력 거르기, 지도에서 캐릭터 누르기, 병의 불빛·언덕·펌프, 동작 줄이기, 취향 카드 저장·건너뛰기·지우기, 기다리는 화면의 권유 닫기.
- 기록 15개(가장 적을 때)와 90개(두 달 합침, 하루 여러 개)에서 모두 봅니다. 긴 영어 옷 이름과 긴 향수 이름이 잘리지 않고 줄이 바뀝니다.
- 스크린샷: 밝은 모드 한국어·일본어, 어두운 모드 영어의 전체 화면을 PNG로 `D:\ComfyUI_dl\scent_character_v2\app_shots\`에 둡니다(테스트의 그림 내보내기 방식은 `test/promo_art_test.dart` 참고, 임시 테스트 파일은 커밋하지 않음).
- `flutter analyze lib tool test`(lib·tool 0건), `flutter test --concurrency=6` 전체 한 번 통과. 한국어 한 줄 커밋, push 없음. 새 패키지 없음. 향수 데이터·그림·다른 화면은 건드리지 않습니다.
- 담기 흐름(컬렉션·PRO 창)은 Astra가 따로 바꾸고 있으니 손대지 않습니다.

---

# C. 취향 카드를 일기와 견준 이야기 (2027-01-02 추가, Opus)

사용자: 설문이 아무 데도 쓰이지 않으면 의미가 없다. 결과를 바꾸라는 것이 아니라, 카드에 적은 나와 일기 속 나를 견준 이야기를 들려주라는 뜻이다. 다만 통계 화면처럼 딱딱하지 않게, 감성적이고 위로가 되게.

→ 화면과 장면은 **`docs/briefs/2027-01-02-character-letters.md`**로 바뀌었습니다. 이 문서의 '자리마다 다른 나', '되고 싶은 나' 칸과 횟수를 누르는 문장은 쓰지 않습니다.

- 네 번째 질문에서 노트와 함께 **계열 열두 가지**(3개까지)를 묻습니다. 카탈로그의 계열 문구를 묶는 표는 `lib/data/scent_groups.dart`입니다.
- 취향 카드가 없어도 이야기에 나오는 문장(PRO): 지난 캐릭터들의 기록에서는 열 번 중 한 번 이하였는데 이번에는 네 번 중 한 번 이상인 계열. 첫 캐릭터에서는 견줄 기록이 없어 나오지 않습니다.
