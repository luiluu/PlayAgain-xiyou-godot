class_name XItemMarks
extends RefCounted
## 出售锁定（Star_ShopOnekey）与道具置顶（Star_ItemTop）。
## - 物品：锁定／置顶的 ID 存在 $gameParty.ItemSpLock / TopItem（这里是 XState.flags 的同名键，随存档）。
##   原版把「[锁定]」「[置顶]」直接加在 $dataItems 的名字上（全局改名，列表重建时才同步）；这里只在物品列表里画（O-030）。
## - 装备：锁定直接改实例名字加／去「[锁定]」（与原版相同，随存档；挂机自动卖出、一键出售都按名字跳过）。装备没有置顶。
## - 列表（Window_ItemList.makeItemList，物品页、商店出售列表共用）：先按锁定加名，再把置顶的物品逐个移到最前（倒序：后出现的在更前）。
## 出售（商店普通出售、一键出售、挂机自动卖出共用 sell）：YEP sellingPrice 的金币＋YEP_X_MoreCurrencies 卖出报酬（变量、物品）。

const LOCK := "[锁定]"
const TOP := "[置顶]"
## O-030：物品的标记只画在物品列表里（不改数据库名字）。设 false 恢复原版：切换时直接改 XDB 物品记录的名字（全局生效到重启）。
static var LIST_ONLY_NAMES := true


static func _ids(s: XState, key: String) -> Array:
	var v = s.flags.get(key, [])
	return v.map(func(x): return int(x)) if v is Array else []


static func _toggle_id(s: XState, key: String, id: int) -> bool:
	var ids := _ids(s, key)
	var on := not ids.has(id)
	if on:
		ids.append(id)
	else:
		ids.erase(id)
	s.flags[key] = ids
	return on


## 装备实例（背包与身上）都有 kind（weapon/armor）与 instanceId；物品记录两者都没有
static func is_gear(rec: Dictionary) -> bool:
	return rec.has("instanceId") or str(rec.get("kind", "")) in ["weapon", "armor"]


static func is_locked(s: XState, rec: Dictionary) -> bool:
	if is_gear(rec):
		return str(rec.get("name", "")).contains(LOCK)
	return _ids(s, "ItemSpLock").has(int(rec.get("id", 0)))


static func is_top(s: XState, rec: Dictionary) -> bool:
	return not is_gear(rec) and _ids(s, "TopItem").has(int(rec.get("id", 0)))


## Scene_Item.onSetLock：物品切换 ItemSpLock（无提示）；装备改名，提示「锁定完成」／「取消锁定」。返回提示文字（无则空）。
static func toggle_lock(s: XState, rec: Dictionary) -> String:
	if not is_gear(rec):
		_rename(rec, LOCK, _toggle_id(s, "ItemSpLock", int(rec.get("id", 0))))
		return ""
	var name := str(rec.get("name", ""))
	if not name.contains(LOCK):
		rec.name = name + LOCK
		return "锁定完成"
	rec.name = name.replace(LOCK, "")
	return "取消锁定"


## Scene_Item.onItemTop：切换 TopItem，提示「置顶完成」／「取消置顶」
static func toggle_top(s: XState, rec: Dictionary) -> String:
	var on := _toggle_id(s, "TopItem", int(rec.get("id", 0)))
	_rename(rec, TOP, on)
	return "置顶完成" if on else "取消置顶"


## 原版做法（LIST_ONLY_NAMES 为 false 时）：直接改数据库记录的名字
static func _rename(rec: Dictionary, mark: String, on: bool) -> void:
	if LIST_ONLY_NAMES:
		return
	var name := str(rec.get("name", "")).replace(mark, "")
	rec.name = name + mark if on else name


## 物品列表的显示用记录：锁定／置顶的物品换成加了标记名字的副本（id 等不变）；装备原样
static func decorate(s: XState, rec: Dictionary) -> Dictionary:
	if is_gear(rec) or rec.is_empty() or not LIST_ONLY_NAMES:
		return rec
	var suffix := (LOCK if is_locked(s, rec) else "") + (TOP if is_top(s, rec) else "")
	if suffix == "":
		return rec
	var copy := rec.duplicate()
	copy.name = str(rec.get("name", "")) + suffix
	return copy


## makeItemList：entries 每项 {rec, …}。物品加标记名；置顶物品按出现先后逐个 unshift 到最前。
static func apply_list(s: XState, entries: Array) -> Array:
	var rest := []
	var top := []
	for e in XTianqiPetHide.filter_entries(XAlienHide.filter_entries(entries)):  # 天启篇隐藏宠物：不列宠物物品  # installAlienationHide 包 Game_Party.items：隐藏生效时不列异化能量、异化石（O-283）
		var d: Dictionary = e.duplicate()
		d.rec = decorate(s, e.rec)
		if is_top(s, e.rec):
			top.append(d)
		else:
			rest.append(d)
	for d in top:
		rest.push_front(d)
	return rest


# ---- 出售 ----

## YEP_X_MoreCurrencies processMCNotetags1：逐行按插件的判断顺序取第一个匹配的写法（一行只认一种）；同一 ID 只取第一行。
## 卖出报酬只有 <Variable x Sell Price: y> 与 <Item x Sell Price: y>：<Weapon/Armor x Sell Price> 的目标是独立装备时插件跳过，
## 本 MOD 的武器、防具都是独立装备，所以从不生效；按名字的写法（<Item 名字 Sell Price>）正式数据里没有，不做。
const _MC_LINE := [
	["skip", "<PROXY BUY:[ ](.*)>"], ["bvar", "<VARIABLE[ ](\\d+)[ ]BUY PRICE:[ ](\\d+)>"],
	["var", "<VARIABLE[ ](\\d+)[ ]SELL PRICE:[ ](\\d+)>"],
	["bitem", "<ITEM[ ](\\d+)[ ]BUY PRICE:[ ](\\d+)>"], ["skip", "<ITEM[ ](.*)[ ]BUY PRICE:[ ](\\d+)>"], ["item", "<ITEM[ ](\\d+)[ ]SELL PRICE:[ ](\\d+)>"], ["skip", "<ITEM[ ](.*)[ ]SELL PRICE:[ ](\\d+)>"],
	["skip", "<WEAPON[ ](.*)[ ]BUY PRICE:[ ](\\d+)>"], ["skip", "<WEAPON[ ](.*)[ ]SELL PRICE:[ ](\\d+)>"],
	["skip", "<ARMOR[ ](.*)[ ]BUY PRICE:[ ](\\d+)>"], ["skip", "<ARMOR[ ](.*)[ ]SELL PRICE:[ ](\\d+)>"]]
