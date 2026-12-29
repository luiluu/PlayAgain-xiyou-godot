extends Node
## 【cc·T945】启封各条首领规则统一认 XTianqiCombat.is_boss（入口 XTianqiCombat.boss_or）。
## 一、原来漏判的首领（四骑士、26 层银角、双首领深渊第二只、五条悟影子、副本工会、低层副本、26 层替身）逐条过规则：
##    结果跟 28 层守层者一样；小怪不变；关掉 BOSS_UNIFIED 退回原判定；四骑士控制全免，不再叠减半。
## 二、霸体周期、首领强化不跟着放宽。三、西游档每条规则走原判定。
## 四、小尾巴：瘟疫线压低上限后夹血、名刀饮血吸血封顶、4892 元素增幅。

const SecondBar := preload("res://tests/t945_second_bar.gd")
const LINEUP := [38, 120, 105, 1, 2]
## 按敌人号认的目标 → [敌群, 敌人号]
const BY_ID := {"f26": [462, 530], "abyss2": [720, 840], "guild": [669, 753], "low": [20, 19], "standin": [761, 886], "f28": [464, 0], "mob": [2, 0]}
const KNIGHTS := ["war", "famine", "death", "plague"]
const NEW := ["war", "famine", "death", "plague", "gojo", "f26", "abyss2", "guild", "low", "standin"]
const HAD := ["hongjun", "qiyin", "dragon"]  # 真开场时原标记本来就是真（借的壳在血条表里），这次前后不变
const REFLECT := 1538  # 反弹 20%

var results: Array = []
var _ctl := -1
var _deb := -1


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _near(a: float, b: float, eps := 1e-4) -> bool:
	return absf(a - b) <= eps * maxf(1.0, absf(b))


func _state(tianqi := true) -> XState:
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", LINEUP)
		XTianqi.take_pending()
		for id in LINEUP:
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	else:
		s = XState.new_game(3, 1, [1, 2])
	for i in range(1, 9):
		s.flags["DCultyL%d" % i] = i == (XTianqi.legacy_of("jianxian") if tianqi else 3)
	s.map_id = 4
	XState.current = s
	return s


## 开一场，返回 [战斗, 目标]
func _open(kind: String, tianqi := true) -> Array:
	var s := _state(tianqi)
	var troop := 0
	if BY_ID.has(kind):
		troop = int(BY_ID[kind][0])
	elif kind in KNIGHTS:
		XTianqiHorsemen.prepare(kind, s, "body")
		troop = int(XTianqiLine.data(kind).shell_troop)
	else:
		if kind != "gojo":
			s.flags.tianqi["line"] = "death"
		match kind:
			"hongjun":
				XTianqiSummit.prepare_hongjun(s)
				troop = 469
			"qiyin":
				XTianqiQiyinRule.prepare("bai", true, {})
				troop = 52
			"dragon":
				XTianqiQiyinDragonRun.prepare("jianxian")
				troop = int(XTianqiQiyinDragonRun.fight_info().troop)
			"gojo":
				s.flags.tianqi["difficulty"] = "lianyu"  # 艰险不让上超强者
				XTianqi._joining = true
				s.add_actor(180)
				XTianqi._joining = false
				s.party.assign([180])
				s.battle_slots = [180, 0, 0, 0, 0]
				XTianqiGojoTrial.prepare(1)
				troop = 30
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create("t945"))
	var t: XEnemy = null
	for e in lg.enemies:
		if t == null and e.is_alive() and not e.hidden and (kind not in KNIGHTS or bool(e.horseman.get("knight", false))) \
				and (not BY_ID.has(kind) or int(BY_ID[kind][1]) == 0 or e.enemy_id == int(BY_ID[kind][1])):
			t = e
	return [lg, t]


## 各条规则在这只身上的结果（只读或做完还原）
func _rules(lg: XBattleLogic, t: XEnemy) -> Dictionary:
	var a: XActor = lg.actors[0]
	var out := {}
	out.reflect = _reflect(a, t)
	XImportedBalance.set_acting(a)
	out.control = XTianqiSkills.boss_turns(t, _ctl, 4)
	out.control1 = XTianqiSkills.boss_turns(t, _ctl, 5)
	out.debuff = XTianqiSkills.boss_turns(t, _deb, 3)
	XImportedBalance.set_acting(null)
	out.weak_control = XTianqiWeakAffix.boss_turns(t, _ctl, 3)
	out.weak_debuff = XTianqiWeakAffix.boss_turns(t, _deb, 3)
	out.weak_boss = XTianqiWeakAffix._boss(t)
	out.suit = XTianqiSuits._boss_scale(t)
	out.orb = XTianqiOrbSets._boss_scale(t)
	out.rune = XTianqiRunewordSigs._boss_scale(t)
	out.headhunter = XTianqiAffixBattle._ranked(t)
	out.status = XBossStatus.is_boss(t)
	out.eval = XBattleEval.is_boss(t)
	out.elem = XTianqiElements.is_boss_enemy(t)
	out.deck = str(XTianqiElements.enemy_profile(t, lg).get("source", "")) != ""
	return out


func _reflect(a: XActor, t: XEnemy) -> float:
	var hp := t.hp
	t.hp = 1.0e9
	a.state_ids.append(REFLECT)
	XTianqiSkills._reflect(t, a, {"hp": 1.0e6})
	a.state_ids.erase(REFLECT)
	var lost := 1.0e9 - t.hp
	t.hp = hp
	return lost


