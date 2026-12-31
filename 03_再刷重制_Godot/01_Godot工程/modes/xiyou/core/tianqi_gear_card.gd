class_name XTianqiGearCard
## 【cc·天启篇·未经审查】T907：启封装备卡照技能面板的样子排——一项一行，左边两字名目，右边写数（D515）。
## 数从实际生效的能力读（stats()：特性、备注、元素增幅），过总账封顶表（XTianqiLedger.split_cap_line）再写（D528）；
## 原版说明只用来认「写了哪些项」和取数据里没有的文字。开场、命中挂的状态读状态本身的说明；换普攻读那一招的实际倍率和段数。
## 西游档不走这里（on() 守 XTianqi.active）；关掉 ENABLED 回到原来的说明行。

static var ENABLED := true

const XP := {0: "命中", 1: "闪避", 2: "暴击率", 3: "暴击闪避", 4: "魔闪", 5: "反射", 6: "反击", 7: "回生", 8: "回魔", 9: "TP 回复"}
const PARAM := ["生命", "魔法", "物攻", "物抗", "魔攻", "魔抗", "行动速度", "幸运"]
## 说明里的叫法 → 能力键（stats 的键）；按长的先认
const NAMES := {
	"暴击闪避率": ["x3"], "暴击闪避": ["x3"], "爆闪": ["x3"], "暴闪": ["x3"], "魔法闪避率": ["x4"], "魔法闪避": ["x4"], "魔闪": ["x4"],
	"魔法反射率": ["x5"], "魔法反射": ["x5"], "魔法反击": ["x5"], "所有闪避率": ["x1", "x3", "x4"], "所有闪避": ["x1", "x3", "x4"], "全闪避": ["x1", "x3", "x4"],
	"反击率": ["x6"], "反击": ["x6"], "暴击概率": ["x2"], "暴击几率": ["x2"], "暴击率": ["x2"], "暴击": ["x2"], "命中率": ["x0"], "命中": ["x0"], "闪避率": ["x1"], "闪避": ["x1"],
	"攻击速度": ["hits"], "攻速": ["hits"], "爆伤": ["crit"], "暴击伤害": ["crit"], "暴伤": ["crit"], "爆击伤害": ["crit"],
	"伤害": ["bonus"], "伤害加成": ["bonus"], "所有伤害": ["bonus"], "终伤": ["bonus"], "最终伤害": ["bonus"], "造成伤害": ["bonus"], "造成的伤害": ["bonus"],
	"全伤": ["el"], "全属性伤害": ["el"], "全属性伤": ["el"], "全元素伤": ["el"], "全元素伤害": ["el"], "所有元素伤害": ["el"], "所有元素伤": ["el"], "所有属性伤害": ["el"],
	"最大生命值": ["p0"], "最大生命": ["p0"], "生命上限": ["p0"], "生命值": ["p0"], "生命": ["p0"], "最大魔法值": ["p1"], "最大魔法": ["p1"], "魔法上限": ["p1"], "魔法值": ["p1"], "魔法": ["p1"],
	"生命值自动回复": ["x7"], "魔法值自动回复": ["x8"],
	"物理攻击力": ["p2"], "物理攻击": ["p2"], "攻击力": ["p2"], "物攻": ["p2"], "防御力": ["p3"], "物理防御": ["p3"], "防御": ["p3"], "物防": ["p3"],
	"魔法攻击力": ["p4"], "魔法攻击": ["p4"], "魔攻": ["p4"], "魔法防御": ["p5"], "魔防": ["p5"], "敏捷": ["p6"], "幸运": ["p7"],
	"双攻": ["p2", "p4"], "双防": ["p3", "p5"], "双抗": ["p3", "p5"], "所有属性": ["p0", "p1", "p2", "p3", "p4", "p5", "p6", "p7"], "全属性": ["p0", "p1", "p2", "p3", "p4", "p5", "p6", "p7"],
	"受到攻击率": ["s0"], "受到攻击概率": ["s0"], "受击率": ["s0"], "治疗值": ["eln:10"], "受到的回复效果": ["s2"], "受治疗效果": ["s2"], "魔法消耗率": ["s4"],
	"能量获取率": ["s5"], "TP获取率": ["s5"], "能量补充率": ["s5"], "回复效果": ["s2"], "经验获取率": ["s9"], "能量恢复率": ["x9"], "TP恢复率": ["x9"], "最大能量值": ["tpmax"], "能量上限": ["tpmax"], "TP上限": ["tpmax"],
	"魔法反击率": ["x6"], "全反击": ["x6"], "再动": ["act"], "行动速度": ["p6"], "攻击次数": ["hits"], "再释放": ["again"], "魔法再释放": ["again"], "战技再释放": ["again"], "技能再次释放": ["again"], "战技回响": ["again"], "魔法回响": ["again"],
}
## 装备上写了也不生效的（九线停用：再动、攻击次数、再释放），能力读不到就不写
const DEAD := ["act", "hits", "again"]
const TRIGGER := "战斗开始|战斗胜利|开战|每回合|每段|每次|击倒|击杀|概率|几率|持续|直到|普通攻击|普攻|施加|附加|附带|添加|使目标|使其|使敌|友军|友方|受到.*时|每级"

static var _res := {}


static func on(s = null) -> bool:
	return ENABLED and XTianqi.active(s if s != null else XState.current)


## 这件用新排法吗：启封的武器、防具都是（七印装备、天衣也一样）
static func applies(obj: Dictionary) -> bool:
	return on() and not obj.is_empty() and XHelpCard.kind_of(obj) in ["weapon", "armor"]


## 能力值的叫法：启封两字名（T888），西游档照系统词条
static func param_names() -> Array:
	return PARAM if on() else XDB.system().get("terms", {}).get("params", [])


static func _rx(p: String) -> RegEx:
	if not _res.has(p):
		_res[p] = RegEx.create_from_string(p)
	return _res[p]


## 开页时先把要整份读的几张表备好（套装成员、状态说明）：不然头一次切到带套装、带状态的装备会顿一下。只做一次
static var _warmed := false
static func warm() -> void:
	if _warmed or not on():
		return
	_warmed = true
	members(0)
	state_effect(XDB.rec("States", 1))


static func _n(v: float) -> String:
	return XTianqiSkillCategory._fmt_num2(v)


static func _signed(v: float) -> String:
	return ("+" if v >= 0.0 else "−") + _n(absf(v))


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
	raw = _collect(v)
	var ups := XMagicWeapon.level_up_trait_object(item) if XMagicWeapon.is_magic(item) else {}
	if not ups.is_empty():  # 升级继承特性：法宝每级叠一份（XMagicWeapon.trait_objects）
		for t in ups.get("traits", []):
			if int(t.get("code", 0)) == 22:
				var uk := "x%d" % int(t.dataId)
				raw[uk] = float(raw.get(uk, 0.0)) + float(t.value) * int(XMagicWeapon.combat_level(item))
	var parts := source_parts(v)
	for k in raw:
		if absf(float(raw[k]) - (1.0 if _is_rate(k) else 0.0)) > 1e-9:
			out[k] = capped(v, k, float(raw[k])) if not parts.has(k) else _capped_parts(v, k, float(raw[k]), parts[k])
	return {"cap": out, "raw": raw}


## 这件的数里有多少来自宝珠、强化、符文之语：{能力键: {桶: 数}}。总账里它们各有各的额度（XTianqiLedger.passive_buckets），
## 不能跟装备本体合在一起封顶
static func source_parts(v: Dictionary) -> Dictionary:
	var out := {}
	var put := func(k: String, b: String, x: float) -> void:
		if absf(x) > 1e-9:
			out[k] = out.get(k, {})
			out[k][b] = float(out[k].get(b, 0.0)) + x
	if not XTianqiLedger.split_caps_on() or not v.has("kind"):
		return out
	var orb := XTianqiLedger.orb_amplify(v)
	for e in orb:
		put.call("el:%d" % int(e), "orb", float(orb[e]))
	var enh := XTianqiLedger.upgrade_amplify(v)
	for e in enh:
		put.call("el:%d" % int(e), "enhance", float(enh[e]))
	for t in v.get("traits", []):   # 宝珠回生另走一条额度，不进角色自带的 10%（XTianqiLedger.cap_actor_hrg）
		if t.has("_codexOrb") and int(t.get("code", 0)) == XBattler.TRAIT_XPARAM and int(t.get("dataId", -1)) == 7:
			put.call("x7", "orb", maxf(0.0, float(t.value)))
	var tpl := XTianqiLedger._runeword_template(v)
	if not tpl.is_empty():
		var amp: Dictionary = tpl.get("yep", {}).get("elementAmplify", {})
		for e in amp:
			put.call("el:%d" % int(e), "runeword", float(amp[e]))
		var sc := XTianqiLedger._scan_passive_obj(tpl)
		put.call("bonus", "runeword", float(sc.globalHarmRi))
		put.call("crit", "runeword", float(sc.critHarmRi))
		for t in sc.skillTypeDvup:
			put.call("sk:" + str(t), "runeword", float(sc.skillTypeDvup[t]))
		for w in sc.SkETypeHarmRi:
			put.call("wt:%d" % int(w), "runeword", float(sc.SkETypeHarmRi[w]))
		for i in sc.skillPass:
			put.call("skp:%d" % int(i), "runeword", float(sc.skillPass[i]))
	return out


static func _capped_parts(v: Dictionary, k: String, total: float, parts: Dictionary) -> float:
	var out := 0.0
	var rest := total
	for b in parts:
		rest -= float(parts[b])
		var cap := XTianqiLedger.split_cap_regen("orb_pct", 45.0) if k == "x7" else XTianqiLedger.split_cap_line(b, _cap_field(k))
		out += minf(float(parts[b]), cap) if cap >= 0.0 else float(parts[b])
	return out + (capped(v, k, rest) if absf(rest) > 1e-9 else 0.0)


## 连乘的项（1＝没有）
static func _is_rate(k: String) -> bool:
	return k.length() == 2 and k.begins_with("s") or k == "steal" or k.get_slice(":", 0) in ["rate", "sr", "dr"]


## 一件装备或一个被动技能写了多少能力（没封顶）。passive* 里属性、TP 上限、免疫这几个只有写在技能上才生效
static func _collect(v: Dictionary) -> Dictionary:
	var raw := {}
	var add := func(k: String, x: float) -> void: raw[k] = float(raw.get(k, 0.0)) + x
	var st_elem_add := v.has("restriction") and XTianqiLedger.ELEM_RESIST_CAP and XTianqi.active(XState.current)
	for t in v.get("traits", []):
		var code := int(t.get("code", 0))
		var id := int(t.get("dataId", 0))
		var x := float(t.get("value", 0.0))
		match code:
			21: add.call("p%d" % id, x - 1.0)
			22: add.call("x%d" % id, x)
			23: raw["s%d" % id] = float(raw.get("s%d" % id, 1.0)) * x
			33: pass  # T977：原版攻击速度没人读，启封不显示
			11:
				if st_elem_add:  # 启封我方状态元素承伤相加，不是相乘（XTianqiLedger.actor_element_rate）
					raw["rate:%d" % id] = float(raw.get("rate:%d" % id, 1.0)) + (x - 1.0)
				else:
					raw["rate:%d" % id] = float(raw.get("rate:%d" % id, 1.0)) * x
			13: raw["sr:%d" % id] = float(raw.get("sr:%d" % id, 1.0)) * x
			12: raw["dr:%d" % id] = float(raw.get("dr:%d" % id, 1.0)) * x
			14: raw["imm:%d" % id] = 1.0
	for code in [34, 61]:
		if code == 61 and XTianqiLedger.uncap_actions_on() and v.has("restriction") and int(v.get("id", 0)) in XTianqiLedger.LEGACY_APLUS_STATES:
			continue  # T826：启封已清掉 4 件旧装开局再动状态（244/690/764/805）与精神酒（652）的 trait 61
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
	var pen_seen := {}  # 同一件上完全相同的标签只算一次（同 XActor 的被动合计）
	for m in sc[1]:
		if str(m[1]).contains("%") and not pen_seen.has(str(m)):
			pen_seen[str(m)] = true
			add.call("pen:%d" % int(m[0]), XActor._num(m[1]) / 100.0)
	for m in XTianqiTierDvup.split(sc[2], v):  # T939
		add.call("sk:" + str(m[0]), XActor._num(m[1]) / 100.0)
	for m in sc[3]:
		add.call("wt:%d" % int(m[0]), XActor._num(m[1]) / 100.0)
	for m in sc[4]:
		add.call("bonus", float(m[0]) / 100.0)
	for m in sc[5]:
		add.call("crit", float(m[0]) / 100.0)
	for m in XActor._scan(str(v.get("note", "")), XActor.CRIT_PUSH_FIXED):
		add.call("cri:" + str(m[0]), float(m[1]) / 100.0)
	for m in XActor._scan(str(v.get("note", "")), "(?i)<EnemyRaceBo(\\d+)\\s*:\\s*([+-]?[\\d.]+)%?\\s*>"):  # 同 XDamage._race_factors
		add.call("race:%d" % int(m[0]), float(m[1]) / 100.0)
	var meta: Dictionary = v.get("meta", {})
	for k in meta:
		var tag := str(k)
		if tag.begins_with("SkillPass") and str(meta[k]).contains("%"):
			add.call("skp:%d" % int(tag.substr(9)), XActor._num(meta[k]) / 100.0)
		elif tag.begins_with("ConsumeReduce"):
			add.call("use:" + tag.substr(13), XActor._num(meta[k]) / 100.0)
		elif tag.begins_with("passiveELUP") and (v.has("stypeId") or XTianqiSkills.is_passive_elup_obj(v)):
			add.call("el:%d" % int(tag.substr(11)), XActor._num(meta[k]) / 100.0)
	var amp: Dictionary = v.get("yep", {}).get("elementAmplify", {}) if v.get("yep") is Dictionary else {}
	for e in amp:
		if float(amp[e]) != 0.0:
			add.call("el:%d" % int(e), float(amp[e]))
	var ampn: Dictionary = v.get("yep", {}).get("elementAmplifyN", {}) if v.get("yep") is Dictionary else {}
	for e in ampn:
		if float(ampn[e]) != 0.0:
			add.call("eln:%d" % int(e), float(ampn[e]))
	if v.has("stypeId"):  # 技能上的被动标签
		for m in _rx("<passive(PBST|XPBST|SPBST)(\\d):\\s*([+-]?[\\d.]+)(%?)\\s*>").search_all(str(v.get("note", ""))):
			var n := float(m.get_string(3))
			match m.get_string(1):
				"PBST": add.call(("pb" if m.get_string(4) != "" else "pf") + m.get_string(2), n / 100.0 if m.get_string(4) != "" else n)
				"XPBST": add.call("x" + m.get_string(2), n / 100.0)
				"SPBST": raw["s" + m.get_string(2)] = float(raw.get("s" + m.get_string(2), 1.0)) + n / 100.0
		for m in _rx("<passiveEXTTP:\\s*([+-]?[\\d.]+)").search_all(str(v.get("note", ""))):
			add.call("tpmax", float(m.get_string(1)))
		for m in _rx("<passiveSTREG(\\d+)").search_all(str(v.get("note", ""))):
			raw["imm:%d" % int(m.get_string(1))] = 1.0
		for m in _rx("<passive(WPNM|ARMM)(\\d+):\\s*([+-]?[\\d.]+)(%?)\\s*>").search_all(str(v.get("note", ""))):
			var nw := float(m.get_string(3))
			var pw := m.get_string(4) != ""
			add.call(("wpn" if m.get_string(1) == "WPNM" else "arm") + ("p" if pw else "f") + ":" + str(int(m.get_string(2))), nw / 100.0 if pw else nw)
		if v.get("meta", {}).has("passiveIRUP"):  # 掉率只从技能上读（XTianqiDrop.sources_of）；写在装备上的那份没人读
			var n2 := XActor._num(v.meta.passiveIRUP)
			var rw := XTianqiDrop.rework_value(int(v.get("id", 0)))
			raw["drop"] = (n2 if not is_nan(rw) and is_equal_approx(rw, n2) else XTianqiDrop.tier(n2)) / 100.0
	if v.has("restriction") and STATE_SPBST_LIVE and state_fx_on():
		for m in _rx("<passiveSPBST(\\d):\\s*([+-]?[\\d.]+)%?\\s*>").search_all(str(v.get("note", ""))):
			raw["s" + m.get_string(1)] = float(raw.get("s" + m.get_string(1), 1.0)) + float(m.get_string(2)) / 100.0
	if v.has("restriction"):  # 状态上的吸血倍率标签（<DBHPLSteal: N%>，如极度冰寒 60%）
		for m in _rx("(?i)<DBHPLSteal:\\s*([+-]?[\\d.]+)%>").search_all(str(v.get("note", ""))):
			raw["steal"] = float(raw.get("steal", 1.0)) * (float(m.get_string(1)) / 100.0)
	return raw


## 单件最多能算到多少：额度从总账封顶表读，一件就超的写封顶值
static func capped(item: Dictionary, key: String, v: float) -> float:
	if key == "hits":  # 攻击速度：装备合起来、自带合起来各最多 +100%（XTianqiAttackLine.gear_pct、XTianqiLedger.own_attack_times）
		return minf(v, 1.0)
	if key.begins_with("pen:"):  # 旧的无视抗性在启封折成无视防御
		var cfg := XTianqiLedger.def_ignore_cfg()
		return minf(v / float(cfg.ratio), float(cfg.pen_cap))
	if not XTianqiLedger.split_caps_on():
		return v
	if key == "x7" and v > 0.0:  # 装备自带回生与状态同走 10% 上限（XTianqiLedger.cap_actor_hrg）
		return minf(v, XTianqiLedger.split_cap_regen("actor_pct", 10.0))
	if key.begins_with("rate:"):  # 元素承伤：免疫折成抗性，一件最多减到额度为止（XTianqiLedger.actor_element_rate）
		var imm = XTianqiLedger.split_caps().get("immunity_fold", {})
		var res := 1.0 - v if v > 0.0 else float(imm.get("resist_pct", 30) if imm is Dictionary else 30) / 100.0
		return 1.0 - minf(res, XTianqiLedger.split_cap_line("equip", "element_resist_pct", 0.30)) if not item.has("stypeId") else v
	var field := _cap_field(key)
	if field == "":
		return v
	var cap := XTianqiLedger.split_cap_line(XTianqiLedger.bucket_of(item) if (item.has("stypeId") or item.has("autoRemovalTiming")) else XTianqiLedger._base_gear_bucket(item), field)
	return minf(v, cap) if cap >= 0.0 else v


static func _capped_state(st: Dictionary, key: String, v: float, self_cap: bool) -> float:
	if key.begins_with("pen:"):
		var cfg := XTianqiLedger.def_ignore_cfg()
		return minf(v / float(cfg.ratio), float(cfg.pen_cap))
	if not self_cap or not XTianqiLedger.split_caps_on():
		return v
	if key == "el:10":  # 治疗增幅不走元素增伤封顶
		return v
	var field := _cap_field(key)
	if field == "" or field == "param_pct":  # self 线只封 bonus/crit/skill/element，不封属性倍率
		return v
	var cap := XTianqiLedger.split_cap_line("self", field)
	return minf(v, cap) if cap >= 0.0 else v


static func _cap_field(key: String) -> String:
	var field := ""
	if key == "bonus":
		field = "bonus_pct"
	elif key == "crit":
		field = "crit_pct"
	elif key.begins_with("sk") or key.begins_with("wt:"):
		field = "skill_pct"
	elif key.begins_with("el:"):
		field = "element_pct"
	elif key.length() == 2 and key.begins_with("p"):
		field = "param_pct"
	return field


# ======================================================================
# 能力 → 行
# ======================================================================

static func _element(e: int) -> String:
	return XHelpCard.element_name(e)


## 数据里没写名字、但真会打出来的招（名字照「普通攻击变成往生秘传枪法」那句）。别的没名字的招全库没有出口，不写
const NAMELESS := {6289: "往生秘传枪法"}


static func _skill(id: int) -> String:
	var nm := str(NAMELESS.get(id, XDB.rec("Skills", id).get("name", ""))).strip_edges()
	return "「%s」" % nm if nm != "" else ""   # 没有名字的内部招：不写空书名号


## 卡按来源分段（D535）：基础属性｜固有加成｜整句的特效｜随机词条｜套装，段间细线、不写段名。每一行、每一项都带 group
const GROUPS := ["基础属性", "固有加成", "特效", "随机词条", "套装"]


## 敌人备注 <EnemyRace: N> 的族（跟 CodexRaces 的七族不是一回事）。亡灵、恶魔、龙族照原版装备和技能说明的叫法，其余按这一号下的敌人归
const RACES := {1: "野兽", 2: "亡灵", 3: "人形", 4: "龙族", 5: "元素", 6: "恶魔", 7: "巨人", 8: "灵魂", 9: "植物", 10: "妖精", 11: "机械", 12: "外界"}


const _ORDER := ["x2", "crit", "x0", "x6", "x1", "x4", "x3", "eln:10", "el:10", "flat", "rate", "s6", "s7", "s8", "s0",
	"pall", "pfall", "p", "x5", "x7", "x8", "x9", "s", "steal", "spd", "tpmax", "use", "hits", "act", "preempt", "bonus", "race", "el", "eln", "wt", "pen", "cri", "sk", "skp", "drop", "imm"]


## 技能增伤的三档。T939（D536）起按凡技、玄技、天技算，叫法走 XTianqiTierDvup.label；这张表只在它的开关关着时用（那时看 <SkillTypes> 标签）
const _SK := {"A": "1～30 级技能", "B": "40 级技能", "C": "45 级、三阶技能",
	"AB": "1～40 级技能", "AC": "1～30 级、45 级、三阶技能", "BC": "40～45 级、三阶技能", "ABC": "1～45 级、三阶技能"}


