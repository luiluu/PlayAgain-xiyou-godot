extends "res://tests/tianqi_qiling.gd"
## 法宝浸染器灵·出手 4 条专项（T600 J3b；设计稿 天启篇_法宝浸染_v0.5 5.2 第 1～4 条）。场景搭法沿用 tianqi_qiling.gd。
## 块名：sj 随击 sh 碎痕 ys 溢噬 cg 残光 off 零改动；验收六种场景：快多段、群攻、多目标、复活、全灭、一命。

const W := preload("res://modes/xiyou/core/tianqi_qiling_words.gd")
const O := preload("res://modes/xiyou/core/tianqi_orb_sets.gd")


func _run() -> void:
	XMessageBox.auto = true
	XTestMode.unlock_override = "user://test_tianqi_qiling_words_no_unlock"
	seed(20261210)
	_check("registered", Q.LISTENERS.has(W.on_event), Q.LISTENERS)
	Q.LISTENERS = [W.on_event]
	J.ENABLED = true
	_suiji_single()
	_suiji_multi()
	_suiji_not()
	_suihen_multi()
	_suihen_reset()
	_yishi_kill()
	_yishi_not()
	_yishi_orb()
	_canguang()
	_canguang_cancel()
	_canguang_wipe()
	_deployed()
	_off_words()
	J.ENABLED = false
	XTestMode.unlock_override = ""
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", x.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 普通敌群＋第一个人身上放指定词条，别人的本命清空
func _with(keys: Array, tier := 4) -> XBattleLogic:
	var lg := _mob()
	for a in lg.actors:
		_set_slots(lg.state, a.actor_id, tier, [])
	_set_slots(lg.state, lg.actors[0].actor_id, tier, keys.map(func(k): return _e(k)))
	Q._store(lg).units.clear()
	lg.start_turn()
	lg.take_turn_start_logs()
	return lg


## 没有序列的小伤害必中招
func _plain(scope := 1, repeats := 1, formula := "10") -> Dictionary:
	var c: Dictionary = _seq_skill().duplicate(true)
	c.erase("yepSeq")
	c.scope = scope
	c.repeats = repeats
	c.damage.formula = formula
	return c


func _strikes(logs: Array, key := "") -> Array:
	return logs.filter(func(l): return l is Dictionary and l.has("qiling") and (key == "" or l.qiling.key == key))


func _own(logs: Array) -> int:
	return logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and not l.has("qiling") and l.user is XActor).size()


## 让这人轮到一次自然回合的行动
func _act(lg: XBattleLogic, a, sk: Dictionary, t) -> Array:
	while lg.current_order.has(a):
		lg.current_order.erase(a)
	return lg.act(a, sk, t)


func _next(lg: XBattleLogic) -> Array:
	var out := lg.end_turn()
	lg.start_turn()
	out.append_array(lg.take_turn_start_logs())
	return out


func _dead(lg: XBattleLogic, b) -> void:
	b.runtime_result = XResourceContext.empty_result()
	b.hp = 0.0
	b.refresh_resources()
	lg._die(b)


