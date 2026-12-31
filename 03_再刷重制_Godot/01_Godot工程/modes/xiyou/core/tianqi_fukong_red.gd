class_name XTianqiFukongRed
extends RefCounted
## 【cc·未经交叉核查】T648 芙空 K2 红光路（35 级觉醒，副火焰）战斗逻辑。设定：xiyou-design-docs 重制设定/天启篇_新角色_芙空与咩咩子_设定_v2.3.md 3.2。
## 只管天启篇：全部入口都经 XTianqiFukong（ENABLED 与 XTianqi.active 守卫）转发进来，西游档走不到；角色本身仍按 XTianqiPlaceholders 隐藏。
## 觉醒入口未接（Kyo 12-01：进阶条件还没设计）：不做 35 级自动觉醒，路线只经 XTianqiFukong.set_fukong_route 设（存档字段 flags.tianqi.fukong.route）。
##
## 5 主动：双翼滑翔斩（替代普攻）／高空俯冲爆破／龙气过载吸气／龙闪／奥义·赤红彗星。
## 6 被动：红光活性／制空权支配／天灾级余震／危机暴走／超音速引擎／不灭红光。
## 结算规矩（3.2「结算规矩」）：
## - 余震看出招那一刻在不在红光活性；先算伤害和余震，最后才扣龙气。
## - 过载增伤只被下一招自己主动放的伤害招吃掉，最多留 2 回合；危机暴走自动放的龙闪、余震、波及、焦土都不吃也不耗。
## - 致命一击先走不灭红光（留 1 点）再判危机暴走（本次结算完，行动收尾时判）；35～54 级没有不灭红光，致命直接倒下，危机暴走不救命。
## - 不灭红光送的那发奥义：不要龙气、无视冷却（触发当下清掉奥义冷却），放完照常进 5 回合冷却。
## - 无视防御：俯冲主目标 30%、龙闪 25%、超音速引擎按速度差最多 25%，合计封顶 50%（1.4）。
## - 余震、波及、焦土掉血、危机暴走的龙闪都是派生出手：走 XTianqiLedger.take_module_derived，不占再动名额（5.3 #10）。红光路没有再动。

# ---- 号段（协调 12-01 分配：红光路状态 11506～11515、隐藏技能 11551～11559；咩咩子 11520～11529／11600～11629 状态、11560～11569 技能） ----

const ST_AIRBORNE := 11506      # 滞空（闪避+25%；爆伤、不被反击、受全体招−30% 在伤害钩子里）
const ST_RED_ACTIVE := 11507    # 红光活性（行动速度 +20%、物攻 +15%、暴击率+15%、免疫属性异常；爆伤+30% 在伤害钩子里）
const ST_SCORCH := 11508        # 龙气焦土（敌人身上，2 回合：行动前受火焰伤害）
const ST_OVERLOAD := 11509      # 龙气过载（自己，2 回合：下一招伤害招伤害+60%）
const ST_FREE_ULT := 11510      # 彗星待发（不灭红光：下一次奥义·赤红彗星不要龙气、无视冷却）
const STATE_IDS := [ST_AIRBORNE, ST_RED_ACTIVE, ST_SCORCH, ST_OVERLOAD, ST_FREE_ULT]

const SK_AFTERSHOCK := 11551    # 天灾级余震·龙气余震（隐藏）
const SK_DIVE_SPLASH := 11552   # 高空俯冲爆破·波及（隐藏）
const SK_SCORCH_TICK := 11553   # 龙气焦土·灼烧（隐藏）
const HIDDEN_SKILLS := [SK_AFTERSHOCK, SK_DIVE_SPLASH, SK_SCORCH_TICK]

