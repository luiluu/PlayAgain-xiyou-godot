extends Node
## T884 技能 11～13 级和 13 级新效果（XTianqiSkillPeak）：总开关、三个分开关默认关／各自独立。
## 一、数据表和归并表对得上，绵长名单逐个过硬条件；二、关着逐点不变，10 级以内每个技能号的伤害也不变，11～13 级是 1.40、1.50、1.60；
## 三、和 T873 词条一起开，10＋1～3 级真的有效果；四、余势：只留一份、后盖前、不给爆发大招，六种被动追击不吃不抢；孤敌、破绽先手、熟手各一例，只取最高；
## 五、治疗量、盈护（连放 10 次不过 8%、和回春取高）、复活生命；六、消耗、没消耗的回 TP、天籁冷却、绵长；
## 七、内部追加招、持续伤害、持续回复；八、手写名单：茈、宿傩、渡鸦、奈叶、流萤；九、选招预览和实战一致；十、敌人、西游档不动、换一场清零。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DAMAGE := ["爆发", "大招", "常规·全体", "常规·多段或随机", "常规·单体"]
var results: Array = []
var kit


## 命中、闪避、暴击钉死，别的照走同一颗种子
class Det extends XBattleLogic:
	func _float(reason: String) -> float:
		match reason:
			"hit", "add_state":
				return 0.0
			"evade", "critical", "tianqi_affix_recast", "tianqi_skill_follow", "counter", "breaker_derived_cri":
				return 0.9999
		return super._float(reason)


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL_NOW ", name, " ", JSON.stringify(detail).left(900))


func _state(lineup: Array, level := 60, key := "jianxian") -> XState:
	var s := XTianqi.start_new_game(3, key, lineup.slice(0, 5))
	s.orb_seed = 884002  # T893：固定存档种子（884001 恰好为 4 号掷出浓·哺主 +7 TP），避免 add_actor 绑本命法宝随机掷出「哺主」器灵词条导致 free_tp 偶现 +6/+7 TP
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	XState._become_current(s)
	s.actor_max_level = 80
	s.map_id = 4
	s.set_variable(20, 28)
	for i in s.battle_slots.size():
		s.battle_slots[i] = int(lineup[i]) if i < mini(4, lineup.size()) else 0
	for id in lineup:
		var a = s.actor(int(id))
		a.change_level_mv(level)
		a.recover_all()
	return s


func _battle(s: XState) -> XBattleLogic:
	var lg := Det.new()
	lg.setup(2, s, XBattleRandom.create("0000000000000884"))
	XAlienBattle._logic_ref = weakref(lg)
	for a in lg.actors:
		_full(a)
	return lg


func _full(a) -> void:
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 0.0
	a.cooldowns.clear()


func _switch(v: bool) -> void:
	XTianqiSkillPeak.ENABLED = v
	XTianqiSkillPeak.LEVELS = true
	XTianqiSkillPeak.EFFECTS = true
	XTianqiSkillPeak.SUPPORT = true


func _lv(a, id: int, lv: int) -> void:
	a.learn_skill(id)
	a.mastery_levels[id] = lv


## 主行动放一次，返回这一招打出的各段（只要本人本招的）；敌人打完补满，免得打死影响后面
func _cast(lg, a, id: int, t = null) -> Array:
	var sk := XDB.rec("Skills", id)
	a.mp = a.mmp
	a.tp = maxf(a.tp, 0.0)
	a.cooldowns.clear()
	var out := []
	for x in lg.act(a, sk, t if t != null else lg.enemies[0]):
		if x is Dictionary and x.get("type") == "hit" and is_same(x.get("user"), a) and int(x.get("skill", {}).get("id", 0)) == id:
			out.append(float(x.hp))
	for e in lg.enemies:
		e.state_ids.erase(1)
		e.hp = e.mhp
	return out


## 实际倍率：施放时每一段 XDamage 读到的新效果倍率
func _mult(lg, a, id: int) -> float:
	return XTianqiSkillPeak.effect_mult(XDB.rec("Skills", id), a, {"tianqi_logic": lg, "preview": true})


func _near(x: float, y: float, eps := 0.004) -> bool:
	return absf(x - y) <= eps * maxf(1.0, absf(y))


func _same(x: Array, y: Array) -> bool:
	return x.size() == y.size() and range(x.size()).all(func(i): return is_equal_approx(float(x[i]), float(y[i])))


func _run() -> void:
	kit = Kit.new("xiyou_tianqi_skill_peak")
	_check("default_on", XTianqiSkillPeak.ENABLED and XTianqiSkillPeak.LEVELS and XTianqiSkillPeak.EFFECTS and XTianqiSkillPeak.SUPPORT)
	_switch(false)  # T900 起默认开；下面先关掉走回退那一段，再打开走正文
	XTianqiSkillAffix.ENABLED = false  # 只测巅峰自己；和词条、等级一起开的在 _with_affix、_carry
	XTianqiSkillLevel.ENABLED = false
	_check("off_everywhere", not XTianqiSkillPeak.on())
	_tables()
	_levels()
	_with_affix()
	_carry()
	_passive()
	_others13()
	_healing()
	_costs()
	_extend()
	_inner()
	_hand()
	_preview()
	await _outside()
	_switch(false)
	XTianqiSkillAffix.ENABLED = false
	XTianqiSkillLevel.ENABLED = false
	XAlienBattle._logic_ref = null
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail).left(1500))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_skill_peak", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 一、表 ----

