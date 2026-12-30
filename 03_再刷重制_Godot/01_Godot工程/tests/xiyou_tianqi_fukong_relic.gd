extends Node
## T918 芙空「天赫龙核」（三形态）、咩咩子「万龙头骨」专项（设计 v0.2 第 2.1、3.1 节）：
## 1) 入队自带、绑定、穿上；能升级、喂养；不能卖、不能喂掉；西游档没有这四件；
## 2) 五条联动：开战龙气、坠星俯冲、黑脉引爆（每 2 回合 1 次、多目标只给引爆最多的）、开战棘刺、棘王每场首次剥落；
##    共生吸气、彗星终焉不算引爆；PER_BATTLE 退法每场 1 次；换形态后只剩新的那条；
## 3) 换形态后实例号、等级、经验、浸染词条、宝珠、锁定不变，存读档后仍一样。

const A := preload("res://modes/xiyou/core/tianqi_fukong_alien.gd")
const R := preload("res://modes/xiyou/core/tianqi_fukong_red.gd")
const MM := preload("res://modes/xiyou/core/tianqi_miemiezi.gd")
const L := preload("res://modes/xiyou/core/tianqi_fukong_relic.gd")
const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const KEEP := ["instanceId", "level", "exp", "jinran", "augmentSlotItems", "augmentSlotTypes", "augmentSlotEnable", "traits", "params"]

var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _run() -> void:
	XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
	XMessageBox.auto = true
	seed(918)
	XTianqiFukong.clear_cache()
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	_test_bind()
	_test_form_keep()
	_test_core_link()
	_test_star_link()
	_test_vein_link()
	_test_skull_link()
	_test_caster_down()
	_test_helper_swap()
	_test_xiyou()
	XTianqiPlaceholders.unlock_override = {}
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 工具 ----

func _join(s: XState, id: int) -> void:
	XTianqi._joining = true
	s.add_actor(id)
	XTianqi._joining = false
	XTianqi.wear_left(s, id)


func _state() -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	s.party.clear()
	s.battle_slots.clear()
	_join(s, 181)
	_join(s, 182)
	return s


func _reload(s: XState) -> XState:
	var t := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState.current = t
	J.after_load(t)
	return t


func _worn(s: XState, id: int) -> Variant:
	var it = J.bound_item(s, id)
	return it if it != null and s.actor(id).raw_equip_list().any(func(e): return is_same(e, it)) else null


func _js(v) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)), "", true)


func _keep(item) -> String:
	var d := {}
	for k in KEEP:
		d[k] = item.get(k)
	return _js(d)


var _troops := {}


func _troop(s: XState, least: int) -> int:
	if not _troops.has(least):
		_troops[least] = 2
		for tid in range(2, 200):
			var l := XBattleLogic.new()
			l.elite_roll = 100.0
			l.setup(tid, s)
			var n: int = l.enemies.size()
			l.end_battle()
			if n >= least:
				_troops[least] = tid
				break
	return _troops[least]


## 只让 id 上场；敌人血量加厚，免得被打死
func _battle(s: XState, id: int, enemies := 3) -> XBattleLogic:
	s.party.clear()
	s.battle_slots.clear()
	_join(s, id)
	var logic := XBattleLogic.new()
	logic.elite_roll = 100.0
	logic.setup(_troop(s, enemies), s)
	for e in logic.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
	_turn(logic, 1)
	return logic


## 换到第 n 回合，冷却清空、满血满蓝
func _turn(logic: XBattleLogic, n: int) -> void:
	logic.turn = n
	logic._acted = {}
	logic.current_order = []
	for a in logic.actors:
		a.cooldowns.clear()
		if a.state_ids.has(1):
			logic._state_remove(a, 1)
		a.hp = a.mhp
		a.mp = a.mmp


func _sk(id: int) -> Dictionary:
	return XDB.rec("Skills", id)


func _set_route(s: XState, route: String, level := 65) -> void:
	var a := s.actor(181)
	a.change_level(level)
	XTianqiFukong.set_fukong_route(a, route)
	L.set_form(J.bound_item(s, 181), route)


# ---- 1. 绑定 ----

