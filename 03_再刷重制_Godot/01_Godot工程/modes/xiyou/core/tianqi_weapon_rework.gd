class_name XTianqiWeaponRework
## T771 启封撤专武（设计稿 天启篇_专武撤除与替代武器_v0.2 第八节卡 A，D338／D339）：
## - 75 把角色专武（除利姆露 W93）启封不再产出、不再显示：发放总闸（XState.gain_gear／item_gain_blocked）、掉落行、商店、配方、初始装备。
## - 靠专武才有的招牌机制改成角色自带：双持、招牌普攻、甘雨双系、紫霞溅射、骨毒、佛陀真身、夜瞳、三誓、斩杀线
##   （表里的在 skill_rework.json tune.T771；要代码的在这里）。
## - 旧专武吸取（技能 10455）、七印专武刻印停用。
## 只在天启篇生效；西游档零改动。启封没有老档，不写迁移。
## 回退开关 RETIRE_EXCLUSIVE_WEAPONS：false 回到改前（改完要 XTianqiSkills.reload_table()，tune.T771 跟着这个开关）。

static var RETIRE_EXCLUSIVE_WEAPONS := true

# ---- cc 暂定、待 Kyo 过目的数（协调 12-10 同意先按这个做；表里的几个在 tune.T771）----

## 角色自带双持、自带招牌普攻的等级
const INNATE_LEVEL := 35
## 甘雨普攻沿用「轻击·流天箭术」的等级
const GANYU_LEVEL := 1
## 紫霞剑气最后一段命中后，其余敌人吃这一段实际伤害的比例
const SPLASH_RATE := 0.5
## 紫霞剑气一轮几段（第 3、6、9…段算「最后一段」）
const SPLASH_SEGMENTS := 3

## 双持的角色（刘备、张三丰）→ 等级
const DUAL := {13: INNATE_LEVEL, 86: INNATE_LEVEL}
## 角色 → [普攻技能, 等级]：刘备、张无忌、夏娜、李逍遥、白晶晶、甘雨
const ATTACKS := {13: [2864, INNATE_LEVEL], 87: [5848, INNATE_LEVEL], 154: [10556, INNATE_LEVEL],
	165: [10753, INNATE_LEVEL], 76: [10720, INNATE_LEVEL], 106: [7222, GANYU_LEVEL]}
## 紫霞：角色、剑气技能
const SPLASH_ACTOR := 70
const SPLASH_SKILLS := [2774, 2399]

# ---- 停用的东西 ----

## 停产的 75 把专武（数据库武器号；利姆露 93 不在内）
const WEAPONS := [52, 53, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 85, 86, 87, 88, 89, 90, 91, 92, 94,
	1526, 1527, 1528, 1529, 1530, 1543, 1544, 1545, 1546, 1547, 1548, 1619, 1620, 1621, 1622, 1687, 1689, 1690, 1691, 1692, 1693,
	1694, 1695, 1696, 1698, 1699, 1700, 1702, 1703, 1704, 1925, 1926, 1927, 2005, 2006, 2007, 2008, 2009, 2019, 2020, 2021, 2022,
	2023, 2222, 4000, 4003, 4004]
## 专武图纸、碎片（配方不出了，材料也不给）
const ITEMS := [252, 253, 1053, 1054, 1055, 1056, 1580, 1581, 1582, 1583, 1584, 1585, 1590, 1591, 1747, 1748, 1749, 1750, 1751, 1752,
	1753, 1754, 1755, 1776, 1777, 1778, 1779]
## 专武打造配方（CP_Crafting 配方号）
const RECIPES := [102, 103, 104, 105, 106, 144, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197, 202, 203, 204, 205, 450, 451, 454, 455]

## 初始就带专武的角色（天虎令）换成的普通武器：2 练习剑
const PLAIN_WEAPON := 2
## 事件给专武时改给的武器：绝世好剑开封失败（Map139 狗灵儿）不给 1687，把没开封的那把还给玩家
const EVENT_SWAP := {1687: 1577}

