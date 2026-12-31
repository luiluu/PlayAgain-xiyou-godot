class_name XTianqiRunewordSigs
extends RefCounted
## 【小A·T680·未经审查】天启篇符文之语招牌四批（T013 2L～2O；养成方案 v0.3 第三节第 2 条、预算稿 v0.16 附表一＋D290）。
## - 只做机制：不改 2K 数段表，不新增独立增伤乘区；条件增伤全部进全伤池（normalAdd），常驻属性／终伤不碰。
## - 次段管控：怒击反击同敌行动限判 1 次、每人每回合限反 2 次、单段普攻、禁嵌套；破晓拔剑仅主动普攻改全体神圣 60% 且限 1 段（反击不改）；
##   致密／破碎／冻血／十字军／修罗斩均按行动去重防多段爆叠；冻血冰封每目标每场限 1 次；铜墙铁壁／捆仙绳每场限 1 次；喜悦之舞每回合限 1 次；
##   天使庇护上限 1 层、多段只减第 1 段；疾风骤雨零多动零再释（纯连携）。
## - 2O 免死（丹书铁券）：全队同名不叠，每场全队严格共 1 次，首位非死期倒下队友下一回合开始以 15% 生命站起（对死期／禁复活无效）。
## - 四批独立开关供同种子消融与回退（O-710）；全程 XTianqiRunewords.on()（即 XTianqi.active）守卫，西游档零改动。

## 回退与消融开关（O-710，T680）：false＝关闭全部 2L～2O 招牌（仅留 2K 数段）
static var ENABLED := true
## 分批开关（O-710，同号）：2L 开战状态与光环类（10 条）
static var BATCH_2L := true
## 分批开关（O-710，同号）：2M 命中／治疗／护盾／大招状态类（11 条）
static var BATCH_2M := true
## 分批开关（O-710，同号）：2N 规则类（7 条）
static var BATCH_2N := true
## 分批开关（O-710，同号）：2O 新逻辑类（8 条）
static var BATCH_2O := true

const META_KEY := "xrw_sigs"
const DEATH_STATE := 1
const ROPE_SKILL_ID := 996243
const HOLY_ELEMENT_ID := 8
const COUNTER_MAX_PER_TURN := 2
const WEAR_PLATE_ATYPES := [1, 2, 3, 4]  # 布甲、轻甲、板甲、副手（非本职业防具类型）

## 36 条招牌与四批归属（10 + 11 + 7 + 8 = 36）
const SIG_BATCH := {
	# 2L：开战状态与光环类（10 条）
	"sunrise": "2L",      # 1 曜日：第 1 回合普攻必中必暴
	"bind_foot": "2L",    # 4 束缚：开战随机 1 敌敏捷 -15% 至战终，不可驱散
	"first_hit": "2L",    # 7 铜墙铁壁：每场首次受击伤害减半
	"full_tp": "2L",      # 8 强能：开战 TP +30
	"expose": "2L",       # 17 洞悉破绽：开战标 1 敌（优先首领），全队对其暴击 +10%，3 回合
	"guard_soul": "2L",   # 20 守护之魂：开战全队承伤 -8%，2 回合
	"stone_heart": "2L",  # 22 石心：第 1 回合自身承伤 -60%、出伤 -50%
	"opening_hex": "2L",  # 28 施咒者：开战敌全体八项 -5% 至战终，不可驱散
	"warcry": "2L",       # 29 战争呐喊：开战全队暴击 +8% 至战终
	"sanctuary": "2L",    # 34 庇护者：光环，存活时全队承伤 -5%
	# 2M：命中／治疗／护盾／大招状态类（11 条）
	"mire": "2M",         # 5 泥泞：全体技命中敌敏捷 -8%，2 回合（刷新不叠）
	"dance_mp": "2M",     # 9 喜悦之舞：每回合首次给队友治疗/增益时自回 3% 最大魔法
	"oath": "2M",         # 13 十字军：造成伤害时 33% 得较高攻 +10%，3 回合（刷新不叠）
	"sunder": "2M",       # 14 破碎：命中叠碎甲（物防 -2%/层，满 5 层，3 回合）
	"cripple": "2M",      # 15 致残之毒：自己挂的 DoT 使目标暴击 -10%、敏捷 -5%
	"siphon": "2M",       # 16 修罗斩：命中 20% 吸取目标 5% 双攻，3 回合（不叠）
	"aegis": "2M",        # 19 天使庇护：治疗给目标 1 层庇护，下次受击 -30%
	"shield_hold": "2M",  # 21 坚不可摧：自己给的盾被打破时持盾人本回合承伤 -20%
	"frost_blood": "2M",  # 26 冻血：命中叠冻血（敏捷 -3%/层），满 5 层冰封 1 回合（每目标每场 1 次；首领改敏捷 -20%，2 回合）
	"afterglow": "2M",    # 27 卓越：放大招后 3 回合自身伤害 +10%（全伤池）
	"divine_heal": "2M",  # 33 治疗之神：治疗给目标伤害 +8%，3 回合（全伤池，不叠）
	# 2N：规则类（7 条）
	"true_sight": "2N",   # 3 鹰眼：攻击不被闪避；目标有闪避类增益时 +10%（全伤池）
	"no_ambush": "2N",    # 10 警觉：队伍不被偷袭；首领战第 1 回合全队提前（不多动）
	"calm_mind": "2N",    # 11 镇定：免疫魅惑／混乱／愤怒；其他控制持续时间 -1 回合（最低 1）
	"formless": "2N",     # 23 无色无相：敌方单体选中权重降为 10%（嘲讽／全体／随机照常）
	"grant_rope": "2N",   # 24 捆仙绳：获战斗技能「捆仙绳」，每场 1 次单体束缚 1 回合
	"ritual": "2N",       # 30 祭礼：无视目标 10% 元素抗性（不穿免疫）
	"wear_plate": "2N",   # 36 机械之心：能穿非本职业防具类型（布/轻/板/副手）
	# 2O：新逻辑类（8 条）
	"bite": "2O",         # 2 致密：连续打同目标每行动 +3%（满 5 层 +15% 全伤池），换目标清零
	"burial": "2O",       # 6 入殓师：打倒 1 敌时给另 1 敌「埋葬」八项 -5%，3 回合
	"counter": "2O",      # 12 怒击：被单体攻击 15% 单段普攻反击，反击必暴（每行动限判 1 次、每回合限 2 次）
	"open_card": "2O",    # 18 扉页：开战翻开弱点牌，3 回合内全队打弱点系 +10%（全伤池）
	"draw_sword": "2O",   # 25 破晓：主动普攻改为敌方全体神圣 60%（1 段，反击不改）
	"chain_hit": "2O",    # 31 疾风骤雨：本回合已有队友打过同目标时 +10%（全伤池，零多动零再释）
	"iron_oath": "2O",    # 32 丹书铁券：每场全队共 1 次，首位倒下队友下回合开始 15% 血站起（对死期无效）
	"gamble": "2O",       # 35 一叶障目：对敌伤害招命中率 -20%，打中 +25%（全伤池）
}

static var _rope_cache: Dictionary = {}
static var _explicit_shield_caster = null

const STAT_BATCH := {
	# 2L
	"bind_foot": "2L", "full_tp": "2L", "expose": "2L", "expose_eval": "2L",
	"guard_soul": "2L", "guard_soul_eval": "2L", "opening_hex": "2L",
	"warcry": "2L", "warcry_eval": "2L", "sanctuary_start": "2L", "sanctuary_eval": "2L",
	"first_hit": "2L", "sunrise_eval": "2L", "stone_heart_eval": "2L",
	# 2M
	"mire": "2M", "dance_mp": "2M", "oath": "2M", "sunder": "2M", "cripple": "2M",
	"siphon": "2M", "aegis": "2M", "aegis_consume": "2M", "shield_hold": "2M",
	"frost_stack": "2M", "frost_freeze": "2M", "frost_boss_slow": "2M",
	"afterglow": "2M", "afterglow_eval": "2M", "divine_heal": "2M", "divine_heal_eval": "2M",
	# 2N
	"no_ambush_boss_first": "2N", "grant_rope_cast": "2N", "grant_rope_bind": "2N", "grant_rope_boss": "2N",
	"calm_mind_immune": "2N", "calm_mind_shorten": "2N", "ritual_check": "2N", "ritual_pierce": "2N",
	"true_sight_eval": "2N", "formless_eval": "2N",
	# 2O
	"open_card": "2O", "open_card_eval": "2O", "draw_sword": "2O", "bite_stack": "2O", "bite_eval": "2O",
	"burial": "2O", "counter": "2O", "chain_hit_eval": "2O",
	"iron_oath_revive": "2O", "iron_oath_doom_blocked": "2O", "gamble_eval": "2O",
}


static func _is_live_eval(options: Dictionary) -> bool:
	return not bool(options.get("preview", false))


static func set_shield_caster(caster) -> void:
	_explicit_shield_caster = caster


static func batch_stats(st_stats: Dictionary) -> Dictionary:
	var out := {"2L": 0, "2M": 0, "2N": 0, "2O": 0}
	for k in st_stats:
		var b := str(STAT_BATCH.get(str(k), ""))
		if b != "" and out.has(b):
			out[b] = int(out[b]) + int(st_stats[k])
	return out


static func on(s: XState = null) -> bool:
	if not ENABLED:
		return false
	return XTianqiRunewords.on(s)


static func batch_on(batch: String, s: XState = null) -> bool:
	if not on(s):
		return false
	match batch:
		"2L":
			return BATCH_2L
		"2M":
			return BATCH_2M
		"2N":
			return BATCH_2N
		"2O":
			return BATCH_2O
		_:
			return false


static func batch_of(sig: String) -> String:
	return str(SIG_BATCH.get(sig, ""))


static func sig_enabled(sig: String, s: XState = null) -> bool:
	if sig == "":
		return false
	var b := batch_of(sig)
	return b != "" and batch_on(b, s)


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


