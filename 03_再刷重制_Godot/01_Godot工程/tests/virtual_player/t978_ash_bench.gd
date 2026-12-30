extends "res://tests/virtual_player/t978_tp_band.gd"
## 【cc·T978 返修 2】斧头帮主「万象灰烬」三条各量一遍：75 级、31 层装备配长矛、一个木桩、12 回合自动选招、TP 从 0 起。
## --seeds= 几个种子（9770 起每 +101）、--echo＝武器另带 15% 战技回响。--scan 只列说明里有「领域」、放完还能触发回响的伤害招

const ASH := {3219: 0, 4923: 4904, 4924: 4905, 4925: 4906}

var skip := 0  # --skip=：跳过前几个种子，分批跑
var used := {}  # 出过哪些招、几次


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XTianqiJinran.ENABLED = false
	if args.has("--scan"):
		_scan()
	else:
		var n := 10
		for x in args:
			if x.begins_with("--seeds="):
				n = int(x.substr(8))
			if x.begins_with("--skip="):
				skip = int(x.substr(7))
		_books(n, args.has("--echo"))
	print("T978_DONE")
	get_tree().quit()


func _scan() -> void:
	var s: XState = CT.build_state([172], {}, 31, 75, 99, 1, 75.0, false, "zhengdao")
	var a: XActor = s.actor(172)
	for r in XDB.table("Skills"):
		if not (r is Dictionary) or r.is_empty():
			continue
		var rec := XDB.rec("Skills", int(r.id))
		var sp := XTianqiSkills.spec(int(r.id))
		var text := "%s\n%s\n%s" % [rec.get("name", ""), rec.get("description", ""), "\n".join(PackedStringArray(Array(sp.get("desc", []))))]
		if not text.contains("领域") or int(rec.get("damage", {}).get("type", 0)) == 0:
			continue
		var kind := XTianqiEcho.kind_of(rec)
		print("SCAN|%s" % JSON.stringify([int(r.id), rec.name, int(sp.get("actor", 0)), kind, XTianqiAffixBattle.can_recast_skill(null, a, rec), int(rec.scope), rec.damage.formula, text.replace("\n", " ").left(160)]))


func _books(n: int, echo: bool) -> void:
	var gear: Dictionary = CT.floor_gears([36], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
	for r in gear[36]:
		r.slot = int(r.slot)
	var base := []
	for book in ASH:
		var sum := []
		used = {}
		var info := {}
		for i in n:
			var s: XState = CT.build_state([36], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
			s.flags.tianqi["line"] = "war"
			var a: XActor = s.actor(36)
			a.keep_unequippable = true
			var w = a.equips[0]
			if echo:
				XTianqiAffixRoll.set_affixes(w, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}])
			w["wtypeId"] = 9  # 掉到的是别的武器，数值不动，只当长矛用（他的战技都要矛）
			for id in [1083, 3589]:
				a.learn_skill(id)
			if ASH[book] > 0:  # 学心法后「金箍」换成对应那一版
				a.forget_skill(3219)
				a.learn_skill(ASH[book])
				a.learn_skill(book)
			a.refresh_passive()
			a.param_mark_dirty()
			a.read_touch()
			info = {"weapon": w.get("name", ""), "spear": a.skills().size(), "learned": ASH.keys().filter(func(k): return a.skill_ids.has(k)), "echo": XTianqiEcho.chance(a, "zhan"), "atk": a.atk}
			sum.append(_fight12(s, a, 9770 + (i + skip) * 101))
		if base.is_empty():
			base = sum
		var avg := func(l: Array) -> float: return l.reduce(func(x, y): return x + y, 0.0) / l.size()
		print("ASH|%s" % JSON.stringify({"book": book, "avg": roundi(avg.call(sum)), "vs": snappedf((avg.call(sum) / avg.call(base) - 1.0) * 100.0, 0.01), "info": info, "used": used, "rows": sum}))


func _fight12(s: XState, a: XActor, sd: int) -> float:
	XState.current = s
	a.recover_all()
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var foe: XEnemy = lg.alive(lg.enemies)[0]
	_pin(foe)
	for e in lg.enemies:
		if not is_same(e, foe):
			e.hp = 0.0
			e.add_state(1)
	a.tp = 0.0
	var dmg := 0.0
	for _r in 12:
		K._pin_def(foe)
		foe.hp = foe.mhp
		a.hp = a.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			var before := foe.hp
			if is_same(u, a):
				var cmd: Array = lg.decide(u)
				used[str(cmd[0].get("name", ""))] = int(used.get(str(cmd[0].get("name", "")), 0)) + 1
				lg.act(u, cmd[0], cmd[1])
				dmg += maxf(0.0, before - foe.hp)
			else:
				lg.act(u, null, null)
		if lg.is_over():
			break
		lg.end_turn()
	lg.end_battle(0)
	return roundf(dmg)