## 只给专武刷孔、合武器的一护事件：没有专武就没事做，启封不出（剧情推进不在这几个事件里，T771 逐页核过）
const HIDDEN_EVENTS := {"145:11": true, "234:26": true, "234:45": true, "234:46": true, "234:49": true}
## 一护剧情里提到斩月在不在背包的台词（同一事件还管剧情，不能整件藏）→ [含这段, 换成]。占位文字，待小A 审
const MESSAGES := {
	"43:23": [["简单的刷孔", "死神之力，已经在你身体里了。"], ["背包没有斩月", "去吧，别停下脚步。"]],
	"45:10": [["简单的刷孔", "卍解的感觉，记住了吗？"], ["背包没有卍解-斩月", "继续你的冒险吧！"], ["你还没获得斩月？", "时候未到，先去觉醒死神之力。"]],
	"213:2": [["简单的刷孔", "卍解的感觉，记住了吗？"], ["背包没有卍解-斩月-II", "继续你的冒险吧！"], ["你还没获得斩月-II？", "时候未到，再去磨炼磨炼。"]],
}


static func on(s: XState = null) -> bool:
	return RETIRE_EXCLUSIVE_WEAPONS and XTianqi.active(s if s != null else XState.current)


static func retired(kind: String, base: int) -> bool:
	return kind == "weapon" and WEAPONS.has(base)


## XState.gain_gear：这件启封不给
static func blocks_gear(s: XState, kind: String, base: int) -> bool:
	return retired(kind, base) and on(s)


## XState.item_gain_blocked：专武图纸、碎片启封不给
static func blocks_item(s: XState, id: int) -> bool:
	return ITEMS.has(id) and on(s)


## 事件指令 127：这件被停用时改给哪把（没有替换的返回原号，随后由 gain_gear 挡下）
static func event_weapon(s: XState, kind: String, base: int) -> int:
	return int(EVENT_SWAP.get(base, base)) if blocks_gear(s, kind, base) else base


## 商店货架去掉专武、专武图纸（[种类 0 物品／1 武器／2 防具, 编号, …]）
static func shop_goods(s: XState, goods: Array) -> Array:
	if not on(s):
		return goods
	return goods.filter(func(g): return not ((int(g[0]) == 1 and WEAPONS.has(int(g[1]))) or (int(g[0]) == 0 and ITEMS.has(int(g[1])))))


## 掉落行去掉专武、专武图纸（kind 1 物品／2 武器／3 防具）
static func drop_rows(s: XState, rows: Array) -> Array:
	if rows.is_empty() or not on(s):
		return rows
	return rows.filter(func(r): return not ((int(r.get("kind", 0)) == 2 and WEAPONS.has(int(r.get("id", 0)))) or (int(r.get("kind", 0)) == 1 and ITEMS.has(int(r.get("id", 0))))))


## 打造配方启封不显示
static func blocks_recipe(s: XState, id: int) -> bool:
	return RECIPES.has(id) and on(s)


## 初始装备的武器号（XActor.init_equips）
static func start_weapon(base: int) -> int:
	return PLAIN_WEAPON if WEAPONS.has(base) and RETIRE_EXCLUSIVE_WEAPONS and XTextFix.tq_on() else base  # 读档建角色时按目标档判


static func hides(map_id: int, event_id: int) -> bool:
	return HIDDEN_EVENTS.has("%d:%d" % [map_id, event_id]) and on()


static func rewrite_message(s: XState, map_id: int, event_id: int, msg: Dictionary) -> Dictionary:
	if not on(s):
		return msg
	var rules: Array = MESSAGES.get("%d:%d" % [map_id, event_id], [])
	var joined := "\n".join(msg.get("lines", []))
	for r in rules:
		if joined.contains(str(r[0])):
			msg["lines"] = [str(r[1])]
			break
	return msg


# ---- 角色自带的招牌机制 ----

static func innate_dual(a: XActor) -> bool:
	return DUAL.has(a.actor_id) and a.level >= int(DUAL[a.actor_id]) and on()