static func _sig_of_live(a, s: XState = null) -> String:
	if not (a is XActor):
		return ""
	var rec := XTianqiRunewords.active_of(a, s)
	return str(rec.get("signature", "")) if not rec.is_empty() else ""


## 读取本场已登记的某角色生效招牌（战内统一按开战快照，避免测例中途换装串扰，也贴合战斗内不可换装）
static func _holder_sig(logic, a) -> String:
	if not _active(logic) or not (a is XActor):
		return ""
	var st := _store(logic)
	var sig := str((st.get("actor_sig", {}) as Dictionary).get(a, ""))
	if sig == "" or not sig_enabled(sig, logic.state):
		return ""
	return sig


static func _has_sig(logic, a, sig: String) -> bool:
	return _holder_sig(logic, a) == sig


static func _boss_scale(target) -> float:
	if target is XEnemy and XTianqiElements.is_boss_enemy(target):
		return 0.5
	return 1.0


static func _is_dmg_skill(skill: Dictionary) -> bool:
	if skill.is_empty():
		return false
	return int((skill.get("damage", {}) as Dictionary).get("type", 0)) in [1, 2, 5, 6]


static func _refresh_enemy_param(e: XBattler, clamp_hp := false) -> void:
	if e == null:
		return
	var was_alive := e.is_alive()
	e.param_mark_dirty()
	e.param_refresh()
	if clamp_hp and was_alive and e.is_alive():
		e.hp = minf(e.hp, maxf(1.0, e.mhp))


## T1010 P2-3：捆仙绳命中首领后，按降速后的行动速度（幅度仍 −20%，不加数、不耗 RNG）同步后移 logic.next_order 中的位置，
## 让「行动速度 −20%，1 回合」切实影响下一回合出手顺序；本回合末 rope_boss_slow 到期清零，再下一回合恢复原速与原序。
static func _reposition_next_order_slow(logic, target: XBattler, old_agi: float, new_agi: float) -> void:
	if logic == null or not (logic is XBattleLogic) or target == null:
		return
	var first_idx: int = logic.next_order.find(target)
	if first_idx < 0:
		return
	var count: int = logic.next_order.count(target)
	var new_sp := new_agi
	if logic._speed.has(target):
		var cur_sp := float(logic._speed[target])
		if cur_sp == INF:
			return
		new_sp = cur_sp * (new_agi / old_agi) if old_agi > 0.0 else new_agi
	logic._speed[target] = new_sp
	var kept := []
	for b in logic.next_order:
		if not is_same(b, target):
			kept.append(b)
	var ins := mini(first_idx, kept.size())
	while ins < kept.size():
		var other: XBattler = kept[ins]
		var osp := float(logic._speed.get(other, other.agi))
		if osp >= new_sp:
			ins += 1
		else:
			break
	for _k in count:
		kept.insert(ins, target)
	logic.next_order = kept


static func _bump_stat(st: Dictionary, key: String, delta := 1) -> void:
	var stats_d: Dictionary = st.get("stats", {})
	stats_d[key] = int(stats_d.get(key, 0)) + delta
	st["stats"] = stats_d


## 测试／消融查询：读取本场触发计数
static func stats(logic) -> Dictionary:
	if not _active(logic):
		return {}
	return (_store(logic).get("stats", {}) as Dictionary).duplicate(true)


## 测试查询：读取本场内部状态只读视图
static func debug_state(logic) -> Dictionary:
	if not _active(logic):
		return {}
	return _store(logic)


# ---- 战前／静态规则钩子（2N：警觉防偷袭、机械之心穿板甲、捆仙绳技能） ----

## XPreempt.rates 钩子（2N 警觉）：全队有人以警觉为生效符文之语时，队伍不会被偷袭
static func no_ambush(s: XState) -> bool:
	if not batch_on("2N", s) or s == null:
		return false
	for m in s.battle_members():
		if _sig_of_live(m, s) == "no_ambush":
			return true
	return false


## XActor.can_equip 钩子（2N 机械之心）：生效符文之语为 wear_plate 时可穿戴非本职业防具类型（布/轻/板/副手）
static func allows_armor(a, item: Dictionary) -> bool:
	if not batch_on("2N") or not (a is XActor) or item.is_empty():
		return false
	if str(item.get("kind", "")) != "armor":
		return false
	if not WEAR_PLATE_ATYPES.has(int(item.get("atypeId", 0))):
		return false
	return _sig_of_live(a) == "wear_plate"


## 2N 捆仙绳虚拟战斗技能记录（纯机制：无伤害、0 耗、单体敌、每场限 1 次，不复用原版 5000+mat*50 高伤）
static func rope_skill() -> Dictionary:
	if _rope_cache.is_empty():
		var base := XDB.rec("Skills", 6243)
		var icon := int(base.get("iconIndex", 0)) if not base.is_empty() else 0
		var anim := int(base.get("animationId", 0)) if not base.is_empty() else 0
		_rope_cache = {
			"id": ROPE_SKILL_ID,
			"name": "捆仙绳",
			"iconIndex": icon,
			"description": "符文之语·捆仙绳：单体束缚目标 1 回合（对首领改为行动速度 −20%，1 回合；每场限 1 次）",
			"stypeId": 1,
			"scope": 1,
			"occasion": 1,
			"hitType": 0,
			"successRate": 100,
			"repeats": 1,
			"speed": 0,
			"mpCost": 0,
			"tpCost": 0,
			"tpGain": 0,
			"animationId": anim,
			"requiredWtypeId1": 0,
			"requiredWtypeId2": 0,
			"damage": {"type": 0, "elementId": 0, "formula": "0", "variance": 0, "critical": false},
			"effects": [],
			"meta": {},
			"note": "",
			"yepSeq": [],
			"_rw_rope": true,
		}
	return _rope_cache


static func is_rope_skill(skill: Dictionary) -> bool:
	return not skill.is_empty() and (bool(skill.get("_rw_rope", false)) or int(skill.get("id", 0)) == ROPE_SKILL_ID)


## XBattleLogic.battle_skills 钩子（2N 捆仙绳）
static func battle_skills(a) -> Array:
	if not batch_on("2N") or not (a is XActor):
		return []
	var logic = XAlienBattle.active_logic()
	if _active(logic) and logic.actors.has(a):
		return [rope_skill()] if _has_sig(logic, a, "grant_rope") else []
	if _sig_of_live(a) != "grant_rope":
		return []
	return [rope_skill()]


## XBattleLogic.can_use／_execute_body 钩子（2N 捆仙绳）：返回 true 表示拦截使用（每场严格限 1 次）
static func blocks_use(logic, a, skill: Dictionary) -> bool:
	var st_state: XState = logic.state if logic != null else null
	if not on(st_state) or not is_rope_skill(skill):
		return false
	if not batch_on("2N", st_state) or not (a is XActor):
		return true
	if _active(logic):
		if not _has_sig(logic, a, "grant_rope"):
			return true
		var used: Dictionary = _store(logic).get("rope_used", {})
		return int(used.get(a, 0)) >= 1
	return _sig_of_live(a) != "grant_rope"


# ---- 战斗生命周期：开战／回合开始／行动开始／命中／收尾／回合末／结束 ----

