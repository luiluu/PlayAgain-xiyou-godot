class_name XTianqiBreaker
extends RefCounted
## 【cc·天启篇·未经审查】破印兵器（T773，设计稿 天启篇_专武撤除与替代武器_v0.2 第三节、8.1、卡 C；D339）。只管启封，西游档每个入口第一行就返回。
## 数据 tianqi_data/breaker_weapons.json：加武器只加数据，固有特效从下面这几个 code 里拼；要新 code 才动这个文件。
##
## 装备实例带 breaker: {key, stage}（随实例存档），stage：trial 试锋胚（65 级传说）／seal 破印阶（75 级不朽）。
## 底子照 gear_base.json 的等级×品质公式（XTianqiGear.new_base），随机词条、吸取、重铸、宝珠、异化走现成那几套，这里不另做。
##
## 固有特效 code（同一把重复穿两件只算一份；两阶一样）：
##   attack_times {value}          装备攻次，不自己加：XTianqiLedger.equip_attack_times 汇总封顶
##   turn_hits_skill_dmg {hits, value}  本回合主动出手命中满 hits 段 → 这一次剩下的段或下一次主动技能 ＋value% 进①技能池，用掉为止，不跨回合，每回合一次
##   no_crit                       不暴击（XBattleLogic.item_cri_raw）
##   sure_hit                      伤害招打敌人命中 1、闪避 0（只管命中，照样会被反击反射；不走角色的 sure()、certain_hit）
##   crit_to_dmg {per_crit, value, max}  面板暴击率每 per_crit% → ＋value% 进③伤害加成池，按比例连续算，封顶 max%
##   attack_as_skill               普攻算技能：吃技能伤（词条、七印、号卷），计入 turn_hits_skill_dmg 的「技能」
##   attack_restore {tp, mp_pct}   主动普攻命中敌人后回 TP、最大魔法百分比，每次出手一次

## 开关：false＝特效全不生效、不能升阶（做好的武器照旧能穿）
static var ENABLED := true

const PATH := "res://modes/xiyou/tianqi_data/breaker_weapons.json"
const FIELD := "breaker"
const META := "tq_breaker"
const TRIAL := "trial"
const SEAL := "seal"

