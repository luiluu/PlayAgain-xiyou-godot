extends Node
## T793 七印追加伤（疫、判决、落星、溢出、处决）不绕过首领机制锁专项：七首之龙段底锁、生存战骑士锁血、混子之盾累计。
## 真首领（七首之龙、战争生存战骑士、瘟疫骑士）＋真七印装备（白印疫、殉印判决）走真入口（end_turn／begin_action→after_apply／_star_fall）。
## 每块都有反向：普通敌人不受锁（数值不变）、西游档不动。

var results: Array = []


func _ready() -> void:
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _weak() -> Array:
	return XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


func _state() -> XState:
	var lineup := _weak().slice(0, 5)
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	XState.current = s
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = "war"
	XTianqiWarLine.progress(s)["stage"] = XTianqiWarLine.STAGE_DONE
	for id in lineup:
		var a := s.actor(id)
		a.add_param(0, 20000000.0)
		a.add_param(2, 50000.0)
		a.recover_all()
	return s


func _dragon_fight() -> XBattleLogic:
	var s := _state()
	XTianqiQiyinDragonRun.prepare("jianxian")
	var lg := XBattleLogic.new()
	lg.setup(int(XTianqiQiyinDragonRun.fight_info().troop), s)
	return lg


func _knight(line: String, mode := "body") -> XBattleLogic:
	XTianqiHorsemen.prepare(line, _state(), mode)
	var lg := XBattleLogic.new()
	lg.setup(0, XState.current)
	return lg


func _plain() -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(2, _state())
	return lg


func _wear(a: XActor, m: Dictionary) -> void:
	a.keep_unequippable = true
	var inst := XGear.create("weapon", 1, XState.current)
	if inst.is_empty():
		inst = {"kind": "weapon", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1}
	XTianqiQiyinEffects.mark(inst, m)
	a.equips[0] = inst
	a.param_mark_dirty()
	a.param_refresh()


func _hit() -> Dictionary:
	return {"id": 99999, "scope": 1, "damage": {"type": 1, "elementId": 0, "critical": true, "variance": 0, "formula": "1"}, "effects": [], "stypeId": 1, "mpCost": 0, "tpCost": 0}


## 白印疫：叠很多层，回合末结算
func _plague(lg: XBattleLogic, t: XBattler) -> void:
	var a: XActor = lg.actors[0]
	_wear(a, {"kind": "weapon", "seal": "bai", "wtype": "hidden"})
	XTianqiQiyinEffects.start(lg)
	XTianqiQiyinEffects.add_plague(lg, a, t, 30)
	XTianqiQiyinEffects.end_turn(lg)


## 殉印判决：攻击时追加最大生命百分比（最大生命拉大，保证一下超过要保的线）
func _judgment(lg: XBattleLogic, t: XBattler) -> void:
	var a: XActor = lg.actors[0]
	_wear(a, {"kind": "weapon", "seal": "xun", "wtype": "blunt"})
	a.add_param(0, 20000000.0)
	a.recover_all()
	XTianqiQiyinEffects.start(lg)
	var sk := _hit()
	XTianqiQiyinEffects.begin_action(lg, a, sk)
	XTianqiQiyinEffects.after_apply(lg, a, sk, t, {"hp": 100.0})
	XTianqiQiyinEffects.end_action(lg, a, sk)


func _run() -> void:
	XMessageBox.auto = true
	_dragon()
	_survival()
	_hunzi()
	_plain_enemy()
	_corrosion()
	_xiyou()
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", x.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _dragon() -> void:
	var lg := _dragon_fight()
	var d := XTianqiQiyinDragonRun.dragon(lg)
	var floor0 := float(XTianqiQiyinDragonRun.fight(lg).floors[0])
	d.hp = floor0 + 5.0
	_plague(lg, d)
	_check("dragon_plague_floor", d.hp == floor0 and d.is_alive(), [d.hp, floor0])
	lg.end_battle(0)
	lg = _dragon_fight()
	d = XTianqiQiyinDragonRun.dragon(lg)
	d.hp = floor0 + 5.0
	_judgment(lg, d)
	_check("dragon_judgment_floor", d.hp >= floor0 and d.is_alive(), [d.hp, floor0])
	_check("dragon_judgment_took", d.hp < floor0 + 5.0 or d.shield > 0.0, d.hp)
	lg.end_battle(0)
	lg = _dragon_fight()
	d = XTianqiQiyinDragonRun.dragon(lg)
	d.hp = floor0 + 5.0
	for i in 12:
		XTianqiQiyinEffects._star_fall(lg, lg.actors[0], 1e12)
	_check("dragon_star_floor", d.hp == floor0, [d.hp, floor0])
	lg.end_battle(0)
	lg = _dragon_fight()
	d = XTianqiQiyinDragonRun.dragon(lg)
	d.hp = floor0 + 5.0
	XTianqiQiyinEffects._lose_hp(lg, d, 1e12, [])  # 溢出／处决共用的扣血入口
	_check("dragon_lose_hp_floor", d.hp == floor0, [d.hp, floor0])
	lg.end_battle(0)


