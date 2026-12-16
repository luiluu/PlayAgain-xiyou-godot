class_name XXmas
extends RefCounted
## 【小A·T796·未经审查】圣诞特别活动公共状态、日历、档身份守卫与表外号段总表（D353～D374）。
## 依据：重制设定/圣诞活动_v0.6_整理稿.md、协作交接/核查报告/圣诞_接口审_小o.md（P1-2、第五节、第六节 A 行）。
##
## 本模块是圣诞活动 B～I 卡的唯一公共底座：
## 1. 档身份守卫：整个圣诞活动只放西游档，天启篇零影响（显式 s 走 is_xiyou_save(s) == s is XState and not XTianqi.active(s)）。
##    全局开局开关、选中的游戏模式名和当前界面都不能替代档身份；空档（null）与天启篇档均返回 false、绝不建 flags。
## 2. 活动日历与阶段：12-20 起、12-24 圣诞老人到达、1-3 结束（树枯萎留残树）、收尾 3 天（1-3～1-5 仅开兑换）、1-6 圣诞老人离开（残树常驻合成）。
##    红袜子在线窗口：12-24 23:30～12-25 00:30（左闭右开 [23:30:00, 00:30:00)，即 23:29 否、23:30 是、00:29 是、00:30 否）。
##    测试可注入 TODAY_OVERRIDE（YYYY-MM-DD）或 NOW_OVERRIDE（YYYY-MM-DD HH:MM[:SS]）。
## 3. 存档 flags：统一收口于 s.flags[FLAG_KEY]；只读查询（peek_* / wine / flag / has_history）绝不建键，落奖/落进度才懒建。
## 4. 永久号段名册：锁定武器、防具、道具、敌人、敌群、技能、状态、套装、成就、称号、大厅事件与独立图标号段，避免 B～I 碰撞。
## 5. 可回退开关：ENABLED = false 时关闭活动开放与大厅补丁，已获得的永久装备／红袜／坐骑定义与日期解耦仍可读（见 XXmasRecords）。

## 总开关（false 关闭活动日历开放、挑战与大厅叠加层；已获得的永久装备定义仍常驻可读）
static var ENABLED := true

# ==== 活动日历配置（本机时间） ====

## 活动开始日（含当天）：大厅长出诡异圣诞树，树根副本、树顶挑战同时开放
static var START := "2026-12-20"
## 圣诞老人到达日（含当天）：开放见面礼、圣诞商店与坐骑合成
static var SANTA_START := "2026-12-24"
## 活动主体结束日（含当天起树枯萎留残树，进入收尾兑换期）
static var END_DATE := "2027-01-03"
## 收尾兑换天数（01-03～01-05 共 3 天只开兑换；01-06 圣诞老人离开，仅留残树合成）
static var GRACE_DAYS := 3

## 红袜子在线资格窗口（D358，左闭右开 [start, end)：23:30 入、00:30 出）
static var SOCK_WINDOW_START := "2026-12-24 23:30"
static var SOCK_WINDOW_END := "2026-12-25 00:30"

## 测试用时钟注入：
## - NOW_OVERRIDE 非空时优先（格式 "YYYY-MM-DD HH:MM" 或 "YYYY-MM-DD HH:MM:SS"），同时决定 today() 与 now_dict()
## - TODAY_OVERRIDE 非空时当作「今天」（格式 "YYYY-MM-DD"，时刻按 12:00:00）
static var TODAY_OVERRIDE := ""
static var NOW_OVERRIDE := ""

## 活动阶段常量
const PHASE_OFF := "off"            # 开关关闭、非西游档、空档或日期配置非法
const PHASE_BEFORE := "before"      # 早于 START（12-20 之前）
const PHASE_PRE_SANTA := "pre_santa"  # 12-20～12-23：树活、副本与挑战开、树旁预告
const PHASE_SANTA := "santa"        # 12-24～01-02：树活、副本与挑战开、圣诞老人到达（见面礼＋商店＋合成）
const PHASE_GRACE := "grace"        # 01-03～01-05：树枯萎留残树、副本/挑战/见面礼关、圣诞老人留 3 天只开兑换
const PHASE_ENDED := "ended"        # 01-06 起：圣诞老人离开、仅大厅残树常驻（可合成坐骑）

# ==== 存档 flags 键与绑定标记 ====

## 存档内圣诞数据统一挂在 s.flags[FLAG_KEY] 下（与 XFest.FLAG_KEY 平行）
const FLAG_KEY := "xmas_2026"
## 活动装备防刷绑定标记（仓库/法宝/出售共用）
const PUSH_DCT := "PushDct"
## 活动货币名（D359，热红酒存在 flags[FLAG_KEY]["wine"]，不占 Items 编号）
const CURRENCY_NAME := "热红酒"

# ==== 表外数据库号段锁定（全部 > 正式源表长且避让既有表外号段） ====
# 正式源表长基准（v0.62.12）：
#   Weapons=4005, Armors=8001（表内追至 8013）, Items=3064, Skills=10634,
#   States=2792, Enemies=2028, Troops=2030, EquipSuits=301, Map004 events=78（补丁占至 83 及 201～210）

