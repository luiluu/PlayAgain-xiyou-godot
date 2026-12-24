extends Node
## 【小A·T903】启封（天启篇）云裳订单纯本档存储＋跨存档全局变量（899/900/1476/1000/开关2281）西游/启封分离专项。
## 覆盖：
## 1. 云裳订单纯本档：启封全流程不建不读写 yunshang_orders_v1；外部账本损坏免疫；
##    备份（游戏内 XSave.backup）、直接复制存档文件、不朽战斗掉天丝与回合推进、制作扣天丝、领取、领取中途读档、
##    同一档读档重领不能多得、卖出、进阶（扣碎片＋删天衣＋同步技能）全部实测不多出、不丢失、不重复扣天丝／碎片。
## 2. 西游云裳对照：西游档仍走 yunshang_orders_v1，行为零变化。
## 3. 全局变量（899/900/1476/1000、开关 2281）：西游读写 global.ksv、启封读写 global_tianqi.ksv；
##    西游→启封、启封→西游互不带入；启封内部各档（新开／读档／重启清缓存）照原版共用；西游文件键与行为一字不变；
##    核对启封开局 v14=1（30 层玉皇大帝可拿 900）与 switch 2302=false（奇异石碑拿不到 899）。
## 4. 回退开关 XYunshangOrders.TIANQI_LOCAL = false 与 XGlobalVars.SPLIT_TIANQI = false 各自完整退回旧行为。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var _root := ""


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1200))
	return ok


func _clean_dir(d: String) -> void:
	DirAccess.make_dir_recursive_absolute(d)
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))


func _use_sub(name: String) -> String:
	var d := _root.path_join(name)
	_clean_dir(d)
	XSave.dir_override = d
	XConfig.path_override = d.path_join("options.json")
	XConfig._loaded_path = "<unloaded>"
	XTestMode.unlock_override = d.path_join("tm_unlock")
	XTestMode.state_override = d.path_join("tm_state")
	XTestMode._on_loaded_from = "<unloaded>"
	XYunshangOrders.path_override = ""
	XYunshangOrders.TIANQI_LOCAL = true
	XYunshangOrders.reload()
	XYunshangOrders.storage_error = ""
	XYunshangOrders.error = ""
	XGlobalVars.SPLIT_TIANQI = true
	XGlobalVars.path_override = ""
	XGlobalVars.tianqi_path_override = ""
	XGlobalVars.reset_cache()
	return d


func _new_tq(seed_val := -1) -> XState:
	XTianqi.JOIN_GIFTS = false
	var s := Kit.new_game("jianxian", "war", seed_val)
	s.actor_max_level = 99
	XTianqi._joining = true
	XYunshang.recruit(s)
	XTianqi._joining = false
	var c := s.actor(XYunshang.ACTOR)
	c.change_level_mv(60)
	XYunshang.sync(c)
	s.set_battle_slot(0, XYunshang.ACTOR)
	s.gain_item(XYunshangOrders.SILK, 100)
	s.gain_item(XYunshangOrders.SHARD, 300)
	s.map_id = 4
	XState.current = s
	return s


func _new_xiyou() -> XState:
	var s := XState.new_game(2, 1, [8, 9, 10])
	XState.current = s
	s.actor_max_level = 99
	XYunshang.recruit(s)
	var c := s.actor(XYunshang.ACTOR)
	c.change_level_mv(60)
	XYunshang.sync(c)
	s.gain_item(XYunshangOrders.SILK, 100)
	s.gain_item(XYunshangOrders.SHARD, 300)
	s.map_id = 4
	return s


