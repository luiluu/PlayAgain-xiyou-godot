extends Node
## 【小A·未经审查】T708 西游档 166 号「利姆露」重做与四阶解封综合专项
## 覆盖：
## 1) 时空漩涡四阶前置 9 项矩阵（含 R2 反例 A 天启篇禁建/禁写、反例 B 有 rift4 缺 rift1～3 前缀回填）；
## 2) 技能／被动／乘区池（globalHarmRi/critHarmRi 实取、magical 强制、魔防穿透、Warmup:2/Cooldown:10、捕食快照与乌列尔留层、专武 ×2 限缩 6 招、强化石 155/151、CE5 清理）；
## 3) R2 P2-3（冷缓存 494→166 识别、宝宝路线门控、单支老号角扣件后一次性资格、双向切档 migrate_party）与
##    R2 P2-4（预约覆盖／清空／存档退款、原槽异法宝重试快照 vs 玩家手操、低级 W93 完整战斗视图排除＋异化结算自动卸装）与
##    R2 P2-5（老档多件 127 零删件、普通仓 withdraw 取出、择优序＋索引升序、星级仓独有不阻塞首赠、星级仓 pre_sync 失败回滚）；
## 4) 强度量数（显式关闭测试模式）：D272 木桩全等级段（含 Lv15/30 同期低级法宝 0 石压力档与 99 回退档）＋ Boss 实战复核（守层者 466/468/469 与洪荒 854）。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
var passed := 0
var total := 0
var _run_bench := true
var _bench_only := false


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail))


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--no-bench":
			_run_bench = false
		elif arg == "--bench-only":
			_bench_only = true
	_run.call_deferred()


func _seen() -> Array:
	XConfig.ensure_loaded()
	return XConfig._values.codexWhisperSeen as Array


func _reset_seen(keys: Array = []) -> void:
	_seen().clear()
	for k in keys:
		if not _seen().has(k):
			_seen().append(k)
	XRift._mark_visit.clear()


func _equip_in_slot(a: XActor, eq: Dictionary) -> void:
	var etype := int(eq.get("etypeId", 0))
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			a.equips[i] = eq
			return


func _xiyou_state() -> XState:
	var s := XState.new_game_blank()
	s.actor_max_level = 99
	s.set_switch(2494, true)  # 地狱难度（允许超强者）
	XState.current = s
	return s


func _tianqi_state() -> XState:
	var s := XState.new_game_blank()
	s.flags["tianqi"] = {"rules": 1}
	XState.current = s
	return s


func _run() -> void:
	TestEnv.isolate("xiyou_rimuru_rework", false)
	XTestMode.set_enabled(false)
	check("env.test_mode_off", not XTestMode.enabled())
	XRift.STAGE2 = true
	XRift.STAGE3 = true
	XRift.STAGE4 = true
	XRift.RIFT4_ANIM = true
	XRift.BACKFILL_FROM_SAVE = true
	XRimuru.REWORK = true
	XRimuru.CE5_CLEANUP = true
	XRimuru.STONE_CAP_DELIST = true
	XRimuru.FABAO_127_DELIST = true
	XImportedBalance.RELEASE_CANGLONG = true
	XImportedBalance.RELEASE_XUFENG = true
	XImportedBalance.RELEASE_RIMURU = true
	XImportedBalance.RIMURU_HORN_GATE = true
	XImportedBalance.RIMURU_TIANQI = false
	XMagicWeapon.SCALE_99_TO_888 = true
	XRift.clear_cache()
	XRimuru.clear_cache()

	if not _bench_only:
		_test_rift4()
		_test_skills_and_combat()
		_test_stones_and_ce5()
		_test_transactions_p23_p24_p25()
	if _run_bench:
		_test_benchmarks()

	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


## ---- 1. 时空漩涡四阶前置 9 项矩阵（v0.3 6.1） ----