func _survival() -> void:
	var lg := _knight("war", "survival")
	var k = XTianqiHorsemen.fight(lg).knight
	k.hp = 10.0
	_plague(lg, k)
	_check("survival_plague_lock", k.hp == 1.0 and k.is_alive(), k.hp)
	lg.end_battle(0)
	lg = _knight("war", "survival")
	k = XTianqiHorsemen.fight(lg).knight
	k.hp = 10.0
	_judgment(lg, k)
	_check("survival_judgment_lock", k.hp == 1.0 and k.is_alive(), k.hp)
	lg.end_battle(0)
	lg = _knight("war", "survival")
	k = XTianqiHorsemen.fight(lg).knight
	k.hp = 10.0
	for i in 12:  # 落星元素是随机掷的，掷到对这个骑士没伤害的元素就再来
		XTianqiQiyinEffects._star_fall(lg, lg.actors[0], 1e12)
	_check("survival_star_lock", k.hp == 1.0, k.hp)
	lg.end_battle(0)


func _hunzi() -> void:
	var lg := _knight("plague")
	var k = XTianqiHorsemen.fight(lg).knight
	var f: Dictionary = XTianqiHorsemen.fight(lg)
	f.shield_open = true
	f.shield_acc = 0.0
	var h0: float = k.hp
	XTianqiQiyinEffects._lose_hp(lg, k, 1234.0, [])
	_check("hunzi_shield_acc", float(f.shield_acc) > 0.0 and h0 - k.hp > 0.0, [f.shield_acc, h0 - k.hp])
	_check("hunzi_no_hit_mark", not f.get("hit_knight", {}).has(lg.actors[0]), f.get("hit_knight", {}))
	lg.end_battle(0)
	# 反向：盾没开不累计
	lg = _knight("plague")
	f = XTianqiHorsemen.fight(lg)
	f.shield_open = false
	XTianqiQiyinEffects._lose_hp(lg, f.knight, 1234.0, [])
	_check("hunzi_closed_no_acc", float(f.shield_acc) == 0.0, f.shield_acc)
	lg.end_battle(0)


func _plain_enemy() -> void:
	var lg := _plain()
	var e: XEnemy = lg.enemies[0]
	e.hp = 10.0
	XTianqiQiyinEffects._lose_hp(lg, e, 3.0, [])
	_check("plain_enemy_unchanged", e.hp == 7.0, e.hp)
	XTianqiQiyinEffects._lose_hp(lg, e, 1e9, [])
	_check("plain_enemy_dies", e.is_dead(), e.hp)
	lg.end_battle(0)
	# 反向：七首之龙最后一段不锁（floors 末项为 0）
	var ld := _dragon_fight()
	var d := XTianqiQiyinDragonRun.dragon(ld)
	d.hp = 100.0
	XTianqiQiyinDragonRun.fight(ld).cut = XTianqiQiyinDragonRun.fight(ld).floors.size() - 1
	XTianqiQiyinEffects._lose_hp(ld, d, 1e12, [])
	_check("dragon_last_segment_unlocked", d.is_dead(), d.hp)
	ld.end_battle(0)


func _xiyou() -> void:
	XState.current = XState.new()
	var lg := XBattleLogic.new()
	lg.setup(2, XState.current)
	var e: XEnemy = lg.enemies[0]
	var h: float = e.hp
	XTianqiQiyinEffects._lose_hp(lg, e, 5.0, [])
	_check("xiyou_untouched", e.hp == h - 5.0 or e.hp == h, [h, e.hp])


## 异化腐蚀每回合掉血（alien_battle.tick_corrosion）：敌方首领也认两道锁；我方和普通敌人照旧
func _corr(lg: XBattleLogic, t: XBattler) -> float:
	var id := XAlienBattle.corrosion_id()
	lg._state_add(t, id)
	var hp0: float = t.hp
	XAlienBattle.tick_corrosion(lg, t, 1, [])
	return hp0 - t.hp


func _corrosion() -> void:
	var lg := _knight("war", "survival")
	var k = XTianqiHorsemen.fight(lg).knight
	k.hp = 1.0
	_check("corr_survival_lock", _corr(lg, k) == 0.0 and k.hp == 1.0 and k.is_alive(), k.hp)
	lg.end_battle(0)
	lg = _knight("plague")
	k = XTianqiHorsemen.fight(lg).knight
	var f: Dictionary = XTianqiHorsemen.fight(lg)
	f.shield_open = true
	f.shield_acc = 0.0
	var lost := _corr(lg, k)
	_check("corr_hunzi_acc", lost == floorf(k.mhp * 0.02) and float(f.shield_acc) == lost, [lost, f.shield_acc])
	lg.end_battle(0)
	lg = _dragon_fight()
	var d := XTianqiQiyinDragonRun.dragon(lg)
	var floor0 := float(XTianqiQiyinDragonRun.fight(lg).floors[0])
	d.hp = floor0 + 1.0
	_corr(lg, d)
	_check("corr_dragon_floor", d.hp == floor0, [d.hp, floor0])
	lg.end_battle(0)
	# 反向：我方、普通敌人照旧扣 2% 最大生命
	lg = _plain()
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var want_a := floorf(a.mhp * 0.02)
	var want_e := floorf(e.mhp * 0.02)
	_check("corr_actor_same", _corr(lg, a) == want_a, want_a)
	_check("corr_plain_enemy_same", _corr(lg, e) == want_e, want_e)
	lg.end_battle(0)
	# 反向：盾没开的混子不累计；生存战骑士血多时照扣 2%
	lg = _knight("war", "survival")
	k = XTianqiHorsemen.fight(lg).knight
	_check("corr_survival_high_hp", _corr(lg, k) == floorf(k.mhp * 0.02), k.hp)
	lg.end_battle(0)
