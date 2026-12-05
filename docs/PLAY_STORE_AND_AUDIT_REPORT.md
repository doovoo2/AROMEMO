# Google Play Store 등록 적법성 및 성능·버그·보안 점검 보고서

점검 기준일: 2026-12-05 (`d:\Fragrance Diary` 전체 코드·에셋·Android 설정 기준)

---

## 1. Google Play Store 등록 적법성 종합 판정

**종합 판정: 기술·정책 핵심 리스크 해소 완료 — 출시 전 콘솔 절차 4건만 완료하면 즉시 심사 제출 가능**

| 영역 | 현재 상태 | 상세 검토 결과 |
| --- | --- | --- |
| **지식재산권·저작권 (IP)** | **충족 (개선 완료)** | 기존 Phase 0 리테일/공식 제품 사진 16장을 전면 제거하고, **35개 브랜드 350종 전체를 자체 제작 나노바나나 스튜디오 일러스트(114종, 텍스트·상표 로고 미포함)**로 교체 완료. 폰트(Nanum Pen Script SIL OFL 1.1) 및 오픈소스 라이선스는 `LicenseRegistry`에 고지됨. |
| **미완성/플레이스홀더 UI** | **충족 (수정 완료)** | 기존 `AdPlaceholder`의 `'광고 배너 자리 · AdMob은 Phase 1에서 연결'` 문구가 네이티브 릴리스 빌드에서 노출되지 않도록 `kReleaseMode && !kIsWeb` 시 숨김 처리 완료. |
| **네트워크 보안 (HTTPS)** | **충족 (강화 완료)** | `AndroidManifest.xml`에 `android:usesCleartextTraffic="false"` 명시. 외부 통신은 Open-Meteo HTTPS API와 `Uri.https` 기반 인앱 브라우저 링크만 사용. |
| **최소 권한 원칙** | **충족** | 위험 권한(위치·카메라·저장소 등)을 `AndroidManifest.xml`에 불필요하게 선언하지 않음. 사진 첨부는 Android 시스템 Photo Picker(`image_picker`)를 사용해 저장소 권한 없이 안전하게 동작. |
| **백업·데이터 보안** | **충족 (강화 완료)** | `android:allowBackup="false"` 명시로 미암호화 로컬 다이어리/사진의 비의도적 클라우드 자동 백업 차단. |
| **코드 난독화·축소 (R8)** | **충족 (적용 완료)** | `android/app/build.gradle.kts` 릴리스 빌드에 `isMinifyEnabled = true`, `isShrinkResources = true` 및 `proguard-rules.pro` 적용. Dart 난독화는 `--obfuscate --split-debug-info=build/symbols` 플래그로 지원. |
| **Android 15/16 · 64비트 · AAB** | **충족** | Flutter SDK 3.x + AGP 9.3.1 + Kotlin 2.4.20 기반으로 최신 `targetSdk` 및 64-bit ARM64/16KB 페이지 크기 정렬 지원. 스토어 제출 시 `flutter build appbundle`(.aab) 사용. |
| **예시 데이터 분리** | **충족 (수정 완료)** | 네이티브 릴리스 빌드(`kReleaseMode && !kIsWeb`)에서는 2개월치 샘플 다이어리 자동 시딩을 비활성화해 실제 사용자 기록과 섞이지 않도록 분리. |
| **업로드 서명 키** | **출시 전 필수 준비** | `android/key.properties`가 존재하면 자동으로 릴리스 서명하도록 구성 완료. 출시 전 실제 키스토어(`.jks`) 생성 및 Play App Signing 등록 필요. |
| **개인정보처리방침 & 데이터 보안 양식** | **출시 전 필수 준비** | Play Console에 공개 URL 제출 필요(로컬 기기 저장 방식, 사진 선택기 사용, Open-Meteo 날씨 조회 시 1km 단위 근사 좌표/서울 기본값 사용, 향후 AdMob 광고 ID 수집 시 고지). |
| **AdMob 배너 연동 시 정책** | **수익화 단계 필수** | 추후 `google_mobile_ads` 연동 시 (1) `com.google.android.gms.permission.AD_ID` 선언, (2) Play Console '광고 포함' 체크, (3) 유럽/영국 배포 시 UMP(GDPR) 동의 팝업, (4) 광고가 하단 내비게이션 탭을 가리지 않도록 충분한 여백 유지 필수. |
| **앱 아이콘 & 스토어 에셋** | **출시 전 필수 준비** | 현재 기본 Flutter 런처 아이콘(`ic_launcher`)이 유지되어 있으므로, 출시 전 브랜드 고유 적응형 아이콘(Adaptive Icon 512×512) 및 피처 그래픽(1024×500) 교체 필요. |

---

## 2. 추가 주의사항 (브랜드명·향수 설명 관련)

- **향수 브랜드·제품명 표기**: 리뷰·기록·아카이브 목적의 사실적 명칭 표기(Nominative Fair Use)는 허용되나, 스토어 설명·앱 이름·아이콘에 특정 명품 브랜드명을 대표 키워드로 오인되게 넣으면 **'브랜드 사칭(Impersonation)'** 사유로 거절될 수 있습니다. 앱 메타데이터에는 *"개인 향수 분사 기록 다이어리"* 중심으로 소개하세요.
- **노트·설명 문구**: 카탈로그 350종의 설명 문구는 모두 자체 작성본이며, 브랜드 공식 광고 문구 복사본을 사용하지 않았습니다.

