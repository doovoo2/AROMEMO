# 앱 이름 후보 점검 (2026-12-05)

후보 4개를 웹 검색으로 확인했습니다. Google Play·App Store 페이지와 앱 정보 사이트를 검색했고, 영어권에서의 뜻도 함께 봤습니다.

> 웹 검색은 스토어 검색 결과 전부를 보여 주지 못합니다. 이름을 확정하기 전에 휴대폰의 Play 스토어·App Store 앱에서 같은 이름을 한 번 더 검색하세요. 상표는 KIPRIS(한국)와 USPTO(미국)에서도 확인하는 것이 안전합니다.

## 결과 요약

| 후보 | 같은 이름의 앱 | 영어 뜻·인상 | 메모 |
| --- | --- | --- | --- |
| My Fragrance Diary | 못 찾음 | 문제없음 | 'Fragrance Diary'를 부제로 쓰는 앱이 이미 여럿 있어 검색에서 묻히기 쉬움 |
| My Purfume Diary | 못 찾음 | **'Purfume'은 영어 단어가 아니라 Perfume의 오타로 읽힘** | 쓴다면 'Perfume'으로 |
| My Autumn Fragrance Diary | 못 찾음 | 좋음: 따뜻함, 아늑함, 감성 | 넷 중 가장 독특함 |
| My Autumn Purfume Diary | 못 찾음 | 'Purfume' 오타 문제 같음 | 'My Autumn Perfume Diary'로 고치면 좋음 |

**같은 영역의 경쟁 앱** (이름이 겹치지는 않음):
- ScentShelf: Fragrance Diary (iOS·Android)
- Dram - Fragrance Diary (iOS)
- Aromoshelf (iOS·Android)
- ScentBuddy (iOS)
- Ampulla (Android)
- 香水手帳(일본어로 '향수 수첩', Android)

## 영어권에서의 뜻

- **Fragrance / Perfume / Diary:** 나쁜 뜻이나 속어가 없습니다.
  - 'Perfume'은 미국에서 여성 향수 느낌이 조금 더 강합니다.
  - 'Fragrance'는 남녀 모두에게 중립적이고 고급스러운 느낌입니다. 앱에 남성 아바타도 있으니 'Fragrance'가 더 잘 맞습니다.
  - 검색량은 'perfume'이 더 많습니다.
- **Autumn:** 따뜻하고 차분하며 향수(nostalgia)를 떠올리게 하는 좋은 단어입니다.
  - 'the autumn of one's life'(인생의 황혼기)라는 관용 표현이 있지만, 앱 이름에서 부정적으로 읽히지는 않습니다.
  - 미국에서는 'fall'을 더 많이 쓰지만, 'autumn'이 더 시적이고 고급스럽게 들립니다.
  - 미국에서 Autumn은 흔한 여성 이름이라 'My Autumn …'이 '내 사랑 Autumn의 …'처럼 들릴 여지가 아주 조금 있습니다. 귀여운 정도이지 문제는 아닙니다.
  - 가을 향수만 기록하는 앱으로 오해할 수 있으니, 스토어 부제에서 사계절 기록 앱임을 밝히는 것을 권장합니다. 예: 'Daily perfume spray journal'.

## 이름 길이 (스토어 제한)

| 이름 | 글자 수 |
| --- | --- |
| My Fragrance Diary | 18자 |
| My Perfume Diary | 16자 |
| My Autumn Fragrance Diary | 25자 |
| My Autumn Perfume Diary | 23자 |

- Google Play와 App Store 모두 앱 이름은 **최대 30자**라, 넷 다 들어갑니다.
- 휴대폰 홈 화면 아이콘 아래 이름은 보통 10~12자에서 잘립니다. 홈 화면용 짧은 이름을 따로 정하세요(`android:label`). 예: 'Autumn Diary', '가을 향수 일기'.

## 앱 ID(패키지 이름)와의 관계

- 스토어 이름은 출시 뒤에도 바꿀 수 있습니다. **앱 ID(`applicationId`)는 출시 뒤 바꿀 수 없습니다.**
- 앱 ID는 보통 내가 가진 도메인을 거꾸로 씁니다. 예: `com.<내도메인>.autumnfragrance`
- 도메인이 없다면 다른 사람과 겹치지 않을 고유한 이름을 쓰면 됩니다. 예: `com.youni.myautumnfragrance`
- 이름을 정하면 `android/app/build.gradle.kts`의 `applicationId`와 `namespace`, 그리고 iOS 번들 ID를 함께 바꿉니다.

## 추천

1. **My Autumn Fragrance Diary**: 가장 독특하고, 성별에 중립적이며, 감성 다이어리 콘셉트와 잘 맞습니다.
2. My Autumn Perfume Diary: 검색어 'perfume'이 강점입니다. 철자는 반드시 'Perfume'으로 쓰세요.

'Fragrance Diary'만 들어간 이름은 비슷한 이름의 경쟁 앱 사이에서 구별되기 어렵습니다.

## 출처

- [ScentShelf: Fragrance Diary (App Store)](https://apps.apple.com/us/app/-/id6760212472)
- [ScentShelf (Android, appgoblin)](https://appgoblin.info/apps/com.defineyou.scentshelf)
- [Dram - Fragrance Diary (App Store)](https://apps.apple.com/app/id6767010649)
- [Aromoshelf (App Store)](https://apps.apple.com/vg/app/aromoshelf/id1628531505)
- [Aromoshelf (Android, AppBrain)](https://www.appbrain.com/app/aromoshelf-perfume-app/com.aromoshelf.perfumes)
- [ScentBuddy (App Store)](https://apps.apple.com/us/app/id6761390616)
- [Ampulla (Google Play)](https://play.google.com/store/apps/details?id=app.ampulla)
- [香水手帳 (chrome-stats)](https://chrome-stats.com/d/jp.creativemap.perfume_app)
