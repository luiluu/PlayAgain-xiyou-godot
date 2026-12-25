extends "res://tests/xiyou_tianqi_attack_line.gd"
## 合批 1225a（T912 × T902）：奈叶魔法领域 × 烙印「不合群」常驻专项。
## - 超线队友（>55%）升不到星煌 +10%（10882）、缺领域时穹极也补不到；
## - 他身上开战被动 5682 给的 +5%（10818）必须留着，不因奈叶开星煌、放穹极、切凤霞、倒下复活或换人而丢失或叠加；
## - 奈叶自己（即使超线）与未超线队友照常升降领域；撤掉过滤或撤掉「保留 +5%」均必红。

const OVER := 5501


func _run() -> void:
	XMessageBox.auto = true
	_star_qiongji_phoenix()
	_fallen_and_swap()
	_self_over_and_crossed()
	_rollback()
	XTianqiBrand.FILTER_TEAM = true
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(400)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _brand(a: XActor, v: int) -> void:
	XZhenqi.data(a)
	a.zhenqi["brand"] = v
	a.zhenqi["brand_realm"] = 4 if v > 5500 else 0
	a.zhenqi["brand_carved"] = 1


func _dom(m: XActor) -> Array:
	return m.state_ids.filter(func(x): return int(x) in [10818, 10882])


static func _six(m: XActor) -> Array:
	return range(2, 8).map(func(i): return m.param(i))


static func _ratio(p: Array, q: Array, k: float) -> bool:
	return range(6).all(func(i): return absf(q[i] - p[i] * k) <= maxf(2.0, p[i] * 0.004))


func _flush(lg: XBattleLogic) -> void:
	for i in 6:
		lg.troop_events()
		if XBattleCommonEvent.reserved(lg) <= 0:
			return


func _cast(lg: XBattleLogic, a: XActor, id: int) -> void:
	lg.act(a, XDB.rec("Skills", id), a)
	_flush(lg)


func _setup(over_nanoha := false) -> Dictionary:
	seed(20261225)
	var lineup := [108, 28, 48, 31, 9]
	var s := XTianqi.start_new_game(3, "lianyu", lineup)
	XTianqi.take_pending()
	XState._become_current(s)
	for id in lineup:
		if not s.party.has(id):
			XTianqi._joining = true
			s.add_actor(id)
			XTianqi._joining = false
	for idx in lineup.size():
		s.set_battle_slot(idx, lineup[idx])
	s.map_id = 4
	s.actor_max_level = 80
	s.random_master = "2026122500000001"
	var a: XActor = s.actor(108)
	var b: XActor = s.actor(28)
	var c: XActor = s.actor(48)
	for id in lineup:
		var m := s.actor(id)
		m.change_level_mv(60)
		m.recover_all()
	for id in [5682, 5689, 5691, 5694, 5699]:
		if not a.skill_ids.has(id):
			a.learn_skill(id)
	a.forget_skill(5685)
	a.refresh_passive()
	_brand(a, OVER if over_nanoha else 0)
	_brand(b, OVER)
	_brand(c, 0)
	_brand(s.actor(31), 0)
	_brand(s.actor(9), 0)
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create(XRandomStream.hex64(20261225)))
	a.mp = floorf(a.mmp * 0.4)  # T927 起魔法高于 50% 领域也是 +10%；这里量的是姿态本身，压到一半以下
	lg.start_turn()
	_flush(lg)
	return {"s": s, "lg": lg, "a": a, "b": b, "c": c, "h": s.actor(9)}


