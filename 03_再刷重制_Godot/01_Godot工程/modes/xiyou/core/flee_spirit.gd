class_name XFleeSpirit
extends RefCounted
## 西游档特殊遇敌怪「逃跑之灵」（T787，仅西游档生效，天启篇零改动）。
## - 出没：20层 喜乐天（Map116）随机遇敌时低概率替换刷出，每个存档只遇一次（记在 XState.flags[SEEN_FLAG]）。
## - 数值：演出怪，固定 1000 血、基础攻击／防御 10，攻击伤害接近 0，不吃难度／仓库／首领倍率，不进图鉴，不会变神话。
## - 开战台词：进战斗时 3 选 1 显示于战斗文字横幅。
## - 半血触发「手滑炼化」：血量掉到一半及以下（且未致死）时攻击与防御降到 1，显示台词。
## - 逃跑与永不倒下：第 3 回合开始时逃跑；此前任何伤害、多段、反击、持续伤害或秒杀／即死效果会使它倒下时，
##   拦截阵亡、血量留 1、当场逃跑；玩家拿不到击杀也不给经验。
## - 逃跑后弹普通消息窗（两行），并 100% 发放「一份反馈」（Item 3511）进背包；使用得 250 金币，商店卖出亦为 250 金币。
## - 美术占位集中在下方「美术占位」常量块，T788 正式图到位后只需改路径常量即可无痛替换。
## - 回退开关：ENABLED = false 时不再刷出、战斗钩子与敌群／敌人表外记录关闭（已入手的「一份反馈」表外道具仍可读以兼容老存档）。

## 回退开关（false 关闭本特性；已持有的「一份反馈」仍保留可读／可用／可卖以兼容老存档）
static var ENABLED := true

## 表外号段（西游档专用；原表长：Enemies 2028、Troops 2030、Items 3064、Skills 10634）
const ENEMY_ID := 9601
const TROOP_ID := 9601
const ITEM_ID := 3511
const SKILL_ID := 19651

## 出现地图与频率：20层 喜乐天（Map116）
const TARGET_MAP_ID := 116
const ENCOUNTER_CHANCE := 0.05
const SEEN_FLAG := "_fleeSpiritSeen"

## 数值（固定面板，不吃难度倍率）
const MAX_HP := 1000.0
const MAX_MP := 100.0
const BASE_ATK := 10.0
const BASE_DEF := 10.0
const REFINED_ATK := 1.0
const REFINED_DEF := 1.0
const FLEE_TURN := 3

## 奖励物品「一份反馈」
const FEEDBACK_GOLD := 250
const FEEDBACK_PRICE := 500

## ---- 美术资源路径（T788 正式图已接入；正式图缺失时自动回落至占位图） ----
## 敌人战斗图：BATTLER_PATH 非空且文件存在时优先加载正式图，否则回落到 BATTLER_PLACEHOLDER（sv_enemies 现成图）
const BATTLER_NAME := "Codex_FleeSpirit"
const BATTLER_PATH := "res://content/xiyou/battlers/Codex_FleeSpirit.png"
const BATTLER_PLACEHOLDER := "OT03_01_Ghost_c"
## 物品「一份反馈」图标：ICON_PATH 非空且文件存在时优先加载独立 32×32 PNG，否则回落到 ICON_PLACEHOLDER（IconSet 现成杂物格）
const ICON_ID := 340001
const ICON_PATH := "res://content/xiyou/icons/one_feedback.png"
const ICON_PLACEHOLDER := 2248

## ---- 玩家可见文案（Kyo 定稿，一字不改） ----
const ENEMY_NAME := "逃跑之灵"
const OPENING_LINES := [
	"这模型怎么这么难看？",
	"怎么这么卡啊，能优化了吧？！",
	"我提醒你一下而已，你为啥急了呢？",
]
const REFINE_LINE := "法宝升级谁知道啊！折磨！不玩了！"
const FLEE_LINE := "我可是第一时间给你提过意见的！"
const ESCAPE_MSG_LINES := [
	"「逃跑之灵」觉得太折磨，已自行退出当前地图。",
	"它走得太急，落下了：一份反馈",
]
const ITEM_NAME := "一份反馈"
const ITEM_DESC := "上面只潦草地写了两个字：很卡。\n——有价值，但不多。"
const USE_NOTICE := "已生效：一份反馈（获得 250 金币）"

