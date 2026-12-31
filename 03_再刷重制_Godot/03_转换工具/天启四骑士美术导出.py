#!/usr/bin/env python3
"""天启篇四骑士与小怪／援军 18 动作像素图集（私密设计仓）→ 游戏成品图 content/tianqi/horsemen/。

定稿图集（Kyo D441～D444、D543、D550、D557、D574）：
- 四骑士本体 1728×1152（9 列×6 行，每格 192×192，朝右，脚底第 191 行）：
  - 死亡骑士·勇者：勇者动作/勇者_18动作图集.png → Tianqi_Horsemen_Death.png
  - 战争骑士·莉co：莉co动作/莉co_18动作图集.png → Tianqi_Horsemen_War.png
  - 饥荒骑士·小镇做题家：
    - 一阶身体层：做题家一阶动作/做题家一阶_18动作身体层.png → Tianqi_Horsemen_Famine_p1.png
    - 二阶身体层：做题家二阶动作/做题家二阶_18动作身体层.png → Tianqi_Horsemen_Famine_p2.png
    - 二阶法宝层：做题家二阶动作/做题家二阶_18动作法宝层.png → Tianqi_Horsemen_Famine_p2_treasures.png
    - 三阶身体层：做题家动作/做题家_18动作身体层.png → Tianqi_Horsemen_Famine.png
    - 三阶法宝层：做题家动作/做题家_18动作法宝层.png → Tianqi_Horsemen_Famine_treasures.png
  - 瘟疫骑士·混子：混子动作/混子_18动作图集.png → Tianqi_Horsemen_Plague.png
- 援军与小怪 1152×768（9 列×6 行，每格 128×128，朝右，脚底第 127 行）：
  - 战争援军·灯芯：援军与小怪站姿/灯芯与塌团完整动作/灯芯_18动作图集.png → Tianqi_Horsemen_War_Wick.png
  - 饥荒小怪·塌团：援军与小怪站姿/灯芯与塌团完整动作/塌团_18动作图集.png → Tianqi_Horsemen_Famine_Dough.png
  - 混子小弟A·板砖：混子小弟板砖动作/板砖_18动作图集.png → Tianqi_Horsemen_Plague_Brick.png
  - 混子小弟B·喷嚏：混子小弟喷嚏动作/喷嚏_18动作图集.png → Tianqi_Horsemen_Plague_Sneeze.png
  - 混子小弟C·喇叭：混子小弟喇叭动作/喇叭_18动作图集.png → Tianqi_Horsemen_Plague_Horn.png
- 瘟疫骑士·混子「盾之真身」特效（512×512 透明）：
  新美术/TianqiPlague_v1/source/T16_plague_shield_vfx_v1_1024.png → Tianqi_Horsemen_Plague_shield.png
  （若本机无原稿且成品图已存在，则保留已有成品图）

- 四骑士地图行走图 144×192（3 列×4 行，每格 48；T1015，成图提交 04e3857c）：
  行走图/换皮成图/{勇者,莉co,做题家,混子}_四向行走.png → content/tianqi/horsemen_walk/$Tianqi_Horsemen_{Death,War,Famine,Plague}_Walk.png

旧版单张大图与饥荒旧 4 层拆件（_sword／_dagger／_book）已退役，导出时顺带清理残余。
导出后逐张解码 RGBA 核对与定稿逐像素一致。
用法：python3 天启四骑士美术导出.py [--src 四骑士动作根目录] [--shield-src 盾之真身原稿]
"""
import argparse
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)  # 03_再刷重制_Godot
DEFAULT_SRC = os.path.join(
    os.path.expanduser("~"), "Documents", "xiyou-design-docs",
    "重制设定", "角色美术重制", "四骑士"
)
DEFAULT_SHIELD_SRC = os.path.join(
    os.path.expanduser("~"), "Documents", "再刷项目资料库",
    "03_再刷重制_Godot", "02_内容与素材", "新美术",
    "TianqiPlague_v1", "source", "T16_plague_shield_vfx_v1_1024.png"
)
OUT = os.path.join(ROOT, "01_Godot工程", "content", "tianqi", "horsemen")

WALK_OUT = os.path.join(ROOT, "01_Godot工程", "content", "tianqi", "horsemen_walk")
WALKS = [("勇者", "Death"), ("莉co", "War"), ("做题家", "Famine"), ("混子", "Plague")]

KNIGHT_SIZE = (1728, 1152, 192)
MINION_SIZE = (1152, 768, 128)

