class_name XTianqiWeakB5A
extends RefCounted
## 【cc·T885·未经审查】天启篇弱者专属词条卡 5A（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第十节；核查报告/T589_v0.6复审）。
## 七人：w5 小痔「痣之威」、w25 雷加尔「萨满图腾」、w33 晴明「五芒星封印」、w65 孙权「制衡分气」、w69 花木兰「木兰兵法」、w74 陈「醉步」、w105 唐三「魂环·联动」。
## 地基在 XTianqiWeakAffix（作用域、根、次数、角标出口）；数值在 weak_affix_table.json 各条的 b5a 里，条目默认关。都要角色卡开着（cards_on）。
##
## 拿走招里自带的减益：reshape 换一份去掉那条附加的招式拷贝；再次释放重放的就是这份拷贝，不会补挂回来。自己加的减益、凝神、TP 都只认主动根。
## w5：主动根第一段打中就给目标叠一层冻疮（10870～10872＝1～3 层，换层时去掉旧的）；全体、随机招等整招打完再挑一人。
##   和别的减速只算较重的一边（slow_fix）。回合数首领也不折：出手顺序在回合开始排，折成 1 回合等于没有（项目经理cc 12-23 定）。
## w25：投石术、风怒后的兽魂改成按出招定（follow），凑齐两种不同的当场接苍龙之力（then，几率 1）。豹魂同样不折首领回合。
## w33：失魂那条附加换成单项封印（10876～10881），走原来的命中、免疫、首领折半。敏捷封印和停滞只算较重的。
## w65：制衡不再多回 5%；按放之前的生命，被拉低不少于 min_drop% 最大生命的队友，根收尾各得 tp 点，掉得最多的先拿，至多 max 人。
## w69：开战按主手兵器定打法，记在本场数据里，一场不变。怒战变成可选目标（view）：刀剑、重兵三段打一人，长兵三段分给三人。
## w74：凝神第一份就是状态 266，第二份记在库存 extra；266 没了第二份也没了。
## 被控制跳过、被封、付不起的行动没有执行，不记图腾、不改上一招、不断魂环（ran）；混乱、魅惑、愤怒时照原招打，专属一概不动（acting）。
## w105：第一、三、四魂技依次打中，三种减益在第四招收尾时一起挂。

const MARK := "_tq_b5a"
const FROST := [10870, 10871, 10872]
const CRACK := [10873, 10874, 10875]
const SEAL_AGI := [10877, 10880]  # 敏捷封印（全体、单体）
const STASIS := [61, 1032]  # 停滞（全体、单体）
const CALM := 266
const DRUNK_FIST := 2612  # 陈「醉拳」：放完把凝神全用掉
const AGI := 6
const SOULS := {"豹": 5135, "熊": 5136, "鹿": 5137, "龟": 5138}
const DRAGON := 5140
const PANTHER := 909
const STAGE_NAMES := {"blade": "刀剑", "long": "长兵", "heavy": "重兵"}

static var _installed := false
static var _views := {}  # "技能号|打法" → [原记录, 数值签名, 换过的记录]


static func install() -> void:
	if _installed:
		return
	_installed = true
	XTianqiWeakAffix.register("w5", Frost.new())
	XTianqiWeakAffix.register("w25", Totem.new())
	XTianqiWeakAffix.register("w33", Seal.new())
	XTianqiWeakAffix.register("w65", Balance.new())
	XTianqiWeakAffix.register("w69", Mulan.new())
	XTianqiWeakAffix.register("w74", Drunk.new())
	XTianqiWeakAffix.register("w105", Rings.new())


static func wears(logic, a, key: String) -> bool:
	return a is XActor and logic != null and XTianqiWeakAffix.active_keys(logic, a).has(key) and XTianqiSkills.cards_on(logic.state)


