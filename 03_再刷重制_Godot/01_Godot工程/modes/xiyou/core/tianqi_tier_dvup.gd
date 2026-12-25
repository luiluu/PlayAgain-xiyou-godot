class_name XTianqiTierDvup
extends RefCounted
## 【cc·天启篇·未经审查】T939（D536）装备等来源的技能增伤改按凡技、玄技、天技算。
## 原表备注 <SkillTypesDvupA／B／C> 不动，启封里读成：A→凡技、B→玄技、C→天技；一招命中哪一档看 XTianqiSkillCategory 的档次，
## 不再看技能备注的 <SkillTypes>。普攻不算技能，三档都不吃。伤害主流程（XDamage）和伤害总账封顶（XTianqiLedger）都从 types_of 取，口径只有这一处。
## 另号的再次释放（公共事件强制放的 2388、1347 这类，自己没有档次）按放它的那一招算：skill_categories.json 的 follow_of。
## 卡面文字也在显示时换（line／rows），原表和数据表不改。西游档、开关关着时全部原样。
## 回退：ENABLED = false

static var ENABLED := true

const LETTER := {"fanji": "A", "xuanji": "B", "tianji": "C"}
const TIER := {"A": "fanji", "B": "xuanji", "C": "tianji"}
const LAST_META := "t939_last_skill"


static func on(s = null) -> bool:
	return ENABLED and XTianqiSkillCategory.on(s)


# ---- 取值 ----

## 这一招吃哪几档技能增伤（返回备注标签的字母）
static func types_of(a, item: Dictionary, s = null) -> Array:
	if not a is XActor or XBattleLogic.is_item(item) or not on(s):
		var raw = item.get("meta", {}).get("SkillTypes")
		var parsed = JSON.parse_string(str(raw)) if raw != null else null
		return parsed if parsed is Array else []
	var l := str(LETTER.get(tier_of(a, int(item.get("id", 0))), ""))
	if tier_of(a, int(item.get("id", 0))) == "" and int(item.get("id", 0)) > 0:
		print("T939_NOTIER ", item.id, " ", item.get("name", ""), " ", a.actor_id)  # TMP939
	return [l] if l != "" else []


## 档次；自己没有档次的再次释放按放它的那一招
static func tier_of(a, skill_id: int) -> String:
	var t := XTianqiSkillCategory.tier_of(a, skill_id)
	if t != "":
		return t
	var from: Array = XTianqiSkillCategory._ensure().get("follow_of", {}).get(str(skill_id), [])
	if from.is_empty():
		return ""
	var last := int(a.get_meta(LAST_META, 0))
	for p in from:  # 同一个再放号有两招会放出来的（奥术波动的普攻和技能、江东飓风和江东狂风）：认刚出手的那一招
		if int(p) == last:
			return XTianqiSkillCategory.tier_of(a, last)
	return XTianqiSkillCategory.tier_of(a, int(from[0]))


## 主动出手时记下这一招（XBattleLogic.act）
static func note_act(logic, u, skill) -> void:
	if u is XActor and skill is Dictionary and not XBattleLogic.is_item(skill) and on(logic.state):
		var id := int(skill.get("id", 0))
		u.set_meta(LAST_META, u.attack_skill_id() if id == XTianqiSkillLevel.ATTACK else id)


# ---- 文字 ----

static var _phrase := RegEx.create_from_string("(?<![\\d.])(?:1\\s*[-～~–—]\\s*(30|40|45)|(40)\\s*[-～~–—、]\\s*45|(45|40|30))\\s*级?(?:独特)?(?:技能)?(?:[及、和]?\\s*[三3]阶)?(?:技能)?的?\\s*(?:(?:技能?)?(?:能)?伤(?:害)?(?:增加)?|(?<=技能)(?=\\s*[+＋]))\\s*([+＋-]?)(\\d*(?:\\.\\d+)?)")
static var _belongs := RegEx.create_from_string("[，,、；]?\\s*(?:该|此)?(?:技能)?(?:现在)?(?:视为|算作|属于|为)\\s*(?:1\\s*[-～~–—]\\s*)?(?:30|40|45)\\s*级?(?:的)?技能")
static var _belongs_only := RegEx.create_from_string("^(?:效果[：:])?\\s*(?:30|40|45)\\s*级技能$")
static var _tag := RegEx.create_from_string("<SkillTypesDvup([A-Za-z]+):\\s*([\\d.]+)%?>")
static var _pass := RegEx.create_from_string("<SkillPass\\d+:\\s*([\\d.]+)%>")
static var _code := RegEx.create_from_string("(?i)\\\\[a-z]+\\[[^\\]]*\\]")
static var _suit := RegEx.create_from_string("套装|羁绊|传承|[（(]\\d+[）)]")


