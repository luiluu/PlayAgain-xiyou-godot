extends RefCounted
## 【cc·T911】弱者专属卡 3B 量数用的固定出招顺序。戴／不戴用同几种打法，汇总时两边各取中位最高的一种比；受击类再看同打法比。
const KITS_B := {
	9: {"key": "w9", "learn": [3641, 31, 38, 10702], "off": ["std"], "on": ["std"]},
	27: {"key": "w27", "learn": [385, 386, 387, 5154, 540, 5155, 383, 384, 740, 382, 539], "off": ["std", "hold"], "on": ["std", "hold"]},
	35: {"key": "w35", "learn": [1054, 1055, 1060, 1052, 1053, 1056, 1057, 1058, 1061], "off": ["std"], "on": ["std"]},
	39: {"key": "w39", "learn": [1108, 1111, 1112, 1113, 1110, 1105, 1107], "off": ["std", "none"], "on": ["std", "none"]},
	54: {"key": "w54", "learn": [2064, 2066, 2067, 2062, 2063, 2065, 2068, 2069, 2070, 5457], "off": ["std"], "on": ["std"]},
	89: {"key": "w89", "learn": [5929, 5935, 5927, 5931, 5936], "off": ["std"], "on": ["std"]},
}


## 招式号按先后试；0＝普攻。hold：齐格鲁德不主动放愤怒连击，攒着还手；none：沙和尚不放护体
static func order(a, pol: String, many: bool) -> Array:
	match int(a.actor_id):
		9:
			return [10702, 3641]
		27:
			return ([] if pol == "hold" else [386]) + [387, 385]
		35:
			return [1060, 1055, 1054]
		39:
			return ([] if pol == "none" else [1112]) + [1111, 1109 if many else 1108]
		54:
			return [2067, 2066 if many else 2064]
		89:
			return [5935]
	return []


static func pick(lg, a, pol: String, st: Dictionary) -> Array:
	var foes: Array = lg.alive(lg.enemies)
	if foes.is_empty():
		return [a.attack_skill(), null]
	for id in order(a, pol, foes.size() > 1):
		var rec: Dictionary = XDB.rec("Skills", int(id))
		if a.skill_ids.has(int(id)) and lg.can_use(a, rec):
			st.casts[str(id)] = int(st.casts.get(str(id), 0)) + 1
			return [rec, a if int(id) == 1112 else foes[0]]
	st.casts["atk"] = int(st.casts.get("atk", 0)) + 1
	return [a.attack_skill(), foes[0]]


static func dress(a, on: bool, _scene := "") -> void:
	var kit: Dictionary = KITS_B[int(a.actor_id)]
	for id in kit.learn:
		if not a.skill_ids.has(int(id)):
			a.learn_skill(int(id))
	XTianqiWeakAffix.test_entries.clear()
	if a.equips[0] is Dictionary:
		for id in kit.learn:
			var rec: Dictionary = XDB.rec("Skills", int(id))
			var need := int(rec.get("requiredWtypeId1", 0))
			if need > 0 and not XBattleLogic.wtype_ok(a, rec):
				a.equips[0].wtypeId = need
				break
		if on:
			var e: Dictionary = XTianqiWeakAffix.data().entries[kit.key].duplicate(true)
			e.enabled = true
			XTianqiWeakAffix.test_entries[kit.key] = e
			a.equips[0][XTianqiWeakAffix.ITEM_KEY] = {"key": kit.key}
		else:
			a.equips[0].erase(XTianqiWeakAffix.ITEM_KEY)
	a.param_mark_dirty()
	a.refresh_passive()


## --set=w27.pct=50：试系数，只改本进程内存里的表
static func apply_set(arg: String) -> void:
	for one in arg.split(",", false):
		var kv := one.split("=")
		var p := kv[0].split(".")
		XTianqiWeakAffix.data().entries[p[0]].b3b[p[1]] = int(kv[1])
