"""Nano Banana 마스크 편집으로 받은 헤어 그림에서 머리카락 레이어만 꺼냅니다(NANO_BANANA_GUIDE.md §5).

기준 그림은 민머리 마네킹이라, 기준과 크게 달라졌고(채널 차이 STRONG 초과) 어두운(밝기 DARK 미만) 픽셀이 머리카락입니다.
- 앞머리는 얼굴 위로 내려와 헤어 마스크(얼굴 자리를 비움) 밖에 그려집니다. 그래서 턱선 위에서는 마스크 밖이라도
  머리 덩어리에 이어진 머리카락을 넣습니다.
- 눈썹·눈처럼 따로 떨어진 어두운 곳과, 목·어깨 윤곽선을 다시 그린 선은 가장 큰 덩어리만 남겨서 뺍니다.
- 머리 안의 밝은 윤기는 둘러싸인 구멍 채우기로 넣되, 가닥 사이 이마 맨살(기준 그림 그대로)은 남깁니다.

앞모습은 `<id>_male_front_over.png` 한 장으로 냅니다. 짧은 머리라 몸 뒤로 흐르는 머리(front_behind)가 없습니다.
결과는 헤어 맞춤 작업 폴더에 두고 `HAIR_STEP=final`로 최종본(테두리 정리, 색 바꾸기 마스크)을 만듭니다.

쓰기: python -I extract_hair_edits.py <base 2배> <mask 2배> <결과 2배> <턱 줄(1배)> <저장할 512×1024 PNG>
"""
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

STRONG = 20
DARK = 170
FILL_DIFF = 25
WARM = 40


def extract(base_path, mask_path, result_path, chin):
    base = np.array(Image.open(base_path).convert('RGB')).astype(int)
    edit = np.array(Image.open(mask_path).convert('L')) >= 128
    res = np.array(Image.open(result_path).convert('RGB')).astype(int)
    if res.shape != base.shape:
        raise SystemExit(f'크기가 다릅니다: {res.shape} {base.shape}')
    lum = res @ np.array([0.3, 0.59, 0.11])
    hairy = (np.abs(res - base).max(2) > STRONG) & (lum < DARK)
    head = np.zeros_like(edit)
    head[: chin * 2] = True
    hair = hairy & (edit | head)
    hair = ndimage.binary_closing(hair, iterations=2) | hair
    lab, n = ndimage.label(hair, structure=np.ones((3, 3)))
    if n == 0:
        raise SystemExit('머리카락을 찾지 못했습니다')
    sizes = np.bincount(lab.ravel())
    sizes[0] = 0
    hair = lab == sizes.argmax()
    # 둘러싸인 구멍 중 기준 그림과 달라진 곳(밝은 윤기)만 채웁니다. 앞머리 가닥 사이로 보이는 이마 맨살은
    # 기준 그림 그대로라 남깁니다(채우면 피부톤을 바꿨을 때 그 자리만 밝은 피부로 남음).
    holes = ndimage.binary_fill_holes(hair) & ~hair
    # 피부(붉은 기 R − B ≥ WARM)는 채우지 않습니다: Nano Banana가 새로 그린 귀 등.
    warm = (res[..., 0] - res[..., 2]) >= WARM
    hair |= holes & (np.abs(res - base).max(2) > FILL_DIFF) & ~warm
    alpha = Image.fromarray((hair * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6))
    a = np.array(alpha).astype(float) / 255
    rgba = np.dstack([res * a[..., None], a * 255]).astype(np.float32)
    small = Image.fromarray(rgba[..., :3].clip(0, 255).astype(np.uint8)).resize((512, 1024), Image.LANCZOS)
    small_a = Image.fromarray(rgba[..., 3].clip(0, 255).astype(np.uint8)).resize((512, 1024), Image.LANCZOS)
    rgb = np.array(small).astype(float)
    al = np.array(small_a).astype(float)
    out = np.zeros((1024, 512, 4), np.uint8)
    nz = al > 0
    out[..., :3][nz] = (rgb[nz] * 255 / al[nz, None]).clip(0, 255).astype(np.uint8)
    out[..., 3] = al.astype(np.uint8)
    out[out[..., 3] < 8] = 0
    return Image.fromarray(out, 'RGBA'), int(hair.sum())


if __name__ == '__main__':
    img, n = extract(sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]))
    img.save(sys.argv[5])
    print(f'{sys.argv[5]}: 머리카락 {n}px(2배 크기)')
