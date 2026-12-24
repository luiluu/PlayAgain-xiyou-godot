class_name XTianqiSkillCategory
extends RefCounted
## 【小A·天启篇·T893／T897·未经审查】技能两轴分类系统（D512／D516）。
## 两根轴：
##   - 档次（tier）：普攻（basic）、凡技（fanji）、玄技（xuanji）、天技（tianji）；每个主动招都有档次。
##   - 用途（role）：伤害（damage）、治疗（heal）、复活（revive）、辅助（support）。
## 唯一数据源：tianqi_data/skill_categories.json。代码内部 type 键（skill_groups.json／skill_peak.json）不改，
## 显示名、淡雅配色、角标形状、点击说明、非伤害招档次表与表外主动招双轴归类全从这一处读。
## - 只在启封档（XTianqi.active）且 ENABLED 开着时生效；西游档零改动。
## - 表外主动招（角色缺漏 30、装备主动 58、通用书主动 196）只供显示、筛选、图鉴与战斗判类，不进 skill_groups.json，不进词条池。

const PATH := "res://modes/xiyou/tianqi_data/skill_categories.json"

## 回退总开关：false＝所有界面与标签回退原样
static var ENABLED := true
## T893 第四步回退开关：false＝回退到旧分节（技能等级／基本信息／伤害／效果）画法
static var PANEL_V2 := true


static func panel_v2_on(s = null) -> bool:
	return PANEL_V2 and on(s)

static var _loaded := false
static var _data := {}
static var _tier_order: Array = []   # ["basic", "fanji", "xuanji", "tianji"]
static var _role_order: Array = []   # ["damage", "heal", "revive", "support"]
static var _tiers := {}              # tier key -> {name, color, badge, tip, col: Color}
static var _roles := {}              # role key -> {name, color, badge, tip, col: Color}
static var _cats := {}               # 合并 _tiers + _roles（供统一查 name/color/badge/tip）
static var _tier_imap := {}          # 内部 type 键 -> tier key（仅普攻／伤害招）
static var _role_imap := {}          # 内部 type 键 -> role key（全内部 type 键）
static var _non_dmg_tiers := {}      # int skill_id -> tier key（skill_groups 非伤害招档次表）
static var _extra_tier := {}         # int skill_id -> tier key（表外主动招档次）
static var _extra_role := {}         # int skill_id -> role key（表外主动招用途）
static var _group_by_id := {}        # int skill_id -> 内部 type 键（无 actor 场景图鉴兜底）
static var _sub_ids := {}            # int skill_id -> true（skill_groups.json 的追加／派生 sub 号）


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
	_tier_order = Array(d.get("tier_order", []))
	_role_order = Array(d.get("role_order", []))
	var raw_tiers: Dictionary = d.get("tiers", {})
	for k in raw_tiers:
		var row: Dictionary = (raw_tiers[k] as Dictionary).duplicate()
		row["col"] = Color(str(row.get("color", "#c8c4bc")))
		_tiers[str(k)] = row
		_cats[str(k)] = row
	var raw_roles: Dictionary = d.get("roles", {})
	for k in raw_roles:
		var row: Dictionary = (raw_roles[k] as Dictionary).duplicate()
		row["col"] = Color(str(row.get("color", "#c8c4bc")))
		_roles[str(k)] = row
		_cats[str(k)] = row
	var raw_timap: Dictionary = d.get("internal_tier_map", {})
	for k in raw_timap:
		_tier_imap[str(k)] = str(raw_timap[k])
	var raw_rimap: Dictionary = d.get("internal_role_map", {})
	for k in raw_rimap:
		_role_imap[str(k)] = str(raw_rimap[k])
	var raw_ndt: Dictionary = d.get("non_damage_tiers", {})
	for sid in raw_ndt:
		if str(sid).is_valid_int():
			_non_dmg_tiers[int(sid)] = str(raw_ndt[sid])
	var ex: Dictionary = d.get("extra_skills", {})
	for bucket in ["actor_missing", "gear_active", "general_books"]:
		var m = ex.get(bucket, {})
		if m is Dictionary:
			for sid in m:
				if not str(sid).is_valid_int():
					continue
				var entry = m[sid]
				if entry is Dictionary:
					_extra_tier[int(sid)] = str(entry.get("tier", ""))
					_extra_role[int(sid)] = str(entry.get("role", ""))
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
	_tier_order = []
	_role_order = []
	_tiers = {}
	_roles = {}
	_cats = {}
	_tier_imap = {}
	_role_imap = {}
	_non_dmg_tiers = {}
	_extra_tier = {}
	_extra_role = {}
	_group_by_id = {}
	_sub_ids = {}


## 四档固定展示顺序：["basic", "fanji", "xuanji", "tianji"]
static func tier_order() -> Array:
	_ensure()
	return _tier_order.duplicate()


## 四用途固定展示顺序：["damage", "heal", "revive", "support"]
static func role_order() -> Array:
	_ensure()
	return _role_order.duplicate()


## 兼容旧 UI 入口：返回四档顺序（新代码请用 tier_order / role_order）
static func order() -> Array:
	return tier_order()