func _suiji_single() -> void:
	var lg := _with(["suiji"])
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var want := Q.settle(lg, a, e, Q.raw_attack(a, J.base_amp("suiji", 4)), {"key": "suiji"}, Q.element_of(lg, e, Q.weapon_elements(a)), Q.item())
	var logs := _act(lg, a, _plain(1, 3), e)
	var s := _strikes(logs)
	_check("sj_多段只一下", _own(logs) >= 3 and s.size() == 1 and is_same(s[0].target, e) and s[0].qiling.key == "suiji" and _near(float(s[0].hp), want), [_own(logs), s.size(), want, s[0].hp if s else null])
	logs = lg.act(a, _plain(), e)
	_check("sj_再动没有", _own(logs) >= 1 and _strikes(logs).is_empty())
	_next(lg)
	lg.current_order.erase(a)
	lg.current_order.append(a)  # 还排着＝插在前面的再动
	Q._unit(lg, a).due = 1
	logs = lg.act(a, _plain(), e)
	_check("sj_插队再动没有", _strikes(logs).is_empty())
	logs = _act(lg, a, _plain(), e)
	_check("sj_下回合又有", _strikes(logs).size() == 1)
	_next(lg)
	_act(lg, a, XDB.rec("Skills", 2), a)
	logs = lg.act(a, _plain(), e)
	_check("sj_第一次没打人不补", _strikes(logs).is_empty())
	lg.end_battle(0)
	for t in [1, 2, 3, 4]:
		_check("sj_幅度%d" % t, J.amp({"key": "suiji", "tone": "dan"}, t) == [95, 140, 155, 180][t - 1] \
			and J.amp({"key": "suihen", "tone": "dan"}, t) == [220, 310, 350, 410][t - 1] \
			and J.amp({"key": "yishi", "tone": "dan"}, t) == [25, 35, 45, 55][t - 1] and J.amp({"key": "canguang", "tone": "dan"}, t) == [75, 110, 150, 195][t - 1] \
			and int(J.affix("canguang").turns[t - 1]) == [2, 2, 3, 3][t - 1])


func _suiji_multi() -> void:
	# 群攻：第一个目标被这一招打死，随击找下一个活的
	var lg := _with(["suiji"])
	var a: XActor = lg.actors[0]
	lg.enemies[0].hp = 1.0
	var logs := _act(lg, a, _plain(2, 1, "1000"), lg.enemies[0])
	var s := _strikes(logs)
	_check("sj_群攻第一个活的", lg.enemies[0].is_dead() and s.size() == 1 and is_same(s[0].target, lg.enemies[1]), [s.size(), lg.enemies[0].hp])
	_next(lg)
	var e: XEnemy = lg.enemies[1]
	e.hp = e.mhp
	logs = _act(lg, a, _plain(2), e)
	_check("sj_群攻只一下", _strikes(logs).size() == 1)
	# 单体打死：没有活目标，不出
	lg = _with(["suiji"])
	a = lg.actors[0]
	lg.enemies[0].hp = 1.0
	logs = _act(lg, a, _plain(1, 1, "1000"), lg.enemies[0])
	_check("sj_打死了不出", lg.enemies[0].is_dead() and not lg.is_over() and _strikes(logs).is_empty())
	lg.end_battle(0)


## 反击、派生、再释放、器灵自己的出手都不触发，不递归
func _suiji_not() -> void:
	var lg := _with(["suiji", "suihen"])
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	Q.act_begin(lg, a, _plain())
	Q._store(lg).frames[-1].natural = true
	Q.main_end(lg)
	lg.apply(a, _plain(), e)  # 主动那一招之后：派生、再释放、追加
	var out := Q.act_end(lg, a, _plain())
	_check("sj_派生不算", _strikes(out).is_empty() and W.marks_on(lg, a, e) == 0)
	# 敌人的行动里我方反击
	Q.act_begin(lg, e, _plain())
	lg._counter_attack(e, a)
	out = Q.act_end(lg, e, _plain())
	_check("sj_反击不算", _strikes(out).is_empty() and W.marks_on(lg, a, e) == 0)
	# 主动行动帧里的反击、扩散（不是正在打的目标）：T773 直接命中标记挡掉
	Q.act_begin(lg, a, a.attack_skill())
	XTianqiBreaker.act_begin(lg, a, a.attack_skill())
	Q._store(lg).frames[-1].natural = true
	lg._counter_attack(e, a)
	lg.apply(a, a.attack_skill(), e)
	XTianqiBreaker.act_end(lg)
	out = Q.act_end(lg, a, a.attack_skill())
	_check("sj_行动里反击扩散不算", _strikes(out).is_empty() and W.marks_on(lg, a, e) == 0)
	# 随击自己不再留痕、不连锁
	for i in 4:
		Q._store(lg).get("bag").clear()
	W._st(lg).marks[a] = {e: {"n": 3, "life": e.life_no}}
	var logs := _act(lg, a, _plain(), e)
	var keys := _strikes(logs).map(func(x): return x.qiling.key)
	_check("sj_碎痕一起不连锁", keys == ["suiji", "suihen"] and W.marks_on(lg, a, e) == 0, keys)
	lg.end_battle(0)


