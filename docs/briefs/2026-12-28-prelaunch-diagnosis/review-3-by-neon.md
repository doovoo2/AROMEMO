# 검토: 3-astra-perf.md — Antigravity Neon

## 한 줄 결론

기준 커밋 `ab1be4f`의 성능 측정값과 에셋·글꼴 계산은 대부분 정확하고 출시를 막는 P0 성능 문제는 없으나, **3-06(본품 5병 무료 사용자가 샘플 3개를 어느 정상 경로로도 못 담음)은 P1으로 올려야 하고**, 사진이 많은 일기의 시작 지연(건별 `existsSync`), 검색 화면 3곳의 `build()` 미캐시·책갈피 탭 시 스티커 3,000건 재계산, `Montserrat` 축소 시 홍보 그림 테스트 파손 부작용을 추가로 보완해야 한다.

---

## 판정 표

| 번호 | 판정 | 원래 등급 → 내 등급 | 이유와 근거 |
| --- | --- | --- | --- |
| 3-01 | 일부 맞음(범위 누락·더 간단한 선행 조치 있음) | P2 → P2 | 첫 검색 재측정 일치(84.19 / 39.73 / 2.37ms; 새 객체 22.90 / 21.98ms). 다만 첫 검색뿐 아니라 **시작 화면·향수 추가·레이어링 시트**가 `build()`마다 캐시 없이 2,000종 필터·순위를 다시 돌려 탭/키보드마다 25~47ms가 들고, 첫 검색 때 `usage.needsSearch`가 2,000종을 한 번 더 훑음(`start_screen.dart:182,197–199`, `add_perfume_screen.dart:74–78,100`, `record_sheet_perfume.dart:620–623`). 유휴 색인보다 결과 캐시가 먼저이고 훨씬 간단함. |
| 3-02 | 맞음 | P2 → P2 | 앱 복귀 5회 → 캐릭터 5회·스티커 5회 재계산과 3,000건 시간(캐릭터 11.76ms, 스티커 16.41ms, 복귀 31.61ms) 모두 재현. 추가로 스티커 진척도가 `collectionProvider` 등도 함께 구독해 책갈피 한 번에도 3,000건을 다시 셈(추가 문제 N-02). |
| 3-03 | 일부 맞음(PC 편향 누락·같은 패턴 1곳 누락) | P2 → P2 | 주간 41.16ms vs 전체 17.37ms, 경계 비교 0.09ms 재현. 다만 Windows에서 현지 `DateTime(y,m,d)`(40.88ms)와 `DateTime.utc(y,m,d)`(0.12ms)가 **340배** 차이 나 **99% 이상이 Windows 현지 시간대 조회 비용**임(휴대폰과 다름). 같은 패턴이 기록 탭 첫 방문(`history_screen.dart:76`)에도 있어 46.26ms가 드는 점과 백업 JSON의 UTC 시각 처리 주의를 빠뜨림. |
| 3-04 | 일부 맞음(핵심 부작용 누락) | P2 → P2 | 절감량 **978,600바이트**(압축 참고 406,520바이트) 정확. 그러나 `test/promo_art_test.dart:138`이 `assets/fonts/Montserrat-Variable.ttf`로 영어 스토어 스크린샷 문구 전체를 그리므로 원본을 바로 덮어쓰면 홍보 테스트가 즉시 깨짐. 또한 `Allura-Regular.ttf`는 축소 시 `GDEF`·`GPOS`·`GSUB` 표가 빠져 필기체 연결·자간 육안 검수가 필수. |
| 3-05 | 맞음 | P2 → P2 | SHA-256·바이트 대조 일치: 4묶음 18→4개(**14개 중복, 187,940바이트**, 압축 참고 188,010바이트). 원격 숨김(`hidden_bottles`)이 `p.id`와 `_bottleKeyOf(p)`를 함께 보므로(`perfume_image.dart:1718–1719`) 키 병합 주의와 출시 뒤 처리 판단 모두 타당. |
| 3-06 | 일부 맞음(등급·범위 과소평가) | **P2 → P1** | 무료 사용자(본품 5병, 샘플 0개)가 샘플을 담으려 할 때 향수 추가뿐 아니라 **향수 탭 책갈피·상세 하단 버튼·직접 등록 4개 정상 경로 전부가 막힘**(위젯 테스트로 4곳 모두 재현; 시작 화면 일반 타일도 6번째 선택 차단). 무료 한도 규칙("본품 5병 + 샘플 3개")을 정상 조작으로 쓸 수 없어 **P1 체감 큰 개선**으로 상향. |

---

## 문제별 상세 검토

> 재측정 환경: Windows PC, Flutter 디버그 모드, 411×891, 픽셀 배율 1, 한국어, 12시간 간격 5종 합성 기록 100건·3,000건(워크트리 `test/_audit_tmp/`에서 실행 후 폴더 전체 삭제 확인).

### PC 값으로 휴대폰이 느리다고 단정한 곳이 있는지

- Astra는 보고서 첫머리에서 "걸린 시간은 Windows PC에서 Flutter 디버그 모드로 쟀다. P0·P1은 없었다. 휴대폰에서 프레임이 끊긴다는 판정은 하지 않았다"라고 선을 그었고, 6건 모두 P2로 두어 **휴대폰이 느리다고 단정하지는 않았다.**
- 다만 **3-03**에서는 Windows에서 잰 34.65ms(내 재측정 40.88ms)를 "건마다 현지 자정의 날짜 객체를 만든다"는 일반 비용처럼 적었다. 실제로 같은 3,000건에 `DateTime.utc(y, m, d)`만 써도 **0.12ms**로 줄어드는데, 이는 객체 생성이 아니라 **Windows Win32 현지 시간대 변환 비용**이 99% 이상임을 뜻한다. 이 점을 밝히지 않으면 독자가 "휴대폰에서도 통계가 40ms씩 밀린다"고 과대해석할 수 있다.

### 3-01 첫 검색에서 2,000종 필터 + `rankByQuery` 색인 생성 — `일부 맞음` (P2 → P2)

- **코드·수치 재확인 (`재현함`)**:
  - `lib/data/models.dart:319–425`, `lib/features/start/start_screen.dart:177–199`, `lib/features/catalog/add_perfume_screen.dart:74–78`, `lib/features/catalog/catalog_screen.dart:88–139` 확인.

