class_name XTianqiAttackLine
extends RefCounted
## 普攻流（T863 起；T977 改成按百分比，D558）。只在启封档生效，西游档每个入口都原样返回。数在 tianqi_data/skill_rework.json 的 attack_line 段。
## 攻击速度只管主动出手的普攻（strikes）：100% 打一整套，整除 100 的份数全额，余数再打一套按比例的尾击；招内自带多段的一整套算一套。
##   100%＋自带（角色、状态）0 或 100＋（道法连击＋装备池一份）×折扣。一处算（speed），实战 plan、自动选招和战力 effective、面板 speed_text 都读它。
## 外源的份（全额的和尾击）排在每个目标那几段的最后（plan().tail），出手处逐段标 logic._extra_seg／_extra_rate，结算里 XTianqiBreaker.damage_ops 2b 乘。
## 尾击（is_tail）只打伤害：不挂状态、不叠层、不引反击和追击，折后不足 1 点就当没有这一段。
## 比例一律用万分点整数（UNIT＝100%），只在界面上取整。

const UNIT := 10000
## 赤铜指虎「攻击速度 +100%」和「热手」
static var ZHIHU := true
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
## T874：从普攻变出来的招仍算普攻——最后的牌的黄牌、蓝牌，霸王丸一系打出的霸王连斩、红丸；吃得到连击 +1、热手，不再算技能。false＝变招后不算普攻
static var FORMS := true
## T881（卡 P2）：普攻等级。普攻 0～10 级从 100% 匀速涨到本人系数，11～13 级再乘 108／115／123%；物攻、魔攻取高，魔攻高的 1 号普攻改成法术招、带本人主系别；
## 换普攻的秘籍、装备和本人系数取低；13 级守势；MASTERY_CLAMP 的临时封顶不再管。默认开（T900），还要 XTianqiSkillLevel 的总开关开着（等级上限、归并在那边）；关着逐点不变
static var LEVEL := true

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
	return a is XActor and on() and not XBattleLogic.is_item(skill) and _d().get("one_share", []).any(func(x): return int(x) == int(skill.get("id", 0))) and a.is_attack(skill)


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


## 道法连击给的百分点（没乘折扣）：真形前 50、真形 100、问天 130；没有这条道法 0
static func lianji_pct(a) -> int:
	return XTianqiBrandRealm.daofa_effective_pct(a, "lianji", int(_d().get("lianji_pct", 100))) if XTianqiBrandRealm.has_tianqi_daofa(a, "lianji") else 0


## 装备池：attack_line.gear_pool 里身上有的取最高一份（T978）。返回百分点（没乘折扣）。
## 杀戮之骨平时五成、第 3 回合全额是换上的那一招的折扣（disc_pct），对几份外源一样乘，所以比原始点数和比当下实际值结果相同
static func gear_pct(a) -> int:
	var best := 0
	for row in _d().get("gear_pool", []):
		if int(row[1]) > best and _gear_has(a, str(row[0])):
			best = int(row[1])
	return best


static func _gear_has(a, key: String) -> bool:
	match key:
		"trait":  # 装备自带的特性 34
			return XTianqiLedger.attack_times_split(a)[0] >= 1.0
		"combo":  # 词条连击
			return XTianqiAffixBattle.attack_times(a) > 0
		"zhihu":
			return ZHIHU and int(XTianqiBreaker.fx(a, "attack_line_hit").get("value", 0)) > 0
		"bone":  # 杀戮之骨：满额一份，平时五成只在替换折扣里算（disc_pct）
			return XTianqiAbyssWeapons.attack_times(a) > 0
		"zhanfeng":
			return int(XTianqiBreaker.fx(a, "attack_times").get("value", 0)) > 0
		"seal":  # 红印
			var logic = XAlienBattle.active_logic()
			return (logic == null or XTianqiQiyinEffects._active(logic)) and int(XTianqiQiyinEffects._p(logic, a, "extra_hits").get("value", 0)) > 0
	return false


## 外源百分点合计（没乘折扣）
static func outer_pct(a) -> int:
	return lianji_pct(a) + gear_pct(a)


## 外源每 100 点折成几点：名单「额外每下」和换普攻的那一招取低。数骨连着普攻的第 3 回合不打那一招的折（T932）
static func disc_pct(a, skill: Dictionary) -> int:
	var r := int(_row(a).get("extra_pct", 100))
	var e := _replace_row(int(skill.get("id", 0)))
	if _replace_applies(a, e):
		var bone := XTianqiAbyssWeapons.bone_pct(a, skill)
		r = mini(r, bone if bone > 0 else int(e.get("extra_pct", 100)))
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


## 固定打一套、不吃攻速的普攻：不是主动出手（反击、怒击、补射、钥匙串）、打队友和自己、破晓、黄泉镜流流萤自己换掉段数的招、甚尔（改整套伤害）
static func fixed(a, skill: Dictionary) -> bool:
	return not strikes(a, skill) or one_share(a, skill) or dawned(a, skill) or XToji.own(a) and XToji.is_main(int(skill.get("id", 0))) \
		or XYomiJingliu._j_action(a, skill) or XYomiJingliu._yomi_action(a, skill) or XLiuying._action(a, skill)


