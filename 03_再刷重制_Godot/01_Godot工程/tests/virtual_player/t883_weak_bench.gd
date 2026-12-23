extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T883】弱者专属卡 2B 戴／不戴的单人木桩（T687 满养成木桩口径：证道、75 级、31 层、套装＋符文之语＋宝珠＋3C 叠满），出招顺序固定（t883_policy）。
## 与 T687 台不同两处：敌人不出手（两边都不受随机控制影响）；木桩每回合补到指定血线。
## --ids=10,12,20,32,52,58,97,156 --seeds=10 --turns=12 --out=<json> [--foes-list=1,2,3] [--set=…] [--tp=10]
const P := preload("res://tests/virtual_player/t883_policy.gd")
var foe_list := [1, 2, 3]
var _pol := ""
var _on := false
var _scene := ""
var probe := false
var learn := []
var first := 0  # 从第几个种子起（云端一条任务一个种子）
var ball_mp := 100  # 小元气弹耗蓝按几成（100＝照原招 20%；只在台子上退蓝，看影响用）
var tp_add := 10  # 每回合给的 TP：守层者实战里 12 回合花掉 80～112 点，约每回合 7～9；木桩不还手，不补就一点没有


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes-list="):
			foe_list = Array(a.substr(12).split(",")).map(func(x): return int(x))
		elif a.begins_with("--learn="):  # 额外学会的（如雪清寒 1800 落雪舞）
			learn = Array(a.substr(8).split(",")).map(func(x): return int(x))
		elif a.begins_with("--first="):
			first = int(a.substr(8))
		elif a.begins_with("--ball-mp="):
			ball_mp = int(a.substr(10))
		elif a.begins_with("--tp="):
			tp_add = int(a.substr(5))
		elif a.begins_with("--set="):
			P.apply_set(a.substr(6))
	super()


func _scenes(id: int) -> Array:
	match id:
		10: return ["fast", "slow"]  # 比对手快／慢
		12: return ["weak", "none"]  # 目标有弱点／没有
		32: return ["full", "c40", "c70", "xinfa"]  # full＝满养成原样（暴击率 100% 以上）；暴击率钉到 40%／70%；学了心法天怒焚身、大招 100 TP（也按 40%）
		58: return ["book", "nobook"]  # 学没学外门书
	return [""]