const GLIDE := XTianqiFukong.FK_RED_GLIDE
const DIVE := XTianqiFukong.FK_RED_DIVE
const OVERLOAD := XTianqiFukong.FK_RED_OVERLOAD
const FLASH := XTianqiFukong.FK_RED_DRAGON_FLASH
const ULT := XTianqiFukong.FK_RED_COMET_ULT
const P_ACTIVITY := XTianqiFukong.FK_RED_ACTIVITY
const P_AIR_DOM := XTianqiFukong.FK_RED_AIR_DOM
const P_AFTERSHOCK := XTianqiFukong.FK_RED_AFTERSHOCK
const P_CRISIS := XTianqiFukong.FK_RED_CRISIS
const P_ENGINE := XTianqiFukong.FK_RED_SUPERSONIC
const P_IMMORTAL := XTianqiFukong.FK_RED_IMMORTAL
const ACTIVES := [GLIDE, DIVE, OVERLOAD, FLASH, ULT]
const DAMAGE_ACTIVES := [GLIDE, DIVE, FLASH, ULT]

# ---- 数值（T662 实测定值，全整数／整数百分比，守 T628 档上限与单段≤11、追击≤3） ----
const COEF_GLIDE := 2.0             # 常规全体：攻击×2（含档 5.0 ≤ 副目标 6.0）
const COEF_DIVE := 1.0              # 俯冲主目标：2 段每段攻击×1（合计 2，含档 5.0；叠过载单段 4.0 ≤ 11）
const DIVE_HITS := 2
const COEF_DIVE_SPLASH := 1.0       # 俯冲其余敌人波及：攻击×1（含档 2.5 ≤ 6.0）
const COEF_FLASH := 1.0             # 龙闪：每层龙气 1 段、每段攻击×1（3 层 3 段，单段含档 2.5，叠过载 4.0 ≤ 11）
const COEF_ULT := 1.6               # 奥义·赤红彗星主目标：4 段每段攻击力 160%（不叠过载本体 16.0＋余震 1.5＋2 回合焦土 2.5＝20.0；叠过载本体 25.6、合计 29.6 ∈ 24～30，单段 6.4 ≤ 11）
const SUB_COEF_ULT := 0.6           # 奥义·赤红彗星副目标：4 段每段攻击力 60%（不叠过载 6.0＋4.0＝10.0；叠过载 9.6＋4.0＝13.6 ≤ 16）
const ULT_HITS := 4
const COEF_SCORCH := 0.5            # 龙气焦土：攻击力 50%（含档 1.25 ≤ 3.0）
const COEF_AFTERSHOCK := 0.6        # 天灾级余震：攻击力 60%（每回合 1 次，含档 1.5 ≤ 3.0）
const OVERLOAD_BONUS := 0.6         # 过载吸气下招伤害 +60%（稿区间 +60%～+100%，整数百分比）
const OVERLOAD_HP_COST := 0.15      # 当前生命 15%（至少留 1 点）
const OVERLOAD_SHIELD := 0.15       # 护盾＝最大生命 15%
const OVERLOAD_TURNS := 2
const SCORCH_TURNS := 2
const DIVE_IGNORE_DEF := 0.30
const FLASH_IGNORE_DEF := 0.25
const IGNORE_DEF_CAP := 0.50        # 1.4：全稿无视防御合计上限
const ENGINE_SPD_STEP := 0.10       # 超音速引擎：速度每高 10%
const ENGINE_PER_STEP := 0.05       # 无视 5% 防御
const ENGINE_MAX := 0.25            # 最多 25%
const ACTIVE_AGI_RATE := 1.2
const ACTIVE_ATK_RATE := 1.15
const ACTIVE_CRI := 0.15
const ACTIVE_CRIT_DMG := 0.30
const AIR_EVA := 0.25
const AIR_CRIT_DMG := 0.30
const AIR_AOE_TAKEN := 0.7          # 受全体招伤害 −30%（Kyo 定第 6 件①：不做全免）
const CRISIS_HP_RATE := 0.5
const FLASH_CRISIS_STACKS := 3

