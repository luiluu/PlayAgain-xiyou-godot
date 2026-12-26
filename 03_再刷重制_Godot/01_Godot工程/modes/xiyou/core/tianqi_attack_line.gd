class_name XTianqiAttackLine
extends RefCounted
## T863（D494～D496，启封_普攻流派成长线_v0.2 卡 P1）：普攻流第一张。只在启封档生效，西游档每个入口都原样返回。
## 数在 tianqi_data/skill_rework.json 的 attack_line 段；赤铜指虎的两条在 breaker_weapons.json（attack_line_hit、warm）。
## 一次普攻每个目标的下数：本体 1（替换普攻自带多段的一整套算 1）＋自带 ≤1＋道法连击 1＋装备 1（词条连击、斩风、红印、赤铜指虎合起来只算 1），最多 4。
## 道法连击和指虎的 +1 只在 attack_add 里加，不进 XActor.attack_times_add，读总攻次的技能（渡鸦冥羽）不受影响。
## 多打的下排在该目标那几下的最后，各有自己的比例（plan().tail），出手处逐段标 logic._extra_seg／_extra_rate，结算里 XTianqiBreaker.damage_ops 2b 乘。
## 每条各有开关，false＝回到 T863 之前那一条：

## 道法「连击」＝主动普攻攻击次数 +1（真形前这一下 50%、真形起 100%、问天 130%）；false＝25% 几率追加一击
static var LIANJI := true
## 赤铜指虎「攻击次数 +1」和「热手」
static var ZHIHU := true
## 名单里的「额外每下」「热手」折扣；false＝都按全额
static var DISCOUNT := true
## 甚尔不加段，改整套伤害提高；false＝每多一次多打一段
static var TOJI_WHOLE := true
## 角色自带攻次封顶 1（负数一直按 0）
static var OWN_CAP := true
## 换普攻的来源额外每下打折（attack_line.replace：按换上的技能号，吕布用大奉先例外）
static var BOOK_DISCOUNT := true
## 东方教主「千刃乱雨」（状态 1642）不随多打的那几下触发
static var BLADE_RAIN := true
## 普攻熟练临时封顶在本人系数（卡 P2 落地时去掉）
static var MASTERY_CLAMP := true
## 普攻打倒目标后，剩下几下转到别的站着的敌人，先打血少的
static var REDIRECT := true
## 道法「破甲」（T860）：所有主动攻击招命中都能挂；false＝只有带「攻击附带状态」（效果 21 号 0）的招挂得上
static var POJIA_ALL := true

## 符文「破晓」把替换过的普攻压成一段：物攻魔攻取高 ×1，再乘破晓的 60%；false＝沿用那一招自己的倍率和招内多段（核桃 3 倍变全体 1.8 倍）
static var DAWN_ONE := true
## 芙空异化路「翼刃连刺」自带 3 段（脉动 5 段）写在 repeats 上：一整套算 1 下，连击、指虎多打的也是整套；false＝按段数算，会被 4 下上限吞掉
static var WHOLE_SET := true

## T874：从普攻变出来的招仍算普攻——最后的牌的黄牌、蓝牌，霸王丸一系打出的霸王连斩、红丸；吃得到连击 +1、热手，不再算技能。false＝变招后不算普攻
static var FORMS := true
## T881（卡 P2）：普攻等级。普攻 0～10 级从 100% 匀速涨到本人系数，11～13 级再乘 108／115／123%；物攻、魔攻取高，魔攻高的 1 号普攻改成法术招、带本人主系别；
## 换普攻的秘籍、装备和本人系数取低；13 级守势；MASTERY_CLAMP 的临时封顶不再管。默认开（T900），还要 XTianqiSkillLevel 的总开关开着（等级上限、归并在那边）；关着逐点不变
static var LEVEL := true

## T874：打队友、打自己的替换普攻（attack_line.one_share）一次只给一份，自带、词条、红印、双针给的攻击次数都不加。false＝只有连击和指虎不加
static var ONE_SHARE := true

