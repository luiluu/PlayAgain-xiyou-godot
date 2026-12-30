class_name XTianqiWeakB1C
extends RefCounted
## 【cc·T857·未经审查】天启篇弱者专属词条卡 1C（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第六节；核查报告/T589_v0.6复审）。
## 四人：w36 至尊宝「一根猴毛·火」、w37 天蓬元帅「天蓬神力」、w78 十三娘「万丝缠身」、w80 白起「长平先赊刀」。43 露丝、87 张无忌等 T850。
## 地基在 XTianqiWeakAffix（作用域、根、次数、角标出口）；数值在 weak_affix_table.json 各条的 b1c 里，条目默认关。四条都要角色卡开着（cards_on）。
##
## 战斗里换形态走 view（battle_skills 列表和 act 开头各过一次）：复制一份技能打上标记，界面选目标、自动战斗、伤害预演、结算、再次释放
## 都读这一份，所以首放是什么形态，再放就是什么形态；spec_of 按标记给 _formula 换系数。
##
## w36：回合开始时把真火给出战栏里第一个有火系招的队友（原持印人倒下、离场才换）。他主动出手的火系那一根收尾时，至尊宝对打中的敌人至多两名
##   各追一次横扫千军 1090（每段＝现行半伤后的物攻×1 再 × pct%）。每回合 1 次；被控不追不扣。有持印人时，他自己的招不挂印记、印记不再带出横扫。
## w37：主动放神霄净世诀 1098，按 TP 的加伤减半；耗光那一刻的 TP × give_pct%（封顶 give_cap）存成余气（1 份，新的盖旧的），
##   之后第一个轮到行动、动得了的队友在选招之前拿到（直接加，不算治疗、不触发别人的回气）。
## w78：缠意满 6 层时独穹（3743～3748）变单体三段、每段魔攻×mpct%、不吃缠意加成；放出去就散 3 层，这一招不加层。
## w80：3～5 点杀气、没欠债时断天休按 +loan_pct% 放，手上的杀气全付掉，差的点数只欠 owe 点（v0.6 原是差几点欠几点，首领战里从来不值得赊，项目经理cc 12-23 准改）；以后得的杀气先还债；没还清不能再放；每欠 1 点受到的伤害 +taken_pct%。

const MARK := "_tq_b1c"
const NET := "net"
const LOAN := "loan"
const QUIET := "quiet"
const LAYER_FULL := 6
const NETS := [3743, 3744, 3745, 3746, 3747, 3748]
const SKY := 1098
const LOAN_SKILL := 4450
const FIRE_SKILLS := [1083, 1086]
const CHASE := 1090

static var _installed := false
static var _views := {}  # "技能号|形态" → [原记录, 数值签名, 换过的记录]
static var _specs := {}  # 同上 → [原规格, 数值, 换过的规格]
static var _battle: WeakRef = null  # 承伤乘区拿不到 logic，认这一场


static func install() -> void:
	if _installed:
		return
	_installed = true
	XTianqiWeakAffix.register("w36", Monkey.new())
	XTianqiWeakAffix.register("w37", Marshal.new())
	XTianqiWeakAffix.register("w78", Silk.new())
	XTianqiWeakAffix.register("w80", Baiqi.new())


## XTianqiWeakAffix.start 末尾
static func battle_start(logic) -> void:
	_battle = weakref(logic) if XTianqiWeakAffix._active(logic) else null
	if _battle == null:
		return
	for a in logic.actors:
		if wears(logic, a, "w36"):
			pick_bearer(logic, a)


static func battle_end() -> void:
	_battle = null


static func wears(logic, a, key: String) -> bool:
	return a is XActor and logic != null and XTianqiWeakAffix.active_keys(logic, a).has(key) and XTianqiSkills.cards_on(logic.state)


static func _p(key: String, name: String, def: int) -> int:
	return int(XTianqiWeakAffix.entry(key).get("b1c", {}).get(name, def))


static func _holder(logic, key: String):
	if logic == null:
		return null
	for a in logic.actors:
		if wears(logic, a, key):
			return a
	return null


static func _queue(logic, text: String) -> void:
	var st := XTianqiWeakAffix._store(logic)
	if not st.has("b1c_logs"):
		st.b1c_logs = []
	st.b1c_logs.append(XTianqiWeakAffix.say(text))