func _run() -> void:
	_check("switch.default_on", XTianqiCombat.BOSS_UNIFIED and XTianqiPlagueAlien.CLAMP_RESOURCES and XTianqiAffixBattle.WEAPON_STEAL_CAP, null)
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	XGojo.unlock_override = 1
	for id in range(2, 400):
		var st := XDB.rec("States", id)
		if st.is_empty() or int(st.get("autoRemovalTiming", 0)) == 0:
			continue
		if _ctl < 0 and XEnemy.boss_control_state(id):
			_ctl = id
		elif _deb < 0 and not XEnemy.boss_control_state(id) and XBossStatus.kind_of(st) == "Debuff":
			_deb = id
	_each_boss()
	_had()
	_no_double()
	_ai()
	_main_pick()
	_tusu()
	_overload()
	_scythe()
	_scythe_audit()
	_after_win()
	_second_bar()
	await _second_bar_countdown()
	_toji_seal()
	_yunshang_weaken()
	_raven_soul()
	_breaker_drop()
	_garou_boss()
	_yingfeng()
	_line_tier()
	_armor_untouched()
	_xiyou()
	_plague()
	_steal()
	_aura()
	XEnemy.force_roll = -1.0
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _each_boss() -> void:
	var o := _open("f28")
	var want := _rules(o[0], o[1])
	o[0].end_battle(1)
	o = _open("mob")
	var mob := _rules(o[0], o[1])
	XTianqiCombat.BOSS_UNIFIED = false
	_check("mob.same_when_off", _rules(o[0], o[1]) == mob, mob)
	XTianqiCombat.BOSS_UNIFIED = true
	o[0].end_battle(1)
	_check("guardian.halved", want.control == 2 and want.control1 == 2 and want.debuff == 2 and want.weak_control == 1 and want.weak_debuff == 2 and want.weak_boss
		and want.suit == 0.5 and want.orb == 0.5 and want.rune == 0.5 and want.headhunter and want.status and want.eval and want.elem and want.deck, want)
	_check("mob.full", mob.control == 4 and mob.control1 == 5 and mob.debuff == 3 and mob.weak_control == 3 and mob.weak_debuff == 3 and not mob.weak_boss
		and mob.suit == 1.0 and mob.orb == 1.0 and mob.rune == 1.0 and not mob.headhunter and not mob.status and not mob.eval and not mob.elem and not mob.deck, mob)
	for kind in NEW:
		o = _open(kind)
		var lg: XBattleLogic = o[0]
		var t: XEnemy = o[1]
		if t == null:
			_check(kind + ".fixture", false, lg.enemies.map(func(e): return e.enemy_id))
			continue
		_check(kind + ".flag_still_false", not t.boss_difficulty_boss, t.enemy_id)
		var on := _rules(lg, t)
		XTianqiCombat.BOSS_UNIFIED = false
		var off := _rules(lg, t)
		XTianqiCombat.BOSS_UNIFIED = true
		var changed := []
		for k in on:
			if on[k] != off[k]:
				changed.append(k)
		print("RULES legacy ", kind, " 名字或血条认得＝", XZhenqi.is_boss_enemy(t), " 血条表＝", XEnemy.boss_id(t.enemy_id))
		print("RULES ", kind, " ", t.enemy_id, t.display_name(), " 变了：", changed)
		for k in want:
			if k == "reflect":
				_check("%s.reflect_half" % kind, off.reflect > 0.0 and absf(on.reflect * 2.0 - off.reflect) <= 2.0, [on.reflect, off.reflect])
			elif k != "deck" or kind != "gojo":
				_check("%s.%s_as_guardian" % [kind, k], on[k] == want[k], [on[k], want[k]])
		for k in ["control", "debuff", "weak_debuff", "weak_boss", "status"]:
			_check("%s.%s_leaked_before" % [kind, k], off[k] == mob[k], [off[k], mob[k]])
		lg.end_battle(1)


## 鸿钧、七印首领、七首之龙：原来就按首领算，前后一样，不会减半两次
func _had() -> void:
	for kind in HAD:
		var o := _open(kind)
		var on := _rules(o[0], o[1])
		XTianqiCombat.BOSS_UNIFIED = false
		var off := _rules(o[0], o[1])
		XTianqiCombat.BOSS_UNIFIED = true
		_check(kind + ".already_boss_same", on == off and on.control == 2 and on.weak_boss and on.status, [on, off])
		o[0].end_battle(1)


## 真挂一次：减益只减半一次；四骑士的控制由骑士自己的免疫挡住（add_state 先问 blocks_state），不走减半
func _no_double() -> void:
	for kind in ["war", "hongjun", "qiyin", "dragon", "f28"]:
		var o := _open(kind)
		var lg: XBattleLogic = o[0]
		var t: XEnemy = o[1]
		var rec: Dictionary = XDB.rec("States", _deb)
		var keep := [rec.minTurns, rec.maxTurns]
		rec.minTurns = 4
		rec.maxTurns = 4
		XImportedBalance.set_acting(lg.actors[0])
		t.add_state(_deb)
		XImportedBalance.set_acting(null)
		_check(kind + ".real_debuff_halved_once", int(t.state_turns.get(_deb, 0)) == 2, t.state_turns)
		rec.minTurns = keep[0]
		rec.maxTurns = keep[1]
		if kind == "war":
			XImportedBalance.set_acting(lg.actors[0])
			t.add_state(_ctl)
			XImportedBalance.set_acting(null)
			_check("war.control_immune", not t.state_ids.has(_ctl), t.state_ids)
		lg.end_battle(1)


