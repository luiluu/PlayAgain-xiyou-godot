class_name XTianqiOrbSets
extends RefCounted
## 【小A·T764·天启篇·未经审查】宝珠十套共鸣小功能（D336 Kyo 12-09 定稿《宝珠十套共鸣_v0.3.md》、D335、D334）：
## - 只对天启篇存档生效（XTianqi.active），西游档零改动；独立回退开关 ENABLED = false 退回 T674 停用状态。
## - 每人同时最多生效 1 套共鸣；多套同时满足时按「件数多优先（3件 > 2件）→ 阶位高优先（5阶 > … > 1阶）→ 图谱顺序靠前优先（0..9）」取 1 套。
## - 水（沧澜 16）、风（啸风 17）两族不入套；旧共鸣终伤保持由 T674 停用（不新开乘区）。
## - 十套全部使用全整数 2/3 件 × 1～5 阶表：
##   0 焚雷（火/雷附另一系伤害，单独结算扣血，登记进 damage_ledger.derived）
##   1 秘锋（物理/奥术无视物防和魔防，计入 XTianqiLedger.def_ignore_summary 总上限 40%/45%）
##   2 寒渊（寒冰伤害或受击降目标物攻/魔攻/敏捷，2 回合刷新不叠，首领减半，持续伤害不触发受击）
##   3 坤岳（开战及之后每 2 回合开始获最大生命 X% 护盾，不叠加取较高值）
##   4 春生（使用自然或治疗技能时为生命比例最低队友回已损生命 X%，每回合最多 1 次，不溢出）
##   5 剑魄（受敌攻击后下次物理攻击暴击率与暴击伤害各 +X%，爆伤进④池 criticalAdd，连续挨打不叠，持续伤害不触发）
##   6 影猎（攻击本回合未出手敌人附带黑暗伤害，单独结算扣血，登记进 damage_ledger.derived）
##   7 雷鸣（造成雷电伤害或暴击时震慑敌方全体降命中，2 回合刷新不叠，首领减半）
##   8 曜岳（造成物理/大地/神圣伤害时自身物防/魔防/异常抗性 +X%，2 回合刷新不叠）
##   9 夜行（每次行动后自身物理/魔法闪避各 +X%，持续至下次行动前；被控制跳过行动时不刷新）

## 独立回退开关：false＝关闭天启篇十套共鸣小功能（退回 T674 停用状态），专项 xiyou_tianqi_t764_orb_sets 验证过回退支。
static var ENABLED := true

const META_KEY := "xorb_sets"
const DEATH_STATE := 1

## 十套定义（顺序与 CodexOrbs.json sets 0..9 一一对应，全整数表；显示名从 XOrbs.config().sets 读）
const SETS := [
	{
		"index": 0, "key": "fenlei", "is_dmg": true,
		"two": [3, 5, 6, 8, 10], "three": [6, 8, 10, 12, 15],
		"effect_tpl": "造成火焰或雷电伤害时，额外附带这次伤害%s%%的另一系伤害（火附雷、雷附火）",
		"two_text": "火焰、雷电伤害附带另一系伤害 3/5/6/8/10%",
		"three_text": "附伤提高到 6/8/10/12/15%",
		"rule_text": "每人只生效一套；附伤不暴击、不触发元素效果、不二次附伤",
	},
	{
		"index": 1, "key": "mifeng", "is_dmg": true,
		"two": [3, 5, 6, 8, 10], "three": [6, 8, 10, 12, 15],
		"effect_tpl": "造成物理或奥术伤害时，无视目标%s%%的物理防御和魔法防御",
		"two_text": "物理、奥术伤害无视双防 3/5/6/8/10%",
		"three_text": "无视双防提高到 6/8/10/12/15%",
		"rule_text": "每人只生效一套；计入无视防御总上限",
	},
	{
		"index": 2, "key": "hanyuan", "is_dmg": false,
		"two": [2, 3, 5, 6, 8], "three": [5, 6, 8, 10, 12],
		"effect_tpl": "造成寒冰伤害或受到攻击时，使目标物攻、魔攻和敏捷降低%s%%，持续2回合（首领减半）",
		"two_text": "寒冰伤害或受击降目标双攻、敏捷 2/3/5/6/8%（2 回合）",
		"three_text": "降幅提高到 5/6/8/10/12%",
		"rule_text": "每人只生效一套；首领减半，刷新不叠、持续伤不触发受击",
	},
	{
		"index": 3, "key": "kunyue", "is_dmg": false,
		"two": [3, 5, 6, 8, 10], "three": [5, 6, 8, 10, 12],
		"effect_tpl": "开战及之后每2回合开始时，获得自身最大生命%s%%的护盾（不叠加，取较高值）",
		"two_text": "每 2 回合获得护盾：最大生命 3/5/6/8/10%",
		"three_text": "护盾提高到 5/6/8/10/12%",
		"rule_text": "每人只生效一套，护盾不叠加、取高",
	},
	{
		"index": 4, "key": "chunsheng", "is_dmg": false,
		"two": [2, 3, 5, 6, 8], "three": [3, 5, 6, 8, 10],
		"effect_tpl": "使用自然或治疗技能时，额外为生命比例最低的队友回复已损失生命的%s%%（每回合最多一次）",
		"two_text": "自然或治疗技为血比最低队友回已损生命 2/3/5/6/8%",
		"three_text": "回复提高到 3/5/6/8/10%",
		"rule_text": "每人只生效一套；每回合限 1 次，不超生命上限",
	},
	{
		"index": 5, "key": "jianpo", "is_dmg": true,
		"two": [3, 5, 6, 8, 10], "three": [6, 8, 10, 12, 15],
		"effect_tpl": "受击后，下次物理攻击暴击率与爆伤各提高 %s%%",
		"two_text": "受击后下次物理攻暴击率与爆伤各 +3/5/6/8/10%",
		"three_text": "加成提高到 6/8/10/12/15%",
		"rule_text": "每人只生效一套；不叠加、攻后消耗，持续伤不触发受击",
	},
	{
		"index": 6, "key": "yinglie", "is_dmg": true,
		"two": [3, 5, 6, 8, 10], "three": [6, 8, 10, 12, 15],
		"effect_tpl": "攻击本回合未行动的敌人时，附带此次伤害 %s%% 的黑暗伤害",
		"two_text": "攻本回合未行动敌附带黑暗伤害 3/5/6/8/10%",
		"three_text": "附伤提高到 6/8/10/12/15%",
		"rule_text": "每人只生效一套；附伤不暴击、不触发元素效果、不二次附伤",
	},
	{
		"index": 7, "key": "leiming", "is_dmg": false,
		"two": [2, 3, 5, 6, 8], "three": [5, 6, 8, 10, 12],
		"effect_tpl": "造成雷电伤害或打出暴击时，震慑敌方全体，使其命中率降低%s%%，持续2回合（首领减半）",
		"two_text": "雷电伤害或暴击使敌方全体命中降 2/3/5/6/8%（2 回合）",
		"three_text": "降幅提高到 5/6/8/10/12%",
		"rule_text": "每人只生效一套；首领减半，刷新不叠加",
	},
	{
		"index": 8, "key": "yaoyue", "is_dmg": false,
		"two": [3, 5, 6, 8, 10], "three": [6, 8, 10, 12, 15],
		"effect_tpl": "造成物理、大地或神圣伤害时，自身双抗与减益抗性 +%s%%，持续 2 回合",
		"two_text": "物理、大地、神圣伤害使自身双防与减益抗性 +3/5/6/8/10%（2 回合）",
		"three_text": "加成提高到 6/8/10/12/15%",
		"rule_text": "每人只生效一套；刷新不叠加",
	},
	{
		"index": 9, "key": "yexing", "is_dmg": false,
		"two": [2, 3, 5, 6, 8], "three": [5, 6, 8, 10, 12],
		"effect_tpl": "行动后双闪避 +%s%%，至下次行动前",
		"two_text": "行动后物理与魔法闪避各 +2/3/5/6/8%",
		"three_text": "闪避提高到 5/6/8/10/12%",
		"rule_text": "每人只生效一套；持续至下次行动前，被控不刷新",
	},
]