func _tables() -> void:
	var s := _state([2, 4, 14, 31])
	var c := XTianqiSkillPeak.conf()
	_check("numbers", c.damage_per_level == 0.1 and c.carry == {"爆发": 0.4, "大招": 0.8} and c.lone_foe == 0.1 and c.opener == 0.3 and c.practice == {"step": 0.02, "cap": 0.1}, c.carry)
	# 绵长：挂在功能招上、这招真的挂它、给自己人、按回合走、延长后短于冷却、没有免死多行动等
	var bad := []
	var groups: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH)).actors
	var owner := {}
	for aid in groups:
		for g in groups[aid].groups:
			for i in g.ids:
				owner[int(i)] = [int(aid), str(g.get("types", {}).get(str(int(i)), g.type))]
	for k in c.extend:
		var sk := XDB.rec("Skills", int(k))
		var cd := int(str(sk.meta.get("Cooldown", "0")))
		if not owner.has(int(k)) or owner[int(k)][1] != "功能" or not int(sk.scope) in [7, 8, 11]:
			bad.append([k, "招不对"])
		for sid in c.extend[k]:
			var st := XDB.rec("States", int(sid))
			if not sk.effects.any(func(e): return int(e.code) == 21 and int(e.dataId) == int(sid)):
				bad.append([k, sid, "这招不挂它"])
			if int(st.autoRemovalTiming) == 0 or int(st.maxTurns) + 1 >= cd:
				bad.append([k, sid, "回合", st.autoRemovalTiming, st.maxTurns, cd])
			if st.traits.any(func(t): return int(t.code) != 21) or RegEx.create_from_string("(?i)Replace Attack|<passiveHarmRe|Element Absorb|<Custom (?!Confirm)").search(str(st.note)) != null:
				bad.append([k, sid, "不是单纯加属性加伤害", st.traits, st.note])
			if XTianqiRunewords.is_debuff_state(int(sid)):
				bad.append([k, sid, "减益"])
	_check("extend_rules", bad.is_empty() and c.extend.size() == 13, bad)
	_check("hand_ids", c.pairs.keys().all(func(k): return owner[int(k)][0] == 180) and owner[8155] == [96, "功能"], owner.get(8155))
	_check("cornelia_split", owner[2377][1] == "常规·全体" and owner[2384][1] == "治疗" and owner[2385][1] == "治疗", owner[2384])
	_check("state_unused", s != null)


# ---- 二、等级 ----

func _levels() -> void:
	var groups: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH)).actors
	var s := _state([2, 4, 14, 31])
	var off_bad := []
	var low_bad := []
	var top_bad := []
	var n := 0
	for aid in groups:
		var a := XActor.new().setup(int(aid))
		for g in groups[aid].groups:
			for v in g.ids:
				var id := int(v)
				var type := str(g.get("types", {}).get(str(id), g.type))
				var item := XDB.rec("Skills", id)
				if item.is_empty():
					continue
				a.learn_skill(id)
				n += 1
				for lv in [0, 1, 7, 10, 11, 12, 13]:
					var base := XTianqiSkills.mastery_damage(1000.0, lv)
					XTianqiSkillPeak.ENABLED = false
					if XTianqiSkillPeak.mastered(item, a, 1000.0, lv) != base:
						off_bad.append([aid, id, lv])
					XTianqiSkillPeak.ENABLED = true
					var got := XTianqiSkillPeak.mastered(item, a, 1000.0, lv)
					if lv <= 10 or not type in DAMAGE:
						if got != base:
							low_bad.append([aid, id, lv, got])
					elif not is_equal_approx(got, 1000.0 * [1.4, 1.5, 1.6][lv - 11]):
						top_bad.append([aid, id, lv, got])
	_check("off_same_all_skills", n > 1000 and off_bad.is_empty(), [n, off_bad.slice(0, 5)])
	_check("ten_and_below_same", low_bad.is_empty(), low_bad.slice(0, 5))
	_check("top_140_150_160", top_bad.is_empty(), top_bad.slice(0, 5))
	# 实战一招：同一颗种子，开关只差这一个
	var hits := {}
	for mode in [[false, 10], [true, 10], [false, 13], [true, 11], [true, 12], [true, 13]]:
		s = _state([2, 4, 14, 31])
		_switch(mode[0])
		var lg := _battle(s)
		var a = lg.actors[0]
		_lv(a, 102, mode[1])
		hits[mode] = _cast(lg, a, 102)
	var b: float = hits[[false, 10]][0]
	_check("battle_off_equals_on_at_10", b > 0.0 and hits[[false, 10]] == hits[[true, 10]] and hits[[false, 13]] == hits[[false, 10]], hits.values())
	_check("battle_ratio", _near(hits[[true, 11]][0] / b, 1.4 / 1.3) and _near(hits[[true, 12]][0] / b, 1.5 / 1.3) and _near(hits[[true, 13]][0] / b, 1.6 / 1.3), hits.values())
	# 分开关：等级关掉、只留新效果
	_switch(true)
	XTianqiSkillPeak.LEVELS = false
	var x := XActor.new().setup(2)
	x.learn_skill(102)
	_check("levels_switch", XTianqiSkillPeak.mastered(XDB.rec("Skills", 102), x, 1000.0, 13) == 1300.0)
	_switch(false)


# ---- 三、和词条一起开 ----

