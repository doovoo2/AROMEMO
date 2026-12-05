# 업데이트 3: 작업 기록 (2026-12-03 완료)

> 2026-12-03에 남은 일 A–E를 모두 마쳤습니다. 결과는 `docs/PHASE0_REPORT.md`의 '업데이트 3' 절에 요약했습니다. 아래 내용은 중간에 멈췄을 때 남긴 기록이라 참고용으로만 남겨 둡니다.

(당시 기록) 5시간 사용량 한도가 95%에 가까워져 요청대로 중간에 멈췄습니다.

## 요청 원문(요약 아님)

1. 앱의 전체적인 컬러감이 중성적인 느낌이야. 앱 컬러 프리셋을 4가지로 만들어줘. 파스텔톤의 여성적이고 포근한 느낌. 블루 계열의 시원한 느낌. 가을의 중성적이면서 따뜻한 느낌. 겨울의 하얗고 깨끗한 느낌. 프리셋명은 향조 느낌으로 이름 지었으면 좋겠어. 파스텔톤은 "플로럴", 블루 계열은 "시트러스" 이런식으로
2. 사진 첨부 기능을 넣었는데 예시 이미지를 넣고 가상의 향수 기록을 4가지 정도 넣어서 기록 페이지에서 봤으면 좋겠어. 사진과 함게 다이어리 느낌이 나도록 꾸며줘. 내 아바타와 장소 해시태그(해시태그가 없으면 기본은 따뜻한 느낌의 내 방 모습이 배경으로 되도록)에 어울리는 배경 모습. 한줄 넣은 폰트도 다이어리 필기 느낌으로 표현되면 좋겠어. 너무 딱닥 줄 맞춰진 모습보단 자유롭고 편하게 적은 느낌으로
3. 아바타를 파이널판타지 택틱스 같은 느낌의 아바타와 고해상도 도트 디자인으로 만들어진 아바타, 두 종류를 만들어서 선택해서 운용 할 수 있게 만들어줘.

작업 규칙(사용자 지시):
- 권한이 필요하면 묻지 말고 진행한다.
- 모든 작업이 끝나면 PC를 자동 종료한다.
- 5시간 사용량 한도로 다 못 끝낼 것 같으면 약 5% 여유(≈95%)에서 멈추고, 이어서 할 기록을 남긴 뒤 PC를 바로 종료한다. 사용량은 `mcp__ccd_session_mgmt__get_usage`로 확인한다.

## 지금까지 한 일

### 1. 컬러 프리셋 4종: 코드 반영 완료
- `lib/core/theme/app_palette.dart`(새 파일): `AppPreset`은 플로럴, 시트러스, 우디, 머스크 4종이고 이름·영문·분위기 문구를 갖습니다. `AppPalette`는 ThemeExtension이며 lerp로 색이 부드럽게 바뀝니다.
- 프리셋마다 라이트·다크 두 벌의 팔레트를 둡니다. 항목은 다음과 같습니다.
  - 강조색
  - 배경 위·아래색
  - 번짐 4색
  - 카드 면·테두리
  - 다이어리 종이·줄·잉크·연한 잉크
  - 마스킹 테이프 3색
- `AppTheme.light(preset)`과 `dark(preset)`이 팔레트를 extensions에 넣습니다.
- 앱 반영 위치:
  - `app.dart`: ConsumerWidget이 되었고 `appPresetProvider`를 봅니다. 테마 전환 애니메이션은 450ms입니다.
  - `providers.dart`: `AppPresetController`를 추가했습니다. 저장 키는 `app_preset_v1`, 기본값은 플로럴입니다.
  - `app_background.dart`: 배경·번짐 색이 팔레트를 따릅니다.
  - `surface_card.dart`: 카드 면이 팔레트를 따릅니다.
  - `settings_sheet.dart`: '앱 컬러' 2×2 카드(`_PresetPicker`, `_PresetCard`)를 추가했습니다.
- `tokens.dart`의 `AppColors`는 이제 쓰이지 않습니다. 지워도 됩니다.
- 남은 확인: 웹 미리보기에서 4종을 전환하며 스크린샷 검수하기, 위젯 테스트 추가하기(프리셋 저장·복원, 4종 강조색이 서로 다른지).