## 自动选靶、选招的「首领优先」
func _ai() -> void:
	var o := _open("abyss2")
	var lg: XBattleLogic = o[0]
	var t: XEnemy = o[1]
	var add := XEnemy.new()
	add.setup(2, 1)
	add.add_param(2, 1.0e15)
	lg.enemies.assign([add, t])
	_check("ai.danger_enemy_boss_first", is_same(XTusu.danger_enemy(lg), t), null)
	_check("ai.main_default_boss_first", is_same(XTianqiSkills.main_default(lg, lg.actors[0], XDB.rec("Skills", 1), [add, t]), t), null)
	_check("ai.race_prey_boss_first", is_same(XRaceBattle.prey(lg, lg.actors[0], XDB.rec("Skills", 1), [add, t]), t), null)
	XTianqiCombat.BOSS_UNIFIED = false
	_check("ai.danger_enemy_before", is_same(XTusu.danger_enemy(lg), add), null)
	XTianqiCombat.BOSS_UNIFIED = true
	# 屠苏挫势的 10% 击晕：首领不晕（先关掉「1 回合控制对首领无效」，只看这一条自己）
	var stunned := {}
	XTianqiSkills.BOSS_RULE = false
	for tr in t.data().traits.duplicate():
		if int(tr.code) == XBattler.TRAIT_STATE_RESIST and int(tr.dataId) == XTusu.STUN_STATE:
			print("T945 目标本来就免疫击晕")
	for wide in [true, false]:
		XTianqiCombat.BOSS_UNIFIED = wide
		stunned[wide] = 0
		for i in 60:
			lg._state_remove(t, XTusu.STUN_STATE)
			XTusu.apply_cuoshi(lg, t)
			stunned[wide] += int(t.state_ids.has(XTusu.STUN_STATE))
	XTianqiCombat.BOSS_UNIFIED = true
	XTianqiSkills.BOSS_RULE = true
	_check("tusu.no_stun_on_boss", stunned[true] == 0 and stunned[false] > 0, stunned)
	# 璇的胜利星砂
	var s := XState.current
	var xuan := XActor.new()
	xuan.actor_id = XTusuXuan.XUAN
	_check("xuan.boss_sand", XXuanChart.credit_victory(s, [xuan], [t]) == XXuanChart.BOSS_SAND and XXuanChart.credit_victory(s, [xuan], [add]) == XXuanChart.SAND, null)
	lg.end_battle(1)


## 全体招的默认主目标、妖族猎物、道法破甲：小怪打得更疼也先挑首领；关掉开关，名字没有首领前缀的（替身求道者 886）就挑小怪
func _main_pick() -> void:
	var o := _open("standin")
	var lg: XBattleLogic = o[0]
	var q: XEnemy = o[1]
	var add := XEnemy.new()
	add.setup(2, 1)
	add.add_param(2, 1.0e15)
	lg.enemies.assign([add, q])
	var by_foe := XDB.rec("Skills", 1).duplicate(true)  # 伤害只看目标物攻：小怪的物攻上面加得极高
	by_foe.id = 98945
	by_foe.damage.formula = "b.atk"
	var picks := []
	for wide in [true, false]:
		XTianqiCombat.BOSS_UNIFIED = wide
		for fn in [func(l): return XTianqiSkills.main_default(lg, lg.actors[0], by_foe, l), func(l): return XRaceBattle.prey(lg, lg.actors[0], by_foe, l)]:
			picks.append(is_same(fn.call([add, q]), q))
	_check("ai.boss_over_damage", picks == [true, true, false, false], picks)
	# 道法破甲对首领减半，也是漏这一类
	var man: XActor = lg.actors[0]
	man.zhenqi["daofa"] = {"pojia": 1}
	var rate := {}
	for wide in [true, false]:
		XTianqiCombat.BOSS_UNIFIED = wide
		rate[wide] = XTianqiBrandRealm.daofa_pojia_rate(man, q)
	XTianqiCombat.BOSS_UNIFIED = true
	var mob_rate := XTianqiBrandRealm.daofa_pojia_rate(man, add)
	_check("daofa.pojia_half", mob_rate < 1.0 and is_equal_approx(rate[false], mob_rate) and rate[true] > mob_rate and rate[true] < 1.0, [rate, mob_rate])
	XTianqiCombat.BOSS_UNIFIED = true
	lg.end_battle(1)


