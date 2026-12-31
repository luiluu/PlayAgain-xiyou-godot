class_name XTianqiWeakB2A
extends RefCounted
## 【cc·T882·未经审查】天启篇弱者专属词条卡 2A（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第七节；核查报告/T589_v0.6复审）：打击面、逐段属性、场上标记。
## 七人：w6 吕布「辕门斩」、w19 安东尼「魔术戏法」、w30 西凉女帝「倾城一掷」、w55 橙「破伤风射线」、w66 娜莎「连环电」、w90 艾琳「三法·莫名剑术」、
## w91 宇智波·鼬「双龙」。地基在 XTianqiWeakAffix，敌人身上的计时标记在 XTianqiWeakMarks；数值在 weak_affix_table.json 各条的 b2a 里，条目默认关。
##
## 形态统一走 reshape（选完目标后换一份招式拷贝，拷贝里 _tq_weak 记改写），只认主动根；再次释放重放同一份拷贝，所以形态、点数、倍率沿用首放，
## 库存和标记只在主动根里动。三个共用挂点：
##   segment：行动序列每一条 ACTION EFFECT 之前，逐段换系数、属性、打谁（w6 w30 w90）；
##   out_mult：伤害的档位乘区，按目标给整数百分比（w55 炮火八成、w91 主次目标）；
##   trick：变招那一步，安东尼按幕次出，不掷。
##
## w6：至少两名敌人时，每一段开始前数一次场上：三名以上扫全体每人 many_pct%，两名每人 two_pct%，一名全力 one_pct%。开场只有一名照原样。
##   再次释放（词条、灭爸）照首放每一段的打法，不重新数。
## w19：三魔术固定 火→冰→电；冰、电每人魔攻×aoe_mpct%；挂上的异常多留 more 回合；演完三幕，下一次陨星风暴多一段、全落主目标（1 份）。
##   强制行动带出的那一遍（心法 6927 的再次释放）照上一幕，不往下翻。不会变招的 6928（心法 6925）：整条不生效（表里 ban）。
## w30：掷两枚骰子各打一段，每点 pip_pct%；上一次主动出手是飞花且两枚不同点，小的重掷一次；最后两枚同点，对主目标追一段 echo_pct%。
## w55：坏死光线挂上坏死 → 伤口（turns 回合，坏死先没了也在）；炮火打带伤口的只有 100−cut%，少掉的记进伤口；坏死光线再打中 → 一次打出 ×(100+bonus)%，
##   不超过物攻×cap，不再吃暴击和加伤。
## w66：电球术打中、还有别的敌人 → 本招每段 ball_pct% 且没有「神雷落九天」的加成，收尾时传给另外至多 arcs 名（正麻痹的优先），传到的有人麻痹再弹回一段。
## w90：莫名剑法三段依次 els 的属性，打中留「三色剑意」；带着它放光暗交织改成三段各承一色。只换招式本身的属性（不算转属），仍打物防。
## w91：两条龙在 within 回合内先后放：后一条主目标 main_pct%、其余 side_pct%；水龙后到，主目标的冰冷换成 −20% 那一档，回合照原来的，首领身上至少 cold_boss 回合。

const KEYS := {6: "w6", 19: "w19", 30: "w30", 55: "w55", 66: "w66", 90: "w90", 91: "w91"}
const FORM := "b2a"  # _tq_weak 里记是谁的形态

static var _installed := false


static func install() -> void:
	if _installed:
		return
	_installed = true
	XTianqiWeakAffix.register("w6", Lvbu.new())
	XTianqiWeakAffix.register("w19", Andongni.new())
	XTianqiWeakAffix.register("w30", Nvdi.new())
	XTianqiWeakAffix.register("w55", Cheng.new())
	XTianqiWeakAffix.register("w66", Nasha.new())
	XTianqiWeakAffix.register("w90", Ailin.new())
	XTianqiWeakAffix.register("w91", You.new())


