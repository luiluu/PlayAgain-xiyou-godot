extends Node
## 【小A·T844】圣诞活动装备可出售换锻造锤（D476）＋面板上调一档与老存档迁移（D477）必挂专项。
## 覆盖：
## 1. D476 出售：18 件全部圣诞装备（商店 12 件、见面礼、四只坐骑、灵影、红袜子）在西游档单件出售换锻造锤（2867），
##    不给金钱；按实际品质计锤（史诗 1／传说 2／不朽 3／神话 5，含词条掷出品质上浮）；
## 2. 限购防刷：商店件卖后不能重买，见面礼件卖后仍算已有；
## 3. 确认框与批量隔离：XShop 旧页与 XSkinShopPage 新页均只在不朽／神话弹确认（默认「取消」，文案含锻造锤数），
##    史诗／传说直接卖出；一键出售、挂机自动卖出、多选批量出售均不卷入圣诞装备；
## 4. 灵影卖出不退雪橇和麋鹿王；成就「驯鹿成群」「熟客」卖出不撤；红袜子卖出后记离档、冷读不补发；
## 5. 星级仓库取出后照样可卖且吃到新面板；喂养法宝仍被拒；天启篇完全隔离（零改动）；
## 6. D477 面板上调：18 件在 50/60/70/80/99 级实测面板均 ≥ 对标游戏装备且 ≥ 改前面板；西游档其他装备零变化；
##    老存档（v0）读档迁移前写备份、叠加差值保留词条强化、幂等、且开关回滚无损恢复。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const HAMMER := XXmasGear.SELL_HAMMER_ID
var results: Array = []
var kit: Kit


class _IdleMapHost:
	extends Node
	var player := true
	var busy := false
	var _in_battle := false
	var _menu_open := false
	var _s4_transform_running := false
	var transfer_page = null
	var toasts: Array = []
	func scene_page_open() -> bool:
		return false
	func toast(msg: String) -> void:
		toasts.append(msg)


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, detail = null) -> bool:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(1000))
	return ok


func _all_bases() -> Array:
	var out := []
	for b in XXmas.ALL_WEAPON_IDS:
		out.append(["weapon", int(b)])
	for b in XXmas.ALL_ARMOR_IDS:
		out.append(["armor", int(b)])
	return out


func _slot_of(a: XActor, etype: int) -> int:
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			return i
	return -1