const WEAPON_RANGE := [4101, 4110]
const ARMOR_RANGE := [8201, 8230]
const ITEM_RANGE := [3601, 3620]
const ENEMY_RANGE := [9701, 9730]
const TROOP_RANGE := [9701, 9720]
const SKILL_RANGE := [19701, 19740]
const STATE_RANGE := [19701, 19740]
const SUIT_RANGE := [351, 355]
const ACHIEVEMENT_RANGE := [148, 156]
const TITLE_RANGE := [61, 64]
const LOBBY_EVENT_RANGE := [84, 89]
const ICON_RANGE := [350000, 350099]

## 数据库表外范围总表（供 XXmasRecords 查表与碰撞校验）
const DB_RANGES := {
	"Weapons": WEAPON_RANGE,
	"Armors": ARMOR_RANGE,
	"Items": ITEM_RANGE,
	"Enemies": ENEMY_RANGE,
	"Troops": TROOP_RANGE,
	"Skills": SKILL_RANGE,
	"States": STATE_RANGE,
	"EquipSuits": SUIT_RANGE,
}

# ---- 武器（Weapons 4101～4110）----
const WEAPON_TREE := 4101          # 天灾圣诞树（70 级，不朽；挂灯＋霜木同化）
const WEAPON_GIFT_BAG := 4102      # 圣诞老人的礼物袋（50 级，传说；套装件，与天灾圣诞树互斥）

# ---- 防具（Armors 8201～8230）----
## 圣诞老人套装防具 5 件（与 WEAPON_GIFT_BAG 组成 6 件套）
const ARMOR_HAT := 8201            # 圣诞老人的帽子（头部，50 级，传说）
const ARMOR_ROBE := 8202           # 圣诞老人的红袍（盔甲，50 级，传说）
const ARMOR_PANTS := 8203          # 圣诞老人的厚绒裤（裤子，50 级，传说）
const ARMOR_BOOTS := 8204          # 圣诞老人的雪地靴（鞋子，50 级，传说）
const ARMOR_SHADOW := 8205         # 圣诞老人之影（形态 etypeId=19，无等级限制，传说；D370 豁免 1691）
## 圣诞商店五件散件（50 级，传说）
const ARMOR_HOLLY_RING := 8206     # 冬青棘环（项链，50 级，传说；领时四选一定死）
const ARMOR_FROST_BELL := 8207     # 冻铃（戒指，50 级，传说）
const ARMOR_SNOW_GLOVES := 8208    # 雪绒护手（护手，50 级，传说）
const ARMOR_GINGERBREAD := 8209    # 姜饼人（灵兽，50 级，传说）
const ARMOR_HOLLY_CROWN := 8210    # 枯冬青花冠（护符，50 级，传说）
## 圣诞坐骑 5 只（坐骑 etypeId=16；D370 全豁免 1691）
const ARMOR_MOUNT_DOG := 8211      # 凛冬巨型雪橇犬（史诗，1/50）
const ARMOR_MOUNT_ELK := 8212      # 圣冬麋鹿（传说，困难起 1/120）
const ARMOR_MOUNT_ELK_KING := 8213 # 圣冬麋鹿王（不朽，第三档天灾 1/500、洪荒 1/300）
const ARMOR_MOUNT_SLEIGH := 8214   # 圣诞老人的雪橇（不朽，第三档天灾 1/888、洪荒 1/666）
const ARMOR_MOUNT_SPIRIT := 8215   # 圣冬雪夜灵影（神话，雪橇＋麋鹿王合成；不可被红袜吸取）
## 特别礼物（神武 etypeId=17，无等级限制，不朽；袜中藏珍＋平安夜）
const ARMOR_STOCKING := 8216       # 圣诞老人的红袜子