func _suihen_multi() -> void:
	var lg := _with(["suihen"])
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var e1: XEnemy = lg.enemies[1]
	_act(lg, a, _plain(1, 5), e)
	_check("sh_多段一道", W.marks_on(lg, a, e) == 1 and W.marks_on(lg, a, e1) == 0, W.marks_on(lg, a, e))
	lg.act(a, _plain(), e)  # 再动也是主动行动
	_check("sh_再动也留", W.marks_on(lg, a, e) == 2)
	lg.act(a, _plain(), e1)
	_check("sh_换目标不清", W.marks_on(lg, a, e) == 2 and W.marks_on(lg, a, e1) == 1)
	lg.act(a, _plain(2), e)
	_check("sh_群攻每个一道", W.marks_on(lg, a, e) == 3 and W.marks_on(lg, a, e1) == 2)
	var want := Q.settle(lg, a, e, Q.raw_attack(a, J.base_amp("suihen", 4)), {"key": "suihen"}, Q.element_of(lg, e, Q.weapon_elements(a)), Q.item())
	var logs := lg.act(a, _plain(), e)
	var s := _strikes(logs)
	_check("sh_满四震碎", s.size() == 1 and s[0].qiling.key == "suihen" and is_same(s[0].target, e) and W.marks_on(lg, a, e) == 0 and _near(float(s[0].hp), want), [s.size(), want])
	# 同一自然回合第二个满痕的：留着，等下个自然回合
	lg.act(a, _plain(), e1)
	logs = lg.act(a, _plain(), e1)
	_check("sh_一回合一次", W.marks_on(lg, a, e1) == 4 and _strikes(logs).is_empty(), W.marks_on(lg, a, e1))
	logs = lg.act(a, _plain(), e1)
	_check("sh_封顶四道", W.marks_on(lg, a, e1) == 4 and _strikes(logs).is_empty())
	_next(lg)
	logs = _act(lg, a, _plain(), e1)
	_check("sh_下回合震碎", _strikes(logs).size() == 1 and W.marks_on(lg, a, e1) == 0)
	# 两个同时满：只震第一个
	_next(lg)
	W._st(lg).marks[a] = {e: {"n": 3, "life": e.life_no}, e1: {"n": 3, "life": e1.life_no}}
	logs = _act(lg, a, _plain(2), e)
	s = _strikes(logs)
	_check("sh_群攻只震一个", s.size() == 1 and W.marks_on(lg, a, e) + W.marks_on(lg, a, e1) == 4, s.size())
	lg.end_battle(0)


