class_name XBattleEval
extends RefCounted
## 敌我共用的只读估值内核（T282，Neon 评估卡 2「统一预览引擎＋同源估值底座」）。
## 我方 XSmartAI（策略壳：角色档案、背包、异化投影、魔炮、铺垫）和将来的敌方 AI（T277：六维只调 opts 与温度，不进本类）都从这里取：
## - 统一估伤：XDamage.calculate(..., preview) → XDamage.finish(execute=false)，跟正式结算同一条乘区链
##   （技能重构公式、元素牌组弱点／耐性／免疫／高阶、伤害加成总账五池与九线封顶、统一防御率、天启档位、烙印破防 ×1.3、弱者词条、七印器印、防御减半）；
##   公式本身的值（rawValue）由调用方给（我方走角色档案的受控估算），缺省走 raw_value（随机固定 0.5 的只读求值，不安全的写法 0）。
## - 打分零件：威胁度 threat、伤害效用 damage_utility、护盾 shield_points、急需度 recovery_score、增减益 benefit、目标列表 targets、
##   通用一招打分 score_skill（敌方 AI 直接用；我方 XSmartAI 有自己的、与原版插件对齐的 score_candidate，只借零件）。
## 全程只读：不改 HP／MP／TP／状态／护盾／账本／印记，不抽战斗随机流也不抽全局 randf（专项 xiyou_tianqi_smart_ai_eval 逐项比指纹）。
## 不读六维（D234）：阵营差别只在调用方传的 allies／foes 与 opts。

## opts 约定（缺省全开＝我方口径）：
##   check_weakness  元素弱点／耐性／免疫算进估伤（关＝元素按 1 估，给低战商敌人用）
##   check_kill      能击杀加分
##   check_shield    剩余血量算上护盾（原生＋来源账本）
##   ally_weight     对友方的治疗／护盾／增益分的倍率（配合）
##   raw             Callable(a, t, rec) -> float：公式本身的值（调用方的受控估算）；不给走 raw_value
const DEFAULT_OPTS := {"check_weakness": true, "check_kill": true, "check_shield": true, "ally_weight": 1.0}

## T878：启封我方自动出手「该放大招时放大招」。原来给队友加状态一人固定 5000、全队合计两万，压过任何大招；100TP 的大招又被代价折得比 50TP 的爆发还低。
## 开着时（只对启封存档里我方角色，敌方 AI 与西游档不进）：给友方加状态／加能力的分按人降、全队合计封顶，手里有大招或爆发能放时再打折；TP 代价减轻。
## 治疗、护盾、复活、解除减益、对敌人的控制和减益都不动；残血（血＋盾低于四成）的队友照旧给满分，保命的增益不会被压。false＝全部回到原来的打分
static var TQ_BIG_FIRST := true
static var TQ_BUFF_TEAM := 1800.0  # 全队增益里每人每个状态（原 5000）
static var TQ_BUFF_SOLO := 5000.0  # 单人、自己用的增益每个状态
static var TQ_BUFF_CAP := 6500.0  # 一招的增益分合计上限
static var TQ_BUFF_READY := 0.5  # 有大招／爆发能放时增益分再乘
static var TQ_TP_RATE := [0.05, 0.08]  # TP 代价系数：占上限、占现有（原 0.25、0.35）
static var TQ_DEBUFF_HIT := 2500.0  # 伤害招附带的减益（不含控制）每个状态（原 4200：低伤带减益的招压过五倍伤害的招，艾坤 31 层一直投球不灌篮）；单独的减益招、控制不动
static var TQ_DEBUFF_READY := 0.5  # T902：手里有大招／爆发能放时，估伤又明显低的小招附带的减益（控制不算）再乘；和增益打折同一个道理。只剩一个敌人时小招顺带的减益常把大招压下去。1＝回退
static var TQ_WEAK_HIT := 0.002  # 最强一击不到敌人总血这个比例的算纯辅助（伤害效用按自己最强一击归一，两千点的普攻也有五千多分）
static var TQ_WEAK_BUFF := 1.7  # 纯辅助的增益分再乘；0 分的（身上已有同一增益）照旧 0，只补缺的
static var TQ_DEBUFF_WEAK := 0.75  # T902：小招估伤低于本回合最强一击这个比例才打折；伤害差不多的小招留着减益分，省下的能量不亏
const TQ_ATTACK_BASE := 5500.0  # 长战里对单个首领最好一招的攻击分大约这么多
const TQ_BIG_TP := 50.0  # 耗 TP 到这个数的伤害招算大招／爆发
const TQ_BUFF_URGENT := 0.4  # 血＋盾低于这个比例算残血

