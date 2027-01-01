extends Node
## T915 轮回者·里德（183）专项：名单与隐藏、习得、六道每道效果、轮回、定／转、不吃普攻加成、类别、转世、四小强、
## 初心、进阶与必中、六道木剑联动、神环状态接口与事件、智能选招、起手道存读档、收场清空、西游档不受影响。
## 返修（小A 复核）：助力位换上场、被队友救起、再次释放与各种收尾里倒下，都走真的换人／放技能／行动流程。

var passed := 0
var total := 0


## 定死的随机流：按用途给数，数组就一次取一个（取完用默认）
class FixStream extends XRandomStream:
	var floats := {}
	func next_float(reason: String, _event_key := "") -> float:
		draws += 1
		var v = floats.get(reason, 0.5)
		if v is Array:
			return float(v.pop_front()) if not v.is_empty() else 0.99
		return float(v)


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", JSON.stringify(detail))


func near(a: float, b: float, tol := 0.02) -> bool:
	return absf(a - b) <= tol * maxf(1.0, absf(b))


func _run() -> void:
	var saved := XState.current
	_roster()
	XTianqiPlaceholders.unlock_override = {183: true}
	_opened_roster()
	_daos()
	_hold_turn()
	_not_attack()
	_rebirth()
	_swap_in()
	_ally_revive()
	_recast_end()
	_late_end()
	_mirror_rebirth_icon()
	_brief()
	_four()
	_novice_sure()
	_wheel_api()
	_ai()
	_save()
	_sword_fabao()
	await _resolve_page()
	_xiyou()
	XTianqiPlaceholders.unlock_override = {}
	XState.current = saved
	print("TEST_RESULT=", JSON.stringify({"name": "xiyou_tianqi_reid", "passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _state() -> XState:
	var s := XTianqi.start_new_game(3, "lianyu", [8, 9, 10])
	XTianqi.take_pending()
	XState.current = s
	return s


func _logic(ids: Array, level := 60, sword := false, troop := 2) -> XBattleLogic:
	var s := _state()
	s.party.clear()
	s.battle_slots.clear()
	for id in ids:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
		var a := s.actor(int(id))
		if level > int(a.level):
			a.change_level(level)
		if int(id) == 183 and not sword:
			for i in a.equips.size():
				if a.equips[i] is Dictionary and int(a.equips[i].get("base", 0)) == XTianqiReid.ARMOR:
					a.equips[i] = null
			a.refresh_passive()
		a.recover_all()
	var l := XBattleLogic.new()
	l.elite_roll = 100.0
	l.setup(troop, s)
	for e in l.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
	return l


func _reid(l: XBattleLogic) -> XActor:
	for a in l.actors:
		if a is XActor and int(a.actor_id) == 183:
			return a
	return null


func _hit(l: XBattleLogic, a: XActor) -> Array:
	return l.act(a, XTianqiReid.command_attack(l, a), l.alive(l.enemies)[0])


func _types(logs: Array, t: String) -> Array:
	return logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == t)


func _put(a: XActor, pos: int, n := 0) -> void:
	var d := XTianqiReid.data(a)
	d.pos = pos
	d.steps = 0
	d.layers = n
	d.walked = []
	d.hold = false


func _roster() -> void:
	XTianqiPlaceholders.unlock_override = {}
	var s := _state()
	check("locked_hidden", XTianqiPlaceholders.hidden(183) and XTianqiSkills.tier_of(183) == "" and not XTianqiSkills.ids(XTier.SUPER).has(183))
	check("locked_pool", not XTianqi.pool("lianyu").get(XTier.SUPER, []).has(183))
	s.add_actor(183)
	check("locked_no_join", not s.party.has(183), s.party)
	check("locked_no_sword", XDB.rec("Armors", 8002).is_empty(), XDB.rec("Armors", 8002).get("name"))


func _opened_roster() -> void:
	XState.current = null
	var with_super := []
	for key in XTianqi.DIFFICULTIES.map(func(d): return d.key if d is Dictionary else d):
		var allow: bool = XTianqi.difficulty(str(key)).get("pool", []).has(XTier.SUPER)
		check("pool_" + str(key), XTianqi.pool(str(key)).get(XTier.SUPER, []).has(183) == allow, allow)
		if allow:
			with_super.append(key)
	check("pool_some", with_super.size() > 0 and with_super.size() < 5, with_super)
	var s := _state()
	XTianqi._joining = true
	s.add_actor(183)
	XTianqi._joining = false
	check("open_join", s.party.has(183))
	var a := s.actor(183)
	check("identity", str(a.data().name) == "轮回者·里德" and a.class_id == 181 and XTianqiSkills.battle_tier(183) == XTier.SUPER, [a.data().name, a.class_id])
	check("other_reid", int(s.actor(11).class_id) == 11 and XTianqiSkills.tier_of(11) != XTier.SUPER)
	check("sword_on_join", XTianqiReid.wears_sword(a), a.equips)
	for row in [[1, [11701, 11710]], [10, [11708]], [20, [11711]], [30, [11709]], [50, [11712, 11713]]]:
		if row[0] > 1:
			check("not_before_%d" % row[0], row[1].all(func(i): return not a.skill_ids.has(i)))
			a.change_level(row[0])
		check("learn_%d" % row[0], row[1].all(func(i): return a.skill_ids.has(i)), a.skill_ids)
	check("no_old_skills", not a.skill_ids.has(4410) and not a.skill_ids.has(33), a.skill_ids)
	_cards()
	_book_six(s, a)


## 说明卡（两套界面同一份行）：六道按人→天正着排、轮转说明在末行、只有当前那一道带「▶」；写的倍率跟系数对得上
func _cards() -> void:
	var names := ["人道", "畜生道", "饿鬼道", "修罗道", "地狱道", "天道", "天道（3 层轮回）"]
	for i in 7:
		var id: int = 11701 + i
		var sk := XDB.rec("Skills", id)
		var lines := []
		for sec in XHelpCard.skin_card_data(XHelpCard.content(sk, "skill"), sk).sections:
			if str(sec.tag) == "skill_kv":  # T893 名目面板：定稿整段行原样摆（verbatim）
				lines = sec.kv_rows.filter(func(r): return bool(r.get("verbatim", false))).map(func(r): return str(r.text))
		# T915 复核定稿：七道一道一行，末行是轮转说明（名目「轮转」，正文不带名目字样）
		var ok := lines.size() == 8 and not str(lines[7]).begins_with("▶") and str(lines[7]).contains("走满 6 格")
		for k in mini(lines.size(), 7):
			ok = ok and str(lines[k]).begins_with(("▶ " if k == i else "") + names[k] + "：")
		check("card_order_%d" % id, ok, lines)
		if ok:
			var dmg: Dictionary = XTianqiSkills.spec(id).damage
			check("card_coef_%d" % id, str(lines[i]).contains("物攻 ×%d" % int(dmg.coef)) and (not dmg.has("sub_coef") or str(lines[i]).contains("其余每段 ×%d" % int(dmg.sub_coef))), [lines[i], dmg])
	check("coefs", range(11701, 11708).map(func(i): return [int(XTianqiSkills.spec(i).damage.coef), int(XTianqiSkills.spec(i).damage.get("sub_coef", 0))]) == [[2, 0], [1, 0], [2, 0], [2, 0], [2, 1], [4, 0], [4, 2]])


## 六维读占位段那一行（只给开放了的；这时只开放里德，181、182 照旧全 C）；图鉴技能栏有内容，学招没有重复
func _book_six(s: XState, a: XActor) -> void:
	check("six_dim", XTianqiSixDim.of_actor(183) == {"output": "S", "survive": "B", "speed": "C", "wit": "B", "resolve": "A", "support": "B"}, XTianqiSixDim.of_actor(183))
	check("six_dim_others", XTianqiSixDim.of_actor(181) == XTianqiSixDim.neutral() and XTianqiSixDim.of_actor(182) == XTianqiSixDim.neutral())
	var base := XActorBook.book_skills(183, true).map(func(k): return int(k.id))
	var full := XActorBook.book_skills(183, false).map(func(k): return int(k.id))
	base.sort()
	full.sort()
	check("book_base", base == [11701, 11708, 11709, 11710, 11711, 11712, 11713], base)
	check("book_full", full == [11701, 11708, 11709, 11710, 11711, 11712, 11713, 11714], full)
	check("book_known", XActorBook.known_skill_ids(183).has(11701))
	var uniq := {}
	for id in a.skill_ids:
		uniq[int(id)] = true
	check("learn_once", uniq.size() == a.skill_ids.size(), a.skill_ids)
	XTianqiPlaceholders.unlock_override = {}
	check("closed_book_six", XTianqiSixDim.of_actor(183) == XTianqiSixDim.neutral() and XTianqiReid.book_learn(183).is_empty())
	check("closed_note", XTianqiActorNotes.lines_of(183).is_empty())
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}   # T1017：芙空、咩咩子开放后也读占位段，不再是全 C、控制抗性 0
	check("six_dim_open", XTianqiSixDim.of_actor(181).speed == "SS" and XTianqiSixDim.of_actor(182).resolve == "A" and XTianqiSixDim.resist_pct_of(XTianqiSixDim.of_actor(182)) > 0)
	XTianqiPlaceholders.unlock_override = {183: true}
	check("open_note", XTianqiActorNotes.lines_of(183).size() == 2, XTianqiActorNotes.lines_of(183))
	check("book_other", XTianqiReid.book_learn(11).is_empty() and s != null)


func _daos() -> void:
	var l := _logic([183, 13])
	var a := _reid(l)
	var foe: XBattler = l.enemies[0]
	check("start_human", XTianqiReid.current_id(a) == 11701 and a.state_ids.has(11701))
	a.tp = 0
	var seen := []
	var dmg := {}
	for i in 6:
		var id := XTianqiReid.current_id(a)
		seen.append(id)
		a.hp = a.mhp * 0.5
		l.actors[1].hp = l.actors[1].mhp * 0.5
		foe.hp = foe.mhp
		var tp0 := float(a.tp)
		var hp0 := float(a.hp)
		var ally0 := float(l.actors[1].hp)
		var logs := _hit(l, a)
		var hits := _types(logs, "hit").filter(func(x): return is_same(x.get("target"), foe) and not x.get("missed", false))
		dmg[id] = [foe.mhp - foe.hp, hits.size()]
		match i:
			0: check("human_tp", near(a.tp - tp0, 10.0, 0.5) or a.tp >= a.max_tp(), [tp0, a.tp])
			1: check("beast_tp", a.tp - tp0 >= 19.0 or a.tp >= a.max_tp(), [tp0, a.tp])
			2: check("hungry_drain", a.hp > hp0 or hits.is_empty(), [hp0, a.hp])
			3: check("asura_crit", hits.all(func(x): return bool(x.get("critical", false))), hits.map(func(x): return x.get("critical")))
			4: check("hell_burn", foe.state_ids.has(11711) or hits.is_empty(), foe.state_ids)
			5: check("heaven_heal", near(l.actors[1].hp - ally0, floorf(l.actors[1].mhp * 0.1), 0.02) and a.hp > hp0, [ally0, l.actors[1].hp, l.actors[1].mhp])
	check("order", seen == [11701, 11702, 11703, 11704, 11705, 11706], seen)
	check("one_layer", XTianqiReid.layers(a) == 1 and XTianqiReid.current_id(a) == 11701 and a.state_ids.has(11707), XTianqiReid.wheel(a))
	check("hit_counts", [11701, 11702, 11703, 11704, 11705, 11706].map(func(i): return dmg[i][1]) == [1, 2, 1, 2, 2, 3], dmg)
	for i in 18:
		_hit(l, a)
		a.hp = a.mhp
	check("cap_three", XTianqiReid.layers(a) == 3 and a.state_ids.has(11709) and not a.state_ids.has(11707), XTianqiReid.wheel(a))
	_put(a, 5, 3)
	check("heaven_all", XTianqiReid.current_id(a) == 11707 and int(XDB.rec("Skills", 11707).scope) == 2 and XTianqiSkills.splits(XDB.rec("Skills", 11707)))
	_put(a, 0, 0)
	var sk := XDB.rec("Skills", 11704)
	var v0 := XTianqiSkills.formula(a, foe, sk)
	_put(a, 0, 3)
	check("samsara_not_capped", near(XTianqiSkills.formula(a, foe, sk), v0 * 1.3, 0.001), [v0, XTianqiSkills.formula(a, foe, sk)])
	check("samsara_only_dao", XTianqiReid.samsara_mult(a, 1) == 1.0 and XTianqiReid.samsara_mult(a, 11707) > 1.29)
	var types := {11701: "常规", 11702: "常规", 11703: "常规", 11704: "爆发", 11705: "爆发", 11706: "大招", 11707: "大招"}
	check("kind_by_dao", types.keys().all(func(i): return str(XTianqiSkillLevel.type_of(a, i)).begins_with(types[i])), types.keys().map(func(i): return XTianqiSkillLevel.type_of(a, i)))
	check("one_level_group", types.keys().all(func(i): return XTianqiSkillLevel.root(a, i) == 11701))
	l.end_battle(0)
	check("clean_after", XTianqiReid._d.is_empty() and not range(11701, 11711).any(func(i): return a.state_ids.has(i)), a.state_ids)


func _hold_turn() -> void:
	var l := _logic([183, 13])
	var a := _reid(l)
	var hold := XDB.rec("Skills", 11708)
	var turn := XDB.rec("Skills", 11709)
	check("listed_battle", l.battle_skills(a).map(func(s): return int(s.id)).filter(func(i): return i >= 11701 and i <= 11714) == [11708, 11709], l.battle_skills(a).map(func(s): return int(s.id)))
	_put(a, 5)
	l.current_order.erase(a)
	l.act(a, hold, a)
	check("hold_free", l.current_order.size() > 0 and is_same(l.current_order[0], a) and a.state_ids.has(11710))
	check("hold_once", not l.can_use(a, hold))
	a.cooldowns.clear()
	check("hold_once_turn_even_no_cd", not l.can_use(a, hold))
	var ally: XBattler = l.actors[1]
	ally.hp = ally.mhp * 0.3
	var h0 := float(ally.hp)
	_hit(l, a)
	var h1 := float(ally.hp)
	check("hold_stay", XTianqiReid.current_id(a) == 11706 and int(XTianqiReid.data(a).steps) == 0 and h1 > h0)
	a.cooldowns.clear()
	check("hold_still_once_after_hit", not l.can_use(a, hold))
	_hit(l, a)
	check("hold_two_heals_one_step", ally.hp > h1 and int(XTianqiReid.data(a).steps) == 1 and int(XTianqiReid.data(a).pos) == 0, XTianqiReid.wheel(a))
	_put(a, 5)
	ally.hp = ally.mhp * 0.3
	h0 = float(ally.hp)
	var e0 := float(l.enemies[0].hp)
	var logs := l.act(a, turn, a)
	check("turn_skips_heaven", int(XTianqiReid.data(a).pos) == 0 and int(XTianqiReid.data(a).steps) == 1 and ally.hp == h0 and l.enemies[0].hp == e0)
	check("turn_event", _types(logs, "reid_dao").size() == 1 and bool(_types(logs, "reid_dao")[0].skipped) and int(_types(logs, "reid_dao")[0].dao) == 5)
	a.cooldowns.clear()
	check("turn_no_chain", not l.can_use(a, turn))
	l.turn += 1
	check("next_turn_ok", l.can_use(a, turn) and l.can_use(a, hold))
	l.act(a, turn, a)
	check("turn_cooldown", a.cooldown_left(11709) >= 3, a.cooldown_left(11709))
	_put(a, 2)
	XTianqiReid.data(a).steps = 5
	l.turn += 1
	a.cooldowns.clear()
	l.act(a, turn, a)
	check("turn_completes_round", XTianqiReid.layers(a) == 1 and int(XTianqiReid.data(a).pos) == 3)


func _not_attack() -> void:
	var l := _logic([183, 13])
	var a := _reid(l)
	check("attack_id_plain", a.attack_skill_id() == 1 and int(a.attack_skill().id) == 1)
	for i in range(11701, 11708):
		var sk := XDB.rec("Skills", i)
		check("no_attack_state_%d" % i, not (sk.effects as Array).any(func(e): return int(e.code) == 21 and int(e.dataId) == 0), sk.effects)
		check("no_cost_%d" % i, l.skill_cost(a, sk).mp == 0 and l.skill_cost(a, sk).tp == 0 and l.can_use(a, sk))
	# 攻击次数 +N（特性 34）只管普攻：普攻多打，六道段数不变
	var before := {}
	for i in 6:
		_put(a, i)
		before[i] = _types(_hit(l, a), "hit").size()
	var plain0 := _types(l.act(a, XDB.rec("Skills", 1), l.enemies[0]), "hit").size()
	var base: Dictionary = XDB.rec("Classes", 181)
	var old: Array = base.traits
	base.traits = old + [{"code": 34, "dataId": 0, "value": 2.0}]
	a.refresh_passive()
	a.param_mark_dirty()
	a.param_refresh()
	var plain1 := _types(l.act(a, XDB.rec("Skills", 1), l.enemies[0]), "hit").size()
	check("plain_gains_hits", plain1 > plain0, [plain0, plain1])
	for i in 6:
		_put(a, i)
		var n := _types(_hit(l, a), "hit").size()
		check("dao_same_hits_%d" % i, n == before[i], [before[i], n])
	base.traits = old
	a.refresh_passive()
	# 普攻等级：1 号练到 10 级，六道伤害不变
	var foe: XBattler = l.enemies[0]
	var sk1 := XDB.rec("Skills", 11701)
	var lv0 := XSkillMastery.actual(a, 11701, true)
	a.mastery_levels[1] = 10
	check("attack_level_apart", XSkillMastery.actual(a, 11701, true) == lv0 and XTianqiSkillLevel.root(a, 11701) == 11701 and foe != null and not sk1.is_empty())


func _rebirth() -> void:
	var l := _logic([183])
	var a := _reid(l)
	_put(a, 3, 2)
	a.add_state(1)
	check("rebirth_pending", a.is_dead() and not l.is_lost())
	XTianqiReid.flush(l)
	check("rebirth", a.is_alive() and near(a.hp, floorf(a.mhp * 0.3)) and XTianqiReid.layers(a) == 1 and XTianqiReid.current_id(a) == 11701, XTianqiReid.wheel(a))
	a.add_state(1)
	check("rebirth_once", l.is_lost())
	XTianqiReid.flush(l)
	check("no_second", a.is_dead() and XTianqiReid.layers(a) == 0 and l.is_lost())
	l = _logic([183, 13])
	a = _reid(l)
	_put(a, 3, 0)
	a.add_state(1)
	XTianqiReid.flush(l)
	check("no_layer_no_rebirth", a.is_dead() and int(XTianqiReid.data(a).pos) == 0)
	a.remove_state(1)
	check("others_revive_ok", a.is_alive() and XTianqiReid.layers(a) == 0)
	# 禁复活照样拦
	l = _logic([183, 13])
	a = _reid(l)
	a.zhenqi.brand_realm = 6
	a.zhenqi.brand = 9000  # 烙印过 85%：本场不能被复活
	l = XBattleLogic.new()
	l.elite_roll = 100.0
	l.setup(2, XState.current)
	_put(a, 2, 3)
	a.add_state(1)
	check("blocked_setup", XTianqiBrand.blocks_revive(a), XTianqiBrand.value(a))
	XTianqiReid.flush(l)
	check("blocked_rebirth", a.is_dead() and XTianqiReid.layers(a) == 0 and not bool(XTianqiReid.data(a).reborn))
	# 真被打倒、最后一人、整回合跑完
	l = _logic([183])
	a = _reid(l)
	_put(a, 0, 1)
	for i in 30:
		if bool(XTianqiReid.data(a).reborn):
			break
		a.hp = 1.0
		l.act(l.enemies[0], XDB.rec("Skills", 1), a)
	check("killed_and_back", bool(XTianqiReid.data(a).reborn) and a.is_alive() and near(a.hp, floorf(a.mhp * 0.3)) and XTianqiReid.layers(a) == 0 and not l.is_lost(), a.hp)
	# 行动之外倒下（回合末持续伤害之类），最后一人：回合末那次结算
	l = _logic([183])
	a = _reid(l)
	_put(a, 0, 1)
	l._state_add(a, 1)
	l.end_turn()
	check("end_turn_rebirth", bool(XTianqiReid.data(a).reborn) and a.is_alive() and not l.is_lost(), [a.hp, a.state_ids])


## 证道档，里德坐助力位（出战栏第 5 格，不在场）开战
func _bench_logic() -> XBattleLogic:
	var s := XTianqi.start_new_game(3, "zhengdao", [8, 9, 10])
	XTianqi.take_pending()
	XState.current = s
	s.party.clear()
	s.battle_slots.clear()
	for id in [8, 9, 10, 13, 183]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		var a := s.actor(id)
		if int(a.level) < 60:
			a.change_level(60)
		a.recover_all()
	var l := XBattleLogic.new()
	l.elite_roll = 100.0
	l.setup(2, s)
	for e in l.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
	return l


func _icons(a: XActor) -> Array:
	return range(11701, 11711).filter(func(i): return a.state_ids.has(i))


## P1-1：从助力位换上场，轮盘、木剑的 1 层、定／转、转世都正常；每人每场只建一次，换下再换上接着用
func _swap_in() -> void:
	var l := _bench_logic()
	var a: XActor = l.state.actor(183)
	check("bench_setup", l.state.helper() == a and not l.actors.has(a) and XTianqiReid.wears_sword(a) and _icons(a).is_empty(), l.state.battle_slots)
	var out: XActor = l.actors[3]
	check("bench_swap", l.tianqi_swap(out) == a and l.actors.has(a))
	check("bench_layer", XTianqiReid.layers(a) == 1 and _icons(a) == [11701, 11707], [XTianqiReid.wheel(a), _icons(a)])
	var logs := _hit(l, a)
	check("bench_human", _types(logs, "reid_dao").size() == 1 and int(_types(logs, "reid_dao")[0].dao) == 0 and XTianqiReid.current_id(a) == 11702 and _icons(a) == [11702, 11707], [XTianqiReid.wheel(a), _icons(a)])
	var turn := XDB.rec("Skills", 11709)
	l.act(a, turn, a)
	a.cooldowns.clear()
	check("bench_turn_once", XTianqiReid.current_id(a) == 11703 and not l.can_use(a, turn) and l.can_use(a, XDB.rec("Skills", 11708)))
	# 换下：图标收起；换回来：还是饿鬼道、还是 1 层，不再给一次
	check("bench_out", l.tianqi_swap(a) == out and not l.actors.has(a) and _icons(a).is_empty(), _icons(a))
	check("bench_back", l.tianqi_swap(out) == a and XTianqiReid.current_id(a) == 11703 and XTianqiReid.layers(a) == 1 and int(XTianqiReid.data(a).steps) == 2 and _icons(a) == [11703, 11707], [XTianqiReid.wheel(a), _icons(a)])
	a.cooldowns.clear()
	check("bench_back_turn_still_once", not l.can_use(a, turn))
	# 倒下转世用掉 1 层；换下再上也不会又给一层、又能转世
	_kill(l, a)
	check("bench_rebirth", a.is_alive() and bool(XTianqiReid.data(a).reborn) and XTianqiReid.layers(a) == 0 and _icons(a) == [11701], [a.hp, XTianqiReid.wheel(a), _icons(a)])
	l.tianqi_swap(a)
	l.tianqi_swap(out)
	check("bench_no_regive", l.actors.has(a) and XTianqiReid.layers(a) == 0 and bool(XTianqiReid.data(a).reborn), XTianqiReid.wheel(a))
	l.end_battle(0)
	check("bench_clean", XTianqiReid._d.is_empty() and _icons(a).is_empty(), _icons(a))


## 让敌人用普通一击真打倒（最多打 40 下）
func _kill(l: XBattleLogic, a: XActor) -> void:
	var d := XTianqiReid.data(a)
	var had := bool(d.reborn)
	for i in 40:
		if a.is_dead() or bool(d.reborn) != had:
			return
		a.hp = 1.0
		l.act(l.enemies[0], XDB.rec("Skills", 1), a)


## P2-1：0 层倒下、转世用过后第二次倒下，被队友放复活技救起，当前道图标都在
func _ally_revive() -> void:
	var l := _logic([183, 13])
	var a := _reid(l)
	var ally: XActor = l.actors[1]
	ally.learn_skill(499)
	_put(a, 3, 0)
	_kill(l, a)
	check("revive_down", a.is_dead() and int(XTianqiReid.data(a).pos) == 0 and _icons(a).is_empty(), _icons(a))
	l.act(ally, XDB.rec("Skills", 499), a)
	check("revive_icon", a.is_alive() and _icons(a) == [11701], [a.hp, _icons(a)])
	_put(a, 4, 1)
	_kill(l, a)
	check("revive_reborn", a.is_alive() and bool(XTianqiReid.data(a).reborn))
	_put(a, 2, 2)
	_kill(l, a)
	check("revive_second_down", a.is_dead() and XTianqiReid.layers(a) == 0)
	ally.cooldowns.clear()
	l.act(ally, XDB.rec("Skills", 499), a)
	check("revive_second_icon", a.is_alive() and _icons(a) == [11701] and XTianqiReid.layers(a) == 0, [a.hp, _icons(a)])


## 身上带「再释放」词条、随机数定死的一场。counter＝每次判反击依次取的数（敌人带天马典：反击 25%）
func _recast_logic(ids: Array, counter: Array) -> XBattleLogic:
	var l := _logic(ids)
	var a := _reid(l)
	a.keep_unequippable = true
	a.equips[1] = {"kind": "armor", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3, "tianqi_affixes": [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}]}
	a.param_mark_dirty()
	a.param_refresh()
	a.recover_all()
	l.setup(2, l.state)
	for e in l.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
		if not counter.is_empty():
			l._state_add(e, 739)
	var fs := FixStream.new()
	fs.domain = "rule"
	fs.floats = {"tianqi_affix_recast": 0.0, "counter": counter, "hit": 0.0, "evade": 0.99, "reflection": 0.99}
	l.random.rule = fs
	return l