## 内部 meta 键
const ENEMY_META := "_flee_spirit_state"
const LOGIC_META := "_flee_spirit_battle"

## 测试覆写（< 0 为正常随机）
static var test_roll_override := -1.0
static var test_opening_index := -1

static var _icon_cache: AtlasTexture = null
static var _icon_cache_path := ""
static var _enemy_cache: Dictionary = {}
static var _troop_cache: Dictionary = {}
static var _item_cache: Dictionary = {}
static var _skill_cache: Dictionary = {}
static var _rng: RandomNumberGenerator = null


# ---- 存档模式与开关 ----

static func _is_xiyou(s: XState = null) -> bool:
	var st := s if s != null else XState.current
	return not XTianqi.active(st)


static func xiyou_save_on(s: XState = null) -> bool:
	return ENABLED and _is_xiyou(s)


static func has_seen(s: XState) -> bool:
	return s != null and bool(s.flags.get(SEEN_FLAG, false))


static func mark_seen(s: XState) -> void:
	if s != null:
		s.flags[SEEN_FLAG] = true


# ---- 美术占位分流（T788 换图入口） ----

static func battler_path(name: String) -> String:
	if name != BATTLER_NAME:
		return ""
	if BATTLER_PATH != "" and ResourceLoader.exists(BATTLER_PATH):
		return BATTLER_PATH
	return XDB.img_path("sv_enemies", BATTLER_PLACEHOLDER)


static func is_icon(index: int) -> bool:
	return index == ICON_ID


static func icon_texture() -> Texture2D:
	if ICON_PATH != "" and ResourceLoader.exists(ICON_PATH):
		if _icon_cache != null and _icon_cache_path == ICON_PATH:
			return _icon_cache
		var tex := ResourceLoader.load(ICON_PATH) as Texture2D
		if tex != null:
			var a := AtlasTexture.new()
			a.atlas = tex
			a.region = Rect2(Vector2.ZERO, tex.get_size())
			_icon_cache = a
			_icon_cache_path = ICON_PATH
			return _icon_cache
	return XUI.icon_texture(ICON_PLACEHOLDER)


# ---- 表外数据库记录（XDB.rec 入口） ----

static func has_out_rec(table_name: String, id: int) -> bool:
	# 先比表名和号码，再判存档模式：绝大多数 XDB.rec 调用在这里就快速返回，不多查一次存档模式
	var hit := false
	match table_name:
		"Items": hit = id == ITEM_ID
		"Enemies": hit = id == ENEMY_ID
		"Troops": hit = id == TROOP_ID
		"Skills": hit = id == SKILL_ID
	if not hit or not _is_xiyou():
		return false
	if table_name == "Items":
		return true  # 物品表外记录在西游档常驻，关开关后老存档背包里已获得的道具仍可读／可用／可卖
	return ENABLED


static func out_rec(table_name: String, id: int, base_table: Array) -> Dictionary:
	match table_name:
		"Enemies": return enemy_rec()
		"Troops": return troop_rec()
		"Items": return item_rec()
		"Skills": return skill_rec(base_table)
	return {}


static func enemy_rec() -> Dictionary:
	if _enemy_cache.is_empty():
		_enemy_cache = {
			"id": ENEMY_ID,
			"name": ENEMY_NAME,
			"battlerName": BATTLER_NAME,
			"battlerHue": 0,
			"params": [int(MAX_HP), int(MAX_MP), int(BASE_ATK), int(BASE_DEF), int(BASE_ATK), int(BASE_DEF), 1, 1],
			"exp": 0,
			"gold": 0,
			"dropItems": [],
			"traits": [
				{"code": 22, "dataId": 0, "value": 0.95},  # 基础命中
			],
			"actions": [
				{"skillId": SKILL_ID, "rating": 5, "conditionType": 0, "conditionParam1": 0, "conditionParam2": 0},
			],
			"note": "NoElite\n<book:no>\n<DontEsc>",
			"meta": {"book": "no", "DontEsc": true},
		}
	return _enemy_cache


