extends Node
## 破印兵器阶段 C1 专项（T773）：1 三把样板两阶（底子、词条条数、吸取槽、存读档、球框）；2 装备攻次汇总封顶（斩风、连击、红印、特性 34 不叠；
## 甚尔、渡鸦、哈基米、黄泉各一条）；3 斩风攒段；4 钝锋禁暴、转伤、必中；5 赤铜指虎普攻算技能、回能一次；6 升阶；7 器灵来源；8 西游档、开关关零改动。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")
const B := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")
const L := preload("res://modes/xiyou/core/tianqi_ledger.gd")
var results: Array = []


func _ready() -> void:
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _weak() -> Array:
	return XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 5)


func _state(tianqi := true, first := 0) -> XState:
	var lineup := _weak()
	if first > 0:
		lineup[0] = first
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new()
	XState.current = s
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	for id in lineup:
		var a := s.actor(id)
		a.keep_unequippable = true
		a.add_param(0, 1000000.0)
		a.recover_all()
	return s


func _fight(s: XState) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	for e in lg.enemies:
		e.add_param(0, 1e12)
		e.recover_all()
	lg.turn = 1
	XAlienBattle.start(lg)
	return lg


func _rng(seed_v := 773) -> Callable:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	return func(): return r.randf()


func _wear(s: XState, a: XActor, key: String, stage := "seal") -> Dictionary:
	var it := B.make(key, stage, s, _rng())
	s.register_gear(it)
	XTianqiAffixRoll.set_affixes(it, [])
	_put(a, 0, it)
	return it


func _put(a: XActor, slot: int, it) -> void:
	a.equips[slot] = it
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()


func _e(key: String, tier := 4, grade := "normal") -> Dictionary:
	return {"key": key, "tier": tier, "grade": grade, "extra": {}}


## 没有动作序列、固定底数的招
func _skill(id := 98773, type := 1) -> Dictionary:
	return {"id": id, "name": "T773", "scope": 1, "hitType": 1, "successRate": 100, "repeats": 1, "stypeId": 1, "mpCost": 0, "tpCost": 0, "tpGain": 0, "effects": [], "note": "", "meta": {}, "speed": 0, "occasion": 1, "animationId": 0,
		"requiredWtypeId1": 0, "requiredWtypeId2": 0,
		"damage": {"type": type, "elementId": 1, "critical": true, "variance": 0, "formula": "1000", "formulaProgram": {"version": 1, "status": "pure", "locals": ["value"], "source": {"sha256": "t773_%d" % id},
			"steps": [{"op": "set", "name": "value", "value": {"op": "literal", "value": 1000.0}}], "result": "value"}}}


func _hits(logs: Array, u) -> Array:
	return logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), u))


func _sum(ops: Array, field: String) -> float:
	var v := 0.0
	for o in ops:
		if str(o.field) == field and str(o.op) == "add":
			v += float(o.value)
	return v


func _half_hit(ops: Array) -> bool:
	return ops.any(func(op): return op.op == "mul" and op.field == "finalMultiplier" and op.value == 0.5)


func _run() -> void:
	XTianqiJinran.ENABLED = false  # 破印专项单数普攻斩锋命中，隔离器灵随击
	XMessageBox.auto = true
	seed(773)
	TestEnv.isolate("xiyou_tianqi_breaker")
	_make()
	_cap()
	_cap_actors()
	_zhanfeng()
	_dunfeng()
	_zhihu()
	_upgrade()
	_qiling()
	_r1_toji()
	_r1_black_flash()
	_r1_counter()
	_r1_liuying()
	_off()
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", x.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _make() -> void:
	var s := _state()
	for w in B.data().weapons:
		for st in ["trial", "seal"]:
			var it := B.make(str(w.key), st, s, _rng(7 + int(w.wtype)))
			var n := "%s.%s" % [w.key, st]
			var want := [65, "chuanshuo", 5, 1] if st == "trial" else [75, "buxiu", 6, 2]
			var list: Array = it.get("tianqi_affixes", [])
			var uniq := {}
			for x in list:
				uniq[x.key] = true
			_check(n + ".shape", it.kind == "weapon" and int(it.wtypeId) == int(w.wtype) and str(it.meta.req_level) == str(want[0]) and XTianqiAffixRoll.quality_key(it) == want[1], [it.meta, XTianqiAffixRoll.quality_key(it)])
			_check(n + ".affixes", list.size() == want[2] and uniq.size() == want[2] and XTianqiWeaponAbsorb.cap(it) == want[3], list.map(func(x): return x.key))
			var lv := 1.0 + float(want[0]) * 98.0 / 90.0
			var atk := XTianqiBase.line(lv, "atk") * 1.2 * (1.5 if st == "trial" else 1.8)
			var is_mag := int(w.wtype) in [6, 10]
			var main_i := 4 if is_mag else 2
			var main_v := XTianqiGear.param_of(it, main_i)
			_check(n + ".base", absf(main_v - atk) <= 1.0, [XTianqiGear.effective_params(it), atk, main_i])
			var god := XTianqiQiyinEquip.make({"kind": "weapon", "seal": "hong", "wtype": "剑"}, "jianxian", XRandomStream.create("0123456789abcdef", "qiyin"))
			_check(n + ".below_god", main_v < XTianqiGear.param_of(god, 2), [main_v, XTianqiGear.param_of(god, 2)])
			var seen: Dictionary = XTianqiGear.stat_list([it])[0]
			_check(n + ".stat_view", XTianqiGear.param_of(seen, main_i) == main_v and not str(seen.note).contains("Element Amplify"), [XTianqiGear.effective_params(seen), seen.note])
			_check(n + ".clean", not it.has("yep") and str(it.note) == "" and (it.traits as Array).size() == 1 and str(it.description).begins_with(B.desc_of(w)), it.traits)
	# 存读档、球框
	var a: XActor = s.members()[0]
	var worn := _wear(s, a, "zhanfeng")
	var bag := B.make("dunfeng", "trial", s, _rng())
	s.register_gear(bag)
	s.gear.append(bag)
	var orbs: Dictionary = XTianqiRingStyle.resolve(a, [], s).orbs
	_check("ring_seal", orbs.has(0) and orbs[0].style == "orb_seal" and orbs[0].tint == XTianqiRingStyle.seal_tint(""), orbs)
	var b := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	var back: Array = b.gear.filter(func(x): return str(x.get("instanceId", "")) == str(bag.instanceId))
	_check("save_bag", back.size() == 1 and B.mark_of(back[0]) == B.mark_of(bag) and (back[0].tianqi_affixes as Array).size() == 5)
	XState.current = b
	var ba: XActor = b.actor(a.actor_id)
	_check("save_worn", B.stage_of(ba.equips[0]) == "seal" and B.has(ba, "attack_times"), B.mark_of(ba.equips[0]))
	XState.current = s
	worn.breaker.stage = "trial"
	_check("ring_trial_none", not XTianqiRingStyle.resolve(a, [], s).orbs.has(0))