## P2-2：再次释放也吸血；再次释放时被反击打死，当场转世、不判负；没有层数才判负
func _recast_end() -> void:
	var l := _recast_logic([183, 13], [])
	var a := _reid(l)
	_put(a, 2)
	a.hp = 1.0
	var logs := _hit(l, a)
	var acts := _types(logs, "action").filter(func(x): return x.get("recast", false))
	var dealt := 0.0
	for e in l.enemies:
		dealt += e.mhp - e.hp
	var drain_want := dealt * 0.3 * 0.5  # 夹具拿掉了开局指令，没有「怪承伤减半」，T996 的 K 0.5→1.0 在这里没人抵消，打出的伤害是真局的 2 倍，回血按真局的量算
	check("recast_drain", acts.size() == 1 and _types(logs, "hit").size() == 2 and near(a.hp - 1.0, drain_want, 0.001), [acts.size(), a.hp, drain_want])
	check("recast_one_step", XTianqiReid.current_id(a) == 11704 and int(XTianqiReid.data(a).steps) == 1, XTianqiReid.wheel(a))
	for n in [1, 0]:
		l = _recast_logic([183], [0.99, 0.0])
		a = _reid(l)
		_put(a, 0, n)  # 人道只打一下：首放取 0.99 不被反击，再放取 0 被反击
		a.hp = 1.0
		logs = _hit(l, a)
		var order := logs.map(func(x): return "recast" if x.get("recast", false) else str(x.get("type", "")))
		check("recast_countered_%d" % n, order.has("recast") and order.find("counter") > order.find("recast"), order)
		if n == 1:
			check("recast_rebirth", a.is_alive() and bool(XTianqiReid.data(a).reborn) and near(a.hp, floorf(a.mhp * 0.3)) and XTianqiReid.layers(a) == 0 and not l.is_lost(), [a.hp, XTianqiReid.wheel(a)])
		else:
			check("recast_lost", a.is_dead() and l.is_lost(), a.hp)