func _copy_save_file(from_slot: int, to_slot: int) -> void:
	var bytes := FileAccess.get_file_as_bytes(XSave.path(from_slot))
	var f := FileAccess.open(XSave.path(to_slot), FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _craft_one(s: XState, tag: String) -> Dictionary:
	var err1 := XYunshangOrders.submit(s)
	if err1 != "":
		return {"error": err1}
	var uid := str(XYunshangOrders.order(s).spec._yunUid)
	for i in range(XYunshangOrders.PROGRESS):
		XYunshangOrders.progress(s, "%s:%d" % [tag, i])
	var err2 := XYunshangOrders.claim(s)
	if err2 != "":
		return {"error": err2}
	return XYunshangOrders.find_uid(s, uid)


func _test_yunshang_backup_and_copy() -> void:
	# 1a. 游戏内备份（XSave.backup）与不写外部账本：A 制作／领取／卖出／进阶均不串 B，也不重复扣天丝／碎片
	_use_sub("ys_backup")
	var sA := _new_tq(90301)
	# 备份前先做 1 件天衣，让 A 的 flags.tianqi.yunshang 已经存在
	var r0 := _craft_one(sA, "pre0")
	var r0_uid := str(r0.get("_yunUid", ""))
	_check("ys.pre_crafted_no_file", XYunshang.is_robe(r0) and sA.item_count(XYunshangOrders.SILK) == 85
		and not FileAccess.file_exists(XYunshangOrders.path()) and not sA.flags.has(XYunshangOrders.PROFILE_FLAG))
	_check("ys.save1", XSave.save(1))
	var bak := XSave.backup()
	_check("ys.bak_slot", bak >= XSave.BACKUP_FIRST)

	# A 存读档：绝不重复扣天丝
	_check("ys.reloadA_no_double_deduct", XSave.load_slot(1) and XState.current.item_count(XYunshangOrders.SILK) == 85
		and XYunshangOrders.owned(XState.current).size() == 1)
	sA = XState.current

	# A 再做 3 件天衣（共 4 件，扣 45 天丝 → 剩 40），然后做 1 阶进阶（扣 50 碎片→250，消 3 件→剩 1 件），再把剩下的 r0 卖掉（剩 0 件）
	var r1 := _craft_one(sA, "a1")
	var r2 := _craft_one(sA, "a2")
	var r3 := _craft_one(sA, "a3")
	_check("ys.A_crafted_3", XYunshang.is_robe(r1) and XYunshang.is_robe(r2) and XYunshang.is_robe(r3)
		and sA.item_count(XYunshangOrders.SILK) == 40 and XYunshangOrders.owned(sA).size() == 4)
	_check("ys.A_advance_1", XYunshangOrders.advance(sA, [r1, r2, r3]) == ""
		and XYunshang.stage(sA.actor(XYunshang.ACTOR)) == 1
		and sA.item_count(XYunshangOrders.SHARD) == 250
		and XYunshangOrders.owned(sA).size() == 1)
	var r0_in_a := XYunshangOrders.find_uid(sA, r0_uid)
	_check("ys.A_sell_r0", sA.lose_gear(r0_in_a, true) and XYunshangOrders.owned(sA).is_empty())
	_check("ys.A_save_reload_exact", XSave.save(1) and XSave.load_slot(1)
		and XState.current.item_count(XYunshangOrders.SILK) == 40
		and XState.current.item_count(XYunshangOrders.SHARD) == 250
		and XYunshang.stage(XState.current.actor(XYunshang.ACTOR)) == 1
		and XYunshangOrders.owned(XState.current).is_empty()
		and not FileAccess.file_exists(XYunshangOrders.path()))
	# T903 R1（P3-3）：做完多件、进阶并卖出后，已结清流水必须裁空，不能随存档无限变长
	var ysec_a: Dictionary = XState.current.flags.tianqi.yunshang
	_check("ys.p3_3_journal_pruned", (ysec_a.get("journal", []) as Array).is_empty() and int(ysec_a.get("seq", -1)) == 0,
		[ysec_a.get("journal", []).size(), ysec_a.get("seq", -1)])

	# 读备份档 B（槽 11）：仍是备份时的 85 天丝、300 碎片、0 阶、1 件 r0（不多出、不丢失、不扣天丝、不进阶）
	_check("ys.loadB_isolated", XSave.load_slot(bak))
	var sB := XState.current
	_check("ys.B_intact", sB.item_count(XYunshangOrders.SILK) == 85
		and sB.item_count(XYunshangOrders.SHARD) == 300
		and XYunshang.stage(sB.actor(XYunshang.ACTOR)) == 0
		and XYunshangOrders.owned(sB).size() == 1
		and not XYunshangOrders.find_uid(sB, r0_uid).is_empty()
		and not FileAccess.file_exists(XYunshangOrders.path()),
		[sB.item_count(XYunshangOrders.SILK), sB.item_count(XYunshangOrders.SHARD), XYunshang.stage(sB.actor(XYunshang.ACTOR)), XYunshangOrders.owned(sB).size()])

	# 1b. 直接复制存档文件（save_1.ksv -> save_2.ksv）：各自推进完全互不串
	_use_sub("ys_copy_file")
	sA = _new_tq(90302)
	_check("ys_cp.save1", XSave.save(1))
	_copy_save_file(1, 2)
	_check("ys_cp.load1", XSave.load_slot(1))
	sA = XState.current
	var cr := _craft_one(sA, "cpA")
	_check("ys_cp.A_done", XYunshang.is_robe(cr) and sA.item_count(XYunshangOrders.SILK) == 85 and XSave.save(1))
	_check("ys_cp.load2_clean", XSave.load_slot(2)
		and XState.current.item_count(XYunshangOrders.SILK) == 100
		and XYunshangOrders.owned(XState.current).is_empty()
		and XYunshangOrders.order(XState.current) == null
		and not FileAccess.file_exists(XYunshangOrders.path()))


func _affix_sig(v) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)))