const ALL_WEAPON_IDS := [WEAPON_TREE, WEAPON_GIFT_BAG]
const ALL_ARMOR_IDS := [
	ARMOR_HAT, ARMOR_ROBE, ARMOR_PANTS, ARMOR_BOOTS, ARMOR_SHADOW,
	ARMOR_HOLLY_RING, ARMOR_FROST_BELL, ARMOR_SNOW_GLOVES, ARMOR_GINGERBREAD, ARMOR_HOLLY_CROWN,
	ARMOR_MOUNT_DOG, ARMOR_MOUNT_ELK, ARMOR_MOUNT_ELK_KING, ARMOR_MOUNT_SLEIGH, ARMOR_MOUNT_SPIRIT,
	ARMOR_STOCKING,
]
## 圣诞老人套装（EquipSuits 351）组成
const SUIT_ID := 351
const SUIT_WEAPON_ID := WEAPON_GIFT_BAG
const SUIT_ARMOR_IDS := [ARMOR_HAT, ARMOR_ROBE, ARMOR_PANTS, ARMOR_BOOTS, ARMOR_SHADOW]
## 与天灾圣诞树互斥的两把活动武器（双持职业也不能同穿）
const EXCLUSIVE_WEAPON_PAIR := [WEAPON_TREE, WEAPON_GIFT_BAG]
## D370：不受状态 1691「难度适应」封印的圣诞底件（圣诞老人之影＋五坐骑）
const SEAL_1691_EXEMPT_ARMOR_IDS := [
	ARMOR_SHADOW,
	ARMOR_MOUNT_DOG, ARMOR_MOUNT_ELK, ARMOR_MOUNT_ELK_KING, ARMOR_MOUNT_SLEIGH, ARMOR_MOUNT_SPIRIT,
]
## 四只特殊挑战掉落坐骑（驯鹿成群成就与保底池）
const MOUNT_DROP_IDS := [ARMOR_MOUNT_DOG, ARMOR_MOUNT_ELK, ARMOR_MOUNT_ELK_KING, ARMOR_MOUNT_SLEIGH]
## 全部五只圣诞坐骑
const MOUNT_ALL_IDS := [ARMOR_MOUNT_DOG, ARMOR_MOUNT_ELK, ARMOR_MOUNT_ELK_KING, ARMOR_MOUNT_SLEIGH, ARMOR_MOUNT_SPIRIT]
## 圣诞商店全部装备（12 件，熟客成就口径：含见面礼送出的那件）
const SHOP_EQUIP_BASES := [
	{"kind": "weapon", "base": WEAPON_TREE, "req_level": 70},
	{"kind": "weapon", "base": WEAPON_GIFT_BAG, "req_level": 50},
	{"kind": "armor", "base": ARMOR_HAT, "req_level": 50},
	{"kind": "armor", "base": ARMOR_ROBE, "req_level": 50},
	{"kind": "armor", "base": ARMOR_PANTS, "req_level": 50},
	{"kind": "armor", "base": ARMOR_BOOTS, "req_level": 50},
	{"kind": "armor", "base": ARMOR_SHADOW, "req_level": 0},
	{"kind": "armor", "base": ARMOR_HOLLY_RING, "req_level": 50},
	{"kind": "armor", "base": ARMOR_FROST_BELL, "req_level": 50},
	{"kind": "armor", "base": ARMOR_SNOW_GLOVES, "req_level": 50},
	{"kind": "armor", "base": ARMOR_GINGERBREAD, "req_level": 50},
	{"kind": "armor", "base": ARMOR_HOLLY_CROWN, "req_level": 50},
]
## 见面礼随机池：商店的 50 级装备（10 件）
const SHOP_LV50_EQUIP_BASES := [
	{"kind": "weapon", "base": WEAPON_GIFT_BAG},
	{"kind": "armor", "base": ARMOR_HAT},
	{"kind": "armor", "base": ARMOR_ROBE},
	{"kind": "armor", "base": ARMOR_PANTS},
	{"kind": "armor", "base": ARMOR_BOOTS},
	{"kind": "armor", "base": ARMOR_HOLLY_RING},
	{"kind": "armor", "base": ARMOR_FROST_BELL},
	{"kind": "armor", "base": ARMOR_SNOW_GLOVES},
	{"kind": "armor", "base": ARMOR_GINGERBREAD},
	{"kind": "armor", "base": ARMOR_HOLLY_CROWN},
]

# ---- 敌人与敌群（Enemies 9701～9730、Troops 9701～9720）----
## 三档树根首领（副本）
const ENEMY_ROOT_T1 := 9701
const ENEMY_ROOT_T2 := 9702
const ENEMY_ROOT_T3 := 9703
const ROOT_ENEMY_IDS := [ENEMY_ROOT_T1, ENEMY_ROOT_T2, ENEMY_ROOT_T3]
## 三档树顶首领「噬冬古树」（特殊挑战）
const ENEMY_TOP_T1 := 9704
const ENEMY_TOP_T2 := 9705
const ENEMY_TOP_T3 := 9706
const TOP_BOSS_IDS := [ENEMY_TOP_T1, ENEMY_TOP_T2, ENEMY_TOP_T3]
## 三档可选中冻枝（噬冬古树挂人枝条）
const ENEMY_BRANCH_T1 := 9707
const ENEMY_BRANCH_T2 := 9708
const ENEMY_BRANCH_T3 := 9709
const TOP_BRANCH_IDS := [ENEMY_BRANCH_T1, ENEMY_BRANCH_T2, ENEMY_BRANCH_T3]
## 三档树根敌群与树顶敌群
const TROOP_ROOT_T1 := 9701
const TROOP_ROOT_T2 := 9702
const TROOP_ROOT_T3 := 9703
const ROOT_TROOP_IDS := [TROOP_ROOT_T1, TROOP_ROOT_T2, TROOP_ROOT_T3]
const TROOP_TOP_T1 := 9704
const TROOP_TOP_T2 := 9705
const TROOP_TOP_T3 := 9706
const TOP_TROOP_IDS := [TROOP_TOP_T1, TROOP_TOP_T2, TROOP_TOP_T3]

