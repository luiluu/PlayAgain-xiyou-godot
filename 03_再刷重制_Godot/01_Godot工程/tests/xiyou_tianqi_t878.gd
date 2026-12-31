extends Node
## T878：启封自动出手「该放大招时放大招」（XBattleEval.TQ_BIG_FIRST）。
## 一、玄心：没能量时先上全队增益，攒够就放大招；关开关复现原毛病（攒满仍放增益）；龙虎：122TP 选大招不选爆发；
## 二、治疗、救急、护盾、控场不受影响：残血队友先救、残血时增益不压、护盾照放、控制和减益的分不变、辅助位没能量时照上增益；
## 三、零件：封顶、打折、已有同一增益不重复给分；
## 五、动作脚本 setup 段能改：签弟忏悔不再挂设计稿要去掉的 954／955，西游档照旧；
## 四、西游档与敌方 AI：开关开着和关着，选招、每个候选的分数全一样；选招不改战斗、不抽随机数。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const Sect := preload("res://tests/virtual_player/t848_sect_probe.gd")
const BIG_HP := 1e12

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _run() -> void:
	GameApp.fast_headless_frames()
	var kit := Kit.new("xiyou_tianqi_t878")
	seed(878)
	_check("switch.default_on", XBattleEval.TQ_BIG_FIRST)
	_sects()
	_support()
	_parts()
	_no_group()
	_debuff_rate()
	_weak_hit()
	_reported()
	_setup_seq()
	_untouched()
	XBattleEval.TQ_BIG_FIRST = true
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 一队人对一只血极厚的敌人（长战）。sect＞0 时小明学那一派
func _logic(group: Array, sect := 0, tianqi := true, branded := []) -> XBattleLogic:
	var s := XState.new_game(XTianqi.legacy_of("lianyu"), int(group[0]), [])
	if tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "lianyu", "lineup": group.duplicate()}
	s.set_variable(20, 32)
	s.actor_max_level = 81
	XState._become_current(s)
	for id in group:
		if not s.party.has(int(id)):
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	for i in 5:
		s.set_battle_slot(i, int(group[i]) if i < group.size() else 0)
	for id in group:
		s.actor(int(id)).change_level_mv(75)
		if branded.has(id):  # 烙印 75%：过 55% 不合群
			XZhenqi.data(s.actor(id))
			s.actor(id).zhenqi["brand_carved"] = 1
			s.actor(id).zhenqi["brand_realm"] = XTianqiBrand.last_realm()
			s.actor(id).zhenqi["brand"] = roundi(75.0 * XTianqiBrand.scale())
	if sect > 0:
		Sect.learn_sect(s.actor(99), sect)
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("0000000000000878"))
	for e in lg.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	lg.start_turn()
	for b in lg.actors:
		b.recover_all()
	return lg


func _who(lg: XBattleLogic, id: int) -> XActor:
	for a in lg.actors:
		if int(a.actor_id) == id:
			return a
	return null


func _pick(lg: XBattleLogic, id: int, on := true) -> int:
	XBattleEval.TQ_BIG_FIRST = on
	XTianqiAutoPlan.ON = on  # T1018：重现旧毛病时攒大招也关掉，不然它会把大招换回来
	var r := XSmartAI.choose(lg, _who(lg, id), false, false)
	XBattleEval.TQ_BIG_FIRST = true
	XTianqiAutoPlan.ON = true
	return int(r.get("skill", {}).get("id", 0))


func _sects() -> void:
	var lg := _logic([99, 100, 131, 1], 6)
	var a := _who(lg, 99)
	a.tp = 0.0
	_check("xuanxin.open_buff", _pick(lg, 99) == 8026, _pick(lg, 99))
	a.tp = 120.0
	_check("xuanxin.big", _pick(lg, 99) == 8056, _pick(lg, 99))
	_check("xuanxin.off_repro", _pick(lg, 99, false) == 8026, _pick(lg, 99, false))
	lg = _logic([99, 100, 131, 1], 9)
	a = _who(lg, 99)
	a.tp = 122.0
	_check("longhu.big", _pick(lg, 99) == 8059, _pick(lg, 99))