## 屠苏：只剩一只首领且持剑就换锤；持武者选招预演时先看首领
func _tusu() -> void:
	var s := _state()
	s.flags.tianqi["difficulty"] = "lianyu"  # 艰险不让上超强者
	XTianqi._joining = true
	s.add_actor(XTusu.ACTOR)
	XTianqi._joining = false
	s.party.assign([1, XTusu.ACTOR])
	s.battle_slots = [1, XTusu.ACTOR, 0, 0, 0]
	var lg := XBattleLogic.new()
	lg.setup(720, s, XBattleRandom.create("t945tusu"))
	var tu: XActor = s.actor(XTusu.ACTOR)
	var host: XActor = s.actor(1)
	tu.change_level(99)
	tu.refresh_passive()
	tu.mp = tu.mmp
	lg.act(tu, XDB.rec("Skills", XTusu.skill_id("huawu.sword")), host)
	var t: XEnemy = null
	for e in lg.enemies:
		if e.enemy_id == 840:
			t = e
	_check("tusu.fixture", XBinding.is_bound(tu) and XTusu.data(tu) != null and t != null, [XBinding.is_bound(tu), lg.actors.map(func(a): return a.actor_id)])
	if not XBinding.is_bound(tu) or t == null:
		return
	lg.enemies.assign([t])
	for a in lg.actors:
		a.hp = a.mhp
	var act := {}
	for wide in [true, false]:
		XTianqiCombat.BOSS_UNIFIED = wide
		var r := XTusu.auto_action(lg, tu)
		act[wide] = int(r[0].id) if not r.is_empty() and r[0] is Dictionary else 0
	_check("tusu.lone_boss_hammer", act[true] == XTusu.skill_id("yiwu.hammer") and act[false] != act[true], act)
	# 持武者的武装技能打谁：首领血少也先打它
	var add := XEnemy.new()
	add.setup(2, 1)
	add.add_param(0, 1.0e15)
	add.param_refresh()
	add.hp = add.mhp
	lg.enemies.assign([add, t])
	var weak := XDB.rec("Skills", 1).duplicate(true)
	weak.damage = weak.damage.duplicate()
	weak.damage.formula = "1"
	var hit := {}
	for wide in [true, false]:
		XTianqiCombat.BOSS_UNIFIED = wide
		var r := XTusu.host_auto(lg, host, [weak, add])
		hit[wide] = [XTusu.key_of(r[0]), r[1] == t]
	XTianqiCombat.BOSS_UNIFIED = true
	_check("tusu.host_focus_boss", str(hit[true][0]).begins_with("arm.") and hit[true][1] and str(hit[false][0]).begins_with("arm.") and not hit[false][1], hit)
	lg.end_battle(1)


## 五条悟领域里的信息过载几率：首领 15%、小怪 30%
func _overload() -> void:
	for kind in ["f26", "mob"]:
		var o := _open("gojo")  # 只借阵容里的五条悟
		var a: XActor = o[0].actors[0]
		o[0].end_battle(1)
		var lg := XBattleLogic.new()
		lg.setup(int(BY_ID[kind][0]), XState.current, XBattleRandom.create("t945gojo"))
		var t: XEnemy = null
		for e in lg.enemies:
			if t == null and (int(BY_ID[kind][1]) == 0 or e.enemy_id == int(BY_ID[kind][1])):
				t = e
		a = lg.actors[0]
		XGojo.temp(a).domain = 3
		var n := 0
		for i in 2000:
			n += int(XGojo.overload(lg, t))
		_check("gojo.overload_" + kind, absf(n / 2000.0 - (0.15 if kind == "f26" else 0.30)) < 0.03, n)
		lg.end_battle(1)


## 灰镰：首领低于 33% 时伤害 +33%（伤害乘区里多一项 0.33）；状态栏不列没现身的
func _scythe() -> void:
	XTianqiQiyinEffects.ENABLED = true
	for kind in ["war", "f26", "hongjun", "mob"]:
		var o := _open(kind)
		var lg: XBattleLogic = o[0]
		var t: XEnemy = o[1]
		var u: XActor = lg.actors[0]
		var sk := u.attack_skill()
		XTianqiQiyinEffects.start(lg)
		XTianqiQiyinEffects._store(lg).fx[u] = {"boss_low_hp_dmg_pct": {"below_pct": 33, "value": 33}}
		XTianqiQiyinEffects.begin_action(lg, u, sk)
		var got := []
		for row in [[true, 0.2], [false, 0.2], [true, 0.9]]:
			XTianqiCombat.BOSS_UNIFIED = row[0]
			t.hp = floorf(t.mhp * float(row[1]))
			got.append(str(XTianqiQiyinEffects.damage_ops(sk, u, t)).contains("0.33"))
		XTianqiCombat.BOSS_UNIFIED = true
		_check("scythe.%s" % kind, got == [kind != "mob", kind == "hongjun", false], got)
		t.hidden = true
		_check("status.%s_hidden_not_listed" % kind, not XBossStatus.is_boss(t), null)
		t.hidden = false
		lg.end_battle(1)


## 灰镰的量数审计标签：按出手前的血归类。满血一击打死首领没吃到增伤，是 CONST；低于 33% 时打死的是 PENDING；没打死的照旧 PENDING（复核 P3-3）
func _scythe_audit() -> void:
	XTianqiQiyinEffects.ENABLED = true
	for kind in ["f26", "hongjun", "mob"]:
		for row in [["kill_full", 1.0, 0.0], ["kill_low", 0.2, 0.0], ["alive", 1.0, 0.5]]:
			var o := _open(kind)
			var lg: XBattleLogic = o[0]
			var t: XEnemy = o[1]
			var u: XActor = lg.actors[0]
			XTianqiQiyinEffects.start(lg)
			XTianqiQiyinEffects._store(lg).fx[u] = {"boss_low_hp_dmg_pct": {"below_pct": 33, "value": 33}}
			lg.end_turn_audit = true
			t.hp = floorf(t.mhp * float(row[1]))
			XTianqiHpAudit.begin_act_of(lg, u, XDB.skill_for(u, 1))
			t.hp = floorf(t.mhp * float(row[2]))
			if t.hp <= 0.0 and not t.state_ids.has(1):
				t.state_ids.append(1)
			XTianqiHpAudit.end_act_of(lg, [])
			var rows: Array = lg.hp_audit.rows.filter(func(r): return str(r.col) == "action")
			var dep: bool = kind != "mob" and str(row[0]) != "kill_full"
			_check("scythe_audit.%s_%s" % [kind, row[0]], rows.size() == 1 and t.is_dead() == (float(row[2]) == 0.0)
				and str(rows[0].tag) == (XTianqiHpAudit.PENDING if dep else XTianqiHpAudit.CONST)
				and rows[0].get("dep_reasons", []) == (["qiyin:boss_low_hp_dmg_pct"] if dep else []), rows)
			lg.end_battle(1)


