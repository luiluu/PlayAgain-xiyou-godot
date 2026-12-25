class_name XTianqiFukongParts
extends RefCounted
## 【cc·天启篇·T919·未经审查】芙空进阶用的两样稀有料（红光龙源、异化龙源）和两块零件（坠星火、黑脉翼骨）：表外物品、掉落、配方。
## 依据：私密仓《天启篇_芙空与咩咩子_进阶与解锁_v0.2》2.2～2.4、第六节卡二；名字和文字照《T930_新稿文字统一》第三节。
## - 只在启封档读得到：物品 3421～3425 是表外记录（XDB.rec → has_item／item_rec），配方 471、472 由 XCrafting 附上；原表不加行，西游档零改动。
## - 掉落（XDungeon.battle_finished → after_run）：打赢地下河实验洞窟（地图 21）最后一只首领（敌群 90）算一趟，按副本档位攒点。
##   每点有固定几率直接出，攒满必出，出了清零；换档不清零，离开、败退、中途退出都留着。不吃掉率和难度加成。
##   掷中两样各给一份；某一样已经够了就只给缺的那样（平时两样总是一起够，只有丢过一样才会不齐）。
## - 「够 3 份」＝手里的料＋NEED×手里的那块零件，都连方桌仓库里的一起数：做成零件不会又掉；存进仓库不算少；真的没了（重置仓库清掉）会接着掉，不会卡死。
## - 芙空不在队、没开放、已选路：不掉、进度不动、配方不列。
## - 随机照进阶石：由存档种子和本档第几趟算出，读档重打结果一样，不取别处的随机数。
## - 存档：flags.tianqi.fukong 的 prog（攒的点）、runs（算过的趟数），缺当 0。
## - 铁匠升阶（以后的卡）用 PART_OF_ROUTE／held_part 查零件；装上后调 XTianqiFukong.set_fukong_route 与 XTianqiFukongRelic.set_form。
## 开关：ENABLED＝false 没有这四样东西、不掉、没有配方；COUNT_PARTS／COUNT_WAREHOUSE＝false 数「够 3 份」时不算零件／仓库里的。

static var ENABLED := true
static var COUNT_PARTS := true
static var COUNT_WAREHOUSE := true

const RED_SOURCE := 3421
const ALIEN_SOURCE := 3422
const STAR_FIRE := 3423
const VEIN_BONE := 3424
const SOUL := 3425                 # 灭龙之荒魂（T921，咩咩子进阶；掉落和进阶在 XTianqiMiemieziSoul）
const RECIPE_STAR := 471
const RECIPE_VEIN := 472

const NEED := 3                    # 一块零件要几份料，也是每样最多攒几份
const PART_OF := {RED_SOURCE: STAR_FIRE, ALIEN_SOURCE: VEIN_BONE}
const PART_OF_ROUTE := {"red": STAR_FIRE, "alien": VEIN_BONE}

const MAP := 21                    # 地下河实验洞窟
const LAST_TROOP := 90             # 麦克莱恩之影
const POINT_RATE := 0.03
const POINT_CAP := 48

const PRISM_FIRE := 115
const PRISM_DARK := 122
const PRISM_COUNT := 3
const ESSENCE_COUNT := 10          # 异源
const CRAFT_LEVEL := 35            # 队里最高等级

## 物品：名字、来历、用途、图标（XTianqiFukongRelic 的图标目录）
const ITEMS := {
	RED_SOURCE: {"name": "红光龙源", "lore": "卡瑟尔将火焰、自然与灵魂强行熔合时，燃于邪火精灵体内的赤红龙源。", "use": "用于打造「坠星火」。", "icon": 9},
	ALIEN_SOURCE: {"name": "异化龙源", "lore": "卡瑟尔吞噬麦克莱恩之影后尚未消化的残骸中，混杂着被异化的龙源。", "use": "用于打造「黑脉翼骨」。", "icon": 10},
	STAR_FIRE: {"name": "坠星火", "lore": "三份龙源熔铸为一的天坠余火，入水不熄。", "use": "可装入「天赫龙核」。", "icon": 7},
	VEIN_BONE: {"name": "黑脉翼骨", "lore": "以异化龙源浸铸的翼骨，冷却后骨面自行生出搏动的黑脉。", "use": "可装入「天赫龙核」。", "icon": 8},
	SOUL: {"name": "灭龙之荒魂", "lore": "无数陨于古龙之手的残魂聚而不散，终成这团无名、唯余怨恨的荒魂。", "use": "用于咩咩子进阶。", "icon": 6},
}
const TEXT_GOT := "获得%s。"
const TEXT_MISS := "实验炉余烬中隐有回响（进度 %d/%d）。"
const TEXT_ONE_ONLY := "「天赫龙核」仅可择一装入，另一块将无法使用。"

static var _items := {}
static var _recipes: Array = []


static func on(s = null) -> bool:
	return ENABLED and XTianqiFukong.ENABLED and XTianqi.active(s if s != null else XState.current)


## 掉不掉、列不列配方：开放了、在队、还没选路
static func open(s) -> bool:
	return s is XState and on(s) and not XTianqiPlaceholders.hidden(XTianqiFukong.ACTOR_FUKONG, s) \
		and s.party.has(XTianqiFukong.ACTOR_FUKONG) and XTianqiFukong.route_of(s) == "base"


