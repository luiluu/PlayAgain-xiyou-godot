extends "res://tests/xiyou_tianqi_weak_b2.gd"
## 天启篇弱者专属词条卡 1C 四人（T857：36 至尊宝、37 天蓬元帅、78 十三娘、80 白起）专项。设计稿 v0.6 第四、五、六节；夹具沿用批 2 的。
## 用法：… xiyou_tianqi_weak_1c.tscn [-- --only=w36,w80 --seed=N]

const W := preload("res://modes/xiyou/core/tianqi_weak_b1c.gd")
const WHO := {
	"w36": {"id": 36, "learn": [1083, 1086, 1089]},
	"w37": {"id": 37, "learn": [1094, 1098]},
	"w78": {"id": 78, "learn": [3742, 3743, 3748, 3727]},
	"w80": {"id": 80, "learn": [4448, 4449, 4450, 4456, 4461]},
}
const FIRE := 1083


func _run() -> void:
	XTianqiJinran.ENABLED = false  # 浸染会加属性、器灵随击，本专项比伤害
	XMessageBox.auto = true
	var sd := 20261223
	var only := WHO.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			sd = int(a.substr(7))
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	seed(sd)
	_logic([1]).end_battle(0)
	_table()
	for k in only:
		_common(k)
		call("_" + k)
	XTianqiWeakAffix.test_entries.clear()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", "" if r.passed else JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 夹具 ----

func _hero(key: String, on := true, mates := [1, 2]) -> Array:
	XTianqiWeakAffix.test_entries.clear()
	var id := int(WHO[key].id)
	var lg := _logic([id] + mates)
	var a: XActor = lg.state.actor(id)
	_learn(a, WHO[key].learn)
	if key == "w36":
		_learn(lg.state.actor(mates[0]), [FIRE])
	if on:
		_on(key)
		_exclusive(a, key)
	_fresh(lg)
	_next_turn(lg)
	return [lg, a]


## 夹具的「测试兵器」本人装不上，开战整理和读档会被摘掉：主手空着的先给一把他真能装的
func _exclusive(a: XActor, key: String, slot := 0) -> void:
	if slot == 0 and not (a.equips.size() > 0 and a.equips[0] is Dictionary and a.can_equip(a.equips[0])):
		for id in range(1, 400):
			if XDB.rec("Weapons", id).is_empty():
				continue
			var w: Dictionary = a.make_equip("weapon", id)
			if not w.is_empty() and a.can_equip(w):
				a.equips[0] = w
				break
	super(a, key, slot)


func _go(lg: XBattleLogic, u: XActor, id: int, t = null, keep := [], tp := 100.0) -> Array:
	u.cooldowns.clear()
	_fresh_mp(u)
	u.tp = tp
	for e in lg.enemies:
		if not keep.has(e):
			if e.is_state_affected(1):
				e.remove_state(1)
			e.hidden = false
			e.hp = e.mhp
	if lg.has_meta(XTianqiLedger.BUDGET_META):
		lg.remove_meta(XTianqiLedger.BUDGET_META)
	return lg.act(u, XDB.rec("Skills", id), t if t != null else lg.enemies[0])


func _seg(logs: Array, a, id: int, t = null) -> int:
	return logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), a) and (t == null or is_same(l.get("target"), t)) and int(l.get("skill", {}).get("id", 0)) == id).size()


## 不真打的一根：hits 里放谁就算打中谁，然后收尾
func _root(lg: XBattleLogic, u, id: int, hit := [], kind := "") -> Array:
	var sk := XDB.rec("Skills", id)
	XTianqiWeakAffix.root_begin(lg, u, sk)
	if kind != "":
		XTianqiWeakAffix.push_kind(lg, kind)
	XTianqiWeakAffix.root_skill(lg, sk)
	for t in hit:
		XTianqiWeakAffix.note_hit(lg, u, sk, t, {"type": "hit", "hp": 10.0})
	if kind != "":
		XTianqiWeakAffix.pop_kind(lg)
	return XTianqiWeakAffix.root_end(lg)


func _kill(e) -> void:
	e.hp = 0.0
	e.add_state(1)


func _revive(b) -> void:
	b.remove_state(1)
	b.hp = b.mhp