## 内部 type 键（仅普攻／伤害招）或档次键本身 → 规范档次键（basic/fanji/xuanji/tianji）
static func tier_key_of(raw: String) -> String:
	_ensure()
	if _tiers.has(raw):
		return raw
	return str(_tier_imap.get(raw, ""))


## 内部 type 键或用途键本身 → 规范用途键（damage/heal/revive/support）
static func role_key_of(raw: String) -> String:
	_ensure()
	if _roles.has(raw):
		return raw
	return str(_role_imap.get(raw, ""))


## 通用键解析：先认档次键／用途键本身，再认内部 type 键（伤害招返回档次键，非伤害招返回用途键）
static func key_of(raw: String) -> String:
	_ensure()
	if _cats.has(raw):
		return raw
	if _tier_imap.has(raw):
		return str(_tier_imap[raw])
	return str(_role_imap.get(raw, ""))


static func tier_meta(raw: String) -> Dictionary:
	_ensure()
	var k := tier_key_of(raw)
	return (_tiers.get(k, {}) as Dictionary)


static func role_meta(raw: String) -> Dictionary:
	_ensure()
	var k := role_key_of(raw)
	return (_roles.get(k, {}) as Dictionary)


static func meta(raw: String) -> Dictionary:
	_ensure()
	var k := key_of(raw)
	return (_cats.get(k, {}) as Dictionary)


static func tier_name(raw: String) -> String:
	return str(tier_meta(raw).get("name", ""))


static func role_name(raw: String) -> String:
	return str(role_meta(raw).get("name", ""))


## 从唯一数据表取显示名（支持传档次键、用途键或内部 type 键）
static func display_name(raw: String) -> String:
	return str(meta(raw).get("name", ""))


static func color(raw: String) -> Color:
	var m := meta(raw)
	return m.get("col", Color("#c8c4bc")) if m.has("col") else Color("#c8c4bc")


static func badge(raw: String) -> String:
	return str(meta(raw).get("badge", ""))


static func tip(raw: String) -> String:
	return str(meta(raw).get("tip", ""))


static func _tier_from_internal(t: String, skill_id: int) -> String:
	if t == "":
		return ""
	if _tier_imap.has(t):
		return str(_tier_imap[t])
	if _non_dmg_tiers.has(skill_id):
		return str(_non_dmg_tiers[skill_id])
	return ""


## 取档次：返回 basic / fanji / xuanji / tianji，被动或非主动招返回 ""。
## 优先级：1. skill_groups.json（按人按号读 XTianqiSkillLevel.type_of；伤害招直映，非伤害招查 non_damage_tiers）
##         2. 普攻共用号（skill 1 及 attack_shared）
##         3. 表外主动招补录（extra_skills：角色缺漏／装备主动／通用书）
##         4. 有 actor 但跨角色借招时按全表兜底
static func tier_of(actor, skill_id: int) -> String:
	_ensure()
	if skill_id <= 0:
		return ""
	if actor is XActor:
		var t := XTianqiSkillLevel.type_of(actor, skill_id)
		var tk := _tier_from_internal(t, skill_id)
		if tk != "":
			return tk
	else:
		_ensure_group_index()
		if _group_by_id.has(skill_id):
			var tk2 := _tier_from_internal(str(_group_by_id[skill_id]), skill_id)
			if tk2 != "":
				return tk2
	if skill_id == XTianqiSkillLevel.ATTACK:
		return "basic"
	XTianqiSkillLevel._load()
	if XTianqiSkillLevel._attack.has(skill_id):
		return "basic"
	if _extra_tier.has(skill_id):
		return str(_extra_tier[skill_id])
	if actor is XActor:
		_ensure_group_index()
		if _group_by_id.has(skill_id):
			var tk3 := _tier_from_internal(str(_group_by_id[skill_id]), skill_id)
			if tk3 != "":
				return tk3
	return ""


## 取用途：返回 damage / heal / revive / support，被动或非主动招返回 ""。
static func role_of(actor, skill_id: int) -> String:
	_ensure()
	if skill_id <= 0:
		return ""
	if actor is XActor:
		var t := XTianqiSkillLevel.type_of(actor, skill_id)
		if t != "":
			var rk := str(_role_imap.get(t, ""))
			if rk != "":
				return rk
	else:
		_ensure_group_index()
		if _group_by_id.has(skill_id):
			var rk2 := str(_role_imap.get(str(_group_by_id[skill_id]), ""))
			if rk2 != "":
				return rk2
	if skill_id == XTianqiSkillLevel.ATTACK:
		return "damage"
	XTianqiSkillLevel._load()
	if XTianqiSkillLevel._attack.has(skill_id):
		return "damage"
	if _extra_role.has(skill_id):
		return str(_extra_role[skill_id])
	if actor is XActor:
		_ensure_group_index()
		if _group_by_id.has(skill_id):
			var rk3 := str(_role_imap.get(str(_group_by_id[skill_id]), ""))
			if rk3 != "":
				return rk3
	return ""


