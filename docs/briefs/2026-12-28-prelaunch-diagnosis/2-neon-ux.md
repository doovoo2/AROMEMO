# 기록 추가·검색·수정 흐름 진단 — Antigravity Neon

> 기준 커밋: `ab1be4f` / 진단 범위: 범위 2 (기록 추가·검색·수정 흐름의 불편한 점, 20~30대 매일 아침 30초 사용 관점)  
> 검토 대상: 앱 화면 캡처(`screens/` 411×891 한국어), 관련 소스 코드(`lib/features/start`, `home`, `record`, `catalog`, `history`, `lib/data`, `lib/state`, `lib/widgets`), 실제 검색어 73개 테스트 및 위젯 재현 테스트 5건

---

## 한 줄 결론

**기본 뼈대와 안전장치(이탈 확인, 큰 글자 넘침 방지, 첫 기록 1탭 프리셋)는 탄탄하지만, 무료 사용자가 본품 5병을 채우면 약속된 무료 샘플 3칸을 앱 어디에서도 담을 수 없고 결제창으로 막히는 치명적 오류(P0)와, 매일 아침 기록할 때 손목이 저장 바 아래로 밀리는 문제·지난 일기 검색 부재·일본어 향수명 및 줄임말 검색 누락(P1)을 출시 전에 반드시 고쳐야 합니다.**

---

## 문제 목록

| 번호 | 등급 | 근거 | 무엇 | 어디(파일:줄 또는 화면) | 작업량 |
| --- | --- | --- | --- | --- | --- |
| 1 | **P0** | 재현함 | 무료 본품 5병을 채우면 샘플 3칸이 비어 있어도 앱 어디에서나 추가가 막히고 결제창(PRO)이 뜸 | `lib/features/start/start_screen.dart:77-94`, `lib/widgets/collection_toggle.dart:20`, `lib/features/catalog/add_perfume_screen.dart:42`, `lib/features/catalog/perfume_detail_screen.dart:334`, `lib/features/catalog/custom_perfume_screen.dart:174`, `lib/widgets/record_gate.dart:24-26`, `lib/widgets/paywall_sheet.dart:159-166` | 보통 |
| 2 | **P1** | 코드로 확인 | 기록 탭(일기장)에 지난 기록 검색·향수별 모아보기·목록 보기가 전혀 없어 기록이 쌓이면 옛 일기를 못 찾음 | `lib/features/history/history_screen.dart:144-152, 231-298`, `lib/features/history/month_calendar_sheet.dart:199-212`, `lib/features/catalog/perfume_detail_screen.dart:1212-1233` (`04_diary.png`) | 보통 |
| 3 | **P1** | 재현함 | 검색 품질 결함: 일본어 향수명 0건, 대표 라인명(`레플리카`)·약어(`br540`·`tf`·`lv`·`jm`)·흔한 오타/접미사(`아벤투스`·`장미향`·`비누향`) 0건, 이름+브랜드 이어붙임으로 `우디` 1위에 디올 로지 글로우 등 엉뚱한 향수 노출 | `lib/data/models.dart:322-336` 및 별칭 사전(`112-177`), `lib/data/brand_names_ja.dart` | 보통 |
| 4 | **P1** | 재현함 | 매일 쓰는 기록 시트의 마찰: ① 향수 선택 후 손목이 저장 바 아래로 밀려 스크롤 필수 ② 야간 추천 시점('잠들기 전')이 화면 밖 숨김 ③ 재분사 시 '지난번과 똑같이' 사라짐 ④ 과거 시각으로 바로 기록 불가 | `lib/features/record/record_sheet.dart:1054, 1346, 1470-1482, 1510-1524`, `lib/features/record/record_sheet_chrome.dart:38`, `lib/features/home/home_screen.dart:204-213`, `lib/features/history/day_dot.dart:65` (`06_record_0.png`~`3.png`) | 보통 |
| 5 | **P1** | 코드로 확인 | 수정·삭제의 불편함과 안전망 누락: ① 홈 '오늘의 기록'에서 바로 수정·삭제 불가 ② 일기장 메모를 눌러도 수정 대신 향수 상세로 이탈 ③ 기록 삭제에만 '되돌리기(Undo)' 없음 | `lib/widgets/log_tile.dart:45, 148-159`, `lib/features/history/diary_entry_card.dart:109-162, 222-223`, `lib/features/history/history_screen.dart:99-127`, `lib/features/record/record_sheet.dart:1190-1263` (`02_today_scrolled.png`, `04_diary.png`) | 작음 |
| 6 | **P1** | 코드로 확인 | 검색창 3곳 모두 지우기(×) 버튼 없음 + '직접 등록하기'가 결과 1개만 있어도 숨겨지거나(향수 탭) 2,000개 맨 아래(향수 추가)에 파묻힘 + 기록 시트 '찾기'가 PRO에게도 보유 향수만 검색하고 검색어를 '추가'로 넘기지 않음 | `lib/features/catalog/catalog_screen.dart:456-505, 1275-1298`, `lib/features/catalog/add_perfume_screen.dart:81-117, 150-218`, `lib/features/record/record_sheet.dart:1089-1098, 1147-1160, 1386-1437` (`08_add_perfume_0.png`) | 작음 |
| 7 | **P1** | 재현함 | 살까 말까 질문이 2개 이상 쌓이면(최대 6~9개+) ① 답하자마자 다음 질문으로 넘어가 '다시 고르기(실수 복구)'가 증발 ② 일괄 넘기기/선택 불가 ③ 샘플 기록 시각을 1분만 고쳐도 저장된 답이 경고 없이 삭제됨 | `lib/features/home/wear_check_card.dart:130-185, 234-295`, `lib/data/sample_verdict.dart:60-89`, `lib/data/models.dart:819-826`, `lib/features/record/when_sheet.dart:235-254` | 보통 |
| 8 | **P2** | 재현함 | 홈·기록 탭 권유 카드 겹침과 한 손 사용 불편: 홈에서 다시 묻기+캐릭터 카드 동시 455px 적체, 기록 탭 백업 카드 165px 점유, 저장 직후 상단 4초 토스트 `[보기]` 한 손 도달 어려움, 빈 컬렉션 홈 Top 3 탭 시 상세 대신 '컬렉션 추가' 팝업 | `lib/features/home/home_screen.dart:218-246`, `lib/features/home/character_arrival_card.dart:19-20`, `lib/features/history/backup_reminder_card.dart:77-128`, `lib/widgets/app_toast.dart:123-128, 223-227`, `lib/features/record/when_sheet.dart:52-156` (`00_start.png`, `01_today.png`, `04_diary.png`) | 작음 |

---

## 단계별 탭·스크롤·시간 측정 (기록 추가 흐름)

20~30대 사용자가 411×891 크기 스마트폰을 한 손으로 쥐고 조작하는 상황을 기준으로, 실제 화면 코드(`StartScreen`, `FirstRecordSheet`, `HomeScreen`, `RecordSheet`, `AskTimeSheet`, `WhenSheet`)의 동선을 따라 탭 수·스크롤 수·예상 소요 시간을 셌습니다.

### A. 처음 앱을 켠 사람 (향수 고르기 → 첫 기록 완료)

| 시나리오 | 손가락 순서 (화면별 실제 동선) | 탭 수 | 스크롤 수 | 예상 시간(추정) | 평가 |
| --- | --- | --- | --- | --- | --- |
| **A-1. 인기 목록에 있는 본품 1~3병 고르기 → 첫 기록** | ① 인기 격자에서 향수 탭(1~3회) → ② 하단 `[N개 담고 시작하기]` → ③ `FirstRecordSheet` 열림(첫 향수 + `손목 2번` 이미 선택됨) → ④ `[기록하기]` | **3~5탭** | **0~1회** | **12~20초** | 매우 매끄러움. `FirstRecordSheet`의 1탭 프리셋이 훌륭함 |
| **A-2. 인기 24종에 없는 향수 검색 후 첫 기록** | ① 상단 검색창 탭 + 입력 → ② 결과 탭 → ③ `[1개 담고 시작하기]` → ④ `FirstRecordSheet` `[기록하기]` | **4탭 + 타자** | **0회** | **20~30초** | 양호(단, 검색어가 오타·일본어 향수명·`레플리카` 등이면 0건으로 막힘) |
| **A-3. 본품 5병 + 샘플 1개 담고 시작 (무료)** | ① 본품 5개 탭 → ② 6번째 향수 탭 → **막힘**(`무료는 본품 5병까지...`) → ③ (우회법을 스스로 알아내야 함) 본품 1개 해제 → ④ 샘플 향수 탭 → ⑤ `[샘플]` 전환 → ⑥ 아까 뺀 본품 다시 탭 → ⑦ `[6개 담고 시작하기]` → ⑧ `FirstRecordSheet` `[기록하기]` → ⑨ `AskTimeSheet` `[정하기]` | **11탭+** (실제로는 막혀 포기) | **1~2회** | **막힘 / 45초+** | **P0 치명적 막힘**. 우회법을 모르는 일반 사용자는 샘플을 담지 못하고 시작함 |

### B. 매일 아침 쓰는 사람 (본품·샘플 기록, 30초 목표)

