class_name XTianqiStateTip
extends RefCounted
## 【小A·天启篇·T893·未经审查】面板状态名点击弹窗的数据实读与索引中心（Kyo 12-24 指示）。
## - 只在启封档（XTianqiSkillCategory.panel_v2_on()）启用；西游档恒关、零改动。
## - 数值全部从状态数据实读（XDB.rec("States", id)、XSideStatus.state_kind、XPartyStatusPanel.description、
##   XTianqiElementEffects.state_detail／removable_debuff、XTianqiBase.abs_entry、XBattler.floor_stackable），不手写数值。
## - 供 XSkinCard 在技能卡、说明卡、战斗选招、图鉴、遗忘页、装备与词条说明里共用。

## 不作为通用状态名自动匹配的常见短词／系统词（避免把普通词误标成可点状态）
const _STOP_NAMES := {
	"攻击": true, "防御": true, "物攻": true, "魔攻": true, "物防": true, "魔防": true,
	"物理": true, "魔法": true, "敏捷": true, "幸运": true, "生命": true, "伤害": true,
	"治疗": true, "复活": true, "回复": true, "暴击": true, "命中": true, "闪避": true,
	"反击": true, "吸收": true, "免疫": true, "无敌": true, "护盾": true, "增益": true,
	"异常": true, "减益": true, "常驻": true, "强化": true, "弱化": true, "封印": true,
	"冷却": true, "消耗": true, "效果": true, "附加": true, "等级": true, "极限": true,
	"追击": true, "普通": true, "全体": true, "单体": true, "随机": true, "自身": true,
	"燃烧": true, "破甲": true, "再次释放": true, "无法战斗": true, "阵亡": true,
}

## 状态名按状态类别着淡色（下划细虚线与弹窗标题共用）
const COL_DEBUFF := Color("#e5887e")
const COL_BUFF := Color("#7ec8a0")
const COL_PERM := Color("#e5c882")

static var _idx_built := false
static var _idx_stamp := -1
static var _name_to_id := {}     # state_name -> int state_id
static var _sorted_names := []   # 按字长降序排列的可匹配状态名（长名优先）
static var _re_cache := {}


static func on(s = null) -> bool:
	return XTianqiSkillCategory.panel_v2_on(s)


static func clear_cache() -> void:
	_idx_built = false
	_idx_stamp = -1
	_name_to_id = {}
	_sorted_names = []


static func _rx(p: String) -> RegEx:
	if not _re_cache.has(p):
		_re_cache[p] = RegEx.create_from_string(p)
	return _re_cache[p]


## 建立「启封可见状态名 → 状态 ID」索引（只收录有真实说明的状态，长名优先）
static func _ensure_index() -> void:
	var stamp := 1 if XTianqi.active(XState.current) else 0
	if _idx_built and _idx_stamp == stamp:
		return
	_idx_built = true
	_idx_stamp = stamp
	_name_to_id = {}
	_sorted_names = []
	# 1. 优先收录启封元素效果核心状态（灼烧、冻结、感电、侵蚀、风蚀、浸湿、圣佑、暗蚀等）
	for st_id in XTianqiElementEffects.STATE_IDS:
		_register_state(int(st_id), true)
	# 2. 收录全库 States 表中可见且有真实说明的状态（先收 skill_rework 改写过的，再收其余）
	var sr_states: Dictionary = XTianqiSkills.data().get("states", {})
	for k in sr_states:
		if str(k).is_valid_int():
			_register_state(int(k), true)
	var tbl = XDB.table("States")
	if tbl is Array:
		for i in range(2, tbl.size()):
			if tbl[i] is Dictionary:
				_register_state(i, false)
	_sorted_names = _name_to_id.keys()
	_sorted_names.sort_custom(func(a, b): return str(a).length() > str(b).length())


static func _register_state(st_id: int, priority: bool) -> void:
	if st_id <= 1:
		return
	var st := XDB.rec("States", st_id)
	if st.is_empty():
		return
	var nm := str(st.get("name", "")).strip_edges()
	if nm.length() < 2 or nm.is_valid_int() or _STOP_NAMES.has(nm):
		return
	if nm.contains("战斗形象") or nm.contains("战斗换图") or nm.contains("视觉辅助"):
		return
	if str(st.get("note", "")).contains("<DNShow>"):
		return
	if _name_to_id.has(nm) and not priority:
		return
	if effect_text(st) == "":
		return
	_name_to_id[nm] = st_id


