extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T848：小明九派各打一场守层者。阵容、养成、出手全用 T438 D271 脚手架（C 炼狱模板第一队），第 4 人换成小明，学好 --sect= 里的那一派；
## 记胜负、回合、倒下次数和小明每一招放了几次、最大一次行动打了多少，看实战有没有离谱。
##   godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/t848_boss_bench.tscn -- \
##     [--sect=0,1,…,9]（0＝原队不换人，当对照） [--floors=32] [--seeds=1] [--lv=45] [--troop=823|824]（解锁四阶打雷劫使、五六阶打神劫使：撑满 15／30 回合算赢）
const Sect := preload("res://tests/virtual_player/t848_sect_probe.gd")

var sects: Array = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
var sect := 1
var force_lv := 0


class Rec extends "res://tests/virtual_player/vp_battle_logic.gd":
	var casts := {}
	var dealt := {}
	var top := {}
	var line: Array = []  # 小明逐次行动：回合:招 出手前TP→后TP
	var first := {}  # 本门爆发、大招第一次放是第几回合
	static var force_troop := 0
	func setup(troop_id: int, state: XState, rng: XBattleRandom = null) -> void:
		super.setup(force_troop if force_troop > 0 else troop_id, state, rng)
	func act(u: XBattler, skill, target) -> Array:
		var tp0: float = u.tp
		var logs := super.act(u, skill, target)
		if u is XActor and int(u.actor_id) == 99:
			line.append("%d:%s %d→%d" % [turn, str(skill.get("name", "空")) if skill is Dictionary else "空", int(tp0), int(u.tp)])
		if not u is XActor or not skill is Dictionary:
			return logs
		var id := int(u.actor_id)
		var no := int(skill.get("id", 0))
		if id == 99 and ([8036, 8041, 8042, 8043, 8044, 8045, 8047, 8048, 8049].has(no) or no / 10 == 805):
			var w := "大招" if no / 10 == 805 else "爆发"
			if not first.has(w):
				first[w] = int(turn)
		var sum := 0.0
		for l in logs:
			if l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), u) and l.get("target") is XEnemy:
				sum += maxf(0.0, float(l.get("hp", 0.0)))
		var k := str(skill.get("name", "?"))
		if not casts.has(id):
			casts[id] = {}
			dealt[id] = 0.0
			top[id] = ["", 0.0]
		casts[id][k] = int(casts[id].get(k, 0)) + 1
		dealt[id] += sum
		if sum > float(top[id][1]):
			top[id] = [k, sum]
		return logs


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	if int(a.actor_id) == 99:
		Sect.learn_sect(a, sect)
		K._own_fabao(99)
		K._own[99] = 4990 + sect
		return super._equip_actor(s, a, tpl, diff, role, f, lv, rng, qstream, Sect.WEAPON[sect])
	return super._equip_actor(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sect="):
			sects = Array(arg.trim_prefix("--sect=").split(",")).map(func(x): return int(x))
		elif arg.begins_with("--troop="):
			Rec.force_troop = int(arg.trim_prefix("--troop="))
		elif arg.begins_with("--lv="):
			force_lv = int(arg.trim_prefix("--lv="))
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t848_crown_%d.json" % OS.get_process_id())  # 魔冠账本定向到临时文件
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	var base: Dictionary = _pick_template_teams("C")[0]
	var f := int(floors[0])
	var lv := force_lv if force_lv > 0 else floor_level_cap(f)
	for g in sects:
		sect = int(g)
		for sd in seeds:
			var t := base.duplicate(true)
			if sect > 0:
				t.field[3] = 99
				t.roles[3] = "输出"
			clear_pick_cache()
			_reset_crown_file(tmp_crown)
			var built := _build_state("C", "lianyu", t, f, lv, "war", int(sd))
			for a in built.state.battle_members():
				a.recover_all()
			var lg := Rec.new()
			var r := _fight_d271_floor(built.state, f, "war", int(sd), lg)
			var who := 99 if sect > 0 else int(t.field[3])
			var all := 0.0
			for k in lg.dealt:
				all += lg.dealt[k]
			print("T848_BOSS %s 种子%d 队 %s：%s %d 回合，倒下 %d 次；%d 占全队出伤 %.0f%%，最大一次 %s %.0f 万（等效），首次 %s，出招 %s，逐回合 %s" % [Sect.NAMES[sect] if sect > 0 else "原队", sd, t.field,
				"胜" if r.won else ("负" if r.get("lost", false) else "超时"), r.turns, r.falls_total, who, 100.0 * lg.dealt.get(who, 0.0) / maxf(1.0, all),
				lg.top.get(who, ["", 0])[0], float(lg.top.get(who, ["", 0])[1]) / 4000.0, lg.first, lg.casts.get(who, {}), " ".join(lg.line)])
	_cleanup_crown(tmp_crown, prev_crown)
	get_tree().quit.call_deferred(0)
