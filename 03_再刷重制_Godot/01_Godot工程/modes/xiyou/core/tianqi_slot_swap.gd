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


static func on(s) -> bool:
	return ENABLED and s != null and XTianqiGear.on(s)


## 这件防具换成什么（[种类, 编号, 件数]）；不换为空
static func swap(s, armor_id: int) -> Array:
	return SWAP.get(armor_id, []) if on(s) else []


static func touches_item(id: int) -> bool:
	return id == BOX_ITEM and on(XState.current)


static func item_rec(rec: Dictionary) -> Dictionary:
	var out := rec.duplicate()
	out.name = BOX_NAME
	return out
