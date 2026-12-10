# ComfyUI 설치 기록 (2026-12-10)

아바타 마네킹·의상 레이어를 마스크 안에서만 다시 그리기 위한 로컬 이미지 생성 환경입니다. 프로젝트 밖(`D:\ComfyUI_windows_portable`)에 있습니다.

| 항목 | 값 |
| --- | --- |
| ComfyUI | v0.47.0 Windows 포터블 NVIDIA판 (GitHub `Comfy-Org/ComfyUI`) |
| PyTorch | 2.14.1 + CUDA 13.0 (포터블에 포함) |
| GPU | RTX 5090, VRAM 32GB — 인식 확인 |
| 실행 | `D:\ComfyUI_windows_portable\run_nvidia_gpu.bat` → 브라우저 `http://127.0.0.1:8188` (이 PC 안에서만 열림) |

## 모델 (`ComfyUI\models\`)

| 폴더 | 파일 | 출처 | 용도 |
| --- | --- | --- | --- |
| `checkpoints` | `sd_xl_base_1.0.safetensors` | `stabilityai/stable-diffusion-xl-base-1.0` | 기본 모델(SDXL, 상업적 사용 허용 라이선스) |
| `vae` | `sdxl_vae_fp16_fix.safetensors` | `madebyollin/sdxl-vae-fp16-fix` | 색 깨짐 방지 |
| `controlnet` | `controlnet_union_sdxl_promax.safetensors` | `xinsir/controlnet-union-sdxl-1.0` | 윤곽·자세 유지 |
| `inpaint` | `fooocus_inpaint_head.pth`, `inpaint_v26.fooocus.patch` | `lllyasviel/fooocus_inpaint` | 마스크 안만 다시 그리기 |

## 커스텀 노드 (`ComfyUI\custom_nodes\`)

- `comfyui_controlnet_aux` (Fannovel16): Canny·Lineart 등 전처리
- `comfyui-inpaint-nodes` (Acly): Fooocus 인페인트 적용

## 확인한 것

- 서버 실행, GPU 인식, 위 노드 불러오기 성공
- 시험 생성 1장(1024×1024, 20단계): 모델 불러오기 포함 38초. 결과 `ComfyUI\output\install_smoke_00001_.png`
- `triton` 없음 안내가 뜨지만 정보 메시지일 뿐 동작에 문제없음

## 정리할 수 있는 것

- `D:\ComfyUI_dl\ComfyUI_windows_portable_nvidia.7z`(2.1GB): 설치에 쓴 압축 파일. 다시 설치할 일이 없으면 지워도 됩니다.

## 다음

1. 마네킹 4장의 머리(올림머리)·흰 속옷 부분만 마스크로 다시 그리기 → 결과를 보고 고르기
2. 화풍 맞추기: SDXL 기본 모델만으로는 지금 수채화 화풍과 다를 수 있음. 마음에 드는 기존 그림으로 화풍 LoRA 학습 검토
3. 생성 결과는 `test/avatar_asset_check_test.dart` 검사를 통과해야 채택

## 마네킹 다시 그리기 1차 시험 (2026-12-10)

도구: `test/avatar_tools/mannequin_inpaint_test.dart`(준비·합성) + `tool/avatar/mannequin_inpaint.py`(ComfyUI 호출).
작업 폴더 `D:\ComfyUI_dl\mq` — 후보는 `composed/`, 비교 그림은 `sheet_<마네킹>.png`.

순서: 준비(`MANNEQUIN_STEP=prep`) → `python_embeded\python.exe -I tool/avatar/mannequin_inpaint.py D:/ComfyUI_dl/mq 4` → 합성(`MANNEQUIN_STEP=compose`). 몸 윤곽은 합성 단계에서 원본 그대로 유지됩니다(넓어지지 않음).

| | 머리(머리카락 제거) | 몸(흰 속옷 제거) |
| --- | --- | --- |
| 여 앞 | 좋음(4장 모두 민머리) | 속옷은 사라졌지만 메운 자리가 살짝 어둡고 평평함 |
| 여 뒤 | 나쁨: 뒤통수에 어두운 자국·번들거림 | 같음 |
| 남 앞 | 좋음(후보 1·4) — 앞머리 기준선 116 추가 후 | 같음 |
| 남 뒤 | 보통: 번들거림 | 같음 |

배운 것:
- 원본 그대로(denoise 1) 다시 그리면 SDXL이 속옷·머리카락을 다시 그려 넣거나 뒤통수에 얼굴을 그립니다.
- 몸은 "우리가 먼저 피부색으로 메우고 → 결만 입히기(denoise 0.5)"가 가장 낫지만, 메운 자리 명암이 주변과 달라 반바지 모양이 비칩니다.

다음 시도 후보:
1. 메우기를 세로줄 보간 대신 주변 피부 결을 복사하는 방식(패치 복사)으로 바꾸고, 명암을 주변에 맞춘 뒤 denoise 0.6~0.7.
2. 뒤통수: 생성 대신 머리 윤곽 타원을 직접 피부색으로 칠하고 결만 입히기.
3. 그래도 안 되면 SDXL 기본 모델 대신 수채화 일러스트에 강한 모델이나 LoRA(내려받기 승인 필요).

## 2차 시험 결과 (2026-12-10) — 민머리·속옷 없는 마네킹 4장 확보

고른 결과: `tool/avatar/mannequin/bald_<마네킹>.png` (여 앞 s103, 여 뒤 s101, 남 앞 s104, 남 뒤 s103).
목 아래 윤곽은 원본과 0px 차이, 원본 밖으로 늘어난 픽셀 0 — 바뀐 곳은 머리카락이 빠진 머리뿐입니다.

무엇이 통했나:
- 앞머리: Fooocus 인페인트(새로 그리기). 남자 앞머리는 얼굴 타원 안이라도 y<116 어두운 픽셀을 마스크에 넣어야 지워짐.
- 뒤통수: 생성 대신 앞 민머리 치수의 타원을 직접 칠하고(등 위쪽 피부색) 결만 입히기(denoise 0.45). 목덜미 머리카락도 마스크에 포함.
- 속옷 자리: 생성(denoise 0.5 이상)은 가슴·유두 같은 해부 표현과 얼룩을 만들어 버림 → 쓰지 않음.
  우리가 직접 메우기(위·아래 맨살 색 보간, 그림자 6px 건너뛰고 평균) → 흐리기 → 바깥 맨살과 평균 색 맞추기 →
  아래 맨살의 잔결만 ±6 옮기기 → denoise 0.25로 결만 → 합성 때 가장자리 6px 섞기. 마스크는 9px 넓힘(옷 그림자 포함).

남은 점:
- 메운 몸통·골반은 주변보다 살짝 평평하고 밝습니다. 앱에서는 이 구역이 항상 옷에 덮이고(덮는 구역의 몸은 그리지 않음) 보이지 않으므로 기준 마네킹 용도로는 충분하다고 판단.
- 피부톤별 베이스(현재 3종)는 이 4장을 기준으로 색만 바꿔 다시 만들어야 합니다.
- 구역 지도(`mannequin_spec.dart`)는 아직 `source_*` 기준. 머리 모양이 바뀌었으니 `bald_*`로 옮길지 결정 필요(목 아래는 동일).
