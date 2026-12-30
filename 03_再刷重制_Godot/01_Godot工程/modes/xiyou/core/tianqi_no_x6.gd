class_name XTianqiNoX6
extends RefCounted
## 【cc·天启篇·未经审查】数值线第一步：去掉难度被动折成的全队 ×6（天启篇设计总览 v0.4 第六节 A2，Kyo 11-14 定；方案见交付单 cc_tianqi-no-x6）。
## 只对天启篇存档（XTianqi.active）生效，西游档一个字不改。
##
## ×6 原来只有一处：XTianqiNoDiffPassive.confirm_rows 在攻击方确认阶段替三个难度被动插 ×1.5、×5、×0.8（legacy_passive.settle）。
## 本功能开着时（ENABLED，O-470）：
## - HP 伤害、HP 吸取（类型 1、5）不再插这三步：我方输出 ÷6。MP 伤害照旧 ×6、HP／MP 回复照旧 ×5（我方治疗绝对值不变，
##   留到数值线第 4 步并进技能预算）。合成行带 skipTypes，XStateEffects._active 认它；三步本来就不掷随机数，同一种子随机流不变。
## - 敌人生命 ×hp_unit()（＝1/6）：XTianqiCombat.enemy_rates 管走难度倍率的敌人，XGuardianRework.hp_base 管按绝对值重标的
##   守层者、楼层敌群、七印里副本、鸿钧（两处互相约掉，所以两处都乘）。骑士、援军、影子、七首之龙按数值测算定（本来不含 ×6），不动。
## - 固定减伤（伤害抵抗 harmRe、种族减免、扣过穿透之后）在攻击方是天启篇角色时 ×hp_unit()：max(0, x－F/6)＝max(0, 6x－F)/6，和原来等价。
## - 我方吸取回血、YEP 吸血、词条吸血按 ×6 前的伤害算（steal_mult）。
## - 敌人回血：绝对值回复（公式不读 mhp 的技能回复、吸取回血、吸血、元素吸收）×1/6（heal_scale）；GUARDIAN_HEAL（O-469）开着时，
##   按敌人自己能力值算的技能回复再乘守层者重算的血量缩放比 k（守层者、楼层敌群、七印里副本、鸿钧；例 26 层清心咒 450＋魔攻×1000）。
## - 五条悟试炼影子生命的 settle 改读 settle_product()（开 1、关 6）。
## - 绕过确认阶段直接扣敌人血的我方效果：按目标生命百分比的不动；按绝对值的逐条见交付单分类表（scale_direct）。
## 开关只在代码里，不写存档，老档读进来下一场起按新数；关掉＝回到 ×6 和原血量。

static var ENABLED := true
## O-469：守层者等按绝对值重标血量的敌人，回血跟着血量缩放比同比缩（Kyo 11-14 协调批，默认开）
static var GUARDIAN_HEAL := true
## T996（D569）：去天启注视（base_damage 0.5→1.0、enemy_hp_pct 40→80）后，对未走 steal_mult 的我方按伤害回血折回原回复量，
## 以及未跟 K／enemy_hp_pct 翻倍的我方对敌绝对/面板直伤同比翻倍，保持胜负与回复等价。false＝回退不折；西游档恒 1
static var GAZE_FOLD_EQUIV := true

## 敌人记下的守层者重算血量缩放比（XGuardianRework._scale_hp 累乘）
const META_HP_K := "xgr_hp_k"


## 依赖 O-421（XTianqiNoDiffPassive）：那个关掉时三个难度被动是真状态、照旧 ×6，这里跟着关，免得只缩了敌人血量
static func on(s = null) -> bool:
	if not ENABLED or not XTianqiNoDiffPassive.ENABLED:
		return false
	if s == null:
		s = XState.current
	return s != null and XTianqi.active(s)


## 原来 settle 里正伤害三步的乘积（1.5×5×0.8＝6）
static func settle_product() -> float:
	var p := 1.0
	for row in XTianqiNoDiffPassive.table().get("settle", []):
		if str(row.get("cond", "")) in ["positive", "nonzero"]:
			p *= float(row.get("k", 1.0))
	return p


## 开着时敌人生命、固定减伤的缩放（1/6）；关着 1
static func hp_unit(s = null) -> float:
	if not on(s):
		return 1.0
	var p := settle_product()
	return 1.0 / p if p > 0.0 else 1.0


