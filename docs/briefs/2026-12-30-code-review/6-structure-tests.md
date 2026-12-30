# 범위 6 — 코드 구조·속도·테스트의 품질

- 검수: Claude Opus, 읽기 전용. 기준 `main` `daa70b8`(앱 코드 `1363261`)
- 앱 소스는 고치지 않았습니다. 재현·측정 테스트는 제 워크트리의 `test/_review_tmp/`에만 두었고 커밋하지 않았습니다.

## 결론

**P0·P1은 찾지 못했습니다. P2가 4건입니다.**
2건은 화면에 틀린 값이 보이는 버그(재현함)이고, 2건은 테스트와 안 쓰는 코드 정리입니다.
날짜가 바뀌면 깨질 테스트는 찾지 못했고, 기록 3,000건의 화면 계산은 모두 0.1초 안쪽이었습니다(저장소 열기만 약 0.12초, 앱을 켤 때 한 번).

| 번호 | 등급 | 근거 | 한 줄 요약 | 위치 |
| --- | --- | --- | --- | --- |
| 6-1 | P2 | 재현함 | 통계의 향조 도넛이 "프루**티**"를 "티(차)"로 읽어 어벤투스 등 40종이 "그린·티"로 나옴 | `lib/data/scent_stats.dart:171` |
| 6-2 | P2 | 재현함 | 향수 상세의 성별 표시가 이름 조각으로 정해져 10종이 틀림. 새 향수의 성별을 빠뜨려도 테스트가 알려 주지 않음 | `lib/data/perfume_metadata.dart:1088` |
| 6-3 | P2 | 코드로 확인 | 위치 보호 테스트가 Android 네이티브 코드를 보지 않음(지금 새는 곳은 없음) | `test/location_privacy_test.dart:74` |
| 6-4 | P2 | 코드로 확인 | "지금 물을 샘플"을 고르는 함수를 앱은 쓰지 않고 테스트만 부름 | `lib/data/sample_verdict.dart:92` |

---

## 6-1. "프루티" 향수가 통계에서 "그린·티"로 나옴

- **등급·근거**: P2 / 재현함
- **위치**: `lib/data/scent_stats.dart:171`(`classifyFamilyDna`), 부르는 곳 `lib/data/scent_stats.dart:245`
- **무슨 일이 생기나**: 크리드 어벤투스(향조 "프루티 시프레")를 뿌리고 기록 탭 → 통계를 열면, 향조 도넛에 "그린·티"로 나옵니다. 같은 도넛을 쓰는 통계 공유 카드(`lib/widgets/scent_share_sheet.dart:969`)에도 그대로 나갑니다. 무료의 1주일 통계에서도 보입니다.

근거 코드:

```dart
if (f.contains('그린') ||
    f.contains('티') ||        // '프루티'의 마지막 글자도 걸립니다
    f.contains('아로마') || ...
  return ('그린·티', ...);
}
...
return ('스파이시·프루티', ...); // 프루티 향수는 여기까지 오지 못합니다
```

측정(향수 2,010종 전체):

- "그린·티"로 나오는 향수 120종 가운데 **40종은 오직 이 까닭으로** 잘못 들어갑니다. 38종은 "스파이시·프루티", 2종은 "아쿠아틱"이 맞습니다.
- 지금 "스파이시·프루티"에 들어가는 17종 가운데 **프루티 향수는 0종**입니다. 이름에 "프루티"가 있는 묶음에 프루티가 없습니다.
- 잘못 나오는 예: 크리드 어벤투스, 어벤투스 포 허, 입생로랑 몽 파리, 구찌 러쉬, 톰 포드 체리 스모크·투스칸 레더, 겔랑 미츠코, 바이레도 블랙 사프란, 라반 페임 퍼퓸, 지미 추, 브리트니 판타지, 아리아나 그란데 아리, 버버리 허 EDT.
- 향수 탭의 향조 묶음(`Perfume.primaryFamily`, `lib/data/models.dart`)은 따로 만든 규칙이라 "프루티"로 맞게 나옵니다. 같은 향수가 두 화면에서 다르게 보입니다.

