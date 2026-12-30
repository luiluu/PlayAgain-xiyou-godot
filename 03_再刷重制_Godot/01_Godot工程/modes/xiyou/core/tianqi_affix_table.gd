class_name XTianqiAffixTable
extends RefCounted
## 天启篇词条总表（来源：天启篇词条重构设计稿 v0.3），数据在 tianqi_data/affix_table.json。
## 只读查表：不掷随机数、不碰存档、不引用 XDB 或转换产物。掷词条、结算、深渊商人接线是下一步的事。
## 每条词条存「一排数值」；层的 tier_start 决定从第几阶开始出，第 t 阶取这一排从 (t - tier_start) 起的三个数，
## 依次是普通、上品、极（所以上一阶的极＝下一阶的上品）。三种成色的值都在这里现算，表里不展开。
## Python 那边 03_转换工具/天启篇词条表校验.py 用同一套算法校验，改一边要改另一边。

const DATA := "res://modes/xiyou/tianqi_data/affix_table.json"
const GRADES := ["normal", "fine", "perfect"]  # 普通、上品、极
const MAX_TIER := 4
## T783（D344，Kyo 12-09）：启封随机词条「命中」（hit）提档至 [3, 5, 7, 10, 13, 16]（3%～16%）；false＝回退到旧值 [1, 2, 3, 5, 6, 8]。
static var HIT_AFFIX_T783 := true
const HIT_LEGACY_VALUES := [1, 2, 3, 5, 6, 8]

static var _data := {}
## 读表失败过（发行包排除了 tianqi_data/）：不再每次查词条都重读、报 JSON 解析错（同 XTianqiSkills._load_failed）
static var _load_failed := false


static func data() -> Dictionary:
	if _data.is_empty() and not _load_failed:
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
		_data = d if d is Dictionary else {}
		_load_failed = _data.is_empty()
	return _data


## 测试用：换掉表（传空字典＝下次重新读文件）
static func reload_table(d := {}) -> void:
	_data = d
	_load_failed = false


static func _find(list_key: String, key: String) -> Dictionary:
	for x in data().get(list_key, []):
		if str(x.get("key", "")) == key:
			return x
	return {}


static func affix(key: String) -> Dictionary:
	if key == "skill_level":  # 技能等级词条另放一节，不进 affixes／candidates（T873，XTianqiSkillAffix）
		return data().get("skill_level", {}).get("affix", {})
	return _find("affixes", key)


static func affixes(layer := "") -> Array:
	return data().get("affixes", []).filter(func(a): return layer == "" or str(a.layer) == layer)


static func layer(key: String) -> Dictionary:
	return _find("layers", key)


static func tier_start(affix_key: String) -> int:
	var a := affix(affix_key)
	if a.is_empty():
		return 0
	if a.has("min_tier"):
		return int(a.min_tier)
	return int(layer(str(a.get("layer", ""))).get("tier_start", 0))


## 第 tier 阶（1～4）、成色 grade（normal／fine／perfect）的数值；不能出的阶、不认识的键返回 null。
static func value(affix_key: String, tier: int, grade: String) -> Variant:
	var a := affix(affix_key)
	var g := GRADES.find(grade)
	if a.is_empty() or g < 0 or tier < 1 or tier > MAX_TIER:
		return null
	var start := tier_start(affix_key)
	if start <= 0 or tier < start:
		return null
	var vals: Array = HIT_LEGACY_VALUES if (affix_key == "hit" and not HIT_AFFIX_T783) else a.get("values", [])
	if bool(a.get("fixed", false)):
		return vals[0] if not vals.is_empty() else null
	var i := tier - start + g
	return vals[i] if i < vals.size() else null


## 暴怒这类带第二个数的词条（secondary.values）：第二排按同样的阶和成色取；没有或不能出返回 null。
static func secondary_value(affix_key: String, tier: int, grade: String) -> Variant:
	var sec: Array = affix(affix_key).get("secondary", {}).get("values", [])
	if sec.is_empty() or value(affix_key, tier, grade) == null:
		return null
	return sec[tier - tier_start(affix_key) + GRADES.find(grade)]


## 能不能出：value 不是 null
static func available(affix_key: String, tier: int) -> bool:
	return value(affix_key, tier, "normal") != null


