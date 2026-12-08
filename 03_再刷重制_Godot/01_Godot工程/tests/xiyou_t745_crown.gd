extends Node
## 【小A·T745·未经审查】西游档「头顶」跨档星级仓库、孤儿收编迁移与跨设备导入导出专项（D326）。
## 覆盖：
## 1. 星级仓库方案 B：本档存取保留原 UID 与层数；跨档（新档／别档）取出归 0 清旧 UID、后续开战／存档重签本档 UID；
##    未存档退出走 O-222 退回仓库且不污染目标档账本；仓库无来源旧件（T745 前存入）按 UID 是否在本档账本判本档／跨档；写盘失败回滚来源标记。
## 2. 已受影响老档孤儿件迁移：读档／开战／方桌仓库按实例当前层数收编（不丢不白给），记 adopted 映射保证不存档反复重读不复制、不洗死亡减半、卖出后重读照删。
## 3. 跨设备导出／导入：封存导出带 crownSealed（防篡改、防嫁接别档）、新设备导入还原层数与保底且正常涨层／减半；同设备死后重导旧包不洗死亡减半；
##    更高 revision 正向同步；明文模式导出带 crown；旧导出包（无账本）导到新设备按孤儿收编恢复不报错、死后二次重导旧包与同设备重导均不洗死亡减半；
##    直接删除账本文件（不经导入）仍触发 storage_error。
## 4. 备份覆盖／旧备份档水位对齐（D326 方案 C1，仅西游档）：seq 落后于账本已结算水位时读档／开战自动对齐，
##    两件头顶下一场立刻恢复涨层与 Map162 掉落／33 场保底；死亡减半、卖出移除、战斗中强退未结算行的防 SL 照旧；天启篇不介入。
## 5. 天启篇隔离：天启档导出不附带头顶账本、星级仓库存取不归零、seq 不自动对齐。
## 6. 回退开关：XDemonCrown.CROSS_SAVE_FIX = false、XDemonCrown.SEQ_CATCHUP = false 各自完整退回修复前行为。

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


func _clean_dir(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))


func _use_dir(sub: String) -> String:
	var dir := _root.path_join(sub)
	_clean_dir(dir)
	XSave.dir_override = dir
	XDemonCrown.path_override = ""
	XDemonCrown.forget_ledger()
	XDemonCrown.storage_error = ""
	XDemonCrown.error = ""
	XDemonCrown.battle = null
	XStarWarehouse.path_override = ""
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse.o_withdraw_txn = true
	return dir


func _make_xiyou() -> XState:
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
	XEquipment.change(s, a, slot, it)
	a.refresh_passive()
	a.param_mark_dirty()


func _win(s: XState, n := 1, troop := 3) -> void:
	for i in n:
		var logic := XBattleLogic.new()
		logic.setup(troop, s)
		logic.end_battle(0)


func _crown_trait(it: Dictionary) -> float:
	for t in (it.get("traits", []) as Array):
		if bool(t.get("_codexCrown", false)):
			return float(t.value)
	return -1.0