func _test_bind() -> void:
	var s := _state()
	for pair in [[181, L.CORE, "天赫龙核"], [182, L.SKULL, "万龙头骨"]]:
		var it = _worn(s, pair[0])
		check("bind_worn_%d" % pair[0], it != null and int(it.base) == pair[1] and str(it.name) == pair[2] and J.is_benming(s, it) and it.get(J.FIELD) is Dictionary, it)
		if it == null:
			continue
		check("bind_no_sell_%d" % pair[0], not XItemMarks.can_sell(it) and XSafeSell.reason(s, it) == "本命", XSafeSell.reason(s, it))
		XItemMarks.sell(s, it)
		check("bind_sell_backstop_%d" % pair[0], _worn(s, pair[0]) != null)
		check("bind_icon_%d" % pair[0], XUI.icon_texture(int(it.iconIndex)) != null, it.iconIndex)
		var lv := XMagicWeapon.level_of(it)
		var atk := float(s.actor(pair[0]).atk)
		XMagicWeapon.gain_exp(it, 200000.0, s.actor(pair[0]))
		s.actor(pair[0]).param_refresh()
		check("bind_level_up_%d" % pair[0], XMagicWeapon.level_of(it) > lv and float(s.actor(pair[0]).atk) > atk, [lv, XMagicWeapon.level_of(it), atk, s.actor(pair[0]).atk])
	var core: Dictionary = J.bound_item(s, 181)
	var skull: Dictionary = J.bound_item(s, 182)
	core.level = 1
	skull.level = 1
	check("bind_no_feed", XFabaoFeed.reason(s, core, skull) == "本命法宝不可喂入" and XFabaoFeed.reason(s, skull, core) == "本命法宝不可喂入", XFabaoFeed.reason(s, core, skull))
	s.gain_gear("armor", 2, 1)
	var food: Dictionary = s.gear[s.gear.size() - 1]
	var fed := XFabaoFeed.feed(s, core, [food], s.actor(181))
	check("bind_can_feed", int(fed.used) == 1 and int(fed.exp) > 0, fed)
	var t := _reload(s)
	check("bind_reload", _js(J.bound_item(t, 181)) == _js(core) and _js(J.bound_item(t, 182)) == _js(skull) and _worn(t, 181) != null and _worn(t, 182) != null)


# ---- 2. 换形态 ----

func _test_form_keep() -> void:
	for route in ["red", "alien"]:
		var s := _state()
		var a := s.actor(181)
		var it: Dictionary = J.bound_item(s, 181)
		it.level = 37
		it.exp = 123
		XOrbs.ensure(it)
		var slots: Array = it.get("augmentSlotItems", [])
		if not slots.is_empty():
			slots[0] = 1  # 只看这一格会不会被换形态动到
		XItemMarks.toggle_lock(s, it)
		var keep := _keep(it)
		var to: int = L.FORM_OF_ROUTE[route]
		check("form_change_" + route, L.set_form(it, route) and int(it.base) == to and str(it.name).contains(L.NAMES[to]) and int(it.iconIndex) == L.icon(L.ICONS[to]), [it.base, it.name])
		check("form_keep_" + route, _keep(it) == keep and XItemMarks.is_locked(s, it), [keep, _keep(it)])
		check("form_still_bound_" + route, _worn(s, 181) != null and is_same(_worn(s, 181), it) and J.is_benming(s, it) and not XItemMarks.can_sell(it) and J._is_legal(181, it))
		check("form_note_" + route, str(it.note).contains(L.effect_text(to)) and not str(it.note).contains(L.effect_text(L.CORE)), it.note)
		check("form_again_" + route, not L.set_form(it, route) and not L.set_form(it, "nope") and not L.set_form(J.bound_item(s, 182), route))
		a.param_refresh()
		var t := _reload(s)
		var it2 = _worn(t, 181)
		check("form_reload_" + route, it2 != null and _js(it2) == _js(it) and _keep(it2) == keep and L.wears(t.actor(181), to) and XItemMarks.is_locked(t, it2))
	# 棘王：只换图标和卡面
	var k := _state()
	var sk: Dictionary = J.bound_item(k, 182)
	k.actor(182).change_level(50)
	sk.level = 21
	var kept := _keep(sk)
	XTianqiFukong.set_miemiezi_king(k.actor(182), true)
	check("skull_king_look", int(sk.base) == L.SKULL and int(sk.iconIndex) == L.icon(L.ICON_SKULL_KING) and str(sk.note).contains(L.effect_text(L.SKULL, true)) and _keep(sk) == kept, [sk.iconIndex, sk.note])
	var kt := _reload(k)
	check("skull_king_reload", _worn(kt, 182) != null and _js(J.bound_item(kt, 182)) == _js(sk))
	# 图标、卡面和实战形态同一个判断：已进阶但不到 50 级按平时算，升回来再换（T918 复核 P3-2）
	for row in [[49, false], [50, true], [30, false], [65, true]]:
		kt.actor(182).change_level(row[0])
		var it182: Dictionary = J.bound_item(kt, 182)
		var rec := XDB.rec("Armors", L.SKULL)
		check("skull_level_%d" % row[0], MM.is_king(kt.actor(182)) == row[1] and MM.is_king_now(kt) == row[1]
			and int(it182.iconIndex) == L.icon(L.ICON_SKULL_KING if row[1] else L.ICONS[L.SKULL]) and int(rec.iconIndex) == int(it182.iconIndex)
			and str(it182.note).contains(L.effect_text(L.SKULL, row[1])) and _keep(it182) == kept, [it182.iconIndex, rec.iconIndex])
	XTianqiFukong.set_miemiezi_king(kt.actor(182), false)
	check("skull_back_look", int(J.bound_item(kt, 182).iconIndex) == L.icon(L.ICONS[L.SKULL]) and str(J.bound_item(kt, 182).note).contains(L.effect_text(L.SKULL)))