func _suihen_reset() -> void:
	var lg := _with(["suihen"])
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	_act(lg, a, _plain(), e)
	lg.act(a, _plain(), e)
	var two := W.marks_on(lg, a, e)
	_dead(lg, e)
	_check("sh_倒下清", two == 2 and not W._st(lg).marks[a].has(e))
	lg._state_remove(e, 1)
	e.hp = e.mhp
	_check("sh_复活从零攒", e.is_alive() and W.marks_on(lg, a, e) == 0)
	lg.act(a, _plain(), e)
	_check("sh_复活后一道", W.marks_on(lg, a, e) == 1)
	e.immortal = true
	e.hp = 0.0
	e.hp = e.mhp  # 暂缓阵亡里打到 0 又救回
	e.immortal = false
	_check("sh_零血救回清", e.is_alive() and W.marks_on(lg, a, e) == 0)
	lg.act(a, _plain(), e)
	# 打死满痕的：不震、不占次数
	W._st(lg).marks[a][e].n = 3
	e.hp = 1.0
	var logs := lg.act(a, _plain(1, 1, "1000"), e)
	_check("sh_打死了不震", e.is_dead() and _strikes(logs).is_empty() and Q.left(lg, a, "suihen@%d" % Q.natural_no(lg, a), 1) == 1)
	# 持有者倒下再起：痕还在
	lg.act(a, _plain(), lg.enemies[1])
	_dead(lg, a)
	lg._state_remove(a, 1)
	a.hp = a.mhp
	_check("sh_持有者复活照攒", W.marks_on(lg, a, lg.enemies[1]) == 1)
	var s: XState = lg.state
	lg.end_battle(0)
	_check("sh_战斗结束清", not lg.has_meta(Q.META) and W.marks_on(lg, a, lg.enemies[1]) == 0)
	var l2 := XBattleLogic.new()
	l2.setup(2, s)
	_check("sh_再战从零", W._st(l2).marks.is_empty() and W._st(l2).ghosts.is_empty() and W._st(l2).kills.is_empty())
	l2.end_battle(1)


func _yishi_kill() -> void:
	var lg := _with(["yishi"])
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	e.hp = 10.0
	var logs := _act(lg, a, _plain(1, 1, "2010"), e)
	var s := _strikes(logs)
	var main: Array = logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and not l.has("qiling") and is_same(l.target, e))
	var over := float(main[0].hp) - 10.0
	var want := 0.0
	if not s.is_empty():
		var t: XEnemy = s[0].target
		want = minf(floorf(Q.base_value(a, t, floorf(over * 0.55), Q.element_of(lg, t, Q.weapon_elements(a)).rate, true)), Q.hit_cap(a, t, Q.main_attack(a), "yishi"))
	_check("ys_打倒出手", e.is_dead() and s.size() == 1 and s[0].qiling.key == "yishi" and not is_same(s[0].target, e) and float(s[0].hp) > 0.0 and _near(float(s[0].hp), want), [s.size(), over, want, s[0].hp if s else null])
	# 同一自然回合第二个：不再出
	lg.end_battle(0)
	# 序列招：暂缓阵亡，收尾才倒
	lg = _with(["yishi"])
	a = lg.actors[0]
	e = lg.enemies[0]
	e.hp = 1.0
	var sq := _seq_skill()
	sq.damage.formula = "3000"
	logs = _act(lg, a, sq, e)
	_check("ys_序列招", e.is_dead() and _strikes(logs, "yishi").size() == 1, _strikes(logs).size())
	# 每自然回合一次：打倒的救活再打倒
	lg._state_remove(e, 1)
	e.hp = 1.0
	logs = lg.act(a, _plain(1, 1, "3000"), e)
	_check("ys_一回合一次", e.is_dead() and _strikes(logs).is_empty())
	lg._state_remove(e, 1)
	e.hp = 1.0
	_next(lg)
	e.hp = 1.0
	# 快多段：溢出取致命那一段，后面打在 0 血上的段不算
	logs = _act(lg, a, _plain(1, 4, "3000"), e)
	_check("ys_下回合又有", e.is_dead() and _strikes(logs, "yishi").size() == 1, _strikes(logs).size())
	lg.end_battle(0)
	# 连锁：器灵打倒的不再溢噬
	lg = _with(["suiji", "yishi"])
	a = lg.actors[0]
	var e1: XEnemy = lg.enemies[1]
	lg.enemies[0].hp = 1.0
	for x in lg.enemies.slice(1):
		x.hp = 2.0
	lg.enemies.resize(2)
	logs = _act(lg, a, _plain(1, 1, "100000"), lg.enemies[0])
	s = _strikes(logs)
	_check("ys_不连锁", lg.enemies[0].is_dead() and e1.is_dead() and s.size() == 1 and int(Q.report(lg)[a.actor_id].kills) == 1, s.size())
	lg.end_battle(0)
	# 反击打倒也算持有者的真实击杀（随敌人那次行动收尾）
	lg = _with(["yishi"])
	a = lg.actors[0]
	e = lg.enemies[0]
	e.hp = 1.0
	Q.act_begin(lg, e, _plain())
	lg._counter_attack(e, a)
	var out := Q.act_end(lg, e, _plain())
	_check("ys_反击打倒", e.is_dead() and _strikes(out, "yishi").size() == 1, _strikes(out).size())
	lg.end_battle(0)


