extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T680】符文之语招牌四批（2L～2O）T438 D271 基准队同种子消融对照（3 种子，回合中位数＋胜率＋三态判剔除事件中止场）。
## 队伍四名出战成员分别配备 2L／2M／2N／2O 四个批次的各 1 条招牌（全开 vs 全关招牌[仅 2K] vs 逐批关 2L／2M／2N／2O）：
##   位 0（2L）：坦克→187 庇护者（sanctuary），否则 140 战争呐喊（warcry）
##   位 1（2M）：有治疗招→169 治疗之神（divine_heal），否则 119 冻血（frost_blood）
##   位 2（2N）：163 祭礼（ritual）
##   位 3（2O）：106 丹书铁券（iron_oath，每场全队 1 次免死；若为 3 人队则位 0 留 2L、位 1 2M、位 2 2O）
##   其余出战位（若 >4）：177 疾风骤雨（chain_hit，2O）
## 参数：--ablation=all_on|sig_off|no_2l|no_2m|no_2n|no_2o
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑必带 --audio-driver Dummy。

var _ablation := "all_on"
var _role_map := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ablation="):
			_ablation = a.substr(11)
	var bl_path := "res://modes/xiyou/tianqi_data/base_line.json"
	if FileAccess.file_exists(bl_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(bl_path))
		if parsed is Dictionary:
			for k in parsed.get("actors", {}):
				_role_map[int(k)] = str((parsed.actors[k] as Dictionary).get("role", "输出"))
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiRunewords.STONE_TRANSITION = true
	XTianqiRunewordSigs.ENABLED = (_ablation != "sig_off")
	XTianqiRunewordSigs.BATCH_2L = (_ablation != "sig_off" and _ablation != "no_2l")
	XTianqiRunewordSigs.BATCH_2M = (_ablation != "sig_off" and _ablation != "no_2m")
	XTianqiRunewordSigs.BATCH_2N = (_ablation != "sig_off" and _ablation != "no_2n")
	XTianqiRunewordSigs.BATCH_2O = (_ablation != "sig_off" and _ablation != "no_2o")
	print("T680_ABLATION|mode=%s|en=%s|2L=%s|2M=%s|2N=%s|2O=%s" % [
		_ablation, str(XTianqiRunewordSigs.ENABLED), str(XTianqiRunewordSigs.BATCH_2L),
		str(XTianqiRunewordSigs.BATCH_2M), str(XTianqiRunewordSigs.BATCH_2N), str(XTianqiRunewordSigs.BATCH_2O)])
	super._ready()


func _has_heal_skill(a: XActor) -> bool:
	for sid in a.skill_ids:
		var sk := XDB.rec("Skills", int(sid))
		if int((sk.get("damage", {}) as Dictionary).get("type", 0)) == 3:
			return true
	return false


func _pick_slot_rw(a: XActor, slot_idx: int) -> int:
	var role := str(_role_map.get(int(a.actor_id), "输出"))
	match slot_idx:
		0:
			return 187 if role == "坦克" else 140  # 2L：庇护者 / 战争呐喊
		1:
			return 169 if _has_heal_skill(a) else 119  # 2M：治疗之神 / 冻血
		2:
			return 163  # 2N：祭礼
		3:
			return 106  # 2O：丹书铁券（免死每场全队 1 次）
		_:
			return 177  # 2O：疾风骤雨（连携）


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	var members := s.battle_members()
	for idx in members.size():
		var a: XActor = members[idx]
		var rid := _pick_slot_rw(a, idx)
		var rec := XTianqiRunewords.recipe_by_id(rid)
		if rec.is_empty():
			continue
		var want_kind := str(rec.slot)
		var placed := false
		for eq in a.equips:
			if eq is Dictionary and str(eq.get("kind", "")) == want_kind:
				eq["runewords"] = [rid]
				eq["runewordName"] = str(rec.name)
				eq["_rw_clean"] = true
				placed = true
				break
		if not placed:
			# 若缺少对应部位则退选同批次另一部位（如武器位装 140/119/163/106）
			var fallback_id: int = [140, 119, 163, 106][mini(idx, 3)]
			var frec := XTianqiRunewords.recipe_by_id(fallback_id)
			for eq in a.equips:
				if eq is Dictionary and str(eq.get("kind", "")) == str(frec.slot):
					eq["runewords"] = [fallback_id]
					eq["runewordName"] = str(frec.name)
					eq["_rw_clean"] = true
					break
		a.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
		a.refresh_passive()
	return super._fight_floor(s, f, ln, sd)