func _cap() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	_check("cap_default", L.EQUIP_EXTRA_HITS_CAP == 1)
	_put(a, 0, null)
	var own := a.attack_times_add()
	var sw := _wear(s, a, "zhanfeng")
	_check("cap_zhanfeng", a.attack_times_add() == own + 1.0, [own, a.attack_times_add()])
	XTianqiAffixRoll.set_affixes(sw, [_e("combo")])
	_put(a, 0, sw)
	_check("cap_combo", a.attack_times_add() == own + 1.0 and XTianqiAffixBattle.attack_times(a) == 1.0, a.attack_times_add())
	# 装备自带的特性 34（七印标记的件照算来源）
	var ring := {"kind": "armor", "name": "t", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [{"code": 34, "dataId": 0, "value": 2}], "etypeId": 10, "atypeId": 1, "base": 1, "id": 1, "note": "", "meta": {}, "tq_reward": {"kind": "t"}}
	_put(a, 9, ring)
	_check("cap_trait34", a.attack_times_add() == own + 1.0, a.attack_times_add())
	_put(a, 0, null)
	_check("cap_trait34_alone", a.attack_times_add() == own + 1.0, a.attack_times_add())
	# 角色自带的不封
	var st: Dictionary = XDB.rec("States", 524)
	var had: Array = st.traits
	_put(a, 9, null)
	# 红印：普攻、技能都最多 +1
	_wear(s, a, "zhanfeng")
	var helm := {"kind": "weapon", "name": "t", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1, "wtypeId": 2, "base": 1, "id": 1, "note": "", "meta": {}}
	XTianqiQiyinEffects.mark(helm, {"kind": "weapon", "seal": "hong", "key": "fixture_red_school"})
	_put(a, 1, helm)
	var lg := _fight(s)
	_check("seal_present", int(XTianqiQiyinEffects._p(lg, a, "extra_hits").get("value", 0)) == 1)
	var atk := a.attack_skill()
	_check("seal_attack_one", XTianqiQiyinEffects.repeats(lg, a, atk, XBattleLogic.attack_repeats(a, atk, 1)) == 2 + int(own), XTianqiQiyinEffects.repeats(lg, a, atk, XBattleLogic.attack_repeats(a, atk, 1)))
	_check("seal_skill_one", XTianqiQiyinEffects.repeats(lg, a, _skill(), 1) == 2)
	L.EQUIP_EXTRA_HITS_CAP = 2
	_check("cap2_attack", XTianqiQiyinEffects.repeats(lg, a, atk, XBattleLogic.attack_repeats(a, atk, 1)) == 3 + int(own))
	_check("cap2_skill", XTianqiQiyinEffects.repeats(lg, a, _skill(), 1) == 2)
	L.EQUIP_EXTRA_HITS_CAP = 1
	var logs := lg.act(a, _plain(a), lg.enemies[0])
	_check("seal_attack_real", _hits(logs, a).size() >= 1 and _hits(logs, a).size() <= 2 * _seq_hits(a), [_hits(logs, a).size(), _seq_hits(a)])
	L.EQUIP_HITS = false
	_check("switch_off_old", XTianqiQiyinEffects.repeats(lg, a, atk, XBattleLogic.attack_repeats(a, atk, 1)) == 2 + int(own) and a.attack_times_add() == own)
	L.EQUIP_HITS = true
	st.traits = had


func _plain(a: XActor) -> Dictionary:
	return a.attack_skill()


## 这人普攻一段序列里打几下（没有攻次时）
func _seq_hits(a: XActor) -> int:
	var n := 0
	for l in str(a.attack_skill().get("yepSeq", "")).split("\n"):
		if l.to_upper().contains("ACTION EFFECT"):
			n += 1
	return maxi(1, n)


