extends "res://tests/virtual_player/t773_breaker_bench.gd"
## 【cc·T855】弱者专属词条批 1A 六人：戴和不戴的单人输出比（目标 95%～110%，最多 115%）。不是专项；单独跑：
##   07_开发环境/godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/t855_weak_bench.tscn -- --keys=w34,w57 [--n=10] [--turns=12] [--ai] [--trace] [--tp=25] [--set=w34.main_mpct:130]
## 口径同 T687 武器台／T773（证道、75 级、31 层、12 回合、装备逐层掷到 30 层的中位一套、本人法宝）；同一个人、同一套装备、同一种子只切条目开关。
## 场景：dummy 单木桩；three 三木桩（敌方防御钉住、攻击压到 1）；guard 31 层守层者原样（防御、抗性、出手都是真的，只把血补满）。
## 选招：缺省按固定轮转（v0.6 逐人重算用的那套打法，戴和不戴同一套）；--ai 走智能选招。法力每回合补满，TP、冷却照真的。
const GD := preload("res://tests/virtual_player/baseline_dps.gd")
const HEROES := {
	"w34": {"id": 34, "learn": [1016, 1017, 5485], "rot": [1016, 1017, 1017, 1017]},
	"w57": {"id": 57, "learn": [2118, 2121, 2124, 2125, 5311, 5313], "rot": [2118, 2118, [2125, 2124]]},
	"w57b": {"key": "w57", "id": 57, "learn": [2118, 2121, 2124, 2125, 5311, 5313], "rot": [2118, 2118, 2118, 2118, [2125, 2124]]},
	"w61": {"id": 61, "learn": [5515, 5516, 5517, 5518, 5519, 5520, 5522, 5523, 5524, 5525, 5526], "rot": [[5525, 5526], 5526, 5526]},
	"w62": {"id": 62, "learn": [4506, 10713, 10715, 5448], "rot": [4506, 4506, 10715]},
	"w73": {"id": 73, "learn": [2726, 2729, 2731, 2735, 5120, 5122], "rot": [2726, 2731, 2731, 2731, 2731, 2731]},
	"w73b": {"key": "w73", "id": 73, "learn": [2726, 2729, 2731, 2735, 5120, 5122], "rot": [2726, 2729, [2735, 2729]]},
	"w75": {"id": 75, "learn": [2682, 2684, 5123, 5129], "rot": [2684, 2682, 2684]},
}
var keys := []
var ai := false
var trace := false
var tp_turn := 0.0  # --tp=N：每回合开始另补 N 点 TP（单人木桩不挨打，拿不到挨打和队友给的 TP）
var n_seeds := 10
var scenes := ["dummy", "three", "guard"]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--keys="):
			keys = Array(a.substr(7).split(","))
		elif a.begins_with("--scenes="):
			scenes = Array(a.substr(9).split(","))
		elif a.begins_with("--tp="):
			tp_turn = float(a.substr(5))
		elif a == "--trace":
			trace = true
		elif a.begins_with("--n="):
			n_seeds = int(a.substr(4))
		elif a == "--ai":
			ai = true
		elif a.begins_with("--set="):
			for kv in a.substr(6).split(","):
				var p := kv.split(":")
				var q := p[0].split(".")
				XTianqiWeakAffix.data().entries[q[0]].stock[q[1]] = int(p[1])
	if keys.is_empty():
		keys = HEROES.keys()
	super()
	seeds = n_seeds


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	for hk in keys:
		var h: Dictionary = HEROES[hk]
		var id := int(h.id)
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
		for r in gear[id]:
			r.slot = int(r.slot)
		for sc in scenes:
			var ratio := []
			var last := {}
			var offs := []
			for i in seeds:
				var off := _pair(h, hk, gear, sc, false, 7730 + i * 101)
				last = _pair(h, hk, gear, sc, true, 7730 + i * 101)
				ratio.append(last.total / maxf(1.0, off.total))
				offs.append(off.total)
			var sorted := ratio.duplicate()
			sorted.sort()
			var med: float = (sorted[(seeds - 1) / 2] + sorted[seeds / 2]) / 2.0
			var mean: float = ratio.reduce(func(x, y): return x + y, 0.0) / seeds
			print("T855|%s|%s|%s|med %.3f|mean %.3f|%s|casts %s|badge %s" % [hk, sc, "ai" if ai else "rot", med, mean, " ".join(ratio.map(func(x): return "%.3f" % x)), JSON.stringify(last.casts), last.badges])
	print("T855_DONE")
	get_tree().quit()


