class_name XTianqiGearBookFx
extends RefCounted
## 【小A·T960／T962·未经审查】启封装备配技能书（及关联角色招／替换普攻／套装件）的加段、再次释放、追放与挂状态（Kyo D546）。
## - 单源表同时供：实战（yepSeq 加段＋XTianqiAffixBattle 再次释放／追放／挂状态＋472 装备给技）、装备卡、掉落详情、技能面板、自动战斗估伤五处读取。
## - 仅在天启篇存档（XTianqi.active）且 ENABLED := true 时生效；西游档零变动。
## - 回退：ENABLED = false 即刻回退（_recs 与 XActor 技能缓存均纳入 ENABLED 位，无需手清缓存）。

static var ENABLED := true
## T1032：武器 426 碎骨巨棒的「碎骨」（普通攻击后几率追加一击并挂碎甲）。回退：BONE_CRUSH = false（卡面同时不写这一行）
static var BONE_CRUSH := true

const ENTRIES: Array = [
	# ---- T1032：普通攻击后的追加（mode＝follow；chance 触发几率，cast_skill_id 放哪一招，dmg_mult 倍率，then_state 追加那一击打中后挂的状态） ----
	{
		"kind": "weapon", "id": 426, "mode": "follow", "skills": [], "n": 1, "chance": 0.3,
		"cast_skill_id": 1, "dmg_mult": 0.25, "then_state": 12,
		"fx": "碎骨", "card": "「碎骨」　普通攻击后 30% 追加一击（物攻 ×25%），命中时附加「碎甲」（物理抗性 −10%，3 回合；按目标地系抗性判定，对首领为 2 回合）",
		"legacy_keys": ["特效:碎骨", "特效：碎骨"],
	},
	# ---- T960 第一批（15 件生效装备） ----
	{
		"kind": "armor", "id": 480, "mode": "hits", "skills": [117, 453], "n": 1,
		"fx": "游侠箭术", "card": "「游侠箭术」　钉刺射击、后跳射击 +1 段",
		"legacy_keys": ["钉刺射击", "后跳射击"],
	},
	{
		"kind": "armor", "id": 241, "mode": "hits", "skills": [275], "n": 2,
		"fx": "火焰炼成阵", "card": "「火焰炼成阵」　炎柱术 +2 段",
		"legacy_keys": ["炎柱术"],
	},
	{
		"kind": "armor", "id": 483, "mode": "recast", "skills": [282, 288, 8087], "n": 1, "dmg_mult": 1.0,
		"fx": "波动", "card": "「波动」　奥术波动再施放 1 次",
		"panel": "「波动长袍」　施放后再施放 1 次",
		"legacy_keys": ["奥术波动", "奥数波动"],
	},
	{
		"kind": "armor", "id": 491, "mode": "hits", "skills": [448], "n": 1, "crit_state": 39, "temp_crit": 0.5,
		"fx": "影杀", "card": "「影杀」　影杀 +1 段（追加段暴击率 +50%）",
		"panel": "「影子兜帽」　追加 1 段暴击率 +50%",
		"legacy_keys": ["影杀"],
	},
	{
		"kind": "armor", "id": 484, "mode": "hits", "skills": [282, 288, 8087], "n": 4,
		"fx": "波纹", "card": "「波纹」　奥术波动 +4 段",
		"legacy_keys": ["奥术波动", "奥数波动"],
	},
	{
		"kind": "armor", "id": 574, "mode": "hits", "skills": [452], "n": 1,
		"fx": "连踢", "card": "「连踢」　碎骨腿 +1 段",
		"legacy_keys": ["碎骨腿"],
	},
	{
		"kind": "armor", "id": 1008, "mode": "hits", "skills": [787, 788], "n": 1,
		"fx": "疾风", "card": "「疾风」　肆虐之风 +1 段",
		"legacy_keys": ["肆虐之风"],
	},
	{
		"kind": "armor", "id": 1033, "mode": "hits", "skills": [784, 1004], "n": 2,
		"fx": "炽烈之魂", "card": "「炽烈之魂」　炽烈火柱 +2 段",
		"legacy_keys": ["炽烈火柱"],
	},
	{
		"kind": "armor", "id": 1086, "mode": "hits", "skills": [871], "n": 1,
		"fx": "重力操控", "card": "「重力操控」　重力投杀 +1 段（需配引力法杖）",
		"legacy_keys": ["重力投杀"],
	},
	{
		"kind": "armor", "id": 1566, "mode": "hits", "skills": [949], "n": 1,
		"fx": "霜魂", "card": "「霜魂」　星辰碎冰 +1 段",
		"legacy_keys": ["星辰碎冰"],
	},
	{
		"kind": "armor", "id": 1574, "mode": "hits", "skills": [957], "n": 4,
		"fx": "破军", "card": "「破军」　破军枪法 +4 段",
		"legacy_keys": ["破军枪法"],
	},
	{
		"kind": "armor", "id": 3664, "mode": "hits", "skills": [282, 288, 8087], "n": 2,
		"fx": "波动解析", "card": "「波动解析」　奥术波动 +2 段",
		"legacy_keys": ["波动解析", "额外攻击2次", "额外攻击 2 次"],
	},
	{
		"kind": "weapon", "id": 673, "mode": "hits", "skills": [449, 1108, 321], "n": 2,
		"fx": "冲阵", "card": "「冲阵」　冲锋、流沙冲锋、狂怒冲锋 +2 段",
		"legacy_keys": ["冲锋"],
	},
	{
		"kind": "weapon", "id": 1024, "mode": "hits", "skills": [1108, 321, 794, 944], "n": 2,
		"fx": "骑士冲阵", "card": "「骑士冲阵」　流沙冲锋、狂怒冲锋、无畏冲锋、天界冲锋 +2 段",
		"legacy_keys": ["冲锋"],
	},
	{
		"kind": "weapon", "id": 1100, "mode": "recast", "skills": [939], "n": 1, "dmg_mult": 1.3,
		"fx": "祸患", "card": "「祸患」　坍缩黑洞再施放 1 次（此次伤害 +30%）",
		"panel": "「灾厄」　施放后再施放 1 次（此次伤害 +30%）",
		"legacy_keys": ["坍缩黑洞"],
	},
	# ---- T962 第二批：A 类单件装备（7 件） ----
	{
		"kind": "armor", "id": 488, "mode": "recast", "skills": [463], "n": 1, "dmg_mult": 1.0,
		"cast_skill_id": 452,
		"fx": "格斗连技", "card": "「格斗连技」　「升龙拳」后追加施放 1 次「碎骨腿」",
		"panel": "「格斗天王」　施放后追加施放 1 次「碎骨腿」",
		"legacy_keys": ["升龙拳"],
	},
	{
		"kind": "armor", "id": 506, "mode": "apply_state", "skills": [459], "state_id": 43,
		"fx": "猛烈震荡", "card": "「猛烈震荡」　「猛击」后对敌方全体施加「猛击之伤」（回合末伤害：自身物攻 ×7 − 目标物抗 ×2 ＋ 目标 15% 最大生命；对首领生命部分每回合上限 5%）",
		"panel": "「猛烈之裤」　施放后对敌方全体施加「猛击之伤」（回合末伤害：自身物攻 ×7 − 目标物抗 ×2 ＋ 目标 15% 最大生命；对首领生命部分每回合上限 5%）",
		"legacy_keys": ["猛击"],
	},
	{
		"kind": "weapon", "id": 196, "mode": "recast", "skills": [122], "n": 1, "dmg_mult": 1.0,
		"cast_skill_id": 150,
		"fx": "锋芒毕露", "card": "「锋芒毕露」　「一闪」后对敌方全体施放「锋芒」（物攻 ×1，另附回合末 3% 最大生命伤害）",
		"panel": "「锋芒」　施放后对敌方全体施放「锋芒」（物攻 ×1，另附回合末 3% 最大生命伤害）",
		"legacy_keys": ["一闪"],
	},
	{
		"kind": "armor", "id": 942, "mode": "hits", "skills": [791, 869], "n": 1,
		"fx": "斩击", "card": "「斩击」　斩杀 +1 段",
		"legacy_keys": ["斩杀"],
	},
	{
		"kind": "armor", "id": 1002, "mode": "hits", "skills": [789, 1871], "n": 1,
		"fx": "怪物猎人", "card": "「怪物猎人」　精准射杀 +1 段",
		"legacy_keys": ["精准射杀"],
	},
	{
		"kind": "armor", "id": 1003, "mode": "hits", "skills": [789, 1871], "n": 1,
		"fx": "瞄准", "card": "「瞄准」　精准射杀 +1 段",
		"legacy_keys": ["精准射杀"],
	},
	{
		"kind": "armor", "id": 1052, "mode": "hits", "skills": [787, 788], "n": 1, "temp_state": 85, "temp_mult": 1.05,
		"fx": "风动", "card": "「风动」　肆虐之风 +1 段（追加段魔法攻击 +5%）",
		"panel": "「风动法帽」　追加 1 段魔法攻击 +5%",
		"legacy_keys": ["肆虐之风"],
	},
	# ---- T962 第二批：A 类套装装备（8 套 17 件，套装件数照原版） ----
	{
		"kind": "armor", "id": 932, "set_ids": [932, 933], "mode": "recast", "skills": [785], "n": 1, "dmg_mult": 1.3,
		"fx": "冰雪丝绸（2 件）", "card": "「冰雪丝绸（2 件）」　冻结术再施放 1 次（此次伤害 +30%）",
		"panel": "「冰雪丝绸（2 件）」　施放后再施放 1 次（此次伤害 +30%）",
		"legacy_keys": ["冻结术"],
	},
	{
		"kind": "armor", "id": 943, "set_ids": [943, 944], "mode": "hits", "skills": [786], "n": 1,
		"fx": "淤泥智者（2 件）", "card": "「淤泥智者（2 件）」　土崩术 +1 段",
		"legacy_keys": ["土崩术"],
	},
	{
		"kind": "armor", "id": 1564, "set_ids": [1564, 1565], "mode": "recast", "skills": [948], "n": 1, "dmg_mult": 1.3,
		"fx": "爆炎术士（2 件）", "card": "「爆炎术士（2 件）」　炎爆术再施放 1 次（此次伤害 +30%）",
		"panel": "「爆炎术士（2 件）」　施放后再施放 1 次（此次伤害 +30%）",
		"legacy_keys": ["炎爆术"],
	},
	{
		"kind": "armor", "id": 1568, "set_ids": [1568, 1569, 1570], "mode": "recast", "skills": [956], "n": 1, "dmg_mult": 1.0,
		"fx": "血月（3 件）", "card": "「血月（3 件）」　汲血斩再施放 1 次",
		"panel": "「血月（3 件）」　施放后再施放 1 次",
		"legacy_keys": ["汲血斩"],
	},
	{
		"kind": "armor", "id": 1576, "set_ids": [1576, 1577], "mode": "recast", "skills": [950], "n": 1, "dmg_mult": 1.0,
		"crit_hp_below": 0.3,
		"fx": "大地祭祀（2 件）", "card": "「大地祭祀（2 件）」　地震术再施放 1 次（目标生命低于 30% 必暴）",
		"panel": "「大地祭祀（2 件）」　施放后再施放 1 次（目标生命低于 30% 必暴）",
		"legacy_keys": ["地震术"],
	},
	{
		"kind": "armor", "id": 1595, "set_ids": [1595, 1596], "mode": "recast", "skills": [954], "n": 1, "dmg_mult": 1.0,
		"fx": "英勇（2 件）", "card": "「英勇（2 件）」　断头台再施放 1 次",
		"panel": "「英勇（2 件）」　施放后再施放 1 次",
		"legacy_keys": ["断头台"],
	},
	{
		"kind": "armor", "id": 1597, "set_ids": [1597, 1598], "mode": "recast", "skills": [951], "n": 1, "dmg_mult": 0.5,
		"scope_override": 4, "random_count": 2,
		"fx": "自然先知（2 件）", "card": "「自然先知（2 件）」　风魔炮再施放 1 次（50% 伤害随机 2 次）",
		"panel": "「自然先知（2 件）」　施放后以 50% 伤害随机再施放 2 次",
		"legacy_keys": ["风魔炮"],
	},
	{
		"kind": "armor", "id": 1602, "set_ids": [1602, 1603], "mode": "recast", "skills": [947], "n": 1, "dmg_mult": 1.0,
		"fx": "秘典（2 件）", "card": "「秘典（2 件）」　奥术冲击再施放 1 次",
		"panel": "「秘典（2 件）」　施放后再施放 1 次",
		"legacy_keys": ["奥术冲击"],
	},
	# ---- T962 第 6 条：472 传承:乱披风（装备给技能 2260 狂风斧法 + 必再放 1 次 + 30% 二放） ----
	{
		"kind": "weapon", "id": 472, "mode": "recast", "skills": [2260], "n": 1, "dmg_mult": 1.0,
		"grant_skill": 2260, "extra_chance": 0.3,
		"fx": "乱披风斧法", "card": "「乱披风斧法」　装备可用「狂风斧法」（全体物攻 ×2，35 TP，冷却 3 回合）；施放后必再施放 1 次，30% 概率再施放第 2 次",
		"panel": "「传承:乱披风」　施放后必再施放 1 次，30% 概率再施放第 2 次",
		"legacy_keys": ["狂风斧法", "乱披风斧法"],
	},
]

