extends Node
## 【小A·T962·未经审查】同类失效特效第二批量数脚本（不是专项测试；无 XIYOU_MEASURE 直接退出 0）。
## 口径：
## - 逐件量本批全部生效件（A 类 7 件单件 + 8 套套装 + 472 传承:乱披风 + 核心叠戴）；
## - 单敌（Troop 22）和 3 敌（Troop 23）各 3 种子（0961, 0962, 0963），全部计入；
## - 每种子报：cast_on ÷ cast_off（含回合末 DoT 扣血）与 dpt_book ÷ dpt_best（6 回合每回合均伤比该角色穿同件最强打法）。
## 返修 1（P2-7～P2-9）：
## - 每组新开一局；每组、每种子、每列、每侧、每次施放都从同一份快照（熟练度、已学招、状态、本场计数）起跑，熟练度全程固定；每组量完把第一列重跑一遍核对没有串；
## - 配装逐件过 can_equip、招过 can_use，不合规的组直接报 BAD、不出数；
## - 含生命百分比的持续伤害用另一场原血量的敌人单独算（XExtDot.expected_tick，中点），面板型的照实扣的算，不再整笔除以 1000。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T928 := preload("res://tests/tools/t928_gear_measure.gd")

const SEEDS := ["0961", "0962", "0963"]
const CAST_SAMPLES := 16
const ROUNDS := 6

## [标签, 穿戴装备组, 脱下对照装备组, 技能ID, 角色ID, 等级, 是否通用书(对比最强打法时移出), 是否8套套装(分三列量), 是否计入折算1x血量DoT]
## 注：需特定武器类型才可施放的防具招（459/463/789/791/954/956），戴与脱两侧同配一把无特效白板武器（7斧/6拳/10枪/11刀），避免 can_use 为假退化成普攻。
const CASES := [
	["weapon:472 传承:乱披风(狂风斧法全体+再放+30%二放)", ["weapon:472"], [], 2260, 15, 25, false, false, false],
	["armor:488 格斗天王(升龙拳追放碎骨腿)", ["weapon:6", "armor:488"], ["weapon:6"], 463, 3, 30, true, false, false],
	["armor:506 猛烈之裤(猛击全体挂猛击之伤)", ["weapon:7", "armor:506"], ["weapon:7"], 459, 20, 30, true, false, true],
	["weapon:196 锋芒(一闪追放全体锋芒+3%DoT)", ["weapon:196"], ["weapon:11"], 122, 3, 15, true, false, true],
	["armor:942 斩击护腕(斩杀+1段)", ["weapon:7", "armor:942"], ["weapon:7"], 791, 20, 35, true, false, false],
	["armor:1002 怪物猎人之帽(精准射杀+1段)", ["weapon:10", "armor:1002"], ["weapon:10"], 789, 20, 35, true, false, false],
	["armor:1003 瞄准短裤(精准射杀+1段)", ["weapon:10", "armor:1003"], ["weapon:10"], 789, 20, 35, true, false, false],
	["armor:1052 风动法帽(肆虐之风+1段且魔攻+5%)", ["armor:1052"], [], 787, 43, 40, true, false, false],
	["套装·冰雪丝绸(2)(冻结术再放+30%)", ["armor:932", "armor:933"], ["armor:932"], 785, 43, 35, true, true, false],
	["套装·淤泥智者(2)(土崩术+1段)", ["armor:943", "armor:944"], ["armor:943"], 786, 43, 35, true, true, false],
	["套装·爆炎术士(2)(炎爆术再放+30%)", ["armor:1564", "armor:1565"], ["armor:1564"], 948, 43, 50, true, true, false],
	["套装·血月(3)(汲血斩再放1次)", ["weapon:11", "armor:1568", "armor:1569", "armor:1570"], ["weapon:11", "armor:1568", "armor:1569"], 956, 3, 50, true, true, false],
	["套装·大地祭祀(2)(地震术再放+残血必暴)", ["armor:1576", "armor:1577"], ["armor:1576"], 950, 43, 50, true, true, false],
	["套装·英勇(2)(断头台再放1次)", ["weapon:7", "armor:1595", "armor:1596"], ["weapon:7", "armor:1595"], 954, 20, 50, true, true, false],
	["套装·自然先知(2)(风魔炮50%随机再放2次)", ["armor:1597", "armor:1598"], ["armor:1597"], 951, 43, 50, true, true, false],
	["套装·秘典(2)(奥术冲击再放1次)", ["armor:1602", "armor:1603"], ["armor:1602"], 947, 43, 50, true, true, false],
	["【叠戴】1002+1003(精准射杀+2段)", ["weapon:10", "armor:1002", "armor:1003"], ["weapon:10"], 789, 20, 35, true, false, false],
	["【叠戴】1008+1052(肆虐之风+2段)", ["armor:1008", "armor:1052"], [], 787, 43, 40, true, false, false],
	["【叠戴】488+574(升龙拳追放2段碎骨腿)", ["weapon:6", "armor:488", "armor:574"], ["weapon:6"], 463, 3, 30, true, false, false],
]