## 变出来的招 → 普攻得是哪一招才算（0＝身上有打出它的武器触发就算）
const FORM_OF := {3652: 3651, 3653: 3651, 2802: 0, 2806: 0}

const DAWN_SPEC := {"kind": "普攻", "damage": {"coef": 1.0, "stats": {}, "max_of": ["atk", "mat"]}}
const BLADE_STATE := 1642
const POJIA_STATE := 2705


static func _d() -> Dictionary:
	return XTianqiSkills.data().get("attack_line", {})


static func on() -> bool:
	return XTianqi.active(XState.current)


static func _row(a) -> Dictionary:
	return _d().get("actors", {}).get(str(int(a.actor_id)), {})


## 这一招是不是由这个人此刻的普攻变出来的（XBattler.is_attack 认它）
static func is_form(u, id: int) -> bool:
	if not FORM_OF.has(id) or not FORMS or not (u is XActor) or not on():
		return false
	var from := int(FORM_OF[id])
	return u.attack_skill_id() == from if from > 0 else u.weapon_unleashes().any(func(w): return int(w[0]) == id)


static func one_share(a, skill: Dictionary) -> bool:
	return ONE_SHARE and a is XActor and on() and not XBattleLogic.is_item(skill) and _d().get("one_share", []).any(func(x): return int(x) == int(skill.get("id", 0))) and a.is_attack(skill)


# ---- 下数 ----

## 这一次普攻是不是主动出手：行动帧里主动那一招，或没人在行动（估伤、面板）。
## 被强制的普攻（怒击）、反击、连珠弩、钥匙串、雷火弹、命中后引出的都不是
static func strikes(a, skill: Dictionary) -> bool:
	if not (a is XActor) or not on() or XBattleLogic.is_item(skill) or not a.is_attack(skill) or XTianqiBreaker.deriving > 0:
		return false
	if int(skill.get("scope", 1)) >= 7:
		return false  # 打队友、打自己的替换普攻（悦耳、能量修补、石中剑）不多打，免得每次回两三份 TP
	var logic = XAlienBattle.active_logic()
	if logic == null:
		return true
	if logic._hit_direct != null or logic._exec_forcing:
		return false
	if not logic.has_meta(XTianqiBreaker.META) or XTianqiBreaker._store(logic).frames.is_empty():
		return true
	return not XTianqiBreaker._main_frame(logic, a, skill).is_empty()


static func lianji_adds(a, skill: Dictionary) -> bool:
	return LIANJI and strikes(a, skill) and XTianqiBrandRealm.has_tianqi_daofa(a, "lianji") and lianji_pct(a) > 0


## 道法连击多出的那一下的百分数（没乘名单折扣）
static func lianji_pct(a) -> int:
	return XTianqiBrandRealm.daofa_effective_pct(a, "lianji", int(_d().get("lianji_pct", 100)))


static func _zhihu_worn(a) -> bool:
	return ZHIHU and XTianqiLedger.equip_hits_on() and int(XTianqiBreaker.fx(a, "attack_line_hit").get("value", 0)) > 0


## 指虎的 +1：和词条连击、斩风、特性 34 共用装备那一格，别的已经占了就不加
static func zhihu_adds(a, skill: Dictionary) -> int:
	return 1 if _zhihu_worn(a) and strikes(a, skill) and XTianqiLedger.equip_attack_times(a) < XTianqiLedger.EQUIP_EXTRA_HITS_CAP else 0


## 普攻的攻击次数加值（XBattleLogic.attack_repeats、战力、行动帧估段数）。甚尔改整套伤害时恒 0
static func attack_add(a, skill: Dictionary) -> float:
	var n: float = a.attack_times_add()
	if not (a is XActor) or not on():
		return n
	if one_share(a, skill):
		return 0.0
	if toji_whole() and XToji.own(a) and XToji.is_main(int(skill.get("id", 0))):
		return 0.0
	return n + (1.0 if lianji_adds(a, skill) else 0.0) + float(zhihu_adds(a, skill))


