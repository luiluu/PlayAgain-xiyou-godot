class_name XTianqiMiemiezi
extends RefCounted
## 【cc·天启篇·T650·未经审查】咩咩子（182）1～49 级棘刺＋50 级棘王战斗机制。
## 依据：私密仓《重制设定/天启篇_新角色_芙空与咩咩子_设定_v2.3.md》4.1、4.2（含 1.4 通用词、5.3 挂点 1／3／4／7／8／10）。
## 边界：
## - 只在天启篇存档（XTianqi.active）生效；西游档零改动，182 仍由 XTianqiPlaceholders 对西游档隐藏。
## - 骨架（角色、职业、技能号 11531～11550、习得表、卡面、受控自动咆哮三步）在 XTianqiFukong（K1）；本文件只放咩咩子的战斗逻辑，
##   XTianqiFukong 的分发处各加一行转发到这里（和 K2 红光路、K3 异化路的约定，减少合并冲突）。
## - 号段：状态 11520～11529、11600～11629（协调 12-01 定）；内部隐藏技能 11560～11569。
## - 棘王形态由存档字段 flags.tianqi.miemiezi.king 决定（set_king），入口是奉神老妪「进阶」页（T921，XTianqiMiemieziSoul）。
## - T662 数值与 MP 消耗已按 T628 档上限与 D209 第 12 名收口定值（见 NUMBERS_T662）。
## - 开关：ENABLED＝false 时咩咩子只剩 K1 骨架（棘刺、裂伤等全部不结算）。

static var ENABLED := true

const ACTOR := 182
const SAVE_SECTION := "miemiezi"   # flags.tianqi.miemiezi（XTianqiSave 分区）
const SAVE_KEY := "king"

# ---- 技能号（K1 定的号位，照抄便于读） ----
const MM_FLYING_SPIKE := 11531
const MM_BRUTAL_CHARGE := 11532
const MM_DRAGON_ROAR := 11533
const MM_RUINER_DIVE := 11534
const MM_REGEN_SPIKE := 11535
const MM_SOFTEN_COST := 11536
const MM_DRAGON_FRENZY := 11537
const MM_DRAGON_PRESSURE := 11538
const MM_DESPERATE_REGEN := 11539
const MM_KING_SPIKE := 11540
const MM_KING_CHARGE := 11541
const MM_THORN_ROAR := 11542
const MM_KING_DIVE := 11543
const MM_KING_SLASH := 11544
const MM_KING_NEEDLES := 11545
const MM_KING_IMMORTAL := 11546
const MM_KING_COUNTER := 11547
const MM_KING_FRENZY := 11548
const MM_KING_BERSERK := 11549
const MM_KING_APEX := 11550
const OWN_ACTIVE := [MM_FLYING_SPIKE, MM_BRUTAL_CHARGE, MM_DRAGON_ROAR, MM_RUINER_DIVE,
	MM_KING_SPIKE, MM_KING_CHARGE, MM_THORN_ROAR, MM_KING_DIVE, MM_KING_SLASH, MM_KING_NEEDLES]

## 内部隐藏技能（不入技能栏，派生结算用）
const SK_THORN := 11560        # 飞刺（追加）：溅射、飞射黑刺、连斩剥落飞刺、剥落反击
const SK_BLEED := 11561        # 裂伤（流血）：敌方行动前每层 80%
const SK_DETONATE := 11562     # 裂伤·引爆：每层 80% 结算一次后移除
const HIDDEN_SKILLS := [SK_THORN, SK_BLEED, SK_DETONATE]

# ---- 状态号 ----
const ST_WHITE_1 := 11520      # 11520～11523 白刺·一～四
const ST_BLACK := 11524        # 黑刺
const ST_SOFT := 11525         # 软化
const ST_ARMOR_BREAK := 11526  # 破甲（物抗 −20%，2 回合）
const ST_COWER := 11527        # 畏缩（攻击−15%，2 回合）
const ST_FIELD := 11528        # 尖刺领域（咩咩子身上显示，2 回合）
const ST_ROAR_KING := 11529    # 棘王咆哮（免疫控制、伤害 20% 回复生命，2 回合）
const ST_DIAMOND_0 := 11600    # 金刚棘（0 层）
const ST_DIAMOND_1 := 11601    # 11601～11605 金刚棘·一～五
const ST_LACER_1 := 11606      # 11606～11610 裂伤·一～五（敌方头上）
const STUN_STATE := 29         # 借用现成「眩晕」（1 回合、行动结束解除）
const STATE_IDS := [11520, 11521, 11522, 11523, ST_BLACK, ST_SOFT, ST_ARMOR_BREAK, ST_COWER, ST_FIELD, ST_ROAR_KING,
	11600, 11601, 11602, 11603, 11604, 11605, 11606, 11607, 11608, 11609, 11610]
const CN_NUM := ["", "一", "二", "三", "四", "五"]