## 这个人此刻带着生效的 key（角色卡开着、前置满足）
static func wears(logic, a, key: String) -> bool:
	return a is XActor and logic != null and XTianqiWeakAffix.active_keys(logic, a).has(key) and XTianqiSkills.cards_on(logic.state) \
		and XTianqiWeakAffix.prereq(a, XTianqiWeakAffix.entry(key))


static func holder(logic, key: String):
	if logic == null:
		return null
	for a in logic.actors:
		if wears(logic, a, key):
			return a
	return null


static func p(key: String, name: String):
	return XTianqiWeakAffix.entry(key).get("b2a", {}).get(name, 0)


static func pi(key: String, name: String) -> int:
	return int(p(key, name))


static func listed(key: String, name: String, id: int) -> bool:
	return (p(key, name) as Array).any(func(x): return int(x) == id)


static func _id(skill) -> int:
	return int(skill.get("id", 0)) if skill is Dictionary and not XBattleLogic.is_item(skill) else 0


## 这一根放出去的是不是 ids 里的招
static func _by(f: Dictionary, key: String, name: String) -> bool:
	return bool(f.get("b2a_cast", false)) and listed(key, name, int(str(f.get("skill", "0"))))


static func foes(logic) -> Array:
	return logic.enemies.filter(func(e): return XTianqiWeakAffix.legal(logic, e))


static func _say(text: String) -> Dictionary:
	return XTianqiWeakAffix.say(text)


static func _name(b) -> String:
	return XTianqiWeakB2._name(b)


## 拷贝里记人用实例号：伤害模块只收纯数值的招式，放战斗者对象整次伤害算不出来
static func _uid(b) -> int:
	return int(b.get_instance_id()) if b != null else 0


## 改写过的拷贝：shape 写进 _tq_weak
static func _copy(skill: Dictionary, key: String, shape := {}) -> Dictionary:
	var c := skill.duplicate()
	var sh: Dictionary = shape.duplicate()
	sh[FORM] = key
	c[XTianqiWeakAffix.SHAPE] = sh
	return c


## 逐段的拷贝：换系数、属性、范围（没写的不动）
static func _seg(skill: Dictionary, o: Dictionary) -> Dictionary:
	var c := skill.duplicate()
	var sh: Dictionary = (c.get(XTianqiWeakAffix.SHAPE, {}) as Dictionary).duplicate()
	if o.has("stats"):
		sh.stats = o.stats
	c[XTianqiWeakAffix.SHAPE] = sh
	if o.has("el"):
		c.damage = (c.damage as Dictionary).duplicate()
		c.damage.elementId = int(o.el)
	if o.has("scope"):
		c.scope = int(o.scope)
	return c


## 这一招的主目标：首领优先，再挑预演最高的（同全体招主副分算没指定时的规则）
static func _main(logic, u, skill: Dictionary, targets: Array):
	var pool := []
	for t in targets:
		if not pool.has(t) and XTianqiWeakAffix.legal(logic, t):
			pool.append(t)
	return null if pool.is_empty() else (pool[0] if pool.size() == 1 else XTianqiSkills.main_default(logic, u, skill, pool))


# ---- 共用挂点 ----

## XActionSequence._action_effect 每条开头：[] 不改，或 [这一段的招, 这一段打谁]
static func segment(seq, sk: Dictionary, list: Array) -> Array:
	var sh = seq.skill.get(XTianqiWeakAffix.SHAPE)
	if not (sh is Dictionary) or not sh.has(FORM):
		return []
	var i := int(seq.get_meta("b2a_i", 0))
	seq.set_meta("b2a_i", i + 1)
	match str(sh[FORM]):
		"w6":
			return _seg_lvbu(seq.logic, sh, sk, list, i)
		"w30":
			var dice: Array = sh.dice
			i %= 3 if dice[0] == dice[1] else 2
			if i < 2:
				return [_seg(sk, {"stats": {"atk": int(dice[i]) * pi("w30", "pip_pct") / 100.0}}), list]
			return [_seg(sk, {"stats": {"atk": pi("w30", "echo_pct") / 100.0}}), foes(seq.logic).filter(func(e): return _uid(e) == int(sh.main))]
		"w90":
			var at := i % int(sh.n)
			var o := {"el": int((p("w90", "els") as Array)[at])}
			if sh.has("cuts"):
				o.stats = {"atk": int((sh.cuts as Array)[at]) / 100.0}
			return [_seg(sk, o), list]
	return []