## 酒剑仙 5099 身醉心不醉 + 5105 剑道魁首：搏命 I~V 后追放 1 次半伤巨剑术（学 5105 改为全体）
const BOMING_SKILLS: Array = [3913, 3926, 3927, 3928, 3929]
const JIUJIAN_FOLLOW_PASSIVE := 5099
const JIUJIAN_AOE_PASSIVE := 5105
const JIUJIAN_GIANT_SWORD := 1200

## 学会某个被动后给书版招式补的加段（T962 返修 P2-4）：小青专属 6132 写着「圣灵剑法多一段」，她自带的 6140 有这一段，
## 书 1910 教的 6126 整理时把条件清掉了；两招能同时会（书没有角色限制），所以书版也补上原来那一段
const PASSIVE_HITS: Array = [
	{"need_skill": 6132, "skills": [6126], "n": 1},
]

const UNLEARNABLE: Array = []


static func on(s = null) -> bool:
	if not ENABLED:
		return false
	if s == null:
		s = XState.current
	return XTianqi.active(s) and (XTianqi.RELEASE_OPEN or not ReleaseEntry.is_release())


static func _matches_legacy(keys: Array, text: String) -> bool:
	for kw in keys:
		if text.find(str(kw)) != -1:
			return true
	return false


static func _obj_key(obj: Dictionary) -> Array:
	if obj.is_empty():
		return ["", 0]
	var kind := "weapon" if XHelpCard.kind_of(obj) == "weapon" else "armor"
	var base := int(obj.get("base", obj.get("id", 0)))
	return [kind, base]


