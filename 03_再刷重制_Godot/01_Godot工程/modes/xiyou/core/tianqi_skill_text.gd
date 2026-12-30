class_name XTianqiSkillText
extends RefCounted
## 【cc·天启篇·未经审查】技能等级的界面文字（T886，方案 v0.3 的 S5；D498～D500）。只读不写，只管天启篇存档。
## 等级、上限、次数、倍率一律问战斗用的那几个函数，这里不另算：
##   实际等级 XSkillMastery.actual、练的 effective、上限 max_level、次数 uses／usage_max、伤害 damage、治疗和消耗 XTianqiSkillPeak、
##   词条条数 XTianqiAffixBattle.skill_levels。
## 开着的条件是 XTianqiSkillLevel 的总开关（等级重做）加本开关；关着时技能页、说明卡、装备页都走原来那一行。
## 接的地方：技能页行尾 XSkinSkillPage._row；说明卡 XHelpCard.content（等级一节）、_content（倍率）；装备页 XSkinEquipPage、XSkinGearDetail
## （词条变灰、换上后的等级）；回大厅弹一次上限提升 XState.set_variable → note_floor，XMapScene → hall_toast。

## 回退：false＝这些字都不出
static var SHOW := true

## 说明卡里「等级」一节的行色，也当节标记用（XHelpCard.section_tags）
const ROW_COLOR := "#e9dcc0"
const ROW_GOLD := "#f2d08a"
const ROW_DIM := "#9a958d"
const ROW_SIZE := 17

const HALL_MAP := 4

## 13 级的叫法和效果行的行首（D513）：都只写在这里；类别名统一从 XTianqiSkillCategory（skill_categories.json）读
const LIMIT := "极限"
const EFFECT_HEAD := "极限效果："

static var _risen := []  # [存档实例号, 新上限, 原上限]：打过守层者、还没回大厅


static func on() -> bool:
	return SHOW and XTianqiSkillLevel.on()


## 这一招现在的等级账。不涨级的招（含被动、功法）、没学在身上的追加招返回空字典
static func info(a, skill_id: int) -> Dictionary:
	if not on() or not a is XActor or skill_id <= 0 or XSkillMastery.note_max(skill_id) <= 0 or XTianqiSkillLevel.is_internal(a, skill_id) or XTianqiSkillLevel.fixed(a, skill_id):
		return {}
	var trained := XSkillMastery.effective(a, skill_id, true)
	var level := XSkillMastery.actual(a, skill_id, true)
	var raw := trained + XTianqiSkillAffix.raw_bonus(a, skill_id, trained)
	var g := XTianqiSkillLevel.row(a, XTianqiSkillLevel.root(a, skill_id))
	var cap := mini(XSkillMastery.note_max(skill_id), XTianqiSkillLevel.cap()) if XTianqiSkillLevel.cap_on() else XSkillMastery.max_level(skill_id, a)
	var used := XSkillMastery.uses(a, skill_id)
	var umax := maxi(1, ceili(XSkillMastery.usage_max(a, skill_id)))
	return {"level": level, "trained": trained, "gear": raw - trained, "over": maxi(0, raw - level) if raw > trained else 0, "cap": cap,
		"full": trained >= cap, "top": XTianqiSkillAffix.top(),
		"used": mini(floori(used), umax), "usage_max": umax,
		"need": maxi(1, ceili(XSkillMastery.usage_max(a, skill_id) - used)), "stored": floori(used),
		"follows": _leads(a, g),
		"next_floor": XTianqiSkillLevel.next_floor(maxi(trained, cap), XSkillMastery.note_max(skill_id)) if XTianqiSkillLevel.cap_on() else 0}


## 自己不涨、跟着别的招走的（几招共用的追加、读来源招的）：那几招的名字
static func _leads(a, g: Dictionary) -> Array:
	var ids: Array = g.get("parents", [])
	if ids.is_empty() and g.has("source"):
		ids = [g.source]
	return ids.map(func(k): return XTianqiSkillAffix.skill_name(int(a.actor_id), int(k)))


# ---- 技能页的一行 ----

