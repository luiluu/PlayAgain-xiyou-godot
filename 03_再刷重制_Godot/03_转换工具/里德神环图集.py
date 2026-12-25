#!/usr/bin/env python3
"""轮回者·里德「六道神环」定稿素材 → 游戏读的图集（T925）。

定稿是战斗一套、地图四向各一套，每套二十几张同画布的大透明图；直接用会有一百多张贴图、每帧叠十几层整画布。
这里把每张图裁到有像素的范围、拼进一张图集，画的时候按原画布位置摆回去，像素不改。

  uv run --with pillow python 里德神环图集.py <定稿目录>          重新生成 content/tianqi/reid_halo/
  uv run --with pillow python 里德神环图集.py <定稿目录> --check  只核对：图集还原出来的每一张和定稿逐像素相同

定稿目录＝设计仓「角色美术重制/轮回者里德/六道神环/定稿」。
"""
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent / '01_Godot工程/content/tianqi/reid_halo'
REALMS = ['ren', 'chu', 'gui', 'xiu', 'di', 'tian']  # 同 XTianqiReid 的 0～5
WIDTH = 1024
# 轮回·一～三也用「天」，和当前道是天道时那枚一模一样，右下角加层数角标区分
DIGITS = {1: ('..##.', '.###.', '..##.', '..##.', '..##.', '..##.', '.####'),
          2: ('####.', '...##', '...##', '.###.', '##...', '##...', '#####'),
          3: ('####.', '...##', '...##', '.###.', '...##', '...##', '####.')}
GAP = 2


def names():
    out = ['ring_empty', 'ring_glow_add']
    for r in REALMS:
        out += [f'arc_tint_{r}', f'pointer_{r}', f'orb_{r}_dim', f'orb_{r}_lit']
    return out


def views(src):
    lay = json.loads((src / 'ring_layout.json').read_text())
    return [('battle', src / 'battle', lay['battle'])] + [(k, src / 'map' / k, lay['map'][k]) for k in ('front', 'back', 'left', 'right')]


def build(src):
    pieces, meta = [], {}
    for key, folder, spec in views(src):
        meta[key] = {
            'foot': spec['foot_anchor_2x'], 'center': spec['ring_center_2x'], 'size': spec['ring_size_2x'],
            'front': spec['z_order'] == 'in_front_of_character',
            'angles': [spec['beads'][r]['pointer_angle_cw_deg'] for r in REALMS],
            'beads': [spec['beads'][r]['center_2x'] for r in REALMS], 'parts': {}}
        for n in names():
            img = Image.open(folder / f'{n}.png').convert('RGBA')
            box = img.getchannel('A').getbbox()
            pieces.append((key, n, img.crop(box), box))
    pieces.sort(key=lambda p: (-p[2].height, p[0], p[1]))
    x = y = GAP
    row = 0
    spots = []
    for p in pieces:
        w, h = p[2].size
        if x + w + GAP > WIDTH:
            x, y, row = GAP, y + row + GAP, 0
        spots.append((x, y))
        x += w + GAP
        row = max(row, h)
    atlas = Image.new('RGBA', (WIDTH, y + row + GAP))
    for (key, n, img, box), at in zip(pieces, spots):
        atlas.paste(img, at)
        meta[key]['parts'][n] = [*at, *img.size, box[0], box[1]]
    return atlas, meta


def layer_icon(src, n):
    img = Image.open(src / 'icons/icon_realm_tian.png').convert('RGBA')
    x0, y0, w, h = 17, 13, 15, 19
    for y in range(h):
        for x in range(w):
            if (x in (0, w - 1)) and (y in (0, h - 1)):
                continue
            edge = x in (0, w - 1) or y in (0, h - 1)
            img.putpixel((x0 + x, y0 + y), (30, 18, 6, 255) if edge else (255, 214, 92, 255))
    for y, row in enumerate(DIGITS[n]):
        for x, c in enumerate(row):
            if c == '#':
                for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):  # 放大 2 倍：状态栏里图标只画约 18 像素
                    img.putpixel((x0 + 3 + x * 2 + dx, y0 + 2 + y * 2 + dy), (40, 20, 0, 255))
    return img


def check(src):
    atlas = Image.open(OUT / 'halo_atlas.png').convert('RGBA')
    meta = json.loads((OUT / 'halo.json').read_text())['views']
    bad = n = 0
    for key, folder, _spec in views(src):
        for name in names():
            want = Image.open(folder / f'{name}.png').convert('RGBA')
            x, y, w, h, cx, cy = meta[key]['parts'][name]
            got = Image.new('RGBA', want.size)
            got.paste(atlas.crop((x, y, x + w, y + h)), (cx, cy))
            n += 1
            # 全透明像素的颜色值不算
            diff = [(a, b) for a, b in zip(want.get_flattened_data(), got.get_flattened_data()) if a != b and (a[3] or b[3])]
            if diff:
                bad += 1
                print('不同', key, name, len(diff))
    for r in REALMS:
        n += 1
        if (src / f'icons/icon_realm_{r}.png').read_bytes() != (OUT / f'icons/icon_realm_{r}.png').read_bytes():
            bad += 1
            print('不同 图标', r)
    print(f'核对 {n} 张，不同 {bad} 张，图集 {atlas.size[0]}×{atlas.size[1]}')
    return 1 if bad else 0


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    src = Path(sys.argv[1])
    if '--check' not in sys.argv:
        atlas, meta = build(src)
        (OUT / 'icons').mkdir(parents=True, exist_ok=True)
        atlas.save(OUT / 'halo_atlas.png', optimize=True)
        (OUT / 'halo.json').write_text(json.dumps({'realms': REALMS, 'density': 2, 'views': meta}, ensure_ascii=False, separators=(',', ':')) + '\n')
        for r in REALMS:
            shutil.copyfile(src / f'icons/icon_realm_{r}.png', OUT / f'icons/icon_realm_{r}.png')
        for k in DIGITS:
            layer_icon(src, k).save(OUT / f'icons/icon_layer_{k}.png')
    sys.exit(check(src))


if __name__ == '__main__':
    main()