var logic: XBattleLogic
var user: XBattler
var allies: Array
var foes: Array
var opts: Dictionary
## 缓存的附加键（我方铺垫后的视图序号：同一个人换了视图，能力值和状态都变了，缓存各记各的）
var view := 0
var _hit_cache := {}
var _vars = null
## 缓存命中统计（性能基准看：一次选招算了几次结算链、命中几次）
static var stat_calls := 0
static var stat_hits := 0


## 变量表（logic.vars() 每次现拼 5000 格）：一次估值里不变，只拼一次
func vars() -> Array:
	if _vars == null:
		_vars = logic.vars()
	return _vars


## allies／foes：从 user 这一方看的友方（含已阵亡，复活要用）与敌方（存活）
func _init(l: XBattleLogic, u: XBattler, a: Array, f: Array, o := {}) -> void:
	logic = l
	user = u
	allies = a
	foes = f
	opts = DEFAULT_OPTS.duplicate()
	opts.merge(o, true)


## 我方：create_for(logic, actor)；敌方：create_for(logic, enemy)
static func create_for(l: XBattleLogic, u: XBattler, o := {}) -> XBattleEval:
	var mine := u is XActor
	var a: Array = l.actors if mine else l.enemies
	var f: Array = l.alive(l.enemies) if mine else l.alive(l.actors)
	return XBattleEval.new(l, u, a, f, o)


# ---- 技能范围（RPG Maker scope）----
static func is_item(rec: Dictionary) -> bool:
	return rec.has("itypeId")


static func scope_of(rec: Dictionary) -> int:
	return int(rec.get("scope", 0))


static func for_opponent(rec: Dictionary) -> bool:
	return scope_of(rec) in [1, 2, 3, 4, 5, 6]


static func for_friend(rec: Dictionary) -> bool:
	return scope_of(rec) in [7, 8, 9, 10, 11]


static func for_user(rec: Dictionary) -> bool:
	return scope_of(rec) == 11


static func for_dead_friend(rec: Dictionary) -> bool:
	return scope_of(rec) in [9, 10]


static func for_all(rec: Dictionary) -> bool:
	return scope_of(rec) in [2, 8, 10]


static func for_random(rec: Dictionary) -> bool:
	return scope_of(rec) in [3, 4, 5, 6]


static func num_targets(rec: Dictionary) -> int:
	return scope_of(rec) - 2 if for_random(rec) else 0


## 这招能落到谁身上（从 user 这一方看）；嘲讽／挑衅预过滤留给卡 3
func targets(rec: Dictionary) -> Array:
	if for_opponent(rec):
		return foes
	if for_user(rec):
		return [user]
	return allies.filter(func(t): return t.is_dead() if for_dead_friend(rec) else t.is_alive())


# ---- 状态判断（热循环里调，正则预编译：T281 核查 P3-3）----
static var _buff_tag_re := RegEx.create_from_string("(?i)<BuffType\\s*:\\s*([^>]+)>")
static var _harm_tag_re := RegEx.create_from_string("(?i)(减益|异常|削弱|debuff|诅咒|毒|破甲|封印|眩晕)")
static var _good_tag_re := RegEx.create_from_string("(?i)(增益|强化|buff)")
static var _harm_name_re := RegEx.create_from_string("(中毒|诅咒|流血|灼伤|眩晕|沉默|封印|虚弱|破甲|麻痹|失明)")


