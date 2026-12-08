#!/usr/bin/env python3
"""大厅四阶卡 V1a：七张直连地图通用格罩验证器（纯 Python 标准库，零第三方依赖）。

用法：
  python3 03_再刷重制_Godot/04_验证/大厅四阶/校验邻室四阶.py <MapID> <素材目录>
  python3 03_再刷重制_Godot/04_验证/大厅四阶/校验邻室四阶.py --self-test
"""

from __future__ import annotations

import argparse
import json
import struct
import tempfile
import zlib
from dataclasses import dataclass, field
from pathlib import Path


HERE = Path(__file__).resolve().parent
DEFAULT_GEOMETRY = HERE / "adjacent_geometry.json"
TILE = 48
ALPHA_SOLID_MIN = 230  # 230 / 255 ≈ 0.902 >= 0.9
SOLID_BOX = 24
BRIDGE_BOX = 28
BRIDGE_MIN_RATIO = 0.75
WATER_EDGE_MARGIN = 6  # 涉水桥面格在 48x48 外圈 6px 内需留出透明像素以露 A1 水面
# 已按整格口径交付的地图（T741 Map187、T742 Map195）；其余旧画卡仍按格心 24×24 验收。
FULL_OPAQUE_WALK_MAPS = frozenset({"Map187", "Map195"})
PNG_SIG = b"\x89PNG\r\n\x1a\n"


@dataclass
class AlphaPlane:
    width: int
    height: int
    alpha: bytearray  # 长度 width * height，0..255

    def rect_stats(
        self, x0: int, y0: int, x1: int, y1: int, *, solid_min: int = ALPHA_SOLID_MIN
    ) -> tuple[int, int, int]:
        """返回矩形 [x0, x1) x [y0, y1) 内的 (总像素数, alpha>=solid_min 数, alpha==0 数)。"""
        w = self.width
        a = self.alpha
        solid = 0
        zero = 0
        total = (x1 - x0) * (y1 - y0)
        for y in range(y0, y1):
            row_off = y * w
            for v in a[row_off + x0 : row_off + x1]:
                if v >= solid_min:
                    solid += 1
                elif v == 0:
                    zero += 1
        return total, solid, zero


@dataclass
class VerifyResult:
    map_key: str
    passed: bool
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)
    info: list[str] = field(default_factory=list)
    failed_cells: dict[str, list[tuple[int, int]]] = field(default_factory=dict)
    stats: dict[str, int] = field(default_factory=dict)


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa = abs(p - a)
    pb = abs(p - b)
    pc = abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def _unfilter_scanlines(raw: bytes, width: int, height: int, bpp: int) -> bytearray:
    stride = width * bpp
    expected = height * (stride + 1)
    if len(raw) != expected:
        raise ValueError(f"PNG 解压长度不符：期望 {expected}，实际 {len(raw)}")
    out = bytearray(height * stride)
    prev = bytearray(stride)
    pos = 0
    for y in range(height):
        ftype = raw[pos]
        pos += 1
        row = bytearray(raw[pos : pos + stride])
        pos += stride
        if ftype == 0:
            pass
        elif ftype == 1:  # Sub
            for i in range(bpp, stride):
                row[i] = (row[i] + row[i - bpp]) & 0xFF
        elif ftype == 2:  # Up
            for i in range(stride):
                row[i] = (row[i] + prev[i]) & 0xFF
        elif ftype == 3:  # Average
            for i in range(stride):
                left = row[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:  # Paeth
            for i in range(stride):
                left = row[i - bpp] if i >= bpp else 0
                up = prev[i]
                up_left = prev[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + _paeth(left, up, up_left)) & 0xFF
        else:
            raise ValueError(f"不支持的 PNG 行滤波类型：{ftype}")
        out[y * stride : (y + 1) * stride] = row
        prev = row
    return out


def read_png_alpha(path: Path, expected_size: tuple[int, int]) -> AlphaPlane:
    """读取 8-bit 非隔行 PNG，校验尺寸并返回 AlphaPlane。"""
    if not path.is_file():
        raise ValueError(f"缺少素材文件：{path.name}")
    blob = path.read_bytes()
    if len(blob) < 33 or blob[:8] != PNG_SIG:
        raise ValueError(f"{path.name}: 不是有效的 PNG 文件")

    pos = 8
    width = height = bit_depth = color_type = interlace = -1
    idat_parts: list[bytes] = []
    trns = b""
    while pos + 8 <= len(blob):
        length, ctype = struct.unpack(">I4s", blob[pos : pos + 8])
        pos += 8
        data = blob[pos : pos + length]
        pos += length + 4  # skip CRC
        if ctype == b"IHDR":
            width, height, bit_depth, color_type, comp, flt, interlace = struct.unpack(">IIBBBBB", data)
            if comp != 0 or flt != 0:
                raise ValueError(f"{path.name}: 不支持的 PNG 压缩/滤波方法")
        elif ctype == b"tRNS":
            trns = data
        elif ctype == b"IDAT":
            idat_parts.append(data)
        elif ctype == b"IEND":
            break

    if width <= 0 or height <= 0:
        raise ValueError(f"{path.name}: 缺少有效 IHDR")
    if (width, height) != expected_size:
        raise ValueError(
            f"{path.name}: 尺寸应为 {expected_size[0]}×{expected_size[1]}（满幅原点），"
            f"实际为 {width}×{height}"
        )
    if bit_depth != 8 or interlace != 0:
        raise ValueError(f"{path.name}: 仅支持 8-bit 非隔行 PNG（实际 bit_depth={bit_depth}, interlace={interlace}）")

    bpp_map = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}
    if color_type not in bpp_map:
        raise ValueError(f"{path.name}: 不支持的 PNG 颜色类型 {color_type}")
    bpp = bpp_map[color_type]

    raw = zlib.decompress(b"".join(idat_parts))
    pixels = _unfilter_scanlines(raw, width, height, bpp)
    n = width * height

    if color_type == 6:  # RGBA
        alpha = bytearray(pixels[3::4])
    elif color_type == 4:  # LA
        alpha = bytearray(pixels[1::2])
    elif color_type == 3:  # Indexed
        if trns:
            t_len = len(trns)
            alpha = bytearray(trns[idx] if idx < t_len else 255 for idx in pixels)
        else:
            alpha = bytearray(b"\xff" * n)
    elif color_type == 2:  # RGB
        if len(trns) == 6:
            tr, tg, tb = trns[1], trns[3], trns[5]
            alpha = bytearray(
                0 if (pixels[i] == tr and pixels[i + 1] == tg and pixels[i + 2] == tb) else 255
                for i in range(0, len(pixels), 3)
            )
        else:
            alpha = bytearray(b"\xff" * n)
    else:  # Grayscale (0)
        if len(trns) == 2:
            tg = trns[1]
            alpha = bytearray(0 if v == tg else 255 for v in pixels)
        else:
            alpha = bytearray(b"\xff" * n)

    return AlphaPlane(width, height, alpha)


