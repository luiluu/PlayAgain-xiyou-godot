extends Node
## 【cc·T941·未经审查】启封装备「写了没生效」接线专项：每件都比 TUNE_T941 关、开两边，关着必须是没生效的样子（撤掉会红）；西游档不变。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
var passed := 0
var total := 0


func _check(n: String, ok: bool, got = "") -> void:
	total += 1
	passed += 1 if ok else 0
	if not ok:
		print("✗ ", n, " ", str(got).left(600))


func _ready() -> void:
	_run.call_deferred()


func _tune(on: bool) -> void:
	XTianqiBase.TUNE_T941 = on
	XTianqiSkills.reload_table()
	XActor.skills_touch()


func _wear(a: XActor, k: String) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	if k != "":
		var it := XGear.template(k.get_slice(":", 0), int(k.get_slice(":", 1)))
		it["instanceId"] = "wire_" + k
		a.equips[0] = it
	a.param_mark_dirty()
	a.refresh_passive()


## [关, 开] 两边各取一次
func _both(a: XActor, k: String, f: Callable) -> Array:
	var out := []
	for on in [false, true]:
		_tune(on)
		_wear(a, k)
		out.append(f.call())
	return out


func _near(x: float, y: float) -> bool:
	return absf(x - y) < 0.0001


func _logic(s: XState, seed_s := "0000000000000941") -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create(seed_s))
	return lg