## 多打的一下的折扣：名单「额外每下」和换普攻秘籍取低
static func rate_of(a, skill: Dictionary) -> float:
	var r := 1.0
	if DISCOUNT:
		r = float(_row(a).get("extra_pct", 100)) / 100.0
	if BOOK_DISCOUNT:
		var e := _replace_row(int(skill.get("id", 0)))
		if _replace_applies(a, e):
			var bone := XTianqiAbyssWeapons.bone_rate(a)  # T932 数骨：连着普攻的第 3 回合不打折
			r = minf(r, bone if bone > 0.0 else float(e.get("extra_pct", 100)) / 100.0)
	return r


static func _replace_applies(a, e: Dictionary) -> bool:
	return not Array(e.get("except", [])).any(func(x): return int(x) == int(a.actor_id)) and Array(e.get("armors", [])).all(func(x): return a.has_base_equip("armor", int(x)))


## 替换普攻那一招的折扣（attack_line.replace.skills）：只认换上的技能号，不管是秘籍、武器、副手还是法宝换的，换哪件都绕不过去。
## armors＝这几件防具全穿上才打折（尸山血海：血月三件穿齐才多两段）
static func _replace_row(id: int) -> Dictionary:
	return _d().get("replace", {}).get("skills", {}).get(str(id), {})


## 替换普攻的技能号登记过没有：有折扣，或写在 replace.exempt 的某一组里（组名就是理由）。专项拿全部来源来查
static func registered(id: int) -> bool:
	return id == 1 or not _replace_row(id).is_empty() or _d().get("replace", {}).get("exempt", {}).values().any(func(g): return g.any(func(x): return int(x) == id))


## 装备那一下自己的比例：只有斩风给的才减半，同时拿着指虎按指虎算
static func _gear_rate(a) -> float:
	return XTianqiBreaker.T838_HALF if XTianqiBreaker.zhanfeng_half(a) and not _zhihu_worn(a) else 1.0


static func _seal(logic, a, skill: Dictionary) -> int:
	if not XTianqiQiyinEffects._active(logic) or not XTianqiQiyinEffects._is_damage(skill) or int(XTianqiQiyinEffects._store(logic).depth) > 0:
		return 0
	return XTianqiLedger.seal_room(a, int(XTianqiQiyinEffects._p(logic, a, "extra_hits").get("value", 0)), skill)


## 这次普攻多打的几下，每下的比例（没乘折扣），先道法后装备
static func _sources(logic, a, skill: Dictionary) -> Array:
	var out := []
	if lianji_adds(a, skill):
		out.append(float(lianji_pct(a)) / 100.0)
	if XTianqiLedger.equip_hits_on() and (XTianqiLedger.equip_attack_times(a) > 0 or zhihu_adds(a, skill) > 0 or _seal(logic, a, skill) > 0):
		out.append(_gear_rate(a))
	return out


## 这一招每个目标打几下、最后几下是多打的和各自比例：{times, tail}。只读。
## times 是各层包装算完的段数；云裳双针并行整串 ×2，多打的也各 2 段。加了连击／指虎后不超过 max_hits（本来就更多的不往下砍）
static func plan(logic, a, skill: Dictionary, times: int) -> Dictionary:
	if one_share(a, skill):
		return {"times": mini(times, 1), "tail": []}
	if not (a is XActor) or not on() or XBattleLogic.is_item(skill) or not a.is_attack(skill) or not XTianqiLedger._counts_attack_times(a, skill):
		var old := []
		old.resize(XTianqiBreaker.extra_segs(a, skill, times))
		old.fill(XTianqiBreaker.T838_HALF)
		return {"times": times, "tail": old}
	var whole := set_hits(a, skill)
	if whole > 1 and times > whole:
		var p := _plan_casts(logic, a, skill, 1 + times - whole)
		var tail := []
		for r in p.tail:
			for i in whole:
				tail.append(r)
		return {"times": int(p.times) * whole, "tail": tail}
	return _plan_casts(logic, a, skill, times)


