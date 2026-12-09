class_name XXiyouForgeBooks
extends RefCounted
## 西游档锻造书修复（T757，Kyo 12-08 D330 及补充）：
## 1. 非天 Item 3047《神魔锻造之书：极光剑一【非天专用】》（CE 9021）：补西游档表外配方 461
##    （Weapon 4002 极光剑一×1 + Item 2530 人道意志碎片×200 + Item 2867 锻造锤×5 → Weapon 4003 极光剑一*剑道，珠宝 1 级）。
## 2. Item 3045《神驹培养手册：光明独角兽》（CE 9019）：补西游档表外配方 463
##    （Armor 4472 白马×1 + Item 2530 人道意志碎片×200 + Item 2867 锻造锤×5 → Armor 7997 光明独角兽，珠宝 1 级）；
##    配套 XQilinxing 麒麟对剑专武配方已迁至空号 466/467，读档按「宁多给、不收回」一次性幂等迁移老档 known["463"/"464"]。
## 3. Item 3058《神魔锻造之书：极光剑一》（CE 9037）：拦截原版 crafting learn 458，不再误解锁 458 杰作无我；
##    老档已点亮的 known["458"] 不收回；西游档物品说明改为纪念收藏品口吻且翻阅不消耗，掉落不变。
## 4. 仅在已载入西游档（XState.current != null 且非天启篇）时生效，不修改 XDB.table 共享原表与天启篇。
## 回退：ENABLED = false 并 clear_cache() 还原原版；原版参照测试由 XCanglong.original_data() 一并关闭。

static var ENABLED := true

const RECIPE_FEITIAN := 461       # Item 3047 → CE 9021 → 珠宝 1 级：极光剑一*剑道（Weapon 4003）
const RECIPE_UNICORN := 463       # Item 3045 → CE 9019 → 珠宝 1 级：光明独角兽（Armor 7997）
const ITEM_AURORA_RELIC := 3058   # 《神魔锻造之书：极光剑一》（无害化为纪念收藏品）
const CE_AURORA_RELIC := 9037     # 原版 crafting learn 458（撞号杰作无我），西游档拦截

const MIGRATE_FLAG := "_t757RecipeMigrate"
const MIGRATE_REV := 1
const LEGACY_W74_RECIPE := 463
const LEGACY_W75_RECIPE := 464
const ENEMY_DARK_WUKONG := 584

const ITEM_3058_DESC := "收藏品\n记载着极光剑一锻造之法的残卷，如今只剩收藏价值。"
const ITEM_3058_APS_OLD := "学习需求:珠宝等级1"
const ITEM_3058_APS_NEW := "纪念收藏品，翻阅不会习得配方"
const CE_9037_TOAST := "这卷《神魔锻造之书：极光剑一》早已残缺，只剩收藏价值。"

static var _rec_cache := {}            # "Table:id" -> [base_ref, patched_copy]
static var _extra_recipes_cache: Array = []


static func xiyou_save_on() -> bool:
	return ENABLED and XState.current != null and not XTianqi.active(XState.current)


static func original_data() -> void:
	ENABLED = false
	clear_cache()


static func clear_cache() -> void:
	_rec_cache.clear()
	_extra_recipes_cache.clear()
	XQilinxing.clear_cache()


static func extra_recipes() -> Array:
	if not ENABLED:
		return []
	if _extra_recipes_cache.is_empty():
		_extra_recipes_cache = [
			_make_recipe(RECIPE_FEITIAN, "weapon", 4003, [
				{"type": "weapon", "id": 4002, "amount": 1, "cons": false},
				{"type": "item", "id": 2530, "amount": 200, "cons": false},
				{"type": "item", "id": 2867, "amount": 5, "cons": false},
			], "珠宝"),
			_make_recipe(RECIPE_UNICORN, "armor", 7997, [
				{"type": "armor", "id": 4472, "amount": 1, "cons": false},
				{"type": "item", "id": 2530, "amount": 200, "cons": false},
				{"type": "item", "id": 2867, "amount": 5, "cons": false},
			], "珠宝"),
		]
	return _extra_recipes_cache


static func extra_recipe(id: int) -> Dictionary:
	for r in extra_recipes():
		if int(r.id) == id:
			return r
	return {}