## 一项能力写成 [名目, 数]
static func stat_row(k: String, v: float) -> Array:
	if k == "pall":
		return ["属性", "全部 " + _pct(v)]
	if k == "pfall":
		return ["属性", "全部 " + _signed(v)]
	if k.length() == 3 and k.begins_with("pf"):
		return [PARAM[int(k[2])], _signed(v)]
	if k.length() == 3 and k.begins_with("pb"):
		return ["基础", PARAM[int(k[2])] + " " + _pct(v)]
	if k.length() == 2 and k.begins_with("x"):
		return [XP[int(k[1])], _pct(v)]
	if k.length() == 2 and k.begins_with("p"):
		return [PARAM[int(k[1])], _pct(v)]
	if k.length() == 2 and k.begins_with("s"):
		match int(k[1]):
			0: return ["仇恨", "×" + _n(v)]
			1: return ["防御", "减伤效果 ×" + _n(v)]
			2: return ["受疗", "×" + _n(v)]
			3: return ["药效", "药剂回复 ×" + _n(v)]
			4: return ["魔耗", "×" + _n(v)]
			5: return ["充能", "×" + _n(v)]
			6: return ["承伤", "物理 " + _pct(v - 1.0)]
			7: return ["承伤", "魔法 " + _pct(v - 1.0)]
			8: return ["承伤", "地形 " + _pct(v - 1.0)]
			9: return ["经验", "×" + _n(v)]
		return ["特性", "×" + _n(v)]
	var sub := k.get_slice(":", 1) if k.contains(":") else ""
	match k.get_slice(":", 0):
		"tpmax": return ["TP", "TP 上限 " + _signed(v)]
		"eln": return ["治疗", "每次 " + _signed(v)] if _element(int(sub)) == "治疗" else ["增伤", "每段%s伤害 %s" % [_element(int(sub)), _signed(v)]]
		"rate": return ["承伤", "%s %s" % ["所有元素" if sub == "all" else "所有伤害" if sub == "dmg" else _element(int(sub)), _pct(v - 1.0)]]
		"imm": return ["免疫", str(XDB.rec("States", int(sub)).get("name", ""))]
		"bonus": return ["增伤", "伤害 " + _pct(v)]
		"crit": return ["爆伤", _pct(v)]
		"el" when sub != "all" and sub != "nonphys" and _element(int(sub)) == "治疗": return ["治疗", _pct(v)]
		"el": return ["增伤", ("全系" if sub == "all" else "除物理外全系" if sub == "nonphys" else _element(int(sub))) + " " + _pct(v)]
		"sk": return ["技能", "%s %s" % [XTianqiTierDvup.label(sub) if XTianqiTierDvup.on() else str(_SK.get(sub, sub)), _pct(v)]]
		"skp" when _skill(int(sub)) != "": return ["招式", "%s伤害 %s" % [_skill(int(sub)), _pct(v)]]
		"wt": return ["持械", "%s伤害 %s" % ["任意武器" if sub == "0" else str(XDB.system().weaponTypes[int(sub)]), _pct(v)]]
		"cri": return ["暴击率", "%s %s" % [{"All": "全部技能", "Mf": "魔法", "Zj": "战技"}.get(sub, _skill(int(sub)) if sub.is_valid_int() else sub), _pct(v)]]
		"flat": return ["承伤", "每段%s %s" % ["" if sub == "" else _element(int(sub)) + "伤害", ("−" if v >= 0.0 else "+") + _n(absf(v))]]
		"pen": return ["破防", "无视双抗 %s%%" % _n(v * 100.0) if sub == "all" else "%s伤害无视双抗 %s%%" % [_element(int(sub)), _n(v * 100.0)]]
		"use": return ["消耗", "%s −%s%%" % [{"All": "全部技能", "Mf": "魔法", "Zj": "战技"}.get(sub, sub), _n(v * 100.0)]]
		"hits": return ["攻击速度", _pct(v)]
		"act": return ["再动", _pct(v)]
		"preempt": return ["先制", _pct(v)]
		"drop": return ["掉落", "物品掉落率 " + _pct(v)]
		"steal": return ["吸血", "×" + _n(v)]

	return ["", ""]


## 全部能力行。同值的归成一行：九系都有写「全系」，八项属性都有写「全属性」，几招同值写在一起
static func stat_rows(cap: Dictionary) -> Array:
	var c := cap.duplicate()
	var el := range(1, 10).filter(func(e): return cap.has("el:%d" % e))
	if el.size() == 9 and el.all(func(e): return is_equal_approx(float(cap["el:%d" % e]), float(cap["el:1"]))):
		c["el:all"] = cap["el:1"]
		for k in cap:
			if str(k).begins_with("el:") and _element(int(str(k).get_slice(":", 1))) != "治疗" and is_equal_approx(float(cap[k]), float(cap["el:1"])):
				c.erase(k)
	elif not cap.has("el:1"):
		var el_np := range(2, 10).filter(func(e): return cap.has("el:%d" % e))
		if el_np.size() == 8 and el_np.all(func(e): return is_equal_approx(float(cap["el:%d" % e]), float(cap["el:2"]))):
			c["el:nonphys"] = cap["el:2"]
			for k in cap:
				if str(k).begins_with("el:") and _element(int(str(k).get_slice(":", 1))) != "治疗" and is_equal_approx(float(cap[k]), float(cap["el:2"])):
					c.erase(k)
	var ps := range(8).filter(func(i): return cap.has("p%d" % i))
	if ps.size() == 8 and ps.all(func(i): return is_equal_approx(float(cap["p%d" % i]), float(cap.p0))):
		for i in 8:
			c.erase("p%d" % i)
		c["pall"] = cap.p0
	var pfs := range(8).filter(func(i): return cap.has("pf%d" % i))
	if pfs.size() == 8 and pfs.all(func(i): return is_equal_approx(float(cap["pf%d" % i]), float(cap.pf0))):
		for i in 8:
			c.erase("pf%d" % i)
		c["pfall"] = cap.pf0
	if cap.has("s6") and cap.has("s7") and is_equal_approx(float(cap.s6), float(cap.s7)):
		c.erase("s6")
		c.erase("s7")
		c["rate:dmg"] = cap.s6
	var wts := range(1, 13).filter(func(i): return cap.has("wt:%d" % i))
	if wts.size() >= 9 and wts.all(func(i): return is_equal_approx(float(cap["wt:%d" % i]), float(cap["wt:%d" % wts[0]]))):
		for i in wts:
			c.erase("wt:%d" % i)
		c["wt:0"] = cap["wt:%d" % wts[0]]
	var pbg := {}  # 按自身基础值算的属性加成：同值写在一起
	for i in 8:
		if cap.has("pb%d" % i):
			var pv := _n(float(cap["pb%d" % i]) * 100.0)
			pbg[pv] = pbg.get(pv, []) + [i]
			c.erase("pb%d" % i)
	var eqb := {}  # passiveWPNM / passiveARMM：武器或防具基础属性加成，同值合并
	for k in cap:
		var fam3 := str(k).get_slice(":", 0)
		if fam3 in ["wpnp", "wpnf", "armp", "armf"] and str(k).contains(":"):
			var v3 := _pct(float(cap[k])) if fam3.ends_with("p") else _signed(float(cap[k]))
			var g3 := "%s|%s" % [fam3.left(3), v3]
			eqb[g3] = eqb.get(g3, []) + [int(str(k).get_slice(":", 1))]
			c.erase(k)
	var rates := cap.keys().filter(func(k): return str(k).begins_with("rate:"))
	for k in rates:  # 「治疗」那一系是受到的治疗，不是承伤
		if _element(int(str(k).get_slice(":", 1))) == "治疗":
			c["s2"] = float(c.get("s2", 1.0)) * float(cap[k])
			c.erase(k)
	rates = rates.filter(func(k): return c.has(k))
	if rates.size() >= 9 and rates.all(func(k): return is_equal_approx(float(cap[k]), float(cap[rates[0]]))):
		for k in rates:
			c.erase(k)
		c["rate:all"] = cap[rates[0]]
	var imms := cap.keys().filter(func(k): return str(k).begins_with("imm:"))
	var imm_names := []
	for k in imms:
		c.erase(k)
		var inm := str(XDB.rec("States", int(str(k).get_slice(":", 1))).get("name", ""))
		if inm != "" and not imm_names.has(inm):
			imm_names.append(inm)
	var folds := {}  # 对某族增伤、减少中状态和能力下降的几率：同值写在一起
	for k in cap:
		var fam0 := str(k).get_slice(":", 0)
		if not fam0 in ["race", "sr", "dr"]:
			continue
		c.erase(k)
		var id0 := int(str(k).get_slice(":", 1))
		var nm0 := ""
		match fam0:
			"race": nm0 = str(RACES.get(id0, ""))
			"sr": nm0 = "「%s」" % str(XDB.rec("States", id0).get("name", "")).replace("*", "·")
			"dr": nm0 = PARAM[id0]
		var g0 := "%s|%s" % [fam0, _n((float(cap[k]) if fam0 == "race" else 1.0 - float(cap[k])) * 100.0)]
		if nm0 != "" and not (folds.get(g0, []) as Array).has(nm0):
			folds[g0] = folds.get(g0, []) + [nm0]
	var sk := {}  # 数相同的几档技能合成一行
	for t in ["A", "B", "C"]:
		if cap.has("sk:" + t):
			var sv := _n(float(cap["sk:" + t]) * 100.0)
			sk[sv] = str(sk.get(sv, "")) + t
			c.erase("sk:" + t)
	for sv in sk:
		c["sk:" + str(sk[sv])] = cap["sk:" + str(sk[sv]).left(1)]
	var by := {}
	for k in cap:
		var fam: String = str(k).get_slice(":", 0)
		if str(k).contains(":") and fam in ["pen", "skp", "cri", "el"] and c.has(k) and not (fam == "el" and _element(int(str(k).get_slice(":", 1))) == "治疗") and str(k).get_slice(":", 1).is_valid_int():
			var g := "%s|%s" % [fam, _n(float(cap[k]) * 100.0)]
			by[g] = by.get(g, []) + [int(str(k).get_slice(":", 1))]
			c.erase(k)
	var merged := {}
	for g in by:
		var fam2: String = g.get_slice("|", 0)
		var ids: Array = by[g]
		ids.sort()
		if fam2 == "el":
			merged[g] = ["增伤", "、".join(PackedStringArray(ids.map(func(e): return _element(e)))) + " " + _pct(float(g.get_slice("|", 1)) / 100.0)]
		elif fam2 == "pen":
			merged[g] = ["破防", "%s无视双抗 %s%%" % ["" if ids.size() >= 8 else "、".join(PackedStringArray(ids.map(func(e): return _element(e)))) + "伤害", g.get_slice("|", 1)]]
		else:
			var nms := []
			for id in ids:
				var nm := _rx("·再(?:释|施)放").sub(_skill(id), "")
				if nm != "" and not nms.has(nm):
					nms.append(nm)
			if nms.is_empty():
				continue
			merged[g] = ["招式", "%s%s %s%%" % ["".join(PackedStringArray(nms)), "伤害" if fam2 == "skp" else "暴击率", ("+" if not g.get_slice("|", 1).begins_with("-") else "") + g.get_slice("|", 1)]]
		c[fam2 + ":" + g] = 1.0
	var keys := c.keys()
	var rank := func(k: String) -> int:
		if _element(int(k.get_slice(":", 1))) == "治疗" and k.get_slice(":", 0) in ["el", "eln"]:
			return _ORDER.find("el:10")
		for q in [k.get_slice(":", 0), k.left(1)]:
			if _ORDER.has(q):
				return _ORDER.find(q)
		return 99
	keys.sort_custom(func(a, b): return rank.call(a) < rank.call(b) or (rank.call(a) == rank.call(b) and str(a).naturalnocasecmp_to(str(b)) < 0))
	var out := []
	for k in keys:
		var r: Array = merged[str(k).substr(str(k).find(":") + 1)] if str(k).contains("|") else stat_row(k, float(c[k]))
		if r[0] != "" and r[1] != "":
			out.append({"label": r[0], "text": r[1], "color": XUiSkin.DOWN if float(c[k]) < 0.0 and not str(k).begins_with("use") else XUiSkin.TEXT, "key": k, "group": GROUPS[1]})
	for pv in pbg:
		var ids2: Array = pbg[pv]
		out.append({"label": "基础", "text": ("全属性" if ids2.size() == 8 else "、".join(PackedStringArray(ids2.map(func(i): return PARAM[i])))) + (" " if pv.begins_with("-") else " +") + pv.replace("-", "−") + "%", "color": XUiSkin.TEXT, "key": "pb", "group": GROUPS[1]})
	for g3 in eqb:
		var ids3: Array = eqb[g3]
		ids3.sort()
		var is_w := str(g3).begins_with("wpn")
		var tbl: Array = XDB.system().weaponTypes if is_w else XDB.system().armorTypes
		var who3 := "任意武器" if is_w and ids3.size() >= 9 else "任意防具" if not is_w and ids3.size() >= 9 else "、".join(PackedStringArray(ids3.filter(func(i): return i > 0 and i < tbl.size()).map(func(i): return str(tbl[i]))))
		if who3 != "":
			out.append({"label": "武具", "text": "装备%s时%s基础属性 %s" % [who3, "武器" if is_w else "防具", str(g3).get_slice("|", 1)], "color": XUiSkin.TEXT, "key": str(g3).get_slice("|", 0), "group": GROUPS[1]})
	for g in folds:
		var names := "、".join(PackedStringArray(folds[g]))
		var num: String = str(g).get_slice("|", 1)
		match str(g).get_slice("|", 0):
			"race": out.append({"label": "增伤", "text": "对%s伤害 +%s%%" % ["所有种族" if folds[g].size() >= 10 else names, num], "color": XUiSkin.TEXT, "key": "race", "group": GROUPS[1]})
			"sr": out.append({"label": "抵抗", "text": "%s%% 概率抵抗%s" % [num, names], "color": XUiSkin.TEXT, "key": "sr", "group": GROUPS[1]})
			"dr": out.append({"label": "抵抗", "text": "%s%% 概率抵抗%s降低" % [num, "能力" if folds[g].size() == 8 else names], "color": XUiSkin.TEXT, "key": "dr", "group": GROUPS[1]})
	if not imm_names.is_empty():
		out.append({"label": "免疫", "text": "、".join(PackedStringArray(imm_names)), "color": XUiSkin.TEXT, "key": "imm", "group": GROUPS[1]})
	return out


## 名目的颜色：T888 的属性色（XStatText），表里没有的几样借同类的，不另起颜色
const _HUE := {"反击": "cdm", "魔闪": "eva", "避暴": "eva", "暴击闪避": "eva", "反射": "eva", "回生": "hp", "回魔": "mp", "回气": "tp", "TP 回复": "tp", "承伤": "res", "每段承伤": "res", "减伤": "res", "所受伤害": "res", "受疗": "heal", "治疗": "heal", "每次治疗": "heal",
	"魔耗": "mp", "充能": "tp", "先制": "agi", "TP 上限": "tp", "全系伤害": "atk", "除物理外全系伤害": "atk", "所有伤害": "atk", "伤害": "atk", "双抗": "def", "无视防御": "pen", "无视双抗": "pen"}


## 名目 → [[字, 颜色]…]：整个名目是一项就一种颜色；「火焰、寒冰伤害」各系各色；句子里只染属性词
static func name_spans(name: String) -> Array:
	var one = XStatText.color_of(name)
	if one == null and _HUE.has(name):
		one = XStatText.COLORS[_HUE[name]]
	if one is Color:
		return [[name, one]]
	var m := _rx("^([^「」]+?)(伤害无视(?:防御|双抗)|伤害|承伤)$").search(name)
	if m != null:
		var out := []
		var last := Color.WHITE
		for part in m.get_string(1).split("、"):
			var e := range(1, 16).filter(func(x): return _element(x) == part)
			if e.is_empty():
				out = []
				break
			last = XStatText._key_color(int(e[0]))
			if not out.is_empty():
				out.append(["、", XUiSkin.TEXT_2])
			out.append([part, last])
		if not out.is_empty():
			out.append([m.get_string(2), last])
			return out
	if _rx("(?:技能|技能伤害|(?:[凡玄天]技、?)+伤害)$").search(name) != null:
		return [[name, XStatText.COLORS.mat]]
	if name.ends_with("暴击率"):
		return [[name, XStatText.COLORS.cri]]
	var probe := name + " +1%"
	var out2 := []
	var at := 0
	for r in XStatText.runs(probe):
		var to := mini(int(r[1]), name.length())
		if to <= int(r[0]):
			continue
		if int(r[0]) > at:
			out2.append([name.substr(at, int(r[0]) - at), XUiSkin.TEXT])
		out2.append([name.substr(int(r[0]), to - int(r[0])), r[2]])
		at = to
	if at < name.length():
		out2.append([name.substr(at), XUiSkin.TEXT])
	return out2


## 固有加成的一行 [名目, 文字] → {num, name, spans}；写不成「数＋名目」的返回空（免疫）
static func num_item(r: Dictionary) -> Dictionary:
	var m := _rx("^(?:(.*?)\\s*)?([+−×]?\\d[\\d,.]*%?)$").search(str(r.text))
	if m == null:
		return {}
	var lbl := str(r.label)
	if lbl == "免疫":  # 「秩序-1」是状态名，不是数
		return {}
	var sub := m.get_string(1).strip_edges()
	var nm := lbl
	if sub != "":
		match lbl:
			"增伤": nm = sub if sub.contains("伤害") else sub + "伤害"
			"承伤": nm = "承伤" if sub == "所有伤害" else sub.trim_suffix("伤害") + "承伤"
			"属性": nm = "全属性"
			"基础": nm = "基础" + sub
			"治疗": nm = sub + "治疗"
			"怒气": nm = sub
			"防御": nm = "防御时" + sub
			"持械": nm = "持%s时伤害" % sub.trim_suffix("伤害") if sub != "任意武器伤害" else "武器伤害"
			"消耗": nm = sub + "消耗"
			"暴击率": nm = sub + "暴击率"
			_: nm = sub
	return {"num": group_nums(m.get_string(2)), "name": nm, "spans": name_spans(nm), "key": str(r.get("key", "")), "group": GROUPS[1]}


## 装备带来的技能：光环（分给全队）、只给自己的被动、习得的招。返回 {rows, keys}，keys 是这些被动给了哪些能力
static func skill_rows(v: Dictionary, note: String, actor) -> Dictionary:
	var ids := []
	for m in _rx("<Share(?:Learn)?Skill:(\\d+)>").search_all(note):
		_add_id(ids, int(m.get_string(1)))
	for t in v.get("traits", []):
		if int(t.get("code", 0)) == 43:
			_add_id(ids, int(t.dataId))
	var rows := []
	var keys := {}
	var raws := {}
	var out_when := false
	for id in ids:
		var sk := XDB.rec("Skills", id)
		var nm := str(sk.get("name", "")).strip_edges()
		if sk.is_empty() or nm == "":
			continue
		var raw := _collect(sk)
		var cap := {}
		for k in raw:
			cap[k] = capped(sk, k, float(raw[k]))
			raws[k.replace("pf", "p") if str(k).begins_with("pf") else k] = float(raw[k])
			keys[k.replace("pf", "p") if str(k).begins_with("pf") else k] = cap[k]
		var team := str(sk.get("note", "")).contains("<Share:ShareSkill>")
		var parts := []
		var whens := {}
		for r in stat_rows(cap):
			parts.append(str(r.label) + " " + str(r.text) if r.label not in ["增伤", "掉落", "武具"] else str(r.text) if r.label in ["掉落", "武具"] else str(r.text) if str(r.text).begins_with("伤害 ") or str(r.text).begins_with("所有伤害") else str(r.text).insert(str(r.text).rfind(" "), "伤害"))
		for m in _rx("<passive(X?)PBSTEX(\\d):\\s*([+-]?[\\d.]+)(%?)\\s*,\\s*(HP|MP|TP)(UP|LW)\\s*,\\s*(\\d+)").search_all(str(sk.get("note", ""))):
			var x := m.get_string(1) != ""
			var i := int(m.get_string(2))
			var num := float(m.get_string(3))
			var res := {"HP": "生命", "MP": "魔法", "TP": "TP "}
			var full := m.get_string(6) == "UP" and int(m.get_string(7)) >= 100
			var when := "%s满时" % res[m.get_string(5)] if full else "%s%s %s%% 时" % [res[m.get_string(5)], "不低于" if m.get_string(6) == "UP" else "不高于", m.get_string(7)]
			var gain := _pct(num / 100.0) if x or m.get_string(4) != "" else _signed(num)
			if not whens.has(when):
				whens[when] = {}
			whens[when][gain] = whens[when].get(gain, []) + [XP[i] if x else PARAM[i]]
			keys[("x%d" if x else "p%d") % i] = num
		for when in whens:   # 同一个条件、同样的数并成一句
			parts.append(_space(when + "，".join(PackedStringArray(whens[when].keys().map(func(g): return "%s %s" % ["全属性" if whens[when][g].size() == 8 else "、".join(PackedStringArray(whens[when][g])), g])))))
		out_when = out_when or not whens.is_empty()
		var push := push_rows(str(sk.get("note", "")))
		for r in push:
			parts.append(("开场" if r.label == "开场" else r.label + "时") + str(r.text))
		var passive := int(sk.get("occasion", 0)) == 3 or str(sk.get("description", "")).contains("被动") or not parts.is_empty()
		if parts.is_empty():
			var txt := "「%s」" % nm.trim_prefix("装备:").trim_prefix("光环:").trim_prefix("光环：")
			if passive:
				var why := _clean(str(sk.get("description", "")).get_slice("\n", 1)) if str(sk.get("description", "")).contains("\n") else ""
				if why == "" or _rx("某些装备|给所有友军|特殊").search(why) != null or _rx("\\d|伤害|回复|恢复|免疫|必中|护盾|抵抗|暴击|闪避|命中|反击|反射|消耗|回合").search(why) == null:
					continue
				rows.append({"label": "被动", "text": txt + "　" + why, "color": XUiSkin.TEXT})
			else:
				rows.append({"label": "习得", "text": txt, "color": XUiSkin.TEXT})
			continue
		var halo := XTianqiSkills.HALO_RANK.has(int(sk.get("id", 0))) and XTianqiBase.TUNE_T952  # T952 补 1
		rows.append({"label": "光环" if team else "被动", "text": ("「%s」：" % nm.get_slice("*", nm.get_slice_count("*") - 1) if halo else "") + ("全队 " if team else "") + "，".join(PackedStringArray(parts)) + ("（同类光环只算最高）" if halo else ""), "color": XUiSkin.TEXT})
	return {"rows": rows, "keys": keys, "raw": raws, "when": out_when}


static func _add_id(a: Array, v: int) -> void:
	if v > 0 and not a.has(v):
		a.append(v)


# ======================================================================
# 换普攻、挂状态、套装
# ======================================================================

## 这件把普攻换成哪一招：读那一招的范围、实际倍率和段数（带 <HP Life Steal> 的按启封实际吸血倍率算）
static func attack_rows(note: String, actor) -> Array:
	var out := []
	for m in _rx("<Replace Attack:\\s*(\\d+)>").search_all(note):
		var sid := int(m.get_string(1))
		out.append({"label": "普攻", "text": skill_line(sid, actor), "color": XUiSkin.TEXT})
		var sk := XDB.rec("Skills", sid)
		var ms := _rx("(?i)<HP Life Steal:\\s*([\\d.]+)%>").search(str(sk.get("note", "")))
		if ms != null:
			var pct := float(ms.get_string(1))
			if XTianqiNoX6.scaled() and XTianqiNoX6.enemy_unit() > 0.0:  # 同 battle_logic._life_steal / XTianqiNoX6.steal_mult
				pct /= XTianqiNoX6.enemy_unit()
			var steal_txt := "吸取造成伤害的 %s%% 生命" % _n(pct)
			if XTianqiAffixBattle.WEAPON_STEAL_SKILLS.has(sid):
				steal_txt += "，每段回复上限为最大生命 %s%%（与词条吸血共用上限）" % _n(float(XTianqiAffixTable.affix("lifesteal").get("cap_per_hit_mhp", 10)))
			out.append({"label": "普攻", "text": steal_txt, "color": XUiSkin.TEXT})
	for m in _rx("<Weapon Unleash (\\d+)%:\\s*(\\d+)>").search_all(note):
		if int(m.get_string(1)) >= 100 and _rx("<Replace Attack:\\s*%d>" % int(m.get_string(2))).search(note) != null:
			continue   # 必定换成的就是上面那一招，不写第二遍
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
	var nm := "" if str(sk.get("name", "")).strip_edges() in ["攻击", "普通攻击"] else _skill(id)
	return nm + ("　" if nm != "" and not parts.is_empty() else "") + " · ".join(PackedStringArray(parts))


const _PARTY := {0: "遇敌率减半", 1: "不会遇敌", 2: "全队不会被偷袭", 3: "提高全队先制率", 4: "金钱 ×2", 5: "掉落率 ×2"}


