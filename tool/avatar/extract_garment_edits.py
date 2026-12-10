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

맨살 표시 그림(--key): 받은 그림에서 드러난 맨살만 #00FF00으로 칠해 다시 받은 것입니다(요청 묶음 skin_key/).
있으면 위 방법의 약점을 메웁니다(2026-12-10: 22장 중 약 16장에서 맨살이 딸려 오거나 천에 구멍이 남).
- 초록인 곳은 옷에서 뺍니다(예전 흰 속옷 자리를 맨살로 칠한 곳, 새 음영, 신발 입구의 발등).
- 초록이 아니고 기준 그림과 조금이라도(THRESH 초과) 달라졌으며 옷에 이어진 곳은 옷에 더합니다
  (크림 슬립·비치는 튤처럼 피부와 색이 비슷해 구멍이 났던 천).

쓰기: python -I extract_garment_edits.py <요청 폴더> <결과 파일 이름> <저장할 512×1024 PNG> [--key <맨살 표시 그림>]
"""
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

STRONG = 20
SHEER_WARM = 30  # 비치는 천으로 볼 초록 자리의 붉은 기 상한(맨살은 40 이상)
LINE = 5  # 맨살과 배경 사이 윤곽선으로 볼 거리(2배 크기 px)
SNAP = 4  # 옷 가장자리를 마네킹 윤곽까지 넓힐 최대 거리(2배 크기 px)
THRESH = 6  # 맨살 표시가 있을 때 옷에 더할 최소 차이(맨다리 재그리기 잡음 중앙값 1)
CLOSE = 2
MIN_PART = 400  # 2배 크기 픽셀 수
SPECK = 40  # 512×1024에서 버릴 작은 점 크기
FLARE_ROW = 1000  # 2배 크기에서 이 줄 아래는 마스크 밖 치마 밑단을 허용(여자 사타구니 523×2 근처)


def extract(base_path, mask_path, result_path, key_path=None):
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
    # 넓게 퍼지는 치마 밑단은 마스크 밖까지 그려지기도 합니다(2026-12-10: gst_cape·gst_lace·gst_tweed·knit).
    # 엉덩이 아래(FLARE_ROW 아래) 마스크 밖은 기준 그림이 흰 배경이라, 크게 달라졌고 옷에 이어진 픽셀은 옷으로 둡니다.
    # 머리·목은 마스크 밖을 다시 그려도(귀 추가 등) 옷이 아니므로 넣지 않습니다.
    below = np.zeros_like(edit)
    below[FLARE_ROW:] = True
    outside = (np.abs(res - base).max(2) > STRONG) & ~edit & below
    lab, _ = ndimage.label(garment | outside, structure=np.ones((3, 3)))
    hit = np.unique(lab[garment])
    garment |= outside & np.isin(lab, hit[hit > 0])
    garment = ndimage.binary_fill_holes(garment)
    allowed = edit | (below & garment)
    if key_path:
        key = np.array(Image.open(key_path).convert('RGB')).astype(int)
        if key.shape != res.shape:
            raise SystemExit(f'맨살 표시 그림 크기가 다릅니다: {key.shape[1]}×{key.shape[0]}')
        diff = np.abs(res - base).max(2)
        # 초록: 뚜렷한 #00FF00과, 경계에서 옷 색과 섞인 초록빛(G가 R·B보다 60 넘게 큼)
        green = (key[..., 1] - np.maximum(key[..., 0], key[..., 2]) > 60) & edit
        # 비치는 천 너머 맨살을 초록으로 칠한 곳(gst_lace 밑단 레이스)은 천으로 둡니다:
        # 초록 칠 전 그림에서 옷 후보 안이고, 붉은 기가 적어(R − B < SHEER_WARM) 피부가 아닌 색.
        rb = res[..., 0] - res[..., 2]
        sheer = green & garment & (rb < SHEER_WARM) & (res.min(2) < 235)
        skin = ndimage.binary_dilation(green & ~sheer, iterations=1) & edit & ~sheer
        # 배경: 받은 그림에서 캔버스 가장자리와 이어진 흰 픽셀(옷 둘레·다리 옆에 남은 흰 줄)
        white = (res.min(2) >= 235) & (res.max(2) - res.min(2) <= 12)
        lab, _ = ndimage.label(white)
        edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
        bg = np.isin(lab, edge[edge > 0])
        # 맨살을 모두 초록으로 받았으니, 초록·배경이 아니고 옷에 이어진 마스크 안 픽셀은 옷입니다.
        # 기준 그림과 같은 색이어도 넣습니다(date_bolero_slip: 슬립 한 줄기를 기준 그림의 피부색 그대로 둠).
        # 다만 맨살(초록) 바로 옆 4px 안에서 기준 그림 그대로인 픽셀은 몸 윤곽선이라 넣지 않습니다.
        contour = ndimage.binary_dilation(green & ~sheer, iterations=4) & (diff <= THRESH)
        add = allowed & ~skin & ~bg & ~contour
        lab, _ = ndimage.label(garment | add, structure=np.ones((3, 3)))
        hit = np.unique(lab[garment & ~skin & ~bg])
        garment = (garment | (add & np.isin(lab, hit[hit > 0]))) & ~skin & ~bg
        # 맨살(초록)과 배경 사이에 낀 가는 선은 다시 그린 몸 윤곽선입니다(knit·gst_lace 다리 옆).
        # 양쪽 모두 LINE px 안인 가는 선이면 뺍니다. 리본·끈처럼 맨살 위에만 놓인 것은 배경과 멀어서 남습니다.
        out_bg = bg | ~edit
        line = (ndimage.distance_transform_edt(~(green & ~sheer)) <= LINE) & (ndimage.distance_transform_edt(~out_bg) <= LINE)
        # 가는 선만 뺍니다(열림 연산으로 사라지는 폭 약 7px 미만). 어깨·소맷부리·밑단 가장자리는 두꺼워서 남습니다.
        thin = garment & ~ndimage.binary_opening(garment, structure=np.ones((3, 3)), iterations=3)
        garment &= ~(line & thin)
        # 옷 가장자리를 마네킹 윤곽까지 넓힙니다(fem_shirt_dress 어깨: Nano Banana가 윤곽보다 1~3px 안쪽에 그려
        # 마네킹 맨살이 가는 줄로 비침). 기준 그림에서는 몸이고 받은 그림에서는 배경이며, 옷에서 SNAP px 안이고
        # 맨살(초록)에서 떨어진 픽셀을 가까운 옷 색으로 채웁니다.
        bwhite = (base.min(2) >= 235) & (base.max(2) - base.min(2) <= 12)
        lab, _ = ndimage.label(bwhite)
        edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
        body = ~np.isin(lab, edge[edge > 0])
        dist = ndimage.distance_transform_edt(~garment)
        # 색은 가장자리(흰 배경과 섞인 밝은 테두리)가 아니라 3px 안쪽 옷에서 가져옵니다.
        inner = ndimage.binary_erosion(garment, iterations=3)
        _, (iy, ix) = ndimage.distance_transform_edt(~inner, return_indices=True)
        far_skin = ndimage.distance_transform_edt(~(green & ~sheer)) > SNAP
        snap = body & bg & edit & (dist <= SNAP) & far_skin
        res = res.copy()
        res[snap] = res[iy[snap], ix[snap]]
        garment |= snap
        print(f'  초록 {int(green.sum())}px, 비치는 천으로 둔 초록 {int(sheer.sum())}px, 배경 뺌 {int((bg & allowed).sum())}px')
    lab, n = ndimage.label(garment)
    sizes = np.bincount(lab.ravel())
    keep = sizes >= MIN_PART
    keep[0] = False
    garment = keep[lab] & allowed
    # 테두리 1px 부드럽게(알파)
    alpha = Image.fromarray((garment * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6))
    a = np.array(alpha).astype(float) / 255
    a[~allowed] = 0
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


def main(req_dir, result_name, out_path, key_path=None):
    import glob
    import os
    base = glob.glob(os.path.join(req_dir, 'base_*_2x.png'))
    mask = glob.glob(os.path.join(req_dir, 'mask_garment_*_2x.png'))
    if len(base) != 1 or len(mask) != 1:
        raise SystemExit(f'base/mask를 하나씩 찾지 못했습니다: {base} {mask}')
    img, n = extract(base[0], mask[0], os.path.join(req_dir, result_name), key_path)
    img.save(out_path)
    print(f'{out_path}: 옷 {n}px(2배 크기)')


if __name__ == '__main__':
    args = sys.argv[1:]
    key = None
    if '--key' in args:
        i = args.index('--key')
        key = args[i + 1]
        del args[i:i + 2]
    main(args[0], args[1], args[2], key)
