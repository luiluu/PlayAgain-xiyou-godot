extends Node
## T880 启封马老师切磋（XTianqiMaSpar）：
## 一、对话与建议层数只在启封档改，西游档原样；二、大厅地图里走一遍 EV009：打满 10 回合自动收场、总伤害＝逐行之和＝马老师掉的血；
## 三、打完原状态一字不变（经验、熟练、金钱、背包、计数、血蓝 TP、冷却、状态、上一场队伍）、全局成就不变、切磋中不写盘；
## 四、中途收手；五、全员倒下（不走战败、不删档）；六、取消不开战；七、西游档 EV009 仍是原版事件。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"
const WaitBudget := preload("res://tests/wait_budget.gd")
const TIMEOUT_MS := 300000

## 不开地图的宿主：切磋开的战斗用下面的子类，指令由 plan 定
class SparBattle extends XBattleScene:
	var plan := "auto"
	var over_skill := {}
	var summary := {}
	var turns := 0
	var saved_during := true
	var achieved_during := false

	func _command(u: XBattler):
		turns = logic.turn
		saved_during = XSave.save(Kit.SLOT) or XSave.save_auto()
		XAchievement.reward(95)
		achieved_during = XState.current.achievements.get("95") == true
		if u is XActor and plan == "over":  # 每个指令都先打一下超过总生命的
			logic.apply(u, over_skill, logic.enemies[0])
		if u is XActor and plan == "escape" and logic.turn >= 3:
			logic.try_escape()
			await _escape_success()
			return "escaped"
		if u is XActor and plan == "wipe":
			for a in logic.actors:
				a.hp = 0.0
				a.add_state(1)
			return [null, null]
		return logic.decide(u)

	func _spar_end(reason: String) -> void:
		turns = logic.turn
		summary = XTianqiMaSpar.tallies(logic)
		summary.reason = reason
		summary.mastery = logic.actors.reduce(func(n, a): return n + a.mastery_uses.values().reduce(func(x, y): return x + y, 0.0), 0.0)
		summary.full = logic.enemies.all(func(e): return e.hp == e.mhp)
		summary.dealt = logic.enemies.reduce(func(n, e): return n + e.dealt, 0.0)
		summary.alive = logic.enemies.all(func(e): return e.is_alive())
		var e: XEnemy = logic.enemies[0]
		summary.enemy = [e.def, e.mdf, e.mhp, e.pdr, e.mdr, range(1, XDB.system().elements.size()).map(func(i): return e.element_rate(i)), e.state_ids]
		summary.lines = XTianqiMaSpar.result_message(logic, reason).lines
		await super(reason)


class Host:
	var node: Node
	var plan := "auto"
	var battle: SparBattle

	## 公式节点（照 Skills.json 的 formulaProgram）：数、目标属性、二元运算、三元
	static func num(v: float) -> Dictionary:
		return {"op": "literal", "pos": 0, "value": v}

	static func target(name: String) -> Dictionary:
		return {"op": "property", "pos": 0, "receiver": "b", "name": name}

	static func bin(op: String, l: Dictionary, r: Dictionary) -> Dictionary:
		return {"op": "binary", "pos": 0, "operator": op, "left": l, "right": r}

	## 拿库里的百分比招 8202（测试用招，启封没按号改它）换一条公式：无浮动、无暴击、无属性、无附加效果
	static func formula_skill(value: Dictionary) -> Dictionary:
		var skill: Dictionary = XDB.rec("Skills", 8202).duplicate(true)
		skill.damage.variance = 0
		skill.damage.critical = false
		skill.damage.elementId = 0
		skill.damage.formulaProgram.steps = [{"op": "expr", "pos": 0, "value": value}]
		skill.effects = []
		skill.note = ""
		skill.successRate = 100
		skill.hitType = 0
		return skill

	func start_battle(troop: int, escape: bool, lose: bool) -> int:
		battle = SparBattle.new()
		battle.plan = plan
		battle.over_skill = Host.formula_skill(Host.bin("*", Host.target("mhp"), Host.num(50.0)))
		battle.setup(troop, escape, lose, XDB.map(5))
		node.get_tree().root.add_child(battle)
		var result: int = await battle.finished
		battle.bgm.stop()
		battle.se.stop()
		battle.queue_free()
		return result


