extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T606 方案量数。独立 headless 入口，不进全量测试。

const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const Q := preload("res://modes/xiyou/core/tianqi_qiling.gd")
const DIFFS := {"X": "xunchang", "A": "jianxian", "B": "jiusi", "C": "lianyu", "D": "zhengdao"}
const STABLE := {
	"suiji": [95, 140, 185, 230], "suihen": [220, 310, 420, 520],
	"yishi": [25, 35, 45, 55], "canguang": [75, 110, 150, 195],
	"tunyan": [1, 1, 2, 2], "dangzai": [24, 33, 42, 50],
	"buzhu": [6, 9, 12, 16], "manying": [12, 17, 23, 30],
	"juyi": [4, 5, 6, 8], "wuding": [22, 30, 40, 50],
}
const ROUND_TWO := {
	"light": {"suiji": [95, 140, 155, 180], "suihen": [220, 310, 350, 410]},
	"firm": {"suiji": [95, 140, 145, 160], "suihen": [220, 310, 320, 365]},
}
const AUDIT_SEEDS := {"X": [3], "A": [7, 9, 19], "C": [1]}
const J0_BASES := [137, 48, 122, 127, 140, 141, 142, 144, 145, 4525, 4554, 4578, 7912]
const BOLD := {
	"suiji": [125, 185, 255, 330], "suihen": [280, 400, 540, 680],
	"yishi": [30, 40, 55, 65], "canguang": [95, 145, 200, 260],
	"tunyan": [1, 2, 2, 3], "dangzai": [28, 37, 46, 50],
	"buzhu": [7, 11, 14, 18], "manying": [15, 20, 27, 35],
	"juyi": [5, 6, 8, 10], "wuding": [25, 35, 45, 50],
}
const CASE_KEYS := ["suiji", "suihen", "yishi", "canguang", "tunyan", "dangzai",
	"buzhu", "manying", "juyi", "wuding"]
const MIXED := [
	["suiji", "suihen", "manying"], ["suiji", "yishi", "wuding"],
	["dangzai", "canguang", "juyi"], ["buzhu", "tunyan", "juyi"],
]
const HEAD := [
	["suiji", "suihen", "manying"], ["suiji", "suihen", "manying"],
	["dangzai", "tunyan", "juyi"], ["buzhu", "dangzai", "juyi"],
]
const RW_BENCH := preload("res://tests/virtual_player/t680_runeword_ablation.gd")

var suite := "pilot"
var shard := 0
var shards := 1
var gear_floor := 0
var keep_seals := true
var stock: Dictionary
var stock_path := ""
var failed := false
var alternate := false
var loadouts := {}


class Metrics extends VPLogic:
	var hits := {}
	var net := {}
	var max_hit := {}
	var blocked := 0.0
	var incoming := 0.0
	var blocks := 0
	var tp_gained := 0.0
	var tp_times := 0
	var swallowed := 0
	var drawn := {}
	var max_host_share := 0.0
	var natural_actions := 0
	var peak_strikes := {}
	var host_strikes := {}
	var direct_hits := []
	var capture_direct_hits := false
	var capture_opening_stats := false
	var opening_stats := []
	func qiling_strike(u: XBattler, t: XBattler, sk: Dictionary, raw: float, opts: Dictionary, el: Dictionary) -> Dictionary:
		var key := str(opts.key)
		var hp := t.hp
		var result := super(u, t, sk, raw, opts, el)
		var removed := maxf(0.0, hp - t.hp)
		net[key] = float(net.get(key, 0.0)) + removed
		hits[key] = int(hits.get(key, 0)) + 1
		var share := removed / maxf(1.0, t.mhp)
		if share > float(max_hit.get(key, 0.0)):
			peak_strikes[key] = {"host": u.display_name(), "target": t.display_name(), "turn": turn,
				"removed": removed, "target_mhp": t.mhp, "before_hp": hp,
				"raw": raw, "recorded": result.record_hp}
			if capture_direct_hits:
				peak_strikes[key].merge({"element": el.element, "rate": el.rate})
		max_hit[key] = maxf(float(max_hit.get(key, 0.0)), share)
		if removed > 0.0 and u is XActor:
			var by_key: Dictionary = host_strikes.get(u.actor_id, {})
			by_key[key] = float(by_key.get(key, 0.0)) + removed
			host_strikes[u.actor_id] = by_key
		return result

	func setup(troop: int, s: XState, r: XBattleRandom = null) -> void:
		super(troop, s, r)
		for a in actors:
			if capture_opening_stats:
				opening_stats.append({"name": a.display_name(), "mhp": a.mhp, "atk": a.atk, "mat": a.mat})
			var k := str(Q._unit(self, a).wuding)
			if k != "":
				drawn[k] = int(drawn.get(k, 0)) + 1


