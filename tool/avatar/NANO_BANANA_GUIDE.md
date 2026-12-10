# 새 의상·헤어를 Nano Banana 3로 만들 때의 규칙과 프롬프트

작성: 2026-12-10. 대상 모델: **Nano Banana 3** (`gemini-nano-banana-3`, 2026-12-08 공개).
Gemini 앱, AI Studio, Gemini API에서 쓸 수 있습니다.

이 문서의 목표는 하나입니다. 새로 그린 의상과 헤어가 **우리 마네킹에 처음부터 딱 맞게** 나오게 하는 것입니다.
그다음 맞춤 도구와 검사기를 통과한 것만 앱에 넣습니다.
예전 방식은 옷을 따로따로 그려서 몸에 맞는다는 보장이 없었고, 그 결과 의상 0/110, 헤어 11/45만 검사를 통과했습니다.

---

## 1. Nano Banana 3에서 이 작업에 쓰는 기능

아래는 공식 문서 기준이며, 2026-12-10에 확인했습니다. 공개 직후라 바뀔 수 있으니 처음 쓸 때 한 번 시험해 보세요.

| 기능 | 쓰는 법 | 이 작업에서의 용도 |
| --- | --- | --- |
| 마스크 편집 | 기준 그림(`BASE_IMAGE`)과 흑백 마스크(`MASK`)를 함께 보냅니다. 마스크 밖 픽셀은 그대로 둡니다. | **핵심.** 마네킹은 그대로 두고 마스크 안에만 옷이나 머리를 그리게 해서 위치를 픽셀 단위로 맞춥니다. |
| 투명 배경 | `imageConfig.background = "transparent"`(generateContent) 또는 `response_format.background`(Interactions)를 쓰면 RGBA PNG가 나옵니다. | 레이어를 뽑을 때 씁니다. |
| 레이어 나누기 | 한 장을 캔버스 전체 크기의 레이어 3~6장으로 나눕니다. | 입힌 그림에서 몸, 옷, 신발 또는 앞머리, 뒷머리를 분리합니다. |
| 참고 그림 | 한 번에 최대 14장까지 보낼 수 있습니다. | 그림체 참고(합격한 기존 의상 2~3장)와 앞모습을 참고로 뒷모습 그리기에 씁니다. |
| 여러 번 고치기 | Interactions API에서 `store=True`와 `previous_interaction_id`를 씁니다. | 앞모습을 만든 다음 "같은 옷의 뒷모습"을 그리게 하고, 고칠 점을 이어서 요청합니다. |
| 크기 | 1K, 2K, 4K, 8K. | **2026-12-10 실제 확인**: Interactions API(v1beta)는 `image_size="1024x2048"`을 400으로 거부합니다. `image_size="2K"`에 `aspect_ratio`를 빼고 BASE_IMAGE·MASK를 보내면 기준 그림과 같은 1024×2048로 나옵니다. |
| 색 지정 | 프롬프트에 HEX 색을 씁니다(예: `#8FA7C9`). | 기본 색을 정확히 맞출 때 씁니다. |

- 그림 한 장 값: 문서상 2K 기준 약 $0.05였지만, 실제로는 훨씬 많이 들었습니다(2026-12-11, 맨살 표시 28회).
  thinking "high"로 실시간 호출했더니 한 장에 약 $0.22~0.25였고, 생각 토큰이 비용의 절반쯤이었습니다. 무료 사용량은 없습니다.
- 호출 규칙(사용자 전역 규칙 GEMINI.md):
  - 여러 장은 **Batch API**로 보냅니다(50% 할인). 예외는 한 장 시험, 이어서 고치기, 실시간 요청뿐입니다.
  - thinking_level은 작업 난이도에 맞춥니다. 의상 그리기처럼 어려운 생성만 "high"이고, 맨살 초록 칠하기·색 보정 같은 단순 편집은 "medium" 또는 "minimal"입니다.
  - 이어서 고치기(previous_interaction_id)는 크기가 1440×2880으로 바뀌거나 목 경계에 흰 띠가 생겨, 실패하면 새로 생성합니다.