## 打赢以后的几处：重铸名单（首领自己掉三阶以上）、副本里首领战不走小怪浸染掉落
func _t944() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/t944_boss_list.json"))


func _after_win() -> void:
	for kind in ["standin", "guild"]:
		var o := _open(kind)
		var lg: XBattleLogic = o[0]
		lg.enemies.assign([o[1]])
		if kind == "standin":
			# 找一只原判定漏掉、自己真掉三阶以上装备的首领
			lg.state.set_variable(20, 1)
			var hit := []
			for id in _t944().boss:
				if XEnemy.boss_id(int(id)):
					continue
				var e := XEnemy.new().setup(int(id), 1)
				if XTianqiSkillAffix._boss_gear(lg, e) and XTianqiCombat.is_boss(e):
					hit.append(e)
			_check("skill_affix.fixture", not hit.is_empty())
			for e in hit.slice(0, 3):
				lg.enemies.assign([e])
				var got := []
				for wide in [true, false]:
					XTianqiCombat.BOSS_UNIFIED = wide
					got.append(XTianqiSkillAffix.counts(lg))
				_check("skill_affix.counts_%d" % e.enemy_id, got == [true, false], got)
			print("T945 REFORGE ", hit.map(func(e): return e.enemy_id))
		else:
			lg.state.set_variable(XDungeon.VAR_INSIDE, 1)
			lg.state.set_variable(20, 20)
			var n := []
			for wide in [true, false]:
				XTianqiCombat.BOSS_UNIFIED = wide
				lg.remove_meta("tianqi_jinran_drops")
				XTianqiJinran.drop_roll_tape = [0]
				n.append(XTianqiJinran.battle_drops(lg).size())
			XTianqiJinran.drop_roll_tape = []
			_check("jinran.dungeon_boss_no_mob_roll", n == [0, 1], n)
		XTianqiCombat.BOSS_UNIFIED = true
		lg.end_battle(1)


## 双首领打到第二只：状态胶囊排在血弧下面、先放名字；西游档照旧在顶上
func _second_bar() -> void:
	for tianqi in [true, false]:
		var o := _open("f26", tianqi)
		var lg: XBattleLogic = o[0]
		var arc := XSkinBossArc.new()
		add_child(arc)
		arc.set_process(false)
		arc.battler = lg.enemies[0]
		arc.visible = true
		arc.layout_alpha = 1.0
		var p := XSkinBossStatus.new()
		p.arc = arc
		add_child(p)
		p.set_process(false)
		p.battler = o[1]
		p._layout()
		_check("bar.second_boss_%s" % tianqi, o[1] != lg.enemies[0] and p.bar.position.y == (XSkinBossArc.arc_bottom() + 40.0 if tianqi else XSkinBossStatus.TOP_NO_ARC) and p._caps[0].kind == "name", [p.bar.position, p._caps.map(func(c): return c.kind)])
		p.free()
		arc.free()
		lg.end_battle(1)


## 双首领打到第二只、又带秒杀倒计时胶囊（T821）：仍排在血弧下；八行技能列表盖在上面，每行都点得到、不点开「详情」
func _second_bar_countdown() -> void:
	XUiSkin.FORCE = true
	var auto_tick := XSkinNoticeLane.auto_tick
	XSkinNoticeLane.auto_tick = false
	var o := await SecondBar.open(self)
	var sc: XBattleScene = o[0]
	var bp: XSkinBossStatus = o[1]
	var kinds := bp._caps.map(func(c): return c.kind)
	_check("cd.second_boss", bp.battler == sc.logic.enemies[1] and bp.arc_shows_other() and kinds.slice(0, 2) == ["name", "enrage"], kinds)
	_check("cd.below_arc", bp.bar.position.y == XSkinBossArc.arc_bottom() + 40.0, bp.bar.position)
	var w := await SecondBar.open_list(self, sc)
	bp.refresh(true)
	bp._layout()
	_check("cd.list_on_top", bp.z_index < w.z_index and XSkinBattleSkillList.OPAQUE_BACK, [bp.z_index, w.z_index])
	var bar := bp.bar.get_global_rect()
	var hit := []
	var crossed := 0
	for i in 8:
		var r := w.row_rect(i)
		var both := r.intersection(bar)
		crossed += int(both.has_area())
		var pt := both.get_center() if both.has_area() else r.get_center()
		w.index = (i + 1) % 8  # 先挪开，点到才会回到 i
		for pressed in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pressed
			ev.position = pt
			ev.global_position = pt
			get_viewport().push_input(ev, true)
			await get_tree().process_frame
		hit.append(w.index == i and not bp.open)
	_check("cd.eight_rows_clickable", crossed > 0 and not hit.has(false), [crossed, hit, bar, w.get_global_rect()])
	SecondBar.close(sc)
	await get_tree().process_frame
	await get_tree().process_frame
	XSkinNoticeLane.auto_tick = auto_tick
	XSkinNoticeLane.reset()
	XUiSkin.FORCE = false


## ---- 返修（小A 核 T945）：甚尔、云裳、黑鸦、破印和试锋掉落、饿狼首领战、迎锋 ----