static func harmful_state(id: int) -> bool:
	var st := XDB.rec("States", id)
	if st.is_empty():
		return false
	if XSideStatus.unified():
		return XSideStatus.debuff_tab(st)  # T1020 返修 1：启封统一分类
	var tag := _buff_tag_re.search(str(st.get("note", "")))
	if tag and _harm_tag_re.search(tag.get_string(1)):
		return true
	if tag and _good_tag_re.search(tag.get_string(1)):
		return false
	if int(st.get("restriction", 0)) > 0:
		return true
	for t in st.get("traits", []):
		if (int(t.code) == 21 and float(t.value) < 1.0) or (int(t.code) == 22 and float(t.value) < 0.0):
			return true
	return _harm_name_re.search(str(st.get("name", ""))) != null


static var _boss_ids := {}
static var _boss_key_re := RegEx.create_from_string("^boss-\\d+$")


static func is_boss(e: XBattler) -> bool:
	if not e is XEnemy:
		return false
	if _boss_ids.is_empty():
		var p := XDB.plugin("MOG_BossHP")
		for k in p:
			if _boss_key_re.search(str(k)) and str(p[k]).is_valid_int() and int(p[k]) > 0:
				_boss_ids[int(p[k])] = true
		_boss_ids[-1] = true
	var meta: Dictionary = e.data().get("meta", {})
	return XTianqiCombat.boss_or(e, _boss_ids.has(int(e.data().get("id", 0))) or meta.has("boss") or meta.has("Boss"))


## 护盾量：原生护盾；ledger 开时再加来源护盾账本（谷雨、屠苏、璇等）
static func shield_points(t: XBattler, ledger: bool) -> float:
	return maxf(0.0, t.shield) + (XShieldLedger.amount(t) if ledger else 0.0)


# ---- 统一估伤（XDamage 预览）----
const _UNSAFE_SUBS := ["user\\.skillMasteryLevel\\(item\\.id\\)", "(?:a|b|user|target)\\.isStateAffected\\(\\d+\\)",
	"(?:a|b|user|target)\\.hpRate\\(\\)", "(?:a|b|user|target)\\.(?:mhp|mmp|hp|mp|tp|atk|def|mat|mdf|agi|luk|level|hit|cri)\\b",
	"v\\[\\d+\\]", "Math\\.(?:floor|ceil|round|max|min|abs|pow|sqrt)\\b"]
static var _safe_subs: Array = []
static var _safe_plain_re := RegEx.create_from_string("^[\\d\\s.+*/()%\\-,?:<>=!&|]+$")
static var _safe_assign_re := RegEx.create_from_string("(?:^|[^=!<>])=(?!=)|\\+\\+|--")
static var _safe_cache := {}


## Codex_SmartBattleAI 只让「安全的」算式参与估算：替换已知只读写法后只剩算术就算，否则 0
static func formula_safe(formula: String) -> bool:
	if _safe_cache.has(formula):
		return _safe_cache[formula]
	if _safe_subs.is_empty():
		for p in _UNSAFE_SUBS:
			_safe_subs.append(RegEx.create_from_string(p))
	var s := formula.replace("Math.random()", "0.5")
	for re in _safe_subs:
		s = (re as RegEx).sub(s, "1", true)
	var ok := _safe_plain_re.search(s) != null and _safe_assign_re.search(s) == null
	_safe_cache[formula] = ok
	return ok


## 天启篇重构技（技能重构模块、五条悟茈）
static func tq_module(rec: Dictionary) -> bool:
	var program: Dictionary = rec.get("damage", {}).get("formulaProgram", {})
	var mod := str(program.get("module", ""))
	return str(program.get("status", "")) == "module" and not mod.is_empty() and mod in [XTianqiSkills.MODULE, XTianqiGeneralBooks.MODULE, "gojo", XTianqiFukong.MODULE]