## XDamage 的档位乘区：形态按目标给的整数百分比（没换形态恒 1）
static func out_mult(item: Dictionary, b) -> float:
	if not item.has(XTianqiWeakAffix.SHAPE):
		return 1.0
	var sh = item[XTianqiWeakAffix.SHAPE]
	if not (sh is Dictionary) or not sh.has(FORM):
		return 1.0
	match str(sh[FORM]):
		"w55":
			return (100 - int(sh.cut)) / 100.0 if (sh.wounded as Array).has(_uid(b)) else 1.0
		"w91":
			return int(sh.main_pct if int(sh.main) == _uid(b) else sh.side_pct) / 100.0
	return 1.0


## 这一段是不是娜莎传出去的电：不判麻痹（被动的附加状态、雷电的元素效果都不掷）。只认招式拷贝上的记号，传电途中别人还手的照常
static func is_arc(skill) -> bool:
	if not (skill is Dictionary):
		return false
	var sh = skill.get(XTianqiWeakAffix.SHAPE)
	return sh is Dictionary and bool(sh.get("arc", false))


# ---- w6 吕布「辕门斩」 ----

## 首放：每段数一次人，记下这一段的打法；再放（词条、灭爸）照记下的打
static func _seg_lvbu(logic, sh: Dictionary, sk: Dictionary, list: Array, i: int) -> Array:
	var all := foes(logic)
	var plan: Array = sh.plan
	var n := 0
	if XTianqiWeakAffix.kind(logic) != XTianqiWeakAffix.ROOT:
		n = int(plan[i % plan.size()]) if not plan.is_empty() else 1
	else:
		n = mini(3, all.size())
		plan.append(maxi(1, n))
	if n <= 1:
		var one: Array = list.filter(func(t): return XTianqiWeakAffix.legal(logic, t))
		return [_seg(sk, {"stats": {"atk": pi("w6", "one_pct") / 100.0}}), one if not one.is_empty() else all.slice(0, 1)]
	return [_seg(sk, {"stats": {"atk": pi("w6", "many_pct" if n >= 3 else "two_pct") / 100.0}, "scope": 2}), all]


## XTianqiSkills.end_action：灭爸再放鬼神连环击时照首放的打法
static func follow_form(logic, u, cast: Dictionary) -> Dictionary:
	if not XTianqiWeakAffix._active(logic):
		return cast
	var f := XTianqiWeakAffix._frame(logic)
	if f.has("w6") and is_same(f.user, u) and int(f.w6.id) == int(cast.get("id", 0)):
		return f.w6
	return cast


class Lvbu:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB2A.wears(logic, u, "w6") or not XTianqiWeakB2A.listed("w6", "skills", XTianqiWeakB2A._id(skill)) or XConfusion.confused(u) or XTianqiWeakB2A.foes(logic).size() < 2:
			return {}
		f.w6 = XTianqiWeakB2A._copy(skill, "w6", {"plan": []})
		return {"skill": f.w6, "targets": targets, "logs": [XTianqiWeakB2A._say("辕门斩：横扫全场！")]}


# ---- w19 安东尼「魔术戏法」 ----

const ACT_NAMES := ["火", "冰", "电"]


