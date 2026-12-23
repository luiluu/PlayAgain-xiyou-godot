class_name XTianqiSkillCategory
extends RefCounted
## 【小A·天启篇·T893·未经审查】技能类别完整系统（D512：普攻、凡技、玄技、天技、治疗、复活、辅助）。
## 唯一数据源：tianqi_data/skill_categories.json。代码内部 type 键（skill_groups.json／skill_peak.json）不改，
## 类别显示名、淡雅配色、角标形状、点击说明、归类规矩与表外主动招归类全从这一处读。
## - 只在启封档（XTianqi.active）且 ENABLED 开着时生效；西游档零改动。
## - 表外主动招（角色缺漏 30、装备主动 58、通用书主动 196）只供显示、筛选与图鉴读类别，不进 skill_groups.json，不进词条池。

const PATH := "res://modes/xiyou/tianqi_data/skill_categories.json"

## 回退总开关：false＝所有界面与标签回退原样
static var ENABLED := true

static var _loaded := false
static var _data := {}
static var _order: Array = []
static var _cats := {}          # key -> {name, color, badge, tip, col: Color}
static var _imap := {}          # 内部 type 键 -> category key
static var _extra := {}         # int skill_id -> category key（表外主动招）
static var _group_by_id := {}   # int skill_id -> 内部 type 键（无 actor 场景图鉴兜底）
static var _sub_ids := {}       # int skill_id -> true（skill_groups.json 的追加／派生 sub 号）


static func on(s = null) -> bool:
	if not ENABLED:
		return false
	var st = s if s != null else XState.current
	return XTianqi.active(st) and not _ensure().is_empty()


static func _ensure() -> Dictionary:
	if _loaded:
		return _data
	_loaded = true
	if XDataFile.missing(PATH):  # 发行包里没有
		return _data
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (d is Dictionary):
		push_error("XTianqiSkillCategory: 读不了 " + PATH)
		return _data
	_data = d
	_order = Array(d.get("order", []))
	var raw_cats: Dictionary = d.get("categories", {})
	for k in raw_cats:
		var row: Dictionary = (raw_cats[k] as Dictionary).duplicate()
		row["col"] = Color(str(row.get("color", "#c8c4bc")))
		_cats[str(k)] = row
	var raw_imap: Dictionary = d.get("internal_map", {})
	for k in raw_imap:
		_imap[str(k)] = str(raw_imap[k])
	var ex: Dictionary = d.get("extra_skills", {})
	for bucket in ["actor_missing", "gear_active", "general_books"]:
		var m = ex.get(bucket, {})
		if m is Dictionary:
			for sid in m:
				if str(sid).is_valid_int():
					_extra[int(sid)] = str(m[sid])
	return _data


static func _ensure_group_index() -> void:
	if not _group_by_id.is_empty():
		return
	XTianqiSkillLevel._load()
	for id in XTianqiSkillLevel._attack:
		_group_by_id[int(id)] = "普攻"
	for aid in XTianqiSkillLevel._groups:
		var rows: Dictionary = XTianqiSkillLevel._groups[aid]
		for r in rows:
			var g: Dictionary = rows[r]
			var base_t := str(g.get("type", ""))
			var mixed: Dictionary = g.get("types", {})
			for sid in g.get("ids", []):
				var i := int(sid)
				_group_by_id[i] = str(mixed.get(str(i), base_t))
			for sub_id in g.get("sub", []):
				_sub_ids[int(sub_id)] = true
	for aid in XTianqiSkillLevel._index:
		var idx: Dictionary = XTianqiSkillLevel._index[aid]
		for sid in idx:
			var i := int(sid)
			if not _group_by_id.has(i) and int(idx[sid][0]) == XTianqiSkillLevel.ATTACK:
				_group_by_id[i] = "普攻"


