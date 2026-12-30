class_name XXmasShop
extends RefCounted
## 【小A·T797·未经审查】圣诞活动见面礼、圣诞商店限购、红袜子发放与两实例原子合成（D353～D374）。
## 依据：重制设定/圣诞活动_v0.6_整理稿.md、协作交接/核查报告/圣诞_接口审_小o.md（P1-1、P1-2、P1-9、P2-1、P2-5、§3.2、§3.5、§3.6、第五节、第六节 B 行）。
##
## 职责：
## 1. 见面礼（12-24～01-02，PHASE_SANTA）：每西游档一次，发「热红酒＋随机一件商店 50 级装备」，
##    与圣诞商店共用同一份限购与获取历史账（见面礼送的那件在商店里即算已购／限购 1 耗尽）；
##    若抽到冬青棘环（8206），先落定待选条目再让玩家四选一定死，取消无法重掷。
## 2. 圣诞商店（12-24～01-05，含收尾 3 天）：12 件圣诞装备每件限购 1；成交函数每次重验西游档、活动阶段、库存与热红酒余额，
##    冬青棘环四选一取消零消耗；先造实例成功再扣酒记账，避免异常丢酒。
## 3. 红袜子发放（供 XXmasClock 空闲落奖调用）：发圣诞老人的红袜子（8216，神武 etypeId=17，不朽，绑定＋默认锁定），
##    确认真实入包后才记账；支持与 C 卡 XXmasGear 联调，未合入时走安全占位实例化兜底。
## 4. 两实例原子合成圣冬雪夜灵影（12-24 起，活动中找圣诞老人、01-03 起找大厅残树）：
##    按具体实例引用（is_same）校验并消耗 1 件圣冬麋鹿王（8213）＋ 1 件圣诞老人的雪橇（8214），绝不按底号随手扣第一件；
##    产出全新圣冬雪夜灵影（8215，必带 3 条不重复随机混沌神话词缀＋正常随机行），不继承父坐骑词缀／镶嵌／礼物雨／冬王威压；
##    造装备失败不扣父件，第二件消耗或产物入包失败时原子回滚已消耗的父坐骑，账本与成就只在全流程成功后写入。
## 5. 全链路天启篇零影响：所有读写入口先守 XXmas.is_xiyou_save(s)，非西游档／空档绝不建 flags、绝不发装备。

## 见面礼热红酒数量（暂定默认，待经济终表落定后可单处调整）
static var WELCOME_WINE := 100

## 道具／装备美术目录（美术出图后放入 content/xiyou/img/christmas/，与 B 卡大厅图共目录）
static var ITEM_ART_DIR := "res://content/xiyou/img/christmas/"

## 成就通知与装备构造挂点（xmas-integ：合批后改直调 XXmasGear.create／XXmasAchievements.on_shop_event；置空串＝不委派，测试用）
static var GEAR_CLASS := "XXmasGear"
static var ACH_CLASS := "XXmasAchievements"
## 测试钩子：覆盖装备实例生成（Callable(s, kind, base_id, opts) -> Dictionary）
static var _gear_creator_override: Callable = Callable()
## 测试钩子：覆盖合成时的单件消耗（Callable(s, inst, step_idx) -> bool，step_idx=0 第一件 / 1 第二件）
static var _craft_consume_override: Callable = Callable()
## 测试钩子：覆盖合成后的产物入包（Callable(s, inst) -> bool）
static var _craft_deliver_override: Callable = Callable()
## 测试钩子：监听成就事件（Callable(s, event_key, payload)）
static var _ach_listener_override: Callable = Callable()

## 冬青棘环（8206）领时四选一定死（v0.6 第三节、接口审 §3.2）
const HOLLY_CHOICES := [
	{"key": "coal_toss", "name": "煤块投掷", "state_id": XXmas.STATE_HOLLY_BASE + 0,
		"desc": "每 3 回合末向随机敌人掷出煤块，造成穿戴者最大生命 15% 的固定伤害。"},
	{"key": "hearth_warmth", "name": "暖炉余温", "state_id": XXmas.STATE_HOLLY_BASE + 1,
		"desc": "每 3 回合末为生命比例最低的存活队员回复 15% 最大生命。"},
	{"key": "candy_stash", "name": "偷塞糖果", "state_id": XXmas.STATE_HOLLY_BASE + 2,
		"desc": "开战时我方全体获得 10% 最大生命护盾。"},
	{"key": "vortex_tentacle", "name": "漩涡触角", "state_id": XXmas.STATE_HOLLY_BASE + 3,
		"desc": "普攻命中时有 12% 概率令目标本回合物抗 −20%。"},
]