var a_state: XState


func _ready() -> void:
	_run.call_deferred()


func _equip(a: XActor, keys: Array) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	var slots := a.equip_slots()
	for k in keys:
		var it := T928.item_of(str(k))
		var placed := false
		for i in slots.size():
			if int(slots[i]) == int(it.etypeId) and a.equips[i] == null:
				a.equips[i] = it
				placed = true
				break
		if not placed:
			for i in slots.size():
				if a.equips[i] == null:
					a.equips[i] = it
					break
	a.param_mark_dirty()
	a.refresh_passive()


func _prep_actor(s: XState, actor_id: int, lv: int, sid: int) -> XActor:
	if not s.actors.has(actor_id):
		XTianqi._joining = true
		s.add_actor(actor_id)
		XTianqi._joining = false
	s.battle_slots = [actor_id]
	s.party = [actor_id]
	var a: XActor = s.actor(actor_id)
	a.change_level(lv)
	if sid != 2260 and not a.skill_ids.has(sid):
		a.learn_skill(sid)
	return a


## 起跑快照：熟练度（归并和两张旧表）＋已学招；本场计数、状态、冷却在 _restore 里清
func _snap(a: XActor) -> Dictionary:
	return {"group": a.mastery_group.duplicate(true), "levels": a.mastery_levels.duplicate(), "uses": a.mastery_uses.duplicate(), "skills": a.skill_ids.duplicate()}


func _restore_mastery(a: XActor, snap: Dictionary) -> void:
	a.mastery_group = (snap.group as Dictionary).duplicate(true)
	a.mastery_levels = (snap.levels as Dictionary).duplicate()
	a.mastery_uses = (snap.uses as Dictionary).duplicate()


func _restore(a: XActor, snap: Dictionary, without := 0) -> void:
	a.skill_ids.assign((snap.skills as Array).filter(func(id): return id != without))
	XActor.read_touch()
	for m in a.get_meta_list():
		if str(m).begins_with("xtq_"):
			a.remove_meta(m)
	for st in a.state_ids.duplicate():
		a.remove_state(st)
	a.cooldowns.clear()
	a.warmups.clear()
	_restore_mastery(a, snap)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()


## 配装都能自然穿、招能放
func _bad(a: XActor, keys: Array, sid: int, granted_ok: bool) -> Array:
	var out := []
	for k in keys:
		if not a.can_equip(T928.item_of(str(k))):
			out.append("穿不上 " + str(k))
	_equip(a, keys)
	if keys.any(func(k): return not a.equips.any(func(it): return it != null and int(it.id) == int(T928.item_of(str(k)).id))):
		out.append("没穿全")
	var lg := _setup_battle(a_state, 22, SEEDS[0])
	a.recover_all()
	a.tp = 100
	if granted_ok and not lg.can_use(a, XDB.rec("Skills", sid)):
		out.append("招放不出 %d" % sid)
	lg.end_battle(1)
	return out


