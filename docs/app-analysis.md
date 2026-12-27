# AROMEMO: My Fragrance Diary 개발 인수인계

2026-12-13 한국 시간 기준 · 프로젝트 루트 `D:\Fragrance Diary` · Flutter 패키지 `fragrance_diary` · 버전 `1.0.0+1`

## 1. 다음 작업을 시작하기 전에

**현재 개발 기준은 `main`의 `7abf629`에 로컬 수정 17개를 더한 작업 폴더다.** 이 커밋만 체크아웃하면 최신 테스트 APK와 코드가 달라진다. 새 프로젝트에서 기존 폴더를 그대로 열고 아래 명령으로 확인한다. 다른 폴더로 이동할 경우 미추적 파일도 포함해야 한다.

```powershell
Set-Location -LiteralPath 'D:\Fragrance Diary'
git status -sb
git log -5 --oneline
git diff --stat
```

- 문서 작성 직전 앱 소스 11개와 기존 테스트 5개가 수정됐고, 신규 테스트 [weather_response_test.dart](../test/weather_response_test.dart)는 미추적 상태다. 일반 `git diff`에는 신규 파일이 보이지 않는다.
- [개발 계획](DEV_PLAN_2026-12-11.md)도 기존 미추적 파일이다. 이 인수인계 문서까지 포함해 두 문서는 위 17개와 별도다. 커밋·푸시는 하지 않았다.
- 최근 기기 테스트용 파일은 [Aromemo-1.0.0_1-7abf629-dirty-test.apk](https://drive.google.com/file/d/1DausbQZ-aYJrAeTGsjxkX8GkYBiDTNjg/view)다. 로컬 `build/`와 구글 드라이브의 `Fragrance Diary APK` 폴더에 있다. `dirty`는 미커밋 변경을 포함한다는 뜻이다.
- 수정본은 ARM64 릴리즈 빌드, Android Debug 인증서 서명, 69,136,345바이트다. 원본과 같은 서명이다. 수정본 SHA-256은 `3C370F3136DE9A8D073AD2697E1DFDF79391EDE09337AC26A0C9367DDA22CFD0`이다.
- **기존 앱을 삭제하기 전에 사진까지 복원 가능한 백업을 확보한다.** 현재 클립보드 백업은 사진이 빠질 수 있고 Android 자동 백업과 기기 간 전송은 꺼져 있다. 이전 동작은 기존 설치 위에 업데이트해서 확인한다.

## 2. 제품과 결정 사항

AROMEMO는 향수를 언제, 어떤 상황에서, 어느 부위에 몇 번 뿌렸는지 남기는 개인 향수 일기다. 컬렉션에서 향수를 고르고, 레이어링·메모·태그·사진·날씨를 한 기록에 담아 다이어리와 통계로 돌아본다. 핵심 데이터는 기기에 저장한다. 로그인해도 일기가 서버에 자동 동기화되는 구조는 구현되지 않았다.

| 항목 | 결정 및 구현 상태 |
| --- | --- |
| 출시 | Android를 먼저 개발 중이다. 2026-12-11 계획상 2027년 4월 초 Android·iOS 동시 출시가 목표다. 웹은 미리보기 용도다. 두 모바일 앱의 설정상 식별자는 `com.aromemo.app`이다. |
| 언어 | 한국어·영어·일본어를 함께 지원한다. 일본어 손글씨는 기기 기본 글꼴을 유지하고 원어민 검수는 남아 있다. |
| 무료와 PRO | 무료는 컬렉션 5종, 통계 1주, 레이어링 잠금이다. 현행 아바타는 모두 무료다. 출시 후 계절 특별 의상을 PRO로 제공할 계획이다. |
| 가격 | [현재 화면 기준](../lib/data/pro_membership.dart) 월 4,900원 / US$3.99 / ¥490, 연 39,000원 / US$29.99 / ¥3,900, 평생 119,000원(12-27에 79,000원에서 올림) / US$89.99 / ¥12,000(해외 값도 12-27 확정)이다. 연간 7일 체험은 계획이며 실제 상품 연동 전이다. |
| 인증·결제·광고 | 로그인과 구매·복원은 로컬 모의 동작이고 광고는 자리 표시다. Firebase 인증, RevenueCat, AdMob, Crashlytics는 도입 계획이다. 패키지 추가 승인은 별도다. |
| 위치 | 좌표를 운영자 서버로 보내지 않는다. 날씨 조회는 기기에서 Open-Meteo로 직접 요청하고 일기에는 좌표를 저장하지 않는다. |

계획의 세부 근거는 [12월 8일 결정](PHASE1_DECISIONS_2026-12-08.md), [후속 논의](PHASE1_FOLLOWUP_2026-12-08.md), [12월 11일 개발 계획과 12월 12일 확정 사항](DEV_PLAN_2026-12-11.md)을 참고한다. 일정과 외부 서비스 계획은 구현 완료를 뜻하지 않는다.

## 3. 실행 구조와 핵심 파일

### 앱 시작과 상태 흐름

1. [main.dart](../lib/main.dart)가 라이선스를 등록하고 Liquid Glass와 SharedPreferences를 병렬로 초기화한다. `openDiaryStore()`로 저장소를 연 뒤 Riverpod `ProviderScope`에 설정과 저장소를 주입한다. 예시 기록 자동 생성은 비릴리즈 빌드 또는 웹에서만 실행한다.
2. [app.dart](../lib/app.dart)가 언어·테마·온보딩 상태를 읽고 스플래시와 로그인 또는 앱 본체를 표시한다. 언어가 바뀌면 열려 있는 시트까지 다시 그린다.
3. [AppShell](../lib/features/shell/app_shell.dart)은 **오늘 · 향수 · 기록** 탭과 별도 물방울 기록 버튼을 제공한다. 방문한 탭만 생성해 `IndexedStack`에 유지하며 숨은 탭의 애니메이션을 멈춘다. 저장 실패 안내와 재시도도 이곳에서 처리한다.
4. [providers.dart](../lib/state/providers.dart)의 Riverpod 컨트롤러가 화면 상태를 갱신하고 [DiaryStore](../lib/data/store/diary_store.dart)에 쓰기를 요청한다. 화면에 새 기록이 보이는 시점과 저장 완료 시점이 다르다. 저장 검증은 대기열 처리 후 저장소를 닫고 다시 열어서 한다.

| 작업 | 먼저 볼 파일과 역할 |
| --- | --- |
| 오늘·추천 | [home_screen.dart](../lib/features/home/home_screen.dart), [weather_recommender.dart](../lib/data/weather_recommender.dart)에서 오늘 화면과 날씨 기반 추천을 확인한다. |
| 향수·보관 | [catalog_screen.dart](../lib/features/catalog/catalog_screen.dart), [perfume_detail_screen.dart](../lib/features/catalog/perfume_detail_screen.dart), [custom_perfume_screen.dart](../lib/features/catalog/custom_perfume_screen.dart)에서 탐색·상세·직접 등록을 담당한다. [sample_catalog.dart](../lib/data/sample_catalog.dart) 기준 98개 브랜드 1,017종이다. |
| 기록 입력 | [record_sheet.dart](../lib/features/record/record_sheet.dart)가 향수, 분사 위치, 태그, 사진, 날씨를 [SprayLog](../lib/data/models.dart)로 만든다. [body_map.dart](../lib/features/record/body_map.dart)는 부위 선택, [layering_combo.dart](../lib/data/layering_combo.dart)는 저장한 조합, [bottle_supply.dart](../lib/data/bottle_supply.dart)는 잔량 계산을 담당한다. |
| 기록 열람 | [history_screen.dart](../lib/features/history/history_screen.dart) → [diary_book.dart](../lib/features/history/diary_book.dart) → [diary_entry_card.dart](../lib/features/history/diary_entry_card.dart) 순으로 날짜 탐색, 페이지, 기록 한 장의 표시를 확인한다. |
| 통계·공유 | [scent_stats.dart](../lib/data/scent_stats.dart)는 집계, [scent_stats_sheet.dart](../lib/features/history/scent_stats_sheet.dart)는 캐시와 화면, [scent_share_sheet.dart](../lib/widgets/scent_share_sheet.dart)와 [card_share.dart](../lib/core/card_share.dart)는 공유 카드와 플랫폼 연결을 담당한다. |
| 아바타·장면 | [avatar_editor_screen.dart](../lib/features/avatar/avatar_editor_screen.dart), [avatar.dart](../lib/data/avatar.dart), [paper_doll_avatar.dart](../lib/widgets/paper_doll_avatar.dart), [diary_scene_view.dart](../lib/widgets/diary_scene_view.dart)를 본다. v2는 512×1024 기준 레이어를 합성한다. [paper_doll_manifest.dart](../lib/data/paper_doll_manifest.dart)는 생성 파일이다. |
| 설정·번역 | [settings_sheet.dart](../lib/features/settings/settings_sheet.dart)에 백업·복원 UI가 있다. [i18n.dart](../lib/core/i18n.dart)의 `tr`, `trData`와 `lib/core/i18n_*.dart`의 문구·데이터·의상 번역을 함께 확인한다. 테마는 [app_theme.dart](../lib/core/theme/app_theme.dart)와 [app_palette.dart](../lib/core/theme/app_palette.dart)에 있다. |
| 계정·PRO | [login_screen.dart](../lib/features/auth/login_screen.dart), [paywall_sheet.dart](../lib/widgets/paywall_sheet.dart), [ad_placeholder.dart](../lib/widgets/ad_placeholder.dart)와 `authProvider`, `proProvider`를 함께 확인한다. |

**향수 ID의 수명** — `catalogProvider`는 내장 향수와 직접 등록한 향수를 합친 선택 목록이다. `catalogByIdProvider`는 과거 일기와 조합을 위해 보관된 향수까지 조회한다. `deleteCustomPerfume()`는 기록이나 조합에 쓰인 향수를 보관함으로 옮긴다. 과거 기록을 표시할 때 선택 목록만 조회하면 이름이 사라질 수 있다.

## 4. 저장과 복원에서 지켜야 할 동작

### 저장 위치와 이전

- [open_diary_store_io.dart](../lib/data/store/open_diary_store_io.dart)가 앱 지원 디렉터리의 Drift/SQLite `aromemo_diary`와 `photos/`를 연다. 열지 못하면 그 실행에서는 `PrefsDiaryStore`로 대체한다. 웹과 일부 테스트도 이 구현을 사용한다.
- [diary_database.dart](../lib/data/store/diary_database.dart)의 스키마 버전은 1이다. `LogRows`에 사진을 제외한 JSON 본문과 향수 ID·시각·사진 파일명을 둔다. `PerfumeRows`는 직접 등록·보관 향수, `ComboRows`는 조합, `CollectionRows`는 보유 목록, `BottleRows`는 병 설정, `PerfumePhotoRows`는 병 사진 파일명, `MetaRows`는 저장소 상태다. `diary_database.g.dart`는 직접 편집하지 않는다.
- [drift_diary_store.dart](../lib/data/store/drift_diary_store.dart)의 `_migrateFromPrefs`와 `_absorbStragglers`가 예전 저장본과 대체 저장소에 남은 데이터를 다룬다. `prefs_migrated_at`은 이전 완료를, `collection_set`은 처음 쓰는 사용자와 직접 비운 컬렉션의 차이를 나타낸다.
- 이전 시 사진 원본은 `SprayLog.fromJson()`이 큰 값을 걸러내기 전에도 확인한다. 읽을 수 없는 사진은 `PrefsDiaryStore.ownsKey()`의 정리 범위 밖인 `legacy_unreadable_photo_v1_…` 키에 보존하고 기록 본문은 옮긴다. 일시적인 쓰기 실패는 다음 실행에 재시도할 수 있어야 한다.
- 언어·테마·아바타·로그인·PRO 등은 SharedPreferences를 사용한다. [secure_storage_codec.dart](../lib/core/secure_storage_codec.dart)는 계정·PRO·일부 캐시용이다. 일기 DB와 사진 전체에 적용되는 암호화가 아니다.

### 일반 저장 실패

- 모든 화면 저장 함수를 비동기로 바꾸지 않는다. 저장소는 실패한 기록 ID와 삭제 여부, 병 사진 ID, 나머지 표 종류와 변경 순번을 추적한다. 다음 저장이나 `retryFailedWrites()`는 최신 상태를 반영한다. 실패한 옛 저장 명령을 재생해 삭제된 기록을 살려서는 안 된다.
- 한 항목의 실패가 다른 기록을 막지 않아야 한다. 기록 사진만 실패하면 본문은 먼저 저장하고 사진은 재시도한다. 병 사진을 묶어 저장하다 실패하면 한 장씩 나눠 시도한다. DB 성공 전에 사진 이름 매핑을 교체하거나 기존 파일을 지우지 않는다.
- `writeErrorListenable`을 구독한 AppShell에 해결될 때까지 안내와 **다시 시도**를 표시한다. 실패 목록은 메모리에 있으므로 앱을 강제 종료해도 미저장 변경이 모두 복구된다고 가정하면 안 된다.

### 백업과 복원

[backup_service.dart](../lib/data/backup_service.dart)의 `DiaryBackupData`가 `fragrance_diary_backup` 버전 1 JSON을 다룬다. 계정·구독 전체를 옮기는 기능은 아니다.

| 구분 | 현재 처리 |
| --- | --- |
| 입력 한도 | 원문 15 × 1,024 × 1,024자, 기록 10,000건, 컬렉션·병 설정 각 2,000개, 직접 등록·보관 향수·병 사진 각 500개다. 초과 입력은 거부한다. 조합은 최대 30개까지만 읽는다. |
| 구조 오류 | `logs` 누락 또는 목록 아님, 잘못된 `photos_included` 타입, 같은 목록 안의 기록·향수·조합 중복 ID 등은 복원을 거부한다. 빈 일기는 `logs: []`로 표현한다. |
| 일부 오류 | 빈 사진, Base64 디코딩 실패, 용량 초과는 사진만 제외하고 본문을 살린다. 확인 창에서 `excludedPhotoCount`와 잘못된 항목 수 `skippedItemCount`를 구분한다. |
| 사진 없는 백업 | 전체 사진을 읽지 못하거나 용량·클립보드 제약이 있으면 사진 제외 백업으로 전환해 안내할 수 있다. `photos_included == false`이면 포함된 사진 값은 무시하고 같은 기록 ID의 기기 사진과 기존 병 사진을 유지한다. 새 기기에 없던 사진을 되살릴 수는 없다. |

**SQLite 복원 순서**

1. 설정 시트에서 확인을 받은 뒤 닫을 수 없는 진행 창으로 입력을 막는다. `restoreTo()`가 `replaceAllFromBackup()`을 일반 쓰기와 같은 대기열에 넣는다. 앞선 저장 실패와 복원 결과는 분리한다.
2. 새 파일을 쓰기 전에 정리 목록에 등록한다. 같은 이름의 기존 파일은 검증해 재사용하거나 다른 이름을 선택한다. 기존 파일을 덮어쓰지 않는다.
3. 교체할 값을 준비하고 DB를 한 트랜잭션으로 변경한다. `collection_set`도 함께 저장한다. 이전 완료 표시는 유지한다. 읽지 못했던 기록 행과 참조 사진은 보존하며 ID가 충돌하면 롤백한다.
4. 커밋 전에 실패하면 이번에 만든 파일만 정리한다. 성공하면 메모리를 바꾸고 복원 이전의 실패 목록을 정리한다. 사용하지 않는 옛 사진 삭제 실패는 복원 성공을 뒤집지 않는다.
5. 복원 도중의 기록 변경은 요청 시점과 비교해 실제 추가·수정·삭제분만 복원 결과에 적용한다. 예를 들어 `old1, old2`에서 `restored`를 복원하며 `new, old1, old2`를 쓰면 재시작 뒤에도 `restored`와 `new`만 남아야 한다. 다른 표는 변경 순번을 확인해 나중 쓰기를 보호한다.
6. DB 성공 후 예시 기록 생성 플래그를 저장한다. 아바타·테마 저장 실패는 해당 설정만 별도 안내한다. `invalidateBackupProviders()`로 화면 상태를 갱신한다. 성공·실패 모두 진행 창만 닫고 설정 시트는 유지한다.

`PrefsDiaryStore`에도 같은 API가 있지만 SQLite와 같은 원자성을 보장하지 않는다. 파일시스템과 DB 사이의 강제 종료 복구까지 검증한 것은 아니다.

## 5. 자주 회귀하는 기능

### 글자와 사진

- [format.dart](../lib/core/format.dart)의 `truncateGraphemes()`는 `characters`로 화면 글자를 세고, 전체 코드 포인트를 글자 한도의 16배로 제한한다. 한 글자 중간에서는 자르지 않는다. `keepWords()`도 화면 글자 사이에만 결합자를 넣는다.
- 메모는 40자(12-23, 전에는 20자), 조합 이름은 20자, 태그는 최대 20개에 각 40자다. 메모는 일기장·공유 카드에서 두 줄 높이를 넘지 않는다(`share_card_and_memo_fit_test.dart`가 실제 손글씨 글꼴로 잰다). 옛 버전에서 읽으면 앞 20자만 보인다. ❤️, 🇰🇷, 👩‍👩‍👦를 한도까지 넣은 메모는 저장소를 닫고 다시 열어도 보존돼야 한다. 분사는 주 향수에 최대 2종을 추가하며 총 99회까지다.
- 기록 사진과 병 사진은 [photo_picker.dart](../lib/core/photo_picker.dart)의 `pickSprayPhotoBase64()`를 공유한다. `image_picker` 옵션은 폭·높이 각각 최대 900, 품질 72를 유지한다. 앱에서 JPEG/WebP를 직접 재인코딩하지 않는다.
- 사진 한도는 디코딩한 1 MiB다. Base64 문자 한도는 같은 바이트 한도에서 계산한다. 큰 PNG는 긴 변 640 → 512 → 400px 순으로 시도하며 원본을 키우지 않는다. 취소·거부·실패를 구분하고 거부된 새 사진 때문에 기존 병 사진을 지우지 않는다.

### 날씨와 장소를 구분하는 법

[weather_service.dart](../lib/data/weather_service.dart)의 `weatherProvider`는 조회 전에도 계절 기본값을 표시할 수 있다. [record_weather_row.dart](../lib/features/record/record_weather_row.dart)는 입력 화면 안내를 담당한다. **저장에는 `WeatherController.latest`를 `weatherForRecording()`으로 검증한 값만 쓴다.**

- 조회 당시 `cityId`와 선택 도시 ID가 같고 `fetchedAt`으로부터 0~3시간 이내여야 한다. 언어만 바뀌어도 같은 도시라면 유효하다. 자동 위치는 ID가 `null`이고 `isLiveLocation`이 참이어야 한다.
- 자동 위치 실패로 표시한 서울 날씨, 계절 기본값, 미래 시각, 만료된 값은 저장하지 않는다. 서울을 직접 선택한 경우에는 정상 조회 결과를 쓸 수 있다. 재조회 실패 시에도 기존 실측값이 남을 수 있어 저장 시 유효성 검사가 중요하다.
- 앱 복귀와 기록 화면 진입 시 `ensureFresh()`가 필요한 재조회를 담당한다. 같은 도시나 자동 위치를 다시 고르는 동작은 [weather_location_sheet.dart](../lib/widgets/weather_location_sheet.dart)를 확인한다.
- [weather_fetcher_stub.dart](../lib/data/weather_fetcher_stub.dart)는 이름과 달리 모바일의 실제 IO 구현이다. 소수점 둘째 자리까지 반올림한 좌표로 HTTPS 요청을 보내며 자동 리디렉션을 막는다. [웹 구현](../lib/data/weather_fetcher_web.dart)과 공통으로 `WeatherSnapshot.fromCurrent()`에서 필수 응답을 검사한다. 정상 0°C는 유효하다.
- [Android MainActivity.kt](../android/app/src/main/kotlin/com/aromemo/app/MainActivity.kt)의 채널은 `com.fragrancediary/native`다. `getCoarseLocation`, `reverseGeocode`, `sharePng`를 처리한다. [iOS AppDelegate.swift](../ios/Runner/AppDelegate.swift)에는 같은 기능의 구현이 확인되지 않았다.
- 기록 카드 상단의 날씨는 `weatherKind`, `weatherTempC`, `weatherPlace`다. **‘침실’ 같은 장소 태그는 날씨를 조회한 지역명이 아니다.** 자동 위치의 주소 변환이 실패해 ‘내 위치’만 얻으면 지역명은 비워 둔다. 지역명이 없는 과거 기록에 현재 도시를 덧붙이지 않는다.

### 통계 성능

통계 캐시에는 오늘의 연·월·일도 포함한다. 이번 달·최근 3개월과 최근 30일 사용 여부 계산에 미래 기록이 섞이지 않도록 한다. 전체 기간 조회는 별도다. 주간 집계는 순서를 유지하는 Map·Set으로 중복을 제거한다. 향수 200종을 같은 날 기록한 테스트에서 ID 접근 횟수는 수정 전 39,800회였고 수정 후 테스트 상한은 800회다. 이 수치는 기기의 실행 시간이나 FPS 측정값이 아니다.

## 6. 변경 이력과 검증 근거

| 기준 | 작업 |
| --- | --- |
| `dfd7a0e` | 성능·버그·보안·개인정보 점검의 출발점. [원 검토서](DFD7A0E_CAUSE_AND_FIX_REVIEW.md)와 [검토 의견](DFD7A0E_REVIEW_OPINION_2026-12-12.md)이 다르면 후자가 우선이다. |
| `5e653ea` | 이모지 보존, 저장 재시도, 백업 복원, 큰 사진, 기록 날씨와 후속 보완을 반영했다. |
| `d43f9a9` → `3783b61` → `7abf629` | 9:16 공유 카드·메모 줄바꿈과 날씨 표시 → 날씨 누락 개선 → 다이어리 카드에 조회 지역명 표시 순이다. |
| 미커밋 수정본 | 복원과 쓰기 순서, 파일 누락·백업 형식 검증, 민감한 DB 오류 원문 출력 제한, 날씨 응답 검증·재조회, 통계 정확성과 중복 탐색 비용을 개선했다. |

**미커밋 파일 17개** — 아래 경로는 각각 `lib/`와 `test/`를 기준으로 한다.

| 범위 | 앱 소스 | 추가·수정 테스트 |
| --- | --- | --- |
| 저장·복원 | `data/store/diary_store.dart`, `data/store/drift_diary_store.dart` | [drift_store_test.dart](../test/drift_store_test.dart) |
| 백업·모델·설정 | `data/backup_service.dart`, `data/models.dart`, `features/settings/settings_sheet.dart` | [backup_stability_test.dart](../test/backup_stability_test.dart), [backup_photo_limit_dialog_test.dart](../test/backup_photo_limit_dialog_test.dart) |
| 날씨 | `data/weather_fetcher_stub.dart`, `data/weather_fetcher_web.dart`, `data/weather_recommender.dart`, `data/weather_service.dart`, `widgets/weather_location_sheet.dart` | [weather_response_test.dart](../test/weather_response_test.dart) 신규, [weather_status_test.dart](../test/weather_status_test.dart) |
| 통계 | `data/scent_stats.dart` | [scent_stats_cache_test.dart](../test/scent_stats_cache_test.dart) |

이전 수정 작업에서 회귀 테스트 29개를 추가하고 다음 결과를 확인했다. 이 문서 작성 시 테스트를 재실행한 결과는 아니다.

```text
flutter analyze lib
No issues found! (ran in 2.6s)

flutter test
00:25 +296 ~17: All tests passed!
```

296개 통과, 17개 건너뜀이다. [smoke_screens_test.dart](../test/smoke_screens_test.dart)의 하단 탭 터치 위치 경고가 남아 있다. 변경 테스트 6개를 별도 분석했을 때 기존 코드에서 경고 1개와 정보 13개가 있었다. 실제 Android 기기와 iOS에서의 실행, 실제 GPS·네트워크, 사진이 많은 상태의 메모리·프레임은 확인하지 않았다.

## 7. 다음 작업과 보류 사항

1. **기기 업데이트 검증** — 기존 앱을 유지하고 같은 인증서로 서명한 수정 APK를 덮어 설치한다. 기록·병 사진·컬렉션·조합·아바타가 두 번째 실행에도 남는지 확인한다. 권한 거부 후 재시도, 도시 변경, 지역명 표시, 하단 탭, 작은 화면과 큰 글꼴, 3개 언어를 점검한다.
2. **사진을 포함하는 파일 백업** — 서명키 전환이나 재설치가 필요해지기 전에 별도 단계로 설계한다. 현재 클립보드 JSON은 평문이며 메모·지역명·사진을 포함할 수 있다. 사진 포함 여부와 다른 기기에서의 복원 검증, 암호화와 키 복구 방식을 함께 정한다.
3. **출시 보안** — 정식 업로드 키와 빌드별 심벌 보관을 준비한다. 현재 코덱은 키와 암호문을 같은 SharedPreferences에 보관하고 안전한 난수 생성 실패 시 시각 기반 난수로 대체한다. Keystore·Keychain 이전, 기존 데이터 호환, 안전한 키 생성 실패 처리를 별도로 설계한다.
4. **위치 정확도** — Android의 마지막 위치 자체에 경과 시간 상한이 없다. 날씨 응답의 3시간 제한과 별개다. 이동 직후 오래된 위치 사용 여부를 기기에서 확인하고 허용 기준을 정한다.
5. **성능 측정 후 결정** — 현재 병 사진은 시작 시 읽어 Base64로 메모리에 올린다. 병 사진 수별 시작 시간과 메모리, 아바타 편집·분사 효과의 프레임을 측정한 뒤 지연 로드나 셰이더 변경을 결정한다. 아바타 자산은 이전 APK에서 압축 기준 약 24 MiB였다.
6. **외부 서비스·iOS** — 실제 로그인·탈퇴, 구매·복원·만료, 광고 동의와 PRO 광고 제외를 구현하고 Mac에서 위치·공유·사진 권한·서명·TestFlight를 검증한다. [서비스 준비 문서](SERVICE_SETUP_GUIDE_2026-12-08.md)와 [iOS 계획](IOS_LAUNCH_AND_PHASE0_2026-12-05.md)은 참고 자료다.

위 목록은 후속 후보이며 일괄 수정 승인이 아니다. 검토 의견에서 보류한 도식 라벨 변경, 웹 날씨 스트림 제한, 공유 직후 파일 삭제, 분사 셰이더 변경을 연관 작업에 섞지 않는다.

## 8. 작업 규칙과 빌드

- 요청한 범위만 변경한다. 문서와 코드가 다르면 실제 차이를 알리고 추측으로 고치지 않는다. 버그는 먼저 실패하는 테스트로 재현하며 기존 테스트를 삭제하거나 약화하지 않는다.
- 새 패키지·글꼴·모델은 먼저 승인받는다. 화면 문구는 세 언어를 함께 반영한다. 자체 서버로 좌표를 전송하지 않는다.
- 변경한 Dart 파일에만 `dart format -l 100`을 적용한다. `git ls-files --eol`에서 HEAD와 파일별 줄바꿈을 대조한다. 대부분 LF, `settings_sheet.dart`는 CRLF, 새 파일은 LF다.
- 코드 변경 후 관련 테스트와 `flutter analyze lib`, `flutter test`를 실행한다. 파일별 이유, 실제 결과, 건너뜀·경고, 미검증 범위를 한국어로 보고한다. 별도 요청 없이 커밋·푸시하지 않는다.

프로젝트 루트에서 실행하는 대표 명령은 아래와 같다. 테스트 APK가 필요할 때만 마지막 명령을 실행한다.

```powershell
flutter test test/drift_store_test.dart
flutter test test/backup_stability_test.dart
flutter test test/weather_recording_test.dart
flutter test test/weather_response_test.dart
flutter analyze lib
flutter test
& '.\tool\build_release.ps1' -Copy 'D:\Fragrance Diary\build'
```

[빌드 스크립트](../tool/build_release.ps1)는 테스트용 ARM64 APK와 스토어용 AAB를 구분한다. `--obfuscate`와 `--split-debug-info`를 사용하므로 해당 빌드의 `symbols/`를 따로 보관한다. `-Store`는 업로드 키와 스크립트가 검사하는 소스 경로의 깨끗한 Git 상태가 필요하다. 테스트 APK는 버전 코드가 달라져 덮어 설치에 문제가 생길 수 있는 `--split-per-abi`로 바꾸지 않는다.