## 装备资格、封栏、队伍能力（特性 51～55、64）
static func rule_rows(v: Dictionary) -> Array:
	var out := []
	var sys := XDB.system()
	var wt := []
	var at := []
	var seal := []
	for t in v.get("traits", []):
		var id := int(t.get("dataId", 0))
		match int(t.get("code", 0)):
			51: wt.append(str(sys.weaponTypes[id]))
			52: at.append(str(sys.armorTypes[id]))
			53:
				if id > 0 and id < sys.equipTypes.size() and str(sys.equipTypes[id]) != "":
					out.append({"label": "限制", "text": "装备期间不可更换" + str(sys.equipTypes[id]), "color": XUiSkin.TEXT})
			54:
				if id > 0 and id < sys.equipTypes.size() and str(sys.equipTypes[id]) != "":
					seal.append(str(sys.equipTypes[id]))
			31:
				if id > 1 and _element(id) != "":  # 普攻和「属性同普攻」的招都按它算；物理是默认，不写
					out.append({"label": "属性", "text": "攻击属性 " + _element(id), "color": XUiSkin.TEXT})
			55: if id == 1: out.append({"label": "双持", "text": "可装备两把武器", "color": XUiSkin.TEXT})
			64: if _PARTY.has(id): out.append({"label": "队伍", "text": _PARTY[id], "color": XUiSkin.TEXT})
	if not wt.is_empty():
		out.append({"label": "可用", "text": "所有武器" if wt.size() >= 10 else "、".join(PackedStringArray(wt)), "color": XUiSkin.TEXT})
	if not at.is_empty():
		out.append({"label": "可用", "text": "、".join(PackedStringArray(at)), "color": XUiSkin.TEXT})
	if not seal.is_empty():
		out.append({"label": "限制", "text": "占用副手" if seal == ["副手"] else "不能装备" + "、".join(PackedStringArray(seal)), "color": XUiSkin.TEXT})
	return out


const _PUSH := [
	["<StartPushState(\\d+):\\s*(\\d+)%?>", "开场", "自身"], ["<StartWTPushState(\\d+):\\s*(\\d+)%?>", "开场", "全队"], ["<StartAEPushState(\\d+):\\s*(\\d+)%?>", "开场", "敌方全体"],
	["<StartRomActPushState(\\d+):\\s*(\\d+)%?>", "开场", "随机一名队友"], ["<StartRomEmePushState(\\d+):\\s*(\\d+)%?>", "开场", "随机一名敌人"],
	["<HitTraitState(\\d+):\\s*(\\d+)%?>", "普攻命中", "目标"],
	["<PushState(\\d+):\\s*(\\d+)%?>", "命中", "目标"], ["<PushsubState(\\d+):\\s*(\\d+)%?>", "命中", "自身"], ["<RecPushState(\\d+):\\s*(\\d+)%?>", "治疗", "目标"],
]


## 状态上是否含有无法自动简述的复杂效果程序（需要保留装备原句）
static func _is_erudition_1450(st: Dictionary) -> bool:
	return int(st.get("id", 0)) == XStateEffects.ERUDITION_STATE and st.get("effects", []).any(func(e): return e is Dictionary and str(e.get("phase", "")) == "establish" and str(e.get("op", "")) == "effect_program")


static func _has_complex_program(st: Dictionary) -> bool:
	if _is_erudition_1450(st):
		return false
	for e in st.get("effects", []):
		if not (e is Dictionary):
			continue
		if str(e.get("op", "")) in ["value_program", "value_steps", "effect_program", "gain_resource", "gain_steps", "user_param_damage", "param_add"]:
			return true
	return false


## 实战对敌人结算元素承伤时，是否读取状态上的特性 11（元素有效度）：
## 用真实 XEnemy 探针实测挂/不挂状态 797（赤珠指环，火承伤 1.3）前后 XTianqiElements.element_rate_for 的倍率差——
## T943 起我方挂的读，返回 true、卡面写出来；XTianqiElements.FOE_STATE_ELEM 关掉就返回 false、不写。
static var _enemy_elem_probe_key := ""
static var _enemy_elem_probe_val := false
static func _enemy_state_elem_rate_active() -> bool:
	var s := XState.current
	if not XTianqiElements.deck_on(s):
		return true
	var key := "%s|%s|%s|%s" % [XTianqiElements.ENABLED, XTianqiElements.DECK, XTianqiElements.FOE_STATE_ELEM, XTianqi.active(s)]
	if _enemy_elem_probe_key == key:
		return _enemy_elem_probe_val
	var probe := XEnemy.new()
	probe.enemy_id = 1
	probe.state_ids.clear()
	var r0 := float(XTianqiElements.element_rate_for(probe, 2, false, null, {"preview": true}, s).get("rate", 1.0))
	probe.state_ids.append(797)
	probe.foe_states_ours[797] = true  # 只有我方挂的才读（T943），探针当成我方挂的
	var r1 := float(XTianqiElements.element_rate_for(probe, 2, false, null, {"preview": true}, s).get("rate", 1.0))
	_enemy_elem_probe_key = key
	_enemy_elem_probe_val = not is_equal_approx(r0, r1)
	return _enemy_elem_probe_val


## 敌人身上这条状态的元素承伤算不算数（T946 增量复核 P2-3）：同结算 XTianqiElements.foe_state_add，牌组开着只认我方挂的；没有持有者（卡面写「给敌人挂」）按我方挂的算
static func _foe_elem_live(holder: XBattler, id: int) -> bool:
	if not _enemy_state_elem_rate_active():
		return false
	return not state_fx_on() or not holder is XEnemy or not XTianqiElements.deck_on(XState.current) or holder.foe_states_ours.has(id)


## 该状态在数据上是否仅有特性 11（元素承伤）产生效果（用于判定敌方元素承伤不生效时的整行隐藏，如 ST 1409 龙虎）
static func _is_elem_rate_only_state(st: Dictionary) -> bool:
	var has_11 := false
	for tr in st.get("traits", []):
		if int(tr.get("code", 0)) == 11:
			if absf(float(tr.get("value", 1.0)) - 1.0) > 1e-9:
				has_11 = true
		else:
			return false
	if not has_11 or int(st.get("restriction", 0)) > 0 or not st.get("dot", []).is_empty():
		return false
	for e in st.get("effects", []):
		if e is Dictionary and not (str(e.get("op", "")) in ["noop", "syntax_error", "costume_image", "costume_restore", "costume_form_remove"]):
			return false
	var gsx: Array = XPower.state_params(st)
	if gsx.any(func(x): return float(x) != 0.0):
		return false
	var note := str(st.get("note", ""))
	if _rx("(?i)<(?:DoT Formula|Regen Formula|Element Amplify|SkillCertainHit|Replace Attack|DBHPLSteal|passiveHarmRe\\d+|DepassiveHarmRe\\d+|passiveHarmRi|passiveCrHarmRi|SkillTypesDvup[ABC]|SkETypeHarmRi\\d+|SkillCriPush|EnemyRaceBo\\d+|SkillPass\\d+|ConsumeReduce)").search(note) != null:
		return false
	return true


## 装备备注/特性挂上的空壳状态（如虚弱剧毒 178、等号多空格的 G_ShuXing、启封不生效的敌方元素承伤）：用于 parse 剔除对应的无效装备说明
static func dead_push_states(note: String, traits: Array = []) -> Array:
	var out := []
	var n2 := note
	for t in traits:
		if int(t.get("code", 0)) == 32 and _rx("<PushState0*%d:" % int(t.dataId)).search(n2) == null:
			n2 += "<HitTraitState%d: %d%%>" % [int(t.dataId), roundi(float(t.value) * 100.0)]
	for p in _PUSH:
		for m in _rx(p[0]).search_all(n2):
			var st := XDB.rec("States", int(m.get_string(1)))
			var nm := str(st.get("name", "")).strip_edges()
			if st.is_empty() or nm == "" or nm == "0":
				continue
			var who := str(p[2])
			var lbl := str(p[1])
			var to_enemy := who in ["敌方全体", "随机一名敌人"] or (who == "目标" and lbl != "治疗")
			for e in st.get("effects", []):
				if str(e.get("op", "")) == "add_state" and bool(e.get("criticalOnly", false)):
					st = XDB.rec("States", int(e.id))
					nm = str(st.get("name", "")).strip_edges()
			if state_effect(st, push_self_cap(who, lbl), to_enemy) == "" and not _has_complex_program(st):
				out.append({"sid": int(st.get("id", 0)), "name": nm, "enemy_elem": to_enemy and not _enemy_state_elem_rate_active() and _is_elem_rate_only_state(st)})
	return out


## 这样挂上去的状态按不按「自己挂的」封顶（XTianqiLedger 的 self 线）：开场挂给全队、随机队友的不记施加者（XBattleLogic._battle_start_states），
## 结算 XTianqiLedger.state_by_other 当自己挂的，一样封。t907_gear_dump 把它导出给 装备卡反查.py，两边同一个判断
static func push_self_cap(who: String, lbl: String) -> bool:
	return who == "自身" or lbl == "开场" and who in ["全队", "随机一名队友"]


## 开场、命中、治疗时挂的状态：几率、对象、状态名、效果、回合都读数据
static func push_rows(note: String, traits: Array = []) -> Array:
	var out := []
	for t in traits:  # 特性 32：普攻命中附带的状态。备注里已经写了同一个状态的不重写
		if int(t.get("code", 0)) == 32 and _rx("<PushState0*%d:" % int(t.dataId)).search(note) == null:
			note += "<HitTraitState%d: %d%%>" % [int(t.dataId), roundi(float(t.value) * 100.0)]
	for p in _PUSH:
		for m in _rx(p[0]).search_all(note):
			var st := XDB.rec("States", int(m.get_string(1)))
			var nm := str(st.get("name", "")).strip_edges()
			if st.is_empty() or nm == "" or nm == "0":
				continue
			var pct := int(m.get_string(2))
			var who := str(p[2])
			var lbl := str(p[1])
			var is_self := push_self_cap(who, lbl)
			var to_enemy := who in ["敌方全体", "随机一名敌人"] or (who == "目标" and lbl != "治疗")
			for e in st.get("effects", []):  # 名叫「暴击时」的状态只是个挂钩：暴击了才给施加者挂上真正的那个
				if str(e.get("op", "")) == "add_state" and bool(e.get("criticalOnly", false)):
					st = XDB.rec("States", int(e.id))
					nm = str(st.get("name", "")).strip_edges()
					if who == "自身":
						lbl = "暴击"
					else:  # 挂钩在目标身上：要目标自己暴击才触发，状态也落在目标自己身上（XStateEffects 的 establish 只跑攻击者自己的状态）
						who = "目标下次暴击时自身"
						is_self = false
						to_enemy = true
			var eff := state_effect(st, is_self, to_enemy)
			var complex := _has_complex_program(st)
			if eff == "" and not complex:
				continue  # 空状态或无效标签状态（如邪光领域 830、虚弱剧毒 178、等号后多空格的 G_ShuXing、启封不生效的敌方元素承伤）：实战无效果，不上卡
			var turns := XTianqiStateTip.turns_text(st).replace("~", "～")
			var show_turns := "整场战斗" if turns == "本场战斗" or (turns == "常驻" and bool(st.get("removeAtBattleEnd", false))) else turns
			var sid_int := int(st.get("id", 0))
			var t := ""
			if _is_erudition_1450(st):
				t = ("%d%% 概率" % pct if pct < 100 else "") + who + "「智识」，整场战斗：" + eff
			else:
				var nm_show := "" if nm.is_valid_int() or sid_int == 524 else "「%s」" % nm  # 524 叫「套装6攻击次数+1」，是做数据时的叫法
				t = ("%d%% 概率" % pct if pct < 100 else "") + who + ("附加" if lbl != "开场" and nm_show != "" else "") + nm_show
				if eff != "" and eff != nm:
					t += ("　" if nm_show != "" else "：") + eff
				var has_dur := _rx("持续\\s*(?:\\d|整场|战斗)|\\d+\\s*[～~-]\\s*\\d+\\s*回合|(?<!每)(?<!前 )(?<!前)(?<!第 )(?<!第)\\d+\\s*回合|战斗结束|整场战斗").search(eff) != null
				if show_turns != "" and show_turns != "常驻" and not has_dur:
					t += "，" + show_turns
			var state_target := XTianqiStateTip.TARGET_SELF if is_self else (XTianqiStateTip.TARGET_ENEMY if to_enemy else XTianqiStateTip.TARGET_ALLY)
			out.append({"label": lbl, "text": _space(t), "color": XUiSkin.TEXT, "whole": state_whole(st, eff), "exact": eff != "" and not complex, "state": nm, "pct": pct, "sid": str(sid_int), "is_self": is_self, "state_target": state_target, "_who": who})
	# T898：开场同时对「全队」与「敌方全体」挂同一状态、同概率且效果一致时（如 W:1847 魔魂之拥、W:1848、A:4328 等），合并为单行：
	# 100% 写「敌我全体」，不足 100% 写「敌我双方各 N% 概率全体」（P3-6）；若仅差「（对首领每回合上限 N%）」则保留带封顶注记那份
	var cap_rx := _rx("（对首领每回合上限 \\d+%）")
	var merged := []
	var skip := {}
	for i in out.size():
		if skip.has(i):
			continue
		var a: Dictionary = out[i]
		var who_a := str(a._who)
		if str(a.label) == "开场" and who_a in ["全队", "敌方全体"]:
			var want_other := "敌方全体" if who_a == "全队" else "全队"
			var pos_a := str(a.text).find(who_a)
			var tail_a := cap_rx.sub((str(a.text).left(pos_a) + str(a.text).substr(pos_a + who_a.length())) if pos_a >= 0 else str(a.text), "", true)
			var paired := -1
			for j in range(i + 1, out.size()):
				if skip.has(j):
					continue
				var b: Dictionary = out[j]
				if str(b.label) == "开场" and str(b._who) == want_other and str(b.sid) == str(a.sid) and int(b.pct) == int(a.pct):
					var pos_b := str(b.text).find(want_other)
					var tail_b := cap_rx.sub((str(b.text).left(pos_b) + str(b.text).substr(pos_b + want_other.length())) if pos_b >= 0 else str(b.text), "", true)
					if tail_b == tail_a:
						paired = j
						break
			if paired >= 0 and pos_a >= 0:
				skip[paired] = true
				var b_pick: Dictionary = out[paired]
				var base_row: Dictionary = b_pick if (str(b_pick.text).contains("对首领每回合上限") and not str(a.text).contains("对首领每回合上限")) else a
				var base_who := str(base_row._who)
				var base_txt := str(base_row.text)
				var base_pos := base_txt.find(base_who)
				a = base_row.duplicate()
				var p_int := int(a.pct)
				if p_int < 100:
					var pfx := "%d%% 概率%s" % [p_int, base_who]
					if base_txt.begins_with(pfx):
						a["text"] = "敌我双方各 %d%% 概率全体" % p_int + base_txt.substr(pfx.length())
					else:
						a["text"] = base_txt.left(base_pos) + "敌我双方各 %d%% 概率全体" % p_int + base_txt.substr(base_pos + base_who.length())
				else:
					a["text"] = base_txt.left(base_pos) + "敌我全体" + base_txt.substr(base_pos + base_who.length())
		a.erase("_who")
		merged.append(a)
	return merged


## 说明不全、改照原句写的那几个状态号（装备卡反查.py 用）：说明里没有数的也算
static func loose_states(note: String, traits: Array) -> Array:
	return push_rows(note, traits).filter(func(r): return not r.whole or _rx("\\d").search(str(r.text).get_slice("　", 1)) == null).map(func(r): return str(int(r.sid)))


## 状态的效果写全了没有：状态里还有未自动翻译的自定义程序，且说明里没涵盖的，算没写全（这时照留装备自己那句）
static func state_whole(st: Dictionary, eff: String) -> bool:
	if eff == "":
		return false
	if _has_complex_program(st):
		return false
	return true


## 护盾状态（value_query element_contains，如闪电护盾 612、真诚祷告 614、杏黄大阵 641）：从实际数据实读，覆盖抄错的 StateNote
static func _state_shield_text(st: Dictionary) -> String:
	for e in st.get("effects", []):
		if str(e.get("op", "")) == "value_query" and str(e.get("query", "")) == "element_contains" and bool(e.get("remove_self", false)):
			var eid := int(e.get("element", 0))
			var ename := _element(eid)
			if not bool(e.get("present", false)):
				if eid <= 0 or ename == "" or ename == "治疗":
					return "抵抗 1 次伤害"
				return "抵抗 1 次除%s以外的伤害" % ename
			if ename != "":
				return "抵抗 1 次%s伤害" % ename
	return ""


## 叠层毒状态（poison_tick program AST，如紫毒 488/505/506/831、鬼气 498、指甲油 703、死亡之眼 460）：从 AST 实读公式，不写死系数
static func _state_poison_text(st: Dictionary) -> String:
	for e in st.get("effects", []):
		if str(e.get("op", "")) == "poison_tick" and e.get("program") is Dictionary:
			var prog: Dictionary = e.program
			var env := {}
			for step in prog.get("steps", []):
				if step is Dictionary and str(step.get("op", "")) == "set":
					env[str(step.get("name", ""))] = _ast_expr(step.get("value", {}), env)
			var expr := str(env.get(str(prog.get("result", "value")), "")).strip_edges()
			if expr != "":
				return "每层每回合受到%s伤害" % _mul_out(expr)
	return ""


## 「（敏捷 ×45 ＋ 物攻 ×45） ×0.5」乘进去，写成「（敏捷 ＋ 物攻）×22.5」；各项倍数不同就分开写
static func _mul_out(expr: String) -> String:
	var m := _rx("^（([^（）]+)） ×([\\d.]+)$").search(expr)
	if m == null or m.get_string(1).contains(" − "):
		return expr
	var names := []
	var ks := []
	for part in m.get_string(1).split(" ＋ "):
		var t := _rx("^([^×\\d]+?)(?: ×([\\d.]+))?$").search(part)
		if t == null:
			return expr
		names.append(t.get_string(1))
		ks.append((float(t.get_string(2)) if t.get_string(2) != "" else 1.0) * float(m.get_string(2)))
	if ks.all(func(k): return is_equal_approx(k, ks[0])):
		return "（%s）×%s" % [" ＋ ".join(PackedStringArray(names)), _n(ks[0])]
	return " ＋ ".join(PackedStringArray(range(names.size()).map(func(i): return "%s ×%s" % [names[i], _n(ks[i])])))


static func _ast_expr(node, env: Dictionary) -> String:
	if not (node is Dictionary):
		return ""
	match str(node.get("op", "")):
		"literal":
			return _n(float(node.get("value", 0.0)))
		"local":
			var nm := str(node.get("name", ""))
			if nm == "stacks":
				return "__STACKS__"
			return str(env.get(nm, nm))
		"property":
			var pmap := {"atk": "物攻", "mat": "魔攻", "def": "物抗", "mdf": "魔抗", "agi": "敏捷", "luk": "幸运", "mhp": "生命上限", "mmp": "魔法上限", "level": "等级"}
			return str(pmap.get(str(node.get("name", "")), str(node.get("name", ""))))
		"binary":
			var op := str(node.get("operator", ""))
			var l := _ast_expr(node.get("left", {}), env)
			var r := _ast_expr(node.get("right", {}), env)
			if op == "*":
				if l == "__STACKS__":
					return r
				if r == "__STACKS__":
					return l
				if r == "1":
					return l
				if l == "1":
					return r
				if l.contains(" ＋ ") or l.contains(" − "):
					l = "（%s）" % l
				if r.contains(" ＋ ") or r.contains(" − "):
					r = "（%s）" % r
				return "%s ×%s" % [l, r]
			if op == "+":
				return "%s ＋ %s" % [l, r]
			if op == "-":
				return "%s − %s" % [l, r]
	return ""


## 将 <DoT Formula>/<Regen Formula> 里的公式表达式翻成人话，绝不漏出 a./b. 或未识别变量名
static func _humanize_state_formula(expr: String) -> String:
	var s := expr.strip_edges()
	var has_a := _rx("\\ba\\.[a-zA-Z_]").search(s) != null
	var has_b := _rx("\\bb\\.[a-zA-Z_]").search(s) != null
	var both := has_a and has_b
	var pmap := {"mhp": "最大生命", "mmp": "最大魔法", "atk": "物攻", "mat": "魔攻", "def": "物抗", "mdf": "魔抗", "agi": "敏捷", "luk": "幸运"}
	for k in pmap:
		var a_lbl := ("攻击者" if both else "") + str(pmap[k])
		var b_lbl := ("自身" if both else "") + str(pmap[k])
		s = _rx("\\ba\\." + k + "\\b").sub(s, a_lbl, true)
		s = _rx("\\bb\\." + k + "\\b").sub(s, b_lbl, true)
	# 清除未识别的属性笔误（如 ST 933 的 a.atkt，实战未定义），不向玩家露出英文标识符，数据修好后自动恢复
	s = _rx("\\s*[+\\-]\\s*[ab]\\.[a-zA-Z_]\\w*").sub(s, "", true)
	s = _rx("[ab]\\.[a-zA-Z_]\\w*\\s*[+\\-]\\s*").sub(s, "", true)
	s = _rx("\\b[ab]\\.[a-zA-Z_]\\w*\\b").sub(s, "", true)
	# 括号内只剩一项时脱掉多余括号（如 (幸运) -> 幸运）
	s = _rx("\\(\\s*([^()+\\-*/]+?)\\s*\\)").sub(s, "$1", true)
	s = _rx("\\s*\\*\\s*").sub(s, " ×", true)
	s = _rx("\\(\\s*").sub(s, "(", true)
	s = _rx("\\s*\\)").sub(s, ")", true)
	if s.contains("(") or s.contains("-"):
		s = _rx("\\s*\\+\\s*").sub(s, "＋", true)
		s = _rx("\\s*-\\s*").sub(s, " − ", true)
		s = _rx("(?<! )＋(?! )").sub(s, "＋", true)
		s = _rx("(\\d)\\s*＋\\s*").sub(s, "$1 ＋ ", true)
	else:
		s = _rx("\\s*\\+\\s*").sub(s, " + ", true)
	return _rx("\\s{2,}").sub(s, " ", true).strip_edges()


