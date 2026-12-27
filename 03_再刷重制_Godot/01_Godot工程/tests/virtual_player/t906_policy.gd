extends "res://tests/virtual_player/t885_policy.gd"
## 【cc·T906】弱者专属卡 5B 量数用的固定出招顺序（莉娜、尤妮娅、白晶晶）。戴／不戴用同几种打法，汇总时两边各取中位最高的一种比。
const KITS_B := {
	48: {"key": "w48", "learn": [5131, 1210, 1211, 1215, 1216, 1209, 1217, 1214, 1212, 1792], "off": ["std", "ember", "ember1", "low", "auto"], "on": ["std", "ember", "ember1", "low", "auto"]},
	68: {"key": "w68", "learn": [2343, 2340, 2341, 2342, 2345, 2344, 2346, 2347], "off": ["std", "rain"], "on": ["std", "rain"]},
	76: {"key": "w76", "learn": [3496, 3497, 3498, 3499, 3502, 3500, 3501, 3503, 3504], "off": ["fast", "full", "roll"], "on": ["fast", "full", "roll"]},
}


## [招式号, 目标] 按先后试
static func order_b(lg, a, pol: String, foes: Array) -> Array:
	var many := foes.size() > 1
	match int(a.actor_id):
		48:  # std：炎帝好了就放；ember：先裂焱再炎帝、余烬内两下凡技蓄焰再裂焱引爆；low：魔法掉到四成以下才放炎帝
			var fill := 1215 if many else 1211
			if pol == "ember" or pol == "ember1":
				var left := XTianqiWeakB5B.ember(lg, a)
				var bl := XTianqiWeakB5B.blood(lg, a)
				var want := 1 if pol == "ember1" else XTianqiWeakB5B.blood_cap()
				if left > 0:
					if bl > 0 and (bl >= want or left == 1):
						return [[1216, foes[0]], [fill, foes[0]], [1212, foes[0]]]
					if left >= 2 and bl < want and int(XTianqiWeakB5B.hp_cost_info(lg, a, XDB.rec("Skills", fill)).hp) > 0:
						return [[fill, foes[0]], [1216, foes[0]], [1212, foes[0]]]
				return [[1216, foes[0]], [1212, foes[0]], [fill, foes[0]]]
			var out := [[1216, foes[0]], [fill, foes[0]]]
			if pol == "std" or (pol == "low" and a.mp < a.mmp * 0.4):
				out.push_front([1212, foes[0]])
			return out
		68:  # std：没印记先箭雨，再狩神三箭；rain：箭雨好了就放
			var arrows := [[2342, foes[0]], [2341, foes[0]], [2340, foes[0]]]
			var rain := [[2341, foes[0]], [2342, foes[0]], [2340, foes[0]]]
			return rain if pol == "rain" or not foes.any(func(e): return e.state_ids.has(233)) else arrows
		76:  # fast：有毒就爆；full：盯一个，叠满三层才爆；roll：总打层数最多的
			var by := foes.duplicate()
			by.sort_custom(func(x, y): return layers(x) > layers(y))
			var t = foes[0] if pol == "full" else by[0]
			if layers(t) >= (1 if pol == "fast" else 3):
				return [[3502, t], [3496, t]]
			return [[3496, t]]
	return []


static func layers(e) -> int:
	return maxi(1, int(e.state_data.get("_tq_stack_502", 1))) if e.state_ids.has(502) else 0


static func pick(lg, a, pol: String, st: Dictionary) -> Array:
	var foes: Array = lg.alive(lg.enemies)
	if foes.is_empty():
		return [a.attack_skill(), null]
	if int(a.actor_id) == 48:
		st.mp = st.get("mp", []) + [roundi(a.mp * 100.0 / maxf(1.0, a.mmp))]
		st.hp = st.get("hp", []) + [roundi(a.hp * 100.0 / maxf(1.0, a.mhp))]
		if pol == "auto":
			var ch := XSmartAI.choose(lg, a)
			var sk: Dictionary = ch.get("skill", a.attack_skill())
			var tid := str(int(sk.get("id", 0)))
			st.casts[tid] = int(st.casts.get(tid, 0)) + 1
			if int(XTianqiWeakB5B.hp_cost_info(lg, a, sk).hp) > 0:
				st.bled = int(st.get("bled", 0)) + 1
			return [sk, ch.get("target", foes[0])]
	for row in order_b(lg, a, pol, foes):
		var rec: Dictionary = XDB.rec("Skills", int(row[0]))
		if a.skill_ids.has(int(row[0])) and lg.can_use(a, rec):
			st.casts[str(row[0])] = int(st.casts.get(str(row[0]), 0)) + 1
			if int(a.actor_id) == 48 and int(XTianqiWeakB5B.hp_cost_info(lg, a, rec).hp) > 0:
				st.bled = int(st.get("bled", 0)) + 1
			return [rec, row[1]]
	st.casts["atk"] = int(st.casts.get("atk", 0)) + 1
	return [a.attack_skill(), foes[0]]


static func dress(a, on: bool, _scene := "") -> void:
	var kit: Dictionary = KITS_B[int(a.actor_id)]
	for id in kit.learn:
		if not a.skill_ids.has(int(id)):
			a.learn_skill(int(id))
	if a.equips[0] is Dictionary:
		for id in kit.learn:
			var rec: Dictionary = XDB.rec("Skills", int(id))
			var need := int(rec.get("requiredWtypeId1", 0))
			if need > 0 and not XBattleLogic.wtype_ok(a, rec):
				a.equips[0].wtypeId = need
				break
	XTianqiWeakAffix.test_entries.clear()
	if a.equips[0] is Dictionary:
		if on:
			var e: Dictionary = XTianqiWeakAffix.data().entries[kit.key].duplicate(true)
			e.enabled = true
			XTianqiWeakAffix.test_entries[kit.key] = e
			a.equips[0][XTianqiWeakAffix.ITEM_KEY] = {"key": kit.key}
		else:
			a.equips[0].erase(XTianqiWeakAffix.ITEM_KEY)
	a.param_mark_dirty()
	a.refresh_passive()


## --set=w76.stack_pct=25,w48.pct=8：试系数，只改本进程内存里的表
static func apply_set(arg: String) -> void:
	for one in arg.split(",", false):
		var kv := one.split("=")
		var p := kv[0].split(".")
		var e: Dictionary = XTianqiWeakAffix.data().entries[p[0]]
		(e.extra_cost if p[1] == "pct" else e.b5b)[p[1]] = int(kv[1])