## P2-2：整次行动最后才倒下（终焉烟火师：敌人行动收尾火花满，全体轰炸），也当场转世；全队只剩里德时不先判负
func _late_end() -> void:
	for n in [1, 0]:
		var l := _logic([183])
		var a := _reid(l)
		l.state.flags.tianqi["line"] = "war"
		XTianqiLine.progress("war", l.state)["stage"] = XTianqiLine.stage_done("war")
		var foe: XBattler = l.enemies[0]
		XTianqiLine.alien_apply("war", l, l.state, [{"enemy": foe, "tier": "zhongyan", "kind": "pyro"}])
		XTianqiWarAlien.fight(l).sparks = XTianqiWarAlien.spark_full(l) - 1
		_put(a, 3, n)
		a.hp = 1.0
		var logs := l.act(foe, XDB.rec("Skills", 2), foe)  # 防御：这一下不打人，倒下只可能是收尾的轰炸
		check("late_bombed_%d" % n, _types(logs, "collapse").any(func(x): return is_same(x.get("target"), a)), logs.map(func(x): return x.get("type")))
		if n == 1:
			check("late_rebirth", a.is_alive() and bool(XTianqiReid.data(a).reborn) and near(a.hp, floorf(a.mhp * 0.3)) and not l.is_lost(), [a.hp, XTianqiReid.wheel(a)])
		else:
			check("late_lost", a.is_dead() and l.is_lost(), a.hp)


