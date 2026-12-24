extends "res://tests/virtual_player/baseline_dps.gd"
## 【cc·T889】D511 归类的变动幅度（只量不判）：
## foe＝敌人招归类前后（KINDS 关／开）打 5 种防守位各多少，取比值的中位；mech＝按面板直接算的几种，改后剩几成（1、10、20、28、31 层对守层者）
## 参数：--seats=102,107,27,131,78 --out=<json>；不是专项，单独跑带 --audio-driver Dummy。

var _seats: Array = [102, 107, 27, 131, 78]


func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--seats="):
			_seats = Array(x.substr(8).split(",")).map(func(v): return int(v))
	super._ready()


static func _kinds(v: bool) -> void:
	XTianqiResist.KINDS = v


static func _med(v: Array) -> float:
	v.sort()
	return float(v[v.size() / 2]) if v.size() else 0.0


func _logic(ids: Array, f: int, troop: int, gears: Dictionary):
	var s := CT.build_state(ids, gears, f, level_cap(f), fabao_cap(f), 20261223, 0.75, true, "lianyu")
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create(XRandomStream.hex64(889)))
	return logic


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	CT.JOIN_ALL = true
	_kinds(true)
	var teams := []  # 低层一队最多上 3 人，两人一队分开量
	for i in range(0, _seats.size(), 2):
		teams.append(_seats.slice(i, i + 2))
	var gears_of := []
	for tm in teams:
		CT.clear_cache()
		gears_of.append(CT.floor_gears(tm, [1, 10, 20, 28, 31], 1, 6, 20261223, func(x): return level_cap(int(x)), "lianyu"))
	print("GEARS ", Time.get_ticks_msec())
	var mech := []
	for f in [1, 10, 20, 28, 31]:
		var logics := []
		for i in teams.size():
			var s0 := CT.build_state(teams[i], gears_of[i][f], f, level_cap(f), fabao_cap(f), 20261223, 0.75, true, "lianyu")
			logics.append(_logic(teams[i], f, _troop_for(s0, f), gears_of[i][f]))
		for key in XTianqiResist.kinds().get("mechs", {}):
			var r: Dictionary = XTianqiResist.kinds().mechs[key]
			if str(r.get("from", "")) != "stat":
				continue
			var v := []
			for logic in logics:
				for a in logic.actors:
					for e in logic.enemies:
						v.append(XTianqiResist.mech_rate(logic, a, e, key))
			mech.append({"key": key, "name": r.name, "floor": f, "left": _med(v)})
	print("MECH ", Time.get_ticks_msec())
	# 敌人招：每招取用它的第一只能开打的敌人（敌群里有它的），按那场的层配装
	var troop_of := {}
	for t in XDB.table("Troops"):
		if t is Dictionary:
			for m in t.get("members", []):
				if not troop_of.has(int(m.enemyId)):
					troop_of[int(m.enemyId)] = int(t.id)
	var ids: Array = XTianqiResist.kinds().get("skills", {}).keys().filter(func(k): return XTianqiResist.kinds().skills[k].get("foe", false))
	var extra: Dictionary = XDamage.elements_data().skills
	for k in extra:
		if str(extra[k].get("kind", "")) == "fixed" and not ids.has(k):
			ids.append(k)
	var users := {}
	for en in XDB.table("Enemies"):
		if en is Dictionary and troop_of.has(int(en.id)):
			for ac in en.get("actions", []):
				var k := str(int(ac.skillId))
				if ids.has(k) and not users.has(k):
					users[k] = int(en.id)
	var foe := []
	for k in users:
		var item: Dictionary = XDB.foe_skill(int(k))
		var ratio := []
		var was := []
		var fl := 0
		for i in teams.size():
			if fl == 0:
				fl = XTianqiResist.current_floor(_logic(teams[i], 10, troop_of[users[k]], gears_of[i][10]))
			var near: int = [1, 10, 20, 28, 31].reduce(func(p, q): return q if absi(q - fl) < absi(p - fl) else p, 1)
			var logic = _logic(teams[i], near, troop_of[users[k]], gears_of[i][near])
			var e = null
			for x in logic.enemies:
				if int(x.enemy_id) == int(users[k]):
					e = x
			if e == null:
				continue
			for a in logic.actors:
				a.hp = a.mhp
				var pair := []
				for on in [false, true]:
					_kinds(on)
					pair.append(float(XDamage.calculate(item, e, a, {"critical": false, "variance": false, "vars": logic.vars(), "tianqi_logic": logic}).value))
				was.append(roundi(pair[0]))
				ratio.append(pair[1] / pair[0] if pair[0] > 0.0 else -1.0)
		_kinds(true)
		if foe.size() % 20 == 0:
			print("FOE %d %d" % [foe.size(), Time.get_ticks_msec()])
		foe.append({"id": int(k), "name": item.name, "enemy": users[k], "floor": fl, "type": XTianqiResist.type_of(item), "was": was, "ratio": ratio})
	FileAccess.open(out_path, FileAccess.WRITE).store_string(JSON.stringify({"mech": mech, "foe": foe}))
	print("T889_KIND_DONE mech=%d foe=%d" % [mech.size(), foe.size()])
	get_tree().quit()