- API 키는 직접 넣어 실행하셔야 합니다. Claude는 키를 입력하지 않습니다.
- 마스크 색 규칙(흰색 = 고칠 곳)과 2K에서 마스크 편집이 되는지는 문서 요약에서만 확인한 내용입니다. **처음 한 장으로 꼭 시험하세요.**

---

## 2. 준비물: 생성 도구 묶음

```
GARMENT_STEP=kit GARMENT_OUT=<작업 폴더> flutter test test/avatar_tools/garment_refit_test.dart --plain-name "생성 도구 묶음"
```

결과는 `<작업 폴더>/gen_kit/`에 생깁니다. 모두 1024×2048입니다.

| 파일 | 내용 |
| --- | --- |
| `base_<female\|male>_<front\|back>_2x.png` | 기준 그림. 민머리 베이스에 흰 속옷을 입히고 흰 배경에 놓은 것입니다. 맨몸은 보내지 않습니다. |
| `mask_garment_*` | 보통 옷용. 머리를 뺀 몸에서 24px(2배 크기에서는 48px)까지 고칠 수 있습니다. |
| `mask_garment_wide_*` | 코트, 퍼지는 치마, 볼륨 소매용. 70px까지 고칠 수 있습니다. |
| `mask_hair_*` | 헤어용. 머리에서 70px까지와 허리 위 몸 둘레 60px까지 고칠 수 있습니다. 앞모습은 얼굴(눈썹 아래~턱 끝)을 보호합니다. |
| `check_*.png` | 확인용. 고칠 수 있는 영역을 붉게 칠한 그림입니다. |

**그림체 참고 그림**으로는 검사에 합격한 기존 의상 2~3장을 함께 보냅니다(`assets/avatars/doll/garments/<id>_front.webp`). 새 옷과 비슷한 종류면 더 좋습니다.

---

## 3. 지켜야 할 규칙

### 공통
1. **캔버스, 자세, 몸은 바꾸지 않습니다.**
   - 기준 그림 위에 마스크 편집으로만 그립니다.
   - 몸을 늘리거나, 팔 각도를 바꾸거나, 화면을 자르거나 옮기면 실패입니다.
2. **그림체**: 손으로 칠한 수채화, 따뜻한 세피아 잉크 윤곽선, 부드러운 파스텔 물감, 옅은 종이 결.
   - 글자, 워터마크, 테두리, 바닥 그림자를 넣지 않습니다.
   - 특정 작가나 게임 이름을 그림체로 쓰지 않습니다.
3. **디자인 방향**: 20~30대가 실제로 입는 요즘 옷만 만듭니다. 판타지, 코스튬, 갑옷은 만들지 않습니다.
4. **앞모습을 먼저 만들고, 뒷모습은 같은 대화에서 앞모습 결과를 참고로 그립니다.** 색, 길이, 소재가 같아야 합니다(검사기의 앞뒤 윤곽 비교).
5. 받은 그림은 512×1024로 줄여서 저장합니다. 이름 규칙은 아래와 같습니다.
   - 의상: `<id>_front.png`, `<id>_back.png`
   - 헤어: 아래 헤어 항목을 따릅니다.

### 의상
- 옷은 **신발까지 한 벌**입니다. 양말이나 스타킹도 옷에 포함합니다.
- **틈이 없어야 합니다.**
  - 소매는 팔을 완전히 감싸고, 바지 끝과 치마 밑단은 다리를 가로질러 끝까지 닿아야 합니다.
  - 옷 가장자리와 몸 윤곽 사이에 맨살 띠가 남지 않아야 합니다. 검사 항목 "맨살 삐져나옴"에 해당합니다.
- **반드시 가릴 곳**(가슴, 골반)은 옷이 덮어야 합니다. 흰 속옷이 비치거나 보이면 실패입니다.
- 마스크는 옷의 실루엣에 맞춰 고릅니다.
  - 딱 붙는 옷이나 보통 옷은 `garment`, 코트, 플레어 스커트, 볼륨 소매는 `garment_wide`를 씁니다.
  - 마스크 밖으로 나갈 디자인(아주 넓은 망토 등)은 만들지 않습니다.