## XBattleLogic.setup 钩子：初始化本场数据并执行开战类（2L）与扉页翻牌（2O）
static func start(logic) -> Array:
	if logic != null and logic.has_meta(META_KEY):
		logic.remove_meta(META_KEY)
	if not on(logic.state if logic != null else null) or logic == null:
		return []
	var actor_sig := {}
	var entered_actors := {}
	var team_sigs := {}
	var sanctuary_holders := []
	var first_hit_ready := {}
	for a in logic.actors:
		if not (a is XActor):
			continue
		entered_actors[a] = true
		var rec := XTianqiRunewords.active_of(a, logic.state)
		if rec.is_empty():
			continue
		var sig := str(rec.get("signature", ""))
		if sig == "":
			continue
		actor_sig[a] = sig
		if bool(rec.get("team_unique", false)):
			if not team_sigs.has(sig):
				team_sigs[sig] = a
		if sig == "sanctuary":
			sanctuary_holders.append(a)
		if sig == "first_hit":
			first_hit_ready[a] = true

	var st := {
		"actor_sig": actor_sig,
		"entered_actors": entered_actors,
		"team_sigs": team_sigs,
		"sanctuary_holders": sanctuary_holders,
		"first_hit_ready": first_hit_ready,
		# 2L 状态
		"bind_foot": {},          # enemy -> true（战终）
		"expose_target": null,    # enemy
		"expose_turns": 0,
		"guard_soul_turns": 0,
		"opening_hex": false,
		"warcry": false,
		# 2M 状态
		"mire": {},               # enemy -> turns
		"dance_mp_turn": {},      # actor -> last_turn
		"oath": {},               # actor -> {param: 2|4, turns: int}
		"sunder": {},             # enemy -> {stacks: int, turns: int}
		"cripple_dots": {},       # enemy -> {state_id: actor}
		"siphon_enemy": {},       # enemy -> {turns: int, boss: bool}
		"siphon_actor": {},       # actor -> {turns: int, rate: float}
		"aegis": {},              # actor -> true
		"ledger_hold_sources": {},# actor -> {source: true}（坚不可摧持有者授予的账本盾来源）
		"native_shields": {},     # actor -> [{amount: float, from_hold: bool}]（原生护盾来源队列）
		"shield_broken_turn": {}, # actor -> turn
		"frost_stacks": {},       # enemy -> int (0..4)
		"frost_triggered": {},    # enemy -> true（每目标每场 1 次）
		"frost_freeze": {},       # enemy -> turns
		"frost_boss_slow": {},    # enemy -> turns
		"afterglow": {},          # actor -> {turns: int, fresh_turn: int}
		"divine_heal": {},        # actor -> turns
		# 2N 状态
		"rope_used": {},          # actor -> count
		"rope_cast_seq": -1,      # 本次合法施放捆仙绳的行动序号
		"rope_bind": {},          # enemy -> turns（普通敌冰封式束缚）
		"rope_boss_slow": {},     # enemy -> turns（首领 -20% 敏捷）
		# 2O 状态
		"bite": {},               # actor -> {target: XEnemy, stacks: int}
		"burial": {},             # enemy -> turns
		"burial_counted": {},     # enemy -> true（每个击倒只触发一次）
		"burial_pending": [],     # [{user, target}]（SEQ_KILLS 延迟击倒）
		"action_seq": 0,          # 行动序号（次段管控）
		"act_oath_rolled": {},    # actor -> action_seq
		"act_sunder_hit": {},     # "actor_id:enemy_idx" -> action_seq
		"act_siphon_rolled": {},  # "actor_id:enemy_idx" -> action_seq
		"act_frost_hit": {},      # "actor_id:enemy_idx" -> action_seq
		"act_bite_targets": [],   # 本行动打中的敌目标列表
		"act_bite_user": null,
		"counter_rolled": {},     # actor -> enemy action_seq
		"counter_turn_cnt": {},   # actor -> count（本回合反击次数，上限 2）
		"counter_crit_actor": null,
		"open_card_turns": 0,
		"turn_hit_by": {},        # enemy -> [actor...]（连携）
		"has_iron_oath": team_sigs.has("iron_oath"),
		"iron_oath_pending": null,
		"iron_oath_pending_turn": -1,
		"iron_oath_used": false,
		"iron_oath_doom_blocked": 0,
		"stats": {},
	}
	logic.set_meta(META_KEY, st)
	var logs := []

	# ---- 2L 开战效果 ----
	if batch_on("2L", logic.state):
		var foes := _alive_visible_enemies(logic)
		# #4 束缚（缚足）：每个持有者开战随机选 1 名存活敌人，敏捷 -15%（首领 -7.5%）至战终，不可驱散
		for a in logic.actors:
			if _has_sig(logic, a, "bind_foot") and not foes.is_empty():
				var idx: int = logic._rule().next_int_inclusive(0, foes.size() - 1, "rw_bind_foot")
				var target: XEnemy = foes[clampi(idx, 0, foes.size() - 1)]
				if not st.bind_foot.has(target):
					st.bind_foot[target] = true
					_refresh_enemy_param(target, false)
					_bump_stat(st, "bind_foot")
		# #8 强能（满仓）：开战 TP +30
		for a in logic.actors:
			if _has_sig(logic, a, "full_tp") and a.is_alive():
				if not XTianqiHorsemen.starved(a, "tp", 30.0):
					a.tp = minf(a.max_tp(), a.tp + 30.0)
					_bump_stat(st, "full_tp")
		# #17 洞悉破绽（破绽）：全队同名不叠，优先标首领，3 回合全队对其暴击 +10%
		if team_sigs.has("expose") and not foes.is_empty():
			var pick: XEnemy = null
			for e in foes:
				if XTianqiElements.is_boss_enemy(e):
					pick = e
					break
			if pick == null:
				pick = foes[0]
			st.expose_target = pick
			st.expose_turns = 3
			_bump_stat(st, "expose")
		# #20 守护之魂（守魂）：全队同名不叠，开战全队承伤 -8%，2 回合
		if team_sigs.has("guard_soul"):
			st.guard_soul_turns = 2
			_bump_stat(st, "guard_soul")
		# #28 施咒者（开局诅咒）：全队同名不叠，敌全体八项 -5%（首领 -2.5%）至战终，不可驱散
		if team_sigs.has("opening_hex"):
			st.opening_hex = true
			for e in logic.enemies:
				_refresh_enemy_param(e, true)
			_bump_stat(st, "opening_hex")
		# #29 战争呐喊（呐喊）：全队同名不叠，开战全队暴击 +8% 至战终
		if team_sigs.has("warcry"):
			st.warcry = true
			_bump_stat(st, "warcry")
		if not sanctuary_holders.is_empty():
			_bump_stat(st, "sanctuary_start")

	# ---- 2O 扉页（翻开）：全队同名不叠，开战翻开守层者／敌人弱点牌，3 回合内全队打弱点系 +10% ----
	if batch_on("2O", logic.state) and team_sigs.has("open_card"):
		st.open_card_turns = 3
		_bump_stat(st, "open_card")
		var foes := _alive_visible_enemies(logic)
		var focus: XEnemy = null
		for e in foes:
			if XTianqiElements.is_boss_enemy(e):
				focus = e
				break
		if focus == null and not foes.is_empty():
			focus = foes[0]
		if focus != null and XTianqiElements.deck_on(logic.state):
			var prof := XTianqiElements.enemy_profile(focus, logic, logic.state)
			logs.append({"type": "battle_text", "text": "【扉页·翻开】%s：%s" % [focus.display_name(), XTianqiElements.format_profile_line(prof)]})

	return logs


## XBattleLogic.tianqi_swap 钩子（T680 R1 P1-1）：助力换入时补建招牌快照，换上／换回／换将绝不重置一场一次计次
static func on_swap(logic, _out: XActor, h: XActor) -> void:
	if not _active(logic) or not (h is XActor):
		return
	var st := _store(logic)
	var entered: Dictionary = st.get("entered_actors", {})
	if bool(entered.get(h, false)):
		return  # 本场已进过场（换回）：快照与已消耗计次（first_hit_ready／rope_used／iron_oath_used）均保持不变
	entered[h] = true
	st.entered_actors = entered
	var rec := XTianqiRunewords.active_of(h, logic.state)
	if rec.is_empty():
		return
	var sig := str(rec.get("signature", ""))
	if sig == "":
		return
	st.actor_sig[h] = sig
	if bool(rec.get("team_unique", false)) and not st.team_sigs.has(sig):
		st.team_sigs[sig] = h
	if sig == "sanctuary" and not st.sanctuary_holders.has(h):
		st.sanctuary_holders.append(h)
	if sig == "first_hit" and not st.first_hit_ready.has(h):
		st.first_hit_ready[h] = true
	if sig == "iron_oath":
		st.has_iron_oath = true  # 若本场已用过（iron_oath_used==true），绝不重置


static func finish(logic) -> void:
	_explicit_shield_caster = null
	if logic != null and logic.has_meta(META_KEY):
		logic.remove_meta(META_KEY)


static func _alive_visible_enemies(logic) -> Array:
	var out := []
	if logic == null:
		return out
	for e in logic.enemies:
		if e is XEnemy and e.is_alive() and not e.hidden:
			out.append(e)
	return out


## XBattler.add_new_state(1) 钩子（2O 丹书铁券）：登记本场首位非死期倒下的队友
static func on_death(b) -> void:
	if not on() or not (b is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic) or not batch_on("2O", logic.state):
		return
	if not logic.actors.has(b):
		return
	var st := _store(logic)
	if not bool(st.get("has_iron_oath", false)) or bool(st.get("iron_oath_used", false)):
		return
	if st.get("iron_oath_pending") != null:
		return
	# 对死期无效（及各线禁复活）
	if _revive_blocked_by_doom(b):
		st.iron_oath_doom_blocked = int(st.get("iron_oath_doom_blocked", 0)) + 1
		_bump_stat(st, "iron_oath_doom_blocked")
		return
	st.iron_oath_pending = b
	st.iron_oath_pending_turn = int(logic.turn)


static func _revive_blocked_by_doom(a: XBattler) -> bool:
	if XTianqiQiyinEffects.doom_kill:
		return true
	if XTianqiHorsemen.blocks_revive(a) or XTianqiDeathAlien.blocks_revive(a):
		return true
	if XTianqiQiyinEffects.blocks_revive(a) or XTianqiBrand.blocks_revive(a):
		return true
	return false


## XBattleLogic._start_turn_body 钩子（排顺序之前）：
## 1) 2O 丹书铁券：首位倒下队友在下一回合开始以 15% 生命站起（全队每场限 1 次，对死期无效）
## 2) 清空本回合连携与反击计数
static func turn_begin(logic) -> Array:
	if not _active(logic):
		return []
	var st := _store(logic)
	st.turn_hit_by = {}
	st.counter_turn_cnt = {}
	var logs := []
	if batch_on("2O", logic.state) and bool(st.get("has_iron_oath", false)) and not bool(st.get("iron_oath_used", false)):
		var pend = st.get("iron_oath_pending")
		if pend != null and int(logic.turn) > int(st.get("iron_oath_pending_turn", -1)):
			st.iron_oath_pending = null
			st.iron_oath_pending_turn = -1
			if pend is XActor and logic.actors.has(pend) and pend.state_ids.has(DEATH_STATE):
				if _revive_blocked_by_doom(pend):
					st.iron_oath_doom_blocked = int(st.get("iron_oath_doom_blocked", 0)) + 1
					_bump_stat(st, "iron_oath_doom_blocked")
				else:
					pend.remove_state(DEATH_STATE)
					if not pend.state_ids.has(DEATH_STATE):
						pend.hp = maxf(1.0, floorf(pend.mhp * 0.15))
						st.iron_oath_used = true
						_bump_stat(st, "iron_oath_revive")
						logs.append({"type": "battle_text", "text": "【丹书铁券】%s 凭免死起身！" % pend.display_name()})
	return logs


## XBattleLogic._start_turn_body 钩子（排顺序之后）：2N 警觉首领战第 1 回合全队行动顺序提前（不增加行动次数）
static func start_turn(logic) -> void:
	if not _active(logic) or not batch_on("2N", logic.state):
		return
	if int(logic.turn) != 1:
		return
	var st := _store(logic)
	if not (st.get("team_sigs", {}) as Dictionary).has("no_ambush"):
		return
	var is_boss := false
	for e in logic.enemies:
		if e is XEnemy and not e.hidden and XTianqiElements.is_boss_enemy(e):
			is_boss = true
			break
	if not is_boss:
		return
	var party_part := []
	var other_part := []
	for b in logic.current_order:
		if b is XActor:
			party_part.append(b)
		else:
			other_part.append(b)
	logic.current_order = party_part + other_part
	_bump_stat(st, "no_ambush_boss_first")