### 2. 자산 준비 완료(pubspec 등록, 라이선스 화면 등록)
- `assets/diary/`: 예시 사진 4장, 640px 정사각, CC0(Unsplash 원본을 Wikimedia Commons에서 받음). 출처는 `assets/licenses/sample_photos_CREDITS.txt`에 있습니다.
  - `cafe_latte.jpg`: 라떼 하트
  - `park_autumn.jpg`: 가을 공원 길
  - `sea_sunset.jpg`: 노을 바다
  - `room_book.jpg`: 담요와 책
- `assets/fonts/NanumPenScript-Regular.ttf`(3.2MB): pubspec 폰트 패밀리 `NanumPen`, SIL OFL입니다. 고지는 `assets/licenses/NanumPenScript_OFL.txt`이고, `main.dart` LicenseRegistry에 등록했습니다.

## 남은 일(순서대로)

### A. 아바타 스타일 2종: 택틱스풍 꼬마 도트, HD 도트 (기존 일러스트도 유지)
- `Avatar`에 `style` 필드를 추가합니다.
  - 값: `enum AvatarStyle { tactics('택틱스'), pixel('HD 도트'), illustration('일러스트') }`
  - JSON 키 `style`이 없으면 illustration으로 읽습니다(기존 저장본 호환). 새 기본값 `const Avatar()`는 pixel로 합니다.
  - `copyWith`, `==`, `hashCode`에도 넣습니다.
- 특정 게임 캐릭터나 직업 디자인은 베끼지 않습니다. '전략 RPG 꼬마 용사' 장르 느낌만 냅니다.
  - 3.3등신 치비 체형
  - 채도를 30% 낮춘 세피아 팔레트, 진한 갈색 외곽선
  - 튜닉·벨트·부츠·짧은 망토 같은 판타지 의상
  - 미리보기에서는 발밑에 아이소메트릭 잔디 타일
- `AvatarGeometry.of(a)`를 스타일별로 나눕니다. pixel과 illustration은 지금 값 그대로 씁니다. 택틱스(치비, 100×200 가상 좌표) 값은 다음과 같습니다.
  - 머리 중심 (50,42), rx 26, ry 25, 머리카락 위끝 약 10
  - 목 66–72, 어깨 y 74, 허리 104, 엉덩이 120, 무릎 150, 발목 178, 발 186
  - 어깨 반폭 15.5+b·0.7, 허리 12.5+b·0.6, 엉덩이 13.5+b·0.6
  - 팔: 어깨 (50±18,78), 팔꿈치 (50±23,98), 손목 (50±25,114). 손은 크게(r≈5).
  - 앵커:

    | 부위 | 좌표 |
    | --- | --- |
    | 귀 | (50±26.5,46) |
    | 목 | (50±7.5,70) |
    | 쇄골 | (50±10,79) |
    | 가슴 | (50,89) |
    | 복부 | (50,106) |
    | 팔 안쪽 | (50±23.5,97) |
    | 손목 | (50±25.5,113) |
    | 머리카락 | (50,18) |
    | 목 뒤 | (50,68) |
    | 허리 뒤 | (50,110) |
    | 무릎 뒤 | (50±8,150) |
    | 발목 | (50±8,178) |

  - 앞모습 앵커끼리는 9 이상 떨어뜨립니다. 점 반지름이 약 14px이라 그보다 가까우면 겹칩니다.
- Viewport를 스타일별로 바꿉니다.
  - `enum AvatarFrame { full, upper, head }`와 `Rect viewportFor(Avatar, AvatarFrame)`를 만듭니다. 택틱스 head는 약 Rect(20,6,60,64)입니다.
  - 호출부를 모두 고칩니다:
    - `home_screen.dart` 73·164
    - `settings_sheet.dart` 53
    - `record_sheet.dart` 869
    - `body_map.dart` 101
    - `spray_guide_diagram.dart` 245
    - `avatar_editor_screen.dart` 139
