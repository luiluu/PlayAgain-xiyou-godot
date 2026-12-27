extends Node
## 【小A·T962·未经审查】同类失效特效第二批量数脚本（不是专项测试；无 XIYOU_MEASURE 直接退出 0）。
## 口径：
## - 逐件量本批全部生效件（A 类 7 件单件 + 8 套套装 + 472 传承:乱披风 + 核心叠戴）；
## - 单敌（Troop 22）和 3 敌（Troop 23）各 3 种子（0961, 0962, 0963），全部计入；
## - 每种子报：cast_on ÷ cast_off（含回合末 DoT 扣血）与 dpt_book ÷ dpt_best（6 回合每回合均伤比该角色穿同件最强打法）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T928 := preload("res://tests/t928_gear_measure.gd")

const SEEDS := ["0961", "0962", "0963"]
const CAST_SAMPLES := 16
const ROUNDS := 6

## [标签, 穿戴装备组, 脱下对照装备组, 技能ID, 角色ID, 等级, 是否通用书(对比最强打法时移出), 是否8套套装(分三列量), 是否计入折算1x血量DoT]
## 注：需特定武器类型才可施放的防具招（459/463/789/791/954/956），戴与脱两侧同配一把无特效白板武器（7斧/6拳/10枪/11刀），避免 can_use 为假退化成普攻。
const CASES := [
	["weapon:472 传承:乱披风(狂风斧法全体+再放+30%二放)", ["weapon:472"], [], 2260, 15, 25, false, false, false],
	["armor:488 格斗天王(升龙拳追放碎骨腿)", ["weapon:6", "armor:488"], ["weapon:6"], 463, 3, 30, true, false, false],
	["armor:506 猛烈之裤(猛击全体挂猛击之伤)", ["weapon:7", "armor:506"], ["weapon:7"], 459, 3, 30, true, false, true],
	["weapon:196 锋芒(一闪追放全体锋芒+3%DoT)", ["weapon:196"], ["weapon:11"], 122, 3, 15, true, false, true],
	["armor:942 斩击护腕(斩杀+1段)", ["weapon:7", "armor:942"], ["weapon:7"], 791, 3, 35, true, false, false],
	["armor:1002 怪物猎人之帽(精准射杀+1段)", ["weapon:10", "armor:1002"], ["weapon:10"], 789, 3, 35, true, false, false],
	["armor:1003 瞄准短裤(精准射杀+1段)", ["weapon:10", "armor:1003"], ["weapon:10"], 789, 3, 35, true, false, false],
	["armor:1052 风动法帽(肆虐之风+1段且魔攻+5%)", ["armor:1052"], [], 787, 43, 40, true, false, false],
	["套装·冰雪丝绸(2)(冻结术再放+30%)", ["armor:932", "armor:933"], ["armor:932"], 785, 43, 35, true, true, false],
	["套装·淤泥智者(2)(土崩术+1段)", ["armor:943", "armor:944"], ["armor:943"], 786, 43, 35, true, true, false],
	["套装·爆炎术士(2)(炎爆术再放+30%)", ["armor:1564", "armor:1565"], ["armor:1564"], 948, 43, 50, true, true, false],
	["套装·血月(3)(汲血斩再放1次)", ["weapon:11", "armor:1568", "armor:1569", "armor:1570"], ["weapon:11", "armor:1568", "armor:1569"], 956, 3, 50, true, true, false],
	["套装·大地祭祀(2)(地震术再放+残血必暴)", ["armor:1576", "armor:1577"], ["armor:1576"], 950, 43, 50, true, true, false],
	["套装·英勇(2)(断头台再放1次)", ["weapon:7", "armor:1595", "armor:1596"], ["weapon:7", "armor:1595"], 954, 3, 50, true, true, false],
	["套装·自然先知(2)(风魔炮50%随机再放2次)", ["armor:1597", "armor:1598"], ["armor:1597"], 951, 43, 50, true, true, false],
	["套装·秘典(2)(奥术冲击再放1次)", ["armor:1602", "armor:1603"], ["armor:1602"], 947, 43, 50, true, true, false],
	["【叠戴】1002+1003(精准射杀+2段)", ["weapon:10", "armor:1002", "armor:1003"], ["weapon:10"], 789, 3, 35, true, false, false],
	["【叠戴】1008+1052(肆虐之风+2段)", ["armor:1008", "armor:1052"], [], 787, 43, 40, true, false, false],
	["【叠戴】488+574(升龙拳追放2段碎骨腿)", ["weapon:6", "armor:488", "armor:574"], ["weapon:6"], 463, 3, 30, true, false, false],
]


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


func _prep_actor(s: XState, actor_id: int, lv: int) -> XActor:
	if not s.actors.has(actor_id):
		XTianqi._joining = true
		s.add_actor(actor_id)
		XTianqi._joining = false
	s.battle_slots = [actor_id]
	s.party = [actor_id]
	var a: XActor = s.actor(actor_id)
	a.keep_unequippable = true
	a.change_level(lv)
	a.mastery_levels.clear()
	a.mastery_uses.clear()
	return a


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


