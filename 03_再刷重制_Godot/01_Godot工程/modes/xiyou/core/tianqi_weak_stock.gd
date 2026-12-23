class_name XTianqiWeakStock
extends RefCounted
## 【cc·T855·未经审查】天启篇弱者专属词条「攒放」共用件＋批 1A 六人（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第四、五、六节）。
## 地基在 XTianqiWeakAffix（作用域、根、事件类型、次数、角标出口）；数值全在 weak_affix_table.json 的条目里，条目默认关。
##
## 一、共用件（Keeper）：条目里写 stock，就有「攒几份、什么时候放、角标」：
##   stock {gain 哪些招攒, per 一次攒几份, cap 上限, cap_with {装备键: 上限}, once_turn 每自然回合只攒一次, over_tp 满了再攒改回多少 TP, gain_first 先攒再判放,
##          release 哪些招放, mask 拿走哪些原生追加招, label 角标名}；条目 need／ban：要学了、不能学的技能，不满足整条不生效（不攒、不放、不挡原生）。
##   一个人的处理对象继承 Keeper，只写 release(…)：放的时候打什么。
##   - 只认本人主动根的那一招（root_skill 记 stock_cast）：再次释放、技能追加、反击、专属派生、别人的行动都不攒不放。
##   - 攒和放都在根收尾（root_end，这次行动全部结算完、行动末减回合之后）；放出来的都是专属派生，不付费、不进冷却、不连锁。
##   - 份数放 XTianqiWeakAffix.stock（本场 unit）：换装、倒下、离场、战斗结束由地基清零，不写存档。
##   - 主目标已倒：打主目标的那部分作废、份数照样用掉，不换人（v0.6 第五节「目标倒了」）。
## 二、拿走原生的那一份：mask（XTianqiSkills.end_action 掷追加前去掉候选）、proj 的 pct／drop_if／drop_need（formula 与技能页同读一份）。
## 三、六人：w34 签弟「真·悔过书」、w57 龙马「吐纳太刀术」、w61 町甄「芝士雪豹」、w62 布兰博「土钉」、w73 塞西莉「蓄星·塞西莉」、w75 智甚「蓄星·智甚」。
##   放出来的伤害一律「原生那一招的记录 × 整数百分比」：mpct 是目标系数（魔攻／物攻的百分之几），除以卡上现行系数得倍率，底数改了伤害仍是 mpct；
##   pct 是照原生那一招的百分之几，底数改了跟着变。招式自带的条件加成、熟练度、饰品加成照原生。
## 与 v0.6 前提不同的两处（按现行代码保持比例，见交付单）：
##   - 幽光拔刀斩 5310／5312 现行序列打敌方全体（卡面写单个敌人），出刀照原生那一招的打法，原生将来改单体这里跟着变。
##   - 七星闪掷出八星以上时现行不收 TP（变招记录没写 TP），蓄星时每次七星闪的 TP 照那一次掷出的结果收，戴不戴一样。

static var _installed := false
## 这一刻不给自己挂的状态（町甄放雪豹时不再获得「雾蕴杀意」），battle_logic._push_rows 读
static var _muted := []


static func install() -> void:
	_muted = []
	if _installed:
		return
	_installed = true
	XTianqiWeakAffix.register("w34", Repent.new("w34"))
	XTianqiWeakAffix.register("w57", Breath.new("w57"))
	XTianqiWeakAffix.register("w61", Leopard.new("w61"))
	XTianqiWeakAffix.register("w62", Nails.new("w62"))
	XTianqiWeakAffix.register("w73", Meteors.new("w73"))
	XTianqiWeakAffix.register("w75", Stars.new("w75"))


# ---- 共用件 ----

static func spec(key: String) -> Dictionary:
	var v = XTianqiWeakAffix.entry(key).get("stock", {})
	return v if v is Dictionary else {}


## 这个人此刻带着生效的 key，且前置都满足
static func ready(logic, a, key: String) -> bool:
	return a is XActor and XTianqiWeakAffix.active_keys(logic, a).has(key) and XTianqiWeakAffix.prereq(a, XTianqiWeakAffix.entry(key)) \
		and XTianqiSkills.cards_on(logic.state)


static func holder(logic, key: String):
	if logic == null:
		return null
	for a in logic.actors:
		if ready(logic, a, key):
			return a
	return null


static func listed(list: Array, id: int) -> bool:
	return list.has(float(id)) or list.has(id)  # JSON 读进来是浮点


