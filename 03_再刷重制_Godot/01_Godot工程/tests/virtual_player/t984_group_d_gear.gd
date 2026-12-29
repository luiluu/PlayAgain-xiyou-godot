extends Node
## 【小A·T984】全员重量 · 组 D 台子（武器／装备／书特效超线总账，并入 T933 深渊武器 28 把）。
## 复用 t928_gear_measure / t960_gear_measure / t962_gear_measure 的配装与测算方法，不改游戏逻辑。
## 参数：
##   --suite=abyss28|t928|t941|t943|t946|t960|t962|special（逗号分隔，默认全部）
##   --seed=1 --rounds=6 --limit=0（>0 时每子集只测前 N 条用于本机快速验通） --allow-pre-merge --out=<json>

const PF := preload("res://tests/virtual_player/t984_preflight.gd")
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T928 := preload("res://tests/t928_gear_measure.gd")
const K := preload("res://tests/virtual_player/k_calibrate.gd")

const T928_LIST := ["weapon:1154", "weapon:1155", "weapon:1504", "weapon:1507", "weapon:1510", "weapon:1521", "weapon:1523", "weapon:1077", "weapon:1146"]
const T941_LIST := ["weapon:1539", "weapon:1826", "armor:4369", "armor:3681", "weapon:1847", "weapon:1504", "weapon:1760"]
const T943_LIST := [
	["weapon:1708", 2], ["armor:4321", 2], ["armor:4288", 2], ["armor:4292", 7], ["weapon:1406", 2],
	["weapon:1677", 1], ["weapon:1680", 2], ["weapon:1682", 1], ["weapon:1833", 2], ["weapon:1843", 2], ["armor:4536", 2],
]
const T946_LIST := ["weapon:2001", "weapon:1852", "armor:4320"]
## [标签键, 穿戴件, 对照件, 技能ID, 角色ID, 等级, 基准线]
const T960_LIST := [
	["w1024_s794", ["weapon:1024"], [], 794, 3, 35, 1.15],
	["a1033_s784", ["armor:1033"], [], 784, 43, 40, 1.15],
	["w673_s449", ["weapon:673"], [], 449, 3, 30, 1.15],
	["a241_s275", ["armor:241"], [], 275, 43, 30, 1.15],
	["a484_3664_483_s282", ["armor:484", "armor:3664", "armor:483"], [], 282, 43, 50, 1.15],
	["a1008_s787", ["armor:1008"], [], 787, 43, 40, 1.15],
	["w1100_s939_calamity", ["weapon:1100"], [], 939, 43, 50, 1.15],
]
const T962_LIST := [
	["a506_s459", ["weapon:7", "armor:506"], ["weapon:7"], 459, 20, 30, 1.15],
	["w196_s122", ["weapon:196"], ["weapon:11"], 122, 3, 15, 1.15],
	["a943_944_s786", ["armor:943", "armor:944"], ["armor:943"], 786, 43, 35, 1.15],
	["a488_574_s463", ["weapon:6", "armor:488", "armor:574"], ["weapon:6"], 463, 3, 30, 1.15],
	["a1008_1052_s787", ["armor:1008", "armor:1052"], [], 787, 43, 40, 1.15],
	["a1052_s787", ["armor:1052"], [], 787, 43, 40, 1.15],
	["a1002_1003_s789", ["weapon:10", "armor:1002", "armor:1003"], ["weapon:10"], 789, 20, 35, 1.15],
]

var suites := ["abyss28", "t928", "t941", "t943", "t946", "t960", "t962", "special"]
var seed_num := 1
var rounds := 6
var limit := 0
var allow_pre_merge := false
var out_path := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suite="):
			suites = Array(a.substr(8).split(",", false))
		elif a.begins_with("--seed="):
			seed_num = int(a.substr(7))
		elif a.begins_with("--rounds="):
			rounds = int(a.substr(9))
		elif a.begins_with("--limit="):
			limit = int(a.substr(8))
		elif a == "--allow-pre-merge":
			allow_pre_merge = true
		elif a.begins_with("--out="):
			out_path = a.substr(6)
	_run.call_deferred()


func _prep_actor(s: XState, actor_id: int, lv: int) -> XActor:
	if not s.actors.has(actor_id):
		XTianqi._joining = true
		s.add_actor(actor_id)
		XTianqi._joining = false
	s.battle_slots = [actor_id]
	s.party = [actor_id]
	var a: XActor = s.actor(actor_id)
	a.keep_unequippable = true
	a.change_level(lv)
	a.mastery_levels.clear()
	a.mastery_uses.clear()
	return a


