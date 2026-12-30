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
	"燃烧": true, "破甲": true, "必中": true, "再次释放": true, "再施放": true, "行动速度": true, "无法战斗": true, "阵亡": true,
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
## T910：启封专属词条机制词（不占 States 表与主界面状态栏条，只在莉娜专属卡面／四招专属行／她自己的状态页由 hints 显式启用）
const TERM_BASE := 8000000
const TERM_EMBER := 8000001
const TERM_BLOOD := 8000002
const _TERMS := {
	"余烬": TERM_EMBER,
	"血焰": TERM_BLOOD,
}


static func has_term_hint(hints: Array) -> bool:
	return hints.any(func(x): return int(x) >= TERM_BASE)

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
	var nm := XStatText.show(str(st.get("name", "")).strip_edges())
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
		for m in _rx("(?i)<(?:StartPushState|StartWTPushState|StartAEPushState|StartRomActPushState|StartRomEmePushState|HitTraitState|RecPushState|PushsubState|PushState|Passive State|AddState)[: ]*(\\d+)").search_all(note):
			add_id.call(int(m.get_string(1)))
		for m2 in _rx("(?i)addState\\(\\s*(\\d+)\\s*\\)").search_all(note):
			add_id.call(int(m2.get_string(1)))
	var sid := int(obj.get("id", 0))
	if sid > 0 and obj.has("stypeId"):
		var sp := XTianqiSkills.spec(sid)
		for st_id in sp.get("self_states", []):
			add_id.call(int(st_id))
	# T910（P2-2）：余烬／血焰只在莉娜专属装备卡、她四招的专属投影、她自己的状态页里认，不全局扫
	if XTianqiWeakAffix.enabled("w48"):
		var is_w48_gear := XTianqiWeakAffix.item_key(obj) == "w48"
		var is_w48_skill := str(obj.get(XTianqiWeakAffix.VIEW_MARK, "")) == "w48"
		var is_w48_status := str(obj.get("id", "")) in ["tq_w48_ember", "tq_w48_blood"]
		if is_w48_gear or is_w48_skill or is_w48_status:
			for tid in _TERMS.values():
				add_id.call(int(tid))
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
		if id >= TERM_BASE:
			continue
		var st := XDB.rec("States", id)
		var nm := XStatText.show(str(st.get("name", "")).strip_edges())   # 找的是改过名的字（T979）
		if nm.length() < 2 or nm.is_valid_int() or effect_text(st) == "":
			continue
		var fam := _state_family(nm)
		if fam.length() >= 2:
			hint_families[fam] = true
		if not seen_nm.has(nm):
			seen_nm[nm] = true
			hint_exact.append([nm, id, true])
		var bare := _short_name(id)
		if bare.length() >= 2 and bare != nm and not _STOP_NAMES.has(bare) and not seen_nm.has(bare):
			seen_nm[bare] = true
			hint_base.append([bare, id, true])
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
			# T959：属于通用停用词（如「防御」「必中」「暴击」）的提示状态，先按上下文确认确为状态引用（带任意引号、后接「状态／效果」或受施加词引导且词边界清晰），避免把「暴击率」「每次 3 段物理伤害，必中」「防御按攻防比例结算」等误标
			if is_hint and _STOP_NAMES.has(nm) and not _is_stop_hint_state_ref(text, idx, nlen):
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
	# 3. 启封专属词条机制词（T910 P2-2：余烬／血焰只在 hints 明确携带对应词条 ID 时才认，不再逐词排除）
	for tnm in _TERMS:
		var tid := int(_TERMS[tnm])
		if not hints.has(tid) or not text.contains(tnm):
			continue
		var nlen := str(tnm).length()
		var pos := 0
		while pos <= text.length() - nlen:
			var idx := text.find(tnm, pos)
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
			for k in range(idx, idx + nlen):
				used[k] = 1
			hits.append({
				"start": idx,
				"end": idx + nlen,
				"state_id": tid,
				"name": tnm,
				"color": COL_BUFF,
				"turns_override": "",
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


static func _is_stop_hint_state_ref(text: String, idx: int, nlen: int) -> bool:
	var end := idx + nlen
	# 1. 任意成对引号包住的状态词：「」、』『、“”、""、‘’、''
	if idx > 0 and end < text.length():
		var lch := text[idx - 1]
		var rch := text[end]
		if (lch == "「" and rch == "」") or (lch == "『" and rch == "』") or (lch == "“" and rch == "”") or (lch == "\"" and rch == "\"") or (lch == "‘" and rch == "’") or (lch == "'" and rch == "'"):
			return true
	# 2. 紧接「状态／效果」且左侧为分隔符或常见领词（如「2 回合的防御效果」「处于防御状态」）
	var left_clean := idx == 0 or _is_sep_char(text[idx - 1]) or text[idx - 1] in ["的", "附", "加", "挂", "获", "得", "于", "受", "带", "含", "为"]
	if left_clean and end + 2 <= text.length() and text.substr(end, 2) in ["状态", "效果"]:
		return true
	# 3. 完整词边界且有「施加／附加／获得／进入／免疫／解除」等动词引导（如「附加必中」）
	return _is_name_boundary(text, idx, end) and _is_applied(text, idx, end)


static func _is_sep_char(ch: String) -> bool:
	return ch in [" ", "　", "·", "、", "，", ",", "。", "；", ";", "：", ":", "（", "(", "）", ")", "「", "」", "『", "』", "“", "”", "\"", "‘", "’", "'", "+", "＋", "-", "−", "/", "／", "\n", "\t"]


static func state_color(state_id: int) -> Color:
	var st := XDB.rec("States", state_id)
	if st.is_empty():
		return COL_PERM
	if XSideStatus.is_negative_kind(st, false):
		return COL_DEBUFF
	match XSideStatus.state_kind(st, false):
		"增益":
			return COL_BUFF
		_:
			return COL_PERM


## 状态弹窗对象口径（T957）：空串表示分不清对象，写状态本身的数、不猜；party 表示含施放者本人的全队／友方技能
const TARGET_SELF := "self"
const TARGET_ALLY := "ally"
const TARGET_PARTY := "party"
const TARGET_ENEMY := "enemy"


## 仅挂给我方自身作为代价／增益的负再生状态（不挂给首领，状态弹窗不附「对首领每回合至多 5%」）
const SELF_ONLY_DOT_STATES := {
	476: true, 480: true, 481: true, 637: true, 667: true, 737: true,
	810: true, 823: true, 1838: true, 2014: true, 2019: true, 2020: true,
	2567: true, 2770: true,
}


## 从一行文字里识别明确无歧义的状态施加对象（分不清返回 ""，不猜）
static func infer_text_target(text: String, label := "") -> String:
	if text == "":
		return ""
	if label == "治疗" and _rx("(?:目标|队友|友方|全队)").search(text) != null:
		return TARGET_ALLY
	if _rx("(?:对|为|使|令|给)(?:所有|全体|一名|随机一名|敌方)?敌(?:人|方)|敌方全体|随机一名敌人|目标下次暴击时|命中时?附加|造成伤害时[^，,；;。]*(?:使目标|目标附加|为敌方|对敌)").search(text) != null:
		return TARGET_ENEMY
	# P2-2：反击、受击时附给攻击者／来袭者等，按敌人算（排除「受击时触发／获得自身增益」与「攻击者物攻」类基数词）
	if _rx("(?:对|为|使|令|给)(?:该)?(?:攻击者|来袭者|进犯者|进攻者|来犯者|攻击方)|(?:攻击者|来袭者|进犯者|进攻者|来犯者|攻击方)(?:有\\s*\\d+(?:\\.\\d+)?%\\s*的?(?:概率|几率))?(?:附加|附带|施加|挂上|陷入|受到|中|获得)|(?:反击|受击|被攻击|受到攻击|被打)时?[^；;。]*(?:对|使|令|为|给)(?:该)?(?:攻击者|来袭者|进犯者|进攻者|来犯者|攻击方|目标|敌人)|反击(?:为|时|命中)?[^；;。]*(?:附加|附带|施加|挂上|陷入|附\\s*\\d+\\s*层)").search(text) != null:
		return TARGET_ENEMY
	if _rx("(?:为|使|令)(?:全体|所有|一名|随机一名)?队友|(?:所有|全体)队友").search(text) != null:
		return TARGET_ALLY
	# 排除「自身最大生命／物攻…」这类伤害基数词，仅认「自身／自己」作为承受状态的主语
	if _rx("(?:为|使|令)(?:自身|自己)|(?:自身|自己)(?:附加|获得|施加|进入|「)|进入战斗后?获得|开启.{0,12}获得").search(text) != null:
		return TARGET_SELF
	return ""


## 行动序列一条指令的对象（["Add State 30", ["user"]] → "USER"）
static func _seq_to(c: Array) -> String:
	if c.size() < 2:
		return ""
	var to = c[1][0] if c[1] is Array and not c[1].is_empty() else c[1]
	return str(to).strip_edges().to_upper()


## 卡面上写的状态名：去掉括号里的出处（「眩晕（爆裂火球）」写作「眩晕」）
static func _short_name(id: int) -> String:
	return _rx("（[^（）]*）$").sub(XStatText.show(str(XDB.rec("States", id).get("name", "")).strip_edges()), "").strip_edges()


## 这一行写的是不是这一招挂给出招者自己的状态（T1012）：看技能行 self_states 和行动序列里挂给 user 的控制，
## 同名的状态这一招也挂给目标时分不清，不认
static func _own_state_in(sk: Dictionary, text: String) -> bool:
	if text == "":
		return false
	var own: Array = XTianqiSkills.spec(int(sk.id)).get("self_states", []).map(func(i): return int(i))
	var foe := []
	for e in sk.get("effects", []):
		if int(e.get("code", 0)) == 21:
			foe.append(int(e.dataId))
	var seq = sk.get("yepSeq")
	if seq is Dictionary:
		var re_seq := _rx("(?i)^add[_ ]state\\s+(\\d+)")
		for ph in ["setup", "whole", "target", "follow", "finish"]:
			var cmds = seq.get(ph)
			for c in cmds if cmds is Array else []:
				var m := re_seq.search(str(c[0]).strip_edges()) if c is Array and not c.is_empty() else null
				if m == null:
					continue
				var id := int(m.get_string(1))
				if not _seq_to(c) in ["USER", "SUBJECT"]:
					foe.append(id)
				elif XTianqiSkills.control_state(id):
					own.append(id)
	var foe_names := foe.map(_short_name)
	var shown := XStatText.show(text)
	return own.any(func(id):
		var nm := _short_name(id)
		return nm != "" and shown.contains(nm) and not foe_names.has(nm))


## 从技能数据与该行文字推断状态的施加对象（明确对象返回 self/ally/party/enemy；分不清返回 ""，不猜）
static func skill_state_target(sk: Dictionary, state_id := 0, text := "", label := "") -> String:
	var sid := int(sk.get("id", 0)) if not sk.is_empty() else 0
	if sid > 0 and state_id > 0:
		if (XTianqiSkills.spec(sid).get("self_states", []) as Array).has(state_id):
			return TARGET_SELF
		var seq = sk.get("yepSeq")
		if seq is Dictionary:
			var re_seq := _rx("(?i)^add[_ ]state\\s+%d\\b(.*)" % state_id)
			for ph in ["setup", "whole", "target", "follow", "finish"]:
				var cmds = seq.get(ph)
				if cmds is Array:
					for c in cmds:
						if c is Array and not c.is_empty():
							var m := re_seq.search(str(c[0]).strip_edges())
							if m != null:
								var tail := m.get_string(1).to_upper()
								if tail.contains("USER") or tail.contains("ACTOR") or _seq_to(c) in ["USER", "SUBJECT"]:
									return TARGET_SELF
	elif sid > 0 and _own_state_in(sk, text):
		return TARGET_SELF
	var scope := int(sk.get("scope", 0)) if not sk.is_empty() else 0
	var txt_t := infer_text_target(text, label)
	if txt_t != "":
		# scope 7／8／12 含施放者本人，行文写「所有队友／全体队友」仍同时落在施放者与队友身上
		if txt_t == TARGET_ALLY and scope in [7, 8, 12]:
			return TARGET_PARTY
		return txt_t
	if sk.is_empty():
		return ""
	if scope == 11:
		return TARGET_SELF
	if scope in [1, 2, 3, 4, 5, 6]:
		return TARGET_ENEMY
	if scope in [7, 8, 12]:
		return TARGET_PARTY
	if scope in [9, 10]:
		return TARGET_ALLY
	return ""


## 实读状态效果与数值说明（复用队伍状态页 XPartyStatusPanel.description + XTianqiElementEffects + 标签实读，绝不手写）
## target（T957，仅启封生效）："self"／"ally"／"enemy" 按对象封顶，"" 分不清对象写状态本身的数
static func effect_text(st: Dictionary, target := "") -> String:
	if st.is_empty():
		return ""
	if XTianqiGearCard.state_fx_on():  # T946／T957：启封共用 state_text，按对象写封顶后的数；下面是西游档和回退用的旧写法
		var now := XTianqiGearCard.state_text(st, null, target)
		return "" if now == str(st.get("name", "")).strip_edges() else now  # 说明只把名字又写一遍的（看破、苍印）不弹
	var id := int(st.get("id", 0))
	# 1. 启封元素效果状态优先走 XTianqiElementEffects.state_detail（唯一权威来源）
	var elem_dt := XTianqiElementEffects.state_detail(id)
	if elem_dt != "":
		return _clean_state_text(elem_dt)
	# 2. 复用队伍状态页 XPartyStatusPanel.description（<StateNote> → trait_description → 1号/行动限制）
	var base_desc := XPartyStatusPanel.description(st)
	if base_desc != "" and base_desc.strip_edges() != str(st.get("name", "")).strip_edges():  # 原版有几个状态的说明只把名字又写一遍
		return _clean_state_text(base_desc)
	var re_note := str(XTianqiSkills.data().get("states", {}).get(str(id), {}).get("state_note", "")) if XTianqi.active(XState.current) else ""
	if re_note != "":
		return _clean_state_text(re_note)
	# 戮仙印记的加成写在伤害结算里（battle_logic 认 5576、5577 两招），状态数据里没有可读的字：倍率从同一处取
	if id == MARK_STATE and XStateEffects.FIX_MARK_5576:
		return mark_text()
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
				var pv := int(XTianqiBase.shuxing_pct(id, idx, float(abs_e.orig[idx])))  # 和结算同一个数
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
	return _clean_state_text("；".join(PackedStringArray(parts)))


## 戮仙印记的加成：倍率从结算同一处取
static func mark_text() -> String:
	return "受到%s的伤害 ×%s" % ["".join(XStateEffects.CHAIN_SKILLS.map(func(x): return "「%s」" % XDB.rec("Skills", x).get("name", ""))), String.num(XStateEffects.MARK_FACTOR).trim_suffix(".0")]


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
	if XTianqi.active(XState.current) and XTianqiSkills.next_strike_of(int(st.get("id", 0))) != "" and int(st.get("autoRemovalTiming", 0)) == 0:
		return "打出下一击为止"  # T952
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


## 实读状态能不能净化（只对负面状态写可净化／不可净化，其余返回 ""）
static func cleanse_text(st: Dictionary) -> String:
	if st.is_empty():
		return ""
	var id := int(st.get("id", 0))
	if XTianqiElementEffects.cleanseable_debuff(id):
		return "可净化"
	if XSideStatus.is_negative_kind(st, false):
		return "不可净化"
	return ""


## 构造弹出状态说明卡的完整只读数据（没有的项不写，复用队伍状态页数据源；P2-2 优先展示本招写明的回合数；T957 按行对象写封顶后的数）
static func popup_data(state_id: int, turns_override := "", target := "") -> Dictionary:
	if state_id >= TERM_BASE:
		var term := ""
		for k in _TERMS:
			if int(_TERMS[k]) == state_id:
				term = str(k)
				break
		if term == "" or not on():
			return {}
		var info := XTianqiWeakB5B.term_info(term)
		if info.is_empty():
			return {}
		var kv_t := []
		var trn_t := turns_override.strip_edges() if turns_override.strip_edges() != "" and turns_override != NO_TURNS else str(info.get("turns", ""))
		if trn_t != "":
			kv_t.append({"label": "回合", "text": trn_t, "color": XUiSkin.TEXT})
		var stk_t := str(info.get("stack", ""))
		if stk_t != "":
			kv_t.append({"label": "叠层", "text": stk_t, "color": XUiSkin.TEXT})
		return {
			"id": state_id,
			"name": str(info.name),
			"kind": str(info.get("kind", "增益")),
			"color": COL_BUFF,
			"icon": null,
			"effect": _clean_state_text(str(info.effect)),
			"kv_rows": kv_t,
			"target": target,
		}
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
	var eff := effect_text(st, target)
	var only_what := turns_override == NO_TURNS
	var trn := "" if only_what else turns_override.strip_edges() if turns_override.strip_edges() != "" else turns_text(st)
	if trn != "":
		kv.append({"label": "回合", "text": trn, "color": XUiSkin.TEXT})
	var stk := stack_text(st)
	if stk != "":
		kv.append({"label": "叠层", "text": stk, "color": XUiSkin.TEXT})
	var cln := "" if only_what else "不可净化" if target == TARGET_SELF and XTianqiSkills.control_state(state_id) else cleanse_text(st)  # T1012：自己放招换来的控制净化不掉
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
		"target": target,
	}