func _ready() -> void:
	template_keys = ["X", "A", "B", "C", "D"]
	floors = [20, 30, 35]
	seeds = range(1, 21)
	teams_n = 2
	max_turns = 35
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suite="):
			suite = a.get_slice("=", 1)
		elif a.begins_with("--shard="):
			shard = int(a.get_slice("=", 1))
		elif a.begins_with("--shards="):
			shards = int(a.get_slice("=", 1))
		elif a.begins_with("--stock="):
			stock_path = a.substr(8)
	XTestMode.unlock_override = "user://t606_unused/unlock"
	XTestMode.state_override = "user://t606_unused/state"
	super()


func _run() -> void:
	if suite == "tables":
		_audit_tables()
		return
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t606_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()])
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	J.ENABLED = false
	stock = J.data().duplicate(true)
	if stock_path != "":
		var loaded = JSON.parse_string(FileAccess.get_file_as_string(stock_path))
		if not loaded is Dictionary or not loaded.has("affixes"):
			push_error("T606 参照数表无效")
			get_tree().quit(2)
			return
		stock = loaded
	var prev_listeners := Q.LISTENERS.duplicate()
	Q.LISTENERS.push_front(_before)
	Q.LISTENERS.append(_after)
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		push_error("T606 无法写结果")
		get_tree().quit(2)
		return
	file.store_string("[\n")
	var first := true
	var cell_index := -1
	for tv in template_keys:
		var tpl := str(tv)
		var teams := _teams(tpl)
		if teams.size() != teams_n:
			push_error("T606 无法抽齐队伍 " + tpl)
			failed = true
			break
		for ff in floors:
			var floor_no := int(ff)
			for encounter in _encounters(tpl, floor_no):
				cell_index += 1
				if cell_index % shards != shard:
					continue
				print("T606 cell %s %d %s" % [tpl, floor_no, encounter])
				for sd in seeds:
					if suite == "audit" and not AUDIT_SEEDS[tpl].has(int(sd)):
						continue
					var team: Dictionary = teams[(int(sd) - 1) % teams.size()]
					for arm in _arms(tpl, floor_no, encounter):
						_reset_crown_file(tmp_crown)
						var row := _sample(tpl, floor_no, encounter, team, int(sd), arm)
						if not first:
							file.store_string(",\n")
						file.store_string(JSON.stringify(row))
						first = false
					file.flush()
					if suite in ["round2", "quality"]:
						print("T606 seed %s %d %s %d" % [tpl, floor_no, encounter, sd])
	file.store_string("\n]\n")
	file.close()
	Q.LISTENERS = prev_listeners
	J._data = stock
	J.ENABLED = false
	_cleanup_crown(tmp_crown, prev_crown)
	get_tree().quit(2 if failed else 0)


func _audit_tables() -> void:
	var pools := []
	for tpl in DIFFS:
		var s := XTianqi.start_new_game(3, DIFFS[tpl], [])
		XTianqi.take_pending()
		XState._become_current(s)
		J.ENABLED = true
		for spot in XTreasureMap.spots():
			if not spot is Dictionary:
				continue
			var items: Array = spot.item.filter(func(i): return not s.item_gain_blocked(int(i)))
			var used := XTreasureMap.V029_SPECS.any(func(sp): return int(spot.id) >= sp[2] and int(spot.id) <= sp[3])
			used = used and not (spot.item.is_empty() or spot.armor.is_empty() or spot.weapon.is_empty() or spot.common.is_empty())
			pools.append({"difficulty": DIFFS[tpl], "spot": spot.id, "batch": used,
				"raw_length": spot.item.size(), "filtered_length": items.size(),
				"length_with_jinran": items.size() + int(not items.is_empty() and J.treasure_item_id(s) > 0)})
	var gear := []
	for id in J0_BASES:
		var base := XGear.template("armor", id)
		var view: Dictionary = XTianqiSkills.gear_view(base)
		gear.append({"name": view.get("name", ""), "lookup_ok": not view.is_empty(),
			"note_changed": view.get("note", "") != base.get("note", ""),
			"description_changed": view.get("description", "") != base.get("description", ""),
			"traits_changed": view.get("traits", []) != base.get("traits", [])})
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		get_tree().quit(2)
		return
	file.store_string(JSON.stringify({"pools": pools, "gear": gear, "gear_overlay_on": XTianqiSkills.cards_on(),
		"event_drops": _audit_event_drops()}))
	file.close()
	get_tree().quit()


