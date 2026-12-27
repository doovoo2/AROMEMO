# 느린 화면과 중복 코드·앱 크기 진단 — ChatGPT 6.3 Astra

## 한 줄 결론

기준 커밋 `ab1be4f`에서 출시를 막을 성능 문제는 확인되지 않았다. 무료 샘플을 담는 경로를 먼저 맞추고 첫 검색과 앱 복귀 속도를 실기기에서 확인할 만하다.

## 문제 목록

| 번호 | 등급 | 근거 | 무엇 | 어디(파일:줄 또는 화면) | 작업량 |
| --- | --- | --- | --- | --- | --- |
| 3-01 | P2 | 재현함 | 첫 검색에서 2,000종을 훑은 뒤 일치한 향수의 순위용 표까지 한 번에 만든다 | lib/features/start/start_screen.dart:177–199, lib/data/models.dart:319–425 | 보통 |
| 3-02 | P2 | 재현함 | 같은 날 아무것도 바뀌지 않아도 앱으로 돌아올 때 캐릭터와 스티커를 다시 센다 | lib/state/diary_prompts.dart:6–9,233–240, lib/state/sticker_book.dart:4–18,43–60 | 보통 |
| 3-03 | P2 | 재현함 | 기록이 많으면 1주일 통계에서 날짜를 거르는 비용이 전체 기간 집계보다 크다 | lib/data/scent_stats.dart:196–210, lib/features/history/scent_stats_sheet.dart:77–95 | 작음 |
| 3-04 | P2 | 재현함 | 고정된 로고 문구에 글꼴 두 벌 전체가 들어간다 | pubspec.yaml:107–116, lib/widgets/brand_wordmark.dart:30–59,95–105 | 작음 |
| 3-05 | P2 | 재현함 | 이름만 다른 같은 병 그림 14개가 추가로 묶인다 | assets/bottles/, lib/widgets/perfume_image.dart:1707–1718 | 작음 · 출시 뒤 |
| 3-06 | P2 | 재현함 | 본품 5병을 담으면 무료 샘플 칸이 비어 있어도 새 향수 담기에서 PRO 화면이 열린다 | lib/features/catalog/add_perfume_screen.dart:40–47, lib/widgets/collection_toggle.dart:15–26, lib/features/start/start_screen.dart:108–126 | 보통 |

작음은 반나절, 보통은 1~3일이다. 걸린 시간은 Windows PC에서 Flutter 디버그 모드로 쟀다. P0·P1은 없었다. 휴대폰에서 프레임이 끊긴다는 판정은 하지 않았다.

## 문제별 설명

### 3-01 첫 검색에서 이름 순위용 표를 만든다

- 시작 화면에서 ‘로’를 입력하면 2,000종 중 1,418종을 찾는다. 새 프로세스에서 첫 1회 필터 86.39ms, 기본순 묶기와 순위 매기기 40.83ms였다. 같은 검색 전체는 준비 3회 뒤 9회 중앙값 2.51ms였다. 별도 프로세스의 기록 0건 첫 화면에서 입력 콜백을 직접 부른 뒤 첫 프레임까지는 첫 ‘로’ 315.95ms, ‘로즈’를 거쳐 다시 ‘로’ 61.18ms였다. 이 두 화면 시간에는 화면 구성과 디버그 코드 첫 실행 비용도 들어 있다.
- 12월 18일에 알려진 첫 검색 필터 비용과 구분해야 한다. 12월 25일 추가한 `rankByQuery`가 일치 항목마다 처음으로 `_exactHay`와 `_wordHay`를 만든다. 첫 화면과 향수 추가 화면도 이 작업을 동기 실행한다. 향수 탭은 `catalog_screen.dart:88–139`에서 같은 조건이면 결과를 재사용하고, 기본순만 `catalog_sort.dart:125–127`을 거친다. 두 번째 글자부터 계속 2,000종의 표를 만들지는 않는다.
- 첫 실행 비용을 분리하려고 매회 향수 2,000종만 새 객체로 복사했다. 공통 단어 표는 남겨 두고 준비 1회 뒤 5회 중앙값을 냈다. ‘로’ 필터만 23.29ms, 그 결과 1,418종에 `rankByQuery`만 23.46ms였다. 복사 시간은 뺐다. 일기 기록 수와 무관한 계산이다. `lib/features/catalog/add_perfume_screen.dart:74–78`에서도 필터 뒤 순위를 매긴다.
- 실기기에서 첫 글자 지연이 확인되면 검색창에 초점을 둔 뒤 남는 시간에 작은 묶음으로 이름 색인을 준비한다. 입력하면 준비를 중단하고 이미 만든 표를 재사용한다. 검색하지 않는 사람의 시작 시간과 메모리 사용이 늘 수 있어 앱 시작과 동시에 전부 만들지 않는다.

### 3-02 앱에 돌아올 때 매번 지난 기록까지 다시 센다

- 홈에서 잠시 다른 창을 보고 같은 날 돌아온 상황을 5회씩 흉내 냈다. 100건 2.96ms, 3,000건 28.15ms였다. 가장 최근 기록을 같은 값으로 갱신한 뒤 첫 프레임도 10.02ms와 37.36ms였다. 각 값은 5회 중앙값을 3세트에서 다시 중앙값으로 낸 것이다. 별도 3,000건 홈 테스트에서 기록 변경 없이 복귀한 5회 모두 캐릭터 5회, 스티커 진척도 5회가 새로 발행됐다.
- `app_shell.dart:361`이 스티커북을 듣고 `home_screen.dart:613–615`도 이를 읽는다. 앱 복귀 때 두 계산이 모두 무효가 된다. 3,000건에서 캐릭터 결과가 49개였고 `lib/data/scent_character.dart:460–465,506–521`의 월별 계산은 다음 달 기록까지 계속 훑는다. `stickers.dart:351–354,373,465–473`은 다시 시간순으로 정렬하고 매 기록에서 캐릭터 목록을 찾는다. 이번 입력에서 이 한 부분은 3,000×49개 후보를 검사하는 구조다. 스티커북 자체를 열 때는 이미 계산한 결과를 쓴다.
- 먼저 입력이 같고 날짜 경계나 미래 기록의 유효 시각을 지나지 않았을 때 결과를 재사용한다. 이후 필요하면 날짜순 기록과 캐릭터 목록을 한 방향으로 함께 읽는다. 과거 기록 수정·삭제, 복원, 날짜·시간대 변경, PRO 전환, 월초와 첫 15번째 기록을 놓치면 잘못된 스티커를 줄 수 있으므로 전후 결과를 비교한다.

