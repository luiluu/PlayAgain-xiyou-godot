extends Node
## 【小A·T901】启封（天启篇）「头顶」纯本档化（不走外部账本 crown_progress_v1）＋星级仓库跨篇章隔离与启封跨档归 0 专项。
## 覆盖：
## 1. 启封新开两档、游戏内备份（已有头顶／仅有云裳编号／无编号）、直接复制存档文件：全流程不读写 crown_progress_v1，绝不串件／串层／删件／减半；
##    外部账本损坏或缺失不影响启封档。
## 2. 西游档对照用例：西游档行为零变化（仍走 crown_progress_v1，备份档串档根因如旧）。
## 3. 确定性掉落随机流：遭遇序号与掉落序号写进本档 flags.tianqi.crown；同档读档重打同一场结果一致；
##    连续 20,000 场独立抽样验证相邻场次不重复且 3% 掉率落在合理统计区间；启封没有保底（33 场保底只给西游档，D302）：33 场以上不中也不必出、计数不涨。
## 4. 证道一命规则不变（限格、禁备份、禁导入）。
## 5. 星级仓库方案 1：西游↔启封头顶互相隔离（留在仓库、给游戏文字提示不含禁词、原件不丢不改）；
##    启封本档存取保层数、跨档取出归 0 且正常涨层减半；取出未存档读旧档（O-222）与取出未存档存回仓库（undo）均不丢不复制不洗原件层数；写盘失败回滚。
## 6. 回退开关 XDemonCrown.TIANQI_LOCAL = false 完整退回旧行为。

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
	XDemonCrown.path_override = ""
	XDemonCrown.TIANQI_LOCAL = true
	XDemonCrown.tq_roll_override = -1.0
	XDemonCrown.forget_ledger()
	XDemonCrown.storage_error = ""
	XDemonCrown.error = ""
	XDemonCrown.battle = null
	XYunshangOrders.path_override = ""
	XYunshangOrders.reload()
	XYunshangOrders.storage_error = ""
	XYunshangOrders.error = ""
	XStarWarehouse.path_override = ""
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse.o_withdraw_txn = true
	XStarWarehouse.seal_failed = false
	XStarWarehouse.last_error = ""
	return d


func _map_of_floor(f: int) -> int:
	for i in range(1, 1000):
		var info := XDB.rec("MapInfos", i)
		if info.is_empty() or str(info.get("name", "")).begins_with("深渊"):
			continue
		if XDungeon.map_floor(i) == f:
			return i
	return 4


func _new_tq(seed_val := -1, difficulty := "jianxian") -> XState:
	XTianqi.JOIN_GIFTS = false
	var s := Kit.new_game(difficulty, "war", seed_val)
	s.set_variable(20, 34)
	s.map_id = _map_of_floor(31)
	for a in s.battle_members():
		a._lv = 60
		a.refresh_passive()
		a.recover_all()
	return s


func _new_xiyou() -> XState:
	var s := XState.new_game(2, 1, [8, 9, 10])
	XState.current = s
	s.battle_slots = [1, 8, 9, 10, 0]
	s.map_id = 4
	for id in [1, 8, 9, 10]:
		var a := s.actor(id)
		a._lv = 60
		a.refresh_passive()
		a.recover_all()
	return s


func _grant_crown(s: XState) -> Dictionary:
	s.gain_gear("armor", XDemonCrown.ARMOR, 1)
	return s.gear.filter(XDemonCrown.is_gear).back()


func _equip(s: XState, a: XActor, it) -> void:
	var slot := a.equip_slots().find(17)
	if not XEquipment.change(s, a, slot, it):
		a.equips[slot] = it
		if it != null:
			s.gear.erase(it)
	a.refresh_passive()
	a.param_mark_dirty()


func _win_hi(s: XState, n := 1) -> void:
	s.map_id = _map_of_floor(31)
	for i in n:
		XDemonCrown.begin(s, 3, func(): return 0.9)
		XDemonCrown.finish(s, 0)


func _fight_abyss_162(s: XState, result := 0, roll := 0.9, troop := 539) -> void:
	s.map_id = 162
	s.flags[XYunshangOrders.ORIGIN_FLAG] = 57
	XDemonCrown.begin(s, troop, func(): return roll)
	XDemonCrown.finish(s, result)