# ---- 3. 联动 ----

func _test_core_link() -> void:
	var s := _state()
	_set_route(s, "base", 20)
	var logic := _battle(s, 181)
	var a: XActor = logic.actors[0]
	check("core_start_qi_1", XTianqiFukong.qi(a) == 1 and a.state_ids.has(XTianqiFukong.ST_QI_1), [XTianqiFukong.qi(a), a.state_ids])
	logic.end_battle()
	logic = _battle(s, 181)
	check("core_every_battle", XTianqiFukong.qi(logic.actors[0]) == 1, XTianqiFukong.qi(logic.actors[0]))
	logic.end_battle()
	# 脱下来就没有
	var it: Dictionary = J.bound_item(s, 181)
	var slot: int = a.equips.find(it)
	XEquipment.change(s, a, slot, null)
	var l2 := XBattleLogic.new()
	l2.elite_roll = 100.0
	l2.setup(_troop(s, 3), s)
	check("core_unworn_0", not L.wears(a, L.CORE) and XTianqiFukong.qi(a) == 0, XTianqiFukong.qi(a))
	l2.end_battle()


## 每回合放一次俯冲，返回每次放完的龙气
func _dives(logic: XBattleLogic, turns: Array) -> Array:
	var a: XActor = logic.actors[0]
	var out := []
	for t in turns:
		_turn(logic, t)
		XTianqiFukong.set_qi(logic, a, 0)
		R.enter_airborne(logic, a)
		logic.act(a, _sk(R.DIVE), logic.enemies[0])
		out.append(XTianqiFukong.qi(a))
	return out


func _test_star_link() -> void:
	var s := _state()
	_set_route(s, "red")
	var logic := _battle(s, 181)
	check("star_no_core_qi", XTianqiFukong.qi(logic.actors[0]) == 0, XTianqiFukong.qi(logic.actors[0]))
	var got := _dives(logic, [1, 2, 3, 4, 5])
	check("star_every_2_turns", got == [1, 0, 1, 0, 1], got)
	logic.end_battle()
	logic = _battle(s, 181)
	got = _dives(logic, [1])
	check("star_new_battle_resets", got == [1], got)
	logic.end_battle()
	L.PER_BATTLE = true
	logic = _battle(s, 181)
	got = _dives(logic, [1, 2, 3, 4])
	check("star_per_battle", got == [1, 0, 0, 0] and L.effect_text(L.CORE_STAR).contains("每场限 1 次"), got)
	logic.end_battle()
	L.PER_BATTLE = false


## 按 layers 摆好侵蚀后放一次脉冲横扫，返回放完各敌人的层数
func _sweep(logic: XBattleLogic, turn: int, layers: Array) -> Array:
	var a: XActor = logic.actors[0]
	_turn(logic, turn)
	A.clear_all_erosion(logic)
	for i in layers.size():
		A.set_erosion(logic, logic.enemies[i], layers[i], a)
	logic.act(a, _sk(A.PULSE_SWEEP), logic.enemies[0])
	return logic.enemies.slice(0, 3).map(func(e): return A.erosion(e))


