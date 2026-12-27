class_name XTianqiAffixText
extends RefCounted
## 天启篇词条的玩家文字（来源：天启篇词条重构设计稿 v0.3），模板在 tianqi_data/affix_text.json。
## 只做文字：数值一律从 XTianqiAffixTable 取来填进模板，文字表里不存数；不接装备界面、不掷词条、不碰存档。
## 行的样子：〔成色标记〕〔稀有标记〕〔光环前缀〕正文，如「物攻 +8%」「天·〔稀有〕每回合有 20% 几率多行动一次」
## 「玄·全队·八项属性 +5%」。成色叫凡、玄、天（D535），凡不标；连击固定 +1，不标成色。
## extra 传掷出来的变体：{"element": "fire"}（元素增伤、元素抗性）、{"variant": "draw"/"avoid"}（引敌／避敌）；
## 不传时行里写「某一系」「引敌／避敌 ±」，详细说明照样写全。
## Python 那边 03_转换工具/天启篇数据校验.py 的 affix_text 检查用同一套填法，改一边要改另一边。

const DATA := "res://modes/xiyou/tianqi_data/affix_text.json"
const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")

## 开关（T955 拍板 4）：true＝吸血词条详情与装备卡 Y 展开写全两层封顶（每段 10%、单次施放合计 20%）；false＝回退旧单层提示且不进 Y 展开
static var LIFESTEAL_CAST_CAP_TEXT := true

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(DATA):  # 发行包里没有（没发行的内容，见 发行内容审计.py）
			return {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = d if d is Dictionary else {}
	return _data


## 测试用：换掉文字表（传空字典＝下次重新读文件）
static func reload_table(d := {}) -> void:
	_data = d


static func entry(key: String) -> Dictionary:
	if key == XTianqiSkillAffix.KEY:
		return data().get(key, {})
	for x in data().get("affixes", []):
		if str(x.get("key", "")) == key:
			return x
	return {}


## 数字照表里原样：整数不带小数点，小数去掉尾零（0.5、1.5）
static func num_text(x) -> String:
	var f := float(x)
	if f == floorf(f):
		return str(int(f))
	var s := String.num(f, 6)
	return s.rstrip("0").rstrip(".") if "." in s else s


static func _fixed(key: String) -> bool:
	return bool(T.affix(key).get("fixed", false))


static func _list_names(list_key: String) -> Array:
	return T.data().get(list_key, []).map(func(e): return str(e.get("name", "")))


static func _element_name(key: String) -> String:
	for e in T.data().get("elements", []):
		if str(e.get("key", "")) == key:
			return str(e.get("name", ""))
	return ""


## 填模板要用的全部值；不能出（阶不够、键不认识）返回空字典
static func _fills(key: String, tier: int, grade: String, extra: Dictionary) -> Dictionary:
	var v = T.value(key, tier, grade)
	if v == null or entry(key).is_empty():
		return {}
	var a := T.affix(key)
	var d := data()
	var tier_names: Array = d.get("tier_names", [])
	var f := {
		"v": num_text(v),
		"tier": str(tier_names[tier - 1]) if tier - 1 < tier_names.size() else "",
		"elements": str(d.get("element_join", "、")).join(PackedStringArray(_list_names("elements"))),
	}
	var v2 = T.secondary_value(key, tier, grade)
	if v2 != null:
		f["v2"] = num_text(v2)
	var el := _element_name(str(extra.get("element", "")))
	f["element"] = el if el != "" else str(d.get("element_any", ""))
	var variants: Array = a.get("variants", [])
	if not variants.is_empty():
		f["variants"] = "、".join(PackedStringArray(variants.map(func(x): return str(x.name))))
		f["variant"] = str(a.get("name", ""))
		f["sign"] = str(d.get("variant_any_sign", ""))
		for x in variants:
			if str(x.key) == str(extra.get("variant", "")):
				f["variant"] = str(x.name)
				f["sign"] = str(d.get("variant_signs", {}).get(str(x.get("direction", "")), ""))
	for k in ["cap_total", "cap_per_hit_mhp"]:
		if a.has(k):
			f["cap"] = num_text(a[k])
	if key == "lifesteal":
		f["cast_cap"] = num_text(XTianqiLedger.split_cap_affix("lifesteal_per_cast_pct", 20.0))
	if a.get("condition", {}).has("rate"):
		f["rate"] = num_text(a.condition.rate)
	if a.has("turns"):
		f["turns"] = num_text(a.turns)
	if key == XTianqiSkillAffix.KEY:
		var who := int(extra.get("actor", 0))
		f["who"] = XTianqiSkillAffix.actor_name(who) if who > 0 else str(entry(key).get("any_who", ""))
		f["skill"] = XTianqiSkillAffix.skill_name(who, int(extra.get("skill", 0))) if who > 0 else str(entry(key).get("any_skill", ""))
		f["top"] = str(XTianqiSkillAffix.top())
	return f


static func _fill(template: String, f: Dictionary) -> String:
	return template.format(f)


## 正文（不带成色、稀有标记；光环带「全队·」前缀）。不能出返回 ""。
static func body(key: String, tier: int, grade: String, extra := {}) -> String:
	var f := _fills(key, tier, grade, extra)
	if f.is_empty():
		return ""
	var prefix := str(data().get("aura_prefix", "")) if str(T.affix(key).get("layer", "")) == "aura" else ""
	return prefix + _fill(str(entry(key).get("line", "")), f)


## 行首标记：[{text, color}]，先成色（普通没有；连击没有成色）、再稀有。color 是 XQuality.ICI_COLORS 的编号。
static func marks(key: String, tier: int, grade: String) -> Array:
	var f := _fills(key, tier, grade, {})
	if f.is_empty():
		return []
	var out := []
	var g: Dictionary = data().get("grades", {}).get(grade, {})
	if not _fixed(key) and str(g.get("mark", "")) != "":
		out.append({"text": _fill(str(g.mark), f), "color": g.get("color"), "grade": grade})
	if bool(T.affix(key).get("rare", false)):
		var r: Dictionary = data().get("rare", {})
		out.append({"text": str(r.get("mark", "")), "color": r.get("color")})
	return out


## 装备说明里的一行：标记＋正文。不能出返回 ""。
static func line(key: String, tier: int, grade: String, extra := {}) -> String:
	var b := body(key, tier, grade, extra)
	if b == "":
		return ""
	return "".join(PackedStringArray(marks(key, tier, grade).map(func(m): return str(m.text)))) + b


## 装备上一条词条的说明行：吸取来的（absorbed，T772）行首标〔吸〕。tier＝不带阶的条按第几阶算
## live＝技能等级词条点到的人还没学会时补一句；写死进装备说明的传 false（显示时由 desc_base_of 现补）
static func entry_line(a: Dictionary, tier := 1, live := true) -> String:
	var t := line(str(a.get("key", "")), int(a.get("tier", tier)), str(a.get("grade", "normal")), a.get("extra", {}))
	if live and t != "" and XTianqiSkillAffix.is_entry(a) and XTianqiSkillAffix.unlearned(a.get("extra", {})):
		t += str(entry(XTianqiSkillAffix.KEY).get("unlearned", ""))
	return ("〔吸〕" + t) if t != "" and bool(a.get("absorbed", false)) else t


## 正文颜色：极用金色，其余按层
static func line_color(key: String, grade: String) -> int:
	var g: Dictionary = data().get("grades", {}).get(grade, {})
	if not _fixed(key) and g.get("line_color") != null:
		return int(g.line_color)
	return int(data().get("layers", {}).get(str(T.affix(key).get("layer", "")), {}).get("color", 1))


## 给界面拼富文本：[{text, color}]，标记各用自己的颜色，正文用 line_color
static func segments(key: String, tier: int, grade: String, extra := {}) -> Array:
	var b := body(key, tier, grade, extra)
	if b == "":
		return []
	var out := marks(key, tier, grade)
	out.append({"text": b, "color": line_color(key, grade)})
	return out


## 查看词条时的完整说明：第一行「层词条 · 阶 · 成色」，再写效果、稀有、叠法，用换行分开。不能出返回 ""。
static func detail(key: String, tier: int, grade: String, extra := {}) -> String:
	var f := _fills(key, tier, grade, extra)
	if f.is_empty():
		return ""
	var d := data()
	var a := T.affix(key)
	var hf := f.duplicate()
	hf["layer"] = str(d.get("layers", {}).get(str(a.get("layer", "")), {}).get("name", ""))
	hf["grade"] = str(d.get("grades", {}).get(grade, {}).get("name", ""))
	var head := str(d.get("detail_header_fixed" if _fixed(key) else "detail_header", ""))
	var dt_tpl := str(entry(key).get("detail", ""))
	if key == "lifesteal" and (not LIFESTEAL_CAST_CAP_TEXT or not XTianqiAffixBattle.CAPS_V16):
		dt_tpl = "造成伤害的 {v}% 回复为自身生命；单次回复不超过自身最大生命的 {cap}%。"
	var lines := [_fill(head, hf), _fill(dt_tpl, f)]
	if bool(a.get("rare", false)):
		lines.append(str(d.get("rare", {}).get("detail", "")))
	var st := str(d.get("stack_text", {}).get(str(a.get("stack", "")), ""))
	if st != "":
		lines.append(st)
	return "\n".join(PackedStringArray(lines))


const _DETAIL_RULE_KEYS := ["final_damage", "first_strike", "last_stand", "headhunter", "skill_level", "recast", "combo", "reaction", "lifesteal"]


## 装备 Y 展开「完整说明」时追加的词条规则行（承接短行略去的相加/生效条件，T892 D514；T955 吸血两层封顶）
static func detail_rule_rows(obj: Dictionary) -> Array:
	if not XTianqi.active(XState.current) or obj.is_empty():
		return []
	var out := []
	for a in XTianqiWeaponAbsorb.entries(obj):
		if not (a is Dictionary):
			continue
		var k := str(a.get("key", ""))
		if not (k in _DETAIL_RULE_KEYS):
			continue
		if k == "lifesteal" and (not LIFESTEAL_CAST_CAP_TEXT or not XTianqiAffixBattle.CAPS_V16):
			continue
		var t := XTianqiWeaponAbsorb.entry_tier(a) if obj.get("qiyin") is Dictionary else int(a.get("tier", 1))
		var g := str(a.get("grade", "normal"))
		var extra: Dictionary = a.get("extra", {}) if a.get("extra") is Dictionary else {}
		var f := _fills(k, t, g, extra)
		if f.is_empty():
			continue
		var dt := _fill(str(entry(k).get("detail", "")), f)
		if dt != "":
			var el_txt := entry_line(a, t, false)
			var body_txt := body(k, t, g, extra)
			var tail := _rule_tail(body_txt, dt)
			out.append("· %s（%s）" % [el_txt, tail] if tail != "" else "· %s" % el_txt)
	return out


## 去掉 detail 开头与短行重复的前缀，避免 Y 展开出现「伤害 +15%：伤害 +15%，与……相加」（P3-4）
static func _rule_tail(short_body: String, dt: String) -> String:
	var s := dt.strip_edges().trim_suffix("。")
	if short_body != "" and s.begins_with(short_body):
		s = s.substr(short_body.length()).strip_edges()
		for sep in ["，", "：", "；", ":"]:
			if s.begins_with(sep):
				s = s.substr(sep.length()).strip_edges()
				break
		return s
	# 首击（first_strike）短行写「每回合第一次造成伤害的技能伤害 +X%」，detail 写「每回合自身首个伤害技能，伤害 +X%（同类相加）」
	if s.begins_with("每回合自身首个伤害技能，"):
		var p := s.find("（")
		if p >= 0 and s.ends_with("）"):
			return s.substr(p + 1, s.length() - p - 2)
		return s
	# 再释放（recast）短行已写「技能放完后 X% 概率再次释放」，detail 开头重述了同一句
	var idx := s.find("免费再放")
	if idx > 0:
		return s.substr(idx)
	return s


# ---- T827（D460）：天衣随机词条展示辅助（只读；发行空壳自动返回安全默认值） ----

static func tier_name(tier: int) -> String:
	var names: Array = data().get("tier_names", [])
	return str(names[tier - 1]) if tier >= 1 and tier <= names.size() else ""


## 装备上随机词条的阶位（首条的 tier；没有返回 0）
static func item_tier(item: Dictionary) -> int:
	var list = item.get("tianqi_affixes", null)
	if list is Array and not (list as Array).is_empty() and list[0] is Dictionary:
		return int(list[0].get("tier", 0))
	return 0


## 天衣是否启用独立随机词条展示（与 description 抬头拆分）：只认天启篇＋开关＋带随机词条的 15 件天衣
static func robe_split_affixes(obj) -> bool:
	if not (obj is Dictionary) or not XTianqiAffixRoll.YUNSHANG_ROBE_V1 or not XTianqiAffixRoll.on():
		return false
	if not XYunshang.is_robe(obj):
		return false
	var list = obj.get("tianqi_affixes", null)
	return list is Array and not (list as Array).is_empty()


## 说明卡／详情牌取装备简述原文：天启篇带随机词条的天衣只取 tianqi_desc_base，避免词条混进粉色抬头或最底说明桶
static func desc_base_of(obj: Dictionary) -> String:
	if robe_split_affixes(obj):
		return str(obj.get("tianqi_desc_base", obj.get("description", "")))
	return XTianqiSkillAffix.decorate(obj, str(obj.get("description", "")))


## 列表短标签数组（给仓库、装备候选、进阶选材用）：如 ["四阶", "极"]／["四阶", "稀有"]；非天启或无词条返回 []
static func item_summary_tags(item: Dictionary) -> Array:
	var out := []
	if XTianqiWeakCard.short_tag(item) != "":
		out.append("专属")  # T958：弱者专属武器列表小标，名字后展示、不与右列数量拼接
	if not XTianqiAffixRoll.YUNSHANG_ROBE_V1 or not XTianqiAffixRoll.on() or not XYunshang.is_robe(item):
		return out
	var list = item.get("tianqi_affixes", null)
	if not (list is Array) or (list as Array).is_empty():
		return out
	var tn := tier_name(item_tier(item))
	if tn != "":
		out.append(tn)
	var perfect_n := 0
	var rare_n := 0
	for a in list:
		if not (a is Dictionary):
			continue
		if str(a.get("grade", "")) == "perfect":
			perfect_n += 1
		if bool(T.affix(str(a.get("key", ""))).get("rare", false)):
			rare_n += 1
	if rare_n > 0:
		out.append("稀有")
	if perfect_n > 0:
		out.append("%s×%d" % [grade_name("perfect"), perfect_n] if perfect_n > 1 else grade_name("perfect"))
	return out


## 单行紧凑摘要（给旧选择窗／文本列表用）：如 "[四阶 · 极×1]"；无词条返回 ""
static func item_badge(item: Dictionary) -> String:
	var tags := item_summary_tags(item)
	return "[%s]" % " · ".join(PackedStringArray(tags)) if not tags.is_empty() else ""


## 天衣铺首页第 4 行规则提示：天启篇用随机词条口径，西游档返回 ""（沿用原句）
static func shop_rule_line(s: XState) -> String:
	if not XTianqiAffixRoll.YUNSHANG_ROBE_V1 or not XTianqiAffixRoll.on(s):
		return ""
	return "天衣自带随机词条，云裳等级越高，词条越强"


## 天衣铺制作中订单尾缀：天启篇显示阶位如 "（四阶）"，西游档返回 ""
static func order_tier_suffix(order: Dictionary, s: XState) -> String:
	if not XTianqiAffixRoll.YUNSHANG_ROBE_V1 or not XTianqiAffixRoll.on(s) or order.is_empty():
		return ""
	var spec = order.get("spec")
	if not (spec is Dictionary):
		return ""
	var tier := 0
	if int(spec.get(XTianqiAffixRoll.ROBE_VER_KEY, 0)) >= XTianqiAffixRoll.ROBE_AFFIX_VER:
		tier = item_tier(spec)
	if tier <= 0:
		tier = XTianqiAffixRoll.robe_tier_of(spec, s)
	var tn := tier_name(tier)
	return "（%s）" % tn if tn != "" else ""


## 天启篇领取天衣后的提示语（含件名、阶位、条数与极/稀有亮点）；西游档返回 ""
static func claim_robe_toast(item: Dictionary, s: XState) -> String:
	if not XTianqiAffixRoll.YUNSHANG_ROBE_V1 or not XTianqiAffixRoll.on(s) or not XYunshang.is_robe(item):
		return ""
	var list = item.get("tianqi_affixes", null)
	if not (list is Array) or (list as Array).is_empty():
		return ""
	var tn := tier_name(item_tier(item))
	var hi := []
	var perfect_n := 0
	var rare_n := 0
	for a in list:
		if not (a is Dictionary):
			continue
		if str(a.get("grade", "")) == "perfect":
			perfect_n += 1
		if bool(T.affix(str(a.get("key", ""))).get("rare", false)):
			rare_n += 1
	if rare_n > 0:
		hi.append("含稀有词条")
	if perfect_n > 0:
		hi.append("%s词条 %d 条" % [grade_name("perfect"), perfect_n])
	var tail := "，" + "、".join(PackedStringArray(hi)) if not hi.is_empty() else ""
	return "获得 %s（%s·%d条随机词条%s）" % [str(item.get("name", "")), tn, (list as Array).size(), tail]


static func _ici_color_css(code: int) -> String:
	return "#" + str(XQuality.ICI_COLORS.get(code, "ffffff"))


static func _ici_color_skin(code: int) -> Color:
	return XUiSkin.legacy_color(Color("#" + str(XQuality.ICI_COLORS.get(code, "ffffff"))))


## 旧说明卡（XHelpCard）天衣随机词条着色行
static func help_card_affix_rows(obj: Dictionary) -> Array:
	if not robe_split_affixes(obj):
		return []
	var list: Array = obj.get("tianqi_affixes", [])
	var tn := tier_name(item_tier(obj))
	var out := [["随机词条（%d条%s）" % [list.size(), "·" + tn if tn != "" else ""], 16, "#ffd65a", false, 0]]
	for a in list:
		if not (a is Dictionary):
			continue
		var k := str(a.get("key", ""))
		var t := int(a.get("tier", 1))
		var g := str(a.get("grade", "normal"))
		var text := entry_line(a, t)
		if text == "":
			continue
		out.append([text, 16, _ici_color_css(line_color(k, g)), false, 0])
	return out


## 成色叫法：凡、玄、天（D535；内部键 normal／fine／perfect 不改）
static func grade_name(grade: String) -> String:
	return str(data().get("grades", {}).get(grade, {}).get("name", ""))


## 成色色：和技能档次的凡技、玄技、天技同一组
static func grade_color(grade: String) -> Color:
	var k: String = {"normal": "fanji", "fine": "xuanji", "perfect": "tianji"}.get(grade, "fanji")
	return Color(str(XTianqiSkillCategory._ensure().get("tiers", {}).get(k, {}).get("color", "#c8c4bc")))


## 装备卡的随机词条：成色写成小方块、数字提到最前，按天、玄、凡排，同成色照原次序。没有数字打头的照原句写
static func card_items(obj: Dictionary) -> Array:
	var by := {"perfect": [], "fine": [], "normal": [], "": []}
	for a in XTianqiWeaponAbsorb.entries(obj):  # 七印装备的词条另存一处，这里一起取
		if not (a is Dictionary):
			continue
		var it := card_item(a, XTianqiWeaponAbsorb.entry_tier(a) if obj.get("qiyin") is Dictionary else int(a.get("tier", 1)))
		if not it.is_empty():
			by[str(it.grade)].append(it)
	return by.perfect + by.fine + by.normal + by[""]


## 一条词条 → {grade, num, name, text, pre?, tag?, tag_color?, tag_fill?, tip}。不能出返回空
static var _num_rx: RegEx
static func card_item(a: Dictionary, tier: int) -> Dictionary:
	var k := str(a.get("key", ""))
	var g := str(a.get("grade", "normal"))
	var extra: Dictionary = a.get("extra", {}) if a.get("extra") is Dictionary else {}
	var b := body(k, tier, g, extra)
	if b == "":
		return {}
	var fixed := _fixed(k) or k == XTianqiSkillAffix.KEY
	var it := {"key": k, "grade": "" if fixed else g, "num": "", "name": b, "text": b, "tip": tip_data(k, tier, g, extra)}
	if _num_rx == null:
		_num_rx = RegEx.create_from_string("^([^，；]+?) ([+−±]?\\d[\\d,.]*%?)$")
	var m := _num_rx.search(b)
	if m != null:
		var n := m.get_string(2)
		it.num = n if n[0] in ["+", "−", "±"] else "+" + n
		it.name = m.get_string(1)
	if bool(T.affix(k).get("rare", false)):
		it["pre"] = str(data().get("rare", {}).get("mark", ""))
	if bool(a.get("absorbed", false)):
		it["pre"] = "〔吸〕" + str(it.get("pre", ""))
	if not fixed:
		it["tag"] = grade_name(g)
		it["tag_color"] = grade_color(g)
		it["tag_fill"] = grade_fill(g)
	elif k == XTianqiSkillAffix.KEY:
		it["tag"] = "技"
		it["tag_color"] = XUiSkin.GOLD_LIGHT
		it["tag_fill"] = 0.13
	return it


## 成色小方块的底色深浅：凡只有框，玄淡，天浓
static func grade_fill(grade: String) -> float:
	return {"normal": 0.0, "fine": 0.13, "perfect": 0.26}.get(grade, 0.0)


## 点词条看到的：阶、成色、说明，和这一阶三种成色各是多少
static func tip_data(key: String, tier: int, grade: String, extra := {}) -> Dictionary:
	var fixed := _fixed(key) or key == XTianqiSkillAffix.KEY
	var kv := []
	if not fixed:
		for g in ["normal", "fine", "perfect"]:
			var b := body(key, tier, g, extra)
			if b != "":
				kv.append({"label": grade_name(g), "text": b, "label_color": grade_color(g), "color": XUiSkin.TEXT if g == grade else XUiSkin.TEXT_2})
	var lines := Array(detail(key, tier, grade, extra).split("\n", false))
	var nm := str(T.affix(key).get("name", ""))
	return {"name": nm if nm != "" else "技能等级", "kind": str(lines[0]).replace("词条", "") if not lines.is_empty() else "", "color": grade_color(grade) if not fixed else XUiSkin.GOLD_LIGHT,
		"effect": "".join(PackedStringArray(lines.slice(1))), "kv_rows": kv}


## 新皮肤详情牌（XSkinCard）天衣随机词条彩色行 [{text, color, spans}]
static func skin_affix_rows(obj: Dictionary) -> Array:
	if not (obj is Dictionary):
		return []
	var list = obj.get("tianqi_affixes", null)
	if not (list is Array) or (list as Array).is_empty():
		return []
	var out := []
	for a in list:
		if not (a is Dictionary):
			continue
		var k := str(a.get("key", ""))
		var t := int(a.get("tier", 1))
		var g := str(a.get("grade", "normal"))
		var extra: Dictionary = a.get("extra", {}) if a.get("extra") is Dictionary else {}
		var segs := segments(k, t, g, extra)
		if segs.is_empty():
			continue
		var spans := []
		var full := ""
		if bool(a.get("absorbed", false)):
			spans.append(["〔吸〕", XUiSkin.GOLD])
			full += "〔吸〕"
		for sg in segs:
			var tx := str(sg.get("text", ""))
			var col := grade_color(str(sg.grade)) if sg.has("grade") else _ici_color_skin(int(sg.get("color", 1)))
			spans.append([tx, col])
			full += tx
		out.append({"text": full, "color": _ici_color_skin(line_color(k, g)), "spans": spans})
	return out
