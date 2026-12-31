class_name XTianqiWeakB1B
extends RefCounted
## 【cc·T856·未经审查】天启篇弱者专属词条卡 1B（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第六节）：出招顺序、场上标记、单体和全体互换。
## 地基在 XTianqiWeakAffix，标记在 XTianqiWeakMarks；数值在表 weak_affix_table.json 的 w14／w18／w28／w49／w53，条目默认关。
## 改形态的统一做法：reshape 在选完目标后换一份招式拷贝（拷贝里 _tq_weak 记改写，XTianqiSkills._formula 读），只认主动根；
## 再次释放重放的就是这份拷贝和同一组目标，所以形态、倍率沿用首放，而标记、库存只在主动根收尾处理、不会多得。
##
## w14 关羽「偃月拖刀」：防御 → 拖刀（1 份，到下回合结束）；下一次主动出手用掉，是青龙斩／青龙出海就一律按血线翻倍算。
## w18 雪清寒「踏雪」：冰锥雨不再追加落雪剑，打中的敌人各留雪痕；单体剑招打中带雪痕的主目标 → 踏碎，追四段飞霜落雪剑，
##   其余带雪痕的各溅一段（雪痕不碎）。每回合踏碎 1 处；主目标已倒：整次作废。
## w28 桑克莱「战象分三砸」：恶拳·狂击十二段平分给带恶拳的敌人（最多 3 人，多了取生命高的）；倒下的人剩的段转给还站着、带恶拳的。
##   1／2／3 人各 12／6／4 段，没有除不尽的情况。总段数、系数不变，不加伤害。
## w49 疾风丸「致残太刀」：拔刀斩降威力（表里 proj.pct）；打中 → 致残（敏捷 −10% 是真状态 10838，另挂「必成三段」标记）。
##   首领身上状态照减半规则只有 1 回合，标记照 2 回合：规格写明三段不靠减速，减半的话当回合末就没了、隔回合的连斩永远接不上。
## w53 艾瑞塔「吞咒天罚」：毁灭弹主目标有诅咒且至少两名敌人站着 → 吃掉主目标全部诅咒，改打全体，加成按吃之前算。

static var _installed := false


static func install() -> void:
	if _installed:
		return
	_installed = true
	XTianqiWeakAffix.register("w14", Guanyu.new())
	XTianqiWeakAffix.register("w18", Xue.new())
	XTianqiWeakAffix.register("w28", Sangke.new())
	XTianqiWeakAffix.register("w49", Jifeng.new())
	XTianqiWeakAffix.register("w53", Airuita.new())


static func _p(key: String) -> Dictionary:
	var p = XTianqiWeakAffix.entry(key).get("params", {})
	return p if p is Dictionary else {}


static func _is(skill, ids) -> bool:
	if not (skill is Dictionary) or XBattleLogic.is_item(skill):
		return false
	var id := int(skill.get("id", 0))
	return (ids as Array).any(func(x): return int(x) == id) if ids is Array else int(ids) == id


static func _by(f: Dictionary, ids) -> bool:
	return (ids as Array).any(func(x): return str(int(x)) == str(f.get("skill", ""))) if ids is Array else str(int(ids)) == str(f.get("skill", ""))


## 招式拷贝：shape 写进 _tq_weak；ops 改 target 段的序列（XTianqiSkills._seq_edit）
static func _copy(skill: Dictionary, shape: Dictionary, ops := []) -> Dictionary:
	var c := skill.duplicate()
	c[XTianqiWeakAffix.SHAPE] = shape
	if not ops.is_empty() and c.get("yepSeq") is Dictionary:
		c.yepSeq = (c.yepSeq as Dictionary).duplicate(true)
		c.yepSeq["target"] = XTianqiSkills._seq_edit(c.yepSeq.get("target", []), ops)
	return c


static func _say(text: String) -> Dictionary:
	return XTianqiWeakAffix.say(text)


# ---- w14 关羽「偃月拖刀」 ----