- **색 바꾸기를 위해** 상의와 하의는 각각 **한 가지 색 계열의 천**으로 그립니다.
  - 위아래 색이 뚜렷이 다르면 앱에서 따로 바꿀 수 있습니다.
  - 위아래가 같은 색이면 원피스로 보고 한꺼번에 바꿉니다.
  - 체크, 배색, 꽃무늬처럼 여러 색이 섞인 천은 색 바꾸기가 꺼집니다. 일부러 원하는 경우에만 씁니다.
- 흰 천은 피할 필요는 없지만, 순백(#FFFFFF)이 넓게 이어지지 않게 옅은 음영과 결을 넣습니다. 검사 항목 "평평한 흰 덩어리"에 해당합니다.
- 머리카락, 모자, 가방, 손에 든 물건은 그리지 않습니다. 장신구는 옷에 붙은 것(벨트, 단추, 리본)만 그립니다.
- 남성 의상은 male 기준 그림, 여성 의상은 female 기준 그림에 그립니다.

### 헤어
- **두피를 완전히 덮어야 합니다.** 정수리, 옆머리, 뒤통수에 민머리가 비치면 실패입니다(두피 덮임 검사).
- **뒷모습 정수리는 둥글게 다 그립니다.** 예전 그림은 뒷모습 정수리가 잘려서 따로 고쳐야 했습니다.
- 얼굴(눈썹 아래~턱)은 가리지 않습니다. 앞머리는 눈썹 위까지만 내려옵니다.
- 모자, 머리띠 말고 다른 장식, 옷, 배경은 그리지 않습니다. 작은 리본이나 고무줄처럼 머리에 붙은 장식은 괜찮습니다.
- 머리끝이 캔버스 밖으로 나가지 않게 합니다. 아주 긴 머리는 허리 위에서 끝냅니다.
- 앱은 헤어를 세 장으로 겹칩니다. 앞모습은 레이어 나누기로 나눠 받습니다.
  - `<id>_front_over.png`: 얼굴과 몸 **앞**에 오는 머리(앞머리, 어깨 앞으로 넘긴 머리)
  - `<id>_front_behind.png`: 머리와 몸 **뒤**로 보이는 머리(어깨 뒤로 흐르는 긴 머리)
  - `<id>_back.png`: 뒷모습
  - 색 바꾸기 마스크(`*_mask.png`)는 헤어 맞춤 도구가 만듭니다.
- 기본 머리색은 중간 밝기의 갈색 계열로 그립니다. 앱이 명도와 결을 살린 채 색을 바꿉니다.

---

## 4. 프롬프트

Gemini에는 **영어 프롬프트**가 가장 안정적입니다. `{ }` 안만 바꿔서 씁니다.

### 4-1. 의상 앞모습 (마스크 편집)
보낼 것: `base_<g>_front_2x.png`(BASE_IMAGE), `mask_garment[_wide]_<g>_front_2x.png`(MASK), 그림체 참고 2~3장.
설정: 1024x2048, background opaque, thinking high.

```
Edit the base image. Dress the mannequin in {a soft sage-green cropped cardigan with pearl buttons over a cream camisole, a pleated light-grey midi skirt, and cream ballet flats with white ankle socks}.

Strict rules:
- Keep the mannequin's body, pose, arm angle, head, face and canvas exactly as they are. Paint only inside the mask.
- The outfit must fit this exact body: sleeves fully wrap the arms, hems reach edge to edge across the legs, no gap of bare skin between the clothing edge and the body outline.
- The chest and hips must be fully covered; no underwear may show.
- Include the shoes (and socks if any) as part of the outfit.
- Style: hand-painted watercolor illustration matching the reference images, delicate warm sepia ink outlines, soft pastel watercolor washes, subtle paper grain. Fabric has gentle shading; no large flat pure-white areas.
- Top and bottom are each one solid color family {top: #A9BFA0 sage, bottom: #C9C7C2 light grey} so they can be recolored later.
- No hair, no hat, no bag, no props, no text, no watermark, no border, no ground shadow. Plain white background.
- Modern everyday fashion for people in their 20s–30s; nothing fantasy or costume-like.
```

### 4-2. 의상 뒷모습 (같은 대화에서 이어서)
보낼 것: `base_<g>_back_2x.png`(BASE_IMAGE), `mask_..._<g>_back_2x.png`(MASK). 앞모습 결과는 이전 대화로 이어집니다.

```
Now edit this back-view base image. Dress the mannequin, seen from behind, in the exact same outfit as the front view you just made: same colors, fabric, lengths, buttons/seams as they would appear from the back, and the same shoes seen from behind.
Keep the body, pose and canvas exactly as they are and paint only inside the mask. Same style and rules as before: no skin gaps at sleeves or hems, hips fully covered, no hair, no props, no text, white background.
```

### 4-3. 옷 레이어 뽑기 (투명 배경)
입힌 그림에서 옷만 꺼냅니다. 설정: background transparent.

```
Split this image into layers on full-size transparent canvases, keeping every pixel position unchanged:
1) the mannequin body only (as it was before dressing),
2) the complete outfit including shoes and socks, with transparent background and transparent wherever the body shows through,
3) anything else (should be empty).
Do not redraw, move or resize anything.
```

- 2번 레이어가 `<id>_front.png`(뒷모습은 `_back`)가 됩니다.
- 레이어 나누기가 원하는 대로 안 되면, 입힌 그림과 기준 그림의 차이로 옷을 꺼내는 도구를 만들어 씁니다(아래 5번).

### 4-4. 헤어 앞모습
보낼 것: `base_<g>_front_2x.png`, `mask_hair_<g>_front_2x.png`, 기존 헤어 참고 1~2장.

```
Edit the base image. Give the bald mannequin {a shoulder-length soft C-curl bob with see-through bangs}, hair color {#6B4A3A medium brown}.

Strict rules:
- Keep the face, body, pose and canvas exactly as they are. Paint only inside the mask. Bangs stop at the eyebrows; the face stays fully visible.
- The hair must completely cover the scalp: no bald skin visible at the crown, temples or sides.
- Hair ends stay inside the canvas and above the waist.
- Style: hand-painted watercolor matching the references, warm sepia ink strand lines, soft washes, natural strand texture.
- No hat, no headband, no clothing, no text, white background.
```

이어서 레이어로 나눕니다(background transparent).

```
Split the hair into two full-size transparent layers without moving any pixel:
1) hair that is in front of the face, neck and shoulders (bangs, locks falling over the front),
2) hair that is behind the head and body (the back mass seen around the head and behind the shoulders).
Nothing else in either layer.
```

### 4-5. 헤어 뒷모습

```
Now edit this back-view base image. Give the mannequin, seen from behind, the exact same hairstyle and color as the front view: the whole back of the head fully covered with a rounded, complete crown (do not crop the top of the head), same length and ends.
Keep the body and canvas unchanged, paint only inside the mask, no text, white background.
```

### 4-6. 자주 쓰는 고치기 요청

| 문제 | 이어서 보낼 말 |
| --- | --- |
| 소매나 밑단 옆에 맨살 틈 | `Extend the sleeve cuffs and hems so they meet the body outline on both sides; no bare-skin gap. Change nothing else.` |
| 속옷이 보임 | `Make the fabric fully opaque over the chest and hips so no underwear shows. Change nothing else.` |
| 몸이나 자세가 바뀜 | 그 결과는 버리고 4-1부터 다시 시작합니다. 고치기 요청으로는 위치가 정확히 돌아오지 않습니다. |
| 넓은 순백 | `Add soft watercolor shading and fabric texture to the white areas; avoid flat pure white.` |
| 뒷모습 정수리 잘림 | `Draw the complete rounded top of the head with hair; nothing cropped.` |

---

## 5. 받은 뒤 처리 순서

1. 512×1024로 줄입니다.
   - 의상은 `<작업>/src/garments/<id>_<front|back>.png`, 헤어는 `<작업>/src/hairs/`에 둡니다.
   - 마스크 편집으로 입힌 그림(기준 그림 위에 옷을 그린 것)은 [extract_garment_edits.py](extract_garment_edits.py)로 옷만 꺼내며 줄입니다.
     기준 그림과 달라진 외곽선 안쪽을 옷으로 잡고, 밑단 아래 맨살 그림자 띠는 뺍니다.
     ```
     python -I tool/avatar/extract_garment_edits.py <요청 폴더> result_back.png <src/garments>/<id>_back.png --key <맨살 표시 그림>
     ```
   - **맨살 표시 그림이 필요합니다.** 기준 그림에 예전 흰 속옷이 있어서, 옷이 덮지 않는 자리를 Nano Banana가 맨살로 다시 칠합니다.
     기준 그림과의 차이만으로는 이 맨살과 크림·분홍 천을 가르지 못했습니다(2026-12-10, 22장 중 약 16장).
     그래서 받은 그림을 한 번 더 보내 드러난 맨살만 #00FF00으로 칠해 받습니다(`nano_banana_requests/skin_key/`,
     프롬프트 `ANTIGRAVITY_PROMPT_SKIN.md`). 다음에 기준 그림을 만들 때는 속옷 없는 민머리 마네킹을 쓰는 것을 검토하세요.
   - 맨살 표시 그림이 있을 때 옷 꺼내기 규칙(2026-12-11, 22벌로 맞춤):
     - 초록(G가 R·B보다 60 넘게 큼)은 맨살로 빼고, 초록·배경이 아니며 옷에 이어진 마스크 안 픽셀은 모두 옷에 넣습니다.
       Nano Banana가 천 일부를 기준 그림의 피부색 그대로 둔 곳(date_bolero_slip 슬립)도 이렇게 메워집니다.
     - 배경: 받은 그림에서 캔버스 가장자리와 이어진 흰 픽셀.
     - 빼는 것: 맨살 옆 4px 안에서 기준 그림 그대로인 몸 윤곽선, 맨살과 배경 사이에 낀 폭 7px 미만의 다시 그린 윤곽선.
     - 넓히는 것: 옷 가장자리가 마네킹 윤곽보다 4px 안쪽에 그려진 곳(어깨선)은 3px 안쪽 옷 색으로 채워 윤곽까지 넓힙니다.
     - 비치는 천 너머로 옅은 초록빛이 스며든 맨살 표시 그림은 그대로 씁니다. Nano Banana에 고치기 요청(이어 보내기)을 하면
       크기가 1440×2880으로 바뀌거나 목 경계에 흰 띠가 생겨, 실패하면 처음부터 새로 생성합니다.
   - 헤어는 [extract_hair_edits.py](extract_hair_edits.py)로 꺼낸 뒤 헤어 작업 폴더에서 `HAIR_STEP=final`을 돌립니다.
     기준과 달라진 어두운 픽셀이 머리카락이고, 얼굴 위 앞머리(마스크 밖)도 턱선 위에서 머리에 이어지면 넣습니다.
     짧은 머리는 front_behind 없이 front_over 한 장이면 됩니다(앱·검사기·에셋 빌드 모두 없으면 건너뜀).
