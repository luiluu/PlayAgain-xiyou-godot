class_name XTianqiSlotSwap
extends RefCounted
## T868（并 T866，项目经理cc 定表）：天启篇没有宝物、护符等栏位（XTianqiGear.ORDER），事件和挖宝直接给的这些装备换成能用的东西。
## 只认天启篇存档；商店货单另由 XTianqiGear.shop_goods 去掉，敌人掉落另由 reroll_drops 重抽。
## 换法：同品质同需求等级的项链／戒指（当层能戴优先，同一件最多顶两处）；没有合适首饰的给同价值养成材料。
## 不换：1844 知识贤者的放大镜（84 层图「魔塔之主」认证要持有）、639 黄金皇家徽章（贝特拉护符 846 的材料，846 是项链栏能用）；
## 4252／4256／4481／4482／4484／4485 只在蜜雪冰城（大厅 EV070 要宝宝难度开关 2481／2496，天启篇开不出）和已下架的大厅 EV068 里，走不到。
## 材料不用 270～273、455 这几种「精华液」：它们只能镶宝物，启封没有宝物栏（小A 1223批1 P1-1）。改用同价的护甲片和磨刀石。
## 4370 在 261 古磨刀石（攻击）与 265 古魔力晶片（魔攻）里取 261：启封招式按攻击结算的（1141 处）多于按魔攻的（744 处）。
## ENABLED = false 回到照原样发。

static var ENABLED := true

const BOX_ITEM := 776  # 装备盒:女娲石（公共事件 419 开出 2930）
const BOX_NAME := "装备盒:奥法之链"
## 原防具号 → [种类 "armor"／"item", 编号, 件数]
const SWAP := {
	160: ["armor", 161, 1], 165: ["armor", 150, 1], 490: ["armor", 327, 1], 493: ["armor", 342, 1], 924: ["armor", 837, 1],
	937: ["armor", 951, 1], 945: ["armor", 655, 1], 961: ["armor", 972, 1], 978: ["armor", 920, 1], 1031: ["armor", 842, 1],
	1087: ["armor", 981, 1], 1089: ["armor", 1108, 1], 1110: ["armor", 1109, 1], 1179: ["armor", 1265, 1], 1267: ["armor", 1196, 1],
	1543: ["armor", 1097, 1], 1544: ["armor", 951, 1], 1765: ["armor", 1835, 1], 2593: ["armor", 1036, 1], 2603: ["armor", 1581, 1],
	2683: ["armor", 2681, 1], 2930: ["armor", 3786, 1], 2970: ["armor", 3911, 1],
	383: ["item", 267, 1], 4367: ["item", 266, 1], 4386: ["item", 266, 1], 4370: ["item", 261, 1], 4389: ["item", 454, 1],
	# 星神护符 18 件（开拓…巡猎）
	4963: ["item", 268, 1], 4964: ["item", 268, 1], 4965: ["item", 1920, 1], 4966: ["item", 1920, 1],
	4967: ["item", 1953, 1], 4968: ["item", 1953, 1], 4969: ["item", 1954, 1], 4970: ["item", 1954, 1],
	4971: ["item", 1955, 1], 4972: ["item", 1955, 1], 4973: ["item", 1921, 1], 4974: ["item", 1921, 1],
	4975: ["item", 181, 1], 4976: ["item", 181, 1], 4977: ["item", 2530, 10], 4978: ["item", 2530, 10],
	4979: ["item", 1757, 5], 4980: ["item", 1757, 5],
}