func _yishi_not() -> void:
	# 阶段锁
	var s := _state()
	var ld := _fight(s)
	for x in ld.actors:
		_set_slots(s, x.actor_id, 4, [_e("yishi")])
	Q._store(ld).units.clear()
	var d := XTianqiQiyinDragonRun.dragon(ld)
	d.hp = float(XTianqiQiyinDragonRun.fight(ld).floors[0]) + 3.0
	Q.act_begin(ld, ld.actors[0], _plain(1, 1, "100000000"))
	ld.apply(ld.actors[0], _plain(1, 1, "100000000"), d)
	_check("ys_阶段锁不算", _strikes(Q.act_end(ld, ld.actors[0], _plain())).is_empty() and W._st(ld).kills.is_empty() and d.is_alive())
	ld.end_battle(0)
	# 免死／假死亡：打到 0 没倒、救回来；护盾吸住
	var lg := _with(["yishi"])
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	e.hp = 1.0
	e.immortal = true
	var logs := _act(lg, a, _plain(1, 1, "3000"), e)
	_check("ys_暂缓阵亡先不算", e.hp == 0.0 and not e.is_dead() and _strikes(logs).is_empty() and W._st(lg).kills.size() == 1)
	e.hp = e.mhp
	e.immortal = false
	logs = lg.act(a, _plain(), e)
	_check("ys_救回来作废", e.is_alive() and _strikes(logs).is_empty() and W._st(lg).kills.is_empty())
	e.hp = 10.0
	e.shield = 1e9
	logs = lg.act(a, _plain(1, 1, "3000"), e)
	_check("ys_护盾不算", e.is_alive() and _strikes(logs).is_empty())
	e.shield = 0.0
	# 打倒了又复活（行动收尾前）
	Q.act_begin(lg, a, _plain())
	lg.apply(a, _plain(1, 1, "3000"), e)
	var fell := e.is_dead()
	lg._state_remove(e, 1)
	e.hp = e.mhp
	_check("ys_复活不算", fell and _strikes(Q.act_end(lg, a, _plain())).is_empty())
	# 没有别的活敌人：不出、不占次数；队友打倒的不算
	e.hp = 1.0
	logs = lg.act(lg.actors[1], _plain(1, 1, "3000"), e)
	_check("ys_队友打倒不算", e.is_dead() and _strikes(logs).is_empty())
	lg.end_battle(0)


## 焚雷补刀：跟触发它的那一下算同一次击杀，只出一次；溢出按主伤＋附伤真扣的量算
func _yishi_orb() -> void:
	var lg := _with(["yishi"])
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var r := {"hp": 100.0, "record_hp": 100.0}
	e.hp = 400.0
	Q.act_begin(lg, a, _plain())
	e.hp = 300.0  # 主伤 100
	O._apply_bonus_elem_damage(lg, {}, a, e, 100000.0, 100, 2, "fenlei", r)
	Q.after_apply(lg, a, _plain(), e, 400.0, r)
	var net := float(r.get("orb_lethal_net", 0.0))
	var kills: Array = W._st(lg).kills.duplicate()
	var out := Q.act_end(lg, a, _plain())
	_check("ys_焚雷补刀", e.is_dead() and kills.size() == 1 and _near(kills[0].over, 100.0 + net - 400.0) and net > 300.0 and _strikes(out, "yishi").size() == 1, [net, kills.size(), out.size()])
	_check("ys_焚雷只一次", W._st(lg).kills.is_empty() and _strikes(lg.act(a, _plain(), lg.enemies[1])).is_empty())
	lg.end_battle(0)