## 公式只读求值：randf 固定 0.5（不抽实战随机数）；五条悟茈读当前对数（XGojo.ai_preview，只读）
func formula_preview(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	var dmg: Dictionary = rec.get("damage", {})
	var preview := rec.duplicate()
	preview.damage = dmg.duplicate()
	if dmg.get("formulaGd") is String:
		preview.damage.formulaGd = dmg.formulaGd.replace("randf()", "0.5")
	XGojo.ai_preview = tq_module(rec) and XTianqiSkills.cards_on()
	var value := XDamage.eval_formula(preview, a, t, vars())
	XGojo.ai_preview = false
	return value


## 缺省的公式值：重构技、利姆露模块技和「安全的」算式只读求值，其余 0（不认识的写法不猜）
func raw_value(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	var line = XTianqiEnemyLine.formula(rec, a, t)  # T993：启封敌人改招，估伤和结算读同一份
	if line != null:
		return float(line)
	var prog: Dictionary = rec.get("damage", {}).get("formulaProgram", {})
	if tq_module(rec) or (str(prog.get("status", "")) == "module" and str(prog.get("module", "")) == "rimuru") or formula_safe(str(rec.get("damage", {}).get("formula", "0"))):
		return formula_preview(a, t, rec)
	return 0.0


## 一段的结算值（正＝伤害，负＝回复／吸收），同正式 _damage_value 的 calculate → finish 链（XDamage.preview_detail），但 preview、不浮动、不执行：
## Confirm／固定减伤／React 都只算不写；不传 random（混沌元素取第一档、不掷骰）；伤害加成总账守卫静音（选招试算不是真出手）。
## raw：公式本身的值（带符号，治疗为负）。返回 {value, criticalIf（暴击倍率）, tianqiKind（元素判定）}
func hit_detail(a: XBattler, t: XBattler, rec: Dictionary, raw: float) -> Dictionary:
	var key := "%d|%d|%d|%f|%f|%f|%f|%f|%d" % [a.get_instance_id(), t.get_instance_id(), int(rec.get("id", 0)), raw, a.hp, a.mp, a.tp, t.hp, view]
	if _hit_cache.has(key):
		stat_hits += 1
		return _hit_cache[key]
	stat_calls += 1
	var o := {"critical": false, "vars": vars(), "rawValue": raw, "battleRound": maxi(1, logic.turn), "tianqi_logic": logic}
	if not bool(opts.check_weakness):
		o.elements = [0]  # 低战商：不看元素（按无属性估）
	var d := XDamage.preview_detail(rec, a, t, o)
	_hit_cache[key] = d
	return d


func hit_value(a: XBattler, t: XBattler, rec: Dictionary, raw: float) -> float:
	return float(hit_detail(a, t, rec, raw).value)


## 期望伤害（HP 伤害类 1／5、MP 伤害 2／6）：每段 = 不暴击 ×(1−p ＋ p×暴击倍率)，再 × 段数 × 命中 ×（1−闪避）。
## 暴击按 criticalIf 折算、不再整条重算（一次 calculate 两三毫秒；暴击只差这一个乘项，Confirm 里看暴击的少数状态忽略）
func expected_damage(a: XBattler, t: XBattler, rec: Dictionary, raw: float, hits := 1.0) -> float:
	var d := hit_detail(a, t, rec, maxf(0.0, raw))
	var normal := float(d.value)
	if not is_finite(normal) or normal <= 0.0:
		return 0.0
	var p := clampf(logic.item_cri(a, rec, t), 0.0, 1.0) if bool(rec.get("damage", {}).get("critical", false)) else 0.0
	var hit := logic.item_hit(a, rec, t) * (1.0 - logic.item_eva(a, rec, t))
	return normal * (1.0 - p + p * maxf(1.0, float(d.criticalIf))) * clampf(hits, 1.0, 32.0) * hit


## 回复量（类型 3／4）：结算值取正（已含受益者 rec、治疗加成）
func heal_value(a: XBattler, t: XBattler, rec: Dictionary, raw: float) -> float:
	return maxf(0.0, -hit_value(a, t, rec, -absf(raw)))


## 这招对这个目标的元素判定（天启篇元素牌组）：weak／resist／immune／higher_*／neutral 等；不看元素时 neutral
func element_kind(t: XBattler, rec: Dictionary) -> String:
	if not bool(opts.check_weakness):
		return "neutral"
	if not t is XEnemy or not XTianqiElements.deck_on():
		return _rate_kind(t, rec)  # 我方（敌方 AI 看我方）或没开元素牌组：按属性有效度（T282 核查 P2-1）
	var best := "neutral"
	var best_rate := -INF
	for raw_e in XDamage.action_elements(rec, user):
		var e := XTianqiElements.map_element_id(int(raw_e))
		if e <= 0:
			continue
		var info := XTianqiElements.element_rate_for(t, e, false, logic, {"preview": true})
		if float(info.rate) > best_rate:
			best_rate = float(info.rate)
			best = str(info.kind)
	return best


## 属性有效度口径：取这招各属性里对目标最有利的一个；0＝immune，<1＝resist，>1＝weak，<0 记 absorb
func _rate_kind(t: XBattler, rec: Dictionary) -> String:
	var best := -INF
	for raw_e in XDamage.action_elements(rec, user):
		if int(raw_e) > 0:
			best = maxf(best, t.element_rate(int(raw_e)))
	if best == -INF or is_equal_approx(best, 1.0):
		return "neutral"
	return "absorb" if best < 0.0 else "immune" if best == 0.0 else "resist" if best < 1.0 else "weak"


# ---- 打分零件（数值同 XSmartAI 原版移植，敌我共用）----
## T878 的新打分此刻生不生效
func big_first() -> bool:
	return TQ_BIG_FIRST and user is XActor and XTianqiSkills.cards_on(logic.state)


## 增益分的倍数：群攻打几个敌人分就翻几倍，增益也跟着这一刻最好的攻击分同比放大（单个敌人时约 1 倍），不然敌人一多辅助就再也不上增益
static func buff_scale(best_attack: float) -> float:
	return clampf(best_attack / TQ_ATTACK_BASE, 1.0, 4.0)


## 最强一击对敌人总血的比例
static func hit_share(best_hit: float, foes: Array) -> float:
	var hp := 0.0
	for t in foes:
		hp += t.mhp
	return best_hit / maxf(1.0, hp)


## 辅助（base_line.json 的职责）：减益是他的本职。坦克不算——椎名立希就是坦克，照样要会放大招
func support_role() -> bool:
	return user is XActor and str(XTianqiBase.line_data().get("actors", {}).get(str(int(user.actor_id)), {}).get("role", "")) == "辅助"


## T902：控制不只看行动限制，封技能类型（42）、封单个技能（44）的状态也是
static func control_state(st: Dictionary) -> bool:
	return int(st.get("restriction", 0)) > 0 or st.get("traits", []).any(func(x): return int(x.code) in [42, 44])


## T902：这一招附带减益的分乘几。damage、best 都是打到全体敌人身上的总伤。单独的减益招、控制、大招自己、估伤接近本回合最强一击的不打折，辅助不打折
func debuff_ready_rate(rec: Dictionary, tp: float, damage: float, best: float) -> float:
	return TQ_DEBUFF_READY if damage < best * TQ_DEBUFF_WEAK and tp < TQ_BIG_TP and int(rec.get("damage", {}).get("type", 0)) in [1, 5] and big_first() and not support_role() else 1.0


## 增益分封顶、放大、有大招能放时打折以后，和原来合计差多少（加回总分用；buffs＝这招各目标增益分合计）
func buff_adjust(buffs: float, big_ready: bool, scale := 1.0) -> float:
	return minf(buffs, TQ_BUFF_CAP) * scale * (TQ_BUFF_READY if big_ready else 1.0) - buffs


## 威胁度：0.8＋0.35×(攻＋魔＋0.3速)/本方对手里最高的，首领 +0.15，封顶 1.4
func threat(t: XBattler) -> float:
	return threat_in(t, foes)


static func threat_in(t: XBattler, list: Array) -> float:
	var power := func(b): return maxf(1.0, b.atk + b.mat + b.agi * 0.3)
	var highest := 1.0
	for f in list:
		highest = maxf(highest, power.call(f))
	return minf(1.4, 0.8 + 0.35 * power.call(t) / highest + (0.15 if is_boss(t) else 0.0))


## 伤害效用：威胁度 ×(11000×伤害/剩余HP ＋ 能击杀 7000 ＋ 4000×伤害/本回合最大伤害)；剩余 HP 按 HP＋护盾
func damage_utility(t: XBattler, damage: float, damage_scale := 0.0, ledger := true) -> float:
	var hp := maxf(1.0, t.hp + (shield_points(t, ledger) if bool(opts.check_shield) else 0.0))
	var effective := minf(hp, maxf(0.0, damage))
	if effective <= 0.0:
		return 0.0
	var relative := 4000.0 * effective / damage_scale if damage_scale > 0.0 else 0.0
	return threat(t) * (11000.0 * effective / hp + (7000.0 if damage >= hp and bool(opts.check_kill) else 0.0) + relative)


## 回复急需度：复活 60000；缺血 18% 以上或血＋盾低于 40% 时按急需度给分，低于 25% 还能补一成再 +22000；缺蓝、缺 TP 另算
func recovery_score(t: XBattler, heal_hp: float, heal_mp: float, tp_gain: float, ledger := true) -> float:
	var mx := maxf(1.0, t.mhp)
	var missing := maxf(0.0, mx - t.hp)
	var rate := minf(1.0, (t.hp + (shield_points(t, ledger) if bool(opts.check_shield) else 0.0)) / mx)  # check_shield 同 damage_utility（P3-2）
	var score := 0.0
	var effective := minf(missing, heal_hp)
	if missing / mx >= 0.18 or rate < 0.4:
		var urgency := 6.0 if rate < 0.25 else 3.5 if rate < 0.4 else 2.2 if rate < 0.6 else 1.0 if rate < 0.82 else 0.2
		score += 28000.0 * effective / mx * urgency
		if rate < 0.25 and effective / mx >= 0.10:
			score += 22000.0
	var missing_mp := maxf(0.0, t.mmp - t.mp)
	if t.mp / maxf(1.0, t.mmp) < 0.45 and missing_mp > 0.0:
		score += 6500.0 * minf(missing_mp, heal_mp) / maxf(1.0, t.mmp)
	if t.tp < t.max_tp() * 0.4 and t.skills().any(func(s): return int(s.get("tpCost", 0)) > 0):
		score += 3000.0 * minf(t.max_tp() - t.tp, tp_gain) / maxf(1.0, t.max_tp())
	return score


static func _hyper_armor(t) -> bool:
	return t is XEnemy and t.boss_difficulty_boss and t.boss_hyper_armor


var buff_points := 0.0  # 上一次 benefit 里属于「给友方加增益」的分（T878：封顶和打折只动这部分）


## 增减益与状态收益（长战才计满）；opp／fri：这招对敌／对友（异化投影时由调用方按投影给）
func benefit(t: XBattler, rec: Dictionary, long_fight: bool, opp: bool, fri: bool, debuff_rate := 1.0) -> float:
	var score := 0.0
	buff_points = 0.0
	var tune := fri and big_first() and t.hp + shield_points(t, true) >= t.mhp * TQ_BUFF_URGENT
	var debuff_value := TQ_DEBUFF_HIT if opp and int(rec.get("damage", {}).get("type", 0)) in [1, 5] and big_first() else 4200.0
	debuff_value *= debuff_rate
	var state_value := 5000.0 if not tune else TQ_BUFF_TEAM if for_all(rec) else TQ_BUFF_SOLO
	for e in rec.get("effects", []):
		var code := int(e.code)
		var id := int(e.dataId)
		var harmful := harmful_state(id)
		var st := XDB.rec("States", id)
		# 有霸体的难度 Boss（CodexBossDifficulty.hasHyperArmor）不估控制状态（isControlState），也不估解除霸体 2651（审查第 76 期）
		if code == 21 and id > 1 and harmful == opp and not t.is_state_affected(id) and not t.traits_set(XBattler.TRAIT_STATE_RESIST).has(id) \
				and not (_hyper_armor(t) and XEnemy.boss_control_state(id)):
			var probability := minf(1.0, maxf(0.0, float(e.value1)) * logic.state_rate(t, id))
			if float(e.value1) < 1.0 and opp:
				probability *= XTianqiElementEffects.old_state_through(logic, user, t, rec, id)  # 启封（T891）：写明几率的旧状态看该系抗性，估值跟实战同一口径
			var control := int(st.get("restriction", 0)) > 0
			var value := (11000.0 if control else debuff_value) if opp else state_value
			if opp and not control and debuff_rate != 1.0 and control_state(st):
				value /= debuff_rate  # T902：封技、封魔不跟着打折
			score += value * probability * (1.0 if long_fight else 0.18)
			if tune:
				buff_points += value * probability * (1.0 if long_fight else 0.18)
		if code == 22 and id > 1 and t.is_state_affected(id) and not (id == XEnemy.BOSS_ARMOR_STATE and _hyper_armor(t)):
			if fri and harmful:
				score += 40000.0 if int(st.get("restriction", 0)) > 0 else 16000.0
			if opp and not harmful:
				score += 7000.0
		var weight: float = [0.1, 0.1, 1, 1, 1, 1, 0.25, 0.25][id] if id >= 0 and id < 8 else 1.0
		var buff: int = t.buffs[id] if id >= 0 and id < 8 else 0
		if code == 31 and fri and buff < 2:
			score += 2200.0 * weight * (2 - buff) * (1.0 if long_fight else 0.1)
			if tune:
				buff_points += 2200.0 * weight * (2 - buff) * (1.0 if long_fight else 0.1)
		if code == 32 and opp and buff > -2:
			score += 3000.0 * weight * (2 + buff) * (1.0 if long_fight else 0.2) * debuff_rate
		if code == 33 and opp and buff > 0:
			score += 6500.0
		if code == 34 and fri and buff < 0:
			score += 16000.0
	if fri:
		for id in XTianqiBuffType.cleansable(rec, t):  # T1029：按类型净化，和效果 22 同样算分
			if harmful_state(id):
				score += 40000.0 if int(XDB.rec("States", id).get("restriction", 0)) > 0 else 16000.0
	return score


## 代价倍率：药 0.65；技能按 MP／TP／HP 消耗比例
func cost_multiplier(rec: Dictionary) -> float:
	if is_item(rec):
		return 0.65
	var c := logic.skill_cost(user, rec)
	var hp := float(XBattleLogic.skill_hp_cost(user, rec)) + XTianqiSkills.self_hp_loss(user, rec)  # T881：放完生命降到 1 点的招照生命代价算
	var burn := XTianqiWeakB5B.hp_cost_info(logic, user, rec)  # 弱者专属词条 莉娜「燃血」（T906／T910）：余烬里额外（或替代）付生命
	if bool(burn.replace_mp):
		c = {"mp": 0, "tp": c.tp}
	hp += int(burn.hp)
	var after := (user.hp - hp) / maxf(1.0, user.mhp)
	var danger := (4.0 if after < 0.25 else 1.6 if after < 0.5 else 0.0) if hp > 0.0 else 0.0
	var tp_rate: Array = TQ_TP_RATE if big_first() else [0.25, 0.35]
	return 1.0 / (1.0 + 0.25 * c.mp / maxf(1.0, user.mmp) + 0.6 * c.mp / maxf(1.0, user.mp)
		+ tp_rate[0] * c.tp / maxf(1.0, user.max_tp()) + tp_rate[1] * c.tp / maxf(1.0, user.tp)
		+ 1.5 * hp / maxf(1.0, user.hp) + danger)


func _raw(t: XBattler, rec: Dictionary) -> float:
	var f = opts.get("raw")
	return float(f.call(user, t, rec)) if f is Callable and f.is_valid() else raw_value(user, t, rec)


## 段数：攻击追加次数 × 行动序列 ACTION EFFECT 条数（转换器 yepEffects）
func hits_of(rec: Dictionary) -> float:
	rec = XRaven.project(user, rec)
	return XTianqiAttackLine.effective(user, rec, float(XBattleLogic.attack_repeats(user, rec, 1))) * maxf(1.0, float(rec.get("yepEffects", 1)) - XTianqiSkills.gear_if_off(user, rec))


## 通用一招打分（给敌方 AI 用）：返回 {score, target(XBattler 或 null＝全体／随机)}。
## ctx：{long_fight(bool), damage_scale(float，本回合最大期望伤害；0 不算相对项)}
func score_skill(rec: Dictionary, ctx := {}) -> Dictionary:
	var list := targets(rec)
	if list.is_empty():
		return {"score": 0.0, "target": null}
	var long_fight := bool(ctx.get("long_fight", false))
	var scale := float(ctx.get("damage_scale", 0.0))
	var dmg_type := int(rec.get("damage", {}).get("type", 0))
	var opp := for_opponent(rec)
	var fri := for_friend(rec)
	var ally_w := float(opts.ally_weight)
	var rows := []
	for t in list:
		var score := 0.0
		var hit_damage := 0.0
		if opp and dmg_type in [1, 5]:
			hit_damage = expected_damage(user, t, rec, _raw(t, rec), hits_of(rec))
			score += damage_utility(t, hit_damage, scale)
		elif opp and dmg_type in [2, 6]:
			score += 4000.0 * minf(t.mp, expected_damage(user, t, rec, _raw(t, rec), hits_of(rec))) / maxf(1.0, t.mmp)
		if fri:
			var hp := 0.0
			var mp := 0.0
			var tp := 0.0
			if dmg_type in [3, 4] and t.is_alive():
				var h := heal_value(user, t, rec, _raw(t, rec))
				hp = h if dmg_type == 3 else 0.0
				mp = h if dmg_type == 4 else 0.0
			for e in rec.get("effects", []):
				match int(e.code):
					11: hp += (t.mhp * float(e.value1) + float(e.value2)) * maxf(0.0, t.rec)
					12: mp += (t.mmp * float(e.value1) + float(e.value2)) * maxf(0.0, t.rec)
					13: tp += float(e.value1)
			if for_dead_friend(rec) and t.is_dead():
				var revives: bool = rec.get("effects", []).any(func(e): return int(e.code) == 22 and int(e.dataId) == 1)
				score += 60000.0 if revives or dmg_type == 3 else 0.0
			elif t.is_alive():
				score += recovery_score(t, hp, mp, tp)
		score += benefit(t, rec, long_fight, opp, fri)
		if fri and not for_user(rec) and t != user:
			score *= ally_w  # 配合只折给队友的；自保（scope 11、自己）不折（T282 核查 P2-1）
		rows.append({"target": t, "score": score, "hitDamage": hit_damage})
	var best: Dictionary = rows[0]
	var total := 0.0
	for r in rows:
		if r.score > best.score:
			best = r
		total += r.score
	var out := 0.0
	if for_random(rec):
		out = total / rows.size() * maxf(1.0, num_targets(rec)) * 0.9  # 随机 n 下：按平均目标估
	else:
		out = total if for_all(rec) else float(best.score)
	return {"score": out * cost_multiplier(rec), "target": null if for_all(rec) or for_random(rec) else best.target}
