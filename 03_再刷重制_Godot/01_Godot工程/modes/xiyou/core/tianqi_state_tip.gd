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

## P3-1：面板沿用的别名 → 真实状态 ID（只在状态本身有实读说明时生效，不写死数值）
const _STATE_ALIASES := {
	"佛灯照耀": 47,
	"紫罗兰之力": 119,
	"超越": 195,
	"留步画饼": 848,
}

const MARK_STATE := 1067  # 戮仙印记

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
	var trs = obj.get("traits", [])
	if trs is Array:
		for tr in trs:
			if tr is Dictionary and int(tr.get("code", 0)) == 32:
				add_id.call(int(tr.get("dataId", 0)))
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
		for m2 in _rx("(?i)addState\\(\\s*(\\d+)\\s*\\)").search_all(note):
			add_id.call(int(m2.get_string(1)))
	var sid := int(obj.get("id", 0))
	if sid > 0 and obj.has("stypeId"):
		var sp := XTianqiSkills.spec(sid)
		for st_id in sp.get("self_states", []):
			add_id.call(int(st_id))
	return out


## 状态族名归一（去掉末尾罗马数字／级别尾号，并归一 灼烧＝灼伤，供 P2-1 本招同族优先匹配）
static func _state_family(nm: String) -> String:
	var s := nm.strip_edges()
	s = _rx("(?:MAX|EX|VIII|VII|VI|IV|III|II|IX|I|V|X|\\d+)$").sub(s, "").strip_edges()
	s = s.replace("灼烧", "灼伤")
	return s


## 从状态词紧随其后的同行片段中提取本招写明的回合数（如「停滞　3 回合」「碎甲（…3回合）」），供 P2-2 优先展示本招回合
static func _extract_inline_turns(text: String, end_pos: int) -> String:
	var tail := text.substr(end_pos)
	var nl := tail.find("\n")
	if nl >= 0:
		tail = tail.left(nl)
	# 1. 标准同行「[　][几率%][　]N 回合」
	var m1 := _rx("^[」』）)\\s　]*(?:\\d+(?:\\.\\d+)?%[\\s　]+)?(\\d+(?:[~～\\-]\\d+)?)\\s*回合").search(tail)
	if m1 != null:
		return "%s 回合" % m1.get_string(1)
	# 2. 括号内「（……[持续]N回合）」
	var m2 := _rx("^[」』\\s　]*[（(][^）)]*?(?:持续)?\\s*(\\d+(?:[~～\\-]\\d+)?)\\s*回合[^）)]*[）)]").search(tail)
	if m2 != null:
		return "%s 回合" % m2.get_string(1)
	return ""


