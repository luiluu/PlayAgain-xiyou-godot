class_name XTianqiAbyssWeapons
extends RefCounted
## 【cc·天启篇·未经审查】启封深渊武器（T931 26 层、T932 28 层）。只管启封，西游档每个入口第一行就返回。
## 数据 tianqi_data/abyss_weapons.json：每把一行。新武器的号在原表之外（8301 起），记录由 new_rec 现做；写了 replace 的是原表就有的 28 层武器，
## 启封里整条换成 rework_rec 做的（原来的标签全清）。generated/ 的原表不动。
## 底子走 gear_base.json 的等级×品质（XTianqiGear.new_base）；普通加成写成现成标签和特性，照常归固定词条那条线封顶。

## 开关：false＝特效全不生效，表外武器货架和掉落里也没有（已经拿到手的照旧能穿、能读档），28 层旧武器回到原来的记录
static var ENABLED := true

const PATH := "res://modes/xiyou/tianqi_data/abyss_weapons.json"
const META := "tq_abyss_weapon"
const ELEMENTS := {1: "物理", 2: "火焰", 3: "寒冰", 4: "大地", 5: "雷电", 6: "自然", 7: "奥术", 8: "神圣", 9: "黑暗", 15: "风"}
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
	return _by_id.keys().filter(func(id): return int(_by_id[id].get("shelf", 0)) == map_id) if ENABLED else []


## 掉落行里的这件（"weapon:编号"）是表外武器、开关又关着：这一行不加
static func source_off(key: String) -> bool:
	return not ENABLED and key.begins_with("weapon:") and has_new("Weapons", int(key.get_slice(":", 1)))


# ---- 图标（T947：content/tianqi/abyss_icons/NN.png，32×32；abyss_weapons.json 的 icon 写 ICON_BASE＋序号，XUI.icon_texture 分流；发行包不带） ----
const ICON_BASE := 380000  # 380001～380006：袭击者、圣咏木槌、铁卫长戟、不归、沉锚、蛰雷长矛
const ICON_COUNT := 6
const ICON_DIR := "res://content/tianqi/abyss_icons/"
static var _icons := {}


static func is_icon(index: int) -> bool:
	return index > ICON_BASE and index <= ICON_BASE + ICON_COUNT


static func icon_texture(index: int) -> AtlasTexture:
	if _icons.has(index):
		return _icons[index]
	var p := ICON_DIR + "%02d.png" % (index - ICON_BASE)
	if not ResourceLoader.exists(p):
		return null
	var tex := load(p) as Texture2D
	if tex == null:
		return null
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2(Vector2.ZERO, tex.get_size())
	_icons[index] = a
	return a


# ---- 表外武器记录 ----

## 记录不看 ENABLED：关掉只停特效和来源，手上的武器还认得
static func has_new(table_name: String, id: int) -> bool:
	return table_name == "Weapons" and XTianqi.active(XState.current) and not row(id).is_empty() and not row(id).has("replace")


## XDB.rec：原表就有的 28 层武器，启封里换成表里这一行。XTianqiGear.elem_amp_view 也认它（分档表那份不再套）
static func touches(table_name: String, id: int) -> bool:
	return table_name == "Weapons" and on() and row(id).has("replace")


static func rework_rec(id: int, src: Dictionary) -> Dictionary:
	var hit = _recs.get(id)
	if not (hit is Array and is_same(hit[0], src)):
		hit = [src, _make_rec(row(id), src)]
		_recs[id] = hit
	return hit[1]


static func new_rec(id: int, base_table: Array) -> Dictionary:
	if not _recs.has(id):
		_recs[id] = _make_rec(row(id), base_table[int(row(id).template)])
	return _recs[id]


