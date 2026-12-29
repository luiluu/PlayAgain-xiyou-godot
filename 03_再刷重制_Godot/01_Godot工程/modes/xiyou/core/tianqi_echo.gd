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