func _audit_event_drops() -> Dictionary:
	var apostles := {}
	for line in lines:
		for floor_no in [10, 20, 30]:
			var preset := XTianqiLine.alien_preset(line, "apostle%d" % floor_no)
			apostles["%s/%d" % [line, floor_no]] = J.guardian_floor_1_30(int(preset.get("troop", 0)))
	var map := XDB.map(145)  # 28 层众分天，事件在首胜后仍能开战。
	var event: Dictionary = map.events[12]
	var event_troops := []
	for page in event.pages:
		for command in page.list:
			if int(command.code) == 301 and int(command.parameters[0]) == 0:
				event_troops.append(int(command.parameters[1]))
	var out := {"apostle_guardian_floors": apostles, "event_name": event.name,
		"event_pages_with_same_battle": event_troops.size(), "ordinary_drop_on_both_attempts": []}
	if event_troops.size() != 2 or event_troops[0] != event_troops[1]:
		return out
	var lineup := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 4)
	var s := XTianqi.start_new_game(3, "zhengdao", lineup)
	XTianqi.take_pending()
	XState._become_current(s)
	s.map_id = 145
	s.set_variable(20, 31)
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	for _attempt in 2:
		var logic := XBattleLogic.new()
		logic.setup(int(event_troops[0]), s)
		J.drop_roll_tape = [0]
		var drops := J.battle_drops(logic)
		J.commit_battle(logic, {"drops": drops})
		out.ordinary_drop_on_both_attempts.append(not drops.is_empty() and not drops[0].has("jinran_got"))
		logic.end_battle(1)
	J.drop_roll_tape = []
	out["floor"] = XTianqiDrop.floor_of(s)
	return out


func _teams(tpl: String) -> Array:
	if tpl != "X" and tpl != "A":
		return _pick_template_teams(tpl)
	var pool := _tier_role_pools(str(DIFFS[tpl]))
	var rng := RandomNumberGenerator.new()
	rng.seed = base_seed + (0 if tpl == "X" else 700)
	var out := []
	for i in teams_n:
		var used := {}
		var st: Dictionary = pool[XTier.STRONG]
		var w: Dictionary = pool[XTier.WEAK]
		var dps := _pick_one(st["输出"], used, rng)
		var dps2 := _pick_one(w["输出"] if tpl == "X" else st["输出"], used, rng)
		var tank := _pick_one(st["坦克"], used, rng)
		var sup := _pick_one(w["辅助"] if tpl == "X" else w["复活辅助"], used, rng)
		if sup == 0:
			sup = _pick_one(w["辅助"], used, rng)
		var help := _pick_one(w["全部"] if tpl == "X" else st["全部"], used, rng)
		out.append({"field": [dps, dps2, tank, sup], "helper": help, "roles": ["输出", "输出", "坦克", "辅助"],
			"names": [dps, dps2, tank, sup].map(func(id): return str(XDB.rec("Actors", id).get("name", ""))),
			"helper_name": str(XDB.rec("Actors", help).get("name", ""))})
	return out