## 圣诞商店 12 件装备目录（每件限购 1；价格为暂定默认，待终表可单处微调；quality 为旧 0～15 档：6=传说、8=不朽、15=神话）
const SHOP_ITEMS := [
	{"key": "weapon:4101", "kind": "weapon", "base": XXmas.WEAPON_TREE, "name": "天灾圣诞树",
		"slot": "武器", "etype": 1, "req_level": 70, "quality": 8, "price": 300, "limit": 1,
		"art": "icon_calamity_tree.png",
		"desc": "70 级不朽武器。挂灯满三盏引爆全体自然／寒冰伤害，并将穿戴者伤害与其余装备属性增伤同化为自然／寒冰（不可与「圣诞老人的礼物袋」同时装备）。"},
	{"key": "weapon:4102", "kind": "weapon", "base": XXmas.WEAPON_GIFT_BAG, "name": "圣诞老人的礼物袋",
		"slot": "武器", "etype": 1, "req_level": 50, "quality": 6, "price": 120, "limit": 1,
		"art": "icon_santa_sack.png",
		"desc": "50 级传说武器（圣诞老人套装件）。装满沉甸甸的节礼，不可与天灾圣诞树同时装备。"},
	{"key": "armor:8201", "kind": "armor", "base": XXmas.ARMOR_HAT, "name": "圣诞老人的帽子",
		"slot": "头部", "etype": 3, "req_level": 50, "quality": 6, "price": 100, "limit": 1,
		"art": "icon_santa_hat.png",
		"desc": "50 级传说头部（圣诞老人套装件）。偏重生命与魔抗。"},
	{"key": "armor:8202", "kind": "armor", "base": XXmas.ARMOR_ROBE, "name": "圣诞老人的红袍",
		"slot": "盔甲", "etype": 4, "req_level": 50, "quality": 6, "price": 100, "limit": 1,
		"art": "icon_santa_robe.png",
		"desc": "50 级传说盔甲（圣诞老人套装件）。偏重生命与防御。"},
	{"key": "armor:8203", "kind": "armor", "base": XXmas.ARMOR_PANTS, "name": "圣诞老人的厚绒裤",
		"slot": "裤子", "etype": 5, "req_level": 50, "quality": 6, "price": 100, "limit": 1,
		"art": "icon_santa_trousers.png",
		"desc": "50 级传说裤子（圣诞老人套装件）。偏重双抗。"},
	{"key": "armor:8204", "kind": "armor", "base": XXmas.ARMOR_BOOTS, "name": "圣诞老人的雪地靴",
		"slot": "鞋子", "etype": 6, "req_level": 50, "quality": 6, "price": 100, "limit": 1,
		"art": "icon_santa_boots.png",
		"desc": "50 级传说鞋子（圣诞老人套装件）。偏重行动速度与幸运。"},
	{"key": "armor:8205", "kind": "armor", "base": XXmas.ARMOR_SHADOW, "name": "圣诞老人之影",
		"slot": "形态", "etype": 19, "req_level": 0, "quality": 6, "price": 160, "limit": 1,
		"art": "icon_santa_shadow.png",
		"desc": "无等级限制传说形态（圣诞老人套装件）。全属性成长；攻击时召唤圣诞老人追加一段寒冰伤害，所有难度皆可穿戴。"},
	{"key": "armor:8206", "kind": "armor", "base": XXmas.ARMOR_HOLLY_RING, "name": "冬青棘环",
		"slot": "项链", "etype": 9, "req_level": 50, "quality": 6, "price": 100, "limit": 1,
		"art": "icon_holly_thorn_torc.png",
		"desc": "50 级传说项链。领取时从煤块投掷、暖炉余温、偷塞糖果、漩涡触角中择定一条，选后不可更改。"},
	{"key": "armor:8207", "kind": "armor", "base": XXmas.ARMOR_FROST_BELL, "name": "冻铃",
		"slot": "戒指", "etype": 10, "req_level": 50, "quality": 6, "price": 100, "limit": 1,
		"art": "icon_frost_bell_ring.png",
		"desc": "50 级传说戒指。开战时摇铃，使敌方全体行动速度降低（2 回合）。"},
	{"key": "armor:8208", "kind": "armor", "base": XXmas.ARMOR_SNOW_GLOVES, "name": "雪绒护手",
		"slot": "护手", "etype": 7, "req_level": 50, "quality": 6, "price": 100, "limit": 1,
		"art": "icon_snowfur_gloves.png",
		"desc": "50 级传说护手。寒冰承伤降低；攻击概率冰冻敌人。"},
	{"key": "armor:8209", "kind": "armor", "base": XXmas.ARMOR_GINGERBREAD, "name": "姜饼人",
		"slot": "灵兽", "etype": 18, "req_level": 50, "quality": 6, "price": 100, "limit": 1,
		"art": "icon_gingerbread_companion.png",
		"desc": "50 级传说灵兽。回合末随机为 1 名受伤队友回复生命；倒下后下回合以 30% 生命复活（每场限 1 次）。"},
	{"key": "armor:8210", "kind": "armor", "base": XXmas.ARMOR_HOLLY_CROWN, "name": "枯冬青花冠",
		"slot": "护符", "etype": 11, "req_level": 50, "quality": 6, "price": 100, "limit": 1,
		"art": "icon_withered_holly_crown.png",
		"desc": "50 级传说护符。按自身已损生命比例提升攻击。"},
]

## 特别礼物与合成产物元数据（供回退实例化与美术接口定位）
const SPECIAL_GEAR_META := {
	"armor:8215": {"kind": "armor", "base": XXmas.ARMOR_MOUNT_SPIRIT, "name": "圣冬雪夜灵影",
		"slot": "坐骑", "etype": 16, "atype": 11, "req_level": 0, "quality": 15,
		"art": "icon_winter_night_spirit.png",
		"desc": "神话坐骑。由圣诞老人的雪橇与圣冬麋鹿王合成，必带 3 条不重复混沌神话特效；自身必定先手，每回合我方全队先于敌方行动。"},
	"armor:8216": {"kind": "armor", "base": XXmas.ARMOR_STOCKING, "name": "圣诞老人的红袜子",
		"slot": "神武", "etype": 17, "atype": 12, "req_level": 0, "quality": 8,
		"art": "icon_santa_stocking.png",
		"desc": "不朽神武。袜中藏珍：按穿戴者 1／35／60 级开启 1～3 格吸取装备特效；平安夜：每场战斗全队一次，抵挡致命伤（留 1 点生命）并使全队回复 50% 生命。"},
}


# ==== 查询与工具 ====