func _with_affix() -> void:
	XTianqiSkillLevel.ENABLED = true
	XTianqiSkillAffix.ENABLED = true
	var out := []
	for n in 5:
		var s := _state([2, 4, 14, 31])
		_switch(true)
		var a: XActor = s.actor(2)
		_lv(a, 102, 10)
		a.keep_unequippable = true
		for i in a.equips.size():
			a.equips[i] = null
		for i in n:
			a.equips[i + 1] = {"kind": "armor", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3,
				"tianqi_affixes": [{"key": "skill_level", "tier": 4, "grade": "normal", "extra": {"actor": 2, "skill": 102}}]}
		a.param_mark_dirty()
		var lg := _battle(s)
		out.append([XSkillMastery.actual(a, 102, true), _cast(lg, a, 102)[0]])
	_check("affix_levels", out.map(func(r): return r[0]) == [10, 11, 12, 13, 13], out)
	_check("affix_damage", _near(out[1][1] / out[0][1], 1.4 / 1.3) and _near(out[2][1] / out[0][1], 1.5 / 1.3) and _near(out[3][1] / out[0][1], 1.6 / 1.3) and out[4][1] == out[3][1], out)
	_switch(false)
	XTianqiSkillAffix.ENABLED = false
	XTianqiSkillLevel.ENABLED = false


# ---- 四、余势 ----

func _carry_of(lg, a) -> float:
	return float(XTianqiSkillPeak._peek(lg).get("carry", {}).get(a, 0.0))


func _carry() -> void:
	var s := _state([4, 14, 2, 31])
	_switch(true)
	var lg := _battle(s)
	var a = lg.actors[0]
	for id in [508, 3517, 104, 163]:
		_lv(a, id, 10)
	var plain: float = _cast(lg, a, 104)[0]
	_cast(lg, a, 508)
	_check("carry_needs_13", _carry_of(lg, a) == 0.0)
	a.mastery_levels[508] = 13
	a.mastery_levels[3517] = 13
	_cast(lg, a, 508)
	_check("carry_from_burst", _carry_of(lg, a) == 0.4, _carry_of(lg, a))
	_cast(lg, a, 3517)
	_check("carry_from_ult_overwrites", _carry_of(lg, a) == 0.8)
	_check("burst_and_ult_no_carry", _mult(lg, a, 508) == 1.0 and _mult(lg, a, 3517) == 1.0)
	_cast(lg, a, 508)
	_check("carry_one_copy", _carry_of(lg, a) == 0.4, "爆发后盖大招，不攒")
	_check("carry_preview", _mult(lg, a, 104) == 1.4 and _mult(lg, a, 163) == 1.4 and _mult(lg, a, a.attack_skill_id()) == 1.4, _mult(lg, a, a.attack_skill_id()))
	var boosted: float = _cast(lg, a, 104)[0]
	_check("carry_used_on_regular", _near(boosted / plain, 1.4, 0.06) and _carry_of(lg, a) == 0.0, [boosted, plain])
	_check("carry_gone", _mult(lg, a, 104) == 1.0)
	# 普攻吃、功能招不吃
	_cast(lg, a, 508)
	_cast(lg, a, 749)
	_check("function_keeps_carry", _carry_of(lg, a) == 0.4)
	lg.act(a, a.attack_skill(), lg.enemies[0])
	_check("attack_uses_carry", _carry_of(lg, a) == 0.0)
	# 防御不碰；别人的互不相干
	_cast(lg, a, 508)
	lg.act(a, XDB.rec("Skills", 2), a)
	_cast(lg, lg.actors[1], 85)
	_check("guard_and_ally_keep", _carry_of(lg, a) == 0.4)
	# 打空也算用掉
	var miss := func(): pass
	var sk := XDB.rec("Skills", 104).duplicate(true)
	sk.successRate = 0
	lg.act(a, sk, lg.enemies[0])
	_check("whiff_uses_carry", _carry_of(lg, a) == 0.0, miss != null)
	# 分开关：新效果关掉不给不吃
	XTianqiSkillPeak.EFFECTS = false
	_cast(lg, a, 3517)
	_check("effects_switch", _carry_of(lg, a) == 0.0)
	# 换一场清零
	XTianqiSkillPeak.EFFECTS = true
	_cast(lg, a, 3517)
	lg.end_battle(1)
	var lg2 := _battle(s)
	_check("next_battle_clean", _carry_of(lg2, lg2.actors[0]) == 0.0 and XTianqiSkillPeak._peek(lg2).is_empty())
	_switch(false)