func _test_yunshang_mid_claim_and_antidup() -> void:
	# 2. 领取中途读档、同一档读档重领不能多得、不重复扣天丝、战斗回合推进＋不朽天丝、外部账本损坏免疫
	_use_sub("ys_claim")
	var s := _new_tq(90303)
	_check("claim.submit", XYunshangOrders.submit(s) == "" and s.item_count(XYunshangOrders.SILK) == 85)
	var ord_id := str(XYunshangOrders.order(s).id)
	var uid := str(XYunshangOrders.order(s).spec._yunUid)
	var aff_str := _affix_sig(XYunshangOrders.order(s).spec.get("tianqi_affixes", []))

	# 走真实 end_turn / end_battle 推进订单进度并验证不朽战给天丝（不写外部账本）
	s.map_id = 162
	s.flags[XYunshangOrders.ORIGIN_FLAG] = 57
	var fake_logic := {"state": s, "turn": 1, "troop_id": 539, "actors": [s.actor(XYunshang.ACTOR)]}
	XYunshangOrders.start_battle()
	XYunshangOrders.end_turn(fake_logic)
	_check("claim.end_turn_progress", int(XYunshangOrders.order(s).progress) == 1)
	fake_logic.turn = 2
	XYunshangOrders.end_battle(fake_logic, 0)
	_check("claim.end_battle_progress_and_silk", int(XYunshangOrders.order(s).progress) == 2
		and s.item_count(XYunshangOrders.SILK) == 87
		and not FileAccess.file_exists(XYunshangOrders.path()),
		[XYunshangOrders.order(s).progress, s.item_count(XYunshangOrders.SILK)])

	# 推进到 5/10（领取中途）存档 → 再推到 10/10 领取 → 读回 5/10 存档（进度回到 5、天丝未重扣、无天衣）
	for i in range(3):
		XYunshangOrders.progress(s, "mid:%d" % i)
	_check("claim.mid_save", int(XYunshangOrders.order(s).progress) == 5 and XSave.save(1))
	for i in range(5):
		XYunshangOrders.progress(s, "fin:%d" % i)
	_check("claim.full_save_pre_claim", int(XYunshangOrders.order(s).progress) == 10 and XSave.save(2))
	_check("claim.first_ok", XYunshangOrders.claim(s) == "" and XYunshangOrders.owned(s).size() == 1
		and XYunshangOrders.order(s) == null)
	# 领完存档 → 读回领完档：再调 claim 失败，件数仍 1（不能多得）
	_check("claim.save_post_claim", XSave.save(3) and XSave.load_slot(3))
	s = XState.current
	_check("claim.post_reload_no_second_claim", XYunshangOrders.claim(s) != "" and XYunshangOrders.owned(s).size() == 1
		and s.item_count(XYunshangOrders.SILK) == 87)

	# 读回领取前 10/10 存档（槽 2）重新领取：只能领到 1 件（且词条一致），不能多得、不重扣天丝
	_check("claim.load_pre_claim_slot2", XSave.load_slot(2))
	s = XState.current
	_check("claim.pre_reload_has_0_robes", XYunshangOrders.owned(s).is_empty() and s.item_count(XYunshangOrders.SILK) == 87)
	_check("claim.reclaim_once_only", XYunshangOrders.claim(s) == "" and XYunshangOrders.owned(s).size() == 1
		and _affix_sig(XYunshangOrders.find_uid(s, uid).get("tianqi_affixes", [])) == aff_str
		and XYunshangOrders.claim(s) != "")

	# 异常注入防御：同一档里已有该订单已领记录／已有该天衣（含存进方桌仓库），即便订单字段残留也不重发多得
	XWarehouse.create(s, "<仓库:999>")
	_check("claim.deposit_wh", XWarehouse.deposit(s, "armor", XYunshangOrders.owned(s)[0]))
	XYunshangOrders.profile(s).order = {"id": ord_id, "spec": XGear.template("armor", 7920), "progress": 10, "roundTokens": []}
	XYunshangOrders.profile(s).order.spec._yunUid = uid
	_check("claim.guard_blocks_dup_even_in_wh", XYunshangOrders.claim(s) != ""
		and XYunshangOrders.owned(s).is_empty()
		and XYunshangOrders.order(s) == null)

	# 读回中途 5/10 存档（槽 1）：进度回到 5、天丝仍 87 未重扣、0 件天衣
	_check("claim.load_mid_slot1", XSave.load_slot(1)
		and int(XYunshangOrders.order(XState.current).progress) == 5
		and XState.current.item_count(XYunshangOrders.SILK) == 87
		and XYunshangOrders.owned(XState.current).is_empty())

	# 外部 yunshang_orders_v1 损坏时，启封完全不受影响
	var bad_f := FileAccess.open(XYunshangOrders.path(), FileAccess.WRITE)
	bad_f.store_string("corrupt-ledger")
	bad_f.close()
	XYunshangOrders.reload()
	_check("claim.corrupt_ext_ignored", XSave.load_slot(2) and XYunshangOrders.storage_error == ""
		and XYunshangOrders.claim(XState.current) == "" and XYunshangOrders.owned(XState.current).size() == 1)