## 三档原守层者参照表（接口审 3.1；固定原守层者，不跟教派换替身，D372 不加低门槛）
const TIERS := [
	{"tier": 0, "key": "t1", "floor": 24, "ref_troop": 460, "ref_enemy": 527, "ref_enemy_phase2": 0,
		"root_enemy": ENEMY_ROOT_T1, "root_troop": TROOP_ROOT_T1,
		"top_boss": ENEMY_TOP_T1, "top_branch": ENEMY_BRANCH_T1, "top_troop": TROOP_TOP_T1},
	{"tier": 1, "key": "t2", "floor": 27, "ref_troop": 463, "ref_enemy": 531, "ref_enemy_phase2": 0,
		"root_enemy": ENEMY_ROOT_T2, "root_troop": TROOP_ROOT_T2,
		"top_boss": ENEMY_TOP_T2, "top_branch": ENEMY_BRANCH_T2, "top_troop": TROOP_TOP_T2},
	{"tier": 2, "key": "t3", "floor": 30, "ref_troop": 466, "ref_enemy": 534, "ref_enemy_phase2": 538,
		"root_enemy": ENEMY_ROOT_T3, "root_troop": TROOP_ROOT_T3,
		"top_boss": ENEMY_TOP_T3, "top_branch": ENEMY_BRANCH_T3, "top_troop": TROOP_TOP_T3},
]

# ---- 技能与状态（Skills 19701～19740、States 19701～19740）----
const SKILL_LANTERN_BURST := 19701    # 天灾圣诞树·挂灯满三盏引爆
const SKILL_SHADOW_ICE := 19702       # 圣诞老人之影·寒冰追加
const SKILL_SLED_CHARGE := 19703      # 凛冬巨型雪橇犬·雪原冲撞
const SKILL_ANTLER_COUNTER := 19704   # 圣冬麋鹿·鹿角回击
const SKILL_TREE_HANG := 19705        # 噬冬古树·挂树冻住
const SKILL_TREE_AOE := 19706         # 噬冬古树·寒冬主攻
const SKILL_BRANCH_STRIKE := 19707    # 冻枝技能

const STATE_LANTERN := 19701          # 挂灯标记（叠层 1～3）
const STATE_TREE_FROZEN := 19702      # 挂树冻住（独立来源，禁行动、禁普通治疗与解控）
const STATE_BELL_SLOW := 19703        # 冻铃开场降敏两回合
const STATE_ANTLER_HEAL_DOWN := 19704 # 鹿角回击大幅降低受治疗
const STATE_WINTER_PRESSURE := 19705  # 冬王威压（最多叠 3 层降攻/魔攻）
const STATE_GIFT_RAIN_DR := 19706     # 礼物雨 50% 减伤两回合
const STATE_GINGER_REVIVE := 19707    # 姜饼人下回合 30% 复活标记
const STATE_EVE_FIRST := 19708        # 平安夜 99 级下回合必定先手标记
const STATE_HOLLY_BASE := 19709       # 冬青棘环四选一预留（19709～19712）

# ---- 成就与称号（Achievements 148～156、Designations 61～64）----
const ACH_ENTER_TREE := 148           # 树下来客：第一次进入诡异圣诞树
const ACH_LUMBERJACK := 149           # 雪林伐木工：树根副本累计通关 1000 次
const ACH_WINTER_LORD := 150          # 凛冬之主：天灾或洪荒通关树顶第三档
const ACH_REINDEER_HERD := 151        # 驯鹿成群：四只坐骑都拿到过
const ACH_HOLY_RIDER := 152           # 圣夜驭者：合成圣冬雪夜灵影
const ACH_ALL_RED := 153              # 满身红装：同时穿上圣诞老人套装六件
const ACH_REGULAR := 154              # 熟客：圣诞商店装备都有过（含见面礼）
const ACH_VIGIL := 155                # 守岁：拿到红袜子
const ACH_FULL_STOCKING := 156        # 满袜：红袜子三格都吸满特效

const ACHIEVEMENT_IDS := {
	"enter_tree": ACH_ENTER_TREE,
	"lumberjack": ACH_LUMBERJACK,
	"winter_lord": ACH_WINTER_LORD,
	"reindeer_herd": ACH_REINDEER_HERD,
	"holy_rider": ACH_HOLY_RIDER,
	"all_red": ACH_ALL_RED,
	"regular": ACH_REGULAR,
	"vigil": ACH_VIGIL,
	"full_stocking": ACH_FULL_STOCKING,
}

## 四个纯展示称号（v0.6 第五节，全局所有存档共用，不带属性）
const TITLE_VIGIL := 61               # 守岁人（暖金）
const TITLE_WINTER_LORD := 62         # 凛冬之主（冰蓝）
const TITLE_HOLY_RIDER := 63          # 圣夜驭者（圣诞红）
const TITLE_REGULAR := 64             # 圣诞老人的熟客（雪白）

const TITLES := [
	{"id": TITLE_VIGIL, "key": "vigil", "name": "守岁人", "color": "#f4c95d", "icon": 350081},
	{"id": TITLE_WINTER_LORD, "key": "winter_lord", "name": "凛冬之主", "color": "#6ecbff", "icon": 350082},
	{"id": TITLE_HOLY_RIDER, "key": "holy_rider", "name": "圣夜驭者", "color": "#e5484d", "icon": 350083},
	{"id": TITLE_REGULAR, "key": "regular", "name": "圣诞老人的熟客", "color": "#f5f7fa", "icon": 350084},
]