## T501 R2：敌人生命相对原口径（带 ×6、原血量）的总缩放＝hp_unit（去 ×6 的 1/6）× 敌人生命统一折算 g（XTianqiBase.enemy_hp_mult，0.4）。
## g 由 XEnemy.param(0) 最外层乘，这里只给「跟血量同缩才等价」的那些换算用（固定减伤、敌人绝对值回血、吸取、反弹、状态脚本、AI 估伤）。
## K 从 1.25 改 0.5 时我方经确认阶段的伤害也正好 ×0.4，所以这些换算按 enemy_unit 走就和 K=1.25、原血量逐项等价。
static func enemy_unit(s = null) -> float:
	return hp_unit(s) * XTianqiBase.enemy_hp_mult(s) * XTianqiOpeningFold.warehouse_hp_mult(s)


## 去 ×6 或敌人生命折算有一个开着（换算函数的总闸；skip_types 仍只认去 ×6 本身）
static func scaled(s = null) -> bool:
	return on(s) or XTianqiBase.enemy_hp_pct(s) != 100


## 天启篇我方角色（持有过三个难度被动的一方）
static func party_actor(x) -> bool:
	return x != null and x is XActor and XState.current != null and XState.current.party.has(int((x as XActor).actor_id))


## T996：这只怪因拆开场减益多折的生命倍率（XTianqiOpeningFold.hp_dr_mult；不是怪＝1）
static func dr(t) -> float:
	return XTianqiOpeningFold.hp_dr_mult(t) if t is XEnemy else 1.0


## 怪打怪（混乱、魔法反射）在 XDamage.finish 末尾乘的：跟目标血量同缩，但不带 hp_dr_mult——这一下原来先过 React 被减益挡过，现在没挡
static func foe_on_foe(t) -> float:
	return heal_scale(t) / dr(t)


## 已经乘过 K（XTianqiCombat.damage_mult）却不走 XDamage 的我方直伤（穿云附伤）：K 0.5→1 跟怪双承伤 2→1 对冲，它不吃承伤，要补回 warehouse_hp_mult
static func k_direct_mult(t) -> float:
	return XTianqiOpeningFold.warehouse_hp_mult() * dr(t) if t is XEnemy and GAZE_FOLD_EQUIV and XTianqiBase.on() else 1.0


## 打怪、走 XDamage 的伤害里，怪双承伤 2→1（E5）没跟别处对冲掉的两种，在这里折回；eats：这一下吃不吃怪的承伤率
## - 我方的真实伤害：不吃承伤率，K 0.5→1 白多了一倍，折回去；
## - 怪打怪（混乱、魔法反射）：不带 K，吃承伤率的白少了一半，补回来
static func incoming_fix(a, eats: bool) -> float:
	if not GAZE_FOLD_EQUIV or not XTianqiBase.on():
		return 1.0
	if a is XEnemy:
		return XTianqiOpeningFold.folded_warehouse_rate() if eats else 1.0
	return 1.0 if eats or not party_actor(a) else XTianqiOpeningFold.warehouse_hp_mult()


## 合成行（XTianqiNoDiffPassive.confirm_rows）要带的类型过滤：开着时 HP 伤害、HP 吸取不乘
static func skip_types() -> Array:
	return [1, 5] if on() else []


## 天启篇角色打敌人（HP 伤害、吸取）时固定减伤的缩放；打自己人照旧 ×6，不缩
static func flat_unit(a, b = null) -> float:
	return enemy_unit() if party_actor(a) and b is XEnemy else 1.0  # T501 R2：K 在固定减伤之前乘，K×0.4 时固定减伤也 ×0.4 才等价


## 我方吸取、吸血按 ×6 前的伤害算
## t：挨打的那只怪。它因拆减益多折的生命（XTianqiOpeningFold.hp_dr_mult）要从回血里除掉，不然吸血跟着翻倍（T996 返修1）
static func steal_mult(u, t) -> float:
	if not party_actor(u) or not scaled():
		return 1.0
	var eu := enemy_unit() * dr(t)
	return 1.0 / eu if eu > 0.0 else 1.0  # 去 ×6：×6；T501 R2：再 ÷0.4（K 1.25→0.5 打出的伤害少了，吸血按原来的算）