var results: Array = []
var kit
var map_turns := 0
var map_battles: Array = []


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _run() -> void:
	kit = Kit.new("xiyou_tianqi_ma_spar")
	Engine.time_scale = 8.0
	_texts()
	_floor_hp()
	_percent()
	_compare()
	_floor30()
	await _direct("auto")
	await _direct("over")
	await _direct("escape")
	await _direct("wipe")
	await _on_map()
	Engine.time_scale = 1.0
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _texts() -> void:
	var s := Kit.new_game()
	var plain := XState.new_game_blank()
	var chair := "<副本协会主席>真诚为大家\\c[4]服务\\c[0]"
	var m := XTianqiMaSpar.rewrite_message(s, 82, 6, {"lines": [chair]})
	_check("chairman_line", m.lines.size() == 2 and str(m.lines[1]).contains("16层"), m)
	_check("chairman_once", XTianqiMaSpar.rewrite_message(s, 82, 6, m).lines.size() == 2)
	_check("abyss_chairman", XTianqiMaSpar.rewrite_message(s, 141, 8, {"lines": ["\\n<副本协会主席>呵呵，天道扭曲"]}).lines.size() == 2)
	_check("chairman_other_line", XTianqiMaSpar.rewrite_message(s, 82, 6, {"lines": ["<副本协会主席>进去吧！"]}).lines.size() == 1)
	for row in [[148, 9, "<协会会长>我阐述你的梦！！"], [189, 1, "\\n<副本协会 主席>哼~！撞了人\\c[10]还想走\\c[0]~?"], [198, 1, "\\n<协会主席>可否改日再战，我现在两腿发软，腰都挺不直~！"]]:
		var got: Dictionary = XTianqiMaSpar.rewrite_message(s, row[0], row[1], {"lines": [row[2]]})
		_check("chairman_odd_%d" % row[0], got.lines.size() == 2 and got.lines[1] == XTianqiMaSpar.CHAIRMAN_LINE, got)
		_check("chairman_odd_xiyou_%d" % row[0], XTianqiMaSpar.rewrite_message(plain, row[0], row[1], {"lines": [row[2]]}).lines.size() == 1)
	_check("chairman_odd_scope", XTianqiMaSpar.rewrite_message(s, 189, 1, {"lines": ["\\n<信徒 村民>年轻人，你撞到我了~！"]}).lines.size() == 1)
	_check("guard_line", (XTianqiMaSpar.GUARD_LINE % 16).contains("第16层"))
	_check("tower_line", str(XTianqiMaSpar.rewrite_message(s, 31, 4, {"lines": ["\\n<勇者之塔>"]}).lines[-1]).contains("16层"))
	_check("tower_elsewhere", XTianqiMaSpar.rewrite_message(s, 18, 2, {"lines": ["勇者之塔"]}).lines.size() == 1)
	_check("xiyou_text_untouched", XTianqiMaSpar.rewrite_message(plain, 82, 6, {"lines": [chair]}).lines.size() == 1
		and XTianqiMaSpar.rewrite_message(plain, 31, 4, {"lines": ["\\n<勇者之塔>"]}).lines.size() == 1)
	_check("intercept_scope", XTianqiMaSpar.intercepts(s, 5, 9) and not XTianqiMaSpar.intercepts(s, 5, 10) and not XTianqiMaSpar.intercepts(plain, 5, 9))


## 生命照已通关最高层守层者
func _guardian_mhp(s: XState, floor_no: int) -> float:
	var keep := XState.current
	var probe := XState.from_dict(s.to_dict().duplicate(true))
	XState._become_current(probe)
	var logic := XBattleLogic.new()
	logic.setup(int(XGuardianRework.TROOPS[floor_no]), probe)
	var out := 0.0
	for e in logic.enemies:
		if XGuardianRework.floor_of(e.enemy_id) == floor_no:
			out = maxf(out, e.mhp)
	logic.end_battle(-1)
	XState._become_current(keep)
	return out