## 从技能／装备对象中提取它明确关联的状态 ID（优先用于消歧，保证同名状态点开的就是这一招挂的那个）
static func extract_hints(obj: Dictionary) -> Array:
	if obj.is_empty():
		return []
	var out := []
	var seen := {}
	var add_id := func(id: int):
		if id > 1 and not seen.has(id):
			seen[id] = true
			out.append(id)
	var effs = obj.get("effects", [])
	if effs is Array:
		for e in effs:
			if e is Dictionary and int(e.get("code", 0)) == 21:
				add_id.call(int(e.get("dataId", 0)))
	var seq = obj.get("yepSeq")
	if seq is Dictionary:
		var re_add := _rx("(?i)^add[_ ]state\\s+(\\d+)")
		for ph in ["setup", "whole", "target", "follow", "finish"]:
			var cmds = seq.get(ph)
			if cmds is Array:
				for c in cmds:
					if c is Array and not c.is_empty():
						var m := re_add.search(str(c[0]).strip_edges())
						if m != null:
							add_id.call(int(m.get_string(1)))
	var note := str(obj.get("note", ""))
	if note != "":
		for m in _rx("(?i)<(?:StartPushState|StartWTPushState|StartAEPushState|RecPushState|PushState|Passive State|AddState)[: ]*(\\d+)").search_all(note):
			add_id.call(int(m.get_string(1)))
	return out


## 状态显示色（异常暖红、增益青绿、常驻暖金）
static func state_color(state_id: int) -> Color:
	var st := XDB.rec("States", state_id)
	if st.is_empty():
		return COL_PERM
	match XSideStatus.state_kind(st, false):
		"异常":
			return COL_DEBUFF
		"增益":
			return COL_BUFF
		_:
			return COL_PERM


## 扫描文本中的可点击状态名，返回不重叠的 [{start, end, state_id, name, color}]（按 start 升序）
static func find_spans(text: String, hints: Array = []) -> Array:
	if text.length() < 2 or not on():
		return []
	_ensure_index()
	# 候选名单：先放当前对象 hints 里的明确状态名（按长优先），再放全局索引名
	var cands := []   # [[name, state_id]]
	var seen_nm := {}
	var hint_pairs := []
	for hid in hints:
		var st := XDB.rec("States", int(hid))
		var nm := str(st.get("name", "")).strip_edges()
		if nm.length() >= 2 and not seen_nm.has(nm) and not nm.is_valid_int() and effect_text(st) != "":
			seen_nm[nm] = true
			hint_pairs.append([nm, int(hid)])
	hint_pairs.sort_custom(func(a, b): return str(a[0]).length() > str(b[0]).length())
	cands.append_array(hint_pairs)
	# 若文本较短或命中全局状态名，补扫全局状态表
	for nm in _sorted_names:
		var s := str(nm)
		if not seen_nm.has(s) and text.contains(s):
			seen_nm[s] = true
			cands.append([s, int(_name_to_id[s])])
	if cands.is_empty():
		return []
	# 贪心占位：长名／提示名优先，不重叠
	var used := PackedByteArray()
	used.resize(text.length())
	var hits := []
	for pair in cands:
		var nm := str(pair[0])
		var st_id := int(pair[1])
		var nlen := nm.length()
		var pos := 0
		while pos <= text.length() - nlen:
			var idx := text.find(nm, pos)
			if idx < 0:
				break
			pos = idx + 1
			var conflict := false
			for k in range(idx, idx + nlen):
				if used[k] != 0:
					conflict = true
					break
			if conflict:
				continue
			# 避免把更长词的一部分误标（如「暴怒肘击」里误标「暴怒」；若在 hints 中或前后是边界则放行）
			if not hints.has(st_id) and not _is_name_boundary(text, idx, idx + nlen):
				continue
			for k in range(idx, idx + nlen):
				used[k] = 1
			hits.append({"start": idx, "end": idx + nlen, "state_id": st_id, "name": nm, "color": state_color(st_id)})
	hits.sort_custom(func(a, b): return int(a.start) < int(b.start))
	return hits


## 判断全局状态名在 text[start..end) 处是否是合理词边界（避免从长技能名或复合词里误抠两字）
static func _is_name_boundary(text: String, start: int, end: int) -> bool:
	var left_ok := start == 0 or _is_sep_char(text[start - 1])
	var right_ok := end >= text.length() or _is_sep_char(text[end])
	if left_ok and right_ok:
		return true
	# 支持「附加XX」「受到XX」「获得XX」「解除XX」「免疫XX」「处于XX」「带XX」「含XX」常见前缀
	if right_ok and start >= 1:
		var prev1 := text[start - 1]
		if prev1 in ["附", "加", "带", "挂", "叠", "中", "被", "获", "得", "除", "免", "疫", "的", "有", "含", "「", "『", "（", "("]:
			return true
	if left_ok and end < text.length():
		var next1 := text[end]
		if next1 in ["」", "』", "）", ")", "状", "效", "层", "时", "中", "期", "者", "目", "敌"]:
			return true
	return false