# ---- 大厅地图与事件号段（Map004，避让原版 1～77、庆典 78～81、洪荒碑 82、黑池 83、漩涡 201～210）----
const LOBBY_MAP_ID := 4
const EV_TREE := 84                   # 诡异圣诞树／残树主交互
const EV_SANTA := 85                  # 圣诞老人（12-24～01-05）
const EV_NOTICE := 86                 # 树旁预告（12-20～12-23）
const EV_EXTRA_FIRST := 87            # 87～89 预留给多格树身／装饰占位事件
const EV_EXTRA_LAST := 89


# ==== 档身份守卫（P1-2 & 接口审第五节） ====

## 显式判西游档：只看实参 s，绝不偷读 XState.current 或全局开局开关。
## 空档（null）与启封档（XTianqi.active(s)）一律返回 false。
static func is_xiyou_save(s) -> bool:
	return s is XState and not XTianqi.active(s)


## 仅给无法传参的 UI／边界层使用：当前活跃档是不是西游档（空档与启封档返回 false）
static func current_is_xiyou() -> bool:
	return is_xiyou_save(XState.current)


## 给 XDB.rec / XDB.map 等数据库边界使用：
## 1) 若正在 XState.from_dict 读档期间（XTextFix._loading_tq != null），严格按目标档模式放行（解决冷启动／跨模式读档期间 XState.current 尚未切换的问题）
## 2) 非读档期间，严格按 is_xiyou_save(XState.current) 判断（空档与启封档均返回 false）
static func db_xiyou_allowed() -> bool:
	if XTextFix._loading_tq != null:
		return not bool(XTextFix._loading_tq)
	return is_xiyou_save(XState.current)


## 返回当前上下文的档模式标签（"xiyou" / "tianqi" / "none"），用于缓存键防跨模式串档
static func save_mode_tag(s = null) -> String:
	if s != null:
		if not (s is XState):
			return "none"
		return "tianqi" if XTianqi.active(s) else "xiyou"
	if XTextFix._loading_tq != null:
		return "tianqi" if bool(XTextFix._loading_tq) else "xiyou"
	if XState.current == null:
		return "none"
	return "tianqi" if XTianqi.active(XState.current) else "xiyou"


# ==== 时钟与严格日期解析 ====

## 清空全部时钟注入（测试收尾调用）
static func reset_clock_overrides() -> void:
	TODAY_OVERRIDE = ""
	NOW_OVERRIDE = ""


static func _days_in_month(y: int, m: int) -> int:
	match m:
		1, 3, 5, 7, 8, 10, 12:
			return 31
		4, 6, 9, 11:
			return 30
		2:
			var leap := (y % 4 == 0 and y % 100 != 0) or (y % 400 == 0)
			return 29 if leap else 28
	return 0


## 解析严格公历日期 "YYYY-MM-DD" → 从 1970-01-01 起的天数；非法格式或非法日期（如 2026-02-30）返回 -1
static func day_number(date: String) -> int:
	var text := date.strip_edges()
	var parts := text.split("-")
	if parts.size() != 3:
		return -1
	if parts[0].length() != 4 or parts[1].length() != 2 or parts[2].length() != 2:
		return -1
	if not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return -1
	var y := int(parts[0])
	var m := int(parts[1])
	var d := int(parts[2])
	var max_d := _days_in_month(y, m)
	if y < 1970 or max_d <= 0 or d < 1 or d > max_d:
		return -1
	var unix := int(Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d, "hour": 12, "minute": 0, "second": 0}))
	var back := Time.get_datetime_dict_from_unix_time(unix)
	if int(back.year) != y or int(back.month) != m or int(back.day) != d:
		return -1
	return int(floor(float(unix) / 86400.0))


## 解析严格日期时间 "YYYY-MM-DD HH:MM" 或 "YYYY-MM-DD HH:MM:SS"；非法返回 {}
static func parse_datetime(text: String) -> Dictionary:
	var s := text.strip_edges()
	var sp := s.split(" ")
	if sp.size() != 2:
		return {}
	if day_number(sp[0]) < 0:
		return {}
	var dp := sp[0].split("-")
	var tp := sp[1].split(":")
	if tp.size() != 2 and tp.size() != 3:
		return {}
	for part in tp:
		if part.length() != 2 or not part.is_valid_int():
			return {}
	var hh := int(tp[0])
	var mm := int(tp[1])
	var ss := int(tp[2]) if tp.size() == 3 else 0
	if hh < 0 or hh > 23 or mm < 0 or mm > 59 or ss < 0 or ss > 59:
		return {}
	return {
		"year": int(dp[0]),
		"month": int(dp[1]),
		"day": int(dp[2]),
		"hour": hh,
		"minute": mm,
		"second": ss,
	}


## 日期时间字符串转 Unix 秒数；非法返回 -1
static func datetime_unix(text: String) -> int:
	var dt := parse_datetime(text)
	if dt.is_empty():
		return -1
	return int(Time.get_unix_time_from_datetime_dict(dt))