static func _entry_matches_id(e: Dictionary, kind: String, base_id: int) -> bool:
	if str(e.kind) != kind:
		return false
	if int(e.id) == base_id:
		return true
	var sids: Array = e.get("set_ids", [])
	return not sids.is_empty() and sids.has(base_id)


static func entry_for(kind: String, base_id: int) -> Dictionary:
	if not on():
		return {}
	for e in ENTRIES:
		if _entry_matches_id(e, kind, base_id) and _live(e):
			return e
	return {}


static func _live(e: Dictionary) -> bool:
	return str(e.mode) != "follow" or BONE_CRUSH


static func has_gear(kind: String, base_id: int) -> bool:
	if not on():
		return false
	return not entry_for(kind, base_id).is_empty()


## 角色 u 是否满足条目穿戴要求（单件查 id，套装查 set_ids 全齐）
static func has_equipped(u, e: Dictionary) -> bool:
	if not (u is XActor) or e.is_empty():
		return false
	var kind := str(e.kind)
	var sids: Array = e.get("set_ids", [])
	if sids.is_empty():
		return u.has_base_equip(kind, int(e.id))
	for sid in sids:
		if not u.has_base_equip(kind, int(sid)):
			return false
	return true


## 装备临时给予的主动技能（不写入存档 skill_ids，穿上可用、脱下没有；如 weapon:472 → 2260 狂风斧法）
static func equip_granted_skills(a) -> Array[int]:
	var out: Array[int] = []
	if not on() or not (a is XActor):
		return out
	for e in ENTRIES:
		var gs := int(e.get("grant_skill", 0))
		if gs > 0 and has_equipped(a, e) and not out.has(gs):
			out.append(gs)
	return out


