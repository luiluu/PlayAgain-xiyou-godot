class_name XTianqiWeakC2B
extends RefCounted
## 【cc·T883·未经审查】天启篇弱者专属词条卡 2B（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第七节）：判定改写、资源、自身状态。
## 八人：w10 美娜「先制猫步」、w12 斯盖「变色龙」、w20 伯伦希尔「超·武神强踢」、w32 涅斐莉「强袭之力」、w52 孙悟空「小元气弹」、
## w58 小青「外门剑法精通」、w97 赤狐「赤狐真体」、w156 嫦娥「阴晴圆缺」。
## 地基在 XTianqiWeakAffix（作用域、根、次数、角标、reshape 换招式拷贝）；数值在 weak_affix_table.json 各条的 c2b，条目默认关。
## 招式拷贝的 _tq_weak 里本卡多认几个键：el 转属元素、weak_pct 打中弱点时的整数百分比、tail_from／tail_pct 第几段起按几成算、moon 浮动取哪一半。
## 再次释放重放同一份拷贝，所以形态沿用首放；库存、回血、挂状态只在主动根（reshape、root_end）里做，不会多得。
##
## w10：寒锋（含弑神版）不掷变招；选完目标比敏捷，快＝背刺两次、不快＝普通一击加重，收尾给自己敏捷 +10%。
## w12：龙炎降威力，打中后记下目标第一个弱点；幻化龙爪、龙魂强击、天龙帝爪按它转属（目标侧按转属 ×125%，再乘 weak_pct）。仍打物防、吃物理增伤。
## w20：强踢付完费后剩余 TP 每 10 点多一段（最多 6 段，每段 pct%），剩余 TP 全清。
## w32：每次主动伤害技把对主目标的暴击率加进强袭；满 100% 整招必暴、扣 100%、暴击伤害加成打折；没满整招不暴。
## 　　这一次出手的暴击率（最终值）已到 100% 时换一条规则：每次加 full_add，满 100 扣 100、整招威力 full_pct%，不打折。两条规则共用一份强袭，每次出手只走一条，来回切不会得两份。
## w52：开场 16 份元气；我方每次主动出招 +1（每回合最多 4）；元气弹不进冷却：8～23 份放小的（一段、无余波、只耗 small_mp% 魔法），24 份放完整的。只剩自己一人时照原招。
## w58：持剑主动放外门伤害技打中主目标 → 追一道剑气（每回合一次，不回 TP）；自己的剑气、三绝剑气回 TP 降低。
## w97：妖狐之舞收尾现真体（状态，受击权重变成常人两倍）；真体期间妖狐之爪按造成的伤害回血。前置：学了狐影遁形 7061。
##   「没核」一项核实：被打概率不在技能 7061 上（那条只有文字），在角色 97 和其职业的特性 23/0（各 0.3，按加法合成 1−0.7−0.7，不到 0 按 0：平时根本不会被随机点到），_random_target 按 tgr 加权。
## w156：单数回合浮动只取上半段（再乘 full_pct%），双数回合只取下半段、收尾按伤害回全队。
## 对外的函数都做成「返回空／0／false＝不改」，发行空壳直接可用。

const SHAPE := XTianqiWeakAffix.SHAPE
const HAN := {3644: 3645, 4811: 4812}  # 寒锋、弑神寒锋 → 各自的背刺版
const BALL := 6013

static var _installed := false


static func install() -> void:
	if _installed:
		return
	_installed = true
	XTianqiWeakAffix.register("w10", Meina.new())
	XTianqiWeakAffix.register("w12", Sigai.new())
	XTianqiWeakAffix.register("w20", Bolun.new())
	XTianqiWeakAffix.register("w32", Niefeili.new())
	XTianqiWeakAffix.register("w52", Wukong.new())
	XTianqiWeakAffix.register("w58", Xiaoqing.new())
	XTianqiWeakAffix.register("w97", Chihu.new())
	XTianqiWeakAffix.register("w156", Change.new())


## XTianqiWeakAffix.start 末尾：开场元气。只在开战时给，中途换下再上、倒下起来都从 0 攒
static func battle_start(logic) -> void:
	if not XTianqiWeakAffix._active(logic):
		return
	for a in logic.actors:
		if wears(logic, a, "w52"):
			XTianqiWeakAffix.stock(logic, a, "w52").v = _p("w52", "start", 16)