static func take_logs(logic) -> Array:
	if not XTianqiWeakAffix._active(logic):
		return []
	var st := XTianqiWeakAffix._store(logic)
	var out: Array = st.get("b1c_logs", [])
	st.b1c_logs = []
	return out


# ---- 形态 ----

## 这个人此刻放这招是哪种形态（""＝原样）
static func form_of(logic, a, id: int) -> String:
	if NETS.has(id):
		return NET if wears(logic, a, "w78") and layers(a) >= LAYER_FULL else ""
	if id == LOAN_SKILL:
		if not wears(logic, a, "w80") or debt(logic, a) > 0:
			return ""
		var q := qi(logic)
		return LOAN if q >= _p("w80", "min", 3) and q < _cap(a) else ""
	if FIRE_SKILLS.has(id):
		return QUIET if masks_mark(logic, a) else ""
	return ""


## battle_skills 列表、act 开头都过这里：换形态的给换过的那一份，其余原样。传进来的已经换过形态就先还原再判
static func view(logic, a, skill):
	if not (skill is Dictionary) or not (a is XActor) or not XTianqiWeakAffix._active(logic) or XBattleLogic.is_item(skill):
		return skill
	var id := int(skill.get("id", 0))
	if skill.has(MARK):
		var h = _views.get("%d|%s" % [id, skill[MARK]])
		skill = h[0] if h is Array else XTianqiWeakAffix.skill_view(XDB.rec("Skills", id), a)
	if not (NETS.has(id) or id == LOAN_SKILL or FIRE_SKILLS.has(id)):
		return skill
	var form := form_of(logic, a, id)
	if form == "":
		return skill
	var key := "%d|%s" % [id, form]
	var sig := "%d|%d" % [_p("w78", "mpct", 250), _p("w80", "loan_pct", 50)]
	var hit = _views.get(key)
	if hit is Array and is_same(hit[0], skill) and str(hit[1]) == sig:
		return hit[2]
	var v: Dictionary = (skill as Dictionary).duplicate(true)
	v[MARK] = form
	match form:
		NET:
			v.scope = 1
			v.note = XTianqiWeakAffix._proj_note(str(v.get("note", "")), {"header": {"对象": "单个敌人"},
				"text": {"每个敌人每段": "每段", "×60%": "×%d%%" % _p("w78", "mpct", 250), "；本场缠意每层 +5%（上限 6 层）": ""}})
			v.meta = XTianqiSkills.parse_meta(v.note)
		QUIET:
			if v.get("yepSeq") is Dictionary:
				for ph in v.yepSeq:
					if v.yepSeq[ph] is Array:
						v.yepSeq[ph] = XTianqiSkills._seq_edit(v.yepSeq[ph], [{"op": "drop_if", "match": "includes(1089)"}])
	_views[key] = [skill, sig, v]
	return v


## XTianqiSkills._formula 取规格：带形态标记的招换系数、天蓬的神霄净世诀 TP 加伤减半；其余就是 spec(id)
static func spec_of(a, item: Dictionary) -> Dictionary:
	var id := int(item.get("id", 0))
	var sp := XTianqiSkills.spec(id)
	var form := str(item.get(MARK, ""))
	if id == SKY and str(XTianqiWeakAffix.proj_of(a, SKY).get("key", "")) == "w37":
		form = "sky"
	if form == "" or form == QUIET or not sp.has("damage"):
		return sp
	var n := _p("w78", "mpct", 250) if form == NET else (_p("w80", "loan_pct", 50) if form == LOAN else _p("w37", "tp_pct", 50))
	var key := "%d|%s" % [id, form]
	var hit = _specs.get(key)
	if hit is Array and is_same(hit[0], sp) and int(hit[1]) == n:
		return hit[2]
	var out: Dictionary = sp.duplicate(true)
	match form:
		NET:
			out.damage = {"stats": {"mat": 1}, "coef": n / 100.0}  # 不吃缠意加成
		LOAN:
			out.damage.conds = [{"if": "always", "mult": 1.0 + n / 100.0}]  # 不算攒满 6 点
		"sky":
			for c in out.damage.get("conds", []):
				if str(c.get("if", "")) == "self_tp":
					c.per = float(c.per) * n / 100.0
					c.cap = float(c.cap) * n / 100.0
	_specs[key] = [sp, n, out]
	return out


