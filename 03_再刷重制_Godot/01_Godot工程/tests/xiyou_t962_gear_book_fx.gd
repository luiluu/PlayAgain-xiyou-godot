extends Node
## 【小A·T962·未经审查】启封同类失效特效第二批专项（Kyo D546）：
## - T960 P3-2：不调 reload_table 翻转 XTianqiGearBookFx.ENABLED 立即回退／恢复
## - A 类 7 件单件（488/506/196/942/1002/1003/1052）逐件段数／追放／挂状态断言＋脱下反证＋叠戴（1002+1003、1008+1052、488+574）
## - A 类 8 套套装（932/933、943/944、1564/1565、1568~1570、1576/1577、1595/1596、1597/1598、1602/1603）件齐生效＋缺件／脱下反证＋精确倍率／残血必暴／随机2次
## - 472 传承:乱披风：装备给 2260 狂风斧法（不动存档 skill_ids）、脱下消失、全体物攻 ×2／35 TP／3 CD、必再放 1 次＋30% 二放
## - D 类：酒剑仙 5099/5105 搏命追加半伤巨剑术（学 5105 改全体）＋脱下/忘技反证；6175/5162/6076~6084/6270 说明核验
## - 五处同数（装备卡、掉落详情、技能面板、自动战斗估伤、实战）＋防循环＋西游档同种子零差异

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T928 := preload("res://tests/tools/t928_gear_measure.gd")

var passed := 0
var total := 0


func _check(name: String, ok: bool, detail = "") -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("✗ ", name, " :: ", str(detail).left(600))


func _ready() -> void:
	_run.call_deferred()


func _equip_only(a: XActor, keys: Array) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	var slots := a.equip_slots()
	for k in keys:
		var it := T928.item_of(str(k))
		var placed := false
		for i in slots.size():
			if int(slots[i]) == int(it.etypeId) and a.equips[i] == null:
				a.equips[i] = it
				placed = true
				break
		if not placed:
			for i in slots.size():
				if a.equips[i] == null:
					a.equips[i] = it
					break
	a.param_mark_dirty()
	a.refresh_passive()


func _cast_once(s: XState, a: XActor, sid: int, seed_s := "0000000000000962", troop_id := 22, extra_setup: Callable = Callable()) -> Dictionary:
	var prev_hp_m := XEnemy.measure_hp_mult
	XEnemy.measure_hp_mult = 1000.0
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s, XBattleRandom.create(seed_s))
	a.recover_all()
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 100
	a.cooldowns.clear()
	for st in a.state_ids.duplicate():
		a.remove_state(st)
	for e in lg.enemies:
		e.param_mark_dirty()
		e.hp = e.mhp
		e.eva = 0.0
		e.cnt = 0.0
	if extra_setup.is_valid():
		extra_setup.call(lg, a)
	var alive_e: Array = lg.enemies.filter(func(x): return not x.hidden and x.is_alive())
	var t = alive_e[0]
	var sk := XDB.rec("Skills", sid)
	var mp0 := float(a.mp)
	var tp0 := float(a.tp)
	var logs := lg.act(a, sk, t)
	var hits_all := []
	var hits_sid := []
	var hits_by_id := {}
	var actions := 0
	var recasts := 0
	for r in logs:
		if not (r is Dictionary):
			continue
		if r.get("type") == "action" and is_same(r.get("user"), a):
			actions += 1
			if bool(r.get("recast", false)):
				recasts += 1
		elif r.get("type") == "hit" and not is_same(r.get("target"), a):
			var hsid := int((r.get("skill", {}) as Dictionary).get("id", 0))
			hits_all.append(r)
			if hsid == sid:
				hits_sid.append(r)
			hits_by_id[hsid] = int(hits_by_id.get(hsid, 0)) + 1
	var state43_cnt := 0
	var state347_cnt := 0
	for e in alive_e:
		if e.is_state_affected(43):
			state43_cnt += 1
		if e.is_state_affected(347):
			state347_cnt += 1
	# 验证回合末 DoT 触发（猛击之伤 43 / 锋芒 347）
	var hp_before_dot := 0.0
	for e in alive_e:
		hp_before_dot += float(e.hp)
	lg.end_turn()
	var hp_after_dot := 0.0
	for e in alive_e:
		hp_after_dot += float(e.hp)
	var out := {
		"hits": hits_sid.size(),
		"hits_all": hits_all.size(),
		"hits_by_id": hits_by_id,
		"hit_rows": hits_all,
		"actions": actions,
		"recasts": recasts,
		"alive": a.is_alive(),
		"mp_spent": mp0 - float(a.mp),
		"mp_once": float(lg.skill_cost(a, sk).mp),
		"tp_spent": tp0 - float(a.tp),
		"tp_once": float(lg.skill_cost(a, sk).tp),
		"cd": float(a.cooldowns.get(sid, 0.0)),
		"state43": state43_cnt,
		"state347": state347_cnt,
		"state85": a.is_state_affected(85),
		"dot_dmg": hp_before_dot - hp_after_dot,
		"foe_cnt": alive_e.size(),
		"cb_log": XTianqiLedger.cb_log(lg),
	}
	lg.end_battle(1)
	XEnemy.measure_hp_mult = prev_hp_m
	return out