static func _make_rec(w: Dictionary, tpl: Dictionary) -> Dictionary:
	var out := tpl.duplicate(true)
	var d := data()
	var level := int(w.get("level", d.level))
	var old := w.has("replace")
	out.id = int(w.id)
	out.name = str(w.name)
	out.iconIndex = int(w.icon)
	out.wtypeId = int(w.wtype)
	out.etypeId = 1
	if not old:
		out.price = 10000
	out.description = str(tpl.get("description", "")).get_slice("\n", 0)
	if (tpl.get("traits", []) as Array).any(func(t): return int(t.code) == 54) and not str(out.description).contains("(双手)"):
		out.description += "(双手)"  # 1657 是双手，原表首行漏写
	# 主攻只给一边（new_base 看哪边大）；敏捷、幸运同同类武器，按副属性留一小份
	var params := [0, 0, 0, 0, 0, 0, int(d.agi), int(d.luk)]
	params[2 if str(w.main) == "atk" else 4] = int(d.attack)
	if old:
		params = _old_params(tpl, w)
	out.params = params
	out.equipment.suits = []
	var elems: Array = w.elements
	var hc := float(w.hit_crit_pct) / 100.0
	var atk_elem := int(elems[0]) if not elems.is_empty() else 1
	if old:  # 原来就有的武器攻击属性不动，表里点名的才改
		for t in tpl.get("traits", []):
			if int(t.code) == XBattler.TRAIT_ATTACK_ELEMENT:
				atk_elem = int(t.dataId)
		atk_elem = int(w.get("attack_element", atk_elem))
	var traits := [{"code": XBattler.TRAIT_ATTACK_ELEMENT, "dataId": atk_elem, "value": 0},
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
	if w.has("replace_attack"):
		note += "\n<Replace Attack: %d>" % int(w.replace_attack)
	note += "\n<pos=APs text=等级需求:%d size=18 color=rgba(255,255,255,1) line=false align=0>" % level
	for line in card_lines(w):
		note += "\n<pos=APs text=%s size=18 color=rgba(255,255,255,1) line=false align=0>" % line
	out.note = note
	out.meta = XTianqiSkills.parse_meta(note)
	out.yep = XTianqiSkills.parse_yep(note)
	return out


## 原表八项（记录里的加上备注 <atk: +N> 那种）；主攻两边一样高的只留表里写的那边
static func _old_params(tpl: Dictionary, w: Dictionary) -> Array:
	var out: Array = (tpl.get("params", []) as Array).duplicate()
	for m in RegEx.create_from_string("(?i)<(hp|mp|atk|def|mat|mdf|agi|luk): *([+-]\\d+)>").search_all(str(tpl.get("note", ""))):
		var i := ["hp", "mp", "atk", "def", "mat", "mdf", "agi", "luk"].find(m.get_string(1).to_lower())
		out[i] = int(out[i]) + int(m.get_string(2))
	if int(out[2]) == int(out[4]):
		out[4 if str(w.main) == "atk" else 2] = 0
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
	out.append_array(w.get("extra_lines", []))
	out.append("\\c[1]特效：%s（%s）" % [str(w.effect_name), str(w.effect_text)])
	return out


# ---- 认装备 ----

## 主手那把的数据；没拿、拿的是别的为空。副手那把不算；光着手的 178 第 0 格不算
static func held(a) -> Dictionary:
	if not (a is XActor) or a._cat_bare or a.equips.is_empty() or not on():
		return {}
	var e = a.equips[0]
	if not (e is Dictionary) or e.is_empty() or str(e.get("kind", "")) != "weapon" or XTianqiGear.borrowed_base(e):
		return {}  # 七印武器、破印兵器只借底号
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
		if str(e.get("kind", "")) == "weapon" and not XTianqiGear.borrowed_base(e):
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
		logic.set_meta(META, {"units": {}, "frames": [], "direct": null, "seg": false, "pre": 0.0, "dealt": {}, "dealt_turn": 0, "weak": {}, "saved": [], "logs": []})


static func finish(logic) -> void:
	if logic == null or not logic.has_meta(META):
		return
	logic.remove_meta(META)


## 这个人的叠层；武器换了就是新的一份
static func _unit(st: Dictionary, a) -> Dictionary:
	var id := int(held(a).get("id", 0))
	var un: Dictionary = st.units.get(a, {})
	if un.is_empty() or int(un.weapon) != id:
		un = {"weapon": id, "used_turn": 0, "acted_turn": 0, "hurt_turn": 0, "mirror": 0, "heals": 0, "casts": 0, "tier": "",
			"last_skill": 0, "same": 0, "misses": 0, "guard_next": 0,
			"mark": null, "heat": 0, "bite": null, "bone": 0, "bone_turn": -1, "claws": [], "layers": 0, "layer_turn": 0, "halo": 0, "halo_turn": 0, "halo_got": 0,
			"waves": {}, "aegis": {}, "ember": {}, "lines": {}, "wind": 0, "silent_turn": 0}
		st.units[a] = un
	return un


## 倒下（XBattleLogic._die；没走那里的在行动开头补清）
static func on_die(logic, b) -> void:
	var st := _st(logic)
	if not st.is_empty() and st.units.has(b):
		var layered: bool = int(st.units[b].layers) > 0
		st.units.erase(b)
		if layered:
			b.param_mark_dirty()


static func act_begin(logic, u, skill) -> void:
	var st := _st(logic)
	if st.is_empty():
		return
	for a in st.units.keys():
		if a.is_dead():
			on_die(logic, a)
	var f := {"u": u, "chosen": skill if skill is Dictionary else {}, "skill": skill if skill is Dictionary else {}, "main": true, "ran": false,
		"guarded": false, "hits": {}, "healed": {}, "before": {}, "after": {}, "foreign": {}, "unhurt": true, "struck": [], "effect": held(u).get("effect", {}), "last": false,
		"weak": 0, "silent": 0, "hot": 0, "snap": 0, "claws": [], "halo_to": []}
	if u is XEnemy and not (f.skill as Dictionary).is_empty():
		f.weak = int(st.weak.get(u, 0))
	match str(f.effect.get("code", "")):
		"silent_wind":
			if int(_unit(st, u).silent_turn) == int(logic.turn):
				f.silent = int(f.effect.cut)
				_unit(st, u).silent_turn = 0
		"tide":  # 付消耗之前的 TP
			f.snap = mini(floori(float(u.tp) / float(f.effect.tp)) * int(f.effect.pct), int(f.effect.max))
		"await_thunder":  # 自己技能栏里正在冷却的（含开战预热），这次放的不算
			var n := 0
			if skill is Dictionary and not (u.cooldowns.is_empty() and u.warmups.is_empty()):
				for sk in logic.battle_skills(u):
					if int(sk.id) != int(skill.get("id", 0)) and u.cooldown_left(int(sk.id)) > 0:
						n += 1
			f.snap = mini(n * int(f.effect.pct), int(f.effect.max))
		"halo":  # 出手那一刻有几缕、钳着谁；行动中间新得的留给下一次
			f.snap = int(_unit(st, u).halo)
		"scorpion":
			f.claws = _claws(logic, _unit(st, u)).map(func(x): return x[0])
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
	match str(f.effect.get("code", "")):
		"record":
			for e in logic.enemies:
				if e.is_alive():
					f.before[e] = debuff_kinds(logic, e)
		"ember":
			for e in logic.enemies:
				if e.is_alive():
					f.before[e] = burning(e)
		"soul_burn":
			for e in logic.enemies:
				if e.is_alive():
					f.before[e] = float(e.hp)
		"quick_draw":
			f.hot = int(f.effect.cut) if int(_unit(st, u).heat) >= int(logic.turn) and _heavy(u, f) else 0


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
			_clamp(logic, st, u, t)
		return
	var hp := float(r.get("hp", 0.0))
	if t is XEnemy and is_damage(u, skill):  # 怒龙之咬：本回合每个人对它打出的直接伤害，被护盾挡下的同样按扣盾前
		if int(st.dealt_turn) != int(logic.turn):
			st.dealt = {}
			st.dealt_turn = int(logic.turn)
		if not st.dealt.has(t):
			st.dealt[t] = {}
		st.dealt[t][u] = float(st.dealt[t].get(u, 0.0)) + maxf(maxf(0.0, hp), float(st.pre))
	elif t is XActor and not is_same(t, u) and is_heal_skill(u, skill) and not f.halo_to.any(func(x): return is_same(x, t)) and not fx(t, "halo").is_empty():
		f.halo_to.append(t)
		_halo_gain(logic, st, t)
	if (f.effect as Dictionary).is_empty():
		return
	if t is XEnemy and is_damage(u, skill):  # 被护盾挡下的也算打中：有护盾就记扣盾前那个数（已过抗性），没有就记真掉的血
		if not f.hits.has(t):
			f.hits[t] = {"n": 0, "dmg": 0.0, "lost": 0.0, "fresh": int(logic._acted.get(t, 0)) == 0}
		f.hits[t].n += 0 if XTianqiAttackLine.is_tail(logic) else 1
		f.hits[t].dmg += maxf(maxf(0.0, hp), float(st.pre))
		f.hits[t].lost += maxf(0.0, hp)  # 真掉的血：焚魂认血线用
	elif t is XActor and (hp < 0.0 or str(f.effect.code) == "aegis"):  # 护佑：满血、没回到血的也算受到治疗技
		f.healed[t] = float(f.healed.get(t, 0.0)) - hp


## 四骑士的主技能不走 apply，直接命中从 horseman_strike 记
static func horseman_hit(logic, u, t, direct: bool) -> void:
	var st := _st(logic)
	if direct and not st.is_empty() and not st.frames.is_empty() and is_same(st.frames[-1].u, u) and t is XActor:
		_struck(st, st.frames[-1], t)
		_clamp(logic, st, u, t)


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


# ---- 28 层：挨打、受疗、扣血时的 ----

## 蝎螯：直接打中佩戴者的敌人被钳住（连这回合算 turns 回合）。满员时不换人，已钳住的续期
static func _clamp(logic, st: Dictionary, e, t) -> void:
	var c := fx(t, "scorpion")
	if c.is_empty() or t.is_dead() or not e.is_alive():
		return
	var un := _unit(st, t)
	un.claws = _claws(logic, un).filter(func(x): return not is_same(x[0], e))
	if un.claws.size() < int(c.max):
		un.claws.append([e, int(logic.turn) + int(c.turns) - 1])


static func _claws(logic, un: Dictionary) -> Array:
	return un.claws.filter(func(x): return x[0].is_alive() and int(x[1]) >= int(logic.turn))


## 圣芒：每回合至多 per_turn 缕，存到 max
static func _halo_gain(logic, st: Dictionary, a) -> void:
	var h := fx(a, "halo")
	var un := _unit(st, a)
	if int(un.halo_turn) != int(logic.turn):
		un.halo_turn = int(logic.turn)
		un.halo_got = 0
	if h.is_empty() or a.is_dead() or int(un.halo_got) >= int(h.per_turn):
		return
	un.halo_got = int(un.halo_got) + 1
	un.halo = mini(int(un.halo) + 1, int(h.max))


## XBattleLogic.execute_hp_damage 前段（各免死之前）：
## 敌人打我方：被钳住的打佩戴者的队友 −8%（几个人夹同一只只算一次，不合群的队友吃不到）、戾波压过的首领下一次出手 −15%；
## 我方主动那一招：默风再动那次伤害与治疗 −50%，拔枪过热时玄技、天技 −10%。追加的从打出的数折，这里不重复减
static func hp_value(logic, u, t, value: float) -> float:
	var st := _st(logic)
	if st.is_empty() or value == 0.0:
		return value
	if u is XEnemy:
		if value < 0.0 or not (t is XActor):
			return value
		var cut := 0
		for a in st.units:
			var c := fx(a, "scorpion") if a.is_alive() and not is_same(a, t) else {}
			if not c.is_empty() and _claws(logic, st.units[a]).any(func(x): return is_same(x[0], u)) and not XTianqiBrand.filter_team(logic, a, [t]).is_empty():
				cut = maxi(cut, int(c.cut))
		var weak: int = int(st.frames[-1].weak) if not st.frames.is_empty() and is_same(st.frames[-1].u, u) else 0
		return floorf(value * float(100 - cut) / 100.0 * float(100 - weak) / 100.0) if cut > 0 or weak > 0 else value
	if st.direct != true or not is_same(st.frames[-1].u, u):
		return value
	var f: Dictionary = st.frames[-1]
	var down := int(f.silent)
	if value > 0.0 and int(f.hot) > 0:
		down = int(f.hot)
	return signf(value) * floorf(absf(value) * float(100 - down) / 100.0) if down > 0 else value


## 默风再动那次，这一招不经伤害公式的直接加血也 −50%：技能效果 11、动作序列加血、技能行 self_heal／hp_equalize、角色模块随招的回血。
## 公式治疗走 hp_value，按打出伤害折的吸血已经跟着伤害减过，都不走这里。回魔、回 TP、护盾不是治疗，不减
static func heal_value(logic, u, value: float) -> float:
	if value <= 0.0 or not silent(logic, u):
		return value
	return floorf(value * float(100 - int(_st(logic).frames[-1].silent)) / 100.0)


## XBattleLogic.sequence_gain：动作序列直接改生命。加血照 heal_value；直接扣敌人的血也是这一招的伤害，同样减半（自己付的不减）
static func sequence_value(logic, u, t, kind: String, value: float) -> float:
	if kind != "HP" or u == null:
		return value
	return -heal_value(logic, u, -value) if value < 0.0 and t is XEnemy else heal_value(logic, u, value)


## 护佑：排在别的免死后面（先用别的）。挂在 _execute_hp_damage 真要扣血的那一处（同圣诞 lethal_guard）：护盾吸收、击穿减半、
## 真气、代伤都算完，value 就是真要掉的血。这一下只留 1 点，扣完血再回（aegis_heal）。死期、献祭、自己付的血不挡
static func aegis_guard(logic, u, t, value: float) -> float:
	var st := _st(logic)
	if st.is_empty() or value <= 0.0 or not (t is XActor) or is_same(u, t) or not t.is_alive() or value < t.hp \
			or XTianqiQiyinEffects.doom_kill or XTianqiDeathAlien.breaks_saves(logic) or _saved(st, t) \
			or t.traits_set(XBattler.TRAIT_STATE_RESIST).has(1):  # 身上有免疫死亡的本来就不会倒，不触发、不耗名额
		return value
	for a in st.units:
		var g := fx(a, "aegis") if a.is_alive() else {}
		var ae: Dictionary = st.units[a].aegis
		if g.is_empty() or ae.is_empty() or not is_same(ae.to, t) or int(ae.until) < int(logic.turn) or st.saved.size() >= int(g.team):
			continue
		st.units[a].aegis = {}
		st.saved.append(t)
		st["aegis_heal"] = [t, int(g.heal_pct)]
		return maxf(0.0, t.hp - 1.0)
	return value


static func _saved(st: Dictionary, t) -> bool:
	return st.saved.any(func(x): return is_same(x, t))


## XBattleLogic.execute_hp_damage 收尾：护佑挡下的这一击扣完，回最大生命的 25%；烙印过线不能被复活的只留 1 点
static func aegis_heal(logic, t) -> void:
	var st := _st(logic)
	if not st.has("aegis_heal") or not is_same(st.aegis_heal[0], t):
		return
	var pct: int = st.aegis_heal[1]
	st.erase("aegis_heal")
	if not t.is_alive():
		return
	st.logs.append({"type": "battle_text", "text": "护佑挡下了 %s 受到的致命伤！" % t.display_name()})
	if XTianqiBrand.blocks_revive(t):
		return
	var before := float(t.hp)
	var heal := XTianqiCombat.heal_amount(t, floorf(XTianqiBrand.heal(t, float(t.mhp) * float(pct) / 100.0)), "lethal_save", logic.state)
	t.hp = minf(float(t.mhp), t.hp + heal)
	t.refresh_resources()
	if float(t.hp) != before:
		st.logs.append({"type": "regen", "target": t, "hp": before - float(t.hp), "views": logic.views([t])})


static func _take_logs(st: Dictionary) -> Array:
	var out: Array = st.logs
	st.logs = []
	return out


## XActor.param_rate：粉碎每层自身物抗、魔抗（物防、魔防）−10%，和烙印皮薄相加
static func param_rate(a, i: int) -> float:
	if (i != 3 and i != 5) or not (a is XActor):
		return 1.0
	var st := _st(XAlienBattle.active_logic())
	if st.is_empty() or not st.units.has(a) or int(st.units[a].layers) <= 0:
		return 1.0
	var s := fx(a, "shatter")
	if s.is_empty():
		return 1.0
	var thin := XTianqiBrand.def_rate(a, i)
	return maxf(0.0, thin - float(int(st.units[a].layers) * int(s.pct)) / 100.0) / thin


# ---- 28 层：再动、攻次、出招 ----

## XTianqiLedger.take_extra：默风再动的那一次，不再引出再动、再次释放
static func silent(logic, u) -> bool:
	var st := _st(logic)
	return not st.is_empty() and not st.frames.is_empty() and is_same(st.frames[-1].u, u) and int(st.frames[-1].silent) > 0


## XBattleLogic.can_use：默风再动那次不能放天技（排上了还没轮到、正在行动都算）
static func blocks(logic, u, skill: Dictionary) -> bool:
	var st := _st(logic)
	if st.is_empty() or not (u is XActor) or XBattleLogic.is_item(skill) or fx(u, "silent_wind").is_empty():
		return false
	return (silent(logic, u) or int(_unit(st, u).silent_turn) == int(logic.turn)) and XTianqiSkillCategory.tier_of(u, int(skill.get("id", 0))) == "tianji"


## 杀戮之骨那一行：主手、副手拿着都算（副手也会把普攻换成它那一招）；没拿为空。别的特效仍只认主手
static func bone_row(a) -> Dictionary:
	if not (a is XActor) or not on():
		return {}
	for i in range(1 if a._cat_bare else 0, mini(2, a.equips.size())):
		var e = a.equips[i]
		if e is Dictionary and str(e.get("kind", "")) == "weapon" and not XTianqiGear.borrowed_base(e):
			var r := row(int(e.get("base", e.get("id", 0))))
			if str(r.get("effect", {}).get("code", "")) == "count_bone":
				return r
	return {}


## 装备池里杀戮之骨那一条（XTianqiAttackLine.gear_pct）
static func attack_times(a) -> int:
	return int(bone_row(a).get("attack_times", 0))


## 数骨：现在普攻算连续第几回合（到第 3 回合重新数）
static func bone_stage(logic, a) -> int:
	var c: Dictionary = bone_row(a).get("effect", {})
	var st := _st(logic)
	if c.is_empty() or st.is_empty():
		return 0
	var un := _unit(st, a)
	if int(un.bone_turn) == int(logic.turn):
		return int(un.bone)
	return int(un.bone) % int(c.turns) + 1 if int(un.bone_turn) == int(logic.turn) - 1 and int(un.bone) > 0 else 1


## XTianqiAttackLine.disc_pct：第 3 回合外源攻击速度按几成；0＝照原来的折扣。只管它自己换上的那一招
static func bone_pct(a, skill: Dictionary) -> int:
	var r := bone_row(a)
	var c: Dictionary = r.get("effect", {})
	return int(c.full) if not c.is_empty() and int(skill.get("id", 0)) == int(r.replace_attack) and bone_stage(XAlienBattle.active_logic(), a) == int(c.turns) else 0


# ---- 无视抗性、对护盾加伤 ----

## 这一下是不是裂垒武器主动放的伤害技；没人在行动＝估伤预演，按下一招算
static func _rampart(logic, a, item: Dictionary) -> Dictionary:
	var f := fx(a, "rampart")
	return f if not f.is_empty() and is_damage_skill(a, item) and _own_hit(logic) else {}


## 主动那一招直接打中的这一下；没人在行动＝估伤预演，按下一招算
static func _own_hit(logic) -> bool:
	if XTianqiBreaker.deriving > 0:
		return false
	var st := _st(logic)
	return st.is_empty() or st.direct == true or (st.direct == null and st.frames.is_empty())


## XTianqiLedger.def_ignore_summary：和破印兵器相加后一起封顶
static func def_ignore_rate(a, b, item: Dictionary, options: Dictionary) -> float:
	if not (a is XActor) or not (b is XEnemy) or not on():
		return 0.0
	var e: Dictionary = held(a).get("effect", {})
	var logic = options.get("tianqi_logic", XAlienBattle.active_logic())
	var st := _st(logic)
	match str(e.get("code", "")):
		"rampart":
			return float(_rampart(logic, a, item).get("def_ignore", 0)) / 100.0
		"scorch_eye":  # 灼瞳：只对锁定的那一个，按它此刻的异常、减益种数
			if not st.is_empty() and is_same(_unit(st, a).mark, b) and _own_hit(logic):
				return float(mini(debuff_kinds(logic, b).size() * int(e.pct), int(e.max))) / 100.0
		"shatter":
			if not st.is_empty() and _own_hit(logic):
				return float(int(_unit(st, a).layers) * int(e.pct)) / 100.0
	return 0.0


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


## 玄技、天技里的伤害技
static func _heavy(u, f: Dictionary) -> bool:
	return is_damage(u, f.skill) and not is_attack(u, f) and XTianqiSkillCategory.tier_of(u, int(f.skill.get("id", 0))) in ["xuanji", "tianji"]


## 灼烧：启封的火焰异常，和旧的「灼伤」类状态
static func burning(b) -> bool:
	return b.state_ids.has(XTianqiElementEffects.ST_BURN) or XTianqiElementEffects._has_buff_type(b, "灼伤")


static func _ignite(logic, u, t, dmg: float) -> void:
	var sp := XTianqiElementEffects._spec(2)
	var turns := int((sp.get("boss", {}) if XTianqiElementEffects.effect_boss(logic, t) else sp).get("turns", 2))
	XTianqiBreaker._apply_fire_or_ice(logic, u, t, turns, dmg, 2)


static func _burn_out(logic, t) -> void:
	for sid in t.state_ids.duplicate():
		if int(sid) == XTianqiElementEffects.ST_BURN or str(XDB.rec("States", int(sid)).get("meta", {}).get("BuffType", "")).strip_edges() == "灼伤":
			logic._state_remove(t, int(sid))


const ST_STUN := 29

## 戾波：眩晕 1 回合（这回合已经动过的，晕到下回合末），和麻痹、冰冻共用间隔；首领改成下次出手 −cut%
static func _stun(logic, st: Dictionary, t, e: Dictionary) -> void:
	if not t.is_alive():
		return
	if XTianqiElementEffects.effect_boss(logic, t):
		st.weak[t] = int(e.cut)
		return
	var shared := XTianqiElementEffects.on(logic)
	if XTianqiElementEffects._hard_blocked(logic, t, ST_STUN, ST_STUN) or (shared and not XTianqiElementEffects._stop_ok(logic, t)):
		return
	logic._state_add(t, ST_STUN)
	if t.state_ids.has(ST_STUN):
		t.state_turns[ST_STUN] = int(e.turns) + (1 if int(logic._acted.get(t, 0)) > 0 else 0)
		if shared:
			XTianqiElementEffects._unit(XTianqiElementEffects._fx(logic), t).stop_need = int(XTianqiElementEffects._rules().get("stun_shared_cooldown", 5))


## XBattleLogic.end_turn：怒龙之咬
static func end_turn(logic) -> Array:
	var st := _st(logic)
	if st.is_empty():
		return []
	var logs := _take_logs(st)
	for a in st.units.keys():
		var e := fx(a, "dragon_bite")
		var un: Dictionary = st.units[a]
		var t = un.bite
		un.bite = null
		if e.is_empty() or t == null or a.is_dead() or not t.is_alive() or int(st.dealt_turn) != int(logic.turn):
			continue
		var by: Dictionary = st.dealt.get(t, {})
		var mates := 0.0
		for x in by:
			if not is_same(x, a):
				mates += float(by[x])
		var amount := minf(_pct(mates, int(e.pct)), _pct(float(by.get(a, 0.0)), int(e.max)))
		if amount >= 1.0:
			logs.append_array(_strike(logic, a, t, amount, str(held(a).effect_name)))
	return logs


# ---- 行动收尾：结算特效 ----

## XBattleLogic._act_body 末尾，排在破印兵器之后。追加的伤害不经 apply，不触发别的特效，不给 TP
static func act_end(logic, started: bool, skipped: bool) -> Array:
	var st := _st(logic)
	if st.is_empty() or st.frames.is_empty():
		return []
	var f: Dictionary = st.frames.pop_back()
	var u = f.u
	var e: Dictionary = f.effect
	var logs := _take_logs(st)  # 护佑挡下的
	if int(f.weak) > 0 and not skipped:
		st.weak.erase(u)
	_count_bone(logic, st, f, started and not skipped)
	if e.is_empty() or not started or skipped or u.is_dead() or not on(logic.state) or fx(u, str(e.code)).is_empty():
		return logs
	if bool(f.guarded):
		if str(e.code) == "shatter" and int(_unit(st, u).layers) > 0:
			_unit(st, u).layers = 0
			u.param_mark_dirty()
		return logs + _iron_guard(logic, st, u, e)
	if not bool(f.ran) or XBattleLogic.is_item(f.skill):
		return logs
	var un := _unit(st, u)
	var first := int(un.acted_turn) != int(logic.turn)
	un.acted_turn = int(logic.turn)
	var plan := _plan(logic, un, f, first)  # [[目标, 伤害], …]
	if str(e.code) == "third_prayer":
		return logs + _prayer(logic, un, f)
	for row in plan:
		if row[0].is_alive() and float(row[1]) >= 1.0:
			logs.append_array(_strike(logic, u, row[0], float(row[1]), str(held(u).effect_name)))
	_after(logic, st, un, f, first)
	return logs


## 数骨：普攻接着数，放别的招从头数。不看主手特效，副手拿着也数
static func _count_bone(logic, st: Dictionary, f: Dictionary, acted: bool) -> void:
	var u = f.u
	if not acted or u.is_dead() or bool(f.guarded) or not bool(f.ran) or XBattleLogic.is_item(f.skill) or bone_row(u).is_empty():
		return
	var un := _unit(st, u)
	un.bone = bone_stage(logic, u) if is_attack(u, f) else 0
	if un.bone > 0:
		un.bone_turn = int(logic.turn)


## 追加打完之后：上状态、换锁定、积层
static func _after(logic, st: Dictionary, un: Dictionary, f: Dictionary, first: bool) -> void:
	var e: Dictionary = f.effect
	var u = f.u
	var turn := int(logic.turn)
	var tier := XTianqiSkillCategory.tier_of(u, int(f.skill.get("id", 0)))
	match str(e.code):
		"scorch_eye":  # 打中锁定的那个（群攻里有它也算）不换人，否则换成这次首个命中的
			if f.hits.is_empty():
				return
			if un.mark == null or not un.mark.is_alive() or not f.hits.has(un.mark):
				un.mark = f.hits.keys()[0]
			if un.mark.is_alive():
				_ignite(logic, u, un.mark, f.hits[un.mark].dmg)
		"quick_draw":
			if is_attack(u, f) or tier == "fanji":
				un.heat = 0
			elif bool(f.get("drew", false)):
				un.heat = turn + int(e.turns)
		"dragon_bite":
			if not f.hits.is_empty() and (un.bite == null or not f.hits.has(un.bite)):
				un.bite = f.hits.keys()[0]
		"shatter":
			if not f.hits.is_empty() and int(un.layer_turn) != turn:
				un.layer_turn = turn
				un.layers = mini(int(un.layers) + 1, int(e.max))
				u.param_mark_dirty()
		"halo":
			if is_heal_skill(u, f.skill):
				_halo_gain(logic, st, u)
		"dread_wave":
			for t in f.get("waved", []):
				_stun(logic, st, t, e)
		"aegis":
			if not is_heal_skill(u, f.skill) or st.saved.size() >= int(e.team):
				return
			var best = null
			var mates: Array = f.healed.keys().filter(func(x): return x.is_alive() and not is_same(x, u) and not _saved(st, x))
			if int(f.skill.get("scope", 0)) != 7 or f.healed.size() > 1:  # 不合群只挡群疗挑人；单独点名奶他，照样护
				mates = XTianqiBrand.filter_team(logic, u, mates)
			for a in mates:
				if best == null or float(a.hp) / float(a.mhp) < float(best.hp) / float(best.mhp):
					best = a
			if best != null:
				un.aegis = {"to": best, "until": turn + int(e.turns) - 1}
		"ember":
			for t in f.get("lit", []):
				if t.is_alive():
					_ignite(logic, u, t, f.hits[t].dmg)
		"silent_wind":
			var id := int((f.skill if u.is_attack(f.chosen) else f.chosen).get("id", 0))  # 同不归：选普攻变出来的，按变出来的那一招
			if first and int(f.silent) == 0 and int(un.last_skill) != 0 and int(un.last_skill) != id:
				un.wind = mini(int(un.wind) + 1, int(e.need))
			un.last_skill = id
			if int(un.wind) >= int(e.need) and int(f.silent) == 0 and first and not logic.is_over() and XTianqiLedger.take_extra(logic, u, "abyss_mofeng"):
				un.wind = 0
				un.silent_turn = turn
				logic.current_order.push_front(u)


static func _pct(dmg: float, pct: int) -> float:
	return floorf(dmg * float(pct) / 100.0)


## 打中且有伤害的每名目标各追加 pct%（被护盾挡下的按扣盾前算）
static func _each(f: Dictionary, pct: int) -> Array:
	return f.hits.keys().filter(func(t): return f.hits[t].dmg > 0.0).map(func(t): return [t, _pct(f.hits[t].dmg, pct)])


## 这批追加有没有真打得出来的：主段已经把目标打死，就没有追加，也不算用掉次数
static func _lands(rows: Array) -> bool:
	return rows.any(func(r): return r[0].is_alive() and float(r[1]) >= 1.0)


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
			if _lands(out):
				un.used_turn = turn
			return out
		"mirror":
			var n := int(un.mirror)
			if n == 0 or not hit:
				return []
			var out := _each(f, mini(n * int(e.pct), int(e.max)))
			if _lands(out):
				un.mirror = 0
			return out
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
			var out := _each(f, int(e.pct))
			if _lands(out):
				un.used_turn = turn
			return out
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
				var out := _each(f, int(e.pct))
				if _lands(out):  # 掷中了但没处可打：几率留着，不重置
					un.misses = 0
				return out
			un.misses = int(un.misses) + 1
		"quick_draw":
			if int(un.heat) >= turn or not hit or not _heavy(u, f):
				return []
			var out := _each(f, int(e.pct))
			f["drew"] = _lands(out)
			return out
		"scorpion":
			if int(un.used_turn) == turn:
				return []
			var out := _each(f, int(e.pct)).filter(func(r): return f.claws.any(func(x): return is_same(x, r[0])))
			if _lands(out):
				un.used_turn = turn
			return out
		"halo":
			var n := int(f.snap)
			if n == 0 or not skill or not hit:
				return []
			var out := _each(f, n * int(e.pct))
			if _lands(out):
				un.halo = maxi(0, int(un.halo) - n)
			return out
		"dread_wave":
			if not skill:
				return []
			f["waved"] = []
			for t in f.hits:  # 每次出手对同一个敌人只算 1 次，多段也算 1 次
				un.waves[t] = int(un.waves.get(t, 0)) + 1
				if int(un.waves[t]) >= int(e.every):
					un.waves[t] = 0
					f.waved.append(t)
			return _each(f, int(e.pct)).filter(func(r): return f.waved.has(r[0]))
		"ember":
			if not skill:
				return []
			var out := []
			f["lit"] = []
			for t in f.hits:
				if bool(f.before.get(t, false)) and f.hits[t].dmg > 0.0 and turn >= int(un.ember.get(t, 0)):
					un.ember[t] = turn + int(e.every)
					_burn_out(logic, t)
					out.append([t, _pct(f.hits[t].dmg, int(e.pct))])
				else:
					f.lit.append(t)
			return out
		"soul_burn":
			var out := []
			for t in f.hits:
				var was := float(f.before.get(t, 0.0))
				var now: float = was - f.hits[t].lost  # 血线看真掉的血，被护盾挡下的不算
				var used: Array = un.lines.get(t, [])
				var crossed := false
				for p in range(int(e.step), 100, int(e.step)):  # 一次打穿两道只追加一次，两道都算用掉
					var line := float(t.mhp) * float(p) / 100.0
					if was > line and now <= line and not used.has(p):
						used.append(p)
						crossed = true
				un.lines[t] = used
				if crossed and int(un.used_turn) != turn:
					out.append([t, _pct(f.hits[t].dmg, int(e.pct))])
			if _lands(out):
				un.used_turn = turn
			return out
		"tide", "await_thunder":
			return _each(f, int(f.snap)) if skill and int(f.snap) > 0 else []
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
	var sk := {"id": 0, "name": label, "animationId": 0, "damage": {"type": 1, "elementId": 0}, "_folded_damage": true}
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
		var v := XTianqiCombat.heal_amount(a, amount, "ally_heal", logic.state)
		if v <= 0.0:
			continue
		var before := float(a.hp)
		logic.gain_hp(a, v)
		if float(a.hp) != before:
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