## P2-6：人道出手被收尾镜骸反伤打死、当场转世回人道，图标 11701 当回合就在（不被同次行动的 removedStates 拦掉）
func _mirror_rebirth_icon() -> void:
	var l := _logic([183])
	var a := _reid(l)
	var e: XEnemy = l.enemies[0]
	e.alien = {"variant": "mirror", "boss": false, "shieldGranted": false, "mirrorRound": 0, "mirrorCharged": true, "plagueRound": -1, "drainRound": -1}
	XAlienBattle.start(l)
	_put(a, 0, 1)
	a.hp = 1.0
	l.act(a, XDB.rec("Skills", 11701), e)
	check("p2_6_mirror_rebirth_human_icon", a.is_alive() and bool(XTianqiReid.data(a).reborn) and XTianqiReid.current_id(a) == 11701 \
		and XTianqiReid.layers(a) == 0 and _icons(a) == [11701] and not l.is_lost(),
		[a.hp, XTianqiReid.wheel(a), _icons(a)])


## P2-3：战技列表底下那行简介
func _brief() -> void:
	check("brief_hold", XSkinBattle.desc_text(XDB.rec("Skills", 11708)).contains("不占行动，下次英勇打击留在当前之道"), XSkinBattle.desc_text(XDB.rec("Skills", 11708)))
	check("brief_turn", XSkinBattle.desc_text(XDB.rec("Skills", 11709)).contains("不占行动，轮盘推进 1 格并计入轮回"), XSkinBattle.desc_text(XDB.rec("Skills", 11709)))