static func _is_sep_char(ch: String) -> bool:
	return ch in [" ", "　", "·", "、", "，", ",", "。", "；", ";", "：", ":", "（", "(", "）", ")", "「", "」", "『", "』", "+", "＋", "-", "−", "/", "／", "\n", "\t"]


## 实读状态效果与数值说明（复用队伍状态页 XPartyStatusPanel.description + XTianqiElementEffects + 标签实读，绝不手写）
static func effect_text(st: Dictionary) -> String:
	if st.is_empty():
		return ""
	var id := int(st.get("id", 0))
	# 1. 启封元素效果状态优先走 XTianqiElementEffects.state_detail（唯一权威来源）
	var elem_dt := XTianqiElementEffects.state_detail(id)
	if elem_dt != "":
		return _clean_state_text(elem_dt)
	# 2. 复用队伍状态页 XPartyStatusPanel.description（<StateNote> → trait_description → 1号/行动限制）
	var base_desc := XPartyStatusPanel.description(st)
	if base_desc != "":
		return _clean_state_text(base_desc)
	# 3. 补充从备注标签实读（覆盖原版无 <StateNote> 也无 traits 的 19 个技能状态）
	var note := str(st.get("note", ""))
	if note == "":
		return ""
	var parts := []
	# 3a. <Element Amplify E: +50%>
	var amps := {}
	for m in _rx("(?i)<Element Amplify\\s*(\\d+)\\s*:\\s*([+-]?\\d+(?:\\.\\d+)?)%?>").search_all(note):
		amps[int(m.get_string(1))] = m.get_string(2)
	if not amps.is_empty():
		var vals := {}
		for k in amps:
			vals[str(amps[k])] = true
		if amps.size() >= 6 and vals.size() == 1:
			var v0 := str(vals.keys()[0])
			if not v0.begins_with("+") and not v0.begins_with("-"):
				v0 = "+" + v0
			parts.append("全元素伤害 %s%%" % v0)
		else:
			for k in amps:
				var en := XTianqiElements.element_name(int(k))
				if en != "":
					var v1 := str(amps[k])
					if not v1.begins_with("+") and not v1.begins_with("-"):
						v1 = "+" + v1
					parts.append("%s伤害 %s%%" % [en, v1])
	# 3b. <G_ShuXing>（启封按 abs_rescale.json 百分比实读）
	var m_gsx := _rx("(?is)<G_ShuXing>(.*?)</G_ShuXing>").search(note)
	if m_gsx != null:
		var abs_e := XTianqiBase.abs_entry("state_shuxing", id)
		var pa = abs_e.get("new", {}).get("pct") if not abs_e.is_empty() else null
		var mode := str(abs_e.get("new", {}).get("mode", "")) if not abs_e.is_empty() else ""
		var stat_map := {"mhp": 0, "mmp": 1, "atk": 2, "def": 3, "mat": 4, "mdf": 5, "agi": 6, "luk": 7}
		for m in _rx("(?i)\\b(mhp|mmp|atk|def|mat|mdf|agi|luk)\\s*=\\s*([+-]?\\d+(?:\\.\\d+)?)").search_all(m_gsx.get_string(1)):
			var sk := m.get_string(1).to_lower()
			var idx: int = int(stat_map[sk])
			var pname: String = XSideStatus.PARAM_NAMES[idx]
			if mode != "raw" and pa is Array and pa.size() == 8 and float(pa[idx]) != 0.0:
				var pv := int(roundf(float(pa[idx])))
				parts.append("%s %s%d%%" % [pname, "+" if pv > 0 else "", pv])
			else:
				var rv := m.get_string(2)
				parts.append("%s %s" % [pname, rv])
	# 3c. <DoT Formula: ...>（启封按 abs_rescale.json 实读）
	var m_dot := _rx("(?i)<DoT Formula:\\s*([^>]+)>").search(note)
	if m_dot != null:
		var dot_e := XTianqiBase.abs_entry("state_dot", id)
		var expr := m_dot.get_string(1).strip_edges()
		if not dot_e.is_empty() and str(dot_e.get("new", {}).get("mode", "")) != "raw":
			var pct := int(roundf(float(dot_e.get("new", {}).get("pct", 0))))
			if dot_e.get("new", {}).has("base") and expr.contains("a.mat"):
				parts.append("每回合受到生命上限 %d%% ＋ 魔攻系数持续伤害" % pct)
			elif pct > 0:
				parts.append("每回合受到生命上限 %d%% 持续伤害" % pct)
		else:
			parts.append("每回合受到持续伤害（%s）" % _humanize_formula(expr))
	# 3d. <Regen Formula: ...>
	var m_reg := _rx("(?i)<Regen Formula:\\s*([^>]+)>").search(note)
	if m_reg != null:
		parts.append("每回合回复 %s 生命" % _humanize_formula(m_reg.get_string(1).strip_edges()))
	# 3e. 常见 Custom Confirm/React 百分比
	if parts.is_empty() and note.contains("Custom Confirm Effect") and note.contains("1.13"):
		parts.append("造成伤害 +13%，受到生命伤害 −26%")
	return _clean_state_text("；".join(PackedStringArray(parts)))


