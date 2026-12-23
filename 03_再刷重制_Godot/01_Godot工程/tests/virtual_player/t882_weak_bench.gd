extends "res://tests/virtual_player/t773_breaker_bench.gd"
## 【cc·T882】弱者专属词条卡 2A 七人：戴和不戴的输出比（目标 95%～110%，最多 115%）。不是专项；单独跑：
##   占槽.py -- 07_开发环境/godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/t882_weak_bench.tscn -- --keys=w6 [--scenes=dummy,two,three,guard] [--seeds=10] [--base=0] [--turns=12] [--set=w6.many_pct:60]
## 口径同 T687／T855～T857（证道、75 级、31 层、装备逐层掷到 30 层的中位一套、本人法宝；同一个人、同一套装备、同一种子只切条目开关）。
## dummy 单木桩、two 两木桩、three 三木桩（防御钉住、攻击压到 1）；guard 31 层守层者（防御、抗性、出手是真的，只把血补满），guardNN 换成第 NN 层的守层者（看属性克制）。每回合补满血蓝，TP、冷却照真的。
## 出招：戴和不戴各按设计稿重算的最优打法（橙、娜莎戴上后出招会变，其余同一套顺序）。
const GD := preload("res://tests/virtual_player/baseline_dps.gd")
const HEROES := {
	"w6": {"id": 6, "learn": [164], "rot": [164]},
	"w19": {"id": 19, "learn": [6929, 731], "rot": [731, 6929]},
	"w30": {"id": 30, "learn": [596, 597], "rot": [597, 596]},
	"w55": {"id": 55, "learn": [2076, 2078, 2079, 2081, 2082], "rot": [2082, 2076], "all": [2079]},
	"w66": {"id": 66, "learn": [4508, 10716, 10717], "rot": [10717, 4508], "all": [10717, 10716], "all_on": [10717, 4508]},
	"w90": {"id": 90, "learn": [7451, 10726], "rot": [10726, 7451]},
	"w91": {"id": 91, "learn": [7471, 7472, 7473], "rot": [7473, 7472, 7471]},
}
var keys := []
var scenes := ["dummy", "two", "three", "guard"]
var long_turns := 12
var base := 0  # 种子从第几个起（分段跑）
var out := ""  # 云端量数用：--seed=N（第 N 个种子）、--out=文件.json