- 픽셀 렌더러(새 `lib/pixel/`)는 순수 Dart로 만듭니다(Path.contains 반복은 느림). 처리 순서:
  1. 타원, 굵기가 변하는 캡슐(팔다리), 폴리곤 스캔라인(베지어를 점으로 펼침)을 래스터화합니다.
  2. 재질·객체(z)·조명 버퍼를 만듭니다. 빛은 좌상단에서 옵니다. 법선은 타원=구, 캡슐=원기둥, 폴리곤=세로 원기둥으로 잡습니다.
  3. 단계를 양자화합니다. HD는 4단계에 경계 디더, 택틱스는 3단계입니다.
  4. 재질별 램프를 만듭니다. 그림자는 보라 쪽, 하이라이트는 노랑 쪽으로 색상을 옮깁니다.
  5. 바깥 외곽선(재질의 가장 어두운 색)을 넣고, 앞 객체 경계에 내부선을 넣습니다.
  6. 얼굴 스탬프(눈·속눈썹·하이라이트·볼터치·입), 헤어 하이라이트 링, 가닥선을 찍습니다.
  7. `PictureRecorder`로 픽셀 런을 drawRect한 뒤 `toImageSync`로 이미지를 만들고, `drawImageRect`로 그립니다(FilterQuality.none). (아바타, 스타일, 시점) 키로 LRU 캐시합니다.
  - 해상도: HD 0.8px/unit(80×160), 택틱스 0.48px/unit(48×96)
  - 헤어 10종과 의상 3종 모두 앞·뒤 모습이 필요합니다.
- `paintAvatarInBox`에서 스타일이 illustration이 아니면 픽셀 이미지를 그립니다(fadeBottom 유지).
- 아바타 만들기 화면 맨 위에 스타일 카드 3개(택틱스, HD 도트, 일러스트)를 둡니다. 랜덤에도 포함합니다.

### B. 기록 탭 다이어리
- `DiaryPlace` 값: myRoom(기본), cafe, park, stadium, office, gallery, restaurant, mall, sea.
  - 프리셋 장소 태그: 카페, 공원, 야구장, 회사·학교, 전시회, 레스토랑, 쇼핑몰, 집(→ myRoom), 바다
  - 직접 입력 태그는 키워드로 매핑합니다(커피/카페, 바다/해변, 공원/산책, 회사/학교/사무실, 전시/미술관/갤러리, 식당/맛집, 쇼핑/백화점, 야구/경기장).
  - 장소 태그가 없으면 따뜻한 내 방입니다.
- 장면 그리기:
  - 장면 하나를 픽셀용·벡터용 두 구현으로 그릴 수 있게 `SceneCanvas` 추상 API로 만듭니다. 가상 크기는 320×200입니다.
  - 픽셀 밀도: HD 1px/unit, 택틱스 0.6px/unit에 차분한 팔레트, 일러스트 스타일은 벡터 구현입니다.
  - `sprayedAt` 시각으로 하늘을 정합니다: 5–10 아침, 10–17 낮, 17–20 저녁 노을, 그 밖은 밤.
  - 아바타는 x≈62%, 발 y≈192, 높이 160에 세웁니다. 카페 테이블 같은 전경 소품은 아바타 다음에 그리고, 목·손목 근처에 향수 색 반짝임을 넣습니다.
  - 내 방에 그릴 것: 벽지, 창문·커튼, 전구 줄, 침대, 화장대 위 향수병(향수 색), 스탠드 빛, 원형 러그, 화분.
- 다이어리 카드(`history_screen.dart`의 LogTile 대체, 홈의 '오늘의 기록'은 LogTile 유지). Dismissible 삭제는 그대로 둡니다.
  - 종이: `palette.paper`, 줄 `palette.paperLine`
  - 위쪽 마스킹 테이프: `palette.tapes`
  - 장면 그림 위로 폴라로이드 사진을 약 4° 기울여 겹칩니다. 탭하면 확대합니다.
  - 손글씨 한 줄 메모는 `HandwrittenText`로 그립니다.
    - 폰트 NanumPen, 글자마다 회전 ±4°, 기준선 ±1.6px, 크기 ±7%, 줄 전체 기울기 ±1.5°, 시드는 텍스트 해시
    - 줄에 딱 맞추지 않고 너비에 따라 줄바꿈합니다.
  - 날짜 머리말도 손글씨로 쓰고, 해시태그는 스티커로 붙입니다.
  - 향수병·이름·부위 요약과 'N회' 도장을 넣습니다.

### C. 예시 기록 4건(사진 포함)
- `SprayLog`에 `photoAsset`(String?, JSON `photo_asset`)을 추가합니다. 표시 헬퍼는 MemoryImage 또는 AssetImage를 돌려줍니다. log_tile의 사진 표시도 함께 바꿉니다.
- `main()`에서 prefs 플래그 `diary_samples_seeded_v1`이 없으면 4건을 넣습니다. 테스트에는 영향이 없도록 main에서만 합니다. 설정의 '샘플 기록 넣기'(`addDemoData`)에도 넣습니다.