static func wears(logic, a, key: String) -> bool:
	return XTianqiWeakB1C.wears(logic, a, key)


static func _p(key: String, name: String, def: int) -> int:
	return int(XTianqiWeakAffix.entry(key).get("c2b", {}).get(name, def))


static func _say(text: String) -> Dictionary:
	return XTianqiWeakAffix.say(text)


static func _name(b) -> String:
	return XTianqiWeakB2._name(b)


static func _sid(f: Dictionary) -> int:
	return int(str(f.get("skill", "0")))


## 给 u 按伤害回血用：逐段按挨打的那只怪折回原回复量（XTianqiNoX6.actor_dmg_heal_mult，T996）
static func _dealt(f: Dictionary, u) -> float:
	var v := 0.0
	for h in f.get("hits", []):
		v += maxf(0.0, float(h.hp)) * XTianqiNoX6.actor_dmg_heal_mult(u, h.target)
	return v


## 给自己挂状态（刷新，不叠加）
static func _self_state(logic, u, sid: int, turns: int) -> void:
	logic._state_add(u, sid)
	if u.state_ids.has(sid):
		u.state_turns[sid] = turns


static func _drop_state(logic, a, sid: int) -> void:
	if a.state_ids.has(sid):
		logic._state_remove(a, sid)


# ---- 挂点 ----

## _execute_body 变招之前：戴着先制猫步的寒锋不掷变招
static func holds_form(logic, u, skill) -> bool:
	if not (skill is Dictionary) or not HAN.has(int(skill.get("id", 0))) or XBattleLogic.is_item(skill) or not wears(logic, u, "w10"):
		return false
	return XTianqiWeakAffix.kind(logic) == XTianqiWeakAffix.ROOT and is_same(XTianqiWeakAffix._frame(logic).user, u)


## can_use：元气不够一颗小的
static func blocks(logic, a, skill) -> bool:
	return skill is Dictionary and int(skill.get("id", 0)) == BALL and not XBattleLogic.is_item(skill) and wears(logic, a, "w52") \
		and not alone(logic) and qi(logic, a) < _p("w52", "small", 8)


## _skill_cost：最大魔法比例要加减多少（0＝不改，发行空壳靠这个保住西游档耗蓝）。元气没攒满时放的是小颗，按 small_mp% 收；满 24 份、独自一人照原招
static func mp_shift(logic, a, skill: Dictionary, rate: float) -> float:
	if int(skill.get("id", 0)) != BALL or XBattleLogic.is_item(skill) or not wears(logic, a, "w52") or alone(logic) or qi(logic, a) >= _p("w52", "full", 24):
		return 0.0
	return _p("w52", "small_mp", 7) / 100.0 - rate


## pay_skill_cost：元气弹不进冷却；can_use：也不看冷却
static func no_cooldown(logic, u, skill: Dictionary) -> bool:
	return int(skill.get("id", 0)) == BALL and not XBattleLogic.is_item(skill) and wears(logic, u, "w52") and not alone(logic)


## XTianqiSkills.end_action 掷追加前：小元气弹没有余波
static func drops_follow(logic, u, cast: Dictionary) -> bool:
	var f := XTianqiWeakAffix._frame(logic)
	return bool(f.get("w52_small", false)) and is_same(f.get("user"), u) and int(cast.get("id", 0)) == _p("w52", "wave", 10709)


## item_cri 最后：1＝这一招整招必暴，-1＝整招不暴，0＝不管。追加、再次释放跟着主招；反击、专属派生照旧随机
static func crit_verdict(logic, u) -> int:
	if not (u is XActor) or int(u.actor_id) != 32:
		return 0
	var f := XTianqiWeakAffix._frame(logic) if XTianqiWeakAffix._active(logic) else {}
	if not f.has("w32") or not is_same(f.user, u) or not XTianqiWeakAffix.kind(logic) in [XTianqiWeakAffix.ROOT, XTianqiWeakAffix.FOLLOW, XTianqiWeakAffix.RECAST]:
		return 0
	return int(f.w32)


## 暴击倍率里要扣掉的部分（强袭满了的那一招：多出 1 倍的部分按 crit_pct%）
static func crit_cut(logic, a, mult: float) -> float:
	if logic == null or crit_verdict(logic, a) != 1:
		return 0.0
	return maxf(0.0, mult - 1.0) * (100 - _p("w32", "crit_pct", 90)) / 100.0