| 측정 항목 (`'로'`, 1,418종 일치) | Astra | Neon 재측정 |
| --- | ---: | ---: |
| 새 프로세스 첫 필터 | 86.39ms | 84.19ms |
| 새 프로세스 첫 `rankByQuery`/묶기 | 40.83ms | 39.73ms |
| 예열 뒤 9회 중앙값(필터+순위) | 2.51ms | 2.37ms |
| 새 객체 2,000종 5회 중앙값(필터 / 순위) | 23.29 / 23.46ms | 22.90 / 21.98ms |
| 시작 화면 첫 `'로'` 첫 프레임 | 315.95ms | 267.30ms |

- **Astra가 빠뜨린 점 (`재현함`)**:
  1. 첫 검색 1회만의 문제가 아니다. `StartScreen.build()`(`start_screen.dart:197–199`), `AddPerfumeScreen.build()`(`add_perfume_screen.dart:74–78`), `_LayeringPickerSheet.build()`(`record_sheet_perfume.dart:620–623`)에는 **검색 결과 캐시가 아예 없다.** 그래서 검색어가 들어 있는 상태에서 타일을 누르거나(시작 화면 중앙값 **47.29ms/탭**), '담기'를 누르거나(향수 추가 **39.42ms/탭**), 키보드가 올라올 때(레이어링 시트 **25.38ms/프레임 × 15프레임**) 매번 2,000종 필터·순위를 다시 돌린다.
  2. 첫 검색 때 `usage.needsSearch`가 켜져 있으면 `StartScreen` (`start_screen.dart:182`)과 `AddPerfumeScreen` (`add_perfume_screen.dart:100`)이 `onChanged`에서 `catalog.any(Perfume.matcher(trimmed))`를 먼저 돌린 뒤, 바로 이어지는 `build()`에서 `Perfume.matcher(q)`로 2,000종을 **한 번 더** 훑는다(향수 탭은 `_computeCatalog` 결과를 재사용해 이를 피함).
- **고치는 방법의 부작용과 더 간단한 방법**:
  - Astra의 "검색창 포커스 뒤 유휴 시간에 묶음별 사전 색인"은 타이머·중단 처리·상태 관리가 늘고, 검색창을 누르자마자 첫 글자를 치는 사용자에게는 효과가 작다.
  - **더 간단한 선행 조치(`작음`)**: ① 3개 화면에 `(catalog, query)` 캐시 필드를 둬 탭·키보드 때 재계산을 막고, ② `usage.searchChanged`는 방금 구한 결과의 `isEmpty`를 넘겨 이중 스캔을 없앤다. 유휴 사전 색인은 실기기 프로필 측정에서 첫 글자 끊김이 확인될 때만 검토한다.

### 3-02 앱 복귀 시 캐릭터·스티커 전체 재계산 — `맞음` (P2 → P2)

- **코드·수치 재확인 (`재현함`)**:
  - `lib/state/diary_prompts.dart:6–9,233–240`, `lib/state/sticker_book.dart:4–18,41–59`, `lib/features/shell/app_shell.dart:361`, `lib/data/scent_character.dart:460–521`, `lib/data/stickers.dart:351–485` 확인.

| 측정 항목 | Astra (100건 / 3,000건) | Neon 재측정 (100건 / 3,000건) |
| --- | ---: | ---: |
| `characterTimeline` 단독 | 0.75 / 16.25ms | 0.79 / 11.76ms (결과 49개) |
| `stickerProgress` 단독 | 1.43 / 20.70ms | 1.22 / 16.41ms |
| 앱 복귀 5회 중앙값(UI) | 2.96 / 28.15ms | 10.10 / 31.61ms |
| 5회 복귀 시 재계산 횟수 | 캐릭터 5 / 스티커 5 | 캐릭터 5 / 스티커 5 |

- **세부 확인 (`재현함`)**:
  - `stickers.dart:465–468`의 3,000×49 선형 검색(`where`)을 투포인터로 바꾸면 **2.51ms → 0.14ms**(18배 개선).
  - `scent_character.dart:511`의 `usable.skip(used)`에 경계 `break`를 넣으면 **1.83ms → 1.06ms**(약 0.77ms 개선).
  - 반대로 `stickers.dart:421,427`의 아바타 스타일/머리 조회 3,000회는 측정해 보니 캐시 전 **0.35ms** vs 캐시 후 **0.39ms**로 캐시할 이득이 없다(해시맵 비용이 더 큼).
  - `stickerProgressProvider`는 `_refreshOnResume(ref)`를 직접 걸면서 동시에 `characterTimelineProvider`(역시 `_refreshOnResume` 등록)를 구독한다.
- **고치는 방법의 부작용과 더 간단한 방법**:
  - Astra 제안(입력·날짜 경계·미래 기록 시각 확인)은 방향이 맞고, 부작용으로 짚은 "과거 수정·복원·시간대 변경·월초·15번째 기록" 주의도 정확하다.
  - **더 간단한 방법(`작음`~`보통`)**: 두 프로바이더에 따로 캐시 층을 만들기보다, 복귀 리스너 안에서 **"오늘 날짜(`yyyyMMdd`)가 바뀌었거나, 직전 계산 때 기록해 둔 '다음 경계 시각(캐릭터 `nextDate`·미래 기록 중 가장 빠른 시각)'을 넘겼을 때만"** `ref.invalidateSelf()`를 호출한다. 기록·컬렉션·PRO가 바뀔 때는 Riverpod 의존성이 자동으로 다시 계산하므로 기존 동작과 완전히 같다.

### 3-03 짧은 기간 통계의 날짜 필터 비용 — `일부 맞음` (P2 → P2)

- **코드·수치 재확인 (`재현함`)**:
  - `lib/data/scent_stats.dart:196–210`, `lib/features/history/scent_stats_sheet.dart:77–95` 확인.

| 측정 항목 (3,000건) | Astra | Neon 재측정 |
| --- | ---: | ---: |
| 통계 계산: 1주 / 이번 달 / 3개월 / 전체 | 47.70 / 47.77 / 51.85 / 16.71ms | 41.16 / 41.30 / 41.82 / 17.37ms |
| 날짜 필터만: 현지 `DateTime(y,m,d)` | 34.65ms | 40.88ms |
| 날짜 필터만: `DateTime.utc(y,m,d)` | 미측정 | **0.12ms** |
| 날짜 필터만: 시작/내일 경계 비교 | 0.07ms | **0.09ms** |
| 날짜 필터만: `y*10000+m*100+d` 정수 비교 | 미측정 | **0.08ms** |

