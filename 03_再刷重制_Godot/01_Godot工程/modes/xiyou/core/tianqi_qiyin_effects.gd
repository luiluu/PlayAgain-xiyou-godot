class_name XTianqiQiyinEffects
extends RefCounted
## 【cc·未经审查】天启篇「七印祭坛」装备的战斗效果：七套套装 2／3／5 件、13 把毕业武器的流派印记与独有效果、
## 真印追加、5 件神器的效果与代价（七印祭坛方案 v0.4 第 4.2、5.2、5.3、6.4 节；数据与参数一律读 XTianqiQiyinGear 的 qiyin_gear.json）。
##
## 生效条件：ENABLED（O-331）且是天启篇存档（XTianqi.active），发行构建另要 XTianqi.RELEASE_OPEN。原版档、关着时一条都不跑。
## 认装备：装备实例上的 qiyin 标记（与异化的 alien 标记同一种做法），由祭坛／掉落接入时用 mark() 打上：
##   套装件 {"kind": "set", "seal", "part", "true_seal"}；毕业武器 {"kind": "weapon", "seal", "key"（表里武器键）, "true_seal", "unique"（不立文字刻的那把武器的键）}；
##   神器 {"kind": "artifact", "key"}。专属武器刻印（方案 6.5 第 2 条）在专属武器上打 {"kind": "engrave", "key"}，只带独有效果。
## 叠加：同一个效果码在一人身上只生效一条（取第一条，和词条「同名只生效一条」一致）；判决按触发方式分开算（被攻击／攻击时）。
## 神器：全队同时只生效一件（出战顺序里第一个戴神器的人）。
##
## 接法（battle_logic 里各一行）：开战 start；行动 begin_action／plan_hits／end_action；每次 apply 前后 before_apply／after_apply；
## 连击段数 repeats；目标死了转段 redirect（序列路 seq_redirect，T234）；扣血入口 hp_damage（替队友挡、免死）；回合开始 start_turn、回合结束 end_turn；
## 技能消耗 cost；暴击率 cri；复活 blocks_revive。伤害乘区走 XActorDamageHooks（damage_ops，只做加和乘），最大生命走 XActor.param_rate（param_rate）。
## 数值是占位（表头 draft），表里没有的手感参数集中在 TUNE。
## 击倒（T232，SEQ_KILLS）：动作序列招（转换后几乎所有技能、含普攻）打的过程中目标挂 IMMORTAL，0 血不倒；after_apply 先记待定，end_action 开头 confirm_pending 认。

## 开关（O-331）：false＝七印装备在战斗里没有任何效果（只是带词条的装备）
static var ENABLED := true
## O-625（T293 战斗提速）：damage_ops 只在穿了跟普攻／技能有关的效果（范围技、技能伤、封技普攻）时才问 is_attack（一次约 70～100 µs）；
## 没有这三条时它们各自的增伤是 0，乘区一样。false＝回退（每次都问）
static var LAZY_ATTACK := true

## 表里没有的参数（占位，数字避开 4）
const TUNE := {
	"aoe_scopes": [2, 3, 4, 5, 6],         # 群体技能：敌方全体、随机敌方 1～4 体（RPG Maker scope 号，不是设计数）
	"plague_crit_mult": 1.5,               # 「疫」暴击倍率
	"chain_max": 9,                        # 送行连斩最多连几次（防死循环）
	"sacrifice_min_hp_pct": 50,            # 以身饲虎：自己生命高于这个比例才献
	"star_elements": [2, 3, 5, 6, 7, 8, 9], # 落星随机的元素号（不含物理 1）
	"followup_max_per_action": 2,          # 补刀：一次队友行动最多跟几刀
	"silence_skill_id": 10777,             # 默印 5 件附带技能「万籁俱寂」的技能号（天启篇表外号段，skill_rework.json new_skills 按 6065 复制）
	"rift_rules": ["bai", "hong", "hei", "hui", "xun", "zhen", "mo"],  # 七印书卷能揭的里副本规则（键同印）
}
const ARTIFACT_ETYPE := 17

## 开关（O-426）：true＝默印 5 件在战斗技能列表里多出「万籁俱寂」（TUNE.silence_skill_id），放了就 use_silence_all；false＝不给
static var SILENCE_SKILL := true

## 开关（O-610，T232）：true＝动作序列招（含普攻）挂着 IMMORTAL 打到 0 血的目标先记成待定击倒，行动收尾（end_action，
## 序列已解除 IMMORTAL、该倒的已倒）再按 is_dead() 认，击倒再动、送行连斩、溢出、击杀叠层在序列招上也触发；
## false＝回退：只认 after_apply 当场 is_dead() 的（序列招上认不到）
static var SEQ_KILLS := true

## 开关（O-613，T234）：true＝战真印「击倒后剩下的段转给另一个敌人」（overflow_hits_redirect）在动作序列招（含普攻）上也生效：
## 序列每条 ACTION EFFECT 打之前，目标已倒或 0 血挂 IMMORTAL（已被击倒、等收尾倒下）就转给另一个站着的敌人（seq_redirect）；
## false＝回退：只有非序列招转段（库里技能全带 yepSeq，等于一招都不转）
static var SEQ_REDIRECT := true

## 开关（O-614，T234）：「0 血挂 IMMORTAL 算不算活着」的统一口径（见 standing）。
## true＝挑「另一个敌人」接效果（非序列转段 redirect、疫满层穿透）、每个目标每场一次的名额（一力降十会）、
##   殉印 3 件替挡（挑生命最低的队友、挑替挡者）时，0 血挂 IMMORTAL 的算倒了；
## false＝回退：这几处只看 is_alive()（0 血挂 IMMORTAL 的算活着，转段、穿透可能落到它身上，名额可能用在它身上，
##   替挡可能锁定它、也可能让它白挡）。
## 序列转段（seq_redirect）不归这个开关管：它本身就是「目标 0 血挂 IMMORTAL 才转」，挑接段的人始终只挑站着的；要回退关 SEQ_REDIRECT
## 对它本身的结算（伤害、判决、处决、落星、上疫、挂状态）不归这个开关管，照常算活着：被救回的应当照吃，改了还要挪随机流
static var DOWN_RULE := true

## 开关（O-616，T240，D223 乙）：true＝追加出手（七印派生、词条再释放、技能重构追加释放）打倒的敌人也算行动者的击倒：
## 七印 end_action 开「追加击倒窗口」，这几类出手前后比对还活着的敌人，新倒下的记给行动者；三者都跑完后 followup_settle 按轮结算
## 击杀叠层、送行连斩、击倒再动（照旧受 per_turn 和回合预算）、词条斩获（一次行动仍只回一次），本轮连斩又打倒的进下一轮。
## 补刀是队友出手，不记给行动者；大刀阔斧溢出不认追加的击倒。false＝回退：追加打倒的不算（T232 时的样子）
## R1（小A 核）：只认行动者本人这一击把目标打到 0 血（或当场打倒）、窗口结束时真倒下的（反击被反伤反死、连命同步倒下的不算）；
## 原样「送行」（chain 为真）自己连下去打倒的不再在结算里重开连斩（不绕过 chain_max、断连后不补斩）；
## 窗口放在战斗对象的 FU_META 上，不靠七印本场数据：七印 ENABLED 关着时，再释放／追加释放打倒的照样回词条斩获
static var FOLLOW_KILLS := true
const FU_META := "xqiyin_fu"
const FU_LAST_META := "xqiyin_fu_last"

## 一次行动里由追加出手打倒引发的结算最多几轮（每轮不管倒几个算 1 次；防送行连斩自我连锁，项目经理cc 暂定 3，T240）
static var FOLLOW_KILL_MAX := 3

## 七印书卷：开战揭的规则（只对敌方）。里副本规则由祭坛车道（cc/qiyin-altar）实现，读 enemy_only_rule(logic)。
## 免死对这个即死无效：死期（终焉规则）结算时由实现方把它置真、结算完置假。
static var doom_kill := false


# ---- 开关与认装备 ----

static func on(s = null) -> bool:
	if not ENABLED:
		return false
	if s == null:
		s = XState.current
	return XTianqi.active(s) and (XTianqi.RELEASE_OPEN or not ReleaseEntry.is_release())


static func mark_of(e) -> Dictionary:
	var m = e.get("qiyin", {}) if e is Dictionary else {}
	if m is Dictionary and XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS and str(m.get("kind", "")) == "engrave":
		return {}  # T771 启封撤专武：专属武器刻印停用（七印只在天启篇有）
	return m if m is Dictionary else {}


## 给装备实例打七印标记（掉落描述 {kind, seal, part|wtype, true_seal} 或直接给标记）。毕业武器按 seal＋wtype（类键或中文名）找武器键；
## 不立文字没给 unique 时用 rng 从另外 12 把里刻一条（rng 为空取第一把）。返回标记。
static func mark(inst: Dictionary, desc: Dictionary, rng: XRandomStream = null) -> Dictionary:
	var m := {"kind": str(desc.get("kind", "")), "seal": str(desc.get("seal", "")), "true_seal": bool(desc.get("true_seal", false))}
	match m.kind:
		"set":
			m.part = str(desc.get("part", ""))
		"weapon":
			var key := str(desc.get("key", ""))
			if key.is_empty():
				key = _weapon_key(m.seal, str(desc.get("wtype", "")))
			m.key = key
			if m.seal == "mo":
				var u := str(desc.get("unique", ""))
				if u.is_empty():
					var pool := unique_pool()
					u = str(pool[rng.next_int_inclusive(0, pool.size() - 1, "qiyin_unique")] if rng != null and not pool.is_empty() else (pool[0] if not pool.is_empty() else ""))
				m.unique = u
		"artifact", "engrave":
			m.key = str(desc.get("key", ""))
	inst.qiyin = m
	return m


