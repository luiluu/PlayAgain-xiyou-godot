extends Node
## 【cc·T773】破印兵器三把样板的单人输出比：同一个人、同一套装备，只换主手武器。不是专项（不在 tests/ 顶层）；单独跑：
##   07_开发环境/godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/t773_breaker_bench.tscn -- [--key=zhanfeng] [--seeds=4] [--turns=12]
## 口径：证道（超强者才上得了场；木桩不看难度）、75 级、31 层；装备＝逐层掷到 30 层的中位一套（c_tier.floor_gears），本人法宝、输出烙印 75%；木桩一只、防御钉住、每回合补满、攻击压到 1；
## 我方每回合补满生命，魔法和 TP 照真打走（只在开场补满）；选招走智能选招。三种规则：无、灰印（没有暴击）、默印（双数回合沉默）。
## 比的武器（75 级不朽和破印阶挂同一组 6 条词条，四阶，按种子掷）：
##   seal 破印阶；seal_off 破印阶但关掉固有特效（XTianqiBreaker.ENABLED=false）；normal 同级普通不朽武器（带原版固定词条）；
##   qiyin_same 同 qiyin_fix、词条换成跟破印阶同一组 6 条＋它自己 1 条（只比底子和固有）；
##   qiyin 80 级神话七印武器（7 条词条，main 现状）；qiyin_fix 同一把、底子照标称算（避开 elem_amp_view 丢等级品质那处）。
const CT := preload("res://tests/virtual_player/c_tier.gd")
const K := preload("res://tests/virtual_player/k_calibrate.gd")
const B := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")
const CASES := {
	"zhanfeng": {"actors": [150, 70], "normal": 1842, "seal": "hong", "wt": "剑"},
	"dunfeng": {"actors": [92, 93], "normal": 1832, "seal": "hui", "wt": "太刀"},
	"zhihu": {"actors": [87, 67], "normal": 1840, "seal": "hei", "wt": "拳套"},
}
var seeds := 4
var turns := 12
var only := ""
var foes := 1  # --foes=2：留两只木桩（T838 R1 量多目标），伤害合计；缺省一只，口径同前


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t773_breaker_bench"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--key="):
			only = a.substr(6)
		elif a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--turns="):
			turns = int(a.substr(8))
		elif a.begins_with("--foes="):
			foes = int(a.substr(7))
	_run.call_deferred()


func _rng(sd: int) -> Callable:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	return func(): return r.randf()


func _weapon(which: String, key: String, s: XState, sd: int) -> Dictionary:
	var c: Dictionary = CASES[key]
	var ours := B.make(key, "seal", s, _rng(sd))
	match which:
		"seal", "seal_off":
			return ours
		"normal":
			var n := XGear.template("weapon", int(c.normal))
			XTianqiAffixRoll.set_affixes(n, ours.tianqi_affixes.duplicate(true))
			return n
	var q := XTianqiQiyinEquip.make({"kind": "weapon", "seal": c.seal, "wtype": c.wt}, "jianxian", XRandomStream.create(XRandomStream.hex64(sd), "qiyin"))
	if which != "qiyin":
		q.base = 1
		q.id = 1
	if which == "qiyin_same":  # 换上同一组 6 条，再留它自己的 1 条，凑满 7 条
		var m: Dictionary = XTianqiQiyinEffects.mark_of(q)
		var list: Array = ours.tianqi_affixes.map(func(x): return {"key": x.key, "grade": x.grade, "extra": x.get("extra", {})})
		for x in m.affixes:
			if list.size() < 7 and not list.any(func(y): return y.key == x.key):
				list.append(x)
		m.affixes = list
	return q


## T870：每次行动后把预约的公共事件、强制行动跑完（同战斗画面）。默认不跑，旧数逐字不变；t867_foes 打开。
## 原来漏了：命运编织者 94 靠 6861 → CE1213 强制放命运招出伤，木桩上量成 0（小A 1223 批 1 复核第五节）
var event_tail := false


