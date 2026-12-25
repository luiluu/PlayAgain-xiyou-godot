extends "res://tests/tianqi_qiling_words.gd"
## 法宝浸染器灵·护主 3 条＋法宝本身 3 条专项（T601 J3c；设计稿 天启篇_法宝浸染_v0.5 5.2 第 5～10 条）。场景搭法沿用前两份。
## 块名：ty 吞咽 dz 挡灾 bz 哺主 my 满盈 jy 聚异 wd 无定 off 零改动。

const G := preload("res://modes/xiyou/core/tianqi_qiling_guard.gd")
const QE := preload("res://modes/xiyou/core/tianqi_qiyin_effects.gd")


func _run() -> void:
	XMessageBox.auto = true
	XTestMode.unlock_override = "user://test_tianqi_qiling_guard_no_unlock"
	seed(20261210)
	_check("registered", Q.LISTENERS == [G.on_event, W.on_event], Q.LISTENERS)
	J.ENABLED = true
	_buzhu()
	_buzhu_loop()
	_tunyan()
	_tunyan_not()
	_dangzai()
	_dangzai_order()
	_dangzai_brand()
	_manying()
	_juyi()
	_wuding()
	_off_guard()
	J.ENABLED = false
	XTestMode.unlock_override = ""
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", x.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 开战前就放好词条（法宝本身那几条开战时算）：keys_by＝按出战次序每人的词条，缺的清空
func _begin(keys_by: Array, tier := 4, edit := Callable()) -> XBattleLogic:
	var s := _state()
	var all: Array = s.members().slice(0, 4)
	all.append(s.helper())
	for i in all.size():
		_set_slots(s, all[i].actor_id, tier, keys_by[i] if i < keys_by.size() else [])
	if edit.is_valid():
		edit.call(s, all)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	lg.turn_start_logs.clear()
	for e in lg.enemies:
		_fat(e)
		e.shield = 0.0
	return lg


# ---- 哺主 ----

## 一直取到 a 为止
func _until(lg: XBattleLogic, a) -> bool:
	for i in 60:
		var b = lg.next_subject()
		if b == null:
			return false
		if is_same(b, a):
			return true
	return false


func _buzhu() -> void:
	var lg := _begin([[_e("buzhu")]])
	var a: XActor = lg.actors[0]
	lg.start_turn()
	for x in lg.actors:
		x.tp = 10.0
	_check("bz_轮到就补", _until(lg, a) and a.tp == 26.0, a.tp)
	a.tp = 10.0
	G.on_event("natural", lg, {"a": a, "logs": []})
	_check("bz_同一自然回合再发也不补", a.tp == 10.0, a.tp)
	_check("bz_只补自己", lg.actors[1].tp == 10.0)
	var logs := lg.act(a, XDB.rec("Skills", 2), a)
	_check("bz_战报在行动开头", not logs.is_empty() and str(logs[0].get("text", "")).contains("TP"), logs.slice(0, 1))
	# 再动（插到最前）：取出来、行动都不补
	a.tp = 10.0
	lg.current_order.push_front(a)
	_check("bz_再动不补", is_same(lg.next_subject(), a) and a.tp == 10.0, a.tp)
	lg.act(a, _plain(), lg.enemies[0])
	_check("bz_再动行动不补", a.tp < 26.0 and Q.natural_no(lg, a) == 1, a.tp)
	# 还没轮到、先被插队再动：不补；自己那次照补
	lg.end_turn()
	lg.start_turn()
	a.tp = 10.0
	lg.current_order.push_front(a)
	var b1 = lg.next_subject()
	var t1: float = a.tp
	_check("bz_插队不补自然补", is_same(b1, a) and t1 == 10.0 and _until(lg, a) and a.tp == 26.0, [t1, a.tp])
	# 门槛、上限、死人
	for row in [[31.0, 47.0], [32.0, 32.0], [33.0, 33.0]]:
		lg.end_turn()
		lg.start_turn()
		a.tp = row[0]
		_until(lg, a)
		_check("bz_门槛%d" % int(row[0]), a.tp == row[1], a.tp)
	lg.end_battle(0)
	for t in [1, 2, 3, 4]:
		lg = _begin([[_e("buzhu")]], t)
		a = lg.actors[0]
		lg.start_turn()
		a.tp = 0.0
		_until(lg, a)
		_check("bz_幅度%d" % t, a.tp == [6.0, 9.0, 12.0, 16.0][t - 1], a.tp)
		lg.end_battle(0)
	lg = _begin([[_e("buzhu", "nong")]])
	lg.start_turn()
	lg.actors[0].tp = 0.0
	_until(lg, lg.actors[0])
	_check("bz_浓", lg.actors[0].tp == 20.0, lg.actors[0].tp)
	lg.end_battle(0)


