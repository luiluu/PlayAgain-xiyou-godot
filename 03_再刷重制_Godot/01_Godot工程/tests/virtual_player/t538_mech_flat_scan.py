#!/usr/bin/env python3
"""T538（v0.16 七.5／九.18 甲）：首领机制免伤候选名单（只读扫描，不改任何数据）。

T530 的 XTianqiLedger.NO_ENEMY_FLAT_MIT 在天启篇读时跳过敌人 harmRe（行动表被动技能、身上状态的 passiveHarmRe、
D248 抵抗表 guardian_rework.harm_re 写进去的那份）和种族固定减伤，只留 frame.flatMitigationAdd（伤害钩子）
和 damage_ledger.json split_caps.boss_mech_flat_states 名单（现在是空表）里的状态。
这个脚本把「敌人身上可能有固定减伤」的来源逐只列出来，分三类：
  plain      行动表里的「伤害抵抗(N)」被动技能 → 普通固定减伤，现在已跳过（不进名单）。
             refresh_passive 逐条扫行动表、不看行动条件，所以行动条件不算机制
  state      能挂到这只敌人身上的带 passiveHarmRe 的状态（敌人自己的招给自己上、敌群事件 333 加状态）→ 机制候选
  hook       伤害钩子写 flatMitigationAdd（cat_damage_hooks 对 1999）→ 开关不管，照旧生效
名单要不要填进 boss_mech_flat_states 由 Kyo 定；这里不填。
用法：python3 t538_mech_flat_scan.py <工程目录> <输出 .md> [<输出 .json>]
"""
import json
import re
import sys
from pathlib import Path

PH = re.compile(r"<passiveHarmRe(\d+):\s*([\d.]+)>", re.I)


def load(root: Path, name: str):
    return json.loads((root / "modes/xiyou/generated/db" / f"{name}.json").read_text(encoding="utf-8"))


def by_id(rows):
    return {int(r["id"]): r for r in rows if r}


