class_name XTianqiGearCard
## 【cc·天启篇·未经审查】T907：启封装备卡照技能面板的样子排——一项一行，左边两字名目，右边写数（D515）。
## 数从实际生效的能力读（stats()：特性、备注、元素增幅），过总账封顶表（XTianqiLedger.split_cap_line）再写（D528）；
## 原版说明只用来认「写了哪些项」和取数据里没有的文字。开场、命中挂的状态读状态本身的说明；换普攻读那一招的实际倍率和段数。
## 西游档不走这里（on() 守 XTianqi.active）；关掉 ENABLED 回到原来的说明行。

static var ENABLED := true

const XP := {0: "命中", 1: "闪避", 2: "暴击", 3: "避暴", 4: "魔闪", 5: "反射", 6: "反击", 7: "回生", 8: "回魔", 9: "回气"}
const PARAM := ["生命", "魔法", "物攻", "物抗", "魔攻", "魔抗", "敏捷", "幸运"]
const EL := {1: "物理", 2: "火焰", 3: "寒冰", 4: "雷电", 5: "大地", 6: "自然", 7: "奥术", 8: "神圣", 9: "黑暗"}
## 说明里的叫法 → 能力键（stats 的键）；按长的先认
const NAMES := {
	"暴击闪避率": ["x3"], "暴击闪避": ["x3"], "爆闪": ["x3"], "暴闪": ["x3"], "魔法闪避率": ["x4"], "魔法闪避": ["x4"], "魔闪": ["x4"],
	"魔法反射率": ["x5"], "魔法反射": ["x5"], "魔法反击": ["x5"], "所有闪避率": ["x1", "x3", "x4"], "所有闪避": ["x1", "x3", "x4"], "全闪避": ["x1", "x3", "x4"],
	"反击率": ["x6"], "反击": ["x6"], "暴击率": ["x2"], "暴击": ["x2"], "命中率": ["x0"], "命中": ["x0"], "闪避率": ["x1"], "闪避": ["x1"],
	"攻击速度": ["spd"], "攻速": ["spd"], "爆伤": ["crit"], "暴击伤害": ["crit"], "暴伤": ["crit"], "爆击伤害": ["crit"],
	"伤害": ["bonus"], "所有伤害": ["bonus"], "终伤": ["bonus"], "最终伤害": ["bonus"], "造成伤害": ["bonus"], "造成的伤害": ["bonus"],
	"全伤": ["el"], "全属性伤害": ["el"], "全属性伤": ["el"], "全元素伤": ["el"], "全元素伤害": ["el"], "所有元素伤害": ["el"], "所有元素伤": ["el"], "所有属性伤害": ["el"],
	"最大生命值": ["p0"], "最大生命": ["p0"], "生命上限": ["p0"], "生命值": ["p0"], "生命": ["p0"], "最大魔法值": ["p1"], "最大魔法": ["p1"], "魔法上限": ["p1"], "魔法": ["p1"],
	"物理攻击力": ["p2"], "物理攻击": ["p2"], "攻击力": ["p2"], "物攻": ["p2"], "防御力": ["p3"], "物理防御": ["p3"], "防御": ["p3"], "物防": ["p3"],
	"魔法攻击力": ["p4"], "魔法攻击": ["p4"], "魔攻": ["p4"], "魔法防御": ["p5"], "魔防": ["p5"], "敏捷": ["p6"], "幸运": ["p7"],
	"双攻": ["p2", "p4"], "双防": ["p3", "p5"], "双抗": ["p3", "p5"], "所有属性": ["p0", "p1", "p2", "p3", "p4", "p5", "p6", "p7"], "全属性": ["p0", "p1", "p2", "p3", "p4", "p5", "p6", "p7"],
	"受到攻击率": ["s0"], "再动": ["act"], "攻击次数": ["hits"], "再释放": ["again"], "魔法再释放": ["again"], "战技再释放": ["again"], "技能再次释放": ["again"],
}
## 装备上写了也不生效的（九线停用：再动、攻击次数、再释放），能力读不到就不写
const DEAD := ["act", "hits", "again"]
const TRIGGER := "战斗开始|战斗胜利|开战|每回合|每段|每次|击倒|击杀|概率|几率|持续|直到|普通攻击|普攻|施加|附加|附带|添加|使目标|使其|使敌|友军|友方|受到.*时|每级"

static var _res := {}


static func on(s = null) -> bool:
	return ENABLED and XTianqi.active(s if s != null else XState.current)


## 这件用新排法吗：七印、天衣有自己的专门牌面，不动
static func applies(obj: Dictionary) -> bool:
	if not on() or obj.is_empty() or not XHelpCard.kind_of(obj) in ["weapon", "armor"]:
		return false
	return not XTianqiQiyinEquip.is_qiyin(obj) and not XTianqiAffixText.robe_split_affixes(obj)


## 能力值的叫法：启封两字名（T888），西游档照系统词条
static func param_names() -> Array:
	return PARAM if on() else XDB.system().get("terms", {}).get("params", [])


static func _rx(p: String) -> RegEx:
	if not _res.has(p):
		_res[p] = RegEx.create_from_string(p)
	return _res[p]


static func _n(v: float) -> String:
	return XTianqiSkillCategory._fmt_num2(v)


