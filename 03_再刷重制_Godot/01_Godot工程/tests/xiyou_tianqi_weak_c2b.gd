extends "res://tests/xiyou_tianqi_weak_b1b.gd"
## 天启篇弱者专属词条卡 2B（T883：10 美娜、12 斯盖、20 伯伦希尔、32 涅斐莉、52 孙悟空、58 小青、97 赤狐、156 嫦娥）专项。
## 设计稿 v0.6 第四、五、七节；夹具（搭场、固定命中、再次释放、通用八条）用卡 1B 专项的。

const ROWS := [[10, "w10", 3644], [12, "w12", 65], [20, "w20", 530], [32, "w32", 1696], [52, "w52", 6013], [58, "w58", 2108], [97, "w97", 7057], [156, "w156", 10558]]
const NAMES := {"w10": "先制猫步", "w12": "变色龙", "w20": "超·武神强踢", "w32": "强袭之力", "w52": "小元气弹", "w58": "外门剑法精通", "w97": "赤狐真体", "w156": "阴晴圆缺"}
const OUT_SKILL := 120  # 英勇打击：通用书


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_weak_c2b")
	XMessageBox.auto = true
	seed(20261223)
	_table2()
	_meina()
	_sigai()
	_bolun()
	_niefeili()
	_wukong()
	_xiaoqing()
	_chihu()
	_change()
	for row in ROWS:
		_common(row[0], row[1], row[2])
	XTianqiWeakAffix.test_entries.clear()
	_check("all_ran", results.size() >= 205, results.size())  # 中途脚本报错会少跑一段，不能当全过
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", str(r.detail).left(400))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _pct(key: String, name: String) -> float:
	return int(XTianqiWeakAffix.entry(key).c2b[name]) / 100.0


func _stock(lg, a, key: String) -> Dictionary:
	return XTianqiWeakAffix.stock(lg, a, key)


func _hit_rows(logs: Array, u, t = null) -> Array:
	return logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), u) and (t == null or is_same(l.get("target"), t)))


func _table2() -> void:
	for k in NAMES:
		var e: Dictionary = XTianqiWeakAffix.data().entries[k]
		_check(k + "_row", e.name == NAMES[k] and bool(e.enabled) == (k != "w48") and str(e.card) != "" and not str(e.card).contains("\\*"), e.name)
		_on(k)
	var lg := _logic([10, 12, 58])
	for row in [[10, "w10"], [12, "w12"], [58, "w58"]]:
		var a := _ready_actor(lg, row[0], [], row[1])
		_check(row[1] + "_card_rows", str(XTianqiWeakCard.card_rows(a.equips[0])).contains(NAMES[row[1]]) and not XTianqiWeakCard.book_lines(row[0]).is_empty())
	var v := XTianqiWeakAffix.skill_view(XDB.rec("Skills", 66), lg.state.actor(12))
	_check("w12_note", str(v.note).contains("物理攻击×2") and not str(v.note).contains("物理攻击×3"))
	v = XTianqiWeakAffix.skill_view(XDB.rec("Skills", 2115), lg.state.actor(58))
	_check("w58_note", str(v.note).contains("回复15 TP") and int(v.tpGain) == 15 and int(XDB.rec("Skills", 2115).tpGain) == 30, v.tpGain)
	lg.end_battle(0)


# ---- 10 ----