## 不立文字能刻的独有效果：另外 12 把的键
static func unique_pool() -> Array:
	return XTianqiQiyinGear.weapons().filter(func(w): return str(w.get("seal", "")) != "mo").map(func(w): return str(w.key))


static func _weapon_key(seal: String, wtype: String) -> String:
	for w in XTianqiQiyinGear.weapons_of_seal(seal):
		if seal == "mo":
			return str(w.key)
		var t := str(w.get("type", ""))
		if t == wtype:
			return str(w.key)
		for wt in XTianqiQiyinGear.weapon_types():
			if str(wt.get("key", "")) == t and str(wt.get("name", "")) == wtype:
				return str(w.key)
	return ""


static func _equips(a) -> Array:
	if a == null or not (a is XActor):
		return []
	return (a as XActor).equip_list()


## 各印穿了几件套装件
static func set_counts(a) -> Dictionary:
	var out := {}
	for e in _equips(a):
		var m := mark_of(e)
		if str(m.get("kind", "")) == "set":
			out[str(m.seal)] = int(out.get(str(m.seal), 0)) + 1
	return out


## 生效的套装件数：天启篇一人最多两套（原版套装与七印合算，件数多的优先，T513 XTianqiSuits）；被挤掉的印不在里面
static func live_set_counts(a) -> Dictionary:
	return XTianqiSuits.filter_seals(a, set_counts(a))


## T676（3B 开印）：七印套装 2 件档效果 value 按整数百分放大（+50%，×1.5，向零截断；条件字段如 below_pct 不动）
static func _scale_set_fx(a, pieces: int, fx: Dictionary) -> Dictionary:
	if pieces != 2 or not fx.has("value"):
		return fx
	var amp := XTianqiBrandRealm.qiyin_set2_amp_pct(a)
	if amp <= 0:
		return fx
	var d := fx.duplicate(true)
	d["value"] = XTianqiBrandRealm.scale_int_pct(int(fx.value), amp)
	return d


## 一人身上的七印效果（不含神器；神器看全队，见 effects）：[{code, …参数, src}]，按套装（2→3→5）、武器（印记、真印追加、独有）、刻印的顺序
static func gear_effects(a) -> Array:
	var out := []
	var counts := live_set_counts(a)
	for seal in XTianqiQiyinGear.seal_keys():
		var n := int(counts.get(seal, 0))
		for c in [2, 3, 5]:
			if n >= c:
				for fx in XTianqiQiyinGear.set_bonus(seal, c):
					out.append(_tag(_scale_set_fx(a, c, fx), "set:%s:%d" % [seal, c]))
	for e in _equips(a):
		var m := mark_of(e)
		match str(m.get("kind", "")):
			"weapon":
				var sc := XTianqiQiyinGear.school(str(m.seal))
				var zg_mark := str(m.seal) == "hong" and str(m.get("key", "")) == ZHIGE_KEY  # T838：止戈不吃红印攻次、每段增伤 1%
				for fx in sc.get("mark", []):
					var f2: Dictionary = zhige_fx(fx) if zg_mark else fx
					if not f2.is_empty():
						out.append(_tag(f2, "mark:" + str(m.seal)))
				if bool(m.get("true_seal", false)):
					for fx in sc.get("true_extra", []):
						out.append(_tag(fx, "true:" + str(m.seal)))
				var key := str(m.get("unique", "")) if str(m.seal) == "mo" else str(m.get("key", ""))
				for fx in XTianqiQiyinGear.weapon(key).get("effects", []):
					if str(fx.get("code", "")) != "random_unique":
						out.append(_tag(zhige_fx(fx) if key == ZHIGE_KEY else fx, "unique:" + key))  # D481：不立文字刻的止戈也按改过的补 1 段
			"engrave":
				for fx in XTianqiQiyinGear.weapon(str(m.get("key", ""))).get("effects", []):
					if str(fx.get("code", "")) != "random_unique":
						out.append(_tag(fx, "engrave:" + str(m.key)))
	return out


## T838（D469，Kyo 12-17 事项 73；T687 二次复量第 2 件）：止戈收回。固有「每 10 段补全体 5 段」改补 1 段；红印「攻击次数 +1」止戈不吃；
## 红印「同一次行动每多一段 +5%」在止戈上 +1%。红印其余武器（开山斧等）不动；不立文字刻入的止戈同样补 1 段（D481，Kyo 12-22）。false＝回退（说明读档时按开关重写，XTianqiQiyinEquip.refresh_zhige）
static var ZHIGE_T838 := true
const ZHIGE_KEY := "zhige"
const ZHIGE_T838_FX := {
	"hit_count_burst": {"bonus_hits": 1, "text": "本场每累计 10 段，下次行动对敌方全体各追加 1 段"},
	"extra_hits": null,
	"combo_hit_ramp_pct": {"value": 1, "per_seg": true, "text": "同次行动每多 1 段，后续段伤害 +1%"},
}


## 止戈身上的一条效果（红印印记或固有）按 T838 改过的副本；{} ＝这一条不算。开关关着、不在表里的原样返回
static func zhige_fx(fx: Dictionary) -> Dictionary:
	var code := str(fx.get("code", ""))
	if not ZHIGE_T838 or not ZHIGE_T838_FX.has(code):
		return fx
	var o = ZHIGE_T838_FX[code]
	if o == null:
		return {}
	var d := fx.duplicate(true)
	d.merge(o, true)
	return d


static func artifact_key(a) -> String:
	for e in _equips(a):
		var m := mark_of(e)
		if str(m.get("kind", "")) == "artifact" or int(e.get("etypeId", 0)) == ARTIFACT_ETYPE and m.has("key"):
			return str(m.get("key", ""))
	return ""


static func _tag(fx: Dictionary, src: String) -> Dictionary:
	var d := fx.duplicate(true)
	d.erase("text")
	d.src = src
	return d


## 效果码 → 参数（同码只取第一条；判决按 trigger 拆成 judgment:on_hit／judgment:on_attack）
static func fold(list: Array) -> Dictionary:
	var out := {}
	for fx in list:
		var code := str(fx.get("code", ""))
		if code == "judgment":
			code += ":" + str(fx.get("trigger", "on_attack"))
		if not out.has(code):
			out[code] = fx
	return out


# ---- 战斗数据 ----

## 现在是不是在七印派生攻击里（连斩、横扫、再射、放两次、补刀）：XTianqiSkills.after_apply 不把派生打到的目标记成主招目标（T018 P2-1）
static func in_derived(logic) -> bool:
	return logic is Object and logic.has_meta("xqiyin") and bool((logic.get_meta("xqiyin").get("act", {}) as Dictionary).get("derived", false))


static func _store(logic) -> Dictionary:
	if logic == null:
		return {}
	if not logic.has_meta("xqiyin"):
		logic.set_meta("xqiyin", {"fx": {}, "eq": {}, "artifact_owner": null, "units": {}, "act": {}, "logs": [], "scroll_rule": "", "scale": 1.0, "depth": 0})
	return logic.get_meta("xqiyin")


static func _unit(logic, b) -> Dictionary:
	var st := _store(logic)
	if not st.units.has(b):
		st.units[b] = {"plague": 0, "plague_turns": 0, "plague_src": null, "weights": 0, "kills": 0, "cheat_used": 0, "cheat_turns": 0,
			"last_element": -1, "switch": 0, "hits": 0, "burst": 0, "stars": 0, "pages": [], "resist_down": 0, "ward": 0,
			"lose_next": 0, "lose_used": false, "followups": 0, "extra_used": 0, "idle": false, "acted": 0, "double_armed": false,
			"silence_used": 0, "silenced": 0, "free_skill": 0}
	return st.units[b]


## 本场某人生效的效果（含全队那一件神器）
static func effects(logic, a) -> Dictionary:
	var st := _store(logic)
	if st.is_empty():
		return fold(gear_effects(a))
	var seen = st.eq.get(a)  # 上次算的时候身上那几件；战中换过就重算
	if not st.fx.has(a) or seen != null and not XTianqiAffixBattle._same_equips(seen, a.equips):
		st.eq[a] = a.equips.duplicate()
		var list := gear_effects(a)
		if is_same(st.artifact_owner, a):
			var art := XTianqiQiyinGear.artifact(artifact_key(a))
			for fx in art.get("effects", []) + art.get("costs", []):
				list.append(_tag(fx, "artifact:" + str(art.get("key", ""))))
		st.fx[a] = fold(list)
	return st.fx[a]


static func has_resist_down(logic, b) -> bool:
	if logic == null or not on(logic.state):
		return false
	return int(_unit(logic, b).resist_down) > 0


static func _has(logic, a, code: String) -> bool:
	return a is XActor and effects(logic, a).has(code)


static func _p(logic, a, code: String) -> Dictionary:
	return effects(logic, a).get(code, {}) if a is XActor else {}