static func reset_test_hooks() -> void:
	_gear_creator_override = Callable()
	_craft_consume_override = Callable()
	_craft_deliver_override = Callable()
	_ach_listener_override = Callable()


static func item_key(kind: String, base_id: int) -> String:
	return "%s:%d" % [kind, base_id]


static func item_art_path(file_name: String) -> String:
	return "" if ITEM_ART_DIR == "" or file_name == "" else ITEM_ART_DIR + file_name


static func shop_row(key: String) -> Dictionary:
	for r in SHOP_ITEMS:
		if str(r.key) == key:
			return r
	return {}


static func shop_row_by_base(kind: String, base_id: int) -> Dictionary:
	return shop_row(item_key(kind, base_id))


static func holly_choice_info(choice_key: String) -> Dictionary:
	for c in HOLLY_CHOICES:
		if str(c.key) == choice_key:
			return c
	return {}


static func is_valid_holly_choice(choice) -> bool:
	return holly_index(choice) >= 0


## 冬青棘环选项统一成 T798／T801 口径：0～3 整数下标（与 XXmasGear.HOLLY_CHOICES 同序）。
## 兼容旧口径（T797 原写的英文键 coal_toss…、中文名），其余一律 -1（未选）。xmas-integ 统一。
static func holly_index(choice) -> int:
	if choice is int:
		return choice if choice >= 0 and choice < HOLLY_CHOICES.size() else -1
	if choice is float:
		return holly_index(int(choice)) if not is_nan(choice) and floor(choice) == choice else -1
	if choice is String or choice is StringName:
		var k := str(choice)
		for i in range(HOLLY_CHOICES.size()):
			if str(HOLLY_CHOICES[i].key) == k or str(HOLLY_CHOICES[i].name) == k:
				return i
	return -1


static func notify_achievement(s, event_key: String, payload: Dictionary = {}) -> void:
	if not XXmas.is_xiyou_save(s) or event_key == "":
		return
	if _ach_listener_override.is_valid():
		_ach_listener_override.call(s, event_key, payload)
	# xmas-integ：原找 XXmasAchievements.on_event（T804 没有），改直调 T804 的事件分派 on_shop_event（逐事件转到 on_*／check_*）
	if ACH_CLASS != "":
		XXmasAchievements.on_shop_event(s, event_key, payload)


# ==== 商店库存与阶段查询（全只读，绝不建 flags） ====

static func shop_open(s) -> bool:
	return XXmas.shop_open(s)


static func welcome_gift_open(s) -> bool:
	return XXmas.welcome_gift_open(s)


static func craft_open(s) -> bool:
	return XXmas.craft_open(s)


static func welcome_gift_claimed(s) -> bool:
	return bool(XXmas.flag(s, "welcome_claimed", false))


## 查询待定见面礼条目（仅在见面礼抽到冬青棘环但玩家尚未完成四选一时非空）
static func pending_welcome_key(s) -> String:
	return str(XXmas.flag(s, "welcome_pending_key", ""))


## 已购数量（含见面礼送出的那件，读 shop 账与 history.shop 两者取大；只读不建键）
static func bought(s, key: String) -> int:
	if not XXmas.is_xiyou_save(s):
		return 0
	var shop_tbl = XXmas.peek_section(s, "shop", null)
	var n := int((shop_tbl as Dictionary).get(key, 0)) if shop_tbl is Dictionary else 0
	if XXmas.has_history(s, "shop", key):
		n = maxi(n, 1)
	return n


## 剩余可换次数（每件限购 1；见面礼送的那件为 0；无效键或非西游档返回 0；只读不建键）
static func left(s, key: String) -> int:
	if not XXmas.is_xiyou_save(s):
		return 0
	var row := shop_row(key)
	if row.is_empty():
		return 0
	return maxi(0, int(row.limit) - bought(s, key))


## 是否集齐全部 12 件圣诞商店装备历史（含见面礼，对应成就「熟客」）
static func all_shop_collected(s) -> bool:
	if not XXmas.is_xiyou_save(s):
		return false
	for row in SHOP_ITEMS:
		if not XXmas.has_history(s, "shop", str(row.key)):
			return false
	return true


# ==== 装备实例化（联调 C 卡 XXmasGear，未合入时安全兜底） ====

## 从西游档全部混沌神话词缀中随机抽取 count 条不重复条目（使用 s.equipment_random()，不调全局 rand）
static func roll_chaos_affixes(s: XState, count := 3) -> Array:
	if not XXmas.is_xiyou_save(s) or count <= 0:
		return []
	var cfg := XAbyssMerchant.config()
	var raw_pool: Array = cfg.get("affixes", {}).get("chaos", []) if cfg is Dictionary else []
	var pool: Array = []
	var seen := {}
	for entry in raw_pool:
		if not (entry is Dictionary):
			continue
		var db := str(entry.get("db", "Armors"))
		var id := int(entry.get("id", 0))
		if id <= 0 or (db != "Armors" and db != "Weapons"):
			continue
		var sig := "%s:%d" % [db, id]
		if seen.has(sig):
			continue
		var rec := XDB.rec(db, id)
		if rec.is_empty():
			continue
		seen[sig] = true
		pool.append({"table": db, "id": id, "kind": "suffix"})  # 与 XXmasGear.spirit_chaos 同（xmas-integ）
	if pool.size() < count:
		return []
	var rng := s.equipment_random()
	var picked: Array = []
	for i in range(count):
		var pick_idx := rng.next_int_inclusive(i, pool.size() - 1, "xmas_spirit_chaos")
		var tmp = pool[i]
		pool[i] = pool[pick_idx]
		pool[pick_idx] = tmp
		picked.append(pool[i])
	return picked