static var _rewards := {}
static var _mc_res: Array = []


## 基础记录（装备按 base）的 MoreCurrencies 价格 {"vars": {变量: 值}, "items": {物品: 数}（卖出报酬），
## "buy_vars": {变量: 值}, "buy_items": {物品: 数}（买入价）, "buy": 有无变量/物品买入价}
## 各表按备注行的先后；插件 unshift 进 xxxSellPrices／xxxBuyPrices，画价格时从右往左是倒序。
## 按名字的 <Item 名字 Buy Price> 正式数据里解析不到物品，不算；<Weapon/Armor x Buy Price> 的目标是独立装备，插件跳过。
static func sell_rewards(rec: Dictionary) -> Dictionary:
	if XXmasGear.sell_allowed(rec):
		# T844（D476）：西游档圣诞活动装备单件出售换锻造锤（2867），按实例实际品质计算，不走底件缓存
		return {"vars": {}, "items": {XXmasGear.SELL_HAMMER_ID: XXmasGear.sell_hammers(rec)}, "buy_vars": {}, "buy_items": {}, "buy": false}
	var base := _base_rec(rec)
	if XBabyAllActors.free_open and XBabyAllActors.is_horn(base):
		# 宝宝免费号角店开着：号角的额外货币买入价清空（installBabyAllActorsRuntime makeFree），卖出那部分不变
		var free: Dictionary = sell_rewards_raw(base).duplicate(true)
		free.buy_vars = {}
		free.buy_items = {}
		free.buy = false
		return free
	return sell_rewards_raw(rec)


static func sell_rewards_raw(rec: Dictionary) -> Dictionary:
	var base := _base_rec(rec)
	var pver := str(base.get("_tq_price_ver", ""))
	var key := "%s:%d%s" % [str(base.get("_table", _table_of(rec))), int(base.get("id", 0)), ("@" + pver) if pver != "" else ""]
	if _rewards.has(key):
		return _rewards[key]
	if _mc_res.is_empty():
		for pair in _MC_LINE:
			_mc_res.append([pair[0], RegEx.create_from_string("(?i)" + str(pair[1]))])
	var out := {"vars": {}, "items": {}, "buy_vars": {}, "buy_items": {}, "buy": false}
	for line in RegEx.create_from_string("[\\r\\n]+").sub(str(base.get("note", "")), "\n", true).split("\n"):
		for pair in _mc_res:
			var m: RegExMatch = pair[1].search(line)
			if m == null:
				continue
			if pair[0] in ["bvar", "bitem"]:
				out.buy = true
			var bucket: String = {"var": "vars", "item": "items", "bvar": "buy_vars", "bitem": "buy_items"}.get(pair[0], "")
			if bucket != "" and not out[bucket].has(int(m.get_string(1))):
				out[bucket][int(m.get_string(1))] = int(m.get_string(2))
			break
	_rewards[key] = out
	return out


static func _table_of(rec: Dictionary) -> String:
	if is_gear(rec):
		return "Weapons" if str(rec.get("kind", "")) == "weapon" else "Armors"
	return "Items"


static func _base_rec(rec: Dictionary) -> Dictionary:
	if is_gear(rec):
		return XDB.rec(_table_of(rec), int(rec.get("base", 0)))
	var r := XDB.rec("Items", int(rec.get("id", 0)))
	return r if not r.is_empty() else rec


static func has_sell_rewards(rec: Dictionary) -> bool:
	var r := sell_rewards(rec)
	return not r.vars.is_empty() or not r.items.is_empty()


## YEP_X_MoreCurrencies Window_ShopNumber.isDrawGoldCurrency：有变量/物品买入价且基础价为 0 时，数量窗不画金币三行（买、卖都按买入价判断）。
static func draws_gold(rec: Dictionary) -> bool:
	return not sell_rewards(rec).buy or int(rec.get("price", 0)) > 0


## Window_ShopSell.isEnabled（YEP_ShopMenuCore）：有价格，或有卖出报酬备注（MoreCurrencies 设 canSell）。
## 正式数据没有 <Can Sell>／<Cannot Sell>／<Price>／<Sell Price> 备注。
## installAlienationRuntime：异化装备不能在商店出售（Window_ShopSell.isEnabled）；installAlienationAdvanced 90：吞器占用的供体也不能
static func can_sell(rec: Dictionary) -> bool:
	return not rec.is_empty() and (int(rec.get("price", 0)) > 0 or has_sell_rewards(rec)) and XAlienation.mark(rec).is_empty() and not XFestRing.is_ring(rec) \
		and not XXmasGear.blocks_sell(rec) \
		and not XGearSpend.is_reward(XState.current, rec) \
		and not (XState.current != null and XAlienation.reserved(XState.current, rec)) \
		and not (XState.current != null and XTianqiJinran.is_benming(XState.current, rec))  # 法宝浸染本命锁（T598 J2，开关关着＝不锁）


## Scene_Shop.doSell(number)／XdRsData.hangUp.doSell：金币 sellingPrice×数量，报酬变量与物品各加 值×数量，再失去物品。
## 物品按 ID 减数量；装备移除该实例（身上的不经过这里）。
static func sell(s: XState, rec: Dictionary, number := 1) -> void:
	if XGearSpend.is_reward(s, rec):
		return  # 净印、遗物（T988）：同下，兜底
	if XTianqiJinran.is_benming(s, rec):
		return  # 法宝浸染本命锁（T598 J2）：兜底，哪条出售路漏查都卖不掉、也不给钱
	if XXmasGear.blocks_sell(rec, s):
		return  # 圣诞活动件（T798／T844）：非西游档或关闭出售开关时写入端兜底不给钱、不拿走
	if is_gear(rec) and XXmasGear.is_xmas(rec):
		# T844（D476／R1 P1-1／P2-1／P2-4）：先校验锻造锤容量能完整收下标示数量（上限 9999），收不下保留装备；
		# 确认扣包后再发锻造锤（防重复刷锤）；红袜子卖出仅在内存记离档，待存档写盘后由 after_save 落盘账本（借入件不记）
		if number <= 0:
			return
		var hammers := XXmasGear.sell_hammers(rec) * number
		if hammers <= 0 or not XXmasGear.can_receive_sell_hammers(s, rec, number):
			return
		if not s.lose_gear(rec):
			return
		if XXmas.is_stocking(rec):
			XXmasClock.on_stocking_sold(s, rec)
		s.gain_item(XXmasGear.SELL_HAMMER_ID, hammers)
		return
	s.gain_gold(selling_price(rec) * number)
	var r := sell_rewards(rec)
	for v in r.vars:
		s.set_variable(int(v), s.variable(int(v)) + int(r.vars[v]) * number)
	for id in r.items:
		s.gain_item(int(id), int(r.items[id]) * number)
	if is_gear(rec):
		if not XAlienation.reserved(s, rec):  # Adv:88 loseItem 包装：吞器占用的供体不失去（钱照给，见 sellable_gear）
			s.lose_gear(rec)
	else:
		s.gain_item(int(rec.get("id", 0)), -number)


