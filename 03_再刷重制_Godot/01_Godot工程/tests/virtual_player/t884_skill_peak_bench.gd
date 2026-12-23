extends "res://tests/virtual_player/t773_breaker_bench.gd"
## 【cc·T884】技能 11～13 级量数：台同 T773（证道、75 级、31 层中位装备、钉住防御的木桩、10 回合，每回合给 25 TP、补满魔法），伤害是全部木桩合计、每回合。技能都按 10 级起。
##   off T884 关（现在）   on 开、全 10 级（只差治疗和功能招省消耗）   m13 主招（off 那遍伤害占比最高的招）练成 13 级   m13n 同 m13、只要等级不要新效果
##   （每件装备另按种子掷一套真词条，各模式同一套）   swap 三件装备各拿一条换成 +1 主招（T873 开，先换特效层，没有就换最后一条）   solo／solo13 全程只放一个常规招，10／13 级（放不出就普攻）
##   top＝一次行动打出的最高伤害。--support：治疗、护盾的人，每回合对残血／快满血的队友放一次，量到回合结束队友多了多少血、放完有多少护盾、花多少蓝（都是上限的 %）；none＝不放招，自带的回血。
## 跑法：godot … res://tests/virtual_player/t884_skill_peak_bench.tscn -- --id=150 --seed=1 --out=/tmp/x.json（云端量数.py --each id=…）
const MATE := 2  # 受治疗的队友
const REGULAR := ["常规·全体", "常规·多段或随机", "常规·单体"]
var aid := 0
var sd0 := 1
var out_path := ""
var support := false
var by_root := {}  # 最近一遍里每招打了多少


func _ready() -> void:
	turns = 10
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--id="):
			aid = int(x.substr(5))
		elif x.begins_with("--seed="):
			sd0 = int(x.substr(7))
		elif x.begins_with("--out="):
			out_path = x.substr(6)
		elif x == "--support":
			support = true
	super()


func _switches(mode: String) -> void:
	XTianqiSkillLevel.ENABLED = not mode in ["off", "none"]
	XTianqiSkillPeak.ENABLED = not mode in ["off", "none"]
	XTianqiSkillPeak.EFFECTS = mode != "m13n"
	XTianqiSkillAffix.ENABLED = false  # 掷词条时关着，各模式掷出来才一样；swap 换完再开