func _four() -> void:
	var l := _logic([183, 8, 9, 11])
	var a := _reid(l)
	check("four_pct", XTianqiReid.heaven_heal_pct(l, a) == 25, XTianqiReid.heaven_heal_pct(l, a))
	for x in l.actors:
		var ops := XTianqiReid.damage_ops(XDB.rec("Skills", 1), x)
		check("four_dmg_%d" % x.actor_id, (ops.size() == 1 and near(ops[0].value, 1.05, 0.0001)) if int(x.actor_id) in [8, 9, 10, 11] else ops.is_empty(), ops)
	l.actors[1].add_state(1)
	check("dead_not_counted", XTianqiReid.heaven_heal_pct(l, a) == 20)
	a.add_state(1)
	check("reid_dead_no_bonus", XTianqiReid.damage_ops(XDB.rec("Skills", 1), l.actors[2]).is_empty())
	l = _logic([183, 8], 40)
	check("needs_soul", XTianqiReid.heaven_heal_pct(l, _reid(l)) == 10 and XTianqiReid.damage_ops(XDB.rec("Skills", 1), l.actors[1]).is_empty())


func _novice_sure() -> void:
	var s := _state()
	XTianqi._joining = true
	s.add_actor(183)
	XTianqi._joining = false
	var a := s.actor(183)
	var wt := func() -> int: return range(1, 13).filter(func(w): return a.traits_set(51).has(w)).size()
	a.change_level(19)
	var n0: int = wt.call()
	a.change_level(20)
	check("novice_weapons", n0 < 12 and wt.call() == 12, [n0, wt.call()])
	var adv: Dictionary = XDB.table("Plugins").Star_ActorAdvanced
	var rows := range(521, 525).map(func(i): return JSON.parse_string(str(adv.get("Advanced %d" % i, "{}"))))
	check("advance_rows", rows.map(func(r): return [int(r.AdvancedActId), int(r.AdvancedActLevel), str(r.AdvancedItem)]) == [[183, 50, "[[188,1]]"], [183, 60, "[[188,2],[180,15]]"], [183, 70, "[[188,3],[180,30]]"], [183, 80, "[[188,6],[180,30]]"]], rows)
	var l := _logic([183, 13])
	a = _reid(l)
	var sk := XDB.rec("Skills", 11701)
	check("not_sure_before", not XTianqiReid.sure(a, sk))
	a.learn_skill(11714)
	check("sure_after", l.item_hit(a, sk, l.enemies[0]) == 1.0 and range(11701, 11708).all(func(i): return XTianqiReid.sure(a, XDB.rec("Skills", i))) and not XTianqiReid.sure(a, XDB.rec("Skills", 1)))