func _test_vein_link() -> void:
	var s := _state()
	_set_route(s, "alien")
	var logic := _battle(s, 181)
	var a: XActor = logic.actors[0]
	check("vein_no_core_qi", XTianqiFukong.qi(a) == 0)
	# 横扫先给每个目标挂 1 层再各引爆至多 2 层：0/5/0 层 → 引爆 1/2/1，剩 0/3/0；残留只给引爆最多的第二个
	var got := _sweep(logic, 1, [0, 5, 0])
	check("vein_most_detonated_only", got == [0, 4, 0], got)
	got = _sweep(logic, 2, [0, 5, 0])
	check("vein_cd_turn2", got == [0, 3, 0], got)
	got = _sweep(logic, 3, [1, 1, 1])
	check("vein_tie_first", got == [1, 0, 0], got)
	logic.end_battle()
	# 共生吸气、彗星终焉不算引爆：清掉的不残留，也不占这 2 回合的次数
	logic = _battle(s, 181)
	a = logic.actors[0]
	A.clear_all_erosion(logic)
	for e in logic.enemies:
		A.set_erosion(logic, e, 3, a)
	logic.act(a, _sk(A.SYMBIOSIS), a)
	check("vein_not_symbiosis", A.total_erosion(logic) == 0 and A.is_pulse(a) and not XTianqiFukong.temp(a).has("relic_turn"), A.total_erosion(logic))
	a.cooldowns.clear()
	a.mp = a.mmp
	for e in logic.enemies:
		A.set_erosion(logic, e, 3, a)
	logic.act(a, _sk(A.FINALE), logic.enemies[0])
	check("vein_not_finale", A.total_erosion(logic) == 0 and not XTianqiFukong.temp(a).has("relic_turn"), logic.enemies.map(func(e): return A.erosion(e)))
	got = _sweep(logic, 1, [0, 5, 0])
	check("vein_quota_untouched", got == [0, 4, 0], got)
	logic.end_battle()
	L.PER_BATTLE = true
	logic = _battle(s, 181)
	got = [_sweep(logic, 1, [5, 0, 0])[0], _sweep(logic, 3, [5, 0, 0])[0], _sweep(logic, 5, [5, 0, 0])[0]]
	check("vein_per_battle", got == [4, 3, 3], got)
	logic.end_battle()
	L.PER_BATTLE = false


func _test_skull_link() -> void:
	var s := _state()
	s.actor(182).change_level(40)
	var logic := _battle(s, 182)
	var m: XActor = logic.actors[0]
	check("skull_start_spikes_4", MM.spikes(m) == MM.PRESSURE_START + 2 and m.state_ids.has(MM.ST_WHITE_1 + 3) and not MM.is_black(m), [MM.spikes(m), m.state_ids])
	logic.end_battle()
	s.actor(182).change_level(60)
	XTianqiFukong.set_miemiezi_king(s.actor(182), true)
	for round_no in 2:  # 每场都有一次
		logic = _battle(s, 182)
		m = logic.actors[0]
		var start: int = MM.diamond(m)
		logic.act(m, _sk(MM.MM_KING_SLASH), logic.enemies[0])
		var first: int = MM.diamond(m)
		_turn(logic, 1)
		logic.act(m, _sk(MM.MM_KING_SLASH), logic.enemies[0])
		check("skull_king_first_strip_%d" % round_no, [start, first, MM.diamond(m), MM.spikes(m)] == [5, 5, 4, 0], [start, first, MM.diamond(m), MM.spikes(m)])
		logic.end_battle()
	logic = _battle(s, 182)
	m = logic.actors[0]
	logic.act(m, _sk(MM.MM_KING_NEEDLES), logic.enemies[0])
	check("skull_king_needles", MM.diamond(m) == 5 - MM.NEEDLES_STRIP + 1, MM.diamond(m))
	logic.end_battle()


# ---- 3b. T918 复核：施放者倒下、助力位换上场、战报 ----

## 施放者已倒下：不给层、不占次数、不出战报；活着时出定稿战报
func _test_caster_down() -> void:
	var s := _state()
	_set_route(s, "red")
	var logic := _battle(s, 181)
	var a: XActor = logic.actors[0]
	a.hp = 0
	check("star_down_nothing", L.after_dive(logic, a).is_empty() and XTianqiFukong.qi(a) == 0 and not XTianqiFukong.temp(a).has("relic_turn"), XTianqiFukong.qi(a))
	a.hp = a.mhp
	var said := L.after_dive(logic, a)
	check("star_text", XTianqiFukong.qi(a) == 1 and said.map(func(x): return x.text) == ["「天赫龙核·坠星」回燃，%s 龙气 +1！" % a.display_name()], said)
	logic.end_battle()
	s = _state()
	_set_route(s, "alien")
	logic = _battle(s, 181)
	a = logic.actors[0]
	A.clear_all_erosion(logic)
	var e = logic.enemies[0]
	a.hp = 0
	check("vein_down_nothing", L.after_detonate(logic, a, [[e, 2]]).is_empty() and A.erosion(e) == 0 and not XTianqiFukong.temp(a).has("relic_turn"), A.erosion(e))
	a.hp = a.mhp
	said = L.after_detonate(logic, a, [[e, 2]])
	check("vein_text", A.erosion(e) == 1 and said.map(func(x): return x.text) == ["「天赫龙核·黑脉」搏动，%s 残留 1 层「侵蚀」！" % e.display_name()], said)
	logic.end_battle()
	s = _state()
	s.actor(182).change_level(60)
	XTianqiFukong.set_miemiezi_king(s.actor(182), true)
	logic = _battle(s, 182)
	var m: XActor = logic.actors[0]
	MM.set_diamond(logic, m, 3)
	m.hp = 0
	check("skull_down_nothing", L.after_strip(logic, m).is_empty() and MM.diamond(m) == 3 and not bool(MM.temp(m).get("skull_used", false)), MM.diamond(m))
	m.hp = m.mhp
	said = L.after_strip(logic, m)
	check("skull_text", MM.diamond(m) == 4 and said.map(func(x): return x.text) == ["「万龙头骨」震鸣，%s 长回 1 层「金刚棘」！" % m.display_name()], said)
	logic.end_battle()