## 自带多段又不走动作序列的替换普攻，一整套几段；别的恒 1（走序列的，次数本来就按整套算）
static func set_hits(a, skill: Dictionary) -> int:
	return XTianqiFukongAlien.repeats(a, skill, maxi(1, int(skill.get("repeats", 1)))) if WHOLE_SET and on() and int(skill.get("id", 0)) == XTianqiFukong.FK_ALIEN_THRUSTS else 1


static func _plan_casts(logic, a, skill: Dictionary, times: int) -> Dictionary:
	if times <= 1:
		return {"times": times, "tail": []}
	var mult := XYunshang.repeats(a, skill, 1)
	var disc := rate_of(a, skill)
	var tail := []
	for r in _sources(logic, a, skill):
		for i in mult:
			tail.append(float(r) * disc)
	var base := maxi(1, times - tail.size())
	var added := (int(lianji_adds(a, skill)) + zhihu_adds(a, skill)) * mult
	if added > 0:
		times = mini(times, maxi(int(_d().get("max_hits", 4)), times - added))
	return {"times": times, "tail": tail.slice(0, maxi(0, times - base))}


## 出手处用：定下数并把七印「最后一段」记的计划段数对上
static func cast_plan(logic, a, skill: Dictionary, times: int) -> Dictionary:
	var p := plan(logic, a, skill, times)
	if (int(p.times) != times or set_hits(a, skill) > 1) and XTianqiQiyinEffects._active(logic) and XTianqiQiyinEffects._is_damage(skill) and int(XTianqiQiyinEffects._store(logic).depth) == 0:
		XTianqiQiyinEffects._store(logic).act.planned = maxi(1, int(p.times))
	return p


## 估伤、战力用：n 段按多打那几下的比例折成等效段数。n 从 1 起算（1＝本体一套），一整套多段的（set_hits）在这里乘回去
static func effective(logic, a, skill: Dictionary, n: float) -> float:
	if not (a is XActor) or not on() or not a.is_attack(skill):
		return n
	var whole := set_hits(a, skill)
	var p := _plan_casts(logic, a, skill, floori(n)) if whole > 1 else plan(logic, a, skill, floori(n))
	var out := n - float(floori(n) - int(p.times))
	for r in p.tail:
		out -= 1.0 - float(r)
	return out * float(whole)


# ---- 甚尔：不加段，整套伤害提高 ----

static func toji_whole() -> bool:
	return TOJI_WHOLE and on()


## 整套伤害的乘数：每多一次攻击次数 +extra_pct%（连击按段位、斩风那一下照样减半），四把咒具一样
static func toji_mult(logic, a, skill: Dictionary) -> float:
	var own := maxi(0, floori(a.attack_times_add())) - XTianqiLedger.equip_attack_times(a) if XTianqiLedger.equip_hits_on() else maxi(0, floori(a.attack_times_add()))
	var n := float(maxi(0, own))
	for r in _sources(logic, a, skill):
		n += float(r)
	return 1.0 + n * float(_row(a).get("extra_pct", 5)) / 100.0


## TOJI_WHOLE 关着时：他自己排段，多打的几段的比例
static func toji_tail(logic, a, skill: Dictionary) -> Array:
	var disc := rate_of(a, skill)
	return _sources(logic, a, skill).map(func(r): return float(r) * disc)


# ---- 伤害钩子、热手 ----

static var _relic := false


## 钥匙串、雷火弹（XTianqiRewards.after_action）的普攻伤害：行动已经收尾，不能当估伤算上甚尔的整套提高
static func relic_damage(logic, u, atk: Dictionary, t) -> float:
	_relic = true
	var v: float = logic._damage_value(u, atk, t, false)
	_relic = false
	return v

## 主动普攻命中（XTianqiBreaker.after_apply，f＝行动帧）：热手 +1 层，每次出手最多一次，本场不清；13 级守势（T881）
static func note_hit(logic, a, skill: Dictionary, f: Dictionary) -> void:
	if level_on() and not bool(f.get("guard_set", false)) and a.is_attack(skill):
		f.guard_set = true
		if attack_level(a, skill) >= int(_lv().guard_level):
			XTianqiBreaker._unit(logic, a).guard_until = int(logic.turn) + 1
	if not ZHIHU or bool(f.get("warmed", false)) or not a.is_attack(skill):
		return
	var w := XTianqiBreaker.fx(a, "warm")
	if w.is_empty():
		return
	f.warmed = true
	var un := XTianqiBreaker._unit(logic, a)
	un.warm = mini(int(un.get("warm", 0)) + 1, floori(float(w.max) / float(w.pct)))