func _support() -> void:
	# 残血：小明圣光手里大招能放，队友一成血，先救人
	var lg := _logic([99, 100, 131, 1], 8)
	var a := _who(lg, 99)
	a.tp = 120.0
	_check("heal.full_hp_big", [8048, 8058].has(_pick(lg, 99)), _pick(lg, 99))  # 群体爆发或单体大招，看敌人数
	for id in [100, 131, 1]:
		_who(lg, id).hp = _who(lg, id).mhp * 0.1
	_check("heal.low_hp_heal", XBattleEval.for_friend(XDB.rec("Skills", _pick(lg, 99))), _pick(lg, 99))
	# 奶妈云霄满能量，队友残血，照样治疗；和关开关选的一样
	lg = _logic([100, 131, 1])
	_who(lg, 100).tp = 200.0
	_who(lg, 1).hp = _who(lg, 1).mhp * 0.1
	var got := _pick(lg, 100)
	_check("heal.yunxiao", [5567, 5571, 5572, 5574].has(got) and got == _pick(lg, 100, false), [got, _pick(lg, 100, false)])
	# 护盾：钟离没盾时，加盾招的分里护盾那部分不动，比普通攻击高
	lg = _logic([107, 1, 100])
	var zl := _who(lg, 107)
	var ai := XSmartAI.new(lg, zl)
	ai._choose(false, false, true)
	var guard: float = ai.score_candidate(XDB.rec("Skills", 5672), false, ai.context).score
	var hit: float = ai.score_candidate(zl.attack_skill(), false, ai.context).score
	_check("shield.over_attack", guard > hit and guard > 0.0, [guard, hit])


func _parts() -> void:
	var lg := _logic([99, 100, 131, 1], 6)
	var a := _who(lg, 99)
	var ev := XBattleEval.create_for(lg, a)
	var team := XDB.rec("Skills", 8026)
	var ally := _who(lg, 1)
	var full := ev.benefit(ally, team, true, false, true)
	_check("part.team_value", is_equal_approx(full, XBattleEval.TQ_BUFF_TEAM) and is_equal_approx(ev.buff_points, full), [full, ev.buff_points])
	ally.hp = ally.mhp * 0.2
	_check("part.low_hp_full", is_equal_approx(ev.benefit(ally, team, true, false, true), 5000.0) and ev.buff_points == 0.0)
	ally.hp = ally.mhp
	ally.add_state(int(team.effects[0].dataId))
	_check("part.has_state_zero", ev.benefit(ally, team, true, false, true) == 0.0)
	var cap := XBattleEval.TQ_BUFF_CAP
	_check("part.cap", is_equal_approx(20000.0 + ev.buff_adjust(20000.0, false), cap) and is_equal_approx(ev.buff_adjust(cap * 0.5, false), 0.0))
	_check("part.ready", is_equal_approx(20000.0 + ev.buff_adjust(20000.0, true), cap * XBattleEval.TQ_BUFF_READY))
	_check("part.scale", XBattleEval.buff_scale(100.0) == 1.0 and is_equal_approx(20000.0 + ev.buff_adjust(20000.0, false, XBattleEval.buff_scale(XBattleEval.TQ_ATTACK_BASE * 3.0)), cap * 3.0))
	# 控制、减益、解除减益的分开关前后一样
	var foe: XBattler = lg.enemies[0]
	var same := true
	for id in [8059, 8056]:
		var on := ev.benefit(foe, XDB.rec("Skills", id), true, true, false)
		XBattleEval.TQ_BIG_FIRST = false
		same = same and on == ev.benefit(foe, XDB.rec("Skills", id), true, true, false)
		XBattleEval.TQ_BIG_FIRST = true
	var stun := {"scope": 1, "damage": {"type": 1}, "effects": [{"code": 21, "dataId": 10, "value1": 1, "value2": 0}, {"code": 32, "dataId": 2, "value1": 3, "value2": 0}]}
	var on2 := ev.benefit(foe, stun, true, true, false)
	XBattleEval.TQ_BIG_FIRST = false
	_check("part.control_same", same and on2 > 0.0 and on2 == ev.benefit(foe, stun, true, true, false), on2)
	XBattleEval.TQ_BIG_FIRST = true
	# 伤害招附带的减益降分，单独的减益招不变
	var ball := XDB.rec("Skills", 103)
	var pure := {"scope": 1, "damage": {"type": 0}, "effects": ball.effects}
	_check("part.debuff_hit", is_equal_approx(ev.benefit(foe, ball, true, true, false), XBattleEval.TQ_DEBUFF_HIT * lg.state_rate(foe, 12)), ev.benefit(foe, ball, true, true, false))
	_check("part.debuff_pure", is_equal_approx(ev.benefit(foe, pure, true, true, false), 4200.0 * lg.state_rate(foe, 12)), ev.benefit(foe, pure, true, true, false))
	# T902 有大招能放时，估伤明显低的小招附带的减益再打折；估伤接近的、大招自己、单独的减益招、敌人、关开关都不打折；控制分不动
	var rate := XBattleEval.TQ_DEBUFF_READY
	_check("ready.rate", ev.debuff_ready_rate(ball, 0.0, 50.0, 100.0) == rate and ev.debuff_ready_rate(ball, 100.0, 50.0, 100.0) == 1.0 and ev.debuff_ready_rate(pure, 0.0, 50.0, 100.0) == 1.0)
	_check("ready.close", ev.debuff_ready_rate(ball, 0.0, 80.0, 100.0) == 1.0)
	_check("ready.enemy", XBattleEval.create_for(lg, foe).debuff_ready_rate(ball, 0.0, 50.0, 100.0) == 1.0)
	XBattleEval.TQ_BIG_FIRST = false
	_check("ready.off", ev.debuff_ready_rate(ball, 0.0, 50.0, 100.0) == 1.0)
	XBattleEval.TQ_BIG_FIRST = true
	_check("ready.debuff", is_equal_approx(ev.benefit(foe, ball, true, true, false, rate), rate * ev.benefit(foe, ball, true, true, false)))
	var only_stun := {"scope": 1, "damage": {"type": 1}, "effects": [stun.effects[0]]}
	_check("ready.control", ev.benefit(foe, only_stun, true, true, false, rate) > 0.0 and ev.benefit(foe, only_stun, true, true, false, rate) == ev.benefit(foe, only_stun, true, true, false))