func _copy_save_file(from_slot: int, to_slot: int) -> void:
	var bytes := FileAccess.get_file_as_bytes(XSave.path(from_slot))
	var f := FileAccess.open(XSave.path(to_slot), FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _crown_trait(it: Dictionary) -> float:
	for t in (it.get("traits", []) as Array):
		if bool(t.get("_codexCrown", false)):
			return float(t.value)
	return -1.0


func _test_tq_isolation_and_no_ledger() -> void:
	# 1a. 新开两档：无外部账本，各自独立
	_use_sub("tq_fresh")
	var sA := _new_tq(1001)
	var c1 := _grant_crown(sA)
	_equip(sA, sA.battle_members()[0], c1)
	_win_hi(sA, 5)
	_check("fresh.no_ledger_A", not FileAccess.file_exists(XDemonCrown.path()) and XDemonCrown.record(sA) == null)
	_check("fresh.saveA", XSave.save(1))
	var sB := _new_tq(1002)
	XDemonCrown.tq_roll_override = 0.5
	_fight_abyss_162(sB, 0)
	_check("fresh.B_empty_no_ledger", XDemonCrown.owned(sB).is_empty() and not FileAccess.file_exists(XDemonCrown.path()))

	# 1b. 备份前已有头顶（游戏内 XSave.backup）→ A 新增／涨层／卖出／倒下均不串 B，B 也不卡 seq
	_use_sub("tq_bak_crown")
	XDemonCrown.tq_roll_override = 0.5
	sA = _new_tq(1003)
	c1 = _grant_crown(sA)
	_equip(sA, sA.battle_members()[0], c1)
	_win_hi(sA, 2)
	var b_at_bak := XDemonCrown.bonus(XDemonCrown.gear(sA.battle_members()[0]))
	_check("bak_crown.save_bak", XSave.save(1))
	var bak := XSave.backup()
	_check("bak_crown.bak_slot", bak >= XSave.BACKUP_FIRST)
	# A 再拿 2 件、原件再赢 5 场（总 7 场）、卖掉新增件、原件倒下
	_check("bak_crown.reloadA", XSave.load_slot(1))
	sA = XState.current
	var c2 := _grant_crown(sA)
	_grant_crown(sA)
	_win_hi(sA, 5)
	var bA_grown := XDemonCrown.bonus(XDemonCrown.gear(sA.battle_members()[0]))
	_check("bak_crown.A_grew", bA_grown > 6.9 and XDemonCrown.owned(sA).size() == 3)
	_check("bak_crown.A_sell_c2", sA.lose_gear(c2, true) and XDemonCrown.owned(sA).size() == 2)
	sA.battle_members()[0].add_state(1)
	var bA_dead := XDemonCrown.bonus(XDemonCrown.gear(sA.battle_members()[0]))
	_check("bak_crown.A_halved", absf(bA_dead - bA_grown * 0.5) < 1e-4)
	_check("bak_crown.A_save", XSave.save(1))
	# 读 B（槽 11）：仍是备份时的 1 件和 b_at_bak 层，且立刻能涨层不卡 seq
	_check("bak_crown.loadB", XSave.load_slot(bak))
	sB = XState.current
	var gB := XDemonCrown.gear(sB.battle_members()[0])
	_check("bak_crown.B_isolated", XDemonCrown.owned(sB).size() == 1 and absf(XDemonCrown.bonus(gB) - b_at_bak) < 1e-4
		and not FileAccess.file_exists(XDemonCrown.path()), [XDemonCrown.owned(sB).size(), XDemonCrown.bonus(gB), b_at_bak])
	_win_hi(sB, 1)
	_check("bak_crown.B_grows_immediately", absf(XDemonCrown.bonus(XDemonCrown.gear(sB.battle_members()[0])) - XDemonCrown.next(b_at_bak)) < 1e-4)

	# 1c. 备份前仅有 _yunProfile → A 得 3 件涨层后，B 打合格深渊＋存档＋读档仍 0 件，不爆不串
	_use_sub("tq_bak_yun")
	XDemonCrown.tq_roll_override = 0.5
	sA = _new_tq(1004)
	XYunshangOrders.profile(sA)
	_check("bak_yun.save", XSave.save(1))
	bak = XSave.backup()
	_check("bak_yun.reloadA", XSave.load_slot(1))
	sA = XState.current
	var cy1 := _grant_crown(sA)
	_grant_crown(sA)
	_grant_crown(sA)
	_equip(sA, sA.battle_members()[0], cy1)
	_win_hi(sA, 6)
	_check("bak_yun.saveA", XSave.save(1))
	_check("bak_yun.loadB", XSave.load_slot(bak))
	sB = XState.current
	_fight_abyss_162(sB, 0)
	_check("bak_yun.B_no_burst_after_abyss", XDemonCrown.owned(sB).is_empty())
	_check("bak_yun.B_no_burst_after_save_load", XSave.save(bak) and XSave.load_slot(bak) and XDemonCrown.owned(XState.current).is_empty()
		and not FileAccess.file_exists(XDemonCrown.path()))

	# 1d. 直接复制存档文件（save_1.ksv -> save_2.ksv）：A 得件涨层卖出倒下，B 打深渊＋存读档完全不串
	_use_sub("tq_copy_file")
	XDemonCrown.tq_roll_override = 0.5
	sA = _new_tq(1005)
	_check("copy_file.save1", XSave.save(1))
	_copy_save_file(1, 2)
	_check("copy_file.load1", XSave.load_slot(1))
	sA = XState.current
	var cf1 := _grant_crown(sA)
	var cf2 := _grant_crown(sA)
	_equip(sA, sA.battle_members()[0], cf1)
	_win_hi(sA, 5)
	sA.lose_gear(cf2, true)
	sA.battle_members()[0].add_state(1)
	_check("copy_file.save1_after", XSave.save(1))
	_check("copy_file.load2", XSave.load_slot(2))
	sB = XState.current
	_fight_abyss_162(sB, 0)
	_check("copy_file.B_isolated", XDemonCrown.owned(sB).is_empty()
		and XSave.save(2) and XSave.load_slot(2) and XDemonCrown.owned(XState.current).is_empty()
		and not FileAccess.file_exists(XDemonCrown.path()))

	# 1e. 外部账本文件损坏时，启封档完全不受影响（不报 storage_error、特性倍率照常生效）
	_use_sub("tq_corrupt_external")
	var bad_f := FileAccess.open(XDemonCrown.path(), FileAccess.WRITE)
	bad_f.store_string("not-valid-ledger")
	bad_f.close()
	XDemonCrown.forget_ledger()
	sA = _new_tq(1006)
	var cc := _grant_crown(sA)
	_equip(sA, sA.battle_members()[0], cc)
	_win_hi(sA, 4)
	var bc := XDemonCrown.bonus(XDemonCrown.gear(sA.battle_members()[0]))
	_check("corrupt_ext.grew_and_saved", bc > 3.9 and XSave.save(1) and XSave.load_slot(1))
	var g_after := XDemonCrown.gear(XState.current.battle_members()[0])
	_check("corrupt_ext.no_error_full_rate", XDemonCrown.storage_error == ""
		and absf(_crown_trait(g_after) - (1.0 + XTianqiGear.crown_bonus(bc) / 100.0)) < 1e-5,
		[XDemonCrown.storage_error, _crown_trait(g_after), bc])


func _test_xiyou_control() -> void:
	# 西游档对照：仍走外部账本 crown_progress_v1，行为零变化
	_use_sub("xiyou_ctrl")
	var sA := _new_xiyou()
	XYunshangOrders.profile(sA)
	_check("xy_ctrl.save", XSave.save(1))
	var bak := XSave.backup()
	_check("xy_ctrl.loadA", XSave.load_slot(1))
	sA = XState.current
	var c1 := _grant_crown(sA)
	_grant_crown(sA)
	_equip(sA, sA.actor(1), c1)
	for i in 3:
		XDemonCrown.begin(sA, 3, func(): return 0.9)
		XDemonCrown.finish(sA, 0)
	_check("xy_ctrl.ledger_created", FileAccess.file_exists(XDemonCrown.path()))
	_check("xy_ctrl.saveA", XSave.save(1))
	_check("xy_ctrl.loadB_abyss", XSave.load_slot(bak))
	var sB := XState.current
	_fight_abyss_162(sB, 0, 0.9)
	_check("xy_ctrl.xiyou_unchanged_shared", XDemonCrown.owned(sB).size() == 2, XDemonCrown.owned(sB).size())


func _test_drop_rng_and_pity() -> void:
	_use_sub("tq_rng_pity")
	XDemonCrown.tq_roll_override = -1.0
	var s := _new_tq(20261224)
	s.map_id = 162
	s.flags[XYunshangOrders.ORIGIN_FLAG] = 57
	_check("rng.no_pity", XDemonCrown.PITY and not XDemonCrown.pity_on(s) and XDemonCrown.pity_of(s) == 0)  # 33 场保底只给西游档（D302）

	# 1. 同档读档重打同一场 Map162 合格深渊：掷点与掉落结果逐比特一致
	_check("rng.save_pre", XSave.save(1))
	var r_a := XDemonCrown.tq_drop_roll(s, 0, 539)
	_fight_abyss_162(s, 0)
	var cnt_a := XDemonCrown.owned(s).size()
	var pity_a := XDemonCrown.pity_of(s)
	var seq_a := int(s.flags.get(XDemonCrown.SEQ_FLAG, 0))
	_check("rng.reload_pre", XSave.load_slot(1))
	s = XState.current
	s.map_id = 162
	s.flags[XYunshangOrders.ORIGIN_FLAG] = 57
	var r_b := XDemonCrown.tq_drop_roll(s, 0, 539)
	_fight_abyss_162(s, 0)
	_check("rng.same_on_reload", absf(r_a - r_b) < 1e-12 and XDemonCrown.owned(s).size() == cnt_a
		and XDemonCrown.pity_of(s) == pity_a and int(s.flags.get(XDemonCrown.SEQ_FLAG, 0)) == seq_a,
		[r_a, r_b, cnt_a, XDemonCrown.owned(s).size(), pity_a, XDemonCrown.pity_of(s)])

	# 1b. P2-4：换敌群（539/540/541/542）不影响掷点，同档读档遇到不同深渊敌群结果完全一致
	var rolls_4 := [539, 540, 541, 542].map(func(tr): return XDemonCrown.tq_drop_roll(s, 0, tr))
	_check("p2_4.roll_independent_of_troop",
		absf(rolls_4[0] - rolls_4[1]) < 1e-12 and absf(rolls_4[0] - rolls_4[2]) < 1e-12 and absf(rolls_4[0] - rolls_4[3]) < 1e-12,
		rolls_4)
	_check("p2_4.reload_diff_troop_same_result", XSave.load_slot(1))
	s = XState.current
	_fight_abyss_162(s, 0, 0.9, 542)
	_check("p2_4.troop_542_matches_539", XDemonCrown.owned(s).size() == cnt_a and XDemonCrown.pity_of(s) == pity_a,
		[XDemonCrown.owned(s).size(), cnt_a, XDemonCrown.pity_of(s), pity_a])

	# 2. 连续 20,000 场独立抽样：验证相邻场次不重复、均值接近 0.5、3% 掉率在合理统计区间
	const N := 20000
	var hits := 0
	var same_adj := 0
	var sum := 0.0
	var prev := -1.0
	for i in N:
		var v := XDemonCrown.tq_drop_roll(s, i, 539)
		sum += v
		if v < XDemonCrown.DROP_RATE:
			hits += 1
		if i > 0 and absf(v - prev) < 1e-12:
			same_adj += 1
		prev = v
	var mean := sum / float(N)
	var rate := float(hits) / float(N)
	print("T901_DROP_RATE_SAMPLE n=%d hits=%d rate=%.4f%% mean=%.5f same_adj=%d" % [N, hits, rate * 100.0, mean, same_adj])
	_check("rng.20k_no_adjacent_repeats", same_adj == 0, same_adj)
	_check("rng.20k_mean_uniform", mean > 0.48 and mean < 0.52, mean)
	_check("rng.20k_rate_3pct", rate >= 0.025 and rate <= 0.035, [hits, rate])

	# 3. 启封没有保底，与 P2-2（掉落序号只在打赢合格深渊时＋1；逃跑／战败／普通战斗／读档均不变，再打同一场结果一致）
	_use_sub("tq_pity33")
	s = _new_tq(20261225)
	XDemonCrown.tq_roll_override = -1.0
	# P2-2：先保存，直接打一场看掷点；读档后先逃跑、再战败、再打 3 场普通高层战，drop_seq 与 pity 均不变，再打同一场 Map162 掷点一字不差
	_check("p2_2.save_pre", XSave.save(2))
	var r_direct := XDemonCrown.tq_drop_roll(s, int(s.flags.tianqi.get("crown", {}).get("drop_seq", 0)), 539)
	_check("p2_2.reload_pre", XSave.load_slot(2))
	s = XState.current
	var c_tmp := _grant_crown(s)
	_equip(s, s.battle_members()[0], c_tmp)
	_fight_abyss_162(s, 2)  # 逃跑
	_fight_abyss_162(s, 1)  # 战败
	_win_hi(s, 3)           # 穿头顶打 3 场普通高层战（推动了通用 seq，但不得推动 drop_seq 或 pity）
	var drop_seq_after_noise := int(s.flags.tianqi.get("crown", {}).get("drop_seq", 0))
	var r_after_noise := XDemonCrown.tq_drop_roll(s, drop_seq_after_noise, 539)
	_check("p2_2.noise_keeps_drop_seq_pity_and_roll",
		drop_seq_after_noise == 0 and XDemonCrown.pity_of(s) == 0
		and int(s.flags.get(XDemonCrown.SEQ_FLAG, 0)) == 5
		and absf(r_after_noise - r_direct) < 1e-12,
		[drop_seq_after_noise, XDemonCrown.pity_of(s), s.flags.get(XDemonCrown.SEQ_FLAG), r_direct, r_after_noise])
	# 清理掉测试穿戴件，继续验证 33 场以上不中也不必出
	_equip(s, s.battle_members()[0], null)
	s.lose_gear(c_tmp, true)
	XDemonCrown.tq_roll_override = 0.5  # 永不自然中
	for i in 32:
		_fight_abyss_162(s, 0)
	_check("no_pity.32_no_drop", XDemonCrown.owned(s).size() == 0 and XDemonCrown.pity_of(s) == 0
		and not s.flags.tianqi.crown.has("pity") and int(s.flags.tianqi.crown.drop_seq) == 32,
		[XDemonCrown.owned(s).size(), XDemonCrown.pity_of(s), s.flags.tianqi.get("crown")])
	# 逃跑／败北／非合格地图不推 drop_seq
	_fight_abyss_162(s, 2)
	_fight_abyss_162(s, 1)
	_win_hi(s, 2)
	_check("no_pity.non_eligible_unchanged", XDemonCrown.pity_of(s) == 0
		and int(s.flags.tianqi.crown.drop_seq) == 32 and XDemonCrown.owned(s).size() == 0)
	# 存读档后 drop_seq 保留、计数仍是 0
	_check("no_pity.save_reload", XSave.save(1) and XSave.load_slot(1) and XDemonCrown.pity_of(XState.current) == 0
		and int(XState.current.flags.tianqi.crown.drop_seq) == 32)
	s = XState.current
	# 第 33 场合格胜仗不中：不必出，计数不涨
	_fight_abyss_162(s, 0)
	_check("no_pity.33rd_not_guaranteed", XDemonCrown.owned(s).size() == 0 and XDemonCrown.pity_of(s) == 0
		and not FileAccess.file_exists(XDemonCrown.path()), [XDemonCrown.owned(s).size(), XDemonCrown.pity_of(s)])
	# 再连打 40 场不中（累计 73 场，过两轮 33）：还是一件不出、计数不涨；随后自然中只得 1 件
	for i in 40:
		_fight_abyss_162(s, 0)
	_check("no_pity.73_no_drop", XDemonCrown.owned(s).size() == 0 and XDemonCrown.pity_of(s) == 0 and int(s.flags.tianqi.crown.drop_seq) == 73,
		[XDemonCrown.owned(s).size(), XDemonCrown.pity_of(s), s.flags.tianqi.get("crown")])
	XDemonCrown.tq_roll_override = 0.01
	_fight_abyss_162(s, 0)
	_check("no_pity.natural_drop", XDemonCrown.owned(s).size() == 1 and XDemonCrown.pity_of(s) == 0)
	XDemonCrown.tq_roll_override = -1.0


func _test_zhengdao_unchanged() -> void:
	_use_sub("tq_zhengdao")
	var zd := _new_tq(3001, "zhengdao")
	zd.set_switch(161, true)  # 绑定槽 1
	_check("zd.save_blocked_other", XTianqiZhengdaoWipe.save_blocked(zd, 2) and not XTianqiZhengdaoWipe.save_blocked(zd, 1))
	_check("zd.backup_blocked", XTianqiZhengdaoWipe.backup_blocked(zd))
	_check("zd.save_slot1_ok", XSave.save(1) and not XSave.save(2))
	_check("zd.import_blocked", XTianqiZhengdaoWipe.import_blocked(zd.to_dict()))


func _test_star_warehouse_scheme1() -> void:
	_use_sub("tq_star_wh")
	# 提示文字不含「西游档」「启封」「天启」「篇章」（P3-1 定稿）
	var msg := XDemonCrown.STAR_MODE_BLOCK_TEXT
	_check("star.msg_clean", msg == "这件\"头顶\"与当前存档不相容，暂留仓库"
		and not msg.contains("西游") and not msg.contains("启封") and not msg.contains("天启") and not msg.contains("篇章"), msg)

	# 1. 西游 10 层头顶存仓库 → 启封看得到但取不出且有提示，原件留仓库不变；西游自己照旧取回保 10 层
	var xy := _new_xiyou()
	var c_xy := _grant_crown(xy)
	_equip(xy, xy.actor(1), c_xy)
	for i in 10:
		XDemonCrown.begin(xy, 3, func(): return 0.9)
		XDemonCrown.finish(xy, 0)
	var xy_b := XDemonCrown.bonus(XDemonCrown.gear(xy.actor(1)))
	var xy_uid := str(XDemonCrown.gear(xy.actor(1)).get(XDemonCrown.UID, ""))
	_equip(xy, xy.actor(1), null)
	_check("star.xy_dep", XStarWarehouse.deposit_gear(xy, c_xy) == "" and XSave.save(1))

	var tqA := _new_tq(4001)
	_check("star.tq_sees_xy_in_list", XStarWarehouse.withdrawable_gear().size() == 1)
	_check("star.tq_blocked_xy", not XStarWarehouse.withdraw_gear(tqA, XStarWarehouse.gear()[0])
		and XStarWarehouse.last_error == XDemonCrown.STAR_MODE_BLOCK_TEXT
		and XStarWarehouse.gear().size() == 1
		and absf(XDemonCrown.bonus(XStarWarehouse.gear()[0]) - xy_b) < 1e-4
		and str(XStarWarehouse.gear()[0].get(XDemonCrown.UID, "")) == xy_uid)

	# 西游取回自己的原件并存档，层数和 UID 毫发无损，仓库清空
	_check("star.xy_reload_reclaim", XSave.load_slot(1) and XStarWarehouse.withdraw_gear(XState.current, XStarWarehouse.gear()[0]))
	var back_xy: Dictionary = XState.current.gear.filter(XDemonCrown.is_gear).back()
	_check("star.xy_reclaimed_intact", absf(XDemonCrown.bonus(back_xy) - xy_b) < 1e-4 and str(back_xy.get(XDemonCrown.UID, "")) == xy_uid and XSave.save(1))

	# 2. 启封 A 刷 5 层存仓库 → 西游看得到但取不出且有提示，原件留仓库不变
	XState.current = tqA
	var c_tqA := _grant_crown(tqA)
	_equip(tqA, tqA.battle_members()[0], c_tqA)
	_win_hi(tqA, 5)
	var tqA_b := XDemonCrown.bonus(XDemonCrown.gear(tqA.battle_members()[0]))
	var tqA_uid := str(XDemonCrown.gear(tqA.battle_members()[0]).get(XDemonCrown.UID, ""))
	_equip(tqA, tqA.battle_members()[0], null)
	_check("star.tqA_dep", XStarWarehouse.deposit_gear(tqA, c_tqA) == "" and XSave.save(2))
	_check("star.tqA_tagged", bool(XStarWarehouse.gear()[0].get(XDemonCrown.TQ_STAR_TQ_KEY, false))
		and str(XStarWarehouse.gear()[0].get(XDemonCrown.TQ_STAR_SRC_KEY, "")) == str(int(tqA.orb_seed)))

	_check("star.xy_sees_tq_in_list", XSave.load_slot(1) and XStarWarehouse.withdrawable_gear().size() == 1)
	_check("star.xy_blocked_tq", not XStarWarehouse.withdraw_gear(XState.current, XStarWarehouse.gear()[0])
		and XStarWarehouse.last_error == XDemonCrown.STAR_MODE_BLOCK_TEXT
		and XStarWarehouse.gear().size() == 1
		and absf(XDemonCrown.bonus(XStarWarehouse.gear()[0]) - tqA_b) < 1e-4)

	# 3. 启封 A 本档取回：保留原层数与 UID，继续涨层
	_check("star.tqA_same_wd", XSave.load_slot(2) and XStarWarehouse.withdraw_gear(XState.current, XStarWarehouse.gear()[0]))
	tqA = XState.current
	var backA: Dictionary = tqA.gear.filter(XDemonCrown.is_gear).back()
	_check("star.tqA_keeps_bonus_uid", absf(XDemonCrown.bonus(backA) - tqA_b) < 1e-4
		and str(backA.get(XDemonCrown.UID, "")) == tqA_uid
		and not backA.has(XDemonCrown.TQ_STAR_SRC_KEY))
	_equip(tqA, tqA.battle_members()[0], backA)
	_win_hi(tqA, 1)
	var tqA_b2 := XDemonCrown.bonus(XDemonCrown.gear(tqA.battle_members()[0]))
	_check("star.tqA_grows_after_reclaim", tqA_b2 > tqA_b + 0.9)
	_equip(tqA, tqA.battle_members()[0], null)
	_check("star.tqA_redep_save", XStarWarehouse.deposit_gear(tqA, backA) == "" and XSave.save(2))

	# 4. 启封 B 取出后不存档读旧档（O-222）：原件原样退回仓库（保留 tqA_b2 与来源），B 旧档 0 件不复制
	var tqB := _new_tq(4002)
	_check("star.tqB_save_empty", XSave.save(3))
	_check("star.tqB_wd_unsaved", XStarWarehouse.withdraw_gear(tqB, XStarWarehouse.gear()[0]))
	var pulled_u: Dictionary = tqB.gear.filter(XDemonCrown.is_gear).back()
	_check("star.tqB_zero_on_wd", XDemonCrown.bonus(pulled_u) == 0.0
		and str(pulled_u.get(XDemonCrown.UID, "")) != tqA_uid
		and absf(_crown_trait(pulled_u) - 1.0) < 1e-6)
	_check("star.tqB_reload_unsaved", XSave.load_slot(3))
	_check("star.tqB_unsaved_no_copy_wh_restored", XDemonCrown.owned(XState.current).is_empty()
		and XStarWarehouse.gear().size() == 1
		and absf(XDemonCrown.bonus(XStarWarehouse.gear()[0]) - tqA_b2) < 1e-4
		and str(XStarWarehouse.gear()[0].get(XDemonCrown.UID, "")) == tqA_uid
		and str(XStarWarehouse.gear()[0].get(XDemonCrown.TQ_STAR_SRC_KEY, "")) == str(int(tqA.orb_seed)))

	# 5. 启封 B 取出后（甚至穿着打赢 1 场）不存档又存回仓库（undo）：原件原样放回仓库（保留 tqA_b2 与 A 来源），B 背包 0 件
	tqB = XState.current
	_check("star.tqB_wd_for_undo", XStarWarehouse.withdraw_gear(tqB, XStarWarehouse.gear()[0]))
	var pulled_undo: Dictionary = tqB.gear.filter(XDemonCrown.is_gear).back()
	_equip(tqB, tqB.battle_members()[0], pulled_undo)
	_win_hi(tqB, 1)
	_equip(tqB, tqB.battle_members()[0], null)
	_check("star.tqB_redep_undo", XStarWarehouse.deposit_gear(tqB, pulled_undo) == "")
	_check("star.tqB_undo_restored_orig", XDemonCrown.owned(tqB).is_empty()
		and XStarWarehouse.gear().size() == 1
		and absf(XDemonCrown.bonus(XStarWarehouse.gear()[0]) - tqA_b2) < 1e-4
		and str(XStarWarehouse.gear()[0].get(XDemonCrown.UID, "")) == tqA_uid
		and str(XStarWarehouse.gear()[0].get(XDemonCrown.TQ_STAR_SRC_KEY, "")) == str(int(tqA.orb_seed)))

	# 6. 启封 B 正式跨档取出＋存档：层数归 0、重签本地 UID，正常涨层与死亡减半，仓库已空，A 读档无件
	_check("star.tqB_wd_commit", XStarWarehouse.withdraw_gear(tqB, XStarWarehouse.gear()[0]))
	var cB: Dictionary = tqB.gear.filter(XDemonCrown.is_gear).back()
	_equip(tqB, tqB.battle_members()[0], cB)
	_win_hi(tqB, 3)
	var bB3 := XDemonCrown.bonus(XDemonCrown.gear(tqB.battle_members()[0]))
	_check("star.tqB_grows_from_zero", absf(bB3 - 2.997) < 0.01, bB3)
	tqB.battle_members()[0].add_state(1)
	var bB_dead := XDemonCrown.bonus(XDemonCrown.gear(tqB.battle_members()[0]))
	_check("star.tqB_death_halves", absf(bB_dead - bB3 * 0.5) < 0.01, [bB3, bB_dead])
	_check("star.tqB_commit_save", XSave.save(3) and XStarWarehouse.gear().is_empty())
	_check("star.tqA_reload_empty", XSave.load_slot(2) and XDemonCrown.owned(XState.current).is_empty())

	# 7. 写盘失败回滚：启封存入写盘失败时不残留 TQ_STAR_TQ_KEY / TQ_STAR_SRC_KEY
	XSave.load_slot(3)
	tqB = XState.current
	var cB_fail := _grant_crown(tqB)
	XStarWarehouse.seal_failed = true
	_check("star.write_fail_rollback", XStarWarehouse.deposit_gear(tqB, cB_fail) != ""
		and not cB_fail.has(XDemonCrown.TQ_STAR_TQ_KEY) and not cB_fail.has(XDemonCrown.TQ_STAR_SRC_KEY))
	XStarWarehouse.seal_failed = false

	# 8. T901 复核返修回归：P1-1（改版前无来源启封旧库存本档取回保层数）、P2-1（无 tq_seed_id 启封旧件 & 西游收编的带 tq_seed_id 旧件主人均取得出）、
	#    P2-3（同档取出重复 UID 头顶：换新 UID、保留各自层数、卖一件不连累另一件）
	_test_t901_recheck_fixes()


func _test_t901_recheck_fixes() -> void:
	# P1-1 & P2-1(a)：改版前（TIANQI_LOCAL=false）启封档养到 7.97 层、去掉 tq_seed_id 模拟早先旧件，存入星级仓库（无新标记）；
	# 切回 TIANQI_LOCAL=true 后，启封主人读回本档取回：不被误拦、完整保留原 7.97 层！
	_use_sub("recheck_p1_1")
	XDemonCrown.TIANQI_LOCAL = false
	var tq_old := _new_tq(6001)
	var c_old := _grant_crown(tq_old)
	_equip(tq_old, tq_old.battle_members()[0], c_old)
	_win_hi(tq_old, 8)
	var b_old := XDemonCrown.bonus(XDemonCrown.gear(tq_old.battle_members()[0]))
	var uid_old := str(XDemonCrown.gear(tq_old.battle_members()[0]).get(XDemonCrown.UID, ""))
	_equip(tq_old, tq_old.battle_members()[0], null)
	c_old.erase("tq_seed_id")  # P2-1(a)：无 tq_seed_id、无任何新标记的启封旧件
	_check("p1_1.old_dep", XStarWarehouse.deposit_gear(tq_old, c_old) == "" and XSave.save(1))
	XDemonCrown.TIANQI_LOCAL = true
	_check("p1_1.reload_and_withdraw", XSave.load_slot(1) and XStarWarehouse.withdraw_gear(XState.current, XStarWarehouse.gear()[0]),
		XStarWarehouse.last_error)
	var back_old: Dictionary = XState.current.gear.filter(XDemonCrown.is_gear).back()
	_check("p1_1.old_keeps_bonus_and_uid", absf(XDemonCrown.bonus(back_old) - b_old) < 1e-4
		and str(back_old.get(XDemonCrown.UID, "")) == uid_old, [XDemonCrown.bonus(back_old), b_old, back_old.get(XDemonCrown.UID)])

	# P2-1(b)：西游档里曾从启封搬来并已收编（带 tq_seed_id）的头顶，在无 STAR_SRC_KEY 时（T745 前存入或账本坏时存入），
	# 西游主人仍能正常取回、绝不被误拦！
	_use_sub("recheck_p2_1_xy")
	var xy := _new_xiyou()
	var c_xy := _grant_crown(xy)
	_equip(xy, xy.actor(1), c_xy)
	for i in 5:
		XDemonCrown.begin(xy, 3, func(): return 0.9)
		XDemonCrown.finish(xy, 0)
	var b_xy := XDemonCrown.bonus(XDemonCrown.gear(xy.actor(1)))
	var u_xy := str(XDemonCrown.gear(xy.actor(1)).get(XDemonCrown.UID, ""))
	_equip(xy, xy.actor(1), null)
	c_xy["tq_seed_id"] = "legacy-from-tq-seed"  # 模拟曾从启封搬入西游并已收编
	_check("p2_1_xy.dep", XStarWarehouse.deposit_gear(xy, c_xy) == "")
	XStarWarehouse.gear()[0].erase(XDemonCrown.STAR_SRC_KEY)  # 抹掉来源键模拟旧库存／账本坏时存入
	_check("p2_1_xy.save", XSave.save(1))
	_check("p2_1_xy.reload_and_reclaim", XSave.load_slot(1) and XStarWarehouse.withdraw_gear(XState.current, XStarWarehouse.gear()[0]),
		XStarWarehouse.last_error)
	var back_xy: Dictionary = XState.current.gear.filter(XDemonCrown.is_gear).back()
	_check("p2_1_xy.keeps_bonus", absf(XDemonCrown.bonus(back_xy) - b_xy) < 1e-4
		and str(back_xy.get(XDemonCrown.UID, "")) == u_xy, [XDemonCrown.bonus(back_xy), b_xy])

	# P2-3：备份档＋星级仓库，同一档里两件同 UID 头顶取回后自动换新 UID、各自保留原层数，卖一件不连累另一件
	_use_sub("recheck_p2_3")
	var s1 := _new_tq(6003)
	var c1 := _grant_crown(s1)
	_equip(s1, s1.battle_members()[0], c1)
	_win_hi(s1, 10)
	var b10 := XDemonCrown.bonus(XDemonCrown.gear(s1.battle_members()[0]))
	var u10 := str(XDemonCrown.gear(s1.battle_members()[0]).get(XDemonCrown.UID, ""))
	_equip(s1, s1.battle_members()[0], null)
	_check("p2_3.save_two_slots", XSave.save(1) and XSave.save(2))
	# 槽 1 存进星级仓库并存档
	_check("p2_3.slot1_dep", XStarWarehouse.deposit_gear(s1, c1) == "" and XSave.save(1))
	# 槽 2（同 orb_seed、包里已有 u10 这一件）从仓库取出：换新 UID、保留各自 10 胜层数
	_check("p2_3.slot2_wd", XSave.load_slot(2) and XStarWarehouse.withdraw_gear(XState.current, XStarWarehouse.gear()[0]))
	var s2 := XState.current
	var both := XDemonCrown.owned(s2)
	_check("p2_3.two_distinct_uids_both_keep_bonus", both.size() == 2
		and str(both[0].get(XDemonCrown.UID, "")) != str(both[1].get(XDemonCrown.UID, ""))
		and absf(XDemonCrown.bonus(both[0]) - b10) < 1e-4
		and absf(XDemonCrown.bonus(both[1]) - b10) < 1e-4,
		both.map(func(e): return [e.get(XDemonCrown.UID), XDemonCrown.bonus(e)]))
	# 穿戴第 1 件涨 1 场、卖掉第 2 件：第 1 件完好且层数独立
	_equip(s2, s2.battle_members()[0], both[0])
	_win_hi(s2, 1)
	var b_grown := XDemonCrown.bonus(XDemonCrown.gear(s2.battle_members()[0]))
	_check("p2_3.sell_second_keeps_first", s2.lose_gear(both[1], true)
		and XDemonCrown.owned(s2).size() == 1
		and absf(XDemonCrown.bonus(XDemonCrown.gear(s2.battle_members()[0])) - b_grown) < 1e-4
		and XSave.save(2) and XSave.load_slot(2)
		and XDemonCrown.owned(XState.current).size() == 1
		and absf(XDemonCrown.bonus(XDemonCrown.gear(XState.current.battle_members()[0])) - b_grown) < 1e-4)


func _test_rollback_switch() -> void:
	_use_sub("tq_rollback")
	XDemonCrown.TIANQI_LOCAL = false
	var tq := _new_tq(5001)
	_check("rollback.pity_off", not XDemonCrown.pity_on(tq))
	_grant_crown(tq)
	_check("rollback.writes_ledger_again", FileAccess.file_exists(XDemonCrown.path()) and XDemonCrown.record(tq) != null)
	XDemonCrown.TIANQI_LOCAL = true


func _run() -> void:
	_root = OS.get_cache_dir().path_join("test_t901_run_%d" % OS.get_process_id())  # 不写死 Mac 的 /private/tmp：云端 Linux 建不了
	_test_tq_isolation_and_no_ledger()
	_test_xiyou_control()
	_test_drop_rng_and_pity()
	_test_zhengdao_unchanged()
	_test_star_warehouse_scheme1()
	_test_rollback_switch()
	# 清理临时目录与恢复全局覆盖
	for sub in DirAccess.get_directories_at(_root):
		_clean_dir(_root.path_join(sub))
		DirAccess.remove_absolute(_root.path_join(sub))
	DirAccess.remove_absolute(_root)
	XDemonCrown.TIANQI_LOCAL = true
	XDemonCrown.tq_roll_override = -1.0
	XDemonCrown.path_override = ""
	XDemonCrown.forget_ledger()
	XStarWarehouse.path_override = ""
	XStarWarehouse._loaded_path = "<unloaded>"
	XSave.dir_override = ""
	XConfig.path_override = ""
	XConfig._loaded_path = "<unloaded>"
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
