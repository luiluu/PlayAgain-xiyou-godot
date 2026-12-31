class_name XTianqiWeakB3A
extends RefCounted
## 【cc·T905·未经审查】天启篇弱者专属词条卡 3A（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第八节；核查报告/T589_v0.6复审）。
## 六人：w15 张飞「一夫当关」、w26 曼德斯「匿影术」、w60 马宝国「接化发」、w64 杰诺「领袖精神」、w72 阿语「替身仪式」、w83 荒天弟「至尊骨」。
## 地基在 XTianqiWeakAffix（作用域、根、次数、引导标签、角标出口）；数值在 weak_affix_table.json 各条的 b3a 里，条目默认关。都要角色卡开着（cards_on）。
##
## 敌人选目标只在 XTianqiWeakAffix._guide_targets 里动（可引导的单体招、没被嘲讽三层约束、不是强制行动、敌人没混乱）：
##   before_guide：张飞挂的标签由他收尾时挂（mark_guide，本回合有效）；杰诺、阿语的替身、荒天弟按此刻在不在引导现挂现摘，
##     中途来的敌人也认，昏迷醒了、转化没了、过了两回合当场停。几个人同时引导取出战栏靠前的（地基）。
##   divert：没人引导时才走——先「别选他」（曼德斯藏着就在别的队友里重选一个），再「接第一记」（马宝国）。
## 只认真执行了的行动（XTianqiWeakB5A.ran），本人混乱、魅惑、愤怒时照原招打、专属不动（XTianqiWeakB5A.acting）。
## 「被打中」＝敌人主动那一根的直接命中，多段只算一次（XTianqiWeakAffix.hits_on）；反击、再次释放、追加、持续伤害都不算。
## w15：怒吼减威走 reshape；打中的敌人本回合可引导单体招只打他，每这样打中一次回 tp。
## w26：飞身刺杀（含变成信念一击的）收尾藏住，turns 个回合末内有效；挨了打露馅；下一次真出招用掉，整招必暴（crit_verdict）。场上只剩他不藏也不必暴。
## w60：受击率 ×3 是角色自带特性（不在光明磊落那条技能里），aggro 按数据库里的数除掉；接的人记在这一根，敌人整根打完再还手。
## w64：狂攻末尾无条件回 30% 生命（没学圣血伐天也回，原样如此），reshape 拿掉，等眩晕 234 到期、人还活着再回（净化不掉，T1012）。眩晕没挂上、敌人已经打光：当场回。
## w72：替身＝身上还有转化 969 的那名队友；魇惧 966 对首领也留 2 回合（折成 1 回合，当回合末就没了，她用不上；同卡 5A 冻疮、豹魂的定法）。
## w83：前 last 回合、学了造化不灭经、身上还有不灭 193 时引导，金璇波纹功给的反击、魔法反射同时扣掉（still_cut）；
##   本场第一次荒芜剑诀按宝骨份数多打几段（尾段另一份系数，XTianqiWeakC2B.seg_view），一份没有也算用过。

const DYNAMIC := ["w64", "w72", "w83"]  # 现挂现摘的三条

static var _installed := false


static func install() -> void:
	if _installed:
		return
	_installed = true
	XTianqiWeakAffix.register("w15", Zhang.new())
	XTianqiWeakAffix.register("w26", Mande.new())
	XTianqiWeakAffix.register("w60", Ma.new())
	XTianqiWeakAffix.register("w64", Jienuo.new())
	XTianqiWeakAffix.register("w72", Ayu.new())
	XTianqiWeakAffix.register("w83", Huang.new())


static func _n(key: String, name: String) -> int:
	return int(XTianqiWeakAffix.entry(key).get("b3a", {}).get(name, 0))


static func _stock(logic, a, key: String) -> Dictionary:
	return XTianqiWeakAffix.stock(logic, a, key)


static func _say(text: String) -> Dictionary:
	return XTianqiWeakAffix.say(text)


static func _name(b) -> String:
	return XTianqiWeakB2._name(b)


## 场上戴着这一条的本人；没有＝null
static func holder(logic, key: String):
	if not XTianqiWeakAffix._active(logic):
		return null
	for a in logic.actors:
		if XTianqiWeakB5A.wears(logic, a, key):
			return a
	return null


## 这一根真执行的是不是 u 自己主动放的那一招（id），没混乱
static func _did(logic, f: Dictionary, a, key: String, id: int) -> bool:
	return is_same(f.get("user"), a) and XTianqiWeakB5A.ran(f) and not bool(f.get("b3a_item", false)) and str(f.get("skill", "")) == str(id) and XTianqiWeakB5A.acting(logic, a, key)


