# 범위 5: 아바타 화풍·아트 디렉션 진단 및 개선안 — Gemini Neon

> 기준 커밋 `ab1be4f` · 작성일 `2026-12-27` · 저장소 코드 무변경(진단·시안 전용)
> 시안 저장 폴더: `D:\ComfyUI_dl\avatar_v3_concepts\neon\` (4장 생성 완료 · 2차 4장은 내장 Nano Banana 3 서버 용량 오류 `HTTP 503`으로 규칙에 따라 즉시 중단)

---

## 한 줄 결론

지금 v2 종이인형 아바타가 "안 예쁘고 단순한 2D"로 보이는 핵심 원인은 **100만 가지 파츠 조합을 위해 포기한 3가지 — ① 좌우 대칭 경직 A-포즈, ② 2000년대 플래시 게임 같은 균일한 검정 외곽선과 색이동 없는 회색 틴트, ③ 따뜻한 수채화 배경(`assets/scenes/`) 위에 접지 그림자도 없이 떠 있는 조명 불일치**입니다. **가장 추천하는 길은 방안 1 「포슬린 구아슈 에디토리얼 — 완성형 페르소나 + 큐레이션 룩북」**(확신도 **78%**)으로, 커스터마이징 파츠 합성을 과감히 내려놓는 대신 앱의 수채화 일기장 세계관과 100% 숨 쉬는 감성 패션 일러스트 16명×4룩으로 전환하는 것입니다. 단, 내장 생성 도구 `503` 오류로 동일 인물 일관성 시안을 아직 못 확인했으므로 **3일 숫자 파일럿**으로 먼저 검증하고, 불합격 시 출시 전 즉시 적용 가능한 **방안 4(기존 v2 에셋 리터치 + 셰이더 조명)**로 안전하게 착지하는 2중 안전망을 권합니다.

---

## 1. 지금 아바타가 왜 안 예쁜지 (화면·코드 구체 진단)

실제 렌더링 화면(`screens/01_today.png`, `04_diary.png`, `06_record_0.png`, `06_record_1.png`, `12_avatar_0.png`, `13_stickers_0.png`, `14_starter_looks.png`, `15_looks_big.png`), 제작 검수 시트(`D:\ComfyUI_dl\avatar_v2_pilot\review_sheets\back.png`, `production\review\final_faces.png`, `final_hairs.png`, `final_outfits_male.png`), 배경 원화(`assets/scenes/scene_cafe.jpg`, `scene_bedroom_cozy.jpg`, `assets/app_icon.webp`)와 렌더링 코드를 끝까지 대조한 진단입니다.

### 문제 목록 요약

| 번호 | 등급 | 근거 | 무엇 | 어디(파일:줄 또는 화면) | 작업량 |
| --- | --- | --- | --- | --- | --- |
| A1 | P1 | 재현함·코드로 확인 | 100% 대칭 경직 A-포즈(팔 ~18° 벌림·손가락 펼침)가 일상 장면을 마네킹·해부도처럼 만듦 | `screens/04_diary.png`, `14_starter_looks.png`, `15_looks_big.png` | 큼(화풍·구조 전환) |
| A2 | P1 | 재현함·코드로 확인 | `DiarySceneView`가 `PaperDollSprite`를 직접 그려 발밑 접지 그림자가 0(바닥 위 공중부양) | `lib/widgets/diary_scene_view.dart:95, 130-141`, `screens/04_diary.png` | 작음 |
| A3 | P1 | 재현함·코드로 확인 | 균일한 짙은 외곽선 + 1채널 회색 명도 틴트(`recolorLayer`)로 색이동 음영·원단 질감이 0 | `lib/widgets/paper_doll_avatar.dart:323-355`, `screens/15_looks_big.png` | 보통~큼 |
| A4 | P1 | 재현함·코드로 확인 | 수채화 배경의 방향광(창가 햇살·침실 스탠드)과 무지향성 아바타 조명이 충돌(단색 `modulate` 1줄뿐) | `lib/widgets/diary_scene_view.dart:47-52, 138`, `screens/06_record_0.png`, `assets/scenes/scene_bedroom_cozy.jpg` | 보통 |
| A5 | P1 | 재현함·코드로 확인 | 12종 얼굴이 동일 외곽선 안 이목구비만 갈아 끼운 '증명사진 가면' 구조라 작은 화면에서 구별 불가·매력 저하 | `production/review/final_faces.png`, `screens/01_today.png`, `lib/widgets/paper_doll_avatar.dart:569-600` | 보통 |
| A6 | P2 | 재현함 | 6.3~6.8등신 어정쩡한 비례(패션 일러스트의 늘씬함도, 아트토이의 귀여움도 아님) | `screens/14_starter_looks.png`, `15_looks_big.png` | 큼 |
| A7 | P2 | 코드로 확인 | 옷 아래 3px 균일 블러 그림자가 시폰·니트·코트 두께 차이를 뭉개고, 피부 `tintSkin`에 혈색(SSS)이 없음 | `lib/widgets/paper_doll_avatar.dart:360-384, 551-565` | 작음~보통 |
| A8 | P2 | 코드로 확인 | 히잡이 헤어 슬롯·헤어 염색 팔레트(`avatarHairColors`)에 묶여 의상 톤과 조화로운 스카프 색을 쓰기 어려움 | `lib/data/paper_doll_manifest.dart:451`, `PRODUCTION_PLAN.md:117` | 작음 |

### 8개 미술 축별 상세 분석

1. **자세(Pose) — 가장 치명적인 감성 파괴 요인 (`재현함`)**
   - `14_starter_looks.png`, `15_looks_big.png`, `04_diary.png`를 보면 여성 아바타는 양팔을 약 18° 벌리고 손가락을 쫙 편 좌우 완전 대칭 A-포즈이고, 남성은 팔을 몸에 바짝 붙인 차렷 자세입니다.
   - 옷을 갈아입히는 편집기(`12_avatar_0.png`)에서는 마네킹처럼 참을 수 있지만, **카페 바닥 한가운데(`04_diary.png`)나 침실 한가운데(`06_record_0.png`)에 그 자세 그대로 세워 두면 "향수를 뿌리고 외출하는 나"가 아니라 "3D 리깅 전 마네킹을 사진에 오려 붙인 느낌"**이 납니다.
2. **장면과의 어울림·조명 (`재현함·코드로 확인`)**
   - Aromemo의 배경 19종(`assets/scenes/scene_cafe.jpg`, `scene_bedroom_cozy.jpg`)과 앱 아이콘(`assets/app_icon.webp`)은 **따뜻한 세피아 펜선 + 수채 종이 결 + 방향성이 뚜렷한 창가 햇살/노란 스탠드 빛**으로 수준 높게 통일되어 있습니다.
   - 반면 `lib/widgets/diary_scene_view.dart:130-141`은 `AvatarView`의 발밑 그림자(`avatar_painter.dart:63-81`)를 쓰지 않고 `PaperDollSprite`를 직접 얹어 **카페 바닥에 신발 접지 그림자가 아예 없습니다(`04_diary.png`)**. 조명 보정도 `_avatarTint`로 단색 `BlendMode.modulate`를 1번 곱할 뿐(`diary_scene_view.dart:47-52, 138`)이라, `06_record_0.png`에서 오른쪽 침실 스탠드가 환하게 빛나는데도 아바타는 정면 형광등 아래 서 있는 듯 붕 뜹니다.
3. **선(Lineart) (`재현함`)**
   - `15_looks_big.png`를 확대해 보면 2~3px 굵기의 균일한 진한 다크 브라운/검정 닫힌 외곽선이 얼굴·팔·옷 주름·신발까지 한결같이 둘러싸고 있습니다.
   - 필압 강약이 없고 빛 받는 경계에서도 선이 풀리지 않아 **2000년대 플래시 옷입히기 게임이나 의류 도식화(flat technical sketch)** 인상을 주며, 배경의 부드러운 수채화 선과 날카롭게 충돌합니다.
4. **명암·색·원단 질감 (`코드로 확인·재현함`)**
   - `lib/widgets/paper_doll_avatar.dart:323-355`의 `recolorLayer`는 회색 명도 1채널(`g`)에 선택한 단색을 그대로 곱하고(`cr * f`), 밝은 부분은 흰색 쪽으로만 섞습니다.
   - 실제 회화에서 예쁜 색감의 핵심인 **색상 이동(Hue-Shift — 그림자가 탁한 회색이 아니라 보라·로즈·인디고 쪽으로 살짝 이동하는 효과)**이 0이기 때문에, 핑크 원피스·카멜 재킷·라벤더 후드(`15_looks_big.png`) 모두 빛 빠진 단색 플라스틱처럼 밋밋하고 니트·데님·실크·울 같은 재질 차이가 전혀 느껴지지 않습니다.
   - 피부 역시 `tintSkin`(`paper_doll_avatar.dart:360-384`)이 채널별 감마만 조정해 볼·귀·무릎·손끝의 따뜻한 혈색(subsurface warmth)이 사라지고, 특히 어두운 피부톤(`15_looks_big.png` 오른쪽)에서 무릎과 쇄골 선이 인형 관절처럼 도드라집니다.
5. **얼굴 매력과 표정 (`재현함`)**
   - `production/review/final_faces.png`의 여성 7종·남성 5종은 같은 얼굴 윤곽선(턱·광대·귀) 안에 눈·코·입 레이어만 교체하는 구조입니다.
   - 눈동자 홍채의 투명한 깊이·속눈썹 볼륨·시선 방향 변화가 부족하고 전원 정면 응시 미세 미소뿐이라, `01_today.png` 우측 상단 프로필 원형이나 `13_stickers_0.png`에서 보면 "개성 없는 증명사진 도장"처럼 보입니다.
6. **비례(Proportion) (`재현함`)**
   - 현재 여성 ~6.4등신, 남성 ~6.7등신은 **패션 화보 특유의 우아한 7.2~7.5등신**에도 못 미치고, **피규어/캐릭터 특유의 사랑스러운 3.8~4.5등신**도 아닌 '어정쩡한 사실적 마네킹' 구간입니다.
7. **이음새·구조적 제약 (`코드로 확인`)**
   - 옷 아래 그림자가 `sigma: 3 * unit` 균일 블러 1종(`paper_doll_avatar.dart:551-565`)이라 얇은 여름 원피스와 두꺼운 코트가 같은 그림자를 드리웁니다.
   - 레이어를 매 프레임 최대 11~13장 겹쳐 그리는 구조라(`2026-12-22-app-audit.md` P4 미해결 항목) 시각 품질을 높이기 위해 레이어를 더 얹으면 저사양 폰 부담도 커집니다.

---

## 2. 호평받은 제작 기법·사례 10선 (원리 추출)

모든 외부 자료는 `2026-12-27` 기준 검색 요약·공식 문서·기사 기반으로 확인했습니다. 유튜브 영상은 직접 재생하지 않고 **설명·관련 기사·분석 문서만 확인**했음을 명시합니다. 어느 사례도 그림을 베끼지 않고 **제작 원리**만 가져옵니다.

| # | 사례·출처 (확인일 2026-12-27) | 호평·반응 근거 (`사례`/`공식 문서`) | 우리가 가져올 핵심 원리 |
| --- | --- | --- | --- |
| 1 | **Nomada Studio — *Gris***<br>https://www.gamesindustry.biz/balancing-beauty-and-meaning-in-gris<br>GDC 토크: https://www.youtube.com/watch?v=EPifXOASFKo *(설명·기사만 봄)* | The Game Awards 수상·호평, 감성 수채화 아트의 대표 기준점으로 업계·커뮤니티에서 꾸준히 인용 | **배경과 인물이 같은 종이·물감을 공유하는 일체감**: 인물에 진한 검정 테두리를 두르지 않고, 배경과 같은 수채 결·채도·색온도로 묶으면 단순한 형태도 예술품처럼 보임 |
| 2 | **Mountains(Ken Wong) — *Florence***<br>Apple Design Award 2018 수상작 (App Store / *It's Nice That*·*Game Developer* 특집 보도) | Apple Design Award 2018 수상, 모바일 감성 일상 스토리텔링 UI·아트의 교과서로 극찬 | **일상 일기 화풍의 절제**: 과도한 애니메이션 과장이나 정밀 실사를 버리고, 따뜻한 색연필/수채 톤 + 일상적 제스처(고개 기울임·자연스러운 손)만으로 깊은 정서적 공감을 끌어냄 |
| 3 | **Thunder Lotus — *Spiritfarer***<br>https://www.gamedeveloper.com/design/inside-the-thoughtful-design-of-thunder-lotus-s-spiritfarer | 스팀·비평가 압도적 긍정 평가, 코지 2D 손그림 캐릭터 아트의 대표 성공 사례 | **읽히는 실루엣 + 따뜻한 색선(Colored Lineart)**: 외곽선을 검정이 아닌 재료별 짙은 웜톤으로 풀고, 의상·헤어의 실루엣만으로 분위기가 읽히게 설계 |
| 4 | **Supergiant Games — *Hades***<br>https://www.youtube.com/watch?v=cYJ6d1ifSqA (*Inside Hades - 3D Modeling & Rigging*, *설명·기사만 봄*) | 다수 GOTY·아트 디렉션 수상, 2D 일러스트와 3D 캐릭터의 이질감을 없앤 파이프라인으로 개발자 커뮤니티 극찬 | **3D 일관성 + 2D 회화 텍스처 + 초상화 이원화**: 3D로 포즈·비율을 잡더라도 표면에 회화적 명암과 손선을 얹어 2D 배경에 녹이고, 가까이 보는 얼굴은 최고 밀도 2D 아트로 감정을 잡음 |
| 5 | **SouthernShotty / Clay-Doh (Blender 절차적 점토 셰이더)**<br>https://80.lv/articles/procedural-clay-doh-shader-made-in-blender/<br>https://www.youtube.com/watch?v=wTu3Xssw67Q *(기사·설명만 봄)* | 80 Level 특집 보도 및 Blender 커뮤니티에서 스톱모션·아트토이 룩의 표준 워크플로우로 높은 인기 | **촉각적 불완전함(Tactile Imperfection)**: 매끈한 플라스틱 CG 대신 무광 표면 거칠기·미세한 수공예 요철·부드러운 소프트박스 조명으로 "만져 보고 싶은 고급 미니어처" 감성 형성 |
| 6 | **Lightning Boy Studio & Cherylynn Lima (Blender 회화적 NPR 셰이더)**<br>https://www.youtube.com/@LightningBoyStudio *(설명·기사만 봄)*<br>80 Level: *How To Enhance Hand-Painting With Blender Shaders For Stylized Character Art* | 80 Level 다회 특집·Blender NPR 튜토리얼 커뮤니티의 대표 레퍼런스로 호평 | **색이동(Hue-Shift) 음영 + 프레넬 림라이트**: 어두워질수록 색상을 보라/로즈/남색으로 살짝 옮기고, 윤곽에 얇은 역광(림라이트)을 두르면 어떤 포즈·배경에서도 입체감과 생기가 살아남 |
| 7 | **Duolingo — World Characters & Rive**<br>https://blog.duolingo.com/how-duolingo-animates-its-world-characters | 글로벌 수억 사용자 기반, 캐릭터 애착과 브랜드 인지도를 끌어올린 대표 앱 디자인 시스템 사례 | **소수 완성형 캐스트의 힘**: 수백 개 파츠를 조립하는 어색한 인형보다, 개성과 비율·표정이 완벽히 다듬어진 소수의 완성형 캐릭터가 훨씬 강한 애착과 공유 욕구를 만듦 |
| 8 | **Notion Faces (Notion × BUCK)**<br>https://faces.notion.com | 2025년 1월 공개 직후 LinkedIn·X에서 대규모 자발적 프로필 교체 바이럴 발생 | **독보적 단일 화풍 + 즉각적 자기 투영**: 사실적 미남·미녀 구현에 집착하지 않고, 브랜드 고유의 일러스트 문법 안에서 다양한 피부·헤어·안경을 조화롭게 풀어내면 SNS 공유가 폭발함 |
| 9 | **Livly Island (Cocone / ENSAPIA Tokyo)**<br>https://ensapia-tokyo.com/software-design-november-2023-interview-historic-livly-island-re-launches-with-smartphone-app-part-1/ | 구글 플레이 Best of Entertainment 수상·글로벌 수백만 다운로드, 일본·아시아 여성층 높은 체류 시간 | **인물과 배경의 디오라마 밀도 통일**: 캐릭터(호문쿨루스)와 배경·소품이 같은 붓밀도·명도 대비·그림자 부드러움을 공유해야 "오래 들여다보고 싶은 나만의 작은 세계"가 완성됨 |
| 10 | **Finch: Self-Care Pet** (App Store / Google Play) + **VRoid Studio → Blender → ComfyUI 3D-to-2D 파이프라인** (https://vroid.com/en/studio, https://www.blender.org/about/license/, Mickmumpitz 등 r/comfyui 커뮤니티 워크플로우) | Finch: Apple App Store Editors' Choice, 양대 마켓 4.9★·수백만 다운로드 / VRoid+Blender+ComfyUI: 1인 개발자·인디 크리에이터 커뮤니티에서 무료 상업 제작 루트로 호평 | **감정적 안전감 + 하이브리드 자동화**: 일기·셀프케어 앱 아바타는 완벽한 시뮬레이션보다 따뜻한 위로감이 핵심이며, 비전공 1인 개발자는 무료 3D 베이스로 구조(포즈·앞뒤)를 잡고 2D 회화 마감을 입히는 분업으로 한계를 넘을 수 있음 |

---

## 3. Aromemo 오리지널 화풍 4종 & 시안 비교

### 공통 비교 조건 & 생성 경위 (이미지 규칙 준수 보고)

- **공통 비교 조건**: 가상의 20대 후반 동아시아 여성, 어깨 아래 자연스러운 짙은 갈색 웨이브, 노출 없는 요즘 일상복(오트밀 크림 니트 가디건 + 아이보리 티셔츠 + 라이트 워시드 와이드 데님 + 크림 스니커즈), 전신, 웜 아이보리 단색 배경(`#FAF6F1`), 로고·작가명·실존인물 없음.
- **사용 도구**: Antigravity 내장 기본 이미지 생성 도구(Nano Banana 3) 무료 한도만 사용(외부 API·스크립트·유료 크레딧 미사용).
- **생성 결과 (`D:\ComfyUI_dl\avatar_v3_concepts\neon\`)**:
  - **1차 4장(화풍별 기준 비교 4종) 생성 성공** (`832×1248`, 2:3 세로):
    1. `01_style1_gouache_editorial_front.jpg` (586.2 KB) — 화풍 1: 포슬린 구아슈 에디토리얼
    2. `05_style2_bisque_clay_figurine.jpg` (489.0 KB) — 화풍 2: 비스크 클레이 미니어처 피규어
    3. `07_style3_botanical_semireal.jpg` (441.8 KB) — 화풍 3: 루미너스 보태니컬 소프트 세미리얼
    4. `08_style4_v25_watercolor_reskin.jpg` (418.6 KB) — 화풍 4: 기존 v2.5 소프트 잉크·과슈 리터치 목표안
  - **2차 4장(일관성·뒷모습·남성/다양성 검증 `02`, `03`, `04`, `06`) 중단 보고**:
    - 4건 모두 내장 이미지 생성 도구에서 서버 용량 오류 **`HTTP 503 UNAVAILABLE: No capacity available for model gemini-nano-banana-3 on the server`**를 반환했습니다.
    - 사용자 규칙("한도 초과나 오류로 실패하면 유료 API나 다른 우회 수단을 쓰지 말고 즉시 중단하고 보고")에 따라 **재시도나 우회 없이 즉시 그림 생성을 멈추고**, 준비한 2차 프롬프트 전문은 7장에 그대로 남겨 서버 용량 회복 뒤 바로 시험할 수 있게 했습니다.

### 4가지 화풍 시안 직접 비교 (아트 디렉터 평가)

| 항목 | 화풍 1: 포슬린 구아슈 에디토리얼 (`01`) | 화풍 2: 비스크 클레이 피규어 (`05`) | 화풍 3: 루미너스 보태니컬 반실사 (`07`) | 화풍 4: v2.5 소프트 잉크 리터치 (`08`) |
| --- | --- | --- | --- | --- |
| **첫인상·매력** | **최상.** 니치 향수 브랜드 룩북·고급 감성 일러스트북 주인공 느낌 | **매우 높음.** 손바닥에 올려두고 싶은 보송한 도자기·펠트 아트토이 매력 | **높음.** 세련된 패션 화보 느낌이나 '사진/실사 모델'에 아주 가까움 | **중상.** 지금 v2보다 3배는 따뜻하고 예쁘지만 여전히 '종이인형' 인상 |
| **Aromemo 배경 19종(`scene_cafe.jpg` 등)과의 조화** | **10/10.** 배경의 세피아 펜선·수채 결·따뜻한 햇살과 한 작가 작품처럼 일체화 | **6.5/10.** 3D 입체 인형 vs 2D 수채 배경의 화풍 층위 차이 존재(콜라주 매력 vs 이질감 호불호) | **7.5/10.** 얼굴이 사진에 가까워 수채화 배경 위에서 살짝 뜰 위험 | **8.5/10.** 색선·종이결이 배경과 잘 어울리나 정면 차렷 자세가 여전히 부자연스러움 |
| **자세·생동감** | **최상.** 콘트라포스토 + 주머니 손 + 자연스러운 어깨 각도 | **좋음.** 5도 고개 기울임·한 발 앞으로 디딘 귀여운 미니어처 포즈 | **좋음.** 자연스러운 룩북 자세 | **한계 명확.** 기존 A-포즈 구조 유지로 뻣뻣함이 남음 |
| **분사 부위 맵(`BodyMap` 19부위) 적합성** | **좋음.** 7.2등신이라 목·쇄골·가슴·복부·팔 안쪽·손목 간격이 넉넉함 | **주의 필요.** 시안 `05`에서 확인되듯 4등신이라 **목이 매우 짧고 상체·팔 간격이 좁아** 앞모습 `+` 버튼 12개가 겹칠 위험 큼 | **주의 필요.** 실제 사람 같은 얼굴·목·가슴 위에 분홍 `+` 타깃 12개를 찍는 연출이 일부 사용자에게 부담스러울 수 있음 | **최상(100%).** 기존 `AvatarGeometry` 19부위 좌표 그대로 0px 호환 |
| **자기 투영·공유 카드 매력** | **최상.** 적당히 단순화된 감성 얼굴이라 '나'를 투영하기 쉽고 인스타 스토리 공유 욕구 최고 | **높음.** 귀엽고 차별화되나 20~30대 성인 남성·시크 취향 사용자에겐 다소 귀엽게 치우칠 수 있음 | **보통.** 얼굴이 너무 구체적인 특정인 같아 "내 아바타"보다 "남의 화보" 느낌 | **보통.** 깔끔한 기록용으론 무난하나 SNS에 자랑하고 싶은 감탄은 약함 |

### Aromemo만의 오리지널 화풍 4종 스펙 정의

1. **화풍 1 「포슬린 구아슈 에디토리얼 (Porcelain Gouache Editorial)」**
   - **비례**: 7.2~7.4등신 슬림 일상 에디토리얼(과장된 9등신 크로키 배제, 친근한 성인 비율)
   - **선**: 검정 외곽선 폐기. 따뜻한 코코아·로즈브라운 색연필의 강약 있는 끊어지는 선(빛 받는 변은 선이 얇아져 물감에 녹고, 접힘·그림자 꺾임에만 악센트)
   - **명암·색**: 불투명 과슈의 도톰한 붓터치 + **색이동 음영**(그림자는 탁한 회색이 아닌 맑은 더스티 로즈·라벤더·웜 모브로 이동), 볼·귀·손끝에 살구빛 혈색
   - **질감**: 300g 코튼 수채지의 은은한 종이 결 + 니트 골지·데님 워싱·트렌치 개버딘의 원단 결
   - **자세**: 체중을 한쪽에 실은 자연스러운 콘트라포스토(살짝 3/4), 손은 주머니·옷깃·자연 내림(뒷모습도 어깨가 편한 자연 스탠스)
   - **표정**: 향의 여운을 느끼는 듯한 차분한 눈빛과 미세한 미소(40대도 주름 없이 성숙하고 맑은 아우라)
   - **조명**: 좌상단 창가 오후 햇살 + 윤곽에 얇은 따뜻한 림라이트 + 발밑 부드러운 접지 그림자
2. **화풍 2 「비스크 클레이 미니어처 피규어 (Bisque Clay Diorama)」**
   - **비례**: 3.8~4.2등신 성인 감성 아트토이(유아화 금지, 둥글지만 단정한 이목구비와 안정된 발)
   - **선**: 완전 무선화(Lineless 3D). 앰비언트 오클루전과 부드러운 림라이트로 형태 구분
   - **명암·색**: 물리 기반 소프트 그림자 + 약한 서브서피스 스캐터링(도자기 같은 은은한 빛 투과), 파우더리 뉴트럴·파스텔 팔레트
   - **질감**: 피부는 무광 비스크 도자기(거칠기 0.55~0.65), 머리는 실크 매트 클레이 리본 조형, 옷은 부클레·울 펠트·직조 데님
   - **자세·표정·조명**: 한 발 살짝 내디딘 정적인 스탠드 포즈, 5도 고개 기울임, 작은 유리구슬 캐치라이트, 테이블탑 소프트박스 조명
3. **화풍 3 「루미너스 보태니컬 소프트 세미리얼 (Luminous Botanical Semi-Realism)」**
   - **비례**: 7.3등신 사실적 성인 비례
   - **선**: 거의 없는 회화적 경계(Lost-and-found edges)
   - **명암·색·질감**: 유화+수채 혼합 붓터치, 플라스틱 AI 피부 금지(미세 캔버스/종이 결 유지), 따뜻한 피치 하이라이트와 차가운 플럼-블루 반사광
   - **자세·표정·조명**: 패션 화보 룩북 스탠스, 고요한 정면/3/4 시선, 역광 햇살 림라이트
4. **화풍 4 「소프트 잉크·워터컬러 리터치 (v2.5 리라이트)」**
   - **비례·자세**: 기존 v2 마스터(6.4~6.7등신, 정면 대칭 A-포즈) 100% 유지
   - **선**: 기존 검정/진갈색 외곽선을 재료별 깊은 색선(피부 세피아, 니트 토프, 데님 슬레이트 인디고)으로 치환
   - **명암·색·질감·조명**: `recolorLayer`에 색이동 음영 도입 + 미세 종이 결 + 원단 그레인 + 장면 시간대별 방향성 림라이트·접지 그림자 + 고밀도 수채 얼굴 12종

---

## 4. 방안별 실현 가능성 정밀 비교 (4개 방안)

> 공통 법적·라이선스 확인 (`공식 문서`, 2026-12-27):
> - **Blender**: GNU GPL v3+ 무료. **만든 3D 모델·렌더 이미지 소유권과 상업 사용은 100% 제작자 소유**(GPL 전염 없음, https://www.blender.org/about/license/).
> - **VRoid Studio**: 무료. 안정판으로 만든 모델·프리셋 포함 출력물은 상업 사용 허용(단, 독립 프리셋 재배포·경쟁 3D 생성 앱 제작 금지, https://vroid.com/en/studio).
> - **SDXL 1.0 (로컬 ComfyUI)**: Open RAIL++-M 라이선스. 로컬 상업 사용·이미지 활용 허용(연 매출 $1M 미만 소규모·개인 개발 무료). **FLUX.1-dev**는 가중치 비상업 라이선스 주의 필요(**FLUX.1-schnell**은 Apache 2.0 상업 자유).
> - **Google Gemini API / NB3**: Google은 생성물 소유권을 주장하지 않으며 약관 준수 시 상업 사용 가능(단, 무료 티어는 학습 데이터 활용 가능, 프리뷰 모델 제한 여부 및 제3자 권리 미보장 주의, https://ai.google.dev/gemini-api/terms).
> - **한국 저작권·AI 기본법(2026-01-22 전면 시행)**: 순수 프롬프트 AI 결과물은 단독 저작권 등록 불가(인간의 창작적 편집·선별·결합 부분만 보호). 또한 한국 AI 기본법상 AI 생성 콘텐츠의 투명성 표시·워터마크 의무가 적용될 수 있으므로 **앱 정보/공유 설정의 "AI 일러스트 안내" 표기 여부를 1월 법률 페이지 배포 시 Opus와 함께 최종 점검**해야 합니다.

### 방안 1 (추천 1순위 — 커스터마이징 과감히 축소): 「포슬린 구아슈 에디토리얼」 완성형 페르소나 + 큐레이션 룩북

> 사용자의 말 *"헤어 10개를 커스터마이징하지 않고 10개를 따로 만들면 되는 거니까"*를 아트 디렉션으로 정면 승화한 방안입니다.

- **커스터마이징 방식 변화**:
  - 기존 "피부 6 × 얼굴 12 × 헤어 34 × 옷 64 × 상/하의 색 10×10" 파츠 조립을 **과감히 종료**하고,
  - **1단계: 나의 페르소나 선택(16명)** — 여성 10명 + 남성 6명(밝은~깊은 피부 6톤 고르게 배분, 동아시아·서구·동남아/라틴·흑인, 직모·단발·웨이브·숏컷·아프로·박스 브레이드·트위스트·히잡, 40대 세련된 여/남 각 1명 포함). 각 페르소나는 얼굴·헤어·분위기가 처음부터 완벽한 한 인물!
  - **2단계: 오늘의 룩 선택(페르소나당 4벌)** — 여성(데일리 캐주얼 / 출근·미니멀 / 페미닌·데이트 / 포근한 홈·애슬레저), 남성(캐주얼 / 비즈캐주얼 / 댄디·코트 / 스포티·홈). 출시 후 시즌마다 페르소나별 신상 룩 1~2벌씩 추가(`avatar_news.json` 재활용).
- **만드는 순서와 도구**:
  1. **마스터 화풍·페르소나 시드 16장 생성**: NB3(무료 한도 또는 Batch API 2K, 2후보)로 페르소나 16명의 기준 룩 1번(앞모습) 확정 → 화풍 동결.
  2. **페르소나별 추가 룩 3벌(48장) + 뒷모습 16장 생성**: 확정된 페르소나 1번 이미지를 레퍼런스로 첨부해 NB3 Batch API로 생성(동일 인물 유지). *보조 옵션*: 뒷모습이나 포즈가 흔들리는 컷만 RTX 5090 로컬 ComfyUI(ControlNet OpenPose/Depth)로 포즈 가이드 생성 후 NB3 입력.
  3. **로컬 자동 후처리(RTX 5090, $0)**: BiRefNet/ViTMatte로 투명 배경 추출 → 외곽 흰 헤일로 제거(기존 `unmix_edge_white` 재활용) → 512×768(또는 512×1024) 손실 적은 투명 WebP 변환 → **정규화 앵커 검수(머리·목·어깨·손목·발 위치 확인)**.
- **필요한 그림 수와 계산식**:
  - **출시 1차(권장)**: 페르소나 16명 × 앞모습 4룩(64장) + 페르소나당 대표 뒷모습 1장(16장) = **최종 80장**
  - *(확장안 — 룩마다 뒷모습까지 별도 제작 시: 16 × 4 × 2 = 최종 128장)*
  - Batch 생성 호출 수(후보 2장 × 재시도 25%): `80 × 2 × 1.25 = 200 호출` (128장안은 `320 호출`)
- **비용**:
  - NB3 Batch API(`$0.07/호출` 실측 기준): **약 $14(약 2만 원)** / 128장안 **약 $22.4(약 3.2만 원)**. (무료 한도 하루 ~20장을 10일 병행하면 **$0~7**까지 절감 가능)
  - 로컬 후처리(RTX 5090): **$0**
- **걸리는 시간**:
  - **사람 시간**: 약 **30~40시간** (프롬프트 카탈로그 정리 4h + 후보 눈 검수·선별 8h + 앵커 검수 3h + Flutter 코드/UI 전환·테스트 16~24h)
  - **도구/배치 시간**: NB3 Batch 대기 + 로컬 추출 총 **2~3일** (병행 가능)
  - **전체 달력 기간**: 파일럿 3일 + 본 제작 5일 + 코드/UI 전환 5일 = **약 2주**
- **앱 크기**:
  - 80장 × 평균 55 KB(투명 WebP, 512×768~1024) = **약 4.4 MB** (현재 `9.78 MB` 대비 **-5.4 MB 절감!** / 128장안도 ~7.0 MB로 현재보다 작음)
- **코드 변경 범위**:
  - **작은 수정**: `lib/data/avatar.dart`(선택 필드 `personaId`, `lookId` 추가 + 기존 필드 유지), `lib/widgets/paper_doll_avatar.dart`(단일 WebP 스프라이트 분기 추가 — 매 프레임 11장 합성 + CPU `Isolate` 재색칠 제거로 **P4 성능 이슈 자동 해소!**), `lib/widgets/diary_scene_view.dart`(발밑 접지 그림자 추가 + 시간대별 그라데이션 조명 베일 강화), `lib/widgets/avatar_painter.dart`(뷰포트 맞춤), `lib/data/avatar_news.dart`(신상 룩 id 연결).
  - **보통 수정**: `lib/features/avatar/avatar_editor_screen.dart`(복잡한 4탭+컬러스와치 대신 **1단계 페르소나 카드 + 2단계 룩 카드**의 직관적 2단 UI로 대폭 단순화), `lib/data/stickers.dart` & `assets/stickers/look_*.webp`(스타일 스티커 11종 판정 기준을 페르소나·룩 태그로 매핑, 스티커 썸네일 22장을 새 화풍으로 자동 크롭 재생성).
  - **거의 그대로**: `body_map.dart`, `spray_guide_diagram.dart`, `scent_share_sheet.dart`, `character_card.dart`, `my_photo.dart`, `home_screen.dart`.
- **핵심 기능 5대 호환 설계 (`코드로 확인`)**:
  1. **부위 고르기 좌표(`AvatarGeometry` 19부위)**: 포즈를 무제한 제각각으로 풀지 않고 **표준 자연 포즈 2~3종(여 앞/뒤, 남 앞/뒤)**의 관절 구역 안에 들도록 프롬프트+정규화로 맞추고, `AvatarGeometry`에 포즈별 앵커 테이블을 둡니다. 앞모습 12부위(귀2·목2·쇄골2·가슴·복부·팔 안쪽2·손목2)가 7.2등신 위에서 넉넉하게 분리됩니다.
  2. **앞뒤 모습(`BodyView.front`/`back`)**: 페르소나별 자연스러운 뒷모습 1장(목덜미·어깨·허리·무릎 뒤·발목이 깔끔히 읽히는 앵글)으로 `BodyMap` 뒷모습 7부위와 `SprayGuideDiagram` 100% 유지. *(단, 룩마다 뒷모습 옷이 다른 점은 '대표 뒷모습'으로 단순화하거나, 128장 확장안으로 룩별 뒷모습을 모두 둘 수 있음 — $8 차이이므로 여유 시 128장안 권장!)*
  3. **저장된 옛 아바타(`SprayLog.avatar`·`.aromemo` 백업)**: 아직 출시 전이지만 테스트/백업 호환을 위해 `Avatar.fromJson`의 기존 필드(`silhouette`, `skinTone`, `wcStyleId`, `wcHairId`)를 가장 가까운 `(personaId, lookId)`로 자동 매핑하는 결정론적 테이블을 둡니다(기존 v1→v2 이전과 동일한 안전 패턴).
  4. **스티커(`lib/data/stickers.dart:420-434`)**: 현재 스타일 스티커 11종은 `category`(출근/하객/보이쉬/데이트/전 카테고리), `colors`(파스텔/톤온톤), `hair`(숏컷/펌/염색/10종 헤어)를 셉니다. 완성형 페르소나·룩 데이터에 메타 태그(`styleTag`, `paletteTags`, `hairTags`)를 그대로 붙이면 **75장 스티커와 25개 타이틀 규칙을 깨뜨리지 않고 100% 유지**됩니다(단, '염색 2회·헤어 10종'은 '다른 페르소나/헤어 룩으로 기록'으로 문구만 자연스럽게 조정).
  5. **장면 합성(`DiarySceneView`·9:16 공유 카드)**: 화풍 1은 기존 19종 수채화 배경과 완벽히 맞물리며, `DiarySceneView`에 발밑 소프트 타원 접지 그림자 + 시간대별 방향성 림 그라데이션만 더하면 **배경 19장을 한 장도 새로 그리지 않고도 그림책/화보 수준**으로 올라갑니다.
- **실패할 만한 지점과 확률**:
  - **NB3 동일 인물(얼굴·체형) 유지 드리프트(옷을 바꿨는데 다른 사람처럼 보임)**: 발생 확률 **25~35%** → 3일 파일럿에서 최우선 검증.
  - **자연 포즈에서 팔·손목이 옷/주머니에 가려 `BodyMap` 손목/팔 안쪽 좌표가 어긋남**: 발생 확률 **20%** → 프롬프트에서 "양손목과 팔 안쪽이 가려지지 않는 자연 포즈(손을 주머니 깊숙이 넣지 않고 엄지만 걸치거나 자연 내림)" 규칙 고정으로 해결.
  - **"내 머리색·옷 색을 직접 못 바꿔서 아쉽다"는 일부 사용자 반응**: 발생 확률 **15~20%** → 앱 중심이 '아바타 게임'이 아닌 '향수 일기'(AGENTS.md 4장)이고, 이미 '내 사진' 기능도 있으며, 시즌 신상 룩과 다양한 페르소나 16명으로 충분히 상쇄 가능.
- **출시 시점 판정**: **출시 전 가능 (비공개 테스트 3/9 전 완주 가능 — 약 2주 소요)**.

---

### 방안 2 (무료 외부 3D 툴 Blender 활용): 「비스크 클레이 미니어처 피규어」 3D 프리렌더 디오라마

- **핵심 아이디어**: 시안 `05_style2_bisque_clay_figurine.jpg`처럼 3.8~4.2등신 무광 도자기·벨벳 점토 피규어를 PC의 **Blender(무료 GPL, RTX 5090 Cycles 고속 렌더)**로 제작·리깅해 **앞모습 + 뒷모습(+ 아침/낮/노을/밤 4조명 패스!)을 2D 투명 WebP로 자동 일괄 렌더링**해 앱에 넣는 방식. (앱에 무거운 3D 엔진을 넣지 않아 성능·용량 안전!)
- **만드는 순서와 도구**:
  1. **무료 툴 설치**: Blender 4.x(무료) + (선택) VRoid Studio(무료) 또는 MakeHuman/오픈소스 로우폴리 베이스.
  2. **마스터 피규어 2체(여/남) 모델링·리깅**: 4등신 아트토이 베이스 제작 + 절차적 무광 비스크 피부/벨벳 클레이 셰이더 + 3점 소프트박스 조명 세팅.
  3. **헤어·의상 모듈 제작**: Blender에서 헤어 12종·일상복 16벌 모델링/웨이트 페인팅(또는 무료/상업용 CC0 의상 베이스 개조 + 펠트/니트 셰이더 적용).
  4. **Python 자동 배치 렌더(Blender CLI, $0)**: RTX 5090으로 조합별 앞/뒤(+ 선택적 시간대 조명)를 수 분 만에 일괄 출력 → 앱에 WebP 탑재.
  - *(대안 제작 경로: Blender 직접 모델링 대신 NB3로 4등신 클레이 피규어 16명×4룩을 2D 이미지로 바로 뽑는 방법도 있으나, 이 경우 Blender의 장점인 '완벽한 앞뒤·조명 일관성'을 잃고 아래 BodyMap·배경 충돌 문제만 남음.)*
- **필요한 그림 수와 계산식**:
  - **완성형 프리렌더 방식(권장)**: 피규어 16종 × 4룩 × 앞뒤 2면 = **128장** (또는 시간대 조명 4종 굽기 시 512장 — 앱 용량 급증하므로 조명은 앱에서 처리 권장)
  - **모듈형 Blender 레이어 렌더**: 베이스 4 + 헤어 20×2 + 의상 24×2 = **92장** (단, 3D 투시/그림자 때문에 2D 레이어 합성 시 경계가 어색해 완성형 프리렌더가 훨씬 예쁨)
- **비용**:
  - Blender + VRoid Studio + RTX 5090 로컬 렌더: **$0** (만약 상업용 Blender 애드온·의상 베이스 팩 구매 시 $50~150)
- **걸리는 시간 (핵심 병목!)**:
  - **3D 비전공 1인 개발자 기준 사람 시간**: **120~240시간(6~12주 이상)** — Blender UI·스컬핑·리토폴로지·UV·웨이트 페인팅·옷 시뮬레이션·셰이더 노드 학습과 시행착오가 압도적.
  - **도구 렌더 시간**: 세팅만 끝나면 RTX 5090 Cycles로 128장 렌더링은 **30분 미만**.
- **앱 크기**:
  - 128장 투명 WebP(512×768, 장당 ~55 KB) = **약 7.0 MB** (현재 `9.78 MB`보다 2.8 MB 감소).
- **코드 변경 범위**:
  - 방안 1과 유사(`paper_doll_avatar.dart`, `avatar_editor_screen.dart`, `stickers.dart`) + **`lib/data/avatar.dart`의 `AvatarGeometry` 19부위 좌표를 4등신에 맞게 전면 재설계**, **`body_map.dart` 앞모습 버튼 크기·간격 축소/재배치 필수**!
- **핵심 기능 5대 호환 설계**:
  1. **부위 고르기 좌표(`BodyMap`) — 가장 큰 약점**: 시안 `05`에서 눈으로 확인되듯 4등신은 머리가 크고 **목·몸통·팔이 짧아 앞모습 12개 부위(귀·목·쇄골·가슴·복부·팔 안쪽·손목)의 `+` 원(`hitRadius >= 20dp`, `body_map.dart:111`)이 좁은 화면(360~411dp)에서 서로 겹칠 위험**이 매우 큽니다. 이를 풀려면 `BodyMap` 전용으로 상체를 크게 확대하거나 별도 인체 도식을 써야 해 "내 아바타 위에 직접 뿌린다"는 재미가 반감됩니다.
  2. **앞뒤 모습**: Blender 카메라를 180° 돌리기만 하면 앞뒤 일치도 **100%** (최고 강점).
  3. **옛 아바타·스티커**: 방안 1과 동일한 매핑 테이블로 호환 가능.
  4. **장면 합성(`DiarySceneView`)**: 3D 점토 인형을 현재 2D 수채화 배경 19종 위에 올리면 **종이 배경 위에 도자기 인형이 서 있는 화풍 단절**이 생깁니다. 정말 완벽하려면 배경 19종도 미니어처 디오라마 풍으로 통일해야 하므로 작업 범위가 폭증합니다.
- **실패할 만한 지점과 확률**:
  - **3D 비전공자가 Blender에서 20~30대 일상복 16벌·다양한 얼굴·아프로/히잡 헤어를 "예쁘게" 직접 완성하지 못하고 중도 하차**: 발생 확률 **65~75%** (최대 리스크).
  - **`BodyMap` 12개 부위 겹침 & 2D 수채 배경과의 화풍 이질감**: 발생 확률 **50%**.
- **출시 시점 판정**: **출시 전 불가 (출시 후 v3.0 장기 실험 과제로 미뤄야 안전)**. 1월 계정·결제·iOS 일정과 병행하면 3월 출시가 밀릴 가능성이 매우 높습니다.

---

### 방안 3 (감성 화보·하이브리드 실험): 「루미너스 보태니컬 소프트 세미리얼」 3D포즈→AI 페인트오버

- **핵심 아이디어**: 시안 `07_style3_botanical_semireal.jpg`처럼 회화적 붓터치의 고급 반실사 패션 화보 스타일. RTX 5090 로컬에서 **VRoid/Blender 마네킹으로 정확한 앞뒤 포즈와 뼈대(Depth/OpenPose)**를 뽑고, **ComfyUI(SDXL + ControlNet + IP-Adapter/PuLID) 또는 NB3**로 회화적 반실사 마감을 입혀 완성형 화보 아바타 16명×4룩을 제작.
- **만드는 순서와 도구**:
  1. **3D 포즈 가이드 4~6장 제작**: 무료 VRoid Studio 또는 Blender로 여/남 앞·뒤 자연 포즈 Depth/Canny 맵 추출($0).
  2. **ComfyUI 로컬 또는 NB3로 화보 캐릭터 생성**: 페르소나별 기준 얼굴 고정(PuLID/IP-Adapter 또는 NB3 레퍼런스) + 의상 프롬프트로 64~128장 생성.
  3. **로컬 배경 제거·색감 통일·WebP 출력**: BiRefNet + 종이 결 오버레이로 수채화 배경과의 톤 보정.
- **필요한 그림 수와 계산식**:
  - 페르소나 16명 × 4룩(64장) + 뒷모습 16장 = **80장** (룩별 뒷모습 포함 시 **128장**)
  - ComfyUI 로컬 생성 시(장당 6~10후보 생성해도 **$0**), NB3 Batch 병행 시 `200~320 호출 = $14~22.4`
- **비용**:
  - ComfyUI(SDXL Open RAIL++-M) 전량 로컬: **$0** / NB3 Batch 혼합 시 **$14~22**
- **걸리는 시간**:
  - **사람 시간**: ComfyUI 워크플로우(ControlNet+IP-Adapter+PuLID+스타일 LoRA) 튜닝에 **20~35시간** + 검수 10시간 + 코드/UI 전환 16~24시간 = **총 46~69시간(3~4주)**
  - **도구 시간**: RTX 5090(32 GB VRAM)에서 SDXL 1장 2~3초 → 800후보 생성도 **1시간 이내**!
- **앱 크기**:
  - 80~128장 투명 WebP = **약 4.8~7.5 MB** (현재 `9.78 MB` 대비 감소).
- **코드 변경 범위**:
  - 방안 1과 동일(`avatar.dart`, `paper_doll_avatar.dart`, `avatar_editor_screen.dart`, `diary_scene_view.dart`, `stickers.dart`).
- **핵심 기능 5대 호환 설계**:
  - 7.3등신이라 `BodyMap` 좌표 간격은 넉넉하고, 3D 포즈 가이드 덕분에 앞뒤 정합성도 높으며, 옛 아바타·스티커 호환은 방안 1과 동일합니다.
  - **그러나 결정적 미술·UX 약점 3가지가 시안 `07`에서 그대로 드러났습니다**:
    1. **자기 투영 장벽**: 시안 `07`처럼 실사에 가까운 예쁜 얼굴은 "내 분신"이라기보다 "모르는 20대 모델 사진"처럼 느껴집니다. 특히 본인 외모와 다를 때 위화감이 커집니다.
    2. **수채 배경과의 화풍 층위 차이**: `scene_cafe.jpg`는 선이 살아 있는 동화·수채화인데, 무선화 사진급 반실사 얼굴을 세우면 어색한 합성 티가 나기 쉽습니다.
    3. **AI 그림 인상·불쾌한 골짜기 리스크**: 손가락·눈동자 초점·피부 광택이 한 컷만 삐끗해도 "저가 AI 생성 앱" 인상을 주며, 사실적 인체 위에 분홍 `+` 분사 버튼 12개를 띄우는 `BodyMap` 화면이 미묘하게 부담스러워집니다.
- **실패할 만한 지점과 확률**:
  - **반실사 특유의 "AI 모델 같다 / 배경과 뜬다" 부정적 인상**: 발생 확률 **45~55%**.
  - **ComfyUI SDXL에서 16명 다인종·히잡·아프로·40대 세련된 얼굴의 화풍 일관성 붕괴**: 발생 확률 **40%**.
- **출시 시점 판정**: **비추천 (출시 전/후 모두 방안 1 대비 위험 대비 이득이 낮음)**.

---

### 방안 4 (기존 에셋 최대 살리기 — 출시 전 즉시 가능): 「소프트 잉크·워터컬러 리터치 (v2.5 리라이트)」

- **핵심 아이디어**: 이미 $28.8과 검수 시간을 들인 **기존 의상 64벌(472파일)·헤어 34종·안경 2종·19부위 좌표·풀 커스터마이징을 단 1개도 버리지 않고**, 지금 v2를 못생겨 보이게 만드는 핵심 4요소(**① 검정 외곽선, ② 색이동 없는 회색 틴트, ③ 납작한 얼굴 12종, ④ 배경 조명·접지 그림자 부재**)만 외과적으로 고치는 방안입니다. 시안 `08_style4_v25_watercolor_reskin.jpg`가 이 방식의 시각적 목표선입니다.
- **만드는 순서와 도구**:
  1. **코드/셰이더 업그레이드(에셋 재생성 0장, 즉시 효과)**:
     - `lib/widgets/paper_doll_avatar.dart`: `recolorLayer`의 단순 곱셈(`cr * f`)을 **색이동(Hue-Shift) 음영 공식**(어두운 구간에서 R·B 비율을 미세 조정해 보라/로즈/남색 쪽으로 이동)으로 교체 + `tintSkin`에 뺨/그림자 웜 혈색 추가.
     - **Flutter FragmentShader(`.frag`)** 1개 작성(https://docs.flutter.dev/ui/design/graphics/fragment-shaders, Flutter Impeller 네이티브 지원): 합성된 아바타 출력 위에 ① 짙은 외곽선 픽셀을 주변 채색의 어두운 색선(Colored Lineart)으로 완화 ② 2~4% 미세 수채지 종이 결 오버레이 ③ 장면 시간대(아침/낮/노을/밤)에 맞춘 좌상단 방향광 하이라이트 + 반대편 부드러운 음영 적용.
     - `lib/widgets/diary_scene_view.dart`: `PaperDollSprite` 아래에 **발밑 접지 그림자(contact shadow)** 추가(공중부양 즉시 해소!).
  2. **최소 에셋 교체(시선이 꽂히는 16장만 새로 제작)**:
     - **얼굴 12종(여 7 + 남 5)**을 시안 `08`처럼 투명한 눈동자·부드러운 볼 블러셔·생기 있는 표정으로 재제작(NB3 무료 한도 12장×2후보 = 24호출, 2일 무료 한도 내 `$0` 또는 Batch `$1.7`).
     - **베이스 4장(여/남 앞·뒤)**의 피부 음영을 부드러운 수채 그라데이션·쇄골/무릎 혈색으로 보정(로컬 Python/리터치, `$0`).
  3. **선택 단계(원단 질감 일괄 패스 — RTX 5090 로컬, $0)**:
     - 기존 64벌 의상·34종 헤어 레이어의 회색 명도 채널에 **미세 원단/붓결 텍스처(니트·트위드·면·데님 태그별 절차적 텍스처 매핑)** 또는 ComfyUI 저강도(`denoise 0.12~0.18`) Tile 리터치를 일괄 적용(실루엣 마스크 0px 잠금).
- **필요한 그림 수와 계산식**:
  - 필수 신규 생성: **얼굴 12종(+ 베이스 4장 보정) = 12~16장** (의상 64벌·헤어 34종은 기존 100% 재활용!)
  - Batch 호출 수(얼굴 12종 × 2후보 × 재시도 1.25): **30 호출**
- **비용**:
  - NB3 무료 한도(2일 분산) 사용 시 **$0**, Batch API 사용 시 **약 $2.1(약 3,000원)**. 셰이더·로컬 처리 **$0**.
- **걸리는 시간**:
  - **사람 시간**: 셰이더·`recolorLayer`·접지 그림자 코드 **2~3일(16~20시간)** + 얼굴 12종 생성·추출·검수 **2일(12시간)** + 의상 텍스처 일괄 패스 및 10개 화면 테스트 **2일(12시간)** = **총 1~1.5주(40~44시간)**
  - **도구 시간**: 반나절 이내
- **앱 크기**:
  - 기존 `9.78 MB` **그대로 유지(±0.2 MB 이내)**, `.frag` 셰이더 파일 ~5 KB.
- **코드 변경 범위**:
  - **매우 작고 안전**: `lib/widgets/paper_doll_avatar.dart`, `lib/widgets/diary_scene_view.dart`, `shaders/avatar_painterly.frag`(신규 1파일), `pubspec.yaml`(셰이더 등록 — 새 외부 패키지 0개!).
  - `avatar.dart`, `avatar_editor_screen.dart`, `body_map.dart`, `spray_guide_diagram.dart`, `stickers.dart`, `scent_share_sheet.dart` **변경 0줄!**
- **핵심 기능 5대 호환 설계**:
  - 부위 고르기 좌표 19개, 앞뒤 모습 64벌, 저장된 옛 아바타, 스티커 75장, 풀 커스터마이징 **전부 100% 그대로 호환**!
- **실패할 만한 지점과 확률 (솔직한 천장 평가!)**:
  - **기술 실패 확률은 매우 낮음(10~15%)** — 다만 Flutter `FragmentShader`의 구형 Android 기기 호환성과 프레임 비용을 실기기에서 꼭 재야 함(문제가 있으면 셰이더만 끌 수 있게 폴백 가능).
  - **아트 디렉션 만족도 실패 확률: 45~55%** — 시안 `08`과 시안 `01`을 나란히 보면 분명해집니다. 아무리 선과 색과 얼굴을 예쁘게 다듬어도 **경직된 정면 A-포즈는 못 고치므로**, 사용자의 근본 불만("너무 단순한 종이인형 같다")을 완전히 해소하지 못하고 "예뻐진 종이인형" 수준에서 천장에 부딪힙니다.
- **출시 시점 판정**: **출시 전 즉시 가능(1~1.5주)**. 방안 1 파일럿이 실패할 경우의 최강 안전망(플랜 B)이자, **방안 1로 가지 않기로 결정할 때의 최단기 현실안**.

---

### 4개 방안 한눈에 비교표

| 비교 항목 | 방안 1: 포슬린 구아슈 에디토리얼 (완성형 페르소나) | 방안 2: 비스크 클레이 피규어 (Blender 3D 프리렌더) | 방안 3: 보태니컬 소프트 세미리얼 (3D→AI 페인트오버) | 방안 4: v2.5 소프트 잉크 리터치 (기존 에셋 최대 살리기) |
| --- | --- | --- | --- | --- |
| **대표 시안** | `01_style1_gouache_editorial_front.jpg` | `05_style2_bisque_clay_figurine.jpg` | `07_style3_botanical_semireal.jpg` | `08_style4_v25_watercolor_reskin.jpg` |
| **커스터마이징** | 대폭 축소 (16 페르소나 × 4룩) | 축소 (16 피규어 × 4룩) | 축소 (16 페르소나 × 4룩) | 100% 유지 (64벌×34헤어×12얼굴×색) |
| **예쁨·배경 조화** | **최상 (10/10)** | 상 (배경 화풍 차이 6.5/10) | 중상 (실사 위화감 우려 7.5/10) | 중상 (A-포즈 천장 8/10) |
| **제작 도구** | NB3 + 로컬 추출 | Blender(무료) + 로컬 렌더 | VRoid/Blender + ComfyUI/NB3 | 기존 에셋 + FragmentShader + NB3 12장 |
| **필요 그림 수** | 80장 (확장 128장) | 128장 (+3D 모델링) | 80~128장 | **12~16장** |
| **직접 비용** | **$14~$22** (무료 한도 병행 시 $0~7) | $0 (팩 구매 시 $50~150) | $0~$22 | **$0~$2.1** |
| **전체 기간** | **약 2주** (사람 30~40h) | **6~12주+** (사람 120~240h) | 3~4주 (사람 46~69h) | **1~1.5주** (사람 40h) |
| **앱 용량 변화** | `9.78 MB` → **~4.4~7.0 MB (절감)** | `9.78 MB` → ~7.0 MB | `9.78 MB` → ~4.8~7.5 MB | `9.78 MB` 유지 |
| **BodyMap 19부위** | 좋음 (표준 자연 포즈 앵커셋) | **위험** (4등신 상체 협소) | 양호 (실사 부담 소폭) | **100% 그대로** |
| **출시 전 가능?** | **가능 (3/9 비공개 테스트 전)** | **불가 (출시 후 v3.0)** | 빠듯·비추천 | **즉시 가능** |
| **핵심 실패 확률** | 일관성 드리프트 **25~35%** | 3D 제작 중도 하차 **65~75%** | AI 실사 이질감 **45~55%** | A-포즈 만족도 미달 **45~55%** |

---

## 5. 3일 작은 시험(파일럿) 계획 — 숫자로 Go / No-Go 판정

방안 1(「포슬린 구아슈 에디토리얼」 완성형 페르소나)로 전환하기 전에 **딱 3일, 비용 $2 이하(무료 한도 우선)**로 모든 위험을 숫자로 검증합니다.

### 일정 (총 3일)

- **1일차 (일관성·다양성 생성 시험, NB3 무료 한도 ~16장 사용, $0)**:
  - 이미 성공한 `01` 기준 여성(동아시아 20대 후반) + 신규 기준 남성(깊은 피부톤 + 짧은 코일 헤어) + 신규 기준 여성(40대 세련된 페이스 또는 히잡) = **대표 페르소나 3명** 선정.
  - 각 페르소나마다 **기준 룩 1(앞) + 다른 일상 룩 2벌(앞) + 뒷모습 1장** = 총 **12장** 생성(레퍼런스 이미지 고정).
- **2일차 (로컬 추출 + 장면 합성 + `BodyMap` 앵커 실측, $0)**:
  - RTX 5090 BiRefNet으로 12장 배경 제거 → 투명 WebP(512×768) 변환 및 용량 측정.
  - 기존 배경 4곳(`scene_cafe.jpg`, `scene_bedroom_cozy.jpg`, `scene_park.jpg`, `scene_sea.jpg`) × 4시간대(아침/낮/노을/밤) 위에 접지 그림자+조명 베일과 함께 합성 시트 작성.
  - `BodyMap` 앞 12부위 + 뒤 7부위 동그라미 좌표를 실제 생성 이미지 위에 얹어 오차·겹침 측정.
- **3일차 (판정 및 의사결정)**:
  - 아래 6개 숫자 기준을 전부 통과하면 **Go(방안 1 본 제작 2주 착수)**, 하나라도 미달이면 원인 1회 보정 후 재측정하고, 여전히 미달이면 **No-Go → 즉시 방안 4(v2.5 리터치, 1~1.5주)로 안전 전환**.

### Go / No-Go 숫자 합격 기준표

| # | 검증 항목 | 측정 방법 | 합격 기준 (Go) | 불합격 시 대응 |
| --- | --- | --- | --- | --- |
| 1 | **동일 인물 일관성** | 페르소나 3명의 룩 3벌(총 9장)을 나란히 놓고 블라인드 비교 + 얼굴 임베딩 유사도(ArcFace/InsightFace 로컬 측정) | **9장 중 8장 이상(≥88.9%)** "같은 사람" 판정 & 2회 시도 내 채택률 **≥75%** | 포즈 변화를 줄이거나 ComfyUI ControlNet 포즈 가이드를 앞단에 붙임 |
| 2 | **앞↔뒤 디자인 일치** | 앞모습 3장 vs 뒷모습 3장의 옷 색·기장·헤어 볼륨 눈 검수 + 주요 부위(목 뒤·허리·무릎 뒤·발목) 가시성 | **3/3명(100%)** 뒤 7부위가 머리카락/옷에 가려지지 않고 자연스럽게 읽힘 | 뒷모습 프롬프트에 "어깨선 정리·목덜미 노출" 고정 규칙 강화 |
| 3 | **투명 추출 품질 (헤일로)** | 어두운 배경(`scene_bedroom_cozy.jpg` 밤) 위에 합성 후 2배 확대 검수 | 외곽 밝은 흰 테두리(헤일로) **≤ 1px**, 잘린 손가락·구멍 **0건** | 기존 `unmix_edge_white` + 알파 침식 0.5px 적용 |
| 4 | **`BodyMap` 19부위 정확도** | 표준 앵커셋을 12장 위에 올렸을 때 실제 해부학 위치(손목·팔 안쪽·쇄골·목·발목)와의 거리 | 모든 부위 중심 오차 **≤ 12dp** (360dp 폰 기준), 인접 버튼 중심 거리 **≥ 34dp**(겹침 0건) | 앞모습 포즈를 "손목·팔 안쪽이 몸통과 분리되는 2종 포즈"로 표준화 |
| 5 | **장면 조화 & 용량** | 4배경 × 4시간대 합성 시트에서 기존 v2와 A/B 블라인드 비교 + 파일 크기 | 사용자 체감 **압도적 선호(16/16 컷 중 ≥14컷 우위)**, WebP 1장 평균 **≤ 65 KB** | 배경 톤 매칭 셰이더/그라데이션 보정값 조정 |
| 6 | **1장당 비용·시간** | 파일럿 실측 소요 시간과 호출 수 | 최종 채택 1장당 호출 **≤ 2.5회($0.18 이하)**, 사람 검수 **≤ 3분/장** | 초과 시 방안 4(v2.5 리터치)로 즉시 전환 |

---

## 6. 최종 추천 1개와 이유 · 확신도

### 최종 추천: **방안 1 「포슬린 구아슈 에디토리얼」 — 완성형 페르소나 16명 × 큐레이션 룩 4벌**

### 확신도: **78%**

#### 왜 무난한 절충안 대신 방안 1을 추천하는가?

1. **Aromemo의 정체성에 가장 완벽하게 맞는 화풍 (`01` 시안 실증)**:
   - 이 앱의 핵심은 "아바타 옷입히기 게임"이 아니라 **"감성 향수 일기장"**(AGENTS.md 4장 확정 결정)입니다. 이미 앱의 19종 수채화 배경, 앱 아이콘, 손글씨, 마스킹테이프 UI가 따뜻한 회화적 일기장 세계관을 만들어 놓았는데, `01_style1_gouache_editorial_front.jpg`는 그 세계관 안에 **배경을 한 장도 다시 그리지 않고도 100% 한 작가의 작품처럼 녹아드는 유일한 화풍**입니다.
2. **시안 `08`과 `01`의 대비가 "포즈 해방"의 필요성을 증명**:
   - 방안 4(`08`)로 색선·질감·얼굴을 아무리 끌어올려도 정면 A-포즈 종이인형의 뻣뻣함은 남습니다. 사용자가 직접 *"헤어 10개를 커스터마이징하지 않고 10개를 따로 만들면 되는 거니까"*라고 커스터마이징 축소의 문을 열어 준 지금이, **A-포즈 종이인형의 구조적 굴레를 끊고 앱 첫인상과 공유 카드 매력을 한 번에 2단계 끌어올릴 유일한 기회**입니다.
3. **비용·용량·성능·일정이 모두 현실적**:
   - Blender 3D(방안 2)는 1인 비전공자에게 6~12주+의 치명적 일정 리스크와 4등신 `BodyMap` 겹침 문제를 안깁니다.
   - 반면 방안 1은 **2주·$14~22**면 비공개 테스트(3/9) 전에 완주 가능하고, 앱 아바타 용량은 **`9.78 MB` → `~4.4 MB`로 절반 감소**하며, 12-22 감사에서 미해결로 남은 **P4 성능 이슈(매 프레임 11장 겹쳐 그리기)까지 구조적으로 사라집니다**.

#### 왜 확신도가 90%가 아니라 **78%**인가? (정직한 감점 요인)

- **-14%**: 내장 NB3 서버 `HTTP 503` 오류로 **같은 인물의 다른 옷·포즈 일관성(`02`), 뒷모습(`03`), 남성·어두운 피부톤(`04`)을 이번 턴에 눈으로 확인하지 못했습니다.** 3일 파일럿에서 동일 인물 합격률이 75% 미만으로 나오면 제작 공수가 예상보다 2배 뛸 수 있습니다.
- **-8%**: 기존 64벌×34헤어×색상 자유 조합을 줄였을 때, 일부 사용자가 "내 실제 옷/머리색과 딱 똑같이 못 맞춘다"고 느낄 위험이 있습니다(단, 16명 페르소나의 포용적 다양성 + 이미 구현된 '내 사진' 기능 + 출시 후 시즌 룩 추가로 완화 가능).
- **따라서 실행 순서는 명확합니다**: **3일 파일럿 통과 → 방안 1로 2주 본 제작** / **3일 파일럿 미달 → 즉시 방안 4(v2.5 리터치, 1~1.5주) 적용 후 출시, 아바타 대개편은 출시 뒤 v3.0으로**.

---

## 7. 시안 프롬프트 전문 (실행 4건 + 503 중단 4건)

가상의 성인만 묘사했고, 실존 인물·특정 작가명·기존 캐릭터·브랜드 로고·노출 의상을 일절 넣지 않았습니다.

### 생성 완료 (4건 — `D:\ComfyUI_dl\avatar_v3_concepts\neon\`)

1. **`01_style1_gouache_editorial_front.jpg`** (화풍 1 기준 여성)
   > Full-body fashion editorial character illustration of a fictional late-20s East Asian woman with shoulder-length softly waved dark chestnut brown hair, warm gentle eyes, and a calm understated smile. Modest contemporary everyday outfit: a soft oatmeal cream fine-knit cardigan buttoned loosely over an ivory crew-neck cotton tee, high-waisted light-wash wide-leg denim jeans, and clean cream leather sneakers. Proportions around 7.2 heads tall, graceful slim editorial silhouette. Natural relaxed contrapposto standing pose facing slightly three-quarter toward the viewer, weight gently shifted onto one leg, one hand resting softly near her hip pocket and the other arm relaxed naturally at her side, subtle breeze moving the tips of her hair. Art style: matte gouache and warm colored-pencil editorial illustration on subtle cold-press cotton paper texture; NO harsh black outlines—use delicate broken warm cocoa-brown pencil line accents only in shadow crevices and delicate folds, with sunlit edges dissolving softly into paint; rich opaque gouache brushwork with hue-shifted shadows (soft dusty rose, warm mauve, and lavender-tinted shadows instead of muddy gray), delicate peach-rose subsurface warmth on cheeks, ears, and knuckles, tangible fabric weave on knitwear and denim. Soft diffused late-afternoon golden window light from upper left with a subtle warm rim highlight and a soft grounded contact shadow directly beneath her shoes. Centered head-to-toe with comfortable margin, completely plain solid warm ivory background (#FAF6F1). No text, no logos, no watermark, no props, no patterns on background.

2. **`05_style2_bisque_clay_figurine.jpg`** (화풍 2 기준 여성)
   > Full-body studio product photograph of a stylized miniature collectible designer figurine of a fictional late-20s East Asian woman with shoulder-length softly waved dark chestnut brown hair, gentle warm eyes with tiny subtle glass-like catchlights, soft rosy blush, and a serene friendly smile. Modest contemporary everyday outfit: a soft oatmeal cream knit cardigan worn over an ivory crew-neck tee, high-waisted light-wash wide-leg denim jeans, and clean cream rounded sneakers. Stylized 4-head art-toy diorama proportions—gracefully rounded head and refined adult facial charm (not babyish), sleek simplified hands and sturdy dainty shoes standing effortlessly. Relaxed natural standing pose with one foot slightly forward and head gently tilted 5 degrees, arms resting naturally at her sides. Materials and shading: handcrafted matte unglazed bisque porcelain skin with delicate warm subsurface scattering, soft velvety polymer-clay hair sculpted in smooth flowing ribbons, tactile matte wool-felt and micro-woven linen/denim fabric textures on clothing, subtle handmade micro-surface imperfections. Lineless 3D sculptural form with soft ambient occlusion in crevices. Soft diffused tabletop studio softbox lighting from upper left with gentle warm rim light and a natural soft grounded shadow beneath her shoes. Centered head-to-toe with clean margins, completely plain solid warm ivory seamless backdrop (#FAF6F1). No text, no logos, no stand base, no props, no watermark.

3. **`07_style3_botanical_semireal.jpg`** (화풍 3 기준 여성)
   > Full-body luminous painterly semi-realistic fashion illustration of a fictional late-20s East Asian woman with shoulder-length softly waved dark chestnut brown hair, expressive natural dark brown eyes, delicate features, and a calm poised warm expression. Modest contemporary everyday outfit: a soft oatmeal cream fine-knit cardigan worn over an ivory crew-neck cotton tee, high-waisted light-wash wide-leg denim jeans, and clean cream leather sneakers. Realistic-leaning 7.3-head graceful adult proportions. Natural relaxed fashion-lookbook standing pose with subtle weight shift to one hip, shoulders slightly angled in a three-quarter turn, arms hanging effortlessly and naturally. Art style: refined painterly digital oil and translucent watercolor-gouache brushwork, lineless lost-and-found soft edges (never photographic plastic skin, visible delicate painterly brush texture and fine art paper grain), luminous skin rendering with warm sunlit peach undertones and cool muted plum-blue ambient bounce in shadows, tactile knit drape and soft denim folds. Soft sunlit editorial lighting from upper left with delicate warm golden backlighting catching loose strands of hair, soft grounded shadow under her shoes. Centered head-to-toe with breathing room, completely plain solid warm ivory background (#FAF6F1). No text, no logos, no watermark, no props, no background scenery.

4. **`08_style4_v25_watercolor_reskin.jpg`** (화풍 4 기존 A-포즈 리터치 목표안)
   > Full-body symmetrical front-facing paper-doll character illustration of a fictional late-20s East Asian woman with shoulder-length softly waved dark chestnut brown hair, expressive detailed warm eyes with soft depth, gentle natural blush, and a refined calm smile. Modest contemporary everyday outfit: a soft oatmeal cream knit cardigan over an ivory crew-neck tee, high-waisted light-wash wide-leg denim jeans, and clean cream leather sneakers. Standing straight facing directly forward in a neat symmetrical A-pose (arms gently angled ~15 degrees outward from torso, feet straight and close together, compatible with modular paper-doll layering and body-map anchors), 6.5-head balanced proportion. Art style: upgraded soft-ink and watercolor-gouache 2D illustration—NO stark black uniform digital outlines; instead use delicate colored linework tinted to deeper warm shades of each material (warm sepia on skin, muted taupe on oatmeal knit, slate indigo on denim) with subtle line-weight variation, soft hue-shifted watercolor-gouache shading with lavender-rose shadows, delicate woven knit and denim surface grain, fine cotton paper texture, soft upper-left lighting, and a gentle contact shadow under her feet. Centered head-to-toe with clean margin, completely plain solid warm ivory background (#FAF6F1). No text, no logos, no watermark, no props.

### NB3 `HTTP 503` 용량 오류로 미생성된 2차 프롬프트 전문 (4건 — 파일럿 재시도용)

5. **`02_style1_gouache_editorial_consistency`** *(레퍼런스: `01`)*
   > Full-body fashion editorial character illustration of the EXACT SAME fictional late-20s East Asian woman from the reference image—keep her exact facial features, eyes, nose, lips, gentle calm smile, warm cheek blush, shoulder-length softly waved dark chestnut brown hair, and 7.2-head slim editorial proportions identical. Change ONLY her outfit and standing pose: she now wears a modest contemporary autumn everyday outfit consisting of a classic warm camel mid-length trench coat worn open over a cream fine-knit mock-neck top, tailored deep navy straight-leg slacks, and sleek dark espresso leather loafers. New natural pose: body angled slightly three-quarter toward the left, weight relaxed on her back leg with the front foot casually stepped slightly forward, one hand resting gently near her coat lapel and the other arm relaxed naturally down at her side, looking warmly toward the viewer. Maintain the EXACT same matte gouache and delicate broken warm cocoa colored-pencil line art style on subtle cold-press cotton paper texture, hue-shifted soft dusty-rose and lavender shadows, soft diffused upper-left golden window lighting, soft grounded shadow beneath her loafers, and completely plain solid warm ivory background (#FAF6F1). Centered head-to-toe with comfortable margin. No text, no logos, no watermark, no props.

6. **`03_style1_gouache_editorial_back`** *(레퍼런스: `01`)*
   > Full-body BACK VIEW fashion editorial character illustration of the EXACT SAME fictional late-20s East Asian woman from the reference image, wearing the EXACT SAME outfit from behind: the soft oatmeal cream ribbed knit cardigan, high-waisted light-wash wide-leg denim jeans with clean back pockets, and cream leather sneakers. Shown cleanly from behind in a natural relaxed standing pose (subtle effortless weight shift onto one leg, NOT a stiff T-pose, arms relaxed slightly clear of the torso so the silhouette of shoulders, waist, lower back, behind the knees, and ankles reads cleanly). Her softly waved dark chestnut brown shoulder-length hair is gently swept slightly to one side so the back of her neck/nape is subtly visible for perfume placement. Maintain the EXACT same 7.2-head proportions, matte gouache and delicate broken warm cocoa colored-pencil line art style on subtle cold-press paper texture, hue-shifted soft lavender-rose shadows, soft diffused upper-left lighting, soft grounded shadow under her sneakers, and completely plain solid warm ivory background (#FAF6F1). Centered head-to-toe with comfortable margin. No text, no logos, no watermark, no props.

7. **`04_style1_gouache_editorial_diversity_male`** *(화풍 레퍼런스: `01`)*
   > Full-body fashion editorial character illustration in the EXACT SAME art style, color harmony, paper texture, lighting, and brushwork as the reference image, depicting a DIFFERENT person: a fictional late-20s to early-30s Black man with warm deep rich brown skin, neat short tapered coiled hair, warm expressive dark eyes, neat eyebrows, and a calm friendly understated smile. Modest contemporary everyday city-casual outfit: a soft charcoal-slate tailored casual blazer worn open over a warm ivory fine-knit crewneck sweater, relaxed-fit warm taupe pleated slacks, and clean off-white minimalist leather sneakers. Graceful 7.4-head slim-tailored adult male editorial proportions. Natural relaxed contrapposto standing pose facing slightly three-quarter toward the viewer, one hand resting casually in his trouser pocket and the other arm relaxed naturally at his side. Maintain the EXACT same matte gouache brushwork and delicate broken warm dark-umber colored-pencil line accents (no harsh black outlines), luminous warm skin highlights and rich hue-shifted plum-brown shadows on deep skin (never muddy or ashy), tangible wool and knit fabric grain, subtle cold-press cotton paper texture, soft diffused upper-left golden window light, soft grounded contact shadow beneath his shoes, and completely plain solid warm ivory background (#FAF6F1). Centered head-to-toe with comfortable margin. No text, no logos, no watermark, no props.

8. **`06_style2_bisque_clay_consistency`** *(레퍼런스: `05`)*
   > Full-body studio product photograph of the EXACT SAME stylized miniature collectible designer figurine character from the reference image—keep her exact 4-head proportions, bisque porcelain face, eyes, gentle smile, rosy cheeks, and sculpted dark chestnut brown wavy polymer-clay hair identical. Change ONLY her outfit and pose: she now wears a modest contemporary autumn everyday outfit consisting of a warm camel mid-length wool-felt trench coat worn open over a cream knit turtleneck, tailored deep navy trousers, and dainty dark brown matte-leather loafers. New relaxed pose: angled slightly three-quarter to the left, one foot stepped gently forward, one hand resting softly near her coat belt/pocket and the other arm relaxed, head gently tilted slightly the opposite way with the same serene warm expression. Maintain the EXACT same matte unglazed bisque porcelain skin, soft velvety polymer-clay hair, tactile wool-felt and woven fabric textures, lineless 3D sculptural form with soft ambient occlusion, soft diffused upper-left tabletop softbox lighting, soft grounded shadow under her shoes, and completely plain solid warm ivory seamless backdrop (#FAF6F1). Centered head-to-toe with clean margins. No text, no logos, no stand base, no props, no watermark.

---

## 보았지만 문제없던 곳

- **기존 배경 19종(`assets/scenes/`) 및 앱 아이콘(`assets/app_icon.webp`)**: 수채화·세피아 펜선·조명 감성이 매우 뛰어나 아바타를 바꾸더라도 배경 19종은 교체할 필요가 없습니다(방안 1·4 기준).
- **아바타 저장·하위 호환 구조(`lib/data/avatar.dart`, `lib/data/models.dart:699-701, 922-929`)**: 기록마다 그날의 `Avatar` 스냅샷을 JSON으로 보관하고, 알 수 없는 필드가 와도 기록 전체가 깨지지 않게 폴백하는 방어 코드가 탄탄해 새 페르소나 방식 도입 시 데이터 손실 위험이 낮습니다.
- **내 사진 대체 기능(`lib/widgets/my_photo.dart`)**: 향기 캐릭터와 스티커북에서 아바타 대신 내 사진을 쓰는 경로가 깔끔히 분리되어 있어 아바타 화풍 개편의 영향을 받지 않습니다.
- **분사 부위 맵 접근성·인터랙션(`lib/features/record/body_map.dart`, `lib/widgets/spray_guide_diagram.dart`)**: `AvatarGeometry.anchorOf` 1곳에서 좌표를 중앙 관리하므로, 포즈 표준 앵커셋만 갱신하면 분사 기록과 분사 가이드가 동시에 맞물립니다.
- **포용성 설계 범위(`lib/data/paper_doll_manifest.dart`, `PRODUCTION_PLAN.md`)**: 피부 6톤, 아프로·박스 브레이드·로크스·히잡, 무쌍·40대 얼굴까지 포괄한 목록 자체는 매우 우수하므로 새 화풍의 페르소나 설계에도 그대로 계승할 가치가 있습니다.

---

## 확인하지 못한 것

1. **동일 인물 일관성·뒷모습·남성/어두운 피부톤 실제 생성 결과(`02`, `03`, `04`, `06`)**: 내장 Nano Banana 3 서버의 일시적 용량 오류(`HTTP 503 UNAVAILABLE`)로 규칙에 따라 즉시 중단하여 육안 확인하지 못했습니다(3일 파일럿 1일차 최우선 확인 대상).
2. **실제 휴대폰(Android/iOS)에서의 셰이더 성능 및 축소 시인성**: 방안 4의 Flutter `FragmentShader` 프레임 비용과, 방안 1의 7.2등신 얼굴이 360dp 소형 폰 프로필 동그라미·다이어리 카드에서 얼마나 선명히 읽히는지는 실기기에서 확인하지 못했습니다.
3. **YouTube 튜토리얼·GDC 영상 본편 직접 시청**: 사례 1, 4, 5, 6의 유튜브 영상은 직접 재생하지 못했고 공식 기사·검색 요약·문서 정보만 확인했습니다.
4. **한국 AI 기본법(2026-01-22 시행)의 앱 내 장식용 AI 일러스트 표시 의무 세부 범위**: 1월 법률 페이지 배포 시 Opus의 최종 법률 검토가 필요합니다.