## Scene_Shop.sellingPrice（YEP_ShopMenuCore：<Sell Price> 优先，否则 MV 半价向下取整）
static func selling_price(rec: Dictionary) -> int:
	if XXmasGear.is_bound(rec):
		return 0  # 圣诞活动件卖不掉（T798）：报价也按 0，多选出售合计不虚报
	var tq := XTianqiMoney.sell_price(rec)  # 天启篇金钱重构：装备卖价按品质（场钱），不看原价
	if tq >= 0:
		return tq
	if rec.has("sellPrice"):
		return int(rec.sellPrice)
	return int(rec.get("price", 0)) / 2


# ---- 买入 ----

## 停用的伙伴号角（installImportedBalanceRuntime：Scene_Shop.prepare 从商品里滤掉，Window_ShopBuy.isEnabled 也拦下）：
## 名单只在 XImportedBalance.DISABLED_HORNS 一处（新源 v0.29／v0.36 扩成 10 个，原来这里另有一份旧的 5 个）
const MAX_ITEMS := 9999         # $gameParty.maxItems（物品）；独立装备每件单独，maxItems 为 1
static var _proxy := {}


const PILL_ANCHOR := 1693       # Codex_PercentPills SHOP_ANCHOR
const PILL_KEYS := ["mhp", "mmp", "atk", "def", "mat", "mdf", "agi", "luk"]


## Scene_Shop.prepare 整条链对商品表的改写（切片商店用到的）：
## - Codex_PercentPills：商品里有 1693 时，把所有 <CodexPill: mhp…luk> 的物品追加到末尾（已有的不重复）；
## - installNativeRaceRuntime：旧版祝福进阶石按 CodexRaces.legacyItems 换成正规 ID，再去掉完全相同的行；
## - installImportedBalanceRuntime：滤掉停用的伙伴号角。
## - 兑换大厅 Map132（map_id＝132）追加伙伴号角与专属法宝（_lobby_additions）。
## installNativeOrbRuntime 撤下宝珠见下。参照：shop_buy_probe（不设地图）、map132_shop_probe（Map132 各店，tests/xiyou_map132_shop）。
## 原版各链在 prepare 之前改商品表、Codex_PercentPills 是插件（最里层），所以丹药最后追加。
static func shop_goods(goods: Array, map_id := 0) -> Array:
	var rows: Array = goods.map(func(g): return [int(g[0]), int(g[1]), int(g[2]), int(g[3])])
	rows = rows.filter(func(g): return not _orb_filtered(g))
	var races = XDB.table("CodexRaces")
	var legacy: Dictionary = races.get("legacyItems", {}) if races is Dictionary else {}
	var mapped := []
	for g in rows:
		if g[0] == 0 and legacy.has(str(g[1])):
			g[1] = int(legacy[str(g[1])])
		if not mapped.has(g):
			mapped.append(g)
	var horn_before := mapped.any(_is_horn_row)
	var out: Array = mapped.filter(func(g): return not (g[0] == 0 and XImportedBalance.horn_id_disabled(g[1])))
	if not XImportedBalance.canglong_horn_on_sale():
		out = out.filter(func(g): return not (g[0] == 0 and g[1] == XImportedBalance.CANGLONG_HORN))  # 苍龙破晓号角要等 rift2 过场之后才上架（Kyo 11-15）
	if not XImportedBalance.xufeng_horn_on_sale():
		out = out.filter(func(g): return not (g[0] == 0 and g[1] == XImportedBalance.XUFENG_HORN))  # 徐凤年号角要等 rift3 过场之后才上架（D262）
	if not XImportedBalance.rimuru_horn_on_sale():
		out = out.filter(func(g): return not (g[0] == 0 and g[1] == XImportedBalance.RIMURU_HORN))  # 利姆露号角要等四阶过场后才上架（T708）
	if XRimuru.fabao_127_delisted():
		out = out.filter(func(g): return not (g[0] == 2 and g[1] == XRimuru.ARM_FABAO))  # 利姆露法宝 127 从铁匠铺下架（Kyo 12-05 第三问，T708）
	out = XAlienHide.filter_goods(out)  # installAlienationHide 包 Window_ShopBuy.makeItemList：隐藏生效时不卖六件异化物品（O-283）
	out = XTianqiPetHide.filter_goods(out)  # 天启篇隐藏宠物：不卖宠物物品
	out = XFabaoFeed.filter_goods(out)  # 法宝经验丹下架（O-401）
	if map_id == LOBBY_MAP:
		_lobby_additions(out, horn_before)
	if out.any(func(g): return g[0] == 0 and g[1] == PILL_ANCHOR):
		var db: Array = XDB.table("Items")
		for i in range(1, db.size()):
			var key := str(db[i].get("meta", {}).get("CodexPill", "")).strip_edges() if db[i] is Dictionary else ""
			if PILL_KEYS.has(key) and not out.any(func(g): return g[0] == 0 and g[1] == i):
				out.append([0, i, 0, 0])
	return XTianqiLedger.filter_pill_goods(out)  # 天启篇丹药下架（伤害加成总账期三）：淬元丹追加之后再滤