func _test_rift4() -> void:
	var xy := _xiyou_state()
	# 1) 同次进大厅看完 rift3 挡住 rift4，离开再进放行
	_reset_seen(["rift1", "rift2"])
	XRift.on_map_setup(4)
	XConfig.whisper_mark("rift3")
	check("r4.same_visit_blocked", XConfig.whisper_seen(XRift.RIFT3_VISIT_KEY) and not bool(MVScript.eval_expr(XRift.RIFT4_CONDITION)))
	XRift.on_map_setup(132)
	XRift.on_map_setup(4)
	check("r4.next_visit_allowed", not XConfig.whisper_seen(XRift.RIFT3_VISIT_KEY) and bool(MVScript.eval_expr(XRift.RIFT4_CONDITION)))

	# 2) 已有 rift3、缺 rift4 且 EV208 自开关 A 已开 → 补记 rift4、不重播、stage()==4
	_reset_seen(["rift1", "rift2", "rift3"])
	var s_done := _xiyou_state()
	s_done.set_self_switch(4, XRift.RIFT4, "A", true)
	var added2 := XRift.backfill_from_save(s_done, 4)
	check("r4.backfill_r4", added2 == ["rift4"] and XRift.stage() == 4, [added2, XRift.stage()])

	# 3) EV208 结构校验：首条 mark('rift4')、RIFT4_ANIM=true 含 111 成立支 3 条 355（play→replayMissed→transformLobby）＋411 Else 像素过场、末尾落自开关 A
	_reset_seen(["rift1", "rift2", "rift3"])
	var m4 := XDB.map(4)
	var ev208 = m4.events[XRift.RIFT4] if m4.events.size() > XRift.RIFT4 else null
	check("r4.ev208_exists", ev208 is Dictionary and int(ev208.id) == 208 and m4.events[XRift.RIMURU_EV] is Dictionary and m4.events[XRift.MOB4_EV] is Dictionary)
	var body: Array = ev208.pages[1].list
	check("r4.ev208_mark_and_a", str(body[0].parameters[0]) == "CodexWhisper.mark('rift4');" and int(body[body.size() - 2].code) == 123 and str(body[body.size() - 2].parameters[0]) == "A")
	var cond_idx := body.find_custom(func(c): return int(c.code) == 111 and str(c.parameters[1]) == "CodexRift4.available()")
	var comic_355_ok := cond_idx >= 0 and cond_idx + 3 < body.size() \
		and int(body[cond_idx + 1].code) == 355 and str(body[cond_idx + 1].parameters[0]) == "CodexRift4.play();" \
		and int(body[cond_idx + 2].code) == 355 and str(body[cond_idx + 2].parameters[0]) == "CodexRift4.replayMissed();" \
		and int(body[cond_idx + 3].code) == 355 and str(body[cond_idx + 3].parameters[0]) == "CodexRift4.transformLobby();"
	var old_anim_en := XRift4Anim.ENABLED
	XRift4Anim.ENABLED = true
	var avail_on := bool(MVScript.eval_expr("CodexRift4.available()"))
	XRift4Anim.ENABLED = false
	var avail_off := bool(MVScript.eval_expr("CodexRift4.available()"))
	XRift4Anim.ENABLED = old_anim_en
	check("r4.anim_fallback_branch", comic_355_ok and avail_on and not avail_off, [comic_355_ok, avail_on, avail_off])
	check("r4.ev208_keep_xiyou", XRift.keep_event(4, 208, xy) and XRift.keep_event(4, 209, xy) and XRift.keep_event(4, 210, xy))

	# 4) 【R2 反例 A】天启篇在全局已有 rift3、无 rift4 时进大厅：不建 EV208～210、条件为假、禁写 rift4、漫画不可用
	_reset_seen(["rift1", "rift2", "rift3"])
	var tq := _tianqi_state()
	var tq_m4 := XDB.map(4)
	var has_208: bool = tq_m4.events.size() > XRift.RIFT4 and tq_m4.events[XRift.RIFT4] != null
	check("r4.tq_no_ev208", not has_208 and not XRift.keep_event(4, 208, tq) and not XRift.keep_event(4, 209, tq) and not XRift.keep_event(4, 210, tq))
	check("r4.tq_cond_false", not bool(MVScript.eval_expr("CodexWhisper.xiyouOnly()")) and not bool(MVScript.eval_expr(XRift.RIFT4_CONDITION)) and not bool(MVScript.eval_expr("CodexRift4.available()")))
	var wrote_tq := XConfig.whisper_mark("rift4")
	check("r4.tq_no_write_rift4", not wrote_tq and not _seen().has("rift4"), _seen())
	tq.set_self_switch(4, XRift.RIFT4, "A", true)
	check("r4.tq_no_backfill", XRift.backfill_from_save(tq, 4).is_empty() and not _seen().has("rift4"))

	# 5) 【R2 反例 B】西游档全局已有 rift4 但缺前缀 rift1/2/3、EV208 A 已开：按序补全前缀、不覆盖 rift4、stage() 恢复 4
	_xiyou_state()
	_reset_seen(["rift4"])
	check("r4.broken_prefix_stage2", XRift.stage() == 2)
	var added_b := XRift.backfill_from_save(s_done, 4)
	check("r4.backfill_prefix_fixed", added_b == ["rift1", "rift2", "rift3"] and _seen().has("rift4") and XRift.stage() == 4, [added_b, _seen(), XRift.stage()])

	# 6) 往返切档缓存自动刷新（西游 → 天启 → 西游）
	var xy2 := _xiyou_state()
	var m4_xy := XDB.map(4)
	check("r4.cache_roundtrip_xy", m4_xy.events.size() > XRift.RIFT4 and m4_xy.events[XRift.RIFT4] != null)
	XState.current = tq
	var m4_tq2 := XDB.map(4)
	check("r4.cache_roundtrip_tq", m4_tq2.events.size() <= XRift.RIFT4 or m4_tq2.events[XRift.RIFT4] == null)
	XState.current = xy2

	# 7) STAGE2 / STAGE3 / STAGE4 各自回退时 stage()<4，无遗产新档号角不上架、can_buy=false
	_reset_seen(["rift1", "rift2", "rift3", "rift4"])
	var horn_rec := XDB.rec("Items", XRimuru.HORN)
	var fresh_xy := _xiyou_state()
	fresh_xy.gold = 999999
	fresh_xy.items[188] = 99
	XRift.STAGE4 = false
	check("r4.off_stage4", XRift.stage() == 3 and not XImportedBalance.rimuru_horn_on_sale(fresh_xy) and not XItemMarks.can_buy(fresh_xy, horn_rec, 5000))
	XRift.STAGE4 = true
	XRift.STAGE3 = false
	check("r4.off_stage3", XRift.stage() == 2 and not XImportedBalance.rimuru_horn_on_sale(fresh_xy))
	XRift.STAGE3 = true
	XRift.STAGE2 = false
	check("r4.off_stage2", XRift.stage() == 1 and not XImportedBalance.rimuru_horn_on_sale(fresh_xy))
	XRift.STAGE2 = true
	check("r4.all_on_stage4", XRift.stage() == 4 and XImportedBalance.rimuru_horn_on_sale(fresh_xy) and XItemMarks.can_buy(fresh_xy, horn_rec, 5000))

	# 8) 西游老档例外 vs 天启老档无例外
	_reset_seen(["rift1", "rift2", "rift3"])  # 尚未进四阶
	var leg_xy := _xiyou_state()
	leg_xy.items[XRimuru.HORN] = 1
	check("r4.legacy_xy_allowed", XImportedBalance.rimuru_horn_on_sale(leg_xy))
	var leg_tq := _tianqi_state()
	leg_tq.items[XRimuru.HORN] = 1
	leg_tq.party.append(166)
	check("r4.legacy_tq_blocked", not XImportedBalance.rimuru_horn_on_sale(leg_tq) and XImportedBalance.horn_id_disabled(XRimuru.HORN, leg_tq))
	_reset_seen(["rift1", "rift2", "rift3", "rift4"])


## ---- 2. 技能、被动、乘区池与战内核心机制（v0.3 3.1～4.3） ----