## 六种被动追击、再次释放、强制行动：身上挂着余势也不吃、不抢；自己是 13 级大招也不给
func _passive() -> void:
	var s := _state([4, 14, 2, 31])
	_switch(true)
	var lg := _battle(s)
	var a = lg.actors[0]
	var foe = lg.enemies[0]
	_lv(a, 104, 13)
	_lv(a, 3517, 13)
	_cast(lg, a, 3517)
	var atk: Dictionary = a.attack_skill()
	var st: Dictionary = XTianqiSkillPeak._store(lg)
	var ways := {
		"钥匙串、雷火弹": func(): return lg._damage_value(a, atk, foe, false),
		"连珠弩、铁壁护腕": func(): return _sum(XTianqiBreaker._derived_attack_scaled(lg, a, foe, 1.0)),
		"反击": func(): return _sum(lg._counter_attack(foe, a)),
		"怒击（强制普攻）": func(): return _sum(lg._forced_run(a, atk, foe, null)),
		"再次释放": func(): return _sum(XTianqiAffixBattle.replay_skill(lg, a, XDB.rec("Skills", 104), {"exec_targets": [foe], "exec_hits": 1, "is_seq": true})),
		"追加释放": func(): return _sum(XTianqiSkills._cast(lg, a, XDB.rec("Skills", 104), [foe])),
	}
	for k in ways:
		var got := []
		for c in [0.8, 0.0]:
			st.carry[a] = c
			_full(a)
			foe.state_ids.erase(1)
			foe.hp = foe.mhp
			lg.random = XBattleRandom.create("0000000000000885")
			got.append(ways[k].call())
			if st.carry.get(a, 0.0) != c:
				got.append("余势被动过")
		_check("passive_" + k, got.size() == 2 and got[0] > 0.0 and got[0] == got[1], got)
	st.carry.erase(a)
	lg._forced_run(a, XDB.rec("Skills", 3517), foe, null)
	_check("forced_ult_gives_none", _carry_of(lg, a) == 0.0)
	XTianqiAffixBattle.replay_skill(lg, a, XDB.rec("Skills", 3517), {"exec_targets": [foe], "exec_hits": 1, "is_seq": true})
	_check("recast_ult_gives_none", _carry_of(lg, a) == 0.0)
	# 再动出来的主动招照算
	_cast(lg, a, 3517)
	_cast(lg, a, 104)
	_check("extra_turn_counts", _carry_of(lg, a) == 0.0)
	_switch(false)


func _sum(logs: Array) -> float:
	var out := 0.0
	for x in logs:
		if x is Dictionary and x.has("hp") and x.has("target") and x.target is XEnemy:
			out += float(x.hp)
	return out


# ---- 孤敌、破绽先手、熟手 ----

func _others13() -> void:
	var s := _state([2, 14, 20, 4])
	_switch(true)
	var lg := _battle(s)
	var a = lg.actors[0]
	_lv(a, 161, 13)
	_lv(a, 102, 13)
	_check("many_foes", lg.enemies.size() > 1 and _mult(lg, a, 161) == 1.0, lg.enemies.size())
	for i in range(1, lg.enemies.size()):
		lg.enemies[i].hp = 0.0
		lg.enemies[i].state_ids.assign([1])
	_check("lone_foe", is_equal_approx(_mult(lg, a, 161), 1.1), _mult(lg, a, 161))
	a.mastery_levels[161] = 12
	_check("lone_foe_needs_13", _mult(lg, a, 161) == 1.0)
	a.mastery_levels[161] = 13
	XTianqiSkillPeak._store(lg).carry[a] = 0.4
	_check("only_highest", is_equal_approx(_mult(lg, a, 161), 1.4), _mult(lg, a, 161))
	XTianqiSkillPeak._store(lg).carry.erase(a)
	for e in lg.enemies:
		e.state_ids.erase(1)
		e.hp = e.mhp
	# 熟手：第 1 次 0，之后每次 +2%，到 +10% 为止
	var seen := []
	for i in 8:
		seen.append(snappedf(_mult(lg, a, 102) - 1.0, 0.0001))
		_cast(lg, a, 102)
	_check("practice", _same(seen, [0.0, 0.02, 0.04, 0.06, 0.08, 0.1, 0.1, 0.1]), seen)
	# 破绽先手：单体多段只第一段；打全体的每个敌人各第一段
	var b = lg.actors[2]
	_lv(b, 200, 13)
	var hits := _cast(lg, b, 200)
	b.mastery_levels[200] = 13
	XTianqiSkillPeak.EFFECTS = false
	lg.random = XBattleRandom.create("0000000000000884")
	var raw := _cast(lg, b, 200)
	XTianqiSkillPeak.EFFECTS = true
	lg.random = XBattleRandom.create("0000000000000884")
	hits = _cast(lg, b, 200)
	_check("opener_first_only", hits.size() >= 2 and _near(hits[0] / raw[0], 1.3) and range(1, hits.size()).all(func(i): return hits[i] == raw[i]), [hits, raw])
	_check("opener_preview", is_equal_approx(_mult(lg, b, 200), 1.0 + 0.3 / float(XDB.rec("Skills", 200).get("yepEffects", 1))), _mult(lg, b, 200))
	_switch(false)


# ---- 五、治疗、盈护、复活 ----

