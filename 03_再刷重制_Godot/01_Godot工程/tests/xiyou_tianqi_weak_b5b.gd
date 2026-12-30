extends "res://tests/xiyou_tianqi_weak_b5a.gd"
## 天启篇弱者专属词条卡 5B（T906：48 莉娜「燃血」、68 尤妮娅「猎杀名单」、76 白晶晶「感染骨毒」）专项。
## 设计稿 v0.6 第四、五、十节；夹具用卡 1B、5A 专项的。

const ROWS2 := [[48, "w48", 1211], [68, "w68", 2341], [76, "w76", 3502]]
const NAMES2 := {"w48": "燃血", "w68": "猎杀名单", "w76": "感染骨毒"}
const MARK := 233
const BONE := 502
const BONE_KEY := "_tq_stack_502"


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_weak_b5b")
	XMessageBox.auto = true
	seed(20261224)
	_table6()
	_lina()
	_lina_pay()
	_lina_boundaries()
	_lina_ui()
	_youniya()
	_jump()
	_jing()
	_jing_edges()
	_controls()
	_confused()
	for row in ROWS2:
		_common(row[0], row[1], row[2])
	XTianqiWeakAffix.test_entries.clear()
	_check("all_ran", results.size() >= 170, results.size())  # 中途脚本报错会少跑一段，不能当全过
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", str(r.detail).left(400))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _table6() -> void:
	for k in NAMES2:
		var e: Dictionary = XTianqiWeakAffix.data().entries[k]
		_check(k + "_row", e.name == NAMES2[k] and bool(e.enabled) and str(e.card) != "" and XTianqiSkills.is_weak(int(e.actor), true), e.name)
		_on(k)
	for r in ROWS2:
		var lg := _logic([r[0], 1, 2])
		var a := _ready_actor(lg, r[0], [], r[1])
		_check(r[1] + "_card", str(XTianqiWeakCard.card_rows(a.equips[0])).contains(NAMES2[r[1]]) and not XTianqiWeakCard.book_lines(r[0]).is_empty())
		for id in XTianqiWeakAffix.entry(r[1]).proj:
			var raw: Dictionary = XDB.rec("Skills", int(id))
			var v := XTianqiWeakAffix.skill_view(raw, a)
			var p: Dictionary = XTianqiWeakAffix.entry(r[1]).proj[id]
			var ok := str(v.note).contains("专属·" + NAMES2[r[1]])
			for w in p.get("sub", {}):
				ok = ok and str(raw.note).contains(w) and not str(v.note).contains(w)
			_check("%s_note_%s" % [r[1], id], ok)
		lg.end_battle(0)


# ---- 48 ----

## 不补魔法的一次行动
func _raw_act(lg, a, id: int, t = null) -> Array:
	a.tp = 100
	a.cooldowns.clear()
	for e in lg.enemies:
		e.hp = e.mhp
	return lg.act(a, XDB.rec("Skills", id), t)


func _lina_setup(key := "w48") -> Array:
	var lg := _logic([48, 1, 2])
	var a := _ready_actor(lg, 48, [1211, 1212, 1215, 1216], key)
	for id in [1210, 1217, 5133]:
		a.forget_skill(id)
	a.mp = a.mmp
	a.hp = a.mhp
	return [lg, a]


func _tough_foes(lg) -> void:
	for x in lg.enemies:
		x.add_param(0, 1e12)
		x.param_refresh()
		x.hp = x.mhp


func _lina() -> void:
	var r := _lina_setup()
	var lg = r[0]
	var a: XActor = r[1]
	var e: XEnemy = lg.enemies[0]
	_tough_foes(lg)
	var five := maxi(1, floori(a.mhp * 0.05))
	var plain_1211 := _f(a, e, XDB.rec("Skills", 1211))
	var plain_1215 := _f(a, e, XDB.rec("Skills", 1215))
	# 进余烬前：照常耗魔法、不扣血、无角标
	_raw_act(lg, a, 1211, e)
	_check("w48_before_mp", _near(a.hp, a.mhp) and a.mp < a.mmp and XTianqiWeakAffix.badges(lg, a).is_empty(), [a.hp, a.mhp, a.mp, a.mmp])
	a.mp = a.mmp
	# 放炎帝：进余烬 3 回合、失一半魔法、不扣血、不加新状态栏条
	var states_before := a.state_ids.duplicate()
	var logs := _raw_act(lg, a, 1212, e)
	_check("w48_ember_on", XTianqiWeakB5B.ember(lg, a) == 3 and XTianqiWeakB5B.blood(lg, a) == 0 and XTianqiWeakAffix.badges(lg, a) == ["余烬 3"] and _texts(logs).contains("余烬 3 回合"), [XTianqiWeakAffix.badges(lg, a), _texts(logs)])
	_check("w48_no_new_state", a.state_ids == states_before, [a.state_ids, states_before])
	_check("w48_yandi_own_cost", _near(a.mp, a.mmp * 0.5) and _near(a.hp, a.mhp), [a.mp, a.mmp])
	# 余烬内放光击阵：照常耗魔法并另付 5% 最大生命，伤害 80%，蓄 1 份血焰
	a.hp = a.mhp
	a.mp = a.mmp
	var mp0 := a.mp
	logs = _raw_act(lg, a, 1211, e)
	_check("w48_charge1_cost", _near(a.mhp - a.hp, five) and a.mp < mp0 and XTianqiWeakB5B.blood(lg, a) == 1, [a.mhp - a.hp, five, a.mp, mp0, XTianqiWeakB5B.blood(lg, a)])
	_check("w48_charge1_badge", XTianqiWeakAffix.badges(lg, a) == ["余烬 3 · 血焰 1/2"] and _texts(logs).contains("血焰（1/2）"), [XTianqiWeakAffix.badges(lg, a), _texts(logs)])
	var hit_1211: Array = logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a))
	_check("w48_charge1_cut", hit_1211.size() == 1 and int(hit_1211[0].skill.get(XTianqiWeakAffix.SHAPE, {}).get("pct", 100)) == 80 and _near(_f(a, e, hit_1211[0].skill), plain_1211 * 0.8), [hit_1211[0].skill.get(XTianqiWeakAffix.SHAPE, {}), _f(a, e, hit_1211[0].skill) / maxf(1.0, plain_1211)])
	# 第二份血焰（野火）：同样耗魔法＋付血，蓄到 2/2
	a.hp = a.mhp
	a.mp = a.mmp
	logs = _raw_act(lg, a, 1215, e)
	_check("w48_charge2", _near(a.mhp - a.hp, five) and a.mp < a.mmp and XTianqiWeakB5B.blood(lg, a) == 2 and XTianqiWeakAffix.badges(lg, a) == ["余烬 3 · 血焰 2/2"], [a.mhp - a.hp, XTianqiWeakB5B.blood(lg, a), XTianqiWeakAffix.badges(lg, a)])
	# 边界 1：血焰满 2 份后再放光击阵／野火：不扣血、不减伤、照原样放
	a.hp = a.mhp
	a.mp = a.mmp
	var full_logs := _raw_act(lg, a, 1215, e)
	var full_hit: Array = full_logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a) and is_same(l.get("target"), e))
	_check("w48_full_no_pay_no_cut", _near(a.hp, a.mhp) and a.mp < a.mmp and XTianqiWeakB5B.blood(lg, a) == 2 and full_hit.size() == 1 and not full_hit[0].skill.has(XTianqiWeakAffix.SHAPE) and _near(_f(a, e, full_hit[0].skill), plain_1215), [a.hp, a.mhp, full_hit[0].skill.get(XTianqiWeakAffix.SHAPE, {})])
	# 余烬内再放炎帝：只刷新回合数，血焰保留（仍至多 2 份）
	_next_turn(lg)  # 进入余烬第 1 回合（仍剩 3）
	_next_turn(lg)  # 进入余烬第 2 回合（剩 2）
	_check("w48_ember_tick", XTianqiWeakB5B.ember(lg, a) == 2 and XTianqiWeakB5B.blood(lg, a) == 2, [XTianqiWeakB5B.ember(lg, a), XTianqiWeakB5B.blood(lg, a)])
	_raw_act(lg, a, 1212, e)
	_check("w48_refresh_keep_blood", XTianqiWeakB5B.ember(lg, a) == 3 and XTianqiWeakB5B.blood(lg, a) == 2 and int(_st(lg, a, "w48").until) == int(lg.turn) + 3, [XTianqiWeakB5B.ember(lg, a), XTianqiWeakB5B.blood(lg, a)])
	# 余烬内放裂焱命中：引爆 2 份血焰，散去余烬，追击 2 段火魔法（不触发玩火／再次释放）
	a.hp = a.mhp
	a.mp = a.mmp
	logs = _raw_act(lg, a, 1216, e)
	var b_hits: Array = logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a))
	_check("w48_detonate_2", b_hits.size() == 3 and _near(a.hp, a.mhp) and XTianqiWeakB5B.ember(lg, a) == 0 and XTianqiWeakB5B.blood(lg, a) == 0 and _texts(logs).contains("引爆 2 份血焰"), [b_hits.size(), XTianqiWeakB5B.ember(lg, a), XTianqiWeakB5B.blood(lg, a), _texts(logs)])
	# 普攻不付血
	_raw_act(lg, a, 1212, e)
	a.hp = a.mhp
	lg.act(a, a.attack_skill() if int(a.attack_skill().id) == 1 else XDB.rec("Skills", 1), e)
	_check("w48_attack_free", _near(a.hp, a.mhp) and XTianqiWeakB5B.blood(lg, a) == 0)
	# 余烬自然过期：血焰一起清零
	a.mp = a.mmp
	_raw_act(lg, a, 1211, e)
	_check("w48_expire_pre", XTianqiWeakB5B.blood(lg, a) == 1)
	for _t in 4:
		_next_turn(lg)
	_check("w48_expire_clears_blood", XTianqiWeakB5B.ember(lg, a) == 0 and XTianqiWeakB5B.blood(lg, a) == 0 and XTianqiWeakAffix.badges(lg, a).is_empty(), [XTianqiWeakB5B.ember(lg, a), XTianqiWeakB5B.blood(lg, a)])
	# 余烬过期后再放炎帝：血焰从 0 重新起算
	a.mp = a.mmp
	_raw_act(lg, a, 1212, e)
	_check("w48_reenter_zero_blood", XTianqiWeakB5B.ember(lg, a) == 3 and XTianqiWeakB5B.blood(lg, a) == 0)
	lg.end_battle(0)