# ---- 数值（T662 实测定值，全整数／整数百分比，守 T628 档上限与单段≤11、追击≤3） ----
const SPIKE_MAX := 5
const WHITE_CRI := 0.05            # 白刺每层暴击率
const WHITE_CDMG := 0.10           # 白刺每层暴击伤害
const BLACK_CRI := 0.50            # 黑刺（5 层翻倍）
const BLACK_CDMG := 1.00
const DIAMOND_CRI := 0.10          # 金刚棘每层
const DIAMOND_CDMG := 0.20
const SPIKE_IGNORE_DEF := 0.25     # 黑刺／金刚棘无视防御
const PRESSURE_IGNORE_DEF := 0.15  # 噬龙威压
const STRIP_IGNORE_DEF := 0.50     # 连斩剥落飞刺
const IGNORE_DEF_CAP := 0.50       # 1.4：全稿无视防御合计上限
const CRACK_RATE := 0.30           # 单次受伤超最大生命 30% 碎 1 层
const SOFT_TURNS := 2
const SOFT_DEF_RATE := 0.8
const SOFT_AGI_RATE := 1.3
const PRESSURE_START := 2
const COEF_SPIKE := 3.0            # 飞刺重砸／金刚飞刺砸：常规单体攻击×3（含档 7.5 ≤ 11）
const COEF_SPLASH := 0.6           # 溅射 2 敌：每个攻击力 60%（含档 1.5 ≤ 6.0）
const SPLASH_COUNT := 2
const COEF_CHASE := 1.0            # 噬龙狂热追击／生态霸主反击主目标：攻击×1（含档 2.5）
const COEF_CHASE_SPLASH := 0.1     # 追击／霸主反击溅射另 2 敌：每个攻击力 10%（2×0.1 含档 0.5；主+2溅射＝3.0 ≤ 3.0 守追击上限）
const COEF_CHARGE := 2.0           # 残暴冲撞／裂地冲撞：2 段每段攻击×2（合计 4，含档 10.0 ≤ 20，单段 5.0 ≤ 11）
const CHARGE_HITS := 2
const CHARGE_CDMG := 0.30
const ARMOR_BREAK_RATE := 0.8
const COEF_DIVE := 0.8             # 破棘灭尽旋·天／极主目标本体：4 段每段攻击力 80%（本体 8.0＋5 刺 10.0＋极引爆 5 裂伤 10.0＝28.0 ∈ 24～30）
const SUB_COEF_DIVE := 0.4         # 破棘灭尽旋·天／极副目标本体：4 段每段攻击力 40%（本体 4.0＋极引爆 5 裂伤 10.0＝14.0 ≤ 16，含期望 1 刺 16.0）
const DIVE_HITS := 4
const COEF_BLACK_THORN := 0.8      # 飞射 5 根黑刺：每根攻击力 80%（合计 4.0，含档 10.0；整招主目标 28.0 ∈ 24～30）
const BLACK_THORN_COUNT := 5
const FRENZY_RATE := 0.15          # 噬龙狂热：对生命低于 50% 敌人伤害 +15%（稿区间 15%～20%，整数）
const FRENZY_TP := 10.0            # 击败或破盾回复 10 点 TP（天启篇通用秘籍含花 TP 技能，保留回 TP）
const COEF_SLASH := 1.0            # 金刚崩裂·连斩：5 段每段攻击×1（合计 5，含档 12.5 ≤ 20，单段 2.5 ≤ 11）
const SLASH_HITS := 5
const SLASH_OTHERS := 2
const COEF_STRIP_THORN := 1.0      # 连斩剥落飞刺打全体：攻击×1（含档 2.5 ≤ 10.0；整招合计 15.0 ≤ 20）
const COEF_NEEDLES := 0.8          # 棘钉连射：6 段每段攻击力 80%（满 5 层裂伤 ×1.3 含档 15.6 ≤ 20，单段 2.6 ≤ 11）
const NEEDLES_HITS := 6
const NEEDLES_PER_LAYER := 0.06
const NEEDLES_CAP := 0.30
const NEEDLES_STRIP := 2
const SLASH_STRIP := 1
const LACER_MAX := 5
const LACER_TURNS := 3
const LACER_COEF := 0.8            # Kyo 定 80%
const FIELD_TURNS := 2
const ROAR_TURNS := 2
const ROAR_DRAIN := 0.20
const COWER_RATE := 0.85
const DIVE_HEAL_PER := 0.02
const DIVE_HEAL_CAP := 0.30
const COEF_COUNTER := 0.6          # 剥落反击：每次攻击力 60%，（每回合限 2 次）合计 1.2（含档 3.0 ≤ 3.0，守追击上限）
const COUNTER_PER_TURN := 2
const BERSERK_CAP := 15
const BERSERK_CDMG := 0.02
const BERSERK_DRAIN := 0.01
const APEX_STEP := 0.03            # 每损失 10% 生命攻击、速度 +3%
const APEX_CAP := 0.30
## T838（D469，Kyo 12-17）：破棘灭尽旋·天／极整招（本体、飞射黑刺、极的引爆）×0.7，启封复量 418 万 → 约 292 万；
## 读 XTianqiBase.TUNE_T838A，关掉回 1.0。普通冲撞引爆、流血不动
const DIVE_T838 := 0.7


static func dive_mult() -> float:
	return DIVE_T838 if XTianqiBase.TUNE_T838A and XTianqi.active(XState.current) else 1.0

## T662 咩咩子定值清单（已收口）
const NUMBERS_T662 := {
	"status": "T662已定值",
	"source": "T662（设定 v2.3 4.1～4.2＋T628 档上限＋D209 第 12 名）",
	"spike": {"coef": COEF_SPIKE, "hits": 1, "splash": COEF_SPLASH, "chase": COEF_CHASE, "chase_splash": COEF_CHASE_SPLASH, "mp_pct": 0},
	"charge": {"coef": COEF_CHARGE, "hits": CHARGE_HITS, "mp_pct": 10},
	"roar": {"mp_pct": 10},
	"dive": {"coef": COEF_DIVE, "sub_coef": SUB_COEF_DIVE, "hits": DIVE_HITS, "thorn": COEF_BLACK_THORN, "thorns": BLACK_THORN_COUNT, "mp_pct": 20},
	"frenzy": {"rate": FRENZY_RATE, "tp": FRENZY_TP, "chase_coef": COEF_CHASE, "chase_splash": COEF_CHASE_SPLASH},
	"slash": {"coef": COEF_SLASH, "hits": SLASH_HITS, "strip_thorn": COEF_STRIP_THORN, "mp_pct": 10},
	"needles": {"coef": COEF_NEEDLES, "hits": NEEDLES_HITS, "mp_pct": 10},
	"counter": {"coef": COEF_COUNTER, "per_turn": COUNTER_PER_TURN},
}

# ---- 战斗内临时数据（开战清、战末清；不写存档） ----
static var _temp := {}             # 咩咩子 -> {spikes, diamond, soft_until, hit_turn, counters_turn, counters_n, frenzy_turn, apex_used, field_until, roar_until}
static var _lacer := {}            # 敌人 -> {n, until}
static var _cast := {}             # 本次主动施放帧：{user, id, hits: Array, black, shields: Dictionary, kills: Array}
static var _derived := {}          # 派生结算参数：{coef, ignore, kind}
static var _in_derived := false
static var _pending := []          # 待结算的派生：[{kind, user, target}]
static var _logic_ref: WeakRef = null  # 本场战斗（开战记、战末清）；合并 T650 时改弱引用：没走 end_battle 的战斗对象也能释放（swap_view p3_2，参照 XTianqiBrand._holds）


static func _cur_logic():
	return _logic_ref.get_ref() if _logic_ref != null else null


# ---- 守卫 ----

static func _on(s = null) -> bool:
	if not ENABLED or not XTianqiFukong.ENABLED:
		return false
	var st = s if s != null else XState.current
	return XTianqi.active(st)


static func own(a) -> bool:
	return ENABLED and XTianqiFukong.ENABLED and a is XActor and int(a.actor_id) == ACTOR


static func knows(a, sid: int) -> bool:
	return own(a) and (a as XActor).skill_ids.has(sid)


static func owns_skill(id: int) -> bool:
	return OWN_ACTIVE.has(id) or HIDDEN_SKILLS.has(id)


static func owns_state(id: int) -> bool:
	return ENABLED and STATE_IDS.has(id)


static func _text(t: String) -> Dictionary:
	return {"type": "battle_text", "text": t}


# ---- 棘王形态（存档字段 flags.tianqi.miemiezi.king；T647 核 P3④） ----

static func is_king_saved(s = null) -> bool:
	var st = s if s != null else XState.current
	var d = XTianqiSave.peek(st, SAVE_SECTION) if st != null else null
	return d is Dictionary and bool(d.get(SAVE_KEY, false))


## 只写存档字段；条件和扣东西在 XTianqiMiemieziSoul.advance
static func set_king(is_king: bool, s = null) -> void:
	var st = s if s != null else XState.current
	if st == null or not XTianqiSave.live(st):
		return
	if is_king:
		XTianqiSave.section(st, SAVE_SECTION)[SAVE_KEY] = true
	else:
		var d = XTianqiSave.peek(st, SAVE_SECTION)
		if d is Dictionary:
			d.erase(SAVE_KEY)


## 棘王的等级门槛：进阶条件、实战形态、万龙头骨的图标和卡面都用这一个判断
const KING_LEVEL := 50


static func king_level_ok(a) -> bool:
	return int(a.level) >= KING_LEVEL