## 校验并加固圣诞装备实例的共同约束：零卖价、去掉旧 PushDct、默认锁定、冬青棘环固定词条键、见面礼专用标记
static func _finalize_xmas_instance(s: XState, inst: Dictionary, kind: String, base_id: int, opts: Dictionary = {}) -> Dictionary:
	if inst.is_empty():
		return {}
	inst["kind"] = kind
	inst["base"] = float(base_id)
	inst["id"] = base_id
	inst["_xmas"] = true
	inst["price"] = 0
	if not (inst.get("meta") is Dictionary):
		inst["meta"] = {}
	var meta: Dictionary = inst["meta"]
	meta.erase(XXmas.PUSH_DCT)
	if kind == "armor" and base_id == XXmas.ARMOR_HOLLY_RING:
		# xmas-integ：只写 T798／T801 读的 meta.xmas_holly（0～3 整数），不再写旧的 xmas_holly_trait／name／state
		var hidx := holly_index(opts.get("holly", -1))
		if hidx >= 0:
			meta[XXmasGear.META_HOLLY] = hidx
	if kind == "armor" and base_id == XXmas.ARMOR_MOUNT_SPIRIT:
		inst["etypeId"] = 16
		meta["quality"] = 15
		meta["ici"] = 15
	if str(opts.get("source", "")) == "xmas_welcome_gift" or bool(opts.get("welcome_gift", false)):
		XXmasGear.mark_welcome_gift(inst)
	if not XItemMarks.is_locked(s, inst):
		XItemMarks.toggle_lock(s, inst)
	return inst


## 构造兜底圣诞装备模板（仅在 C 卡 XXmasGear 尚未合入、XDB.rec 返回空时使用）
static func _fallback_template(kind: String, base_id: int) -> Dictionary:
	var key := item_key(kind, base_id)
	var info := shop_row(key)
	if info.is_empty():
		info = SPECIAL_GEAR_META.get(key, {})
	if info.is_empty():
		return {}
	var q := int(info.get("quality", 6))
	var req_lv := int(info.get("req_level", 0))
	var etype := int(info.get("etype", 1 if kind == "weapon" else 10))
	var note_lines := [
		"<quality:%d>" % q,
		"<ici:%d>" % q,
	]
	if req_lv > 0:
		note_lines.append("<req_level:%d>" % req_lv)
	var meta := {
		"quality": q,
		"ici": q,
	}
	if req_lv > 0:
		meta["req_level"] = str(req_lv)
	var suits := []
	if base_id == XXmas.SUIT_WEAPON_ID or XXmas.SUIT_ARMOR_IDS.has(base_id):
		suits.append(XXmas.SUIT_ID)
	var item := {
		"id": base_id,
		"kind": kind,
		"base": float(base_id),
		"_xmas": true,
		"name": str(info.get("name", key)),
		"baseName": str(info.get("name", key)),
		"description": str(info.get("desc", "")),
		"iconIndex": XXmasGear.icon_of(kind, base_id, 0),
		"price": 0,
		"params": [0, 0, 0, 0, 0, 0, 0, 0],
		"traits": [],
		"note": "\n".join(note_lines),
		"meta": meta,
		"yep": {},
		"etypeId": etype,
		"affixIds": [],
		"upgradeSlots": 6,
		"originalUpgradeSlots": 6,
		"boostCount": 0,
		"upgrades": [],
		"equipment": {"slots": 6, "slotVariance": 0, "variance": 0, "affixes": [], "suits": suits},
	}
	if kind == "weapon":
		item["wtypeId"] = 1
		item["animationId"] = 1
	else:
		item["atypeId"] = int(info.get("atype", 11 if etype == 16 else (12 if etype == 17 else 2)))
	return item


## 构造一件圣诞装备实例（不自动入包，由调用方在事务检查后入包）：
## 1) 测试钩子 _gear_creator_override 优先；
## 2) 已合入 C 卡 XXmasGear 且提供 create(s, kind, base_id, opts) 时委派给它（xmas-integ：原找 create_gear，T798 实名 create）；
## 3) 若 XDB.rec 已有圣诞模板（C 卡已注册表外记录），走 XGear.template + XGear.roll_item；
## 4) 否则使用占位模板 + forced_affixes 合并（灵影仍真掷 3 条不重复混沌神话词缀）。
static func _build_gear_instance(s: XState, kind: String, base_id: int, opts: Dictionary = {}) -> Dictionary:
	if not XXmas.is_xiyou_save(s) or not XXmas.is_xmas_gear_base(kind, base_id):
		return {}
	if _gear_creator_override.is_valid():
		var custom = _gear_creator_override.call(s, kind, base_id, opts)
		if not (custom is Dictionary) or (custom as Dictionary).is_empty():
			return {}
		return _finalize_xmas_instance(s, custom, kind, base_id, opts)
	var forced: Array = opts.get("forced_affixes", []) if opts.get("forced_affixes") is Array else []
	if GEAR_CLASS != "" and XXmasGear.ENABLED:
		var built = XXmasGear.create(s, kind, base_id, opts)
		if not (built is Dictionary) or (built as Dictionary).is_empty():
			return {}
		return _finalize_xmas_instance(s, built, kind, base_id, opts)
	var tpl := XGear.template(kind, base_id)
	var inst: Dictionary
	if not tpl.is_empty():
		inst = XGear.roll_item(tpl, s, [], forced)
	else:
		var fb := _fallback_template(kind, base_id)
		if fb.is_empty():
			return {}
		inst = XGear.roll_item(fb, s, [], forced)
	return _finalize_xmas_instance(s, inst, kind, base_id, opts)