## 不合群：烙印过 55% 的队友收不到治愈之歌。收得到的都挂上了就别再唱；原来每回合白唱
func _no_group() -> void:
	var lg := _logic([31, 108, 131, 1], 0, true, [108])
	var song := XDB.rec("Skills", 623)
	_check("group.rule", not lg.targets_for(_who(lg, 31), song).has(_who(lg, 108)) and lg.targets_for(_who(lg, 31), song).has(_who(lg, 1)))
	_check("group.first_song", _pick(lg, 31) == 623, _pick(lg, 31))
	for id in [31, 131, 1]:
		_who(lg, id).add_state(55)
		_who(lg, id).add_state(56)
	_check("group.then_attack", XBattleEval.for_opponent(XDB.rec("Skills", _pick(lg, 31))), _pick(lg, 31))
	_check("group.off_repro", _pick(lg, 31, false) == 623, _pick(lg, 31, false))
	_who(lg, 1).hp = _who(lg, 1).mhp * 0.2
	_check("group.low_hp_heal", XBattleEval.for_friend(XDB.rec("Skills", _pick(lg, 31))), _pick(lg, 31))


## 纯辅助：普攻两千点对几千万血，分却有五千多。队里两位不合群时增益只算两个人，不抬一抬就光普攻；都挂上了照旧去打，不空放
func _weak_hit() -> void:
	var lg := _logic([117, 108, 131, 1], 0, true, [108, 131])
	_one_foe(lg)
	for id in [1583, 1584]:  # 神话领域先挂着，剩下的都是一人一条的小增益
		for a in lg.actors:
			a.add_state(id)
	var on := _pick(lg, 117)
	_check("weak.buff", XBattleEval.for_friend(XDB.rec("Skills", on)), on)
	var keep := XBattleEval.TQ_WEAK_BUFF
	XBattleEval.TQ_WEAK_BUFF = 1.0
	var flat := _pick(lg, 117)
	XBattleEval.TQ_WEAK_BUFF = keep
	_check("weak.flat_repro", XBattleEval.for_opponent(XDB.rec("Skills", flat)), flat)
	for a in lg.actors:
		for id in [278, 1559, 1560, 1582]:
			a.add_state(id)
	_check("weak.then_attack", XBattleEval.for_opponent(XDB.rec("Skills", _pick(lg, 117))), _pick(lg, 117))
	_check("weak.share", is_equal_approx(XBattleEval.hit_share(lg.enemies[0].mhp * 0.5, [lg.enemies[0]]), 0.5))


