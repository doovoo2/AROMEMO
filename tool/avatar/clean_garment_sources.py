"""의상 원본 정리: 신발 옆 그림자·날개 지우기, 흰 배경 자국 지우기.

예전 의상 그림(Antigravity로 만든 앞모습)에는 신발 양옆·발목 옆에 윤곽선 없는 회색·갈색 단색 칠
(오려낼 때 남은 그림자)이 붙어 있습니다. 진짜 신발·바지에는 진한 윤곽선이 있고 이 칠에는 없다는 점을
이용해, 배경과 맞닿은 "윤곽선 없는 가장자리"에서 시작해 비슷한 색으로 이어진 곳을 지웁니다.
몸(민머리 마네킹) 윤곽 2px 안쪽은 건드리지 않습니다.

자동으로 모든 의상에 쓰면 부츠·흰 청키 신발·바지 옆선까지 깎이므로, 결과를 눈으로 확인한 의상만
tool/avatar/garment_source_cleanup.json 목록에 넣어 씁니다. 항목 값:
  shoes  false면 신발 그림자 지우기를 건너뜁니다(흰 자국만 지울 때). 기본 true.
  top    지우기 시작 높이(발목 기준 px, 기본 -90). 바지 옷은 밑단 아래부터만 지우도록 크게 잡습니다.
  light  이 밝기(0~255)보다 밝은 픽셀은 지우지 않습니다(흰 양말 옆선 보호). 기본 없음.
  white  [[x0, y0, x1, y1], ...] 상자 안의 거의 흰(세 채널 모두 225 이상) 픽셀을 지웁니다.
         팔과 몸통 사이 빈틈에 남은 흰 배경 띠처럼, 눈으로 확인한 자리만 적습니다.
  olive  초록 배경이 섞인 올리브색(G ≥ R − 6, G − B ≥ 14) 픽셀 처리. "erase"면 지우고(샌들 발 옆 줄),
         [r, g, b]면 그 색으로 밝기를 살려 다시 칠합니다(튀튀 아래 겹 튤). olive_box [x0, y0, x1, y1]로
         범위를 정하며, 없으면 발목 − 60 아래 전체입니다.
  pants  true면 발목 100px 위 다리 가운데의 바지 색(±45)과 가까운 픽셀은 지우지 않습니다(바지 옆선 보호).

쓰는 법(ComfyUI 동봉 파이썬):
  python -I tool/avatar/clean_garment_sources.py <원본 의상 폴더> <출력 폴더>
출력 폴더에는 모든 의상이 복사되고, 목록에 있는 것만 정리됩니다. 이어서 garment_refit_test의
"의상을 민머리 마네킹에 맞추기"를 GARMENT_SRC=<출력 폴더>로 돌립니다.
"""
import json
import os
import shutil
import sys
from collections import deque

import numpy as np
from PIL import Image

ANKLE = {'female_front': 885, 'female_back': 908, 'male_front': 878, 'male_back': 905}
HERE = os.path.dirname(os.path.abspath(__file__))


def _lum(rgb):
    return rgb[..., 0] * 0.3 + rgb[..., 1] * 0.59 + rgb[..., 2] * 0.11


def _grow(m, n):
    for _ in range(n):
        m = m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)
    return m


