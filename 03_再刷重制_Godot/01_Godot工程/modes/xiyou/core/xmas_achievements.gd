class_name XXmasAchievements
extends RefCounted
## 圣诞活动 I 卡：九项成就（148～156）与四个纯展示称号（61～64）的定义、触发与奖励（设计稿 v0.6 第四、五节；D353～D374）。
## 约定：
## - 定义按固定编号并入 XAchievement／XDesignation（不按档建缓存）；显示、计数、触发按当前档过滤，启封档与空档完全看不到、触不了。
## - 触发入口全是 `on_*`／`check_*`，由 B（进树、商店、见面礼）、C（坐骑、穿戴）、D（树根、树顶）、E/H（合成、红袜、吸取）在事件成功后调用；
##   本类自己守西游档，非西游档一律不写、不发奖。
## - 先发奖再记成就：奖励用本档历史账 `ach_paid` 去重，发奖中途异常时下次触发会补发，不会重复发。
## - 称号写 XConfig.designations（全局），按 v0.6 所有存档共用；称号不加属性。
## - 奖励数额（热红酒、精魂）设计稿只写「少量／大量」，下面的数是占位（待 Kyo 定），改常量即可。

const TYPE := "节日"
const LUMBERJACK_GOAL := 1000
## 号段取 T796 表外号段（XXmas）：坐骑 XXmas.MOUNT_DROP_IDS（不含合成产物），套装 SUIT_WEAPON_ID＋SUIT_ARMOR_IDS，商店 SHOP_EQUIP_BASES。
## 武器表与防具表各自编号，所以一律带 kind（weapon／armor）比对，不收裸底号。

const WINE_FEW := 10      # 暂定：少量
const WINE_NORMAL := 30   # 暂定：一般
const WINE_MANY := 100    # 暂定：大量
const SOUL_FULL_STOCKING := 100000  # 暂定：满袜在商店关后改给精魂

## 键 → 说明、奖励（wine 数额；title 称号号；soul 活动外的精魂）
const ROWS := {
	"enter_tree": {"name": "树下来客", "desc": "首次探访诡异圣诞树", "icon": 350071, "wine": WINE_FEW},
	"lumberjack": {"name": "雪林伐木工", "desc": "累计通关树根活动副本 1000 次（任意档位）", "icon": 350072, "wine": WINE_NORMAL},
	"winter_lord": {"name": "凛冬之主", "desc": "在天灾或洪荒难度下通关树顶特殊挑战第三档", "icon": 350073, "title": 62},
	"reindeer_herd": {"name": "驯鹿成群", "desc": "曾获得树顶掉落的全部四只圣诞坐骑（已用于合成亦计入）", "icon": 350074, "wine": WINE_MANY},
	"holy_rider": {"name": "圣夜驭者", "desc": "合成坐骑「圣冬雪夜灵影」", "icon": 350075, "title": 63},
	"all_red": {"name": "满身红装", "desc": "由同一名角色同时装备圣诞老人套装全部六件", "icon": 350076, "wine": WINE_NORMAL},
	"regular": {"name": "熟客", "desc": "曾拥有圣诞商店的全部装备（含见面礼）", "icon": 350077, "title": 64},
	"vigil": {"name": "守岁", "desc": "获得「圣诞老人的红袜子」", "icon": 350078, "title": 61},
	"full_stocking": {"name": "满袜", "desc": "将「圣诞老人的红袜子」三个特效槽全部吸满", "icon": 350079, "wine": WINE_NORMAL, "soul": SOUL_FULL_STOCKING},
}


static func is_xmas_ach(id: int) -> bool:
	return id >= int(XXmas.ACHIEVEMENT_RANGE[0]) and id <= int(XXmas.ACHIEVEMENT_RANGE[1])


## XAchievement._ensure 并进来的定义（原版插件同格式）；固定编号、无条件注册（开关与档身份由 XAchievement.ids()／reward() 按调用时过滤）
static func achievement_defs() -> Dictionary:
	var out := {}
	for key in ROWS:
		var r: Dictionary = ROWS[key]
		out[int(XXmas.ACHIEVEMENT_IDS[key])] = {"AcName": str(r.name), "AcType": TYPE, "AcIconId": int(r.icon),
			"AcTriggerT": str(r.desc), "AcShowText": "", "AcEvalRewardText": reward_text(str(key))}
	return out


