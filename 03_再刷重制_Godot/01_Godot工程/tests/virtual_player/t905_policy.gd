extends RefCounted
## 【cc·T905】弱者专属卡 3A 量数用的固定出招顺序。戴／不戴各列几种打法，汇总时两边都取中位最高的一种比（各自会打的玩家）。
const MATES := [14, 28, 49]  # 木桩场配的三名队友（只普攻，伤害不算）
const WTYPE := {15: 9, 26: 1, 72: 6, 83: 2}
const BOSS := {15: ["roar", "plain"], 26: ["stab", "mix", "burst"], 60: ["std"], 64: ["std"], 72: ["rite", "alt"], 83: ["mix", "mid"]}
const KITS := {
	15: {"key": "w15", "learn": [80, 81, 321, 523], "pols": ["plain", "roar", "often"]},
	26: {"key": "w26", "learn": [377, 378, 379, 736, 5141], "pols": ["burst", "stab", "mix"]},
	60: {"key": "w60", "learn": [2224, 2225, 2226, 2227, 5114, 5115], "pols": ["std", "save"]},
	64: {"key": "w64", "learn": [2357, 2358, 2361, 5471], "pols": ["std"]},
	72: {"key": "w72", "learn": [2704, 2709, 5503, 5504, 5509, 5510, 5513], "pols": ["alt", "rite"]},
	83: {"key": "w83", "learn": [5985, 5987, 5995, 5998, 5999], "pols": ["mix", "big", "mid"]},
}


static func order(lg, a, pol: String, st: Dictionary) -> Array:
	var last := int(st.get("last", 0))
	match int(a.actor_id):
		15:
			if pol == "often" or (pol == "roar" and last != 80):
				return [80, 523, 321, 81]
			return [523, 321, 81]
		26:
			match pol:
				"stab": return [378, 377]
				"burst": return [379, 377]
			return [379, 377] if last == 378 else [378, 377]
		60:
			return [2227, 2226, 2225, 2224] if pol == "std" else [2227, 2226, 2224]
		64:
			return [2358, 2357]
		72:
			var foes: Array = lg.alive(lg.enemies)
			var next := 2704 if not foes.is_empty() and foes[0].state_ids.has(966) else (2709 if last != 2709 or foes[0].state_ids.has(964) else 2704)
			return [5513, next] if pol == "rite" else [next]
		83:
			match pol:
				"mid": return [5998, 5987]
				"big": return [5999, 5987]
			return [5999, 5987] if int(st.get("sword", 0)) == 0 else [5998, 5987]
	return []


## 返回 [招式, 主目标]；st 由台子每场新建
static func pick(lg, a, pol: String, st: Dictionary) -> Array:
	var foes: Array = lg.alive(lg.enemies)
	if foes.is_empty():
		return [a.attack_skill(), null]
	for id in order(lg, a, pol, st):
		var rec: Dictionary = XDB.rec("Skills", int(id))
		if a.skill_ids.has(int(id)) and lg.can_use(a, rec):
			st.casts[str(id)] = int(st.casts.get(str(id), 0)) + 1
			st.last = int(id)
			if int(id) == 5999:
				st.sword = 1
			if int(id) == 5513:  # 转化给靠前的一名队友
				var mates: Array = lg.alive(lg.actors).filter(func(x): return not is_same(x, a))
				if not mates.is_empty():
					return [rec, mates[0]]
			return [rec, foes[0]]
	st.casts["atk"] = int(st.casts.get("atk", 0)) + 1
	st.last = 1
	return [a.attack_skill(), foes[0]]


static func dress(a, on: bool, _scene := "") -> void:
	var aid := int(a.actor_id)
	for id in KITS[aid].learn:
		if not a.skill_ids.has(int(id)):
			a.learn_skill(int(id))
	if a.equips[0] is Dictionary:  # 掷到的武器类型不一定合本人的招：两边都改成招式要的那种
		if WTYPE.has(aid):
			a.equips[0].wtypeId = WTYPE[aid]
		for id in KITS[int(a.actor_id)].learn:
			var rec: Dictionary = XDB.rec("Skills", int(id))
			var need := int(rec.get("requiredWtypeId1", 0))
			if need > 0 and not XBattleLogic.wtype_ok(a, rec):
				a.equips[0].wtypeId = need
				break
	var key: String = KITS[int(a.actor_id)].key
	XTianqiWeakAffix.test_entries.clear()
	if on:
		var e: Dictionary = XTianqiWeakAffix.data().entries[key].duplicate(true)
		e.enabled = true
		XTianqiWeakAffix.test_entries[key] = e
		if a.equips[0] is Dictionary:
			a.equips[0][XTianqiWeakAffix.ITEM_KEY] = {"key": key}
	elif a.equips[0] is Dictionary:
		a.equips[0].erase(XTianqiWeakAffix.ITEM_KEY)
	a.param_mark_dirty()
	a.refresh_passive()


## --set=w60.pct=55：试系数，只改本进程内存里的表
static func apply_set(arg: String) -> void:
	for one in arg.replace("+", ",").split(",", false):
		var kv := one.split("=")
		var p := kv[0].split(".")
		XTianqiWeakAffix.data().entries[p[0]].b3a[p[1]] = int(kv[1])