### 3-03 짧은 기간 통계의 날짜 비교

- 통계에서 주간을 열면 100건 1.63ms, 3,000건 47.70ms였다. 같은 3,000건의 전체 집계는 16.71ms였다. 전체 기간은 날짜 검사를 건너뛴다. 나머지는 제외할 옛 기록에도 건마다 현지 자정의 날짜 객체를 만든다.
- 주간 필터만 떼어 같은 입력을 비교했다. 건마다 자정을 만들 때와 시작일 이상·내일 자정 미만으로 거를 때가 각각 100건에서 1.28ms와 0.02ms, 3,000건에서 34.65ms와 0.07ms였다. 준비 3회 뒤 9회 중앙값이다. 두 방식은 이 현지 시각 표본에서 같은 목록을 돌려줬다. 통계 화면 전체의 개선폭은 아직 모른다.
- 통계 창은 같은 날 같은 조건의 계산을 보관한다. 처음 열거나 기간을 바꾸면 다시 계산한다. 시작일과 다음 날 경계를 한 번만 구해 비교하거나 연·월·일 숫자를 비교하면 된다. 달력 날짜와 24시간은 다를 수 있으므로 자정·월말·일광절약시간과 미래 기록을 검증한다. 12월 16일에 보류한 통계 전반의 재설계는 권하지 않는다.

### 3-04 고정 문구 글꼴

- 로고의 Montserrat는 ‘AROMEMO’, Allura는 ‘My Fragrance Diary’에만 쓰인다. 시작 그림 `app_splash_overlay.dart:188–219`, 로그인 `login_screen.dart:302–305`, 통계 `scent_stats_sheet.dart:664–670`도 확인했다.
- 테스트 번들의 두 파일은 각각 744,936바이트와 246,632바이트다. SDK의 `font-subset`으로 임시 복사본에 필요한 글자만 남기니 8,752바이트와 4,216바이트였다. 줄어드는 원본 크기는 **978,600바이트**다. Montserrat에 공백과 줄임표도 남겼다. 각 파일 1회 측정 후 새 사본을 1회 더 만들어 두 파일 모두 처음과 해시가 같은지 확인했다.
- 두 고정 문구와 글꼴 고지를 유지하고 글꼴 이름 관련 조건을 확인한 뒤 원본은 제작용으로 보관한다. 굵기 500·600, 영문 필기체 연결과 자간, 공유 카드 출력을 비교한다. 문구가 바뀌면 글자를 다시 넣어야 한다. 사용자가 직접 쓰는 일기용 NanumPen은 줄이지 않는다.

### 3-05 병 그림의 바이트 중복 — 출시 뒤

- 2,000종의 실제 `bottleAssetPathFor` 경로는 1,683개다. 쓰지 않는 병 파일은 없었다. 전체 에셋을 SHA-256으로 1회 묶고 바이트도 직접 비교해 보니 동일한 병 파일 18개가 4묶음이었다. 묶음당 하나만 남기면 14개, **187,940바이트**가 줄어든다.
- 대표 파일명 앞부분별로 `b25_fm_geranium_pour_monsieur` 2개 중 1개 15,248바이트, `b25_ll_ambrette_9` 10개 중 9개 119,592바이트, `b25_nf_in_the_shower` 4개 중 3개 39,120바이트, `b25_sw_6am` 2개 중 1개 13,980바이트다.
- `lib/core/hidden_bottles.dart:8–14`, `lib/widgets/perfume_image.dart:1707–1718,1810–1812`를 확인했다. 같은 그림이라도 숨김 설정은 향수 ID나 병 키로 독립 적용된다. `isBottleHidden`이 확인한 뒤에만 공통 파일을 찾도록 하고, 그림을 다시 그릴 때에는 별도 파일로 돌린다. 키까지 하나로 합치면 다른 향수도 함께 숨겨질 수 있다. 절약량이 작아 출시 전에 경로를 바꿀 이유는 약하다.

### 3-06 본품과 샘플을 고르는 동작이 화면마다 다르다

- 무료 사용자로 본품 5병, 샘플 0개를 둔 뒤 향수 추가에서 처음 보는 향수의 ‘담기’를 눌렀다. 종류를 지정하면 샘플로 담을 수 있는 상태였지만 화면에는 PRO 안내가 떴고 컬렉션은 5병 그대로였다. Windows 위젯 테스트, 기록 3,000건, 이 조작 1회다. 결제 기능은 껐다.
- `lib/state/providers.dart:455–476`, `lib/data/pro_membership.dart:140–150`은 본품과 샘플 한도를 따로 검사한다. 종류를 넘기지 않으면 이전 설정, 새 향수라면 본품을 쓴다. 문제는 추가 화면 7줄(40–46), 직접 등록 `custom_perfume_screen.dart:172–185` 14줄, 공통 버튼 `collection_toggle.dart:20–23` 4줄에서 각각 종류를 빼고 판단한다는 점이다. 향수 탭의 ‘+’가 재현한 화면을 연다(`catalog_screen.dart:319–325`). 상세 화면의 종류 변경 카드는 담은 뒤에만 보인다(`perfume_detail_screen.dart:155–159,332–340`, `my_bottle_card.dart:80,148`). 상세의 아래 버튼도 `add(id)` 실패 후 `record_gate.dart:23–35`에서 같은 기본 종류를 검사한다. 이전에 샘플이었던 향수를 다시 담는 경우에는 이전 종류가 남아 있다.
- 첫 화면 직접 등록은 별도의 19줄(`start_screen.dart:108–126`)에서 본품 자리가 없으면 샘플을 선택한다. 일반 타일은 본품 한도를 알리고 선택된 항목에서만 종류를 바꾼다(77–93, 740–749). 첫 화면에서 여섯 번째 본품을 막고 안내만 하는 것은 기존 테스트(`test/n2_part1_data_and_flows_test.dart:332–358`)가 보장하는 동작이다.
- 위 네 곳의 44줄 중 종류와 여유 칸을 판단하는 부분만 공유한다. 44줄 전부를 없앨 수 있다는 뜻은 아니다. 본품이 가득 차도 새 향수에 ‘샘플로 담기’를 직접 고를 길을 두고 한도 검사를 다시 한다. 임의로 샘플을 선택하면 본품이 10ml 이하로 잘못 저장될 수 있다. 기존 종류 유지, 본품 5병과 샘플 3개 각각의 한도, 첫 화면의 결제창 없는 안내도 함께 검사한다.

