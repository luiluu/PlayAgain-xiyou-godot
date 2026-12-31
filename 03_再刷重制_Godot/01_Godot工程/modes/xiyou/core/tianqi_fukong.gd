class_name XTianqiFukong
extends RefCounted
## 【小A·天启篇·T647·未经审查】芙空（181）与咩咩子（182）K1 骨架＋芙空基础（1～34 级）＋5.3 通用引擎挂点。
## 依据：私密仓《重制设定/天启篇_新角色_芙空与咩咩子_设定_v2.3.md》（1.3、3.1、5.3）及小A 复核 P2-6、P3-4。
## 边界：
## - 只在天启篇存档（XTianqi.active）生效；西游档零改动，181／182 仍由 XTianqiPlaceholders.hidden 对西游档及未开放状态隐藏。
## - T662 数值与 MP 消耗已按 T628 档上限与 D209 第 11／12 名收口定值（见 NUMBERS_T662、MP_COST_PCT），全整数／整数百分比。
## - K1 负责：两人角色号（181／182）、职业号（179／180）、基础表接通（base_line placeholders）、1.3 完整习得等级表与技能栏格数、
##   芙空 1～34 级 3 主动 3 被动与龙气 0～3 资源及状态栏、5.3 挂点（再动 ≤1、下回合最先出手含 next_order 实时前移、
##   被控自动咆哮三步闭环、空间承伤易伤、派生反击不占再动预算）。红光路／异化路战斗逻辑交 K2，咩咩子战斗逻辑交 K3，解锁入池交 K4。
## - 开关：ENABLED＝false 回到未接线前（181／182 仅占位，挂点不生效）。

static var ENABLED := true

const MODULE := "tianqi_fukong"

## 角色号与职业号（角色号沿用 XTianqiPlaceholders 预留 181／182；职业号接在 XGojo 178 之后）
const ACTOR_FUKONG := 181
const ACTOR_MIEMIEZI := 182
const CLASS_FUKONG := 179
const CLASS_MIEMIEZI := 180
const ACTORS := [ACTOR_FUKONG, ACTOR_MIEMIEZI]
const CLASSES := [CLASS_FUKONG, CLASS_MIEMIEZI]

## 模板（与 XGojo 同源）
const TEMPLATE_CLASS := 170
const TEMPLATE_SKILL := 10229
const TEMPLATE_PASSIVE := 10242
const TEMPLATE_STATE := 2640

## 空间与火焰／无属性元素号（elements_table.json）
const ELEM_NONE := 0
const ELEM_FIRE := 2
const ELEM_SPACE := 13
## 龙气活性「属性抗性 +30%」覆盖全部 10 基础元素＋3 高等元素（不含无属性 0 与原物理 1）
const ALL_ELEMENT_IDS := [2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15]

# ---- 技能号段（表外 11501～11559，避开 10634～10658 五条悟、10701～10777 技能重构、11201～11205 元素、11301～11319 功法） ----

## 芙空 基础（1～34 级：3 主动 3 被动，技能栏 3 格；11501 替代普攻）
const FK_WING_SWEEP := 11501        # 1 级主动：翼刃横扫（替代普攻）
const FK_REVERSE_THRUST := 11502    # 10 级主动：逆喷射突袭
const FK_SUPERSONIC_INHALE := 11503 # 22 级主动：超音速吸气
const FK_DRAGON_ACTIVITY := 11504   # 1 级被动：龙气活性
const FK_COMET_JET := 11505         # 8 级被动：彗尾喷射
const FK_RADIANT_WINGS := 11506     # 18 级被动：赫耀之翼

## 芙空 红光路（35 级觉醒：5 主动 6 被动，技能栏 5 格；骨架号位，逻辑交 K2）
const FK_RED_GLIDE := 11507         # 35 替换翼刃横扫：双翼滑翔斩（替代普攻）
const FK_RED_DIVE := 11508          # 35 替换逆喷射突袭：高空俯冲爆破
const FK_RED_OVERLOAD := 11509      # 35 替换超音速吸气：龙气过载吸气
const FK_RED_DRAGON_FLASH := 11510  # 35 主动：龙闪
const FK_RED_COMET_ULT := 11511     # 48 主动：奥义·赤红彗星
const FK_RED_ACTIVITY := 11512      # 35 替换龙气活性：红光活性
const FK_RED_AIR_DOM := 11513       # 35 替换彗尾喷射：制空权支配
const FK_RED_AFTERSHOCK := 11514    # 35 替换赫耀之翼：天灾级余震
const FK_RED_CRISIS := 11515        # 35 被动：危机暴走
const FK_RED_SUPERSONIC := 11516    # 45 被动：超音速引擎
const FK_RED_IMMORTAL := 11517      # 55 被动：不灭红光

## 芙空 异化路（35 级觉醒：6 主动 7 被动，技能栏 6 格；骨架号位，逻辑交 K2）
const FK_ALIEN_THRUSTS := 11518     # 35 替换翼刃横扫：翼刃连刺（替代普攻）
const FK_ALIEN_BLOOD_JET := 11519   # 35 替换逆喷射突袭：血色逆喷射
const FK_ALIEN_PULSE_SWEEP := 11520 # 35 替换超音速吸气：脉动爆发·横扫
const FK_ALIEN_SYMBIOSIS := 11521   # 35 主动：共生吸气
const FK_ALIEN_PHANTOM := 11522     # 48 主动：残影乱舞·绝
const FK_ALIEN_FINALE := 11523      # 60 主动：奥义·彗星终焉
const FK_ALIEN_PULSE := 11524       # 35 替换龙气活性：脉动
const FK_ALIEN_SPREAD := 11525      # 35 替换彗尾喷射：侵蚀蔓延
const FK_ALIEN_BLOODFEED := 11526   # 35 替换赫耀之翼：以战养血
const FK_ALIEN_ENGINE := 11527      # 35 被动：超高速引擎
const FK_ALIEN_CONVERT := 11528     # 45 被动：异常转化
const FK_ALIEN_CRIT_OVER := 11529   # 55 被动：暴击溢出转化
const FK_ALIEN_PHOENIX := 11530     # 65 被动：异化不死鸟

## 咩咩子 1～49 级（4 主动 5 被动，技能栏 4 格；骨架号位，战斗机制交 K3）
const MM_FLYING_SPIKE := 11531      # 1 级主动：飞刺重砸（替代普攻）
const MM_BRUTAL_CHARGE := 11532     # 12 级主动：残暴冲撞
const MM_DRAGON_ROAR := 11533       # 25 级主动：噬龙咆哮
const MM_RUINER_DIVE := 11534       # 40 级主动：破棘灭尽旋·天
const MM_REGEN_SPIKE := 11535       # 1 级被动：再生之刺
const MM_SOFTEN_COST := 11536       # 8 级被动：软化代价
const MM_DRAGON_FRENZY := 11537     # 20 级被动：噬龙狂热
const MM_DRAGON_PRESSURE := 11538   # 35 级被动：噬龙威压
const MM_DESPERATE_REGEN := 11539   # 45 级被动：绝境再生

## 咩咩子 50 级棘王（6 主动 6 被动，50 级 5 格、55 级 6 格；骨架号位，战斗机制交 K3）
const MM_KING_SPIKE := 11540        # 50 进阶：金刚飞刺砸（替代普攻）
const MM_KING_CHARGE := 11541       # 50 进阶：裂地冲撞
const MM_THORN_ROAR := 11542        # 50 进阶：棘王咆哮
const MM_KING_DIVE := 11543         # 50 进阶：破棘灭尽旋·极
const MM_KING_SLASH := 11544        # 50 新学：金刚崩裂·连斩
const MM_KING_NEEDLES := 11545      # 55 新学：棘钉连射
const MM_KING_IMMORTAL := 11546     # 50 进阶：不灭金刚棘
const MM_KING_COUNTER := 11547      # 50 替换软化代价：剥落反击
const MM_KING_FRENZY := 11548       # 50 进阶：噬龙狂热·强化
const MM_KING_BERSERK := 11549      # 50 替换绝境再生：嗜血狂战
const MM_KING_APEX := 11550         # 60 被动：生态霸主

## 内部派生反击技能（隐藏，赫耀之翼免死反击使用）
const FK_RADIANT_COUNTER := 11559

const FIRST_SKILL := 11501
const LAST_SKILL := 11559

# ---- 状态号段（表外 11501～11505，避开 10801～10833 技能重构、10940～10951 元素效果） ----
const ST_QI_1 := 11501              # 龙气·一
const ST_QI_2 := 11502              # 龙气·二
const ST_QI_3 := 11503              # 龙气·三
const ST_QI_ACTIVE := 11504         # 龙气活性（行动速度 +20%、元素抗性 +30%、物抗 −20%；龙气不足 3 层即结束。）
const ST_SPACE_VULN := 11505        # 空间易伤（受到的空间伤害+15%，持续 2 回合）
const STATE_IDS := [ST_QI_1, ST_QI_2, ST_QI_3, ST_QI_ACTIVE, ST_SPACE_VULN]

# ---- 数值（T662 实测定值，全整数／整数百分比，守 T628 档上限与单段≤11） ----
const QI_MAX := 3
const COEF_WING_SWEEP := 2.0        # 翼刃横扫：常规全体攻击×2（含档 5.0 ≤ 6.0）
const COEF_REVERSE_THRUST := 3.0    # 逆喷射突袭：常规单体攻击×3（含档 7.5 ≤ 11，乘空间 10.78 ≤ 11）
const COEF_RADIANT_COUNTER := 1.0   # 赫耀之翼·反击：每层龙气攻击×1（最多 3 层含档 7.5 ≤ 11）
const SPACE_VULN_RATE := 0.15       # 目标受到的空间伤害 +15%
const SPACE_VULN_TURNS := 2         # 持续 2 回合
const INHALE_COOLDOWN := 3          # 超音速吸气冷却 3 回合
const ROAR_COOLDOWN := 5            # 噬龙咆哮／棘王咆哮冷却 5 回合
const ACTIVE_AGI_RATE := 1.2        # 龙气活性：速度 +20%
const ACTIVE_DEF_RATE := 0.8        # 龙气活性：物防 −20%（Kyo 12-02 定：防御−20% 只降物防、魔防不变）
const ACTIVE_ELEM_RATE := 0.7       # 龙气活性：属性抗性 +30%（承伤 ×0.7）
const COMET_SPD_STEP := 0.10        # 彗尾喷射：速度每高于目标 10%
const COMET_DMG_PER_STEP := 0.05    # 每档伤害 +5%
const COMET_MAX_STEPS := 6          # 最多 6 档（+30%）
const COMET_ACTION_SPD := 0.05      # 每次行动后速度 +5%
const COMET_ACTION_CAP := 3         # 最多叠 3 次（+15%）

## T662 两人主动技 MP 消耗（最大魔法整数百分比，经 <MP Cost: N%> 写入 note；常规 5%、爆发 10%、大招 20%、功能 10% 或 20%、替代普攻 0%）
const MP_COST_PCT := {
	FK_WING_SWEEP: 0,
	FK_REVERSE_THRUST: 5,
	FK_SUPERSONIC_INHALE: 10,
	FK_RED_GLIDE: 0,
	FK_RED_DIVE: 5,
	FK_RED_OVERLOAD: 10,
	FK_RED_DRAGON_FLASH: 10,
	FK_RED_COMET_ULT: 20,
	FK_ALIEN_THRUSTS: 0,
	FK_ALIEN_BLOOD_JET: 10,
	FK_ALIEN_PULSE_SWEEP: 10,
	FK_ALIEN_SYMBIOSIS: 20,
	FK_ALIEN_PHANTOM: 20,
	FK_ALIEN_FINALE: 20,
	MM_FLYING_SPIKE: 0,
	MM_BRUTAL_CHARGE: 10,
	MM_DRAGON_ROAR: 10,
	MM_RUINER_DIVE: 20,
	MM_KING_SPIKE: 0,
	MM_KING_CHARGE: 10,
	MM_THORN_ROAR: 10,
	MM_KING_DIVE: 20,
	MM_KING_SLASH: 10,
	MM_KING_NEEDLES: 10,
}

