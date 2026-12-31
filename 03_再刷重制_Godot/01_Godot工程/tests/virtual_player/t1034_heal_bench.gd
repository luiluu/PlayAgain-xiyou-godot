extends "res://tests/virtual_player/t867_boss_bench.gd"
## T1034：代表辅助 6 人，28 层炼狱，固定治疗值接上前后（FLAT_HEAL 关／开）整场治疗、溢出、胜场。只量数，不是专项。
## 队伍：T867 的炼狱 3（163、122 输出，131 坦克，助力 106），辅助位换成被量的人；辅助那一身按治疗值换装（--wear=heal）或照台子自己挑（--wear=auto）。
##   --actors=… --seeds=1-10 --wear=heal|auto --flat=0|1 --out=<jsonl>

## 各栏治疗值最高、28 层（70 级）穿得上的
const HEAL_SET := [["weapon", 1675], ["armor", 4076], ["armor", 2554], ["armor", 2625], ["armor", 1542], ["armor", 1575], ["armor", 2594], ["armor", 1196], ["armor", 4116]]


class HealBench extends Bench:
	var raw := {}   # 角色号 → 主动治疗招的结算量（含溢出）
	var got := {}   # 实际回上来的
	var hits := {}

	func execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool, item := {}) -> float:
		if not (u is XActor and t is XActor and value < 0.0 and int(item.get("damage", {}).get("type", 0)) == 3):
			return super(u, t, value, drain, item)
		var before := maxf(0.0, float(t.hp))
		var res := super(u, t, value, drain, item)
		_note(u, t, -value, before)
		return res

	## 按生命比例回血的主动治疗招（效果 11）
	func _apply_effect(u: XBattler, t: XBattler, eff: Dictionary, r: Dictionary) -> void:
		var before := maxf(0.0, float(t.hp))
		super(u, t, eff, r)
		if int(eff.code) == 11 and float(eff.value1) > 0.0 and u is XActor and t is XActor and not r.skill.has("itypeId") and float(r.get("hp", 0.0)) < 0.0:
			_note(u, t, -float(r.hp), before)

	func _note(u: XBattler, t: XBattler, value: float, before: float) -> void:
		var id := int((u as XActor).actor_id)
		raw[id] = float(raw.get(id, 0.0)) + value
		got[id] = float(got.get(id, 0.0)) + maxf(0.0, float(t.hp) - before)
		hits[id] = int(hits.get(id, 0)) + 1


var wear := "auto"


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	var out := super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)
	if wear == "heal" and actors_arg.has(int(a.actor_id)):
		for x in HEAL_SET:
			var it := XGear.template(x[0], x[1])
			var slot: int = a.equip_slots().find(int(it.etypeId))
			if slot >= 0 and a.can_equip(it):
				a.equips[slot] = it
		a.param_mark_dirty()
		a.refresh_passive()
	return out


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1034_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t1034_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wear="):
			wear = a.substr(7)
		elif a.begins_with("--flat="):
			XTianqiCombat.FLAT_HEAL = a.substr(7) == "1"
	_load_done()
	for id in actors_arg:
		for sd in seeds:
			var key := "%s|%d|%d|%d" % [wear, int(XTianqiCombat.FLAT_HEAL), id, sd]
			if done.has(key):
				continue
			var t0 := Time.get_ticks_msec()
			_reset_crown_file(crown)
			var ln: String = lines[(int(sd) - 1) % 4]
			var bs := 20261223 + 28000 + int(sd)
			var tinfo := {"field": [163, 122, 131, id], "roles": ["输出", "输出", "坦克", "辅助"], "helper": 106}
			var s: XState = _build_state("C", "lianyu", tinfo, 28, floor_level_cap(28), ln, bs).state
			var me: XActor = s.actor(int(id))
			var flat := XDamage._sum_yep(me, "elementAmplifyN", 10, XDamage._yep_objects(me))
			var L := HealBench.new()
			L.focus = int(id)
			var r := _fight_d271_floor(s, 28, ln, bs, L)
			var row := {"key": key, "actor": id, "name": me.data().name, "wear": wear, "flat_on": XTianqiCombat.FLAT_HEAL, "seed": sd, "n": flat, "won": r.won, "turns": r.turns, "deaths": r.deaths,
				"left": r.get("enemy_hp_left_pct", 0), "aborted": r.get("aborted", ""), "err": r.get("error", ""), "raw": roundi(float(L.raw.get(int(id), 0.0))), "got": roundi(float(L.got.get(int(id), 0.0))), "hits": int(L.hits.get(int(id), 0)),
				"team_raw": roundi(L.raw.values().reduce(func(x, y): return x + y, 0.0)), "team_got": roundi(L.got.values().reduce(func(x, y): return x + y, 0.0)),
				"mhp": roundi(me.mhp), "team_dmg": roundi(L.total()), "ms": Time.get_ticks_msec() - t0}
			if out_path != "":
				var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
				f.seek_end()
				f.store_line(JSON.stringify(row))
				f.close()
			print("T1034|", JSON.stringify(row))
	_cleanup_crown(crown, prev)
	print("T1034_BENCH_DONE")
	get_tree().quit.call_deferred(0)