static func troop_rec() -> Dictionary:
	if _troop_cache.is_empty():
		_troop_cache = {
			"id": TROOP_ID,
			"name": ENEMY_NAME,
			"members": [
				{"enemyId": ENEMY_ID, "x": 380, "y": 380, "hidden": false},
			],
			"pages": [],
		}
	return _troop_cache


static func item_rec() -> Dictionary:
	if _item_cache.is_empty():
		_item_cache = {
			"id": ITEM_ID,
			"name": ITEM_NAME,
			"iconIndex": ICON_ID,
			"description": ITEM_DESC,
			"itypeId": 1,
			"consumable": true,
			"occasion": 2,
			"scope": 0,
			"price": FEEDBACK_PRICE,
			"sellPrice": FEEDBACK_GOLD,
			"speed": 0,
			"successRate": 100,
			"repeats": 1,
			"tpGain": 0,
			"hitType": 0,
			"animationId": 0,
			"damage": {"type": 0, "elementId": 0, "formula": "0", "variance": 0, "critical": false},
			"effects": [],
			"note": "<Sell Price: %d>" % FEEDBACK_GOLD,
			"meta": {"Sell Price": " %d" % FEEDBACK_GOLD},
		}
	return _item_cache


static func skill_rec(base_table: Array) -> Dictionary:
	if _skill_cache.is_empty():
		var base: Dictionary = base_table[1].duplicate(true) if base_table.size() > 1 and base_table[1] is Dictionary else {}
		base["id"] = SKILL_ID
		base["name"] = str(base.get("name", "攻击"))
		base["iconIndex"] = int(base.get("iconIndex", 76))
		base["mpCost"] = 0
		base["tpCost"] = 0
		base["scope"] = 1
		base["occasion"] = 1
		base["hitType"] = 1
		base["repeats"] = 1
		base["successRate"] = 100
		base["damage"] = {
			"type": 1, "elementId": -1, "formula": "0", "variance": 0, "critical": false,
			"formulaProgram": {
				"version": 1,
				"source": {"table": "Skills", "id": SKILL_ID, "custom": false, "sha256": ""},
				"status": "pure",
				"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 0.0}}],
				"result": "completion",
			},
		}
		base["effects"] = []
		base["note"] = ""
		base["meta"] = {}
		base.erase("yepSeq")
		_skill_cache = base
	return _skill_cache


# ---- 地图遇敌判定 ----

static func can_encounter(s: XState, map_id: int) -> bool:
	return xiyou_save_on(s) and s != null and map_id == TARGET_MAP_ID and not has_seen(s)


static func _next_float() -> float:
	if test_roll_override >= 0.0:
		return test_roll_override
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	return _rng.randf()


## 地图随机遇敌时调用：不改动原版 encounterList、不消耗原版遇敌随机流；命中返回 true（外部改用 TROOP_ID）。
static func roll_encounter(s: XState, map_id: int, roll := -1.0) -> bool:
	if not can_encounter(s, map_id):
		return false
	var r := roll if roll >= 0.0 else _next_float()
	return r < ENCOUNTER_CHANCE


# ---- 战斗实例状态与数值防护 ----

static func is_spirit(b) -> bool:
	return b is XEnemy and int((b as XEnemy).enemy_id) == ENEMY_ID


static func _enemy_state(b) -> Dictionary:
	if b == null or not is_spirit(b) or not (b as Object).has_meta(ENEMY_META):
		return {}
	var d = (b as Object).get_meta(ENEMY_META)
	return d if d is Dictionary else {}


static func is_protected_spirit(b) -> bool:
	var d := _enemy_state(b)
	return not d.is_empty() and bool(d.get("active", false))


static func is_active_spirit(b) -> bool:
	var d := _enemy_state(b)
	return not d.is_empty() and bool(d.get("active", false)) and not bool(d.get("fled", false))