## 现在是不是棘王（已进阶且够级）；只看已建好的角色，不会顺手新建
static func is_king_now(s = null) -> bool:
	var st = s if s != null else XState.current
	if st == null or not is_king_saved(st):
		return false
	var a = st.actors.get(XTianqiFukong.ACTOR_MIEMIEZI)
	return a != null and king_level_ok(a)


static func form_of(a) -> String:
	if king_level_ok(a) and is_king_saved():
		return "miemiezi_king"
	return "miemiezi_base"


static func is_king(a) -> bool:
	return own(a) and knows(a, MM_KING_IMMORTAL)


# ---- 资源 ----

static func temp(a) -> Dictionary:
	if not _temp.has(a):
		_temp[a] = {"spikes": 0, "diamond": 0, "soft_until": -1, "hit_turn": -1, "counters_turn": -1, "counters_n": 0,
			"frenzy_turn": -1, "apex_used": false, "field_until": -1, "roar_until": -1}
	return _temp[a]


static func spikes(a) -> int:
	return int(temp(a).spikes) if own(a) else 0


static func diamond(a) -> int:
	return int(temp(a).diamond) if own(a) else 0


static func is_black(a) -> bool:
	return own(a) and not is_king(a) and spikes(a) >= SPIKE_MAX


static func is_soft(a) -> bool:
	return own(a) and a.state_ids.has(ST_SOFT)


static func lacer(b) -> int:
	return int(_lacer[b].n) if _lacer.has(b) else 0


static func field_lacer_total(logic) -> int:
	var n := 0
	for e in logic.enemies:
		if e.is_alive():
			n += lacer(e)
	return n


static func _refresh(a) -> void:
	a.param_mark_dirty()
	a.param_refresh()


static func set_spikes(logic, a, v: int) -> void:
	if not own(a):
		return
	var d := temp(a)
	d.spikes = clampi(v, 0, SPIKE_MAX)
	if int(d.spikes) >= SPIKE_MAX and a.state_ids.has(ST_SOFT):
		logic._state_remove(a, ST_SOFT)  # 重新长成黑刺时软化结束
		d.soft_until = -1
	_sync_spike_states(logic, a)


## 棘刺增长：软化中、学了绝境再生翻倍
static func gain_spikes(logic, a, n: int) -> void:
	if n <= 0 or not own(a) or is_king(a) or not knows(a, MM_REGEN_SPIKE):
		return
	if is_soft(a) and knows(a, MM_DESPERATE_REGEN):
		n *= 2
	set_spikes(logic, a, spikes(a) + n)


static func set_diamond(logic, a, v: int) -> void:
	if not own(a):
		return
	temp(a).diamond = clampi(v, 0, SPIKE_MAX)
	_sync_spike_states(logic, a)


static func _sync_spike_states(logic, a) -> void:
	if logic == null or not own(a):
		return
	var want := 0
	if a.is_alive():
		if is_king(a):
			want = ST_DIAMOND_0 + diamond(a)
		elif knows(a, MM_REGEN_SPIKE):
			var n := spikes(a)
			want = ST_BLACK if n >= SPIKE_MAX else (ST_WHITE_1 + n - 1 if n > 0 else 0)
	for sid in [11520, 11521, 11522, 11523, ST_BLACK, 11600, 11601, 11602, 11603, 11604, 11605]:
		if sid != want and a.state_ids.has(sid):
			logic._state_remove(a, sid)
	if want > 0 and not a.state_ids.has(want):
		logic._state_add(a, want)
	_refresh(a)


static func enter_soft(logic, a) -> void:
	if not own(a) or is_king(a) or not knows(a, MM_SOFTEN_COST):
		return
	temp(a).soft_until = int(logic.turn) + SOFT_TURNS
	if not a.state_ids.has(ST_SOFT):
		logic._state_add(a, ST_SOFT)
	_refresh(a)


static func add_lacer(logic, b, n: int) -> void:
	if n <= 0 or b == null or not b.is_alive() or b.is_actor():
		return
	var cur := lacer(b)
	_lacer[b] = {"n": mini(LACER_MAX, cur + n), "until": int(logic.turn) + LACER_TURNS}
	_sync_lacer_state(logic, b)


static func set_lacer(logic, b, n: int) -> void:
	if b == null:
		return
	if n <= 0:
		_lacer.erase(b)
	else:
		_lacer[b] = {"n": mini(LACER_MAX, n), "until": int(_lacer.get(b, {}).get("until", int(logic.turn) + LACER_TURNS))}
	_sync_lacer_state(logic, b)


static func _sync_lacer_state(logic, b) -> void:
	if logic == null or b == null:
		return
	var n := lacer(b) if b.is_alive() else 0
	var want := ST_LACER_1 + n - 1 if n > 0 else 0
	for sid in range(ST_LACER_1, ST_LACER_1 + LACER_MAX):
		if sid != want and b.state_ids.has(sid):
			logic._state_remove(b, sid)
	if want > 0 and not b.state_ids.has(want):
		logic._state_add(b, want)


# ---- 数据库：状态、隐藏技能 ----