func _floor_hp() -> void:
	var s := Kit.new_game()
	s.set_variable(20, 0)
	_check("floor_none", XTianqiMaSpar.hp_floor(s) == 1, s.variable(20))
	var one := float(XTianqiMaSpar.guardian_profile(s).params[0])
	_check("hp_floor1", one > 0.0 and one == _guardian_mhp(s, 1), [one, _guardian_mhp(s, 1)])
	s.set_variable(20, 17)
	var high := float(XTianqiMaSpar.guardian_profile(s).params[0])
	_check("hp_floor16", XTianqiMaSpar.hp_floor(s) == 16 and high == _guardian_mhp(s, 16) and high > one, [high, one])
	s.set_variable(20, 40)
	_check("hp_floor_cap", XTianqiMaSpar.hp_floor(s) == XTianqiMaSpar.HP_FLOOR_MAX)
	_check("probe_restores", XState.current == s)


## 百分比招、超过总生命、斩杀：按定下的生命算，打完回满
func _percent() -> void:
	var s := Kit.new_game()
	s.set_variable(20, 17)
	var hp := float(XTianqiMaSpar.guardian_profile(s).params[0])
	XTianqiMaSpar.guard = XTianqiMaSpar.guardian_profile(s)
	XTianqiMaSpar.running = true
	XTianqiMaSpar.damage = {}
	XTianqiMaSpar.other = 0.0
	var logic := XBattleLogic.new()
	logic.setup(XTianqiMaSpar.TROOP, s)
	var e: XEnemy = logic.enemies[0]
	var a: XActor = logic.actors[0]
	var g: Dictionary = XTianqiMaSpar.guard
	_check("dummy_hp", absf(e.mhp - hp) <= 2.0 and e.hp == e.mhp, [e.mhp, hp])
	_check("dummy_boss", e.boss_difficulty_boss and XGuardianRework.guardian_floor(e) == 16 and XTianqiElements.is_boss_enemy(e)
		and XTianqiSkills.boss_pct_immune(a, e, 5625), [e.boss_difficulty_boss, XGuardianRework.guardian_floor(e)])
	var hit := func(value: Dictionary) -> float:
		return float(logic.apply(a, Host.formula_skill(value), e).record_hp)
	var tenth := Host.bin("*", Host.target("mhp"), Host.num(0.1))
	var flat: float = hit.call(Host.num(10000000.0))
	var pct: float = hit.call(tenth)
	_check("percent_of_floor_hp", flat > 0.0 and absf(pct / flat - e.mhp * 0.1 / 10000000.0) < pct / flat * 0.001, [flat, pct, e.mhp])
	var before := float(XTianqiMaSpar.damage.get(a.actor_id, 0.0))
	var over: float = hit.call(Host.bin("*", Host.target("mhp"), Host.num(30.0)))
	_check("over_total_unclamped", over > e.mhp and float(XTianqiMaSpar.damage.get(a.actor_id, 0.0)) - before == over, [over, e.mhp])
	_check("over_still_alive", e.is_alive() and e.hp == e.mhp and not logic.is_over())
	# 斩杀：目标生命不超过 25% 时翻倍；上一下打出了超过总生命的伤害，这一下看到的还是满血
	var execute: float = hit.call({"op": "select", "pos": 0, "condition": Host.bin("<=", Host.target("hp"), Host.bin("*", Host.target("mhp"), Host.num(0.25))),
		"yes": Host.num(20000000.0), "no": Host.num(10000000.0)})
	_check("execute_sees_full_hp", execute == flat and e.is_alive(), [execute, flat])
	var drain := Host.formula_skill(Host.bin("*", Host.target("mhp"), Host.num(30.0)))
	drain.damage.type = 5
	var sucked := float(logic.apply(a, drain, e).record_hp)
	_check("drain_over_total_unclamped", sucked > e.mhp, [sucked, e.mhp])
	before = float(XTianqiMaSpar.damage.get(a.actor_id, 0.0))
	e.hp -= floorf(e.mhp * 0.03)  # 按百分比直接扣血（不经扣血结算）
	var cut := e.mhp - e.hp
	XTianqiMaSpar.refill(logic, a)
	_check("direct_percent_counted", float(XTianqiMaSpar.damage.get(a.actor_id, 0.0)) - before == cut and e.hp == e.mhp, cut)
	e.hp = 0.0
	_check("never_zero", e.hp == 1.0 and e.is_alive())
	XTianqiMaSpar.refill(logic)
	XTianqiMaSpar.running = false
	XTianqiMaSpar.guard = {}
	logic.end_battle(-1)