func _test_yunshang_r1_determinism_and_star_claim() -> void:
	# T903 R1（P2-1）：读档重开订单，出哪件天衣、_yunUid、词条全由本档种子＋订单序号决定，不能读档挑件／挑词条；换下一单才变
	_use_sub("ys_p2_1_det")
	var s := _new_tq(90321)
	s.actor(XYunshang.ACTOR).change_level_mv(95)
	s.actor_advance[XYunshang.ACTOR] = 2
	XYunshang.sync(s.actor(XYunshang.ACTOR))
	_check("p2_1.pool_multi", XYunshangOrders.pool(s.actor(XYunshang.ACTOR)).size() >= 5)
	_check("p2_1.save_pre", XSave.save(1))
	_check("p2_1.submit_first", XYunshangOrders.submit(s) == "")
	var spec0: Dictionary = XYunshangOrders.order(s).spec
	var base0 := int(spec0.base)
	var uid0 := str(spec0._yunUid)
	var aff0 := _affix_sig(spec0.get("tianqi_affixes", []))
	var all_same := true
	for attempt in range(5):
		if not XSave.load_slot(1):
			all_same = false
			break
		var sr := XState.current
		# 故意先消耗几次世界随机，仍不能改变本次开工结果
		for _n in range(attempt + 1):
			XGear.roll(sr)
		if XYunshangOrders.submit(sr) != "":
			all_same = false
			break
		var sp: Dictionary = XYunshangOrders.order(sr).spec
		if int(sp.base) != base0 or str(sp._yunUid) != uid0 or _affix_sig(sp.get("tianqi_affixes", [])) != aff0:
			all_same = false
			break
	_check("p2_1.reload_submit_identical_5x", all_same, [base0, uid0])
	# 完成并领完第 0 单，再开第 1 单：订单序号递增，UID 与词条随新单变化
	s = XState.current
	for i in range(XYunshangOrders.PROGRESS):
		XYunshangOrders.progress(s, "p21:%d" % i)
	_check("p2_1.claim0", XYunshangOrders.claim(s) == "" and XYunshangOrders.owned(s).size() == 1)
	_check("p2_1.submit_next", XYunshangOrders.submit(s) == "")
	var sp1: Dictionary = XYunshangOrders.order(s).spec
	_check("p2_1.next_order_changes", str(sp1._yunUid) != uid0
		and _affix_sig(sp1.get("tianqi_affixes", [])) != aff0
		and int(s.flags.tianqi.yunshang.get("orderSeq", 0)) == 2,
		[uid0, str(sp1._yunUid), s.flags.tianqi.yunshang.get("orderSeq", 0)])

	# T903 R1（P3-1）：备份档＋星级仓库不能吞掉乙档自己的订单（宁可多不可丢）
	var sub_dir := _use_sub("ys_p3_1_star")
	XStarWarehouse.path_override = sub_dir.path_join("star_warehouse.json")
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	var sA := _new_tq(90322)
	_check("p3_1.submitA", XYunshangOrders.submit(sA) == "")
	for i in range(XYunshangOrders.PROGRESS):
		XYunshangOrders.progress(sA, "p31:%d" % i)
	_check("p3_1.save_and_backup", XSave.save(1))
	var bak := XSave.backup()
	# 甲领单并把天衣存进星级仓库
	_check("p3_1.A_claim_and_deposit", XYunshangOrders.claim(sA) == ""
		and XYunshangOrders.owned(sA).size() == 1
		and XStarWarehouse.deposit_gear(sA, XYunshangOrders.owned(sA)[0]) == "")
	# 乙读备份档：先从星级仓库取出甲那件，再领自己已经做好的订单 → 换新 UID 照常发，不吞单，得到 2 件且 UID 独立
	_check("p3_1.loadB", XSave.load_slot(bak))
	var sB := XState.current
	var star_list := XStarWarehouse.withdrawable_gear()
	_check("p3_1.B_withdraw_star", star_list.size() == 1 and XStarWarehouse.withdraw_gear(sB, star_list[0]))
	var err_b := XYunshangOrders.claim(sB)
	var robes_b := XYunshangOrders.owned(sB)
	_check("p3_1.B_claim_not_swallowed", err_b == "" and robes_b.size() == 2
		and XYunshangOrders.order(sB) == null
		and str(robes_b[0]._yunUid) != str(robes_b[1]._yunUid),
		[err_b, robes_b.size(), robes_b.map(func(e): return str(e.get("_yunUid", "")))])
	XStarWarehouse.path_override = ""
	XStarWarehouse._loaded_path = "<unloaded>"


