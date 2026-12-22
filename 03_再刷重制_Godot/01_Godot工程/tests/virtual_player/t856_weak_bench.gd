extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T856】弱者专属卡 1B 戴／不戴的单人木桩（T687 满养成木桩口径：证道、75 级、31 层、套装＋符文之语＋宝珠＋3C 叠满），出招顺序固定（t856_policy）。
## 与 T687 台不同两处：敌人不出手（两边都不受随机控制影响）；木桩每回合补到指定血线。
## --ids=14,18,28,49,53 --seeds=10 --turns=12 --out=<json> [--foes-list=1,2,3] [--set=…] [--tp=full]
const P := preload("res://tests/virtual_player/t856_policy.gd")
var foe_list := [1, 2, 3]
var _pol := ""
var _on := false
var _scene := ""
var cached: XState
var cached_id := 0
var probe := false
var tp_full := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes-list="):
			foe_list = Array(a.substr(12).split(",")).map(func(x): return int(x))
		elif a == "--tp=full":
			tp_full = true  # 每回合补满 TP：单看系数，不受 TP 够不够影响
		elif a.begins_with("--set="):
			P.apply_set(a.substr(6))
	super()


func _scenes(id: int) -> Array:
	match id:
		14: return ["mid"]
		49: return ["slow", "fast"]  # 比对手慢／比对手快
	return [""]


func _one(id: int, gear: Dictionary, _key: String, which: String, _rule: String, sd: int) -> Dictionary:
	if cached_id != id:  # 养成一人只搭一次，每场回满再打（搭一次要两三秒，一场不到半秒）
		cached_id = id
		cached = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
		cached.flags.tianqi["line"] = "war"
		var a0: XActor = cached.actor(id)
		a0.keep_unequippable = true
		var w := _weapon(which, "zhanfeng", cached, sd)
		cached.register_gear(w)
		a0.equips[0] = w
	var s: XState = cached
	XState._become_current(s)
	var a: XActor = s.actor(id)
	P.dress(a, _on)
	a.recover_all()
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(foes), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var ds: Array = lg.alive(lg.enemies).slice(0, foes)
	for d in ds:
		_pin(d)
		d.add_param(6, (a.agi * (2.0 if _scene == "slow" else 0.3)) - float(d.param(6)))
		d.param_mark_dirty()
		d.param_refresh()
	for e in lg.enemies.filter(func(x): return not ds.has(x)):
		e.hp = 0.0
		e.add_state(1)
	if ds.size() != foes or lg.actors.size() != 1 or (_on and not XTianqiWeakB2.wears(lg, a, P.KITS[id].key)):
		print("T856_WARN setup ", id, " foes ", ds.size(), " wears ", XTianqiWeakAffix.active_keys(lg, a))
	if probe:
		probe = false
		for k in P.KITS[id].learn:
			var rec: Dictionary = XDB.rec("Skills", k)
			print("T856P|%d|%d %s|use=%s|wt=%s|stype=%s in %s|cost=%s|mp=%.0f|wtype_ok=%s|weapon=%s" % [id, k, rec.name, lg.can_use(a, rec), rec.get("requiredWtypeId1", 0), rec.get("stypeId", 0),
				str(a.traits_set(XBattler.TRAIT_STYPE_ADD)), str(lg.skill_cost(a, rec)), a.mp, lg.wtype_ok(a, rec), str(a.equips[0].get("wtypeId", a.equips[0])).left(80)])
	var total := 0.0
	var acts := 0
	var st := {"casts": {}, "turn": 0}
	a.tp = 0.0
	for r in turns:
		st.turn = r
		for d in ds:
			K._pin_def(d)
			d.hp = floorf(d.mhp * (0.6 if _scene == "mid" else 1.0))
		a.hp = a.mhp
		if tp_full:
			a.tp = a.max_tp()
		st.tps = st.get("tps", []) + [int(a.tp)]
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
			for i in ds.size():
				total += maxf(0.0, before[i] - float(ds[i].hp))
			acts += 1
		if lg.is_over():
			print("T856_WARN over ", id, " r", r)
			break
		lg.end_turn()
	lg.end_battle(0)
	return {"dpt": total / turns, "acts": acts, "casts": st.casts, "tps": st.tps}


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
		for r in gear[id]:
			r.slot = int(r.slot)
		probe = true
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
							last = _one(int(id), gear, "", "full", "", 7730 + i * 101)
							v.append(last.dpt)
						rows.append({"actor": id, "scene": sc, "foes": n, "on": on, "pol": pol, "med": _med(v), "v": v, "acts": last.acts, "casts": last.casts})
						print("T856|%d|%s|%d敌|%s|%s|med=%.0f|acts=%s|%s" % [id, sc, n, "戴" if on else "不戴", pol, _med(v), last.acts, JSON.stringify(last.casts) + " TP" + str(last.tps)])
						if not best.has(on) or _med(v) > _med(best[on]):
							best[on] = v
				var rt := []
				for i in seeds:
					rt.append(float(best[true][i]) / maxf(1.0, float(best[false][i])))
				print("T856R|%d|%s|%d敌|中位比=%.3f|同种子比中位=%.3f|min=%.3f|max=%.3f" % [id, sc, n, _med(best[true]) / maxf(1.0, _med(best[false])), _med(rt), rt.min(), rt.max()])
	if out_file != "":
		var f := FileAccess.open(out_file, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	rb.free()
	print("T856_DONE")
	get_tree().quit()