## 高速队：一回合里不停再动、每次把 TP 用光，哺主每人只给一次；顺序照样走得完
func _buzhu_loop() -> void:
	var keys := [_e("buzhu")]
	var lg := _begin([keys, keys, keys, keys])
	var got := {}
	var acts := 0
	var empty := 0
	for turn in 3:
		lg.start_turn()
		var left := 40  # 一回合里塞 40 次再动
		for x in lg.actors:
			x.tp = 0.0
		while true:
			var b = lg.next_subject()
			if b == null:
				empty += 1
				break
			if b is XActor:
				got[b] = float(got.get(b, 0.0)) + b.tp
				acts += 1
				lg.act(b, null, null)
				b.tp = 0.0
				if left > 0:
					left -= 1
					lg.current_order.push_front(b)
		lg.end_turn()
	_check("bz_高速不循环", acts >= 120 and empty == 3 and got.size() == 4 and got.values().all(func(v): return v == 48.0), [acts, got.values()])
	lg.end_battle(0)


# ---- 吞咽 ----

func _bad(a, skip := []) -> int:
	for st in XDB.table("States"):
		if st is Dictionary and int(st.get("id", 0)) > 10 and not skip.has(int(st.id)) and XTianqiElementEffects._holy_state_ok(a, int(st.id)) and int(st.get("restriction", 0)) == 0 \
				and st.get("effects", []).is_empty() and not bool(st.get("removeByRestriction", false)) and not XTianqiElementEffects.STATE_IDS.has(int(st.id)):
			a.add_state(int(st.id))
			var ok: bool = a.state_ids.has(int(st.id)) and a.state_ids.size() == 1
			a.state_ids.clear()
			if ok:
				return int(st.id)
	return 0


func _curse(ids: Array) -> Dictionary:
	var sk := _plain()
	sk.effects = ids.map(func(i): return {"code": 21, "dataId": i, "value1": 1e6, "value2": 0})
	return sk