func _test_yunshang_xiyou_control_and_rollback() -> void:
	# 西游对照：仍走 yunshang_orders_v1，备份档按原版共用同一账本
	_use_sub("ys_xiyou_ctrl")
	var xy := _new_xiyou()
	XYunshangOrders.profile(xy)
	_check("xy_ys.ledger_created", FileAccess.file_exists(XYunshangOrders.path()) and xy.flags.has(XYunshangOrders.PROFILE_FLAG))
	_check("xy_ys.save", XSave.save(1))
	var bak := XSave.backup()
	_check("xy_ys.load1", XSave.load_slot(1))
	var r := _craft_one(XState.current, "xy1")
	_check("xy_ys.crafted", XYunshang.is_robe(r) and XSave.save(1))
	_check("xy_ys.bak_replays", XSave.load_slot(bak) and XYunshangOrders.owned(XState.current).size() == 1
		and XState.current.item_count(XYunshangOrders.SILK) == 85)

	# 回退开关 XYunshangOrders.TIANQI_LOCAL = false：启封退回走外部账本
	_use_sub("ys_rollback")
	XYunshangOrders.TIANQI_LOCAL = false
	var tq := _new_tq(90304)
	XYunshangOrders.profile(tq)
	_check("ys_rb.writes_external", FileAccess.file_exists(XYunshangOrders.path()) and tq.flags.has(XYunshangOrders.PROFILE_FLAG))
	XYunshangOrders.TIANQI_LOCAL = true