## 보았지만 문제없던 곳

### 측정 범위와 결과

기록 100건과 3,000건은 12시간 간격으로 5종을 번갈아 썼다. 기록마다 아바타·기분·목적·장소·메모·날씨를 넣었고 사진은 없다. Windows PC에서 한국어, 411×891, 픽셀 배율 1, 무료 상태로 재었다. 별도 표시가 없으면 ms다. 숫자가 작을수록 짧다. 저장소의 앱 코드는 변경하지 않았다. 12월 28일 임시 측정 테스트 5개를 나눠 실행했고 최종 결과는 5개 통과, 건너뜀 0개, 실패 0개다. 처음에는 임시 코드의 잘못된 정리 함수와 아바타 로딩 대기를 수정해 해당 테스트를 재실행했다.

| 항목 | 100건 | 3,000건 |
| --- | ---: | ---: |
| SQLite 파일 다시 열기와 설정 적용 | 10.21 | 100.46 |
| 기록 JSON 읽기만 | 4.08 | 78.98 |
| 앱 위젯 시작 → 홈 첫 프레임 | 55.54 | 98.96 |
| 향수 탭 첫 방문 | 41.05 | 43.45 |
| 향수 목록 스크롤 1프레임 | 1.72 | 1.94 |
| 검색 ‘로’와 ‘로즈’ 교대 1회 | 17.61 | 18.95 |
| 기록 탭 첫 방문 | 31.84 | 74.36 |
| 책장 넘김 1프레임 | 1.40 | 1.63 |
| 오늘 / 향수 / 기록 다시 방문 | 10.84 / 10.51 / 7.63 | 13.37 / 10.12 / 8.22 |
| 기록 시트 열기 | 53.63 | 53.78 |
| 키보드 이동 1프레임 | 8.88 | 9.20 |
| 주간 통계 창 / 스티커북 / 캐릭터 열기 | 32.05 / 73.40 / 59.45 | 70.02 / 76.62 / 60.76 |
| 아바타 편집 열기 / 설정 열기 | 28.28 / 42.11 | 29.90 / 40.38 |
| 캐릭터 계산 / 스티커 계산만 | 0.75 / 1.43 | 16.25 / 20.70 |
| 1주 / 이번 달 / 3개월 / 전체 통계 계산만 | 1.63 / 2.15 / 2.59 / 1.38 | 47.70 / 47.77 / 51.85 / 16.71 |

- 화면은 첫 100건으로 예열한 뒤 3,000건과 100건을 번갈아 각 3회 재서 중앙값을 썼다. 스크롤은 85씩 26회 이동, 검색은 입력 콜백 10회, 책장은 한 장에 29프레임, 키보드는 15프레임씩 왕복, 복귀와 갱신은 5회씩이다. 각 회의 중앙값을 다시 비교했다. 첫 검색 준비 비용은 0건 시작 화면에서 이미 썼으므로 향수 탭 검색 표에는 반복 비용이 잡힌다. 탭과 시트는 첫 프레임까지 재고 애니메이션이 끝나도록 시간을 진행한 뒤 다음 작업을 했다. 책장을 한 장 넘긴 것을 확인했다. 키보드 30프레임 중 본문의 `BodyMap` 위젯 교체 1회를 확인했다. 이는 본문 전체의 렌더링 횟수를 뜻하지 않는다.
- 계산은 3회 준비 뒤 9회 중앙값이다. SQLite는 합성 데이터로 파일을 채우고 닫은 뒤 1회 준비, 5회 중앙값이다. JSON 시간은 DB 시간과 겹친다. 화면은 이미 읽힌 목록을 메모리로 제공했다. 각각 별도 측정이므로 합쳐서 기기 시작 시간으로 보지 않는다.
- `main.dart`는 환경 설정을 읽는 동안 사용 기록 세션과 유리 효과를 준비하고, 기기 키와 저장소를 함께 준비한 뒤 앱을 시작한다. 위젯 테스트에서 꺼지는 시작 그림은 코드상 1,580ms 뒤 420ms 동안 사라진다. `app_shell.dart:412–425`는 들른 탭만 유지하고 가려진 탭의 움직임을 끈다. 책장 내용은 `diary_book.dart:252–262,316–340`에서 움직임 바깥에 만든다. 첫 기록 탭 방문은 기록별 정렬, 날짜 묶음, 하루 문구 생성까지 포함하지만 `history_screen.dart:67–84`에서 결과를 보관하므로 책장을 넘길 때 같은 일을 반복하지 않았다.
- 샘플을 다 썼는지 확인하는 `lib/data/bottle_supply.dart:349–368`은 샘플마다 기록을 본다. 카탈로그 앞에서부터 샘플 3개를 둔 계산은 100건과 3,000건에서 각각 0.13ms와 0.18ms였다. 15개면 0.17ms와 1.30ms, 100개면 0.55ms와 6.78ms였다. 준비 3회, 각 9회 중앙값이다. 측정용 5종과 샘플의 일치 수를 고정하지 않아 모든 기록이 샘플인 경우까지 대표하지 않는다.