## XBattleLogic._execute_body 钩子（2O 破晓）：主动普攻改为敌方全体神圣 60%（反击不改）
static func project_skill(logic, u: XBattler, skill: Dictionary) -> Dictionary:
	if not _active(logic) or not batch_on("2O", logic.state):
		return skill
	if not (u is XActor) or skill.is_empty() or XTianqiSkills.counter_depth > 0:
		return skill
	if not _has_sig(logic, u, "draw_sword") or not u.is_attack(skill):
		return skill
	var copy := skill.duplicate(false)
	var dmg: Dictionary = (skill.get("damage", {}) as Dictionary).duplicate(true)
	dmg["elementId"] = HOLY_ELEMENT_ID
	copy["damage"] = dmg
	copy["scope"] = 2
	copy["repeats"] = 1
	copy["_rw_draw_sword"] = true
	_bump_stat(_store(logic), "draw_sword")
	return XTianqiAttackLine.dawn(copy)  # T863：替换过的普攻压成一段，不带秘籍的 3 倍和招内多段


## 这个人的主动普攻会不会被「破晓」改成一段（XTianqiAttackLine 估伤、面板用；没在战斗里看身上的）
static func dawn_worn(logic, a) -> bool:
	if logic != null:
		return batch_on("2O", logic.state) and _has_sig(logic, a, "draw_sword")
	return batch_on("2O") and str(XTianqiRunewords.active_of(a, XState.current).get("signature", "")) == "draw_sword"


## XBattleLogic._execute_body 钩子（次段管控）：破晓拔剑全体普攻严格 1 段
static func cap_repeats(u: XBattler, skill: Dictionary, times: int) -> int:
	if not on() or not BATCH_2O or not (u is XActor) or skill.is_empty():
		return times
	if bool(skill.get("_rw_draw_sword", false)):
		return 1
	return times


## XBattleLogic._execute_body 钩子：开行动序号（次段管控）、记捆仙绳本场消耗、重置本行动致密目标集
static func begin_action(logic, u: XBattler, skill: Dictionary) -> void:
	if not _active(logic):
		return
	var st := _store(logic)
	st.action_seq = int(st.get("action_seq", 0)) + 1
	st.act_bite_targets = []
	st.act_bite_user = u if (u is XActor and _has_sig(logic, u, "bite")) else null
	st.rope_cast_seq = -1
	if batch_on("2N", logic.state) and u is XActor and is_rope_skill(skill):
		if _has_sig(logic, u, "grant_rope"):
			var used: Dictionary = st.get("rope_used", {})
			if int(used.get(u, 0)) < 1:
				used[u] = int(used.get(u, 0)) + 1
				st.rope_used = used
				st.rope_cast_seq = int(st.action_seq)
				_bump_stat(st, "grant_rope_cast")


## XBattleLogic.apply 末尾钩子：命中／治疗触发类（2M）＋捆仙绳束缚（2N）＋致密／入殓师／连携记账（2O）
static func after_apply(logic, u: XBattler, skill: Dictionary, t: XBattler, r: Dictionary) -> void:
	if not _active(logic) or u == null or t == null or skill.is_empty():
		return
	if XTianqiLedger.is_recast(logic):
		return  # T826 R1：再释放窗口不触发符文之语击杀追加（入殓师下葬）及额外命中钩子
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	var st := _store(logic)
	var seq := int(st.get("action_seq", 0))
	var sig := _holder_sig(logic, u)
	var is_foe := (u is XActor) and (t is XEnemy)
	var is_ally := (u is XActor) and (t is XActor)
	var dmg_skill := _is_dmg_skill(skill)
	var immune := XTianqiElements.immune_hit(logic, u, skill, t, r)

	var tail := XTianqiAttackLine.is_tail(logic)  # T977：尾击只认击倒
	# 2O 连携记账：任何我方角色有效命中敌人即登记本回合打过该目标
	if not tail and batch_on("2O", logic.state) and is_foe and dmg_skill and not immune:
		var th: Dictionary = st.get("turn_hit_by", {})
		var arr: Array = th.get(t, [])
		if not arr.has(u):
			arr.append(u)
			th[t] = arr
			st.turn_hit_by = th

	# 2O 致密（咬住）：记录本行动命中的敌人目标（在 end_action 按行动叠 1 层或换目标清零）
	if not tail and batch_on("2O", logic.state) and is_foe and dmg_skill and not immune and sig == "bite":
		var bt: Array = st.get("act_bite_targets", [])
		if not bt.has(t):
			bt.append(t)
			st.act_bite_targets = bt

	# 2O 入殓师（下葬）：自己打倒敌人（即时倒下或动作序列 immortal 0 血延迟倒下）
	if batch_on("2O", logic.state) and is_foe and sig == "burial":
		if t.is_dead() and not st.burial_counted.has(t):
			_trigger_burial(logic, st, t)
		elif t.immortal and t.hp <= 0.0 and not st.burial_counted.has(t):
			var pend: Array = st.get("burial_pending", [])
			pend.append({"user": u, "target": t})
			st.burial_pending = pend

	if tail:
		return

	# 2N 捆仙绳：命中单体束缚 1 回合（普通敌无法行动 1 回合；首领行动速度 -20%、1 回合，并同步重排下回合出手顺序；仅合法首放生效）
	if batch_on("2N", logic.state) and is_foe and is_rope_skill(skill) and t.is_alive() and int(st.get("rope_cast_seq", -1)) == seq:
		if XTianqiElements.is_boss_enemy(t):
			var old_agi := float(t.agi)
			st.rope_boss_slow[t] = 1
			_refresh_enemy_param(t, false)
			_reposition_next_order_slow(logic, t, old_agi, float(t.agi))
			_bump_stat(st, "grant_rope_boss")
		else:
			st.rope_bind[t] = 1
			_bump_stat(st, "grant_rope_bind")

	# ---- 2M 命中／治疗状态类 ----
	if not batch_on("2M", logic.state):
		return

	# #5 泥泞（陷泥）：全体技命中敌人敏捷 -8%（首领 -4%），2 回合刷新不叠
	if sig == "mire" and is_foe and dmg_skill and not immune and t.is_alive() and XTianqiRunewords.matches_skill("aoe", skill, u):
		st.mire[t] = 2
		_refresh_enemy_param(t, false)
		_bump_stat(st, "mire")

	# #9 喜悦之舞（借舞回气）：每回合首次给队友治疗或加增益时自回 3% 最大魔法
	if sig == "dance_mp" and is_ally and u.is_alive():
		var is_teammate: bool = (not is_same(t, u)) or (logic.alive(logic.actors).size() <= 1)
		if is_teammate and int(st.dance_mp_turn.get(u, -1)) != int(logic.turn) and _is_heal_or_buff(skill, r, u):
			st.dance_mp_turn[u] = int(logic.turn)
			var gain := floorf(u.mmp * 0.03)
			if gain > 0.0 and not XTianqiHorsemen.starved(u, "mp", gain):
				u.mp = minf(u.mmp, u.mp + gain)
				_bump_stat(st, "dance_mp")

	# #13 十字军（起誓）：造成正生命伤害时 33% 得较高攻 +10%，3 回合（每行动限判 1 次）
	if sig == "oath" and is_foe and (float(r.get("hp", 0.0)) > 0.0 or float(r.get("record_hp", 0.0)) > 0.0) and u.is_alive():
		if int(st.act_oath_rolled.get(u, -1)) != seq:
			st.act_oath_rolled[u] = seq
			if logic._float("rw_oath") < 0.33:
				# 比较时先清已有 oath 避免自激循环
				st.oath.erase(u)
				u.param_mark_dirty()
				var pid := 2 if u.atk >= u.mat else 4
				st.oath[u] = {"param": pid, "turns": 3}
				u.param_mark_dirty()
				u.param_refresh()
				_bump_stat(st, "oath")

	# #14 破碎（碎甲）：命中敌每行动对同目标限叠 1 层（上限 5 层，3 回合刷新），物防 -2%/层（首领 -1%）
	if sig == "sunder" and is_foe and dmg_skill and not immune and t.is_alive():
		var pair_k := _pair_key(u, t, logic)
		if int(st.act_sunder_hit.get(pair_k, -1)) != seq:
			st.act_sunder_hit[pair_k] = seq
			var cur: Dictionary = st.sunder.get(t, {"stacks": 0, "turns": 0})
			cur["stacks"] = mini(5, int(cur.get("stacks", 0)) + 1)
			cur["turns"] = 3
			st.sunder[t] = cur
			_refresh_enemy_param(t, false)
			_bump_stat(st, "sunder")

	# #15 致残之毒（致残）：记录由自己挂上的 DoT 状态
	if sig == "cripple" and is_foe and t.is_alive():
		var is_dot_sk := XTianqiRunewords.matches_skill("dot", skill)
		for sid in r.get("added", []):
			var id := int(sid)
			if _is_dot_state(id) or (is_dot_sk and XSmartAI.harmful_state(id)):
				var dm: Dictionary = st.cripple_dots.get(t, {})
				dm[id] = u
				st.cripple_dots[t] = dm
				_refresh_enemy_param(t, false)
				_bump_stat(st, "cripple")

	# #16 修罗斩（夺力）：命中敌 20% 吸取双攻 5%（首领 2.5%），3 回合不叠（每行动同目标限判 1 次）
	if sig == "siphon" and is_foe and dmg_skill and not immune and t.is_alive() and u.is_alive():
		var pair_k := _pair_key(u, t, logic)
		if int(st.act_siphon_rolled.get(pair_k, -1)) != seq:
			st.act_siphon_rolled[pair_k] = seq
			if logic._float("rw_siphon") < 0.20:
				var boss := XTianqiElements.is_boss_enemy(t)
				var rate := 0.025 if boss else 0.05
				st.siphon_enemy[t] = {"turns": 3, "boss": boss}
				st.siphon_actor[u] = {"turns": 3, "rate": rate}
				_refresh_enemy_param(t, false)
				u.param_mark_dirty()
				u.param_refresh()
				_bump_stat(st, "siphon")

	# #19 天使庇护（庇护）：治疗友方给 1 层庇护（不叠），下次受击 -30%
	if sig == "aegis" and is_ally and t.is_alive() and _is_heal_hit(skill, r, u):
		st.aegis[t] = true
		_bump_stat(st, "aegis")

	# #26 冻血（冻血）：命中敌每行动同目标限叠 1 层（敏捷 -3%/层，首领 -1.5%），满 5 层冰封 1 回合（每目标每场限 1 次；首领改敏捷 -20%，2 回合）
	if sig == "frost_blood" and is_foe and dmg_skill and not immune and t.is_alive():
		var pair_k := _pair_key(u, t, logic)
		if int(st.act_frost_hit.get(pair_k, -1)) != seq:
			st.act_frost_hit[pair_k] = seq
			var stacks := int(st.frost_stacks.get(t, 0)) + 1
			if stacks >= 5:
				if not bool(st.frost_triggered.get(t, false)):
					st.frost_stacks[t] = 0
					st.frost_triggered[t] = true
					if XTianqiElements.is_boss_enemy(t):
						st.frost_boss_slow[t] = 2
						_bump_stat(st, "frost_boss_slow")
					else:
						st.frost_freeze[t] = 1
						_bump_stat(st, "frost_freeze")
				else:
					# 本场已触发过 1 次，维持最高 4 层不再二次冰封
					st.frost_stacks[t] = 4
			else:
				st.frost_stacks[t] = stacks
				_bump_stat(st, "frost_stack")
			_refresh_enemy_param(t, false)

	# #33 治疗之神（神明疗愈）：治疗友方给目标伤害 +8%，3 回合（全伤池，不叠）
	if sig == "divine_heal" and is_ally and t.is_alive() and _is_heal_hit(skill, r, u):
		st.divine_heal[t] = 3
		_bump_stat(st, "divine_heal")