## 开战（startBattle 之后）：建本场数据、定全队那一件神器、七印书卷揭规则
static func start(logic) -> void:
	if logic.has_meta("xqiyin"):
		logic.remove_meta("xqiyin")
	if not on(logic.state):
		return
	var st := _store(logic)
	for a in logic.actors:
		if not artifact_key(a).is_empty():
			st.artifact_owner = a
			break
	var owner = st.artifact_owner
	if owner != null and _has(logic, owner, "reveal_rift_rule"):
		if XTianqiQiyinRule.scroll_exempt(logic):  # 天启四骑士、34～36 层首领：不揭、不付代价（O-425）
			st["scroll_exempt"] = true
			return
		var rules: Array = TUNE.rift_rules
		st.scroll_rule = str(rules[int(logic._int(0, rules.size() - 1, "qiyin_scroll"))])


## 战斗结束：清本场数据（之后的面板、预览不再读到本场的层数）
static func finish(logic) -> void:
	if logic != null and logic.has_meta("xqiyin"):
		logic.remove_meta("xqiyin")


## 七印书卷揭开的里副本规则（对敌方和佩戴者生效，见 XTianqiQiyinRule）；没有为空
static func enemy_only_rule(logic) -> String:
	return str(_store(logic).get("scroll_rule", "")) if logic != null and logic.has_meta("xqiyin") else ""


## 七印书卷这场被豁免了（有天启四骑士或 34～36 层首领）
static func scroll_exempted(logic) -> bool:
	return logic != null and logic.has_meta("xqiyin") and bool(_store(logic).get("scroll_exempt", false))


## 本场生效的那件神器的佩戴者（没有为 null）
static func artifact_owner(logic):
	return _store(logic).get("artifact_owner") if logic != null and logic.has_meta("xqiyin") else null


static func _active(logic) -> bool:
	return logic != null and logic.has_meta("xqiyin")


# ---- 回合 ----

## 回合开始（_make_action_orders 之后）：砝码、震印 5 件计数、少动一次、本回合计数清零
static func start_turn(logic) -> void:
	if not _active(logic):
		return
	for a in logic.actors:
		if not a.is_alive():
			continue
		var u := _unit(logic, a)
		u.followups = 0
		u.extra_used = 0
		var w := _p(logic, a, "weight_stack")
		if not w.is_empty():
			u.weights = mini(int(w.max_stacks), int(u.weights) + int(w.per_turn) + (int(w.on_guard) if bool(u.idle) else 0))
		var d := _p(logic, a, "skill_double_cast")
		if not d.is_empty() and int(logic.turn) % maxi(1, int(d.every_turns)) == 0:
			u.double_armed = true
	for e in logic.enemies:
		var u := _unit(logic, e)
		if int(u.lose_next) > 0 and logic.current_order.has(e):
			logic.current_order.erase(e)
			u.lose_next = int(u.lose_next) - 1


## 回合结束（各人 onTurnEnd 之后）：疫结算（含白印 5 件再结算、传染）、免死后加伤与庇护、元素抗性降低倒数、防御记「上回合没出手」
static func end_turn(logic) -> Array:
	var logs := []
	if not _active(logic):
		return logs
	var spread := []
	for e in logic.enemies:
		var u := _unit(logic, e)
		if int(u.plague) <= 0 or not e.is_alive():
			continue
		var src = u.plague_src
		var times := 1 + (int(_p(logic, src, "dot_extra_tick").get("times", 0)) if src != null else 0)
		for i in times:
			if e.is_alive():
				_lose_hp(logic, e, floorf(XTianqiNoX6.scale_direct(src, e, plague_tick(logic, src, e, int(u.plague)) * XTianqiResist.mech_rate(logic, src, e, "qiyin:plague"))), logs)  # 去全队 ×6：按我方能力算的绝对值直接扣血跟敌人血量缩 1/6（O-470）
		if src != null and _has(logic, src, "plague_spread"):
			spread.append([e, src, int(_p(logic, src, "plague_spread").per_turn)])
		u.plague_turns = int(u.plague_turns) - 1
		if int(u.plague_turns) <= 0:
			u.plague = 0
			u.plague_src = null
	for row in spread:
		var i: int = logic.enemies.find(row[0])
		for j in [i - 1, i + 1]:
			if j >= 0 and j < logic.enemies.size() and logic.enemies[j].is_alive():
				add_plague(logic, row[1], logic.enemies[j], int(row[2]))
	for b in logic.actors + logic.enemies:
		var u := _unit(logic, b)
		for k in ["cheat_turns", "resist_down", "ward", "silenced", "free_skill"]:
			u[k] = maxi(0, int(u[k]) - 1)
		if b in logic.actors:
			u.idle = b.is_alive() and int(u.acted) == 0  # 防御、没出手都不进 begin_action（只有 execute 才进），算「上回合没出手」
			u.acted = 0
	return logs


## 一次疫的伤害：攻击者物攻 × atk_pct% × 层数 × 白印 2 件；真印「疫」可以暴击
static func plague_tick(logic, src, _t, stacks: int) -> float:
	if src == null:
		return 0.0
	var p := _p(logic, src, "plague_stack")
	var v: float = float(src.atk) * float(p.get("atk_pct", 0)) / 100.0 * stacks
	v *= 1.0 + (float(_p(logic, src, "dot_dealt_pct").get("value", 0)) + XTianqiBreaker.dot_bonus_pct(src) + XTianqiRunewords.dot_bonus_pct(src)) / 100.0  # T773 C2（余烬枝 +15%）＋T1010 P2-1（入殓师／致残之毒持续伤害同池相加）
	if _has(logic, src, "plague_can_crit") and logic._float("qiyin_plague_crit") < clampf(float(src.cri), 0.0, 1.0):
		v *= float(TUNE.plague_crit_mult)
	return floorf(v)


static func add_plague(logic, src, t, n: int) -> void:
	var p := _p(logic, src, "plague_stack")
	if p.is_empty() or n <= 0 or not t.is_alive():
		return
	var u := _unit(logic, t)
	u.plague = mini(int(p.max_stacks), int(u.plague) + n)
	u.plague_turns = int(p.turns)
	u.plague_src = src


static func plague_of(logic, t) -> int:
	return int(_unit(logic, t).plague) if _active(logic) else 0


# ---- 行动 ----

## 行动开始（付费之后、选目标之前）：建行动帧；用掉砝码、倾囊一枪的魔法、震印换系层、以身饲虎、蓄势
static func begin_action(logic, u, skill: Dictionary) -> void:
	if not _active(logic):
		return
	var st := _store(logic)
	if int(st.depth) > 0:
		return
	var damage := _is_damage(skill)
	var f := {"u": u, "skill": skill, "hits": 0, "per_target": {}, "planned": 1, "weight": 0, "mp_bonus": 0.0, "idle": false,
		"judged": {}, "star": false, "killed": [], "targets": [], "sacrifice": false, "double": false, "hit_on_holder": {}}
	st.act = f
	fu_clear(logic)  # T240：上次没结算的追加击倒窗口不带进来
	if not (u is XActor) or not u.is_alive():
		return
	var un := _unit(logic, u)
	un.acted = int(un.acted) + 1
	if is_silence_skill(skill) and use_silence_all(logic, u):  # 默印 5 件附带技能
		st.logs.append({"type": "battle_text", "text": "万籁俱寂：敌方全体沉默，我方下回合技能不耗魔法和 TP。"})
	if not damage:
		return
	if _has(logic, u, "weight_stack") and int(un.weights) > 0:
		f.weight = int(un.weights)
		un.weights = 0
	var dump := _p(logic, u, "mp_dump")
	if not dump.is_empty() and float(u.mp) > 0.0 and float(u.mmp) > 0.0:
		f.mp_bonus = floorf(float(u.mp) / float(u.mmp) * 100.0 / float(dump.per_mp_pct)) * float(dump.dmg_pct) / 100.0
		u.mp = 0.0
	if _has(logic, u, "idle_charge") and bool(un.idle):
		f.idle = true
	if _has(logic, u, "element_switch_stack"):
		var es := _elements(skill, u)
		var e := int(es[0]) if not es.is_empty() else 0
		var sw := _p(logic, u, "element_switch_stack")
		if e > 1:
			un.switch = mini(int(sw.max_stacks), int(un.switch) + 1) if int(un.last_element) > 1 and int(un.last_element) != e else 0
			un.last_element = e
	var sac := _p(logic, u, "sacrifice_hp")
	if not sac.is_empty() and u.hp > u.mhp * float(TUNE.sacrifice_min_hp_pct) / 100.0:
		var cost := floorf(u.hp * float(sac.hp_pct) / 100.0)
		if cost > 0.0:
			u.hp -= cost
			f.sacrifice = true
			var low = _lowest(logic.actors)
			if low != null:
				low.add_shield(cost)
	if bool(un.double_armed) and not u.is_attack(skill) and not logic.unleashed(u) and not (XTianqiLedger.uncap_actions_on() and bool(XTianqiSkills.spec(int(skill.get("id", 0))).get("no_recast", false))):  # T826 R2：不参与再释放的招不用掉这次机会
		un.double_armed = false
		f.double = true