### 아바타와 유리 효과 재검토

- **아바타의 움직임만으로 매번 다시 그린다는 증거는 없었다.** Windows PC, 3,000건, 기본 아바타, 홈 108×216, 배율 1에서 로딩이 끝난 뒤 그리기 함수를 1회 직접 호출하니 그림 명령 12번과 임시 그림판을 여는 `saveLayer` 2번이었다. 옷을 그림자와 본체로 두 번 그리므로 그림 파일 수와 호출 수는 다르다. 이어서 16ms씩 60프레임을 진행한 1회 관찰에서 위치는 29번 바뀌고 그림 명령이 들어 있는 `PictureLayer`는 0번 교체됐다. 이전 12월 22일 P4에서 우려한 기기 그래픽 처리량은 이 결과만으로 알 수 없다.
- `lib/widgets/paper_doll_avatar.dart:386–409,500–609`에서 앞뒤와 선택한 모습에 따라 최대 13개 그림을 요청하며, 완성된 그림은 별도 그리기 경계에 둔다. `home_screen.dart:421–437`과 `avatar_editor_screen.dart:819–856`에서 바깥쪽만 움직인다. `gentle_loop.dart:12–50`은 초당 약 30번, 3주기 뒤 멈춘다. 같은 너비에 배율 3을 가정하면 384×768 그림 1장의 색상 데이터는 약 1.125MiB다. 앱 자체 보관 한도 48MiB 바깥에도 사용 중인 그림과 그래픽 메모리가 있다(`paper_doll_avatar.dart:208–245,429–436`). 미리 한 장으로 합치는 변경은 메모리와 교체 때 비용이 늘 수 있어 실기기 근거가 생긴 뒤로 미룬다.
- **유리 효과만의 메모리 사용량은 미확인이다.** `lib/state/providers.dart:640–648`에서 표준·최소를 선택한다. 공통 시트의 흐림 값은 13.5이며 열 때의 설정을 쓴다(`glass_sheet_style.dart:8–31`). 큰 제목의 흐림은 최소 모드에서 빠진다(`large_title_header.dart:22–36`). 설치된 `liquid_glass_widgets 1.24.0`의 `lib/widgets/shared/lightweight_liquid_glass.dart:849–899`에서 셰이더 준비 상태에 따라 처리 경로가 바뀐다. `adaptive_glass.dart:936–967`에서는 최소 모드도 고정된 표면 등에 흐림이 남을 수 있다. 이전 갤럭시 홈 약 505MB는 다른 커밋 `0383e84`의 전체 그래픽 수치다(`docs/briefs/2026-12-27-sticker-book.md:84`). 이를 유리 효과의 비용으로 돌릴 수 없다.
- `main.dart:58–65`의 사전 읽기 제한과 설치 파일 크기도 구분했다. 이 패키지의 `pubspec.yaml:55–61`에 든 셰이더 6개는 PC 테스트 번들에서 합계 1,217,040바이트였다(기록 무관, 1회). `lib/liquid_glass_setup.dart:125–126`의 설정은 시작 때 읽을 대상을 정한다. 모바일 빌드의 크기와 실행 중 사용 여부를 확정하지 못해 제거 후보에서 뺐다.

### 중복 코드와 사용 여부

- `lib`의 Dart 파일 224개를 대상으로 주석을 걷어 낸 뒤 파일명과 클래스·열거형·믹스인 이름을 대조했다. 진입점 `main.dart` 외에 참조가 없는 파일명이나 선언 한 번만 등장한 타입은 없었다. 문자열, 같은 이름, 생성 코드, 서로만 참조하는 경우를 구분하기 어려워 쓰지 않는 코드가 전혀 없다고 단정할 수는 없다.
- 7줄 이상 같은 곳을 대조했다. 예를 들어 `features/record/ask_time_sheet.dart:127–142`와 `features/settings/notification_settings_group.dart:271–286`의 16줄은 화면 여백과 제목을 넣는 공통 배치다. 시간 선택 부품은 이미 `lib/widgets/time_wheel.dart`를 함께 쓴다. 같은 줄이 있다는 이유만으로 합치면 서로 다른 화면의 수정 범위가 커진다. 실제로 판단이 달라지는 경로는 3-06에 담았다.
- `lib/widgets/signature_watercolor_avatar.dart` 2,131줄은 현재의 종이인형에 쓰는 옷·머리 목록과 예전 저장값에 연결된다. 이름만 보고 지우면 안 된다. `record_sheet.dart` 1,720줄, `scent_share_sheet.dart` 1,622줄, `drift_diary_store.dart` 1,581줄도 이름 변경·분리로 확인할 수 있는 설치 크기 절감은 없다. 구조 정리는 출시 뒤로 미룬다.
- 모든 의상과 성별별 머리·얼굴·안경, 앞뒷모습을 조합해 실제 그림 경로를 모았다. 아바타 641개와 스티커 49개 모두 적어도 한 번 참조됐다. 병 1,683개도 모두 쓰였다. 현재 그림을 기준으로 파일 대조를 각 1회 했다.

### 설치 크기에 들어가는 파일

테스트 번들의 에셋 2,532개, 48,901,553바이트는 원본과 파일별로 모두 일치했다. Windows PC에서 기록 수와 무관한 파일별 크기를 비교했다. 압축 참고값은 같은 파일을 각 1회 DEFLATE 수준 6으로 따로 압축한 차이다. 그림은 이미 압축된 WebP라 이 과정을 거치면 오히려 조금 커진다.

| 항목 | 원본 절감량(바이트) | 압축한 경우의 참고 차이(바이트) |
| --- | ---: | ---: |
| 로고 두 글꼴 | 991,568 − 12,968 = 978,600 | 414,437 − 7,917 = 406,520 |
| 중복 병 그림 14개 | 187,940 | 188,010 |
| 합계 | **1,166,540** | **594,530** |

