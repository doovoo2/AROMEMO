# 라이한(Rayhaan) 10종 추가 (2026-12-29)

사용자 요청으로 중동 브랜드 라이한의 향수 10종을 넣었습니다. 카탈로그는 2,000종 → 2,010종, 브랜드는 131 → 132개입니다(화면·홍보에는 개수를 쓰지 않습니다).

## 어떻게 골랐나

- 판매처의 인기 목록(Jomashop 10종, Friday Charm 10종)에 있거나 여러 판매처에서 함께 다루는 것 가운데, 병 사진과 노트를 확인할 수 있는 것을 골랐습니다.
- 뺀 것: 파라오·녹턴 엘릭서·울프(2026년 신제품이거나 정보가 적음), 오션 러시·임페리아·다크 레더·우드 누아(고른 10종과 결이 겹침).

## 근거와 한계

- **노트·농도·성별은 공식 상품 페이지(rayhaanperfumes.me)를 따랐습니다.** 사이트가 자동 접속 확인 창으로 막혀 있어 페이지를 직접 열지는 못했고, 검색 엔진이 저장해 둔 공식 페이지 내용으로 확인했습니다. 출시 연도는 공식에 없어 판매처 설명입니다.
- 공식 사이트로 본 근거: `rayhaanperfumes.com`이 `rayhaanperfumes.me`로 이어지고, 그 사이트의 문의 메일이 `@rayhaanperfumes.com`이며, 판매처가 적은 창업자 이름과 같습니다.
- 병 사진은 Perfumeonline.ca·Jomashop의 새 제품 사진(C 등급)으로 비교했습니다. 기록: `D:\ComfyUI_dl\bottle_audit\ref\current_refs.json`
- 병 그림 10장은 무료 그림 한도를 쓰지 않고 코드로 직접 그렸습니다(`D:\ComfyUI_dl\catalog_rayhaan\ren.py`). 글자·로고는 없고, 격자 무늬는 일반 기하 무늬를 계산해서 그렸으며, 사자·호랑이 부조는 실제 조각을 옮기지 않고 앞을 보는 단순한 얼굴로 새로 만들었습니다.

| 이름 | 농도 | 연도 | 성별 | 확인한 곳 | 갈린 점·정한 까닭 |
| --- | --- | --- | --- | --- | --- |
| 아쿠아티카 (Aquatica) | 오 드 퍼퓸 | 2025 | 남성 | 공식, scento.com(연도) | 판매처에는 가데니아·통카빈·패출리로 적은 곳도 많으나 공식을 따름 |
| 테라 (Terra) | 오 드 퍼퓸 | 2025 | 남성 | 공식, arvellafragrance.com(연도) | 단계마다 7개까지만 적어 제라늄·장미, 자작나무·앰버그리스·말톨·머스크는 뺌. 공용으로 파는 곳도 있으나 공식 유럽 매장·Notino의 남성 분류를 따름 |
| 옵시디언 (Obsidian) | 오 드 퍼퓸 | 2025 | 남성 | 공식, ferwer.com(연도) | 공식과 Ferwer가 같음 |
| 엘릭서 (Elixir) | 오 드 퍼퓸 | 2024 | 남성 | 공식, ferwer.com(연도) | 꿀·토바코는 공식 노트 표에는 없고 공식 소개 글에 있음. 공용으로 파는 곳도 있으나 공식 분류(남성)를 따름 |
| 키스 (Kiss) | 오 드 퍼퓸 | 2025 | 여성 | 공식, ferwer.com(연도) | 연유는 앱의 노트 이름 "밀크"로 옮김 |
| 퍼시픽 (Pacific) | 오 드 퍼퓸 | 2022 | 남성 | 공식, jomashop.com, superdrug.com(연도) | 공식과 Jomashop이 같음 |
| 퍼시픽 아우라 (Pacific Aura) | 오 드 퍼퓸 | 2025 | 남성 | 공식, scento.com(연도) | 판매처에는 만다린·앰브록산으로 적은 곳이 있으나 공식을 따름 |
| 라이언 (Lion) | 오 드 퍼퓸 | 2024 | 남성 | 공식, scento.com(연도) | 공식과 판매처가 같음 |
| 타이거 (Tiger) | 오 드 퍼퓸 | 2025 | 남성 | 공식, tjhughes.co.uk(연도) | 공식 상품은 오 드 퍼퓸. 판매처의 "Cal Cologne Edition 엑스트레"는 노트가 다른 별도 판으로 보여(사용 후기 1건) 넣지 않음 |
| 코리움 (Corium) | 오 드 퍼퓸 | 2023 | 남성 | 공식, jomashop.com, superdrug.com(연도) | 라반딘은 앱의 노트 이름 "라벤더"로 옮김 |

## 넣은 곳

- `lib/data/catalog_rayhaan.dart`, `lib/data/catalog_en_rayhaan.dart`(영어 소개), `lib/data/perfume_metadata.dart`(성별), `lib/data/links.dart`(공식 홈페이지)
- 검색: "라이한" 말고도 "레이한", "Rayhan", "ライハーン"으로 찾습니다.
- 병 그림: `assets/bottles/b29_rayhaan_*.webp` 10장(261KB)
- 테스트: `test/catalog_rayhaan_test.dart`, 개수 확인은 `test/widget_test.dart`