func _test_skills_and_combat() -> void:
	var s := _xiyou_state()
	s.flags[XRimuru.FLAG_STONE_PTS] = 100
	s.add_actor(166)
	var a: XActor = s.actor(166)
	a.change_level(99)
	# 确认职业 164 习得表已替换且原表／共享被动原件未动
	var raw_cls: Dictionary = XDB.table("Classes")[164]
	check("sk.raw_class_untouched", (raw_cls.learnings as Array).any(func(l): return int(l.skillId) == 9982))
	check("sk.learned_10", a.skill_ids.has(9952) and a.skill_ids.has(19614) and a.skill_ids.has(19621) and a.skill_ids.has(19625) and not a.skill_ids.has(9982))
	# 装备毕业专武 93 与满级法宝 127
	var w93: Dictionary = XGear.create("weapon", 93, s)
	var f127: Dictionary = XGear.create("armor", 127, s)
	f127["level"] = 99
	a.equips[0] = w93
	_equip_in_slot(a, f127)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()

	# 校验 P2-1：全部终伤池（+500% → ×6.00）与爆伤池（+690% → ×8.40，含 Kyo 12-05 选项 A W93 爆伤 +460%）实测 100% 命中
	var pc := a.passive_cache()
	check("sk.harm_pool_500", is_equal_approx(float(pc.globalHarmRi), 5.0), pc.globalHarmRi)
	check("sk.crit_pool_690", is_equal_approx(float(pc.critHarmRi), 6.9), pc.critHarmRi)
	check("sk.skillpass_19615", is_equal_approx(float(pc.skillPass.get(19615, {}).get("rate", 0.0)), 3.5), pc.skillPass.get(19615))
	check("sk.skillpass_19614", is_equal_approx(float(pc.skillPass.get(19614, {}).get("rate", 0.0)), 3.0), pc.skillPass.get(19614))

	# 校验魔法模式强制（覆盖 9952 原 mixed）与魔防穿透 30% / 40%
	for i in 5:
		s.set_battle_slot(i, 166 if i == 0 else 0)
	var logic := XBattleLogic.new()
	logic.setup(70, s, XBattleRandom.create(XRandomStream.hex64(42)))
	var foe: XEnemy = logic.enemies[0]
	# 开战自带 1 层捕食 + 永恒吞噬·极 19635
	check("cb.start_pred1_and_apex", a.is_state_affected(XRimuru.ST_PRED1) and a.is_state_affected(XRimuru.ST_ETERNAL_APEX), a.state_ids)

	# 逐招核对 damage.before 钩子（mode=magical + mdf rate）
	var d9952 := XDamage.calculate(XDB.rec("Skills", 9952), a, foe, {"critical": true, "preview": true, "variance": false})
	check("cb.9952_magical", d9952.breakdown.weights == [0.0, 1.0], d9952.breakdown.weights)
	var ops_meg := XRimuru.damage_ops(XDB.rec("Skills", 19613), a)
	var ops_bee := XRimuru.damage_ops(XDB.rec("Skills", 19614), a)
	check("cb.mdf_pierce_ops", ops_meg.size() == 2 and is_equal_approx(float(ops_meg[1].value), 0.70) and ops_bee.size() == 2 and is_equal_approx(float(ops_bee[1].value), 0.75))

	# 校验确认段 19635 ×2 仅对专属 6 招生效，通用技能书不翻倍
	var sk_gen := XDB.rec("Skills", 1)  # 普通物理普攻（非专属 6 招）
	var c_gen := XDamage.calculate(sk_gen, a, foe, {"critical": false, "preview": true, "variance": false})
	var f_gen := XDamage.finish(c_gen, sk_gen, a, foe, false)
	check("cb.apex_excludes_generic", is_equal_approx(f_gen, float(c_gen.value)), [f_gen, c_gen.value])
	var c_ex := XDamage.calculate(XDB.rec("Skills", 19615), a, foe, {"critical": true, "preview": true, "variance": false})
	var f_ex := XDamage.finish(c_ex, XDB.rec("Skills", 19615), a, foe, false)
	check("cb.apex_doubles_exclusive", is_equal_approx(f_ex, float(c_ex.value) * 2.0), [f_ex, c_ex.value])

	# T1：别西卜预热不可用，大贤者回合首回 +15 TP；施放 19615 一次回 +20 TP、叠 1 层捕食（1→2）
	a.tp = 0.0
	a.mp = 0.0
	logic.start_turn()
	check("cb.t1_great_sage", is_equal_approx(a.tp, 15.0) and a.mp > 0.0, [a.tp, a.mp])
	check("cb.t1_beelzebub_warmup", not logic.can_use(a, XDB.rec("Skills", 19614)))
	check("cb.t1_attack_19615_tp0", a.attack_skill_id() == 19615 and logic.can_use(a, a.attack_skill()))
	var tp_before := a.tp
	logic.act(a, XDB.rec("Skills", 19615), foe)
	check("cb.19615_tp_once_and_stack", is_equal_approx(a.tp, tp_before + 20.0) and XRimuru.predation_stacks(a) == 2, [a.tp, tp_before, XRimuru.predation_stacks(a)])
	# 再放 19612 黑炎狱：耗 20 TP、回 +10 TP 一次（净 -10）、叠层 2→3、目标挂 19634 黑炎灼蚀
	tp_before = a.tp
	logic.act(a, XDB.rec("Skills", 19612), foe)
	check("cb.19612_tp_stack_scorch", is_equal_approx(a.tp, tp_before - 20.0 + 10.0) and XRimuru.predation_stacks(a) == 3 and foe.is_state_affected(XRimuru.ST_SCORCH), [a.tp, tp_before, XRimuru.predation_stacks(a), foe.state_ids])
	logic.end_turn()

	# T2：别西卜预热解封（大贤者回 15 TP 后共 40 TP，需 50 TP 方可施放），施放前 3 层全计入伤害、整招后乌列尔留 1 层、自身回复 15% 最大生命一次、进 10 回合冷却
	logic.start_turn()
	check("cb.t2_beelzebub_tp50_gate", is_equal_approx(a.tp, 40.0) and not logic.can_use(a, XDB.rec("Skills", 19614)), [a.tp])
	a.tp = 50.0
	check("cb.t2_beelzebub_ready", logic.can_use(a, XDB.rec("Skills", 19614)))
	a.hp = floorf(a.mhp * 0.5)
	var hp_before := a.hp
	var logs_b := logic.act(a, XDB.rec("Skills", 19614), foe)
	var b_hits := logs_b.filter(func(e): return e is Dictionary and str(e.get("type", "")) == "hit" and is_same(e.get("target"), foe))
	check("cb.beelzebub_6hits_equal_snap", b_hits.size() == 6 and is_equal_approx(float(b_hits[0].hp), float(b_hits[5].hp)), b_hits.size())
	check("cb.beelzebub_uriel_keep1", XRimuru.predation_stacks(a) == 1, XRimuru.predation_stacks(a))
	check("cb.beelzebub_heal15_once", is_equal_approx(a.hp - hp_before, floorf(a.mhp * 0.15)), [a.hp - hp_before, floorf(a.mhp * 0.15)])
	check("cb.beelzebub_cd10", int(a.cooldowns.get(19614, 0)) == 10, a.cooldowns.get(19614, 0))
	# 无乌列尔放神之怒清 0 层；0 层有乌列尔放神之怒仍 0 层（不凭空送层）
	a.skill_ids.erase(XRimuru.SK_URIEL)
	a.tp = 100.0
	a.mp = a.mmp
	logic.act(a, XDB.rec("Skills", 19613), foe)
	check("cb.no_uriel_clear0", XRimuru.predation_stacks(a) == 0)
	a.skill_ids.append(XRimuru.SK_URIEL)
	a.cooldowns.erase(19613)
	a.tp = 100.0
	logic.act(a, XDB.rec("Skills", 19613), foe)
	check("cb.uriel_0_stays_0", XRimuru.predation_stacks(a) == 0)
	logic.end_battle(0)
	_check_rimuru_skill_cards()


func _check_rimuru_skill_cards() -> void:
	var banned := ["西游档", "天启", "启封", "a.mat", "skillMasteryLevel"]
	var was_scale := XMagicWeapon.SCALE_99_TO_888
	for sc in [true, false]:
		XMagicWeapon.SCALE_99_TO_888 = sc
		var tag_sc := "s888" if sc else "s99"
		for sid in XRimuru.EXCLUSIVE_SKILLS:
			var sk := XDB.rec("Skills", sid)
			var rows := XHelpCard.content(sk, "skill", false, 380.0).map(func(r): return XHelpCard.plain(str(r[0])).replace("\\lock[1]", ""))
			var card := "\n".join(PackedStringArray(rows))
			var coef := XRimuru.skill_coef(sid)
			var want_expr := "伤害：每段(%d+己·魔攻*%d)*(1+技能等级)" % [int(XRimuru.SK_BASE[sid]), coef]
			if XRimuru.STACK_BONUS_PCT.has(sid):
				want_expr += "*(1+捕食层数*%d%%)" % int(XRimuru.STACK_BONUS_PCT[sid])
			var bad_words := []
			for w in banned:
				if card.contains(w):
					bad_words.append(w)
			var cost_cells := []
			for ln in rows:
				for cell in str(ln).split("\\col[50]"):
					var t := cell.strip_edges()
					if t.begins_with("消耗："):
						cost_cells.append(t)
			var expect_costs: Array = ["消耗：无"] if (int(sk.mpCost) == 0 and int(sk.tpCost) == 0) else ["消耗：%dMP" % int(sk.mpCost), "消耗：%dTP" % int(sk.tpCost)]
			check("card.%s.%d.formula" % [tag_sc, sid], card.contains(want_expr) and str(sk.damage.formula).contains("a.mat*%d" % coef), [want_expr, sk.damage.formula, card])
			check("card.%s.%d.no_pipe_and_clean" % [tag_sc, sid], not card.contains("｜") and bad_words.is_empty(), [bad_words, card])
			check("card.%s.%d.cost_no_dup" % [tag_sc, sid], cost_cells == expect_costs, [cost_cells, expect_costs])
	XMagicWeapon.SCALE_99_TO_888 = was_scale
	# 确认 19614/19615 随 SCALE_99_TO_888 实际切换了不同系数
	check("card.scale_diff_19614_19615", XRimuru.SK_COEF[XRimuru.SK_BEELZEBUB][0] != XRimuru.SK_COEF[XRimuru.SK_BEELZEBUB][1]
		and XRimuru.SK_COEF[XRimuru.SK_BLACK_FLAME][0] != XRimuru.SK_COEF[XRimuru.SK_BLACK_FLAME][1])