## 只教「被藏配方」（XCrafting.is_deleted_slot_recipe，灵兽进化）的 63 张图纸：启封不上架、不掉、得不到；跟着 XCrafting.HIDE_DELETED_SLOT_RECIPES 走。
## 名单由专项 xiyou_t868_judgment 逐件核：能拿到的图纸至少教一条看得见的配方
const DEAD_BOOKS := [985, 986, 987, 988, 989, 990, 991, 992, 993, 994, 995, 996, 997, 998, 999, 1000, 1001, 1002, 1003, 1004, 1005,
	1575, 1579, 1593, 1594, 1595, 1596, 1597, 1598, 1599, 1600, 1601, 1602, 1603, 1604, 1605, 1606, 1607, 1608, 1609, 1610,
	1612, 1613, 1614, 1615, 1616, 1617, 1618, 1619, 1620, 1621, 1622, 1623, 1624, 1625, 1626, 1627, 1628, 1629, 1761, 1762, 1763, 1764]
## 学了也没有配方可做的 7 张：709、1999 教的是宝珠配方（一律不显示），其余教的配方只有西游档有（3045／3047／3055／3056 剑道争锋首领会掉，
## 3050 只在启封进不去的图 238 给）。启封同样不掉、得不到
const EMPTY_BOOKS := [709, 1999, 3045, 3047, 3050, 3055, 3056]
## 事件（指令 126，图 225）直接给的四张换成同价材料（都卖 1 肝帝积分）：图纸 → 物品
const BOOK_SWAP := {987: 1757, 1000: 1758, 1001: 1759, 1005: 1760}
## 只能打一次的首领必掉的图纸（T395，Kyo 11-22 定必掉）也换同价材料，照旧必掉：敌人号 → {图纸: 物品}
const SURE_DROP_SWAP := {983: {1001: 1759}}
## 去掉图纸后什么都不卖的商人，启封不出现："图:事件"。132:5 灵兽领养员（只卖灵兽和灵兽图纸）、106:20 演武商人（只卖 709）
const EMPTY_VENDORS := ["132:5", "106:20"]


static func on(s) -> bool:
	return ENABLED and s != null and XTianqiGear.on(s)


## 这件防具换成什么（[种类, 编号, 件数]）；不换为空
static func swap(s, armor_id: int) -> Array:
	return SWAP.get(armor_id, []) if on(s) else []


static func books_on(s) -> bool:
	return XCrafting.HIDE_DELETED_SLOT_RECIPES and s != null and XTianqiGear.on(s)


static func _useless(id: int) -> bool:
	return DEAD_BOOKS.has(id) or EMPTY_BOOKS.has(id)


static func dead_book(s, id: int) -> bool:
	return _useless(id) and books_on(s)


## 事件给的这件物品改给什么（不换返回原号）
static func event_item(s, id: int) -> int:
	return int(BOOK_SWAP.get(id, id)) if books_on(s) else id


## 货架去掉这些图纸（[种类 0 物品／1 武器／2 防具, 编号, …]）
static func shop_goods(s, goods: Array) -> Array:
	return goods.filter(func(g): return not (int(g[0]) == 0 and _useless(int(g[1])))) if books_on(s) else goods


## 这只敌人的掉落物品改给什么（不换返回原号）
static func drop_item(s, enemy_id: int, id: int) -> int:
	return int(SURE_DROP_SWAP.get(enemy_id, {}).get(id, id)) if books_on(s) else id


## 掉落行：必掉的那张换成材料（招牌键 sig 不动，照旧按原行判必掉），其余图纸去掉（kind 1 物品）
static func drop_rows(s, enemy_id: int, rows: Array) -> Array:
	if books_on(s):
		for r in rows:
			if int(r.get("kind", 0)) == 1:
				r["id"] = drop_item(s, enemy_id, int(r.get("id", 0)))
	return rows.filter(func(r): return not (int(r.get("kind", 0)) == 1 and _useless(int(r.get("id", 0))))) if books_on(s) else rows


static func hides(map_id: int, event_id: int) -> bool:
	return EMPTY_VENDORS.has("%d:%d" % [map_id, event_id]) and books_on(XState.current)


static func touches_item(id: int) -> bool:
	return id == BOX_ITEM and on(XState.current)


static func item_rec(rec: Dictionary) -> Dictionary:
	var out := rec.duplicate()
	out.name = BOX_NAME
	return out
