class_name XTianqiGearBookFx
extends RefCounted
## 【小A·T960·未经审查】启封 16 件装备配技能书（及关联角色招／替换普攻）的加段与再次释放（Kyo D546）。
## - 单源表同时供：实战（yepSeq 加段＋XTianqiAffixBattle 再次释放）、装备卡、掉落详情、技能面板、自动战斗估伤五处读取。
## - 仅在天启篇存档（XTianqi.active）且 ENABLED := true 时生效；西游档零变动。
## - 回退：ENABLED = false 并清缓存（XTianqiGeneralBooks.reload_table()＋XTianqiSkills.reload_table()）完整回退。
## - weapon:472 传承:乱披风 对应的 2260 狂风斧法全库无学习出口，暂不生效，仅在卡面／掉落详情隐藏空话。

static var ENABLED := true

const ENTRIES: Array = [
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
		"fx": "波动", "card": "「波动」　奥术波动再次释放 1 次",
		"panel": "「波动长袍」　施放后再次释放 1 次",
		"legacy_keys": ["奥术波动", "奥数波动"],
	},
	{
		"kind": "armor", "id": 491, "mode": "hits", "skills": [448], "n": 1, "crit_state": 39,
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
		"fx": "祸患", "card": "「祸患」　坍缩黑洞再次释放 1 次（该次伤害 +30%）",
		"panel": "「灾厄」　施放后再次释放 1 次（该次伤害 +30%）",
		"legacy_keys": ["坍缩黑洞"],
	},
]

## 玩家全库学不到对应招的件：不生效，只在卡面／掉落详情屏蔽旧空话
const UNLEARNABLE: Array = [
	{"kind": "weapon", "id": 472, "legacy_keys": ["狂风斧法", "乱披风斧法"]},
]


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


static func entry_for(kind: String, base_id: int) -> Dictionary:
	if not on():
		return {}
	for e in ENTRIES:
		if str(e.kind) == kind and int(e.id) == base_id:
			return e
	return {}


static func has_gear(kind: String, base_id: int) -> bool:
	if not on():
		return false
	return not entry_for(kind, base_id).is_empty()


static func is_legacy_line(obj: Dictionary, text: String) -> bool:
	if not on() or obj.is_empty() or text == "":
		return false
	var k := _obj_key(obj)
	for e in ENTRIES:
		if str(e.kind) == k[0] and int(e.id) == int(k[1]):
			return _matches_legacy(e.legacy_keys, text)
	for u in UNLEARNABLE:
		if str(u.kind) == k[0] and int(u.id) == int(k[1]):
			return _matches_legacy(u.legacy_keys, text)
	return false


## 实战·加段：在 XTianqiGeneralBooks.build／XTianqiSkills.build 编辑完 yepSeq 后追加标准条件段块，
## 同步更新 yepEffects，使 XActionSequence、XTianqiSkills.gear_if_off、XSmartAI.seq_hits、技能面板自动同数。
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
		var cond := "if user.has%s($data%s[%d])" % [
			"Armor" if str(e.kind) == "armor" else "Weapon",
			"Armors" if str(e.kind) == "armor" else "Weapons",
			int(e.id),
		]
		var dup := false
		for row in target:
			if row is Array and not row.is_empty() and str(row[0]).strip_edges() == cond:
				dup = true
				break
		if dup:
			continue
		target.append([cond, []])
		var crit_st := int(e.get("crit_state", 0))
		if crit_st > 0:
			target.append(["Add State %d" % crit_st, ["user"]])
		for _i in range(int(e.n)):
			target.append(["action effect", []])
			added_hits += 1
		if crit_st > 0:
			target.append(["Remove State %d" % crit_st, ["user"]])
		target.append(["end", []])
	if added_hits > 0 and r.has("yepEffects"):
		r.yepEffects = int(r.yepEffects) + added_hits


## 实战·再次释放：返回角色 u 穿戴的、命中本招的装备定向再次释放条目列表（483 波动长袍、1100 灾厄）
static func recasts_for(u, skill: Dictionary) -> Array:
	if not on() or not (u is XActor) or skill.is_empty():
		return []
	var sid := int(skill.get("id", 0))
	if sid <= 0:
		return []
	var out := []
	for e in ENTRIES:
		if str(e.mode) != "recast" or not (e.skills as Array).has(sid):
			continue
		if u.has_base_equip(str(e.kind), int(e.id)):
			out.append(e)
	return out


## 实战·再次释放公式倍率（1100 灾厄再放那次伤害 +30%）：只在本次再释放的浅拷贝技能记录上生效
static func recast_formula_mult(item: Dictionary) -> float:
	if not on():
		return 1.0
	return float(item.get("_tq_recast_mult", 1.0))


## 自动战斗估伤：定向再释放的期望总倍率（首放 1.0 + 每次必触发再释放的 dmg_mult；西游档／未穿戴恒 1.0）
static func ai_recast_mult(a, rec: Dictionary) -> float:
	if not on() or not (a is XActor) or rec.is_empty():
		return 1.0
	var sid := int(rec.get("id", 0))
	if sid <= 0:
		return 1.0
	var mult := 1.0
	for e in ENTRIES:
		if str(e.mode) != "recast" or not (e.skills as Array).has(sid):
			continue
		if a.has_base_equip(str(e.kind), int(e.id)):
			mult += float(e.n) * float(e.get("dmg_mult", 1.0))
	return mult


## 装备卡效果行（15 件生效件输出规范短句；472 学不到返回空）
static func card_rows(obj: Dictionary) -> Array:
	if not on() or obj.is_empty():
		return []
	var k := _obj_key(obj)
	var e := entry_for(k[0], int(k[1]))
	if e.is_empty():
		return []
	return [{"label": "附加", "text": str(e.card), "color": XUiSkin.TEXT}]


## 掉落详情（XMapTransferScene.fixed_traits 启封视图）：把 16 件的旧长句替换成与装备卡同一句（472 去除旧空话）
static func drop_detail_traits(item: Dictionary, traits: Array) -> Array:
	if not on() or item.is_empty():
		return traits
	var k := _obj_key(item)
	var e := entry_for(k[0], int(k[1]))
	var unlearn := false
	for u in UNLEARNABLE:
		if str(u.kind) == k[0] and int(u.id) == int(k[1]):
			unlearn = true
			break
	if e.is_empty() and not unlearn:
		return traits
	var out := []
	var inserted := false
	for t in traits:
		var s := str(t)
		if is_legacy_line(item, s):
			if not e.is_empty() and not inserted:
				out.append(str(e.card))
				inserted = true
			continue
		out.append(s)
	if not e.is_empty() and not inserted:
		out.push_front(str(e.card))
	return out


## 技能面板附加行：角色穿戴了带特殊效果（491 暴击率 +50%、483／1100 再次释放）的装备时显示，脱下就没有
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
		if actor.has_base_equip(str(e.kind), int(e.id)):
			out.append({"label": "附加", "text": str(e.panel), "color": XUiSkin.TEXT, "_kind": 2})
	return out