func _wheel_api() -> void:
	var l := _logic([183, 13], 60, true)
	var a := _reid(l)
	check("sword_layer", XTianqiReid.layers(a) == 1 and a.state_ids.has(11707), a.equips)
	l = _logic([183, 13])
	a = _reid(l)
	check("wheel_begin", XTianqiReid.wheel(a) == {"start": 0, "walked": [], "last": -1, "next": 0, "layers": 0, "hold": false}, XTianqiReid.wheel(a))
	var logs := _hit(l, a)
	var ev := _types(logs, "reid_dao")
	check("event_dao", ev.size() == 1 and int(ev[0].dao) == 0 and not bool(ev[0].skipped) and is_same(ev[0].user, a), ev.size())
	check("wheel_one", XTianqiReid.wheel(a).walked == [0] and XTianqiReid.wheel(a).last == 0 and XTianqiReid.wheel(a).next == 1)
	l.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), null)
	check("guard_keeps", XTianqiReid.wheel(a).walked == [0] and XTianqiReid.wheel(a).next == 1)
	for i in 4:
		_hit(l, a)
	check("five_walked", XTianqiReid.wheel(a).walked == [0, 1, 2, 3, 4])
	logs = _hit(l, a)
	var lv := _types(logs, "reid_layer")
	check("event_layer", lv.size() == 1 and int(lv[0].layers) == 1 and bool(lv[0].gained) and XTianqiReid.wheel(a).walked == [], XTianqiReid.wheel(a))
	_put(a, 5, 3)
	XTianqiReid.data(a).steps = 5
	lv = _types(_hit(l, a), "reid_layer")
	check("event_layer_full", lv.size() == 1 and not bool(lv[0].gained) and int(lv[0].layers) == 3)
	_hit(l, a)
	a.add_state(1)
	XTianqiReid.flush(l)
	check("wheel_after_death", XTianqiReid.wheel(a).walked == [] and XTianqiReid.wheel(a).last == -1 and XTianqiReid.wheel(a).start == 0, XTianqiReid.wheel(a))