## 吃攻次的四个人：装备攻次从 0 到「斩风＋连击」只多 1 段，红印再叠也不多
func _cap_actors() -> void:
	for spec in [[171, "甚尔"], [167, "渡鸦"], [178, "哈基米"], [169, "黄泉"]]:
		var s := _state(true, int(spec[0]))
		var a: XActor = s.actor(int(spec[0]))
		_put(a, 0, null)
		_put(a, 1, null)
		var own := a.attack_times_add()
		var sw := B.make("zhanfeng", "seal", s, _rng())
		s.register_gear(sw)
		XTianqiAffixRoll.set_affixes(sw, [_e("combo")])
		var red := {"kind": "weapon", "name": "t", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1, "wtypeId": 2, "base": 1, "id": 1, "note": "", "meta": {}}
		XTianqiQiyinEffects.mark(red, {"kind": "weapon", "seal": "hong", "key": "fixture_red_school"})
		_put(a, 0, sw)
		_check(spec[1] + ".add_one", a.attack_times_add() == own + 1.0, [own, a.attack_times_add()])
		_put(a, 1, red)
		var lg := _fight(s)
		a.recover_all()
		var t: XEnemy = lg.enemies[0]
		match int(spec[0]):
			171:
				var main: Dictionary = XDB.rec("Skills", XToji.MAIN[0])
				var list := [t]
				XTianqiAttackLine.TOJI_WHOLE = false  # T863 起甚尔不加段、改整套伤害（xiyou_tianqi_attack_line 测）；这里测关掉以后的段数
				XToji.begin(lg, a, main, list)
				XTianqiAttackLine.TOJI_WHOLE = true
				var extra := int(XToji.action.get("extra", -1))
				_check("甚尔.main_extra", extra - (1 if int(XToji.action.get("borrow", -1)) == 0 else 0) == int(own) + 1, XToji.action)
				XToji.action = {}
			167:
				var fe: Dictionary = XDB.rec("Skills", XRaven.FEATHER)
				var n := XRaven.repeats(a, fe, XBattleLogic.attack_repeats(a, fe, 1))
				_check("渡鸦.feather", XTianqiQiyinEffects.repeats(lg, a, fe, n) == n and n == 2 + int(own), [n, XTianqiQiyinEffects.repeats(lg, a, fe, n)])
			178:
				var at := a.attack_skill()
				_check("哈基米.native", XCat.native_repeats(lg, a, at) <= 2 + int(own) and XTianqiQiyinEffects.repeats(lg, a, at, XBattleLogic.attack_repeats(a, at, 1)) == 2 + int(own), XCat.native_repeats(lg, a, at))
			169:
				var id: int = 10172
				var sk: Dictionary = XDB.rec("Skills", id)
				var base := XYomiJingliu.repeats(a, id)
				_check("黄泉.skill", XTianqiQiyinEffects.repeats(lg, a, sk, base) == base + 1, [base, XTianqiQiyinEffects.repeats(lg, a, sk, base)])
		var logs := lg.act(a, a.attack_skill(), t)
		_check(spec[1] + ".acts", not _hits(logs, a).is_empty() or logs.size() > 1, logs.size())


func _zhanfeng() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	_wear(s, a, "zhanfeng")
	var lg := _fight(s)
	var t: XEnemy = lg.enemies[0]
	var sk := _skill()
	_check("zf_start", _sum(B.damage_ops(sk, a, t), "normalAdd") == 0.0)
	var r := {"missed": false, "evaded": false, "hp": 10.0}
	var miss := {"missed": true, "evaded": false, "hp": 0.0}
	B.act_begin(lg, a, sk)
	for i in 5:
		B.after_apply(lg, a, sk, t, r)
	B.after_apply(lg, a, sk, t, miss)
	B.after_apply(lg, lg.actors[1], sk, t, r)
	_check("zf_five", _sum(B.damage_ops(sk, a, t), "normalAdd") == 0.0)
	B.after_apply(lg, a, sk, t, r)
	_check("zf_six_same_skill", absf(_sum(B.damage_ops(sk, a, t), "normalAdd") - 0.12) < 1e-9)
	_check("zf_attack_no", _sum(B.damage_ops(a.attack_skill(), a, t), "normalAdd") == 0.0)
	B.main_end(lg)
	_check("zf_derived_no", _sum(B.damage_ops(sk, a, t), "normalAdd") == 0.0)
	B.act_end(lg)
	_check("zf_next_skill", absf(_sum(B.damage_ops(sk, a, t), "normalAdd") - 0.12) < 1e-9)
	B.act_begin(lg, a, sk)
	B.after_apply(lg, a, sk, t, r)
	B.after_apply(lg, a, sk, t, r)
	_check("zf_whole_action", absf(_sum(B.damage_ops(sk, a, t), "normalAdd") - 0.12) < 1e-9)
	B.main_end(lg)
	B.act_end(lg)
	_check("zf_spent", _sum(B.damage_ops(sk, a, t), "normalAdd") == 0.0)
	lg.turn = 2
	for i in 2:
		B.act_begin(lg, a, a.attack_skill())
		for j in 3:
			B.after_apply(lg, a, a.attack_skill(), t, r)
		B.main_end(lg)
		B.act_end(lg)
	_check("zf_attacks_count", absf(_sum(B.damage_ops(sk, a, t), "normalAdd") - 0.12) < 1e-9)
	lg.turn = 3
	_check("zf_turn_reset", _sum(B.damage_ops(sk, a, t), "normalAdd") == 0.0)
	# 实跑：普攻两段
	_put(a, 0, null)
	var own := _hits(lg.act(a, a.attack_skill(), t), a).size()
	_wear(s, a, "zhanfeng")
	var now := _hits(lg.act(a, a.attack_skill(), t), a).size()
	_check("zf_real_two", own > 0 and now == own * 2, [own, now])
	# T838：斩风多打的那一段半伤。每目标哪几段是多打的看 extra_segs，结算里只认 apply 标的那一下（真打逐段比在 t838_retune）
	var atk := _plain(a)
	_check("zf_extra_segs", [B.extra_segs(a, atk, 1), B.extra_segs(a, atk, 2), B.extra_segs(a, atk, 3), B.extra_segs(a, sk, 2)] == [0, 1, 1, 0])
	_check("zf_first_full", not _half_hit(B.damage_ops(atk, a, t)))
	lg._extra_seg = int(atk.id)
	lg._direct_target = t
	lg._extra_hit = B.extra_hit(lg, a, atk, t, null)
	_check("zf_last_half", _half_hit(B.damage_ops(atk, a, t)) and not _half_hit(B.damage_ops(sk, a, t)))
	_check("zf_nested_or_other_full", B.extra_hit(lg, a, atk, t, true).is_empty() and B.extra_hit(lg, a, atk, lg.enemies[-1] if lg.enemies.size() > 1 else a, null).is_empty() and B.extra_hit(lg, a, sk, t, null).is_empty())
	lg._extra_seg = 0
	lg._direct_target = null
	lg._extra_hit = {}
	B.ZHANFENG_HALF_HIT = false
	_check("zf_last_full_with_switch_off", B.extra_segs(a, atk, 2) == 0)
	B.ZHANFENG_HALF_HIT = true
	var with_combo: Dictionary = a.equips[0].duplicate(true)
	XTianqiAffixRoll.set_affixes(with_combo, [_e("combo")])
	_put(a, 0, with_combo)
	_check("zf_last_full_when_combo_already_adds_hit", B.extra_segs(a, atk, 2) == 0)
	B.finish(lg)
	_check("zf_finish", not lg.has_meta(B.META))


