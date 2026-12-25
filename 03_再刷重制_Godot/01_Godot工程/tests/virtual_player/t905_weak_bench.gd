extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T905】弱者专属卡 3A 戴／不戴的单人木桩（T687 满养成木桩口径：证道、75 级、31 层），出招顺序固定（t905_policy）。
## 与 T687 台不同：带三名只普攻的队友；敌人每回合各用一次普攻，目标按受击率随机，专属引导照常；每次敌人出手前全队回满血。木桩防御只在开战前钉一次。
## --ids=15,26,60,64,72,83 --seeds=10 --turns=12 --out=<json> [--foes-list=1,3] [--set=…] [--tp=0] [--first=0]
const P := preload("res://tests/virtual_player/t905_policy.gd")
var foe_list := [1, 3]
var _pol := ""
var _on := false
var _scene := ""
var first := 0
var tp_add := 0
var only_pol := ""  # --pol=：只跑这一种打法
var count := false  # --count：数本人真打出去的每一招（变招、追加、再次释放都算）


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes-list="):
			foe_list = Array(a.substr(12).split(",")).map(func(x): return int(x))
		elif a.begins_with("--first="):
			first = int(a.substr(8))
		elif a.begins_with("--tp="):
			tp_add = int(a.substr(5))
		elif a.begins_with("--pol="):
			only_pol = a.substr(6)
		elif a == "--count":
			count = true
		elif a.begins_with("--set="):
			P.apply_set(a.substr(6))
	super()


func _scenes(_id: int) -> Array:
	return [""]


func _one(id: int, gear: Dictionary, _key: String, which: String, _rule: String, sd: int) -> Dictionary:
	var team: Array = [id] + P.MATES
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
	if ds.size() != foes or lg.actors.size() != team.size() or _on != XTianqiWeakB5A.wears(lg, a, P.KITS[id].key):
		print("T905_WARN setup ", id, " foes ", ds.size(), " wears ", XTianqiWeakAffix.active_keys(lg, a))
	var total := 0.0
	var acts := 0
	var st := {"casts": {}, "turn": 0, "tps": [], "mate_tp": 0.0, "foe": 0.0, "struck": 0, "downs": 0}
	st.cri = snappedf(a.cri, 0.001)
	a.tp = 0.0
	for r in turns:
		st.turn = r
		for d in ds:
			d.hp = floorf(d.mhp)
		_heal(lg, st)
		a.tp = minf(a.max_tp(), a.tp + tp_add)
		st.tps.append(int(a.tp))
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			if not (u is XActor):
				_heal(lg, st)
				var b0: Array = ds.map(func(d): return float(d.hp))
				var fl: Array = lg.act(u, u.attack_skill(), lg._random_target(lg.alive(lg.actors), u, u.attack_skill()))
				var got := 0.0
				for i in ds.size():
					got += maxf(0.0, b0[i] - float(ds[i].hp))
				for l in fl:  # 敌人出手里掉的血：反弹、还手算本人的，队友还手的扣掉
					if l is Dictionary and l.get("type") == "hit":
						if l.get("user") is XActor and not is_same(l.user, a):
							got -= float(l.get("hp", 0))
						elif is_same(l.get("user"), u) and is_same(l.get("target"), a):
							st.struck += 1
				total += maxf(0.0, got)
				st.foe += maxf(0.0, got)
				continue
			if not is_same(u, a):
				lg.act(u, u.attack_skill(), ds[0])
				for d in ds:
					d.hp = d.mhp
				continue
			var cmd := P.pick(lg, a, _pol, st)
			var before: Array = ds.map(func(d): return float(d.hp))
			var tp0: Array = lg.actors.map(func(m): return float(m.tp))
			var al: Array = lg.act(u, cmd[0], cmd[1])
			if count:
				st.done = st.get("done", {})
				for l in al:
					if l is Dictionary and l.get("type") == "action" and is_same(l.get("user"), a):
						var k := str(int(l.skill.id))
						st.done[k] = int(st.done.get(k, 0)) + 1
			for i in lg.actors.size():
				if not is_same(lg.actors[i], a):
					st.mate_tp += maxf(0.0, lg.actors[i].tp - tp0[i])
			for i in ds.size():
				total += maxf(0.0, before[i] - float(ds[i].hp))
			acts += 1
		if lg.is_over():
			print("T905_WARN over ", id, " r", r, " ab=", lg.aborted, " foes=", ds.map(func(d): return [d.hp, d.mhp]))
			break
		lg.end_turn()
	if count:
		print("T905C|%d|%s|%s|%d|%.0f|%s" % [id, _on, _pol, sd, total / turns, JSON.stringify(st.get("done", {}))])
	lg.end_battle(0)
	return {"dpt": total / turns, "acts": acts, "casts": st.casts, "tps": st.tps, "mate_tp": st.mate_tp, "foe": st.foe / turns, "struck": st.struck, "downs": st.downs, "cri": st.cri}


func _heal(lg, st: Dictionary) -> void:
	for m in lg.actors:
		if m.is_dead():
			st.downs += 1
			m.remove_state(1)
		m.hp = floorf(m.mhp)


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
		var gear: Dictionary = CT.floor_gears([id] + P.MATES, [30], 3, 6, 20261210, func(_f): return 75, "zhengdao").get(30, {})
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
					for pol in ([only_pol] if only_pol != "" else P.KITS[id].pols):
						_pol = pol
						var v := []
						var last := {}
						for i in seeds:
							last = _one(int(id), gear, "", "full", "", 7730 + (first + i) * 101)
							v.append(last.dpt)
						rows.append({"actor": id, "scene": sc, "foes": n, "on": on, "pol": pol, "med": _med(v), "v": v, "casts": last.casts, "foe": last.foe, "struck": last.struck, "downs": last.downs, "cri": last.cri})
						print("T905|%d|%s|%d敌|%s|%s|med=%.0f|acts=%d|%s|TP%s|敌人出手时 %.0f|挨打 %d|倒下 %d" % [id, sc, n, "戴" if on else "不戴", pol, _med(v), last.acts, JSON.stringify(last.casts), str(last.tps), last.foe, last.struck, last.downs])
						if not best.has(on) or _med(v) > _med(best[on]):
							best[on] = v
				var rt := []
				for i in seeds:
					rt.append(float(best[true][i]) / maxf(1.0, float(best[false][i])))
				print("T905R|%d|%s|%d敌|中位比=%.3f|同种子比中位=%.3f|min=%.3f|max=%.3f|%s" % [id, sc, n, _med(best[true]) / maxf(1.0, _med(best[false])), _med(rt), rt.min(), rt.max(), str(rt.map(func(x): return snappedf(x, 0.001)))])
	if out_file != "":
		var f := FileAccess.open(out_file, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	rb.free()
	print("T905_DONE")
	get_tree().quit()
