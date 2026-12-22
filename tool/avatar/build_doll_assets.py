"""종이인형 아바타 그림을 앱 에셋(assets/avatars/doll)과 목록 코드(lib/data/paper_doll_manifest.dart)로 만듭니다.

입력(모두 검사기를 통과한 결과물):
  tool/avatar/mannequin/base_<tone>_<gender>_<view>.png   피부톤 베이스
  <garments>/garments/<id>_<view>.png                    맞춘 의상
  <garments>/wc/<id>_<view>_top|bottom.png               색 바꾸기 레이어
  <garments>/hide/<id>_<view>.png                        발 가림 마스크
  <garments>/tint_report.json                            원피스·무늬 판정
  <hairs>/<female|male>/hairs/<id>_<part>[_mask].png      헤어 최종본

출력은 모두 손실 없는 WebP입니다(화질 그대로, PNG의 약 58%).
아무것도 없는 레이어(원피스의 하의 등)는 만들지 않고, 목록에 없다고 적습니다.
원본보다 새로운 WebP가 이미 있으면 다시 굽지 않습니다(전부 새로 구우면 10분 남짓).

실행(ComfyUI에 들어 있는 Python의 Pillow 사용):
  D:/ComfyUI_windows_portable/python_embeded/python.exe -I tool/avatar/build_doll_assets.py \
      D:/ComfyUI_dl/garment_all D:/ComfyUI_dl/hair/fit_all/final
"""

import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'avatars', 'doll')
DART = os.path.join(ROOT, 'lib', 'data', 'paper_doll_manifest.dart')
TONES = ['asian', 'western', 'black']
VIEWS = ['front', 'back']
HAIR_PARTS = ['front_over', 'front_behind', 'back']

# 앞뒤 색이 다르게 그려진 옷(2026-12-10 눈으로 확인): 뒷모습의 이 부분을 앞모습의 평균 색으로 물들입니다.
# 2026-12-11: Nano Banana로 뒷모습을 다시 그린 22벌은 앞뒤 색이 맞아(평균 차이 6 이하) ath_tennis,
# date_burgundy_tweed, gst_lace를 뺐습니다(NANO_BANANA_GUIDE.md 다시 그리기 목록).
UNIFY = {
    'ath_golf_mini': ['bottom'], 'blazer': ['top', 'bottom'], 'boy_denim_knee': ['bottom'],
    'masc_shirt': ['bottom'], 'masc_varsity': ['bottom'], 'masc_trench': ['bottom'], 'off_silk': ['top'],
}


def front_mean(garments_dir, gid, part):
    """앞모습 의상에서 색 바꾸기 레이어(part)가 덮는 픽셀의 평균 색(0xFFRRGGBB)."""
    t = Image.open(os.path.join(garments_dir, 'wc', f'{gid}_front_{part}.png')).convert('RGBA').getchannel('A').tobytes()
    g = Image.open(os.path.join(garments_dir, 'garments', f'{gid}_front.png')).convert('RGBA').tobytes()
    s, n = [0, 0, 0], 0
    for i, a in enumerate(t):
        if a > 200 and g[i * 4 + 3] > 200:
            for c in range(3):
                s[c] += g[i * 4 + c]
            n += 1
    if n <= 500 and part == 'bottom':
        return front_mean(garments_dir, gid, 'top')  # 앞모습이 원피스(한 벌)로 판정된 경우
    assert n > 500, (gid, part)
    r, gg, b = (round(v / n) for v in s)
    return 0xFF000000 | (r << 16) | (gg << 8) | b

# 예전 그림을 눈으로 보고 정한 기본 헤어(2026-12-10). 자동 비교(IoU)보다 우선합니다.
HAIR_OVERRIDES = {
    'ath_hoodie': 'hush_medium', 'ath_jogger': 'hush_medium', 'ath_pilates': 'high_bun',
    'ath_tennis': 'high_ponytail', 'ath_zipup': 'high_ponytail', 'ballet': 'high_bun',
    'blazer': 'low_bun', 'boy_cargo': 'short_straight', 'boy_varsity': 'leaf_short',
    'denim': 'long_scurl', 'fem_floral': 'long_scurl', 'gst_cape': 'french_bob',
    'gst_lace': 'long_scurl', 'gst_navy': 'half_up', 'gst_satin': 'low_bun',
    'gst_tweed': 'long_scurl', 'knit': 'layered_ccurl', 'lavender': 'half_up',
    'masc_cargo': 'dandy_short', 'masc_shirt': 'dandy_short', 'masc_trench': 'dandy_short',
    'masc_varsity': 'dandy_short', 'off_silk': 'long_straight', 'off_trench': 'layered_ccurl',
    'off_tweed': 'long_scurl', 'off_vest': 'low_bun', 'rose': 'long_scurl',
}