## execute 的变招那一步：安东尼的三魔术按幕次出。{}＝不管，照原来掷。forcing：强制行动带出的那一遍照上一幕。
## 这里只定这一招出哪一幕；翻幕、记陨星在 Andongni.root_skill（过了封印、付费才算放出来）
static func trick(logic, u, skill: Dictionary, forcing: bool) -> Dictionary:
	if not wears(logic, u, "w19") or not listed("w19", "fire", _id(skill)) or XConfusion.confused(u):  # 混乱时打的可能是队友：照原来掷，不翻幕、不得陨星
		return {}
	var f := XTianqiWeakAffix._frame(logic)
	if f.is_empty() or XTianqiWeakAffix.kind(logic) != XTianqiWeakAffix.ROOT or not is_same(f.user, u) or f.has("w19"):
		return {}
	var s := XTianqiWeakAffix.stock(logic, u, "w19")
	var act := int(s.get("last", 0)) if forcing else int(s.get("act", 0))
	f.w19 = act
	f.w19_turn = not forcing
	return skill if act == 0 else XTianqiWeakAffix.skill_view(XDB.rec("Skills", int((p("w19", "others") as Array)[act - 1])), u)


class Andongni:
	func root_skill(logic, f: Dictionary, _skill) -> void:
		if not bool(f.get("w19_turn", false)):
			return
		f.w19_turn = false
		var s := XTianqiWeakAffix.stock(logic, f.user, "w19")
		s.last = int(f.w19)
		s.act = (int(f.w19) + 1) % XTianqiWeakB2A.ACT_NAMES.size()
		if int(f.w19) == XTianqiWeakB2A.ACT_NAMES.size() - 1:
			s.finale = true  # 三幕演完；只留 1 份

	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB2A.wears(logic, u, "w19"):
			return {}
		var id := XTianqiWeakB2A._id(skill)
		if f.has("w19") and int(f.w19) > 0:
			return {"skill": XTianqiWeakB2A._copy(skill, "w19", {"stats": {"mat": XTianqiWeakB2A.pi("w19", "aoe_mpct") / 100.0}}), "targets": targets, "logs": []}
		var s := XTianqiWeakAffix.stock(logic, u, "w19")
		if id != XTianqiWeakB2A.pi("w19", "storm") or not bool(s.get("finale", false)) or targets.is_empty() or XConfusion.confused(u):
			return {}
		s.finale = false
		var main = XTianqiWeakB2A._main(logic, u, skill, targets if logic.guide_layers_changed else XTianqiWeakB2A.foes(logic))
		if main == null:
			return {}
		var list := []
		for i in targets.size() + XTianqiWeakB2A.pi("w19", "extra"):
			list.append(main)
		return {"skill": skill, "targets": list, "logs": [XTianqiWeakB2A._say("魔术戏法：三幕既毕，陨星尽数坠向 %s！" % XTianqiWeakB2A._name(main))]}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not f.has("w19") or not XTianqiWeakB2A.wears(logic, u, "w19"):
			return []
		var sid := int((XTianqiWeakB2A.p("w19", "states") as Array)[int(f.w19)])
		var seen := []
		for h in f.get("hits", []):
			if not seen.has(h.target) and h.added.has(sid):  # 这一次真挂上的才续；原来就有、这次没挂上的不动
				seen.append(h.target)
				XTianqiWeakAffix.extend_state(logic, h.target, sid, XTianqiWeakB2A.pi("w19", "more"))
		return []

	func badge(logic, b) -> String:
		if not XTianqiWeakB2A.wears(logic, b, "w19"):
			return ""
		var s := XTianqiWeakAffix.stock(logic, b, "w19")
		return "下一幕 %s%s" % [XTianqiWeakB2A.ACT_NAMES[int(s.get("act", 0))], " 陨星+1" if bool(s.get("finale", false)) else ""]


# ---- w30 西凉女帝「倾城一掷」 ----

