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
const MOUNT_IDS := [8211, 8212, 8213, 8214]   # 四只坐骑（驯鹿成群，不含合成产物 8215）
const SUIT_PIECES := [4102, 8201, 8202, 8203, 8204, 8205]   # 圣诞老人套装六件

const WINE_FEW := 10      # 暂定：少量
const WINE_NORMAL := 30   # 暂定：一般
const WINE_MANY := 100    # 暂定：大量
const SOUL_FULL_STOCKING := 100000  # 暂定：满袜在商店关后改给精魂

## 键 → 说明、奖励（wine 数额；title 称号号；soul 活动外的精魂）
const ROWS := {
	"enter_tree": {"name": "树下来客", "desc": "第一次进入诡异圣诞树", "icon": 350071, "wine": WINE_FEW},
	"lumberjack": {"name": "雪林伐木工", "desc": "树根副本累计通关 1000 次（哪档都算）", "icon": 350072, "wine": WINE_NORMAL},
	"winter_lord": {"name": "凛冬之主", "desc": "天灾或洪荒难度下通关树顶特殊挑战第三档", "icon": 350073, "title": 62},
	"reindeer_herd": {"name": "驯鹿成群", "desc": "四只坐骑都拿到过（合成用掉的也算）", "icon": 350074, "wine": WINE_MANY},
	"holy_rider": {"name": "圣夜驭者", "desc": "合成圣冬雪夜灵影", "icon": 350075, "title": 63},
	"all_red": {"name": "满身红装", "desc": "同时穿上圣诞老人套装六件", "icon": 350076, "wine": WINE_NORMAL},
	"regular": {"name": "熟客", "desc": "圣诞商店的装备都有过（见面礼送的也算）", "icon": 350077, "title": 64},
	"vigil": {"name": "守岁", "desc": "拿到圣诞老人的红袜子", "icon": 350078, "title": 61},
	"full_stocking": {"name": "满袜", "desc": "红袜子三格都吸满特效", "icon": 350079, "wine": WINE_NORMAL, "soul": SOUL_FULL_STOCKING},
}


static func is_xmas_ach(id: int) -> bool:
	return id >= int(XXmas.ACHIEVEMENT_RANGE[0]) and id <= int(XXmas.ACHIEVEMENT_RANGE[1])


## 当前档能不能看到圣诞成就（总开关开、西游档）
static func visible_now() -> bool:
	return XXmas.ENABLED and XXmas.current_is_xiyou()


## XAchievement._ensure 并进来的定义（原版插件同格式）；总开关关着整件不存在
static func achievement_defs() -> Dictionary:
	var out := {}
	if not XXmas.ENABLED:
		return out
	for key in ROWS:
		var r: Dictionary = ROWS[key]
		out[int(XXmas.ACHIEVEMENT_IDS[key])] = {"AcName": str(r.name), "AcType": TYPE, "AcIconId": int(r.icon),
			"AcTriggerT": str(r.desc), "AcShowText": reward_text(str(key))}
	return out


static func reward_text(key: String) -> String:
	var r: Dictionary = ROWS.get(key, {})
	if r.has("title"):
		return "奖励：称号「%s」" % str(XXmas.title_def(int(r.title)).get("name", ""))
	var t := "奖励：热红酒 ×%d" % int(r.get("wine", 0))
	if r.has("soul"):
		t += "（商店关闭后改给 %d 万精魂）" % (int(r.soul) / 10000)
	return t


## 称号表行 [{id, name, icon, color}]（并进 XDesignation.table；已解锁的永久可选，没解锁的只在西游档活动可见期列出）
static func title_rows() -> Array:
	var out := []
	if not XXmas.ENABLED:
		return out
	var during: bool = XXmas.current_is_xiyou() and XXmas.current_lobby_visible()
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
static func on_top_clear(s, tier: int, hard_or_honghuang: bool) -> bool:
	if tier == 2 and hard_or_honghuang:
		return grant(s, "winter_lord")
	return false


## 驯鹿成群：每得到一只活动坐骑调一次（含合成产物也可传，只记 MOUNT_IDS 内的）；合成用掉的不影响
static func on_mount_obtained(s, base_id: int) -> bool:
	if not XXmas.is_xiyou_save(s):
		return false
	if MOUNT_IDS.has(base_id):
		XXmas.record_history(s, "mounts", base_id)
	for m in MOUNT_IDS:
		if not XXmas.has_history(s, "mounts", m):
			return false
	return grant(s, "reindeer_herd")


## 圣夜驭者：合成圣冬雪夜灵影成功后调
static func on_holy_rider(s) -> bool:
	return grant(s, "holy_rider")


## 满身红装：传入当前实际穿戴的各件底号（武器 4102 与防具 8201～8205）；六个不同套件齐才算
static func check_all_red(s, worn_bases: Array) -> bool:
	for b in SUIT_PIECES:
		if not worn_bases.has(b):
			return false
	return grant(s, "all_red")


## 熟客：商店装备（含见面礼）每有一件调一次；shop_bases 为商店全部装备底号
static func on_shop_gear_owned(s, base_id: int, shop_bases: Array) -> bool:
	if not XXmas.is_xiyou_save(s):
		return false
	XXmas.record_history(s, "shop_owned", base_id)
	if shop_bases.is_empty():
		return false
	for b in shop_bases:
		if not XXmas.has_history(s, "shop_owned", int(b)):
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