2. 헤어는 헤어 맞춤 도구(`test/avatar_tools/hair_refit_test.dart`)로 처리합니다. 순서: 맞추기 → `HAIR_STEP=tex_prep` → ComfyUI → `tex_compose` → `final`. 자세한 내용은 [MANNEQUIN_SPEC.md](MANNEQUIN_SPEC.md) §8.
3. 의상은 아래 순서로 처리합니다(§9, §10-2). 먼저 원본 정리 도구로 그림 밖 그림자·초록 번짐을 지웁니다(설정: `garment_source_cleanup.json`).
   - Nano Banana로 다시 그린 뒷모습은 이미 깨끗해서 정리 도구를 거치지 않고, 정리된 원본 묶음(`src_clean`)을 복사한 뒤
     그 위에 덮어써 새 묶음(2026-12-11: `D:/ComfyUI_dl/garment_all/src_nb`)을 만들어 아래 `<src_clean>` 자리에 씁니다.
   ```
   python -I tool/avatar/clean_garment_sources.py <src/garments> <src_clean>
   GARMENT_SRC=<src_clean> GARMENT_OUT=<작업> flutter test test/avatar_tools/garment_refit_test.dart --plain-name "의상을 민머리"
   GARMENT_STEP=covers GARMENT_OUT=<작업> flutter test test/avatar_tools/garment_refit_test.dart --plain-name "덮는 구역 규칙"
   GARMENT_STEP=tint GARMENT_SRC=<src_clean> GARMENT_OUT=<작업> flutter test test/avatar_tools/garment_refit_test.dart --plain-name "색 바꾸기 레이어"
   ```
   - `tint_sheet_*.png`에서 상의(빨강)와 하의(파랑)가 맞게 나뉘었는지 눈으로 봅니다. 자동 판정이 틀리면 `garment_tint_overrides.json`에 적습니다(§10-3).
   - 뒷모습에 광택이 강해 밝은 색으로 바꾸면 번쩍이는 옷은 `backShine`(0~1)으로 뒷모습 대비를 줄이고 밝기를 앞에 맞춥니다(§10-8).
   - 덮는 구역 규칙(`garment_covers.json`)은 새 의상 항목만 더해집니다. 기존 항목이 바뀌면 이유를 확인합니다.