func _tunyan() -> void:
	var lg := _with(["tunyan"])
	Q.LISTENERS = [G.on_event, W.on_event]
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	for x in lg.actors:
		x.state_ids.clear()
	a.hp = a.mhp
	var s1 := _bad(a)
	var s2 := _bad(a, [s1])
	var s3 := _bad(a, [s1, s2])
	lg.apply(e, _curse([s1, s2, s3]), a)
	_check("ty_按次序吞两次", s3 > 0 and not a.state_ids.has(s1) and not a.state_ids.has(s2) and a.state_ids.has(s3) and Q.left(lg, a, "tunyan", 2) == 0, [s1, s2, s3, a.state_ids])
	lg.apply(e, _curse([s1]), lg.actors[1])
	_check("ty_别人照挂", lg.actors[1].state_ids.has(s1))
	lg.end_battle(0)
	for t in [1, 2, 3, 4]:
		lg = _with(["tunyan"], t)
		_check("ty_次数%d" % t, Q.amp(lg, lg.actors[0], "tunyan") == [1, 1, 2, 2][t - 1])
		lg.end_battle(0)
	# 能力降低：附加效果、行动序列；行动序列挂状态；元素效果
	lg = _with(["tunyan"])
	a = lg.actors[0]
	a.state_ids.clear()
	e = lg.enemies[0]
	var sk := _plain()
	sk.effects = [{"code": 32, "dataId": 3, "value1": 3, "value2": 0}]
	var n := 0
	while Q.left(lg, a, "tunyan", 2) == 2 and n < 60:
		a.hp = a.mhp
		lg.apply(e, sk, a)
		n += 1
	_check("ty_能力降低", Q.left(lg, a, "tunyan", 2) == 1 and a.buffs[3] == 0, [n, a.buffs])
	_seq_do(lg, e, a, ["ADD DEF DEBUFF", ["TARGETS"]])
	_check("ty_序列能力降低", Q.left(lg, a, "tunyan", 2) == 0 and a.buffs[3] == 0, a.buffs)
	Q._bag(lg, a).clear()
	_seq_do(lg, e, a, ["ADD STATE %d" % s1, ["TARGETS"]])
	_check("ty_序列状态", Q.left(lg, a, "tunyan", 2) == 1 and not a.state_ids.has(s1), a.state_ids)
	XTianqiElementEffects._add(lg, e, a, XTianqiElementEffects.ST_SLOW, 2)
	_check("ty_元素", Q.left(lg, a, "tunyan", 2) == 0 and not a.state_ids.has(XTianqiElementEffects.ST_SLOW), a.state_ids)
	XTianqiElementEffects._add(lg, e, a, XTianqiElementEffects.ST_SLOW, 2)
	_check("ty_吃完照挂", a.state_ids.has(XTianqiElementEffects.ST_SLOW))
	lg.end_battle(0)


## 用序列解释器跑一条指令
func _seq_do(lg: XBattleLogic, u, t, cmd: Array) -> void:
	var sk: Dictionary = _seq_skill().duplicate(true)
	sk.yepSeq = {"setup": [], "whole": [], "target": [cmd], "follow": [], "finish": []}
	sk.damage.type = 0
	t.hp = t.mhp
	while lg.current_order.has(u):
		lg.current_order.erase(u)
	lg.act(u, sk, t)


func _tunyan_not() -> void:
	var lg := _with(["tunyan"])
	var a: XActor = lg.actors[0]
	a.state_ids.clear()
	var e: XEnemy = lg.enemies[0]
	var s1 := _bad(a)
	lg._state_add(a, s1)  # 机制、事件、死期这类直接挂的
	_check("ty_机制挂的不吞", a.state_ids.has(s1) and Q.left(lg, a, "tunyan", 2) == 2)
	lg._state_remove(a, s1)
	a.runtime_result = XResourceContext.empty_result()
	lg.apply(lg.actors[1], _curse([s1]), a)
	_check("ty_队友挂的不吞", a.state_ids.has(s1) and Q.left(lg, a, "tunyan", 2) == 2, a.state_ids)
	lg._state_remove(a, s1)
	for i in 60:
		lg.add_debuff_effect(lg.actors[1], a, 3, 3)
		lg.add_debuff_effect(e, a, 3, 3)  # 敌人机制直接挂（心魔【沾尘】走这条）
		lg.sequence_buff(a, 4, true, false, 3)
	_check("ty_队友机制减益不吞", a.buffs[3] < 0 and a.buffs[4] < 0 and Q.left(lg, a, "tunyan", 2) == 2, a.buffs)
	# 增益、自己抗住的、掷不中的：不占次数
	var good := 0
	for st in XDB.table("States"):
		if st is Dictionary and int(st.get("id", 0)) > 10 and not XTianqiElementEffects.removable_debuff(int(st.id)) and not XTianqiRunewords.is_debuff_state(int(st.id)) and st.get("effects", []).is_empty() \
				and str(st.get("note", "")) == "" and int(st.get("restriction", 0)) == 0:
			good = int(st.id)
			break
	lg.apply(e, _curse([good]), a)
	_check("ty_增益不吞", good > 0 and a.state_ids.has(good) and Q.left(lg, a, "tunyan", 2) == 2, [good, a.state_ids])
	var sk := _curse([s1])
	sk.effects[0].value1 = 0.0
	lg.apply(e, sk, a)
	_check("ty_没中不占", Q.left(lg, a, "tunyan", 2) == 2 and not a.state_ids.has(s1))
	# 来路用完就清：敌人挂完之后机制再挂，不吞
	lg.apply(e, _curse([s1]), lg.actors[1])
	_check("ty_来路清掉", Q.source == null)
	# 骑士机制（混乱）直接挂
	XTianqiHorsemen._confuse(lg, a)
	_check("ty_骑士混乱不吞", Q.left(lg, a, "tunyan", 2) == 2)
	# 强加的不吞：囚厄／疫源 forced_state
	_check("ty_白名单判定", G._common_state(a, s1) and not G._common_state(a, 1) and not G._common_state(a, good))
	lg.end_battle(0)