class Guanyu:
	func root_skill(logic, f: Dictionary, _skill) -> void:
		var u = f.get("user")
		if not XTianqiWeakB2.wears(logic, u, "w14"):
			return
		var s := XTianqiWeakAffix.stock(logic, u, "w14")
		if int(s.get("left", 0)) > 0:
			s.left = 0  # 下一次主动出手就用掉，不论什么招
			f.w14 = true

	func reshape(_logic, f: Dictionary, _u, skill: Dictionary, targets: Array) -> Dictionary:
		if not bool(f.get("w14", false)) or not XTianqiWeakB1B._is(skill, XTianqiWeakB1B._p("w14").get("skills", [])):
			return {}
		return {"skill": XTianqiWeakB1B._copy(skill, {"force": ["target_hp_above", "target_hp_below"]}), "targets": targets,
			"logs": [XTianqiWeakB1B._say("偃月拖刀：此技能伤害 ×2！")]}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not XTianqiWeakB2.wears(logic, u, "w14") or str(f.get("skill", "")) != str(XBattleLogic.GUARD_SKILL) or not u.guarding or not logic.can_move(u):
			return []
		if not XTianqiWeakAffix.take_turn(logic, u, "w14"):
			return []
		XTianqiWeakAffix.stock(logic, u, "w14").left = int(XTianqiWeakB1B._p("w14").get("turns", 2))
		return [XTianqiWeakB1B._say("偃月拖刀：%s 拖刀蓄势" % XTianqiWeakB2._name(u))]

	func turn_end(logic) -> void:
		var a = XTianqiWeakB2._holder(logic, "w14")
		if a != null:
			var s := XTianqiWeakAffix.stock(logic, a, "w14")
			s.left = maxi(0, int(s.get("left", 0)) - 1)

	func badge(logic, b) -> String:
		return "拖刀" if XTianqiWeakB2.wears(logic, b, "w14") and int(XTianqiWeakAffix.stock(logic, b, "w14").get("left", 0)) > 0 else ""


# ---- w18 雪清寒「踏雪」 ----

## XTianqiSkills.end_action 掷追加前：戴着踏雪时冰锥雨不再追加落雪剑
static func drop_follow(logic, u, skill, cands: Array) -> Array:
	if not XTianqiWeakB2.wears(logic, u, "w18") or not _is(skill, _p("w18").get("snow", 0)):
		return cands
	var cast := int(_p("w18").get("cast", 0))
	return cands.filter(func(c): return int(c[0].get("id", 0)) != cast)


## 踏雪用的飞霜落雪剑：n 段，每段物攻、敏捷各 pct%，不看学了落雪舞那类拆段条件
static func snow_cast(a, n: int, pct: int) -> Dictionary:
	var rec: Dictionary = XTianqiWeakAffix.skill_view(XDB.rec("Skills", int(_p("w18").get("cast", 0))), a)
	return _copy(rec, {"stats": {"atk": pct / 100.0, "agi": pct / 100.0}, "skip": ["always"]}, [{"op": "drop_if", "match": ""}, {"op": "keep_effects", "n": n}])


static func _derive(logic, u, cast: Dictionary, targets: Array) -> Array:
	var gs := XTianqiSkills._fstore(logic)
	gs.depth = int(gs.get("depth", 0)) + 1
	var part: Array = XTianqiSkills._cast(logic, u, cast, targets)
	gs.depth = int(gs.depth) - 1
	return part