static func state_rec(id: int, base_table: Array) -> Dictionary:
	var tmpl := XTianqiFukong.TEMPLATE_STATE
	if not owns_state(id) or base_table.size() <= tmpl or not (base_table[tmpl] is Dictionary):
		return {}
	var r: Dictionary = (base_table[tmpl] as Dictionary).duplicate(true)
	r.id = id
	r._tq_miemiezi = true
	r.removeAtBattleEnd = true
	r.restriction = 0
	r.traits = []
	r.autoRemovalTiming = 0
	r.minTurns = 0
	r.maxTurns = 0
	var buff_type := "祝福"
	var desc := ""
	if id >= ST_WHITE_1 and id < ST_WHITE_1 + 4:
		var n := id - ST_WHITE_1 + 1
		r.name = "白刺·" + CN_NUM[n]
		r.iconIndex = 615
		r.traits = [{"code": XBattler.TRAIT_XPARAM, "dataId": 2, "value": WHITE_CRI * n}]
		desc = "棘刺%d层：暴击率+%d%%、暴击伤害+%d%%；长满5层硬化为黑刺。" % [n, roundi(WHITE_CRI * n * 100), roundi(WHITE_CDMG * n * 100)]
	elif id == ST_BLACK:
		r.name = "黑刺"
		r.iconIndex = 881
		r.traits = [{"code": XBattler.TRAIT_XPARAM, "dataId": 2, "value": BLACK_CRI}]
		desc = "棘刺5层：暴击率+50%、暴击伤害+100%，无视25%物抗；单次承伤超最大生命 30% 时碎裂 1 层。"
	elif id == ST_SOFT:
		r.name = "软化"
		r.iconIndex = 622
		buff_type = "减益"
		r.traits = [{"code": XBattler.TRAIT_PARAM, "dataId": 3, "value": SOFT_DEF_RATE}, {"code": XBattler.TRAIT_PARAM, "dataId": 6, "value": SOFT_AGI_RATE}]
		desc = "物抗 −20%、行动速度 +30%；重新长成黑刺时结束（上限 2 回合）。"
	elif id == ST_ARMOR_BREAK:
		r.name = "破甲"
		r.iconIndex = 706
		buff_type = "减益"
		r.autoRemovalTiming = 2
		r.minTurns = 2
		r.maxTurns = 2
		r.traits = [{"code": XBattler.TRAIT_PARAM, "dataId": 3, "value": ARMOR_BREAK_RATE}]
		desc = "物抗 −20%，持续2回合。"
	elif id == ST_COWER:
		r.name = "畏缩"
		r.iconIndex = 706
		buff_type = "减益"
		r.autoRemovalTiming = 2
		r.minTurns = ROAR_TURNS
		r.maxTurns = ROAR_TURNS
		r.traits = [{"code": XBattler.TRAIT_PARAM, "dataId": 2, "value": COWER_RATE}]
		desc = "物攻 −15%，持续 2 回合。"
	elif id == ST_FIELD:
		r.name = "尖刺领域"
		r.iconIndex = 622
		desc = "2回合内，敌方每次行动前裂伤+1。"
	elif id == ST_ROAR_KING:
		r.name = "棘王咆哮"
		r.iconIndex = 72
		r.autoRemovalTiming = 2
		r.minTurns = ROAR_TURNS
		r.maxTurns = ROAR_TURNS
		desc = "免疫控制；造成伤害的20%回复生命，持续2回合。"
	elif id >= ST_DIAMOND_0 and id <= ST_DIAMOND_0 + 5:
		var n := id - ST_DIAMOND_0
		r.name = "金刚棘" + ("·" + CN_NUM[n] if n > 0 else "")
		r.iconIndex = 881
		if n > 0:
			r.traits = [{"code": XBattler.TRAIT_XPARAM, "dataId": 2, "value": DIAMOND_CRI * n}]
		if n > 0:
			desc = "金刚棘%d层：暴击率+%d%%、暴击伤害+%d%%；不论几层都无视25%%物抗，出手必附裂伤。" % [n, roundi(DIAMOND_CRI * n * 100), roundi(DIAMOND_CDMG * n * 100)]
		else:
			desc = "金刚棘0层：当前无暴击加成；仍无视25%物抗，出手必附裂伤。"
	elif id >= ST_LACER_1 and id < ST_LACER_1 + LACER_MAX:
		var n := id - ST_LACER_1 + 1
		r.name = "裂伤·" + CN_NUM[n]
		r.iconIndex = 706  # 独立编号与图标，不和宿傩「裂伤」（状态 2637、它自己的图标）共用（5.3 挂点 8）；图标暂借，美术另单
		buff_type = "流血"
		desc = "裂伤（咩咩子，%d/5层）：持续3回合；行动前每层受咩咩子物攻 ×80%%物理伤害，可暴击。" % n
	r.note = "<BuffType:%s>\n<StateNote>%s</StateNote>" % [buff_type, desc]
	r.meta = XTianqiSkills.parse_meta(r.note)
	r.erase("yep")
	return r


## 隐藏技能规格（并进 XTianqiFukong._skill_specs，格式同那边）
static func skill_specs() -> Dictionary:
	if not ENABLED:
		return {}
	return {
		SK_THORN: ["飞刺", true, 1, 1, 1, 0, 0, 64, 1, ["目标：敌方单体", "伤害：物理，按触发技能倍率"]],
		SK_BLEED: ["裂伤", true, 1, 0, 1, 0, 0, 706, 0, ["目标：敌方单体", "伤害：物理，每层裂伤咩咩子物攻 ×80%"]],
		SK_DETONATE: ["裂伤·引爆", true, 1, 0, 1, 0, 0, 706, 120, ["目标：敌方单体", "伤害：物理，引爆每层咩咩子物攻 ×80%"]],
	}


## XTianqiFukong.skill_rec 落缓存前：段数、隐藏标记
static func patch_skill(id: int, r: Dictionary) -> void:
	if not ENABLED:
		return
	match id:
		MM_BRUTAL_CHARGE, MM_KING_CHARGE:
			r.repeats = CHARGE_HITS
			r.erase("yepSeq")
		MM_RUINER_DIVE, MM_KING_DIVE:
			r.repeats = DIVE_HITS
			r.erase("yepSeq")
			if dive_mult() < 1.0:  # T838：卡面倍率跟着 ×0.7（80%→56%、40%→28%、×0.8→×0.56）
				var subs := [["每段物攻 ×80%", "每段物攻 ×56%"], ["每段40%", "每段28%"], ["物攻 ×0.8", "物攻 ×0.56"]]
				for k in ["note", "description"]:
					var t := str(r.get(k, ""))
					for p in subs:
						t = t.replace(str(p[0]), str(p[1]))
					r[k] = t
				r.meta = XTianqiSkills.parse_meta(r.note)
		MM_KING_SLASH:
			r.repeats = SLASH_HITS
			r.erase("yepSeq")
		MM_KING_NEEDLES:
			r.repeats = NEEDLES_HITS
			r.erase("yepSeq")
	if HIDDEN_SKILLS.has(id):
		r._tq_miemiezi_hidden = true
		if not str(r.note).contains("<Hide in Battle>"):
			r.note = "<Hide in Battle>\n" + str(r.note)
			r.meta = XTianqiSkills.parse_meta(r.note)


# ---- 公式 ----

static func sub_coef_of(id: int) -> float:
	return SUB_COEF_DIVE * dive_mult() if ENABLED and (id == MM_RUINER_DIVE or id == MM_KING_DIVE) else 0.0


static func main_coef_of(id: int) -> float:
	return COEF_DIVE * dive_mult() if ENABLED and (id == MM_RUINER_DIVE or id == MM_KING_DIVE) else 0.0


static func formula(a, b, item: Dictionary) -> float:
	var id := int(item.get("id", 0))
	var scale := XTianqiSkills.level_scale(a)
	var atk := float(a.atk) if a != null else 0.0
	var coef := 0.0
	match id:
		MM_FLYING_SPIKE, MM_KING_SPIKE:
			coef = COEF_CHASE if (_in_derived and str(_derived.get("kind", "")) == "chase") else COEF_SPIKE
		MM_BRUTAL_CHARGE, MM_KING_CHARGE:
			coef = COEF_CHARGE
		MM_RUINER_DIVE, MM_KING_DIVE:
			coef = (SUB_COEF_DIVE if XTianqiSkills.is_sub_target(a, b, item) else COEF_DIVE) * dive_mult()
		MM_KING_SLASH:
			coef = COEF_SLASH
		MM_KING_NEEDLES:
			coef = COEF_NEEDLES
		SK_THORN, SK_BLEED, SK_DETONATE:
			coef = float(_derived.get("coef", 0.0))
	return maxf(0.0, atk * coef * scale)


# ---- 可用条件 ----

static func meets(a, skill: Dictionary) -> bool:
	if not _on() or not own(a):
		return true
	match int(skill.get("id", 0)):
		MM_RUINER_DIVE:
			return is_black(a)
		MM_KING_SLASH:
			return diamond(a) >= SLASH_STRIP
		MM_KING_NEEDLES:
			return diamond(a) >= NEEDLES_STRIP
	return true


# ---- 属性倍率：生态霸主（生命每损失 10%，攻击、速度 +3%，最多 +30%） ----