func _lina_pay() -> void:
	var r := _lina_setup()
	var lg = r[0]
	var a: XActor = r[1]
	var e: XEnemy = lg.enemies[0]
	var sk := XDB.rec("Skills", 1215)
	_tough_foes(lg)
	var five := maxi(1, floori(a.mhp * 0.05))
	var plain_1215 := _f(a, e, sk)
	_raw_act(lg, a, 1212, e)
	# 不免蓝：没蓝不能选、不能放
	a.mp = 0.0
	a.hp = a.mhp
	a.cooldowns.clear()
	_check("w48_no_mp_blocked", not lg.can_use(a, sk))
	# 刚好够付血（留 1 点）且有蓝：付血并蓄焰
	a.mp = a.mmp
	a.hp = five + 1
	_check("w48_edge_ok", bool(XTianqiWeakAffix.extra_cost_of(lg, a, sk).affordable))
	_raw_act(lg, a, 1215, e)
	_check("w48_edge_left_1", int(a.hp) == 1 and XTianqiWeakB5B.blood(lg, a) == 1, [a.hp, XTianqiWeakB5B.blood(lg, a)])
	# 边界 2：付不起血（hp <= 5% 或 1）时照常放、耗蓝不扣血、不减伤、不蓄焰
	for hp in [five, 1]:
		a.hp = hp
		a.mp = a.mmp
		_check("w48_low_usable_%d" % hp, lg.can_use(a, sk) and int(XTianqiWeakB5B.hp_cost_info(lg, a, sk).hp) == 0)
		var l_low := _raw_act(lg, a, 1215, e)
		var h_low: Array = l_low.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a) and is_same(l.get("target"), e))
		_check("w48_low_normal_%d" % hp, int(a.hp) == hp and a.mp < a.mmp and XTianqiWeakB5B.blood(lg, a) == 1 and h_low.size() == 1 and not h_low[0].skill.has(XTianqiWeakAffix.SHAPE) and _near(_f(a, e, h_low[0].skill), plain_1215), [a.hp, a.mp, XTianqiWeakB5B.blood(lg, a), h_low[0].skill.get(XTianqiWeakAffix.SHAPE, {})])
	# 裂焱学了玩火：正常触发 1220，引爆只按血焰份数追击且追击不再触发 1220
	a.learn_skill(1217)
	_next_turn(lg)
	a.hp = a.mhp
	a.mp = a.mmp
	var logs := _raw_act(lg, a, 1216, e)
	_check("w48_playfire_no_chain", _acts(logs).count(1220) == 1 and _hits(logs, a) == 3 and XTianqiWeakB5B.blood(lg, a) == 0, [_acts(logs), _hits(logs, a)])
	a.forget_skill(1217)
	# 再次释放：光击阵不重复付血、不重复蓄焰；炎帝只刷新一次；裂焱不重复引爆
	_recast_gear(a)
	_next_turn(lg)
	five = maxi(1, floori(a.mhp * 0.05))
	lg.recast = true
	a.hp = a.mhp
	a.mp = a.mmp
	logs = _raw_act(lg, a, 1212, e)
	_check("w48_recast_one_ember", _recast_hits(logs, a) > 0 and _texts(logs).count("余烬") == 1 and XTianqiWeakB5B.ember(lg, a) == 3, _texts(logs))
	_next_turn(lg)
	a.hp = a.mhp
	a.mp = a.mmp
	logs = _raw_act(lg, a, 1211, e)
	_check("w48_recast_one_blood", _recast_hits(logs, a) > 0 and _near(a.mhp - a.hp, five) and XTianqiWeakB5B.blood(lg, a) == 1, [_recast_hits(logs, a), a.mhp - a.hp, XTianqiWeakB5B.blood(lg, a)])
	_next_turn(lg)
	a.hp = a.mhp
	a.mp = a.mmp
	logs = _raw_act(lg, a, 1216, e)
	_check("w48_recast_one_detonate", _recast_hits(logs, a) > 0 and _texts(logs).count("引爆") == 1 and XTianqiWeakB5B.blood(lg, a) == 0, [_recast_hits(logs, a), _texts(logs)])
	lg.recast = false
	# 反击里放出来的不付
	XTianqiWeakAffix.root_begin(lg, a, sk)
	XTianqiWeakAffix.push_kind(lg, XTianqiWeakAffix.COUNTER)
	_check("w48_counter_free", XTianqiWeakAffix.pay_extra(lg, a, sk) == "normal")
	XTianqiWeakAffix.pop_kind(lg)
	XTianqiWeakAffix.root_end(lg)
	# 总开关关掉：整条不生效
	XTianqiWeakAffix.WEAK_EXTRA_COST = false
	a.hp = a.mhp
	a.mp = a.mmp
	_raw_act(lg, a, 1215, e)
	_check("w48_switch_off", _near(a.hp, a.mhp) and a.mp < a.mmp)
	XTianqiWeakAffix.WEAK_EXTRA_COST = true
	# 倒下、换装、战斗结束：余烬和血焰均清零
	_raw_act(lg, a, 1212, e)
	a.hp = a.mhp
	a.mp = a.mmp
	_raw_act(lg, a, 1211, e)
	_check("w48_pre_down_blood", XTianqiWeakB5B.blood(lg, a) == 1)
	a.hp = 0.0
	lg._die(a)
	XTianqiWeakAffix.root_begin(lg, lg.actors[1], {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	a.remove_state(1)
	a.hp = a.mhp
	_check("w48_down_clears", XTianqiWeakB5B.ember(lg, a) == 0 and XTianqiWeakB5B.blood(lg, a) == 0)
	_raw_act(lg, a, 1212, e)
	a.mp = a.mmp
	_raw_act(lg, a, 1211, e)
	_exclusive(a, "")
	_check("w48_unequip", XTianqiWeakB5B.ember(lg, a) == 0 and XTianqiWeakB5B.blood(lg, a) == 0 and XTianqiWeakAffix.extra_cost_of(lg, a, sk).is_empty())
	_exclusive(a, "w48")
	XTianqiWeakAffix.root_begin(lg, a, {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	lg.end_battle(0)
	# 没戴：炎帝之后照样不进余烬、不扣血
	r = _lina_setup("")
	r[0].start_turn()
	_raw_act(r[0], r[1], 1212, r[0].enemies[0])
	r[1].hp = r[1].mhp
	var mp: float = r[1].mp
	_raw_act(r[0], r[1], 1215, r[0].enemies[0])
	_check("w48_bare", _near(r[1].hp, r[1].mhp) and r[1].mp < mp and XTianqiWeakB5B.ember(r[0], r[1]) == 0, [r[1].hp, r[1].mp, mp])
	r[0].end_battle(0)


## T910 专项边界：5 手真实冷却对表、再动不缩减余烬、未命中保留、打死转目标、火抗魔抗生效、自动战斗选招、卡面弹窗与状态页一致
func _lina_boundaries() -> void:
	# 边界 4：真实 5 手冷却与回合数（裂焱→炎帝→凡技→凡技→裂焱），不动冷却
	var r := _lina_setup()
	var lg = r[0]
	var a: XActor = r[1]
	_tough_foes(lg)
	var e0: XEnemy = lg.enemies[0]
	a.cooldowns.clear()
	lg.start_turn()  # T1
	a.mp = a.mmp
	lg.act(a, XDB.rec("Skills", 1216), e0)
	_check("w48_5step_t1_cd", a.cooldown_left(1216) == 3, a.cooldown_left(1216))
	lg.end_turn()
	lg.start_turn()  # T2
	a.mp = a.mmp
	lg.act(a, XDB.rec("Skills", 1212), e0)
	_check("w48_5step_t2_ember", XTianqiWeakB5B.ember(lg, a) == 3 and a.cooldown_left(1216) == 2, [XTianqiWeakB5B.ember(lg, a), a.cooldown_left(1216)])
	lg.end_turn()
	lg.start_turn()  # T3
	a.mp = a.mmp
	lg.act(a, XDB.rec("Skills", 1211), e0)
	_check("w48_5step_t3_b1", XTianqiWeakB5B.ember(lg, a) == 3 and XTianqiWeakB5B.blood(lg, a) == 1, [XTianqiWeakB5B.ember(lg, a), XTianqiWeakB5B.blood(lg, a)])
	lg.end_turn()
	lg.start_turn()  # T4
	a.mp = a.mmp
	lg.act(a, XDB.rec("Skills", 1215), e0)
	_check("w48_5step_t4_b2", XTianqiWeakB5B.ember(lg, a) == 2 and XTianqiWeakB5B.blood(lg, a) == 2, [XTianqiWeakB5B.ember(lg, a), XTianqiWeakB5B.blood(lg, a)])
	lg.end_turn()
	lg.start_turn()  # T5：裂焱已冷却好且余烬还在，第 5 手直接引爆 2 份
	a.mp = a.mmp
	_check("w48_5step_t5_ready", a.cooldown_left(1216) == 0 and XTianqiWeakB5B.ember(lg, a) == 1 and XTianqiWeakB5B.blood(lg, a) == 2, [a.cooldown_left(1216), XTianqiWeakB5B.ember(lg, a), XTianqiWeakB5B.blood(lg, a)])
	var l5: Array = lg.act(a, XDB.rec("Skills", 1216), e0)
	_check("w48_5step_t5_boom", _texts(l5).contains("引爆 2 份血焰") and XTianqiWeakB5B.ember(lg, a) == 0 and XTianqiWeakB5B.blood(lg, a) == 0, _texts(l5))
	lg.end_turn()
	# 再动／同回合多次行动不得让余烬提前失效
	lg.start_turn()
	a.cooldowns.clear()
	a.hp = a.mhp
	a.mp = a.mmp
	lg.act(a, XDB.rec("Skills", 1212), e0)
	var em_after_yandi := XTianqiWeakB5B.ember(lg, a)
	a.mp = a.mmp
	lg.act(a, XDB.rec("Skills", 1211), e0)
	a.mp = a.mmp
	lg.act(a, XDB.rec("Skills", 1215), e0)
	_check("w48_extra_act_no_shorten", em_after_yandi == 3 and XTianqiWeakB5B.ember(lg, a) == em_after_yandi and XTianqiWeakB5B.blood(lg, a) == 2, [XTianqiWeakB5B.ember(lg, a), em_after_yandi, XTianqiWeakB5B.blood(lg, a)])
	lg.end_battle(0)

	# 边界 3a：裂焱未命中时不引爆，血焰与余烬均保留到自然结束
	r = _lina_setup()
	lg = r[0]
	a = r[1]
	_tough_foes(lg)
	e0 = lg.enemies[0]
	_raw_act(lg, a, 1212, e0)
	a.mp = a.mmp
	_raw_act(lg, a, 1211, e0)
	var burst_sk := XDB.rec("Skills", 1216)
	XTianqiWeakAffix.root_begin(lg, a, burst_sk)
	XTianqiWeakAffix.root_skill(lg, burst_sk)
	XTianqiWeakAffix.note_hit(lg, a, burst_sk, e0, {"type": "hit", "hp": 0.0, "evaded": true})
	var miss_logs := XTianqiWeakAffix.root_end(lg)
	_check("w48_miss_keeps", not _texts(miss_logs).contains("引爆") and XTianqiWeakB5B.ember(lg, a) == 3 and XTianqiWeakB5B.blood(lg, a) == 1, [_texts(miss_logs), XTianqiWeakB5B.ember(lg, a), XTianqiWeakB5B.blood(lg, a)])
	lg.end_battle(0)

	# 边界 3b：主目标被裂焱本体打死时，追击转给另一名存活敌人；没有敌人则作罢
	r = _lina_setup()
	lg = r[0]
	a = r[1]
	var f: Array = lg.enemies
	_check("w48_multi_foes", f.size() >= 2, f.size())
	_tough_foes(lg)
	_raw_act(lg, a, 1212, f[0])
	a.mp = a.mmp
	_raw_act(lg, a, 1211, f[0])
	a.mp = a.mmp
	_raw_act(lg, a, 1211, f[0])
	f[0].hp = 1.0  # 裂焱本体必击杀 f[0]
	var f1_before: float = f[1].hp
	a.cooldowns.clear()
	a.mp = a.mmp
	var xfer_logs: Array = lg.act(a, XDB.rec("Skills", 1216), f[0])
	var xfer_hits: Array = xfer_logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a) and is_same(l.get("target"), f[1]))
	_check("w48_kill_transfer", f[0].is_dead() and xfer_hits.size() == 2 and f[1].hp < f1_before and XTianqiWeakB5B.blood(lg, a) == 0, [f[0].is_dead(), xfer_hits.size(), f1_before - f[1].hp])
	# 无存活敌人时作罢
	a.cooldowns.clear()
	a.mp = a.mmp
	lg.act(a, XDB.rec("Skills", 1212), f[1])
	a.mp = a.mmp
	lg.act(a, XDB.rec("Skills", 1211), f[1])
	for e in f.slice(2):
		e.hp = 0.0
		lg._die(e)
	f[1].hp = 1.0
	a.cooldowns.clear()
	a.mp = a.mmp
	var last_logs: Array = lg.act(a, XDB.rec("Skills", 1216), f[1])
	_check("w48_no_foe_stop", f[1].is_dead() and _hits(last_logs, a) == 1 and XTianqiWeakB5B.blood(lg, a) == 0, [_hits(last_logs, a), XTianqiWeakB5B.blood(lg, a)])
	lg.end_battle(0)

	# 边界 3c：追击段吃魔抗与火抗（高魔抗或火抗减半则追击伤害明显更低）
	r = _lina_setup()
	lg = r[0]
	a = r[1]
	_tough_foes(lg)
	var ea: XEnemy = lg.enemies[0]
	var eb: XEnemy = lg.enemies[1]
	var ec: XEnemy = lg.enemies[2]
	eb.add_param(5, 5000.0)
	eb.param_refresh()
	for eid in range(1, 400):
		var rec := XDB.rec("Enemies", eid)
		if rec.is_empty():
			continue
		var tmp := XEnemy.new()
		tmp.setup(eid, 0)
		if tmp.element_rate(2) <= 0.75 and tmp.element_rate(2) > 0.0:
			ec.enemy_id = eid
			ec.param_mark_dirty()
			ec.param_refresh()
			ec.add_param(0, 1e12)
			ec.add_param(5, ea.mdf - ec.mdf)
			ec.param_refresh()
			ec.hp = ec.mhp
			break
	_raw_act(lg, a, 1212, ea)
	a.mp = a.mmp
	_raw_act(lg, a, 1211, ea)
	var la := _raw_act(lg, a, 1216, ea)
	var da := float(la.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a))[-1].hp)
	_raw_act(lg, a, 1212, eb)
	a.mp = a.mmp
	_raw_act(lg, a, 1211, eb)
	var lb := _raw_act(lg, a, 1216, eb)
	var db := float(lb.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a))[-1].hp)
	_raw_act(lg, a, 1212, ec)
	a.mp = a.mmp
	_raw_act(lg, a, 1211, ec)
	var lc := _raw_act(lg, a, 1216, ec)
	var dc := float(lc.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a))[-1].hp)
	_check("w48_detonate_mdf_fire", da > 0.0 and db > 0.0 and db < da * 0.85 and ec.element_rate(2) <= 0.75 and dc > 0.0 and dc < da * 0.85, [da, db, dc, ec.element_rate(2)])
	lg.end_battle(0)

	# 边界 6：自动战斗选招顺序（满血：开局先裂焱→再炎帝→余烬内先凡技蓄焰→满 2 份引爆裂焱）
	r = _lina_setup()
	lg = r[0]
	a = r[1]
	a.learn_skill(1217)
	_tough_foes(lg)
	a.cooldowns.clear()
	a.mp = a.mmp
	a.hp = a.mhp
	lg.start_turn()
	var c1 := XSmartAI.choose(lg, a)
	_check("w48_ai_open_burst", int(c1.skill.id) == 1216, int(c1.skill.id))
	lg.act(a, c1.skill, c1.target)
	lg.end_turn()
	lg.start_turn()
	a.mp = a.mmp
	var c2 := XSmartAI.choose(lg, a)
	_check("w48_ai_then_yandi", int(c2.skill.id) == 1212, int(c2.skill.id))
	lg.act(a, c2.skill, c2.target)
	lg.end_turn()
	lg.start_turn()
	a.mp = a.mmp
	var c3 := XSmartAI.choose(lg, a)
	_check("w48_ai_charge1", int(c3.skill.id) in [1211, 1215], int(c3.skill.id))
	lg.act(a, c3.skill, c3.target)
	lg.end_turn()
	lg.start_turn()
	a.mp = a.mmp
	var c4 := XSmartAI.choose(lg, a)
	_check("w48_ai_charge2", int(c4.skill.id) in [1211, 1215], int(c4.skill.id))
	lg.act(a, c4.skill, c4.target)
	lg.end_turn()
	lg.start_turn()
	a.mp = a.mmp
	var c5 := XSmartAI.choose(lg, a)
	_check("w48_ai_detonate", int(c5.skill.id) == 1216 and XTianqiWeakB5B.blood(lg, a) == 2 and XTianqiWeakB5B.ember(lg, a) == 1, [int(c5.skill.id), XTianqiWeakB5B.blood(lg, a), XTianqiWeakB5B.ember(lg, a)])
	lg.end_battle(0)

	# T910 返修 P2-1：余烬中只剩一个能收的敌人时，0 份与 1 份血焰都直接放裂焱收尾，不扣裂焱也不付血
	for blood_n in [0, 1]:
		r = _lina_setup()
		lg = r[0]
		a = r[1]
		a.forget_skill(1217)
		for fi in range(1, lg.enemies.size()):
			lg.enemies[fi].hp = 0.0
			lg.enemies[fi].add_state(1)
		var solo: XEnemy = lg.enemies[0]
		solo.add_param(0, 1e6)
		solo.param_refresh()
		solo.hp = solo.mhp
		a.cooldowns.clear()
		a.hp = a.mhp
		a.mp = a.mmp
		_st(lg, a, "w48").until = int(lg.turn) + 3
		_st(lg, a, "w48").blood = blood_n
		var ai_p := XSmartAI.new(lg, a)
		var body_est := ai_p.expected_damage(a, solo, XDB.rec("Skills", 1216))
		var bcast := XTianqiWeakB5B._blood_cast()
		var ev_p := ai_p.eval_core()
		var det_est := float(ev_p.expected_damage(a, solo, bcast, float(ev_p.raw_value(a, solo, bcast)), 1.0))
		# 0 份设成本体恰好能收、1 份设成本体打不死但本体＋1 份引爆能收
		solo.hp = floorf(body_est * 0.85) if blood_n == 0 else floorf(body_est + det_est * 0.5)
		var fin := XSmartAI.choose(lg, a)
		_check("w48_ai_finish_b%d" % blood_n, int(fin.skill.id) == 1216, [blood_n, int(fin.skill.id), solo.hp, body_est, det_est])
		lg.end_battle(0)

	# T910 返修 P2-1：低血（再付一次血低于 AI_HP_FLOOR=30%）不扣裂焱（1 份即爆、0 份放开）；有不付血同档招时不选付血凡技；手动照付
	r = _lina_setup()
	lg = r[0]
	a = r[1]
	_tough_foes(lg)
	a.cooldowns.clear()
	a.mp = a.mmp
	a.hp = floorf(a.mhp * 0.15)
	_st(lg, a, "w48").until = int(lg.turn) + 3
	_st(lg, a, "w48").blood = 0
	var low0_yandi := XSmartAI.choose(lg, a)
	_check("w48_ai_low_b0_yandi_free", int(low0_yandi.skill.id) == 1212, int(low0_yandi.skill.id))
	a.cooldowns[1212] = 5
	var low0 := XSmartAI.choose(lg, a)
	_check("w48_ai_low_b0_no_hold", int(low0.skill.id) == 1216, int(low0.skill.id))
	_st(lg, a, "w48").blood = 1
	var low1 := XSmartAI.choose(lg, a)
	_check("w48_ai_low_b1_detonate", int(low1.skill.id) == 1216, int(low1.skill.id))
	# 手动施放不受血线保护限制：15% 血手动放光击阵照样付 5% 血并蓄 1 份血焰
	_st(lg, a, "w48").blood = 0
	var hp_pre_man := a.hp
	_raw_act(lg, a, 1211, lg.enemies[0])
	_check("w48_manual_low_still_pays", a.hp < hp_pre_man and XTianqiWeakB5B.blood(lg, a) == 1, [hp_pre_man, a.hp, XTianqiWeakB5B.blood(lg, a)])
	# 低血且裂焱／炎帝冷却中，若学有不付血的同档法术（如 1601 等），选不付血的招而不付血
	a.hp = floorf(a.mhp * 0.15)
	a.mp = a.mmp
	_st(lg, a, "w48").until = int(lg.turn) + 3
	_st(lg, a, "w48").blood = 0
	a.cooldowns[1216] = 2
	a.cooldowns[1212] = 4
	a.learn_skill(1211)
	var alt_sid := 0
	for sid_try in [315, 731, 103, 675]:
		var sk_try := XDB.rec("Skills", sid_try)
		if not sk_try.is_empty() and int(sk_try.get("damage", {}).get("type", 0)) in [1, 5] and int(sk_try.get("requiredWtypeId1", 0)) == 0:
			alt_sid = sid_try
			break
	if alt_sid > 0:
		a.learn_skill(alt_sid)
		var low_alt := XSmartAI.choose(lg, a)
		_check("w48_ai_low_prefers_no_bleed", int(low_alt.skill.id) == alt_sid, [alt_sid, int(low_alt.skill.id), low_alt.get("candidates", [])])
		a.forget_skill(alt_sid)
	lg.end_battle(0)

	# T910 返修 P2-1：15% 血开打 6 回合不回血（记录每回合出招与血量）
	r = _lina_setup()
	lg = r[0]
	a = r[1]
	a.learn_skill(1217)
	for fi in range(1, lg.enemies.size()):
		lg.enemies[fi].hp = 0.0
		lg.enemies[fi].add_state(1)
	_tough_foes(lg)
	a.cooldowns.clear()
	a.hp = floorf(a.mhp * 0.15)
	a.mp = a.mmp
	var hp15_trace := []
	for t_i in range(6):
		lg.start_turn()
		a.mp = a.mmp
		var ch := XSmartAI.choose(lg, a)
		var sk_id := int(ch.skill.id)
		var hp_before := roundi(a.hp * 100.0 / maxf(1.0, a.mhp))
		lg.act(a, ch.skill, ch.target)
		var hp_after := roundi(a.hp * 100.0 / maxf(1.0, a.mhp))
		hp15_trace.append("T%d:sk=%d(%d%%->%d%%)" % [t_i + 1, sk_id, hp_before, hp_after])
		lg.end_turn()
	print("W48_15PCT_6T ", " ".join(hp15_trace))
	_check("w48_ai_15pct_no_atk", not hp15_trace.any(func(s): return str(s).contains("sk=1(")), hp15_trace)
	lg.end_battle(0)

	# T910 返修 P2-1：血量钉在 20% 打 1 敌 12 回合，3 种子（同 t906_weak_bench 前 3 种子）均 0 手普攻且戴÷不戴 >= 1.0
	var ratios20 := []
	var atks20 := []
	for sd_val in [7730, 7831, 7932]:
		var dmgs := {}
		for wear_on in [false, true]:
			seed(sd_val)
			var r20 := _lina_setup("w48" if wear_on else "")
			var lg20 = r20[0]
			lg20.random = XBattleRandom.create(XRandomStream.hex64(sd_val))
			var a20: XActor = r20[1]
			a20.learn_skill(1217)
			for fi in range(1, lg20.enemies.size()):
				lg20.enemies[fi].hp = 0.0
				lg20.enemies[fi].add_state(1)
			var foe20: XEnemy = lg20.enemies[0]
			_tough_foes(lg20)
			a20.cooldowns.clear()
			var tot := 0.0
			var n_atk := 0
			for _turn in range(12):
				foe20.hp = foe20.mhp
				a20.hp = floorf(a20.mhp * 0.20)
				a20.mp = a20.mmp
				# 按回合对齐随机流（同随机数对比）：避免戴燃血多打一段血焰引爆后移位后续 1220（0~200% 浮动）随机串，使比值纯净反映燃血净增伤
				lg20.random = XBattleRandom.create(XRandomStream.hex64(sd_val * 100 + _turn))
				lg20.start_turn()
				var ch20 := XSmartAI.choose(lg20, a20)
				if wear_on and int(ch20.skill.id) == int(a20.attack_skill().id):
					n_atk += 1
				var pre_e := float(foe20.hp)
				lg20.act(a20, ch20.skill, ch20.target)
				tot += maxf(0.0, pre_e - float(foe20.hp))
				lg20.end_turn()
			dmgs[wear_on] = tot
			if wear_on:
				atks20.append(n_atk)
			lg20.end_battle(0)
		ratios20.append(float(dmgs[true]) / maxf(1.0, float(dmgs[false])))
	print("W48_20PCT_12T atks=", atks20, " ratios=", ratios20.map(func(x): return snappedf(x, 0.001)))
	_check("w48_ai_20pct_no_atk", atks20.all(func(n): return int(n) == 0), atks20)
	_check("w48_ai_20pct_ge_1", ratios20.all(func(x): return float(x) >= 1.0), ratios20)

	# 边界 8 + T910 返修 P2-2：余烬／血焰只在莉娜专属卡面、四招专属行、她自己的状态页里认；全库无误标
	r = _lina_setup()
	lg = r[0]
	a = r[1]
	_tough_foes(lg)
	var card_txt := str(XTianqiWeakAffix.entry("w48").card)
	var tip_txt := "\n".join(XTianqiWeakAffix.entry("w48").tips)
	var gear_hints := XTianqiStateTip.extract_hints(a.equips[0])
	var sp_card := XTianqiStateTip.find_spans(card_txt, gear_hints)
	var hit_names := sp_card.map(func(x): return str(x.name))
	_check("w48_tip_spans", hit_names.has("余烬") and hit_names.has("血焰"), hit_names)
	var sp_tip := XTianqiStateTip.find_spans(tip_txt, gear_hints)
	_check("w48_tip_extra_line", sp_tip.any(func(x): return str(x.name) == "血焰"), sp_tip)
	# 她四招的专属投影行都能认
	var skill_hits_ok := true
	for sid in [1211, 1212, 1215, 1216]:
		var sv := XTianqiWeakAffix.skill_view(XDB.rec("Skills", sid), a)
		var sh := XTianqiStateTip.extract_hints(sv)
		var sp_s := XTianqiStateTip.find_spans(str(sv.get("note", "")), sh)
		var has_em := sp_s.any(func(x): return str(x.name) == "余烬")
		var has_bl := sp_s.any(func(x): return str(x.name) == "血焰")
		if not has_em or (sid != 1212 and not has_bl):
			skill_hits_ok = false
	_check("w48_tip_four_skills", skill_hits_ok)
	var pop_em := XTianqiStateTip.popup_data(XTianqiStateTip.TERM_EMBER)
	var pop_bl := XTianqiStateTip.popup_data(XTianqiStateTip.TERM_BLOOD)
	_check("w48_tip_popups", str(pop_em.get("name", "")) == "余烬" and str(pop_em.get("effect", "")).contains("80%") and str(pop_bl.get("name", "")) == "血焰" and str(pop_bl.get("effect", "")).contains("215%"), [pop_em, pop_bl])
	# 全库扫技能、武器、防具、物品、状态（含 skill_rework 10624、破阵武器余烬枝），非莉娜项一律 0 命中
	var bad_hits := []
	for tbl in ["Skills", "Weapons", "Armors", "Items", "States"]:
		var arr = XDB.table(tbl)
		if not (arr is Array):
			continue
		for rec in arr:
			if not (rec is Dictionary):
				continue
			var txt := "%s\n%s\n%s" % [str(rec.get("name", "")), str(rec.get("description", "")), str(rec.get("note", ""))]
			if tbl == "Skills":
				var sr_sk: Dictionary = XTianqiSkills.data().get("skills", {}).get(str(int(rec.get("id", 0))), {})
				if sr_sk.has("desc"):
					txt += "\n" + "\n".join(sr_sk.desc)
			if not txt.contains("余烬") and not txt.contains("血焰"):
				continue
			var sp_x := XTianqiStateTip.find_spans(txt, XTianqiStateTip.extract_hints(rec))
			var th := sp_x.filter(func(x): return int(x.state_id) >= XTianqiStateTip.TERM_BASE)
			if not th.is_empty():
				bad_hits.append("%s:%d:%s" % [tbl, int(rec.get("id", 0)), str(rec.get("name", ""))])
	for extra_txt in ["余烬枝在实验炉余烬和丹炉余烬中发出微光", "每场余烬生命 +10"]:
		var sp_e := XTianqiStateTip.find_spans(extra_txt, [])
		if sp_e.any(func(x): return int(x.state_id) >= XTianqiStateTip.TERM_BASE):
			bad_hits.append("plain:" + extra_txt)
	_check("w48_tip_full_db_no_false_hit", bad_hits.is_empty(), bad_hits)
	print("W48_TIP_DB_SCAN non_lina_hits=", bad_hits.size(), " lina_hits=[w48_card,w48_tips,1211,1212,1215,1216,tq_w48_ember,tq_w48_blood]")
	# 状态页：莉娜自己的余烬／血焰状态卡带 term hints，说明文字可点开
	_raw_act(lg, a, 1212, lg.enemies[0])
	a.mp = a.mmp
	_raw_act(lg, a, 1211, lg.enemies[0])
	var srows := XPartyStatusPanel.rows_for(a)
	var r_em := srows.filter(func(x): return str(x.name) == "余烬")
	var r_bl := srows.filter(func(x): return str(x.name) == "血焰")
	var sp_st_em := XTianqiStateTip.find_spans(str(r_em[0].description), XTianqiStateTip.extract_hints(r_em[0])) if r_em.size() == 1 else []
	var sp_st_bl := XTianqiStateTip.find_spans(str(r_bl[0].description), XTianqiStateTip.extract_hints(r_bl[0])) if r_bl.size() == 1 else []
	_check("w48_status_panel_sync", r_em.size() == 1 and str(r_em[0].duration) == "3回合" and r_bl.size() == 1 and int(r_bl[0].stack) == 1 and str(r_bl[0].description) == str(pop_bl.effect) and sp_st_em.any(func(x): return str(x.name) == "血焰") and sp_st_bl.any(func(x): return str(x.name) == "余烬"), [r_em, r_bl, sp_st_em, sp_st_bl])
	lg.end_battle(0)


