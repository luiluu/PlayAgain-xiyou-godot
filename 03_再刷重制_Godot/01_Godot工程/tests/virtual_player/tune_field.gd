extends Node
## 【cc·T992】调怪验场：一格（--cell）打 n 场，只出数字和英文键（云端收数会丢掉带中文的键和值）。由 07_开发环境/调怪验场.py 派，判线和报警都在那边。
##   … res://tests/virtual_player/tune_field.tscn -- --cell=up_22_jianxian_-_0 --n=10 --seed=1 --out=<json>
## cell＝种类_层_难度_线_分片：
##   up 上沿｜lo 下沿（队不变、换低一档练度）｜w4 四弱者｜ca 30 层的队打 31 层守层者（层写 31）｜en 骑士狂暴（敌人血放大到打不死，看第几回合全灭）
##   co 分栏：线那一段写 敌群.地图.进度（特殊战写 敌群.地图.进度.印记.是否首领 或 敌群.地图.进度.dragon）
## --trial：这一条里第一场掉血报「待判」的，同队同种子换两三档敌人血重打（T538 三档试测），拆出跟着血变的比例，写进那一行的 trial
## --elastic：不判这一格，改量「血量弹性」：同队同种子把敌人开场血乘 0.8、1、1.25 各打一遍，每场交每回合的 [我方行动数, 净掉血, 其中回血, 在场敌人编号]，
##   弹性和区间由 调怪验场.py 算。三档以外先试打几场，把血调到差不多目标回合打死（scale），原因见 _elastic
## --bleed=<比例>：只跟 --elastic 一起、对照用：每回合末再按敌人最大生命扣这么多，两种量法都该看得出来。
##   照实写进 freeze 和每一行，调怪验场.py 收到不为 0 的就报错；没带 --elastic 却带了它，直接报错不打
## 同一难度、同一种子、同一序号，up 和 lo 是同一支队。

const RF := preload("res://tests/virtual_player/real_floor.gd")
const LB := preload("res://tests/virtual_player/ladder_build.gd")
const T438 := preload("res://tests/virtual_player/t438_d271_benchmark.gd")
const BL := preload("res://tests/virtual_player/base_line_mode.gd")
const AT := preload("res://tests/virtual_player/t538_anchor_tools.gd")
const LINES := ["war", "famine", "death", "plague"]