static func _pct(v: float) -> String:
	return ("+" if v >= 0.0 else "−") + _n(absf(v) * 100.0) + "%"


# ======================================================================
# 实际能力
# ======================================================================

## 这件给的能力，按单件封顶算好。键：x0～9 命中等、s0～9、p0～7 属性倍率、spd、bonus 伤害、crit 爆伤、
## el:<系>、sk:<A/B/C>、skp:<技能>、wt:<武器类型>、flat 减伤、pen:<系> 无视防御、use:<All/Mf/Zj> 消耗、cri:<All/Mf/Zj/技能>、hits、act。raw 里是封顶前的数
static func stats(item: Dictionary) -> Dictionary:
	var out := {}
	var raw := {}
	if XTianqiGear.plain_mount(item):
		var row := XTianqiGear.mount_row(item)
		return {"cap": {"p6": float(row.agi) / 100.0, "preempt": float(row.preempt) / 100.0}, "raw": {}}
	var views := XTianqiGear.stat_list([item])
	var v: Dictionary = views[0] if not views.is_empty() else item
	var add := func(k: String, x: float) -> void: raw[k] = float(raw.get(k, 0.0)) + x
	for t in v.get("traits", []):
		var code := int(t.get("code", 0))
		var id := int(t.get("dataId", 0))
		var x := float(t.get("value", 0.0))
		match code:
			21: add.call("p%d" % id, x - 1.0)
			22: add.call("x%d" % id, x)
			23: raw["s%d" % id] = float(raw.get("s%d" % id, 1.0)) * x
			33: add.call("spd", x)
	for code in [34, 61]:
		for t in XTianqiLedger.nine_kept_traits_of(v, code):
			if code == 34 or int(t.get("dataId", 0)) == 0:
				add.call("hits" if code == 34 else "act", float(t.value))
	var sc := XActor._note_scans(str(v.get("note", "")))
	var flat := {}
	for m in sc[0]:
		flat[int(m[0])] = float(flat.get(int(m[0]), 0.0)) + float(m[1])
	if not flat.is_empty():
		if flat.size() >= 8 and flat.values().all(func(x): return x == flat.values()[0]):
			raw["flat"] = flat.values()[0]
		else:
			for e in flat:
				raw["flat:%d" % e] = flat[e]
	for m in sc[1]:
		if str(m[1]).contains("%"):
			add.call("pen:%d" % int(m[0]), XActor._num(m[1]) / 100.0)
	for m in sc[2]:
		add.call("sk:" + str(m[0]), XActor._num(m[1]) / 100.0)
	for m in sc[3]:
		add.call("wt:%d" % int(m[0]), XActor._num(m[1]) / 100.0)
	for m in sc[4]:
		add.call("bonus", float(m[0]) / 100.0)
	for m in sc[5]:
		add.call("crit", float(m[0]) / 100.0)
	for m in XActor._scan(str(v.get("note", "")), XActor.CRIT_PUSH_FIXED):
		add.call("cri:" + str(m[0]), float(m[1]) / 100.0)
	var meta: Dictionary = v.get("meta", {})
	for k in meta:
		var tag := str(k)
		if tag.begins_with("SkillPass") and str(meta[k]).contains("%"):
			add.call("skp:%d" % int(tag.substr(9)), XActor._num(meta[k]) / 100.0)
		elif tag.begins_with("ConsumeReduce"):
			add.call("use:" + tag.substr(13), XActor._num(meta[k]) / 100.0)
		elif tag.begins_with("passiveELUP") and XTianqiSkills.is_passive_elup_obj(v):
			add.call("el:%d" % int(tag.substr(11)), XActor._num(meta[k]) / 100.0)
	var amp: Dictionary = v.get("yep", {}).get("elementAmplify", {}) if v.get("yep") is Dictionary else {}
	for e in amp:
		if float(amp[e]) != 0.0:
			add.call("el:%d" % int(e), float(amp[e]))
	for k in raw:
		if absf(float(raw[k]) - (1.0 if str(k).begins_with("s") and str(k).length() == 2 else 0.0)) > 1e-9:
			out[k] = capped(v, k, float(raw[k]))
	return {"cap": out, "raw": raw}


## 单件最多能算到多少：额度从总账封顶表读，一件就超的写封顶值
static func capped(item: Dictionary, key: String, v: float) -> float:
	if key.begins_with("pen:"):  # 旧的无视抗性在启封折成无视防御
		var cfg := XTianqiLedger.def_ignore_cfg()
		return minf(v / float(cfg.ratio), float(cfg.pen_cap))
	if not XTianqiLedger.split_caps_on():
		return v
	var field := ""
	if key == "bonus" or key.begins_with("wt:"):
		field = "bonus_pct"
	elif key == "crit":
		field = "crit_pct"
	elif key.begins_with("sk"):
		field = "skill_pct"
	elif key.begins_with("el:"):
		field = "element_pct"
	elif key.length() == 2 and key.begins_with("p"):
		field = "param_pct"
	if field == "":
		return v
	var cap := XTianqiLedger.split_cap_line(XTianqiLedger._base_gear_bucket(item), field)
	return minf(v, cap) if cap >= 0.0 else v


# ======================================================================
# 能力 → 行
# ======================================================================

static func _element(e: int) -> String:
	return XHelpCard.element_name(e)