def write_rgba_png(path: Path, width: int, height: int, rgba: bytearray) -> None:
    """将扁平 RGBA bytearray 写入标准 8-bit PNG（供自测夹具使用）。"""
    def chunk(ctype: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(ctype + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", crc)

    stride = width * 4
    rows = bytearray()
    for y in range(height):
        rows.append(0)  # filter=None
        rows.extend(rgba[y * stride : (y + 1) * stride])
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    compressed = zlib.compress(bytes(rows), level=1)
    blob = PNG_SIG + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    path.write_bytes(blob)


def composite_alpha(base: AlphaPlane, over: AlphaPlane) -> AlphaPlane:
    """Porter-Duff over 合成两个同尺寸层的 alpha 通道（只读 ground/roots 自身 alpha，不叠深空）。"""
    assert base.width == over.width and base.height == over.height
    ba = base.alpha
    oa = over.alpha
    out = bytearray(len(ba))
    for i in range(len(ba)):
        ar = oa[i]
        if ar == 255:
            out[i] = 255
        elif ar == 0:
            out[i] = ba[i]
        else:
            ag = ba[i]
            out[i] = (ar * 255 + ag * (255 - ar) + 127) // 255
    return AlphaPlane(base.width, base.height, out)


def normalize_map_key(raw: str) -> str:
    text = raw.strip()
    if text.lower().startswith("map"):
        text = text[3:]
    if not text.isdigit():
        raise ValueError(f"无效地图编号：{raw!r}（示例：Map132 或 132）")
    return f"Map{int(text):03d}"


def walk_cells_from_rows(rows: list[str]) -> set[tuple[int, int]]:
    return {
        (x, y)
        for y, row in enumerate(rows)
        for x, ch in enumerate(row)
        if ch == "#"
    }


def cell_box(cell: tuple[int, int], box_size: int) -> tuple[int, int, int, int]:
    cx, cy = cell
    off = (TILE - box_size) // 2
    x0 = cx * TILE + off
    y0 = cy * TILE + off
    return (x0, y0, x0 + box_size, y0 + box_size)


def alpha_solid_ratio(plane: AlphaPlane, cell: tuple[int, int], box_size: int) -> float:
    x0, y0, x1, y1 = cell_box(cell, box_size)
    total, solid, _ = plane.rect_stats(x0, y0, x1, y1)
    return solid / total


def alpha_is_all_zero(plane: AlphaPlane, cell: tuple[int, int], box_size: int) -> bool:
    x0, y0, x1, y1 = cell_box(cell, box_size)
    total, _, zero = plane.rect_stats(x0, y0, x1, y1)
    return zero == total


def alpha_border_has_transparent(plane: AlphaPlane, cell: tuple[int, int]) -> bool:
    """检查 48x48 格的外圈（距四边 WATER_EDGE_MARGIN 像素内）是否存在 α=0 的透水像素。"""
    cx, cy = cell
    x0, y0 = cx * TILE, cy * TILE
    x1, y1 = x0 + TILE, y0 + TILE
    m = WATER_EDGE_MARGIN
    strips = (
        (x0, y0, x1, y0 + m),
        (x0, y1 - m, x1, y1),
        (x0, y0 + m, x0 + m, y1 - m),
        (x1 - m, y0 + m, x1, y1 - m),
    )
    for sx0, sy0, sx1, sy1 in strips:
        _, _, zero = plane.rect_stats(sx0, sy0, sx1, sy1)
        if zero > 0:
            return True
    return False


def parse_bridge_cells(spec: str | None) -> set[tuple[int, int]]:
    if not spec:
        return set()
    p = Path(spec)
    raw = json.loads(p.read_text(encoding="utf-8")) if p.is_file() else json.loads(spec)
    return {(int(item[0]), int(item[1])) for item in raw}


def verify_map(
    map_key: str,
    asset_dir: Path,
    geometry: dict,
    bridge_cells: set[tuple[int, int]] | None = None,
) -> VerifyResult:
    maps = geometry.get("maps", {})
    if map_key not in maps:
        return VerifyResult(map_key, False, [f"几何文件中找不到地图 {map_key}"])

    m = maps[map_key]
    w_tiles, h_tiles = int(m["size"]["tiles"][0]), int(m["size"]["tiles"][1])
    px_size = (int(m["size"]["pixels"][0]), int(m["size"]["pixels"][1]))
    if px_size != (w_tiles * TILE, h_tiles * TILE):
        return VerifyResult(map_key, False, [f"几何数据尺寸不一致：{w_tiles}×{h_tiles} vs {px_size}"])

    a1_size = (int(geometry["a1_size"][0]), int(geometry["a1_size"][1]))
    has_fg = bool(m["layers"]["foreground"])
    has_a1 = bool(m["layers"]["a1"])

    errors: list[str] = []
    warnings: list[str] = []
    info: list[str] = []
    failed_cells: dict[str, list[tuple[int, int]]] = {}

    # 1. 尺寸与满幅原点检查
    try:
        ground_a = read_png_alpha(asset_dir / f"{map_key}_ground.png", px_size)
    except (OSError, ValueError) as exc:
        errors.append(str(exc))
        ground_a = None
    try:
        roots_a = read_png_alpha(asset_dir / f"{map_key}_roots.png", px_size)
    except (OSError, ValueError) as exc:
        errors.append(str(exc))
        roots_a = None
    if has_fg:
        try:
            read_png_alpha(asset_dir / f"{map_key}_foreground.png", px_size)
        except (OSError, ValueError) as exc:
            errors.append(str(exc))
    if has_a1:
        try:
            read_png_alpha(asset_dir / f"{map_key}_a1.png", a1_size)
        except (OSError, ValueError) as exc:
            errors.append(str(exc))

    if ground_a is None or roots_a is None:
        return VerifyResult(map_key, False, errors, warnings, info, failed_cells)

    joined_a = composite_alpha(ground_a, roots_a)

    # 2. 集合划分（P3-8 单一归属：每格只归一个遮罩桶，避免水/走交集冲突）
    walk_cells = walk_cells_from_rows(m["walk_rows"])
    event_cells = {(int(x), int(y)) for _, x, y in m["events"]}
    entry_cells = {(int(c[0]), int(c[1])) for c in m["doors"]["entry_cells"]}
    return_cells = {(int(c[0]), int(c[1])) for c in m["doors"]["return_cells"]}
    door_cells = entry_cells | return_cells
    water_cells = {(int(c[0]), int(c[1])) for c in m["water_cells"]}
    water_support_raw = m.get("water_support_cells", m.get("water_walk_cells", []))
    water_support_cells = {(int(c[0]), int(c[1])) for c in water_support_raw}
    upper_cells = {(int(c[0]), int(c[1])) for c in m["upper_cells"]}

    # P3-8：涉水可走／事件交集格单独归属
    water_walk = water_cells & walk_cells
    water_event = water_cells & event_cells
    water_overlap = (water_cells & (walk_cells | event_cells)) - door_cells
    water_pure = water_cells - (walk_cells | event_cells) - door_cells

    user_bridges = set(bridge_cells or set())
    # 回门、落点与 Map132 3x3 结界区、中轴不可豁免为桥格
    forced_solid = set(door_cells)
    if map_key == "Map132":
        forced_solid |= {(x, y) for x in range(7, 10) for y in range(7, 10)}
        forced_solid |= {(8, y) for y in range(1, 13)}

    effective_bridges = (user_bridges & walk_cells) - water_cells - forced_solid
    support_all = (walk_cells | event_cells | door_cells) - water_overlap
    solid_targets = support_all - effective_bridges

    info.append(
        f"{map_key}: 尺寸 {px_size[0]}×{px_size[1]}（{w_tiles}×{h_tiles} 格），"
        f"可走 {len(walk_cells)} 格，事件 {len(m['events'])} 个（{len(event_cells)} 格），"
        f"落点 {len(entry_cells)} 格，回门 {len(return_cells)} 格"
    )
    info.append(
        f"  水面统计（P3-8 单一归属）：A1 总计 {len(water_cells)} 格｜"
        f"纯水 {len(water_pure)} 格｜涉水交集 {len(water_overlap)} 格"
        f"（water∩walk={len(water_walk)}，water∩event={len(water_event)}）｜"
        f"上层图块 {len(upper_cells)} 格"
    )

    # 3. 回门与落点强制实心
    bad_doors = [c for c in sorted(door_cells) if alpha_solid_ratio(ground_a, c, SOLID_BOX) < 1.0]
    if bad_doors:
        failed_cells["doors"] = bad_doors
        errors.append(f"回门或入口落点中心 24×24 未达到实心（α≥0.9）：{bad_doors}")

    # 4. 常规可走格与事件格中心实心（24x24 α>=0.9）
    bad_solids = [c for c in sorted(solid_targets) if alpha_solid_ratio(ground_a, c, SOLID_BOX) < 1.0]
    if bad_solids:
        failed_cells["solid"] = bad_solids
        sample = bad_solids[:12]
        suffix = f" ... 共 {len(bad_solids)} 格" if len(bad_solids) > 12 else ""
        errors.append(f"可走/事件格中心 24×24 未达到实心（α≥0.9）：{sample}{suffix}")

    # 4b. 整格口径地图（FULL_OPAQUE_WALK_MAPS）的深渊缺口必须退入不可走区，所有干地可走格整格不透。
    stats: dict[str, int] = {}
    if map_key in FULL_OPAQUE_WALK_MAPS:
        walk_dry = walk_cells - water_cells
        bad_walk_full_opaque: list[tuple[int, int]] = []
        zero_alpha_cells = 0
        for cell in sorted(walk_dry):
            total_px, opaque_px, zero_px = joined_a.rect_stats(*cell_box(cell, TILE), solid_min=255)
            if opaque_px < total_px:
                bad_walk_full_opaque.append(cell)
            zero_alpha_cells += int(zero_px > 0)
        walk_full_ok = len(walk_dry) - len(bad_walk_full_opaque)
        stats.update(
            walk_full_opaque_ok=walk_full_ok,
            walk_full_opaque_total=len(walk_dry),
            walk_full_opaque_zero_cells=zero_alpha_cells,
        )
        info.append(
            f"  非水可走格整格不透（48×48 ground+roots α=255）："
            f"{walk_full_ok}/{len(walk_dry)}（含 α=0 像素 {zero_alpha_cells} 格）"
        )
        if bad_walk_full_opaque:
            failed_cells["walk_full_opaque"] = bad_walk_full_opaque
            errors.append(
                f"非水可走格 48×48 整格未完全不透（ground+roots 含 α<255，共 {len(bad_walk_full_opaque)} 格，"
                f"其中含 α=0 {zero_alpha_cells} 格）：{bad_walk_full_opaque[:12]}"
            )

    # 5. 桥格（ground+roots 28x28 覆盖 >=75%）
    bad_bridges: list[tuple[tuple[int, int], float]] = []
    for c in sorted(effective_bridges):
        ratio = alpha_solid_ratio(joined_a, c, BRIDGE_BOX)
        if ratio < BRIDGE_MIN_RATIO:
            bad_bridges.append((c, round(ratio, 3)))
    if bad_bridges:
        failed_cells["bridge"] = [c for c, _ in bad_bridges]
        errors.append(f"桥格（ground+roots）中心 28×28 覆盖低于 75%：{bad_bridges[:12]}")

    # 6. 深渊只能落在非走格（或水面格）：
    #    实心支撑格看 ground 中心 24x24；桥格按 v0.5 规则看 ground+roots 合成（与第 5 步口径统一）。
    void_on_support = sorted(
        [c for c in solid_targets if alpha_is_all_zero(ground_a, c, SOLID_BOX)]
        + [c for c in effective_bridges if alpha_is_all_zero(joined_a, c, SOLID_BOX)]
    )
    if void_on_support:
        failed_cells["void_on_support"] = void_on_support
        errors.append(
            f"深渊（有效支撑层 α=0）落在了可走/事件/门格上（共 {len(void_on_support)} 格）：{void_on_support[:12]}"
        )

    # 7. 纯水面格：ground+roots 合成必须整格 48x48 透明（防外圈遮水或 roots 盖水，完整露原 A1 水面）
    bad_water_pure = [c for c in sorted(water_pure) if not alpha_is_all_zero(joined_a, c, TILE)]
    if bad_water_pure:
        failed_cells["water_pure"] = bad_water_pure
        errors.append(
            f"纯水面格（water_cells 非交集）上 ground+roots 未整格 48×48 透明（共 {len(bad_water_pure)} 格）："
            f"{bad_water_pure[:12]}"
        )

    # 8. P3-8 涉水交集格单一归属：
    #    满足 (a) 原图有可踩支撑（water_support_cells）且 ground+roots 合成整格 48x48 透明（留原 A1 水面与原可踩饰物），
    #    或   (b) ground+roots 中心 28x28 覆盖 >=75%（桥面支撑）且外圈 6px 留有透明像素（边侧露 A1）。
    bad_water_overlap: list[tuple[int, int]] = []
    overlap_transparent_cnt = 0
    overlap_bridge_cnt = 0
    for c in sorted(water_overlap):
        if c in water_support_cells and alpha_is_all_zero(joined_a, c, TILE):
            overlap_transparent_cnt += 1
            continue
        ratio = alpha_solid_ratio(joined_a, c, BRIDGE_BOX)
        if ratio >= BRIDGE_MIN_RATIO and alpha_border_has_transparent(joined_a, c):
            overlap_bridge_cnt += 1
            continue
        bad_water_overlap.append(c)
    stats.update(water_overlap_transparent=overlap_transparent_cnt, water_overlap_bridge=overlap_bridge_cnt)
    if water_overlap:
        info.append(
            f"  涉水交集判定：原饰物透底 {overlap_transparent_cnt} 格，"
            f"桥面留边 {overlap_bridge_cnt} 格，不合规范 {len(bad_water_overlap)} 格"
        )
    if bad_water_overlap:
        failed_cells["water_overlap"] = bad_water_overlap
        errors.append(
            f"涉水可走/事件交集格既未满足「有原支撑且整格透底」，也未满足「桥面≥75%且边侧露 A1」（共 {len(bad_water_overlap)} 格）："
            f"{bad_water_overlap[:12]}"
        )

    # 9. upper_cells 上画成深渊时给提示（不判失败）
    upper_void = [c for c in sorted(upper_cells) if alpha_is_all_zero(ground_a, c, SOLID_BOX)]
    if upper_void:
        warnings.append(
            f"提示（不判失败）：{len(upper_void)} 个 upper_cells 下方 ground 为深渊（α=0），"
            f"请目检上层图块浮空感：{upper_void[:10]}"
        )

    # 10. Map132 专项中轴（x=8, y=1..12）与结界/南墙报告（设计稿 3.3 节＋P3-9）
    if map_key == "Map132":
        spine_ok = 0
        spine_lines = []
        for y in range(1, 13):
            c = (8, y)
            r_solid = alpha_solid_ratio(ground_a, c, SOLID_BOX)
            r_join = alpha_solid_ratio(joined_a, c, BRIDGE_BOX)
            ok = r_solid >= 1.0
            if ok:
                spine_ok += 1
            spine_lines.append(
                f"    (8,{y:2d}): ground24={r_solid*100:5.1f}%  joined28={r_join*100:5.1f}%  "
                f"{'OK' if ok else 'FAIL'}"
            )
        ward_cells = [(x, y) for y in range(7, 10) for x in range(7, 10)]
        ward_ok = sum(1 for c in ward_cells if alpha_solid_ratio(ground_a, c, SOLID_BOX) >= 1.0)
        south_wall = [(x, y) for y in range(13, 17) for x in range(w_tiles)]
        south_void = sum(1 for c in south_wall if alpha_is_all_zero(ground_a, c, SOLID_BOX))
        info.append(
            f"  Map132 中轴 x=8,y=1..12 实心 {spine_ok}/12｜"
            f"3×3 结界区实心 {ward_ok}/9｜南墙 y=13..16 深渊 {south_void}/{len(south_wall)}"
        )
        info.extend(spine_lines)

    return VerifyResult(map_key, len(errors) == 0, errors, warnings, info, failed_cells, stats)


def _fill_rect_rgba(buf: bytearray, width: int, x0: int, y0: int, x1: int, y1: int, color: bytes) -> None:
    row = color * (x1 - x0)
    stride = width * 4
    for y in range(y0, y1):
        off = y * stride + x0 * 4
        buf[off : off + len(row)] = row


def _make_synthetic_map(
    map_key: str,
    out_dir: Path,
    geometry: dict,
    *,
    hole_cells: set[tuple[int, int]] | None = None,
    fill_water_cells: set[tuple[int, int]] | None = None,
    fill_water_outer_ring_cells: set[tuple[int, int]] | None = None,
    bridge_cells: dict[tuple[int, int], float] | None = None,
    water_overlap_mode: str = "mixed",
    bad_water_overlap_cells: set[tuple[int, int]] | None = None,
    water_overlap_transparent_cells: set[tuple[int, int]] | None = None,
    water_overlap_roots_cover_cells: set[tuple[int, int]] | None = None,
    upper_void_cell: tuple[int, int] | None = None,
    walk_edge_cut_cells: dict[tuple[int, int], tuple[int, int]] | None = None,
    wrong_ground_size: tuple[int, int] | None = None,
) -> None:
    m = geometry["maps"][map_key]
    pw, ph = int(m["size"]["pixels"][0]), int(m["size"]["pixels"][1])
    aw, ah = int(geometry["a1_size"][0]), int(geometry["a1_size"][1])
    walk = walk_cells_from_rows(m["walk_rows"])
    events = {(int(x), int(y)) for _, x, y in m["events"]}
    doors = {(int(c[0]), int(c[1])) for c in m["doors"]["entry_cells"] + m["doors"]["return_cells"]}
    water = {(int(c[0]), int(c[1])) for c in m["water_cells"]}
    water_support = {
        (int(c[0]), int(c[1]))
        for c in m.get("water_support_cells", m.get("water_walk_cells", []))
    }
    water_overlap = (water & (walk | events)) - doors
    solids = (walk | events | doors) - water_overlap

    gw, gh = wrong_ground_size or (pw, ph)
    ground = bytearray(gw * gh * 4)
    roots = bytearray(pw * ph * 4)

    if wrong_ground_size is None:
        solid_px = bytes((110, 110, 130, 255))
        root_px = bytes((90, 60, 120, 255))
        bridge_px = bytes((70, 130, 90, 255))
        ground_edge_px = bytes((100, 120, 110, 255))
        bad_px = bytes((80, 140, 80, 255))
        fill_px = bytes((120, 50, 50, 255))
        zero_px = bytes((0, 0, 0, 0))

        for c in solids:
            if hole_cells and c in hole_cells:
                continue
            if bridge_cells and c in bridge_cells:
                ratio = bridge_cells[c]
                x0, y0, x1, _ = cell_box(c, BRIDGE_BOX)
                fill_h = int(BRIDGE_BOX * ratio)
                if fill_h > 0:
                    _fill_rect_rgba(roots, pw, x0, y0, x1, y0 + fill_h, root_px)
                continue
            x0, y0 = c[0] * TILE, c[1] * TILE
            _fill_rect_rgba(ground, pw, x0, y0, x0 + TILE, y0 + TILE, solid_px)

        for idx, c in enumerate(sorted(water_overlap)):
            if bad_water_overlap_cells and c in bad_water_overlap_cells:
                x0, y0, x1, y1 = cell_box(c, 10)
                _fill_rect_rgba(ground, pw, x0, y0, x1, y1, bad_px)
                continue
            if water_overlap_transparent_cells and c in water_overlap_transparent_cells:
                continue
            if water_overlap_roots_cover_cells and c in water_overlap_roots_cover_cells:
                x0, y0 = c[0] * TILE, c[1] * TILE
                _fill_rect_rgba(roots, pw, x0, y0, x0 + TILE, y0 + TILE, root_px)
                continue
            if c not in water_support:
                # 原图无支撑的涉水事件格必须画桥并边侧留透露 A1
                x0, y0, x1, y1 = cell_box(c, 30)
                _fill_rect_rgba(roots, pw, x0, y0, x1, y1, bridge_px)
                continue
            use_bridge = water_overlap_mode == "bridge" or (
                water_overlap_mode == "mixed" and idx % 2 == 1
            )
            if use_bridge:
                # roots 画 30x30 桥面；部分格同步在 ground 画 32x32 底座、外圈留 8px 透水边，命中双写法
                x0, y0, x1, y1 = cell_box(c, 30)
                _fill_rect_rgba(roots, pw, x0, y0, x1, y1, bridge_px)
                if idx % 4 == 3:
                    gx0, gy0, gx1, gy1 = cell_box(c, 32)
                    _fill_rect_rgba(ground, pw, gx0, gy0, gx1, gy1, ground_edge_px)

        if fill_water_cells:
            for c in fill_water_cells:
                x0, y0 = c[0] * TILE, c[1] * TILE
                _fill_rect_rgba(ground, pw, x0, y0, x0 + TILE, y0 + TILE, fill_px)

        if fill_water_outer_ring_cells:
            for c in fill_water_outer_ring_cells:
                x0, y0 = c[0] * TILE, c[1] * TILE
                _fill_rect_rgba(ground, pw, x0, y0, x0 + TILE, y0 + TILE, fill_px)
                cx0, cy0, cx1, cy1 = cell_box(c, SOLID_BOX)
                _fill_rect_rgba(ground, pw, cx0, cy0, cx1, cy1, zero_px)

        if upper_void_cell is not None:
            x0, y0 = upper_void_cell[0] * TILE, upper_void_cell[1] * TILE
            _fill_rect_rgba(ground, pw, x0, y0, x0 + TILE, y0 + TILE, zero_px)

        if walk_edge_cut_cells:
            for c, (cut_px, alpha_val) in walk_edge_cut_cells.items():
                x0, y0 = c[0] * TILE, c[1] * TILE
                cut_color = bytes((110, 110, 130, alpha_val)) if alpha_val > 0 else zero_px
                _fill_rect_rgba(ground, pw, x0, y0, x0 + TILE, y0 + cut_px, cut_color)

    write_rgba_png(out_dir / f"{map_key}_ground.png", gw, gh, ground)
    write_rgba_png(out_dir / f"{map_key}_roots.png", pw, ph, roots)
    if m["layers"]["foreground"]:
        write_rgba_png(out_dir / f"{map_key}_foreground.png", pw, ph, bytearray(pw * ph * 4))
    if m["layers"]["a1"]:
        a1 = bytearray(bytes((20, 90, 110, 255)) * (aw * ah))
        write_rgba_png(out_dir / f"{map_key}_a1.png", aw, ah, a1)


def run_self_test(geometry: dict) -> int:
    print("=== 校验邻室四阶 --self-test ===")
    cases: list[tuple[str, bool]] = []

    with tempfile.TemporaryDirectory(prefix="v1a_selftest_") as tmp:
        root = Path(tmp)

        # 用例 1（通过）：Map132 合规合成图，且 1 个非走 upper_cell 为深渊（应给提示但通过）
        d1 = root / "pass_map132"
        d1.mkdir()
        m132_upper = [(int(c[0]), int(c[1])) for c in geometry["maps"]["Map132"]["upper_cells"]]
        m132_walk = walk_cells_from_rows(geometry["maps"]["Map132"]["walk_rows"])
        nonwalk_upper = next((c for c in m132_upper if c not in m132_walk), None)
        _make_synthetic_map("Map132", d1, geometry, upper_void_cell=nonwalk_upper)
        r1 = verify_map("Map132", d1, geometry)
        ok1 = r1.passed and (bool(r1.warnings) if nonwalk_upper is not None else True)
        cases.append(("PASS_Map132_合规含upper提示", ok1))

        # 用例 2（通过，覆盖 P2-2）：Map132 (5,5) 声明桥格，ground 全透、roots 28x28 全实心合成 100%
        d_bridge_ok = root / "pass_map132_bridge_roots_only"
        d_bridge_ok.mkdir()
        b_ok_cell = (5, 5)
        _make_synthetic_map("Map132", d_bridge_ok, geometry, bridge_cells={b_ok_cell: 1.0})
        r_bridge_ok = verify_map("Map132", d_bridge_ok, geometry, bridge_cells={b_ok_cell})
        ok_bridge = r_bridge_ok.passed and (not r_bridge_ok.failed_cells.get("void_on_support"))
        cases.append(("PASS_Map132_桥格roots实心ground全透", ok_bridge))

        # 用例 3（通过，覆盖 P2-1）：Map187 96 格涉水交集，明确命中「原饰物透底」与「roots画桥/ground留边」双分支
        d2 = root / "pass_map187"
        d2.mkdir()
        _make_synthetic_map("Map187", d2, geometry, water_overlap_mode="mixed")
        r2 = verify_map("Map187", d2, geometry)
        ok2 = (
            r2.passed
            and r2.stats.get("water_overlap_transparent", 0) == 48
            and r2.stats.get("water_overlap_bridge", 0) == 48
        )
        cases.append(("PASS_Map187_涉水交集双分支实命中", ok2))

        # 用例 4（通过，覆盖 P2-1）：Map225 3 格原支撑透底 + 18 格无原支撑画桥留边
        d225_ok = root / "pass_map225"
        d225_ok.mkdir()
        _make_synthetic_map("Map225", d225_ok, geometry, water_overlap_mode="transparent")
        r225_ok = verify_map("Map225", d225_ok, geometry)
        ok225 = (
            r225_ok.passed
            and r225_ok.stats.get("water_overlap_transparent", 0) == 3
            and r225_ok.stats.get("water_overlap_bridge", 0) == 18
        )
        cases.append(("PASS_Map225_涉水原支撑透底与无支撑画桥", ok225))

        # 用例 5（失败，P3-9 合成断桥阴性样本）：Map132 中轴 (8, 5) 挖空
        d3 = root / "fail_map132_broken_spine"
        d3.mkdir()
        _make_synthetic_map("Map132", d3, geometry, hole_cells={(8, 5)})
        r3 = verify_map("Map132", d3, geometry)
        ok3 = (not r3.passed) and ((8, 5) in r3.failed_cells.get("solid", [])) and (
            (8, 5) in r3.failed_cells.get("void_on_support", [])
        )
        cases.append(("FAIL_Map132_P3-9合成断桥(8,5)", ok3))

        # 用例 6（失败）：尺寸错误
        d4 = root / "fail_wrong_size"
        d4.mkdir()
        _make_synthetic_map("Map132", d4, geometry, wrong_ground_size=(800, 800))
        r4 = verify_map("Map132", d4, geometry)
        cases.append(("FAIL_Map132_尺寸错误", not r4.passed))

        # 用例 7（失败）：回门 (8, 1) 镂空
        d5 = root / "fail_door_hole"
        d5.mkdir()
        _make_synthetic_map("Map132", d5, geometry, hole_cells={(8, 1)})
        r5 = verify_map("Map132", d5, geometry)
        ok5 = (not r5.passed) and ((8, 1) in r5.failed_cells.get("doors", []))
        cases.append(("FAIL_Map132_回门镂空(8,1)", ok5))

        # 用例 8（失败）：Map195 纯水格被 ground 填实
        d6 = root / "fail_water_filled"
        d6.mkdir()
        w_sample = tuple(geometry["maps"]["Map195"]["water_cells"][0])
        _make_synthetic_map("Map195", d6, geometry, fill_water_cells={w_sample})
        r6 = verify_map("Map195", d6, geometry)
        ok6 = (not r6.passed) and (w_sample in r6.failed_cells.get("water_pure", []))
        cases.append(("FAIL_Map195_纯水格被填实", ok6))

        # 用例 9（失败，覆盖 P2-1）：Map195 纯水 (0,0) ground 外圈挡住整格 75%（仅格心 24x24 透明）
        d6_ring = root / "fail_water_outer_ring"
        d6_ring.mkdir()
        w_ring = (0, 0)
        _make_synthetic_map("Map195", d6_ring, geometry, fill_water_outer_ring_cells={w_ring})
        r6_ring = verify_map("Map195", d6_ring, geometry)
        ok6_ring = (not r6_ring.passed) and (w_ring in r6_ring.failed_cells.get("water_pure", []))
        cases.append(("FAIL_Map195_纯水(0,0)外圈挡75%", ok6_ring))

        # 用例 10（失败，覆盖 P2-1）：Map225 (5,7) 原图只有不可踩 A1 且无桥、两层全透
        d225_nosup = root / "fail_map225_no_support_transparent"
        d225_nosup.mkdir()
        _make_synthetic_map(
            "Map225",
            d225_nosup,
            geometry,
            water_overlap_mode="transparent",
            water_overlap_transparent_cells={(5, 7)},
        )
        r225_nosup = verify_map("Map225", d225_nosup, geometry)
        ok225_nosup = (not r225_nosup.passed) and ((5, 7) in r225_nosup.failed_cells.get("water_overlap", []))
        cases.append(("FAIL_Map225_无原支撑(5,7)两层全透", ok225_nosup))

        # 用例 11（失败，覆盖 P2-1）：Map225 (6,22) ground 全透但 roots 全遮水
        d225_rcov = root / "fail_map225_roots_cover_water"
        d225_rcov.mkdir()
        _make_synthetic_map(
            "Map225",
            d225_rcov,
            geometry,
            water_overlap_mode="transparent",
            water_overlap_roots_cover_cells={(6, 22)},
        )
        r225_rcov = verify_map("Map225", d225_rcov, geometry)
        ok225_rcov = (not r225_rcov.passed) and ((6, 22) in r225_rcov.failed_cells.get("water_overlap", []))
        cases.append(("FAIL_Map225_(6,22)roots全遮水", ok225_rcov))

        # 用例 12（失败）：Map187 涉水交集格残缺（既不透底又不够 75% 桥面）
        d7 = root / "fail_water_overlap_bad"
        d7.mkdir()
        ov_sample = tuple(geometry["maps"]["Map187"]["water_walk_cells"][0])
        _make_synthetic_map("Map187", d7, geometry, bad_water_overlap_cells={ov_sample})
        r7 = verify_map("Map187", d7, geometry)
        ok7 = (not r7.passed) and (ov_sample in r7.failed_cells.get("water_overlap", []))
        cases.append(("FAIL_Map187_涉水交集残缺", ok7))

        # 用例 13（失败，覆盖 P2-2）：桥格覆盖低于 75%（且不误报深渊）
        d8 = root / "fail_bridge_low"
        d8.mkdir()
        b_cell = (5, 5)
        _make_synthetic_map("Map132", d8, geometry, bridge_cells={b_cell: 0.5})
        r8 = verify_map("Map132", d8, geometry, bridge_cells={b_cell})
        ok8 = (
            (not r8.passed)
            and (b_cell in r8.failed_cells.get("bridge", []))
            and (b_cell not in r8.failed_cells.get("void_on_support", []))
        )
        cases.append(("FAIL_Map132_桥格覆盖不足75%", ok8))

        # 用例 14（失败，覆盖 P2-2）：桥格两层全透报深渊
        d9 = root / "fail_bridge_void"
        d9.mkdir()
        _make_synthetic_map("Map132", d9, geometry, bridge_cells={b_cell: 0.0})
        r9 = verify_map("Map132", d9, geometry, bridge_cells={b_cell})
        ok9 = (
            (not r9.passed)
            and (b_cell in r9.failed_cells.get("bridge", []))
            and (b_cell in r9.failed_cells.get("void_on_support", []))
        )
        cases.append(("FAIL_Map132_桥格两层全透报深渊", ok9))

        # 用例 15（失败，覆盖 T741 R1 P2-1）：Map187 非水可走格 (12,3) 顶缘侵入 12px α=0（格心 24×24 仍实心）
        d10 = root / "fail_walk_edge_zero"
        d10.mkdir()
        _make_synthetic_map("Map187", d10, geometry, walk_edge_cut_cells={(12, 3): (12, 0)})
        r10 = verify_map("Map187", d10, geometry)
        ok10 = (
            (not r10.passed)
            and ((12, 3) not in r10.failed_cells.get("solid", []))
            and ((12, 3) in r10.failed_cells.get("walk_full_opaque", []))
            and r10.stats.get("walk_full_opaque_zero_cells", 0) == 1
        )
        cases.append(("FAIL_Map187_可走格(12,3)边缘侵入12px透明", ok10))

        # 用例 16（失败，覆盖 T741 R1 P2-1）：α=254 通过原实心阈值，但仍未达到整格不透。
        d11 = root / "fail_walk_edge_semi"
        d11.mkdir()
        _make_synthetic_map("Map187", d11, geometry, walk_edge_cut_cells={(21, 7): (6, 254)})
        r11 = verify_map("Map187", d11, geometry)
        ok11 = (
            (not r11.passed)
            and ((21, 7) not in r11.failed_cells.get("solid", []))
            and ((21, 7) in r11.failed_cells.get("walk_full_opaque", []))
            and r11.stats.get("walk_full_opaque_zero_cells", 0) == 0
        )
        cases.append(("FAIL_Map187_可走格(21,7)边缘侵入6px_α254", ok11))

        # 用例 17（失败，覆盖 T742 R1 P2-1）：Map195 可走格 (21,12) 顶缘缺口切进 11px（格心 24×24 仍实心，复现退回时只靠格心过关的情形）
        d12 = root / "fail_map195_walk_edge"
        d12.mkdir()
        _make_synthetic_map("Map195", d12, geometry, walk_edge_cut_cells={(21, 12): (11, 0)})
        r12 = verify_map("Map195", d12, geometry)
        ok12 = (
            (not r12.passed)
            and ((21, 12) not in r12.failed_cells.get("solid", []))
            and r12.failed_cells.get("walk_full_opaque") == [(21, 12)]
        )
        cases.append(("FAIL_Map195_可走格(21,12)缺口切进11px", ok12))

    all_ok = True
    for name, ok in cases:
        print(f"  [{'OK' if ok else 'FAIL'}] {name}")
        if not ok:
            all_ok = False
    print(f"自测总结：{sum(1 for _, ok in cases if ok)}/{len(cases)} 符合预期")
    return 0 if all_ok else 1


def print_result(res: VerifyResult) -> None:
    for line in res.info:
        print(line)
    for w in res.warnings:
        print(f"[WARN] {w}")
    for e in res.errors:
        print(f"[FAIL] {e}")
    print(f"结果：{'PASS' if res.passed else 'FAIL'}（{res.map_key}）")


def main() -> int:
    parser = argparse.ArgumentParser(description="七张直连地图四阶格罩通用验证器")
    parser.add_argument("map_id", nargs="?", help="地图号，如 Map132 或 132")
    parser.add_argument("asset_dir", nargs="?", type=Path, help="四阶素材目录")
    parser.add_argument("--geometry", type=Path, default=DEFAULT_GEOMETRY, help="adjacent_geometry.json 路径")
    parser.add_argument("--bridge-cells", type=str, default=None, help="可选桥格坐标 JSON 或文件路径")
    parser.add_argument("--self-test", action="store_true", help="运行合成通过/失败夹具自测")
    args = parser.parse_args()

    geometry = json.loads(args.geometry.read_text(encoding="utf-8"))
    if args.self_test:
        return run_self_test(geometry)

    if not args.map_id or args.asset_dir is None:
        parser.error("需要提供 <MapID> <素材目录>，或使用 --self-test")

    map_key = normalize_map_key(args.map_id)
    bridges = parse_bridge_cells(args.bridge_cells)
    result = verify_map(map_key, args.asset_dir, geometry, bridge_cells=bridges)
    print_result(result)
    return 0 if result.passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