**가장 작은 수정안**: 한 줄만 바꿉니다.

```dart
f.replaceAll('프루티', '').contains('티') ||
```

**부작용**: 이미 쓰던 사람의 통계 비율이 바뀝니다(맞는 쪽으로). 저장된 값은 없고 볼 때마다 다시 계산하므로 옮길 데이터는 없습니다. 향조에 "그린"이나 "아로마"가 함께 든 프루티 13종은 그대로 "그린·티"입니다.

**재현 테스트**(지금 실패, 40종):

```dart
test('프루티 향수는 티가 아니다', () {
  final wrong = [
    for (final p in sampleCatalog)
      if (classifyFamilyDna(p.family).$1 == '그린·티' &&
          !RegExp('그린|아로마|허벌|green|(^| )(티|블랙티|그린티)( |\$)')
              .hasMatch(p.family.toLowerCase()))
        p.id,
  ];
  expect(wrong, isEmpty, reason: '${wrong.length}종');
});
```

지금 있는 테스트(`test/growth_features_test.dart:131`)는 도넛이 비지 않았고 합이 1인지만 보기 때문에, 분류가 틀려도 통과합니다.

---

## 6-2. 향수 상세의 성별 표시가 틀린 향수가 있고, 빠뜨려도 알 수 없음

- **등급·근거**: P2 / 재현함
- **위치**: `lib/data/perfume_metadata.dart:1088`(`_computeGenderOfPerfume`), 보이는 곳 `lib/features/catalog/perfume_detail_screen.dart:514`
- **무슨 일이 생기나**: 향수 상세를 열면 이름 아래에 WOMEN·MAN·UNISEX가 보입니다. 아래 10종은 제품 이름이나 라인과 다르게 나옵니다.

| 향수 | 지금 | 까닭 |
| --- | --- | --- |
| 샤넬 **샹스** 오 프레쉬 (`chanel_chance_fraiche`) | MAN | 베르사체 맨 오 프레쉬를 위한 낱말 `eau fraîche`에 걸림 |
| 아르마니 **아쿠아 디 지오이아** (`armani_acqua_di_gioia`) | MAN | `acqua di gio`에 먼저 걸림. 여성 목록(1292줄)에도 있지만 남성 목록을 먼저 봐서 닿지 않음 |
| 버버리 **허** EDP·엘릭서·런던 드림 | UNISEX | 걸리는 낱말이 없음. 같은 라인의 허 퍼퓸·EDT·인텐스·블라썸은 직접 정한 목록에 있음 |
| 아무아쥬 리릭 **우먼**, 선샤인 **우먼** | UNISEX | 걸리는 낱말이 없음 |
| 오몬드 제인 오몬드 **우먼**, 오몬드 **맨** | UNISEX | 〃 |
| 휴고 보스 휴고 **맨** | UNISEX | 〃 |

**구조 문제**: 2,010종 가운데 직접 정한 것은 1,007종이고, 1,003종은 이름 조각으로 추측합니다. 걸리는 낱말이 없으면 **아무 말 없이 UNISEX**가 됩니다(지금 575종. 원래 공용인 것이 많습니다). 앞으로 200종을 더할 때 성별을 빠뜨려도 앱도 테스트도 알려 주지 않습니다. 지금 테스트는 그때그때 더한 묶음의 수만 셉니다(`catalog_2000_test.dart:53`, `catalog_rayhaan_test.dart:29`, `brand_links_test.dart:58`).

**가장 작은 수정안**

1. 위 10종의 id를 `_genderById`에 넣습니다. 이 목록을 가장 먼저 보므로 낱말 규칙은 건드리지 않아도 됩니다.
2. 아래 테스트를 넣습니다.
3. 새 향수를 넣을 때 빠뜨리지 않게, 직접 정하지 않은 향수가 지금 수보다 늘면 실패하는 테스트를 하나 둡니다(목록이 비공개라 `@visibleForTesting`으로 여는 한 줄이 필요합니다).