func _recast7() -> Array:
	var out := []
	for i in 7:
		out.append({"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}})
		out.append({"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}})
	return out


## 取一个打出伤害的平均每段（清波动、暴击的影响：直接读公式）
func _f(a, e, sk: Dictionary) -> float:
	return XTianqiSkills.formula(a, e, sk)


func _view(lg, a, id: int) -> Dictionary:
	return W.view(lg, a, XTianqiWeakAffix.skill_view(XDB.rec("Skills", id), a))


## 控住：让 can_move 为假（麻痹类，restriction 4）
func _stun(b, on: bool) -> void:
	if on:
		b.state_ids.append(29)
		b.state_turns[29] = 3
	else:
		b.state_ids.erase(29)
		b.state_turns.erase(29)
	b.param_mark_dirty()
	b.param_refresh()


# ---- 表 ----
func _table() -> void:
	var ents: Dictionary = XTianqiWeakAffix.data().entries
	_check("table_default_on", WHO.keys().all(func(k): return bool(ents[k].enabled) == (k != "w48")))
	_check("table_names", WHO.keys().map(func(k): return ents[k].name) == ["一根猴毛·火", "天蓬神力", "万丝缠身", "长平先赊刀"])
	_check("table_cards", WHO.keys().all(func(k): return str(ents[k].card) != "" and not str(ents[k].card).contains("\\")))
	_check("table_line_78", W.NETS.all(func(i): return str(ents.w78.proj[str(i)].line).contains("×%d%%" % int(ents.w78.b1c.mpct))))
	_check("table_line_80", str(ents.w80.proj["4450"].line).contains("+%d%%" % int(ents.w80.b1c.loan_pct)) and str(ents.w80.card).contains("+%d%%" % int(ents.w80.b1c.taken_pct)))
	_check("table_line_37", str(ents.w37.card).contains("上限 %d TP" % int(ents.w37.b1c.give_cap)))


# ---- 四人都要过的：关着和没戴逐位相同、别人戴、总开关、西游档、存读档 ----

## 固定随机跑几根，记下每个人的血、TP、变量
var _casts := []  # 这一趟本人每次放了什么、身上生效的词条，失败时打出来


func _trace(key: String, setup: Callable) -> String:
	XTianqiWeakAffix.test_entries.clear()
	var id := int(WHO[key].id)
	seed(777)
	var s := _state([id, 1, 2])
	var lg := XBattleLogic.new()
	for x in [id, 1, 2]:
		s.actor(x).change_level(80)
	_learn(s.actor(id), WHO[key].learn)
	_learn(s.actor(1), [FIRE])
	setup.call(s, s.actor(id))
	lg.setup(2, s, XBattleRandom.create(XRandomStream.hex64(777)))
	for e in lg.enemies:
		e.add_param(0, 1e9)
		e.hp = e.mhp
	var out := []
	_casts.clear()
	for r in 9:
		lg.start_turn()
		for i in 12:
			var u = lg.next_subject()
			if u == null:
				break
			var cmd := lg.decide(u)
			if u is XActor and int(u.actor_id) == id:
				u.mp = u.mmp  # 蓝不够就只会普攻，走不到词条
				u.tp = maxf(u.tp, 60.0)
				var ids: Array = (WHO[key].learn as Array).filter(func(k): return lg.can_use(u, XDB.rec("Skills", k)) and int(XDB.rec("Skills", k).get("damage", {}).get("type", 0)) > 0)
				if not ids.is_empty():
					cmd = [XDB.rec("Skills", ids.back()), lg.alive(lg.enemies)[0]]
			for x in lg.actors + lg.enemies:
				x.hp = x.mhp
			lg.act(u, cmd[0], cmd[1])
			if u is XActor and int(u.actor_id) == id:
				_casts.append("%s:%s" % [cmd[0].get("id") if cmd[0] is Dictionary else "-", XTianqiWeakAffix.active_keys(lg, u)])
			out.append([snappedf(u.hp, 0.01), snappedf(u.tp, 0.01), lg.enemies.map(func(e): return snappedf(e.hp, 0.01)), s.variable(369)])
			if lg.is_over():
				break
		if lg.is_over():
			break
		lg.end_turn()
	_casts.append("回合%d 敌血%s" % [lg.turn, str(lg.enemies.map(func(e): return e.mhp))])
	lg.end_battle(0)
	return JSON.stringify(out)


func _common(key: String) -> void:
	var bare := _trace(key, func(_s, a): _exclusive(a, ""))
	_check(key + "_off_same", bare.length() > 200 and bare == _trace(key, func(_s, a):
		_exclusive(a, key)
		_off(key)), bare.length())
	_check(key + "_module_off_same", bare == _trace(key, func(_s, a):
		_exclusive(a, key)
		_on(key)
		XTianqiWeakAffix.ENABLED = false))
	XTianqiWeakAffix.ENABLED = true
	_check(key + "_on_differs", bare != _trace(key, func(_s, a):
		_exclusive(a, key)
		_on(key)), _casts.duplicate())
	var h := _hero(key)
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var ally: XActor = lg.state.actor(1)
	_check(key + "_wears", W.wears(lg, a, key))
	for sid in XTianqiWeakAffix.entry(key).proj:
		_check("%s_text_%s" % [key, sid], str(XTianqiWeakAffix.skill_view(XDB.rec("Skills", int(sid)), a).get("note", "")).contains(XTianqiWeakAffix.entry(key).proj[sid].line))
	_exclusive(a, "")
	_exclusive(ally, key)
	_check(key + "_not_owner", W._holder(lg, key) == null)
	_exclusive(ally, "")
	_exclusive(a, key)
	var tq = lg.state.flags.get("tianqi")
	lg.state.flags.erase("tianqi")
	_check(key + "_xiyou_off", W._holder(lg, key) == null and is_same(W.view(lg, a, XDB.rec("Skills", 4450)), XDB.rec("Skills", 4450)) and W.taken_mult(a) == 1.0 and W.take_logs(lg).is_empty() and not W.blocks(lg, a, XDB.rec("Skills", 4450)))
	lg.state.flags["tianqi"] = tq
	var s2 := XState.from_dict(lg.state.to_dict())
	lg.end_battle(0)
	_check(key + "_end_clears", XTianqiWeakAffix.badges(lg, a).is_empty() and not lg.has_meta(XTianqiWeakAffix.META) and W._battle == null)
	XState.current = s2
	var lg2 := XBattleLogic.new()
	lg2.setup(2, s2)
	var a2: XActor = s2.actor(a.actor_id)
	_check(key + "_load", W.wears(lg2, a2, key) and W.debt(lg2, a2) == 0 and W.spare(lg2, a2) == 0, [XTianqiWeakAffix.keys_of(a2), lg2.actors.has(a2), a2.is_dead(), W.debt(lg2, a2), W.spare(lg2, a2)])
	lg2.end_battle(0)


# ---- 36 至尊宝 ----
func _w36() -> void:
	var h := _hero("w36")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var ally: XActor = lg.state.actor(1)
	var other: XActor = lg.state.actor(2)
	var e: Array = lg.enemies
	for x in e:  # 血撑大：打倒了就不追、也不好数
		x.add_param(0, 1e9)
		x.param_refresh()  # 不刷新 mhp 还是旧值，照样会被一招打倒
		x.hp = x.mhp
	_check("w36_enemies_big", e.all(func(x): return x.mhp > 1e8 and x.hp > 1e8), e.map(func(x): return [x.hp, x.mhp]))
	_check("w36_bearer", is_same(W.bearer(lg, a), ally) and XTianqiWeakAffix.badges(lg, ally) == ["真火"] and XTianqiWeakAffix.badges(lg, a).is_empty(), XTianqiWeakAffix.badges(lg, ally))
	# 他自己的火招：不挂印记、不带横扫
	var logs := _go(lg, a, 1086)
	_check("w36_own_no_mark", _seg(logs, a, 1086) == 3 and not e[0].is_state_affected(108) and _seg(logs, a, 1090) == 0, [_seg(logs, a, 1086), e[0].state_ids])
	# 队友火招打中 1 人：追一次，三段
	logs = _go(lg, ally, FIRE)
	var targets := logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), ally) and not l.get("missed", false) and not l.get("evaded", false)).map(func(l): return l.target)
	var uniq := []
	for t in targets:
		if not uniq.has(t):
			uniq.append(t)
	_check("w36_chase", not uniq.is_empty() and _seg(logs, a, 1090) == 3 * mini(2, uniq.size()) and uniq.slice(0, 2).all(func(t): return _seg(logs, a, 1090, t) == 3) and _has_text(logs, "横扫而至"), logs.filter(func(l): return l is Dictionary and l.get("type") == "hit").map(func(l): return [l.user.display_name(), l.skill.get("id", 0), e.find(l.target), l.target.is_alive(), l.get("hp"), l.get("missed", false), l.get("evaded", false)]))
	# 每回合 1 次；下回合又有
	_check("w36_once_per_turn", _seg(_go(lg, ally, FIRE), a, 1090) == 0)
	_next_turn(lg)
	# 打中三人只追两人
	if e.size() < 3:
		_check("w36_need_two_enemies", e.size() >= 2, e.size())
	logs = _root(lg, ally, FIRE, e + e)
	_check("w36_two_targets", _seg(logs, a, 1090) == 3 * mini(2, e.size()), [_seg(logs, a, 1090), e.size()])
	# 系数：每段＝物攻×pct%（1090 现行×2、半伤、再 ×140%）
	_next_turn(lg)
	XTianqiSkills.follow_scale = 1.4
	var v := _f(a, e[0], XDB.rec("Skills", 1090)) * XZhenhuo.scale_of(a)
	XTianqiSkills.follow_scale = 1.0
	_check("w36_coef", absf(v / (a.atk * XTianqiSkills.level_scale(a)) - 1.4) < 0.01, v / (a.atk * XTianqiSkills.level_scale(a)))
	# 没打中、非火招、别的队友、非主动根：不追、不扣次数
	_check("w36_miss", _seg(_root(lg, ally, FIRE), a, 1090) == 0)
	_check("w36_not_fire", _seg(_root(lg, ally, 1090, [e[0]]), a, 1090) == 0)
	_check("w36_other_mate", _seg(_root(lg, other, FIRE, [e[0]]), a, 1090) == 0)
	for kd in [XTianqiWeakAffix.COUNTER, XTianqiWeakAffix.FOLLOW, XTianqiWeakAffix.RECAST, XTianqiWeakAffix.DERIVED]:
		_check("w36_only_root_" + kd, _seg(_root(lg, ally, FIRE, [e[0]], kd), a, 1090) == 0)
	# 他被控：不追不扣；解控后同回合还能追
	_stun(a, true)
	var stunned := not lg.can_move(a)
	var c0 := _seg(_root(lg, ally, FIRE, [e[0]]), a, 1090)
	_stun(a, false)
	_check("w36_stunned_keeps", stunned and c0 == 0 and XTianqiWeakAffix.turn_count(lg, a, "w36") == 0 and _seg(_root(lg, ally, FIRE, [e[0]]), a, 1090) == 3, [stunned, c0])
	# 打中的已倒：不追不扣
	_next_turn(lg)
	_kill(e[0])
	_check("w36_dead_target", _seg(_root(lg, ally, FIRE, [e[0]]), a, 1090) == 0 and XTianqiWeakAffix.turn_count(lg, a, "w36") == 0)
	_revive(e[0])
	# 队友再次释放：只追一次
	_wear_affix(ally, _recast7())
	logs = _go(lg, ally, FIRE, e[0])
	_check("w36_recast_once", logs.any(func(l): return l is Dictionary and l.get("recast", false)) and logs.filter(func(l): return l is Dictionary and l.get("type") == "action" and int(l.skill.get("id", 0)) == 1090).size() <= 2, _texts(logs))
	_wear_affix(ally, [])
	# 持印人倒下：本回合不换，下回合开始给下一个；没人会火照原样
	_learn(other, [FIRE])
	_kill(ally)
	_check("w36_bearer_dead_same_turn", W.masks_mark(lg, a) and is_same(W.bearer(lg, a), ally))
	_next_turn(lg)
	_check("w36_bearer_next", is_same(W.bearer(lg, a), other))
	other.forget_skill(FIRE)
	_kill(other)
	_revive(ally)
	ally.forget_skill(FIRE)
	_next_turn(lg)
	var none = W.bearer(lg, a)
	if none == null:
		logs = _go(lg, a, 1086)
		var marked: bool = e[0].is_state_affected(108)
		_check("w36_no_fire_native", marked and not W.masks_mark(lg, a), [marked, _texts(logs)])
	else:
		_check("w36_no_fire_native", false, none.display_name())
	# 换下：回到原生
	_learn(ally, [FIRE])
	_next_turn(lg)
	_exclusive(a, "")
	_check("w36_unequip", not W.masks_mark(lg, a) and _seg(_root(lg, ally, FIRE, [e[0]]), a, 1090) == 0 and XTianqiWeakAffix.badges(lg, ally).is_empty())
	# 没学真火印记：不给真火
	_exclusive(a, "w36")
	a.forget_skill(1089)
	_next_turn(lg)
	_check("w36_need_1089", W.bearer(lg, a) == null)
	_learn(a, [1089])
	_next_turn(lg)
	# 他倒下：不追
	_kill(a)
	_check("w36_owner_dead", _seg(_root(lg, ally, FIRE, [e[0]]), a, 1090) == 0)
	lg.end_battle(0)


# ---- 37 天蓬 ----
func _w37() -> void:
	var h := _hero("w37")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var m1: XActor = lg.state.actor(1)
	var m2: XActor = lg.state.actor(2)
	var e0: XEnemy = lg.enemies[0]
	var sk := XDB.rec("Skills", 1098)
	# 按 TP 的加伤减半、最多 +15%
	a.tp = 0
	var base := _f(a, e0, sk)
	a.tp = 60
	var mid := _f(a, e0, sk)
	a.tp = 100
	var full := _f(a, e0, sk)
	_off("w37")
	var native := _f(a, e0, sk)
	_on("w37")
	_check("w37_tp_half", absf(mid / base - 1.09) < 0.005 and absf(full / base - 1.15) < 0.005 and absf(native / base - 1.3) < 0.005, [mid / base, full / base, native / base])
	_check("w37_text", str(XTianqiWeakAffix.skill_view(sk, a).note).contains("上限 +15%"))
	# 放完：TP 清零，一半成余气
	var logs := _go(lg, a, 1098, null, [], 80.0)
	_check("w37_store", a.tp == 0.0 and W.spare(lg, a) == 40 and XTianqiWeakAffix.badges(lg, a) == ["余气 40"] and _has_text(logs, "余气 40"), [a.tp, W.spare(lg, a), _texts(logs)])
	# 新的盖旧的、封顶 50
	_go(lg, a, 1098, null, [], 60.0)
	_check("w37_replace", W.spare(lg, a) == 30, W.spare(lg, a))
	_go(lg, a, 1098, null, [], 150.0)
	_check("w37_cap", W.spare(lg, a) == 50, W.spare(lg, a))
	# 自己再动不拿；敌人不拿；被控的顺延；第二个队友拿到，不过上限
	W.turn_ready(lg, a)
	W.turn_ready(lg, e0)
	_stun(m1, true)
	m1.tp = 10
	W.turn_ready(lg, m1)
	var kept := W.spare(lg, a) == 50 and m1.tp == 10.0
	_stun(m1, false)
	m2.tp = m2.max_tp() - 20
	W.turn_ready(lg, m2)
	_check("w37_defer_cap", kept and m2.tp == m2.max_tp() and W.spare(lg, a) == 0, [kept, m2.tp, W.spare(lg, a)])
	_check("w37_once", (func():
		m1.tp = 10
		W.turn_ready(lg, m1)
		return m1.tp == 10.0).call())
	# 选招之前就到手：next_subject 取出来时 TP 已加，跨回合也给
	_go(lg, a, 1098, null, [], 100.0)
	m1.tp = 5
	_next_turn(lg)
	lg.current_order = [a, m1]
	lg.next_subject()
	var got_a := W.spare(lg, a)
	var u := lg.next_subject()
	_check("w37_next_subject", got_a == 50 and is_same(u, m1) and m1.tp == 55.0, [got_a, m1.tp])
	_check("w37_log", _has_text(lg.act(m1, XDB.rec("Skills", 2), m1), "得余气"))
	# TP 0 放、别的招、追加的神霄净世诀：不存
	_go(lg, a, 1098, null, [], 0.0)
	_check("w37_zero_tp", W.spare(lg, a) == 0)
	_go(lg, a, 1094)
	_check("w37_other_skill", W.spare(lg, a) == 0)
	# 再次释放：只存一份
	_wear_affix(a, _recast7())
	logs = _go(lg, a, 1098, null, [], 80.0)
	_check("w37_recast", logs.any(func(l): return l is Dictionary and l.get("recast", false)) and W.spare(lg, a) == 40, W.spare(lg, a))
	_wear_affix(a, [])
	# 换下、倒下：清掉
	_go(lg, a, 1098, null, [], 80.0)
	_exclusive(a, "")
	_root(lg, m1, 1)
	_exclusive(a, "w37")
	_check("w37_unequip", W.spare(lg, a) == 0)
	_go(lg, a, 1098, null, [], 80.0)
	_kill(a)
	m1.tp = 5
	W.turn_ready(lg, m1)
	_root(lg, m1, 1)
	_revive(a)
	_check("w37_dead", m1.tp == 5.0 and W.spare(lg, a) == 0, [m1.tp, W.spare(lg, a)])
	lg.end_battle(0)


# ---- 78 十三娘 ----
func _w78() -> void:
	var h := _hero("w78")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var ally: XActor = lg.state.actor(1)
	var e: Array = lg.enemies
	var off := W._layer_offset(a, W._layer_cond())
	W.set_layers(a, 5)
	_check("w78_layers", W.layers(a) == 5 and XTianqiWeakAffix.badges(lg, a) == ["缠意 5/6"], [W.layers(a), off])
	# 差一层：照旧打全体，叠到 6
	var logs := _go(lg, a, 3743)
	_check("w78_five_native", e.all(func(t): return _seg(logs, a, 3743, t) == 3) and W.layers(a) == 6, [e.map(func(t): return _seg(logs, a, 3743, t)), W.layers(a)])
	# 满层：列表里就是单体
	var sk := _view(lg, a, 3743)
	_check("w78_view", int(sk.scope) == 1 and str(sk.note).contains("×250%") and str(sk.note).contains("单个敌人") and not str(sk.note).contains("每个敌人每段") and not str(sk.note).contains("缠意每层") and int(XDB.rec("Skills", 3743).scope) == 2, sk.note)
	_check("w78_view_list", lg.battle_skills(a).any(func(x): return int(x.id) == 3743 and int(x.scope) == 1))
	_check("w78_coef", absf(_f(a, e[0], sk) / (a.mat * XTianqiSkills.level_scale(a)) - 2.5) < 0.01, _f(a, e[0], sk) / a.mat)
	var t1 = e[e.size() - 1]
	logs = _go(lg, a, 3743, t1)
	_check("w78_net", _seg(logs, a, 3743, t1) == 3 and _seg(logs, a, 3743) == 3 and W.layers(a) == 3 and _has_text(logs, "缠意剩 3 层"), [_seg(logs, a, 3743), W.layers(a), _texts(logs)])
	# 收过一次后再攒：3 → 苍夜 4
	_go(lg, a, 3742)
	_check("w78_regain", W.layers(a) == 4, W.layers(a))
	# 每一级都认；MAX 的夜瞳追加照旧
	W.set_layers(a, 6)
	logs = _go(lg, a, 3748, e[0])
	_check("w78_max_follow", _seg(logs, a, 3748, e[0]) == 3 and _seg(logs, a, 3748) == 3 and _seg(logs, a, 3919) >= 3 and W.layers(a) == 3, [_seg(logs, a, 3748), _seg(logs, a, 3919)])
	# 苍夜满层不散
	W.set_layers(a, 6)
	_go(lg, a, 3742)
	_check("w78_other_keeps", W.layers(a) == 6)
	# 再次释放：还是单体，只散一次
	_wear_affix(a, _recast7())
	W.set_layers(a, 6)
	logs = _go(lg, a, 3743, e[0])
	_check("w78_recast", logs.any(func(l): return l is Dictionary and l.get("recast", false)) and _seg(logs, a, 3743, e[0]) == 6 and _seg(logs, a, 3743) == 6 and W.layers(a) == 3, [_seg(logs, a, 3743), W.layers(a)])
	_wear_affix(a, [])
	# 旧命令：选的时候满、出手时不满 → 照旧全体
	W.set_layers(a, 6)
	sk = _view(lg, a, 3743)
	W.set_layers(a, 4)
	a.cooldowns.clear()
	_fresh(lg)
	logs = lg.act(a, sk, e[0])
	_check("w78_stale_command", e.all(func(t): return _seg(logs, a, 3743, t) == 3) and W.layers(a) == 5, W.layers(a))
	# 非主动根不散
	W.set_layers(a, 6)
	var v := _view(lg, a, 3743)
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 1))
	XTianqiWeakAffix.push_kind(lg, XTianqiWeakAffix.RECAST)
	XTianqiWeakAffix.root_skill(lg, v)
	XTianqiWeakAffix.pop_kind(lg)
	XTianqiWeakAffix.root_end(lg)
	_check("w78_only_root", W.layers(a) == 6)
	# 心绕：开局 2 层照给，收网只散 3 层
	_check("w78_offset", W.LAYER_FULL - 3 >= 2 and off in [0, 2], off)
	# 换下：独穹照旧全体
	_exclusive(a, "")
	logs = _go(lg, a, 3743)
	_check("w78_unequip", e.all(func(t): return _seg(logs, a, 3743, t) == 3) and XTianqiWeakAffix.badges(lg, a).is_empty())
	_exclusive(a, "w78")
	_kill(a)
	_check("w78_dead", XTianqiWeakAffix.badges(lg, a).is_empty() and _root(lg, ally, 1).is_empty())
	lg.end_battle(0)


