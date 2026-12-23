extends "res://tests/virtual_player/t874_attack_gear_bench.gd"
## 【cc·T881】普攻等级量数：台同 T874（证道、75 级、31 层中位装备、钉住防御的木桩、10 回合），伤害是全部木桩合计、每回合。技能都按 10 级。
##   skill 技能流（本人武器）   off 普攻流、LEVEL 关（现在）   l10／l13 普攻流、LEVEL 开，普攻 10／13 级（拿 --fist 里的人戴赤铜指虎，其余本人武器＋词条连击）
##   给了 --weapon：real 换上这把真件、l10；refined 同一把精铸到 75 级、l10（不在精铸名单的没有）
## 跑法：godot … res://tests/virtual_player/t881_attack_level_bench.tscn -- --id=162 --weapon=0 --seed=1 --out=/tmp/x.json（云端量数.py --each id=…）
const FIST := [171, 85, 106, 109, 159, 162, 165, 20, 29, 42, 43, 60, 74, 83, 87, 89, 90, 156, 122, 108]
var out_path := ""
var sd0 := 0
var stripped := false


func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--id="):
			ids = [int(x.substr(5))]
		elif x.begins_with("--seed="):
			sd0 = int(x.substr(7))
		elif x.begins_with("--out="):
			out_path = x.substr(6)
	super()


func _t874(on: bool) -> void:
	super(on)


func _set_level(on: bool) -> void:
	AL.LEVEL = on
	XTianqiSkillLevel.ENABLED = on


func _prep(id: int, gear: Dictionary, mode: String, sd: int) -> Array:
	_set_level(mode != "off" and mode != "skill")
	var p: Array = super(id, gear, "skill" if mode == "skill" else "new" if mode in ["real", "refined"] else "plain", sd)
	var s: XState = p[0]
	var a: XActor = p[1]
	if mode in ["off", "l10", "l13"] and FIST.has(id):
		var w := B.make("zhihu", "seal", s, _rng(sd))
		s.register_gear(w)
		a.equips[0] = w
	elif mode in ["off", "l10", "l13"] and a.equips[0] is Dictionary and AL._d().replace.skills.has(str(a.attack_skill_id())):
		# 掷到的中位武器自己换普攻（取低后不涨）：普攻流不会拿它，去掉那一行、面板不变
		a.equips[0].note = RegEx.create_from_string("(?i)<Replace Attack:[^>]*>").sub(str(a.equips[0].get("note", "")), "", true)
		stripped = true
	elif mode == "refined":
		s.gain_item(2530, 999)
		s.gain_item(3411, 99)
		var r := B.refine(s, a.equips[0], _rng(sd))
		if r.has("error"):
			print("T881_WARN refine ", r.error)
	for sk in a.skills() + [a.attack_skill(), XDB.rec("Skills", 1), XDB.rec("Skills", 10229)]:
		a.mastery_levels[int(sk.id)] = 10
	if mode == "l13":
		a.mastery_group[1] = [13, 0]
		for x in [1, a.attack_skill_id(), 10229]:
			a.mastery_levels[x] = 13
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return p


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1
	var id := int(ids[0])
	var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
	for r in gear[id]:
		r.slot = int(r.slot)
	var row := {"id": id, "w": weapon, "seed": sd0, "dpt": {}}
	var t0 := Time.get_ticks_msec()
	var modes := ["skill", "off", "l10", "l13"] if weapon == 0 else ["skill", "l10", "real"] + (["refined"] if B.refine_price().weapons.any(func(x): return int(x) == weapon) else [])
	for n in [1, 3]:
		foe_n = n
		for mode in modes:
			row.dpt["%s_%d" % [mode, n]] = _shot2(id, gear, mode, 8740 + sd0 * 101)
	var pa: XActor = _prep(id, gear, "l10", 8740)[1]
	row.me = {"atk": roundi(pa.atk), "mat": roundi(pa.mat), "attack": pa.attack_skill_id(), "elem": AL.main_element(pa), "stripped": stripped, "mag": pa.attack_skill().has(AL.MAG_KEY), "lv": AL.attack_level(pa, pa.attack_skill())}
	_set_level(false)
	row.ms = Time.get_ticks_msec() - t0
	print("T881|", JSON.stringify(row))
	if out_path != "":
		FileAccess.open(out_path, FileAccess.WRITE).store_string(JSON.stringify(row))
	get_tree().quit()
