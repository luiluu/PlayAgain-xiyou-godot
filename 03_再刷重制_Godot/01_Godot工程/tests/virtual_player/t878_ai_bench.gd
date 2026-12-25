extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T878：自动出手选招扫描与对照。C 炼狱模板第一队，把同定位的一个位置换成 --actor=，打守层者；同一种子把几套选招权重各打一遍。
## 记：胜负、回合、本人与全队出伤、倒下次数、守层者剩余血、逐次选招（招号、类别、TP、有没有大招能放、所选与最强大招的估伤比）。
## 只出编号和数字（可走 云端量数.py）。本机：
##   godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/t878_ai_bench.tscn -- \
##     --actor=99006 --seeds=1,2 --ai=off,base --floors=32 --templates=C --out=<json>
##   --actor=99001～99009＝小明九派；0＝原队不换人
##   --ai：off＝关开关；其余写 每人/单人/上限/打折/占上限/占现有[/伤害招带的减益，不写＝4200]，如 1800/5000/6500/0.5/0.05/0.08/2500；base＝代码里的现值；solo＝只有换上的那位用新打分、rest＝只有队友用
const Sect := preload("res://tests/virtual_player/t848_sect_probe.gd")

var actor_arg := 0
var variants: Array = ["off", "base"]
var who := 0
var sect := 0
var dump := false


