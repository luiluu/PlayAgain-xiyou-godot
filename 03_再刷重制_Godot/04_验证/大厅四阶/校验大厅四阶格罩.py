#!/usr/bin/env python3
"""Verify the shipped stage-four layers and optionally composite offline review images."""

import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat


HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1] / "01_Godot工程"
LOBBY = PROJECT / "content/lobby"
TILE = 48
SIZE = (1392, 1584)
EXCHANGE_SIZE = (816, 816)
FRAME = 336
FEST_BANNER = (264, 144, 1032, 240)
VORTEX_POSITION = (528, 768)
BRIDGE_PROBES = {(8, 19), (9, 20), (10, 20), (18, 20), (20, 21), (3, 6), (25, 6)}
RED_TABLE = {(13, 11), (14, 11), (15, 11)}
LOGIC_IDS = {9, 20, 53, 58, 64, 69, 76, 203, 205, 208}
CENTER_EVENTS = {82: (18, 9), 201: (13, 19), 75: (14, 19), 202: (15, 19)}
FEST_EVENTS = {78: (16, 10), 79: (12, 10), 80: (14, 10), 81: (15, 10)}
RETURN_CELLS = {(14, 29), (24, 16), (4, 16), (4, 6), (20, 6), (7, 6), (17, 6)}
DOOR_CELLS = RETURN_CELLS | {(14, 4), (14, 30)}
SCENE_CELLS = {(14, 21), (14, 22)}
STILL_CELLS = {(8, 26), (9, 26), (18, 8), (18, 9), (11, 17), (18, 16)}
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


def load_texture(path, size):
    with Image.open(path) as image:
        if image.size != size or image.format != "PNG":
            raise ValueError(f"{path.name}: expected PNG with {size}, got {image.format} {image.size}")
        return image.convert("RGBA")


def cells(rows):
    return {(x, y) for y, row in enumerate(rows) for x, tile in enumerate(row) if tile == "#"}