## 热手现在给普攻加多少（0.05＝+5%）
static func warm_bonus(logic, a) -> float:
	if not ZHIHU or logic == null or not logic.has_meta(XTianqiBreaker.META):
		return 0.0
	var n := int(XTianqiBreaker._store(logic).units.get(a, {}).get("warm", 0))
	if n <= 0:
		return 0.0
	var w := XTianqiBreaker.fx(a, "warm")
	return float(n) * float(w.get("pct", 0)) / 100.0 * (float(_row(a).get("warm_pct", 100)) / 100.0 if DISCOUNT else 1.0)


## XActorDamageHooks.module_parts：热手进伤害加成池；甚尔整套提高
static func damage_ops(item: Dictionary, a, b) -> Array:
	if not (a is XActor) or not (b is XEnemy) or not on() or not int(item.get("damage", {}).get("type", 0)) in [1, 5] or not a.is_attack(item):
		return []
	var out := []
	var logic = XAlienBattle.active_logic()
	var warm := warm_bonus(logic, a)
	if warm > 0.0:
		out.append({"op": "add", "field": "finalAdd", "value": warm})
	if toji_whole() and XToji.own(a) and XToji.is_main(int(item.get("id", 0))):
		var m := 1.0
		if _relic:
			pass  # 钥匙串、雷火弹：不是主动那一下，不提高
		elif logic == null or logic._hit_direct == null:
			m = toji_mult(logic, a, item)  # 估伤、面板
		elif XTianqiLedger.is_recast(logic) or XTianqiBreaker._store(logic).frames.is_empty() or not XTianqiBreaker._main_frame(logic, a, item).is_empty():
			m = float(XToji.action.get("line_mult", 1.0))  # 反击只有本来那一下，不提高
		if m != 1.0:
			out.append({"op": "mul", "field": "finalMultiplier", "value": m, "src": "attack_line.toji"})
	return out


## 普攻熟练的乘数（XSkillMastery.damage）：名单里的人不超过本人系数
static func mastery(item: Dictionary, a, initial: float, value: float) -> float:
	if level_on() or not MASTERY_CLAMP or not (a is XActor) or not on() or not _row(a).has("mastery_cap") or not a.is_attack(item):
		return value
	var cap := initial * float(_row(a).mastery_cap) / 100.0
	return minf(value, cap) if initial > 0.0 else maxf(value, cap)


# ---- 普攻等级（T881，卡 P2） ----

const MAX_LEVEL := 13
const FULL_LEVEL := 10
const MAG_KEY := "_t881_mag"


static func level_on() -> bool:
	return LEVEL and XTianqiSkillLevel.on()


static func _lv() -> Dictionary:
	return _d().get("level", {})


## 这一招按普攻算时的等级（练的＋词条）。本人所有替换普攻共用 1 号的等级；甚尔各咒具、宿傩读来源招，照自己的
static func attack_level(a, item: Dictionary) -> int:
	var lv: int = a.skillMasteryLevelOf(int(item.id))
	if not XToji.own(a) and not XSukuna.own(a):
		lv = maxi(lv, a.skillMasteryLevelOf(XBattler.ATTACK_SKILL_ID))
	return clampi(lv, 0, MAX_LEVEL)


## 本人系数：普攻 10 级是 0 级的几倍
static func level_coef(a) -> float:
	return float(_row(a).get("level_pct", _lv().get("default_pct", 100))) / 100.0


## 11、12、13 级在本人系数上再乘的
static func over_mult(lv: int) -> float:
	return float(_lv().over_pct[mini(lv, MAX_LEVEL) - FULL_LEVEL - 1]) / 100.0 if lv > FULL_LEVEL else 1.0


