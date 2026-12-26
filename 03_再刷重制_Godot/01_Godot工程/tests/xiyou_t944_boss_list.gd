extends Node
## 【cc·T944】启封首领判定（XTianqiCombat.is_boss）的全库断言。
## 一、t944_boss_list.json 把启封打得到的敌人逐只分好：boss 段每只必须判真，mob 段每只必须判假，敌人表里都有这只（名单写原名，启封会改名，名字由 启封首领名单.py 对），todo 必须空；
## 二、真敌群开场和变身：双首领深渊、副本工会、低层副本、26 层替身……场上每只跟名单一致；
## 三、敌人号认不出来的特殊战（四骑士、鸿钧、七印首领、七首之龙、五条悟影子、心魔）按真流程开场，本体真、援军假；
## 四、每回合 5% 封顶和「首领免疫」两处都跟着同一个函数走，西游档免疫只认原标记。
## 新加敌人没归类：07_开发环境/启封首领名单.py 会红，补进名单；归了首领而函数认不出：这里红。

const LINEUP := [38, 120, 105, 1, 2]
## [敌群, 变身后的敌人号（0＝不变身）]
const TROOPS := [[28, 0], [720, 0], [422, 0], [462, 0], [761, 0], [464, 0], [466, 538], [467, 929], [468, 929], [469, 930], [1, 0], [2, 0]]
const SEALS := {"bai": 52, "hong": 39, "hei": 8, "hui": 296, "xun": 138, "zhen": 333, "mo": 217}

var results: Array = []
var _list: Dictionary


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state(tianqi := true) -> XState:
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", LINEUP)
		XTianqi.take_pending()
		for id in LINEUP:
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	else:
		s = XState.new_game(3, 1, [1, 2])
	for i in range(1, 9):
		s.flags["DCultyL%d" % i] = i == (XTianqi.legacy_of("jianxian") if tianqi else 3)
	s.map_id = 4
	XState.current = s
	return s


func _open(troop: int, s: XState) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create("t944list"))
	return lg


func _who(e: XEnemy) -> Array:
	return [e.enemy_id, e.display_name(), e.hidden]


func _run() -> void:
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	_list = JSON.parse_string(FileAccess.get_file_as_string("res://tests/t944_boss_list.json"))
	_state()
	_all()
	_live()
	_special()
	_same_rule()
	XEnemy.force_roll = -1.0
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 名单逐只核
func _all() -> void:
	_check("list.todo_empty", _list.todo.is_empty(), _list.todo)
	_check("list.sizes", _list.boss.size() >= 590 and _list.mob.size() >= 220, [_list.boss.size(), _list.mob.size()])
	for want in [true, false]:
		var rows: Dictionary = _list.boss if want else _list.mob
		var wrong := []
		var gone := []
		for id in rows:
			var e := XEnemy.new()
			e.setup(int(id), 1)
			if XTianqiCombat.is_boss(e) != want:
				wrong.append([int(id), rows[id]])
			if str(XDB.rec("Enemies", int(id)).get("name", "")) == "":
				gone.append([int(id), rows[id]])
		_check("list.%s_all" % ("boss_true" if want else "mob_false"), wrong.is_empty(), wrong)
		_check("list.%s_exist" % ("boss" if want else "mob"), gone.is_empty(), gone)
	# 打不到的敌人也算上：原版两处判首领的说是，这里就得说是（只能更宽，不能更窄）
	var narrower := []
	for r in XDB.table("Enemies"):
		if r is Dictionary and int(r.get("id", 0)) > 0 and str(r.get("name", "")) != "":
			var e := XEnemy.new()
			e.setup(int(r.id), 1)
			var was := e.boss_difficulty_boss or XEnemy.boss_id(e.enemy_id) or XZhenqi.is_boss_enemy(e)
			e.boss_difficulty_boss = false  # 不靠开战标记
			if was and not XTianqiCombat.is_boss(e):
				narrower.append([int(r.id), r.name])
	_check("wider_than_old_rules", narrower.is_empty(), narrower)
	# 每个来源单独也要管用：现在的特殊战都借首领的敌人号当壳，换成小怪壳，只剩标记说它是首领
	var mob_rec: Dictionary = XDB.rec("Enemies", 1)
	for mark in ["", "knight", "hongjun", "dragon", "_qiyin_boss", "xinmo", "spar"]:
		var e := XEnemy.new()
		e.setup(1, 1)
		var rec := mob_rec.duplicate(true)
		if mark in ["hongjun", "dragon"]:
			rec["_ref"] = mark
		elif mark == "_qiyin_boss":
			rec[mark] = true
		elif mark == "xinmo":
			rec.merge({"_ref": "xinmo", "_xinmo_floor": 28})
		elif mark == "spar":
			e.spar_floor = 28
		e.horseman = {"rec": rec, "knight": mark == "knight"}
		_check("mark_alone.%s" % (mark if mark != "" else "none"), XTianqiCombat.is_boss(e) == (mark != ""), null)
	# T945：合成的小怪借首领、守层者、替身的外观壳，不算首领；自己名字带首领前缀的算
	for shell in [54, 71, 886, 840]:
		var e := XEnemy.new()
		var rec2: Dictionary = XDB.rec("Enemies", shell).duplicate(true)
		rec2.name = "援军"
		e.setup_horseman(shell, rec2)
		_check("borrowed_shell.%d" % shell, not XTianqiCombat.is_boss(e) and not XTianqiCombat.boss_or(e, true), null)
		rec2.name = "【首领】援军"
		_check("borrowed_shell.%d_named_boss" % shell, XTianqiCombat.is_boss(e), null)
	var ids := XTianqiCombat.boss_troop_ids()
	for t in XZhenqi.STAND_IN_GUARDIANS:
		_check("stand_in_troop.%d" % t, XDB.rec("Troops", int(t)).members.all(func(m): return ids.has(int(m.enemyId))), null)
	_check("null_and_actor_false", not XTianqiCombat.is_boss(null) and not XTianqiCombat.is_boss(XState.current.battle_members()[0]), null)