## 切磋与同层守层者实战：第 16 层，99 级不穿装备，单下 40 次平均（含浮动、暴击）差在 10% 以内；弱抗表、减伤逐项一致
func _compare() -> void:
	var s := Kit.new_game()
	s.set_variable(20, 17)
	for id in [14, 120]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		var a: XActor = s.actors[id]
		a.change_level(99)
		a.hp = a.mhp
		a.mp = a.mmp
	_plain_deck(s, 16)
	var g := XTianqiMaSpar.guardian_profile(s)
	for row in [[14, 322], [120, 5625]]:
		var real := _single(s, g, row[0], row[1], false)
		var spar := _single(s, g, row[0], row[1], true)
		print("CMP 角色 %d 招 %d 单下 守层者 %.0f 切磋 %.0f（%.1f%%） 整招 %.0f → %.0f" % [row[0], row[1], real.avg, spar.avg, (spar.avg / real.avg - 1.0) * 100.0, real.act, spar.act])
		_check("cmp_single_%d" % row[1], real.avg > 0.0 and absf(spar.avg / real.avg - 1.0) <= 0.1, [real.avg, spar.avg])
		_check("cmp_guard_%d" % row[1], real.guard == spar.guard, [real.guard, spar.guard])


## 弱抗免按开局种子掷，掷到免疫时两边都是 0、比不出东西：对比用的那一层清成无弱抗免
func _plain_deck(s: XState, floor_no: int) -> void:
	XTianqiElements.ensure_deck(s)[str(floor_no)] = {"weak": [], "resist": [], "immune": []}


func _single(s: XState, g: Dictionary, actor_id: int, skill_id: int, spar: bool) -> Dictionary:
	var out := {}
	for whole in [false, true]:
		var keep := XState.current
		var st := XState.from_dict(s.to_dict().duplicate(true))
		XState._become_current(st)
		XTianqiMaSpar.running = spar
		XTianqiMaSpar.guard = g if spar else {}
		XTianqiMaSpar.damage = {}
		XTianqiMaSpar.other = 0.0
		var logic := XBattleLogic.new()
		logic.setup(XTianqiMaSpar.TROOP if spar else int(XGuardianRework.TROOPS[int(g.floor)]), st)
		var a: XActor = st.actors[actor_id]
		var e: XEnemy = null
		for x in logic.enemies:
			if spar or XGuardianRework.floor_of(x.enemy_id) == int(g.floor):
				e = x if e == null or x.mhp > e.mhp else e
		a.hp = a.mhp
		a.mp = a.mmp
		if whole:
			var total := 0.0
			for i in 20:
				e.hp = e.mhp
				a.hp = a.mhp
				a.mp = a.mmp
				a.cooldowns.clear()
				XTianqiMaSpar.damage = {}
				XTianqiMaSpar.other = 0.0
				var before := e.hp
				logic.act(a, XDB.rec("Skills", skill_id), e)
				total += float(XTianqiMaSpar.damage.get(actor_id, 0.0)) + XTianqiMaSpar.other if spar else before - e.hp
			out.act = total / 20.0
		else:
			var sum := 0.0
			var n := 0
			for i in 40:
				e.hp = e.mhp
				a.mp = a.mmp
				var r := logic.apply(a, XDB.rec("Skills", skill_id), e)
				if float(r.record_hp) > 0.0:
					sum += float(r.record_hp)
					n += 1
			out.avg = sum / maxi(1, n)
			out.guard = [roundf(e.def), roundf(e.mdf), snappedf(e.pdr, 0.0001), snappedf(e.mdr, 0.0001), e.boss_difficulty_boss,
				range(1, XDB.system().elements.size()).map(func(i): return e.element_rate(i)), XTianqiElements.enemy_profile(e, logic, st)]
		XTianqiMaSpar.running = false
		XTianqiMaSpar.guard = {}
		logic.end_battle(-1)
		XState._become_current(keep)
	return out