**부작용**: 표시만 바뀝니다. 이 값은 상세 화면 말고는 쓰는 곳이 없습니다. 낱말 규칙의 순서를 바꾸는 방법은 다른 향수까지 바뀔 수 있어 권하지 않습니다.

**재현 테스트**(지금 실패, 10종):

```dart
test('이름에 성별이 적힌 향수는 그 성별로 보인다', () {
  final wrong = <String>[];
  for (final p in sampleCatalog) {
    final n = '${p.name} '.toLowerCase();
    final g = genderOfPerfume(p);
    if (RegExp(r'\b(woman|women|femme|her)\b').hasMatch(n) && g != PerfumeGender.women ||
        RegExp(r'\b(man|men|homme)\b').hasMatch(n) &&
            !n.contains("no man's") && g != PerfumeGender.man) {
      wrong.add('${p.id}=${g.badge}');
    }
    if ((p.name.contains('Acqua di Gioia') ||
            p.brand == 'Chanel' && p.name.startsWith('Chance')) &&
        g != PerfumeGender.women) {
      wrong.add('${p.id}=${g.badge}');
    }
  }
  expect(wrong, isEmpty);
});
```

이름만으로 알 수 없는 향수(예: 입생로랑 쿠로스, 보스 보틀드, 폴로가 UNISEX)는 공식 분류를 대조하지 않아 위 수에 넣지 않았습니다.

---

## 6-3. 위치 보호 테스트가 Android 네이티브 코드를 보지 않음

- **등급·근거**: P2 / 코드로 확인. **지금 좌표가 새는 곳은 없습니다.** 테스트의 빈틈입니다.
- **위치**: `test/location_privacy_test.dart:74`(iOS만 검사), 좌표가 처음 나오는 곳 `android/app/src/main/kotlin/com/aromemo/app/MainActivity.kt:268`
- **무슨 일이 생기나**: 이 테스트는 `lib/`의 Dart, `ios/Runner`의 Swift, `functions/src`를 봅니다. Android 쪽 Kotlin은 읽지 않습니다. 누가 `MainActivity.kt`에 `Log.d(..., "${it.latitude}")`나 HTTP 전송을 넣어도 테스트가 모두 통과합니다. 같은 일을 iOS에서 하면 바로 실패합니다.

근거 코드:

```dart
for (final file in Directory('ios/Runner').listSync(recursive: true)...)
  if (file.path.endsWith('.swift')) ...   // .kt를 읽는 곳은 이 파일에 없음
```

지금 Kotlin 파일 4개를 `Log.`, `HttpURL`, `latitude`, `longitude`로 찾아보니 268줄에서 Dart로 돌려주는 곳 하나뿐이었습니다.

**가장 작은 수정안**: iOS 검사 옆에 같은 검사를 하나 더합니다.

```dart
test('Android 위치 조회는 좌표를 기록하거나 보내지 않는다', () {
  const locationFile = 'MainActivity.kt';
  final forbidden = RegExp(
    r'\b(Log|println|HttpURLConnection|URL|OkHttpClient|Crashlytics|Firestore|Analytics)\b',
  );
  for (final file in Directory('android/app/src/main/kotlin')
      .listSync(recursive: true).whereType<File>()) {
    final code = file.readAsLinesSync()
        .where((l) => !l.trimLeft().startsWith('//')).join('\n');
    expect(forbidden.hasMatch(code), isFalse, reason: file.path);
    if (!file.path.endsWith(locationFile)) {
      expect(RegExp(r'\b(latitude|longitude)\b').hasMatch(code), isFalse, reason: file.path);
    }
  }
});
```

**부작용**: 없음(테스트만 늘어남). 이 예시는 돌려 보지 않았으니, 넣을 때 지금 코드에서 통과하는지와 `Log.d` 한 줄을 넣으면 실패하는지를 확인해야 합니다.

---

## 6-4. 앱이 쓰지 않는 함수를 테스트가 지키고 있음

