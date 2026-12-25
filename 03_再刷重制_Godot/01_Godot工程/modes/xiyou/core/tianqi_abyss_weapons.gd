class_name XTianqiAbyssWeapons
extends RefCounted
## 【cc·天启篇·未经审查】启封深渊新武器（T931）。只管启封，西游档每个入口第一行就返回。
## 数据 tianqi_data/abyss_weapons.json：每把一行，号在原表之外（8301 起），记录由 new_rec 现做，generated/ 的原表不动。
## 底子走 gear_base.json 的等级×品质（XTianqiGear.new_base）；普通加成写成现成标签和特性，照常归固定词条那条线封顶。

## 开关：false＝表外武器的特效全不生效、货架和掉落里也没有（已经拿到手的照旧能穿、能读档）
static var ENABLED := true

const PATH := "res://modes/xiyou/tianqi_data/abyss_weapons.json"
const META := "tq_abyss_weapon"
const ELEMENTS := {1: "物理", 2: "火焰", 3: "寒冰", 4: "大地", 5: "雷电", 6: "自然", 7: "奥术", 8: "神圣", 9: "黑暗"}
const TRAIT_XPARAM := 22
const TRAIT_PARAM := 21
const HEAL_ELEMENT := 10

static var _data: Dictionary = {}
static var _by_id: Dictionary = {}
static var _recs: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):  # 发行包里没有
			return {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {}
		_by_id = {}
		for w in _data.get("weapons", []):
			_by_id[int(w.id)] = w
	return _data


static func reload_table() -> void:
	_data = {}
	_by_id = {}
	_recs = {}


static func on(s = null) -> bool:
	return ENABLED and XTianqi.active(s if s != null else XState.current)


static func row(id: int) -> Dictionary:
	data()
	return _by_id.get(id, {})


static func ids() -> Array:
	data()
	return _by_id.keys()


## 货架写在这张图的（XTianqiAbyss.route 接在原名单后面）；开关关着没有
static func shelf_ids(map_id: int) -> Array:
	data()
	return _by_id.keys().filter(func(id): return int(_by_id[id].shelf) == map_id) if ENABLED else []


## 掉落行里的这件（"weapon:编号"）是表外武器、开关又关着：这一行不加
static func source_off(key: String) -> bool:
	return not ENABLED and key.begins_with("weapon:") and not row(int(key.get_slice(":", 1))).is_empty()


# ---- 表外武器记录 ----

## 记录不看 ENABLED：关掉只停特效和来源，手上的武器还认得
static func has_new(table_name: String, id: int) -> bool:
	return table_name == "Weapons" and XTianqi.active(XState.current) and not row(id).is_empty()


static func new_rec(id: int, base_table: Array) -> Dictionary:
	if not _recs.has(id):
		_recs[id] = _make_rec(row(id), base_table[int(row(id).template)])
	return _recs[id]


static func _make_rec(w: Dictionary, tpl: Dictionary) -> Dictionary:
	var out := tpl.duplicate(true)
	var d := data()
	var level := int(d.level)
	out.id = int(w.id)
	out.name = str(w.name)
	out.iconIndex = int(w.icon)
	out.wtypeId = int(w.wtype)
	out.etypeId = 1
	out.price = 10000
	out.description = str(tpl.get("description", "")).get_slice("\n", 0)
	if (tpl.get("traits", []) as Array).any(func(t): return int(t.code) == 54) and not str(out.description).contains("(双手)"):
		out.description += "(双手)"  # 1657 是双手，原表首行漏写
	# 主攻只给一边（new_base 看哪边大）；敏捷、幸运同同类武器，按副属性留一小份
	var params := [0, 0, 0, 0, 0, 0, int(d.agi), int(d.luk)]
	params[2 if str(w.main) == "atk" else 4] = int(d.attack)
	out.params = params
	out.equipment.suits = []
	var elems: Array = w.elements
	var hc := float(w.hit_crit_pct) / 100.0
	var traits := [{"code": XBattler.TRAIT_ATTACK_ELEMENT, "dataId": int(elems[0]) if not elems.is_empty() else 1, "value": 0},
		{"code": TRAIT_XPARAM, "dataId": 0, "value": hc}, {"code": TRAIT_XPARAM, "dataId": 2, "value": hc}]
	if w.has("mhp_pct"):
		traits.append({"code": TRAIT_PARAM, "dataId": 0, "value": 1.0 + float(w.mhp_pct) / 100.0})
	traits.append_array((tpl.get("traits", []) as Array).filter(func(t): return int(t.code) == 54).map(func(t): return t.duplicate()))  # 双手武器不能带副手，同同类
	out.traits = traits
	var note := "<dh:183>\n<PushDct>\n<req_level:%d>\n<Random Variance: %d>\n<Variable 201 sell Price: 1>\n<quality:%d>\n<ici:9>" % [
		level, int(tpl.get("equipment", {}).get("variance", 0)), int(d.quality)]
	for e in elems:
		note += "\n<Element Amplify %d: +%d%%>" % [int(e), int(w.element_pct)]
	if w.has("heal_pct"):
		note += "\n<Element Amplify %d: +%d%%>" % [HEAL_ELEMENT, int(w.heal_pct)]
	if w.has("skill_pct"):
		for k in ["A", "B", "C"]:
			note += "\n<SkillTypesDvup%s: %d%%>" % [k, int(w.skill_pct)]
	if w.has("crit_dmg_pct"):
		note += "\n<passiveCrHarmRi:%d>" % int(w.crit_dmg_pct)
	note += "\n<pos=APs text=等级需求:%d size=18 color=rgba(255,255,255,1) line=false align=0>" % level
	for line in card_lines(w):
		note += "\n<pos=APs text=%s size=18 color=rgba(255,255,255,1) line=false align=0>" % line
	out.note = note
	out.meta = XTianqiSkills.parse_meta(note)
	out.yep = XTianqiSkills.parse_yep(note)
	return out


## 卡面：普通加成一行一条，最后一行是特效
static func card_lines(w: Dictionary) -> Array:
	var out := ["暴击率、命中率 +%d%%" % int(w.hit_crit_pct)]
	if w.has("mhp_pct"):
		out.append("最大生命 +%d%%" % int(w.mhp_pct))
	if w.has("damage_reduction_pct"):
		out.append("所受伤害 −%d%%" % int(w.damage_reduction_pct))
	if w.has("heal_pct"):
		out.append("治疗 +%d%%" % int(w.heal_pct))
	if w.has("skill_pct"):
		out.append("技能伤害 +%d%%" % int(w.skill_pct))
	if not (w.elements as Array).is_empty():
		out.append("%s伤害 +%d%%" % ["、".join((w.elements as Array).map(func(e): return ELEMENTS[int(e)])), int(w.element_pct)])
	if w.has("crit_dmg_pct"):
		out.append("暴击伤害 +%d%%" % int(w.crit_dmg_pct))
	out.append("\\c[1]特效：%s（%s）" % [str(w.effect_name), str(w.effect_text)])
	return out


# ---- 认装备 ----

## 主手那把的数据；没拿、拿的是别的为空。副手那把不算；光着手的 178 第 0 格不算
static func held(a) -> Dictionary:
	if not (a is XActor) or a._cat_bare or a.equips.is_empty() or not on():
		return {}
	var e = a.equips[0]
	if not (e is Dictionary) or e.is_empty() or str(e.get("kind", "")) != "weapon":
		return {}
	return row(int(e.get("base", e.get("id", 0))))


## 主手特效的参数；代号对不上为空
static func fx(a, code: String) -> Dictionary:
	var f: Dictionary = held(a).get("effect", {})
	return f if str(f.get("code", "")) == code else {}


## XTianqiAffixBattle.personal_parts：卡面「所受伤害 −N%」，和词条减伤相乘后一起封顶。不分主副手，同别的普通加成
static func damage_taken_rate(a) -> float:
	if not (a is XActor) or not on():
		return 1.0
	var m := 1.0
	for e in a.equip_list():
		if str(e.get("kind", "")) == "weapon":
			m *= 1.0 - float(row(int(e.get("base", 0))).get("damage_reduction_pct", 0)) / 100.0
	return m


# ---- 战斗：本场数据（挂在 logic 上，收场清）----
## units：每名角色的叠层与本回合次数，换武器、倒下就重来；frames：一次行动一帧。
## 「出手」＝本人主动放的那一次（含普攻，不含防御、道具）；伤害技不含普攻。反击、溅射、再次释放、派生都不算，见 direct_begin。

static func _st(logic) -> Dictionary:
	return logic.get_meta(META) if logic != null and logic.has_meta(META) else {}


static func start_battle(logic) -> void:
	if logic == null:
		return
	if logic.has_meta(META):
		logic.remove_meta(META)
	if on(logic.state):
		logic.set_meta(META, {"units": {}, "frames": [], "direct": null, "seg": false, "pre": 0.0})


static func finish(logic) -> void:
	if logic != null and logic.has_meta(META):
		logic.remove_meta(META)


## 这个人的叠层；武器换了就是新的一份
static func _unit(st: Dictionary, a) -> Dictionary:
	var id := int(held(a).get("id", 0))
	var un: Dictionary = st.units.get(a, {})
	if un.is_empty() or int(un.weapon) != id:
		un = {"weapon": id, "used_turn": 0, "acted_turn": 0, "hurt_turn": 0, "mirror": 0, "heals": 0, "casts": 0, "tier": "",
			"last_skill": 0, "same": 0, "misses": 0, "guard_next": 0}
		st.units[a] = un
	return un


## 倒下（XBattleLogic._die；没走那里的在行动开头补清）
static func on_die(logic, b) -> void:
	var st := _st(logic)
	if not st.is_empty():
		st.units.erase(b)


static func act_begin(logic, u, skill) -> void:
	var st := _st(logic)
	if st.is_empty():
		return
	for a in st.units.keys():
		if a.is_dead():
			st.units.erase(a)
	var f := {"u": u, "chosen": skill if skill is Dictionary else {}, "skill": skill if skill is Dictionary else {}, "main": true, "ran": false,
		"guarded": false, "hits": {}, "healed": {}, "before": {}, "after": {}, "foreign": {}, "unhurt": true, "struck": [], "effect": held(u).get("effect", {}), "last": false}
	if str(f.effect.get("code", "")) == "last_rite":
		var mates: Array = logic.actors.filter(func(a): return not is_same(a, u) and a.is_alive())
		f.last = not mates.is_empty() and mates.all(func(a): return int(logic._acted.get(a, 0)) > 0)
	if str(f.effect.get("code", "")) == "stalk":
		f.unhurt = int(_unit(st, u).hurt_turn) != int(logic.turn)  # 出手那一刻算；打出去之后才挨的反击不倒扣
	st.frames.append(f)


## 定下最终那一招和目标（变招、改目标之后）；没走到这里＝没真放出来，不算出手
static func note_exec(logic, u, skill: Dictionary) -> void:
	var st := _st(logic)
	if st.is_empty() or st.frames.is_empty() or int(logic._exec_depth) != 1:
		return
	var f: Dictionary = st.frames[-1]
	if not bool(f.main) or not is_same(f.u, u):
		return
	f.skill = skill
	f.ran = true
	if str(f.effect.get("code", "")) == "record":
		for e in logic.enemies:
			if e.is_alive():
				f.before[e] = debuff_kinds(logic, e)


static func note_guard(logic, u) -> void:
	var st := _st(logic)
	if not st.is_empty() and not st.frames.is_empty() and is_same(st.frames[-1].u, u):
		st.frames[-1].guarded = true


static func main_end(logic) -> void:
	var st := _st(logic)
	if st.is_empty() or st.frames.is_empty():
		return
	var f: Dictionary = st.frames[-1]
	f.main = false
	if str(f.effect.get("code", "")) == "record":  # 主段一完就盘点，后面的再次释放、追击、破印挂上的不算
		for t in f.hits:
			f.after[t] = debuff_kinds(logic, t)


## XBattleLogic.apply 开头：这一下是不是主动那一招直接打在目标上。返回外层的值，结尾还给 direct_end。
## 录罪：主段里夹着的反击、派生，挂上的异常另记一份（foreign），盘点时扣掉
static func direct_begin(logic, u, skill: Dictionary, t):
	var st := _st(logic)
	if st.is_empty():
		return null
	var out := {"direct": st.direct, "pre": st.pre, "kinds": null}
	st.direct = st.direct == null and not st.frames.is_empty() and _is_main(logic, st.frames[-1], u, skill, t)
	st.pre = 0.0
	if not st.direct and t is XEnemy and not st.frames.is_empty() and bool(st.frames[-1].main) and str(st.frames[-1].effect.get("code", "")) == "record":
		out.kinds = debuff_kinds(logic, t)
		out["target"] = t
	return out


static func _is_main(logic, f: Dictionary, u, skill: Dictionary, t) -> bool:
	return bool(f.main) and int(logic._exec_depth) == 1 and is_same(f.u, u) and int(f.skill.get("id", -1)) == int(skill.get("id", 0)) and XBattleLogic.is_item(f.skill) == XBattleLogic.is_item(skill) \
		and is_same(t, logic._direct_target) and XTianqiBreaker.deriving == 0 and not XLiuying.sub and XTianqiSkills.counter_depth == 0 \
		and not XTianqiWeakAffix.in_derived(logic) and not XTianqiQiyinEffects.in_derived(logic) and not XTianqiWeaponRework.deriving and not XTianqiLedger.is_recast(logic)


static func direct_end(logic, prev) -> void:
	var st := _st(logic)
	if st.is_empty() or prev == null:
		return
	st.direct = prev.direct
	st.pre = prev.pre
	if prev.kinds != null and not st.frames.is_empty():
		var other: Dictionary = st.frames[-1].foreign.get_or_add(prev.target, {})
		for k in debuff_kinds(logic, prev.target):
			if not prev.kinds.has(k):
				other[k] = true


## XBattleLogic.apply 收尾（direct_end 之前）：直接打中的记账
static func after_apply(logic, u, skill: Dictionary, t, r: Dictionary) -> void:
	var st := _st(logic)
	if st.is_empty() or st.direct != true or XBattleLogic.is_item(skill) or bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	var f: Dictionary = st.frames[-1]
	if u is XEnemy:
		if t is XActor and is_damage(u, skill):
			_struck(st, f, t)
		return
	if (f.effect as Dictionary).is_empty():
		return
	var hp := float(r.get("hp", 0.0))
	if t is XEnemy and is_damage(u, skill):  # 被护盾挡下的也算打中：有护盾就记扣盾前那个数（已过抗性），没有就记真掉的血
		if not f.hits.has(t):
			f.hits[t] = {"n": 0, "dmg": 0.0, "fresh": int(logic._acted.get(t, 0)) == 0}
		f.hits[t].n += 1
		f.hits[t].dmg += maxf(maxf(0.0, hp), float(st.pre))
	elif t is XActor and hp < 0.0:
		f.healed[t] = float(f.healed.get(t, 0.0)) - hp


## 四骑士的主技能不走 apply，直接命中从 horseman_strike 记
static func horseman_hit(logic, u, t, direct: bool) -> void:
	var st := _st(logic)
	if direct and not st.is_empty() and not st.frames.is_empty() and is_same(st.frames[-1].u, u) and t is XActor:
		_struck(st, st.frames[-1], t)


## 镜返：敌人一次行动不管打几段，每人只算 1 次
static func _struck(st: Dictionary, f: Dictionary, t) -> void:
	var m := fx(t, "mirror")
	if m.is_empty() or t.is_dead() or f.struck.any(func(x): return is_same(x, t)):
		return
	f.struck.append(t)
	var un := _unit(st, t)
	un.mirror = int(un.mirror) + 1  # 封顶在 _plan


## XBattleLogic.execute_hp_damage 收尾：敌人真打掉了血（自己付的不经过这里，或出手者是自己）
static func hurt(logic, u, t, hp_before: float) -> void:
	if u is XEnemy and t is XActor and t.hp < hp_before:
		var st := _st(logic)
		if not st.is_empty() and not fx(t, "stalk").is_empty():
			_unit(st, t).hurt_turn = int(logic.turn)


# ---- 裂垒：无视抗性、对护盾加伤 ----

## 这一下是不是裂垒武器主动放的伤害技；没人在行动＝估伤预演，按下一招算
static func _rampart(logic, a, item: Dictionary) -> Dictionary:
	var f := fx(a, "rampart")
	if f.is_empty() or not is_damage_skill(a, item) or XTianqiBreaker.deriving > 0:
		return {}
	var st := _st(logic)
	return f if st.is_empty() or st.direct == true or (st.direct == null and st.frames.is_empty()) else {}


## XTianqiLedger.def_ignore_summary：和破印兵器相加后一起封顶
static func def_ignore_rate(a, b, item: Dictionary, options: Dictionary) -> float:
	if not (a is XActor) or not (b is XEnemy) or not on():
		return 0.0
	return float(_rampart(options.get("tianqi_logic", XAlienBattle.active_logic()), a, item).get("def_ignore", 0)) / 100.0


## XBattleLogic.execute_hp_damage 开头：这次扣血是不是主段自己那一下。只有 apply 的伤害段会带招（item），
## 命中后引出的附伤、溅射、器灵都是空的，所以直接命中还没收尾时夹进来的也分得开。返回外层的值，结尾还给 seg_end
static func seg_begin(logic, item: Dictionary) -> bool:
	var st := _st(logic)
	if st.is_empty():
		return false
	var prev: bool = st.seg
	st.seg = st.direct == true and not item.is_empty()
	return prev


static func seg_end(logic, prev: bool) -> void:
	var st := _st(logic)
	if not st.is_empty():
		st.seg = prev


## 扣敌人护盾那一处：只认主段自己那一下，记扣盾前的数；裂垒对护盾伤害 +50%。打穿后剩下的按原伤害折回，照旧减半
static func absorb_shield(logic, u, t, value: float) -> float:
	var st := _st(logic)
	if st.is_empty() or not bool(st.seg) or not (t is XEnemy) or value <= 0.0 or float(t.shield) <= 0.0:
		return t.absorb_shield(value)
	st.pre += value  # after_apply 用：扣盾前本应受的伤害
	var f := _rampart(logic, u, st.frames[-1].skill)
	if f.is_empty():
		return t.absorb_shield(value)
	var k := 1.0 + float(f.shield_pct) / 100.0
	var shield := float(t.shield)
	if value * k <= shield:
		return t.absorb_shield(value * k)
	t.absorb_shield(shield)
	return floorf((value - shield / k) * (1.0 - XShieldLedger.reduction()))


# ---- 判招 ----

## 按最后打出来的那一招算：选普攻、变招成伤害技的算伤害技
static func is_attack(u, f: Dictionary) -> bool:
	return u.is_attack(f.skill) or XTianqiAttackLine.is_form(u, int(f.skill.get("id", 0)))


static func is_damage(_u, skill: Dictionary) -> bool:
	return int(skill.get("damage", {}).get("type", 0)) in [1, 5]


static func is_damage_skill(u, skill: Dictionary) -> bool:
	return is_damage(u, skill) and not XBattleLogic.is_item(skill) and not u.is_attack(skill) and not XTianqiAttackLine.is_form(u, int(skill.get("id", 0)))


static func is_heal_skill(u, skill: Dictionary) -> bool:
	return not XBattleLogic.is_item(skill) and (int(skill.get("damage", {}).get("type", 0)) == 3 or XTianqiSkillCategory.role_of(u, int(skill.get("id", 0))) == "heal")


## 目标身上的异常与减益（状态按号、能力下降按项）
static func debuff_kinds(_logic, b) -> Dictionary:
	var out := {}
	for sid in b.state_ids:
		var id := int(sid)
		if id != XBattleLogic.DEATH_STATE and (XTianqiQiyinRule.debuff_state(id) or XBossStatus.panel_kind(XDB.rec("States", id)) == "Debuff"):
			out["s%d" % id] = true
	for i in b.buffs.size():
		if int(b.buffs[i]) < 0:
			out["b%d" % i] = true
	return out


# ---- 行动收尾：结算特效 ----

## XBattleLogic._act_body 末尾，排在破印兵器之后。追加的伤害不经 apply，不触发别的特效，不给 TP
static func act_end(logic, started: bool, skipped: bool) -> Array:
	var st := _st(logic)
	if st.is_empty() or st.frames.is_empty():
		return []
	var f: Dictionary = st.frames.pop_back()
	var u = f.u
	var e: Dictionary = f.effect
	if e.is_empty() or not started or skipped or u.is_dead() or not on(logic.state) or fx(u, str(e.code)).is_empty():
		return []
	if bool(f.guarded):
		return _iron_guard(logic, st, u, e)
	if not bool(f.ran) or XBattleLogic.is_item(f.skill):
		return []
	var un := _unit(st, u)
	var first := int(un.acted_turn) != int(logic.turn)
	un.acted_turn = int(logic.turn)
	var plan := _plan(logic, un, f, first)  # [[目标, 伤害], …]
	var logs := []
	if str(e.code) == "third_prayer":
		return _prayer(logic, un, f)
	for row in plan:
		if row[0].is_alive() and float(row[1]) >= 1.0:
			logs.append_array(_strike(logic, u, row[0], float(row[1]), str(held(u).effect_name)))
	return logs


static func _pct(dmg: float, pct: int) -> float:
	return floorf(dmg * float(pct) / 100.0)


## 打中且有伤害的每名目标各追加 pct%（被护盾挡下的按扣盾前算）
static func _each(f: Dictionary, pct: int) -> Array:
	return f.hits.keys().filter(func(t): return f.hits[t].dmg > 0.0).map(func(t): return [t, _pct(f.hits[t].dmg, pct)])


static func _plan(logic, un: Dictionary, f: Dictionary, first: bool) -> Array:
	var e: Dictionary = f.effect
	var u = f.u
	var turn := int(logic.turn)
	var hit := (f.hits as Dictionary).values().any(func(h): return h.dmg > 0.0)
	var skill := is_damage(u, f.skill) and not is_attack(u, f)
	match str(e.code):
		"first_strike":
			if int(un.used_turn) == turn:
				return []
			var out := _each(f, int(e.pct)).filter(func(r): return f.hits[r[0]].fresh)
			if not out.is_empty():
				un.used_turn = turn
			return out
		"mirror":
			var n := int(un.mirror)
			if n == 0 or not hit:
				return []
			un.mirror = 0
			return _each(f, mini(n * int(e.pct), int(e.max)))
		"stalk":
			return _each(f, int(e.pct)) if first and bool(f.unhurt) else []
		"record":
			var out := []
			for t in f.hits:
				var old: Dictionary = f.before.get(t, {})
				var other: Dictionary = f.foreign.get(t, {})
				var n: int = (f.after.get(t, {}) as Dictionary).keys().filter(func(k): return not old.has(k) and not other.has(k)).size()
				if n > 0:
					out.append([t, _pct(f.hits[t].dmg, mini(n * int(e.pct), int(e.max)))])
			return out
		"stagger":
			var tier := XTianqiSkillCategory.tier_of(u, int(f.skill.get("id", 0)))
			if is_attack(u, f) or not tier in ["fanji", "xuanji", "tianji"]:
				return []
			var last := str(un.tier)
			un.tier = tier
			return _each(f, int(e.pct)) if skill and last != "" and last != tier else []
		"thunderfall":
			if not skill:
				return []
			un.casts = int(un.casts) + 1
			if int(un.casts) < int(e.every):
				return []
			un.casts = 0
			var top := 0.0
			for t in f.hits:
				top = maxf(top, f.hits[t].dmg)
			return logic.enemies.filter(func(x): return x.is_alive()).map(func(x): return [x, _pct(f.hits[x].dmg if f.hits.has(x) and f.hits[x].dmg > 0.0 else top, int(e.pct))])
		"skewer":
			if not skill or not hit or int(f.skill.get("scope", 0)) != 1:
				return []
			var t = f.hits.keys().filter(func(x): return f.hits[x].dmg > 0.0)[0]
			var next = _next_enemy(logic, t)
			return [[next, _pct(f.hits[t].dmg, int(e.pct))]] if next != null else [[t, _pct(f.hits[t].dmg, int(e.solo_pct))]]
		"chain_blast":
			return _each(f, int(e.pct)).filter(func(r): return int(f.hits[r[0]].n) >= int(e.hits))
		"last_rite":
			if not bool(f.last) or not hit or int(un.used_turn) == turn:
				return []
			un.used_turn = turn
			return _each(f, int(e.pct))
		"no_return":
			var id := int((f.skill if u.is_attack(f.chosen) else f.chosen).get("id", 0))  # 选普攻变出来的，按变出来的那一招数
			if not skill:
				un.last_skill = 0
				un.same = 0
				return []
			un.same = int(un.same) + 1 if int(un.last_skill) == id else 1
			un.last_skill = id
			return _each(f, mini((int(un.same) - 1) * int(e.pct), int(e.max))) if int(un.same) > 1 else []
		"butterfly":
			if not hit:
				return []
			if logic._float("abyss_butterfly") * 100.0 < float(int(e.chance) + int(un.misses) * int(e.step)):
				un.misses = 0
				return _each(f, int(e.pct))
			un.misses = int(un.misses) + 1
	return []


## 按站位排在 t 后面的下一名活着的敌人（到头绕回）；没有别人为 null
static func _next_enemy(logic, t):
	var es: Array = logic.enemies
	var at := es.find(t)
	for i in range(1, es.size()):
		var x = es[(at + i) % es.size()]
		if x.is_alive():
			return x
	return null


## 追加的一下：从已打出的伤害折算（被护盾挡下的按扣盾前），过护盾、首领免伤，不再过抗性、不暴击
static func _strike(logic, u, t, amount: float, label: String) -> Array:
	XTianqiBreaker.deriving += 1
	XTianqiWeakAffix.push_kind(logic, XTianqiWeakAffix.DERIVED)
	var sk := {"id": 0, "name": label, "animationId": 0, "damage": {"type": 1, "elementId": 0}}
	var r: Dictionary = logic.horseman_strike(u, t, sk, amount, false)
	XTianqiWeakAffix.pop_kind(logic)
	XTianqiBreaker.deriving -= 1
	r["abyss_weapon"] = true
	var out := [r]
	if t.is_dead() and not bool(r.get("died", false)):
		out.append({"type": "collapse", "target": t, "views": logic.views([t])})
	return out


## 三祷：第 3 次治疗技之后，全队回复这次受疗目标的平均治疗量的 30%
static func _prayer(logic, un: Dictionary, f: Dictionary) -> Array:
	var e: Dictionary = f.effect
	if not is_heal_skill(f.u, f.skill):
		return []
	un.heals = int(un.heals) + 1
	if int(un.heals) < int(e.every):
		return []
	un.heals = 0
	if (f.healed as Dictionary).is_empty():
		return []
	var sum := 0.0
	for t in f.healed:
		sum += float(f.healed[t])
	var amount := _pct(sum / float(f.healed.size()), int(e.pct))
	var logs := []
	for a in XTianqiBrand.filter_team(logic, f.u, logic.actors.filter(func(x): return x.is_alive())):
		var before := float(a.hp)
		logic.gain_hp(a, amount)
		logs.append({"type": "regen", "target": a, "hp": before - float(a.hp), "views": logic.views([a])})
	return logs


## 铁卫：防御后给生命比例最低的队友（不含自己）挂护盾
static func _iron_guard(logic, st: Dictionary, u, e: Dictionary) -> Array:
	if str(e.code) != "iron_guard":
		return []
	var un := _unit(st, u)
	if int(logic.turn) < int(un.guard_next):
		return []
	var best = null
	for a in XTianqiBrand.filter_team(logic, u, logic.actors.filter(func(x): return x.is_alive() and not is_same(x, u))):
		if best == null or float(a.hp) / float(a.mhp) < float(best.hp) / float(best.mhp):
			best = a
	if best == null:
		return []
	un.guard_next = int(logic.turn) + int(e.every)
	XShieldLedger.grant(best, "abyss.iron_guard", floorf(float(u.mhp) * float(e.hp_pct) / 100.0), float(e.turns), int(u.actor_id), {"noDecay": true})
	return [{"type": "regen", "target": best, "hp": 0.0, "views": logic.views([best])}]