func _meina() -> void:
	var lg := _logic([10, 1, 2])
	var a := _ready_actor(lg, 10, [3644], "w10")
	a.skill_ids = a.skill_ids.filter(func(x): return not int(x) in [3922, 4803])
	var e: XEnemy = lg.enemies[0]
	var agi := func(k: float):  # 敌人的加值还要乘难度那份倍率，逐次逼近
		for _n in 6:
			var cur := e.param(6)
			var raw := float(e.param_base_unscaled(6)) + float(e.added_params.get(6, 0.0))
			e.add_param(6, (a.param(6) * k - cur) / (cur / raw if raw > 0.0 and cur > 0.0 else 1.0))
			e.param_mark_dirty()
			e.param_refresh()
	var sid := int(XTianqiWeakAffix.entry("w10").c2b.state)
	agi.call(0.5)
	var atk: float = a.param(2) + a.param(6)
	var logs := _act(lg, a, 3644, e)
	_check("w10_fast_two", _hits(logs, a, e) == 2 and not a.state_ids.has(sid), _hits(logs, a, e))
	var sh := _shape(lg, a, 3644, [e])
	_check("w10_fast_coef", _near(_f(a, e, sh.skill) / XTianqiSkills.level_scale(a), _w(a, ["atk", "agi"]) * _pct("w10", "back_pct")), [_f(a, e, sh.skill), atk])
	_check("w10_same_id", int(sh.skill.id) == 3644)
	_recast_gear(a)
	lg.recast = true
	logs = _act(lg, a, 3644, e)
	_check("w10_recast_form", _recast_hits(logs, a, e) == 2, _recast_hits(logs, a, e))
	agi.call(2.0)
	logs = _act(lg, a, 3644, e)
	_check("w10_slow_one", _hits(logs, a, e) == 2 and _recast_hits(logs, a, e) == 1 and a.state_ids.has(sid), _hits(logs, a, e))
	lg.recast = false
	a.equips[1] = null
	_check("w10_buff", int(a.state_turns.get(sid, 0)) == 2 and _near(a.param(6), (atk - a.param(2)) * 1.1), [a.state_turns.get(sid), a.param(6)])
	_act(lg, a, 3644, e)
	_check("w10_no_stack", a.state_ids.count(sid) == 1 and _near(a.param(6), (atk - a.param(2)) * 1.1))
	sh = _shape(lg, a, 3644, [e])
	_check("w10_slow_coef", _near(_f(a, e, sh.skill) / XTianqiSkills.level_scale(a), _w(a, ["atk", "agi"]) * _pct("w10", "slow_pct")))
	agi.call(1.0)
	_check("w10_equal_not_fast", e.param(6) == a.param(6) and not _texts(_shape(lg, a, 3644, [e]).logs).contains("绕背"), [a.param(6), e.param(6)])
	var hell := _shape(lg, a, 4811, [e])
	_check("w10_shishen", int(hell.skill.id) == 4811 and hell.skill.has(XTianqiWeakAffix.SHAPE))
	_exclusive(a, "")
	XTianqiWeakAffix.root_begin(lg, lg.actors[1], {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	_check("w10_unequip_buff", not a.state_ids.has(sid))
	var seen := {}
	for i in 40:  # 没戴：照旧掷变招
		seen[_hits(_act(lg, a, 3644, e), a, e)] = true
	_check("w10_bare_random", seen.size() >= 2, seen)
	lg.end_battle(0)


# ---- 12 ----

func _profile(lg, weak: bool) -> Array:
	var out := []
	for x in lg.enemies:
		var w: Array = XTianqiElements.enemy_profile(x, lg, lg.state).weak
		if w.is_empty() != weak:
			out.append(x)
	return out


func _sigai() -> void:
	var lg := _logic([12, 1, 2], 144)
	var a := _ready_actor(lg, 12, [66, 65, 318, 2839], "w12")
	var e: XEnemy = lg.enemies[0]
	var real := e.enemy_id
	for id in range(1, XDB.table("Enemies").size()):  # 借一个守层者的档案：有弱点的
		if XGuardianRework.floor_of(id) >= 5:
			e.enemy_id = id
			if not XTianqiElements.enemy_profile(e, lg, lg.state).weak.is_empty():
				break
	var weak: Array = XTianqiElements.enemy_profile(e, lg, lg.state).weak
	_check("w12_fixture", not weak.is_empty(), weak)
	_check("w12_flame_coef", _near(_f(a, e, XDB.rec("Skills", 66)) / XTianqiSkills.level_scale(a), a.param(2) * 2.0))
	_check("w12_before", not _shape(lg, a, 65, [e]).skill.has(XTianqiWeakAffix.SHAPE))
	_act(lg, a, 66, e)
	_check("w12_learned", int(_stock(lg, a, "w12").get("el", 0)) == int(weak[0]) and str(XTianqiWeakAffix.badges(lg, a)).contains("变色"), XTianqiWeakAffix.badges(lg, a))
	for id in [65, 318, 2839]:
		var sk: Dictionary = _shape(lg, a, id, [e]).skill
		var raw := XTianqiWeakAffix.skill_view(XDB.rec("Skills", id), a)
		_check("w12_el_%d" % id, XDamage.action_elements(sk, a) == [int(weak[0])] and XDamage.conversion_id(sk, a) == int(weak[0]) and XDamage.is_physical(sk) and XDamage.original_elements(sk, a) == XDamage.original_elements(raw, a), XDamage.action_elements(sk, a))
		_check("w12_pct_%d" % id, _near(_f(a, e, sk), _f(a, e, raw) * _pct("w12", "weak_pct")))
		var o := {"critical": false, "variance": false, "vars": lg.vars(), "tianqi_logic": lg}
		o.rawValue = _f(a, e, sk)
		var x := float(XDamage.calculate(sk, a, e, o).value)
		o.rawValue = _f(a, e, raw)
		var y := float(XDamage.calculate(raw, a, e, o).value)
		_check("w12_125_%d" % id, _near(x / y, 1.25 * _pct("w12", "weak_pct")), x / y)
	_check("w12_flame_native", not _shape(lg, a, 66, [e]).skill.has(XTianqiWeakAffix.SHAPE))
	var none: XEnemy = null
	for x in lg.enemies:
		if XTianqiElements.enemy_profile(x, lg, lg.state).weak.is_empty():
			none = x
	if none == null:
		e.enemy_id = real
		none = e
	_check("w12_other_no90", _near(_f(a, none, _shape(lg, a, 65, [none]).skill), _f(a, none, XDB.rec("Skills", 65))))
	_act(lg, a, 66, none)
	_check("w12_none_physical", int(_stock(lg, a, "w12").get("el", 9)) == 0 and not _shape(lg, a, 65, [none]).skill.has(XTianqiWeakAffix.SHAPE))
	lg.end_battle(0)


# ---- 20 ----

func _kick(lg, a: XActor, e, tp: float) -> Array:
	a.mp = a.mmp
	a.tp = tp
	a.cooldowns.clear()
	e.hp = e.mhp
	return lg.act(a, XDB.rec("Skills", 530), e)


func _bolun() -> void:
	var lg := _logic([20, 1, 2])
	var a := _ready_actor(lg, 20, [530, 4851], "w20")
	var e: XEnemy = lg.enemies[0]
	var cost := float(lg.skill_cost(a, XDB.rec("Skills", 530)).tp)
	_check("w20_cost", _near(cost, 35.0), cost)
	_exclusive(a, "")
	var base := _hits(_kick(lg, a, e, 100), a, e)
	_check("w20_bare", base == 6 and a.tp >= 60.0, [base, a.tp])
	_exclusive(a, "w20")
	for row in [[cost, 0], [cost + 9, 0], [cost + 10, 1], [cost + 39, 3], [cost + 60, 6], [100.0, 6]]:
		var n := _hits(_kick(lg, a, e, row[0]), a, e)
		_check("w20_tp_%d" % int(row[0]), n == 6 + int(row[1]) and a.tp < 1.0, [n, a.tp])
	_recast_gear(a)
	lg.recast = true
	var logs := _kick(lg, a, e, 100)
	_check("w20_recast_same", _recast_hits(logs, a, e) == 12 and _hits(logs, a, e) == 24, [_recast_hits(logs, a, e), _hits(logs, a, e)])
	lg.recast = false
	a.equips[1] = null
	a.tp = 65
	var sk: Dictionary = _shape(lg, a, 530, [e]).skill
	var head := XTianqiWeakC2B.seg_view(sk, 5)
	var tail := XTianqiWeakC2B.seg_view(sk, 6)
	_check("w20_seg_coef", head.is_empty() and _near(_f(a, e, tail), _f(a, e, XDB.rec("Skills", 530)) * _pct("w20", "pct")))
	# 混乱时不清 TP、不加段（复核 P3-1）
	lg._state_add(a, 124)
	a.tp = 65
	sk = _shape(lg, a, 530, [lg.actors[1]]).skill
	_check("w20_confused", XConfusion.confused(a) and not sk.has(XTianqiWeakAffix.SHAPE) and a.tp == 65.0, [XConfusion.confused(a), a.tp])
	lg._state_remove(a, 124)
	lg.end_battle(0)


# ---- 32 ----

class CritLogic extends RollLogic:
	var cr := 0.33
	func item_cri(u: XBattler, skill: Dictionary, dt: XBattler) -> float:
		var v := super(u, skill, dt)
		return v if v == 1.0 or XTianqiWeakC2B.crit_verdict(self, u) != 0 else cr


func _niefeili() -> void:
	var lg := _logic([32, 1, 2])
	var a := _ready_actor(lg, 32, [1696, 1699, 1698], "w32")
	var e: XEnemy = lg.enemies[0]
	var sk := XDB.rec("Skills", 1696)
	a.state_data["x"] = 0
	var rate := lg.item_cri(a, sk, e)
	_check("w32_fixture", rate > 0.0 and rate < 1.0, rate)
	var crits := []
	var bank := 0.0
	var ok := true
	for i in 45:
		var want := bank + rate * 100.0 >= 100.0
		bank += rate * 100.0 - (100.0 if want else 0.0)
		var rows := _hit_rows(_act(lg, a, 1696, e), a, e)
		ok = ok and not rows.is_empty() and rows.all(func(r): return bool(r.get("critical", false)) == want)
		crits.append(want)
	_check("w32_exact", ok and crits.has(true) and absf(float(_stock(lg, a, "w32").v) - bank) < 0.01, [_stock(lg, a, "w32"), bank, crits.count(true)])
	_check("w32_badge", str(XTianqiWeakAffix.badges(lg, a)).contains("强袭"))
	# 全体招一次只加一回、整招同暴
	_stock(lg, a, "w32").v = 0.0
	var aoe := XDB.rec("Skills", 1698)
	if int(aoe.damage.type) in [1, 5]:
		_act(lg, a, 1698, e)
		_check("w32_aoe_once", float(_stock(lg, a, "w32").v) <= lg.item_cri(a, aoe, e) * 100.0 + 0.01, _stock(lg, a, "w32"))
	else:
		_check("w32_aoe_once", true, "不造成伤害")
	# 再次释放跟着首放、不另加
	_recast_gear(a)
	lg.recast = true
	_stock(lg, a, "w32").v = 99.99
	var rows2 := _hit_rows(_act(lg, a, 1696, e), a, e)
	_check("w32_recast_crit", rows2.size() >= 2 and rows2.all(func(r): return bool(r.critical)) and absf(float(_stock(lg, a, "w32").v) - (99.99 + rate * 100.0 - 100.0)) < 0.5, [rows2.size(), _stock(lg, a, "w32")])
	lg.recast = false
	a.equips[1] = null
	# 暴击伤害加成按八成
	_check("w32_cut", XTianqiWeakC2B.crit_cut(lg, a, 2.0) == 0.0)
	XTianqiWeakAffix.root_begin(lg, a, sk)
	XTianqiWeakAffix.root_skill(lg, sk)
	_stock(lg, a, "w32").v = 99.99
	XTianqiWeakAffix._frame(lg).main = e
	XTianqiWeakAffix.reshape(lg, a, sk, [e])
	_check("w32_cut", _near(XTianqiWeakC2B.crit_cut(lg, a, 2.0), 1.0 - _pct("w32", "crit_pct")) and lg.item_cri(a, sk, e) == 1.0)
	XTianqiWeakAffix.push_kind(lg, XTianqiWeakAffix.COUNTER)
	_check("w32_counter_native", XTianqiWeakC2B.crit_verdict(lg, a) == 0 and _near(lg.item_cri(a, sk, e), rate))
	XTianqiWeakAffix.pop_kind(lg)
	XTianqiWeakAffix.root_end(lg)
	lg.end_battle(0)
	# 本来就必暴：每次攒 50，满了那次威力 115%；和没满时的规则共用一份，每次只走一条
	XState.current = lg.state
	var cl := CritLogic.new()
	cl.cr = 1.0
	cl.setup(144, lg.state, XBattleRandom.create("t883"))
	_stock(cl, a, "w32").v = 50.0
	for x in cl.enemies:
		x.hidden = false
		x.add_param(0, 1e12)
		x.hp = x.mhp
	var ce: XEnemy = cl.enemies[0]
	_stock(cl, a, "w32").v = 0.0
	_act(cl, a, 1696, ce)
	_check("w32_full_bank", float(_stock(cl, a, "w32").v) == 50.0, _stock(cl, a, "w32"))
	var r32 := _shape(cl, a, 1696, [ce])
	_check("w32_full_power", _near(_f(a, ce, r32.skill), _f(a, ce, sk) * _pct("w32", "full_pct")) and float(_stock(cl, a, "w32").v) == 0.0, [_f(a, ce, r32.skill), _f(a, ce, sk), _stock(cl, a, "w32")])
	_stock(cl, a, "w32").v = 50.0
	rows2 = _hit_rows(_act(cl, a, 1696, ce), a, ce)
	_check("w32_full_crit", not rows2.is_empty() and rows2.all(func(r): return bool(r.critical)) and float(_stock(cl, a, "w32").v) == 0.0, _stock(cl, a, "w32"))
	# 通用书的伤害技、普攻也吃这 15%（复核 P2-1）
	for id in [OUT_SKILL, 1]:
		_stock(cl, a, "w32").v = 50.0
		r32 = _shape(cl, a, id, [ce])
		var plain := absf(float(XFormulaExecution.run_item(XDB.rec("Skills", id), a, ce, {}).value))
		var power := absf(float(XFormulaExecution.run_item(r32.skill, a, ce, {}).value))
		_check("w32_full_power_%d" % id, plain > 0.0 and _near(power, plain * _pct("w32", "full_pct")) and float(_stock(cl, a, "w32").v) == 0.0, [power, plain, _stock(cl, a, "w32")])
	var old: Dictionary = XDB.rec("Skills", 1696).duplicate(true)  # 假装是没改写过的老招：公式不认威力改写
	old.damage.formulaProgram = {"version": 1, "status": "unsupported"}
	_stock(cl, a, "w32").v = 50.0
	XTianqiWeakAffix.root_begin(cl, a, old)
	XTianqiWeakAffix.root_skill(cl, old)
	XTianqiWeakAffix._frame(cl).main = ce
	_check("w32_full_old_kept", XTianqiWeakAffix.reshape(cl, a, old, [ce]).is_empty() and float(_stock(cl, a, "w32").v) == 50.0, _stock(cl, a, "w32"))
	XTianqiWeakAffix.root_end(cl)
	_stock(cl, a, "w32").v = 50.0
	cl.cr = 0.4  # 掉到 100% 以下：回到攒暴击，这一次没满、整招不暴
	rows2 = _hit_rows(_act(cl, a, 1696, ce), a, ce)
	_check("w32_switch_down", not rows2.is_empty() and rows2.all(func(r): return not bool(r.get("critical", false))) and absf(float(_stock(cl, a, "w32").v) - 90.0) < 0.01, _stock(cl, a, "w32"))
	r32 = _shape(cl, a, 1696, [ce])
	_check("w32_switch_no_power", _near(_f(a, ce, r32.skill), _f(a, ce, sk)) and absf(float(_stock(cl, a, "w32").v) - 30.0) < 0.01, _stock(cl, a, "w32"))
	_stock(cl, a, "w32").v = 90.0
	cl.cr = 1.0  # 又满了：只给威力，不打暴伤折，余数留着
	r32 = _shape(cl, a, 1696, [ce])
	_check("w32_switch_up", _near(_f(a, ce, r32.skill), _f(a, ce, sk) * _pct("w32", "full_pct")) and float(_stock(cl, a, "w32").v) == 40.0 and XTianqiWeakC2B.crit_cut(cl, a, 2.0) == 0.0, _stock(cl, a, "w32"))
	cl.end_battle(0)


# ---- 52 ----

func _wukong() -> void:
	_on("w52")
	var st := _logic([52, 1, 2])
	var a := _ready_actor(st, 52, [6013, 6012], "w52")
	var lg := RollLogic.new()  # 戴着开战才有开场元气
	lg.setup(144, st.state, XBattleRandom.create("t883"))
	for x in lg.enemies:
		x.hidden = false
		x.add_param(0, 1e12)
		x.hp = x.mhp
	var e: XEnemy = lg.enemies[0]
	var ball := XDB.rec("Skills", 6013)
	_check("w52_start", XTianqiWeakC2B.qi(lg, a) == 16 and str(XTianqiWeakAffix.badges(lg, a)).contains("16/24"), XTianqiWeakAffix.badges(lg, a))
	var logs := _act(lg, a, 6013, e)
	_check("w52_small", _hits(logs, a) == 1 and XTianqiWeakC2B.qi(lg, a) == 9 and a.cooldown_left(6013) <= 0, [_hits(logs, a), XTianqiWeakC2B.qi(lg, a)])
	var sk: Dictionary = _shape(lg, a, 6013, [e]).skill
	_check("w52_small_coef", _near(_f(a, e, sk) / XTianqiSkills.level_scale(a), _w(a, ["atk", "mat"]) * _pct("w52", "small_pct")))
	var small_mp: int = lg.skill_cost(a, ball).mp
	_stock(lg, a, "w52").v = 24
	var full_mp: int = lg.skill_cost(a, ball).mp
	_check("w52_mp", small_mp > 0 and absf(float(small_mp) / full_mp - _pct("w52", "small_mp") / 0.2) < 0.01, [small_mp, full_mp])
	_stock(lg, a, "w52").v = 8
	_act(lg, a, 6013, e)  # 出手前会补满蓝
	_check("w52_mp_paid", absf(a.mmp - a.mp - small_mp) < 1.0, [a.mmp, a.mp, small_mp])
	_stock(lg, a, "w52").v = 7
	a.mp = a.mmp
	_check("w52_blocked", not lg.can_use(a, ball))
	_stock(lg, a, "w52").v = 8
	_check("w52_usable", lg.can_use(a, ball))
	_next_turn(lg)
	_stock(lg, a, "w52").v = 24
	logs = _act(lg, a, 6013, e)
	var n := _hits(logs, a, e)
	_check("w52_full", n == 4 and _hits(logs, a) == 3 + lg.alive(lg.enemies).size() and XTianqiWeakC2B.qi(lg, a) == 1, [n, _hits(logs, a), XTianqiWeakC2B.qi(lg, a)])
	_next_turn(lg)
	_stock(lg, a, "w52").v = 0
	for i in 3:
		_act(lg, lg.actors[1], 1, e)
	_act(lg, lg.actors[2], XBattleLogic.GUARD_SKILL, null)
	_check("w52_guard_no", XTianqiWeakC2B.qi(lg, a) == 3, XTianqiWeakC2B.qi(lg, a))
	for i in 3:
		_act(lg, lg.actors[2], 1, e)
	_check("w52_turn_cap", XTianqiWeakC2B.qi(lg, a) == 4)
	_next_turn(lg)
	_stock(lg, a, "w52").v = 24
	_act(lg, lg.actors[1], 1, e)
	_check("w52_cap", XTianqiWeakC2B.qi(lg, a) == 24)
	_recast_gear(a)
	lg.recast = true
	_next_turn(lg)
	_stock(lg, a, "w52").v = 16
	logs = _act(lg, a, 6013, e)
	_check("w52_recast", _recast_hits(logs, a) == 1 and XTianqiWeakC2B.qi(lg, a) == 9, [_recast_hits(logs, a), XTianqiWeakC2B.qi(lg, a)])
	lg.recast = false
	a.equips[1] = null
	a.param_refresh()
	for i in [1, 2]:
		lg.actors[i].hp = 0.0
		lg.actors[i].add_state(1)
	_next_turn(lg)
	_stock(lg, a, "w52").v = 0
	a.mp = a.mmp
	a.cooldowns.clear()
	_check("w52_alone_usable", lg.can_use(a, ball))
	logs = _act(lg, a, 6013, e)
	_check("w52_alone_native", _hits(logs, a, e) == 4 and a.cooldown_left(6013) > 0, [_hits(logs, a, e), a.cooldown_left(6013)])
	_check("w52_alone_no_qi", XTianqiWeakC2B.qi(lg, a) == 0, XTianqiWeakC2B.qi(lg, a))  # 复核 P2-2：没有队友可借
	_stock(lg, a, "w52").v = 8
	a.mp = a.mmp
	_check("w52_alone_cd", not lg.can_use(a, ball))
	lg.actors[1].remove_state(1)
	lg.actors[1].hp = lg.actors[1].mhp
	_check("w52_revive_same_turn", lg.can_use(a, ball), a.cooldown_left(6013))  # 队友同回合起来：当回合就能放
	_act(lg, lg.actors[1], 1, e)
	_check("w52_revive_cd_gone", a.cooldown_left(6013) <= 0 and XTianqiWeakC2B.qi(lg, a) == 9, [a.cooldown_left(6013), XTianqiWeakC2B.qi(lg, a)])
	lg.end_battle(0)


# ---- 58 ----

func _xiaoqing() -> void:
	var lg := _logic([58, 1, 2])
	var a := _ready_actor(lg, 58, [2108, 2115, OUT_SKILL], "w58")
	var e: XEnemy = lg.enemies[0]
	var own := [6140, 2108, 2115, 10711, 1, 2]
	_check("w58_outside", XTianqiWeakC2B.is_outside(OUT_SKILL) and own.all(func(x): return not XTianqiWeakC2B.is_outside(x)))
	var logs := _act(lg, a, OUT_SKILL, e)
	_check("w58_need_sword", not _texts(logs).contains("剑气"))
	a.equips[0].wtypeId = 2
	_next_turn(lg)
	_check("w58_wtype", XTianqiWeakC2B.has_sword(a))
	var bare := _hits(logs, a, e)
	a.tp = 0
	logs = _act(lg, a, OUT_SKILL, e)
	_check("w58_chase", _hits(logs, a, e) == bare + 1 and _texts(logs).contains("剑气"), [bare, _hits(logs, a, e)])
	logs = _act(lg, a, OUT_SKILL, e)
	_check("w58_once", _hits(logs, a, e) == bare, _hits(logs, a, e))
	_next_turn(lg)
	logs = _act(lg, a, 2108, e)
	_check("w58_own_no", _hits(logs, a, e) == 1)
	var tp := func(id: int) -> float:
		a.mp = a.mmp
		a.tp = 0
		e.hp = e.mhp
		lg.act(a, XDB.rec("Skills", id), e)
		return float(a.tp)
	var worn: float = tp.call(2108)
	_exclusive(a, "")
	a.equips[0].wtypeId = 2
	var plain: float = tp.call(2108)
	_check("w58_tp", _near(plain - worn, 10.0) or worn < plain * 0.5, [worn, plain])
	_exclusive(a, "w58")
	a.equips[0].wtypeId = 2
	_recast_gear(a)
	lg.recast = true
	_next_turn(lg)
	logs = _act(lg, a, OUT_SKILL, e)
	_check("w58_recast_one", _hits(logs, a, e) == bare * 2 + 1, [_hits(logs, a, e), bare])
	lg.recast = false
	# 主目标倒了：不追、不占次数
	_next_turn(lg)
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", OUT_SKILL))
	XTianqiWeakAffix.note_hit(lg, a, XDB.rec("Skills", OUT_SKILL), e, {"type": "hit", "hp": 1.0})
	XTianqiWeakAffix._frame(lg).main = e
	e.hp = 0.0
	e.add_state(1)
	_check("w58_dead_void", XTianqiWeakAffix.root_end(lg).is_empty() and XTianqiWeakAffix.turn_count(lg, a, "w58") == 0)
	lg.end_battle(0)


# ---- 97 ----

func _chihu() -> void:
	var lg := _logic([97, 1, 2])
	var a := _ready_actor(lg, 97, [7056, 7057, 7059, 7061], "w97")
	var e: XEnemy = lg.enemies[0]
	var sid := int(XTianqiWeakAffix.entry("w97").c2b.state)
	var t0 := a.tgr
	_check("w97_tgr_base", t0 == 0.0, t0)
	a.hp = 1.0
	_act(lg, a, 7057, e)
	_check("w97_no_body_no_heal", a.hp <= 1.5, a.hp)
	_act(lg, a, 7059, a)
	_check("w97_body", a.state_ids.has(sid) and int(a.state_turns[sid]) == 3 and _near(a.tgr, 2.0), [a.state_turns.get(sid), a.tgr])
	_act(lg, a, 7059, a)
	_check("w97_refresh", a.state_ids.count(sid) == 1 and _near(a.tgr, 2.0))
	a.hp = 1.0
	var logs := _act(lg, a, 7057, e)
	var dealt := 0.0
	for r in _hit_rows(logs, a, e):
		dealt += float(r.hp)
	var want := minf(dealt * 0.1 * 0.5 / 0.13, a.mhp * 0.2)  # 夹具的基础伤害是 0.13、没有仓库倍率：按去天启注视前的 0.5 折回（真实局 1.0＋怪承伤 1，正好 ×1）
	_check("w97_heal", dealt > 0.0 and absf(a.hp - 1.0 - want) <= maxf(2.0, want * 0.01), [a.hp, want, dealt, a.mhp])
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 7057))
	XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", 7057))
	XTianqiWeakAffix.note_hit(lg, a, XDB.rec("Skills", 7057), e, {"type": "hit", "hp": 1e13})
	a.hp = 1.0
	XTianqiWeakAffix.root_end(lg)
	_check("w97_cap", _near(a.hp - 1.0, a.mhp * 0.2), [a.hp, a.mhp])
	a.skill_ids.erase(7061)
	a.remove_state(sid)
	_act(lg, a, 7059, a)
	_check("w97_need_7061", not a.state_ids.has(sid))
	a.learn_skill(7061)
	_act(lg, a, 7059, a)
	_exclusive(a, "")
	XTianqiWeakAffix.root_begin(lg, lg.actors[1], {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	_check("w97_unequip", not a.state_ids.has(sid) and _near(a.tgr, t0))
	_exclusive(a, "w97")
	_act(lg, a, 7059, a)
	lg.end_battle(0)
	_check("w97_battle_end", not a.state_ids.has(sid))


# ---- 156 ----

func _change() -> void:
	var lg := _logic([156, 1, 2])
	var a := _ready_actor(lg, 156, [10558, 10035], "w156")
	lg.turn = 1
	var stream := XRandomStream.create(XRandomStream.hex64(9), "t883")
	var full: Dictionary = _shape(lg, a, 10558, lg.enemies).skill
	lg.turn = 2
	var half: Dictionary = _shape(lg, a, 10558, lg.enemies).skill
	var hi := true
	var lo := true
	var sum := 0.0
	for i in 400:
		var v := XDamage.apply_variance(10000.0, 60, stream)
		var h := v + XTianqiWeakC2B.moon_shift(full, 10000.0, v)
		var l := v + XTianqiWeakC2B.moon_shift(half, 10000.0, v)
		hi = hi and h >= 10000.0 and h <= 16000.0
		lo = lo and l <= 10000.0 and l >= 4000.0
		sum += h
	_check("w156_hi", hi and absf(sum / 400.0 - 12000.0) < 250.0, sum / 400.0)
	_check("w156_lo", lo)
	_check("w156_native", XTianqiWeakC2B.moon_shift(XDB.rec("Skills", 10558), 10000.0, 12000.0) == 0.0)
	_check("w156_full_95", _near(_f(a, lg.enemies[0], full), _f(a, lg.enemies[0], half) * _pct("w156", "full_pct")))
	lg.turn = 1
	for x in lg.actors:
		x.hp = 1.0
	_act(lg, a, 10558, lg.enemies[0])
	_check("w156_full_no_heal", lg.actors.all(func(x): return x.hp < 2.0) and XTianqiWeakAffix.badges(lg, a).has("月圆"), lg.actors.map(func(x): return x.hp))
	lg.turn = 2
	var logs := _act(lg, a, 10558, lg.enemies[0])
	var dealt := 0.0
	for r in _hit_rows(logs, a):
		dealt += float(r.hp)
	var want := minf(dealt * 0.05 * 0.5 / 0.13, a.mhp * 0.2) / 3.0  # 同 w97_heal
	_check("w156_new_heal", dealt > 0.0 and lg.actors.all(func(x): return absf(minf(want * x.rec, x.mhp - 1.0) - (x.hp - 1.0)) <= maxf(2.0, want * 0.01)), [want, lg.actors.map(func(x): return x.hp)])
	_recast_gear(a)
	lg.recast = true
	for x in lg.actors:
		x.hp = 1.0
	logs = _act(lg, a, 10558, lg.enemies[0])
	_check("w156_recast_form", str(_recast_skill(logs).get(XTianqiWeakAffix.SHAPE, {}).get("moon", "")) == "new")
	_check("w156_recast_heal_once", _texts(logs).count("月华洒落") == 1, _texts(logs))
	lg.recast = false
	XTianqiWeakAffix.turn_begin(lg)
	_check("w156_weak_ver", str(_shape(lg, a, 10035, lg.enemies).skill.get(XTianqiWeakAffix.SHAPE, {}).get("moon", "")) == "new" and not _shape(lg, a, 10739, lg.enemies).skill.has(XTianqiWeakAffix.SHAPE))
	lg.end_battle(0)


## 几项各×1 的底数：副属性、双攻按 T870 折算（折算开着时）
func _w(a: XActor, keys: Array) -> float:
	var st := {}
	for k in keys:
		st[k] = 1.0
	if XTianqiBase.fold_on(a):
		st = XTianqiBase.fold_stats(st)
	var v := 0.0
	for k in st:
		v += float(st[k]) * a.param({"atk": 2, "mat": 4, "agi": 6}[k])
	return v