## T662 基础定值清单（已收口）
const NUMBERS_T662 := {
	"status": "T662已定值",
	"source": "T662（设定 v2.3 3.1＋T628 档上限＋D209 第 11／12 名）",
	"mp_cost_pct": MP_COST_PCT,
	"fk_wing_sweep": {"skill_id": FK_WING_SWEEP, "coef": COEF_WING_SWEEP, "hits": 1, "element": ELEM_SPACE, "mp_pct": 0},
	"fk_reverse_thrust": {"skill_id": FK_REVERSE_THRUST, "coef": COEF_REVERSE_THRUST, "hits": 1, "element": ELEM_SPACE, "mp_pct": 5},
	"fk_radiant_counter": {"skill_id": FK_RADIANT_COUNTER, "coef_per_qi": COEF_RADIANT_COUNTER, "element": ELEM_SPACE},
}

# ---- 1.3 习得等级表与技能栏格数 ----
const LEARN_FUKONG_BASE := [
	{"level": 1, "skillId": FK_WING_SWEEP, "active": true},
	{"level": 1, "skillId": FK_DRAGON_ACTIVITY, "active": false},
	{"level": 8, "skillId": FK_COMET_JET, "active": false},
	{"level": 10, "skillId": FK_REVERSE_THRUST, "active": true},
	{"level": 18, "skillId": FK_RADIANT_WINGS, "active": false},
	{"level": 22, "skillId": FK_SUPERSONIC_INHALE, "active": true},
]

const LEARN_FUKONG_RED := [
	{"level": 1, "skillId": FK_RED_GLIDE, "active": true},
	{"level": 1, "skillId": FK_RED_ACTIVITY, "active": false},
	{"level": 8, "skillId": FK_RED_AIR_DOM, "active": false},
	{"level": 10, "skillId": FK_RED_DIVE, "active": true},
	{"level": 18, "skillId": FK_RED_AFTERSHOCK, "active": false},
	{"level": 22, "skillId": FK_RED_OVERLOAD, "active": true},
	{"level": 35, "skillId": FK_RED_DRAGON_FLASH, "active": true},
	{"level": 35, "skillId": FK_RED_CRISIS, "active": false},
	{"level": 45, "skillId": FK_RED_SUPERSONIC, "active": false},
	{"level": 48, "skillId": FK_RED_COMET_ULT, "active": true},
	{"level": 55, "skillId": FK_RED_IMMORTAL, "active": false},
]

const LEARN_FUKONG_ALIEN := [
	{"level": 1, "skillId": FK_ALIEN_THRUSTS, "active": true},
	{"level": 1, "skillId": FK_ALIEN_PULSE, "active": false},
	{"level": 8, "skillId": FK_ALIEN_SPREAD, "active": false},
	{"level": 10, "skillId": FK_ALIEN_BLOOD_JET, "active": true},
	{"level": 18, "skillId": FK_ALIEN_BLOODFEED, "active": false},
	{"level": 22, "skillId": FK_ALIEN_PULSE_SWEEP, "active": true},
	{"level": 35, "skillId": FK_ALIEN_SYMBIOSIS, "active": true},
	{"level": 35, "skillId": FK_ALIEN_ENGINE, "active": false},
	{"level": 45, "skillId": FK_ALIEN_CONVERT, "active": false},
	{"level": 48, "skillId": FK_ALIEN_PHANTOM, "active": true},
	{"level": 55, "skillId": FK_ALIEN_CRIT_OVER, "active": false},
	{"level": 60, "skillId": FK_ALIEN_FINALE, "active": true},
	{"level": 65, "skillId": FK_ALIEN_PHOENIX, "active": false},
]

const LEARN_MIEMIEZI_BASE := [
	{"level": 1, "skillId": MM_FLYING_SPIKE, "active": true},
	{"level": 1, "skillId": MM_REGEN_SPIKE, "active": false},
	{"level": 8, "skillId": MM_SOFTEN_COST, "active": false},
	{"level": 12, "skillId": MM_BRUTAL_CHARGE, "active": true},
	{"level": 20, "skillId": MM_DRAGON_FRENZY, "active": false},
	{"level": 25, "skillId": MM_DRAGON_ROAR, "active": true},
	{"level": 35, "skillId": MM_DRAGON_PRESSURE, "active": false},
	{"level": 40, "skillId": MM_RUINER_DIVE, "active": true},
	{"level": 45, "skillId": MM_DESPERATE_REGEN, "active": false},
]

const LEARN_MIEMIEZI_KING := [
	{"level": 1, "skillId": MM_KING_SPIKE, "active": true},
	{"level": 1, "skillId": MM_KING_IMMORTAL, "active": false},
	{"level": 8, "skillId": MM_KING_COUNTER, "active": false},
	{"level": 12, "skillId": MM_KING_CHARGE, "active": true},
	{"level": 20, "skillId": MM_KING_FRENZY, "active": false},
	{"level": 25, "skillId": MM_THORN_ROAR, "active": true},
	{"level": 35, "skillId": MM_DRAGON_PRESSURE, "active": false},
	{"level": 40, "skillId": MM_KING_DIVE, "active": true},
	{"level": 45, "skillId": MM_KING_BERSERK, "active": false},
	{"level": 50, "skillId": MM_KING_SLASH, "active": true},
	{"level": 55, "skillId": MM_KING_NEEDLES, "active": true},
	{"level": 60, "skillId": MM_KING_APEX, "active": false},
]

## 形态上限格数表（1.3 同一形态格数检查：全 ≤6）
const SKILL_BAR_CAPS := {
	"fukong_base": 3,
	"fukong_red": 5,
	"fukong_alien": 6,
	"miemiezi_base": 4,
	"miemiezi_king_50": 5,
	"miemiezi_king_55": 6,
}

const MAX_SKILL_BAR_SLOTS := 6

const ALL_FUKONG_SKILLS := [
	FK_WING_SWEEP, FK_REVERSE_THRUST, FK_SUPERSONIC_INHALE, FK_DRAGON_ACTIVITY, FK_COMET_JET, FK_RADIANT_WINGS,
	FK_RED_GLIDE, FK_RED_DIVE, FK_RED_OVERLOAD, FK_RED_DRAGON_FLASH, FK_RED_COMET_ULT,
	FK_RED_ACTIVITY, FK_RED_AIR_DOM, FK_RED_AFTERSHOCK, FK_RED_CRISIS, FK_RED_SUPERSONIC, FK_RED_IMMORTAL,
	FK_ALIEN_THRUSTS, FK_ALIEN_BLOOD_JET, FK_ALIEN_PULSE_SWEEP, FK_ALIEN_SYMBIOSIS, FK_ALIEN_PHANTOM, FK_ALIEN_FINALE,
	FK_ALIEN_PULSE, FK_ALIEN_SPREAD, FK_ALIEN_BLOODFEED, FK_ALIEN_ENGINE, FK_ALIEN_CONVERT, FK_ALIEN_CRIT_OVER, FK_ALIEN_PHOENIX,
]

const ALL_MIEMIEZI_SKILLS := [
	MM_FLYING_SPIKE, MM_BRUTAL_CHARGE, MM_DRAGON_ROAR, MM_RUINER_DIVE,
	MM_REGEN_SPIKE, MM_SOFTEN_COST, MM_DRAGON_FRENZY, MM_DRAGON_PRESSURE, MM_DESPERATE_REGEN,
	MM_KING_SPIKE, MM_KING_CHARGE, MM_THORN_ROAR, MM_KING_DIVE, MM_KING_SLASH, MM_KING_NEEDLES,
	MM_KING_IMMORTAL, MM_KING_COUNTER, MM_KING_FRENZY, MM_KING_BERSERK, MM_KING_APEX,
]

## 战斗内临时数据（开战清、阵亡清、战末清；不写存档）
const META_NEXT_FIRST := "xtq_next_first"
static var _temp := {}            # battler -> {qi, comet_stacks, radiant_used, extra_turn}
static var _queued_extra = null   # {user, source}
static var _pending_counters := [] # [{user, target, qi}]
static var _in_counter := false
static var _counter_qi := 0
static var _actor_cache := {}
static var _class_cache := {}
static var _skill_cache := {}
static var _state_cache := {}

## 负面状态识别（咆哮解控用，与 XToji／XXuanBattle 口径一致）
static var _neg_re: RegEx = null
const NEG_BUFF_TYPES := ["减益", "异常", "控制", "破甲", "灼伤", "冰冻", "麻痹", "眩晕", "沉默", "混乱", "中毒", "流血", "减速"]


# ---- 守卫与归属 ----

static func _on(s = null) -> bool:
	if not ENABLED:
		return false
	var st = s if s != null else XState.current
	return XTianqi.active(st)


static func owns_actor(id: int) -> bool:
	return ENABLED and ACTORS.has(id)


static func own_fukong(a) -> bool:
	return ENABLED and a is XActor and int(a.actor_id) == ACTOR_FUKONG


static func own_miemiezi(a) -> bool:
	return ENABLED and a is XActor and int(a.actor_id) == ACTOR_MIEMIEZI


static func own(a) -> bool:
	return ENABLED and a is XActor and ACTORS.has(int(a.actor_id))


static func knows(a, skill_id: int) -> bool:
	return own(a) and (a as XActor).skill_ids.has(skill_id)


static func clear_cache() -> void:
	_actor_cache.clear()
	_class_cache.clear()
	_skill_cache.clear()
	_state_cache.clear()


# ---- 形态与 1.3 习得表／技能栏格数 ----

## 当前形态键：芙空 "fukong_base"｜"fukong_red"｜"fukong_alien"；咩咩子 "miemiezi_base"｜"miemiezi_king"
static func form_of(a) -> String:
	if own_fukong(a):
		var route := route_of()
		if int(a.level) >= 35 and route == "red":
			return "fukong_red"
		if int(a.level) >= 35 and route == "alien":
			return "fukong_alien"
		return "fukong_base"
	if own_miemiezi(a):
		return XTianqiMiemiezi.form_of(a)  # T650 咩咩子转发（棘王存存档字段 flags.tianqi.miemiezi.king，T647 核 P3④）
	return ""


## 芙空 35 级觉醒路线（T648，T647 核 P3④）：存在天启篇存档 flags.tianqi.fukong.route（"base"｜"red"｜"alien"），
## 不再挂对象 meta（meta 不进存档，读档后路线会丢）。老档缺这个分区或缺键一律当 "base"；西游档读不到天启篇区，恒 "base"。
## 不到 35 级自动觉醒、不做读档补觉醒；入口是铁匠升阶（T920，XTianqiFukongForge），选定后不可更换。
const SAVE_SECTION := "fukong"
const ROUTES := ["base", "red", "alien"]


## XTianqiSave 门面补缺键（老档没 route 当 "base"）
static func fill(d: Dictionary) -> void:
	if not ROUTES.has(str(d.get("route", ""))):
		d["route"] = "base"