## 他此刻是不是混乱类（愤怒、混乱、魅惑）：自己这一根真执行时记过就认那一次的，行动途中解了也不变；还没执行（选招、act 开头）看现状
static func astray(logic, u) -> bool:
	var f := XTianqiWeakAffix._frame(logic)
	if is_same(f.get("user"), u) and f.has("b5a_astray"):
		return bool(f.b5a_astray)
	return u is XBattler and XConfusion.confused(u)


## 本人自己的行动能不能触发专属：戴着、开着、没混乱。改招、追招、挂减益、记数都从这里过（卡 2A、2B 同规矩：混乱时照原招打，专属不动）
static func acting(logic, u, key: String) -> bool:
	return wears(logic, u, key) and not astray(logic, u)


## 这一根真执行了（没被控制跳过、没被封、付得起）：Base.root_skill、guarded 记
static func ran(f: Dictionary) -> bool:
	return bool(f.get("b5a_ran", false))


static func _mark_ran(f: Dictionary) -> void:
	f.b5a_ran = true
	if not f.has("b5a_astray"):
		f.b5a_astray = f.get("user") is XBattler and XConfusion.confused(f.user)


## act 里防御真做了（防御不走 execute）
static func guarded(logic, u) -> void:
	var f := XTianqiWeakAffix._frame(logic)
	if not f.is_empty() and is_same(f.get("user"), u):
		_mark_ran(f)


static func _p(key: String) -> Dictionary:
	var p = XTianqiWeakAffix.entry(key).get("b5a", {})
	return p if p is Dictionary else {}


static func _n(key: String, name: String) -> int:
	return int(_p(key).get(name, 0))


static func _has(key: String, name: String, id: int) -> bool:
	return (_p(key).get(name, []) as Array).any(func(x): return int(x) == id)


static func _stock(logic, a, key: String) -> Dictionary:
	return XTianqiWeakAffix.stock(logic, a, key)


static func _sid(f: Dictionary) -> int:
	var k := str(f.get("skill", ""))
	return int(k) if k.is_valid_int() and not bool(f.get("b5a_item", false)) else 0


static func _say(text: String) -> Dictionary:
	return XTianqiWeakAffix.say(text)


static func _name(b) -> String:
	return XTianqiWeakB2._name(b)


## 这一根打中过的敌人（去重，还站着的）
static func _struck(logic, f: Dictionary) -> Array:
	var out := []
	for h in f.get("hits", []):
		if not out.has(h.target) and XTianqiWeakAffix.legal(logic, h.target):
			out.append(h.target)
	return out


## 去掉附加这些状态的效果；swap 有值就在原处换成它
static func _without(skill: Dictionary, ids: Array, swap := 0) -> Dictionary:
	var c := XTianqiWeakB1B._copy(skill, {})
	var out := []
	for e in skill.get("effects", []):
		if int(e.get("code", 0)) == 21 and ids.any(func(x): return int(x) == int(e.get("dataId", 0))):
			if swap > 0:
				var n: Dictionary = e.duplicate()
				n.dataId = swap
				out.append(n)
			continue
		out.append(e)
	c.effects = out
	return c


## 挂一个状态并定回合数。as_id：免疫看它（词条状态顶替的那个原状态）。返回挂上没有
static func _put(logic, u, t, id: int, turns: int, as_id: int) -> bool:
	if not XTianqiWeakAffix.legal(logic, t) or not XTianqiCombat.foe_lands(logic, u, t, as_id) or (id != as_id and logic.state_rate(t, id) <= 0.0):
		return false
	logic._state_add(t, id)
	if not t.state_ids.has(id):
		return false
	t.state_turns[id] = turns
	return true


## 三档里现在是第几档（0＝没有）
static func layer(b, ids: Array) -> int:
	for i in range(ids.size() - 1, -1, -1):
		if b != null and b.state_ids.has(ids[i]):
			return i + 1
	return 0