static func arm_enemy(e: XEnemy) -> void:
	if e == null or not is_spirit(e) or not ENABLED:
		return
	if e.has_meta(ENEMY_META):
		return
	e.set_meta(ENEMY_META, {"active": true, "refined": false, "lethal": false, "fled": false})


static func is_refined(b) -> bool:
	return bool(_enemy_state(b).get("refined", false))


## 最外层能力值覆盖（XEnemy._param_raw）：血少、攻击防御低、不吃难度／仓库／首领倍率；半血炼化后攻防降到 1
static func enemy_param(e: XEnemy, i: int) -> float:
	if not is_spirit(e) or not ENABLED:
		return NAN
	var ref := is_refined(e)
	match i:
		0: return MAX_HP
		1: return MAX_MP
		2: return REFINED_ATK if ref else BASE_ATK
		3: return REFINED_DEF if ref else BASE_DEF
		4: return REFINED_ATK if ref else BASE_ATK
		5: return REFINED_DEF if ref else BASE_DEF
		6: return 1.0
		7: return 1.0
	return NAN


static func note_lethal(b) -> void:
	var d := _enemy_state(b)
	if not d.is_empty() and bool(d.get("active", false)) and not bool(d.get("fled", false)):
		d["lethal"] = true


## 第一重防护（XResourceContext._set_resource）：扣血若会使 HP <= 0，截断到保留 1 点并标记致死逃跑
static func final_loss(b, loss: float, commit := true) -> float:
	if loss <= 0.0 or not is_protected_spirit(b):
		return loss
	var hp := float((b as XBattler).hp)
	if hp - loss <= 0.0:
		if commit:
			note_lethal(b)
		return maxf(0.0, hp - 1.0)
	return loss


## 第二重防护（XBattler.hp setter）：兜底任何绕过 XResourceContext 直接改 hp <= 0 的路径，强制留 1 血并标记致死逃跑
static func guard_hp(b, v: float) -> float:
	if v < 1.0 and is_protected_spirit(b):
		note_lethal(b)
		return 1.0
	return v


## 第三重防护（XEnemy.add_state / XBattler._add_state / XBattler.add_new_state / XBattleLogic._die）：
## 拦截一切即死／秒杀／阵亡状态 1，绝不倒下，改为血量留 1 并标记致死逃跑
static func intercept_death(b) -> bool:
	if not is_protected_spirit(b):
		return false
	note_lethal(b)
	var battler := b as XBattler
	battler.hp = 1.0
	battler.state_ids.erase(1)
	battler.state_turns.erase(1)
	return true


# ---- 战斗生命周期（XBattleLogic / XBattleScene 挂点） ----

static func _battle_state(logic) -> Dictionary:
	if logic == null or not (logic as Object).has_meta(LOGIC_META):
		return {}
	var d = (logic as Object).get_meta(LOGIC_META)
	return d if d is Dictionary else {}


static func is_spirit_battle(logic) -> bool:
	return not _battle_state(logic).is_empty()


static func has_fled(logic) -> bool:
	return bool(_battle_state(logic).get("fled", false))


## 开战（XBattleLogic.setup 末尾）：记入存档已遇标记、初始化本场状态并返回开战台词日志
static func start_battle(logic) -> Array:
	if logic == null or not xiyou_save_on(logic.state):
		return []
	var spirit: XEnemy = null
	for e in logic.enemies:
		if is_spirit(e):
			spirit = e
			break
	if spirit == null:
		return []
	arm_enemy(spirit)
	spirit.hp = MAX_HP
	# 已遇标记不在开战时记：玩家自己逃跑、没等它先跑不算遇过，它跑掉那一刻才记（_trigger_flee）
	logic.set_meta(LOGIC_META, {
		"spirit": spirit,
		"fled": false,
		"reward_granted": false,
		"pending": [],
	})
	var idx := test_opening_index if test_opening_index >= 0 and test_opening_index < OPENING_LINES.size() \
		else int(floor(_next_float() * OPENING_LINES.size())) % OPENING_LINES.size()
	return [{"type": "battle_text", "text": OPENING_LINES[idx], "flee_spirit": true}]