## 当前本地日期时间字典（优先 NOW_OVERRIDE，其次 TODAY_OVERRIDE@12:00:00，否则系统时钟）；注入非法时返回 {}
static func now_dict() -> Dictionary:
	if NOW_OVERRIDE == "" and TODAY_OVERRIDE == "":
		XTestMode.sync_xmas_date()  # T808：仅本机测试模式解锁并开启时自动注入 GM 圣诞日期预设
	if NOW_OVERRIDE != "":
		return parse_datetime(NOW_OVERRIDE)
	if TODAY_OVERRIDE != "":
		if day_number(TODAY_OVERRIDE) < 0:
			return {}
		var dp := TODAY_OVERRIDE.strip_edges().split("-")
		return {"year": int(dp[0]), "month": int(dp[1]), "day": int(dp[2]), "hour": 12, "minute": 0, "second": 0}
	var d := Time.get_datetime_dict_from_system()
	return {
		"year": int(d.year),
		"month": int(d.month),
		"day": int(d.day),
		"hour": int(d.hour),
		"minute": int(d.minute),
		"second": int(d.second),
	}


## 当前日期 "YYYY-MM-DD"（若注入非法返回 ""）
static func today() -> String:
	var dt := now_dict()
	if dt.is_empty():
		return ""
	return "%04d-%02d-%02d" % [int(dt.year), int(dt.month), int(dt.day)]


## 当前 Unix 秒数（若注入非法返回 -1）
static func now_unix() -> int:
	var dt := now_dict()
	if dt.is_empty():
		return -1
	return int(Time.get_unix_time_from_datetime_dict(dt))


## 纯日历算术：指定日期（空＝今天）距 START 的天数序号（START 当天＝1，前一天＝0，非法返回 -9999）
static func day_index(date := "") -> int:
	var s_day := day_number(START)
	var t_day := day_number(today() if date == "" else date)
	if s_day < 0 or t_day < 0:
		return -9999
	return t_day - s_day + 1


# ==== 活动阶段与日历门控（全部先守西游档，再读时钟） ====

## 内部纯日期阶段计算（不判档，仅在确认允许后由 phase() 调用）
static func _calendar_phase() -> String:
	var start_d := day_number(START)
	var santa_d := day_number(SANTA_START)
	var end_d := day_number(END_DATE)
	var cur_d := day_number(today())
	if start_d < 0 or santa_d < 0 or end_d < 0 or cur_d < 0 or end_d < start_d:
		return PHASE_OFF
	if cur_d < start_d:
		return PHASE_BEFORE
	if cur_d < end_d:
		return PHASE_PRE_SANTA if cur_d < santa_d else PHASE_SANTA
	if cur_d < end_d + maxi(0, GRACE_DAYS):
		return PHASE_GRACE
	return PHASE_ENDED


## 返回指定存档 s 的圣诞活动阶段（先判 ENABLED 与西游档身份，不碰时钟于非西游档）
static func phase(s) -> String:
	if not ENABLED or not is_xiyou_save(s):
		return PHASE_OFF
	return _calendar_phase()


## 数据库／大厅边界使用的阶段查询（感知识别 XTextFix._loading_tq 与 XState.current）
static func current_phase() -> String:
	if not ENABLED or not db_xiyou_allowed():
		return PHASE_OFF
	return _calendar_phase()


## 活动主体进行中（12-20～01-02）：诡异圣诞树存活，树根副本与树顶挑战开放
static func active(s) -> bool:
	var p := phase(s)
	return p == PHASE_PRE_SANTA or p == PHASE_SANTA


## 树根副本／树顶挑战是否开放（同 active）
static func trial_open(s) -> bool:
	return active(s)


## 树旁预告阶段（12-20～12-23，圣诞老人尚未到来）
static func pre_santa(s) -> bool:
	return phase(s) == PHASE_PRE_SANTA


## 圣诞老人是否在大厅（12-24～01-05；01-06 离开）
static func santa_arrived(s) -> bool:
	var p := phase(s)
	return p == PHASE_SANTA or p == PHASE_GRACE


## 见面礼是否可领（仅 12-24～01-02；收尾期只开兑换）
static func welcome_gift_open(s) -> bool:
	return phase(s) == PHASE_SANTA


## 圣诞商店是否开放兑换（12-24～01-05，含 3 天收尾期）
static func shop_open(s) -> bool:
	return santa_arrived(s)


## 是否处于收尾兑换期（01-03～01-05）
static func in_grace(s) -> bool:
	return phase(s) == PHASE_GRACE


## 诡异圣诞树是否处于存活完整态（12-20～01-02）
static func tree_alive(s) -> bool:
	return active(s)


## 大厅是否显示枯萎残树（01-03 起常驻，含收尾期与结束后）
static func stump_visible(s) -> bool:
	var p := phase(s)
	return p == PHASE_GRACE or p == PHASE_ENDED


## 是否可合成圣冬雪夜灵影（12-24 起：活动中找圣诞老人，01-03 起找残树或收尾期圣诞老人）
static func craft_open(s) -> bool:
	var p := phase(s)
	return p == PHASE_SANTA or p == PHASE_GRACE or p == PHASE_ENDED