## 从状态备注的 <DoT Formula: ...> 实读持续伤害（与 XTianqiBase、XTianqiCombat 同源）。
## boss_cap＝挂给敌人的写明首领封顶（T944）；who＝写明是谁的数（T946 返修）：公式里 a 是施加者、b 是中状态的人，挂在对面身上时不写分不清
static func _state_dot_text(st: Dictionary, boss_cap := false, who := false) -> String:
	var m := _rx("(?i)<DoT Formula:\\s*([^>]+)>").search(str(st.get("note", "")))
	if m == null:
		return ""
	var id := int(st.get("id", 0))
	var dot_e := XTianqiBase.abs_entry("state_dot", id)
	var expr := m.get_string(1).strip_edges()
	var cap_suffix := ("（对首领每回合上限 %d%%）" % XTianqiCombat.boss_dot_cap_pct()) if (boss_cap and XTianqiCombat.state_boss_dot_capped(st)) else ""
	if cap_suffix != "" and dot_e.get("new", {}).has("base"):  # T962 返修：生命和施加者面板混着算的（43、643、644），封顶只夹生命那部分
		cap_suffix = "（对首领生命部分每回合上限 %d%%）" % XTianqiCombat.boss_dot_cap_pct()
	if not dot_e.is_empty() and str(dot_e.get("new", {}).get("mode", "")) != "raw":
		var pct := int(roundf(float(dot_e.get("new", {}).get("pct", 0))))
		var m_mat := _rx("(?i)a\\.mat\\s*\\*\\s*(\\d+(?:\\.\\d+)?)").search(expr)
		if who and dot_e.get("new", {}).has("base"):  # 只有打头的底数换成百分比，后面照公式
			var rest := _dot_who(_rx("^\\s*[\\d.]+").sub(expr, "", false))
			return "回合末受最大生命 %d%%%s 持续伤害%s" % [pct, " " + rest if rest != "" else "", cap_suffix]
		if dot_e.get("new", {}).has("base") and m_mat != null:
			return "回合末受最大生命 %d%% + 魔攻 ×%s 持续伤害%s" % [pct, m_mat.get_string(1), cap_suffix]
		if pct > 0:
			return "回合末受最大生命 %d%% 持续伤害%s" % [pct, cap_suffix]
	var m_bmhp := _rx("(?i)^b\\.mhp\\s*\\*\\s*(\\d+(?:\\.\\d+)?)$").search(expr)
	if m_bmhp != null:
		return "回合末受最大生命 %s%% 持续伤害%s" % [_n(float(m_bmhp.get_string(1)) * 100.0), cap_suffix]
	var m_amhp := _rx("(?i)^a\\.mhp\\s*\\*\\s*(\\d+(?:\\.\\d+)?)$").search(expr) if who else null
	if m_amhp != null:
		return "回合末受施加者最大生命 %s%% 持续伤害%s" % [_n(float(m_amhp.get_string(1)) * 100.0), cap_suffix]
	var body := _dot_who(expr) if who else _humanize_state_formula(expr)
	if body == "":
		return ""
	if body.contains("−") or body.contains("("):
		return "回合末受「%s」持续伤害%s" % [body, cap_suffix]
	return "回合末受%s持续伤害%s" % [" %s " % body if _rx("^[\\x{4e00}-\\x{9fff}]").search(body) == null else body + " ", cap_suffix]


static func _dot_who(expr: String) -> String:
	var s := expr
	for p in [["mhp", "最大生命"], ["mmp", "最大魔法"], ["atk", "物攻"], ["mat", "魔攻"], ["def", "物抗"], ["mdf", "魔抗"], ["agi", "行动速度"], ["luk", "幸运"]]:
		s = _rx("\\ba\\.%s\\b" % p[0]).sub(s, "施加者" + str(p[1]), true)
		s = _rx("\\bb\\.%s\\b" % p[0]).sub(s, "自身" + str(p[1]), true)
	return _humanize_state_formula(s)


## 从状态备注的 <Regen Formula: ...> 实读每回合回复
static func _state_regen_text(st: Dictionary) -> String:
	var m := _rx("(?i)<Regen Formula:\\s*([^>]+)>").search(str(st.get("note", "")))
	if m == null:
		return ""
	var body := _humanize_state_formula(m.get_string(1).strip_edges())
	return "每回合回复 %s 生命" % body if body != "" else ""


## 从状态 <G_ShuXing> 实算八项增减：百分比取 XTianqiBase.shuxing_pct（和结算同一个数，T946 开、关都跟着走），
## 计数器状态（mode＝raw）、备注百分比回退、西游档照原数。ceng＝层数（XBattler.param_state 乘的那个）
static func _state_shuxing_vals(st: Dictionary, ceng := 1.0) -> Dictionary:
	var gsx: Array = XPower.state_params(st)
	var id := int(st.get("id", 0))
	var pcts := {}
	var flats := {}
	var e := XTianqiBase.abs_entry("state_shuxing", id)
	var n: Dictionary = e.get("new", {})
	var fixed: bool = not XTianqiBase.shuxing_on() or str(n.get("mode", "")) == "raw" or (n.get("note_pct", false) and not XTianqiBase.SHUXING_NOTE_PCT)
	for i in 8:
		var raw := float(gsx[i])
		if raw == 0.0:
			continue
		var p := 0.0 if fixed else XTianqiBase.shuxing_pct(id, i, raw)
		if p != 0.0:
			pcts[i] = p * ceng / 100.0
		else:
			flats[i] = raw * ceng
	return {"pct": pcts, "flat": flats}


const _ST_PARAM := ["最大生命", "最大魔法", "物攻", "物抗", "魔攻", "魔抗", "敏捷", "幸运"]


static func _fmt_param_group(vals: Dictionary, is_pct: bool) -> Array:
	if vals.is_empty():
		return []
	var fmt := func(v: float) -> String: return _pct(v) if is_pct else _signed(v)
	if vals.size() == 8 and range(8).all(func(i): return vals.has(i) and is_equal_approx(float(vals[i]), float(vals[0]))):
		return ["全属性 " + fmt.call(float(vals[0]))]
	var out := []
	if range(2, 8).all(func(i): return vals.has(i) and is_equal_approx(float(vals[i]), float(vals[2]))):  # 双攻、双抗、敏捷、幸运同一个数
		for i in 2:
			if vals.has(i):
				out.append(["最大生命 ", "最大魔法 "][i] + fmt.call(float(vals[i])))
		return out + ["六维 " + fmt.call(float(vals[2]))]
	if vals.has(0):
		out.append("最大生命 " + fmt.call(float(vals[0])))
	if vals.has(1):
		out.append("最大魔法 " + fmt.call(float(vals[1])))
	if vals.has(2) and vals.has(4) and is_equal_approx(float(vals[2]), float(vals[4])):
		out.append("双攻 " + fmt.call(float(vals[2])))
	else:
		if vals.has(2): out.append("物攻 " + fmt.call(float(vals[2])))
		if vals.has(4): out.append("魔攻 " + fmt.call(float(vals[4])))
	if vals.has(3) and vals.has(5) and is_equal_approx(float(vals[3]), float(vals[5])):
		out.append("双抗 " + fmt.call(float(vals[3])))
	else:
		if vals.has(3): out.append("物抗 " + fmt.call(float(vals[3])))
		if vals.has(5): out.append("魔抗 " + fmt.call(float(vals[5])))
	if vals.has(6):
		out.append("敏捷 " + fmt.call(float(vals[6])))
	if vals.has(7):
		out.append("幸运 " + fmt.call(float(vals[7])))
	return out


## ---- T946 返修：「这个状态在当前档实际改了什么」只有这一个出处 ----
## 我方状态页、首领面板、战斗侧栏、状态弹窗、装备卡五处都读 state_effect／state_text，不各写各的。
## 数字一律从结算读的数据实算；手写说明（state_note）、原版 <StateNote> 只在实算没有东西时用，或补下面登记过的「数据里读不出、脚本里真有」的分句。
## 回退：STATE_FX_ONE = false（五处退回各自原来的写法）。西游档从不走这里
static var STATE_FX_ONE := true
## 说明里的这几句实算读不出（脚本、条件、次数），实战确有，原样补在后面：状态号 → 正则（写哪段取哪段）
const STATE_NOTE_KEEP := {
	10: ["受到伤害醒来|受击解除"], 107: ["受到伤害醒来|受击解除"], 2507: ["受到伤害醒来|受击解除"], 1119: ["受到伤害小概率醒来"], 1129: ["受到伤害小概率醒来"],
	119: ["施放后第 2 (?:个)?回合额外行动 1 次"], 902: ["另回复施加者(?:魔法攻击×10的生命|魔攻 ×10 生命)（浮动 ?±20%）"], 1038: ["封印头盔、护甲、裤子和鞋子"], 1045: ["持续 ?5 ?次行动"],
	1099: ["每场一次|每场限 1 次"], 1178: ["每场一次|每场限 1 次"], 1302: ["每(?:有一)?名存活队友，承伤 −4%（(?:最多|上限) −13%）", "抢先出手"], 1828: ["反弹(?:受到伤害的30%|所受伤害 30%)（首领减半）"],
	2567: ["与超级赛亚人形态不叠加"], 2652: ["每个自然回合结束损失最大生命2%|每整回合末损失最大生命 2%", "持续两个自然回合|持续 2 整回合"], 2680: ["本回合没有剩余充能", "只能防御"],
	2560: ["触发一次|触发 1 次"], 10837: ["下次行动后解除"], 2681: ["敌方无法命中"], 2697: ["敌方无法命中"], 2719: ["生命低于(?:一半| 50%) ?时，?伤害 \\+30%"], 2733: ["与地、天不叠"], 2770: ["与超级赛亚人形态不叠加"],
	2771: ["与界王拳、其他形态不叠加"], 2772: ["与界王拳、其他形态不叠加"], 2773: ["与界王拳、其他形态不叠加"], 2774: ["与界王拳、其他形态不叠加", "战斗结束时倒下"],
}
## 只管下一次的：实算写不出「下次」，加在最前面
const STATE_LEAD := {230: "下次出手：", 973: "下次攻击：", 10813: "下次攻击：", 2721: "下次技能："}
## 原版备注里截出来的分句，画出来换成现在的写法（T1001；匹配仍认原句）
const STATE_NOTE_SAY := {"受到伤害醒来": "受击解除", "施放后第 2 个回合": "施放后第 2 回合", "魔法攻击×10的生命（浮动±20%）": "魔攻 ×10 生命（浮动 ±20%）", "持续5次行动": "持续 5 次行动",
	"每场一次": "每场限 1 次", "每有一名存活队友": "每名存活队友", "（最多 −13%）": "（上限 −13%）", "反弹受到伤害的30%": "反弹所受伤害 30%", "每个自然回合结束损失最大生命2%": "每整回合末损失最大生命 2%", "持续两个自然回合": "持续 2 整回合", "生命低于一半时伤害": "生命低于 50% 时，伤害"}


## 状态备注上的 <passiveSPBST6/7: −N%>（大海庇护 115、寒霜屏障 285、秋蝉识名 854、真言护盾 963、打不倒我 1021 的减伤）：
## T952 起结算也收状态上的（state_spbst，我方、敌方都算，跟技能上的同标签相加）；结算和说明同看这个开关。false＝回到不减、说明不写
static var STATE_SPBST_LIVE := true
static var _spbst_memo := {}


## 身上各状态 <passiveSPBSTi> 之和（XActor／XEnemy._sparam_now 加进去）；西游档恒 0
static func state_spbst(b: XBattler, i: int, s: XState) -> float:
	if not STATE_SPBST_LIVE or not XTianqi.active(s):
		return 0.0
	var v := 0.0
	for id in b.state_ids:
		var note := str(XDB.rec("States", id).get("note", ""))
		var row = _spbst_memo.get(note)
		if row == null:
			row = {}
			if note.contains("<passiveSPBST"):
				for m in _rx("<passiveSPBST(\\d):\\s*([+-]?[\\d.]+)%?\\s*>").search_all(note):
					row[int(m.get_string(1))] = float(row.get(int(m.get_string(1)), 0.0)) + float(m.get_string(2)) / 100.0
			_spbst_memo[note] = row
		v += float(row.get(i, 0.0))
	return v


static func _dead_spbst(st: Dictionary) -> bool:
	return not STATE_SPBST_LIVE and str(st.get("note", "")).contains("<passiveSPBST")


static func state_fx_on() -> bool:
	return STATE_FX_ONE and XTianqi.active(XState.current)


## 状态上写的说明（手写 state_note 先，原版 <StateNote> 后），去掉转义和标签
static func _state_note_raw(st: Dictionary) -> String:
	var re_note := str(XTianqiSkills.data().get("states", {}).get(str(int(st.get("id", 0))), {}).get("state_note", ""))
	if re_note != "":
		return re_note
	var m := _rx("(?i)<(?:StateNote|STATE_HELP|ステートヘルプ)\\s*>([\\s\\S]*?)</(?:StateNote|STATE_HELP|ステートヘルプ)\\s*>").search(str(st.get("note", "")))
	return XGearQuery.text(m.get_string(1) if m != null else str(st.get("description", ""))).strip_edges()


## 状态页、首领面板、侧栏、弹窗用：state_effect；实算没有东西的（剧情标记、形态、脚本结算）才写原说明。
## holder＝挂着它的人（按层数、谁施加的算）；没有持有者时按 target（"self"／"ally"／"party"／"enemy"／"" 分不清对象写状态本身）算一层的数
static func state_text(st: Dictionary, holder: XBattler = null, target := "") -> String:
	if st.is_empty():
		return ""
	if holder == null and target == XTianqiStateTip.TARGET_PARTY:  # T957 P2-1：含施放者本人的全队／友方技能，自己和队友封顶后一致写一行，不同写「自己 X，队友 Y」
		var s_txt := state_text(st, null, XTianqiStateTip.TARGET_SELF)
		var a_txt := state_text(st, null, XTianqiStateTip.TARGET_ALLY)
		if s_txt == a_txt:
			return s_txt
		if s_txt == "" or a_txt == "":
			return s_txt if s_txt != "" else a_txt
		return "自身 %s，队友 %s" % [s_txt, a_txt]
	var id0 := int(st.get("id", 0))
	var eff_target := "" if holder != null else target
	if not is_same(st, XDB.rec("States", id0)):  # 破甲·真气换过倍率的视图：每人不同，现算
		return _state_text_now(st, holder, eff_target)
	var enemy := holder is XEnemy if holder != null else eff_target == XTianqiStateTip.TARGET_ENEMY
	# 首领面板、侧栏每帧都问：同一条状态、同样层数记下来
	var hc_live := not XTianqiSkills.heal_cut_cfg(id0).is_empty()
	var key := [XTianqiSkills.state_key(id0), enemy, holder != null, holder != null and XTianqiLedger.state_by_other(holder, id0), eff_target,
		holder.state_floor(id0) if holder != null else 0, holder.state_data.get("_stateCounter", {}).get(str(id0)) if holder != null else null,
		XTianqiSkills.heal_cut_pct(holder, id0) if holder != null and hc_live else 0,
		int(holder.state_turns.get(id0, 0)) if holder != null and hc_live else 0,
		XTianqiBase.TUNE_T946, XTianqiBase.shuxing_on(), XTianqiBase.SHUXING_NOTE_PCT, XTianqiLedger.split_caps_on(), XTianqiLedger.pool_on("POOL_LIVE"), XTianqiElements.ENABLED, XTianqiElements.DECK,
		enemy and _foe_elem_live(holder, id0), STATE_SPBST_LIVE, XStateEffects.FIX_MARK_5576, XTianqiCombat.BOSS_NEG_HRG_CAP, XTianqiCombat.ENEMY_XPARAM_CAP, XTianqiCombat.HEAL_REC_UNIFY]
	if not _state_text_memo.has(key):
		_state_text_memo[key] = _state_text_now(st, holder, eff_target)
	return _state_text_memo[key]


static var _state_text_memo := {}


static func _state_text_now(st: Dictionary, holder: XBattler, target := "") -> String:
	var id := int(st.get("id", 0))
	var enemy := holder is XEnemy if holder != null else target == XTianqiStateTip.TARGET_ENEMY
	var self_cap := (not enemy and not XTianqiLedger.state_by_other(holder, id)) if holder != null else (target == XTianqiStateTip.TARGET_SELF)
	var popup := holder == null and target == ""
	var eff := state_effect(st, self_cap, enemy, holder, popup)
	if eff != "":
		return eff
	if id == 1:
		return "生命归零，无法行动；复活后解除"
	if id == XTianqiStateTip.MARK_STATE and XStateEffects.FIX_MARK_5576:  # 戮仙印记的加成写在伤害结算里
		return XTianqiStateTip.mark_text()
	var note := _state_note_raw(st)
	if note == "":
		return ""
	if enemy and not _foe_elem_live(holder, id) and _is_elem_rate_only_state(st):
		return ""
	if _dead_spbst(st) or not _has_complex_program(st) and not _has_script(st) and _rx(_STAT_CLAIM).search(note) != null:
		return "无数值效果"  # 说明写了加减属性，数据里却没有一处生效（如冰冷 IV「敏捷-15」）：照写就是假数
	return _clean(note)


const _STAT_CLAIM := "(?i)(?:物攻|魔攻|双攻|物防|魔防|双防|物抗|魔抗|双抗|敏捷|行动速度|幸运|属性|最大生命值|最大魔法值|\\b(?:atk|def|mat|mdf|agi|luk|mhp|mmp)\\b)[^，；。]{0,8}\\d|回合结束时(?:造成|扣除)"


static func _has_script(st: Dictionary) -> bool:
	return st.get("effects", []).any(func(e): return e is Dictionary and not str(e.get("op", "")) in ["noop", "syntax_error", "costume_image", "costume_restore", "costume_form_remove"])


## 挂着时受到的直接伤害乘几：[物理, 魔法]。脚本 react 里只写了固定倍数的（×0.7 一类）按结算同一个解释器试算；看人、看变量、带随机的不算（那些留说明）
static func _state_taken(st: Dictionary) -> Array:
	var out := [1.0, 1.0]
	for e in st.get("effects", []):
		if not e is Dictionary or str(e.get("phase", "")) != "react":
			continue
		if str(e.get("op", "")) == "mul":
			for k in 2:
				out[k] *= float(e.k)
		elif str(e.get("op", "")) == "value_program" and _plain_program(e.get("program")):
			var dummy := XEnemy.new()
			for k in 2:
				var c := {"user": dummy, "target": dummy, "origin": dummy, "phase": "react", "state_id": int(st.get("id", 0)), "item": {"hitType": k + 1, "damage": {"type": 1}}, "variables": {}, "switches": {}}
				var r: Dictionary = XStateEffects.PhaseValueProgram.new().run_phase(e.program, c, 1000000.0, true)
				if r.available:
					out[k] *= roundf(float(r.value) / 1000.0) / 1000.0
	var row: Dictionary = XTianqiSkills.data().get("states", {}).get(str(int(st.get("id", 0))), {})
	for k in 2:
		out[k] *= 1.0 + float(row.get("taken_pct", 0.0)) / 100.0
	return out


## 只由 value、常数、四则、取整、判断拼成的程序；「value = 1」这种封到定数的不算倍数
static func _plain_program(p) -> bool:
	if not p is Dictionary or str(p.get("status", "")) != "pure" or not (p.get("capabilities", []) as Array).is_empty():
		return false
	for m in _rx("\"op\":\"(\\w+)\"").search_all(JSON.stringify(p)):
		if not m.get_string(1) in ["set", "if", "block", "empty", "binary", "math", "local", "literal"]:
			return false
	var got := []
	var dummy := XEnemy.new()
	for v in [1000000.0, 3000000.0]:
		var c := {"user": dummy, "target": dummy, "origin": dummy, "phase": "react", "state_id": 0, "item": {"hitType": 1, "damage": {"type": 1}}, "variables": {}, "switches": {}}
		got.append(float(XStateEffects.PhaseValueProgram.new().run_phase(p, c, v, true).value) / v)
	return absf(got[0] - got[1]) < 1e-7


## 状态里的叫法（T898 弹窗定稿）：装备卡数字行的短名目写进句子时用全称
const _STATE_WORDS := {"反击": "反击率", "反射": "魔法反射", "魔闪": "魔法闪避", "避暴": "暴击闪避"}


## 状态的效果：一律从真实数据结构实算（不盲抄原版 <StateNote>），自身施加的状态按 self 线封顶，对敌人施加的状态按实战敌方规则过滤。
## holder 给了就按它身上的层数写
## popup＝状态弹窗、技能说明：不知道挂给谁，除了只挂自己的代价状态，都写首领封顶那句
static func state_effect(st: Dictionary, self_cap := false, to_enemy := false, holder: XBattler = null, popup := false) -> String:
	if st.is_empty():
		return ""
	var id := int(st.get("id", 0))
	if not XTianqiCombat.HEAL_REC_UNIFY and not XTianqiSkills.heal_cut_cfg(id).is_empty():
		return "无数值效果"
	var elem_dt := XTianqiElementEffects.state_detail(id)
	if elem_dt != "":
		return _clean(elem_dt)
	var re_note := str(XTianqiSkills.data().get("states", {}).get(str(id), {}).get("state_note", "")) if XTianqi.active(XState.current) else ""
	if re_note != "" and to_enemy and not _foe_elem_live(holder, id) and _is_elem_rate_only_state(st):
		return ""  # 仅靠特性 11 元素承伤的敌方状态（如 ST 1409 龙虎）：实战不读（FOE_STATE_ELEM 关）时不写
	var boss_cap := to_enemy or popup and not XTianqiStateTip.SELF_ONLY_DOT_STATES.has(id)
	if not state_fx_on():
		return _boss_cap_note(st, _clean(re_note), boss_cap) if re_note != "" else _state_calc(st, self_cap, to_enemy, null, boss_cap)
	var out := _state_calc(st, self_cap, to_enemy, holder, boss_cap)
	if out == "":
		return "" if _dead_spbst(st) else _boss_cap_note(st, _clean(re_note), boss_cap)
	var raw := _state_note_raw(st)
	for pat in STATE_NOTE_KEEP.get(id, []):
		var m := _rx(str(pat)).search(raw)
		if m != null:
			var said := m.get_string()
			for k in STATE_NOTE_SAY:
				said = said.replace(k, STATE_NOTE_SAY[k])
			out += "，" + _clean(said)
	return str(STATE_LEAD.get(id, "")) + _boss_cap_note(st, out, boss_cap)


## T944：真受首领每回合封顶的持续扣血，正文还没写封顶的补一句；写过的不叠
static func _boss_cap_note(st: Dictionary, text: String, on_it: bool) -> String:
	if text == "" or not on_it or text.contains("对首领每回合上限") or text.contains("对首领生命部分每回合上限") or not XTianqiCombat.state_boss_dot_capped(st):
		return text
	var tail := "（对首领每回合上限 %d%%）" % XTianqiCombat.boss_dot_cap_pct()
	var m := _rx("(?:损失|扣除)生命 [\\d.]+%|持续伤害").search(text)  # 接在扣血那一段后面，不接句尾
	return text + tail if m == null else text.insert(m.get_end(), tail)