# ---- w36 至尊宝「一根猴毛·火」 ----

static func _is_fire(skill, a) -> bool:
	return skill is Dictionary and int(skill.get("damage", {}).get("type", 0)) in [1, 2, 5, 6] and XDamage.action_elements(skill, a).has(XZhenhuo.FIRE)


static func bearer(logic, a):
	var b = XTianqiWeakAffix.stock(logic, a, "w36").get("bearer")
	return b if b != null and is_instance_valid(b) else null


## 真火给出战栏里第一个有火系招的队友；原来的人还在场、活着就不换。前置：他学了「真火印记」1089（没学就没有东西可换）
static func pick_bearer(logic, a) -> void:
	var s := XTianqiWeakAffix.stock(logic, a, "w36")
	var old = bearer(logic, a)
	if old != null and logic.actors.has(old) and old.is_alive() and XZhenhuo.is_owner(a):
		return
	s.bearer = null
	if not XZhenhuo.is_owner(a):
		return
	for x in logic.actors:
		if is_same(x, a) or not (x is XActor) or not x.is_alive():
			continue
		if logic.battle_skills(x).any(func(k): return int(k.get("scope", 0)) in [1, 2, 3, 4, 5, 6] and _is_fire(k, x)):
			s.bearer = x
			_queue(logic, "一缕真火化入 %s 的招式" % x.display_name())
			return


## 有持印人时：他自己的招不挂印记、印记不带出横扫（没有火系队友照原样）
static func masks_mark(logic, a) -> bool:
	return wears(logic, a, "w36") and bearer(logic, a) != null


## 专属派生：以 u 的名义把 cast 打满段数，伤害 ×pct%。根收尾时这一根已是 DERIVED：不连锁、打混子不记账
static func _strike(logic, u, cast: Dictionary, t, pct: int) -> Array:
	var gs := XTianqiSkills._fstore(logic)
	gs.depth = int(gs.get("depth", 0)) + 1
	var prev := XTianqiSkills.follow_scale
	XTianqiSkills.follow_scale = pct / 100.0
	var out: Array = XTianqiSkills._cast(logic, u, cast, [t])
	XTianqiSkills.follow_scale = prev
	gs.depth = int(gs.depth) - 1
	return out


class Monkey:
	func turn_begin(logic) -> void:
		var a = XTianqiWeakB1C._holder(logic, "w36")
		if a != null:
			XTianqiWeakB1C.pick_bearer(logic, a)

	func root_skill(logic, f: Dictionary, skill) -> void:
		var a = XTianqiWeakB1C._holder(logic, "w36")
		if a != null and is_same(f.get("user"), XTianqiWeakB1C.bearer(logic, a)):
			f.w36 = XTianqiWeakB1C._is_fire(skill, f.user)

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB1C._holder(logic, "w36")
		if a == null or not bool(f.get("w36", false)) or not is_same(f.get("user"), XTianqiWeakB1C.bearer(logic, a)):
			return []
		var list := []
		for h in f.get("hits", []):
			if h.target is XEnemy and h.target.is_alive() and not list.has(h.target) and list.size() < XTianqiWeakB1C._p("w36", "targets", 2):
				list.append(h.target)
		if list.is_empty() or not logic.can_move(a) or not XTianqiWeakAffix.take_turn(logic, a, "w36"):
			return []  # 打中的都倒了、他被控：不追，不扣次数
		var logs := [XTianqiWeakAffix.say("真火引路，%s 横扫而至！" % a.display_name())]
		var cast: Dictionary = XTianqiWeakAffix.skill_view(XDB.rec("Skills", XTianqiWeakB1C.CHASE), a)
		for t in list:
			if t.is_alive() and a.is_alive():
				logs.append_array(XTianqiWeakB1C._strike(logic, a, cast, t, XTianqiWeakB1C._p("w36", "pct", 80)))
		return logs

	func badge(logic, x) -> String:
		var a = XTianqiWeakB1C._holder(logic, "w36")
		return "真火" if a != null and is_same(XTianqiWeakB1C.bearer(logic, a), x) else ""