## ---- 3. 强化石 155/151、商店停售与 CE5 清理 ----

func _test_stones_and_ce5() -> void:
	var s := _xiyou_state()
	_reset_seen(["rift1", "rift2", "rift3", "rift4"])
	s.add_actor(166)
	s.add_actor(1)
	var a166: XActor = s.actor(166)
	var a1: XActor = s.actor(1)
	# 云霄 CE 1219 原件丝毫未动
	var ce1219_raw: Dictionary = XDB.table("CommonEvents")[1219]
	check("st.ce1219_untouched", not ce1219_raw.is_empty() and str(ce1219_raw.get("name", "")) != "")
	# Item 151/155 西游副本脱钩 CE 1218/1219 且清理 2845 残余定价
	var i151 := XDB.rec("Items", 151)
	var i155 := XDB.rec("Items", 155)
	check("st.decoupled_ce", (i151.effects as Array).is_empty() and (i155.effects as Array).is_empty() and not str(i151.note).contains("2845"))
	# 非利姆露拒用不扣件
	s.items[155] = 2
	s.items[151] = 6
	var r_other := XRimuru.use_stone(s, a1, 155)
	check("st.reject_other", not bool(r_other.ok) and s.item_count(155) == 2)
	# 小石 +2%，大石 +20%，满 100 截断并拒用后续、商店停售＋can_buy=false
	s.items[XRimuru.ITEM_WILL_SHARD] = 200
	check("st.shop_listed_under_cap", XRimuru.stones_on_sale(s) and XItemMarks.can_buy(s, i155, 0) and XItemMarks.can_buy(s, i151, 0))
	var r1 := XRimuru.use_stone(s, a166, 155)
	check("st.small_plus2", bool(r1.ok) and XRimuru.stone_pts(s) == 2 and s.item_count(155) == 1)
	for _i in 5:
		XRimuru.use_stone(s, a166, 151)
	check("st.cap_100", XRimuru.stone_pts(s) == 100 and s.item_count(151) == 1)
	var r_full := XRimuru.use_stone(s, a166, 151)
	check("st.reject_at_100", not bool(r_full.ok) and s.item_count(151) == 1)
	check("st.cap_delisted", not XRimuru.stones_on_sale(s) and not XItemMarks.can_buy(s, i155, 0) and not XItemMarks.can_buy(s, i151, 0))

	# CE 5 残留清理（不改原表）
	var ce5_xy := XDB.rec("CommonEvents", 5)
	var txt_xy := JSON.stringify(ce5_xy.list)
	check("ce5.cleaned_xy", txt_xy.contains("海岸洞窟") and txt_xy.contains("哥布林英雄谷") and txt_xy.contains("哀嚎迷窟") and not txt_xy.contains("利姆鲁"))
	var txt_raw := JSON.stringify(XDB.table("CommonEvents")[5].list)
	check("ce5.raw_untouched", txt_raw.contains("利姆鲁的图书馆"))


## ---- 4. 商店下架、R2 P2-3 / P2-4 / P2-5 全事务回归 ----

