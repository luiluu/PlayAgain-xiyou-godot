#!/usr/bin/env python3
"""Verify the shipped stage-four layers and optionally composite offline review images."""

import argparse
import json
from collections import deque
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat


HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1] / "01_Godot工程"
LOBBY = PROJECT / "content/lobby"
TILE = 48
SIZE = (1392, 1584)
EXCHANGE_SIZE = (816, 816)
SOLID_ALPHA = 230
STAND_SIZE = 12
GATE_WIDTH = 6
SOUTH_THRESHOLD = ((14, 29), (14, 30))
FRAME_COUNT = 16
STATIC_FRAME = 8
ABYSS_FRAME = (528, 528)
CORE_FRAME = (192, 96)
VORTEX_POSITION = (432, 672)
CORE_POSITION = (600, 888)
CORE_BODY = (24, 24, 168, 72)
CORE_ALPHA_CAP = 89
FOOTPRINT = {(x, y) for y in range(14, 25) for x in range(9, 20)}
BLOCKER_CELLS = {(13, 19), (14, 19), (15, 19)}
STATIC_STONES = {(11, 17), (18, 16)}
BRIDGE_PROBES = {(8, 19), (9, 20), (10, 20), (18, 20), (20, 21), (3, 6), (25, 6)}
LOGIC_IDS = {9, 20, 53, 58, 64, 69, 76, 203, 205, 208}
CENTER_EVENTS = {77: (14, 19), 82: (18, 9), 201: (13, 19), 75: (14, 19), 202: (15, 19), 204: (14, 19)}
RETURN_CELLS = {(14, 29), (24, 16), (4, 16), (4, 6), (20, 6), (7, 6), (17, 6)}
DOOR_CELLS = RETURN_CELLS | {(14, 4), (14, 30)}
SCENE_CELLS = {(14, 21), (14, 22)}
STILL_CELLS = {(8, 26), (9, 26), (18, 8), (18, 9)}
ROAM_CELLS = {(x, y) for x in range(17, 23) for y in range(10, 14)}
VOID_PROBES = {(0, 1), (6, 2), (23, 2), (9, 8), (23, 8), (5, 28), (23, 28), (28, 29)}
VIEWS = [
    ("01  Central spine  (14,17)", 56, 480),
    ("02  Scene landing  (14,21)", 56, 672),
    ("03  Northern gallery  (14,7)", 56, 0),
    ("04  South gate  (14,29)", 56, 864),
    ("05  West gallery  (4,16)", 0, 432),
    ("06  East gallery  (24,16)", 112, 432),
]
CINEMATIC_VIEW = (56, 576, 1336, 1296)
CANDIDATE_CELLS = {"NW": (3, 10, 9, 16), "NE": (20, 10, 26, 16),
                   "SW": (3, 18, 9, 24), "SE": (20, 18, 26, 24)}


def load_texture(path, size):
    with Image.open(path) as image:
        if image.size != size or image.format != "PNG" or image.mode != "RGBA":
            raise ValueError(f"{path.name}: expected RGBA PNG with {size}, "
                             f"got {image.format} {image.mode} {image.size}")
        return image.copy()


def cells(rows):
    return {(x, y) for y, row in enumerate(rows) for x, tile in enumerate(row) if tile == "#"}