func _run() -> void:
	var kit := Kit.new("tianqi_gear_wire")
	var s := Kit.new_game()
	s.map_id = 4
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	a.change_level(50)
	_stats(a)
	_notes(a)
	_states(a)
	_dots(a)
	_casts(s, a)
	_counter(s, a)
	_both_sides(s, a)
	_cards()
	_west(kit)
	_tune(true)
	kit.teardown()
	print("TEST_RESULT=", JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _stats(a: XActor) -> void:
	_tune(true)
	_wear(a, "")
	var base := [a.sparam(6), a.sparam(7), a.xparam(7), a.xparam(8)]
	for id in [133, 134, 135, 7989, 3823, 4514]:
		for i in [6, 7]:
			var v := _both(a, "armor:%d" % id, func(): return a.sparam(i))
			_check("承伤 A%d %d" % [id, i], _near(v[0], base[i - 6]) and _near(v[1], base[i - 6] * 0.9), [v, base])
	for i in [7, 8]:
		var v := _both(a, "armor:3816", func(): return a.xparam(i))
		_check("机钺回复 %d" % i, _near(v[0], base[i - 5]) and _near(v[1], base[i - 5] + 0.05), [v, base])
	var im := _both(a, "armor:4088", func(): return a.traits_set(XBattler.TRAIT_STATE_RESIST).has(10))
	_check("阎罗兜帽免疫睡眠", im == [false, true], im)


func _notes(a: XActor) -> void:
	# 键, 终伤, 爆伤（总账封顶前的读数）
	for r in [["armor:3670", 0.08, 0.0], ["armor:3681", 0.0, 0.3], ["armor:3778", 0.4, 0.4], ["armor:3785", 0.8, 0.8], ["armor:4369", 0.07, 0.07], ["armor:4389", 0.2, 0.4], ["weapon:1539", 0.3, 0.3]]:
		var v := _both(a, r[0], func(): return [a.passive_cache().globalHarmRi, a.passive_cache().critHarmRi])
		_check("多空格 " + r[0], _near(v[1][0] - v[0][0], r[1]) and _near(v[1][1] - v[0][1], r[2]), v)
	for id in [3722, 3741, 4253]:
		var v := _both(a, "armor:%d" % id, func(): return a.passive_cache().certainHit.bySkill.keys())
		_check("墨锐必中 A%d" % id, v[0] == [971] and v[1].size() == 3 and [2639, 939, 971].all(func(x): return v[1].has(x)), v)
	for r in [["weapon:1620", 7], ["weapon:1622", 7], ["weapon:1690", 7], ["weapon:1691", 3], ["armor:2564", 2]]:
		var v := _both(a, r[0], func(): return a.passive_cache().certainHit.bySkill.size())
		_check("重名必中 " + r[0], v == [1, r[1]], v)
	_tune(true)
	for r in [["armor:4027", "套装(3)"], ["armor:4045", "套装(3)"], ["armor:4336", "邪光领域"], ["armor:3560", "交替"], ["armor:3600", "下限"], ["weapon:1760", "*125"]]:
		var g := XGear.template(r[0].get_slice(":", 0), int(r[0].get_slice(":", 1)))
		_check("去说明 " + r[0], str(XTianqiSkills.gear_view(g).note).length() > 50 and not str(XTianqiSkills.gear_view(g).note).contains(r[1]), XTianqiSkills.gear_view(g).note)
	# 停产专武：蓝字特效行逐条对死（圣*银河钉锤只剩月痕一条，去掉后没有特效行；等级、暴击这些白字行还在）
	for r in [["weapon:1527", ["特效：净世（神霄净世诀多一段）"]], ["weapon:1544", ["特效：净世（神霄净世诀多一段）"]], ["weapon:1692", []], ["weapon:2021", ["特效：魔道之弓（所有伤害替换为寒冰）", "特效：学了元素转换的书，所有攻击和技能伤害以书上的属性为准"]]]:
		var n := str(XTianqiSkills.gear_view(XGear.template(r[0].get_slice(":", 0), int(r[0].get_slice(":", 1)))).note)
		var lines := []
		for m in RegEx.create_from_string("<pos=APs text=\\\\c\\[1\\](.*?) size=").search_all(n):
			lines.append(m.get_string(1))
		_check("停产专武去说明 " + r[0], lines == r[1] and n.contains("等级需求:"), [lines, n])


func _states(a: XActor) -> void:
	_wear(a, "")
	# 状态号, 能力值, 换算百分比
	for r in [[24, 6, -5], [529, 6, -11], [705, 2, 5], [758, 2, 16], [758, 6, 16], [761, 3, -13], [766, 2, -13], [768, 5, -13], [769, 3, -27], [776, 5, -27], [776, 6, -35], [789, 3, 27], [814, 2, 19],  # T946 统一尺子
		[67, 6, -5], [760, 4, 27], [767, 2, 11], [767, 4, 11], [767, 6, 24], [790, 2, 27], [790, 4, 27]]:
		var got := []
		for on in [false, true]:
			_tune(on)
			XBattler._state_param_cache.clear()
			a.param_mark_dirty()
			got.append(XPower.state_params(XDB.rec("States", r[0]))[r[1]])
		var raw: int = got[1]
		_check("等号空格 状态%d" % r[0], got[0] == 0 and raw != 0 and XTianqiBase.shuxing_value(r[0], r[1], raw, 1000.0) == r[2] * 10.0, [got, XTianqiBase.shuxing_value(r[0], r[1], raw, 1000.0)])


## 毒伤：丧尸（物攻＋幸运各 10%，幸运不再乘 T870 的折算倍数）、千骨（最大生命 1%）、引星（自己物攻＋魔攻各 10%）；关着整条没有
func _dots(a: XActor) -> void:
	for r in [[933, func(): return (float(a.param(2)) + float(a.param(7))) * 0.1], [828, func(): return a.mhp * 0.01], [829, func(): return (float(a.param(2)) + float(a.param(4))) * 0.1]]:
		_tune(false)
		_check("毒伤关着没有 状态%d" % r[0], not XDB.rec("States", r[0]).has("dot"))
		_tune(true)
		_wear(a, "")
		var st := XDB.rec("States", r[0])
		var got := XTianqiSkills.dot_value(a, a, st.get("dot", {}))
		_check("毒伤 状态%d" % r[0], absf(got - r[1].call() * XTianqiSkills.level_scale(a)) < 0.01 and got > 0.0, [got, r[1].call()])


func _casts(s: XState, a: XActor) -> void:
	# 离火：炎帝放完（扣一半魔法后）回最大魔法 20%
	var mp := _both(a, "armor:3572", func():
		var lg := _logic(s)
		a.recover_all()
		a.cooldowns.clear()
		lg.act(a, XDB.rec("Skills", 1212), lg.alive(lg.enemies)[0])
		var left := float(a.mp) / a.mmp
		lg.end_battle(1)
		return left)
	_check("离火 炎帝回魔", absf(mp[0] - 0.5) < 0.01 and absf(mp[1] - 0.7) < 0.01, mp)
	# 鸣贝：只有全体那一次（1123）5% → 10%，单体那一次不动
	for r in [[1123, 0.05, 0.1], [1118, 0.3, 0.3]]:
		var h := _both(a, "armor:3668", func(): return -XTianqiSkills.formula(a, a, XDB.rec("Skills", r[0])) / a.mhp)
		_check("鸣贝 %d" % r[0], _near(h[0], r[1]) and _near(h[1], r[2]), h)
	_tune(true)
	_wear(a, "")
	_check("没带鸣贝照旧 5%", _near(-XTianqiSkills.formula(a, a, XDB.rec("Skills", 1123)) / a.mhp, 0.05))


func _counter(s: XState, a: XActor) -> void:
	var count := func(k: String, on: bool, sid: int) -> Array:
		_tune(on)
		_wear(a, k)
		var lg := _logic(s)
		var e = lg.alive(lg.enemies)[0]
		var n := 0
		var worst := 0
		var ids := {}
		for i in 300:
			for b in lg.actors:
				b.recover_all()
			e.hp = e.mhp
			var c := 0
			for r in lg.act(e, XDB.rec("Skills", sid), a):
				if r is Dictionary and r.get("type") == "counter" and is_same(r.get("user"), a):
					c += 1
				if r is Dictionary and r.get("counter", false):
					ids[int(r.skill.id)] = true
			n += 1 if c > 0 else 0
			worst = maxi(worst, c)
		lg.end_battle(1)
		return [n, worst, ids.keys()]
	var none: Array = count.call("", true, 1)
	var off: Array = count.call("armor:3673", false, 1)
	var on_: Array = count.call("armor:3673", true, 1)
	_check("含责 关着不反击", off[0] == none[0], [off, none])
	_check("含责 约 20%、用怒击、一次行动最多一次", on_[0] - none[0] in range(35, 86) and on_[1] == 1 and on_[2].has(81), [on_, none])


## 真打：一件装备给敌人和给自己的两个状态都要挂上、都要起作用（小A 复核 P2-1：红莲魔枪、千骨引星原来只修了一半）
func _both_sides(s: XState, a: XActor) -> void:
	# 装备, 给自己的状态, [能力值, 涨的整数百分比], 给敌人的状态（0＝没有）
	for r in [["weapon:1852", 790, [[2, 27], [4, 27]], 789], ["weapon:1828", 760, [[4, 27]], 0], ["weapon:1840", 767, [[2, 11], [4, 11], [6, 24]], 0]]:
		var got := []
		for on in [false, true]:
			_tune(on)
			XBattler._state_param_cache.clear()
			_wear(a, r[0])
			for x in a.state_ids.duplicate():
				a.remove_state(x)
			a.recover_all()
			var lg := _logic(s)
			var t = lg.alive(lg.enemies)[0]
			var foe := [t.param(2), t.param(3)]
			for i in 30:
				if a.state_ids.has(r[1]):
					break
				t.hp = t.mhp
				a.recover_all()
				lg.act(a, a.attack_skill(), t)
			var had: bool = a.state_ids.has(r[1])
			var with: Array = r[2].map(func(p): return a.param(p[0]))
			a.remove_state(r[1])  # 同一刻带着和摘掉比：场上别的状态也会动能力值
			got.append([had, range(r[2].size()).map(func(i): return roundi((with[i] / a.param(r[2][i][0]) - 1.0) * 100.0)), r[3] == 0 or (t.state_ids.has(r[3]) and t.param(2) < foe[0] and (t.param(3) > foe[1]) == on)])
			lg.end_battle(1)
			for x in a.state_ids.duplicate():
				a.remove_state(x)
		_check("两边都挂 " + r[0], got[0][0] and got[0][1].all(func(v): return v == 0) and got[1][0] and got[1][1] == r[2].map(func(p): return p[1]) and got[1][2], got)
	# 千骨引星：敌人每回合掉血，自己中了引星也掉血
	var ticks := []
	for on in [false, true]:
		_tune(on)
		_wear(a, "armor:4331")
		var lg := _logic(s)
		var t = lg.alive(lg.enemies)[0]
		var n := [0, 0]
		for i in 30:
			t.hp = t.mhp
			a.recover_all()
			lg.act(a, a.attack_skill(), t)
			for x in lg.end_turn():
				if x is Dictionary and x.get("type") == "regen" and float(x.get("hp", 0.0)) > 0.0:
					n[0] += 1 if is_same(x.get("target"), t) else 0
					n[1] += 1 if is_same(x.get("target"), a) else 0
		lg.end_battle(1)
		for x in a.state_ids.duplicate():
			a.remove_state(x)
		ticks.append(n)
	_check("千骨、引星两边都跳", ticks[0] == [0, 0] and ticks[1][0] > 0 and ticks[1][1] > 0, ticks)
	# 缚法之书自带的束缚之术：敏捷 −5%（T946 不到 5% 的抬到 5%）
	var agi := []
	for on in [false, true]:
		_tune(on)
		XBattler._state_param_cache.clear()
		_wear(a, "weapon:958")
		var lg := _logic(s)
		var t = lg.alive(lg.enemies)[0]
		var was := float(t.param_unclamped(6))  # 守层者敏捷超过上限 1000，读封顶前的数
		t.add_state(67)
		agi.append([a.skill_ids.has(670) or a.skills().any(func(k): return int(k.id if k is Dictionary else k) == 670), t.state_ids.has(67), roundi((float(t.param_unclamped(6)) / was - 1.0) * 100.0)])
		lg.end_battle(1)
	_check("停滞 敏捷", agi == [[true, true, 0], [true, true, -5]], agi)


## 装备卡：丧尸的毒伤只出一行、跟实战同一个数；邪光猪不再有空的开场行；引星、千骨照新说明
func _cards() -> void:
	_tune(true)
	var card := func(k: String) -> Array:
		return XTianqiGearCard.build(XGear.template(k.get_slice(":", 0), int(k.get_slice(":", 1)))).rows.map(func(q): return "%s %s" % [q.head, q.text])
	var c: Array = card.call("weapon:1760")
	_check("丧尸毒牙 毒伤一行", c.filter(func(x): return x.contains("丧尸")).size() == 1 and not c.any(func(x): return x.contains("丧尸毒液")), c)
	c = card.call("armor:4336")
	_check("邪光猪 没有邪光领域", not c.any(func(x): return x.contains("邪光")), c)
	c = card.call("armor:4331")
	_check("千骨引星 旧公式不上卡", not c.any(func(x): return x.contains("1,025") or x.contains("1025") or x.contains("66")), c)


func _west(kit) -> void:
	var s := XState.new_game(3, 8, [9])
	XState.current = s
	XTextFix.sync_mode()
	for k in ["armor:133", "armor:3816", "armor:3681", "armor:3741", "armor:3673", "armor:4088", "weapon:1539"]:
		var got := []
		var it := XGear.template(k.get_slice(":", 0), int(k.get_slice(":", 1)))
		for on in [false, true]:
			_tune(on)
			got.append(XTianqiSkills.gear_view(it))
		_check("西游档不变 " + k, is_same(got[0], it) and is_same(got[1], it))
	for id in [24, 769, 776]:
		_check("西游档状态不变 %d" % id, XPower.state_params(XDB.rec("States", id)) == [0, 0, 0, 0, 0, 0, 0, 0])
	# 同种子对照：每轮重开新局（同一份存档接着打，上一场留下的 0 血和死亡状态会带进下一场，关、关两遍也不一样）
	for k in ["weapon:1539", "weapon:1852", "armor:3741", "armor:3673", "armor:3816"]:
		var runs := []
		for on in [false, false, true]:
			runs.append(_west_fight(on, k))
		_check("西游档对照本身没有随机 " + k, runs[0] == runs[1] and runs[0].size() > 20, runs[0].size())
		_check("西游档同种子对照 " + k, runs[0] == runs[2], [runs[0].size(), runs[2].size()])


func _west_fight(on: bool, k: String) -> Array:
	var s := XState.new_game(3, 8, [9])
	XState.current = s
	XTextFix.sync_mode()
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	_tune(on)
	_wear(a, k)
	var lg := _logic(s)
	var log := [range(8).map(func(i): return a.param(i)), a.passive_cache().certainHit.bySkill.duplicate()]
	for i in 20:
		a.recover_all()
		var t = lg.alive(lg.enemies)[0]
		t.hp = t.mhp
		for x in [[a, t], [t, a]]:
			for r in lg.act(x[0], x[0].attack_skill(), x[1]):
				if r is Dictionary:
					log.append([r.get("type"), r.get("hp", 0), r.get("critical", false)])
			log.append([x[1].hp, x[1].state_ids.duplicate()])
	lg.end_battle(1)
	return log