## 扫描文本中的可点击状态名，返回不重叠的 [{start, end, state_id, name, color, turns_override}]（按 start 升序）
## P2-1：先在本招 hints 中按精确名 → 去等级尾号基名／灼烧＝灼伤匹配；本招有同族状态时绝不走全局同名兜底。
static func find_spans(text: String, hints: Array = []) -> Array:
	if text.length() < 2 or not on():
		return []
	_ensure_index()
	# 1. 优先收集当前对象 hints 里的明确状态名、去尾号基名与灼烧/灼伤等价名
	var cands := []   # [[match_name, state_id, is_hint]]
	var seen_nm := {}
	var hint_families := {}
	var hint_exact := []
	var hint_base := []
	for hid in hints:
		var id := int(hid)
		var st := XDB.rec("States", id)
		var nm := str(st.get("name", "")).strip_edges()
		if nm.length() < 2 or nm.is_valid_int() or effect_text(st) == "":
			continue
		var fam := _state_family(nm)
		if fam.length() >= 2:
			hint_families[fam] = true
		if not seen_nm.has(nm):
			seen_nm[nm] = true
			hint_exact.append([nm, id, true])
		# P2-1：同时登记去等级尾号基名与「灼伤→灼烧」别名，确保「碎甲」「冰冷」「灼烧」命中本招的「碎甲I」「冰冷II」「灼伤III」
		var stripped := _rx("(?:MAX|EX|VIII|VII|VI|IV|III|II|IX|I|V|X|\\d+)$").sub(nm, "").strip_edges()
		if stripped.length() >= 2 and stripped != nm and not _STOP_NAMES.has(stripped) and not seen_nm.has(stripped):
			seen_nm[stripped] = true
			hint_base.append([stripped, id, true])
		if stripped.contains("灼伤"):
			var burn_alias := stripped.replace("灼伤", "灼烧")
			if burn_alias.length() >= 2 and not seen_nm.has(burn_alias):
				seen_nm[burn_alias] = true
				hint_base.append([burn_alias, id, true])
	# P3-1：登记面板别名（优先匹配本招 hints 里的对应状态，也支持文本中出现别名）
	for alias_nm in _STATE_ALIASES:
		var aid := int(_STATE_ALIASES[alias_nm])
		if not seen_nm.has(alias_nm) and text.contains(alias_nm):
			var st_a := XDB.rec("States", aid)
			if not st_a.is_empty() and effect_text(st_a) != "":
				seen_nm[alias_nm] = true
				var is_h := hints.has(aid)
				hint_exact.append([alias_nm, aid, is_h])
				var fam_a := _state_family(str(st_a.get("name", "")))
				if is_h and fam_a.length() >= 2:
					hint_families[fam_a] = true
	hint_exact.sort_custom(func(a, b): return str(a[0]).length() > str(b[0]).length())
	hint_base.sort_custom(func(a, b): return str(a[0]).length() > str(b[0]).length())
	cands.append_array(hint_exact)
	cands.append_array(hint_base)
	# 2. 补扫全局状态表（P2-1：若本招已有同族状态，绝不许用全局同名覆盖）
	for nm in _sorted_names:
		var s := str(nm)
		if seen_nm.has(s) or not text.contains(s):
			continue
		var gfam := _state_family(s)
		if gfam != "" and hint_families.has(gfam):
			continue
		seen_nm[s] = true
		cands.append([s, int(_name_to_id[s]), false])
	if cands.is_empty():
		return []
	# 贪心占位：本招状态／长名优先，不重叠
	var used := PackedByteArray()
	used.resize(text.length())
	var hits := []
	for pair in cands:
		var nm := str(pair[0])
		var st_id := int(pair[1])
		var is_hint := bool(pair[2])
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
			if not is_hint and not (_is_name_boundary(text, idx, idx + nlen) and _is_applied(text, idx, idx + nlen)):
				continue
			for k in range(idx, idx + nlen):
				used[k] = 1
			hits.append({
				"start": idx,
				"end": idx + nlen,
				"state_id": st_id,
				"name": nm,
				"color": state_color(st_id),
				"turns_override": NO_TURNS if _is_immune(text, idx) else _extract_inline_turns(text, idx + nlen),
			})
	hits.sort_custom(func(a, b): return int(a.start) < int(b.start))
	return hits


## 「免疫混乱、魅惑」里的状态不是挂上的，弹窗只讲它是什么，不写回合和净化
const NO_TURNS := "-"


static func _is_immune(text: String, start: int) -> bool:
	return _rx("免疫[^，,；;。（(]*$").search(text.left(start)) != null


## 不是本招挂的状态，要有「附加、获得、施加、进入、免疫、解除」这类字领着，或整行就是「状态名　几率　N 回合」才认；
## 光写着同一个词的（伤害属性「火焰＋黑暗」、技能名、道具名）不认
static func _is_applied(text: String, start: int, end: int) -> bool:
	if _rx("(?:附加|附带|附|获得|施加|进入|免疫|解除|挂上?|处于|陷入|受到)[^，,；;。]*$").search(text.left(start)) != null:
		return true
	return text.left(start).strip_edges() in ["", "「"] and _rx("^」?(?:　| ?\\d|$)").search(text.substr(end)) != null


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


