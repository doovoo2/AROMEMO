"""Nano Banana 마스크 편집 결과에서 옷 레이어만 꺼냅니다(NANO_BANANA_GUIDE.md §5).

마스크 편집은 마스크 밖과, 마스크 안에서도 옷이 아닌 맨살을 기준 그림(base) 거의 그대로 둡니다.
그래서 기준 그림과 크게 달라진 픽셀과 그것이 둘러싼 안쪽이 옷입니다.

1. 마스크 안에서 기준 그림과 채널 차이가 STRONG을 넘는 픽셀(옷의 잉크 외곽선과 천)을 잡습니다.
   - 색으로 옷과 맨살 그림자를 가르면 비치는 시폰처럼 피부색이 섞인 천에 구멍이 납니다(2026-12-10 시험).
   - 그래서 외곽선 안쪽을 채우는 방식으로 나눕니다.
   - 밑단 아래 맨살에 드리운 옅은 그림자 띠는 뺍니다. 기준 피부를 같은 색조로 조금 어둡게 한 픽셀입니다
     (빨강이 가장 덜 어두워짐, 채널 비율 0.70~1.0, 밝기 비율 0.78 이상). 진한 잉크 외곽선은 밝기 비율이 낮아 남습니다.
     천 안쪽의 같은 색 픽셀은 2단계에서 다시 채워집니다.
2. 외곽선의 작은 끊김을 CLOSE번 닫고, 둘러싸인 안쪽(크림색 천처럼 피부와 비슷한 곳)을 채웁니다.
3. 작은 조각(MIN_PART 미만)은 버립니다.
4. 결과 그림의 픽셀을 옷 레이어로 쓰고, 2배 크기를 512×1024로 줄입니다(알파 곱한 뒤 줄여 테두리 번짐 방지).
   줄인 뒤 거의 투명한 테두리와 작은 점은 지웁니다.

쓰기: python -I extract_garment_edits.py <요청 폴더> <결과 파일 이름> <저장할 512×1024 PNG>
"""
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

STRONG = 20
CLOSE = 2
MIN_PART = 400  # 2배 크기 픽셀 수
SPECK = 40  # 512×1024에서 버릴 작은 점 크기


def extract(base_path, mask_path, result_path):
    base = np.array(Image.open(base_path).convert('RGB')).astype(int)
    edit = np.array(Image.open(mask_path).convert('L')) >= 128
    res_img = Image.open(result_path).convert('RGB')
    if res_img.size != (base.shape[1], base.shape[0]):
        raise SystemExit(f'크기가 다릅니다: 결과 {res_img.size}, 기준 {base.shape[1]}×{base.shape[0]}')
    res = np.array(res_img).astype(int)
    strong = (np.abs(res - base).max(2) > STRONG) & edit
    ratio = (res + 1) / (base + 1)
    lum = lambda c: c[..., 0] * 0.3 + c[..., 1] * 0.59 + c[..., 2] * 0.11
    shade = (
        (ratio.min(2) >= 0.70)
        & (ratio.max(2) <= 1.0)
        & (ratio[..., 0] >= ratio.max(2) - 1e-6)
        & (ratio.max(2) - ratio.min(2) <= 0.16)
        & ((lum(res) + 1) / (lum(base) + 1) >= 0.78)
    )
    strong &= ~shade
    closed = ndimage.binary_closing(strong, iterations=CLOSE) | strong
    garment = ndimage.binary_fill_holes(closed) & edit
    lab, n = ndimage.label(garment)
    sizes = np.bincount(lab.ravel())
    keep = sizes >= MIN_PART
    keep[0] = False
    garment = keep[lab]
    # 테두리 1px 부드럽게(알파)
    alpha = Image.fromarray((garment * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6))
    a = np.array(alpha).astype(float) / 255
    a[~edit] = 0
    rgba = np.dstack([res * a[..., None], a * 255]).astype(np.float32)
    small = Image.fromarray(rgba[..., :3].clip(0, 255).astype(np.uint8)).resize((512, 1024), Image.LANCZOS)
    small_a = Image.fromarray(rgba[..., 3].clip(0, 255).astype(np.uint8)).resize((512, 1024), Image.LANCZOS)
    rgb = np.array(small).astype(float)
    al = np.array(small_a).astype(float)
    out = np.zeros((1024, 512, 4), np.uint8)
    nz = al > 0
    out[..., :3][nz] = (rgb[nz] * 255 / al[nz, None]).clip(0, 255).astype(np.uint8)
    out[..., 3] = al.astype(np.uint8)
    # 줄이면서 생긴 거의 투명한 테두리(알파 8 미만)와 따로 떨어진 작은 점(SPECK px 미만)을 지웁니다.
    out[out[..., 3] < 8] = 0
    lab, _ = ndimage.label(out[..., 3] > 0)
    sizes = np.bincount(lab.ravel())
    out[(sizes < SPECK)[lab] & (lab > 0)] = 0
    return Image.fromarray(out, 'RGBA'), int(garment.sum())


def main(req_dir, result_name, out_path):
    import glob
    import os
    base = glob.glob(os.path.join(req_dir, 'base_*_2x.png'))
    mask = glob.glob(os.path.join(req_dir, 'mask_garment_*_2x.png'))
    if len(base) != 1 or len(mask) != 1:
        raise SystemExit(f'base/mask를 하나씩 찾지 못했습니다: {base} {mask}')
    img, n = extract(base[0], mask[0], os.path.join(req_dir, result_name))
    img.save(out_path)
    print(f'{out_path}: 옷 {n}px(2배 크기)')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3])