const CARD_COLOR := "#ffd98c"


# ---- 开关与基础查表 ----

static func on(s = null) -> bool:
	if not ENABLED:
		return false
	var st = s if s != null else XState.current
	return st is XState and XTianqi.active(st)


static func orb_set_name(index: int) -> String:
	var sets: Array = XOrbs.config().get("sets", [])
	if index >= 0 and index < sets.size():
		return str(sets[index].get("name", ""))
	return str(XTianqiOrbs.TQ_SETS[index]) if index >= 0 and index < XTianqiOrbs.TQ_SETS.size() else ""


static func spec_by_index(index: int) -> Dictionary:
	if index < 0 or index >= SETS.size():
		return {}
	var sp: Dictionary = (SETS[index] as Dictionary).duplicate()
	sp["name"] = orb_set_name(index)
	return sp


static func spec_by_key(key: String) -> Dictionary:
	for sp in SETS:
		if str(sp.key) == key:
			return spec_by_index(int(sp.index))
	return {}


static func value_for(index: int, pieces: int, rank: int) -> int:
	var sp := spec_by_index(index)
	if sp.is_empty() or pieces < 2:
		return 0
	var arr: Array = sp.three if pieces >= 3 else sp.two
	return int(arr[clampi(rank, 1, 5) - 1])


static func effect_text(index: int, pct: int) -> String:
	var sp := spec_by_index(index)
	if sp.is_empty():
		return ""
	return str(sp.effect_tpl) % str(pct)


static func tier_name(rank: int) -> String:
	var tiers: Array = XOrbs.config().get("tiers", [])
	var r := clampi(rank, 1, 5) - 1
	if r < tiers.size():
		return str(tiers[r])
	return str(XTianqiOrbs.TQ_TIERS[r])


# ---- 生效套装判定（同时最多 1 套：件数优先 → 阶位高优先 → 图谱顺序优先）----

static func _actor_equips(a: XActor) -> Array:
	if XRimuru.has_suppressed_w93(a):
		return a.equips.filter(func(e): return e == null or not XRimuru.is_suppressed_w93(a, e))
	return a.equips


## 从装备列表计算当前唯一生效的宝珠共鸣；未凑齐或未开启返回 {}。
## 返回 {index, key, name, pieces, rank, tier, pct, is_dmg, effect}
static func active_set(equips: Array, s = null) -> Dictionary:
	if not on(s) or equips.is_empty():
		return {}
	var hits := XOrbs.active_sets(equips)
	if hits.is_empty():
		return {}
	var best := {}
	for h in hits:
		var idx := int(h.get("index", -1))
		if idx < 0 or idx >= SETS.size():
			continue
		if best.is_empty():
			best = h
			continue
		var hp := int(h.get("pieces", 0))
		var bp := int(best.get("pieces", 0))
		if hp != bp:
			if hp > bp:
				best = h
			continue
		var hr := int(h.get("rank", 0))
		var br := int(best.get("rank", 0))
		if hr != br:
			if hr > br:
				best = h
			continue
		if idx < int(best.get("index", 999)):
			best = h
	if best.is_empty():
		return {}
	var idx := int(best.index)
	var pieces := int(best.pieces)
	var rank := int(best.rank)
	var sp := spec_by_index(idx)
	var pct := value_for(idx, pieces, rank)
	return {
		"index": idx,
		"key": str(sp.key),
		"name": str(sp.name),
		"pieces": pieces,
		"rank": rank,
		"tier": tier_name(rank),
		"pct": pct,
		"is_dmg": bool(sp.is_dmg),
		"effect": effect_text(idx, pct),
	}


static func active_of(a, s = null) -> Dictionary:
	if not (a is XActor) or not on(s):
		return {}
	return active_set(_actor_equips(a as XActor), s)


# ---- UI 文案辅助（宝珠坊、装备页、说明卡）----