## 协调追加：艾坤的大灌篮、水门的飞雷神
func _reported() -> void:
	var lg := _logic([3, 100, 131])
	_one_foe(lg)
	_check("aikun.dunk", _pick(lg, 3) == 506, _pick(lg, 3))
	_check("aikun.off_repro", _pick(lg, 3, false) == 103, _pick(lg, 3, false))
	# 飞雷神每个敌人合计 1.8 倍、苦无单体 3.6 倍：一个敌人时苦无强一倍，三个以上飞雷神更高
	lg = _logic([103, 100, 131])
	var a := _who(lg, 103)
	a.cooldowns[7090] = 3
	a.cooldowns[7091] = 3
	var foes := lg.enemies.size()
	var many := _pick(lg, 103)
	_check("minato.many", foes < 3 or many == 7089, [foes, many])
	_one_foe(lg)
	_check("minato.single", _pick(lg, 103) == 10735, _pick(lg, 103))


func _one_foe(lg: XBattleLogic) -> void:
	for i in range(1, lg.enemies.size()):
		lg.enemies[i].hp = 0.0
		lg.enemies[i].add_state(1)


func _print_of(lg: XBattleLogic) -> String:
	var f := func(b): return [b.hp, b.mp, b.tp, b.shield, b.state_ids.duplicate(), b.state_turns.duplicate(), b.buffs.duplicate(), b.cooldowns.duplicate()]
	return JSON.stringify([lg.actors.map(f), lg.enemies.map(f), lg.random.snapshot(), lg.turn])


func _ranking(lg: XBattleLogic, a: XActor, on: bool) -> String:
	XBattleEval.TQ_BIG_FIRST = on
	var r := XSmartAI.choose(lg, a)
	XBattleEval.TQ_BIG_FIRST = true
	return JSON.stringify([r.get("skill", {}).get("id", 0), r.get("score", 0.0), r.get("candidates", []).map(func(c): return [c.id, c.score])])


## 签弟《我的忏悔》1016：原版在 setup 段挂 954（全队暴伤 +100%、终伤 +30%）、955，设计稿 v0.3 换成 10801／10802；seq 够不到 setup 段，要 setup_seq
func _setup_seq() -> void:
	var olds := ["Add State 954", "Add State 955"]
	var names := func(cmds: Array) -> Array: return cmds.map(func(c): return str(c[0]))
	for tianqi in [false, true]:
		var lg := _logic([34, 100, 131, 1], 0, tianqi)
		var tag := "tianqi" if tianqi else "xiyou"
		var setup: Array = names.call(XDB.rec("Skills", 1016).yepSeq.setup)
		_check("setup_seq.%s.rec" % tag, olds.all(func(n): return setup.has(n) != tianqi), setup)
		var a := _who(lg, 34)
		a.mp = a.mmp
		lg.act(a, XDB.rec("Skills", 1016), null)
		var got: Array = lg.actors.map(func(b): return [b.state_ids.has(954), b.state_ids.has(10801)])
		_check("setup_seq.%s.team" % tag, got.all(func(x): return x == [not tianqi, tianqi]), got)
		_check("setup_seq.%s.foe" % tag, lg.enemies.all(func(b): return b.state_ids.has(955) != tianqi), lg.enemies.map(func(b): return b.state_ids))
	# 只删点名的命令，别的命令和别的段不动；三段各认自己的键
	var base := {"id": 1, "effects": [], "yepSeq": {"setup": [["Add State 954", ["actors"]], ["wait", ["1"]]], "whole": [["action effect", []]], "target": [["Add State 954", ["target"]]],
		"follow": [["Add State 7", ["user"]]], "finish": [["Add State 7", ["user"]]]}}
	var ops := [{"op": "drop_cmd", "match": "Add State 954"}]
	XTianqiSkills.data()
	XTianqiSkills._skills[99999] = {"setup_seq": ops, "finish_seq": [{"op": "drop_cmd", "match": "Add State 7"}]}
	var cut: Dictionary = XTianqiSkills.build(99999, base).yepSeq
	XTianqiSkills._skills.erase(99999)
	_check("setup_seq.only_named", [cut.setup, cut.target, cut.follow, cut.finish].map(names) == [["wait"], ["Add State 954"], ["Add State 7"], []] and base.yepSeq.setup.size() == 2, cut)