## 戴着符文「破晓」（投影过的招，或估伤时身上有；甚尔自己排段不算）
static func dawned(a, skill: Dictionary) -> bool:
	return bool(skill.get("_rw_draw_sword", false)) or XTianqiRunewordSigs.dawn_worn(XAlienBattle.active_logic(), a)


## 这一次出手的攻击速度，万分点
static func speed(a, skill: Dictionary) -> int:
	if fixed(a, skill):
		return UNIT
	return UNIT * (1 + XTianqiLedger.own_attack_times(a)) + outer_pct(a) * disc_pct(a, skill)


## 这套规则管不管这一招
static func _mine(a, skill: Dictionary) -> bool:
	return a is XActor and on() and not XBattleLogic.is_item(skill) and a.is_attack(skill)


## 普攻的攻击次数加值（XBattleLogic.attack_repeats、行动帧估段数）：启封＝整套数（尾击也占一套）−1
static func attack_add(a, skill: Dictionary) -> float:
	return float(ceili(float(speed(a, skill)) / UNIT) - 1) if _mine(a, skill) else a.attack_times_add()


## 一套里每个目标几段：不走动作序列的看招内段数（翼刃连刺 3、脉动 5），走序列的 1（段在序列里）；云裳双针并行 ×2。不归这里管的招按 1
static func set_len(a, skill: Dictionary) -> int:
	return set_hits(a, skill) * (1 if skill.get("_rw_draw_sword", false) else XYunshang.repeats(a, skill, 1)) if _mine(a, skill) else 1


static func set_hits(a, skill: Dictionary) -> int:
	return 1 if not on() or XActionSequence.has_sequence(skill) else XTianqiFukong.repeats(a, skill, maxi(1, int(skill.get("repeats", 1))))


## 这一招每个目标打几段、最后几段是外源的和各自比例、其中尾击几段：{times, tail, rest}。只读。
## times 是各层包装算完的段数，普攻以外的招（和自己换掉段数的招）原样用它
static func plan(a, skill: Dictionary, times: int) -> Dictionary:
	if not _mine(a, skill) or XYomiJingliu._j_action(a, skill) or XYomiJingliu._yomi_action(a, skill) or XLiuying._action(a, skill):
		return {"times": times, "tail": [], "rest": 0}
	var v := speed(a, skill)
	var per := set_len(a, skill)
	var base := 1 if v == UNIT else 1 + XTianqiLedger.own_attack_times(a)
	var tail := []
	tail.resize((v / UNIT - base) * per)
	tail.fill(1.0)
	var rest := v % UNIT
	for i in (per if rest > 0 else 0):
		tail.append(float(rest) / UNIT)
	return {"times": base * per + tail.size(), "tail": tail, "rest": per if rest > 0 else 0}


## 出手处用：定下段数，并把七印「最后一段」记的计划段数对上（尾击不算段，最后一段落在它前面那一段）
static func cast_plan(logic, a, skill: Dictionary, times: int) -> Dictionary:
	var p := plan(a, skill, times)
	if _mine(a, skill) and XTianqiQiyinEffects._active(logic) and XTianqiQiyinEffects._is_damage(skill) and int(XTianqiQiyinEffects._store(logic).depth) == 0:
		XTianqiQiyinEffects._store(logic).act.planned = maxi(1, int(p.times) - int(p.rest))
	return p


## 外源多打的每个整套回几成平值 TP、MP（D567），小数向下取整；自带的套数全额，尾击不回
const OUTER_GAIN_PCT := 50


## 比例 rate 的外源份回多少平值；rate＝0 表示不是外源份
static func outer_gain(rate: float, v: float) -> float:
	if rate <= 0.0:
		return v
	return floorf(v * OUTER_GAIN_PCT / 100.0) if rate >= 1.0 else 0.0


## 随机多目标的普攻（范围 3～6）：每打一套重抽一次还活着的目标（方案一.3）。一套之内有人倒了照原招跳过
static func repicks(a, skill: Dictionary) -> bool:
	return _mine(a, skill) and int(skill.get("scope", 1)) in [3, 4, 5, 6]


## 估伤、战力用：普攻折成几段全额的；别的招原样返回 n
static func effective(a, skill: Dictionary, n: float) -> float:
	if not _mine(a, skill) or XYomiJingliu._j_action(a, skill) or XYomiJingliu._yomi_action(a, skill) or XLiuying._action(a, skill):
		return n
	return float(speed(a, skill)) / UNIT * set_len(a, skill)