func _star_qiongji_phoenix() -> void:
	var o := _setup(false)
	var lg: XBattleLogic = o.lg
	var a: XActor = o.a
	var b: XActor = o.b
	var c: XActor = o.c
	_check("start.passive_all", _dom(a) == [10818] and _dom(b) == [10818] and _dom(c) == [10818]
		and XTianqiBrand.has_cost(b, "no_group", o.s) and not XTianqiBrand.has_cost(c, "no_group", o.s),
		[_dom(a), _dom(b), _dom(c)])
	var b_six0 := _six(b)
	var c_six0 := _six(c)
	# 开星煌：奈叶与未超线队友升 +10%（10882），超线队友留原被动 +5%（10818）、不升也不丢
	_cast(lg, a, 5694)
	_check("star.over_keeps_5", _dom(b) == [10818] and _six(b) == b_six0, [_dom(b), b_six0, _six(b)])
	_check("star.others_get_10", _dom(a) == [10882] and _dom(c) == [10882] and _ratio(c_six0, _six(c), 1.1 / 1.05),
		[_dom(a), _dom(c), c_six0, _six(c)])
	# 星煌期间放穹极：未超线缺领域会补回 10882，超线队友原 +5% 不被移没也不升 +10%
	c.remove_state(10882)
	_cast(lg, a, 5691)
	_check("qiongji_star.over_keeps_5", _dom(b) == [10818] and _six(b) == b_six0, [_dom(b), _six(b)])
	_check("qiongji_star.ok_restored", _dom(c) == [10882], _dom(c))
	# 切凤霞（星煌结束）：超线队友仍只留一份 +5%，其余退回 +5%
	_cast(lg, a, 5689)
	_check("phoenix.all_5", _dom(a) == [10818] and _dom(b) == [10818] and _dom(c) == [10818] and _six(b) == b_six0,
		[_dom(a), _dom(b), _dom(c)])
	# 凤霞下再放穹极：超线队友原 +5% 不被移没
	lg.turn += 7
	_cast(lg, a, 5691)
	_check("qiongji_phoenix.over_keeps_5", _dom(b) == [10818], _dom(b))
	# 超线队友若本来就没有领域，放穹极或星煌都补不到；未超线照补
	b.remove_state(10818)
	c.remove_state(10818)
	lg.turn += 7
	_cast(lg, a, 5691)
	_check("qiongji_missing.over_blocked", _dom(b).is_empty() and _dom(c) == [10818], [_dom(b), _dom(c)])
	_cast(lg, a, 5694)
	_check("star_missing.over_blocked", _dom(b).is_empty() and _dom(c) == [10882], [_dom(b), _dom(c)])
	lg.end_battle(0)
	_check("end.clean", _dom(a).is_empty() and _dom(b).is_empty() and _dom(c).is_empty(), [_dom(a), _dom(b), _dom(c)])


func _fallen_and_swap() -> void:
	var old_cap := XTianqi.HELPER_RULES
	XTianqi.HELPER_RULES = true
	var o := _setup(false)
	var lg: XBattleLogic = o.lg
	var a: XActor = o.a
	var b: XActor = o.b
	var c: XActor = o.c
	var h: XActor = o.h
	# 倒下→开星煌→复活→倒下→切凤霞→复活：超线队友始终只有一份 +5%
	b.hp = 0.0
	b.add_state(1)
	_cast(lg, a, 5694)
	b.remove_state(1)
	b.hp = b.mhp
	_check("fallen.star_revive_keeps_5", _dom(b) == [10818] and _dom(c) == [10882], [_dom(b), _dom(c)])
	b.hp = 0.0
	b.add_state(1)
	_cast(lg, a, 5689)
	b.remove_state(1)
	b.hp = b.mhp
	_check("fallen.phoenix_revive_keeps_5", _dom(b) == [10818] and _dom(c) == [10818], [_dom(b), _dom(c)])
	# 星煌开着换下超线队友再换回、换下奈叶再换回：超线队友始终只有一份 +5%
	_cast(lg, a, 5694)
	lg.tianqi_swap(b)
	lg.tianqi_swap(h)
	_check("swap.over_back_keeps_5", lg.actors.has(b) and _dom(b) == [10818] and _dom(c) == [10882], [_dom(b), _dom(c)])
	lg.tianqi_swap(a)
	lg.tianqi_swap(h)
	_check("swap.nanoha_back_keeps_5", lg.actors.has(a) and _dom(a) == [10882] and _dom(b) == [10818] and _dom(c) == [10882],
		[_dom(a), _dom(b), _dom(c)])
	lg.end_battle(0)
	XTianqi.HELPER_RULES = old_cap


func _self_over_and_crossed() -> void:
	# 奈叶自己超线：自己放星煌照受 +10%，未超线队友照受 +10%，超线队友仍留 +5%
	var o := _setup(true)
	var lg: XBattleLogic = o.lg
	var a: XActor = o.a
	var b: XActor = o.b
	var c: XActor = o.c
	_cast(lg, a, 5694)
	_check("self_over.star", _dom(a) == [10882] and _dom(c) == [10882] and _dom(b) == [10818], [_dom(a), _dom(b), _dom(c)])
	# 原本未超线已升到 10882 的队友，中途超线后奈叶结束星煌：10882 必须撤掉并退回 10818
	_brand(c, OVER)
	_cast(lg, a, 5689)
	_check("crossed_mid.downgrades_to_5", _dom(c) == [10818] and _dom(b) == [10818], [_dom(b), _dom(c)])
	lg.end_battle(0)


func _rollback() -> void:
	XTianqiBrand.FILTER_TEAM = false
	var o := _setup(false)
	_cast(o.lg, o.a, 5694)
	_check("rollback.off_upgrades_over", _dom(o.b) == [10882], _dom(o.b))
	XTianqiBrand.FILTER_TEAM = true
	o.lg.end_battle(0)