func _canguang() -> void:
	var lg := _with(["canguang"])
	var a: XActor = lg.actors[0]
	var b: XActor = lg.actors[1]
	_next(lg)
	# 倒下前挂着攻击增益：倒下会清，快照取清之前的
	a.buffs[2] = 2
	a.buffs[4] = 2
	a.param_mark_dirty()
	a.param_refresh()
	Q.incoming(lg, lg.enemies[0], a, 1.0)
	var atk := Q.main_attack(a)
	_dead(lg, a)
	a.param_refresh()
	var g: Dictionary = W._st(lg).ghosts.get(a, {})
	_check("cg_快照", not g.is_empty() and float(g.snap.atk) == atk and int(g.left) == 3 and int(g.pct) == 195, [g, atk, Q.main_attack(a)])
	_check("cg_不算活人", not lg.alive(lg.actors).has(a) and not lg.is_lost())
	var n := []
	for i in 4:
		var out := _strikes(lg.end_turn(), "canguang")
		n.append(out.size())
		if i == 0 and out.size() == 1:
			_check("cg_敌人挨打", out[0].target is XEnemy and float(out[0].hp) > 0.0 and is_same(out[0].user, a) and a.hp == 0.0 and a.is_dead(), out[0].hp)
		lg.start_turn()
	_check("cg_三回合", n == [1, 1, 1, 0], n)
	lg.end_battle(1)
	_check("cg_逃跑不残留", not lg.has_meta(Q.META))
	# 各档回合数
	for t in [1, 2, 3, 4]:
		lg = _with(["canguang"], t)
		_dead(lg, lg.actors[0])
		_check("cg_回合%d" % t, int(W._st(lg).ghosts[lg.actors[0]].left) == [2, 2, 3, 3][t - 1])
		lg.end_battle(0)


func _canguang_cancel() -> void:
	var lg := _with(["canguang"])
	var a: XActor = lg.actors[0]
	_dead(lg, a)
	lg._state_remove(a, 1)
	a.hp = a.mhp
	var out := lg.end_turn()
	_check("cg_复活取消", a.is_alive() and _strikes(out).is_empty() and W._st(lg).ghosts.is_empty())
	lg.start_turn()
	_dead(lg, a)
	_check("cg_每场一次", _strikes(lg.end_turn()).is_empty())
	lg.end_battle(0)
	# 同一回合里复活又倒下：第一次的也散了
	lg = _with(["canguang"])
	a = lg.actors[0]
	_dead(lg, a)
	lg._state_remove(a, 1)
	a.hp = a.mhp
	_dead(lg, a)
	_check("cg_复活又倒下", a.is_dead() and W._st(lg).ghosts.size() == 1 and _strikes(lg.end_turn()).is_empty() and W._st(lg).ghosts.is_empty())
	# 再战：新的一场又有
	lg.end_battle(1)
	lg = _with(["canguang"])
	_dead(lg, lg.actors[0])
	_check("cg_再战重来", W._st(lg).ghosts.size() == 1)
	# 倒着被换下：停；换回来接着
	a = lg.actors[0]
	var at := lg.actors.find(a)
	lg.actors.remove_at(at)
	_check("cg_换下暂停", _strikes(lg.end_turn()).is_empty() and int(W._st(lg).ghosts[a].left) == 3)
	lg.actors.insert(at, a)
	lg.start_turn()
	_check("cg_换回接着数", _strikes(lg.end_turn(), "canguang").size() == 1 and int(W._st(lg).ghosts[a].left) == 2)
	lg.end_battle(0)