## 仅挂给我方自身作为代价／增益的负再生状态（不挂给首领，状态弹窗不附「对首领每回合至多 5%」）
const _SELF_ONLY_DOT_STATES := {
	476: true, 480: true, 481: true, 637: true, 667: true, 737: true,
	810: true, 823: true, 1838: true, 2014: true, 2019: true, 2020: true,
	2567: true, 2770: true,
}


## T944：真受首领每回合 5% 持续扣血封顶且非自损代价的状态，在状态弹窗补「（对首领每回合至多 5%）」（统一口径、不叠两遍）
static func _append_boss_dot_cap(st: Dictionary, text: String) -> String:
	if text == "":
		return ""
	var cap := XTianqiCombat.boss_dot_cap_pct()
	if cap <= 0:
		return text
	var t := _rx("（首领最多\\s*%d%%）" % cap).sub(text, "（对首领每回合至多 %d%%）" % cap, true)
	if t.contains("对首领每回合至多"):
		return t
	var id := int(st.get("id", 0))
	if _SELF_ONLY_DOT_STATES.has(id) or not XTianqiCombat.state_boss_dot_capped(st):
		return t
	var tail := "（对首领每回合至多 %d%%）" % cap
	if t.ends_with("。"):
		return t.left(t.length() - 1) + tail + "。"
	return t + tail


