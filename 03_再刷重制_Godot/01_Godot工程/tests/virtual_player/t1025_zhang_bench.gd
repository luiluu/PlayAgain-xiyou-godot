extends "res://tests/virtual_player/t984_group_b_boss.gd"
## 【cc·T1025 收尾】张三丰「陆地神仙」（5870）：突破门槛够不够得着，学和不学的本人差、全队差。同种子配对，站位、配装、敌人同 B 组代表人台。
## --count=old 回到一次行动只记一次的旧数法（默认按真实伤害次数）；--atk 只打印各模板的物攻；--mode=on／off／both；--log 逐回合打印太极之力层数和首领双抗

var modes := [true, false]
var logging := false


class ZhangBench extends BossBench:
	var log_on := false
	var moved := 0       # 他自己选招出手的回合
	var def_cut := []    # 每次敌人双抗被太极破坏压掉的比例（只认 2003）

	func start_turn() -> void:
		super()
		_look("start")

	func act(u: XBattler, skill, target) -> Array:
		if u == focus_actor and skill is Dictionary and not skill.is_empty() and u.can_move():
			moved += 1
		var out := super(u, skill, target)
		if log_on and u == focus_actor:
			print("ZHANG_ACT|t%d|skill=%s|known=%s|reserved=%d|hits=%s|layer=%s" % [turn, skill.get("id", 0) if skill is Dictionary else 0, [5859, 5861, 5867, 5870].filter(func(i): return u.skill_ids.has(i)), XBattleCommonEvent.direct_reserved(self), state.variables.get(1205, 0), state.variables.get(1204, 0)])
		_look("act")
		return out

	var add0 := {}       # 每个敌人开场时双抗上的固定加减，往后的差算在太极破坏效果头上

	## 太极破坏效果实际压掉的双抗比例：旧写法看固定加减差多少，新写法看身上有没有 2003
	func _look(where: String) -> void:
		for e in enemies:
			if not e.is_alive():
				continue
			if not add0.has(e):
				add0[e] = float(e.added_params.get(3, 0.0))
			var now := float(e.added_params.get(3, 0.0))
			var cut := 0.0
			if now != add0[e]:   # 能力值有缓存，改字段再读不准，按「基础＋固定加减」折算
				cut = -(now - add0[e]) / maxf(1.0, e.plain_base(3) + add0[e])
			elif e.state_ids.has(2003):
				for t in XDB.rec("States", 2003).get("traits", []):
					if int(t.code) == 21 and int(t.dataId) == 3:
						cut = 1.0 - float(t.value)
			def_cut.append(cut)
			if log_on:
				print("ZHANG|t%d|%s|layer=%s|has=%s|cut=%.4f|def=%d|mdf=%d|move=%s" % [turn, where, state.variables.get(1204, 0), e.state_ids.has(2003), cut, e.param(3), e.param(5), focus_actor.can_move()])


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			modes = {"on": [true], "off": [false]}.get(a.substr(7), [true, false])
		if a.begins_with("--cap="):
			XTianqiOldSkills.ZHANG_CAP = int(a.substr(6))
		if a.begins_with("--hits="):
			XTianqiOldSkills.ZHANG_HITS = int(a.substr(7))
		if a == "--count=old":
			XTianqiOldSkills.ZHANG_COUNT = false
	logging = OS.get_cmdline_user_args().has("--log")
	super()


func _team(tpl: String, f: int, ln: String, sd: int, learned: bool) -> XState:
	var info := {"field": [86] + MATES, "roles": ROLES, "helper": HELPER}
	var s: XState = _build_state(tpl, "zhengdao" if tpl == "D" else "lianyu", info, f, floor_level_cap(f), ln, sd).state
	XState._become_current(s)
	var a := s.actor(86)
	if learned and not a.skill_ids.has(5870):
		a.learn_skill(5870)
	elif not learned:
		a.forget_skill(5870)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return s


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1025_zhang_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t1025_zhang_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	_reset_crown_file(crown)
	if OS.get_cmdline_user_args().has("--atk"):
		for f in floors:
			for tpl in ["C", "D"]:
				var a := _team(tpl, int(f), "war", 1, false).actor(86)
				print("ZHANG_ATK|bench|%s|%d|lv=%d|atk=%d|eq=%s" % [tpl, f, a.level, a.param(2), a.equips.filter(func(e): return e is Dictionary and not e.is_empty()).map(func(e): return e.get("name", ""))])
			for d in ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]:
				var b: XActor = preload("res://tests/virtual_player/ladder_build.gd").build(int(f), d, d, [86] + MATES, HELPER, 1017).state.actor(86)
				print("ZHANG_ATK|ladder|%s|%d|lv=%d|atk=%d" % [d, f, b.level, b.param(2)])
		_cleanup_crown(crown, prev)
		get_tree().quit.call_deferred(0)
		return
	var rows := []
	for f in floors:
		for sd in seeds:
			for on in modes:
				_reset_crown_file(crown)
				var ln: String = lines[(int(sd) - 1) % 4]
				var bs := 20261229 + int(f) * 1000 + int(sd)
				var s := _team("C", int(f), ln, bs, on)
				var L := ZhangBench.new()
				L.focus = 86
				L.focus_actor = s.actor(86)
				L.log_on = logging
				var r := _fight_d271_floor(s, int(f), ln, bs, L)
				L.mark()
				var t := maxi(1, int(r.turns))
				var cut := 0.0
				for c in L.def_cut:
					cut += float(c) / L.def_cut.size()
				rows.append({"f": int(f), "seed": int(sd), "on": on, "won": r.won, "turns": r.turns, "me": roundi(float(L.dmg.get(86, 0.0)) / t), "team": roundi(L.total() / t), "moved": L.moved, "casts": L.casts, "cut": snappedf(cut, 0.0001), "deaths": r.deaths, "err": str(r.get("error", ""))})
				print("ZHANG_ROW|", JSON.stringify(rows[-1]))
	_cleanup_crown(crown, prev)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify({"rows": rows}, " "))
	print("ZHANG_DONE %d" % rows.size())
	get_tree().quit.call_deferred(0)