class Rec extends "res://tests/virtual_player/vp_battle_logic.gd":
	var watch := 0
	var picks: Array = []
	var dealt := {}
	var seen := {}  # {招号: [能放次数, 选中次数, 最好时的分÷当时第一名, 那次的估伤÷当时最强估伤]}：查「能放却从不被选」
	var reach: Array = []  # 每次出手时最强一击对敌人总血的千分比
	var dump := false
	var mode := ""  # solo＝只有 watch 用新打分；rest＝只有别人用；空＝不管

	static func category(rec: Dictionary) -> String:
		var t := int(rec.get("damage", {}).get("type", 0))
		if XBattleEval.for_opponent(rec):
			return "hit" if t in [1, 2, 5, 6] or XSmartAI.TQ_ENTRY_SKILLS.has(int(rec.get("id", 0))) else "debuff"
		if XBattleEval.is_item(rec):
			return "item"
		if t in [3, 4] or XBattleEval.for_dead_friend(rec) or rec.get("effects", []).any(func(e): return int(e.code) in [11, 12] or (int(e.code) == 22 and XBattleEval.harmful_state(int(e.dataId)))):
			return "heal"
		return "buff" if XBattleEval.for_friend(rec) else "other"

	func auto_battle_action(a: XActor) -> Array:
		if mode != "":
			XBattleEval.TQ_BIG_FIRST = (int(a.actor_id) == watch) == (mode == "solo")
		var r: Array = super(a)
		if watch > 0 and int(a.actor_id) != watch:
			return r
		if r.is_empty() or not r[0] is Dictionary:
			return r
		var ai := XSmartAI.new(self, a)
		var big := {}
		var big_dmg := 0.0
		var foes := alive(enemies)
		for s in ai.skill_list():
			if XBattleEval.for_opponent(s) and int(s.get("damage", {}).get("type", 0)) in [1, 5] and float(skill_cost(a, s).tp) >= 50.0 and ai.legal(s, false):
				var d := _est(ai, a, s, foes)
				if d > big_dmg:
					big = s
					big_dmg = d
		var got: Dictionary = r[0]
		_tally(a, got, foes)
		var own := _est(ai, a, got, foes) if category(got) == "hit" and not XBattleEval.is_item(got) else 0.0
		picks.append([int(a.actor_id), turn, int(got.get("id", 0)), category(got), roundi(a.tp), int(big.get("id", 0)),
			snappedf(own / big_dmg, 0.01) if big_dmg > 0.0 else -1.0, roundi(100.0 * a.hp / maxf(1.0, a.mhp))])
		return r

	## 把这一刻能放的每一招都打一遍分（只读）。got 是真选中的
	func _tally(a: XActor, got: Dictionary, foes: Array) -> void:
		XActor.read_begin()
		var ai := XSmartAI.new(self, a)
		ai._choose(false, false, true)
		reach.append(snappedf(1000.0 * XBattleEval.hit_share(float(ai.context.damageScale), foes), 0.001))
		var rows := []
		for s in ai.skill_list() + [a.attack_skill()]:
			if rows.any(func(x): return x[0] == int(s.id)):
				continue
			if not ai.legal(s, false):
				if dump and int(s.get("damage", {}).get("type", 0)) > 0:
					print("T878_DUMP|%d|%d|%s|illegal|can_use=%s" % [turn, int(s.id), s.name, ai.can_use(s)])
				continue
			var v := ai.valued(s, false)
			rows.append([int(s.id), float(ai.score_candidate(v, false, ai.context, ai.directed(s, false)).score), _est(ai, a, v, foes) if category(v) == "hit" else 0.0])
			if dump:
				var f: XBattler = foes[0]
				var pt := ai._parts(a, f, v)
				print("T878_ELEM|%d|%d|%s|行动元素 %s|%s|静态倍率 %.2f|正式链 %.0f|React归零 %s|敌 %d 牌组 %s" % [turn, int(s.id), s.name, XDamage.action_elements(v, a), ai.eval_core().element_kind(f, v), f.element_rate(int(v.get("damage", {}).get("elementId", 0))),
					0.0 if pt.is_empty() else ai.eval_core().expected_damage(a, f, v, float(pt.raw), float(pt.repeats)), ai.react_zero(a, f, v), int(f.enemy_id), XTianqiElements.enemy_profile(f, self)])
				if category(v) in ["heal", "buff"]:
					print("T878_BUFF|%d|%d|%s|效果 %s|%s" % [turn, int(s.id), s.name, v.get("effects", []).map(func(e): return [int(e.code), int(e.dataId), e.value1]),
						ai.context.friends.map(func(t): return [int(t.actor_id), roundi(100.0 * t.hp / t.mhp), roundi(ai.benefit(t, v, ai.context)), v.get("effects", []).map(func(e): return t.is_state_affected(int(e.dataId)) if int(e.code) == 21 else null)])])
				print("T878_DUMP|%d|%d|%s|%.0f|est %.0f|hits %.1f|cm %.3f|foes %d" % [turn, int(s.id), s.name, rows[-1][1], rows[-1][2], ai.tq_hits(a, s), ai.cost_multiplier(s, false), foes.size()])
		XActor.read_end()
		var top := 0.0
		var hit := 0.0
		for x in rows:
			top = maxf(top, x[1])
			hit = maxf(hit, x[2])
		for x in rows:
			var k := str(x[0])
			var o: Array = seen.get(k, [0, 0, 0.0, 0.0])
			var rate := snappedf(x[1] / top, 0.01) if top > 0.0 else 0.0
			seen[k] = [o[0] + 1, o[1] + (1 if x[0] == int(got.get("id", 0)) else 0), maxf(o[2], rate), snappedf(x[2] / hit, 0.01) if hit > 0.0 and rate > o[2] else o[3]]

	func _est(ai: XSmartAI, a: XActor, s: Dictionary, foes: Array) -> float:
		var out := 0.0
		for t in foes:
			var d := ai.expected_damage(a, t, s)
			if XBattleEval.for_all(s):
				out += d
			elif XBattleEval.for_random(s):
				out += d * XBattleEval.num_targets(s) / foes.size()
			else:
				out = maxf(out, d)
		return out

	func act(u: XBattler, skill, target) -> Array:
		var logs := super.act(u, skill, target)
		if u is XActor:
			for l in logs:
				if l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), u) and l.get("target") is XEnemy:
					if dump:
						print("T878_HIT|%d|%d|%s|%.0f|暴 %s|我方状态 %s|攻魔 %.0f/%.0f 暴伤 %.2f TP %.0f 血 %.2f|敌状态 %s" % [turn, int(u.actor_id), str(skill.get("name", "")) if skill is Dictionary else str(skill), float(l.get("hp", 0.0)), l.get("critical", l.get("crit", null)), u.state_ids, u.atk, u.mat, 0.0, u.tp, u.hp / maxf(1.0, u.mhp), l.target.state_ids])
					dealt[int(u.actor_id)] = float(dealt.get(int(u.actor_id), 0.0)) + maxf(0.0, float(l.get("hp", 0.0)))
		return logs


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	if int(a.actor_id) == 99 and sect > 0:
		Sect.learn_sect(a, sect)
		K._own_fabao(99)
		K._own[99] = 4990 + sect
		return super._equip_actor(s, a, tpl, diff, role, f, lv, rng, qstream, Sect.WEAPON[sect])
	return super._equip_actor(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)