## 回合开始（XBattleLogic._start_turn_body，turn += 1 之后）：检查回合初 DoT 致死，以及第 3 回合开始时逃跑
static func on_turn_start(logic) -> Array:
	var bs := _battle_state(logic)
	if bs.is_empty() or bool(bs.get("fled", false)):
		return []
	check_after_step(logic)
	if not bool(bs.get("fled", false)) and int(logic.turn) >= FLEE_TURN:
		var spirit: XEnemy = bs.spirit
		if spirit != null and not spirit.hidden:
			_trigger_flee(logic, bs, spirit)
	return take_logs(logic)


## 每段命中／每步状态变化／回合末结算后调用：检测致死逃跑与半血「手滑炼化」
static func check_after_step(logic) -> void:
	var bs := _battle_state(logic)
	if bs.is_empty() or bool(bs.get("fled", false)):
		return
	var spirit: XEnemy = bs.spirit
	if spirit == null or spirit.hidden:
		return
	var es := _enemy_state(spirit)
	if es.is_empty():
		return
	if bool(es.get("lethal", false)):
		spirit.hp = 1.0
		spirit.state_ids.erase(1)
		spirit.state_turns.erase(1)
		_trigger_flee(logic, bs, spirit)
		return
	if not bool(es.get("refined", false)) and spirit.hp <= floorf(spirit.mhp * 0.5):
		es["refined"] = true
		spirit.param_mark_dirty()
		spirit.param_refresh()
		(bs.pending as Array).append({"type": "battle_text", "text": REFINE_LINE, "flee_spirit": true})


static func _trigger_flee(logic, bs: Dictionary, spirit: XEnemy) -> void:
	if bool(bs.get("fled", false)):
		return
	var es := _enemy_state(spirit)
	var slot: int = logic.enemies.find(spirit)
	var before: Dictionary = logic._enemy_reading(spirit) if slot >= 0 else {}
	if spirit.hp < 1.0:
		spirit.hp = 1.0
	spirit.state_ids.erase(1)
	spirit.state_turns.erase(1)
	es["fled"] = true
	bs["fled"] = true
	spirit.hidden = true
	if not bool(bs.get("reward_granted", false)) and logic.state != null:
		bs["reward_granted"] = true
		logic.state.gain_item(ITEM_ID, 1)
		mark_seen(logic.state)
	var q: Array = bs.pending
	q.append({"type": "battle_text", "text": FLEE_LINE, "flee_spirit": true})
	q.append({"type": "se", "se": {"name": "Run", "pan": 0, "pitch": 100, "volume": 90}})
	if slot >= 0:
		q.append(logic._enemy_change("vanish", slot, before))


static func take_logs(logic) -> Array:
	var bs := _battle_state(logic)
	if bs.is_empty():
		return []
	var q: Array = bs.pending
	if q.is_empty():
		return []
	var out := q.duplicate()
	q.clear()
	return out


static func escape_message_lines() -> Array:
	return ESCAPE_MSG_LINES.duplicate()


# ---- 掉落物「一份反馈」使用 ----

static func is_feedback_item(rec) -> bool:
	return rec is Dictionary and int(rec.get("id", 0)) == ITEM_ID and rec.has("itypeId")


## 「一份反馈」详情窗只显示出售价 250，不显示购买价（这东西买不到，price 字段只是占位）
static func hide_buy_price(obj) -> bool:
	return is_feedback_item(obj)


## 物品页扣件后调用：发 250 金币（物品消耗由调用方或 use_feedback_item 负责）
static func apply_feedback_use(s: XState) -> void:
	if s != null:
		s.gain_gold(FEEDBACK_GOLD)


## 完整使用一次「一份反馈」（检查库存 → 扣 1 件 → +250 金币）；供逻辑调用与测试复核
static func use_feedback_item(s: XState) -> bool:
	if s == null or s.item_count(ITEM_ID) <= 0:
		return false
	s.gain_item(ITEM_ID, -1)
	apply_feedback_use(s)
	return true