static func param_rate(a, i: int) -> float:
	if not (i == 2 or i == 6) or not _on() or not own(a) or not knows(a, MM_KING_APEX) or not _temp.has(a):
		return 1.0
	var mhp := maxf(1.0, float(a.mhp))
	var lost := clampf(1.0 - float(a.hp) / mhp, 0.0, 1.0)
	return 1.0 + minf(APEX_CAP, APEX_STEP * floorf(lost * 10.0 + 1e-6))


# ---- 伤害钩子（XTianqiFukong.damage_ops 转发） ----

static func damage_ops(item: Dictionary, a, b) -> Array:
	if not _on() or a == null or b == null or not own(a):
		return []
	var dtype := int(item.get("damage", {}).get("type", 0))
	if not (dtype in [1, 5]):
		return []
	var id := int(item.get("id", 0))
	var ops := []
	# 暴击伤害：白刺／黑刺／金刚棘、冲撞 +30%、嗜血狂战
	var cdmg := 0.0
	if is_king(a):
		cdmg += DIAMOND_CDMG * float(diamond(a))
	elif knows(a, MM_REGEN_SPIKE):
		var n := spikes(a)
		cdmg += BLACK_CDMG if n >= SPIKE_MAX else WHITE_CDMG * float(n)
	if id == MM_KING_CHARGE or (id == MM_BRUTAL_CHARGE and bool(_cast.get("black", false))):
		cdmg += CHARGE_CDMG
	var cur_logic = _cur_logic()
	if knows(a, MM_KING_BERSERK) and cur_logic != null:
		cdmg += BERSERK_CDMG * float(mini(BERSERK_CAP, field_lacer_total(cur_logic)))
	if cdmg > 0.0:
		ops.append({"op": "add", "field": "criticalAdd", "value": cdmg})
	# 无视防御（合计封顶 50%）
	var ign := 0.0
	if is_king(a) or is_black(a):
		ign += SPIKE_IGNORE_DEF
	if (knows(a, MM_DRAGON_PRESSURE)) and (float(b.shield) > 0.0 or XGuyu.shield_of(b) > 0.0 or _has_buff(b)):
		ign += PRESSURE_IGNORE_DEF
	if id == SK_THORN:
		ign += float(_derived.get("ignore", 0.0))
	ign = minf(IGNORE_DEF_CAP, ign)
	if ign > 0.0:
		ops.append({"op": "mul", "field": "physicalDefenseRate", "value": 1.0 - ign})
	# 噬龙狂热：生命低于 50% 的敌人
	if (knows(a, MM_DRAGON_FRENZY) or knows(a, MM_KING_FRENZY)) and float(b.hp) < float(b.mhp) * 0.5:
		ops.append({"op": "mul", "field": "finalMultiplier", "value": 1.0 + FRENZY_RATE})
	# 棘钉连射：每层裂伤本招伤害 +6%，封顶 +30%（单独乘的一份，4.3 冲突表第 4 条：走模块增伤口径，待重排定）
	if id == MM_KING_NEEDLES:
		var bonus := minf(NEEDLES_CAP, NEEDLES_PER_LAYER * float(lacer(b)))
		if bonus > 0.0:
			ops.append({"op": "mul", "field": "finalMultiplier", "value": 1.0 + bonus})
	return ops


## 噬龙威压：敌人身上有能力值增益（buffs），或带正面状态（同 xinmo_traits.steal_safe_state 的认法：BossStatus 归 Buff 且有图标）
static func _has_buff(b) -> bool:
	for v in b.buffs:
		if int(v) > 0:
			return true
	for sid in b.state_ids:
		var st := XDB.rec("States", int(sid))
		if not st.is_empty() and XBossStatus.kind_of(st) == "Buff" and int(st.get("iconIndex", 0)) > 0:
			return true
	return false


# ---- 战斗生命周期 ----

static func start_battle(logic) -> void:
	_temp.clear()
	_lacer.clear()
	_cast = {}
	_derived = {}
	_in_derived = false
	_pending.clear()
	_logic_ref = null
	if logic == null or not _on(logic.state):
		return
	_logic_ref = weakref(logic)
	for a in logic.actors:
		if own(a):
			give_start(logic, a)


## 开战层数：不灭金刚棘 5 层，或噬龙威压 2 层＋万龙头骨 2 层。每人每场一次由 XTianqiFukong._opened 管（开战上场的、助力位第一次换上场的）
static func give_start(logic, a) -> void:
	var d := temp(a)
	if is_king(a):
		d.diamond = SPIKE_MAX  # 不灭金刚棘：开战满 5 层
	elif knows(a, MM_DRAGON_PRESSURE):
		d.spikes = PRESSURE_START  # 噬龙威压：开战自带 2 层
	d.spikes = mini(SPIKE_MAX, int(d.spikes) + XTianqiFukongRelic.start_spikes(a))  # T918 万龙头骨
	_sync_spike_states(logic, a)


## 开战移除 removeAtBattleEnd 状态之后（battle_logic.setup）：补挂棘刺／金刚棘状态栏
static func start_states(logic) -> void:
	if logic == null or not _on(logic.state):
		return
	for a in logic.actors:
		if own(a) and _temp.has(a):
			_sync_spike_states(logic, a)


static func end_battle(logic) -> void:
	if logic != null:
		for a in logic.actors:
			if own(a):
				_clear_unit(logic, a)
	_temp.clear()
	_lacer.clear()
	_cast = {}
	_derived = {}
	_in_derived = false
	_pending.clear()
	_logic_ref = null


static func _clear_unit(logic, a) -> void:
	_temp.erase(a)
	for sid in STATE_IDS:
		if a.state_ids.has(sid):
			logic._state_remove(a, sid)
	_refresh(a)


static func on_death(b) -> void:
	if _lacer.has(b):
		_lacer.erase(b)
	if own(b) and _temp.has(b):
		var d: Dictionary = _temp[b]
		d.spikes = 0
		b.param_mark_dirty()


## 每回合开始（XTianqiFukong.start_turn 转发）：金刚棘 +1、软化／领域／裂伤到期
static func start_turn(logic) -> void:
	if logic == null or not _on(logic.state):
		return
	var t := int(logic.turn)
	for a in logic.actors:
		if not own(a) or not _temp.has(a) or not a.is_alive():
			continue
		var d := temp(a)
		if is_king(a) and knows(a, MM_KING_COUNTER) and diamond(a) < SPIKE_MAX:
			set_diamond(logic, a, diamond(a) + 1)  # 剥落反击·再生：每个大回合开始 +1，被控也长
		if int(d.soft_until) >= 0 and t >= int(d.soft_until):
			d.soft_until = -1
			if a.state_ids.has(ST_SOFT):
				logic._state_remove(a, ST_SOFT)
				_refresh(a)
		if int(d.field_until) >= 0 and t >= int(d.field_until):
			d.field_until = -1
			if a.state_ids.has(ST_FIELD):
				logic._state_remove(a, ST_FIELD)
	for b in _lacer.keys():
		if b == null or not b.is_alive() or t >= int(_lacer[b].until):
			_lacer.erase(b)
			if b != null:
				_sync_lacer_state(logic, b)


static func _field_owner(logic):
	for a in logic.actors:
		if own(a) and a.is_alive() and _temp.has(a) and a.state_ids.has(ST_FIELD):
			return a
	return null


static func _owner(logic):
	for a in logic.actors:
		if own(a) and a.is_alive() and _temp.has(a):
			return a
	return null