| 시나리오 | 손가락 순서 (화면별 실제 동선) | 탭 수 | 스크롤 수 | 예상 시간(추정) | 목표(30초) 판정 |
| --- | --- | --- | --- | --- | --- |
| **B-1. 어제(지난번)와 똑같이 뿌리기 (오늘 첫 기록)** | ① 홈 `[오늘 첫 향수 뿌리기]` 또는 하단 `뿌리기` 버튼 → ② `RecordSheet` 상단 `[지난번과 똑같이]` 카드 탭 → ③ 하단 `[저장]` | **3탭** | **0회** | **4~6초** | **매우 빠름 (합격)** |
| **B-2. 오늘 이미 1번 뿌린 뒤 오후에 같은 향수 재분사** | ① 홈 `[또 뿌리기]` 탭 → `initial: lastPerfume` 전달로 **`[지난번과 똑같이]` 카드가 숨겨짐** → ② 손목이 저장 바 아래로 밀려 **아래로 스크롤** → ③ 왼손목·오른손목 탭(2회) → ④ `[저장]` | **4탭** | **1회 (필수)** | **10~15초** | 불필요한 스크롤 + 반복 버튼 증발(P1 #4) |
| **B-3. 다른 보유 향수를 손목 2번 뿌리고 저장 (메모 없음)** | ① 하단 `뿌리기` 탭 → ② 가로 목록에서 향수 탭(→ `_SelectedSummary`가 열리며 손목이 저장 바 아래로 내려감) → ③ 아래로 스크롤 → ④ 왼손목·오른손목 탭(2회) → ⑤ `[저장]` | **5탭** | **1회 (필수)** | **12~18초** | 매일 손목 찍으려 스크롤해야 해 피로함(P1 #4) |
| **B-4. 다른 향수 + 한 줄 메모 + 무드 태그 + 사진 1장** | ① `뿌리기` → ② 향수 선택 → ③ 스크롤 → ④ 부위 탭(2회) → ⑤ 한 번 더 스크롤 → ⑥ `한 줄` 탭·입력 → ⑦ 무드 태그 1~2개 탭 → ⑧ `사진` → 앨범/카메라 선택 → ⑨ `[저장]` | **10~12탭 + 타자** | **2~3회** | **35~50초** | 메모·사진은 선택 항목이므로 구조는 자연스러우나, 부위 영역이 커서 스크롤이 1번 더 듦 |
| **B-5. 아침 8시에 뿌렸는데 점심에 생각나서 과거 시각으로 기록** | ① `뿌리기` → ② 향수·부위·`[저장]` (현재 시각 12:30으로 강제 저장됨) → ③ 상단 4초 토스트 `[보기]`(놓치면 기록 탭 이동) → ④ 일기장 우상단 `⋯` → ⑤ `이 기록 고치기` → ⑥ 아래 `언제` 줄 탭 → ⑦ 시간 바퀴 조작 → ⑧ `[확인]` → ⑨ `[저장]` | **11~13탭** | **2회** | **35~50초** | **심하게 번거로움**. 새 기록 시트 제목 줄의 날짜·시각을 눌러 바로 바꿀 수 있어야 함(P1 #4) |
| **B-6. 보유 5병 본품 상태에서 새 샘플 1개 추가 후 기록 (무료)** | ① `뿌리기` → `[+ 추가]` → 검색 → `[+]` 탭 → **PRO 결제창 뜸 (진행 불가)** | **진행 불가** | - | **막힘** | **P0 치명적 막힘** (#1) |
| **B-7. (본품 4병 이하일 때) 새 샘플 추가 → 샘플 지정 → 기록** | ① 향수 추가에서 담기(무조건 본품으로 들어감) → ② 향수 상세 열기 → ③ 아코드·피라미드·분사 가이드 지나 2~3회 스크롤 → ④ `내 병` 카드에서 `샘플` 선택 → ⑤ 다시 `뿌리기` → ⑥ 부위 탭 → ⑦ `[저장]` → ⑧ `AskTimeSheet` 시간 고르기 `[정하기]` | **10~12탭** | **3~4회** | **40~60초** | 샘플 등록 경로가 숨겨져 있어 처음 쓰는 사람은 본품으로 잘못 기록함(#1) |

---

## 실제 검색어 테스트 결과표 (2,000종 카탈로그 실측)

`sampleCatalog`(2,000종) 전체에 대해 실제 앱의 `Perfume.matcher(q)`, `organizeCatalog(..., sort: CatalogSort.defaultOrder, query: q)`(향수 탭), `Perfume.rankByQuery(...)`(향수 추가·기록 시트)를 돌려 **73개 검색어**를 검증했습니다. 그중 핵심 40개를 추려 표로 정리합니다.

| 분류 | 검색어 | 결과 수 | 1~3위 결과 (향수 탭 기준) | 판정 및 문제점 |
| --- | --- | ---: | --- | --- |
| 한글 기본 | `블랑쉬` | 4 | 1. 바이레도 블랑쉬 · 2. 블랑쉬 베트 · 3. 바이레도 블랑쉬 앱솔뤼 | 정상 |
| 한글 띄어쓰기 | `조말론 우드세이지` | 1 | 1. 조 말론 런던 우드 세이지 앤 씨 솔트 | 정상 |
| 한글 띄어쓰기 | `딥티크 플레르드뽀` | 1 | 1. 딥티크 플레르 드 뽀 | 정상 |
| 한글 발음 변형 | `딥디크 도손` | 2 | 1. 딥티크 도 손 · 2. 딥티크 도 손 EDT | 정상 |
| 한글 발음 변형 | `산탈33` | 1 | 1. 르 라보 상탈 33 | 정상 |
| 한글 특수기호 | `샤넬 넘버5` | 2 | 1. 샤넬 N°5 EDP · 2. 샤넬 N°5 로 | 정상 |
| 한글 발음 변형 | `소바주` / `찬스` / `디올 자도르` | 6 / 6 / 3 | 1. 디올 소바쥬 / 샤넬 샹스 오 땅드르 / 디올 쟈도르 EDP | 정상 |
| 한글 외래어 혼동 | **`아벤투스`** | **0** | (결과 없음 — 카탈로그 표기: `어벤투스`) | **불합격** (국내 검색 빈도 최상위 표기) |
| 한글 외래어 혼동 | **`아나더13`** | **0** | (결과 없음 — 카탈로그 표기: `어나더 13`) | **불합격** (`아나더13` 흔한 표기) |
| 한글 외래어 혼동 | **`샹탈 33`** | **0** | (결과 없음 — `산탈`만 별칭 등록, `샹탈` 누락) | **불합격** |
| 한글 외래어 혼동 | **`우드세이지엔씨솔트`** | **0** | (결과 없음 — `앤` vs `엔` 차이) | **불합격** |
| 한글 외래어 혼동 | **`블란쉬`** / **`필로시쿠스`** / **`니샤네 하시바트`** | **0 / 0 / 0** | (모두 결과 없음) | **불합격** (한 글자 모음 차이 허용 안 됨) |
| 대표 라인명 | **`레플리카`** / **`replica`** / **`메종마르지엘라 레플리카`** | **0 / 0 / 0** | (모두 결과 없음 — `메종 마르지엘라` 22종 전체 누락) | **불합격** (사용자가 브랜드명 대신 라인명으로 가장 많이 검색) |
| 영문 기본 | `santal 33` / `baccarat rouge` / `fleur de peau` | 1 / 2 / 1 | 1. 상탈 33 / 바카라 루쥬 540 엑스트레 / 플레르 드 뽀 | 정상 |
| 영문 오타 | **`dior savage`** | **0** | (결과 없음 — `sauvage`의 가장 흔한 오타) | **불합격** |
| 영문 오타 | **`diptique`** / **`byrdo`** | **0 / 0** | (결과 없음) | **불합격** (철자 1글자 빠짐 허용 안 됨) |
| 일본어 브랜드 | `ディプティック` | 34 | 1. 필로시코스 · 2. 도 손 · 3. 플레르 드 뽀 | 정상 (브랜드 131개 사전 적용) |
| 일본어 혼합 | `ディプティック philosykos` / `シャネル chance` | 2 / 6 | 1. 필로시코스 / 1. 샤넬 샹스 오 땅드르 | 영문 향수명만 됨 |
| **일본어 향수명** | **`ディプティック フィロシコス`** | **0** | (결과 없음) | **심각한 불합격** (일본 사용자가 당연히 치는 검색어) |
| **일본어 향수명** | **`シャネル チャンス`** | **0** | (결과 없음) | **심각한 불합격** |
| **일본어 향수명** | **`ジョーマローン イングリッシュペアー`** | **0** | (결과 없음) | **심각한 불합격** |
| **일본어 향수명** | **`シロ サボン`** | **0** | (결과 없음 — 일본 시작 추천 1위 향수인데 0건!) | **심각한 불합격** |
| 일본어 노트 | `ローズ` / `バニラ` / `ローズ ジャスミン` | 692 / 728 / 263 | 도 손 등 해당 노트 포함 향수 노출 | 정상 |
| 줄임말/약어 | `ysl` / `mfk` | 39 / 26 | 1. 입생로랑 리브르 / 1. 바카라 루쥬 540 엑스트레 | 정상 |
| 줄임말/약어 | **`br540`** | **0** | (결과 없음 — 향수 커뮤니티 대표 약어) | **불합격** |
| 줄임말/약어 | **`jm`** / **`산마노`** / **`ㅂㅇㄹㄷ`** | **0 / 0 / 0** | (결과 없음) | **불합격** |
| **줄임말 오매칭** | **`tf`** | **11** | **1. 프레데릭 말 엉 빠썽 · 2. 프렌치 애비뉴 스펙터 고스트 · 3. 브리트니 미드나잇 판타지** (**톰 포드 0개!**) | **심각한 오매칭** (`En Passant`+`Frédéric` 이어붙임에서 `tf` 일치) |
| **줄임말 오매칭** | **`lv`** | **46** | 1. 루이 비통 LV 러버스 · **2. 크리드 실버 마운틴 워터(`SiLVer`) · 3. MFK 젠틀 플루이디티 실버** | **심각한 오매칭** (정작 루이 비통 다른 향수 ~30종 누락) |
| 노트/향조 | `무화과` / `bergamot` / `체리` | 60 / 673 / 34 | 1. 필로시코스 / 1. 베르가못 22 / 1. 체리 스모크 | 정상 |
| **향조 오매칭** | **`우디`** | **821** | **1. 디에스 앤 더가 스팀드 레인보우 · 2. 디올 어딕트 로지 글로우 · 3. 디올 어딕트 퍼플 글로우** (향수 추가 1위도 디올 로지 글로우!) | **심각한 오매칭** (`레인보우`+`디에스`, `글로우`+`디올` 경계 이어붙임이 이름 매칭으로 최상위 고정됨) |
| **노트 오매칭** | **`비누`** | **5** | **1. 바이레도 1996 이네즈 & 비누드** (앰버·레더 향수!) · 2. 산타 마리아 노벨라 프리지아 · 3. 버블 배스 | **오매칭** (인명 `비누드` 부분 일치가 비누향 향수를 이김) |
| **`~향` 접미사** | **`장미향`** / **`비누향`** / **`우디향`** / **`복숭아향`** / **`바닐라향`** / **`머스크향`** | **전부 0** | (모두 결과 없음 — `장미` 383개, `복숭아` 119개인데 `향`만 붙이면 0건) | **불합격** (한국 사용자가 가장 자연스럽게 치는 표현) |

---

## 문제별 설명

### 1. [P0] 무료 본품 5병을 채우면 샘플 3칸이 비어 있어도 앱 어디에서나 추가가 막히고 결제창(PRO)이 뜸

- **어떤 조작**
  1. **(첫 실행 화면 `StartScreen`)** 무료 사용자가 인기 향수 목록에서 가지고 있는 본품 5병을 차례로 탭한 뒤, 써 보는 중인 샘플 향수를 담으려고 6번째 향수 타일을 탭합니다.
  2. **(앱 사용 중)** 본품 5병·샘플 0개 상태인 무료 사용자가 향수 탭의 책갈피, 향수 추가 화면의 `+`, 향수 상세 화면의 `컬렉션에 담기`, 직접 등록 화면의 `등록하고 담기`, 또는 홈/상세의 `뿌리기` 버튼을 눌러 새 향수를 샘플로 담으려 합니다.
- **무슨 일**
  1. `StartScreen._toggleTile`(`start_screen.dart:77-94`)은 타일을 누를 때 무조건 `BottleKind.full`(본품)로 넣을 수 있는지만 검사합니다. 본품 5병이 차면 6번째 타일은 선택 자체가 막히며 아래에 `"무료는 본품 5병까지 담을 수 있어요 (샘플 3개까지)"`라고 뜨는데, 정작 **`본품/샘플` 전환 버튼(`_KindSegmentBar`, 738줄)은 타일이 선택된 뒤에만 나타납니다.** 즉, 샘플 자리가 3개나 비어 있는데도 6번째 타일을 샘플로 고를 방법이 없습니다(직접 등록 `_registerCustom` 115~120줄에는 샘플로 자동 넘기는 코드가 있는데, 일반 타일 탭에는 빠졌습니다).
  2. 온보딩을 지나 앱 안으로 들어오면 상황이 더 심각합니다. `toggleCollection`(`collection_toggle.dart:20`), `AddPerfumeScreen._add`(`add_perfume_screen.dart:42`), `PerfumeDetailScreen._addToCollection`(`perfume_detail_screen.dart:334`), `CustomPerfumeScreen._save`(`custom_perfume_screen.dart:174`), `ensureCanRecord`(`record_gate.dart:24-26`) **다섯 곳 모두 `canAdd(id)`를 종류 지정 없이 호출**합니다. `canAdd`의 기본값은 `BottleKind.full`(`providers.dart:455-460`)이므로, 본품이 5병 차 있으면 샘플이 0개여도 무조건 `false`를 돌려주고 **바로 PRO 결제창(`PaywallSheet`)을 띄웁니다.** 게다가 결제창에는 *"무료 본품 5병 · 샘플 3개 제한 없이..."*(`paywall_sheet.dart:164`)라고 적혀 있어, 사용자는 무료로 약속된 샘플 3칸을 못 쓴 채 유료 결제를 해야 하는 것으로 오해하게 됩니다.
  3. 설령 본품이 4병 이하일 때도 `MyBottleCard`(`perfume_detail_screen.dart:156`)는 이미 컬렉션에 담은 뒤에만 상세 화면 맨 아래쪽에 나타나므로, 사용자는 "본품으로 먼저 담기 → 상세 열기 → 스크롤 3번 → 내 병 → 구분 → 샘플"이라는 숨겨진 6단계를 밟아야 합니다.
- **근거**: `재현함` — 아래 재현 테스트 1번·2번으로 `StartScreen` 차단과 `canAdd('diptyque_philosykos') == false` (vs `kind: BottleKind.sample == true`)를 100% 확인했습니다.
- **고치는 방법 (구체적 화면 배치)**
  1. **첫 실행 화면(`StartScreen`)**:
     - 상단 안내 아래에 작은 현황 띠를 고정 표시: `본품 5/5 · 샘플 0/3`
     - `_toggleTile`에서 본품 5병이 다 찼고 샘플 자리가 남아 있으면(1~3칸), 6번째 타일을 **자동으로 `샘플` 상태로 선택**하면서 상단 안내에 `"본품 5병이 다 차서 샘플로 담았어요 (샘플 1/3)"`을 1줄 표시합니다.
  2. **향수 추가·향수 탭·상세·직접 등록(공통 담기 흐름)**:
     - 본품 자리가 남아 있을 때: 담기 직후 뜨는 토스트에 `[샘플로 바꾸기]` 1탭 단추를 붙여 두거나(본품이 주력이므로 기본 1탭 속도 유지), `AddPerfumeScreen` 각 줄과 `PerfumeDetailScreen` 담기 버튼 옆에 작은 `샘플` 보조 선택을 둡니다.
     - **본품 5병이 찼지만 샘플 자리가 남아 있을 때(핵심)**: 결제창을 바로 띄우지 말고, 작은 하단 선택창을 먼저 띄웁니다.
       - 제목: `무료 본품 5병이 다 찼어요`
       - 선택 1(강조): `샘플로 담기 (무료 3자리 남음)` → `addAs(id, BottleKind.sample)` 실행
       - 선택 2: `PRO로 본품 무제한 담기` → `PaywallSheet` 열기
     - `CustomPerfumeScreen` 안에 `본품 / 샘플` 2칸 토글을 기본 배치해, 샘플을 직접 등록할 때 처음부터 샘플로 저장되게 합니다.
- **부작용**
  - 본품 5병이 찬 사용자가 6번째 본품을 담으려 할 때 결제창으로 가기 전 1탭이 늘어납니다. 다만 무료 샘플 3칸이 남아 있는 경우에만 선택창을 띄우고, `본품 5 + 샘플 3`이 모두 찼을 때는 지금처럼 바로 결제창을 띄우면 PRO 전환 흐름을 해치지 않습니다.

---

### 2. [P1] 기록 탭(일기장)에 지난 기록 검색·향수별 모아보기·목록 보기가 전혀 없어 기록이 쌓이면 옛 일기를 못 찾음

- **어떤 조작**
  - 기록이 30~100장 쌓인 사용자가 "저번에 성수동 갔을 때 뿌린 향수 뭐였지?", "필로시코스 뿌린 날들만 모아 보고 싶다", "사진 찍어 둔 날만 보고 싶다"고 생각해 기록 탭(`04_diary.png`)이나 향수 상세(`05_detail_0.png`)를 엽니다.
- **무슨 일**
  - 기록 탭 머리줄(`history_screen.dart:231-298`)에는 `캐릭터`와 `통계` 버튼뿐이고 **검색 버튼이나 목록 보기 버튼이 아예 없습니다.**
  - 날짜 이동은 주간 띠(`WeekStrip`)와 월간 달력(`MonthCalendarSheet`)뿐인데, 월간 달력(`month_calendar_sheet.dart:199-212`)은 날짜 칸에 작은 노트 아이콘만 그려 줄 뿐 어떤 향수·메모였는지 알 수 없습니다. 결국 `96 / 96`처럼 쌓인 일기를 한 장씩 넘겨야 합니다.
  - 같은 날 2번 이상 기록해도 `_openDay`(`history_screen.dart:144-152`)는 그날의 마지막 장으로만 이동하며, 그날 기록이 여러 장이라는 표시나 일간 목록 전환이 없습니다.
  - 향수 상세 화면(`perfume_detail_screen.dart:1212-1233`)에 `'내 기록 12번 · 평균 3.0회'`가 적혀 있지만 **눌러도 아무 일도 일어나지 않는 단순 글자**입니다. 통계 화면의 `가장 많이 뿌린 향수 TOP 5`(`scent_stats_sheet.dart:280-360`) 역시 해당 향수의 기록 목록으로 연결되지 않습니다.
- **근거**: `코드로 확인` (`history_screen.dart`, `month_calendar_sheet.dart`, `perfume_detail_screen.dart`, `scent_stats_sheet.dart` 전수 확인).
- **고치는 방법 (구체적 화면 배치)**
  - 기록 탭 우상단 버튼 줄: `[🔍]` 아이콘 원형 버튼 + `[캐릭터]` + `[통계]`로 배치(기존 2개 버튼 폭을 거의 늘리지 않아 큰 글자·좁은 화면에서도 안전).
  - `[🔍]`을 누르면 **기록 찾기 시트**가 열림:
    - 상단: 검색창 (`향수 이름, 한 줄 메모, #태그로 찾기` + `×` 버튼)
    - 바로 아래 가로 칩: `[전체]` `[사진 있는 날]` `[레이어링]` + 최근 쓴 향수 칩 3~4개
    - 아래 목록: 날짜·향수 썸네일·한 줄 메모 1줄·태그 미리보기(최신순). 항목을 누르면 `diaryOpenProvider.open(log.id)`로 그 일기장이 바로 펼쳐짐.
  - 향수 상세 화면의 `'내 기록 12번 · 평균 3.0회'` 줄에 오른쪽 `>` 화살표를 달아, 누르면 그 향수로 미리 걸러진 기록 찾기 시트가 열리게 연결.
- **부작용**
  - 기록 탭 머리줄에 아이콘 1개(40×40)가 추가되므로, 영어·큰 글자(1.6~2.0배)에서 머리줄이 넘치지 않도록 기존 `test/record_home_history_large_text_test.dart`로 폭 검증이 필요합니다. 기록이 수천 건일 때 검색은 이미 메모리에 올라온 `logsProvider`를 순회하므로 `debounce` 또는 간단 필터로 처리하면 프레임 끊김이 없습니다.

---

### 3. [P1] 검색 품질 결함: 일본어 향수명 0건, 대표 라인명·약어·오타·`~향` 접미사 0건, 이어붙임 오매칭

- **어떤 조작**
  - 향수 탭·향수 추가·기록 시트 검색창에 사용자가 실제로 떠올리는 말(`ディプティック フィロシコス`, `シロ サボン`, `레플리카`, `br540`, `tf`, `lv`, `아벤투스`, `아나더13`, `dior savage`, `우디`, `비누`, `장미향`, `비누향`)을 입력합니다.
- **무슨 일**
  1. **일본어 향수명 검색 0건**: `kBrandNamesJa`에는 브랜드 131개의 일본어 가타카나가 잘 들어가 있지만, **향수 이름 자체의 일본어 가타카나 별칭이 전혀 없습니다.** 그래서 일본 사용자가 시작 화면 추천 1위 향수인 SHIRO 사봉을 `シロ サボン`으로 쳐도, `シャネル チャンス`나 `ディプティック フィロシコス`를 쳐도 전부 **0건**이 나옵니다.
  2. **이름+브랜드 무구분 이어붙임 오매칭 (`lib/data/models.dart:322-336`)**:
     ```dart
     for (final name in _koNames) ...['$brandKo$name', '$name$brandKo'],
     '$brand$name',
     '$name$brand',
     ```
     띄어쓰기 없이 `$name$brand`를 통째로 이어 붙인 탓에, **향수 이름 끝 글자와 브랜드 첫 글자가 우연히 합쳐져 엉뚱한 단어가 만들어지고**, 이것이 "이름 일치(최고 순위)"로 판정됩니다.
     - `우디` 검색(821건): 1위 `스팀드 레인보우`+`디에스 앤 더가` → `...우디...`, 2위(향수 추가 1위) `디올 어딕트 로지 글로우`+`디올` → `...우디...`, 3위 `퍼플 글로우`+`디올` → `...우디...`. 진짜 우디 향수들은 5위 밖으로 밀립니다.
     - `tf` 검색(11건): 톰 포드는 **0개**이고, 1위 `En Passant`+`Frédéric Malle`(`...tf...`), 2위 `Spectre Ghost`+`French Avenue`, 3위 `Midnight`+`Fantasy`가 뜹니다.
     - `lv` 검색(46건): 루이 비통 다른 향수 ~30개는 빠지고 `SiLVer`가 들어간 `크리드 실버 마운틴 워터`(2위), `MFK 젠틀 플루이디티 실버`(3위)가 상단을 차지합니다.
     - `비누` 검색(5건): 앰버·레더 향수인 `바이레도 1996 이네즈 & 비누드`가 `비누드` 부분 일치로 1위를 차지해 진짜 비누향 향수(`버블 배스` 등)보다 먼저 나옵니다.
  3. **대표 라인명·약어·흔한 외래어 변형·`~향` 접미사 전부 0건**:
     - 라인명: `레플리카`, `replica`, `메종마르지엘라 레플리카` → **0건**
     - 약어: `br540`, `jm`, `산마노`, 초성(`ㅂㅇㄹㄷ`) → **0건**
     - 흔한 한국어 외래어 변형: `아벤투스`(카탈로그 `어벤투스`), `아나더13`(`어나더 13`), `샹탈 33`(`상탈 33`), `우드세이지엔씨솔트`(`앤` vs `엔`), `블란쉬`, `필로시쿠스`, `니샤네 하시바트` → **전부 0건**
     - 흔한 영문 오타: `dior savage`, `diptique`, `byrdo` → **전부 0건**
     - `~향` 접미사: `장미향`, `비누향`, `우디향`, `복숭아향`, `바닐라향`, `머스크향` → **전부 0건**
- **근거**: `재현함` — 2,000종 카탈로그 대상 73개 검색어 자동 테스트로 전 항목 실측 확인(위 결과표 참조).
- **고치는 방법**
  1. **무구분 이어붙임 제거**: `_nameHay`에서 `$name$brand` / `$nameKo$brandKo` 역순 이어붙임을 빼거나 경계 구분자(`\n`)를 유지합니다. `"블로썸 러브 아무아쥬"`처럼 띄어 쓴 역순 검색은 이미 단어별 `every` 매칭으로 통과합니다(`test/search_rank_test.dart:32`). 또한 `rankByQuery`에서 검색어가 대표 향조/노트(`우디`, `비누`, `장미` 등)와 정확히 일치하면, 단어 중간에 우연히 걸린 이름(`비누드`, `글로우디올`)보다 향조·노트 일치를 우선하거나 단어 경계 일치 가점을 줍니다.
  2. **핵심 별칭·표기 보강**:
     - 브랜드/라인 별칭: `Maison Margiela` → `레플리카`/`Replica`, `Tom Ford` → `TF`, `Louis Vuitton` → `LV`, `Jo Malone London` → `JM`, `Santa Maria Novella` → `산마노`, `Diptyque` → `diptique`, `Byredo` → `byrdo`
     - 향수 별칭: `mfk_br540_*` → `BR540`/`바카라540`, `dior_sauvage_*` → `savage`, `creed_aventus*` → `아벤투스`, `lelabo_another13` → `아나더13`, `lelabo_santal33` → `샹탈33`, `nishane_hacivat` → `하시바트` 등. `_soundKey`에 `앤↔엔`, `샹탈↔상탈` 규칙 보강.
     - 일본어 향수명: 최소한 일본 인기 스타터 24종 + 전체 인기 상위 150~200종의 가타카나 향수명 별칭 사전을 추가합니다(브랜드 사전 `brand_names_ja.dart`와 같은 방식).
  3. **0건일 때만 작동하는 2차 보정(Fallback)**:
     - 끝 글자 `향`(한국어) / `scent`·`perfume`(영어) / `の香り`(일본어)을 떼고 재검색 (예: `장미향` → `장미`, `비누향` → `비누`).
     - 그래도 0건이면 4글자 이상 검색어에 한해 브랜드·향수 이름 토큰과 편집 거리(Levenshtein) 1인 후보를 `"혹시 이 향수인가요?"`로 보여 줍니다(`diptique`, `byrdo`, `블란쉬`, `필로시쿠스` 모두 구조됨).
- **부작용**
  - 약어(`tf`, `lv`, `jm`)는 반드시 **단어 전체 일치**(다른 단어의 부분 문자열이 아닐 때만 브랜드 별칭 매칭)로 넣어야, `soft`에 `tf`가 걸리거나 `silver`에 `lv`가 걸리는 역효과를 막을 수 있습니다. 2차 오타 보정은 1차 결과가 0건일 때만 실행하므로 평소 검색 속도(글자당 1.3ms)와 정확도를 해치지 않습니다.

---

### 4. [P1] 매일 쓰는 기록 시트(RecordSheet)의 4가지 마찰: 손목 가림 · 야간 시점 숨김 · 재분사 반복 버튼 증발 · 과거 시각 바로 기록 불가

- **어떤 조작**
  1. 매일 아침(또는 밤 11시 55분) `뿌리기` 시트를 열고 향수를 선택한 뒤 손목에 2번 뿌린 기록을 남기려 합니다.
  2. 오늘 아침에 뿌린 향수를 오후에 한 번 더 뿌리려고 홈의 `[또 뿌리기]`를 누릅니다.
  3. 아침에 깜빡하고 못 적은 기록을 점심에 남기려고 `뿌리기`를 엽니다.
- **무슨 일**
  1. **향수를 고르는 순간 손목 부위가 하단 저장 바 뒤로 밀림**: `06_record_0.png`(411×891)에서도 향수를 고르기 전부터 아바타 손목이 하단 저장 바 바로 위 경계에 걸쳐 있는데, 향수를 고르면 `_SelectedSummary` 줄(약 44px, `record_sheet.dart:1470-1482`)이 열리면서 `BodyMap`이 아래로 밀립니다. 실제 위젯 좌표 측정 결과 `BodyMap`은 `y=508.6~861.0`, 손목 예상 위치 `y=825.8`이 저장 바 상단(`y=821.0`)보다 아래로 내려가 **가장 많이 뿌리는 부위인 손목을 누르려면 매일 스크롤을 해야 합니다.** `FirstRecordSheet`에 있던 1탭 빠른 선택(`손목 2번`, `목 2번`, `옷 1번`)도 정작 매일 쓰는 `RecordSheet`에는 없습니다.
  2. **야간 추천 시점('잠들기 전')이 화면 밖에 숨겨져 2단계가 안 골라진 것처럼 보임**: `record_sheet.dart:1510` 주석에는 `// 지금 시각에 맞춘 추천 시점을 맨 앞에 둡니다.`라고 적혀 있지만, 바로 아래 1511줄은 고정 순서 `occasionOrder`(`[샤워 후, 출근·등교 전, 외출 전, 데이트 전, 운동 후, 잠들기 전, 직접]`)를 그대로 그립니다. 그래서 `06_record_0.png`(오후 11:55)와 자정 재현 테스트에서 `잠들기 전`이 자동으로 선택돼 있는데도 화면 오른쪽 밖에 숨어 있고, 화면에 보이는 `샤워 후 · 출근 전 · 외출 전 · 데이트 전`은 전부 선택 해제된 것처럼 보입니다.
  3. **오후 재분사 때 `[지난번과 똑같이]`가 사라짐**: 홈의 `[또 뿌리기]`는 오늘 마지막으로 쓴 향수를 미리 골라 주려고 `initial: lastPerfume`을 넘깁니다(`home_screen.dart:204-213`). 그런데 `RecordSheet._repeatStep`(`record_sheet.dart:1346`)은 `_perfumeId != null`이면 `[지난번과 똑같이]` 카드를 숨겨 버립니다. 같은 향수를 같은 부위에 한 번 더 뿌리려는데 오히려 반복 카드가 사라지고 손목까지 스크롤해야 합니다.
  4. **과거 시각으로 바로 기록할 수 없음**: 시트 상단 `_SheetHeader`(`record_sheet_chrome.dart:38`)의 `12월 27일 · 오후 11:55`는 누를 수 없는 단순 텍스트이고, `_save`(`record_sheet.dart:1054`)는 `DateTime.now()`로 고정 저장합니다. 아침에 잊은 기록을 오후에 적으려면 무조건 현재 시각으로 저장한 뒤 → 일기장 이동 → `⋯` → `이 기록 고치기` → `언제` → 바퀴 조작 → `확인` → `저장`이라는 2중 왕복(11~13탭)을 거쳐야 합니다. 주간 띠의 빈 날짜 점(`day_dot.dart:65`)도 탭해도 기록이 열리지 않습니다.
- **근거**: `재현함` — 재현 테스트 5번에서 `bodyMap=508.6..861.0`, `approxWristY=825.8 > saveBarTop=821.0`, `FIRST OCCASION CHIP: Occasion.afterShower (suggested=Occasion.bedtime)` 수치 확인 + `06_record_0.png` 육안 확인.
- **고치는 방법 (구체적 화면 배치)**
  1. **추천 시점 맨 앞 배치(주석대로 수정)**: `_occasionStep`에서 `[_suggested, ...occasionOrder.where((o) => o != _suggested)]`로 정렬합니다. 밤 11시 55분이면 `잠들기 전(추천)`이 맨 왼쪽 첫 칸에 바로 보입니다.
  2. **아침 5초 완료용 빠른 분사 칩 + 세로 공간 정리**:
     - `_SelectedSummary` 1줄(44px)을 독립 줄로 두지 않고, 3단계 제목(`③ 어디에?`) 옆의 작은 추천 배지(`추천 2~3회`)와 레이어링 작은 칩으로 합쳐 세로 40px 이상을 확보합니다 → 손목이 저장 바 위로 자연스럽게 올라옵니다.
     - 3단계 `BodyMap` 바로 위에 1줄짜리 빠른 칩 추가: `[손목 2번]` `[목 2번]` `[옷 1번]` (+ 지난번과 같은 향수일 때는 `[지난번과 똑같이 · 손목 2번]`). 한 번 탭하면 부위 지도에 바로 찍히고, 미세 조정만 아바타 위에서 누르면 됩니다.
  3. **재분사에서도 반복 카드 유지**: `_repeatStep` 조건을 `_perfumeId != null` 대신 `_total > 0` 또는 `_perfumeId != null && _perfumeId != lastTime.ids.first`로 바꿉니다. 즉, 부위를 아직 0번 찍었고 선택된 향수가 직전 기록 향수라면 `[지난번과 똑같이]`가 그대로 떠서 1탭으로 채워집니다.
  4. **머리글 날짜·시각 탭 → `WhenSheet` 바로 열기**: `_SheetHeader`의 `12월 27일 · 오후 11:55` 옆에 작은 `▾`을 달아 탭하면 기존 `WhenSheet`가 열리게 하고, `_save`가 사용자가 바꾼 `_at`을 그대로 저장하도록 합니다(날짜가 오늘이 아니면 자동으로 날씨 스냅샷 제외).
- **부작용**
  - 시점 칩 순서가 시간대별로 맨 앞 1개만 바뀌므로, 근육 기억에 약간 변화가 생길 수 있습니다(하지만 현재 코드 주석의 원래 설계 의도가 "추천 시점을 맨 앞에 둔다"였으므로 의도 복원에 가깝습니다). 과거 시각 선택 시 그 시각의 과거 날씨는 API에서 가져올 수 없으므로, 오늘 외 시각을 고르면 `RecordWeatherRow`에 "과거 날짜는 날씨가 자동 저장되지 않아요"를 1줄로 안내해야 합니다.

---

### 5. [P1] 수정·삭제의 불편함과 안전망 누락: 홈에서 바로 수정 불가 · 메모 탭 시 상세 이탈 · 삭제에만 되돌리기(Undo) 없음

- **어떤 조작**
  1. 방금 아침 기록을 저장하고 홈 화면(`02_today_scrolled.png`)의 `오늘의 기록`을 보다가 오타나 횟수 실수를 발견해 그 줄을 탭합니다.
  2. 기록 탭 일기장(`04_diary.png`)에서 이미 적어 둔 한 줄 메모를 고치려고 메모 글자를 탭합니다.
  3. 일기장 우상단 `⋯` → `기록 지우기` → `지우기`를 실수로 누릅니다.
- **무슨 일**
  1. **홈 `오늘의 기록`에서 수정·삭제 불가**: `LogTile`(`log_tile.dart:45, 148-159`)은 탭하면 무조건 `PerfumeDetailScreen`(향수 설명 화면)으로 이동하고, 오른쪽 버튼은 `공유` 1개뿐입니다. 방금 홈에서 남긴 기록을 고치려면 홈을 떠나 기록 탭 → 작은 `⋯` 메뉴(36×44) → `이 기록 고치기` → `향수와 뿌린 곳`까지 6탭 이상 돌아가야 합니다.
  2. **일기장 메모를 눌러도 수정 대신 향수 상세로 이탈**: `DiaryEntryCard`는 메모가 비어 있을 때만 `한 줄 적기`(`diary_entry_card.dart:109-151`)를 눌러 메모 편집을 엽니다. **메모가 한 글자라도 적혀 있으면(`else` 152~162줄) 탭 핸들러가 사라져**, 카드 전체를 감싸는 `InkWell`(`222-223줄`)이 작동하면서 **향수 상세 화면으로 튕겨 나갑니다.** 카드 하단 향수 이름 줄에만 `>` 화살표가 있는데 카드 빈 곳이나 메모를 눌러도 향수 상세로 가는 것은 사용자의 기대와 정반대입니다.
  3. **기록 삭제에만 '되돌리기(Undo)' 없음**: 이 앱은 기록 수정(`record_sheet.dart:1013-1032`), 컬렉션 빼기(`collection_toggle.dart:38`), 조합 삭제, 다 쓴 샘플 처리 등 거의 모든 변경에 친절한 `[되돌리기]` 토스트를 제공합니다. 그런데 **가장 위험한 '기록 삭제'(`history_screen.dart:125-126`)만 즉시 DB와 사진을 지우고 일반 토스트(`기록을 지웠어요`)만 띄워 복구할 길이 없습니다.** 또한 `기록 고치기` 시트 안에는 삭제 메뉴가 없어, 수정 화면을 열었다가 "아 그냥 지워야지" 하면 닫고 `⋯`를 다시 열어야 합니다.
- **근거**: `코드로 확인` (`log_tile.dart:45, 148-159`, `diary_entry_card.dart:109-162, 222-223`, `history_screen.dart:99-127`, `record_sheet.dart:1013-1032, 1190-1263`).
- **고치는 방법 (구체적 화면 배치)**
  1. **홈 `LogTile`**: 타일 오른쪽에 공유 아이콘 옆(또는 `⋯` 메뉴 안에 `공유 · 고치기 · 지우기`로 묶어) 수정·삭제 진입점을 두고, 타일 본문을 탭하면 향수 상세 대신 **기록 탭의 그 일기장(`diaryOpenProvider.open(log.id)`)**으로 이동하게 바꿉니다(향수 병 그림을 누르면 향수 상세).
  2. **일기장 `DiaryEntryCard`**: 카드 전체 `InkWell`을 걷어내고, **하단 향수 정보 줄(`>`가 있는 행)에만** `perfumeDetailRoute`를 연결합니다. 메모 영역은 이미 글이 적혀 있어도 탭하면 바로 `onEdit(memo: true)`(키보드가 올라온 수정 창)가 열리게 합니다.
  3. **기록 삭제 Undo + 고치기 시트 하단 삭제 링크**: `_confirmDelete`에서 `remove(log.id)` 호출 직전에 사진 파일 바이트를 메모리에 잠깐 보관하고(이미 `_saveEdit` 1013~1019줄에 검증된 같은 패턴이 있음), `showAppToast(..., actionLabel: '되돌리기', onAction: ...)`로 5초간 복구할 수 있게 합니다. `기록 고치기` 시트 맨 아래에도 흐린 빨간 글씨로 `이 기록 지우기` 텍스트 버튼을 둡니다.
- **부작용**
  - 기존에 홈 `오늘의 기록` 행이나 일기장 배경을 눌러 향수 상세로 들어가던 습관이 있는 사용자는 하단 향수 줄(또는 병 그림)을 눌러야 합니다. 다만 하단 향수 줄에 이미 `>` 화살표가 있으므로 시각적 단서와 동작이 오히려 일치하게 됩니다.

---

### 6. [P1] 검색창 3곳 모두 지우기(×) 버튼 없음 · '직접 등록하기' 접근성 저하 · 기록 시트 '찾기'의 혼동

- **어떤 조작**
  1. 향수 탭(`03_perfumes.png`), 향수 추가(`08_add_perfume_0.png`), 기록 시트 `[Q 찾기]`, 레이어링 추가 창에서 검색어를 쳤다가 다른 향수를 찾으려고 글자를 지웁니다.
  2. 카탈로그에 없는 소규모 니치·단종 향수를 직접 등록하려고 향수 추가 화면이나 향수 탭을 엽니다.
  3. 기록 시트에서 `[Q 찾기]`를 눌러 카탈로그 향수를 찾다가 결과가 없어서 `[+ 향수 추가]`를 누릅니다.
- **무슨 일**
  1. **검색창 지우기(`×`) 버튼 누락**: 첫 실행 화면(`StartScreen`) 검색창에만 `×` 버튼이 있고, 향수 탭(`catalog_screen.dart:1275-1298`), 향수 추가(`add_perfume_screen.dart:93-117`), 기록 시트(`record_sheet.dart:1405-1409`), 레이어링 선택창(`record_sheet_perfume.dart:646-653`) **4곳 모두 `suffixIcon` 지우기 버튼이 없습니다.** 오타나 다른 검색어로 바꿀 때마다 백스페이스를 길게 눌러야 합니다.
  2. **`직접 등록하기`가 숨겨지거나 2,000개 맨 아래에 파묻힘**:
     - `AddPerfumeScreen`(`08_add_perfume_0.png`, `add_perfume_screen.dart:150-218`)은 `직접 등록하기` 카드를 2,000개 전체 결과 목록의 **맨 아래**에 둡니다. 상단 `SubPage.trailing`에도 버튼이 없어, 검색어를 치기 전이나 넓은 키워드(예: `조말론` 25개, `장미` 383개)를 쳤을 때는 아예 직접 등록 기능이 있는지조차 안 보입니다.
     - `CatalogScreen`(`catalog_screen.dart:456-505`)은 결과가 **1개라도 있으면** `_emptyResult` 안의 `직접 등록하기` 버튼이 아예 사라집니다(예: 없는 향수 `"샤넬 가브리엘 로"` 대신 `"샤넬"`이나 비슷한 단어가 1개 걸리면 직접 등록 진입로가 사라짐).
  3. **기록 시트 `[Q 찾기]`의 혼동과 검색어 유실**:
     - `RecordSheet._ensurePickCache`(`record_sheet.dart:1147-1160`)는 **PRO 사용자에게도 내 컬렉션에 담은 향수만** 검색합니다(PRO는 컬렉션에 안 담아도 바로 기록 가능한데도!). 게다가 검색창 힌트는 `'브랜드·향수 이름·노트'`로 되어 있어 전체 카탈로그 검색창처럼 오해하기 쉽습니다. 무료 사용자는 컬렉션이 최대 8개(본품 5 + 샘플 3)뿐인데도 `[Q 찾기]`가 열려 혼동을 키웁니다.
     - 기록 시트 `[Q 찾기]`에서 `"조건에 맞는 보유 향수가 없어요"`가 떠서 오른쪽 `[+ 향수 추가]`(`_openAddPerfume`, 1089~1098줄)를 누르면, **방금 친 검색어 `_query`가 `AddPerfumeScreen`으로 넘어가지 않아** 같은 글자를 처음부터 다시 쳐야 합니다.
- **근거**: `코드로 확인` (`catalog_screen.dart:456-505, 1275-1298`, `add_perfume_screen.dart:81-117, 150-218`, `record_sheet.dart:1089-1098, 1147-1160, 1386-1437`).
- **고치는 방법 (구체적 화면 배치)**
  1. 검색창 4곳 모두 입력값이 비어 있지 않을 때 오른쪽에 `×` 지우기 버튼(`suffixIcon`) 추가 (`TextEditingController` 연결).
  2. `AddPerfumeScreen` 상단 머리줄 오른쪽(`SubPage.trailing`)에 작은 텍스트 버튼 `직접 등록`을 항상 배치하고, `CatalogScreen`에서도 검색어가 입력된 상태라면 목록 맨 아래에 작은 `찾는 향수가 없나요? 직접 등록하기` 링크를 유지합니다.
  3. `RecordSheet`:
     - `_openAddPerfume` 호출 시 `AddPerfumeScreen.route(pickMode: true, initialQuery: _query.trim())`로 검색어를 그대로 넘겨 즉시 결과가 뜨게 합니다.
     - 무료 사용자이고 보유 향수가 5개 이하이면 `[Q 찾기]` 버튼을 숨기고 `[+ 추가]`만 두어 가로 목록을 깔끔하게 합니다(6개 이상이거나 PRO일 때만 표시). 힌트 문구도 `'내 컬렉션에서 찾기'`(PRO가 전체 검색을 지원하면 `'전체 향수에서 찾기'`)로 정확히 맞춥니다.
- **부작용**
  - `AddPerfumeScreen` 상단에 `직접 등록` 버튼이 보이면 이미 카탈로그에 있는 향수를 검색도 안 해 보고 직접 등록하는 사람이 소수 늘 수 있습니다. 버튼 문구를 강하지 않은 보조 텍스트(`직접 등록`)로 두고, 검색창 `autofocus: true`를 유지해 검색이 먼저 눈에 들어오게 합니다.

---

### 7. [P1] 살까 말까 질문 다중 적체(6~9개+) 시 '다시 고르기' 증발 · 일괄 넘기기 불가 · 시각 1분 수정 시 답 경고 없이 삭제

- **어떤 조작**
  1. 샘플 2~3개를 24시간 안에 여러 번 뿌려 홈의 살까 말까 질문이 2~6개(무료 샘플 3개면 최대 9개, PRO는 그 이상) 쌓인 상태에서 첫 번째 질문에 답합니다. 이때 손가락이 미끄러져 `아니요`를 잘못 누릅니다.
  2. 아침 출근길에 바빠서 쌓여 있는 6개 질문을 잠시 치워 두고 싶습니다.
  3. 이미 살까 말까 답을 남긴 샘플 기록의 시각을 일기장에서 1분만 고칩니다(예: `오전 8:31 → 오전 8:30`).
- **무슨 일**
  1. **질문이 2개 이상 쌓이면 '다시 고르기(실수 복구)' 카드가 증발함**: `WearCheckCard`(`wear_check_card.dart:130-185`)는 두 번째 선택지(잔향·재사용 의사)를 누르는 즉시 자동 저장합니다. 질문이 1개뿐일 때는 방금 답한 카드(`_AnsweredCard`, 285줄)가 떠서 **`다시 고르기`** 버튼으로 실수를 고칠 수 있습니다. 그러나 **대기 질문이 1개라도 더 있으면 249줄(`if (pending != null)`)이 즉시 다음 질문 카드를 그려 버려 `_AnsweredCard`를 영영 건너뜁니다.** 앱 전체에서 `saveWearCheck`를 호출하는 화면은 이 카드 한 곳뿐이고, 저장 토스트(`답을 남겼어요`)에도 `[되돌리기]`가 없어 **잘못 누른 답을 고칠 방법이 앱 안에 없습니다.** (향수 상세 `MyBottleCard` 안의 `embedded` 모드도 239줄 `answered = embedded ? null` 때문에 똑같이 복구 불가.)
  2. **6~9개가 쌓였을 때 선택·일괄 건너뛰기 불가**: `openWearChecks`(`sample_verdict.dart:60-89`)는 24시간 내 미응답 샘플 기록을 향수당 최대 3개씩 쌓습니다. 홈에서는 가장 오래된 1개만 보여 주고(`대기 중 5개`), 원하는 향수만 골라 답하거나 한 번에 `"나중에"`로 접을 수 없습니다. 치우려면 `X`를 6번 눌러야 하며, `X`를 실수로 눌러도 되돌리기(Undo)가 없어 영구 건너뛰기(`dismissed`) 처리됩니다.
  3. **샘플 기록 시각을 1분만 고쳐도 저장된 살까 말까 답이 경고 없이 삭제됨**: `SprayLog.edited()`(`lib/data/models.dart:819-826`)는 `sprayedAt.isAtSameMomentAs(this.sprayedAt)`이 `false`이면(1분만 달라도!) 저장해 둔 `check`를 `null`로 지워 버립니다. 그런데 `WhenSheet`(`when_sheet.dart:235-254`)는 날짜가 바뀔 때 날씨 삭제만 경고할 뿐, **살까 말까 답이 지워진다는 안내는 전혀 주지 않습니다.**
- **근거**: `재현함` — 재현 테스트 3번(대기 질문 2개일 때 `wear_check_repick_button` 미노출 + 바로 두 번째 향수 `블랑쉬` 노출) 및 단위 검증(`SprayLog.edited` 1분 변경 시 `check == null`) 통과.
- **고치는 방법 (구체적 화면 배치)**
  1. **어디서나 실수 복구**: 답을 저장할 때 띄우는 토스트(`답을 남겼어요`)에 `[되돌리기]`(5초)를 추가합니다. 대기 질문이 있든 `MyBottleCard` 안이든 1탭으로 방금 답을 취소하고 다시 고를 수 있습니다.
  2. **다중 질문 적체 시 '일기 중심' 유지 배치** (`AGENTS.md` 4장 준수: 샘플·살까 말까가 홈 일기를 덮지 않도록):
     - 대기 질문이 2개 이상이면 카드 우상단에 `< 1 / 6 >` 넘김 화살표를 두어 원하는 샘플부터 답할 수 있게 하고, `X`를 눌렀을 때도 `[되돌리기]` 토스트를 붙입니다.
     - 질문이 3개 이상 쌓이면(또는 사용자가 `접기`를 누르면) 319px짜리 큰 카드 대신 1줄짜리 얇은 띠(`답할 샘플 6개 · 펼쳐서 답하기 ▾`)로 접어 홈의 오늘 추천·최근 향수를 가리지 않게 합니다.
  3. **시각 수정 시 데이터 보존 및 경고**: 같은 날 내에서 소폭 시각을 고칠 때 `check.answeredAt.isAfter(newSprayedAt)`이면 `check`를 지우지 않고 유지합니다(경과 시간은 `sampleVerdictFor`가 `answeredAt - sprayedAt`으로 동적 계산하므로 안전). 향수를 바꾸거나 `answeredAt`보다 늦은 시각으로 옮겨 정말 `check`가 지워져야 할 때만 `WhenSheet`/수정 화면에 `"시각/향수를 바꾸면 이 기록의 살까 말까 답이 초기화돼요"`라고 미리 알려 줍니다.
- **부작용**
  - 3개 이상일 때 접힌 띠로 시작하면 살까 말까 응답률이 소폭 낮아질 수 있습니다. 대신 1~2개일 때는 지금처럼 펼쳐 보여 주고, 3개 이상 적체됐을 때만 접기 버튼(또는 컴팩트 모드)을 제공하면 응답률과 홈 쾌적함을 모두 잡을 수 있습니다.

---

### 8. [P2] 홈·기록 탭 권유 카드 겹침과 한 손 사용 불편 (홈 455px 적체 · 기록 탭 165px 백업 카드 · 상단 4초 토스트 · 빈 홈 Top 3 동작)

- **어떤 조작**
  1. 매달 1일 새 향기 캐릭터가 도착한 날 샘플 다시 묻기 질문까지 뜬 상태로 홈 화면을 엽니다.
  2. 기록 10건 이상을 쌓은 뒤 백업을 아직 안 한 상태로 기록 탭(`04_diary.png`)을 엽니다.
  3. 한 손으로 화면 맨 아래 `[저장]`을 누른 직후, 방금 저장한 일기를 보려고 토스트의 `[보기]`를 누르려 합니다.
  4. 컬렉션이 비어 있는 상태로 홈 화면(`00_start.png`)에 들어가 날씨 Top 3에 뜬 향수를 구경하려고 탭합니다.
  5. 일기장에서 기록 날짜를 2달 전으로 옮기려고 `WhenSheet` 날짜 바퀴를 돌립니다.
- **무슨 일**
  1. **홈 권유 카드 동시 겹침 (455px 적체)**: `LoginNudgeCard`는 다른 카드 3종을 모두 확인해 겹치지 않지만(`login_nudge_card.dart:26-29`), **`CharacterArrivalCard`(`character_arrival_card.dart:19-20`)는 `WearCheckCard`나 `SampleEndCard`의 노출 여부를 확인하지 않습니다.** 재현 측정 결과 411×891 화면에서 `WearCheckCard`(319px) + `CharacterArrivalCard`(124px)가 동시에 쌓여 **총 455px(`y=424~879`)**을 차지하며, 날씨 Top 3·최근 쓴 향수·오늘의 기록을 첫 화면 밖으로 완전히 밀어냅니다(`01_today.png`에서도 캐릭터 카드 하나만으로 날씨 Top 3가 하단 탭 바에 반쯤 가려짐).
  2. **기록 탭 백업 권유 카드 165px 점유**: `04_diary.png`에서 `BackupReminderCard`(`backup_reminder_card.dart:77-128`)가 주간 달력 + 일기장 위에 약 165px 높이로 자리 잡아 일기장 본문을 아래로 누릅니다. 360×740 이하 작은 폰이나 큰 글자(1.4배+)에서는 일기장 사진·메모 영역이 더 좁아집니다.
  3. **상단 4초 토스트 `[보기]` 한 손 도달 어려움**: 기록 저장 후 뜨는 `"기록했어요 · [향수] 2회 [보기]"` 토스트(`app_toast.dart:125, 224`)는 6.7~6.9인치 대화면 폰에서 엄지가 가장 닿기 힘든 **화면 맨 꼭대기(`top: pad.top + 12`)**에 **4초**만 떴다가 사라집니다. 바로 직전에 엄지는 화면 맨 아래 `[저장]`을 누르고 있었기 때문에 한 손으로 누르기 어렵습니다.
  4. **빈 컬렉션 홈 Top 3 탭 시 상세 대신 '컬렉션 추가' 팝업**: `00_start.png`에서 컬렉션이 비어 있을 때 홈의 날씨 Top 3는 전체 카탈로그 추천 향수 3개를 보여 줍니다. 사용자가 어떤 향인지 보려고 카드를 누르면 `home_screen.dart:243`이 `showRecordSheet(context, initial: p)`를 호출해, 향수 설명도 안 보여 주고 다짜고짜 **`"컬렉션에 담고 시작할까요?"`** 창을 띄웁니다.
  5. **`WhenSheet` 366일 직선 바퀴**: `when_sheet.dart:52-156`은 날짜를 1년(366칸)짜리 바퀴 하나로만 고르게 되어 있어 1~3달 전으로 옮기려면 여러 번 굴려야 합니다.
- **근거**: `재현함` — 재현 테스트 4번(`wearCard=424..743`, `charCard=755..879`, `totalPromptH=455.0`), 스크린샷(`00_start.png`, `01_today.png`, `04_diary.png`), `app_toast.dart`·`home_screen.dart`·`when_sheet.dart` 코드 확인.
- **고치는 방법 (구체적 화면 배치)**
  1. **홈 "권유 카드 1장 원칙"**: `CharacterArrivalCard`가 `pendingWearCheckProvider == null && wearCheckAnsweredProvider == null`일 때만 홈에 뜨게 합니다(캐릭터 도착 배지 점은 이미 기록 탭 `캐릭터` 버튼에도 켜지므로 놓칠 염려가 없습니다).
  2. **기록 탭 백업 권유 슬림 배너화**: `BackupReminderCard`를 165px짜리 3단 카드 대신 1줄 얇은 띠(높이 약 52px: `🔒 기기에만 있어요 · 백업하기 >  ✕`)로 줄입니다.
  3. **액션 토스트 하단 배치 + 5초 유지**: `[보기]`·`[되돌리기]` 버튼이 있는 토스트(`_hasAction == true`)만 하단 탭 바 바로 위(`bottom: tabBarRoom(context) + 12`)에 5초간 띄워, `[저장]`을 누른 엄지가 1cm만 올라가면 바로 누를 수 있게 합니다(단순 알림 토스트는 상단 유지).
  4. **빈 컬렉션 홈 Top 3 탭 동작**: `_picksOwned == false`일 때 카드를 탭하면 `perfumeDetailRoute(p)`로 향수 상세를 열어 향·노트를 먼저 구경하게 합니다.
  5. **`WhenSheet` 달력 전환 버튼**: 날짜 바퀴 위 제목 줄 오른쪽에 작은 `[달력]` 아이콘을 두어, 1~2주는 바퀴로, 몇 달 전은 월간 달력으로 바로 찍게 합니다.
- **부작용**
  - 액션 토스트를 하단에 띄우면 키보드가 열린 화면에서는 키보드 위(`viewInsets.bottom + 12`)로 올려야 가리지 않습니다. `MediaQuery.viewInsetsOf(context).bottom`을 함께 반영하면 겹침을 막을 수 있습니다.

---

## 같은 갈래 앱과 비교한 개선 제안 (아로메모 정체성에 맞춘 설계)

`AGENTS.md` 4장의 확정 결정(**향수 일기 중심**, 무료 본품 5+샘플 3 유지, 재촉 알림·로그인 팝업·MBTI 금지)을 100% 지키면서, 같은 갈래에서 사용성이 호평받는 앱들의 핵심 원리만 뽑아 아로메모에 맞게 적용했습니다.

| 참고 갈래 / 앱의 강점 | 아로메모에 맞게 바꾼 구체적 화면 배치 제안 |
| --- | --- |
| **30초 매일 기록** (Daylio · Bearable: 열자마자 엄지 영역에서 2~3탭 완료, 머리글 날짜 바로 수정) | **기록 시트(`RecordSheet`) 상단~중단 재배치**:<br>① 머리글: `뿌리기` / `12월 27일 · 오전 8:20 ▾` (탭 → `WhenSheet`로 과거 시각 즉시 선택)<br>② 1단계 향수 가로 줄 바로 아래 **44px 요약 줄 제거** → 3단계 제목 옆 작은 추천 배지(`추천 2~3회`)로 이동<br>③ 2단계 `언제?` 칩 맨 왼쪽에 **현재 시각 추천 시점** 고정 배치<br>④ 3단계 `어디에?` 아바타 바로 위에 **엄지용 빠른 분사 1줄 칩** (`[지난번과 똑같이]` `[손목 2번]` `[목 2번]` `[옷 1번]`) → 스크롤 0회, 3탭 5초 완료 |
| **감성 일기 회고** (Day One · 무다(Mooda): 적은 글 탭 → 바로 수정, 태그·키워드·사진 필터 검색, 삭제 시 Undo) | **기록 탭(`HistoryScreen`)과 일기장 카드(`DiaryEntryCard`)**:<br>① 기록 탭 상단: `[🔍]` `[캐릭터]` `[통계]` — 검색 시트에서 향수·메모·`#태그`·사진 있는 날 필터 후 누르면 그 페이지로 점프<br>② 백업 권유는 1줄 얇은 배너(52px)로 축소해 일기장 카드가 첫 화면의 주인공이 되게 함<br>③ 일기장 메모 줄은 글이 이미 있어도 탭 → 바로 `한 줄 고치기`, 하단 향수 줄(`>`) 탭 → 향수 상세<br>④ 기록 삭제 토스트에 `[되돌리기]` 추가 + 액션 토스트는 하단 엄지 위치로 이동 |
| **향수 컬렉션 관리** (Parfumo · Sniff: 담을 때 본품/샘플 즉시 구분, 라인명·약어·오타 허용 검색) | **담기 & 검색 흐름**:<br>① `StartScreen` 상단에 `본품 N/5 · 샘플 M/3` 표시, 본품 5병 뒤 6번째 탭은 자동으로 샘플로 선택<br>② 본품 5병이 찬 뒤 추가 버튼을 누르면 결제창 대신 `[샘플로 담기 (남은 M자리)] / [PRO로 본품 무제한]` 2지선다 먼저 제시<br>③ 검색창 4곳 모두 `×` 버튼 + `AddPerfumeScreen` 우상단 `직접 등록` 상시 배치 + 일본어 향수명·`레플리카`/`BR540`/`TF`/`LV`·`~향` 제거·1글자 오타 보정 |
| **차분한 오늘 화면** (북모리 등 독서/습관 기록 앱: 홈 권유 카드 1장 원칙) | **홈(`HomeScreen`) 카드 우선순위 정리**:<br>① 히어로 카드 아래 권유 카드는 **항상 1장만** 노출(`살까 말까 > 캐릭터 도착 > 다 쓴 샘플 > 로그인 권유`)<br>② 살까 말까가 3개 이상 쌓이면 `답할 샘플 N개 · 펼쳐서 답하기 ▾` 1줄 띠로 접어, "샘플은 곁들인 기능, 중심은 향수 일기" 원칙을 화면에서도 지킴 |

---

## 재현 테스트 코드

아래 두 테스트를 워크트리의 `test/_audit_tmp/`에 만들어 `flutter test`로 실행·통과 확인한 뒤, 규칙에 따라 임시 폴더를 삭제하고 `git status`가 깨끗한 상태로 되돌렸습니다.

### 1) 검색 73개 실측 테스트 (`search_audit_test.dart`, 1/1 통과)

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';

void main() {
  test('audit search queries across catalog and add/record rankers', () {
    const queries = [
      '블랑쉬', '조말론 우드세이지', '딥티크 플레르드뽀', '딥디크 도손', '산탈33',
      '어벤투스', '아벤투스', '어나더13', '아나더13', '샹탈 33', '우드세이지엔씨솔트',
      '블란쉬', '필로시쿠스', '니샤네 하시바트', '레플리카', 'replica',
      'ディプティック', 'ディプティック フィロシコス', 'シャネル チャンス',
      'ジョーマローン イングリッシュペアー', 'シロ サボン', 'ローズ', 'バニラ',
      'br540', 'tf', 'lv', 'ysl', 'mfk', 'jm', '산마노', 'ㅂㅇㄹㄷ',
      'dior savage', 'diptique', 'byrdo',
      '장미', '장미향', '무화과', '비누', '비누향', '우디', '우디향',
      '복숭아향', '바닐라향', '머스크향',
    ];
    for (final q in queries) {
      final matched = sampleCatalog.where(Perfume.matcher(q)).toList();
      final catalogOrder = [
        for (final g in organizeCatalog(matched, sort: CatalogSort.defaultOrder, query: q))
          ...g.items,
      ];
      final addOrder = Perfume.rankByQuery(matched, q);
      final top3 = catalogOrder.take(3).map((p) => '${p.brandKo} ${p.nameKo}').join(' | ');
      final diff = addOrder.isNotEmpty && catalogOrder.isNotEmpty && addOrder.first.id != catalogOrder.first.id
          ? ' [Add#1: ${addOrder.first.brandKo} ${addOrder.first.nameKo}]'
          : '';
      // ignore: avoid_print
      print('Q="$q" => count=${catalogOrder.length} | Top3=$top3$diff');
    }
  });
}
```

### 2) 무료 샘플 차단 · 살까 말까 다시 고르기 증발 · 홈 455px 적체 · 기록 시트 손목 가림 재현 테스트 (`ux_repro_test.dart`, 5/5 통과)

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/home/wear_check_card.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/start/start_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/screen_boot.dart';

void main() {
  setUpAll(loadKoreanFont);

  testWidgets('1. StartScreen에서 본품 5개를 고르면 샘플 3자리가 남아도 6번째 타일을 샘플로 고를 수 없다', (tester) async {
    await bootScreen(
      tester,
      const StartScreen(),
      pro: const ProState(active: false, source: ProSource.store),
      size: const Size(411, 891),
    );
    const ids = [
      'diptyque_philosykos', 'byredo_blanche', 'chanel_chance_tendre',
      'lelabo_santal33', 'jm_pear_freesia', 'pdm_delina',
    ];
    for (final id in ids) {
      await tester.tap(find.byKey(Key('start_tile_$id')));
      await settle(tester, 2);
    }
    expect(find.byKey(const Key('start_limit_notice')), findsOneWidget);
    expect(find.byKey(const Key('start_kind_sample_pdm_delina')), findsNothing);
    expect(find.text('5개 담고 시작하기'), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('2. 무료 5본품 상태에서는 샘플 3자리가 비어 있어도 기본 canAdd(id)가 false다', (tester) async {
    final c = await bootScreen(
      tester,
      const SizedBox(),
      collection: const {
        'mfk_br540_extrait', 'dior_miss_dior_parfum', 'byredo_blanche',
        'creed_aventus', 'tf_oud_wood',
      },
      pro: const ProState(active: false, source: ProSource.store),
    );
    expect(collectionCount(c.read(collectionProvider), c.read(bottleSettingsProvider), BottleKind.full), 5);
    expect(collectionCount(c.read(collectionProvider), c.read(bottleSettingsProvider), BottleKind.sample), 0);
    expect(c.read(collectionProvider.notifier).canAdd('diptyque_philosykos'), isFalse);
    expect(c.read(collectionProvider.notifier).canAdd('diptyque_philosykos', kind: BottleKind.sample), isTrue);
    await closeScreen(tester);
  });

  testWidgets('3. 살까 말까 질문이 2개 이상 쌓였을 때 답하면 다시 고르기 카드가 건너뛰어진다', (tester) async {
    final now = DateTime(2026, 12, 27, 18, 0);
    final c = await bootScreen(
      tester,
      const Scaffold(body: WearCheckCard()),
      overrides: [diaryClockProvider.overrideWithValue(() => now)],
    );
    c.read(collectionProvider.notifier).addAll({
      'diptyque_philosykos': BottleKind.sample,
      'byredo_blanche': BottleKind.sample,
    });
    c.read(logsProvider.notifier)
      ..add(SprayLog(
        id: 'log-1', perfumeId: 'diptyque_philosykos',
        sprayedAt: now.subtract(const Duration(hours: 5)),
        occasion: Occasion.beforeWork, points: const {BodyPart.wristL: 1}, askAfterMinutes: 120,
      ))
      ..add(SprayLog(
        id: 'log-2', perfumeId: 'byredo_blanche',
        sprayedAt: now.subtract(const Duration(hours: 4)),
        occasion: Occasion.goingOut, points: const {BodyPart.wristR: 1}, askAfterMinutes: 120,
      ));
    await settle(tester, 3);
    await tester.tap(find.byKey(const Key('wear_check_stay_strong')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('wear_check_again_no')));
    await settle(tester, 4);
    expect(c.read(logsProvider).firstWhere((l) => l.id == 'log-1').check?.again, WearAgain.no);
    expect(find.byKey(const Key('wear_check_repick_button')), findsNothing);
    expect(find.textContaining('블랑쉬'), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('4. 홈에서 다시 묻기 카드와 캐릭터 도착 카드가 동시에 겹쳐 노출된다', (tester) async {
    final now = DateTime(2026, 12, 27, 18, 0);
    final c = await bootScreen(
      tester,
      const Scaffold(body: HomeScreen()),
      collection: const {'diptyque_philosykos', 'byredo_blanche'},
      overrides: [diaryClockProvider.overrideWithValue(() => now)],
      size: const Size(411, 891),
    );
    c.read(collectionProvider.notifier).addAs('diptyque_philosykos', BottleKind.sample);
    final logs = c.read(logsProvider.notifier);
    for (var i = 1; i <= 16; i++) {
      logs.add(SprayLog(
        id: 'nov-$i', perfumeId: 'byredo_blanche',
        sprayedAt: DateTime(2026, 11, i, 9, 0),
        occasion: Occasion.beforeWork, points: const {BodyPart.wristL: 1},
      ));
    }
    logs.add(SprayLog(
      id: 'sample-today', perfumeId: 'diptyque_philosykos',
      sprayedAt: now.subtract(const Duration(hours: 4)),
      occasion: Occasion.goingOut, points: const {BodyPart.wristL: 1}, askAfterMinutes: 120,
    ));
    await settle(tester, 4);
    final wearRect = tester.getRect(find.byKey(const Key('wear_check_card')));
    final charRect = tester.getRect(find.byKey(const Key('character_arrival_card')));
    // 실측: wearCard=424..743, charCard=755..879, totalPromptH=455.0
    expect(charRect.bottom - wearRect.top, greaterThan(400));
    await closeScreen(tester);
  });

  testWidgets('5. RecordSheet(411x891)에서 향수 선택 후 손목 부위가 저장 바 아래로 밀린다', (tester) async {
    final p = sampleCatalog.firstWhere((e) => e.id == 'byredo_blanche');
    await bootScreen(
      tester,
      opener((ctx) => showRecordSheet(ctx, initial: p)),
      collection: {'byredo_blanche', 'diptyque_philosykos', 'lelabo_santal33'},
      size: const Size(411, 891),
    );
    await tester.tap(find.text('open'));
    await settle(tester, 5);
    final bodyMapRect = tester.getRect(find.byType(BodyMap));
    final saveBarRect = tester.getRect(
      find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SaveBar'),
    );
    final approxWristY = bodyMapRect.top + bodyMapRect.height * 0.90;
    // 실측: bodyMap=508.6..861.0, approxWristY=825.8 > saveBarTop=821.0
    expect(approxWristY, greaterThan(saveBarRect.top));
    final firstChip = find.byWidgetPredicate((w) => w.runtimeType.toString() == 'OccasionChip').first;
    expect((tester.widget(firstChip) as dynamic).occasion, Occasion.afterShower);
    await closeScreen(tester);
  });
}
```

---

## 보았지만 문제없던 곳

- **첫 기록 시트(`FirstRecordSheet`)**: 온보딩 직후 첫 향수와 `손목 2번`이 미리 선택돼 있어 단 1탭(`기록하기`)으로 첫 일기를 완성할 수 있고, 저장 뒤 동의 창·스티커 축하 창이 토스트가 끝날 때까지 기다려 겹치지 않습니다(`app_shell.dart:303`).
- **기록 시트 실수 방지 장치**: 작성 중 X·뒤로가기·바깥 탭·끌어내리기 4경로 모두 `DiscardGuard`로 보호되고, 고치기 시트에서 원래 값으로 되돌리면 `바꾼 내용이 없어요`로 저장이 비활성화되며, 완료를 안 누른 커스텀 태그·메모도 저장 시 누락 없이 반영됩니다. 중복 탭 방지(`_saving`)도 잘 들어 있습니다.
- **기록 수정 되돌리기(Undo)**: 사진 파일을 포함한 수정 내역 전체를 1탭으로 원상 복구하는 로직이 탄탄하게 구현돼 있습니다(`record_sheet.dart:1013-1032`, `test/edit_log_test.dart`).
- **큰 글자(1.3~2.0배) 넘침 및 접는 폰 대응**: 지난 12-18·12-22·12-27 점검을 거쳐 `FittedBox`, `withClampedTextScaling`, `SideSafe`, `pushGlassSheet`, `scrollTogether` 등이 꼼꼼히 적용돼 있어 치명적인 글자 잘림이나 레이아웃 깨짐이 보이지 않았습니다.
- **로그인 권유 카드(`LoginNudgeCard`)**: 다른 3종 카드가 떠 있을 때는 숨고(`login_nudge_card.dart:26-29`), 팝업 없이 조용히 닫히는 구조라 규칙과 UX 모두 적절합니다.
- **검색 기본기와 속도**: 2,000종 검색 캐시(`_nameHayCache`), 띄어쓰기·악센트·전각/반각·히라가나↔가타카나 흡수, `N°5 → 넘버5`, 이솝 리뉴얼 전후 이름 지원, 일본어 브랜드 131종 별칭이 빠르고 정확하게 작동합니다.

---

## 확인하지 못한 것

- **실제 스마트폰 체감 측정**: 에뮬레이터·실기기 없이 코드·테스트·캡처로 진단했으므로, 실제 Android/iPhone에서의 정확한 소요 시간(초), 키보드 올라옴/내려감 속도, 한 손 엄지 도달감, `BodyMap`에서 인접한 부위(예: 왼쪽 목·오른쪽 목)의 실수 터치 빈도는 실기기 확인이 필요합니다.
- **화면 낭독기(TalkBack / VoiceOver) 실제 음성 흐름**: `Semantics` 속성 코드는 확인했으나 실제 기기에서의 초점 이동 순서와 낭독 자연스러움은 확인하지 못했습니다.
- **일본어 2,000종 전수 표기**: 대표 인기 향수 4종으로 일본어 향수명 미지원 자체를 확인했으며, 2,000종 전체에 대한 일본어 가타카나 표기 검수는 범위 밖입니다.
- **실물 접는 폰(iPhone Duo · Z Fold8 · Z Flip8) 및 다크 모드 대비**: 411×891 라이트 모드 캡처와 코드만 확인했습니다.