4. 검사기를 돌립니다.
   ```
   AVATAR_ASSET_ROOT=<검사 폴더> AVATAR_CHECK_DIR=<결과 폴더> flutter test test/avatar_asset_check_test.dart --plain-name "실제 아바타"
   ```
   - **합격 기준**: 맨살 삐져나옴, 가려야 할 자리 드러남, 덜 덮음, 색 바꾸기 레이어 안 맞음이 0이어야 합니다.
   - 탈락은 `overlays/`의 그림을 **하나씩 확대해 보고** 판정합니다. 디자인이면 이유와 함께 `garment_check_exceptions.json`에 적고, 아니면 고치거나 다시 그립니다.
5. 합격한 것만 [build_doll_assets.py](build_doll_assets.py)로 앱 에셋에 넣습니다. 앞뒤 색이 다르게 나왔으면 `UNIFY`에 적고, 기본 헤어는 `HAIR_OVERRIDES`에 적습니다. 렌더러 설명은 [MANNEQUIN_SPEC.md](MANNEQUIN_SPEC.md) §10에 있습니다.

**다시 그려야 할 예전 의상 뒷모습 22벌:** ath_ballet_mini, ath_jogger, ath_pilates, date_chiffon_mini, lavender, masc_cargo, ath_tennis, ath_tennis_pink, ballet, boy_cargo, boy_cargo_mini, date_blue_lace, date_bolero_slip, date_burgundy_tweed, fem_shirt_dress, gst_cape, gst_lace, gst_mini_pearl, gst_navy, gst_tweed, knit, off_vest. 요청 묶음은 `D:\ComfyUI_dl\nano_banana_requests` 02~23번 폴더입니다. 앞모습과 디자인이 다릅니다([MANNEQUIN_SPEC.md](MANNEQUIN_SPEC.md) §10). 앞모습 그림을 참고 그림으로 넣고 4-2로 뒷모습만 새로 만듭니다.

**아직 없는 도구(첫 신규 제작 때 만들 것):** 4-3의 레이어 나누기가 기대대로 안 될 때 쓸 도구입니다. 입힌 그림과 기준 그림의 차이로 옷 픽셀을 꺼내는 단계(`GARMENT_STEP=extract`)입니다.

---

출처:
- https://aistudio.google.com/docs/models/gemini-nano-banana-3
- https://docs.cloud.google.com/gemini/platform/models/guides/gemini-nano-banana-3
- https://blog.google/innovation-and-ai/models-and-research/gemini-models/nano-banana-3/
