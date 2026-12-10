#!/usr/bin/env python3
"""【小A·T679】从只读游戏数据库重建全库原版多件套部件来源与 1～30 层凑齐层段表（suit_reachability.json）。

口径对齐：
- XTianqiDrop 通用掉落池（drop_table.json: level_by_floor, gate_grade ±[-1,+2], top_grade=5, rare_below=0.003）
- XTianqiGear 保留栏位（ORDER = [1..10, 14, 16]；通用池排除神器栏 14 与专属 <req_actors>）
- XTianqiAffixTable.tier_of_level（1~29=1阶, 30~59=2阶, 60~69=3阶, 70+=4阶）
- 怪物掉落（dropItems + <Enemy Drops>）、地图遇敌/事件战/商店/宝箱与事件给予、公共事件、地图传送连通图、
  recipes.json 递归原材料与设计图（crafting learn）溯源。
- 单件最早可穿层 eff_f = max(ob_f, wear_f)，其中 wear_f 为满足 req_lv <= level_of(f) 的最早楼层（1~30）。
- 每套按栏位去重取各栏位最早 eff_f 升序，第 min_req 个为 f_min、第 max_req 个为 f_max。

用法：
  python3 03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t679_build_suit_reachability.py \
    [--out 00_项目管理/归档/交付截图/luiluu_t679/suit_reachability.json] [--check]
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import re
from collections import defaultdict, deque
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[4]
GODOT_ROOT = REPO_ROOT / "03_再刷重制_Godot" / "01_Godot工程"
XIYOU_ROOT = GODOT_ROOT / "modes" / "xiyou"
DB_DIR = XIYOU_ROOT / "generated" / "db"
MAPS_DIR = XIYOU_ROOT / "generated" / "maps"
TQ_DATA = XIYOU_ROOT / "tianqi_data"
DEFAULT_OUT = REPO_ROOT / "00_项目管理" / "归档" / "交付截图" / "luiluu_t679" / "suit_reachability.json"

# 进度标尺 v0.2 第 2.2 节：每层能穿上的装备等级上界 L_eff = min(L, Cap)
FLOOR_L_EFF = {
    1: 10, 2: 10, 3: 10, 4: 10, 5: 15,
    6: 20, 7: 20, 8: 25, 9: 25, 10: 30, 11: 30,
    12: 33, 13: 35, 14: 38, 15: 40, 16: 43, 17: 45, 18: 48,
    19: 50, 20: 50, 21: 55, 22: 55, 23: 60, 24: 60, 25: 65,
    26: 65, 27: 70, 28: 70, 29: 75, 30: 75,
}
# XTianqiGear.ORDER（保留栏位）
KEEP_ETYPES = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 14, 16}
ARTIFACT_ETYPE = 14
# XFabaoFeed.GATE
FABAO_GATE = [(24, 0), (44, 1), (64, 2), (84, 3), (99, 4)]
CN_DIGITS = "零一二三四五六七八九十"
REQ_ACTORS_RE = re.compile(r"<\s*req_actors\s*:", re.I)
EXTRA_DROP_BLOCK_RE = re.compile(r"<Enemy Drops>(.*?)</Enemy Drops>", re.S | re.I)
EXTRA_DROP_LINE_RE = re.compile(r"(Item|Weapon|Armor)\s+(\d+)\s*:\s*([\d.]+)\s*%", re.I)
CRAFT_LEARN_RE = re.compile(r"crafting\s+learn\s+(\d+)", re.I)


def parse_floor_name(text: str) -> int:
    m = re.search(r"(\d+)\s*层", text)
    if m:
        return int(m.group(1))
    m = re.search(r"([一二三四五六七八九十]+)层", text)
    if not m:
        return 0
    s = m.group(1)
    if "十" not in s:
        return CN_DIGITS.find(s)
    parts = s.split("十")
    tens = CN_DIGITS.find(parts[0]) if parts[0] else 1
    ones = CN_DIGITS.find(parts[1]) if len(parts) > 1 and parts[1] else 0
    return tens * 10 + ones


def tier_of_level(lv: int, tiers: list[dict]) -> int:
    for t in tiers:
        hi = t.get("max_level")
        if lv >= int(t["min_level"]) and (hi is None or lv <= int(hi)):
            return int(t["tier"])
    return 1 if lv < 1 else 4


def level_of_floor(floor_no: int, rows: list[list[int]]) -> int:
    prev = rows[0]
    for row in rows:
        if floor_no <= int(row[0]):
            if int(row[0]) == int(prev[0]):
                return int(row[1])
            t = max(0.0, min(1.0, (floor_no - int(prev[0])) / (int(row[0]) - int(prev[0]))))
            return int(round(prev[1] + (row[1] - prev[1]) * t))
        prev = row
    return int(rows[-1][1])


def gate_grade_of_floor(floor_no: int) -> int:
    cap = min(99, 9 + 3 * max(1, floor_no))
    for hi, gr in FABAO_GATE:
        if cap <= hi:
            return gr
    return FABAO_GATE[-1][1]


def quality_grade(rec: dict, item_grades: list[int]) -> int:
    q_str = str(rec.get("meta", {}).get("quality", "")).strip()
    q = int(q_str) if q_str.isdigit() else 1
    if 0 <= q < len(item_grades):
        return int(item_grades[q])
    return 6 if q >= 12 else 0


def parse_extra_drops(enemy: dict) -> list[tuple[int, int, float]]:
    note = str(enemy.get("note", ""))
    out = []
    for blk in EXTRA_DROP_BLOCK_RE.findall(note):
        for kind_s, did_s, rate_s in EXTRA_DROP_LINE_RE.findall(blk):
            k_low = kind_s.lower()
            k = 1 if k_low == "item" else (2 if k_low == "weapon" else 3)
            out.append((k, int(did_s), float(rate_s) / 100.0))
    return out


def compute_map_floors(map_infos: list, maps_data: dict[int, dict]) -> dict[int, int]:
    """先按 MapInfos 父链解析「N层」，再沿地图传送事件（code 201）做 BFS 把神魔战场等子区域归到入口所在最早层。"""
    floors: dict[int, int] = {}
    for mid, info in enumerate(map_infos):
        if not info:
            continue
        cur = mid
        guard = 0
        f = 0
        while cur > 0 and guard < 20 and cur < len(map_infos) and map_infos[cur]:
            guard += 1
            f = parse_floor_name(str(map_infos[cur].get("name", "")))
            if f > 0:
                break
            cur = int(map_infos[cur].get("parentId", 0))
        if f > 0:
            floors[mid] = f

    # 传送有向图（从已知楼层地图传往未知楼层子地图，例如 Map116 20层 -> Map186 神魔战场）
    edges: dict[int, set[int]] = defaultdict(set)
    for mid, md in maps_data.items():
        for ev in md.get("events", []):
            if not ev:
                continue
            for pg in ev.get("pages", []):
                for cmd in pg.get("list", []):
                    if cmd.get("code") == 201:
                        p = cmd.get("parameters", [])
                        if len(p) >= 2 and int(p[0]) == 0 and int(p[1]) > 0:
                            edges[mid].add(int(p[1]))

    # 公共大厅（如 Map004 方桌大厅）不把楼层向外扩散，但允许由有层号的地图传到无层号的副本/支线图
    inferred = dict(floors)
    q = deque(sorted((f, mid) for mid, f in floors.items()))
    while q:
        f, u = q.popleft()
        if f > inferred.get(u, 999):
            continue
        for v in edges.get(u, ()):
            if v in floors:
                continue
            # 排除主城/大厅类图（被多处传回，不继承高层）
            vname = str(map_infos[v].get("name", "")) if v < len(map_infos) and map_infos[v] else ""
            if any(kw in vname for kw in ("大厅", "初始", "房间", "家园", "营地")):
                continue
            if f < inferred.get(v, 999):
                inferred[v] = f
                q.append((f, v))
    return inferred


def build_reachability(t762: bool = False) -> dict:
    weapons = json.loads((DB_DIR / "Weapons.json").read_text(encoding="utf-8"))
    armors = json.loads((DB_DIR / "Armors.json").read_text(encoding="utf-8"))
    enemies = json.loads((DB_DIR / "Enemies.json").read_text(encoding="utf-8"))
    troops = json.loads((DB_DIR / "Troops.json").read_text(encoding="utf-8"))
    map_infos = json.loads((DB_DIR / "MapInfos.json").read_text(encoding="utf-8"))
    common_events = json.loads((DB_DIR / "CommonEvents.json").read_text(encoding="utf-8"))
    equip_suits = json.loads((DB_DIR / "EquipSuits.json").read_text(encoding="utf-8"))
    unified_q = json.loads((DB_DIR / "UnifiedQuality.json").read_text(encoding="utf-8"))
    recipes_doc = json.loads((XIYOU_ROOT / "recipes.json").read_text(encoding="utf-8"))
    drop_tbl = json.loads((TQ_DATA / "drop_table.json").read_text(encoding="utf-8"))
    affix_tbl = json.loads((TQ_DATA / "affix_table.json").read_text(encoding="utf-8"))
    suit_tpl = json.loads((TQ_DATA / "suit_template.json").read_text(encoding="utf-8"))

    item_grades = unified_q.get("itemGrades", [])
    tiers_cfg = affix_tbl.get("tiers", [])
    tpl_suits = suit_tpl.get("suits", {})
    gen_cfg = drop_tbl["generic"]
    level_rows = gen_cfg["level_by_floor"]
    level_window = int(gen_cfg.get("level_window", 15))
    top_grade = int(gen_cfg.get("top_grade", 5))
    cut_grade = int(gen_cfg.get("table_cut_grade", 2))
    rare_below = float(gen_cfg.get("rare_below", 0.003))

    maps_data: dict[int, dict] = {}
    for mp in sorted(glob.glob(str(MAPS_DIR / "Map*.json"))):
        m = re.search(r"Map(\d+)\.json$", mp)
        if m:
            maps_data[int(m.group(1))] = json.loads(Path(mp).read_text(encoding="utf-8"))

    map_floor = compute_map_floors(map_infos, maps_data)

    # 1. 统计所有敌人掉落的最高概率与通用掉落池成员
    best_rate: dict[tuple[int, int], float] = {}
    enemy_drops: dict[int, list[tuple[int, int, float]]] = defaultdict(list)
    for e in enemies:
        if not e:
            continue
        eid = int(e["id"])
        for d in e.get("dropItems", []):
            k = int(d.get("kind", 0))
            did = int(d.get("dataId", 0))
            den = float(d.get("denominator", 0))
            if k in (1, 2, 3) and did > 0 and den > 0:
                p = 1.0 / den
                enemy_drops[eid].append((k, did, p))
                if k in (2, 3):
                    best_rate[(k, did)] = max(best_rate.get((k, did), 0.0), p)
        for k, did, p in parse_extra_drops(e):
            if did > 0 and p > 0:
                enemy_drops[eid].append((k, did, p))
                if k in (2, 3):
                    best_rate[(k, did)] = max(best_rate.get((k, did), 0.0), p)

    # 2. 敌群 -> 最早出现楼层（遇敌 / 事件战 301）
    troop_floors: dict[int, set[int]] = defaultdict(set)
    for mid, md in maps_data.items():
        fl = map_floor.get(mid, 0)
        if fl <= 0:
            continue
        for enc in md.get("encounterList", []):
            tid = int(enc.get("troopId", 0))
            if tid > 0:
                troop_floors[tid].add(fl)
        for ev in md.get("events", []):
            if not ev:
                continue
            for pg in ev.get("pages", []):
                for cmd in pg.get("list", []):
                    if cmd.get("code") == 301:
                        p = cmd.get("parameters", [])
                        if len(p) >= 2 and int(p[0]) == 0 and int(p[1]) > 0:
                            troop_floors[int(p[1])].add(fl)

    enemy_min_floor: dict[int, int] = {}
    for t in troops:
        if not t:
            continue
        fls = troop_floors.get(int(t["id"]))
        if not fls:
            continue
        mf = min(fls)
        for mem in t.get("members", []):
            eid = int(mem.get("enemyId", 0))
            if eid > 0:
                enemy_min_floor[eid] = min(enemy_min_floor.get(eid, 999), mf)

    # T762（--t762）：天启篇套装例外收尾——suit_end.json 里额外挂的怪物掉落（不进 best_rate／通用池）、2 件配方饰品最低阶
    suit_end = json.loads((TQ_DATA / "suit_end.json").read_text(encoding="utf-8")) if t762 else {}
    for r in suit_end.get("drops", []):
        enemy_drops[int(r["enemy"])].append((int(r["kind"]), int(r["id"]), float(r["rate"])))
    t762_min_tier = {int(k): int(v) for k, v in suit_end.get("min_tier", {}).items()}

    # 3. 收集 (kind, id) 的直接来源（怪掉 / 事件给予 / 商店 / 通用池），以及配方学习层
    # kind: 1=item, 2=weapon, 3=armor
    direct_drop_floor: dict[tuple[int, int], int] = {}
    for eid, drops in enemy_drops.items():
        ef = enemy_min_floor.get(eid)
        if ef is None:
            continue
        for k, did, _ in drops:
            direct_drop_floor[(k, did)] = min(direct_drop_floor.get((k, did), 999), ef)

    event_give_floor: dict[tuple[int, int], int] = {}
    event_give_label: dict[tuple[int, int], str] = {}
    shop_floor: dict[tuple[int, int], int] = {}
    shop_label: dict[tuple[int, int], str] = {}
    recipe_learn_floor: dict[int, int] = {}

    def scan_cmds(cmds: list[dict], fl: int, map_tag: str):
        for cmd in cmds:
            c = cmd.get("code")
            p = cmd.get("parameters", [])
            if c == 126 and len(p) >= 2 and int(p[1]) == 0:
                k, did = 1, int(p[0])
                if fl < event_give_floor.get((k, did), 999):
                    event_give_floor[(k, did)] = fl
                    event_give_label[(k, did)] = f"事件F{fl}" if fl > 0 else f"事件({map_tag})"
            elif c == 127 and len(p) >= 2 and int(p[1]) == 0:
                k, did = 2, int(p[0])
                if fl < event_give_floor.get((k, did), 999):
                    event_give_floor[(k, did)] = fl
                    event_give_label[(k, did)] = f"事件F{fl}" if fl > 0 else f"事件({map_tag})"
            elif c == 128 and len(p) >= 2 and int(p[1]) == 0:
                k, did = 3, int(p[0])
                if fl < event_give_floor.get((k, did), 999):
                    event_give_floor[(k, did)] = fl
                    event_give_label[(k, did)] = f"事件F{fl}" if fl > 0 else f"事件({map_tag})"
            elif c in (302, 605) and len(p) >= 2:
                sk = int(p[0])  # 0=item, 1=weapon, 2=armor
                k = sk + 1
                did = int(p[1])
                if fl < shop_floor.get((k, did), 999):
                    shop_floor[(k, did)] = fl
                    shop_label[(k, did)] = f"商店F{fl}" if fl > 0 else f"商店({map_tag})"
            elif c == 356 and p:
                m = CRAFT_LEARN_RE.search(str(p[0]))
                if m:
                    rid = int(m.group(1))
                    recipe_learn_floor[rid] = min(recipe_learn_floor.get(rid, 999), max(1, fl))

    # 扫描全部地图的直接事件给予、商店与配方学习；公共事件单独补入黑作坊锻造台（CE 1136~1144，产机械零件 1047~1050），
    # 不把带牛马BOSS/高阶矿镐门控开关的采矿公共事件（CE 850/853/856/1108~1114）当无门槛 F1 来源。
    for mid, md in maps_data.items():
        fl = map_floor.get(mid, 0)
        mname = str(map_infos[mid].get("name", "")) if mid < len(map_infos) and map_infos[mid] else ""
        map_tag = f"Map{mid:03d}({mname},F{fl})"
        for ev in md.get("events", []):
            if not ev:
                continue
            for pg in ev.get("pages", []):
                scan_cmds(pg.get("list", []), fl, map_tag)
    for ce in common_events:
        if not ce or not ce.get("list"):
            continue
        cname = str(ce.get("name", ""))
        if "锻造台" in cname:
            scan_cmds(ce["list"], 1, f"CE{ce['id']}({cname})")
        else:
            # 装备专属给予 CE（如 CE1438 麒麟专属防具）；不把采矿/牛马BOSS 公共事件里的道具 126 当无门槛 F1 来源
            equip_only = [cmd for cmd in ce["list"] if cmd.get("code") in (127, 128)]
            if equip_only:
                scan_cmds(equip_only, 1, f"CE{ce['id']}({cname})")

    # 通用掉落池最早出现楼层
    generic_floor: dict[tuple[int, int], int] = {}
    floor_levels = {f: level_of_floor(f, level_rows) for f in range(1, 31)}
    floor_grades = {}
    for f in range(1, 31):
        g0 = gate_grade_of_floor(f)
        floor_grades[f] = {max(0, min(top_grade, g0 + d)) for d in (-1, 0, 1, 2)}

    for (k, did), p_max in best_rate.items():
        rec = weapons[did] if k == 2 and did < len(weapons) else (armors[did] if k == 3 and did < len(armors) else None)
        if not rec or not rec.get("name"):
            continue
        if REQ_ACTORS_RE.search(str(rec.get("note", ""))):
            continue
        if k == 3:
            et = int(rec.get("etypeId", 0))
            if et not in KEEP_ETYPES or et == ARTIFACT_ETYPE:
                continue
        gr = quality_grade(rec, item_grades)
        if gr <= cut_grade and p_max < rare_below:
            continue  # 低档稀有装备不进通用池
        req_lv = int(str(rec.get("meta", {}).get("req_level", "0")).strip() or 0)
        for f in range(1, 31):
            lv = floor_levels[f]
            if gr in floor_grades[f] and (lv - level_window) <= req_lv <= lv:
                generic_floor[(k, did)] = f
                break

    # 4. 配方递归求每件道具/装备的最早获取层
    recipes = recipes_doc.get("recipes", [])
    item_floor_cache: dict[tuple[int, int], int | None] = {}

    def base_item_floor(k: int, did: int) -> int | None:
        cands = []
        for tbl in (generic_floor, direct_drop_floor, event_give_floor, shop_floor):
            if (k, did) in tbl:
                cands.append(max(1, tbl[(k, did)]))
        return min(cands) if cands else None

    recipes_by_result: dict[tuple[int, int], list[dict]] = defaultdict(list)
    for r in recipes:
        res = r.get("result", {})
        rk = {"item": 1, "weapon": 2, "armor": 3}.get(res.get("type", ""), 0)
        if rk > 0 and int(res.get("id", 0)) > 0:
            recipes_by_result[(rk, int(res["id"]))].append(r)

    visiting: set[tuple[int, int]] = set()

    def earliest_item_floor(k: int, did: int) -> int | None:
        key = (k, did)
        if key in item_floor_cache:
            return item_floor_cache[key]
        if key in visiting:
            return base_item_floor(k, did)
        visiting.add(key)
        best = base_item_floor(k, did)
        for r in recipes_by_result.get(key, []):
            rf = recipe_craft_floor(r)
            if rf is not None:
                best = rf if best is None else min(best, rf)
        visiting.remove(key)
        item_floor_cache[key] = best
        return best

    def recipe_craft_floor(r: dict) -> int | None:
        rid = int(r["id"])
        learn_f = 1 if r.get("known") else recipe_learn_floor.get(rid, 1)
        mats = r.get("materials", [])
        f_need = learn_f
        for m in mats:
            amt = int(m.get("amount", 0))
            if amt <= 0:
                continue
            mk = {"item": 1, "weapon": 2, "armor": 3}.get(m.get("type", ""), 0)
            mid = int(m.get("id", 0))
            mf = earliest_item_floor(mk, mid)
            if mf is None:
                return None
            f_need = max(f_need, mf)
        return f_need

    # 5. 收集全部原版多件套（100 套 2C 真实非招牌多件套 + 9 套 2D 招牌多件套 = 109 套）
    suit_members: dict[int, list[tuple[int, dict]]] = defaultdict(list)
    for k, tbl in ((2, weapons), (3, armors)):
        for rec in tbl:
            if not rec or not rec.get("name"):
                continue
            if k == 3 and int(rec.get("etypeId", 0)) not in KEEP_ETYPES:
                continue
            sids = rec.get("equipment", {}).get("suits", [])
            for sid in sids:
                suit_members[int(sid)].append((k, rec))

    def wear_floor_of(req_lv: int) -> int:
        for f in range(1, 31):
            if req_lv <= FLOOR_L_EFF[f]:
                return f
        return 31

    out: dict[str, dict] = {}
    for sdef in equip_suits:
        if not sdef:
            continue
        sid = int(sdef["id"])
        if sid == 143:
            continue
        reqs = sorted({int(b["requirePieces"]) for b in sdef.get("bonuses", []) if int(b["requirePieces"]) >= 2})
        if not reqs:
            continue
        members = suit_members.get(sid, [])
        if len(members) < 2:
            continue
        is_2d = str(sid) not in tpl_suits
        by_et: dict[str, list[dict]] = defaultdict(list)
        for k, rec in members:
            did = int(rec["id"])
            et = 1 if k == 2 else int(rec.get("etypeId", 0))
            atype = 0 if k == 2 else int(rec.get("atypeId", 0))
            wtype = int(rec.get("wtypeId", 0)) if k == 2 else 0
            gr = quality_grade(rec, item_grades)
            req_lv = int(str(rec.get("meta", {}).get("req_level", "1")).strip() or 1)
            if req_lv <= 0:
                req_lv = 1
            tier = tier_of_level(req_lv, tiers_cfg)
            tier = max(tier, t762_min_tier.get(sid, 0))
            wear_f = wear_floor_of(req_lv)

            tags = []
            ob_cands = []
            if (k, did) in generic_floor:
                gf = generic_floor[(k, did)]
                tags.append(f"通用池F{gf}")
                ob_cands.append(gf)
            if (k, did) in direct_drop_floor:
                df = direct_drop_floor[(k, did)]
                tags.append(f"怪掉F{df}")
                ob_cands.append(df)
            if (k, did) in event_give_floor:
                ef = event_give_floor[(k, did)]
                tags.append(event_give_label[(k, did)])
                ob_cands.append(max(1, ef))
            if (k, did) in shop_floor:
                sf = shop_floor[(k, did)]
                tags.append(shop_label[(k, did)])
                ob_cands.append(max(1, sf))
            for r in recipes_by_result.get((k, did), []):
                rf = recipe_craft_floor(r)
                if rf is not None:
                    lf = 1 if r.get("known") else recipe_learn_floor.get(int(r["id"]), 1)
                    tags.append(f"配方#{r['id']}(F{rf},图F{lf})")
                    ob_cands.append(rf)

            ob_f = min(ob_cands) if ob_cands else None
            eff_f = max(ob_f, wear_f) if ob_f is not None else None
            by_et[str(et)].append({
                "kind": k,
                "id": did,
                "name": str(rec.get("name", "")),
                "et": et,
                "atype": atype,
                "wtype": wtype,
                "grade": gr,
                "req_lv": req_lv,
                "tier": tier,
                "ob_f": ob_f,
                "wear_f": wear_f,
                "eff_f": eff_f,
                "tags": tags,
            })

        slot_effs = []
        tiers_reach = []
        for et_s, parts in by_et.items():
            reach_parts = [p for p in parts if p["eff_f"] is not None]
            if reach_parts:
                best_p = min(reach_parts, key=lambda p: (p["eff_f"], p["tier"], p["id"]))
                slot_effs.append(best_p["eff_f"])
                tiers_reach.append(best_p["tier"])
        slot_effs.sort()
        min_req, max_req = reqs[0], reqs[-1]
        f_min = slot_effs[min_req - 1] if len(slot_effs) >= min_req else None
        f_max = slot_effs[max_req - 1] if len(slot_effs) >= max_req else None

        out[str(sid)] = {
            "id": sid,
            "name": str(sdef.get("name", "")),
            "is_2d": is_2d,
            "reqs": reqs,
            "slots_total": len(by_et),
            "slots_reachable": len(slot_effs),
            "f_min": f_min,
            "f_max": f_max,
            "min_tier": min(tiers_reach) if tiers_reach else 0,
            "max_tier": max(tiers_reach) if tiers_reach else 0,
            "by_et": dict(sorted(by_et.items(), key=lambda kv: int(kv[0]))),
        }
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description="重建 T679 原版多件套可达层表 suit_reachability.json")
    ap.add_argument("--out", default=str(DEFAULT_OUT), help="输出 JSON 路径")
    ap.add_argument("--t762", action="store_true", help="按 T762 套装例外收尾口径重建（火语挂怪掉落、2 件配方饰品最低 3 阶，读 suit_end.json）")
    ap.add_argument("--check", action="store_true", help="仅与 --out 现有文件比对核心字段，不覆写")
    args = ap.parse_args()

    data = build_reachability(t762=args.t762)
    if args.check:
        old = json.loads(Path(args.out).read_text(encoding="utf-8"))
        diffs = []
        if set(data.keys()) != set(old.keys()):
            diffs.append(f"suit keys diff: +{set(data)-set(old)} -{set(old)-set(data)}")
        for k in sorted(set(data.keys()) & set(old.keys()), key=int):
            a, b = data[k], old[k]
            for fld in ("is_2d", "reqs", "slots_total", "slots_reachable", "f_min", "f_max", "min_tier", "max_tier"):
                if a[fld] != b[fld]:
                    diffs.append(f"suit {k} ({a['name']}) {fld}: new={a[fld]} old={b[fld]}")
            for et in sorted(set(a["by_et"]) | set(b["by_et"]), key=int):
                na = {(p["kind"], p["id"]): p for p in a["by_et"].get(et, [])}
                nb = {(p["kind"], p["id"]): p for p in b["by_et"].get(et, [])}
                if set(na) != set(nb):
                    diffs.append(f"suit {k} et={et} part ids diff")
                    continue
                for pid in na:
                    for pf in ("req_lv", "tier", "eff_f"):
                        if na[pid][pf] != nb[pid][pf]:
                            diffs.append(f"suit {k} et={et} part={pid} {pf}: new={na[pid][pf]} old={nb[pid][pf]}")
        print(f"suits={len(data)} diffs={len(diffs)}")
        for d in diffs[:30]:
            print("  DIFF:", d)
        return 0 if not diffs else 1

    Path(args.out).write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(data)} suits -> {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