## T898 收尾 2：启封下将状态 traits 统一按装备卡定稿词格式化（受疗 ×0.8、魔耗 ×3、仇恨 ×10、经验 ×2、火焰承伤 +30%、所有元素承伤 +80%、全闪避 −20% 等），
## 不再落回 XPartyStatusPanel.trait_description 的旧「××倍率 N%」写法；西游档不走这里。
static func _tianqi_trait_text(st: Dictionary) -> String:
	var trs = st.get("traits", [])
	if not (trs is Array) or trs.is_empty():
		return ""
	var sys := XDB.system()
	var elems: Array = sys.get("elements", []) if sys.get("elements", []) is Array else []
	var stypes: Array = sys.get("skillTypes", []) if sys.get("skillTypes", []) is Array else []
	var p21 := {}      # paramId -> product
	var x22 := {}      # xparamId -> sum
	var s23 := {}      # sparamId -> product
	var el11 := {}     # elemId -> sum of (v - 1.0)（同装备卡启封状态元素承伤相加口径；纯单个时等价 v - 1.0）
	var dr12 := {}     # paramId -> product
	var sr13 := {}     # stateId -> product
	var imm14 := []
	var seal42 := []
	var learn43 := []
	var spd33 := 0.0
	var hits34 := 0.0
	var act61 := 0.0
	var flags62 := []
	for t in trs:
		if not (t is Dictionary):
			continue
		var code := int(t.get("code", 0))
		var d := int(t.get("dataId", 0))
		var v := float(t.get("value", 0.0))
		match code:
			21:
				if not is_equal_approx(v, 1.0):
					p21[d] = float(p21.get(d, 1.0)) * v
			22:
				if absf(v) > 1e-9:
					x22[d] = float(x22.get(d, 0.0)) + v
			23:
				if not is_equal_approx(v, 1.0):
					s23[d] = float(s23.get(d, 1.0)) * v
			11:
				if d == 10:
					if not is_equal_approx(v, 1.0):
						s23[2] = float(s23.get(2, 1.0)) * v
				elif not is_equal_approx(v, 1.0):
					el11[d] = float(el11.get(d, 0.0)) + (v - 1.0)
			12:
				if not is_equal_approx(v, 1.0):
					dr12[d] = float(dr12.get(d, 1.0)) * v
			13:
				if not is_equal_approx(v, 1.0):
					sr13[d] = float(sr13.get(d, 1.0)) * v
			14:
				var inm := "死亡" if d == 1 else str(XDB.rec("States", d).get("name", "")).strip_edges()
				if inm == "":
					inm = "状态"
				if not imm14.has(inm):
					imm14.append(inm)
			33:
				spd33 += v
			34:
				hits34 += v
			42:
				var sn := str(stypes[d]) if d >= 0 and d < stypes.size() and str(stypes[d]) != "" else "技能类型"
				if not seal42.has(sn):
					seal42.append(sn)
			43:
				var skn := str(XDB.rec("Skills", d).get("name", "")).strip_edges()
				if skn != "" and not learn43.has(skn):
					learn43.append(skn)
			61:
				act61 += v
			62:
				if d == 1 and not flags62.has("处于防御状态"):
					flags62.append("处于防御状态")
				elif d == 2 and not flags62.has("掩护队友"):
					flags62.append("掩护队友")
	var segs := []
	var fmt_n := func(x: float) -> String: return XTianqiGearCard._n(x)
	var fmt_pct := func(x: float) -> String: return XTianqiGearCard._pct(x)
	# 1. 八维属性（code 21）
	var p_delta := {}
	for d in p21:
		var dv := float(p21[d]) - 1.0
		if absf(dv) > 1e-9:
			p_delta[int(d)] = dv
	for pseg in XTianqiGearCard._fmt_param_group(p_delta, true):
		segs.append(pseg)
	# 2. 追加能力（code 22）：全闪避合并、再生转自然语、其余按装备卡词
	if x22.has(1) and x22.has(3) and x22.has(4) and is_equal_approx(float(x22[1]), float(x22[3])) and is_equal_approx(float(x22[1]), float(x22[4])):
		segs.append("全闪避 " + fmt_pct.call(float(x22[1])))
		x22.erase(1); x22.erase(3); x22.erase(4)
	const _XP_NAMES := {0: "命中", 1: "闪避", 2: "暴击率", 3: "暴击闪避", 4: "魔法闪避", 5: "魔法反射", 6: "反击率"}
	for xi in [2, 0, 6, 1, 4, 3, 5]:
		if x22.has(xi):
			segs.append("%s %s" % [_XP_NAMES[xi], fmt_pct.call(float(x22[xi]))])
	if x22.has(7):
		var v7 := float(x22[7])
		segs.append("每回合%s生命 %s%%" % ["回复" if v7 > 0.0 else "损失", fmt_n.call(absf(v7) * 100.0)])
	if x22.has(8):
		var v8 := float(x22[8])
		segs.append("每回合%s魔法 %s%%" % ["回复" if v8 > 0.0 else "损失", fmt_n.call(absf(v8) * 100.0)])
	if x22.has(9):
		var v9 := float(x22[9])
		segs.append("每回合%s %s TP" % ["回复" if v9 > 0.0 else "损失", fmt_n.call(absf(v9) * 100.0)])
	# 3. 元素承伤（code 11）：9 系同值合为「所有元素承伤」
	var el_keys := el11.keys()
	el_keys.sort()
	var core9 := range(1, 10).filter(func(e): return el11.has(e))
	if core9.size() == 9 and core9.all(func(e): return is_equal_approx(float(el11[e]), float(el11[1]))):
		var v0 := float(el11[1])
		var all_same := el_keys.all(func(e): return is_equal_approx(float(el11[e]), v0))
		if all_same:
			segs.append("所有元素承伤 " + fmt_pct.call(v0))
			el_keys.clear()
	for e in el_keys:
		var en := str(elems[int(e)]) if int(e) >= 0 and int(e) < elems.size() and str(elems[int(e)]) != "" else "元素"
		segs.append("%s承伤 %s" % [en, fmt_pct.call(float(el11[e]))])
	# 4. 特殊能力（code 23）：完全对齐装备卡定稿词
	if s23.has(6) and s23.has(7) and is_equal_approx(float(s23[6]), float(s23[7])):
		segs.append("所有伤害承伤 " + fmt_pct.call(float(s23[6]) - 1.0))
		s23.erase(6); s23.erase(7)
	for si in [6, 7, 8, 0, 1, 2, 3, 4, 5, 9]:
		if not s23.has(si):
			continue
		var sv := float(s23[si])
		match si:
			0: segs.append("仇恨 ×" + fmt_n.call(sv))
			1: segs.append("防御减伤 ×" + fmt_n.call(sv))
			2: segs.append("受疗 ×" + fmt_n.call(sv))
			3: segs.append("药剂回复 ×" + fmt_n.call(sv))
			4: segs.append("魔耗 ×" + fmt_n.call(sv))
			5: segs.append("充能 ×" + fmt_n.call(sv))
			6: segs.append("物理承伤 " + fmt_pct.call(sv - 1.0))
			7: segs.append("魔法承伤 " + fmt_pct.call(sv - 1.0))
			8: segs.append("地形承伤 " + fmt_pct.call(sv - 1.0))
			9: segs.append("经验 ×" + fmt_n.call(sv))
	# 5. 弱化/状态抵抗（code 12 / 13）
	for d in dr12:
		var dv := float(dr12[d])
		var pn: String = XSideStatus.PARAM_NAMES[int(d)] if int(d) >= 0 and int(d) < XSideStatus.PARAM_NAMES.size() else "属性"
		if dv < 1.0:
			segs.append("%s%% 概率抵抗%s降低" % [fmt_n.call((1.0 - dv) * 100.0), pn])
		else:
			segs.append("%s降低施加 %s" % [pn, fmt_pct.call(dv - 1.0)])
	for d in sr13:
		var sv2 := float(sr13[d])
		var sn2 := str(XDB.rec("States", int(d)).get("name", "")).strip_edges()
		var label2 := "「%s」" % sn2 if sn2 != "" else "状态"
		if sv2 < 1.0:
			segs.append("%s%% 概率抵抗%s" % [fmt_n.call((1.0 - sv2) * 100.0), label2])
		else:
			segs.append("%s施加 %s" % [label2, fmt_pct.call(sv2 - 1.0)])
	# 6. 攻速 / 连击 / 再动 / 封印 / 习得 / 免疫 / 标志
	if absf(spd33) > 1e-9:
		segs.append("攻速 " + XTianqiGearCard._signed(spd33))
	if absf(hits34) > 1e-9:
		segs.append("连击 " + XTianqiGearCard._signed(hits34))
	if absf(act61) > 1e-9:
		segs.append("再动 " + fmt_pct.call(act61))
	if not seal42.is_empty():
		segs.append("封印" + "、".join(PackedStringArray(seal42)))
	if not learn43.is_empty():
		segs.append("习得" + "、".join(PackedStringArray(learn43.map(func(x): return "「%s」" % x))))
	if not imm14.is_empty():
		segs.append("免疫" + "、".join(PackedStringArray(imm14)))
	for fl in flags62:
		segs.append(fl)
	return "，".join(PackedStringArray(segs))