---

## 3. 성능 최적화 · 버그 디버깅 · 보안 점검 내역

### 이번에 수정·최적화한 항목
1. **기록 탭 아바타 저해상도 버그 수정 ([diary_entry_card.dart](file:///d:/Fragrance%20Diary/lib/features/history/diary_entry_card.dart), [diary_scene_view.dart](file:///d:/Fragrance%20Diary/lib/widgets/diary_scene_view.dart), [signature_watercolor_avatar.dart](file:///d:/Fragrance%20Diary/lib/widgets/signature_watercolor_avatar.dart))**
   - 원인: `DiaryEntryCard`가 `DiarySceneView`를 고정 `300×180` 박스에 넣은 뒤 `FittedBox(BoxFit.cover)`로 강제 확대하면서, `SignatureWatercolorSprite`가 `cacheWidth = 81px`로 다운샘플링한 비트맵을 다시 확대해 흐려졌습니다.
   - 해결: `FittedBox(300×180)`를 제거하고 `DiarySceneView(expand: true)`로 카드 실제 크기에 1:1 직렌더링. 또한 `w < 96` 소형 썸네일만 다운샘플링하고, 실크기 아바타는 원본 고해상도 + `FilterQuality.high`로 렌더링합니다.
2. **아바타 헤어 3종 정렬·클리핑 및 45종 전체 의상 마스크 정밀 보정**
   - `high_ponytail`(앞머리가 눈 가림 + 뒤쪽 번 노출), `long_scurl`(좌우 수직 절단), `half_up`(하이라이트 흰 구멍·귀/목선 잔상)을 나노바나나로 재생성하고 턱-발끝 신체 앵커 기반 자동 정합으로 재추출 완료.
   - 45종 전체 의상 마스크에서 장미빛 치마 모서리 오탐(`rose`), 손끝 염색(`masc_shirt` 등), 긴소매 하의 오분류(`fem_knee_pleats`, `fem_mini_tweed` 등), 다크 원단 어두운 틴트(`gst_navy`, `gst_mini_pearl`)를 전면 수정.
3. **350종 카탈로그 스크롤 60fps 최적화 ([catalog_screen.dart](file:///d:/Fragrance%20Diary/lib/features/catalog/catalog_screen.dart))**
   - 기존에는 `SliverGrid.builder`의 모든 타일이 `StaggerIn(index: i)`을 사용해, 빠르게 스크롤할 때 40번째 이후 타일의 등장 지연으로 빈 공간이 잠시 노출되던 문제가 있었습니다.
   - 첫 화면 8개(`i < 8`)만 순차 등장 애니메이션을 적용하고 이후 스크롤 구간은 즉시 렌더링하도록 최적화했습니다.
4. **네트워크 타임아웃·소켓 누수 방지 ([weather_fetcher_stub.dart](file:///d:/Fragrance%20Diary/lib/data/weather_fetcher_stub.dart))**
   - 응답 본문 스트림(`res.transform(utf8.decoder).join()`)에 5초 타임아웃을 추가하고, `finally`에서 `client.close(force: true)`로 소켓을 즉시 정리하며 `Uri.https` + 소수 둘째 자리 근사 좌표를 사용하도록 강화했습니다.
5. **보안·릴리스 빌드 하드닝**
   - `AndroidManifest.xml`: `usesCleartextTraffic="false"`, `allowBackup="false"` 적용.
   - `build.gradle.kts` + `proguard-rules.pro`: 릴리스 빌드 R8 코드 축소/난독화 및 리소스 축소(`isMinifyEnabled`, `isShrinkResources`) 활성화.
   - API 키·비밀값 전수 검사: 저장소 코드 및 `assets/`에 하드코딩된 API 키나 시크릿 **0건** 확인.

### 향후 권장 최적화 (Phase 1 출시 직전)
- **에셋 용량 최적화 (WebP 변환)**: 현재 `assets/` 총 용량은 약 `67 MB`(아바타 50 MB, 보틀 9.5 MB, 폰트 3 MB, 노트 2.8 MB, 배경 1.3 MB)로 Google Play AAB 기본 한도(200 MB) 이내이지만, 아바타/보틀 PNG를 무손실·고품질 WebP로 변환하면 설치 용량을 **약 60~70%(~22 MB 이하)**까지 줄일 수 있습니다.
- **로컬 DB 전환 (drift/SQLite)**: 기록과 첨부 사진이 수백 건 이상 쌓일 때를 대비해 `SharedPreferences`에서 SQLite + 앱 내부 파일 저장소(`path_provider`)로 이전하면 저장 속도와 안정성이 더욱 향상됩니다.
- **실기기 Android GPS 날씨 연동**: 현재 모바일(`weather_fetcher_stub.dart`)은 권한 요청 없는 서울 기본 좌표로 안전하게 동작합니다. 출시 후 사용자 요청 시 `geolocator`를 도입해 날씨 카드 탭 시점에 `ACCESS_COARSE_LOCATION`(대략적 위치)만 선택 요청하는 방식을 권장합니다.