static func _skill(id: int) -> String:
	return "「%s」" % str(XDB.rec("Skills", id).get("name", ""))


const _ORDER := ["x2", "crit", "x0", "bonus", "el", "sk", "skp", "wt", "cri", "pen", "p", "x1", "x3", "x4", "x6", "x5", "flat", "x7", "x8", "x9", "s", "spd", "use", "hits", "act", "preempt"]


## 一项能力写成 [名目, 数]
static func stat_row(k: String, v: float) -> Array:
	if k == "pall":
		return ["属性", "全部 " + _pct(v)]
	if k.length() == 2 and k.begins_with("x"):
		return [XP[int(k[1])], _pct(v)]
	if k.length() == 2 and k.begins_with("p"):
		return [PARAM[int(k[1])], _pct(v)]
	if k.length() == 2 and k.begins_with("s"):
		match int(k[1]):
			0: return ["仇恨", "×" + _n(v)]
			1: return ["防御", "减伤效果 ×" + _n(v)]
			2: return ["受疗", "×" + _n(v)]
			4: return ["魔耗", "×" + _n(v)]
			5: return ["充能", "×" + _n(v)]
			6: return ["物伤", "受到 ×" + _n(v)]
			7: return ["魔伤", "受到 ×" + _n(v)]
			9: return ["经验", "×" + _n(v)]
		return ["特性", "×" + _n(v)]
	var sub := k.get_slice(":", 1) if k.contains(":") else ""
	match k.get_slice(":", 0):
		"spd": return ["攻速", ("+" if v >= 0.0 else "−") + _n(absf(v))]
		"bonus": return ["伤害", _pct(v)]
		"crit": return ["爆伤", _pct(v)]
		"el" when sub != "all" and _element(int(sub)) == "治疗": return ["治疗", _pct(v)]
		"el": return ["全系" if sub == "all" else _element(int(sub)), "伤害 " + _pct(v)]
		"sk": return ["技能", "%s %s" % [{"A": "1～30 级技能", "B": "40～45 级、三阶技能", "C": "45 级、三阶技能"}.get(sub, sub), _pct(v)]]
		"skp": return ["招式", "%s伤害 %s" % [_skill(int(sub)), _pct(v)]]
		"wt": return ["持械", "%s伤害 %s" % [str(XDB.system().weaponTypes[int(sub)]), _pct(v)]]
		"cri": return ["暴击", "%s %s" % [{"All": "全部技能", "Mf": "魔法", "Zj": "战技"}.get(sub, _skill(int(sub)) if sub.is_valid_int() else sub), _pct(v)]]
		"flat": return ["减伤", _n(v) if sub == "" else "%s伤害 %s" % [_element(int(sub)), _n(v)]]
		"pen": return ["破防", "无视防御 %s%%" % _n(v * 100.0) if sub == "all" else "%s伤害无视防御 %s%%" % [_element(int(sub)), _n(v * 100.0)]]
		"use": return ["消耗", "%s −%s%%" % [{"All": "全部技能", "Mf": "魔法", "Zj": "战技"}.get(sub, sub), _n(v * 100.0)]]
		"hits": return ["连击", "+%s" % _n(v)]
		"act": return ["再动", _pct(v)]
		"preempt": return ["先制", _pct(v)]
	return ["", ""]


## 全部能力行。同值的归成一行：九系都有写「全系」，八项属性都有写「全属性」，几招同值写在一起
static func stat_rows(cap: Dictionary) -> Array:
	var c := cap.duplicate()
	var el := range(1, 10).filter(func(e): return cap.has("el:%d" % e))
	if el.size() == 9 and el.all(func(e): return is_equal_approx(float(cap["el:%d" % e]), float(cap["el:1"]))):
		c["el:all"] = cap["el:1"]
		for k in cap:
			if str(k).begins_with("el:") and float(cap[k]) <= float(cap["el:1"]) + 1e-6:
				c.erase(k)
	var ps := range(8).filter(func(i): return cap.has("p%d" % i))
	if ps.size() == 8 and ps.all(func(i): return is_equal_approx(float(cap["p%d" % i]), float(cap.p0))):
		for i in 8:
			c.erase("p%d" % i)
		c["pall"] = cap.p0
	var by := {}
	for k in cap:
		var fam: String = str(k).get_slice(":", 0)
		if str(k).contains(":") and fam in ["pen", "skp", "cri"] and str(k).get_slice(":", 1).is_valid_int():
			var g := "%s|%s" % [fam, _n(float(cap[k]) * 100.0)]
			by[g] = by.get(g, []) + [int(str(k).get_slice(":", 1))]
			c.erase(k)
	var merged := {}
	for g in by:
		var fam2: String = g.get_slice("|", 0)
		var ids: Array = by[g]
		ids.sort()
		if fam2 == "pen":
			merged[g] = ["破防", "%s无视防御 %s%%" % ["" if ids.size() >= 8 else "、".join(PackedStringArray(ids.map(func(e): return _element(e)))) + "伤害", g.get_slice("|", 1)]]
		else:
			var nms := []
			for id in ids:
				var nm := _rx("·再释放").sub(_skill(id), "")
				if not nms.has(nm):
					nms.append(nm)
			merged[g] = ["招式", "%s%s %s%%" % ["".join(PackedStringArray(nms)), "伤害" if fam2 == "skp" else "暴击", ("+" if not g.get_slice("|", 1).begins_with("-") else "") + g.get_slice("|", 1)]]
		c[fam2 + ":" + g] = 1.0
	var keys := c.keys()
	var rank := func(k: String) -> int:
		for q in [k.get_slice(":", 0), k.left(1)]:
			if _ORDER.has(q):
				return _ORDER.find(q)
		return 99
	keys.sort_custom(func(a, b): return rank.call(a) < rank.call(b) or (rank.call(a) == rank.call(b) and str(a).naturalnocasecmp_to(str(b)) < 0))
	var out := []
	for k in keys:
		var r: Array = merged[str(k).substr(str(k).find(":") + 1)] if str(k).contains("|") else stat_row(k, float(c[k]))
		if r[0] != "" and r[1] != "":
			out.append({"label": r[0], "text": r[1], "color": XUiSkin.DOWN if float(c[k]) < 0.0 and not str(k).begins_with("use") else XUiSkin.TEXT, "key": k})
	return out