static func route_of(s = null) -> String:
	var st = s if s != null else XState.current
	if st == null:
		return "base"
	var d = XTianqiSave.peek(st, SAVE_SECTION)
	var r := str(d.get("route", "base")) if d is Dictionary else "base"
	return r if ROUTES.has(r) else "base"


## 只给测试用：允许反复切路线。发行构建里不看这个值（_route_free）
static var test_free_route := false


static func _route_free() -> bool:
	return test_free_route and not ReleaseEntry.is_release()


## 设置芙空 35 级觉醒路线（"base"｜"red"｜"alien"）并同步技能表；只在天启篇档落盘（西游档 section 给不落盘的空表）。
## 选定后不可更换（T920）：存档里已是红光或异化时，改成别的一律拒绝，什么都不动，返回 false
static func set_fukong_route(a, route: String) -> bool:
	if not own_fukong(a):
		return false
	var norm := route if ROUTES.has(route) else "base"
	var st = XState.current
	var now := route_of(st)
	if now != "base" and norm != now and not _route_free():
		return false
	if st != null:
		var d: Dictionary = XTianqiSave.section(st, SAVE_SECTION)
		d["route"] = norm
	sync_skills(a)
	return true


## 设置咩咩子 50 级棘王进阶状态并同步技能表
static func set_miemiezi_king(a, is_king: bool) -> void:
	if not own_miemiezi(a):
		return
	XTianqiMiemiezi.set_king(is_king)  # T650 咩咩子转发：写存档字段；入口在 XTianqiMiemieziSoul.advance（T921）
	XTianqiFukongRelic.sync_skull(XState.current)  # T918 万龙头骨换图标和卡面
	sync_skills(a)


static func learn_table_for(form: String) -> Array:
	match form:
		"fukong_base": return LEARN_FUKONG_BASE
		"fukong_red": return LEARN_FUKONG_RED
		"fukong_alien": return LEARN_FUKONG_ALIEN
		"miemiezi_base": return LEARN_MIEMIEZI_BASE
		"miemiezi_king": return LEARN_MIEMIEZI_KING
	return []


## 按 1.3 习得等级表与当前形态同步角色已学专属技能（setup／level_up／level_down／change_level 调）
static func sync_skills(a) -> void:
	if not _on() or not own(a):
		return
	var form := form_of(a)
	var rows := learn_table_for(form)
	var lv := int(a.level)
	var want := {}
	for row in rows:
		if int(row.level) <= lv:
			want[int(row.skillId)] = true
	var pool := ALL_FUKONG_SKILLS if own_fukong(a) else ALL_MIEMIEZI_SKILLS
	for sid in pool:
		if not want.has(sid) and a.skill_ids.has(sid):
			a.forget_skill(sid)
	for row in rows:
		var sid := int(row.skillId)
		if int(row.level) <= lv and not a.skill_ids.has(sid):
			a.learn_skill(sid)
	if own_miemiezi(a):
		XTianqiFukongRelic.sync_skull(XState.current)  # 等级掉到 50 以下、再升回来，头骨图标和卡面跟着实战形态走


## 当前形态的主动技能 ID 列表（含替代普攻的主动 1）
static func active_skill_ids(a) -> Array:
	if not own(a):
		return []
	var out := []
	for row in learn_table_for(form_of(a)):
		if bool(row.active) and (a as XActor).skill_ids.has(int(row.skillId)):
			out.append(int(row.skillId))
	return out


## 当前形态的被动技能 ID 列表
static func passive_skill_ids(a) -> Array:
	if not own(a):
		return []
	var out := []
	for row in learn_table_for(form_of(a)):
		if not bool(row.active) and (a as XActor).skill_ids.has(int(row.skillId)):
			out.append(int(row.skillId))
	return out


## 技能栏格数上限（按 1.3 形态与等级；全部 ≤6）
static func skill_bar_cap(a) -> int:
	var form := form_of(a)
	match form:
		"fukong_base": return SKILL_BAR_CAPS.fukong_base
		"fukong_red": return SKILL_BAR_CAPS.fukong_red
		"fukong_alien": return SKILL_BAR_CAPS.fukong_alien
		"miemiezi_base": return SKILL_BAR_CAPS.miemiezi_base
		"miemiezi_king": return SKILL_BAR_CAPS.miemiezi_king_55 if int(a.level) >= 55 else SKILL_BAR_CAPS.miemiezi_king_50
	return 0


## 当前已占技能栏格数（主动 1 替代普攻不另占格，按 1.3 口径等于当前形态已学主动总数，≤ skill_bar_cap）
static func skill_bar_count(a) -> int:
	return active_skill_ids(a).size()


## XActor.attack_skill_id 挂点：主动 1 随形态替代普攻（仅天启篇）
static func attack_id(a, fallback: int) -> int:
	if not _on() or not own(a):
		return fallback
	match form_of(a):
		"fukong_base": return FK_WING_SWEEP
		"fukong_red": return FK_RED_GLIDE
		"fukong_alien": return FK_ALIEN_THRUSTS
		"miemiezi_base": return MM_FLYING_SPIKE
		"miemiezi_king": return MM_KING_SPIKE
	return fallback


# ---- XDB.rec 数据库视图（仅天启篇存档可见；西游档一律不走） ----

## 读档途中（XTextFix.begin_load）认目标档，不认当前档：冷启动读档时当前档是空的，照 _on() 会按占位模板（11 里德）建人、职业变成里德的（T937）
static func touches_actor(id: int) -> bool:
	return ENABLED and ACTORS.has(id) and XTextFix.tq_on()


## T914：两人的行走图（单人 $ 图 3×4、48×48 格）。发行空壳给 ""、图也不进包（content/tianqi/* 排除）
const WALK_DIR := "res://content/tianqi/fukong_miemiezi_walk/"
const WALK_NAMES := {ACTOR_FUKONG: "$TianqiFukong_Walk", ACTOR_MIEMIEZI: "$TianqiMiemiezi_Walk"}

## T934（D531 定稿）：两人的专属头像（144×144 单格透明 RGBA PNG；芙空_A、咩咩子_B）
## 回退／缺图兜底：FACE_ART = false 或文件缺失时 face_path 返回 ""，界面显示空圆／空框，不退回里德的脸
static var FACE_ART := true
const FACE_DIR := "res://content/tianqi/fukong_miemiezi_face/"
const FACE_NAMES := {ACTOR_FUKONG: "TianqiFukong_Face", ACTOR_MIEMIEZI: "TianqiMiemiezi_Face"}

## T684／T914／T934：两人的专属战斗侧视图（1152×768，9×6 格，每格 128×128）
## 回退／缺图兜底：BATTLER_ART = false 或文件缺失时 battler_path 返回 ""，不退回里德占位图
static var BATTLER_ART := true
const BATTLER_DIR := "res://content/tianqi/fukong_miemiezi_sv/"
const BATTLER_NAMES := {ACTOR_FUKONG: "TianqiFukong_SV", ACTOR_MIEMIEZI: "TianqiMiemiezi_SV"}


## XDB.img_path("characters", name) 问这里；不是这两张图返回 ""。不看当前档位：存档列表、更衣记录在别处也要认得名字
static func walk_path(name: String) -> String:
	if not WALK_NAMES.values().has(name):
		return ""
	var p := WALK_DIR + name + ".png"
	return p if ResourceLoader.exists(p) else ""


## XDB.img_path("faces", name) 问这里；不是这两张图、关开关或缺失时返回 ""（不退回里德的脸）
static func face_path(name: String) -> String:
	if not FACE_ART or not FACE_NAMES.values().has(name):
		return ""
	var p := FACE_DIR + name + ".png"
	return p if ResourceLoader.exists(p) else ""


## XDB.img_path("sv_actors", name) 问这里；不是这两张图、关开关或缺失时返回 ""（不退回里德占位图）
static func battler_path(name: String) -> String:
	if not BATTLER_ART or not BATTLER_NAMES.values().has(name):
		return ""
	var p := BATTLER_DIR + name + ".png"
	return p if ResourceLoader.exists(p) else ""


## 按指定档位取角色记录（开局页、冷启动读档页看天启档时不依赖 XState.current；西游档原样返回）
static func actor_rec_for(id: int, is_tianqi: bool, base: Dictionary) -> Dictionary:
	if not ENABLED or not is_tianqi or not ACTORS.has(id):
		return base
	return _build_actor_rec(id, base)


static func actor_rec(id: int, base: Dictionary) -> Dictionary:
	if not touches_actor(id):
		return base
	return _build_actor_rec(id, base)


static func _build_actor_rec(id: int, base: Dictionary) -> Dictionary:
	var cached = _actor_cache.get(id)
	if cached is Array and is_same(cached[0], base):
		return cached[1]
	var r: Dictionary = base.duplicate(true)
	r.id = id
	r._tq_fukong_k1 = true
	r.initialLevel = 1
	r.maxLevel = 99
	r.characterName = WALK_NAMES[id]
	r.characterIndex = 0
	r.faceName = FACE_NAMES[id]
	r.faceIndex = 0
	r.battlerName = BATTLER_NAMES[id]
	var nm := XTianqiPlaceholders.name_of(id)
	if id == ACTOR_FUKONG:
		r.name = nm if nm != "" else "芙空"
		r.classId = CLASS_FUKONG
		r.nickname = "银翼天空霸主"
		r.profile = "全队最快，主空间。积满龙气进入龙气活性。"
		r.note = "<Actorquality: 10>\n<ActorNote>空间系高速输出，蓄积龙气进入龙气活性。</ActorNote>\n<KyoTier:超强者>\n<Replace Attack: %d>" % FK_WING_SWEEP
	else:
		r.name = nm if nm != "" else "咩咩子"
		r.classId = CLASS_MIEMIEZI
		r.nickname = "无尽噬龙暴君"
		r.profile = "纯物理无属性暴击输出，蓄积棘刺化为黑刺与金刚棘。"
		r.note = "<Actorquality: 10>\n<ActorNote>纯物理无属性暴击输出，蓄积棘刺硬化为黑刺与金刚棘。</ActorNote>\n<KyoTier:超强者>\n<Replace Attack: %d>" % MM_FLYING_SPIKE
	r.meta = XTianqiSkills.parse_meta(r.note)
	_actor_cache[id] = [base, r]
	return r


static func has_class(id: int) -> bool:
	return ENABLED and CLASSES.has(id) and XTextFix.tq_on()  # 同 touches_actor：读档途中认目标档


static func class_rec(id: int, base_table: Array) -> Dictionary:
	if not has_class(id) or base_table.size() <= TEMPLATE_CLASS or not (base_table[TEMPLATE_CLASS] is Dictionary):
		return {}
	if not _class_cache.has(id):
		var r: Dictionary = (base_table[TEMPLATE_CLASS] as Dictionary).duplicate(true)
		r.id = id
		r._tq_fukong_k1 = true
		r.name = "彗星翼" if id == CLASS_FUKONG else "猎龙灭尽之王"
		# 回退职业曲线（天启篇期四下由 XTianqiBase 读 base_line.json placeholders["181"/"182"]）
		var p: Array = r.params
		p[0] = (p[0] as Array).map(func(v): return roundi(float(v) * 0.9))
		p[3] = (p[3] as Array).map(func(v): return roundi(float(v) * 0.9))
		p[5] = (p[5] as Array).map(func(v): return roundi(float(v) * 0.9))
		if id == CLASS_FUKONG:
			p[6] = (p[6] as Array).map(func(v): return roundi(float(v) * 1.2))
		r.learnings = []
		var rows := LEARN_FUKONG_BASE if id == CLASS_FUKONG else LEARN_MIEMIEZI_BASE
		for row in rows:
			r.learnings.append({"level": int(row.level), "skillId": int(row.skillId), "note": ""})
		_class_cache[id] = r
	return _class_cache[id]


