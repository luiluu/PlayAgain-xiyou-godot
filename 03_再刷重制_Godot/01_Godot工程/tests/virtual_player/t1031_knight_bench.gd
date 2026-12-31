extends "res://tests/virtual_player/t876_boss_bench.gd"
## T1031：骑士打人接上扣血前结算以后，36 层骑士战前后对比（九死档 B 模板、80 级、助力 71）。改前＝把 modes/xiyou 换回 48b239fb9 再跑一遍，同种子。
## 用法：… res://tests/virtual_player/t1031_knight_bench.tscn -- --line=war --teams=35-86-119-127,… [--seeds=1,2,3] --out=<json>


class LogicK extends BenchLogic:
	var taken := 0.0  # 骑士、援军、小怪行动里我方掉的血
	var hits := {"hit": 0, "counter": 0, "reflect": 0}
	var self_loss := 0.0  # 骑士在自己的行动里掉的血（反击、反射、反弹）

	var by := {}  # 角色号 → [照改前公式该挨, 现在扣血前的数]：同一下、同一刻比，不受随机数错位影响

	func horseman_strike(u: XBattler, t: XBattler, skill: Dictionary, value: float, critical: bool, cast := {}) -> Dictionary:
		if cast.is_empty() or not u is XEnemy or not t is XActor:
			return super(u, t, skill, value, critical, cast)
		var mag := bool(skill.get("magical", false))
		var part: float = float(XTianqiCombat.taken_parts(t, state).mult) * XTianqiBrand.taken_mult(t, u) * XTianqiWeakB1C.taken_mult(t) * XTianqiSuits.taken_mult(t) * XTianqiSkills.state_taken_mult(t) * XTianqiRelicFx.taken_mult(t, u, skill)
		var want := XTianqiHorsemen.hit_value(u.mat if mag else u.atk, t.mdf if mag else t.def, value * (1.5 if critical else 1.0), part, XTianqiResist.strike_rate(self, u, t, mag))
		var elem := int(skill.get("damage", {}).get("elementId", 0))
		if elem > 0:
			want = floorf(want * XTianqiHorsemen.strike_element_rate(t, elem, state))
		var rates := [snappedf(t.mdr if mag else t.pdr, 0.01), t.is_guard()]
		var r := super(u, t, skill, value, critical, cast)
		var row: Array = by.get_or_add(str(t.actor_id), [0.0, 0.0, {}])
		row[0] += want
		row[1] += float(r.state_value)
		row[2]["%.2f｜受伤率 %s 防御 %s" % [float(r.state_value) / maxf(1.0, want), rates[0], rates[1]]] = int(row[2].get("%.2f｜受伤率 %s 防御 %s" % [float(r.state_value) / maxf(1.0, want), rates[0], rates[1]], 0)) + 1
		return r

	func act(u: XBattler, skill, target) -> Array:
		if not u is XEnemy:
			return super(u, skill, target)
		var hp0 := actors.map(func(m): return float(m.hp))
		var own: float = u.hp
		var res := super(u, skill, target)
		for i in mini(hp0.size(), actors.size()):
			taken += maxf(0.0, hp0[i] - float(actors[i].hp))
		self_loss += maxf(0.0, own - float(u.hp))
		for r in res:
			if r is Dictionary and hits.has(r.get("type", "")):
				hits[r.type] += 1
		return res


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1031_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t1031_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 12
	var lines := ["war", "death", "famine", "plague"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--line="):
			lines = Array(a.substr(7).split(","))
	var rows := []
	for ln in lines:
		for team in bench_teams:
			for sd in bench_seeds:
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(tmp_crown)
				var s0 := 20261231 + 3600 + int(sd)
				var built := _build_state("B", "jiusi", {"field": team.duplicate(), "roles": team.map(func(x): return TB.role_of(x)), "helper": 71}, 36, 80, ln, s0)
				var logic := LogicK.new()
				var r := _fight_d271_floor(built.state, 36, ln, s0, logic)
				var turns := maxi(1, int(r.turns))
				rows.append({"line": ln, "team": team, "seed": sd, "won": bool(r.won), "turns": turns, "taken": roundi(logic.taken), "per_turn": roundi(logic.taken / turns), "knight_self": roundi(logic.self_loss),
					"dmg": roundi(logic.team_dmg), "falls": int(r.falls_total), "deaths": int(r.deaths), "hits": logic.hits, "by": logic.by, "ms": Time.get_ticks_msec() - t0})
				print("T1031 " + JSON.stringify(rows[-1]))
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	print("T1031_DONE")
	get_tree().quit.call_deferred(0)