func _dunfeng() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	var lg := _fight(s)
	var t: XEnemy = lg.enemies[0]
	var sk := _skill()
	_put(a, 0, null)
	var cri0 := a.cri
	var pre := lg.item_cri(a, sk, t)
	var it := _wear(s, a, "dunfeng")
	XTianqiAffixRoll.set_affixes(it, [_e("crit", 4, "perfect")])
	_put(a, 0, it)
	_check("df_cri_panel", a.cri >= cri0, [cri0, a.cri, pre])
	_check("df_no_crit", lg.item_cri(a, sk, t) == 0.0 and lg.item_cri_raw(a, sk, t) == 0.0)
	_check("df_bonus", absf(B.crit_bonus(a) - minf(0.15, a.cri * 0.3)) < 1e-9 and absf(_sum(B.damage_ops(sk, a, t), "finalAdd") - B.crit_bonus(a)) < 1e-9, [a.cri, B.crit_bonus(a)])
	var probe := {"cri": 0.5}
	for p in [[0.5, 0.15], [0.8, 0.24], [0.9, 0.25], [3.0, 0.25]]:
		var d := it.duplicate(true)
		d.traits = [{"code": 22, "dataId": 2, "value": float(p[0]) * 4.0}]
		_put(a, 0, d)
		_check("df_curve_%s" % p[0], absf(B.crit_bonus(a) - minf(0.15, a.cri * 0.3)) < 1e-9 and B.crit_bonus(a) <= 0.15, [a.cri, B.crit_bonus(a), probe])
	_put(a, 0, it)
	# 必中：物理、魔法、闪避 100% 的敌人；回能类（不打人）不管
	_check("df_sure", lg.item_hit(a, sk, t) == 1.0 and lg.item_eva(a, sk, t) == 0.0)
	var poor := _skill(98774)
	poor.successRate = 1
	_check("df_sure_low_rate", lg.item_hit(a, poor, t) == 1.0)
	var heal := _skill(98775, 3)
	heal.successRate = 50
	_check("df_heal_not", not B.sure_hit(lg, a, heal, t) and not B.sure_hit(lg, a, sk, lg.actors[1]))
	_check("df_not_certain", not XBattleLogic.certain_hit(a, sk))  # 只管命中，不免反击反射；D344 的角色必中名单没动
	_put(a, 0, null)
	_check("df_off_body", lg.item_hit(a, poor, t) < 1.0)
	# 灰印（没有暴击）下照样转
	_put(a, 0, it)
	lg.set_meta("t773", 1)
	var landed := 0
	var never := true
	for k in 40:
		t.recover_all()
		var h := lg.apply(a, sk, t)
		landed += 1 if float(h.hp) > 0.0 else 0
		never = never and not bool(h.get("critical", false))
	t.recover_all()
	_check("df_crits_never", landed > 0 and never, landed)
	# 记账本：增伤进③伤害加成池，没有多出来的乘数
	var d0 := XDamage.preview_detail(sk, a, t, {"tianqi_logic": lg})
	B.ENABLED = false
	var d1 := XDamage.preview_detail(sk, a, t, {"tianqi_logic": lg})
	B.ENABLED = true
	_check("df_damage_up", float(d0.value) > float(d1.value) and B.crit_bonus(a) > 0.0, [d0.value, d1.value, B.crit_bonus(a)])
	_check("df_no_mul", B.damage_ops(sk, a, t).all(func(o): return str(o.op) == "add"))
	_check("df_ledger_clean", L.violations.is_empty(), L.violations)