## 成就页「特殊奖励」栏的文字（页面自带「特殊奖励: 」前缀，这里不再加）
static func reward_text(key: String) -> String:
	var r: Dictionary = ROWS.get(key, {})
	if r.has("title"):
		return "称号「%s」" % str(XXmas.title_def(int(r.title)).get("name", ""))
	var t := "热红酒×%d" % int(r.get("wine", 0))
	if r.has("soul"):
		var soul := int(r.soul)
		t += "（商店关闭后改为%s）" % (("%d万精魂" % (soul / 10000)) if soul % 10000 == 0 else ("%d精魂" % soul))
	return t


## 称号表行 [{id, name, icon, color}]（并进 XDesignation.table；已解锁的永久可选，没解锁的只在西游档活动可见期列出）
static func title_rows() -> Array:
	var out := []
	if not XXmas.ENABLED:
		return out
	# 只在活动进行中与收尾期列出未解锁的；01-06 结束后没拿到的不再列 ???
	var cur = XState.current
	var during: bool = XXmas.current_is_xiyou() and (XXmas.active(cur) or XXmas.in_grace(cur))
	for t in XXmas.TITLES:
		if during or XDesignation.unlocked(int(t.id)):
			out.append({"id": int(t.id), "name": str(t.name), "icon": int(t.icon), "color": str(t.color)})
	return out


# ==== 内部：发奖＋记成就 ====

static func _paid(s, key: String) -> bool:
	return XXmas.has_history(s, "ach_paid", key)


## 触发一项成就：西游档、本档没拿过才处理。返回是否新达成。
static func grant(s, key: String) -> bool:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s) or not ROWS.has(key):
		return false
	var id := int(XXmas.ACHIEVEMENT_IDS[key])
	if XAchievement.party_has(s, id):
		return false
	if not _paid(s, key):
		var r: Dictionary = ROWS[key]
		if r.has("title"):
			XDesignation.unlock(int(r.title))
		else:
			var amount := int(r.get("wine", 0))
			# 满袜：商店关了（收尾期过后）改给精魂
			if r.has("soul") and not XXmas.shop_open(s):
				s.gain_gold(int(r.soul))
			elif amount > 0:
				XXmas.add_wine(s, amount)
		XXmas.record_history(s, "ach_paid", key)
	XAchievement.reward(id, s)
	return true


# ==== 九项触发入口 ====

## 树下来客：第一次进入诡异圣诞树
static func on_enter_tree(s) -> bool:
	return grant(s, "enter_tree")


## 雪林伐木工：树根副本每次通关调一次（哪档都算）；返回累计次数
static func on_root_clear(s) -> int:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s):
		return 0
	var n := int(XXmas.flag(s, "root_clears", 0)) + 1
	XXmas.set_flag(s, "root_clears", n)
	if n >= LUMBERJACK_GOAL:
		grant(s, "lumberjack")
	return n


## 凛冬之主：树顶第三档（tier 2）在天灾或洪荒难度下通关
static func on_top_clear(s, tier: int, disaster_or_honghuang: bool) -> bool:
	if tier == 2 and disaster_or_honghuang:
		return grant(s, "winter_lord")
	return false


## 驯鹿成群：每得到一只活动坐骑（防具表号）调一次（含合成产物也可传，只记 XXmas.MOUNT_DROP_IDS 内的）；合成用掉的不影响
static func on_mount_obtained(s, base_id: int) -> bool:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s):
		return false
	if XXmas.MOUNT_DROP_IDS.has(base_id):
		XXmas.record_history(s, "mounts", base_id)
	for m in XXmas.MOUNT_DROP_IDS:
		if not XXmas.has_history(s, "mounts", m):
			return false
	return grant(s, "reindeer_herd")


## 圣夜驭者：合成圣冬雪夜灵影成功后调
static func on_holy_rider(s) -> bool:
	return grant(s, "holy_rider")


## 满身红装：传入**同一名角色**当前实穿的装备记录 [{kind, base}]（kind 为 weapon／armor）；
## 要同时有武器礼物袋（XXmas.SUIT_WEAPON_ID）与防具五件（XXmas.SUIT_ARMOR_IDS）。武器表与防具表分开比对，不会和防具 4101／4102 撞号。
static func check_all_red(s, worn: Array) -> bool:
	if not _worn_has(worn, "weapon", int(XXmas.SUIT_WEAPON_ID)):
		return false
	for b in XXmas.SUIT_ARMOR_IDS:
		if not _worn_has(worn, "armor", int(b)):
			return false
	return grant(s, "all_red")