func _pair(h: Dictionary, hk: String, gear: Dictionary, sc: String, on: bool, sd: int) -> Dictionary:
	var key := str(h.get("key", hk))
	var id := int(h.id)
	XTianqiWeakAffix.test_entries.clear()
	if on:
		var e: Dictionary = XTianqiWeakAffix.data().entries[key].duplicate(true)
		e.enabled = true
		XTianqiWeakAffix.test_entries[key] = e
	var s: XState = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(id)
	for k in h.learn:
		if not a.skill_ids.has(int(k)):
			a.learn_skill(int(k))
	var w = a.equips[0]
	if not (w is Dictionary) or (w as Dictionary).is_empty():
		print("T855_WARN no weapon ", id)
		w = {"kind": "weapon", "base": 1, "etypeId": 1, "name": "测试兵器", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "wtypeId": 1}
		a.keep_unequippable = true
		a.equips[0] = w
	w[XTianqiWeakAffix.ITEM_KEY] = {"key": key}
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	seed(sd)
	var troop := CT.dummy_troop(3 if sc == "three" else 1)
	if sc == "guard":
		troop = int(GD.GUARDIAN[31]) if GD.GUARDIAN.has(31) else int(XGuardianRework.TROOPS[31])
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var ds: Array = lg.alive(lg.enemies)
	if sc != "guard":
		ds = ds.slice(0, 3 if sc == "three" else 1)
		for d in ds:
			_pin(d)
		for e in lg.enemies.filter(func(x): return not ds.has(x)):
			e.hp = 0.0
			e.add_state(1)
	else:
		for d in ds:
			d.add_param(0, 1.0e10)
	var total := 0.0
	var casts := {}
	var n := 0
	var badges := []
	a.tp = 0.0
	for _r in turns:
		for d in ds:
			if sc != "guard":
				K._pin_def(d)
			d.hp = d.mhp
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = minf(100.0, a.tp + tp_turn)
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			var cmd := lg.decide(u)
			if u is XActor and not ai:
				var want = h.rot[n % (h.rot as Array).size()]
				for sid in (want if want is Array else [want]):
					var sk := XTianqiWeakAffix.skill_view(XDB.rec("Skills", int(sid)), a)
					if lg.can_use(a, sk):
						cmd = [sk, ds[0]]
						break
				n += 1
			var before: Array = ds.map(func(d): return float(d.hp))
			var logs := lg.act(u, cmd[0], cmd[1])
			if trace:
				print("TRACE ", _r, " ", u.display_name(), " ", cmd[0].get("name", "") if cmd[0] is Dictionary else cmd[0], " tp ", a.tp, " hp ", a.hp, "/", a.mhp, " d ", before[0] - float(ds[0].hp), " | ", logs.filter(func(l): return l is Dictionary and l.get("type") in ["action", "battle_text"]).map(func(l): return str(l.get("text", l.get("skill", {}).get("name", "")))))
			if u is XActor:
				for i in ds.size():
					total += maxf(0.0, before[i] - float(ds[i].hp))
				var cid := str(cmd[0].get("id", 0)) if cmd[0] is Dictionary else "-"
				casts[cid] = int(casts.get(cid, 0)) + 1
			a.hp = maxf(a.hp, 1.0) if a.is_alive() else a.hp
		badges = XTianqiWeakAffix.badges(lg, a if key != "w62" else ds[0])
		if lg.is_over():
			print("T855_WARN over ", hk, " ", sc, " on ", on, " r", _r, " a.hp ", a.hp)
			break
		lg.end_turn()
	lg.end_battle(0)
	return {"total": total, "casts": casts, "badges": badges}