- **Astra가 빠뜨린 점**:
  1. **Windows 특화 편향(`재현함`)**: `DateTime.utc(y, m, d)`가 0.12ms인 점에서 보듯 40.88ms는 거의 전부 Windows의 현지 시간대 조회 비용이다. 휴대폰(Android/iOS)에서는 훨씬 작을 수 있어, 실기기 측정 없이 40ms를 그대로 체감 지연으로 볼 수 없다.
  2. **같은 패턴의 누락(`재현함`)**: `HistoryScreen._ensureHistoryCache` (`lib/features/history/history_screen.dart:76`)도 3,000건마다 현지 `_dayOf(l.sprayedAt)`를 호출해 기록 탭 첫 방문에서 **46.26ms**를 쓴다(정수 날짜 키로 묶으면 **5.29ms**). Astra 표의 "기록 탭 첫 방문 31.84 → 74.36ms(+42.5ms)" 증가분의 거의 전부가 이 때문이었다(추가 문제 N-03).
  3. **UTC 백업 기록 부작용(`코드로 확인`)**: `SprayLog.fromJson` (`lib/data/models.dart:951`)은 JSON에 `Z`가 있으면 `isUtc == true`인 `DateTime`을 그대로 둔다. 경계 비교(`!l.sprayedAt.isBefore(start)`)는 시점을 현지 시각으로 환산해 비교하는 반면, 기존 `DateTime(l.sprayedAt.year, ...)`는 UTC의 연·월·일을 현지 날짜처럼 읽는다. 경계 비교로 바꾸거나 정수 키를 쓸 때는 `l.sprayedAt.toLocal()` 기준으로 통일해야 시간대 경계에서 하루 어긋나지 않는다.
- **더 간단한 방법(`작음`)**: `weeklyScentLine` (`lib/data/scent_character.dart:572–576`)이 이미 쓰는 시작~종료 경계 비교 방식을 `scent_stats.dart:196–210`에도 그대로 적용한다(5줄 수정).

### 3-04 로고 글꼴 두 벌 전체 포함 — `일부 맞음` (P2 → P2)

- **파일 크기·해시·라이선스·표 구조 재확인 (`재현함`)**:
  - `pubspec.yaml:107–116`, `lib/widgets/brand_wordmark.dart:30–59,95–105`, `lib/widgets/app_splash_overlay.dart:188–219`, `lib/features/auth/login_screen.dart:302–305`, `lib/features/history/scent_stats_sheet.dart:664–670`, `assets/licenses/Montserrat_OFL.txt`, `assets/licenses/Allura_OFL.txt` 직접 확인.
  - `font-subset.exe`로 사본 축소 재실행 결과, **Astra의 숫자와 1바이트까지 일치**:

| 파일 | 원본 크기 | 축소 후 크기 | 원본 절감 | DEFLATE(6) 절감 | OpenType 표 변화 |
| --- | ---: | ---: | ---: | ---: | --- |
| `Montserrat-Variable.ttf` (`AROMEMO …`) | 744,936B | 8,752B | **736,184B** | 295,401B | `fvar`·`gvar`·`HVAR`·`GPOS`·`GSUB` 유지 (`name` ID 13/14 제거) |
| `Allura-Regular.ttf` (`My Fragrance Diary`) | 246,632B | 4,216B | **242,416B** | 111,119B | **`GDEF`·`GPOS`(10,340B)·`GSUB`(6,116B) 제거** (`name` ID 13/14 제거) |
| 합계 | 991,568B | 12,968B | **978,600B** | **406,520B** | — |

  - 두 OFL 파일 모두 **Reserved Font Name(예약 글꼴 이름)이 없음**을 원문으로 확인했다 → 파일명·글꼴명 변경 의무 없음. `assets/licenses/*_OFL.txt`가 앱에 그대로 묶이므로 `name` ID 13/14 제거도 문제없다.
- **Astra가 빠뜨린 핵심 부작용 (`코드로 확인`)**:
  - **`test/promo_art_test.dart:138`과 `test/promo/promo_layouts.dart:338,384,744`**가 앱 번들 경로인 `assets/fonts/Montserrat-Variable.ttf`를 그대로 읽어 **영어 스토어 스크린샷의 모든 제목·설명 문구**를 그린다!
  - `assets/fonts/Montserrat-Variable.ttf`를 `'AROMEMO …'` 7글자로 덮어쓰면 `promo_art_test.dart`의 영어 홍보 이미지 글자가 전부 네모(두부)로 깨진다.
- **고치는 방법의 보완과 더 간단한 방법(`작음`)**:
  - 축소본을 앱에 넣기 전에 **전체 `Montserrat-Variable.ttf`를 앱에 묶이지 않는 `test/promo/fonts/`로 옮기고 `test/promo_art_test.dart:138` 경로를 그쪽으로 바꾼다.**
  - `Allura-Regular.ttf`는 `GPOS`/`GSUB`가 빠져 필기체 이어쓰기·자간이 달라질 수 있으므로, 축소 전후 스플래시·로그인·공유 카드 스크린샷을 나란히 대조해야 한다. 만약 자간이 망가지면 ① `Allura`만 원본(246KB)을 유지하거나 ② `brand_wordmark` 부제를 고해상도 PNG/SVG 한 장으로 바꾸는 편이 더 간단하다.

### 3-05 중복 병 그림 14개 — `맞음` (P2 → P2, 출시 뒤)

- **해시·바이트·크기 재확인 (`재현함`)**:
  - 전체 에셋 **2,532개, 48,901,553바이트** 및 병 1,683개 중 미사용 **0개** 확인(Astra와 완전 일치).
  - SHA-256 그룹화 후 바이트 단위 직접 대조 결과, **4묶음 18개 → 중복 14개, 187,940바이트(DEFLATE6 188,010바이트)** 정확히 일치:

| 묶음 대표 파일 | 동일 파일 수 | 절감 파일 수 | 1개 크기 | 원본 절감 |
| --- | ---: | ---: | ---: | ---: |
| `b25_fm_geranium_pour_monsieur.webp` (`+ leau_dhiver`) | 2 | 1 | 15,248B | 15,248B |
| `b25_ll_ambrette_9.webp` (`+ another13, baie19, cedrat37, citron28, gaiac10, jasmin_17, rose31, tonka25, violette30`) | 10 | 9 | 13,288B | 119,592B |
| `b25_nf_in_the_shower.webp` (`+ iris_concrete, neroli_dream, open_arms`) | 4 | 3 | 13,040B | 39,120B |
| `b25_sw_6am.webp` (`+ midnight`) | 2 | 1 | 13,980B | 13,980B |
| **합계** | **18** | **14** | — | **187,940B** |

- **부작용·판단**: `isBottleHidden` (`lib/widgets/perfume_image.dart:1718–1719`)이 `p.id`와 `_bottleKeyOf(p)`를 모두 보므로 `bottleKey`를 합치면 한 향수를 숨길 때 같은 병을 쓰는 다른 향수도 같이 숨겨진다. 절감량이 전체 에셋의 0.38%에 불과하므로 Astra 판단대로 **출시 뒤**에 `bottleKey`는 유지한 채 파일 경로 별칭표만 두는 편이 안전하다.

### 3-06 본품 5병일 때 무료 샘플 3개를 못 담음 — `일부 맞음` (**P2 → P1 상향**)

- **코드·위젯 테스트 전 경로 재확인 (`재현함`)**:
  - 무료 사용자(본품 5병 + 샘플 0개, `canAdd(p.id) == false`, `canAdd(p.id, kind: BottleKind.sample) == true`) 상태에서 앱 안의 모든 향수 담기 경로를 위젯 테스트로 직접 눌렀다.

| 경로 | 위치 | 실제 결과 (본품 5병, 샘플 0개) |
| --- | --- | --- |
| 1. 향수 추가 화면('담기') | `lib/features/catalog/add_perfume_screen.dart:42` | **PRO 결제창 열림** (샘플 추가 불가) |
| 2. 향수 탭 카드/목록 책갈피 | `lib/widgets/collection_toggle.dart:20` | **PRO 결제창 열림** (샘플 추가 불가) |
| 3. 향수 상세 하단 '컬렉션에 담기' | `lib/features/catalog/perfume_detail_screen.dart:334` → `lib/widgets/record_gate.dart:26` | **'내 컬렉션이 가득 찼어요' → PRO 결제창** (종류 변경 카드 `MyBottleCard`는 담은 뒤에만 나타남) |
| 4. 직접 등록('내 향수로 등록하기') | `lib/features/catalog/custom_perfume_screen.dart:174` | **PRO 결제창 열림** (샘플 추가 불가) |
| 5. 시작 화면 일반 타일 6번째 탭 | `lib/features/start/start_screen.dart:86` | 본품 한도 안내만 뜸(직접 등록 폴백 `start_screen.dart:108–126`만 샘플 자동 선택) |

- **P1 상향 이유**:
  - 무료 한도 확정 결정은 **"본품 5병 + 샘플 3개"**다(`AGENTS.md` 4장).
  - 보통 사용자는 첫 화면에서 가지고 있는 본품 5병을 고른 뒤 앱을 시작한다. 그 상태에서 나중에 매장에서 받은 샘플을 담으려 하면 **앱 안의 정상적인 담기 경로 4곳이 전부 PRO 결제창으로 막힌다.**
  - 우회법("본품 하나를 일부러 뺐다가 → 새 향수를 본품으로 담고 → 상세에서 샘플로 바꾼 뒤 → 뺀 본품을 다시 담기")을 일반 사용자가 알아낼 수 없다.
  - `00-common.md` 기준("많은 사용자가 자주 겪고, 고치면 바로 느끼는 것")에 정확히 해당하므로 **P1 체감 큰 개선**이 맞다.
- **고치는 방법의 부작용과 더 간단한 방법 (`보통`)**:
  - 부작용 주의: 본품이 가득 찼다고 사용자 확인 없이 자동으로 샘플로 저장하면, 본품을 담으려던 사용자의 향수가 10ml 이하 샘플로 잘못 분류된다(Astra 지적 타당).
  - **더 간단한 방법**: `collection_toggle.dart` 또는 `record_gate.dart`에 공용 함수 1개(예: `ensureCanAddOrPickSample(context, perfume)`)를 만들고 4곳(`AddPerfumeScreen`, `toggleCollection`, `ensureCanRecord`, `CustomPerfumeScreen`)이 모두 이를 부르게 한다.
    - `canAdd(id)`가 `false`이면서 `canAdd(id, kind: BottleKind.sample)`가 `true`일 때만, 바로 결제창을 띄우지 않고 작은 선택 시트/대화창을 띄운다: **"본품 5병이 가득 찼어요 — 샘플로 담기 (남은 N/3)"** / **"PRO로 제한 없이 담기"**.
    - 사용자가 "샘플로 담기"를 누르면 `add(id, kind: BottleKind.sample)`를 호출한다. 기존 본품 5병 + 샘플 3개 한도, 이전 종류 기억, 시작 화면의 결제창 없는 안내는 그대로 지킨다.

---

## 화면별 직접 점검 요약 ("체감되는 느린 화면" 여부)

> 결론: **성능만으로 P0·P1인 느린 화면은 없다.** 다만 아래 표의 굵은 항목들(사진 많은 DB 열기, 검색 중 탭/키보드·책갈피 연쇄 재계산, 기록 탭 첫 진입 날짜 변환)은 P2 수준으로 개선할 여지가 분명하다.