func _test_transactions_p23_p24_p25() -> void:
	_reset_seen(["rift1", "rift2", "rift3", "rift4"])

	# 4.1 法宝 127 下架与 can_buy 拦截
	var s := _xiyou_state()
	s.gold = 999999
	var raw_shop := [[2, 127, 0, 0], [0, 494, 0, 0], [0, 2788, 0, 0]]
	var filtered := XItemMarks.shop_goods(raw_shop, 132)
	check("tx.delist_127", not filtered.any(func(g): return g[0] == 2 and g[1] == 127))
	check("tx.can_buy_127_false", not XItemMarks.can_buy(s, XDB.rec("Armors", 127), 0))

	# 4.2 【R2 P2-3】冷缓存 recruit_actor_id(494) == 166 与宝宝路线识别＋四阶门控
	XItemMarks._recruit_cache.clear()
	var h494 := XDB.rec("Items", 494)
	check("p23.cold_recruit_id", XItemMarks.recruit_actor_id(h494) == 166 and XBabyAllActors.horn_actor(h494) == 166, XItemMarks.recruit_actor_id(h494))
	_reset_seen(["rift1", "rift2", "rift3"])  # 四阶前
	var sb := _xiyou_state()
	sb.set_switch(XBabyAllActors.SWITCH, true)
	var baby_pre := XBabyAllActors.prepare(sb, [[0, 2788, 0, 0]])
	var baby_pre_shop := XItemMarks.shop_goods(baby_pre[0], 132)
	check("p23.baby_pre_stage4_blocked", not baby_pre_shop.any(func(g): return g[0] == 0 and g[1] == 494))
	_reset_seen(["rift1", "rift2", "rift3", "rift4"])  # 四阶后
	var baby_post := XBabyAllActors.prepare(sb, [[0, 2788, 0, 0]])
	var baby_post_shop := XItemMarks.shop_goods(baby_post[0], 132)
	check("p23.baby_post_stage4_listed", baby_post_shop.any(func(g): return g[0] == 0 and g[1] == 494))

	# 4.3 【R2 P2-3】四阶前西游老档只有 1 支 494（166 不在队/仓）：扣件后仍凭一次性资格成功入队（不死循环）
	_reset_seen(["rift1", "rift2", "rift3"])
	var s_leg := _xiyou_state()
	s_leg.items[494] = 1
	check("p23.single_horn_precheck", XRimuru.horn_use_block_reason(s_leg, h494) == "")
	var leg_grant := not XImportedBalance.rimuru_gate_met() and XImportedBalance.rimuru_horn_on_sale(s_leg)
	s_leg.gain_item(494, -1)
	XRimuru.arm_horn_use(s_leg, leg_grant)
	s_leg.reserve_common_event(XRimuru.CE_RECRUIT)
	XRimuru.begin_ce2526(s_leg)
	s_leg.clear_common_event()
	var ok_leg := XRimuru.recruit_via_ce2526(s_leg)
	XRimuru.end_ce2526(s_leg)
	var a_leg: XActor = s_leg.actor(166)
	var fslot := XRimuru._fabao_slot(a_leg)
	check("p23.single_horn_recruited", ok_leg and s_leg.party.has(166) and s_leg.item_count(494) == 0 and XRimuru._is_gear_base(a_leg.equips[fslot], "armor", 127) and XRimuru._save_has_gear(s_leg, "weapon", 93), [ok_leg, s_leg.party, s_leg.item_count(494)])
	# 四阶前脚本直调 CE 2526（无号角）：仍被门控拦死
	var s_direct := _xiyou_state()
	check("p23.direct_ce_blocked", not XRimuru.recruit_via_ce2526(s_direct) and not s_direct.party.has(166))
	# 【小o P3-1】四阶前、无老档资格时通用入队口 add_actor(166) 也拦住：不入队、不建入队标记、不送法宝 127
	var s_gen := _xiyou_state()
	var gen_msgs: Array = []
	s_gen.add_actor(166, func(m): gen_msgs.append(m))
	check("p31.generic_add_blocked", not s_gen.party.has(166) and not bool(s_gen.flags.get(XRimuru.FLAG_JOINED_127, false))
		and not XRimuru._save_has_gear(s_gen, "armor", 127) and gen_msgs == [XRimuru.NOTICE_GATE], [s_gen.party, gen_msgs])
	# 同条件下有老档资格（持 494）时通用入队口放行（与号角门控口径一致）
	var s_gen2 := _xiyou_state()
	s_gen2.items[494] = 1
	s_gen2.add_actor(166)
	check("p31.generic_add_legacy_ok", s_gen2.party.has(166))
	# 已在队/在仓重复用号角：扣件前拒用不消耗
	s_leg.items[494] = 1
	check("p23.dup_in_party_blocked", XRimuru.horn_use_block_reason(s_leg, h494) != "" and s_leg.item_count(494) == 1)
	s_leg.party.erase(166)
	s_leg.saved_actors.append(166)
	check("p23.dup_in_wh_blocked", XRimuru.horn_use_block_reason(s_leg, h494) != "" and s_leg.item_count(494) == 1)

	# 4.4 【R2 P2-3】双向切档 migrate_party(s, is_tq) 回归：西游 → 天启（166 迁仓清槽）→ 读回西游（166 留队留槽）
	_reset_seen(["rift1", "rift2", "rift3", "rift4"])
	var xy_save := _xiyou_state()
	xy_save.party.assign([1, 166])
	xy_save.battle_slots = [1, 166, 0, 0, 0]
	xy_save.actor(1)
	xy_save.actor(166)
	var xy_dict: Dictionary = JSON.parse_string(JSON.stringify(xy_save.to_dict()))
	var tq_dict: Dictionary = xy_dict.duplicate(true)
	tq_dict["flags"] = {"tianqi": {"rules": 1}}
	# 当前是西游档 → 读天启档：166 必须挪出队伍与出战栏
	var loaded_tq := XState.from_dict(tq_dict)
	check("p23.switch_xy_to_tq", not loaded_tq.party.has(166) and not loaded_tq.battle_slots.has(166) and loaded_tq.saved_actors.has(166), [loaded_tq.party, loaded_tq.battle_slots, loaded_tq.saved_actors])
	# 当前是天启档 → 读回西游档：166 必须留在队伍与出战栏
	var loaded_xy := XState.from_dict(xy_dict)
	check("p23.switch_tq_to_xy", loaded_xy.party.has(166) and loaded_xy.battle_slots.has(166), [loaded_xy.party, loaded_xy.battle_slots])

	# 4.5 【R2 P2-4 缺口 1】预约覆盖／清空／存档退还号角
	var s_ov := _xiyou_state()
	s_ov.items[494] = 1
	s_ov.gain_item(494, -1)
	XRimuru.arm_horn_use(s_ov, false)
	s_ov.reserve_common_event(XRimuru.CE_RECRUIT)
	check("p24.to_dict_keeps_horn", int(s_ov.to_dict().items.get(494, 0)) == 1)
	s_ov.reserve_common_event(10)  # 被其它 CE 覆盖
	check("p24.overwrite_refunds", s_ov.item_count(494) == 1, s_ov.item_count(494))
	# 清槽未执行退款
	s_ov.gain_item(494, -1)
	XRimuru.arm_horn_use(s_ov, false)
	s_ov.reserve_common_event(XRimuru.CE_RECRUIT)
	s_ov.clear_common_event()
	check("p24.clear_refunds", s_ov.item_count(494) == 1, s_ov.item_count(494))

	# 4.6 【R2 P2-4 缺口 2】原槽异法宝锁槽失败 → 解锁重试认出同一件异法宝并穿上 127；若玩家主动换装则尊重手操
	var s_rt := _xiyou_state()
	s_rt.party.append(166)
	var a_rt: XActor = s_rt.actor(166)
	var rt_slot := XRimuru._fabao_slot(a_rt)
	var other_fb1: Dictionary = XGear.create("armor", 143, s_rt)  # 原槽异法宝 X
	a_rt.equips[rt_slot] = other_fb1
	# 模拟法宝槽封印状态（trait 54/13）
	var seal_id := _make_seal_state(13)
	a_rt.add_state(seal_id)
	var ok_fail := XRimuru.on_join(s_rt)
	check("p24.locked_slot_pending", not ok_fail and not bool(s_rt.flags.get(XRimuru.FLAG_JOINED_127, false)) and s_rt.flags.get(XRimuru.FLAG_PENDING_127) is Dictionary and s_rt.gear.any(func(e): return XRimuru._is_gear_base(e, "armor", 127)))
	# 解封后重试：原槽仍是 other_fb1 → 不误判手操，成功换上 127 且 other_fb1 安全回包
	a_rt.remove_state(seal_id)
	XRimuru.retry_pending_equips(s_rt)
	check("p24.retry_same_other_equips_127", bool(s_rt.flags.get(XRimuru.FLAG_JOINED_127, false)) and XRimuru._is_gear_base(a_rt.equips[rt_slot], "armor", 127) and s_rt.gear.any(func(e): return is_same(e, other_fb1)), [s_rt.flags, a_rt.equips[rt_slot]])
	# 对照：玩家主动换上另一件法宝 Y → 重试尊重玩家手操、置完成标不强覆盖
	var s_man := _xiyou_state()
	s_man.party.append(166)
	var a_man: XActor = s_man.actor(166)
	var fb_x: Dictionary = XGear.create("armor", 143, s_man)
	var fb_y: Dictionary = XGear.create("armor", 137, s_man)
	a_man.equips[rt_slot] = fb_x
	a_man.add_state(seal_id)
	XRimuru.on_join(s_man)
	a_man.remove_state(seal_id)
	a_man.equips[rt_slot] = fb_y  # 玩家主动换装 Y
	XRimuru.retry_pending_equips(s_man)
	check("p24.retry_manual_swap_respected", bool(s_man.flags.get(XRimuru.FLAG_JOINED_127, false)) and is_same(a_man.equips[rt_slot], fb_y))

	# 4.7 【R2 P2-4 缺口 3】旧档 <75 级 W93 正常卸装与待选卸装失败时的全量战斗视图排除
	var s_w := _xiyou_state()
	s_w.party.append(166)
	var a_w: XActor = s_w.actor(166)
	a_w.change_level(30)
	var bare_mat := a_w.mat
	var bare_aplus := a_w.action_plus_set().size()
	var bare_harm := float(a_w.passive_cache().globalHarmRi)
	s_w.gain_gear("weapon", 93, 1)
	var w93_low: Dictionary = s_w.gear.pop_back()
	a_w.equips[0] = w93_low
	# 挂异化待选（alien 字段），阻断 XEquipment.change 卸装
	w93_low["alien"] = {"uid": "alien-t708", "affix": "mirror", "origin": "boss", "config": {}, "plainName": str(w93_low.name), "lastName": str(w93_low.name)}
	XAlienation.ledger(s_w).pending = {"uid": "alien-t708", "kind": "w", "id": str(w93_low.get("instanceId", "")), "old": "mirror", "next": "mirror"}
	XRimuru.after_load(s_w)
	a_w.param_mark_dirty()
	a_w.refresh_passive()
	check("p24.low_w93_kept_pending", bool(s_w.flags.get(XRimuru.FLAG_PENDING_93, false)) and is_same(a_w.equips[0], w93_low) and a_w.raw_equip_list().any(func(e): return is_same(e, w93_low)))
	check("p24.low_w93_zero_gains", is_equal_approx(a_w.mat, bare_mat) and a_w.action_plus_set().size() == bare_aplus and is_equal_approx(float(a_w.passive_cache().globalHarmRi), bare_harm) and a_w.attack_skill_id() != 19615 and not a_w.battle_start_state_tags().any(func(t): return int(t[1]) == XRimuru.ST_ETERNAL_APEX), [a_w.mat, bare_mat, a_w.action_plus_set(), a_w.passive_cache().globalHarmRi, a_w.attack_skill_id()])
	# 结算异化待选（背包待选件 resolve → 自动触发 retry_pending_equips）后自动卸下回包
	s_w.gain_gear("weapon", 1, 1)
	var bag_alien: Dictionary = s_w.gear.back()
	bag_alien["alien"] = {"uid": "alien-t708-bag", "affix": "mirror", "origin": "boss", "config": {}, "plainName": str(bag_alien.name), "lastName": str(bag_alien.name)}
	XAlienation.ledger(s_w).pending = {"uid": "alien-t708-bag", "kind": "w", "id": str(bag_alien.get("instanceId", "")), "old": "mirror", "next": "mirror"}
	var res_al := XAlienation.resolve(s_w, false)
	check("p24.low_w93_auto_unequip_after_resolve", bool(res_al.get("ok", false)) and a_w.equips[0] == null and not bool(s_w.flags.get(XRimuru.FLAG_PENDING_93, false)) and s_w.gear.any(func(e): return is_same(e, w93_low)), [res_al, a_w.equips[0], s_w.flags.get(XRimuru.FLAG_PENDING_93)])

	# 4.8 【R2 P2-5】老档多件 127 零删件＋择优序（品质降序＋并列下标升序）＋普通仓 withdraw 取出＋星级仓独有不阻塞＋pre_sync 写盘失败回滚
	var s_m := _xiyou_state()
	s_m.party.append(166)
	var a_m: XActor = s_m.actor(166)
	var fb_a: Dictionary = XGear.create("armor", 127, s_m)
	var fb_b: Dictionary = XGear.create("armor", 127, s_m)
	var fb_c: Dictionary = XGear.create("armor", 127, s_m)
	fb_a["level"] = 20
	fb_b["level"] = 20
	fb_c["level"] = 50
	for p_i in 8:
		fb_a.params[p_i] = 0.0
		fb_b.params[p_i] = 0.0
		fb_c.params[p_i] = 0.0
	s_m.gear = [fb_a, fb_b, fb_c]
	XRimuru.on_join(s_m)
	check("p25.multi127_zero_delete_and_best", is_same(a_m.equips[rt_slot], fb_c) and s_m.gear.size() == 2 and s_m.gear.has(fb_a) and s_m.gear.has(fb_b))
	# 并列下标升序验证
	var s_tie := _xiyou_state()
	s_tie.party.append(166)
	var t0: Dictionary = XGear.create("armor", 127, s_tie)
	var t1: Dictionary = XGear.create("armor", 127, s_tie)
	for p_i in 8:
		t0.params[p_i] = 0.0
		t1.params[p_i] = 0.0
	s_tie.gear = [t0, t1]
	XRimuru.on_join(s_tie)
	check("p25.tie_index_asc", is_same(s_tie.actor(166).equips[rt_slot], t0))

	# 普通仓独有合格 127 经 XWarehouse.withdraw 取出穿戴（容量扣减）
	var s_wh := _xiyou_state()
	XWarehouse.create(s_wh, "<仓库:99>")
	s_wh.gain_gear("armor", 127, 1)
	var fb_wh: Dictionary = s_wh.gear.back()
	var dep_wh := XWarehouse.deposit(s_wh, "armor", fb_wh)
	var cap_before := int(s_wh.warehouses["仓库"].currentCapacity)
	s_wh.party.append(166)
	XRimuru.on_join(s_wh)
	check("p25.normal_wh_withdraw_equip", dep_wh and cap_before == 1 and is_same(s_wh.actor(166).equips[rt_slot], fb_wh) and int(s_wh.warehouses["仓库"].currentCapacity) == cap_before - 1 and s_wh.gear.is_empty(), [dep_wh, cap_before, s_wh.warehouses["仓库"].currentCapacity])

	# 星级仓库独有 127 不阻塞本档首赠 ＋ 存仓 pre_sync 失败回滚
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	var s_sw := _xiyou_state()
	var fb_star: Dictionary = XGear.create("armor", 127, s_sw)
	s_sw.gear.append(fb_star)
	var dep_err := XStarWarehouse.deposit_gear(s_sw, fb_star)
	check("p25.star_deposit_ok", dep_err == "" and s_sw.gear.is_empty(), dep_err)
	s_sw.party.append(166)
	XRimuru.on_join(s_sw)
	check("p25.star_does_not_block_first_gift", XRimuru._is_gear_base(s_sw.actor(166).equips[rt_slot], "armor", 127) and not is_same(s_sw.actor(166).equips[rt_slot], fb_star))
	# 模拟写盘失败（目录占住仓库文件位，同 xiyou_star_warehouse._write_fail：真实 rename 失败且零 Godot ERROR → pre_sync 原貌还原）
	var orig_w93: Dictionary = (XDB.table("Weapons")[93] as Dictionary).duplicate(true)
	orig_w93["kind"] = "weapon"
	orig_w93["base"] = 93
	orig_w93["instanceId"] = "test-pre-sync-w93"
	var snap_before := JSON.stringify(orig_w93)
	s_sw.gear.append(orig_w93)
	var old_path := XStarWarehouse.path_override
	XStarWarehouse.path_override = XSave.dir().path_join("t708_write_fail_dir")
	XStarWarehouse._loaded_path = "<unloaded>"
	var blocker := ProjectSettings.globalize_path(XStarWarehouse.path())
	DirAccess.remove_absolute(blocker)
	DirAccess.make_dir_recursive_absolute(blocker)
	var fail_err := XStarWarehouse.deposit_gear(s_sw, orig_w93)
	DirAccess.remove_absolute(blocker)
	XStarWarehouse.path_override = old_path
	XStarWarehouse._loaded_path = "<unloaded>"
	check("p25.star_pre_sync_rollback", fail_err != "" and JSON.stringify(orig_w93) == snap_before, fail_err)

	# 老档 166 技能迁移（保留自学通用技能书，去除 9982/10018/9976，补齐新招，幂等）
	var s_mig := _xiyou_state()
	s_mig.party.append(166)
	var a_mig: XActor = s_mig.actor(166)
	a_mig.change_level(60)
	a_mig.skill_ids.assign([9952, 9982, 10018, 9976, 47])  # 47 为自学通用技能书
	XRimuru.after_load(s_mig)
	check("p25.old_166_skill_mig", not a_mig.skill_ids.has(9982) and not a_mig.skill_ids.has(10018) and not a_mig.skill_ids.has(9976) and a_mig.skill_ids.has(47) and a_mig.skill_ids.has(19614) and a_mig.skill_ids.has(19624))
	check("p25.old_166_idempotent", XRimuru.after_load(s_mig) == 0)