## 记下这一招每个目标打几段（大刀阔斧认最后一段）。红印只给普攻攻击速度，在 XTianqiAttackLine 的装备池里算；技能不加段（T977）
static func repeats(logic, u, skill: Dictionary, n: int) -> int:
	if not _active(logic) or not (u is XActor) or not _is_damage(skill) or int(_store(logic).depth) > 0:
		return n
	_store(logic).act.planned = maxi(1, n)
	return n


## 目标死了还剩段：战真印把剩下的段转给另一个活着的敌人；没有返回 null
static func redirect(logic, u, skill: Dictionary, dead):
	if not _active(logic) or not _has(logic, u, "overflow_hits_redirect") or not (dead is XEnemy):
		return null
	var alive: Array = logic.enemies.filter(func(e): return _alive_for_pick(e) and not is_same(e, dead))
	return alive[0] if not alive.is_empty() else null


## 动作序列路（XActionSequence._action_effect，每条 ACTION EFFECT 打之前）：目标已倒、或 0 血挂 IMMORTAL（已被击倒、序列收尾才倒）时，
## 战真印把这一段转给另一个站着的敌人（同 redirect，取第一个）。不转（开关关、没战真印、目标还站着、没有别的敌人）返回 null，调用方照原样。
## 只读写结算数据、不碰场景树（PER_SEGMENT 交接线程里也跑）
static func seq_redirect(logic, u, skill: Dictionary, t):
	if not SEQ_REDIRECT or t == null or not (t is XEnemy):
		return null
	if not t.is_dead() and not (t.immortal and t.hp <= 0.0):
		return null
	if not _active(logic) or not _has(logic, u, "overflow_hits_redirect"):
		return null
	for e in logic.enemies:  # 始终只挑站着的（不看 DOWN_RULE，见开关注释）：转到另一个 0 血挂 IMMORTAL 的身上等于白打
		if standing(e) and not is_same(e, t):
			return e
	return null


## 统一口径（T234）：此刻「站着」＝活着且不是 0 血挂 IMMORTAL。0 血挂 IMMORTAL＝已被击倒、等动作序列收尾倒下（除非之后被救回）。
## 用在：挑另一个敌人接效果（转段、疫满层穿透）、每个目标每场一次的名额（一力降十会）——这些落到必倒的人身上是浪费。
## 不用在：对目标本身的结算、我方受击方的自保、「此刻在场几人」类加成（见 T234 交付单「口径」节）。同 XTianqiWeakAffix.legal（批 0A）
static func standing(b) -> bool:
	return b != null and b.is_alive() and not (b.immortal and b.hp <= 0.0)


## 挑人用：DOWN_RULE 开＝standing，关＝回退只看 is_alive
static func _alive_for_pick(b) -> bool:
	return standing(b) if DOWN_RULE else b.is_alive()


static func before_apply(logic, u, skill: Dictionary, t) -> void:
	if not _active(logic):
		return
	var f: Dictionary = _store(logic).act
	if f.is_empty() or not is_same(f.u, u):
		return
	f.cur_hp = t.hp


## 按「命中一次」算的：攒段、疫、判决、落星、少动一次、处决
static func _per_hit(logic, u, skill: Dictionary, t, r: Dictionary, f: Dictionary) -> void:
	var st := _store(logic)
	var hp_dmg := float(r.get("hp", 0.0))
	f.hits = int(f.hits) + 1
	f.per_target[t] = int(f.per_target.get(t, 0)) + 1
	if not f.targets.has(t):
		f.targets.append(t)
	var un := _unit(logic, u)
	un.hits = int(un.hits) + 1
	var burst := _p(logic, u, "hit_count_burst")
	if not burst.is_empty() and int(un.hits) % int(burst.every_hits) == 0:
		un.burst = int(un.burst) + 1
	var tu := _unit(logic, t)
	# 疫：满层时白虹贯日穿到下一个敌人，带过去一半
	if _has(logic, u, "plague_stack"):
		var pierce := _p(logic, u, "plague_pierce")
		if not pierce.is_empty() and int(tu.plague) >= int(pierce.at_stacks):
			var nx = _next_enemy(logic, t)
			if nx != null:
				add_plague(logic, u, nx, int(floorf(int(tu.plague) * float(pierce.carry_pct) / 100.0)))
		add_plague(logic, u, t, int(_p(logic, u, "plague_stack").per_hit))
	# 攻击时的判决（殉流派）：每次行动对每个目标一次
	var jp := _p(logic, u, "judgment:on_attack")
	if not jp.is_empty() and not f.judged.has(t) and t.is_alive():
		f.judged[t] = true
		_lose_hp(logic, t, floorf(XTianqiNoX6.scale_direct(u, t, judgment_value(logic, u, f) * XTianqiResist.mech_rate(logic, u, t, "qiyin:judgment"))), st.logs)  # 去全队 ×6：按我方能力算的绝对值直接扣血跟敌人血量缩 1/6（O-470）
		fu_mark(logic, u, t, r)  # T243（T240 复核 P3-2）：判决这一下打倒的也是行动者的致命一击，补记（开头的 fu_mark 在扣血之前）
	# 落星（震流派）：每次行动掷一次
	var star := _p(logic, u, "star_fall")
	if not star.is_empty() and not bool(f.star) and hp_dmg > 0.0 and not u.is_attack(skill):
		f.star = true
		if logic._float("qiyin_star") < float(star.chance_pct) / 100.0:
			_star_fall(logic, u, hp_dmg * float(star.dmg_pct) / 100.0)
	# 一力降十会：蓄势这一击让目标下回合少动一次（每个目标每场一次）
	if bool(f.idle) and _has(logic, u, "target_lose_action") and not bool(tu.lose_used) and _alive_for_pick(t):  # T234：0 血挂 IMMORTAL 的（必倒）不占名额
		tu.lose_used = true
		tu.lose_next = int(tu.lose_next) + int(_p(logic, u, "target_lose_action").get("count", 1))
	# 灰镰：普通敌人低于线直接处决（T944：四骑士、26 层银角也是首领，不处决）
	var ex := _p(logic, u, "execute_normal")
	if not ex.is_empty() and t.is_alive() and not XTianqiSkills.pct_boss(t) and t.hp < t.mhp * float(ex.below_pct) / 100.0:
		if logic.end_turn_audit:
			XTianqiHpAudit.note_target_dep_of(logic, t, "qiyin:execute_normal")
		_lose_hp(logic, t, t.hp, st.logs)
		fu_mark(logic, u, t, r)  # T243（T240 复核 P3-2）：灰镰处决同上，补记致命一击


## 每次 apply 之后：段数、疫、判决、落星、击杀记录、补疫穿透、处决、普攻回血、默印 3 件庇护
static func after_apply(logic, u, skill: Dictionary, t, r: Dictionary) -> void:
	fu_mark(logic, u, t, r)
	if not _active(logic) or u == null or t == null:
		return
	if XTianqiLedger.is_recast(logic):
		return  # T826 R1：再释放窗口不触发七印击杀记录、疫／判决／落星／处决等追加钩子
	var st := _store(logic)
	var f: Dictionary = st.act
	var hit := not bool(r.get("missed", false)) and not bool(r.get("evaded", false))
	var hp_dmg := float(r.get("hp", 0.0))
	# 被攻击时的判决（殉印 5 件）：敌人这次行动打中持有者，反击一次
	if u is XEnemy and t is XActor and hit and hp_dmg > 0.0 and _has(logic, t, "judgment:on_hit") and t.is_alive():
		if not f.is_empty() and not f.hit_on_holder.has(t) and XTianqiHorsemen.counter_mult(logic, t) > 0.0:
			f.hit_on_holder[t] = true
			_lose_hp(logic, u, floorf(XTianqiNoX6.scale_direct(t, u, floorf(t.mhp * float(_p(logic, t, "judgment:on_hit").max_hp_pct) / 100.0) * XTianqiResist.mech_rate(logic, t, u, "qiyin:judgment"))), st.logs)  # 去全队 ×6：按我方能力算的绝对值直接扣血跟敌人血量缩 1/6（O-470）
	if not (u is XActor) or f.is_empty() or not is_same(f.u, u):
		return
	if t is XActor:
		if hit and _has(logic, u, "support_ally_dmg_taken_pct") and not is_same(t, u) and (int(skill.get("damage", {}).get("type", 0)) == 3 or _adds_buff(skill)):
			_unit(logic, t).ward = int(_p(logic, u, "support_ally_dmg_taken_pct").turns) + 1
		return
	if not hit or not _is_damage(skill):
		return
	if not XTianqiAttackLine.is_tail(logic):  # 尾击不攒段、不叠疫、不引判决落星处决；下面的回血按伤害、击倒照记
		_per_hit(logic, u, skill, t, r, f)
	# 无字：普攻后给生命最低的队友回这次伤害的一成
	var heal := _p(logic, u, "normal_attack_heal_lowest")
	if not heal.is_empty() and u.is_attack(skill) and hp_dmg > 0.0:
		var low = _lowest(logic.actors)
		if low != null:
			var heal_v := XTianqiCombat.heal_amount(low, floorf(hp_dmg * XTianqiNoX6.steal_mult(u, t) * float(heal.heal_pct) / 100.0 * heal_mult(logic, u, low)), "ally_heal", logic.state)  # 去全队 ×6：按 ×6 前的伤害回（O-470）；T963：吃受疗
			if heal_v > 0.0:
				logic.gain_hp(low, heal_v)
	if t.is_dead() and not f.killed.has(t):
		f.killed.append(t)
		f.overflow = maxf(0.0, hp_dmg - float(f.get("cur_hp", 0.0)))
	elif SEQ_KILLS and t.immortal and t.hp <= 0.0 and float(f.get("cur_hp", 0.0)) > 0.0 and not f.killed.has(t):
		# T232：动作序列挂着 IMMORTAL，这一击打到 0 血也不倒（序列收尾解除时才倒）：先记待定击倒与这一击的溢出，end_action 再认。
		# 只认「这一击之前还有血」的那一击（同一目标后面的段打在 0 血上不改溢出）；中途被救回再打到 0 的，按最后一次算
		var pend: Array = f.get("pending", [])
		pend.erase(t)
		pend.append(t)
		f.pending = pend
		var over: Dictionary = f.get("pending_over", {})
		over[t] = [maxf(0.0, hp_dmg - float(f.cur_hp)), int(t.immortal_rescues)]  # 溢出＋记下时的救回次数（R1 P3-1）
		f.pending_over = over