## 兑换大厅 Map132 的商品追加（各运行时包 Scene_Shop.prepare，后装的先跑；都在调用旧 prepare 之前改商品表，已有的不重复）：
## 1. installNativeBindingChargeRuntime：伙伴号角店追加备注 <CodexTusu: horn>／<CodexXuan: horn> 的号角（按物品 ID 顺序）；
## 2. installNativeGuyuRuntime：伙伴号角店追加谷雨号角（第一个带 <GuyuHorn> 的物品）；3. installNativeYunshangRuntime：云裳号角 2941；
##    这三层在滤停用号角之前，所以「是不是号角店」按滤前算（horn_before）。
## 4. installImportedBalanceRuntime：先滤停用号角，再给伙伴号角店追加小猫号角 2899；
## 5～7. 饿狼 2940、宿傩 2938、伏黑甚尔 2936：商品里有波风水门号角 2788 才追加；
## 8. 黄泉／镜流：有 2788 追加 2931、2932；有《暴爽秘籍》783／792 时改追加 2933、2934（后一条覆盖前一条）；
## 9. 米拉：伙伴号角店追加 2904；并删掉 Map132 任何店里的黑龙心鳞 4577（清旧版加进去的法宝）；
## 10. 渡鸦：伙伴号角店追加 2902；有 <Magic Weapon> 防具的店（不朽法宝店）追加冥河断罪镰 4001。
## 限购不在这里：这些号角与 4001 都带 shopStockCountMax 1（XShopStock）；原版米拉／甚尔／渡鸦在 prepare 之后给旧档把没记过的库存补成 1，
## 重制没记过的库存本来就按上限算，新局结果相同，不移植（不迁移 MV 旧存档）。
const LOBBY_MAP := 132
const LOBBY_LINK_HORN := 2788
const LOBBY_BOOKS := [783, 792]
const LOBBY_YUNSHANG_HORN := 2941
const LOBBY_CAT_HORN := 2899
const LOBBY_LINK_HORNS := [2940, 2938, 2936]   # 饿狼、宿傩、伏黑甚尔（装入顺序）
const LOBBY_MIRA_HORN := 2904
const LOBBY_MIRA_HEART := 4577
const LOBBY_RAVEN_HORN := 2902
const LOBBY_RAVEN_ARTIFACT := 4001
const LOBBY_LIUYING_HORN := 3063   # installLiuyingRuntime v0.60.02：有 2788 的不朽号角货架追加流萤号角（库里要真有这个号角，旧源没有）
static var _binding_horns: Array = []
static var _guyu_horn := -1


static func _is_horn_row(g: Array) -> bool:
	return g[0] == 0 and str(XDB.rec("Items", g[1]).get("name", "")).begins_with("伙伴号角：")


static func _push(out: Array, kind: int, id: int) -> void:
	if id > 0 and not out.any(func(g): return g[0] == kind and g[1] == id):
		out.append([kind, id, 0, 0])


static func _lobby_horn_ids() -> void:
	if _guyu_horn >= 0:
		return
	_guyu_horn = 0
	var re := RegEx.create_from_string("(?i)<Codex(?:Tusu|Xuan):\\s*horn\\s*>")
	var db: Array = XDB.table("Items")
	for i in range(1, db.size()):
		if not db[i] is Dictionary:
			continue
		if re.search(str(db[i].get("note", ""))) != null:
			_binding_horns.append(i)
		if _guyu_horn == 0 and (db[i].get("meta", {}).has("GuyuHorn") or str(db[i].get("note", "")).to_lower().contains("<guyuhorn")):
			_guyu_horn = i


static func _lobby_additions(out: Array, horn_before: bool) -> void:
	_lobby_horn_ids()
	if horn_before:
		for id in _binding_horns:
			_push(out, 0, id)
		_push(out, 0, _guyu_horn)
	# 流萤的 prepare 包装在谷雨与云裳之间（参照里 3063 排在 2943 之后、2941 之前）
	if out.any(func(g): return g[0] == 0 and g[1] == LOBBY_LINK_HORN) and str(XDB.rec("Items", LOBBY_LIUYING_HORN).get("name", "")) == "伙伴号角：" + XTextFix.actor_name(XLiuying.ACTOR, "流萤"):
		_push(out, 0, LOBBY_LIUYING_HORN)
	if horn_before:
		_push(out, 0, LOBBY_YUNSHANG_HORN)
	var horn := out.any(_is_horn_row)
	if horn:
		_push(out, 0, LOBBY_CAT_HORN)
	var has := func(id): return out.any(func(g): return g[0] == 0 and g[1] == id)
	if has.call(LOBBY_LINK_HORN):
		for id in LOBBY_LINK_HORNS:
			_push(out, 0, id)
	var yomi := []
	if has.call(LOBBY_LINK_HORN):
		yomi = [2931, 2932]
	if out.any(func(g): return g[0] == 0 and LOBBY_BOOKS.has(g[1])):
		yomi = [2933, 2934]
	for id in yomi:
		_push(out, 0, id)
	if out.any(_is_horn_row):
		_push(out, 0, LOBBY_MIRA_HORN)
	for i in range(out.size() - 1, -1, -1):
		if out[i][0] == 2 and out[i][1] == LOBBY_MIRA_HEART:
			out.remove_at(i)
	if out.any(_is_horn_row):
		_push(out, 0, LOBBY_RAVEN_HORN)
	if horn_before and XRimuru.stones_on_sale():
		_push(out, 0, XRimuru.ITEM_STONE_SMALL)
		_push(out, 0, XRimuru.ITEM_STONE_LARGE)
	if out.any(func(g): return g[0] == 2 and str(XDB.rec("Armors", g[1]).get("note", "")).to_lower().contains("<magic weapon>")):
		_push(out, 2, LOBBY_RAVEN_ARTIFACT)


## 宝珠运行时（installNativeOrbRuntime）：宝珠改为副本掉落，Scene_Shop.prepare 先从商品表滤掉宝珠物品（CodexOrbs 的新宝珠
## items、神秘珠 bands、原作宝珠 legacyRefund；shopKeep 里的保留），再交给其余改写；商品表非空而全被滤掉时，商店一打开就提示并关闭。
const ORB_SHOP_TEXT := "宝珠已改为副本掉落：刷副本首领得神秘珠，到宝珠坊鉴定"


static func is_orb_item(id: int) -> bool:
	var cfg = XOrbs.config()  # T518：天启篇读新表（含水风两族 3301～3310）；西游档同原表
	if cfg.is_empty():
		return false
	var key := str(id)
	return cfg.get("items", {}).has(key) or cfg.get("legacyRefund", {}).has(key) \
		or cfg.get("bands", []).any(func(b): return int(b.get("itemId", 0)) == id)


static func _orb_filtered(g: Array) -> bool:
	var cfg = XOrbs.config()
	return not cfg.is_empty() and int(g[0]) == 0 and is_orb_item(int(g[1])) \
		and not cfg.get("shopKeep", []).any(func(k): return int(k) == int(g[1]))


## 商品表非空、滤掉宝珠后为空（Scene_Shop._codexOrbOnly）
static func shop_orb_only(goods: Array) -> bool:
	return not goods.is_empty() and goods.all(func(g): return _orb_filtered([int(g[0]), int(g[1])]))