func _test_star_warehouse() -> void:
	_use_dir("star_b")
	XDemonCrown.CROSS_SAVE_FIX = true

	# 老档 A 刷到 5 胜（~4.99 层）
	var sA := _make_xiyou()
	var cA := _grant_crown(sA)
	_equip(sA, sA.actor(1), cA)
	_win(sA, 5)
	var bA := XDemonCrown.bonus(XDemonCrown.gear(sA.actor(1)))
	var uidA := str(XDemonCrown.gear(sA.actor(1)).get(XDemonCrown.UID, ""))
	var profA := str(sA.flags.get(XDemonCrown.PROFILE_FLAG, ""))
	_check("star.saveA_grew", bA > 4.9 and uidA != "" and profA != "", [bA, uidA, profA])
	_equip(sA, sA.actor(1), null)
	_check("star.saveA_deposit", XStarWarehouse.deposit_gear(sA, cA) == "")
	_check("star.src_tagged", str(XStarWarehouse.gear()[0].get(XDemonCrown.STAR_SRC_KEY, "")) == profA)
	_check("star.saveA_saved", XSave.save(1))

	# 本档 A 读回并从星级仓库取回：保留原 UID 与层数，继续涨层
	_check("star.saveA_reload", XSave.load_slot(1))
	sA = XState.current
	_check("star.same_withdraw", XStarWarehouse.withdraw_gear(sA, XStarWarehouse.gear()[0]))
	var backA: Dictionary = sA.gear.filter(XDemonCrown.is_gear).back()
	_check("star.same_keeps_uid_bonus", str(backA.get(XDemonCrown.UID, "")) == uidA
		and absf(XDemonCrown.bonus(backA) - bA) < 1e-4 and not backA.has(XDemonCrown.STAR_SRC_KEY),
		[backA.get(XDemonCrown.UID), XDemonCrown.bonus(backA), bA])
	_equip(sA, sA.actor(1), backA)
	_win(sA, 1)
	var bA2 := XDemonCrown.bonus(XDemonCrown.gear(sA.actor(1)))
	_check("star.same_grows_after_withdraw", bA2 > bA + 0.9, [bA, bA2])

	# 再次存入星级仓库，测试跨档取出到新档 B（先测试不存档退回 O-222 不污染 B 账本）
	_equip(sA, sA.actor(1), null)
	_check("star.saveA_redeposit", XStarWarehouse.deposit_gear(sA, backA) == "")
	_check("star.saveA_resave", XSave.save(1))

	# 已有账本的别档 B 取出但不存档退出：仓库退回原件（仍保留 A 的层数），B 账本干净无幽灵副本
	var sB_pre := _make_xiyou()
	sB_pre.gain_gear("armor", XDemonCrown.ARMOR, 1)  # 让 B 已有自己的 profile
	var ownB_uid := str(sB_pre.gear.filter(XDemonCrown.is_gear).back().get(XDemonCrown.UID, ""))
	_check("star.saveB_pre_save", XSave.save(2))
	_check("star.saveB_withdraw_unsaved", XStarWarehouse.withdraw_gear(sB_pre, XStarWarehouse.gear()[0]))
	var pulled_unsaved: Dictionary = sB_pre.gear.filter(XDemonCrown.is_gear).back()
	_check("star.cross_zero_immediately", XDemonCrown.bonus(pulled_unsaved) == 0.0
		and str(pulled_unsaved.get(XDemonCrown.UID, "")) == ""
		and absf(_crown_trait(pulled_unsaved) - 1.0) < 1e-6
		and str(pulled_unsaved.get("note", "")).contains("八项全属性＋0%"))
	# 模拟未存档重读 B：O-222 退回原件到仓库，B 账本里只有它自己原本那 1 件，没凭空多出第 2 件
	_check("star.saveB_reload_unsaved", XSave.load_slot(2))
	var sB_after := XState.current
	_check("star.unsaved_rollback_wh_intact", XStarWarehouse.gear().size() == 1
		and absf(XDemonCrown.bonus(XStarWarehouse.gear()[0]) - bA2) < 1e-4
		and str(XStarWarehouse.gear()[0].get(XDemonCrown.UID, "")) == uidA,
		[XStarWarehouse.gear().size()])
	_check("star.unsaved_no_ghost_in_B", XDemonCrown.owned(sB_after).size() == 1
		and str(XDemonCrown.owned(sB_after)[0].get(XDemonCrown.UID, "")) == ownB_uid)

	# 真正新开的档 C 取出：层数归 0、重签新 UID、战斗正常涨层、死亡正常减半、存读档正常
	var sC := _make_xiyou()
	_check("star.newC_withdraw", XStarWarehouse.withdraw_gear(sC, XStarWarehouse.gear()[0]))
	var crownC: Dictionary = sC.gear.filter(XDemonCrown.is_gear).back()
	_check("star.newC_reset_zero", XDemonCrown.bonus(crownC) == 0.0 and str(crownC.get(XDemonCrown.UID, "")) == "")
	_equip(sC, sC.actor(1), crownC)
	_win(sC, 3)
	var gC := XDemonCrown.gear(sC.actor(1))
	var uidC := str(gC.get(XDemonCrown.UID, ""))
	var bC := XDemonCrown.bonus(gC)
	_check("star.newC_grows_new_uid", uidC != "" and uidC != uidA and absf(bC - 2.997) < 0.01, [uidC, bC])
	sC.actor(1).add_state(1)
	var bC_dead := XDemonCrown.bonus(XDemonCrown.gear(sC.actor(1)))
	_check("star.newC_death_halves", absf(bC_dead - bC * 0.5) < 0.01, [bC, bC_dead])
	_check("star.newC_save_reload", XSave.save(3) and XSave.load_slot(3))
	var sC2 := XState.current
	sC2.actor(1).remove_state(1)
	sC2.actor(1).hp = sC2.actor(1).mhp
	_win(sC2, 1)
	_check("star.newC_grows_after_reload", XDemonCrown.bonus(XDemonCrown.gear(sC2.actor(1))) > bC_dead + 0.9)

	# 仓库里修复前已存的无来源旧头顶（手动去掉 STAR_SRC_KEY）：
	# 1) 本档 A 取回 → UID 在 A 账本里 → 算本档保留原 UID 与层数
	_check("star.legacy_wh_reloadA", XSave.load_slot(1))
	sA = XState.current
	# 给 A 重新发一件并升到 2 层，存入后抹去 STAR_SRC_KEY 模拟修复前旧仓库
	var cA_leg := _grant_crown(sA)
	_equip(sA, sA.actor(1), cA_leg)
	_win(sA, 2)
	var b_leg := XDemonCrown.bonus(XDemonCrown.gear(sA.actor(1)))
	var uid_leg := str(XDemonCrown.gear(sA.actor(1)).get(XDemonCrown.UID, ""))
	_equip(sA, sA.actor(1), null)
	_check("star.legacy_wh_dep", XStarWarehouse.deposit_gear(sA, cA_leg) == "")
	XStarWarehouse.gear()[0].erase(XDemonCrown.STAR_SRC_KEY)
	_check("star.legacy_wh_same_wd", XStarWarehouse.withdraw_gear(sA, XStarWarehouse.gear()[0]))
	var back_leg: Dictionary = sA.gear.filter(func(e): return str(e.get(XDemonCrown.UID, "")) == uid_leg).back()
	_check("star.legacy_wh_same_keeps", absf(XDemonCrown.bonus(back_leg) - b_leg) < 1e-4, [XDemonCrown.bonus(back_leg), b_leg])
	# 2) 再存回去抹掉 STAR_SRC_KEY，由新档 D 取出 → UID 不在 D 账本里 → 按跨档归 0
	_check("star.legacy_wh_redep", XStarWarehouse.deposit_gear(sA, back_leg) == "")
	XStarWarehouse.gear()[0].erase(XDemonCrown.STAR_SRC_KEY)
	var sD := _make_xiyou()
	_check("star.legacy_wh_cross_wd", XStarWarehouse.withdraw_gear(sD, XStarWarehouse.gear()[0]))
	var crownD: Dictionary = sD.gear.filter(XDemonCrown.is_gear).back()
	_check("star.legacy_wh_cross_zeros", XDemonCrown.bonus(crownD) == 0.0 and str(crownD.get(XDemonCrown.UID, "")) == "")

	# 写盘失败时回滚来源标记
	XStarWarehouse.seal_failed = true
	var fail_c := _grant_crown(sD)
	_check("star.write_fail_rollback", XStarWarehouse.deposit_gear(sD, fail_c) != "" and not fail_c.has(XDemonCrown.STAR_SRC_KEY))
	XStarWarehouse.seal_failed = false