# ======================================================================
# 换普攻、挂状态、套装
# ======================================================================

## 这件把普攻换成哪一招：读那一招的范围、实际倍率和段数
static func attack_rows(note: String, actor) -> Array:
	var out := []
	for m in _rx("<Replace Attack:\\s*(\\d+)>").search_all(note):
		out.append({"label": "普攻", "text": skill_line(int(m.get_string(1)), actor), "color": XUiSkin.TEXT})
	for m in _rx("<Weapon Unleash (\\d+)%:\\s*(\\d+)>").search_all(note):
		out.append({"label": "普攻", "text": "%s%% 概率 %s" % [m.get_string(1), skill_line(int(m.get_string(2)), actor)], "color": XUiSkin.TEXT})
	return out


static func skill_line(id: int, actor) -> String:
	var sk := XDB.rec("Skills", id)
	var parts := []
	var scope := XTianqiSkillCategory.scope_text(sk, actor)
	if scope != "":
		parts.append(scope)
	var f := XTianqiSkillCategory.real_formula(sk, actor)
	if not f.is_empty():
		parts.append(XTianqiSkillCategory._with_hits(str(f.main), XTianqiSkillCategory.real_hits(sk)))
	var nm := "" if str(sk.get("name", "")) in ["攻击", "普通攻击"] else _skill(id)
	return nm + ("　" if nm != "" and not parts.is_empty() else "") + " · ".join(PackedStringArray(parts))


const _PUSH := [
	["<StartPushState(\\d+):\\s*(\\d+)%?>", "开场", "自身"], ["<StartWTPushState(\\d+):\\s*(\\d+)%?>", "开场", "全队"], ["<StartAEPushState(\\d+):\\s*(\\d+)%?>", "开场", "敌方全体"],
	["<PushState(\\d+):\\s*(\\d+)%?>", "命中", "目标"], ["<PushsubState(\\d+):\\s*(\\d+)%?>", "命中", "自身"], ["<RecPushState(\\d+):\\s*(\\d+)%?>", "治疗", "目标"],
]


## 开场、命中、治疗时挂的状态：几率、对象、状态名、效果、回合都读数据
static func push_rows(note: String) -> Array:
	var out := []
	for p in _PUSH:
		for m in _rx(p[0]).search_all(note):
			var st := XDB.rec("States", int(m.get_string(1)))
			var nm := str(st.get("name", "")).strip_edges()
			if st.is_empty() or nm == "" or nm == "0":
				continue
			var pct := int(m.get_string(2))
			var eff := state_effect(st)
			var turns := XTianqiStateTip.turns_text(st).replace("~", "～")
			var t: String = ("%d%% 概率" % pct if pct < 100 else "") + str(p[2]) + ("附加" if p[1] != "开场" else "") + "「%s」" % nm
			if eff != "" and eff != nm:
				t += "　" + eff
			if turns != "" and turns != "本场战斗" and turns != "常驻" and not eff.contains("回合"):
				t += "，" + turns
			out.append({"label": p[1], "text": _space(t), "color": XUiSkin.TEXT})
	return out


## 状态的效果。没写说明、照特性拼出来的「最大生命 90%」改成「最大生命 −10%」
static func state_effect(st: Dictionary) -> String:
	var t := XTianqiStateTip.effect_text(st)
	if t.contains("所有伤害") and _rx("(?<!所有)伤害\\s*[+]").search(t) != null:
		t = t.replace("所有伤害", "全系伤害")
	t = _clean(t)
	var rates := {}
	for tr in st.get("traits", []):
		if int(tr.get("code", 0)) == 21:
			rates["%s %s%%" % [["最大生命", "最大魔法", "物攻", "物抗", "魔攻", "魔抗", "敏捷", "幸运"][int(tr.dataId)], _n(float(tr.value) * 100.0)]] = true
	if not rates.is_empty():
		for m in _rx("(?:^|(?<=[，；、 ]))(最大生命|最大魔法|物攻|物抗|魔攻|魔抗|敏捷|幸运) (\\d+(?:\\.\\d+)?)%").search_all(t):
			if rates.has(m.get_string()):
				t = t.replace(m.get_string(), "%s %s" % [m.get_string(1), _pct(float(m.get_string(2)) / 100.0 - 1.0)])
	return t.replace("所有闪避率", "全闪避").replace("所有闪避", "全闪避")