## 实读状态效果与数值说明（复用队伍状态页 XPartyStatusPanel.description + XTianqiElementEffects + 标签实读，绝不手写）
static func effect_text(st: Dictionary) -> String:
	if st.is_empty():
		return ""
	var id := int(st.get("id", 0))
	# 1. 启封元素效果状态优先走 XTianqiElementEffects.state_detail（唯一权威来源）
	var elem_dt := XTianqiElementEffects.state_detail(id)
	if elem_dt != "":
		return _clean_state_text(elem_dt)
	# 1.5 启封下按 abs_rescale state_dot 换算或 b.mhp*小数 的持续伤害状态（如撕裂 164、中毒 35、火海 243、怨毒 261、污染者 95），
	# 不被原版 <StateNote> 里的死常数（如「扣除3000点伤害」）截胡，直接按启封实算输出并统一补首领封顶说明
	var note := str(st.get("note", ""))
	var is_tq := XTianqi.active(XState.current)
	if is_tq:
		var m_dot0 := _rx("(?i)<DoT Formula:\\s*([^>]+)>").search(note)
		if m_dot0 != null:
			var dot_e0 := XTianqiBase.abs_entry("state_dot", id)
			var expr0 := m_dot0.get_string(1).strip_edges()
			var dot_line := ""
			if not dot_e0.is_empty() and str(dot_e0.get("new", {}).get("mode", "")) != "raw":
				var pct0 := int(roundf(float(dot_e0.get("new", {}).get("pct", 0))))
				var m_mat0 := _rx("(?i)a\\.mat\\s*\\*\\s*(\\d+(?:\\.\\d+)?)").search(expr0)
				if dot_e0.get("new", {}).has("base") and m_mat0 != null:
					dot_line = "每回合受到最大生命 %d%% ＋ 魔攻 ×%s 持续伤害" % [pct0, m_mat0.get_string(1)]
				elif pct0 > 0:
					dot_line = "每回合受到最大生命 %d%% 持续伤害" % pct0
			else:
				var m_bmhp0 := _rx("(?i)^b\\.mhp\\s*\\*\\s*(\\d+(?:\\.\\d+)?)$").search(expr0)
				if m_bmhp0 != null:
					dot_line = "每回合受到最大生命 %s%% 持续伤害" % XTianqiSkillCategory._fmt_num2(float(m_bmhp0.get_string(1)) * 100.0)
			if dot_line != "":
				var dot_capped := _append_boss_dot_cap(st, _clean_state_text(dot_line))
				var tr_txt := _tianqi_trait_text(st)
				return dot_capped if tr_txt == "" else (dot_capped + "，" + _clean_state_text(tr_txt))
	# 2. <StateNote> / description（复用 XPartyStatusPanel）；启封下无 <StateNote> 时走装备卡同口径 _tianqi_trait_text，不再回落旧「××倍率 N%」
	var nm_trimmed := str(st.get("name", "")).strip_edges()
	if is_tq:
		var m_note := _rx("(?i)<(?:StateNote|STATE_HELP|ステートヘルプ)\\s*>([\\s\\S]*?)</(?:StateNote|STATE_HELP|ステートヘルプ)\\s*>").search(note)
		var note_desc := XGearQuery.text(m_note.get_string(1) if m_note != null else str(st.get("description", "")))
		if note_desc != "" and note_desc.strip_edges() != nm_trimmed:
			return _append_boss_dot_cap(st, _clean_state_text(note_desc))
		var re_note := str(XTianqiSkills.data().get("states", {}).get(str(id), {}).get("state_note", ""))
		if re_note != "":
			return _append_boss_dot_cap(st, _clean_state_text(re_note))
		var tq_tr := _tianqi_trait_text(st)
		if tq_tr != "":
			var gsx_parts := []
			var gsx := XTianqiGearCard._state_shuxing_vals(st)
			for g_seg in XTianqiGearCard._fmt_param_group(gsx.pct, true) + XTianqiGearCard._fmt_param_group(gsx.flat, false):
				gsx_parts.append(g_seg)
			var combined := ("，".join(PackedStringArray(gsx_parts)) + "，" + tq_tr) if not gsx_parts.is_empty() else tq_tr
			return _append_boss_dot_cap(st, _clean_state_text(combined))
		if id == 1:
			return "HP 归零，无法行动；复活后解除。"
		var restr0 := int(st.get("restriction", 0))
		if restr0 > 0:
			var rtxt := str(XPartyStatusPanel.RESTRICT[restr0]) if restr0 < XPartyStatusPanel.RESTRICT.size() and str(XPartyStatusPanel.RESTRICT[restr0]) != "" else "行动受到限制"
			return _clean_state_text(rtxt)
	else:
		var base_desc := XPartyStatusPanel.description(st)
		if base_desc != "" and base_desc.strip_edges() != nm_trimmed:  # 原版有几个状态的说明只把名字又写一遍
			return _append_boss_dot_cap(st, _clean_state_text(base_desc))
	# 戮仙印记的加成写在伤害结算里（battle_logic 认 5576、5577 两招），状态数据里没有可读的字：倍率从同一处取
	if id == MARK_STATE and XStateEffects.FIX_MARK_5576:
		return "受到%s的伤害 ×%s" % ["".join(XStateEffects.CHAIN_SKILLS.map(func(x): return "「%s」" % XDB.rec("Skills", x).get("name", ""))), String.num(XStateEffects.MARK_FACTOR).trim_suffix(".0")]
	# 3. 补充从备注标签实读（覆盖原版无 <StateNote> 也无 traits 的 19 个技能状态）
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
	# 3c. <DoT Formula: ...>（启封按 abs_rescale.json 实读；P3-5 不写「系数」）
	var m_dot := _rx("(?i)<DoT Formula:\\s*([^>]+)>").search(note)
	if m_dot != null:
		var dot_e := XTianqiBase.abs_entry("state_dot", id)
		var expr := m_dot.get_string(1).strip_edges()
		if not dot_e.is_empty() and str(dot_e.get("new", {}).get("mode", "")) != "raw":
			var pct := int(roundf(float(dot_e.get("new", {}).get("pct", 0))))
			var m_mat := _rx("(?i)a\\.mat\\s*\\*\\s*(\\d+(?:\\.\\d+)?)").search(expr)
			if dot_e.get("new", {}).has("base") and m_mat != null:
				parts.append("每回合受到生命上限 %d%% ＋ 魔攻 ×%s 持续伤害" % [pct, m_mat.get_string(1)])
			elif pct > 0:
				parts.append("每回合受到生命上限 %d%% 持续伤害" % pct)
		else:
			parts.append("每回合受到持续伤害（%s）" % _humanize_formula(expr))
	# 3d. <Regen Formula: ...>
	var m_reg := _rx("(?i)<Regen Formula:\\s*([^>]+)>").search(note)
	if m_reg != null:
		parts.append("每回合回复 %s 生命" % _humanize_formula(m_reg.get_string(1).strip_edges()))
	# 3e. P3-5：实读 Custom Confirm / Custom React 里的真实百分比乘数，绝不手写数值
	if parts.is_empty():
		var m_cf := _rx("(?is)<Custom Confirm Effect>(.*?)</Custom Confirm Effect>").search(note)
		if m_cf != null:
			var mm := _rx("value\\s*(?:\\*=|=\\s*Math\\.(?:ceil|floor|round)\\(\\s*value\\s*\\*)\\s*(\\d+(?:\\.\\d+)?)").search(m_cf.get_string(1))
			if mm != null:
				var dp := int(roundf((float(mm.get_string(1)) - 1.0) * 100.0))
				if dp != 0:
					parts.append("造成伤害 %s%d%%" % ["+" if dp > 0 else "−", absi(dp)])
		var m_rc := _rx("(?is)<Custom React Effect>(.*?)</Custom React Effect>").search(note)
		if m_rc != null:
			var mr := _rx("value\\s*\\*=\\s*1\\s*-\\s*(\\d+(?:\\.\\d+)?)").search(m_rc.get_string(1))
			if mr != null:
				var rp := int(roundf(float(mr.get_string(1)) * 100.0))
				if rp > 0:
					parts.append("受到生命伤害 −%d%%" % rp)
	return _append_boss_dot_cap(st, _clean_state_text("；".join(PackedStringArray(parts))))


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
	if note.contains("<CodexTusu: cuoshi"):  # 屠苏挫势：数据表写整场，实际由 XTusu.end_turn 摘掉（霸体首领挂的是 cuoshi2，多一回合）
		return "3 回合" if note.contains("cuoshi2") else "2 回合"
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


## 构造弹出状态说明卡的完整只读数据（没有的项不写，复用队伍状态页数据源；P2-2 优先展示本招写明的回合数）
static func popup_data(state_id: int, turns_override := "") -> Dictionary:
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
	var only_what := turns_override == NO_TURNS
	var trn := "" if only_what else turns_override.strip_edges() if turns_override.strip_edges() != "" else turns_text(st)
	if trn != "":
		kv.append({"label": "回合", "text": trn, "color": XUiSkin.TEXT})
	var stk := stack_text(st)
	if stk != "":
		kv.append({"label": "叠层", "text": stk, "color": XUiSkin.TEXT})
	var cln := "" if only_what else cleanse_text(st)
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