## 1. 每个品质（史诗 1、传说 2、不朽 3、神话 5）卖一件得对应锤子数，含词条上浮按实际品质算，全部 18 件均可卖、不给金钱
func _test_sell_all_qualities_and_upfloat() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var gold0 := xy.gold
	var h0 := xy.item_count(HAMMER)

	# 四档基线品质各卖一件（固定 meta.quality 以免随机词条干扰基准档位检验）
	var tier_cases := [
		["epic_dog", "armor", XXmas.ARMOR_MOUNT_DOG, XXmasGear.Q_EPIC, 1],
		["legend_hat", "armor", XXmas.ARMOR_HAT, XXmasGear.Q_LEGEND, 2],
		["immortal_tree", "weapon", XXmas.WEAPON_TREE, XXmasGear.Q_IMMORTAL, 3],
		["myth_spirit", "armor", XXmas.ARMOR_MOUNT_SPIRIT, XXmasGear.Q_MYTH, 5],
	]
	var expected_add := 0
	for tc in tier_cases:
		var it := XXmasGear.grant(xy, str(tc[1]), int(tc[2]))
		XItemMarks.toggle_lock(xy, it)
		it["meta"]["quality"] = str(int(tc[3]))
		var before_h := xy.item_count(HAMMER)
		var can := XItemMarks.can_sell(it)
		var r := XItemMarks.sell_rewards(it)
		var p := XItemMarks.selling_price(it)
		XItemMarks.sell(xy, it, 1)
		var gained := xy.item_count(HAMMER) - before_h
		expected_add += int(tc[4])
		_check("sell_tier_" + str(tc[0]), can and p == 0 and int(r.items.get(HAMMER, 0)) == int(tc[4])
			and gained == int(tc[4]) and not xy.gear.has(it) and xy.gold == gold0,
			[can, p, r, gained, xy.gold - gold0])
	_check("sell_four_tiers_total", xy.item_count(HAMMER) - h0 == expected_add and expected_add == 11, [xy.item_count(HAMMER) - h0, expected_add])

	# 词条掷出品质上浮：史诗底件（雪橇犬）实际品质升到传说/不朽/神话（含 JSON float 15.0）按实际品质给 2/3/5 把
	var float_cases := [
		["up_legend", 6, 2],
		["up_immortal", 8, 3],
		["up_myth_int", 14, 5],
		["up_myth_float", 15.0, 5],
	]
	for fc in float_cases:
		var dog := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_DOG)
		XItemMarks.toggle_lock(xy, dog)
		dog["meta"]["quality"] = fc[1]
		var bh := xy.item_count(HAMMER)
		XItemMarks.sell(xy, dog, 1)
		_check("sell_upfloat_" + str(fc[0]), xy.item_count(HAMMER) - bh == int(fc[2]) and not xy.gear.has(dog),
			[fc, xy.item_count(HAMMER) - bh])

	# 全部 18 件圣诞装备都能卖且产出与实际品质一致
	var all_ok := true
	var bad := []
	for kb in _all_bases():
		var it := XXmasGear.grant(xy, str(kb[0]), int(kb[1]))
		XItemMarks.toggle_lock(xy, it)
		var want := XXmasGear.sell_hammers(it)
		var bh := xy.item_count(HAMMER)
		if not XItemMarks.can_sell(it) or want <= 0:
			all_ok = false
			bad.append([kb, "cant_sell", want])
			continue
		XItemMarks.sell(xy, it, 1)
		if xy.item_count(HAMMER) - bh != want or xy.gear.has(it):
			all_ok = false
			bad.append([kb, want, xy.item_count(HAMMER) - bh])
	_check("sell_all_18_items", all_ok and xy.gold == gold0, bad)

	# 重复对已卖出（不在背包）的实例调 sell 绝不刷锤
	var ghost := XXmasGear.create(xy, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	var bh_ghost := xy.item_count(HAMMER)
	XItemMarks.sell(xy, ghost, 1)
	_check("sell_not_in_bag_rejected", xy.item_count(HAMMER) == bh_ghost)


## 2. 商店装备卖了不能重买；见面礼卖了照旧算已有且不能在商店重买
func _test_shop_no_rebuy_and_welcome_gift() -> void:
	XXmas.TODAY_OVERRIDE = "2026-12-25"
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	XXmas.add_wine(xy, 2000)

	# 商店买天灾圣诞树 -> 解锁卖出 -> 再买被拒（sold_out，限购 1 未清）
	var b1 := XXmasShop.buy(xy, "weapon:4101")
	var tree: Dictionary = b1.get("item", {})
	XItemMarks.toggle_lock(xy, tree)
	var h_before := xy.item_count(HAMMER)
	var want_tree := XXmasGear.sell_hammers(tree)
	XItemMarks.sell(xy, tree, 1)
	var b2 := XXmasShop.buy(xy, "weapon:4101")
	_check("shop_sold_cannot_rebuy", bool(b1.ok) and xy.item_count(HAMMER) - h_before == want_tree
		and XXmasShop.left(xy, "weapon:4101") == 0 and XXmasShop.bought(xy, "weapon:4101") == 1
		and not bool(b2.ok) and str(b2.why) == "sold_out", [b1.get("ok"), b2, XXmasShop.left(xy, "weapon:4101")])

	# 见面礼：领到后可卖出得锤，但商店里仍算已有（left==0，不能重买）
	var wg := XXmasShop.claim_welcome_gift(xy, 1, false)
	var wg_item: Dictionary = wg.get("item", {})
	var wg_key := str(wg.get("key", ""))
	XItemMarks.toggle_lock(xy, wg_item)
	var h_wg0 := xy.item_count(HAMMER)
	var want_wg := XXmasGear.sell_hammers(wg_item)
	XItemMarks.sell(xy, wg_item, 1)
	var rebuy_wg := XXmasShop.buy(xy, wg_key, 1)
	_check("welcome_gift_sellable_no_rebuy", bool(wg.ok) and XXmasGear.is_welcome_gift(wg_item)
		and xy.item_count(HAMMER) - h_wg0 == want_wg and not xy.gear.has(wg_item)
		and XXmasShop.welcome_gift_claimed(xy) and XXmasShop.left(xy, wg_key) == 0
		and not bool(rebuy_wg.ok) and str(rebuy_wg.why) == "sold_out",
		[wg_key, xy.item_count(HAMMER) - h_wg0, rebuy_wg])
	XXmas.reset_clock_overrides()


## 3. 确认框只在不朽／神话出（旧版 XShop 与新版 XSkinShopPage 均验证）；批量／一键／挂机自动卖不卷入
func _test_shop_confirm_and_batch_exclusion() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var old_force := XUiSkin.FORCE
	XUiSkin.FORCE = false  # 先测旧版经典商店（西游档默认）

	var dog := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_DOG)
	var hat := XXmasGear.grant(xy, "armor", XXmas.ARMOR_HAT)
	var tree := XXmasGear.grant(xy, "weapon", XXmas.WEAPON_TREE)
	var spirit := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	for it in [dog, hat, tree, spirit]:
		XItemMarks.toggle_lock(xy, it)
	# 固定品质确保不因词条随机上浮影响低／高档确认分界
	dog["meta"]["quality"] = str(XXmasGear.Q_EPIC)
	hat["meta"]["quality"] = str(XXmasGear.Q_LEGEND)
	tree["meta"]["quality"] = str(XXmasGear.Q_IMMORTAL)
	spirit["meta"]["quality"] = str(XXmasGear.Q_MYTH)

	var shop := XShop.new()
	shop.setup([], false)
	add_child(shop)

	# 辅助：选中背包某件进入出售列表 -> 按确定（进数量窗）-> 再按确定（触发卖出或弹确认）
	var sell_try := func(cat_idx: int, target: Dictionary) -> void:
		shop._mode = "sell"
		shop._cat = cat_idx
		shop._drop_cache()
		var list := shop._sell_data()
		var idx := -1
		for i in list.size():
			if is_same(list[i].rec, target):
				idx = i
				break
		shop._sell_index = idx
		shop._ok()  # sell -> number
		shop._ok()  # number -> trade or confirm

	# 3a. 史诗（雪橇犬）不弹确认直接卖得 1 锤
	var h0 := xy.item_count(HAMMER)
	sell_try.call(3, dog)  # cat 3 = armor
	_check("confirm_skip_epic", shop._mode == "sell" and not xy.gear.has(dog) and xy.item_count(HAMMER) == h0 + 1,
		[shop._mode, xy.item_count(HAMMER) - h0])

	# 3b. 传说（帽子）不弹确认直接卖得 2 锤
	var h1 := xy.item_count(HAMMER)
	sell_try.call(3, hat)
	_check("confirm_skip_legend", shop._mode == "sell" and not xy.gear.has(hat) and xy.item_count(HAMMER) == h1 + 2,
		[shop._mode, xy.item_count(HAMMER) - h1])

	# 3c. 不朽（天灾圣诞树）弹确认框，默认光标在「取消」（3），含「出售后可得锻造锤×3，确定出售？」；点取消不卖，点确认卖得 3 锤
	var h2 := xy.item_count(HAMMER)
	sell_try.call(2, tree)  # cat 2 = weapon
	var rows_im := shop.confirm_rows()
	var popped_im := shop._mode == "confirm" and shop._confirm_kind == "xmas_sell" and shop._confirm == 3 \
		and str(rows_im[1][0]) == "出售后可得锻造锤×3，确定出售？" and xy.gear.has(tree) and xy.item_count(HAMMER) == h2
	shop._ok()  # 默认在取消（3）→ 取消不卖
	var cancel_ok := shop._mode == "sell" and xy.gear.has(tree) and xy.item_count(HAMMER) == h2
	sell_try.call(2, tree)
	shop._confirm = 2  # 选「确认出售」
	shop._ok()
	var confirm_im_ok := shop._mode == "sell" and not xy.gear.has(tree) and xy.item_count(HAMMER) == h2 + 3
	_check("confirm_immortal_flow", popped_im and cancel_ok and confirm_im_ok, [popped_im, cancel_ok, confirm_im_ok, rows_im])

	# 3d. 神话（灵影）弹确认框，含「出售后可得锻造锤×5，确定出售？」；ESC 取消不卖，确认卖得 5 锤
	var h3 := xy.item_count(HAMMER)
	sell_try.call(3, spirit)
	var rows_my := shop.confirm_rows()
	var popped_my := shop._mode == "confirm" and shop._confirm_kind == "xmas_sell" and shop._confirm == 3 \
		and str(rows_my[1][0]) == "出售后可得锻造锤×5，确定出售？" and xy.gear.has(spirit)
	shop._cancel()
	var esc_ok := shop._mode == "sell" and xy.gear.has(spirit) and xy.item_count(HAMMER) == h3
	sell_try.call(3, spirit)
	shop._confirm = 2
	shop._ok()
	var confirm_my_ok := shop._mode == "sell" and not xy.gear.has(spirit) and xy.item_count(HAMMER) == h3 + 5
	_check("confirm_myth_flow", popped_my and esc_ok and confirm_my_ok, [popped_my, esc_ok, confirm_my_ok, rows_my])

	# 3e. 词条上浮到不朽的史诗底件也必须弹确认框
	var up_dog := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_DOG)
	XItemMarks.toggle_lock(xy, up_dog)
	up_dog["meta"]["quality"] = str(XXmasGear.Q_IMMORTAL)
	var h4 := xy.item_count(HAMMER)
	sell_try.call(3, up_dog)
	var popped_up := shop._mode == "confirm" and shop._confirm_kind == "xmas_sell" and str(shop.confirm_rows()[1][0]).contains("×3")
	shop._confirm = 2
	shop._ok()
	_check("confirm_upfloated_immortal", popped_up and not xy.gear.has(up_dog) and xy.item_count(HAMMER) == h4 + 3)

	# 3f. 批量／多选／一键出售／挂机自动卖出均不卷入活动装备（即使已解锁）
	var batch_dog := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_DOG)
	var batch_hat := XXmasGear.grant(xy, "armor", XXmas.ARMOR_HAT)
	XItemMarks.toggle_lock(xy, batch_dog)
	XItemMarks.toggle_lock(xy, batch_hat)
	batch_dog["meta"]["quality"] = str(XXmasGear.Q_EPIC)
	batch_hat["meta"]["quality"] = str(XXmasGear.Q_LEGEND)
	var can_mark_any := XShop.can_mark(batch_dog) or XShop.can_mark(batch_hat)
	var onekey_res := XItemMarks.onekey_sell(xy, 3)  # 史诗档一键出售
	var onekey_res2 := XItemMarks.onekey_sell(xy, 4)  # 传说档一键出售
	var safe_p := XSafeSell.plan(xy, -1)
	var legacy_all := []
	for q in 16:
		legacy_all.append(q)
	var legacy_list := XItemMarks.sellable_gear(xy, legacy_all, true)
	_check("batch_onekey_excludes_xmas", not can_mark_any
		and xy.gear.has(batch_dog) and xy.gear.has(batch_hat)
		and not (safe_p.sell as Array).has(batch_dog) and not (safe_p.sell as Array).has(batch_hat)
		and not legacy_list.has(batch_dog) and not legacy_list.has(batch_hat),
		[can_mark_any, onekey_res, onekey_res2])

	# 3g. 说明卡显示出售可得锻造锤而非「无法出售给普通商店」
	var card_rows := XHelpCard.detail_rows(batch_hat, XHelpCard.WIDTH)
	var has_hammer_price := card_rows.any(func(r): return str(r[0]).contains("出售价格：锻造锤×2"))
	var has_cannot_sell := card_rows.any(func(r): return str(r[0]).contains("无法出售"))
	_check("help_card_shows_hammer_price", has_hammer_price and not has_cannot_sell, card_rows.slice(maxi(0, card_rows.size() - 5)))

	# 3g2. P3-1：经典商店左栏分类重绘仅给 xmas_sell，普通多选 multi 保持原样（不画分类栏与分类滚动箭头）
	shop._cat_top = 1
	shop._mode = "confirm"
	shop._confirm_kind = "multi"
	shop._refresh()
	var multi_not_cats := not shop.cmd_win.up_arrow and not shop.cmd_win.down_arrow
	shop._confirm_kind = "xmas_sell"
	shop._refresh()
	var xmas_is_cats := shop.cmd_win.up_arrow
	_check("p3_1_classic_shop_cats_only_for_xmas_sell", multi_not_cats and xmas_is_cats,
		[multi_not_cats, xmas_is_cats])

	# 3g3. P2-4：锻造锤堆叠上限 9999——扣装备前先校验能否完整收下标示数量，收不下保留装备并弹游戏提示
	var cap_max := XState.item_max(HAMMER)
	var cur_h := xy.item_count(HAMMER)
	if cur_h > 0:
		xy.gain_item(HAMMER, -cur_h)
	xy.gain_item(HAMMER, cap_max - 1)  # 现有 9998 把
	var cap_spirit := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	var cap_dog := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_DOG)
	var cap_hat := XXmasGear.grant(xy, "armor", XXmas.ARMOR_HAT)
	for it in [cap_spirit, cap_dog, cap_hat]:
		XItemMarks.toggle_lock(xy, it)
	cap_spirit["meta"]["quality"] = str(XXmasGear.Q_MYTH)
	cap_dog["meta"]["quality"] = str(XXmasGear.Q_EPIC)
	cap_hat["meta"]["quality"] = str(XXmasGear.Q_LEGEND)

	# 底层 XItemMarks.sell：9998 把时卖神话(5)必须拒绝，保留装备、锤数不动
	XItemMarks.sell(xy, cap_spirit, 1)
	var direct_blocked := xy.gear.has(cap_spirit) and xy.item_count(HAMMER) == cap_max - 1

	# 商店 UI（经典页）：9998 把时尝试卖神话(5)与传说(2)均被拒、保留装备、弹提示，卖史诗(1)刚好到 9999 成功
	XToast.shown.clear()
	sell_try.call(3, cap_spirit)
	var ui_myth_blocked := shop._mode == "sell" and xy.gear.has(cap_spirit) and xy.item_count(HAMMER) == cap_max - 1 \
		and XToast.shown.any(func(t): return str(t).contains("锻造锤") and str(t).contains("×5"))
	XToast.shown.clear()
	sell_try.call(3, cap_hat)
	var ui_legend_blocked := shop._mode == "sell" and xy.gear.has(cap_hat) and xy.item_count(HAMMER) == cap_max - 1 \
		and XToast.shown.any(func(t): return str(t).contains("锻造锤") and str(t).contains("×2"))
	# 确认窗打开后中途锤子数变满，点「确认出售」也必须二次兜底拦截并保留装备
	xy.gain_item(HAMMER, -10)  # 9988 把，允许弹确认框
	sell_try.call(3, cap_spirit)
	var opened_confirm := shop._mode == "confirm" and shop._confirm_kind == "xmas_sell"
	xy.gain_item(HAMMER, 10)  # 回到 9998 把
	XToast.shown.clear()
	shop._confirm = 2
	shop._ok()
	var confirm_mid_blocked := opened_confirm and shop._mode == "sell" and xy.gear.has(cap_spirit) \
		and xy.item_count(HAMMER) == cap_max - 1 and XToast.shown.any(func(t): return str(t).contains("锻造锤"))
	# 9998 + 1 = 9999 刚好装得下 → 史诗允许卖出
	sell_try.call(3, cap_dog)
	var exact_fit_epic := not xy.gear.has(cap_dog) and xy.item_count(HAMMER) == cap_max
	# 9994 + 5 = 9999 刚好装得下 → 神话允许卖出
	xy.gain_item(HAMMER, -5)
	XItemMarks.sell(xy, cap_spirit, 1)
	var exact_fit_myth := not xy.gear.has(cap_spirit) and xy.item_count(HAMMER) == cap_max
	_check("p2_4_hammer_cap_9999_guard_and_notice",
		direct_blocked and ui_myth_blocked and ui_legend_blocked and confirm_mid_blocked and exact_fit_epic and exact_fit_myth,
		[direct_blocked, ui_myth_blocked, ui_legend_blocked, confirm_mid_blocked, exact_fit_epic, exact_fit_myth])
	# 清理 9999 满锤状态，免得影响后续新版皮肤商店测试
	xy.gain_item(HAMMER, -xy.item_count(HAMMER))

	remove_child(shop)
	shop.free()

	# 3h. 新版皮肤商店（XSkinShopPage）确认弹窗也完整走通，且锻造锤 9998 上限拦截同样生效
	XUiSkin.FORCE = true
	var sk_tree := XXmasGear.grant(xy, "weapon", XXmas.WEAPON_TREE)
	XItemMarks.toggle_lock(xy, sk_tree)
	sk_tree["meta"]["quality"] = str(XXmasGear.Q_IMMORTAL)
	var sshop := XShop.new()
	sshop.setup([], false)
	add_child(sshop)
	sshop._mode = "sell"
	sshop._cat = 2
	sshop._drop_cache()
	var sdata := sshop._sell_data()
	for i in sdata.size():
		if is_same(sdata[i].rec, sk_tree):
			sshop._sell_index = i
			break
	var h_sk := xy.item_count(HAMMER)
	sshop._ok()
	sshop._ok()
	var sk_dlg_ok := sshop.skin != null and sshop._mode == "confirm" and sshop.skin._page_of("confirm") == 1 \
		and sshop.skin.dialog != null and str(sshop.skin.confirm_data().body) == "出售后可得锻造锤×3，确定出售？"
	sshop._confirm = 2
	sshop._ok()
	var sk_sold_ok := sk_dlg_ok and sshop._mode == "sell" and not xy.gear.has(sk_tree) and xy.item_count(HAMMER) == h_sk + 3
	# 新版皮肤商店下锻造锤 9998 把尝试卖神话灵影 → 拦截保留并弹提示
	var sk_spirit := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	XItemMarks.toggle_lock(xy, sk_spirit)
	sk_spirit["meta"]["quality"] = str(XXmasGear.Q_MYTH)
	xy.gain_item(HAMMER, (XState.item_max(HAMMER) - 1) - xy.item_count(HAMMER))
	sshop._mode = "sell"
	sshop._cat = 3
	sshop._drop_cache()
	var sdata2 := sshop._sell_data()
	for i in sdata2.size():
		if is_same(sdata2[i].rec, sk_spirit):
			sshop._sell_index = i
			break
	XToast.shown.clear()
	sshop._ok()
	sshop._ok()
	var sk_cap_ok := sshop._mode == "sell" and xy.gear.has(sk_spirit) \
		and xy.item_count(HAMMER) == XState.item_max(HAMMER) - 1 \
		and XToast.shown.any(func(t): return str(t).contains("锻造锤") and str(t).contains("×5"))
	_check("skin_shop_confirm_works", sk_sold_ok and sk_cap_ok,
		[sk_sold_ok, sk_cap_ok, sshop._mode, xy.item_count(HAMMER)])
	remove_child(sshop)
	sshop.free()
	XUiSkin.FORCE = old_force