## 判决：最大生命 × max_hp_pct%（＋当头棒喝按已损生命加），生命高于线 ×（殉真印），以身饲虎这次 ×
static func judgment_value(logic, u, f: Dictionary) -> float:
	var pct := float(_p(logic, u, "judgment:on_attack").get("max_hp_pct", 0))
	var ramp := _p(logic, u, "judgment_lost_hp_ramp")
	if not ramp.is_empty() and u.mhp > 0.0:
		pct += floorf((1.0 - u.hp / u.mhp) * 100.0 / float(ramp.per_lost_pct)) * float(ramp.add_max_hp_pct)
	var v: float = u.mhp * pct / 100.0
	var high := _p(logic, u, "judgment_mult_high_hp")
	if not high.is_empty() and u.hp > u.mhp * float(high.above_pct) / 100.0:
		v *= float(high.mult)
	if bool(f.get("sacrifice", false)):
		v *= float(_p(logic, u, "sacrifice_hp").get("judgment_mult", 1))
	return floorf(v)


## 落星：敌方全体，随机元素（真印打弱点系），危楼每第 n＋1 颗换陨月，天书集页
static func _star_fall(logic, u, base: float) -> void:
	var st := _store(logic)
	var un := _unit(logic, u)
	un.stars = int(un.stars) + 1
	var moon := _p(logic, u, "star_moon")
	if not moon.is_empty() and int(un.stars) % (int(moon.every_stars) + 1) == 0:
		base *= float(moon.mult)
	var els: Array = TUNE.star_elements
	var e := int(els[int(logic._int(0, els.size() - 1, "qiyin_star_element"))])
	var weak := _has(logic, u, "star_fall_weakness")
	var targets: Array = logic.enemies.filter(func(x): return x.is_alive())
	for t in targets:
		var ee := e
		if weak:
			ee = _weakest(t, els)
		_lose_hp(logic, t, floorf(base * maxf(0.0, t.element_rate(ee))), st.logs)
	var pages := _p(logic, u, "star_pages")
	if not pages.is_empty():
		if not un.pages.has(e):
			un.pages.append(e)
		if un.pages.size() >= int(pages.kinds):
			un.pages = []
			for t in logic.enemies:
				_unit(logic, t).resist_down = int(pages.turns) + 1


static func _weakest(t, els: Array) -> int:
	var best := int(els[0])
	for e in els:
		if t.element_rate(int(e)) > t.element_rate(best):
			best = int(e)
	return best


## 行动结束（act 收尾）：击倒后再动、连斩、溢出、攒段横扫、弓与冠再射、震印放两次、补刀
static func end_action(logic, u, skill) -> Array:
	var logs := []
	if not _active(logic):
		return logs
	var st := _store(logic)
	var f: Dictionary = st.act
	st.act = {}
	if f.is_empty() or not is_same(f.u, u) or not (u is XActor) or skill == null or skill.is_empty():
		logs.append_array(take_logs(logic))
		return logs
	var un := _unit(logic, u)
	confirm_pending(f)
	fu_open(logic, u)  # T240：追加击倒窗口（派生／再释放／追加释放打倒的记这里，followup_settle 结算）
	st.depth = int(st.depth) + 1
	# 击倒相关
	if not f.killed.is_empty() and u.is_alive():
		un.kills = int(un.kills) + f.killed.size()
		if _has(logic, u, "overkill_carry") and float(f.get("overflow", 0.0)) > 0.0:
			var nx = _next_enemy(logic, f.killed[-1])
			if nx != null:
				_lose_hp(logic, nx, floorf(float(f.overflow) * XTianqiNoX6.dr(nx) / XTianqiNoX6.dr(f.killed[-1])), st.logs)  # T996：两只怪折血倍率不同时按血条比例带过去
		logs.append_array(_chain_slash(logic, u))
	# 攒段横扫
	if int(un.burst) > 0 and _has(logic, u, "hit_count_burst") and u.is_alive() and XTianqiLedger.take_derived(logic, u, "qiyin.hit_count_burst"):
		var b := _p(logic, u, "hit_count_burst")
		un.burst = int(un.burst) - 1
		for e in logic.enemies.filter(func(x): return x.is_alive()):
			for i in int(b.bonus_hits):
				if e.is_dead():
					break
				logs.append_array(_derived(logic, u, u.attack_skill(), e, 1.0))  # derived:qiyin.hit_count_burst
	# 弓与冠：单体技能再射一次
	var rep := _p(logic, u, "single_skill_repeat")
	if not rep.is_empty() and int(skill.get("scope", 0)) == 1 and not u.is_attack(skill) and not logic.unleashed(u) and _is_damage(skill) and not f.targets.is_empty():
		if logic._float("qiyin_repeat") < float(rep.chance_pct) / 100.0:
			var t = f.targets[0] if f.targets[0].is_alive() else _random_enemy(logic)
			if t != null and XTianqiLedger.take_derived(logic, u, "qiyin.single_skill_repeat"):
				logs.append_array(_derived(logic, u, skill, t, float(rep.dmg_pct) / 100.0))  # derived:qiyin.single_skill_repeat
	# 震印 5 件：这个技能再放一次（不付费；T826 保留每 3 回合本身不动，走再释放保护：不触发再动／再释放／冷却推进）
	# T826 R2：照首放计划重放（段数、目标、序列、变招后的 skill 都和首放一致）；词条模块关着没有计划时退回逐个目标打一下
	var plan := XTianqiAffixBattle.recast_plan(logic, u) if bool(f.double) and XTianqiLedger.uncap_actions_on() else {}
	var empty_cast: bool = plan.has("kamado") and (plan.kamado as Dictionary).is_empty()
	if bool(f.double) and u.is_alive() and not empty_cast and XTianqiLedger.take_extra(logic, u, "qiyin.double", true):
		if not plan.is_empty():
			logs.append_array(XTianqiAffixBattle._tagged(XTianqiAffixBattle.replay_skill(logic, u, plan.skill, plan), "特效"))
		else:
			for t in f.targets:
				if t.is_alive():
					logs.append_array(_derived(logic, u, skill, t, 1.0))  # recast:qiyin.double
	st.depth = int(st.depth) - 1
	# 击倒后再行动一次（红印 5 件、灰真印、夺和大刀；同名只算一条，每回合 per_turn 次）
	if not f.killed.is_empty():
		_kill_extra(logic, u)
	# 补刀：队友这次行动打到的目标低于线，持有者追一刀
	for h in logic.actors:
		if is_same(h, u) or not h.is_alive() or not h.can_move():
			continue
		var fu := _p(logic, h, "ally_followup_execute")
		if fu.is_empty():
			continue
		var hu := _unit(logic, h)
		var n := 0
		for t in f.targets:
			if int(hu.followups) >= int(fu.per_turn) or n >= int(TUNE.followup_max_per_action):
				break
			if t.is_alive() and t.hp < t.mhp * float(fu.below_pct) / 100.0:
				if logic.end_turn_audit:
					XTianqiHpAudit.note_target_dep_of(logic, t, "qiyin:ally_followup_execute")
				hu.followups = int(hu.followups) + 1
				n += 1
				st.depth = int(st.depth) + 1
				logs.append_array(_derived(logic, h, h.attack_skill(), t, 1.0))  # derived:qiyin.ally_followup_execute（次数＝装备表 per_turn）
				st.depth = int(st.depth) - 1
	logs.append_array(take_logs(logic))
	return logs


## 送行连斩：击倒后对随机敌人补一刀，带 chain 的打倒了再连（最多 TUNE.chain_max 次）
static func _chain_slash(logic, u) -> Array:
	var logs := []
	var chain := _p(logic, u, "kill_chain_slash")
	if chain.is_empty():
		return logs
	var n := 0
	var again := true
	var fu := _fu(logic)
	var chaining := bool(chain.get("chain", false))
	if not fu.is_empty():
		fu.chaining = chaining  # R1 P1-2：chain 为真时这里打倒的已在本循环里连过，结算不再拿它们重开连斩
	while again and n < int(TUNE.chain_max) and u.is_alive():
		var nx = _random_enemy(logic)
		if nx == null or not XTianqiLedger.take_derived(logic, u, "qiyin.kill_chain_slash"):  # 回合预算：派生攻击每回合次数（期三）
			break
		n += 1
		logs.append_array(_derived(logic, u, u.attack_skill(), nx, float(chain.dmg_pct) / 100.0))  # derived:qiyin.kill_chain_slash
		again = chaining and nx.is_dead()
	if not fu.is_empty():
		fu.chaining = false
		fu.chain_runs = int(fu.chain_runs) + 1
	return logs