static func _worn_has(worn: Array, kind: String, base: int) -> bool:
	for w in worn:
		if w is Dictionary and str(w.get("kind", "")) == kind and int(w.get("base", -1)) == base:
			return true
	return false


static func _shop_key(kind: String, base: int) -> String:
	return "%s:%d" % [kind, base]


## 熟客：商店装备（含见面礼）每有一件调一次；kind 为 weapon／armor；shop_entries 默认取 T796 的 XXmas.SHOP_EQUIP_BASES（12 件）。
## 不在清单内的 (kind, base) 一律忽略，不落历史账。
static func on_shop_gear_owned(s, kind: String, base_id: int, shop_entries: Array = XXmas.SHOP_EQUIP_BASES) -> bool:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s):
		return false
	var listed := false
	for e in shop_entries:
		if str(e.kind) == kind and int(e.base) == base_id:
			listed = true
	if not listed:
		return false
	XXmas.record_history(s, "shop_owned", _shop_key(kind, base_id))
	for e in shop_entries:
		if not XXmas.has_history(s, "shop_owned", _shop_key(str(e.kind), int(e.base))):
			return false
	return grant(s, "regular")


## 守岁：红袜子真实入包后调
static func on_stocking_obtained(s) -> bool:
	return grant(s, "vigil")


## 满袜：每次吸取成功写入槽位后调；filled 为已吸满的格数，三格满才算
static func check_full_stocking(s, filled: int) -> bool:
	return filled >= 3 and grant(s, "full_stocking")


## 圣诞记录读取（给成就页或测试）：本档累计树根通关数
static func root_clears(s) -> int:
	return int(XXmas.flag(s, "root_clears", 0))


# ==== 各卡事件接线（xmas-integ 合批联调：原先九项入口在正式代码里没有任何调用方） ====

## XXmasShop.notify_achievement 的事件键 → 本类入口（B 卡：进树、商店／见面礼、红袜、合成）
## - enter_tree：大厅树第一次互动；shop_owned：商店兑换或见面礼每得一件（payload.kind／base）；
## - regular：B 卡在「商店全收齐」时发，这里按已购账把每件补登一次（幂等）；vigil：红袜真实入包；holy_rider：灵影合成成功
static func on_shop_event(s, event_key: String, payload: Dictionary = {}) -> void:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s):
		return
	match event_key:
		"enter_tree":
			on_enter_tree(s)
		"shop_owned":
			on_shop_gear_owned(s, str(payload.get("kind", "")), int(payload.get("base", 0)))
		"regular":
			for e in XXmas.SHOP_EQUIP_BASES:
				if XXmasShop.bought(s, _shop_key(str(e.kind), int(e.base))) > 0:
					on_shop_gear_owned(s, str(e.kind), int(e.base))
		"vigil":
			on_stocking_obtained(s)
		"holy_rider":
			on_holy_rider(s)


## D 卡 XXmasTrial.settle 结束时调（info＝开战上下文＋result：0 胜）：树根累计（伐木工）、树顶第三档天灾／洪荒（凛冬之主）
static func on_trial_settled(s, info: Dictionary) -> void:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s) or int(info.get("result", -1)) != 0 or info.is_empty():
		return
	if str(info.get("kind", "")) == XXmasTrial.KIND_ROOT:
		on_root_clear(s)
	elif str(info.get("kind", "")) == XXmasTrial.KIND_TOP:
		var hard := bool(info.get("honghuang", false)) or int(info.get("save_difficulty", 0)) == 6
		on_top_clear(s, int(info.get("tier", -1)), hard)


## C 卡换装（XEquipment.change 成功后）调：这名角色身上实穿的圣诞件够不够「满身红装」
static func on_equip_changed(s, a) -> void:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s) or a == null:
		return
	var worn := []
	for e in a.raw_equip_list():
		if e is Dictionary and not e.is_empty() and XXmas.is_xmas_gear(e):
			worn.append({"kind": str(e.get("kind", "")), "base": int(e.get("base", 0))})
	if worn.size() >= 1 + XXmas.SUIT_ARMOR_IDS.size():
		check_all_red(s, worn)


## H 卡 XAffixAbsorb.absorb 成功写槽后调：红袜子已吸的格数（前三格里非空的）
static func on_absorbed(s, target) -> void:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s) or not XXmas.is_stocking(target):
		return
	var filled := 0
	var rows: Array = XAffixAbsorb.absorptions(target)
	for i in range(mini(rows.size(), 3)):
		if rows[i] is Dictionary:
			filled += 1
	check_full_stocking(s, filled)

