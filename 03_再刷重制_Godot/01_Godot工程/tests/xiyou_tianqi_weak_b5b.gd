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
		_check(k + "_row", e.name == NAMES2[k] and bool(e.enabled) == (k != "w48") and str(e.card) != "" and XTianqiSkills.is_weak(int(e.actor), true), e.name)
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


func _lina() -> void:
	var r := _lina_setup()
	var lg = r[0]
	var a: XActor = r[1]
	var e: XEnemy = lg.enemies[0]
	var five := maxi(1, floori(a.mhp * 0.05))
	_raw_act(lg, a, 1211, e)
	_check("w48_before_mp", _near(a.hp, a.mhp) and a.mp < a.mmp and XTianqiWeakAffix.badges(lg, a).is_empty(), [a.hp, a.mhp, a.mp, a.mmp])
	a.mp = a.mmp
	var logs := _raw_act(lg, a, 1212, e)
	_check("w48_ember_on", XTianqiWeakB5B.ember(lg, a) == 3 and XTianqiWeakAffix.badges(lg, a) == ["余烬 3"] and _texts(logs).contains("余烬 3 回合"), [XTianqiWeakAffix.badges(lg, a), _texts(logs)])
	_check("w48_yandi_own_cost", _near(a.mp, a.mmp * 0.5) and _near(a.hp, a.mhp), [a.mp, a.mmp])
	for turn in 4:
		for id in ([1211, 1215, 1216] if turn < 3 else []):
			a.hp = a.mhp
			a.mp = 7.0
			_raw_act(lg, a, id, e)
			_check("w48_pay_%d_%d" % [turn, id], _near(a.mhp - a.hp, five) and a.mp >= 7.0, [a.mhp - a.hp, five, a.mp])
		_next_turn(lg)
		_check("w48_left_%d" % turn, XTianqiWeakB5B.ember(lg, a) == maxi(0, 3 - turn), XTianqiWeakB5B.ember(lg, a))
	a.hp = a.mhp
	a.mp = a.mmp
	_raw_act(lg, a, 1215, e)
	_check("w48_expired_mp", _near(a.hp, a.mhp) and a.mp < a.mmp, [a.hp, a.mp])
	# 再放一次炎帝只重置，不叠加
	_raw_act(lg, a, 1212, e)
	_next_turn(lg)
	_raw_act(lg, a, 1212, e)
	_check("w48_refresh", XTianqiWeakB5B.ember(lg, a) == 3 and int(_st(lg, a, "w48").until) == int(lg.turn) + 3)
	# 普攻、别的招不付
	a.hp = a.mhp
	lg.act(a, a.attack_skill() if int(a.attack_skill().id) == 1 else XDB.rec("Skills", 1), e)
	_check("w48_attack_free", _near(a.hp, a.mhp))
	# 伤害和付魔法时一样
	var plain := _f(a, e, XDB.rec("Skills", 1216))
	_st(lg, a, "w48").erase("until")
	_check("w48_same_damage", _near(plain, _f(a, e, XDB.rec("Skills", 1216))))
	lg.end_battle(0)