빌드가 실제로 어떤 파일을 압축하는지와 설치 시 저장 방식에 따라 기기에서의 절감량이 달라진다. 두 숫자를 설치 크기 증감의 상·하한으로 쓸 수는 없다.

## 확인하지 못한 것

- Android·iOS 실기기, 운영 서비스, 실제 키 저장소와 OS 키보드, GPU 처리 시간, 실제 설치 크기와 스토어 다운로드 크기는 확인하지 않았다. 전체 테스트 및 전체 정적 분석은 이번 진단 범위 밖이다.
- DB와 화면을 따로 재어 실제 시작 전체 시간은 알 수 없다. 사진이 많은 일기, 여러 언어, 저사양 기기, 폴더블, 시간대 변경, 파일 축소 뒤의 글꼴 모양도 미확인이다. 12월 22일 이전 버전을 같은 환경에서 다시 재지 않았으므로 앞뒤 속도 차이는 단정하지 않는다.
- 후속 측정은 Android 중급기·갤럭시 S26 Ultra·iPhone의 프로필 빌드에서 같은 합성 기록 100건과 3,000건으로 한다. 앱 완전 종료 후 첫 화면과 조작 가능한 시각, 같은 날 복귀, 첫 검색과 반복 검색, 키보드, 책장, 아바타 옷 교체를 따로 기록한다. 처음 1회와 반복 5회 이상을 나누고 Flutter DevTools에서 화면 구성 및 그래픽 처리 시간의 중앙값과 95백분위, 주사율별 한 프레임 시간(60Hz 약 16.7ms, 120Hz 약 8.3ms)을 넘는 횟수를 비교한다.
- 같은 해상도·주사율에서 표준과 ‘화면 효과 줄이기’를 번갈아 켜고 시트를 다시 연다. 홈에서 20초 대기, 설정·기록 시트와 아바타 편집 열고 닫기 10회, 홈 복귀 20초 뒤를 비교한다. Android는 `adb shell dumpsys meminfo com.aromemo.app`의 Graphics와 TOTAL PSS, iOS는 Instruments로 반복 때 계속 늘어나는지 본다. 이 비교로 두 설정의 차이는 알 수 있지만 유리 효과 전체를 분리하려면 효과를 전부 뺀 비교 빌드도 필요하다.
- 설치 차이는 같은 기종·아키텍처·출시 옵션에서 원본과 변경본을 각각 만들어 앱에 포함된 해당 파일을 비교하고 OS의 앱 용량에서 데이터와 캐시를 뺀 값도 대조한다. 사용자 폰의 삭제·초기화 없이 별도 시험용 환경을 쓴다.

## 부록 — 임시 측정 코드

별도 테스트 폴더에서 동일한 pubspec과 잠금 파일, 에셋 사본 및 이미 설치된 패키지 목록으로 실행했다. 앱 패키지 경로만 기준 커밋의 lib로 연결했다. 실제 서비스와 사용자의 저장소는 열지 않았다. 첫 검색 화면 측정은 검색 표를 먼저 만들지 않도록 ui만 새 프로세스에서 실행한다.

### 위젯·계산·저장소 테스트

아래 파일은 워크트리 안의 `test/_audit_tmp/test/probe_test.dart`에만 두고 `test/_audit_tmp`에서 실행했다. 패키지 목록의 앱 항목은 `rootUri: ../../../`, `packageUri: lib/`이다. 직접 쓴 데이터베이스는 이 임시 폴더에만 생성했다. 테스트가 끝나면 측정 파일과 함께 정리하는 방식이다. 아래는 이름별로 분리해 다시 실행하는 명령이다.

```powershell
flutter test --no-pub --reporter expanded test/probe_test.dart --plain-name 'math'
flutter test --no-pub --reporter expanded test/probe_test.dart --plain-name 'db'
flutter test --no-pub --reporter expanded test/probe_test.dart --plain-name 'ui'
flutter test --no-pub --reporter expanded test/probe_test.dart --plain-name 'extra filters'
flutter test --no-pub --reporter expanded test/probe_test.dart --plain-name 'extra avatar'
```

