extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T536】元素抗性矩阵量数（预算稿 v0.16 六.5「元素抗性两路」、附表一「新·总账改造」抗性矩阵行）：在 T438 D271 脚手架上跑，
## 只测不改游戏本体与数值表。每场多记一栏 taken：敌人打我方（XBattleLogic._damage_value，HP 伤害／吸取）按命中那一系合计的实承，
## 系＝伤害明细 best_row.element（DECK 下物理招映射成 0＝无属性）。另记 taken_raw：同一笔除以那一系的抗性有效度（≈没有抗性时该吃多少）。
## 多三个参数（不给＝基线：不动装备，只记账）：
##   --relem=<属性号>   被测的那一系（2 火 3 冰 4 地 5 雷 6 自然 7 奥术 8 神圣 9 黑暗 14 水 15 风）
##   --rand=0|1          随机词条那一路：0＝清掉全队这一系的 element_resist 词条；1＝清掉后给每人一条直给 40（封顶 −40%）
##   --fixed=0|1         固定词条那一路：0＝清掉全队装备上这一系 <1 的属性有效度特性（含整系免疫）；1＝清掉后给每人一件防具加 0.70（封顶 −30%）
## 每场开打前打一行 T536_RATE|模板|层|线|种子|角色号|系|element_rate|随机词条乘数，用来核注入真的生效。
## 其余参数同 t438_d271_benchmark.gd。不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑务必带 --audio-driver Dummy、临时 HOME。

var relem := 0
var rand_on := -1
var fixed_on := -1
var horsemen_elem := 1
var horsemen_calib_100 := 0
var _cur_tpl := ""


class RecLogic extends "res://tests/virtual_player/vp_battle_logic.gd":
	var taken := {}
	var taken_raw := {}
	var hits := 0
	var hp_lost := 0.0  # 全部掉血（近似）：每次行动／回合开始／回合末前后我方逐人 HP 下降之和（同一步里先回后扣会少算）
	var _last_row := {}

	func _snap() -> Array:
		return actors.map(func(a): return float(a.hp))

	func _diff(before: Array) -> void:
		for i in mini(before.size(), actors.size()):
			hp_lost += maxf(0.0, float(before[i]) - float(actors[i].hp))

	func start_turn() -> void:
		var b := _snap()
		super()
		_diff(b)

	func act(u: XBattler, skill, target) -> Array:
		var b := _snap()
		var out := super(u, skill, target)
		_diff(b)
		return out

	func end_turn() -> Array:
		var b := _snap()
		var out := super()
		_diff(b)
		return out

	func _calculate_damage(u: XBattler, skill: Dictionary, t: XBattler, critical: bool) -> Dictionary:
		var calc := super(u, skill, t, critical)
		_last_row = calc.get("breakdown", {}).get("row", {}) if calc.get("breakdown") is Dictionary else {}
		return calc

	## 骑士／影子／援军／小怪（XTianqiHorsemen._strike）：T692 补元素后按 skill.damage.elementId 记入对应系（未带元素或关开关仍记 "h0"）
	func horseman_strike(u: XBattler, t: XBattler, skill: Dictionary, value: float, critical: bool, cast := {}) -> Dictionary:
		if cast.is_empty() and u is XEnemy and t is XActor and value > 0.0:  # 带 cast 的走下面 _damage_value 记（T1031）
			var elem := int(skill.get("damage", {}).get("elementId", 0)) if XTianqiHorsemen.SKILL_ELEMENTS else 0
			if elem > 0:
				var ek := str(elem)
				taken[ek] = float(taken.get(ek, 0.0)) + value
				var r := absf(XTianqiHorsemen.strike_element_rate(t, elem, state))
				taken_raw[ek] = float(taken_raw.get(ek, 0.0)) + (value / r if r > 0.0 else value)
			else:
				taken["h0"] = float(taken.get("h0", 0.0)) + value
				taken_raw["h0"] = float(taken_raw.get("h0", 0.0)) + value
			hits += 1
		return super(u, t, skill, value, critical, cast)

	func _damage_value(u: XBattler, skill: Dictionary, t: XBattler, critical: bool, push := false) -> float:
		_last_row = {}
		var v := super(u, skill, t, critical, push)
		if u is XEnemy and t is XActor and v > 0.0 and int(skill.get("damage", {}).get("type", 0)) in [1, 5]:
			var e := str(int(_last_row.get("element", -1))) if not _last_row.is_empty() else "na"
			taken[e] = float(taken.get(e, 0.0)) + v
			var r := absf(float(_last_row.get("resistance", 1.0)))
			taken_raw[e] = float(taken_raw.get(e, 0.0)) + (v / r if r > 0.0 else v)
			hits += 1
		return v


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relem="):
			relem = int(a.substr(8))
		elif a.begins_with("--rand="):
			rand_on = int(a.substr(7))
		elif a.begins_with("--fixed="):
			fixed_on = int(a.substr(8))
		elif a.begins_with("--horsemen-elem="):
			horsemen_elem = int(a.substr(16))
		elif a.begins_with("--horsemen-calib-100="):
			horsemen_calib_100 = int(a.substr(21))
	if horsemen_elem == 0:
		XTianqiHorsemen.SKILL_ELEMENTS = false
	if horsemen_calib_100 == 1:
		var ec = XTianqiHorsemen.data().get("elem_calib_pct", {})
		if ec is Dictionary:
			for mk in ec.keys():
				if ec[mk] is Dictionary:
					for lk in (ec[mk] as Dictionary).keys():
						(ec[mk] as Dictionary)[lk] = 100
	print("T536_BENCH|relem=%d|rand=%d|fixed=%d|helem=%d|hcalib100=%d" % [relem, rand_on, fixed_on, horsemen_elem, horsemen_calib_100])
	super._ready()