static func suit_ids(obj: Dictionary) -> Array:
	var eq = obj.get("equipment", {})
	var out := []
	for v in (eq.get("suits", []) if eq is Dictionary else []):
		if not out.has(int(v)) and not XTianqiSuitFixed.is_fixed_suit(int(v)):
			out.append(int(v))
	return out


## 套装的成员（同名的只算一件）：[{name, key}]；全库扫一遍，记下来
static var _members := {}
static func members(sid: int) -> Array:
	if _members.is_empty():
		for db in ["Weapons", "Armors"]:
			for r in XDB.table(db):
				if r is Dictionary and str(r.get("name", "")) != "" and r.get("equipment") is Dictionary:
					for v in r.equipment.get("suits", []):
						if not _members.has(int(v)):
							_members[int(v)] = []
						if not (_members[int(v)] as Array).any(func(x): return x.name == str(r.name)):
							_members[int(v)].append({"name": str(r.name), "key": "%s:%d" % [db, int(r.id)]})
	return _members.get(sid, [])


static func suit_rows(obj: Dictionary, actor, lines: Array) -> Array:
	var out := []
	for sid in suit_ids(obj):
		var nm := XTianqiSuitFixed.display_name(sid, str(XDB.rec("EquipSuits", sid).get("name", "")))
		var mem := members(sid)
		if nm == "" or mem.size() < 2:
			continue
		var worn := []
		if actor is XActor:
			for e in actor.equip_list():
				if e is Dictionary and sid in suit_ids(e):
					worn.append(str(XDB.rec("Weapons" if str(e.kind) == "weapon" else "Armors", int(e.get("base", e.get("id", 0)))).get("name", "")))
		out.append({"label": "套装", "text": "%s　%d / %d" % [nm, worn.size(), mem.size()], "color": XUiSkin.GOLD_LIGHT})
		var left := mem.filter(func(x): return not worn.has(x.name) and x.name != str(obj.get("baseName", obj.get("name", ""))))
		if not left.is_empty():
			out.append({"label": "还差", "text": "、".join(PackedStringArray(left.map(func(x): return x.name))), "color": XUiSkin.TEXT_2})
	for l in lines:
		var m := _rx("^套装\\s*[：:]?\\s*(?:(.*?))?[（(](\\d+)(?:件)?[）)]\\s*[：:]?\\s*(.*)$").search(l)
		if m == null:
			out.append({"label": "套装", "text": _clean(_rx("^套装[：:]?\\s*").sub(l, "")), "color": XUiSkin.TEXT})
			continue
		var body := m.get_string(3).strip_edges()
		if body.begins_with("(") and body.ends_with(")") or body.begins_with("（") and body.ends_with("）"):
			body = body.substr(1, body.length() - 2)
		out.append({"label": "%s 件" % m.get_string(2), "text": _clean(body), "color": XUiSkin.TEXT, "need": int(m.get_string(2))})
	return out


# ======================================================================
# 说明文字
# ======================================================================

static func _space(s: String) -> String:
	return XTianqiSkillCategory._space_cjk_num(s)


## 原版说明里剩下的句子：口语换掉、属性名统一、加减号和空格统一
static func _clean(raw: String) -> String:
	var t := raw.strip_edges().replace("%%", "%").replace("＋", "+").replace("－", "-").replace("％", "%").replace("\"", "").replace("*", "×")
	for p in [["你的任何伤害都?会?", "伤害"], ["造成任何伤害(?:都)?会?", "造成伤害时"], ["为(?:敌人|对方|目标)(?:附加|施加|添加)", "附加"], ["对(?:敌人|对方|目标)(?:附加|施加)", "附加"],
			["(?:都)?有?(\\d+(?:\\.\\d+)?%)的?(?:几率|概率)", "$1 概率"], ["使(?:敌人|目标|其)的?", ""], ["提高自身", "自身"], ["当你", ""], ["你的", ""], ["你", ""],
			["(?:受到的)?所有伤害(?:降低|减少)", "减伤 "], ["提高(\\d)", "+$1"], ["增加(\\d)", "+$1"], ["降低(\\d)", "-$1"], ["[xX](?=\\d)", "×"],
			["物理(?:伤害)?抵抗", "物理抗性"], ["伤害抵抗", "抗性"], ["双防", "双抗"], ["物理防御(?:力)?|物防", "物抗"], ["魔法防御(?:力)?|魔防", "魔抗"], ["(?<=\\d)能量|能量(?=\\s*[+\\-\\d])", " TP"], ["法力", "魔法"],
			["([物火冰雷土风圣暗奥]|物理|火焰|寒冰|雷电|大地|自然|神圣|黑暗|奥术|虚空|混沌)伤(?!害)", "$1伤害"], ["爆伤|暴伤", "暴击伤害"]]:
		t = _rx(p[0]).sub(t, p[1], true)
	t = XTianqiSkillCategory._tidy_prose(t)
	t = t.replace("物防", "物抗").replace("魔防", "魔抗").replace("暴击伤害", "爆伤")
	t = _rx("(?<![\\d～~a-zA-Z])-(?=\\d)").sub(t, "−", true)
	t = _rx("([\\x{4e00}-\\x{9fff}」])([+−×])(?=\\d)").sub(t, "$1 $2", true)
	return _rx("^[，；、\\s]+|[，；、。\\s]+$").sub(_space(t), "", true)