## 数据实算的那一半
static func _state_calc(st: Dictionary, self_cap: bool, to_enemy: bool, holder: XBattler, boss_cap: bool) -> String:
	var id := int(st.get("id", 0))
	var one := state_fx_on()
	var per := ""  # 可叠的状态没有持有者时写「每层」
	if one and XBattler.floor_stackable(id):
		if holder == null:
			per = "每层"
		elif holder.state_floor(id) > 1:  # 结算按层数补份（XBattler.states）
			st = st.duplicate()
			var many := []
			for k in holder.state_floor(id):
				many.append_array(st.get("traits", []))
			st.traits = many
	var ceng := 1.0
	if holder != null:
		ceng = XStateEffects._truthy_number(holder.state_data.get("_stateCounter", {}).get(str(id)))
		ceng = 1.0 if ceng == 0.0 else ceng
	var hc := XTianqiSkills.heal_cut_cfg(id)
	if not hc.is_empty() and XTianqiCombat.HEAL_REC_UNIFY:
		var base := int(hc.get("base", 40))
		var decay := int(hc.get("decay", 10))
		var step := int(hc.get("step", 10))
		var cap := int(hc.get("cap", 60))
		if holder != null and holder.state_ids.has(id):
			var cur := XTianqiSkills.heal_cut_pct(holder, id)
			if int(holder.state_turns.get(id, 1)) > 1:
				return "当前受疗 −%d%%，下回合 −%d%%；再次受重伤刷新并加重 %d%%（上限 −%d%%）；吸血不受影响" % [cur, maxi(0, cur - decay), step, cap]
			return "当前受疗 −%d%%；再次受重伤刷新并加重 %d%%（上限 −%d%%）；吸血不受影响" % [cur, step, cap]
		return "受疗 −%d%%，下回合 −%d%%；再次受重伤刷新并加重 %d%%（上限 −%d%%）；吸血不受影响" % [base, maxi(0, base - decay), step, cap]
	if XTianqiGear.touches_xiandao_state(id):
		return _clean(str(XTianqiGear._xiandao_cfg().get("state_note", "前 3 回合伤害 +20%、爆伤 +25%；第 4 回合起转为常驻伤害 +8%")))
	if _is_erudition_1450(st):
		return "非必中技能命中后，每有 150,000 最大魔法追加 1 段（上限 10 段），每段为此次伤害 80%～120%"
	var segs := []
	var sh := _state_shield_text(st)
	if sh != "":
		segs.append(sh)
	var po := _state_poison_text(st)
	if po != "":
		segs.append(po)
	# 效果程序：复活（实读 cond.below 概率）与结算伤害倍率（走 XTianqiLedger.POOL_LIVE 归池／停用）
	var live_row := XTianqiLedger._live_row(st) if XTianqiLedger.pool_on("POOL_LIVE") else {}
	var live_done := false
	for e in st.get("effects", []):
		if not (e is Dictionary):
			continue
		var op := str(e.get("op", ""))
		if op == "revive":
			var cond: Dictionary = e.cond if e.get("cond") is Dictionary else {}
			var below := float(cond.get("below", 0.0))
			if one and str(cond.get("kind", "")) == "down_each" and cond.has("above"):  # 掷出大于 above 才复活；hp_zero_variable 的 above 是变量门槛，不是概率
				below = 1.0 - float(cond.above)
			var back := ""
			for step in e.get("steps", []) if one else []:
				if str(step.get("do", "")) == "gain" and str(step.get("resource", "")) == "hp":
					if step.has("amount"):
						back = "，回复 %s 点生命" % _n(float(step.amount))
					elif step.has("rate"):
						back = "，回复 %s%% 生命" % _n(float(step.rate) * 100.0)
			_add_new(segs, ("受致命伤时 %s%% 概率复活" % _n(below * 100.0) if below > 0.0 and below < 1.0 else "受致命伤时立即复活") + ("（限 1 次）" if one and not STATE_NOTE_KEEP.get(id, []).any(func(p): return str(p).contains("每场")) and e.get("steps", []).any(func(x): return str(x.get("do", "")) == "remove_self" or str(x.get("do", "")) == "remove_state" and int(x.get("id", 0)) == id) else "") + back)
		elif op == "mul" and str(e.get("phase", "")) == "confirm" and e.has("k"):
			if not live_row.is_empty() and float(e.k) > 1.0:
				if not live_done:
					live_done = true
					if str(live_row.get("action", "")) == "pool":
						var add_v := float(int(live_row.get("add", 0))) / 100.0
						var cap_kind := str(live_row.get("cap", ""))
						if cap_kind == "nine" and XTianqiLedger.split_caps_on():
							add_v = minf(add_v, XTianqiLedger.split_cap_line("equip", "bonus_pct", 0.10))
						elif cap_kind == "secret":
							add_v = minf(add_v, XTianqiBase.secret_slot(XTianqiLedger.nine_cap("secret_slot")))
						if add_v > 0.0:
							_add_new(segs, "伤害 " + _pct(add_v))
				continue  # stop（如 W:2025 ST 2300 天顶剑）不乘也不进池，直接跳过
			_add_new(segs, "造成伤害结果 ×%s" % _n(float(e.k)))
	# 行动限制
	match int(st.get("restriction", 0)):
		1: segs.append("自动攻击敌人")
		2: segs.append("自动攻击任意目标")
		3: segs.append("会攻击队友")
		4: segs.append("无法行动")
	var note := str(st.get("note", ""))
	if note.contains("<SkillCertainHitss>"):
		segs.append("全部技能必中")
	for m_ra in _rx("(?i)<Replace Attack:\\s*(\\d+)>").search_all(note):
		var ra_nm := _skill(int(m_ra.get_string(1)))
		if ra_nm != "":
			_add_new(segs, "普攻变为" + ra_nm)
	# 封技能类（Trait 42）与特殊标志（Trait 62）
	var sealed_stypes := []
	var sys := XDB.system()
	for tr in st.get("traits", []):
		var tc := int(tr.get("code", 0))
		var tid := int(tr.get("dataId", 0))
		if one and tc == 43 and _skill(tid) != "":
			_add_new(segs, "习得" + _skill(tid))
		elif one and tc == 44 and _skill(tid) != "":
			_add_new(segs, "封印" + _skill(tid))
		if tc == 42 and tid > 0 and tid < sys.skillTypes.size():
			_add_new(sealed_stypes, str(sys.skillTypes[tid]))
		elif tc == 62 and tid == 1:
			_add_new(segs, "处于防御状态")
		elif tc == 62 and tid == 2:
			_add_new(segs, "掩护队友")
	if not sealed_stypes.is_empty():
		segs.append("封印" + "、".join(PackedStringArray(sealed_stypes)))
	# 持续伤害 / 每回合回复
	if sh == "" and po == "" and (not one or st.get("dot") is Dictionary and not (st.dot as Dictionary).is_empty()):  # 改写去掉了持续伤害、回复的（回春、宁静之风）备注里还留着公式，不写
		var dot_txt := _state_dot_text(st, boss_cap, one)
		if dot_txt != "":
			segs.append(dot_txt)
		var reg_txt := _state_regen_text(st)
		if reg_txt != "":
			segs.append(reg_txt)
	# <G_ShuXing> 六维/八维增减（按实战同一函数 XPower.state_params 实读）
	var gsx := _state_shuxing_vals(st, ceng)
	if one and (holder == null or not holder.state_data.get("_stateCounter", {}).has(str(id))) and str(XTianqiBase.abs_entry("state_shuxing", id).get("new", {}).get("mode", "")) == "raw":
		gsx.flat = {}  # 计数器状态：备注里的 ±1 是单位，真数在持有者的层数里，没有持有者、还没计数的不写
	var raw := _collect(st)
	if one and not gsx.pct.is_empty():  # 特性 21 的同一项跟 <G_ShuXing> 换算的相乘（结算如此），合成一个数
		for i in 8:
			var pk := "p%d" % i
			if raw.has(pk):
				gsx.pct[i] = (1.0 + float(gsx.pct.get(i, 0.0))) * (1.0 + float(raw[pk])) - 1.0
				raw.erase(pk)
				if absf(gsx.pct[i]) < 1e-9:
					gsx.pct.erase(i)
	for g_seg in _fmt_param_group(gsx.pct, true) + _fmt_param_group(gsx.flat, false):
		segs.append(g_seg)
	# 状态自身特性与备注被动（按 self_cap 封顶，按项去重）
	if one:
		var tk := _state_taken(st)
		for k in 2:
			if tk[k] != 1.0:
				raw["s%d" % (6 + k)] = float(raw.get("s%d" % (6 + k), 1.0)) * float(tk[k])
	var cap := {}
	var skip_enemy_elem := to_enemy and not _foe_elem_live(holder, id)
	for k in raw:
		if skip_enemy_elem and str(k).begins_with("rate:"):
			continue  # P2-11：实战不读（FOE_STATE_ELEM 关，或不是我方挂的）时，敌人状态的元素承伤不写
		var cv := _capped_state(st, k, float(raw[k]), self_cap)
		if k == "hits" and not to_enemy:
			cv = minf(cv, 1.0)  # 自带合起来最多 +100%；敌人不封
		if absf(cv - (1.0 if _is_rate(k) else 0.0)) > 1e-9:
			cap[k] = cv
	# 合并状态内常见同值组：全闪避(x1/x3/x4)、双攻(p2/p4)、双抗(p3/p5)、回生/回魔/回气转自然语
	if cap.has("x1") and cap.has("x3") and cap.has("x4") and is_equal_approx(float(cap.x1), float(cap.x3)) and is_equal_approx(float(cap.x1), float(cap.x4)):
		segs.append("全闪避 " + _pct(float(cap.x1)))
		cap.erase("x1"); cap.erase("x3"); cap.erase("x4")
	var t21 := {}
	for i in 8:
		if cap.has("p%d" % i):
			t21[i] = float(cap["p%d" % i])
			cap.erase("p%d" % i)
	for p_seg in _fmt_param_group(t21, true):
		segs.append(p_seg)
	if cap.has("x7"):
		var x7 := float(cap.x7)
		if x7 > 0.0 and XTianqiLedger.split_caps_on():
			x7 = minf(x7, XTianqiLedger.split_cap_regen("actor_pct", 10.0))  # 角色自带每回合回血封顶 10%（cap_actor_hrg）
		var seg_x7 := "每回合%s生命 %s%%" % ["回复" if x7 > 0.0 else "损失", _n(absf(x7) * 100.0)]
		if x7 < 0.0 and boss_cap and XTianqiCombat.state_boss_dot_capped(st):
			var already_capped := segs.any(func(sg): return str(sg).contains("对首领每回合上限"))
			if not already_capped:
				seg_x7 += "（对首领每回合上限 %d%%）" % XTianqiCombat.boss_dot_cap_pct()
		segs.append(seg_x7)
		cap.erase("x7")
	if cap.has("x8"):
		var x8 := float(cap.x8)
		segs.append("每回合%s魔法 %s%%" % ["回复" if x8 > 0.0 else "损失", _n(absf(x8) * 100.0)])
		cap.erase("x8")
	if cap.has("x9"):
		var x9 := float(cap.x9)
		segs.append("每回合%s %s TP" % ["回复" if x9 > 0.0 else "损失", _n(absf(x9) * 100.0)])
		cap.erase("x9")
	if to_enemy and cap.has("x2") and XTianqiCombat.ENEMY_XPARAM_CAP and XTianqiCombat.on():
		var cri_cfg = XTianqiCombat.xparam_cap_table().get("cri", -1)
		var max_cri := -1.0
		if cri_cfg is Dictionary and not (cri_cfg as Dictionary).is_empty():
			max_cri = float((cri_cfg as Dictionary).values().max()) / 100.0
		elif not (cri_cfg is Dictionary) and int(cri_cfg) >= 0:
			max_cri = float(int(cri_cfg)) / 100.0
		if max_cri >= 0.0 and float(cap.x2) > max_cri + 1e-6:
			segs.append("暴击率提高到上限")
			cap.erase("x2")
	for r in stat_rows(cap):
		var txt := str(r.text)
		var piece := ""
		if r.label == "承伤" and txt.begins_with("每段"):
			piece = txt.insert(2, "承伤")
		elif r.label == "承伤":
			piece = txt.insert(txt.rfind(" "), "承伤") if txt.contains(" ") and not txt.contains("承伤") else "承伤 " + txt
		elif r.label == "增伤":
			piece = txt if txt.contains("伤害") else txt.insert(txt.rfind(" "), "伤害")
		elif r.label in ["技能", "招式", "武具", "掉落"]:
			piece = txt
		elif r.label == "免疫":
			piece = "免疫" + txt
		elif r.label in ["药效", "抵抗"]:
			piece = txt
		elif r.label == "防御":
			piece = txt.replace("减伤效果", "防御减伤")
		elif _STATE_WORDS.has(r.label):
			piece = _STATE_WORDS[r.label] + " " + txt
		else:
			piece = str(r.label) + " " + txt
		_add_new(segs, piece)
	if segs.is_empty():
		return ""
	var out_s := "，".join(PackedStringArray(segs))
	out_s = out_s.replace("掉血", "损失生命").replace("所有闪避率", "全闪避").replace("所有闪避", "全闪避")
	out_s = _rx("免疫无法战斗").sub(out_s, "免疫死亡", true)
	out_s = _rx("免疫死亡\\s*1(?![\\d%])").sub(out_s, "免疫死亡", true)
	return _space(per + out_s)


static func suit_ids(obj: Dictionary) -> Array:
	var eq = obj.get("equipment", {})
	var out := []
	for v in (eq.get("suits", []) if eq is Dictionary else []):
		if not out.has(int(v)) and not XTianqiSuitFixed.is_fixed_suit(int(v)):
			out.append(int(v))
	return out


static func _add_new(a: Array, v: String) -> void:
	if not a.has(v):
		a.append(v)


## 套装的成员（同名的只算一件）：[{name, key}]；全库扫一遍，记下来（按启封视图，含 abyss_gear 改写的套装号）
static var _members := {}
static var _members_stamp := -1
static func members(sid: int) -> Array:
	var stamp := 1 if on() else 0
	if _members.is_empty() or _members_stamp != stamp:
		_members = {}
		_members_stamp = stamp
		for db in ["Weapons", "Armors"]:
			var tbl: Array = XDB.table(db)
			for i in range(1, tbl.size()):
				var raw = tbl[i]
				if not (raw is Dictionary) or str(raw.get("name", "")) == "":
					continue
				var r: Dictionary = XDB.rec(db, i)
				if r is Dictionary and str(r.get("name", "")) != "" and r.get("equipment") is Dictionary:
					for v in r.equipment.get("suits", []):
						if not _members.has(int(v)):
							_members[int(v)] = []
						if not (_members[int(v)] as Array).any(func(x): return x.name == str(r.name)):
							_members[int(v)].append({"name": str(r.name), "key": "%s:%d" % [db, int(r.id)]})
	return _members.get(sid, [])


## 模板套单条效果实读（与 XTianqiSuits.template_value 同源，不写死数值）
static func _template_suit_effect(spec: Dictionary, step: int, tier: int) -> String:
	var kind := str(spec.get("kind", ""))
	var v := XTianqiSuits.template_value(kind, step, tier)
	if v <= 0.0:
		return ""
	var n := _n(v)
	match kind:
		"atk_final": return "伤害 +%s%%" % n
		"atk_element":
			var eid := XTianqiAffixBattle.element_id(str(spec.get("element", "")))
			var en := XTianqiElements.element_name(eid)
			return "%s伤害 +%s%%" % [en, n] if en != "" else "元素伤害 +%s%%" % n
		"def_reduce": return "承伤 −%s%%" % n
		"def_hp": return "最大生命 +%s%%" % n
		"func_cost": return "技能消耗 −%s%%" % n
		"func_regen": return "每回合回复生命 +%s%%" % n
		"func_state": return "减益抵抗 +%s%%" % n
		"func_cri": return "暴击率 +%s%%" % n
		"drop": return "物品掉落率 +%s%%" % n
	return ""


## 98 套模板套（suit_template.json["suits"]）实读件数档：与 XTianqiSuits.bonuses_of 完全同源
static func _template_suit_tiers(obj: Dictionary, actor, sid: int, have: int) -> Array:
	var tpl := XTianqiSuits.template_of(sid)
	if tpl.is_empty():
		return []
	var tier := XTianqiAffixRoll.tier_of(obj)
	if actor is XActor:
		var stier := XTianqiSuits.suit_tier(actor, sid)
		if stier > 0:
			tier = mini(tier, stier)
	tier = maxi(1, maxi(tier, XTianqiSuitEnd.min_tier(sid)))
	var out := []
	var tiers_map = tpl.get("tiers", null)
	if tiers_map is Dictionary and not (tiers_map as Dictionary).is_empty():
		var reqs: Array[int] = []
		for rk in tiers_map:
			var ks := str(rk)
			if ks.is_valid_int() and str(int(ks)) == ks and int(ks) >= 2:
				reqs.append(int(ks))
		reqs.sort()
		for r in reqs:
			var step := XTianqiSuits._step_for(r)
			if step <= 0:
				continue
			var ps := []
			for spec in XTianqiSuits._tier_specs(tiers_map[str(r)]):
				var tx := _template_suit_effect(spec, step, tier)
				if tx != "":
					ps.append(tx)
			if not ps.is_empty():
				out.append({"label": "%d 件" % r, "text": "，".join(PackedStringArray(ps)), "color": XUiSkin.TEXT, "need": r, "dim": actor is XActor and r > have, "n": out.size()})
		return out
	var low := XTianqiSuits._multi_low(sid)
	var orig := XTianqiSuits._tiers(sid)
	if low <= 0 or orig.is_empty():
		return []
	var hi := mini(int(orig[-1]), maxi(low, members(sid).size()))
	var prev_step := 0
	for n in range(low, hi + 1):
		var step := XTianqiSuits.template_step(sid, n)
		if step > prev_step:
			prev_step = step
			var tx := _template_suit_effect(tpl, step, tier)
			if tx != "":
				out.append({"label": "%d 件" % n, "text": tx, "color": XUiSkin.TEXT, "need": n, "dim": actor is XActor and n > have, "n": out.size()})
	return out


## 供掉落详情（fixed_traits）读取 2B 模板套效果摘要行，与装备卡套装段同源
static func template_suit_lines(obj: Dictionary) -> Array[String]:
	var res: Array[String] = []
	if not XTianqiSuits.TEMPLATE:
		return res
	for sid in suit_ids(obj):
		var nm := XTianqiSuitFixed.display_name(sid, str(XDB.rec("EquipSuits", sid).get("name", "")))
		for row in _template_suit_tiers(obj, null, sid, 1):
			res.append("套装：%s（%s）%s" % [nm, str(row.label).replace(" ", ""), str(row.text)])
	return res


static func suit_rows(obj: Dictionary, actor, lines: Array) -> Array:
	var sids := suit_ids(obj)
	if sids.is_empty():
		return []  # 漏配 <Equip Suit> 的装备（如青龙啸月/白虎月胧等）实战不计套数，不出假套装档
	var out := []
	var own := str(XDB.rec("Weapons" if XHelpCard.kind_of(obj) == "weapon" else "Armors", int(obj.get("base", obj.get("id", 0)))).get("name", ""))
	var have := 1
	var tpl_tiers := []
	var all_tpl := true
	for sid in sids:
		var nm := XTianqiSuitFixed.display_name(sid, str(XDB.rec("EquipSuits", sid).get("name", "")))
		for l in lines:  # 说明里写的套装名更全（「不死蚩尤」）就用说明的
			var mn := _rx("^套装\\s*[：:]\\s*([^（(：:]+)[（(]").search(l)
			if mn != null and mn.get_string(1).strip_edges().ends_with(nm):
				nm = mn.get_string(1).strip_edges()
		var mem := members(sid)
		if nm == "" or mem.size() < 2:
			continue
		var worn := []
		if actor is XActor:
			for e in actor.equip_list():
				if e is Dictionary and sid in suit_ids(e):
					_add_new(worn, str(XDB.rec("Weapons" if str(e.kind) == "weapon" else "Armors", int(e.get("base", e.get("id", 0)))).get("name", "")))
		var count := worn.size() + (0 if worn.has(own) else 1)  # 看着的这一件也算
		have = maxi(have, count)
		var head := "%s　%d/%d" % [nm, count, mem.size()] if actor is XActor else "%s　共 %d 件" % [nm, mem.size()]
		out.append({"label": "", "wide": true, "text": head, "color": XUiSkin.GOLD_LIGHT, "spans": [[head, XUiSkin.GOLD_LIGHT]]})
		if actor is XActor:  # 仓库、图鉴这类没有「谁在穿」的地方不列
			out.append(_parts_row("组件", mem.map(func(x): return [str(x.name), worn.has(x.name) or x.name == own])))
		var tt := _template_suit_tiers(obj, actor, sid, count) if XTianqiSuits.TEMPLATE else []
		if not tt.is_empty():
			tpl_tiers.append_array(tt)
		else:
			all_tpl = false
	if out.is_empty():
		return []
	var fx_suit := XTianqiGearBookFx.suit_card_rows(obj, actor, have)
	if all_tpl and not tpl_tiers.is_empty():
		return out + tpl_tiers + fx_suit
	var tiers := []
	for l in lines:
		var m := _rx("^套装\\s*[：:]?\\s*(?:(.*?))?[（(](\\d+)(?:件)?[）)]\\s*[：:]?\\s*(.*)$").search(l)
		if m == null:
			out.append({"label": "套装", "text": _clean(_rx("^套装[：:]?\\s*").sub(l, "")), "color": XUiSkin.TEXT})
			continue
		var body := m.get_string(3).strip_edges()
		if body.begins_with("(") and body.ends_with(")") or body.begins_with("（") and body.ends_with("）"):
			body = body.substr(1, body.length() - 2)
		tiers.append({"label": "%s 件" % m.get_string(2), "text": _clean(body), "color": XUiSkin.TEXT, "need": int(m.get_string(2)), "n": tiers.size()})
	for t in tiers:  # 件数没到的压暗
		t["dim"] = actor is XActor and int(t.need) > have
	tiers.sort_custom(func(a, b): return a.need < b.need or (a.need == b.need and a.n < b.n))
	return out + tiers


## 词条项配色：有数的按名目染色，整句的只染属性词；〔稀有〕〔吸〕放在名目前面
static func _dress_affix(a: Dictionary) -> Dictionary:
	a["spans"] = name_spans(str(a.name)) if str(a.num) != "" else XStatText.spans(str(a.name), XUiSkin.TEXT)
	if a.has("pre"):
		a.name = str(a.pre) + str(a.name)
		(a.spans as Array).push_front([str(a.pre), XUiSkin.GOLD])
	return a


## 按槽位列词条的界面（装备重铸、武器词条吸取）用的一行：跟装备卡同一个样子，次序由界面自己定。用不上返回空
static func slot_item(a: Dictionary) -> Dictionary:
	if not on():
		return {}
	var it := XTianqiAffixText.card_item(a, XTianqiWeaponAbsorb.entry_tier(a))
	if it.is_empty():
		return {}
	if XTianqiSkillAffix.is_entry(a) and XTianqiSkillAffix.unlearned(a.get("extra", {})):
		it.name = str(it.name) + str(XTianqiAffixText.entry(XTianqiSkillAffix.KEY).get("unlearned", ""))
	it.erase("tip")
	return _dress_affix(it)


# ---- 七印装备 ----

static func _fx(list: Array) -> String:
	return "；".join(PackedStringArray(list.map(func(x): return _clean(str(x.get("text", ""))))))


## 毕业武器：流派印记、真印追加、独有、不立文字刻下的那条；神器：效果和代价。跟 XTianqiQiyinEquip.describe 同一份数据
static func qiyin_rows(obj: Dictionary) -> Array:
	var m := XTianqiQiyinEffects.mark_of(obj)
	var out := []
	var add := func(label: String, fx: Dictionary, color := XUiSkin.TEXT) -> void:
		if not fx.is_empty():
			out.append({"label": label, "text": _fx([fx]), "color": color})
	var key := str(m.get("key", ""))
	match str(m.get("kind", "")):
		"weapon":
			var sc := XTianqiQiyinGear.school(str(m.get("seal", "")))
			var zg := key == XTianqiQiyinEffects.ZHIGE_KEY
			for fx in sc.get("mark", []):
				add.call("印记", XTianqiQiyinEffects.zhige_fx(fx) if zg else fx)
			if bool(m.get("true_seal", false)):
				for fx in sc.get("true_extra", []):
					add.call("真印", fx)
			for fx in XTianqiQiyinGear.weapon(key).get("effects", []):
				if str(fx.get("code", "")) != "random_unique":
					add.call("独有", XTianqiQiyinEffects.zhige_fx(fx) if zg else fx)
			var u := str(m.get("unique", ""))
			for fx in XTianqiQiyinGear.weapon(u).get("effects", []) if u != "" else []:
				add.call("刻下", XTianqiQiyinEffects.zhige_fx(fx) if u == XTianqiQiyinEffects.ZHIGE_KEY else fx)
		"artifact":
			var af := XTianqiQiyinGear.artifact(key)
			for fx in af.get("effects", []):
				add.call("效果", fx)
			for fx in af.get("costs", []):
				add.call("代价", fx, XUiSkin.DOWN)
	return out