def clean(a, body, ankle, top=-90, light=None, pants=False):
    """a: RGBA uint8 (H,W,4), body: bool (H,W). 지울 자리(bool)를 돌려줍니다."""
    rgb = a[..., :3].astype(int)
    on = a[..., 3] > 128
    L = _lum(rgb)
    h, w = on.shape
    near = body.copy()
    for _ in range(2):
        near = near | np.roll(near, 1, 0) | np.roll(near, -1, 0) | np.roll(near, 1, 1) | np.roll(near, -1, 1)
    y0 = max(0, ankle + top)
    cand = on & ~near
    if light is not None:
        cand &= L <= light
    if pants:
        ys = ankle - 100
        xs = np.nonzero(on[ys])[0]
        runs, start, prev = [], xs[0], xs[0]
        for x in xs[1:]:
            if x != prev + 1:
                runs.append((start, prev))
                start = x
            prev = x
        runs.append((start, prev))
        for l, r in runs:
            if r - l < 15:
                continue
            c = (l + r) // 2
            color = rgb[ys - 2:ys + 3, c - 2:c + 3].reshape(-1, 3).mean(0)
            cand &= np.abs(rgb - color).max(2) > 45
    cand[:y0] = False
    rem = np.zeros_like(on)
    q = deque()
    # 씨앗: 배경과 맞닿은 후보 가운데, 안쪽 3px 안에 25 이상 더 어두운 윤곽선이 없는 픽셀
    for y in range(y0, h - 1):
        for x in range(1, w - 1):
            if not cand[y, x]:
                continue
            dark = False
            touches = False
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                if on[y - dy, x - dx]:
                    continue
                touches = True  # (dy,dx) 방향이 안쪽
                ref_y = min(max(y + dy * 4, 0), h - 1)
                ref_x = min(max(x + dx * 4, 0), w - 1)
                for k in range(3):
                    yy, xx = y + dy * k, x + dx * k
                    if 0 <= yy < h and 0 <= xx < w and on[yy, xx] and L[yy, xx] < L[ref_y, ref_x] - 25:
                        dark = True
            if touches and not dark:
                rem[y, x] = True
                q.append((y, x))
    # 비슷한 색(이웃 차이 14 이하)으로 이어진 곳까지
    while q:
        y, x = q.popleft()
        for yy, xx in ((y, x - 1), (y, x + 1), (y - 1, x), (y + 1, x)):
            if 0 <= yy < h and 0 <= xx < w and cand[yy, xx] and not rem[yy, xx]:
                if np.abs(rgb[yy, xx] - rgb[y, x]).max() <= 14:
                    rem[yy, xx] = True
                    q.append((yy, xx))
    # 테두리 찌꺼기: 지운 곳과 배경 사이에 낀 3px 이하 띠(밝은 테두리)
    for _ in range(3):
        gone = rem | ~on
        left, right = np.roll(gone, 1, 1), np.roll(gone, -1, 1)
        up, down = np.roll(gone, 1, 0), np.roll(gone, -1, 0)
        thin = cand & ~rem & ((left & right) | (up & down)) & (np.roll(rem, 1, 1) | np.roll(rem, -1, 1) | np.roll(rem, 1, 0) | np.roll(rem, -1, 0))
        if not thin.any():
            break
        rem |= thin
    # 지운 자리 둘레의 흐린 테두리(투명도 반 이하 가장자리): 남은 옷에 붙어 있지 않은 것만
    faint = (a[..., 3] > 0) & ~on & _grow(rem, 2) & ~_grow(on & ~rem, 1)
    faint[:y0] = False
    rem |= faint
    # 남은 작은 외딴 조각(지운 그림자의 윤곽선 찌꺼기): 몸 밖에서 60px 미만이고 지운 자리와 붙은 것
    left = on & ~rem & ~near
    left[:y0] = False
    seen = np.zeros_like(left)
    halo = _grow(rem, 2)
    for y, x in zip(*np.nonzero(left)):
        if seen[y, x]:
            continue
        comp = [(y, x)]
        seen[y, x] = True
        k = 0
        touches_kept = False
        while k < len(comp) and len(comp) <= 60:
            cy, cx = comp[k]
            k += 1
            for yy, xx in ((cy, cx - 1), (cy, cx + 1), (cy - 1, cx), (cy + 1, cx)):
                if not (0 <= yy < h and 0 <= xx < w):
                    continue
                if on[yy, xx] and not rem[yy, xx] and not left[yy, xx]:
                    touches_kept = True  # 몸 위의 옷(신발·바지)과 이어짐
                if left[yy, xx] and not seen[yy, xx]:
                    seen[yy, xx] = True
                    comp.append((yy, xx))
        if len(comp) < 60 and not touches_kept and any(halo[p] for p in comp):
            for p in comp:
                rem[p] = True
    return rem


def main(src, out):
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(HERE, 'garment_source_cleanup.json'), encoding='utf-8') as f:
        config = json.load(f)
    bodies = {}
    for name in sorted(os.listdir(src)):
        if not name.endswith('.png'):
            continue
        gid = name[:-4]
        if gid not in config:
            shutil.copyfile(os.path.join(src, name), os.path.join(out, name))
            continue
        view = 'back' if gid.endswith('_back') else 'front'
        mid = ('male_' if gid.startswith('masc_') else 'female_') + view
        if mid not in bodies:
            bodies[mid] = np.array(Image.open(os.path.join(HERE, 'mannequin', f'bald_{mid}.png')).convert('RGBA'))[..., 3] > 128
        a = np.array(Image.open(os.path.join(src, name)).convert('RGBA'))
        opts = dict(config[gid])
        boxes = opts.pop('white', [])
        olive = opts.pop('olive', None)
        olive_box = opts.pop('olive_box', None)
        rem = clean(a, bodies[mid], ANKLE[mid], **opts) if opts.pop('shoes', True) else np.zeros(a.shape[:2], bool)
        for x0, y0, x1, y1 in boxes:
            box = np.zeros_like(rem)
            box[y0:y1 + 1, x0:x1 + 1] = True
            rem |= box & (a[..., :3].min(2) >= 225) & (a[..., 3] > 0)
        a[rem] = 0
        if olive is not None:
            rgb = a[..., :3].astype(int)
            hit = (a[..., 3] > 0) & (rgb[..., 1] >= rgb[..., 0] - 6) & (rgb[..., 1] - rgb[..., 2] >= 14)
            box = np.zeros_like(hit)
            x0, y0, x1, y1 = olive_box or (0, ANKLE[mid] - 60, a.shape[1] - 1, a.shape[0] - 1)
            box[y0:y1 + 1, x0:x1 + 1] = True
            hit &= box
            if olive == 'erase':
                a[hit] = 0
            else:
                c = np.array(olive, float)
                scale = _lum(rgb[hit].astype(float)) / _lum(c[None, :])[0]
                a[hit, :3] = np.clip(c[None, :] * scale[:, None], 0, 255).astype(np.uint8)
            rem = rem | hit
        Image.fromarray(a).save(os.path.join(out, name))
        print(f'{gid}: {int(rem.sum())}px')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
