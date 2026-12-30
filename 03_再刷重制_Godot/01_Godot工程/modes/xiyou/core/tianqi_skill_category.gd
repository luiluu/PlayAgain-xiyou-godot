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
const TIER_ORDER := ["basic", "fanji", "xuanji", "tianji"]
const ROLE_ORDER := ["damage", "heal", "revive", "support"]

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
static var _extra_sub_ids := {}      # int skill_id -> true（skill_categories.json 的书技追加 sub 号，如 2827／6230／6231）
static var _dual_attack_tiers := {}  # int skill_id -> tier key（兼作替换普攻与书技主动放的招，按书技消耗分档）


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
	for sid in d.get("followup_sub_ids", []):
		if int(sid) > 0:
			_extra_sub_ids[int(sid)] = true
	var raw_dual: Dictionary = d.get("dual_attack_book_tiers", {})
	for sid in raw_dual:
		if str(sid).is_valid_int():
			_dual_attack_tiers[int(sid)] = str(raw_dual[sid])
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


## 是否为追加／追击／派生／支援／合击等副招（用于符文之语避免与 followup 双匹配，含书技追加 2827／6230／6231）
static func is_followup_sub(actor, skill_id: int) -> bool:
	if skill_id <= 0:
		return false
	_ensure()
	if _extra_sub_ids.has(skill_id):
		return true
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
	_extra_sub_ids = {}
	_dual_attack_tiers = {}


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
	# P3-1：兼作替换普攻与书技主动放的招（3897～3900／6170／6181）：
	# 当前角色确实以该招替换普攻时算 basic，当书技主动放或无角色图鉴时按书技消耗分档
	if _dual_attack_tiers.has(skill_id):
		if actor is XActor and (actor.attack_skill_id() == skill_id or XTianqiAttackLine.is_form(actor, skill_id)):
			return "basic"
		return str(_dual_attack_tiers[skill_id])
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


const _SCOPE_TAG := {
	"single": "单体",
	"all": "全体",
	"single_and_all": "单体＋全体",
	"single_splash": "单体＋溅射",
	"self_and_all": "自身＋全体",
	"random_1": "随机",
	"random_2": "随机",
	"random_3": "随机",
	"random_4": "随机",
	"ally": "队友",
	"allies_3": "3 名队友",
	"all_allies": "全体队友",
	"dead_ally": "倒下队友",
	"dead_allies": "全体倒下队友",
	"self": "自身",
}

const _SCOPE_BATTLE := {
	"single": "敌方单体",
	"all": "敌方全体",
	"single_and_all": "敌方单体＋全体",
	"single_splash": "敌方单体＋溅射",
	"self_and_all": "自身＋敌方全体",
	"random_1": "敌方随机 1 名",
	"random_2": "敌方随机 2 名",
	"random_3": "敌方随机 3 名",
	"random_4": "敌方随机 4 名",
	"ally": "我方单体",
	"allies_3": "我方 3 名",
	"all_allies": "我方全体",
	"dead_ally": "我方倒下单体",
	"dead_allies": "我方倒下全体",
	"self": "自身",
}

const _SCOPE_INT_TO_KEY := {
	1: "single", 2: "all", 3: "random_1", 4: "random_2", 5: "random_3", 6: "random_4",
	7: "ally", 8: "all_allies", 9: "dead_ally", 10: "dead_allies", 11: "self",
}


## 实际战斗打到谁的范围键（合并 scope_overrides 实测校准、异化投影、云裳云丝展幅与 yepSeq 顶层 action effect 目标参数）
static func scope_key(skill: Dictionary, actor = null) -> String:
	_ensure()
	var sk := skill
	if actor is XActor:
		var proj := XAlienBattle.project(actor, skill)
		if proj is Dictionary and not proj.is_empty():
			sk = proj
		var sid0 := int(sk.get("id", 0))
		if int(actor.actor_id) == 174 and sid0 in YUNSHANG_SPREAD:
			var g: Array = XYunshang.GATES.get(10276, [1, 0])
			var rk := XAdvance.rank(XState.current, 174) if XState.current != null else 0
			if actor.skill_ids.has(10276) and int(actor.level) >= int(g[0]) and rk >= int(g[1]):
				return "all"
	var sid := int(sk.get("id", 0))
	var ov = _data.get("scope_overrides", {})
	if ov is Dictionary and ov.has(str(sid)):
		return str(ov[str(sid)])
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
		if has_default and has_all_enemy and sc == 1:
			return "single_and_all"
		if not has_default:
			if has_all_enemy and not has_all_ally:
				return "all"
			if has_all_ally and not has_all_enemy:
				return "all_allies"
			if has_self and not has_all_enemy and not has_all_ally:
				return "self"
	return str(_SCOPE_INT_TO_KEY.get(sc, ""))


## 兼容旧整数接口：实际战斗打到谁的数字范围码
static func actual_scope(skill: Dictionary, actor = null) -> int:
	var k := scope_key(skill, actor)
	for num in _SCOPE_INT_TO_KEY:
		if str(_SCOPE_INT_TO_KEY[num]) == k:
			return int(num)
	return int(skill.get("scope", 0))


## 范围短字（只写范围，不重复段数；与实际战斗打到谁一致）
static func scope_text(skill: Dictionary, actor = null) -> String:
	return str(_SCOPE_TAG.get(scope_key(_hitter(skill), actor), ""))


## 自己没有伤害、由公共事件放出另一招的入口（panel_cast）：范围、伤害类型、元素都照放出的那一招写。只管显示，结算照旧
static func _hitter(skill: Dictionary) -> Dictionary:
	var to := int(_ensure().get("panel_cast", {}).get(str(int(skill.get("id", 0))), 0))
	return XDB.rec("Skills", to) if to > 0 and int(skill.get("damage", {}).get("type", 0)) == 0 and skill.has("stypeId") else skill


## 战斗选招面板、底部提示与目标头顶提示共用的范围字（与标签范围 100% 同源一致）
static func battle_target_text(skill: Dictionary, actor = null) -> String:
	return str(_SCOPE_BATTLE.get(scope_key(_hitter(skill), actor), ""))


## 伤害类型短字（D511：只有物理、魔法、真实三种；混合伤害只在实际物魔双抗都参与时写「物理/魔法」，
## 与 XDamage._mixed_weights 对 atk／mat 求偏导的实算严格一致）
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
	var mode := XTianqiResist.type_of(skill)  # 伤害归类（T889）：跟结算、战报读的是同一个；归成混合的再看下面实际吃哪几份
	if mode == "":
		mode = XDamage.item_mode(skill, true)
	match mode:
		"true":
			return "真实"
		"magical":
			return "魔法"
		"mixed":
			# 核对实际公式（角色卡 stats／max_of）：若只有物攻或只有魔攻，_mixed_weights 偏导另一侧为 0，实际只算单抗性
			if dmg_sp is Dictionary and not dmg_sp.is_empty():
				var st: Dictionary = dmg_sp.get("stats", {})
				var mo: Array = dmg_sp.get("max_of", [])
				var has_atk := float(st.get("atk", 0.0)) > 0.0 or mo.has("atk")
				var has_mat := float(st.get("mat", 0.0)) > 0.0 or mo.has("mat")
				if has_atk and not has_mat:
					return "物理"
				if has_mat and not has_atk:
					return "魔法"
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
		dmg_t = damage_type_text(_hitter(skill))
		if dmg_t != "":
			parts.append(dmg_t)
			if dmg_t != "真实":
				elem_t = element_text(actor, _hitter(skill))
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
				cv = _prx("(\\d)\\s*回合").sub(cv, "$1 回合", true)  # 表头写「3回合」、说明写「3 回合」是同一条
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


## 最多两位小数格式化（去尾零：2.00 → "2"，1.058 → "1.06"，0.92 → "0.92"）
static func _fmt_num2(v: float) -> String:
	var r := snappedf(v, 0.01)
	if absf(r - roundf(r)) < 0.0005:
		return str(int(roundf(r)))
	var s := "%.2f" % r
	if s.ends_with("0"):
		s = s.left(s.length() - 1)
	return s


## 中文数字或阿拉伯数字转正整数（用于统一段数为数字）
static func _cn_to_int(s: String) -> int:
	var t := s.strip_edges()
	if t.is_valid_int():
		return int(t)
	var m := {"一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9, "十": 10,
		"十一": 11, "十二": 12, "十三": 13, "十四": 14, "十五": 15, "十六": 16, "十八": 18, "二十": 20}
	return int(m.get(t, 0))


## 项目经理点名 1：倍率统一 ×小数（最多两位），占比（生命上限／最大魔法等）去 × 留百分号
static func _norm_mult_and_ratio(s: String) -> String:
	var t := s
	# 1. 占比去 × 留 %（如「生命上限 ×1%」→「生命上限 1%」、「最大魔法 ×10%」→「最大魔法 10%」、「最大MP×5%」→「最大MP 5%」）
	t = _prx("(自身生命上限|目标生命上限|生命上限|最大生命|魔法上限|最大魔法|最大MP|当前生命|已损失生命|已损生命|生命值|魔法值)\\s*×\\s*(\\d+(?:\\.\\d+)?%)").sub(t, "$1 $2", true)
	# 2. 倍率 ×N% → ×小数（最多两位）
	var re_pct := _prx("×\\s*(\\d+(?:\\.\\d+)?)%")
	var out := ""
	var pos := 0
	for m in re_pct.search_all(t):
		out += t.substr(pos, m.get_start() - pos)
		var v := float(m.get_string(1)) / 100.0
		out += "×" + _fmt_num2(v)
		pos = m.get_end()
	if pos > 0:
		t = out + t.substr(pos)
	# 3. 超过两位小数的 ×小数四舍五入至最多两位（如 ×1.058 → ×1.06）
	var re_dec := _prx("×\\s*(\\d+\\.\\d{3,})")
	var out2 := ""
	var pos2 := 0
	for m2 in re_dec.search_all(t):
		out2 += t.substr(pos2, m2.get_start() - pos2)
		out2 += "×" + _fmt_num2(float(m2.get_string(1)))
		pos2 = m2.get_end()
	if pos2 > 0:
		t = out2 + t.substr(pos2)
	return t


## 资源名统一（规则四）：最大生命、最大魔法、TP；去掉生命上限/魔法上限/最大MP/MP不足/蓝量/点TP
static func _norm_resources(s: String) -> String:
	var t := s
	t = t.replace("最大生命值", "最大生命").replace("生命最大值", "最大生命").replace("生命上限", "最大生命")
	t = t.replace("最大魔法值", "最大魔法").replace("魔法最大值", "最大魔法").replace("魔法上限", "最大魔法").replace("蓝量上限", "最大魔法")
	t = _prx("最大\\s*MP").sub(t, "最大魔法", true)
	t = _prx("MP\\s*不足").sub(t, "魔法不足", true)
	t = t.replace("蓝量", "魔法").replace("耗光", "耗尽")
	t = t.replace("最高提至合计", "最高合计")
	t = _prx("(\\d+(?:\\.\\d+)?)\\s*点\\s*(TP|MP|HP)").sub(t, "$1 $2", true)
	return _stat_first(t.replace("下一次", "下次").replace("几率", "概率"))


## 占比一律属性在前、数在后：「20% 最大魔法」→「最大魔法 20%」。旧说明的原文（原版表、改写表）里两种都有，而等级、极限按「回复20%生命」这种原句认数，
## 原版表又和西游档共用，都不能改原文，只能在拆句时统一。
## 不动：每份刻度（每 10% 最大生命、每少 10% 魔法）、别的词的一部分（魔法伤害、生命储备）、属性后面本来就跟着的数。
static func _stat_first(s: String) -> String:
	const PCT := "(?<![\\d.])(?<!每)(?<!每 )(?<!每少)(?<!每少 )(?<!每损失)(?<!每损失 )(?<!生命)(?<!生命 )(?<!魔法)(?<!魔法 )(\\d+(?:\\.\\d+)?%) ?的? ?"
	const STAT := "((?:最大|当前|已损)?(?:生命|魔法))值?(?!储备|上限|恢复|回复|消耗|伤害|攻|防|抗)"
	var t := _prx("(?<=[\\x{4e00}-\\x{9fff}]) (?=" + PCT + STAT + ")").sub(s, "", true)
	t = _prx(PCT + STAT + "([、与和])((?:最大|当前)?(?:生命|魔法))值?(?= (?!\\d)|，|。|；|、|（|$)").sub(t, "$2$3$4各 $1", true)
	return _prx(PCT + STAT).sub(t, "$2 $1", true)


## 简介和招名一样的不显示；覆写里写了简介的用覆写
static func skill_desc(obj: Dictionary, raw: String) -> String:
	var pov: Dictionary = _ensure().get("panel_overrides", {}).get(str(int(obj.get("id", 0))), {})
	if pov.has("desc"):
		return str(pov.desc)
	var bare := func(x: String) -> String: return _prx("[\\s\\p{P}\\p{S}]+").sub(x, "", true)
	return "" if bare.call(raw) == bare.call(str(obj.get("name", ""))) else raw


## 汉字与数字、±、% 之间补半角空格（规则五；不破坏全角对齐空格　，不拆 ×数字 与 +数字%，只在它们和前面的汉字之间补）
static func _space_cjk_num(s: String) -> String:
	var t := _norm_resources(s)
	t = _prx("(\\d+(?:\\.\\d+)?)(MP|TP|HP)\\b").sub(t, "$1 $2", true)
	t = _prx("([\\x{4e00}-\\x{9fff}])(\\d)").sub(t, "$1 $2", true)
	t = _prx("(\\d%?)([\\x{4e00}-\\x{9fff}])").sub(t, "$1 $2", true)
	t = _prx("([\\x{4e00}-\\x{9fff}])(TP|MP|HP)").sub(t, "$1 $2", true)
	t = _prx("(TP|MP|HP)([\\x{4e00}-\\x{9fff}])").sub(t, "$1 $2", true)
	t = _prx("([\\x{4e00}-\\x{9fff}])(?=[+＋−≥≤×]\\d)").sub(t, "$1 ", true)
	t = _prx("([\\x{4e00}-\\x{9fff}])±\\s*").sub(t, "$1 ±", true)
	t = _prx("([^\\s（(])±\\s*").sub(t, "$1 ±", true)
	t = _prx("±\\s+(\\d)").sub(t, "±$1", true)
	t = _prx("「([^」\\n]*[\\x{4e00}-\\x{9fff}]) (\\d+)」").sub(t, "「$1$2」", true)  # P3-7④：书名号内状态名尾号不插空格（如「超赛1」整段可点）
	t = _prx(" {2,}").sub(t, " ", true)
	return t