## 敌人回血的缩放（甲）：本功能开着 ×1/6。with_k（只给按敌人自己能力值算的技能回复用）且 GUARDIAN_HEAL 开着时，
## 再乘守层者重算记下的血量缩放比 k——那类公式是原版敌人数值的口径，血量缩了 k 倍它没缩。
## 元素吸收、吸取、吸血的回血量来自伤害（我方伤害、按层重算过的守层者出伤），已经是新口径，只乘 1/6。
static func heal_scale(e, with_k := false) -> float:
	if not e is XEnemy or not scaled():
		return 1.0
	var en := e as XEnemy
	if with_k and GUARDIAN_HEAL and not en.foe_line.is_empty():
		return float(en.foe_line.heal_k)  # T993：新血 ÷ 没缩过的原血
	if not en.horseman.is_empty() and not en.horseman.get("rec", {}).has("_ref"):
		return XTianqiBase.enemy_hp_mult() * XTianqiOpeningFold.warehouse_hp_mult()   # 骑士、援军、影子、七首之龙、五条悟影子：天启篇自己的数值，不跟 1/6；T501 R2 ×enemy_hp_mult；T996 E5 随血量 ÷2 同步折
	var k := enemy_unit()
	if with_k and GUARDIAN_HEAL:
		k *= float(en.get_meta(META_HP_K, 1.0))
	k *= XTianqiOpeningFold.hp_dr_mult(en)  # T996：减伤状态拆成敌人翻倍生命后，绝对回血按血条比例同缩
	return k


## 敌人给敌人的技能回复（XDamage._healing）：公式读 mhp 的是按生命百分比，已经跟着血量缩了，不动
static func enemy_heal(item: Dictionary, a, b) -> float:
	if not a is XEnemy or not b is XEnemy or not XTianqiEnemyLine.formula_row(a, item).is_empty():  # T993：改写过的回复本来就按最大生命%
		return 1.0
	var fm := str(item.get("damage", {}).get("formula", ""))
	if fm.contains("mhp") or fm.contains("a.hp") or fm.contains("b.hp"):  # T501 R2 小A 核：读当前生命的（如 10524 a.hp×0.2）同样已跟着血量缩，不再乘
		return 1.0
	return heal_scale(b, true)


## u 打 t 的 HP 伤害比原来缩了多少：我方打敌人 1/6（确认阶段不再 ×6；打自己人照旧 ×6，为 1）；
## 敌人打敌人（混乱、反射）按目标血量缩（XDamage.finish 乘 heal_scale(t)）；敌人打我方 1
static func dealt_scale(u, t) -> float:
	if not scaled():
		return 1.0
	if party_actor(u):
		return enemy_unit() * dr(t) if t is XEnemy else 1.0
	if u is XEnemy and t is XEnemy:
		return heal_scale(t)
	return 1.0


## 按打出的伤害给攻击方的回血（吸取类型 5、YEP 吸血）要乘的：先按 dealt_scale 还原成原来的伤害，再按攻击方自己的血量缩放
## （我方 1；敌人 heal_scale）。我方打敌人 ×6；敌人打我方 ×1/6；敌人打敌人 heal_scale(u)÷heal_scale(t)（同是普通敌人为 1，不再 1/36）
static func back_mult(u, t) -> float:
	var d := dealt_scale(u, t)
	return heal_scale(u) / d if d > 0.0 else heal_scale(u)


## 吸取（类型 5）给攻击方的回血
static func drain_gain(u, t, value: float) -> float:
	if value <= 0.0:
		return value
	return value * back_mult(u, t)


## 状态脚本（effect_program）里 gainHp 写的是绝对值的状态（交付单「状态脚本盘点」逐条分类）：
## 常数或按能力值、生命上限算，或按敌人打来的伤害反弹。其余写 HP 的状态脚本按本次伤害（已是新口径）或目标生命百分比，不动。
const PROGRAM_ABS := [50, 97, 102, 224, 260, 381, 566, 577, 732, 908, 1006, 1061, 1394, 1538, 1828, 2721]