SHEETS = [
    ("Death", os.path.join("勇者动作", "勇者_18动作图集.png"), "Tianqi_Horsemen_Death.png", KNIGHT_SIZE),
    ("War", os.path.join("莉co动作", "莉co_18动作图集.png"), "Tianqi_Horsemen_War.png", KNIGHT_SIZE),
    ("FamineP1", os.path.join("做题家一阶动作", "做题家一阶_18动作身体层.png"), "Tianqi_Horsemen_Famine_p1.png", KNIGHT_SIZE),
    ("FamineP2", os.path.join("做题家二阶动作", "做题家二阶_18动作身体层.png"), "Tianqi_Horsemen_Famine_p2.png", KNIGHT_SIZE),
    ("FamineP2Treas", os.path.join("做题家二阶动作", "做题家二阶_18动作法宝层.png"), "Tianqi_Horsemen_Famine_p2_treasures.png", KNIGHT_SIZE),
    ("Famine", os.path.join("做题家动作", "做题家_18动作身体层.png"), "Tianqi_Horsemen_Famine.png", KNIGHT_SIZE),
    ("FamineTreasures", os.path.join("做题家动作", "做题家_18动作法宝层.png"), "Tianqi_Horsemen_Famine_treasures.png", KNIGHT_SIZE),
    ("Plague", os.path.join("混子动作", "混子_18动作图集.png"), "Tianqi_Horsemen_Plague.png", KNIGHT_SIZE),
    ("WarWick", os.path.join("援军与小怪站姿", "灯芯与塌团完整动作", "灯芯_18动作图集.png"), "Tianqi_Horsemen_War_Wick.png", MINION_SIZE),
    ("FamineDough", os.path.join("援军与小怪站姿", "灯芯与塌团完整动作", "塌团_18动作图集.png"), "Tianqi_Horsemen_Famine_Dough.png", MINION_SIZE),
    ("PlagueBrick", os.path.join("混子小弟板砖动作", "板砖_18动作图集.png"), "Tianqi_Horsemen_Plague_Brick.png", MINION_SIZE),
    ("PlagueSneeze", os.path.join("混子小弟喷嚏动作", "喷嚏_18动作图集.png"), "Tianqi_Horsemen_Plague_Sneeze.png", MINION_SIZE),
    ("PlagueHorn", os.path.join("混子小弟喇叭动作", "喇叭_18动作图集.png"), "Tianqi_Horsemen_Plague_Horn.png", MINION_SIZE),
]

OBSOLETE_FILES = [
    "Tianqi_Horsemen_Famine_sword.png",
    "Tianqi_Horsemen_Famine_sword.png.import",
    "Tianqi_Horsemen_Famine_dagger.png",
    "Tianqi_Horsemen_Famine_dagger.png.import",
    "Tianqi_Horsemen_Famine_book.png",
    "Tianqi_Horsemen_Famine_book.png.import",
]


def probe_size(path):
    if not os.path.isfile(path):
        sys.exit("缺源文件：" + path)
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0",
         "-show_entries", "stream=width,height", "-of", "csv=p=0:s=x", path],
        capture_output=True, text=True, check=True
    )
    w, h = map(int, probe.stdout.strip().split("x"))
    return w, h


def decode_rgba(path):
    return subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-i", path, "-f", "rawvideo", "-pix_fmt", "rgba", "-"],
        capture_output=True, check=True
    ).stdout


def export_sheets(src_root):
    verified = 0
    for tag, rel, dst_name, (want_w, want_h, cell) in SHEETS:
        src = os.path.join(src_root, rel)
        w, h = probe_size(src)
        if (w, h) != (want_w, want_h):
            sys.exit(f"[{tag}] 尺寸不符：预期 {want_w}x{want_h}，实得 {w}x{h} ({src})")
        dst = os.path.join(OUT, dst_name)
        shutil.copyfile(src, dst)
        if decode_rgba(src) != decode_rgba(dst):
            sys.exit(f"[{tag}] 逐像素校验失败：{dst} 与定稿 {src} 不一致")
        verified += 1
        print(f"[{tag:15s}] {dst} ({w}x{h}, 9x6x{cell}px, 逐像素一致)")
    print(f"逐像素核对：{verified}/{len(SHEETS)} 一致")


def export_plague_shield(shield_src):
    dst = os.path.join(OUT, "Tianqi_Horsemen_Plague_shield.png")
    if not os.path.isfile(shield_src):
        if os.path.isfile(dst):
            w, h = probe_size(dst)
            print(f"[PlagueShield   ] 保留已有成品图 {dst} ({w}x{h})")
            return
        sys.exit("缺盾之真身源文件且成品图不存在：" + shield_src)
    w, h = probe_size(shield_src)
    raw = subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-i", shield_src, "-f", "rawvideo", "-pix_fmt", "rgba", "-"],
        capture_output=True, check=True
    ).stdout
    vf = (
        "format=rgba,premultiply=inplace=1,"
        "scale=512:512:flags=lanczos,"
        "unpremultiply=inplace=1,format=rgba"
    )
    subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-y",
         "-f", "rawvideo", "-pix_fmt", "rgba", "-s", f"{w}x{h}", "-i", "-",
         "-vf", vf, "-frames:v", "1", dst],
        input=raw, check=True
    )
    print(f"[PlagueShield   ] {dst} (512x512, transparent vfx)")


def export_walks(src_root):
    os.makedirs(WALK_OUT, exist_ok=True)
    for cn, en in WALKS:
        src = os.path.join(src_root, "行走图", "换皮成图", cn + "_四向行走.png")
        if probe_size(src) != (144, 192):
            sys.exit("行走图尺寸不是 144x192：" + src)
        dst = os.path.join(WALK_OUT, f"$Tianqi_Horsemen_{en}_Walk.png")
        shutil.copyfile(src, dst)
        with open(src, "rb") as a, open(dst, "rb") as b:
            if a.read() != b.read():
                sys.exit(f"[Walk {en}] 逐字节校验失败：{dst} 与定稿 {src} 不一致")
        print(f"[Walk {en}] {dst}（逐字节一致）")
    print(f"行走图：{len(WALKS)} 张 → {WALK_OUT}")


def cleanup_obsolete():
    removed = []
    for name in OBSOLETE_FILES:
        p = os.path.join(OUT, name)
        if os.path.exists(p):
            os.remove(p)
            removed.append(name)
    if removed:
        print("已清理旧废图：", ", ".join(removed))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=DEFAULT_SRC)
    ap.add_argument("--shield-src", default=DEFAULT_SHIELD_SRC)
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    cleanup_obsolete()
    export_sheets(a.src)
    export_plague_shield(a.shield_src)
    export_walks(a.src)
    n = sum(1 for f in os.listdir(OUT) if f.endswith(".png"))
    print(f"完成：目录共 {n} 张 PNG → {OUT}")


if __name__ == "__main__":
    main()