static func has_skill(id: int) -> bool:
	return _on() and (_skill_specs().has(id) or XTianqiFukongRed.hidden_specs().has(id) or XTianqiFukongAlien.hidden_specs().has(id))  # T648 红光路 11551～11553；T649 异化路 11570～11573


## 全部技能规格＝本表＋各路线模块的隐藏内部技能（T648 起；红光路在前）
static func _all_specs() -> Dictionary:
	var d := _skill_specs()
	d.merge(XTianqiFukongRed.hidden_specs())  # T648 红光路
	d.merge(XTianqiFukongAlien.hidden_specs())  # T649 异化路
	return d


## 全部技能规格：[名称, 主动否, scope, hitType, damageType, elementId, cooldown, iconIndex, animationId, 卡面行(≤3行,每行≤35字)]
static func _skill_specs() -> Dictionary:
	return {
		# 芙空 基础（1～34 级，K1 实装，T662 定值）
		FK_WING_SWEEP: ["翼刃横扫", true, 2, 1, 1, ELEM_SPACE, 0, 64, 1, [
			"目标：敌方全体",
			"伤害：空间，攻击×2",
			"效果：龙气+1",
		]],
		FK_REVERSE_THRUST: ["逆喷射突袭", true, 1, 1, 1, ELEM_SPACE, 0, 512, 120, [
			"条件：龙气≥1｜目标：敌方单体",
			"伤害：空间，攻击×3；消耗1层龙气",
			"效果：目标空间承伤 +15%（2 回合）",
		]],
		FK_SUPERSONIC_INHALE: ["超音速吸气", true, 11, 0, 0, ELEM_NONE, INHALE_COOLDOWN, 72, 45, [
			"目标：自身｜冷却：3回合",
			"效果：龙气补满；再次行动 1 次",
		]],
		FK_DRAGON_ACTIVITY: ["龙气活性", false, 0, 0, 0, ELEM_NONE, 0, 615, 0, [
			"效果：龙气上限 3 层；满 3 层进入「龙气活性」，不足则结束",
			"龙气活性：行动速度 +20%、元素抗性 +30%、物抗 −20%",
		]],
		FK_COMET_JET: ["彗尾喷射", false, 0, 0, 0, ELEM_NONE, 0, 622, 0, [
			"效果：行动速度高于目标时，每高 10%，伤害 +5%（上限 +30%）",
			"效果：每次行动后行动速度 +5%（上限 3 层）",
		]],
		FK_RADIANT_WINGS: ["赫耀之翼", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["效果：持龙气受致命伤时保留 1 点生命（每场限 1 次）", "效果：消耗全部龙气反击攻击者，空间伤害，每层物攻 ×1"]],
		# 芙空 红光路（T648 K2 实装；T662 定值）
		FK_RED_GLIDE: ["双翼滑翔斩", true, 2, 1, 1, ELEM_SPACE, 0, 64, 1, ["目标：敌方全体", "伤害：空间，攻击×2", "效果：龙气+1；进入滞空"]],
		FK_RED_DIVE: ["高空俯冲爆破", true, 1, 1, 1, ELEM_SPACE, 0, 512, 120, ["条件：滞空｜目标：敌方单体，波及其余敌人", "伤害：主目标每段物攻 ×100%（2段），其余每个敌人物攻 ×100%", "效果：主目标为空间属性、无视目标 30% 双抗，其余为火焰属性；施放后结束滞空"]],
		FK_RED_OVERLOAD: ["龙气过载吸气", true, 11, 0, 0, ELEM_NONE, 3, 72, 45, ["目标：自身｜冷却：3回合｜代价：当前生命15%（至少留1点）", "效果：龙气补满；获得护盾（最大生命15%）", "效果：2 回合内下次伤害 +60%；仅对滑翔斩、俯冲爆破、龙闪、赤红彗星生效"]],
		FK_RED_DRAGON_FLASH: ["龙闪", true, 2, 1, 1, ELEM_FIRE, 3, 426, 697, ["条件：龙气≥1｜目标：敌方全体｜冷却：3回合", "伤害：火焰，每层龙气 1 段（物攻 ×1），无视护盾与 25% 双抗", "效果：消耗全部龙气"]],
		FK_RED_COMET_ULT: ["奥义·赤红彗星", true, 2, 1, 1, ELEM_FIRE, 5, 467, 784, ["条件：龙气·三｜目标：敌方全体｜冷却：5回合", "伤害：主目标每段物攻 ×160%（4段），其余每个敌人每段60%", "效果：选1主目标；消耗全部龙气，施放后进入滞空；焦土2回合各50%"]],
		FK_RED_ACTIVITY: ["红光活性", false, 0, 0, 0, ELEM_NONE, 0, 615, 0, ["效果：龙气 ≥3 层维持红光活性，不足则止；不再降低物抗", "红光活性：行动速度+20%、物攻+15%、暴击率+15%、爆伤+30%", "效果：活性中免疫元素异常"]],
		FK_RED_AIR_DOM: ["制空权支配", false, 0, 0, 0, ELEM_NONE, 0, 622, 0, ["效果：「滞空」：闪避 +25%、爆伤 +30%，不被反击", "效果：滞空期间受全体技能伤害 −30%", "效果：施放「高空俯冲爆破」或受控时结束滞空"]],
		FK_RED_AFTERSHOCK: ["天灾级余震", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["效果：红光活性中伤害技命中后，追加一次龙气余震（每回合限 1 次）", "龙气余震：敌方全体，火焰，物攻 ×60%"]],
		FK_RED_CRISIS: ["危机暴走", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["条件：生命首次低于 50%（每场限 1 次）", "效果：解除控制、补满龙气并立即自动施放 1 次「龙闪」", "效果：此次按 3 层结算，不耗龙气与魔法，不进冷却"]],
		FK_RED_SUPERSONIC: ["超音速引擎", false, 0, 0, 0, ELEM_NONE, 0, 622, 0, ["效果：行动速度每高于目标 10%，无视其 5% 物抗（上限 25%）", "效果：每次滞空结束后，下回合最先出手"]],
		FK_RED_IMMORTAL: ["不灭红光", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["条件：持龙气受致命伤时（每场限 1 次）", "效果：消耗全部龙气，保留1点生命，进入滞空", "效果：下次「奥义·赤红彗星」免龙气、无视冷却"]],
		# 芙空 异化路（T649 K3 实装；T662 定值）
		FK_ALIEN_THRUSTS: ["翼刃连刺", true, 1, 1, 1, ELEM_NONE, 0, 64, 1, ["目标：敌方单体", "伤害：物理，物攻 ×80%，连刺3段；脉动中连刺5段", "效果：目标侵蚀+2（已含命中自带的1层）"]],
		FK_ALIEN_BLOOD_JET: ["血色逆喷射", true, 1, 1, 1, ELEM_SPACE, 2, 512, 120, ["目标：敌方单体｜冷却：2回合｜代价：当前生命10%（至少留1点）", "伤害：空间，物攻 ×2，2 段", "目标带侵蚀：追加翼刃回旋斩（物理，攻击×2），不连锁"]],
		FK_ALIEN_PULSE_SWEEP: ["脉动爆发·横扫", true, 2, 1, 1, ELEM_NONE, 2, 64, 120, ["目标：敌方全体｜冷却：2回合", "伤害：物理，攻击×1，3 段；引爆每目标侵蚀（上限 2 层）", "效果：合计引爆 2 层及以上且本回合未再动时，再次行动 1 次"]],
		FK_ALIEN_SYMBIOSIS: ["共生吸气", true, 11, 0, 0, ELEM_NONE, 5, 72, 45, ["条件：全场侵蚀合计≥3层｜目标：自身｜冷却：5回合", "效果：吸收全场侵蚀（上限 10 层），每层获最大生命 3% 护盾", "效果：每层暴击伤害+5%（随脉动结束）；进入「脉动」（3 回合），再次行动 1 次"]],
		FK_ALIEN_PHANTOM: ["残影乱舞·绝", true, 6, 1, 1, ELEM_NONE, 5, 467, 120, ["目标：敌方随机｜冷却：5回合", "伤害：每段物攻 ×140%（8段）", "效果：每段单独暴击；伤害15%转生命；每次施放首次击败冷却−2回合"]],
		FK_ALIEN_FINALE: ["奥义·彗星终焉", true, 2, 1, 1, ELEM_SPACE, 5, 467, 784, ["条件：脉动中｜目标：敌方全体｜冷却：5回合", "伤害：主目标每段攻击×2（3段），其余每个敌人每段40%", "效果：选1主目标；每2层侵蚀追爆攻击×1（上限5次），清侵蚀停脉动"]],
		FK_ALIEN_PULSE: ["脉动", false, 0, 0, 0, ELEM_NONE, 0, 615, 0, ["脉动：由共生吸气进入，持续 3 回合（含进入当回合）", "效果：行动速度 +30%；进入时其余主动技能的剩余冷却各−1回合", "效果：脉动中多段招每段无视15%物抗"]],
		FK_ALIEN_SPREAD: ["侵蚀蔓延", false, 0, 0, 0, ELEM_NONE, 0, 622, 0, ["侵蚀：持续 3 回合（上限 5 层）；目标行动前每层受芙空物攻 ×30% 物理伤害", "带侵蚀的目标：每层受芙空伤害 +3%，芙空对其暴击率 +6%", "效果：芙空每招命中的目标侵蚀+1；带侵蚀的敌人行动后侵蚀+1"]],
		FK_ALIEN_BLOODFEED: ["以战养血", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["代价：每次行动后失去最大生命3%（至少留1点）", "效果：场上有带侵蚀的敌人时，造成伤害的15%回复生命"]],
		FK_ALIEN_ENGINE: ["超高速引擎", false, 0, 0, 0, ELEM_NONE, 0, 622, 0, ["效果：施放 3 段及以上招式后，下回合最先出手", "「脉动」期间：每回合首次施放且本回合未再动时，再次行动 1 次"]],
		FK_ALIEN_CONVERT: ["异常转化", false, 0, 0, 0, ELEM_NONE, 0, 615, 0, ["效果：每回合首次受控制、减速或其他减益时免疫此次减益", "效果：随后爆伤 +10%（上限 +30%）并令施加者侵蚀 +1"]],
		FK_ALIEN_CRIT_OVER: ["暴击溢出转化", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["效果：暴击率超过100%的部分，每1%转为爆伤+2%（上限 +30%）"]],
		FK_ALIEN_PHOENIX: ["异化不死鸟", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["条件：受到致命伤害（每场限1次）", "效果：保留1点生命，所有技能冷却清零", "效果：清除全场侵蚀（无伤害），每层回复最大生命 3%（上限 30%）"]],
		# 咩咩子 1～49 级（T650 K4 实装；T662 定值）
		MM_FLYING_SPIKE: ["飞刺重砸", true, 1, 1, 1, ELEM_NONE, 0, 64, 1, ["目标：敌方单体，飞刺溅射另 2 名敌人", "伤害：物理，物攻 ×3；溅射每个物攻 ×60%", "效果：棘刺额外+1"]],
		MM_BRUTAL_CHARGE: ["残暴冲撞", true, 1, 1, 1, ELEM_NONE, 2, 512, 120, ["目标：敌方单体｜冷却：2回合", "伤害：物理，物攻 ×2，2 段；目标物抗 −20%（2 回合）", "效果：黑刺时追加眩晕1回合，此技能爆伤+30%"]],
		MM_DRAGON_ROAR: ["噬龙咆哮", true, 11, 0, 0, ELEM_NONE, ROAR_COOLDOWN, 72, 45, ["目标：自身｜冷却：5回合｜受控时轮到自身自动施放", "效果：净化自身减益（含控制），棘刺补满并硬化为黑刺", "效果：再次行动 1 次"]],
		MM_RUINER_DIVE: ["破棘灭尽旋·天", true, 2, 1, 1, ELEM_NONE, 0, 467, 784, ["条件：黑刺｜目标：敌方全体", "伤害：主目标每段物攻 ×80%（4段），其余每个敌人每段40%", "效果：随机射出 5 根黑刺，每根物攻 ×0.8；施放后清空棘刺，进入「软化」"]],
		MM_REGEN_SPIKE: ["再生之刺", false, 0, 0, 0, ELEM_NONE, 0, 615, 0, ["效果：主动攻击命中或受击后棘刺+1（受击每回合限 1 次），上限5层", "白刺（未满5层）：每层暴击率+5%、暴击伤害+10%", "黑刺（5 层）：加成 ×2，无视 25% 物抗；单次承伤超最大生命 30% 时碎裂 1 层"]],
		MM_SOFTEN_COST: ["软化代价", false, 0, 0, 0, ELEM_NONE, 0, 622, 0, ["效果：黑刺碎裂或施放「破棘灭尽旋·天」后进入软化", "软化：物抗 −20%、行动速度 +30%；重凝黑刺时结束（上限 2 回合）"]],
		MM_DRAGON_FRENZY: ["噬龙狂热", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["效果：目标生命低于 50% 时，伤害 +15%", "效果：击倒敌人或破盾时回复 10 TP（每回合限 1 次）", "效果：同时追击「飞刺重砸」（物攻 ×1，溅射另 2 敌各 ×0.1）"]],
		MM_DRAGON_PRESSURE: ["噬龙威压", false, 0, 0, 0, ELEM_NONE, 0, 615, 0, ["效果：开战自带2层棘刺", "效果：攻击有护盾或增益的敌人时，额外无视15%物抗"]],
		MM_DESPERATE_REGEN: ["绝境再生", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["效果：软化期间获得的棘刺 ×2"]],
		# 咩咩子 50 级棘王（T650 K4 实装；T662 定值）
		MM_KING_SPIKE: ["金刚飞刺砸", true, 1, 1, 1, ELEM_NONE, 0, 64, 1, ["目标：敌方单体，飞刺溅射另 2 名敌人", "伤害：物理，物攻 ×3；溅射每个物攻 ×60%", "尖刺领域：2回合内，敌方每次行动前裂伤+1"]],
		MM_KING_CHARGE: ["裂地冲撞", true, 1, 1, 1, ELEM_NONE, 2, 512, 120, ["目标：敌方单体｜冷却：2回合", "伤害：物理，物攻 ×2，2 段，此技能爆伤+30%", "效果：物抗 −20%（2回合）、眩晕1回合；再引爆目标2层裂伤"]],
		MM_THORN_ROAR: ["棘王咆哮", true, 11, 0, 0, ELEM_NONE, ROAR_COOLDOWN, 72, 45, ["目标：自身与敌方全体｜冷却：5回合｜受控时轮到自身自动施放", "效果：净化自身减益，金刚棘补满，再次行动 1 次；2回合内免疫控制", "效果：2回合内伤害的20%回复生命；敌方全体畏缩（攻击−15%）2回合"]],
		MM_KING_DIVE: ["破棘灭尽旋·极", true, 2, 1, 1, ELEM_NONE, 5, 467, 784, ["目标：敌方全体｜冷却：5回合", "伤害：主目标每段物攻 ×80%（4段），其余每个敌人每段40%", "效果：此技能不消耗金刚棘；随机射出 5 根飞刺，每根物攻 ×0.8；引爆全场「裂伤」，每层造成物攻 ×0.8；每引爆 1 层回复最大生命 2%，上限 30%"]],
		MM_KING_SLASH: ["金刚崩裂·连斩", true, 1, 1, 1, ELEM_NONE, 3, 426, 120, ["条件：金刚棘≥1｜目标：敌方单体，飞刺打敌方全体｜冷却：3回合", "伤害：物理，攻击×1，打5段；主目标裂伤叠满，其余敌人+2", "剥落 1 层金刚棘：飞刺攻击敌方全体（物攻 ×1，无视 50% 物抗）"]],
		MM_KING_NEEDLES: ["棘钉连射", true, 1, 1, 1, ELEM_NONE, 3, 512, 120, ["条件：金刚棘≥2，剥落2层｜目标：敌方单体｜冷却：3回合", "伤害：每段物攻 ×80%（6段），每层裂伤此技能伤害+6%", "效果：目标生命≤50%且本回合未再动，再动1次"]],
		MM_KING_IMMORTAL: ["不灭金刚棘", false, 0, 0, 0, ELEM_NONE, 0, 615, 0, ["金刚棘：开战满5层，不可被击碎，仅自身招式可剥落", "每层暴击率+10%、暴击伤害+20%；任意层数均无视目标 25% 物抗", "效果：每次出手对每个命中的目标附加1层裂伤"]],
		MM_KING_COUNTER: ["剥落反击", false, 0, 0, 0, ELEM_NONE, 0, 622, 0, ["效果：受击时反击攻击者 1 次飞刺（每回合限 2 次）", "效果：反击为物理伤害（物攻 ×0.6），附 1 层「裂伤」", "效果：反击不消耗金刚棘；每回合开始金刚棘 +1"]],
		MM_KING_FRENZY: ["噬龙狂热·强化", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["效果：目标生命低于 50% 时，伤害 +15%", "效果：击败敌人（含裂伤）或破盾时，回复 10 TP（每回合限 1 次）", "效果：同时追击「金刚飞刺砸」（物攻 ×1，溅射另 2 敌各 ×0.1）；连斩冷却 −1 回合"]],
		MM_KING_BERSERK: ["嗜血狂战", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["效果：全场每有 1 层「裂伤」，爆伤 +2%、伤害 1% 回复生命", "效果：上限 15 层（即爆伤 +30%、吸血 15%）"]],
		MM_KING_APEX: ["生态霸主", false, 0, 0, 0, ELEM_NONE, 0, 881, 0, ["效果：生命每损失 10%，物攻、行动速度各 +3%（上限 +30%）", "效果：受致命伤时保留 1 点生命并解控（每场限 1 次）", "效果：同时反击「金刚飞刺砸」（物攻 ×1，溅射另 2 敌各 ×0.1）"]],
		# 内部反击技能（隐藏，不入技能栏）
		FK_RADIANT_COUNTER: ["赫耀之翼·反击", true, 1, 1, 1, ELEM_SPACE, 0, 881, 120, [
			"目标：敌方单体",
			"伤害：空间，每层消耗龙气攻击×1",
		]],
	}.merged(XTianqiMiemiezi.skill_specs(), true)  # T650 咩咩子转发：内部隐藏技能 11560～11562