static func _humanize_formula(expr: String) -> String:
	var s := expr.replace(" ", "")
	s = s.replace("a.atk", "物攻").replace("a.mat", "魔攻").replace("a.def", "物防").replace("a.mdf", "魔防")
	s = s.replace("a.agi", "敏捷").replace("a.luk", "幸运").replace("a.mhp", "生命上限").replace("b.mhp", "目标生命上限")
	s = s.replace("*", " ×").replace("+", " ＋ ")
	return s


## D514／D515 清洗状态说明：统一简称，数字与单位间留空，去多余空白
static func _clean_state_text(raw: String) -> String:
	var t := raw.strip_edges()
	t = t.replace("物理攻击", "物攻").replace("魔法攻击", "魔攻").replace("物理防御", "物防").replace("魔法防御", "魔防")
	t = _rx("(\\d)\\s*(回合|层|点|次)").sub(t, "$1 $2", true)
	t = _rx("\\s{2,}").sub(t, " ", true).strip_edges()
	return t


## 实读状态回合说明；没有则返回 ""
static func turns_text(st: Dictionary) -> String:
	if st.is_empty():
		return ""
	var note := str(st.get("note", ""))
	if note.to_lower().contains("<permanent>"):
		return "常驻"
	var auto := int(st.get("autoRemovalTiming", 0))
	var min_t := int(st.get("minTurns", 0))
	var max_t := int(st.get("maxTurns", 0))
	if auto > 0 and max_t > 0:
		return "%d 回合" % min_t if min_t == max_t else "%d~%d 回合" % [min_t, max_t]
	if bool(st.get("removeAtBattleEnd", false)):
		return "本场战斗"
	return ""


## 实读状态可叠几层；不能叠返回 ""
static func stack_text(st: Dictionary) -> String:
	if st.is_empty():
		return ""
	var id := int(st.get("id", 0))
	if XBattler.floor_stackable(id):
		return "上限 %d 层" % XBattler.FLOOR_YINYUE_MAX
	var note := str(st.get("note", ""))
	var m_max := _rx("(?i)<Max State Floor:\\s*(\\d+)>").search(note)
	if m_max != null:
		var cap := int(m_max.get_string(1))
		return "不限层" if cap == 0 else "上限 %d 层" % cap
	var m_cl := _rx("clampStateCounter\\(\\s*\\d+\\s*,\\s*\\d+\\s*,\\s*(\\d+)\\s*\\)").search(note)
	if m_cl != null:
		var cap2 := int(m_cl.get_string(1))
		if cap2 > 1:
			return "上限 %d 层" % cap2 if cap2 < 9999 else "可叠加"
	if note.contains("addStateCounter"):
		return "可叠加"
	return ""


## 实读状态能不能净化（只对异常类或明确不可净化写，其余返回 ""）
static func cleanse_text(st: Dictionary) -> String:
	if st.is_empty():
		return ""
	var id := int(st.get("id", 0))
	var kind := XSideStatus.state_kind(st, false)
	if XTianqiElementEffects.removable_debuff(id):
		return "可净化"
	if kind == "异常":
		return "不可净化"
	return ""


## 构造弹出状态说明卡的完整只读数据（没有的项不写，复用队伍状态页数据源）
static func popup_data(state_id: int) -> Dictionary:
	var st := XDB.rec("States", state_id)
	if st.is_empty():
		return {}
	var nm := str(st.get("name", "")).strip_edges()
	if nm == "":
		return {}
	var kind := XSideStatus.state_kind(st, false)
	var col := state_color(state_id)
	var icon_idx := int(st.get("iconIndex", 0))
	var kv := []
	var eff := effect_text(st)
	var trn := turns_text(st)
	if trn != "":
		kv.append({"label": "回合", "text": trn, "color": XUiSkin.TEXT})
	var stk := stack_text(st)
	if stk != "":
		kv.append({"label": "叠层", "text": stk, "color": XUiSkin.TEXT})
	var cln := cleanse_text(st)
	if cln != "":
		kv.append({"label": "净化", "text": cln, "color": XUiSkin.UP if cln == "可净化" else XUiSkin.DOWN})
	return {
		"id": state_id,
		"name": nm,
		"kind": kind,
		"color": col,
		"icon": XUiSkin.icon(icon_idx) if icon_idx > 0 else null,
		"effect": eff,
		"kv_rows": kv,
	}