func _measure_cast(s: XState, a: XActor, sid: int, troop_id: int, seed_s: String, include_dot: bool) -> Dictionary:
	var lg := _setup_battle(s, troop_id, seed_s)
	var sum := 0.0
	var hits := 0
	var sk := XDB.rec("Skills", sid)
	for _i in range(CAST_SAMPLES):
		a.recover_all()
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 100
		a.cooldowns.clear()
		for st in a.state_ids.duplicate():
			a.remove_state(st)
		var alive_e: Array = lg.enemies.filter(func(x): return not x.hidden)
		for e in alive_e:
			for est in e.state_ids.duplicate():
				e.remove_state(est)
			if e.is_state_affected(1):
				e.remove_state(1)
			e.hp = e.mhp
		var t = alive_e[0]
		for r in lg.act(a, sk, t):
			if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
				sum += maxf(0.0, float(r.get("hp", 0.0)))
				hits += 1
		if include_dot:
			var hp_pre := 0.0
			for e in alive_e:
				hp_pre += float(e.hp)
			lg.end_turn()
			var hp_post := 0.0
			for e in alive_e:
				hp_post += float(e.hp)
			# 百分比 DoT 在 measure_hp_mult=1000 木桩上按 1000x 最大生命扣血，除回 1x 真实血量以免失真
			sum += maxf(0.0, hp_pre - hp_post) / maxf(1.0, XEnemy.measure_hp_mult)
	lg.end_battle(1)
	return {"avg": sum / float(CAST_SAMPLES), "hits": float(hits) / float(CAST_SAMPLES)}


func _measure_dpt(s: XState, a: XActor, sid: int, troop_id: int, seed_s: String, mode: String, is_book: bool, include_dot: bool) -> Dictionary:
	var had := a.skill_ids.has(sid)
	if mode == "book" and not had and sid != 2260:
		a.learn_skill(sid)
	elif mode == "best" and is_book and had:
		a.forget_skill(sid)
	a.mastery_levels.clear()
	a.mastery_uses.clear()
	var lg := _setup_battle(s, troop_id, seed_s)
	lg._battle_start_states()
	a.recover_all()
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 50
	a.cooldowns.clear()
	var total_dmg := 0.0
	var used_names := {}
	var alive_e: Array = lg.enemies.filter(func(x): return not x.hidden)
	for _rd in range(ROUNDS):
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
			# 若 mode=="best" 对比 472 乱披风：禁止 best 选 2260 狂风斧法，取角色自身最强打法
			if sid == 2260 and int(sk.get("id", 0)) == 2260:
				var best_sk: Dictionary = a.attack_skill()
				var best_v := -1.0
				var ai := XSmartAI.new(lg, a)
				for cand2 in a.skills():
					if int(cand2.get("id", 0)) == 2260 or not lg.can_use(a, cand2):
						continue
					var v := ai._safe_damage(a, t, cand2)
					if v > best_v:
						best_v = v
						best_sk = cand2
				sk = best_sk
		var sn := str(sk.get("name", ""))
		used_names[sn] = int(used_names.get(sn, 0)) + 1
		for r in lg.act(a, sk, t):
			if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
				total_dmg += maxf(0.0, float(r.get("hp", 0.0)))
		var hp_pre := 0.0
		for e in alive_e:
			hp_pre += float(e.hp)
		lg.end_turn()
		if include_dot:
			var hp_post := 0.0
			for e in alive_e:
				hp_post += float(e.hp)
			total_dmg += maxf(0.0, hp_pre - hp_post) / maxf(1.0, XEnemy.measure_hp_mult)
	lg.end_battle(1)
	if not had and a.skill_ids.has(sid):
		a.forget_skill(sid)
	elif had and not a.skill_ids.has(sid):
		a.learn_skill(sid)
	return {"dpt": total_dmg / float(ROUNDS), "used": used_names}


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没设 XIYOU_MEASURE，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t962_gear_measure")
	var s := Kit.new_game("jianxian", "war", 962)
	s.map_id = 4
	XState.current = s
	var zero_tpl := _zero_tpl_table()
	for row in CASES:
		var lbl: String = row[0]
		var on_eq: Array = row[1]
		var off_eq: Array = row[2]
		var sid: int = row[3]
		var aid: int = row[4]
		var lv: int = row[5]
		var is_book: bool = row[6]
		var is_suit: bool = row[7]
		var include_dot: bool = row[8]
		var a := _prep_actor(s, aid, lv)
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
						var cs := _measure_cast(s, a, sid, tid, sd, include_dot)
						var db := _measure_dpt(s, a, sid, tid, sd, "book", is_book, include_dot)
						var dbe := _measure_dpt(s, a, sid, tid, sd, "best", is_book, include_dot)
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
					var c_off_s := _measure_cast(s, a, sid, tid, sd, include_dot)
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
					var c_on := _measure_cast(s, a, sid, tid, sd, include_dot)
					var d_book := _measure_dpt(s, a, sid, tid, sd, "book", is_book, include_dot)
					var d_best := _measure_dpt(s, a, sid, tid, sd, "best", is_book, include_dot)
					_equip(a, off_eq)
					var c_off := _measure_cast(s, a, sid, tid, sd, include_dot) if sid != 2260 else {"avg": 0.0, "hits": 0.0}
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
	_set_suit_mode("both", zero_tpl)
	XEnemy.measure_hp_mult = 1.0
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)
