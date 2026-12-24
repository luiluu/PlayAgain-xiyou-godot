extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T885】弱者专属卡 5A 戴／不戴的单人木桩（T687 满养成木桩口径：证道、75 级、31 层），出招顺序固定（t885_policy）。
## 与 T687 台不同：敌人不出手（陈的「hit」场面每回合普攻他一次）；木桩防御只在开战前钉一次——逐回合钉会把破防抹掉。
## --ids=5,25,33,65,69,74,105 --seeds=10 --turns=12 --out=<json> [--foes-list=1,3] [--set=…] [--tp=10] [--first=0]
const P := preload("res://tests/virtual_player/t885_policy.gd")
var foe_list := [1, 3]
var _pol := ""
var _on := false
var _scene := ""
var first := 0
var tp_add := 10  # 木桩不还手，每回合补这么多 TP（同 T883）


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes-list="):
			foe_list = Array(a.substr(12).split(",")).map(func(x): return int(x))
		elif a.begins_with("--first="):
			first = int(a.substr(8))
		elif a.begins_with("--tp="):
			tp_add = int(a.substr(5))
		elif a == "--fix-soul":
			P.soul_fix = true
		elif a.begins_with("--set="):
			P.apply_set(a.substr(6))
	super()


func _scenes(id: int) -> Array:
	match id:
		25: return ["even", "phys"]  # 魔攻补到和物攻一样（投石吃魔攻、风怒吃物攻）／装备原样偏物攻
		33: return ["base", "xinfa"]  # 全体失魂／心法单体版
		65: return ["high", "low"]  # 制衡时他自己血多（被拉低、拿 TP）／血少
		69: return ["blade", "long", "heavy"]
		74: return ["hit", "nohit"]
	return [""]


func _one(id: int, gear: Dictionary, _key: String, which: String, _rule: String, sd: int) -> Dictionary:
	var team: Array = [id] + (P.MATES if id == 65 else [])
	var s: XState = CT.build_state(team, gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")  # 每场重新搭人，成长不累到下一场
	s.flags.tianqi["line"] = "war"
	s.actor(id).keep_unequippable = true
	var w := _weapon(which, "zhanfeng", s, sd)
	s.register_gear(w)
	s.actor(id).equips[0] = w
	XState._become_current(s)
	var a: XActor = s.actor(id)
	P.dress(a, _on, _scene)
	if _scene == "even":
		a.add_param(4, maxf(0.0, float(a.param(2)) - float(a.param(4))))
		a.param_mark_dirty()
		a.param_refresh()
	a.recover_all()
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(foes), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var ds: Array = lg.alive(lg.enemies).slice(0, foes)
	for d in ds:
		_pin(d)
		K._pin_def(d)
		d.add_param(6, a.agi * 0.3 - float(d.param(6)))
		d.param_mark_dirty()
		d.param_refresh()
	for e in lg.enemies.filter(func(x): return not ds.has(x)):
		e.hp = 0.0
		e.add_state(1)
	if ds.size() != foes or lg.actors.size() != team.size() or _on != XTianqiWeakB5A.wears(lg, a, P.KITS[id].key):
		print("T885_WARN setup ", id, " foes ", ds.size(), " wears ", XTianqiWeakAffix.active_keys(lg, a))
	var total := 0.0
	var acts := 0
	var st := {"casts": {}, "turn": 0, "tps": [], "mate_tp": 0.0}
	a.tp = 0.0
	for r in turns:
		st.turn = r
		for d in ds:
			d.hp = floorf(d.mhp)
		a.hp = floorf(a.mhp * (0.3 if _scene == "low" else 1.0))
		for m in lg.actors:
			if not is_same(m, a):
				m.hp = floorf(m.mhp * (1.0 if _scene == "low" else 0.4))
		a.tp = minf(a.max_tp(), a.tp + tp_add)
		st.tps.append(int(a.tp))
		lg.start_turn()
		lg.take_turn_start_logs()
		var struck := false
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			if not (u is XActor):
				if _scene == "hit" and not struck:
					struck = true
					lg.act(u, u.attack_skill(), a)
				continue
			if not is_same(u, a):
				lg.act(u, u.attack_skill(), ds[0])
				for d in ds:
					d.hp = d.mhp
				continue
			var cmd := P.pick(lg, a, _pol, st)
			var before: Array = ds.map(func(d): return float(d.hp))
			var tp0: Array = lg.actors.map(func(m): return float(m.tp))
			lg.act(u, cmd[0], cmd[1])
			for i in lg.actors.size():
				if not is_same(lg.actors[i], a):
					st.mate_tp += maxf(0.0, lg.actors[i].tp - tp0[i])
			for i in ds.size():
				total += maxf(0.0, before[i] - float(ds[i].hp))
			acts += 1
		if lg.is_over():
			print("T885_WARN over ", id, " r", r, " ab=", lg.aborted, " foes=", ds.map(func(d): return [d.hp, d.mhp]))
			break
		lg.end_turn()
	lg.end_battle(0)
	return {"dpt": total / turns, "acts": acts, "casts": st.casts, "tps": st.tps, "mate_tp": st.mate_tp}


func _med(v: Array) -> float:
	var s := v.duplicate()
	s.sort()
	return (float(s[(s.size() - 1) / 2]) + float(s[s.size() / 2])) / 2.0


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	rb = RB.new()
	XTianqiBrandRealm.ENABLED = true
	XTianqiBrandRealm.DAOFA_ENABLED = true
	XTianqiBrandRealm.LINKS_ENABLED = true
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.PER_TIER = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.SMALL_ON = true
	XTianqiOrbs.ATTR_CAP = true
	XTianqiLedger.POOL_ORB = true
	XTianqiLedger.SPLIT_CAPS = true
	XTianqiLedger.CAP_NINE = false
	var rows := []
	for id in ids:
		var gear: Dictionary = CT.floor_gears([id] + (P.MATES if id == 65 else []), [30], 3, 6, 20261210, func(_f): return 75, "zhengdao").get(30, {})
		for g in gear.values():
			for r in g:
				r.slot = int(r.slot)
		for sc in _scenes(id):
			_scene = sc
			for n in foe_list:
				foes = n
				var best := {}
				for on in [false, true]:
					_on = on
					for pol in P.KITS[id]["on" if on else "off"]:
						_pol = pol
						var v := []
						var last := {}
						for i in seeds:
							last = _one(int(id), gear, "", "full", "", 7730 + (first + i) * 101)
							v.append(last.dpt)
						rows.append({"actor": id, "scene": sc, "foes": n, "on": on, "pol": pol, "med": _med(v), "v": v, "casts": last.casts, "mate_tp": last.mate_tp})
						print("T885|%d|%s|%d敌|%s|%s|med=%.0f|acts=%d|%s|TP%s|队友TP %.0f" % [id, sc, n, "戴" if on else "不戴", pol, _med(v), last.acts, JSON.stringify(last.casts), str(last.tps), last.mate_tp])
						if not best.has(on) or _med(v) > _med(best[on]):
							best[on] = v
				var rt := []
				for i in seeds:
					rt.append(float(best[true][i]) / maxf(1.0, float(best[false][i])))
				print("T885R|%d|%s|%d敌|中位比=%.3f|同种子比中位=%.3f|min=%.3f|max=%.3f|%s" % [id, sc, n, _med(best[true]) / maxf(1.0, _med(best[false])), _med(rt), rt.min(), rt.max(), str(rt.map(func(x): return snappedf(x, 0.001)))])
	if out_file != "":
		var f := FileAccess.open(out_file, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	rb.free()
	print("T885_DONE")
	get_tree().quit()