## 证道：助力位的超强者换上场补一次开战层数；换下再换上、倒下复活不再给
func _test_helper_swap() -> void:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	for row in [["qi", 181, false, 20, 1], ["spikes", 182, false, 40, 4], ["diamond", 182, true, 60, 5]]:
		var s := XTianqi.start_new_game(3, "zhengdao", [w[0], w[1], w[2]])
		XTianqi.take_pending()
		XState.current = s
		s.party.clear()
		s.battle_slots.clear()
		for id in [w[0], w[1], w[2], row[1]]:
			_join(s, id)
		var h := s.actor(row[1])
		h.change_level(row[3])
		if row[2]:
			XTianqiFukong.set_miemiezi_king(h, true)
		for i in s.battle_slots.size():
			s.set_battle_slot(i, w[i] if i < 3 else 0)
		s.set_battle_slot(XTianqi.HELPER_SLOT, row[1])
		var logic := XBattleLogic.new()
		logic.elite_roll = 100.0
		logic.setup(_troop(s, 3), s)
		var n := func() -> int: return XTianqiFukong.qi(h) if row[0] == "qi" else (MM.diamond(h) if row[0] == "diamond" else MM.spikes(h))
		check("swap_%s_not_on_field" % row[0], s.helper() == h and not logic.actors.has(h) and n.call() == 0, n.call())
		var out: XActor = logic.actors[0]
		var states := func() -> Array: return h.state_ids.filter(func(x): return int(x) > 11500 and int(x) < 11700)
		check("swap_%s_first" % row[0], logic.tianqi_swap(out) == h and n.call() == row[4] and not states.call().is_empty(), [n.call(), h.state_ids])
		# 用掉、换下、再换上：不重复给
		if row[0] == "qi":
			XTianqiFukong.set_qi(logic, h, 0)
		elif row[0] == "diamond":
			MM.set_diamond(logic, h, 1)
		else:
			MM.temp(h).spikes = 1
		var left: int = n.call()
		logic.tianqi_swap(h)
		logic.tianqi_swap(out)
		check("swap_%s_again" % row[0], logic.actors.has(h) and n.call() == left, n.call())
		# 倒下再站起来、再换一轮：还是不给
		h.hp = 0
		XTianqiFukong.on_death(h)
		left = n.call()
		h.hp = h.mhp
		logic.tianqi_swap(h)
		logic.tianqi_swap(out)
		check("swap_%s_after_revive" % row[0], logic.actors.has(h) and n.call() == left, [left, n.call()])
		logic.end_battle()
		# 下一场照样有一次；开战就在场上的换下换上也只那一份
		logic = XBattleLogic.new()
		logic.elite_roll = 100.0
		logic.setup(_troop(s, 3), s)
		var on_field := logic.actors.has(h)
		if not on_field:
			logic.tianqi_swap(logic.actors[0])
		check("swap_%s_next_battle" % row[0], n.call() == row[4], [on_field, n.call()])
		logic.end_battle()
	var s2 := _state()
	s2.actor(181).change_level(20)
	var l2 := _battle(s2, 181)
	XTianqiFukong.set_qi(l2, l2.actors[0], 0)
	XTianqiFukong.entered(l2, l2.actors[0])
	check("swap_starter_no_more", XTianqiFukong.qi(l2.actors[0]) == 0)
	l2.end_battle()


# ---- 4. 西游档 ----

func _test_xiyou() -> void:
	XState.current = XState.new()
	var bad := L.ARMORS.filter(func(id): return L.has_armor(id) or not XDB.rec("Armors", id).is_empty())
	check("xiyou_no_records", bad.is_empty(), bad)