def save(src, dst):
    """src PNG를 dst WebP로. 파일이 없거나(짧은 머리의 front_behind) 완전히 투명하면 만들지 않고 False."""
    if not os.path.exists(src):
        return False
    im = Image.open(src).convert('RGBA')
    if im.getchannel('A').getbbox() is None:
        return False
    if os.path.exists(dst) and os.path.getmtime(dst) >= os.path.getmtime(src):
        return True  # 이미 만든 것(원본이 그대로면 다시 굽지 않음)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    # 의상 그림은 눈에 안 띄는 만큼만 줄여 저장(2026-12-22, 22MB → 8.5MB). 투명도는 그대로 두고,
    # 가리는 모양(_hide)과 베이스·머리는 무손실.
    if 'garments' in os.path.normpath(dst).split(os.sep) and not dst.endswith('_hide.webp'):
        im.save(dst, 'WEBP', quality=90, alpha_quality=100, method=6, exact=False)
    else:
        im.save(dst, 'WEBP', lossless=True, quality=100, method=6, exact=False)
    return True


def alpha(path):
    """알파 > 128인 곳을 128×256 칸으로 줄인 참·거짓 목록(모양 비교용)."""
    a = Image.open(path).convert('RGBA').getchannel('A').resize((128, 256))
    return [v > 128 for v in a.tobytes()]


