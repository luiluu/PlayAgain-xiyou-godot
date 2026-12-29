extends "res://tests/virtual_player/t867_peak_probe.gd"
## 【小A·T984】全员重量 · 组 A 台子（全员单招峰值＋普攻整套＋T924 芙空咩咩子＋炭治郎双呼＋奈叶 2×2＋T898 属性乘属性）。
## 复用 t867_peak_probe / t687_peak_probe / t918_wear / t760_tanjiro 口径，不改游戏逻辑。
## 参数：
##   --sub=roster|tanjiro|fukong|nanoha2x2|t898（逗号分隔，默认 roster）
##   --part=k-n（按 roster 分片） --allow-pre-merge（未合 T977/T978/T718 时允许跑基线，缺字段记 null 不按 0 算）
##   其余参数与 t867_peak_probe 相同（--tier=all --actors=... --seed=1 --book-build=lianyu --noisy --force-all-tiers --raw-fallback --out=...）

const PF := preload("res://tests/virtual_player/t984_preflight.gd")
const WEAR := preload("res://tests/virtual_player/t918_wear.gd")
const SUN_SKILLS := [7113, 7097, 7098, 7099, 7100, 7101, 7102, 7103, 7104, 7105, 7106, 7107, 7108, 7110]
const WATER_SKILLS := [7112, 7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129]
const T898_PLAYABLE_MUL := [3684, 3688, 3689, 3695, 3696, 5692, 5703, 5704, 5705, 5724, 5758, 5888, 5889, 5890, 7007]

var subs := ["roster"]
var allow_pre_merge := false
var part := [0, 1]
var seed_num := 1
var _pf_info := {}
var _extra_by_actor := {}  # actor_id -> {attack_skill, attack_peak, attack_segs, attack_speed_pct, echo_phys_pct, echo_magic_pct}
var _force_nanoha_phoenix := false


func _lianyu_battle(s: XState, a: XActor, battle_seed: int) -> XBattleLogic:
	var lg := super._lianyu_battle(s, a, battle_seed)
	if _force_nanoha_phoenix and int(a.actor_id) == 108:
		a.add_state(XNanoha.PHOENIX)
		a.param_mark_dirty()
		a.refresh_passive()
		a.mp = a.mmp
	return lg


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sub="):
			subs = Array(a.substr(6).split(",", false))
		elif a == "--allow-pre-merge":
			allow_pre_merge = true
		elif a.begins_with("--part="):
			part = Array(a.substr(7).split("-")).map(func(x): return int(x))
		elif a.begins_with("--seed="):
			seed_num = int(a.substr(7))
	XTianqiLedger.CAP_NINE = false
	super._ready()


## 补测主动普攻整套（吃 T977 攻速整套＋尾击）与回响字段读取（读不到写 null，绝不按 0 算）
func _measure_attack_and_echo(s: XState, a: XActor) -> Dictionary:
	var id := int(a.actor_id)
	var snap := s.to_dict().duplicate(true)
	var s2 := XState.from_dict(snap)
	XState._become_current(s2)
	var u := s2.actor(id)
	var battle_seed := 20261229 + id + seed_off
	var lg := _lianyu_battle(s2, u, battle_seed)
	var e = lg.enemies[0]
	e.hp = e.mhp
	var atk_sk: Dictionary = u.attack_skill()
	var spd = PF.read_attack_speed_pct(u, atk_sk)
	var echo := PF.read_echo_pct(u, _pf_info.get("details", {}).get("t978_echo_affix", {}))
	XStateEffects.clear_queues()
	XStateEffects.force_critical = true
	var segs := []
	_hits_skill(lg.act(u, atk_sk, e), e, segs)
	XStateEffects.force_critical = false
	lg.end_battle()
	XState._become_current(s)
	var total := 0.0
	for x in segs:
		total += float(x[1])
	return {
		"attack_skill": int(atk_sk.get("id", 1)),
		"attack_peak": roundi(total),
		"attack_segs": segs.size(),
		"attack_speed_pct": spd,
		"echo_phys_pct": echo.phys,
		"echo_magic_pct": echo.magic,
	}