func _test_global_vars_split() -> void:
	_use_sub("gv_split")
	_check("gv.paths_distinct", XGlobalVars.path(false).ends_with("global.ksv")
		and XGlobalVars.path(true).ends_with("global_tianqi.ksv")
		and XGlobalVars.path(false) != XGlobalVars.path(true),
		[XGlobalVars.path(false), XGlobalVars.path(true)])

	# 1. 西游写入全部 5 项（899/900/1476/1000/开关 2281）→ 只写 global.ksv，不建 global_tianqi.ksv
	var xy1 := _new_xiyou()
	xy1.set_variable(899, 1)
	xy1.set_variable(900, 1)
	xy1.set_variable(1476, 1)
	xy1.set_variable(1000, 3)
	xy1.set_switch(2281, true)
	_check("gv.xy_writes_only_global", FileAccess.file_exists(XGlobalVars.path(false))
		and not FileAccess.file_exists(XGlobalVars.path(true)))

	# 新开启封档（走真实 XTianqi.start_new_game → new_game_blank(true)）：5 项全为 0/false，不被西游带入
	var tq1 := _new_tq(90310)
	_check("gv.tq_new_isolated_from_xy", not tq1.variables.has(899) and not tq1.variables.has(900)
		and not tq1.variables.has(1476) and not tq1.variables.has(1000) and not tq1.switch(2281),
		[tq1.variable(899), tq1.variable(900), tq1.variable(1476), tq1.variable(1000), tq1.switch(2281)])
	# 启封存读档也不被西游带入
	_check("gv.tq_save_load_isolated", XSave.save(1) and XSave.load_slot(1)
		and XState.current.variable(900) == 0 and XState.current.variable(899) == 0
		and XState.current.variable(1476) == 0 and XState.current.variable(1000) == 0
		and not XState.current.switch(2281))

	# 2. 启封写入全部 5 项（不同值）→ 写进 global_tianqi.ksv，不污染西游 global.ksv
	tq1 = XState.current
	tq1.set_variable(899, 2)
	tq1.set_variable(900, 5)
	tq1.set_variable(1476, 7)
	tq1.set_variable(1000, 9)
	tq1.set_switch(2281, false)
	_check("gv.tq_writes_own_file", FileAccess.file_exists(XGlobalVars.path(true)))

	# 启封内部新档共用启封的 5 项（含重启清缓存后从 global_tianqi.ksv 读回）
	var tq2 := _new_tq(90311)
	_check("gv.tq_shares_within_tq", tq2.variable(899) == 2 and tq2.variable(900) == 5
		and tq2.variable(1476) == 7 and tq2.variable(1000) == 9
		and tq2.switches.has(2281) and not tq2.switch(2281),
		[tq2.variable(899), tq2.variable(900), tq2.variable(1476), tq2.variable(1000), tq2.switches.get(2281)])
	XGlobalVars.reset_cache()
	var tq3 := _new_tq(90312)
	_check("gv.tq_persists_after_restart", tq3.variable(899) == 2 and tq3.variable(900) == 5
		and tq3.variable(1476) == 7 and tq3.variable(1000) == 9
		and tq3.switches.has(2281) and not tq3.switch(2281))

	# 西游新档与读档仍完全读西游那份（1/1/1/3/true），不被启封污染
	var xy2 := _new_xiyou()
	_check("gv.xy_unaffected_by_tq", xy2.variable(899) == 1 and xy2.variable(900) == 1
		and xy2.variable(1476) == 1 and xy2.variable(1000) == 3 and xy2.switch(2281))
	_check("gv.xy_save_load_unaffected", XSave.save(2) and XSave.load_slot(2)
		and XState.current.variable(900) == 1 and XState.current.variable(1000) == 3 and XState.current.switch(2281))

	# 3. 核对启封开局指令对 v14 与 switch 2302 的口径（900 可拿、899 拿不到）
	var open_cmds := XTianqi.opening_commands(3, "jianxian", [1, 2, 3, 4, 5])
	var sets_v14 := open_cmds.any(func(c): return int(c.get("code", 0)) == 122 and int(c.parameters[0]) == 14 and int(c.parameters[4]) == 1)
	var sets_sw2302 := open_cmds.any(func(c): return int(c.get("code", 0)) == 121 and int(c.parameters[0]) <= 2302 and int(c.parameters[1]) >= 2302)
	_check("gv.tq_opening_v14_and_no_2302", sets_v14 and not sets_sw2302, [sets_v14, sets_sw2302])

	# 4. 回退开关 XGlobalVars.SPLIT_TIANQI = false：退回共用 global.ksv
	XGlobalVars.SPLIT_TIANQI = false
	XGlobalVars.reset_cache()
	var tq_off := _new_tq(90313)
	_check("gv.rollback_shares_global", tq_off.variable(900) == 1 and tq_off.variable(1000) == 3 and tq_off.switch(2281),
		[tq_off.variable(900), tq_off.variable(1000), tq_off.switch(2281), XGlobalVars.stored(false)])
	XGlobalVars.SPLIT_TIANQI = true
	XGlobalVars.reset_cache()


func _run() -> void:
	_root = OS.get_cache_dir().path_join("test_t903_run_%d" % OS.get_process_id())  # 不写死 Mac 的 /private/tmp：云端 Linux 建不了
	_test_yunshang_backup_and_copy()
	_test_yunshang_mid_claim_and_antidup()
	_test_yunshang_r1_determinism_and_star_claim()
	_test_yunshang_xiyou_control_and_rollback()
	_test_global_vars_split()
	for sub in DirAccess.get_directories_at(_root):
		_clean_dir(_root.path_join(sub))
		DirAccess.remove_absolute(_root.path_join(sub))
	DirAccess.remove_absolute(_root)
	XYunshangOrders.TIANQI_LOCAL = true
	XYunshangOrders.path_override = ""
	XYunshangOrders.reload()
	XGlobalVars.SPLIT_TIANQI = true
	XGlobalVars.path_override = ""
	XGlobalVars.tianqi_path_override = ""
	XGlobalVars.reset_cache()
	XSave.dir_override = ""
	XConfig.path_override = ""
	XConfig._loaded_path = "<unloaded>"
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