## 这一招的公式读不读 SHAPE 的 pct：改写过的技能、通用书、我方 1 号普攻
static func takes_pct(skill: Dictionary, u) -> bool:
	var m := str(skill.get("damage", {}).get("formulaProgram", {}).get("module", ""))
	return m != "" and m in [XTianqiSkills.MODULE, XTianqiGeneralBooks.MODULE] or XTianqiSkills.attack1_applies(skill, u)


## 这一份招转成的元素（没有＝0）
static func element_of(item: Dictionary) -> int:
	return int(item.get(SHAPE, {}).get("el", 0)) if item.has(SHAPE) else 0


## _formula：转属打中弱点时再乘几成（没写＝1）
static func weak_mult(sh: Dictionary, b) -> float:
	if not sh.has("weak_pct") or not (b is XEnemy):
		return 1.0
	return int(sh.weak_pct) / 100.0 if str(XTianqiElements.element_rate_for(b, int(sh.get("el", 0)), true).kind) == "converted_weak" else 1.0


## 行动序列第 seg 段（0 起）：多出来的几段用另一份系数。{}＝照原样
static func seg_view(skill: Dictionary, seg: int) -> Dictionary:
	var sh: Dictionary = skill.get(SHAPE, {})
	if not sh.has("tail_from") or seg < int(sh.tail_from):
		return {}
	var c := skill.duplicate()
	c[SHAPE] = sh.duplicate()
	c[SHAPE].pct = int(sh.tail_pct)
	return c


## 掷完浮动后要再加多少：月圆翻到上半段、月缺翻到下半段（三角分布对称，取绝对值就是那一半的条件分布；不多抽随机）
static func moon_shift(item: Dictionary, base: float, rolled: float) -> float:
	var m := str(item.get(SHAPE, {}).get("moon", "")) if item.has(SHAPE) else ""
	if m == "":
		return 0.0
	var d := absf(rolled - base) * (1.0 if m == "full" else -1.0) * (1.0 if base >= 0.0 else -1.0)
	return base + d - rolled


# ---- w10 美娜「先制猫步」 ----