## 面板「攻击速度」：百分数四舍五入到整数；破晓、甚尔写明
static func speed_text(a) -> String:
	var sk: Dictionary = a.attack_skill()
	if XToji.own(a) and XToji.is_main(int(sk.get("id", 0))):
		var up := (toji_mult(a) - 1.0) * 100.0
		return "100%" if is_zero_approx(up) else "100%%（伤害 +%s%%）" % _num(up)
	if dawned(a, sk):
		return "固定 1 次（破晓）"
	return "%d%%" % roundi(float(speed(a, sk)) / 100.0)


## 说明卡：普攻写当前打几套，别的招写对口回响的几率；没有加成就不写（T979）
static func card_rows(a, skill: Dictionary) -> Array:
	if not on() or not a is XActor or not skill.has("stypeId"):
		return []
	if not a.is_attack(skill):
		if not XTianqiAffixBattle.can_recast_skill(null, a, skill):  # 每场一次之类不回响的招，写了就是骗人
			return []
		var kind := XTianqiEcho.kind_of(skill)
		var echo := XTianqiEcho.chance(a, kind)
		return [XTianqiSkillText._row("%s %d%%" % [XTianqiEcho.name_of(kind), roundi(echo)])] if echo > 0.0 else []
	var v := speed(a, skill)
	if v <= UNIT:
		return []
	var per := set_hits(a, skill)
	var text := "普攻 %d 次" % ceili(float(v) / UNIT) + ("（每次 %d 段）" % per if per > 1 else "")
	if v % UNIT > 0:  # 零头那一次按比例出伤（plan().tail，必定打出）
		text += "，末次伤害 %d%%" % roundi(float(v % UNIT) / 100.0)
	return [XTianqiSkillText._row(text)]


## 正在结算的这一下是不是尾击（XBattleLogic.apply 从头到尾有效）
static func is_tail(logic) -> bool:
	return logic != null and not logic._extra_hit.is_empty() and float(logic._extra_hit.rate) < 1.0


## 出手处轮到的这一段是不是尾击（还没进 apply，_invoke 判反击用）
static func seg_tail(logic, skill: Dictionary) -> bool:
	return int(logic._extra_seg) > 0 and int(logic._extra_seg) == int(skill.get("id", 0)) and float(logic._extra_rate) < 1.0


## 尾击的单段上限跟着份额收窄：不是尾击 1
static func tail_share(logic) -> float:
	return float(logic._extra_hit.rate) if is_tail(logic) else 1.0


# ---- 甚尔：不加段，整套伤害提高 ----

## 整套伤害的乘数：名义外加攻速（自带＋外源，不打折）每 100 点 +extra_pct%，四把咒具一样
static func toji_mult(a) -> float:
	return 1.0 + float((XTianqiLedger.own_attack_times(a) * 100 + outer_pct(a)) * int(_row(a).get("extra_pct", 5))) / UNIT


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
	return float(n) * float(w.get("pct", 0)) / 100.0 * float(_row(a).get("warm_pct", 100)) / 100.0


## XActorDamageHooks.module_parts：热手进伤害加成池；甚尔整套提高
static func damage_ops(item: Dictionary, a, b) -> Array:
	if not (a is XActor) or not (b is XEnemy) or not on() or not int(item.get("damage", {}).get("type", 0)) in [1, 5] or not a.is_attack(item):
		return []
	var out := []
	var logic = XAlienBattle.active_logic()
	var warm := warm_bonus(logic, a)
	if warm > 0.0:
		out.append({"op": "add", "field": "finalAdd", "value": warm})
	if XToji.own(a) and XToji.is_main(int(item.get("id", 0))):
		var m := 1.0
		if _relic:
			pass  # 钥匙串、雷火弹：不是主动那一下，不提高
		elif logic == null or logic._hit_direct == null:
			m = toji_mult(a)  # 估伤、面板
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
	if is_tail(logic):
		return false  # 尾击不挂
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

const ZHIHU_DESC := ["主动普攻视为凡技，受技能与凡技伤害加成\n主动普攻命中后回复 10 TP 与 5% 最大魔法（每次出手限 1 次）",
	"主动普攻视为凡技（受技能与凡技伤害加成），攻击速度 +100%；命中后回复 10 TP 与 5% 最大魔法（每次出手限 1 次）\n热手：主动普攻命中后，本场普攻的物理、魔法伤害 +5%（上限 +20%，每次出手限 1 次）"]


## 道法「连击」选择时的说明（没定到人）
const LIANJI_DESC := "攻击速度 +50%，真形起 +100%"


## 道法「连击」这个人现在的说明
static func lianji_text(a) -> String:
	var pct := lianji_pct(a)
	if XToji.own(a):
		return "攻击速度转为伤害 +%s%%" % _num(float(_row(a).get("extra_pct", 5)) * pct / 100.0)
	var now := replaced_id(a)
	if on() and _d().get("one_share", []).any(func(x): return int(x) == now):
		return "手中武器的普攻不受攻击速度影响"
	return "攻击速度 +%s%%" % _num(float(pct * disc_pct(a, {"id": now})) / 100.0)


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