func _healing() -> void:
	var got := {}
	for lv in [0, 10, 11, 13]:
		var s := _state([31, 2, 44, 14])
		_switch(true)
		XTianqiSkillPeak.EFFECTS = false
		var lg := _battle(s)
		var a = lg.actors[0]
		_lv(a, 623, lv)
		var t = lg.actors[1]
		t.hp = 1.0
		_cast(lg, a, 623, t)
		got[lv] = t.hp - 1.0
	_check("heal_per_level", got[0] > 0.0 and got[10] == got[0] and _near(got[11] / got[0], 1.05, 0.01) and _near(got[13] / got[0], 1.15, 0.01), got)
	# 盈护：满血连放 10 次，不过 8%
	var s := _state([31, 2, 44, 14])
	_switch(true)
	var lg := _battle(s)
	var a = lg.actors[0]
	_lv(a, 623, 12)
	_cast(lg, a, 623, lg.actors[1])
	_check("overheal_needs_13", lg.actors[1].shield == 0.0)
	a.mastery_levels[623] = 13
	var seen := []
	for i in 10:
		for x in lg.actors:
			x.hp = x.mhp
		_cast(lg, a, 623, lg.actors[1])
		seen.append(snappedf(lg.actors[1].shield / lg.actors[1].mhp, 0.0001))
	_check("overheal_cap", seen[0] > 0.0 and seen.all(func(v): return v <= 0.08) and seen[-1] >= 0.0799, seen)
	# 已经有更厚的盾：不加也不削
	lg.actors[1].shield = floorf(lg.actors[1].mhp * 0.3)
	var thick: float = lg.actors[1].shield
	lg.actors[1].hp = lg.actors[1].mhp
	_cast(lg, a, 623, lg.actors[1])
	_check("overheal_keeps_thick", lg.actors[1].shield == thick)
	# 缺血时只算溢出的那部分
	lg.actors[1].shield = 0.0
	lg.actors[1].hp = 1.0
	_cast(lg, a, 623, lg.actors[1])
	_check("no_overflow_no_shield", lg.actors[1].shield == 0.0, lg.actors[1].shield)
	# 和回春：先由回春补过的，盈护只补差额，按高的上限
	var t = lg.actors[1]
	var m: float = t.mhp
	for c in [[0.05, 0.08], [0.12, 0.12]]:
		t.hp = m
		t.shield = floorf(m * c[0])  # 回春结算后的护盾（上限 5%／12%）
		XTianqiSkillPeak._store(lg).frame = {"u": a, "skill": XDB.rec("Skills", 623), "root": 623, "depth": lg._exec_depth}
		XTianqiSkillPeak.overheal(lg, a, XDB.rec("Skills", 623), t, {"hp": -m * 0.5}, m, 0.0)
		XTianqiSkillPeak._store(lg).frame = {}
		_check("overheal_with_rejuvenate_%d" % int(c[0] * 100), _near(t.shield / m, c[1], 0.001), t.shield / m)
	# 复活：每级 +5 个百分点
	var back := {}
	for lv in [10, 11, 13]:
		s = _state([31, 2, 44, 14])
		_switch(true)
		lg = _battle(s)
		_lv(lg.actors[0], 622, lv)
		t = lg.actors[1]
		t.hp = 0.0
		t.add_new_state(1)
		_cast(lg, lg.actors[0], 622, t)
		back[lv] = t.hp / t.mhp
	_check("revive", _near(back[10], 0.3, 0.01) and _near(back[11], 0.35, 0.01) and _near(back[13], 0.45, 0.01), back)
	_switch(false)


# ---- 六、消耗、回 TP、冷却 ----

func _costs() -> void:
	var s := _state([31, 2, 96, 4])
	_switch(true)
	var lg := _battle(s)
	var a = lg.actors[0]
	var sk := XDB.rec("Skills", 742)
	var got := {}
	a.learn_skill(742)
	for lv in [0, 1, 10, 11, 12, 13]:
		a.mastery_levels[742] = lv
		got[lv] = snappedf(XTianqiSkillPeak.cost_rate(a, sk), 0.0001)
	_check("function_cost_extend", _same(got.values(), [1.0, 0.98, 0.8, 0.7, 0.6, 0.6]), got)
	a.mastery_levels[742] = 0
	var full: int = lg.skill_cost(a, sk).mp
	a.mastery_levels[742] = 13
	_check("function_cost_real", full > 0 and lg.skill_cost(a, sk).mp == floori(full * 0.6 + 0.000001), [full, lg.skill_cost(a, sk).mp])
	XTianqiSkillPeak.SUPPORT = false
	_check("support_switch", lg.skill_cost(a, sk).mp == full)
	XTianqiSkillPeak.SUPPORT = true
	_lv(a, 623, 13)
	_lv(a, 622, 13)
	_check("heal_revive_cost", is_equal_approx(XTianqiSkillPeak.cost_rate(a, XDB.rec("Skills", 623)), 0.8) and is_equal_approx(XTianqiSkillPeak.cost_rate(a, XDB.rec("Skills", 622)), 0.8))
	var m = lg.actors[2]
	_lv(m, 8152, 13)
	_lv(m, 8155, 12)
	_check("function_cost_other", is_equal_approx(XTianqiSkillPeak.cost_rate(m, XDB.rec("Skills", 8152)), 0.5), XTianqiSkillPeak.cost_rate(m, XDB.rec("Skills", 8152)))
	m.pay_cooldown(XDB.rec("Skills", 8155))
	var cd12: float = m.cooldowns[8155]
	m.mastery_levels[8155] = 13
	m.pay_cooldown(XDB.rec("Skills", 8155))
	_check("tianlai", cd12 == 9.0 and m.cooldowns[8155] == 8.0 and is_equal_approx(XTianqiSkillPeak.cost_rate(m, XDB.rec("Skills", 8155)), 0.6), [cd12, m.cooldowns[8155], XTianqiSkillPeak.cost_rate(m, XDB.rec("Skills", 8155))])
	_lv(m, 8150, 13)
	_check("damage_skill_cost_same", XTianqiSkillPeak.cost_rate(m, XDB.rec("Skills", 8150)) == 1.0)
	# 没有消耗的功能招：每 2 级多回 1 TP
	var tp := {}
	for lv in [0, 1, 6, 10, 13]:
		var b = lg.actors[3]
		_lv(b, 749, lv)
		_full(b)
		_cast(lg, b, 749)
		tp[lv] = b.tp
	_check("free_tp", tp[1] == tp[0] and tp[6] == tp[0] + 3 and tp[10] == tp[0] + 5 and tp[13] == tp[0] + 6, tp)
	# 蓝耗写在角色模块里的（谷雨、屠苏、璇）：号卷六号第 1 回合全免，也不算「没有消耗」（T884 复核 P3-1）
	var free_mod := {}
	for row in [[175, 10291], [176, 10326], [177, 10336]]:
		var s2 := _state([row[0], 2, 4, 14], 60, "lianyu")  # 超强者在剑仙难度上不了场
		_switch(true)
		var lg2 := _battle(s2)
		var u2 = lg2.actors[0]
		_lv(u2, row[1], 13)
		var sk2 := XDB.rec("Skills", row[1])
		var paid := int(lg2.skill_cost(u2, sk2, true).mp)
		XTianqiTrumpet._store(lg2).holders[6] = [u2]
		lg2.turn = 1
		free_mod[row[1]] = [paid, u2.actor_id == row[0] and XTianqiTrumpet.free_turn(u2), int(lg2.skill_cost(u2, sk2, true).mp), XTianqiSkillPeak._free(lg2, u2, sk2)]
	XAlienBattle._logic_ref = weakref(lg)
	_check("free_not_by_trumpet", free_mod[10291][0] > 0 and free_mod.values().all(func(v): return v[1] and v[2] == 0 and v[3] == (v[0] <= 0)), free_mod)
	_check("free_only_function", not XTianqiSkillPeak._free(lg, a, sk) and XTianqiSkillPeak._free(lg, lg.actors[3], XDB.rec("Skills", 749)))
	_switch(false)


