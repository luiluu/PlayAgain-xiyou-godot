extends RefCounted
## 【cc·T856】弱者专属卡 1B 量数用的固定出招顺序。戴／不戴各列几种打法，汇总时两边都取中位最高的一种比（各自会打的玩家）。
## 按「眼下能不能放」一条条往下找，都放不了就普攻；同一回合多行动也照这个走。
const BOSS := {14: ["plain", "guard"], 18: ["snow", "mark"], 28: ["cycle", "cycle"], 49: ["alt", "alt"], 53: ["cycle", "cycle"]}  # 守层者那场各跑一种：[不戴, 戴]
const KITS := {
	14: {"key": "w14", "learn": [322, 86], "off": ["plain"], "on": ["plain", "guard"]},
	18: {"key": "w18", "learn": [689, 194, 324, 814], "off": ["snow", "sword"], "on": ["mark", "sword"]},
	28: {"key": "w28", "learn": [400, 401, 402, 5421, 5419], "off": ["cycle"], "on": ["cycle"]},
	49: {"key": "w49", "learn": [1229, 1226], "off": ["alt", "flurry"], "on": ["alt", "flurry"]},
	53: {"key": "w53", "learn": [2053, 2054, 2055, 2058, 5459, 5460], "off": ["cycle"], "on": ["cycle"]},
}


static func order(lg, a, pol: String, main, st: Dictionary) -> Array:
	match int(a.actor_id):
		14:
			var r := float(main.hp) / maxf(1.0, float(main.mhp))
			st.lines = st.get("lines", []) + [snappedf(r, 0.01)]
			var left := int(XTianqiWeakAffix.stock(lg, a, "w14").get("left", 0))
			# 会打的人：血线本来就满足、或下回合没刀可出（青龙斩在冷却、TP 又不够出海）就不防御，拖刀不会喂给普攻
			var ready_next: bool = a.cooldown_left(322) <= 1 or a.tp + 10.0 >= float(lg.skill_cost(a, XDB.rec("Skills", 86)).tp)
			if pol == "guard" and left <= 0 and st.get("guard_turn", -1) != st.turn and r <= 0.8 and r >= 0.25 and ready_next:
				st.guard_turn = st.turn
				return [XBattleLogic.GUARD_SKILL]
			if r < 0.25:
				return [86, 322]
			return [322, 86]
		18:
			if pol == "snow":
				return [689]
			if pol == "sword":
				return [814, 324, 194, 689]
			return [814, 324, 194, 689] if XTianqiWeakMarks.has(lg, a, "w18", main) else [689]
		28:
			return [5421, 402, 401, 400]
		49:
			if pol == "flurry":
				return [1226]
			if XTianqiWeakMarks.has(lg, a, "w49", main) or (int(st.casts.get("1229", 0)) > int(st.casts.get("1226", 0))):
				return [1226, 1229]  # TP 不够就再拔刀，不发呆
			return [1229]
		53:
			return [2058, 2055 if lg.alive(lg.enemies).size() > 1 else 2054, 2054]
	return []


## 返回 [招式, 主目标]；st 由台子每场新建，st.turn 每回合改
static func pick(lg, a, pol: String, st: Dictionary) -> Array:
	var foes: Array = lg.alive(lg.enemies)
	if foes.is_empty():
		return [a.attack_skill(), null]
	var main = foes[0]
	if int(a.actor_id) == 18 and pol == "mark":  # 换着人收：先找带雪痕的
		for e in foes:
			if XTianqiWeakMarks.has(lg, a, "w18", e):
				main = e
				break
	for id in order(lg, a, pol, main, st):
		var rec: Dictionary = XDB.rec("Skills", int(id))
		if int(id) == XBattleLogic.GUARD_SKILL or lg.can_use(a, rec):
			st.casts[str(id)] = int(st.casts.get(str(id), 0)) + 1
			return [rec, null if int(id) == XBattleLogic.GUARD_SKILL else main]
	st.casts["atk"] = int(st.casts.get("atk", 0)) + 1
	return [a.attack_skill(), main]


static func dress(a, on: bool) -> void:
	for id in KITS[int(a.actor_id)].learn:
		if not a.skill_ids.has(int(id)):
			a.learn_skill(int(id))
	if a.equips[0] is Dictionary:  # 掷到的武器类型不一定合本人的招：两边都改成招式要的那种，别的不动
		for id in KITS[int(a.actor_id)].learn:
			var rec: Dictionary = XDB.rec("Skills", int(id))
			var need := maxi(int(rec.get("requiredWtypeId1", 0)), int(rec.get("requiredWtypeId2", 0)))
			if need > 0 and not XBattleLogic.wtype_ok(a, rec):
				a.equips[0].wtypeId = need
				a.param_mark_dirty()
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


## --set=w18.splash_pct=50,w18.main_pct=55：试系数，只改本进程内存里的表
static func apply_set(arg: String) -> void:
	for one in arg.split(",", false):
		var kv := one.split("=")
		var p := kv[0].split(".")
		var e: Dictionary = XTianqiWeakAffix.data().entries[p[0]]
		if p[1].is_valid_int():
			e.proj[p[1]].pct = int(kv[1])
		else:
			e.params[p[1]] = int(kv[1])
