extends RefCounted
## 【cc·T885】弱者专属卡 5A 量数用的固定出招顺序。戴／不戴各列几种打法，汇总时两边都取中位最高的一种比（各自会打的玩家）。
const MATES := [14, 28, 49]  # 木桩场给孙权配的三名队友（只普攻，伤害不算）
const EXTRA := {"33:xinfa": [6920, 6921, 6922]}
const WTYPE := {"69:blade": 2, "69:long": 9, "69:heavy": 4, "69:book": 2}  # 花木兰按场面换主手类别
const BOSS := {5: ["storm", "storm"], 25: ["alt", "alt"], 33: ["stasis", "stasis"], 65: ["std", "std"], 69: ["std", "std"], 74: ["std", "std"], 105: ["chain", "chain"]}
const KITS := {
	5: {"key": "w5", "learn": [169, 315, 511, 4764, 1236, 4766], "off": ["storm", "whirl"], "on": ["storm", "whirl"]},
	25: {"key": "w25", "learn": [227, 228, 329, 5134, 5139], "off": ["alt", "stone", "wind"], "on": ["alt", "stone", "wind"]},
	33: {"key": "w33", "learn": [674, 675, 676, 677, 679], "off": ["stasis", "fire", "plain"], "on": ["stasis", "fire", "plain"]},
	65: {"key": "w65", "learn": [2584, 2586, 2587, 2596], "off": ["std"], "on": ["std"]},
	69: {"key": "w69", "learn": [2414, 2415], "off": ["std"], "on": ["std"]},
	74: {"key": "w74", "learn": [2609, 2611, 2612, 2613], "off": ["std", "drunk"], "on": ["std", "two", "drunk"]},
	105: {"key": "w105", "learn": [7020, 7022, 7023, 7031], "off": ["chain", "free"], "on": ["chain", "free"]},
}


static func order(lg, a, pol: String, st: Dictionary) -> Array:
	var last := int(st.get("last", 0))
	match int(a.actor_id):
		5:
			return [4764] + ([511] if pol == "whirl" else ([315] if lg.alive(lg.enemies).size() > 1 else [169]))
		25:
			if pol == "wind" or (pol == "alt" and last == 227):
				return [228, 227]
			return [227]
		33:
			var one: bool = a.skill_ids.has(6922)
			var soul := 6922 if one else 676
			var pre: int = {"stasis": 6921 if one else 675, "fire": 679, "plain": 0}[pol]
			if not lg.can_use(a, XDB.rec("Skills", soul)):
				return [674]
			return [pre] if pre > 0 and last != pre else [soul]
		65:
			return [2584, 2586, 2587, 2596]
		69:
			return [2415, 2414]
		74:
			var n: int = XTianqiWeakB5A.calm(lg, a) if XTianqiWeakB5A.wears(lg, a, "w74") else int(a.state_ids.has(266))
			if pol == "drunk":
				return [2612, 2611] if n > 0 else [2611]
			if pol == "two" and n < 2 and a.tp < a.max_tp() - 20.0:
				return [2611]
			return [2613, 2611] if n > 0 else [2611]
		105:
			if pol == "free":
				return [7023, 7031, 7022]
			return [7022] if last == 7020 else ([7023, 7020] if last == 7022 else [7020])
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
			return [rec, foes[0]]
	st.casts["atk"] = int(st.casts.get("atk", 0)) + 1
	st.last = 1
	return [a.attack_skill(), foes[0]]


static func dress(a, on: bool, scene := "") -> void:
	if soul_fix:
		fix_soul()  # 启封改写表铺好之后再改，早了会被盖掉
	var tag := "%d:%s" % [int(a.actor_id), scene]
	for id in (KITS[int(a.actor_id)].learn as Array) + (EXTRA.get(tag, []) as Array):
		if not a.skill_ids.has(int(id)):
			a.learn_skill(int(id))
	if a.equips[0] is Dictionary:  # 掷到的武器类型不一定合本人的招：两边都改成招式要的那种
		if WTYPE.has(tag):
			a.equips[0].wtypeId = WTYPE[tag]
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


## --fix-soul：晴明原有的失魂、停滞、封禁之术解除时机是 0（写 3 回合、实际整场不掉）；诊断用，只在本进程把它们改成真 3 回合
static var soul_fix := false


static func fix_soul() -> void:
	for id in [60, 61, 62, 1032, 1033]:
		XDB.rec("States", id).autoRemovalTiming = 2


## --set=w69.pct=225：试系数，只改本进程内存里的表
static func apply_set(arg: String) -> void:
	for one in arg.split(",", false):
		var kv := one.split("=")
		var p := kv[0].split(".")
		XTianqiWeakAffix.data().entries[p[0]].b5a[p[1]] = int(kv[1])