## 全体那一条 ACTION EFFECT 打 n 遍
static func _whole_times(skill: Dictionary, n: int) -> void:
	if not (skill.get("yepSeq") is Dictionary):
		return
	skill.yepSeq = (skill.yepSeq as Dictionary).duplicate()
	var out := []
	for c in skill.yepSeq.get("whole", []):
		out.append(c)
		if str(c[0]).to_upper() == "ACTION EFFECT":
			for i in n - 1:
				out.append(["wait", ["20"]])
				out.append(c)
	skill.yepSeq["whole"] = out


class Nvdi:
	func root_skill(logic, f: Dictionary, skill) -> void:
		var u = f.get("user")
		if not XTianqiWeakB2A.wears(logic, u, "w30"):
			return
		f.w30_hot = int(XTianqiWeakAffix.stock(logic, u, "w30").get("last", 0)) == XTianqiWeakB2A.pi("w30", "flower")
		XTianqiWeakAffix.stock(logic, u, "w30").last = XTianqiWeakB2A._id(skill)

	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB2A.wears(logic, u, "w30") or not XTianqiWeakB2A.listed("w30", "skills", XTianqiWeakB2A._id(skill)) or targets.is_empty() or XConfusion.confused(u):
			return {}
		var d := [logic._int(1, 6, "weak_dice"), logic._int(1, 6, "weak_dice")]
		var text := "倾城一掷：掷出 %d 点与 %d 点" % d
		if bool(f.get("w30_hot", false)) and d[0] != d[1]:
			var low := 0 if d[0] < d[1] else 1
			d[low] = logic._int(1, 6, "weak_dice")
			text += "，较小一枚重掷为 %d 点" % d[low]
		var twin: bool = d[0] == d[1]
		var c := XTianqiWeakB2A._copy(skill, "w30", {"dice": d, "main": XTianqiWeakB2A._uid(XTianqiWeakB2A._main(logic, u, skill, targets))})
		XTianqiWeakB2A._whole_times(c, 3 if twin else 2)
		return {"skill": c, "targets": targets, "logs": [XTianqiWeakB2A._say(text + ("，同点再追一击！" if twin else ""))]}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if u is XActor and u.guarding and str(f.get("skill", "")) == str(XBattleLogic.GUARD_SKILL) and XTianqiWeakB2A.wears(logic, u, "w30"):
			XTianqiWeakAffix.stock(logic, u, "w30").last = 0  # 防御不走 root_skill，也算隔了一手
		return []

	func badge(logic, b) -> String:
		return "可重掷" if XTianqiWeakB2A.wears(logic, b, "w30") and int(XTianqiWeakAffix.stock(logic, b, "w30").get("last", 0)) == XTianqiWeakB2A.pi("w30", "flower") else ""


# ---- w55 橙「破伤风射线」 ----

static func _sums(logic, a) -> Dictionary:
	var s := XTianqiWeakAffix.stock(logic, a, "w55")
	if not s.has("sum"):
		s["sum"] = {}
	return s["sum"]


## 炸开的上限：按「物攻×cap 一段、不暴击」预演出来的数，再按与实际出伤同口径乘后置倍率（只读不触发受击副作用）
static func burst_cap(logic, a, t) -> float:
	var c := _copy(XDB.rec("Skills", pi("w55", "ray")), "", {"stats": {"atk": pi("w55", "cap")}})
	var v := maxf(0.0, XDamage.preview_hit(c, a, t, {"tianqi_logic": logic, "vars": logic.vars()}))
	if v <= 0.0:
		return 0.0
	v = XTianqiXinmoTraits.hp_damage(logic, a, t, v)
	v *= XTianqiWarAlien.clash_mult(logic)
	v = XTianqiRewards.hp_damage(logic, a, t, v)
	v = XTianqiQiyinRule.hp_damage(logic, a, t, v)
	return floorf(v)