static var _data: Dictionary = {}
static var _by_key: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):  # 发行包里没有（没发行的内容，见 发行内容审计.py）
			return {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {}
		_by_key = {}
		for w in _data.get("weapons", []):
			_by_key[str(w.key)] = w
	return _data


static func reload_table() -> void:
	_data = {}
	_by_key = {}


static func on(s = null) -> bool:
	return ENABLED and XTianqi.active(s if s != null else XState.current)


# ---- 认装备 ----

static func weapon(key: String) -> Dictionary:
	data()
	return _by_key.get(key, {})


static func mark_of(e) -> Dictionary:
	var m = e.get(FIELD) if e is Dictionary else null
	return m if m is Dictionary else {}


static func stage_of(e) -> String:
	return str(mark_of(e).get("stage", ""))


## 身上某个固有特效的参数；没有为空。光着手的 178 第 0 格不算（同 XActor.equip_list）
static func fx(a, code: String) -> Dictionary:
	if not a is XActor or not on():
		return {}
	var equips: Array = a.equips
	for i in range(1 if a._cat_bare else 0, equips.size()):
		var e = equips[i]
		if e is Dictionary and e.has(FIELD):
			for f in weapon(str(mark_of(e).get("key", ""))).get("effects", []):
				if str(f.code) == code:
					return f
	return {}


static func has(a, code: String) -> bool:
	return not fx(a, code).is_empty()


# ---- 做一把、升阶 ----

## 做一把（没进背包）。rng 给词条用，缺省走 XTianqiAffixRoll 的存档派生流
static func make(key: String, stage: String, s: XState, rng := Callable()) -> Dictionary:
	var w := weapon(key)
	if w.is_empty() or not on(s) or not data().get("stages", {}).has(stage):
		return {}
	var item := XGear.template("weapon", int(w.base_id))
	if item.is_empty():
		return {}
	item.params = [0, 0, 0, 0, 0, 0, 0, 0]
	item.traits = [{"code": XBattler.TRAIT_ATTACK_ELEMENT, "dataId": int(w.get("element", 1)), "value": 0}]
	item.note = ""
	item.price = 0
	item.erase("yep")
	var eq: Dictionary = item.get("equipment", {}).duplicate(true)
	eq["affixes"] = []
	eq["suits"] = []
	eq["requirements"] = {}
	item["equipment"] = eq
	item.wtypeId = int(w.wtype)
	item.etypeId = 1
	item.meta = {}
	item[FIELD] = {"key": key, "stage": stage}
	_dress(item, w, stage)
	item.baseName = str(item.name)
	XTianqiAffixRoll.apply(item, s, rng)
	return item


static func _stage_name(w: Dictionary, stage: String) -> String:
	return str(data().stages[stage].get("prefix", "")) + str(w.name)


## 按阶写等级、品质、名字、固有特效说明（词条行由 XTianqiAffixRoll.set_affixes 拼在后面）
static func _dress(item: Dictionary, w: Dictionary, stage: String) -> void:
	var st: Dictionary = data().stages[stage]
	item.meta["req_level"] = str(int(st.level))
	item.meta["quality"] = str(int(st.quality))
	item.name = _stage_name(w, stage)
	item.description = str(w.get("desc", ""))
	if item.has("tianqi_desc_base"):
		item["tianqi_desc_base"] = item.description


## 身上穿着它的人；没人穿为 null
static func wearer(s: XState, item: Dictionary):
	for a in s.members():
		if a.raw_equip_list().any(func(e): return is_same(e, item)):
			return a
	return null


static func upgrade_price() -> Dictionary:
	return data().get("upgrade", {})


## 现在能不能升阶；能＝""
static func upgrade_error(s: XState, item: Dictionary) -> String:
	if not on(s):
		return "现在不能升阶"
	var w := weapon(str(mark_of(item).get("key", "")))
	if w.is_empty() or stage_of(item) != TRIAL:
		return "只有试锋胚能升阶"
	var who = wearer(s, item)
	if who == null and not XAlienation._has(s.gear, item):
		return "这把不在背包里，也没人穿着"
	if who != null and int(who.level) < int(data().stages[SEAL].level):
		return "穿着它的人不到 %d 级，先卸下来" % int(data().stages[SEAL].level)
	var price := upgrade_price()
	if int(s.gold) < int(price.get("gold", 0)):
		return "%s不足（要 %d）" % [str(XDB.system().get("currencyUnit", "精魂")), int(price.gold)]
	for m in price.get("items", []):
		if s.item_count(int(m.id)) < int(m.count):
			return "%s不足（要 %d）" % [str(XDB.rec("Items", int(m.id)).get("name", "材料")), int(m.count)]
	return ""


## 试锋胚 → 破印阶，原地升：同一个实例，已有词条（含吸取的）、宝珠、镶嵌、异化都不动，等级品质换成破印阶，词条补到破印阶的条数。
## rng 返回 [0,1)，缺省按存档和这件装备派生（读档不能重掷）。返回 {ok: 新补的词条列表} 或 {error}
static func upgrade(s: XState, item: Dictionary, rng := Callable()) -> Dictionary:
	var err := upgrade_error(s, item)
	if err != "":
		return {"error": err}
	if not rng.is_valid():
		rng = XTianqiRandom.item_roll(s, item, "breaker_up")
	var price := upgrade_price()
	s.gain_gold(-int(price.get("gold", 0)))
	for m in price.get("items", []):
		s.gain_item(int(m.id), -int(m.count))
	var w := weapon(str(item[FIELD].key))
	var old := _stage_name(w, TRIAL)
	var shown := str(item.name)
	item[FIELD]["stage"] = SEAL
	_dress(item, w, SEAL)
	if shown != old and shown.contains(old):  # 名字上挂着的异化前缀、强化后缀留着
		item.name = shown.replace(old, _stage_name(w, SEAL))
	item.baseName = str(item.get("baseName", "")).replace(old, _stage_name(w, SEAL))
	var list: Array = (item.get("tianqi_affixes", []) as Array).duplicate(true)
	var added := XTianqiAffixRoll.fill(item, list, XTianqiAffixRoll._difficulty(s), rng)
	XTianqiAffixRoll.set_affixes(item, list)
	for a in s.members():
		a.param_mark_dirty()
		a.refresh_passive()
	return {"ok": added}


# ---- 战斗：本场数据（挂在 logic 上，收场清）----

static func _store(logic) -> Dictionary:
	if not logic.has_meta(META):
		logic.set_meta(META, {"units": {}, "frames": []})
	return logic.get_meta(META)


## 本回合的攒段记录，换回合自动重来：{turn, hits 命中段数, armed 攒满了, spent 用掉了}
static func _unit(logic, a) -> Dictionary:
	var units: Dictionary = _store(logic).units
	var u: Dictionary = units.get(a, {})
	if u.is_empty() or int(u.turn) != int(logic.turn):
		u = {"turn": int(logic.turn), "hits": 0, "armed": false, "spent": false}
		units[a] = u
	return u


## act 开头：记下主动出手的这一招（同 XTianqiQiling 的 main：反击、派生、再释放、追加释放都不是主动出手）
static func act_begin(logic, u, skill) -> void:
	if on(logic.state):
		_store(logic).frames.append({"u": u, "skill": skill, "main": true, "restored": false, "boosted": false})


## 主动那一招执行完：之后的派生、追加不算主动
static func main_end(logic) -> void:
	if not logic.has_meta(META):
		return
	var frames: Array = _store(logic).frames
	if not frames.is_empty():
		frames[-1].main = false


static func act_end(logic) -> void:
	if not logic.has_meta(META) or _store(logic).frames.is_empty():
		return
	var f: Dictionary = _store(logic).frames.pop_back()
	if bool(f.boosted):
		_unit(logic, f.u).spent = true


static func finish(logic) -> void:
	if logic != null and logic.has_meta(META):
		logic.remove_meta(META)


## 这一段是不是 u 主动出手的那一招；是返回行动帧，不是返回空
static func _main_frame(logic, u, skill: Dictionary) -> Dictionary:
	if not logic.has_meta(META):
		return {}
	var frames: Array = _store(logic).frames
	if frames.is_empty():
		return {}
	var f: Dictionary = frames[-1]
	if not bool(f.main) or not is_same(f.u, u) or not f.skill is Dictionary or XTianqiQiyinEffects.in_derived(logic) or XTianqiWeaponRework.deriving:
		return {}
	return f if int(f.skill.get("id", -1)) == int(skill.get("id", 0)) else {}


## XBattleLogic.apply 开头：这一次结算是不是主动那一招直接打在目标上的。溅射、扩散、再释放、反击、派生都不是；
## 指虎的「普攻算技能」和斩风的攒段、增伤都认它。null＝不归这里管（西游档、开关关着）
static func hit_direct(logic, u, skill: Dictionary, t):
	if not on(logic.state):
		return null
	return logic._hit_direct == null and is_same(t, logic._direct_target) and not XLiuying.sub and XTianqiSkills.counter_depth == 0 \
		and not XTianqiWeakAffix.in_derived(logic) and not _main_frame(logic, u, skill).is_empty()


## 这一下是不是 a 主动出手：结算里看直接命中；不在结算里、也没人在行动＝估伤预演，按他下一招算
static func own_strike(a, item: Dictionary) -> bool:
	var logic = XAlienBattle.active_logic()
	if logic == null:
		return true
	if logic._hit_direct != null:
		return logic._hit_direct
	return not logic.has_meta(META) or _store(logic).frames.is_empty() or not _main_frame(logic, a, item).is_empty()


## 这一下普攻算技能（赤铜指虎；只认主动出手）
static func attack_as_skill(a, item: Dictionary) -> bool:
	return has(a, "attack_as_skill") and own_strike(a, item)


## 这招算不算「技能」：普攻不算，attack_as_skill 的算
static func is_skill(a, item: Dictionary) -> bool:
	return not a.is_attack(item) or attack_as_skill(a, item)


# ---- 战斗：挂点 ----

## XBattleLogic.item_cri_raw：带禁暴的人不暴击
static func no_crit(logic, u) -> bool:
	return on(logic.state) and has(u, "no_crit")


## XBattleLogic.item_hit／item_eva：伤害招打敌人必中
static func sure_hit(logic, u, skill: Dictionary, t) -> bool:
	return u is XActor and t is XEnemy and on(logic.state) and int(skill.get("damage", {}).get("type", 0)) in [1, 2, 5, 6] and has(u, "sure_hit")


## 禁暴换来的伤害（0.25＝+25%），没有为 0
static func crit_bonus(a) -> float:
	var f := fx(a, "crit_to_dmg")
	if f.is_empty():
		return 0.0
	return minf(float(f.max), maxf(0.0, float(a.cri)) * 100.0 / float(f.per_crit) * float(f.value)) / 100.0


## 伤害钩子（XActorDamageHooks.module_parts）：两条都是往现成的池里加，不开新乘区
static func damage_ops(item: Dictionary, a, b) -> Array:
	if not (a is XActor) or not (b is XEnemy) or not on() or not int(item.get("damage", {}).get("type", 0)) in [1, 5]:
		return []
	var ops := []
	var add := crit_bonus(a)
	if add > 0.0:
		ops.append({"op": "add", "field": "finalAdd", "value": add})
	var f := fx(a, "turn_hits_skill_dmg")
	if not f.is_empty() and _boosts(a, item):
		ops.append({"op": "add", "field": "normalAdd", "value": float(f.value) / 100.0})
	return ops


## 攒满了、没用掉，这一段又是主动的技能（不在行动里＝估伤预演，按下一招算）
static func _boosts(a, item: Dictionary) -> bool:
	var logic = XAlienBattle.active_logic()
	if logic == null or not logic.has_meta(META):
		return false
	var un := _unit(logic, a)
	if not bool(un.armed) or bool(un.spent) or not is_skill(a, item):
		return false
	return own_strike(a, item)


## XBattleLogic.apply 收尾：一段打完
static func after_apply(logic, u, skill: Dictionary, t, r: Dictionary) -> void:
	if not (u is XActor) or not (t is XEnemy) or not on(logic.state) or bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	if not int(skill.get("damage", {}).get("type", 0)) in [1, 5] or logic._hit_direct == false:
		return
	var f := _main_frame(logic, u, skill)
	if f.is_empty():
		return
	var combo := fx(u, "turn_hits_skill_dmg")
	if not combo.is_empty():
		var un := _unit(logic, u)
		if bool(un.armed):
			if is_skill(u, skill):
				f.boosted = true  # 这一段吃到了，行动收尾算用掉
		else:
			un.hits = int(un.hits) + 1
			un.armed = int(un.hits) >= int(combo.hits)
	if not bool(f.restored):
		var rs := fx(u, "attack_restore")
		if not rs.is_empty() and u.is_attack(skill):
			f.restored = true
			u.tp = minf(u.max_tp(), u.tp + float(rs.tp))
			u.mp = minf(u.mmp, u.mp + floorf(u.mmp * float(rs.mp_pct) / 100.0))