## 大厅是否需要圣诞叠加层／事件（12-20 起西游档恒有树或残树；活动前、非西游档、关开关为 false）
static func lobby_visible(s) -> bool:
	var p := phase(s)
	return p == PHASE_PRE_SANTA or p == PHASE_SANTA or p == PHASE_GRACE or p == PHASE_ENDED


## 数据库边界版 lobby_visible（给 XDB.map / keep_event 用）
static func current_lobby_visible() -> bool:
	var p := current_phase()
	return p == PHASE_PRE_SANTA or p == PHASE_SANTA or p == PHASE_GRACE or p == PHASE_ENDED


## 红袜子在线取样窗口（D358）：12-24 23:30 <= now < 12-25 00:30（先守 ENABLED 与西游档身份）
static func in_sock_window(s) -> bool:
	if not ENABLED or not is_xiyou_save(s):
		return false
	var start_u := datetime_unix(SOCK_WINDOW_START)
	var end_u := datetime_unix(SOCK_WINDOW_END)
	var cur_u := now_unix()
	if start_u < 0 or end_u <= start_u or cur_u < 0:
		return false
	return cur_u >= start_u and cur_u < end_u


# ==== 只读空 flags 与受守卫的写入接口 ====

## 存档里是否已建立圣诞数据键（只读，不建键）
static func has_data(s) -> bool:
	return is_xiyou_save(s) and s.flags.get(FLAG_KEY) is Dictionary


## 只读查询圣诞数据表：空档、启封档或尚未落奖的西游档返回新空表 {}，绝不建键
static func peek_data(s) -> Dictionary:
	if not has_data(s):
		return {}
	return s.flags[FLAG_KEY]


## 写入前获取或懒建圣诞数据表：仅西游档在 s.flags[FLAG_KEY] 建键；空档与启封档返回脱离存档的临时 {}
static func ensure_data(s) -> Dictionary:
	if not is_xiyou_save(s):
		return {}
	if not (s.flags.get(FLAG_KEY) is Dictionary):
		s.flags[FLAG_KEY] = {}
	return s.flags[FLAG_KEY]


## 只读查询子区（绝不建键）
static func peek_section(s, key: String, default_val = null) -> Variant:
	if not has_data(s):
		return default_val
	var d: Dictionary = s.flags[FLAG_KEY]
	return d[key] if d.has(key) else default_val


## 懒建子区（字典或数组）：仅西游档落盘，非西游档返回脱离存档的临时空容器
static func ensure_section(s, key: String, is_array := false) -> Variant:
	if not is_xiyou_save(s):
		return [] if is_array else {}
	var d := ensure_data(s)
	if is_array:
		if not (d.get(key) is Array):
			d[key] = []
		return d[key]
	if not (d.get(key) is Dictionary):
		d[key] = {}
	return d[key]


## 只读查询热红酒数量（不建键；非西游档返回 0）
static func wine(s) -> int:
	return int(peek_data(s).get("wine", 0))


## 增减热红酒（非西游档不写并返回 0；delta == 0 且尚未建键时不建键）
static func add_wine(s, delta: int) -> int:
	if not is_xiyou_save(s):
		return 0
	if delta == 0 and not has_data(s):
		return 0
	var d := ensure_data(s)
	var next_val := maxi(0, int(d.get("wine", 0)) + delta)
	d["wine"] = next_val
	return next_val


## 扣减热红酒：余额不足或非西游档返回 false 且不建键
static func spend_wine(s, cost: int) -> bool:
	if not is_xiyou_save(s) or cost < 0:
		return false
	if cost == 0:
		return true
	var cur := wine(s)
	if cur < cost:
		return false
	ensure_data(s)["wine"] = cur - cost
	return true


## 只读单键查询（不建键）
static func flag(s, key: String, default_val: Variant = false) -> Variant:
	if not has_data(s):
		return default_val
	var d: Dictionary = s.flags[FLAG_KEY]
	return d[key] if d.has(key) else default_val


## 受守卫单键写入（非西游档返回 false 且不建键）
static func set_flag(s, key: String, value: Variant) -> bool:
	if not is_xiyou_save(s):
		return false
	ensure_data(s)[key] = value
	return true


static func _history_same(a: Variant, b: Variant) -> bool:
	# JSON 读档后数字一律反序列化成 float（如 8211 -> 8211.0），数值条目按等值比较，避免存读档后重复入账或查不到
	if (a is int or a is float) and (b is int or b is float):
		return float(a) == float(b)
	return typeof(a) == typeof(b) and a == b


## 本档历史账去重追加（用于坐骑获得史、商店装备获得史等；首次加入返回 true，非西游档返回 false 且不建键）
static func record_history(s, bucket: String, entry: Variant) -> bool:
	if not is_xiyou_save(s) or bucket == "":
		return false
	var hist: Dictionary = ensure_section(s, "history", false)
	if not (hist.get(bucket) is Array):
		hist[bucket] = []
	var arr: Array = hist[bucket]
	for item in arr:
		if _history_same(item, entry):
			return false
	arr.append(entry)
	return true