## 这一招这个等级打几倍（1＝0 级）。换普攻的秘籍、装备：单下系数＝书上的和本人系数里低的那个，不再乘等级，10 级以上照乘。
## 破晓、打全体的、打几个随机目标的（范围 2、4、5、6，不管是本人自带、装备、秘籍还是变招），涨的那部分只按 aoe_pct 算（成长线 4.2）；随机一个目标的（范围 3）算单体
static func level_mult(a, item: Dictionary, lv: int) -> float:
	var c := level_coef(a)
	var over := over_mult(lv)
	var dawned: bool = item.has("_t863_dawn") or bool(item.get("_rw_draw_sword", false))
	var part := float(_lv().aoe_pct) / 100.0 if dawned or int(item.get("scope", 1)) in [2, 4, 5, 6] else 1.0
	var e := {} if dawned else _replace_row(int(item.get("id", 0)))
	if not e.is_empty() and e.has("base_pct") and _replace_applies(a, e):
		return minf(1.0, c / (float(e.base_pct) / 100.0)) * (1.0 + (over - 1.0) * part)
	return 1.0 + ((1.0 + (c - 1.0) * float(mini(lv, FULL_LEVEL)) / float(FULL_LEVEL)) * over - 1.0) * part


## 这一下吃不吃普攻等级：主动普攻、再动多出来的普攻、估伤和面板吃；原生反击只有 counter_level 的人（战马哥）吃；
## 护腕、怒击、连珠弩、钥匙串、雷火弹这些追加的普攻不吃，按 0 级打
static func eats_level(a, item: Dictionary) -> bool:
	if XTianqiBreaker.deriving > 0 or _relic:
		return false
	var logic = XAlienBattle.active_logic()
	if logic == null:
		return true
	if XTianqiSkills.counter_depth > 0:
		return bool(_row(a).get("counter_level", false))
	if logic._exec_forcing:
		return false
	if logic._hit_direct == null or not logic.has_meta(XTianqiBreaker.META) or XTianqiBreaker._store(logic).frames.is_empty():
		return true
	return XTianqiLedger.is_recast(logic) or not XTianqiBreaker._main_frame(logic, XTusu.outer_subject(a, item), item).is_empty()


## XSkillMastery.damage 和智能选招的估伤：普攻按等级乘多少；不归这条管返回 -1（照每级 +3%）
static func level_rate(item: Dictionary, a) -> float:
	if not level_on() or not (a is XActor) or not a.is_attack(item):
		return -1.0
	return level_mult(a, item, attack_level(a, item)) if eats_level(a, item) else 1.0


static var _typing := false
static var _mag := {}  # 系别 → [1 号记录, 法术副本]


## 1 号普攻：魔攻比物攻高的人改成法术招，扣魔防，带本人主系别。有自己普攻规格的（徐凤年）不改
static func typed(a, skill: Dictionary) -> Dictionary:
	if not LEVEL or _typing or not (a is XActor) or int(skill.get("id", 0)) != XBattler.ATTACK_SKILL_ID or skill.has(MAG_KEY) or not level_on() \
			or not XTianqiSkills.attack1_applies(skill, a) or XTianqiSkills.attack1_spec(a) != XTianqiSkills.ATTACK1_SPEC:
		return skill
	_typing = true
	var e := main_element(a) if a.mat > a.atk else -1
	_typing = false
	if e < 0:
		return skill
	var hit = _mag.get(e)
	if hit is Array and is_same(hit[0], skill):
		return hit[1]
	var copy := skill.duplicate(false)
	copy["damage"] = (skill.damage as Dictionary).duplicate(false)
	copy.damage["elementId"] = e
	copy["hitType"] = 2
	copy[MAG_KEY] = true
	_mag[e] = [skill, copy]
	return copy


static var _elem := {}  # 角色号 → [会的技能号那一套, 主系别]；每次取普攻都要问，重数一遍技能表约 2 ms