## 名字下面的小字 [{text, color, tail, tail_color}]：「12 级」「10 +2」（只有 +2 上色：金；超出封顶变灰，同说明卡）。排不下时从后往前省
static func row_spans(a, skill_id: int) -> Array:
	var f := info(a, skill_id)
	if f.is_empty() or f.level <= 0:
		return []
	var out := [{"text": "%d 级" % f.level, "color": XUiSkin.TEXT_2}]
	if f.gear > 0:
		out.append({"text": "%d " % f.trained, "color": XUiSkin.TEXT_2, "tail": "+%d" % f.gear, "tail_color": XUiSkin.TEXT_3 if f.over > 0 else XUiSkin.GOLD})
	return out


# ---- 说明卡 ----

## [字, 字号, 行色, …]；第 6 格（可空）是分段颜色 [[字, 颜色]…]，XHelpCard.skin_card_data 读
static func _row(text: String, color := ROW_COLOR) -> Array:
	return [text, ROW_SIZE, color, false, 0]


static func is_row(r: Array) -> bool:
	return r.size() > 2 and str(r[2]) in [ROW_COLOR, ROW_GOLD, ROW_DIM]


## 「等级」一节的几行
static func card_rows(a, skill: Dictionary) -> Array:
	var id := int(skill.get("id", 0))
	if not skill.has("stypeId"):
		return []
	var f := info(a, id)
	if f.is_empty():
		return []
	# 第一行：「13 / 13 级　10 +4」，装备加的单独上色，超出封顶变灰
	var head := "%d / %d 级" % [f.level, f.top]
	var first := _row(head)
	if f.gear > 0:
		var own := "%s　%d " % [head, f.trained]
		var plus := "+%d" % f.gear
		first = _row(own + plus)
		first.append([[own, Color(ROW_COLOR)], [plus, Color(ROW_DIM if f.over > 0 else ROW_GOLD)]])
	var out := [first]
	var next := next_text(f)
	if next != "":
		out.append(_row(next))
	var e := effect(a, id)
	if e != "":
		var live: bool = f.level >= f.top
		out.append(_row(("极限　" if XTianqiSkillCategory.panel_v2_on() else EFFECT_HEAD) + e, ROW_GOLD if live else ROW_DIM))
	return out


## 下一步能做什么；没有就空着
static func next_text(f: Dictionary) -> String:
	if not f.follows.is_empty():
		return "随%s提升" % "、".join(PackedStringArray(f.follows)) if not f.full or f.next_floor > 0 else ""
	if not f.full:
		return "熟练 %d / %d" % [int(f.get("used", 0)), int(f.get("usage_max", 1))]
	if f.next_floor <= 0:
		return ""
	return "第 %d 层提升上限" % f.next_floor + ("　已存 %d 次" % f.stored if f.stored > 0 else "")


static func _pct(v) -> String:
	return XTianqiAffixText.num_text(snappedf(float(v) * 100.0, 0.01)) + "%"


## 13 级新效果的一句话；这个技能没有就返回空。数都从 skill_peak.json 来（T893 第四步收短，每条一行放下）
static func effect(a, skill_id: int) -> String:
	var c := XTianqiSkillPeak.conf()
	match XTianqiSkillPeak.effect_kind(a, skill_id):
		"carry":
			return "下次%s伤害 +%s" % [XTianqiSkillCategory.carry_label(), _pct(c.carry[XTianqiSkillLevel.type_of(a, skill_id)])]
		"lone_foe":
			return "仅余一敌时伤害 +%s" % _pct(c.lone_foe)
		"opener":
			return "首段伤害 +%s" % _pct(c.opener)
		"practice":
			return "每次施放伤害 +%s（上限 +%s）" % [_pct(c.practice.step), _pct(c.practice.cap)]
		"overheal":
			return "治疗溢出转为护盾（上限最大生命 %s）" % _pct(c.overheal_shield)
		"extend":
			return "增益持续 +%d 回合" % int(c.extend_turns)
		"shield_turns":
			return "护盾持续 +%d 回合" % int(c.shield.turns)
		"shield_amount":
			return "护盾量 +%s" % _pct(c.shield.top)
		"pairs":
			return "额外计入 %d 对，不超原上限" % int(c.pairs[str(skill_id)])
		"cooldown":
			return "冷却缩短 %d 回合" % int(c.cooldown[str(skill_id)])
	var save := XTianqiSkillPeak.top_saving(a, XDB.rec("Skills", skill_id))
	return "技能消耗 −%s" % _pct(save) if save > 0.0 else ""