static func _bare(s: String) -> String:
	return _rx("[\\s\\p{P}\\p{S}]+").sub(s, "", true)


## 括号外按分隔号拆句
static func _split(s: String) -> Array:
	var out := []
	var buf := ""
	var deep := 0
	s = _rx("(?<=率)(?=(?:暴击|命中|闪避|反击)率)|(?<=终伤)(?=爆伤)").sub(_rx("([+*xX×\\-]\\d+(?:\\.\\d+)?%?) +(?=[\\x{4e00}-\\x{9fff}])").sub(s, "$1，", true), "、", true)
	for ch in s:
		if ch in "(（「":
			deep += 1
		elif ch in ")）」":
			deep -= 1
		if deep <= 0 and ch in "，,；;。/":
			out.append(buf)
			buf = ""
		else:
			buf += ch
	out.append(buf)
	return out.map(func(x): return str(x).strip_edges()).filter(func(x): return x != "")


## 一句是不是「名目＋数」：是就返回它说的能力键，不是返回空
static func _keys_of(clause: String, st: Dictionary, note: String) -> Array:
	var t := _rx("^(?:且|并|你的|其)+").sub(clause, "").replace("＋", "+").replace("－", "-").replace("−", "-").replace("％", "%").replace(" ", "")
	var m := _rx("^(.+?)(?:提高|增加|降低|减少)?([+\\-xX×*]|(?<=[高加低少率抗抵御]))(\\d+(?:\\.\\d+)?)%?$").search(t)
	if m == null:
		return []
	var nm := _rx("(?:提高|增加|降低|减少)$").sub(m.get_string(1), "")
	if _rx("受到的?(?:所有|直接)?伤害|^减伤$|^免伤$").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("flat"))
	if _rx("无视.*(?:抵抗|抗性|防御)").search(nm) != null:
		var pk := st.keys().filter(func(k): return str(k).begins_with("pen"))
		return pk if not pk.is_empty() else ["dead"]
	if _rx("消耗").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("use"))
	if _rx("技能.*暴击|(?:战技|魔法)暴击").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("cri"))
	if _rx("\\d.*技能?伤|三阶").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("sk:"))
	if _rx("使用.*(?:时)").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("wt:"))
	var keys := []
	for part in _rx("[、，和及与]").sub(nm, "|", true).split("|", false):
		var p := str(part)
		if NAMES.has(p):
			for k in NAMES[p]:
				if k == "el":
					keys.append_array(st.keys().filter(func(q): return str(q).begins_with("el:")))
				else:
					keys.append(k)
			continue
		var hit := false
		for e in range(1, 16):  # 「火焰伤害」「大地伤」
			var en := _element(e)
			if en != "" and p in [en + "伤害", en + "伤", en, en.left(1) + "伤"]:
				keys.append("el:%d" % e)
				hit = true
		for k in st:
			if str(k).begins_with("skp:") and _bare(p).length() >= 2 and (_bare(p).begins_with(_bare(_skill(int(str(k).get_slice(":", 1))))) or _bare(_skill(int(str(k).get_slice(":", 1)))).begins_with(_bare(p).trim_suffix("伤害"))):
				keys.append(k)
				hit = true
		if not hit:
			return []
	return keys


## 正在核数时记下：没有能力撑着的句子（XTianqiGearCard.trace 非空时才记）
static var trace = null