## 全灭照判、证道一命照走：残光不拦
func _canguang_wipe() -> void:
	for key in ["jianxian", "zhengdao"]:
		var s := _state(key)
		var lg := XBattleLogic.new()
		lg.setup(2, s)
		for x in lg.actors:
			_set_slots(s, x.actor_id, 4, [_e("canguang"), _e("yishi")])
		Q._store(lg).units.clear()
		lg.start_turn()
		for i in lg.actors.size():
			_dead(lg, lg.actors[i])
			if i == lg.actors.size() - 2:
				_check("cg_剩一个不算输_" + key, not lg.is_lost() and W._st(lg).ghosts.size() == i + 1)
		var hp: Array = lg.enemies.map(func(e): return e.hp)
		var out := lg.end_turn()
		_check("cg_全灭_" + key, lg.is_lost() and lg.is_over() and _strikes(out).is_empty() and lg.enemies.map(func(e): return e.hp) == hp, [lg.is_lost(), out.size()])
		if key == "zhengdao":
			_check("cg_一命照删", XTianqiZhengdaoWipe.applies(s))
		lg.end_battle(2)
		_check("cg_输了不残留_" + key, not lg.has_meta(Q.META) and Q.current() == null)


## 只在出战位：助力位、换下的不生效
func _deployed() -> void:
	var lg := _with(["suiji", "suihen", "yishi"])
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var h: XActor = lg.state.helper()
	_set_slots(lg.state, h.actor_id, 4, [_e("suiji"), _e("canguang")])
	Q._store(lg).units.clear()
	W._st(lg).marks[a] = {e: {"n": 3, "life": e.life_no}}
	lg.tianqi_swap(a)
	_check("dp_换下不留痕", not lg.actors.has(a) and W.marks_on(lg, a, e) == 3)
	W.on_event("action_end", lg, {"u": a, "frame": {"direct": [e], "natural": true}, "logs": []})
	_check("dp_换下没词条", W.marks_on(lg, a, e) == 3)
	_check("dp_换上的有", _strikes(_act(lg, h, _plain(), e), "suiji").size() == 1)
	lg.tianqi_swap(h)
	var logs := lg.act(a, _plain(), e)
	_check("dp_换回接着攒", _strikes(logs, "suihen").size() == 1 and W.marks_on(lg, a, e) == 0, logs.size())
	_dead(lg, h)
	_check("dp_后备倒下没残光", W._st(lg).ghosts.is_empty())
	lg.end_battle(0)


## 开关关、西游档：四条监听挂着，同一串随机下跟没有监听一模一样
func _off_words() -> void:
	for kind in ["启封关", "西游"]:
		var out := []
		for ls in [[], [W.on_event]]:
			Q.LISTENERS = ls
			J.ENABLED = true
			var s: XState
			if kind == "西游":
				s = XState.new_game_blank()
				XState.current = s
				for id in _weak().slice(0, 4):
					s.add_actor(int(id))
			else:
				s = _state()
				J.ENABLED = false
			s.orb_seed = 7
			seed(77)
			var lg := XBattleLogic.new()
			lg.setup(2, s, XBattleRandom.create("0000000000000600"))
			var rec := []
			for turn in 3:
				lg.start_turn()
				for i in lg.actors.size():
					if not lg.is_over():
						rec.append(lg.act(lg.actors[i], lg.actors[i].attack_skill(), lg.alive(lg.enemies)[0]).size())
				lg.end_turn()
				rec.append([lg.actors.map(func(x): return [x.hp, x.mp, x.tp]), lg.enemies.map(func(x): return x.hp)])
			rec.append(lg.has_meta(Q.META))
			out.append(rec)
			lg.end_battle(1)
		_check("off_" + kind, out[0] == out[1] and out[0][-1] == false and out[0].size() > 4, out)
	Q.LISTENERS = [W.on_event]