## 技能列表显示、自动战斗估价
func _lina_ui() -> void:
	var r := _lina_setup()
	var lg = r[0]
	var a: XActor = r[1]
	var sk := XDB.rec("Skills", 1215)
	var ev := XBattleEval.new(lg, a, lg.actors, lg.alive(lg.enemies))
	a.mp = a.mmp
	a.hp = a.mhp
	var plain_mul: float = ev.cost_multiplier(sk)
	_check("w48_ui_plain", str(XSkinBattle.skin_costs(lg, a, sk, {}, false)).contains("MP") and not str(XSkinBattle.skin_costs(lg, a, sk, {}, false)).contains("生命") and int(XTianqiWeakB5B.hp_cost_info(lg, a, sk).hp) == 0)
	_st(lg, a, "w48").until = int(lg.turn) + 3
	var costs := str(XSkinBattle.skin_costs(lg, a, sk, {}, false))
	_check("w48_ui_ember", costs.contains("生命") and costs.contains("MP"), costs)
	var left := XSkinBattle.left_text(lg, a, sk, false)
	_check("w48_ui_left", left.contains("生命") and left.contains("MP"), left)
	_check("w48_ai_cost", ev.cost_multiplier(sk) < plain_mul, [plain_mul, ev.cost_multiplier(sk)])
	# 血焰满 2 份或生命不足：恢复只显示 MP
	_st(lg, a, "w48").blood = 2
	_check("w48_ui_full_mp_only", str(XSkinBattle.skin_costs(lg, a, sk, {}, false)).contains("MP") and not str(XSkinBattle.skin_costs(lg, a, sk, {}, false)).contains("生命"))
	_st(lg, a, "w48").blood = 0
	a.hp = 1.0
	_check("w48_ui_fallback", str(XSkinBattle.skin_costs(lg, a, sk, {}, false)).contains("MP") and not str(XSkinBattle.skin_costs(lg, a, sk, {}, false)).contains("生命"))
	lg.end_battle(0)