## 宝珠坊详情页 kv 行（一项一行，对照技能面板）
static func shop_detail_kv(index: int, fam_names: Array) -> Array:
	var sp := spec_by_index(index)
	if sp.is_empty():
		return []
	var tiers: Array = XOrbs.config().get("tiers", XTianqiOrbs.TQ_TIERS)
	var tier_spans := []
	for ti in tiers.size():
		if ti > 0:
			tier_spans.append([" / ", XUiSkin.TEXT_2])
		tier_spans.append([str(tiers[ti]), XOrbs.tier_color(ti + 1)])
	tier_spans.append(["，按组件中最低一颗", XUiSkin.TEXT_2])
	return [
		{"label": "组件", "text": "、".join(fam_names)},
		{"label": "两件", "text": str(sp.two_text), "spans": _value_spans(str(sp.two_text))},
		{"label": "三件", "text": str(sp.three_text), "spans": _value_spans(str(sp.three_text))},
		{"label": "品阶", "text": " / ".join(tiers) + "，按组件中最低一颗", "spans": tier_spans},
		{"label": "规则", "text": str(sp.rule_text)},
	]


## 效果行分色：五档数按品阶色（与「品阶」行对上），并列写的元素名各用自己的元素色（物理用全局的物理橙，元素表里那格近白、看不出）
static func _value_spans(text: String) -> Array:
	var re := RegEx.create_from_string("(\\d+(?:/\\d+){4}%)|(物理|火焰|寒冰|大地|雷电|奥术|神圣|黑暗)(?:伤害|(?=、))")
	var out := []
	var at := 0
	for m in re.search_all(text):
		if m.get_start() > at:
			out.append([text.substr(at, m.get_start() - at), XUiSkin.TEXT])
		at = m.get_end()
		var nums := m.get_string(1)
		if nums == "":
			var el := m.get_string(2)
			var idx := {"火焰": 2, "寒冰": 3, "大地": 4, "雷电": 5, "奥术": 7, "神圣": 8, "黑暗": 9}
			out.append([m.get_string(), XStatText.COLORS.atk if el == "物理" else Color(XHelpCard.ELEMENT_COLORS[idx[el]])])
			continue
		var parts := nums.trim_suffix("%").split("/")
		for i in parts.size():
			if i > 0:
				out.append(["/", XUiSkin.TEXT_2])
			out.append([parts[i] + ("%" if i == parts.size() - 1 else ""), XOrbs.tier_color(i + 1)])
	if at < text.length():
		out.append([text.substr(at), XUiSkin.TEXT])
	return out


## 宝珠坊详情页行
static func shop_detail_lines(index: int, fam_names: Array) -> Array:
	var sp := spec_by_index(index)
	if sp.is_empty():
		return []
	var out := ["宝珠共鸣：" + str(sp.name)]
	for kv in shop_detail_kv(index, fam_names):
		out.append("%s：%s" % [str(kv.label), str(kv.text)])
	return out


## 角色当前生效共鸣的一行摘要（装备页／说明卡）
static func summary_line(a, s = null) -> String:
	var act := active_of(a, s)
	if act.is_empty():
		return ""
	return "宝珠共鸣：%s（%d件·%s）" % [str(act.name), int(act.pieces), str(act.tier)]


## 角色当前生效共鸣的完整两行（标题＋当前数值效果）
static func summary_lines(a, s = null) -> Array:
	var act := active_of(a, s)
	if act.is_empty():
		return []
	return [
		"宝珠共鸣：%s（%d件·%s）" % [str(act.name), int(act.pieces), str(act.tier)],
		str(act.effect),
	]


## 说明卡附加行（装备或新宝珠）：仅在天启篇且 ENABLED 时返回非空
static func card_rows(obj: Dictionary, actor = null, size := 18) -> Array:
	if not on() or obj.is_empty():
		return []
	var kind := str(obj.get("kind", ""))
	if kind == "weapon" or kind == "armor":
		var owner = _resolve_owner(obj, actor)
		if not (owner is XActor):
			return []
		var act := active_of(owner)
		if act.is_empty():
			return []
		# 仅当该装备确实镶有新宝珠，或角色当前已触发共鸣时在装备卡上展示当前生效共鸣
		var has_orb := false
		for i in (obj.get("augmentSlotItems", []) as Array).size():
			var gem := XOrbs.gem_in_slot(obj, i)
			if not gem.is_empty() and not XOrbs.spec(int(gem.get("id", 0))).is_empty():
				has_orb = true
				break
		if not has_orb:
			return []
		return [
			["宝珠共鸣：%s（%d件·%s）" % [str(act.name), int(act.pieces), str(act.tier)], size, CARD_COLOR, false, 0],
			[str(act.effect), size, "#e6e6e6", false, 0],
		]
	# 宝珠物品卡：展示所属共鸣与角色当前生效共鸣
	var sp := XOrbs.spec(int(obj.get("id", 0)))
	if sp.is_empty():
		return []
	var cfg := XOrbs.config()
	var fam: Dictionary = cfg.families[int(sp.family)]
	var set_ids: Array = fam.get("sets", [])
	var out := []
	if set_ids.is_empty():
		out.append(["所属共鸣：暂无", size, "#bfbfbf", false, 0])
	else:
		var names := []
		for si in set_ids:
			var srec := spec_by_index(int(si))
			if not srec.is_empty():
				names.append(str(srec.name))
		if not names.is_empty():
			out.append(["所属共鸣：" + "、".join(names), size, CARD_COLOR, false, 0])
	if actor is XActor:
		var act := active_of(actor)
		if not act.is_empty():
			out.append(["当前生效：%s（%d件·%s）" % [str(act.name), int(act.pieces), str(act.tier)], size, CARD_COLOR, false, 0])
	return out


## 插槽页附加行（XGearDetail.socket_rows / XSkinGearDetail）
static func socket_summary_rows(e: Dictionary, actor = null, size := 20) -> Array:
	if not on() or e.is_empty():
		return []
	var owner = _resolve_owner(e, actor)
	if not (owner is XActor):
		return []
	var act := active_of(owner)
	if act.is_empty():
		return []
	return [
		["当前宝珠共鸣：%s（%d件·%s）" % [str(act.name), int(act.pieces), str(act.tier)], size, CARD_COLOR, false, 0],
		["　　" + str(act.effect), size, "#e6e6e6", false, 0],
	]