# ---- 5.3 挂点 7：敌方行动前（先尖刺领域 +1，再按当时层数流血） ----

static func before_action(logic, u) -> Array:
	var logs := []
	if logic == null or u == null or not _on(logic.state) or u.is_actor() or not u.is_alive() or _in_derived:
		return logs
	var fo = _field_owner(logic)
	if fo != null:
		add_lacer(logic, u, 1)
	var n := lacer(u)
	if n <= 0:
		return logs
	var mm = _owner(logic)
	if mm == null:
		return logs
	logs.append_array(_derived_hit(logic, mm, u, LACER_COEF * float(n), "bleed"))
	logs.append_array(flush(logic))
	return logs


# ---- 派生结算（不占再动名额；5.3 挂点 10） ----

static func _derived_hit(logic, mm, target, coef: float, kind: String, ignore := 0.0) -> Array:
	if target == null or not target.is_alive() or mm == null or not mm.is_alive():
		return []
	var sid := SK_BLEED if kind == "bleed" else (SK_DETONATE if kind == "detonate" else SK_THORN)
	var sk := XDB.rec("Skills", sid)
	if sk.is_empty():
		return []
	var prev_d := _derived
	var prev_in := _in_derived
	_derived = {"coef": coef, "ignore": ignore, "kind": kind}
	_in_derived = true
	var logs: Array = logic.execute(mm, sk, target, true)
	_in_derived = prev_in
	_derived = prev_d
	return logs


static func _thorn_targets(logic, exclude: Array, count: int) -> Array:
	var pool: Array = logic.alive(logic.enemies).filter(func(e): return not exclude.has(e))
	var out := []
	while out.size() < count and not pool.is_empty():
		var i := mini(pool.size() - 1, int(floorf(logic._float("miemiezi.thorn") * float(pool.size()))))
		out.append(pool[i])
		pool.remove_at(i)
	return out


# ---- 动作结算 ----

## execute 选完目标后（XTianqiFukong.begin 转发）：开施放帧，记黑刺、敌方护盾
static func begin(logic, u, skill: Dictionary) -> Array:
	if logic == null or not _on(logic.state) or not own(u) or _in_derived or XBattleLogic.is_item(skill):
		return []
	var id := int(skill.get("id", 0))
	if not OWN_ACTIVE.has(id):
		return []
	var shields := {}
	for e in logic.enemies:
		shields[e] = float(e.shield) + XGuyu.shield_of(e)
	_cast = {"user": u, "id": id, "hits": [], "black": is_black(u), "shields": shields, "kills": [], "broke": false}
	if id == MM_THORN_ROAR:
		set_diamond(logic, u, SPIKE_MAX)  # 棘王咆哮：金刚棘补满（解控在 K1 begin）
	return []


static func after_apply(logic, u, skill: Dictionary, t, r: Dictionary) -> void:
	if logic == null or not _on(logic.state) or XBattleLogic.is_item(skill) or skill.is_empty() or t == null:
		return
	var hit := not bool(r.get("missed", false)) and not bool(r.get("evaded", false))
	var id := int(skill.get("id", 0))
	# 咩咩子主招的第一个目标（未命中也记，溅射池要排除它）
	if own(u) and not t.is_actor() and not _in_derived and not _cast.is_empty() and is_same(_cast.get("user"), u) and not _cast.has("main"):
		_cast.main = t
	# 咩咩子打敌人
	if own(u) and not t.is_actor() and hit:
		var kind := str(_derived.get("kind", "")) if _in_derived else "cast"
		if kind != "bleed" and kind != "detonate" and not _cast.is_empty() and is_same(_cast.get("user"), u):
			if not (_cast.hits as Array).has(t):
				_cast.hits.append(t)
		var dmg := float(r.get("hp", 0.0))
		if dmg > 0.0:
			var rate := 0.0
			if u.state_ids.has(ST_ROAR_KING):
				rate += ROAR_DRAIN
			if knows(u, MM_KING_BERSERK):
				rate += BERSERK_DRAIN * float(mini(BERSERK_CAP, field_lacer_total(logic)))
			if rate > 0.0 and u.is_alive():
				var heal := XTianqiCombat.heal_amount(u, dmg * rate * XTianqiNoX6.actor_dmg_heal_mult(u, t), "drain", logic.state)  # T996：去天启注视折回原回复量
				if heal > 0.0:
					logic.gain_hp(u, heal)
		if t.is_dead() or bool(r.get("died", false)) or float(t.hp) <= 0.0:
			_note_kill(u)
		elif not _cast.is_empty():
			var before := float(_cast.shields.get(t, 0.0))
			if before > 0.0 and float(t.shield) + XGuyu.shield_of(t) <= 0.0:
				_note_kill(u)  # 打破护盾同击败
	# 敌人打咩咩子：受击长刺（每回合 1 次）、剥落反击
	if own(t) and not u.is_actor() and hit and t.is_alive() and int(skill.get("damage", {}).get("type", 0)) in [1, 5]:
		var d := temp(t)
		var turn := int(logic.turn)
		if not is_king(t):
			if int(d.hit_turn) != turn:
				d.hit_turn = turn
				gain_spikes(logic, t, 1)
		elif knows(t, MM_KING_COUNTER):
			if int(d.counters_turn) != turn:
				d.counters_turn = turn
				d.counters_n = 0
			if int(d.counters_n) < COUNTER_PER_TURN and XTianqiHorsemen.counter_mult(logic, t) > 0.0:
				d.counters_n = int(d.counters_n) + 1
				_pending.append({"kind": "counter", "user": t, "target": u})
		t.param_mark_dirty()


static func _note_kill(u) -> void:
	if not own(u):
		return
	var d := temp(u)
	var logic = _cur_logic()
	if logic == null:
		return
	if int(d.frenzy_turn) == int(logic.turn):
		return
	if not (knows(u, MM_DRAGON_FRENZY) or knows(u, MM_KING_FRENZY)):
		return
	d.frenzy_turn = int(logic.turn)
	_pending.append({"kind": "frenzy", "user": u, "target": null})


## 承伤（execute_hp_damage 转发）：黑刺碎层、生态霸主免死
static func hp_damage(logic, u, t, value: float) -> float:
	if logic == null or not _on(logic.state) or value <= 0.0 or not own(t) or not t.is_alive():
		return value
	var d := temp(t)
	if is_black(t) and value > float(t.mhp) * CRACK_RATE and (u == null or not u.is_actor()):
		set_spikes(logic, t, SPIKE_MAX - 1)
		d.hit_turn = int(logic.turn)  # 碎层这一下占掉本回合的受击长刺（多段招后几段、致死保命后都不会再长回黑刺把软化顶掉）
		enter_soft(logic, t)
	if knows(t, MM_KING_APEX) and not bool(d.apex_used):
		if XTianqiQiyinEffects.doom_kill or XTianqiDeathAlien.breaks_saves(logic):
			return value
		var total := float(t.hp) + float(t.shield) + XGuyu.shield_of(t)
		if value >= total:
			d.apex_used = true
			if u != null and not is_same(u, t) and u.is_alive() and not u.is_actor() and XTianqiHorsemen.counter_mult(logic, t) > 0.0:
				_pending.append({"kind": "apex", "user": t, "target": u})
			else:
				_pending.append({"kind": "apex", "user": t, "target": null})
			return maxf(0.0, total - 1.0)
	return value