func _ai() -> void:
	var l := _logic([183, 13])
	var a := _reid(l)
	var used := {}
	for t in 24:
		var guard := 0
		while guard < 5:
			guard += 1
			var pick := XSmartAI.choose(l, a)
			var id := int(pick.get("skill", {}).get("id", 0))
			used[id] = int(used.get(id, 0)) + 1
			l.act(a, pick.skill, pick.target)
			l.current_order.clear()
			if not id in [11708, 11709]:
				break
		l.turn += 1
		a.update_cooldowns()
		a.hp = a.mhp
	check("ai_uses_hold_and_turn", used.has(11708) and used.has(11709), used)
	check("ai_uses_dao", range(11701, 11708).any(func(i): return used.has(i)) and not used.has(1), used)
	check("auto_battle_dao", XTianqiReid.is_dao(int(XTianqiReid.command_attack(l, a).id)))


func _save() -> void:
	var s := _state()
	XTianqi._joining = true
	s.add_actor(183)
	XTianqi._joining = false
	check("start_default", XTianqiReid.start_of(s) == 0)
	check("cycle", XTianqiReid.cycle_start(s) == "畜生道" and XTianqiReid.cycle_start(s) == "饿鬼道")
	var back := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState.current = back
	check("save_round", XTianqiReid.start_of(back) == 2 and back.party.has(183) and XTianqiReid.wheel(back.actor(183)).start == 2, XTianqiReid.start_of(back))
	check("save_sword", XTianqiReid.wears_sword(back.actor(183)))
	var l := XBattleLogic.new()
	l.elite_roll = 100.0
	l.setup(2, back)
	check("battle_from_start", XTianqiReid.current_id(_reid(l)) == 11703 and XTianqiReid.wheel(_reid(l)).start == 2)
	for i in 6:
		XTianqiReid.cycle_start(back)
	check("cycle_wraps", XTianqiReid.start_of(back) == 2)


## 六道木剑按正常专属法宝走（照五条悟眼罩 T913 的专项）
func _sword_fabao() -> void:
	var s := _state()
	XTianqi._joining = true
	s.add_actor(183)
	XTianqi._joining = false
	var a := s.actor(183)
	a.change_level(99)
	s.set_variable(20, 36)
	a.refresh_passive()
	var J := XTianqiJinran
	var sw = J.bound_item(s, 183)
	var n_sword := func() -> int:
		return a.raw_equip_list().filter(func(e): return e is Dictionary and int(e.get("base", 0)) == 8002).size() + s.gear.filter(func(e): return int(e.get("base", 0)) == 8002).size()
	check("fb_bound", sw is Dictionary and int(sw.base) == 8002 and n_sword.call() == 1 and XTianqiReid.wears_sword(a), n_sword.call())
	if not sw is Dictionary:
		return
	check("fb_magic", XMagicWeapon.is_magic(sw) and int(XMagicWeapon.level_of(sw)) == 1 and XMagicWeapon.max_level(sw) == 99.0, [XMagicWeapon.level_of(sw), XMagicWeapon.max_level(sw)])
	check("fb_grade", XQuality.grade(sw) == 5 and not sw.has("tianqi_affixes"), XQuality.grade(sw))
	check("fb_per_level", XActor.magic_per_level(sw) == [17.0, 19.0, 32.0, 17.0, 15.0, 17.0, 18.0, 15.0], XActor.magic_per_level(sw))
	# 主攻换成物攻、别的列都跟眼罩一样
	var mask: Array = XActor.magic_per_level(XDB.rec("Armors", XGojo.ARMOR))
	var mine: Array = XActor.magic_per_level(sw)
	check("fb_same_as_mask", mine[2] == mask[4] and mine[4] == mask[2] and [0, 1, 3, 5, 6, 7].all(func(i): return mine[i] == mask[i]), [mine, mask])
	check("fb_table_hp_atk", XActor.magic_param(sw, 0) > 0.0 and XActor.magic_param(sw, 2) > 0.0 and XActor.magic_param(sw, 4) == 0.0, [XActor.magic_param(sw, 0), XActor.magic_param(sw, 2)])
	var tier := int(sw[J.FIELD].tier)
	check("fb_coef", J.item_coef_pct(sw, 180, s) == J.coef_pct(180, tier), tier)
	var atk1 := XActor.magic_param(sw, 2)
	sw[J.FIELD].tier = J.MAX_TIER
	check("fb_coef_tier_up", XActor.magic_param(sw, 2) > atk1)
	sw[J.FIELD].tier = tier
	var atk_before := a.atk
	XMagicWeapon.gain_exp(sw, 150.0, a)
	check("fb_level_up", XMagicWeapon.level_of(sw) > 1.0 and a.atk > atk_before, [XMagicWeapon.level_of(sw), atk_before, a.atk])
	# 当目标能喂；当材料不能喂、不能卖、不能丢
	var junk_id := 0
	for r in XDB.table("Armors"):
		if r is Dictionary and str(r.get("name", "")) != "" and int(r.get("etypeId", 0)) == 3 and XQuality.grade(r) == 0 and not str(r.get("note", "")).contains("req_actors"):
			junk_id = int(r.id)
			break
	s.gain_gear("armor", junk_id, 1)
	var junk: Dictionary = s.gear.back()
	var was := [XMagicWeapon.level_of(sw), XMagicWeapon.exp_of(sw)]
	var fed := XFabaoFeed.feed(s, sw, [junk], a)
	check("fb_feed", int(fed.used) == 1 and [XMagicWeapon.level_of(sw), XMagicWeapon.exp_of(sw)] != was, fed)
	var slot := a.equip_slots().find(XTianqiReid.ARMOR_SLOT_TYPE)
	XEquipment.change(s, a, slot, null)
	check("fb_unequip", not XTianqiReid.wears_sword(a) and s.gear.any(func(e): return is_same(e, sw)))
	XTianqi._joining = true
	s.add_actor(13)
	XTianqi._joining = false
	var other = J.bound_item(s, 13)
	if not other is Dictionary:
		check("fb_other", false, s.party)
		return
	check("fb_not_food", XFabaoFeed.reason(s, other, sw) == "本命法宝不可喂入" and int(XFabaoFeed.feed(s, other, [sw], null, true).used) == 0, XFabaoFeed.reason(s, other, sw))
	check("fb_not_sold", J.is_benming(s, sw) and XSafeSell.reason(s, sw) == "本命" and not XItemMarks.can_sell(sw), XSafeSell.reason(s, sw))
	XEquipment.change(s, a, slot, sw)
	# 读档两次：等级、经验都在，只有一件；队里重新入队也不多给
	var seen := []
	for i in 2:
		XState.current = XState.from_dict(JSON.parse_string(JSON.stringify(XState.current.to_dict())))
		var w = J.bound_item(XState.current, 183)
		var own: Array = XState.current.actor(183).raw_equip_list().filter(func(e): return e is Dictionary and int(e.get("base", 0)) == 8002)
		var bag: Array = XState.current.gear.filter(func(e): return int(e.get("base", 0)) == 8002)
		seen.append([own.size(), bag.size(), w != null and XMagicWeapon.level_of(w) == XMagicWeapon.level_of(sw) and XMagicWeapon.exp_of(w) == XMagicWeapon.exp_of(sw)])
	check("fb_reload", seen == [[1, 0, true], [1, 0, true]], seen)