func _test_orphan_migration() -> void:
	_use_dir("orphan")
	# 用开关关（模拟 T745 修复前）制造受影响老档：A 刷到 5 层经星级仓库转到 B，B 打 3 场卡在 4.99 不涨层并存档
	XDemonCrown.CROSS_SAVE_FIX = false
	var sA := _make_xiyou()
	var cA := _grant_crown(sA)
	_equip(sA, sA.actor(1), cA)
	_win(sA, 5)
	var bA := XDemonCrown.bonus(XDemonCrown.gear(sA.actor(1)))
	var uidA := str(XDemonCrown.gear(sA.actor(1)).get(XDemonCrown.UID, ""))
	_equip(sA, sA.actor(1), null)
	_check("orphan.pre_dep", XStarWarehouse.deposit_gear(sA, cA) == "")
	_check("orphan.pre_saveA", XSave.save(1))

	var sB := _make_xiyou()
	_check("orphan.pre_wd", XStarWarehouse.withdraw_gear(sB, XStarWarehouse.gear()[0]))
	var cB: Dictionary = sB.gear.filter(XDemonCrown.is_gear).back()
	_equip(sB, sB.actor(1), cB)
	_win(sB, 3)
	_check("orphan.pre_stuck", absf(XDemonCrown.bonus(XDemonCrown.gear(sB.actor(1))) - bA) < 1e-4
		and str(XDemonCrown.gear(sB.actor(1)).get(XDemonCrown.UID, "")) == uidA)
	# 另放一件孤儿头顶在方桌仓库里，一起验证仓库内孤儿也能收编
	var cA2 := _grant_crown(sA)
	var uidA2 := str(cA2.get(XDemonCrown.UID, ""))
	cA2[XDemonCrown.BONUS] = 12.0
	XDemonCrown.describe(cA2)
	XWarehouse.create(sB, "<仓库:999>")
	sB.gear.append(cA2.duplicate(true))
	sB.register_gear(sB.gear.back())
	_check("orphan.pre_ph_dep", XWarehouse.deposit(sB, "armor", sB.gear.back()))
	_check("orphan.pre_saveB", XSave.save(2))

	# 打开修复，读入受影响老档 B（槽 2）：两件孤儿都按当前层数收编（不丢、不白给）
	XDemonCrown.CROSS_SAVE_FIX = true
	_check("orphan.loadB", XSave.load_slot(2))
	sB = XState.current
	var gB := XDemonCrown.gear(sB.actor(1))
	var new_uidB := str(gB.get(XDemonCrown.UID, ""))
	_check("orphan.adopted_worn", new_uidB != "" and new_uidB != uidA
		and absf(XDemonCrown.bonus(gB) - bA) < 1e-4
		and XDemonCrown.owned(sB).size() == 1, [new_uidB, XDemonCrown.bonus(gB), XDemonCrown.owned(sB).size()])
	var storedB := XDemonCrown.stored(sB)
	_check("orphan.adopted_warehouse", storedB.size() == 1
		and str(storedB[0].get(XDemonCrown.UID, "")) != uidA2
		and str(storedB[0].get(XDemonCrown.UID, "")) != ""
		and absf(XDemonCrown.bonus(storedB[0]) - 12.0) < 1e-4)

	# 恢复正常涨层与死亡减半
	_win(sB, 2)
	var bB_grew := XDemonCrown.bonus(XDemonCrown.gear(sB.actor(1)))
	_check("orphan.grew", bB_grew > bA + 1.9, [bA, bB_grew])
	sB.actor(1).add_state(1)
	var bB_halved := XDemonCrown.bonus(XDemonCrown.gear(sB.actor(1)))
	_check("orphan.death_halved", absf(bB_halved - bB_grew * 0.5) < 0.01, [bB_grew, bB_halved])

	# 未存档直接重读旧槽 2（磁盘上还是 uidA 和 4.99）：必须幂等——总件数仍是 1（不白给），且层数按账本减半值（不洗死亡减半）
	_check("orphan.reload_old_1", XSave.load_slot(2))
	sB = XState.current
	_check("orphan.reload_idempotent_anti_sl", XDemonCrown.owned(sB).size() == 1
		and str(XDemonCrown.gear(sB.actor(1)).get(XDemonCrown.UID, "")) == new_uidB
		and absf(XDemonCrown.bonus(XDemonCrown.gear(sB.actor(1))) - bB_halved) < 0.01,
		[XDemonCrown.owned(sB).size(), XDemonCrown.bonus(XDemonCrown.gear(sB.actor(1))), bB_halved])
	_check("orphan.reload_old_2", XSave.load_slot(2))
	_check("orphan.reload_still_one", XDemonCrown.owned(XState.current).size() == 1)

	# 卖掉收编后的头顶再重读旧槽 2：照旧移除（防 SL）
	sB = XState.current
	_equip(sB, sB.actor(1), null)
	var bag_it: Dictionary = sB.gear.filter(XDemonCrown.is_gear).back()
	_check("orphan.sell", sB.lose_gear(bag_it, true))
	_check("orphan.reload_after_sell", XSave.load_slot(2) and XDemonCrown.owned(XState.current).is_empty())