func _zhihu() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	var it := _wear(s, a, "zhihu")
	var atk := a.attack_skill()
	XTianqiAffixRoll.set_affixes(it, [_e("skill_damage", 4, "perfect")])
	_put(a, 0, it)
	var lg := _fight(s)
	var t: XEnemy = lg.enemies[0]
	var with := _sum(XTianqiAffixBattle.damage_ops(atk, a, t), "normalAdd")
	B.ENABLED = false
	var without := _sum(XTianqiAffixBattle.damage_ops(atk, a, t), "normalAdd")
	var as_skill := _sum(XTianqiAffixBattle.damage_ops(_skill(), a, t), "normalAdd")
	B.ENABLED = true
	_check("zh_skill_dmg", with > 0.0 and without == 0.0 and with == as_skill, [with, without, as_skill])
	_check("zh_still_attack", a.is_attack(atk) and B.is_skill(a, atk))
	# 三段普攻只回一次
	var sw := it.duplicate(true)
	sw.traits = [{"code": 34, "dataId": 0, "value": 2}]
	_put(a, 0, sw)
	a.tp = 0.0
	a.mp = 0.0
	var r := {"missed": false, "evaded": false, "hp": 10.0}
	B.act_begin(lg, a, atk)
	B.after_apply(lg, a, atk, t, {"missed": true, "evaded": false, "hp": 0.0})
	_check("zh_miss_none", a.tp == 0.0 and a.mp == 0.0)
	for i in 3:
		B.after_apply(lg, a, atk, t, r)
	_check("zh_once", a.tp == 10.0 and a.mp == floorf(a.mmp * 0.05), [a.tp, a.mp, a.mmp])
	B.main_end(lg)
	B.after_apply(lg, a, atk, t, r)
	B.act_end(lg)
	B.after_apply(lg, a, atk, t, r)
	_check("zh_not_main", a.tp == 10.0, a.tp)
	B.act_begin(lg, a, _skill())
	B.after_apply(lg, a, _skill(), t, r)
	B.act_end(lg)
	_check("zh_skill_none", a.tp == 10.0)
	# 实跑：两次出手回两次（别的 TP 来源用摘掉武器的同一次出手扣掉；T863 指虎多打的一下自己也回 TP，关掉再比）
	XTianqiAttackLine.ZHIHU = false
	_put(a, 0, null)
	a.tp = 0.0
	a.mp = 0.0
	lg.act(a, atk, t)
	var tp0 := a.tp
	var mp0 := a.mp
	_put(a, 0, it)
	a.tp = 0.0
	a.mp = 0.0
	lg.act(a, atk, t)
	XTianqiAttackLine.ZHIHU = true
	_check("zh_real", a.tp - tp0 == 10.0 and a.mp - mp0 == floorf(a.mmp * 0.05), [a.tp, tp0, a.mp, mp0])


func _upgrade() -> void:
	var s := _state()
	s.gold = 1000000
	var a: XActor = s.members()[0]
	var it := B.make("zhanfeng", "trial", s, _rng())
	s.register_gear(it)
	s.gear.append(it)
	it.tianqi_affixes[2]["absorbed"] = true
	XTianqiAffixRoll.set_affixes(it, it.tianqi_affixes)
	it.equipment["augmentSlots"] = ["1"]
	it["augmentSlotItems"] = [{"id": 5}]
	it["alien"] = {"prefix": "t", "tq": {"level": "x"}}
	var id := str(it.instanceId)
	var keep: Array = (it.tianqi_affixes as Array).duplicate(true)
	var price: Dictionary = B.upgrade_price()
	var mats: Array = price.items
	var fill_mats := func(extra := 0):
		for m in mats:
			s.items[int(m.id)] = int(m.count) + extra
	_check("up_no_mat", B.upgrade(s, it, _rng()).has("error") and B.stage_of(it) == "trial" and it.tianqi_affixes.size() == 5, B.upgrade_error(s, it))
	fill_mats.call(1)
	var other := B.make("zhanfeng", "trial", s, _rng())
	_check("up_not_owned", B.upgrade_error(s, other) != "")
	var r := B.upgrade(s, it, _rng())
	_check("up_ok", r.has("ok") and (r.ok as Array).size() == 1 and mats.all(func(m): return s.item_count(int(m.id)) == 1), r)
	_check("up_same_item", str(it.instanceId) == id and s.gear.any(func(x): return is_same(x, it)) and B.stage_of(it) == "seal" and it.name == "斩风" and XTianqiAffixRoll.quality_key(it) == "buxiu" and str(it.meta.req_level) == "75", [it.name, it.meta])
	_check("up_keeps", (it.tianqi_affixes as Array).slice(0, 5) == keep and XTianqiWeaponAbsorb.used(it) == 1 and XTianqiWeaponAbsorb.cap(it) == 2 and it.augmentSlotItems == [{"id": 5}] and it.alien.prefix == "t", it.tianqi_affixes)
	var keys := {}
	for x in it.tianqi_affixes:
		keys[x.key] = true
	_check("up_six_unique", it.tianqi_affixes.size() == 6 and keys.size() == 6 and int(it.tianqi_affixes[5].tier) == 4)
	_check("up_desc", str(it.description).begins_with(B.desc_of(B.weapon("zhanfeng"))) and str(it.description).split("\n").size() == str(B.weapon("zhanfeng").desc).split("\n").size() + 6, it.description)
	var fresh := B.make("zhanfeng", "seal", s, _rng())
	_check("up_base", XTianqiGear.param_of(it, 2) == XTianqiGear.param_of(fresh, 2))
	_check("up_twice", B.upgrade_error(s, it) != "")
	# 第 6 条：多掷几把，不重名、不超层上限
	var bad := []
	for n in 300:
		var w := B.make("dunfeng", "trial", s, _rng(1000 + n))
		s.gear.append(w)
		fill_mats.call(0)
		B.upgrade(s, w, _rng(5000 + n))
		var uniq := {}
		var layers := {}
		for x in w.tianqi_affixes:
			uniq[x.key] = true
			var ly := str(T.affix(str(x.key)).layer)
			layers[ly] = int(layers.get(ly, 0)) + 1
		if uniq.size() != 6 or int(layers.get("special", 0)) > 3 or int(layers.get("legendary", 0)) > 1:
			bad.append(w.tianqi_affixes.map(func(x): return x.key))
		s.gear.erase(w)
	_check("up_300", bad.is_empty(), bad.slice(0, 2))
	# 穿着升：等级不够拒、够了当场换底子
	fill_mats.call(0)
	var worn := B.make("zhihu", "trial", s, _rng())
	s.register_gear(worn)
	_put(a, 0, worn)
	a._lv = 70
	_check("up_worn_low", B.upgrade_error(s, worn) != "")
	a._lv = 80
	_put(a, 0, worn)
	var before := a.atk
	_check("up_worn_ok", B.upgrade(s, worn, _rng()).has("ok") and a.atk > before, [before, a.atk])
	# 存档派生：同一存档同一把，读档再升第 6 条一样
	fill_mats.call(0)
	var d1 := B.make("dunfeng", "trial", s, _rng())
	s.register_gear(d1)
	s.gear.append(d1)
	var snap := JSON.stringify(s.to_dict())
	B.upgrade(s, d1)
	var b := XState.from_dict(JSON.parse_string(snap))
	XState.current = b
	var d2: Dictionary = b.gear.filter(func(x): return str(x.get("instanceId", "")) == str(d1.instanceId))[0]
	B.upgrade(b, d2)
	_check("up_seeded", d1.tianqi_affixes[5].key == d2.tianqi_affixes[5].key and d1.tianqi_affixes[5].grade == d2.tianqi_affixes[5].grade, [d1.tianqi_affixes[5], d2.tianqi_affixes[5]])
	XState.current = s