static func cap_of(a, key: String) -> int:
	var sp := spec(key)
	var cap := int(sp.get("cap", 0))
	for k in sp.get("cap_with", {}):
		if XTianqiSkills.owns(a, k):
			cap = maxi(cap, int(sp.cap_with[k]))
	return cap


static func count(logic, a, key: String) -> int:
	return int(XTianqiWeakAffix.stock(logic, a, key).get("n", 0))


## 攒 k 份，封顶；返回实际多了几份
static func add(logic, a, key: String, k: int) -> int:
	var s := XTianqiWeakAffix.stock(logic, a, key)
	var old := int(s.get("n", 0))
	s.n = clampi(old + k, 0, maxi(old, cap_of(a, key)))
	return int(s.n) - old


static func label(logic, a, key: String) -> String:
	return "%s %d/%d" % [str(spec(key).get("label", "")), count(logic, a, key), cap_of(a, key)]


static func say(text: String) -> Dictionary:
	return XTianqiWeakAffix.say(text)


## XTianqiSkills.end_action 掷追加前：戴着的专属拿走的那几招追加去掉（不掷、不占本回合追加次数）
static func mask(logic, u, cands: Array) -> Array:
	if cands.is_empty() or not XTianqiWeakAffix._active(logic):
		return cands
	for k in XTianqiWeakAffix.active_keys(logic, u):
		var m: Array = spec(k).get("mask", [])
		if not m.is_empty() and ready(logic, u, k):
			cands = cands.filter(func(c): return not listed(m, int(c[0].get("id", 0))))
	return cands


static func mutes(state_id: int) -> bool:
	return _muted.has(state_id)


## 原生那一招改成「对每个目标打 n 段」：动作只演一遍（留到第一段为止），条件段、打全体的段参数都去掉
static func with_segments(rec: Dictionary, n: int) -> Dictionary:
	var r: Dictionary = rec.duplicate(true)
	r.effects = []
	if r.get("yepSeq") is Dictionary and r.yepSeq.get("target") is Array:
		var out := []
		for c in r.yepSeq.target:
			if str(c[0]).to_lower() == "action effect":
				break
			if not str(c[0]).begins_with("if ") and str(c[0]) != "end":
				out.append(c)
		for i in n:
			out.append(["action effect", []])
			out.append(["wait", ["8"]])
		r.yepSeq.target = out
		r.yepSeq.whole = []
	else:
		r.repeats = n
	return r


## 卡上现行系数（tune 叠过之后）
static func coef(id: int) -> float:
	return maxf(0.0001, float(XTianqiSkills.spec(id).get("damage", {}).get("coef", 1.0)))


## 以 a 的名义放一次派生：伤害 × scale（同原生追加的写法；根收尾时这一根已是 DERIVED）
static func strike(logic, a, rec: Dictionary, targets: Array, scale: float) -> Array:
	targets = targets.filter(func(t): return XTianqiWeakAffix.legal(logic, t))
	if targets.is_empty() or a == null or not a.is_alive():
		return []
	var gs := XTianqiSkills._fstore(logic)
	gs.depth = int(gs.get("depth", 0)) + 1
	var prev := XTianqiSkills.follow_scale
	XTianqiSkills.follow_scale = scale
	var out: Array = XTianqiSkills._cast(logic, a, rec, targets)
	XTianqiSkills.follow_scale = prev
	gs.depth = int(gs.depth) - 1
	return out


## 这一根的主目标还能打就是它，否则 null
static func main_alive(logic, f: Dictionary):
	var t = f.get("main")
	return t if t is XEnemy and XTianqiWeakAffix.legal(logic, t) else null