func _test_save_transfer() -> void:
	XDemonCrown.CROSS_SAVE_FIX = true
	XSaveSeal.ENABLED = true
	XSaveTransfer.ACCEPT_PLAIN_IMPORT = true

	# 设备 A：刷出 1 件头顶 4 胜（~3.99 层）并刷 2 场保底计数，导出封存包
	var dirA := _use_dir("xfer_A")
	var sA := _make_xiyou()
	var cA := _grant_crown(sA)
	_equip(sA, sA.actor(1), cA)
	_win(sA, 4)
	# 在 Map162 刷 2 场合格战（不掉）让 pity = 2
	sA.map_id = 162
	sA.flags[XYunshangOrders.ORIGIN_FLAG] = 57
	for i in 2:
		XDemonCrown.begin(sA, 539, func(): return 0.9)
		XDemonCrown.finish(sA, 0)
	sA.map_id = 4
	var bA := XDemonCrown.bonus(XDemonCrown.gear(sA.actor(1)))
	var pityA := XDemonCrown.pity_of(sA)
	var uidA := str(XDemonCrown.gear(sA.actor(1)).get(XDemonCrown.UID, ""))
	_check("xfer.src_ready", bA > 5.9 and pityA == 2, [bA, pityA])
	_check("xfer.src_save", XSave.save(1))
	var expA := XSaveTransfer.export_text(1)
	_check("xfer.export_has_crownSealed", not expA.has("error") and str(expA.text).contains("\"crownSealed\""), expA.get("error"))

	# 篡改 crownSealed 1 字节 → 拒收
	var tampered_wrap: Dictionary = JSON.parse_string(str(expA.text))
	var cs := str(tampered_wrap.crownSealed)
	tampered_wrap.crownSealed = ("A" if cs[0] != "A" else "B") + cs.substr(1)
	_check("xfer.tamper_rejected", str(XSaveTransfer.parse_import(JSON.stringify(tampered_wrap)).get("error", "")).contains(XSaveSeal.FAIL_TEXT))

	# 嫁接另一个档的 crownSealed（有/无 PROFILE_FLAG 都拒收）
	var sOther := _make_xiyou()
	_grant_crown(sOther)
	_check("xfer.other_save", XSave.save(2))
	var expOther := XSaveTransfer.export_text(2)
	var other_wrap: Dictionary = JSON.parse_string(str(expOther.text))
	var graft1: Dictionary = JSON.parse_string(str(expA.text))
	graft1.crownSealed = other_wrap.crownSealed
	_check("xfer.graft_mismatch_rejected", str(XSaveTransfer.parse_import(JSON.stringify(graft1)).get("error", "")).contains("不匹配"))
	var sEmpty := _make_xiyou()
	_check("xfer.empty_save", XSave.save(3))
	var expEmpty := XSaveTransfer.export_text(3)
	var graft2: Dictionary = JSON.parse_string(str(expEmpty.text))
	graft2.crownSealed = other_wrap.crownSealed
	_check("xfer.graft_to_clean_rejected", str(XSaveTransfer.parse_import(JSON.stringify(graft2)).get("error", "")).contains("不匹配"))

	# 设备 B（干净目录）：导入封存包 → 层数、保底、特性完整还原，可正常涨层与死亡减半
	var _dirB := _use_dir("xfer_B")
	var parsedA := XSaveTransfer.parse_import(str(expA.text))
	_check("xfer.parse_ok", parsedA.has("data") and parsedA.has("crown"), parsedA.get("error"))
	_check("xfer.import_B", XSaveTransfer.import_to(1, parsedA.data, parsedA.crown) == "")
	_check("xfer.load_B", XSave.load_slot(1) and XDemonCrown.storage_error == "", XDemonCrown.storage_error)
	var sB := XState.current
	var gB := XDemonCrown.gear(sB.actor(1))
	_check("xfer.B_restored_exact", absf(XDemonCrown.bonus(gB) - bA) < 1e-4
		and str(gB.get(XDemonCrown.UID, "")) == uidA
		and XDemonCrown.pity_of(sB) == 2
		and absf(_crown_trait(gB) - (1.0 + bA / 100.0)) < 1e-4,
		[XDemonCrown.bonus(gB), XDemonCrown.pity_of(sB), _crown_trait(gB)])
	_win(sB, 2)
	var bB2 := XDemonCrown.bonus(XDemonCrown.gear(sB.actor(1)))
	_check("xfer.B_grows", bB2 > bA + 1.9, [bA, bB2])
	_check("xfer.B_save", XSave.save(1))
	var expB_newer := XSaveTransfer.export_text(1)

	# 回到设备 A：穿戴者死亡（层数减半，revision+1），重导死前的旧导出包 → 绝不能洗掉死亡减半！
	XSave.dir_override = dirA
	XDemonCrown.forget_ledger()
	_check("xfer.A_reload", XSave.load_slot(1))
	sA = XState.current
	sA.actor(1).add_state(1)
	var bA_dead := XDemonCrown.bonus(XDemonCrown.gear(sA.actor(1)))
	_check("xfer.A_died", absf(bA_dead - bA * 0.5) < 0.01, [bA, bA_dead])
	var reimp := XSaveTransfer.parse_import(str(expA.text))
	_check("xfer.A_reimport_old", XSaveTransfer.import_to(4, reimp.data, reimp.crown) == "")
	_check("xfer.A_no_death_wash", XSave.load_slot(4)
		and absf(XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1))) - bA_dead) < 0.01,
		[XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1))), bA_dead])

	# 设备 B 更高 revision（多打 2 场）导回设备 A：合法正向同步
	var parsedB_newer := XSaveTransfer.parse_import(str(expB_newer.text))
	_check("xfer.A_sync_newer_rev", XSaveTransfer.import_to(5, parsedB_newer.data, parsedB_newer.crown) == ""
		and XSave.load_slot(5) and absf(XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1))) - bB2) < 0.01)

	# 旧格式导出包（去掉 crownSealed，模拟 T745 前的旧导出包）
	var leg_wrap: Dictionary = JSON.parse_string(str(expA.text))
	leg_wrap.erase("crownSealed")
	var leg_text := JSON.stringify(leg_wrap)

	# 旧格式导入新设备 C（无账本）：按孤儿收编恢复，不报错卡死、层数保留、可涨层可减半
	var _dirC := _use_dir("xfer_C")
	var parsed_leg := XSaveTransfer.parse_import(leg_text)
	_check("xfer.legacy_parse", parsed_leg.has("data") and not parsed_leg.has("crown"))
	_check("xfer.legacy_import_C", XSaveTransfer.import_to(1, parsed_leg.data) == "")
	_check("xfer.legacy_load_C", XSave.load_slot(1) and XDemonCrown.storage_error == "", XDemonCrown.storage_error)
	var sC := XState.current
	var gC := XDemonCrown.gear(sC.actor(1))
	_check("xfer.legacy_C_keeps_bonus", absf(XDemonCrown.bonus(gC) - bA) < 1e-4
		and absf(_crown_trait(gC) - (1.0 + bA / 100.0)) < 1e-4)
	_win(sC, 2)
	var bC2 := XDemonCrown.bonus(XDemonCrown.gear(sC.actor(1)))
	_check("xfer.legacy_C_grows", bC2 > bA + 1.9, [bA, bC2])
	sC.actor(1).add_state(1)
	var bC_dead := XDemonCrown.bonus(XDemonCrown.gear(sC.actor(1)))
	_check("xfer.legacy_C_halves", absf(bC_dead - bC2 * 0.5) < 0.01)
	# 在设备 C 死亡后再次导入同一份旧导出包：不可洗掉死亡减半，也不复制头顶！
	_check("xfer.legacy_C_reimport_no_wash", XSaveTransfer.import_to(2, parsed_leg.data) == ""
		and XSave.load_slot(2)
		and XDemonCrown.owned(XState.current).size() == 1
		and absf(XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1))) - bC_dead) < 0.01,
		[XDemonCrown.owned(XState.current).size(), XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1))), bC_dead])

	# 同设备 A（账本已有该 profile）导入旧导出包：不洗死亡减半（这里先制造一次新的死亡）
	XSave.dir_override = dirA
	XDemonCrown.forget_ledger()
	_check("xfer.A_reload5", XSave.load_slot(5))
	XState.current.actor(1).add_state(1)
	var bA5_dead := XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1)))
	_check("xfer.legacy_same_A_no_wash", XSaveTransfer.import_to(6, parsed_leg.data) == ""
		and XSave.load_slot(6)
		and absf(XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1))) - bA5_dead) < 0.01)

	# 直接删除账本文件（不经导入）：仍触发 storage_error，不能删账本洗死亡减半
	var ledger_file := XDemonCrown.path()
	DirAccess.remove_absolute(ledger_file)
	XDemonCrown.forget_ledger()
	_check("xfer.delete_ledger_still_fails", XSave.load_slot(5) and XDemonCrown.storage_error != "")

	# 明文封存关闭模式：导出带明文 crown，导入还原
	XSaveSeal.ENABLED = false
	var _dirP1 := _use_dir("xfer_plain1")
	var sP := _make_xiyou()
	_equip(sP, sP.actor(1), _grant_crown(sP))
	_win(sP, 3)
	var bP := XDemonCrown.bonus(XDemonCrown.gear(sP.actor(1)))
	_check("xfer.plain_save", XSave.save(1))
	var expP := XSaveTransfer.export_text(1)
	_check("xfer.plain_has_crown", str(expP.text).contains("\"crown\""))
	var _dirP2 := _use_dir("xfer_plain2")
	var parsedP := XSaveTransfer.parse_import(str(expP.text))
	_check("xfer.plain_roundtrip", parsedP.has("crown")
		and XSaveTransfer.import_to(1, parsedP.data, parsedP.crown) == ""
		and XSave.load_slot(1)
		and absf(XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1))) - bP) < 1e-4)
	# 封存开启时，拒绝信任未签名的明文 crown 块（视为旧包无账本，不让伪造 bonus）
	XSaveSeal.ENABLED = true
	var parsedP_when_sealed := XSaveTransfer.parse_import(str(expP.text))
	_check("xfer.sealed_ignores_plain_crown", parsedP_when_sealed.has("data") and not parsedP_when_sealed.has("crown"))


