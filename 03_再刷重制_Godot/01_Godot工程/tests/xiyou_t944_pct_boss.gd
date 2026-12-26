extends Node
## 【cc·T944】按血量扣、首领无效的招（枭雄霸气 1067、过饱和心意注射 5625、唐三寄生 7021、灰镰处决）认首领跟每回合 5% 封顶同一口径（XTianqiSkills.pct_boss）。
## 逐招真出手：四骑士、26 层银角（530，boss_difficulty_boss 为假）、双首领深渊的第二只、副本工会、低层副本、26 层替身、30 层变身后（538）、28 层守层者不按血量扣；小怪照扣；不按血量算的那份伤害一点不差；西游档走原判定。
## 每格开关开／关各开一场新战斗、同一种子，两次差的就是按血量扣的那一份。

const LINEUP := [38, 120, 105, 1, 2]
const F26 := 462
const F28 := 464
const F30 := 466
const MOB := 2
## [技能, 角色, 占最大生命的比例]（目标满血，唐三的当前生命＝最大生命）
const SKILLS := {"caocao": [1067, 38, 0.01], "sigewinne": [5625, 120, 0.03], "tangsan": [7021, 105, 0.03]}
const TARGETS := ["war", "famine", "death", "plague", "f26", "f30_transform", "f28", "abyss1", "abyss2", "goert1", "goert2", "guild", "low", "standin", "mob"]
## 靠敌人号认的目标 → [敌群, 敌人号]：双首领深渊两只都打、副本工会、低层副本、26 层替身
const BY_ID := {"f26": [F26, 530], "abyss1": [720, 839], "abyss2": [720, 840], "goert1": [345, 385], "goert2": [349, 390], "guild": [669, 753], "low": [20, 19], "standin": [761, 886]}
const KNIGHTS := ["war", "famine", "death", "plague"]
const LEAKED := ["war", "famine", "death", "plague", "f26", "abyss2", "goert1", "goert2", "guild", "low", "standin"]  # 原判定（boss_difficulty_boss）漏掉的

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state(tianqi: bool) -> XState:
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", LINEUP)
		XTianqi.take_pending()
		for id in LINEUP:
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	else:
		s = XState.new_game(3, 1, [1])
		for id in [38, 120, 105]:
			s.add_actor(id)
	for i in range(1, 9):
		s.flags["DCultyL%d" % i] = i == (XTianqi.legacy_of("jianxian") if tianqi else 3)
	s.map_id = 4
	XState.current = s
	return s


## 开一场，返回 [战斗, 目标]
func _open(kind: String, s: XState) -> Array:
	# 血抬高：面板伤害打不死、不触发残血机制，两次的差只剩按血量那份。这几只本来血就到 1e14，再抬会超出浮点精度，面板伤害记不上
	if XEnemy.measure_hp_mult > 1000.0 and kind in ["abyss1", "abyss2", "standin"]:
		XEnemy.measure_hp_mult = 1.0
	var troop := MOB
	match kind:
		"f28": troop = F28
		"f30_transform": troop = F30
		"mob": troop = MOB
		_ when BY_ID.has(kind): troop = int(BY_ID[kind][0])
		_:
			XTianqiHorsemen.prepare(kind, s, "body")
			troop = int(XTianqiLine.data(kind).shell_troop)
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create("t944pct"))
	if kind == "f30_transform":
		lg.enemy_transform(0, 538)
	var t: XEnemy = null
	for e in lg.enemies:
		if t != null or not e.is_alive() or e.hidden:
			continue
		if e.enemy_id == int(BY_ID[kind][1]) if BY_ID.has(kind) else (kind not in KNIGHTS or bool(e.horseman.get("knight", false))):
			t = e
	return [lg, t]


func _actor(lg: XBattleLogic, id: int) -> XActor:
	for a in lg.actors:
		if a.actor_id == id:
			return a
	return null


## 新局、新战斗、同种子真放一招，返回目标掉的血
func _cast(kind: String, key: String, wide: bool, tianqi := true) -> Dictionary:
	XTianqiSkills.PCT_BOSS_WIDE = wide
	var s := _state(tianqi)
	var mult := XEnemy.measure_hp_mult
	var o := _open(kind, s)
	var lg: XBattleLogic = o[0]
	var t: XEnemy = o[1]
	var a := _actor(lg, int(SKILLS[key][1]))
	if a == null and not tianqi:
		a = lg.actors[0]  # 西游档希格雯不能直接入队，换人放同一招
	if t == null or a == null:
		print("FAIL fixture ", kind, " ", key, " ", lg.enemies.map(func(e): return [e.enemy_id, e.hidden]), " ", lg.actors.map(func(x): return x.actor_id))
		XEnemy.measure_hp_mult = mult
		return {}
	a.mp = maxf(a.mmp, 1e6)  # 西游档原式要 3000 魔
	a.tp = 100.0
	t.shield = 0.0
	t.hp = t.mhp
	lg.random = XBattleRandom.create("t944cast")
	lg.act(a, XDB.skill_for(a, int(SKILLS[key][0])), t)
	var out := {"loss": float(t.mhp) - float(t.hp), "mhp": float(t.mhp), "flag": t.boss_difficulty_boss, "id": t.enemy_id, "name": t.display_name(), "water_immune": XTianqiElements.floor_deck(s, int({"f26": 26, "f28": 28, "f30_transform": 30}.get(kind, 0))).immune.has(14)}
	lg.end_battle(1)
	XEnemy.measure_hp_mult = mult
	XTianqiSkills.PCT_BOSS_WIDE = true
	return out