## 套装有哪几件：list ＝ [[名, 穿着没有], …]，已穿亮字、没穿灰字（T979，小A 审字）
static func _parts_row(label: String, list: Array) -> Dictionary:
	var spans := []
	for x in list:
		if not spans.is_empty():
			spans.append(["、", XUiSkin.TEXT_3])
		spans.append([x[0], XUiSkin.TEXT if x[1] else XUiSkin.TEXT_3])
	return {"label": label, "text": "".join(PackedStringArray(spans.map(func(q): return q[0]))), "color": XUiSkin.TEXT, "spans": spans}


## 七印套装：名字　已穿／共几件（看着的这件也算）、各部位、各档效果，没到的压暗
static func qiyin_suit_rows(obj: Dictionary, actor) -> Array:
	var m := XTianqiQiyinEffects.mark_of(obj)
	if str(m.get("kind", "")) != "set":
		return []
	var seal := str(m.get("seal", ""))
	var st := XTianqiQiyinGear.set_of(seal)
	var pieces: Array = st.get("pieces", [])
	var have := {str(m.get("part", "")): true}
	if actor is XActor:
		for e in actor.equip_list():
			var w := XTianqiQiyinEffects.mark_of(e)
			if str(w.get("kind", "")) == "set" and str(w.get("seal", "")) == seal:
				have[str(w.get("part", ""))] = true
	var nm := str(st.get("name", ""))
	var head := "%s　%d/%d" % [nm, have.size(), pieces.size()] if actor is XActor else "%s　共 %d 件" % [nm, pieces.size()]
	var out := [{"label": "", "wide": true, "text": head, "color": XUiSkin.GOLD_LIGHT, "spans": [[head, XUiSkin.GOLD_LIGHT]]}]
	if actor is XActor:
		out.append(_parts_row("部位", pieces.map(func(x): return [str(x.name).trim_prefix(nm + "·"), have.has(str(x.part))])))
	for b in st.get("bonuses", []):
		out.append({"label": "%d 件" % int(b.count), "text": _fx(b.get("effects", [])), "color": XUiSkin.TEXT, "need": int(b.count), "dim": actor is XActor and int(b.count) > have.size()})
	return out


## 七印装备牌上小字前面的「白印 · 七印套装」（真印写在名字里，小字不重复，省得把等级挤没）
static func qiyin_head(obj: Dictionary) -> Array:
	var m := XTianqiQiyinEffects.mark_of(obj)
	var out := []
	var seal := str(m.get("seal", ""))
	if seal != "":
		out.append(str(XTianqiQiyin.seal_info(seal).get("seal", seal)))
	out.append(str(XTianqiQiyinEquip.data().get("names", {}).get("kind_" + str(m.get("kind", "")), "")))
	return out.filter(func(x): return x != "")


# ======================================================================
# 说明文字
# ======================================================================

static func _space(s: String) -> String:
	return XTianqiSkillCategory._space_cjk_num(s)


## 原版说明里剩下的句子：口语换掉、属性名统一、加减号和空格统一
static func _clean(raw: String) -> String:
	var t := raw.strip_edges().replace("%%", "%").replace("＋", "+").replace("－", "-").replace("％", "%").replace("\"", "")
	t = _rx("\\*(?=\\s*[+−-]?\\d)").sub(t, "×", true)   # 只有后面跟着数的才是乘号；招名里的「灭*极」照写
	for p in [["你的任何伤害都?会?", "伤害"], ["造成任何伤害(?:都)?会?", "造成伤害时"], ["为(?:敌人|对方|目标)(?:附加|施加|添加)", "附加"], ["对(?:敌人|对方|目标)(?:附加|施加)", "附加"],
			["(?:都)?有?(\\d+(?:\\.\\d+)?%)的?(?:几率|概率)", "$1 概率"], ["(\\d)[wW](?![a-zA-Z])", "$1 万"], ["hpmptp", "生命、魔法、TP"], ["雷电意外的", "雷电以外的"], ["时{2,}", "时"], ["提高自身", "自身"], ["当你", ""], ["你的", ""], ["你(?!与我)", ""],
			["提高(\\d)", "+$1"], ["增加(\\d)", "+$1"], ["降低(\\d)", "-$1"], ["[xX](?=\\d)", "×"],
			["物理(?:伤害)?抵抗", "物理抗性"], ["伤害抵抗", "抗性"], ["双防", "双抗"], ["物理防御(?:力)?|物防", "物抗"], ["魔法防御(?:力)?|魔防", "魔抗"], ["(?<=\\d)能量|能量(?=\\s*[+\\-\\d])", " TP"], ["法力", "魔法"],
			["([物火冰雷土风圣暗奥]|物理|火焰|寒冰|雷电|大地|自然|神圣|黑暗|奥术|虚空|混沌)伤(?!害)", "$1伤害"], ["爆伤|暴伤", "暴击伤害"]]:
		t = _rx(p[0]).sub(t, p[1], true)
	t = _rx("(?:减伤|(?:受到的)?所有伤害(?:降低|减少|\\s*[-−]))\\s*(\\d{2,})(?![\\d.]*%)").sub(t, "承伤每段 -$1", true)
	t = XTianqiSkillCategory._tidy_prose(t)
	t = t.replace("物防", "物抗").replace("魔防", "魔抗").replace("魔攻力", "魔攻").replace("物攻力", "物攻").replace("暴击伤害", "爆伤")
	t = _rx("(?<!避)暴击(?=(?:[、和与](?:命中|闪避|反击|魔闪|爆伤|全闪避)率?)*\\s*[+−-]\\s*\\d)").sub(t, "暴击率", true)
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
	s = _rx("(?<=\\d%)、").sub(_rx("(?<=\\d) */ *(?=\\d)").sub(s, "/", true), "，", true)
	if not s.contains("每级"):  # 「物攻×120%　魔攻×120%」是两项
		s = s.replace("　", "，")
	s = _rx("(?<=%)(?=最伤害)").sub(s, "，", true)
	s = _rx("(?<=率)(?=(?:暴击|命中|闪避|反击)率)|(?<=终伤)(?=爆伤)|(?<=\\d)、(?=[物魔双敏最])").sub(_rx("([+*xX×\\-]\\d+(?:\\.\\d+)?%?) +(?=[\\x{4e00}-\\x{9fff}])").sub(s, "$1，", true), "、", true)
	for i in s.length():
		var ch := s[i]
		if ch in "(（「":
			deep += 1
		elif ch in ")）」":
			deep -= 1
		var ratio := ch == "/" and buf != "" and buf[-1].is_valid_int() and i + 1 < s.length() and s[i + 1].is_valid_int()   # 「1/888」是一个数
		if deep <= 0 and ch in "，,；;。/" and not ratio:
			out.append(buf)
			buf = ""
		else:
			buf += ch
	out.append(buf)
	return out.map(func(x): return str(x).strip_edges()).filter(func(x): return x != "")


## 一句是不是「名目＋数」：是就返回它说的能力键，不是返回空
static func _keys_of(clause: String, st: Dictionary, note: String) -> Array:
	var t := _rx("^(?:且|并|你的|其)+").sub(clause, "").replace("＋", "+").replace("－", "-").replace("−", "-").replace("％", "%").replace(" ", "")
	var m := _rx("^(.+?)(?:提高|增加|降低|减少)?([+\\-xX×*]|(?<=[高加低少率抗抵御])|(?<=最大生命)|(?<=生命值)|(?<=最大魔法)|(?<=魔法值))(\\d+(?:\\.\\d+)?)%?$").search(t)
	if m == null:
		return []
	var nm := _rx("(?:提高|增加|降低|减少)$").sub(m.get_string(1), "")
	if _rx("受到的?(?:所有|直接)?伤害|^减伤$|^免伤$|^(?:所有|直接)?承伤$").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("flat"))
	if _rx("无视.*(?:抵抗|抗性|防御|[物魔双]抗)").search(nm) != null:
		var pk := st.keys().filter(func(k): return str(k).begins_with("pen"))
		return pk if not pk.is_empty() else ["dead"]
	if _rx("消耗").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("use"))
	if _rx("技能.*暴击|(?:战技|魔法)暴击").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("cri"))
	if _rx("\\d.*技能?伤|\\d ?技能$|三阶|[凡玄天]技.*伤|^技能伤害?\\s*$").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("sk:"))
	if _rx("^(?:所有|全)?武器伤害?$").search(nm) != null:
		return st.keys().filter(func(k): return str(k).begins_with("wt:"))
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
			if en == "治疗" and p in ["治疗效果", "治疗量"] and st.has("el:%d" % e):
				keys.append("el:%d" % e)
				hit = true
			elif en != "" and p in [en + "伤害", en + "伤", en, en.left(1) + "伤"] or p in ({3: ["冰伤", "冰伤害"], 5: ["电伤", "电伤害"], 9: ["暗伤", "暗伤害"]} as Dictionary).get(e, []):
				keys.append("el:%d" % e)
				hit = true
		for k in st:
			if str(k).begins_with("skp:"):
				var bp := _bare(p).trim_prefix("技能").trim_suffix("伤害")
				var bs := _bare(_skill(int(str(k).get_slice(":", 1))))
				if bp.length() >= 2 and (bp.begins_with(bs) or bs.begins_with(bp) or bp.length() >= 3 and (bs.contains(bp) or bp.contains(bs))):
					keys.append(k)
					hit = true
		if not hit:
			return []
	return keys


## 话题 → 对应能力键的开头（空＝启封停用）。原版同一件事写法太杂，凡是能力数据已经写成行的话题，原文都不再照抄
const _TOPIC := [
	["再次行动|再动|再次释放|再释放|再施放|攻击次数|攻击速度|连击[：:]|多一次行动", []],
	["承伤每段|受到的?.{0,8}伤害|受伤害|免伤|减伤|^.{0,4}承伤 ?[−\\-]", ["flat", "rate", "s6", "s7"]],
	["免疫", ["imm"]],
	["装备武器时|武器伤", ["wt", "bonus"]],
	["药剂|药物", ["s3"]],
	["最大\\s*(?:TP|能量)\\s*值?\\s*[+＋]\\s*\\d+", ["tpmax"]],
	["对(?:野兽|亡灵|人形|龙族|元素|恶魔|巨人|灵魂|植物|妖精|机械|外界|所有种族)(?:[和及与、](?:野兽|亡灵|人形|龙族|元素|恶魔|巨人|灵魂|植物|妖精|机械|外界))*造成的?伤害", ["race"]],
	["[凡玄天]技伤|\\d ?技能?伤|\\d ?技能 ?[+＋]|级.{0,2}能伤|三阶.*伤|技能伤(?:害)?\\s*[+＋]|传承技能伤|魔法类型技能伤", ["sk", "skp"]],
	["(?:物品|精魂)掉落|经验获取", ["s9", "drop"]],
	["^治疗值\\s*\\d+", ["eln:10"]],
	["每回合.{0,4}(?:回复|恢复)|回合结束时.{0,2}(?:回复|恢复)", ["x7", "x8", "x9"]],
	["无视.{0,45}(?:抗|防|性|伤害)|穿透", ["pen"]],
	["反击|魔反|反射", ["x6", "x5"]],
	["暴击概率|暴击、命中|暴击率|[^避]暴击 ?[+＋]|^暴击|^命中率?[，、+＋ ]|战爆|魔爆|魔暴", ["x2", "x0", "cri", "crit"]],
	["爆伤|暴击伤害|终伤|最终|最伤害|伤害合计|等效伤害|^(?:造成的(?:生命)?)?伤害(?:加成)?\\s*[+＋]|^女帝伤害\\s*[+＋]\\s*\\d+%", ["crit", "bonus"]],
	["闪避|魔闪", ["x1", "x3", "x4"]],
	["(?:火焰|寒冰|冰霜?|大地|雷电?|自然|奥术|神圣|黑暗|虚空|混沌|空间|元素|光属性|水属性|风|物理?|全属性).{0,3}伤", ["el", "eln"]],
	["受到攻击率|仇恨", ["s0"]],
	["(?:魔法|战技|技能|能量|TP).{0,3}消耗", ["use", "s4"]],
	["治疗(?:效果|值|量)", ["el:10", "eln:10", "s2", "s3"]],
	["(?:双攻|双抗|双防|物攻|魔攻|物抗|魔抗|敏捷|幸运|全属性|所有属性|最大生命|最大魔法|主属性|魔法值|速度).{0,6}[+＋\\-−×xX*]\\s*\\d", ["p", "pf", "pb"]],
]
## 有专属代码的装备（独有特效、本作自己做的神器）：原文照留，只丢上表里和能力行同一件事的；KyoUnique 只是外框标记，不算专属代码
const _OWN_CODE := "<(?:Codex|Garou|Yunshang|Guyu|Claude|AlienTransition)"


## 这句说的是能力行已经管的事吗：是就返回 true，并把读不到的记进清单
static func topic_covered(c: String, st: Dictionary, params: Array, own_code: bool, raw := {}) -> bool:
	c = _rx("[受收]到?的?攻击(?:概|几)率").sub(c, "受到攻击率")
	if _rx("提到|封顶|上限(?:从|提|由| ?\\+)|每层|每级|持续|开局|开场|开战|进入战斗|(?<!暴击)概率(?!再次|再动|再释)|几率|每次|每段(?!承伤)|时|后|追加").search(c) != null and _rx("再次行动|再次释放|再施放|承伤每段 ?−?-?\\d+$|装备武器时|使用药剂时").search(c) == null:
		return false
	for tp in _TOPIC:
		if _rx(tp[0]).search(c) == null:
			continue
		var keys := []
		for pre in tp[1]:
			keys.append_array(st.keys().filter(func(k): return str(k).begins_with(pre)))
		if _rx("爆|暴").search(c) == null and tp[1].has("bonus"):  # 说的是伤害，不拿爆伤去顶
			keys = keys.filter(func(k): return k != "crit")
		var hit := not keys.is_empty()
		if tp[1].has("p") and not c.contains("%") and params.any(func(x): return float(x) != 0.0):
			hit = true
		if not hit and own_code and not tp[1].is_empty():
			return false
		if hit and not keys.is_empty() and tp[1].has("p") and not c.contains("%") and params.any(func(x): return float(x) != 0.0):
			keys = []   # 加的是固定数：已经在基础属性里
		if hit and not keys.is_empty() and not nums_match(c, keys, st, raw):
			if _rx(PURE_RX).search(c) != null or _rx("^(?:装备武器时|使用药剂时|对.{1,8}伤害|.+?(?:所有|全)属性)").search(c) != null:
				_note("off", c, keys)   # 就是「名目＋数」，卡上照数据写了，旧说明的数不再写
				return true
			_note("differ", c, keys)   # 说的是同一类事，数却对不上（定制的那句）：原句留着
			return false
		_note("row" if hit else "dead" if tp[1].is_empty() else "none", c, keys)
		return true
	if _rx("伤害\\s*[+＋]\\s*\\d+%$").search(c) != null and st.keys().any(func(k): return str(k).begins_with("skp:")):
		var skps := st.keys().filter(func(k): return str(k).begins_with("skp:"))
		_note("row" if nums_match(c, skps, st, raw) else "off", c, skps)
		return true
	return false


## 句子里的数都能在这几项能力里找到吗（封顶前后都认）。等级段「1～45 级」不算数
static func nums_match(c: String, keys: Array, st: Dictionary, raw: Dictionary) -> bool:
	var have := {}
	for k in keys:
		for src in [st, raw]:
			if src.has(k):
				var v := float(src[k])
				for q in [v, v * 100.0, v - 1.0, (v - 1.0) * 100.0, v + 1.0, (v + 1.0) * 100.0]:
					have[_n(absf(q))] = true
	for m in _rx("(?<![\\d.,])\\d+(?:\\.\\d+)?").search_all(_rx("\\d+\\s*[-～~、和]?\\s*\\d*\\s*(?:级|及|技能)").sub(c.replace(",", ""), "", true)):
		if not have.has(_n(float(m.get_string()))):
			return false
	return true


## 只有名目和数的句子，没有别的意思
const PURE_RX := "^(?!命中双|暴击敏捷|所有人)(?:物品掉落率?|治疗值|造成|所有|全系|全|物理|魔法|最终|最|终|爆伤|暴击率?|命中率?|闪避率?|全闪避|伤害|伤|双攻|双抗|幸运|敏捷|行动速度|生命|[、和的 ])+(?:[+−×]|(?<=治疗值 ))\\s*\\d+(?:\\.\\d+)?%?(?:～\\d+%)?(?:[（(][^）)]*[）)])?$"


static func _note(kind: String, c: String, keys := []) -> void:
	if trace != null:
		trace.append([kind, c, keys])


## 正在核数时记下：没有能力撑着的句子（XTianqiGearCard.trace 非空时才记）
static var trace = null


## 效果写在技能动作、公共事件或角色模块里、按「装着这件」判断的（特性里读不到）：带这类话的那句整句照写，不拿能力去核。
## 武器、防具各一份底装备号；xiyou_tianqi_gear_card 从数据库反查，漏登记会红
const CODE_FX := {
	"armor": [3588, 3614, 3666, 3677, 3800, 3824, 4306, 4513, 4564, 4582, 4992, 4998],
	"weapon": [1926, 1927],
}
const CODE_FX_T941_ARMOR := [3572, 3668, 3673]
const CODE_FX_RX := "多一段|再次释放|再施放|额外造成一次|额外释放一次|伤害次数|第三箭|袭杀|前 ?2 ?回合|反弹|被攻击的目标|治疗效果 ?[+]|捆住的目标|(?:「炎帝」施放后回复|炎帝放完回复)|生命之水全体那一次|沙和尚被打时"


static func code_fx(obj: Dictionary) -> bool:
	var kind := "weapon" if XHelpCard.kind_of(obj) == "weapon" else "armor"
	var base := int(obj.get("base", obj.get("id", 0)))
	if CODE_FX[kind].has(base):
		return true
	return kind == "armor" and XTianqiBase.TUNE_T941 and CODE_FX_T941_ARMOR.has(base)


## 说明行里的注释括号，只有这几种可以去掉；别的括号一律跟主干一起留着（「剑诀多一段（+20%）」不能只剩「+20%」）
const NOTE_BRACKETS := [
	"[（(](?:魔法|战技)[）)]$",
	"[（(]装备、套装、种族、宝珠.*?(?:最多|上限).*?[）)]$",
	"（?属性同普通攻击）",
	"[（(]\\s*[）)]$",
]
## 括号前面是一句话（不是特效名）：带数、带动词
const STATEMENT_RX := "\\d|多.段|翻倍|有效|每[层级次]|承受|可以|不会|随.*提[升高]|伤害.*[+−-]"
## 打头的条件：后面几句都挂在它下面，要留一起留，不能拆开单删
const COND_RX := "^(?:本场每|每(?!段|级|回合)|当|若|如果|装备.{0,4}武器时|普攻|.{0,8}(?<!同)时(?!间)|.{0,10}后$|进入战斗|战斗开始|开局|开场|.{0,8}(?:低于|高于|不足)|.{0,6}(?:几率|概率)(?:获得|使|为|让|对))"


