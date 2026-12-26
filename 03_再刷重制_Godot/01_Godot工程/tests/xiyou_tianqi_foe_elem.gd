extends Node
## 【cc·T943·未经审查】我方挂给敌人的元素承伤（特性 11）在启封要生效；敌人自带的、敌人自己挂的不读；怪物打我方不变；4 本通用书；西游档零变化。
## 撤掉会红：每条都比 FOE_STATE_ELEM 关、开（或数据改前的写法）。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
var passed := 0
var total := 0


func _check(n: String, ok: bool, got = "") -> void:
	total += 1
	passed += 1 if ok else 0
	if not ok:
		print("✗ ", n, " ", str(got).left(700))


func _near(x: float, y: float) -> bool:
	return absf(x - y) < 0.0001


func _ready() -> void:
	_run.call_deferred()


func _logic(s: XState, seed_s := "0000000000000943") -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create(seed_s))
	return lg


func _wear(a: XActor, k: String) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	if k != "":
		var it := XGear.template(k.get_slice(":", 0), int(k.get_slice(":", 1)))
		it["instanceId"] = "foe_elem_" + k
		a.equips[0] = it
	a.param_mark_dirty()
	a.refresh_passive()


## 替 u 往 t 身上挂状态（同真打：行动者是 u）
func _put(u, t, id: int) -> void:
	XImportedBalance.set_acting(u)
	t.add_state(id)
	XImportedBalance.set_acting(null)


## 一下固定底数的伤害，指定元素。返回 breakdown.row
func _row(a, t, lg, e: int) -> Dictionary:
	var item: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	item.merge({"note": "", "meta": {}, "effects": [], "hitType": 1 if e == 1 else 2}, true)
	item.damage.merge({"type": 1, "elementId": e, "critical": false, "variance": 0}, true)
	var r := XDamage.calculate(item, a, t, {"preview": true, "variance": false, "critical": false, "rawValue": 100000.0, "vars": lg.vars(), "battleRound": 1, "tianqi_logic": lg})
	return r.breakdown.row