static func _resolve_owner(eq: Dictionary, actor = null):
	if actor is XActor:
		return actor
	var s := XState.current
	if s == null:
		return null
	var iid := str(eq.get("instanceId", ""))
	for m in s.members():
		if not (m is XActor):
			continue
		for item in (m as XActor).equips:
			if item is Dictionary and not (item as Dictionary).is_empty():
				if is_same(item, eq) or (iid != "" and str((item as Dictionary).get("instanceId", "")) == iid):
					return m
	return null


# ---- 战斗状态存储与查询 ----

static func _logic(options: Dictionary = {}):
	var lg = options.get("tianqi_logic")
	if lg != null:
		return lg
	return XAlienBattle.active_logic()


static func _store(logic) -> Dictionary:
	if logic == null or not logic.has_meta(META_KEY):
		return {}
	return logic.get_meta(META_KEY)


static func _active(logic) -> bool:
	return logic != null and logic.has_meta(META_KEY) and on(logic.state)


static func _holder_set(logic, a) -> Dictionary:
	if not (a is XActor):
		return {}
	if _active(logic):
		var d: Dictionary = (_store(logic).get("actor_set", {}) as Dictionary).get(a, {})
		return d
	return active_of(a)


static func _boss_scale(target) -> float:
	if target is XEnemy and XTianqiElements.is_boss_enemy(target):
		return 0.5
	return 1.0


static func _is_dmg_skill(skill: Dictionary) -> bool:
	if skill.is_empty():
		return false
	return int((skill.get("damage", {}) as Dictionary).get("type", 0)) in [1, 2, 5, 6]


## 剑魄／曜岳／秘锋统一「物理攻击」口径：按元素算，不按命中类型
## 1) 牌局开时 deck_physical（含 original）为真；
## 2) 技能元素或原始元素含物理(1)；
## 3) 技能无任何非零元素（纯无属性）且 hitType==1 时按物理兜底（与曜岳/秘锋一致）。
static func _is_phys_attack(u: XBattler, skill: Dictionary) -> bool:
	if u == null or skill.is_empty() or not _is_dmg_skill(skill):
		return false
	if XDamage.deck_physical(skill, u) or XDamage.deck_physical(skill, u, true):
		return true
	var ae := XDamage.action_elements(skill, u)
	if ae.has(1):
		return true
	var oe := XDamage.original_elements(skill, u)
	if oe.has(1):
		return true
	var has_nonzero := false
	for e in ae:
		if int(e) > 0:
			has_nonzero = true
			break
	if not has_nonzero:
		for e in oe:
			if int(e) > 0:
				has_nonzero = true
				break
	return (not has_nonzero) and XDamage.is_physical(skill)


static func _jianpo_can_use(st: Dictionary, u: XActor) -> bool:
	var frames: Array = st.jianpo_frames.get(u, [])
	if not frames.is_empty():
		var top: Dictionary = frames[frames.size() - 1]
		if bool(top.get("locked", false)):
			return true
		if not bool(st.jianpo_ready.get(u, false)):
			return false
		# 外层帧已占用本次蓄势时，嵌套进来的新帧不能再白吃一次
		for i in range(frames.size() - 1):
			if bool((frames[i] as Dictionary).get("used", false)):
				return false
		return true
	return bool(st.jianpo_ready.get(u, false))


static func _mark_jianpo_used(st: Dictionary, u: XActor) -> void:
	var frames: Array = st.jianpo_frames.get(u, [])
	if not frames.is_empty():
		var top: Dictionary = frames[frames.size() - 1]
		top["used"] = true
		top["locked"] = true
	else:
		st.jianpo_loose_used[u] = true


static func _consume_jianpo_loose(st: Dictionary, u: XBattler) -> void:
	if not (u is XActor):
		return
	if not bool(st.jianpo_loose_used.get(u, false)):
		return
	var frames: Array = st.jianpo_frames.get(u, [])
	if not frames.is_empty():
		return
	st.jianpo_loose_used.erase(u)
	if bool(st.jianpo_ready.get(u, false)):
		st.jianpo_ready.erase(u)
		_bump_stat(st, "jianpo_consumed")


static func _refresh_unit(b: XBattler) -> void:
	if b == null:
		return
	b.param_mark_dirty()
	b.param_refresh()


static func _bump_stat(st: Dictionary, key: String, delta := 1) -> void:
	var sd: Dictionary = st.get("stats", {})
	sd[key] = int(sd.get(key, 0)) + delta
	st["stats"] = sd


static func _add_stat_float(st: Dictionary, key: String, delta: float) -> void:
	var sd: Dictionary = st.get("stats", {})
	sd[key] = float(sd.get(key, 0.0)) + delta
	st["stats"] = sd


## 测试／量数查询：读取本场触发与数值统计
static func stats(logic) -> Dictionary:
	if not _active(logic):
		return {}
	return (_store(logic).get("stats", {}) as Dictionary).duplicate(true)


## 测试查询：读取本场内部状态
static func debug_state(logic) -> Dictionary:
	if not _active(logic):
		return {}
	return _store(logic)


# ---- 战斗生命周期钩子 ----

## XBattleLogic.start 钩子：快照各出战角色生效套装，坤岳开战立即给盾
static func start(logic) -> Array:
	if logic == null:
		return []
	if logic.has_meta(META_KEY):
		logic.remove_meta(META_KEY)
	if not on(logic.state):
		return []
	var st := {
		"actor_set": {},
		"entered": {},
		"hanyuan": {},           # battler -> {turns: int, pct: int}
		"leiming": {},           # battler -> {turns: int, pct: int}
		"yaoyue": {},            # actor -> {turns: int, pct: int}
		"jianpo_ready": {},      # actor -> bool
		"jianpo_frames": {},     # actor -> Array[{used: bool, locked: bool}]
		"jianpo_loose_used": {}, # actor -> bool（绕过 execute/_cast/_counter_attack 裸调 apply 的兜底消耗）
		"yexing_active": {},     # actor -> bool
		"chunsheng_turn": {},    # actor -> int
		"action_seq": 0,
		"extra_depth": 0,
		"stats": {},
	}
	for a in logic.actors:
		if not (a is XActor):
			continue
		st.entered[a] = true
		var act := active_of(a, logic.state)
		if not act.is_empty():
			st.actor_set[a] = act
	logic.set_meta(META_KEY, st)
	# 坤岳：第 1 回合开战立即给一次护盾
	for a in logic.actors:
		if not (a is XActor) or not a.is_alive():
			continue
		var act: Dictionary = st.actor_set.get(a, {})
		if str(act.get("key", "")) == "kunyue":
			_grant_kunyue_shield(logic, st, a, int(act.pct))
	return []