# ---- 绵长 ----

func _extend() -> void:
	var got := {}
	for lv in [12, 13]:
		var s := _state([31, 4, 2, 43])
		_switch(true)
		var lg := _battle(s)
		var a = lg.actors[0]
		_lv(a, 742, lv)
		_cast(lg, a, 742, lg.actors[1])
		var first: int = lg.actors[1].state_turns.get(63, 0)
		_cast(lg, a, 742, lg.actors[1])
		var f = lg.actors[3]
		_lv(f, 1179, lv)
		_cast(lg, f, 1179)
		got[lv] = [first, lg.actors[1].state_turns.get(63, 0), f.state_turns.get(119, 0)]
	_check("extend_one_turn", got[13][0] == got[12][0] + 1, got)
	_check("extend_no_stack", got[13][1] <= got[13][0], got)
	_check("extend_off_list", got[13][2] == got[12][2] and got[12][2] > 0, got)
	# 名单外的状态全体对一遍：13 级和 12 级挂上去的回合数相同
	var groups: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH)).actors
	var s := _state([31, 4, 2, 43])
	_switch(true)
	var lg := _battle(s)
	var bad := []
	var n := 0
	for aid in groups:
		var a := XActor.new().setup(int(aid))
		for g in groups[aid].groups:
			for v in g.ids:
				a.learn_skill(int(v))
				a.mastery_levels[int(v)] = 13
				var sk := XDB.rec("Skills", int(v))
				for e in sk.get("effects", []):
					if int(e.code) != 21 or int(e.dataId) <= 1:
						continue
					n += 1
					var sid := int(e.dataId)
					var t = lg.actors[1]
					t.state_ids.assign([sid])
					t.state_turns = {sid: 5}
					XTianqiSkillPeak._store(lg).frame = {"u": a, "skill": sk, "root": XTianqiSkillLevel.root(a, int(v)), "depth": lg._exec_depth}
					XTianqiSkillPeak.extend_state(lg, a, t, sid, sk)
					var listed: bool = (XTianqiSkillPeak.conf().extend.get(str(int(v)), []) as Array).has(float(sid))
					if t.state_turns[sid] != (6 if listed else 5):
						bad.append([v, sid, t.state_turns[sid]])
	_check("extend_whole_list", n > 150 and bad.is_empty(), [n, bad.slice(0, 5)])
	_switch(false)


# ---- 七、内部追加招、持续伤害、持续回复 ----