## 加 n 档、刷新回合；换了档就去掉旧档
static func _raise(logic, u, t, ids: Array, n: int, turns: int, as_id: int) -> int:
	var old := layer(t, ids)
	var lv := mini(ids.size(), old + n)
	if not _put(logic, u, t, ids[lv - 1], turns, as_id):
		return 0
	for i in ids.size():
		if i != lv - 1 and t.state_ids.has(ids[i]):
			logic._state_remove(t, ids[i])
	return lv


## 七人的处理对象都记下这一根是不是道具（道具号和技能号会撞）、伤不伤人
class Base:
	func root_skill(_logic, f: Dictionary, skill) -> void:
		XTianqiWeakB5A._mark_ran(f)
		f.b5a_item = XBattleLogic.is_item(skill)
		f.b5a_dmg = skill is Dictionary and int(skill.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]


# ---- 共用挂点 ----

## XTianqiWeakAffix.start 末尾
static func battle_start(logic) -> void:
	if XTianqiWeakAffix._active(logic):
		entered(logic, logic.actors)


## 开战、换上场（XBattleLogic._tianqi_enter）：开战状态都挂完之后
static func entered(logic, list: Array) -> void:
	if not XTianqiWeakAffix._active(logic):
		return
	for a in list:
		if wears(logic, a, "w69") and not _modes(logic).has(a):
			_modes(logic)[a] = mode_for(a.first_weapon_type())
		if wears(logic, a, "w5"):
			_field(logic, a)


## XTianqiWeakAffix.note_hit：主动根里的一段直接命中
static func hit(logic, f: Dictionary, t) -> void:
	var u = f.get("user")
	if not (u is XActor):
		return
	if int(f.get("scope", 0)) == 1 and _has("w5", "skills", _sid(f)) and acting(logic, u, "w5") and not f.has("w5"):
		f.w5 = t
		_freeze(logic, u, t, 1, _sid(f))
	elif f.get("w69", "") == "heavy" and acting(logic, u, "w69"):
		f.w69_lv = _raise(logic, u, t, CRACK, 1, XTianqiWeakAffix.boss_turns(t, CRACK[0], _n("w69", "turns")), CRACK[0])


## XTianqiSkills.end_action 掷追加前：候选 [[技能, 几率, 倍率, then, chain]…]
static func follow(logic, u, skill, cands: Array) -> Array:
	if not (skill is Dictionary) or XBattleLogic.is_item(skill) or not XTianqiWeakAffix._active(logic):
		return cands
	var id := int(skill.get("id", 0))
	if _has("w5", "skills", id) and acting(logic, u, "w5"):
		return cands.map(func(c): return [_without(c[0], _p("w5").get("chills", []))] + c.slice(1))
	if (_n("w25", "stone") == id or _n("w25", "wind") == id) and acting(logic, u, "w25"):
		var out := cands.filter(func(c): return not SOULS.values().has(int(c[0].get("id", 0))))
		if out.size() == cands.size():
			return cands
		var soul := soul_for(logic, u, id)
		var cast := XTianqiWeakAffix.skill_view(XDB.rec("Skills", SOULS[soul]), u)
		var got: Array = _stock(logic, u, "w25").get("got", [])
		var full: bool = not got.is_empty() and not got.has(soul) and _dragon_ok(u) and XTianqiWeakAffix.turn_count(logic, u, "w25") < 1
		out.append([cast, 1.0, 1.0, {"cast": DRAGON, "need_skill": _n("w25", "dragon_need"), "rate": 1.0} if full else {}, []])
		return out
	if id == _n("w69", "skill") and mode(logic, u) != "" and not astray(logic, u):
		return cands.filter(func(c): return int(c[0].get("id", 0)) != _n("w69", "finisher"))
	return cands


## 苍龙之力要学「心无旁羁」；没学就只按出招定兽魂，不攒图腾
static func _dragon_ok(a) -> bool:
	return XTianqiSkills.owns(a, _n("w25", "dragon_need"))


