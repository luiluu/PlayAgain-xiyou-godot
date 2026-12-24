extends Node
## T912 西游档同种子整场对照：改动涉及的角色各带两名队友，自动战斗打满 8 回合，逐回合记每个单位的生命、魔法、TP、状态和八项属性，最后出哈希。
## 换回改前的 modes/ 再跑一遍，两份输出逐字相同才算西游档没动。用法：t912_xiyou_ab.tscn -- --out=<json>

const TEAMS := [[108, 85, 13], [56, 97, 1], [120, 124, 47], [89, 83, 90]]
const TROOP := 467  # 31 层守层者


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t912_ab_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var rows := []
	for team: Array in TEAMS:
		for sd in 3:
			XState.SEED_PIN.pin(912 + sd)
			seed(912 + sd)
			var s := XState.new_game(0, team[0], [1])
			XState.current = s
			for id in team:
				if not s.party.has(id):
					s.add_actor(id)
			for id in team:
				var a := s.actor(id)
				a.change_level(90)
				for r in XAdvance.rows().filter(func(x): return int(x.actor) == id):
					for k in r.learn:
						if not a.skill_ids.has(int(k)):
							a.learn_skill(int(k))
				for k in [6507, 6620]:
					if id == team[0]:
						a.learn_skill(k)
				a.refresh_passive()
				a.recover_all()
			var lg := XBattleLogic.new()
			lg.setup(TROOP, s, XBattleRandom.create("%016d" % (912 + sd)))
			var log := []
			for t in 8:
				if lg.is_over():
					break
				for u in lg.actors + lg.enemies:  # 每回合开头回满，免得一两回合就打完
					if u.hp > 0:
						u.hp = u.mhp
				var cmd := {}
				for a in lg.actors:
					if a.hp > 0:
						cmd[a] = lg.auto_battle_action(a)
				lg.run_turn(cmd)
				log.append((lg.actors + lg.enemies).map(func(u): return [u.hp, u.mp, u.tp, u.state_ids.duplicate(), range(8).map(func(i): return u.param(i))]))
			rows.append({"team": team, "seed": sd, "turns": log.size(), "hash": JSON.stringify(log).md5_text(), "last": log.back()})
			print("T912_AB %s %d %d %s" % [team, sd, log.size(), rows.back().hash])
	# 手放一遍改过的招：智能选招不一定会放
	for row in [[108, [5689, 5691, 5694, 5698]], [56, [2094]], [97, [7059]], [120, [5624]], [124, [6271, 6272, 6275, 6276, 6277]], [89, [5928, 5935]], [83, [5998]], [90, [7451]], [1, [6507, 6620]]]:
		for k in row[1]:
			XState.SEED_PIN.pin(k)
			seed(k)
			var s := XState.new_game(0, row[0], [1])
			XState.current = s
			var a := s.actor(row[0])
			a.change_level(90)
			for x in row[1] + [5495, 7053, 5934, 5938, 5685, 5687, 5996, 7452]:
				if not a.skill_ids.has(x) and (x in row[1] or int(row[0]) in [56, 97, 89, 108, 83, 90]):
					a.learn_skill(x)
			a.refresh_passive()
			a.recover_all()
			var lg := XBattleLogic.new()
			lg.setup(91, s, XBattleRandom.create("%016d" % k))
			lg.start_turn()
			var rec := XDB.rec("Skills", k)
			lg.act(a, rec, lg.enemies[0] if int(rec.scope) in [1, 2] else a)
			for i in 4:
				lg.troop_events()
			var snap := (lg.actors + lg.enemies).map(func(u): return [u.hp, u.mp, u.tp, u.state_ids.duplicate(), range(8).map(func(i): return u.param(i))])
			rows.append({"actor": row[0], "skill": k, "hash": JSON.stringify(snap).md5_text(), "last": snap, "note": str(rec.note).md5_text()})
			print("T912_AB cast %d %d %s" % [row[0], k, rows.back().hash])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	get_tree().quit(0)