## 攒放的处理对象：每人继承它，只写 release
class Keeper:
	var key := ""

	func _init(k: String) -> void:
		key = k

	func root_skill(logic, f: Dictionary, skill) -> void:
		if skill is Dictionary and not XBattleLogic.is_item(skill) and XTianqiWeakStock.ready(logic, f.get("user"), key):
			f.stock_cast = int(skill.get("id", 0))
			on_cast(logic, f.user, f)

	func root_end(logic, f: Dictionary) -> Array:
		var a = f.get("user")
		if not f.has("stock_cast") or not XTianqiWeakStock.ready(logic, a, key):
			return others(logic, f)
		var sp := XTianqiWeakStock.spec(key)
		var id := int(f.stock_cast)
		var logs := []
		if bool(sp.get("gain_first", false)):
			logs.append_array(_gain(logic, a, id, sp))
		if XTianqiWeakStock.listed(sp.get("release", []), id):
			logs.append_array(release(logic, a, f, XTianqiWeakStock.count(logic, a, key)))
		if not bool(sp.get("gain_first", false)):
			logs.append_array(_gain(logic, a, id, sp))
		return logs

	func _gain(logic, a, id: int, sp: Dictionary) -> Array:
		if not XTianqiWeakStock.listed(sp.get("gain", []), id):
			return []
		if bool(sp.get("once_turn", false)) and not XTianqiWeakAffix.take_turn(logic, a, key):
			return []
		if XTianqiWeakStock.add(logic, a, key, int(sp.get("per", 1)) + bonus(logic, a)) <= 0:
			return _overflow(logic, a, sp)
		return [XTianqiWeakStock.say(XTianqiWeakStock.label(logic, a, key))]

	## 已经满了还攒：条目写了 over_tp 就回这么多 TP（町甄；没写＝白攒）。TP 本来就满的不提示
	func _overflow(logic, a, sp: Dictionary) -> Array:
		var before := float(a.tp)
		if int(sp.get("over_tp", 0)) > 0 and a.is_alive() and before < a.max_tp():  # 原生几处回 TP 不封顶，已经超了的别截回来
			logic.sequence_gain(a, "TP", float(sp.over_tp))
		if float(a.tp) <= before:
			return []
		return [XTianqiWeakStock.say("%s已满，回复 %d 点 TP" % [str(sp.get("label", "")), int(a.tp - before)])]

	func badge(logic, b) -> String:
		if not XTianqiWeakStock.ready(logic, b, key) or XTianqiWeakStock.count(logic, b, key) <= 0:
			return ""
		return XTianqiWeakStock.label(logic, b, key)

	## 出手那一刻（付费之后、结算之前）
	func on_cast(_logic, _a, _f: Dictionary) -> void:
		pass

	## 多攒几份（龙马的斩千）
	func bonus(_logic, _a) -> int:
		return 0

	## n＝此刻存着几份
	func release(_logic, _a, _f: Dictionary, _n: int) -> Array:
		return []

	## 别人的根收尾
	func others(_logic, _f: Dictionary) -> Array:
		return []


# ---- w34 签弟「真·悔过书」：忏悔 1016 写两页，赎罪 1017 全部焚去，每页主目标 main_mpct、其余敌人各 side_mpct ----

class Repent extends Keeper:
	func release(logic, a, f: Dictionary, n: int) -> Array:
		if n <= 0:
			return []
		var sp := XTianqiWeakStock.spec(key)
		var id := int(sp.get("cast", 0))
		XTianqiWeakAffix.stock(logic, a, key).n = 0
		var logs := [XTianqiWeakStock.say("焚去悔过书 %d 页" % n)]
		var rec := XTianqiWeakStock.with_segments(XDB.rec("Skills", id), n)
		var main = f.get("main")
		if XTianqiWeakStock.main_alive(logic, f) != null:
			logs.append_array(XTianqiWeakStock.strike(logic, a, rec, [main], int(sp.main_mpct) / 100.0 / XTianqiWeakStock.coef(id)))
		var rest: Array = logic.alive(logic.enemies).filter(func(e): return not is_same(e, main))
		logs.append_array(XTianqiWeakStock.strike(logic, a, rec, rest, int(sp.side_mpct) / 100.0 / XTianqiWeakStock.coef(id)))
		return logs


# ---- w57 龙马「吐纳太刀术」：独有招攒一层，收势招三层一刀、满层一刀双倍；满层被单体招打中散一层 ----

