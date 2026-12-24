extends Node
## T862 西游档零改动对照：同种子在西游档逐招出手、跑玛莎、艾坤的公共事件，每条战斗日志落一行文本。
## 在本分支和基准（main）各跑一遍，两份输出应逐字相同。用法：… t862_xiyou_dump.tscn -- --out=<txt>

const TEAMS := [[85, 21, 79, 56], [148, 149, 88, 45], [1, 3, 7, 8], [73, 82, 108, 142]]
const COMMON := [4564, 4575, 4586, 4597, 4608, 4619, 4630, 4641, 4652, 5560, 5565, 8101, 8102, 4958, 2571, 2747]
const LEARN := {85: [7302, 7303, 7312, 7313], 21: [229, 4507, 4893], 79: [2835, 6213, 4374, 4376, 4378, 4379, 4383, 4385, 4386, 4387, 4388], 56: [5487, 5492, 5493, 5494],
	148: [10532, 10529, 10533, 10534, 10535, 10536, 10537], 149: [9954, 9956, 9959, 10604, 10607, 10609, 10610, 10612], 88: [5888, 5892, 5909, 5914, 5920, 5923, 5925], 45: [5546],
	1: [6214, 160], 3: [4408, 103], 7: [6215, 107], 8: [3920], 73: [6154, 6142], 82: [5546], 108: [5684], 142: [2747]}
const CES := [945, 819]
var lines: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _num(v) -> String:
	return "%.3f" % float(v)


func _dump(tag: String, lg: XBattleLogic, logs: Array) -> void:
	for x in logs:
		if x is Dictionary and str(x.get("type", "")) in ["hit", "action", "message", "battle_text"]:
			var t = x.get("target")
			lines.append("%s %s s%d hp%s mp%s 暴%s 失%s +%s -%s → %s" % [tag, x.type, int(x.get("skill", {}).get("id", 0)) if x.get("skill") is Dictionary else 0, str(x.get("hp")), str(x.get("mp")),
				str(x.get("critical")), str(x.get("missed")), str(x.get("added")), str(x.get("removed")), _num(t.hp) if t is XBattler else str(x.get("text", ""))])
	for b in lg.actors + lg.enemies:
		lines.append("%s · hp%s mp%s tp%s 态%s 攻%s" % [tag, _num(b.hp), _num(b.mp), _num(b.tp), str(b.state_ids), _num(b.atk)])


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t862_xy_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	for team in TEAMS:
		for sd in [1, 2, 3]:
			seed(862000 + sd)
			var s := XState.new_game(3, int(team[0]), [])
			XState._become_current(s)
			s.actor_max_level = 80
			for id in team:
				if not s.party.has(id):
					s.add_actor(id)
			for i in 4:
				s.set_battle_slot(i, int(team[i]))
			for id in team:
				var a := s.actor(id)
				a.change_level_mv(80)
				for sid in LEARN[id] + COMMON:
					a.learn_skill(sid)
				a.refresh_passive()
				a.recover_all()
			var lg := XBattleLogic.new()
			lg.setup(2, s, XBattleRandom.create(XRandomStream.hex64(862000 + sd)))
			for e in lg.enemies:
				e.add_param(0, 1.0e12)
				e.hp = 5.0e11
			lines.append("== 队%s 种子%d 天启%s 技能表%s" % [str(team), sd, str(XTianqi.active(s)), str(team.map(func(id): return lg.battle_skills(s.actor(id)).map(func(k): return int(k.id))))])
			for id in team:
				var a := s.actor(id)
				for sid in LEARN[id]:
					var sk := XDB.rec("Skills", sid)
					if int(sk.scope) == 0:
						continue
					lg.turn += 1
					a.recover_all()
					a.tp = 100.0
					_dump("招%d" % sid, lg, lg.act(a, sk, lg.enemies[0] if XSmartAI.for_opponent(sk) else a))
			for cid in CES:
				for n in 6:
					var r := XBattleEventRunner.new(lg, XBattleCommonEvent.command_list(cid, XDB.rec("CommonEvents", cid)), null)
					for i in 60:
						var st: Dictionary = r.advance()
						_dump("CE%d" % cid, lg, r.take_logs())
						if str(st.get("kind", "done")) == "done":
							break
						if r.is_waiting():
							r.resume()
			lines.append("末 %s 变量%s" % [str(team.map(func(id): return s.actor(id).skill_ids)), str([1163, 1204, 1205, 1206, 1209, 1211, 1215].map(func(v): return s.variable(v)))])
			lg.end_battle()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			var f := FileAccess.open(arg.substr(6), FileAccess.WRITE)
			f.store_string("\n".join(lines))
			f.close()
	print("T862_XIYOU_DUMP lines=", lines.size())
	get_tree().quit.call_deferred(0)