## 把公式里每一项的倍率（×a／b／c）或占比（a%）按段数 div 均分（把「N 段合计」转为「每段」）
static func _scale_formula_div(expr: String, div: int) -> String:
	if div <= 1:
		return expr
	var fd := float(div)
	var re_x := _prx("×\\s*(\\d+(?:\\.\\d+)?(?:[／/]\\d+(?:\\.\\d+)?)*)")
	var out := ""
	var pos := 0
	for m in re_x.search_all(expr):
		out += expr.substr(pos, m.get_start() - pos)
		var segs := m.get_string(1).replace("/", "／").split("／", false)
		var scaled := []
		for sg in segs:
			scaled.append(_fmt_num2(float(sg) / fd))
		out += "×" + "／".join(PackedStringArray(scaled))
		pos = m.get_end()
	var t := out + expr.substr(pos) if pos > 0 else expr
	var re_p := _prx("(?<!±)(\\d+(?:\\.\\d+)?)%")
	var out2 := ""
	var pos2 := 0
	for m2 in re_p.search_all(t):
		out2 += t.substr(pos2, m2.get_start() - pos2)
		out2 += _fmt_num2(float(m2.get_string(1)) / fd) + "%"
		pos2 = m2.get_end()
	return out2 + t.substr(pos2) if pos2 > 0 else t


## 消耗／冷却短项排版：数字与单位间留半角空格（100TP → 100 TP、最大魔法10% → 最大魔法 10%、3回合 → 3 回合）
static func _fmt_cost_part(s: String) -> String:
	var t := _prx("冷却\\s*一\\s*回合").sub(s.strip_edges(), "冷却 1 回合")
	var m_cn_cd := _prx("^([一二两三四五六七八九十])\\s*个?回合$").search(t)
	if m_cn_cd != null:
		t = "%d 回合" % _cn_to_int(m_cn_cd.get_string(1))
	t = _prx("(^|[　，])(TP|MP)\\s*(\\d+)(?!\\s*%)").sub(t, "$1$3 $2", true)  # 「TP 35」→「35 TP」，跟别的招一个写法
	t = t.replace("自身最大生命的", "最大生命")
	return _space_cjk_num(_norm_mult_and_ratio(t))


## 伤害／治疗公式核心词清洗（保留基础表达式清洗，供伤害与治疗/复活共用）
static func clean_formula_text(raw: String, cat_tag := {}, hit_ctx := {}) -> String:
	var t := raw.strip_edges()
	t = _prx("^(?:基础)?(?:伤害|治疗|回复|复活)(?:公式)?[：:]\\s*").sub(t, "")
	# 去掉标签行已有的目标范围重复词
	if not cat_tag.is_empty():
		t = _prx("^(?:对)?(?:每个敌人|敌方全体|全体敌人|所有敌人|敌方单体|单个敌人|一名敌人|目标|每人|每个目标)\\s*").sub(t, "")
		t = _prx("(?<=^每段)\\s*(?:对)?(?:每个敌人|敌方全体|全体敌人|一名敌人)\\s*").sub(t, " ")
		t = _prx("^[对向](?:自身|自己|我方全体|全体队友|队友)\\s*").sub(t, "")
		t = _prx("^(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|奥术|空间|星象|混沌|虚空)[，,、]\\s*").sub(t, "")
	# 去掉「按物防结算／按魔防减伤／对物防」及括号里重复的纯元素标注
	t = _prx("[，,；;]?\\s*(?:按[物魔][防抗](?:结算|减伤)|对[物魔][防抗])").sub(t, "", true)
	t = _prx("（(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|风|土|水|火|冰|雷|光|暗|奥术)[，,、]?\\s*）").sub(t, "", true)
	t = _prx("（(?:火焰|寒冰|雷电|自然|神圣|黑暗|风|土|水|火|冰|雷|光|暗|奥术)[，,]\\s*([^）]+)）").sub(t, "（$1）", true)
	t = t.replace("（）", "").replace("()", "")
	# 若公式括号里带「N段合计×M」提取段数到 hit_ctx
	var m_seg := _prx("([二两三四五六七八九十\\d]+)\\s*段合计").search(t)
	if m_seg != null and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
		var hn := _cn_to_int(m_seg.get_string(1))
		if hn >= 2:
			hit_ctx["hits"] = hn
	# 属性名统一简称
	t = t.replace("物理攻击力", "物攻").replace("物理攻击", "物攻").replace("魔法攻击力", "魔攻").replace("魔法攻击", "魔攻")
	t = t.replace("物理防御", "物防").replace("魔法防御", "魔防").replace("物理抗性", "物抗").replace("魔法抗性", "魔抗")
	t = _norm_resources(t)
	t = t.replace("攻击力", "物攻")
	t = _prx("(?<![物魔双])攻击\\s*×").sub(t, "物攻 ×", true)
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
	t = _prx("\\s*[＋+]\\s*(?=物攻|魔攻|物防|魔防|物抗|魔抗|敏捷|行动速度|幸运|生命|魔法|最大|双防|双抗|双攻|全属性)").sub(t, " ＋ ", true)
	t = _norm_mult_and_ratio(t)
	t = _space_cjk_num(t)
	return t.strip_edges()


## 规则一：清洗单条伤害公式片段，返回 {text, hits, has_hits, var_str}，剥出的附加说明追加进 out_attach
static func _clean_one_damage_expr(raw: String, cat_tag: Dictionary, out_attach: Array) -> Dictionary:
	var t := raw.strip_edges()
	var var_str := ""
	var hits := 0
	var is_total_form := false
	# 1. 提取浮动并移到行尾
	var m_var := _prx("[，,；;·\\s]*[（(]?浮动\\s*±\\s*(\\d+(?:\\.\\d+)?%)[）)]?").search(t)
	if m_var != null:
		var_str = m_var.get_string(1)
		t = (t.left(m_var.get_start()) + t.substr(m_var.get_end())).strip_edges()
	# 1.5 按顶层句号「。」拆分（如 10314/10315「物攻 ×2。60 级起装备止戈环时分两段」→ 句号后移附加行）
	var dot_pos := t.find("。")
	if dot_pos > 0:
		var after_dot := t.substr(dot_pos + 1).strip_edges()
		if after_dot != "":
			out_attach.append(after_dot)
		t = t.left(dot_pos).strip_edges()
	# 2. 提取所有括号里的段数/合计/附加条件（彻底清理伤害行中的括号）
	var re_par := _prx("[（(]([^（）()]+)[）)]")
	for _guard in 8:
		var mp := re_par.search(t)
		if mp == null:
			break
		var inside := mp.get_string(1).strip_edges()
		# 判断是不是数学乘法括号，如 (物攻 ×1 ＋ 物防 ×0.1) ×0.9
		var after_str := t.substr(mp.get_end()).strip_edges()
		if after_str.begins_with("×") or after_str.begins_with("÷"):
			# 展开乘法分配率：(A ×a ＋ B ×b) ×k → A ×(a*k) ＋ B ×(b*k)
			var m_mul := _prx("^×\\s*(\\d+(?:\\.\\d+)?)").search(after_str)
			if m_mul != null:
				var factor := float(m_mul.get_string(1))
				var scaled := _scale_formula_mul(inside, factor)
				t = (t.left(mp.get_start()) + scaled + after_str.substr(m_mul.get_end())).strip_edges()
				continue
			break
		# 提取括号里的段数信息
		var m_ph := _prx("(?:共|基础)?\\s*([一二两三四五六七八九十\\d]+)\\s*段").search(inside)
		if m_ph != null:
			var hn := _cn_to_int(m_ph.get_string(1))
			if hn >= 2 and hits <= 1:
				hits = hn
		# 剥掉括号里纯段数/合计/元素部分，剩下的条件进附加行
		var rest_notes := []
		for sub in _split_top_level(inside.replace("；", "，"), "，"):
			var ss := str(sub).strip_edges()
			if ss == "":
				continue
			if _prx("^(?:(?:共|基础)?[一二两三四五六七八九十\\d]+\\s*段(?:合计)?(?:\\s*[×x]?\\s*[\\d.%]+)?|合计\\s*[×x]?\\s*[\\d.%]+|每个目标|屠苏属性|火|冰|雷|风|土|水|光|暗|火焰|寒冰|雷电|自然|神圣|黑暗|奥术|物理|魔法|按[物魔]防(?:结算|减伤))$").search(ss) != null:
				continue
			if ss == "满级":
				continue
			if ss in ["1 级一半", "1 级为 50%"]:
				rest_notes.append("1 级伤害减半")
			else:
				rest_notes.append(ss)
		for rn in rest_notes:
			out_attach.append(rn)
		t = (t.left(mp.get_start()) + t.substr(mp.get_end())).strip_edges()
	# 3. 剥离句首「N段，每段...」「每道两段，每段...」「两段，合计...」「N段合计 ...」「主动施放打两段，每段...」「平时两段，合计...」
	var m_h_each := _prx("^(?:主动施放打|平时|连刺)?([一二两三四五六七八九十\\d]+)\\s*段[，,、\\s]*每段\\s*(.+)$").search(t)
	if m_h_each != null:
		var hn := _cn_to_int(m_h_each.get_string(1))
		if hn >= 2:
			hits = hn
		t = "每段 " + m_h_each.get_string(2).strip_edges()
	var m_dao := _prx("^每道([一二两三四五六七八九十\\d]+)\\s*段[，,、\\s]*(.+)$").search(t)
	if m_dao != null:
		t = m_dao.get_string(2).strip_edges()
	var m_h_tot := _prx("^(?:平时)?([一二两三四五六七八九十\\d]+)\\s*段[，,、\\s]*合计(?:造成)?\\s*(.+)$").search(t)
	if m_h_tot != null:
		var hn := _cn_to_int(m_h_tot.get_string(1))
		if hn >= 2:
			hits = hn
			is_total_form = true
		t = m_h_tot.get_string(2).strip_edges()
	var m_h_bare := _prx("^([一二两三四五六七八九十\\d]+)\\s*段\\s+(.+)$").search(t)
	if m_h_bare != null and not t.begins_with("每段"):
		var hn := _cn_to_int(m_h_bare.get_string(1))
		if hn >= 2:
			hits = hn
		t = "每段 " + m_h_bare.get_string(2).strip_edges()
	# 4. 剥离句中/句尾逗号后「，N段合计...」「，打 N 段」「，连刺 N 段」「，两段」「，其余附加句」
	var cparts := _split_top_level(t, "，")
	if cparts.size() >= 2:
		var kept := str(cparts[0]).strip_edges()
		for i in range(1, cparts.size()):
			var seg := str(cparts[i]).strip_edges()
			if seg == "":
				continue
			var m_ctot := _prx("^([一二两三四五六七八九十\\d]+)\\s*段合计").search(seg)
			if m_ctot != null:
				var hn := _cn_to_int(m_ctot.get_string(1))
				if hn >= 2 and hits <= 1:
					hits = hn
				continue
			var m_chit := _prx("^(?:打|连刺)?\\s*([一二两三四五六七八九十\\d]+)\\s*段$").search(seg)
			if m_chit != null:
				var hn := _cn_to_int(m_chit.get_string(1))
				if hn >= 2 and hits <= 1:
					hits = hn
				continue
			if seg.begins_with("合计"):
				continue
			if seg.begins_with("每段"):
				# 如「每层龙气打 1 段，每段物攻 ×1」：把前段条件移附加，保留每段公式
				out_attach.append(kept)
				kept = seg
				continue
			out_attach.append(seg)
		t = kept
	# 5. 去掉残余「合计造成」「造成...的伤害」「受到...的伤害」「承受...的伤害」「约 」「每次 」
	t = _prx("^每段\\s*约\\s*").sub(t, "每段 ")
	t = _prx("^(?:每段\\s*)?(?:造成|受到|承受)\\s*").sub(t, "每段 " if t.begins_with("每段") else "")
	var said_total := _prx("^(?:合计造成|合计)\\s*").search(t) != null  # 段数写在别处的「合计 ×N」，段数定下来后再均分
	t = _prx("^(?:合计造成|合计)\\s*").sub(t, "")
	t = _prx("\\s*的伤害$").sub(t, "")
	t = _prx("^每次\\s+").sub(t, "")
	t = _prx("^每段(?=[\\x{4e00}-\\x{9fff}])").sub(t, "每段 ")
	# 6. 若原文是「N 段合计 <公式>」，均分为每段公式
	if is_total_form and hits >= 2:
		t = _scale_formula_div(t, hits)
		said_total = false
	t = _space_cjk_num(_norm_mult_and_ratio(t.strip_edges()))
	return {"text": t, "hits": hits, "var_str": var_str, "total": said_total}


static func _scale_formula_mul(expr: String, factor: float) -> String:
	var re_x := _prx("×\\s*(\\d+(?:\\.\\d+)?)")
	var out := ""
	var pos := 0
	for m in re_x.search_all(expr):
		out += expr.substr(pos, m.get_start() - pos)
		out += "×" + _fmt_num2(float(m.get_string(1)) * factor)
		pos = m.get_end()
	var t := out + expr.substr(pos) if pos > 0 else expr
	return t