static func _make_recipe(id: int, res_type: String, res_id: int, materials: Array, category: String) -> Dictionary:
	return {
		"id": id,
		"result": {"type": res_type, "id": res_id, "amount": 1},
		"materials": materials,
		"goldCost": 0,
		"success": 100,
		"successGain": 0,
		"level": 1,
		"category": category,
		"xp": 10,
		"xpDeprac": 0,
		"craftLevel": 1,
		"pxp": 0,
		"craftMultiple": true,
		"known": false,
	}


static func touches(table_name: String, id: int) -> bool:
	match table_name:
		"Items":
			return id == ITEM_AURORA_RELIC
		"CommonEvents":
			return id == CE_AURORA_RELIC
	return false


static func rec(table_name: String, id: int, base: Dictionary) -> Dictionary:
	if not ENABLED or base.is_empty():
		return base
	var key := "%s:%d" % [table_name, id]
	var cached = _rec_cache.get(key)
	if cached is Array and cached.size() == 2 and is_same(cached[0], base):
		return cached[1]
	var r: Dictionary = base.duplicate(true)
	match table_name:
		"Items":
			if id == ITEM_AURORA_RELIC:
				r.description = ITEM_3058_DESC
				r.consumable = false
				var note := str(r.get("note", ""))
				r.note = note.replace(ITEM_3058_APS_OLD, ITEM_3058_APS_NEW)
				if r.get("meta") is Dictionary:
					r.meta = XZhenqi.extract_meta(str(r.note))
		"CommonEvents":
			if id == CE_AURORA_RELIC:
				r.list = [
					{"code": 355, "indent": 0, "parameters": ["$.toaster({ message : '%s'});" % CE_9037_TOAST]},
					{"code": 0, "indent": 0, "parameters": []},
				]
	_rec_cache[key] = [base, r]
	return r


static func on_new_game(s: XState) -> void:
	if s == null or not ENABLED or XTianqi.active(s):
		return
	s.flags[MIGRATE_FLAG] = MIGRATE_REV


## 新版中通过 crafting learn 463 习得光明独角兽时补记迁移版本，避免早年空档先学 3045 再读档被误判为旧 T702 463
static func on_learn_recipe(s: XState, id: int, on: bool) -> void:
	if not on or id != RECIPE_UNICORN or s == null or not ENABLED or XTianqi.active(s):
		return
	if int(s.flags.get(MIGRATE_FLAG, 0)) < MIGRATE_REV:
		s.flags[MIGRATE_FLAG] = MIGRATE_REV


## 西游档老档 known["463"/"464"] 一次性幂等迁移（宁多给、不收回）：
## - 仅在西游档且存档未记迁移版本、且 known 含 463 或 464 时执行（无相关键时不写 flags，保持 save_roundtrip 一致）。
## - known["464"] 为真 → 补点亮 467（XQilinxing.RECIPE_W75），不清 464。
## - known["463"] 为真且满足「打过 584 或 known["464"] 为真 或包/装备/仓库持有 W74/W75」→ 补点亮 466（XQilinxing.RECIPE_W74）。
## - known["463"] 一律不清（作为光明独角兽配方保留）。
static func after_load(s: XState) -> int:
	if s == null or not ENABLED or XTianqi.active(s):
		return 0
	if int(s.flags.get(MIGRATE_FLAG, 0)) >= MIGRATE_REV:
		return 0
	var known = s.crafting.get("known")
	if not (known is Dictionary):
		return 0
	var k463 := str(LEGACY_W74_RECIPE)
	var k464 := str(LEGACY_W75_RECIPE)
	var has_463 := bool(known.get(k463, false))
	var has_464 := bool(known.get(k464, false))
	if not has_463 and not has_464:
		return 0
	var changed := 0
	var k_w74 := str(XQilinxing.RECIPE_W74)
	var k_w75 := str(XQilinxing.RECIPE_W75)
	if has_464 and not bool(known.get(k_w75, false)):
		known[k_w75] = true
		changed += 1
	if has_463:
		var likely_w74 := XEnemyBook.defeat_number(s, ENEMY_DARK_WUKONG) > 0 \
			or has_464 \
			or XQilinxing.owns_base_gear(s, "weapon", 74) \
			or XQilinxing.owns_base_gear(s, "weapon", 75)
		if likely_w74 and not bool(known.get(k_w74, false)):
			known[k_w74] = true
			changed += 1
	s.flags[MIGRATE_FLAG] = MIGRATE_REV
	return changed