# ---- 挡灾 ----

func _dz(lg: XBattleLogic, t, pct: float) -> float:
	return Q.incoming(lg, lg.enemies[0], t, floorf(t.mhp * pct / 100.0))


func _dangzai() -> void:
	var lg := _begin([[_e("dangzai")]])
	lg.start_turn()
	var a: XActor = lg.actors[0]
	var t: XActor = lg.actors[1]
	var line := t.mhp * 26.0 / 100.0
	_check("dz_刚到阈值不挡", Q.incoming(lg, lg.enemies[0], t, line) == line and Q.left(lg, a, "dangzai", 3) == 3)
	_check("dz_自己不挡", _dz(lg, a, 60.0) == floorf(a.mhp * 0.6))
	var v := floorf(t.mhp * 0.4)
	_check("dz_挡一半", _near(Q.incoming(lg, lg.enemies[0], t, v), v - floorf(v * 0.5)) and Q.left(lg, a, "dangzai", 3) == 2)
	_dz(lg, t, 40.0)
	_dz(lg, t, 40.0)
	_check("dz_每件三次", Q.left(lg, a, "dangzai", 3) == 0 and _dz(lg, t, 40.0) == floorf(t.mhp * 0.4))
	lg.end_battle(0)
	for k in [1, 2, 3, 4]:
		lg = _begin([[_e("dangzai")]], k)
		t = lg.actors[1]
		v = floorf(t.mhp * 0.4)
		var n := 0
		var got := Q.incoming(lg, lg.enemies[0], t, v)
		_check("dz_幅度%d" % k, _near(got, v - floorf(v * [24, 33, 42, 50][k - 1] / 100.0)), got)
		n = 1
		while Q.incoming(lg, lg.enemies[0], t, v) < v:
			n += 1
		_check("dz_次数%d" % k, n == [1, 2, 2, 3][k - 1], n)
		lg.end_battle(0)
	# 浓 ×125% 也封顶 50
	lg = _begin([[_e("dangzai", "nong")]])
	t = lg.actors[1]
	_check("dz_封顶五成", Q.amp(lg, lg.actors[0], "dangzai") == 62 and _near(_dz(lg, t, 40.0), floorf(t.mhp * 0.4) - floorf(floorf(t.mhp * 0.4) * 0.5)))
	lg.end_battle(0)
	# 两个人都带：同一下只挡一次，取最高的；全队 4 次，换人不重置；倒下的不挡
	lg = _begin([[_e("dangzai")], [_e("dangzai", "nong")], [], [], [_e("dangzai")]], 2)
	a = lg.actors[0]
	var b: XActor = lg.actors[1]
	t = lg.actors[2]
	v = floorf(t.mhp * 0.4)
	_check("dz_取最高只一个", _near(Q.incoming(lg, lg.enemies[0], t, v), v - floorf(v * 0.41)) and Q.left(lg, a, "dangzai", 2) == 2 and Q.left(lg, b, "dangzai", 2) == 1)
	_dz(lg, t, 40.0)
	_dz(lg, t, 40.0)
	_dz(lg, t, 40.0)
	_check("dz_全队四次", Q.left(lg, a, "dangzai", 2) == 0 and Q.left(lg, b, "dangzai", 2) == 0)
	var h := lg.tianqi_swap(a)
	_check("dz_换人不重置", h != null and Q.left(lg, h, "dangzai", 2) == 2 and _dz(lg, t, 40.0) == v and Q.left(lg, h, "dangzai", 2) == 2)
	lg.end_battle(0)
	lg = _begin([[_e("dangzai")]])
	_dead(lg, lg.actors[0])
	_check("dz_倒下不挡", _dz(lg, lg.actors[1], 40.0) == floorf(lg.actors[1].mhp * 0.4))
	lg.end_battle(0)