func _run() -> void:
	_check("switch.default_on", XTianqiSkills.PCT_BOSS_WIDE == true, XTianqiSkills.PCT_BOSS_WIDE)  # 要在任何赋值之前
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	XEnemy.measure_hp_mult = 100000.0  # 见 _open
	_skills()
	XEnemy.measure_hp_mult = 1000.0  # 西游档守层者血本来就有 2e15
	_xiyou()
	XEnemy.measure_hp_mult = 1.0
	_scythe()
	XTianqiSkills.PCT_BOSS_WIDE = true
	XEnemy.force_roll = -1.0
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _skills() -> void:
	for key in SKILLS:
		var pct := float(SKILLS[key][2])
		for kind in TARGETS:
			var on := _cast(kind, key, true)
			var off := _cast(kind, key, false)
			if on.is_empty() or off.is_empty():
				_check("%s.%s.fixture" % [key, kind], false, [on, off])
				continue
			var leaked: bool = not bool(on.flag) and kind != "mob"  # 原判定漏掉的，见 LEAKED
			print("PCT %s %s %s(%d) 改前 %.3f%% 改后 %.3f%%" % [key, kind, on.name, on.id, off.loss / off.mhp * 100.0, on.loss / on.mhp * 100.0])
			var part := floorf(float(on.mhp) * pct)
			if kind == "mob":
				_check("%s.mob_still_hit" % key, is_equal_approx(on.loss, off.loss) and on.loss >= part, [on, off])
			else:
				_check("%s.%s_immune" % [key, kind], on.loss < part * 0.5, [on, off, part])  # 剩下的只有面板伤害
				_check("%s.%s_diff_is_pct_part" % [key, kind], absf(off.loss - on.loss - (part if leaked else 0.0)) <= maxf(4.0, part * 1e-6), [on, off, part])
				if key != "tangsan":
					_check("%s.%s_panel_damage_kept" % [key, kind], on.loss > 0.0 or (key == "sigewinne" and bool(on.water_immune)), on)  # 希格雯这招是水属性，抽到免疫水的层本来就打 0
			if kind in LEAKED:
				_check("%s.%s_was_leaking" % [key, kind], leaked, on)


func _scythe() -> void:
	XTianqiQiyinEffects.ENABLED = true
	for kind in TARGETS:
		var died := []
		for wide in [true, false]:
			XTianqiSkills.PCT_BOSS_WIDE = wide
			var o := _open(kind, _state(true))
			var lg: XBattleLogic = o[0]
			var t: XEnemy = o[1]
			XTianqiQiyinEffects.start(lg)
			var u: XActor = lg.actors[0]
			var sk := u.attack_skill()
			XTianqiQiyinEffects._store(lg).fx[u] = {"execute_normal": {"below_pct": 15}}
			XTianqiQiyinEffects.begin_action(lg, u, sk)
			t.immortal = false
			t.shield = 0.0
			t.hp = floorf(t.mhp * 0.1)
			var h := float(t.hp)
			XTianqiQiyinEffects.after_apply(lg, u, sk, t, {"hp": 1.0})
			died.append(float(t.hp) < h)
			lg.end_battle(1)
		XTianqiSkills.PCT_BOSS_WIDE = true
		print("SCYTHE %s 改前处决 %s 改后处决 %s" % [kind, died[1], died[0]])
		_check("scythe.%s" % kind, died[0] == (kind == "mob") and died[1] == (kind == "mob" or kind in LEAKED), died)


func _xiyou() -> void:
	for key in SKILLS:
		for kind in ["f26", "f28", "mob"]:
			var on := _cast(kind, key, true, false)
			var off := _cast(kind, key, false, false)
			_check("xiyou.%s.%s_unchanged" % [key, kind], not on.is_empty() and str(on) == str(off), [on, off])
		if key != "tangsan":  # 西游档原式照扣，守层者也扣（枭雄霸气 3%、过饱和 15%＋5%）
			var x := _cast("f28", key, true, false)  # 过饱和的原版序列只对第一个目标扣，用单首领的层
			_check("xiyou.%s.still_cuts_boss" % key, x.loss >= floorf(x.mhp * 0.03), x)