func _one(id: int, gear: Dictionary, _key: String, which: String, _rule: String, sd: int) -> Dictionary:
	# 每场重新搭人：共用一个角色会把击杀成长之类一场场累上去，后跑的「戴」白占便宜（实测差 14%）
	var team: Array = [id] + (P.MATES if id == 52 else [])  # 悟空要队友献元气；队友只普攻，伤害不算
	var s: XState = CT.build_state(team, gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	s.actor(id).keep_unequippable = true
	var w := _weapon(which, "zhanfeng", s, sd)
	s.register_gear(w)
	s.actor(id).equips[0] = w
	XState._become_current(s)
	var a: XActor = s.actor(id)
	for k in learn + (P.EXTRA.get("%d:%s" % [id, _scene], []) as Array):
		if not a.skill_ids.has(k):
			a.learn_skill(k)
	P.dress(a, _on)
	a.recover_all()
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(foes), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var ds: Array = lg.alive(lg.enemies).slice(0, foes)
	if _scene == "weak":  # 借守层者的元素档案；按种子换层，弱点跟着换
		var fl := 5 + (sd - 7730) / 101 * 2
		for eid in range(1, XDB.table("Enemies").size()):
			if XGuardianRework.floor_of(eid) == fl:
				for d in ds:
					d.enemy_id = eid
				break
	for d in ds:
		_pin(d)
		if _scene == "weak" and XTianqiElements.enemy_profile(d, lg, s).weak.is_empty():
			print("T883_WARN 没有弱点 ", d.enemy_id)
		d.add_param(6, (a.agi * (2.0 if _scene == "slow" else 0.3)) - float(d.param(6)))
		d.param_mark_dirty()
		d.param_refresh()
	for e in lg.enemies.filter(func(x): return not ds.has(x)):
		e.hp = 0.0
		e.add_state(1)
	if id == 32 and _scene == "full" and lg.item_cri_raw(a, XDB.rec("Skills", 1696), ds[0]) < 1.0:
		print("T883_WARN 满养成暴击率不到 100%")
	if id == 32 and _scene != "full":  # 用武器上的特性把对木桩的暴击率钉到要的值，两边一样
		var want := 0.7 if _scene == "c70" else 0.4
		var sk: Dictionary = XDB.rec("Skills", 1696)
		if not w.get("traits") is Array:
			w.traits = []
		w.traits = (w.traits as Array).duplicate(true)
		w.traits.append({"code": 22, "dataId": 2, "value": want - lg.item_cri_raw(a, sk, ds[0])})
		a.param_mark_dirty()
		a.refresh_passive()
		if absf(lg.item_cri_raw(a, sk, ds[0]) - want) > 0.011:
			print("T883_WARN 暴击率没钉住 ", lg.item_cri_raw(a, sk, ds[0]), " 要 ", want)
	if ds.size() != foes or lg.actors.size() != team.size() or (_on and not XTianqiWeakB2.wears(lg, a, P.KITS[id].key)):
		print("T883_WARN setup ", id, " foes ", ds.size(), " wears ", XTianqiWeakAffix.active_keys(lg, a))
	if probe:
		probe = false
		print("T883P|场上 %d 人" % lg.actors.size())
		for k in P.KITS[id].learn.filter(func(x): return XDB.rec("Skills", x).get("occasion", 0) != 3):
			var rec: Dictionary = XDB.rec("Skills", k)
			print("T883P|%d|%d %s|use=%s|wt=%s|stype=%s in %s|cost=%s|mp=%.0f|wtype_ok=%s|weapon=%s" % [id, k, rec.name, lg.can_use(a, rec), rec.get("requiredWtypeId1", 0), rec.get("stypeId", 0),
				str(a.traits_set(XBattler.TRAIT_STYPE_ADD)), str(lg.skill_cost(a, rec)), a.mp, lg.wtype_ok(a, rec), str(a.equips[0].get("wtypeId", a.equips[0])).left(80)])
	var total := 0.0
	var acts := 0
	var heal := 0.0
	var st := {"casts": {}, "turn": 0}
	a.tp = 0.0
	for r in turns:
		st.turn = r
		for d in ds:
			K._pin_def(d)
			d.hp = floorf(d.mhp)
		a.hp = floorf(a.mhp * (0.5 if id in [97, 156] else 1.0))  # 这两位要量回血：两边都从半血起
		a.tp = minf(a.max_tp(), a.tp + tp_add)
		st.tps = st.get("tps", []) + [int(a.tp)]
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			if not (u is XActor):
				continue
			if not is_same(u, a):
				lg.act(u, u.attack_skill(), ds[0])
				for i in ds.size():
					ds[i].hp = ds[i].mhp
				continue
			var cmd := P.pick(lg, a, _pol, st, _scene)
			var before: Array = ds.map(func(d): return float(d.hp))
			var small: bool = id == 52 and _on and int(cmd[0].id) == 6013 and XTianqiWeakC2B.qi(lg, a) < 24
			var mp0: float = a.mp
			var hp0: float = a.hp
			lg.act(u, cmd[0], cmd[1])
			heal += maxf(0.0, a.hp - hp0)
			if small and ball_mp < 100:
				a.mp += floorf((mp0 - a.mp) * (100 - ball_mp) / 100.0)
			for i in ds.size():
				total += maxf(0.0, before[i] - float(ds[i].hp))
			acts += 1
		if lg.is_over():
			print("T883_WARN over ", id, " r", r, " fled=", XFleeSpirit.has_fled(lg), " ab=", lg.aborted, " foes=", ds.map(func(d): return [d.hp, d.mhp, d.state_ids]), " acts=", lg.actors.map(func(x): return [x.actor_id, x.hp, x.state_ids]))
			break
		lg.end_turn()
	lg.end_battle(0)
	return {"dpt": total / turns, "acts": acts, "casts": st.casts, "tps": st.tps, "heal": heal / turns, "mhp": a.mhp}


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
		var gear: Dictionary = CT.floor_gears([id] + (P.MATES if id == 52 else []), [30], 3, 6, 20261210, func(_f): return 75, "zhengdao").get(30, {})
		for g in gear.values():
			for r in g:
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
							last = _one(int(id), gear, "", "full", "", 7730 + (first + i) * 101)
							v.append(last.dpt)
						rows.append({"actor": id, "scene": sc, "foes": n, "on": on, "pol": pol, "med": _med(v), "v": v, "acts": last.acts, "casts": last.casts, "ball_mp": ball_mp, "heal": roundi(last.heal), "mhp": roundi(last.mhp)})
						print("T883|%d|%s|%d敌|%s|%s|med=%.0f|acts=%s|%s" % [id, sc, n, "戴" if on else "不戴", pol, _med(v), str(last.acts) + " 回血%.0f/%.0f" % [last.heal, last.mhp], JSON.stringify(last.casts) + " TP" + str(last.tps)])
						if not best.has(on) or _med(v) > _med(best[on]):
							best[on] = v
				var rt := []
				for i in seeds:
					rt.append(float(best[true][i]) / maxf(1.0, float(best[false][i])))
				print("T883R|%d|%s|%d敌|中位比=%.3f|同种子比中位=%.3f|min=%.3f|max=%.3f" % [id, sc, n, _med(best[true]) / maxf(1.0, _med(best[false])), _med(rt), rt.min(), rt.max()])
	if out_file != "":
		var f := FileAccess.open(out_file, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	rb.free()
	print("T883_DONE")
	get_tree().quit()