## XBattleLogic.tianqi_swap 钩子：助力换入时补建共鸣快照
static func on_swap(logic, _out: XActor, h: XActor) -> void:
	if not _active(logic) or not (h is XActor):
		return
	var st := _store(logic)
	if bool((st.get("entered", {}) as Dictionary).get(h, false)):
		return
	st.entered[h] = true
	var act := active_of(h, logic.state)
	if not act.is_empty():
		st.actor_set[h] = act


## XBattleLogic.finish 钩子：清理本场数据
static func finish(logic) -> void:
	if logic != null and logic.has_meta(META_KEY):
		logic.remove_meta(META_KEY)


## XBattleLogic._start_turn_body 钩子（turn += 1 且 param_refresh 之后）：
## 坤岳第 3、5、7…回合开始再给一次护盾（不叠加，取较高值）
static func turn_begin(logic) -> Array:
	if not _active(logic):
		return []
	var t := int(logic.turn)
	if t >= 3 and t % 2 == 1:
		var st := _store(logic)
		for a in logic.actors:
			if not (a is XActor) or not a.is_alive():
				continue
			var act: Dictionary = st.actor_set.get(a, {})
			if str(act.get("key", "")) == "kunyue":
				_grant_kunyue_shield(logic, st, a, int(act.pct))
	return []


## 坤岳给盾：获得自身最大生命 pct% 的护盾（已有护盾时不累加，取较高值）
static func _grant_kunyue_shield(logic, st: Dictionary, a: XActor, pct: int) -> void:
	if pct <= 0 or a.mhp <= 0.0:
		return
	var bonus := maxf(0.0, a.shield_effect_bonus())
	var base_want := floorf(a.mhp * float(pct) / 100.0)
	var eff_want := floorf(base_want * (1.0 + bonus))
	if eff_want <= 0.0:
		return
	var cur := maxf(0.0, float(a.shield))
	if cur >= eff_want:
		_bump_stat(st, "kunyue_kept_higher")
		return
	var need_eff := eff_want - cur
	var raw_add := need_eff / (1.0 + bonus) if (1.0 + bonus) > 1e-6 else need_eff
	XTianqiRunewordSigs.set_shield_caster(a)
	a.add_shield(raw_add)
	XTianqiRunewordSigs.set_shield_caster(null)
	# 防止浮点舍入导致比 eff_want 多出极小尾数
	if float(a.shield) > eff_want and cur < eff_want:
		a.shield = eff_want
	_bump_stat(st, "kunyue_shield")
	_add_stat_float(st, "kunyue_shield_added", maxf(0.0, float(a.shield) - cur))


## XBattleLogic.act 开头（判 skipped 之前）：轮到 u 行动时，清除夜行持续至「自己下次行动前」的闪避增益
static func begin_turn_act(logic, u: XBattler) -> void:
	if not _active(logic) or not (u is XActor):
		return
	var st := _store(logic)
	if bool(st.yexing_active.get(u, false)):
		st.yexing_active.erase(u)
		_refresh_unit(u)


## 剑魄出手帧（XBattleLogic.execute / _counter_attack / XTianqiSkills._cast 成对调用）：
## 按行动者独立压栈，多段／全体共享本帧蓄势，嵌套 execute 不互相踩序号；本帧实际用到剑魄时退出即消耗。
static func begin_exec(logic, u: XBattler) -> void:
	if not _active(logic) or not (u is XActor):
		return
	var st := _store(logic)
	var frames: Array = st.jianpo_frames.get(u, [])
	frames.append({"used": false, "locked": false})
	st.jianpo_frames[u] = frames


static func end_exec(logic, u: XBattler) -> void:
	if not _active(logic) or not (u is XActor):
		return
	var st := _store(logic)
	var frames: Array = st.jianpo_frames.get(u, [])
	if frames.is_empty():
		return
	var top: Dictionary = frames.pop_back()
	if frames.is_empty():
		st.jianpo_frames.erase(u)
	else:
		st.jianpo_frames[u] = frames
	if bool(top.get("used", false)) and bool(st.jianpo_ready.get(u, false)):
		st.jianpo_ready.erase(u)
		_bump_stat(st, "jianpo_consumed")


## XBattleLogic._execute_body 钩子：递增行动序号，按物理元素口径登记本帧是否物理招（实际消耗按是否用到判定）
static func begin_action(logic, u: XBattler, skill: Dictionary) -> void:
	if not _active(logic):
		return
	var st := _store(logic)
	st.action_seq = int(st.get("action_seq", 0)) + 1
	if u is XActor and not skill.is_empty():
		var act := _holder_set(logic, u)
		if str(act.get("key", "")) == "jianpo" and _is_phys_attack(u, skill):
			var frames: Array = st.jianpo_frames.get(u, [])
			if not frames.is_empty():
				(frames[frames.size() - 1] as Dictionary)["phys"] = true