func _measure_lianyu(s: XState, a: XActor, tier: String) -> Dictionary:
	var best := super._measure_lianyu(s, a, tier)
	var id := int(a.actor_id)
	var extra := _measure_attack_and_echo(s, a)
	_extra_by_actor[id] = extra
	if not best.is_empty():
		for k in extra:
			best[k] = extra[k]
		var sk_rec := XDB.rec("Skills", int(best.get("input_skill", best.get("skill", 0))))
		var kind := XTianqiResist.type_of(sk_rec) if not sk_rec.is_empty() else ""
		var ep = extra.echo_phys_pct if kind == "physical" else (extra.echo_magic_pct if kind == "magical" else null)
		best["peak_with_echo"] = roundi(float(best.get("peak", 0)) * (1.0 + float(ep) / 100.0)) if ep != null else null
	return best


func _roster_all() -> Array:
	var out := []
	for tier in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTianqiSkills.ids(tier, true):
			if not XTianqi._disabled(int(id)) and not out.has(int(id)):
				out.append(int(id))
	out.sort()
	return out


func _run_tanjiro() -> Array:
	var out := []
	for br in ["sun", "water"]:
		var s := _lianyu_state(93)
		var a := s.actor(93)
		var allow: Array = SUN_SKILLS if br == "sun" else WATER_SKILLS
		for sid in allow:
			if not a.skill_ids.has(int(sid)):
				a.learn_skill(int(sid))
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
		var snap := s.to_dict().duplicate(true)
		var bseed := 20261117 + 93 + seed_off
		var best := {}
		for sid in allow:
			var sk := XDB.rec("Skills", int(sid))
			if sk.is_empty() or not XSmartAI.for_opponent(sk) or not int(sk.get("damage", {}).get("type", 0)) in [1, 5]:
				continue
			for row in _lianyu_cast_peaks(snap, 93, sk, bseed, false).values():
				if best.is_empty() or int(row.peak) > int(best.peak):
					best = row
		var extra := _measure_attack_and_echo(s, a)
		out.append({"actor": 93, "branch": br, "seed": seed_num, "peak": int(best.get("peak", 0)), "skill": int(best.get("input_skill", 0)), "attack_peak": extra.attack_peak, "attack_speed_pct": extra.attack_speed_pct, "aborted": "", "err": ""})
	return out


func _run_fukong() -> Array:
	var out := []
	var arms := ["relic", "plain", "generic", "none"]
	for id in [181, 182]:
		var s := _lianyu_state(id)
		var base := s.to_dict().duplicate(true)
		for form in WEAR.FORMS[id]:
			for arm in arms:
				var t := XState.from_dict(base.duplicate(true))
				XState._become_current(t)
				var ok := WEAR.apply(t, id, form, arm)
				var snap := t.to_dict().duplicate(true)
				var best := {}
				if ok:
					for sid in XTianqiFukong.active_skill_ids(t.actor(id)):
						var sk := XDB.rec("Skills", int(sid))
						if sk.is_empty() or int(sk.get("damage", {}).get("type", 0)) != 1:
							continue
						for n in mini(3, hits):
							var r := _sample_fukong_pair(snap, id, form, sk, 20261117 + id + seed_off + n)
							if not r.is_empty() and (best.is_empty() or int(r.peak) > int(best.peak)):
								best = r
				var extra := _measure_attack_and_echo(t, t.actor(id)) if ok else {"attack_peak": 0, "attack_speed_pct": null}
				out.append({"actor": id, "form": form, "arm": arm, "seed": seed_num, "peak": int(best.get("peak", 0)), "skill": int(best.get("input_skill", 0)), "attack_peak": extra.attack_peak, "attack_speed_pct": extra.attack_speed_pct, "aborted": "" if ok else "wear_failed", "err": "" if ok else "wear_failed"})
		XState._become_current(s)
	return out