# ---- 68 ----

func _marks_on(lg) -> Array:
	var out := []
	for i in lg.enemies.size():
		if lg.enemies[i].state_ids.has(MARK):
			out.append(i)
	return out


func _put_mark(a, e, turns := 3) -> void:
	XImportedBalance.set_acting(a)
	e.add_state(MARK)
	XImportedBalance.set_acting(null)
	e.state_turns[MARK] = turns


func _hit_list(logs: Array, a, lg) -> Array:
	return logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), a)).map(func(l): return lg.enemies.find(l.target))


func _youniya_setup(key := "w68", troop := 144) -> Array:
	var lg := _logic([68, 1, 2], troop)
	var a := _ready_actor(lg, 68, [2341, 2342, 2343], key)
	a.forget_skill(2347)
	_clean(lg)
	return [lg, a]


func _youniya() -> void:
	var r := _youniya_setup("")
	var lg = r[0]
	var a: XActor = r[1]
	var f: Array = lg.enemies
	_check("w68_three_foes", f.size() >= 3, f.size())
	_act(lg, a, 2341)
	_check("w68_bare_all", _marks_on(lg).size() == f.size(), _marks_on(lg))
	_clean(lg)
	_exclusive(a, "w68")
	f[1].add_param(0, 1e12)
	f[1].param_refresh()
	var logs := _act(lg, a, 2341)
	_check("w68_rain_top_hp", _marks_on(lg) == [1] and int(f[1].state_turns[MARK]) == 3 and _texts(logs).contains("锁定"), [_marks_on(lg), _texts(logs)])
	_check("w68_rain_hits_all", range(f.size()).all(func(i): return _hit_list(logs, a, lg).has(i)))
	f[1].state_turns[MARK] = 1
	f[2].add_param(0, 1e13)
	f[2].param_refresh()
	logs = _act(lg, a, 2341)
	_check("w68_rain_keeps", _marks_on(lg) == [1] and int(f[1].state_turns[MARK]) == 3 and not _texts(logs).contains("猎杀名单"), [_marks_on(lg), f[1].state_turns, _texts(logs)])
	_next_turn(lg)
	logs = _act(lg, a, 2342)
	_check("w68_arrows", _hit_list(logs, a, lg) == [1, 1, 1] and _texts(logs).contains("三箭尽追"), _hit_list(logs, a, lg))
	a.learn_skill(2347)
	_next_turn(lg)
	logs = _act(lg, a, 2342)
	_check("w68_fourth", _acts(logs).has(2348) and _hit_list(logs, a, lg) == [1, 1, 1, 1], [_acts(logs), _hit_list(logs, a, lg)])
	a.forget_skill(2347)
	_recast_gear(a)
	lg.recast = true
	logs = _act(lg, a, 2342)
	_check("w68_recast_arrows", _recast_hits(logs, a, f[1]) == 3 and _hit_list(logs, a, lg).all(func(i): return i == 1), _hit_list(logs, a, lg))
	_clean(lg)
	logs = _act(lg, a, 2341)
	_check("w68_recast_rain", _recast_hits(logs, a) > 0 and _marks_on(lg) == [2], _marks_on(lg))
	lg.recast = false
	# 没有印记：照旧随机
	_clean(lg)
	var seen := {}
	for i in 12:
		_next_turn(lg)
		logs = _act(lg, a, 2342)
		for x in _hit_list(logs, a, lg):
			seen[x] = true
		_check("w68_no_mark_quiet_%d" % i, not _texts(logs).contains("猎杀名单"))
	_check("w68_no_mark_random", seen.size() > 1, seen)
	# 队友上的同名印记不管：不追、不去掉
	_put_mark(lg.actors[1], f[0])
	logs = _act(lg, a, 2342)
	_check("w68_ally_mark_ignored", XTianqiWeakB5B.marked(lg, a).is_empty() and not _texts(logs).contains("三箭尽追"))
	_act(lg, a, 2341)
	_check("w68_ally_mark_stays", _marks_on(lg) == [0, 2], _marks_on(lg))
	# 开局挂的没有来源，也算她的
	_clean(lg)
	f[0].add_state(MARK)
	f[0].state_origins.erase(MARK)
	_check("w68_opening_mark", XTianqiWeakB5B.marked(lg, a) == [f[0]])
	# 场上有好几个她的（混乱时照原招上的）：下一次箭雨收成一个
	_put_mark(a, f[0])
	_put_mark(a, f[2])
	_act(lg, a, 2341)
	_check("w68_only_one", _marks_on(lg) == [2], _marks_on(lg))
	# 定好的人躲开：换打中的人里生命最高的；带着印记的躲开就都不上
	_clean(lg)
	lg.dodger = f[2]
	_act(lg, a, 2341)
	_check("w68_dodge_next", _marks_on(lg) in [[1], [2]], _marks_on(lg))  # 必中的招躲不开：仍是 2
	lg.dodger = null
	_clean(lg)
	var rain := XDB.rec("Skills", 2341)
	XTianqiWeakAffix.root_begin(lg, a, rain)
	XTianqiWeakAffix.root_skill(lg, rain)
	XTianqiWeakAffix.reshape(lg, a, rain, f)
	XTianqiWeakAffix.note_hit(lg, a, rain, f[0], {"type": "hit", "hp": 1.0})
	XTianqiWeakAffix.note_hit(lg, a, rain, f[2], {"type": "hit", "hp": 0.0, "evaded": true})
	XTianqiWeakAffix.root_end(lg)
	_check("w68_evaded_fallback", _marks_on(lg) == [0] and int(f[0].state_turns[MARK]) == 3, _marks_on(lg))
	_clean(lg)
	XTianqiWeakAffix.root_begin(lg, a, rain)
	XTianqiWeakAffix.root_skill(lg, rain)
	XTianqiWeakAffix.reshape(lg, a, rain, f)
	XTianqiWeakAffix.root_end(lg)
	_check("w68_all_missed", _marks_on(lg).is_empty())
	# 没学猎人印记：什么都没有，也不报
	a.forget_skill(2343)
	logs = _act(lg, a, 2341)
	_check("w68_need_2343", _marks_on(lg).is_empty() and not _texts(logs).contains("猎杀名单"), _texts(logs))
	a.learn_skill(2343)
	# 首领照原来的规则折
	_boss(f[2])
	_act(lg, a, 2341)
	var worn := int(f[2].state_turns.get(MARK, 0))
	_clean(lg)
	_exclusive(a, "")
	_act(lg, a, 2341)
	_check("w68_boss_same", worn > 0 and worn == int(f[2].state_turns.get(MARK, 0)), [worn, f[2].state_turns])
	f[2].boss_difficulty_boss = false
	lg.end_battle(0)