## 卡面行拆成一项一条（「｜」隔开的条件、代价各归各条）。目标和冷却不进备注：说明牌会丢掉备注里的「目标：」行，冷却面板照实际值写
static func card_parts(rows: Array) -> Array:
	var out := []
	for row in rows:
		for seg in str(row).split("｜", false):
			if not (seg.begins_with("目标：") or seg.begins_with("冷却：")):
				out.append(seg)
	return out


## 抬头标签（单体／全体／单体＋溅射／自身＋全体）或别的行已经说全的目标
const TARGET_PLAIN := ["敌方单体", "敌方全体", "敌方随机", "自身", "自己", "敌方单体，波及其余敌人", "自身与敌方全体", "自己与敌方全体", "敌方单体，飞刺打敌方全体"]


## 目标里抬头标签说不全的那些（溅到几个、连自己带敌人），面板单列「目标」一行；光写范围的不重复
static func target_notes(rows: Array) -> Array:
	var out := []
	for row in rows:
		for seg in str(row).split("｜", false):
			if seg.begins_with("目标：") and not seg.trim_prefix("目标：") in TARGET_PLAIN:
				out.append(seg.trim_prefix("目标："))
	return out


static func skill_rec(id: int, base_table: Array) -> Dictionary:
	if not has_skill(id):
		return {}
	if not _skill_cache.has(id):
		var sp: Array = _all_specs()[id]
		var is_active: bool = bool(sp[1])
		var tmpl := TEMPLATE_SKILL if is_active else TEMPLATE_PASSIVE
		if base_table.size() <= tmpl or not (base_table[tmpl] is Dictionary):
			return {}
		var r: Dictionary = (base_table[tmpl] as Dictionary).duplicate(true)
		r.id = id
		r._tq_fukong_k1 = true
		r.name = str(sp[0])
		r.stypeId = 1 if is_active else 4
		r.scope = int(sp[2])
		r.hitType = int(sp[3])
		r.iconIndex = int(sp[7])
		r.animationId = int(sp[8])
		r.mpCost = 0
		r.tpCost = 0
		r.tpGain = 0
		r.repeats = 1
		r.effects = []
		r.damage.type = int(sp[4])
		r.damage.elementId = int(sp[5])
		r.damage.critical = int(sp[4]) == 1
		r.damage.variance = 0
		r.damage.erase("formulaIssue")
		if is_active and int(sp[4]) == 1:
			r.damage.formula = "XTianqiFukong(a,b,%d)" % id
			r.damage.formulaGd = r.damage.formula
			r.damage.formulaProgram = {"version": 1, "status": "module", "module": MODULE}
		else:
			r.damage.formula = "0"
			r.damage.formulaGd = "0"
			r.damage.formulaProgram = {"version": 1, "status": "pure", "steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 0.0}}], "result": "completion"}
		var lines := []
		if is_active:
			lines.append("<quality:13>")
			lines.append("<ici:9>")
			if id == FK_RADIANT_COUNTER or XTianqiFukongRed.hidden_specs().has(id) or XTianqiFukongAlien.hidden_specs().has(id):  # T648 红光路／T649 异化路隐藏内部技能
				lines.append("<Hide in Battle>")
			if int(sp[6]) > 0:
				lines.append("<Cooldown: %d>" % int(sp[6]))
			var mp_pct := int(MP_COST_PCT.get(id, 0))
			if mp_pct > 0:
				lines.append("<MP Cost: %d%%>" % mp_pct)
		else:
			lines.append("<quality:13>")
			lines.append("<ici:13>")
			lines.append("<Hide in Battle>")
			lines.append("<Max Mastery Level: 0>")
			lines.append("<No Damage Mastery Effect>")
		lines.append("<HelpWidth: 520>")
		r._tq_target = target_notes(sp[9])
		var parts := card_parts(sp[9])
		parts.reverse()  # 同一位置的 <pos=APs> 后插的排在前面：倒着写，面板才照表里的先后
		for card_line in parts:
			lines.append("<pos=APs text=%s size=18 color=rgba(255,255,255,1) line=false align=0>" % str(card_line))
		r.note = "\n".join(lines)
		r.description = ""  # 和别的天启篇招一样不带旧式说明：面板只从备注取，留着就是上下两份
		r.meta = XTianqiSkills.parse_meta(r.note)
		r.erase("yep")
		XTianqiFukongRed.patch_skill(id, r)  # T662 红光路转发：俯冲 2 段、龙闪按层分段、奥义 4 段
		XTianqiFukongAlien.patch_skill(id, r)  # T649／T662 异化路转发：连刺／横扫 3 段、逆喷射 2 段、残影乱舞随机 8 段、奥义 3 段、隐藏技能
		XTianqiMiemiezi.patch_skill(id, r)  # T650／T662 咩咩子转发：冲撞 2 段、破棘灭尽旋 4 段、连斩 5 段、棘钉 6 段、隐藏技能
		_skill_cache[id] = r
	return _skill_cache[id]


static func has_state(id: int) -> bool:
	return _on() and (STATE_IDS.has(id) or XTianqiFukongRed.STATE_IDS.has(id) or XTianqiFukongAlien.owns_state(id) or XTianqiMiemiezi.owns_state(id))  # T648 红光路；T649 异化路 11530～11535；T650 咩咩子转发


static func state_rec(id: int, base_table: Array) -> Dictionary:
	if XTianqiFukongRed.STATE_IDS.has(id):  # T648 红光路
		if not has_state(id) or base_table.size() <= TEMPLATE_STATE or not (base_table[TEMPLATE_STATE] is Dictionary):
			return {}
		if not _state_cache.has(id):
			_state_cache[id] = XTianqiFukongRed.state_rec(id, base_table)  # 同 K1 状态进 _state_cache（clear_cache 清）
		return _state_cache[id]
	if XTianqiFukongAlien.owns_state(id):  # T649 异化路（状态 11530～11535，进 _state_cache）
		if not has_state(id) or base_table.size() <= TEMPLATE_STATE or not (base_table[TEMPLATE_STATE] is Dictionary):
			return {}
		if not _state_cache.has(id):
			_state_cache[id] = XTianqiFukongAlien.state_rec(id, base_table)
		return _state_cache[id]
	if XTianqiMiemiezi.owns_state(id):
		return XTianqiMiemiezi.state_rec(id, base_table) if has_state(id) else {}  # T650 咩咩子转发（状态 11520～11529、11600～11629）
	if not has_state(id) or base_table.size() <= TEMPLATE_STATE or not (base_table[TEMPLATE_STATE] is Dictionary):
		return {}
	if not _state_cache.has(id):
		var r: Dictionary = (base_table[TEMPLATE_STATE] as Dictionary).duplicate(true)
		r.id = id
		r._tq_fukong_k1 = true
		r.removeAtBattleEnd = true
		r.restriction = 0
		r.traits = []
		r.autoRemovalTiming = 0
		r.minTurns = 0
		r.maxTurns = 0
		var buff_type := "祝福"
		var desc := ""
		match id:
			ST_QI_1:
				r.name = "龙气·一"
				r.iconIndex = 512
				desc = "龙气1层（满3层进入龙气活性）。"
			ST_QI_2:
				r.name = "龙气·二"
				r.iconIndex = 512
				desc = "龙气2层（满3层进入龙气活性）。"
			ST_QI_3:
				r.name = "龙气·三"
				r.iconIndex = 512
				desc = "龙气3层（已满）。"
			ST_QI_ACTIVE:
				r.name = "龙气活性"
				r.iconIndex = 615
				desc = "行动速度 +20%、元素抗性 +30%、物抗 −20%；龙气不足 3 层即结束。"
				r.traits = [
					{"code": XBattler.TRAIT_PARAM, "dataId": 6, "value": ACTIVE_AGI_RATE},
					{"code": XBattler.TRAIT_PARAM, "dataId": 3, "value": ACTIVE_DEF_RATE},
				]
				for e in ALL_ELEMENT_IDS:
					r.traits.append({"code": XBattler.TRAIT_ELEMENT_RATE, "dataId": e, "value": ACTIVE_ELEM_RATE})
			ST_SPACE_VULN:
				r.name = "空间易伤"
				r.iconIndex = 706
				buff_type = "减益"
				r.autoRemovalTiming = 2
				r.minTurns = SPACE_VULN_TURNS
				r.maxTurns = SPACE_VULN_TURNS
				desc = "空间承伤 +15%（2 回合）。"
		r.note = "<BuffType:%s>\n<StateNote>%s</StateNote>" % [buff_type, desc]
		r.meta = XTianqiSkills.parse_meta(r.note)
		r.erase("yep")
		_state_cache[id] = r
	return _state_cache[id]


# ---- 主副分算（T662：复用 XTianqiSkills.splits／_is_sub／sub_ratio）与公式（XFormulaExecution 分派） ----

static func sub_coef_of(id: int) -> float:
	if not _on():
		return 0.0
	var s := XTianqiFukongRed.sub_coef_of(id)
	if s > 0.0:
		return s
	s = XTianqiFukongAlien.sub_coef_of(id)
	if s > 0.0:
		return s
	return XTianqiMiemiezi.sub_coef_of(id)


static func main_coef_of(id: int) -> float:
	if not _on():
		return 0.0
	var c := XTianqiFukongRed.main_coef_of(id)
	if c > 0.0:
		return c
	c = XTianqiFukongAlien.main_coef_of(id)
	if c > 0.0:
		return c
	return XTianqiMiemiezi.main_coef_of(id)


static func sub_ratio(id: int) -> float:
	var s := sub_coef_of(id)
	var c := main_coef_of(id)
	if s <= 0.0 or c <= 0.0:
		return 1.0
	return s / c


static func splits(skill) -> bool:
	if not _on() or not (skill is Dictionary) or not skill.has("stypeId") or int(skill.get("scope", 0)) != 2:
		return false
	if not str(skill.get("damage", {}).get("formula", "")).begins_with("XTianqiFukong("):
		return false
	return sub_coef_of(int(skill.get("id", 0))) > 0.0


static func formula(a, b, item: Dictionary) -> float:
	var id := int(item.get("id", 0))
	if XTianqiFukongRed.owns_formula(id):  # T648 红光路
		return XTianqiFukongRed.formula(a, b, item)
	if XTianqiFukongAlien.owns_formula(id):  # T649 异化路
		return XTianqiFukongAlien.formula(a, b, item)
	if XTianqiMiemiezi.owns_skill(id):
		return XTianqiMiemiezi.formula(a, b, item)  # T650 咩咩子转发
	var scale := XTianqiSkills.level_scale(a)
	var atk := float(a.atk) if a != null else 0.0
	match id:
		FK_WING_SWEEP:
			return maxf(0.0, atk * COEF_WING_SWEEP * scale)
		FK_REVERSE_THRUST:
			return maxf(0.0, atk * COEF_REVERSE_THRUST * scale)
		FK_RADIANT_COUNTER:
			var stacks := maxi(1, _counter_qi) if _in_counter else maxi(1, qi(a))
			return maxf(0.0, atk * (COEF_RADIANT_COUNTER * float(stacks)) * scale)
		# K1 异化占位系数（XTianqiFukongAlien.ENABLED＝false 回退时保底不归零，T662 同步定值）
		FK_ALIEN_THRUSTS:
			return maxf(0.0, atk * 0.8 * scale)
		FK_ALIEN_BLOOD_JET:
			return maxf(0.0, atk * 2.0 * scale)
		FK_ALIEN_PULSE_SWEEP:
			return maxf(0.0, atk * 1.0 * scale)
		FK_ALIEN_PHANTOM:
			return maxf(0.0, atk * 1.4 * scale)
		FK_ALIEN_FINALE:
			return maxf(0.0, atk * (0.4 if XTianqiSkills.is_sub_target(a, b, item) else 2.0) * scale)
	return 0.0


# ---- 龙气资源（0～3）与状态栏 ----

static func _text(text: String) -> Dictionary:
	return {"type": "battle_text", "text": text}


static func temp(a) -> Dictionary:
	if not _temp.has(a):
		_temp[a] = {"qi": 0, "comet_stacks": 0, "radiant_used": false, "extra_turn": -1}
	return _temp[a]


static func qi(a) -> int:
	return int(temp(a).qi) if own_fukong(a) else 0


static func comet_stacks(a) -> int:
	return int(temp(a).comet_stacks) if own_fukong(a) else 0


static func set_qi(logic, a, value: int) -> void:
	if not own_fukong(a):
		return
	var d := temp(a)
	d.qi = clampi(value, 0, QI_MAX)
	_sync_qi_states(logic, a)


static func add_qi(logic, a, delta: int) -> void:
	set_qi(logic, a, qi(a) + delta)


static func _sync_qi_states(logic, a) -> void:
	if logic == null or not own_fukong(a):
		return
	if XTianqiFukongAlien.is_alien(a):  # T649 异化路不再使用龙气
		for st_id in [ST_QI_1, ST_QI_2, ST_QI_3, ST_QI_ACTIVE]:
			if a.state_ids.has(st_id):
				logic._state_remove(a, st_id)
		return
	var cur := qi(a)
	var want_qi_id := (ST_QI_1 + cur - 1) if (cur > 0 and a.is_alive()) else 0
	for st_id in [ST_QI_1, ST_QI_2, ST_QI_3]:
		if st_id != want_qi_id and a.state_ids.has(st_id):
			logic._state_remove(a, st_id)
	if want_qi_id > 0 and not a.state_ids.has(want_qi_id):
		logic._state_add(a, want_qi_id)
	var want_active: bool = cur >= QI_MAX and a.is_alive() and knows(a, FK_DRAGON_ACTIVITY)
	if want_active:
		if not a.state_ids.has(ST_QI_ACTIVE):
			logic._state_add(a, ST_QI_ACTIVE)
	elif a.state_ids.has(ST_QI_ACTIVE):
		logic._state_remove(a, ST_QI_ACTIVE)
	XTianqiFukongRed.sync_active(logic, a, cur)  # T648 红光路：满 3 层挂红光活性
	a.param_mark_dirty()
	a.param_refresh()


static func _clear_unit(logic, a) -> void:
	_temp.erase(a)
	if logic != null and a != null:
		for st_id in [ST_QI_1, ST_QI_2, ST_QI_3, ST_QI_ACTIVE]:
			if a.state_ids.has(st_id):
				logic._state_remove(a, st_id)
		XTianqiFukongRed.clear_unit(logic, a)  # T648 红光路
		XTianqiFukongAlien.clear_unit(logic, a)  # T649 异化路
		a.param_mark_dirty()
		a.param_refresh()


# ---- 战斗生命周期 ----

static func start_battle(logic) -> void:
	_temp.clear()
	_opened.clear()
	_queued_extra = null
	_pending_counters.clear()
	_in_counter = false
	_counter_qi = 0
	XTianqiFukongRed.start_battle()  # T648 红光路
	XTianqiFukongAlien.start_battle(logic)  # T649 异化路
	if logic == null:
		return
	if logic.has_meta(META_NEXT_FIRST):
		logic.remove_meta(META_NEXT_FIRST)
	if not _on(logic.state):
		return
	for a in logic.actors:
		if own_fukong(a):
			_clear_unit(logic, a)
			temp(a).qi = mini(QI_MAX, XTianqiFukongRelic.start_qi(a))  # T918 天赫龙核；状态栏在 start_states 补挂
	XTianqiMiemiezi.start_battle(logic)  # T650 咩咩子转发
	for a in logic.actors:
		if own(a):
			_opened[int(a.actor_id)] = true


## 本场拿过开战层数的人（角色号）：换下再换上、倒下复活都不再给
static var _opened := {}


## 助力位换上场（battle_logic._tianqi_enter，T918 复核 P2-2）：开战时没在场上的，第一次上场补一份开战层数
static func entered(logic, a) -> void:
	if logic == null or not _on(logic.state) or not own(a) or _opened.has(int(a.actor_id)):
		return
	_opened[int(a.actor_id)] = true
	if own_fukong(a):
		set_qi(logic, a, mini(QI_MAX, XTianqiFukongRelic.start_qi(a)))
	else:
		XTianqiMiemiezi.give_start(logic, a)


## 开战移除 removeAtBattleEnd 状态之后（battle_logic.setup）：补挂开战龙气的状态栏（T918 天赫龙核）
static func start_states(logic) -> void:
	if logic == null or not _on(logic.state):
		return
	for a in logic.actors:
		if own_fukong(a) and qi(a) > 0:
			_sync_qi_states(logic, a)


static func end_battle(logic) -> void:
	if logic != null:
		if logic.has_meta(META_NEXT_FIRST):
			logic.remove_meta(META_NEXT_FIRST)
		for a in logic.actors:
			if own_fukong(a):
				_clear_unit(logic, a)
	XTianqiFukongAlien.end_battle(logic)  # T649 异化路
	XTianqiMiemiezi.end_battle(logic)  # T650 咩咩子转发
	_temp.clear()
	_queued_extra = null
	_pending_counters.clear()
	_in_counter = false
	_counter_qi = 0
	XTianqiFukongRed.end_battle()  # T648 红光路


static func on_death(b) -> void:
	XTianqiFukongRed.on_death(b)  # T648 红光路：清本次出招上下文（每场 1 次的记录保留）
	XTianqiFukongAlien.on_death(b)  # T649 异化路：清敌方侵蚀与芙空上下文（不死鸟每场 1 次保留）
	XTianqiMiemiezi.on_death(b)  # T650 咩咩子转发
	if own(b) and _temp.has(b):
		var d: Dictionary = _temp[b]
		d.qi = 0
		d.comet_stacks = 0
		b.param_mark_dirty()


# ---- 5.3 挂点 2（含小A 复核 P2-6 细节 1）：下回合最先出手 ----
## 本回合触发当下：登记到 target_turn = turn + 1，并立刻调 logic._shift(..., false) 前移 next_order，
## 保证 OTB 下回合行动条预告准确；下回合交接（start_turn）时再按当前速度降序置顶 current_order，只管下一回合。

static func _next_first_map(logic) -> Dictionary:
	if not logic.has_meta(META_NEXT_FIRST):
		logic.set_meta(META_NEXT_FIRST, {})
	return logic.get_meta(META_NEXT_FIRST)


static func _sort_by_speed_desc(list: Array, ref_order: Array) -> Array:
	var keyed := []
	for i in range(list.size()):
		var b = list[i]
		var idx := ref_order.find(b)
		keyed.append([float(b.agi), idx if idx >= 0 else 9999 + i, b])
	keyed.sort_custom(func(x, y): return float(x[0]) > float(y[0]) or (is_equal_approx(float(x[0]), float(y[0])) and int(x[1]) < int(y[1])))
	return keyed.map(func(k): return k[2])


static func mark_next_turn_first(logic, u) -> void:
	if logic == null or u == null or not _on(logic.state) or not u.is_alive():
		return
	var target_turn := int(logic.turn) + 1
	var m := _next_first_map(logic)
	var list: Array = m.get(target_turn, [])
	if not list.has(u):
		list.append(u)
		m[target_turn] = list
	# P2-6 细节 1：触发当下同步前移 next_order（调 _shift），多人时按速度降序排在最前
	var alive_marked := list.filter(func(b): return b != null and b.is_alive() and logic.next_order.has(b))
	var ordered := _sort_by_speed_desc(alive_marked, logic.next_order)
	var span := maxi(1, logic.next_order.size())
	for i in range(ordered.size() - 1, -1, -1):
		logic._shift(ordered[i], span, false)


## 回合开始、_make_action_orders 之后调用：兑现本回合的「下回合最先出手」并清除，不影响再下一回合
static func start_turn(logic) -> void:
	XTianqiFukongAlien.start_turn(logic)  # T649 异化路转发：脉动／侵蚀到期
	XTianqiMiemiezi.start_turn(logic)  # T650 咩咩子转发：金刚棘长回、软化／领域／裂伤到期
	if logic == null or not _on(logic.state) or not logic.has_meta(META_NEXT_FIRST):
		return
	var m := _next_first_map(logic)
	var t := int(logic.turn)
	# 清理已过期的旧回合键
	for k in m.keys():
		if int(k) < t:
			m.erase(k)
	if not m.has(t):
		return
	var list: Array = m[t]
	m.erase(t)
	var alive_marked := list.filter(func(b): return b != null and b.is_alive() and logic.current_order.has(b))
	if alive_marked.is_empty():
		return
	var ordered := _sort_by_speed_desc(alive_marked, logic.current_order)
	var front := []
	for b in ordered:
		var count: int = logic.current_order.count(b)
		while logic.current_order.has(b):
			logic.current_order.erase(b)
		for _j in range(count):
			front.append(b)
	for i in range(front.size() - 1, -1, -1):
		logic.current_order.push_front(front[i])


# ---- 5.3 挂点 3（含小A 复核 P2-6 细节 2 三步闭环）：被控时轮到自己自动放出咆哮 ----
## ① _clear_unable 保留行动位（keep_controlled_order）；
## ② _command／run_turn／decide 截获受控且咆哮可用的咩咩子（auto_roar_command）；
## ③ act 放行该次自动咆哮（is_auto_roar），begin 解控（含清元素停手标记），finish 进再动交还玩家。

static func _is_controlled(logic, u) -> bool:
	if logic == null or u == null or not u.is_alive():
		return false
	return not logic.can_move(u) or XTianqiElementEffects.pending_skip(logic, u) or XConfusion.confused(u)


static func auto_roar_skill(logic, u) -> Dictionary:
	if logic == null or u == null or not _on(logic.state) or not own_miemiezi(u) or not u.is_alive():
		return {}
	if not _is_controlled(logic, u):
		return {}
	var roar_id := MM_THORN_ROAR if knows(u, MM_THORN_ROAR) else (MM_DRAGON_ROAR if knows(u, MM_DRAGON_ROAR) else 0)
	if roar_id == 0:
		return {}
	if u.cooldown_left(roar_id) > 0:
		return {}
	var sk := XDB.rec("Skills", roar_id)
	if sk.is_empty():
		return {}
	var cost: Dictionary = logic.skill_cost(u, sk)
	if float(u.mp) < float(cost.mp) or float(u.tp) < float(cost.tp):
		return {}
	return sk


## 步骤 ①：battle_logic._clear_unable 问，保留受控但可自动放咆哮的咩咩子行动位
static func keep_controlled_order(logic, b) -> bool:
	return not auto_roar_skill(logic, b).is_empty()


## 步骤 ②：battle_scene._command 与 battle_logic.run_turn／decide 问，返回 [咆哮技能, u] 或 []
static func auto_roar_command(logic, u) -> Array:
	var sk := auto_roar_skill(logic, u)
	return [sk, u] if not sk.is_empty() else []


## 步骤 ③：battle_logic.act 问，放行本次自动咆哮，不被 can_move／take_skip 跳过
static func is_auto_roar(logic, u, skill) -> bool:
	if not (skill is Dictionary) or skill.is_empty():
		return false
	var id := int(skill.get("id", 0))
	if not (id == MM_DRAGON_ROAR or id == MM_THORN_ROAR):
		return false
	var sk := auto_roar_skill(logic, u)
	return not sk.is_empty() and int(sk.get("id", 0)) == id


static func _is_negative_state(id: int) -> bool:
	if XTianqiElementEffects.STOP_STATES.has(id):
		return true
	var st := XDB.rec("States", id)
	if st.is_empty():
		return false
	if XSideStatus.unified():
		return XSideStatus.debuff_tab(st)  # T1020 返修 1：启封统一分类
	if int(st.get("restriction", 0)) >= 1:
		return true
	var bt := str(st.get("meta", {}).get("BuffType", "")).strip_edges()
	if NEG_BUFF_TYPES.has(bt):
		return true
	if _neg_re == null:
		_neg_re = RegEx.create_from_string("中毒|毒|灼|诅咒|封印|眩晕|麻痹|虚弱|减速|沉默|睡眠|冻结|冰冻|混乱|流血|失效|畏缩|易伤")
	return _neg_re.search(str(st.get("name", ""))) != null


static func _cleanse_negative_states(logic, u) -> void:
	if logic == null or u == null:
		return
	for sid in u.state_ids.duplicate():
		if int(sid) != 1 and _is_negative_state(int(sid)):
			logic._state_remove(u, int(sid))


# ---- 技能可用条件、速度倍率、伤害钩子 ----

static func meets(a, skill: Dictionary) -> bool:
	if not _on() or not own(a):
		return true
	var id := int(skill.get("id", 0))
	if id == FK_REVERSE_THRUST:
		return qi(a) >= 1
	if XTianqiFukongRed.owns_formula(id):  # T648 红光路：俯冲要滞空、龙闪要龙气≥1、奥义要龙气·三（不灭红光送的那发免）
		return XTianqiFukongRed.meets(a, id)
	if XTianqiFukongAlien.owns_formula(id):  # T649 异化路：共生吸气要全场侵蚀≥3、奥义要脉动中
		return XTianqiFukongAlien.meets(a, id)
	if own_miemiezi(a):
		return XTianqiMiemiezi.meets(a, skill)  # T650 咩咩子转发
	return true


## XActor.param_rate 挂点：彗尾喷射每次行动后速度 +5%，最多叠 3 次（+15%）
static func param_rate(a, i: int) -> float:
	if own_miemiezi(a):
		return XTianqiMiemiezi.param_rate(a, i)  # T650 咩咩子转发：生态霸主
	if i != 6 or not _on() or not own_fukong(a) or not knows(a, FK_COMET_JET):
		return 1.0
	var stacks := clampi(comet_stacks(a), 0, COMET_ACTION_CAP)
	return 1.0 + COMET_ACTION_SPD * float(stacks) if stacks > 0 else 1.0


## 伤害钩子（XTianqiModules.damage_ops 汇总，归 module.tianqi_modules 预算内允许项）：
## 1) 彗尾喷射：芙空速度高于目标时，每高 10% 伤害 +5%，最多 +30%；
## 2) 5.3 挂点 9：目标带 ST_SPACE_VULN 且本次攻击含空间属性（13）时，承伤 ×1.15（走承伤一侧，不走抗性）。
static func damage_ops(item: Dictionary, a, b) -> Array:
	if not _on() or a == null or b == null:
		return []
	var dtype := int(item.get("damage", {}).get("type", 0))
	if not (dtype in [1, 5]):
		return []
	var ops := XTianqiFukongRed.damage_ops(item, a, b)  # T648 红光路：活性／滞空爆伤、无视防御（合计≤50%）、过载增伤、滞空受全体招 −30%
	ops.append_array(XTianqiFukongAlien.damage_ops(item, a, b))  # T649 异化路：侵蚀增伤、脉动多段无视防御、暴伤（吸气／异常转化／暴击溢出）
	if own_fukong(a) and knows(a, FK_COMET_JET):
		var sa := float(a.agi)
		var sb := float(b.agi)
		if sa > sb:
			var steps := COMET_MAX_STEPS
			if sb > 0.0:
				steps = mini(COMET_MAX_STEPS, int(floorf(((sa - sb) / sb) / COMET_SPD_STEP + 1e-6)))
			if steps > 0:
				ops.append({"op": "mul", "field": "finalMultiplier", "value": 1.0 + COMET_DMG_PER_STEP * float(steps)})
	if b.state_ids.has(ST_SPACE_VULN):
		var es := XDamage.action_elements(item, a)
		if es.any(func(e): return XTianqiElements.map_element_id(int(e)) == ELEM_SPACE):
			ops.append({"op": "mul", "field": "incomingMultiplier", "value": 1.0 + SPACE_VULN_RATE})
	ops.append_array(XTianqiMiemiezi.damage_ops(item, a, b))  # T650 咩咩子转发：棘刺暴伤、无视防御、狂热、棘钉
	return ops


# ---- 战斗动作结算（begin／after_apply／hp_damage／finish／queue_again） ----

static func begin(logic, u, skill: Dictionary) -> Array:
	if logic == null or not _on(logic.state) or XBattleLogic.is_item(skill) or skill.is_empty():
		return []
	var id := int(skill.get("id", 0))
	XTianqiFukongRed.begin(logic, u, id)  # T648 红光路：记出招那一刻的活性、吃过载增伤
	XTianqiFukongAlien.begin(logic, u, skill)  # T649 异化路：拍侵蚀快照、血色逆喷射自扣血
	XTianqiMiemiezi.begin(logic, u, skill)  # T650 咩咩子转发：开施放帧
	if own_miemiezi(u) and (id == MM_DRAGON_ROAR or id == MM_THORN_ROAR):
		_cleanse_negative_states(logic, u)
		return [_text("%s发出咆哮，净化了身上的减益！" % u.display_name())]
	return []


static func after_apply(logic, u, skill: Dictionary, t, r: Dictionary) -> void:
	if logic == null or not _on(logic.state) or XBattleLogic.is_item(skill) or skill.is_empty():
		return
	XTianqiFukongRed.after_apply(u, skill, t, r)  # T648 红光路：记这一招命中过敌人（余震条件）
	XTianqiFukongAlien.after_apply(logic, u, skill, t, r)  # T649 异化路：首段挂侵蚀、吸血、不死鸟回血
	XTianqiMiemiezi.after_apply(logic, u, skill, t, r)  # T650 咩咩子转发：记命中、受击长刺、反击、吸血
	if not own_fukong(u) or int(skill.get("id", 0)) != FK_REVERSE_THRUST:
		return
	if t == null or not t.is_alive() or bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	if XTianqiCombat.foe_lands(logic, u, t, ST_SPACE_VULN):
		logic._state_add(t, ST_SPACE_VULN)


## 赫耀之翼（18 级被动）：每场 1 次，有龙气时受致命伤害 → 消耗全部龙气，保留 1 点生命，并预约反击攻击者
static func hp_damage(logic, u, t, value: float) -> float:
	if logic == null or not _on(logic.state) or value <= 0.0:
		return value
	value = XTianqiFukongRed.hp_damage(logic, u, t, value)  # T648 红光路：不灭红光（红光路不会赫耀之翼，两条免死互斥）
	value = XTianqiFukongAlien.hp_damage(logic, u, t, value)  # T649 异化路：异化不死鸟（与不灭红光／赫耀之翼互斥）
	if own_miemiezi(t):
		return XTianqiMiemiezi.hp_damage(logic, u, t, value)  # T650 咩咩子转发：黑刺碎层、生态霸主免死
	if not own_fukong(t) or not t.is_alive() or not knows(t, FK_RADIANT_WINGS):
		return value
	if XTianqiQiyinEffects.doom_kill or XTianqiDeathAlien.breaks_saves(logic):
		return value
	var d := temp(t)
	if bool(d.radiant_used) or int(d.qi) < 1:
		return value
	var total_hp := float(t.hp) + float(t.shield) + XGuyu.shield_of(t)
	if value < total_hp:
		return value
	var spent := int(d.qi)
	d.radiant_used = true
	set_qi(logic, t, 0)
	if u != null and not is_same(u, t) and u.is_alive() and XTianqiHorsemen.counter_mult(logic, t) > 0.0:
		_pending_counters.append({"user": t, "target": u, "qi": spent})
	return maxf(0.0, total_hp - 1.0)


## 5.3 挂点 10：执行赫耀之翼派生反击（走 take_module_derived，不占 take_extra 再动预算）
static func flush_counters(logic) -> Array:
	if logic == null or not _on(logic.state) or _in_counter:
		return []
	var logs := XTianqiFukongRed.flush(logic)  # T648 红光路：被控滞空结束、危机暴走
	logs.append_array(XTianqiFukongAlien.flush(logic))  # T649 异化路：吐日志、不死鸟回血兜底
	if _pending_counters.is_empty():
		return logs
	var queue := _pending_counters.duplicate()
	_pending_counters.clear()
	for entry in queue:
		var fukong = entry.get("user")
		var attacker = entry.get("target")
		var spent := int(entry.get("qi", 1))
		if fukong == null or attacker == null or not fukong.is_alive() or not attacker.is_alive():
			continue
		if not XTianqiLedger.take_module_derived(logic, fukong, "module.fukong.radiant_counter"):
			continue
		var sk := XDB.rec("Skills", FK_RADIANT_COUNTER)
		if sk.is_empty():
			continue
		logs.append(_text("%s张开赫耀之翼，消耗%d层龙气保留1点生命并反击！" % [fukong.display_name(), spent]))
		_in_counter = true
		_counter_qi = spent
		logs.append_array(logic.execute(fukong, sk, attacker, true))
		_counter_qi = 0
		_in_counter = false
		XTianqiLedger.derived_close(logic)
	return logs


static func finish(logic, u, skill) -> Array:
	var logs := []
	if logic == null or not _on(logic.state):
		return logs
	# 敌人或队友行动触发的赫耀之翼反击先结算
	if not _in_counter and not _pending_counters.is_empty():
		logs.append_array(flush_counters(logic))
	logs.append_array(XTianqiMiemiezi.finish(logic, u, skill))  # T650 咩咩子转发：施放收尾（溅射、飞射、裂伤、引爆、资源）
	if _in_counter:
		return logs
	var is_skill: bool = skill is Dictionary and not skill.is_empty() and not XBattleLogic.is_item(skill)
	var id := int(skill.get("id", 0)) if is_skill else 0
	if u == null or not u.is_alive():
		return logs
	logs.append_array(XTianqiFukongAlien.finish(logic, u, skill))  # T649 异化路：回旋斩、引爆、脉动、爆炸、引擎、以战养血、敌人行动后侵蚀+1
	if own_fukong(u):
		logs.append_array(XTianqiFukongRed.finish(logic, u, id))  # T648 红光路：波及、余震、龙气增减、滞空、焦土、过载
		if id > 0:
			match id:
				FK_WING_SWEEP:
					add_qi(logic, u, 1)
				FK_REVERSE_THRUST:
					add_qi(logic, u, -1)
				FK_SUPERSONIC_INHALE:
					set_qi(logic, u, QI_MAX)
					queue_extra(logic, u, "fukong.inhale")
		if skill is Dictionary and not skill.is_empty() and knows(u, FK_COMET_JET):
			var d := temp(u)
			if int(d.comet_stacks) < COMET_ACTION_CAP:
				d.comet_stacks = int(d.comet_stacks) + 1
				u.param_mark_dirty()
				u.param_refresh()
	elif own_miemiezi(u) and id > 0 and (id == MM_DRAGON_ROAR or id == MM_THORN_ROAR):
		queue_extra(logic, u, "miemiezi.roar")
	return logs


## 5.3 挂点 1：预约再动（统一经 queue_again 走 XTianqiLedger.take_extra，全员每回合 ≤1，再动中不再触发再动）
static func queue_extra(logic, u, source: String) -> void:
	if logic == null or u == null or not _on(logic.state) or not u.is_alive():
		return
	var d := temp(u)
	if int(d.extra_turn) == int(logic.turn):
		return
	_queued_extra = {"user": u, "source": source}


## act 收尾（在 _acted[u] += 1 之后，与 XGojo.queue_again 同处）
static func queue_again(logic, u) -> void:
	if _queued_extra == null or not is_same(_queued_extra.get("user"), u):
		return
	var source := str(_queued_extra.get("source", "fukong.extra"))
	_queued_extra = null
	if logic == null or not _on(logic.state) or not u.is_alive():
		return
	var d := temp(u)
	# 再动出来的行动不再触发再动；全局预算经 XTianqiLedger.take_extra 封死 ≤ max_extra_actions (1)
	if int(d.extra_turn) == int(logic.turn):
		return
	if XTianqiLedger.take_extra(logic, u, source):
		d.extra_turn = int(logic.turn)
		logic.current_order.push_front(u)


# ---- 战斗流程里新增的公共入口（T648 起；各路线模块按「红光路在前、咩咩子在后」转发） ----

## 5.3 挂点 7「敌方行动前」统一入口：battle_logic.act 开头（skipped 判定之后）调；返回战报。
## 顺序（设定 5.3 挂点 7「先加层再掉血」＋协调 12-02 定掉血内部先后）：先尖刺领域 +1 裂伤、再咩咩子裂伤流血、最后芙空焦土／侵蚀掉血
static func before_action(logic, u) -> Array:
	if logic == null or u == null or not _on(logic.state) or not u.is_alive():
		return []
	var logs := XTianqiMiemiezi.before_action(logic, u)  # T650／T649：先尖刺领域 +1 裂伤，再裂伤流血（致死归咩咩子、触发噬龙狂热·强化）
	if u.is_alive() and not logic.is_over():
		logs.append_array(XTianqiFukongRed.before_action(logic, u))  # T648 红光路：龙气焦土
	if u.is_alive() and not logic.is_over():
		logs.append_array(XTianqiFukongAlien.before_action(logic, u))  # T649 异化路：侵蚀行动前掉血
	return logs


## T649／T662 转发：红光路龙闪按龙气层数 1～3 段；异化路翼刃连刺脉动中 5 段（battle_logic.execute repeats 链调）
static func repeats(u, skill: Dictionary, n: int) -> int:
	if not _on():
		return n
	n = XTianqiFukongRed.repeats(u, skill, n)
	return XTianqiFukongAlien.repeats(u, skill, n)


## T649 异化路转发：残影乱舞·绝每段独立随机抽取存活目标（battle_logic.execute 多段循环调）
static func retarget_segment(logic, u, skill: Dictionary, seg, seg_idx: int, pool: Array):
	return XTianqiFukongAlien.retarget_segment(logic, u, skill, seg, seg_idx, pool) if _on() else seg


## T649 异化路转发：侵蚀目标每层被芙空暴击率 +6%（battle_logic.item_cri 调）
static func cri_bonus(u, dt) -> float:
	return XTianqiFukongAlien.cri_bonus(u, dt) if _on() else 0.0


## T649 异化路转发：异常转化每回合免第一次负面状态（actor.add_state 调）
static func blocks_state(b, id: int) -> bool:
	return _on() and XTianqiFukongAlien.blocks_state(b, id)


## T649 异化路转发：异常转化免除能力值减益（battle_logic.add_debuff_effect 调）
static func blocks_debuff(logic, u, t, pid: int) -> bool:
	return _on() and XTianqiFukongAlien.blocks_debuff(logic, u, t, pid)


## 5.3 挂点 6：出手者不被原生反击（battle_logic 原生反击 cnt 判断处调）
static func uncounterable(u) -> bool:
	return _on() and XTianqiFukongRed.uncounterable(u)  # T648 红光路：滞空不被反击


## 5.3 挂点 5：无视护盾（execute_hp_damage 进账本／原生护盾之前摘下、之后放回；原生护盾和账本护盾两套都认）
static func strip_shield(u, t, item: Dictionary) -> Dictionary:
	if not _on() or t == null:
		return {}
	return XTianqiFukongRed.strip_shield(u, t, item)  # T648 红光路：龙闪


static func restore_shield(t, saved: Dictionary) -> void:
	if not saved.is_empty():
		XTianqiFukongRed.restore_shield(t, saved)