static func _internal_type_of_actor_id(actor_id: int, skill_id: int) -> String:
	if actor_id <= 0 or skill_id <= 0:
		return ""
	XTianqiSkillLevel._load()
	var idx: Dictionary = XTianqiSkillLevel._index.get(actor_id, {})
	if not idx.has(skill_id):
		return ""
	var r := int(idx[skill_id][0])
	if r == XTianqiSkillLevel.ATTACK:
		return "普攻"
	var g: Dictionary = XTianqiSkillLevel._groups.get(actor_id, {}).get(r, {})
	return str(g.get("types", {}).get(str(skill_id), g.get("type", "")))


## 图鉴等仅有 actor_id 没有 XActor 实例时的取档次入口（可精确区分觉醒前后／分路）
static func tier_of_actor_id(actor_id: int, skill_id: int) -> String:
	_ensure()
	if skill_id <= 0:
		return ""
	var t := _internal_type_of_actor_id(actor_id, skill_id)
	var tk := _tier_from_internal(t, skill_id)
	if tk != "":
		return tk
	return tier_of(null, skill_id)


## 图鉴等仅有 actor_id 没有 XActor 实例时的取用途入口（可精确区分觉醒前后／分路）
static func role_of_actor_id(actor_id: int, skill_id: int) -> String:
	_ensure()
	if skill_id <= 0:
		return ""
	var t := _internal_type_of_actor_id(actor_id, skill_id)
	if t != "":
		var rk := str(_role_imap.get(t, ""))
		if rk != "":
			return rk
	return role_of(null, skill_id)


## 兼容旧 UI 入口：返回档次（新代码请分别调 tier_of / role_of）
static func category_of(actor, skill_id: int) -> String:
	return tier_of(actor, skill_id)


## 兼容旧 UI 入口：返回档次（新代码请分别调 tier_of_actor_id / role_of_actor_id）
static func category_of_actor_id(actor_id: int, skill_id: int) -> String:
	return tier_of_actor_id(actor_id, skill_id)


# ---- T893 筛选接口（按档次筛、按用途筛，各返回这一页实际有的项） ----

static func _entry_skill_id(entry) -> int:
	if entry is int:
		return int(entry)
	if entry is Dictionary:
		return int(entry.get("id", 0))
	return 0


static func _resolve_tier(actor_or_id, sid: int) -> String:
	if actor_or_id is int:
		return tier_of_actor_id(int(actor_or_id), sid)
	return tier_of(actor_or_id, sid)


static func _resolve_role(actor_or_id, sid: int) -> String:
	if actor_or_id is int:
		return role_of_actor_id(int(actor_or_id), sid)
	return role_of(actor_or_id, sid)


## 这一页实际有的档次项（按 tier_order 排好）：[{key, name, color, badge, count}]
## actor_or_id 支持 XActor / int(actor_id) / null；skills 元素支持技能 Dictionary 或 int 技能号
static func available_tiers(actor_or_id, skills: Array) -> Array:
	_ensure()
	var counts := {}
	for entry in skills:
		var sid := _entry_skill_id(entry)
		var tk := _resolve_tier(actor_or_id, sid)
		if tk != "":
			counts[tk] = int(counts.get(tk, 0)) + 1
	var out := []
	for k in _tier_order:
		if counts.has(k):
			out.append({"key": k, "name": tier_name(k), "color": color(k), "badge": badge(k), "count": int(counts[k])})
	return out


## 这一页实际有的用途项（按 role_order 排好）：[{key, name, color, badge, count}]
static func available_roles(actor_or_id, skills: Array) -> Array:
	_ensure()
	var counts := {}
	for entry in skills:
		var sid := _entry_skill_id(entry)
		var rk := _resolve_role(actor_or_id, sid)
		if rk != "":
			counts[rk] = int(counts.get(rk, 0)) + 1
	var out := []
	for k in _role_order:
		if counts.has(k):
			out.append({"key": k, "name": role_name(k), "color": color(k), "badge": badge(k), "count": int(counts[k])})
	return out


## 按档次筛这一页技能；tier_key 为空则返回原列表副本
static func filter_by_tier(actor_or_id, skills: Array, tier_key: String) -> Array:
	if tier_key == "":
		return skills.duplicate()
	var out := []
	for entry in skills:
		if _resolve_tier(actor_or_id, _entry_skill_id(entry)) == tier_key:
			out.append(entry)
	return out


## 按用途筛这一页技能；role_key 为空则返回原列表副本
static func filter_by_role(actor_or_id, skills: Array, role_key: String) -> Array:
	if role_key == "":
		return skills.duplicate()
	var out := []
	for entry in skills:
		if _resolve_role(actor_or_id, _entry_skill_id(entry)) == role_key:
			out.append(entry)
	return out


## 双轴组合筛选（任一轴为空则不限该轴）
static func filter_skills(actor_or_id, skills: Array, tier_key := "", role_key := "") -> Array:
	if tier_key == "" and role_key == "":
		return skills.duplicate()
	var out := []
	for entry in skills:
		var sid := _entry_skill_id(entry)
		if tier_key != "" and _resolve_tier(actor_or_id, sid) != tier_key:
			continue
		if role_key != "" and _resolve_role(actor_or_id, sid) != role_key:
			continue
		out.append(entry)
	return out


## 技能用途是否为伤害类（决定合成标签要不要写「伤害类型 · 元素」，以及是否省略用途名）
static func shows_damage_tags(role_key: String) -> bool:
	return role_key == "damage"