## 这一根是敌人打的，打中了 b
static func _struck_by_foe(f: Dictionary, b) -> bool:
	return f.get("user") is XEnemy and b != null and XTianqiWeakAffix.hits_on(f, b) > 0


static func _mates(logic, a) -> Array:
	return logic.actors.filter(func(x): return not is_same(x, a) and XTianqiWeakAffix.legal(logic, x))


# ---- 敌人选目标（XTianqiWeakAffix._guide_targets） ----

## 数引导标签之前：现挂现摘的三条对这个敌人对一遍；本人卸下、倒下的旧标签一起摘
static func before_guide(logic, u) -> void:
	if not (u is XEnemy) or not XTianqiWeakAffix._active(logic):
		return
	XTianqiWeakAffix._frame(logic).b3a_single = true  # 这一根是可引导的单体招（张飞回 TP 认它）
	var now := {}
	for key in DYNAMIC:
		now[key] = guider(logic, key)
	var old: Dictionary = XTianqiWeakAffix._store(logic).marks.get(u, {})
	for g in old.keys():
		var k := str(old[g])
		if now.has(k) and not is_same(now[k], g) or k == "w15" and not XTianqiWeakB5A.wears(logic, g, "w15"):
			old.erase(g)
	for key in DYNAMIC:
		if now[key] != null and not old.has(now[key]):
			XTianqiWeakAffix.mark_guide(logic, u, now[key], key)


## 这一条此刻把单体招引给谁；没有＝null
static func guider(logic, key: String):
	var a = holder(logic, key)
	if a == null:
		return null
	match key:
		"w64":
			return a if bool(_stock(logic, a, key).get("wait", false)) and a.state_ids.has(_n(key, "stun")) else null
		"w72":
			return stand_in(logic, a)
		"w83":
			return a if standing(logic, a) else null
	return null


## 没人引导时：先别选藏着的曼德斯，再由马宝国接本回合第一记。返回最终打谁
static func divert(logic, u, skill, orig):
	if not (u is XEnemy) or not (orig is XActor):
		return orig
	var t = orig
	if hidden(logic, t):
		var others := _mates(logic, t)
		if not others.is_empty():
			t = logic._random_target(others, u, skill)
	var m = holder(logic, "w60")
	if m == null or is_same(m, t) or not XTianqiWeakAffix.legal(logic, m) or not logic.can_move(m) or XConfusion.confused(m) or not XTianqiWeakAffix.take_turn(logic, m, "w60"):
		return t
	var f := XTianqiWeakAffix._frame(logic)
	f.w60 = t
	f.guide = {"guider": m, "orig": t, "active": true, "reverted": false}
	return m


# ---- 别处的薄入口 ----

## XBattleLogic.item_cri：1＝这一招整招必暴（曼德斯没露馅），0＝不管。追加、再次释放跟着主招；反击、专属派生照旧随机
static func crit_verdict(logic, u) -> int:
	if not (u is XActor) or int(u.actor_id) != 26:
		return 0
	var f := XTianqiWeakAffix._frame(logic) if XTianqiWeakAffix._active(logic) else {}
	return 1 if bool(f.get("w26", false)) and is_same(f.user, u) and XTianqiWeakAffix.kind(logic) in [XTianqiWeakAffix.ROOT, XTianqiWeakAffix.FOLLOW, XTianqiWeakAffix.RECAST] else 0


## XActor.sparam(0)：马宝国戴着时去掉自带的受击率加成（别的来源照旧）
static func aggro(a, v: float) -> float:
	if int(a.actor_id) != 60 or not XTianqiWeakAffix.on() or not XTianqiWeakAffix.enabled("w60") or not XTianqiSkills.cards_on() or not XTianqiWeakAffix.keys_of(a).has("w60"):
		return v
	for t in XDB.rec("Actors", 60).get("traits", []):
		if int(t.code) == XBattler.TRAIT_SPARAM and int(t.dataId) == 0 and float(t.value) > 1.0:
			v /= float(t.value)
	return v


## XBattleLogic._invoke_core：荒天弟傲立时扣掉金璇波纹功的反击、魔法反射（没学就没得扣）
static func still_cut(logic, t) -> float:
	if not (t is XActor) or int(t.actor_id) != 83 or not standing(logic, t) or not XTianqiSkills.owns(t, _n("w83", "ripple")):
		return 0.0
	return _n("w83", "ripple_pct") / 100.0


