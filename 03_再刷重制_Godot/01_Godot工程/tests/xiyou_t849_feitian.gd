extends "res://tests/xiyou_t771_weapon_rework.gd"
## 【cc·T849·未经审查】天剑·非天启封剑招改写：
## 1) 改写表：11 招＋4 状态的系数、段数、卡面、冷却、消耗；2) 13／20／22／26／28 层剑道争锋十场（含突破）真实事件页跑完，学到的是改写版、奖励和胜场计数照给；
## 3) 技能页用「剑道争锋（胜）」合成，三招换成剑*唯一，主招都在；4) 剑*唯一 → 三尊依次各一剑、每回合一次；共用冷却；剑*坏不带强制普攻；
## 5) 存读档后仍是改写版；6) 西游档记录与原表（＋D286 再平衡）一致。

const F := 147
const COND_WINS := {1584: [64, 11, 10484], 1580: [116, 11, 10481], 1586: [119, 19, 10547], 1588: [155, 25, 10489], 1582: [145, 9, 10494]}
const NEW := [10481, 10484, 10485, 10486, 10487, 10488, 10489]


func _run() -> void:
	_cards()
	_events()
	_battle_cases()
	_xiyou()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t849_feitian", "passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _sum(id: int) -> float:
	var w := 0.0
	for k in XTianqiSkills.spec(id).damage.stats:
		w += float(XTianqiSkills.spec(id).damage.stats[k]) * float(XTianqiSkills.spec(id).damage.coef)
	return w


func _cards() -> void:
	_tq([F], 81)
	# 招 → [一招段数, 合计]
	var want := {10484: [4, 3.6], 10481: [3, 3.6], 10489: [3, 6.0], 10485: [4, 6.0], 10486: [1, 0.4], 10487: [1, 0.6], 10488: [1, 0.8]}
	for id in want:
		var r := XDB.rec("Skills", id)
		var n := XTianqiSkills._seq_effect_count(r.yepSeq)
		check("segs_%d" % id, n == want[id][0], n)
		check("total_%d" % id, is_equal_approx(_sum(id) * n, want[id][1]), _sum(id) * n)
		check("formula_%d" % id, str(r.damage.formula) == "XTianqiSkills.formula(a,b,%d)" % id and not str(r.note).contains("StartPushState2731"))
		# 卡面百分比＝真实权重
		var line := ""
		for d in XTianqiSkills.desc_lines(XTianqiSkills.spec(id)):  # T892：双攻折算直接乘进伤害行，玩家看到的就是这一行
			if str(d).begins_with("伤害："):
				line = str(d)
		var st: Dictionary = XTianqiSkills.spec(id).damage.stats
		var w := float(st.atk) * (XTianqiBase.fold_rate("pair") if st.get("mat", 0) == st.atk else 1.0)
		var shown := RegEx.create_from_string("各×(\\d+(?:\\.\\d+)?)(%?)$").search(line)
		check("card_%d" % id, shown != null and is_equal_approx(shown.get_string(1).to_float() / (100.0 if shown.get_string(2) == "%" else 1.0), w) and str(r.note).contains(line), line)
	check("sanzun_cap", is_equal_approx(_sum(10486) + _sum(10487) + _sum(10488), 1.8))
	check("no_ce9020", not XDB.rec("Skills", 10485).effects.any(func(e): return int(e.code) == 44))
	check("ce9026_kept", XDB.rec("Skills", 10494).effects.any(func(e): return int(e.code) == 44 and int(e.dataId) == 9026))
	for id in [10486, 10487, 10488]:
		check("hidden_%d" % id, XDB.rec("Skills", id).meta.has("Hide in Battle"))
	var bad := XDB.rec("States", 2732)
	check("huai_no_control", int(bad.restriction) == 0 and int(bad.maxTurns) == 2, bad.restriction)
	for id in [2726, 2730, 2732]:
		check("no_flat_%d" % id, not str(XDB.rec("States", id).note).contains("ShuXing"))
	check("zongheng", str(XDB.rec("States", 10849).note).contains("Element Amplify 1: +10%") and not str(XDB.rec("States", 10849).note).contains("HarmRi"))