func _kill(lg, e) -> Array:
	XTianqiWeakAffix.root_begin(lg, lg.actors[1], {"id": 1})
	e.hp = 0.0
	lg._die(e)
	return XTianqiWeakAffix.root_end(lg)


func _jump() -> void:
	var r := _youniya_setup()
	var lg = r[0]
	var a: XActor = r[1]
	var f: Array = lg.enemies
	f[2].add_param(0, 1e12)
	f[2].param_refresh()
	f[2].hp = f[2].mhp
	_put_mark(a, f[0], 2)
	var logs := _kill(lg, f[0])  # 队友打倒的也跳
	_check("w68_jump", _marks_on(lg) == [2] and int(f[2].state_turns[MARK]) == 2 and is_same(f[2].state_origins[MARK].get_ref(), a) and _texts(logs).contains("转锁"), [_marks_on(lg), f[2].state_turns, _texts(logs)])
	logs = _kill(lg, f[2])
	_check("w68_jump_once", _marks_on(lg).is_empty() and not _texts(logs).contains("猎杀名单"), _marks_on(lg))
	_put_mark(a, f[1])  # 同一回合重新点名的人再倒下，也不跳第二次
	logs = _kill(lg, f[1])
	_check("w68_jump_turn_cap", lg.alive(lg.enemies).size() > 0 and _marks_on(lg).is_empty() and not _texts(logs).contains("猎杀名单"), [_marks_on(lg), _texts(logs)])
	lg.end_battle(0)
	# 下一回合又能跳；剩 1 回合照搬；首领折一次
	r = _youniya_setup()
	lg = r[0]
	a = r[1]
	f = lg.enemies
	_put_mark(a, f[0], 1)
	_kill(lg, f[0])
	var m: Array = _marks_on(lg)
	_check("w68_jump_one_turn", m.size() == 1 and int(f[m[0]].state_turns[MARK]) == 1, m)
	_next_turn(lg)
	var last: XEnemy = lg.enemies.filter(func(e): return e.is_alive() and not e.state_ids.has(MARK))[0]
	_boss(last)
	f[m[0]].state_turns[MARK] = 3
	_kill(lg, f[m[0]])
	_check("w68_jump_next_turn_boss", last.state_ids.has(MARK) and int(last.state_turns[MARK]) == 2, last.state_turns)
	_next_turn(lg)
	for e in lg.enemies:
		if e.is_alive() and not is_same(e, last):
			e.hp = 0.0
			lg._die(e)
	_check("w68_last_dies", _kill(lg, last).filter(func(l): return str(l).contains("猎杀")).is_empty())
	lg.end_battle(0)
	# 自动复活：没真倒下，不跳
	r = _youniya_setup()
	lg = r[0]
	a = r[1]
	f = lg.enemies
	_put_mark(a, f[0])
	XTianqiWeakAffix.root_begin(lg, lg.actors[1], {"id": 1})
	f[0].hp = 0.0
	lg._die(f[0])
	f[0].remove_state(1)
	f[0].hp = f[0].mhp
	XTianqiWeakAffix.root_end(lg)
	_check("w68_revived_no_jump", _marks_on(lg).is_empty(), _marks_on(lg))
	# 队友上的印记倒下不跳；她自己倒了不跳；免疫的让给下一名
	_put_mark(lg.actors[1], f[0])
	_kill(lg, f[0])
	_check("w68_ally_no_jump", _marks_on(lg).is_empty(), _marks_on(lg))
	lg.end_battle(0)
	r = _youniya_setup()
	lg = r[0]
	a = r[1]
	f = lg.enemies
	_put_mark(a, f[0])
	lg.resist = MARK
	_kill(lg, f[0])
	_check("w68_immune", _marks_on(lg).is_empty() and XTianqiWeakAffix.turn_count(lg, a, "w68") == 0, _marks_on(lg))
	lg.resist = 0
	_put_mark(a, f[1])
	a.hp = 0.0
	lg._die(a)
	_kill(lg, f[1])
	_check("w68_dead_owner", _marks_on(lg).is_empty(), _marks_on(lg))
	lg.end_battle(0)
	# 回合末持续伤害打倒的也跳；总开关关掉不跳
	for on in [true, false]:
		r = _youniya_setup()
		lg = r[0]
		a = r[1]
		XTianqiWeakAffix.WEAK_STATE_MOVE = on
		_put_mark(a, lg.enemies[0], 2)
		lg.enemies[0].hp = 0.0
		lg._die(lg.enemies[0])
		XTianqiWeakAffix.turn_end(lg)
		_check("w68_turn_end_%s" % on, _marks_on(lg).size() == (1 if on else 0), _marks_on(lg))
		XTianqiWeakAffix.WEAK_STATE_MOVE = true
		lg.end_battle(0)