## 是否为追加／追击／派生／支援／合击等副招（用于符文之语避免与 followup 双匹配）
static func is_followup_sub(actor, skill_id: int) -> bool:
	if skill_id <= 0:
		return false
	if actor is XActor:
		var e := XTianqiSkillLevel.entry(actor, skill_id)
		if bool(e[1]):
			return true
	_ensure_group_index()
	if _sub_ids.has(skill_id):
		return true
	var kd := str(XTianqiSkills.spec(skill_id).get("kind", ""))
	for pfx in ["追加", "追击", "派生", "支援", "合击"]:
		if kd.begins_with(pfx):
			return true
	return false


## 供测试重读用
static func clear_cache() -> void:
	_loaded = false
	_data = {}
	_order = []
	_cats = {}
	_imap = {}
	_extra = {}
	_group_by_id = {}
	_sub_ids = {}


## 七类固定展示顺序：["basic", "fanji", "xuanji", "tianji", "heal", "revive", "support"]
static func order() -> Array:
	_ensure()
	return _order.duplicate()


## 内部 type 键（如 "常规·单体"、"爆发"、"大招"、"功能"）或类别键本身 → 规范类别键（basic/fanji/xuanji/tianji/heal/revive/support）
static func key_of(raw: String) -> String:
	_ensure()
	if _cats.has(raw):
		return raw
	return str(_imap.get(raw, ""))


static func meta(raw: String) -> Dictionary:
	_ensure()
	var k := key_of(raw)
	return (_cats.get(k, {}) as Dictionary)


## 从唯一数据表取显示名（支持传类别键 "fanji" 或内部键 "常规·单体"/"爆发"/"大招"/"功能"）
static func display_name(raw: String) -> String:
	return str(meta(raw).get("name", ""))


static func color(raw: String) -> Color:
	var m := meta(raw)
	return m.get("col", Color("#c8c4bc")) if m.has("col") else Color("#c8c4bc")


static func badge(raw: String) -> String:
	return str(meta(raw).get("badge", ""))


static func tip(raw: String) -> String:
	return str(meta(raw).get("tip", ""))


## 技能归哪一类（返回七类键之一，被动或非主动招返回 ""）。
## 优先级：1. skill_groups.json（按人按号读 XTianqiSkillLevel.type_of，与 13 级效果和词条同一套）
##         2. 普攻共用号（skill 1 及 attack_shared）
##         3. 无角色上下文（图鉴等）按技能号查 skill_groups 全表
##         4. 表外主动招补录（extra_skills：角色缺漏／装备主动／通用书）
static func category_of(actor, skill_id: int) -> String:
	_ensure()
	if skill_id <= 0:
		return ""
	if actor is XActor:
		var t := XTianqiSkillLevel.type_of(actor, skill_id)
		if t != "":
			var k := key_of(t)
			if k != "":
				return k
	else:
		_ensure_group_index()
		if _group_by_id.has(skill_id):
			var k2 := key_of(str(_group_by_id[skill_id]))
			if k2 != "":
				return k2
	if skill_id == XTianqiSkillLevel.ATTACK:
		return "basic"
	XTianqiSkillLevel._load()
	if XTianqiSkillLevel._attack.has(skill_id):
		return "basic"
	if _extra.has(skill_id):
		return str(_extra[skill_id])
	if actor is XActor:
		_ensure_group_index()
		if _group_by_id.has(skill_id):
			var k3 := key_of(str(_group_by_id[skill_id]))
			if k3 != "":
				return k3
	return ""


## 图鉴等仅有 actor_id 没有 XActor 实例时的查类入口（可精确区分觉醒前后／分路）
static func category_of_actor_id(actor_id: int, skill_id: int) -> String:
	_ensure()
	if skill_id <= 0:
		return ""
	if actor_id > 0:
		XTianqiSkillLevel._load()
		var idx: Dictionary = XTianqiSkillLevel._index.get(actor_id, {})
		if idx.has(skill_id):
			var r := int(idx[skill_id][0])
			if r == XTianqiSkillLevel.ATTACK:
				return "basic"
			var g: Dictionary = XTianqiSkillLevel._groups.get(actor_id, {}).get(r, {})
			var t := str(g.get("types", {}).get(str(skill_id), g.get("type", "")))
			var k := key_of(t)
			if k != "":
				return k
	return category_of(null, skill_id)