## 商品记录（goods 的类型 0物品/1武器/2防具 + ID）：装备补上 kind、base，买入各函数据此认表
static func shop_rec(kind: int, id: int) -> Dictionary:
	if kind == 0:
		return XDB.rec("Items", id)
	var r := XDB.rec("Weapons" if kind == 1 else "Armors", id)
	if r.is_empty():
		return r
	r = r.duplicate()
	r.kind = "weapon" if kind == 1 else "armor"
	r.base = id
	return r


## <Proxy Buy: x>（YEP_X_MoreCurrencies）：买到的是同表的另一件（数字是 ID，否则按名字，同名取 ID 最大的）；0 为没有。
## 插件读数据库时把代购件的名字、图标、说明（物品还有效果，装备还有能力）抄到商品上。
static func proxy_buy(rec: Dictionary) -> int:
	var table := _table_of(rec)
	var key := "%s:%d" % [table, int(rec.get("base", rec.get("id", 0)))]
	if _proxy.has(key):
		return _proxy[key]
	var id := 0
	var m := RegEx.create_from_string("(?i)<PROXY BUY:[ ](.*)>").search(str(_base_rec(rec).get("note", "")))
	if m:
		var v := m.get_string(1)
		if v.is_valid_int():
			id = int(v)
		else:
			var db: Array = XDB.table(table)
			for i in range(1, db.size()):
				if db[i] is Dictionary and str(db[i].get("name", "")).to_upper() == v.to_upper():
					id = i
	_proxy[key] = id
	return id


## 商品的显示记录：有代购时抄上代购件的名字、图标、说明（Copy Name/Icon/Help 均为 true）。
## item 是 shop_rec 的商品记录（装备带 kind/base，才能按武器／防具表查代购）；返回的是表里的原始记录或其副本。
static func shop_display(item: Dictionary) -> Dictionary:
	var rec := _base_rec(item)
	var pid := proxy_buy(item)
	if pid <= 0:
		return rec
	var src := XDB.rec(_table_of(item), pid)
	var out := rec.duplicate()
	for k in ["name", "iconIndex", "description"]:
		out[k] = src.get(k, out.get(k))
	return out


## CodexZhenqi.progressFloor：进度层数 = 变量 20 − 1（0～33）
static func progress_floor(s: XState) -> int:
	return clampi(int(s.variable(20)) - 1, 0, 33)


## 祝福进阶石（installNativeRaceRuntime 改 Window_ShopBuy.isEnabled）：CodexRaces.stones 第 k 件（k 从 0）要进度层数 ≥ bands[k][0]
static func stone_locked(s: XState, rec: Dictionary) -> bool:
	if is_gear(rec):
		return false
	var races = XDB.table("CodexRaces")
	if not races is Dictionary:
		return false
	var k: int = races.get("stones", []).map(func(x): return int(x)).find(int(rec.get("id", 0)))
	return k >= 0 and progress_floor(s) < int(races.bands[k][0])


## installBossDifficultyRuntime：超强者（CodexBossDifficulty.superStrongIds）仅限地狱及以上难度出战、获取与招募。
const SUPER_STRONG_IDS := [106, 101, 100, 102, 104, 127, 124, 96, 120, 107, 108, 122, 123, 141, 142, 143, 144, 145, 146, 147, 148, 149, 150, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167, 168, 169, 171, 172, 173, 175]
## 持久挑战开关（不看副本事件临时改的敌方难度）；混沌难度（原生 ID 9）也在地狱之上
const SUPER_SWITCHES := [2494, 2489, 2487, 2483, 2461, 2462, 2463]
## 新原生接入的伙伴号角（D.recruitments：号角物品 → 角色）
const RECRUIT_HORNS := {494: 166, 2902: 167, 2904: 168, 2931: 169, 2932: 170, 2936: 171, 2938: 172, 2940: 173, 2941: 174, 2943: 175, 2945: 176, 2946: 177, 3063: 179}
const SUPER_NOTICE := "超强者仅限地狱及以上难度获取。"
static var _recruit_cache := {}
static var _super_ids: Array = []


## 超强者名单：SUPER_STRONG_IDS ＋ 备注带 <CodexSuperStrong> 的角色（174／176／177）。原版 installNativeBindingChargeRuntime
## B.syncSuperStrong 在开战（BattleManager.setup）和读档时把后者并进 D.superStrongIds，之后出战、获取、招募、Boss 加成都按它算；
## 重制总是算进去（原版只有新局后还没打过仗、也没读过档的那一段不算）。
static func super_strong_ids() -> Array:
	if _super_ids.is_empty() and XTier.tagged():
		_super_ids = XTier.ids(XTier.SUPER)  # v0.44 起名单就是 <KyoTier:超强者>（CodexTier 原地重建 superStrongIds）
		_super_ids.erase(XGojo.ACTOR)  # 重制新加的五条悟只在天启篇（天启篇读 XTianqiSkills 名单），缓存里不留他
	if _super_ids.is_empty():
		_super_ids = SUPER_STRONG_IDS.duplicate()
		for a in XDB.table("Actors"):
			if a is Dictionary and str(a.get("note", "")).to_lower().contains("<codexsuperstrong>") and not _super_ids.has(int(a.id)):
				_super_ids.append(int(a.id))
	return _super_ids


static func is_super_strong(actor_id: int) -> bool:
	return super_strong_ids().has(actor_id)


static func super_enabled(s: XState) -> bool:
	# installBabyAllActorsRuntime：宝宝路线视同已开放超强者
	return SUPER_SWITCHES.any(func(id): return s.switch(id)) or s.difficulty == 9 or XBabyAllActors.active(s)


static func can_acquire_actor(s: XState, actor_id: int) -> bool:
	# 天启篇：获取不限难度（阵容和通关招募自己按难度出人），只限同一场上阵人数（enforce_party）
	if XTianqi.active(s):
		return true
	return not is_super_strong(actor_id) or super_enabled(s)


## D.recruitActorId：号角表 → 备注 <CodexRecruitActor: n> → 效果公共事件里唯一的一条「加入队伍」(129)；其余物品为 0
static func recruit_actor_id(rec: Dictionary) -> int:
	if rec.is_empty() or is_gear(rec):
		return 0
	var id := int(rec.get("baseItemId", rec.get("id", 0)))
	if _recruit_cache.has(id):
		return _recruit_cache[id]
	var out := 0
	if RECRUIT_HORNS.has(id):
		out = RECRUIT_HORNS[id]
	else:
		var tag := RegEx.create_from_string("(?i)<CodexRecruitActor:\\s*(\\d+)>").search(str(rec.get("note", "")))
		if tag != null:
			out = int(tag.get_string(1))
		else:
			var found := []
			for e in rec.get("effects", []):
				if int(e.code) != 44:
					continue
				for c in XDB.rec("CommonEvents", int(e.dataId)).get("list", []):
					if int(c.code) == 129 and int(c.parameters[1]) == 0 and not found.has(int(c.parameters[0])):
						found.append(int(c.parameters[0]))
			out = found[0] if found.size() == 1 else 0
	_recruit_cache[id] = out
	return out