## 攻次打出来的段：器灵随击（监听 hit 里 strike）不再引出 hit，次数等于本人打出来的段数
func _qiling() -> void:
	var J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
	var Q := preload("res://modes/xiyou/core/tianqi_qiling.gd")
	J.ENABLED = true
	var s := _state()
	var a: XActor = s.members()[0]
	var sw := _wear(s, a, "zhanfeng")
	var lg := _fight(s)
	Q.start(lg)
	var t: XEnemy = lg.enemies[0]
	var seen := [0, 0, 0]
	Q.LISTENERS = [func(event: String, logic, ctx: Dictionary):
		if event == "hit":
			seen[0] += 1
			seen[1] += 1 if ctx.main else 0
			var r: Dictionary = Q.strike(logic, ctx.u, ctx.t, 100.0, {})
			if not r.is_empty():
				seen[2] += 1]
	var hits: Array = _hits(lg.act(a, a.attack_skill(), t), a).filter(func(x): return not x.get("qiling_log", false))
	_check("ql_count", int(seen[0]) == hits.size() and int(seen[1]) == int(seen[0]) and hits.size() >= 2 and int(seen[2]) <= int(seen[0]), [seen, hits.size()])
	_check("ql_no_hit_from_strike", int(B._unit(lg, a).hits) == hits.size(), [B._unit(lg, a), hits.size()])
	Q.LISTENERS = []
	Q.finish(lg)
	J.ENABLED = false
	_check("ql_item", B.mark_of(sw).key == "zhanfeng")



# ---- R1（小o 复核四条） ----

func _red() -> Dictionary:
	var red := {"kind": "weapon", "name": "t", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1, "wtypeId": 2, "base": 1, "id": 1, "note": "", "meta": {}}
	XTianqiQiyinEffects.mark(red, {"kind": "weapon", "seal": "hong", "key": "fixture_red_school"})
	return red


