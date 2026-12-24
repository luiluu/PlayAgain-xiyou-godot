extends RefCounted
## 【cc·T883】弱者专属卡 2B 量数用的固定出招顺序。戴／不戴各列几种打法，汇总时两边都取中位最高的一种比（各自会打的玩家）。
## 按「眼下能不能放」一条条往下找，都放不了就普攻；同一回合多行动也照这个走。
const MATES := [14, 28, 49]  # 木桩场给悟空配的三名队友（避开普攻会斩杀木桩的）
const EXTRA := {"32:xinfa": [6912, 6913], "58:book": [2283, 3931]}  # 角色:场面 → 额外学会的
const BOSS := {10: ["plain", "plain"], 12: ["claw", "color"], 20: ["soon", "hold65"], 32: ["plain", "save"], 52: ["cycle", "cycle"], 58: ["book", "book"], 97: ["cycle", "cycle"], 156: ["plain", "moon"]}  # 守层者那场各跑一种：[不戴, 戴]
const KITS := {
	10: {"key": "w10", "learn": [3644, 10703], "off": ["plain"], "on": ["plain"]},
	12: {"key": "w12", "learn": [66, 65, 318], "off": ["claw"], "on": ["claw", "color"]},
	20: {"key": "w20", "learn": [530, 4851, 200], "off": ["soon"], "on": ["soon", "hold65", "hold95"]},
	32: {"key": "w32", "learn": [1696, 1699], "off": ["plain"], "on": ["plain", "save"]},
	52: {"key": "w52", "learn": [6013, 10712, 6012], "off": ["cycle"], "on": ["cycle", "full", "mix"]},
	58: {"key": "w58", "learn": [2108, 2115, 6140], "off": ["book", "nut", "own", "three"], "on": ["book", "nut", "own", "three"]},
	97: {"key": "w97", "learn": [7061, 7059, 7057, 7056], "off": ["cycle"], "on": ["cycle"]},
	156: {"key": "w156", "learn": [10558, 10739, 10035], "off": ["plain"], "on": ["plain", "moon"]},
}


static func order(lg, a, pol: String, main, st: Dictionary) -> Array:
	match int(a.actor_id):
		10:
			return [10703, 3644]
		12:
			if pol == "color" and not st.casts.has("66"):  # 探一次弱点；没探到就不再浪费
				return [66]
			return [318, 65]
		20:
			var need: float = {"soon": 0.0, "hold65": 65.0, "hold95": 95.0}[pol]
			return [530, 200] if a.tp >= need else [200]
		32:
			st.lines = st.get("lines", []) + [snappedf(lg.item_cri_raw(a, XDB.rec("Skills", 1696), main), 0.01)]  # 这一刻的暴击率
			var big := [6913] if a.skill_ids.has(6913) else [1699]  # 学了心法就换成 100 TP 那招
			if pol == "save" and a.tp < a.max_tp() - 20.0:  # 攒到这一下能必暴才放大招；TP 快溢出就不等
				var v := float(XTianqiWeakAffix.stock(lg, a, "w32").get("v", 0.0))
				if v + lg.item_cri(a, XDB.rec("Skills", big[0]), main) * 100.0 < 100.0:
					big = []
			return big + [1696]
		52:
			if pol == "full" and XTianqiWeakC2B.qi(lg, a) < 24:
				return [10712, 6012]
			if pol == "mix":  # 气功连弹转好就先放它，小颗补空档：最省蓝
				return [6013, 10712, 6012] if XTianqiWeakC2B.qi(lg, a) >= 24 else [10712, 6013, 6012]
			return [6013, 10712, 6012]
		58:
			match pol:
				"book": return [2283, 6140, 2108]
				"nut": return [2283, 6140, 3931, 2108]
				"three": return [6140, 2115]
			return [6140, 2108]
		97:
			return [7059, 7057, 7056]
		156:
			if pol == "moon":
				return [10558, 10739, 10035] if XTianqiWeakC2B.full_moon(lg) else [10739, 10035]
			return [10739, 10558, 10035]
	return []


## 返回 [招式, 主目标]；st 由台子每场新建，st.turn 每回合改
static func pick(lg, a, pol: String, st: Dictionary, _scene: String = "") -> Array:
	var foes: Array = lg.alive(lg.enemies)
	if foes.is_empty():
		return [a.attack_skill(), null]
	var main = foes[0]
	for id in order(lg, a, pol, main, st):
		var rec: Dictionary = XDB.rec("Skills", int(id))
		if a.skill_ids.has(int(id)) and lg.can_use(a, rec):
			st.casts[str(id)] = int(st.casts.get(str(id), 0)) + 1
			return [rec, main]
	st.atk_tp = st.get("atk_tp", []) + [int(a.tp)]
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


## --set=w10.slow_pct=230,w12.66.coef=3：试系数，只改本进程内存里的表
static func apply_set(arg: String) -> void:
	for one in arg.split(",", false):
		var kv := one.split("=")
		var p := kv[0].split(".")
		var e: Dictionary = XTianqiWeakAffix.data().entries[p[0]]
		if p.size() == 3:
			e.proj[p[1]][p[2]] = int(kv[1])
		else:
			e.c2b[p[1]] = int(kv[1])