## 殉印替伤 → 挡灾 → 护盾 → 免死
func _dangzai_order() -> void:
	var lg := _begin([[_e("dangzai")]])
	lg.start_turn()
	var a: XActor = lg.actors[0]
	var t: XActor = lg.actors[1]
	var g: XActor = lg.actors[2]
	var e: XEnemy = lg.enemies[0]
	for x in lg.actors:
		x.hp = x.mhp
		x.shield = 0.0
	t.hp = floorf(t.mhp * 0.5)
	# 殉印先分走一半：50% 的一下分完只剩 25%，够不到 26% 的线，不挡
	QE._store(lg).fx[g] = {"guard_lowest_ally": {"share_pct": 50}}
	var h := t.hp
	_hp(lg, e, t, floorf(t.mhp * 0.5))
	_check("dz_殉印在前", Q.left(lg, a, "dangzai", 3) == 3 and h - t.hp > 0.0 and h - t.hp <= t.mhp * 0.26, [(h - t.hp) / t.mhp])
	# 殉印替的那一份落在替伤人身上，不再过挡灾
	t.hp = floorf(t.mhp * 0.9)
	g.hp = g.mhp
	a.hp = a.mhp
	for x in lg.actors:
		if x != t:
			x.hp = x.mhp
	_hp(lg, e, t, floorf(t.mhp * 0.8))  # 殉印后 40% → 挡一半 20%
	_check("dz_殉印后再挡", Q.left(lg, a, "dangzai", 3) == 2, Q.left(lg, a, "dangzai", 3))
	QE._store(lg).fx[g] = {}
	# 护盾在后：盾吸的是挡剩下的
	t.hp = t.mhp
	t.shield = t.mhp
	var s0 := t.shield
	_hp(lg, e, t, floorf(t.mhp * 0.4))
	_check("dz_护盾在后", t.hp == t.mhp and _near(s0 - t.shield, floorf(t.mhp * 0.4) - floorf(floorf(t.mhp * 0.4) * 0.5)) and Q.left(lg, a, "dangzai", 3) == 1, [s0 - t.shield, t.mhp])
	t.shield = 0.0
	# 免死在后：挡完打不死就不用免死；挡完还致命才用
	QE._store(lg).fx[t] = {"cheat_death": {"per_battle": 1, "turns": 1, "hp": 1}}
	t.hp = floorf(t.mhp * 0.5)
	_hp(lg, e, t, floorf(t.mhp * 0.7))
	_check("dz_免死在后", t.is_alive() and t.hp > 1.0 and int(QE._unit(lg, t).cheat_used) == 0 and Q.left(lg, a, "dangzai", 3) == 0, [t.hp, t.mhp])
	t.hp = floorf(t.mhp * 0.5)
	_hp(lg, e, t, t.mhp * 3.0)
	_check("dz_挡完致命走免死", t.hp == 1.0 and int(QE._unit(lg, t).cheat_used) == 1, t.hp)
	lg.end_battle(0)


## 烙印发作打自己人：直接改生命、不过挡灾；发作时器灵照旧（发作不换人，挡灾次数不动）
func _dangzai_brand() -> void:
	var lg := _begin([[_e("dangzai"), _e("buzhu")]])
	lg.start_turn()
	var a: XActor = lg.actors[0]
	var t: XActor = lg.actors[1]
	t.hp = t.mhp
	var r := XTianqiBrand.strike(lg, lg.actors[2], t)
	_check("dz_烙印打自己人不挡", not r.is_empty() and t.hp < t.mhp and Q.left(lg, a, "dangzai", 3) == 3, r.get("hp"))
	# 发作按放弃行动走的这次照样是自然回合：哺主照补一次
	a.tp = 0.0
	_until(lg, a)
	var tp: float = a.tp
	lg.act(a, null, null)
	_check("bz_发作照补一次", tp == 16.0 and Q.natural_no(lg, a) == 1, tp)
	lg.end_battle(0)