func _test_tianqi_and_rollback() -> void:
	# 天启篇不受影响（只改西游档）
	_use_dir("tianqi_iso")
	XDemonCrown.CROSS_SAVE_FIX = true
	XTianqi.JOIN_GIFTS = false
	var tqA := Kit.new_game()
	tqA.map_id = 4
	for a in tqA.battle_members():
		a._lv = 60
		a.refresh_passive()
		a.recover_all()
	var cTq := _grant_crown(tqA)
	_equip(tqA, tqA.battle_members()[0], cTq)
	XDemonCrown.begin(tqA, 3, func(): return 0.5)
	XDemonCrown.finish(tqA, 0)
	var bTq := XDemonCrown.bonus(XDemonCrown.gear(tqA.battle_members()[0]))
	var uidTq := str(XDemonCrown.gear(tqA.battle_members()[0]).get(XDemonCrown.UID, ""))
	_check("tianqi.grew", bTq > 0.9 and uidTq != "", [bTq, uidTq])
	_check("tianqi.save", XSave.save(1))
	var expTq := XSaveTransfer.export_text(1)
	_check("tianqi.export_no_crown", not str(expTq.text).contains("crownSealed") and not str(expTq.text).contains("\"crown\""))
	_equip(tqA, tqA.battle_members()[0], null)
	_check("tianqi.star_dep", XStarWarehouse.deposit_gear(tqA, cTq) == "" and not XStarWarehouse.gear()[0].has(XDemonCrown.STAR_SRC_KEY))
	var tqB := Kit.new_game()
	_check("tianqi.star_wd_unchanged", XStarWarehouse.withdraw_gear(tqB, XStarWarehouse.gear()[0]))
	var gotTq: Dictionary = tqB.gear.filter(XDemonCrown.is_gear).back()
	_check("tianqi.star_keeps_old_behavior", str(gotTq.get(XDemonCrown.UID, "")) == uidTq and absf(XDemonCrown.bonus(gotTq) - bTq) < 1e-4)

	# 回退开关 CROSS_SAVE_FIX = false
	_use_dir("rollback_off")
	XDemonCrown.CROSS_SAVE_FIX = false
	var s1 := _make_xiyou()
	var c1 := _grant_crown(s1)
	_equip(s1, s1.actor(1), c1)
	_win(s1, 2)
	var b1 := XDemonCrown.bonus(XDemonCrown.gear(s1.actor(1)))
	var u1 := str(XDemonCrown.gear(s1.actor(1)).get(XDemonCrown.UID, ""))
	_check("switch_off.save1", XSave.save(1))
	var exp1 := XSaveTransfer.export_text(1)
	_check("switch_off.no_crown_in_export", not str(exp1.text).contains("crownSealed"))
	_equip(s1, s1.actor(1), null)
	XStarWarehouse.deposit_gear(s1, c1)
	var s2 := _make_xiyou()
	XStarWarehouse.withdraw_gear(s2, XStarWarehouse.gear()[0])
	var c2: Dictionary = s2.gear.filter(XDemonCrown.is_gear).back()
	_check("switch_off.star_unchanged", str(c2.get(XDemonCrown.UID, "")) == u1 and absf(XDemonCrown.bonus(c2) - b1) < 1e-4)
	_equip(s2, s2.actor(1), c2)
	_win(s2, 1)
	_check("switch_off.orphan_not_adopted", absf(XDemonCrown.bonus(XDemonCrown.gear(s2.actor(1))) - b1) < 1e-4)
	XDemonCrown.CROSS_SAVE_FIX = true