| id | 향수 id | 시각 | 시점 | 부위 | 태그 | 메모(30자 이하) | 사진 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| diary-sample-1 | dior_miss_dior_parfum | 3일 전 14:20 | beforeDate | neckL·wristL·wristR 각 1 | 설레임, 데이트, 카페 | 라떼 하트처럼 몽글몽글했던 데이트 ♡ | cafe_latte.jpg |
| diary-sample-2 | jm_wood_sage | 5일 전 10:30 | goingOut | collarboneL·collarboneR 각 1 | 상쾌함, 혼자 시간, 공원 | 낙엽 밟으며 걷기, 우디 향이 딱이었다 | park_autumn.jpg |
| diary-sample-3 | byredo_gypsy_water | 7일 전 17:40 | goingOut | wristL·neckR·mist 각 1 | 힐링, 여행, 바다 | 노을 보면서 한 번 더 칙칙! 바닷바람이랑 찰떡 | sea_sunset.jpg |
| diary-sample-4 | mm_lazy_sunday | 1일 전 22:40 | bedtime | chest·wristR 각 1 | 차분함, 혼자 시간 (장소 없음 → 내 방) | 담요 속 책 한 권, 잠들기 전 포근한 머스크 | room_book.jpg |

### D. 테스트 추가
- 프리셋 저장·복원
- 아바타 style JSON 호환(키 없음 → illustration)
- 택틱스 앵커 좌우 대칭, 앞모습 앵커 간격 9 이상, upper viewport 안에 있는지
- 픽셀 스프라이트가 모든 스타일·헤어·의상·앞뒤 조합에서 비어 있지 않은지
- 장소 매핑
- HandwrittenText 줄바꿈
- 예시 기록 시드가 한 번만 들어가는지

### E. 마무리
1. `flutter analyze`, `flutter test`를 돌립니다.
2. 웹 미리보기에서 검수합니다. 프리셋 4종, 다이어리 4건을 스타일 3종으로, 아바타 편집기, 인체 맵을 봅니다. 창이 숨겨져 있을 때의 스크린샷 요령은 메모리의 dev-environment에 있습니다.
3. APK를 빌드합니다.
4. `docs/PHASE0_REPORT.md`에 '업데이트 3'을 쓰고, APK와 보고서를 SendUserFile로 보냅니다.
5. PC를 종료합니다(`shutdown /s /t 90`).

## 기준선(중단 시점)
- 업데이트 2까지의 상태: `flutter analyze` 0건, `flutter test` 23개 통과(이번 작업 시작 전 확인).
- 이번 프리셋 변경 뒤의 analyze·test 결과는 아래 '중단 직전 확인'에 적습니다.

## 중단 직전 확인 (2026-12-03, 5시간 사용량 약 90%)
- 완료 1: 컬러 프리셋 4종. 설정 → '앱 컬러' 2×2 카드로 고릅니다. 웹 미리보기(390×844)에서 플로럴 적용과 카드 4장 표시를 확인했습니다.
- 완료 2: 위 C(예시 기록 4건, 사진 포함).
  - 코드: `SprayLog.photoAsset`, `sprayPhotoImage()`(lib/core/photo_picker.dart), `diarySampleLogs()`, `seedDiarySamplesOnce()`(main에서 1회), 설정 '샘플 기록 넣기'에도 포함
  - 웹 기록 탭에서 사진 썸네일·태그가 보이는 것을 확인했습니다.
- 완료 3: 손글씨 한 줄 메모. `lib/widgets/handwritten_text.dart`(HandwrittenText, NanumPen, 글자별 회전·기준선·크기 흔들림)를 LogTile 메모에 적용했고, 웹에서 확인했습니다. 다이어리 카드(B)를 만들 때 이 위젯을 그대로 쓰면 됩니다.
- 검증: `flutter analyze` 0건, `flutter test` 27개 통과. 새 테스트 4개는 `test/update3_test.dart`에 있습니다(프리셋 저장·복원, 4종 강조색, 예시 기록 1회 시드, photo_asset JSON·파일 존재).
- APK: `build\app\outputs\flutter-apk\app-arm64-v8a-release.apk`(split-per-abi 빌드)
- 남은 일:
  - A: 아바타 스타일 2종
  - B: 기록 탭 다이어리 카드와 장소별 배경 장면. 메모 손글씨는 이미 있습니다.
  - D: A·B 관련 테스트
  - E: 미리보기 검수, APK, 보고서 '업데이트 3', PC 종료