static func _register_and_append(s: XState, inst: Dictionary) -> bool:
	if not XXmas.is_xiyou_save(s) or inst.is_empty():
		return false
	s.register_gear(inst)
	s.gear.append(inst)
	return s.owns_gear(inst)


## 捕获造物／掷词条事务快照：覆盖装备与世界随机流、预掷词缀池 rom、实例号计数、宝珠状态与测试磁带计数（R1 P2-2）
static func _capture_roll_txn(s: XState) -> Dictionary:
	if s == null:
		return {}
	var eq_stream: XRandomStream = s._equipment_random
	var world_stream: XRandomStream = s._world_random
	return {
		"runtime_random": s.runtime_random_snapshot(),
		"eq_snap": eq_stream.snapshot() if eq_stream != null else {},
		"eq_journal": eq_stream.journal.duplicate(true) if eq_stream != null else [],
		"eq_error": eq_stream.error if eq_stream != null else "",
		"world_snap": world_stream.snapshot() if world_stream != null else {},
		"world_journal": world_stream.journal.duplicate(true) if world_stream != null else [],
		"world_error": world_stream.error if world_stream != null else "",
		"rom": s.rom.duplicate(true),
		"next_gear_id": s.next_gear_id,
		"orb_state": s.orb_state.duplicate(true),
		"gear_roll_count": XGear.roll_count,
	}


## 回滚造物／掷词条事务：造物、扣件或入包任一步失败后完整恢复被推进的随机状态与预掷词缀池
static func _rollback_roll_txn(s: XState, tx: Dictionary) -> void:
	if s == null or tx.is_empty():
		return
	var rr: Dictionary = tx.get("runtime_random", {})
	if not s.restore_runtime_random(rr):
		# 兼容 scripted 测试流（valid_runtime_random 不接受 scripted=true）
		s.random_master = str(rr.get("master", ""))
		s.battle_serial = int(rr.get("battleSerial", 0))
		var eq_snap: Dictionary = tx.get("eq_snap", {})
		s._equipment_random = XRandomStream.restore(eq_snap) if not eq_snap.is_empty() else null
		var world_snap: Dictionary = tx.get("world_snap", {})
		s._world_random = XRandomStream.restore(world_snap) if not world_snap.is_empty() else null
	if s._equipment_random != null:
		s._equipment_random.journal = (tx.get("eq_journal", []) as Array).duplicate(true)
		s._equipment_random.error = str(tx.get("eq_error", ""))
	if s._world_random != null:
		s._world_random.journal = (tx.get("world_journal", []) as Array).duplicate(true)
		s._world_random.error = str(tx.get("world_error", ""))
	s.rom = (tx.get("rom", {}) as Dictionary).duplicate(true)
	s.next_gear_id = int(tx.get("next_gear_id", s.next_gear_id))
	s.orb_state = (tx.get("orb_state", {}) as Dictionary).duplicate(true)
	XGear.roll_count = int(tx.get("gear_roll_count", XGear.roll_count))


# ==== 见面礼（12-24～01-02，每档一次，占商店限购） ====

## 从 50 级商店清单里挑选见面礼候选（优先未拥有条目；若已确定 pending_welcome_key 则沿用，防止取消重掷）
static func _resolve_welcome_pick(s: XState) -> Dictionary:
	var pending := pending_welcome_key(s)
	if pending != "":
		var prow := shop_row(pending)
		if not prow.is_empty():
			return prow
	var candidates: Array = []
	for spec in XXmas.SHOP_LV50_EQUIP_BASES:
		var k := item_key(str(spec.kind), int(spec.base))
		if left(s, k) > 0:
			var r := shop_row(k)
			if not r.is_empty():
				candidates.append(r)
	if candidates.is_empty():
		return {}
	var idx := s.world_random().next_int_inclusive(0, candidates.size() - 1, "xmas_welcome_gift")
	return candidates[idx]


## 领取圣诞老人见面礼：
## - 仅西游档且处于 PHASE_SANTA（12-24～01-02）可领；收尾期（01-03～01-05）不发见面礼。
## - 若抽到冬青棘环（8206）且 require_holly_choice=true 且未传 holly_choice：锁定 welcome_pending_key 并返回 need_holly_choice，
##   由界面引导玩家四选一后再调本函数完成发放（取消不重掷）。
## - 成功后：发放热红酒＋该件 50 级装备，并同时写入 shop 限购账与 history["shop"]（商店该件立即变为已拥有／剩余 0）。
static func claim_welcome_gift(s, holly_choice = -1, require_holly_choice := false) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {"ok": false, "why": "not_xiyou"}
	if not XXmas.welcome_gift_open(s):
		return {"ok": false, "why": "closed"}
	if welcome_gift_claimed(s):
		return {"ok": false, "why": "already_claimed"}
	var row := _resolve_welcome_pick(s)
	var picked_key := str(row.get("key", ""))
	var chosen_holly := -1
	if not row.is_empty() and int(row.base) == XXmas.ARMOR_HOLLY_RING:
		chosen_holly = holly_index(holly_choice)
		if chosen_holly < 0:
			if require_holly_choice:
				XXmas.set_flag(s, "welcome_pending_key", picked_key)
				return {"ok": false, "why": "need_holly_choice", "key": picked_key, "row": row}
			chosen_holly = 0
	var inst := {}
	if not row.is_empty():
		var opts := {"source": "xmas_welcome_gift"}
		if chosen_holly >= 0:
			opts["holly"] = chosen_holly
		var tx := _capture_roll_txn(s)
		inst = _build_gear_instance(s, str(row.kind), int(row.base), opts)
		if inst.is_empty():
			_rollback_roll_txn(s, tx)
			return {"ok": false, "why": "grant_failed"}
		if not _register_and_append(s, inst):
			_rollback_roll_txn(s, tx)
			return {"ok": false, "why": "grant_failed"}
	XXmas.add_wine(s, WELCOME_WINE)
	var d := XXmas.ensure_data(s)
	d["welcome_claimed"] = true
	d.erase("welcome_pending_key")
	if picked_key != "":
		d["welcome_gift_item"] = picked_key
		var shop_tbl: Dictionary = XXmas.ensure_section(s, "shop", false)
		shop_tbl[picked_key] = maxi(1, int(shop_tbl.get(picked_key, 0)))
		XXmas.record_history(s, "shop", picked_key)
		notify_achievement(s, "shop_owned", {"source": "welcome_gift", "kind": str(row.kind), "base": int(row.base)})
		if all_shop_collected(s):
			notify_achievement(s, "regular", {"source": "welcome_gift", "key": picked_key})
	return {
		"ok": true,
		"why": "",
		"wine": WELCOME_WINE,
		"wine_total": XXmas.wine(s),
		"key": picked_key,
		"item": inst,
		"holly_choice": chosen_holly,
	}