## 本人主系别：表里写了 element 认它；没写＝会的伤害招里最多的那一系，一样多取后学的；一招有系的都没有＝0（无属性）
static func main_element(a) -> int:
	if _row(a).has("element"):
		return int(_row(a).element)
	var key: Array = [a.actor_id, XActor._skills_epoch, XState.current.get_instance_id() if XState.current != null else 0, a._ids_held().duplicate()]
	var kept = _elem.get(a.actor_id)
	if kept is Array and kept[0] == key:
		return kept[1]
	var n := {}
	var best := 0
	for s in a.skills():
		if int(s.id) == XBattler.ATTACK_SKILL_ID or not int(s.get("damage", {}).get("type", 0)) in [1, 5]:
			continue
		var e := int(s.damage.get("elementId", 0))
		if e <= 1:
			continue
		n[e] = int(n.get(e, 0)) + 1
		if best == 0 or int(n[e]) >= int(n[best]):
			best = e
	_elem[a.actor_id] = [key, best]
	return best


## 守势（13 级）：主动普攻命中后，到自己下次出手前受到的伤害 −guard_pct%，和境底、迎锋等同在承伤池里相加（XTianqiBrand.taken_mult）。不叠；一直出不了手的到下回合末为止
static func guard_add(logic, b) -> float:
	if not level_on() or logic == null or not logic.has_meta(XTianqiBreaker.META):
		return 0.0
	return -float(_lv().guard_pct) / 100.0 if int(XTianqiBreaker._store(logic).units.get(b, {}).get("guard_until", -1)) >= int(logic.turn) else 0.0


## 出手了（XTianqiBreaker.act_begin）：上一次的守势到此为止
static func guard_end(logic, a) -> void:
	XTianqiBreaker._store(logic).units.get(a, {}).erase("guard_until")


## 确认阶段的状态：正在打的是多打的那一下时，不跑千刃乱雨
static func confirm_rows(rows: Array) -> Array:
	if not BLADE_RAIN or not on() or not rows.any(func(s): return int(s.id) == BLADE_STATE):
		return rows
	var logic = XAlienBattle.active_logic()
	if logic == null or logic._extra_hit.is_empty():
		return rows
	return rows.filter(func(s): return int(s.id) != BLADE_STATE)


# ---- 转火 ----

## 普攻的目标倒了（或 0 血等收尾倒下）还剩几下：转给另一个站着的敌人，先打血少的，同血按站位。不转返回 null。
## 骑士、瘟疫异化挑衅时只转给挑衅者。只读写结算数据、不掷随机数
static func redirect(logic, a, skill: Dictionary, t):
	if not REDIRECT or not (a is XActor) or not (t is XEnemy) or XTianqiQiyinEffects.standing(t) or int(skill.get("scope", 0)) != 1 or not on():
		return null
	if XBattleLogic.is_item(skill) or not a.is_attack(skill) or XTianqiLedger.is_recast(logic):
		return null
	if XTianqiBreaker.on(logic.state) and XTianqiBreaker._main_frame(logic, a, skill).is_empty():
		return null
	var foes: Array = logic.enemies.filter(func(e): return XTianqiQiyinEffects.standing(e) and not e.hidden and not is_same(e, t))
	if foes.is_empty():
		return null
	var aim: Array = XTianqiPlagueAlien.filter_targets(logic, a, skill, XTianqiHorsemen.filter_targets(logic, a, foes))
	aim = aim.filter(func(e): return e is XEnemy and XTianqiQiyinEffects.standing(e) and not is_same(e, t))
	if aim.is_empty():
		aim = foes
	var best = aim[0]
	for e in aim:
		if e.hp < best.hp:
			best = e
	return best


# ---- 符文「破晓」 ----

## XTianqiRunewordSigs.project_skill 投影完再过一道：替换过的普攻只留一段、不带那一招的倍率。1 号普攻本来就是一段；甚尔自己排段，不动
static func dawn(copy: Dictionary) -> Dictionary:
	var id := int(copy.get("id", 0))
	if not DAWN_ONE or not on() or id == 1 or XToji.is_main(id):
		return copy
	copy["_t863_dawn"] = true
	copy.damage["type"] = 1
	copy["yepSeq"] = XDB.rec("Skills", 1).get("yepSeq")
	copy["yepEffects"] = 1
	return copy