| 화면·조작 | 확인 결과 (100건 / 3,000건, PC 디버그) | 이미지 디코딩 크기 · `build()` · `ref.watch` 점검 | 판정 |
| --- | --- | --- | --- |
| **앱 켜기** (DB 열기 + 첫 프레임) | 사진 없음: DB 13.00 / 104.56ms, 홈 첫 프레임 ~56–99ms. **사진 500건: DB 82.70ms**(건별 `existsSync` 38.15ms vs 일괄 `listSync` 2.57ms) | `DriftDiaryStore._load()` (`drift_diary_store.dart:520`)가 사진 파일마다 동기 `existsSync()` 호출 | **N-01 (P2)** |
| **오늘 탭·탭 전환** | `IndexedStack` + 지연 마운트(`_visited`) + `TickerMode`로 비활성 탭 애니메이션 정지. `_ensurePicks` 캐시 정상 | `HomeScreen.build` (`home_screen.dart:110`)가 `collectionProvider`를 구독해 향수 탭에서 책갈피를 눌러도 가려진 오늘 탭이 함께 재빌드됨 | **N-02 (P2)** |
| **향수 탭 스크롤·검색** | 스크롤 1.7~1.9ms/프레임(쾌적). **검색 중 책갈피 탭 60.20ms**(100건), **일반 책갈피 탭 73.69ms**(3,000건, 스티커 5회 재계산). 시작 화면 검색 중 타일 탭 **47.29ms**, 향수 추가 검색 중 '담기' **39.42ms** | `CatalogScreen._computeCatalog:95`가 전체 탭(`_filter == 0`)에도 `collection`을 캐시 키에 포함. `StartScreen`/`AddPerfumeScreen` 검색 결과 미캐시. `AppShell:361`→`stickerProgressProvider:9`가 `collectionProvider` 변경 때마다 3,000건 재계산 | **N-02 (P2)** |
| **기록 창 열기·키보드** | `RecordSheet` 키보드 15프레임 중앙값 **18.46ms**, `BodyMap` 재빌드 **0회**(12-22 P5 유지). 단, 안쪽 **레이어링 시트**는 검색 중 키보드 프레임당 **25.38ms** | `glass_sheet_route.dart:42`의 `MediaQuery.of(context)`가 시트 틀은 다시 그리지만 `_RecordSheetHostState`의 `late final _sheet`가 본문 재빌드를 막음. `_LayeringPickerSheet.build` (`record_sheet_perfume.dart:620`)만 키보드 프레임마다 2,000종 검색 재실행 | **N-02 (P2)** |
| **기록 탭 달력·책장** | 책장 넘김 1.4~1.6ms/프레임(쾌적). 기록 탭 첫 진입 105.72ms(예열, 3,000건), 달력 열기 44.64~97.60ms, 달력 이전 달 넘김 **11.66ms → 27.62ms** | `history_screen.dart:76`의 `_dayOf` 3,000회 호출(46.26ms vs 정수 키 5.29ms). `month_calendar_sheet.dart:182`에서 칸마다 7일치 `dayAt` 중복 생성(~280회/월) | **N-03 (P2)** |
| **통계·캐릭터·스티커북** | 통계 열기 79.97 / 65.76ms, 스티커북 133.63 / 77.26ms(그룹 51.30 / 34.81ms), 캐릭터 ~60ms | 미획득 스티커 `Opacity`+`ColorFiltered` 이중 합성(`sticker_view.dart:94–100`)만 소소한 개선 여지 | **N-04 (P2)** |
| **공유 그림 만들기** | 시트 열기 109.06 / 24.86ms, 1080×1920 PNG 변환(`toImage(4.0)`+PNG 인코딩) **265.69ms(265KB) / 498.51ms(1.29MB)**, `dayPhraseOn` 0.13ms | 비동기 실행 + 로딩 표시로 정상 범위. 문제없음 | 이상 없음 |
| **백업·복원** | 파일 백업(100/3,000건): JSON 생성 1.58/13.52ms, 암호화 쓰기 255/442ms, 복호화 읽기 139/371ms, DB 복원 35/187ms(`Isolate.run` + 진행률 창) | 파일 백업은 구조 양호. 보조 경로인 **글자 복사 복원**(`settings_sheet.dart:848,924`)은 입력마다 메인 스레드에서 `parse` 동기 실행(3,000건 89.49ms). `_withTempDiaryFile`의 `progressPercent` 미해제(`diary_file_buttons.dart:121–155`) | **N-04 (P2)** |

- **큰 그림을 화면 크기보다 크게 푸는 곳 점검 (`코드로 확인`)**:
  - `assets/` 전 폴더의 픽셀 크기와 표시 위젯을 대조했다(`bottles` 240×320~360×480, `avatars` 512×1024, `scenes` 960~1024px, `stickers` 210~310px, `notes` 128×128, `accords` 480×180, `diary` 540~640px, `brand` 132~600px, `app_icon` 512×512).
  - `PerfumeImage`, `PaperDollAvatar`, `DiarySceneView`, `StickerView`, `LogTile`·`DiaryEntryCard`(사용자 사진) 모두 `cacheWidth`/`cacheHeight` 또는 `ResizeImage`로 표시 크기에 맞게 줄여 풀고 있었다.
  - `cacheWidth`가 없는 예외는 `openweather_logo_*.png`(600×340, 출처 로고)와 `app_icon_512.png`(512×512, 공유 카드) 정도뿐으로 메모리 영향이 미미해 별도 문제로 삼지 않았다.

---

## 추가로 찾은 것

| 번호 | 등급 | 근거 | 무엇 | 어디(파일:줄) | 작업량 |
| --- | --- | --- | --- | --- | --- |
| N-01 | P2 | 재현함 | 사진이 있는 기록마다 앱 시작 시 동기 `existsSync()`를 하나씩 호출해 DB 열기가 느려진다 | `lib/data/store/drift_diary_store.dart:516–523` | 작음 |
| N-02 | P2 | 재현함 | 검색 결과 미캐시(`build()` 안 2,000종 재계산 3곳)와 책갈피 탭 시 연쇄 재계산(스티커 3,000건·향수 2,000종·가려진 홈) | `start_screen.dart:182,197–199`, `add_perfume_screen.dart:74–78,100`, `record_sheet_perfume.dart:620–623`, `catalog_screen.dart:95`, `sticker_book.dart:4–18`, `home_screen.dart:110` | 작음~보통 |
| N-03 | P2 | 재현함 | 기록 탭 첫 방문에서 3,000건마다 현지 `DateTime`을 만들고, 월 달력에서 매 칸마다 7일치 날짜를 중복 계산한다 | `lib/features/history/history_screen.dart:76`, `lib/features/history/month_calendar_sheet.dart:178–184` | 작음 |
| N-04 | P2 | 코드로 확인 · 재현함 | 소소한 정리 항목 3건: 백업 진행률 `ValueNotifier` 미해제, 글자 복원 입력마다 동기 파싱, 미획득 스티커 이중 오프스크린 합성 | `diary_file_buttons.dart:121–155`, `settings_sheet.dart:848,885–888`, `sticker_view.dart:94–100` | 작음 |