# ---- 76 ----

func _poison(a, e, n: int, turns := 3) -> void:
	XImportedBalance.set_acting(a)
	e.add_state(BONE)
	XImportedBalance.set_acting(null)
	e.state_data[BONE_KEY] = n
	e.state_turns[BONE] = turns


func _bones(lg) -> Array:
	return lg.enemies.map(func(e): return XTianqiWeakB5B.bone(e))


func _jing_setup(key := "w76") -> Array:
	var lg := _logic([76, 1, 2])
	var a := _ready_actor(lg, 76, [3496, 3502], key)
	_clean(lg)
	return [lg, a]


func _jing() -> void:
	var r := _jing_setup()
	var lg = r[0]
	var a: XActor = r[1]
	var f: Array = lg.enemies
	var burst := XDB.rec("Skills", 3502)
	var base := _f(a, f[0], burst)
	for n in [1, 2, 3]:
		_clean(lg)
		_poison(a, f[0], n)
		var sh := _shape(lg, a, 3502, [f[0]])
		XTianqiWeakAffix.root_end(lg)
		_check("w76_mult_%d" % n, _near(_f(a, f[0], sh.skill), base * (1.0 + 0.2 * n)) and _near(_f(a, f[0], burst), base * (1.0 + 0.3333 * n)), [_f(a, f[0], sh.skill) / base, _f(a, f[0], burst) / base])
		var logs := _act(lg, a, 3502, f[0])
		var want := mini(n, f.size() - 1)
		var got := _bones(lg)
		_check("w76_infect_%d" % n, got[0] == 0 and got.slice(1).count(1) == want and _texts(logs).contains("骨毒染上"), [got, _texts(logs)])
		var hit: Array = f.slice(1).filter(func(e): return XTianqiWeakB5B.bone(e) > 0)
		_check("w76_new_turns_%d" % n, hit.all(func(e): return int(e.state_turns[BONE]) == 3 and is_same(e.state_origins[BONE].get_ref(), a)), hit.map(func(e): return e.state_turns))
	_check("w76_badge", XTianqiWeakAffix.badges(lg, f[1]) == ["骨毒 1"], XTianqiWeakAffix.badges(lg, f[1]))
	# 染上的伤害按她的幸运
	var d := {"state": BONE, "stat": "luk", "per": 0.5}
	_check("w76_dot_hers", XTianqiSkills.dot_value(a, f[1], d) > 0.0)
	# 层数少的先染，不超过 3 层
	_clean(lg)
	_poison(a, f[0], 1)
	_poison(a, f[1], 2, 1)
	_act(lg, a, 3502, f[0])
	_check("w76_low_first", _bones(lg)[1] == 2 and _bones(lg)[2] == 1, _bones(lg))
	_clean(lg)
	_poison(a, f[0], 3)
	_poison(a, f[1], 3, 1)
	_act(lg, a, 3502, f[0])
	_check("w76_cap", _bones(lg)[1] == 3 and int(f[1].state_turns[BONE]) == 3, [_bones(lg), f[1].state_turns])
	# 没有骨毒：照原样、不染
	_clean(lg)
	var l0 := _act(lg, a, 3502, f[0])
	_check("w76_no_poison", _bones(lg).all(func(x): return x == 0) and not _texts(l0).contains("骨毒染上"), _bones(lg))
	# 首领照首领规则：和她自己上的回合数一样
	_boss(f[1])
	_act(lg, a, 3496, f[1])
	var own := int(f[1].state_turns[BONE])
	_clean(lg)
	_poison(a, f[0], 3)
	_act(lg, a, 3502, f[0])
	_check("w76_boss_turns", own > 0 and int(f[1].state_turns.get(BONE, 0)) == own, [own, f[1].state_turns])
	_clean(lg)
	_boss(f[0])
	_poison(a, f[0], 3)
	_act(lg, a, 3502, f[0])
	_check("w76_boss_to_boss", int(f[1].state_turns.get(BONE, 0)) == own, f[1].state_turns)
	f[0].boss_difficulty_boss = false
	f[1].boss_difficulty_boss = false
	# 再次释放：倍率照首放、不多染
	_recast_gear(a)
	lg.recast = true
	_clean(lg)
	_poison(a, f[0], 1)
	var logs := _act(lg, a, 3502, f[0])
	_check("w76_recast", _recast_hits(logs, a) > 0 and _bones(lg).count(1) == 1 and int(_recast_skill(logs).get(XTianqiWeakAffix.SHAPE, {}).get("stack_pct", 0)) == 20, [_bones(lg), _recast_hits(logs, a)])
	lg.recast = false
	lg.end_battle(0)