## 说明行 → {extra: 附加行, suits: 套装原句, levels: 等级, owner: 专属, growth: 成长}
static func parse(obj: Dictionary, lines: Array, st: Dictionary, note: String, has_push: bool, has_attack: bool) -> Dictionary:
	var out := {"extra": [], "suits": [], "owner": "", "growth": [], "learn": []}
	var base := _bare(str(obj.get("name", "")))
	for raw in lines:
		var t := str(raw).replace("\\lock[1]", "").strip_edges()
		var uniq := t.begins_with("◆唯一")
		t = _rx("^◆唯一\\s*").sub(t, "")
		if t.begins_with("套装"):
			out.suits.append(t)
			continue
		t = _rx("^(?:固有)?(?:特效|效果|符石)\\s*[：:]\\s*").sub(t, "")
		var mo := _rx("^专属[：:]\\s*(.+)$").search(t)
		if mo != null:
			out.owner = mo.get_string(1)
			continue
		t = _rx("法宝等级上限随楼层提升[，,；;]?").sub(t, "")
		if t == "" or t.begins_with("无级别") or _rx("^使用等级\\d+$").search(t) != null:
			continue
		if _rx("随(?:使用者|人物|玩家)?等级提[升高]").search(t) != null:
			var g := _rx("[（(](.*)[）)]").search(t)
			var gt := g.get_string(1) if g != null else t
			out.growth.append(_clean(_rx("随(?:使用者|人物|玩家)?等级提[升高]").sub(gt, "随等级提升")))
			continue
		# 「名字(…)」：名字和装备名一样、或里面全是数，就只留里面的
		var fx := ""
		var inner := t
		var mn := _rx("^([^，；（(]{1,12})[（(](.*)[）)]$").search(t)
		if mn != null and _keys_of(mn.get_string(1), st, note).is_empty():
			fx = mn.get_string(1).strip_edges()
			inner = mn.get_string(2)
		if has_attack and _rx("普通攻击|普攻").search(inner) != null:
			var keep := []
			for c in _split(inner):
				if _rx("普通攻击|普攻|合计|每段.*×|^(?:物理|魔法)攻击×|每次一段|属性同|^每段(?:物理|魔法)").search(c) == null:
					keep.append(_clean(c))
			if not keep.is_empty():
				out.extra.append({"label": "普攻", "text": "，".join(PackedStringArray(keep))})
			continue
		if has_push and _rx("战斗开始|开战|任何伤害|附带|附加|施加|造成伤害.*时|提高自身|治疗时").search(inner) != null:
			var keep2 := _split(inner).filter(func(c): return not _keys_of(c, st, note).is_empty())
			if trace != null and keep2.is_empty():
				trace.append(["push", t])
			continue
		var rest := []
		var trig := _rx(TRIGGER).search(inner) != null
		for c in _split(inner):
			var keys := _keys_of(c, st, note)
			if not keys.is_empty() and not trig:
				if keys == ["x1"] and not st.has("x1") and st.has("x4") and _bare(c).ends_with(_n(float(st.x4) * 100.0)):
					continue  # 原版把魔法闪避写成了闪避率，照能力写「魔闪」
				if keys == ["bonus"] and not st.has("bonus") and st.has("el:1"):
					continue  # 「所有伤害」给的是各系伤害
				var live := keys.filter(func(k): return st.has(k))
				if live.is_empty() and trace != null:
					trace.append(["dead" if keys.all(func(k): return DEAD.has(k) or k == "dead") else "none", c])
				if not live.is_empty() or keys.all(func(k): return DEAD.has(k) or k == "dead"):
					continue
			elif not keys.is_empty() and keys.all(func(k): return st.has(k)) and _rx(TRIGGER).search(c) == null and not _rx("持续|直到|战斗开始|每").search(inner):
				continue
			if _rx("变?为?必[定中]").search(c) != null and note.contains("<SkillCertainHit"):
				continue
			if not trig and not keys.is_empty():  # 数据里读不到、说明写了的（多半在单件套里），照样一项一行
				var mv := _rx("([+\\-−xX×*]?)\\s*(\\d+(?:\\.\\d+)?)%\\s*$").search(c)
				if mv != null and mv.get_string(1) in ["+", "-", "−", "＋"]:
					for k in keys:
						var sr := stat_row(k, capped(obj, k, float(mv.get_string(2)) / 100.0 * (1.0 if mv.get_string(1) in ["+", "＋"] else -1.0)))
						out.extra.append({"label": sr[0], "text": sr[1]})
					continue
			rest.append(c)
		if rest.is_empty():
			continue
		var txt := _clean("，".join(PackedStringArray(rest)))
		if txt == "":
			continue
		if fx != "" and not base.contains(_bare(fx)) and not _bare(fx).contains(base) and trig:
			txt = "「%s」　%s" % [fx, txt]
		out.extra.append({"label": "附加", "text": txt + (" · 唯一" if uniq and trig else "")})
	for m in _rx("<SkillCertainHit:\\s*([\\d,\\s]+)>").search_all(note):
		for id in m.get_string(1).split(",", false):
			out.extra.push_front({"label": "招式", "text": _skill(int(id)) + "必中"})
	return out


# ======================================================================
# 整张卡
# ======================================================================