# ---- 破甲（T860） ----

## 这一次结算能不能挂道法破甲：主动那一招直接打在敌人身上的伤害段。再次释放、反击、追加、溅射、派生都不挂
static func pojia_hit(logic, u, skill: Dictionary, t) -> bool:
	if not pojia_rule(logic) or not (t is XEnemy) or not t.is_alive() or not is_same(t, logic._direct_target):
		return false
	if XBattleLogic.is_item(skill) or not int(skill.get("damage", {}).get("type", 0)) in [1, 2, 5, 6] or XTianqiLedger.is_recast(logic):
		return false
	if XTianqiBreaker.deriving > 0 or XLiuying.sub or XTianqiSkills.counter_depth > 0 or XTianqiQiyinEffects.in_derived(logic) or XTianqiWeakAffix.in_derived(logic) or XTianqiWeaponRework.deriving or XToji.internal:
		return false
	if not logic.has_meta(XTianqiBreaker.META):
		return true
	var frames: Array = XTianqiBreaker._store(logic).frames
	return frames.is_empty() or bool(frames[-1].main) and is_same(frames[-1].u, XTusu.outer_subject(u, skill))


## 出手者有破甲、而且归这条规则管
static func pojia_rule(logic) -> bool:
	return POJIA_ALL and logic != null and XTianqi.active(logic.state) and XZhenqi.pojia_actor != null


# ---- 说明 ----

const ZHIHU_DESC := ["主动普攻视为凡技，吃技能与凡技伤害加成\n主动普攻命中后回复 10 TP 与 5% 最大魔法（每次出手限 1 次）",
	"主动普攻视为凡技（吃技能与凡技伤害加成），攻击次数 +1；命中后回复 10 TP 与 5% 最大魔法（每次出手限 1 次）\n热手：主动普攻命中后，本场普攻的物理、魔法伤害 +5%，至多 +20%（每次出手限 1 次）"]


## 道法「连击」选择时的说明（没定到人）
const LIANJI_DESC := "主动普攻的攻击次数 +1；多出的一击真形前造成 50% 伤害，真形起 100%"


## 道法「连击」这个人现在的说明
static func lianji_text(a) -> String:
	var pct := lianji_pct(a)
	if toji_whole() and XToji.own(a):
		return "主动普攻的攻击次数 +1，改为整套伤害 +%s%%" % _num(float(_row(a).get("extra_pct", 5)) * pct / 100.0)
	var now := replaced_id(a)
	if ONE_SHARE and on() and _d().get("one_share", []).any(func(x): return int(x) == now):
		return "主动普攻的攻击次数 +1；手中这件的普攻一次只给一份，不加次数"
	return "主动普攻的攻击次数 +1，多出的一击造成 %s%% 伤害" % _num(float(pct) * rate_of(a, {"id": now}))


## 现在生效的普攻技能号，和 a.attack_skill_id() 同一个优先序、命中第一个就停。
## 说明在建技能表时算，attack_skill_id 要读技能表会绕回来，所以学会的技能按编号直接查记录（XActor.skill_replace_ids 记着）
static func replaced_id(a) -> int:
	if a.actor_id == XSukuna.ACTOR:
		return 10238
	return XTianqiFukong.attack_id(a, _replaced_native(a))


static func _replaced_native(a) -> int:
	for o in a.replace_attack_worn():
		var id := XBattler.replace_attack_of(o)
		if id > 0:
			return id
	var sealed: Array = XTianqiSecrets.sealed_raw(a)
	var ids: Array = a._ids_held()
	var by_skill := XActor.skill_replace_ids(ids if sealed.is_empty() else ids.filter(func(x): return not XTianqiSecrets.is_sealed(a, x)))
	if by_skill > 0:
		return by_skill
	for o in [a.class_data(), a.data()]:
		var id := XBattler.replace_attack_of(o)
		if id > 0:
			return id
	return XBattler.ATTACK_SKILL_ID


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) and absf(v - int(v)) < 0.001 else str(snappedf(v, 0.1))