def cell_box(cell, size):
    x, y = ((v * TILE + (TILE - size) // 2) for v in cell)
    return (x, y, x + size, y + size)


def coverage(alpha, cell, size):
    counts = alpha.crop(cell_box(cell, size)).histogram()
    return sum(counts[SOLID_ALPHA:]) / (size * size)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def shared_gate_width(alpha, first, second):
    """Measure a continuous crossing shared by both centers inside their two cells."""
    dx, dy = second[0] - first[0], second[1] - first[1]
    x, y = (index * TILE for index in first)
    width, height = (1 + dx) * TILE, (1 + dy) * TILE
    pair = alpha.crop((x, y, x + width, y + height)).tobytes()
    start = TILE // 2, TILE // 2
    stop = start[0] + dx * TILE, start[1] + dy * TILE
    if pair[start[1] * width + start[0]] < SOLID_ALPHA:
        return 0
    visited = {start}
    pending = deque((start,))
    while pending:
        px, py = pending.popleft()
        for nx, ny in ((px + 1, py), (px - 1, py), (px, py + 1), (px, py - 1)):
            if (0 <= nx < width and 0 <= ny < height and (nx, ny) not in visited
                    and pair[ny * width + nx] >= SOLID_ALPHA):
                visited.add((nx, ny))
                pending.append((nx, ny))
    if stop not in visited:
        return 0
    run = maximum = 0
    for i in range(TILE):
        banks = ((TILE - 1, i), (TILE, i)) if dx else ((i, TILE - 1), (i, TILE))
        run = run + 1 if all(point in visited for point in banks) else 0
        maximum = max(maximum, run)
    return maximum


def check_network(walk, alpha):
    stand = walk - BLOCKER_CELLS
    footprint = FOOTPRINT & stand
    require(len(footprint) == 118, f"footprint: expected 118 walkable stands, got {len(footprint)}")
    missing = [cell for cell in sorted(stand) if coverage(alpha, cell, STAND_SIZE) != 1]
    require(not missing, f"normal: missing solid {STAND_SIZE}×{STAND_SIZE} center {missing}")
    links = {"footprint interior": [], "footprint perimeter": [], "outside footprint": []}
    for first in sorted(stand):
        for dx, dy in ((1, 0), (0, 1)):
            second = first[0] + dx, first[1] + dy
            if second not in stand:
                continue
            touching = int(first in footprint) + int(second in footprint)
            scope = ("outside footprint", "footprint perimeter", "footprint interior")[touching]
            links[scope].append((first, second, shared_gate_width(alpha, first, second)))
    require(len(links["footprint interior"]) == 210, "footprint: expected 210 interior adjacency edges")
    for name, result in links.items():
        broken = [(first, second, width) for first, second, width in result if width < GATE_WIDTH]
        require(not broken, f"{name}: disconnected or narrow bridges {broken}")
        print(f"{name}: {len(result)} edges, narrowest solid gate {min(n for _, _, n in result)} px")
    print(f"normal: {len(stand)} solid {STAND_SIZE}×{STAND_SIZE} stands on backdrop alone (roots hidden), "
          f"{len(footprint)} inside the footprint")


def check_geometry(data, bridges, floor, roots, runoff, front, mark):
    walk = cells(data["walk_rows"])
    events = {event_id: (x, y) for event_id, x, y in data["events"]}
    require(len(walk) == 445, "normal: wrong walk count")
    require(len(events) == 82, "normal: wrong event count")
    require(bridges <= walk and BRIDGE_PROBES <= bridges, "normal: bridge fixture missing cells")
    require(events.get(1) == (14, 10) and events.get(70) == (17, 5), "normal: event 1 or 70 fixture")
    require(CENTER_EVENTS.items() <= events.items(), "normal: vortex or monument event fixture")
    require(LOGIC_IDS <= events.keys(), "normal: off-map logic fixture missing entities")
    require(DOOR_CELLS | SCENE_CELLS | STATIC_STONES <= set(events.values()) | walk, "normal: approach fixture")

    solid_alpha = floor.getchannel("A")
    fixed_failures = [cell for cell in sorted(STATIC_STONES) if coverage(solid_alpha, cell, TILE) != 1]
    require(not fixed_failures, f"normal: floating stones must be solid over all 48×48 pixels: {fixed_failures}")
    roots_alpha = roots.getchannel("A")
    require(all(roots_alpha.crop(cell_box(cell, STAND_SIZE)).getbbox() for cell in SOUTH_THRESHOLD),
            "normal: south root does not reach the threshold centers")
    joined_alpha = Image.alpha_composite(floor, roots).getchannel("A")
    surface = Image.alpha_composite(Image.alpha_composite(floor, runoff), roots).getchannel("A")
    for name, alpha in (("backdrop", solid_alpha), ("roots", roots_alpha),
                        ("runoff", runoff.getchannel("A")), ("ground composite", surface),
                        ("foreground", front.getchannel("A"))):
        filled = [cell for cell in sorted(BLOCKER_CELLS) if alpha.crop(cell_box(cell, TILE)).getbbox()]
        require(not filled, f"{name}: blocked cells must be fully open, filled {filled}")
    check_network(walk, solid_alpha)
    ground_events = {cell for event_id, cell in events.items() if event_id not in LOGIC_IDS}
    solids = ((walk - bridges) | ground_events | DOOR_CELLS | SCENE_CELLS | STILL_CELLS | ROAM_CELLS) - FOOTPRINT
    broken = [p for p in sorted(solids) if coverage(solid_alpha, p, 24) < 1]
    require(not broken, f"normal: unsupported solid/event cells {broken}")
    bridge_result = [(p, coverage(joined_alpha, p, 28)) for p in sorted(bridges - FOOTPRINT)]
    broken = [(p, fill) for p, fill in bridge_result if fill < .75]
    require(not broken, f"normal: perimeter bridge centers below 75%: {broken}")
    require(all(not surface.crop(cell_box(p, 24)).getbbox() for p in VOID_PROBES), "normal: void filled in")
    require(all(not surface.crop(cell_box(events[event_id], 24)).getbbox() for event_id in LOGIC_IDS),
            "normal: off-map logic cells given visual footing")
    require(not front.getchannel("A").crop(cell_box((18, 9), TILE)).getbbox(),
            "normal: foreground covers monument footing")
    if mark:
        draw = ImageDraw.Draw(mark, "RGBA")
        for p in sorted(walk):
            tint = ("#b677aa" if p in BLOCKER_CELLS else "#e3ba69" if p in STATIC_STONES
                    else "#61d4ba" if p in FOOTPRINT or p in bridges else "#4988a2")
            draw.rectangle(cell_box(p, TILE - 2), outline=tint, width=1)
        for event_id, p in events.items():
            if event_id not in LOGIC_IDS:
                x, y, _, _ = cell_box(p, TILE)
                draw.rectangle((x + 2, y + 2, x + 24, y + 13), fill="#171522")
                draw.text((x + 4, y + 2), str(event_id), fill="#f3d9b8", font=ImageFont.load_default())
    print(f"normal: {len(walk)} walking fixture cells ({len(walk) - len(BLOCKER_CELLS)} supported, "
          f"{len(BLOCKER_CELLS)} blocked), {len(events)} event instances; {len(bridge_result)} legacy bridge cells; "
          f"minimum bridge alpha coverage {min(f for _, f in bridge_result):.1%}")


def atlas_frames(name, size):
    width, height = size
    sheet = load_texture(LOBBY / f"hall_stage4_vortex_{name}.png", (4 * width, 4 * height))
    frames = []
    for i in range(FRAME_COUNT):
        x, y = (i % 4) * width, (i // 4) * height
        image = sheet.crop((x, y, x + width, y + height))
        require(image.getchannel("A").getbbox(), f"{name}: empty frame {i}")
        frames.append(image)
    return frames


def check_loop(name, frames):
    # Include alpha in the comparison. The last-to-first step should stay on cadence.
    changes = [sum(ImageStat.Stat(ImageChops.difference(frame, frames[i - 1])).mean)
               for i, frame in enumerate(frames)]
    require(min(changes) > 0, f"{name}: duplicate neighboring frames")
    require(changes[0] <= max(changes[1:]) * 1.05, f"{name}: loop seam jumps more than an interior step")
    print(f"{name}: {FRAME_COUNT} frames; loop seam difference {changes[0]:.2f}, "
          f"internal step range {min(changes[1:]):.2f}–{max(changes[1:]):.2f}")


def check_vortex(abyss, core):
    check_loop("abyss", abyss)
    check_loop("core", core)
    x = (ABYSS_FRAME[0] - CORE_FRAME[0]) // 2
    y = (ABYSS_FRAME[1] - CORE_FRAME[1]) // 2
    aligned_box = (x, y, x + CORE_FRAME[0], y + CORE_FRAME[1])
    require(CORE_POSITION == (VORTEX_POSITION[0] + x, VORTEX_POSITION[1] + y), "atlas origin mismatch")
    for i, (under, over) in enumerate(zip(abyss, core)):
        alpha = over.getchannel("A")
        outside = alpha.copy()
        outside.paste(0, CORE_BODY)
        require(outside.getextrema()[1] <= CORE_ALPHA_CAP, f"core frame {i}: spill beyond alpha cap")
        mask = alpha.point(lambda pixel: 255 if pixel >= SOLID_ALPHA else 0)
        rgb_diff = ImageChops.difference(under.crop(aligned_box).convert("RGB"), over.convert("RGB"))
        match = ImageStat.Stat(rgb_diff, mask)
        require(match.count[0] > 0 and max(match.mean) <= 3,
                f"frame {i}: core mouth diverges from aligned abyss")
        cx, cy = CORE_FRAME[0] // 2, CORE_FRAME[1] // 2
        require(over.getpixel((cx, cy))[3] >= SOLID_ALPHA and max(over.getpixel((cx, cy))[:3]) <= 8,
                f"core frame {i}: center is no longer an opaque dark hollow")
    print(f"vortex: {FRAME_COUNT}/{FRAME_COUNT} aligned dark mouths, outside alpha ≤ {CORE_ALPHA_CAP}/255")


def check_ground_value(floor):
    samples = [
        ("NW", (4, 9, 12, 17)), ("NE", (17, 9, 25, 17)),
        ("SW", (4, 18, 12, 25)), ("SE", (17, 18, 25, 25)),
    ]
    results = []
    for zone, rect in samples:
        patch = floor.crop(tuple(n * TILE for n in rect))
        value = patch.convert("RGB").convert("HSV").getchannel("V")
        median = ImageStat.Stat(value, patch.getchannel("A")).median[0] / 255
        require(.18 <= median <= .36, f"{zone}: ground median HSV-V {median:.1%} outside 18–36%")
        results.append(f"{zone} {median:.1%}")
    print("ground median HSV-V: " + ", ".join(results))


def actor_layers(image, front, data, mode):
    """Draw the existing frozen poses when the converted character images are present."""
    above = []
    for event_id, depth, resource, (sx, sy, width, height), position in sorted(
            data["sprites"], key=lambda item: (item[1], item[4][1])):
        if mode != "exchange" and event_id in LOGIC_IDS:
            continue
        x, y = position
        path = PROJECT / resource
        if not path.is_file():
            raise ValueError(f"pose source missing for {mode} event {event_id}: {path.name}")
        with Image.open(path) as sheet:
            sprite = sheet.crop((sx, sy, sx + width, sy + height)).convert("RGBA")
        if depth > 10:
            above.append((sprite, (x, y)))
            continue
        over = front.getchannel("A").crop((x, y, x + width, y + height))
        silhouette = sprite.getchannel("A").point(lambda p: 255 if p >= 128 else 0)
        occluded = ImageChops.multiply(over, silhouette).histogram()[128:]
        # The regular variant's authored bone arch replaces the original tower door.
        if (mode, event_id) != ("normal", 36):
            require(sum(occluded) == 0, f"{mode}: foreground overlaps event {event_id}")
        image.alpha_composite(sprite, (x, y))
    return above


def compose_hall(layers, abyss, core, data, actors):
    image = layers["void_bg"].copy()
    image.alpha_composite(abyss, VORTEX_POSITION)
    for key in ("backdrop", "runoff", "roots"):
        image.alpha_composite(layers[key])
    image.alpha_composite(core, CORE_POSITION)
    front = layers["foreground"]
    above = []
    if actors:
        above = actor_layers(image, front, data, "normal")
        with Image.open(LOBBY / "honghuang_monument.png") as monument:
            image.alpha_composite(monument.convert("RGBA"), (840, 325))
    image.alpha_composite(front)
    for sprite, position in above:
        image.alpha_composite(sprite, position)
    return image


def check_view_bounds():
    _, x, y = VIEWS[0]
    vortex_x, vortex_y = VORTEX_POSITION
    right, bottom = vortex_x + ABYSS_FRAME[0], vortex_y + ABYSS_FRAME[1]
    for name, cells_rect in CANDIDATE_CELLS.items():
        left, top, end_x, end_y = (n * TILE for n in cells_rect)
        require(x <= left < end_x <= x + 1280 and y <= top < end_y <= y + 720,
                f"viewport 1 clips {name} candidate")
        require(end_x <= vortex_x or left >= right or end_y <= vortex_y or top >= bottom,
                f"viewport 1: vortex/veil overlaps {name} candidate")
    print("viewport 1: four 6×6 candidates outside vortex and veil")


def save_viewports(image, destination):
    sheet = Image.new("RGB", (1328, 1196), "#151522")
    draw = ImageDraw.Draw(sheet)
    label = ImageFont.load_default(size=17)
    for i, (name, x, y) in enumerate(VIEWS):
        left, top = 16 + (i % 2) * 656, 12 + (i // 2) * 392
        draw.text((left, top), name, fill="#d0cede", font=label)
        viewport = image.crop((x, y, x + 1280, y + 720))
        viewport.save(destination / f"Map004_view{i + 1:02}.png", optimize=True)
        sheet.paste(viewport.resize((640, 360), Image.Resampling.BOX), (left, top + 24))
    sheet.save(destination / "Map004_six_viewports.png", optimize=True)
    image.crop(CINEMATIC_VIEW).save(destination / "Map004_cinematic.png", optimize=True)
    for name, box in CANDIDATE_CELLS.items():
        image.crop(tuple(n * TILE for n in box)).save(destination / f"Map004_view01_{name}.png", optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, help="directory for offline composite previews")
    parser.add_argument("--actors", action="store_true", help="use converted character poses in previews")
    parser.add_argument("--vortex", action="store_true", help="verify the two 4×4 vortex atlases")
    args = parser.parse_args()
    data = json.loads((HERE / "t733_geometry.json").read_text(encoding="utf-8"))
    layers = {key: load_texture(LOBBY / f"hall_stage4_{key}.png", SIZE) for key in (
        "void_bg", "backdrop", "foreground", "roots", "runoff")}
    require(layers["void_bg"].getchannel("A").getextrema() == (255, 255), "void background is not opaque")
    check_ground_value(layers["backdrop"])
    check_view_bounds()
    bridges = cells(data["bridge_rows"])
    require(len(bridges) == 85, "expected 85 designated bridge cells")
    if args.vortex or args.out:
        abyss = atlas_frames("abyss", ABYSS_FRAME)
        core = atlas_frames("core", CORE_FRAME)
        check_vortex(abyss, core)
    with Image.open(LOBBY / "hall_stage4_roots_growth.png") as growth:
        require(growth.size == SIZE and growth.mode == "L", "root growth must be a full-size grayscale mask")
        require(growth.getextrema() == (0, 255), "root growth does not span 0..255")
    exchange = {key: load_texture(LOBBY / "adjacent_stage4" / f"Map132_{key}.png", EXCHANGE_SIZE)
                for key in ("ground", "roots", "foreground")}
    exchange_alpha = exchange["ground"].getchannel("A")
    exchange_events = {(x, y) for _, x, y in data["exchange"]["events"]}
    require(all(coverage(exchange_alpha, p, 24) == 1 for p in cells(data["exchange"]["walk_rows"]) | exchange_events),
            "exchange hall has unsupported walking or event cells")
    print("exchange: three aligned 816×816 layers, solid walking and event cells")

    image = compose_hall(layers, abyss[STATIC_FRAME], core[STATIC_FRAME], data["normal"], args.actors) if args.out else None
    grid = image.copy() if image is not None else None
    check_geometry(data["normal"], bridges, layers["backdrop"], layers["roots"], layers["runoff"],
                   layers["foreground"], grid)

    if args.out:
        args.out.mkdir(parents=True, exist_ok=True)
        image.save(args.out / "Map004_normal.png", optimize=True)
        grid.save(args.out / "Map004_normal_support_grid.png", optimize=True)
        save_viewports(image, args.out)
        image = Image.alpha_composite(exchange["ground"], exchange["roots"])
        above = []
        if args.actors:
            above = actor_layers(image, exchange["foreground"], data["exchange"], "exchange")
        image.alpha_composite(exchange["foreground"])
        for sprite, position in above:
            image.alpha_composite(sprite, position)
        image.save(args.out / "Map132_exchange.png", optimize=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        raise SystemExit(str(error)) from error