## 只读查询本档历史账是否含 entry（不建键）
static func has_history(s, bucket: String, entry: Variant) -> bool:
	var hist = peek_section(s, "history", null)
	if not (hist is Dictionary):
		return false
	var arr = hist.get(bucket)
	if not (arr is Array):
		return false
	for item in arr:
		if _history_same(item, entry):
			return true
	return false


# ==== 装备／号段／类型识别工具（供 B～I 卡统一调用） ====

## 号段检查：id 是否落在表 table_name 的圣诞保留区间内
static func in_db_range(table_name: String, id: int) -> bool:
	var r = DB_RANGES.get(table_name)
	if not (r is Array) or (r as Array).size() != 2:
		return false
	return id >= int(r[0]) and id <= int(r[1])


## 大厅事件号是否属于圣诞保留区间（84～89）
static func is_lobby_event_id(ev_id: int) -> bool:
	return ev_id >= int(LOBBY_EVENT_RANGE[0]) and ev_id <= int(LOBBY_EVENT_RANGE[1])


## 判断 (kind, base_id) 是否为圣诞活动装备（weapon 4101～4102 或 armor 8201～8216）
static func is_xmas_gear_base(kind: String, base_id: int) -> bool:
	if kind == "weapon":
		return ALL_WEAPON_IDS.has(base_id)
	if kind == "armor":
		return ALL_ARMOR_IDS.has(base_id)
	return false


## 判断装备实例或模板字典是否为圣诞活动装备
static func is_xmas_gear(rec) -> bool:
	if not (rec is Dictionary):
		return false
	var kind := str(rec.get("kind", ""))
	var base_id := int(rec.get("base", rec.get("id", 0)))
	if kind == "weapon" or kind == "armor":
		return is_xmas_gear_base(kind, base_id)
	# 未带 kind 的数据库原件字典：按 wtypeId / atypeId 区分武器和防具
	if rec.has("wtypeId"):
		return ALL_WEAPON_IDS.has(base_id)
	if rec.has("atypeId"):
		return ALL_ARMOR_IDS.has(base_id)
	return false


## 是否为 D370 豁免 1691「难度适应」封印的装备（圣诞老人之影＋五坐骑）
static func is_seal_1691_exempt(rec) -> bool:
	if not (rec is Dictionary):
		return false
	var kind := str(rec.get("kind", "armor" if rec.has("atypeId") else ""))
	if kind != "armor":
		return false
	var base_id := int(rec.get("base", rec.get("id", 0)))
	return SEAL_1691_EXEMPT_ARMOR_IDS.has(base_id)


## 两件装备是否构成圣诞双武器互斥（天灾圣诞树 4101 与 圣诞老人的礼物袋 4102 不能同穿）
static func is_xmas_weapon_conflict(rec_a, rec_b) -> bool:
	if not (rec_a is Dictionary) or not (rec_b is Dictionary):
		return false
	var ka := str(rec_a.get("kind", "weapon" if rec_a.has("wtypeId") else ""))
	var kb := str(rec_b.get("kind", "weapon" if rec_b.has("wtypeId") else ""))
	if ka != "weapon" or kb != "weapon":
		return false
	var ba := int(rec_a.get("base", rec_a.get("id", 0)))
	var bb := int(rec_b.get("base", rec_b.get("id", 0)))
	return (ba == WEAPON_TREE and bb == WEAPON_GIFT_BAG) or (ba == WEAPON_GIFT_BAG and bb == WEAPON_TREE)


## 是否为圣诞老人的红袜子（8216）
static func is_stocking(rec) -> bool:
	if not (rec is Dictionary):
		return false
	var kind := str(rec.get("kind", "armor" if rec.has("atypeId") else ""))
	return kind == "armor" and int(rec.get("base", rec.get("id", 0))) == ARMOR_STOCKING


## 是否为圣冬雪夜灵影（8215，不可被红袜吸取）
static func is_spirit_mount(rec) -> bool:
	if not (rec is Dictionary):
		return false
	var kind := str(rec.get("kind", "armor" if rec.has("atypeId") else ""))
	return kind == "armor" and int(rec.get("base", rec.get("id", 0))) == ARMOR_MOUNT_SPIRIT


## 是否为圣诞活动坐骑（8211～8215）
static func is_xmas_mount(rec) -> bool:
	if not (rec is Dictionary):
		return false
	var kind := str(rec.get("kind", "armor" if rec.has("atypeId") else ""))
	return kind == "armor" and MOUNT_ALL_IDS.has(int(rec.get("base", rec.get("id", 0))))


## 是否为圣诞活动敌群（树根 9701～9703 或树顶 9704～9706）
static func is_xmas_troop(troop_id: int) -> bool:
	return ROOT_TROOP_IDS.has(troop_id) or TOP_TROOP_IDS.has(troop_id)


## 查三档配置（0～2）；非法档位返回 {}
static func tier_info(tier: int) -> Dictionary:
	if tier < 0 or tier >= TIERS.size():
		return {}
	return TIERS[tier]


## 称号定义查询（61～64）；不匹配返回 {}
static func title_def(title_id: int) -> Dictionary:
	for row in TITLES:
		if int(row.id) == title_id:
			return row
	return {}