## T662 红光路定值清单（已收口）
const NUMBERS_T662 := {
	"status": "T662已定值",
	"source": "T662（设定 v2.3 3.2＋T628 档上限＋D209 第 11 名）",
	"glide": {"skill_id": GLIDE, "coef": COEF_GLIDE, "hits": 1, "mp_pct": 0},
	"dive": {"skill_id": DIVE, "coef": COEF_DIVE, "hits": DIVE_HITS, "mp_pct": 5},
	"dive_splash": {"skill_id": SK_DIVE_SPLASH, "coef": COEF_DIVE_SPLASH, "hits": 1},
	"overload_bonus": {"skill_id": OVERLOAD, "value": OVERLOAD_BONUS, "mp_pct": 10},
	"flash": {"skill_id": FLASH, "coef_per_hit": COEF_FLASH, "hits_per_qi": 1, "mp_pct": 10},
	"ult": {"skill_id": ULT, "coef": COEF_ULT, "sub_coef": SUB_COEF_ULT, "hits": ULT_HITS, "mp_pct": 20},
	"scorch": {"skill_id": SK_SCORCH_TICK, "coef": COEF_SCORCH},
	"aftershock": {"skill_id": SK_AFTERSHOCK, "coef": COEF_AFTERSHOCK},
}

# ---- 战斗内临时数据（开战清、战末清；按 instance id 存，不存战斗对象；不写存档） ----
## 芙空 iid → {crisis_used, immortal_used, aftershock_turn, ctx}；ctx＝本次主动出招 {id, active, overload, hit, target_iid}
static var _t := {}
## 敌人 iid → 放焦土的芙空 iid
static var _scorch := {}
## 派生出手深度（>0 时 begin／after_apply 不动本次出招上下文，过载增伤不生效）
static var _depth := 0
static var _crisis_casting := false
static var _crisis_hit := false
static var _busy := false
static var _pending_logs := []


static func _on() -> bool:
	return XTianqiFukong._on()


static func is_red(a) -> bool:
	return XTianqiFukong.own_fukong(a) and XTianqiFukong.form_of(a) == "fukong_red"


static func _knows(a, sid: int) -> bool:
	return XTianqiFukong.knows(a, sid)


static func _d(a) -> Dictionary:
	var k: int = a.get_instance_id()
	if not _t.has(k):
		_t[k] = {"crisis_used": false, "immortal_used": false, "aftershock_turn": -1, "ctx": {}}
	return _t[k]


static func is_airborne(a) -> bool:
	return a != null and a.state_ids.has(ST_AIRBORNE)


static func is_red_active(a) -> bool:
	return is_red(a) and a.is_alive() and XTianqiFukong.qi(a) >= XTianqiFukong.QI_MAX and _knows(a, P_ACTIVITY)


static func crisis_used(a) -> bool:
	return bool(_d(a).crisis_used) if is_red(a) else false


static func immortal_used(a) -> bool:
	return bool(_d(a).immortal_used) if is_red(a) else false


static func _text(t: String) -> Dictionary:
	return XTianqiFukong._text(t)


# ---- 数据库视图（XTianqiFukong.has_state／state_rec／has_skill／skill_rec 转发） ----

## 隐藏内部技能规格（格式同 XTianqiFukong._skill_specs）
static func hidden_specs() -> Dictionary:
	return {
		SK_AFTERSHOCK: ["龙气余震", true, 2, 1, 1, XTianqiFukong.ELEM_FIRE, 0, 881, 697, ["目标：敌方全体", "伤害：火焰，物攻 ×60%"]],
		SK_DIVE_SPLASH: ["俯冲波及", true, 1, 1, 1, XTianqiFukong.ELEM_FIRE, 0, 512, 697, ["目标：敌方单体", "伤害：火焰，攻击×1"]],
		SK_SCORCH_TICK: ["龙气焦土", true, 1, 0, 1, XTianqiFukong.ELEM_FIRE, 0, 467, 697, ["目标：敌方单体", "伤害：火焰，攻击×50%"]],
	}


## XTianqiFukong.skill_rec 落缓存前：T662 拆段守单段≤11（俯冲 2 段、龙闪按层 1～3 段、奥义 4 段）
static func patch_skill(id: int, r: Dictionary) -> void:
	match id:
		DIVE:
			r.repeats = DIVE_HITS
			r.erase("yepSeq")
		FLASH:
			r.repeats = 1
			r.erase("yepSeq")
		ULT:
			r.repeats = ULT_HITS
			r.erase("yepSeq")


## 龙闪按消耗龙气层数打 1～3 段（battle_logic.repeats 经 XTianqiFukong.repeats 转发）
static func repeats(u, skill: Dictionary, n: int) -> int:
	if not _on() or not is_red(u) or XBattleLogic.is_item(skill):
		return n
	if int(skill.get("id", 0)) == FLASH:
		return maxi(1, flash_stacks(u))
	return n


