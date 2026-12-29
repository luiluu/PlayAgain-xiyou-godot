extends "res://tests/virtual_player/t863_attack_line_bench.gd"
## T978 加 --steal：身上多一条 6% 词条吸血（副手格），每手出手前压到 1 点生命，另记每手回血占最大生命的百分比
## 【cc·T977】攻击速度改百分比前后对照：attack_line.actors 名单 43 人，同一身装备、同一种子、单人木桩，只按普攻打 4 回合，记每一手的伤害、段数、回的 TP。
## 普攻浮动清零、不暴击（段数前后不同，随机流会错开，留着浮动 3% 的差看不出来）。两边工程各跑一遍，按行比。
## full＝本人武器第一条词条换成连击＋道法连击（真形）；half＝斩风＋道法连击（真形前）
const T := 4
var steal := OS.get_cmdline_user_args().has("--steal")
var many := 2  # --n=：几个种子
var kinds := {}  # 每一手按打出来的招分开记：招号×段数 → [手数, 伤害合计]（会随机变招、出黑闪的人看这个）


## 同一个人只建一次档：两种打法、几个种子接着用，每场前把武器、境界、状态摆回去
func _t977(s: XState, a: XActor, worn: Dictionary, mode: String, sd: int) -> Array:
	XState.current = s
	a.state_ids.clear()
	a.cooldowns.clear()
	if mode == "half":
		var w := B.make("zhanfeng", "seal", s, _rng(sd))
		s.register_gear(w)
		a.equips[0] = w
	else:
		a.equips[0] = worn if not worn.is_empty() else null
	var zq := XZhenqi.data(a)
	zq.daofa = {"lianji": 1}
	zq.daofaStages = {"lianji": 3}
	XZhenqi.learn_key(a, "daofa:lianji")
	var realm := 3 if mode == "half" else 4
	zq["brand_realm"] = realm
	zq["brand"] = XTianqiBrand.node_of(realm)
	zq.erase(XTianqiBrandRealm.KEY)
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()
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
	var total := 0.0
	var own := 0.0
	var segs := 0
	var acts := 0  # 再动会多出几手，按手平均才比得了
	var tp := 0.0
	var healed := 0.0
	for _r in T:
		K._pin_def(foe)
		foe.hp = foe.mhp
		a.hp = a.mhp
		a.mp = a.mmp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			if not is_same(u, a):
				lg.act(u, null, null)
				continue
			var sk: Dictionary = a.attack_skill().duplicate(true)
			sk.damage.variance = 0
			sk.damage.critical = false
			sk.hitType = 0
			var before := float(foe.hp)
			a.tp = 0.0
			if steal:
				a.hp = 1.0
			acts += 1
			var logs: Array = lg.act(a, sk, foe)
			tp += a.tp
			healed += (a.hp - 1.0) / a.mhp * 100.0 if steal else 0.0
			total += maxf(0.0, before - float(foe.hp))
			var mine: Array = logs.filter(func(h): return h is Dictionary and str(h.get("type", "")) == "hit" and is_same(h.get("user"), a) and h.get("target") is XEnemy)
			var key := ",".join(PackedStringArray(mine.map(func(h): return str(int(h.skill.get("id", 0))) + ("!" if bool(h.critical) else ""))))
			var k: Array = kinds.get_or_add(key, [0, 0.0])
			k[0] += 1
			k[1] += maxf(0.0, before - float(foe.hp))
			for h in logs:
				if h is Dictionary and str(h.get("type", "")) == "hit" and is_same(h.get("user"), a) and h.get("target") is XEnemy and a.is_attack(h.skill):
					segs += 1
					own += float(h.hp)
		if lg.is_over():
			break
		lg.end_turn()
	lg.end_battle(0)
	acts = maxi(1, acts)
	return [total / acts, own / acts, float(segs) / acts, tp / acts, a.attack_skill_id(), a.state_ids.duplicate(), healed / acts]


func _run() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--n="):
			many = int(x.substr(4))
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	XTianqiFukong.test_free_route = true
	var todo: Array = ids if not ids.is_empty() else XTianqiSkills.data().attack_line.actors.keys().map(func(x): return int(x))
	for id in todo:
		var t0 := Time.get_ticks_msec()
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
		for r in gear[id]:
			r.slot = int(r.slot)
		var s: XState = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
		s.flags.tianqi["line"] = "war"
		var a: XActor = s.actor(id)
		a.keep_unequippable = true
		if id == 181:
			XTianqiFukong.set_fukong_route(a, "alien")
		var own: Dictionary = a.equips[0] if a.equips[0] is Dictionary else {}
		if steal:
			var ls := {"kind": "armor", "name": "吸血", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3, "tianqi_affixes": [{"key": "lifesteal", "tier": 4, "grade": "perfect", "extra": {}}]}
			a.equips[1] = ls
		if not own.is_empty():
			var affixes: Array = own.get("tianqi_affixes", [{}]).duplicate(true)
			if affixes.is_empty():
				affixes = [{}]
			affixes[0] = {"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}
			XTianqiAffixRoll.set_affixes(own, affixes)
		for mode in ["full", "half"]:
			var rows := []
			kinds = {}
			var t1 := Time.get_ticks_msec()
			for i in many:
				rows.append(_t977(s, a, own, mode, 9770 + i * 101))
			var avg := func(k: int) -> float: return rows.reduce(func(acc, r): return acc + float(r[k]), 0.0) / rows.size()
			print("T977|%s" % JSON.stringify({"id": id, "name": XTextFix.actor_name(id, str(XDB.rec("Actors", id).name)), "mode": mode, "dpt": rows.map(func(r): return roundi(r[0])), "own": roundi(avg.call(1)), "segs": avg.call(2), "tp": avg.call(3), "atk": rows[0][4], "states": rows[0][5], "kinds": kinds, "heal": avg.call(6), "ms": [t1 - t0, Time.get_ticks_msec() - t1]}))
	print("T977_DONE")
	get_tree().quit()