const _SEQ_ALL_ENEMIES := ["ENEMIES", "EXISTING ENEMIES", "ALIVE ENEMIES", "TROOP", "TROOPS", "ENEMIES ALL", "ALL ENEMIES", "OPPONENT", "OPPONENTS", "RIVALS", "FOES"]
const _SEQ_ALL_ALLIES := ["ACTORS", "EXISTING ACTORS", "ALIVE ACTORS", "ACTORS ALL", "ALL ACTORS", "PARTY", "FRIEND", "FRIENDS", "ALLIES"]
const _SEQ_SELF := ["SUBJECT", "USER"]


## 实际战斗打到谁（结合异化投影、云裳云丝展幅与 yepSeq 顶层 action effect 目标参数）
static func actual_scope(skill: Dictionary, actor = null) -> int:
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
				return 2
	var sc := int(sk.get("scope", 0))
	var seq = sk.get("yepSeq")
	if seq is Dictionary:
		var has_default := false
		var has_all_enemy := false
		var has_all_ally := false
		var has_self := false
		for ph in ["whole", "target"]:
			var cmds = seq.get(ph)
			if not (cmds is Array):
				continue
			var depth := 0
			for c in cmds:
				if not (c is Array) or c.is_empty():
					continue
				var nm := str(c[0]).strip_edges().to_lower()
				if nm.begins_with("if "):
					depth += 1
					continue
				if nm == "end":
					depth = maxi(0, depth - 1)
					continue
				if depth > 0 or nm != "action effect":
					continue
				var args: Array = c[1] if c.size() > 1 and c[1] is Array else []
				if args.is_empty():
					has_default = true
				else:
					var tgt := str(args[0]).strip_edges().to_upper()
					if tgt == "" or tgt in ["TARGET", "TARGETS", "FIRST"]:
						has_default = true
					elif tgt in _SEQ_ALL_ENEMIES:
						has_all_enemy = true
					elif tgt in _SEQ_ALL_ALLIES:
						has_all_ally = true
					elif tgt in _SEQ_SELF:
						has_self = true
					else:
						has_default = true
		if not has_default:
			if has_all_enemy and not has_all_ally:
				return 2
			if has_all_ally and not has_all_enemy:
				return 8
			if has_self and not has_all_enemy and not has_all_ally:
				return 11
	return sc


## 范围短字（只写范围，不重复段数；与实际战斗打到谁一致）
static func scope_text(skill: Dictionary, actor = null) -> String:
	var sc := actual_scope(skill, actor)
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