## 追加真要放出去的那一刻：记图腾
static func casting(logic, u, cast: Dictionary) -> void:
	var soul = SOULS.find_key(int(cast.get("id", 0)))
	if soul == null or not acting(logic, u, "w25") or not _dragon_ok(u):
		return
	var s := _stock(logic, u, "w25")
	var got: Array = s.get("got", [])
	if got.is_empty() or got.has(soul):
		s.got = [soul]
		return
	if not XTianqiWeakAffix.take_turn(logic, u, "w25"):
		return
	s.got = []
	XTianqiWeakAffix._frame(logic).w25 = "%s魂、%s魂" % [got[0], soul]


## 追加放完：豹魂首领不折回合
static func casted(logic, u, cast: Dictionary, targets: Array) -> void:
	if int(cast.get("id", 0)) != SOULS["豹"] or not acting(logic, u, "w25"):
		return
	for t in targets:
		if t is XEnemy and t.state_ids.has(PANTHER) and XTianqiCombat.boss_or(t, t.boss_difficulty_boss):
			t.state_turns[PANTHER] = maxi(int(t.state_turns.get(PANTHER, 0)), _n("w25", "panther_turns"))


## XBattler.param_rate（只敌人）：同一项减速互斥时要补回来的那部分（能力值倍率是相加的：1＋Σ(倍率−1)）。没有＝0
static func slow_fix(b, i: int) -> float:
	if i != AGI:
		return 0.0
	var frost := 0.0
	var seal := 0.0
	var stasis := 0.0
	var rest := 0.0
	for id in b.state_ids:
		var is_frost := FROST.has(int(id))
		var is_seal := SEAL_AGI.has(int(id))
		for t in XDB.rec("States", int(id)).get("traits", []):
			if int(t.code) == XBattler.TRAIT_PARAM and int(t.dataId) == AGI and float(t.value) < 1.0:
				var v := 1.0 - float(t.value)
				if is_frost:
					frost += v
				elif is_seal:
					seal += v
				elif STASIS.has(int(id)):
					stasis += v
				else:
					rest += v
	if frost == 0.0 and seal == 0.0:
		return 0.0
	var fix := minf(seal, stasis)
	return fix + minf(frost, rest + maxf(seal, stasis))


# ---- 5 小痔「痣之威」 ----

static func _freeze(logic, a, t, n: int, skill_id := 0) -> int:
	var turns := _n("w5", "turns")
	if XTianqiSkills.owns(a, "e3674") and _has("w5", "ice", skill_id) and not (t is XEnemy and XTianqiCombat.boss_or(t, t.boss_difficulty_boss)):
		turns += 1  # 冰音：吃我一痔的冰冷多 1 回合（原来对首领就不多）
	return _raise(logic, a, t, FROST, n, turns, _n("w5", "as_state"))


static func _strongest(list: Array):
	var best = null
	for e in list:
		if best == null or e.hp > best.hp:
			best = e
	return best


## 开战痔群改成给生命最高的敌人
static func _field(logic, a) -> void:
	var up: bool = a.skill_ids.has(_n("w5", "field_up"))
	if not up and not a.skill_ids.has(_n("w5", "field")):
		return
	for e in logic.enemies:
		for id in _p("w5").get("field_states", []):
			if e.state_ids.has(int(id)):
				logic._state_remove(e, int(id))
	var t = _strongest(logic.enemies.filter(func(e): return XTianqiWeakAffix.legal(logic, e)))
	if t != null:
		_freeze(logic, a, t, 2 if up else 1)