func _make_seal_state(etype_id: int) -> int:
	var t: Array = XDB.table("States")
	var id := t.size()
	t.append({"id": id, "name": "测试封印槽", "traits": [{"code": 54, "dataId": etype_id, "value": 0}],
		"note": "", "meta": {}, "iconIndex": 0, "restriction": 0, "priority": 50,
		"autoRemovalTiming": 0, "minTurns": 1, "maxTurns": 1, "removeAtBattleEnd": false, "effects": []})
	return id


## ---- 5. 全等级段木桩量数（D272）＋ Boss 实战复核（Kyo 12-05「直接拿 boss 练手」） ----

func _mean(arr: Array) -> float:
	var s := 0.0
	for v in arr:
		s += float(v)
	return s / maxf(1.0, float(arr.size()))


func _median(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var a := arr.duplicate()
	a.sort()
	var n := a.size()
	return float(a[n / 2]) if n % 2 == 1 else (float(a[n / 2 - 1]) + float(a[n / 2])) * 0.5


func _bench_seeds_5_10(aid: int, art_id: int, wpn_id: int, lv: int, art_lv: int, mastery: int, stone_pts: int, seeds: Array, troop_id := 70, honghuang := false, hold3 := false, policy := "") -> Dictionary:
	var out5 := []
	var out10 := []
	for sd in seeds:
		seed(1000003 + aid * 7919 + int(sd))
		var s := XState.new_game_blank()
		s.actor_max_level = 99
		s.random_master = XRandomStream.hex64(1000003 + aid * 7919 + int(sd))
		s.set_switch(2494, true)
		if honghuang:
			s.set_switch(2483, true)
		s.set_variable(20, 30)
		if stone_pts > 0:
			s.flags[XRimuru.FLAG_STONE_PTS] = stone_pts
		XState.current = s
		# 小o R1 P2-3：量数夹具显式给四阶资格（--bench-only 跳过前置用例时也成立），否则四阶门控把利姆露挡在队外
		_reset_seen(["rift1", "rift2", "rift3", "rift4"])
		XRift.clear_cache()
		s.add_actor(aid)
		for i in 5:
			s.set_battle_slot(i, aid if i == 0 else 0)
		check("bench.fixture_in_party_%d_s%d" % [aid, int(sd)], s.party.has(aid) and s.actor(aid) != null and s.battle_slots.size() > 0 and int(s.battle_slots[0]) == aid, [s.party, s.battle_slots])
		var a: XActor = s.actor(aid)
		a.change_level(lv)
		for slot_i in a.equips.size():
			a.equips[slot_i] = null
		if art_id > 0:
			var art: Dictionary = a.make_equip("armor", art_id)
			art["level"] = art_lv
			_equip_in_slot(a, art)
		if wpn_id > 0:
			a.equips[0] = a.make_equip("weapon", wpn_id)
		a.param_mark_dirty()
		a.refresh_passive()
		for sid in a.skill_ids:
			a.mastery_levels[sid] = mastery
		if wpn_id == 93:
			a.mastery_levels[XRimuru.SK_BLACK_FLAME] = mastery
		a.recover_all()

		var logic := XBattleLogic.new()
		var rng := XBattleRandom.create(str(s.random_master))
		logic.setup(troop_id, s, rng)
		var foe: XEnemy = logic.enemies[0]
		foe.param_refresh()
		foe.recover_all()
		var orig_mhp := foe.mhp

		var total_dmg := 0.0
		var dmg5 := 0.0
		for t in 10:
			logic.start_turn()
			var n_act := 1
			for p in a.action_plus_set():
				if rng.rule_now().next_float("action_plus") < float(p):
					n_act += 1
			for _k in n_act:
				if not logic.can_move(a):
					continue
				a.mp = a.mmp
				a.tp = 100.0
				a.hp = a.mhp
				var sk = null
				if aid == 122:
					for cand in [6039, 6028, 6026, 6025, 6024, 6023, 6022, 6021]:
						if a.skill_ids.has(cand) and logic.can_use(a, XDB.rec("Skills", cand)):
							sk = XDB.rec("Skills", cand)
							break
				elif aid == 166 and policy.begins_with("hold"):
					# 小o P2-2：固定走法「蓄 K 层」——捕食 ≥K 且大招可用就放（别西卜优先、其次神之怒），否则叠层
					if XRimuru.predation_stacks(a) >= int(policy.substr(4)):
						for cand in [19614, 19613]:
							var rec := XDB.rec("Skills", cand)
							if a.skill_ids.has(cand) and logic.can_use(a, rec):
								sk = rec
								break
					if sk == null:
						for cand in [19615, 19612, 19611, 9952]:
							var rec := XDB.rec("Skills", cand)
							if (a.skill_ids.has(cand) or a.attack_skill_id() == cand) and logic.can_use(a, rec):
								sk = rec
								break
				elif hold3 and aid == 166 and XRimuru.predation_stacks(a) < 3:
					for cand in [19615, 19612, 19611, 9952]:
						var rec := XDB.rec("Skills", cand)
						if (a.skill_ids.has(cand) or a.attack_skill_id() == cand) and logic.can_use(a, rec):
							sk = rec
							break
				if sk == null:
					var pick := XSmartAI.choose(logic, a)
					sk = pick.get("skill")
				if sk == null:
					continue
				var logs: Array = logic.act(a, sk, foe)
				for e in logs:
					if e is Dictionary and str(e.get("type", "")) == "hit" and is_same(e.get("target"), foe):
						total_dmg += maxf(0.0, float(e.get("hp", 0.0)))
				if foe.is_dead():
					foe.remove_state(1)
				foe.hp = orig_mhp
			logic.end_turn()
			if t == 4:
				dmg5 = total_dmg
		check("bench.fixture_nonzero_%d_%d_s%d" % [aid, troop_id, int(sd)], total_dmg > 0.0 or (troop_id == 469 and aid == 122), [total_dmg])  # 469 鸿蒙狂刀 0 伤是已知例外
		out5.append(dmg5 / 1.0e12)
		out10.append(total_dmg / 1.0e12)
		logic.end_battle(0)
	return {"r5": out5, "r10": out10}


func _report_window(tag: String, lv: int, art_lv: int, mastery: int, wpn_kd: int, wpn_rm: int, stone_pts: int, seeds: Array, troop_id := 70, honghuang := false, hold3 := false) -> Dictionary:
	var kd := _bench_seeds_5_10(122, 4575, wpn_kd, lv, art_lv, mastery, 0, seeds, troop_id, honghuang, false)
	var rm := _bench_seeds_5_10(166, 127, wpn_rm, lv, art_lv, mastery, stone_pts, seeds, troop_id, honghuang, hold3)
	var kd5: Array = kd.r5
	var rm5: Array = rm.r5
	var kd10: Array = kd.r10
	var rm10: Array = rm.r10
	var r5_mean := _mean(rm5) / maxf(1e-12, _mean(kd5))
	var r10_mean := _mean(rm10) / maxf(1e-12, _mean(kd10))
	var r5_med := _median(rm5) / maxf(1e-12, _median(kd5))
	var r10_med := _median(rm10) / maxf(1e-12, _median(kd10))
	var row := {
		"tag": tag, "lv": lv, "troop": troop_id, "hh": honghuang, "hold3": hold3,
		"kd5": kd5.map(func(v): return snappedf(v, 0.0001)),
		"rm5": rm5.map(func(v): return snappedf(v, 0.0001)),
		"kd10": kd10.map(func(v): return snappedf(v, 0.0001)),
		"rm10": rm10.map(func(v): return snappedf(v, 0.0001)),
		"r5_mean": snappedf(r5_mean, 0.0001), "r10_mean": snappedf(r10_mean, 0.0001), "b_mean": snappedf((r5_mean + r10_mean) * 0.5, 0.0001),
		"r5_med": snappedf(r5_med, 0.0001), "r10_med": snappedf(r10_med, 0.0001), "b_med": snappedf((r5_med + r10_med) * 0.5, 0.0001),
	}
	print("RIMURU_BENCH ", JSON.stringify(row))
	return row


## 小o P2-2（v0.3 §5.3.3）：同期低级法宝＋满 100 石，狂刀算一次、利姆露逐走法（AI、蓄0～蓄3）各跑 3 种子，取可达上界
const EARLY_POLICIES := ["ai", "hold0", "hold1", "hold2", "hold3"]


func _report_policies(tag: String, lv: int, art_lv: int, mastery: int, stone_pts: int, seeds: Array) -> Dictionary:
	var kd := _bench_seeds_5_10(122, 4575, 0, lv, art_lv, mastery, 0, seeds)
	var top := {"r5_mean": 0.0, "r10_mean": 0.0, "r5_med": 0.0, "r10_med": 0.0}
	var best := {}
	for pol in EARLY_POLICIES:
		var rm := _bench_seeds_5_10(166, 127, 0, lv, art_lv, mastery, stone_pts, seeds, 70, false, false, "" if pol == "ai" else pol)
		var v := {
			"r5_mean": _mean(rm.r5) / maxf(1e-12, _mean(kd.r5)),
			"r10_mean": _mean(rm.r10) / maxf(1e-12, _mean(kd.r10)),
			"r5_med": _median(rm.r5) / maxf(1e-12, _median(kd.r5)),
			"r10_med": _median(rm.r10) / maxf(1e-12, _median(kd.r10)),
		}
		print("RIMURU_BENCH ", JSON.stringify({"tag": tag, "policy": pol, "lv": lv, "art_lv": art_lv, "mastery": mastery, "stones": stone_pts,
			"kd5_exact": (kd.r5 as Array), "rm5_exact": (rm.r5 as Array), "kd10_exact": (kd.r10 as Array), "rm10_exact": (rm.r10 as Array),
			"kd10": (kd.r10 as Array).map(func(x): return snappedf(x, 0.0001)), "rm10": (rm.r10 as Array).map(func(x): return snappedf(x, 0.0001)),
			"r5_mean": snappedf(v.r5_mean, 0.0001), "r10_mean": snappedf(v.r10_mean, 0.0001), "r5_med": snappedf(v.r5_med, 0.0001), "r10_med": snappedf(v.r10_med, 0.0001)}))
		for k in top:
			if float(v[k]) > float(top[k]):
				top[k] = float(v[k])
				best[k] = pol
	var row := {"tag": tag, "lv": lv, "upper": top.duplicate(), "best": best}
	for k in top:
		row.upper[k] = snappedf(float(top[k]), 0.0001)
	print("RIMURU_BENCH_UPPER ", JSON.stringify(row))
	return top


func _test_benchmarks() -> void:
	var prev_ra := XRiftAlien.ENABLED
	XRiftAlien.ENABLED = false  # 基准对照关闭漩涡随机异化（避免双方随机到不同丧钟/战狂词条污染同 Boss 对照）
	var seeds := [1, 2, 3]
	XMagicWeapon.SCALE_99_TO_888 = true
	XRimuru.clear_cache()

	# A. Boss 实战收口主锚（D306 补，Kyo 12-05：玉皇 466、伏羲 468、洪荒 854，3 种子，Lv75/80/99 各档落进 1.40～1.60×）
	var boss_anchor_specs := [
		["boss_yuhuang_466", 466, false],
		["boss_fuxi_468", 468, false],
		["boss_honghuang_854", 854, true],
	]
	for bsp in boss_anchor_specs:
		for lv in [75, 80, 99]:
			var br := _report_window("%s_lv%d" % [str(bsp[0]), lv], lv, 99, 32, 2019, 93, 100, seeds, int(bsp[1]), bool(bsp[2]), false)
			check("bench.%s_lv%d_in_band" % [str(bsp[0]), lv], br.b_med >= 1.40 and br.b_med <= 1.60, br)

	# B. 鸿蒙老祖 469（狂刀 0 伤，无法算倍数，只报两边伤害）
	for lv in [75, 80, 99]:
		var hm := _report_window("boss_hongmeng_469_lv%d" % lv, lv, 99, 32, 2019, 93, 100, seeds, 469, false, false)
		check("bench.hongmeng_lv%d_reported" % lv, _median(hm.rm10) >= 0.0, hm)

	# C. 木桩毕业只报告（D306 补：不再作为收口标准）
	for lv in [75, 80, 99]:
		var g_ai := _report_window("dummy_grad_ai_lv%d" % lv, lv, 99, 32, 2019, 93, 100, seeds, 70, false, false)
		check("bench.dummy_lv%d_reported" % lv, g_ai.b_med > 0.0, g_ai)

	# D. 前中期全断点防超模（含 Lv15/30 同期低级法宝 0 石压力档与满法宝满石压力档，全部 ≤1.20×）
	var early_specs := [
		["early_lv1_low0", 1, 1, 0, 0],
		["early_lv15_low0", 15, 15, 8, 0],
		["early_lv15_full100", 15, 99, 32, 100],
		["early_lv19_full100", 19, 99, 32, 100],
		["early_lv20_low0", 20, 15, 8, 0],
		["early_lv30_low0", 30, 39, 16, 0],
		["early_lv30_full100", 30, 99, 32, 100],
		["early_lv34_full100", 34, 99, 32, 100],
		["early_lv35_low0", 35, 39, 16, 0],
		["early_lv45_full100", 45, 99, 32, 100],
		["early_lv60_full100_h3", 60, 99, 32, 100],
		["early_lv70_full100_h3", 70, 99, 32, 100],
	]
	for sp in early_specs:
		var use_h3 := str(sp[0]).ends_with("_h3")
		var r := _report_window(str(sp[0]), int(sp[1]), int(sp[2]), int(sp[3]), 0, 0, int(sp[4]), seeds, 70, false, use_h3)
		check("bench.%s_le_120" % str(sp[0]), r.r5_mean <= 1.20 and r.r10_mean <= 1.20 and r.r5_med <= 1.20 and r.r10_med <= 1.20, r)

	# D2. 小o P2-2：同期低级法宝（级＝塔层上限 min(99, 9+3×层)）＋满 100 石，逐走法取可达上界，全部 ≤1.20×
	var early_low_full := [
		["early_low_full_lv1", 1, 1, 0],
		["early_low_full_lv15", 15, 15, 8],
		["early_low_full_lv19", 19, 15, 8],
		["early_low_full_lv20", 20, 15, 8],
		["early_low_full_lv30", 30, 39, 16],
		["early_low_full_lv34", 34, 39, 16],
		["early_low_full_lv35", 35, 39, 16],
		["early_low_full_lv45", 45, 54, 20],
		["early_low_full_lv60", 60, 69, 26],
		["early_low_full_lv70", 70, 78, 29],
		["early_full99_lv60", 60, 99, 32],
		["early_full99_lv70", 70, 99, 32],
	]
	for sp in early_low_full:
		var up := _report_policies(str(sp[0]), int(sp[1]), int(sp[2]), int(sp[3]), 100, seeds)
		check("bench.%s_upper_le_120" % str(sp[0]), up.values().all(func(x): return float(x) <= 1.20), up)

	# E. 99 折算关闭回退档（Lv45 ≤1.20×，Lv99 报告）
	XMagicWeapon.SCALE_99_TO_888 = false
	XRimuru.clear_cache()
	var fb45 := _report_window("fallback99_lv45", 45, 99, 32, 0, 0, 100, seeds, 70, false, false)
	check("bench.fb99_lv45_le_120", fb45.r5_mean <= 1.20 and fb45.r10_mean <= 1.20 and fb45.r5_med <= 1.20 and fb45.r10_med <= 1.20, fb45)
	var fb99 := _report_window("fallback99_lv99_dummy", 99, 99, 32, 2019, 93, 100, seeds, 70, false, false)
	check("bench.fb99_lv99_reported", fb99.b_med > 0.0, fb99)
	XMagicWeapon.SCALE_99_TO_888 = true
	XRiftAlien.ENABLED = prev_ra
	XRimuru.clear_cache()