## 技能是否为伤害类（决定合成标签要不要写「伤害 · 元素」两项；治疗、复活、辅助不写后两项）
static func shows_damage_tags(cat_key: String) -> bool:
	return cat_key in ["basic", "fanji", "xuanji", "tianji"]


## 范围短字（只写范围，不重复段数；有 actor 时兼顾异化投影与云裳云丝展幅）
static func scope_text(skill: Dictionary, actor = null) -> String:
	var sk := skill
	if actor is XActor:
		var proj := XAlienBattle.project(actor, skill)
		if proj is Dictionary and not proj.is_empty():
			sk = proj
		var sid := int(sk.get("id", 0))
		if int(actor.actor_id) == 174 and sid in [10270, 10271, 10274, 10282]:
			var g: Array = XYunshang.GATES.get(10276, [1, 0])
			var rk := XAdvance.rank(XState.current, 174) if XState.current != null else 0
			if actor.skill_ids.has(10276) and int(actor.level) >= int(g[0]) and rk >= int(g[1]):
				return "全体"
	var sc := int(sk.get("scope", 0))
	match sc:
		1:
			return "单体"
		2:
			return "全体"
		3, 4, 5, 6:
			return "随机"
		7:
			return "队友"
		8:
			return "全体队友"
		9:
			return "倒下队友"
		10:
			return "全体倒下队友"
		11:
			return "自身"
		_:
			return ""


## 伤害类型短字（D511：只有物理、魔法、真实三种；混合伤害写「物理/魔法」）
static func damage_type_text(skill: Dictionary) -> String:
	var sid := int(skill.get("id", 0))
	var sp := XTianqiSkills.spec(sid)
	var dmg_sp = sp.get("damage", {})
	if dmg_sp is Dictionary and dmg_sp.has("flat"):
		return "真实"
	var dmg = skill.get("damage", {})
	var dt := int((dmg as Dictionary).get("type", 0)) if dmg is Dictionary else 0
	if dt not in [1, 2, 5, 6] and not (dmg_sp is Dictionary and not dmg_sp.is_empty()):
		return ""
	var mode := XDamage.item_mode(skill, true)
	match mode:
		"magical":
			return "魔法"
		"mixed":
			return "物理/魔法"
		_:
			return "物理"


## 元素短字（物理／无属性不重复写，其余按实机映射后的元素名，多元素用 "/" 连接）
static func element_text(actor, skill: Dictionary) -> String:
	var ids: Array = []
	if actor is XBattler:
		ids = XDamage.action_elements(skill, actor)
	else:
		var dmg = skill.get("damage", {})
		var eid := int((dmg as Dictionary).get("elementId", 0)) if dmg is Dictionary else 0
		if eid > 0:
			ids.append(eid)
		var multi: Array = skill.get("yep", {}).get("multipleElements", [])
		for e in multi:
			if int(e) > 0 and not ids.has(int(e)):
				ids.append(int(e))
	var names: Array = []
	for e in ids:
		var ei := int(e)
		if ei <= 1:
			continue  # 0=无属性、1=物理（已写在伤害类型里，不重复）
		var n := XTianqiElements.element_name(ei)
		if n != "" and n != "无属性" and not names.has(n):
			names.append(n)
	if names.size() >= 6:
		return "全元素"
	return "/".join(names)