## 主动施放收尾（XTianqiFukong.finish 转发，act 里每次行动都调；u 是这次的行动者）
static func finish(logic, u, skill) -> Array:
	var logs := []
	if logic == null or not _on(logic.state):
		return logs
	var is_skill: bool = skill is Dictionary and not skill.is_empty() and not XBattleLogic.is_item(skill)
	var id := int(skill.get("id", 0)) if is_skill else 0
	if own(u) and u.is_alive() and OWN_ACTIVE.has(id) and not _cast.is_empty() and is_same(_cast.get("user"), u):
		logs.append_array(_finish_cast(logic, u, id))
	_cast = {}
	logs.append_array(flush(logic))  # 敌人行动里攒下的剥落反击、生态霸主反击在这次行动收尾结算
	return logs


static func _finish_cast(logic, u, id: int) -> Array:
	var logs := []
	var cast_hits: Array = (_cast.hits as Array).duplicate()  # 主招本身打到的（溅射、飞射之前）
	var main = _cast.get("main")  # 主招第一个目标（命中与否都记；闪避时溅射也不落到它身上）
	var main_hit: bool = main != null and cast_hits.has(main)
	var hits: Array = cast_hits
	var king := is_king(u)
	match id:
		MM_FLYING_SPIKE, MM_KING_SPIKE:
			for e in _thorn_targets(logic, [main] if main != null else [], SPLASH_COUNT):
				logs.append_array(_derived_hit(logic, u, e, COEF_SPLASH, "splash"))
			if id == MM_KING_SPIKE:
				temp(u).field_until = int(logic.turn) + FIELD_TURNS
				if not u.state_ids.has(ST_FIELD):
					logic._state_add(u, ST_FIELD)
		MM_BRUTAL_CHARGE, MM_KING_CHARGE:
			if main_hit and main.is_alive():
				if XTianqiCombat.foe_lands(logic, u, main, ST_ARMOR_BREAK):
					logic._state_add(main, ST_ARMOR_BREAK)
				if (id == MM_KING_CHARGE or bool(_cast.get("black", false))) and XTianqiCombat.foe_lands(logic, u, main, STUN_STATE):
					logic._state_add(main, STUN_STATE)
		MM_RUINER_DIVE, MM_KING_DIVE:
			for _i in BLACK_THORN_COUNT:
				var tt := _thorn_targets(logic, [], 1)
				if tt.is_empty():
					break
				logs.append_array(_derived_hit(logic, u, tt[0], COEF_BLACK_THORN * dive_mult(), "black"))
		MM_KING_SLASH:
			var others: Array = logic.alive(logic.enemies).filter(func(e): return not is_same(e, main))
			for e in ([main] if main != null and main.is_alive() else []) + others:
				logs.append_array(_derived_hit(logic, u, e, COEF_STRIP_THORN, "strip", STRIP_IGNORE_DEF))
	# 必附裂伤：每次出手每个打到的目标 1 层（多段不按段叠；连斩主目标叠满、其余 +2）
	hits = _cast.hits
	if king:
		for e in hits:
			if not e.is_alive():
				continue
			if id == MM_KING_SLASH:
				if is_same(e, main):
					set_lacer(logic, e, LACER_MAX)
					_lacer[e].until = int(logic.turn) + LACER_TURNS
				else:
					add_lacer(logic, e, SLASH_OTHERS)
			else:
				add_lacer(logic, e, 1)
	# 引爆：冲撞爆目标 2 层，奥义爆全场
	if id == MM_KING_CHARGE and main_hit and main.is_alive():
		logs.append_array(_detonate(logic, u, main, 2))
	elif id == MM_KING_DIVE:
		var total := 0
		for e in logic.alive(logic.enemies):
			var n := lacer(e)
			total += n
			logs.append_array(_detonate(logic, u, e, n, dive_mult()))
		if total > 0 and u.is_alive():
			var heal := XTianqiCombat.heal_amount(u, XTianqiAbyssWeapons.heal_value(logic, u, float(u.mhp) * minf(DIVE_HEAL_CAP, DIVE_HEAL_PER * float(total))), "self_cast", logic.state)  # T932 默风再动那次减半；T963：吃受疗
			if heal > 0.0:
				logic.gain_hp(u, heal)
	# 资源
	if not king:
		match id:
			MM_FLYING_SPIKE:
				if main_hit:
					gain_spikes(logic, u, 2)  # 主目标命中 +1，再「额外 +1」（只打中溅射不算）
			MM_BRUTAL_CHARGE:
				if main_hit:
					gain_spikes(logic, u, 1)
			MM_DRAGON_ROAR:
				set_spikes(logic, u, SPIKE_MAX)
			MM_RUINER_DIVE:
				set_spikes(logic, u, 0)
				enter_soft(logic, u)
	else:
		match id:
			MM_THORN_ROAR:
				set_diamond(logic, u, SPIKE_MAX)
				logic._state_add(u, ST_ROAR_KING)
				for e in logic.alive(logic.enemies):
					if XTianqiCombat.foe_lands(logic, u, e, ST_COWER):
						logic._state_add(e, ST_COWER)
			MM_KING_SLASH:
				set_diamond(logic, u, diamond(u) - SLASH_STRIP)  # 先算完伤害暴击再扣；放出去就扣
				logs.append_array(XTianqiFukongRelic.after_strip(logic, u))  # T918 万龙头骨
			MM_KING_NEEDLES:
				set_diamond(logic, u, diamond(u) - NEEDLES_STRIP)
				logs.append_array(XTianqiFukongRelic.after_strip(logic, u))  # T918 万龙头骨
				if main_hit and main.is_alive() and float(main.hp) <= float(main.mhp) * 0.5:
					XTianqiFukong.queue_extra(logic, u, "miemiezi.needles")
	logs.append_array(flush(logic))
	return logs


static func _detonate(logic, u, e, n: int, mult := 1.0) -> Array:
	n = mini(n, lacer(e))
	if n <= 0 or not e.is_alive():
		return []
	var logs := _derived_hit(logic, u, e, LACER_COEF * float(n) * mult, "detonate")  # 设定 1.4／4.2：先结算再移除（这一下的嗜血狂战按引爆前层数算）
	if _lacer.has(e):
		set_lacer(logic, e, lacer(e) - n)
	return logs