## XBattleLogic.apply 末尾钩子：
## - 焚雷：造成火/雷伤害附带另一系伤害（独立扣血、不暴击、不触发元素效果、不二次附伤）
## - 影猎：攻击本回合未出手敌人附带黑暗伤害（同上）
## - 寒渊：造成寒冰伤害或受击降目标物攻/魔攻/敏捷 2 回合（首领减半，持续伤害不触发受击）
## - 剑魄：受敌攻击后进入下次物理攻击蓄势（连续挨打不叠加，持续伤害不触发）
## - 雷鸣：造成雷电伤害或打出暴击震慑敌方全体降命中 2 回合（首领减半）
## - 曜岳：造成物理/大地/神圣伤害自身物防/魔防/异常抗性提高 2 回合
static func after_apply(logic, u: XBattler, skill: Dictionary, t: XBattler, r: Dictionary) -> void:
	if not _active(logic) or u == null or t == null or skill.is_empty():
		return
	if XTianqiLedger.is_recast(logic):
		return  # T826 R1：再释放窗口不触发宝珠套装额外命中钩子
	var st := _store(logic)
	if int(st.get("extra_depth", 0)) > 0:
		return
	# 绕过 execute／_cast／_counter_attack 裸调 apply 用到剑魄时，在本次 apply 收尾立刻消耗，防止白吃
	_consume_jianpo_loose(st, u)
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	var dmg_type := int((skill.get("damage", {}) as Dictionary).get("type", 0))
	var dmg_skill := dmg_type in [1, 2, 5, 6]
	var hp_skill := dmg_type in [1, 5]
	var hp_dealt := float(r.get("hp", 0.0))
	var immune := XTianqiElements.immune_hit(logic, u, skill, t, r)
	var best_row: Dictionary = r.get("best_row", {})
	var settled_elem := int(best_row.get("element", 0))
	var attack_elem := int(best_row.get("origElement", settled_elem))
	var dt: XBattler = r.get("hit_target", t) if r.get("hit_target") is XBattler else t

	# ---- 一、我方攻击敌人 ----
	if u is XActor and dt is XEnemy and dmg_skill and not immune:
		var act := _holder_set(logic, u)
		var key := str(act.get("key", ""))
		var pct := int(act.get("pct", 0))
		if key != "" and pct > 0:
			var is_hp_hit := hp_skill and hp_dealt > 0.0
			var is_phys_hit := (attack_elem == 1 or settled_elem == 1
				or (settled_elem == 0 and XDamage.deck_physical(skill, u))
				or (settled_elem == 0 and attack_elem == 0 and XDamage.is_physical(skill)))

			# 1. 焚雷：火(2)附雷(5)、雷(5)附火(2)
			if key == "fenlei" and is_hp_hit and (settled_elem == 2 or settled_elem == 5) and dt.is_alive():
				var extra_elem := 5 if settled_elem == 2 else 2
				_apply_bonus_elem_damage(logic, st, u, dt, hp_dealt, pct, extra_elem, "fenlei", r)

			# 7. 影猎：攻击本回合还没出手的敌人，附带黑暗(9)伤害
			if key == "yinglie" and is_hp_hit and int(logic._acted.get(dt, 0)) == 0 and dt.is_alive():
				_apply_bonus_elem_damage(logic, st, u, dt, hp_dealt, pct, 9, "yinglie", r)

			# 3. 寒渊（进攻支）：造成寒冰(3)伤害，使目标物攻、魔攻、敏捷降 pct%，持续 2 回合（首领减半）
			if key == "hanyuan" and is_hp_hit and settled_elem == 3 and dt.is_alive():
				_apply_hanyuan(st, dt, pct)

			# 8. 雷鸣：造成雷电(5)伤害或打出暴击，震慑敌方全体命中率降 pct%，持续 2 回合（首领减半）
			if key == "leiming" and is_hp_hit and (settled_elem == 5 or bool(r.get("critical", false))):
				_apply_leiming(logic, st, pct)

			# 9. 曜岳：造成物理、大地(4)或神圣(8)伤害，自身物防、魔防、异常抗性提高 pct%，持续 2 回合
			if key == "yaoyue" and is_hp_hit and (is_phys_hit or settled_elem == 4 or settled_elem == 8) and u.is_alive():
				_apply_yaoyue(st, u, pct)

	# ---- 二、敌人攻击我方（受击触发；持续伤害不经 apply，天然排除）----
	if u is XEnemy and dt is XActor and dmg_skill and not immune:
		var t_act := _holder_set(logic, dt)
		var t_key := str(t_act.get("key", ""))
		var t_pct := int(t_act.get("pct", 0))
		if t_key == "hanyuan" and t_pct > 0 and u.is_alive():
			_apply_hanyuan(st, u, t_pct)
		elif t_key == "jianpo" and t_pct > 0 and dt.is_alive():
			if not bool(st.jianpo_ready.get(dt, false)):
				st.jianpo_ready[dt] = true
				_bump_stat(st, "jianpo_ready")


## 焚雷／影猎附带元素伤害：按实际结算元素与该次伤害计算，单独结算扣血，不暴击、不触发元素效果、不二次附伤
static func _apply_bonus_elem_damage(logic, st: Dictionary, _u: XActor, t: XEnemy, base_dmg: float, pct: int, elem_id: int, tag: String, r: Dictionary) -> float:
	if base_dmg <= 0.0 or pct <= 0 or not t.is_alive():
		return 0.0
	var rate := 1.0
	if XTianqiElements.deck_on(logic.state):
		var er := XTianqiElements.element_rate_for(t, elem_id, false, logic, {}, logic.state)
		rate = maxf(0.0, float(er.get("rate", 1.0)))
	else:
		var raw_r := 1.0 if XGuardianRework.neutral(t) else XGuardianRework.resistance(t, t.element_rate(elem_id))
		rate = maxf(0.0, raw_r)
	var extra_raw := floorf(base_dmg * float(pct) / 100.0 * rate)
	if extra_raw <= 0.0:
		_bump_stat(st, tag + "_zero")
		return 0.0
	st.extra_depth = int(st.get("extra_depth", 0)) + 1
	var before := t.hp
	var net := t.absorb_shield(extra_raw)
	if net > 0.0:
		t.hp = maxf(0.0, t.hp - net)
	if before > 0.0:
		r["orb_lethal_net"] = float(r.get("orb_lethal_net", 0.0)) + net  # 法宝浸染溢噬（T600）：附伤补刀时，溢出按主伤＋附伤真扣的量算
	t.refresh_resources()
	if t.hp <= 0.0 and t.is_dead():
		logic._die(t)
		r["died"] = true
	st.extra_depth = maxi(0, int(st.get("extra_depth", 1)) - 1)
	var dealt := extra_raw  # 含破盾部分用于弹字与统计
	var extra_list: Array = r.get("extra", []).duplicate()
	extra_list.append(dealt)
	r["extra"] = extra_list
	r["record_hp"] = float(r.get("record_hp", 0.0)) + floorf(maxf(0.0, dealt))
	r["orb_extra_dmg"] = float(r.get("orb_extra_dmg", 0.0)) + dealt
	r["orb_extra_elem"] = elem_id
	_bump_stat(st, tag + "_hits")
	_add_stat_float(st, tag + "_dmg", dealt)
	_add_stat_float(st, tag + "_hp_loss", maxf(0.0, before - t.hp))
	return dealt