func _ready() -> void:
	seeds = 10
	var one := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--keys="):
			keys = Array(a.substr(7).split(","))
		elif a.begins_with("--scenes="):
			scenes = Array(a.substr(9).split(","))
		elif a.begins_with("--turns="):
			long_turns = int(a.substr(8))
		elif a.begins_with("--base="):
			base = int(a.substr(7))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--seed="):
			one = int(a.substr(7))
		elif a.begins_with("--set="):
			for kv in a.substr(6).split(","):
				var p := kv.split(":")
				var q := p[0].split(".")
				XTianqiWeakAffix.data().entries[q[0]].b2a[q[1]] = int(p[1])
	if keys.is_empty():
		keys = HEROES.keys()
	super()
	if one > 0:
		base = one - 1
		seeds = 1


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	var rows := {}
	for key in keys:
		var h: Dictionary = HEROES[key]
		var gear: Dictionary = CT.floor_gears([int(h.id)], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
		for r in gear[int(h.id)]:
			r.slot = int(r.slot)
		for sc in scenes:
			var ratio := []
			var last := {}
			var off := {}
			for i in seeds:
				off = _duel(h, key, gear, sc, false, 7730 + (i + base) * 101)
				last = _duel(h, key, gear, sc, true, 7730 + (i + base) * 101)
				ratio.append(float(last.total) / maxf(1.0, off.total))
			var sorted := ratio.duplicate()
			sorted.sort()
			var med: float = (sorted[(seeds - 1) / 2] + sorted[seeds / 2]) / 2.0
			rows["%s_%s" % [key, sc]] = {"ratio": ratio, "off": off.casts, "on": last.casts}
			print("T882|%s|%s|med %.3f|mean %.3f|%s|off %s|on %s" % [key, sc, med, ratio.reduce(func(x, y): return x + y, 0.0) / seeds, " ".join(ratio.map(func(x): return "%.3f" % x)), JSON.stringify(off.casts), JSON.stringify(last.casts)])
	if out != "":
		var fa := FileAccess.open(out, FileAccess.WRITE)
		fa.store_string(JSON.stringify(rows))
		fa.close()
	print("T882_DONE")
	get_tree().quit()


## 这名敌人挂不挂得上（免疫坏死的首领，玩家看一眼就知道光线开不了伤口，照原来的打法）
func _immune(lg, u, t, id: int) -> bool:
	if t.is_state_affected(id):
		return false
	return lg.state_rate(t, id) * lg._luk_rate(u, t) <= 0.0 or t.traits_set(XBattler.TRAIT_STATE_RESIST).has(id)


func _pick(lg, u, h: Dictionary, key: String, on: bool, n: int, t, n_left := 0) -> Array:
	if n > 1 and h.has("all"):
		return h.get("all_on", h.all) if on else h.all
	if key == "w55" and on and n_left > 0 and not _immune(lg, u, t, 10806):
		# 光线只顶替最弱的炮（重型歼敌弹），毁灭能量弹转好了先放；伤口快到期、灌满、或者最后一手就收；快打完不再开新的
		var left := XTianqiWeakMarks.left(lg, u, "w55", t)
		var sum := float(XTianqiWeakB2A._sums(lg, u).get(t, 0.0))
		var cd: int = u.cooldown_left(2082)
		if left > 0 and sum > 0.0 and (left <= 1 or n_left == 1 or sum * 1.5 >= XTianqiWeakB2A.burst_cap(lg, u, t)):
			return [2078]
		if cd > 0 and ((left <= 0 and n_left > 2) or (left == 2 and cd == 1 and sum > 0.0)):
			return [2078]
	return h.rot


func _duel(h: Dictionary, key: String, gear: Dictionary, sc: String, on: bool, sd: int) -> Dictionary:
	var id := int(h.id)
	var floor_no := int(sc.substr(5)) if sc.length() > 5 and sc.begins_with("guard") else 31
	XTianqiWeakAffix.test_entries.clear()
	if on:
		var ent: Dictionary = XTianqiWeakAffix.data().entries[key].duplicate(true)
		ent.enabled = true
		XTianqiWeakAffix.test_entries[key] = ent
	var s: XState = CT.build_state([id], gear, floor_no, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(id)
	for k in h.learn:
		if not a.skill_ids.has(int(k)):
			a.learn_skill(int(k))
	a.keep_unequippable = true
	if not (a.equips[0] is Dictionary) or (a.equips[0] as Dictionary).is_empty():
		print("T882_WARN no weapon ", id)
		a.equips[0] = {"kind": "weapon", "base": 1, "etypeId": 1, "name": "测试兵器", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "wtypeId": 1}
	var w: Dictionary = a.equips[0].duplicate(true)
	w[XTianqiWeakAffix.ITEM_KEY] = {"key": key}
	a.equips[0] = w
	for k in h.learn:  # 掷到的主手类型对不上，他的招就全放不出来（只会普攻）：属性词条不动，只把类型换成招式要的
		var need := XDB.rec("Skills", int(k))
		if not XBattleLogic.wtype_ok(a, need):
			w.wtypeId = maxi(int(need.get("requiredWtypeId1", 0)), int(need.get("requiredWtypeId2", 0)))
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	seed(sd)
	var n := int({"two": 2, "three": 3}.get(sc, 1))
	var troop := CT.dummy_troop(3 if n > 1 else 1)
	if sc.begins_with("guard"):
		troop = int(GD.GUARDIAN[floor_no])
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var ds: Array = lg.alive(lg.enemies)
	if not sc.begins_with("guard"):
		ds = ds.slice(0, n)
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
	for x in lg.actors:
		x.tp = 0.0
	for r in long_turns:
		for d in ds:
			if not sc.begins_with("guard"):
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
			var cmd: Array = [u.attack_skill(), ds[0]] if u is XActor else lg.decide(u)
			if u is XActor:
				for sid in _pick(lg, u, h, key, on, ds.size(), ds[0], long_turns - r):
					var sk := XTianqiWeakAffix.skill_view(XDB.rec("Skills", int(sid)), u)
					if lg.can_use(u, sk):
						cmd = [sk, ds[0]]
						break
			var before: Array = ds.map(func(d): return float(d.hp))
			lg.act(u, cmd[0], cmd[1])
			lg.run_events()  # 公共事件强制出来的招算本人的
			if u is XActor:
				for i in ds.size():
					total += maxf(0.0, before[i] - float(ds[i].hp))
				var cid := str(cmd[0].get("id", 0)) if cmd[0] is Dictionary else "-"
				casts[cid] = int(casts.get(cid, 0)) + 1
			for d in ds:
				d.hp = d.mhp
		if lg.is_over():
			print("T882_WARN over ", key, " ", sc, " on ", on, " r", r)
			break
		lg.end_turn()
	lg.end_battle(0)
	return {"total": total, "casts": casts}
