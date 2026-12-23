extends "res://tests/virtual_player/t527_trade_probe.gd"
## 【小A·T760 R1】炭治郎（93 号）T687 同口径单招峰值量数探针（炼狱配装、--noisy、CAP_NINE=false、--force-all-tiers，等效峰值＝显示值÷4000 单位万）。
## 仅量数，不入顶层 tests/。支持 --branch=sun|water|raw（sun 学日呼 14 招、water 学水呼 16 招、raw 不额外学分支），以及 --seeds=1,2,...,10。
## 运行（走 占槽.py）：
##   python3 03_再刷重制_Godot/07_开发环境/占槽.py --label "T760 T687" -- \
##     03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 \
##     -s res://tests/test_main_loop.gd res://tests/virtual_player/t760_tanjiro_t687_probe.tscn -- \
##     --book-build=lianyu --noisy --force-all-tiers --branch=sun --seeds=1,2,3,4,5,6,7,8,9,10

const SUN_SKILLS := [7113, 7097, 7098, 7099, 7100, 7101, 7102, 7103, 7104, 7105, 7106, 7107, 7108, 7110]
const WATER_SKILLS := [7112, 7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129]

var branch_mode := "sun"
var seed_list: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]


func _ready() -> void:
	XTianqiLedger.CAP_NINE = false  # T687 口径：--cap-nine=0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--branch="):
			branch_mode = a.substr(9)
		elif a.begins_with("--seeds="):
			seed_list = Array(a.substr(8).split(",")).map(func(x): return int(x))
	only = [93]
	tier_arg = "all"
	force_all = true
	super._ready()


func _lianyu_state(id: int) -> XState:
	var s := super._lianyu_state(id)
	if id == 93:
		var a := s.actor(93)
		var teach: Array = SUN_SKILLS if branch_mode == "sun" else (WATER_SKILLS if branch_mode == "water" else [])
		for sid in teach:
			if not a.skill_ids.has(int(sid)):
				a.learn_skill(int(sid))
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
	return s


func _branch_ids() -> Array:
	return SUN_SKILLS if branch_mode == "sun" else (WATER_SKILLS if branch_mode == "water" else SUN_SKILLS + WATER_SKILLS)


func _lianyu_cast_peaks(snapshot: Dictionary, id: int, sk: Dictionary, battle_seed: int, forced: bool) -> Dictionary:
	var sid := int(sk.get("id", 0))
	if branch_mode in ["sun", "water"] and not _branch_ids().has(sid):
		return {}
	return super._lianyu_cast_peaks(snapshot, id, sk, battle_seed, forced)


func _run() -> void:
	XTianqiLedger.violations.clear()
	_t488_applied = false
	level = D271.floor_level_cap(LIANYU_FLOOR)
	gear_level = level - 1
	fabao_level = FABAO
	brand_pct = 75.0
	var allow := _branch_ids()
	var results := []
	var eq_peaks := []
	print("=== T760 T687 PROBE branch=%s cap_nine=%s seeds=%s ===" % [branch_mode, str(XTianqiLedger.CAP_NINE), str(seed_list)])
	for sd in seed_list:
		seed_off = int(sd) * 1000  # 对齐 k_calibrate.gd --seed=N 的 seed_off = N * 1000 口径
		var row := _measure(93, XTier.STRONG)
		var lianyu: Dictionary = row.get("lianyu", {})
		var cands: Array = []
		for r in lianyu.get("cast_peaks", []):
			if allow.has(int(r.get("input_skill", 0))) or allow.has(int(r.get("skill", 0))):
				cands.append(r)
		for r in lianyu.get("forced_main", []):
			if allow.has(int(r.get("input_skill", 0))) or allow.has(int(r.get("skill", 0))):
				cands.append(r)
		var best := {}
		var by_sk := {}
		for r in cands:
			var sid := int(r.get("input_skill", r.get("skill", 0)))
			var pk := int(r.get("peak", 0))
			if not by_sk.has(sid) or pk > int(by_sk[sid].peak):
				by_sk[sid] = r
			if best.is_empty() or pk > int(best.peak):
				best = r
		var eq_w := snappedf(float(best.get("peak", 0)) / 4000.0, 0.1)
		eq_peaks.append(eq_w)
		var sk_map := {}
		for sid in by_sk:
			sk_map[str(sid)] = snappedf(float(by_sk[sid].peak) / 4000.0, 0.1)
		results.append({
			"seed": int(sd),
			"best_skill": int(best.get("input_skill", 0)),
			"best_name": str(best.get("skill_name", "")),
			"peak": int(best.get("peak", 0)),
			"eq_wan": eq_w,
			"atk": roundi(float(best.get("atk", 0))),
			"mat": roundi(float(best.get("mat", 0))),
			"by_skill_wan": sk_map,
		})
		print("  seed=%2d | best=%d %s | eq=%.1f万 (raw=%d) | atk=%d mat=%d" % [
			int(sd), int(best.get("input_skill", 0)), str(best.get("skill_name", "")),
			eq_w, int(best.get("peak", 0)), roundi(float(best.get("atk", 0))), roundi(float(best.get("mat", 0)))
		])
	var sorted := eq_peaks.duplicate()
	sorted.sort()
	var n := sorted.size()
	var med: float = (float(sorted[n / 2 - 1]) + float(sorted[n / 2])) / 2.0 if n % 2 == 0 else float(sorted[n / 2])
	var mean := 0.0
	for v in sorted:
		mean += float(v)
	mean /= maxf(1.0, float(n))
	print("SUMMARY branch=%s n=%d | median=%.1f万 mean=%.1f万 range=%.1f~%.1f万 | values=%s" % [
		branch_mode, n, snappedf(med, 0.1), snappedf(mean, 0.1), float(sorted[0]), float(sorted[-1]), str(eq_peaks)
	])
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify({"branch": branch_mode, "median_wan": snappedf(med, 0.1), "mean_wan": snappedf(mean, 0.1), "min_wan": sorted[0], "max_wan": sorted[-1], "seeds": results}, "  "))
			fh.close()
	get_tree().quit.call_deferred(0)