## 真实事件页：五场常规争锋，先放原来就会的两招
func _events() -> void:
	var s := _tq([F], 81)
	var a: XActor = s.actor(F)
	check("base_moves", a.skill_ids.has(10072) and a.skill_ids.has(10737))
	var main_spec := XTianqiSkills.spec(10072)
	var foe = XBattleLogic.new()
	foe.setup(4, s, XBattleRandom.create("849"))
	var before := XTianqiSkills.formula(a, foe.enemies[0], XDB.rec("Skills", 10072))
	for v in COND_WINS:
		var c: Array = COND_WINS[v]
		s.map_id = int(c[0])
		var shards := s.item_count(825)
		var r := _play(int(c[0]), int(c[1]))
		check("ev_%d_page" % c[0], r[0] == 0 and r[1] != null and r[1].fought.size() == 1, r[0])
		check("ev_%d_learn" % c[0], a.skill_ids.has(c[2]), a.skill_ids)
		check("ev_%d_var" % c[0], int(s.variable(v)) == 1)
		check("ev_%d_item" % c[0], s.item_count(825) > shards, s.item_count(825))
		check("ev_%d_done" % c[0], _page(int(c[0]), int(c[1])) != 0)
	a.refresh_passive()
	var after := XTianqiSkills.formula(a, foe.enemies[0], XDB.rec("Skills", 10072))
	check("main_wins_plus10", is_equal_approx(after / before, 1.1) and not main_spec.is_empty(), after / before)
	# 突破页：人在队里、本层守层者没打（变量 20 不到线）就开，启封走得到；过了线换成「看来你还是突破不了」那页
	var brk := {1585: [64, 12, [10484, 10546], 13], 1581: [116, 12, [10481, 10482], 20], 1587: [119, 20, [10484, 10548], 22], 1583: [145, 10, [7505], 28], 1589: [155, 26, [10489, 7506], 26]}
	for v in brk:
		var c: Array = brk[v]
		s.map_id = int(c[0])
		s.set_variable(20, 30)
		check("brk_%d_late" % c[0], _page(int(c[0]), int(c[1])) == 2, _page(int(c[0]), int(c[1])))
		s.set_variable(20, int(c[3]))
		var proof := s.item_count(2530)
		var r := _play(int(c[0]), int(c[1]))
		check("brk_%d_page" % c[0], r[0] == 0 and r[1].fought.size() == 1, r[0])
		check("brk_%d_learn" % c[0], c[2].all(func(i): return a.skill_ids.has(i)), a.skill_ids)
		check("brk_%d_reward" % c[0], int(s.variable(v)) == 1 and s.item_count(2530) > proof, s.item_count(2530))
	a.refresh_passive()
	check("main_all_plus30", is_equal_approx(XTianqiSkills.formula(a, foe.enemies[0], XDB.rec("Skills", 10072)) / before, 1.3), before)
	# 技能页：战斗里不列、菜单里能用
	var page := XSkillScene.new()
	page.actor_index = 0
	page.logic = XBattleLogic.new()
	page.logic.state = s
	check("synth_usable", page.usable(XDB.rec("Skills", 10494)))
	page.free()
	var it := Ev.new(4, 1, XDB.rec("CommonEvents", 9026).list)
	it.go()
	check("synth_learn", [10485, 10486, 10487, 10488].all(func(i): return a.skill_ids.has(i)), a.skill_ids)
	check("synth_forget", [10481, 10484, 10489].all(func(i): return not a.skill_ids.has(i)), a.skill_ids)
	check("synth_keep", [10072, 10737, 10547, 10494].all(func(i): return a.skill_ids.has(i)), a.skill_ids)
	# 存读档：旧测试档里已学到的老招号读回来还是改写版
	var s2 := XState.from_dict(s.to_dict().duplicate(true))
	XState._become_current(s2)
	check("reload_rework", s2.actor(F).skill_ids.has(10485) and str(XDB.rec("Skills", 10485).damage.formula).begins_with("XTianqiSkills.formula") and int(s2.variable(1580)) == 1)


