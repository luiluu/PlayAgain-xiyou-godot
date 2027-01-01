extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T675】符文之语核心（2K）T438 D271 基准队实打对照（3 种子，回合中位数＋胜率＋三态判剔除事件中止场）。
##   --t675=off   无符文之语基线（2K 开关开、不镶符文）
##   --t675=on    全队按职责给每人装备 1 条最对口的三档 36 条符文之语（输出→119 冻血 single+15% 或 163 祭礼 normal+15%，辅助→169 治疗之神 heal+15%，坦克→187 庇护者 guard-15%）
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑必带 --audio-driver Dummy。

var _t675_on := false
var _role_map := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--t675=on":
			_t675_on = true
		elif a == "--t675=off":
			_t675_on = false
	var bl_path := "res://modes/xiyou/tianqi_data/base_line.json"
	if FileAccess.file_exists(bl_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(bl_path))
		if parsed is Dictionary:
			for k in parsed.get("actors", {}):
				_role_map[int(k)] = str((parsed.actors[k] as Dictionary).get("role", "输出"))
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiRunewords.STONE_TRANSITION = true
	print("T675_BENCH|mode=%s" % ("on" if _t675_on else "off"))
	super._ready()


func _pick_rw_id(a: XActor) -> int:
	var role := str(_role_map.get(int(a.actor_id), "输出"))
	if role == "坦克":
		return 187  # 庇护者（armor, guard -15%）
	if role == "辅助":
		# 有治疗招用治疗之神，否则用祭礼
		for sid in a.skill_ids:
			var sk := XDB.rec("Skills", int(sid))
			if int((sk.get("damage", {}) as Dictionary).get("type", 0)) == 3:
				return 169  # 治疗之神（armor, heal +15%）
		return 163  # 祭礼（weapon, normal +15%）
	# 输出／均衡：默认用 163 祭礼（常规／爆发 +15%）；108／180 大招主轴用 100 卓越，171 普攻主轴用 15 破晓
	if int(a.actor_id) in [108, 180, 179]:
		return 100  # 卓越（weapon, ult +15%）
	if int(a.actor_id) == 171:
		return 15   # 破晓（weapon, basic +20%）
	return 119      # 冻血（weapon, single +15%）


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	if use_ladder:
		strip_runes(s)
	if _t675_on:
		for a in s.battle_members():
			var rid := _pick_rw_id(a)
			var rec := XTianqiRunewords.recipe_by_id(rid)
			if rec.is_empty():
				continue
			var want_kind := str(rec.slot)
			for eq in a.equips:
				if eq is Dictionary and str(eq.get("kind", "")) == want_kind:
					eq["runewords"] = [rid]
					eq["runewordName"] = str(rec.name)
					eq["_rw_clean"] = true
					break
			a.refresh_passive()
			if verbose:
				var act := XTianqiRunewords.active_of(a)
				print("    [T675_RW] %d want=%d(%s) active=%s" % [int(a.actor_id), rid, want_kind, str(act.get("name", "NONE"))])
	return super._fight_floor(s, f, ln, sd)