func _one(id: int, gear: Dictionary, key: String, which: String, rule: String, sd: int) -> Dictionary:
	B.ENABLED = true
	var s: XState = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(id)
	a.keep_unequippable = true
	var w := _weapon(which, key, s, sd)
	s.register_gear(w)
	a.equips[0] = w
	B.ENABLED = which != "seal_off"
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	seed(sd)
	if rule != "":
		XTianqiQiyinRule.prepare(rule)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	if lg.actors.size() != 1 or int(lg.actors[0].actor_id) != id:
		print("T773_WARN party ", lg.actors.map(func(x): return x.actor_id))
	var ds: Array = lg.alive(lg.enemies).slice(0, foes)
	if ds.size() != foes:
		print("T773_WARN foes ", ds.size())
	for d in ds:
		_pin(d)
	for e in lg.enemies.filter(func(x): return not ds.has(x)):  # 这个敌群不止一只：另外几只开场就倒，只留木桩
		e.hp = 0.0
		e.add_state(1)
	var total := 0.0
	var acts := 0
	var normals := 0
	a.tp = 0.0
	for _r in turns:
		for d in ds:
			K._pin_def(d)
			d.hp = d.mhp
		a.hp = a.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			var cmd := lg.decide(u)
			var before: Array = ds.map(func(d): return float(d.hp))
			lg.act(u, cmd[0], cmd[1])
			if event_tail:
				lg.run_events()
			if u is XActor:
				for i in ds.size():
					total += maxf(0.0, before[i] - float(ds[i].hp))
				acts += 1
				if cmd[0] is Dictionary and a.is_attack(cmd[0]):
					normals += 1
		if lg.is_over():
			print("T773_WARN over ", id, which, rule, " r", _r, " d.hp ", ds[0].hp, " a.hp ", a.hp)
			break
		lg.end_turn()
	var out := {"dpt": total / turns, "atk": a.atk, "mat": a.mat, "cri": a.cri, "acts": acts, "normals": normals, "rule": XTianqiQiyinRule.rule_of(lg)}
	lg.end_battle(0)
	B.ENABLED = true
	return out


func _pin(d) -> void:
	d._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
	d.horseman = {}  # 规则场会把敌人重标成七印精英（XTianqiQiyinRule.rebase）：摘掉，三种规则打同一只木桩
	d.param_mark_dirty()
	d.refresh_passive()
	d.add_param(0, 1.0e10)
	d.add_param(2, 1.0 - float(d.param(2)))
	d.add_param(4, 1.0 - float(d.param(4)))
	d.param_mark_dirty()


func _run() -> void:
	XMessageBox.auto = true
	for key in CASES:
		if only != "" and only != key:
			continue
		for id in CASES[key].actors:
			var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
			for r in gear[id]:
				r.slot = int(r.slot)
			gear[id] = gear[id].filter(func(r): return int(r.slot) != 0)
			for rule in ["", "hui", "mo"]:
				var m := {}
				for which in ["seal", "seal_off", "normal", "qiyin", "qiyin_fix", "qiyin_same"]:
					var v := []
					var last := {}
					for i in seeds:
						last = _one(int(id), gear, key, which, rule, 7730 + i * 101)
						v.append(last.dpt)
					m[which] = [v.reduce(func(x, y): return x + y, 0.0) / v.size(), last]
				if m.seal[0] <= 0.0:
					print("T773_WARN zero ", id)
				var base: float = maxf(1.0, m.normal[0])
				print("T773|%s|%s|%s|%s|%s" % [key, XDB.rec("Actors", id).name, rule, m.seal[1].rule, " ".join(m.keys().map(func(x): return "%s=%.3f(atk%d cri%.2f acts%d n%d)" % [x, m[x][0] / base, m[x][1].atk, m[x][1].cri, m[x][1].acts, m[x][1].normals]))])
	print("T773_DONE")
	get_tree().quit()