func _lina_pay() -> void:
	var r := _lina_setup()
	var lg = r[0]
	var a: XActor = r[1]
	var e: XEnemy = lg.enemies[0]
	var sk := XDB.rec("Skills", 1215)
	for x in lg.enemies:  # 打不死才看得到追加和再次释放
		x.add_param(0, 1e12)
		x.param_refresh()
		x.hp = x.mhp
	var five := maxi(1, floori(a.mhp * 0.05))
	_raw_act(lg, a, 1212, e)
	# 没蓝也能选、能放
	a.mp = 0.0
	a.hp = a.mhp
	a.cooldowns.clear()
	_check("w48_no_mp_usable", lg.can_use(a, sk))
	_raw_act(lg, a, 1215, e)
	_check("w48_no_mp_cast", _near(a.mhp - a.hp, five))
	# 刚好够、差 1：付完至少剩 1
	a.hp = five + 1
	_check("w48_edge_ok", bool(XTianqiWeakAffix.extra_cost_of(lg, a, sk).affordable))
	_raw_act(lg, a, 1215, e)
	_check("w48_edge_left_1", int(a.hp) == 1, a.hp)
	for hp in [five, 1]:
		a.hp = hp
		a.mp = a.mmp
		_check("w48_low_usable_%d" % hp, lg.can_use(a, sk) and XTianqiWeakB5B.hp_instead(lg, a, sk) == 0)
		_raw_act(lg, a, 1215, e)
		_check("w48_low_pays_mp_%d" % hp, int(a.hp) == hp and a.mp < a.mmp, [a.hp, a.mp])
	# 两样都付不起：灰掉；真出手就跳过，不扣、不进冷却、不收尾
	a.hp = 1
	a.mp = 0.0
	_check("w48_none_grey", not lg.can_use(a, sk))
	var logs := _raw_act(lg, a, 1216, e)
	_check("w48_none_skip", _hits(logs, a) == 0 and _texts(logs).contains("未能施展") and int(a.hp) == 1 and not a.cooldowns.has(1216), [_texts(logs), a.cooldowns])
	# 裂焱的再次释放、词条的再次释放都不再付
	a.learn_skill(1217)
	_next_turn(lg)  # 追加、再次释放每回合各一次，炎帝已经用掉这回合的
	a.hp = a.mhp
	logs = _raw_act(lg, a, 1216, e)
	_check("w48_follow_free", _acts(logs).has(1220) and _near(a.mhp - a.hp, five), [_acts(logs), a.mhp - a.hp])
	a.forget_skill(1217)
	_recast_gear(a)
	_next_turn(lg)
	five = maxi(1, floori(a.mhp * 0.05))
	_st(lg, a, "w48").until = int(lg.turn) + 3  # 换过装备，库存照规矩清了
	lg.recast = true
	a.hp = a.mhp
	logs = _raw_act(lg, a, 1216, e)  # 野火照现有规则不能再次释放
	_check("w48_recast_free", _recast_hits(logs, a) > 0 and _near(a.mhp - a.hp, five), [_recast_hits(logs, a), a.mhp - a.hp])
	_st(lg, a, "w48").erase("until")
	_next_turn(lg)
	logs = _raw_act(lg, a, 1212, e)
	_check("w48_recast_one_ember", _recast_hits(logs, a) > 0 and _texts(logs).count("燃血") == 1 and XTianqiWeakB5B.ember(lg, a) == 3, _texts(logs))
	lg.recast = false
	# 反击里放出来的不付
	XTianqiWeakAffix.root_begin(lg, a, sk)
	XTianqiWeakAffix.push_kind(lg, XTianqiWeakAffix.COUNTER)
	_check("w48_counter_free", XTianqiWeakAffix.pay_extra(lg, a, sk) == "normal")
	XTianqiWeakAffix.pop_kind(lg)
	XTianqiWeakAffix.root_end(lg)
	# 总开关关掉：整条不生效，不会变成免费
	XTianqiWeakAffix.WEAK_EXTRA_COST = false
	a.hp = a.mhp
	a.mp = a.mmp
	_raw_act(lg, a, 1215, e)
	_check("w48_switch_off", _near(a.hp, a.mhp) and a.mp < a.mmp)
	XTianqiWeakAffix.WEAK_EXTRA_COST = true
	# 倒下、换装、战斗结束
	_raw_act(lg, a, 1212, e)
	a.hp = 0.0
	lg._die(a)
	XTianqiWeakAffix.root_begin(lg, lg.actors[1], {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	a.remove_state(1)
	a.hp = a.mhp
	_check("w48_down_clears", XTianqiWeakB5B.ember(lg, a) == 0)
	_raw_act(lg, a, 1212, e)
	_exclusive(a, "")
	_check("w48_unequip", XTianqiWeakB5B.ember(lg, a) == 0 and XTianqiWeakAffix.extra_cost_of(lg, a, sk).is_empty())
	_exclusive(a, "w48")
	XTianqiWeakAffix.root_begin(lg, a, {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	lg.end_battle(0)
	# 没戴：炎帝之后照样付魔法
	r = _lina_setup("")
	r[0].start_turn()
	_raw_act(r[0], r[1], 1212, r[0].enemies[0])
	r[1].hp = r[1].mhp
	var mp: float = r[1].mp
	_raw_act(r[0], r[1], 1215, r[0].enemies[0])
	_check("w48_bare", _near(r[1].hp, r[1].mhp) and r[1].mp < mp, [r[1].hp, r[1].mp, mp])
	r[0].end_battle(0)


## 技能列表显示、自动战斗估价
func _lina_ui() -> void:
	var r := _lina_setup()
	var lg = r[0]
	var a: XActor = r[1]
	var sk := XDB.rec("Skills", 1215)
	var ev := XBattleEval.new(lg, a, lg.actors, lg.alive(lg.enemies))
	a.mp = 1.0
	var dry: float = ev.cost_multiplier(sk)
	_check("w48_ui_plain", str(XSkinBattle.skin_costs(lg, a, sk, {}, false)).contains("MP") and XTianqiWeakB5B.hp_instead(lg, a, sk) == 0)
	_st(lg, a, "w48").until = int(lg.turn) + 3
	var costs := str(XSkinBattle.skin_costs(lg, a, sk, {}, false))
	_check("w48_ui_ember", costs.contains("生命") and not costs.contains("MP"), costs)
	var left := XSkinBattle.left_text(lg, a, sk, false)
	_check("w48_ui_left", left.contains("生命") and not left.contains("MP"), left)
	_check("w48_ai_cost", ev.cost_multiplier(sk) > dry * 5.0, [dry, ev.cost_multiplier(sk)])
	a.hp = 1.0
	_check("w48_ui_fallback", str(XSkinBattle.skin_costs(lg, a, sk, {}, false)).contains("MP"))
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
