#!/usr/bin/env python3
"""天启篇四骑士已定稿美术（新美术/Tianqi*_v1）→ 游戏读的成品图 content/tianqi/horsemen/。

只处理 Kyo 已确认定稿的素材（待看稿不导出）：
- 战争骑士·莉co（T11 v3 粉紫洛丽塔定稿，1024×1024 绿底）→ Tianqi_Horsemen_War.png（512×472，2×图，引擎 scale=0.5）
- 饥荒骑士·小镇做题家三阶（T10 v4 悟道定稿，1024×1024 品红底）→ 4 层同画布原位拆件（512×472，2×图，引擎 scale=0.5）：
  - Tianqi_Horsemen_Famine.png（本体）
  - Tianqi_Horsemen_Famine_sword.png（右侧倒悬铜钱剑）
  - Tianqi_Horsemen_Famine_dagger.png（左上铜钱匕）
  - Tianqi_Horsemen_Famine_book.png（左侧展开金书）
- 瘟疫骑士·混子「盾之真身」（T16 盾之真身概念 v2 定稿、独立透明特效层 v1，1024×1024 透明）→
  Tianqi_Horsemen_Plague_shield.png（512×512 透明）

只依赖 Python 标准库与 ffmpeg（与 天启七印美术导出.py 一致）。重跑覆盖同名文件。
用法：python3 天启四骑士美术导出.py [--src 新美术目录]
"""
import argparse
from collections import deque
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)  # 03_再刷重制_Godot
DEFAULT_SRC = os.path.join(
    os.path.expanduser("~"), "Documents", "再刷项目资料库",
    "03_再刷重制_Godot", "02_内容与素材", "新美术"
)
OUT = os.path.join(ROOT, "01_Godot工程", "content", "tianqi", "horsemen")

# 基线裁切高度（1024 画布裁至 1024×944，缩一半为 512×472；莉co 靴底 y942 贴底，饥荒三阶靴底 y887 留 14 逻辑像素悬浮感）
BASELINE = 944
OUT_W = 512
OUT_H = BASELINE // 2  # 472


def read_rgba(path):
    if not os.path.isfile(path):
        sys.exit("缺源文件：" + path)
    # 先用 ffprobe 读尺寸
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0",
         "-show_entries", "stream=width,height", "-of", "csv=p=0:s=x", path],
        capture_output=True, text=True, check=True
    )
    w, h = map(int, probe.stdout.strip().split("x"))
    raw = subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-i", path, "-f", "rawvideo", "-pix_fmt", "rgba", "-"],
        capture_output=True, check=True
    ).stdout
    if len(raw) != w * h * 4:
        sys.exit(f"解码字节数不符：{path} ({len(raw)} vs {w*h*4})")
    return w, h, bytearray(raw)


def write_scaled_png(buf, w, h, crop_h, dst_w, dst_h, dst_path):
    """写裁剪＋预乘透明 lanczos 缩放后的 PNG（边缘不发黑、不留杂边）。"""
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    # 裁剪到 crop_h（顶部 0..crop_h）
    cropped = bytes(buf[:w * crop_h * 4])
    vf = (
        f"format=rgba,premultiply=inplace=1,"
        f"scale={dst_w}:{dst_h}:flags=lanczos,"
        f"unpremultiply=inplace=1,format=rgba"
    )
    subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-y",
         "-f", "rawvideo", "-pix_fmt", "rgba", "-s", f"{w}x{crop_h}", "-i", "-",
         "-vf", vf, "-frames:v", "1", dst_path],
        input=cropped, check=True
    )