## 甚尔天逆鉾：首领不封（真出手），小怪照封；关掉开关守层者会被封
func _toji_seal() -> void:
	var sealed := {}
	for kind in ["f28", "f26", "standin", "guild", "war", "mob"]:
		for wide in [true, false]:
			var o := _open(kind)
			var lg: XBattleLogic = o[0]
			var t: XEnemy = o[1]
			var a := _guest(lg, XToji.ACTOR)
			t.add_param(0, 1.0e13)  # 小怪也打不死，才看得到封没封上
			t.param_refresh()
			XTianqiCombat.BOSS_UNIFIED = wide
			var n := 0
			for i in 6:
				a.hp = a.mhp
				a.mp = a.mmp
				t.hp = t.mhp
				lg._state_remove(t, XToji.SEAL)
				XToji.seal_turn.clear()
				lg.act(a, XDB.rec("Skills", XToji.MAIN[3]), t)
				n += int(t.state_ids.has(XToji.SEAL))
			XTianqiCombat.BOSS_UNIFIED = true
			sealed["%s_%s" % [kind, wide]] = n
			lg.end_battle(1)
	for kind in ["f28", "f26", "standin", "guild", "war"]:
		_check("toji.no_seal_" + kind, sealed[kind + "_true"] == 0, sealed)
	_check("toji.mob_sealed", sealed.mob_true > 0 and sealed.mob_false > 0, sealed)
	_check("toji.old_sealed", sealed.f28_false > 0 and sealed.f26_false > 0, sealed)


## 往场上塞一个指定角色
func _guest(lg: XBattleLogic, id: int) -> XActor:
	var a: XActor = lg.state.actor(id)
	a.change_level(99)
	a.refresh_passive()
	a.recover_all()
	lg.actors[0] = a
	return a


## 云裳钉影：目标下次出手 −20%，首领 −10%
func _yunshang_weaken() -> void:
	var out := {}
	for kind in ["f28", "f26", "standin", "guild", "war", "mob"]:
		var o := _open(kind)
		var t: XEnemy = o[1]
		for wide in [true, false]:
			XTianqiCombat.BOSS_UNIFIED = wide
			var keep: Dictionary = XYunshang.frame
			XYunshang.frame = {"user": t, "weaken": true, "glow": 1.0}
			var v := XYunshang.damage_ops(XDB.rec("Skills", 1), t, o[0].actors[0]).filter(func(x): return x.field == "incomingMultiplier")
			XYunshang.frame = keep
			out["%s_%s" % [kind, wide]] = v[0].value if v.size() == 1 else -1.0
		XTianqiCombat.BOSS_UNIFIED = true
		o[0].end_battle(1)
	for kind in ["f28", "f26", "standin", "guild", "war"]:
		_check("yunshang.half_" + kind, _near(out[kind + "_true"], 0.9) and _near(out[kind + "_false"], 0.8), out)
	_check("yunshang.mob", _near(out.mob_true, 0.8) and _near(out.mob_false, 0.8), out)


## 黑鸦收魂：首领 ×10（封顶 50）
func _raven_soul() -> void:
	var o := _open("mob")
	var foes := {}
	for id in [2, 20, 29, 746, 753, 886]:
		var e := XEnemy.new()
		e.setup(id, 1)
		e.elite = false
		var v := []
		for wide in [true, false]:
			XTianqiCombat.BOSS_UNIFIED = wide
			v.append(XRaven.soul_gain(e))
		XTianqiCombat.BOSS_UNIFIED = true
		foes[id] = v
	_check("raven.boss_soul", foes[2][0] == foes[2][1] and foes[2][0] < 50 and foes[20][0] == 50 and foes[29][0] == 50 and foes.values().any(func(v): return v[1] < v[0]), foes)
	print("T945 SOUL ", foes)
	o[0].end_battle(1)


## 破印、试锋掉落：结算时首领已经倒下，照样算首领
func _breaker_drop() -> void:
	var out := {}
	for kind in ["standin", "mob"]:
		var o := _open(kind)
		var lg: XBattleLogic = o[0]
		if kind == "standin":
			lg.enemies.assign([o[1]])  # 只留替身求道者：它不在血条表、名字也不带老前缀
		for wide in [true, false]:
			XTianqiCombat.BOSS_UNIFIED = wide
			for e in lg.enemies:
				e.hp = e.mhp
				e.state_ids.erase(1)
			var alive: bool = XTianqiBreaker._is_dungeon_boss(lg, lg.state)
			for e in lg.enemies:
				e.hp = 0
				e.state_ids.append(1)
			out["%s_%s" % [kind, wide]] = [alive, XTianqiBreaker._is_dungeon_boss(lg, lg.state), XTianqiBreaker._is_abyss_or_elite(lg, lg.state)]
		XTianqiCombat.BOSS_UNIFIED = true
		lg.end_battle(1)
	_check("breaker.dead_boss", out.standin_true == [true, true, true] and out.standin_false[1] == false and not out.mob_true[1], out)


## 饿狼首领战：开战时认，赢了突破 +5（小怪 +1）
func _garou_boss() -> void:
	var now := {}
	var old := {}
	for kind in NEW + ["f28", "hongjun", "qiyin", "dragon", "mob"]:
		for wide in ([true, false] if kind in ["guild", "low", "f28"] else [true]):
			XTianqiCombat.BOSS_UNIFIED = wide
			var o := _open(kind)
			(now if wide else old)[kind] = o[0]._garou_boss
			o[0].end_battle(1)
	XTianqiCombat.BOSS_UNIFIED = true
	_check("garou.all_bosses", now.keys().all(func(k): return now[k] == (k != "mob")), now)
	_check("garou.old_missed", old == {"guild": false, "low": false, "f28": true}, old)
	print("T945 GAROU 改后 ", now, " 改前 ", old)
	var s := _state()
	var a: XActor = s.actor(XGarou.ACTOR)
	a.change_level(99)
	var gain := []
	for boss in [true, false]:
		var b0 := XGarou.breakthroughs(a)
		XGarou.credit_victory(s, a, boss)
		gain.append(XGarou.breakthroughs(a) - b0)
	_check("garou.credit", gain == [5, 1], gain)


