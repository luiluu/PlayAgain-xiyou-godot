extends Node
## T1034：装备「每次主动治疗 +N」接进启封治疗结算。
## 查：单体、群体各一整份；重伤按比例减、受疗归零不加、受疗加成不放大；三号卷、七印代价也减；非治疗属性的主动治疗招也加；
## 道具、吸血、持续回血、复活效果、护盾招、敌人都不加；估治疗量跟着变；新补标签的 6 件；关开关和西游档不变。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const N := 750.0
const HEALER := 40   # 小白龙
const SINGLE := 1118 # 生命之水
const GROUP := 5930  # 说唱（全体）

var checks := 0
var passed := 0
var s: XState


func _check(n: String, ok: bool, got = "") -> void:
	checks += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", n, " ", str(got).left(500))


func _ready() -> void:
	_run.call_deferred()


## 三人队，施法者只穿一件 it；prep(logic) 摆状态
func _arena(it: Dictionary, prep := Callable()) -> XBattleLogic:
	s.party.clear()
	s.battle_slots.clear()
	for id in [HEALER, 2, 13]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		var m: XActor = s.actor(id)
		m.change_level(75)
		for k in m.equips.size():
			m.equips[k] = null
	var a: XActor = s.actor(HEALER)
	if not it.is_empty():
		a.equips[a.equip_slots().find(int(it.etypeId))] = it
	for m in s.members():
		m.param_mark_dirty()
		m.refresh_passive()
		m.recover_all()
	var logic := XBattleLogic.new()
	logic.setup(194, s, XBattleRandom.create("0000000000001034"))
	for m in logic.actors:
		m.hp = 1
	if prep.is_valid():
		prep.call(logic)
	return logic


## 放一招，返回 {目标号: 结算回血}（结算值，不受最大生命截断）
func _cast(it: Dictionary, rec: Dictionary, on: bool, prep := Callable(), ti := 1, only := 0) -> Dictionary:
	XTianqiCombat.FLAT_HEAL = on
	only = only if only > 0 else int(rec.id)
	var logic := _arena(it, prep)
	var out := {}
	for l in logic.act(logic.actors[0], rec, logic.actors[ti]):
		if l is Dictionary and l.get("type") == "hit" and l.get("target") is XActor and float(l.get("hp", 0.0)) < 0.0 and int(l.skill.get("id", 0)) == only:
			var k := int(l.target.actor_id)
			out[k] = float(out.get(k, 0.0)) - float(l.hp)
	XTianqiCombat.FLAT_HEAL = true
	return out


## 开－关，每个目标的差
func _diff(it: Dictionary, rec: Dictionary, prep := Callable(), ti := 1, only := 0) -> Array:
	var x := _cast(it, rec, true, prep, ti, only)
	var y := _cast(it, rec, false, prep, ti, only)
	return x.keys().map(func(k): return x[k] - float(y.get(k, 0.0)))


func _gear(kind: String, id: int) -> Dictionary:
	return XGear.template(kind, id)


## 给一件装备加一条受疗特性
func _rec_gear(v: float) -> Dictionary:
	var it := _gear("armor", 1832)
	it.traits = (it.traits as Array) + [{"code": 23, "dataId": 2, "value": v}]
	return it