func _plain_copy(it: Dictionary) -> Dictionary:
	var p := it.duplicate(true)
	p["base"] = 0
	p["id"] = 999000 + int(it.get("id", 0)) % 90000
	p["note"] = ""
	p["meta"] = {}
	return p


func _equip_keys(a: XActor, keys: Array, strip_fx := false) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	var slots := a.equip_slots()
	for k in keys:
		var it := T928.item_of(str(k))
		if strip_fx:
			it = _plain_copy(it)
		var placed := false
		for i in slots.size():
			if int(slots[i]) == int(it.get("etypeId", 0)) and a.equips[i] == null:
				a.equips[i] = it
				placed = true
				break
		if not placed:
			for i in slots.size():
				if a.equips[i] == null:
					a.equips[i] = it
					break
	a.param_mark_dirty()
	a.refresh_passive()


## 直伤与持续伤害拆算：直伤在 1000× 血量下防打死，持续伤害（含百分比 DoT）在 1× 原血量下另算 1 轮，避免 1000× 血量污染百分比 DoT（同 T962 R1）
func _fight_dpt(s: XState, a: XActor, sk: Dictionary, troop_id: int, sd: int, n_rounds: int) -> float:
	XEnemy.measure_hp_mult = 1000.0
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg._battle_start_states()
	var alive_e: Array = lg.enemies.filter(func(x): return not x.hidden)
	var t = alive_e[0]
	for e in alive_e:
		e.eva = 0.0
		e.cnt = 0.0
		e.hp = e.mhp
	var direct := 0.0
	for _i in n_rounds:
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 100.0
		a.cooldowns.clear()
		for e in alive_e:
			e.hp = e.mhp
		var use: Dictionary = sk if not sk.is_empty() else a.attack_skill()
		for r in lg.act(a, use, t):
			if r is Dictionary and str(r.get("type", "")) == "hit" and r.get("target") is XEnemy:
				direct += maxf(0.0, float(r.get("hp", 0.0)))
		lg.end_turn()
	lg.end_battle(1)
	# 在 1× 原血量下测单回合 DoT 增量（避免百分比最大生命 DoT 吃 1000× 血量）
	XEnemy.measure_hp_mult = 1.0
	var lg2 := XBattleLogic.new()
	lg2.setup(troop_id, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg2._battle_start_states()
	var alive2: Array = lg2.enemies.filter(func(x): return not x.hidden)
	var t2 = alive2[0]
	for e in alive2:
		e.eva = 0.0
		e.cnt = 0.0
		e.hp = e.mhp
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	lg2.act(a, sk if not sk.is_empty() else a.attack_skill(), t2)
	for e in alive2:
		if e.is_alive():
			e.hp = e.mhp
	var dot := 0.0
	for r in lg2.end_turn():
		if r is Dictionary and str(r.get("type", "")) == "regen" and r.get("target") is XEnemy:
			dot += maxf(0.0, float(r.get("hp", 0.0)))
	lg2.end_battle(1)
	return direct / maxi(1, n_rounds) + dot


func _row(suite_name: String, key: String, on_v: float, off_v: float, cap_line: float, extra := {}) -> Dictionary:
	var ratio := snappedf(on_v / maxf(1.0, off_v), 0.001)
	var over := ratio > cap_line
	var suggest := snappedf(cap_line / maxf(0.001, ratio), 0.001) if over else 1.0
	var r := {
		"suite": suite_name, "key": key, "seed": seed_num,
		"on_val": roundi(on_v), "off_val": roundi(off_v),
		"ratio": ratio, "cap_line": cap_line, "over_line": over, "suggest_mult": suggest,
		"aborted": "", "err": "",
	}
	for k in extra:
		r[k] = extra[k]
	return r


func _slice(arr: Array) -> Array:
	return arr.slice(0, limit) if limit > 0 and arr.size() > limit else arr


func _run_abyss28(kit: Kit) -> Array:
	var out := []
	var aw = JSON.parse_string(FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/abyss_weapons.json"))
	var weapons: Array = _slice(aw.get("weapons", [])) if aw is Dictionary else []
	for w in weapons:
		var wid := int(w.get("id", 0))
		var key := "weapon:%d" % wid
		var s := kit.new_game()
		s.map_id = 4
		var a := _prep_actor(s, int(s.party[0]), 70)
		var it := T928.item_of(key)
		var is_mat := float(it.get("params", [0, 0, 0, 0, 0])[4]) > float(it.get("params", [0, 0, 0, 0, 0])[2])
		var sk: Dictionary = XDB.rec("Skills", 282) if is_mat else {}
		if is_mat and not a.skill_ids.has(282):
			a.learn_skill(282)
		_equip_keys(a, [key])
		var on_v := _fight_dpt(s, a, sk, int(XGuardianRework.TROOPS[17]), 93300 + wid + seed_num, rounds)
		# 无特效白板同面板对照（剥掉 note 特效与 abyss_weapons 绑定）
		var plain_it := it.duplicate(true)
		plain_it["base"] = 0
		plain_it["id"] = 999000 + wid
		plain_it["note"] = ""
		plain_it["meta"] = {}
		a.equips[0] = plain_it
		a.param_mark_dirty()
		a.refresh_passive()
		var off_v := _fight_dpt(s, a, sk, int(XGuardianRework.TROOPS[17]), 93300 + wid + seed_num, rounds)
		out.append(_row("abyss28", key, on_v, off_v, 1.05, {"weapon_id": wid, "mat_mode": is_mat}))
	return out


func _run_gear_plain_list(kit: Kit, suite_name: String, keys: Array, cap_line: float) -> Array:
	var out := []
	for key in _slice(keys):
		var s := kit.new_game()
		s.map_id = 4
		var a := _prep_actor(s, int(s.party[0]), maxi(35, T928.shelf_level(key)))
		var it := T928.item_of(key)
		var is_mat := float(it.get("params", [0, 0, 0, 0, 0])[4]) > float(it.get("params", [0, 0, 0, 0, 0])[2])
		var sk: Dictionary = XDB.rec("Skills", 282) if is_mat else {}
		if is_mat and not a.skill_ids.has(282):
			a.learn_skill(282)
		_equip_keys(a, [key], false)
		var on_v := _fight_dpt(s, a, sk, int(XGuardianRework.TROOPS[17]), 94000 + key.hash() + seed_num, rounds)
		_equip_keys(a, [key], true)
		var off_v := _fight_dpt(s, a, sk, int(XGuardianRework.TROOPS[17]), 94000 + key.hash() + seed_num, rounds)
		out.append(_row(suite_name, key, on_v, off_v, cap_line))
	return out


func _run_t943(kit: Kit) -> Array:
	var out := []
	for item in _slice(T943_LIST):
		var key: String = item[0]
		var elem := int(item[1])
		var s := kit.new_game()
		s.map_id = 4
		var a := _prep_actor(s, int(s.party[0]), maxi(40, T928.shelf_level(key)))
		_equip_keys(a, [key])
		var sk: Dictionary = XDB.rec("Skills", 282).duplicate(true)
		sk.damage.elementId = elem
		XTianqiElements.FOE_STATE_ELEM = false
		var off_v := _fight_dpt(s, a, sk, int(XGuardianRework.TROOPS[17]), 94300 + key.hash() + seed_num, rounds)
		XTianqiElements.FOE_STATE_ELEM = true
		var on_v := _fight_dpt(s, a, sk, int(XGuardianRework.TROOPS[17]), 94300 + key.hash() + seed_num, rounds)
		out.append(_row("t943", key, on_v, off_v, 1.15, {"element": elem}))
	return out


func _run_book_cases(kit: Kit, suite_name: String, list: Array) -> Array:
	var out := []
	for c in _slice(list):
		var key: String = c[0]
		var on_gear: Array = c[1]
		var off_gear: Array = c[2]
		var sid := int(c[3])
		var aid := int(c[4])
		var lv := int(c[5])
		var cap_line := float(c[6])
		var s := kit.new_game()
		s.map_id = 4
		var a := _prep_actor(s, aid, lv)
		if not a.skill_ids.has(sid):
			a.learn_skill(sid)
		var sk := XDB.rec("Skills", sid)
		_equip_keys(a, on_gear)
		var on_1 := _fight_dpt(s, a, sk, 22, 96000 + sid + seed_num, rounds)
		var on_3 := _fight_dpt(s, a, sk, 23, 96000 + sid + seed_num, rounds)
		_equip_keys(a, off_gear)
		var off_1 := _fight_dpt(s, a, sk, 22, 96000 + sid + seed_num, rounds)
		var off_3 := _fight_dpt(s, a, sk, 23, 96000 + sid + seed_num, rounds)
		out.append(_row(suite_name, key + "_1foe", on_1, off_1, cap_line, {"skill": sid, "foes": 1}))
		out.append(_row(suite_name, key + "_3foe", on_3, off_3, cap_line, {"skill": sid, "foes": 3}))
	return out


func _run_special(kit: Kit) -> Array:
	var out := []
	# 1) 红色小药丸（S5094 弯道超车 IV / S5098 遥遥领先 IV 满阶对比）
	for pair in [["pill_wandao_iv", 5094], ["pill_yaoyao_iv", 5098]]:
		var s := kit.new_game()
		s.map_id = 4
		var a := _prep_actor(s, 3, 60)
		var off_v := _fight_dpt(s, a, {}, int(XGuardianRework.TROOPS[17]), 95600 + int(pair[1]) + seed_num, rounds)
		a.learn_skill(int(pair[1]))
		a.param_mark_dirty()
		a.refresh_passive()
		var on_v := _fight_dpt(s, a, {}, int(XGuardianRework.TROOPS[17]), 95600 + int(pair[1]) + seed_num, rounds)
		out.append(_row("special", pair[0], on_v, off_v, 1.15, {"skill": int(pair[1])}))
	# 2) 3684 井中月(挂550混乱剑气) / 1888 蛊毒风暴(挂181蛊毒) 原血量实打每回合真数
	for pair2 in [["skill_3684_dot", 3684], ["skill_1888_dot", 1888]]:
		var s := kit.new_game()
		s.map_id = 4
		var a := _prep_actor(s, 1, 75)
		var sid := int(pair2[1])
		a.learn_skill(sid)
		var on_v := _fight_dpt(s, a, XDB.rec("Skills", sid), int(XGuardianRework.TROOPS[17]), 94600 + sid + seed_num, 2)
		var off_v := _fight_dpt(s, a, {}, int(XGuardianRework.TROOPS[17]), 94600 + sid + seed_num, 2)
		out.append(_row("special", pair2[0], on_v, maxf(1.0, off_v), 1.15, {"skill": sid}))
	# 3) 21 玛莎御风术专属、48 莉娜燃血专属 戴÷不戴
	for pair3 in [["w21_yufeng", 21, "w21"], ["w48_ranxue", 48, "w48"]]:
		var s := kit.new_game()
		s.map_id = 4
		var a := _prep_actor(s, int(pair3[1]), 75)
		var w_it := T928.item_of("weapon:11")
		a.equips[0] = w_it
		XTianqiAffixRoll.set_affixes(w_it, [])
		a.param_mark_dirty()
		a.refresh_passive()
		var off_v := _fight_dpt(s, a, {}, int(XGuardianRework.TROOPS[17]), 91000 + int(pair3[1]) + seed_num, rounds)
		XTianqiAffixRoll.set_affixes(w_it, [{"key": str(pair3[2]), "tier": 4, "grade": "perfect", "extra": {}}])
		a.param_mark_dirty()
		a.refresh_passive()
		var on_v := _fight_dpt(s, a, {}, int(XGuardianRework.TROOPS[17]), 91000 + int(pair3[1]) + seed_num, rounds)
		out.append(_row("special", pair3[0], on_v, maxf(1.0, off_v), 1.15, {"actor": int(pair3[1]), "affix": str(pair3[2])}))
	return out


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var kit := Kit.new("t984_d_%d" % OS.get_process_id())
	var probe_s := kit.new_game()
	XState._become_current(probe_s)
	var pf := PF.enforce(probe_s, allow_pre_merge, "group_d")
	if not bool(pf.ok) and not allow_pre_merge:
		if out_path != "":
			var dir := out_path.get_base_dir()
			if dir != "":
				DirAccess.make_dir_recursive_absolute(dir)
			var fh := FileAccess.open(out_path, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify({"group": "D", "suites": suites, "preflight": pf, "rows": [], "err": "preflight_failed"}, " "))
				fh.close()
		get_tree().quit.call_deferred(2)
		return

	var rows := []
	if suites.has("abyss28"):
		rows.append_array(_run_abyss28(kit))
	if suites.has("t928"):
		rows.append_array(_run_gear_plain_list(kit, "t928", T928_LIST, 1.15))
	if suites.has("t941"):
		rows.append_array(_run_gear_plain_list(kit, "t941", T941_LIST, 1.15))
	if suites.has("t943"):
		rows.append_array(_run_t943(kit))
	if suites.has("t946"):
		rows.append_array(_run_gear_plain_list(kit, "t946", T946_LIST, 1.15))
	if suites.has("t960"):
		rows.append_array(_run_book_cases(kit, "t960", T960_LIST))
	if suites.has("t962"):
		rows.append_array(_run_book_cases(kit, "t962", T962_LIST))
	if suites.has("special"):
		rows.append_array(_run_special(kit))
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify({"group": "D", "suites": suites, "seed": seed_num, "preflight": pf, "pre_merge_missing": pf.get("missing", []), "rows": rows}, " "))
			fh.close()
	print("T984_D_DONE|seed=%d|rows=%d" % [seed_num, rows.size()])
	get_tree().quit.call_deferred(0)