def chroma_key(buf, w, h, mode):
    """纯绿 / 纯品红确定性抠底＋边缘软过渡＋反解前景去色溢。"""
    # 采样四角颜色作精确背景参考
    corners = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
    bg_r = sum(buf[(y * w + x) * 4] for x, y in corners) / 4.0
    bg_g = sum(buf[(y * w + x) * 4 + 1] for x, y in corners) / 4.0
    bg_b = sum(buf[(y * w + x) * 4 + 2] for x, y in corners) / 4.0

    n = w * h
    hard_bg = bytearray(n)
    excess = [0.0] * n

    if mode == "green":
        for i in range(n):
            p = i * 4
            r, g, b = buf[p], buf[p + 1], buf[p + 2]
            ex = g - (r if r > b else b)
            excess[i] = ex
            if ex >= 95 and g >= 130:
                hard_bg[i] = 1
    elif mode == "magenta":
        for i in range(n):
            p = i * 4
            r, g, b = buf[p], buf[p + 1], buf[p + 2]
            m = r if r < b else b
            ex = m - g
            excess[i] = ex
            if ex >= 95 and m >= 130:
                hard_bg[i] = 1
    else:
        raise ValueError(mode)

    # 膨胀 2 像素求紧邻背景的边缘过渡带（只对背景邻接边做软 alpha 与去溢，保护主体内部颜色）
    near_bg = bytearray(hard_bg)
    for _ in range(2):
        nxt = bytearray(near_bg)
        for y in range(h):
            row = y * w
            for x in range(w):
                idx = row + x
                if near_bg[idx]:
                    continue
                if ((x > 0 and near_bg[idx - 1]) or
                    (x + 1 < w and near_bg[idx + 1]) or
                    (y > 0 and near_bg[idx - w]) or
                    (y + 1 < h and near_bg[idx + w])):
                    nxt[idx] = 1
        near_bg = nxt

    out = bytearray(buf)
    lo, hi = 14.0, 125.0
    span = hi - lo

    for i in range(n):
        p = i * 4
        if hard_bg[i]:
            out[p] = 0
            out[p + 1] = 0
            out[p + 2] = 0
            out[p + 3] = 0
            continue
        if not near_bg[i]:
            out[p + 3] = 255
            continue
        ex = excess[i]
        r, g, b = float(buf[p]), float(buf[p + 1]), float(buf[p + 2])
        if ex <= lo:
            a = 1.0
        else:
            a = max(0.0, min(1.0, 1.0 - (ex - lo) / span))
        if a <= 0.02:
            out[p] = 0
            out[p + 1] = 0
            out[p + 2] = 0
            out[p + 3] = 0
            continue
        # 反解前景原色：C = a*F + (1-a)*B => F = (C - (1-a)*B) / a
        if a < 0.999:
            inv_a = 1.0 / a
            om = 1.0 - a
            r = max(0.0, min(255.0, (r - om * bg_r) * inv_a))
            g = max(0.0, min(255.0, (g - om * bg_g) * inv_a))
            b = max(0.0, min(255.0, (b - om * bg_b) * inv_a))
        # 二次去色溢（压掉残留绿边 / 品红边）
        if mode == "green":
            cap = max(r, b)
            if g > cap:
                g = cap
        else:
            # 品红溢色：把 r/b 同步超出的品红量拉回，保留偏暖或偏冷的固有色调
            excess_m = min(r, b) - g
            if excess_m > 0.0:
                r = max(0.0, r - excess_m)
                b = max(0.0, b - excess_m)
        out[p] = int(round(r))
        out[p + 1] = int(round(g))
        out[p + 2] = int(round(b))
        out[p + 3] = int(round(a * 255.0))
    return out


def connected_components(buf, w, h, min_pixels=50):
    """8 邻域连通域，返回 [(pixels_list, bbox=(minx,miny,maxx,maxy))] 按像素数降序。"""
    n = w * h
    vis = bytearray(n)
    comps = []
    for idx in range(n):
        if vis[idx] or buf[idx * 4 + 3] == 0:
            continue
        vis[idx] = 1
        q = deque([idx])
        pixels = []
        minx, maxx, miny, maxy = w, -1, h, -1
        while q:
            cur = q.popleft()
            pixels.append(cur)
            x = cur % w
            y = cur // w
            if x < minx:
                minx = x
            if x > maxx:
                maxx = x
            if y < miny:
                miny = y
            if y > maxy:
                maxy = y
            for dy in (-1, 0, 1):
                ny = y + dy
                if ny < 0 or ny >= h:
                    continue
                row = ny * w
                for dx in (-1, 0, 1):
                    if dx == 0 and dy == 0:
                        continue
                    nx = x + dx
                    if 0 <= nx < w:
                        ni = row + nx
                        if not vis[ni] and buf[ni * 4 + 3] > 0:
                            vis[ni] = 1
                            q.append(ni)
        if len(pixels) >= min_pixels:
            comps.append((pixels, (minx, miny, maxx, maxy)))
    comps.sort(key=lambda c: len(c[0]), reverse=True)
    return comps