### N-01 사진이 많은 일기의 앱 시작 시 건별 `existsSync()` — P2 (`재현함`, 작업량: 작음)

- **어떤 조작 → 무슨 일**: 사진이 붙은 일기 500건이 저장된 DB를 다시 열었을 때 `DriftDiaryStore.open` 중앙값이 **82.70ms**로 뛰었다(사진 없는 1,000건의 **41.42ms**보다 2배 느림). 그중 사진 파일 존재 확인 루프(`file.existsSync()` 500회)만 **38.15ms**를 차지했다.
- **근거**: Astra는 사진 0건 표본으로만 측정해 이 경로를 밟지 않았다. `lib/data/store/drift_diary_store.dart:520`은 행마다 `file.existsSync()`를 호출한다. 같은 500건을 시작 때 `_photoDir.listSync()` 한 번으로 파일명 `Set`을 만든 뒤 대조하면 **2.57ms**(15배 빠름)로 줄었다. 3,000건에 사진이 많으면 휴대폰 콜드 I/O에서 체감이 더 커질 수 있다.
- **고치는 방법**: `_load()` 루프 전에 `_photoDir.existsSync()`일 때 한 번만 파일명 `Set`을 읽어 두고(`try/catch`로 폴더 접근 실패 방어), 루프 안에서는 `existingFiles.contains(name)`으로 확인한다(약 5줄).
- **부작용**: 없음(단, `_safeFile(name)`의 경로 이탈 검증은 그대로 유지해야 함).

### N-02 검색 `build()` 미캐시 + 책갈피 한 번에 3곳 연쇄 재계산 — P2 (`재현함`, 작업량: 작음~보통)

- **어떤 조작 → 무슨 일**:
  1. **시작 화면**에서 `'로'` 검색 중 타일을 누를 때마다 중앙값 **47.29ms**(`start_screen.dart:197–199` 미캐시).
  2. **향수 추가 화면**에서 `'로'` 검색 중 '담기'를 누를 때마다 **39.42ms**(`add_perfume_screen.dart:74–78` 미캐시).
  3. **기록 창 → 레이어링 향수 추가 시트**(PRO·컬렉션 비어 2,000종 노출 시)에서 `'로'` 검색 중 키보드가 올라올 때 **매 프레임 25.38ms × 15프레임**(`record_sheet_perfume.dart:620–624`가 `MediaQuery.viewInsetsOf`로 프레임마다 재빌드되며 2,000종 필터·순위를 다시 실행).
  4. **향수 탭 "전체"에서 책갈피 1회 탭**: 기록 100건 + 검색 `'로'` 상태에서 **60.20ms**, 기록 3,000건 + 검색 없는 상태에서 **73.69ms**가 걸리고 책갈피 5번 동안 `stickerProgressProvider`가 **5번** 전부 다시 계산됐다.
- **근거**:
  - `CatalogScreen._computeCatalog` (`catalog_screen.dart:95`)가 "전체" 탭(`_filter == 0`)인데도 `collection`을 캐시 키에 넣어 책갈피마다 2,000종 묶기/순위를 다시 돌린다(바로 아래 96줄의 `settings`는 `_filter == 1 ? settings : null`로 이미 막아 두었는데 `collection`만 빠졌다).
  - `AppShell.build` (`app_shell.dart:361`)가 `stickerBookProvider`를 항상 듣기 때문에, `stickerProgressProvider` (`sticker_book.dart:4–18`)가 모든 탭에서 살아 있고 `collectionProvider`가 바뀔 때마다 기록 3,000건 전체를 다시 훑는다.
  - 동시에 `IndexedStack` (`app_shell.dart:412`) 안에 살아 있는 가려진 `HomeScreen` (`home_screen.dart:110`)도 `collectionProvider`를 구독해 함께 재빌드된다.
- **더 간단한 고치는 방법**:
  1. (`작음`) `catalog_screen.dart:95`를 `_filter == 1 ? collection : null`로 1줄 수정(단, `empty`일 때의 `hasOwned`만 `collection.isNotEmpty` 등 필요 시 별도 계산).
  2. (`작음`) `StartScreen`, `AddPerfumeScreen`, `_LayeringPickerSheet` 3곳에 `(source, query)` 1칸 캐시를 두고, `StartScreen`/`AddPerfumeScreen`의 `usage.needsSearch`는 캐시된 결과의 `isEmpty`를 써서 이중 스캔을 제거.
  3. (`보통`) `stickerProgress`를 "기록 기반 진척도(`logs`·`byId`·`characters`·`now` 의존)"와 "컬렉션·병·레이어링·PRO 기반 진척도" 두 단계로 나누면, 책갈피·병 설정 변경 때 3,000건 기록 루프를 다시 돌지 않는다.
- **부작용**: `CatalogScreen`에서 `collection`을 키에서 뺄 때, 검색 결과가 0건인 "내 컬렉션" 안내 문구(`hasOwned`)가 바뀌지 않는지 확인 필요(`_filter == 0`에서는 `hasOwned`를 쓰지 않으므로 안전). 스티커 2단계 분리 시 전체 75장 스티커 결과가 분리 전과 100% 동일한지 기존 스티커 테스트로 검증 필요.

### N-03 기록 탭 첫 진입 현지 `DateTime` 반복 + 월 달력 7배 중복 계산 — P2 (`재현함`, 작업량: 작음)

- **어떤 조작 → 무슨 일**:
  - 기록 탭 첫 방문에서 `_ensureHistoryCache` (`history_screen.dart:76`)가 3,000건마다 `_dayOf(l.sprayedAt)`(현지 `DateTime`)를 만들어 **46.26ms**가 든다(정수 날짜 키 `y*10000+m*100+d`는 **5.29ms**).
  - 월 달력 시트(`month_calendar_sheet.dart:178–184`)에서 이전 달을 넘길 때 100건 **11.66ms** → 3,000건 **27.62ms**로 늘었고, 182줄에서 `[for (var i = 0; i < 7; i++) dayAt(row, i)]`를 요일 `column` 루프 **안쪽**에서 실행해 한 행마다 7배 중복 생성(월당 약 280회)한다.