- **등급·근거**: P2 / 코드로 확인
- **위치**: `lib/data/sample_verdict.dart:92`(`pendingWearCheck`), 실제 규칙 `lib/state/diary_prompts.dart:78`·`:97`
- **무슨 일이 생기나**: "지금 물을 샘플 기록"을 고르는 규칙이 두 곳에 있습니다. 홈 화면은 `dueWearChecksProvider`와 `pendingWearCheckProvider`를 쓰고, `pendingWearCheck` 함수는 앱 어디에서도 부르지 않습니다. 부르는 곳은 테스트 두 개뿐입니다.
  - `test/sample_diary_test.dart:144`: 정한 때의 바로 앞(100만분의 1초 전)까지 가르는 검사
  - `test/notification_plan_test.dart:162`: 알림이 울릴 때 홈에 물을 카드가 있는지 보는 검사
- 그래서 홈이 쓰는 쪽의 시각 비교를 잘못 고쳐도 이 두 검사는 통과합니다. 지금은 두 규칙이 같습니다. 홈 쪽에도 따로 테스트가 있어(`test/diary_prompts_test.dart:179`, 1시간 전과 정각을 봄) 크게 틀리면 잡힙니다. 그래서 급하지 않은 정리입니다.

**가장 작은 수정안**: `dueWearChecksProvider`의 거르기를 `sample_verdict.dart`의 함수 하나(`dueWearChecks(open, now)`)로 옮겨 provider와 `pendingWearCheck`가 함께 쓰게 합니다. 테스트는 그대로 두어도 앱의 규칙을 지키게 됩니다.

**부작용**: 없음(동작 같음).

---

## 실행한 검증

모두 제 워크트리에서 파일 하나씩 돌렸습니다. **전체 테스트와 `flutter analyze`는 돌리지 않았습니다**(지시서대로).

| 실행 | 결과 |
| --- | --- |
| 재현 테스트 `repro_test.dart`(6-1, 6-2) | 2개 모두 실패(문제가 재현됨) |
| 향조 분류 전체 출력, 성별 출력(파일 3개) | 출력 3개 통과. 성별 파일에 함께 넣은 어벤투스 검사 1개는 실패(6-1) |
| 속도 측정 `perf_test.dart` | 1개 통과(처음 한 번은 제 테스트의 컴파일 오류로 실패, 고친 뒤 통과) |
| 그림·이름 목록 대조 `assets_test.dart` | 1개 통과 |
| 날짜 800일 계산 `dates_test.dart` | 1개 통과 |
| 큰 글자 화면 테스트 복사본(탭이 실제로 바뀌는지 출력을 더함) | 6개 통과 |
| 원래 있던 `avatar_editor_precache_test.dart` | 1개 통과(그림을 20번 읽음 = 빈 검사가 아님) |

### 속도 측정

Windows PC, 디버그 방식, 다른 검수와 동시에 돌린 값이라 흔들림이 있습니다. 9번 가운데 중앙값, 단위 ms. **폰에서 잰 값이 아닙니다.**

| 항목 | 기록 100 | 3,000 | 10,000 |
| --- | --- | --- | --- |
| 스티커 계산(기록마다 다른 아바타) | 8.1 | 47.1 | 87.7 |
| 스티커 계산(아바타 없음) | 3.9 | 10.8 | 35.5 |
| 향기 캐릭터 | 1.6 | 10.9 | 42.0 |
| 통계 1주일 / 이번 달 / 3개월 / 전체 | 3.6 / 4.5 / 5.2 / 3.3 | 44 / 51 / 51 / 18 | 143 / 151 / 161 / 65 |
| 기록 탭을 처음 열 때 한 줄 만들기 | 3.3 | 45.9 | 176 |
| 저장소 열기 | 23 | 112~127 | 348~368 |
| 고친 기록 하나 저장 | 16 | 10.3 | 12.7 |

- 향수 2,010종: 번호로 찾는 표 만들기 0.2, 검색 3.7~5.8, 날씨 추천 3.0.
- 12-28 값과 견주면 스티커 계산이 20.7 → 47.1로 늘었습니다. 새 아바타의 머리를 찾는 계산(`HairStyle.forFace`를 기록마다 다시 만듦)이 더해진 것으로 보입니다. "0.1초가 안 되는 계산은 고치지 않는다"는 결정 안쪽이라 문제로 올리지 않습니다.