var cell := ""
var n := 10
var seed_v := 1
var out_path := ""
var trial := false
var elastic := false
var bleed := 0.0
var scale := 1.0   # 敌人血乘几倍才差不多目标回合打死；同一条里后一场从前一场的数开始试
var crown := ""
var bench: Node   # 借 t438 的打法（守层者、鸿钧、骑士的开战准备和四栏掉血记账）


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "tune_field"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cell="):
			cell = a.substr(7)
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--bleed="):
			bleed = float(a.substr(8))
		elif a == "--elastic":
			elastic = true
		elif a == "--trial":
			trial = true
	_run.call_deferred()


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0   # 守层者不按神话掷
	crown = OS.get_cache_dir().path_join("tune_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	bench = T438.new()
	bench.hp_audit = true
	bench.split_on = true
	var p := cell.split("_")
	var kind := p[0]
	var f := int(p[1])
	var diff := p[2]
	var rows := []
	var errors := []
	if bleed != 0.0 and not elastic:
		errors.append("bleed_without_elastic")
		n = 0
	for i in n:
		var idx := int(p[4]) * n + i
		T438._reset_crown_file(crown)
		var r := _one(kind, f, diff, p[3], idx, errors)
		if r.is_empty():
			break
		r["bleed"] = bleed
		rows.append(r)
		print("TUNE %s seed=%d i=%d won=%d turns=%d" % [cell, seed_v, idx, r.won, r.turns])
	T438._cleanup_crown(crown, prev)
	XEnemy.force_roll = -1.0
	bench.free()
	var freeze: Dictionary = BL.new().freeze(LB.KIT)
	freeze["bleed"] = bleed
	var fh := FileAccess.open(out_path, FileAccess.WRITE)
	fh.store_string(JSON.stringify({"cell": cell, "seed": seed_v, "n": n, "freeze": freeze, "rows": rows, "errors": errors}))
	fh.close()
	for e in errors:
		print("TUNE_ERROR ", e)
	print("TUNE_DONE")
	get_tree().quit(0 if errors.is_empty() and rows.size() == n else 1)


func _one(kind: String, f: int, diff: String, arg: String, idx: int, errors: Array) -> Dictionary:
	var sd := seed_v * 1000 + idx
	var t := LB.pick_team(diff, sd, kind == "w4")
	if t.is_empty():
		errors.append("no_team")
		return {}
	var line: String = arg if LINES.has(arg) else LINES[idx % 4]
	var make := func() -> Dictionary:
		T438._reset_crown_file(crown)
		var x := LB.build(30 if kind == "ca" else f, diff, LB.lower(diff) if kind == "lo" else diff, t.team, t.helper, sd * 100 + f, line)
		if kind == "ca":
			RF.enter(x.state, 31)
		return x
	var b: Dictionary = make.call()
	var s: XState = b.state
	var rep: Dictionary = b.report
	for m in rep.missing:
		errors.append("missing:" + str(m))
	if f == 31:   # D291：承接层不发七印、神话
		for a in rep.actors:
			if a.qiyin > 0 or a.myth > 0:
				errors.append("f31_myth:%d" % a.id)
	var target := LB.target_turns(diff)
	bench.max_turns = target * 3   # 4.2：超时上限＝目标回合 × 3，到了算负、单列
	bench.target_turns = target
	var fs := sd * 100 + f
	if elastic:
		return _elastic(kind, f, line, arg, diff, fs, make, idx, errors)
	var enr := 0
	var r := {}
	match kind:
		"co":
			r = _column(s, arg.split("."), diff, fs)
		"en":
			var rule: Dictionary = XTianqiHorsemen.data().zhengdao[line]
			enr = int(rule.get("enrage", rule.get("doom_every_from", 0)))   # 勇者没有狂暴，看死期每回合点名那一回合
			bench.max_turns = enr + 12
			XEnemy.measure_hp_mult = 1000.0
			r = bench._fight_floor(s, f, line, fs)
			XEnemy.measure_hp_mult = 1.0
		_:
			r = bench._fight_floor(s, f, line, fs)
	if r.has("error"):
		errors.append("prepare_failed")
		return {}
	var g: Dictionary = r.hp_audit.get("gate", {})
	var pend: Array = r.hp_audit.get("entries", []).filter(func(e): return str(e.tag) == XTianqiHpAudit.PENDING and float(e.loss) != 0.0)   # 拆不清的入口和它占开场血几成（负的是回血）
	var tr := {}
	if trial and not bool(r.aborted) and g.get("verdict", "") == AT.WAIT50:
		trial = false   # 每条只试一场
		bench.max_turns = target   # 试测只数目标回合内的掉血，后面不用打
		tr = bench._hp_trial(func(): return make.call().state, f, line, fs, r, (func(): return _column(make.call().state, arg.split("."), diff, fs)) if kind == "co" else Callable())
	# 狂暴格把血放大了一千倍，掉血比例没意义，half 一律记 0
	return {"i": idx, "team": t.team, "helper": t.helper, "line": line, "won": int(r.won), "lost": int(r.lost), "timeout": int(r.timeout), "aborted": int(bool(r.aborted)),
		"turns": r.turns, "deaths": r.deaths, "falls": r.falls_total, "ehp": r.enemy_hp0, "left": r.enemy_hp_left_pct, "php": r.party_hp0, "split": r.split,
		"half": 0 if kind == "en" else {AT.REPORT: 1, AT.WAIT50: 2}.get(g.get("verdict", ""), 0),
		"trial": 0 if tr.is_empty() else {AT.REPORT: 1, AT.WAIT50: 2}.get(tr.gate.verdict, 3), "trial_phi": tr.get("gate", {}).get("hi"), "trial_turns": tr.get("turns_by_level", []),
		"trial_why": tr.get("entries", []).filter(func(e): return not bool(e.split.ok)).map(func(e): return "%s %s" % [e.entry, e.split.reason]),
		"pend": pend.map(func(e): return [str(e.key), snappedf(float(e.loss) / maxf(1.0, float(r.hp_audit.get("open_anchor", 1.0))), 0.0001)]),
		"phi": g.get("known", 0.0), "audit_bad": int(r.hp_audit.get("recon_bad", 0)),
		"fallback": rep.fallback, "empty": rep.empty, "scrolls": rep.scrolls, "enrage": enr}.merged(RF.row())


## 每回合掉血＝常数＋比例 p×血 时，N 回合打死的弹性＝1−pN；掉血过半那条线数的是目标回合 T 内的 pT。所以先把血调到差不多 T 回合打死（scale），再乘三档
func _elastic(kind: String, f: int, line: String, arg: String, diff: String, fs: int, make: Callable, idx: int, errors: Array) -> Dictionary:
	bench.curve_on = true
	bench.bleed = bleed
	var target := LB.target_turns(diff)
	var zd: Dictionary = XTianqiHorsemen.data().zhengdao.get(line, {}) if f >= 35 and diff == "zhengdao" else {}
	var enr := int(zd.get("enrage", zd.get("doom_every_from", 0)))
	var aim := mini(target, int(enr / 1.4)) if enr > 0 else target   # 血厚的那档也要在狂暴前打完
	var fight := func(k: float) -> Dictionary:
		var s: XState = make.call().state
		XEnemy.measure_hp_mult = scale * k
		var x: Dictionary = _column(s, arg.split("."), diff, fs) if kind == "co" else bench._fight_floor(s, f, line, fs)
		XEnemy.measure_hp_mult = 1.0
		return x
	var r := {}
	var lo := 0.0
	var hi := 0.0
	var tries := 0
	bench.max_turns = aim * 2
	while true:
		r = fight.call(1.0)
		if r.has("error"):
			errors.append("prepare_failed")
			return {}
		tries += 1
		if int(r.won) and r.turns >= ceili(aim * 0.8) and r.turns <= ceili(aim * 1.3) or tries >= 10 or hi > 0.0 and lo > 0.0 and hi / lo < 1.1:
			break
		var most := 0.0   # 目标回合内净掉血最多到开场血几成
		var sum := 0.0
		for c in r.curve.slice(0, aim):
			sum += float(c[1])
			most = maxf(most, sum / float(r.hp_audit.open_anchor))
		if int(r.won) and r.turns < aim:
			lo = scale
			scale = sqrt(lo * hi) if hi > 0.0 else scale * clampf(float(aim) / r.turns, 1.25, 8.0)
		else:
			hi = scale
			scale = sqrt(lo * hi) if lo > 0.0 else scale * clampf(most, 0.1, 0.8)
	if not int(r.won) and lo > 0.0:
		scale = lo   # 只差一点的两档一档赢一档不赢：用赢的
	bench.max_turns = target * 3
	var runs := []
	var recs := []   # 同样三档再用 T538 的拆法拆一遍（没做第四档验收），拆得开的格两种量法互相对
	for k in [1.0, 0.8, 1.25]:
		r = fight.call(k)
		recs.append({"h": float(r.hp_audit.open_anchor), "rec": r})
		var g: Dictionary = r.hp_audit.gate
		runs.append({"k": k, "won": int(r.won), "lost": int(r.lost), "aborted": int(bool(r.aborted)), "turns": r.turns, "h": r.hp_audit.open_anchor, "curve": r.curve, "deaths": r.deaths,
			"units": r.hp_audit.units.map(func(u): return [int(u.id), int(u.first_turn)]), "half": {AT.REPORT: 1, AT.WAIT50: 2}.get(g.verdict, 0), "phi": g.known, "bad": int(r.hp_audit.recon_bad)})
	var sp: Dictionary = AT.eval_three_levels(recs[0].rec.hp_audit, recs[0].h, target, recs)
	runs.sort_custom(func(x, y): return x.k < y.k)
	return {"i": idx, "won": runs[1].won, "turns": runs[1].turns, "scale": scale, "aim": target, "tries": tries, "enrage": enr, "runs": runs,
		"t538": {AT.REPORT: 1, AT.WAIT50: 2}.get(sp.gate.verdict, 3), "t538_phi": sp.gate.hi}.merged(RF.row())


## 分栏（杂兵～深渊、七印、龙）：照战斗入口.py 给的敌群、地图、进度开
func _column(s: XState, a: PackedStringArray, diff: String, fs: int) -> Dictionary:
	XState._become_current(s)
	RF.enter(s, int(s.flags[RF.KEY]), int(a[2]), int(a[1]), {"squad": "field"})   # 建档时站的是这一格的层；图、进度照战斗入口.py
	seed(fs + 55555)
	if a.size() > 4:
		if not XTianqiQiyinRule.prepare(a[3], a[4] == "1", {}):
			return {"error": "qiyin"}
	elif a.size() > 3:
		XTianqiQiyinDragonRun.prepare(diff)
	return bench._fight_troop(s, int(a[0]), true, T438.VPLogic.new())
