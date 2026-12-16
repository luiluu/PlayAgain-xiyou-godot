extends Node
## T815（D428）：苍龙破晓（146 号）暂移出启封抽取池（XImportedBalance.CANGLONG_TIANQI = false）：
## 1. 随机阵容／自选池／候选池均排除 146（五档各 1000 次均抽不到，lineup_ok 拒绝含 146 的阵容）；
## 2. 通关抽角色（含单抽／多选／强者保底／自选）与七首之龙首杀招募均排除 146（大量种子抽不到、保底不断、剩余人数均匀）；
## 3. 事件（add_actor）、商店与兑换（号角 274、兑换大厅传送 EV066）全部拦住；
## 4. 已有启封存档里已有 146 的（在队／出战栏／仓库）照常读入、出战、存取，旧档残留含 146 的未领候选自动重抽；
## 5. 西游档零改动；XImportedBalance.CANGLONG_TIANQI = true 一处改回即可放回候选池。

const Kit := preload("res://tests/lib/tq_save_kit.gd")

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	var kit := Kit.new("xiyou_tianqi_t815_canglong_pool")
	var was_canglong_tq := XImportedBalance.CANGLONG_TIANQI
	var was_release_cl := XImportedBalance.RELEASE_CANGLONG
	var was_fp_override := XTianqi.local_free_pick_override
	XImportedBalance.CANGLONG_TIANQI = false
	XImportedBalance.RELEASE_CANGLONG = true

	_lineup_and_free_pick(kit)
	_draws_and_pity()
	_events_shops_exchange()
	_legacy_tq_save_with_146(kit)
	_xiyou_untouched_and_rollback(kit)

	XImportedBalance.CANGLONG_TIANQI = was_canglong_tq
	XImportedBalance.RELEASE_CANGLONG = was_release_cl
	XTianqi.local_free_pick_override = was_fp_override
	XState.current = null
	kit.teardown()

	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _lineup_and_free_pick(kit: Kit) -> void:
	_check("disabled_flag_default", not XImportedBalance.CANGLONG_TIANQI and XTianqi._disabled(146))
	var expected_strong := XTianqiSkills.ids(XTier.STRONG, true).filter(func(id): return int(id) != 146 and not XImportedBalance.is_disabled_actor(int(id)))
	var w: Array = XTianqi.pool("xunchang")[XTier.WEAK]
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	for d0 in XTianqi.DIFFICULTIES:
		var k := str(d0.key)
		var p := XTianqi.pool(k)
		var strong: Array = p[XTier.STRONG]
		_check("pool_no_146_%s" % k, not strong.has(146) and strong == expected_strong, strong.size())
		_check("lineup_ok_rejects_146_%s" % k, not XTianqi.lineup_ok(k, [146, w[0], w[1], w[2], w[3]]))
		var bad := []
		var firsts := {}
		for i in 1000:
			var l := XTianqi.roll_lineup(k, rng)
			firsts[l[0]] = true
			if l.has(146) or l.size() != 5 or not XTianqi.lineup_ok(k, l):
				bad.append(l)
		_check("roll_1000_no_146_%s" % k, bad.is_empty() and firsts.size() > 20, {"bad": bad.slice(0, 3), "firsts": firsts.size()})
	var fp_file := kit.dir.path_join("free_pick_t815")
	var f := FileAccess.open(fp_file, FileAccess.WRITE)
	if f != null:
		f.store_string("1")
		f.close()
	XTianqi.local_free_pick_override = fp_file
	var fp := XTianqi.free_pick_pool("zhengdao")
	_check("free_pick_no_146", not fp.is_empty() and not (fp.get(XTier.STRONG, []) as Array).has(146))
	XTianqi.local_free_pick_override = ""
	DirAccess.remove_absolute(fp_file)


