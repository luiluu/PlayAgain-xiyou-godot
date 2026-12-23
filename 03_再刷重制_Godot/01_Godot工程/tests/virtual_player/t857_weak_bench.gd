extends "res://tests/virtual_player/t773_breaker_bench.gd"
## 【cc·T857】弱者专属词条卡 1C 四人：戴和不戴的输出比（目标 95%～110%，最多 115%）。不是专项；单独跑：
##   占槽.py -- 07_开发环境/godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/t857_weak_bench.tscn -- --keys=w36 [--scenes=dummy,three,guard] [--seeds=10] [--turns=12] [--set=w36.pct:90]
## 口径同 T687／T773／T855（证道、75 级、31 层、装备逐层掷到 30 层的中位一套、本人法宝；同一个人、同一套装备、同一种子只切条目开关）。
## dummy 单木桩、three 三木桩（防御钉住、攻击压到 1）；guard 31 层守层者（防御、抗性、出手是真的，只把血补满）。我方每回合补满血蓝，TP、冷却照真的。
## 至尊宝、天蓬靠队友，各带一名：至尊宝带会火招的队友，天蓬带会 50 TP 爆发的至尊宝。比值＝(本人不戴的伤害＋戴上后两人合计多出来的)÷本人不戴的伤害。
const GD := preload("res://tests/virtual_player/baseline_dps.gd")
const HEROES := {
	"w36": {"id": 36, "mate": 71, "learn": [1083, 1089], "rot": [1083], "mate_learn": [2511, 2518], "mate_single": [2511], "mate_all": [2518]},
	"w37": {"id": 37, "mate": 36, "learn": [1094, 1095, 1098], "rot": [[1098, 1094]], "rot_all": [[1098, 1095]], "mate_learn": [1083, 1086], "mate_single": [1086, 1083], "mate_all": [1086, 1083]},
	"w37b": {"key": "w37", "own_gear": 36, "id": 37, "mate": 1, "learn": [1094, 1095, 1098], "rot": [[1098, 1094]], "rot_all": [[1098, 1095]], "mate_learn": [101, 160, 502], "mate_single": [502, 101, 160], "mate_all": [502, 160, 101]},  # 队友换狗逍遥：极缺 TP（量数台里他的 TP 全程是 0，只能放 1.8 倍的万剑诀，一给就换成 7.2 倍的剑神诀），当上界看
	"w37c": {"key": "w37", "own_gear": 36, "id": 37, "mate": 32, "learn": [1094, 1095, 1098], "rot": [[1098, 1094]], "rot_all": [[1098, 1095]], "mate_learn": [1696, 1699], "mate_single": [1699, 1696], "mate_all": [1699, 1696]},  # 不缺 TP 的队友：劈颅重击 3.6 倍自回 20 TP，满 50 放战神强踢 7.2 倍
	"w78": {"id": 78, "learn": [3742, 3748, 10721], "turns": 24},
	"w80": {"id": 80, "learn": [4448, 4450]},
}
const WTYPE := {36: [1083], 80: [4448], 1: [101]}
var keys := []
var scenes := ["dummy", "three", "guard"]
var long_turns := 0
var base := 0  # 种子从第几个起（分段跑）
var why := false  # 放不出招时打出原因


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--keys="):
			keys = Array(a.substr(7).split(","))
		elif a.begins_with("--scenes="):
			scenes = Array(a.substr(9).split(","))
		elif a.begins_with("--turns="):
			long_turns = int(a.substr(8))
		elif a.begins_with("--base="):
			base = int(a.substr(7))
		elif a == "--why":
			why = true
		elif a.begins_with("--set="):
			for kv in a.substr(6).split(","):
				var p := kv.split(":")
				var q := p[0].split(".")
				XTianqiWeakAffix.data().entries[q[0]].b1c[q[1]] = int(p[1])
	if keys.is_empty():
		keys = HEROES.keys()
	seeds = 10
	super()


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	for hk in keys:
		var h: Dictionary = HEROES[hk]
		var ek := str(h.get("key", hk))
		var ids := [int(h.id)] + ([int(h.mate)] if h.has("mate") else [])
		var gear: Dictionary = CT.floor_gears(ids, [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
		if h.has("own_gear"):  # 换队友时天蓬照穿原来那一套，两组才能比（掷装是全队一起分的）
			gear[int(h.id)] = CT.floor_gears([int(h.id), int(h.own_gear)], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30][int(h.id)]
		for id in ids:
			for r in gear[id]:
				r.slot = int(r.slot)
		for sc in scenes:
			var ratio := []
			var last := {}
			var off := {}
			for i in seeds:
				off = _duel(h, ek, gear, sc, false, 7730 + (i + base) * 101)
				last = _duel(h, ek, gear, sc, true, 7730 + (i + base) * 101)
				ratio.append((float(off.own) + float(last.total) - float(off.total)) / maxf(1.0, off.own))
			var sorted := ratio.duplicate()
			sorted.sort()
			var med: float = (sorted[(seeds - 1) / 2] + sorted[seeds / 2]) / 2.0
			print("T857|%s|%s|med %.3f|mean %.3f|%s|off %s|on %s" % [hk, sc, med, ratio.reduce(func(x, y): return x + y, 0.0) / seeds, " ".join(ratio.map(func(x): return "%.3f" % x)), JSON.stringify(off.casts), JSON.stringify(last.casts)])
	print("T857_DONE")
	get_tree().quit()


## 白起的最优出招（戴和不戴都用这一个，只差能不能赊）：小招 3、断天休 7.2／满 6 点 12、赊的 7.2×(1+赊来加成)；空自若暴击多得 1 点，
## 这套装备下几乎必暴击，按每次 2 点算；第一次攒满 6 点那根之后再动一次（潇潇有蹄鸣，每场一次）
var _memo := {}


func _bq(left: int, q: int, d: int, used: bool, on: bool) -> Array:
	if left <= 0:
		return [0.0, false]
	var k := [left, q, d, used, on]
	if _memo.has(k):
		return _memo[k]
	var pay := mini(d, 2)
	var q2 := mini(6, q + 2 - pay)
	var again: bool = not used and q2 >= 6 and q < 6
	var small: float = 3.0 + float(_bq(left if again else left - 1, q2, d - pay, used or again, on)[0])
	var big := -1.0
	if q >= 3 and d == 0:
		if q >= 6:
			big = 12.0 + float(_bq(left - 1, q - 6, 0, used, on)[0])
		elif on:
			big = 7.2 * (1.0 + XTianqiWeakB1C._p("w80", "loan_pct", 50) / 100.0) + float(_bq(left - 1, 0, mini(6 - q, XTianqiWeakB1C._p("w80", "owe", 1)), used, on)[0])
		else:
			big = 7.2 + float(_bq(left - 1, q - 3, 0, used, on)[0])
	var out := [maxf(small, big), big > small]
	_memo[k] = out
	return out


## 这一手放什么（戴和不戴各按自己的最优出招，照 v0.6 重算的打法）
func _pick(lg, u, h: Dictionary, key: String, on: bool, many: bool, left: int) -> Array:
	var want := []
	if int(u.actor_id) == 36 and h.has("mate") and int(h.mate) == 36:
		want = h.mate_single
	elif h.has("mate") and int(u.actor_id) == int(h.mate):
		want = (h.mate_all if many else h.mate_single)
	elif key == "w78":
		if many:
			want = [3748]
		elif on and XTianqiWeakB1C.layers(u) >= 6:
			want = [10721, 3748]
		else:
			want = [10721, 3742]
	elif key == "w80":
		var best := _bq(left, XTianqiWeakB1C.qi(lg), XTianqiWeakB1C.debt(lg, u), u.has_meta("t857_burst"), on)
		want = [4450, 4448] if best[1] else [4448]
	else:
		var r: Array = h.get("rot_all", h.rot) if many else h.rot
		want = r[0] if r[0] is Array else r
	return want


func _duel(h: Dictionary, key: String, gear: Dictionary, sc: String, on: bool, sd: int) -> Dictionary:
	var id := int(h.id)
	XTianqiWeakAffix.test_entries.clear()
	if on:
		var e: Dictionary = XTianqiWeakAffix.data().entries[key].duplicate(true)
		e.enabled = true
		XTianqiWeakAffix.test_entries[key] = e
	var ids := [id] + ([int(h.mate)] if h.has("mate") else [])
	var s: XState = CT.build_state(ids, gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	for x in ids:
		var a: XActor = s.actor(x)
		for k in (h.learn if x == id else h.get("mate_learn", [])):
			if not a.skill_ids.has(int(k)):
				a.learn_skill(int(k))
		if x == id:
			var w = a.equips[0]
			if not (w is Dictionary) or (w as Dictionary).is_empty():
				print("T857_WARN no weapon ", id)
				w = {"kind": "weapon", "base": 1, "etypeId": 1, "name": "测试兵器", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "wtypeId": 1}
				a.keep_unequippable = true
				a.equips[0] = w
			w[XTianqiWeakAffix.ITEM_KEY] = {"key": key}
		for k in WTYPE.get(x, []):  # 掷到的主手类型对不上，他的招就全放不出来（只会普攻）：属性词条不动，只把类型换成招式要的
			var hand = a.equips[0]
			if hand is Dictionary and not XBattleLogic.wtype_ok(a, XDB.rec("Skills", int(k))):
				var h2: Dictionary = hand.duplicate(true)
				var need := XDB.rec("Skills", int(k))
				h2.wtypeId = maxi(int(need.get("requiredWtypeId1", 0)), int(need.get("requiredWtypeId2", 0)))
				a.keep_unequippable = true
				a.equips[0] = h2
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
	seed(sd)
	var many := sc == "three"
	var troop := CT.dummy_troop(3 if many else 1)
	if sc == "guard":
		troop = int(GD.GUARDIAN[31]) if GD.GUARDIAN.has(31) else int(XGuardianRework.TROOPS[31])
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var ds: Array = lg.alive(lg.enemies)
	if sc != "guard":
		ds = ds.slice(0, 3 if many else 1)
		for d in ds:
			_pin(d)
		for e in lg.enemies.filter(func(x): return not ds.has(x)):
			e.hp = 0.0
			e.add_state(1)
	else:
		for d in ds:
			d.add_param(0, 1.0e10)
	var total := 0.0
	var own := 0.0
	var casts := {}
	_memo.clear()
	for x in lg.actors:
		x.tp = 0.0
	var n_turns: int = long_turns if long_turns > 0 else int(h.get("turns", turns))
	for r in n_turns:
		for d in ds:
			if sc != "guard":
				K._pin_def(d)
			d.hp = d.mhp
		for x in lg.actors:
			if x.is_dead():
				x.remove_state(1)
			x.hp = x.mhp
			x.mp = x.mmp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			var cmd: Array = [u.attack_skill(), ds[0]] if u is XActor else lg.decide(u)  # 我方不走智能选招（一场要十几秒），照 _pick 的打法
			if u is XActor:
				for sid in _pick(lg, u, h, key, on, many, n_turns - r):
					var sk := XTianqiWeakAffix.skill_view(XDB.rec("Skills", int(sid)), u)
					if lg.can_use(u, sk):
						cmd = [sk, ds[0]]
						break
			if why and u is XActor and on:
				for sid in _pick(lg, u, h, key, on, many, n_turns - r):
					var sk: Dictionary = XDB.rec("Skills", int(sid))
					var c: Dictionary = lg.skill_cost(u, sk)
					print("WHY r%d %d skill %d use %s wtype %s(need %s/%s) stype %s/%s seal %s cd %s meets %s mp %d/%d tp %d/%d hp %s item %s qi %s blocks %s" % [r, u.actor_id, sid, lg.can_use(u, sk), XBattleLogic.wtype_ok(u, sk), sk.get("requiredWtypeId1"), sk.get("requiredWtypeId2"), sk.stypeId, u.traits_set(XBattler.TRAIT_STYPE_ADD), u.traits_set(XBattler.TRAIT_STYPE_SEAL), u.cooldown_left(int(sid)), XTianqiSkills.meets(u, sk), u.mp, c.mp, u.tp, c.tp, lg.can_pay_hp(u, sk), lg.can_pay_items(u, sk), XTianqiWeakB1C.qi(lg), XTianqiWeakB1C.blocks(lg, u, sk)])
			var before: Array = ds.map(func(d): return float(d.hp))
			var q0 := XTianqiWeakB1C.qi(lg)
			if u is XActor and int(u.actor_id) == 80 and XTianqiWeakB1C.form_of(lg, u, int(cmd[0].get("id", 0))) == XTianqiWeakB1C.LOAN:
				casts["赊"] = int(casts.get("赊", 0)) + 1
			if u is XActor and int(u.actor_id) == 37 and int(cmd[0].get("id", 0)) == 1098:
				casts["耗TP"] = casts.get("耗TP", []) + [int(u.tp)]
			lg.act(u, cmd[0], cmd[1])
			if key == "w80" and q0 < 6 and XTianqiWeakB1C.qi(lg) >= 6:
				u.set_meta("t857_burst", true)
			if u is XActor:
				var got := 0.0
				for i in ds.size():
					got += maxf(0.0, before[i] - float(ds[i].hp))
				total += got
				if int(u.actor_id) == id:
					own += got
				var cid := "%d:%s" % [u.actor_id, str(cmd[0].get("id", 0)) if cmd[0] is Dictionary else "-"]
				casts[cid] = int(casts.get(cid, 0)) + 1
			var mid: Array = ds.map(func(d): return float(d.hp))
			lg.run_events()  # 原版印记追击（queue_force 1090）在这里打出来，算本人的
			for i in ds.size():
				var ex := maxf(0.0, mid[i] - float(ds[i].hp))
				total += ex
				own += ex
				if ex > 0.0:
					casts["forced"] = int(casts.get("forced", 0)) + 1
			for d in ds:
				d.hp = d.mhp
		if lg.is_over():
			print("T857_WARN over ", key, " ", sc, " on ", on, " r", r)
			break
		lg.end_turn()
	lg.end_battle(0)
	return {"total": total, "own": own, "casts": casts}