class Frost extends Base:
	func reshape(logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB5A.acting(logic, u, "w5") or not XTianqiWeakB5A._has("w5", "skills", int(skill.get("id", 0))) or XBattleLogic.is_item(skill):
			return {}
		return {"skill": XTianqiWeakB5A._without(skill, XTianqiWeakB5A._p("w5").get("chills", [])), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not XTianqiWeakB5A.ran(f) or not XTianqiWeakB5A.acting(logic, u, "w5") or not XTianqiWeakB5A._has("w5", "skills", XTianqiWeakB5A._sid(f)):
			return []
		var t = f.get("w5")
		if t == null:  # 全体、随机：打中的人里先认已带冻疮的，没有就生命最高的
			var list := XTianqiWeakB5A._struck(logic, f)
			var cold := list.filter(func(e): return XTianqiWeakB5A.layer(e, XTianqiWeakB5A.FROST) > 0)
			t = XTianqiWeakB5A._strongest(cold if not cold.is_empty() else list)
			if t != null:
				XTianqiWeakB5A._freeze(logic, u, t, 1, XTianqiWeakB5A._sid(f))
		var n := XTianqiWeakB5A.layer(t, XTianqiWeakB5A.FROST)
		return [XTianqiWeakB5A._say("痣之威：%s 冻疮 %d 层" % [XTianqiWeakB5A._name(t), n])] if n > 0 else []

	func badge(_logic, b) -> String:
		var n := XTianqiWeakB5A.layer(b, XTianqiWeakB5A.FROST) if b is XEnemy else 0
		return "冻疮 %d" % n if n > 0 else ""


# ---- 25 雷加尔「萨满图腾」 ----

## 上一回合防御过出鹿，上一回合放过野性能量出熊，否则投石出龟、风怒出豹
static func soul_for(logic, a, id: int) -> String:
	var last: Dictionary = _stock(logic, a, "w25").get("last", {})
	if last.has("guard"):
		return "鹿"
	if last.has("wild"):
		return "熊"
	return "龟" if id == _n("w25", "stone") else "豹"


class Totem extends Base:
	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not XTianqiWeakB5A.ran(f) or not XTianqiWeakB5A.acting(logic, u, "w25"):
			return []
		var id := XTianqiWeakB5A._sid(f)
		var s := XTianqiWeakB5A._stock(logic, u, "w25")
		if id == XBattleLogic.GUARD_SKILL or id == XTianqiWeakB5A._n("w25", "wild"):
			if not s.has("now"):
				s.now = {}
			s.now["guard" if id == XBattleLogic.GUARD_SKILL else "wild"] = true
		return [XTianqiWeakB5A._say("萨满图腾：%s齐聚" % f.w25)] if f.has("w25") else []

	func turn_end(logic) -> void:
		for a in logic.actors:
			if XTianqiWeakB5A.wears(logic, a, "w25"):
				var s := XTianqiWeakB5A._stock(logic, a, "w25")
				s.last = s.get("now", {})
				s.now = {}

	func badge(logic, b) -> String:
		if not XTianqiWeakB5A.wears(logic, b, "w25"):
			return ""
		var got: Array = XTianqiWeakB5A._stock(logic, b, "w25").get("got", [])
		return "图腾 %s" % got[0] if not got.is_empty() else ""


# ---- 33 晴明「五芒星封印」 ----

class Seal extends Base:
	func reshape(logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB5A.acting(logic, u, "w33"):
			return {}
		var id := int(skill.get("id", 0))
		var one := id == XTianqiWeakB5A._n("w33", "soul_one")
		if (not one and id != XTianqiWeakB5A._n("w33", "soul")) or XBattleLogic.is_item(skill):
			return {}
		var last := int(XTianqiWeakB5A._stock(logic, u, "w33").get("last", 0))
		var k := 2
		if XTianqiWeakB5A._has("w33", "stasis", last):
			k = 0
		elif last == XTianqiWeakB5A._n("w33", "fire"):
			k = 1
		var sid := int(XTianqiWeakB5A._p("w33").get("states_one" if one else "states", [0, 0, 0])[k])
		return {"skill": XTianqiWeakB5A._without(skill, XTianqiWeakB5A._p("w33").get("drop", []), sid), "targets": targets,
			"logs": [XTianqiWeakB5A._say("五芒星封印：专封%s" % ["双抗", "敏捷", "双攻"][k])]}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		var id := XTianqiWeakB5A._sid(f)
		if XTianqiWeakB5A.ran(f) and XTianqiWeakB5A.acting(logic, u, "w33") and id > 0 and id != XBattleLogic.GUARD_SKILL:
			XTianqiWeakB5A._stock(logic, u, "w33").last = id  # 防御、道具不算放招
		return []


# ---- 65 孙权「制衡分气」 ----

## XTianqiSkills._hp_equalize：拉平之前记各人生命；返回真＝这一次不多回
static func equalize_begin(logic, u, skill: Dictionary, mates: Array) -> bool:
	if int(skill.get("id", 0)) != _n("w65", "skill") or not acting(logic, u, "w65"):
		return false
	var f := XTianqiWeakAffix._frame(logic)
	if not f.is_empty() and is_same(f.get("user"), u):
		f.w65 = mates.map(func(m): return [m, float(m.hp)])
	return true


## 拉平刚结束：记各人拉平后的生命，行动末的持续伤害不算「被拉低」
static func equalize_end(logic) -> void:
	for r in XTianqiWeakAffix._frame(logic).get("w65", []):
		r.append(float(r[0].hp))


class Balance extends Base:
	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not f.has("w65") or not XTianqiWeakB5A.acting(logic, u, "w65"):
			return []
		var rows := []
		for r in f.w65:
			var drop: float = (float(r[1]) - float(r[2])) * 100.0 / maxf(1.0, float(r[0].mhp))
			if drop >= XTianqiWeakB5A._n("w65", "min_drop") and XTianqiWeakAffix.legal(logic, r[0]):
				rows.append([r[0], drop])
		rows.sort_custom(func(x, y): return x[1] > y[1])
		var names := []
		for r in rows.slice(0, XTianqiWeakB5A._n("w65", "max")):
			var b = r[0]
			b.tp = minf(maxf(float(b.tp), float(b.max_tp())), float(b.tp) + XTianqiWeakB5A._n("w65", "tp"))
			names.append(XTianqiWeakB5A._name(b))
		return [XTianqiWeakB5A._say("制衡分气：%s 各得 %d TP" % ["、".join(names), XTianqiWeakB5A._n("w65", "tp")])] if not names.is_empty() else []


# ---- 69 花木兰「木兰兵法」 ----

static func _modes(logic) -> Dictionary:
	var st := XTianqiWeakAffix._store(logic)
	if not st.has("w69"):
		st.w69 = {}
	return st.w69


static func mode_for(wtype: int) -> String:
	for k in STAGE_NAMES:
		if _has("w69", k, wtype):
			return k
	return ""


static func mode(logic, a) -> String:
	return str(_modes(logic).get(a, "")) if wears(logic, a, "w69") else ""


## 战斗技能列表、act 开头：怒战换成此刻的打法（可选目标、系数、三段打一人），界面、自动战斗、预演、结算都读这一份
static func view(logic, a, skill):
	if not (skill is Dictionary) or not (a is XActor) or not XTianqiWeakAffix._active(logic) or XBattleLogic.is_item(skill):
		return skill
	var id := int(skill.get("id", 0))
	if id != _n("w69", "skill"):
		return skill
	if astray(logic, a):  # 混乱时打的可能是队友：选招时换过的也换回原招
		return XTianqiWeakAffix.skill_view(XDB.rec("Skills", id), a) if skill.has(MARK) else skill
	if skill.has(MARK):
		return skill
	var m := mode(logic, a)
	if m == "":
		return skill
	var pct := _n("w69", "heavy_pct" if m == "heavy" else "pct")
	var hit = _views.get(m)
	if hit is Array and is_same(hit[0], skill) and int(hit[1]) == pct:
		return hit[2]
	var v: Dictionary = XTianqiWeakB1B._copy(skill, {"stats": {"atk": pct / 100.0}}, [{"op": "add_effects", "n": 2}])
	v[MARK] = m
	v.scope = 1
	if v.has("yepEffects"):
		v.yepEffects = int(v.yepEffects) + 2  # 智能选招按三段估
	v.note = XTianqiWeakAffix._proj_note(str(v.get("note", "")), {"header": {"对象": "单个敌人"}, "text": {"物理攻击×2（合计6）": "物理攻击×%d%%" % pct}})
	v.note = str(v.note).replace("随机攻击三次，之后追加天崩击", {"blade": "三段专攻主目标", "long": "三段分袭 3 名敌人，人数不足时余段归主目标",
		"heavy": "三段专攻主目标，每段物抗 −5%（上限 −15%，2 回合）"}[m])
	v.meta = XTianqiSkills.parse_meta(v.note)
	_views[m] = [skill, pct, v]
	return v


class Mulan extends Base:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		var m := str(skill.get(XTianqiWeakB5A.MARK, ""))
		if m == "" or not XTianqiWeakB5A.acting(logic, u, "w69"):
			return {}
		f.w69 = m
		if m != "long" or targets.is_empty():
			return {}
		var t = targets[0]
		var list := [t]
		for e in logic.enemies:
			if list.size() < 3 and not is_same(e, t) and XTianqiWeakAffix.legal(logic, e):
				list.append(e)
		while list.size() < 3:
			list.append(t)
		var c := XTianqiWeakB1B._copy(skill, skill[XTianqiWeakAffix.SHAPE], [{"op": "keep_effects", "n": 1}])
		return {"skill": c, "targets": list, "logs": []}

	func root_end(_logic, f: Dictionary) -> Array:
		if int(f.get("w69_lv", 0)) <= 0:
			return []
		return [XTianqiWeakB5A._say("木兰兵法：%s 物抗 −%d%%" % [XTianqiWeakB5A._name(f.get("main")), int(f.w69_lv) * 5])]

	func badge(logic, b) -> String:
		return str(XTianqiWeakB5A.STAGE_NAMES.get(XTianqiWeakB5A.mode(logic, b), "")) if b is XActor else ""


# ---- 74 陈「醉步」 ----

static func calm(logic, a) -> int:
	if not a.state_ids.has(CALM):
		_stock(logic, a, "w74").erase("extra")  # 被驱散、用掉：第二份跟着没
		return 0
	return 1 + int(_stock(logic, a, "w74").get("extra", 0))


## 智能选招用：戴着醉步、手里两份凝神时返回醉拳的号（这一次先别放），否则 0
static func ai_hold(logic, a) -> int:
	return DRUNK_FIST if wears(logic, a, "w74") and calm(logic, a) >= 2 else 0


static func dragon() -> int:
	return _n("w74", "dragon")


static func _gain_calm(logic, a) -> bool:
	var n := calm(logic, a)
	if n >= 2:
		return false
	var s := _stock(logic, a, "w74")
	if n == 0:
		s.extra = 0
		logic._state_add(a, CALM)
		return a.state_ids.has(CALM)
	s.extra = 1
	return true


class Drunk extends Base:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, _targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or not XTianqiWeakB5A.acting(logic, u, "w74"):
			return {}
		f.w74 = XTianqiWeakB5A.calm(logic, u)
		return {}  # 只记出手前有几份

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if u is XEnemy:
			var out := []
			for a in logic.actors:
				if XTianqiWeakB5A.wears(logic, a, "w74") and XTianqiWeakAffix.hits_on(f, a) > 0 and XTianqiWeakB5A.calm(logic, a) < 2 \
						and XTianqiWeakAffix.take_turn(logic, a, "w74") and XTianqiWeakB5A._gain_calm(logic, a):
					out.append(XTianqiWeakB5A._say("醉步：%s 借势凝神（%d）" % [XTianqiWeakB5A._name(a), XTianqiWeakB5A.calm(logic, a)]))
			return out
		if not XTianqiWeakB5A.acting(logic, u, "w74") or not f.has("w74"):
			return []
		var id := XTianqiWeakB5A._sid(f)
		if XTianqiWeakB5A._has("w74", "givers", id):
			if int(f.w74) == 1 and u.state_ids.has(XTianqiWeakB5A.CALM):
				XTianqiWeakB5A._stock(logic, u, "w74").extra = 1  # 本来就有一份，喷火、神鹤又给一份
			return []
		if id != XTianqiWeakB5A._n("w74", "dragon") or int(f.w74) < 2:
			return []
		XTianqiWeakB5A._stock(logic, u, "w74").extra = 0
		var t = f.get("main")
		if t == null or XTianqiWeakAffix.hits_on(f, t) <= 0 or not XTianqiWeakAffix.legal(logic, t) or not u.is_alive():
			return []
		var rec := XTianqiWeakAffix.skill_view(XDB.rec("Skills", id), u)
		var cast := XTianqiWeakB1B._copy(rec, {"stats": {"atk": XTianqiWeakB5A._n("w74", "pct") / 100.0}, "skip": ["self_state_any"]},
			[{"op": "drop_if", "match": ""}, {"op": "keep_effects", "n": 1}])
		return [XTianqiWeakB5A._say("醉步：两份凝神一并砸出！")] + XTianqiWeakB1B._derive(logic, u, cast, [t])

	func badge(logic, b) -> String:
		if not XTianqiWeakB5A.wears(logic, b, "w74"):
			return ""
		var n := XTianqiWeakB5A.calm(logic, b)
		return "凝神 %d" % n if n > 0 else ""


# ---- 105 唐三「魂环·联动」 ----

class Rings extends Base:
	func reshape(logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or not XTianqiWeakB5A.acting(logic, u, "w105") or not XTianqiWeakB5A._has("w105", "steps", int(skill.get("id", 0))):
			return {}
		return {"skill": XTianqiWeakB5A._without(skill, XTianqiWeakB5A._p("w105").get("states", [])), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not XTianqiWeakB5A.ran(f) or not XTianqiWeakB5A.acting(logic, u, "w105") or bool(f.get("b5a_item", false)):
			return []
		var s := XTianqiWeakB5A._stock(logic, u, "w105")
		var id := XTianqiWeakB5A._sid(f)
		var steps: Array = XTianqiWeakB5A._p("w105").get("steps", [])
		var i := -1
		for k in steps.size():
			if int(steps[k]) == id:
				i = k
		if i < 0:
			if id == XBattleLogic.GUARD_SKILL or bool(f.get("b5a_dmg", false)):
				s.step = 0  # 别的伤害招、防御：重来；第二、第六魂技、真身、道具不打断
			return []
		var struck := XTianqiWeakB5A._struck(logic, f)
		if (f.get("hits", []) as Array).is_empty() or (i > 0 and int(s.get("step", 0)) != i):
			s.step = 0
			return []
		if i < steps.size() - 1:
			s.step = i + 1
			return []
		s.step = 0
		var n := XTianqiWeakB5A._n("w105", "turns")
		var any := false
		for t in struck:
			for sid in XTianqiWeakB5A._p("w105").get("states", []):
				any = XTianqiWeakB5A._put(logic, f.get("user"), t, int(sid), XTianqiWeakAffix.boss_turns(t, int(sid), n), int(sid)) or any
		return [XTianqiWeakB5A._say("魂环·联动：三道魂环一并收紧！")] if any else []

	func badge(logic, b) -> String:
		var n := int(XTianqiWeakB5A._stock(logic, b, "w105").get("step", 0)) if XTianqiWeakB5A.wears(logic, b, "w105") else 0
		return "魂环 %d" % n if n > 0 else ""