static func is_legacy_line(obj: Dictionary, text: String) -> bool:
	if not on() or obj.is_empty() or text == "":
		return false
	var k := _obj_key(obj)
	for e in ENTRIES:
		if _entry_matches_id(e, str(k[0]), int(k[1])) and _live(e):
			return _matches_legacy(e.legacy_keys, text)
	for u in UNLEARNABLE:
		if str(u.kind) == k[0] and int(u.id) == int(k[1]):
			return _matches_legacy(u.legacy_keys, text)
	return false


## 实战·加段：在 XTianqiGeneralBooks.build／XTianqiSkills.build 编辑完 yepSeq 后追加标准条件段块，
## 同步更新 yepEffects，使 XActionSequence、XTianqiSkills.gear_if_off、XSmartAI.seq_hits、技能面板自动同数。
## 支持单件（id）与套装（set_ids 嵌套 if）。
static func patch_skill_seq(id: int, r: Dictionary) -> void:
	if not on() or r.is_empty():
		return
	var seq = r.get("yepSeq")
	if not seq is Dictionary:
		return
	var target = seq.get("target")
	if not target is Array:
		return
	var added_hits := 0
	for e in ENTRIES:
		if str(e.mode) != "hits" or not (e.skills as Array).has(id):
			continue
		var sids: Array = e.get("set_ids", [])
		var ids: Array = sids if not sids.is_empty() else [int(e.id)]
		var fn := "Armor" if str(e.kind) == "armor" else "Weapon"
		var tbl := "Armors" if str(e.kind) == "armor" else "Weapons"
		var first_cond := "if user.has%s($data%s[%d])" % [fn, tbl, int(ids[0])]
		var dup := false
		for row in target:
			if row is Array and not row.is_empty() and str(row[0]).strip_edges() == first_cond:
				dup = true
				break
		if dup:
			continue
		for gid in ids:
			target.append(["if user.has%s($data%s[%d])" % [fn, tbl, int(gid)], []])
		var temp_st := int(e.get("temp_state", e.get("crit_state", 0)))
		if temp_st > 0:
			target.append(["Add State %d" % temp_st, ["user"]])
		for _i in range(int(e.n)):
			target.append(["action effect", []])
			added_hits += 1
		if temp_st > 0:
			target.append(["Remove State %d" % temp_st, ["user"]])
		for _gid in ids:
			target.append(["end", []])
	for ph in PASSIVE_HITS:
		if not (ph.skills as Array).has(id):
			continue
		target.append(["if user._skills.includes(%d)" % int(ph.need_skill), []])
		for _i in range(int(ph.n)):
			target.append(["action effect", []])
			added_hits += 1
		target.append(["end", []])
	if added_hits > 0 and r.has("yepEffects"):
		r.yepEffects = int(r.yepEffects) + added_hits