## 击倒后再行动一次（同名只算一条，每回合 per_turn 次，占回合预算）
static func _kill_extra(logic, u) -> void:
	var ka := _p(logic, u, "kill_extra_action")
	var un := _unit(logic, u)
	if not ka.is_empty() and u.is_alive() and int(un.extra_used) < int(ka.per_turn) and XTianqiLedger.take_extra(logic, u, "qiyin.kill_extra_action"):
		un.extra_used = int(un.extra_used) + 1
		logic.current_order.push_front(u)  # 追加行动：占回合预算（期三）


# ---- 追加出手的击倒（T240，D223 乙）----

static func _fu(logic) -> Dictionary:
	return logic.get_meta(FU_META) if logic != null and logic is Object and logic.has_meta(FU_META) else {}


## 开窗口（七印 end_action；七印没开时词条 end_action 开）：同一行动者已开着就不动
static func fu_open(logic, u) -> void:
	if not FOLLOW_KILLS or not (u is XActor) or logic == null:
		return
	var fu := _fu(logic)
	if not fu.is_empty() and is_same(fu.u, u):
		return
	logic.set_meta(FU_META, _fu_new(u))


static func _fu_new(u) -> Dictionary:
	return {"u": u, "kills": [], "chained": [], "lethal": [], "watch": false, "chaining": false, "chain_runs": 0}


static func fu_clear(logic) -> void:
	if logic != null and logic is Object and logic.has_meta(FU_META):
		logic.remove_meta(FU_META)


## 追加出手前：窗口开着且出手的是这次行动者，返回此刻还活着的敌人，并开始记这次出手的致命一击（fu_mark）；否则空。只读，不取随机数
static func fu_snap(logic, u) -> Array:
	if XTianqiLedger.is_recast(logic):
		return []
	var fu := _fu(logic)
	if fu.is_empty() or not is_same(fu.u, u):
		return []
	fu.watch = true
	return logic.enemies.filter(func(e): return e.is_alive())


## 每次 apply 之后（after_apply 开头，七印没开也跑）：窗口在记、出手的是行动者本人、打的是敌人，这一击之后目标倒了或 0 血挂 IMMORTAL，记成致命一击。
## 反击阶段（敌人出手、反伤打敌人）出手的不是行动者，不记；连命同步倒下的没挨这一击，不记
static func fu_mark(logic, u, t, r: Dictionary) -> void:
	if XTianqiLedger.is_recast(logic):
		return
	var fu := _fu(logic)
	if fu.is_empty() or not bool(fu.watch) or not is_same(fu.u, u) or not (t is XEnemy):
		return
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	if (t.is_dead() or (t.immortal and t.hp <= 0.0)) and not fu.lethal.has(t):
		fu.lethal.append(t)


## 追加出手后：fu_snap 时活着、这次出手里挨过行动者的致命一击、现在真倒下的，记给行动者（序列追加招在序列跑完后调，IMMORTAL 已解除）
static func fu_note(logic, u, before: Array) -> void:
	if XTianqiLedger.is_recast(logic):
		return
	var fu := _fu(logic)
	if fu.is_empty() or not is_same(fu.u, u):
		return
	fu.watch = false
	for e in before:
		if e.is_dead() and fu.lethal.has(e) and not fu.kills.has(e):
			fu.kills.append(e)
			if bool(fu.chaining):
				fu.chained.append(e)
	fu.lethal = []


## act 收尾（七印 end_action、词条再释放、技能追加释放都跑完之后）：结算追加出手打倒的敌人。
## 每轮：词条斩获（一次行动一次）；七印开着时再加击杀叠层、送行连斩（这一轮有不是原样「送行」自己连出来的击倒才开）、击倒再动；
## 这一轮连斩又打倒的进下一轮，最多 FOLLOW_KILL_MAX 轮。
## 结果记在 FU_LAST_META（rounds 结算了几轮、left 到上限时没结算的击倒数、chain_runs 结算里开了几次连斩），专项读
static func followup_settle(logic, u, _skill) -> Array:
	var logs := []
	var fu := _fu(logic)
	fu_clear(logic)
	if fu.is_empty() or not is_same(fu.u, u):
		return logs
	var qa := _active(logic)
	var kills: Array = fu.kills
	var chained: Array = fu.chained
	var rounds := 0
	var runs := 0
	while not kills.is_empty() and rounds < FOLLOW_KILL_MAX and u.is_alive():
		rounds += 1
		var nxt := _fu_new(u)
		logic.set_meta(FU_META, nxt)
		XTianqiAffixBattle.followup_harvest(logic, u)
		XTianqiSuitFixed.followup_kill(logic, u)  # T721：#24 饮魔追加出手击倒同样按每次行动最多 1 次结算
		if qa:
			var un := _unit(logic, u)
			un.kills = int(un.kills) + kills.size()
			if kills.any(func(e): return not chained.has(e)):
				var st := _store(logic)
				st.depth = int(st.depth) + 1
				logs.append_array(_chain_slash(logic, u))
				st.depth = int(st.depth) - 1
				runs += int(nxt.chain_runs)
			_kill_extra(logic, u)
		fu_clear(logic)
		kills = nxt.kills
		chained = nxt.chained
	logic.set_meta(FU_LAST_META, {"rounds": rounds, "left": kills.size(), "chain_runs": runs})
	if qa:
		logs.append_array(take_logs(logic))
	return logs


## T232：待定击倒（序列 IMMORTAL 下打到 0 血的）在行动收尾时认：此刻真倒下的记进 killed（按打倒先后），溢出取最后一个；
## 不死（打到 0 血不倒）、序列里被救回或复活的不算。SEQ_KILLS 关着时 pending 恒空
## R1 P3-1：记下待定之后又被救回过（不经 after_apply 的序列 HP＋、复活等，XBattler.immortal_rescues 变了），
## 之后再被不经 after_apply 的路子弄倒（序列 HP－、收尾 ADD STATE 1）：击倒照算，旧溢出作废记 0；再挨致命一击的照最后一击重记
static func confirm_pending(f: Dictionary) -> void:
	var pend: Array = f.get("pending", [])
	var over: Dictionary = f.get("pending_over", {})
	for t in pend:
		if t.is_dead() and not f.killed.has(t):
			f.killed.append(t)
			var o = over.get(t, [0.0, 0])
			f.overflow = float(o[0]) if o is Array and int(o[1]) == int(t.immortal_rescues) else 0.0
	f.pending = []
	f.pending_over = {}


## 派生的一击（连斩、横扫、再射、放两次、补刀）：直接 apply，伤害 × scale，不付费、不再触发派生
static func _derived(logic, u, skill: Dictionary, t, scale: float) -> Array:
	var st := _store(logic)
	var prev := float(st.scale)
	var prev_act: Dictionary = st.act
	st.scale = scale
	st.act = {"u": u, "skill": skill, "hits": 0, "per_target": {}, "planned": 1, "weight": 0, "mp_bonus": 0.0, "idle": false,
		"judged": {}, "star": true, "killed": [], "targets": [], "sacrifice": false, "double": false, "hit_on_holder": {}, "derived": true}
	var before := fu_snap(logic, u)  # T240：行动者自己的派生打倒的记进追加击倒窗口（补刀是队友出手，不记）
	var r: Dictionary = logic.apply(u, skill, t)
	fu_note(logic, u, before)
	logic.mark_views([r])  # 这一击打完当场取画面快照（多段打同一目标时逐段的血量，评审 v0.1 第 8 条）
	st.act = prev_act
	st.scale = prev
	return [{"type": "action", "user": u, "skill": skill, "views": logic.views()}, r]


static func take_logs(logic) -> Array:
	if not _active(logic):
		return []
	var st := _store(logic)
	var out: Array = st.logs
	st.logs = []
	return out


# ---- 伤害乘区（XActorDamageHooks.capture 调；只做加和乘） ----