static func _apply_hanyuan(st: Dictionary, target: XBattler, pct: int) -> void:
	var prev: Dictionary = st.hanyuan.get(target, {})
	var best_pct := maxi(int(prev.get("pct", 0)), pct)
	st.hanyuan[target] = {"turns": 2, "pct": best_pct}
	_refresh_unit(target)
	_bump_stat(st, "hanyuan")


static func _apply_leiming(logic, st: Dictionary, pct: int) -> void:
	var any := false
	for e in logic.enemies:
		if e is XEnemy and e.is_alive() and not e.hidden:
			var prev: Dictionary = st.leiming.get(e, {})
			var best_pct := maxi(int(prev.get("pct", 0)), pct)
			st.leiming[e] = {"turns": 2, "pct": best_pct}
			any = true
	if any:
		_bump_stat(st, "leiming")


static func _apply_yaoyue(st: Dictionary, a: XActor, pct: int) -> void:
	var prev: Dictionary = st.yaoyue.get(a, {})
	var best_pct := maxi(int(prev.get("pct", 0)), pct)
	st.yaoyue[a] = {"turns": 2, "pct": best_pct}
	_refresh_unit(a)
	_bump_stat(st, "yaoyue")


## XBattleLogic.act 收尾钩子（end_action）：
## - 剑魄：打出物理攻击后消耗蓄势
## - 春生：使用自然或治疗技能时，为生命比例最低队友回复已损生命 pct%（每回合最多 1 次，满血不溢出）
## - 夜行：正常行动完成后开启双闪增益（持续至自己下次行动前；被控跳过行动时不刷新）
static func end_action(logic, u: XBattler, skill, started: bool, skipped: bool) -> Array:
	if not _active(logic) or not (u is XActor):
		return []
	var st := _store(logic)
	var logs := []
	# 剑魄兜底消耗：正常由 end_exec / after_apply 消耗，此处清任何残留的裸 apply 消耗标记
	_consume_jianpo_loose(st, u)

	if not started or skipped or not u.is_alive():
		return logs

	var act := _holder_set(logic, u)
	var key := str(act.get("key", ""))
	var pct := int(act.get("pct", 0))
	if key == "" or pct <= 0:
		return logs

	# 5. 春生：使用自然或治疗技能时（每回合最多一次）
	if key == "chunsheng" and skill is Dictionary and not (skill as Dictionary).is_empty():
		if int(st.chunsheng_turn.get(u, -1)) != int(logic.turn) and _is_nature_or_heal(u, skill):
			var low: XActor = _lowest_hp_ratio_ally(logic)
			if low != null:
				var lost := maxf(0.0, float(low.mhp) - float(low.hp))
				var heal := XTianqiCombat.heal_amount(low, floorf(lost * float(pct) / 100.0), "ally_heal", logic.state)
				heal = minf(heal, lost)
				if heal > 0.0 and not XTianqiHorsemen.starved(low, "hp", heal):
					low.hp = minf(low.mhp, low.hp + heal)
					low.refresh_resources()
					st.chunsheng_turn[u] = int(logic.turn)
					_bump_stat(st, "chunsheng_heal")
					_add_stat_float(st, "chunsheng_heal_total", heal)
					logs.append({"type": "regen", "target": low, "hp": -heal, "views": logic.views([low])})

	# 10. 夜行：每次行动后物闪/魔闪提高 pct%，持续至自己下次行动前
	if key == "yexing":
		st.yexing_active[u] = true
		_refresh_unit(u)
		_bump_stat(st, "yexing")

	return logs


static func _is_nature_or_heal(u: XActor, skill: Dictionary) -> bool:
	var dmg_type := int((skill.get("damage", {}) as Dictionary).get("type", 0))
	if dmg_type == 3:
		return true
	if XTianqiRunewords.matches_skill("heal", skill, u):
		return true
	if XDamage.action_elements(skill, u).has(6) or XDamage.original_elements(skill, u).has(6):
		return true
	return false


static func _lowest_hp_ratio_ally(logic) -> XActor:
	var best: XActor = null
	var best_ratio := 2.0
	for m in logic.actors:
		if not (m is XActor) or not m.is_alive():
			continue
		if m.mhp <= 0.0 or m.hp >= m.mhp:
			continue
		var ratio := float(m.hp) / float(m.mhp)
		if best == null or ratio < best_ratio:
			best = m
			best_ratio = ratio
	return best


## XBattleLogic.end_turn 钩子：递减寒渊、雷鸣、曜岳持续回合，到期清除并刷新缓存
static func end_turn(logic) -> void:
	if not _active(logic):
		return
	var st := _store(logic)
	var dirty := []
	for key in ["hanyuan", "leiming", "yaoyue"]:
		var d: Dictionary = st.get(key, {})
		for b in d.keys():
			var rec: Dictionary = d[b]
			var nv := int(rec.get("turns", 0)) - 1
			if nv <= 0:
				d.erase(b)
				if not dirty.has(b):
					dirty.append(b)
			else:
				rec["turns"] = nv
		st[key] = d
	for b in dirty:
		if is_instance_valid(b) and b is XBattler:
			_refresh_unit(b)


# ---- 战斗数值钩子 ----