# ---- 到了 13 级：技能名前的「极限·」（只在显示时加，数据里的名字不动） ----

## 名字里已经有点的写「极限 」，不连着两个点；没到 13 级、不是我方角色返回空
static func prefix(a, skill_id: int, name := "") -> String:
	var f := info(a, skill_id)
	if f.is_empty() or f.level < f.top:
		return ""
	if name == "":
		name = str(XDB.rec("Skills", skill_id).get("name", ""))
	return LIMIT + (" " if name.contains("·") or name.contains("•") else "·")


## 战斗日志里技能名前的那一段（文字码上金色）；a＝出手的人。只给前缀，名字由战斗自己写：发行包的空壳返回空字也不会把名字弄没
static func log_prefix(a, skill: Dictionary) -> String:
	var pre := prefix(a, int(skill.get("id", 0)), str(skill.get("name", ""))) if skill.has("stypeId") else ""
	return "" if pre == "" else "\\c[14]%s\\c[0]" % pre


# ---- 说明卡上的倍率：直接写成当前等级算好的 ----

const _NUM := "\\d+(?:\\.\\d+)?"
static var _re := {}


static func _rx(p: String) -> RegEx:
	if not _re.has(p):
		_re[p] = RegEx.create_from_string(p)
	return _re[p]


## 说明卡的行（未排版）：伤害、治疗、复活、消耗四种行按这个人此刻的等级改数。倍率问战斗的同一个函数
static func scale_rows(a, skill: Dictionary, rows: Array) -> void:
	var id := int(skill.get("id", 0))
	if not on() or not a is XActor or not skill.has("stypeId") or XTianqiSkillLevel.is_internal(a, id):
		return
	var rec := XDB.rec("Skills", id)
	if rec.is_empty():
		return
	var hurt := XSkillMastery.damage(rec, a, 1.0)
	var heal := XTianqiSkillPeak.heal_mult(a, rec)
	var revive := XTianqiSkillPeak.revive_add(a, rec) * 100.0
	var cost := XTianqiSkillPeak.cost_rate(a, rec)
	var shield := XTianqiSkillPeak.shield_mult(a, id)
	for r in rows:
		var t := str(r[0])
		var p := XHelpCard.plain(t).strip_edges()
		if p.begins_with("伤害：") or p.begins_with("伤害:"):
			t = scale_damage(t, hurt)
		elif p.begins_with("消耗：") or p.begins_with("消耗:"):
			t = _numbers(t, "((?:最大魔法|魔法上限) ?)(%s)%%" % _NUM, func(v): return v * cost)
		else:
			t = scale_effect(t, hurt)
			t = _numbers(t, "((?:回复|恢复)其? ?)(%s)%%(?= ?生命)" % _NUM, func(v): return v * heal)
			t = _numbers(t, "((?:治疗|回复)[：:][^；，]*?(?:生命上限|最大生命) ?)(%s)%%" % _NUM, func(v): return v * heal)
			if revive > 0.0 and (p.contains("复活") or p.begins_with("回复")):
				t = _numbers(t, "((?:回复|恢复)(?:其|[：:](?:生命上限|最大生命))? ?)(%s)%%" % _NUM, func(v): return v + revive)
		r[0] = scale_shield(t, shield)