static func can_acquire_item(s: XState, rec: Dictionary) -> bool:
	if XTianqi.horn_blocked(s, rec):
		return false  # 天启篇：号角整套不用（招募改大厅通关抽角色）
	if XTianqiLedger.pill_delisted(int(rec.get("id", 0))) and not rec.has("instanceId"):
		return false  # 天启篇丹药下架（伤害加成总账期三）：「使用」不可用
	return can_acquire_actor(s, recruit_actor_id(rec))


static func acquisition_notice() -> void:
	XToast.show_text(SUPER_NOTICE)


## ---- 出战限制（D.enforceParty／canDeploy，参照 mv_oracle/super_deploy_probe.cjs） ----
const DEPLOY_NOTICE := "超强者仅限地狱及以上难度出战，已移至替补。"
const TIANQI_DEPLOY_NOTICE := "本难度同一场最多上阵 %d 名超强者，多的已移出出战栏。"
## D57／D77（XTianqi.HELPER_RULES）：助力位不许放超强者的档清出助力位；证道上场多出的超强者挪进助力位
const TIANQI_HELPER_NOTICE := "本难度助力位不能放超强者，已移出出战栏。"
const TIANQI_TO_HELPER_NOTICE := "本难度同一场最多上阵 %d 名超强者，多的已移至助力位。"
## deploymentNotice：清出过超强者的那份 XState（只在内存，不进存档）；回地图／开整队页时弹一次
static var _deploy_notice: WeakRef = null
## 那次清理要弹的话（HELPER_RULES 下按清理种类拼好；空＝照旧按难度选一句）
static var _deploy_notice_text := ""


## D.canDeploy：不是超强者，或已开挑战开关／混沌难度
## 天启篇：超强者上限只算上场的前 4 格；HELPER_RULES 下助力位只有证道能放超强者、整栏校验（_tianqi_can_deploy），关掉时助力位不限；slot＝要放进的格（整队页换人时传，先模拟换完再数），-1 只问能不能编进来
## 天启篇存档按天启篇档位名单（XTianqiSkills），原版档照 super_strong_ids
static func _super_in(s: XState, actor_id: int) -> bool:
	return XTianqiSkills.is_super(actor_id, true) if XTianqi.active(s) and XTianqiSkills.ENABLED and XTianqiSkills.TIERS else is_super_strong(actor_id)


static func can_deploy(s: XState, actor_id: int, slot := -1) -> bool:
	if XTianqi.active(s) and XTianqi.HELPER_RULES:
		return _tianqi_can_deploy(s, actor_id, slot)
	if XTianqi.active(s):
		if not _super_in(s, actor_id) or slot < 0 or slot == XTianqi.HELPER_SLOT:
			return true  # 不指定格时总能放进助力位
		var after: Array = s.battle_slots.duplicate()
		var at := after.find(actor_id)
		if at >= 0:
			after[at] = after[slot]
		after[slot] = actor_id
		return after.slice(0, XTianqi.FIGHTERS).filter(func(id): return _super_in(s, int(id))).size() <= XTianqi.super_cap(s)
	return can_acquire_actor(s, actor_id)


## D.enforceParty：出战栏里的超强者换成 0，只把这些空出的格按 party 顺序补上「不是超强者、不在出战栏」的角色（补不满留 0）；
## 原本就空的格不动，party 不重排、角色仍在队伍里。有清出返回 true 并记下提示。
## XState 的 battle_members／init_battle_slots／add_actor／rearrange_actors 前后都调（原版还包 swapOrderBattleMembers、changeBattleMax，重制没有这两处）。
static func enforce_party(s: XState) -> bool:
	if s == null or s.battle_slots.size() != XState.MAX_BATTLE_MEMBERS:
		return false
	if XTianqiBrand.swap_hold(s):
		return false  # T086-a：这份存档有一场没收口的战斗带着发作换人留底（九死、炼狱超强者临时坐助力位），收口还原之前不清
	if XTianqi.active(s) and XTianqi.HELPER_RULES:
		return _tianqi_enforce(s)
	var cap := XTianqi.super_cap(s)  # 天启篇：按格序留前 cap 个超强者，多的清出；原版档 -1
	if cap < 0 and super_enabled(s):
		return false
	var vacancies := []
	var kept := 0
	for i in (XTianqi.FIGHTERS if cap >= 0 else s.battle_slots.size()):  # 天启篇：助力位不算
		if _super_in(s, int(s.battle_slots[i])):
			if cap >= 0 and kept < cap:
				kept += 1
				continue
			vacancies.append(i)
			s.set_battle_slot(i, 0)  # 出战栏写入都走 XState.set_battle_slot（天启篇全弱者通关资格在那里记）
	if vacancies.is_empty():
		return false
	# 原版另要求 isAppeared（隐藏角色不补）；重制没有隐藏角色
	var reserves := []
	for id in s.party:
		if not _super_in(s, id) and not s.battle_slots.has(id):
			reserves.append(id)
	for i in vacancies:
		s.set_battle_slot(i, reserves.pop_front() if not reserves.is_empty() else 0)
	_deploy_notice = weakref(s)
	_deploy_notice_text = ""
	return true


## Scene_Map／Scene_Party.start 包装：先清，再 flush
static func deploy_start(s: XState) -> void:
	enforce_party(s)
	flush_deploy_notice(s)


## D.flushDeploymentNotice：弹一次「已移至替补」；提示属于别的 XState（已读档换掉）时不弹也不清
static func flush_deploy_notice(s: XState) -> void:
	if _deploy_notice == null:
		return
	var owner = _deploy_notice.get_ref()
	if owner != s:
		return
	_deploy_notice = null
	var text := _deploy_notice_text
	_deploy_notice_text = ""
	if text == "":
		text = TIANQI_DEPLOY_NOTICE % XTianqi.super_cap(s) if XTianqi.active(s) else DEPLOY_NOTICE
	XToast.show_text(text)


## ---- 天启篇整栏规则（D57／D76／D77，XTianqi.HELPER_RULES） ----