static func state_rec(id: int, base_table: Array) -> Dictionary:
	var r: Dictionary = (base_table[XTianqiFukong.TEMPLATE_STATE] as Dictionary).duplicate(true)
	r.id = id
	r._tq_fukong_k2 = true
	r.removeAtBattleEnd = true
	r.restriction = 0
	r.traits = []
	r.autoRemovalTiming = 0
	r.minTurns = 0
	r.maxTurns = 0
	var buff_type := "祝福"
	var desc := ""
	match id:
		ST_AIRBORNE:
			r.name = "滞空"
			r.iconIndex = 622
			desc = "闪避+25%、暴击伤害+30%，不被反击，群体技能承伤 −30%；施放「高空俯冲爆破」或受控时结束。"
			r.traits = [{"code": XBattler.TRAIT_XPARAM, "dataId": 1, "value": AIR_EVA}]
		ST_RED_ACTIVE:
			r.name = "红光活性"
			r.iconIndex = 615
			desc = "行动速度 +20%、物攻 +15%、暴击率 +15%、暴击伤害 +30%，免疫元素异常；龙气不足 3 层即结束。"
			r.traits = [
				{"code": XBattler.TRAIT_PARAM, "dataId": 6, "value": ACTIVE_AGI_RATE},
				{"code": XBattler.TRAIT_PARAM, "dataId": 2, "value": ACTIVE_ATK_RATE},
				{"code": XBattler.TRAIT_XPARAM, "dataId": 2, "value": ACTIVE_CRI},
			]
			for sid in XTianqiElementEffects.STATE_IDS:
				if int(sid) == XTianqiElementEffects.ST_HOLY:
					continue  # 圣佑是增益，不免疫（小A 核 P2-1）
				r.traits.append({"code": XBattler.TRAIT_STATE_RESIST, "dataId": int(sid), "value": 1.0})
		ST_SCORCH:
			r.name = "龙气焦土"
			r.iconIndex = 467
			buff_type = "减益"
			r.autoRemovalTiming = 2
			r.minTurns = SCORCH_TURNS
			r.maxTurns = SCORCH_TURNS
			desc = "2 回合内，每次行动前受芙空物攻 ×0.5 火焰伤害。"
		ST_OVERLOAD:
			r.name = "龙气过载"
			r.iconIndex = 72
			r.autoRemovalTiming = 2
			r.minTurns = OVERLOAD_TURNS
			r.maxTurns = OVERLOAD_TURNS
			desc = "2回合内下次攻击伤害+60%（限双翼滑翔斩、高空俯冲爆破、龙闪、奥义·赤红彗星）。"
		ST_FREE_ULT:
			r.name = "彗星待发"
			r.iconIndex = 881
			desc = "下次「奥义·赤红彗星」免龙气、无视冷却。"
	r.note = "<BuffType:%s>\n<StateNote>%s</StateNote>" % [buff_type, desc]
	r.meta = XTianqiSkills.parse_meta(r.note)
	r.erase("yep")
	return r


# ---- 公式与可用条件 ----

static func owns_formula(id: int) -> bool:
	return ACTIVES.has(id) or HIDDEN_SKILLS.has(id)


static func sub_coef_of(id: int) -> float:
	return SUB_COEF_ULT if id == ULT else 0.0


static func main_coef_of(id: int) -> float:
	return COEF_ULT if id == ULT else 0.0


static func flash_stacks(a) -> int:
	if _crisis_casting:
		return FLASH_CRISIS_STACKS
	return maxi(1, XTianqiFukong.qi(a))


static func formula(a, b, item: Dictionary) -> float:
	var id := int(item.get("id", 0))
	var scale := XTianqiSkills.level_scale(a)
	var atk := float(a.atk) if a != null else 0.0
	var coef := 0.0
	match id:
		GLIDE: coef = COEF_GLIDE
		DIVE: coef = COEF_DIVE
		FLASH: coef = COEF_FLASH  # T662：龙闪按龙气层数打 1～3 段（repeats 返 flash_stacks），每段攻击×1 守单段≤11
		ULT: coef = SUB_COEF_ULT if XTianqiSkills.is_sub_target(a, b, item) else COEF_ULT
		SK_AFTERSHOCK: coef = COEF_AFTERSHOCK
		SK_DIVE_SPLASH: coef = COEF_DIVE_SPLASH
		SK_SCORCH_TICK: coef = COEF_SCORCH
	return maxf(0.0, atk * coef * scale)