func _inner() -> void:
	XTianqiSkillLevel.ENABLED = true
	var s := _state([44, 14, 16, 31])
	_switch(true)
	var a: XActor = s.actor(44)
	_lv(a, 1167, 10)
	a.forget_skill(1169)
	var sub := XDB.rec("Skills", 1169)
	var ten := XTianqiSkillPeak.mastered(sub, a, 1000.0, XSkillMastery.actual(a, 1169, true))
	a.mastery_levels[1167] = 13
	var top := XTianqiSkillPeak.mastered(sub, a, 1000.0, XSkillMastery.actual(a, 1169, true))
	_check("inner_sub", XTianqiSkillLevel.is_internal(a, 1169) and ten == 1000.0 and is_equal_approx(top, 1300.0), [ten, top])
	XTianqiSkillLevel.ENABLED = false
	# 毒奶（732）按施加者能力算：13 级挂的多 30%；按生命上限掉的灼伤不跟
	var lg := _battle(s)
	var u = lg.actors[2]
	_lv(u, 4552, 13)
	var foe = lg.enemies[0]
	_land(lg, u, foe, 732, 4552)
	_check("dot_follows_cast_level", is_equal_approx(XTianqiSkillPeak.dot_mult(lg, foe, 732), 1.3), XTianqiSkillPeak.dot_mult(lg, foe, 732))
	u.mastery_levels[4552] = 10
	_check("dot_level_at_cast", is_equal_approx(XTianqiSkillPeak.dot_mult(lg, foe, 732), 1.3))
	_land(lg, u, foe, 732, 4552)
	_check("dot_reapply_ten", XTianqiSkillPeak.dot_mult(lg, foe, 732) == 1.0)
	u.mastery_levels[4552] = 13
	# 同一状态，不是这一招带出来的（装备、别人直接挂）：盖掉旧记录，不沿用 13 级
	_land(lg, u, foe, 732, 4552)
	foe.add_state(732)
	_check("dot_other_source_clears", XTianqiSkillPeak.dot_mult(lg, foe, 732) == 1.0)
	_landing()
	XAlienBattle._logic_ref = weakref(lg)
	# 治疗招挂的、走持续伤害那条路的每回合回血（645）跟治疗量，同一招挂的掉血（643）不涨
	XTianqiSkillPeak._store(lg).states[foe] = {645: [3, "治疗"], 643: [3, "治疗"]}
	_check("healing_dot", is_equal_approx(XTianqiSkillPeak.dot_mult(lg, foe, 645, true), 1.15) and XTianqiSkillPeak.dot_mult(lg, foe, 643) == 1.0)
	# 治愈之歌的每回合回血
	var h = lg.actors[3]
	_lv(h, 623, 13)
	var t = lg.actors[1]
	t.hp = 1.0
	_land(lg, h, t, 55, 623)
	_check("regen_follows", is_equal_approx(XTianqiSkillPeak.regen_add(lg, t), 0.05 * 0.15), XTianqiSkillPeak.regen_add(lg, t))
	XTianqiSkillPeak.ENABLED = false
	_check("regen_off", XTianqiSkillPeak.regen_add(lg, t) == 0.0 and XTianqiSkillPeak.dot_mult(lg, foe, 732) == 1.0)
	_switch(false)


## 结算 skill 时挂上 id，和实战同一个入口
func _land(lg, u, t, id: int, skill: int) -> void:
	XImportedBalance.set_acting(u)
	XTianqiSkillPeak.apply_begin(u, XDB.rec("Skills", skill))
	t.add_state(id)
	XTianqiSkillPeak.apply_end()
	XImportedBalance.set_acting(null)


## 按施加者能力掉血的状态，挂它的每一招都真放一次（10 级、13 级），看回合末那一跳：命中叠层、技能效果、行动序列三种挂法都在里面。
## 再查表里命中叠层的行有没有漏在这张单子外
func _landing() -> void:
	var list := [[38, 1065, 106], [38, 1068, 106], [38, 1070, 106], [38, 1265, 106], [76, 3496, 502], [76, 3493, 502], [76, 10720, 502],
		[99, 8044, 1386], [16, 4552, 732], [122, 6023, 1819]]
	var alias := {1073: 1070}  # 同一组的进阶招，走同一行
	var missing := []
	var actors: Dictionary = XTianqiSkills.data().actors
	for aid in actors:
		for r in actors[aid].get("on_hit", []):
			if r.has("stack"):
				for sk in r.skills:
					var want := [int(aid), int(alias.get(int(sk), int(sk))), int(r.stack.state)]
					if not list.has(want):
						missing.append(want)
	_check("dot_stack_rows_covered", missing.is_empty(), missing)
	for row in list:
		var s := _state([row[0], 2, 4, 14])
		var tick := {}
		XEnemy.measure_hp_mult = 1.0e6  # 血不够会一下打死，挂上的状态跟着清掉
		for lv in [10, 13]:
			var lg := _battle(s)
			var c = s.actor(row[0])
			if row[0] == 38:
				c.learn_skill(1066)  # 霸道真气要会这个被动才叠
			_lv(c, row[1], lv)
			_cast(lg, c, row[1])
			var got := []
			for e in lg.enemies:
				if e.state_ids.has(row[2]) and got.is_empty():
					var logs := []
					lg.turn_end_battler(e, logs)
					got = logs.filter(func(x): return x is Dictionary and int(x.get("state", 0)) == row[2] and float(x.get("hp", 0.0)) != 0.0).map(func(x): return absf(float(x.hp)))
			tick[lv] = got
		XEnemy.measure_hp_mult = 1.0
		var ok: bool = tick[10].size() == 1 and tick[13].size() == 1 and tick[10][0] > 10.0 and _near(tick[13][0] / maxf(1.0, tick[10][0]), 1.0 if row[1] == 10720 else 1.3, 0.02)  # 10720 是变出来的普攻，跟普攻等级走（xiyou_tianqi_attack_level 的 poison.*），这里没开所以不变
		_check("dot_real_%d_%d" % [row[1], row[2]], ok, tick)


# ---- 八、手写名单 ----