## 出战栏（5 格）合不合规：上场前 4 格超强者 ≤ super_cap；助力位是超强者时本档要 helper_super。只读，不迁移、不调 battle_members／helper。
static func tianqi_slots_ok(s: XState, slots: Array) -> bool:
	if slots.size() != XState.MAX_BATTLE_MEMBERS:
		return false
	var supers := 0
	for i in XTianqi.FIGHTERS:
		supers += 1 if int(slots[i]) > 0 and _super_in(s, int(slots[i])) else 0
	if supers > XTianqi.super_cap(s):
		return false
	var h := int(slots[XTianqi.HELPER_SLOT])
	return h <= 0 or not _super_in(s, h) or XTianqi.helper_super_ok(s)


## 整队页把 actor_id 放进 slot：先模拟换完整栏（他原来在栏里就和 slot 里的人对调），再整栏校验——
## 不管放进去的是不是超强者（非超强者挪进助力位会把助力位的超强者顶上场，旧写法漏了）。
## slot < 0：只问能不能编进来（名单半透明用）＝至少有一格放得下。
static func _tianqi_can_deploy(s: XState, actor_id: int, slot: int) -> bool:
	if s.battle_slots.size() != XState.MAX_BATTLE_MEMBERS:
		return true
	if slot < 0:
		for i in XState.MAX_BATTLE_MEMBERS:
			if _tianqi_can_deploy(s, actor_id, i):
				return true
		return false
	if slot >= XState.MAX_BATTLE_MEMBERS or (actor_id > 0 and not s.party.has(actor_id)):
		return false  # 越界格、不在队伍里的角色放不进
	var after: Array = s.battle_slots.duplicate()
	var at := after.find(actor_id) if actor_id > 0 else -1
	if at >= 0:
		after[at] = after[slot]
	after[slot] = maxi(actor_id, 0)
	return tianqi_slots_ok(s, after)


## 整队页两格对调（翻页键）后合不合规
static func can_swap_slots(s: XState, a: int, b: int) -> bool:
	if a < 0 or b < 0 or a >= XState.MAX_BATTLE_MEMBERS or b >= XState.MAX_BATTLE_MEMBERS:
		return false
	if not XTianqi.active(s) or not XTianqi.HELPER_RULES or s.battle_slots.size() != XState.MAX_BATTLE_MEMBERS:
		return true
	var after: Array = s.battle_slots.duplicate()
	var t = after[a]
	after[a] = after[b]
	after[b] = t
	return tianqi_slots_ok(s, after)


## 天启篇清理（读档、进图、开整队页、battle_members 前都会走）：先在副本上算出最终 5 格，再逐格写回（只写变了的格，走 set_battle_slot）。
## 1. 上场前 4 格按格序留前 super_cap 个超强者，多的拿出来；
## 2. 助力位是超强者而本档不许（九死、炼狱的旧档）→ 拿出来（去替补）；
## 3. 证道（本档许可）：助力位不是超强者（或空）时，第 1 步拿出来的第一个超强者挪进助力位，助力位原来的人去替补（D77）；
##    助力位已经是超强者就都去替补；
## 4. 空出来的格（第 1 步的上场格，第 2 步的助力位）按 party 顺序补「不是超强者、不在出战栏」的人，补不到留 0。
##    原来的助力位在 party 里排在替补前面，所以第 3 步之后他通常就补回空出的上场格（等于和第 3 个超强者对调）。
## 原本就空的格不动；party 不重排、角色都还在队伍里；已合规时什么都不写、不提示（幂等）。
static func _tianqi_enforce(s: XState) -> bool:
	var slots: Array = s.battle_slots.duplicate()
	var cap := XTianqi.super_cap(s)
	var helper_ok := XTianqi.helper_super_ok(s)
	var extras := []
	var vacancies := []
	var kept := 0
	for i in XTianqi.FIGHTERS:
		var id := int(slots[i])
		if id > 0 and _super_in(s, id):
			if kept < cap:
				kept += 1
				continue
			extras.append(id)
			vacancies.append(i)
			slots[i] = 0
	var hs := XTianqi.HELPER_SLOT
	var helper_banned := false
	if int(slots[hs]) > 0 and _super_in(s, int(slots[hs])) and not helper_ok:
		slots[hs] = 0
		helper_banned = true
		vacancies.append(hs)
	var to_helper := false
	if not extras.is_empty() and helper_ok and not (int(slots[hs]) > 0 and _super_in(s, int(slots[hs]))):
		slots[hs] = extras.pop_front()
		to_helper = true
	if slots == s.battle_slots:
		return false
	var reserves := []
	for id in s.party:
		if not _super_in(s, id) and not slots.has(id):
			reserves.append(id)
	for i in vacancies:
		slots[i] = reserves.pop_front() if not reserves.is_empty() else 0
	for i in slots.size():
		if int(slots[i]) != int(s.battle_slots[i]):
			s.set_battle_slot(i, int(slots[i]))  # 出战栏写入都走 XState.set_battle_slot（天启篇全弱者通关资格在那里记）
	var parts := []
	if to_helper:
		parts.append(TIANQI_TO_HELPER_NOTICE % cap)
	if not extras.is_empty():
		parts.append(TIANQI_DEPLOY_NOTICE % cap)
	if helper_banned:
		parts.append(TIANQI_HELPER_NOTICE)
	_deploy_notice = weakref(s)
	_deploy_notice_text = "".join(parts)
	return true



## Window_ShopBuy.isEnabled 整条链（price 为商品的买入价，指定价格优先）：停用号角、进阶石层数、
## MoreCurrencies 变量/物品买入价都够、YEP_ItemCore 独立装备该类不超过 9999 件、MV 价格不超过金钱且物品未满。
## 超强者伙伴号角限地狱及以上（installBossDifficultyRuntime，can_acquire_item）已移植；未移植：轮回随机阵容限制（installReincarnationRandomRuntime）。
## KMS_ShopInventory 库存在 XShop._buy_enabled 另乘（XShopStock，链的最后一环）。
static func can_buy(s: XState, rec: Dictionary, price: int) -> bool:
	if rec.is_empty():
		return false
	var is_armor_rec := (is_gear(rec) and str(rec.get("kind", "")) == "armor") or rec.has("atypeId")
	var is_gear_rec := is_gear(rec) or is_armor_rec or rec.has("wtypeId")
	if not is_gear_rec and XImportedBalance.horn_id_disabled(int(rec.get("id", 0)), s):
		return false
	if not is_gear_rec and int(rec.get("id", 0)) == XImportedBalance.RIMURU_HORN and not XImportedBalance.rimuru_horn_on_sale(s):
		return false
	if not is_gear_rec and XRimuru.stone_buy_blocked(s, int(rec.get("id", 0))):
		return false
	if is_armor_rec and int(rec.get("base", rec.get("id", 0))) == XRimuru.ARM_FABAO and XRimuru.fabao_127_delisted(s):
		return false
	if not is_gear_rec and not can_acquire_item(s, rec):
		return false
	if stone_locked(s, rec):
		return false
	var r := sell_rewards(rec)
	for v in r.buy_vars:
		if s.variable(int(v)) < int(r.buy_vars[v]):
			return false
	for id in r.buy_items:
		if s.item_count(int(id)) < int(r.buy_items[id]):
			return false
	if is_gear_rec:
		var kind := str(rec.get("kind", "armor" if is_armor_rec else "weapon"))
		if s.gear.filter(func(e): return e.kind == kind).size() >= MAX_ITEMS:
			return false
		return price <= s.gold
	return price <= s.gold and s.item_count(int(rec.id)) < MAX_ITEMS