```dart
import 'package:flutter/rendering.dart'
    show RenderRepaintBoundary, Layer, OffsetLayer, PictureLayer;
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/paper_doll_manifest.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:fragrance_diary/widgets/signature_watercolor_avatar.dart';
import 'package:fragrance_diary/widgets/paper_doll_avatar.dart';

import 'dart:io';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/auth/firebase_auth_backend.dart';
import 'package:fragrance_diary/core/hidden_bottles.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/character/scent_character_screen.dart';
import 'package:fragrance_diary/features/history/diary_book.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/features/stickers/sticker_book_screen.dart';
import 'package:fragrance_diary/state/ads_controller.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';

final now = DateTime.now();
final ids = CollectionController.defaults;
final byId = {for (final p in sampleCatalog) p.id: p};
List<SprayLog> sample(int n) => List.generate(
  n,
  (i) => SprayLog(
    id: 's$i',
    perfumeId: ids[i % 5],
    sprayedAt: now.subtract(Duration(hours: 12 * i + 1)),
    occasion: Occasion.beforeWork,
    points: const {BodyPart.wristL: 2},
    avatar: const Avatar(),
    tags: const ['행복함', '출근·업무', '카페'],
    memo: '아침의 향기',
    weatherKind: 'clear',
    weatherTempC: 7,
  ),
);
double timed(void Function() f) {
  final w = Stopwatch()..start();
  f();
  return w.elapsedMicroseconds / 1000;
}

String median(List<double> xs) {
  xs.sort();
  return xs[xs.length ~/ 2].toStringAsFixed(2);
}

String bench(void Function() f) {
  for (int i = 0; i < 3; i++) {
    f();
  }
  return median(List.generate(9, (_) => timed(f)));
}

Future<double> elapsed(Future<void> Function() f) async {
  final w = Stopwatch()..start();
  await f();
  return w.elapsedMicroseconds / 1000;
}

class NoBilling extends BillingController {
  @override
  BillingState build() => const BillingState(connection: BillingConnection.disabled);
  @override
  Future<void> refresh({bool paywall = false}) async {}
}

class Memory extends PrefsDiaryStore {
  Memory(super.prefs, this.list);
  List<SprayLog> list;
  @override
  List<SprayLog> readLogs() => list;
  @override
  void writeLogs(List<SprayLog> next) {
    list = next;
  }
}

void main() {
  WeatherController.autoFetch = false;
  test('math', () {
    expect(sampleCatalog.length, 2000);
    for (final q in ['로', '로즈', 'a', 'oud', '샤넬']) {
      late List<Perfume> m;
      void filter() {
        m = sampleCatalog.where(Perfume.matcher(q)).toList();
      }

      void rank() {
        organizeCatalog(m, sort: CatalogSort.defaultOrder, query: q);
      }

      final f = timed(filter), r = timed(rank);
      print(
        'query $q n=${m.length} first filter=$f rank=$r warm=${bench(() {
          filter();
          rank();
        })}',
      );
    }
    final paths = {for (final p in sampleCatalog) ?bottleAssetPathFor(p)};
    print(
      'bottles=${paths.length} leftover=${Directory("assets/bottles").listSync().whereType<File>().where((f) => !paths.contains(f.path.replaceAll("\\", "/"))).toList().take(12)}',
    );
    for (final n in [100, 3000]) {
      final logs = sample(n);
      final t = characterTimeline(logs, byId, now);
      final jsons = [for (final l in logs) jsonEncode(l.toJson())];
      print(
        '$n decoded=${bench(() {
          for (final j in jsons) {
            SprayLog.fromJson(jsonDecode(j));
          }
        })} timeline=${bench(() => characterTimeline(logs, byId, now))} results=${t.results.length} sticker=${bench(() => stickerProgress(logs: logs, byId: byId, collection: ids.toSet(), bottles: {}, combos: [], verdicts: 0, characters: t, pro: const ProState(), now: now))}',
      );
      for (final r in StatsRange.values) {
        print(
          '$n $r ${bench(() => computeScentStats(logs: logs, catalogById: byId, ownedIds: ids.toSet(), range: r, now: now))}',
        );
      }
    }
  });
  test('db', () async {
    for (final n in [100, 3000]) {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final d = Directory.current.createTempSync('db');
      Future<DriftDiaryStore> open() => DriftDiaryStore.open(
        db: DiaryDatabase(NativeDatabase(File('${d.path}/test.sqlite'))),
        photoDir: Directory('${d.path}/photos'),
        legacyPrefs: prefs,
      );
      var s = await open();
      s.writeLogs(sample(n));
      s.writeCollection(ids.toSet());
      await s.flush();
      await s.close();
      final times = <double>[];
      for (int i = 0; i < 6; i++) {
        final ms = await elapsed(() async {
          s = await open();
          await s.applyRestoredSettings(prefs);
        });
        expect(s.readLogs().length, n);
        if (i > 0) times.add(ms);
        await s.close();
      }
      print('$n DB open=${median(times)} $times');
    }
  });
  testWidgets('ui', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(411, 891);
    addTearDown(t.view.reset);
    Future<void> tick([int ms = 16]) => t.pump(Duration(milliseconds: ms));
    Future<void> settle() async {
      await tick();
      await tick(850);
      await tick(850);
    }

    Future<void> many(String name, int n, void Function(int) act) async {
      final xs = <double>[];
      for (int i = 0; i < n; i++) {
        xs.add(
          await elapsed(() async {
            act(i);
            await tick();
          }),
        );
      }
      final first = xs.first;
      print('$name median=${median(xs)} first=$first max=${xs.last}');
    }

    NavigatorState nav() => t.state<NavigatorState>(find.byType(Navigator).first);
    BuildContext ctx() => nav().overlay!.context;
    Future<void> close() async {
      nav().pop();
      await settle();
    }

    Future<void> once(String name, void Function() act) async {
      final ms = await elapsed(() async {
        act();
        await tick();
      });
      print('$name=$ms');
      await settle();
    }

    for (final n in [0, 100, 3000, 100, 3000, 100, 3000, 100]) {
      SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
      final prefs = await SharedPreferences.getInstance();
      final store = Memory(prefs, sample(n));
      if (n == 0) store.writeCollection({});
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          diaryStoreProvider.overrideWithValue(store),
          authBackendProvider.overrideWithValue(const FirebaseAuthBackend.unavailable()),
          authReadyProvider.overrideWithValue(true),
          billingProvider.overrideWith(NoBilling.new),
          adsEnabledProvider.overrideWithValue(false),
          hiddenBottlesProvider.overrideWith((_) async => <String>{}),
        ],
      );
      final ms = await elapsed(
        () => t.pumpWidget(
          UncontrolledProviderScope(
            container: c,
            child: FragranceDiaryApp(showStartOverride: n == 0),
          ),
        ),
      );
      print('$n boot=$ms');
      await settle();
      if (n == 0) {
        final field = t.widget<TextField>(find.byKey(const Key('start_search_field')));
        for (final q in ['로', '로즈', '로', '로즈']) {
          await once('starter $q', () => field.onChanged!(q));
        }
      } else {
        expect(c.read(logsProvider), hasLength(n));
        Future<void> tab(String label) async {
          final f = find.text(label).last;
          final pt = t.getCenter(f);
          final ms = await elapsed(() async {
            await t.tapAt(pt);
            await tick();
          });
          print('tab $label=$ms');
          await settle();
        }

        await tab('향수');
        final cat = find.byType(CatalogScreen);
        final sc = t
            .widget<CustomScrollView>(
              find.descendant(of: cat, matching: find.byType(CustomScrollView)).first,
            )
            .controller!;
        final field = t.widget<TextField>(
          find.descendant(of: cat, matching: find.byType(TextField)).first,
        );
        await many('scroll', 26, (i) => sc.jumpTo(85.0 * (i + 1)));
        sc.jumpTo(0);
        await settle();
        await many('search', 10, (i) => field.onChanged!(i.isEven ? '로' : '로즈'));
        field.onChanged!('');
        await settle();
        await tab('기록');
        final book = find.byType(DiaryBook);
        final state = t.state<DiaryBookState>(book);
        await many('page', 29, (i) {
          if (i == 0) state.turn(-1);
        });
        await settle();
        expect(t.widget<DiaryBook>(book).index, n - 2);
        await once('stats', () => showScentStatsSheet(ctx()));
        await close();
        await once('character', () => nav().push(ScentCharacterScreen.route()));
        await close();
        await tab('오늘');
        await tab('향수');
        await tab('기록');
        await tab('오늘');
        await once('sticker', () => openStickerBook(ctx()));
        await close();
        await once('settings', () => showSettingsSheet(ctx()));
        await close();
        await once('editor', () => nav().push(AvatarEditorScreen.route()));
        await close();
        await once('record', () => showRecordSheet(ctx(), initial: byId[ids.first]));
        final memo = find.descendant(
          of: find.byType(RecordSheet),
          matching: find.byType(TextField),
        );
        await t.ensureVisible(memo);
        await settle();
        await t.showKeyboard(memo);
        await settle();
        BodyMap map() => t.widget<BodyMap>(find.byType(BodyMap, skipOffstage: false).last);
        var last = map();
        int rebuilt = 0;
        final times = <double>[];
        for (int i = 1; i <= 30; i++) {
          times.add(
            await elapsed(() async {
              t.view.viewInsets = FakeViewPadding(bottom: 20.0 * (i <= 15 ? i : 30 - i));
              await tick();
            }),
          );
          if (!identical(last, map())) rebuilt++;
          last = map();
        }
        print('keyboard=${median(times)} rebuilt=$rebuilt');
        await close();
        await many('resume', 5, (i) {
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        });
        await settle();
        int count = 0;
        final sub = c.listen(stickerProgressProvider, (_, next) => count++);
        await many('edit', 5, (i) => c.read(logsProvider.notifier).update(sample(1).first));
        print('sticker updates=$count');
        sub.close();
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(const SizedBox());
      await tick(5000);
      c.dispose();
    }
  });
  test('extra filters and assets', () {
    for (final n in [100, 3000]) {
      final logs = sample(n);
      final start = DateTime(now.year, now.month, now.day - 6);
      final end = DateTime(now.year, now.month, now.day);
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      List<SprayLog> a() => logs.where((l) {
        final t = l.sprayedAt, d = DateTime(t.year, t.month, t.day);
        return !d.isAfter(end) && !d.isBefore(start);
      }).toList();
      List<SprayLog> b() => logs
          .where((l) => !l.sprayedAt.isBefore(start) && l.sprayedAt.isBefore(tomorrow))
          .toList();
      expect(b(), a());
      print('$n weekly predicate ${bench(a)} -> ${bench(b)}');
      for (final m in [3, 15, 100]) {
        final keys = sampleCatalog.take(m).map((p) => p.id).toSet();
        final settings = {for (final k in keys) k: const BottleSetting(kind: BottleKind.sample)};
        print('$n samples $m ${bench(() => endedSamples(keys, settings, logs, now))}');
      }
    }
    final paths = <String>{};
    void used(Avatar a, BodyView view) {
      final s = PaperDollSpec.of(a, view);
      paths.addAll([
        s.baseAsset,
        s.garmentAsset,
        ?s.hideAsset,
        ?s.hairBehindAsset,
        s.hairOverAsset,
        if (!s.back)
          for (final part in ['tone', 'lip', 'light', 'brow', 'ink']) s.faceAsset(part),
        if (s.layers.top) s.topAsset,
        if (s.layers.bottom) s.bottomAsset,
        ?s.glassesAsset,
      ]);
    }

    for (final p in WcStylePreset.all) {
      final a = p.toPreviewAvatar(), male = p.category.isMale;
      for (final v in [BodyView.front, BodyView.back]) {
        used(a, v);
        for (final h in WcHairstyle.forGender(male: male)) {
          used(a.copyWith(wcHairId: h.id), v);
        }
      }
      for (final f in DollFaceStyle.forGender(male: male)) {
        used(a.copyWith(faceId: f.id), BodyView.front);
      }
      for (final g in dollGlasses) {
        used(a.copyWith(glassesId: g), BodyView.front);
      }
    }
    for (final s in Sticker.values) {
      final a = s.art.split(':');
      if (a.first == 'icon') paths.add('assets/stickers/icon_${a.last}.webp');
      if (a.first == 'look')
        for (final g in ['', 'm_']) {
          paths.add('assets/stickers/look_$g${a.last}.webp');
        }
    }
    for (final kind in ['avatars', 'stickers']) {
      final disk = Directory('assets/$kind')
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => f.path.replaceAll('\\', '/'))
          .toSet();
      print('$kind total=${disk.length} missing=${disk.difference(paths)}');
    }
    final source = [for (final p in sampleCatalog) p.toJson()];
    for (int i = 0; i < 6; i++) {
      final fresh = [for (final json in source) Perfume.fromJson(json)];
      late List<Perfume> results;
      final f = timed(() => results = fresh.where(Perfume.matcher('로')).toList());
      final r = timed(() => Perfume.rankByQuery(results, '로'));
      print('fresh ${results.length} $f $r');
    }
  });
  testWidgets('extra avatar, resume, collection', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(411, 891);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryStoreProvider.overrideWithValue(Memory(prefs, sample(3000))),
        authBackendProvider.overrideWithValue(const FirebaseAuthBackend.unavailable()),
        authReadyProvider.overrideWithValue(true),
        billingProvider.overrideWith(NoBilling.new),
        adsEnabledProvider.overrideWithValue(false),
        hiddenBottlesProvider.overrideWith((_) async => <String>{}),
      ],
    );
    addTearDown(c.dispose);
    await t.runAsync(() => PaperDollSprite.precache(const Avatar(), width: 108, dpr: 1));
    await t.pumpWidget(UncontrolledProviderScope(container: c, child: const FragranceDiaryApp()));
    Future<void> settle() async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 750));
      await t.pump(const Duration(milliseconds: 750));
    }

    await settle();
    final hero = find.byWidgetPredicate((w) => w is AvatarView && w.ground);
    final painter = find.descendant(
      of: hero,
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter.runtimeType.toString() == '_DollPainter',
      ),
    );
    print('size=${t.getSize(painter)}');
    for (int round = 0; round < 6; round++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 70)));
      await t.pump(const Duration(milliseconds: 100));
    }
    final canvas = TestRecordingCanvas();
    t.widget<CustomPaint>(painter).painter!.paint(canvas, t.getSize(painter));
    final draws = canvas.invocations.where((r) => r.invocation.memberName == #drawImageRect);
    print(
      'avatar draws ${draws.length}, layers ${canvas.invocations.where((r) => r.invocation.memberName == #saveLayer).length}',
    );
    if (draws.isNotEmpty) {
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.ancestor(of: painter, matching: find.byType(RepaintBoundary)).first,
      );
      Layer? picture() => (boundary.debugLayer as OffsetLayer).firstChild;
      var prev = picture();
      expect(prev, isA<PictureLayer>());
      int changes = 0, motion = 0;
      var y = t.getTopLeft(hero).dy;
      for (int i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 16));
        if (picture() != prev) changes++;
        prev = picture();
        final next = t.getTopLeft(hero).dy;
        if (y != next) motion++;
        y = next;
      }
      print('60 frames motion=$motion picture changes=$changes');
    }
    int timeline = 0, stickers = 0;
    final sub1 = c.listen(characterTimelineProvider, (_, v) => timeline++);
    final sub2 = c.listen(stickerProgressProvider, (_, v) => stickers++);
    for (int i = 0; i < 5; i++) {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump(const Duration(milliseconds: 16));
    }
    print('5 resumes timeline=$timeline stickers=$stickers');
    sub1.close();
    sub2.close();
    final p = sampleCatalog.firstWhere((p) => !ids.contains(p.id));
    final controller = c.read(collectionProvider.notifier);
    expect(c.read(collectionProvider), ids.toSet());
    expect(controller.canAdd(p.id), false);
    expect(controller.canAdd(p.id, kind: BottleKind.sample), true);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(AddPerfumeScreen.route());
    await settle();
    final row = find.ancestor(
      of: find.byWidgetPredicate((w) => w is PerfumeImage && w.perfume.id == p.id),
      matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_ResultRow'),
    );
    await t.tap(find.descendant(of: row, matching: find.text('담기')));
    await settle();
    expect(
      find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PaywallSheet'),
      findsOneWidget,
    );
    expect(c.read(collectionProvider), ids.toSet());
    print('5 full + 0 samples: canAddAsSample true, add opened paywall');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}

```