static func meets(a, id: int) -> bool:
	if not is_red(a):
		return true
	match id:
		DIVE:
			return is_airborne(a)
		FLASH:
			return XTianqiFukong.qi(a) >= 1
		ULT:
			return XTianqiFukong.qi(a) >= XTianqiFukong.QI_MAX or a.state_ids.has(ST_FREE_ULT)
	return true


# ---- 状态同步 ----

## XTianqiFukong._sync_qi_states 转发：龙气满 3 层且会红光活性 → 挂红光活性，不满就摘
static func sync_active(logic, a, cur: int) -> void:
	if logic == null or not XTianqiFukong.own_fukong(a):
		return
	var want: bool = cur >= XTianqiFukong.QI_MAX and a.is_alive() and _knows(a, P_ACTIVITY)
	if want:
		if not a.state_ids.has(ST_RED_ACTIVE):
			logic._state_add(a, ST_RED_ACTIVE)
	elif a.state_ids.has(ST_RED_ACTIVE):
		logic._state_remove(a, ST_RED_ACTIVE)


static func clear_unit(logic, a) -> void:
	if logic == null or a == null:
		return
	for st_id in [ST_RED_ACTIVE, ST_AIRBORNE, ST_OVERLOAD, ST_FREE_ULT]:
		if a.state_ids.has(st_id):
			logic._state_remove(a, st_id)


static func enter_airborne(logic, a) -> void:
	if logic != null and a != null and a.is_alive() and not a.state_ids.has(ST_AIRBORNE):
		logic._state_add(a, ST_AIRBORNE)


## 滞空结束（放出俯冲、被控制）：摘滞空；会超音速引擎就预约下回合最先出手（5.3 #2，XTianqiFukong.mark_next_turn_first）
static func end_airborne(logic, a) -> void:
	if logic == null or a == null or not a.state_ids.has(ST_AIRBORNE):
		return
	logic._state_remove(a, ST_AIRBORNE)
	if _knows(a, P_ENGINE) and a.is_alive():
		XTianqiFukong.mark_next_turn_first(logic, a)


# ---- 战斗生命周期 ----

static func start_battle() -> void:
	_t.clear()
	_scorch.clear()
	_depth = 0
	_crisis_casting = false
	_crisis_hit = false
	_busy = false
	_pending_logs.clear()


static func end_battle() -> void:
	start_battle()


static func on_death(b) -> void:
	if b != null and _t.has(b.get_instance_id()):
		_t[b.get_instance_id()].ctx = {}


# ---- 伤害钩子（XTianqiFukong.damage_ops 转发；已过 dtype∈{1,5} 筛） ----

static func damage_ops(item: Dictionary, a, b) -> Array:
	var ops := []
	if is_red(a) and not is_same(a, b):
		var crit := 0.0
		if a.state_ids.has(ST_RED_ACTIVE):
			crit += ACTIVE_CRIT_DMG
		if is_airborne(a) and _knows(a, P_AIR_DOM):
			crit += AIR_CRIT_DMG
		if crit > 0.0:
			ops.append({"op": "add", "field": "criticalAdd", "value": crit})
		var id := int(item.get("id", 0))
		var ignore := 0.0
		if id == DIVE:
			ignore += DIVE_IGNORE_DEF
		elif id == FLASH:
			ignore += FLASH_IGNORE_DEF
		ignore += engine_ignore(a, b)
		ignore = minf(IGNORE_DEF_CAP, ignore)
		if ignore > 0.0:
			ops.append({"op": "mul", "field": "physicalDefenseRate", "value": 1.0 - ignore})
			ops.append({"op": "mul", "field": "magicalDefenseRate", "value": 1.0 - ignore})
		if _depth == 0:
			var ctx: Dictionary = _d(a).ctx
			if bool(ctx.get("overload", false)) and int(ctx.get("id", 0)) == id:
				ops.append({"op": "mul", "field": "finalMultiplier", "value": 1.0 + OVERLOAD_BONUS})
	if is_red(b) and is_airborne(b) and _knows(b, P_AIR_DOM) and a != null and a.is_actor() != b.is_actor() and int(item.get("scope", 0)) == 2:
		ops.append({"op": "mul", "field": "incomingMultiplier", "value": AIR_AOE_TAKEN})
	return ops