def extract_layer(buf, w, h, pixels):
    layer = bytearray(w * h * 4)
    for idx in pixels:
        p = idx * 4
        layer[p:p + 4] = buf[p:p + 4]
    return layer


def export_war(src_root):
    src = os.path.join(src_root, "TianqiWar_v1", "source", "T11_war_knight_battle_v3_1024.png")
    w, h, raw = read_rgba(src)
    keyed = chroma_key(raw, w, h, "green")
    comps = connected_components(keyed, w, h, min_pixels=100)
    if len(comps) != 1:
        sys.exit(f"莉co 预期 1 个主连通域，实得 {len(comps)}：{[len(c[0]) for c in comps]}")
    clean = extract_layer(keyed, w, h, comps[0][0])
    dst = os.path.join(OUT, "Tianqi_Horsemen_War.png")
    write_scaled_png(clean, w, h, BASELINE, OUT_W, OUT_H, dst)
    print(f"[War]    {dst} ({OUT_W}x{OUT_H}, src bbox={comps[0][1]})")


def export_famine(src_root):
    src = os.path.join(src_root, "TianqiFamine_v1", "source", "T10_famine_stage3_boss_v4_1024.png")
    w, h, raw = read_rgba(src)
    keyed = chroma_key(raw, w, h, "magenta")
    comps = connected_components(keyed, w, h, min_pixels=100)
    if len(comps) != 4:
        sys.exit(f"饥荒三阶预期 4 个连通域（本体＋剑＋匕＋书），实得 {len(comps)}：{[c[1] for c in comps]}")
    named = {}
    for pixels, bbox in comps:
        cx = (bbox[0] + bbox[2]) / 2.0
        cy = (bbox[1] + bbox[3]) / 2.0
        if len(pixels) == len(comps[0][0]):
            key = "body"
        elif cx > 700:
            key = "sword"
        elif cy < 420:
            key = "dagger"
        else:
            key = "book"
        if key in named:
            sys.exit(f"饥荒三阶部件重名：{key} bbox={bbox}")
        named[key] = (pixels, bbox)
    for key, suffix in [("body", ""), ("sword", "_sword"), ("dagger", "_dagger"), ("book", "_book")]:
        pixels, bbox = named[key]
        layer = extract_layer(keyed, w, h, pixels)
        dst = os.path.join(OUT, f"Tianqi_Horsemen_Famine{suffix}.png")
        write_scaled_png(layer, w, h, BASELINE, OUT_W, OUT_H, dst)
        print(f"[Famine] {dst} ({OUT_W}x{OUT_H}, part={key}, src bbox={bbox})")


def export_plague_shield(src_root):
    src = os.path.join(src_root, "TianqiPlague_v1", "source", "T16_plague_shield_vfx_v1_1024.png")
    w, h, raw = read_rgba(src)
    dst = os.path.join(OUT, "Tianqi_Horsemen_Plague_shield.png")
    write_scaled_png(raw, w, h, h, 512, 512, dst)
    print(f"[Plague] {dst} (512x512, transparent vfx)")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=DEFAULT_SRC)
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    export_war(a.src)
    export_famine(a.src)
    export_plague_shield(a.src)
    n = sum(1 for f in os.listdir(OUT) if f.endswith(".png"))
    print(f"完成：写出 {n} 张 PNG → {OUT}")


if __name__ == "__main__":
    main()
