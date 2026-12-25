extends "res://tests/xiyou_tianqi_t878.gd"
## T902 选招探针：某人站在一／三个血极厚的敌人面前，把每招的估伤、打折倍数、分数列出来。开关 1.0（不打折）与 0.5 各一遍。
##   -s res://tests/test_main_loop.gd res://tests/virtual_player/t902_pick_probe.tscn -- --ids=105,123


func _run() -> void:
	var ids := [105, 123, 101, 127, 107, 131]
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--ids="):
			ids = Array(x.trim_prefix("--ids=").split(",")).map(func(v): return int(v))
	for id in ids:
		for n in [1, 3]:
			for tp in [100.0, 0.0]:
				var lg := _logic([id, 1, 100, 31])
				while lg.enemies.size() > n:
					lg.enemies.pop_back()
				while lg.enemies.size() < n:
					break
				var a := _who(lg, id)
				a.tp = tp
				for rate in [1.0, 0.5]:
					XBattleEval.TQ_DEBUFF_READY = rate
					var ai := XSmartAI.new(lg, a)
					var r: Dictionary = ai._choose(false, false, true)
					var rows := []
					for s in ai.skill_list():
						if ai.legal(s, false) and int(s.get("damage", {}).get("type", 0)) in [1, 5]:
							var v := ai.valued(s, false)
							var d := ai.directed(s, false)
							rows.append("%d%s tp%d 总%.0f 折%.1f 分%.0f" % [int(s.id), s.name, int(lg.skill_cost(a, s).tp), ai.total_damage(v, ai.context.foes, d), ai.debuff_rate_of(v, ai.context, d), ai.score_candidate(v, false, ai.context, d).score])
					print("PICK %d 敌%d TP%d 开关%.1f 选 %d %s｜辅%s｜%s" % [id, lg.enemies.size(), int(tp), rate, int(r.skill.id), r.skill.name, ai.eval_core().support_role(), "；".join(rows)])
				XBattleEval.TQ_DEBUFF_READY = 0.5
			for rate in [1.0, 0.5]:
				_play(id, n, rate)
	get_tree().quit.call_deferred(0)


## 真打 10 回合：开头能量 100，之后自然回；敌人只站着，每回合把我方补满血
func _play(id: int, n: int, rate: float) -> void:
	XBattleEval.TQ_DEBUFF_READY = rate
	var lg := _logic([id, 1, 100, 31])
	while lg.enemies.size() > n:
		lg.enemies.pop_back()
	var a := _who(lg, id)
	a.tp = 100.0
	var out := []
	for turn in 10:
		lg.start_turn()
		for b in lg.actors:
			b.hp = b.mhp
			b.mp = b.mmp
		var tp := int(a.tp)
		var r: Array = lg.auto_battle_action(a)
		if r.is_empty():
			break
		out.append("%d(%d)" % [int(r[0].id), tp])
		lg.act(a, r[0], r[1])
		lg.run_events(a)
		lg.end_turn()
	print("PLAY %d 敌%d 开关%.1f %s" % [id, lg.enemies.size(), rate, " ".join(out)])
	XBattleEval.TQ_DEBUFF_READY = 0.5
