class_name XTianqiEcho
extends RefCounted
## 战技回响、魔法回响（T978，D558／D563，方案 A、B 表）。只在启封档有意义。
## 物理技能掷战技回响，魔法技能掷魔法回响：一次出手把对口来源的几率相加、只掷一次，掷中整招全额再放一遍，不再引出回响和再动（XTianqiAffixBattle.end_action）。
## 来源两类：词条 recast（变体 zhan／mo，同一抽取位二选一）；改写稿 note_add 写的 AgainUse（XTianqiSkills.again_sources，All 两种都算、Zj 战技、Mf 魔法）。
## 点名某一招加段、再放的（装备、震印、弓与冠、秘籍）不走这里。

const NAMES := {"zhan": "战技回响", "mo": "魔法回响"}


static func name_of(kind: String) -> String:
	return str(NAMES.get(kind, ""))


## 改写表里这几类只给效果，伤害栏是原版留下的空壳，不回响
const NO_HIT_KINDS := ["控制", "治疗", "单体治疗", "全体治疗", "辅助", "复活", "复活全体"]


## 这一招归哪种："zhan"／"mo"；治疗、控制、辅助、打自己人的、自己不打伤害的（公式是 0，伤害由公共事件或模块另放）不回响，返回 ""。
## 先认统一的伤害归类（XTianqiResist.type_of，元素不决定物法）；混合和真实伤害的，看改写系数里物攻、魔攻哪项高，一样高再看命中类型、技能类型
static func kind_of(skill: Dictionary) -> String:
	if not int(skill.get("damage", {}).get("type", 0)) in [1, 5] or int(skill.get("scope", 1)) >= 7:
		return ""
	var sp: Dictionary = XTianqiSkills.spec(int(skill.get("id", 0)))
	if str(sp.get("kind", "")) in NO_HIT_KINDS or not sp.has("damage") and str(skill.damage.get("formula", "")).strip_edges() in ["", "0"]:
		return ""
	match XTianqiResist.type_of(skill, XState.current):
		"physical":
			return "zhan"
		"magical":
			return "mo"
	var row = sp.get("damage", {})
	var st: Dictionary = row.get("stats", {}) if row is Dictionary else {}
	var gap := float(st.get("atk", 0.0)) - float(st.get("mat", 0.0))
	if gap != 0.0:
		return "zhan" if gap > 0.0 else "mo"
	if int(skill.get("hitType", 0)) in [1, 2]:
		return "zhan" if int(skill.hitType) == 1 else "mo"
	return "mo" if int(skill.get("stypeId", 0)) == 2 else "zhan"


## 这个人这种回响的几率合计（百分数）：结算、状态页同一个数
static func chance(a, kind: String) -> float:
	if kind == "":
		return 0.0
	return XTianqiAffixBattle.affix_pct(a, "recast:" + kind) + float(XTianqiSkills.again_use(a, {"stypeId": 1 if kind == "zhan" else 2}))


## 说明卡（T979）：没改写过的招，原版备注里的通用回响几率启封不算（again_sources 只认改写表），那半句不写；整行只剩抬头就去掉
static func real_rows(skill: Dictionary, rows: Array) -> Array:
	var id := int(skill.get("id", 0))
	if not XTianqi.active(XState.current) or not skill.has("stypeId") or XTianqiSkills.spec(id).has("desc") and id != RAVEN_SEA:
		return rows
	if _claim == null:
		_claim = RegEx.create_from_string("[，,；]?(?:战技回响、魔法回响各|战技回响|魔法回响)\\s*[+＋]\\s*[\\d.]+\\s*%(?:（追加一次命中[^）]*）)?")
	var out := []
	for r in rows:
		if id == LIANJI:
			var l: Array = (r as Array).duplicate()
			l[0] = _lianji.sub(str(r[0]), XTianqiAttackLine.LIANJI_DESC)
			out.append(l)
			continue
		var t := XStatText.show(str(r[0]))
		if not t.contains("回响") or id == RAVEN_SEA and not t.contains("追加一次命中"):
			out.append(r)
			continue
		var cut := _lead.sub(_claim.sub(_act.sub(t, "再动 $1", true), "", true), "$1", true)
		if cut == t:
			out.append(r)
		elif RegEx.create_from_string("(?:效果|特效|特质|天赋)?[：:]\\s*$").search(cut) == null:
			var n: Array = (r as Array).duplicate()
			n[0] = cut
			out.append(n)
	return out


const LIANJI := 10396      # 道法·连击：境界不同给的不同，原版那行只写 +1
static var _lianji := RegEx.create_from_string("(?:普通)?攻击次数\\s*[+＋]\\s*1")
const RAVEN_SEA := 10137   # 魂海刻度：改写成 +5%，原版那行 +15% 还留在备注里
static var _claim: RegEx
static var _act := RegEx.create_from_string("再动、战技回响、魔法回响各\\s*([+＋]\\s*[\\d.]+\\s*%)")
static var _lead := RegEx.create_from_string("([：:(（])[，,；]")   # 去掉的是第一项时，留下的逗号