## 4. 灵影卖出不退雪橇和麋鹿王；成就「驯鹿成群」「熟客」不撤；红袜子卖出记离档、冷读不重发
func _test_spirit_achievements_and_stocking_sell() -> void:
	XXmas.TODAY_OVERRIDE = "2026-12-25"
	var xy := XState.new_game(3, 1, [8])
	xy.orb_seed = 445566
	XState.current = xy

	# 四只坐骑拿到过 → 触发「驯鹿成群」
	for mid in XXmas.MOUNT_DROP_IDS:
		XXmasAchievements.on_mount_obtained(xy, int(mid))
	var elk := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_ELK_KING)
	var sleigh := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_SLEIGH)
	XItemMarks.toggle_lock(xy, elk)
	XItemMarks.toggle_lock(xy, sleigh)
	var crafted := XXmasShop.craft_spirit_mount(xy, elk, sleigh, true)
	var spirit: Dictionary = crafted.get("item", {})
	XItemMarks.toggle_lock(xy, spirit)
	var h0 := xy.item_count(HAMMER)
	XItemMarks.sell(xy, spirit, 1)
	var has_sleigh := xy.gear.any(func(e): return int(e.get("base", 0)) == XXmas.ARMOR_MOUNT_SLEIGH)
	var has_elk := xy.gear.any(func(e): return int(e.get("base", 0)) == XXmas.ARMOR_MOUNT_ELK_KING)
	_check("spirit_sell_no_refund_and_keeps_reindeer_ach", bool(crafted.ok) and xy.item_count(HAMMER) == h0 + 5
		and not has_sleigh and not has_elk
		and XAchievement.party_has(xy, XXmas.ACH_REINDEER_HERD)
		and XAchievement.party_has(xy, XXmas.ACH_HOLY_RIDER),
		[crafted.get("ok"), xy.item_count(HAMMER) - h0, has_sleigh, has_elk])

	# 商店 12 件全部拿到过 → 触发「熟客」，全卖掉后成就与称号仍在、全部不可重买
	XXmas.add_wine(xy, 10000)
	var bought_items := []
	for row in XXmasShop.SHOP_ITEMS:
		var k := str(row.key)
		var r := XXmasShop.buy(xy, k, 0 if int(row.base) == XXmas.ARMOR_HOLLY_RING else -1)
		if bool(r.ok):
			bought_items.append(r.item)
	var has_reg_before := XAchievement.party_has(xy, XXmas.ACH_REGULAR)
	for it in bought_items:
		XItemMarks.toggle_lock(xy, it)
		XItemMarks.sell(xy, it, 1)
	var any_rebuy := false
	for row in XXmasShop.SHOP_ITEMS:
		if XXmasShop.left(xy, str(row.key)) > 0:
			any_rebuy = true
	_check("regular_ach_kept_after_selling_all_shop", has_reg_before and XAchievement.party_has(xy, XXmas.ACH_REGULAR)
		and XDesignation.unlocked(XXmas.TITLE_REGULAR) and not any_rebuy, [has_reg_before, any_rebuy])

	# P1-1 + P2-1：红袜子卖出存档边界（「卖出不存档重读仍有原袜无锤」「卖出并存档重读有锤无袜」）＋借入件与本档待发资格并存
	var old_lp := XXmasClock.ledger_path_override
	var old_wh_path := XStarWarehouse.path_override
	var old_wh_txn := XStarWarehouse.o_withdraw_txn
	XXmasClock.ledger_path_override = XSave.dir().path_join("t844_stocking_ledger.json")
	XStarWarehouse.path_override = XSave.dir().path_join("t844_stocking_wh.json")
	XStarWarehouse.o_withdraw_txn = false
	XStarWarehouse._loaded_path = "<unloaded>"
	XXmasClock.reload_ledger()
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	DirAccess.remove_absolute(XStarWarehouse.path())
	var idle_host := _IdleMapHost.new()
	add_child(idle_host)

	# --- P1-1 场景 A：初发未存 → 冷读补回原袜 → 卖出未存（含心跳同步）→ 再冷读：仍有原袜（同种子）且无锤 ---
	XXmas.NOW_OVERRIDE = "2026-12-24 23:20"
	var sa := XState.new_game(3, 1, [8])
	sa.orb_seed = 445566
	XState.current = sa
	var saved_a0 := XSave.save(8)  # 窗口前未领袜子落盘

	XXmas.NOW_OVERRIDE = "2026-12-24 23:45"
	XXmasClock.sample(sa)
	var deliv_a := XXmasClock.try_deliver(idle_host, sa)
	var orig_sock: Dictionary = deliv_a.get("item", {})
	var orig_seed := XXmasShop.stocking_seed_of(orig_sock)
	var orig_iid := str(orig_sock.get("instanceId", ""))
	# 不存盘冷读 slot 8 → 应补回同种子原袜、无锤
	XState.current = null
	XXmasClock.reload_ledger()
	var load_rec1 := XSave.load_slot(8)
	var rec1_socks := XState.current.gear.filter(func(e): return XXmas.is_stocking(e)) if load_rec1 else []
	var rec1_ok := saved_a0 and bool(deliv_a.get("ok", false)) and load_rec1 and rec1_socks.size() == 1 \
		and XXmasShop.stocking_seed_of(rec1_socks[0]) == orig_seed and XState.current.item_count(HAMMER) == 0

	# 卖掉这只补回的袜子（当场拿锤），再故意跑心跳 sample + sync_persistence，仍不存盘！
	var sell_h0 := XState.current.item_count(HAMMER)
	XItemMarks.toggle_lock(XState.current, rec1_socks[0])
	XItemMarks.sell(XState.current, rec1_socks[0], 1)
	var sold_in_mem := XState.current.item_count(HAMMER) - sell_h0 >= 3 and not XXmasClock.has_stocking(XState.current)
	XXmasClock.sample(XState.current)
	XXmasClock.sync_persistence(XState.current)

	# 仍不存档再冷读 slot 8 → 必须仍有原袜（同种子同实例号）、没有锤子！
	XState.current = null
	XXmasClock.reload_ledger()
	var load_unsaved := XSave.load_slot(8)
	var unsaved_socks := XState.current.gear.filter(func(e): return XXmas.is_stocking(e)) if load_unsaved else []
	var unsaved_ok := rec1_ok and sold_in_mem and load_unsaved and unsaved_socks.size() == 1 \
		and XXmasShop.stocking_seed_of(unsaved_socks[0]) == orig_seed \
		and str(unsaved_socks[0].get("instanceId", "")) == orig_iid \
		and XState.current.item_count(HAMMER) == 0 \
		and not bool(XXmas.flag(XState.current, XXmasClock.FLAG_SOCK_DEPARTED, false))
	_check("p1_1_stocking_sell_unsaved_cold_load_keeps_sock_no_hammer", unsaved_ok,
		[rec1_ok, sold_in_mem, load_unsaved, unsaved_socks.size(), XState.current.item_count(HAMMER)])

	# --- P1-1 场景 B：已存盘带袜 → 卖出未存冷读仍有原袜无锤 → 卖出并存档冷读有锤无袜、重回地图不补发 ---
	var saved_with_sock := XSave.save(9)
	XState.current = null
	XXmasClock.reload_ledger()
	XSave.load_slot(9)
	var s9_sock: Dictionary = XState.current.gear.filter(func(e): return XXmas.is_stocking(e))[0]
	XItemMarks.toggle_lock(XState.current, s9_sock)
	XItemMarks.sell(XState.current, s9_sock, 1)
	XXmasClock.sample(XState.current)
	# 未存再冷读 slot 9：仍有原袜、无锤
	XState.current = null
	XXmasClock.reload_ledger()
	XSave.load_slot(9)
	var s9_unsaved_socks := XState.current.gear.filter(func(e): return XXmas.is_stocking(e))
	var s9_unsaved_ok := saved_with_sock and s9_unsaved_socks.size() == 1 and XState.current.item_count(HAMMER) == 0
	# 再次卖出并正式存档到 slot 8（先测锻造锤满仓时卖红袜被拦且绝不记离档）
	var s9_sock2: Dictionary = s9_unsaved_socks[0]
	XItemMarks.toggle_lock(XState.current, s9_sock2)
	var full_cap := XState.item_max(HAMMER)
	XState.current.gain_item(HAMMER, full_cap - 1)
	XItemMarks.sell(XState.current, s9_sock2, 1)
	var sock_cap_safe := XState.current.gear.has(s9_sock2) and XState.current.item_count(HAMMER) == full_cap - 1 \
		and not bool(XXmas.flag(XState.current, XXmasClock.FLAG_SOCK_DEPARTED, false))
	XState.current.gain_item(HAMMER, -(full_cap - 1))
	var hs_before := XState.current.item_count(HAMMER)
	var want_sock_h := XXmasGear.sell_hammers(s9_sock2)
	XItemMarks.sell(XState.current, s9_sock2, 1)
	var saved_after_sell := XSave.save(12)  # 存到新槽位 12，slot 8 仍保留早期未发旧档
	XState.current = null
	XXmasClock.reload_ledger()
	var loaded_after_sell := saved_after_sell and XSave.load_slot(12)
	var after_socks := XState.current.gear.filter(func(e): return XXmas.is_stocking(e)) if loaded_after_sell else []
	var retry_after_sell := XXmasClock.try_deliver(idle_host, XState.current)
	# 回读早期未发旧档 slot 8：账本已记 departed=true，绝不补发第二只刷锤
	XState.current = null
	XXmasClock.reload_ledger()
	var loaded_old8 := XSave.load_slot(8)
	var old8_no_regrant := loaded_old8 and XState.current.gear.filter(func(e): return XXmas.is_stocking(e)).is_empty() \
		and not XXmasClock.stocking_pending(XState.current)
	_check("p1_1_stocking_sell_saved_cold_load_has_hammer_no_sock", s9_unsaved_ok and sock_cap_safe and loaded_after_sell
		and after_socks.is_empty() and not bool(retry_after_sell.get("ok", true))
		and str(retry_after_sell.get("why", "")) == "already_delivered" and old8_no_regrant,
		[s9_unsaved_ok, sock_cap_safe, loaded_after_sell, after_socks.size(), retry_after_sell, old8_no_regrant])
	# 单独确认新槽位 12 锤子准确落盘且 FLAG_SOCK_DEPARTED=true
	XState.current = null
	XXmasClock.reload_ledger()
	var reload12 := XSave.load_slot(12)
	_check("p1_1_stocking_sell_saved_hammer_and_departed_persisted", reload12
		and XState.current.item_count(HAMMER) == hs_before + want_sock_h
		and bool(XXmas.flag(XState.current, XXmasClock.FLAG_SOCK_DEPARTED, false)),
		[reload12, XState.current.item_count(HAMMER), hs_before + want_sock_h])

	# --- P2-1：借入件＋本档待发资格并存（含带 origin_save 件、旧版无 origin_save 件、存回仓库、以及已有本档件后卖借入件）---
	var src_a := XState.new_game(3, 1, [8])
	src_a.orb_seed = 551101
	XState.current = src_a
	XXmasClock.sample(src_a)
	var grant_a := XXmasClock.try_deliver(idle_host, src_a)
	var sock_from_a: Dictionary = grant_a.get("item", {})
	var dep_a := XStarWarehouse.deposit_gear(src_a, sock_from_a)

	# 再准备一只旧版无 origin_save 的外档红袜 C 存入仓库
	var src_c := XState.new_game(3, 1, [8])
	src_c.orb_seed = 553303
	XState.current = src_c
	XXmasClock.sample(src_c)
	var grant_c := XXmasClock.try_deliver(idle_host, src_c)
	var sock_from_c: Dictionary = grant_c.get("item", {})
	var dep_c := XStarWarehouse.deposit_gear(src_c, sock_from_c)

	# B 档先取得资格并处于待发状态（尚未发奖）
	var sb := XState.new_game(3, 1, [8])
	sb.orb_seed = 552202
	XState.current = sb
	var sb_sampled := XXmasClock.sample(sb)
	var wh_socks := XStarWarehouse.withdrawable_gear()
	var sb_borrowed := wh_socks.size() == 2 and XStarWarehouse.withdraw_gear(sb, wh_socks[0])
	var borrowed_sock: Dictionary = sb.gear.back() if sb_borrowed else {}
	var sb_pending_with_borrowed := XXmasClock.stocking_pending(sb) and not XXmasClock.stocking_delivered(sb)

	# 先验证把借入件存回仓库再取出，B 档待发资格照旧洁净
	var re_dep_b := XStarWarehouse.deposit_gear(sb, borrowed_sock)
	var re_wh := XStarWarehouse.withdrawable_gear()
	var re_wd_b := re_dep_b == "" and XStarWarehouse.withdraw_gear(sb, re_wh.back())
	borrowed_sock = sb.gear.back() if re_wd_b else {}

	# B 档在空闲发奖前解锁并卖掉借入的 A 档红袜（故意测试去掉 origin_save 模拟老版本借入件同样不误伤待发资格）
	(borrowed_sock["meta"] as Dictionary).erase(XXmasShop.META_STOCKING_ORIGIN_SAVE)
	XItemMarks.toggle_lock(sb, borrowed_sock)
	var sb_h0 := sb.item_count(HAMMER)
	var want_borrowed_h := XXmasGear.sell_hammers(borrowed_sock)
	XItemMarks.sell(sb, borrowed_sock, 1)
	var sb_sold_borrowed := sb.item_count(HAMMER) == sb_h0 + want_borrowed_h and not sb.gear.has(borrowed_sock)
	var sb_still_pending := XXmasClock.stocking_pending(sb) and not XXmasClock.stocking_delivered(sb) \
		and not bool(XXmas.flag(sb, XXmasClock.FLAG_SOCK_DEPARTED, false))
	# 检查磁盘账本中 B 档行未被写成 delivered=true / departed=true
	var ledger_raw = JSON.parse_string(XSaveSeal.read(XXmasClock.ledger_path()).text)
	var sb_row: Dictionary = ledger_raw.get("entries", {}).get(XXmasClock.save_identity(sb), {}) if ledger_raw is Dictionary else {}
	var sb_ledger_clean := bool(sb_row.get("eligible", false)) and not bool(sb_row.get("delivered", true)) and not sb_row.has("departed")

	# 随后 B 档回到空闲地图正常发放属于 B 档自己的红袜子
	var deliv_b := XXmasClock.try_deliver(idle_host, sb)
	var sock_b: Dictionary = deliv_b.get("item", {})
	var deliv_b_ok := bool(deliv_b.get("ok", false)) and XXmas.is_stocking(sock_b) \
		and XXmasShop.stocking_origin_save_of(sock_b) == XXmasClock.save_identity(sb) \
		and XXmasClock.stocking_delivered(sb)

	# B 档已拥有自己的 sock_b 后，再取出 C 档红袜卖掉 → B 档自己的 sock_b 仍在、且未记 departed！
	var wh_c := XStarWarehouse.withdrawable_gear()
	var wd_c_ok := wh_c.size() == 1 and XStarWarehouse.withdraw_gear(sb, wh_c[0])
	var borrowed_c: Dictionary = sb.gear.back() if wd_c_ok else {}
	XItemMarks.toggle_lock(sb, borrowed_c)
	XItemMarks.sell(sb, borrowed_c, 1)
	var own_b_unharmed := wd_c_ok and sb.gear.has(sock_b) and not sb.gear.has(borrowed_c) \
		and not bool(XXmas.flag(sb, XXmasClock.FLAG_SOCK_DEPARTED, false))
	_check("p2_1_borrowed_stocking_sell_preserves_own_pending_delivery",
		bool(grant_a.get("ok", false)) and dep_a == "" and bool(grant_c.get("ok", false)) and dep_c == ""
		and sb_sampled and sb_borrowed and sb_pending_with_borrowed and re_wd_b
		and sb_sold_borrowed and sb_still_pending and sb_ledger_clean and deliv_b_ok and own_b_unharmed,
		[dep_a, dep_c, sb_pending_with_borrowed, sb_sold_borrowed, sb_still_pending, sb_ledger_clean, deliv_b, own_b_unharmed])

	remove_child(idle_host)
	idle_host.free()
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	DirAccess.remove_absolute(XStarWarehouse.path())
	XXmasClock.ledger_path_override = old_lp
	XStarWarehouse.path_override = old_wh_path
	XStarWarehouse.o_withdraw_txn = old_wh_txn
	XStarWarehouse._loaded_path = "<unloaded>"
	XXmasClock.reload_ledger()
	XXmas.reset_clock_overrides()