# ---- 法宝本身 ----

func _level(s: XState, a, lv) -> void:
	J.bound_item(s, a.actor_id).level = lv


func _manying() -> void:
	for row in [[0, 30], [-1, 0]]:
		var lg := _begin([[_e("suiji"), _e("buzhu", "nong"), _e("manying", "nong")]], 4, func(s, all): _level(s, all[0], XMagicWeapon.max_level_in(J.bound_item(s, all[0].actor_id), s) + row[0]))
		var a: XActor = lg.actors[0]
		var it = J.bound_item(lg.state, a.actor_id)
		_check("my_%s" % ("满级" if row[0] == 0 else "差一级"), XMagicWeapon.max_level_in(it, lg.state) > 1 and Q.amp(lg, a, "suiji") == J.base_amp("suiji", 4) * (100 + row[1]) / 100, [XMagicWeapon.level_of(it), Q.amp(lg, a, "suiji")])
		_check("my_加浓封顶_%d" % row[1], Q.amp(lg, a, "buzhu") == 16 * (100 + mini(50, row[1] + 25)) / 100, Q.amp(lg, a, "buzhu"))
		_check("my_不放大自己_%d" % row[1], Q.amp(lg, a, "manying") == 30)
		lg.end_battle(0)
	# 眼罩（T913 起是正常法宝）：没到上限不生效，到了生效
	var lg := _begin([[_e("suiji"), _e("manying")]])
	var mask: Dictionary = XDB.rec("Armors", 8001).duplicate(true)
	Q._unit(lg, lg.actors[0]).item = mask
	_check("my_眼罩一级不生效", not G.at_cap(lg, lg.actors[0]))
	mask["level"] = XMagicWeapon.max_level_in(mask, lg.state)
	_check("my_眼罩满级生效", G.at_cap(lg, lg.actors[0]), mask.level)
	lg.end_battle(0)


func _juyi() -> void:
	var lg := _begin([[_e("suiji"), _e("juyi")], [], [], [], [_e("suiji"), _e("juyi")]])
	var a: XActor = lg.actors[0]
	_check("jy_三人", lg.actors.size() == 4 and Q.amp(lg, a, "suiji") == J.base_amp("suiji", 4) * 124 / 100, Q.amp(lg, a, "suiji"))
	lg.tianqi_swap(lg.actors[1])
	_check("jy_换人不重算", Q.amp(lg, a, "suiji") == J.base_amp("suiji", 4) * 124 / 100)
	var h: XActor = lg.actors.filter(func(x): return int(x.actor_id) == int(lg.actors[1].actor_id))[0]
	_check("jy_助力封顶三人", Q.amp(lg, h, "suiji") == J.base_amp("suiji", 4) * 124 / 100, Q.amp(lg, h, "suiji"))
	lg.end_battle(0)
	lg = _begin([[_e("suiji"), _e("juyi")]], 2, func(s, all):
		var it: Dictionary = J.bound_item(s, all[1].actor_id)
		all[1].equips[all[1].equips.find(it)] = {}
		s.gear.append(it))
	_check("jy_没穿的不数", Q.amp(lg, lg.actors[0], "suiji") == 140 * 110 / 100, Q.amp(lg, lg.actors[0], "suiji"))
	lg.end_battle(0)