func _hits(logs: Array, out: Array) -> void:
	for l in logs:
		if l is Array:
			_hits(l, out)
		elif l is Dictionary and str(l.get("type", "")) == "hit" and l.get("target") is XEnemy:
			out.append(int(l.get("skill", {}).get("id", 0)) if l.get("skill") is Dictionary else 0)


func _fight(ids: Array) -> Array:
	var s := _tq([F], 81)
	var a: XActor = s.actor(F)
	for i in ids:
		a.learn_skill(i)
	a.refresh_passive()
	a.recover_all()
	var lg := XBattleLogic.new()
	lg.setup(4, s, XBattleRandom.create("0000000000000849"))
	for e in lg.enemies:
		e.add_param(0, 1.0e9)
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	return [s, a, lg]


func _battle_cases() -> void:
	var f := _fight([10485, 10486, 10487, 10488, 10547])
	var a: XActor = f[1]
	var lg: XBattleLogic = f[2]
	check("start_zongheng", a.is_state_affected(10849) and not a.is_state_affected(2731), a.state_ids)
	var names := lg.battle_skills(a).map(func(x): return int(x.id))
	check("sanzun_not_listed", names.has(10485) and not names.has(10486) and not names.has(10488) and not names.has(10494), names)
	lg.turn = 1
	var foes: int = lg.alive(lg.enemies).size()
	var h := []
	_hits(lg.act(a, XDB.rec("Skills", 10485), lg.enemies[0]), h)
	print("T849 foes=%d hits=%s" % [foes, h])
	check("weiyi_segs", h.count(10485) == 4 * foes, h.count(10485))
	check("sanzun_once_each", [10486, 10487, 10488].all(func(i): return h.count(i) == foes), h)
	check("sanzun_order", h.find(10486) < h.find(10487) and h.find(10487) < h.find(10488) and h.find(10486) > h.rfind(10485), h)
	check("weiyi_cd", a.cooldown_left(10485) == 4, a.cooldown_left(10485))
	check("intents", [2726, 2730, 2732].all(func(i): return lg.enemies[0].is_state_affected(i)), lg.enemies[0].state_ids)
	a.cooldowns.clear()
	a.recover_all()
	h = []
	_hits(lg.act(a, XDB.rec("Skills", 10485), lg.enemies[0]), h)
	check("sanzun_once_per_turn", h.count(10485) > 0 and h.count(10486) == 0 and h.count(10488) == 0, h)
	lg.turn = 2
	a.cooldowns.clear()
	a.recover_all()
	h = []
	_hits(lg.act(a, XDB.rec("Skills", 10485), lg.enemies[0]), h)
	check("sanzun_next_turn", h.count(10486) == foes, h)
	lg.end_battle()
	f = _fight([10481, 10484, 10489])
	a = f[1]
	lg = f[2]
	lg.act(a, XDB.rec("Skills", 10484), lg.enemies[0])
	check("shared_cd", a.cooldown_left(10484) == 3 and a.cooldown_left(10481) == 3 and a.cooldown_left(10489) == 0, a.cooldowns)
	a.cooldowns.clear()
	a.recover_all()
	lg.act(a, XDB.rec("Skills", 10481), lg.enemies[0])
	check("shared_cd_back", a.cooldown_left(10484) == 3, a.cooldowns)
	lg.end_battle()


func _xiyou() -> void:
	_xy([F], 81)
	for id in NEW + [10494, 10546, 10482, 10547, 10548]:
		var raw: Dictionary = XDB.table("Skills")[id]
		var r := XDB.rec("Skills", id)
		var same := r == raw if not XXiyouNerf.touches("Skills", id) else r == XXiyouNerf.rec("Skills", id, raw)
		check("xy_skill_%d" % id, same)
	for id in [2726, 2730, 2732, 1328]:
		check("xy_state_%d" % id, XDB.rec("States", id) == XDB.table("States")[id])
	var a: XActor = XState.current.actor(F)
	a.learn_skill(10481)
	a.pay_cooldown({"id": 10484, "meta": {"Cooldown": "3"}})
	check("xy_no_shared_cd", a.cooldown_left(10481) == 0)