## 各处按「减益」挑着净化前问：替身身上的转化是她给的免死，不许当异常洗掉；自己放招换来的控制也不洗（T1012）
static func keeps(b, id: int) -> bool:
	if XTianqiSkills.self_cost_only(b, id):
		return true
	if id != 969 or not (b is XActor):
		return false
	var logic = XTianqiWeakAffix._live.get_ref() if XTianqiWeakAffix._live != null else null
	var a = holder(logic, "w72")
	return a != null and is_same(stand_in(logic, a), b)


## XBattleLogic._end_turn_body：回合末回血的那一行
static func take_logs(logic) -> Array:
	if not XTianqiWeakAffix._active(logic):
		return []
	var st := XTianqiWeakAffix._store(logic)
	var out: Array = st.get("b3a_logs", [])
	st.b3a_logs = []
	return out


## 每条都先记下这一根真执行了、是不是道具（道具号和技能号会撞）
class Base:
	func root_skill(logic, f: Dictionary, skill) -> void:
		XTianqiWeakB5A._mark_ran(f)
		f.b3a_item = XBattleLogic.is_item(skill)
		ran(logic, f)

	func ran(_logic, _f: Dictionary) -> void:
		pass


# ---- 15 张飞「一夫当关」 ----

class Zhang extends Base:
	func reshape(logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or int(skill.get("id", 0)) != XTianqiWeakB3A._n("w15", "roar") or not XTianqiWeakB5A.acting(logic, u, "w15"):
			return {}
		return {"skill": XTianqiWeakB1B._copy(skill, {"pct": XTianqiWeakB3A._n("w15", "pct")}), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB3A.holder(logic, "w15")
		if a == null:
			return []
		if XTianqiWeakB3A._did(logic, f, a, "w15", XTianqiWeakB3A._n("w15", "roar")):
			var n := 0
			for e in XTianqiWeakB5A._struck(logic, f):
				XTianqiWeakAffix.mark_guide(logic, e, a, "w15")
				n += 1
			return [XTianqiWeakB3A._say("一夫当关：%d 名敌人本回合皆锁定 %s" % [n, XTianqiWeakB3A._name(a)])] if n > 0 else []
		if not bool(f.get("b3a_single", false)) or not XTianqiWeakB3A._struck_by_foe(f, a) or not XTianqiWeakAffix.guiders_of(logic, f.user).has(a):
			return []
		var give := XTianqiWeakB3A._n("w15", "tp")
		if a.tp >= a.max_tp() or not XTianqiWeakAffix.take_turn(logic, a, "w15", XTianqiWeakB3A._n("w15", "tp_max") / maxi(1, give)):
			return []
		a.tp = minf(a.max_tp(), float(a.tp) + give)
		return logic.mark_views([XTianqiWeakB3A._say("一夫当关：%s 回复 %d TP" % [XTianqiWeakB3A._name(a), give])])

	func badge(logic, b) -> String:
		var a = XTianqiWeakB3A.holder(logic, "w15")
		return "受慑" if a != null and b is XEnemy and XTianqiWeakAffix.guiders_of(logic, b).has(a) else ""


# ---- 26 曼德斯「匿影术」 ----

static func hidden(logic, b) -> bool:
	return b is XActor and int(b.actor_id) == 26 and XTianqiWeakB5A.wears(logic, b, "w26") and int(_stock(logic, b, "w26").get("left", 0)) > 0


class Mande extends Base:
	func ran(logic, f: Dictionary) -> void:
		var a = f.get("user")
		if bool(f.b3a_item) or not XTianqiWeakB3A.hidden(logic, a) or not XTianqiWeakB5A.acting(logic, a, "w26"):
			return
		XTianqiWeakB3A._stock(logic, a, "w26").left = 0
		f.w26 = not XTianqiWeakB3A._mates(logic, a).is_empty()

	func reshape(logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or int(skill.get("id", 0)) != XTianqiWeakB3A._n("w26", "stab") or not XTianqiWeakB5A.acting(logic, u, "w26"):
			return {}
		return {"skill": XTianqiWeakB1B._copy(skill, {"pct": XTianqiWeakB3A._n("w26", "pct")}), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB3A.holder(logic, "w26")
		if a == null:
			return []
		var s := XTianqiWeakB3A._stock(logic, a, "w26")
		if XTianqiWeakB3A._struck_by_foe(f, a):
			if int(s.get("left", 0)) <= 0:
				return []
			s.left = 0
			return [XTianqiWeakB3A._say("匿影术：%s 受击现形" % XTianqiWeakB3A._name(a))]
		# cmd：选的是飞身刺杀，变成信念一击也藏
		if not is_same(f.get("user"), a) or not XTianqiWeakB5A.ran(f) or bool(f.get("b3a_item", false)) or str(f.get("cmd", "")) != str(XTianqiWeakB3A._n("w26", "stab")) \
				or not XTianqiWeakB5A.acting(logic, a, "w26") or XTianqiWeakB3A._mates(logic, a).is_empty():
			return []
		s.left = XTianqiWeakB3A._n("w26", "turns")
		return [XTianqiWeakB3A._say("匿影术：%s 隐入暗影" % XTianqiWeakB3A._name(a))]

	func turn_end(logic) -> void:
		var a = XTianqiWeakB3A.holder(logic, "w26")
		if a != null:
			var s := XTianqiWeakB3A._stock(logic, a, "w26")
			s.left = maxi(0, int(s.get("left", 0)) - 1)

	func badge(logic, b) -> String:
		return "匿影" if XTianqiWeakB3A.hidden(logic, b) else ""


# ---- 60 马宝国「接化发」 ----

class Ma extends Base:
	func root_end(logic, f: Dictionary) -> Array:
		if not f.has("w60"):
			return []
		var a = XTianqiWeakB3A.holder(logic, "w60")
		var u = f.get("user")
		if a == null or not a.is_alive() or not logic.can_move(a) or XConfusion.confused(a):
			return []
		var logs := [XTianqiWeakB3A._say("接化发：%s 替%s接下这一记" % [XTianqiWeakB3A._name(a), XTianqiWeakB3A._name(f.w60)])]
		if not XTianqiWeakAffix.legal(logic, u) or XTianqiHorsemen.counter_mult(logic, a) <= 0.0:
			return logs
		var rec := XTianqiWeakAffix.skill_view(XDB.rec("Skills", XTianqiWeakB3A._n("w60", "cast")), a)
		var cast := XTianqiWeakB1B._copy(rec, {"stats": {"atk": XTianqiWeakB3A._n("w60", "pct") / 100.0}})
		cast.tpGain = 0
		var tp := float(a.tp)
		logs.append_array(XTianqiWeakB1B._derive(logic, a, cast, [u]))
		a.tp = tp  # 不回 TP（同 w42 的兜底）
		return logs

	func badge(logic, b) -> String:
		if not (b is XActor) or int(b.actor_id) != 60 or not XTianqiWeakB5A.wears(logic, b, "w60"):
			return ""
		return "待接" if XTianqiWeakAffix.turn_count(logic, b, "w60") < 1 else ""


# ---- 64 杰诺「领袖精神」 ----

## 眩晕没了、人还在：回血。返回日志
static func rise(logic) -> Array:
	var a = holder(logic, "w64")
	if a == null:
		return []
	var s := _stock(logic, a, "w64")
	if not bool(s.get("wait", false)) or a.state_ids.has(_n("w64", "stun")) and not logic.alive(logic.enemies).is_empty():
		return []
	s.wait = false
	var heal := XTianqiCombat.heal_amount(a, floorf(a.mhp * _n("w64", "heal") / 100.0), "regen_end", logic.state)
	if heal <= 0.0:
		return []
	var before := float(a.hp)
	logic.gain_hp(a, heal)
	return logic.mark_views([_say("领袖精神：%s 撑过昏迷，回复 %d 点生命" % [_name(a), maxi(0, int(float(a.hp) - before))])])


class Jienuo extends Base:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or int(skill.get("id", 0)) != XTianqiWeakB3A._n("w64", "rage") or not XTianqiWeakB5A.acting(logic, u, "w64"):
			return {}
		f.w64 = true  # 回血真拿掉了，收尾才欠他一次
		return {"skill": XTianqiWeakB1B._copy(skill, {}, [{"op": "drop_cmd", "match": "Hp +30%"}]), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		if bool(f.get("w64", false)) and XTianqiWeakB5A.wears(logic, f.user, "w64"):
			XTianqiWeakB3A._stock(logic, f.user, "w64").wait = true
		return XTianqiWeakB3A.rise(logic)

	func turn_end(logic) -> void:
		var st := XTianqiWeakAffix._store(logic)
		st.b3a_logs = (st.get("b3a_logs", []) as Array) + XTianqiWeakB3A.rise(logic)

	func badge(logic, b) -> String:
		return "引敌" if b is XActor and is_same(XTianqiWeakB3A.guider(logic, "w64"), b) else ""


# ---- 72 阿语「替身仪式」 ----

## 此刻的替身：身上还有转化、站着、在场；没有＝null
static func stand_in(logic, a):
	var t = _stock(logic, a, "w72").get("who")
	return t if t != null and is_instance_valid(t) and XTianqiWeakAffix.legal(logic, t) and t.state_ids.has(_n("w72", "turned")) else null


class Ayu extends Base:
	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB3A.holder(logic, "w72")
		if a == null:
			return []
		if XTianqiWeakB3A._did(logic, f, a, "w72", XTianqiWeakB3A._n("w72", "rite")):
			var t = f.get("main")
			if not (t is XActor) or is_same(t, a) or not t.state_ids.has(XTianqiWeakB3A._n("w72", "turned")):
				return []
			XTianqiWeakB3A._stock(logic, a, "w72").who = t
			return [XTianqiWeakB3A._say("替身仪式：%s 化为替身" % XTianqiWeakB3A._name(t))]
		var u = f.get("user")
		if not XTianqiWeakB3A._struck_by_foe(f, XTianqiWeakB3A.stand_in(logic, a)) or not XTianqiWeakAffix.legal(logic, u) \
				or XTianqiWeakAffix.turn_count(logic, a, "w72") >= XTianqiWeakB3A._n("w72", "max") or not XTianqiWeakAffix.take_turn(logic, u, "w72_foe"):
			return []
		var dread := XTianqiWeakB3A._n("w72", "dread")
		if not XTianqiWeakB5A._put(logic, a, u, dread, XTianqiWeakB3A._n("w72", "turns"), dread):
			return []
		XTianqiWeakAffix.take_turn(logic, a, "w72", XTianqiWeakB3A._n("w72", "max"))
		return [XTianqiWeakB3A._say("替身仪式：%s 染上魇惧" % XTianqiWeakB3A._name(u))]

	func badge(logic, b) -> String:
		var a = XTianqiWeakB3A.holder(logic, "w72")
		return "替身" if a != null and b is XActor and is_same(XTianqiWeakB3A.stand_in(logic, a), b) else ""


# ---- 83 荒天弟「至尊骨」 ----

## 傲立中：前两回合、造化不灭经护着他
static func standing(logic, a) -> bool:
	return XTianqiWeakB5A.wears(logic, a, "w83") and int(logic.turn) <= _n("w83", "last") and XTianqiSkills.owns(a, _n("w83", "undying")) and a.state_ids.has(_n("w83", "shield"))


## 本场第一次荒芜剑诀放过没有：不放在他的库存里，换装、倒下再起来也不还
static func sword_spent(logic) -> bool:
	return bool(XTianqiWeakAffix._store(logic).get("w83_spent", false))


class Huang extends Base:
	func reshape(logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or int(skill.get("id", 0)) != XTianqiWeakB3A._n("w83", "sword") or not XTianqiWeakB5A.acting(logic, u, "w83") or XTianqiWeakB3A.sword_spent(logic):
			return {}
		XTianqiWeakAffix._store(logic).w83_spent = true
		var s := XTianqiWeakB3A._stock(logic, u, "w83")
		var n := int(s.get("bone", 0))
		s.bone = 0
		if n <= 0:
			return {}
		var base := 0
		for c in skill.get("yepSeq", {}).get("target", []):
			if str(c[0]) == "action effect":
				base += 1
		var cast := XTianqiWeakB1B._copy(skill, {"tail_from": base, "tail_pct": XTianqiWeakB3A._n("w83", "tail")}, [{"op": "add_effects", "n": n}])
		return {"skill": cast, "targets": targets, "logs": [XTianqiWeakB3A._say("至尊骨：%d 份宝骨入剑！" % n)]}

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB3A.holder(logic, "w83")
		if a == null or not XTianqiWeakB3A._struck_by_foe(f, a) or not XTianqiWeakB3A.standing(logic, a) or XTianqiWeakB3A.sword_spent(logic):
			return []
		var s := XTianqiWeakB3A._stock(logic, a, "w83")
		var cap := XTianqiWeakB3A._n("w83", "max")
		if int(s.get("bone", 0)) >= cap or not XTianqiWeakAffix.take_turn(logic, a, "w83", XTianqiWeakB3A._n("w83", "per_turn")):
			return []
		s.bone = int(s.get("bone", 0)) + 1
		return [XTianqiWeakB3A._say("至尊骨：宝骨 %d/%d" % [int(s.bone), cap])]

	func badge(logic, b) -> String:
		if not (b is XActor) or int(b.actor_id) != 83 or not XTianqiWeakB5A.wears(logic, b, "w83"):
			return ""
		var n := int(XTianqiWeakB3A._stock(logic, b, "w83").get("bone", 0))
		return "宝骨 %d/%d" % [n, XTianqiWeakB3A._n("w83", "max")] if n > 0 or XTianqiWeakB3A.standing(logic, b) else ""