static func damage_ops(item: Dictionary, a, b) -> Array:
	var logic = XAlienBattle.active_logic()
	if not _active(logic) or a == null or b == null:
		return []
	var ops := []
	var type := int(item.get("damage", {}).get("type", 0))
	if type == 3:
		for x in [["healingMultiplier", heal_mult(logic, a, null)], ["healingTaken", heal_taken_mult(logic, b)]]:
			if x[1] != 1.0:
				ops.append({"op": "mul", "field": x[0], "value": x[1]})
		return ops
	if not type in [1, 5]:
		return ops
	var st := _store(logic)
	var mult := 1.0
	# 伤害加成总账期二（XTianqiLedger.POOL_QIYIN，D16＝乙：数不动只归池）：每条条件增伤记成 [池, x]；
	# 归池时 ＋x 进各自的池（skill＝①normalAdd、element＝②elementAdd、bonus＝③finalAdd），关掉回到各自 ×(1＋x) 连乘进 finalMultiplier。
	var terms := []
	var derived_scale := 1.0
	if a is XActor and b is XEnemy:
		var f: Dictionary = st.act if not st.act.is_empty() and is_same(st.act.u, a) else {}
		derived_scale = float(st.scale)
		# LAZY_ATTACK：是不是普攻只影响三条（范围技、技能伤、封技普攻），三条都没有时它们的值都是 0，不去问 is_attack（只读，结果不变）
		var need_kind := not LAZY_ATTACK or _has(logic, a, "aoe_skill_dmg_pct") or _has(logic, a, "skill_dmg_pct") or _has(logic, a, "silenced_normal_attack_dmg_pct") or _has(logic, a, "combo_hit_ramp_pct")
		var attack: bool = a.is_attack(item) if need_kind else false
		var skillish := not attack or _has(logic, a, "normal_attack_as_skill") or XTianqiBreaker.attack_as_skill(a, item)
		var es := _elements(item, a)
		var elemental := es.any(func(e): return int(e) > 1)
		var un := _unit(logic, a)
		var bu := _unit(logic, b)
		var lost_b: float = 1.0 - b.hp / b.mhp if b.mhp > 0.0 else 0.0
		terms.append(["bonus", minf(float(_p(logic, a, "dmg_per_target_debuff_pct").get("max", 0)), debuff_count(logic, b) * float(_p(logic, a, "dmg_per_target_debuff_pct").get("value", 0))) / 100.0])
		if int(item.get("scope", 0)) in TUNE.aoe_scopes and skillish:
			terms.append(["skill", float(_p(logic, a, "aoe_skill_dmg_pct").get("value", 0)) / 100.0])
		var ks := _p(logic, a, "kill_stack_dmg_pct")
		if not ks.is_empty():
			terms.append(["bonus", mini(int(un.kills), int(ks.max_stacks)) * float(ks.value) / 100.0])
		if not f.is_empty() and int(f.weight) > 0:
			terms.append(["bonus", int(f.weight) * float(_p(logic, a, "weight_stack").per_stack_pct) / 100.0])
			var full := _p(logic, a, "weight_full_crit")
			if not full.is_empty() and int(f.weight) >= int(full.stacks):
				ops.append({"op": "add", "field": "criticalAdd", "value": float(full.crit_dmg_pct) / 100.0})
		var lt := _p(logic, a, "low_hp_target_dmg_pct")
		if not lt.is_empty() and b.hp < b.mhp * float(lt.below_pct) / 100.0:
			terms.append(["bonus", float(lt.value) / 100.0])
		var ls := _p(logic, a, "low_self_hp_dmg_pct")
		if not ls.is_empty() and a.mhp > 0.0:
			terms.append(["bonus", float(ls.max) / 100.0 * clampf(1.0 - a.hp / a.mhp, 0.0, 1.0)])
		if int(un.cheat_turns) > 0:
			terms.append(["bonus", float(_p(logic, a, "cheat_death").get("dmg_pct", 0)) / 100.0])
		if elemental:
			terms.append(["element", float(_p(logic, a, "element_dmg_pct").get("value", 0)) / 100.0])
			terms.append(["bonus", int(un.switch) * float(_p(logic, a, "element_switch_stack").get("per_stack_pct", 0)) / 100.0])
			if int(bu.resist_down) > 0 and not XTianqiElements.deck_on(logic.state):
				ops.append({"op": "mul", "field": "incomingMultiplier", "value": 1.0 - float(_p_any(logic, "star_pages").get("value", 0)) / 100.0})
		var sa := _p(logic, a, "single_action_dmg_pct")
		if not sa.is_empty() and not f.is_empty() and not f.has("derived") and int(un.acted) <= 1 and not logic.current_order.has(a):
			terms.append(["bonus", float(sa.value) / 100.0])
		var er := _p(logic, a, "execute_ramp")
		if not er.is_empty():
			terms.append(["bonus", floorf(lost_b * 100.0 / float(er.per_lost_pct)) * float(er.value) / 100.0])
		if skillish:
			terms.append(["skill", float(_p(logic, a, "skill_dmg_pct").get("value", 0)) / 100.0])
		var bl := _p(logic, a, "boss_low_hp_dmg_pct")
		if not bl.is_empty() and XTianqiCombat.boss_or(b, XBossStatus.is_boss(b)) and b.hp < b.mhp * float(bl.below_pct) / 100.0:
			terms.append(["bonus", float(bl.value) / 100.0])
		if not f.is_empty():
			terms.append(["bonus", float(f.mp_bonus)])
			if bool(f.idle):
				terms.append(["bonus", float(_p(logic, a, "idle_charge").get("dmg_pct", 0)) / 100.0])
			var idx := int(f.per_target.get(b, 0))
			var rp := _p(logic, a, "combo_hit_ramp_pct")
			var ramp := int(rp.get("value", 0))
			terms.append(["bonus", (int(f.hits) * ramp if bool(rp.get("per_seg", false)) else mini(logic._seg_set * ramp, int(XTianqiAttackLine._d().get("ramp_max_pct", 15))) if attack else 0) / 100.0])  # 红印只管普攻：按第几套涨，尾击照轮到的那档；止戈照自己写的逐段涨
			var lh := _p(logic, a, "last_hit_mult")
			if not lh.is_empty() and idx == int(f.planned) - 1 and not XTianqiAttackLine.is_tail(logic):
				terms.append(["bonus", float(lh.mult) - 1.0])  # 大刀阔斧末段 ×2 → 归池后 ＋100% 进③
		if attack and not a.traits_set(XBattler.TRAIT_STYPE_SEAL).is_empty():
			terms.append(["bonus", float(_p(logic, a, "silenced_normal_attack_dmg_pct").get("value", 0)) / 100.0])
		var ig := _p(logic, a, "ignore_def_pct")
		if not ig.is_empty():
			var keep := 1.0 - float(ig.value) / 100.0
			ops.append({"op": "mul", "field": "physicalDefenseRate", "value": keep})
			ops.append({"op": "mul", "field": "magicalDefenseRate", "value": keep})
	var taken := 1.0
	if b is XActor:
		taken *= 1.0 + float(_p(logic, b, "dmg_taken_pct").get("value", 0)) / 100.0
		if int(_unit(logic, b).ward) > 0:
			taken *= 1.0 + float(_p_any(logic, "support_ally_dmg_taken_pct").get("value", 0)) / 100.0
	if not XTianqiLedger.pool_on("POOL_QIYIN"):
		mult *= derived_scale
		for t in terms:
			mult *= 1.0 + float(t[1])
		mult *= taken
		if mult != 1.0:
			ops.append({"op": "mul", "field": "finalMultiplier", "value": mult})
		return ops
	var sums := {"skill": 0.0, "element": 0.0, "bonus": 0.0}
	for t in terms:
		sums[t[0]] = float(sums[t[0]]) + float(t[1])
	if sums.skill != 0.0:
		ops.append({"op": "add", "field": "normalAdd", "value": sums.skill})
	if sums.element != 0.0:
		for e in range(0, 16):  # 这一下落在哪一系都算（原来是整下乘，候选元素里哪个都吃到）
			ops.append({"op": "add", "field": "elementAdd", "element": e, "value": sums.element})
	if sums.bonus != 0.0:
		ops.append({"op": "add", "field": "finalAdd", "value": sums.bonus})
	if derived_scale != 1.0:
		ops.append({"op": "mul", "field": "finalMultiplier", "value": derived_scale, "src": "qiyin_derived"})  # 派生一击的伤害系数（再射 50% 等）：机制，不是加成
	if taken != 1.0:
		ops.append({"op": "mul", "field": "incomingMultiplier", "value": taken})  # 打到我方：承伤（靶）
	return ops


## 治疗倍率：施放者默印 2 件；目标弓与冠代价、病从口入满疫
static func heal_mult(logic, a, b) -> float:
	var m := 1.0
	if a is XActor:
		m *= 1.0 + float(_p(logic, a, "heal_shield_pct").get("value", 0)) / 100.0
	return maxf(0.0, m * heal_taken_mult(logic, b))


## heal_mult 里目标那一半（受到的治疗）：弓与冠代价、病从口入满疫
static func heal_taken_mult(logic, b) -> float:
	var m := 1.0
	if b is XActor:
		m *= 1.0 + float(_p(logic, b, "heal_taken_pct").get("value", 0)) / 100.0
	if b is XEnemy and int(_unit(logic, b).plague) > 0:
		var src = _unit(logic, b).plague_src
		var fp := _p(logic, src, "full_plague_heal_taken_pct") if src != null else {}
		if not fp.is_empty() and int(_unit(logic, b).plague) >= int(_p(logic, src, "plague_stack").get("max_stacks", 10)):
			m *= 1.0 + float(fp.value) / 100.0
	return maxf(0.0, m)


## 全队里谁有这个效果就取谁的参数（庇护、元素抗性降低这类挂在目标身上的）
static func _p_any(logic, code: String) -> Dictionary:
	for a in logic.actors:
		var p := _p(logic, a, code)
		if not p.is_empty():
			return p
	return {}


## 目标身上的减益种数（占位口径）：能力减益每项一种，疫一种，元素抗性降低一种，少动一次一种
static func debuff_count(logic, b) -> int:
	var n := 0
	for lv in b.buffs:
		if int(lv) < 0:
			n += 1
	var u := _unit(logic, b)
	for k in ["plague", "resist_down", "lose_next"]:
		if int(u[k]) > 0:
			n += 1
	return n