def main() -> int:
    root = Path(sys.argv[1])
    out_md = Path(sys.argv[2])
    out_js = Path(sys.argv[3]) if len(sys.argv) > 3 else None
    E, S, ST, TR = (by_id(load(root, n)) for n in ("Enemies", "Skills", "States", "Troops"))
    gr = (root / "modes/xiyou/core/guardian_rework.gd").read_text(encoding="utf-8")
    troops_of_floor = {int(a): int(b) for a, b in re.findall(r"(\d+):\s*(\d+)", re.search(r"const TROOPS := \{([^}]*)\}", gr, re.S).group(1))}
    floor_of_troop = {t: f for f, t in troops_of_floor.items()}
    guardian_floor = {}
    for f, t in troops_of_floor.items():
        for m in TR.get(t, {}).get("members", []):
            eid = int(m.get("enemyId", 0))
            if eid and "守层者" in str(E.get(eid, {}).get("name", "")):
                guardian_floor.setdefault(eid, f)
    st_flat = {}
    for sid, st in ST.items():
        hits = [(int(a), float(b)) for a, b in PH.findall(str(st.get("note", "")))]
        if hits:
            st_flat[sid] = hits
    # 敌群事件 333（改变敌人状态：[敌人序号, 0 加 / 1 去, 状态]）→ 这个敌群里的敌人
    ev_states = {}
    troops_of_enemy = {}
    for tid, t in TR.items():
        members = [int(m.get("enemyId", 0)) for m in t.get("members", [])]
        for eid in members:
            troops_of_enemy.setdefault(eid, set()).add(tid)
        for pg in t.get("pages", []):
            for c in pg.get("list", []):
                if int(c.get("code", 0)) == 333:
                    p = c.get("parameters", [])
                    if len(p) >= 3 and int(p[1]) == 0 and int(p[2]) in st_flat:
                        idx = int(p[0])
                        targets = members if idx < 0 else ([members[idx]] if 0 <= idx < len(members) else [])
                        for eid in targets:
                            ev_states.setdefault(eid, set()).add((int(p[2]), tid))
    rows = []
    for eid, e in E.items():
        found = []
        for a in e.get("actions", []):
            sk = S.get(int(a.get("skillId", 0)), {})
            for el, v in PH.findall(str(sk.get("note", ""))):
                found.append({"kind": "plain", "src": f"技能{sk.get('id')}「{sk.get('name')}」", "cond": "行动表被动",
                              "elem": int(el), "value": float(v)})
            for ef in sk.get("effects", []):
                if int(ef.get("code", 0)) == 21 and int(ef.get("dataId", 0)) in st_flat and int(sk.get("scope", 0)) in (11, 7, 8, 9, 10):
                    sid = int(ef["dataId"])
                    for el, v in st_flat[sid]:
                        found.append({"kind": "state", "src": f"技能{sk.get('id')}「{sk.get('name')}」→状态{sid}「{ST[sid].get('name')}」", "cond": "自己的招",
                                      "elem": el, "value": v})
        for sid, tid in sorted(ev_states.get(eid, set())):
            for el, v in st_flat[sid]:
                found.append({"kind": "state", "src": f"敌群{tid}事件→状态{sid}「{ST[sid].get('name')}」", "cond": "敌群事件", "elem": el, "value": v})
        if eid == 1999:
            found.append({"kind": "hook", "src": "cat_damage_hooks：每 5 回合只有第 4 回合不加", "cond": "回合", "elem": 1, "value": 1e11})
            found.append({"kind": "hook", "src": "cat_damage_hooks：每 5 回合只有第 4 回合不加", "cond": "回合", "elem": 8, "value": 5e10})
        if not found:
            continue
        floors = sorted({floor_of_troop[t] for t in troops_of_enemy.get(eid, set()) if t in floor_of_troop})
        rows.append({"id": eid, "name": e.get("name", ""), "guardian_floor": guardian_floor.get(eid, 0), "floor_troops": floors,
                     "troops": sorted(troops_of_enemy.get(eid, set()))[:8], "sources": found,
                     "candidate": any(f["kind"] != "plain" for f in found)})
    cand = [r for r in rows if r["candidate"]]
    lines = ["# T538 首领机制免伤候选名单（只读扫描，`tests/virtual_player/t538_mech_flat_scan.py` 生成）", "",
             f"带固定减伤来源的敌人 {len(rows)} 只；其中只有行动表「伤害抵抗」被动的（已被 T530 开关跳过、不进名单）{len(rows) - len(cand)} 只，"
             f"**机制候选 {len(cand)} 只**（能挂到身上的带固定减伤的状态、伤害钩子）。名单要不要填进 `boss_mech_flat_states`、哪些留，由 Kyo 定；本卡没填。", "",
             "「读血可达」（我方读目标生命的招打不打得到它）、「敌穿」两项：**没核**（要在对应层实打，留给 T450 逐只量）。", "",
             "| 敌人 | 守层者层 | 来源 | 条件 | 系 | 每下固定减伤 | 现在（T530 开关开着） |", "|---|---|---|---|---|---|---|"]
    for r in cand:
        merged = {}
        for f in r["sources"]:
            if f["kind"] == "plain":
                continue
            k = (f["kind"], f["src"], f["cond"], f["value"])
            merged.setdefault(k, []).append(f["elem"])
        for (kind, src, cond, value), els in merged.items():
            now = {"state": "跳过（不在名单）", "hook": "照旧生效（钩子不归开关管）"}[kind]
            el = ",".join(str(x) for x in sorted(set(els)))
            lines.append(f"| {r['id']} {r['name']} | {r['guardian_floor'] or '—'} | {src} | {cond} | {el} | {value:g} | {now} |")
    out_md.write_text("\n".join(lines) + "\n", encoding="utf-8")
    if out_js:
        plain_only = [{"id": r["id"], "name": r["name"], "guardian_floor": r["guardian_floor"]} for r in rows if not r["candidate"]]
        out_js.write_text(json.dumps({"candidates": cand, "plain_only": plain_only}, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"带来源 {len(rows)} 只，机制候选 {len(cand)} 只")
    return 0


if __name__ == "__main__":
    sys.exit(main())