func _test_seq_catchup_c1() -> void:
	_use_dir("c1_catchup")
	XDemonCrown.CROSS_SAVE_FIX = true
	XDemonCrown.SEQ_CATCHUP = true
	XDemonCrown.COMPACT = true

	# 模拟「备份档覆盖主档」：同档两件头顶分别给 1 号、8 号穿；槽 11 在 seq=2 时做备份，主档槽 1 打到 seq=20（含保底计数）
	var s := _make_xiyou()
	var c1 := _grant_crown(s)
	var c2 := _grant_crown(s)
	_equip(s, s.actor(1), c1)
	_equip(s, s.actor(8), c2)
	_win(s, 2)
	_check("c1.backup_save", XSave.save(11))  # 备份档停在 seq=2
	_win(s, 18)  # 主档继续打 18 场，水位推到 20
	var b1_main := XDemonCrown.bonus(XDemonCrown.gear(s.actor(1)))
	var b2_main := XDemonCrown.bonus(XDemonCrown.gear(s.actor(8)))
	_check("c1.main_at_20", int(s.flags.get(XDemonCrown.SEQ_FLAG, 0)) == 20 and b1_main > 19.0 and b2_main > 19.0, [s.flags.get(XDemonCrown.SEQ_FLAG), b1_main, b2_main])
	_check("c1.main_save", XSave.save(1))

	# 关掉 SEQ_CATCHUP（修复前）：读备份槽 11 覆盖主档后，seq 停在 2，连胜 3 场两件都不涨层、Map162 保底也不计
	XDemonCrown.SEQ_CATCHUP = false
	_check("c1.off_load_backup", XSave.load_slot(11))
	var s_off := XState.current
	_check("c1.off_seq_lags", int(s_off.flags.get(XDemonCrown.SEQ_FLAG, 0)) == 2
		and absf(XDemonCrown.bonus(XDemonCrown.gear(s_off.actor(1))) - b1_main) < 1e-4)
	_win(s_off, 2)
	s_off.map_id = 162
	s_off.flags[XYunshangOrders.ORIGIN_FLAG] = 57
	XDemonCrown.begin(s_off, 539, func(): return 0.9)
	XDemonCrown.finish(s_off, 0)
	_check("c1.off_stuck_no_grow_no_pity", absf(XDemonCrown.bonus(XDemonCrown.gear(s_off.actor(1))) - b1_main) < 1e-4
		and absf(XDemonCrown.bonus(XDemonCrown.gear(s_off.actor(8))) - b2_main) < 1e-4
		and XDemonCrown.pity_of(s_off) == 0 and int(s_off.flags.get(XDemonCrown.SEQ_FLAG, 0)) == 5)

	# 打开 SEQ_CATCHUP（方案 C1）：读备份槽 11（seq=2）立即对齐水位到 20，层数照账本不丢不白给，下一场两件立刻恢复涨层且 Map162 计保底
	XDemonCrown.SEQ_CATCHUP = true
	_check("c1.on_load_backup", XSave.load_slot(11))
	var s_on := XState.current
	_check("c1.on_seq_aligned", int(s_on.flags.get(XDemonCrown.SEQ_FLAG, 0)) == 20
		and absf(XDemonCrown.bonus(XDemonCrown.gear(s_on.actor(1))) - b1_main) < 1e-4
		and absf(XDemonCrown.bonus(XDemonCrown.gear(s_on.actor(8))) - b2_main) < 1e-4,
		[s_on.flags.get(XDemonCrown.SEQ_FLAG), XDemonCrown.bonus(XDemonCrown.gear(s_on.actor(1)))])
	s_on.map_id = 162
	s_on.flags[XYunshangOrders.ORIGIN_FLAG] = 57
	XDemonCrown.begin(s_on, 539, func(): return 0.9)
	XDemonCrown.finish(s_on, 0)
	var b1_after := XDemonCrown.bonus(XDemonCrown.gear(s_on.actor(1)))
	var b2_after := XDemonCrown.bonus(XDemonCrown.gear(s_on.actor(8)))
	_check("c1.on_both_grow_and_pity", b1_after > b1_main + 0.9 and b2_after > b2_main + 0.9
		and XDemonCrown.pity_of(s_on) == 1 and int(s_on.flags.get(XDemonCrown.SEQ_FLAG, 0)) == 21,
		[b1_main, b1_after, b2_main, b2_after, XDemonCrown.pity_of(s_on)])

	# 死亡减半防 SL 照旧：1 号死亡减半后读旧备份槽 11，层数保持减半不洗掉，且再打赢从减半值起涨
	s_on.actor(1).add_state(1)
	var b1_dead := XDemonCrown.bonus(XDemonCrown.gear(s_on.actor(1)))
	_check("c1.death_halved", absf(b1_dead - b1_after * 0.5) < 0.01)
	_check("c1.death_reload_backup_keeps_half", XSave.load_slot(11)
		and absf(XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1))) - b1_dead) < 0.01
		and int(XState.current.flags.get(XDemonCrown.SEQ_FLAG, 0)) == 21)
	var s_dead := XState.current
	_win(s_dead, 1)
	_check("c1.death_grows_from_half", XDemonCrown.bonus(XDemonCrown.gear(s_dead.actor(1))) > b1_dead + 0.9
		and XDemonCrown.bonus(XDemonCrown.gear(s_dead.actor(1))) < b1_after)

	# 战斗中途强退未结算残留行（settled == false）：不跳过该序号，回来同场仍沿用原掷点与死亡记录
	_check("c1.mid_save", XSave.save(2))
	var seq_mid := int(s_dead.flags.get(XDemonCrown.SEQ_FLAG, 0))
	var b1_mid := XDemonCrown.bonus(XDemonCrown.gear(s_dead.actor(1)))
	s_dead.map_id = 162
	s_dead.flags[XYunshangOrders.ORIGIN_FLAG] = 57
	XDemonCrown.begin(s_dead, 539, func(): return 0.01)  # 开战掷中 0.01，中途死亡落盘但未 finish
	s_dead.actor(1).add_state(1)
	var b1_crash_half := XDemonCrown.bonus(XDemonCrown.gear(s_dead.actor(1)))
	_check("c1.crash_unsettled_written", absf(b1_crash_half - b1_mid * 0.5) < 0.01)
	# 强退重读槽 2：当前序号 b:seq_mid 是未结算残留行，绝不能跳过！
	_check("c1.crash_reload_keeps_seq", XSave.load_slot(2)
		and int(XState.current.flags.get(XDemonCrown.SEQ_FLAG, 0)) == seq_mid
		and absf(XDemonCrown.bonus(XDemonCrown.gear(XState.current.actor(1))) - b1_crash_half) < 0.01,
		[XState.current.flags.get(XDemonCrown.SEQ_FLAG), seq_mid])
	var s_resume := XState.current
	s_resume.map_id = 162
	s_resume.flags[XYunshangOrders.ORIGIN_FLAG] = 57
	var crowns_before := XDemonCrown.owned(s_resume).size()
	XDemonCrown.begin(s_resume, 539, func(): return 0.99)  # 故意传 0.99：仍沿用原 0.01 掷点，必掉！
	s_resume.actor(1).add_state(1)  # 同一次死亡不再二次减半
	s_resume.actor(1).remove_state(1)
	s_resume.actor(1).hp = s_resume.actor(1).mhp
	XDemonCrown.finish(s_resume, 0)
	_check("c1.crash_reuses_roll_and_death", XDemonCrown.owned(s_resume).size() == crowns_before + 1
		and XDemonCrown.bonus(XDemonCrown.gear(s_resume.actor(1))) > b1_crash_half + 0.9
		and int(s_resume.flags.get(XDemonCrown.SEQ_FLAG, 0)) == seq_mid + 1)

	# 卖出移除防 SL 照旧：卖掉 8 号的头顶再读槽 11，8 号头顶照旧移除
	_equip(s_resume, s_resume.actor(8), null)
	var to_sell: Dictionary = s_resume.gear.filter(func(e): return XDemonCrown.is_gear(e) and XDemonCrown.bonus(e) > 15.0).back()
	_check("c1.sell_removed", s_resume.lose_gear(to_sell, true))
	_check("c1.sell_reload_stays_removed", XSave.load_slot(11) and XDemonCrown.gear(XState.current.actor(8)).is_empty())

	# 非压缩旧账本（COMPACT=false，无 battlesDone）：同样正确识别已结算水位并对齐
	_use_dir("c1_noncompact")
	XDemonCrown.COMPACT = false
	XDemonCrown.SEQ_CATCHUP = true
	var sn := _make_xiyou()
	_equip(sn, sn.actor(1), _grant_crown(sn))
	_check("c1.nc_save0", XSave.save(1))
	_win(sn, 5)
	_check("c1.nc_reload_aligns", XSave.load_slot(1) and int(XState.current.flags.get(XDemonCrown.SEQ_FLAG, 0)) == 5)
	XDemonCrown.COMPACT = true

	# 天启篇隔离：SEQ_CATCHUP 不介入天启档
	_use_dir("c1_tianqi")
	XTianqi.JOIN_GIFTS = false
	var tq := Kit.new_game()
	tq.map_id = 4
	for a in tq.battle_members():
		a._lv = 60
		a.refresh_passive()
		a.recover_all()
	_equip(tq, tq.battle_members()[0], _grant_crown(tq))
	_check("c1.tq_save0", XSave.save(1))
	for i in 3:
		XDemonCrown.begin(tq, 3, func(): return 0.5)
		XDemonCrown.finish(tq, 0)
	_check("c1.tq_no_catchup", XSave.load_slot(1) and int(XState.current.flags.get(XDemonCrown.SEQ_FLAG, 0)) == 0)


func _run() -> void:
	_root = OS.get_user_data_dir().path_join("test_t745_crown_%d" % OS.get_process_id())
	_check("test_mode_off", not XTestMode.unlocked() and not XTestMode.enabled())
	_test_star_warehouse()
	_test_orphan_migration()
	_test_save_transfer()
	_test_tianqi_and_rollback()
	_test_seq_catchup_c1()
	XDemonCrown.CROSS_SAVE_FIX = true
	XDemonCrown.SEQ_CATCHUP = true
	XDemonCrown.COMPACT = true
	XDemonCrown.path_override = ""
	XDemonCrown.forget_ledger()
	XStarWarehouse.path_override = ""
	XStarWarehouse._loaded_path = "<unloaded>"
	XSave.dir_override = ""
	XSaveSeal.ENABLED = true
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