## 合成标签「类别 · 范围 · 伤害 · 元素」结构化结果（供技能页、详情卡、图鉴、战斗面板共用）。
## 非主动或未归类返回空字典。
static func tag_parts(actor, skill: Dictionary) -> Dictionary:
	if skill.is_empty() or not skill.has("stypeId"):
		return {}
	var sid := int(skill.get("id", 0))
	var k := category_of(actor, sid)
	if k == "":
		return {}
	var cname := display_name(k)
	var sc := scope_text(skill, actor)
	var parts := [cname]
	if sc != "":
		parts.append(sc)
	var dmg_t := ""
	var elem_t := ""
	if shows_damage_tags(k):
		dmg_t = damage_type_text(skill)
		if dmg_t != "":
			parts.append(dmg_t)
			if dmg_t != "真实":
				elem_t = element_text(actor, skill)
				if elem_t != "":
					parts.append(elem_t)
	return {
		"key": k,
		"name": cname,
		"color": color(k),
		"badge": badge(k),
		"tip": tip(k),
		"scope": sc,
		"damage_type": dmg_t,
		"element": elem_t,
		"parts": parts,
		"line": " · ".join(parts),
	}


## 13 级「余势」等玩家可见说明统一从这里拼类别名，不在别处硬写「常规招／凡技／普攻」
static func carry_label() -> String:
	var f := display_name("fanji")
	var b := display_name("basic")
	return "%s或%s" % [f, b] if f != "" and b != "" else "凡技或普攻"


## 符文之语「常规／爆发技能」「大招」在启封下的统一显示名（从数据表读）
static func runeword_kind_name(stat_kind: String) -> String:
	match stat_kind:
		"normal":
			return "%s／%s" % [display_name("fanji"), display_name("xuanji")]
		"ult":
			return display_name("tianji")
		"basic":
			return display_name("basic")
		_:
			return ""


static var _re_drop_meta: RegEx
static var _re_crit_yes: RegEx
static var _re_crit_no: RegEx
static var _re_cost_head: RegEx
static var _re_cd_head: RegEx
static var _re_prep_head: RegEx
static var _re_zero_cost: RegEx
static var _re_mp_num: RegEx
static var _re_tp_num: RegEx
static var _re_hp_num: RegEx


static func _init_meta_re() -> void:
	if _re_drop_meta != null:
		return
	_re_drop_meta = RegEx.create_from_string("^(?:伤害属性|攻击属性|触发攻击属性|伤害类型|目标|对象|命中类型|命中)[：:]")
	_re_crit_yes = RegEx.create_from_string("^(?:能否暴击|暴击)[：:]\\s*(?:可|是|能)$")
	_re_crit_no = RegEx.create_from_string("^(?:能否暴击|暴击)[：:]\\s*(?:不可|否|不能)$")
	_re_cost_head = RegEx.create_from_string("^(?:(?:基础)?(?:MP|TP|HP|魔法|怒气|能量|生命))?消耗[：:]\\s*(.+)$")
	_re_cd_head = RegEx.create_from_string("^(?:冷却时间|冷却)[：:]\\s*(.+)$")
	_re_prep_head = RegEx.create_from_string("^准备时间[：:]\\s*(.+)$")
	_re_zero_cost = RegEx.create_from_string("^(?:0(?:MP|TP|HP|%)|无)$")
	_re_mp_num = RegEx.create_from_string("(?i)(?:MP|魔法)")
	_re_tp_num = RegEx.create_from_string("(?i)(?:TP|怒气|能量)")
	_re_hp_num = RegEx.create_from_string("(?i)(?:HP|生命)")