# ---- 物品 ----

static func has_item(name: String, id: int) -> bool:
	return name == "Items" and ITEMS.has(id) and on()


## 底子借「异化石」（同异源）：price 0 不能买卖、不能在物品页使用
static func item_rec(id: int, base_table: Array) -> Dictionary:
	if not has_item("Items", id):
		return {}
	if _items.has(id):
		return _items[id]
	var t := XTianqiJinran.MATERIAL_TEMPLATE
	if base_table.size() <= t or not base_table[t] is Dictionary:
		return {}
	var row: Dictionary = ITEMS[id]
	var r: Dictionary = (base_table[t] as Dictionary).duplicate(true)
	r.id = id
	r.name = row.name
	r.description = "材料\n%s\n%s不可买卖。" % [row.lore, row.use]
	r.iconIndex = XTianqiFukongRelic.icon(int(row.icon))
	r.price = 0
	r.itypeId = 1
	r.consumable = false
	r.occasion = 3
	r.note = "<Not Independent Item>\n<quality:6>\n<ici:6>"
	r.meta = {"Not Independent Item": true, "quality": "6", "ici": "6"}
	_items[id] = r
	return r


## 背包里的数，COUNT_WAREHOUSE 时加上本档各个仓库里存的
static func owned(s: XState, id: int) -> int:
	var n := s.item_count(id)
	if COUNT_WAREHOUSE:
		for w in s.warehouses.values():
			if w is Dictionary and w.get("qtty") is Dictionary:
				for cat in ["item", "keyItem"]:
					n += int((w.qtty.get(cat, {}) as Dictionary).get(str(id), 0))
	return n


## 这样料算攒了几份：手里的＋已做成零件的
static func held(s: XState, source: int) -> int:
	return owned(s, source) + (NEED * owned(s, int(PART_OF[source])) if COUNT_PARTS else 0)


## 背包里有没有这条路的零件（铁匠升阶用）
static func held_part(s: XState, route: String) -> bool:
	return PART_OF_ROUTE.has(route) and s.item_count(int(PART_OF_ROUTE[route])) > 0


# ---- 掉落 ----

## 还缺哪几样
static func lacking(s: XState) -> Array:
	return PART_OF.keys().filter(func(id): return held(s, int(id)) < NEED)


static func progress(s: XState) -> int:
	var d = XTianqiSave.peek(s, XTianqiFukong.SAVE_SECTION)
	return int(d.get("prog", 0)) if d is Dictionary else 0


## 事件战斗打赢（XDungeon.battle_finished）：返回要弹的提示
static func after_run(s, troop: int, map_id: int) -> Array:
	if troop != LAST_TROOP or map_id != MAP or not open(s) or not XDungeon.inside(s):
		return []
	var want := lacking(s)
	if want.is_empty():
		return []
	var points := clampi(int(s.variable(XDungeon.VAR_TIER)), 1, 4)
	var d: Dictionary = XTianqiSave.section(s, XTianqiFukong.SAVE_SECTION)
	var prog := int(d.get("prog", 0)) + points
	var runs := int(d.get("runs", 0))
	var roll := XTianqiRandom.drop_hash(int(XTianqiDrop.store(s).get("seed", 0)), "fukong_source", runs)
	d["runs"] = runs + 1
	if prog < POINT_CAP and roll >= POINT_RATE * points:
		d["prog"] = prog
		return [TEXT_MISS % [prog, POINT_CAP]]
	d["prog"] = 0
	var names := ""
	for id in want:
		s.gain_item(int(id), 1)
		names += "「%s」" % ITEMS[id].name
	return [TEXT_GOT % names]


# ---- 配方 ----

static func _build_recipes() -> Array:
	var essence := XTianqiJinran.material_id()
	if essence <= 0:
		return []
	if _recipes.is_empty():
		for row in [[RECIPE_STAR, STAR_FIRE, RED_SOURCE, PRISM_FIRE], [RECIPE_VEIN, VEIN_BONE, ALIEN_SOURCE, PRISM_DARK]]:
			_recipes.append({"id": row[0], "result": {"type": "item", "id": row[1], "amount": 1},
				"materials": [{"type": "item", "id": row[2], "amount": NEED}, {"type": "item", "id": row[3], "amount": PRISM_COUNT},
					{"type": "item", "id": essence, "amount": ESSENCE_COUNT}],
				"goldCost": 0, "success": 100, "successGain": 0, "level": CRAFT_LEVEL, "category": "打造", "xp": 0, "xpDeprac": 0,
				"craftLevel": 1, "pxp": 0, "craftMultiple": false, "known": true})
	return _recipes


## 制作页附上的配方（XCrafting.recipes）；不该列时为空
static func extra_recipes(s) -> Array:
	return _build_recipes() if open(s) else []


static func extra_recipe(s, id: int) -> Dictionary:
	for r in extra_recipes(s):
		if int(r.id) == id:
			return r
	return {}


## 手里已有另一块零件时，做这一块之前的提醒；其余为 ""
static func craft_hint(s, r: Dictionary) -> String:
	if not open(s) or r.is_empty() or not str(r.result.type) == "item":
		return ""
	var made := int(r.result.id)
	if not PART_OF.values().has(made):
		return ""
	return TEXT_ONE_ONLY if PART_OF.values().any(func(p): return int(p) != made and owned(s, int(p)) > 0) else ""