static func _pair_key(u: XBattler, t: XBattler, logic) -> String:
	var uid: int = int((u as XActor).actor_id) if u is XActor else -1
	var tid: int = int(logic.enemies.find(t)) if logic != null else -1
	return "%d:%d" % [uid, tid]


static func _is_heal_hit(skill: Dictionary, r: Dictionary, actor = null) -> bool:
	if float(r.get("hp", 0.0)) < 0.0:
		return true
	if XTianqiRunewords.matches_skill("heal", skill, actor):
		return true
	return false


static func _is_heal_or_buff(skill: Dictionary, r: Dictionary, actor = null) -> bool:
	if _is_heal_hit(skill, r, actor):
		return true
	var scope := int(skill.get("scope", 0))
	if not (scope in [7, 8, 9, 10, 11]):
		return false
	for sid in r.get("added", []):
		if not XSmartAI.harmful_state(int(sid)):
			return true
	for eff in skill.get("effects", []):
		if eff is Dictionary and int(eff.get("code", 0)) in [11, 31]:
			return true
	if XTianqiRunewords.matches_skill("shield", skill):
		return true
	return false


static func _is_dot_state(sid: int) -> bool:
	if sid == XTianqiElementEffects.ST_BURN or sid == XTianqiElementEffects.ST_PARASITE:
		return true
	var rec := XDB.rec("States", sid)
	if rec.is_empty():
		return false
	for tr in rec.get("traits", []):
		if tr is Dictionary and int(tr.get("code", 0)) == 22 and int(tr.get("dataId", 0)) == 7 and float(tr.get("value", 0.0)) < 0.0:
			return true
	var ext = rec.get("extDot")
	if ext is Dictionary and not (ext as Dictionary).is_empty():
		return true
	var note := str(rec.get("note", ""))
	if note.contains("<ExtDot") or note.contains("Custom Regenerate Effect"):
		return true
	return false


static func _trigger_burial(logic, st: Dictionary, dead_enemy: XBattler) -> void:
	st.burial_counted[dead_enemy] = true
	var others := []
	for e in logic.enemies:
		if e is XEnemy and e.is_alive() and not e.hidden and not is_same(e, dead_enemy):
			others.append(e)
	if others.is_empty():
		return
	var pick: XEnemy = others[0]
	if others.size() > 1:
		var idx: int = logic._rule().next_int_inclusive(0, others.size() - 1, "rw_burial")
		pick = others[clampi(idx, 0, others.size() - 1)]
	st.burial[pick] = 3
	_refresh_enemy_param(pick, true)
	_bump_stat(st, "burial")


## XBattleLogic 行动结束钩子：2M 卓越（余威）、2O 致密（咬住按行动叠层／换目标清零）、2O 入殓师（序列延迟击倒）
static func end_action(logic, u: XBattler, skill) -> Array:
	if not _active(logic):
		return []
	var st := _store(logic)
	# 2O 入殓师：复核动作序列中挂 immortal 0 血的目标，确认此刻真正倒下才触发
	if batch_on("2O", logic.state) and not (st.get("burial_pending", []) as Array).is_empty():
		var pend: Array = st.burial_pending
		st.burial_pending = []
		for item in pend:
			var tgt: XBattler = item.get("target")
			if tgt != null and tgt.is_dead() and not st.burial_counted.has(tgt):
				_trigger_burial(logic, st, tgt)

	if not (u is XActor) or not (skill is Dictionary) or (skill as Dictionary).is_empty():
		return []

	# 2O 致密（咬住）：按行动结算叠层或换目标清零
	if batch_on("2O", logic.state) and is_same(st.get("act_bite_user"), u):
		var targets: Array = st.get("act_bite_targets", [])
		st.act_bite_targets = []
		st.act_bite_user = null
		if not targets.is_empty():
			var cur: Dictionary = st.bite.get(u, {})
			var prev_t = cur.get("target")
			if targets.size() == 1:
				var only_t = targets[0]
				if prev_t != null and is_same(prev_t, only_t):
					cur["stacks"] = mini(5, int(cur.get("stacks", 0)) + 1)
				else:
					cur = {"target": only_t, "stacks": 1}
				st.bite[u] = cur
				_bump_stat(st, "bite_stack")
			else:
				# 全体技命中多目标，换到最后一个目标重新从 1 层起算（不跨目标沿用旧叠层）
				st.bite[u] = {"target": targets[-1], "stacks": 1}

	# 2M 卓越（余威）：放完天技之后 3 回合自身伤害 +10%（全伤池；T897：不提伤害，治疗／复活／辅助天技也算）
	if batch_on("2M", logic.state) and _has_sig(logic, u, "afterglow") and u.is_alive() and XTianqiRunewords.matches_cast_tier("tianji", skill, u):
		st.afterglow[u] = {"turns": 3, "fresh_turn": int(logic.turn)}
		_bump_stat(st, "afterglow")

	return []


## XBattleLogic.end_turn 钩子：递减并清除到期效果，刷新受影响单位的能力值缓存
static func end_turn(logic) -> void:
	if not _active(logic):
		return
	var st := _store(logic)
	var dirty_units := []
	# 2L 限时
	if int(st.get("expose_turns", 0)) > 0:
		st.expose_turns = int(st.expose_turns) - 1
		if int(st.expose_turns) <= 0:
			st.expose_target = null
	if int(st.get("guard_soul_turns", 0)) > 0:
		st.guard_soul_turns = int(st.guard_soul_turns) - 1
	# 2O 扉页限时
	if int(st.get("open_card_turns", 0)) > 0:
		st.open_card_turns = int(st.open_card_turns) - 1
	# 2M 盾碎不倒本回合有效，回合末清空
	st.shield_broken_turn = {}
	# 简单 enemy/actor -> turns 字典递减
	for key in ["mire", "burial", "divine_heal", "frost_freeze", "frost_boss_slow", "rope_bind", "rope_boss_slow"]:
		var d: Dictionary = st.get(key, {})
		for b in d.keys():
			var nv := int(d[b]) - 1
			if nv <= 0:
				d.erase(b)
				if not dirty_units.has(b):
					dirty_units.append(b)
			else:
				d[b] = nv
		st[key] = d
	# 2M 十字军 oath
	for a in st.oath.keys():
		var rec: Dictionary = st.oath[a]
		var nv := int(rec.get("turns", 0)) - 1
		if nv <= 0:
			st.oath.erase(a)
			if not dirty_units.has(a):
				dirty_units.append(a)
		else:
			rec["turns"] = nv
	# 2M 碎甲 sunder
	for e in st.sunder.keys():
		var rec: Dictionary = st.sunder[e]
		var nv := int(rec.get("turns", 0)) - 1
		if nv <= 0:
			st.sunder.erase(e)
			if not dirty_units.has(e):
				dirty_units.append(e)
		else:
			rec["turns"] = nv
	# 2M 夺力 siphon
	for e in st.siphon_enemy.keys():
		var rec: Dictionary = st.siphon_enemy[e]
		var nv := int(rec.get("turns", 0)) - 1
		if nv <= 0:
			st.siphon_enemy.erase(e)
			if not dirty_units.has(e):
				dirty_units.append(e)
		else:
			rec["turns"] = nv
	for a in st.siphon_actor.keys():
		var rec: Dictionary = st.siphon_actor[a]
		var nv := int(rec.get("turns", 0)) - 1
		if nv <= 0:
			st.siphon_actor.erase(a)
			if not dirty_units.has(a):
				dirty_units.append(a)
		else:
			rec["turns"] = nv
	# 2M 卓越 afterglow（放完大招当回合末不扣，后续 3 个完整回合生效）
	for a in st.afterglow.keys():
		var rec: Dictionary = st.afterglow[a]
		if int(rec.get("fresh_turn", -1)) == int(logic.turn):
			rec["fresh_turn"] = -1
			continue
		var nv := int(rec.get("turns", 0)) - 1
		if nv <= 0:
			st.afterglow.erase(a)
		else:
			rec["turns"] = nv
	# 清理已失效的致残 DoT 记录
	for e in st.cripple_dots.keys():
		var dm: Dictionary = st.cripple_dots[e]
		for sid in dm.keys():
			if not (e is XBattler) or not (e as XBattler).state_ids.has(int(sid)):
				dm.erase(sid)
		if dm.is_empty():
			st.cripple_dots.erase(e)
			if not dirty_units.has(e):
				dirty_units.append(e)
	for b in dirty_units:
		if b is XBattler:
			(b as XBattler).param_mark_dirty()
			(b as XBattler).param_refresh()