## 实战·再次释放／追放／挂状态：返回角色 u 命中的定向条目列表（含酒剑仙 5099/5105 搏命联动）
static func recasts_for(u, skill: Dictionary) -> Array:
	if not on() or not (u is XActor) or skill.is_empty():
		return []
	var sid := int(skill.get("id", 0))
	if sid <= 0:
		return []
	var out := []
	for e in ENTRIES:
		var m := str(e.mode)
		if m == "follow":
			if not _live(e) or not u.is_attack(skill) or not int(skill.get("scope", 0)) in [1, 2, 3, 4, 5, 6]:  # 普攻换成给自己、队友放的招不触发
				continue
		elif (m != "recast" and m != "apply_state") or not (e.skills as Array).has(sid):
			continue
		if has_equipped(u, e):
			out.append(e)
	# D 类真漏补回：酒剑仙 5099 身醉心不醉（搏命后追加半伤巨剑术）+ 5105 剑道魁首（该次巨剑术改为打全体）
	if BOMING_SKILLS.has(sid) and u.skill_ids.has(JIUJIAN_FOLLOW_PASSIVE):
		var j := {
			"mode": "recast", "n": 1, "dmg_mult": 0.5,
			"cast_skill_id": JIUJIAN_GIANT_SWORD, "no_follow": true,
		}
		if u.skill_ids.has(JIUJIAN_AOE_PASSIVE):
			j["scope_override"] = 2
		out.append(j)
	return out