## T893 第 5 条：启封主动技能说明卡基本信息精简。
## - 删「伤害属性、目标、命中」三行与「暴击 可」；不能暴击改写「不暴击」；
## - 魔耗、怒气、生命、物品消耗与冷却／准备合成一行，同项只写一次。
static func compress_skill_meta(meta: Array, obj: Dictionary, actor = null) -> Array:
	if not on() or obj.is_empty() or tag_parts(actor, obj).is_empty():
		return meta
	_init_meta_re()
	var kept := []
	var cost_parts := []
	var cd_parts := []
	var has_mp := false
	var has_tp := false
	var has_hp := false
	var cost_at := 999999
	var has_no_crit := false
	for m in meta:
		var t := str(m.get("text", "")).strip_edges()
		if t == "":
			continue
		if _re_drop_meta.search(t) != null or _re_crit_yes.search(t) != null:
			continue
		if _re_crit_no.search(t) != null:
			if not has_no_crit:
				has_no_crit = true
				kept.append({"text": "不暴击", "rank": 3, "at": int(m.get("at", 0))})
			continue
		var cm := _re_cost_head.search(t)
		if cm != null:
			cost_at = mini(cost_at, int(m.get("at", 0)))
			var raw_head := t.split("：")[0].split(":")[0]
			var val := cm.get_string(1).strip_edges()
			for seg in RegEx.create_from_string("[；;／/、·]+").sub(val, "\u0001", true).split("\u0001", false):
				var p := str(seg).strip_edges()
				if p == "" or _re_zero_cost.search(p) != null:
					continue
				if p.is_valid_int():
					if raw_head.contains("MP") or raw_head.contains("魔法"):
						p = p + "MP"
					elif raw_head.contains("TP") or raw_head.contains("怒气") or raw_head.contains("能量"):
						p = p + "TP"
					elif raw_head.contains("HP") or raw_head.contains("生命"):
						p = p + "HP"
				var is_mp := _re_mp_num.search(p) != null
				var is_tp := _re_tp_num.search(p) != null
				var is_hp := _re_hp_num.search(p) != null
				if is_mp:
					if has_mp:
						continue
					has_mp = true
				elif is_tp:
					if has_tp:
						continue
					has_tp = true
				elif is_hp:
					if has_hp:
						continue
					has_hp = true
				if not cost_parts.has(p):
					cost_parts.append(p)
			continue
		var cdm := _re_cd_head.search(t)
		if cdm != null:
			cost_at = mini(cost_at, int(m.get("at", 0)))
			var cv := cdm.get_string(1).strip_edges()
			if cv != "" and cv != "无" and cv != "0" and cv != "0回合":
				var label := cv if cv.begins_with("冷却") or cv.begins_with("每场") else "冷却 " + cv
				if not cd_parts.has(label):
					cd_parts.append(label)
			continue
		var prm := _re_prep_head.search(t)
		if prm != null:
			cost_at = mini(cost_at, int(m.get("at", 0)))
			var pv := prm.get_string(1).strip_edges()
			if pv != "" and pv != "无" and pv != "0" and pv != "0回合":
				var label := pv if pv.begins_with("准备") else "准备 " + pv
				if not cd_parts.has(label):
					cd_parts.append(label)
			continue
		kept.append(m)
	# 合成唯一一行：优先写「消耗：魔耗 · 怒气 · 冷却」，无资源消耗时直接写「冷却：N回合」
	var merged := ""
	if not cost_parts.is_empty():
		var all := cost_parts.duplicate()
		all.append_array(cd_parts)
		merged = "消耗：" + " · ".join(PackedStringArray(all))
	elif not cd_parts.is_empty():
		if cd_parts.size() == 1 and str(cd_parts[0]).begins_with("冷却 "):
			merged = "冷却：" + str(cd_parts[0]).substr(3)
		else:
			merged = " · ".join(PackedStringArray(cd_parts))
	if merged != "":
		kept.insert(0, {"text": merged, "rank": 0, "at": cost_at, "full_row": true})
	return kept