# ---- 护盾追踪钩子（2M 坚不可摧：盾碎不倒，T680 R1 P2-1 按来源判击破＋清理到期／撤销） ----

static func _trigger_shield_hold(logic, st: Dictionary, target: XActor) -> void:
	st.shield_broken_turn[target] = int(logic.turn)
	_bump_stat(st, "shield_hold")


static func _resolve_ledger_caster(logic, owner: int):
	if owner > 0 and logic != null:
		for a in logic.actors:
			if a is XActor and int((a as XActor).actor_id) == owner:
				return a
		if logic.state != null:
			var sa = logic.state.actor(owner)
			if sa is XActor:
				return sa
	return XImportedBalance.acting_battler()


## XShieldLedger.grant 钩子：按 (target, source) 记录该期限盾是否来自坚不可摧持有者
static func on_ledger_shield_granted(owner: int, target, source: String) -> void:
	if not on() or not BATCH_2M or source == "" or not (target is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic) or not batch_on("2M", logic.state):
		return
	var st := _store(logic)
	var caster = _resolve_ledger_caster(logic, owner)
	var is_hold: bool = (caster is XActor) and _has_sig(logic, caster, "shield_hold")
	var srcs: Dictionary = st.ledger_hold_sources.get(target, {})
	if is_hold:
		srcs[source] = true
		st.ledger_hold_sources[target] = srcs
	elif srcs.has(source):
		srcs.erase(source)
		if srcs.is_empty():
			st.ledger_hold_sources.erase(target)


## XShieldLedger.absorb 钩子：某来源期限盾被伤害击破（归 0）时，仅当该来源来自坚不可摧持有者才触发本回合承伤 -20%
static func on_ledger_shield_broken(target, source: String) -> void:
	if XTianqiRelicFx.quiet_shield:
		on_ledger_shield_removed(target, source)
		return
	if not on() or not BATCH_2M or source == "" or not (target is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic) or not batch_on("2M", logic.state):
		return
	var st := _store(logic)
	var srcs: Dictionary = st.ledger_hold_sources.get(target, {})
	if not bool(srcs.get(source, false)):
		return
	srcs.erase(source)
	if srcs.is_empty():
		st.ledger_hold_sources.erase(target)
	_trigger_shield_hold(logic, st, target)


## XShieldLedger.revoke／revoke_owner／round_end 钩子：期限盾撤销、自然到期或衰减归零时清除记录，绝不触发击破
static func on_ledger_shield_removed(target, source: String) -> void:
	if not on() or source == "" or not (target is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic):
		return
	var st := _store(logic)
	var srcs: Dictionary = st.ledger_hold_sources.get(target, {})
	if srcs.has(source):
		srcs.erase(source)
		if srcs.is_empty():
			st.ledger_hold_sources.erase(target)


## XShieldLedger.clear 钩子：清空目标全部期限盾来源记录
static func on_ledger_shield_cleared(target) -> void:
	if not on() or not (target is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic):
		return
	_store(logic).ledger_hold_sources.erase(target)


static func _native_queue_sum(q: Array) -> float:
	var total := 0.0
	for seg in q:
		total += float((seg as Dictionary).get("amount", 0.0))
	return total


static func _trim_native_queue(q: Array, amount: float) -> void:
	var left := amount
	while left > 1e-4 and not q.is_empty():
		var seg: Dictionary = q[0]
		var amt := float(seg.get("amount", 0.0))
		if amt <= left + 1e-4:
			left = maxf(0.0, left - amt)
			q.pop_front()
		else:
			seg["amount"] = amt - left
			left = 0.0


## XBattler.add_shield 正增量钩子：按施放者记录原生护盾分段队列
static func on_native_shield_added(target, delta: float) -> void:
	if not on() or not BATCH_2M or delta <= 0.0 or not (target is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic) or not batch_on("2M", logic.state):
		return
	var st := _store(logic)
	var caster = _explicit_shield_caster if _explicit_shield_caster != null else XImportedBalance.acting_battler()
	var from_hold: bool = (caster is XActor) and _has_sig(logic, caster, "shield_hold")
	var q: Array = st.native_shields.get(target, [])
	var prev_total := maxf(0.0, float((target as XActor).shield) - delta)
	var q_sum := _native_queue_sum(q)
	if q_sum < prev_total - 1e-4:
		q.append({"amount": prev_total - q_sum, "from_hold": false})
	elif q_sum > prev_total + 1e-4:
		_trim_native_queue(q, q_sum - prev_total)
	q.append({"amount": delta, "from_hold": from_hold})
	st.native_shields[target] = q


## XBattler.absorb_shield 钩子：按分段队列 FIFO 扣除原生护盾，任意来自坚不可摧持有者的段被打穿即触发本回合承伤 -20%（即使尚有别来源护盾）
static func on_native_shield_absorbed(target, absorb: float, shield_after: float) -> void:
	if XTianqiRelicFx.quiet_shield:  # T1028 水晶花自扣：同撤销，只减不算击破
		on_native_shield_revoked(target, absorb, shield_after)
		return
	if not on() or not BATCH_2M or absorb <= 0.0 or not (target is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic) or not batch_on("2M", logic.state):
		return
	var st := _store(logic)
	var q: Array = st.native_shields.get(target, [])
	if q.is_empty():
		return
	var before_total := shield_after + absorb
	var q_sum := _native_queue_sum(q)
	if q_sum > before_total + 1e-4:
		_trim_native_queue(q, q_sum - before_total)
	elif q_sum < before_total - 1e-4:
		q.push_front({"amount": before_total - q_sum, "from_hold": false})
	var left := absorb
	var broke_hold := false
	while left > 1e-4 and not q.is_empty():
		var seg: Dictionary = q[0]
		var amt := float(seg.get("amount", 0.0))
		if amt <= left + 1e-4:
			left = maxf(0.0, left - amt)
			q.pop_front()
			if bool(seg.get("from_hold", false)):
				broke_hold = true
		else:
			seg["amount"] = amt - left
			left = 0.0
	if shield_after <= 1e-4:
		for seg in q:
			if bool((seg as Dictionary).get("from_hold", false)):
				broke_hold = true
		q.clear()
	if q.is_empty():
		st.native_shields.erase(target)
	else:
		st.native_shields[target] = q
	if broke_hold:
		_trigger_shield_hold(logic, st, target)


## XBattler.add_shield 负增量（撤销／自消耗）钩子：静默扣减队列，绝不触发击破
static func on_native_shield_revoked(target, delta: float, shield_after: float) -> void:
	if not on() or delta <= 0.0 or not (target is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic):
		return
	var st := _store(logic)
	var q: Array = st.native_shields.get(target, [])
	if q.is_empty():
		return
	if shield_after <= 1e-4:
		st.native_shields.erase(target)
		return
	_trim_native_queue(q, delta)
	if q.is_empty():
		st.native_shields.erase(target)
	else:
		st.native_shields[target] = q


## XBattler.decay_shield 自然衰减钩子：按剩余比例同步衰减，归零清除，绝不触发击破
static func on_native_shield_decayed(target, shield_after: float) -> void:
	if not on() or not (target is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic):
		return
	var st := _store(logic)
	var q: Array = st.native_shields.get(target, [])
	if q.is_empty():
		return
	if shield_after <= 1e-4:
		st.native_shields.erase(target)
		return
	var q_sum := _native_queue_sum(q)
	if q_sum <= 1e-4:
		st.native_shields.erase(target)
		return
	var ratio := shield_after / q_sum
	var keep := []
	for seg in q:
		var nv := float((seg as Dictionary).get("amount", 0.0)) * ratio
		if nv > 1e-4:
			seg["amount"] = nv
			keep.append(seg)
	if keep.is_empty():
		st.native_shields.erase(target)
	else:
		st.native_shields[target] = keep


## 兼容入口：若外部先裸调 target.add_shield 后再手动补记施放者，将末段标记为来自该施放者
static func on_shield_granted(caster, target) -> void:
	if not on() or not BATCH_2M or caster == null or not (target is XActor):
		return
	var logic = XAlienBattle.active_logic()
	if not _active(logic) or not (caster is XActor):
		return
	if not _has_sig(logic, caster, "shield_hold"):
		return
	var st := _store(logic)
	var q: Array = st.native_shields.get(target, [])
	if not q.is_empty():
		(q[-1] as Dictionary)["from_hold"] = true
		st.native_shields[target] = q
	elif float((target as XActor).shield) > 0.0:
		st.native_shields[target] = [{"amount": float((target as XActor).shield), "from_hold": true}]


# ---- 伤害计算钩子（damage.gd：全伤池条件增伤、抗性穿透、出伤/承伤缩减） ----

