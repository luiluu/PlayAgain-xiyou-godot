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

	remove_child(shop)
	shop.free()

	# 3h. 新版皮肤商店（XSkinShopPage）确认弹窗也完整走通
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
	_check("skin_shop_confirm_works", sk_dlg_ok and sshop._mode == "sell" and not xy.gear.has(sk_tree) and xy.item_count(HAMMER) == h_sk + 3,
		[sk_dlg_ok, sshop._mode, xy.item_count(HAMMER) - h_sk])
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

	# 红袜子卖出后记离档，冷读绝不再补发
	var old_lp := XXmasClock.ledger_path_override
	XXmasClock.ledger_path_override = XSave.dir().path_join("t844_stocking_ledger.json")
	XXmasClock.reload_ledger()
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	XXmas.NOW_OVERRIDE = "2026-12-24 23:45"
	XXmasClock.sample(xy)
	var grant_sock := XXmasShop.grant_stocking(xy)
	var sock: Dictionary = grant_sock.get("item", {})
	var got_sock := bool(grant_sock.get("ok", false)) and not sock.is_empty()
	if got_sock:
		XXmas.set_flag(xy, XXmasClock.FLAG_SOCK_DELIVERED, true)
		XXmas.set_flag(xy, XXmasClock.FLAG_SOCK_INSTANCE_ID, str(sock.get("instanceId", "")))
		XXmas.set_flag(xy, XXmasClock.FLAG_SOCK_GEN_SEED, XXmasShop.stocking_seed_of(sock))
		XXmasClock.sync_persistence(xy)
	if not sock.is_empty():
		XItemMarks.toggle_lock(xy, sock)
		var hs0 := xy.item_count(HAMMER)
		XItemMarks.sell(xy, sock, 1)
		var sock_hammers := xy.item_count(HAMMER) - hs0
		var saved := XSave.save(8)
		XState.current = null
		var loaded := saved and XSave.load_slot(8)
		var after_socks := XState.current.gear.filter(func(e): return XXmas.is_stocking(e)) if loaded else []
		_check("stocking_sell_departed_no_regrant", got_sock and sock_hammers >= 3 and saved and loaded
			and after_socks.is_empty() and bool(XXmas.flag(XState.current, XXmasClock.FLAG_SOCK_DEPARTED, false)),
			[got_sock, sock_hammers, after_socks.size()])
	else:
		_check("stocking_sell_departed_no_regrant", false, "no_stocking_granted")
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	XXmasClock.ledger_path_override = old_lp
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


## 6. D477 面板上调：18 件在 50/60/70/80/99 级实测面板 ≥ 对标游戏装备且 ≥ 改前面板；西游档其他装备零变化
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

	var bench_fail := []
	var old_fail := []
	var actor_fail := []

	for kb in _all_bases():
		var kind := str(kb[0])
		var id := int(kb[1])
		# 用干净无词条模板构造实穿验证件（测基础 params ＋ XActor.custom_param 实际穿戴面板）
		var rec := XDB.rec("Weapons" if kind == "weapon" else "Armors", id)
		var clean_item: Dictionary = rec.duplicate(true)
		clean_item["kind"] = kind
		clean_item["base"] = id
		clean_item["instanceId"] = "xg:test_%s_%d" % [kind, id]
		var slot := _slot_of(a, int(rec.etypeId))
		for lv in levels:
			var old_p := XXmasGear.panel_at(kind, id, lv, false)
			var new_p := XXmasGear.panel_at(kind, id, lv, true)
			var bench_p := XXmasGear.benchmark_panel_at(kind, id, lv)
			a.change_level(lv)
			for i in 8:
				if int(new_p[i]) < int(bench_p[i]):
					bench_fail.append([kb, lv, i, new_p[i], bench_p[i]])
				if int(new_p[i]) < int(old_p[i]):
					old_fail.append([kb, lv, i, new_p[i], old_p[i]])
				var live := int(roundf(float(clean_item.params[i]) + a.custom_param(clean_item, i)))
				if live != int(new_p[i]):
					actor_fail.append([kb, lv, i, live, new_p[i]])
			# 顺手校验在 99 级真实穿戴进装备槽后的 param_plus 差值也等于 new_p（不依赖手算）
			if lv == 99 and slot >= 0:
				var prev = a.equips[slot]
				a.equips[slot] = null
				a.param_mark_dirty()
				var bare := []
				for i in 8:
					bare.append(a.param_plus(i))
				a.equips[slot] = clean_item
				a.param_mark_dirty()
				for i in 8:
					var diff := int(roundf(a.param_plus(i) - float(bare[i])))
					if diff < int(bench_p[i]):
						actor_fail.append(["worn", kb, i, diff, bench_p[i]])
				a.equips[slot] = prev
				a.param_mark_dirty()

	_check("d477_all_18_ge_benchmark_at_5_levels", bench_fail.is_empty(), bench_fail.slice(0, 8))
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