## 「ABC」→ 技能伤害；其余逐档写
static func label(letters: String) -> String:
	if letters.length() >= 3:
		return "技能伤害"
	return "、".join(PackedStringArray(Array(letters.split("")).map(func(l): return XTianqiSkillCategory.tier_name(TIER[l])))) + "伤害"


## 备注里的 {字母: 数}
static func tags_of(note: String) -> Dictionary:
	var out := {}
	for m in _tag.search_all(note):
		out[m.get_string(1)] = float(out.get(m.get_string(1), 0.0)) + m.get_string(2).to_float()
	return out


## 一行说明：1-30级／40级／45级和三阶这类说法换成三档的叫法。note＝这件东西的备注：卡面和备注标签对不上时以标签为准（标签才是真加的）
static func line(text: String, note := "") -> String:
	if not (text.contains("30") or text.contains("4")) or not text.contains("技") or not on():
		return text
	var out := _belongs.sub(text, "", true)
	if out != text and ["", "效果：", "效果:"].has(_code.sub(out, "", true).strip_edges()) or _belongs_only.search(_code.sub(out, "", true).strip_edges()) != null:
		return ""
	out = out.replace("效果：，", "效果：").replace("效果:，", "效果:")
	var hits := _phrase.search_all(out)
	if hits.is_empty():
		return out
	var tags := {} if _suit.search(out) != null else tags_of(note)
	var said := {}
	var res := ""
	var at := 0
	for m in hits:
		res += out.substr(at, m.get_start() - at)
		at = m.get_end()
		if not m.get_string().contains("技"):
			res += m.get_string()
			continue
		if m.get_string().contains("独特"):  # 自己几招的专属加成（SkillPass），跟三档无关：只去掉等级段；备注里没有这个数的行是空话，去掉
			if not _pass.search_all(note).any(func(p): return is_equal_approx(p.get_string(1).to_float(), m.get_string(5).to_float())):
				return ""
			res += "独特技能伤害"
		else:
			var say := {"30": "A", "40": "AB", "45": "ABC"}.get(m.get_string(1), "BC" if m.get_string(2) != "" else {"30": "A", "40": "B", "45": "C"}.get(m.get_string(3), "")) as String
			var name := label(_letters(say, m.get_string(5).to_float(), tags, hits.size()))
			if said.has(name + m.get_string(5)):  # 三档拆成两句、数又一样：只写一句
				res = res.rstrip("，,、； ")
				if out.substr(at).begins_with("%"):
					at += 1
				continue
			said[name + m.get_string(5)] = true
			res += name
		if m.get_string(5) != "":
			res += " " + (m.get_string(4) if m.get_string(4) != "" else "+") + m.get_string(5)
	return res + out.substr(at)


static func _letters(say: String, value: float, tags: Dictionary, count: int) -> String:
	if tags.is_empty():
		return say
	var by_value := ""
	var all := ""
	for l in ["A", "B", "C"]:
		if tags.has(l):
			all += l
			if is_equal_approx(float(tags[l]), value):
				by_value += l
	if count == 1 and all.length() < 3:
		return all
	return by_value if by_value != "" else all if count == 1 else say


## 说明卡的行：[[文字, 字号, 颜色…]…]，整行没了的去掉
static func rows(list: Array, note: String) -> Array:
	if not on():
		return list
	var out := []
	for r in list:
		var t := line(str(r[0]), note)
		if t == "" and str(r[0]) != "":
			continue
		r[0] = t
		out.append(r)
	return out