func _wuding() -> void:
	var seen := {}
	for n in 40:
		var lg := _begin([[_e("wuding"), _e("suiji"), _e("buzhu")]], 4, func(s, _all): s.orb_seed = 1000 + n)
		var a: XActor = lg.actors[0]
		var es := Q.entries(lg, a)
		var k := str(es[-1].key)
		seen[k] = int(seen.get(k, 0)) + 1
		if n < 3:
			_check("wd_多一条%d" % n, es.size() == 4 and es[-1].tone == "dan" and es[-1].tier == 4, es)
			_check("wd_只放大抽到的%d" % n, Q.amp(lg, a, "suiji") == J.base_amp("suiji", 4) and Q.amp(lg, a, "buzhu") == 16
				and Q.amp(lg, a, k) == (2 if k == "tunyan" else J.base_amp(k, 4) * 150 / 100), [k, Q.amp(lg, a, k)])
		lg.end_battle(1)
	seen.keys().sort()
	_check("wd_只抽行为类没有的", seen.keys().all(func(k): return k in ["suihen", "yishi", "canguang", "tunyan", "dangzai"]) and seen.size() == 5, seen)
	# 同一个档同一场：一样；下一场会换
	var s := _state()
	_set_slots(s, s.members()[0].actor_id, 4, [_e("wuding")])
	var id: int = s.members()[0].actor_id
	var got := []
	for n in 12:
		var one := []
		for again in 2:
			var snap := s.flags.duplicate(true)
			var lg := XBattleLogic.new()
			lg.setup(2, s)
			one.append(str(Q.entries(lg, s.actor(id))[-1].key))
			lg.end_battle(1)
			if again == 0:
				s.flags = snap
		got.append(one)
	var kinds := {}
	for g in got:
		kinds[g[0]] = true
	_check("wd_重打一样", got.all(func(g): return g[0] == g[1]), got)
	_check("wd_下一场会换", kinds.size() > 1, got)
	# 抽到出手的真会出手：改成随击
	var lg := _begin([[_e("wuding")], [], [], [], [_e("wuding")]])
	var a: XActor = lg.actors[0]
	Q._unit(lg, a).wuding = "suiji"
	Q._unit(lg, a).bonus.clear()
	Q.add_bonus(lg, a, "wuding", 50, "suiji")
	lg.start_turn()
	lg.take_turn_start_logs()
	var sk := _strikes(_act(lg, a, _plain(), lg.enemies[0]), "suiji")
	_check("wd_出手", sk.size() == 1 and Q.amp(lg, a, "suiji") == J.base_amp("suiji", 4) * 150 / 100, sk.size())
	var h := lg.tianqi_swap(a)
	_check("wd_换上的也有", Q.entries(lg, h).size() == 2 and Q.entries(lg, a).is_empty(), Q.entries(lg, h))
	# 改成别的词条就没了（洗掉无定）
	_set_slots(lg.state, h.actor_id, 4, [_e("suiji")])
	_check("wd_没无定就没有", Q.entries(lg, h).size() == 1)
	lg.end_battle(0)


func _off_guard() -> void:
	for kind in ["启封关", "西游"]:
		var out := []
		for ls in [[], [G.on_event, W.on_event]]:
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
				for a in s.members():
					_set_slots(s, a.actor_id, 4, [_e("tunyan"), _e("dangzai"), _e("buzhu")])
				J.ENABLED = false
			s.orb_seed = 7
			seed(77)
			var lg := XBattleLogic.new()
			lg.setup(2, s, XBattleRandom.create("0000000000000601"))
			for e in lg.enemies:
				_fat(e)
			var rec := []
			for turn in 3:
				lg.start_turn()
				while not lg.is_over():
					var b = lg.next_subject()
					if b == null:
						break
					var d := lg.decide(b) if b is XEnemy else [b.attack_skill(), lg.alive(lg.enemies)[0]]
					rec.append(lg.act(b, d[0], d[1]).size())
				lg.end_turn()
				rec.append([lg.actors.map(func(x): return [x.hp, x.mp, x.tp, x.state_ids.duplicate(), x.buffs.duplicate()]), lg.enemies.map(func(x): return x.hp)])
			rec.append(lg.has_meta(Q.META))
			out.append(rec)
			lg.end_battle(1)
		_check("off_" + kind, out[0] == out[1] and out[0][-1] == false and out[0].size() > 10, out)
	Q.LISTENERS = [G.on_event, W.on_event]