class Xue:
	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB2._holder(logic, "w18")
		if a == null:
			return []
		XTianqiWeakMarks.prune(logic, a, "w18")
		if not is_same(f.get("user"), a):
			return []
		var p := XTianqiWeakB1B._p("w18")
		if XTianqiWeakB1B._by(f, p.get("snow", 0)):
			var n := 0
			var seen := []
			for h in f.get("hits", []):
				if not seen.has(h.target):
					seen.append(h.target)
					if XTianqiWeakMarks.put(logic, a, "w18", h.target, int(p.get("turns", 3))):
						n += 1
			return [XTianqiWeakB1B._say("踏雪：%d 名敌人留下雪痕" % n)] if n > 0 else []
		if not XTianqiWeakB1B._by(f, p.get("swords", [])):
			return []
		var t = f.get("main")
		if t == null or XTianqiWeakAffix.hits_on(f, t) <= 0 or not XTianqiWeakMarks.has(logic, a, "w18", t):
			return []  # 没打中、没雪痕，或主目标已倒（雪痕随人摘掉）：不踏
		if not a.is_alive() or not XTianqiWeakAffix.take_turn(logic, a, "w18"):
			return []
		XTianqiWeakMarks.take(logic, a, "w18", t)
		var others := XTianqiWeakMarks.list(logic, a, "w18")
		var logs := [XTianqiWeakB1B._say("踏雪：踏碎 %s 的雪痕！" % XTianqiWeakB2._name(t))]
		var main := XTianqiWeakB1B.snow_cast(a, int(p.get("segs", 4)), int(p.get("main_pct", 60)))
		logs.append_array(XTianqiWeakB1B._derive(logic, a, main, [t]))
		others = others.filter(func(x): return XTianqiWeakAffix.legal(logic, x))
		if not others.is_empty() and a.is_alive():
			var splash := XTianqiWeakB1B.snow_cast(a, 1, int(p.get("splash_pct", 60)))
			logs.append_array(XTianqiWeakB1B._derive(logic, a, splash, others))
		XTianqiWeakMarks.prune(logic, a, "w18")
		return logs

	func turn_end(logic) -> void:
		var a = XTianqiWeakB2._holder(logic, "w18")
		if a != null:
			XTianqiWeakMarks.tick(logic, a, "w18")

	func badge(logic, b) -> String:
		var a = XTianqiWeakB2._holder(logic, "w18")
		var n := XTianqiWeakMarks.left(logic, a, "w18", b) if a != null and b is XEnemy else 0
		return "雪痕 %d" % n if n > 0 else ""


# ---- w28 桑克莱「战象分三砸」 ----