# ==== 圣诞商店兑换（12-24～01-05，每件限购 1） ====

## 兑换一件圣诞商店装备：
## - 每次成交严格重验：西游档 → shop_open（防旧菜单跨日绕过）→ 合法条目 → 未售罄（含见面礼占限购）→ 冬青棘环四选一 → 热红酒余额。
## - 先造实例，失败不扣酒不占限购；扣酒、入包与账本同步提交。
static func buy(s, key: String, holly_choice = -1) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {"ok": false, "why": "not_xiyou"}
	if not XXmas.shop_open(s):
		return {"ok": false, "why": "closed"}
	var row := shop_row(key)
	if row.is_empty():
		return {"ok": false, "why": "bad"}
	if left(s, key) <= 0:
		return {"ok": false, "why": "sold_out"}
	var is_holly := str(row.kind) == "armor" and int(row.base) == XXmas.ARMOR_HOLLY_RING
	var hidx := holly_index(holly_choice) if is_holly else -1
	if is_holly and hidx < 0:
		return {"ok": false, "why": "need_holly_choice"}
	var cost := int(row.price)
	if XXmas.wine(s) < cost:
		return {"ok": false, "why": "wine"}
	var opts := {"source": "xmas_shop"}
	if is_holly:
		opts["holly"] = hidx
	var tx := _capture_roll_txn(s)
	var inst := _build_gear_instance(s, str(row.kind), int(row.base), opts)
	if inst.is_empty():
		_rollback_roll_txn(s, tx)
		return {"ok": false, "why": "grant_failed"}
	if not XXmas.spend_wine(s, cost):
		_rollback_roll_txn(s, tx)
		return {"ok": false, "why": "wine"}
	if not _register_and_append(s, inst):
		XXmas.add_wine(s, cost)  # 入包失败立即退酒
		_rollback_roll_txn(s, tx)
		return {"ok": false, "why": "grant_failed"}
	var shop_tbl: Dictionary = XXmas.ensure_section(s, "shop", false)
	shop_tbl[key] = int(shop_tbl.get(key, 0)) + 1
	XXmas.record_history(s, "shop", key)
	notify_achievement(s, "shop_owned", {"source": "shop", "kind": str(row.kind), "base": int(row.base)})
	if all_shop_collected(s):
		notify_achievement(s, "regular", {"source": "shop", "key": key})
	return {
		"ok": true,
		"why": "",
		"key": key,
		"item": inst,
		"cost": cost,
		"wine_left": XXmas.wine(s),
		"holly_choice": hidx,
	}


# ==== 红袜子发放（供 XXmasClock 空闲落奖与冷读补发共用） ====

## 红袜子账本实例号与补发抬分配器的安全上限（2^31 - 1，远低于 64 位整数上限与 JSON 精确整数上限 2^53 - 1；
## 账本实例号上限为 MAX_NEXT_GEAR_ID - 1，为 register_gear 的 next_gear_id = n + 1 预留后继号，确保补发绝不把分配器抬过上限）
const MAX_NEXT_GEAR_ID := 2147483647
const MAX_STOCKING_INSTANCE_NUM := MAX_NEXT_GEAR_ID - 1  # 2147483646


## 严格解析安全范围内的红袜实例号：仅接受 "xg:<正整数>" 且 1 <= N <= MAX_STOCKING_INSTANCE_NUM
## （拒绝 0、负数、超上限／超大值、前导零、正号、空白、任意串与非字符串）
static func _parse_safe_instance_num(v) -> int:
	if not (v is String):
		return 0
	var s: String = v
	if not s.begins_with("xg:"):
		return 0
	var num_part := s.substr(3)
	if num_part == "" or num_part.length() > str(MAX_STOCKING_INSTANCE_NUM).length() or not num_part.is_valid_int():
		return 0
	var n := int(num_part)
	if n <= 0 or n > MAX_STOCKING_INSTANCE_NUM or str(n) != num_part:
		return 0
	return n


## 红袜子生成种子（集成 xmas-integ）：T798 起红袜子走真实底件（带随机词缀），冷读补发要与原件逐项一致，
## 所以每只红袜子用自己的种子派生一条独立装备随机流生成，种子记在实例 meta 与按档账本里（纯标量，0～MAX_STOCKING_GEN_SEED 的整数）。
const MAX_STOCKING_GEN_SEED := 2147483647
const META_STOCKING_SEED := "xmas_stocking_seed"
## 红袜子发放归属档身份（T844 R1 P2-1）：区分本档发放件与星级仓库借入的外档件，避免卖借入件误记本档离档
const META_STOCKING_ORIGIN_SAVE := "xmas_stocking_origin_save"