## 说明行 → {extra: 附加行, suits: 套装原句, owner: 专属, growth: 成长}。raw 是没封顶的能力数，fixed 是单件固定特效的句子
static func parse(obj: Dictionary, lines: Array, own: Dictionary, note: String, push: Array, has_attack: bool, by_skill := {}, params: Array = [], has_learn := false, raw := {}, fixed: Array = [], has_growth := false, has_when := false, dead_push: Array = []) -> Dictionary:
	var st := own.merged(by_skill)
	var out := {"extra": [], "suits": [], "owner": "", "growth": [], "learn": []}
	var base := _bare(str(obj.get("name", "")))
	var own_code := _rx(_OWN_CODE).search(note) != null
	var push_txt := "".join(PackedStringArray(push.map(func(r): return str(r.text))))
	var fixed_txt := "，".join(PackedStringArray(fixed))
	var party := []  # 特性里已经另写成行的
	for t in obj.get("traits", []):
		match int(t.get("code", 0)):
			31: party.append(_rx("^攻击属性"))
			55: party.append(_rx("装备(?:两|2)把|双持"))
			51, 52: party.append(_rx("(?:可以|能够|可)(?:装备|使用|穿戴).*(?:武器|盔甲|护甲|甲)"))
			54: party.append(_rx("(?:无法|不能|不可)(?:再)?(?:装备|穿戴|佩戴)|招式的限制"))
			64: party.append(_rx("偷袭|先发制人|先制|遇敌|金[钱币].*倍|掉落.*倍"))
	for src in lines:
		var t := str(src).replace("\\lock[1]", "").strip_edges()
		var uniq := t.begins_with("◆唯一")
		t = _rx("^◆唯一\\s*").sub(t, "")
		if t.begins_with("套装"):
			out.suits.append(t)
			continue
		if t.begins_with("固有特效") and not fixed.is_empty():  # 单件固定套装：照 XTianqiSuitFixed 的实际效果另写
			_note("fixed", t)
			continue
		var mr := _rx("^特效[（(](常驻|唤醒)[）)]\\s*[：:]\\s*(.+)$").search(t)
		if mr != null:  # 天衣的神纹：整句照写
			out.extra.append({"label": mr.get_string(1), "text": _clean(mr.get_string(2))})
			continue
		t = _rx("^(?:固有)?(?:特效|效果|符石)\\s*[：:]\\s*").sub(t, "")
		var mo := _rx("^专属[：:\\s]\\s*(.+)$").search(t)
		if mo != null:
			out.owner = mo.get_string(1)
			continue
		# 心钢、盛名的层数和倍率由成长模块结算，不在装备特性里：整行照写，不拿特性去核；倍率正好 1 的不写
		if _rx("^(?:本场)?成长[：:]").search(t) != null and _rx("心钢|盛名").search(t) != null:
			out.extra.append({"label": "附加", "text": _clean(_rx("[；;，,]?[^；;，,]*[×xX*]\\s*1$").sub(t, "")).replace("；", "，")})
			continue
		t = _rx("最大MP[,，]HP").sub(t, "最大魔法、最大生命")
		t = _rx("法宝等级上限随楼层提升[，,；;]?").sub(t, "")
		if XTianqiGear.fabao_applies(obj) and _rx("^(?:法宝)?每一?级(?:增加|提高)").search(t) != null:
			_note("none", t, ["fabao_old_growth"])  # 启封法宝成长已由 XTianqiGear.fabao_param 接管，原版旧每级说明不生效
			continue
		if _rx("^全属性\\s*[+＋]\\s*200\\s*[+＋]\\s*[（(]?[-−]?1000").search(t) != null:
			_note("none", t, ["variance_text"])  # 星神护符原版随机浮动说明
			continue
		if not by_skill.is_empty() and t.begins_with("光环"):  # 光环行照技能数据另写
			_note("aura", t)
			continue
		for p in NOTE_BRACKETS:
			t = _rx(p).sub(t, "").strip_edges()
		if has_learn and _rx("^(?:.{0,6}[（(])?(?:技能[：:]|(?:添加|获得|习得|学会).{0,3}(?:技能|战技|魔法))").search(t) != null:
			_note("learn", t)
			continue
		if t.begins_with("技能：") or t.begins_with("技能:"):
			t = "习得「%s」" % t.substr(3)
		if t == "" or t.contains("无级别") or t.contains("此物品无等级限制") or _rx("^使用等级[：:]?\\d+$").search(t) != null:
			continue
		if _rx("随(?:使用者|人物|玩家)?等级提[升高]").search(t) != null or has_growth and _rx("^成长[：:].*每级").search(t) != null:
			if has_growth:
				_note("growth", t)
				continue
			var g := _rx("[（(](.*)[）)]").search(t)
			var gt := g.get_string(1) if g != null else t
			out.growth.append(_clean(_rx("随(?:使用者|人物|玩家)?等级提[升高]").sub(gt, "随等级提升")))
			continue
		# 「名字(…)」：前面是一句话的，括号是它的补充，整句照写；前面只是特效名的，名字和里面的话都留
		var fx := ""
		var inner := t
		var mn := _rx("^([^，；（(]{1,28})[（(](.*)[）)]$").search(t)
		if mn != null and not _keys_of(mn.get_string(1), st, note).is_empty() and not code_fx(obj) and not own_code and _rx("伤害\\s*[+＋]\\s*\\d+%$").search(mn.get_string(1).strip_edges()) != null and st.keys().any(func(k): return str(k).begins_with("skp:")):
			_note("row", t, st.keys().filter(func(k): return str(k).begins_with("skp:")))  # 主干 SkillPass 已在能力行实读，括号未接线副效不展示（如启动）
			continue
		if mn != null and _keys_of(mn.get_string(1), st, note).is_empty():
			fx = mn.get_string(1).strip_edges().trim_suffix("：").trim_suffix(":")
			inner = mn.get_string(2).strip_edges()
			var mw := _rx("^只有(.+?)能够?装备$").search(inner)
			if mw != null:
				if out.owner == "":
					out.owner = mw.get_string(1)
				continue
			if _rx(STATEMENT_RX).search(fx) != null and not DROP_NAMES.has(fx):
				if not code_fx(obj) and not own_code and _rx("伤害\\s*[+＋]\\s*\\d+%$").search(fx) != null and st.keys().any(func(k): return str(k).begins_with("skp:")):
					_note("row", t, st.keys().filter(func(k): return str(k).begins_with("skp:")))  # 主干 SkillPass 已在能力行实读，括号未接线副效不展示（如紫啮、启动）
					continue
				if not code_fx(obj) and not own_code and _rx("^机械再生翻倍$").search(fx) != null:
					if not st.has("x7"):
						_note("none", t, ["passiveXPBST_gear"])  # 机钺：passiveXPBST 写在防具上不生效，待 T941 改特性后自动上卡
					else:
						_note("row", t, ["x7", "x8"])  # T941 已改特性 22（回生/回魔 +5%），已在能力行实读，不再重复写旧句
					continue
				_note("text", _clean(t))
				out.extra.append({"label": "附加", "text": _clean(t) + (" · 唯一" if uniq else "")})
				continue
		if not by_skill.is_empty() and _rx("^(?:光环|使所有人|获得庇护阵法)").search(inner) != null:
			_note("aura", inner)
			continue
		if has_when and _rx("(?:生命|魔法)值?(?:低于|高于|大于|小于|为?满)").search(inner) != null:
			_note("when", inner)
			continue
		if (note.contains("<BuffTimeReduce") or note.contains("<BuffTimeAdd")) and _rx("(?:状态|毒状态).*(?:增加|延长).*回合").search(inner) != null:
			_note("none", inner, ["BuffTime_noread"])
			continue
		if note.contains("<ImmunityBuff") and inner.contains("抵抗诅咒"):
			_note("none", inner, ["ImmunityBuff_noread"])
			continue
		if note.contains("<learningSkill") and inner.contains("参悟值"):
			_note("none", inner, ["learningSkill_noread"])
			continue
		if not code_fx(obj) and not own_code and _rx("^(?:(?:「炎帝」施放后回复|炎帝放完回复)|生命之水全体那一次|沙和尚被打时)").search(inner) != null:
			_note("none", inner, ["no_code_hook"])  # 离火、鸣贝、含责：全仓无钩子代码，待 T941 补接线
			continue
		if code_fx(obj) and _rx(CODE_FX_RX).search(t) != null:
			out.extra.append({"label": "附加", "text": _clean(_rx("^你的").sub(_named(fx, base, inner), ""))})
			continue
		if has_attack and _rx("普通攻击|普攻").search(inner) != null:
			var keep := []
			var has_steal := false
			for ma in _rx("<Replace Attack:\\s*(\\d+)>").search_all(note):
				if _rx("(?i)<HP Life Steal:\\s*[\\d.]+%>").search(str(XDB.rec("Skills", int(ma.get_string(1))).get("note", ""))) != null:
					has_steal = true
			for c in _split(_rx("变为吞噬吧，黑炎！\\s*").sub(inner, "变为吞噬吧黑炎，")):   # 招名里自带逗号
				if c.begins_with("专属伤害") and st.keys().any(func(k): return str(k).begins_with("skp:")):
					_note("row", c)   # 已经写成「+n%「某招」伤害」
					continue
				if has_steal and _rx("吸取.*生命|回复上限为最大生命").search(c) != null:
					_note("attack", c)  # P2-12：普攻吸血已由 attack_rows 按启封实算倍率另写
					continue
				if _rx("普通攻击|普攻|合计|每段.*×|^(?:(?:每段|每个目标)?(?:幸运|敏捷|行动速度|物理攻击|魔法攻击|物攻|魔攻|、|取高)+\\s*[×xX*]\\s*\\d+(?:\\.\\d+)?%?[＋+]?)+$|^[^，]{2,6}\\s*[×xX*]\\s*\\d+%?$|每次一段|属性同|^每段(?:物理|魔法)").search(c) == null:
					keep.append(_clean(c))
				else:
					_note("attack", c)
			if not keep.is_empty():
				out.extra.append({"label": "普攻", "text": "，".join(PackedStringArray(keep))})
			continue
		if not push.is_empty() and (_rx("战斗开始|开战|开场|开始全友军|全友军减伤|任何伤害|附带|附加|施加|添加|造成伤害|命中对?敌人|命中时|进入战斗|开局|自身无法行动|提高自身|治疗时|治疗效果时|治愈效果|暴击时|暴击使|回合结束(?:后|恢复|回复)|每回合损失|每段命中追加|全队结算伤害|全属性全面提升|可以低于\\d+次|抵抗\\d+次|获得['‘「]|非必中技能|仙道模式|仙道·?破虚").search(inner) != null or _rx("伤害结果|结算伤害").search(inner) != null and _rx("结果 ×|造成伤害|伤害加成").search(push_txt) != null or push.any(func(r): return str(r.get("state", "")) != "" and (fx != "" and str(r.get("state", "")).begins_with(fx) or inner.contains(str(r.get("state", "")))))):
			var has_num := _rx("\\d").search(inner) != null
			var part := push.filter(func(r): return not bool(r.get("exact", false)) and (not bool(r.get("whole", true)) or has_num and _rx("\\d").search(str(r.text).get_slice("　", 1)) == null))
			if part.is_empty():
				_note("push", t, [push_txt])
				for c in _split(inner):   # 「安抚之光多持续 1 回合」说的是技能挂的状态，不是上面这几行
					if c.contains("多持续"):
						out.extra.append({"label": "附加", "text": _clean(c)})
				continue
			out["said_push"] = part  # 状态自己的说明不全：照写原句，那几行不全的不另写
			var said := _split(inner)
			while said.size() > 1:  # 打头的常驻加成、停用的再动另有去处，不跟着重写
				var ks := _keys_of(said[0], st, note)
				var gone := not ks.is_empty() and ks.all(func(k): return DEAD.has(k))
				if not gone and (ks.is_empty() or not ks.all(func(k): return st.has(k)) or not nums_match(said[0], ks, st, raw)):
					break
				_note("dead" if gone else "row", said[0], ks)
				said.pop_front()
			var sent := _clean(_named(fx, base, "，".join(PackedStringArray(said))))
			if part.size() == 1 and int(part[0].get("pct", 100)) < 100:  # 几率以数据为准
				sent = _rx("^([^%]*?)\\d+(?=% 概率)").sub(sent, "${1}%d" % int(part[0].pct))
			_note("push_text", sent)
			out.extra.append({"label": "附加", "text": sent + (" · 唯一" if uniq else "")})
			continue
		if not dead_push.is_empty() and not code_fx(obj) and not own_code and (_rx("战斗开始|开战|开场|附带|附加|施加|添加|造成(?:任何)?伤害|进入战斗|开局|命中(?:敌人|使|时)|暴击时|使目标|使敌|全队|友军|被攻击的目标").search(inner) != null or dead_push.any(func(dp): return str(dp.name) != "" and (inner.contains(str(dp.name)) or fx != "" and str(dp.name).begins_with(fx)))):
			var dp_aplus := dead_push.any(func(dp): return int(dp.sid) in XTianqiLedger.LEGACY_APLUS_STATES)
			var dp_enemy_elem := dead_push.any(func(dp): return bool(dp.get("enemy_elem", false)))
			var keep_dp := []
			for c in _split(inner):
				var ks_dp := _keys_of(c, st, note)
				if not ks_dp.is_empty() and ks_dp.all(func(k): return st.has(k)):
					_note("row", c, ks_dp)
					continue
				if dp_aplus and _rx("再动|吻月|子午乾坤|持续\\s*\\d+").search(c) != null:
					_note("dead", c, ["act"])
					continue
				if dp_enemy_elem and _rx("受到的.*伤害|伤害(?:提高|增加|降低|减少|\\*|[×xX+−-])|直到回合结束|持续|\\d+\\s*回合|附带|附加|施加|造成.*(?:效果|伤害)|命中|被攻击的目标|不可被清除|逆伤|神圣击破|赤珠|八千梦|天破|龙虎|痛苦加深|太虚|佛光|蔑视|斩魄|云势").search(c) != null:
					_note("none", c, ["enemy_elem_rate"])
					continue
				if _rx("附带|附加|施加|添加|造成.*伤害|虚弱剧毒|冰冷|减速|敏捷|行动速度|全属性|所有属性|物攻|魔攻|物抗|魔抗|双攻|双抗|护甲|持续\\s*\\d+(?:[~～-]\\d+)?\\s*回合|使目标|使敌|进入战斗|开局|开场|冲锋|大鹏|火目|陨星|斩魄|魔拥|音晨|畏手畏脚|戒尘|飞龙|断愁").search(c) != null:
					_note("none", c, ["empty_or_missing_state"])
					continue
				keep_dp.append(c)
			if keep_dp.is_empty():
				continue
			inner = "，".join(PackedStringArray(keep_dp))
		if XTianqiGearBookFx.is_legacy_line(obj, t):
			_note("none", inner, ["gear_book_fx"])  # T960：由 XTianqiGearBookFx.card_rows 统一写出规范短句（472 学不到不写）
			continue
		if not code_fx(obj) and not own_code and not note.contains("<AgainUse") and _rx("额外(?:造成|增加|攻击|释放)\\s*[\\d一二两三四五六七八九十]+\\s*[段次]|(?:影杀|跳跃射击|坍缩黑洞|炎柱术|灵光连刃|狂风斧法).*(?:再次释放|再施放)|伤害次数\\s*[+＋]\\s*\\d+").search(inner) != null and not st.has("hits"):
			_note("none", inner, ["no_code_hits"])  # 无代码钩子/已被 drop_if 剥离的额外段数或招式再释放
			continue
		if not code_fx(obj) and not own_code and not st.keys().any(func(k): return str(k).begins_with("cri:")) and _rx("袭杀暴击率").search(inner) != null:
			_note("none", inner, ["no_code_hits"])  # W:1025 袭击者：Skill 790 已 drop_if 移除分支
			continue
		if push.is_empty() and not code_fx(obj) and not own_code and _rx("进入愤怒状态|邪光领域|进入战斗后每回合损失\\d+%生命|暴击降低目标.*(?:物防|物抗)|向后退|枪口会变热").search(inner) != null:
			_note("none", inner, ["empty_or_missing_state"])
			continue
		if push.is_empty() and fixed.is_empty() and not code_fx(obj) and not own_code and _rx("攻击有\\d+%的?(?:概率|几率)附加\\d+点真实伤害").search(inner) != null:
			_note("none", inner, ["no_code_hook"])
			continue
		if not push_txt.contains("结果 ×") and not push_txt.contains("伤害 ×") and not code_fx(obj) and not own_code and _rx("(?:造成(?:所有)?伤害结果|战技终伤结果|结算伤害)\\s*[×xX*+＋]\\s*\\d").search(inner) != null:
			var confirm_tag := "no_code_confirm"
			for pr in push:
				var lr := XTianqiLedger._live_row(XDB.rec("States", int(pr.get("sid", 0))))
				if not lr.is_empty():
					confirm_tag = "pooled_confirm" if str(lr.get("action", "")) == "pool" else "stopped_confirm"
					break
			var confirm_parts := _split(inner)
			if confirm_parts.size() > 1 and not push.is_empty():
				for cp in confirm_parts:
					if _rx("(?:造成(?:所有)?伤害结果|战技终伤结果|结算伤害)\\s*[×xX*+＋]\\s*\\d").search(cp) != null:
						_note("none", cp, [confirm_tag])
					else:
						_note("push", cp, [push_txt])
			else:
				_note("none", inner, [confirm_tag])
			continue
		if not st.keys().any(func(k): return str(k).begins_with("skp:")) and not code_fx(obj) and not own_code and _rx("(?:影杀|碎骨腿)伤害").search(inner) != null:
			_note("none", inner, ["skp"])
			continue
		var parts := _split(inner)
		var eqb_keys := st.keys().filter(func(k): return str(k).begins_with("wpn") or str(k).begins_with("arm"))
		if not eqb_keys.is_empty() and _rx("使?用.{1,10}时[，,]?(?:武器|防具)(?:拥有的)?属性(?:额外)?\\s*[+＋]\\s*\\d+%?$").search(inner) != null:
			_note("row" if nums_match(inner, eqb_keys, st, raw) else "off", inner, eqb_keys)
			continue
		var wt_keys := st.keys().filter(func(k): return str(k).begins_with("wt:"))
		if not wt_keys.is_empty() and parts.size() == 2 and _rx("^使?用.{1,10}时$").search(parts[0]) != null and _rx("^(?:造成的?)?伤害(?:提高|增加)?\\s*[+＋]?\\s*\\d+%?$").search(parts[1]) != null:
			_note("row" if nums_match(inner, wt_keys, st, raw) else "off", inner, wt_keys)
			continue
		var rest := []
		var trig := _rx(TRIGGER).search(inner) != null
		var cond := false
		for i in parts.size():
			var c: String = parts[i]
			if note.contains("<passiveWPNM") and _rx("(?:弓弩|匕首|太刀或剑|斧|矛|枪械)(?:额外)?属性(?:额外)?\\s*[+＋]\\s*\\d+").search(c) != null:
				_note("none", c, ["passiveWPNM_gear"])  # 符石武器 6 件：passiveWPNM 写在武器上不生效，去掉 +200%
				continue
			if st.has("sr:1") and _rx("受到致命伤害.*活下来|免疫死亡").search(c) != null:
				_note("row", c, ["sr:1"])  # 真实 Trait 13·1 抵抗「无法战斗」已上卡
				continue
			if st.has("sr:264") and _rx("免疫.*放逐").search(c) != null:
				_note("row", c, ["sr:264"])  # 真实 Trait 13·264 抵抗「天道*放逐」已上卡
				continue
			var pure := _rx("^[^，]{1,10}?\\s*[+＋\\-−xX×*]\\s*\\d+(?:\\.\\d+)?%?$").search(c) != null
			var known := _keys_of(c, st, note)
			cond = cond or not (not known.is_empty() and known.all(func(k): return st.has(k))) and _rx(COND_RX).search(c) != null and not pure and _rx("每回合.{0,6}(?:回复|恢复)").search(c) == null and _rx("^(?:.{0,4}有)?\\s*\\d+%.{0,2}(?:概率|几率|的几率)(?:再次|再动|再释)").search(c) == null and _rx("^装备武器时$").search(c) == null
			if cond and _fixed_says(c, fixed_txt):
				_note("fixed", c)
				continue
			if cond and i > 0 and _rx("^(?:开局|开场|战斗开始|进入战斗)").search(parts[0]) != null and not known.is_empty() and known.all(func(k): return st.has(k)) and nums_match(c, known, st, raw):
				_note("row", c, known)   # 「开局恢复…，无视物理抗性 +1%」：后半句是常驻的，已经写成行
				continue
			if cond:
				rest.append(c)
				continue
			var keys := _keys_of(c, st, note)
			if not keys.is_empty() and not trig:
				if keys == ["x1"] and not st.has("x1") and st.has("x4") and _bare(c).ends_with(_n(float(st.x4) * 100.0)):
					_note("row", c, ["x4"])
					continue  # 原版把魔法闪避写成了闪避率，照能力写「魔闪」
				if keys == ["bonus"] and not st.has("bonus") and st.has("el:1"):
					_note("row", c, ["el:1"])
					continue  # 「所有伤害」给的是各系伤害
				var live := keys.filter(func(k): return st.has(k) or str(k).length() == 2 and str(k).begins_with("p") and not c.contains("%") and params.size() > int(str(k)[1]) and float(params[int(str(k)[1])]) != 0.0)
				# 数据里没有这项能力：实战不给，不上卡，只记进清单
				if live.is_empty() and _fixed_says(c, fixed_txt):
					_note("fixed", c)
				elif live.is_empty():
					_note("dead" if keys.all(func(k): return DEAD.has(k) or k == "dead") else "none", c, keys)
				else:
					_note("row" if nums_match(c, live, st, raw) or live.any(func(k): return str(k).begins_with("p")) else "off", c, live)
					for k in keys:
						if not live.has(k):
							_note("none", c, [k])
				continue
			elif not keys.is_empty() and keys.all(func(k): return st.has(k)) and _rx(TRIGGER).search(c) == null and not _rx("持续|直到|战斗开始|每").search(inner):
				_note("row", c, keys)
				continue
			if _rx("变?为?必[定中]").search(c) != null and note.contains("<SkillCertainHit"):
				_note("certain", c)
				continue
			if _fixed_says(c, fixed_txt):
				_note("fixed", c)
				continue
			if party.any(func(x): return x.search(c) != null):
				_note("party", c)
				continue
			if topic_covered(_clean(c), st, params, own_code, raw):
				continue
			rest.append(c)
		if cond and rest.any(func(q): return _rx("再次行动|再动|再次释放|再释放|再施放|攻击次数|攻击速度").search(q) != null) and not own_code and not code_fx(obj) and not rest.any(func(q): return _rx("伤害|附加|回复|恢复|抗|攻\\s*[+*x]").search(q) != null):
			_note("dead", "，".join(PackedStringArray(rest)))  # 整句说的是停用的再动、再释放
			continue
		# 同一行别的句子已写成能力行，剩下的只是名字、「持续几回合」这种断头话，就不写
		if rest.size() < parts.size() and rest.all(func(q): return _rx("^持续.{0,3}\\d+.{0,3}(?:回合|次行动)$").search(str(q)) != null or _rx("\\d").search(str(q)) == null and _rx("[装学获获赋召触转免攻放]|不|可").search(str(q)) == null):
			for q in rest:
				_note("name", q)
			continue
		var mw2 := _rx("^只有(.+?)能够?装备$").search("，".join(PackedStringArray(rest)))
		if mw2 != null:
			if out.owner == "":
				out.owner = mw2.get_string(1)
			continue
		if rest.is_empty():
			continue
		var txt := _clean("，".join(PackedStringArray(rest)))
		if txt == "":
			continue
		txt = _named(fx, base, txt)
		_note("text", txt)
		if txt.begins_with("法宝每级") or txt.begins_with("每级"):
			out.extra.append({"label": "每级", "text": _rx("^(?:法宝)?每级\\s*[：:]?\\s*").sub(txt, "")})
			continue
		out.extra.append({"label": "限制" if _rx("^(?:不可|不能|无法|只有|仅限|但是不能)").search(txt) != null else "附加", "text": txt + (" · 唯一" if uniq and trig else "")})
	for m in _rx("<SkillCertainHit:\\s*([\\d,\\s]+)>").search_all(note):
		for id in m.get_string(1).split(",", false):
			if _skill(int(id)) != "":
				out.extra.push_front({"label": "招式", "text": _skill(int(id)) + "必中"})
	return out


## 括号前面的特效名：跟装备同名的、只是「特效」「成长」这种通名的不写
const DROP_NAMES := ["特效", "效果", "成长", "提升", "专属"]


static func _named(fx: String, base: String, txt: String) -> String:
	fx = _rx("^被动\\s*[：:]\\s*").sub(fx, "")
	if fx == "" or DROP_NAMES.has(fx) or base.contains(_bare(fx)) or _bare(fx).contains(base):
		return txt
	if fx.contains("：") or fx.contains(":"):
		return "%s（%s）" % [_clean(fx), txt]
	return "「%s」　%s" % [fx, txt]


## 说明里这句就是单件固定特效的那句吗：数都在里面，说的又是同一件事（也覆盖拆句后的无数字主干与「放大 N 倍」等附句）
static func _fixed_says(c: String, fixed: String) -> bool:
	if fixed == "":
		return false
	var f := fixed.replace(" ", "")
	var nums := _rx("\\d+").search_all(c)
	if nums.is_empty():
		if f.contains("消耗的魔法") and c.contains("消耗的魔法") and c.contains("生命"):
			return true  # A:1584 饮魔者前半句
		if f.contains("黑暗") and c.contains("黑暗") and _rx("赋予|附加|进入|致盲").search(c) != null:
			return true  # A:1611 黑色眼罩
		if f.contains("附带") and c.contains("不会被增幅"):
			return true  # A:637 / A:1558 符文皮甲护手后半句
		return false
	if not nums.all(func(m): return _rx("(?<!\\d)%s(?!\\d)" % m.get_string()).search(f) != null):
		return false
	for w in ["掉落", "获取", "生命", "魔法", "命中", "能量", "TP", "伤害", "倍"]:
		if c.contains(w) and (f.contains(w) or w == "获取" and f.contains("掉落") or w == "能量" and f.contains("TP")):
			return true
	return false


# ---- 单件固定套装、人物等级成长 ----

## 单件固定套装给的实际效果（XTianqiSuitFixed.effect_text 同一份）：{nums: 能写成「数＋名目」的, rows: 整句的, texts: 原句}
static func fixed_fx(obj: Dictionary) -> Dictionary:
	var out := {"nums": [], "rows": [], "texts": []}
	var eq = obj.get("equipment", {})
	var seen := []
	for v in (eq.get("suits", []) if eq is Dictionary else []):
		if seen.has(int(v)):
			continue
		seen.append(int(v))
		if not XTianqiSuitFixed.is_fixed_suit(int(v)):  # 混合套（哥布林脚趾）的 1 件档：穿这一件就有，掉率按 XTianqiDrop.sources_of 落档
			for b in (XDB.rec("EquipSuits", int(v)).get("bonuses", []) if XTianqiSuitFixed.on() else []):
				var br: Array = b.get("bResultPlus", [])
				if int(b.get("requirePieces", 0)) == 1 and br.size() > 2 and float(br[2]) != 0.0:
					out.texts.append("物品掉落率 " + _signed(XTianqiDrop.tier(float(br[2]))) + "%")
					out.nums.append({"num": _signed(XTianqiDrop.tier(float(br[2]))) + "%", "name": "物品掉落率", "spans": name_spans("物品掉落率"), "key": "fixed:%d" % int(v), "group": GROUPS[1]})
			continue
		for b in XTianqiSuitFixed.fixed_bonuses(int(v)):
			var txt := XTianqiSuitFixed.effect_text(b)
			out.texts.append(txt)
			var parts := txt.split("，", false)
			var ms := Array(parts).map(func(q): return _rx("^([^\\d+−-]+?)\\s*([+−-]\\d+(?:\\.\\d+)?%)$").search(q))
			if ms.all(func(m): return m != null):
				for m in ms:
					var nm: String = "命中" if m.get_string(1) == "命中率" else m.get_string(1)
					out.nums.append({"num": m.get_string(2).replace("-", "−"), "name": nm, "spans": name_spans(nm), "key": "fixed:%d" % int(v), "group": GROUPS[1]})
			else:
				out.rows.append({"label": "附加", "text": _clean(txt), "color": XUiSkin.TEXT})
	return out