# ---- w37 天蓬元帅「天蓬神力」 ----

## XTianqiSkills.end_action 清 TP 之前：记下主动神霄净世诀这一根耗掉多少
static func note_drain(logic, u, skill, tp: float) -> void:
	if not (skill is Dictionary) or int(skill.get("id", 0)) != SKY or not wears(logic, u, "w37"):
		return
	var f := XTianqiWeakAffix._frame(logic)
	if not f.is_empty() and is_same(f.user, u) and XTianqiWeakAffix.kind(logic) == XTianqiWeakAffix.FOLLOW:
		f.w37 = maxf(0.0, tp)


static func spare(logic, a) -> int:
	return int(XTianqiWeakAffix.stock(logic, a, "w37").get("tp", 0))


## next_subject 取出行动者、还没选招：余气给第一个轮到、动得了的队友。动不了的顺延
static func turn_ready(logic, b) -> void:
	if not (b is XActor) or not XTianqiWeakAffix._active(logic):
		return
	var a = _holder(logic, "w37")
	if a == null or is_same(a, b) or spare(logic, a) <= 0:
		return
	if not logic.can_move(b) or XTianqiElementEffects.pending_skip(logic, b):
		return
	var n := spare(logic, a)
	XTianqiWeakAffix.stock(logic, a, "w37").tp = 0
	var before := float(b.tp)
	b.tp = minf(maxf(before, float(b.max_tp())), before + n)
	_queue(logic, "%s 得余气，TP +%d" % [b.display_name(), int(float(b.tp) - before)])


class Marshal:
	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not f.has("w37") or not XTianqiWeakB1C.wears(logic, u, "w37"):
			return []
		var n := mini(XTianqiWeakB1C._p("w37", "give_cap", 50), floori(float(f.w37) * XTianqiWeakB1C._p("w37", "give_pct", 50) / 100.0))
		if n <= 0:
			return []
		XTianqiWeakAffix.stock(logic, u, "w37").tp = n  # 只存 1 份，新的盖旧的
		return [XTianqiWeakAffix.say("%s 留下余气 %d，待下一位队友承接" % [u.display_name(), n])]

	func badge(logic, x) -> String:
		if not XTianqiWeakB1C.wears(logic, x, "w37"):
			return ""
		var n := XTianqiWeakB1C.spare(logic, x)
		return "余气 %d" % n if n > 0 else ""


# ---- w78 十三娘「万丝缠身」 ----

static func _layer_cond() -> Dictionary:
	for c in XTianqiSkills.spec(NETS[0]).get("damage", {}).get("conds", []):
		if str(c.get("if", "")) == "cast_count":
			return c
	return {}


## 开局就有的层数（心绕 2 层）
static func _layer_offset(a, c: Dictionary) -> int:
	var n := 0
	for k in c.get("offset_with", {}):
		if XTianqiSkills.owns(a, k):
			n += int(c.offset_with[k])
	return n


## 缠意层数（同 _cond 的 cast_count：本场放过的次数＋开局层数，封顶 6）
static func layers(a) -> int:
	var c := _layer_cond()
	var m: Dictionary = a.get_meta("xtq_casts") if a.has_meta("xtq_casts") else {}
	var n := _layer_offset(a, c)
	for id in c.get("of", []):
		n += int(m.get(int(id), 0))
	return mini(LAYER_FULL, n)


static func set_layers(a, n: int) -> void:
	var c := _layer_cond()
	var m: Dictionary = a.get_meta("xtq_casts") if a.has_meta("xtq_casts") else {}
	for id in c.get("of", []):
		m.erase(int(id))
	m[NETS[0]] = n - _layer_offset(a, c)  # 开局那几层照给，只改本场攒的
	a.set_meta("xtq_casts", m)