func _run() -> void:
	var kit := Kit.new("xiyou_t1034_flat_heal")
	XMessageBox.auto = true
	s = Kit.new_game("lianyu")
	XState.current = s
	var book := _gear("armor", 1832)
	var single := XDB.rec("Skills", SINGLE)
	var group := XDB.rec("Skills", GROUP)

	_check("single.plus_n", _diff(book, single) == [N], _diff(book, single))
	_check("bare.zero", _diff({}, single) == [0.0], _diff({}, single))
	var g := _diff(book, group)
	_check("group.each_full", g == [N, N, N], g)
	var fo := _diff(book, single, Callable(), 1, 1123)  # 学了「生命之泉」后跟着再放的那次全体治疗，也算一次
	_check("follow.each_full", fo == [N, N, N], fo)
	for x in [["armor", 1832, 750], ["armor", 2675, 1250], ["armor", 3995, 1000], ["armor", 3996, 1000], ["armor", 3998, 1500], ["weapon", 1058, 750], ["weapon", 1118, 1750]]:
		var d := _diff(_gear(x[0], x[1]), single)
		_check("gear.%s.%d" % [x[0], x[1]], d == [float(x[2])], d)
		var nums: Array = XTianqiGearCard.build(_gear(x[0], x[1])).nums.map(func(m): return str(m.num) + str(m.name))
		_check("card.%s.%d" % [x[0], x[1]], nums.has("+%s每次主动治疗" % XTianqiGearCard.group_nums(str(x[2]))), nums)

	# 全部装备：实战读到的固定治疗值＝卡面写的（启封改写掉的，如三件「心澜」，两边都没有）
	var wearer: XActor = _arena({}).actors[0]
	var off := []
	var seen := 0
	for t in [["weapon", "Weapons"], ["armor", "Armors"]]:
		for r in XDB.table(t[1]):
			if not r is Dictionary or str(r.get("name", "")) == "" or not str(r.get("note", "")).contains("治疗"):
				continue
			var it := _gear(t[0], int(r.id))
			wearer.equips[0] = it
			wearer.param_mark_dirty()
			wearer.refresh_passive()
			var n := XDamage._sum_yep(wearer, "elementAmplifyN", 10, XDamage._yep_objects(wearer))
			var shown := 0.0
			for m in XTianqiGearCard.build(it).nums:
				if str(m.name) == "每次主动治疗":
					shown = float(str(m.num).replace(",", ""))
			seen += int(n > 0.0)
			if n != shown:
				off.append([t[0], int(r.id), r.name, n, shown])
	_check("card_equals_battle", seen > 40 and off.is_empty(), [seen, off])

	# 减疗
	var wound := func(logic): logic.actors[1].add_state(53)
	var w := _diff(book, single, wound)
	var probe := _arena(book, wound)
	var rec: float = probe.actors[1].rec
	_check("wound.scaled", rec > 0.0 and rec < 1.0 and w == [floorf(N * rec + 1e-9)], [rec, w])
	var dead := func(logic): logic.actors[1].add_state(1385)
	_check("rec0.none", _cast(book, single, true, dead).is_empty(), _cast(book, single, true, dead))
	var up := _rec_gear(1.5)
	probe = _arena(up)
	_check("rec_up.not_amplified", probe.actors[0].rec > 1.4 and _diff(up, single, Callable(), 0) == [N], [probe.actors[0].rec, _diff(up, single, Callable(), 0)])
	var up_wound := func(logic): logic.actors[0].add_state(53)
	probe = _arena(up, up_wound)
	_check("rec_up_wound.total", probe.actors[0].rec < 1.0 and _diff(up, single, up_wound, 0) == [floorf(N * probe.actors[0].rec + 1e-9)], probe.actors[0].rec)
	var scroll := func(logic):
		if not logic.has_meta("xtrumpet"):
			logic.set_meta("xtrumpet", {"holders": {}, "units": {}})
		logic.get_meta("xtrumpet").holders[3] = [logic.actors[1]]
	_check("scroll3.minus20", _diff(book, single, scroll) == [600.0], _diff(book, single, scroll))

	# 非治疗属性的主动治疗招
	for id in [10335, 10637, 7303]:
		var sk := XDB.rec("Skills", id)
		var logic := _arena(book)
		var o := {"variance": false, "vars": logic.vars(), "tianqi_logic": logic, "rawValue": -5000.0}
		var v := [float(XDamage.calculate(sk, logic.actors[0], logic.actors[1], o).value)]
		XTianqiCombat.FLAT_HEAL = false
		v.append(float(XDamage.calculate(sk, logic.actors[0], logic.actors[1], o).value))
		XTianqiCombat.FLAT_HEAL = true
		_check("other_elem.%d" % id, v[1] - v[0] == N, v)
		o.rawValue = 0.0  # 护盾招：公式给 0
		_check("shield_zero.%d" % id, float(XDamage.calculate(sk, logic.actors[0], logic.actors[1], o).value) == 0.0)

	# 不加的
	var item := XDB.rec("Items", 392)
	_check("item.none", not _cast(book, item, true).is_empty() and _diff(book, item).max() == 0.0, [_cast(book, item, true), _diff(book, item)])
	for case in ["hot", "drain", "revive"]:
		var r := []
		for on in [true, false]:
			XTianqiCombat.FLAT_HEAL = on
			var logic := _arena(book)
			var a: XActor = logic.actors[0]
			var b: XActor = logic.actors[1]
			if case == "hot":
				a.equips[a.equip_slots().find(2)].traits = (a.equips[a.equip_slots().find(2)].traits as Array) + [{"code": 22, "dataId": 7, "value": 0.1}]
				a.param_mark_dirty()
				logic._regenerate(a, [])
				r.append(a.hp)
			elif case == "drain":
				logic._action_resources = logic._new_lifecycle_resources()
				logic.execute_hp_damage(a, logic.enemies[0], 1000.0, true)
				r.append(a.hp)
			else:
				b.hp = 0
				b.add_state(1)
				var rv: Dictionary = XDB.table("Items").filter(func(i): return i is Dictionary and int(i.get("scope", 0)) == 9 and i.effects.any(func(e): return int(e.code) == 11))[0]
				logic.act(a, rv, b)
				r.append(b.hp)
		XTianqiCombat.FLAT_HEAL = true
		_check("none.%s" % case, r[0] == r[1] and r[0] > 1.0, r)
	var foe := _arena(book)
	_check("enemy.none", XTianqiCombat.flat_heal(single, foe.enemies[0], foe.enemies[0], s) == 0.0)

	# 估治疗量（自动战斗）和正式结算同一个数
	var ai := []
	for on in [true, false]:
		XTianqiCombat.FLAT_HEAL = on
		var logic := _arena(book)
		var brain := XSmartAI.new(logic, logic.actors[0])
		ai.append(brain.healing_amount(logic.actors[1], single, false, false))
	XTianqiCombat.FLAT_HEAL = true
	_check("ai.plus_n", ai[0] - ai[1] == N, ai)

	# 中间夹普攻、连放两次：每次都是一份；满血时溢出照记
	var l2 := _arena(book)
	var seq := []
	for sk in [single, XDB.rec("Skills", 1), single]:
		XTianqiCombat.FLAT_HEAL = true
		if int(sk.id) == 1:
			l2.act(l2.actors[0], sk, l2.enemies[0])
			continue
		var on_v := float(XDamage.calculate(sk, l2.actors[0], l2.actors[1], {"variance": false, "vars": l2.vars(), "tianqi_logic": l2}).value)
		XTianqiCombat.FLAT_HEAL = false
		seq.append(float(XDamage.calculate(sk, l2.actors[0], l2.actors[1], {"variance": false, "vars": l2.vars(), "tianqi_logic": l2}).value) - on_v)
	XTianqiCombat.FLAT_HEAL = true
	_check("repeat.each", seq == [N, N], seq)
	var back: XState = kit.roundtrip()
	_check("save.gear", back != null)

	# 西游档：同一人同一件，开关都一样，也不读
	var west := XState.new_game(3, HEALER, [2, 13])
	XState.current = west
	s = west
	_check("west.same", _diff(_gear("weapon", 1118), single) == [0.0], _diff(_gear("weapon", 1118), single))
	var arena := _arena(_gear("weapon", 1118))
	var bad := []
	var n := 0
	for r in XDB.table("Skills") + XDB.table("Items"):  # 全部治疗招：开关两边逐位相同
		if not r is Dictionary or not r.get("damage") is Dictionary or int(r.damage.type) != 3:
			continue
		n += 1
		var v := []
		for on in [true, false]:
			XTianqiCombat.FLAT_HEAL = on
			v.append(XDamage.calculate(r, arena.actors[0], arena.actors[1], {"variance": false, "vars": arena.vars(), "tianqi_logic": arena, "rawValue": -1234.5}).value)
		if v[0] != v[1]:
			bad.append(int(r.id))
	XTianqiCombat.FLAT_HEAL = true
	_check("west.all_heals", n > 100 and bad.is_empty(), [n, bad])
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1034_flat_heal", "passed": passed, "total": checks}))
	get_tree().quit.call_deferred(0 if passed == checks else 1)