## 规则一总入口：把一条 formula 桶文本整理成标准伤害行列表（支持单段/多段/主目标与其余两行/浮动在行尾），附加说明写入 out_attach
static func _format_damage_bucket(raw: String, cat_tag: Dictionary, hit_ctx: Dictionary, formula_label: String, out_rows: Array, out_attach: Array) -> void:
	var base := clean_formula_text(raw, cat_tag, hit_ctx)
	if base == "":
		return
	if formula_label != "伤害":
		out_rows.append({"label": formula_label, "text": base, "color": XUiSkin.TEXT})
		return
	# 1. 按顶层「；」拆分：首段主公式，其余段若含「其余/其他敌人」作次行，否则全进附加行
	var semi_parts := _split_top_level(base.replace(";", "；"), "；")
	var main_raw := str(semi_parts[0]).strip_edges()
	var rest_raw := ""
	for i in range(1, semi_parts.size()):
		var sp := str(semi_parts[i]).strip_edges()
		if sp == "":
			continue
		if _prx("^(?:其余|其他)(?:每个)?(?:敌人|目标)").search(sp) != null:
			rest_raw = sp
		else:
			out_attach.append(sp)
	# 2. 检查主公式内部是否以逗号拼着「主目标...，其余/其他敌人...」
	if rest_raw == "":
		var m_split := _prx("^(.+?)[，,]\\s*((?:其余|其他)(?:每个)?(?:敌人|目标).+)$").search(main_raw)
		if m_split != null:
			main_raw = m_split.get_string(1).strip_edges()
			rest_raw = m_split.get_string(2).strip_edges()
	# 3. 处理「主目标」＋「其余」双行格式
	if rest_raw != "" or main_raw.begins_with("主目标"):
		var m_clean_in := _prx("^主目标\\s*").sub(main_raw, "").strip_edges()
		var dm := _clean_one_damage_expr(m_clean_in, cat_tag, out_attach)
		var mh := int(dm.hits)
		if mh >= 2 and int(hit_ctx.get("hits", 0)) <= 1:
			hit_ctx["hits"] = mh
		var mtxt := str(dm.text)
		var m_hits := mh if mh >= 2 else int(hit_ctx.get("hits", 0))
		if m_hits >= 2:
			if not mtxt.begins_with("每段 "):
				mtxt = "每段 " + mtxt
			mtxt += " · %d 段" % m_hits
		else:
			mtxt = _prx("^每段\\s+").sub(mtxt, "")
		if str(dm.var_str) != "":
			mtxt += " · 浮动 ±%s" % str(dm.var_str)
		out_rows.append({"label": "伤害", "text": "主目标 " + mtxt, "color": XUiSkin.TEXT, "_norm_done": true, "_has_main_rest": true})
		if rest_raw != "":
			var r_in := _prx("^(?:其余|其他)(?:每个)?(?:敌人|目标)\\s*").sub(rest_raw, "").strip_edges()
			var dr := _clean_one_damage_expr(r_in, cat_tag, out_attach)
			var rtxt := str(dr.text)
			var rh := int(dr.hits) if int(dr.hits) >= 2 else m_hits
			# 其余若是「各吃 30%」「承受一半」等比例描述，不加每段/段数
			if _prx("^(?:各吃|承受|为主目标)").search(rtxt) != null:
				rtxt = _prx("^每段\\s+").sub(rtxt, "")
			elif rh >= 2:
				if not rtxt.begins_with("每段 "):
					rtxt = "每段 " + rtxt
				rtxt += " · %d 段" % rh
			else:
				rtxt = _prx("^每段\\s+").sub(rtxt, "")
			if str(dr.var_str) != "":
				rtxt += " · 浮动 ±%s" % str(dr.var_str)
			out_rows.append({"label": "伤害", "text": "其余 " + rtxt, "color": XUiSkin.TEXT, "_norm_done": true, "_has_main_rest": true})
		return
	# 4. 普通单行伤害格式
	var d := _clean_one_damage_expr(main_raw, cat_tag, out_attach)
	var dh := int(d.hits)
	if dh >= 2 and int(hit_ctx.get("hits", 0)) <= 1:
		hit_ctx["hits"] = dh
	out_rows.append({
		"label": "伤害",
		"text": str(d.text),
		"color": XUiSkin.TEXT,
		"_var_str": str(d.var_str),
		"_own_hits": dh,
		"_total": bool(d.total),
	})


## 判断这一条效果行是否完全与标签行重复或为废话折算行，直接丢弃
static func _is_redundant_effect(t: String, cat_tag: Dictionary) -> bool:
	if t == "":
		return true
	if _prx("^(?:此|该)技能(?:属于|为)\\s*[\\d\\-～~]+\\s*级?技能$").search(t) != null:
		return true
	if t.begins_with("折算：") or t.begins_with("折算:") or t.contains("再按上面的") or t.contains("先乘"):
		return true
	if cat_tag.is_empty():
		return false
	# 纯元素／混合属性声明、程序话／无用档位声明（标签行或系统已处理）
	if _prx("^[寒冰火焰雷电风土水光暗神圣黑暗自然奥术物理魔法＋+/、\\s]+(?:混合)?(?:属性|伤害|攻击)$").search(t) != null:
		return true
	if _prx("^(?:全体|单体|随机|敌方全体|敌方单体|对敌方单体|对一名敌人|对敌方全体|对所有敌人)(?:物理|魔法)?(?:攻击|伤害)$").search(t) != null:
		return true
	if _prx("^(?:(?:此技能|该技能)?(?:为|视为|算作)?\\s*[\\d\\-～~]+\\s*(?:级技能|级|技能)|攻击对象[：:].*|出手速度[：:]\\s*0|CD时间[：:].*)$").search(t) != null:
		return true
	return false


## 常见口语／说明书句式轻度规整（全库统一用词，不截断、不丢信息）
static func _tidy_prose(raw: String) -> String:
	var s := raw.strip_edges()
	s = s.replace("物理攻击力", "物攻").replace("物理攻击", "物攻").replace("魔法攻击力", "魔攻").replace("魔法攻击", "魔攻")
	s = s.replace("物理防御", "物防").replace("魔法防御", "魔防").replace("物理抗性", "物抗").replace("魔法抗性", "魔抗")
	s = _norm_resources(s)
	s = s.replace("受到的伤害", "受伤害").replace("最终伤害", "伤害").replace("所有伤害", "伤害")
	s = s.replace("下一次", "下次").replace("打倒", "击败").replace("打中", "命中").replace("被打", "受击")
	s = s.replace("血量", "生命").replace("金币", "精魂").replace("攻击力", "物攻")
	s = s.replace("打完给目标挂", "附加").replace("放完得", "附加").replace("必定变成", "必定转为")
	s = s.replace("（释魂刀时折算进伤害）", "（持释魂刀改为增伤）")
	s = s.replace("打完", "施放后").replace("挨打", "受击").replace("放完耗尽", "施放后耗尽").replace("放完", "施放后")
	s = s.replace("必定命中", "必中").replace("学了", "习得").replace("学会", "习得")
	s = _prx("的(?:概率|几率)").sub(s, "概率", true)
	s = _prx("(\\d+%)\\s*变成").sub(s, "$1 转为", true)
	s = _prx("概率变成").sub(s, "概率转为", true)
	s = _prx("^(?:施放后|使用后|命中后)?(?:回复|恢复)\\s*(\\d+(?:\\.\\d+)?)\\s*(TP|MP|HP)").sub(s, "回复 $1 $2")
	s = _prx("当敌人生命值低于\\s*(\\d+%)\\s*时造成双倍伤害").sub(s, "目标生命 <$1 伤害 ×2", true)
	s = _prx("当敌人生命值高于\\s*(\\d+%)\\s*时造成双倍伤害").sub(s, "目标生命 >$1 伤害 ×2", true)
	s = _prx("^(?:普攻有概率改为此技能|普通攻击变为)[：:]?\\s*.*$").sub(s, "普攻替换")
	s = _prx("^对(?:一名敌人|所有敌人|全体敌人)造成\\s*(?:[一二两三四五六七八九十\\d]+\\s*段)?(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|风|土|水|奥术)?伤害$").sub(s, "")
	s = _prx("^此技能与(.{2})加成相关$").sub(s, "受$1加成影响")
	s = _prx("^(?:此技能|该技能)?(?:为|视为|算作)\\s*[\\d\\-～~]+\\s*级?技能$").sub(s, "")
	s = _prx("^(?:单体|全体)(?:物理|魔法)?伤害[（(]([^）)]+)[）)]$").sub(s, "$1")
	s = _norm_mult_and_ratio(s)
	s = _space_cjk_num(s)
	return s.strip_edges()


## 把一条「效果」文字按顶层分号拆句，再分别洗成 {label, text} 附加行；P1-1 绝不截断、伤害倍率提进 formula_out、纯段数合并进 hit_ctx
static func _parse_attach_line(raw: String, detail_rows: Array, cat_tag: Dictionary, formula_out := [], hit_ctx := {}) -> Array:
	var t := _prx("^效果[：:]\\s*").sub(raw.strip_edges(), "").strip_edges()
	if _is_redundant_effect(t, cat_tag):
		return []
	# 过滤原版偶发残留的难度对照表行
	if t.begins_with("怪物难度：") or t.begins_with("怪物难度:"):
		return []
	# 0a. 拆通用书「[随机]攻击 N 次，[每段]造成<属性>的 M 倍/% 伤害[。其余规则]」→ 进伤害行（修 P1-1 47 招无倍率）
	var m_cb_multi := _prx("^(?:对(?:全体敌人|一名敌人|敌方全体|敌方单体|随机敌人|目标))?(?:随机)?(?:连续)?(?:攻击|打击|斩击)\\s*([一二两三四五六七八九十\\d]+)\\s*次[，,、 ]*(?:每段)?造成(物理攻击力?|魔法攻击力?|物攻|魔攻|敏捷|行动速度|幸运)的\\s*(\\d+(?:\\.\\d+)?)\\s*(倍|%)\\s*伤害(?:[。，,；;]\\s*(.*))?$").search(t)
	if m_cb_multi != null:
		var hn := _cn_to_int(m_cb_multi.get_string(1))
		var snm := m_cb_multi.get_string(2).replace("物理攻击力", "物攻").replace("物理攻击", "物攻").replace("魔法攻击力", "魔攻").replace("魔法攻击", "魔攻")
		var num_v := float(m_cb_multi.get_string(3))
		if m_cb_multi.get_string(4) == "%":
			num_v = num_v / 100.0
		if hn >= 2 and hit_ctx is Dictionary:
			hit_ctx["hits"] = hn
		var txt_m := ("每段 %s ×%s · %d 段" % [snm, _fmt_num2(num_v), hn]) if hn >= 2 else ("%s ×%s" % [snm, _fmt_num2(num_v)])
		formula_out.append({"label": "伤害", "text": txt_m, "color": XUiSkin.TEXT})
		var rest_m := m_cb_multi.get_string(5).strip_edges()
		if rest_m == "":
			return []
		t = rest_m
	# 0b. 拆「[对...][每段]造成<属性>的 N 倍/% 伤害[。其余规则]」→ 进伤害行
	var m_cb := _prx("^(?:对(?:全体敌人|一名敌人|敌方全体|敌方单体|随机敌人|目标))?(每段)?造成(物理攻击力?|魔法攻击力?|物攻|魔攻|敏捷|行动速度|幸运)的\\s*(\\d+(?:\\.\\d+)?)\\s*(倍|%)\\s*伤害(?:[。，,；;]\\s*(.*))?$").search(t)
	if m_cb != null:
		var pre_s := "每段 " if m_cb.get_string(1) != "" else ""
		var snm := m_cb.get_string(2).replace("物理攻击力", "物攻").replace("物理攻击", "物攻").replace("魔法攻击力", "魔攻").replace("魔法攻击", "魔攻")
		var num_v := float(m_cb.get_string(3))
		if m_cb.get_string(4) == "%":
			num_v = num_v / 100.0
		formula_out.append({"label": "伤害", "text": "%s%s ×%s" % [pre_s, snm, _fmt_num2(num_v)], "color": XUiSkin.TEXT})
		var rest := m_cb.get_string(5).strip_edges()
		if rest == "":
			return []
		t = rest
	# 拆「复活一名/全体友方/友军/队友并恢复 N% 最大生命」（复活通用书/角色招常见句式）→ 进复活行
	var m_rev := _prx("^复活(?:一名|全体|所有|倒下)?(?:倒下)?(?:友方|友军|队友|同伴)[，,、并\\s]*(?:恢复|回复)\\s*(\\d+(?:\\.\\d+)?%)\\s*(?:最大生命|生命上限|生命)").search(t)
	if m_rev != null:
		formula_out.append({"label": "复活", "text": "回复最大生命 %s" % m_rev.get_string(1), "color": XUiSkin.TEXT})
		return []
	var clauses := _split_top_level(t, "；")
	var out := []
	for cl in clauses:
		var seg := _drop_seg_talk(str(cl).strip_edges(), hit_ctx)
		if seg == "" or _is_redundant_effect(seg, cat_tag):
			continue
		out.append_array(_parse_attach_clause(seg, detail_rows, cat_tag, hit_ctx))
	return out


## 段数已写进伤害行的招，附加里「主目标两段，其他敌人各一段」「每个敌人两段」「每段分 2 次打出」这类只报段数的短句删掉，别的字原样留。
## 「波动幅度 ±N%」记进 hit_ctx.var，写到伤害行尾
static func _drop_seg_talk(t: String, hit_ctx: Dictionary) -> String:
	if int(hit_ctx.get("real", 0)) < 2:
		return t
	var m_var := _prx("[（(]?(?:波动幅度|伤害浮动)\\s*±?\\s*(\\d+(?:\\.\\d+)?%)[）)]?").search(t)
	if m_var != null:
		hit_ctx["var"] = m_var.get_string(1)
		t = (t.left(m_var.get_start()) + t.substr(m_var.get_end())).strip_edges()
	const N := "[一二两三四五六七八九十\\d]+"
	var m_rnd := _prx("^随机(?:攻击)?(?:敌人)?\\s*(%s)\\s*次[，,]\\s*每次\\s*(%s)\\s*段(?:(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗)?伤害)?((?:[，,（(].*)?)$" % [N, N]).search(t)
	if m_rnd != null:
		var tail := _prx("^[（(]共\\s*\\d+\\s*段[）)]").sub(m_rnd.get_string(3), "")
		if _cn_to_int(m_rnd.get_string(2)) < 2:
			return tail.trim_prefix("，").strip_edges()
		return "随机 %d 次，每次 %d 段%s" % [_cn_to_int(m_rnd.get_string(1)), _cn_to_int(m_rnd.get_string(2)), tail]
	var kept := []
	for c in _split_top_level(t, "，"):
		var x := str(c).strip_edges()
		var m := _prx("^(?:主目标|其他敌人各|每个敌人|全体|固定|每段分|连续攻击|随机攻击|疾刺|连射|随机)?\\s*%s\\s*(?:段|次|箭)(?:打出|群体|全体|单体|水系|水|伤害|攻击|炸弹|贯刺|剑气|物理|魔法|火焰|寒冰|雷电|自然|黑暗|神圣)*(?:[（(](.+)[）)])?$" % N).search(x)
		if m == null:
			kept.append(x)
		elif m.get_string(1) != "":
			kept.append("已按半伤计" if m.get_string(1) == "半伤" else m.get_string(1))
	return "，".join(PackedStringArray(kept))