## 结算待办的派生：剥落反击、噬龙狂热追击、生态霸主反击（每条一次出手，各自必附 1 层裂伤；追击、反击不长刺）
static func flush(logic) -> Array:
	var logs := []
	if logic == null or not _on(logic.state) or _in_derived or _pending.is_empty():
		return logs
	var guard := 0
	while not _pending.is_empty() and guard < 8 and not logic.is_over():
		guard += 1
		var p: Dictionary = _pending.pop_front()
		var mm = p.user
		if mm == null or not mm.is_alive():
			continue
		match str(p.kind):
			"counter":
				var tgt = p.target
				if tgt == null or not tgt.is_alive():
					continue
				logs.append(_text("%s竖起尖刺反击！" % mm.display_name()))
				var hits_before := _begin_side(logic, mm)
				var last := XTianqiTierDvup.swap_last(logic, mm, 0)  # T939：剥落反击不跟上一次出的招
				logs.append_array(_derived_hit(logic, mm, tgt, COEF_COUNTER, "counter"))
				XTianqiTierDvup.swap_last(logic, mm, last)
				_end_side(logic, mm, hits_before)
			"frenzy":
				mm.tp = minf(mm.max_tp(), mm.tp + FRENZY_TP)
				var sid := MM_KING_SPIKE if is_king(mm) else MM_FLYING_SPIKE
				if is_king(mm) and mm.cooldown_left(MM_KING_SLASH) > 0:
					mm.cooldowns[MM_KING_SLASH] = maxf(0.0, float(mm.cooldowns.get(MM_KING_SLASH, 0.0)) - 1.0)
					if float(mm.cooldowns[MM_KING_SLASH]) <= 0.0:
						mm.cooldowns.erase(MM_KING_SLASH)
				var foes: Array = logic.alive(logic.enemies)
				if foes.is_empty():
					continue
				logs.append(_text("%s陷入噬龙狂热，顺势追击！" % mm.display_name()))
				logs.append_array(_chase(logic, mm, sid, foes[0]))
			"apex":
				XTianqiFukong._cleanse_negative_states(logic, mm)
				logs.append(_text("%s触发生态霸主，保留1点生命！" % mm.display_name()))
				var tgt2 = p.target
				if tgt2 != null and tgt2.is_alive():
					logs.append_array(_chase(logic, mm, MM_KING_SPIKE, tgt2))
	return logs


## 追击／霸主反击：按追击档系数（主目标攻击×1、溅射另 2 敌各攻击力 10%，主 2.5＋2×0.25＝3.0 ≤ 3）打一次飞刺重砸，不长刺、不进冷却
static func _chase(logic, mm, sid: int, target) -> Array:
	var logs := []
	var sk := XDB.rec("Skills", sid)
	if sk.is_empty():
		return logs
	var hits_before := _begin_side(logic, mm)
	var prev_in := _in_derived
	_in_derived = true
	_derived = {"coef": COEF_CHASE, "kind": "chase"}
	logs.append_array(logic.execute(mm, sk, target, true))
	_derived = {}
	_in_derived = prev_in
	var last := XTianqiTierDvup.swap_last(logic, mm, sid)  # T939：追击的溅射按追击那一下（普攻）
	for e in _thorn_targets(logic, [target] if target != null else [], SPLASH_COUNT):
		logs.append_array(_derived_hit(logic, mm, e, COEF_CHASE_SPLASH, "chase_splash"))
	XTianqiTierDvup.swap_last(logic, mm, last)
	if sid == MM_KING_SPIKE:
		temp(mm).field_until = int(logic.turn) + FIELD_TURNS
		if not mm.state_ids.has(ST_FIELD):
			logic._state_add(mm, ST_FIELD)
	_end_side(logic, mm, hits_before)
	return logs


## 派生出手前后：借 _cast 记这次打到的目标，收尾挂必附裂伤
static func _begin_side(logic, mm) -> Dictionary:
	var prev := _cast
	var shields := {}
	for e in logic.enemies:
		shields[e] = float(e.shield) + XGuyu.shield_of(e)
	_cast = {"user": mm, "id": 0, "hits": [], "black": is_black(mm), "shields": shields, "kills": []}
	return prev


static func _end_side(logic, mm, prev: Dictionary) -> void:
	if is_king(mm):
		for e in _cast.hits:
			if e.is_alive():
				add_lacer(logic, e, 1)
	_cast = prev


# ---- 控制免疫（棘王咆哮 2 回合）与混乱不改咆哮目标（T647 核 P3③） ----

static func blocks_state(b, id: int) -> bool:
	if not own(b) or not b.state_ids.has(ST_ROAR_KING) or not _on():
		return false
	if XTianqiElementEffects.STOP_STATES.has(id):
		return true
	var st := XDB.rec("States", id)
	return not st.is_empty() and int(st.get("restriction", 0)) >= 1


## battle_logic.targets_for：自动咆哮（目标自己）不让 XConfusion 改目标
static func keeps_own_target(a, skill: Dictionary) -> bool:
	if not own(a) or not _on():
		return false
	var id := int(skill.get("id", 0))
	return id == MM_DRAGON_ROAR or id == MM_THORN_ROAR


## T998：只读估算咩咩子主动招收尾派生伤害（溅射／裂伤引爆／飞射黑刺／连斩剥落飞刺），供 XSmartAI 对齐实伤；绝不写战斗状态。
## eval_hit(sub_rec, target, raw) -> float 返回单段期望伤害（在 _derived 临时只读上下文内预览）。
static func ai_derived(logic, a, rec: Dictionary, main, foes: Array, eval_hit: Callable) -> Dictionary:
	var out := {}
	if foes.is_empty() or not own(a) or not _on(logic.state if logic != null else null) or XBattleLogic.is_item(rec):
		return out
	var id := int(rec.get("id", 0))
	var king := is_king(a)
	var sk_thorn := XDB.rec("Skills", SK_THORN)
	var sk_det := XDB.rec("Skills", SK_DETONATE)
	var hit_one := func(sub_rec: Dictionary, o, coef: float, ignore: float) -> float:
		var prev_d := _derived
		var prev_in := _in_derived
		_derived = {"coef": coef, "ignore": ignore, "kind": "ai_preview"}
		_in_derived = true
		var raw := formula(a, o, sub_rec)
		var v := float(eval_hit.call(sub_rec, o, raw))
		_derived = prev_d
		_in_derived = prev_in
		return v
	match id:
		MM_FLYING_SPIKE, MM_KING_SPIKE:
			if sk_thorn.is_empty():
				return out
			var others := foes.filter(func(e): return not is_same(e, main))
			if others.is_empty():
				return out
			var share := minf(1.0, float(SPLASH_COUNT) / float(others.size()))
			for o in others:
				out[o] = float(out.get(o, 0.0)) + float(hit_one.call(sk_thorn, o, COEF_SPLASH, 0.0)) * share
		MM_KING_CHARGE:
			if king and main != null and not sk_det.is_empty():
				var n := mini(2, lacer(main) + 1)
				out[main] = float(out.get(main, 0.0)) + float(hit_one.call(sk_det, main, LACER_COEF * float(n), 0.0))
		MM_RUINER_DIVE, MM_KING_DIVE:
			var dm := dive_mult()
			if not sk_thorn.is_empty():
				var each := float(BLACK_THORN_COUNT) / float(foes.size())
				for o in foes:
					out[o] = float(out.get(o, 0.0)) + float(hit_one.call(sk_thorn, o, COEF_BLACK_THORN * dm, 0.0)) * each
			if id == MM_KING_DIVE and king and not sk_det.is_empty():
				for o in foes:
					var n := mini(LACER_MAX, lacer(o) + 1)
					out[o] = float(out.get(o, 0.0)) + float(hit_one.call(sk_det, o, LACER_COEF * float(n) * dm, 0.0))
		MM_KING_SLASH:
			if king and not sk_thorn.is_empty():
				for o in foes:
					out[o] = float(out.get(o, 0.0)) + float(hit_one.call(sk_thorn, o, COEF_STRIP_THORN, STRIP_IGNORE_DEF))
	return out