class Sangke:
	func reshape(logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		var p := XTianqiWeakB1B._p("w28")
		if not XTianqiWeakB1B._is(skill, p.get("skill", 0)) or XConfusion.confused(u):
			return {}
		var sid := int(p.get("state", 0))
		var pool: Array = logic.enemies.filter(func(e): return XTianqiWeakAffix.legal(logic, e) and e.is_state_affected(sid))
		if pool.is_empty():
			return {}
		var cap := int(p.get("max", 3))
		if pool.size() > cap:
			var top := pool.duplicate()
			top.sort_custom(func(x, y): return x.hp > y.hp)
			top.resize(cap)
			pool = pool.filter(func(e): return top.has(e))
		var shape := {"pool": pool.map(func(e): return e.get_instance_id()), "state": sid}
		# 原招 3 个目标各 4 段；1 人＝同一人列 3 份，2 人＝每人 6 段，3 人＝每人 4 段
		var list: Array = [pool[0], pool[0], pool[0]] if pool.size() == 1 else pool
		var ops: Array = [{"op": "add_effects", "n": 2}] if pool.size() == 2 else []
		return {"skill": XTianqiWeakB1B._copy(skill, shape, ops), "targets": list,
			"logs": [XTianqiWeakB1B._say("战象分三砸：十二段分砸 %d 名身中恶拳之敌" % pool.size())]}


## 行动序列每一段打之前：这一份招带分砸名单、t 已倒（或 0 血等收尾）→ 换名单里还站着、还带恶拳的人（取生命最高）；没有返回 null
static func seg_redirect(logic, skill: Dictionary, t):
	var sh = skill.get(XTianqiWeakAffix.SHAPE)
	if not (sh is Dictionary) or not sh.has("pool") or t == null or XTianqiWeakAffix.legal(logic, t):
		return null
	var best = null
	for e in logic.enemies:
		if (sh.pool as Array).has(e.get_instance_id()) and XTianqiWeakAffix.legal(logic, e) and e.is_state_affected(int(sh.state)) and (best == null or e.hp > best.hp):
			best = e
	return best


# ---- w49 疾风丸「致残太刀」 ----

## 连斩的 target 段去掉「比敏捷才有第三刀」那层判断，留下里面的刀
static func _open_third(seq: Array) -> Array:
	var out := []
	var inside := false
	for c in seq:
		var name := str(c[0])
		if name.begins_with("if target.agi"):
			inside = true
			continue
		if inside and name == "end":
			inside = false
			continue
		out.append(c)
	return out


class Jifeng:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		var p := XTianqiWeakB1B._p("w49")
		var t = f.get("main")
		if not XTianqiWeakB1B._is(skill, p.get("flurry", 0)) or not XTianqiWeakMarks.take(logic, u, "w49", t):
			return {}
		var c := XTianqiWeakB1B._copy(skill, {"pct": int(p.get("flurry_pct", 95)), "skip": ["agi_above_target"]})
		if c.get("yepSeq") is Dictionary:
			c.yepSeq = (c.yepSeq as Dictionary).duplicate(true)
			c.yepSeq["target"] = XTianqiWeakB1B._open_third(c.yepSeq.get("target", []))
		return {"skill": c, "targets": targets, "logs": [XTianqiWeakB1B._say("致残太刀：对致残的 %s 必成三段！" % XTianqiWeakB2._name(t))]}

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB2._holder(logic, "w49")
		if a == null:
			return []
		XTianqiWeakMarks.prune(logic, a, "w49")
		var p := XTianqiWeakB1B._p("w49")
		if not is_same(f.get("user"), a) or not XTianqiWeakB1B._by(f, p.get("draw", 0)):
			return []
		var names := []
		var seen := []
		for h in f.get("hits", []):
			var t = h.target
			if seen.has(t) or not (t is XEnemy) or not XTianqiWeakMarks.put(logic, a, "w49", t, int(p.get("turns", 2))):
				continue
			seen.append(t)
			names.append(XTianqiWeakB2._name(t))
			var sid := int(p.get("state", 0))
			var n := XTianqiWeakAffix.boss_turns(t, sid, int(p.get("turns", 2)))
			if sid > 0 and n > 0 and XTianqiCombat.foe_lands(logic, a, t, sid):
				logic._state_add(t, sid)
				if t.state_ids.has(sid):
					t.state_turns[sid] = n
		return [XTianqiWeakB1B._say("致残太刀：%s 致残" % "、".join(names))] if not names.is_empty() else []

	func turn_end(logic) -> void:
		var a = XTianqiWeakB2._holder(logic, "w49")
		if a != null:
			XTianqiWeakMarks.tick(logic, a, "w49")

	func badge(logic, b) -> String:
		var a = XTianqiWeakB2._holder(logic, "w49")
		return "致残" if a != null and b is XEnemy and XTianqiWeakMarks.has(logic, a, "w49", b) else ""


# ---- w53 艾瑞塔「吞咒天罚」 ----

class Airuita:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, _targets: Array) -> Dictionary:
		var p := XTianqiWeakB1B._p("w53")
		var t = f.get("main")
		if not XTianqiWeakB1B._is(skill, p.get("skill", 0)) or not (t is XEnemy):
			return {}
		var foes: Array = logic.enemies.filter(func(e): return XTianqiWeakAffix.legal(logic, e))
		var curses: Array = (p.get("states", []) as Array).map(func(x): return int(x)).filter(func(x): return t.is_state_affected(x))
		if curses.is_empty() or foes.size() < 2:
			return {}
		var mult := 1.0  # 加成按吃之前的主目标算，对所有目标一样（暗觞的上限也在这里读到）
		for c in XTianqiSkills.spec(int(skill.id)).get("damage", {}).get("conds", []):
			if str(c.get("if", "")) == "target_states_in":
				mult *= XTianqiSkills._cond(c, u, t)
		for id in curses:
			logic._state_remove(t, id)
		var cast := XTianqiWeakB1B._copy(skill, {"pct": int(p.get("pct", 45)), "mult": mult, "skip": ["target_states_in"]})
		cast.scope = 2
		return {"skill": cast, "targets": foes, "logs": [XTianqiWeakB1B._say("吞咒天罚：吞尽 %s 身上 %d 种诅咒，席卷全场！" % [XTianqiWeakB2._name(t), curses.size()])]}