# ---- 80 白起 ----
func _w80() -> void:
	var h := _hero("w80")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var ally: XActor = lg.state.actor(1)
	var e: Array = lg.enemies
	var vid := W._qi_var()
	var sk := XDB.rec("Skills", 4450)
	var set_qi := func(n: int): lg.state.set_variable(vid, n)
	a.forget_skill(4459)  # 暴击多得 1 点：先拿掉，点数才确定
	# 差一步：2 点不能放
	set_qi.call(2)
	_check("w80_two_blocked", not lg.can_use(a, sk) and W.form_of(lg, a, 4450) == "")
	# 3～5 点赊、6 点照原样
	var mult := {}
	for q in [3, 4, 5, 6]:
		set_qi.call(q)
		mult[q] = _f(a, e[0], _view(lg, a, 4450))
	set_qi.call(3)
	var plain := _f(a, e[0], sk)
	_check("w80_mult", [3, 4, 5].all(func(q): return absf(mult[q] / plain - 1.4) < 0.005) and absf(mult[6] / plain - 1.6667) < 0.005, [mult, plain])
	a.forget_skill(4461)  # 打倒返还单独测
	for q in [3, 4, 5]:
		XTianqiWeakAffix.stock(lg, a, "w80").debt = 0
		set_qi.call(q)
		var lq := _go(lg, a, 4450)
		_check("w80_borrow_%d" % q, _seg(lq, a, 4450) == 3 and W.qi(lg) == 0 and W.debt(lg, a) == 1 and _has_text(lq, "欠下杀气 1 点"), [W.qi(lg), W.debt(lg, a), _texts(lq)])
	# 没还清不能再放；攒到的先还债
	XTianqiWeakAffix.stock(lg, a, "w80").debt = 2
	set_qi.call(5)
	_check("w80_debt_blocks", not lg.can_use(a, sk) and not lg.usable_skills(a).any(func(x): return int(x.id) == 4450) and XTianqiWeakAffix.badges(lg, a) == ["欠杀气 2"], XTianqiWeakAffix.badges(lg, a))
	set_qi.call(0)
	_go(lg, a, 4448)
	_check("w80_repay_first", W.debt(lg, a) == 1 and W.qi(lg) == 0, [W.debt(lg, a), W.qi(lg)])
	_go(lg, a, 4449)
	_go(lg, a, 4448)
	_check("w80_then_save", W.debt(lg, a) == 0 and W.qi(lg) == 1, [W.debt(lg, a), W.qi(lg)])
	_check("w80_repay_split", (func():
		XTianqiWeakAffix.stock(lg, a, "w80").debt = 1
		return W.repay(lg, a, 2) == 1 and W.debt(lg, a) == 0).call())
	# 曼德斯给的也先还
	XTianqiWeakAffix.stock(lg, a, "w80").debt = 2
	_check("w80_gift_repays", W.repay_var(lg, vid, 3) == 1 and W.debt(lg, a) == 0 and W.repay_var(lg, vid + 1, 3) == 3)
	# 承伤：每点 +5%
	var taken := []
	for d in [0, 1, 3]:
		XTianqiWeakAffix.stock(lg, a, "w80").debt = d
		taken.append(snappedf(W.taken_mult(a), 0.001))
	_check("w80_taken", absf(taken[0] - 1.0) < 0.001 and absf(taken[1] - 1.05) < 0.001 and absf(taken[2] - 1.15) < 0.001 and W.taken_mult(ally) == 1.0, taken)
	# 真的进伤害：同一颗随机，欠 3 点比不欠多 15%
	var dmg := []
	var dmg_keys := []
	e[0].add_param(2, 1e7)
	e[0].param_refresh()
	for d in [0, 3]:
		XTianqiWeakAffix.stock(lg, a, "w80").debt = d
		var res: Dictionary = XDamage.calculate(XDB.rec("Skills", 1), e[0], a, {})
		dmg.append(float(res.get("value", res.get("damage", res.get("amount", 0.0)))))
		dmg_keys = res.keys()
	_check("w80_taken_in_damage", dmg[0] > 0.0 and absf(dmg[1] / dmg[0] - 1.15) < 0.03, [dmg, dmg_keys])
	# 赊刀不触发蹄鸣；杀尽又何妨只返还实付的一半、先还债
	XTianqiWeakAffix.stock(lg, a, "w80").debt = 0
	a.set_meta("xtq_charge_again", false)
	_learn(a, [4461])
	set_qi.call(4)
	e[0].hp = 1.0
	lg.current_order = []
	_go(lg, a, 4450, e[0], [e[0]])
	_check("w80_refund", e[0].is_dead() and W.debt(lg, a) == 0 and W.qi(lg) == 1 and not bool(a.get_meta("xtq_charge_again")) and lg.current_order.is_empty(), [W.debt(lg, a), W.qi(lg), a.get_meta("xtq_charge_again")])
	# 再次释放：一样 ×1.4，只欠一次
	_wear_affix(a, _recast7())
	XTianqiWeakAffix.stock(lg, a, "w80").debt = 0
	set_qi.call(3)
	var logs := _go(lg, a, 4450)
	_check("w80_recast", logs.any(func(l): return l is Dictionary and l.get("recast", false) and str(l.skill.get(W.MARK, "")) == W.LOAN) and _seg(logs, a, 4450) == 6 and W.debt(lg, a) == 1, [_seg(logs, a, 4450), W.debt(lg, a)])
	_wear_affix(a, [])
	# 攒满 6 点：照原样耗 6、不欠
	XTianqiWeakAffix.stock(lg, a, "w80").debt = 0
	set_qi.call(6)
	_go(lg, a, 4450)
	_check("w80_full_native", W.debt(lg, a) == 0 and W.qi(lg) == 0)
	# 换下：债清、3 点照原样耗 3
	XTianqiWeakAffix.stock(lg, a, "w80").debt = 3
	set_qi.call(5)
	_exclusive(a, "")
	_root(lg, ally, 1)
	_go(lg, a, 4450)
	_check("w80_unequip", W.qi(lg) == 2 and W.taken_mult(a) == 1.0, W.qi(lg))
	_exclusive(a, "w80")
	_check("w80_reequip_no_debt", W.debt(lg, a) == 0)
	# 倒下：债和杀气一起清
	_next_turn(lg)
	XTianqiWeakAffix.stock(lg, a, "w80").debt = 2
	set_qi.call(1)
	_kill(a)
	_root(lg, ally, 1)
	_revive(a)
	_check("w80_dead", W.debt(lg, a) == 0 and W.qi(lg) == 0, [W.debt(lg, a), W.qi(lg)])
	lg.end_battle(0)