- **고치는 방법**: `month_calendar_sheet.dart:170–188`에서 `row`당 한 번만 `rowDays`와 `rowShowDot`을 구해 재사용한다(3줄 수정). `history_screen.dart:73–84`는 `DateTime` 키 대신 정수 날짜 키 또는 `DateTime.utc(y, m, d)`로 묶고 `toLocal()`로 통일한다.
- **부작용**: 달력·주간 스트립과 `phrases` 맵의 키 타입을 맞추면 동작 변화 없음.

### N-04 소소한 정리 항목 3건 — P2 (`코드로 확인` · `재현함`, 작업량: 작음)

1. **백업 진행률 `ValueNotifier` 미해제 (`코드로 확인`)**: `lib/features/settings/diary_file_buttons.dart:121–155` `_withTempDiaryFile`에서 만든 `progressPercent`가 `finally`에서 `dispose()`되지 않는다(백업·복원마다 소형 객체 1개 잔류). `nav.removeRoute(progress)` 뒤 `progressPercent.dispose()` 1줄 추가로 해결(단, 라우트가 pop 애니메이션 없이 즉시 제거되는 `removeRoute`이므로 바로 해제 안전).
2. **글자 복사 복원 입력마다 동기 파싱 (`재현함`)**: `lib/features/settings/settings_sheet.dart:848,885–888,924`에서 `DiaryBackupData.parse`가 메인 스레드 동기 실행된다(3,000건 JSON 1.24MB 기준 **89.49ms**). 파일 백업이 주 경로이고 글자 복원은 보조 경로라 P2지만, `onChanged`에 짧은 디바운스(예: 250ms)를 걸거나 버튼 클릭 시 확인하면 버벅임을 막을 수 있다.
3. **미획득 스티커 이중 오프스크린 합성 (`코드로 확인`)**: `lib/widgets/sticker_view.dart:94–100`이 미획득 스티커마다 `Opacity(0.34)` 안에 `ColorFiltered(_grey)`를 중첩해 임시 오프스크린 레이어(`saveLayer`)를 2번 연다. `_grey` 행렬의 마지막 알파 계수(`1` → `0.34`)에 투명도를 합치면 `Opacity` 위젯을 없애 레이어를 절반으로 줄일 수 있다(시각 차이 유무만 스냅샷 확인).

---

## 중복 코드·안 쓰는 코드/파일 정리

### 1. 합치면 이득이 있는 중복

| 대상 | 위치 | 이유 |
| --- | --- | --- |
| **컬렉션 담기·한도·샘플 판단(4곳)** | `add_perfume_screen.dart:40–46`, `collection_toggle.dart:15–23`, `record_gate.dart:23–35`, `custom_perfume_screen.dart:173–185` | **실제로 동작이 어긋나 3-06(P1) 버그를 만든 중복.** 한 함수로 합치면 본품 5병 + 샘플 3개 규칙이 모든 화면에서 일관되게 지켜짐. |
| **향수 검색 필터·순위 캐시 + `usage.needsSearch`(4곳)** | `start_screen.dart:177–199`, `add_perfume_screen.dart:73–103`, `record_sheet_perfume.dart:620–623`, `catalog_screen.dart:88–140` | 3곳에서 캐시가 빠져 반복 재계산과 이중 스캔이 발생(N-02). 가벼운 검색 캐시 도우미로 맞추거나 각 화면에 동일 패턴 적용 시 이득 명확. |

### 2. 그냥 두는 편이 안전한 중복·큰 파일

| 대상 | 위치 | 이유 |
| --- | --- | --- |
| 시간 선택 시트 외곽 배치 16줄 | `ask_time_sheet.dart:127–142`, `notification_settings_group.dart:271–286` | 핵심 휠(`time_wheel.dart`)은 이미 공유 중. 외곽 패딩·제목까지 합치면 화면 간 수정 결합만 늘어남(Astra 의견 동의). |
| `signature_watercolor_avatar.dart` (2,131줄) | `lib/widgets/signature_watercolor_avatar.dart` | 직접 열어 확인한 결과 죽은 수채화 페인터 코드가 아니라 **현재 종이인형 v2의 옷·머리·얼굴·스타터 프리셋 정의**임. 이름 변경·분할은 출시 전 위험만 키움. |
| 대형 파일 분할 (`record_sheet.dart` 1,720줄, `scent_share_sheet.dart` 1,622줄, `drift_diary_store.dart` 1,581줄) | 각 파일 | 설치 크기·실행 속도 이득 0. 출시 뒤 유지보수 단계에서 정리하는 편이 안전. |
| 중복 병 그림 14개 (187,940B) | `assets/bottles/` | 전체 에셋의 0.38%로 작고 `hidden_bottles` 키 연동 위험이 있어 출시 뒤가 안전(3-05). |

### 3. 안 쓰는 코드·파일 전수 확인 결과

- **`lib/` Dart 파일 224개**: `lib/main.dart`에서 `import`/`export`/`part` 그래프로 추적한 결과 **224개 전부 도달 가능(고아 파일 0개)**.
- **`assets/` 파일 2,532개(48,901,553B)**: 병 1,683·아바타 641·스티커 49·노트 104·어코드 16·장면 19·브랜드 6·일기 4·라이선스 5 등 **미사용 에셋 0개**.
- **완전 미사용 공개 심볼**: `lib/` 전체에서 **0개**.
- **`lib/`에서는 호출하지 않고 `test/`에서만 참조하는 심볼 4개 (`코드로 확인`)**:
  1. `lib/core/format.dart:144` — `keepWords`
  2. `lib/data/sample_catalog.dart:60–62` — `_sampleById`, `perfumeById`
  3. `lib/data/sample_verdict.dart:92` — `pendingWearCheck`
  4. `lib/state/billing_controller.dart:8` — `proSourceProvider`
  - **처리 권고**: 4개 모두 코드 크기가 극소하고 기존 단위 테스트가 직접 호출하므로 **출시 전 삭제하지 않고 그대로 두는 편이 안전**하다(출시 뒤 테스트와 함께 정리).

---

## 확인 못 한 것