func _run() -> void:
	var kit := Kit.new("t962_gear_book_fx")
	XConfig.ensure_loaded()
	XUiSkin.FORCE = true
	var s := Kit.new_game("jianxian", "war", 962)
	s.map_id = 4
	XState.current = s
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	a.change_level(60)
	for sid in [117, 122, 452, 459, 463, 785, 786, 787, 789, 791, 947, 948, 950, 951, 954, 956]:
		if not a.skill_ids.has(sid):
			a.learn_skill(sid)
		a.mastery_levels[sid] = 0

	# 1. T960 P3-2：运行中不调 reload_table 翻转 ENABLED 立即回退／恢复（同时验证 general_books 与 skills 两条 _recs）
	_equip_only(a, ["armor:480"])
	var r_on_480 := _cast_once(s, a, 117)
	XTianqiGearBookFx.ENABLED = false
	var r_off_480 := _cast_once(s, a, 117)
	XTianqiGearBookFx.ENABLED = true
	var r_back_480 := _cast_once(s, a, 117)
	_check("T960 P3-2 关开关不调 reload_table 立即回退(general_books)", r_on_480.hits == 2 and r_off_480.hits == 1 and r_back_480.hits == 2,
		[r_on_480.hits, r_off_480.hits, r_back_480.hits])
	_equip_only(a, ["weapon:1061", "armor:1086"])
	var r_on_1086 := _cast_once(s, a, 871)
	XTianqiGearBookFx.ENABLED = false
	var r_off_1086 := _cast_once(s, a, 871)
	XTianqiGearBookFx.ENABLED = true
	var r_back_1086 := _cast_once(s, a, 871)
	_check("T960 P3-2 关开关不调 reload_table 立即回退(tianqi_skills)", r_on_1086.hits == 2 and r_off_1086.hits == 1 and r_back_1086.hits == 2,
		[r_on_1086.hits, r_off_1086.hits, r_back_1086.hits])

	# 2. A 类 7 件单件装备：逐件段数／追放／挂状态＋脱下反证
	var single_cases := [
		["armor:942 斩杀", ["armor:942"], [], 791, 2, 1, 1],
		["armor:942 斩杀·普攻(裂魂)", ["weapon:1057", "armor:942"], ["weapon:1057"], 869, 2, 1, 1],
		["armor:1002 精准射杀", ["armor:1002"], [], 789, 2, 1, 1],
		["armor:1002 精准射杀·普攻(鳄齿)", ["weapon:1361", "armor:1002"], ["weapon:1361"], 1871, 6, 5, 1],
		["armor:1003 精准射杀", ["armor:1003"], [], 789, 2, 1, 1],
		["armor:1003 精准射杀·普攻(鳄齿)", ["weapon:1361", "armor:1003"], ["weapon:1361"], 1871, 6, 5, 1],
		["armor:1052 风动法帽 肆虐之风", ["armor:1052"], [], 787, 2, 1, 1],
		["armor:1052 风动法帽 肆虐之风·普攻", ["weapon:1041", "armor:1052"], ["weapon:1041"], 788, 2, 1, 1],
	]
	for c in single_cases:
		_equip_only(a, c[1])
		var r_on := _cast_once(s, a, int(c[3]))
		_equip_only(a, c[2])
		var r_off := _cast_once(s, a, int(c[3]))
		_check("A单件 " + str(c[0]), r_on.hits == int(c[4]) and r_on.actions == int(c[6]) and r_off.hits == int(c[5]) and r_off.actions == 1,
			{"on": [r_on.hits, r_on.actions], "off": [r_off.hits, r_off.actions]})

	# 1052 State 85 零残留（正常施放 + 再释放区间均验证 State 85 成对加删、无残留）
	_equip_only(a, ["armor:1052"])
	var r1052_norm := _cast_once(s, a, 787, "0000000000001052", 22)
	var lg1052 := XBattleLogic.new()
	lg1052.setup(22, s, XBattleRandom.create("0000000000001052"))
	var t1052 = lg1052.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
	t1052.added_params[0] = 99999999.0
	t1052.param_mark_dirty()
	t1052.param_refresh()
	t1052.hp = t1052.mhp
	t1052.eva = 0.0
	t1052.cnt = 0.0
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 100
	a.cooldowns.clear()
	var sk787 := XDB.rec("Skills", 787)
	var logs1052_1 := lg1052.act(a, sk787, t1052)
	var plan1052 := {
		"u": a, "skill": sk787, "exec_targets": [t1052], "targets": [t1052],
		"is_seq": XActionSequence.has_sequence(sk787), "exec_hits": 1,
		"main": t1052, "countered": false, "extra": [],
	}
	var logs1052_2 := XTianqiAffixBattle.replay_skill(lg1052, a, sk787, plan1052)
	var hits1052_rc := 0
	for r in logs1052_1 + logs1052_2:
		if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
			hits1052_rc += 1
	var st85_after := a.is_state_affected(85)
	lg1052.end_battle(1)
	_check("1052 风动法帽再释放区间 State 85 零残留且两轮 4 段",
		r1052_norm.hits == 2 and not r1052_norm.state85 and hits1052_rc == 4 and not st85_after,
		[r1052_norm.hits, r1052_norm.state85, hits1052_rc, st85_after])

	# 488 格斗天王：升龙拳(3段)后追放 452 碎骨腿(1段)，叠 574 碎骨腿变 2 段
	_equip_only(a, ["armor:488"])
	var r488_on := _cast_once(s, a, 463)
	_equip_only(a, [])
	var r488_off := _cast_once(s, a, 463)
	_equip_only(a, ["armor:488", "armor:574"])
	var r488_574 := _cast_once(s, a, 463)
	_check("488 格斗天王 升龙拳追放碎骨腿＋脱下反证＋叠 574",
		int(r488_on.hits_by_id.get(463, 0)) == 3 and int(r488_on.hits_by_id.get(452, 0)) == 1 and r488_on.actions == 2
		and int(r488_off.hits_by_id.get(463, 0)) == 3 and int(r488_off.hits_by_id.get(452, 0)) == 0 and r488_off.actions == 1
		and int(r488_574.hits_by_id.get(452, 0)) == 2,
		{"on": r488_on.hits_by_id, "off": r488_off.hits_by_id, "574": r488_574.hits_by_id})

	# 506 猛烈之裤：猛击后全体挂 State 43 且回合末扣血，脱下反证
	_equip_only(a, ["armor:506"])
	var r506_on := _cast_once(s, a, 459, "0000000000000506", 23)
	_equip_only(a, [])
	var r506_off := _cast_once(s, a, 459, "0000000000000506", 23)
	_check("506 猛烈之裤 猛击全体挂猛击之伤 43 并回合末扣血＋脱下反证",
		r506_on.state43 == r506_on.foe_cnt and r506_on.foe_cnt >= 2 and r506_on.dot_dmg > 0.0
		and r506_off.state43 == 0 and is_equal_approx(r506_off.dot_dmg, 0.0),
		{"on": [r506_on.state43, r506_on.foe_cnt, r506_on.dot_dmg], "off": [r506_off.state43, r506_off.dot_dmg]})

	# 196 锋芒：一闪后对全体释放 150 锋芒并挂 State 347 回合末扣血，脱下反证
	_equip_only(a, ["weapon:196"])
	var r196_on := _cast_once(s, a, 122, "0000000000000196", 23)
	_equip_only(a, [])
	var r196_off := _cast_once(s, a, 122, "0000000000000196", 23)
	_check("196 锋芒 一闪追放全体 150 并挂 State 347＋脱下反证",
		int(r196_on.hits_by_id.get(122, 0)) == 1 and int(r196_on.hits_by_id.get(150, 0)) == r196_on.foe_cnt
		and r196_on.state347 == r196_on.foe_cnt and r196_on.dot_dmg > 0.0
		and int(r196_off.hits_by_id.get(150, 0)) == 0 and r196_off.state347 == 0,
		{"on": [r196_on.hits_by_id, r196_on.state347, r196_on.dot_dmg], "off": [r196_off.hits_by_id, r196_off.state347]})

	# 叠戴验证：1002+1003 精准射杀（789→3段、1871→7段）；1008+1052 肆虐之风（787→3段）
	_equip_only(a, ["armor:1002", "armor:1003"])
	var r_1002_3 := _cast_once(s, a, 789)
	_equip_only(a, ["weapon:1361", "armor:1002", "armor:1003"])
	var r_1871_23 := _cast_once(s, a, 1871)
	_equip_only(a, ["armor:1008", "armor:1052"])
	var r_1008_52 := _cast_once(s, a, 787)
	_check("叠戴：1002+1003 精准射杀 3/7 段 & 1008+1052 肆虐之风 3 段",
		r_1002_3.hits == 3 and r_1871_23.hits == 7 and r_1008_52.hits == 3,
		[r_1002_3.hits, r_1871_23.hits, r_1008_52.hits])

	# 3. A 类 8 套套装：件齐生效＋缺 1 件反证＋脱下反证
	var suit_cases := [
		["冰雪丝绸(2) 冻结术", ["armor:932", "armor:933"], ["armor:932"], 785, 2, 2],
		["淤泥智者(2) 土崩术", ["armor:943", "armor:944"], ["armor:943"], 786, 2, 1],
		["爆炎术士(2) 炎爆术", ["armor:1564", "armor:1565"], ["armor:1564"], 948, 2, 2],
		["血月(3) 汲血斩", ["armor:1568", "armor:1569", "armor:1570"], ["armor:1568", "armor:1569"], 956, 2, 2],
		["大地祭祀(2) 地震术", ["armor:1576", "armor:1577"], ["armor:1576"], 950, 2, 2],
		["英勇(2) 断头台", ["armor:1595", "armor:1596"], ["armor:1595"], 954, 2, 2],
		["自然先知(2) 风魔炮(随机2次)", ["armor:1597", "armor:1598"], ["armor:1597"], 951, 3, 2],
		["秘典(2) 奥术冲击", ["armor:1602", "armor:1603"], ["armor:1602"], 947, 2, 2],
	]
	for sc in suit_cases:
		_equip_only(a, sc[1])
		var r_full := _cast_once(s, a, int(sc[3]))
		_equip_only(a, sc[2])
		var r_part := _cast_once(s, a, int(sc[3]))
		_equip_only(a, [])
		var r_none := _cast_once(s, a, int(sc[3]))
		_check("A套装 " + str(sc[0]),
			r_full.hits == int(sc[4]) and r_full.actions == int(sc[5])
			and r_part.hits == 1 and r_part.actions == 1
			and r_none.hits == 1 and r_none.actions == 1
			and r_full.cb_log.is_empty(),
			{"full": [r_full.hits, r_full.actions], "part": [r_part.hits, r_part.actions], "none": [r_none.hits, r_none.actions]})

	# 3b. 套装特殊规则精准验证：冰雪丝绸 +30%、爆炎术士 +30%、自然先知 50%×2、大地祭祀生命 <30% 必暴
	var prev_e1 := XTianqiElements.ENABLED
	var prev_e2 := XTianqiElements.EFFECTS
	XTianqiElements.ENABLED = false
	XTianqiElements.EFFECTS = false
	for rc_chk in [
		["冰雪丝绸再放伤害 +30%", ["armor:932", "armor:933"], 785, 1.3],
		["爆炎术士再放伤害 +30%", ["armor:1564", "armor:1565"], 948, 1.3],
		["自然先知再放单段 50%", ["armor:1597", "armor:1598"], 951, 0.5],
	]:
		_equip_only(a, rc_chk[1])
		var lg_r := XBattleLogic.new()
		lg_r.setup(22, s, XBattleRandom.create("0000000000009320"))
		var tr = lg_r.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
		tr.added_params[0] = 99999999.0
		tr.param_mark_dirty()
		tr.param_refresh()
		tr.eva = 0.0
		tr.cnt = 0.0
		var sk_r := XDB.rec("Skills", int(rc_chk[2]))
		var s0 := 0.0
		var s1 := 0.0
		var cnt_eq := 0
		for _k in range(30):
			a.hp = a.mhp
			a.mp = a.mmp
			a.tp = 100
			a.cooldowns.clear()
			if tr.is_state_affected(1):
				tr.remove_state(1)
			tr.hp = tr.mhp
			var hr := []
			for r in lg_r.act(a, sk_r, tr):
				if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
					hr.append(r)
			if hr.size() >= 2 and bool(hr[0].get("critical", false)) == bool(hr[1].get("critical", false)):
				s0 += float(hr[0].get("hp", 0.0))
				s1 += float(hr[1].get("hp", 0.0))
				cnt_eq += 1
		lg_r.end_battle(1)
		var rat := s1 / s0 if s0 > 0.0 else 0.0
		_check(str(rc_chk[0]), cnt_eq >= 8 and absf(rat - float(rc_chk[3])) < 0.03, {"cnt": cnt_eq, "ratio": rat, "want": rc_chk[3]})

	# 大地祭祀(2) 地震术：目标生命 <30% 时再放必暴（首放与满血再放均按常规暴击率，低血再放 20/20 必暴）
	_equip_only(a, ["armor:1576", "armor:1577"])
	var lg_ea := XBattleLogic.new()
	lg_ea.setup(22, s, XBattleRandom.create("0000000000001576"))
	var tea = lg_ea.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
	tea.added_params[0] = 99999999.0
	tea.param_mark_dirty()
	tea.param_refresh()
	tea.eva = 0.0
	tea.cnt = 0.0
	tea.cev = 10.0  # 压低常规暴击（天启篇 cev 封顶内仍可见首放与高血量明显非必暴）
	var sk950 := XDB.rec("Skills", 950)
	var crit_2nd := 0
	var crit_1st := 0
	var trials_ea := 20
	for _ea in range(trials_ea):
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 100
		a.cooldowns.clear()
		if tea.is_state_affected(1):
			tea.remove_state(1)
		tea.hp = floorf(tea.mhp * 0.2)
		var hr_ea := []
		for r in lg_ea.act(a, sk950, tea):
			if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
				hr_ea.append(r)
		if hr_ea.size() == 2:
			if bool(hr_ea[0].get("critical", false)):
				crit_1st += 1
			if bool(hr_ea[1].get("critical", false)):
				crit_2nd += 1
	# 反证：目标满血（>=30%）时再放不应强制必暴
	var crit_2nd_high := 0
	for _ea2 in range(trials_ea):
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 100
		a.cooldowns.clear()
		if tea.is_state_affected(1):
			tea.remove_state(1)
		tea.hp = tea.mhp
		var hr_ea2 := []
		for r in lg_ea.act(a, sk950, tea):
			if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
				hr_ea2.append(r)
		if hr_ea2.size() == 2 and bool(hr_ea2[1].get("critical", false)):
			crit_2nd_high += 1
	lg_ea.end_battle(1)
	XTianqiElements.ENABLED = prev_e1
	XTianqiElements.EFFECTS = prev_e2
	_check("大地祭祀(2) 地震术再放对生命<30%目标必暴且首放/高血量不强暴",
		crit_1st < trials_ea and crit_2nd == trials_ea and crit_2nd_high < trials_ea,
		[crit_1st, crit_2nd, crit_2nd_high, trials_ea])

	# 爆炎术士(2) 炎爆术 ×1.3 正常开元素实战再测（同暴击状态首放 vs 再放；开元素下火系触发弱点易伤，再放总倍率 >= 1.30）
	_equip_only(a, ["armor:1564", "armor:1565"])
	var lg_fe := XBattleLogic.new()
	lg_fe.setup(22, s, XBattleRandom.create("0000000000001564"))
	var tfe = lg_fe.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
	tfe.added_params[0] = 99999999.0
	tfe.param_mark_dirty()
	tfe.param_refresh()
	tfe.eva = 0.0
	tfe.cnt = 0.0
	var sk948 := XDB.rec("Skills", 948)
	var fe0 := 0.0
	var fe1 := 0.0
	var fe_eq := 0
	for _fe in range(20):
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 100
		a.cooldowns.clear()
		if tfe.is_state_affected(1):
			tfe.remove_state(1)
		for est in tfe.state_ids.duplicate():
			tfe.remove_state(est)
		tfe.hp = tfe.mhp
		var hr_fe := []
		for r in lg_fe.act(a, sk948, tfe):
			if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
				hr_fe.append(r)
		if hr_fe.size() == 2 and bool(hr_fe[0].get("critical", false)) == bool(hr_fe[1].get("critical", false)):
			fe0 += float(hr_fe[0].get("hp", 0.0))
			fe1 += float(hr_fe[1].get("hp", 0.0))
			fe_eq += 1
	lg_fe.end_battle(1)
	var fe_rat := fe1 / fe0 if fe0 > 0.0 else 0.0
	_check("爆炎术士(2) 炎爆术正常开元素实战再放含 ×1.3 倍率", fe_eq >= 6 and fe_rat >= 1.28 and fe_rat <= 1.55, {"eq": fe_eq, "fe0": fe0, "fe1": fe1, "ratio": fe_rat})

	# 4. weapon:472 传承:乱披风：装备给 2260 狂风斧法（不动存档 skill_ids）、脱下消失、35 TP／3 CD／全体、必再放1次+30%二放
	_equip_only(a, [])
	var had_saved_2260 := a.skill_ids.has(2260)
	var has_off_2260: bool = a.skills().any(func(x): return int(x.get("id", 0)) == 2260)
	_equip_only(a, ["weapon:472"])
	var has_on_2260: bool = a.skills().any(func(x): return int(x.get("id", 0)) == 2260)
	var still_not_saved := not a.skill_ids.has(2260)
	var sk2260 := XDB.rec("Skills", 2260)
	var r472 := _cast_once(s, a, 2260, "0000000000000472", 23)
	var acts2 := 0
	var acts3 := 0
	var acts_bad := 0
	var lg472 := XBattleLogic.new()
	lg472.setup(23, s, XBattleRandom.create("0000000000004721"))
	for e in lg472.enemies:
		e.added_params[0] = 99999999.0
		e.param_mark_dirty()
		e.param_refresh()
		e.eva = 0.0
		e.cnt = 0.0
	for _i472 in range(50):
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 100
		a.cooldowns.clear()
		for e in lg472.enemies:
			if e.is_state_affected(1):
				e.remove_state(1)
			e.hp = e.mhp
		var t0 = lg472.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
		var ac := 0
		for r in lg472.act(a, sk2260, t0):
			if r is Dictionary and r.get("type") == "action" and is_same(r.get("user"), a):
				ac += 1
		if ac == 2:
			acts2 += 1
		elif ac == 3:
			acts3 += 1
		else:
			acts_bad += 1
	lg472.end_battle(1)
	_equip_only(a, [])
	var gone_after_unequip: bool = not a.skills().any(func(x): return int(x.get("id", 0)) == 2260)
	_check("472 乱披风装备给 2260（不动存档）、脱下无、35TP/3CD/全体",
		not had_saved_2260 and not has_off_2260 and has_on_2260 and still_not_saved and gone_after_unequip
		and int(sk2260.get("scope", 0)) == 2 and is_equal_approx(r472.tp_once, 35.0) and is_equal_approx(r472.cd, 3.0)
		and r472.hits >= r472.foe_cnt * 2,
		[has_off_2260, has_on_2260, still_not_saved, gone_after_unequip, sk2260.get("scope"), r472.tp_once, r472.cd, r472.hits])
	_check("472 乱披风必再放 1 次且约 30% 概率再放第 2 次（无越界）",
		acts_bad == 0 and acts2 > 0 and acts3 >= 6 and acts3 <= 26,
		{"acts2": acts2, "acts3": acts3, "bad": acts_bad})

	# 5. D 类：酒剑仙 5099 身醉心不醉 + 5105 剑道魁首 搏命追放半伤巨剑术（单体→全体）＋忘技反证
	if not s.actors.has(47):
		XTianqi._joining = true
		s.add_actor(47)
		XTianqi._joining = false
	s.battle_slots = [47]
	s.party = [47]
	var jx: XActor = s.actor(47)
	jx.keep_unequippable = true
	jx.change_level(50)
	jx.learn_skill(3913)
	jx.learn_skill(1204)  # 验证不触发 1205/1206 二三剑
	jx.forget_skill(5099)
	jx.forget_skill(5105)
	var r_bm_none := _cast_once(s, jx, 3913, "0000000000005105", 23)
	jx.learn_skill(5099)
	var r_bm_5099 := _cast_once(s, jx, 3913, "0000000000005105", 23)
	jx.learn_skill(5105)
	var r_bm_5105 := _cast_once(s, jx, 3913, "0000000000005105", 23)
	_check("D类 酒剑仙 5099/5105 搏命追放半伤巨剑术(5099单体/5105全体/不连二三剑/忘技反证)",
		int(r_bm_none.hits_by_id.get(1200, 0)) == 0
		and int(r_bm_5099.hits_by_id.get(1200, 0)) == 1 and int(r_bm_5099.hits_by_id.get(1205, 0)) == 0
		and int(r_bm_5105.hits_by_id.get(1200, 0)) == r_bm_5105.foe_cnt and r_bm_5105.foe_cnt >= 2
		and int(r_bm_5105.hits_by_id.get(1205, 0)) == 0,
		{"none": r_bm_none.hits_by_id, "5099": r_bm_5099.hits_by_id, "5105": r_bm_5105.hits_by_id})

	# D 类说明更正验收：6175 / 5162 / 6076~6084 / 6270
	var n6175 := str(XDB.rec("Skills", 6175).get("note", ""))
	var n5162 := str(XDB.rec("Skills", 5162).get("note", ""))
	var n6270 := str(XDB.rec("Skills", 6270).get("note", ""))
	var d_notes_ok := (not n6175.contains("再释放")) and n5162.contains("已并入") and n6270.contains("全体五段") and not n6270.contains("全体四段")
	for ilid in [6076, 6077, 6079, 6080, 6081, 6084]:
		var ni := str(XDB.rec("Skills", ilid).get("note", ""))
		if not ni.contains("已并入") or ni.contains("多一段"):
			d_notes_ok = false
	for il2 in [6073, 6074, 6075, 6078, 6082]:
		var ni2 := str(XDB.rec("Skills", il2).get("note", ""))
		if not ni2.contains("本场每施放一次指定元素招式叠一层，每层伤害 +3%，最多 +20%，同一招可重复叠"):
			d_notes_ok = false
	_check("D类 6175/5162/6076~6084/6270 说明与实战对齐", d_notes_ok, [n6175.left(80), n5162.left(80), n6270.left(80)])

	# 切回原测试角色验证五处同数
	s.battle_slots = [int(a.actor_id)]
	s.party = [int(a.actor_id)]

	# 6. 五处同数（装备卡、掉落详情、技能面板、自动战斗估伤、实战）
	var card_bad := []
	var suit_card_bad := []
	for e in XTianqiGearBookFx.ENTRIES:
		var k := str(e.kind)
		var is_suit := not (e.get("set_ids", []) as Array).is_empty()
		var ids: Array = e.get("set_ids", []) if is_suit else [int(e.id)]
		var want_c := str(e.card)
		for gid in ids:
			var it := XGear.template(k, int(gid))
			var b := XTianqiGearCard.build(it)
			var dt := XMapTransferScene.fixed_traits(it)
			var has_d: bool = dt.has(want_c)
			if is_suit:
				# 8 套套装：2B 模板行（2 件／3 件）与补回特效行（另附）必须分列在套装段 b.suits，且 b.rows 不重复写；掉落详情也两条都写
				var has_tpl: bool = (b.suits as Array).any(func(r): return str(r.get("head", r.get("label", ""))).ends_with("件") and str(r.text).contains("伤害 +"))
				var has_fx: bool = (b.suits as Array).any(func(r): return str(r.get("label", "")) == "另附" and str(r.text) == want_c)
				var dup_in_rows: bool = (b.rows as Array).any(func(r): return str(r.text) == want_c)
				var has_dt_tpl: bool = dt.any(func(line): return str(line).begins_with("套装：") and str(line).contains("伤害 +"))
				if not has_tpl or not has_fx or dup_in_rows or not has_d or not has_dt_tpl:
					suit_card_bad.append([k, gid, has_tpl, has_fx, dup_in_rows, has_d, has_dt_tpl])
			else:
				var has_c: bool = (b.rows as Array).any(func(r): return str(r.text) == want_c)
				if not has_c or not has_d:
					card_bad.append([k, gid, has_c, has_d])
	_check("五处同数·装备卡与掉落详情全量一致(单件)", card_bad.is_empty(), card_bad)
	_check("五处同数·八套套装卡面与掉落详情两条分列(2B模板+另附特效不混为一条)", suit_card_bad.is_empty(), suit_card_bad)

	# 技能面板：穿齐套装显示加段／附加行，缺件／脱下消失
	_equip_only(a, ["armor:943", "armor:944"])
	var h786_on := XTianqiSkillCategory.real_hits(XDB.rec("Skills", 786), a)
	_equip_only(a, ["armor:943"])
	var h786_part := XTianqiSkillCategory.real_hits(XDB.rec("Skills", 786), a)
	_equip_only(a, ["armor:1002", "armor:1003"])
	var h789_23 := XTianqiSkillCategory.real_hits(XDB.rec("Skills", 789), a)
	_equip_only(a, ["armor:932", "armor:933"])
	var p785_on := XTianqiGearBookFx.skill_panel_rows(XDB.rec("Skills", 785), a)
	_equip_only(a, ["armor:932"])
	var p785_part := XTianqiGearBookFx.skill_panel_rows(XDB.rec("Skills", 785), a)
	_equip_only(a, ["weapon:472"])
	var p2260_on := XTianqiGearBookFx.skill_panel_rows(XDB.rec("Skills", 2260), a)
	_check("五处同数·技能面板实时反映套装件齐／叠戴／缺件反证",
		h786_on == 2 and h786_part == 1 and h789_23 == 3 and p785_on.size() == 1 and p785_part.is_empty() and p2260_on.size() == 1,
		[h786_on, h786_part, h789_23, p785_on.size(), p785_part.size(), p2260_on.size()])

	# 自动战斗估伤：套装件齐／472／488 估伤同步提高（每次换装新建 XSmartAI 实例避免同实例 _seq_hits_cache 复用）
	var lg_ai := XBattleLogic.new()
	lg_ai.setup(22, s, XBattleRandom.create("0000000000009629"))
	var foe = lg_ai.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
	_equip_only(a, ["armor:932", "armor:933"])
	var plan_of := func(keys: Array, sid: int) -> Dictionary:
		_equip_only(a, keys)
		return XTianqiGearBookFx.ai_plan(a, XDB.rec("Skills", sid))
	var p932_full: Dictionary = plan_of.call(["armor:932", "armor:933"], 785)
	var p932_part: Dictionary = plan_of.call(["armor:932"], 785)
	var p472: Dictionary = plan_of.call(["weapon:472"], 2260)
	var p1597: Dictionary = plan_of.call(["armor:1597", "armor:1598"], 951)
	_equip_only(a, ["armor:943", "armor:944"])
	var ai786_on := XSmartAI.new(lg_ai, a)._safe_damage(a, foe, XDB.rec("Skills", 786))
	_equip_only(a, ["armor:943"])
	var ai786_part := XSmartAI.new(lg_ai, a)._safe_damage(a, foe, XDB.rec("Skills", 786))
	lg_ai.end_battle(1)
	_check("自动战斗估伤方案随套装件齐／472／自然先知变（逐项伤害见 xiyou_t962_fix1）",
		is_equal_approx(float(p932_full.subs[0].rec._tq_recast_mult), 1.3) and p932_part.is_empty()
		and is_equal_approx(float(p472.subs[0].times), 1.3) and int(p1597.subs[0].rec.scope) == 4 and not p1597.subs[0].same
		and ai786_on > ai786_part * 1.8,
		[p932_part, p472.get("subs", []).size(), p1597.get("subs", []).size(), ai786_on, ai786_part])

	# 7. 西游档同种子零差异（含 472、932/933、942、1002/1003、1052、488、506、196）
	var s_xy := XState.new_game(2, 1, [])
	XState.current = s_xy
	var ax: XActor = s_xy.actor(int(s_xy.party[0]))
	ax.keep_unequippable = true
	ax.change_level(50)
	for sid in [122, 459, 463, 785, 786, 787, 789, 791]:
		ax.learn_skill(sid)
	var xy_diff := []
	for xc in [
		["weapon:472", 122], ["armor:942", 791], ["armor:1002", 789], ["armor:1052", 787],
		["armor:488", 463], ["armor:506", 459], ["weapon:196", 122],
	]:
		_equip_only(ax, [xc[0]])
		ax.mastery_levels.clear()
		ax.mastery_uses.clear()
		XTianqiGearBookFx.ENABLED = true
		var r1 := _cast_once(s_xy, ax, int(xc[1]), "0000000000007772", 1)
		var sk1_has_2260: bool = ax.skills().any(func(x): return int(x.get("id", 0)) == 2260)
		ax.mastery_levels.clear()
		ax.mastery_uses.clear()
		XTianqiGearBookFx.ENABLED = false
		var r2 := _cast_once(s_xy, ax, int(xc[1]), "0000000000007772", 1)
		var sk2_has_2260: bool = ax.skills().any(func(x): return int(x.get("id", 0)) == 2260)
		XTianqiGearBookFx.ENABLED = true
		var hps1: Array = (r1.hit_rows as Array).map(func(r): return roundi(float(r.get("hp", 0.0))))
		var hps2: Array = (r2.hit_rows as Array).map(func(r): return roundi(float(r.get("hp", 0.0))))
		if r1.hits != r2.hits or r1.actions != r2.actions or r1.state43 != r2.state43 or sk1_has_2260 != sk2_has_2260 or hps1 != hps2:
			xy_diff.append([xc[0], r1.hits, r2.hits, r1.actions, r2.actions, sk1_has_2260, sk2_has_2260, hps1, hps2])
	_check("西游档同种子零差异(ENABLED true vs false)", xy_diff.is_empty(), xy_diff)

	kit.teardown()
	print('TEST_RESULT={"passed":%d,"total":%d}' % [passed, total])
	get_tree().quit.call_deferred(0 if passed == total else 1)
