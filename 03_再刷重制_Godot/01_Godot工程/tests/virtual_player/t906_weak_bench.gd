extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T906】弱者专属卡 5B 戴／不戴的单人木桩，台子照 t885_weak_bench（证道、75 级、31 层，防御开战前钉一次，敌人不出手）。
## 不同处：白晶晶的伤害从回合开始数到回合结束，骨毒的回合末伤害也算（别人不算：莉娜的灼烧按目标生命百分比扣，木桩生命是假的）；莉娜的生命、魔法都不补，逐次出手记魔法和生命百分比。
## --ids=48,68,76 --seeds=10 --first=0 --turns=12 --out=<json> [--foes-list=1,3] [--set=w76.stack_pct=25] [--tp=10]
const P := preload("res://tests/virtual_player/t906_policy.gd")
var foe_list := [1, 3]
var _pol := ""
var _on := false
var _scene := ""
var first := 0
var tp_add := 10  # 木桩不还手，每回合补这么多 TP（同 T883）
var mp_refill := false  # T910：--mp-refill 模拟有队友回蓝时的单人木桩
var hp_pct := 0  # T910 返修：--hp-pct=20 每回合把血量钉在指定百分比
var pol_filter := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes-list="):
			foe_list = Array(a.substr(12).split(",")).map(func(x): return int(x))
		elif a.begins_with("--first="):
			first = int(a.substr(8))
		elif a.begins_with("--tp="):
			tp_add = int(a.substr(5))
		elif a == "--mp-refill":
			mp_refill = true
		elif a.begins_with("--hp-pct="):
			hp_pct = int(a.substr(9))
		elif a.begins_with("--pol="):
			pol_filter = a.substr(6)
		elif a.begins_with("--set="):
			P.apply_set(a.substr(6))
	super()


func _scenes(_id: int) -> Array:
	return [""]


func _one(id: int, gear: Dictionary, _key: String, which: String, _rule: String, sd: int) -> Dictionary:
	var team: Array = [id]
	var s: XState = CT.build_state(team, gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")  # 每场重新搭人，成长不累到下一场
	s.flags.tianqi["line"] = "war"
	s.actor(id).keep_unequippable = true
	var w := _weapon(which, "zhanfeng", s, sd)
	s.register_gear(w)
	s.actor(id).equips[0] = w
	XState._become_current(s)
	var a: XActor = s.actor(id)
	P.dress(a, _on, _scene)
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
	if ds.size() != foes or lg.actors.size() != team.size() or _on != XTianqiWeakB5A.wears(lg, a, P.KITS_B[id].key):
		print("T906_WARN setup ", id, " foes ", ds.size(), " wears ", XTianqiWeakAffix.active_keys(lg, a))
	var total := 0.0
	var acts := 0
	var st := {"casts": {}, "turn": 0, "tps": []}
	a.tp = 0.0
	for r in turns:
		st.turn = r
		for d in ds:
			d.hp = floorf(d.mhp)
		if id != 48:
			a.hp = floorf(a.mhp)
		else:
			if mp_refill:
				a.mp = floorf(a.mmp)
			if hp_pct > 0:
				a.hp = maxf(1.0, floorf(a.mhp * float(hp_pct) / 100.0))
		a.tp = minf(a.max_tp(), a.tp + tp_add)
		st.tps.append(int(a.tp))
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			if not (u is XActor):
				continue
			var cmd := P.pick(lg, a, _pol, st)
			var before: Array = ds.map(func(d): return float(d.hp))
			lg.act(u, cmd[0], cmd[1])
			if id != 76:
				for i in ds.size():
					total += maxf(0.0, before[i] - float(ds[i].hp))
			acts += 1
		if lg.is_over():
			print("T906_WARN over ", id, " r", r, " ab=", lg.aborted, " foes=", ds.map(func(d): return [d.hp, d.mhp]))
			break
		lg.end_turn()
		if id == 76:
			for d in ds:
				total += maxf(0.0, floorf(d.mhp) - float(d.hp))
	lg.end_battle(0)
	return {"dpt": total / turns, "acts": acts, "casts": st.casts, "tps": st.tps, "mp": st.get("mp", []), "hp": st.get("hp", []), "bled": int(st.get("bled", 0))}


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
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao").get(30, {})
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
					var pols: Array = Array(pol_filter.split(",", false)) if pol_filter != "" else P.KITS_B[id]["on" if on else "off"]
					for pol in pols:
						_pol = pol
						var v := []
						var last := {}
						for i in seeds:
							last = _one(int(id), gear, "", "full", "", 7730 + (first + i) * 101)
							v.append(last.dpt)
						rows.append({"actor": id, "scene": sc, "foes": n, "on": on, "pol": pol, "med": _med(v), "v": v, "casts": last.casts, "mp": last.mp, "hp": last.hp, "bled": last.bled})
						print("T906|%d|%s|%d敌|%s|%s|med=%.0f|acts=%d|%s|魔法%%%s|生命%%%s|付血 %d" % [id, sc, n, "戴" if on else "不戴", pol, _med(v), last.acts, JSON.stringify(last.casts), str(last.mp), str(last.hp), last.bled])
						if not best.has(on) or _med(v) > _med(best[on]):
							best[on] = v
				var rt := []
				for i in seeds:
					rt.append(float(best[true][i]) / maxf(1.0, float(best[false][i])))
				print("T906R|%d|%s|%d敌|中位比=%.3f|同种子比中位=%.3f|min=%.3f|max=%.3f|%s" % [id, sc, n, _med(best[true]) / maxf(1.0, _med(best[false])), _med(rt), rt.min(), rt.max(), str(rt.map(func(x): return snappedf(x, 0.001)))])
	if out_file != "":
		var f := FileAccess.open(out_file, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	rb.free()
	print("T906_DONE")
	get_tree().quit()