def main():
    garments_dir, hairs_dir = sys.argv[1], sys.argv[2]
    # 1) 베이스
    for tone in TONES:
        for g in ['female', 'male']:
            for v in VIEWS:
                src = os.path.join(ROOT, 'tool', 'avatar', 'mannequin', f'base_{tone}_{g}_{v}.png')
                assert save(src, os.path.join(OUT, 'bases', f'{tone}_{g}_{v}.webp')), src

    # 2) 의상
    report = json.load(open(os.path.join(garments_dir, 'tint_report.json'), encoding='utf-8'))
    ids = sorted({f[: -len('_front.png')] for f in os.listdir(os.path.join(garments_dir, 'garments'))
                  if f.endswith('_front.png')})
    garments = {}
    for gid in ids:
        entry = {'male': gid.startswith('masc_')}
        for v in VIEWS:
            base = os.path.join(OUT, 'garments', f'{gid}_{v}')
            assert save(os.path.join(garments_dir, 'garments', f'{gid}_{v}.png'), base + '.webp')
            r = report[f'{gid}_{v}']
            entry[v] = {
                'top': save(os.path.join(garments_dir, 'wc', f'{gid}_{v}_top.png'), base + '_top.webp'),
                'bottom': save(os.path.join(garments_dir, 'wc', f'{gid}_{v}_bottom.png'), base + '_bottom.webp'),
                'hide': save(os.path.join(garments_dir, 'hide', f'{gid}_{v}.png'), base + '_hide.webp'),
                'onePiece': r['onePiece'],
                'fixedTop': r['fixedTop'],
                'fixedBottom': r['fixedBottom'],
                'unifyTop': front_mean(garments_dir, gid, 'top') if v == 'back' and 'top' in UNIFY.get(gid, []) else None,
                'unifyBottom': front_mean(garments_dir, gid, 'bottom') if v == 'back' and 'bottom' in UNIFY.get(gid, []) else None,
            }
        garments[gid] = entry

    # 3) 헤어(남녀 따로 맞춘 세트)
    hairs = {}
    for g in ['female', 'male']:
        src_dir = os.path.join(hairs_dir, g, 'hairs')
        hids = sorted({f[: -len('_back.png')] for f in os.listdir(src_dir) if f.endswith('_back.png')})
        for hid in hids:
            for part in HAIR_PARTS:
                for suffix in ['', '_mask']:
                    name = f'{hid}_{part}{suffix}'
                    ok = save(os.path.join(src_dir, name + '.png'), os.path.join(OUT, 'hairs', g, name + '.webp'))
                    assert ok or part == 'front_behind', name
        hairs[g] = hids

    # 4) 의상별 기본 헤어: 예전 전체 그림의 머리 모양(assets/avatars/wc/<id>_front_hair.png)과
    #    가장 많이 겹치는(IoU) 새 헤어. 예전 머리 그림이 없는 의상은 앱 코드의 기본값을 씁니다.
    hair_shapes = {}
    for g in ['female', 'male']:
        src_dir = os.path.join(hairs_dir, g, 'hairs')
        for hid in hairs[g]:
            over = alpha(os.path.join(src_dir, f'{hid}_front_over.png'))
            behind_path = os.path.join(src_dir, f'{hid}_front_behind.png')
            behind = alpha(behind_path) if os.path.exists(behind_path) else [False] * len(over)
            hair_shapes[(g, hid)] = [a or b for a, b in zip(over, behind)]
    default_hairs = {}
    for gid, e in garments.items():
        if gid in HAIR_OVERRIDES:
            default_hairs[gid] = HAIR_OVERRIDES[gid]
            continue
        old = os.path.join(ROOT, 'assets', 'avatars', 'wc', f'{gid}_front_hair.png')
        if not os.path.exists(old):
            continue
        shape = alpha(old)
        g = 'male' if e['male'] else 'female'

        def iou(hid):
            other = hair_shapes[(g, hid)]
            inter = sum(1 for a, b in zip(shape, other) if a and b)
            union = sum(1 for a, b in zip(shape, other) if a or b)
            return inter / union if union else 0

        best = max(hairs[g], key=iou)
        chosen = HAIR_OVERRIDES.get(gid, best)
        assert chosen in hairs[g], chosen
        default_hairs[gid] = chosen
        if chosen != best:
            print(f'  {gid}: {chosen} (자동 비교는 {best})')

    # 5) 목록 코드
    lines = [
        '// tool/avatar/build_doll_assets.py가 만든 파일입니다. 직접 고치지 마세요.',
        '',
        '/// 종이인형 의상 한 장(앞 또는 뒤)에 딸린 레이어가 있는지와 색 바꾸기 판정.',
        'class DollGarmentView {',
        '  const DollGarmentView({',
        '    required this.top,',
        '    required this.bottom,',
        '    required this.hide,',
        '    required this.onePiece,',
        '    required this.fixedTop,',
        '    required this.fixedBottom,',
        '    this.unifyTop,',
        '    this.unifyBottom,',
        '  });',
        '',
        '  /// 상의(원피스면 옷 전체) 색 바꾸기 레이어가 있는지.',
        '  final bool top;',
        '',
        '  /// 하의 색 바꾸기 레이어가 있는지.',
        '  final bool bottom;',
        '',
        '  /// 신발 옆으로 나온 베이스 발을 가리는 마스크가 있는지.',
        '  final bool hide;',
        '  final bool onePiece;',
        '',
        '  /// 여러 색 무늬라 색을 바꾸지 않는지.',
        '  final bool fixedTop;',
        '  final bool fixedBottom;',
        '',
        '  /// 앞뒤 색이 다르게 그려진 옷: 이 면(뒷모습)을 앞모습 평균 색(ARGB)으로 물들입니다.',
        '  final int? unifyTop;',
        '  final int? unifyBottom;',
        '}',
        '',
        'class DollGarment {',
        '  const DollGarment({required this.male, required this.front, required this.back});',
        '  final bool male;',
        '  final DollGarmentView front;',
        '  final DollGarmentView back;',
        '}',
        '',
        'const dollGarments = <String, DollGarment>{',
    ]

    def b(x):
        return 'true' if x else 'false'

    def view(e):
        return (f"DollGarmentView(top: {b(e['top'])}, bottom: {b(e['bottom'])}, hide: {b(e['hide'])}, "
                f"onePiece: {b(e['onePiece'])}, fixedTop: {b(e['fixedTop'])}, fixedBottom: {b(e['fixedBottom'])}"
                + (f", unifyTop: 0x{e['unifyTop']:08X}" if e['unifyTop'] else '')
                + (f", unifyBottom: 0x{e['unifyBottom']:08X}" if e['unifyBottom'] else '') + ')')

    for gid, e in garments.items():
        lines.append(f"  '{gid}': DollGarment(")
        lines.append(f"    male: {b(e['male'])},")
        lines.append(f"    front: {view(e['front'])},")
        lines.append(f"    back: {view(e['back'])},")
        lines.append('  ),')
    lines.append('};')
    lines.append('')
    lines.append('/// 의상별 기본 헤어(예전 그림의 머리 모양과 가장 비슷한 것).')
    lines.append('const dollDefaultHairs = <String, String>{')
    lines += [f"  '{k}': '{v}'," for k, v in sorted(default_hairs.items())]
    lines.append('};')
    lines.append('')
    for g in ['female', 'male']:
        lines.append(f'const dollHairs{g.capitalize()} = <String>[')
        lines += [f"  '{h}'," for h in hairs[g]]
        lines.append('];')
        lines.append('')
    with open(DART, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines))

    total = sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(OUT) for f in fs)
    print(f'garments {len(garments)}, hairs female {len(hairs["female"])} male {len(hairs["male"])}, '
          f'{total / 1024 / 1024:.1f} MB')


if __name__ == '__main__':
    main()
