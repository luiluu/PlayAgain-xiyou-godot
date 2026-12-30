extends RefCounted
## 读字代码的钥匙（正则、关键句）和现行文案：从源码里抽钥匙，拿全部玩家说明去比，看哪条钥匙一处都配不上（T1001 返修 2）。
## 正则按最外层的「|」拆开，一个分支算一条：改字后漏跟的往往只是其中一支。

const FILES := ["core/tianqi_gear_card.gd", "core/tianqi_skill_category.gd", "core/tianqi_skill_text.gd", "core/tianqi_state_tip.gd", "core/tianqi_base.gd",
	"core/tianqi_skills.gd", "core/tianqi_weak_affix.gd", "core/tianqi_echo.gd", "core/tianqi_tier_dvup.gd", "core/tianqi_suits.gd", "core/tianqi_suit_fixed.gd",
	"core/tianqi_breaker_weapons.gd", "core/tianqi_brand_realm.gd", "core/tianqi_affix_battle.gd", "core/tianqi_gear_book_fx.gd", "core/tianqi_gear.gd", "core/tianqi_resist.gd",
	"core/tianqi_elements.gd", "core/tianqi_runewords.gd", "core/tianqi_orb_sets.gd", "core/tianqi_fukong.gd", "core/tianqi_attack_line.gd",
	"ui/help_card.gd", "ui/growth_help.gd", "ui/tianqi_card_fix.gd", "ui/tianqi_card_variance.gd"]
const HAN := "[\\x{4e00}-\\x{9fff}]"


static func _split(p: String) -> Array:
	var out := []
	var cur := ""
	var deep := 0
	var in_set := false
	var i := 0
	while i < p.length():
		var c := p[i]
		if c == "\\":
			cur += p.substr(i, 2)
			i += 2
			continue
		if c == "[":
			in_set = true
		elif c == "]":
			in_set = false
		elif not in_set and c == "(":
			deep += 1
		elif not in_set and c == ")":
			deep -= 1
		if c == "|" and deep == 0 and not in_set:
			out.append(cur)
			cur = ""
		else:
			cur += c
		i += 1
	out.append(cur)
	return out


## 全部钥匙：{钥匙: 出处文件}；普通句子前面加「=」
static func keys() -> Dictionary:
	var out := {}
	var han := RegEx.create_from_string(HAN)
	var lit := "\"((?:\\\\.|[^\"\\\\])*)\""
	var rx := RegEx.create_from_string("(?:\\b_p?rx|\\b_re|create_from_string|\\.compile)\\(\\s*" + lit + "(\\s*%)?")
	var plain := RegEx.create_from_string("\\.(?:contains|find|rfind|begins_with|ends_with|trim_prefix|trim_suffix|replace)\\(\\s*" + lit)
	var table := RegEx.create_from_string("^(?:static var|const)\\s+\\w*(?:RX|_RE)\\w*\\s*:?=")
	var any := RegEx.create_from_string(lit)
	for f in FILES:
		for ln in FileAccess.get_file_as_string("res://modes/xiyou/" + f).split("\n"):
			if str(ln).strip_edges().begins_with("#"):
				continue
			var got := []
			for m in rx.search_all(ln):
				got.append_array(_split(m.get_string(1).c_unescape() if m.get_string(2) == "" else m.get_string(1).c_unescape().replace("%s", "[^，。；\\n]{1,16}?").replace("%d", "\\d+").replace("%%", "%")))
			if table.search(ln) != null:
				for m in any.search_all(ln):
					got.append_array(_split(m.get_string(1).c_unescape()))
			for m in plain.search_all(ln):
				got.append("=" + m.get_string(1).c_unescape())
			for k in got:
				if han.search(k) != null and not out.has(k):
					out[k] = f
	return out


## 现行文案：技能、状态、装备、物品的说明（改写表已生效）、启封数据表里的句子；每句附带画出来的写法和按标点拆开的小句
static func corpus() -> String:
	var seen := {}
	var raw := {}
	var add := func(t: String) -> void:
		for ln in t.replace("\\n", "\n").split("\n"):
			var s := str(ln).strip_edges()
			if s != "":
				seen[s] = true
	var pos := RegEx.create_from_string("<pos=APs text=(.*?) size=")
	for t in ["Skills", "States", "Weapons", "Armors", "Items"]:
		for r in XDB.table(t):
			if not (r is Dictionary) or r.is_empty() or str(r.get("name", "")) == "":
				continue
			if t in ["Weapons", "Armors"]:  # 装备的启封说明在出件时才写上
				r = XTianqiSkills.gear_view(XGear.template(t.left(-1).to_lower(), int(r.id)))
			add.call(str(r.get("name", "")))
			add.call(str(r.get("description", "")))
			if t == "Skills":
				var sp: Dictionary = XTianqiSkills.spec(int(r.get("id", 0)))
				add.call(str(sp.get("kind", "")))
				for ln in sp.get("desc", []):
					add.call(str(ln))
			var note := str(r.get("note", "")) if t != "States" else str(r.get("note", "")) + "\n" + XTianqiGearCard._state_note_raw(r)
			raw[note] = true
			for m in pos.search_all(note):
				add.call(m.get_string(1))
			for ln in pos.sub(note, "", true).split("\n"):
				if not str(ln).strip_edges().begins_with("<"):
					add.call(str(ln))
	var walk := func(me: Callable, v) -> void:
		if v is Dictionary:
			for k in v:
				if not str(k).begins_with("_") and not str(k) in ["note_sub", "note_remove"]:
					me.call(me, v[k])
		elif v is Array:
			for x in v:
				me.call(me, x)
		elif v is String:
			add.call(v)
	for f in ["skill_categories", "abyss_weapons", "breaker_weapons", "weak_affix_table", "secret_books", "suit_template", "orb_sets", "actor_notes", "rewards"]:
		var p := "res://modes/xiyou/tianqi_data/%s.json" % f
		if FileAccess.file_exists(p):
			walk.call(walk, JSON.parse_string(FileAccess.get_file_as_string(p)))
	var colour := RegEx.create_from_string("\\\\+[cCiI]\\[\\d+\\]")
	var cut := RegEx.create_from_string("[，。；：:、（）()|]")
	var part := RegEx.create_from_string("[；;。]")
	var lead := RegEx.create_from_string("^[^：:，。；（(]{1,8}[：:]\\s*")
	var rest := RegEx.create_from_string("^(?:其余|其他)(?:每个)?(?:敌人|目标)\\s*")
	var all := {}
	for s in seen:
		for x in [s, colour.sub(s, "", true)]:
			for y in [x, XStatText.show(x), x.replace(" ", "")]:
				all[y] = true
				for z in part.sub(lead.sub(y, ""), "\n", true).split("\n"):
					all[str(z).strip_edges()] = true
					all[rest.sub(str(z).strip_edges(), "")] = true
				for z in cut.sub(y, "\n", true).split("\n"):
					all[str(z).strip_edges()] = true
	return "\n".join(PackedStringArray(all.keys() + raw.keys()))


static func missing(text: String) -> Array:
	var out := []
	var ks := keys()
	for k in ks:
		if str(k).begins_with("="):
			if not text.contains(str(k).substr(1)):
				out.append(k)
			continue
		var r := RegEx.create_from_string("(?m)" + str(k))
		if not r.is_valid() or r.search(text) == null:
			out.append(k)
	return out