## 迎锋：首领问统一判定；使徒另认；745／752／893 照样不算；原来认的一只不少
func _yingfeng() -> void:
	var got := {}
	for kind in NEW + ["f28", "hongjun", "qiyin", "dragon", "mob"]:
		var o := _open(kind)
		var v := []
		for wide in [true, false]:
			XTianqiCombat.BOSS_UNIFIED = wide
			v.append(XTianqiBrandRealm.is_boss_attacker(o[1], o[0]))
		XTianqiCombat.BOSS_UNIFIED = true
		got[kind] = v
		if kind == "mob":
			var units := {}
			units[o[1]] = {"tier": "qinran"}
			o[0].set_meta(XTianqiBrand._ALIEN_METAS[0], {"preset": "apostle10", "units": units})
			_check("yingfeng.apostle", XTianqiBrandRealm.is_boss_attacker(o[1], o[0]), null)
			o[0].remove_meta(XTianqiBrand._ALIEN_METAS[0])
		o[0].end_battle(1)
	_check("yingfeng.bosses", got.keys().all(func(k): return got[k][0] == (k != "mob")), got)
	_check("yingfeng.standin_new", got.standin == [true, false], got)
	var lost := []
	var more := 0
	var excl := {}
	_state()
	for id in range(1, XDB.table("Enemies").size()):
		if XDB.rec("Enemies", id).is_empty():
			continue
		var e := XEnemy.new()
		e.setup(id, 1)
		XTianqiCombat.BOSS_UNIFIED = true
		var a := XTianqiBrandRealm.is_boss_attacker(e)
		XTianqiCombat.BOSS_UNIFIED = false
		var b := XTianqiBrandRealm.is_boss_attacker(e)
		more += int(a and not b)
		if b and not a:
			lost.append([id, e.data().get("name", "")])
		if id in [745, 752, 893]:
			excl[id] = a
	XTianqiCombat.BOSS_UNIFIED = true
	_check("yingfeng.none_lost", lost.is_empty() and more > 100, [lost, more])
	_check("yingfeng.excluded", excl.size() == 3 and not excl.values().has(true), excl)
	print("T945 YINGFENG 多认 ", more, " 少认 ", lost)


## 名字没有首领前缀的两只归档：肉山、夏娜心魔（敌人数值统一线）
func _line_tier() -> void:
	for troop in [2028, 2029, 901, 823]:
		var tiers := []
		for wide in [true, false]:
			XTianqiCombat.BOSS_UNIFIED = wide
			var s := _state()
			s.set_variable(20, 30)
			var lg := XBattleLogic.new()
			lg.setup(troop, s, XBattleRandom.create("t945l"))
			var rep := XTianqiEnemyLine.shadow_report(lg, s)
			tiers.append([rep.get("skipped", ""), rep.get("enemies", []).map(func(r): return r.tier), roundi(lg.enemies[0].mhp), roundi(lg.enemies[0].atk)])
			lg.end_battle(1)
		XTianqiCombat.BOSS_UNIFIED = true
		if troop == 2029:
			_check("line.shana_tier", tiers[0][1] == ["boss"] and tiers[1][1] == ["minion"] and tiers[0][2] == tiers[1][2] and tiers[0][3] == tiers[1][3], tiers)
		print("T945 LINE ", troop, " 改后 ", tiers[0], " 改前 ", tiers[1])
	_state()
	for id in [2026, 2027]:
		var e := XEnemy.new()
		e.setup(id, 1)
		var nm := str(e.data().get("name", ""))
		var legacy: String = XTianqiEnemyLine.tier_of_name(nm, XEnemy.boss_id(id)).tier
		var now: String = XTianqiEnemyLine.tier_of_name(nm, XTianqiCombat.boss_or(e, XEnemy.boss_id(id))).tier
		_check("line_tier.%d" % id, legacy == "minion" and now == "boss", [nm, legacy, now])


## 霸体周期、首领强化只认原标记（要不要放宽由协调定）
func _armor_untouched() -> void:
	for kind in ["f26", "abyss2", "guild", "war"]:
		var o := _open(kind)
		var t: XEnemy = o[1]
		t.boss_strong_count = 3
		t.sync_boss_armor(true)
		_check(kind + ".no_new_hyper_armor", not t.boss_hyper_armor and t.boss_output_rate() == 1.0 and t.boss_attribute_rate() == 1.0, null)
		o[0].end_battle(1)


## 西游档：开关开、关逐条一样，而且就是原标记
func _xiyou() -> void:
	for kind in ["f26", "abyss2", "guild", "low", "standin", "f28", "mob"]:
		var got := []
		for wide in [true, false]:
			XTianqiCombat.BOSS_UNIFIED = wide
			var o := _open(kind, false)
			var t: XEnemy = o[1]
			got.append([_rules(o[0], t), XTianqiCombat.boss_or(t, false), XBossStatus.is_boss(t) == t.boss_difficulty_boss])
			o[0].end_battle(1)
		XTianqiCombat.BOSS_UNIFIED = true
		_check("xiyou.%s_same" % kind, got[0] == got[1] and not got[0][1] and got[0][2], got)