## 护盾招的盾量（T887）：「生命上限20%的护盾」「护盾＝屠苏生命上限20%」「护盾（最大生命15%）」；「每人不超过…20%」是上限，不动
static func scale_shield(t: String, k: float) -> String:
	if is_equal_approx(k, 1.0):
		return t
	var f := func(v): return v * k
	t = _numbers(t, "((?:生命上限|最大生命) ?)(%s)%%(?= ?的?护盾)" % _NUM, f)
	t = _numbers(t, "(护盾(?:＝|（)[^；，（不]*?(?:生命上限|最大生命) ?)(%s)%%" % _NUM, f)
	t = _numbers(t, "(星影队友)(%s)%%" % _NUM, f)
	return t.replace("获得等量护盾", "获得其 %s%% 的护盾" % num(100.0 * k))


## 把 pattern 第 2 组的数换掉（第 1 组原样留着）
static func _numbers(t: String, pattern: String, f: Callable) -> String:
	var hits := _rx(pattern).search_all(t)
	for i in range(hits.size() - 1, -1, -1):
		var m := hits[i]
		t = t.left(m.get_start(2)) + num(f.call(float(m.get_string(2)))) + t.substr(m.get_end(2))
	return t


static func num(v: float) -> String:
	return XTianqiAffixText.num_text(snappedf(v, 0.01))


## 「伤害：」行：每一项最外层的「×数」「合计数」乘 k。
## 括号里是几项能力相加、括号外还有倍率的（(物攻×0.5＋魔攻×0.5)×6），里面的占比不动；连着乘的（×6×1.5）只改第一个；「目标…时伤害×1.2」是条件，不动
static func scale_damage(t: String, k: float) -> String:
	if is_equal_approx(k, 1.0):
		return t
	var skip := []  # 不动的区间
	var stack := []
	for i in t.length():
		if t[i] in "(（":
			stack.append(i)
		elif t[i] in ")）" and not stack.is_empty():
			var from: int = stack.pop_back()
			if _rx("^(?:÷\\d+)?\\s*×\\s*\\d").search(t.substr(i + 1)) != null:
				skip.append([from, i])
	var out := ""
	var at := 0
	var last := -1
	for m in _rx("(?:×\\s*|合计(?:平均)?\\s*|约)(%s(?:[／/～~]%s)*)" % [_NUM, _NUM]).search_all(t):
		var s := m.get_start()
		var chained := s == last and m.get_string().begins_with("×")
		last = m.get_end()
		if chained or skip.any(func(x): return s > x[0] and s < x[1]) or t.left(s).ends_with("伤害"):
			continue
		out += t.substr(at, m.get_start(1) - at) + _list(m.get_string(1), k)
		at = m.get_end(1)
	return out + t.substr(at)


static func _list(v: String, k: float) -> String:
	var out := ""
	var at := 0
	for m in _rx(_NUM).search_all(v):
		out += v.substr(at, m.get_start() - at) + num(float(m.get_string()) * k)
		at = m.get_end()
	return out + v.substr(at)


## 「效果：」行里只改写明了「合计」的伤害数（连同同一句里「能力×数」），附带的持续伤害、追加招不归这一招的等级管
static func scale_effect(t: String, k: float) -> String:
	if is_equal_approx(k, 1.0) or _rx("合计\\s*×?\\s*\\d").search(t) == null:
		return t
	var f := func(v): return v * k
	t = _numbers(t, "(合计\\s*×?\\s*|(?:攻击|物攻|魔攻|防御|物防|魔防|抗性|物抗|魔抗|敏捷|行动速度|幸运)×)(%s)" % _NUM, f)
	return _numbers(t, "(伤害 ?[+＋])(%s)(?![\\d.]*%%)" % _NUM, f)


# ---- 装备 ----

## 这件上的技能等级词条对 a 不起作用（点的是别人，或 a 还没学会）
static func idle(a, item: Dictionary) -> bool:
	var e := XTianqiSkillAffix.entry_of(item) if on() and a is XActor and not item.is_empty() else {}
	if e.is_empty():
		return false
	var x: Dictionary = e.get("extra", {})
	return int(x.get("actor", 0)) != int(a.actor_id) or learned(a, int(x.get("skill", 0))) == 0