class Silk:
	func root_skill(logic, f: Dictionary, skill) -> void:
		var u = f.get("user")
		if not (skill is Dictionary) or str(skill.get(XTianqiWeakB1C.MARK, "")) != XTianqiWeakB1C.NET or not XTianqiWeakB1C.wears(logic, u, "w78"):
			return
		var left := XTianqiWeakB1C.LAYER_FULL - XTianqiWeakB1C._p("w78", "spend", 3)
		XTianqiWeakB1C.set_layers(u, left)  # 出手记次已经 +1，这里直接定成剩下的层数：这一招不加层
		f.w78 = left

	func root_end(_logic, f: Dictionary) -> Array:
		return [XTianqiWeakAffix.say("万丝收拢，缠意剩 %d 层" % int(f.w78))] if f.has("w78") else []

	func badge(logic, x) -> String:
		if not XTianqiWeakB1C.wears(logic, x, "w78"):
			return ""
		var n := XTianqiWeakB1C.layers(x)
		return "缠意 %d/%d" % [n, XTianqiWeakB1C.LAYER_FULL] if n > 0 else ""


# ---- w80 白起「长平先赊刀」 ----

static func _charge_of(a) -> Dictionary:
	return XTianqiSkills.data().get("actors", {}).get(str(int(a.actor_id)), {}).get("charge", {})


static func _cap(a) -> int:
	return int(_charge_of(a).get("cap", 6))


static func _qi_var() -> int:
	return int(XTianqiSkills.data().get("actors", {}).get("80", {}).get("charge", {}).get("var", 369))


static func qi(logic) -> int:
	return int(logic.state.variable(_qi_var()))


static func debt(logic, a) -> int:
	return int(XTianqiWeakAffix.stock(logic, a, "w80").get("debt", 0))


## can_use：没还清不能放断天休（手动、自动同样）
static func blocks(logic, a, skill) -> bool:
	return skill is Dictionary and int(skill.get("id", 0)) == LOAN_SKILL and not XBattleLogic.is_item(skill) and wears(logic, a, "w80") and debt(logic, a) > 0


## XTianqiSkills._charge：这一招是赊的吗（首放时定下的形态）
static func is_loan(logic, u, skill) -> bool:
	return skill is Dictionary and str(skill.get(MARK, "")) == LOAN and wears(logic, u, "w80")


## 赊一刀欠多少：差的点数，最多 owe 点
static func borrow(logic, u, n: int) -> void:
	n = mini(n, _p("w80", "owe", 1))
	XTianqiWeakAffix.stock(logic, u, "w80").debt = n
	_queue(logic, "先赊后斩，%s 欠下杀气 %d 点" % [u.display_name(), n])


## 得到 n 点杀气：先还债，返回剩下能攒的
static func repay(logic, u, n: int) -> int:
	if n <= 0 or not wears(logic, u, "w80"):
		return n
	var d := debt(logic, u)
	var k := mini(d, n)
	if k > 0:
		XTianqiWeakAffix.stock(logic, u, "w80").debt = d - k
		_queue(logic, "%s 偿还杀气 %d 点，%s" % [u.display_name(), k, "尚欠 %d 点" % (d - k) if d > k else "债已还清"])
	return n - k


## XTianqiSkills._var_add：别人给的杀气（曼德斯）也先还债
static func repay_var(logic, vid: int, n: int) -> int:
	if logic == null or vid != _qi_var():
		return n
	var a = _holder(logic, "w80")
	return repay(logic, a, n) if a != null else n


## 承伤乘区（XDamage、四骑士出伤处）：每欠 1 点 +taken_pct%
static func taken_mult(b) -> float:
	if _battle == null or not (b is XActor) or int(b.actor_id) != 80:
		return 1.0
	var logic = _battle.get_ref()
	if logic == null or not wears(logic, b, "w80"):
		return 1.0
	return 1.0 + debt(logic, b) * _p("w80", "taken_pct", 5) / 100.0


class Baiqi:
	func turn_begin(logic) -> void:
		XTianqiWeakAffix.stock(logic, XTianqiWeakB1C._holder(logic, "w80"), "w80")

	## XTianqiWeakAffix.unit：签名变了（换装、离场、倒下），旧库存作废前。倒下时债和杀气一起清
	func dropped(logic, a) -> void:
		if a.is_dead():
			logic.state.set_variable(XTianqiWeakB1C._qi_var(), 0)

	func badge(logic, x) -> String:
		if not XTianqiWeakB1C.wears(logic, x, "w80"):
			return ""
		var n := XTianqiWeakB1C.debt(logic, x)
		return "欠杀气 %d" % n if n > 0 else ""
