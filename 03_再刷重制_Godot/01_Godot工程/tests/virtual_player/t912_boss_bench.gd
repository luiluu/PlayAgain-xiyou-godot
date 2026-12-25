extends "res://tests/virtual_player/t908_boss_bench.gd"
## T912：奈叶、爱莉改前改后同种子打守层者（台子同 T908：九死档 B 模板、75 级、28 层、队友 13／127／96、助力 71、最多 10 回合；主角按主招发武器，表照 T867，奈叶是法杖）。
## 改前＝在内存里把这几行换回 t912_old_rows.json（b781555f8 的数据）。
## --modes= 每个前面加 r2_ 就只进阶到第二次：
##   old 改前；stance 只改星煌／穹极／凤霞·解放，身经百战照旧；new 全改；star／phx 全改且只留一个姿态（看哪个强）；
##   clear 全改、第一回合开头先送一次穹极；noclear 全改、忘掉穹极
## 用法：t912_boss_bench.tscn -- --actors=108 --seeds=1,2 --modes=old,new --out=<json>

const OLD_ROWS := "res://tests/virtual_player/t912_old_rows.json"
var bench_modes: Array = ["old", "new"]
var bench_level := 75


class Logic912 extends Logic908:
	var first_cast := 0
	var debuffs := 0  # 主角每回合开头身上清得掉的减益数合计
	var _went := false

	func start_turn() -> void:
		super()
		for a in actors:
			if int(a.actor_id) != focus_aid:
				continue
			debuffs += a.state_ids.filter(func(id): return int(id) > 1 and (XSmartAI.harmful_state(id) or XTianqiRunewords.is_debuff_state(id)) and not str(XDB.rec("States", id).get("note", "")).to_lower().contains("<permanent>")).size()
			if first_cast > 0 and not _went:
				act(a, XDB.rec("Skills", first_cast), a)
		_went = true


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	if preferred_weapon == "" and int(a.actor_id) in bench_actors:
		preferred_weapon = str(preload("res://tests/virtual_player/t867_boss_bench.gd").WEAPONS.get(int(a.actor_id), ""))
	return super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)


func _use(mode: String) -> void:
	XTianqiSkills.reload_table()
	XTianqiSkills.data()
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD_ROWS))
	var m := mode.trim_prefix("r2_")
	if m != "old" and m != "stance":
		return
	for sec in ["skills", "states"]:
		var tab: Dictionary = XTianqiSkills._skills if sec == "skills" else XTianqiSkills._states
		for k in old[sec]:
			if m == "stance" and k != "5685":
				continue
			if old[sec][k] == null:
				tab.erase(int(k))
			else:
				tab[int(k)] = old[sec][k]


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modes="):
			bench_modes = Array(a.substr(8).split(","))
		elif a.begins_with("--level="):
			bench_level = int(a.substr(8))
	preload("res://tests/xiyou_test_env.gd").isolate("t912_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t912_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 10
	var rows := []
	for aid: int in bench_actors:
		for sd in bench_seeds:
			for mode: String in bench_modes:
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(tmp_crown)
				_use(mode)
				var s0 := 20261224 + bench_floor * 100 + int(sd)
				var built := _build_state("B", "jiusi", {"field": [aid] + MATES, "roles": ROLES, "helper": 71}, bench_floor, bench_level, "war", s0)
				var f: XActor = built.state.actor(aid)
				if mode.begins_with("r2"):
					for r3 in XAdvance.rows().filter(func(x): return int(x.actor) == aid and int(x.num) == 2):
						for id in r3.learn:
							f.forget_skill(int(id))
					built.state.actor_advance[aid] = 2
				for id in ([5689] if mode.ends_with("star") else [5694, 5698] if mode.ends_with("phx") else [5691] if mode.ends_with("noclear") else []):
					f.forget_skill(id)
				f.param_mark_dirty()
				f.refresh_passive()
				var logic := Logic912.new()
				logic.focus_aid = aid
				logic.mode = "t912"
				logic.first_cast = 5691 if mode.ends_with("clear") and not mode.ends_with("noclear") else 0
				var r := _fight_d271_floor(built.state, bench_floor, "war", s0, logic)
				var row := {"actor": aid, "seed": int(sd), "mode": mode, "won": bool(r.won), "turns": int(r.turns), "focus": roundi(logic.focus_dmg), "team": roundi(logic.team_dmg),
					"down": logic.downs.act + logic.downs.end, "cost": roundi(logic.cost), "floor": logic.floored, "debuffs": logic.debuffs, "casts": logic.casts, "stats": logic.stats, "ms": Time.get_ticks_msec() - t0}
				rows.append(row)
				print("T912_BOSS " + JSON.stringify(row))
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	get_tree().quit.call_deferred(0)