func _encounters(tpl: String, f: int) -> Array:
	match suite:
		"pilot":
			return ["guard"] if f != 35 else ["shadow"]
		"packs":
			if f == 35:
				return ["shadow"]
			if (f == 20 and tpl == "B") or (f == 30 and tpl == "C"):
				return ["guard"]
		"singles":
			if f == 20 and tpl == "B":
				return ["guard", "wild"]
			if f == 30 and tpl == "C":
				return ["guard"]
			if f == 35 and tpl == "D":
				return ["shadow"]
		"lines", "runes":
			if f == 35 and tpl in ["C", "D"]:
				return ["shadow"]
		"audit":
			if f == 35 and AUDIT_SEEDS.has(tpl):
				return ["shadow"]
		"round2":
			if f == 30 and tpl == "C":
				return ["guard"]
			if f == 35 and tpl == "C":
				return ["shadow_regular"]
		"quality":
			if f == 35 and tpl == "C":
				return ["shadow_regular"]
		"release":
			if f == 30 and tpl == "C":
				return ["guard"]
		"activation":
			if f == 36:
				return ["body"]
	return []


func _arms(_tpl: String, _f: int, _encounter: String) -> Array:
	match suite:
		"pilot":
			return ["none", "none_repeat", "current", "stable", "bold"]
		"packs":
			return ["none", "current", "stable", "bold"]
		"singles":
			return ["none", "carrier"] + CASE_KEYS
		"lines":
			return ["none", "yihen", "no_seals", "stable_head", "bold_head"]
		"runes":
			return ["runewords"]
		"audit":
			return ["current", "stable", "bold"]
		"round2":
			if _f == 30:
				return ["none", "current", "stable", "light", "firm"]
			return ["none", "current", "light", "firm"]
		"quality":
			return ["epic_yihen", "immortal_yihen", "epic_yigou", "immortal_yigou"]
		"release":
			return ["installed"]
		"activation":
			return ["yihen", "installed"]
	return []


func _sample(tpl: String, f: int, encounter: String, team: Dictionary, sd: int, arm: String) -> Dictionary:
	var started := Time.get_ticks_msec()
	J.ENABLED = false
	var variant := arm.get_slice("_", 0)
	var amps := {}
	if variant == "stable" or ROUND_TWO.has(variant):
		amps = STABLE.duplicate()
		if ROUND_TWO.has(variant):
			amps.merge(ROUND_TWO[variant], true)
	elif variant == "bold":
		amps = BOLD
	J._data = stock.duplicate(true)
	for k in amps:
		J._data.affixes[k].amp = amps[k]
	if not amps.is_empty():
		var bold := variant == "bold"
		J._data.affixes.suihen.need = 3 if bold else 4
		J._data.affixes.canguang.turns = [2, 2, 3, 3]
		J._data.affixes.dangzai.line_pct = 23 if bold else 26
		J._data.affixes.buzhu.below = 35 if bold else 32
		J._data.affixes.suihen.hit_cap_pct = 800 if bold else 650
		J._data.affixes.suiji.hit_cap_pct = 420 if bold else 320
	gear_floor = f
	keep_seals = encounter != "shadow_regular" and arm not in ["no_seals", "runewords"]
	alternate = arm == "runewords"
	var build_tpl := "A" if tpl == "X" else tpl
	var lv := 50 if f == 20 else 75 if f == 30 else floor_level_cap(f)
	var ln := str(lines[(sd - 1) % lines.size()])
	var build_seed := base_seed + f * 1000 + _tpl_offset(build_tpl) + sd
	var team_pos := (sd - 1) % teams_n
	var key := "%s|%d|%d|%s|%s" % [tpl, f, team_pos, ln, str(keep_seals)]
	var s: XState
	if not loadouts.has(key):
		var gear_seed := base_seed + f * 1000 + _tpl_offset(build_tpl) + team_pos * 100 + lines.find(ln)
		var diff := force_diff if suite == "activation" and force_diff != "" else str(DIFFS[tpl])
		var built := _build_state(build_tpl, diff, team, f, lv, ln, gear_seed)
		var source_state: XState = built.state
		loadouts[key] = source_state.to_dict().duplicate(true)
	s = XState.from_dict(loadouts[key].duplicate(true))
	s.random_master = XRandomStream.hex64(build_seed)
	s.orb_seed = build_seed
	XState._become_current(s)
	if verbose:
		print("T606 %s/%d 装队 %dms" % [arm, sd, Time.get_ticks_msec() - started])
	J.ENABLED = true
	var tier := 1 if arm == "yihen" or arm.ends_with("_yihen") else 4
	if suite == "singles":
		tier = 2 if f == 20 else 3 if f == 30 else 4
	var installed := _install(s, arm, tier)
	if verbose:
		print("T606 %s/%d 本命 %dms" % [arm, sd, Time.get_ticks_msec() - started])
	var lg := Metrics.new()
	lg.capture_opening_stats = suite == "quality"
	lg.capture_direct_hits = suite == "audit"
	var row: Dictionary
	if encounter == "wild":
		row = _fight_wild(s, build_seed, lg)
	else:
		row = _fight_d271_floor(s, f, ln, build_seed, lg)
	if verbose:
		print("T606 %s/%d 战斗 %dms" % [arm, sd, Time.get_ticks_msec() - started])
	if row.has("error") or bool(row.get("aborted", false)):
		failed = true
	if suite == "quality":
		installed.opening_stats = lg.opening_stats
	var own_dmg := 0.0
	var recorded := 0.0
	var hosts := []
	for a in lg.actors:
		var b: Dictionary = Q.last_report.get(a.actor_id, {"own": 0.0, "qiling": 0.0,
			"share": 0.0, "hits": 0, "kills": 0}).duplicate()
		own_dmg += float(b.own)
		recorded += float(b.qiling)
		lg.max_host_share = maxf(lg.max_host_share, float(b.share))
		b.merge({"name": a.display_name(), "denominator": float(b.own) + float(b.qiling),
			"net_by_affix": lg.host_strikes.get(a.actor_id, {})})
		hosts.append(b)
	var out := {"suite": ("lines" if suite == "runes" else suite), "template": tpl, "floor": f, "encounter": encounter, "line": ln,
		"seed": sd, "team": team.names, "helper": team.helper_name, "arm": arm, "tier": tier,
		"turns": row.turns, "won": row.won, "lost": row.get("lost", false), "timeout": row.get("timeout", false),
		"aborted": row.get("aborted", false), "falls": row.falls_total, "dead": row.deaths,
		"enemy_left": row.enemy_hp_left_pct, "own": own_dmg, "recorded": recorded, "net": lg.net,
		"hits": lg.hits, "max_hit": lg.max_hit, "max_host_share": lg.max_host_share,
		"hosts": hosts, "peak_strikes": lg.peak_strikes, "direct_hits": lg.direct_hits,
		"blocked": lg.blocked, "incoming": lg.incoming, "blocks": lg.blocks,
		"tp": lg.tp_gained, "tp_times": lg.tp_times, "swallowed": lg.swallowed, "drawn": lg.drawn,
		"natural_actions": lg.natural_actions, "equipped": installed, "stock_ai": true}
	return out