func _setup_battle(s: XState, troop_id: int, seed_s: String) -> XBattleLogic:
	XEnemy.measure_hp_mult = 1000.0
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s, XBattleRandom.create("000000000000" + seed_s))
	for e in lg.enemies:
		e.param_mark_dirty()
		e.param_refresh()
		e.hp = e.mhp
		e.eva = 0.0
		e.cnt = 0.0
	return lg


func _zero_tpl_table() -> Dictionary:
	XTianqiSuits.reload_template({})
	var t: Dictionary = XTianqiSuits.template_table().duplicate(true)
	if t.get("values") is Dictionary:
		for step_k in (t.values as Dictionary).keys():
			t.values[step_k] = [0, 0, 0, 0]
	if t.get("values_by_kind") is Dictionary:
		for kk in (t.values_by_kind as Dictionary).keys():
			var vm: Dictionary = t.values_by_kind[kk]
			for step_k in vm.keys():
				vm[step_k] = [0, 0, 0, 0]
	return t


func _set_suit_mode(mode: String, zero_tpl: Dictionary) -> void:
	match mode:
		"only_tpl":
			XTianqiSuits.reload_template({})
			XTianqiSuits.TEMPLATE = true
			XTianqiGearBookFx.ENABLED = false
		"only_fx":
			XTianqiSuits.reload_template(zero_tpl)
			XTianqiSuits.TEMPLATE = true
			XTianqiGearBookFx.ENABLED = true
		_:
			XTianqiSuits.reload_template({})
			XTianqiSuits.TEMPLATE = true
			XTianqiGearBookFx.ENABLED = true


## 回合末的状态扣血：跑一次 end_turn，按状态逐条收。含持有者生命的那些换成原血量那场（real）同一个敌人身上的一跳
func _turn_dots(lg: XBattleLogic, real: XBattleLogic, a: XActor) -> float:
	var sum := 0.0
	var logs := lg.end_turn()
	var keep := XEnemy.measure_hp_mult
	XEnemy.measure_hp_mult = 1.0  # 倍率是读能力值时现取的：只在算这一跳时放回 1，动的是 real 那场的敌人
	for e in real.enemies:
		e.param_mark_dirty()
		e.param_refresh()
	for r in logs:
		if not r is Dictionary or str(r.get("type", "")) != "regen" or not r.has("state") or not r.get("target") is XEnemy:
			continue
		var id := int(r.state)
		var tick := XExtDot.expected_tick(real, a, real.enemies[lg.enemies.find(r.target)], id) if _life_dot(id) else maxf(0.0, float(r.hp))
		sum += tick
	XEnemy.measure_hp_mult = keep
	return sum


func _life_dot(id: int) -> bool:
	return not XTianqiBase.abs_entry("state_dot", id).is_empty() or XExtDot._reads_life(XDB.rec("States", id).get("dot", {}).get("program", {}), false)


## 原血量的同一批敌人，只用来算含生命的持续伤害
func _real_battle(s: XState, troop_id: int, seed_s: String) -> XBattleLogic:
	XEnemy.measure_hp_mult = 1.0
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s, XBattleRandom.create("000000000000" + seed_s))
	for e in lg.enemies:
		e.param_mark_dirty()
		e.param_refresh()
	return lg


func _hit_sum(logs: Array, a: XActor) -> Array:
	var sum := 0.0
	var n := 0
	for r in logs:
		if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
			sum += maxf(0.0, float(r.get("hp", 0.0)))
			n += 1
	return [sum, n]