## 实战·再次释放公式倍率（灾厄／冰雪丝绸／爆炎术士／自然先知／搏命半伤巨剑术）：只在本次再释放的浅拷贝技能记录上生效
static func recast_formula_mult(item: Dictionary) -> float:
	if not on():
		return 1.0
	return float(item.get("_tq_recast_mult", 1.0))


## 实战·再次释放条件必暴（大地祭祀 2 件地震术再释放：目标生命低于 30% 必暴）
static func recast_cri(skill: Dictionary, target, cri: float) -> float:
	if not on() or skill.is_empty() or target == null:
		return cri
	var thr := float(skill.get("_tq_recast_crit_hp_below", 0.0))
	if thr > 0.0 and float(target.hp_rate()) < thr:
		return 1.0
	return cri


## 再次释放／追放实际放出去的那条技能记录（实战和自动战斗估伤共用）：追放别的招取那一招；改了倍率、必暴线、范围、不连招或本来会回 TP 的给浅拷贝
static func recast_skill(rf: Dictionary, cast_skill: Dictionary) -> Dictionary:
	var base: Dictionary = XDB.rec("Skills", int(rf.cast_skill_id)) if int(rf.get("cast_skill_id", 0)) > 0 else cast_skill
	var mult := float(rf.get("dmg_mult", 1.0))
	var crit_hp := float(rf.get("crit_hp_below", 0.0))
	var scope := int(rf.get("scope_override", 0))
	var no_follow := bool(rf.get("no_follow", false))
	if base.is_empty() or (is_equal_approx(mult, 1.0) and crit_hp <= 0.0 and scope <= 0 and not no_follow and int(base.get("tpGain", 0)) == 0):
		return base
	var out := base.duplicate()
	out["tpGain"] = 0  # T1032：追加、再施放那一下不额外回 TP
	if not is_equal_approx(mult, 1.0):
		out["_tq_recast_mult"] = mult
	if crit_hp > 0.0:
		out["_tq_recast_crit_hp_below"] = crit_hp
	if scope > 0:
		out["scope"] = scope
	if no_follow:
		out["_tq_no_follow"] = true
	return out


## 自动战斗估伤（T962 返修 P2-1）：放一次 rec 时这批特效会多出什么。空＝没有（西游档／未穿戴恒空）。
## subs：每条再次释放／追放 {rec 实际那一招, times 期望次数, same 是否原招原目标重放, crit_hp 必暴血线}；states：直接挂给全体的状态；
## temps：带临时增幅的加段 {n 段数, mult 伤害倍数, crit 加暴击率}。每项落到谁身上、打多少由 XSmartAI.gear_add 逐目标算
static func ai_plan(a, rec: Dictionary) -> Dictionary:
	if not on() or not (a is XActor) or rec.is_empty():
		return {}
	var subs := []
	var states := []
	var temps := []
	for rf in recasts_for(a, rec):
		if str(rf.mode) == "apply_state":
			states.append(int(rf.state_id))
			continue
		var sub := recast_skill(rf, rec)
		if not sub.is_empty():
			subs.append({"rec": sub, "times": (maxi(1, int(rf.get("n", 1))) + float(rf.get("extra_chance", 0.0))) * float(rf.get("chance", 1.0)),
				"same": int(rf.get("cast_skill_id", 0)) <= 0 and int(rf.get("scope_override", 0)) <= 0, "crit_hp": float(rf.get("crit_hp_below", 0.0))})
	var sid := int(rec.get("id", 0))
	for e in ENTRIES:
		if (e.has("temp_mult") or e.has("temp_crit")) and (e.skills as Array).has(sid) and has_equipped(a, e):
			temps.append({"n": int(e.n), "mult": float(e.get("temp_mult", 1.0)), "crit": float(e.get("temp_crit", 0.0))})
	return {} if subs.is_empty() and states.is_empty() and temps.is_empty() else {"subs": subs, "states": states, "temps": temps}