func _hand() -> void:
	XTianqiSkillLevel.ENABLED = true
	_switch(true)
	var s := _state([172, 167, 108, 179])
	var lg := _battle(s)
	var su: XActor = s.actor(172)
	for id in [10229, 10230, 10231, 10232]:
		_lv(su, id, 13)
	var own := {}
	for id in [10230, 10232, 10233, 10236, 10237, 10238]:
		su.learn_skill(id)
		own[id] = [XSkillMastery.actual(su, id, true), XTianqiSkillPeak._own_effect(su, id)]
	_check("sukuna", own[10230] == [13, true] and own[10232] == [13, true] and [10233, 10236, 10237, 10238].all(func(i): return own[i] == [13, false]), own)
	var grow := []
	for r in [[167, 10122], [167, 10125], [167, 10126], [108, 5703], [108, 5710], [179, 10622], [179, 10623]]:
		var a: XActor = s.actor(r[0])
		_lv(a, r[1], 13)
		grow.append([r[1], XTianqiSkillPeak._own_effect(a, r[1]), XTianqiSkillPeak.mastered(XDB.rec("Skills", r[1]), a, 1000.0, 13)])
	_check("growers_levels_only", grow.all(func(g): return not g[1] and is_equal_approx(g[2], 1600.0)), grow)
	_check("lg_ok", lg != null)
	var gs := _state([180, 2, 4, 14])
	var g: XActor = gs.actor(180)
	_lv(g, 10641, 12)
	_check("gojo_12", [1, 2, 3].map(func(n): return XTianqiSkillPeak.pairs(g, 10641, n, 3)) == [1, 2, 3])
	g.mastery_levels[10641] = 13
	_check("gojo_13", [0, 1, 2, 3].map(func(n): return XTianqiSkillPeak.pairs(g, 10641, n, 3)) == [0, 2, 3, 3], [0, 1, 2, 3].map(func(n): return XTianqiSkillPeak.pairs(g, 10641, n, 3)))
	var saved := XGojo.cast.duplicate()
	var f := []
	for n in [1, 2, 3]:
		XGojo.cast = {"pairs": n}
		f.append(XGojo.formula(g, null, XDB.rec("Skills", 10641)))
	XTianqiSkillPeak.ENABLED = false
	for n in [1, 2, 3]:
		XGojo.cast = {"pairs": n}
		f.append(XGojo.formula(g, null, XDB.rec("Skills", 10641)))
	XGojo.cast = saved
	_check("gojo_formula", f[0] == f[4] and f[1] == f[5] and f[2] == f[5] and f[3] < f[4], f)
	XTianqiSkillPeak.ENABLED = true
	var glg := _battle(gs)
	XGojo.cast = {}
	XTianqiSkillPeak.begin(glg, g, XDB.rec("Skills", 10641), true)
	_check("gojo_no_carry", float(XTianqiSkillPeak._peek(glg).frame.give) == 0.0)
	_switch(false)
	XTianqiSkillLevel.ENABLED = false


# ---- 九、选招估伤 ----

func _preview() -> void:
	var s := _state([4, 14, 2, 31])
	_switch(true)
	var lg := _battle(s)
	var a = lg.actors[0]
	_lv(a, 104, 10)
	var sk := XDB.rec("Skills", 104)
	var v := func() -> float: return XSmartAI.new(lg, a).safe_damage(a, lg.enemies[0], sk)
	var ten: float = v.call()
	a.mastery_levels[104] = 13
	var top: float = v.call()
	XTianqiSkillPeak._store(lg).carry[a] = 0.8
	var boosted: float = v.call()
	XTianqiSkillPeak._store(lg).carry.erase(a)
	XTianqiSkillPeak._store(lg).casts[a] = {104: 5}
	var used: float = v.call()
	_check("ai_reads", ten > 0.0 and _near(top / ten, 1.6 / 1.3, 0.01) and _near(boosted / top, 1.8, 0.01) and _near(used / top, 1.1, 0.01), [ten, top, boosted, used])
	_check("ai_leaves_no_trace", XTianqiSkillPeak._peek(lg).frame.is_empty())
	_switch(false)


# ---- 十、敌人、西游档 ----

func _xiyou() -> XState:
	var x := XState.new()
	XState._become_current(x)
	x.add_actor(4)
	x.map_id = 4
	_lv(x.actor(4), 104, 13)
	_lv(x.actor(4), 508, 13)
	return x


func _outside() -> void:
	var s := _state([4, 14, 2, 31])
	_switch(true)
	var lg := _battle(s)
	var e = lg.enemies[0]
	e.mastery_levels[104] = 13
	_check("enemy_same", XTianqiSkillPeak.mastered(XDB.rec("Skills", 104), e, 1000.0, 13) == 1300.0 and XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 104), e, {"tianqi_logic": lg}) == 1.0 and XTianqiSkillPeak.cost_rate(e, XDB.rec("Skills", 742)) == 1.0)
	XAlienBattle._logic_ref = null
	var a: XActor = _xiyou().actor(4)
	_check("xiyou_off", not XTianqiSkillPeak.on() and XTianqiSkillPeak.cost_rate(a, XDB.rec("Skills", 749)) == 1.0 and XTianqiSkillPeak.over(a, 104) == 0)
	var got := {}
	for on in [false, true]:
		XTianqiSkillPeak.ENABLED = on
		var xl := Det.new()
		xl.setup(2, _xiyou(), XBattleRandom.create("0000000000000884"))
		var u = xl.actors[0]
		_full(u)
		var logs := []
		for id in [508, 104, 749]:
			u.tp = 100.0
			for r in xl.act(u, XDB.rec("Skills", id), xl.enemies[0]):
				if r is Dictionary and r.get("type") == "hit":
					logs.append([id, r.hp, r.get("mp", 0.0)])
			logs.append([u.hp, u.mp, u.tp, u.state_turns.duplicate()])
		got[on] = JSON.stringify(logs)
	_check("xiyou_battle_same", got[false] == got[true] and got[false].length() > 40, got)
	await get_tree().process_frame
	_switch(false)