func _build_state(tpl: String, diff: String, tinfo: Dictionary, f: int, lv: int, ln: String, sd: int) -> Dictionary:
	_cur_tpl = tpl
	return super._build_state(tpl, diff, tinfo, f, lv, ln, sd)


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	if relem > 0:
		for a in s.battle_members():
			_inject(a)
			var rm := XTianqiAffixBattle.element_resist_mult(a, relem)
			print("T536_RATE|%s|%d|%s|%d|%d|%d|%.4f|%.4f" % [_cur_tpl, f, ln, sd, int(a.actor_id), relem, a.element_rate(relem), rm])
	var logic := RecLogic.new()
	var rec := _fight_d271_floor(s, f, ln, sd, logic)
	rec["taken"] = logic.taken
	rec["taken_raw"] = logic.taken_raw
	rec["hits"] = logic.hits
	rec["hp_lost"] = logic.hp_lost
	rec["relem"] = relem
	rec["rand"] = rand_on
	rec["fixed"] = fixed_on
	return rec


func _inject(a: XActor) -> void:
	var key := XTianqiAffixBattle.element_key(relem)
	var armor_idx := -1
	for i in a.equips.size():
		var e = a.equips[i]
		if not (e is Dictionary) or e.is_empty():
			continue
		var c: Dictionary = e.duplicate(true)
		if rand_on >= 0 and key != "":
			if c.get("tianqi_affixes") is Array:
				c.tianqi_affixes = (c.tianqi_affixes as Array).filter(func(x): return not _is_resist(x, key))
			if c.get("qiyin") is Dictionary and c.qiyin.get("affixes") is Array:
				c.qiyin.affixes = (c.qiyin.affixes as Array).filter(func(x): return not _is_resist(x, key))
		if fixed_on >= 0 and c.get("traits") is Array:
			c.traits = (c.traits as Array).filter(func(t): return not (t is Dictionary and int(t.get("code", 0)) == XBattler.TRAIT_ELEMENT_RATE and int(t.get("dataId", 0)) == relem and float(t.get("value", 1.0)) < 1.0))
		if armor_idx < 0 and str(c.get("kind", "")) == "armor":
			armor_idx = i
		a.equips[i] = c
	if armor_idx < 0:
		for i in a.equips.size():
			if a.equips[i] is Dictionary and not a.equips[i].is_empty():
				armor_idx = i
				break
	if armor_idx >= 0:
		var t: Dictionary = a.equips[armor_idx]
		if rand_on == 1 and key != "":
			var lst: Array = t.get("tianqi_affixes", []) if t.get("tianqi_affixes") is Array else []
			lst.append({"key": "element_resist", "tier": 4, "grade": "perfect", "value": 40, "extra": {"element": key}})
			t["tianqi_affixes"] = lst
		if fixed_on == 1 and str(t.get("kind", "")) in ["weapon", "armor"]:
			var tr: Array = t.get("traits", []) if t.get("traits") is Array else []
			tr.append({"code": XBattler.TRAIT_ELEMENT_RATE, "dataId": relem, "value": 0.7})
			t["traits"] = tr
	a.refresh_passive()


static func _is_resist(x, key: String) -> bool:
	return x is Dictionary and str(x.get("key", "")) == "element_resist" and x.get("extra") is Dictionary and str(x.extra.get("element", "")) == key