## 5. 星级仓库取出后照样可卖、喂养法宝仍不行、天启篇完全隔离
func _test_warehouse_withdraw_sell_fabao_and_tq_isolation() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var old_wh_path := XStarWarehouse.path_override
	var old_wh_txn := XStarWarehouse.o_withdraw_txn
	XStarWarehouse.path_override = XSave.dir().path_join("t844_wh.json")
	XStarWarehouse.o_withdraw_txn = false
	XStarWarehouse._loaded_path = "<unloaded>"
	DirAccess.remove_absolute(XStarWarehouse.path())

	var tree := XXmasGear.grant(xy, "weapon", XXmas.WEAPON_TREE)
	XItemMarks.toggle_lock(xy, tree)
	tree["meta"]["quality"] = str(XXmasGear.Q_IMMORTAL)
	var dep_err := XStarWarehouse.deposit_gear(xy, tree)
	var listed := XStarWarehouse.withdrawable_gear()
	var wd_ok := listed.size() == 1 and XStarWarehouse.withdraw_gear(xy, listed[0])
	var back_tree: Dictionary = xy.gear.back() if not xy.gear.is_empty() else {}
	# 喂养法宝仍被拒
	var fabao := {}
	for entry in (XDB.table("Armors") as Array):
		if entry is Dictionary and str(entry.get("name", "")) != "" and XMagicWeapon.is_magic(entry):
			fabao = XGear.create("armor", int(entry.id))
			break
	var feed_why := XFabaoFeed.reason(xy, fabao, back_tree)
	var h0 := xy.item_count(HAMMER)
	XItemMarks.sell(xy, back_tree, 1)
	_check("warehouse_withdraw_sell_and_no_fabao", dep_err == "" and wd_ok
		and feed_why == "限定装备无法喂入" and xy.item_count(HAMMER) == h0 + 3 and not xy.gear.has(back_tree),
		[dep_err, wd_ok, feed_why, xy.item_count(HAMMER) - h0])

	DirAccess.remove_absolute(XStarWarehouse.path())
	XStarWarehouse.path_override = old_wh_path
	XStarWarehouse.o_withdraw_txn = old_wh_txn
	XStarWarehouse._loaded_path = "<unloaded>"

	# 天启篇零改动：即使强塞一件活动装备进天启篇背包，can_sell=false、sell 不扣件不发锤、sell_rewards 为空
	var fake_copy := XXmasGear.create(xy, "weapon", XXmas.WEAPON_TREE)
	var tq := Kit.new_game()
	XState.current = tq
	tq.gear.append(fake_copy)
	var tq_h0 := tq.item_count(HAMMER)
	var tq_g0 := tq.gold
	var tq_can := XItemMarks.can_sell(fake_copy)
	var tq_rw := XItemMarks.sell_rewards(fake_copy)
	XItemMarks.sell(tq, fake_copy, 1)
	_check("tianqi_zero_sell_impact", not tq_can and (tq_rw.items as Dictionary).is_empty()
		and tq.gear.has(fake_copy) and tq.item_count(HAMMER) == tq_h0 and tq.gold == tq_g0,
		[tq_can, tq_rw, tq.item_count(HAMMER) - tq_h0])