## 超音速引擎：速度高于目标时，每高 10% 无视 5% 防御，最多 25%
static func engine_ignore(a, b) -> float:
	if b == null or not _knows(a, P_ENGINE):
		return 0.0
	var sa := float(a.agi)
	var sb := float(b.agi)
	if sa <= sb:
		return 0.0
	if sb <= 0.0:
		return ENGINE_MAX
	var steps := int(floorf(((sa - sb) / sb) / ENGINE_SPD_STEP + 1e-6))
	return minf(ENGINE_MAX, ENGINE_PER_STEP * float(steps))


## 滞空不被原生反击（5.3 #6）
static func uncounterable(u) -> bool:
	return is_red(u) and is_airborne(u) and _knows(u, P_AIR_DOM)


## 龙闪无视护盾（5.3 #5）：原生护盾与账本护盾一起摘下，结算完放回
static func strip_shield(u, t, item: Dictionary) -> Dictionary:
	if not is_red(u) or is_same(u, t) or int(item.get("id", 0)) != FLASH:
		return {}
	var iid: int = t.get_instance_id()
	var saved := {"native": float(t.shield), "rows": XShieldLedger._rows.get(iid)}
	t.shield = 0.0
	XShieldLedger._rows.erase(iid)
	return saved


static func restore_shield(t, saved: Dictionary) -> void:
	if t == null or not t.is_alive():
		return  # 目标已倒下不放回（小A 核 P3）
	t.shield = maxf(float(t.shield), float(saved.get("native", 0.0)))
	var rows = saved.get("rows")
	if rows != null:
		XShieldLedger._rows[t.get_instance_id()] = rows


# ---- 出招流程 ----

## execute 里 startAction 处（XTianqiFukong.begin 转发）：主动出招记上下文；派生出手不动
static func begin(logic, u, id: int) -> void:
	if _depth > 0 or not is_red(u) or not ACTIVES.has(id):
		return
	var ctx := {"id": id, "active": is_red_active(u), "overload": false, "hit": false, "target_iid": 0}
	if DAMAGE_ACTIVES.has(id) and u.state_ids.has(ST_OVERLOAD):
		ctx.overload = true
		logic._state_remove(u, ST_OVERLOAD)  # 吃掉：只给这一招
	_d(u).ctx = ctx


static func after_apply(u, skill: Dictionary, t, r: Dictionary) -> void:
	if not is_red(u) or t == null or u.is_actor() == t.is_actor():
		return
	var hit := not bool(r.get("missed", false)) and not bool(r.get("evaded", false))
	var id := int(skill.get("id", 0))
	if _depth > 0:
		if _crisis_casting and id == FLASH and hit:
			_crisis_hit = true
		return
	var ctx: Dictionary = _d(u).ctx
	if ctx.is_empty() or int(ctx.get("id", 0)) != id:
		return
	if int(ctx.target_iid) == 0:
		ctx.target_iid = t.get_instance_id()
	if hit:
		ctx.hit = true