## 严格校验红袜生成种子：int，或 JSON 读回的整值 float；范围 0～MAX_STOCKING_GEN_SEED（拒绝负数、超上限、小数、NaN、字符串、布尔）
static func valid_stocking_seed(v) -> bool:
	if v is int:
		return v >= 0 and v <= MAX_STOCKING_GEN_SEED
	if v is float:
		return not is_nan(v) and not is_inf(v) and floor(v) == v and v >= 0.0 and v <= float(MAX_STOCKING_GEN_SEED)
	return false


## 实例上记的生成种子（没有或不合格返回 -1）
static func stocking_seed_of(inst) -> int:
	if not (inst is Dictionary) or not (inst.get("meta") is Dictionary):
		return -1
	var v = (inst.meta as Dictionary).get(META_STOCKING_SEED)
	return int(v) if valid_stocking_seed(v) else -1


## 实例上记的发放归属档身份（无则返回 ""）
static func stocking_origin_save_of(inst) -> String:
	if not (inst is Dictionary) or not (inst.get("meta") is Dictionary):
		return ""
	var v = (inst.meta as Dictionary).get(META_STOCKING_ORIGIN_SAVE, "")
	return str(v) if v is String else ""


## 用种子派生的独立装备随机流与全新预掷池生成红袜子；生成完换回存档原来的流与预掷池（不推进存档装备流，补发与原件逐项一致）
static func _build_stocking_with_seed(s: XState, gen_seed: int) -> Dictionary:
	var saved_stream: XRandomStream = s._equipment_random
	var saved_rom: Dictionary = s.rom
	s._equipment_random = XRandomStream.create(XRandomStream.derive("%d" % gen_seed, "xmas_stocking"), "equipment")
	s.rom = {"x": [], "xn": 0, "xs": [], "xsn": 0, "g": [], "gn": 0, "m": []}
	var inst := _build_gear_instance(s, "armor", XXmas.ARMOR_STOCKING, {"source": "xmas_stocking"})
	s._equipment_random = saved_stream
	s.rom = saved_rom
	if not inst.is_empty():
		var meta: Dictionary = inst.get("meta") if inst.get("meta") is Dictionary else {}
		meta[META_STOCKING_SEED] = gen_seed
		var sid := XXmasClock.save_identity(s)
		if sid != "":
			meta[META_STOCKING_ORIGIN_SAVE] = sid
		inst["meta"] = meta
	return inst


## 统一红袜子造物与入包内核（走同一 XXmasGear／模板造物入口；forced_instance_id 非空时须落在安全实例号范围内，绝不把分配器抬过上限）。
## gen_seed < 0＝正常发放：从存档装备随机（XGear.roll）掷一个新种子；gen_seed >= 0＝冷读补发：用账本记的同一种子重生成，须在安全范围内。
static func _create_and_add_stocking(s: XState, forced_instance_id := "", gen_seed := -1) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {}
	var safe_forced_iid := ""
	if forced_instance_id != "":
		var forced_num := _parse_safe_instance_num(forced_instance_id)
		if forced_num <= 0 or forced_num > MAX_STOCKING_INSTANCE_NUM or forced_num + 1 > MAX_NEXT_GEAR_ID:
			return {}
		safe_forced_iid = "xg:%d" % forced_num
	if gen_seed >= 0 and not valid_stocking_seed(gen_seed):
		return {}
	var prev_next_id := s.next_gear_id
	var tx := _capture_roll_txn(s)
	var use_seed := gen_seed
	if use_seed < 0:
		use_seed = clampi(floori(XGear.roll(s) * (float(MAX_STOCKING_GEN_SEED) + 1.0)), 0, MAX_STOCKING_GEN_SEED)
	var inst := _build_stocking_with_seed(s, use_seed)
	if inst.is_empty():
		_rollback_roll_txn(s, tx)
		return {}
	if safe_forced_iid != "":
		inst["instanceId"] = safe_forced_iid
	if not _register_and_append(s, inst):
		_rollback_roll_txn(s, tx)
		return {}
	if safe_forced_iid != "":
		var next_cap := maxi(prev_next_id, MAX_NEXT_GEAR_ID)
		if s.next_gear_id > next_cap or s.next_gear_id <= 0:
			s.next_gear_id = next_cap
	return inst


## 发放一件「圣诞老人的红袜子」（8216）进入背包；仅负责单次造物与入包，是否已领的幂等状态由 XXmasClock 维护并校验
static func grant_stocking(s) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {"ok": false, "why": "not_xiyou"}
	var inst := _create_and_add_stocking(s)
	if inst.is_empty():
		return {"ok": false, "why": "grant_failed"}
	XXmas.record_history(s, "special", "stocking")
	notify_achievement(s, "vigil", {"instance_id": str(inst.get("instanceId", ""))})
	return {"ok": true, "why": "", "item": inst}


# ==== 两实例原子合成：圣冬麋鹿王（8213）＋ 圣诞老人的雪橇（8214）→ 圣冬雪夜灵影（8215） ====

## 列出当前背包中所有指定底号的圣诞坐骑具体实例（不含已穿戴在角色身上的，合成前须先卸下）
static func bag_mounts(s, base_id: int) -> Array:
	if not XXmas.is_xiyou_save(s):
		return []
	var out: Array = []
	for item in s.gear:
		if item is Dictionary and str(item.get("kind", "")) == "armor" and int(item.get("base", 0)) == base_id:
			out.append(item)
	return out


