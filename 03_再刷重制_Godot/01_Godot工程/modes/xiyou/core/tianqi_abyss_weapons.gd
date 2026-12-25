class_name XTianqiAbyssWeapons
extends RefCounted
## 【cc·天启篇·未经审查】启封深渊新武器（T931）。只管启封，西游档每个入口第一行就返回。
## 数据 tianqi_data/abyss_weapons.json：每把一行，号在原表之外（8301 起），记录由 new_rec 现做，generated/ 的原表不动。
## 底子走 gear_base.json 的等级×品质（XTianqiGear.new_base）；普通加成写成现成标签和特性，照常归固定词条那条线封顶。

## 开关：false＝表外武器的特效全不生效、货架和掉落里也没有（已经拿到手的照旧能穿、能读档）
static var ENABLED := true

const PATH := "res://modes/xiyou/tianqi_data/abyss_weapons.json"
const META := "tq_abyss_weapon"
const ELEMENTS := {1: "物理", 2: "火焰", 3: "寒冰", 4: "大地", 5: "雷电", 6: "自然", 7: "奥术", 8: "神圣", 9: "黑暗"}
const TRAIT_XPARAM := 22
const TRAIT_PARAM := 21
const HEAL_ELEMENT := 10

static var _data: Dictionary = {}
static var _by_id: Dictionary = {}
static var _recs: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):  # 发行包里没有
			return {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {}
		_by_id = {}
		for w in _data.get("weapons", []):
			_by_id[int(w.id)] = w
	return _data


static func reload_table() -> void:
	_data = {}
	_by_id = {}
	_recs = {}


static func on(s = null) -> bool:
	return ENABLED and XTianqi.active(s if s != null else XState.current)


static func row(id: int) -> Dictionary:
	data()
	return _by_id.get(id, {})


static func ids() -> Array:
	data()
	return _by_id.keys()


# ---- 表外武器记录 ----

## 记录不看 ENABLED：关掉只停特效和来源，手上的武器还认得
static func has_new(table_name: String, id: int) -> bool:
	return table_name == "Weapons" and XTianqi.active(XState.current) and not row(id).is_empty()


static func new_rec(id: int, base_table: Array) -> Dictionary:
	if not _recs.has(id):
		_recs[id] = _make_rec(row(id), base_table[int(row(id).template)])
	return _recs[id]


static func _make_rec(w: Dictionary, tpl: Dictionary) -> Dictionary:
	var out := tpl.duplicate(true)
	var d := data()
	var level := int(d.level)
	out.id = int(w.id)
	out.name = str(w.name)
	out.iconIndex = int(w.icon)
	out.wtypeId = int(w.wtype)
	out.etypeId = 1
	out.price = 10000
	out.description = str(tpl.get("description", "")).get_slice("\n", 0)
	# 主攻只给一边（new_base 看哪边大）；敏捷、幸运同同类武器，按副属性留一小份
	var params := [0, 0, 0, 0, 0, 0, int(d.agi), int(d.luk)]
	params[2 if str(w.main) == "atk" else 4] = int(d.attack)
	out.params = params
	out.equipment.suits = []
	var elems: Array = w.elements
	var hc := float(w.hit_crit_pct) / 100.0
	var traits := [{"code": XBattler.TRAIT_ATTACK_ELEMENT, "dataId": int(elems[0]) if not elems.is_empty() else 1, "value": 0},
		{"code": TRAIT_XPARAM, "dataId": 0, "value": hc}, {"code": TRAIT_XPARAM, "dataId": 2, "value": hc}]
	if w.has("mhp_pct"):
		traits.append({"code": TRAIT_PARAM, "dataId": 0, "value": 1.0 + float(w.mhp_pct) / 100.0})
	traits.append_array((tpl.get("traits", []) as Array).filter(func(t): return int(t.code) == 54).map(func(t): return t.duplicate()))  # 双手武器不能带副手，同同类
	out.traits = traits
	var note := "<dh:183>\n<PushDct>\n<req_level:%d>\n<Random Variance: %d>\n<Variable 201 sell Price: 1>\n<quality:%d>\n<ici:9>" % [
		level, int(tpl.get("equipment", {}).get("variance", 0)), int(d.quality)]
	for e in elems:
		note += "\n<Element Amplify %d: +%d%%>" % [int(e), int(w.element_pct)]
	if w.has("heal_pct"):
		note += "\n<Element Amplify %d: +%d%%>" % [HEAL_ELEMENT, int(w.heal_pct)]
	if w.has("skill_pct"):
		for k in ["A", "B", "C"]:
			note += "\n<SkillTypesDvup%s: %d%%>" % [k, int(w.skill_pct)]
	if w.has("crit_dmg_pct"):
		note += "\n<passiveCrHarmRi:%d>" % int(w.crit_dmg_pct)
	note += "\n<pos=APs text=等级需求:%d size=18 color=rgba(255,255,255,1) line=false align=0>" % level
	for line in card_lines(w):
		note += "\n<pos=APs text=%s size=18 color=rgba(255,255,255,1) line=false align=0>" % line
	out.note = note
	out.meta = XTianqiSkills.parse_meta(note)
	out.yep = XTianqiSkills.parse_yep(note)
	return out


## 卡面：普通加成一行一条，最后一行是特效
static func card_lines(w: Dictionary) -> Array:
	var out := ["暴击率、命中率 +%d%%" % int(w.hit_crit_pct)]
	if w.has("mhp_pct"):
		out.append("最大生命 +%d%%" % int(w.mhp_pct))
	if w.has("damage_reduction_pct"):
		out.append("所受伤害 −%d%%" % int(w.damage_reduction_pct))
	if w.has("heal_pct"):
		out.append("治疗 +%d%%" % int(w.heal_pct))
	if w.has("skill_pct"):
		out.append("技能伤害 +%d%%" % int(w.skill_pct))
	if not (w.elements as Array).is_empty():
		out.append("%s伤害 +%d%%" % ["、".join((w.elements as Array).map(func(e): return ELEMENTS[int(e)])), int(w.element_pct)])
	if w.has("crit_dmg_pct"):
		out.append("暴击伤害 +%d%%" % int(w.crit_dmg_pct))
	out.append("\\c[1]特效：%s（%s）" % [str(w.effect_name), str(w.effect_text)])
	return out


# ---- 认装备 ----

## 主手那把的数据；没拿、拿的是别的为空。副手那把不算；光着手的 178 第 0 格不算
static func held(a) -> Dictionary:
	if not (a is XActor) or a._cat_bare or a.equips.is_empty() or not on():
		return {}
	var e = a.equips[0]
	if not (e is Dictionary) or e.is_empty() or str(e.get("kind", "")) != "weapon":
		return {}
	return row(int(e.get("base", e.get("id", 0))))


## 主手特效的参数；代号对不上为空
static func fx(a, code: String) -> Dictionary:
	var f: Dictionary = held(a).get("effect", {})
	return f if str(f.get("code", "")) == code else {}


## XTianqiAffixBattle.personal_parts：卡面「所受伤害 −N%」，和词条减伤相乘后一起封顶。不分主副手，同别的普通加成
static func damage_taken_rate(a) -> float:
	if not (a is XActor) or not on():
		return 1.0
	var m := 1.0
	for e in a.equip_list():
		if str(e.get("kind", "")) == "weapon":
			m *= 1.0 - float(row(int(e.get("base", 0))).get("damage_reduction_pct", 0)) / 100.0
	return m