## act 收尾（XTianqiFukong.finish 转发；只在主行动、出手者活着时调）
static func finish(logic, u, id: int) -> Array:
	var logs := []
	if not is_red(u):
		return logs
	var d := _d(u)
	var ctx: Dictionary = d.ctx
	d.ctx = {}
	if not ACTIVES.has(id) or ctx.is_empty() or int(ctx.get("id", 0)) != id:
		return logs
	match id:
		GLIDE:
			logs.append_array(_aftershock(logic, u, ctx))
			XTianqiFukong.add_qi(logic, u, 1)
			enter_airborne(logic, u)
		DIVE:
			for e in logic.alive(logic.enemies).duplicate():
				if e.get_instance_id() != int(ctx.target_iid) and e.is_alive():
					logs.append_array(_derived(logic, u, SK_DIVE_SPLASH, e, "module.fukong.dive_splash"))
			logs.append_array(_aftershock(logic, u, ctx))
			end_airborne(logic, u)
			logs.append_array(XTianqiFukongRelic.after_dive(logic, u))  # T918 天赫龙核·坠星
		OVERLOAD:
			var cost := floorf(float(u.hp) * OVERLOAD_HP_COST)
			u.hp = maxf(1.0, float(u.hp) - cost)
			XTianqiFukong.set_qi(logic, u, XTianqiFukong.QI_MAX)
			u.add_shield(floorf(float(u.mhp) * OVERLOAD_SHIELD * XTianqiSkillPeak.shield_mult(u, id)))
			logic._state_add(u, ST_OVERLOAD)
		FLASH:
			logs.append_array(_aftershock(logic, u, ctx))
			XTianqiFukong.set_qi(logic, u, 0)
		ULT:
			logs.append_array(_aftershock(logic, u, ctx))
			XTianqiFukong.set_qi(logic, u, 0)
			if u.state_ids.has(ST_FREE_ULT):
				logic._state_remove(u, ST_FREE_ULT)
			enter_airborne(logic, u)
			var n := 0
			for e in logic.alive(logic.enemies):
				if not XTianqiCombat.foe_lands(logic, u, e, ST_SCORCH):
					continue
				_scorch[e.get_instance_id()] = u.get_instance_id()
				logic._state_add(e, ST_SCORCH)
				n += 1
			if n > 0:
				logs.append(_text("%s的赤红彗星烧焦了大地，敌方行动前将受到龙气焦土灼烧！" % u.display_name()))
	return logs


## 天灾级余震：出招那一刻在红光活性、伤害招命中过，每回合 1 次
static func _aftershock(logic, u, ctx: Dictionary) -> Array:
	if not bool(ctx.get("active", false)) or not bool(ctx.get("hit", false)):
		return []
	return _try_aftershock(logic, u)


static func _try_aftershock(logic, u) -> Array:
	if not _knows(u, P_AFTERSHOCK) or not u.is_alive():
		return []
	var d := _d(u)
	if int(d.aftershock_turn) == int(logic.turn):
		return []
	var foes: Array = logic.alive(logic.enemies)
	if foes.is_empty():
		return []
	d.aftershock_turn = int(logic.turn)
	var logs := [_text("%s的红光引发了龙气余震！" % u.display_name())]
	logs.append_array(_derived(logic, u, SK_AFTERSHOCK, foes[0], "module.fukong.aftershock"))
	return logs


## 派生出手（5.3 #10）：走 take_module_derived，不占再动名额
static func _derived(logic, u, sid: int, target, source: String) -> Array:
	if not XTianqiLedger.take_module_derived(logic, u, source):
		return []
	var sk := XDB.rec("Skills", sid)
	if sk.is_empty():
		return []
	_depth += 1
	var logs: Array = logic.execute(u, sk, target, true)
	_depth -= 1
	XTianqiLedger.derived_close(logic)
	return logs


# ---- 免死与危机暴走 ----

## 不灭红光（55 级）：每场 1 次，持龙气受致命伤时（每场限 1 次） → 消耗全部龙气，保留 1 点生命，进入滞空；下一发奥义免龙气、无视冷却
static func hp_damage(logic, u, t, value: float) -> float:
	if not is_red(t) or not t.is_alive() or not _knows(t, P_IMMORTAL):
		return value
	if XTianqiQiyinEffects.doom_kill or XTianqiDeathAlien.breaks_saves(logic):
		return value
	var d := _d(t)
	if bool(d.immortal_used) or XTianqiFukong.qi(t) < 1:
		return value
	var total_hp := float(t.hp) + float(t.shield) + XGuyu.shield_of(t)
	if value < total_hp:
		return value
	d.immortal_used = true
	XTianqiFukong.set_qi(logic, t, 0)
	enter_airborne(logic, t)
	logic._state_add(t, ST_FREE_ULT)
	t.cooldowns.erase(ULT)  # 无视冷却：触发当下清掉奥义冷却
	_pending_logs.append(_text("%s燃起不灭红光，消耗全部龙气保留1点生命，升空待发！" % t.display_name()))
	return maxf(0.0, total_hp - 1.0)