## 真敌群开场，场上每只跟名单一致；变身后还是首领
func _live() -> void:
	for row in TROOPS:
		var lg := _open(int(row[0]), _state())
		for e in lg.enemies:
			var id := str(e.enemy_id)
			if not _list.boss.has(id) and not _list.mob.has(id):
				_check("troop.%d.%s_listed" % [row[0], id], false, _who(e))
				continue
			_check("troop.%d.%s" % [row[0], id], XTianqiCombat.is_boss(e) == _list.boss.has(id), _who(e))
		if int(row[1]) > 0:
			lg.enemy_transform(0, int(row[1]))
			_check("troop.%d.after_%d" % row, lg.enemies[0].enemy_id == int(row[1]) and XTianqiCombat.is_boss(lg.enemies[0]), _who(lg.enemies[0]))
		lg.end_battle(1)


func _special() -> void:
	for line in ["war", "famine", "plague", "death"]:
		for mode in ["body", "shadow", "survival"]:
			var s := _state()
			s.flags.tianqi["line"] = line
			XTianqiLine.progress(line, s)["stage"] = XTianqiLine.stage_done(line)
			if not XTianqiHorsemen.prepare(line, s, mode):
				_check("%s.%s.prepared" % [line, mode], false, null)
				continue
			var lg := _open(int(XTianqiLine.data(line).shell_troop), s)
			var kn: Array = lg.enemies.filter(func(e): return bool(e.horseman.get("knight", false)))
			var adds: Array = lg.enemies.filter(func(e): return not bool(e.horseman.get("knight", false)))
			_check("%s.%s.knight" % [line, mode], kn.size() == 1 and XTianqiCombat.is_boss(kn[0]), lg.enemies.map(_who))
			_check("%s.%s.adds_not_boss" % [line, mode], adds.all(func(e): return not XTianqiCombat.is_boss(e)), adds.map(_who))
			lg.end_battle(1)
	var s2 := _state()
	s2.flags.tianqi["line"] = "death"
	_check("hongjun.prepared", XTianqiSummit.prepare_hongjun(s2), null)
	_first("hongjun", _open(469, s2), "hongjun")
	for seal in SEALS:
		var s3 := _state()
		s3.flags.tianqi["line"] = "death"  # 祭坛要选过线才开
		_check("qiyin.%s.prepared" % seal, XTianqiQiyinRule.prepare(seal, true, {}), null)
		_first("qiyin." + seal, _open(int(SEALS[seal]), s3), "")
	var s4 := _state()
	s4.flags.tianqi["line"] = "death"
	XTianqiQiyinDragonRun.prepare("jianxian")
	_first("dragon", _open(int(XTianqiQiyinDragonRun.fight_info().troop), s4), "dragon")
	var s5 := _state()
	XTianqi._joining = true
	s5.add_actor(180)
	XTianqi._joining = false
	s5.party.assign([180])
	s5.battle_slots = [180, 0, 0, 0, 0]
	XTianqiGojoTrial.prepare(1)
	_first("gojo", _open(30, s5), "")
	var s6 := _state()
	XZhenqi.pending_trial = {"actorId": int(s6.battle_members()[0].actor_id), "target": 1, "ref": XZhenqi.trial_ref(s6, 1), "kind": "心魔", "troopId": 901, "brand": true}
	_first("xinmo", _open(901, s6), "-")


## 特殊战第一只是首领，而且真走了特殊开场（horseman 有内容；ref 为 "-" 不查）
func _first(name: String, lg: XBattleLogic, ref: String) -> void:
	var e: XEnemy = lg.enemies[0]
	var got := str(e.horseman.get("rec", {}).get("_ref", ""))
	_check(name + ".boss", XTianqiCombat.is_boss(e), [_who(e), got])
	if ref != "-":
		_check(name + ".really_special", not e.horseman.is_empty() and (ref == "" or got == ref), [_who(e), got])
	lg.end_battle(1)


## 5% 封顶、首领免疫都跟同一个函数；西游档首领免疫只看原标记
func _same_rule() -> void:
	_state()
	var bad := []
	for rows in [_list.boss, _list.mob]:
		for id in rows:
			var e := XEnemy.new()
			e.setup(int(id), 1)
			var b := XTianqiCombat.is_boss(e)
			if XTianqiCombat.is_neg_hrg_boss(e) != b or (XTianqiCombat.boss_dot_budget(e) >= 0.0) != b or XTianqiSkills.pct_boss(e) != b:
				bad.append([int(id), b])
	_check("rule.cap_and_immunity_follow", bad.is_empty(), bad)
	_state(false)
	bad = []
	for id in _list.boss:
		var e := XEnemy.new()
		e.setup(int(id), 1)
		if XTianqiSkills.pct_boss(e) != e.boss_difficulty_boss or XTianqiCombat.boss_dot_budget(e) >= 0.0:
			bad.append(int(id))
	_check("rule.xiyou_unchanged", bad.is_empty(), bad)