func _jing_edges() -> void:
	var r := _jing_setup()
	var lg = r[0]
	var a: XActor = r[1]
	var f: Array = lg.enemies
	var burst := XDB.rec("Skills", 3502)
	# 打倒主目标照样染
	_poison(a, f[0], 2)
	a.tp = 100
	f[0].hp = 1.0
	lg.act(a, burst, f[0])
	_check("w76_main_dies", f[0].is_dead() and _bones(lg).slice(1).count(1) == mini(2, f.size() - 1), _bones(lg))
	# 只剩一名：照原来的 +33%，不染
	for e in f.slice(2):
		e.hp = 0.0
		lg._die(e)
	f[1].remove_state(BONE)
	_poison(a, f[1], 3)
	var sh := _shape(lg, a, 3502, [f[1]])
	XTianqiWeakAffix.root_end(lg)
	_check("w76_lone", is_same(sh.skill, burst) or not sh.skill.has(XTianqiWeakAffix.SHAPE))
	lg.end_battle(0)
	# 带骨姿：上限 5 层，仍最多染 3 人，5 层 +100%
	r = _jing_setup()
	lg = r[0]
	a = r[1]
	f = lg.enemies
	var base := _f(a, f[0], burst)
	_poison(a, f[0], 5)
	a.equips[1] = {"kind": "armor", "base": 3635, "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 5}
	a.param_mark_dirty()
	a.param_refresh()
	_check("w76_cap_item", XTianqiSkills.owns(a, "e3635") and XTianqiWeakB5B.bone_cap(a) == 5)
	sh = _shape(lg, a, 3502, [f[0]])
	XTianqiWeakAffix.root_end(lg)
	var ratio: float = _f(a, f[0], sh.skill) / _f(a, f[1], burst)
	_check("w76_five", absf(ratio - 2.0) < 0.01 and base > 0.0, ratio)
	for e in f.slice(1):
		_poison(a, e, 3)
	_act(lg, a, 3502, f[0])
	_check("w76_over_three", _bones(lg).slice(1).filter(func(x): return x == 4).size() == mini(3, f.size() - 1), _bones(lg))
	# 没打中不染
	_clean(lg)
	_poison(a, f[0], 3)
	_shape(lg, a, 3502, [f[0]])
	XTianqiWeakAffix.note_hit(lg, a, burst, f[0], {"type": "hit", "hp": 0.0, "missed": true})
	XTianqiWeakAffix.root_end(lg)
	_check("w76_miss", _bones(lg).slice(1).all(func(x): return x == 0), _bones(lg))
	# 免疫的不算人头、总开关关掉不染
	lg.resist = BONE
	_act(lg, a, 3502, f[0])
	_check("w76_immune", _bones(lg).slice(1).all(func(x): return x == 0), _bones(lg))
	lg.resist = 0
	_clean(lg)
	_poison(a, f[0], 3)
	XTianqiWeakAffix.WEAK_STATE_MOVE = false
	_act(lg, a, 3502, f[0])
	XTianqiWeakAffix.WEAK_STATE_MOVE = true
	_check("w76_move_off", _bones(lg).slice(1).all(func(x): return x == 0), _bones(lg))
	lg.end_battle(0)


# ---- 被控、混乱 ----

func _controls() -> void:
	var r := _lina_setup()
	var lg = r[0]
	var a: XActor = r[1]
	_act_with(lg, a, STUN, 1212, lg.enemies[0])
	_check("skip_w48_no_ember", XTianqiWeakB5B.ember(lg, a) == 0)
	_act(lg, a, 1212, lg.enemies[0])
	a.hp = a.mhp
	_act_with(lg, a, STUN, 1215, lg.enemies[0])
	_check("skip_w48_no_pay", _near(a.hp, a.mhp) and XTianqiWeakB5B.ember(lg, a) == 3)
	_act_with(lg, a, STUN, 1212, lg.enemies[0])
	_next_turn(lg)
	_act_with(lg, a, STUN, 1212, lg.enemies[0])
	_next_turn(lg)
	_check("skip_w48_no_refresh", XTianqiWeakB5B.ember(lg, a) == 2, XTianqiWeakB5B.ember(lg, a))
	# 封了技能类型的（沉默）也不算放过
	_st(lg, a, "w48").erase("until")
	var yan := XDB.rec("Skills", 1212)
	XTianqiWeakAffix.root_begin(lg, a, yan)
	var logs := XTianqiWeakAffix.root_end(lg)
	_check("seal_w48", XTianqiWeakB5B.ember(lg, a) == 0 and logs.is_empty())
	lg.end_battle(0)
	r = _youniya_setup()
	lg = r[0]
	a = r[1]
	for id in [2341, 2342]:
		logs = _act_with(lg, a, STUN, id)
		_check("skip_w68_%d" % id, _marks_on(lg).is_empty() and not _texts(logs).contains("猎杀名单"), _texts(logs))
	# 她被控时，带印记的倒下照样转（不是她的行动）
	_put_mark(a, lg.enemies[0])
	a.add_state(STUN)
	_kill(lg, lg.enemies[0])
	_check("skip_w68_jump_ok", _marks_on(lg).size() == 1, _marks_on(lg))
	lg.end_battle(0)
	r = _jing_setup()
	lg = r[0]
	a = r[1]
	_poison(a, lg.enemies[0], 3)
	logs = _act_with(lg, a, STUN, 3502, lg.enemies[0])
	_check("skip_w76", _bones(lg)[0] == 3 and _bones(lg).slice(1).all(func(x): return x == 0) and not _texts(logs).contains("骨毒染上"), _bones(lg))
	lg.end_battle(0)


func _confused() -> void:
	for st in [RAGE, CHARM]:
		var r := _lina_setup()
		var lg = r[0]
		var a: XActor = r[1]
		_tough(lg)
		_act_with(lg, a, st, 1212, lg.enemies[0])
		_check("astray_w48_no_ember_%d" % st, XTianqiWeakB5B.ember(lg, a) == 0)
		_act(lg, a, 1212, lg.enemies[0])
		a.add_state(st)
		a.hp = a.mhp
		_check("astray_w48_cost_%d" % st, XTianqiWeakAffix.extra_cost_of(lg, a, XDB.rec("Skills", 1215)).is_empty())
		a.remove_state(st)
		lg.end_battle(0)
		r = _youniya_setup()
		lg = r[0]
		a = r[1]
		_tough(lg)
		var logs := _act_with(lg, a, st, 2341)
		_check("astray_w68_rain_%d" % st, (lg.enemies.all(func(x): return x.state_ids.has(MARK)) or lg.actors.filter(func(x): return not is_same(x, a)).all(func(x): return x.state_ids.has(MARK))) and not _texts(logs).contains("猎杀名单"), [_marks_on(lg), _texts(logs)])
		_clean(lg)
		_put_mark(a, lg.enemies[1])
		logs = _act_with(lg, a, st, 2342)
		_check("astray_w68_arrows_%d" % st, not _texts(logs).contains("三箭尽追"), _texts(logs))
		lg.end_battle(0)
		r = _jing_setup()
		lg = r[0]
		a = r[1]
		_tough(lg)
		for x in lg.enemies + lg.actors:
			_poison(a, x, 1)
		logs = _act_with(lg, a, st, 3502, lg.enemies[0])
		_check("astray_w76_%d" % st, (lg.enemies + lg.actors).all(func(x): return XTianqiWeakB5B.bone(x) <= 1) and not _texts(logs).contains("骨毒染上"), _texts(logs))
		_check("astray_w76_plain_%d" % st, logs.filter(func(l): return l is Dictionary and l.get("type") == "action" and int(l.skill.id) == 3502).all(func(l): return not l.skill.has(XTianqiWeakAffix.SHAPE)))
		lg.end_battle(0)