func _press(action: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


## 技能页点「决心」：走真的按键，两套界面各来一遍——换起手道、出提示、「英勇打击」那一行的名字和「▶」跟着走
func _resolve_page() -> void:
	for on in [false, true]:
		var tag := "skin" if on else "old"
		XUiSkin.FORCE = on
		XConfig.ensure_loaded()
		XConfig._values["codexUiSkin"] = on
		var s := _state()
		XTianqi._joining = true
		s.add_actor(183)
		XTianqi._joining = false
		var page := XSkillScene.new()
		page.actor_index = s.party.find(183)
		add_child(page)
		for i in 4:
			await get_tree().process_frame
		check("page_skin_" + tag, (page.skin != null) == on)
		var a := s.actor(183)
		var find := func(id: int) -> Array:
			for t in page.types().size():
				page.type_index = t
				var at: int = page.entries().find_custom(func(k): return int(k.id) == id)
				if at >= 0:
					return [t, at]
			return [-1, -1]
		check("page_row_human_" + tag, find.call(11701)[1] >= 0)
		var at: Array = find.call(XTianqiReid.RESOLVE)
		check("page_has_resolve_" + tag, at[1] >= 0, page.types())
		page.type_index = at[0]
		page.index = at[1]
		page.mode = "list"
		page._refresh()
		var mp0 := a.mp
		check("page_resolve_usable_" + tag, page.usable(page.current()), page.current().get("name"))
		XToast.shown.clear()
		await _press("ui_accept")
		await get_tree().process_frame
		check("page_switched_" + tag, XTianqiReid.start_of(s) == 1 and page.mode == "list" and a.mp == mp0, [XTianqiReid.start_of(s), page.mode])
		check("page_toast_" + tag, XToast.shown == ["起手之道已切为「畜生道」"], XToast.shown)
		var row: Array = find.call(11702)
		check("page_row_follows_" + tag, row[1] >= 0 and find.call(11701)[1] < 0)
		page.type_index = row[0]
		page.index = maxi(row[1], 0)
		var sk := page.current()
		var marked := (XTianqiSkills.spec(int(sk.id)).desc as Array).filter(func(x): return str(x).begins_with("▶"))
		check("page_mark_" + tag, str(sk.name) == "英勇打击·畜生道" and marked.size() == 1 and str(marked[0]).begins_with("▶ 畜生道"), [sk.name, marked])
		if on:   # P3-2：道名那一行行尾不写「战斗专用」；定、转和别人的战斗招照旧写
			var r1: Dictionary = page.skin._row(a, sk)
			var r2: Dictionary = page.skin._row(a, XDB.rec("Skills", 11708))
			check("page_row_name", str(r1.text) == "英勇打击·畜生道" and str(r1.get("reason", "")) == "" and str(r2.get("reason", "")) == "战斗专用", [r1, r2])
		# 连点五下转回人道
		page.type_index = at[0]
		page.index = at[1]
		page._refresh()
		for i in 5:
			await _press("ui_accept")
		check("page_wrap_" + tag, XTianqiReid.start_of(s) == 0 and str(XToast.shown.back()) == "起手之道已切为「人道」", XToast.shown)
		page.queue_free()
		await get_tree().process_frame
	XUiSkin.FORCE = false


func _xiyou() -> void:
	var s := XState.new_game(0, 1, [])
	XState.current = s
	check("xiyou_hidden", XTianqiPlaceholders.hidden(183) and XDB.rec("Classes", 181).is_empty() and XDB.rec("Armors", 8002).is_empty() and XTianqiSkills.tier_of(183) == "")
	check("xiyou_no_start", XTianqiReid.start_of(s) == 0 and XTianqiReid.cycle_start(s) == "")
	var a := s.actor(11)
	check("xiyou_attack", is_same(XTianqiReid.command_attack(null, a), a.attack_skill()) and XTianqiReid.damage_ops(XDB.rec("Skills", 1), a).is_empty())