## 小A 复核 P2-1～P2-3：第 16、30 层八项能力值、层号、首领判定、烙印认场都要跟守层者一样
func _floor30() -> void:
	for cleared in [16, 30]:
		var s := Kit.new_game()
		s.set_variable(20, cleared + 1)
		var g := XTianqiMaSpar.guardian_profile(s)
		XTianqiMaSpar.guard = g
		XTianqiMaSpar.running = true
		var logic := XBattleLogic.new()
		logic.setup(XTianqiMaSpar.TROOP, s)
		var e: XEnemy = logic.enemies[0]
		var got := [e.mhp, e.mmp, e.atk, e.def, e.mat, e.mdf, e.agi, e.luk]
		var same := true
		for i in 8:
			same = same and absf(got[i] - float(g.params[i])) <= maxf(1.0, float(g.params[i]) * 0.00001)
		_check("params8_%d" % cleared, same and e.mp == e.mmp, [got, g.params, e.mp])
		_check("incoming_rates_%d" % cleared, is_equal_approx(e.pdr, g.pdr) and is_equal_approx(e.mdr, g.mdr),
			[e.pdr, g.pdr, e.mdr, g.mdr])
		_check("enemy_floor_%d" % cleared, XTianqiCombat.enemy_floor(e) == cleared, XTianqiCombat.enemy_floor(e))
		_check("brand_boss_%d" % cleared, XTianqiBrandRealm.is_boss_attacker(e), e.boss_difficulty_boss)
		var facts := XTianqiBrand.facts_of(logic, s)
		_check("brand_facts_%d" % cleared, int(facts.guardian_floor) == cleared and str(XTianqiBrand.classify(facts).key) == "guardian:%d" % cleared, facts)
		logic.end_battle(-1)
		logic = XBattleLogic.new()  # 同一份守层者读数开第二场，数不能叠加
		logic.setup(XTianqiMaSpar.TROOP, s)
		_check("params8_again_%d" % cleared, absf(logic.enemies[0].agi - float(g.params[6])) <= 1.0, [logic.enemies[0].agi, g.params[6]])
		XTianqiMaSpar.running = false
		XTianqiMaSpar.guard = {}
		logic.end_battle(-1)
		if cleared == 30:  # 看对手敏捷的招（疾风丸）
			var id := 14
			XTianqi._joining = true
			s.add_actor(id)
			XTianqi._joining = false
			var a: XActor = s.actors[id]
			a.change_level(99)
			a.hp = a.mhp
			a.mp = a.mmp
			_plain_deck(s, 30)
			var real := _single(s, g, id, 1226, false)
			var spar := _single(s, g, id, 1226, true)
			print("CMP 第 30 层 招 1226 单下 %.0f → %.0f" % [real.avg, spar.avg])
			_check("cmp_single_agi", real.avg > 0.0 and absf(spar.avg / real.avg - 1.0) <= 0.1, [real.avg, spar.avg])


func _snapshot(s: XState) -> String:
	var d := s.to_dict().duplicate(true)
	d.erase("playSeconds")
	d.erase("mapEvents")  # 地图上 NPC 走动自己在走，与切磋无关
	return var_to_str(d)


## 出战者带着残血、冷却、状态去切磋
func _prepared() -> XState:
	var s := Kit.new_game()
	var a: XActor = s.battle_members()[0]
	a.hp = floorf(a.mhp * 0.6)
	a.mp = floorf(a.mmp * 0.5)
	a.tp = 7.0
	a.cooldowns[1] = 3.0
	s.gold = 12345
	s.last_troop = [1]
	return s