def cell_box(cell, size):
    x, y = ((v * TILE + (TILE - size) // 2) for v in cell)
    return (x, y, x + size, y + size)


def coverage(alpha, cell, size):
    counts = alpha.crop(cell_box(cell, size)).histogram()
    return sum(counts[230:]) / (size * size)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_geometry(mode, data, bridges, floor, roots, front, mark):
    walk = cells(data["walk_rows"])
    events = {event_id: (x, y) for event_id, x, y in data["events"]}
    fest = mode == "festival"
    require(len(walk) == (448 if fest else 445), f"{mode}: wrong walk count")
    require(len(events) == (86 if fest else 82), f"{mode}: wrong event count")
    require(bridges <= walk and BRIDGE_PROBES <= bridges, f"{mode}: bridge fixture missing cells")
    require(events.get(1) == ((17, 5) if fest else (14, 10)), f"{mode}: event 1 fixture")
    require(events.get(70) == ((11, 5) if fest else (17, 5)), f"{mode}: event 70 fixture")
    require(CENTER_EVENTS.items() <= events.items(), f"{mode}: vortex or monument event fixture")
    if fest:
        require(FEST_EVENTS.items() <= events.items(), "festival: event fixture")
    require(LOGIC_IDS <= events.keys(), f"{mode}: off-map logic fixture missing entities")
    require(DOOR_CELLS | SCENE_CELLS <= set(events.values()) | walk, f"{mode}: approach fixture")

    solid_alpha = floor.getchannel("A")
    joined_alpha = Image.alpha_composite(floor, roots).getchannel("A")
    ground_events = {p for event_id, p in events.items() if event_id not in LOGIC_IDS}
    solids = (walk - bridges) | ground_events | DOOR_CELLS | SCENE_CELLS | STILL_CELLS | ROAM_CELLS
    broken = [p for p in sorted(solids) if coverage(solid_alpha, p, 24) < 1]
    require(not broken, f"{mode}: unsupported solid/event cells {broken}")
    bridge_result = [(p, coverage(joined_alpha, p, 28)) for p in sorted(bridges)]
    broken = [(p, fill) for p, fill in bridge_result if fill < .75]
    require(not broken, f"{mode}: bridge centers below 75%: {broken}")
    require(all(coverage(joined_alpha, p, 24) == 0 for p in VOID_PROBES), f"{mode}: void filled in")
    require(all(coverage(joined_alpha, events[event_id], 24) == 0 for event_id in LOGIC_IDS),
            f"{mode}: off-map logic cells given visual footing")
    require(not front.getchannel("A").crop(cell_box((18, 9), TILE)).getbbox(),
            f"{mode}: foreground covers monument footing")
    if fest:
        require(not front.getchannel("A").crop(FEST_BANNER).getbbox(), "festival banner foreground occupied")
    if mark:
        draw = ImageDraw.Draw(mark, "RGBA")
        for p in sorted(walk):
            tint = "#e3ba69" if p in RED_TABLE else "#61d4ba" if p in bridges else "#4988a2"
            draw.rectangle(cell_box(p, TILE - 2), outline=tint, width=1)
        for event_id, p in events.items():
            if event_id not in LOGIC_IDS:
                x, y, _, _ = cell_box(p, TILE)
                draw.rectangle((x + 2, y + 2, x + 24, y + 13), fill="#171522")
                draw.text((x + 4, y + 2), str(event_id), fill="#f3d9b8", font=ImageFont.load_default())
    print(f"{mode}: {len(walk)}/{len(walk)} walking cells, {len(events)} event instances "
          f"({len(events) - len(LOGIC_IDS)} in hall, {len(LOGIC_IDS)} off-map), {len(bridge_result)} bridge cells; "
          f"minimum bridge alpha coverage {min(f for _, f in bridge_result):.1%}")


def check_atlas(sheet):
    frames = []
    for i in range(32):
        x, y = i % 8 * FRAME, i // 8 * FRAME
        image = sheet.crop((x, y, x + FRAME, y + FRAME))
        require(image.getchannel("A").getbbox(), f"empty vortex frame {i + 1}")
        bounds = image.getchannel("A").getbbox()
        require(bounds[0] > 0 and bounds[1] > 0 and bounds[2] < FRAME and bounds[3] < FRAME,
                f"clipped vortex frame {i + 1}")
        frames.append(image)
    # Include alpha in the comparison. The last-to-first step should stay on cadence.
    changes = [sum(ImageStat.Stat(ImageChops.difference(frame, frames[i - 1])).mean)
               for i, frame in enumerate(frames)]
    require(min(changes) > 0, "duplicate neighboring vortex frames")
    require(changes[0] <= max(changes[1:]) * 1.05, "vortex seam jumps more than an interior step")
    print(f"vortex: 32 frames; loop seam difference {changes[0]:.2f}, "
          f"internal step range {min(changes[1:]):.2f}–{max(changes[1:]):.2f}")
    return frames[11]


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


def compose_hall(layers, frame, data, mode, actors):
    festival = mode == "festival"
    suffix = "_fest" if festival else ""
    image = layers["void_bg"].copy()
    for key in ["backdrop" + suffix, "roots", "runoff"]:
        image.alpha_composite(layers[key])
    image.alpha_composite(frame, VORTEX_POSITION)
    front = layers["foreground" + suffix]
    above = []
    if actors:
        above = actor_layers(image, front, data, mode)
        with Image.open(LOBBY / "honghuang_monument.png") as monument:
            image.alpha_composite(monument.convert("RGBA"), (840, 325))
    image.alpha_composite(front)
    for sprite, position in above:
        image.alpha_composite(sprite, position)
    if festival:
        fest = PROJECT / "content/fest"
        with Image.open(fest / "Fest_Banner.png") as banner:
            image.alpha_composite(banner.convert("RGBA"), FEST_BANNER[:2])
        with Image.open(fest / "Fest_Trophy.png") as trophy:
            image.alpha_composite(trophy.convert("RGBA"), (640, 361))
    return image


def viewport_sheet(image):
    sheet = Image.new("RGB", (1328, 1196), "#151522")
    draw = ImageDraw.Draw(sheet)
    label = ImageFont.load_default(size=17)
    for i, (name, x, y) in enumerate(VIEWS):
        left, top = 16 + (i % 2) * 656, 12 + (i // 2) * 392
        draw.text((left, top), name, fill="#d0cede", font=label)
        viewport = image.crop((x, y, x + 1280, y + 720))
        sheet.paste(viewport.resize((640, 360), Image.Resampling.BOX), (left, top + 24))
    return sheet


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, help="directory for offline composite previews")
    parser.add_argument("--actors", action="store_true", help="use converted character poses in previews")
    args = parser.parse_args()
    data = json.loads((HERE / "t733_geometry.json").read_text(encoding="utf-8"))
    layers = {key: load_texture(LOBBY / f"hall_stage4_{key}.png", SIZE) for key in (
        "void_bg", "backdrop", "backdrop_fest", "foreground", "foreground_fest", "roots", "runoff")}
    require(layers["void_bg"].getchannel("A").getextrema() == (255, 255), "void background is not opaque")
    check_ground_value(layers["backdrop"])
    require(cells(data["festival"]["walk_rows"]) - cells(data["normal"]["walk_rows"]) == RED_TABLE,
            "festival adds cells other than the red table")
    bridges = cells(data["bridge_rows"])
    require(len(bridges) == 85, "expected 85 designated bridge cells")
    frame = check_atlas(load_texture(LOBBY / "hall_stage4_vortex.png", (2688, 1344)))
    exchange = {key: load_texture(LOBBY / "adjacent_stage4" / f"Map132_{key}.png", EXCHANGE_SIZE)
                for key in ("ground", "roots", "foreground")}
    exchange_alpha = exchange["ground"].getchannel("A")
    exchange_events = {(x, y) for _, x, y in data["exchange"]["events"]}
    require(all(coverage(exchange_alpha, p, 24) == 1 for p in cells(data["exchange"]["walk_rows"]) | exchange_events),
            "exchange hall has unsupported walking or event cells")
    print("exchange: three aligned 816×816 layers, solid walking and event cells")

    for mode, suffix in (("normal", ""), ("festival", "_fest")):
        image = compose_hall(layers, frame, data[mode], mode, args.actors) if args.out else None
        grid = image.copy() if image is not None else None
        check_geometry(mode, data[mode], bridges, layers["backdrop" + suffix], layers["roots"],
                       layers["foreground" + suffix], grid)
        if args.out:
            args.out.mkdir(parents=True, exist_ok=True)
            image.save(args.out / f"Map004_{mode}.png", optimize=True)
            grid.save(args.out / f"Map004_{mode}_support_grid.png", optimize=True)
            if not suffix:
                viewport_sheet(image).save(args.out / "Map004_six_viewports.png", optimize=True)

    if args.out:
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