## 2. 秘锋：造成物理或奥术伤害时无视双防 pct%（由 XTianqiLedger.def_ignore_summary 调并计入总上限 40%/45%）
static func def_ignore_rate(a, element: int, item: Dictionary = {}, options: Dictionary = {}) -> float:
	if not on() or not (a is XActor):
		return 0.0
	var logic = _logic(options)
	var act := _holder_set(logic, a)
	if str(act.get("key", "")) != "mifeng":
		return 0.0
	var pct := int(act.get("pct", 0))
	if pct <= 0:
		return 0.0
	var ok := (element == 1 or element == 7)
	if not ok and not item.is_empty():
		if XDamage.deck_physical(item, a) or (element == 0 and XDamage.is_physical(item)):
			ok = true
	if not ok:
		return 0.0
	return float(pct) / 100.0


## 秘锋无视防统计回写（仅真实结算非 preview 时由 def_ignore_summary 记录）
static func note_mifeng_ignore(a, raw_ign: float, eff_ign: float, capped: bool, options: Dictionary = {}) -> void:
	if raw_ign <= 0.0 or bool(options.get("preview", false)):
		return
	var logic = _logic(options)
	if not _active(logic):
		return
	var st := _store(logic)
	_bump_stat(st, "mifeng_hits")
	_add_stat_float(st, "mifeng_raw_sum", raw_ign)
	_add_stat_float(st, "mifeng_eff_sum", eff_ign)
	if capped:
		_bump_stat(st, "mifeng_capped")


## 6. 剑魄：暴击率提高 pct%（XBattleLogic.item_cri_raw 钩子；与曜岳／秘锋统一按物理元素口径判定）
static func cri_bonus(logic, u: XBattler, skill: Dictionary) -> float:
	if not _active(logic) or not (u is XActor) or skill.is_empty():
		return 0.0
	if not _is_phys_attack(u, skill):
		return 0.0
	var st := _store(logic)
	if not _jianpo_can_use(st, u as XActor):
		return 0.0
	var act := _holder_set(logic, u)
	if str(act.get("key", "")) != "jianpo":
		return 0.0
	return float(int(act.get("pct", 0))) / 100.0


## 6. 剑魄：暴击伤害提高 pct%（XDamage._calculate 钩子，加进④池 frame.criticalAdd，不新开乘区）
static func crit_dmg_add(a, item: Dictionary, options: Dictionary = {}) -> float:
	if not on() or not (a is XActor) or item.is_empty():
		return 0.0
	if not _is_phys_attack(a as XActor, item):
		return 0.0
	var logic = _logic(options)
	if not _active(logic):
		return 0.0
	var st := _store(logic)
	if not _jianpo_can_use(st, a as XActor):
		return 0.0
	var act := _holder_set(logic, a)
	if str(act.get("key", "")) != "jianpo":
		return 0.0
	if not bool(options.get("preview", false)):
		_mark_jianpo_used(st, a as XActor)
		_bump_stat(st, "jianpo_eval")
	return float(int(act.get("pct", 0))) / 100.0


## 3. 寒渊（物攻 2／魔攻 4／敏捷 6 降低，首领减半）＋ 9. 曜岳（物防 3／魔防 5 提高）
static func param_rate(b: XBattler, i: int) -> float:
	if not on() or b == null:
		return 1.0
	var logic = XAlienBattle.active_logic()
	if not _active(logic):
		return 1.0
	var st := _store(logic)
	var r := 1.0
	if i in [2, 4, 6] and st.hanyuan.has(b):
		var rec: Dictionary = st.hanyuan[b]
		if int(rec.get("turns", 0)) > 0:
			var cut := float(int(rec.get("pct", 0))) * _boss_scale(b) / 100.0
			r *= maxf(0.1, 1.0 - cut)
	if b is XActor and i in [3, 5] and st.yaoyue.has(b):
		var rec2: Dictionary = st.yaoyue[b]
		if int(rec2.get("turns", 0)) > 0:
			r *= 1.0 + float(int(rec2.get("pct", 0))) / 100.0
	return r


## 9. 曜岳：异常抗性提高 pct%（被上有害状态与能力减益几率乘 (1 - pct%)）
static func debuff_rate(b) -> float:
	if not on() or not (b is XActor):
		return 1.0
	var logic = XAlienBattle.active_logic()
	if not _active(logic):
		return 1.0
	var st := _store(logic)
	if not st.yaoyue.has(b):
		return 1.0
	var rec: Dictionary = st.yaoyue[b]
	if int(rec.get("turns", 0)) <= 0:
		return 1.0
	return maxf(0.0, 1.0 - float(int(rec.get("pct", 0))) / 100.0)


static func state_rate(b, id: int) -> float:
	if id == DEATH_STATE or not XSmartAI.harmful_state(id):
		return 1.0
	return debuff_rate(b)


## 8. 雷鸣：敌方命中率降低 pct%（首领减半；必中招不改）
static func item_hit(logic, u: XBattler, skill: Dictionary, _t: XBattler, rate: float) -> float:
	if not _active(logic) or not (u is XEnemy) or skill.is_empty():
		return rate
	if int(skill.get("hitType", 0)) == 0:
		return rate
	var st := _store(logic)
	if not st.leiming.has(u):
		return rate
	var rec: Dictionary = st.leiming[u]
	if int(rec.get("turns", 0)) <= 0:
		return rate
	var cut := float(int(rec.get("pct", 0))) * _boss_scale(u) / 100.0
	return clampf(rate - cut, 0.0, 1.0)


## 10. 夜行：自身物理闪避率（xparam 1）和魔法闪避率（xparam 4）各提高 pct%
static func xparam_add(a, i: int) -> float:
	if not on() or not (a is XActor) or not (i == 1 or i == 4):
		return 0.0
	var logic = XAlienBattle.active_logic()
	if not _active(logic):
		return 0.0
	var st := _store(logic)
	if not bool(st.yexing_active.get(a, false)):
		return 0.0
	var act := _holder_set(logic, a)
	if str(act.get("key", "")) != "yexing":
		return 0.0
	return float(int(act.get("pct", 0))) / 100.0