## 状态脚本的 gainHp（XStateEffects.PhaseValueProgram._gain）：只改写到敌人身上的——
## 扣血：本状态是我方一侧的（来源或行动者是天启篇角色）×1/6，否则按敌人血量缩（heal_scale）；回血：×heal_scale(敌人, 带 k)。
## 写到我方身上的不动（我方血量没变）。西游档、不在名单里的状态原样返回。
static func program_hp(ctx: Dictionary, b, amount: float) -> float:
	if amount == 0.0 or not b is XEnemy or not PROGRAM_ABS.has(int(ctx.get("state_id", 0))) or not scaled():
		return amount
	if amount > 0.0:
		if XTianqiEnemyLine.applied(b):
			return floorf(amount * XTianqiEnemyLine.script_heal(b, int(ctx.get("state_id", 0))))  # T993
		return floorf(amount * heal_scale(b, true))
	var party_side := party_actor(ctx.get("origin")) or party_actor(ctx.get("user"))
	var f := enemy_unit() * dr(b) if party_side else heal_scale(b)  # T501 R2：状态脚本绝对值扣血不经 K，跟血量同缩
	return -maxf(1.0, floorf(-amount * f)) if f != 1.0 else amount


## 绕过确认阶段、按绝对值直接扣敌人血的我方效果（分类表里标「缩」的）：缩了才向下取整、至少 1；不缩原样返回。
## gaze：期四 K「天启注视」（基础数值重构 v0.4 第三节第 2 条）——按我方属性／绝对值算的直接扣血也乘 K；
## 反弹敌人伤害那一处（tianqi_skills 反伤）是「敌人的攻击」，传 false 不乘。总开关关着 k_for 恒 1，和原来逐字节相同
## reacts：算完还要过目标 React 的（器灵的主伤害）传 true——原来就被减益挡过一次，不再乘 hp_dr_mult
static func scale_direct(u, t, value: float, gaze := true, reacts := false) -> float:
	if value <= 0.0 or not t is XEnemy:
		return value
	var fold := 1.0 if reacts else dr(t)
	if not party_actor(u):
		if (u == null or u is XEnemy) and GAZE_FOLD_EQUIV and XTianqiBase.on():  # T996：敌人对敌人（如 1460 附伤）、没有来源的，对齐敌人净血量倍率
			var ke := XTianqiBase.k_base()
			var net := (ke / 0.5) * XTianqiOpeningFold.warehouse_hp_mult() * fold
			return maxf(1.0, floorf(value * net)) if net > 0.0 and not is_equal_approx(net, 1.0) else value
		return value
	var v := value
	# 乘 K 的（gaze）只缩 1/6 × warehouse_hp_mult（绕过 XDamage 不吃怪 pdr，K 0.5→1.0 与 E5 血量 ÷2 同步对齐）；不乘 K 的（反伤）跟 enemy_unit
	var unit := (hp_unit() * XTianqiOpeningFold.warehouse_hp_mult() if gaze else enemy_unit()) * fold
	if unit != 1.0:
		v = maxf(1.0, floorf(v * unit))
	var k := XTianqiBase.k_for(u) if gaze else 1.0
	if k != 1.0:
		v = maxf(1.0, floorf(v * k))
	return v


## T996：未经 steal_mult 的我方按伤害回血／误伤折算。
## 误伤队友（t is XActor）不吃怪物仓库承伤倍率，只折回 K（0.5/K）；打敌人按净伤害倍率 (K/0.5)*warehouse_hp_mult 折回原回复量。
static func actor_dmg_heal_mult(u, t = null) -> float:
	if not GAZE_FOLD_EQUIV or not XTianqiBase.on() or not (u is XActor):
		return 1.0
	var k := XTianqiBase.k_base()
	if t is XActor:
		return 0.5 / k if k > 0.5 else 1.0
	if t != null and not (t is XEnemy):
		return 1.0
	var dmg_ratio := (k / 0.5) * XTianqiOpeningFold.warehouse_hp_mult() * dr(t)
	return 1.0 / dmg_ratio if dmg_ratio > 0.0 and not is_equal_approx(dmg_ratio, 1.0) else 1.0


## T996：未经 XDamage／scale_direct 的我方对敌固定/面板直伤折算，按敌人净血量倍率 (K/0.5)*warehouse_hp_mult 对齐。
static func actor_direct_mult(u, t) -> float:
	if not GAZE_FOLD_EQUIV or not XTianqiBase.on() or not (u is XActor) or not (t is XEnemy):
		return 1.0
	var k := XTianqiBase.k_base()
	var hp_ratio := (k / 0.5) * XTianqiOpeningFold.warehouse_hp_mult() * dr(t)
	return hp_ratio if hp_ratio > 0.0 and not is_equal_approx(hp_ratio, 1.0) else 1.0