func _direct(plan: String) -> void:
	var s := _prepared()
	var before := _snapshot(s)
	var last: Array = s.last_troop.duplicate()
	var achievements := JSON.stringify(XConfig.achievements())
	var host := Host.new()
	host.node = self
	host.plan = plan
	await XTianqiMaSpar.spar(host, s)
	var b := host.battle
	var r: Dictionary = b.summary
	_check(plan + "_ended_by_spar", not r.is_empty(), plan)
	if r.is_empty():
		return
	_check(plan + "_state_back", XState.current == s and not XTianqiMaSpar.running)
	var after := _snapshot(s)
	_check(plan + "_state_unchanged", after == before and s.last_troop == last, _diff(before, after))
	_check(plan + "_no_achievement", JSON.stringify(XConfig.achievements()) == achievements and not b.achieved_during)
	_check(plan + "_no_save", not b.saved_during)
	_check(plan + "_no_mastery", r.mastery == 0.0, r.mastery)
	_check(plan + "_enemy_alive", r.alive)
	var g: Dictionary = XTianqiMaSpar.guard
	_check(plan + "_enemy_as_guardian", absf(r.enemy[0] - float(g.params[3])) <= 1.0 and absf(r.enemy[1] - float(g.params[5])) <= 1.0, [r.enemy, g])
	var sum := 0.0
	for row in r.rows:
		sum += row[1]
	_check(plan + "_total_is_sum", sum == r.total, [sum, r.total, r.rows])
	_check(plan + "_hp_set", r.full and absf(r.enemy[2] - float(g.params[0])) <= 2.0, [r.enemy[2], g.params[0]])
	_check(plan + "_lines_fit", r.lines.size() <= 4, r.lines)
	print(plan, " ", b.turns, " 回合 ", r.reason, " ", JSON.stringify(r.rows), " 敌 ", r.enemy)
	match plan:
		"auto":
			_check("ma_never_attacks", r.dealt == 0.0, r.dealt)
			_check("ten_turns", b.turns == XTianqiMaSpar.TURNS and r.total > 0.0, [b.turns, r.total])
		"over":
			_check("ten_turns_over_total", b.turns == XTianqiMaSpar.TURNS and r.total > r.enemy[2] * 10.0, [b.turns, r.total, r.enemy[2]])
		"escape":
			_check("escape_early", b.turns == 3 and r.reason == "这就收手了？", [b.turns, r.reason])
		"wipe":
			_check("wipe_ends", b.turns <= 2 and r.total == 0.0 and r.reason.contains("倒下"), [b.turns, r])


func _diff(a: String, b: String) -> String:
	var x := a.split("\n")
	var y := b.split("\n")
	for i in mini(x.size(), y.size()):
		if x[i] != y[i]:
			return "%d: %s → %s" % [i, x[i], y[i]]
	return "%d/%d" % [x.size(), y.size()]


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _scene() -> Node:
	return get_tree().current_scene


func _on_ui_child(n: Node) -> void:
	if n is XBattleScene:
		n.logic.auto = true
		map_battles.append(n.logic.troop_id)
		n.finished.connect(func(_r): map_turns = n.logic.turn, CONNECT_ONE_SHOT)


func _idle(map: XMapScene) -> void:
	var t0 := WaitBudget.new(TIMEOUT_MS)
	while t0.waiting() and map.busy:
		await get_tree().process_frame


func _on_map() -> void:
	var s := _prepared()
	s.map_id = 5
	s.x = 20
	s.y = 21
	get_tree().change_scene_to_file(MAP_SCENE)
	var t0 := WaitBudget.new(TIMEOUT_MS)
	while t0.waiting() and not (_scene() is XMapScene and _scene().map_id == 5 and not _scene().busy):
		await get_tree().process_frame
	await _frames(30)
	var map: XMapScene = _scene()
	map.ui.child_entered_tree.connect(_on_ui_child)
	var ev: MVEvent = null
	for e in map.events:
		if e.event_id == XTianqiMaSpar.EVENT:
			ev = e
	_check("map_event_present", ev != null)
	if ev == null:
		return
	XMessageBox.auto_answers = [1]
	await _idle(map)
	await map.run_event(ev)
	_check("cancel_no_battle", map_battles.is_empty() and not map.busy, map_battles)
	var before := _snapshot(s)
	await _idle(map)
	XMessageBox.auto_answers = [0]
	before = _snapshot(s)
	await map.run_event(ev)
	_check("map_spar", map_battles == [XTianqiMaSpar.TROOP] and map_turns == XTianqiMaSpar.TURNS, [map_battles, map_turns])
	_check("map_back", XState.current == s and not map.busy and not XTianqiMaSpar.running)
	var after := _snapshot(s)
	_check("map_state_unchanged", after == before, _diff(before, after))