func _install(s: XState, arm: String, tier: int) -> Dictionary:
	var bound := J.book(s).bound as Dictionary
	var count := 0
	var seal_count := 0
	var rune_count := 0
	var slots_out := []
	var bases_out := []
	var quality_out := []
	var quality_tag := RegEx.create_from_string("<quality:\\s*\\d+\\s*>") if suite == "quality" else null
	var members := s.battle_members()
	var helper := s.helper()
	if helper != null:
		members = members + [helper]
	for i in members.size():
		var a: XActor = members[i]
		var fslot := a.equip_slots().find(13)
		var bases := J.legal_bases(a.actor_id)
		if fslot < 0 or bases.is_empty():
			failed = true
			push_error("T606 测试队缺本命法宝位")
			continue
		var it := XGear.template("armor", int(bases[0]))
		if it.is_empty() or not a.can_equip(it):
			failed = true
			push_error("T606 测试队本命不合法")
			continue
		it.instanceId = "t606_%d" % i
		if suite == "quality":
			var quality := "4" if arm.begins_with("epic_") else "8"
			var tag := "<quality:%s>" % quality
			var note := str(it.get("note", ""))
			it.note = quality_tag.sub(note, tag, true) if quality_tag.search(note) else note + "\n" + tag
			it.meta = it.get("meta", {}).duplicate()
			it.meta.quality = quality
		bases_out.append(str(it.get("name", "")))
		if XMagicWeapon.is_magic(it):
			it.level = XMagicWeapon.max_level_in(it, s)
			it.exp = 0.0
		var slots: Array = []
		if i < 4:
			if arm in ["yihen", "current", "stable", "bold", "installed"] or ROUND_TWO.has(arm):
				slots = MIXED[i].slice(0, J.slot_count(tier))
			elif arm.ends_with("_head"):
				slots = HEAD[i]
			elif arm in ["carrier", "manying", "juyi"] and i == 0:
				slots = ["suiji"] if arm == "carrier" else ["suiji", arm]
			elif arm in CASE_KEYS:
				var holder: int = {"canguang": 1, "tunyan": 2, "dangzai": 3}.get(arm, 0)
				if i == holder:
					slots = [arm]
		slots_out.append(slots)
		it[J.FIELD] = {"tier": tier, "slots": slots.map(func(k): return {
			"key": k, "tone": "nong" if arm.ends_with("_head") else "dan"})}
		a.equips[fslot] = it
		bound[str(a.actor_id)] = it.instanceId
		if suite == "quality":
			var view: Dictionary = XTianqiSkills.gear_view(it)
			var grade := XQuality.grade(view)
			var expected_grade := 3 if arm.begins_with("epic_") else 5
			if grade != expected_grade:
				push_error("T606 %s 装备视图品质为 %d，预期 %d" % [arm, grade, expected_grade])
				failed = true
			quality_out.append({"grade": grade, "hp": XTianqiGear.fabao_param(view, 0),
				"atk": XTianqiGear.fabao_param(view, 2), "mat": XTianqiGear.fabao_param(view, 4)})
		count += 1
		if alternate and i < 4 and _put_runeword(a, i):
			rune_count += 1
		for eq in a.equips:
			if XTianqiQiyinEquip.is_qiyin(eq):
				seal_count += 1
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
	if alternate and rune_count != 4:
		push_error("T606 符文对照要求四个出战位都有已生效配方")
		failed = true
	return {"bound": count, "seals": seal_count, "runewords": rune_count, "slots": slots_out,
		"base_names": bases_out, "quality_pair": quality_out}