## 甚尔：红印单独 +1、红印＋连击还是 +1（begin 记的段数、真打出来的段数都看）
func _r1_toji() -> void:
	XTianqiAttackLine.TOJI_WHOLE = false  # T863 起甚尔不加段、改整套伤害（xiyou_tianqi_attack_line 测）；这里测关掉以后的段数
	var s := _state(true, XToji.ACTOR)
	var a: XActor = s.actor(XToji.ACTOR)
	a.change_level_mv(80)
	a.refresh_passive()
	_put(a, 1, null)
	var base := {}
	for spec in [["none", 0], ["red", 1], ["red_combo", 1], ["combo", 1], ["red_cap_off", 0]]:
		var it = null
		if spec[0] != "none":
			it = _red() if str(spec[0]).begins_with("red") else B.make("dunfeng", "seal", s, _rng())
			s.register_gear(it)
			if str(spec[0]).ends_with("combo"):
				XTianqiAffixRoll.set_affixes(it, [_e("combo")])
			elif spec[0] == "combo":
				XTianqiAffixRoll.set_affixes(it, [_e("combo")])
		_put(a, 0, it)
		L.EQUIP_HITS = spec[0] != "red_cap_off"
		var lg := _fight(s)
		a.recover_all()
		for id in XToji.MAIN:
			var main: Dictionary = XDB.rec("Skills", id)
			var t: XEnemy = lg.enemies[0]
			var list := [t]
			XToji.begin(lg, a, main, list)
			var n := int(XToji.action.extra) - (1 if int(XToji.action.borrow) == 0 else 0)
			var planned := int(XToji.action.count)
			XToji.action = {}
			if spec[0] == "none":
				base[id] = n
			else:
				_check("r1_toji.%s.%d" % [spec[0], id], n == int(base[id]) + int(spec[1]), [base[id], n, planned])
			_check("r1_toji_ai.%s.%d" % [spec[0], id], int(XToji.ai_profile(a, main).extra) == n)
		# 真打：游云五段起，黑闪觉醒、武器库借来的那段扣掉
		var id0: int = XToji.MAIN[0]
		XBlackFlash.clear(lg, a)
		var got := -1
		for k in 12:  # 借到武器库（游云）的那次多 1 段，重打
			XBlackFlash.clear(lg, a)
			var logs := lg.act(a, XDB.rec("Skills", id0), lg.enemies[0])
			if _hits(logs, a).any(func(h): return XToji.RANDOM.has(int(h.skill.get("id", 0)))):
				continue
			got = _hits(logs, a).filter(func(h): return int(h.skill.get("id", 0)) == id0).size()
			break
		_check("r1_toji_real." + str(spec[0]), got == 5 + int(base[id0]) + int(spec[1]), [got, base[id0]])
	L.EQUIP_HITS = true
	XTianqiAttackLine.TOJI_WHOLE = true


## 钝锋：黑闪、必爆都不暴击，黑闪本身照出；换别的武器照旧暴
func _r1_black_flash() -> void:
	var s := _state(true, XSukuna.ACTOR)
	var a: XActor = s.actor(XSukuna.ACTOR)
	a.change_level_mv(80)
	a.refresh_passive()
	for worn in [true, false]:
		_put(a, 0, null)
		if worn:
			_wear(s, a, "dunfeng")
		var flash := 0
		var flash_crit := 0
		var crit := 0
		var lg := _fight(s)
		for k in 80:
			a.recover_all()
			lg.enemies[0].recover_all()
			for h in _hits(lg.act(a, a.attack_skill(), lg.enemies[0]), a):
				var fl: bool = h.get("custom_popups", []).any(func(p): return str(p.text).begins_with("黑闪"))
				flash += 1 if fl else 0
				flash_crit += 1 if fl and bool(h.critical) else 0
				crit += 1 if bool(h.critical) else 0
		if worn:
			_check("r1_flash_no_crit", flash > 0 and crit == 0, [flash, crit])
		else:
			_check("r1_flash_other_crit", flash > 0 and flash_crit == flash, [flash, flash_crit])
		# 暴伤加成跟着失效：黑闪段的钩子不加
		XBlackFlash.hit = {"target": lg.enemies[0], "boost": true, "increment": 1.0, "no_crit": B.no_crit(lg, a)}
		XBlackFlash.cast = {"actor": a}
		_check("r1_flash_ops.%s" % worn, XBlackFlash.damage_ops(lg.enemies[0]).is_empty() == worn and XBlackFlash.tq_ops(a, lg.enemies[0]).is_empty() == (worn or XBlackFlash.tq_crit(a) <= 0.0) and XBlackFlash.boosted(lg.enemies[0]) != worn)
		XBlackFlash.hit = {}
		XBlackFlash.cast = {}
		var other: XActor = s.members()[1]  # 宿傩的招离开施放帧直接结算是 0，必爆换个人看
		_put(other, 0, null)
		if worn:
			_wear(s, other, "dunfeng")
		XStateEffects.force_critical = true
		var fr := []
		for k in 20:
			lg.enemies[0].recover_all()
			var h := lg.apply(other, other.attack_skill(), lg.enemies[0])
			if not bool(h.missed) and not bool(h.evaded):
				fr.append([bool(h.critical), h.hp])
		XStateEffects.force_critical = false
		_check("r1_force.%s" % worn, not fr.is_empty() and fr.all(func(x): return x[0] != worn), fr.slice(0, 3))