func _measure_cast(s: XState, a: XActor, snap: Dictionary, sid: int, troop_id: int, seed_s: String, include_dot: bool) -> Dictionary:
	_restore(a, snap)
	var real := _real_battle(s, troop_id, seed_s) if include_dot else null
	var lg := _setup_battle(s, troop_id, seed_s)
	var sum := 0.0
	var hits := 0
	var sk := XDB.rec("Skills", sid)
	var alive_e: Array = lg.enemies.filter(func(x): return not x.hidden)
	for _i in range(CAST_SAMPLES):
		_restore(a, snap)
		a.tp = 100
		for e in alive_e:
			for est in e.state_ids.duplicate():
				e.remove_state(est)
			e.hp = e.mhp
		var h := _hit_sum(lg.act(a, sk, alive_e[0]), a)
		sum += h[0]
		hits += h[1]
		if include_dot:
			sum += _turn_dots(lg, real, a)
	lg.end_battle(1)
	return {"avg": sum / float(CAST_SAMPLES), "hits": float(hits) / float(CAST_SAMPLES)}


func _measure_dpt(s: XState, a: XActor, snap: Dictionary, sid: int, troop_id: int, seed_s: String, mode: String, is_book: bool, include_dot: bool) -> Dictionary:
	_restore(a, snap, sid if mode == "best" and is_book else 0)
	var real := _real_battle(s, troop_id, seed_s) if include_dot else null
	var lg := _setup_battle(s, troop_id, seed_s)
	lg._battle_start_states()
	a.tp = 50
	var total_dmg := 0.0
	var used_names := {}
	var alive_e: Array = lg.enemies.filter(func(x): return not x.hidden)
	for _rd in range(ROUNDS):
		_restore_mastery(a, snap)
		a.hp = a.mhp
		for e in alive_e:
			if e.is_state_affected(1):
				e.remove_state(1)
			e.hp = e.mhp
		var sk: Dictionary
		var t = alive_e[0]
		if mode == "book":
			var cand := XDB.rec("Skills", sid)
			sk = cand if lg.can_use(a, cand) else a.attack_skill()
		else:
			var pick: Dictionary = XSmartAI.choose(lg, a, false, false)
			sk = pick.get("skill", a.attack_skill())
			if pick.get("target") != null and pick.target.is_alive():
				t = pick.target
			# 472 乱披风：最强打法不许选它给的 2260，取角色自己别的招里合计最高的
			if sid == 2260 and int(sk.get("id", 0)) == 2260:
				sk = a.attack_skill()
				var best_v := -1.0
				var ai := XSmartAI.new(lg, a)
				for cand2 in a.skills():
					if int(cand2.get("id", 0)) == 2260 or not lg.can_use(a, cand2) or not int(cand2.get("damage", {}).get("type", 0)) in [1, 5]:
						continue
					var v := ai.total_damage(cand2, alive_e)
					if v > best_v:
						best_v = v
						sk = cand2
		var sn := str(sk.get("name", ""))
		used_names[sn] = int(used_names.get(sn, 0)) + 1
		total_dmg += _hit_sum(lg.act(a, sk, t), a)[0]
		if include_dot:
			total_dmg += _turn_dots(lg, real, a)
		else:
			lg.end_turn()
	lg.end_battle(1)
	return {"dpt": total_dmg / float(ROUNDS), "used": used_names}


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没设 XIYOU_MEASURE，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t962_gear_measure")
	XState.current = Kit.new_game("jianxian", "war", 962)
	var zero_tpl := _zero_tpl_table()
	var only := OS.get_environment("XIYOU_MEASURE_ONLY")
	for row in CASES:
		if only != "" and not Array(only.split(",")).any(func(k): return str(row[0]).contains(k)):
			continue
		var s := Kit.new_game("jianxian", "war", 962)
		s.map_id = 4
		XState.current = s
		a_state = s
		var lbl: String = row[0]
		var on_eq: Array = row[1]
		var off_eq: Array = row[2]
		var sid: int = row[3]
		var aid: int = row[4]
		var lv: int = row[5]
		var is_book: bool = row[6]
		var is_suit: bool = row[7]
		var include_dot: bool = row[8]
		var a := _prep_actor(s, aid, lv, sid)
		_set_suit_mode("both", zero_tpl)
		var bad := _bad(a, on_eq, sid, true) + _bad(a, off_eq, sid, sid != 2260)
		if not bad.is_empty():
			print("BAD ", lbl, " ", bad)
			continue
		var snap := _snap(a)
		var first := []
		for troop_tag in [["1敌", 22], ["3敌", 23]]:
			var tname: String = troop_tag[0]
			var tid: int = troop_tag[1]
			var per_seed := []
			for sd in SEEDS:
				if is_suit:
					var cols := {}
					for sm in ["only_tpl", "only_fx", "both"]:
						_set_suit_mode(sm, zero_tpl)
						_equip(a, on_eq)
						var cs := _measure_cast(s, a, snap, sid, tid, sd, include_dot)
						var db := _measure_dpt(s, a, snap, sid, tid, sd, "book", is_book, include_dot)
						if first.is_empty():
							first = [sm, tid, sd, cs.avg, db.dpt]
						var dbe := _measure_dpt(s, a, snap, sid, tid, sd, "best", is_book, include_dot)
						cols[sm] = {
							"on": roundi(cs.avg),
							"hits": snappedf(cs.hits, 0.01),
							"dpt_book": roundi(db.dpt),
							"dpt_best": roundi(dbe.dpt),
							"vs_best": snappedf(db.dpt / maxf(1.0, dbe.dpt), 0.01),
							"book_used": db.used,
						}
					_set_suit_mode("both", zero_tpl)
					_equip(a, off_eq)
					var c_off_s := _measure_cast(s, a, snap, sid, tid, sd, include_dot)
					per_seed.append({
						"seed": sd,
						"off": roundi(c_off_s.avg),
						"only_tpl": cols.only_tpl,
						"only_fx": cols.only_fx,
						"both": cols.both,
					})
				else:
					_set_suit_mode("both", zero_tpl)
					_equip(a, on_eq)
					var c_on := _measure_cast(s, a, snap, sid, tid, sd, include_dot)
					var d_book := _measure_dpt(s, a, snap, sid, tid, sd, "book", is_book, include_dot)
					if first.is_empty():
						first = ["both", tid, sd, c_on.avg, d_book.dpt]
					var d_best := _measure_dpt(s, a, snap, sid, tid, sd, "best", is_book, include_dot)
					_equip(a, off_eq)
					var c_off := _measure_cast(s, a, snap, sid, tid, sd, include_dot) if sid != 2260 else {"avg": 0.0, "hits": 0.0}
					per_seed.append({
						"seed": sd,
						"on": roundi(c_on.avg),
						"off": roundi(c_off.avg),
						"hits_on": snappedf(c_on.hits, 0.01),
						"hits_off": snappedf(c_off.hits, 0.01),
						"ratio": snappedf(c_on.avg / maxf(1.0, c_off.avg), 0.01) if sid != 2260 else 0.0,
						"dpt_book": roundi(d_book.dpt),
						"dpt_best": roundi(d_best.dpt),
						"vs_best": snappedf(d_book.dpt / maxf(1.0, d_best.dpt), 0.01),
						"book_used": d_book.used,
						"best_skills": d_best.used,
					})
			print("M962=" + JSON.stringify({"case": lbl, "is_suit": is_suit, "actor": str(a.data().get("name", a.actor_id)), "lv": lv, "mode": tname, "seeds": per_seed}))
		# 整组量完再跑第一列：数字必须一模一样，否则就是哪里串了
		_set_suit_mode(first[0], zero_tpl)
		_equip(a, on_eq)
		var again := [_measure_cast(s, a, snap, sid, first[1], first[2], include_dot).avg, _measure_dpt(s, a, snap, sid, first[1], first[2], "book", is_book, include_dot).dpt]
		print("REPEAT ", is_equal_approx(again[0], first[3]) and is_equal_approx(again[1], first[4]), " ", lbl, " ", [first[3], first[4]], again)
	_set_suit_mode("both", zero_tpl)
	XEnemy.measure_hp_mult = 1.0
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)
