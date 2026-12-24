extends "res://tests/virtual_player/t687_peak_probe.gd"
## 【cc·T881】普攻等级量数，T687 台（D503 口径：单人、毕业态）：养成、装备、秘籍、武器和木桩都用 T687 的炼狱毕业配装（_lianyu_state），
## 证道配装同种子带一列作参考；七印武器和套装的流派效果照它的木桩关掉；在上面打 10 回合，记每回合伤害（多只木桩合计）。技能都按 10 级。
##   skill 技能流（智能选招）  off 普攻流、LEVEL 关  l10／l13 普攻流、LEVEL 开，普攻 10／13 级（拿 FIST 里的人戴赤铜指虎，其余本人武器；都给词条连击＋悟连击）
##   给了 --weapon：real 换上这把真件（抄本人武器词条）、l10；refined 同一把精铸到满级、l10（不在精铸名单的没有）
## 跑法：godot … res://tests/virtual_player/t881_grad_bench.tscn -- --id=162 --weapon=0 --seed=1 --foes=1 --out=/tmp/x.json（云端量数.py --each id=…）
const AL := preload("res://modes/xiyou/core/tianqi_attack_line.gd")
const BW := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")
const CT := preload("res://tests/virtual_player/c_tier.gd")
const FIST := [171, 85, 106, 109, 159, 162, 165, 20, 29, 42, 43, 60, 74, 83, 87, 89, 90, 156, 122]  # 奈叶（108）能戴，但戴了物攻反超魔攻、普攻转物理，不如自己的法杖
const TURNS := 10
var aid := 0
var weapon := 0
var foe_n := 1
var sd0 := 1
var stripped := false
var only_mode := []  # --only=skill：只跑这几种打法、只跑炼狱配装
var order := []  # 每回合放的招，死了记「倒」
var me := {}


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t881_grad_bench"):
		return
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--id="):
			aid = int(x.substr(5))
		elif x.begins_with("--weapon="):
			weapon = int(x.substr(9))
		elif x.begins_with("--case="):  # 角色_武器[_木桩数]，给 云端量数.py 的 --each 用
			aid = int(x.substr(7).get_slice("_", 0))
			weapon = int(x.substr(7).get_slice("_", 1))
			if x.count("_") > 1:
				foe_n = int(x.get_slice("_", 2))
		elif x.begins_with("--only="):
			only_mode = Array(x.substr(7).split(","))
		elif x.begins_with("--foes="):
			foe_n = int(x.substr(7))
		elif x.begins_with("--seed="):
			sd0 = int(x.substr(7))
		elif x.begins_with("--out="):
			out_path = x.substr(6)
	seed_off = sd0 * 1000
	force_all = true
	noisy = true
	level = D271.floor_level_cap(LIANYU_FLOOR)
	gear_level = level - 1
	fabao_level = FABAO
	_bench.call_deferred()


func _gen(sd: int) -> Callable:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	return func(): return r.randf()


func _set_level(on: bool) -> void:
	AL.LEVEL = on
	XTianqiSkillLevel.ENABLED = on