## 指虎：主动普攻吃技能伤，反击、派生、别人行动里的普攻不吃
func _r1_counter() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	var it := _wear(s, a, "zhihu")
	var atk := a.attack_skill()
	var hp := func(kind: String, affixed: bool) -> float:
		XTianqiAffixRoll.set_affixes(it, [_e("skill_damage", 4, "perfect")] if affixed else [])
		_put(a, 0, it)
		a.recover_all()
		var lg := _fight(s)  # 词条是开战时取的，换词条要重开一场
		var t: XEnemy = lg.enemies[0]
		lg._rule()._rng.seed = 99
		var logs := []
		match kind:
			"main":
				logs = lg.act(a, atk, t)
			"counter":
				B.act_begin(lg, t, t.attack_skill())
				logs = lg._counter_attack(t, a)
				B.act_end(lg)
			"counter_bare":
				logs = lg._counter_attack(t, a)
			"derived":
				B.act_begin(lg, a, atk)
				logs = XTianqiQiyinEffects._derived(lg, a, atk, t, 1.0)
				B.act_end(lg)
			"follow":
				B.act_begin(lg, a, atk)
				B.main_end(lg)
				logs = lg._invoke(a, atk, t)
				B.act_end(lg)
		var sum := 0.0
		for h in _hits(logs, a):
			sum += float(h.hp)
		return sum
	for kind in ["main", "counter", "counter_bare", "derived", "follow"]:
		var off: float = hp.call(kind, false)
		var with: float = hp.call(kind, true)
		_check("r1_zh_" + kind, off > 0.0 and (with > off if kind == "main" else with == off), [off, with])
	XTianqiAffixRoll.set_affixes(it, [_e("skill_damage", 4, "perfect")])
	_put(a, 0, it)
	var lg := _fight(s)
	var t: XEnemy = lg.enemies[0]
	# 三个消费点同一个判定：估伤算、结算里只认直接命中
	_check("r1_zh_preview", B.is_skill(a, atk) and B.attack_as_skill(a, atk))
	lg._hit_direct = false
	_check("r1_zh_sites_off", not B.is_skill(a, atk) and not B.attack_as_skill(a, atk) and B.is_skill(a, _skill()) and _sum(XTianqiAffixBattle.damage_ops(atk, a, t), "normalAdd") == 0.0)
	lg._hit_direct = true
	_check("r1_zh_sites_on", B.is_skill(a, atk) and _sum(XTianqiAffixBattle.damage_ops(atk, a, t), "normalAdd") > 0.0)
	lg._hit_direct = null
	_check("r1_zh_clean", lg._direct_target == null)


## 斩风：流萤天火只记主目标的主动段；扩散、再释放、印记引爆不计也不消耗
func _r1_liuying() -> void:
	var s := _state(true, XLiuying.ACTOR)
	var a: XActor = s.actor(XLiuying.ACTOR)
	a.change_level_mv(80)
	a.refresh_passive()
	_wear(s, a, "zhanfeng")
	var lg: XBattleLogic = null
	for troop in range(2, 40):  # 找一个两只以上、开战都站着的敌群
		lg = XBattleLogic.new()
		lg.setup(troop, s)
		if lg.alive(lg.enemies).size() >= 2:
			break
	for e in lg.enemies:
		e.add_param(0, 1e12)
		e.recover_all()
	XAlienBattle.start(lg)
	var t: XEnemy = lg.enemies[0]
	var sk: Dictionary = XDB.rec("Skills", XLiuying.TIANHUO)
	var replayed := 0
	var bad := []
	for k in 60:
		lg.turn = k + 1
		a.recover_all()
		for e in lg.enemies:
			e.recover_all()
		var hits := _hits(lg.act(a, sk, t), a)
		var main_n := hits.filter(func(h): return is_same(h.target, t) and not bool(h.missed) and not bool(h.evaded)).size()
		var un: Dictionary = B._unit(lg, a)
		var own := 5 + (1 if XLiuying.learned(a, XLiuying.XING_HE) else 0)
		replayed += 1 if main_n > own else 0
		if hits.size() <= main_n or main_n < own or int(un.hits) != own or bool(un.armed) != (own >= 6) or bool(un.spent):
			bad.append([k, hits.size(), main_n, own, un.duplicate()])
	_check("r1_ly_main_only", bad.is_empty(), bad.slice(0, 3))
	_check("r1_ly_replay_seen", replayed > 0, replayed)
	# 再放一次：第一段攒满，后面主动段吃到，收尾用掉
	lg.act(a, sk, t)
	var un2: Dictionary = B._unit(lg, a)
	_check("r1_ly_second", bool(un2.armed) and bool(un2.spent) and int(un2.hits) == 6, un2)
	_check("r1_ly_clean", not XLiuying.sub)


func _off() -> void:
	var s := _state()
	var it := B.make("dunfeng", "seal", s, _rng())
	var zf := B.make("zhanfeng", "seal", s, _rng())
	var zh := B.make("zhihu", "seal", s, _rng())
	var plain := _state(false)
	XState.current = plain
	var a: XActor = plain.members()[0]
	_check("west_make_none", B.make("zhanfeng", "seal", plain).is_empty() and B.upgrade_error(plain, it) != "")
	var lg := _fight(plain)
	var t: XEnemy = lg.enemies[0]
	for w in [it, zf, zh]:
		_put(a, 0, w)
		_check("west_fx_none." + str(w.breaker.key), ["attack_times", "no_crit", "sure_hit", "attack_as_skill"].all(func(c): return not B.has(a, c)) and B.damage_ops(_skill(), a, t).is_empty() and not B.no_crit(lg, a) and not B.sure_hit(lg, a, _skill(), t))
	lg.act(a, a.attack_skill(), t)
	_check("west_no_store", not lg.has_meta(B.META) and not L.equip_hits_on())
	# 西游档的攻次照原样：两件特性 34 的装备叠成 2
	var two := {"kind": "armor", "name": "t", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [{"code": 34, "dataId": 0, "value": 2}], "etypeId": 10, "atypeId": 1, "base": 1, "id": 1, "note": "", "meta": {}}
	_put(a, 0, null)
	var base := a.attack_times_add()
	_put(a, 9, two)
	_check("west_trait34_free", a.attack_times_add() == base + 2.0, [base, a.attack_times_add()])
	XState.current = s
	var b: XActor = s.members()[0]
	_put(b, 0, it)
	B.ENABLED = false
	_check("switch_off", not B.has(b, "no_crit") and B.make("zhanfeng", "seal", s).is_empty())
	B.ENABLED = true