## 装备卡效果行（单件生效装备输出规范短句；8 套套装改由 suit_card_rows 放进套装段与 2B 模板分列，避免重样）
static func card_rows(obj: Dictionary) -> Array:
	if not on() or obj.is_empty():
		return []
	var k := _obj_key(obj)
	var e := entry_for(str(k[0]), int(k[1]))
	if e.is_empty() or not (e.get("set_ids", []) as Array).is_empty():
		return []
	return [{"label": "附加", "text": str(e.card), "color": XUiSkin.TEXT}]


## 装备卡套装段附加行（8 套套装：2B 模板行与补回套装特效分两行不同标签写清，不混为同一条；穿齐亮／缺件压暗同步）
static func suit_card_rows(obj: Dictionary, actor, have: int) -> Array:
	if not on() or obj.is_empty():
		return []
	var k := _obj_key(obj)
	var e := entry_for(str(k[0]), int(k[1]))
	var sids: Array = e.get("set_ids", []) if not e.is_empty() else []
	if sids.is_empty():
		return []
	var need := sids.size()
	return [{"label": "另附", "text": str(e.card), "color": XUiSkin.TEXT, "need": need, "dim": actor is XActor and need > have}]


## 掉落详情（XMapTransferScene.fixed_traits 启封视图）：把旧长句替换成与装备卡同一句；8 套套装同时写出 2B 模板行与补回特效行
static func drop_detail_traits(item: Dictionary, traits: Array) -> Array:
	if not on() or item.is_empty():
		return traits
	var k := _obj_key(item)
	var e := entry_for(str(k[0]), int(k[1]))
	var unlearn := false
	for u in UNLEARNABLE:
		if str(u.kind) == k[0] and int(u.id) == int(k[1]):
			unlearn = true
			break
	if e.is_empty() and not unlearn:
		return traits
	var suit_tpl_lines: Array[String] = []
	if not e.is_empty() and not (e.get("set_ids", []) as Array).is_empty() and XTianqiSuits.TEMPLATE:
		suit_tpl_lines = XTianqiGearCard.template_suit_lines(item)
	var out := []
	var inserted := false
	for t in traits:
		var s := str(t)
		if is_legacy_line(item, s):
			if not e.is_empty() and not inserted:
				for tl in suit_tpl_lines:
					if not out.has(tl):
						out.append(tl)
				out.append(str(e.card))
				inserted = true
			continue
		out.append(s)
	if not e.is_empty() and not inserted:
		out.push_front(str(e.card))
		for i in range(suit_tpl_lines.size() - 1, -1, -1):
			if not out.has(suit_tpl_lines[i]):
				out.push_front(suit_tpl_lines[i])
	return out


## 技能面板附加行：角色穿戴了带特殊效果（加暴／加魔攻／再释放／追放／挂状态／套装件齐）的装备，或酒剑仙搏命联动时显示，脱下就没有
static func skill_panel_rows(obj: Dictionary, actor) -> Array:
	if not on() or not (actor is XActor) or obj.is_empty():
		return []
	var sid := int(obj.get("id", 0))
	if sid <= 0:
		return []
	var out := []
	for e in ENTRIES:
		if not e.has("panel") or not (e.skills as Array).has(sid):
			continue
		if has_equipped(actor, e):
			out.append({"label": "附加", "text": str(e.panel), "color": XUiSkin.TEXT, "_kind": 2})
	if BOMING_SKILLS.has(sid) and actor.skill_ids.has(JIUJIAN_FOLLOW_PASSIVE):
		var txt := "「身醉心不醉／剑道魁首」　施放后追加 1 次「巨剑术」（全体，50% 伤害）" if actor.skill_ids.has(JIUJIAN_AOE_PASSIVE) else "「身醉心不醉」　施放后追加 1 次「巨剑术」（50% 伤害）"
		out.append({"label": "附加", "text": txt, "color": XUiSkin.TEXT, "_kind": 2})
	return out