## 装备牌的行：那一条整行变灰
static func dim_rows(a, item: Dictionary, rows: Array) -> void:
	if not idle(a, item):
		return
	var line := XTianqiAffixText.entry_line(XTianqiSkillAffix.entry_of(item), XTianqiAffixTable.MAX_TIER, false)
	for r in rows:
		for q in r.get("nums", []):  # T907 装备卡：词条是数字项
			if str(q.get("key", "")) == XTianqiSkillAffix.KEY:
				q["dim"] = true
		if line != "" and str(r.get("text", "")).contains(line):
			r["dim"] = true
			r["color"] = XUiSkin.TEXT_3
			r.erase("spans")


static func dim_sections(a, item: Dictionary, sections: Array) -> void:
	for sec in sections:
		dim_rows(a, item, sec.get("rows", []) + ([sec] if sec.has("nums") else []))


## 归并后的这一招，身上学会的是哪个技能号（各阶段取最后学会的）；没学会返回 0。普通攻击恒为 1
static func learned(a, root: int) -> int:
	if root == XTianqiSkillLevel.ATTACK:
		return root
	var side: Array = XTianqiSkillLevel.row(a, root).get("sub", [])
	var own := XTianqiSkillLevel.ids_of(int(a.actor_id), root).filter(func(k): return a.skill_ids.has(int(k)) and not side.has(int(k)))
	return int(own[-1]) if not own.is_empty() else 0


## 换上之后等级有变的招 [{name, prefix, before, after, lost, gained}]；temp＝换上后的角色
static func changes(a, temp) -> Array:
	var out := []
	if not on() or not a is XActor or not temp is XActor:
		return out
	var roots: Array = XTianqiAffixBattle.skill_levels(a).keys()
	for r in XTianqiAffixBattle.skill_levels(temp):
		if not roots.has(r):
			roots.append(r)
	for r in roots:
		var id := learned(a, int(r))
		if id == 0:
			continue
		var x := info(a, id)
		var y := info(temp, id)
		if x.is_empty() or y.is_empty() or x.level == y.level:
			continue
		var name := "普通攻击" if id == XTianqiSkillLevel.ATTACK else str(XDB.rec("Skills", id).get("name", ""))
		out.append({"name": name, "prefix": prefix(temp, id, name), "before": x.level, "after": y.level,
			"lost": x.level >= x.top and y.level < y.top, "gained": y.level >= y.top and x.level < x.top})
	return out


## 换装预览的几行 [{text, color, spans}]；spans 第一段是金色的「极限·」（换上后到 13 级才有）
static func change_rows(a, temp) -> Array:
	var out := []
	for c in changes(a, temp):
		var up: bool = c.after > c.before
		var col := XUiSkin.UP if up else XUiSkin.DOWN
		var line := "%s %d → %d 级 %s" % [c.name, c.before, c.after, "▲" if up else "▼"]
		out.append({"text": c.prefix + line, "color": col, "spans": [[c.prefix, XUiSkin.GOLD], [line, col]] if c.prefix != "" else []})
		if c.lost:
			out.append({"text": "失去" + LIMIT, "color": XUiSkin.DOWN})
		elif c.gained:
			out.append({"text": "达到" + LIMIT, "color": XUiSkin.UP})
	return out


# ---- 上限提升：打过守层者时记下，回到大厅弹一次 ----

## XState.set_variable 写层数时调（before＝写之前的层数）
static func note_floor(s, before: float) -> void:
	if s != XState.current or not on() or not XTianqiSkillLevel.cap_on(s):
		return
	var now := XTianqiSkillLevel.cap(s)
	var was := XTianqiSkillLevel.cap_at(int(before))
	if now > was:
		var same: bool = not _risen.is_empty() and _risen[0] == s.get_instance_id()
		_risen = [s.get_instance_id(), now, _risen[2] if same else was]  # 没回大厅又抬一次：从最早那次写起


## 进大厅时取要弹的那句，取走就没了；没有返回空
static func hall_toast(map_id: int) -> String:
	if _risen.is_empty() or map_id != HALL_MAP or XState.current == null:
		return ""
	var r := _risen
	_risen = []
	return "技能等级上限　%d → %d" % [r[2], r[1]] if r[0] == XState.current.get_instance_id() and on() else ""