func _plague() -> void:
	for clamp in [true, false]:
		XTianqiPlagueAlien.CLAMP_RESOURCES = clamp
		var s := _state()
		s.flags.tianqi["line"] = "plague"
		var lg := XBattleLogic.new()
		lg.setup(246, s, XBattleRandom.create("t945p"))
		XTianqiPlagueAlien.apply(lg, s, "test", [{"enemy": lg.enemies[0], "tier": "qinran", "kind": "gland"}])
		XTianqiPlagueAlien.refresh(lg)
		var a: XActor = lg.actors[0]
		a.hp = a.mhp
		a.mp = a.mmp
		var full := [a.mhp, a.mmp]
		XTianqiPlagueAlien._mark(XTianqiPlagueAlien.fight(lg), a).poison = [3]
		XTianqiPlagueAlien._mark(XTianqiPlagueAlien.fight(lg), a).defy = 2
		XTianqiPlagueAlien.refresh(lg)
		var low := [a.mhp, a.mmp]
		_check("plague.caps_drop_%s" % clamp, low[0] < full[0] and low[1] < full[1], [full, low])
		_check("plague.clamped_%s" % clamp, (a.hp == low[0] and a.mp == low[1]) if clamp else (a.hp == full[0] and a.mp == full[1]), [a.hp, a.mp, low])
		if clamp:
			a.hp = low[0] - 5.0
			XTianqiPlagueAlien._mark(XTianqiPlagueAlien.fight(lg), a).poison = []
			XTianqiPlagueAlien._mark(XTianqiPlagueAlien.fight(lg), a).defy = 0
			XTianqiPlagueAlien.refresh(lg)
			_check("plague.back_up_keeps_current", a.mhp == full[0] and a.hp == low[0] - 5.0 and a.mp == low[1], [a.mhp, a.hp, a.mp])
			var b: XActor = lg.actors[1]
			b.hp = 0.0
			b.refresh_resources()
			XTianqiPlagueAlien.refresh(lg)
			_check("plague.dead_stays_dead", b.is_dead() and b.hp == 0.0, null)
		lg.end_battle(1)
	XTianqiPlagueAlien.CLAMP_RESOURCES = true


## 名刀饮血：普攻真放
func _steal() -> void:
	for affix in [false, true]:
		for cap in [true, false]:
			XTianqiAffixBattle.WEAPON_STEAL_CAP = cap
			var o := _open("mob")
			var lg: XBattleLogic = o[0]
			var a: XActor = lg.actors[3]
			var t: XEnemy = o[1]
			a.keep_unequippable = true
			a.equips[0] = XGear.create("weapon", 466, lg.state)
			if affix:
				a.equips[1] = {"kind": "armor", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3, "tianqi_affixes": [{"key": "lifesteal", "tier": 4, "grade": "normal", "extra": {}}]}
			a.add_param(0, 1.0e4)
			a.param_mark_dirty()
			a.param_refresh()
			XTianqiAffixBattle._store(lg)["views"] = {}
			t.add_param(0, 1.0e9)
			t.param_refresh()
			t.hp = t.mhp
			var was := t.hp
			a.hp = 1.0
			lg.act(a, XDB.skill_for(a, 344), t)
			var pct := (a.hp - 1.0) / a.mhp * 100.0
			print("STEAL affix=%s cap=%s 打 %d 回 %d＝最大生命 %.1f%%" % [affix, cap, was - t.hp, a.hp - 1.0, pct])
			_check("steal.affix_%s_cap_%s" % [affix, cap], t.hp < was and (_near(pct, 20.0, 1e-2) if cap else pct > 25.0), pct)
			lg.end_battle(1)
	XTianqiAffixBattle.WEAPON_STEAL_CAP = true


## T952 关闭时保留 T945 的 4892 元素增幅；开启后的御天光环由 xiyou_tianqi_state_live 实测。
func _aura() -> void:
	var was_t952 := XTianqiBase.TUNE_T952
	XTianqiBase.TUNE_T952 = false
	XTianqiSkills.reload_table()
	var s := _state()
	var a: XActor = s.actor(1)
	var before := {}
	for e in range(1, 16):
		before[e] = XDamage.own_bonus(a, e)
	a.learn_skill(4892)
	a.param_mark_dirty()
	var bad := []
	for e in range(1, 16):
		var d := XDamage.own_bonus(a, e) - float(before[e])
		if absf(d - (0.0 if e == 10 else 0.35)) > 1e-6:
			bad.append([e, d])
	_check("aura4892.plus35_each", bad.is_empty(), bad)
	# 过封顶：记进角色自带那一格，每系最多 +30%（split_caps.lines.self）
	a.refresh_passive()
	var by: Dictionary = XTianqiLedger.passive_buckets(a, [XDB.rec("Skills", 4892)])
	var cut := {"skill": 0.0, "bonus": 0.0, "crit": 0.0, "element": {}}
	XTianqiLedger._self_cap(by, {"wtypes": [], "types": [], "pass_pooled": false}, cut)
	_check("aura4892.capped", XTianqiLedger.SELF_CAP and XTianqiLedger.split_caps_on() and _near(float(by.passiveELUP.get(1, {}).get("actor", 0.0)), 0.35) and _near(float(cut.element.get(1, 0.0)), 0.05) and cut.element.size() == 14, [by.passiveELUP, cut])
	_state(false)
	_check("aura4892.xiyou_note_untouched", str(XDB.rec("Skills", 4892).note).contains("<Element Amplify 8: +35%>") and not str(XDB.rec("Skills", 4892).note).contains("passiveELUP08"), null)
	XTianqiBase.TUNE_T952 = was_t952
	XTianqiSkills.reload_table()