class Meina:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		var id := int(skill.get("id", 0))
		if not XTianqiWeakC2B.HAN.has(id) or XBattleLogic.is_item(skill) or targets.is_empty():
			return {}
		var t = targets[0]
		var fast: bool = float(u.param(6)) > float(t.param(6))  # 相等算不快
		var pct := XTianqiWeakC2B._p("w10", "back_pct" if fast else "slow_pct", 130 if fast else 240)
		var stats := {}
		var own: Dictionary = XTianqiSkills.spec(id).get("damage", {}).get("stats", {})
		var plain: Dictionary = XTianqiSkills.spec(3644).get("damage", {}).get("stats", {})
		for k in own:
			stats[k] = pct / 100.0 * float(own[k]) / float(plain.get(k, own[k]))  # 弑神版加成照原比例
		var c := XTianqiWeakB1B._copy(skill, {"stats": stats})
		if fast:
			var back: Dictionary = XDB.rec("Skills", int(XTianqiWeakC2B.HAN[id]))
			c.yepSeq = (back.get("yepSeq", {}) as Dictionary).duplicate(true)
			c.tpGain = back.get("tpGain", 0)
			c.animationId = back.get("animationId", 0)
			return {"skill": c, "targets": targets, "logs": [XTianqiWeakC2B._say("先制猫步：抢在 %s 之前，绕背连刺！" % XTianqiWeakC2B._name(t))]}
		f.w10_slow = true
		return {"skill": c, "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not bool(f.get("w10_slow", false)) or not XTianqiWeakC2B.wears(logic, u, "w10"):
			return []
		XTianqiWeakAffix.stock(logic, u, "w10").on = true  # 换下、倒下时 dropped 收状态
		XTianqiWeakC2B._self_state(logic, u, XTianqiWeakC2B._p("w10", "state", 10845), XTianqiWeakC2B._p("w10", "turns", 2))
		return [XTianqiWeakC2B._say("先制猫步：%s 身形加快" % XTianqiWeakC2B._name(u))]

	func dropped(logic, a) -> void:
		XTianqiWeakC2B._drop_state(logic, a, XTianqiWeakC2B._p("w10", "state", 10845))


# ---- w12 斯盖「变色龙」 ----

class Sigai:
	const CLAWS := [65, 318, 2839]

	func reshape(logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		var el := int(XTianqiWeakAffix.stock(logic, u, "w12").get("el", 0))
		if el <= 0 or not XTianqiWeakB1B._is(skill, CLAWS):
			return {}
		return {"skill": XTianqiWeakB1B._copy(skill, {"el": el, "weak_pct": XTianqiWeakC2B._p("w12", "weak_pct", 85)}), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if XTianqiWeakC2B._sid(f) != 66 or not XTianqiWeakC2B.wears(logic, u, "w12") or (f.get("hits", []) as Array).is_empty():
			return []
		var t = f.hits[0].target
		var weak: Array = XTianqiElements.enemy_profile(t, logic, logic.state).get("weak", [])
		var el := int(weak[0]) if not weak.is_empty() else 0
		XTianqiWeakAffix.stock(logic, u, "w12").el = el
		if el <= 0:
			return [XTianqiWeakC2B._say("变色龙：%s 没有弱点，龙爪保持物理" % XTianqiWeakC2B._name(t))]
		return [XTianqiWeakC2B._say("变色龙：探明 %s 畏%s，龙爪随之变色" % [XTianqiWeakC2B._name(t), XTianqiElements.element_name(el)])]

	func badge(logic, b) -> String:
		if not XTianqiWeakC2B.wears(logic, b, "w12"):
			return ""
		var el := int(XTianqiWeakAffix.stock(logic, b, "w12").get("el", 0))
		return "变色·%s" % XTianqiElements.element_name(el) if el > 0 else ""


# ---- w20 伯伦希尔「超·武神强踢」 ----

class Bolun:
	const KICKS := [530, 4852, 4853]

	func reshape(_logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB1B._is(skill, KICKS) or XConfusion.confused(u):  # 混乱时踢的可能是队友：不清 TP、不加段
			return {}
		var n := mini(XTianqiWeakC2B._p("w20", "max", 6), floori(maxf(0.0, float(u.tp)) / XTianqiWeakC2B._p("w20", "per", 10)))
		u.tp = 0.0  # 零头一起清；保留 TP 的效果挡不住
		if n <= 0:
			return {}
		var base := 0
		for c in skill.get("yepSeq", {}).get("target", []):
			if str(c[0]) == "action effect":
				base += 1
		var cast := XTianqiWeakB1B._copy(skill, {"tail_from": base, "tail_pct": XTianqiWeakC2B._p("w20", "pct", 60)}, [{"op": "add_effects", "n": n}])
		return {"skill": cast, "targets": targets, "logs": [XTianqiWeakC2B._say("超·武神强踢：倾尽斗气，追加 %d 段！" % n)]}


# ---- w32 涅斐莉「强袭之力」 ----

class Niefeili:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		var d: Dictionary = skill.get("damage", {})
		if XBattleLogic.is_item(skill) or not int(d.get("type", 0)) in [1, 5] or not bool(d.get("critical", false)):
			return {}
		var t = f.get("main")
		if t == null:
			t = targets[0] if not targets.is_empty() else null
		if t == null or t.is_actor() == u.is_actor():
			return {}
		var rate: float = logic.item_cri(u, skill, t)  # 已扣掉目标的暴击闪避
		var s := XTianqiWeakAffix.stock(logic, u, "w32")
		if rate >= 1.0:  # 本来就必暴：不碰暴击（不设 f.w32），攒满换威力
			if not XTianqiWeakC2B.takes_pct(skill, u):
				return {}  # 公式读不到威力改写的招：不攒也不扣，免得白吞
			var w := float(s.get("v", 0.0)) + XTianqiWeakC2B._p("w32", "full_add", 50)
			s.v = w - 100.0 if w >= 100.0 else w
			if w < 100.0:
				return {}
			var pct := XTianqiWeakC2B._p("w32", "full_pct", 115)
			return {"skill": XTianqiWeakB1B._copy(skill, {"pct": pct}), "targets": targets, "logs": [XTianqiWeakC2B._say("强袭之力：威力 +%d%%！" % (pct - 100))]}
		var v := float(s.get("v", 0.0)) + rate * 100.0
		f.w32 = 1 if v >= 100.0 else -1
		s.v = v - 100.0 if v >= 100.0 else v
		return {"skill": skill, "targets": targets, "logs": [XTianqiWeakC2B._say("强袭之力：必定暴击！")]} if f.w32 == 1 else {}

	func badge(logic, b) -> String:
		return "强袭 %d%%" % floori(float(XTianqiWeakAffix.stock(logic, b, "w32").get("v", 0.0))) if XTianqiWeakC2B.wears(logic, b, "w32") else ""


# ---- w52 孙悟空「小元气弹」 ----

static func qi(logic, a) -> int:
	return int(XTianqiWeakAffix.stock(logic, a, "w52").get("v", 0))


static func alone(logic) -> bool:
	return logic.actors.filter(func(x): return x.is_alive()).size() <= 1


class Wukong:
	func turn_begin(logic) -> void:
		var a = XTianqiWeakB1C._holder(logic, "w52")
		if a != null and not XTianqiWeakC2B.alone(logic):
			a.cooldowns.erase(XTianqiWeakC2B.BALL)  # 独自一人时进的冷却，队友起来后作废；回合中途起来的在 root_end 清

	func root_skill(logic, f: Dictionary, skill) -> void:
		var u = f.get("user")
		if u is XActor and logic.actors.has(u) and skill is Dictionary and not XBattleLogic.is_item(skill) and not int(skill.get("id", 0)) in [XBattleLogic.GUARD_SKILL, 7]:
			f.w52 = not XTianqiWeakC2B.alone(logic)  # 防御、待机、用道具不算出手；只剩一人时没有队友可借，也不给自己加

	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB1B._is(skill, XTianqiWeakC2B.BALL) or XTianqiWeakC2B.alone(logic):
			return {}
		var s := XTianqiWeakAffix.stock(logic, u, "w52")
		var full := XTianqiWeakC2B._p("w52", "full", 24)
		if int(s.get("v", 0)) >= full:
			s.v = int(s.v) - full
			return {"skill": skill, "targets": targets, "logs": [XTianqiWeakC2B._say("众人元气汇聚，元气弹完全体！")]}
		s.v = maxi(0, int(s.get("v", 0)) - XTianqiWeakC2B._p("w52", "small", 8))
		f.w52_small = true
		var x := XTianqiWeakC2B._p("w52", "small_pct", 170) / 100.0
		return {"skill": XTianqiWeakB1B._copy(skill, {"stats": {"atk": x, "mat": x}}, [{"op": "keep_effects", "n": 1}]), "targets": targets,
			"logs": [XTianqiWeakC2B._say("小元气弹！")]}

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB1C._holder(logic, "w52")
		if a != null and not XTianqiWeakC2B.alone(logic):
			a.cooldowns.erase(XTianqiWeakC2B.BALL)
		if a != null and bool(f.get("w52", false)) and XTianqiWeakAffix.take_turn(logic, a, "w52", XTianqiWeakC2B._p("w52", "per_turn", 4)):
			var s := XTianqiWeakAffix.stock(logic, a, "w52")
			s.v = mini(XTianqiWeakC2B._p("w52", "full", 24), int(s.get("v", 0)) + 1)
		return []

	func badge(logic, b) -> String:
		return "元气 %d/%d" % [XTianqiWeakC2B.qi(logic, b), XTianqiWeakC2B._p("w52", "full", 24)] if XTianqiWeakC2B.wears(logic, b, "w52") else ""


# ---- w58 小青「外门剑法精通」 ----

## 外门招：通用技能书表里的主动伤害技（本门招都在 skill_rework，不在这张表）；书上招自己变出来的下一式也算
static func is_outside(id: int) -> bool:
	if not XTianqiGeneralBooks.has(id) or not XTianqiGeneralBooks.spec(id).has("damage"):
		return false
	var r := XDB.rec("Skills", id)
	return int(r.get("damage", {}).get("type", 0)) in [1, 5] and int(r.get("stypeId", 0)) in [1, 2]


static func has_sword(a) -> bool:
	return a.equips.any(func(e): return e is Dictionary and str(e.get("kind", "")) == "weapon" and int(e.get("wtypeId", 0)) == 2)


class Xiaoqing:
	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not XTianqiWeakC2B.wears(logic, u, "w58") or not XTianqiWeakC2B.is_outside(XTianqiWeakC2B._sid(f)) or not XTianqiWeakC2B.has_sword(u):
			return []
		var t = f.get("main")  # 全体招也只认排第一的主目标：它闪避了、别人中了，照共用口径不追、不换人
		if t == null or XTianqiWeakAffix.hits_on(f, t) <= 0 or not XTianqiWeakAffix.legal(logic, t) or not XTianqiWeakAffix.take_turn(logic, u, "w58"):
			return []  # 没打中、主目标已倒：不追、不占次数
		var cast := XTianqiWeakB1B._copy(XDB.rec("Skills", XTianqiWeakC2B._p("w58", "cast", 2108)), {"stats": {"atk": XTianqiWeakC2B._p("w58", "pct", 100) / 100.0}})
		cast.tpGain = 0
		var logs := [XTianqiWeakC2B._say("外门剑法精通：剑气随招而至！")]
		logs.append_array(XTianqiWeakB1B._derive(logic, u, cast, [t]))
		return logs


# ---- w97 赤狐「赤狐真体」 ----

class Chihu:
	func _state() -> int:
		return XTianqiWeakC2B._p("w97", "state", 10846)

	func root_skill(logic, f: Dictionary, _skill) -> void:
		var u = f.get("user")
		if XTianqiWeakC2B.wears(logic, u, "w97"):
			f.w97 = u.state_ids.has(_state())  # 出手那一刻是不是真体：收尾时状态可能已经没了

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not XTianqiWeakC2B.wears(logic, u, "w97") or not XTianqiWeakAffix.prereq(u, XTianqiWeakAffix.entry("w97")):
			return []
		match XTianqiWeakC2B._sid(f):
			7059:
				XTianqiWeakAffix.stock(logic, u, "w97").on = true
				XTianqiWeakC2B._self_state(logic, u, _state(), XTianqiWeakC2B._p("w97", "turns", 3))
				return [XTianqiWeakC2B._say("%s 现出赤狐真体！" % XTianqiWeakC2B._name(u))]
			7057:
				if not bool(f.get("w97", false)):
					return []
				var v := minf(XTianqiWeakC2B._dealt(f, u) * XTianqiWeakC2B._p("w97", "heal_pct", 10) / 100.0, float(u.mhp) * XTianqiWeakC2B._p("w97", "cap_pct", 20) / 100.0)
				# T963 P2-1：赤狐「赤狐真体」是吸取伤害回血，不吃受疗；关总开关退回旧写法
				var raw := XTianqiCombat.heal_amount(u, floorf(v), "drain", logic.state) if XTianqiCombat.HEAL_REC_UNIFY else floorf(v * u.rec)
				var got := XTianqiWeakB2.heal_once(logic, u, u, raw)
				return [XTianqiWeakC2B._say("赤狐真体：%s 吸取生命 %d" % [XTianqiWeakC2B._name(u), got])] if got > 0 else []
		return []

	func dropped(logic, a) -> void:
		XTianqiWeakC2B._drop_state(logic, a, _state())


# ---- w156 嫦娥「阴晴圆缺」 ----

## 这一回合是月圆（单数回合）吗：turn 从 1 起
static func full_moon(logic) -> bool:
	return maxi(1, int(logic.turn)) % 2 == 1


class Change:
	const DANCES := [10035, 10558]

	func reshape(logic, f: Dictionary, _u, skill: Dictionary, targets: Array) -> Dictionary:
		if not XTianqiWeakB1B._is(skill, DANCES):
			return {}
		var full := XTianqiWeakC2B.full_moon(logic)
		f.w156_new = not full
		return {"skill": XTianqiWeakB1B._copy(skill, {"moon": "full", "pct": XTianqiWeakC2B._p("w156", "full_pct", 95)} if full else {"moon": "new"}), "targets": targets,
			"logs": [XTianqiWeakC2B._say("月圆：弦月乱舞取高位伤害" if full else "月缺：弦月乱舞化作月华")]}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not bool(f.get("w156_new", false)) or not XTianqiWeakC2B.wears(logic, u, "w156"):
			return []
		var v := minf(XTianqiWeakC2B._dealt(f, u) * XTianqiWeakC2B._p("w156", "heal_pct", 5) / 100.0, float(u.mhp) * XTianqiWeakC2B._p("w156", "cap_pct", 20) / 100.0)
		var list: Array = logic.actors.filter(func(x): return XTianqiWeakAffix.legal(logic, x))
		var got := 0
		for x in list:
			got += XTianqiWeakB2.heal_once(logic, u, x, v / list.size() * x.rec)
		return [XTianqiWeakC2B._say("月华洒落，全队回复生命 %d" % got)] if got > 0 else []

	func badge(logic, b) -> String:
		return ("月圆" if XTianqiWeakC2B.full_moon(logic) else "月缺") if XTianqiWeakC2B.wears(logic, b, "w156") else ""