func _put_runeword(a: XActor, i: int) -> bool:
	var bench := RW_BENCH.new()
	var rid: int = bench._pick_slot_rw(a, i)
	bench.free()
	var selected := XTianqiRunewords.recipe_by_id(rid)
	var recipes: Array = [selected] if not selected.is_empty() else []
	recipes.append_array(XTianqiRunewords.all_recipes().filter(func(rec): return int(rec.id) != rid))
	for rec in recipes:
		if not XTianqiRunewords.tier_unlocked(int(rec.tier)):
			continue
		for slot in a.equips.size():
			var eq = a.equips[slot]
			if not eq is Dictionary or not XTianqiRunewords._valid_gear_for_slot(eq, str(rec.slot)):
				continue
			var copy: Dictionary = eq.duplicate(true)
			for mat in rec.materials:
				var stone := XDB.rec("Items", int(mat))
				if XGearUpgrade.reason(copy, stone, 1) != "":
					break
				XGearUpgrade.apply_effects(copy, stone, false, XState.current)
			if int(XTianqiRunewords.recipe_of_gear(copy).get("id", 0)) == int(rec.id):
				a.equips[slot] = copy
				XTianqiRunewords.set_active_slot(a, slot)
				return int(XTianqiRunewords.active_of(a).get("id", 0)) == int(rec.id)
	return false


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	if gear_floor >= 31 and keep_seals and diff not in ["xunchang", "jianxian"]:
		return super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)
	var L := XTianqiDrop.level_of(f) if f <= 30 else 80
	var grade := XTianqiDrop.gate_grade(f) if f <= 30 else 5
	var win: int = {"xunchang": 15, "jianxian": 10, "jiusi": 5, "lianyu": 5, "zhengdao": 0}[diff]
	var w := K.main_weights(a)
	var slots := a.equip_slots()
	for i in slots.size():
		var et := int(slots[i])
		if et in [13, 16, 17] or not XTianqiGear.open_type(et):
			continue
		var lo := mini(L, lv) if (diff == "lianyu" and et == 1) else mini(L, lv) - win
		var high := 1 if ((diff == "jiusi" and et in [1, 4, 7]) or diff in ["lianyu", "zhengdao"]) else 0
		var id := "t606_gear_%d_%d" % [a.actor_id, i]
		var item := _pick_db_item(a, et, role, w, lo, mini(lv, L), mini(5, grade + high), mini(5, grade + high), id)
		if item.is_empty():
			item = _pick_db_item(a, et, role, w, maxi(1, lo - 10), mini(lv, L), maxi(2, grade - 1), mini(5, grade + high), id)
		if not item.is_empty():
			XTianqiAffixRoll.apply(item, s, func(): return rng.randf())
			a.equips[i] = item
	return []