## 人物等级带来的属性（<Custom Parameters>，XActor.custom_param 同一份数）：「每级 物攻、魔攻 +10」；养成变量加的写眼下的数
static func growth_rows(obj: Dictionary) -> Array:
	var kind := XHelpCard.kind_of(obj)
	var id := int(obj.get("base", obj.get("id", 0)))
	if XActor.EV054_NO_CUSTOM_PARAM and kind == "weapon" and XActor.EV054_CUSTOM_PARAM_WEAPONS.has(id):
		return []
	var cp: Dictionary = XDB.rec("Weapons" if kind == "weapon" else "Armors", id).get("customParams", {})
	var by := {}
	var now := {}
	var ps: Array = cp.get("params", [])
	for i in mini(8, ps.size()):
		if float(ps[i].level) != 0.0:
			var lv := _signed(float(ps[i].level))
			by[lv] = by.get(lv, []) + [PARAM[i]]
		var v := float(ps[i].k)
		for x in ps[i].vars:
			v += float(ps[i].vars[x]) * (XState.current.variable(int(x)) if XState.current else 0.0)
		if v != 0.0:
			now[_signed(v)] = now.get(_signed(v), []) + [PARAM[i]]
	var out := []
	var cap := int(cp.get("levelCap", 0))
	for part in [[by, "人物每升 1 级，", "（%d 级封顶）" % cap if cap > 0 else ""], [now, "养成已加 ", ""]]:
		if not part[0].is_empty():
			out.append({"label": "成长", "text": part[1] + "，".join(PackedStringArray(part[0].keys().map(func(n): return "%s %s" % ["全属性" if part[0][n].size() == 8 else "、".join(PackedStringArray(part[0][n])), n]))) + part[2], "color": XUiSkin.UP})
	return out


# ======================================================================
# 整张卡
# ======================================================================

## 这件给的八项属性（法宝把等级带来的一起算）：卡、装备页列表都用这一份
static func base_params(obj: Dictionary) -> Array:
	var ps: Array = XTianqiGear.effective_params(obj).duplicate()
	if XMagicWeapon.is_magic(obj):
		for i in mini(8, ps.size()):
			ps[i] = roundf(XTianqiGear.fabao_param(obj, i)) if XTianqiGear.fabao_applies(obj) else float(ps[i]) + roundf(XActor.magic_param(obj, i))
	return ps


## 换上后这个人第 i 项实际变多少（百分比、套装都算进去）：装备页列表、卡、商店同一个算法
static func real_delta(a: XActor, temp: XActor, i: int) -> int:
	return int(temp.param(i)) - int(a.param(i)) if a != null and temp != null and i >= 0 else 0


## 同类栏有几个时，换掉哪一个：空的先用，否则换这一项最低的那件（同旧商店的比法）
static func swap_slot(a: XActor, item: Dictionary, i: int) -> int:
	var best := -1
	var low := INF
	var slots := a.equip_slots()
	for k in mini(slots.size(), a.equips.size()):
		if int(slots[k]) == int(item.get("etypeId", 0)):
			var e = a.equips[k]
			var v := float(base_params(e)[i]) if e is Dictionary and not e.is_empty() and i < base_params(e).size() else -INF
			if v < low or best < 0:
				low = v
				best = k
	return best


## 商店：买来换上后的角色；没有这一栏返回 null
static func bought(a: XActor, item: Dictionary, i := 0) -> XActor:
	var k := swap_slot(a, item, i)
	return XEquipment.preview(a, k, item) if k >= 0 else null


## 按高度分页（商人页）：一节放不下就从行间断开，每页至少一行。measure(sections) → 高
static func pack_pages(secs: Array, budget: float, measure: Callable) -> Array:
	var pages := []
	var cur := []
	for sec in secs:
		var kind := ""
		for k in ["kv_rows", "cells", "nums", "rows", "lines"]:
			if sec.has(k):
				kind = k
		if kind == "":
			continue
		var step := 2 if kind == "cells" else 1  # 数字项两个一排时也逐项加：排版自己决定占几行
		var part: Dictionary = sec.duplicate()
		part[kind] = []
		var list: Array = sec[kind]
		for i in range(0, list.size(), step):
			var more := part.duplicate()
			more[kind] = part[kind] + list.slice(i, i + step)
			if float(measure.call(cur + [more])) > budget and not (cur.is_empty() and part[kind].is_empty()):
				if not part[kind].is_empty():
					cur.append(part)
				pages.append(cur)
				cur = []
				more = sec.duplicate()
				more[kind] = list.slice(i, i + step)
				if kind == "kv_rows" and str(more[kind][0].get("label", "")) == "" and more[kind][0].has("head"):  # 换页后第一行补上名目
					more[kind][0] = (more[kind][0] as Dictionary).merged({"label": more[kind][0].head}, true)
			part = more
		if not part[kind].is_empty():
			cur.append(part)
	if not cur.is_empty():
		pages.append(cur)
	return pages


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
				var ln_s := str(ln).strip_edges()
				if _rx("^(?:(?:特效[：:])?这是为纪念【|爬塔挑战赛的第.{1,3}名奖励)").search(ln_s) != null:
					desc.append(_rx("^特效[：:]").sub(ln_s, ""))  # T938 二十节：装备奖励／纪念来历归背景文字，不放进「附加」行
				else:
					lines.append(ln_s)
	var qiyin := XTianqiQiyinEquip.is_qiyin(obj)
	if qiyin:  # 七印的说明是拿数据拼出来的，这里直接从数据另排，不拆句子
		var whole := _bare(str(XHelpCard.plain(str(obj.get("description", "")))))
		lines = lines.filter(func(l): return not whole.contains(_bare(str(l))))
		desc = desc.filter(func(l): return not whole.contains(_bare(str(l))))
	var abyss := XTianqiAbyssWeapons.row(int(obj.get("base", obj.get("id", 0)))) if XTianqiAbyssWeapons.on() and XHelpCard.kind_of(obj) == "weapon" and not XTianqiGear.borrowed_base(obj) else {}
	if not abyss.is_empty():  # T931/T932 深渊武器：减伤、装备攻次、独有特效从数据直出，不让 parse 拆句误删
		lines = lines.filter(func(l):
			var s := str(l)
			if s.begins_with("特效："):
				return false
			if abyss.has("damage_reduction_pct") and s.begins_with("承伤 −"):
				return false
			if int(abyss.get("attack_times", 0)) > 0 and s.begins_with("攻击速度"):
				return false
			return true)
	var mount := XTianqiGear.plain_mount(obj)
	var both := stats(obj)
	var st: Dictionary = both.cap
	var view := XHelpCard.gear_note_views(obj)
	var note := str(view.get("note", ""))
	var cells := []
	if not mount:
		var ps := base_params(obj)
		for i in mini(8, ps.size()):
			if float(ps[i]) != 0.0:
				cells.append([PARAM[i], ("−" if float(ps[i]) < 0.0 else "") + XMenu._group(absi(int(ps[i])))])
	if XMagicWeapon.is_magic(obj) and not mount:
		cells.push_front(["等级", "%d / %d" % [int(XMagicWeapon.effective_level(obj)), int(XMagicWeapon.max_level(obj))]])
	var kv := []
	var own := []
	for r in stat_rows(st):
		var it := num_item(r)
		if it.is_empty():
			r["group"] = GROUPS[2]
			kv.append(r)
		else:
			own.append(it)
	var affix_items := []
	var suits := []
	var detail := []
	if not mount:
		# 随机词条单列：说明里同样的句子不再写
		affix_items = XTianqiAffixText.card_items(obj)
		var affix := XTianqiAffixText.skin_affix_rows(obj)
		for a in affix_items:
			a["group"] = GROUPS[3]
			_dress_affix(a)
		var known := affix.map(func(x): return _bare(str(x.text))) + affix_items.map(func(x): return _bare(str(x.text)))
		var dup := func(l) -> bool: return known.any(func(k): return k != "" and _bare(_rx("^(?:特效|词条)[：:]").sub(str(l), "")).begins_with(k))
		lines = lines.filter(func(l): return not dup.call(l))
		desc = desc.filter(func(l): return not dup.call(l))
		var atk := attack_rows(note, actor)
		var sv := XTianqiGear.stat_list([obj])
		var src: Dictionary = sv[0] if not sv.is_empty() else obj
		var push := push_rows(note, src.get("traits", []))
		var dead_push := dead_push_states(note, src.get("traits", []))
		var sks := skill_rows(src, note, actor)
		var fixed := fixed_fx(obj)
		own.append_array(fixed.nums)
		if not abyss.is_empty() and abyss.has("damage_reduction_pct"):
			own.append({"num": "−%d%%" % int(abyss.damage_reduction_pct), "name": "承伤", "spans": name_spans("承伤"), "key": "abyss_dr", "group": GROUPS[1]})
		var grow := growth_rows(obj)
		var p := parse(src, lines, st, note, push, not atk.is_empty(), sks.keys, XTianqiGear.effective_params(obj), not sks.rows.is_empty(), (sks.raw as Dictionary).merged(both.raw, true), fixed.texts, not grow.is_empty(), bool(sks.when), dead_push)
		kv.append_array(atk)
		if not abyss.is_empty() and int(abyss.get("attack_times", 0)) > 0:
			kv.append({"label": "普攻", "text": "攻击速度 +50%", "color": XUiSkin.TEXT})
		kv.append_array(p.extra.filter(func(e): return e.label == "普攻"))
		p.extra = p.extra.filter(func(e): return e.label != "普攻")
		var learnt := "".join(PackedStringArray(sks.rows.map(func(r): return str(r.text))))
		p.extra = p.extra.filter(func(e): return not learnt.contains("「%s」" % e.text))   # 只写了招名，上面「习得」已经有
		var said := "".join(PackedStringArray(p.extra.map(func(e): return str(e.text))))
		kv = kv.filter(func(r): return str(r.get("key", "")) != "sr" or not said.contains(str(r.text).get_slice("%", 0) + "%"))   # 原句已经写了这个几率
		if sks.when:   # 「生命低于 60% 时……」：技能里的实际数已经写成一行，说明里那句是旧数
			var rest: Array = p.extra.filter(func(e): return _rx("^(?:生命|魔法)值?(?:低于|高于|大于|小于|为?满)").search(str(e.text)) == null)
			for e in p.extra:
				if not rest.has(e):
					_note("when", str(e.text))
			p.extra = rest
		var over: Array = p.get("said_push", [])
		kv.append_array(push.filter(func(r): return not over.has(r)))
		kv.append_array(sks.rows)
		kv.append_array(fixed.rows)
		kv.append_array(XTianqiGearBookFx.card_rows(src))  # T960：启封装备配技能书特效规范行（西游档／关开关为空）
		var robe := ["常驻", "唤醒"]
		p.extra = p.extra.filter(func(e): return e.label == robe[0]) + p.extra.filter(func(e): return e.label == robe[1]) + p.extra.filter(func(e): return not e.label in robe)
		for e in p.extra:
			e["color"] = e.get("color", XUiSkin.TEXT)
			kv.append(e)
		if not abyss.is_empty():
			kv.append({"label": "附加", "text": "「%s」　%s" % [str(abyss.effect_name), str(abyss.effect_text)], "color": XUiSkin.TEXT})
		var big := XActor._num(src.get("meta", {}).get("SvPngFd", 0))
		if big > 1.0 and not p.extra.any(func(e): return str(e.text).contains("体型")):
			kv.append({"label": "附加", "text": "战斗中体型变为 %s 倍" % _n(big), "color": XUiSkin.TEXT})
		kv.append_array(rule_rows(src))
		kv.append_array(skill_pool_rows(obj, st, own))
		kv.append_array(grow)
		for g in p.growth:
			kv.append({"label": "成长", "text": g, "color": XUiSkin.UP})
		if not weak.is_empty():
			var wd := XTianqiWeakCard.of_item(obj, actor if actor is XActor else XTianqiWeakCard.wearer(obj))
			var w_gray := bool(wd.get("gray", false))
			for wi in weak.size():
				var w = weak[wi]
				var w_col := XTianqiWeakCard.GREY if w_gray else (XUiSkin.GOLD_LIGHT if wi == 0 else (XUiSkin.TEXT if wi == 1 else XUiSkin.TEXT_2))
				kv.append({"label": "专属", "text": str(w).trim_prefix(XTianqiWeakCard.HEAD), "color": w_col})
		elif p.owner != "":
			kv.append({"label": "专属", "text": p.owner, "color": XUiSkin.TEXT_2})
		if qiyin:
			kv.append_array(qiyin_rows(obj))
		suits = _tidy(qiyin_suit_rows(obj, actor) if qiyin else suit_rows(obj, actor, p.suits))
		for q in suits:
			q["group"] = GROUPS[4]
		for r in XTianqiAffixText.detail_rule_rows(obj):
			if str(r).contains("（"):
				detail.append(str(r).trim_prefix("· "))
		for r in XTianqiQiyinGear.detail_rule_rows(obj):
			detail.append(str(r).trim_prefix("· "))
	if mount and XTianqiBase.TUNE_T1023:  # T1023：坐骑教的招卡上也写名字（普通坐骑不走上面的 skill_rows）
		var taught := []
		for m in _rx("<Share(?:Learn)?Skill:(\\d+)>").search_all(note):
			_add_id(taught, int(m.get_string(1)))
		for t in obj.get("traits", []):
			if int(t.get("code", 0)) == 43:
				_add_id(taught, int(t.dataId))
		if not taught.is_empty():
			kv.append({"label": "习得", "text": "".join(PackedStringArray(taught.map(func(id): return "「%s」" % XDB.rec("Skills", id).name))), "color": XUiSkin.TEXT})
	kv = _tidy(kv)
	for q in kv + suits:
		if not q.has("state_target"):
			var inf := XTianqiStateTip.infer_text_target(str(q.get("text", "")), str(q.get("head", q.get("label", ""))))
			if inf != "":
				q["state_target"] = inf
		if q.has("spans"):
			continue
		q["text"] = group_nums(str(q.text))
	var d2 := []
	for x in desc:
		if _bare(x) != "" and not _bare(str(obj.get("name", ""))).contains(_bare(x)) and _rx("^(?:武器|防具)?(?:种类|类型)[：:]").search(str(x).strip_edges()) == null:
			d2.append(fix_typo(str(x).strip_edges()))
	var lv := int(obj.get("meta", {}).get("req_level", 0))
	return {"cells": cells, "nums": own, "rows": kv, "affix": affix_items, "suits": suits, "detail": detail, "desc": "\n".join(PackedStringArray(d2)), "sub": "%d 级" % lv if lv > 1 else ""}


## 四位以上的整数加千分位（技能名、「」里的不动）
static func group_nums(t: String) -> String:
	var out := ""
	var at := 0
	for m in _rx("(?<![\\d.,])\\d{4,}(?![\\d]*\\.\\d)(?!\\d)").search_all(t):
		if t.substr(0, m.get_start()).count("「") > t.substr(0, m.get_start()).count("」"):
			continue
		out += t.substr(at, m.get_start() - at) + XMenu._group(int(m.get_string()))
		at = m.get_end()
	return out + t.substr(at)


## 背景文字里的错字（只在启封卡面改，数据和西游档原文不动）。逐句登记，不按单字替换
const TYPO := {
	"潜藏自身得": "潜藏自身的", "所穿得": "所穿的", "就当人胆寒": "就令人胆寒", "之皮做制造": "之皮所制造", "隐蔽与空间": "隐蔽于空间", "以前年寒铁": "以千年寒铁",
	"吸取的巨龟的力量": "吸取了巨龟的力量", "法帽种栖居这": "法帽中栖居着", "刻写这神圣": "刻写着神圣", "若影若现": "若隐若现", "一愰": "一晃",
	"大地祭祀们": "大地祭司们", "白色祭祀们": "白色祭司们", "大祭祀们": "大祭司们",
	"军统手枪": "军用手枪", "自此成立自己的": "自此成为自己的", "大小可正常的太刀一般大小": "大小与正常的太刀一般", "一户的实力": "一护的实力",
	"枪神轻便": "枪身轻便", "对血液有这莫名": "对血液有着莫名", "似乎渴望这鲜血": "似乎渴望着鲜血",
	"带来不详": "带来不祥", "不详之力": "不祥之力", "不详的戒指": "不祥的戒指", "神奇符魔文": "神奇符文",
	"足矣摧毁": "足以摧毁", "足矣让人堕落": "足以让人堕落", "破碎一切打的拳套": "破碎一切的拳套", "有恶魔的颅骨制成": "由恶魔的颅骨制成",
	"及其浓郁": "极其浓郁", "是有毒蛇的身躯铸造而成": "是由毒蛇的身躯铸造而成", "每一刀斩除": "每一刀斩出", "装在着能够": "装载着能够",
	"可实际确是": "可实际却是", "镶嵌着会动龙眼": "镶嵌着会动的龙眼", "奥数之力": "奥术之力", "奥数波动": "奥术波动",
	"不别魔物侵害": "不被魔物侵害", "会收到财源滚滚": "会受到财源滚滚", "所求追之物": "所追求之物", "你对的你的信仰": "你对你的信仰",
	"腰带上有印有": "腰带上印有", "能感受到到福泽": "能感受到福泽", "能够在段时间": "能够在短时间", "闪动着无色光辉": "闪动着五色光辉",
	"稀世翡翠碎打造": "稀世翡翠打造", "身体变得轻易": "身体变得轻盈", "防身趋祟": "防身驱祟", "津津乐道的服手套": "津津乐道的手套",
	"中的一直毒蝎": "中的一只毒蝎", "带到手指上": "戴到手指上", "带上这个面具": "戴上这个面具", "戴在手上上么": "戴在手上么",
	"来自深渊而来的": "来自深渊的", "来自天外而来的": "来自天外的", "随身已然接受": "自身已然接受", "以双防蓄势": "以双抗蓄势",
}
static func fix_typo(t: String) -> String:
	for k in TYPO:
		if t.contains(k):
			t = t.replace(k, TYPO[k])
	t = _rx("^位圣贤").sub(t, "一位圣贤")
	return _rx("^种纯步兵武器").sub(t, "一种纯步兵武器")


## T952：技能伤害、持某武器时伤害、指定技能伤害在总账里是同一池，一件合计封顶（装备 12%）；分开写各自封到顶，加起来超了就补一句。false＝不补
static var SKILL_POOL_NOTE := true


static func skill_pool_rows(obj: Dictionary, st: Dictionary, own: Array) -> Array:
	if not SKILL_POOL_NOTE or not XTianqiLedger.split_caps_on():
		return []
	var cap := XTianqiLedger.split_cap_line(XTianqiLedger._base_gear_bucket(obj), "skill_pct")
	var top := {}
	for k in st:
		if _cap_field(str(k)) == "skill_pct":
			var g := str(k).get_slice(":", 0)
			top[g] = maxf(float(top.get(g, 0.0)), float(st[k]))
	var sum := 0.0
	for g in top:
		sum += float(top[g])
	if cap < 0.0 or top.size() < 2 or sum <= cap + 1e-6:
		return []
	var names := own.filter(func(it): return _cap_field(str(it.get("key", ""))) == "skill_pct").map(func(it): return str(it.name))
	if names.size() < 2:
		return []
	return [{"label": "附加", "text": "%s合计上限 +%s%%" % ["、".join(PackedStringArray(names)), _n(cap * 100.0)], "color": XUiSkin.TEXT}]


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
		q["group"] = str(r.get("group", GROUPS[2]))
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
	if not b.nums.is_empty():
		secs.append({"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "gear_own", "nums": b.nums, "cols": 2})
	if not b.rows.is_empty():
		secs.append({"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "gear_kv", "kv_rows": b.rows})
	if not b.affix.is_empty():
		secs.append({"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "gear_affix", "nums": b.affix, "cols": 1})
	if not b.suits.is_empty():
		secs.append({"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "gear_suit", "kv_rows": b.suits})
	if XUiSkin.on() and XTianqiQiyinEquip.is_qiyin(obj):
		var sub := _rx("（[^（）]*）").sub(str(d.get("subtitle", "")), "", true)   # 「神话（神话特效）」只留品质，不把部位和等级挤没
		d["subtitle"] = " · ".join(PackedStringArray((qiyin_head(obj) + [sub]).filter(func(x): return x != "")))
	d["sections"] = secs
	d["fold"] = true   # 放不下时牌底「详情 ▾」展开看全（背包、商店、仓库、打造；装备页和商人另有翻看办法，各自去掉）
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


## 换装比较（装备页）：把卡上的两列属性和「变化」合成一张表，中间是这件给的数，只因百分比带动的留空。没有变化时照旧两列
static func merge_compare(d: Dictionary, lines: Array, old_sec: Dictionary) -> Dictionary:
	var secs: Array = d.get("sections", [])
	var at := -1
	for i in secs.size():
		if str(secs[i].get("tag", "")) == "base":
			at = i
	var own := {}
	if at >= 0:
		for c in secs[at].cells:
			own[str(c[0])] = str(c[1])
	var delta := {}
	for l in lines:
		if l.has("param"):
			delta[PARAM[int(l.param)]] = int(l.delta)
	if delta.is_empty():
		return old_sec
	if at >= 0:
		secs.remove_at(at)
	var rows := []
	for nm in ["等级"] + PARAM:
		if own.has(nm) or delta.has(nm):
			rows.append([nm, own.get(nm, ""), delta.get(nm, 0)])
	return {"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "compare", "cmp": rows}


## 展开页（XSkinGearDetail）用的平铺行：[{label, text, color}]；基础属性是 {cells: 一两格}，数字项是 {nums}，段与段之间夹一条 {sep}
static func flat_rows(obj: Dictionary, actor = null) -> Array:
	var b := build(obj, actor)
	var cells := []
	for i in range(0, b.cells.size(), 2):
		cells.append({"cells": b.cells.slice(i, i + 2), "text": ""})
	var detail := []
	if not b.detail.is_empty():
		detail.append({"text": "完整规则", "color": XUiSkin.GOLD})
		for d in b.detail:
			detail.append({"text": str(d), "color": XUiSkin.TEXT_2})
	var out := []
	for part in [cells, [{"nums": b.nums, "cols": 2, "text": ""}] if not b.nums.is_empty() else [], b.rows,
			[{"nums": b.affix, "cols": 1, "text": ""}] if not b.affix.is_empty() else [], b.suits,
			Array(str(b.desc).split("\n", false)).map(func(l): return {"text": l, "color": XUiSkin.TEXT_3, "flavor": true}), detail]:
		if part.is_empty():
			continue
		if not out.is_empty():
			out.append({"sep": true, "text": ""})
		out.append_array(part)
	return out