## 6. D477 面板上调（T844 R1 P2-2）：
## - 一律用游戏实际造出来的面板（XGear.template 含备注属性覆盖 ＋ XActor.custom_param 人物等级成长），不用原始 params；
## - 逐件校验对标件元数据（同部位、同品质或无同品质时同部位最接近的更高品质／无更高时最高、固定等级件 req>=活动req+10 且无更近同品质件）；
## - 不限等级件（req==0）在人物 L 级活动件面板 ≥ 对标件在 min(L+10, 99) 级面板（覆盖 50/60/70/80/99 及 L=1）；
## - 18 件全部 ≥ 改前且 ≥ 对标；西游档其他装备零变化。
func _test_d477_panel_vs_benchmarks_and_other_gear_untouched() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var a: XActor = xy.members()[0]
	var levels := [50, 60, 70, 80, 99]

	# 记录全库非圣诞对标件与模板件的快照，确认没有任何西游其他装备被改写
	var other_refs := {}
	for kb in _all_bases():
		var d := XXmasGear.def_of(str(kb[0]), int(kb[1]))
		var tk := "%s:%d" % [str(kb[0]), int(d.tpl)]
		if not other_refs.has(tk):
			other_refs[tk] = JSON.stringify(XDB.rec("Weapons" if kb[0] == "weapon" else "Armors", int(d.tpl)))
		var b: Dictionary = d.bench
		var bk := "%s:%d" % [str(b.kind), int(b.id)]
		if not other_refs.has(bk):
			other_refs[bk] = JSON.stringify(XDB.rec("Weapons" if str(b.kind) == "weapon" else "Armors", int(b.id)))

	# 实时扫描全库真实装备（用于校验对标件元数据：同部位、同品质／最近更高品质、最近更高需求等级）
	var scan_db := func(tbl_name: String, etype: int) -> Array:
		var out := []
		var arr: Array = XDB.table(tbl_name)
		for i in range(1, arr.size()):
			var r = arr[i]
			if not (r is Dictionary) or int(r.get("etypeId", 0)) != etype:
				continue
			var nm := str(r.get("name", "")).strip_edges()
			if nm == "" or nm.begins_with("-") or nm.begins_with("=") or int(r.get("iconIndex", 0)) == 0:
				continue
			var nt := str(r.get("note", "")).to_lower()
			if nt.contains("<prefix>") or nt.contains("<suffix>") or nt.contains("<prefix:") or nt.contains("<suffix:"):
				continue
			out.append({"id": i, "grade": XQuality.grade(r), "req": XStarWarehouse.req_level(r)})
		return out

	var meta_fail := []
	var bench_fail := []
	var old_fail := []
	var actor_fail := []
	var note_override_checked := false

	for kb in _all_bases():
		var kind := str(kb[0])
		var id := int(kb[1])
		var d := XXmasGear.def_of(kind, id)
		var b := XXmasGear.benchmark_of(kind, id)
		var xmas_tpl := XGear.template(kind, id)
		var bench_tpl := XGear.template(str(b.kind), int(b.id))
		var xmas_etype := int(d.etype)
		var xmas_grade := XQuality.grade_of(int(d.q))
		var xmas_req := int(d.req)
		var bench_etype := int(bench_tpl.get("etypeId", 0))
		var bench_grade := XQuality.grade(bench_tpl)
		var bench_req := XStarWarehouse.req_level(bench_tpl)

		# 确认红袜子对标件 A4279 经 XGear.template 后确实套上了备注覆盖（6000/6000/340/640/340/740/300/300）
		if kind == "armor" and id == XXmas.ARMOR_STOCKING:
			var bp_raw := (bench_tpl.get("params", []) as Array).map(func(v): return int(roundf(float(v))))
			note_override_checked = bp_raw == [6000, 6000, 340, 640, 340, 740, 300, 300]

		# 元数据校验 1：必须同部位
		if bench_etype != xmas_etype:
			meta_fail.append([kb, "etype", xmas_etype, bench_etype])
		# 元数据校验 2：品质与需求等级口径
		var pool: Array = scan_db.call("Weapons" if str(b.kind) == "weapon" else "Armors", xmas_etype)
		var same_grade_pool := pool.filter(func(x): return int(x.grade) == xmas_grade)
		if not same_grade_pool.is_empty():
			if bench_grade != xmas_grade:
				meta_fail.append([kb, "grade_should_match", xmas_grade, bench_grade])
		else:
			# 无同品质：取同部位里最接近的更高品质；若全库无更高品质（如神话坐骑），取同部位最高已有品质
			var higher := pool.filter(func(x): return int(x.grade) > xmas_grade)
			if not higher.is_empty():
				var min_hg := 999
				for x in higher:
					min_hg = mini(min_hg, int(x.grade))
				if bench_grade != min_hg:
					meta_fail.append([kb, "nearest_higher_grade", min_hg, bench_grade])
			else:
				var max_g := -1
				for x in pool:
					max_g = maxi(max_g, int(x.grade))
				if bench_grade != max_g:
					meta_fail.append([kb, "highest_avail_grade", max_g, bench_grade])
		if xmas_req > 0:
			var target_req := xmas_req + 10
			if bench_req < target_req:
				meta_fail.append([kb, "req_too_low", target_req, bench_req])
			var closer := same_grade_pool.filter(func(x): return int(x.req) >= target_req and int(x.req) < bench_req)
			if not closer.is_empty():
				meta_fail.append([kb, "closer_req_exists", bench_req, closer[0]])

		# 用真实 XGear.template 构造实穿验证件，逐级用真实 XActor 比较实际造装面板
		xmas_tpl["instanceId"] = "xg:test_%s_%d" % [kind, id]
		bench_tpl["instanceId"] = "xg:bench_%s_%d" % [str(b.kind), int(b.id)]
		var slot := _slot_of(a, xmas_etype)
		var check_levels := levels.duplicate()
		if xmas_req == 0:
			check_levels.push_front(1)  # 不限等级件顺手也验证 1 级 ≥ 对标件 11 级
		for lv in check_levels:
			var bench_lv := XXmasGear.benchmark_level_for(kind, id, lv)
			var old_p := XXmasGear.panel_at(kind, id, lv, false)
			var new_p := XXmasGear.panel_at(kind, id, lv, true)
			var bench_api := XXmasGear.benchmark_panel_at(kind, id, lv)
			a.change_level(lv)
			var live_xmas := []
			for i in 8:
				live_xmas.append(int(roundf(float(xmas_tpl.params[i]) + a.custom_param(xmas_tpl, i))))
			a.change_level(bench_lv)
			var live_bench := []
			for i in 8:
				live_bench.append(int(roundf(float(bench_tpl.params[i]) + a.custom_param(bench_tpl, i))))
			for i in 8:
				if int(live_xmas[i]) != int(new_p[i]):
					actor_fail.append(["xmas_live", kb, lv, i, live_xmas[i], new_p[i]])
				if int(live_bench[i]) != int(bench_api[i]):
					actor_fail.append(["bench_live", kb, bench_lv, i, live_bench[i], bench_api[i]])
				if int(live_xmas[i]) < int(live_bench[i]):
					bench_fail.append([kb, lv, bench_lv, i, live_xmas[i], live_bench[i]])
				if lv >= 50 and int(live_xmas[i]) < int(old_p[i]):
					old_fail.append([kb, lv, i, live_xmas[i], old_p[i]])
			# 99 级真实穿戴进装备槽验证 param_plus 差值 ≥ 实测对标件面板
			if lv == 99 and slot >= 0:
				a.change_level(99)
				var prev = a.equips[slot]
				a.equips[slot] = null
				a.param_mark_dirty()
				var bare := []
				for i in 8:
					bare.append(a.param_plus(i))
				a.equips[slot] = xmas_tpl
				a.param_mark_dirty()
				for i in 8:
					var diff := int(roundf(a.param_plus(i) - float(bare[i])))
					if diff < int(live_bench[i]):
						actor_fail.append(["worn", kb, i, diff, live_bench[i]])
				a.equips[slot] = prev
				a.param_mark_dirty()

	_check("d477_benchmark_metadata_and_note_override_valid", meta_fail.is_empty() and note_override_checked,
		[note_override_checked, meta_fail.slice(0, 8)])
	_check("d477_all_18_ge_real_benchmark_at_5_levels", bench_fail.is_empty(), bench_fail.slice(0, 8))
	_check("d477_all_18_ge_old_at_5_levels", old_fail.is_empty(), old_fail.slice(0, 8))
	_check("d477_actor_custom_param_matches_panel", actor_fail.is_empty(), actor_fail.slice(0, 8))

	# 确认西游档其他装备（对标件＋模板件）一个字节都没变
	var other_changed := []
	for k in other_refs:
		var parts := str(k).split(":")
		var cur := JSON.stringify(XDB.rec("Weapons" if parts[0] == "weapon" else "Armors", int(parts[1])))
		if cur != str(other_refs[k]):
			other_changed.append(k)
	_check("d477_other_xiyou_gear_zero_change", other_changed.is_empty(), other_changed)