class Cheng:
	func root_skill(_logic, f: Dictionary, _skill) -> void:
		f.b2a_cast = true

	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB2A.wears(logic, u, "w55") or not XTianqiWeakB2A.listed("w55", "guns", XTianqiWeakB2A._id(skill)):
			return {}
		var hurt: Array = targets.filter(func(t): return XTianqiWeakMarks.has(logic, u, "w55", t))
		if hurt.is_empty():
			return {}
		f.w55 = hurt
		return {"skill": XTianqiWeakB2A._copy(skill, "w55", {"wounded": hurt.map(XTianqiWeakB2A._uid), "cut": XTianqiWeakB2A.pi("w55", "cut_pct")}), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB2A.holder(logic, "w55")
		if a == null:
			return []
		XTianqiWeakMarks.prune(logic, a, "w55")
		var sums := XTianqiWeakB2A._sums(logic, a)
		for t in sums.keys():
			if not XTianqiWeakMarks.has(logic, a, "w55", t):
				sums.erase(t)
		if not is_same(f.get("user"), a):
			return []
		var cut := XTianqiWeakB2A.pi("w55", "cut_pct")
		if f.has("w55"):
			for h in f.get("hits", []):
				if f.w55.has(h.target) and XTianqiWeakMarks.has(logic, a, "w55", h.target):
					sums[h.target] = float(sums.get(h.target, 0.0)) + maxf(0.0, h.hp) * cut / (100.0 - cut)
			return []
		if not XTianqiWeakB2A._by(f, "w55", "rays"):
			return []
		var logs := []
		var seen := []
		for h in f.get("hits", []):
			var t = h.target
			if seen.has(t):
				continue
			seen.append(t)
			var sum := float(sums.get(t, 0.0))
			sums.erase(t)
			if XTianqiWeakMarks.take(logic, a, "w55", t) and sum > 0.0:
				var v := minf(floorf(sum * (100 + XTianqiWeakB2A.pi("w55", "bonus_pct")) / 100.0), XTianqiWeakB2A.burst_cap(logic, a, t))
				logs.append(XTianqiWeakB2A._say("破伤风射线：%s 的伤口炸开！" % XTianqiWeakB2A._name(t)))
				var sk: Dictionary = XDB.rec("Skills", XTianqiWeakB2A.pi("w55", "ray")).duplicate()
				sk["_folded_damage"] = true
				logs.append(logic.horseman_strike(a, t, sk, v, false))
			if XTianqiWeakAffix.legal(logic, t) and t.is_state_affected(XTianqiWeakB2A.pi("w55", "state")):
				XTianqiWeakMarks.put(logic, a, "w55", t, XTianqiWeakB2A.pi("w55", "turns"))
		return logs

	func turn_end(logic) -> void:
		var a = XTianqiWeakB2A.holder(logic, "w55")
		if a != null:
			XTianqiWeakMarks.tick(logic, a, "w55")

	func badge(logic, b) -> String:
		var a = XTianqiWeakB2A.holder(logic, "w55")
		var n := XTianqiWeakMarks.left(logic, a, "w55", b) if a != null and b is XEnemy else 0
		return "伤口 %d" % n if n > 0 else ""


# ---- w66 娜莎「连环电」 ----

static func numb(b) -> bool:
	return (p("w66", "numb") as Array).any(func(x): return b.is_state_affected(int(x)))


## 传出去的一段：不带「神雷落九天」、不带原招附带的公共事件；雷法天下第一的加成照吃
static func arc_cast(a, mpct: int) -> Dictionary:
	var c := _copy(XTianqiWeakAffix.skill_view(XDB.rec("Skills", pi("w66", "ball")), a), "w66", {"stats": {"mat": mpct / 100.0}, "drop_need": p("w66", "drop_need"), "arc": true})
	c.effects = []
	if c.get("yepSeq") is Dictionary:
		c.yepSeq = (c.yepSeq as Dictionary).duplicate()
		c.yepSeq["target"] = XTianqiSkills._seq_edit(c.yepSeq.get("target", []), [{"op": "drop_if", "match": ""}, {"op": "keep_effects", "n": 1}])
	return c


static func _arc(logic, a, mpct: int, targets: Array) -> Array:
	return XTianqiWeakB1B._derive(logic, a, arc_cast(a, mpct), targets)


class Nasha:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB2A.wears(logic, u, "w66") or XTianqiWeakB2A._id(skill) != XTianqiWeakB2A.pi("w66", "ball") or targets.is_empty() or XConfusion.confused(u):
			return {}
		if XTianqiWeakB2A.foes(logic).all(func(e): return is_same(e, targets[0])):
			return {}
		f.w66 = targets[0]
		return {"skill": XTianqiWeakB2A._copy(skill, "w66", {"pct": XTianqiWeakB2A.pi("w66", "ball_pct"), "drop_need": XTianqiWeakB2A.p("w66", "drop_need")}), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var a = f.get("user")
		if not f.has("w66") or not XTianqiWeakB2A.wears(logic, a, "w66") or XTianqiWeakAffix.hits_on(f, f.w66) <= 0:
			return []
		var others: Array = XTianqiWeakB2A.foes(logic).filter(func(e): return not is_same(e, f.w66))
		var list: Array = (others.filter(XTianqiWeakB2A.numb) + others.filter(func(e): return not XTianqiWeakB2A.numb(e))).slice(0, XTianqiWeakB2A.pi("w66", "arcs"))
		if list.is_empty():
			return []
		var numbed := list.filter(XTianqiWeakB2A.numb)
		var logs := [XTianqiWeakB2A._say("连环电：电流窜向 %s" % "、".join(list.map(XTianqiWeakB2A._name)))]
		logs.append_array(XTianqiWeakB2A._arc(logic, a, XTianqiWeakB2A.pi("w66", "arc_mpct"), list))
		# 麻痹的那名真挨上了才弹：躲开的不算
		var back := logs.any(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a) and numbed.any(func(e): return is_same(e, l.get("target"))) \
			and not bool(l.get("missed", false)) and not bool(l.get("evaded", false)) and not bool(l.get("reflected", false)))
		if back and a.is_alive() and XTianqiWeakAffix.legal(logic, f.w66):
			logs.append(XTianqiWeakB2A._say("连环电：借麻痹之躯弹回 %s" % XTianqiWeakB2A._name(f.w66)))
			logs.append_array(XTianqiWeakB2A._arc(logic, a, XTianqiWeakB2A.pi("w66", "back_mpct"), [f.w66]))
		return logs


# ---- w90 艾琳「三法·莫名剑术」 ----

class Ailin:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB2A.wears(logic, u, "w90"):
			return {}
		var id := XTianqiWeakB2A._id(skill)
		var n: int = (XTianqiWeakB2A.p("w90", "els") as Array).size()
		if id == XTianqiWeakB2A.pi("w90", "sword"):
			f.w90 = true
			return {"skill": XTianqiWeakB2A._copy(skill, "w90", {"n": n}), "targets": targets, "logs": []}
		var s := XTianqiWeakAffix.stock(logic, u, "w90")
		if id != XTianqiWeakB2A.pi("w90", "weave") or not bool(s.get("tri", false)):
			return {}
		s.tri = false
		var c := XTianqiWeakB2A._copy(skill, "w90", {"n": n, "cuts": XTianqiWeakB2A.p("w90", "cuts")})
		if c.get("yepSeq") is Dictionary:
			c.yepSeq = (c.yepSeq as Dictionary).duplicate()
			c.yepSeq["target"] = XTianqiSkills._seq_edit(c.yepSeq.get("target", []), [{"op": "add_effects", "n": 1}])
		return {"skill": c, "targets": targets, "logs": [XTianqiWeakB2A._say("三色剑意：光、暗与剑锋各承一色！")]}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not bool(f.get("w90", false)) or (f.hits as Array).is_empty() or not XTianqiWeakB2A.wears(logic, u, "w90"):
			return []
		XTianqiWeakAffix.stock(logic, u, "w90").tri = true
		return []

	func badge(logic, b) -> String:
		return "三色剑意" if XTianqiWeakB2A.wears(logic, b, "w90") and bool(XTianqiWeakAffix.stock(logic, b, "w90").get("tri", false)) else ""


# ---- w91 宇智波·鼬「双龙」 ----

## 还能接上的前一条龙：{id, left 还剩几回合}；{}＝没有
static func dragon(logic, a) -> Dictionary:
	var s := XTianqiWeakAffix.stock(logic, a, "w91")
	var left := int(s.get("turn", -99)) + pi("w91", "within") - int(logic.turn)
	return {"id": int(s.id), "left": left} if int(s.get("id", 0)) > 0 and left >= 0 else {}


class You:
	func root_skill(_logic, f: Dictionary, _skill) -> void:
		f.b2a_cast = true

	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		var id := XTianqiWeakB2A._id(skill)
		if not XTianqiWeakB2A.wears(logic, u, "w91") or not XTianqiWeakB2A.listed("w91", "dragons", id) or XConfusion.confused(u):
			return {}
		var d := XTianqiWeakB2A.dragon(logic, u)
		if d.is_empty() or d.id == id:
			return {}
		var main = XTianqiWeakB2A._main(logic, u, skill, targets)
		if main == null:
			return {}
		f.w91 = main
		var c := XTianqiWeakB2A._copy(skill, "w91", {"main": XTianqiWeakB2A._uid(main), "main_pct": XTianqiWeakB2A.pi("w91", "main_pct"), "side_pct": XTianqiWeakB2A.pi("w91", "side_pct")})
		return {"skill": c, "targets": targets, "logs": [XTianqiWeakB2A._say("双龙合流，直取 %s！" % XTianqiWeakB2A._name(main))]}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not XTianqiWeakB2A.wears(logic, u, "w91") or not XTianqiWeakB2A._by(f, "w91", "dragons"):
			return []
		var s := XTianqiWeakAffix.stock(logic, u, "w91")
		if not f.has("w91"):
			s.id = int(str(f.skill))
			s.turn = int(logic.turn)
			return []
		s.id = 0  # 一对只收束一次，之后重新计
		var t = f.w91
		var from := XTianqiWeakB2A.pi("w91", "cold_from")
		var to := XTianqiWeakB2A.pi("w91", "cold_to")
		if int(str(f.skill)) != XTianqiWeakB2A.pi("w91", "water") or XTianqiWeakAffix.hits_on(f, t) <= 0 or not XTianqiWeakAffix.legal(logic, t) or not t.is_state_affected(from):
			return []
		var had: int = int(t.state_turns.get(to, 0)) if t.is_state_affected(to) else 0
		var n := maxi(had, int(t.state_turns.get(from, 0)))
		if t is XEnemy and XTianqiCombat.boss_or(t, t.boss_difficulty_boss):
			n = maxi(n, XTianqiWeakB2A.pi("w91", "cold_boss"))  # 首领减半后只剩 1 回合等于没用，合流的这一下也留 2 回合（同致残的记号）
		if XTianqiCombat.foe_lands(logic, u, t, to):
			logic._state_add(t, to)
		if not t.is_state_affected(to):
			return []  # 这一档免疫：留着原来的
		t.state_turns[to] = n
		logic._state_remove(t, from)
		return [XTianqiWeakB2A._say("水龙后至，%s 寒意更沉" % XTianqiWeakB2A._name(t))]

	func badge(logic, b) -> String:
		if not XTianqiWeakB2A.wears(logic, b, "w91"):
			return ""
		var d := XTianqiWeakB2A.dragon(logic, b)
		return "" if d.is_empty() else "待%s %d" % ["火龙" if d.id == XTianqiWeakB2A.pi("w91", "water") else "水龙", d.left]