## T826（D463）：这一条在给定阶位、栏位与品质下能不能出（校验 min_tier／slots／min_quality）
static func available_for(affix_key: String, tier: int, slot_key := "", quality_key := "") -> bool:
	if not available(affix_key, tier):
		return false
	var a := affix(affix_key)
	if slot_key != "" and a.has("slots"):
		var slots = a.get("slots", [])
		if slots is Array and not (slots as Array).is_empty() and not (slots as Array).has(slot_key):
			return false
	if quality_key != "" and a.has("min_quality"):
		var req := str(a.get("min_quality", ""))
		if req != "":
			var qs: Array = data().get("qualities", []).map(func(x): return str(x.get("key", "")))
			var have_i := qs.find(quality_key)
			var req_i := qs.find(req)
			if req_i >= 0 and (have_i < 0 or have_i < req_i):
				return false
	return true


## T826（D463）：是否是再动、回响（战技／魔法两种变体）这两条极端稀有词条（重铸、武器吸取、深渊商人禁用）
static func is_action_rare(key: String) -> bool:
	return key == "reaction" or key == "recast"


static func tier_of_level(level: int) -> int:
	for t in data().get("tiers", []):
		var hi = t.get("max_level")
		if level >= int(t.min_level) and (hi == null or level <= int(hi)):
			return int(t.tier)
	return 1 if level < 1 else MAX_TIER


## 通用法宝按养成进度分阶：progress＝当前等级／满级（0～1）
static func artifact_tier(progress: float) -> int:
	for step in data().get("artifact_aura", {}).get("tier_by_growth", []):
		var b = step.get("below")
		if b == null or progress < float(b.num) / float(b.den):
			return int(step.tier)
	return MAX_TIER


## 栏位键（weapon、offhand、head、body、hands、waist、legs、feet、necklace、ring、artifact、mount）→ 栏位组键
static func slot_group(slot_key: String) -> String:
	return str(_find("slots", slot_key).get("group", ""))


static func slot_has_aura(slot_key: String) -> bool:
	return bool(_find("slots", slot_key).get("aura", false))


## 某层在某栏位组能出的词条键（按表里的顺序）。光环层只看栏位组能不能出光环，不看标签。
static func candidates(layer_key: String, group_key: String) -> Array:
	var g := _find("slot_groups", group_key)
	if g.is_empty() or not (layer_key in g.get("layers", [])):
		return []
	var tags: Array = g.get("tags", [])
	var out := []
	for a in affixes(layer_key):
		if layer_key == "aura" or str(a.tag) in tags:
			out.append(str(a.key))
	return out


## 难度键（XTianqi.DIFFICULTIES 的 key）→ {base, special, legendary} 三层几率（合计 1）
static func layer_odds(difficulty_key: String) -> Dictionary:
	return data().get("layer_odds", {}).get(difficulty_key, {})


## 品质键（putong、youxiu、jingliang、shishi、chuanshuo、buxiu、shenhua）→ 普通词条槽数
static func slot_count(quality_key: String) -> int:
	return int(_find("qualities", quality_key).get("slots", 0))


## 这一层在这个品质的装备上每件最多几条（qualities.per_item_max，没写回落到层自己的上限）；-1＝不限
static func per_item_max(layer_key: String, quality_key: String) -> int:
	var v = _find("qualities", quality_key).get("per_item_max", {}).get(layer_key, layer(layer_key).get("per_item_max"))
	return -1 if v == null else int(v)


## 品质键 → 这个品质的武器能吸取几次（T772）
static func absorb_count(quality_key: String) -> int:
	return int(_find("qualities", quality_key).get("absorb", 0))


## 掷到 layer 层时依次试哪些层：先本层，再按退路表往低层退；低层都空了才往高层找（难度几率 0 的层不给）
static func layer_tries(layer_key: String, odds: Dictionary) -> Array:
	var order: Array = data().get("layer_fallback", [])
	var at := order.find(layer_key)
	var out: Array = [layer_key]
	for i in range(at + 1, order.size()):
		out.append(order[i])
	for i in range(at - 1, -1, -1):
		if float(odds.get(order[i], 0.0)) > 0.0:
			out.append(order[i])
	return out


static func quality_layers(quality_key: String) -> Array:
	return _find("qualities", quality_key).get("layers", [])


## 不是极时出上品的几率
static func fine_chance(quality_key: String) -> float:
	return float(data().get("grade_odds", {}).get("fine_by_quality", {}).get(quality_key, 0))


static func perfect_chance() -> float:
	return float(data().get("grade_odds", {}).get("perfect", 0))