## 7. D477 老存档迁移（备份、保留词条/强化、幂等、本地仓库与星级仓库同步）与回滚
func _test_d477_old_save_migration_and_rollback() -> void:
	# 模拟老存档：先关 STAT_BUFF_V844 与 SELL_ENABLED 造出 v0 圣诞装备实例（含随机词条与手动强化增量），存盘
	XXmasGear.set_stat_buff(false)
	XXmasGear.SELL_ENABLED = false
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var a: XActor = xy.members()[0]
	a.change_level(99)

	var bag_tree := XXmasGear.grant(xy, "weapon", XXmas.WEAPON_TREE)
	var worn_mount := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	var wh_hat := XXmasGear.grant(xy, "armor", XXmas.ARMOR_HAT)
	# 去掉版本号以精准模拟 D477 之前旧存档里的实例，并叠加模拟词条/强化加成 +77 物攻
	var affix_bonus := [120, 0, 77, 0, 55, 0, 12, 0]
	for it in [bag_tree, worn_mount, wh_hat]:
		it.erase(XXmasGear.META_STAT_VER)
		for i in 8:
			it.params[i] = int(it.params[i]) + int(affix_bonus[i])
	var old_tree_params: Array = (bag_tree.params as Array).duplicate()
	var old_mount_params: Array = (worn_mount.params as Array).duplicate()
	var old_hat_params: Array = (wh_hat.params as Array).duplicate()
	var mount_slot := _slot_of(a, 16)
	xy.gear.erase(worn_mount)
	a.equips[mount_slot] = worn_mount
	xy.gear.erase(wh_hat)
	xy.warehouses["1"] = {"items": {"weapon": [], "armor": [wh_hat]}}
	var raw_old_save := JSON.stringify(xy.to_dict())

	# 切回新版本（开启 STAT_BUFF_V844 与 SELL_ENABLED）冷读该老存档
	XXmasGear.set_stat_buff(true)
	XXmasGear.SELL_ENABLED = true
	XState.current = null
	var loaded := XState.from_dict(JSON.parse_string(raw_old_save))
	XState.current = loaded

	var tree_after: Dictionary = loaded.gear.filter(func(e): return int(e.base) == XXmas.WEAPON_TREE)[0]
	var mount_after: Dictionary = loaded.members()[0].equips[mount_slot]
	var hat_after: Dictionary = loaded.warehouses["1"].items.armor[0]
	var d_tree := XXmasGear.stat_delta("weapon", XXmas.WEAPON_TREE)
	var d_mount := XXmasGear.stat_delta("armor", XXmas.ARMOR_MOUNT_SPIRIT)
	var d_hat := XXmasGear.stat_delta("armor", XXmas.ARMOR_HAT)

	var delta_ok := true
	for i in 8:
		if int(tree_after.params[i]) != int(old_tree_params[i]) + int(d_tree[i]):
			delta_ok = false
		if int(mount_after.params[i]) != int(old_mount_params[i]) + int(d_mount[i]):
			delta_ok = false
		if int(hat_after.params[i]) != int(old_hat_params[i]) + int(d_hat[i]):
			delta_ok = false

	# 迁移前备份存在于实例与存档 flags；说明卡绑定行也已同步更新
	var bak_map = XXmas.peek_section(loaded, XXmasGear.FLAG_STAT_BAK, {})
	var bak_ok := (tree_after.get(XXmasGear.META_STAT_BAK, []) as Array) == old_tree_params \
		and bak_map is Dictionary and (bak_map as Dictionary).has(str(tree_after.instanceId)) \
		and str(tree_after.get("note", "")).contains(XXmasGear.BIND_LINE)
	_check("d477_old_save_migrated_with_backup_and_affix_preserved", delta_ok and bak_ok,
		[delta_ok, bak_ok, tree_after.params, old_tree_params])

	# 再读一次（幂等：绝不重复叠加差值；兼容 JSON 反序列化为 float）
	var snap_after := (tree_after.params as Array).map(func(v): return int(roundf(float(v))))
	var again := XState.from_dict(JSON.parse_string(JSON.stringify(loaded.to_dict())))
	XState.current = again
	var tree_again: Dictionary = again.gear.filter(func(e): return int(e.base) == XXmas.WEAPON_TREE)[0]
	var again_ints := (tree_again.params as Array).map(func(v): return int(roundf(float(v))))
	_check("d477_migration_idempotent", again_ints == snap_after, [again_ints, snap_after])

	# 回滚验证：关闭 STAT_BUFF_V844 后再读，三件全部精确恢复到迁移前 params（仍保留 +77 词条/强化增量）
	XXmasGear.set_stat_buff(false)
	var rolled := XState.from_dict(JSON.parse_string(JSON.stringify(again.to_dict())))
	XState.current = rolled
	var tree_rb: Dictionary = rolled.gear.filter(func(e): return int(e.base) == XXmas.WEAPON_TREE)[0]
	var mount_rb: Dictionary = rolled.members()[0].equips[mount_slot]
	var hat_rb: Dictionary = rolled.warehouses["1"].items.armor[0]
	var rb_ok := (tree_rb.params as Array) == old_tree_params \
		and (mount_rb.params as Array) == old_mount_params \
		and (hat_rb.params as Array) == old_hat_params \
		and not tree_rb.has(XXmasGear.META_STAT_VER)
	_check("d477_rollback_exact_restore", rb_ok, [tree_rb.params, old_tree_params])

	XXmasGear.set_stat_buff(true)
	XXmasGear.SELL_ENABLED = true

	# --- P2-3：星级仓库「先预览再取出、按新号查档级备份」与「来源号重名不覆盖本档旧备份」---
	var old_wh_path := XStarWarehouse.path_override
	var old_wh_txn := XStarWarehouse.o_withdraw_txn
	XStarWarehouse.path_override = XSave.dir().path_join("t844_p2_3_wh.json")
	XStarWarehouse.o_withdraw_txn = false
	XStarWarehouse._loaded_path = "<unloaded>"
	DirAccess.remove_absolute(XStarWarehouse.path())

	# 构造一件外档老件（v0，来源实例号故意重名为 "xg:1"）写入星级仓库磁盘
	XXmasGear.set_stat_buff(false)
	var foreign_save := XState.new_game(3, 1, [8])
	XState.current = foreign_save
	var foreign_spirit := XXmasGear.grant(foreign_save, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	foreign_spirit.erase(XXmasGear.META_STAT_VER)
	foreign_spirit["instanceId"] = "xg:1"
	foreign_spirit.params[2] = int(foreign_spirit.params[2]) + 333  # 外档独特词条标记
	var foreign_old_params: Array = (foreign_spirit.params as Array).map(func(v): return int(roundf(float(v))))
	var dep_f := XStarWarehouse.deposit_gear(foreign_save, foreign_spirit)

	# 准备干净西游档先预览：绝不给当前档建 flags 或写 stat_v844_backup
	XXmasGear.set_stat_buff(true)
	var clean_xy := XState.new_game(3, 1, [8])
	XState.current = clean_xy
	XStarWarehouse._loaded_path = "<unloaded>"
	var preview_clean := XStarWarehouse.withdrawable_gear()
	var preview_clean_ok := dep_f == "" and preview_clean.size() == 1 and not XXmas.has_data(clean_xy)

	# 准备已有本档旧件 "xg:1"（帽子）的西游档，验证：
	# 1) 预览外档重名 "xg:1"（灵影）不写也不覆盖本档 "xg:1" 备份；
	# 2) 确认取出、分配新号后，按新号在 stat_v844_backup[new_iid] 查到外档原备份，本档 "xg:1" 备份仍完好！
	XXmasGear.set_stat_buff(false)
	var host_xy := XState.new_game(3, 1, [8])
	XState.current = host_xy
	var own_hat := XXmasGear.grant(host_xy, "armor", XXmas.ARMOR_HAT)
	own_hat.erase(XXmasGear.META_STAT_VER)
	own_hat["instanceId"] = "xg:1"
	own_hat.params[0] = int(own_hat.params[0]) + 111
	var own_old_params: Array = (own_hat.params as Array).map(func(v): return int(roundf(float(v))))
	host_xy.next_gear_id = 10
	var raw_host := JSON.stringify(host_xy.to_dict())
	XXmasGear.set_stat_buff(true)
	var host_loaded := XState.from_dict(JSON.parse_string(raw_host))
	XState.current = host_loaded
	var bak_before: Dictionary = (XXmas.peek_section(host_loaded, XXmasGear.FLAG_STAT_BAK, {}) as Dictionary).duplicate(true)

	# 重新载入仓库为干净磁盘状态（模拟从磁盘首次打开星级仓库列表预览）
	XStarWarehouse._loaded_path = "<unloaded>"
	var listed_host := XStarWarehouse.withdrawable_gear()
	var bak_after_preview: Dictionary = (XXmas.peek_section(host_loaded, XXmasGear.FLAG_STAT_BAK, {}) as Dictionary).duplicate(true)
	var bak_xg1_prev := (bak_after_preview.get("xg:1", {}).get("params", []) as Array).map(func(v): return int(roundf(float(v))))
	var preview_no_overwrite := listed_host.size() == 1 and bak_after_preview == bak_before \
		and int(bak_after_preview["xg:1"]["base"]) == XXmas.ARMOR_HAT \
		and bak_xg1_prev == own_old_params

	# 确认取出并分配新号
	var wd_ok := XStarWarehouse.withdraw_gear(host_loaded, listed_host[0])
	var taken: Dictionary = host_loaded.gear.back() if wd_ok else {}
	var new_iid := str(taken.get("instanceId", ""))
	var bak_after_wd: Dictionary = XXmas.peek_section(host_loaded, XXmasGear.FLAG_STAT_BAK, {})
	var d_spirit := XXmasGear.stat_delta("armor", XXmas.ARMOR_MOUNT_SPIRIT)
	var expected_spirit := []
	for i in 8:
		expected_spirit.append(int(foreign_old_params[i]) + int(d_spirit[i]))
	var taken_params := (taken.get("params", []) as Array).map(func(v): return int(roundf(float(v))))
	var bak_new_ints := (bak_after_wd.get(new_iid, {}).get("params", []) as Array).map(func(v): return int(roundf(float(v))))
	var bak_xg1_ints := (bak_after_wd.get("xg:1", {}).get("params", []) as Array).map(func(v): return int(roundf(float(v))))
	var new_id_bak_ok := wd_ok and new_iid != "" and new_iid != "xg:1" \
		and taken_params == expected_spirit \
		and bak_after_wd.has(new_iid) and int(bak_after_wd[new_iid]["base"]) == XXmas.ARMOR_MOUNT_SPIRIT \
		and bak_new_ints == foreign_old_params \
		and bak_after_wd.has("xg:1") and int(bak_after_wd["xg:1"]["base"]) == XXmas.ARMOR_HAT \
		and bak_xg1_ints == own_old_params
	# 关闭 STAT_BUFF_V844 再读档：两件（原 xg:1 帽子与新号灵影）均精确恢复各自原面板
	XXmasGear.set_stat_buff(false)
	var host_rb := XState.from_dict(JSON.parse_string(JSON.stringify(host_loaded.to_dict())))
	XState.current = host_rb
	var rb_hat := host_rb.gear.filter(func(e): return str(e.get("instanceId", "")) == "xg:1")
	var rb_spirit := host_rb.gear.filter(func(e): return str(e.get("instanceId", "")) == new_iid)
	var rb_hat_p := (rb_hat[0].params as Array).map(func(v): return int(roundf(float(v)))) if rb_hat.size() == 1 else []
	var rb_sp_p := (rb_spirit[0].params as Array).map(func(v): return int(roundf(float(v)))) if rb_spirit.size() == 1 else []
	var both_rb_ok := rb_hat_p == own_old_params and rb_sp_p == foreign_old_params
	XXmasGear.set_stat_buff(true)
	_check("p2_3_star_warehouse_preview_no_backup_and_withdraw_new_id_collision_safe",
		preview_clean_ok and preview_no_overwrite and new_id_bak_ok and both_rb_ok,
		[preview_clean_ok, preview_no_overwrite, new_id_bak_ok, both_rb_ok, new_iid, bak_after_wd.keys()])

	DirAccess.remove_absolute(XStarWarehouse.path())
	XStarWarehouse.path_override = old_wh_path
	XStarWarehouse.o_withdraw_txn = old_wh_txn
	XStarWarehouse._loaded_path = "<unloaded>"


func _test_skin_card_groups_rolled_affixes() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var saved_roll := XGear.force_roll
	var saved_skin := XUiSkin.CORE_V2
	XUiSkin.CORE_V2 = true
	XGear.force_roll = 0.0
	for fixture in [["weapon", XXmas.WEAPON_TREE, "太古特效"], ["armor", XXmas.ARMOR_SHADOW, "碎空霸体"]]:
		XGear.reset_pool()
		var item := XXmasGear.grant(xy, str(fixture[0]), int(fixture[1]))
		var before := item.duplicate(true)
		var sections: Array = XSkinItemPage.card_data(item).sections
		var titles := []
		var has_base := false
		for section in sections:
			if section.title == "自带" and not section.rows.is_empty():
				has_base = true
			for row in section.rows:
				if str(row.text).begins_with(str(fixture[2])):
					titles.append(section.title)
		_check("xmas_skin_card_affix_%d" % int(fixture[1]), titles == ["词条"] and has_base and item == before, [titles, has_base])
	XGear.force_roll = saved_roll
	XUiSkin.CORE_V2 = saved_skin


func _run() -> void:
	kit = Kit.new("xiyou_xmas_t844")
	XXmas.ENABLED = true
	XXmasGear.ENABLED = true
	XXmasGear.SELL_ENABLED = true
	XXmasGear.set_stat_buff(true)
	XXmas.reset_clock_overrides()

	_test_sell_all_qualities_and_upfloat()
	_test_shop_no_rebuy_and_welcome_gift()
	_test_shop_confirm_and_batch_exclusion()
	_test_spirit_achievements_and_stocking_sell()
	_test_warehouse_withdraw_sell_fabao_and_tq_isolation()
	_test_d477_panel_vs_benchmarks_and_other_gear_untouched()
	_test_d477_old_save_migration_and_rollback()
	_test_skin_card_groups_rolled_affixes()

	XXmas.ENABLED = true
	XXmasGear.ENABLED = true
	XXmasGear.SELL_ENABLED = true
	XXmasGear.set_stat_buff(true)
	XXmas.reset_clock_overrides()
	XState.current = null
	kit.teardown()
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