## 보았지만 문제없던 곳

**구조**
- 무료 한도(본품 5·샘플 3·결과 2)는 숫자가 한곳에 있고, 화면 문구도 그 값을 읽습니다. 직접 적은 숫자는 찾지 못했습니다.
- 날짜 계산: 비슷한 도우미가 여러 파일에 있지만 모두 달력 날짜로 세고 있어 틀리는 곳은 없었습니다.
- 백업에 들어갈 설정: 스티커북·내 사진의 키 5개와 아바타·테마가 들어 있습니다. 나머지는 알림·닫은 안내처럼 기기마다 두는 값입니다. 아바타·테마의 키 이름이 두 파일에 적혀 있지만, 백업을 만들고 되살리는 테스트가 어긋나면 잡습니다.
- 백업을 되살린 뒤 다시 읽는 목록(`invalidateBackupProviders`)에 빠진 일기 데이터는 없었습니다.

**안 쓰는 그림·코드**
- 병 그림 1,693장, 노트 그림 104장은 모두 쓰입니다. 스티커·배경·향조·일기 그림도 부르는 코드가 있습니다. 아바타의 옷·머리는 그림과 숫자표가 서로 맞고, 쓰이지 않는 옷·머리 그림은 없었습니다.
- 아무도 부르지 않는 Dart 파일은 없었습니다. 테스트만 쓰는 작은 함수가 더 있지만(`restoreToPrefs`, `proSourceProvider` 등) 앱과 규칙이 갈라질 것은 6-4 하나입니다.

**날짜가 바뀌면 깨질 테스트**
- `DateTime.now()`를 쓰는 테스트와 날짜를 박아 둔 테스트를 살폈습니다. 새해가 되면 연도가 붙는 문구는 비교하는 쪽도 같은 함수를 써서 괜찮습니다.
- 네이버 로그인 테스트의 만료일이 `2027-01-01`이라 곧 지나지만, 앱이 그 결과값을 쓰지 않아(`lib/core/auth/firebase_auth_backend.dart:193`) 깨지지 않습니다.
- 요일이나 달에 따라 달라질 수 있는 두 테스트(1주일 한 줄, 두 달치 예시 일기)는 2026-12-30부터 800일을 계산해 모두 맞았습니다.

**늘 통과하는 테스트**
- 눌러도 화면이 안 바뀐 채 통과할 수 있어 보인 큰 글자 테스트는, 여섯 경우 모두 실제로 탭이 바뀌는 것을 확인했습니다.
- 그림이 덜 들어왔을 때 꺼지는 아바타·스티커 테스트 2개는 지금 켜져 있습니다. 앞으로 옷을 목록에 먼저 넣고 그림을 나중에 넣으면 그동안 꺼지지만, 옷 수를 세는 `test/widget_test.dart:288`이 따로 실패해 알 수 있습니다.

**향수·옷을 더할 때**
- 영어 소개, 노트 이름, 브랜드의 일본어 이름, 병 그림이 빠지면 테스트가 잡습니다. 못 잡는 것은 성별(6-2)과 향조 분류(6-1)입니다.
- 옷은 이름 3개 언어를 한 줄에 함께 적어야 해서 빠뜨리기 어렵습니다.

## 확인하지 못한 것

- **폰에서의 실제 속도.** 측정은 PC에서만 했습니다.
- **앱을 켤 때 걸리는 전체 시간.** 저장소 열기만 재고, 첫 화면이 뜰 때까지는 재지 못했습니다.
- **전체 테스트의 통과 여부와 `flutter analyze` 결과.**
- **날짜 테스트를 실제로 다른 날에 돌린 결과.** 시계를 바꾸지 않고 코드와 계산으로만 보았습니다.
- **이름으로 알 수 없는 향수의 성별.** 추측으로 정해진 1,003종을 공식 분류와 대조하지 않았습니다.
- **네 번째 언어.** 언어에 따라 갈리는 코드가 약 35곳 있다는 것까지만 보았고, 실제로 언어를 더해 보지는 않았습니다.