static func _bag_index(s: XState, inst: Dictionary) -> int:
	for i in range(s.gear.size()):
		if is_same(s.gear[i], inst):
			return i
	return -1


static func _consume_mount(s: XState, inst: Dictionary, step_idx: int) -> bool:
	if _craft_consume_override.is_valid():
		return bool(_craft_consume_override.call(s, inst, step_idx))
	return s.lose_gear(inst, true)


static func _deliver_crafted_spirit(s: XState, inst: Dictionary) -> bool:
	if _craft_deliver_override.is_valid():
		return bool(_craft_deliver_override.call(s, inst))
	return _register_and_append(s, inst)


static func _restore_bag_item(s: XState, inst: Dictionary, orig_idx: int) -> void:
	if _bag_index(s, inst) >= 0:
		return
	var pos := clampi(orig_idx, 0, s.gear.size())
	s.gear.insert(pos, inst)


## 原子合成圣冬雪夜灵影（8215）：
## - 必须传入具体的两个背包实例（elk_king_inst: 8213，sleigh_inst: 8214），按引用身份校验，不按底号随手扣第一件；
## - 默认锁定保护：任一父件带 [锁定] 且 allow_locked=false 时返回 locked（界面确认消费后再传 true，或玩家先解锁）；
## - 新产物全新掷 3 条不重复随机混沌神话词缀＋随机行，零继承父坐骑词缀／镶嵌／礼物雨／冬王威压；
## - 造物失败不扣件；第二件消耗失败或产物入包失败时全量回滚两父件，不写历史与成就。
static func craft_spirit_mount(s, elk_king_inst, sleigh_inst, allow_locked := false) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {"ok": false, "why": "not_xiyou"}
	if not XXmas.craft_open(s):
		return {"ok": false, "why": "closed"}
	if not (elk_king_inst is Dictionary) or not (sleigh_inst is Dictionary):
		return {"ok": false, "why": "bad_input"}
	var elk: Dictionary = XAffixAbsorb.real(elk_king_inst)
	var sleigh: Dictionary = XAffixAbsorb.real(sleigh_inst)
	if is_same(elk, sleigh):
		return {"ok": false, "why": "same_instance"}
	if str(elk.get("kind", "")) != "armor" or int(elk.get("base", 0)) != XXmas.ARMOR_MOUNT_ELK_KING:
		return {"ok": false, "why": "wrong_elk_king"}
	if str(sleigh.get("kind", "")) != "armor" or int(sleigh.get("base", 0)) != XXmas.ARMOR_MOUNT_SLEIGH:
		return {"ok": false, "why": "wrong_sleigh"}
	var idx_elk := _bag_index(s, elk)
	var idx_sleigh := _bag_index(s, sleigh)
	if idx_elk < 0 or idx_sleigh < 0:
		return {"ok": false, "why": "not_in_bag"}
	if not allow_locked and (XItemMarks.is_locked(s, elk) or XItemMarks.is_locked(s, sleigh)):
		return {"ok": false, "why": "locked"}
	# 1. 开启合成事务（造物掷词条、扣父件与入包放同一事务边界；任一步失败回滚背包与全部随机状态，R1 P2-2）
	var tx := _capture_roll_txn(s)
	var chaos_affixes := roll_chaos_affixes(s, 3)
	if chaos_affixes.size() < 3:
		_rollback_roll_txn(s, tx)
		return {"ok": false, "why": "no_chaos_pool"}
	var spirit := _build_gear_instance(s, "armor", XXmas.ARMOR_MOUNT_SPIRIT, {
		"source": "xmas_craft_spirit",
		"forced_affixes": chaos_affixes,
	})
	if spirit.is_empty():
		_rollback_roll_txn(s, tx)
		return {"ok": false, "why": "create_failed"}
	# 2. 按具体实例两步消费，任何一步失败立即回滚已扣实例与随机状态
	if not _consume_mount(s, elk, 0):
		_rollback_roll_txn(s, tx)
		return {"ok": false, "why": "consume_first_failed"}
	if not _consume_mount(s, sleigh, 1):
		_restore_bag_item(s, elk, idx_elk)
		_rollback_roll_txn(s, tx)
		return {"ok": false, "why": "consume_second_failed", "rolled_back": true}
	# 3. 产物登记入包，失败回滚两件父坐骑（按原顺序恢复位置）与随机状态
	if not _deliver_crafted_spirit(s, spirit):
		if idx_elk < idx_sleigh:
			_restore_bag_item(s, elk, idx_elk)
			_restore_bag_item(s, sleigh, idx_sleigh)
		else:
			_restore_bag_item(s, sleigh, idx_sleigh)
			_restore_bag_item(s, elk, idx_elk)
		_rollback_roll_txn(s, tx)
		return {"ok": false, "why": "deliver_failed", "rolled_back": true}
	# 4. 全部成功后才写历史、计数与成就
	var d := XXmas.ensure_data(s)
	d["spirit_craft_count"] = int(d.get("spirit_craft_count", 0)) + 1
	XXmas.record_history(s, "mounts", XXmas.ARMOR_MOUNT_SPIRIT)
	var chaos_ids: Array = chaos_affixes.map(func(a): return int(a.id))
	notify_achievement(s, "holy_rider", {
		"instance_id": str(spirit.get("instanceId", "")),
		"chaos_ids": chaos_ids,
	})
	XDropFx.emit_drop(s, spirit, {"source": "craft", "craft": true})
	return {
		"ok": true,
		"why": "",
		"item": spirit,
		"consumed": [elk, sleigh],
		"chaos_ids": chaos_ids,
	}