## 全部栏目：{cells 属性, rows 名目行, detail 完整规则, desc 风味, sub 小字}
static func build(obj: Dictionary, actor = null) -> Dictionary:
	var rows := XHelpCard.detail_rows(obj, 300.0)
	var tags := XHelpCard.section_tags(rows, obj)
	var lines := []
	var weak := []
	var desc := []
	var plain_lines := []
	var in_weak := false
	for i in rows.size():
		var t := str(XHelpCard.plain(str(rows[i][0]))).replace("\\lock[1]", "").strip_edges()
		if tags[i] == "gap" or t == "":
			continue
		in_weak = in_weak or (i > 0 and XTianqiWeakCard.is_head(t))
		if in_weak:
			weak.append(t)
		elif tags[i] == "desc":
			desc.append_array(Array(t.split("\n", false)))
		elif tags[i] in ["affix", "effect", "growth", "now", "formula"]:
			for ln in t.split("\n", false):
				lines.append(str(ln).strip_edges())
	var mount := XTianqiGear.plain_mount(obj)
	var st: Dictionary = stats(obj).cap
	var view := XHelpCard.gear_note_views(obj)
	var note := str(view.get("note", ""))
	var cells := []
	if not mount:
		var ps: Array = XTianqiGear.effective_params(obj).duplicate()
		if XMagicWeapon.is_magic(obj):  # 法宝：等级带来的属性一起算
			for i in mini(8, ps.size()):
				ps[i] = roundf(XTianqiGear.fabao_param(obj, i)) if XTianqiGear.fabao_applies(obj) else float(ps[i]) + roundf(XActor.magic_param(obj, i))
		for i in mini(8, ps.size()):
			if float(ps[i]) != 0.0:
				cells.append([PARAM[i], ("−" if float(ps[i]) < 0.0 else "") + str(absi(int(ps[i])))])
	var kv := []
	if XMagicWeapon.is_magic(obj) and not mount:
		kv.append({"label": "等级", "text": "%d / %d" % [int(XMagicWeapon.effective_level(obj)), int(XMagicWeapon.max_level(obj))], "color": XUiSkin.TEXT})
	kv.append_array(stat_rows(st))
	var detail := []
	if not mount:
		# 随机词条单列：说明里同样的句子不再写
		var affix := []
		for a in XTianqiAffixText.skin_affix_rows(obj):
			affix.append({"label": "词条", "text": a.text, "color": a.color, "spans": a.spans})
		var known := affix.map(func(x): return _bare(str(x.text)))
		var dup := func(l) -> bool: return known.any(func(k): return k != "" and _bare(_rx("^(?:特效|词条)[：:]").sub(str(l), "")).begins_with(k))
		lines = lines.filter(func(l): return not dup.call(l))
		desc = desc.filter(func(l): return not dup.call(l))
		var atk := attack_rows(note, actor)
		var push := push_rows(note)
		var p := parse(obj, lines, st, note, not push.is_empty(), not atk.is_empty())
		kv.append_array(atk)
		kv.append_array(p.extra.filter(func(e): return e.label == "普攻"))
		p.extra = p.extra.filter(func(e): return e.label != "普攻")
		kv.append_array(push)
		for e in p.extra:
			e["color"] = e.get("color", XUiSkin.TEXT)
			kv.append(e)
		for g in p.growth:
			kv.append({"label": "成长", "text": g, "color": XUiSkin.UP})
		kv.append_array(affix)
		if not weak.is_empty():
			for w in weak:
				kv.append({"label": "专属", "text": w, "color": XUiSkin.GOLD_LIGHT})
		elif p.owner != "":
			kv.append({"label": "专属", "text": p.owner, "color": XUiSkin.TEXT_2})
		kv.append_array(suit_rows(obj, actor, p.suits))
		for r in XTianqiAffixText.detail_rule_rows(obj):
			if str(r).contains("（"):
				detail.append(str(r).trim_prefix("· "))
	kv = _tidy(kv)
	var d2 := []
	for x in desc:
		if _bare(x) != "" and not _bare(str(obj.get("name", ""))).contains(_bare(x)) and _rx("^(?:武器|防具)?(?:种类|类型)[：:]").search(str(x).strip_edges()) == null:
			d2.append(str(x).strip_edges())
	var lv := int(obj.get("meta", {}).get("req_level", 0))
	return {"cells": cells, "rows": kv, "detail": detail, "desc": "\n".join(PackedStringArray(d2)), "sub": "%d 级" % lv if lv > 1 else ""}


## 同一句只写一遍；连着几行同名目只第一行写
static func _tidy(rows: Array) -> Array:
	var seen := {}
	var out := []
	var prev := ""
	for r in rows:
		var k := str(r.label) + "|" + _bare(str(r.text))
		if str(r.text) == "" or seen.has(k):
			continue
		seen[k] = true
		var q: Dictionary = r.duplicate()
		q["head"] = r.label
		if r.label == prev:
			q["label"] = ""
		prev = r.label
		out.append(q)
	return out


## 详情牌（XSkinCard 的数据）换成新排法
static func dress(d: Dictionary, obj: Dictionary, actor = null) -> void:
	var b := build(obj, actor)
	var secs := []
	if not b.cells.is_empty():
		secs.append({"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "base", "cells": b.cells})
	if not b.rows.is_empty():
		secs.append({"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "gear_kv", "kv_rows": b.rows})
	d["sections"] = secs
	d["desc"] = ""
	if b.desc != "":  # 背景文字放最后，不挤上面的数
		secs.append({"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "flavor", "rows": Array(str(b.desc).split("\n")).map(func(l): return {"text": l, "color": XUiSkin.TEXT_3})})
	if b.sub != "":
		d["subtitle"] = " · ".join(PackedStringArray([str(d.get("subtitle", "")), b.sub].filter(func(x): return x != "")))
	d.erase("detail_sections")
	if not b.detail.is_empty():
		d["detail_sections"] = [{"title": "完整规则", "rows": b.detail.map(func(t): return {"text": str(t), "color": XUiSkin.TEXT_2})}]
	if XTianqiStateTip.on():
		d["state_hints"] = XTianqiStateTip.extract_hints(obj)


## 展开页（XSkinGearDetail）用的平铺行：[{label, text, color}]，没名目的行（等级、背景、完整规则）不带 label
static func flat_rows(obj: Dictionary, actor = null) -> Array:
	var b := build(obj, actor)
	var out := []
	for i in range(0, b.cells.size(), 2):
		var pair: Array = b.cells.slice(i, i + 2)
		out.append({"label": pair[0][0], "text": pair[0][1] + ("" if pair.size() < 2 else "　　%s　%s" % [pair[1][0], pair[1][1]]), "color": XUiSkin.TEXT})
	out.append_array(b.rows)
	if b.desc != "":
		for l in str(b.desc).split("\n", false):
			out.append({"text": l, "color": XUiSkin.TEXT_3})
	if not b.detail.is_empty():
		out.append({"text": "完整规则", "color": XUiSkin.GOLD})
		for d in b.detail:
			out.append({"text": str(d), "color": XUiSkin.TEXT_2})
	return out