func _apply_growth(s: XState, a: XActor, tpl: String, role: String, fill_secrets := true) -> void:
	if gear_floor >= 31 and str(s.flags.tianqi.difficulty) != "xunchang":
		super(s, a, tpl, role, fill_secrets)
		return
	var ratio: float = {"xunchang": 0.40, "jianxian": 0.55, "jiusi": 0.70, "lianyu": 0.80, "zhengdao": 0.95}[s.flags.tianqi.difficulty]
	for sid in a.skill_ids:
		var mx := XSkillMastery.max_level(int(sid))
		if mx > 0:
			XSkillMastery.set_level(a, int(sid), maxi(1, floori(float(mx) * ratio)))
	_learn_secrets_cached(a, ratio)
	if tpl in ["C", "D"] and gear_floor >= 16 and role == "输出":
		var sc := XTianqiTrumpet.scroll(2)
		if not sc.is_empty() and XTianqiTrumpet.limit(a) > 0:
			a.learn_skill(int(sc.skill))


func _before(event: String, _logic, c: Dictionary) -> void:
	match event:
		"incoming": c.t606_before_hit = float(c.value)
		"natural": c.t606_before_tp = float(c.a.tp)


func _after(event: String, logic: Metrics, c: Dictionary) -> void:
	match event:
		"hit":
			if logic.capture_direct_hits and bool(c.main):
				logic.direct_hits.append({"turn": logic.turn, "who": c.u.display_name(),
					"target": c.t.display_name(), "skill": str(c.skill.get("name", "")),
					"elements": XDamage.action_elements(c.skill, c.u),
					"recorded": c.r.get("record_hp", 0), "damage": c.r.get("hp", 0),
					"shield": c.r.get("shield", 0)})
		"incoming":
			logic.incoming += float(c.t606_before_hit)
			var prevented := float(c.t606_before_hit) - float(c.value)
			if prevented > 0:
				logic.blocked += prevented
				logic.blocks += 1
		"state", "debuff":
			logic.swallowed += int(bool(c.swallow))
		"natural":
			var gained := maxf(0.0, float(c.a.tp) - float(c.t606_before_tp))
			logic.tp_gained += gained
			logic.tp_times += int(gained > 0.0)
		"action_end":
			logic.natural_actions += int(bool(c.frame.get("natural", false)))


func _fight_wild(s: XState, sd: int, lg: Metrics) -> Dictionary:
	# 20 层地图第一组常见三怪。原场景取地图的随机遇敌候选，剥离遇敌抽签。
	var map := XDB.map(116)
	var troop := int(map.encounterList[0].troopId)
	XState._become_current(s)
	seed(sd + 55555)
	lg.setup(troop, s, XBattleRandom.create(str(s.random_master)))
	lg.auto = true
	var hp0 := 0.0
	for e in lg.enemies:
		hp0 += maxf(0.0, e.hp)
	var done := 0
	for _r in max_turns:
		if lg.is_over():
			break
		lg.start_turn()
		lg.take_turn_start_logs()
		for _a in 120:
			var u := lg.next_subject()
			if u == null or lg.is_over():
				break
			var cmd := lg.decide(u)
			lg.act(u, cmd[0], cmd[1])
		if not lg.is_over():
			lg.end_turn()
		done += 1
	var left := 0.0
	for e in lg.enemies:
		left += maxf(0.0, e.hp)
	var won := lg.is_won()
	var lost := lg.is_lost()
	var falls_total := 0
	for v in lg.falls.values():
		falls_total += int(v)
	var dead := lg.actors.filter(func(a): return a.is_dead()).size()
	lg.end_battle(0 if won else 2)
	return {"won": won, "lost": lost, "timeout": not won and not lost, "turns": done, "deaths": dead,
		"falls_total": falls_total, "enemy_hp_left_pct": left / maxf(1.0, hp0)}