## 在 CanvasItem 上矢量绘制七类角标（与 04_验证/T893_技能类别/角标小样.png 逐形一致，缩放不糊、色弱靠形可辨）
static func draw_badge(ci: CanvasItem, raw: String, center: Vector2, radius: float, alpha := 1.0, tint := Color(0, 0, 0, 0)) -> void:
	if ci == null or radius <= 1.0 or alpha <= 0.0:
		return
	var k := key_of(raw)
	if k == "":
		return
	var col := tint if tint.a > 0.0 else color(k)
	col = Color(col.r, col.g, col.b, col.a * alpha)
	var fill := Color(col.r, col.g, col.b, 0.16 * alpha)
	var lw := maxf(1.3, radius * 0.21)
	var shp := badge(k)
	match shp:
		"ring_dot":
			ci.draw_arc(center, radius * 0.78, 0.0, TAU, 24, col, lw, true)
			ci.draw_circle(center, maxf(1.4, radius * 0.24), col)
		"diamond":
			var r := radius * 0.90
			var pts := PackedVector2Array([
				center + Vector2(0, -r), center + Vector2(r, 0),
				center + Vector2(0, r), center + Vector2(-r, 0),
			])
			ci.draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			ci.draw_polyline(pts, col, lw, true)
		"double_diamond":
			var r1 := radius * 0.94
			var p1 := PackedVector2Array([
				center + Vector2(0, -r1), center + Vector2(r1, 0),
				center + Vector2(0, r1), center + Vector2(-r1, 0),
			])
			ci.draw_colored_polygon(p1, fill)
			p1.append(p1[0])
			ci.draw_polyline(p1, col, lw, true)
			var r2 := radius * 0.44
			var p2 := PackedVector2Array([
				center + Vector2(0, -r2), center + Vector2(r2, 0),
				center + Vector2(0, r2), center + Vector2(-r2, 0),
			])
			ci.draw_colored_polygon(p2, col)
		"star4":
			if radius >= 9.0:
				var d := radius * 0.42
				var sub_c := Color(col.r, col.g, col.b, col.a * 0.65)
				var sub_w := maxf(1.0, radius * 0.11)
				ci.draw_line(center + Vector2(-d, -d), center + Vector2(d, d), sub_c, sub_w, true)
				ci.draw_line(center + Vector2(d, -d), center + Vector2(-d, d), sub_c, sub_w, true)
			var outer := radius * 1.04
			var inner := radius * (0.34 if radius < 9.0 else 0.30)
			var star := PackedVector2Array()
			for i in 8:
				var ang := float(i) * PI / 4.0 - PI / 2.0
				var rad := outer if (i % 2) == 0 else inner
				star.append(center + Vector2(cos(ang) * rad, sin(ang) * rad))
			ci.draw_colored_polygon(star, col)
		"cross":
			var arm := radius * 0.84
			var thick := radius * 0.34
			ci.draw_rect(Rect2(center.x - thick, center.y - arm, thick * 2.0, arm * 2.0), col)
			ci.draw_rect(Rect2(center.x - arm, center.y - thick, arm * 2.0, thick * 2.0), col)
		"wings":
			var w1 := PackedVector2Array([
				center + Vector2(-radius * 0.88, radius * 0.10),
				center + Vector2(0.0, -radius * 0.62),
				center + Vector2(radius * 0.88, radius * 0.10),
			])
			ci.draw_polyline(w1, col, maxf(1.5, radius * 0.24), true)
			var w2 := PackedVector2Array([
				center + Vector2(-radius * 0.56, radius * 0.62),
				center + Vector2(0.0, radius * 0.08),
				center + Vector2(radius * 0.56, radius * 0.62),
			])
			ci.draw_polyline(w2, col, maxf(1.2, radius * 0.18), true)
			ci.draw_circle(center + Vector2(0.0, -radius * 0.90), maxf(1.4, radius * 0.22), col)
		"hexagon":
			var r := radius * 0.88
			var hex := PackedVector2Array()
			for i in 6:
				var ang := float(i) * PI / 3.0 - PI / 2.0
				hex.append(center + Vector2(cos(ang) * r, sin(ang) * r))
			ci.draw_colored_polygon(hex, fill)
			hex.append(hex[0])
			ci.draw_polyline(hex, col, lw, true)