## XDamage._calculate 钩子：条件增伤全部进全伤池 normalAdd（不新开乘区）
static func normal_add(a, b, item: Dictionary, options: Dictionary = {}) -> float:
	if not on() or not (a is XActor) or not (b is XEnemy):
		return 0.0
	if not _is_dmg_skill(item):
		return 0.0
	var logic = _logic(options)
	if not _active(logic):
		return 0.0
	var st := _store(logic)
	var add := 0.0
	var sig := _holder_sig(logic, a)
	var live := _is_live_eval(options)
	# 2O 致密（咬住）：连续打同目标每层 +3%（上限 5 层 +15%）
	if batch_on("2O", logic.state) and sig == "bite":
		var rec: Dictionary = st.bite.get(a, {})
		if rec.get("target") != null and is_same(rec.get("target"), b):
			var stacks := clampi(int(rec.get("stacks", 0)), 0, 5)
			if stacks > 0:
				add += 0.03 * float(stacks)
				if live:
					_bump_stat(st, "bite_eval")
	# 2N 鹰眼（不脱靶）：目标有闪避类增益时 +10%
	if batch_on("2N", logic.state) and sig == "true_sight" and _has_evade_buff(b):
		add += 0.10
		if live:
			_bump_stat(st, "true_sight_eval")
	# 2M 卓越（余威）：大招后 3 回合 +10%
	if batch_on("2M", logic.state) and st.afterglow.has(a) and int((st.afterglow[a] as Dictionary).get("turns", 0)) > 0:
		add += 0.10
		if live:
			_bump_stat(st, "afterglow_eval")
	# 2M 治疗之神（神明疗愈）：受治疗后 3 回合 +8%
	if batch_on("2M", logic.state) and int(st.divine_heal.get(a, 0)) > 0:
		add += 0.08
		if live:
			_bump_stat(st, "divine_heal_eval")
	# 2O 疾风骤雨（连携）：本回合已有队友打过同目标时 +10%
	if batch_on("2O", logic.state) and sig == "chain_hit":
		var hitters: Array = st.turn_hit_by.get(b, [])
		for h in hitters:
			if not is_same(h, a):
				add += 0.10
				if live:
					_bump_stat(st, "chain_hit_eval")
				break
	# 2O 一叶障目（赌一把）：命中时伤害 +25%（代价：item_hit -20%）
	if batch_on("2O", logic.state) and sig == "gamble":
		add += 0.25
		if live:
			_bump_stat(st, "gamble_eval")
	return add


## XDamage._calculate 候选循环内钩子（2O 扉页）：3 回合内全队打弱点系进全伤池 +10%
static func open_card_add(a, b, tq_kind: String, resistance: float, options: Dictionary = {}) -> float:
	if not on() or not BATCH_2O or not (a is XActor) or not (b is XEnemy):
		return 0.0
	var logic = _logic(options)
	if not _active(logic):
		return 0.0
	var st := _store(logic)
	if int(st.get("open_card_turns", 0)) <= 0:
		return 0.0
	var is_weak := (tq_kind in ["weak", "converted_weak"]) or (tq_kind == "" and resistance > 1.0)
	if is_weak and _is_live_eval(options):
		_bump_stat(st, "open_card_eval")
	return 0.10 if is_weak else 0.0


static func _has_evade_buff(b: XBattler) -> bool:
	if b == null:
		return false
	for s in b.states():
		if not (s is Dictionary):
			continue
		for tr in s.get("traits", []):
			if tr is Dictionary and int(tr.get("code", 0)) == 22 and int(tr.get("dataId", 0)) in [1, 4] and float(tr.get("value", 0.0)) > 0.0:
				return true
		var nm := str(s.get("name", ""))
		if nm.contains("闪避") or nm.contains("躲避"):
			return true
	return false


## XDamage._calculate 钩子（2N 祭礼）：打敌抗性系（0 < rate < 1）无视 10% 抗性（不穿免疫 0.0）
static func apply_ritual(a, resistance: float, _tq_kind := "", options: Dictionary = {}) -> float:
	if not on() or not BATCH_2N or not (a is XActor):
		return resistance
	var logic = _logic(options)
	var active_lg := _active(logic)
	var has_r := _has_sig(logic, a, "ritual") if active_lg else (_sig_of_live(a) == "ritual")
	if not has_r:
		return resistance
	var live := active_lg and _is_live_eval(options)
	if live:
		_bump_stat(_store(logic), "ritual_check")
	if resistance <= 0.0 or resistance >= 1.0:
		return resistance
	if live:
		_bump_stat(_store(logic), "ritual_pierce")
	return minf(1.0, resistance + 0.10)


## XDamage._calculate 钩子：出伤缩减（≤ 1.0：2L 石心第 1 回合 ×0.50；2O 破晓全体普攻 ×0.60）
static func out_mult(a, item: Dictionary, options: Dictionary = {}) -> float:
	if not on() or not (a is XActor):
		return 1.0
	var logic = _logic(options)
	if not _active(logic):
		return 1.0
	var m := 1.0
	if batch_on("2L", logic.state) and int(logic.turn) == 1 and _has_sig(logic, a, "stone_heart"):
		m *= 0.50
		if _is_live_eval(options):
			_bump_stat(_store(logic), "stone_heart_eval")
	if batch_on("2O", logic.state) and bool(item.get("_rw_draw_sword", false)):
		m *= 0.60
	return m


## XDamage._calculate 钩子：承伤减免（2L 守护之魂 -8%、庇护阵 -5%、石心第 1 回合 -60%；2M 盾碎不倒本回合 -20%；真伤不减）
static func taken_mult(b, kind: String, options: Dictionary = {}) -> float:
	if not on() or not (b is XActor) or kind == "true":
		return 1.0
	var logic = _logic(options)
	if not _active(logic):
		return 1.0
	var st := _store(logic)
	var m := 1.0
	var live := _is_live_eval(options)
	if batch_on("2L", logic.state):
		if int(st.get("guard_soul_turns", 0)) > 0:
			m *= 0.92
			if live:
				_bump_stat(st, "guard_soul_eval")
		var sanc_alive := false
		for h in st.get("sanctuary_holders", []):
			if h is XActor and logic.actors.has(h) and (h as XActor).is_alive():
				sanc_alive = true
				break
		if sanc_alive:
			m *= 0.95
			if live:
				_bump_stat(st, "sanctuary_eval")
		if int(logic.turn) == 1 and _has_sig(logic, b, "stone_heart"):
			m *= 0.40
			if live:
				_bump_stat(st, "stone_heart_eval")
	if batch_on("2M", logic.state) and int(st.shield_broken_turn.get(b, -1)) == int(logic.turn):
		m *= 0.80
	return m


## XBattleLogic.execute_hp_damage 钩子：一次性受击减伤（2L 铜墙铁壁首次减半、2M 天使庇护下次 -30%；真伤与死期跳过）
static func hp_damage(logic, _u, t, value: float, item: Dictionary = {}) -> float:
	if not _active(logic) or value <= 0.0 or not (t is XActor) or not t.is_alive():
		return value
	if XTianqiQiyinEffects.doom_kill:
		return value
	if not item.is_empty() and XTianqiResist.type_of(item, logic.state) == "true":  # T889：原来认的 _kind 没有地方写，2602 的真伤被减半
		return value
	var st := _store(logic)
	var out := value
	if batch_on("2L", logic.state) and bool(st.first_hit_ready.get(t, false)):
		st.first_hit_ready[t] = false
		out = floorf(out * 0.50)
		_bump_stat(st, "first_hit")
	if batch_on("2M", logic.state) and bool(st.aegis.get(t, false)):
		st.aegis.erase(t)
		out = floorf(out * 0.70)
		_bump_stat(st, "aegis_consume")
	return maxf(0.0, out)


# ---- 命中／闪避／暴击／目标权重／能力值／控制钩子 ----

## XBattleLogic._hit_formula 钩子（2N 鹰眼）：我方攻击目标闪避视为 0
static func ignore_evade(logic, u: XBattler) -> bool:
	if not _active(logic) or not batch_on("2N", logic.state) or not (u is XActor):
		return false
	return _has_sig(logic, u, "true_sight")


## XBattleLogic.item_hit 钩子（2L 曜日第 1 回合普攻必中；2O 一叶障目对敌伤害招命中 -20%）
static func item_hit(logic, u: XBattler, skill: Dictionary, t: XBattler, rate: float) -> float:
	if not _active(logic) or not (u is XActor):
		return rate
	var out := rate
	if batch_on("2L", logic.state) and int(logic.turn) == 1 and XTianqiSkills.counter_depth == 0 and _has_sig(logic, u, "sunrise") and u.is_attack(skill):
		out = 1.0
	if batch_on("2O", logic.state) and t is XEnemy and _is_dmg_skill(skill) and _has_sig(logic, u, "gamble"):
		out = clampf(out - 0.20, 0.0, 1.0)
	return out


## XBattleLogic.item_eva 钩子（2L 曜日第 1 回合普攻不闪避；2N 鹰眼攻击不被闪避）
static func no_evade(logic, u: XBattler, skill: Dictionary) -> bool:
	if not _active(logic) or not (u is XActor):
		return false
	if batch_on("2L", logic.state) and int(logic.turn) == 1 and XTianqiSkills.counter_depth == 0 and _has_sig(logic, u, "sunrise") and u.is_attack(skill):
		return true
	if batch_on("2N", logic.state) and _has_sig(logic, u, "true_sight"):
		return true
	return false


## XBattleLogic.item_cri_raw 钩子（加成部分）：2L 战争呐喊 +8%、洞悉破绽 +10%；2M 致残之毒敌暴击 -10%（首领 -5%）
static func cri_bonus(logic, u: XBattler, dt: XBattler) -> float:
	if not _active(logic):
		return 0.0
	var st := _store(logic)
	var add := 0.0
	var live := XImportedBalance.acting_battler() != null
	if batch_on("2L", logic.state) and u is XActor:
		if bool(st.get("warcry", false)):
			add += 0.08
			if live:
				_bump_stat(st, "warcry_eval")
		if int(st.get("expose_turns", 0)) > 0 and st.get("expose_target") != null and is_same(st.get("expose_target"), dt):
			add += 0.10
			if live:
				_bump_stat(st, "expose_eval")
	if batch_on("2M", logic.state) and u is XEnemy and _has_active_cripple(logic, st, u):
		add -= 0.10 * _boss_scale(u)
	return add