func _untouched() -> void:
	# 西游档：几队人、几种能量和血量，逐次选招与候选分全一样
	for group in [[99, 100, 131, 1], [107, 1, 100, 94], [2, 45, 96, 118], [3, 7, 27, 60]]:
		var lg := _logic(group, 6 if group.has(99) else 0, false)
		var bad := []
		for step in [[0.0, 1.0], [0.5, 0.6], [1.0, 1.0], [1.0, 0.2]]:
			for a in lg.actors:
				a.tp = a.max_tp() * float(step[0])
				a.hp = a.mhp * float(step[1])
			for a in lg.actors:
				if _ranking(lg, a, true) != _ranking(lg, a, false):
					bad.append([int(a.actor_id), step])
		_check("xiyou.same.%d" % int(group[0]), bad.is_empty(), bad)
	# 敌方估值不进新规则
	var lg := _logic([99, 100, 131, 1], 6)
	var foe := XBattleEval.create_for(lg, lg.enemies[0])
	_check("enemy.off", not foe.big_first() and XBattleEval.create_for(lg, lg.actors[0]).big_first())
	var before := _print_of(lg)
	for a in lg.actors:
		XSmartAI.choose(lg, a)
	_check("readonly", before == _print_of(lg))


## T902 返修：有大招能放时小招减益打折，比的是打到全体敌人的总伤；辅助不打折；封技、封魔算控制
func _debuff_rate() -> void:
	var rate := func(id: int, foes: int, skill: int) -> float:
		var lg := _logic([id, 1, 100, 31])
		while lg.enemies.size() > foes:
			lg.enemies.pop_back()
		var a := _who(lg, id)
		a.tp = 100.0
		var ai := XSmartAI.new(lg, a)
		ai._choose(false, false, true)
		_check("rate.ready_%d_%d" % [id, foes], bool(ai.context.get("bigReady", false)) and lg.enemies.size() == foes, lg.enemies.size())
		return ai.debuff_rate_of(ai.valued(XDB.rec("Skills", skill), false), ai.context, ai.directed(XDB.rec("Skills", skill), false))
	# T998 修准 101 琼霄 5577 双蛟逐月 1067 ×4 后，单体估伤已高于 10733（实打 10690 vs 4996），1 敌也不应打折；改用 32 号 1698 挫志怒吼（全体减益 vs 6913 单体大招）验 3 敌 1.0 / 1 敌 0.5
	for r in [[32, 1698], [123, 6031]]:
		var many: float = rate.call(r[0], 3, r[1])
		var one: float = rate.call(r[0], 1, r[1])
		_check("rate.group_%d" % r[0], many == 1.0 and one == XBattleEval.TQ_DEBUFF_READY, [many, one])
	_check("rate.group_101_5577_strong", rate.call(101, 1, 5577) == 1.0, rate.call(101, 1, 5577))
	var tang: float = rate.call(105, 1, 7023)
	_check("rate.support", tang == 1.0, tang)
	var lg := _logic([131, 1, 100, 31])
	while lg.enemies.size() > 1:
		lg.enemies.pop_back()
	_who(lg, 131).tp = 100.0
	_check("rate.tank_big", _pick(lg, 131) == 5649, _pick(lg, 131))
	# T1020 统一减益分类后，5647 紧绷节拍（状态 1172，物抗×3）也认成减益：关折减时先被 5647 带离大招 5649，敌方已有 1172 时仍会被 5646 带离 5649；开折减均选大招 5649
	XBattleEval.TQ_DEBUFF_READY = 1.0
	var repro := _pick(lg, 131)
	_check("rate.tank_repro", repro == 5647 and XSideStatus.debuff_tab(XDB.rec("States", 1172)), repro)
	lg.enemies[0].add_state(1172)
	_check("rate.tank_repro_5646", _pick(lg, 131) == 5646, _pick(lg, 131))
	XBattleEval.TQ_DEBUFF_READY = 0.5
	_check("rate.tank_big_with_1172", _pick(lg, 131) == 5649, _pick(lg, 131))
	lg.enemies[0].remove_state(1172)
	var ev := XBattleEval.create_for(lg, _who(lg, 131))
	var foe: XBattler = lg.enemies[0]
	var seal := 130  # 封技：只有特性 42，没有行动限制（吃我一痔、黄牌、球来等带它）
	var act := {"scope": 1, "damage": {"type": 1}, "effects": [{"code": 21, "dataId": seal, "value1": 1, "value2": 0}]}
	var full := ev.benefit(foe, act, true, true, false)
	_check("rate.seal", int(XDB.rec("States", seal).restriction) == 0 and full > 0.0 and is_equal_approx(ev.benefit(foe, act, true, true, false, 0.5), full), [seal, full, ev.benefit(foe, act, true, true, false, 0.5)])