## Scene_Shop.maxBuy：持有上限余量（物品 9999−持有，独立装备 1），有价格时再受金钱限制，MoreCurrencies 再按各变量/物品取整
static func max_buy(s: XState, rec: Dictionary, price: int) -> int:
	var mx := 1 if is_gear(rec) else MAX_ITEMS - s.item_count(int(rec.get("id", 0)))
	if XBabyAllActors.free_open and XBabyAllActors.is_horn(rec):
		mx = mini(mx, 1)  # 宝宝免费号角店：每次最多 1 支
	if price > 0:
		mx = mini(mx, s.gold / price)
	var r := sell_rewards(rec)
	for v in r.buy_vars:
		mx = mini(mx, floori(s.variable(int(v)) / float(r.buy_vars[v])))
	for id in r.buy_items:
		mx = mini(mx, s.item_count(int(id)) / int(r.buy_items[id]))
	return mx


## Scene_Shop.doBuy(number)：doBuyGold 扣金币与各变量、物品买入价×数量，doBuyItem 得到商品（有代购时得到代购件）
## source：天启篇装备随机身份的来源前缀（商店传「shop|地图|库存组」，这里接上商品），见 XTianqiRandom.on_register
static func buy(s: XState, rec: Dictionary, price: int, number := 1, source := "") -> void:
	s.gain_gold(-price * number)
	var r := sell_rewards(rec)
	for v in r.buy_vars:
		s.set_variable(int(v), s.variable(int(v)) - int(r.buy_vars[v]) * number)
	for id in r.buy_items:
		s.gain_item(int(id), -int(r.buy_items[id]) * number)
	var pid := proxy_buy(rec)
	var id := pid if pid > 0 else int(rec.get("id", 0))
	if is_gear(rec):
		s.gain_gear(str(rec.get("kind", "weapon")), id, number, "" if source == "" else "%s|%s:%d" % [source, str(rec.get("kind", "weapon")), id])
	else:
		s.gain_item(id, number)


## 一键出售指令（installUnifiedQualityRuntime 改写 Window_OnekeySellCommand）：七档中含旧档 0～14 的各一行
static func onekey_grades() -> Array:
	var cfg := XQuality.config()
	var out := []
	for g in cfg.names.size():
		if onekey_members(g).size() > 0:
			out.append({"grade": g, "text": "出售%s品质" % cfg.names[g]})
	return out


## 一键出售窗的指令（installSafeSellRuntime 改写 makeCommandList）：开着安全出售时先一行「保留词条：门槛」（grade −1，确定循环门槛），
## 各档改叫「出售X装备」；关着时同 onekey_grades
static func onekey_commands(s: XState) -> Array:
	var out := onekey_grades()
	if not XSafeSell.ENABLED:
		return out
	out = out.map(func(r): return {"grade": r.grade, "text": str(r.text).trim_suffix("品质") + "装备"})
	out.push_front({"grade": -1, "text": "保留词条：" + XSafeSell.label(s)})
	return out


static func onekey_members(g: int) -> Array:
	var grades: Array = XQuality.config().itemGrades
	var out := []
	for q in range(mini(grades.size(), 15)):
		if int(grades[q]) == g:
			out.append(q)
	return out


## 出售筛选（一键出售 sellUnifiedQuality 与挂机自动卖出 OnekeyWPSell 共用）：背包（不含身上）里备注品质在 legacy（旧档 0～14／15 的列表）里、
## 没有锁定（is_locked，装备按名字带「[锁定]」）的装备，按背包顺序。没有品质备注的跳过。
## 两处原版只差旧档范围：一键出售只含 0～14（onekey_members），自动卖出含 SellWA 全部开着的档（sell_legacy，含 15）。
## 吞器占用的供体：挂机卖出原版挡了（Adv:89）；一键出售原版照卖、loseItem 被挡（Adv:88）只给钱不扣件，onekey 时按 O-118 决定
static func sellable_gear(s: XState, legacy: Array, onekey := false) -> Array:
	var out := []
	XAlienation.begin_batch(s)  # O-441：整批查吞器供体表
	for e in s.gear:
		var q := str(e.get("meta", {}).get("quality", "")).strip_edges()
		# 异化装备跳过：原版挂机卖出（XdRsData.hangUp.doSell）挡了；一键出售原版没挡，这里一并跳过（O-081）
		if q.is_valid_int() and legacy.has(int(q)) and not is_locked(s, e) and XAlienation.mark(e).is_empty() and not XFestRing.is_ring(e) \
				and not XXmasGear.is_bound(e) \
				and not XGearSpend.is_reward(s, e) \
				and not XTianqiJinran.is_benming(s, e) \
				and (onekey and not XAlienation.o_reserved_onekey or not XAlienation.reserved(s, e)):
			out.append(e)
	XAlienation.end_batch()
	return out


## Scene_Shop.sellUnifiedQuality：sellable_gear（该档旧档 0～14）逐件 doSell(1)。
## 卖价为 0 的也卖掉（原版现行代码不查价格）。返回 [件数, 金额]。
## 安全出售开着时（O-293）改走 XSafeSell.plan（七档成员含旧档 15、没品质备注按旧档 1、按保留原因留下）。
static func onekey_sell(s: XState, g: int) -> Array:
	if XSafeSell.ENABLED:
		return XSafeSell.sell_plan(s, XSafeSell.plan(s, g))
	var gold := 0
	var list := sellable_gear(s, onekey_members(g), true)
	XAlienation.begin_batch(s)  # O-441：整批查吞器供体表
	for e in list:
		gold += selling_price(e)
		sell(s, e, 1)
	XAlienation.end_batch()
	return [list.size(), gold]