class Breath extends Keeper:
	func bonus(logic, a) -> int:
		var sp := XTianqiWeakStock.spec(key)
		if not XTianqiSkills.owns(a, str(sp.get("more_with", ""))):
			return 0
		var s := XTianqiWeakAffix.stock(logic, a, key)  # 斩千：每 more_every 次出招多得一层
		s.casts = int(s.get("casts", 0)) + 1
		return 1 if int(s.casts) % maxi(1, int(sp.get("more_every", 4))) == 0 else 0

	func release(logic, a, f: Dictionary, n: int) -> Array:
		var sp := XTianqiWeakStock.spec(key)
		var full := XTianqiWeakStock.cap_of(a, key)
		var need := int(sp.get("cost", 3))
		if n < need or not XTianqiWeakAffix.take_turn(logic, a, key):
			return []
		var big := n >= full
		XTianqiWeakAffix.stock(logic, a, key).n = 0 if big else n - need
		var main = XTianqiWeakStock.main_alive(logic, f)
		if main == null:
			return [XTianqiWeakStock.say("目标已倒，这一刀落空")]
		var scale := int(sp.get("full_pct" if big else "pct", 100)) / 100.0
		var logs := [XTianqiWeakStock.say("吐纳六层，全力出刀！" if big else "吐纳三层，出刀！")]
		logs.append_array(XTianqiWeakStock.strike(logic, a, XDB.rec("Skills", int(sp.cast)), [main], scale))
		var again := XTianqiSkills.spec(int(sp.cast_from)).get("follow", []) as Array  # 再斩照原生那一行（要学的技能、几率、哪一招）
		for r in again:
			var then: Dictionary = r.get("then", {})
			if int(r.get("cast", 0)) == int(sp.cast) and not then.is_empty() and XTianqiSkills.owns(a, int(then.get("need_skill", 0))) and main.is_alive() \
					and logic._float("tianqi_skill_follow") < float(then.get("rate", 0.0)):
				logs.append_array(XTianqiWeakStock.strike(logic, a, XDB.rec("Skills", int(then.cast)), [main], scale))
		return logs

	## 满层时被敌人的单体招打中，敌人这一根结算完散一层，每回合最多一层。出刀后不可能还是满层，所以「上一次行动没有出刀」不用另记
	func others(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakStock.holder(logic, key)
		if a == null or not (f.get("user") is XEnemy) or int(f.get("scope", 0)) != 1 or XTianqiWeakAffix.hits_on(f, a) <= 0:
			return []
		if XTianqiWeakStock.count(logic, a, key) < XTianqiWeakStock.cap_of(a, key) or not XTianqiWeakAffix.take_turn(logic, a, key + "_loss"):
			return []
		XTianqiWeakAffix.stock(logic, a, key).n = XTianqiWeakStock.count(logic, a, key) - 1
		return [XTianqiWeakStock.say("吐纳被打断，散去一层")]


# ---- w61 町甄「芝士雪豹」：瑞克五代存一只，芝士雪豹 5526 之后每只扑主目标一次半伤雪豹 ----

class Leopard extends Keeper:
	func release(logic, a, f: Dictionary, n: int) -> Array:
		if n <= 0:
			return []
		var sp := XTianqiWeakStock.spec(key)
		XTianqiWeakAffix.stock(logic, a, key).n = 0
		var logs := [XTianqiWeakStock.say("雪豹扑出 ×%d" % n)]
		XTianqiWeakStock._muted = [int(sp.get("mute_state", 0))]
		for i in n:
			var main = XTianqiWeakStock.main_alive(logic, f)
			if main == null:
				break  # 主目标已倒：剩下的作废
			logs.append_array(XTianqiWeakStock.strike(logic, a, XDB.rec("Skills", int(sp.cast)), [main], int(sp.pct) / 100.0))
		XTianqiWeakStock._muted = []
		return logs


# ---- w62 布兰博「土钉」：土锥术 4506 打中钉一枚（每名敌人各算），山崩术 10715 打中全部引爆 ----

class Nails extends Keeper:
	func _map(logic, a) -> Dictionary:
		var s := XTianqiWeakAffix.stock(logic, a, key)
		if not s.has("nails"):
			s.nails = {}
		for e in s.nails.keys():
			if not XTianqiWeakAffix.legal(logic, e):
				s.nails.erase(e)  # 倒下的敌人身上的钉跟着没了，复活也不留
		return s.nails

	func root_end(logic, f: Dictionary) -> Array:
		var a = f.get("user")
		if not f.has("stock_cast") or not XTianqiWeakStock.ready(logic, a, key):
			var h = XTianqiWeakStock.holder(logic, key)
			if h != null:
				_map(logic, h)
			return []
		var sp := XTianqiWeakStock.spec(key)
		var m := _map(logic, a)
		var seen := []
		for h in f.get("hits", []):
			if h.target is XEnemy and not seen.has(h.target) and XTianqiWeakAffix.legal(logic, h.target):
				seen.append(h.target)
		var logs := []
		if XTianqiWeakStock.listed(sp.gain, int(f.stock_cast)):
			for t in seen:
				var n := int(m.get(t, 0))
				if n < int(sp.cap):
					m[t] = n + 1
					logs.append(XTianqiWeakStock.say("%s 身上钉入土钉 %d/%d" % [t.display_name(), n + 1, int(sp.cap)]))
		elif XTianqiWeakStock.listed(sp.release, int(f.stock_cast)):
			var id := int(sp.cast)
			for t in seen:
				var n := int(m.get(t, 0))
				if n <= 0:
					continue
				m.erase(t)
				logs.append(XTianqiWeakStock.say("土钉引爆 ×%d" % n))
				logs.append_array(XTianqiWeakStock.strike(logic, a, XTianqiWeakStock.with_segments(XDB.rec("Skills", id), n), [t], int(sp.mpct) / 100.0 / XTianqiWeakStock.coef(id)))
		return logs

	func badge(logic, b) -> String:
		if not (b is XEnemy):
			return ""
		var a = XTianqiWeakStock.holder(logic, key)
		if a == null:
			return ""
		var n := int(_map(logic, a).get(b, 0))
		return "%s %d/%d" % [str(XTianqiWeakStock.spec(key).label), n, int(XTianqiWeakStock.spec(key).cap)] if n > 0 else ""


# ---- w73 塞西莉「蓄星·塞西莉」：每回合第一次独有招存一颗；爆冰砸主目标，冰川枪雨、刺骨寒风洒全场；先落再存 ----

class Meteors extends Keeper:
	func release(logic, a, f: Dictionary, n: int) -> Array:
		if n <= 0:
			return []
		var sp := XTianqiWeakStock.spec(key)
		var id := int(sp.cast)
		XTianqiWeakAffix.stock(logic, a, key).n = 0
		var rec := XTianqiWeakStock.with_segments(XDB.rec("Skills", id), n)
		var logs := [XTianqiWeakStock.say("群星坠落 ×%d" % n)]
		if XTianqiWeakStock.listed(sp.get("single", []), int(f.stock_cast)):
			var main = XTianqiWeakStock.main_alive(logic, f)
			if main != null:
				logs.append_array(XTianqiWeakStock.strike(logic, a, rec, [main], int(sp.one_mpct) / 100.0 / XTianqiWeakStock.coef(id)))
			return logs
		logs.append_array(XTianqiWeakStock.strike(logic, a, rec, logic.alive(logic.enemies), int(sp.all_mpct) / 100.0 / XTianqiWeakStock.coef(id)))
		return logs


# ---- w75 智甚「蓄星·智甚」：七星闪 2684 照原概率掷，多出的星存着；带灵光 10811 放时，段数＝七段＋存的星（正好是八～十二星闪那几招） ----

class Stars extends Keeper:
	func on_cast(logic, a, f: Dictionary) -> void:
		var out := int(f.get("star_out", 0))
		if out > 0:
			XTianqiWeakAffix.stock(logic, a, key).n = maxi(0, XTianqiWeakStock.count(logic, a, key) - out)  # 放出去就用掉，没打中也不退

	func root_end(logic, f: Dictionary) -> Array:
		var a = f.get("user")
		if not f.has("star_new") or not XTianqiWeakStock.ready(logic, a, key):
			return []
		var logs := []
		if int(f.get("star_out", 0)) > 0:
			logs.append(XTianqiWeakStock.say("灵光引动，%d 颗存星尽数倾泻" % int(f.star_out)))
		if int(f.star_new) > 0 and not (f.get("hits", []) as Array).is_empty() and XTianqiWeakStock.add(logic, a, key, int(f.star_new)) > 0:
			logs.append(XTianqiWeakStock.say(XTianqiWeakStock.label(logic, a, key)))
		return logs


## XTianqiSkills.change_to 掷完变招：rolled 是这次掷出的那一招（没中＝原招）。戴着蓄星·智甚时返回真正要放的那一招，其余原样返回
static func star_form(logic, u, skill: Dictionary, rolled: Dictionary) -> Dictionary:
	var sp := spec("w75")
	if sp.is_empty() or int(skill.get("id", 0)) != int(sp.get("base", 0)) or XTianqiWeakAffix.kind(logic) != XTianqiWeakAffix.ROOT:
		return rolled
	var f := XTianqiWeakAffix._frame(logic)
	if not is_same(f.get("user"), u) or not ready(logic, u, "w75"):
		return rolled
	var forms: Array = sp.get("forms", [])  # 多 1～5 颗星各是哪一招
	var extra := 0
	for i in forms.size():
		if int(forms[i]) == int(rolled.get("id", 0)):
			extra = i + 1
	f.star_new = extra
	f.star_out = 0
	var n := mini(count(logic, u, "w75"), forms.size())
	var form := skill
	if n > 0 and u.is_state_affected(int(sp.get("key_state", 0))):
		f.star_out = n
		form = XDB.rec("Skills", int(forms[n - 1]))
	if int(form.get("tpCost", 0)) != int(rolled.get("tpCost", 0)):  # TP 照这一次掷出的结果收（现行：掷出八星以上那次不收），戴不戴一样
		form = form.duplicate()
		form.tpCost = rolled.get("tpCost", 0)
	return form