### 파일 크기 및 사용 여부를 대조한 코드

아래 PowerShell과 Node.js 코드는 워크트리 루트에서 임시 폴더의 앱 테스트 번들을 만든 뒤 쓴다. 글꼴 축소는 사본에서만 한다.

```powershell
$tool = Join-Path (Split-Path (Get-Command dart).Source) 'cache/artifacts/engine/windows-x64/font-subset.exe'
$subset = @{'Montserrat-Variable'='AROMEMO …';'Allura-Regular'='My Fragrance Diary'}
foreach ($name in $subset.Keys) {
  $codes = ($subset[$name].ToCharArray() | ForEach-Object { [int]$_ } | Sort-Object -Unique) -join ' '
  $codes | & $tool "test/_audit_tmp/$name.ttf" "assets/fonts/$name.ttf"
}
```

```js
const fs=require('fs'),crypto=require('crypto'),z=require('zlib');
const walk=p=>fs.readdirSync(p,{withFileTypes:true}).flatMap(e=>e.isDirectory()?walk(p+'/'+e.name):[p+'/'+e.name]);
const files=walk('assets'),lib=walk('lib').filter(f=>f.endsWith('.dart'));
const size=f=>fs.statSync(f).size,sum=xs=>xs.reduce((s,f)=>s+size(f),0);
const groups=Object.values(Object.groupBy(files,f=>crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex'))).filter(g=>g.length>1);
console.log(files.length,sum(files));
for(const g of groups) console.log(g.length,g[0],size(g[0]),sum(g.slice(1)),g.every(f=>fs.readFileSync(f).equals(fs.readFileSync(g[0]))));
const dupe=groups.flatMap(g=>g.slice(1));
const orig=['Montserrat-Variable.ttf','Allura-Regular.ttf'].map(f=>'assets/fonts/'+f);
const mini=orig.map(f=>'test/_audit_tmp/'+f.split('/').at(-1));
const deflate=xs=>xs.reduce((s,f)=>s+z.deflateRawSync(fs.readFileSync(f),{level:6}).length,0);
console.log(sum(orig),sum(mini),sum(dupe),deflate(orig),deflate(mini),deflate(dupe));
console.log('bundled',files.every(f=>fs.readFileSync(f).equals(fs.readFileSync('test/_audit_tmp/build/unit_test_assets/'+f))));
const src=lib.map(f=>fs.readFileSync(f,'utf8'));
const all=src.join('\n').replace(/\/\/[^\n]*/g,'').replace(/\/\*[\s\S]*?\*\//g,'');
let syms=Object.groupBy(all.match(/[A-Za-z_]\w*/g),s=>s);
console.log('classes once', [...all.matchAll(/\b(?:class|enum|mixin)\s+([a-zA-Z_]\w*)/g)].map(m=>m[1]).filter(n=>syms[n].length==1).slice(0,50));
console.log('lib',lib.length);
console.log('no importer',lib.filter(f=>!all.includes(f.split('/').at(-1))));
for(const g of ['assets/bottles/','assets/avatars/','assets/stickers/'])console.log(g,files.filter(f=>f.startsWith(g)).length);
```