## XBattleLogic.item_cri_raw 钩子（必暴部分，在敌暴击免疫检查之后）：2L 曜日第 1 回合普攻必暴、2O 怒击反击必暴
static func cri_force(logic, u: XBattler, skill: Dictionary, cri: float) -> float:
	if not _active(logic) or not (u is XActor):
		return cri
	var st := _store(logic)
	if batch_on("2L", logic.state) and int(logic.turn) == 1 and XTianqiSkills.counter_depth == 0 and _has_sig(logic, u, "sunrise") and u.is_attack(skill):
		if XImportedBalance.acting_battler() != null:
			_bump_stat(st, "sunrise_eval")
		return 1.0
	if batch_on("2O", logic.state) and st.get("counter_crit_actor") != null and is_same(st.get("counter_crit_actor"), u):
		return 1.0
	return cri


## XBattleLogic._random_target 钩子（2N 无色无相）：仅敌方单体选目标（scope == 1）时权重 ×0.1
static func target_weight_mult(logic, user, target, skill: Dictionary) -> float:
	if not _active(logic) or not batch_on("2N", logic.state):
		return 1.0
	if not (user is XEnemy) or not (target is XActor):
		return 1.0
	if int(skill.get("scope", 0)) != 1:
		return 1.0
	if _has_sig(logic, target, "formless"):
		if XImportedBalance.acting_battler() != null:
			_bump_stat(_store(logic), "formless_eval")
		return 0.1
	return 1.0


## XBattler.can_move／XBattleLogic._restricted 钩子：2M 冻血冰封、2N 捆仙绳束缚
static func is_stunned(b) -> bool:
	if not on() or not (b is XEnemy):
		return false
	var logic = XAlienBattle.active_logic()
	if not _active(logic):
		return false
	var st := _store(logic)
	if batch_on("2M", logic.state) and int(st.frost_freeze.get(b, 0)) > 0:
		return true
	if batch_on("2N", logic.state) and int(st.rope_bind.get(b, 0)) > 0:
		return true
	return false


## XBattler._add_state／_apply_effect 钩子（2N 镇定）：免疫魅惑／混乱／愤怒（restriction 1～3）
static func blocks_state(b, id: int) -> bool:
	if not batch_on("2N") or not (b is XActor) or id == DEATH_STATE or XTianqiSkills.paying(b, id):  # T1012：自己放招的代价不归镇定管
		return false
	var rec := XDB.rec("States", id)
	if rec.is_empty():
		return false
	var restr := int(rec.get("restriction", 0))
	if not (restr in [1, 2, 3]):
		return false
	var logic = XAlienBattle.active_logic()
	var has_cm := _has_sig(logic, b, "calm_mind") if _active(logic) else (_sig_of_live(b) == "calm_mind")
	if has_cm and _active(logic):
		_bump_stat(_store(logic), "calm_mind_immune")
	return has_cm


## XBattler._add_state 钩子（2N 镇定）：其他控制（restriction 4 或沉默）命中时持续时间 -1 回合（最低 1 回合）
static func on_state_added(b, id: int, _source) -> void:
	if not batch_on("2N") or not (b is XActor) or id == DEATH_STATE or XTianqiSkills.paying(b, id):  # T1012：自己放招的代价不减
		return
	if not b.state_turns.has(id):
		return
	var rec := XDB.rec("States", id)
	if rec.is_empty():
		return
	var is_other_ctrl := int(rec.get("restriction", 0)) >= 4
	if not is_other_ctrl:
		for tr in rec.get("traits", []):
			if tr is Dictionary and int(tr.get("code", 0)) == 42:
				is_other_ctrl = true
				break
	if not is_other_ctrl:
		return
	var logic = XAlienBattle.active_logic()
	var has_cm := _has_sig(logic, b, "calm_mind") if _active(logic) else (_sig_of_live(b) == "calm_mind")
	if not has_cm:
		return
	var cur := int(b.state_turns[id])
	b.state_turns[id] = maxi(1, cur - 1)
	if _active(logic):
		_bump_stat(_store(logic), "calm_mind_shorten")


## XBattler.param_rate／XActor.param_rate 钩子：战斗内属性增减（束缚、施咒者、泥泞、下葬、碎甲、致残、夺力、冻血、十字军、捆仙绳首领减速）
static func param_rate(b, i: int) -> float:
	if not on() or b == null:
		return 1.0
	var logic = XAlienBattle.active_logic()
	if not _active(logic):
		return 1.0
	var st := _store(logic)
	var m := 1.0
	if b is XActor:
		if batch_on("2M", logic.state):
			var oa = st.oath.get(b)
			if oa is Dictionary and int(oa.get("turns", 0)) > 0 and int(oa.get("param", -1)) == i:
				m *= 1.10
			var si = st.siphon_actor.get(b)
			if si is Dictionary and int(si.get("turns", 0)) > 0 and (i == 2 or i == 4):
				m *= 1.0 + float(si.get("rate", 0.05))
		return m
	if b is XEnemy:
		var bs := _boss_scale(b)
		# 2L 开战
		if batch_on("2L", logic.state):
			if bool(st.get("opening_hex", false)):
				m *= 1.0 - 0.05 * bs
			if i == 6 and bool(st.bind_foot.get(b, false)):
				m *= 1.0 - 0.15 * bs
		# 2M 命中
		if batch_on("2M", logic.state):
			if i == 6 and int(st.mire.get(b, 0)) > 0:
				m *= 1.0 - 0.08 * bs
			if i == 3 and st.sunder.has(b):
				var sr: Dictionary = st.sunder[b]
				if int(sr.get("turns", 0)) > 0 and int(sr.get("stacks", 0)) > 0:
					m *= 1.0 - 0.02 * float(int(sr.stacks)) * bs
			if i == 6 and _has_active_cripple(logic, st, b):
				m *= 1.0 - 0.05 * bs
			if (i == 2 or i == 4) and st.siphon_enemy.has(b) and int((st.siphon_enemy[b] as Dictionary).get("turns", 0)) > 0:
				m *= 1.0 - 0.05 * bs
			if i == 6:
				var fs := int(st.frost_stacks.get(b, 0))
				if fs > 0:
					m *= 1.0 - 0.03 * float(fs) * bs
				if int(st.frost_boss_slow.get(b, 0)) > 0:
					m *= 0.80  # 冻血首领满层专用 -20%，不再二次减半
		# 2N 捆仙绳首领减速
		if batch_on("2N", logic.state) and i == 6 and int(st.rope_boss_slow.get(b, 0)) > 0:
			m *= 0.80
		# 2O 入殓师埋葬：八项 -5%（首领 -2.5%）
		if batch_on("2O", logic.state) and int(st.burial.get(b, 0)) > 0:
			m *= 1.0 - 0.05 * bs
	return maxf(0.1, m)


static func _has_active_cripple(logic, st: Dictionary, e: XEnemy) -> bool:
	if not (e is XEnemy):
		return false
	# 1) 查 after_apply 登记的 DoT 状态
	var dm = st.cripple_dots.get(e)
	if dm is Dictionary:
		for sid in dm.keys():
			if e.state_ids.has(int(sid)) and _has_sig(logic, dm[sid], "cripple"):
				return true
	# 2) 兜底查 state_origins（覆盖外源／元素效果灼烧寄生等由 cripple 持有者挂上的 DoT）
	for sid in e.state_ids:
		var id := int(sid)
		if not _is_dot_state(id):
			continue
		var wr = e.state_origins.get(id)
		var src = wr.get_ref() if wr is WeakRef else null
		if src is XActor and _has_sig(logic, src, "cripple"):
			return true
	return false


# ---- 2O 怒击（还手）反击钩子（次段管控） ----

## XBattleLogic._invoke 兜底钩子：正常结算后判定 2O 怒击单体反击（同敌行动限判 1 次、每回合限 2 次、单段必暴普攻、禁嵌套）
static func after_single_hit_counter(logic, u: XBattler, skill: Dictionary, t: XBattler) -> Array:
	if not on() or not BATCH_2O or not _active(logic) or not batch_on("2O", logic.state):
		return []
	if not (t is XActor) or not (u is XEnemy):
		return []
	if XTianqiSkills.counter_depth > 0:
		return []
	if not is_same(logic._last_receiver, t) or not t.is_alive() or not logic.can_move(t) or not u.is_alive():
		return []
	if logic._counter_guarded(t) or XBattleLogic.certain_hit(u, skill) or XTianqiFukong.uncounterable(u):
		return []
	if not (int(skill.get("scope", 0)) in [1, 3]) or not _is_dmg_skill(skill):
		return []
	if not _has_sig(logic, t, "counter"):
		return []
	var st := _store(logic)
	var seq := int(st.get("action_seq", 0))
	if int(st.counter_rolled.get(t, -1)) == seq:
		return []  # 次段管控：同一次敌人行动只判 1 次
	var tcnt := int(st.counter_turn_cnt.get(t, 0))
	if tcnt >= COUNTER_MAX_PER_TURN:
		return []  # 次段管控：每人每回合最多反击 2 次
	st.counter_rolled[t] = seq
	if logic._float("rw_counter") >= 0.15 * XTianqiHorsemen.counter_mult(logic, t):
		return []
	st.counter_turn_cnt[t] = tcnt + 1
	var prev_crit = st.get("counter_crit_actor")
	st.counter_crit_actor = t
	var c: Array = logic._counter_attack(u, t)
	st.counter_crit_actor = prev_crit
	if not c.is_empty():
		c[0].after_hit = true
	_bump_stat(st, "counter")
	return c