static func _controlled(logic, u) -> bool:
	return not logic.can_move(u) or XTianqiElementEffects.pending_skip(logic, u) or XConfusion.confused(u)


static func _cleanse_control(logic, u) -> void:
	for sid in u.state_ids.duplicate():
		var id := int(sid)
		if id == 1:
			continue
		if XTianqiElementEffects.STOP_STATES.has(id):
			logic._state_remove(u, id)
			continue
		var st := XDB.rec("States", id)
		if not st.is_empty() and int(st.get("restriction", 0)) >= 1:
			logic._state_remove(u, id)


## 每次行动收尾（XTianqiFukong.flush_counters 转发）：被控制的滞空结束；生命首次低于 50% 的危机暴走
static func flush(logic) -> Array:
	var logs := []
	if logic == null or _busy or _depth > 0:
		return logs
	_busy = true
	logs.append_array(_pending_logs)
	_pending_logs.clear()
	for a in logic.actors:
		if not is_red(a) or not a.is_alive():
			continue
		if is_airborne(a) and _controlled(logic, a):
			end_airborne(logic, a)
			logs.append(_text("%s被控制，滞空结束。" % a.display_name()))
		logs.append_array(_crisis(logic, a))
	_busy = false
	return logs


## 危机暴走（35 级）：每场 1 次，生命首次低于 50% → 解除自身控制，龙气补满，立刻自动放一次龙闪（按 3 层，不耗龙气、不耗魔法、不进冷却）
static func _crisis(logic, a) -> Array:
	if not _knows(a, P_CRISIS):
		return []
	var d := _d(a)
	if bool(d.crisis_used):
		return []
	if float(a.hp) >= float(a.mhp) * CRISIS_HP_RATE:
		d.erase("crisis_hold")
		return []
	# T1031：挨打打回去的算反击，被破产那一下不放、也不算用掉；要再掉血才放，不会拖到下一个人行动完自己冒出来
	if XTianqiHorsemen.counter_mult(logic, a) <= 0.0 or float(a.hp) >= float(d.get("crisis_hold", INF)):
		d["crisis_hold"] = float(a.hp)
		return []
	d.crisis_used = true
	var logs := [_text("%s陷入危机，红光暴走！" % a.display_name())]
	_cleanse_control(logic, a)
	XTianqiFukong.set_qi(logic, a, XTianqiFukong.QI_MAX)
	var foes: Array = logic.alive(logic.enemies)
	if foes.is_empty():
		return logs
	var had_cd: bool = a.cooldowns.has(FLASH)
	var cd = a.cooldowns.get(FLASH, 0.0)
	var prev_mp: float = float(a.mp)
	_crisis_casting = true
	_crisis_hit = false
	logs.append_array(_derived(logic, a, FLASH, foes[0], "module.fukong.crisis"))
	_crisis_casting = false
	a.mp = prev_mp
	if had_cd:
		a.cooldowns[FLASH] = cd
	else:
		a.cooldowns.erase(FLASH)
	if _crisis_hit and is_red_active(a):
		var last := XTianqiTierDvup.swap_last(logic, a, FLASH)  # T939：危机暴走带出的余震按龙闪算
		logs.append_array(_try_aftershock(logic, a))
		XTianqiTierDvup.swap_last(logic, a, last)
	_crisis_hit = false
	return logs


# ---- 敌方行动前（5.3 #7 统一入口，XTianqiFukong.before_action 转发）：龙气焦土掉血 ----

static func before_action(logic, u) -> Array:
	if u.is_actor() or not u.state_ids.has(ST_SCORCH):
		return []
	var owner_iid := int(_scorch.get(u.get_instance_id(), 0))
	var src = null
	for a in logic.actors:
		if a.get_instance_id() == owner_iid:
			src = a
			break
	if src == null or not is_red(src) or not src.is_alive():
		return []
	var logs := [_text("%s受到龙气焦土灼烧！" % u.display_name())]
	logs.append_array(_derived(logic, src, SK_SCORCH_TICK, u, "module.fukong.scorch"))
	return logs