## 队里第一个是要量的人；main＝要点的那一招（组根）
func _prep(team: Array, gear: Dictionary, mode: String, main: int) -> Array:
	_switches(mode)
	var s: XState = CT.build_state(team, gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(int(team[0]))
	a.keep_unequippable = true
	for i in a.equips.size():  # 每件按种子掷真词条（和掉落同一个掷法），各种模式同一套
		var eq = a.equips[i]
		if eq is Dictionary and XTianqiAffixRoll.slot_key(eq) != "":
			var got := XTianqiAffixRoll.roll(eq, XTianqiAffixRoll.slot_key(eq), "zhengdao", _rng(884 + sd0 * 1009 + i * 31), 0, s)
			if not got.is_empty():
				XTianqiAffixRoll.set_affixes(eq, got)
	for eq in a.equips:  # 掷到的装备自己换普攻的（主手、副手都有）：不回 TP，招放不出来，技能流不会拿；去掉那一行、面板不变，同 T881 台
		if eq is Dictionary:
			eq.note = RegEx.create_from_string("(?i)<Replace Attack:[^>]*>").sub(str(eq.get("note", "")), "", true)
	for sk in a.skills() + [a.attack_skill()]:
		a.mastery_levels[int(sk.id)] = 10  # 去掉替换普攻之后再设，不然 1 号普攻在关着时是 0 级
		a.mastery_group[XTianqiSkillLevel.root(a, int(sk.id))] = [10, 0]
	var swapped := 0
	if mode in ["m13", "m13n", "solo13", "h13"]:
		a.mastery_group[main] = [13, 0]
		for sk in a.skills():
			if XTianqiSkillLevel.root(a, int(sk.id)) == main:
				a.mastery_levels[int(sk.id)] = 13
	elif mode == "swap":
		for it in a.equips:
			if not it is Dictionary or swapped >= 3 or (it.get("tianqi_affixes", []) as Array).is_empty() or not _slot_ok(it):
				continue
			var list: Array = it.tianqi_affixes.duplicate(true)
			var at := list.size() - 1
			for i in list.size():
				if str(XTianqiAffixTable.affix(str(list[i].key)).get("layer", "")) == "special":
					at = i
					break
			list[at] = {"key": "skill_level", "tier": 4, "grade": "normal", "extra": {"actor": aid, "skill": main}}
			XTianqiAffixRoll.set_affixes(it, list)
			swapped += 1
		XTianqiSkillAffix.ENABLED = true
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	if OS.get_cmdline_user_args().has("--trace"):
		print("TRACE_GEAR ", mode, " ", a.equips.map(func(q): return [XTianqiAffixRoll.slot_key(q), (q.get("tianqi_affixes", []) as Array).map(func(z): return z.key)] if q is Dictionary else null))
	return [s, a, swapped]


func _slot_ok(it: Dictionary) -> bool:
	return XTianqiAffixRoll.slot_key(it) in ["weapon", "offhand", "necklace", "ring"]


func _shot(gear: Dictionary, mode: String, main: int, foe_n: int, sd: int) -> Array:
	var p := _prep([aid], gear, mode, main)
	var a: XActor = p[1]
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(foe_n), p[0], XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var foes: Array = lg.alive(lg.enemies).slice(0, foe_n)
	for e in lg.enemies:
		if foes.any(func(x): return is_same(x, e)):
			_pin(e)
		else:
			e.hp = 0.0
			e.add_state(1)
	var total := 0.0
	var top := 0.0
	by_root = {}
	a.tp = 0.0
	for _r in turns:
		for e in foes:
			K._pin_def(e)
			e.hp = e.mhp
		a.hp = a.mhp
		a.tp = minf(a.max_tp(), a.tp + 25.0)  # 木桩不还手，攒不出 TP：每回合给 25，约合 6 回合一次大招、一次爆发（方案 4.2 的标准循环）
		a.mp = a.mmp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			var cmd: Array = lg.decide(u)
			if u is XActor and mode.begins_with("solo"):
				var sk := XDB.rec("Skills", main)
				cmd = [sk if lg.can_use(a, sk) else a.attack_skill(), foes[0]]
			var before := 0.0
			for e in foes:
				before += float(e.hp)
			if u is XActor and OS.get_cmdline_user_args().has("--trace"):
				print("TRACE %s r%d %s mp=%d/%d tp=%d usable=%s" % [mode, _r, str(cmd[0].get("id", "")) if cmd[0] is Dictionary else "-", a.mp, a.mmp, a.tp, a.skills().map(func(k): return "%d%s" % [k.id, "+" if lg.can_use(a, k) else "-"])])
			lg.act(u, cmd[0], cmd[1])
			if u is XActor:
				var after := 0.0
				for e in foes:
					after += float(e.hp)
				var d := maxf(0.0, before - after)
				total += d
				if OS.get_cmdline_user_args().has("--trace"):
					print("TRACE_HIT %s r%d %d tp=%d states=%s foe=%s" % [mode, _r, roundi(d), a.tp, a.state_ids, foes[0].state_ids])
				top = maxf(top, d)
				if cmd[0] is Dictionary and not a.is_attack(cmd[0]):
					var r := XTianqiSkillLevel.root(a, int(cmd[0].id))
					by_root[r] = float(by_root.get(r, 0.0)) + d
		if lg.is_over():
			print("T884_WARN over ", aid, mode)
			break
		lg.end_turn()
	lg.end_battle(0)
	return [roundi(total / turns), roundi(top), int(p[2])]


## 治疗、护盾：队友每回合开始时生命定在 part 成，本人放那一招；返回 [队友和自己多的生命, 多的护盾, 花的魔法]，每回合平均、按生命上限的百分比
func _heal(gear: Dictionary, mode: String, root: int, id: int, part: float) -> Array:
	var sd := 8740 + sd0 * 101
	var p := _prep([aid, MATE], gear, mode, root)
	p[0].battle_slots[0] = aid
	p[0].battle_slots[1] = MATE  # 队友也要上位，全体治疗才打得到
	var a: XActor = p[1]
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), p[0], XBattleRandom.create(XRandomStream.hex64(sd)))
	var mate: XActor = lg.actors.filter(func(x): return int(x.actor_id) == MATE)[0]
	var sk := XDB.rec("Skills", id)
	var out := [0.0, 0.0, 0.0]
	for _r in turns:
		lg.start_turn()
		lg.take_turn_start_logs()
		if OS.get_cmdline_user_args().has("--trace") and _r == 0:
			print("TRACE_TG ", mode, " ", lg.actors.map(func(x): return [x.actor_id, x.state_ids, x.is_dead()]), " guided ", lg._guided_targets(a, sk, mate, false).map(func(x): return x.actor_id), " seg ", XTianqiWeakAffix.segment_target(lg, a, sk, mate) != null)
		a.cooldowns.clear()
		a.warmups.clear()
		a.mp = a.mmp
		a.tp = 100.0
		a.hp = a.mhp
		mate.hp = floorf(mate.mhp * part)
		mate.shield = 0.0
		if mode != "none" and not lg.can_use(a, sk):
			print("T884_WARN cannot ", id)
			break
		var hp: float = mate.hp
		if mode != "none":
			lg.act(a, sk, mate)
		out[2] += float(a.mmp - a.mp) / a.mmp * 100.0
		out[1] += mate.shield / mate.mhp * 100.0
		lg.turn_end_battler(mate, [])  # 每回合回血的招在各人自己的回合末才回
		out[0] += (mate.hp - hp) / mate.mhp * 100.0
		lg.end_turn()
		if OS.get_cmdline_user_args().has("--trace"):
			print("TRACE_HEAL ", mode, " ", id, " ", part, " ", mate.state_ids, " hp ", hp, " -> ", mate.hp, " / ", mate.mhp)
	lg.end_battle(0)
	return out.map(func(x): return snappedf(x / turns, 0.01))


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1
	var t0 := Time.get_ticks_msec()
	var team := [aid, MATE] if support else [aid]
	var gear: Dictionary = CT.floor_gears(team, [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
	for id in team:
		for r in gear[id]:
			r.slot = int(r.slot)
	print("T884_GEAR ", Time.get_ticks_msec() - t0)
	var row := {"id": aid, "seed": sd0}
	var a: XActor = _prep(team, gear, "off", 0)[1]
	if support:
		row.heal = {}
		for sk in a.skills():
			var type := XTianqiSkillLevel.type_of(a, int(sk.id))
			if not type in ["治疗", "功能"] or not int(sk.scope) in [7, 8, 11] or (type == "功能" and not XTianqiSkills.spec(int(sk.id)).has("shield") and not int(sk.id) in [10326, 10336]):
				continue
			var root := XTianqiSkillLevel.root(a, int(sk.id))
			for part in [0.3, 0.97]:
				for mode in ["none", "off", "on", "h13"]:
					row.heal["%d_%d_%s" % [int(sk.id), int(part * 100.0), mode]] = _heal(gear, mode, root, int(sk.id), part)
	else:
		_shot(gear, "off", 0, 1, 8740)  # 主招按固定种子定，每个种子都量同一招
		var main := 0
		for r in by_root:
			if main == 0 or by_root[r] > by_root[main]:
				main = r
		var solo := 0
		for sk in a.skills():
			if solo == 0 and XTianqiSkillLevel.type_of(a, int(sk.id)) in REGULAR and XTianqiSkillLevel.root(a, int(sk.id)) == int(sk.id):
				solo = int(sk.id)
		row.merge({"main": main, "solo": solo, "dpt": {}, "top": {}, "share": snappedf(float(by_root.get(main, 0.0)) / maxf(1.0, by_root.values().reduce(func(x, y): return x + y, 0.0)), 0.001)})
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--modes="):  # 查台子自己的波动：照给的顺序各跑一遍（可重复），打一个木桩
				for mode in arg.trim_prefix("--modes=").split(","):
					print("T884_MODE ", mode, " ", _shot(gear, mode, main, 1, 8740 + sd0 * 101))
				get_tree().quit()
				return
		for n in [1, 3]:
			for mode in ["off", "on", "m13", "m13n", "swap"] + (["solo", "solo13"] if solo > 0 else []):
				var o := _shot(gear, mode, solo if mode.begins_with("solo") else main, n, 8740 + sd0 * 101)
				row.dpt["%s_%d" % [mode, n]] = o[0]
				row.top["%s_%d" % [mode, n]] = o[1]
				if mode == "swap":
					row.swapped = o[2]
	_switches("off")
	XTianqiSkillPeak.EFFECTS = true
	row.ms = Time.get_ticks_msec() - t0
	print("T884|", JSON.stringify(row))
	if out_path != "":
		FileAccess.open(out_path, FileAccess.WRITE).store_string(JSON.stringify(row))
	get_tree().quit()