## 自带的招牌普攻技能号；没有是 0
static func innate_attack(a: XActor) -> int:
	var r = ATTACKS.get(a.actor_id)
	return int(r[0]) if r is Array and a.level >= int(r[1]) and on() else 0


## 紫霞剑气：这一下算不算最后一段、溅射多少（XTianqiSkills.after_apply 调，f＝这次行动的帧）。
## 只记账，伤害在行动收尾（end_action）落，不再过公式、不再触发命中类效果；单体战没有别的敌人就什么都不加
static func note_splash(u, skill, t, r: Dictionary, f: Dictionary) -> void:
	if not (u is XActor) or u.actor_id != SPLASH_ACTOR or not t is XEnemy or not SPLASH_SKILLS.has(int(skill.get("id", 0))) or not on():
		return
	var n := int(f.get("t771_seg", 0)) + 1
	f.t771_seg = n
	if n % SPLASH_SEGMENTS != 0 or bool(r.get("missed", false)) or bool(r.get("evaded", false)) or float(r.get("hp", 0.0)) <= 0.0:
		return
	var pend: Array = f.get("t771_splash", [])
	pend.append([t, floorf(float(r.hp) * SPLASH_RATE)])
	f.t771_splash = pend


## 溅射正在结算：四骑士的「打过混子」记号看它（和弱者词条的派生标记同口径：派生伤害不算主动打过混子）
static var deriving := false


## 溅射的候选：和群攻同一套嘲讽过滤（混子全体嘲讽期间只剩混子；瘟疫挑衅者群体不受限），再去掉主目标
static func splash_pool(logic, u, skill: Dictionary, main) -> Array:
	var group := skill.duplicate()
	group.scope = 2  # 溅射按群攻的口径过滤，不是单体
	var list: Array = logic.alive(logic.enemies)
	list = XTianqiHorsemen.filter_targets(logic, u, list)
	list = XTianqiPlagueAlien.filter_targets(logic, u, group, list)
	return list.filter(func(e): return e is XEnemy and e.is_alive() and not is_same(e, main))


## 行动收尾落溅射伤害，返回日志。
## T771 R2：走 BattleLogic.horseman_strike（正常 execute_hp_damage 入口：首领阶段锁／七首之龙段底、护盾、生存锁血与保命都在里面）；
## 候选走 splash_pool（群攻同款嘲讽过滤）；整段标成派生伤害（push_kind DERIVED＋deriving：不记「打过混子」、不进弱者词条直接命中，
## 混子之盾累计和承伤照过）；记账按实际扣血（1 HP 的旁敌只记 1、盾全吸收的不进连击）。
## 每个旁敌每条记账只结算一次，主目标被第三段打死照样溅射，溅射本身不再触发溅射（note_splash 只在 after_apply 里调）
static func splash(logic, f: Dictionary) -> Array:
	var logs := []
	var u = f.get("u")
	if u == null:
		return logs
	for p in f.get("t771_splash", []):
		for e in splash_pool(logic, u, f.skill, p[0]):
			var before: float = e.hp
			XTianqiWeakAffix.push_kind(logic, XTianqiWeakAffix.DERIVED)
			deriving = true
			var r: Dictionary = logic.horseman_strike(u, e, f.skill, float(p[1]), false)
			deriving = false
			XTianqiWeakAffix.pop_kind(logic)
			var lost := maxf(0.0, before - e.hp)
			r.hp = lost
			r.record_hp = lost
			r.shown.hp = lost
			r.result.hpDamage = lost
			for row in r.popupQueue:
				if bool(row.get("hpAffected", false)):
					row.hpDamage = lost
			if lost <= 0.0:
				r.no_combo = true  # 盾全吸收：不算一次命中交给连击器
			logs.append(r)
	return logs
	for p in f.get("t771_splash", []):
		for e in logic.alive(logic.enemies):
			if not is_same(e, p[0]):
				logs.append(logic.horseman_strike(u, e, f.skill, float(p[1]), false))
	return logs