- Android·iOS 실기기(중급기·갤럭시 S26 Ultra·iPhone) 프로필/릴리스 빌드에서의 실제 프레임 시간(60Hz/120Hz), GPU 셰이더·유리 효과 그래픽 메모리(PSS / Instruments), 실기기 콜드 I/O(사진 500~3,000건).
- 실제 Android AAB / iOS IPA 빌드에서 압축된 최종 다운로드·설치 크기 차이.
- `Allura-Regular.ttf` 축소본(`GPOS`/`GSUB` 제거)을 실제 화면에 그렸을 때의 필기체 연결·자간 모양.
- 실기기 OS 키보드 애니메이션, 실제 사진 파일(수 MB 원본 카메라 사진 리사이즈 포함) 대량 백업·복원 메모리 피크, 폴더블 접힘·펼침 전환 시 실기기 프레임.

---

## 부록 — 재측정 및 확인 코드

> 아래 테스트와 스크립트는 워크트리 `test/_audit_tmp/`에서만 실행했고 완료 즉시 `test/_audit_tmp/` 전체를 삭제해 `git status --short`가 비어 있음을 확인했다.

### 1. 에셋 해시·크기·글꼴 축소·TTF 표·도달성 검사 (PowerShell + Node)

```powershell
# 글꼴 축소 재현 (사본에만 적용)
$tool = Join-Path (Split-Path (Get-Command dart).Source) 'cache/artifacts/engine/windows-x64/font-subset.exe'
$subset = @{'Montserrat-Variable'='AROMEMO …'; 'Allura-Regular'='My Fragrance Diary'}
foreach ($name in $subset.Keys) {
  $codes = ($subset[$name].ToCharArray() | ForEach-Object { [int]$_ } | Sort-Object -Unique) -join ' '
  $codes | & $tool "test/_audit_tmp/$name.ttf" "assets/fonts/$name.ttf"
}
```

```js
// 에셋 중복·크기·DEFLATE(6)·TTF 표 비교 (요약)
const fs = require('fs'), crypto = require('crypto'), zlib = require('zlib');
const walk = p => fs.readdirSync(p, { withFileTypes: true })
  .flatMap(e => e.isDirectory() ? walk(`${p}/${e.name}`) : [`${p}/${e.name}`]);
const files = walk('assets');
const size = f => fs.statSync(f).size;
const deflate = f => zlib.deflateRawSync(fs.readFileSync(f), { level: 6 }).length;
const byHash = new Map();
for (const f of files) {
  const h = crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');
  (byHash.get(h) ?? byHash.set(h, []).get(h)).push(f);
}
for (const g of byHash.values()) {
  if (g.length > 1) console.log(g.length, g[0], size(g[0]), g.slice(1).reduce((s, f) => s + size(f), 0));
}
function ttfTables(buf) {
  const n = buf.readUInt16BE(4), out = {};
  for (let i = 0; i < n; i++) {
    const off = 12 + i * 16;
    out[buf.slice(off, off + 4).toString('ascii')] = buf.readUInt32BE(off + 12);
  }
  return out;
}
for (const f of ['Montserrat-Variable.ttf', 'Allura-Regular.ttf']) {
  const a = fs.readFileSync(`assets/fonts/${f}`), b = fs.readFileSync(`test/_audit_tmp/${f}`);
  console.log(f, a.length, '->', b.length, 'save', a.length - b.length,
    'deflateSave', deflate(`assets/fonts/${f}`) - deflate(`test/_audit_tmp/${f}`),
    'droppedTables', Object.keys(ttfTables(a)).filter(t => !(t in ttfTables(b))));
}
```

### 2. 재측정 Flutter 테스트 실행 요약 (`test/_audit_tmp/test/review_probe_test.dart`)

임시 폴더 `test/_audit_tmp/`에서 워크트리 `lib/`를 가리키는 로컬 `package_config.json`으로 아래 6개 테스트를 실행해 모두 통과(실패 0)했다.

| 테스트 이름 | 검증 내용 | 주요 실측값 |
| --- | --- | --- |
| `recheck_3_01_and_3_02_and_3_03_math` | 첫 검색·새 객체 2,000종, 캐릭터·스티커, 통계 4기간, `DateTime` 현지/UTC/경계/정수 비교, 기록 캐시, 에셋 전수 사용 | `'로'` 84.19/39.73/2.37ms; fresh 22.90/21.98ms; 캐릭터 11.76ms, 스티커 16.41ms; 통계 주간 41.16 vs 전체 17.37ms; 현지 `DateTime` 40.88 vs UTC 0.12 vs 경계 0.09 vs 정수 0.08ms; 기록 캐시 `_dayOf` 46.26 vs 정수 5.29ms |
| `recheck_db_and_backup_with_photos` | 사진 없는 DB(100/1,000/3,000건), 사진 500건 DB + `existsSync` vs `listSync`, 암호화 백업·복원(100/3,000건) | 사진 없음 13.00/41.42/104.56ms; 사진 500건 **82.70ms**(`existsSync` 38.15 vs `listSync` 2.57ms); 백업 3,000건 parse 89.49 / write 442.38 / read 370.67 / restore 187.05ms |
| `recheck_3_06_all_sample_paths` | 무료(본품 5·샘플 0) 4개 경로(향수 추가·책갈피·상세 하단·직접 등록) 전수 탭 | 4개 경로 전부 차단(`AddPerfume=true`, `CatalogToggle=true`, `DetailBottom=true`, `CustomPerfume=true`) |
| `recheck_ui_screens_and_rebuild_hotspots` | 시작 화면 검색·타일 탭, 복귀 5회, 기록·달력 넘김, 통계·공유 PNG·스티커북, 향수 탭 책갈피, 향수 추가 담기, `RecordSheet`·`_LayeringPickerSheet` 키보드 15프레임 | 시작 타일 탭 47.29ms, 향수 책갈피(검색 중) 60.20ms, 향수 추가 담기 39.42ms, `RecordSheet` 키보드 18.46ms(`bodyRebuilt=0`), 레이어링 키보드 **25.38ms/프레임**, 달력 넘김 11.66→27.62ms, 공유 PNG 265.69/498.51ms |
| `micro_verify_sticker_breakdown` | 스티커 아바타 조회 캐시 비교, 캐릭터 `skip(used)` break 비교 | 아바타 조회 0.35 vs 캐시 0.39ms(이득 없음), 캐릭터 루프 1.83 vs 1.06ms |
| `micro_verify_widget_rebuilds` | 3,000건 보유 시 향수 탭 일반 책갈피 5회 탭 및 스티커 재계산 수 | 책갈피 중앙값 **73.69ms**, `stickerProgressProvider` 재계산 **5/5회** |
