extends Node
## 【小A·T674】天启篇 2H 宝珠共鸣停用旧终伤加成（XOrbs.TIANQI_NO_SET_DMG）与宝珠坊套装图谱说明更新：
## 一、天启篇默认（TIANQI_NO_SET_DMG = true）：
##     - 集齐 2 件／3 件套装时 active_sets 仍识别套装名与阶位，但 general 归 0；general_set 返回 {}；
##     - XDamage.orb_set_multiplier 恒返回 1.0；实际伤害结算（无论 CAP_NINE 开或关）orb-sets 写进终伤池的量为 0；
##     - 单颗 2G 新表元素伤与属性加成照常生效；
##     - XOrbShop 套装图谱列表页、详情页、当前配装页均改用新说明，不再出现旧终伤倍率文案。
## 二、独立回退开关（XOrbs.TIANQI_NO_SET_DMG = false）：
##     - 天启篇立即恢复旧共鸣终伤（3 件五阶 +50%、orb_set_multiplier = 1.5、XOrbShop 恢复原句）；
##     - 与 XTianqiOrbs.TABLE 相互独立，互不干扰。
## 三、西游档（XTianqi.active == false）零改动：
##     - TIANQI_NO_SET_DMG = true 下西游档 active_sets/general_set/orb_set_multiplier/最终伤害独立乘区与 XOrbShop 文案全部原样。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DAGGER := 972
const FIRE5 := 2956      # 烈焰·归真（族 1，武器孔）
const THUNDER5 := 2971   # 雷霆·归真（族 4，武器孔）
const MIND5 := 3026      # 灵慧·归真（族 15，武器孔）
const EARTH5 := 2966     # 厚土·归真（族 3，武器孔）
const GUARD5 := 3001     # 玄甲·归真（族 10，防具孔）
const LIFE5 := 3006      # 长生·归真（族 11，防具孔）

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1000))