func _draws_and_pity() -> void:
	var w: Array = XTianqi.pool("xunchang")[XTier.WEAK]
	var base_lineup := [w[0], w[1], w[2], w[3], w[4]]
	var s0 := XTianqi.start_new_game(3, "jiusi", base_lineup)
	XTianqi.take_pending()
	for id in base_lineup:
		s0.add_actor(int(id))
	var strong_pool := XTianqi.draw_pool(s0, [XTier.STRONG])
	_check("draw_pool_strong_no_146", not strong_pool.has(146) and strong_pool.size() == 53, strong_pool.size())
	_check("take_draw_146_rejected", not XTianqi.take_draw(s0, 146))

	# 全部 5 档：前 10 种子走完整 6 次真实 take_draw（含必出强者档位与自选保底），200 种子 × 全 6 次测 draw_offer 分布
	var seen_strong_on_xc5 := {}
	var bad_draws := []
	for key in ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]:
		var s := XTianqi.start_new_game(3, key, base_lineup)
		XTianqi.take_pending()
		for id in base_lineup:
			s.add_actor(int(id))
		s.set_variable(20, 31)
		for sd in range(1, 201):
			s.orb_seed = sd * 97 + 13
			s.flags.tianqi["draws"] = 0
			s.flags.tianqi.erase("offer")
			s.party.assign(base_lineup.duplicate())
			s.battle_slots.assign(base_lineup.duplicate())
			s.saved_actors.clear()
			var use_real_take := sd <= 10
			for step in XTianqi.DRAW_MAX:
				if not use_real_take:
					s.flags.tianqi["draws"] = step
					s.flags.tianqi.erase("offer")
				if not XTianqi.draw_ready(s):
					bad_draws.append([key, sd, step, "not_ready"])
					break
				var r := XTianqi.draw_rule(s, step)
				var offer := XTianqi.draw_offer(s)
				var want_n := int(r.count) if int(r.count) > 0 else XTianqi.draw_pool(s, r.tiers).size()
				if offer.has(146) or offer.size() != want_n or offer.is_empty():
					bad_draws.append([key, sd, step, offer.size(), want_n, offer.has(146)])
					break
				if key == "xunchang" and step == 4:
					seen_strong_on_xc5[int(offer[0])] = true
				if use_real_take:
					var pick := int(offer[sd % offer.size()])
					if not XTianqi.take_draw(s, pick):
						bad_draws.append([key, sd, step, "take_failed", pick])
						break
			if use_real_take and XTianqi.draws_used(s) != XTianqi.DRAW_MAX:
				bad_draws.append([key, sd, "used", XTianqi.draws_used(s)])
	_check("200_seeds_all_diffs_no_146_pity_ok", bad_draws.is_empty(), bad_draws.slice(0, 5))
	_check("xunchang_strong_redistributed", seen_strong_on_xc5.size() > 40 and not seen_strong_on_xc5.has(146), seen_strong_on_xc5.size())

	# 极限剩余人数：53 名强者已有 51 名在队，第 5 次（3 选 1）仍能抽到剩下 2 人、不抽空不卡保底
	var s_edge := XTianqi.start_new_game(3, "jianxian", base_lineup)
	XTianqi.take_pending()
	for id in base_lineup:
		s_edge.add_actor(int(id))
	XTianqi._joining = true
	for id in strong_pool.slice(0, 51):
		s_edge.add_actor(int(id))
	XTianqi._joining = false
	s_edge.set_variable(20, 31)
	s_edge.flags.tianqi["draws"] = 4
	var rem_pool := XTianqi.draw_pool(s_edge, [XTier.STRONG])
	var rem_offer := XTianqi.draw_offer(s_edge)
	_check("near_empty_pool_pity_safe", XTianqi.draw_ready(s_edge) and rem_pool.size() == 2 and rem_offer.size() == 2 and not rem_offer.has(146)
		and XTianqi.take_draw(s_edge, int(rem_offer[0])), [rem_pool, rem_offer])

	# 七首之龙首杀招募（recruit_offer / take_recruit）同样排除 146
	var dragon_bad := []
	for key in ["jiusi", "lianyu", "zhengdao"]:
		var sd_s := XTianqi.start_new_game(3, key, base_lineup)
		XTianqi.take_pending()
		for id in base_lineup:
			sd_s.add_actor(int(id))
		for sd in range(1, 51):
			sd_s.orb_seed = sd * 131
			XTianqiQiyinDragonRun.state(sd_s)["recruit"] = true
			XTianqiQiyinDragonRun.state(sd_s).erase("offer")
			var doffer := XTianqiQiyinDragonRun.recruit_offer(sd_s)
			if doffer.has(146) or doffer.is_empty():
				dragon_bad.append([key, sd, doffer.has(146), doffer.size()])
	_check("dragon_recruit_no_146", dragon_bad.is_empty() and not XTianqiQiyinDragonRun.take_recruit(s0, 146), dragon_bad.slice(0, 5))


func _events_shops_exchange() -> void:
	var w: Array = XTianqi.pool("xunchang")[XTier.WEAK]
	var lineup := [w[0], w[1], w[2], w[3], w[4]]
	var s := XTianqi.start_new_game(3, "jiusi", lineup)
	XTianqi.take_pending()
	for id in lineup:
		s.add_actor(int(id))
	XState.current = s
	# 事件直接入队（含 CE 2506）
	s.add_actor(146)
	_check("event_add_actor_146_blocked", not s.party.has(146) and not s.saved_actors.has(146))
	# 商店／兑换（号角 274 与兑换大厅 EV066）
	var horn := XDB.rec("Items", 274)
	_check("horn_274_blocked_in_tq", XTianqi.horn_blocked(s, horn) and not XItemMarks.can_acquire_item(s, horn)
		and not XItemMarks.can_buy(s, horn, 0) and s.gain_item(274, 1) == 0 and s.item_count(274) == 0)
	var adv_items := XAdvance._tianqi_items(s, [[274, 1], [1, 1]])
	_check("shop_and_exchange_blocked", XTianqiTrim.hides(4, 66) and XTianqi.horn_blocked(s, horn)
		and not adv_items.any(func(p): return int(p[0]) == 274) and adv_items.size() == 1, adv_items)