## 合成标签结构化结果（供技能页、详情卡、图鉴、战斗面板共用）。
## - 伤害招（不写用途）：「档次 · 范围 · 伤害类型 · 元素」，如「玄技 · 全体 · 魔法 · 自然」
## - 治疗／复活／辅助招：「档次 · 用途 · 范围」，如「玄技 · 治疗 · 全体队友」
## 非主动或未归类返回空字典。
static func tag_parts(actor, skill: Dictionary) -> Dictionary:
	if skill.is_empty() or not skill.has("stypeId"):
		return {}
	var sid := int(skill.get("id", 0))
	var tier := tier_of(actor, sid)
	var role := role_of(actor, sid)
	if tier == "" or role == "":
		return {}
	var tname := tier_name(tier)
	var rname := role_name(role)
	var sc := scope_text(skill, actor)
	var parts := [tname]
	var dmg_t := ""
	var elem_t := ""
	if shows_damage_tags(role):
		if sc != "":
			parts.append(sc)
		dmg_t = damage_type_text(skill)
		if dmg_t != "":
			parts.append(dmg_t)
			if dmg_t != "真实":
				elem_t = element_text(actor, skill)
				if elem_t != "":
					parts.append(elem_t)
	else:
		if rname != "":
			parts.append(rname)
		if sc != "":
			parts.append(sc)
	var t_tip := tip(tier)
	var r_tip := tip(role)
	var combined_tip := t_tip if shows_damage_tags(role) else (t_tip + "\n" + r_tip if t_tip != "" and r_tip != "" else (t_tip if t_tip != "" else r_tip))
	return {
		"key": tier,
		"name": tname,
		"tier": tier,
		"tier_name": tname,
		"role": role,
		"role_name": rname,
		"color": color(tier),
		"role_color": color(role),
		"badge": badge(tier),
		"role_badge": badge(role),
		"tip": combined_tip,
		"tier_tip": t_tip,
		"role_tip": r_tip,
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
	# 合成唯一一行：优先写「消耗：魔耗　怒气　冷却」，无资源消耗时直接写「冷却：N 回合」
	var sep := "　" if panel_v2_on() else " · "
	var merged := ""
	if not cost_parts.is_empty():
		var all := cost_parts.duplicate()
		all.append_array(cd_parts)
		if panel_v2_on():
			all = all.map(func(x): return _fmt_cost_part(str(x)))
		merged = "消耗：" + sep.join(PackedStringArray(all))
	elif not cd_parts.is_empty():
		if cd_parts.size() == 1 and str(cd_parts[0]).begins_with("冷却 "):
			var cv := str(cd_parts[0]).substr(3)
			merged = "冷却：" + (_fmt_cost_part(cv) if panel_v2_on() else cv)
		else:
			var cl := cd_parts.map(func(x): return _fmt_cost_part(str(x))) if panel_v2_on() else cd_parts
			merged = sep.join(PackedStringArray(cl))
	if merged != "":
		kept.insert(0, {"text": merged, "rank": 0, "at": cost_at, "full_row": true})
	return kept


static var _panel_re := {}


static func _prx(p: String) -> RegEx:
	if not _panel_re.has(p):
		_panel_re[p] = RegEx.create_from_string(p)
	return _panel_re[p]


## 消耗／冷却短项排版：数字与单位间留半角空格（100TP → 100 TP、最大魔法10% → 最大魔法 10%、3回合 → 3 回合）
static func _fmt_cost_part(s: String) -> String:
	var t := s.strip_edges()
	t = _prx("(\\d+(?:\\.\\d+)?)(MP|TP|HP)\\b").sub(t, "$1 $2", true)
	t = _prx("(最大魔法|最大生命|魔法上限|生命上限|冷却|准备)\\s*(\\d)").sub(t, "$1 $2", true)
	t = _prx("(\\d)\\s*(回合|层|点|次)").sub(t, "$1 $2", true)
	return t


## 伤害／治疗公式清洗：去标签已写过的范围／元素／按防结算废话，属性名统一简称，乘号加号规范留空
static func clean_formula_text(raw: String, cat_tag := {}) -> String:
	var t := raw.strip_edges()
	t = _prx("^(?:基础)?(?:伤害|治疗|回复|复活)(?:公式)?[：:]\\s*").sub(t, "")
	# 去掉标签行已有的目标范围重复词
	if not cat_tag.is_empty():
		t = _prx("^(?:对)?(?:每个敌人|敌方全体|全体敌人|所有敌人|敌方单体|单个敌人|一名敌人|目标)\\s*").sub(t, "")
		t = _prx("(?<=^每段)\\s*(?:对)?(?:每个敌人|敌方全体|全体敌人|一名敌人)\\s*").sub(t, " ")
		t = _prx("^[对向](?:自身|自己|我方全体|全体队友|队友)\\s*").sub(t, "")
	# 去掉「按物防结算／按魔防减伤」及括号里重复的纯元素标注
	t = _prx("[，,；;]\\s*按[物魔]防(?:结算|减伤)").sub(t, "", true)
	t = _prx("（(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|风|土|水|光|暗|奥术)[，,、]?\\s*(?:按[物魔]防(?:结算|减伤))?）").sub(t, "", true)
	t = _prx("（(?:火焰|寒冰|雷电|自然|神圣|黑暗|风|土|水|光|暗|奥术)[，,]\\s*([^）]+)）").sub(t, "（$1）", true)
	# 属性名统一简称
	t = t.replace("物理攻击", "物攻").replace("魔法攻击", "魔攻").replace("物理防御", "物防").replace("魔法防御", "魔防")
	# 「物攻、魔攻各×4.8」展开为「物攻 ×4.8 ＋ 魔攻 ×4.8」
	var m_each := _prx("([\\x{4e00}-\\x{9fff}]+(?:、[\\x{4e00}-\\x{9fff}]+)+)各\\s*×\\s*(\\d+(?:\\.\\d+)?%?)").search(t)
	if m_each != null:
		var names := m_each.get_string(1).split("、", false)
		var val := m_each.get_string(2)
		var parts := []
		for nm in names:
			parts.append("%s ×%s" % [nm, val])
		t = t.left(m_each.get_start()) + " ＋ ".join(PackedStringArray(parts)) + t.substr(m_each.get_end())
	# 规范乘号与加号留空
	t = _prx("([\\x{4e00}-\\x{9fff}\\)）])\\s*×\\s*(\\d)").sub(t, "$1 ×$2", true)
	t = _prx("\\s*[＋+]\\s*(?=物攻|魔攻|物防|魔防|敏捷|幸运|生命|魔法|最大)").sub(t, " ＋ ", true)
	t = _prx("(最大生命|生命上限|最大魔法|魔法上限)\\s*(\\d+(?:\\.\\d+)?%)").sub(t, "$1 $2", true)
	t = _prx("\\s{2,}").sub(t, " ", true).strip_edges()
	return t


## 判断这一条效果行是否完全与标签行重复或为废话折算行，直接丢弃
static func _is_redundant_effect(t: String, cat_tag: Dictionary) -> bool:
	if t == "":
		return true
	if t.begins_with("折算：") or t.begins_with("折算:") or t.contains("再按上面的") or t.contains("先乘"):
		return true
	if cat_tag.is_empty():
		return false
	# 纯元素／混合属性声明（标签行已经写了）
	if _prx("^[冰火雷风土水光暗神圣黑暗自然奥术物理魔法/、\\s]+(?:混合)?(?:属性|伤害)$").search(t) != null:
		return true
	if _prx("^(?:全体|单体|随机|敌方全体|敌方单体)(?:物理|魔法)?(?:攻击|伤害)$").search(t) != null:
		return true
	return false


## 把一条「效果」文字拆成若干 {label, text} 附加行，细则（状态具体数值或超过 16 字的原文）送进 detail_rows
static func _parse_attach_line(raw: String, detail_rows: Array, cat_tag: Dictionary) -> Array:
	var t := _prx("^效果[：:]\\s*").sub(raw.strip_edges(), "").strip_edges()
	if _is_redundant_effect(t, cat_tag):
		return []
	# 1. 「愤怒（30%的概率使敌人愤怒[，2~4回合]）」型
	var m_pct_desc := _prx("^([^（(：:]{1,12})[（(](\\d+(?:\\.\\d+)?%)的?(?:概率|几率)[^）)]*?(?:(\\d+(?:[~～\\-]\\d+)?)\\s*回合)?[^）)]*[）)]$").search(t)
	if m_pct_desc != null:
		var st_name := m_pct_desc.get_string(1).strip_edges()
		var prob := m_pct_desc.get_string(2)
		var turns := m_pct_desc.get_string(3)
		var line := "%s %s" % [st_name, prob] + ("　%s 回合" % turns if turns != "" else "")
		return [{"label": "附加", "text": line, "_kind": 1}]
	# 2. 「各50%概率附加A（详）、B（详），3回合」型（多状态同一概率）
	var m_multi := _prx("^各?\\s*(\\d+(?:\\.\\d+)?%)\\s*(?:概率|几率)?(?:附加|施加|使目标|使敌人)(.+?)(?:[，,]\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合)?$").search(t)
	if m_multi != null and m_multi.get_string(2).contains("、"):
		var prob := m_multi.get_string(1)
		var body := m_multi.get_string(2).strip_edges()
		var turns := m_multi.get_string(3)
		var items := _split_top_level(body, "、")
		var out := []
		for it in items:
			var part := str(it).strip_edges()
			var mp := _prx("^([^（(]+?)(?:[（(]([^）)]+)[）)])?$").search(part)
			if mp != null:
				var nm := mp.get_string(1).strip_edges()
				var det := mp.get_string(2).strip_edges()
				var tm := turns
				if det != "":
					var mt := _prx("[，,；;]?\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合").search(det)
					if mt != null and tm == "":
						tm = mt.get_string(1)
					detail_rows.append({"text": "%s：%s%s" % [nm, det, ("（%s 回合）" % tm if tm != "" and not det.contains("回合") else "")], "color": XUiSkin.TEXT_2})
				out.append({"label": "附加", "text": "%s　%s%s" % [nm, prob, ("　%s 回合" % tm if tm != "" else "")], "_kind": 1})
		if not out.is_empty():
			return out
	# 3. 「[N%概率]附加/附带 状态名（说明，N回合）」型（单个或并列状态）
	var m_add := _prx("^(?:(\\d+(?:\\.\\d+)?%)\\s*(?:概率|几率)?)?(?:必附|附加|附带|施加)\\s*(.+)$").search(t)
	if m_add != null:
		var prob := m_add.get_string(1)
		var body := m_add.get_string(2).strip_edges()
		var tail_turns := ""
		var m_tail := _prx("[，,；;]\\s*(?:各|持续)?\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合$").search(body)
		if m_tail != null:
			tail_turns = m_tail.get_string(1)
			body = body.left(m_tail.get_start()).strip_edges()
		var items := _split_top_level(body, "、")
		var out := []
		var all_ok := true
		for it in items:
			var part := str(it).strip_edges()
			var mp := _prx("^([^（(，,；;]{1,14})(?:[（(]([^）)]+)[）)])?$").search(part)
			if mp == null:
				all_ok = false
				break
			var nm := mp.get_string(1).strip_edges()
			var det := mp.get_string(2).strip_edges()
			var tm := tail_turns
			var p2 := prob
			if det != "":
				var mt := _prx("(?:各|持续)?\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合").search(det)
				if mt != null and tm == "":
					tm = mt.get_string(1)
				var mpr := _prx("(\\d+(?:\\.\\d+)?%)\\s*(?:概率|几率)").search(det)
				if mpr != null and p2 == "":
					p2 = mpr.get_string(1)
				detail_rows.append({"text": "%s：%s%s" % [nm, det, ("（%s 回合）" % tm if tm != "" and not det.contains("回合") else "")], "color": XUiSkin.TEXT_2})
			var segs := [nm]
			if p2 != "":
				segs.append(p2)
			elif detail_rows.size() > 0 or tm != "":
				segs.append("100%")
			if tm != "":
				segs.append("%s 回合" % tm)
			out.append({"label": "附加", "text": "　".join(PackedStringArray(segs)), "_kind": 0 if (p2 == "" or p2 == "100%") else 1})
		if all_ok and not out.is_empty():
			return out
	# 4. 「放完回复40TP」／「回复 40 TP」等常规短句清理
	var short := t
	short = _prx("^(?:放完|施放后|使用后|命中后)?(?:回复|恢复)\\s*(\\d+(?:\\.\\d+)?)\\s*(TP|MP|HP)").sub(short, "回复 $1 $2")
	short = _fmt_cost_part(short)
	# 超过 16 字的特殊规则：压成 ≤16 字短句，完整细则放完整说明
	if short.length() > 16:
		detail_rows.append({"text": short, "color": XUiSkin.TEXT_2})
		var cut := short
		for sep_c in ["；", "，", "（", "("]:
			var idx := cut.find(sep_c)
			if idx >= 4 and idx <= 16:
				cut = cut.left(idx)
				break
		if cut.length() > 16:
			cut = cut.left(15) + "…"
		short = cut
	return [{"label": "附加", "text": short, "_kind": 2}]


## 按顶层分隔符拆串（忽略括号内的分隔符）
static func _split_top_level(s: String, sep: String) -> Array:
	var out := []
	var buf := ""
	var depth := 0
	for i in s.length():
		var ch := s[i]
		if ch in "（(":
			depth += 1
		elif ch in "）)":
			depth = maxi(0, depth - 1)
		if depth == 0 and ch == sep:
			if buf.strip_edges() != "":
				out.append(buf.strip_edges())
			buf = ""
		else:
			buf += ch
	if buf.strip_edges() != "":
		out.append(buf.strip_edges())
	return out


## T893 第四步核心：把启封技能卡的 buckets 重排为「一项一行两字名目」的 kv_rows＋按需完整说明 detail_sections。
## 不动西游档；只由 XHelpCard.skin_card_data 在 panel_v2_on() 时调用。
static func build_skill_card(card: Dictionary, buckets: Dictionary, obj: Dictionary, actor) -> void:
	if not panel_v2_on() or obj.is_empty() or not obj.has("stypeId"):
		return
	var sid := int(obj.get("id", 0))
	var cat_tag: Dictionary = card.get("category_tag", {})
	var is_active := not cat_tag.is_empty()
	var kv_rows := []
	var detail_rows := []
	# 1. 消耗／冷却／准备／不暴击
	var info_cells: Array = buckets.get("info", [])
	var cost_val := ""
	var cd_val := ""
	var extra_info := []
	for cell in info_cells:
		var k := str(cell[0]).strip_edges()
		var v := str(cell[1]).strip_edges() if cell.size() > 1 else ""
		if k == "消耗" and v != "":
			cost_val = _fmt_cost_part(v)
		elif k in ["冷却", "冷却时间"] and v != "":
			cd_val = _fmt_cost_part(v)
		elif k in ["不暴击", "不可暴击"]:
			extra_info.append("不可暴击")
		elif k != "" and not _prx("^(?:伤害属性|攻击属性|伤害类型|目标|对象|命中类型|命中|暴击|能否暴击)$").search(k):
			extra_info.append(k + (" " + _fmt_cost_part(v) if v != "" else ""))
	if cost_val != "":
		var line := cost_val
		if cd_val != "" and not line.contains("冷却"):
			line += "　冷却 " + cd_val
		kv_rows.append({"label": "消耗", "text": line, "color": XUiSkin.TEXT})
	elif cd_val != "":
		kv_rows.append({"label": "冷却", "text": cd_val, "color": XUiSkin.TEXT})
	# 2. 等级＋熟练（同行）；极限（紧随其后，13 级前灰，13 级金）
	var lv_info := XTianqiSkillText.info(actor, sid) if XTianqiSkillText.on() and actor is XActor else {}
	if not lv_info.is_empty():
		var spans := [["%d / %d" % [int(lv_info.level), int(lv_info.top)], XUiSkin.TEXT]]
		var lv_txt := "%d / %d" % [int(lv_info.level), int(lv_info.top)]
		if int(lv_info.gear) > 0:
			var p1 := "（%d " % int(lv_info.trained)
			var p2 := "+%d" % int(lv_info.gear)
			var p3 := "）"
			spans.append([p1, XUiSkin.TEXT_2])
			spans.append([p2, Color(XTianqiSkillText.ROW_DIM) if int(lv_info.over) > 0 else Color(XTianqiSkillText.ROW_GOLD)])
			spans.append([p3, XUiSkin.TEXT_2])
			lv_txt += p1 + p2 + p3
		if not bool(lv_info.full) and (lv_info.follows as Array).is_empty():
			var u_lbl := "　　熟练 "
			var u_num := "%d / %d" % [int(lv_info.used), int(lv_info.usage_max)]
			spans.append([u_lbl, XUiSkin.TEXT_2])
			spans.append([u_num, XUiSkin.TEXT])
			lv_txt += u_lbl + u_num
		kv_rows.append({"label": "等级", "text": lv_txt, "spans": spans, "color": XUiSkin.TEXT})
		if not (lv_info.follows as Array).is_empty() and (not bool(lv_info.full) or int(lv_info.next_floor) > 0):
			kv_rows.append({"label": "熟练", "text": "随 %s 提升" % "、".join(PackedStringArray(lv_info.follows)), "color": XUiSkin.TEXT_2})
		elif bool(lv_info.full) and int(lv_info.next_floor) > 0:
			var cap_txt := "第 %d 层提升" % int(lv_info.next_floor)
			if int(lv_info.stored) > 0:
				cap_txt += "　已存 %d" % int(lv_info.stored)
			kv_rows.append({"label": "上限", "text": cap_txt, "color": XUiSkin.TEXT_2})
		var eff_txt := XTianqiSkillText.effect(actor, sid)
		if eff_txt != "":
			var live := int(lv_info.level) >= int(lv_info.top)
			var col := Color(XTianqiSkillText.ROW_GOLD) if live else Color(XTianqiSkillText.ROW_DIM)
			kv_rows.append({"label": "极限", "text": eff_txt, "color": col, "label_color": col, "dim": not live})
	# 3. 伤害／治疗／复活（改问用途 role）
	var role_key := str(cat_tag.get("role", ""))
	var formula_label := "治疗" if role_key == "heal" else ("复活" if role_key == "revive" else "伤害")
	for r in buckets.get("formula", []):
		var ft := clean_formula_text(str(r.get("text", "")), cat_tag)
		if ft != "":
			kv_rows.append({"label": formula_label, "text": ft, "color": XUiSkin.TEXT})
	# 4. 条件／附加／治疗／复活（从旧 effect 桶拆出来，彻底消灭「效果」）
	var cond_rows := []
	var attach_rows := []
	var trait_rows := []
	for r in buckets.get("effect", []):
		var raw_t := str(r.get("text", "")).strip_edges()
		if raw_t == "":
			continue
		var is_dim := bool(r.get("dim", false))
		var m_cond := _prx("^(条件|限制|代价|时点|解锁)[：:]\\s*(.+)$").search(raw_t)
		if m_cond != null:
			cond_rows.append({"label": m_cond.get_string(1), "text": m_cond.get_string(2).strip_edges(), "color": XUiSkin.TEXT_2, "dim": is_dim})
			continue
		var m_heal := _prx("^(治疗|回复|复活)[：:]\\s*(.+)$").search(raw_t)
		if m_heal != null:
			var hlbl := "复活" if m_heal.get_string(1) == "复活" else "治疗"
			var ht := clean_formula_text(m_heal.get_string(2), cat_tag)
			if ht != "":
				kv_rows.append({"label": hlbl, "text": ht, "color": XUiSkin.TEXT, "dim": is_dim})
			continue
		var m_trait := _prx("^(特性|心法)[：:]\\s*(.+)$").search(raw_t)
		if m_trait != null:
			trait_rows.append({"label": m_trait.get_string(1), "text": m_trait.get_string(2).strip_edges(), "color": XUiSkin.TEXT, "dim": is_dim})
			continue
		if not is_active:
			var pt := _prx("^效果[：:]\\s*").sub(raw_t, "").strip_edges()
			if pt != "" and not _is_redundant_effect(pt, cat_tag):
				trait_rows.append({"label": "特质", "text": pt, "color": XUiSkin.TEXT, "dim": is_dim})
			continue
		for item in _parse_attach_line(raw_t, detail_rows, cat_tag):
			if is_dim:
				item["dim"] = true
			attach_rows.append(item)
	for ex in extra_info:
		attach_rows.append({"label": "附加", "text": str(ex), "color": XUiSkin.TEXT_2, "_kind": 2})
	# 状态行靠前（必挂 100% 在前、概率状态次之、其它附带规则在后），保持同组内原有顺序
	var sorted_attach := []
	for k_ord in [0, 1, 2]:
		for item in attach_rows:
			if int(item.get("_kind", 2)) == k_ord:
				var clean_item: Dictionary = item.duplicate()
				clean_item.erase("_kind")
				sorted_attach.append(clean_item)
	kv_rows.append_array(cond_rows)
	kv_rows.append_array(sorted_attach)
	kv_rows.append_array(trait_rows)
	# 5. 成长与本场
	for r in buckets.get("growth", []):
		var gt := _prx("^成长[：:]\\s*").sub(str(r.get("text", "")).strip_edges(), "").strip_edges()
		if gt != "":
			kv_rows.append({"label": "成长", "text": gt, "color": XUiSkin.UP})
	for r in buckets.get("now", []):
		var nt := str(r.get("text", "")).strip_edges()
		if nt != "":
			kv_rows.append({"label": "本场", "text": nt, "color": XUiSkin.GOLD_LIGHT})
	# 6. 写回 sections 与 detail_sections（无内容栏目整栏不显示）
	if not kv_rows.is_empty():
		card["sections"] = [{"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "skill_kv", "kv_rows": kv_rows}]
	else:
		card["sections"] = []
	if not detail_rows.is_empty():
		var dsecs: Array = card.get("detail_sections", []).duplicate()
		dsecs.append({"title": "完整说明", "size": XUiSkin.FS_AUX_MAX, "tag": "detail", "rows": detail_rows})
		card["detail_sections"] = dsecs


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
		"blade":
			var r := radius * 0.92
			var pts := PackedVector2Array([
				center + Vector2(0.0, -r),
				center + Vector2(r * 0.42, -r * 0.12),
				center + Vector2(0.0, r * 0.56),
				center + Vector2(-r * 0.42, -r * 0.12),
			])
			ci.draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			ci.draw_polyline(pts, col, lw, true)
			ci.draw_line(center + Vector2(-r * 0.48, r * 0.42), center + Vector2(r * 0.48, r * 0.42), col, lw, true)
			ci.draw_line(center + Vector2(0.0, r * 0.42), center + Vector2(0.0, r * 0.92), col, lw, true)