func _frames(n := 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _make_weapon(s: XState, tag: String, gems: Array) -> Dictionary:
	var g := XGear.create("weapon", DAGGER, s)
	g["instanceId"] = "t674_" + tag
	g["augmentSlots"] = []
	for _i in gems.size():
		g.augmentSlots.append(XOrbs.WEAPON_TYPE)
	XOrbs.ensure(g)
	for i in gems.size():
		var id := int(gems[i])
		s.gain_item(id, 1)
		XOrbs.apply(g, XDB.rec("Items", id), i, s)
	return g


func _make_armor(s: XState, tag: String, gems: Array) -> Dictionary:
	var g := XActor.make_equip("armor", 4184)
	g["instanceId"] = "t674_a_" + tag
	g["augmentSlots"] = []
	for _i in gems.size():
		g.augmentSlots.append(XOrbs.ARMOR_TYPE)
	XOrbs.ensure(g)
	for i in gems.size():
		var id := int(gems[i])
		s.gain_item(id, 1)
		XOrbs.apply(g, XDB.rec("Items", id), i, s)
	return g


func _equip_weapon(a: XActor, g: Dictionary) -> void:
	var slot := a.equip_slots().find(1)
	if slot < 0:
		slot = 0
	a.equips[slot] = g
	a.refresh_passive()
	a.param_mark_dirty()


func _equip_armor(a: XActor, g: Dictionary) -> void:
	var slot := a.equip_slots().find(int(g.get("etypeId", 4)))
	if slot < 0:
		slot = mini(2, a.equips.size() - 1)
	a.equips[slot] = g
	a.refresh_passive()
	a.param_mark_dirty()


func _orb_hook_bonus(res: Dictionary) -> float:
	var trace: Array = res.get("moduleTrace", [])
	return XTianqiLedger.hook_bonus(trace, "orb-sets")


func _pick_shop(shop: XOrbShop, label: String) -> bool:
	var rows: Array = shop.tree.rows if shop.tree != null else shop.choice.rows
	var idx := rows.find_custom(func(r): return str(r.label) == label)
	if idx < 0:
		return false
	if shop.tree != null:
		shop.tree.index = idx
		shop.tree.ok()
	else:
		shop.choice.index = idx
		shop.choice.ok()
	return true


func _collect_set_pages(tq := true) -> Dictionary:
	var prev_skin := XSkinMenuTreePage.ENABLED
	XSkinMenuTreePage.ENABLED = false
	var shop := XOrbShop.new()
	add_child(shop)
	await _frames(2)
	var ok1 := _pick_shop(shop, "共鸣图谱与当前配装" if tq else "套装图谱与当前配装")
	await _frames(2)
	var list_info: Array = shop.log[-1].info.duplicate() if ok1 and not shop.log.is_empty() else []
	var cfg := XOrbs.config()
	var s0: Dictionary = cfg.sets[0]
	var s0_label := str(s0.name) + "：" + "／".join(s0.families.map(func(f): return str(cfg.families[int(f)].name)))
	var ok2 := _pick_shop(shop, s0_label)
	await _frames(2)
	var detail_info: Array = shop.log[-1].info.duplicate() if ok2 and not shop.log.is_empty() else []
	var ok3 := _pick_shop(shop, "查看当前队伍此共鸣" if tq else "查看当前队伍此套装")
	await _frames(2)
	var party_info: Array = shop.log[-1].info.duplicate() if ok3 and not shop.log.is_empty() else []
	shop.queue_free()
	await _frames(2)
	XSkinMenuTreePage.ENABLED = prev_skin
	return {
		"ok": ok1 and ok2 and ok3,
		"list": "\n".join(list_info),
		"detail": "\n".join(detail_info),
		"party": "\n".join(party_info),
	}


func _run() -> void:
	var prev_no_set := XOrbs.TIANQI_NO_SET_DMG
	var prev_orb_sets := XTianqiOrbSets.ENABLED
	var prev_table := XTianqiOrbs.TABLE
	var prev_cap := XTianqiLedger.CAP_NINE
	var prev_split := XTianqiLedger.SPLIT_CAPS
	var prev_pool := XTianqiLedger.POOL_ORB
	XOrbs.TIANQI_NO_SET_DMG = true
	XTianqiOrbSets.ENABLED = false  # T764 上线后默认显示十套共鸣文案；本 T674 专项在关闭十套共鸣回退态下验旧终伤归零与 T674 占位文案
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.clear_cache()

	# ---- 一、天启篇默认：停用旧共鸣终伤 ----
	var s := Kit.new_game("jianxian")
	XState._become_current(s)
	var a: XActor = s.members()[0]
	var e := XEnemy.new()
	e.setup(1, 1, 100.0)
	var skill := XDB.rec("Skills", 1)

	var tq_cfg := XOrbs.config()
	var tq_set0_name := str(tq_cfg.sets[0].name)
	var tq_set3_name := str(tq_cfg.sets[3].name)
	var tq_tier5_name := str(tq_cfg.tiers[4])

	# 2 件焚雷（烈焰 + 雷霆）
	var w2 := _make_weapon(s, "fenlei2", [FIRE5, THUNDER5])
	_equip_weapon(a, w2)
	var sets2 := XOrbs.active_sets(a.equips)
	_check("tq_2pc_active_detected_zero_general",
		sets2.size() == 1 and str(sets2[0].name) == tq_set0_name and int(sets2[0].pieces) == 2 and int(sets2[0].rank) == 5 and int(sets2[0].general) == 0,
		sets2)
	_check("tq_2pc_general_set_empty", XOrbs.general_set(a.equips).is_empty(), XOrbs.general_set(a.equips))
	_check("tq_2pc_multiplier_1", is_equal_approx(XDamage.orb_set_multiplier(skill, a), 1.0), XDamage.orb_set_multiplier(skill, a))

	# 3 件焚雷（烈焰 + 雷霆 + 灵慧）＋ 3 件坤岳（防具玄甲 + 长生，另加厚土不冲突）
	var w3 := _make_weapon(s, "fenlei3", [FIRE5, THUNDER5, MIND5])
	var ar := _make_armor(s, "kunyue2", [GUARD5, LIFE5])
	_equip_weapon(a, w3)
	_equip_armor(a, ar)
	var sets3 := XOrbs.active_sets(a.equips)
	var fenlei := sets3.filter(func(x): return str(x.name) == tq_set0_name)
	var kunyue := sets3.filter(func(x): return str(x.name) == tq_set3_name)
	_check("tq_3pc_sets_zero_general",
		fenlei.size() == 1 and int(fenlei[0].pieces) == 3 and int(fenlei[0].general) == 0
		and kunyue.size() == 1 and int(kunyue[0].pieces) == 2 and int(kunyue[0].general) == 0,
		sets3)
	_check("tq_3pc_general_set_empty", XOrbs.general_set(a.equips).is_empty(), XOrbs.general_set(a.equips))
	_check("tq_3pc_multiplier_1", is_equal_approx(XDamage.orb_set_multiplier(skill, a), 1.0), XDamage.orb_set_multiplier(skill, a))

	# 实际伤害结算（分别验 CAP_NINE = true 与拆顶 CAP_NINE = false）
	XTianqiLedger.POOL_ORB = true
	XTianqiLedger.CAP_NINE = true
	var d_on_cap := XDamage.calculate(skill, a, e, {"critical": false, "variance": 0.0})
	XTianqiLedger.CAP_NINE = false
	XTianqiLedger.SPLIT_CAPS = true
	var d_on_uncap := XDamage.calculate(skill, a, e, {"critical": false, "variance": 0.0})
	_check("tq_calc_orb_bonus_zero_cap_on", is_equal_approx(_orb_hook_bonus(d_on_cap), 0.0), _orb_hook_bonus(d_on_cap))
	_check("tq_calc_orb_bonus_zero_cap_off", is_equal_approx(_orb_hook_bonus(d_on_uncap), 0.0), _orb_hook_bonus(d_on_uncap))

	# 单颗 2G 宝珠效果照常生效（烈焰归真元素增幅 +10%）
	var stat_w: Array = a.stat_equips().filter(func(eq): return str(eq.get("instanceId", "")) == "t674_fenlei3")
	var fire_amp := float(stat_w[0].get("_tq_orb_amp", {}).get("2", 0.0)) if not stat_w.is_empty() else -1.0
	_check("tq_single_orb_2g_still_active", is_equal_approx(fire_amp, 0.1), fire_amp)

	# 宝珠坊套装图谱说明（天启篇新文案）
	var ui_tq := await _collect_set_pages()
	_check("tq_ui_nav_ok", bool(ui_tq.ok), ui_tq)
	var list_flat := str(ui_tq.list).replace("\n", "")
	var detail_flat := str(ui_tq.detail).replace("\n", "")
	_check("tq_ui_list_new_text",
		list_flat.contains("共鸣暂未生效；单颗宝珠加成照常生效") and not list_flat.contains("全部伤害加成"),
		ui_tq.list)
	_check("tq_ui_detail_new_text",
		detail_flat.contains("全身镶嵌其中 2 种或 3 种，激活共鸣")
		and detail_flat.contains("共鸣暂未生效")
		and detail_flat.contains("单颗宝珠加成照常生效")
		and not detail_flat.contains("全部伤害") and not detail_flat.contains("×(1＋"),
		ui_tq.detail)
	_check("tq_ui_party_new_text",
		str(ui_tq.party).contains("3 件 %s（共鸣效果重做中）" % tq_tier5_name) and not str(ui_tq.party).contains("全部伤害×"),
		ui_tq.party)

	# ---- 二、独立回退开关（TIANQI_NO_SET_DMG = false）----
	XOrbs.TIANQI_NO_SET_DMG = false
	_check("rollback_disabled_flag_false", not XOrbs.tianqi_set_dmg_disabled(s))
	var rb_sets := XOrbs.active_sets(a.equips)
	var rb_g := XOrbs.general_set(a.equips)
	_check("rollback_restores_general_50",
		not rb_g.is_empty() and str(rb_g.name) == tq_set0_name and int(rb_g.general) == 50
		and rb_sets.any(func(x): return str(x.name) == tq_set0_name and int(x.general) == 50),
		[rb_g, rb_sets])
	_check("rollback_restores_multiplier_1_5", is_equal_approx(XDamage.orb_set_multiplier(skill, a), 1.5), XDamage.orb_set_multiplier(skill, a))
	XTianqiLedger.CAP_NINE = false
	XTianqiLedger.SPLIT_CAPS = true
	var d_rb_uncap := XDamage.calculate(skill, a, e, {"critical": false, "variance": 0.0})
	_check("rollback_restores_final_add_0_5",
		is_equal_approx(_orb_hook_bonus(d_rb_uncap), 0.5) and float(d_rb_uncap.value) > float(d_on_uncap.value),
		[_orb_hook_bonus(d_rb_uncap), d_rb_uncap.value, d_on_uncap.value])
	var ui_rb := await _collect_set_pages()
	_check("rollback_ui_restores_legacy_text",
		str(ui_rb.list).contains("全部伤害加成") and str(ui_rb.detail).contains("3件：全部伤害 ×(1＋10／15／25／35／50%)")
		and str(ui_rb.party).contains("3 件 %s，全部伤害×1.50" % tq_tier5_name),
		ui_rb)

	# 与 XTianqiOrbs.TABLE 独立性验证
	XOrbs.TIANQI_NO_SET_DMG = true
	XTianqiOrbs.TABLE = false
	XTianqiOrbs.clear_cache()
	_check("independent_from_table_off",
		XOrbs.tianqi_set_dmg_disabled(s) and XOrbs.general_set(a.equips).is_empty()
		and is_equal_approx(XDamage.orb_set_multiplier(skill, a), 1.0),
		[XOrbs.tianqi_set_dmg_disabled(s), XOrbs.general_set(a.equips)])
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.clear_cache()

	# ---- 三、西游档零改动（TIANQI_NO_SET_DMG 仍为 true）----
	var sx := XState.new_game(0, 1, [])
	XState._become_current(sx)
	var ax: XActor = sx.members()[0]
	var wx := _make_weapon(sx, "xiyou_fenlei3", [FIRE5, THUNDER5, MIND5])
	_equip_weapon(ax, wx)
	_check("xiyou_not_disabled", not XTianqi.active(sx) and not XOrbs.tianqi_set_dmg_disabled(sx))
	var xg := XOrbs.general_set(ax.equips)
	_check("xiyou_general_set_50",
		not xg.is_empty() and str(xg.name) == "焚雷" and int(xg.pieces) == 3 and int(xg.general) == 50,
		xg)
	_check("xiyou_multiplier_1_5", is_equal_approx(XDamage.orb_set_multiplier(skill, ax), 1.5), XDamage.orb_set_multiplier(skill, ax))
	var dx := XDamage.calculate(skill, ax, e, {"critical": false, "variance": 0.0})
	var x_trace: Array = dx.get("moduleTrace", [])
	var x_mul := 0.0
	for tr in x_trace:
		if str(tr.get("module", "")) == "orb-sets":
			for op in tr.get("ops", []):
				if str(op.get("op", "")) == "mul" and str(op.get("field", "")) == "finalMultiplier":
					x_mul = float(op.get("value", 0.0))
	_check("xiyou_damage_mul_1_5", is_equal_approx(x_mul, 1.5), x_trace)
	var ui_xy := await _collect_set_pages(false)
	_check("xiyou_ui_unchanged",
		bool(ui_xy.ok) and str(ui_xy.list).contains("全部伤害加成，镶嵌后实时生效")
		and str(ui_xy.detail).contains("2件：全部伤害 ×(1＋5／10／15／20／30%)")
		and str(ui_xy.detail).contains("3件：全部伤害 ×(1＋10／15／25／35／50%)")
		and str(ui_xy.party).contains("3 件 归真，全部伤害×1.50"),
		ui_xy)

	# 恢复全部开关与清理音频播放器
	XOrbs.TIANQI_NO_SET_DMG = prev_no_set
	XTianqiOrbSets.ENABLED = prev_orb_sets
	XTianqiOrbs.TABLE = prev_table
	XTianqiOrbs.clear_cache()
	XTianqiLedger.CAP_NINE = prev_cap
	XTianqiLedger.SPLIT_CAPS = prev_split
	XTianqiLedger.POOL_ORB = prev_pool
	for pl in XSound._players:
		if is_instance_valid(pl):
			pl.stop()
			pl.stream = null
	await get_tree().create_timer(0.2, true, false, true).timeout
	await _frames(2)

	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