func _run_nanoha2x2() -> Array:
	var out := []
	var gdata: Dictionary = XTianqiGrowth.data()
	var nflat: Dictionary = gdata.actors.nanoha.flat
	var saved_hp = nflat["0"]
	var saved_mp = nflat["1"]
	var saved_ph := XNanoha.PHOENIX_RATE
	for grow in [[1400, 500], [900, 300]]:
		for ph in [0.10, 0.05]:
			nflat["1"] = grow[0]
			nflat["0"] = grow[1]
			XNanoha.PHOENIX_RATE = ph
			var s := _lianyu_state(108)
			XState._become_current(s)
			var a := s.actor(108)
			_set_layers(s, a, 24)
			a.add_state(XNanoha.PHOENIX)
			a.param_mark_dirty()
			a.refresh_passive()
			a.recover_all()
			_force_nanoha_phoenix = true
			var best := _measure_lianyu(s, a, XTier.SUPER)
			_force_nanoha_phoenix = false
			out.append({"actor": 108, "grow_mp": grow[0], "grow_hp": grow[1], "phoenix_pct": roundi(ph * 100.0), "seed": seed_num, "peak": int(best.get("peak", 0)), "skill": int(best.get("input_skill", 0)), "mmp": roundi(a.mmp), "mat": roundi(a.param(4)), "aborted": "", "err": ""})
	nflat["0"] = saved_hp
	nflat["1"] = saved_mp
	XNanoha.PHOENIX_RATE = saved_ph
	return out


func _run_t898() -> Array:
	# 玩家可学（职业习得 / 通用书 / 改写表）里原公式含属性×属性的招，排除敌方溢出招
	var hits_ids := T898_PLAYABLE_MUL.duplicate()
	var out := []
	if hits_ids.is_empty():
		return out
	var s := _lianyu_state(1)
	var a := s.actor(1)
	for sid in hits_ids:
		if not a.skill_ids.has(sid):
			a.learn_skill(sid)
	a.param_mark_dirty()
	a.refresh_passive()
	var snap := s.to_dict().duplicate(true)
	var bseed := 20261229 + seed_off
	for sid in hits_ids:
		var sk := XDB.rec("Skills", sid)
		var best := {}
		for row in _lianyu_cast_peaks(snap, 1, sk, bseed, false).values():
			if best.is_empty() or int(row.peak) > int(best.peak):
				best = row
		if not best.is_empty():
			out.append({"skill": sid, "seed": seed_num, "peak": int(best.peak), "aborted": "", "err": ""})
	return out


func _run() -> void:
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	var probe_s := _lianyu_state(1)
	XState._become_current(probe_s)
	_pf_info = PF.enforce(probe_s, allow_pre_merge, "group_a")
	if not bool(_pf_info.ok) and not allow_pre_merge:
		if out_path != "":
			var fh := FileAccess.open(out_path, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify({"group": "A", "seed": seed_num, "preflight": _pf_info, "rows": [], "err": "preflight_failed"}, " "))
				fh.close()
		get_tree().quit.call_deferred(2)
		return
	level = D271.floor_level_cap(LIANYU_FLOOR)
	gear_level = level - 1
	fabao_level = FABAO
	brand_pct = 75.0
	if subs.has("roster"):
		if only.is_empty():
			var all_ids := _roster_all()
			only = range(all_ids.size()).filter(func(i): return i % int(part[1]) == int(part[0])).map(func(i): return all_ids[i])
		super._run()
		for row in report.get("rows", []):
			var id := int(row.get("actor", 0))
			if _extra_by_actor.has(id):
				for k in _extra_by_actor[id]:
					row[k] = _extra_by_actor[id][k]
			row["seed"] = seed_num
			row["aborted"] = ""
			row["err"] = ""
	else:
		report = {"rows": [], "tiers": {}}
	report["group"] = "A"
	report["seed"] = seed_num
	report["subs"] = subs
	report["preflight"] = _pf_info
	report["pre_merge_missing"] = _pf_info.get("missing", [])
	if subs.has("tanjiro"):
		report["tanjiro_forms"] = _run_tanjiro()
	if subs.has("fukong"):
		report["fukong_t924"] = _run_fukong()
	if subs.has("nanoha2x2"):
		report["nanoha_2x2"] = _run_nanoha2x2()
	if subs.has("t898"):
		report["t898_mul_skills"] = _run_t898()
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report, " "))
			f.close()
	print("T984_A_DONE|seed=%d|rows=%d|missing=%d" % [seed_num, report.get("rows", []).size(), _pf_info.get("missing", []).size()])
	get_tree().quit.call_deferred(0)