func _set_ai(v: String) -> void:
	XBattleEval.TQ_BIG_FIRST = v != "off"
	XBattleEval.TQ_DEBUFF_READY = 1.0 if v == "t878" else 0.5  # T902：t878＝改这条之前
	if v in ["off", "base", "t878", "solo", "rest"]:
		return
	var p := Array(v.split("/")).map(func(x): return float(x))
	XBattleEval.TQ_BUFF_TEAM = p[0]
	XBattleEval.TQ_BUFF_SOLO = p[1]
	XBattleEval.TQ_BUFF_CAP = p[2]
	XBattleEval.TQ_BUFF_READY = p[3]
	XBattleEval.TQ_TP_RATE = [p[4], p[5]]
	XBattleEval.TQ_DEBUFF_HIT = p[6] if p.size() > 6 else 4200.0
	XBattleEval.TQ_WEAK_BUFF = p[7] if p.size() > 7 else 1.0  # 纯辅助倍数，不写＝不抬
	XBattleEval.TQ_WEAK_HIT = p[8] if p.size() > 8 else 0.002


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--actor="):
			actor_arg = int(arg.trim_prefix("--actor="))
		elif arg == "--dump":
			dump = true
		elif arg.begins_with("--ai="):
			variants = Array(arg.trim_prefix("--ai=").split(","))
	XGojo.unlock_override = 1  # 模板队带五条悟；不写死的话，换个用户目录（云端、空 HOME）就换成另一队，和 T848 的守层者实战对不上
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t878_crown_%d.json" % OS.get_process_id())  # 魔冠账本定向到临时文件
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	sect = actor_arg - 99000 if actor_arg > 99000 else 0
	who = 99 if sect > 0 else actor_arg
	var rows := []
	for tpl in template_keys if template_keys.size() < 4 else ["C"]:
		var t: Dictionary = _pick_template_teams(tpl)[0].duplicate(true)
		if who > 0:
			var role := "输出" if who == 99 else TB.role_of(who)
			var at: int = t.field.find(who)
			if at < 0:
				at = 2 if role == "坦克" else 3 if role == "辅助" else 1
				if int(t.helper) == who:
					t.helper = t.field[at]
				t.field[at] = who
				t.roles[at] = role if role in ["坦克", "辅助"] else "输出"
		for f in floors:
			for sd in seeds:
				for v in variants:
					_set_ai(v)
					clear_pick_cache()
					_reset_crown_file(tmp_crown)
					var built := _build_state(tpl, template_diff(tpl), t, int(f), floor_level_cap(int(f)), "war", int(sd))
					for a in built.state.battle_members():
						a.recover_all()
					var lg := Rec.new()
					lg.watch = who
					lg.dump = dump
					lg.mode = v if v in ["solo", "rest"] else ""
					var ms := Time.get_ticks_msec()
					var r := _fight_d271_floor(built.state, int(f), "war", int(sd), lg)
					var all := 0.0
					for k in lg.dealt:
						all += float(lg.dealt[k])
					rows.append({"actor": actor_arg, "field": t.field, "tpl": tpl, "floor": int(f), "seed": int(sd), "ai": v, "won": r.won, "turns": r.turns, "falls": r.falls_total,
						"left": r.get("enemy_hp_left_pct", 1.0), "by": lg.dealt, "own": roundi(float(lg.dealt.get(who, 0.0))), "team": roundi(all), "picks": lg.picks, "seen": lg.seen if who > 0 else {}, "reach": lg.reach, "ms": Time.get_ticks_msec() - ms})
					print("T878 ", JSON.stringify(rows[-1]) if out_path == "" else "%d %s %d" % [actor_arg, v, int(sd)])
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fa := FileAccess.open(out_path, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"rows": rows}))
		fa.close()
	get_tree().quit.call_deferred(0)