func _run() -> void:
	var kit := Kit.new("tianqi_foe_elem")
	var s := Kit.new_game()
	s.map_id = 4
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	a.change_level(50)
	_wear(a, "")
	_check("默认开", XTianqiElements.FOE_STATE_ELEM)
	_rates(s, a)
	_immune(s, a)
	_source(s, a)
	_opening(s, a)
	_counter(s, a)
	_channels(s, a)
	_events(s, a)
	_moves(s, a)
	_seq(s, a)
	_raven(s)
	_gear(s, a)
	_foe_side(s, a)
	_books(a)
	_west()
	XTianqiElements.FOE_STATE_ELEM = true
	kit.teardown()
	print("TEST_RESULT=", JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


## 弱点、中性、抗性、免疫上各加一遍；两条相加不相乘；物理跟着原物理招走；减承伤的也读；高等元素
func _rates(s: XState, a: XActor) -> void:
	var lg := _logic(s)
	var t = lg.alive(lg.enemies)[0]
	var prof := XTianqiElements.enemy_profile(t, lg, s)
	var mid: int = XTianqiElements.BASE_ELEMENTS.filter(func(e): return e <= 9 and not (prof.weak + prof.resist + prof.immune).has(e))[0]
	var all: Array = [1, mid] + (prof.weak + prof.resist + prof.immune).filter(func(e): return e <= 9)
	var base := {}
	for e in all:
		base[e] = float(_row(a, t, lg, e).resistance)
	_check("牌组底子", _near(base[1], 1.0) and _near(base[mid], 1.0), base)
	_put(a, t, 820)  # 天破：全系 +30%
	XTianqiElements.FOE_STATE_ELEM = false
	_check("关着不读", all.all(func(e): return _near(_row(a, t, lg, e).resistance, base[e])), base)
	XTianqiElements.FOE_STATE_ELEM = true
	for e in all:
		var want: float = 0.0 if base[e] == 0.0 else base[e] + 0.3
		var row := _row(a, t, lg, e)
		_check("一条 元素%d" % e, _near(row.resistance, want), [row.resistance, want])
		if e != 1:
			_check("静态读数一致 %d" % e, _near(t.element_rate(e), want), [t.element_rate(e), want])
	_check("物理不当弱点", _row(a, t, lg, 1).tianqiKind == "neutral" and _row(a, t, lg, mid).tianqiKind == "neutral")
	var hit := [_row(a, t, lg, mid).beforeFixed]
	_put(a, t, 242)  # 痛苦加深：全系 +15%
	_check("两条相加", _near(_row(a, t, lg, mid).resistance, 1.45) and _near(_row(a, t, lg, 1).resistance, 1.45), _row(a, t, lg, mid).resistance)
	hit.append(_row(a, t, lg, mid).beforeFixed)
	_check("伤害跟着有效度走", absf(hit[1] / hit[0] - 1.45 / 1.3) < 0.001, hit)
	t.remove_state(820)
	t.remove_state(242)
	_check("状态没了就还原", all.all(func(e): return _near(_row(a, t, lg, e).resistance, base[e])))
	_put(a, t, 2420)  # 道争：全系 −15%，虚空、混沌也 −15%
	_check("减承伤也读", _near(_row(a, t, lg, mid).resistance, 0.85) and _near(_row(a, t, lg, 1).resistance, 0.85), _row(a, t, lg, mid).resistance)
	_check("虚空照加", _near(_row(a, t, lg, 11).resistance, 1.25 - 0.15), _row(a, t, lg, 11).resistance)
	t.remove_state(2420)
	_put(a, t, 797)  # 赤珠指环：只加火
	_check("单系只加那一系", _near(t.element_rate(2), 0.0 if base.get(2, 1.0) == 0.0 else float(base.get(2, 1.0)) + 0.3) and _near(_row(a, t, lg, 1).resistance, 1.0) and (mid == 2 or _near(_row(a, t, lg, mid).resistance, 1.0)))
	lg.end_battle(1)


## 免疫不被状态打穿：牌组里临时塞一系免疫（17 层的牌不一定有）
func _immune(s: XState, a: XActor) -> void:
	var deck := XTianqiElements.floor_deck(s, 17)
	var was: Dictionary = deck.duplicate(true)
	for k in ["weak", "resist", "immune"]:
		deck[k].clear()
	deck.immune.append(2)
	var lg := _logic(s)
	var t = lg.alive(lg.enemies)[0]
	_put(a, t, 820)
	_check("免疫照旧 0", _row(a, t, lg, 2).resistance == 0.0 and t.element_rate(2) == 0.0 and _near(t.element_rate(3), 1.3), [_row(a, t, lg, 2).resistance, t.element_rate(2), t.element_rate(3)])
	t.remove_state(820)
	lg.end_battle(1)
	for k in was:
		deck[k] = was[k]


## 来源：敌人自带、敌人自己挂、没有出手者的都不读；敌人自己再挂一次就不算我方的了
func _source(s: XState, a: XActor) -> void:
	var lg := _logic(s)
	var t = lg.alive(lg.enemies)[0]
	t.spar_traits = [{"code": 11, "dataId": 1, "value": 1.5}]
	_check("敌人自带的不读", _near(_row(a, t, lg, 1).resistance, 1.0))
	t.spar_traits = []
	_put(null, t, 820)
	_check("没有出手者的不读", t.state_ids.has(820) and _near(_row(a, t, lg, 1).resistance, 1.0))
	t.remove_state(820)
	_put(t, t, 820)
	_check("敌人自己挂的不读", t.state_ids.has(820) and _near(_row(a, t, lg, 1).resistance, 1.0))
	_put(a, t, 820)
	_check("我方再挂就读", _near(_row(a, t, lg, 1).resistance, 1.3))
	_put(t, t, 242)  # 两条并存：我方的 820 读，敌人自己的 242 不读
	_check("两种来源分得开", t.state_ids.has(242) and _near(_row(a, t, lg, 1).resistance, 1.3), [t.state_ids, _row(a, t, lg, 1).resistance])
	t.remove_state(242)
	_put(t, t, 820)
	_check("敌人再挂又不读", _near(_row(a, t, lg, 1).resistance, 1.0))
	t.remove_state(820)
	lg.end_battle(1)


## 开战挂给敌方全体的（蔑龙之怒 763、腾云斡旋势 337、神魔战纹 2420）
func _opening(s: XState, a: XActor) -> void:
	for r in [["weapon:1833", 763, 1.15], ["weapon:2003", 337, 1.3], ["armor:4536", 2420, 0.85]]:
		_wear(a, r[0])
		var lg := _logic(s)
		lg._battle_start_states()
		var foes: Array = lg.alive(lg.enemies)
		_check("开战挂的读得到 " + r[0], foes.any(func(t): return t.state_ids.has(r[1])) and foes.filter(func(t): return t.state_ids.has(r[1])).all(func(t): return _near(_row(a, t, lg, 1).resistance, r[2])),
			foes.map(func(t): return [t.state_ids, _row(a, t, lg, 1).resistance]))
		_check("用完清掉 " + r[0], XTianqiElements.hand == null)
		lg.end_battle(1)
		_clean(s)
	_wear(a, "")


func _clean(s: XState) -> void:
	for id in s.party:
		var x: XActor = s.actor(int(id))
		for st in x.state_ids.duplicate():
			x.remove_state(st)
		x.recover_all()


## 我方反击时行动者还是敌人：反击命中挂的也算我方的
func _counter(s: XState, a: XActor) -> void:
	_wear(a, "weapon:1708")  # 逆伤椰子锤：命中挂 688
	var lg := _logic(s)
	var t = lg.alive(lg.enemies)[0]
	XImportedBalance.set_acting(t)
	for i in 60:
		if t.state_ids.has(688):
			break
		t.hp = t.mhp
		a.recover_all()
		lg._counter_attack(t, a)
	XImportedBalance.set_acting(null)
	_check("反击挂的算我方", t.state_ids.has(688) and t.foe_states_ours.has(688) and _near(_row(a, t, lg, 1).resistance, 1.5), [t.state_ids, t.foe_states_ours])
	lg.end_battle(1)
	_clean(s)
	_wear(a, "")


## 所有挂状态的路各记谁（没有 acting、没有行动帧时直接调，同行动收尾的追击、派生）；出来之后手要还回去
func _channels(s: XState, a: XActor) -> void:
	_wear(a, "weapon:1708")
	var lg := _logic(s)
	var t = lg.alive(lg.enemies)[0]
	t.added_params[7] = -1e9
	XImportedBalance.set_acting(null)
	var ways := {
		"apply（道法连击等追击）": [688, func(): lg.apply(a, a.attack_skill(), t)],
		"_invoke": [688, func(): lg._invoke(a, a.attack_skill(), t)],
		"弱者词条派生": [688, func(): XTianqiWeakAffix.derived_invoke(lg, a, a.attack_skill(), t)],
		"execute": [688, func(): lg.execute(a, a.attack_skill(), t)],
		"_effect（疫囊传播等）": [820, func(): lg._effect(a, t, {"code": 21, "dataId": 820, "value1": 1.0, "value2": 0.0}, {"skill": {"id": 0, "hitType": 0}, "added": [], "removed": []})],
	}
	for k in ways:
		var id: int = ways[k][0]
		for i in 40:
			if t.state_ids.has(id):
				break
			t.hp = t.mhp
			a.recover_all()
			ways[k][1].call()
		_check("记我方 " + k, t.state_ids.has(id) and t.foe_states_ours.has(id) and _row(a, t, lg, 1).resistance > 1.2, [t.state_ids, t.foe_states_ours])
		_check("手还回去 " + k, XTianqiElements.hand == null)
		t.remove_state(id)
		_check("去掉就擦 " + k, not t.foe_states_ours.has(id))
	# 敌人出手里给自己挂的、我方出手里嵌着敌人出手的，各算各的
	var out = XTianqiElements.hold(a)
	lg._effect(t, t, {"code": 21, "dataId": 820, "value1": 1.0, "value2": 0.0}, {"skill": {"id": 0, "hitType": 0}, "added": [], "removed": []})
	_check("嵌着的敌人出手算敌人", t.state_ids.has(820) and not t.foe_states_ours.has(820) and is_same(XTianqiElements.hand, a))
	XTianqiElements.hold(out)
	_put(a, t, 820)
	t.clear_states()
	_check("清空状态一起擦", t.foe_states_ours.is_empty(), t.foe_states_ours)
	lg.end_battle(1)
	_clean(s)
	_wear(a, "")


## 公共事件：带着放招的人就算他的；敌群事件（没有人）就算此刻有我方出手者也不算；「陷入疯狂」1622 从开战状态一路跑到底
func _events(s: XState, a: XActor) -> void:
	var lg := _logic(s)
	var t = lg.alive(lg.enemies)[0]
	XImportedBalance.set_acting(a)
	var cmd := {"code": 333, "indent": 0, "parameters": [-1, 0, 820]}
	for who in [null, a]:
		var run := XBattleEventRunner.new(lg, [cmd, {"code": 0, "indent": 0, "parameters": []}], null)
		run.hand = who
		run.advance()
		_check("事件挂的 %s" % ("敌群" if who == null else "我方"), t.state_ids.has(820) and t.foe_states_ours.has(820) == (who != null), [t.state_ids, t.foe_states_ours])
		t.remove_state(820)
	XImportedBalance.set_acting(null)
	lg.end_battle(1)
	_clean(s)
	a.learn_skill(5939)
	s.actor(89).learn_skill(5931)  # 事件里写死看 89 号学没学
	a.refresh_passive()
	lg = _logic(s)
	lg._battle_start_states()
	lg.run_seq_ce_checkpoint()
	t = lg.alive(lg.enemies)[0]
	_check("陷入疯狂 1622 挂的盛夏", t.state_ids.has(2023) and t.foe_states_ours.has(2023) and _near(XTianqiElements.foe_state_add(t, 7), 0.1), [t.state_ids, t.foe_states_ours])
	lg.end_battle(1)
	a.forget_skill(5939)
	s.actor(89).forget_skill(5931)
	a.refresh_passive()
	_clean(s)


## 弱者词条搬状态：归属跟着留下的那一份走；开战挂的搬走也认
func _moves(s: XState, a: XActor) -> void:
	for r in [["目标没有", 0, true, true], ["顶掉敌人自己的", 1, true, true], ["顶掉我方的", 2, false, false], ["没顶掉（我方的更长）", 3, false, true]]:
		var lg := _logic(s)
		var t = lg.alive(lg.enemies)[0]
		var from: XEnemy = FROM.call(lg, t)
		_put(a if r[2] else from, from, 233)
		from.state_turns[233] = 5
		if r[1] > 0:
			_put(t if r[1] == 1 else a, t, 233)
			t.state_turns[233] = 9 if r[1] == 3 else 1
		var got := XTianqiWeakAffix.move_state(lg, from, t, 233, {"allow": [233]})
		_check("搬状态 " + r[0], got.ok and t.foe_states_ours.has(233) == r[3] and _near(XTianqiElements.foe_state_add(t, 2), 0.1 if r[3] else 0.0), [got, t.foe_states_ours])
		_check("原件擦掉 " + r[0], not from.foe_states_ours.has(233))
		lg.end_battle(1)
		_clean(s)
	_wear(a, "weapon:2003")  # 开战挂 337
	var lg := _logic(s)
	lg._battle_start_states()
	var t = lg.alive(lg.enemies)[0]
	var to: XEnemy = FROM.call(lg, t)
	var got := XTianqiWeakAffix.copy_state(lg, t, to, 337, {"allow": [337]})
	_check("开战挂的抄走", got.ok and to.foe_states_ours.has(337) and t.foe_states_ours.has(337) and _near(XTianqiElements.foe_state_add(to, 2), 0.3), [got, to.foe_states_ours])
	lg.end_battle(1)
	_clean(s)
	_wear(a, "")


## 同一敌群里再放一个一样的敌人
static var FROM := func(lg, t) -> XEnemy:
	var e: XEnemy = XEnemy.new()
	e.enemy_id = t.enemy_id
	lg.enemies.append(e)
	e.param_mark_dirty()
	e.hp = e.mhp
	return e


## 动作序列里的 Add State：毁灭水弹＋溺亡之水，水系 +15%
func _seq(s: XState, a: XActor) -> void:
	for on in [false, true]:
		a.learn_skill(6191)
		if on:
			a.learn_skill(6211)
		a.refresh_passive()
		var lg := _logic(s)
		var t = lg.alive(lg.enemies)[0]
		a.recover_all()
		lg.act(a, XDB.rec("Skills", 6191), t)
		_check("毁灭水弹 学溺亡之水=%s" % on, t.foe_states_ours.has(1014) == on and _near(XTianqiElements.foe_state_add(t, 14), 0.15 if on else 0.0), [t.state_ids, t.foe_states_ours])
		lg.end_battle(1)
		_clean(s)
	var lg2 := _logic(s)  # 嵌在敌人出手里的我方 execute：序列里直接挂的（不经 apply）也算我方
	var foe = lg2.alive(lg2.enemies)[0]
	a.recover_all()
	var out = XTianqiElements.hold(foe)
	lg2.execute(a, XDB.rec("Skills", 6191), foe)
	_check("嵌着的 execute 算我方", foe.foe_states_ours.has(1014) and is_same(XTianqiElements.hand, foe), [foe.state_ids, foe.foe_states_ours])
	XTianqiElements.hold(out)
	lg2.end_battle(1)
	_clean(s)
	for i in [6191, 6211]:
		a.forget_skill(i)
	a.refresh_passive()


## .gd 里写死的：渡鸦打中后模块直接挂「黑暗侵蚀」1663，在 apply 外面、_invoke 里面；追击走 _invoke 时没有行动者
func _raven(back: XState) -> void:
	var s := XTianqi.start_new_game(3, "lianyu", XTier.ids(XTier.WEAK).slice(0, 3))  # 能上超强者的难度
	XTianqi.take_pending()
	XState.current = s
	XTianqi._joining = true
	s.add_actor(XRaven.ACTOR)
	XTianqi._joining = false
	s.battle_slots[0] = XRaven.ACTOR
	s.map_id = 4
	var a: XActor = s.actor(XRaven.ACTOR)
	a.change_level(70)
	var lg := _logic(s)
	var t = lg.alive(lg.enemies)[0]
	XImportedBalance.set_acting(null)
	for i in 20:
		if t.state_ids.has(XRaven.EROSION):
			break
		t.hp = t.mhp
		lg._invoke(a, XDB.rec("Skills", XRaven.FEAST), t)
	_check("渡鸦黑暗侵蚀", XRaven.has(a, XRaven.EMBER) and t.foe_states_ours.has(XRaven.EROSION) and _near(XTianqiElements.foe_state_add(t, 9), 0.5), [t.state_ids, t.foe_states_ours])
	lg.end_battle(1)
	XState.current = back


## 17 件装备真打：普攻到挂上为止，有效度要变
func _gear(s: XState, a: XActor) -> void:
	for r in [["armor:2939", 269], ["armor:4288", 797], ["armor:4292", 799], ["armor:4321", 820], ["armor:4999", 1409], ["weapon:1406", 242], ["weapon:1677", 615], ["weapon:1680", 618],
			["weapon:1682", 615], ["weapon:1708", 688], ["weapon:1736", 701], ["weapon:1843", 771], ["weapon:1891", 701], ["weapon:4002", 771], ["weapon:1063", 86]]:
		_wear(a, r[0])
		var lg := _logic(s)
		var t = lg.alive(lg.enemies)[0]
		t.added_params[7] = -1e9  # 普攻附加状态的几率看幸运差，没练幸运的打守层者会是 0
		for i in 200:
			if t.state_ids.has(r[1]):
				break
			t.hp = t.mhp
			a.recover_all()
			lg.act(a, a.attack_skill(), t)
		var add := {}
		for x in XDB.rec("States", r[1]).get("traits", []):
			if int(x.code) == 11:
				add[int(x.dataId)] = float(add.get(int(x.dataId), 0.0)) + float(x.value) - 1.0
		var bad := []
		for e in add:
			XTianqiElements.FOE_STATE_ELEM = false
			var off := float(t.element_rate(e)) if e != 1 else 1.0
			XTianqiElements.FOE_STATE_ELEM = true
			var others := XTianqiElements.foe_state_add(t, e) - float(add[e])  # 同一把武器可能还挂了别的
			if not _near(t.element_rate(e), 0.0 if off == 0.0 else maxf(0.01, off + add[e] + others)) or (off > 0.0 and _near(t.element_rate(e), off)):
				bad.append([e, off, t.element_rate(e), add[e]])
		_check("真打 " + r[0], t.state_ids.has(r[1]) and not add.is_empty() and bad.is_empty(), [t.state_ids, bad])
		lg.end_battle(1)
		_clean(s)
	_wear(a, "")


## 怪物打我方：同一状态挂在我方身上，开关两边一个数
func _foe_side(s: XState, a: XActor) -> void:
	var lg := _logic(s)
	var t = lg.alive(lg.enemies)[0]
	var got := []
	for on in [false, true]:
		XTianqiElements.FOE_STATE_ELEM = on
		for id in [820, 688]:
			_put(t, a, id)
			got.append([1, 2, 5, 9].map(func(e): return [a.element_rate(e), _row(t, a, lg, e).value]))
			a.remove_state(id)
	XTianqiElements.FOE_STATE_ELEM = true
	_check("怪物打我方不变", got[0] == got[2] and got[1] == got[3] and got[0] != got[1], got)
	lg.end_battle(1)


## 4 本通用书：学了和没学比，伤害加成真的变；单书每池 8% 封顶照过
func _books(a: XActor) -> void:
	var cap := XTianqiBase.secret_slot(XTianqiLedger.nine_cap("secret_slot"))
	_check("单书上限 15%", _near(cap, 0.15), cap)
	var lg := _logic(XState.current)
	var t = lg.alive(lg.enemies)[0]
	for k in ["weak", "resist", "immune"]:
		XTianqiElements.floor_deck(XState.current, 17)[k].clear()
	for r in [[3687, 1, 0.04], [3693, 4, 0.12]]:
		var was := XDamage.own_bonus(a, r[1])
		var dmg_was := float(_row(a, t, lg, r[1]).beforeFixed)
		a.learn_skill(r[0])
		a.refresh_passive()
		_check("书 %d 元素增幅" % r[0], _near(XDamage.own_bonus(a, r[1]) - was, r[2]), [was, XDamage.own_bonus(a, r[1])])
		var by: Dictionary = a.passive_cache().get("bySource", {})
		var share := XTianqiLedger._book_capped(XTianqiLedger._hit_share(by.get("books", {}), "#%d" % r[0], {"wtypes": [], "types": [], "pass_pooled": false}), cap)
		_check("书 %d 过封顶" % r[0], _near(float(share.element.get(r[1], 0.0)), r[2]), share)
		var dmg := float(_row(a, t, lg, r[1]).beforeFixed)
		_check("书 %d 实打" % r[0], absf(dmg / dmg_was - 1.0 - r[2]) < 0.001, [dmg_was, dmg])
		a.forget_skill(r[0])
		a.refresh_passive()
	for r in [[4691, 9, 4], [4692, 4, 9]]:
		a.learn_skill(r[0])
		a.refresh_passive()
		var wt: Dictionary = a.passive_cache().SkETypeHarmRi
		_check("书 %d 持械增减" % r[0], _near(float(wt.get(r[1], 0.0)), -0.12) and _near(float(wt.get(r[2], 0.0)), 0.12), wt)
		a.forget_skill(r[0])
		a.refresh_passive()


## 西游档：4691／4692 带负号的照旧不读；同种子开关两边（每轮重开新局）逐条相同
func _west() -> void:
	var runs := []
	for on in [false, false, false, true]:
		XTianqiElements.FOE_STATE_ELEM = on
		var s := XState.new_game(3, 8, [9])
		XState.current = s
		XTextFix.sync_mode()
		var a: XActor = s.actor(int(s.party[0]))
		a.keep_unequippable = true
		a.learn_skill(4691)
		a.learn_skill(4692)
		_wear(a, "weapon:1708")
		var log := [a.passive_cache().SkETypeHarmRi.duplicate()]
		var lg := _logic(s)
		var t = lg.alive(lg.enemies)[0]
		_put(a, t, 820)
		t.state_turns[820] = 99  # 这里没带战斗随机流，掷出来的回合数每轮不同，钉住
		for i in 20:
			a.recover_all()
			t.hp = t.mhp
			for x in [[a, t], [t, a]]:
				for r in lg.act(x[0], x[0].attack_skill(), x[1]):
					if r is Dictionary:
						log.append([r.get("type"), r.get("hp", 0), r.get("critical", false)])
				log.append([x[1].hp, x[1].state_ids.duplicate(), range(1, 10).map(func(e): return x[1].element_rate(e))])
		lg.end_battle(1)
		runs.append(log)
	_check("西游档不读负号", runs[3][0] == {4: 1.0}, runs[3][0])  # 4691 的正 100% 原来就读，两本的 −100% 和「+100%」原来就不读
	_check("西游档对照本身没有随机", runs[0] == runs[1] and runs[0] == runs[2] and runs[0].size() > 40)
	_check("西游档同种子对照", runs[0] == runs[3], range(runs[0].size()).filter(func(i): return i >= runs[3].size() or runs[0][i] != runs[3][i]).slice(0, 3).map(func(i): return [i, runs[0][i], runs[1][i], runs[3][i]]))
	XTianqiElements.FOE_STATE_ELEM = true