# ---- 扣血、消耗、暴击、复活 ----

## executeHpDamage 最外层：殉印 3 件替生命最低的队友挡一半；灰印 5 件免死（死期无效）
static func hp_damage(logic, _u, t, value: float) -> float:
	return cheat_death(logic, t, guard_share(logic, t, value))


## 前半：殉印 3 件替挡。T599 起和免死拆开，execute_hp_damage 在中间接器灵挡灾（殉印替伤 → 挡灾 → 免死）
static func guard_share(logic, t, value: float) -> float:
	if not _active(logic) or value <= 0.0 or not (t is XActor) or not t.is_alive():
		return value
	var st := _store(logic)
	if int(st.get("guarding", 0)) == 0:
		var low = _lowest(logic.actors, true)  # T234：敌方序列招里我方挂 IMMORTAL，0 血的（必倒）不当生命最低的
		if is_same(low, t):
			for g in logic.actors:
				var gp := _p(logic, g, "guard_lowest_ally")
				if not is_same(g, t) and _alive_for_pick(g) and not gp.is_empty():  # 0 血挂 IMMORTAL 的不替挡（扣不动血＝白挡）
					var share := floorf(value * float(gp.share_pct) / 100.0)
					st.guarding = 1
					_lose_hp(logic, g, share, st.logs)
					st.guarding = 0
					value -= share
					break
	return value


## 后半：灰印 5 件免死（死期无效）
static func cheat_death(logic, t, value: float) -> float:
	if not _active(logic) or value <= 0.0 or not (t is XActor) or not t.is_alive():
		return value
	var cd := _p(logic, t, "cheat_death")
	var un := _unit(logic, t)
	if not cd.is_empty() and not doom_kill and int(un.cheat_used) < int(cd.per_battle) and value >= t.hp + t.shield and not XTianqiDeathAlien.breaks_saves(logic):  # 骑士队长：保命失效
		un.cheat_used = int(un.cheat_used) + 1
		un.cheat_turns = int(cd.turns) + 1
		value = maxf(0.0, t.hp + t.shield - float(cd.hp))
	return value


## 技能消耗倍率（黑印 2 件 −15%、天平 ×2）
static func cost_mult(a, skill: Dictionary) -> float:
	var logic = XAlienBattle.active_logic()
	if not (a is XActor) or not on():
		return 1.0
	var fx: Dictionary = effects(logic if _active(logic) else null, a)
	var m := 1.0 + float(fx.get("skill_cost_pct", {}).get("value", 0)) / 100.0
	m *= float(fx.get("skill_cost_mult", {}).get("mult", 1.0))
	if _active(logic) and int(_unit(logic, a).free_skill) > 0:
		m = 0.0
	return maxf(0.0, m)


static func cost(a, skill: Dictionary, c: Dictionary) -> Dictionary:
	var m := cost_mult(a, skill)
	if m == 1.0:
		return c
	return {"mp": maxi(0, floori(float(c.mp) * m)), "tp": maxi(0, floori(float(c.tp) * m))}


## 暴击率：黑印 5 件一次用掉 5 层必定暴击
static func cri(logic, u, cri_rate: float) -> float:
	if not _active(logic) or not (u is XActor):
		return cri_rate
	var f: Dictionary = _store(logic).act
	var full := _p(logic, u, "weight_full_crit")
	if not f.is_empty() and is_same(f.u, u) and not full.is_empty() and int(f.weight) >= int(full.stacks):
		return 1.0
	return cri_rate


## 灰镰代价：佩戴者不能被复活
static func blocks_revive(b) -> bool:
	var logic = XAlienBattle.active_logic()
	return _active(logic) and b is XActor and _has(logic, b, "no_revive")


## 最大生命倍率（殉印 2 件），XActor.param_rate 用；不在战斗中也算（按身上的套装）
static func param_rate(a, i: int) -> float:
	if i != 0 or not ENABLED or not (a is XActor):
		return 1.0
	var counts := live_set_counts(a)
	if counts.is_empty() or not on():
		return 1.0
	for seal in counts:
		for c in [2, 3, 5]:
			if int(counts[seal]) >= c:
				for fx in XTianqiQiyinGear.set_bonus(seal, c):
					if str(fx.get("code", "")) == "max_hp_pct":
						var sfx := _scale_set_fx(a, c, fx)
						return 1.0 + float(sfx.value) / 100.0
	return 1.0


static func is_silence_skill(skill) -> bool:
	return SILENCE_SKILL and skill is Dictionary and int(TUNE.silence_skill_id) > 0 and int(skill.get("id", 0)) == int(TUNE.silence_skill_id)


## BattleLogic.battle_skills：默印 5 件的人战斗技能列表多出「万籁俱寂」
static func battle_skills(a) -> Array:
	if not SILENCE_SKILL or not ENABLED or not (a is XActor) or int(TUNE.silence_skill_id) <= 0 or not on():
		return []
	if fold(gear_effects(a)).get("grant_skill_silence_all", {}).is_empty():
		return []
	var rec := XDB.rec("Skills", int(TUNE.silence_skill_id))
	return [] if rec.is_empty() else [rec]


## BattleLogic.can_use（经 XTianqiQiyinRule.can_use）：「万籁俱寂」本场用满 per_battle 次、或没穿满 5 件时不能放
static func skill_usable(logic, a, skill) -> bool:
	if not is_silence_skill(skill):
		return true
	if not (a is XActor):
		return false
	var p: Dictionary = _p(logic, a, "grant_skill_silence_all") if _active(logic) else fold(gear_effects(a)).get("grant_skill_silence_all", {})
	if p.is_empty():
		return false
	return not _active(logic) or int(_unit(logic, a).silence_used) < int(p.get("per_battle", 1))


## 默印 5 件附带技能：敌方全体沉默、我方下回合技能不耗魔法和 TP（每场 per_battle 次）。放「万籁俱寂」时 begin_action 调
static func use_silence_all(logic, u) -> bool:
	var p := _p(logic, u, "grant_skill_silence_all")
	if p.is_empty():
		return false
	var un := _unit(logic, u)
	if int(un.silence_used) >= int(p.per_battle):
		return false
	un.silence_used = int(un.silence_used) + 1
	for e in logic.enemies:
		_unit(logic, e).silenced = int(p.silence_turns) + 1
	for a in logic.actors:
		_unit(logic, a).free_skill = int(p.free_turns) + 1
	return true


## 沉默中（默印 5 件）：只能普攻、防御、用物品
static func silenced(logic, b) -> bool:
	return _active(logic) and int(_unit(logic, b).silenced) > 0


# ---- 小工具 ----

static func _is_damage(skill: Dictionary) -> bool:
	return skill != null and not skill.is_empty() and int(skill.get("damage", {}).get("type", 0)) in [1, 5]


static func _adds_buff(skill: Dictionary) -> bool:
	for eff in skill.get("effects", []):
		if int(eff.get("code", 0)) in [21, 31]:
			return true
	return false


static func _elements(skill: Dictionary, a) -> Array:
	if skill == null or skill.is_empty() or not skill.has("damage"):
		return []
	return XDamage.action_elements(skill, a)


## pick＝true：按 DOWN_RULE 口径挑（0 血挂 IMMORTAL 的不算）；默认只看 is_alive
static func _lowest(list: Array, pick := false):
	var best = null
	for a in list:
		if (_alive_for_pick(a) if pick else a.is_alive()) and a.mhp > 0.0 and (best == null or a.hp / a.mhp < best.hp / best.mhp):
			best = a
	return best


static func _next_enemy(logic, t):
	var i: int = logic.enemies.find(t)
	for k in range(1, logic.enemies.size()):
		var e = logic.enemies[(i + k) % logic.enemies.size()]
		if _alive_for_pick(e) and not is_same(e, t):  # T234：疫满层穿透不穿到 0 血挂 IMMORTAL 的（必倒）身上
			return e
	return null


static func _random_enemy(logic):
	var alive: Array = logic.enemies.filter(func(e): return e.is_alive())
	if alive.is_empty():
		return null
	return alive[int(logic._int(0, alive.size() - 1, "qiyin_target"))]


## 行动外的生命损失（判决、疫、落星、溢出、处决、替挡）：护盾先吸收，弹字，倒下记阵亡
static func _lose_hp(logic, t, n: float, logs: Array) -> void:
	if n <= 0.0 or t == null or not t.is_alive():
		return
	n = XTianqiQiyinDragonRun.hp_damage(logic, t, n)  # T793：额外扣血也认首领机制锁——七首之龙只打到本段底
	n = XTianqiHorsemen.extra_loss(logic, t, n)  # 生存战骑士锁血（留 1 点）、混子之盾累计；数值本身不变，只夹上限、记累计
	if n <= 0.0:
		return
	var before: float = t.hp
	var v: float = t.absorb_shield(n)
	t.hp = maxf(0.0, t.hp - v)
	t.refresh_resources()
	logs.append({"type": "regen", "target": t, "hp": before - t.hp, "views": logic.views([t])})
	if t.hp <= 0.0:
		logic._die(t)
		logs.append({"type": "collapse", "target": t, "views": logic.views([t])})