func _legacy_tq_save_with_146(kit: Kit) -> void:
	var w: Array = XTianqi.pool("jiusi")[XTier.WEAK]
	var old_lineup := [146, w[0], w[1], w[2], w[3]]
	var s := XTianqi.start_new_game(1, "jiusi", old_lineup)
	XTianqi.take_pending()
	for id in old_lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.set_variable(20, 16)
	s.actor(146).change_level(50)
	s.actor(146).recover_all()
	s.flags.tianqi["draws"] = 2
	s.flags.tianqi["offer"] = [146, 1, 13]
	XTianqiQiyinDragonRun.state(s)["recruit"] = true
	XTianqiQiyinDragonRun.state(s)["offer"] = [146]
	XState.current = s
	var back := kit.roundtrip(1)
	_check("legacy_tq_save_loads_with_146", back != null and back.party.has(146) and back.battle_slots.has(146)
		and not XImportedBalance.is_disabled_actor(146, back) and XActorWarehouse.enabled(146),
		{"party": back.party if back != null else [], "slots": back.battle_slots if back != null else []})
	# 旧档里 146 照常能进战、能放技能
	var lg := XBattleLogic.new()
	lg.setup(2, back)
	var a146: XActor = null
	for m in lg.actors:
		if m.actor_id == 146:
			a146 = m
	var sk := XDB.rec("Skills", 10092)
	var dmg := XCanglong.formula(a146, sk) if a146 != null else 0.0
	_check("legacy_tq_146_usable_in_battle", a146 != null and lg.can_use(a146, sk) and dmg > 0.0, dmg)
	# 旧档未领候选里若残留 146，自动重抽有效候选，不卡死
	var rerolled := XTianqi.draw_offer(back)
	var dragon_rerolled := XTianqiQiyinDragonRun.recruit_offer(back)
	_check("legacy_stale_offer_rerolled_cleanly", not rerolled.is_empty() and not rerolled.has(146)
		and not dragon_rerolled.is_empty() and not dragon_rerolled.has(146), [rerolled, dragon_rerolled])
	# 仓库里的 146 也能正常读出并取出
	var s_wh := XTianqi.start_new_game(2, "jiusi", [w[0], w[1], w[2], w[3], w[4]])
	XTianqi.take_pending()
	for id in [w[0], w[1], w[2], w[3], w[4]]:
		s_wh.add_actor(int(id))
	s_wh.saved_actors.append(146)
	s_wh.actor(146)
	XState.current = s_wh
	var wh_back := kit.roundtrip(2)
	var wh_list := XActorWarehouse.list(wh_back, false)
	var wd := XActorWarehouse.withdraw(wh_back, wh_list.find(146))
	_check("legacy_tq_warehouse_146_ok", wh_list.has(146) and wd == "ok" and wh_back.party.has(146), [wh_list, wd])


func _xiyou_untouched_and_rollback(kit: Kit) -> void:
	# 西游档零改动
	var xy := XState.new_game_blank()
	XState.current = xy
	XConfig.whisper_mark("rift2")
	var horn := XDB.rec("Items", 274)
	var goods := XItemMarks.shop_goods([[0, 274, 0, 0]], 132)
	xy.set_switch(2494, true)
	xy.gain_gold(5000)
	xy.gain_item(188, 10)
	var can_buy_before := XItemMarks.can_acquire_item(xy, horn) and XItemMarks.can_buy(xy, horn, 0)
	var gained := xy.gain_item(274, 1)
	xy.add_actor(146)
	_check("xiyou_untouched", XImportedBalance.RELEASE_CANGLONG and not XImportedBalance.is_disabled_actor(146, xy)
		and not XImportedBalance.is_hidden_actor(146, xy) and not XImportedBalance.horn_id_disabled(274, xy)
		and goods.any(func(g): return int(g[1]) == 274) and can_buy_before
		and gained == 1 and xy.party.has(146), [goods, can_buy_before, gained, xy.party])
	(XConfig._values.codexWhisperSeen as Array).erase("rift2")

	# 以后放回只改一处（XImportedBalance.CANGLONG_TIANQI = true）
	var w: Array = XTianqi.pool("jiusi")[XTier.WEAK]
	var s_tq := XTianqi.start_new_game(3, "jiusi", [w[0], w[1], w[2], w[3], w[4]])
	XTianqi.take_pending()
	for id in [w[0], w[1], w[2], w[3], w[4]]:
		s_tq.add_actor(int(id))
	XImportedBalance.CANGLONG_TIANQI = true
	_check("rollback_one_switch_restores_146", not XTianqi._disabled(146)
		and XTianqi.pool("jiusi")[XTier.STRONG].has(146)
		and XTianqi.draw_pool(s_tq, [XTier.STRONG]).has(146)
		and XTianqi.lineup_ok("jiusi", [146, w[0], w[1], w[2], w[3]]))
	XImportedBalance.CANGLONG_TIANQI = false
	_check("rollback_restored_off", XTianqi._disabled(146))