static func _parse_attach_clause(t: String, detail_rows: Array, cat_tag: Dictionary, hit_ctx := {}) -> Array:
	t = _prx("^附(?=冰冷|灼伤|麻痹|眩晕|流血|中毒)").sub(t, "")  # 「附冰冷」的「附」已由名目「附加」说了
	t = t.replace("打完给目标挂", "附加").replace("放完得", "附加").replace("施放后施加", "附加").replace("施放后得", "附加").replace("必定变成", "必定转为")
	# 0.0 规则三：复合句自动拆行与通用精炼
	var m_hit_add := _prx("^命中时附加「([^」]+)」(?:[（(](\\d+(?:\\.\\d+)?%)\\s*的?(?:概率|几率)[）)])?(?:[，,]\\s*(必定命中|必中))?(?:[，,]\\s*施放时消耗.*)?$").search(t)
	if m_hit_add != null:
		var h_nm := m_hit_add.get_string(1).strip_edges()
		var h_pr := m_hit_add.get_string(2)
		var h_res := [{"label": "附加", "text": (h_nm + "　" + h_pr if h_pr != "" and h_pr != "100%" else h_nm), "_kind": 1 if h_pr != "" else 0}]
		if m_hit_add.get_string(3) != "":
			h_res.append({"label": "附加", "text": "必中", "_kind": 2})
		return h_res
	var m_and_add := _prx("^(.+?)[，,]\\s*(?:并(?:附加|附带|获得|追放))(.+)$").search(t)
	if m_and_add != null:
		var a1 := _parse_attach_clause(m_and_add.get_string(1).strip_edges(), detail_rows, cat_tag, hit_ctx)
		var rhs := m_and_add.get_string(2).strip_edges()
		var a2 := _parse_attach_clause(("附加" + rhs if not rhs.begins_with("「") and not rhs.begins_with("追放") else rhs), detail_rows, cat_tag, hit_ctx)
		a1.append_array(a2)
		return a1
	var m_all_dmg := _prx("^对(?:全体敌人|所有敌人|一名敌人)(?:各)?造成\\s*(?:([一二两三四五六七八九十\\d]+)\\s*段)?(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|大地|风|土|水|奥术|无属性)?伤害(?:[，,]\\s*(.+)|[（(]([^）)]+)[）)])?$").search(t)
	if m_all_dmg != null:
		var hn_a := _cn_to_int(m_all_dmg.get_string(1))
		if hn_a >= 2 and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
			hit_ctx["hits"] = hn_a
		var tail_a := m_all_dmg.get_string(2).strip_edges()
		if tail_a == "":
			tail_a = m_all_dmg.get_string(3).strip_edges()
		if tail_a == "":
			return []
		return _parse_attach_clause(tail_a, detail_rows, cat_tag, hit_ctx)
	var m_seg_cond := _prx("^(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|大地|奥术)?(?:全体|单体)?([一二两三四五六七八九十\\d]+)\\s*段(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|大地|奥术|全体|单体|伤害)*[（(]([^）)]+)[）)]$").search(t)
	if m_seg_cond != null:
		var hn_c := _cn_to_int(m_seg_cond.get_string(1))
		if hn_c >= 2 and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
			hit_ctx["hits"] = hn_c
		var cond_c := _tidy_prose(m_seg_cond.get_string(2).strip_edges())
		if cond_c.length() > 30:
			cond_c = cond_c.replace("习得心法「持恒万刃」对应分支后为六段，合计伤害 +20%", "持恒万刃对应分支：6 段，伤害 +20%")
			cond_c = cond_c.replace("随强者之心 I／II／III 依次增至六／八／十一段", "强者之心 I／II／III 增至 6／8／11 段")
		return [{"label": "附加", "text": cond_c, "_kind": 2}]
	var m_el_seg_tail := _prx("^(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|大地|奥术)(?:全体|单体)([一二两三四五六七八九十\\d]+)\\s*段[，,]\\s*(.+)$").search(t)
	if m_el_seg_tail != null:
		var hn_e := _cn_to_int(m_el_seg_tail.get_string(1))
		if hn_e >= 2 and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
			hit_ctx["hits"] = hn_e
		return _parse_attach_clause(m_el_seg_tail.get_string(2).strip_edges(), detail_rows, cat_tag, hit_ctx)
	if _prx("^暴击率超过\\s*100%\\s*的部分每\\s*10%\\s*(?:伤害\\s*)?\\+3%").search(t) != null:
		return [{"label": "附加", "text": "超 100% 暴击每 10% 增伤 +3%（上限 +30%）", "_kind": 2}]
	if _prx("^幸运达到物攻一半\\s*\\+1\\s*段、等于物攻\\s*\\+2\\s*段").search(t) != null:
		return [{"label": "附加", "text": "幸运达物攻 50%／100% 时 +1／2 段（追加段 50% 伤害）", "_kind": 2}]
	if t.contains("我徒弟呢") and t.contains("我不到啊"):
		detail_rows.append({"text": "我不到啊：%s（1 回合）" % XTianqiStateTip.effect_text(XDB.rec("States", 2031), XTianqiStateTip.TARGET_SELF), "color": XUiSkin.TEXT_2})
		return [{"label": "附加", "text": "习得「我徒弟呢」附加「我不到啊」　1 回合", "_kind": 2}]
	var m_boss_alt := _prx("^(.+?)[（(](首领改[为成][^）)]+)[）)]$").search(t)
	if m_boss_alt != null and t.length() > 28:
		var b_main := _parse_attach_clause(m_boss_alt.get_string(1).strip_edges(), detail_rows, cat_tag, hit_ctx)
		var b_alt := _tidy_prose(m_boss_alt.get_string(2).strip_edges())
		# 精简首领潮压长描述（保留全部规则：伤害 -20%、持续到下次行动结束，细则入完整说明）
		if b_alt.contains("潮压") and b_alt.length() > 30:
			detail_rows.append({"text": b_alt, "color": XUiSkin.TEXT_2})
			b_alt = "首领改为「潮压」：伤害 −20%，到其下次行动结束"
		b_main.append({"label": "附加", "text": b_alt, "_kind": 2})
		return b_main
	if t.begins_with("剑势：") and t.length() > 30:
		detail_rows.append({"text": _tidy_prose(t), "color": XUiSkin.TEXT_2})
		return [{"label": "附加", "text": "剑势：物攻贴近最大生命 13% 时增伤", "_kind": 2}]
	var m_aura := _prx("^主派光环[（(]([^）)]+)[）)][：:]\\s*战斗开始时[^，,]+[，,]\\s*(.+)$").search(t)
	if m_aura != null:
		var eff_s := _tidy_prose(m_aura.get_string(2)).replace("，持续整场", "（整场）").replace("，持续 ", " ").replace("敌方全体", "全敌")
		return [
			{"label": "附加", "text": "主派光环（最高记忆为本门生效）", "_kind": 2},
			{"label": "附加", "text": "开战 " + eff_s, "_kind": 2},
		]
	var m_tusu := _prx("^(?:代价\\s*)?屠苏\\s*(?:MP|魔法)\\s*不足时[，,]\\s*由持有者支付其最大\\s*(?:MP|魔法)\\s*[×的]?\\s*(\\d+%)\\s*[；;]\\s*双方都不足时屠苏变回人形$").search(t)
	if m_tusu != null:
		return [
			{"label": "代价", "text": "屠苏魔法不足由持有者付最大魔法 %s" % m_tusu.get_string(1), "_kind": 2},
			{"label": "代价", "text": "双方均不足时屠苏恢复人形", "_kind": 2},
		]
	var m_each_st := _prx("^(?:每段\\s*)?(\\d+(?:\\.\\d+)?%)\\s*(?:概率|几率)(?:使目标|使敌人|令目标)?([\\x{4e00}-\\x{9fff}]{2,8})\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合$").search(t)
	if m_each_st != null:
		return [{"label": "附加", "text": "%s　%s　%s 回合" % [m_each_st.get_string(2), m_each_st.get_string(1), m_each_st.get_string(3)], "_kind": 1}]
	# 0.05 「随机 M 个敌人/次/道，各/每次[斩] K 段」（如 195、7116）：总段数 = M * K 写入 hit_ctx，绝不覆盖为目标数 M！
	var m_rand_each := _prx("^(?:[^，,]{2,8}[，,]\\s*)?随机(?:对)?([一二两三四五六七八九十\\d]+)\\s*(?:个|名)?(?:敌人|目标|次|道)[，,]?\\s*(?:各|每次|每道)(?:斩|打)?([一二两三四五六七八九十\\d]+)\\s*段$").search(t)
	if m_rand_each != null:
		var rm := _cn_to_int(m_rand_each.get_string(1))
		var rk := _cn_to_int(m_rand_each.get_string(2))
		if rm >= 1 and rk >= 2:
			if hit_ctx is Dictionary:
				hit_ctx["hits"] = rm * rk
				hit_ctx["hits_locked"] = true
			return [{"label": "附加", "text": "随机 %d 次，每次 %d 段" % [rm, rk], "_kind": 2}]
	# 0. 去掉与标签重复的纯属性／纯段数声明（段数记进 hit_ctx 供伤害行统一写「· N 段」，绝不丢非段数效果）
	if not cat_tag.is_empty():
		# 0a. 开头或结尾纯属性标签重复（如「雷电属性，随机敌人两段」「火焰＋寒冰混合属性，全体两段」「随机两个敌人，自然属性」→ 剥掉属性词）
		var m_lead_el := _prx("^[寒冰火焰雷电风土水光暗神圣黑暗自然奥术物理魔法＋+/、]+(?:混合)?属性[，,、\\s]*(.+)$").search(t)
		if m_lead_el != null:
			t = m_lead_el.get_string(1).strip_edges()
			if _is_redundant_effect(t, cat_tag):
				return []
		var m_tail_el := _prx("^(.+?)[，,、]\\s*[寒冰火焰雷电风土水光暗神圣黑暗自然奥术物理魔法＋+/、]+(?:混合)?属性$").search(t)
		if m_tail_el != null:
			t = m_tail_el.get_string(1).strip_edges()
			if _is_redundant_effect(t, cat_tag):
				return []
		# 0a2. 剥完前导元素后再次检查「全体三段（条件）」（如 7224 霜华矢）
		var m_seg_cond2 := _prx("^(?:全体|单体)?([一二两三四五六七八九十\\d]+)\\s*段(?:伤害)?[（(]([^）)]+)[）)]$").search(t)
		if m_seg_cond2 != null:
			var hn_c2 := _cn_to_int(m_seg_cond2.get_string(1))
			if hn_c2 >= 2 and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
				hit_ctx["hits"] = hn_c2
			return [{"label": "附加", "text": _tidy_prose(m_seg_cond2.get_string(2).strip_edges()), "_kind": 2}]
		# 0b. 「随机 4 次，每次三段（共 12 段）」一类特殊明确标注共 N 段的，把总段数记进 hit_ctx 并原样保留给附加行
		var m_total_seg := _prx("共\\s*(\\d+)\\s*段").search(t)
		if m_total_seg != null and hit_ctx is Dictionary:
			hit_ctx["hits"] = int(m_total_seg.get_string(1))
			return [{"label": "附加", "text": _tidy_prose(t), "_kind": 2}]
		# 0c. 开头纯段数短句带逗号后续（如「四段伤害，必中」「全体三段伤害（20级学会）」「全体两段，每段30%概率…」→ 提段数并剥掉纯段数头）
		var m_lead_seg := _prx("^(?:基础|全体|单体|随机(?:敌人)?|敌方全体|敌方单体)?([一二两三四五六七八九十\\d]+)\\s*段(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|奥术|全体|单体|随机|攻击|伤害|雷击)*[，,、]\\s*(.+)$").search(t)
		if m_lead_seg != null:
			var hn0 := _cn_to_int(m_lead_seg.get_string(1))
			if hn0 >= 2 and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
				hit_ctx["hits"] = hn0
			t = m_lead_seg.get_string(2).strip_edges()
		# 0d. 整句只是纯段数声明（如「基础四段伤害」「六段」「两段攻击」「随机敌人两段」「全体九段」「对所有敌人三段」「连续攻击12次」「一段」）→ 记入 hit_ctx 并删除重复行
		var m_pure_seg := _prx("^(?:对所有敌人|对全体敌人|对一名敌人|对敌方全体|对敌方单体|基础|全体|单体|随机(?:敌人)?|敌方全体|敌方单体)?([一二两三四五六七八九十\\d]+)\\s*段(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|风|土|水|奥术|全体|单体|随机|攻击|伤害|雷击)*$").search(t)
		if m_pure_seg != null:
			var hn1 := _cn_to_int(m_pure_seg.get_string(1))
			if hn1 >= 2 and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
				hit_ctx["hits"] = hn1
			return []
		var m_pure_cnt := _prx("^(?:随机)?(?:连续)?(?:攻击|打击|斩击)\\s*([一二两三四五六七八九十\\d]+)\\s*次$").search(t)
		if m_pure_cnt != null:
			var hn2 := _cn_to_int(m_pure_cnt.get_string(1))
			if hn2 >= 2 and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
				hit_ctx["hits"] = hn2
			return []
		# 0e. 去掉纯重复「对一名敌人／全体敌人造成 N 段XX伤害」
		var m_one := _prx("^对(?:一名敌人|全体敌人|敌方全体|敌方单体|所有敌人|目标)造成\\s*(?:([一二两三四五六七八九十\\d]+)\\s*段)?(?:物理|魔法|火焰|寒冰|雷电|自然|神圣|黑暗|风|土|水|奥术)?伤害$").search(t)
		if m_one != null:
			var hn3 := _cn_to_int(m_one.get_string(1))
			if hn3 >= 2 and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
				hit_ctx["hits"] = hn3
			return []
		# 0f. 「随机[攻击] N 个敌人／目标」去「随机」留个数（标签已有「随机」）
		if str(cat_tag.get("scope", "")) == "随机":
			var m_rng := _prx("^随机(?:攻击|打击)?\\s*([一二两三四五六七八九十\\d]+)\\s*个(?:不同的)?(?:敌人|目标)$").search(t)
			if m_rng != null:
				var rn := _cn_to_int(m_rng.get_string(1))
				if rn >= 1:
					return [{"label": "附加", "text": "%d 个目标" % rn, "_kind": 2}]
		# 0g. 句尾带纯段数补充（如「复制队友的「爆踢」，三段攻击」）→ 提取段数并去尾
		var m_tail_seg := _prx("^(.+?)[，,]\\s*(?:全体|单体)?([一二两三四五六七八九十\\d]+)\\s*段(?:攻击|伤害|雷击)?$").search(t)
		if m_tail_seg != null and not t.contains("主目标") and not t.contains("每次"):
			var hn4 := _cn_to_int(m_tail_seg.get_string(2))
			if hn4 >= 2 and hit_ctx is Dictionary and int(hit_ctx.get("hits", 0)) <= 1:
				hit_ctx["hits"] = hn4
			t = m_tail_seg.get_string(1).strip_edges()
	# 1. 「愤怒（30%的概率使敌人愤怒[，2~4回合]）」型
	var m_pct_desc := _prx("^([^（(：:]{1,12})[（(](\\d+(?:\\.\\d+)?%)的?(?:概率|几率)[^）)]*?(?:(\\d+(?:[~～\\-]\\d+)?)\\s*回合)?[^）)]*[）)]$").search(t)
	if m_pct_desc != null:
		var st_name := _tidy_prose(m_pct_desc.get_string(1).strip_edges())
		var prob := m_pct_desc.get_string(2)
		var turns := m_pct_desc.get_string(3)
		var segs0 := [st_name]
		if prob != "" and prob != "100%":
			segs0.append(prob)
		if turns != "":
			segs0.append("%s 回合" % turns)
		var line := (" ".join(PackedStringArray(segs0)) if segs0.size() == 2 and turns == "" else "　".join(PackedStringArray(segs0)))
		return [{"label": "附加", "text": line, "_kind": 0 if (prob == "" or prob == "100%") else 1}]
	# 1.5 「使队友获得N回合的「状态」：详」或「为敌方施加「状态」：详」型
	var m_colon_st := _prx("^(?:使队友|使目标|为敌方|为队友|令目标)?(?:获得|施加|附加)(?:([一二两三四五六七八九十\\d]+)回合的)?「([^」]{2,12})」[：:]\\s*(.+)$").search(t)
	if m_colon_st != null:
		var tm_raw := m_colon_st.get_string(1)
		var nm := m_colon_st.get_string(2).strip_edges()
		var det := _tidy_prose(m_colon_st.get_string(3))
		var tm := tm_raw.replace("两", "2").replace("一", "1").replace("三", "3").replace("四", "4").replace("五", "5")
		detail_rows.append({"text": "%s：%s%s" % [nm, det, ("（%s 回合）" % tm if tm != "" and not det.contains("回合") else "")], "color": XUiSkin.TEXT_2})
		return [{"label": "附加", "text": nm + ("　%s 回合" % tm if tm != "" else ""), "_kind": 0}]
	# 2. 「各50%概率附加A（详）、B（详），3回合」型（多状态同一概率）
	var m_multi := _prx("^各?\\s*(\\d+(?:\\.\\d+)?%)\\s*的?(?:概率|几率)?(?:附加|施加|附带|使目标|使敌人)(.+?)(?:[，,]\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合)?$").search(t)
	if m_multi != null and m_multi.get_string(2).contains("、"):
		var prob := m_multi.get_string(1)
		var body := m_multi.get_string(2).strip_edges()
		var turns := m_multi.get_string(3)
		var items := _split_top_level(body, "、")
		var out := []
		for it in items:
			var part := str(it).strip_edges().trim_prefix("「").trim_suffix("」")
			var mp := _prx("^([^（(]+?)(?:[（(]([^）)]+)[）)])?$").search(part)
			if mp != null:
				var nm := mp.get_string(1).strip_edges().trim_prefix("「").trim_suffix("」")
				var det := _tidy_prose(mp.get_string(2))
				var tm := turns
				if det != "":
					var mt := _prx("[，,；;]?\\s*(?:持续)?\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合").search(det)
					if mt != null and tm == "":
						tm = mt.get_string(1)
					detail_rows.append({"text": "%s：%s%s" % [nm, det, ("（%s 回合）" % tm if tm != "" and not det.contains("回合") else "")], "color": XUiSkin.TEXT_2})
				var segs_m := [nm]
				if prob != "" and prob != "100%":
					segs_m.append(prob)
				if tm != "":
					segs_m.append("%s 回合" % tm)
				out.append({"label": "附加", "text": "　".join(PackedStringArray(segs_m)), "_kind": 0 if (prob == "" or prob == "100%") else 1})
		if not out.is_empty():
			return out
	# 3. 「[命中时][N%概率]附加/附带/施加 「?状态名」?（说明，N回合）」型（单个或并列状态）
	var m_add := _prx("^(?:命中时)?(?:(\\d+(?:\\.\\d+)?%)\\s*的?(?:概率|几率)?)?(?:必附|附加|附带|施加|挂上)\\s*(.+)$").search(t)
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
			var mp := _prx("^「?([^（(，,；;」]{1,14})」?(?:[（(]([^）)]+)[）)])?$").search(part)
			if mp == null:
				all_ok = false
				break
			var nm := mp.get_string(1).strip_edges()
			var det := _tidy_prose(mp.get_string(2))
			var tm := tail_turns
			var p2 := prob
			if det != "":
				var mt := _prx("(?:各|持续)?\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合").search(det)
				if mt != null and tm == "":
					tm = mt.get_string(1)
				var mpr := _prx("(\\d+(?:\\.\\d+)?%)\\s*的?(?:概率|几率)").search(det)
				if mpr != null and p2 == "":
					p2 = mpr.get_string(1)
				detail_rows.append({"text": "%s：%s%s" % [nm, det, ("（%s 回合）" % tm if tm != "" and not det.contains("回合") else "")], "color": XUiSkin.TEXT_2})
			var segs := [nm]
			if p2 != "" and p2 != "100%":
				segs.append(p2)
			if tm != "":
				segs.append("%s 回合" % tm)
			out.append({"label": "附加", "text": "　".join(PackedStringArray(segs)), "_kind": 0 if (p2 == "" or p2 == "100%") else 1})
		if all_ok and not out.is_empty():
			return out
	# 4. 「[给目标上/获得]状态名（具体数值，[持续]N回合）」型（全库 120+ 招标准写法，如「破胆（物攻、敏捷 −10%，持续3回合）」）
	var m_st_paren := _prx("^(?:给目标上|使目标获得|为目标施加|获得|施加|附加)?「?([^（(，,；;：:「」]{2,12})」?[（(]([^）)]*(?:持续\\s*\\d+|\\d+\\s*回合|每回合|全属性|双攻|双防|双抗|物攻|魔攻|物防|魔防|物抗|魔抗|敏捷|行动速度|幸运|命中|闪避|暴击|伤害|承伤|治疗|受疗|无法)[^）)]*)[）)]$").search(t)
	if m_st_paren != null:
		var nm := m_st_paren.get_string(1).strip_edges()
		if not nm.contains("的") and not nm.contains("时") and not nm.contains("后") and not nm.contains("段"):
			var det := _tidy_prose(m_st_paren.get_string(2))
			var tm := ""
			var p2 := ""
			var mt := _prx("(?:持续)?\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合").search(det)
			if mt != null:
				tm = mt.get_string(1)
			var mpr := _prx("(\\d+(?:\\.\\d+)?%)\\s*的?(?:概率|几率)").search(det)
			if mpr != null:
				p2 = mpr.get_string(1)
			detail_rows.append({"text": "%s：%s" % [nm, det], "color": XUiSkin.TEXT_2})
			var segs_p := [nm]
			if p2 != "" and p2 != "100%":
				segs_p.append(p2)
			if tm != "":
				segs_p.append("%s 回合" % tm)
			return [{"label": "附加", "text": "　".join(PackedStringArray(segs_p)), "_kind": 0 if (p2 == "" or p2 == "100%") else 1}]
	# 5. 「[有 ]N%概率使敌人/目标 [状态名] [T回合]」型
	var m_prob_st := _prx("^(?:有\\s*)?(\\d+(?:\\.\\d+)?%)\\s*的?(?:概率|几率)(?:使敌人|使目标|令目标|令敌人)?([\\x{4e00}-\\x{9fff}]{2,8})(?:\\s*(?:持续)?\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合)?[。！!]?$").search(t)
	if m_prob_st != null:
		var prob := m_prob_st.get_string(1)
		var nm := m_prob_st.get_string(2).strip_edges()
		var tm := m_prob_st.get_string(3)
		var segs_q := [nm]
		if prob != "100%":
			segs_q.append(prob)
		if tm != "":
			segs_q.append("%s 回合" % tm)
		return [{"label": "附加", "text": "　".join(PackedStringArray(segs_q)), "_kind": 0 if prob == "100%" else 1}]
	# 6. P1-1：绝不截断、不加省略号！完整清洗后保留整句，卡片绘制时自动折行
	var short := _tidy_prose(t)
	if short == "":
		return []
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
	var raw_d := str(card.get("desc", "")).strip_edges()
	raw_d = _prx("^(?:魔法|战技|功法|特技|技能|被动|奥义|主动)[：:]?\\s*\\n").sub(raw_d, "").strip_edges()
	if raw_d in ["魔法", "战技", "功法", "特技", "技能", "被动", "奥义", "主动"]:
		raw_d = ""
	card["desc"] = skill_desc(obj, raw_d)
	var kv_rows := []
	var detail_rows := []
	var hit_ctx := {"hits": 0, "real": real_hits(obj, actor) if REAL_DAMAGE else 0}
	# 1. 消耗／冷却／准备／不暴击（攻击次数／段数只收进 hit_ctx 供伤害行统一写「· N 段」，不再单独占行）
	var info_cells: Array = buckets.get("info", [])
	var cost_val := ""
	var cd_val := ""
	var extra_info := []
	var cond_info := []
	var fukong := bool(obj.get("_tq_fukong_k1", false))  # 芙空／咩咩子：卡面只有这一份，目标限定和代价也要上面板
	for cell in info_cells:
		var k := str(cell[0]).strip_edges()
		var v := str(cell[1]).strip_edges() if cell.size() > 1 else ""
		if k == "消耗" and v != "":
			cost_val = _fmt_cost_part(v)
		elif k in ["冷却", "冷却时间"] and v != "":
			cd_val = _fmt_cost_part(v)
		elif k in ["段数", "攻击次数"] and v != "":
			var hn := _cn_to_int(_prx("(\\d+)").search(v).get_string(1) if _prx("(\\d+)").search(v) != null else v)
			if hn >= 2 and int(hit_ctx.hits) <= 1:
				hit_ctx["hits"] = hn
			continue
		elif k in ["不暴击", "不可暴击"]:
			extra_info.append("不可暴击")
		elif k == "武器限制" and v != "" and v != "无":
			cond_info.append({"label": "武器", "text": v, "color": XUiSkin.TEXT_2})
		elif k == "使用限制":
			continue  # 战斗专用已在列表侧标注，面板不冗余
		elif k in ["条件", "限制", "代价", "时点", "解锁"] and v != "":
			# 芙空／咩咩子 info 行含「条件 X｜目标：敌方…｜冷却：N 回合」：拆掉重复目标，冷却合入冷却栏
			if v.contains("｜"):
				for seg in v.split("｜", false):
					var ss := str(seg).strip_edges()
					if ss.begins_with("目标：") or ss.begins_with("目标:"):
						continue
					var m_cd2 := _prx("^冷却[：:]\\s*(.+)$").search(ss)
					if m_cd2 != null:
						if cd_val == "":
							cd_val = _fmt_cost_part(m_cd2.get_string(1))
						continue
					if ss != "":
						cond_info.append({"label": k, "text": _tidy_prose(ss), "color": XUiSkin.TEXT_2})
			elif k == "代价" and v.contains("屠苏") and v.contains("变回人形"):
				for sub_c in _parse_attach_clause(v, detail_rows, cat_tag, hit_ctx):
					cond_info.append({"label": "代价", "text": str(sub_c.get("text", "")), "color": XUiSkin.TEXT_2})
			elif k == "限制" and v.contains("开放专武") and v.contains("；"):
				for sub_l in v.split("；", false):
					cond_info.append({"label": "限制", "text": _tidy_prose(str(sub_l)), "color": XUiSkin.TEXT_2})
			else:
				cond_info.append({"label": k, "text": _tidy_prose(v), "color": XUiSkin.TEXT_2})
		elif k != "" and not _prx("^(?:伤害属性|攻击属性|伤害类型|目标|对象|命中类型|命中|暴击|能否暴击|纯粹伤害)$").search(k):
			extra_info.append(k + (" " + _fmt_cost_part(v) if v != "" else ""))
	var cd_real := real_cooldown(obj) if REAL_DAMAGE else 0
	if cd_real > 0:  # 冷却照实际生效的写；旧说明多半没提，提了的也常是原版的数
		cost_val = _prx("　?(?:冷却 [^　]*回合|每场(?:限 1 次|一次))").sub(cost_val, "", true).strip_edges()
		if cd_real >= ONCE_COOLDOWN:
			cost_val += ("　" if cost_val != "" else "") + "每场限 1 次"
			cd_val = ""
		else:
			cd_val = "%d 回合" % cd_real
	if REAL_DAMAGE and cost_val.contains("最大魔法") and not obj.get("meta", {}).has("MP Cost"):  # 说明写按比例，实际没有这个标记：照实际扣的写
		cost_val = _prx("最大魔法 [\\d.]+%").sub(cost_val, "%d MP" % int(obj.get("mpCost", 0)) if int(obj.get("mpCost", 0)) > 0 else "").strip_edges()
	if cost_val != "":
		var line := cost_val
		if cd_val != "" and not line.contains("冷却"):
			line += "　冷却 " + cd_val
		kv_rows.append({"label": "消耗", "text": line, "color": XUiSkin.TEXT})
	elif cd_val != "":
		kv_rows.append({"label": "冷却", "text": cd_val, "color": XUiSkin.TEXT})
	for tn in (obj.get("_tq_target", []) if fukong else []):
		cond_info.append({"label": "目标", "text": _tidy_prose(str(tn)), "color": XUiSkin.TEXT_2})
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
	# 3. 伤害／治疗／复活（改问用途 role；规则一统一走 _format_damage_bucket）
	var role_key := str(cat_tag.get("role", ""))
	var formula_label := "治疗" if role_key == "heal" else ("复活" if role_key == "revive" else "伤害")
	var formula_indices: Array[int] = []
	var dmg_extra_attach := []
	for r in buckets.get("formula", []):
		var before_n := kv_rows.size()
		_format_damage_bucket(str(r.get("text", "")), cat_tag, hit_ctx, formula_label, kv_rows, dmg_extra_attach)
		for idx_f in range(before_n, kv_rows.size()):
			formula_indices.append(idx_f)
	for r in XTianqiAttackLine.card_rows(actor, obj):  # T979：普攻打几套；技能的回响几率
		kv_rows.append({"label": "回响" if str(r[0]).contains("回响") else "普攻", "text": str(r[0]).trim_prefix("普攻 "), "color": XUiSkin.TEXT})
	# 4. 条件／附加／治疗／复活（从旧 effect 桶拆出来，彻底消灭「效果」）
	var cond_rows := cond_info
	var attach_rows := []
	var trait_rows := []
	var extra_formulas := []
	for da in dmg_extra_attach:
		for item in _parse_attach_line(str(da), detail_rows, cat_tag, extra_formulas, hit_ctx):
			attach_rows.append(item)
	for r in buckets.get("effect", []):
		var raw_t := str(r.get("text", "")).strip_edges()
		if raw_t == "":
			continue
		var is_dim := bool(r.get("dim", false))
		var m_cond := _prx("^(条件|限制|代价|时点|解锁)[：:]\\s*(.+)$").search(raw_t)
		if m_cond != null:
			var clbl := m_cond.get_string(1)
			var cbody := m_cond.get_string(2).strip_edges()
			if clbl == "代价" and cbody.contains("屠苏") and cbody.contains("变回人形"):
				for sub_c in _parse_attach_clause(cbody, detail_rows, cat_tag, hit_ctx):
					cond_rows.append({"label": "代价", "text": str(sub_c.get("text", "")), "color": XUiSkin.TEXT_2, "dim": is_dim})
			else:  # 被动的条件／限制照原文先后和特质排在一起，不提到最前（先说是什么、后说上限）
				(cond_rows if is_active else trait_rows).append({"label": clbl, "text": _tidy_prose(cbody), "color": XUiSkin.TEXT_2, "dim": is_dim})
			continue
		var m_heal := _prx("^(治疗|回复|复活)[：:]\\s*(.+)$").search(raw_t)
		if m_heal != null:
			var hlbl := "复活" if m_heal.get_string(1) == "复活" else "治疗"
			var ht := clean_formula_text(m_heal.get_string(2), cat_tag, hit_ctx)
			if ht != "":
				kv_rows.append({"label": hlbl, "text": ht, "color": XUiSkin.TEXT, "dim": is_dim})
			continue
		var m_trait := _prx("^(特性|心法)[：:]\\s*(.+)$").search(raw_t)
		if m_trait != null:
			trait_rows.append({"label": m_trait.get_string(1), "text": _tidy_prose(m_trait.get_string(2)), "color": XUiSkin.TEXT, "dim": is_dim})
			continue
		if not is_active:
			var pt := _tidy_prose(_prx("^效果[：:]\\s*").sub(raw_t, "").strip_edges())
			if pt != "" and not _is_redundant_effect(pt, cat_tag):
				trait_rows.append({"label": "特质", "text": pt, "color": XUiSkin.TEXT, "dim": is_dim})
			continue
		for item in _parse_attach_line(raw_t, detail_rows, cat_tag, extra_formulas, hit_ctx):
			if is_dim:
				item["dim"] = true
			attach_rows.append(item)
	for ef in extra_formulas:
		formula_indices.append(kv_rows.size())
		kv_rows.append(ef)
	# 4.5 统一伤害行段数写法「· N 段」与行尾「· 浮动 ±N%」（绝不覆盖已确定的多段/随机每段总数；段数只写一次）
	var raw_scope := int(obj.get("scope", 0))
	if int(hit_ctx.get("hits", 0)) <= 1 and not bool(hit_ctx.get("hits_locked", false)) and raw_scope in [4, 5, 6]:
		hit_ctx["hits"] = raw_scope - 2
	var total_hits := int(hit_ctx.get("hits", 0))
	var has_main_rest := false
	for fidx in formula_indices:
		var frow: Dictionary = kv_rows[fidx]
		if bool(frow.get("_has_main_rest", false)):
			has_main_rest = true
		if bool(frow.get("_norm_done", false)):
			frow.erase("_norm_done")
			frow.erase("_has_main_rest")
			continue
		if str(frow.get("label", "")) != "伤害":
			frow.erase("_var_str")
			frow.erase("_own_hits")
			frow.erase("_total")
			continue
		var ftxt := str(frow.get("text", ""))
		var vstr := str(frow.get("_var_str", ""))
		var own_h := int(frow.get("_own_hits", 0))
		frow.erase("_var_str")
		frow.erase("_own_hits")
		var is_total := bool(frow.get("_total", false))
		frow.erase("_total")
		var use_h := total_hits if bool(hit_ctx.get("hits_locked", false)) else (own_h if own_h >= 2 else total_hits)
		if use_h >= 2 and not _prx("\\d+\\s*段").search(ftxt):
			if is_total:
				ftxt = _scale_formula_div(ftxt, use_h)
			if not ftxt.begins_with("每段 "):
				ftxt = "每段 " + ftxt
			ftxt += " · %d 段" % use_h
		elif use_h <= 1 and not _prx("\\d+\\s*段").search(ftxt):
			ftxt = _prx("^每段\\s+").sub(ftxt, "")
		if vstr != "" and not ftxt.contains("浮动"):
			ftxt += " · 浮动 ±%s" % vstr
		frow["text"] = ftxt
	# 4.52 治根：伤害行换成实际生效的倍率和段数
	if REAL_DAMAGE and is_active and role_key == "damage":
		_apply_real(kv_rows, formula_indices, attach_rows, obj, actor, str(hit_ctx.get("var", "")))
	attach_rows.append_array(XTianqiGearBookFx.skill_panel_rows(obj, actor))  # T960：穿戴影子兜帽／波动长袍／灾厄时同步展示附加规则
	if fukong and is_active:  # 代价并进「消耗」行
		var paid := cond_rows.filter(func(x): return str(x.label) == "代价")
		if not paid.is_empty():
			cond_rows = cond_rows.filter(func(x): return str(x.label) != "代价")
			var pay := "　".join(PackedStringArray(paid.map(func(x): return str(x.text).replace(" ", "").replace("（至少留1点）", "，至少留 1 点"))))
			var at := -1
			for i in kv_rows.size():
				if str(kv_rows[i].label) in ["消耗", "冷却"]:
					at = i
					break
			if at < 0:
				kv_rows.push_front({"label": "消耗", "text": pay, "color": XUiSkin.TEXT})
			elif str(kv_rows[at].label) == "冷却":
				kv_rows[at] = {"label": "消耗", "text": pay + "　冷却 " + str(kv_rows[at].text), "color": XUiSkin.TEXT}
			else:
				kv_rows[at]["text"] = str(kv_rows[at].text) + "　" + pay
		for i in kv_rows.size():  # 「至少留 1 点」自己占一行：接在后面手机上会折出孤字
			var keep := str(kv_rows[i].text).find("，至少留")
			if keep > 0:
				var tail := str(kv_rows[i].text).substr(keep + 1)
				kv_rows[i]["text"] = str(kv_rows[i].text).left(keep)
				kv_rows.insert(i + 1, {"label": kv_rows[i].label, "text": tail, "color": XUiSkin.TEXT})
				break
	# 4.55 启封面板覆写（用于极少数原版散文／特例招的精准文案，仅影响面板显示、不动数值与西游档）
	var pov: Dictionary = _ensure().get("panel_overrides", {}).get(str(sid), {})
	if not pov.is_empty():
		if pov.has("damage"):
			var keep_kv := []
			for kv in kv_rows:
				if str(kv.get("label", "")) != "伤害":
					keep_kv.append(kv)
			kv_rows = keep_kv
			for dline in (pov.damage as Array):
				kv_rows.append({"label": "伤害", "text": str(dline), "color": XUiSkin.TEXT})
			formula_indices = [kv_rows.size() - 1]
		if pov.has("cost"):  # 旧说明没写进消耗的代价
			var had := str(kv_rows[0].text) if not kv_rows.is_empty() and str(kv_rows[0].label) in ["消耗", "冷却"] else ""
			if had.contains(str(pov.cost)):
				had = had.replace(str(pov.cost), "").strip_edges()
			if had != "":
				had = "　" + ("冷却 " if str(kv_rows[0].label) == "冷却" else "") + had
				kv_rows.pop_front()
			kv_rows.push_front({"label": "消耗", "text": str(pov.cost) + had, "color": XUiSkin.TEXT})
		if pov.has("revive"):  # 旧说明把复活写成了治疗，或把别的句子当成复活
			kv_rows = kv_rows.filter(func(x): return not str(x.label) in ["治疗", "复活"])
			kv_rows.append({"label": "复活", "text": _fill(str(pov.revive), obj, actor), "color": XUiSkin.TEXT})
		if pov.has("attach"):
			attach_rows.clear()
			for aline in (pov.attach as Array):
				attach_rows.append({"label": "附加", "text": _fill(str(aline), obj, actor), "color": XUiSkin.TEXT_2, "_kind": 2})
		if pov.has("cond"):
			cond_rows.clear()
			for cline in (pov.cond as Array):
				cond_rows.append({"label": "条件", "text": _fill(str(cline), obj, actor), "color": XUiSkin.TEXT_2})
		if pov.get("detail_only", false):  # 旧说明里的解释已经不准，只留覆写写的
			detail_rows.clear()
		if pov.has("detail"):
			for detline in (pov.detail as Array):
				detail_rows.append({"text": _fill(str(detline), obj, actor), "color": XUiSkin.TEXT_2})
	# 4.6 兜底核对：伤害类主动招若 buckets 与 effect 都没抽到伤害行，则从 XTianqiSkills.spec 实读基础倍率，确保面板永远看得到倍率（P1-1）
	if is_active and role_key == "damage" and formula_indices.is_empty() and not pov.has("no_damage"):
		var fb := _fallback_damage_line(obj, actor, total_hits)
		if fb != "":
			kv_rows.append({"label": "伤害", "text": fb, "color": XUiSkin.TEXT})
	const NO_CRIT := ["不可暴击", "不暴击", "不会暴击", "不能暴击"]
	for ar in attach_rows:
		if str(ar.text).replace(" ", "") in NO_CRIT:
			ar["text"] = "不可暴击"
	if role_key != "damage":  # 不出伤的招，能不能暴击不用写
		attach_rows = attach_rows.filter(func(x): return str(x.text) != "不可暴击")
		extra_info.erase("不可暴击")
	for ex in extra_info:
		if attach_rows.any(func(x): return str(x.text) == str(ex)):
			continue
		attach_rows.append({"label": "附加", "text": str(ex), "color": XUiSkin.TEXT_2, "_kind": 2})
	# 状态行靠前（必挂 100% 在前、概率状态次之、其它附带规则在后），保持同组内原有顺序
	var has_once := ["每场一次", "每场限 1 次"].any(func(x): return cost_val.contains(x) or cd_val.contains(x))
	var sorted_attach := []
	for k_ord in ([-1] if fukong else [0, 1, 2]):  # 芙空／咩咩子照卡面先后（发生顺序）
		for item in attach_rows:
			if k_ord < 0 or int(item.get("_kind", 2)) == k_ord:
				var it_txt := str(item.get("text", "")).strip_edges()
				if it_txt == "":
					continue
				if has_once and _prx("^每场(?:战斗)?(?:只能用|限用?|限)? ?(?:一次|1 ?次)$").search(it_txt) != null:
					continue
				if has_main_rest and it_txt == "施放时选一名敌人作主目标":
					continue
				var clean_item: Dictionary = item.duplicate()
				clean_item.erase("_kind")
				sorted_attach.append(clean_item)
	if role_key != "damage":  # 只给盾的招，名目就叫「护盾」
		for sa in sorted_attach:
			var m_sh := _prx("^护盾[＝：:]\\s*").search(str(sa.text))
			if m_sh != null:
				sa["label"] = "护盾"
				sa["text"] = str(sa.text).substr(m_sh.get_end())
	var dmg_txt := " ".join(PackedStringArray(kv_rows.filter(func(x): return str(x.label) == "伤害").map(func(x): return str(x.text))))
	if pov.has("rows"):  # 定稿的整段行（里德六道一道一行、碎公式定稿）：原样摆，不拆行、不改语序
		detail_rows.clear()
		if (pov.rows as Array).any(func(r): return str(r.get("label", "")) == "伤害"):
			kv_rows = kv_rows.filter(func(x): return str(x.get("label", "")) != "伤害")
		for row in (pov.rows as Array):
			var rlbl := str(row.label)
			var rtxt := _fill(str(row.text), obj, actor)
			var hi := rtxt.begins_with("▶") or rlbl in ["伤害", "特质"]
			kv_rows.append({"label": rlbl, "text": rtxt, "color": XUiSkin.TEXT if hi else XUiSkin.TEXT_2, "verbatim": true})
	else:
		kv_rows.append_array(_tidy_rows(cond_rows + sorted_attach + trait_rows, dmg_txt, has_once))
	if fukong:  # 卡面里的「攻击」指物攻
		for kv in kv_rows:
			kv["text"] = _prx("(?<![物魔普反受追被次])攻击(?=\\s*[×+＋−\\-])").sub(str(kv.text), "物攻", true)
	# 5. 成长与本场
	for r in buckets.get("growth", []):
		var gt := _prx("^成长[：:]\\s*").sub(str(r.get("text", "")).strip_edges(), "").strip_edges()
		if gt != "":
			kv_rows.append({"label": "成长", "text": gt, "color": XUiSkin.UP})
	for r in buckets.get("now", []):
		var nt := str(r.get("text", "")).strip_edges()
		if nt != "":
			kv_rows.append({"label": "本场", "text": nt, "color": XUiSkin.GOLD_LIGHT})
	# 5.5 补充状态详述：若技能 effects 附带了含 <StateNote> 的专有状态且 detail_rows 尚未写清效果与数值，自动补入完整说明
	# 只剩「某状态：N 回合」的行没说清效果（回合数附加里已写），去掉，让位给状态说明
	detail_rows = detail_rows.filter(func(x): return _prx("^[^：]+：[\\d～ ]+回合$").search(str(x.get("text", ""))) == null)
	_append_state_details(obj, detail_rows)
	# 6. 连着几行同名目时，只第一行写名目，下面几行左边留空对齐；普通行统一补汉字与数字间半角空格；并标注各行状态对象（T957）
	var self_names := []
	for st_id in XTianqiSkills.spec(sid).get("self_states", []):
		var sn := str(XDB.rec("States", int(st_id)).get("name", "")).strip_edges()
		if sn != "" and not self_names.has(sn):
			self_names.append(sn)
	var prev_lbl := ""
	for kv in kv_rows:
		if not kv.has("spans") and not kv.get("verbatim", false):
			var kt := str(kv.get("text", ""))
			if kt != "":
				kv["text"] = _space_cjk_num(kt)
		var lbl := str(kv.get("label", ""))
		var full_lbl := lbl if lbl != "" else prev_lbl
		if not kv.has("state_target"):
			var kt2 := str(kv.get("text", ""))
			var st_tgt := XTianqiStateTip.TARGET_SELF if (not self_names.is_empty() and self_names.any(func(nm): return kt2.contains(str(nm)))) else XTianqiStateTip.skill_state_target(obj, 0, kt2, full_lbl)
			if st_tgt != "":
				kv["state_target"] = st_tgt
		if lbl != "" and lbl == prev_lbl:
			kv["label"] = ""
		else:
			prev_lbl = lbl
	# 7. 写回 sections 与 detail_sections（无内容栏目整栏不显示）
	if not kv_rows.is_empty():
		card["sections"] = [{"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "skill_kv", "kv_rows": kv_rows}]
	else:
		card["sections"] = []
	if not detail_rows.is_empty():
		var dsecs: Array = card.get("detail_sections", []).duplicate()
		dsecs.append({"title": "完整说明", "size": XUiSkin.FS_AUX_MAX, "tag": "detail", "rows": detail_rows})
		card["detail_sections"] = dsecs


## 条件／代价／附加收尾：超 30 字的按「；」再按「，」拆行；说过的话只留一遍
static func _tidy_rows(rows: Array, dmg_txt: String, has_once: bool) -> Array:
	var cut := []
	for r in rows:
		var parts := [str(r.text)]
		for sep in ["；", "，"]:
			var next := []
			for p in parts:
				if p.length() <= 30:
					next.append(p)
					continue
				var buf := ""
				for c in _split_top_level(p, sep):
					if buf != "" and (sep == "；" or buf.length() + c.length() + 1 > 30):
						next.append(buf)
						buf = ""
					buf += ("" if buf == "" else sep) + c
				next.append(buf)
			parts = next
		for p in parts:
			var one: Dictionary = r.duplicate()
			one["text"] = p
			cut.append(one)
	var all := cut.map(func(r): return str(r.text).replace(" ", ""))
	var out := []
	var seen := {}
	for i in cut.size():
		var t: String = all[i]
		if t == "" or seen.has(t):
			continue
		seen[t] = true
		if t in ["随机倍率", "半伤"] and (dmg_txt.contains("浮动") or all.has("已按半伤计") or all.has("已按半伤算") or all.has("已按50%折算") or all.has("已按50%计") or all.has("已按 50% 计")):
			continue
		if _prx("^每场(?:战斗)?(?:只能用|限用?|限)? ?(?:一次|1 ?次)$").search(t) != null and (has_once or all.slice(0, i).any(func(x): return _prx("^每场(?:战斗)?(?:只能用|限用?|限)? ?(?:一次|1 ?次)$").search(x) != null)):
			continue
		if _prx("^(?:此|该)技能(?:属于|为)[\\d\\-～~]+级?技能$").search(t) != null:
			continue
		out.append(cut[i])
	return out


## 覆写里的占位：{turns:状态} 回合、{state:状态} 状态效果、{hp}／{mp}／{tp} 这一招实际回复量、{revive} 复活后的生命、{dmg:技能} 那一招的倍率和段数。会变的数一律由数据填，不手写
static func _fill(text: String, obj: Dictionary, actor) -> String:
	if not text.contains("{"):
		return text
	var out := text.replace("{dive}", str(snappedf(XTianqiMiemiezi.COEF_BLACK_THORN * XTianqiMiemiezi.dive_mult(), 0.01)))  # 破棘灭尽旋飞刺／引爆的实际倍率（T838 开关）
	for m in _prx("\\{(turns|state):(\\d+)\\}").search_all(text):
		var st_id := int(m.get_string(2))
		var st := XDB.rec("States", st_id)
		out = out.replace(m.get_string(), XTianqiStateTip.turns_text(st).replace("~", "～") if m.get_string(1) == "turns" else _space_cjk_num(_norm_mult_and_ratio(_prx("\\s*-(?=\\d)").sub(XTianqiStateTip.effect_text(st, XTianqiStateTip.skill_state_target(obj, st_id, text)), " −", true))))
	for m in _prx("\\{approx:(\\d+)\\}").search_all(text):  # T898：非线性招式按当前角色实时算等价约数（换装自动变），无角色（图鉴／秘籍）写简短人话
		out = out.replace(m.get_string(), _approx_damage(int(m.get_string(1)), actor))
	for m in _prx("\\{dmg:(\\d+)\\}").search_all(text):  # 说到别的招时，写那一招的实际倍率和段数
		var other := XDB.rec("Skills", int(m.get_string(1)))
		out = out.replace(m.get_string(), _with_hits(str(real_formula(other, actor).get("main", "")), real_hits(other)))
	var heal := XTianqiSkillPeak.heal_mult(actor, obj) if actor is XActor else 1.0
	for k in {"hp": 11, "mp": 12, "tp": 13}:
		var v: float = float(XTianqiSkills.spec(int(obj.get("id", 0))).get("heal", {}).get("mhp_pct", 0.0)) * 100.0 * heal if k == "hp" else 0.0
		for e in obj.get("effects", []):
			if int(e.get("code", 0)) == int({"hp": 11, "mp": 12, "tp": 13}[k]):
				v += float(e.get("value1", 0.0)) * (100.0 * heal if k == "hp" else 100.0 if k == "mp" else 1.0)
		out = out.replace("{%s}" % k, _fmt_num2(v) + ("" if k == "tp" else "%"))
		if k == "hp" and out.contains("{revive}"):
			out = out.replace("{revive}", _fmt_num2(v + (XTianqiSkillPeak.revive_add(actor, obj) * 100.0 if actor is XActor else 0.0)) + "%")
	return out


## T898：全库 24 招「属性乘属性」与 8 招「属性乘暴击／命中／熟练」的实时等价约数（保留 1 位小数，换装自动更新；无 actor 时返回简短人话，不写算式）
static func _approx_damage(sid: int, actor) -> String:
	var has_a := actor is XActor
	# 1. 雷遁 4 招：(2000 + 双攻 * k) * (双攻 / div)
	const THUNDER := {7838: [20.0, 1000.0], 7839: [20.0, 800.0], 7840: [40.0, 1000.0], 7841: [40.0, 1000.0]}
	if THUNDER.has(sid):
		if not has_a:
			return "伤害随双攻成倍提升"
		var s := maxf(float(actor.atk) + float(actor.mat), 1.0)
		var cfg: Array = THUNDER[sid]
		var n := (2000.0 + s * float(cfg[0])) * (s / float(cfg[1])) / s
		return "约 双攻 ×%.1f" % n
	# 2. 风遁 4 招：每段 3000 + (敏捷 − 幸运) * k * (1000 + 敏捷 + 幸运) / 1000
	const WIND := {7842: [15.0, 5], 7843: [25.0, 3], 7844: [35.0, 5], 7845: [60.0, 2]}
	if WIND.has(sid):
		var cfg: Array = WIND[sid]
		var hits := int(cfg[1])
		if not has_a:
			return "每段伤害随敏捷高于幸运的差值成倍提升 · %d 段" % hits
		var agi := float(actor.agi)
		var luk := float(actor.luk)
		if agi <= luk:
			return "敏捷不高于幸运时伤害很低 · %d 段" % hits
		var v := 3000.0 + (agi - luk) * float(cfg[0]) * (1000.0 + agi + luk) / 1000.0
		return "每段约 敏捷 ×%.1f · %d 段" % [v / maxf(agi, 1.0), hits]
	# 3. 火遁 4 招（魔攻 × 当前魔法）与水遁 4 招（魔攻 × 最大魔法）
	const FIRE := {7826: [15.0, 1000.0], 7827: [25.0, 1500.0], 7828: [35.0, 1000.0], 7829: [35.0, 1000.0]}
	if FIRE.has(sid):
		if not has_a:
			return "伤害随魔攻与当前魔法成倍提升"
		var cfg: Array = FIRE[sid]
		var mat := maxf(float(actor.mat), 1.0)
		var v := 3000.0 + mat * float(cfg[0]) * (1.0 + float(actor.mp) / float(cfg[1]))
		return "约 魔攻 ×%.1f" % (v / mat)
	const WATER := {7834: [15.0, 1200.0], 7835: [15.0, 1500.0], 7836: [35.0, 1500.0], 7837: [100.0, 1000.0]}
	if WATER.has(sid):
		if not has_a:
			return "伤害随魔攻与最大魔法成倍提升"
		var cfg: Array = WATER[sid]
		var mat := maxf(float(actor.mat), 1.0)
		var v := 3000.0 + mat * float(cfg[0]) * (1.0 + float(actor.mmp) / float(cfg[1]))
		return "约 魔攻 ×%.1f" % (v / mat)
	# 4. 老版剑*非天 5 招（双攻 × 熟练度与暴击率；10483 含剑诀进度与等级倍率，无论有无角色都不给约数）
	if sid == 10483:
		return "伤害随双攻、暴击率与剑诀进度提升"
	const FEITIAN := {
		10073: [25.0, 1.5, 2, true],
		10074: [35.0, 2.0, 2, false],
		10075: [55.0, 3.0, 4, false],
		10076: [45.0, 2.5, 3, false],
	}
	if FEITIAN.has(sid):
		var cfg: Array = FEITIAN[sid]
		var hits := int(cfg[2])
		if not has_a:
			return "每段伤害随双攻、暴击率与熟练提升 · %d 段" % hits
		var atk := float(actor.atk)
		var mat := float(actor.mat)
		var s := maxf(atk + mat, 1.0)
		var ml := float(XSkillMastery.level(actor, sid))
		var mult := 1.0 + ml + float(actor.cri) * float(cfg[1])
		var v := (atk + mat) * float(cfg[0]) * mult if bool(cfg[3]) else (atk * float(cfg[0]) + mat * float(cfg[0]) * mult)
		return "约 双攻 ×%.1f" % (v / s) if hits == 1 else "每段约 双攻 ×%.1f · %d 段" % [v / s, hits]
	# 5. 老版三尊封神剑 3 招（双攻 × 命中率与暴击率）
	const SANZUN := {10086: 20.0, 10087: 30.0, 10088: 40.0}
	if SANZUN.has(sid):
		if not has_a:
			return "每段伤害随双攻、命中率与暴击率提升 · 4 段"
		var s := maxf(float(actor.atk) + float(actor.mat), 1.0)
		var v := (3000.0 + s * float(SANZUN[sid])) * (1.0 + float(actor.hit) * 2.0 + float(actor.cri) * 2.0)
		return "每段约 双攻 ×%.1f · 4 段" % (v / s)
	# 6. 万剑归一／二 7 招（物攻 × 双方敏捷，含目标敏捷故按 b.agi=0 算下限）
	const WANJIAN := {
		9917: [15.0, 12.0, false], 9918: [15.0, 36.0, false], 9919: [15.0, 12.0, false], 9920: [45.0, 12.0, false],
		9921: [15.0, 12.0, true], 9922: [15.0, 12.0, true], 9923: [15.0, 24.0, true],
	}
	if WANJIAN.has(sid):
		if not has_a:
			return "伤害随物攻与双方敏捷成倍提升"
		var cfg: Array = WANJIAN[sid]
		var atk := maxf(float(actor.atk), 1.0)
		var ml_mul := 1.0 + float(XSkillMastery.level(actor, sid)) if bool(cfg[2]) else 1.0
		var v := (3000.0 + atk * float(cfg[0])) * float(cfg[1]) * (1.0 + float(actor.agi) * 0.008) * ml_mul
		return "约 物攻 ×%.1f 起" % (v / atk)
	return ""


## 常见一眼即明的基础状态名（无需在完整说明里重复解释）
const _PLAIN_STATES := ["眩晕", "睡眠", "沉默", "中毒", "流血", "灼伤", "愤怒", "混乱", "魅惑", "冰冻", "石化", "失明", "嘲讽", "即死"]


## 为技能附加的状态（有 <StateNote> 的）补充效果和数值进完整说明（已写入的不重复）
static func _append_state_details(obj: Dictionary, detail_rows: Array) -> void:
	var effs = obj.get("effects", [])
	if not (effs is Array) or effs.is_empty():
		return
	var seen_names := {}
	for dr in detail_rows:
		var s := str(dr.get("text", ""))
		var idx := s.find("：")
		if idx > 0:
			seen_names[s.left(idx).strip_edges()] = true
	var sn_re := _prx("(?s)<StateNote>\\s*(.*?)\\s*</StateNote>")
	var seen_ids := {}
	for e in effs:
		if not (e is Dictionary) or int(e.get("code", 0)) != 21:
			continue
		var st_id := int(e.get("dataId", 0))
		if st_id <= 0 or seen_ids.has(st_id):
			continue
		seen_ids[st_id] = true
		var st := XDB.rec("States", st_id)
		if st.is_empty():
			continue
		var st_name := str(st.get("name", "")).strip_edges()
		if st_name == "" or st_name == "0" or seen_names.has(st_name) or _PLAIN_STATES.has(st_name):
			continue
		var note := str(st.get("note", ""))
		var m := sn_re.search(note)
		if m == null:
			continue
		var body := _prx("\\s+").sub(m.get_string(1).strip_edges(), " ", true)
		if XTianqiGearCard.state_fx_on():  # T946／T957：跟点开的状态弹窗读同一个函数、同一个对象，写这个状态当前实际改了什么，不抄原说明
			body = XTianqiStateTip.effect_text(st, XTianqiStateTip.skill_state_target(obj, st_id))
		if body == "":
			continue
		body = _space_cjk_num(_prx("([\\x{4e00}-\\x{9fff}])\\s*-(?=\\d)").sub(body, "$1 −", true))
		seen_names[st_name] = true
		var t_str := XTianqiStateTip.turns_text(st)  # 不会自己到期的状态不写回合数
		t_str = "（%s）" % t_str if t_str.contains("回合") and not body.contains("回合") else ""
		detail_rows.append({"text": "%s：%s%s" % [st_name, body, t_str], "color": XUiSkin.TEXT_2})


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


## 治根（T893 返修）：伤害行的倍率、段数直接从实际生效的公式（改写表 damage）和行动序列取，不再从旧说明的句子里摘。
## 关掉 REAL_DAMAGE 回到只摘旧说明。读不了的（公式写在角色模块里、条件段）返回空／0，照旧用旧说明那一行。
static var REAL_DAMAGE := true
## 云裳学了云丝展幅（10276）后，这四招波及其余敌人
const YUNSHANG_SPREAD := [10270, 10271, 10274, 10282]
const _STAT_NAME := {"atk": "物攻", "mat": "魔攻", "def": "物防", "mdf": "魔防", "agi": "敏捷", "luk": "幸运", "mhp": "最大生命", "mmp": "最大魔法"}


## 这一招公式的改写行：只认公式真由改写表／通用书表算的
static func _damage_spec(obj: Dictionary) -> Dictionary:
	var f := str(obj.get("damage", {}).get("formula", ""))
	var sid := int(obj.get("id", 0))
	var d = null
	if f.begins_with("XTianqiSkills.formula("):
		d = XTianqiSkills.spec(sid).get("damage")
	elif f.begins_with("XTianqiGeneralBooks.formula("):
		d = XTianqiGeneralBooks.spec(sid).get("damage")
	return d if d is Dictionary else {}


## 每段打多少：{main, rest}（rest 只有主副分算的招有）；算不出为空字典
static func real_formula(obj: Dictionary, actor) -> Dictionary:
	if str(obj.get("damage", {}).get("formula", "")).begins_with("XTianqiFukong("):  # 芙空、咩咩子的倍率在自己模块里，直接问它
		if not actor is XActor or actor.atk <= 0:
			return {}
		var per := XTianqiFukong.formula(actor, null, obj) / float(actor.atk) / XTianqiSkills.level_scale(actor)
		if per <= 0.0:
			return {}
		var grow := XSkillMastery.damage(obj, actor, 1000.0) / 1000.0 if XTianqiSkillText.on() else 1.0
		var got := {"main": "物攻 ×%s" % _fmt_num2(per * grow)}
		var sub := XTianqiFukong.sub_coef_of(int(obj.get("id", 0)))
		if sub > 0.0 and int(obj.get("scope", 0)) == 2:
			got["rest"] = "物攻 ×%s" % _fmt_num2(sub * grow)
		return got
	var d := _damage_spec(obj)
	if d.is_empty() or d.has("flat"):
		return {}
	var k := float(d.get("coef_pct", 0.0)) / 100.0 if d.has("coef_pct") else float(d.get("coef", 0.0))
	var lv := XSkillMastery.damage(obj, actor, 1000.0) / 1000.0 if actor is XActor and XTianqiSkillText.on() else 1.0
	var tail := ""
	for c in d.get("conds", []):
		if str(c.get("if", "")) == "always" and not c.has("need") and not c.has("need_skill") and not c.has("skills"):
			lv *= float(c.get("mult", 1.0))
		elif str(c.get("if", "")) == "self_mp_frac":
			tail = "×耗掉的魔法比例"
	if k <= 0.0:
		return {}
	lv /= XTianqiSkills.cap_hits(d, obj)  # 合计由模块平分到各段的，写每段
	var book := str(obj.damage.formula).begins_with("XTianqiGeneralBooks.")
	var out := {"main": _formula_text(d, k * lv, book)}
	if out.main == "":
		return {}
	out.main += tail
	if d.has("sub_coef") and int(obj.get("scope", 0)) == 2:
		out["rest"] = _formula_text(d, float(d.sub_coef) * lv, book) + tail
	return out


static func _formula_text(d: Dictionary, k: float, book := false) -> String:
	var stats: Dictionary = d.get("stats", {"atk": 1})
	var tops: Array = d.get("max_of", [])
	var fold := XTianqiBase.fold_rates(stats, tops) if XTianqiBase.on() and not book else {}  # 通用书公式不折算副属性
	var parts := []
	for s in _STAT_NAME:
		var w := float(stats.get(s, 0.0)) * float(fold.get(s, 1.0)) * k
		if w <= 0.0:
			continue
		parts.append("%s %s%%" % [_STAT_NAME[s], _fmt_num2(w * 100.0)] if s in ["mhp", "mmp"] else "%s ×%s" % [_STAT_NAME[s], _fmt_num2(w)])
	if not tops.is_empty():
		var names := []
		for s in tops:
			var r := float(fold.get(str(s), 1.0))
			names.append(str(_STAT_NAME[str(s)]) + ("" if is_equal_approx(r, 1.0) else " ×" + _fmt_num2(r)))
		parts.append("%s取高 ×%s" % ["、".join(PackedStringArray(names)), _fmt_num2(k)])
	return " ＋ ".join(PackedStringArray(parts))


## 实际打几段（随机招是总段数）
## 冷却几回合：战斗里付冷却时读的同一个标记（XBattler.pay_cooldown）；没有为 0
const ONCE_COOLDOWN := 99  # 冷却写到 99 的就是每场一次


static func real_cooldown(obj: Dictionary) -> int:
	var cd = obj.get("meta", {}).get("Cooldown")
	return 0 if cd == null or XBattler.cooldown_bypass(int(obj.get("id", 0))) else int(str(cd).to_float())


static func real_hits(obj: Dictionary, actor = null) -> int:
	return int(_hits_of(obj, actor).get("main", 0))


## 主目标、其余各打几段 {main, rest}：数行动序列里必定执行的 ACTION EFFECT，TARGET 段只算主目标、整队段两边都算；
## 没有序列按 repeats。模块自己把合计分到各段的按 cap_hits。条件段按条件不成立数（传 actor 且启封装备配技生效时，已穿戴装备的条件段实时计入）；另指目标的数不准，返回空
static func _hits_of(obj: Dictionary, actor = null) -> Dictionary:
	obj = XRaven.project(actor, obj)  # 冥羽连葬：神话形态中 3 段，和实战、估伤同一个数
	var fixed := _panel_hits(int(obj.get("id", 0)))
	if fixed.has("main"):
		return {"main": int(fixed.main), "rest": int(fixed.get("rest", 0)), "split": bool(fixed.get("split", false)), "rest_rate": int(fixed.get("rest_rate", 0))}
	var scope := int(obj.get("scope", 0))
	var cap := int(XTianqiSkills.cap_hits(_damage_spec(obj), obj))
	if cap > 1:
		return {"main": cap, "rest": cap if scope == 2 else 0}
	var n := 0
	var rest := 0
	var equip_on := actor is XActor and XTianqiGearBookFx.on()
	var eq_rx: RegEx = _prx("^IF USER\\.HAS(ARMOR|WEAPON)\\(\\$DATA(?:ARMORS|WEAPONS)\\[(\\d+)\\]\\)$") if equip_on else null
	if XActionSequence.has_sequence(obj):
		for ph in obj.yepSeq:
			var skip := []  # 每层条件：这一支要不要跳过
			for c in obj.yepSeq[ph]:
				var nm := str(c[0]).strip_edges().to_upper()
				if nm.begins_with("IF "):
					var skp := true
					if equip_on:
						var em := eq_rx.search(nm)
						if em != null and actor.has_base_equip(em.get_string(1).to_lower(), int(em.get_string(2))):
							skp = false
					skip.append(skp)
				elif nm == "ELSE" and not skip.is_empty():
					skip[-1] = not bool(skip[-1])
				elif nm == "END":
					skip.pop_back()
				elif nm == "ACTION EFFECT" and not skip.has(true):
					var who := str(c[1][0]).strip_edges().to_upper() if c.size() > 1 and not (c[1] as Array).is_empty() else ""
					if who in ["", "TARGET", "TARGETS"] or scope == 2:
						n += 1
					elif scope == 1 and who in _SEQ_ALL_ENEMIES:
						n += 1
						rest += 1
					elif scope == 1 and who in ["NOT FOCUS", "NONPARTICIPANTS"]:
						rest += 1
					else:
						return {}
	else:
		n = maxi(1, int(obj.get("repeats", 1)))
	return {"main": n * (scope - 2) if scope in [3, 4, 5, 6] else n, "rest": n if scope == 2 else rest}


## 段数由角色模块或条件段决定、表里数不出来的招：{main, rest, split 公式是合计、按段均分, rest_rate 其余各吃几成（%）}，写在 skill_categories.json 的 panel_hits；
## 数对不对由 xiyou_tianqi_card_cast 每轮实放核
static func _panel_hits(sid: int) -> Dictionary:
	return _ensure().get("panel_hits", {}).get(str(sid), {})


## 把旧说明摘出来的伤害行换成实际值：倍率按 real_formula、段数按 real_hits；主目标／其余分行，行尾浮动照旧。
## 摘错成伤害的说明句（没有倍率）挪去附加
static func _apply_real(kv_rows: Array, idx: Array[int], attach_rows: Array, obj: Dictionary, actor, wave := "") -> void:
	var sid := int(obj.get("id", 0))
	var from := int(_ensure().get("panel_cast", {}).get(str(sid), 0))
	if from > 0:  # 自己不出伤、由公共事件或变招放出另一招的：读那一招
		obj = XDB.rec("Skills", from)
	var f := real_formula(obj, actor)
	var got := _hits_of(obj, actor)
	var hits := int(got.get("main", 0))
	var rest_hits := int(got.get("rest", 0))
	if got.get("split", false) and not f.is_empty():
		f["main"] = _scale_formula_div(str(f.main), hits)
	if not f.is_empty() and not f.has("rest") and rest_hits > 0 and scope_key(obj, actor) == "single_and_all":
		f["rest"] = f.main  # 单体招里另有整队一段：其余敌人按同一公式挨
	var rows := []
	for i in idx:
		if str(kv_rows[i].get("label", "")) == "伤害":
			rows.append(kv_rows[i])
	if not f.is_empty():
		for r in rows.duplicate():
			if _prx("[×%]|取高|一半").search(str(r.text)) == null and not str(r.text).begins_with("其余"):
				var note := _prx(" · \\d+ 段$").sub(_prx("^每段\\s*").sub(str(r.text), ""), "")
				attach_rows.append({"label": "附加", "text": _tidy_prose(note), "color": XUiSkin.TEXT_2, "_kind": 2})
				rows.erase(r)
				kv_rows.erase(r)
				idx.clear()
	if rows.is_empty():
		if f.is_empty():
			return
		rows.append({"label": "伤害", "text": f.main, "color": XUiSkin.TEXT})
		kv_rows.append(rows[0])
	idx.clear()
	idx.append(kv_rows.find(rows[0]))
	var has_rest := false
	for r in rows:
		var m := _prx("^(主目标 |其余 |起手 |随机一名敌人 )?(?:每段\\s*)?(.*?)(?: · (\\d+) 段)?( · 浮动 ±[\\d.]+%)?$").search(str(r.text))
		var head := m.get_string(1)
		var body := m.get_string(2)
		var n := int(m.get_string(3))
		if head == "其余 ":
			has_rest = true
			if f.has("rest"):
				body = str(f.rest)
			if int(got.get("rest_rate", 0)) > 0:
				body = "各吃 %d%%" % int(got.rest_rate)
			n = rest_hits if rest_hits > 0 else n
			if _prx("^(?:各吃|按|承受|为主目标|一半)").search(body) != null:
				n = 0
		elif r == rows[0]:
			if not f.is_empty():
				body = str(f.main)
			if hits > 0:
				n = hits
		r["text"] = head + _with_hits(body, n) + (m.get_string(4) if m.get_string(4) != "" or wave == "" else " · 浮动 ±" + wave)
	if f.has("rest") and not has_rest:
		var first: Dictionary = rows[0]
		first["text"] = "主目标 " + str(first.text)
		kv_rows.insert(kv_rows.find(first) + 1, {"label": "伤害", "text": "其余 " + _with_hits(str(f.rest), rest_hits) + ("" if wave == "" else " · 浮动 ±" + wave), "color": XUiSkin.TEXT})
	elif not has_rest and sid in YUNSHANG_SPREAD and scope_key(obj, actor) == "all":
		kv_rows[idx[0]]["text"] = "主目标 " + str(kv_rows[idx[0]].text)
		kv_rows.insert(idx[0] + 1, {"label": "伤害", "text": "其余 各吃 %s%%" % _fmt_num2(XYunshang._spread_rate(actor) * 100.0), "color": XUiSkin.TEXT})


static func _with_hits(expr: String, hits: int) -> String:
	return "每段 %s · %d 段" % [expr, hits] if hits >= 2 else expr


## P1-1 兜底：若伤害类主动招未在 buckets/effect 抽出伤害行，直接从实际公式出一行，绝不漏倍率
static func _fallback_damage_line(obj: Dictionary, actor, total_hits: int) -> String:
	var f := real_formula(obj, actor)
	return "" if f.is_empty() else _with_hits(str(f.main), maxi(real_hits(obj, actor), total_hits))