func _prep(mode: String) -> Array:
	_set_level(mode != "off" and mode != "skill")
	var s := _lianyu_state(aid)
	var a := s.actor(aid)
	a.keep_unequippable = true
	if mode != "skill":
		var own: Dictionary = a.equips[0]
		var affixes: Array = own.get("tianqi_affixes", []).duplicate(true)
		if affixes.is_empty():
			affixes = [{}]
		affixes[0] = {"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}
		if mode in ["real", "refined"]:
			seed(sd0)
			own = XGear.create("weapon", weapon, s)
			s.register_gear(own)
			a.equips[0] = own
			XTianqiAffixRoll.set_affixes(own, affixes)
			if mode == "refined":
				s.gain_item(2530, 999)
				s.gain_item(3411, 99)
				var r := BW.refine(s, a.equips[0], _gen(sd0))
				if r.has("error"):
					print("T881_WARN refine ", r.error)
		elif FIST.has(aid):
			var w := BW.make("zhihu", "seal", s, _gen(sd0))
			s.register_gear(w)
			a.equips[0] = w
		else:
			if AL._d().replace.skills.has(str(a.attack_skill_id())):  # 掷到的武器自己换普攻（取低后不涨）：普攻流不会拿它，去掉那一行、面板不变
				own.note = RegEx.create_from_string("(?i)<Replace Attack:[^>]*>").sub(str(own.get("note", "")), "", true)
				stripped = true
			XTianqiAffixRoll.set_affixes(own, affixes)
		var zq := XZhenqi.data(a)
		zq.daofa = {"lianji": 1}
		zq.daofaStages = {"lianji": 3}
		XZhenqi.learn_key(a, "daofa:lianji")
	for sk in a.skills() + [a.attack_skill(), XDB.rec("Skills", 1), XDB.rec("Skills", 10229)]:
		a.mastery_levels[int(sk.id)] = 10
	if mode == "l13":
		a.mastery_group[1] = [13, 0]
		for x in [1, a.attack_skill_id(), 10229]:
			a.mastery_levels[x] = 13
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return [s, a]


## 同 T445 _lianyu_battle（关七印特效、摘孤世独行、满状态开打），多了 foe_n 只木桩
func _open(s: XState, a: XActor, sd: int) -> XBattleLogic:
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(foe_n), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.enemies = lg.alive(lg.enemies).slice(0, foe_n)
	for e in lg.enemies:
		e.add_param(0, 1.0e10)
		e.param_mark_dirty()
		_pin_def(e)
	var qfx := XTianqiQiyinEffects.effects(lg, a)
	for k in qfx.keys():
		var src := str(qfx[k].get("src", "")) if qfx[k] is Dictionary else ""
		if src.begins_with("mark:") or src.begins_with("true:") or src.begins_with("unique:"):
			qfx.erase(k)
	if a.state_ids.has(1834):
		a.remove_state(1834)
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = a.max_tp()
	return lg


func _fight(mode: String) -> int:
	var p := _prep(mode)
	var a: XActor = p[1]
	var lg := _open(p[0], a, 20261117 + aid + seed_off)
	lg.auto = true
	var foes: Array = lg.enemies.duplicate()
	var total := 0.0
	var casts := {}
	order = []
	for _r in TURNS:
		for e in foes:
			_pin_def(e)
			e.hp = e.mhp
		a.hp = a.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			var cmd: Array = [a.attack_skill(), foes[0]] if u is XActor and mode != "skill" else lg.decide(u)
			var before := 0.0
			for e in foes:
				before += float(e.hp)
			lg.act(u, cmd[0], cmd[1])
			if u is XActor:
				for e in foes:
					before -= float(e.hp)
				total += maxf(0.0, before)
				if cmd[0] is Dictionary:
					casts[str(cmd[0].id)] = int(casts.get(str(cmd[0].id), 0)) + 1
					order.append("%d:%s" % [_r + 1, cmd[0].id])
		if a.is_dead():
			order.append("%d:倒" % (_r + 1))
		if lg.is_over():
			print("T881_WARN over ", aid, " ", mode, " r", _r)
			break
		lg.end_turn()
	lg.end_battle(0)
	me[mode] = {"casts": casts, "order": order, "atk": roundi(a.atk), "mat": roundi(a.mat), "attack": a.attack_skill_id(), "wt": str(a.equips[0].get("name", ""))}
	return roundi(total / TURNS)


func _bench() -> void:
	XMessageBox.auto = true
	XTianqiBase.PHASE4 = true
	XTianqiSkills.MASTERY = true
	XTianqiBrand.ENABLED = true
	XGojo.unlock_override = 1
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + PROBE_ENABLE
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	XTianqiGear.clear_effective_cache()
	var t0 := Time.get_ticks_msec()
	var row := {"id": aid, "w": weapon, "foes": foe_n, "seed": sd0, "dpt": {}}
	var modes := ["skill", "off", "l10", "l13"] if weapon == 0 else ["skill", "l10", "real"] + (["refined"] if BW.refine_price().weapons.any(func(x): return int(x) == weapon) else [])
	if not only_mode.is_empty():
		modes = only_mode
	for b in ([LIANYU, ZHENGDAO] if only_mode.is_empty() else [LIANYU]):  # 判定只看炼狱；证道同种子带一列作参考
		book_build = b
		brand_pct = 100.0 if b == ZHENGDAO else 75.0
		me = {}
		row.dpt[b] = {}
		for mode in modes:
			row.dpt[b][mode] = _fight(mode)
		row["me_" + b] = me
	_set_level(false)
	row.stripped = stripped
	row.invalid = invalid
	row.ms = Time.get_ticks_msec() - t0
	print("T881|", JSON.stringify(row))
	if out_path != "":
		FileAccess.open(out_path, FileAccess.WRITE).store_string(JSON.stringify(row))
	get_tree().quit(1 if invalid else 0)
