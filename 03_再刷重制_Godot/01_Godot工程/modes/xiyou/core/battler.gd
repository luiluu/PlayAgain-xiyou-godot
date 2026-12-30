class_name XBattler
extends RefCounted
## 战斗者基类：能力值、特性、状态、增减益。规则按 MV Game_BattlerBase，
## 加上西游正式版的元素/减伤加算池（installDamageElementRuntime 的 additiveRate）。
## 公式里用到的 a.atk、b.def 等由下面的属性提供，Expression 通过 get() 读取。

const TRAIT_ELEMENT_RATE := 11
const TRAIT_DEBUFF_RATE := 12
const TRAIT_STATE_RATE := 13
const TRAIT_STATE_RESIST := 14
const TRAIT_PARAM := 21
const TRAIT_XPARAM := 22
const TRAIT_SPARAM := 23
const TRAIT_ATTACK_ELEMENT := 31
const TRAIT_ATTACK_STATE := 32
const TRAIT_ATTACK_SPEED := 33
const TRAIT_ATTACK_TIMES := 34
const TRAIT_STYPE_ADD := 41
const TRAIT_STYPE_SEAL := 42
const TRAIT_SKILL_ADD := 43
const TRAIT_SKILL_SEAL := 44
## O-223：原版 addNewState 从「未受限」变「受限」时调 onRestrict（去掉 removeByRestriction 的状态：防御 2／170／235、凌波舞 525、鸣贝 569／580），
## 但 krz_state_re 的 states() 缓存让加状态后的 isRestricted 读到旧值，onRestrict 从不触发（参照 state_remove_probe）。true＝修成触发；false 重现原版。
static var FIX_RESTRICT_REMOVE := true

## hp／mp／tp 一写就作废只读窗口缓存（O-348）：被动的 HPUP／HPLW 等条件让能力值跟着资源变
var hp := 0.0:
	set(v):
		v = XFleeSpirit.guard_hp(self, v)
		if spar_dummy and v < 1.0:
			v = 1.0  # T880 切磋里的马老师打不到 0
		if immortal and v > 0.0 and hp <= 0.0:
			immortal_rescues += 1  # T232 R1：序列 IMMORTAL 下 0 血被救回（回血／复活）的次数，七印待定击倒认溢出用
		if v > 0.0 and hp <= 0.0:
			life_no += 1  # 法宝浸染器灵（T599 R1）：从 0 血回到有血＝新的一条命
		if v > 0.0 and not revive_rolled.is_empty():
			revive_rolled.clear()  # T570 R1：重新有了生命，下次归零重新掷
		hp = v
		XActor._read_gen += 1
		XActor._write_gen += 1
## T880 启封马老师切磋里的马老师（XTianqiMaSpar）：生命最低 1
var spar_dummy := false
## YEP 行动序列的 IMMORTAL（Game_Battler._immortalState）：期间 HP 为 0 也不倒下、阵亡状态视为抵抗
var immortal := false
## T232 R1：挂 IMMORTAL 时从 0 血被救回（hp 从 ≤0 写成 >0）计一次；不参与任何结算，只给七印判「待定击倒的溢出还算不算数」
var immortal_rescues := 0
## T599 R1：第几条命（hp 从 ≤0 写成 >0 加一：救回、复活都算）。不参与结算、不存档，只给器灵认「这次倒下算谁的、发过没有」
var life_no := 0
## T570 R1：天启篇单掷骰复活（cond.once_per_fall）在这次归零里已经掷过的状态号 → true；hp 写成 >0 时清空。
## 多段攻击里目标 0 血暂缓阵亡，后续命中会再跑 Deselect，靠它让同一次倒下只掷一次。不存档。
var revive_rolled := {}
## A resource refresh can leave HP zero while death is resisted/removed in this result.
var resource_death_blocked := false
## krz_state_re 的能力值缓存（Game_Enemy.param 的 _ParamCache2／need_refresh_param，正式版战斗中才用）：开战后读过的格子
## 一直返回旧值，只有 param_dirty（need_refresh）为真时的下一次刷新（param_refresh）才让八格一起变冷；冷格首次读取才算新值。
## dirty 与格子有效分开：加减状态、buff、非零 gain、回合开始／结束先标 dirty，当场读取仍旧。336 变身不标 dirty，
## 所以变身前读过的格子（含生命／魔法上限）留旧形态的值。目前只有敌人启用（XEnemy.param），角色仍每次重算。
var param_cache_on := false
var param_dirty := false
## 8 格，null＝冷格；数值 0 也算命中
var param_cells: Array = []
# KRZ need_refresh / states / typestates are separate from enemy parameter cells.
# These caches contain detached database records, so formula shadow copies stay isolated.
var effect_dirty := true
var effect_snapshot: Array = []
var effect_snapshot_valid := false
var effect_lists := {}
## O-288（rules-newsrc5）：新源 dsPassiveSkill v0.51 被动缓存在死亡那次 clearStates 按新签名重建，krz 的 typestates
## 表随之算成空表且不脏；出手前持有者没标脏（热，need_refresh 假）时，之后的 refresh 不再重算，deselect 读到空表，复活状态失灵。
## 原版代码错误（失效是缓存副作用）。true（默认）＝照常复活；false＝照原版：热的持有者死亡时冻成空表，直到下一次脏刷新。
## 角色同理（param_states 1768.self：Conclude 加能力值把自己加死，第二次 Conclude 不跑）；回退支下 XParamPlus.add 不标 effect_dirty。
static var o_hot_cache_revive := true
## 本次 Game_Action.apply 开始时 effect_dirty 为假（battle_logic.apply 记、用完清）
var hot_at_apply := false
static var _adding_state := false
static var _leaving_state := false
static var _outside_random: XRandomStream
## Scoped host capability, never persisted; wrappers restore the previous owner.
var lifecycle_context := {}
var runtime_result := XResourceContext.empty_result()
var mp := 0.0:
	set(v):
		mp = v
		XActor._read_gen += 1
		XActor._write_gen += 1
var tp := 0.0:
	set(v):
		tp = v
		XActor._read_gen += 1
		XActor._write_gen += 1
var state_ids: Array[int] = []
var state_turns := {}
## O-178（rules10）隐月叠层：CP_StateFloor 的层数（状态 → 层数，只记 >1 的）。原版 dsPassiveSkill 已带着就不再挂，恒 1 层；
## FLOOR_YINYUE 开时 PushsubState 命中已带着的再加一层（见 XBattleLogic._push_rows），多出的层各按一份该状态的特性算
## （CP_StateFloor allFloorStates）。状态重新附加（中间解除、阵亡、战斗结束清掉过）时从 1 层算起。
static var FLOOR_YINYUE := true
const FLOOR_STATES := [1323, 1324, 1325, 1326, 1327, 2521]
## O-181（rules10b，总装定）：按说明能叠，但封顶 10 层（20 层暴击 +219%，叠 1749 溢出成暴击伤害太强）。设 0 回到 rules10 的不限层
static var FLOOR_YINYUE_MAX := 10
## O-181（rules10b）：剑饮空月 10119 说明「每层隐月 +2% 暴击」，它挂的隐月 2521 数据是 +0.2%（7489 的 1323 是 +2%）。按说明读成 +2%；false 回原版 0.2%
static var FIX_YINYUE_2521 := true
var state_floors := {}
## YEP stateOrigin：状态 ID → 附加时行动者的 WeakRef（XImportedBalance.acting_battler）；导入角色平衡的持续伤害按来源判断。
## 用弱引用：自己给自己加状态、双方互相记来源都会成环，RefCounted 环在退出时泄漏
var state_origins := {}
## T943：敌人身上哪些状态是我方挂的（状态 ID → true），元素承伤只读这些；敌人自己、敌群事件挂的不记（XTianqiElements.note_foe_state）
var foe_states_ours := {}
## T1012（D575）：自己放招换来的控制（状态 ID → 这份代价还剩几回合），镇定不减、净化去不掉（XTianqiSkills.self_cost_*）
var self_costs := {}
## 状态脚本写在战斗者身上的私有字段，按原名存（如叠毒 `_stackingPoison`），所有状态共用；角色的随存档（stateData）
var state_data := {}
var buffs: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
var buff_turns: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
var guarding := false
## Game_BattlerBase.isGuard 的结果：防御指令置的 guarding 且 canMove()（rpg_objects.js:2722：防御后又被挂不能行动状态就不再减伤）；
## 角色另加 dsPassiveSkill passiveGUARD（见 XActor.is_guard，那支不看 canMove，与原版一致）
func is_guard() -> bool:
	return (guarding or traits_set(62).has(1)) and can_move()


## Game_BattlerBase.isRestricted：身上有 restriction > 0 的状态（混乱类 1～3、不能行动 4）
func is_restricted() -> bool:
	for id in state_ids:
		if int(XDB.rec("States", id).get("restriction", 0)) > 0:
			return true
	return false


## Game_Battler.onRestrict（O-223 开时才调）：clearActions（重制在轮到时当场决定行动，没有预存的行动可清；OTB 也是轮到时 makeActions，
## 行动队列的移除只看 canMove，在 addState 包装里），去掉 removeByRestriction 的状态，防御指令（原版的防御状态 2）一并失效；
## StateChangeIfRemove「行动限制解除」的换状态在 addState 里面，被 _Fix_StackOverflow 的全局锁挡住（与原版同），数据里也没有这个标签，所以不调。
func on_restrict() -> void:
	guarding = false
	for id in state_ids.duplicate():
		if bool(XDB.rec("States", id).get("removeByRestriction", false)):
			remove_state(id)


## StateChangeIfRemove changeState：状态因 tag 这种解除没了时，换成备注 <SC{tag}:N> 的状态；原状态不再记入本次解除（deleteRemovedStates）
func change_state_if_removed(id: int, tag: String) -> void:
	if state_ids.has(id):
		return
	var text := str(XDB.rec("States", id).get("meta", {}).get("SC" + tag, "")).strip_edges()
	if not text.is_valid_int() or int(text) <= 0:
		return
	var resources: XResourceContext = lifecycle_context.get("resources")
	if resources != null:
		resources.result(self).removedStates.erase(id)
		resources.add_state(self, int(text))
	else:
		add_state(int(text))


## Game_BattlerBase.canMove：活着且身上没有「限制 ≥4」的状态（战斗逻辑的 can_move 照此）
func can_move() -> bool:
	if not is_alive():
		return false
	for s in states():
		if int(s.restriction) >= 4:
			return false
	if XTianqiRunewordSigs.is_stunned(self):
		return false  # T680（2M 冻血冰封／2N 捆仙绳束缚）：无法行动（西游档／关开关恒 false）
	return true
## Game_Battler._lastTargetIndex：最近一次行动作用到的目标在其队伍里的序号（强制行动「上次目标」用）
var last_target_index := 0
## YEP_X_SkillCooldowns：技能 ID → 剩余回合（冷却 / 预热）。冷却跨战斗保留（随存档），预热只在战斗内。
var cooldowns := {}
var warmups := {}
## 真气道法（XZhenqi）：元婴护体本场已用（_codexZqGuard，BattleManager.setup 时清）；破甲·真气 2705 的双防倍率（_codexZqPojiaRate，0.5＝原状态）
var zq_guard := false
var zq_pojia_rate := 0.5
## ShieldSystem 护盾（Game_Battler._shield）：受击先吸收，击穿后剩余伤害减半；每回合末衰减；战斗结束清零。
var shield := 0.0

var mhp: float:
	get: return param(0)
var mmp: float:
	get: return param(1)
var atk: float:
	get: return param(2)
var def: float:
	get: return param(3)
var mat: float:
	get: return param(4)
var mdf: float:
	get: return param(5)
var agi: float:
	get: return param(6)
var luk: float:
	get: return param(7)
var hit: float:
	get: return xparam(0)
var eva: float:
	get: return xparam(1)
var cri: float:
	get: return xparam(2)
var cev: float:
	get: return xparam(3)
var mev: float:
	get: return xparam(4)
var mrf: float:
	get: return xparam(5)
var cnt: float:
	get: return clampf(xparam(6), 0.0, 1.0)  # v0.35 引擎核心 Game_BattlerBase cnt：反击概率夹到 0～1（xparam(6) 本身不夹）
var hrg: float:
	get: return xparam(7)
var mrg: float:
	get: return xparam(8)
var trg: float:
	get: return xparam(9)
var tgr: float:
	get: return sparam(0)
var grd: float:
	get: return sparam(1)
var rec: float:
	get: return sparam(2)
var pha: float:
	get: return sparam(3)
var mcr: float:
	get: return sparam(4)
var tcr: float:
	get: return sparam(5)
var pdr: float:
	get: return sparam(6)
var mdr: float:
	get: return sparam(7)
var fdr: float:
	get: return sparam(8)
var exr: float:
	get: return sparam(9)
var level: int:
	get: return _level()


# ---- 子类实现 ----
func is_actor() -> bool:
	return false

func display_name() -> String:
	return ""

func _level() -> int:
	return 1

func param_base(_i: int) -> float:
	return 0.0

func param_plus(_i: int) -> float:
	return 0.0

## 数据库对象（角色/职业/装备/敌人/状态），各自带 traits、note、meta。
func trait_objects() -> Array:
	return states() + floor_states()

func skills() -> Array:
	return []

func passive_cache() -> Dictionary:
	return {}

func passive_values(_tag: String) -> Array:
	return []

func race_ids() -> Array:
	return []

# ---- 技能冷却（YEP_X_SkillCooldowns，回合制）----
## 技能 1~7 不受冷却影响（插件参数 Cooldown Bypass）。
static func cooldown_bypass(skill_id: int) -> bool:
	var ids := str(XDB.plugin("YEP_X_SkillCooldowns").get("Cooldown Bypass", "")).split(" ", false)
	return ids.has(str(skill_id))

## 剩余回合：冷却与预热取大者；> 0 时不能使用。
func cooldown_left(skill_id: int) -> int:
	return maxi(ceili(float(cooldowns.get(skill_id, 0))), ceili(float(warmups.get(skill_id, 0))))

## 使用技能后：<Cooldown: x> 设为 x。
func pay_cooldown(skill: Dictionary) -> void:
	var cd = skill.get("meta", {}).get("Cooldown")
	if cd == null or cooldown_bypass(int(skill.id)):
		return
	cooldowns[int(skill.id)] = XSkillMastery.cooldown(self, int(skill.id), maxf(0.0, float(str(cd).strip_edges())))  # YEP_SkillMasteryLevels applyCooldownMods 包装
	XTianqiSkills.share_cooldown(self, int(skill.id))

## 战斗开始：<Warmup: x> 的技能设预热。
func start_warmups() -> void:
	warmups.clear()
	for sk in skills():
		var wu = sk.get("meta", {}).get("Warmup")
		if wu != null and not cooldown_bypass(int(sk.id)):
			warmups[int(sk.id)] = float(str(wu).strip_edges())

## 每回合开始（MV Game_Troop.increaseTurn）各减 1。
func update_cooldowns() -> void:
	for k in cooldowns.keys():
		cooldowns[k] = float(cooldowns[k]) - 1.0
		if cooldowns[k] <= 0.0:
			cooldowns.erase(k)
	for k in warmups.keys():
		warmups[k] = float(warmups[k]) - 1.0
		if warmups[k] <= 0.0:
			warmups.erase(k)

## 战斗结束：冷却加上 Cooldown After Battle（-10），清除预热。
func end_battle_cooldowns() -> void:
	var after := float(XDB.plugin("YEP_X_SkillCooldowns").get("Cooldown After Battle", "0"))
	for k in cooldowns.keys():
		cooldowns[k] = float(cooldowns[k]) + after
		if cooldowns[k] <= 0.0:
			cooldowns.erase(k)
	warmups.clear()


## 技能熟练度（YEP_SkillMasteryLevels，XSkillMastery）：技能 → 等级、本级已用次数；action_mastery 是本行动付过费、待 onAllActionsEnd 计数的技能
var mastery_levels := {}
var mastery_uses := {}
var mastery_group := {}  # 天启篇招式归并后的 根号 → [等级, 次数]（XTianqiSkillLevel，总开关关着时恒空）
var action_mastery: Array[int] = []


## 包装后的等级（角色的渡鸦／宿傩／饿狼／异化包装，XSkillMastery.effective）；原始等级是 XSkillMastery.level
func skillMasteryLevel(skill_id: int) -> int:
	return XSkillMastery.actual(self, skill_id)

## 原版传技能对象的那几处（伤害、费用、甚尔武器库、技能窗）：异化取 min 看 O-146 o_alien_object
func skillMasteryLevelOf(skill_id: int) -> int:
	return XSkillMastery.actual(self, skill_id, true)


# ---- 护盾（ShieldSystem v2.8；参数 decayRate／damageReduction 取自插件设置）----
static var _shield_effect_re: RegEx

static func _shield_param(key: String, def: String) -> float:
	return float(XDB.plugin("ShieldSystem").get(key, def))

## shieldEffectBonus：特性对象备注 <ShieldEffect:n> 各取第一处相加（n/100），再加真气道法「金身」。
func shield_effect_bonus() -> float:
	if _shield_effect_re == null:
		_shield_effect_re = RegEx.create_from_string("(?i)<ShieldEffect\\s*:\\s*(\\d+)>")
	var bonus := 0.0
	for obj in trait_objects():
		var m := _shield_effect_re.search(str(obj.get("note", "")))
		if m:
			bonus += int(m.get_string(1)) / 100.0
	return bonus + XZhenqi.shield_effect_bonus(self) + XLiuying.shield_effect_bonus(self) + XTianqiBreaker.shield_effect_bonus(self)  # 流萤自限装甲 +1；T773 C2 穿云弩护盾效果 +10%（西游档恒 0）

## addShield：正数乘 (1＋加成)，负数直接扣；不取整，不低于 0。非有限数按 0。
func add_shield(value: float) -> void:
	value *= XTusu.book_rate()  # 止戈环 addShield 包装（最外层）：开刃·书的护持护盾 ×hemingRate
	if is_nan(value) or is_inf(value):
		value = 0.0
	if XAlienBattle.blocks_life_shield(self) or XAlienBattle.route_shield(self, value):
		return  # 异化嫁祸、绝缘拒收外来护盾，舍身转给队友（addShield 包装）
	var old_sh := shield
	if value > 0.0:
		if self is XActor:
			var caster = XTianqiRunewordSigs._explicit_shield_caster if XTianqiRunewordSigs._explicit_shield_caster != null else XImportedBalance.acting_battler()
			var huilan := XTianqiBrandRealm.heal_shield_out_pct(caster)  # T681（3C 境支回澜；R1 P3-3 限友方 XActor 吃回澜）：施法者给出的护盾 +6%（西游档／关开关恒 0）
			if huilan > 0:
				value *= (100.0 + float(huilan)) / 100.0
		value *= 1.0 + shield_effect_bonus()
	shield = maxf(0.0, shield + value)
	XAlienBattle.clamp_hollow_shield(self)  # 异化空壳：护盾不超过开场生命上限
	if self is XActor and XTianqiRunewordSigs.on():  # T680 R1（P2-1，2M 坚不可摧）：按来源追踪原生护盾增减（西游档短路跳过）
		var delta := shield - old_sh
		if delta > 0.0:
			XTianqiRunewordSigs.on_native_shield_added(self, delta)
		elif delta < 0.0:
			XTianqiRunewordSigs.on_native_shield_revoked(self, -delta, shield)

## executeHpDamage／gainHp／setHp 三处钩子的共同部分：正伤害先扣护盾，扣完还有剩余就按 damageReduction 减免后取整。
func absorb_shield(damage: float) -> float:
	if damage <= 0.0 or shield <= 0.0:
		return damage
	var absorb := minf(shield, damage)
	shield = maxf(0.0, shield - absorb)
	if absorb > 0.0 and self is XActor and XTianqiRunewordSigs.on():  # T680 R1（P2-1，2M 坚不可摧）：按来源结算原生护盾击破
		XTianqiRunewordSigs.on_native_shield_absorbed(self, absorb, shield)
	damage -= absorb
	return floorf(damage * (1.0 - _shield_param("damageReduction", "0.5"))) if damage > 0.0 else 0.0

## regenerateAll 之后（不论存活）：护盾减 floor(护盾×decayRate)。
func decay_shield() -> void:
	if shield > 0.0:
		var decrease := floorf(shield * _shield_param("decayRate", "0.25"))
		if decrease > 0.0:
			shield = maxf(0.0, shield - decrease)
			if self is XActor and XTianqiRunewordSigs.on():  # T680 R1（P2-1）：自然衰减不触发击破，归零清除来源记录
				XTianqiRunewordSigs.on_native_shield_decayed(self, shield)


# ---- 状态 ----
static var _yinyue_2521 := {}
## 状态记录；FIX_YINYUE_2521 开时 2521 的暴击特性换成 +2%（复制一份，不改数据库）
static func state_rec(id: int) -> Dictionary:
	var s := XDB.rec("States", id)
	if id != 2521 or not FIX_YINYUE_2521 or s.is_empty():
		return s
	if _yinyue_2521.is_empty():
		_yinyue_2521 = s.duplicate(true)
		for t in _yinyue_2521.get("traits", []):
			if int(t.code) == TRAIT_XPARAM and int(t.dataId) == 2:
				t.value = 0.02
	return _yinyue_2521

func states() -> Array:
	if not STATES_MEMO:
		return _states_now()
	return _states_memo_list().duplicate()

func _states_now() -> Array:
	var out := []
	for id in state_ids:
		if XVegetaTune.shadowed(id, state_ids):
			continue  # 贝吉特合体赛亚人拆开（Kyo 11-15 D3）：2565 在身上时 2803 不算（原版同号只算一份）
		var s := state_rec(id)
		if not s.is_empty():
			out.append(XZhenqi.pojia_state(s, zq_pojia_rate) if id == XZhenqi.POJIA_STATE else s)
	return out

## O-390 状态表记忆（战斗出招前停顿，Kyo 11-13）：一次行动里 states() 要调四五百次（能否行动、特性、侧栏格子……），
## 每次逐个查状态记录。结果只取决于身上的状态编号、破甲·真气倍率、天启篇改写开没开、隐月 2521 修正和数据库状态表，
## 这几样都没变就直接用上次的表（给副本）；任一样变了（含就地改 state_ids）当场重算。
## 回退：STATES_MEMO = false（每次现查，同原来）。XIYOU_READ_VERIFY=1 时每次命中都重算比对（同 O-348）。
static var STATES_MEMO := true
var _states_key: Array = []
var _states_list: Array = []
var _states_ver := 0

## 状态表的版本号：表重算一次加一（只在 STATES_MEMO 开时有意义；角色另算套装状态，见 XActor.states_stamp）
func states_stamp() -> int:
	_states_memo_list()
	return _states_ver

## 侧栏格子的记忆（XSideStatus.CELL_MEMO）：[状态表版本, 层数, 强化弱化, 结果]
var _cell_memo: Array = []

## T581：键里加「西游档改写」——XDB.rec 只在西游档（XState.current 是西游档）把徐凤年 2539 等换成 XXufeng／XXiyouNerf 改写副本。
## 读档时 XState.from_dict 在新档变成当前档之前就给角色算过一次（那时没有存档或是别的档），不带这一项会一直用原版记录（2539 终伤 +500%）。
## 天启篇两项恒为 false，键不变。回退：STATES_MEMO_XIYOU_KEY = false（键里不带这一项，同 T581 之前）。
static var STATES_MEMO_XIYOU_KEY := true

static func _states_memo_xiyou_tag() -> int:
	if not STATES_MEMO_XIYOU_KEY:
		return 0
	if XActor.GATE_HOIST:  # T785：四项都是「开关 and 有当前档 and 不是天启篇」，档位只判一次，结果同下面逐项调
		var cur := XState.current
		if cur == null or XTianqi.active(cur):
			return 0
		return (1 if XXufeng.REWORK else 0) | (2 if XXiyouNerf.ENABLED else 0) | (4 if XQilinxing.ENABLED else 0) | (8 if XRimuru.REWORK else 0)
	return (1 if XXufeng.xiyou_save_on() else 0) | (2 if XXiyouNerf.xiyou_save_on() else 0) | (4 if XQilinxing.xiyou_save_on() else 0) | (8 if XRimuru.xiyou_save_on() else 0)

func _states_memo_list() -> Array:
	var key := [state_ids, zq_pojia_rate, XTianqiSkills.cards_on(), FIX_YINYUE_2521, XDB._tables.get("States"), _states_memo_xiyou_tag()]
	if _states_key.size() == 6 and _states_key[0] == state_ids and _states_key[1] == zq_pojia_rate and _states_key[2] == key[2] \
			and _states_key[3] == FIX_YINYUE_2521 and is_same(_states_key[4], key[4]) and _states_key[5] == key[5]:
		if XActor.READ_VERIFY:
			XActor.verify_memo("states", self, _states_list, _states_now())
		return _states_list
	key[0] = state_ids.duplicate()
	_states_key = key
	_states_list = _states_now()
	_states_ver += 1
	return _states_list

## KRZ cached phase lists can retain removed states until a dirty refresh.
## Preview reads an existing list, or computes a private list without warming it.
func effect_states(phase: String, execute := true) -> Array:
	if effect_lists.has(phase):
		return effect_lists[phase]
	var source: Array = effect_snapshot if effect_snapshot_valid else states()
	var rows := source.filter(func(st): return st.get("effects", []).any(func(e): return str(e.get("phase", "")) == phase))
	if execute:
		if not effect_snapshot_valid:
			effect_snapshot = source.duplicate()
			effect_snapshot_valid = true
		effect_lists[phase] = rows
	return rows

func is_state_affected(id: int) -> bool:
	return state_ids.has(id)

## CP_StateFloor stateFloor：没带着为 0
func state_floor(id: int) -> int:
	return int(state_floors.get(id, 1)) if state_ids.has(id) else 0

## 能不能再叠一层（隐月 6 个状态，<Max State Floor: 0> 不限层）
static func floor_stackable(id: int) -> bool:
	return FLOOR_YINYUE and FLOOR_STATES.has(id)

## CP_StateFloor addStateFloor：已带着的再加一层，特性当场重算
func add_state_floor(id: int) -> void:
	if not state_ids.has(id):
		return
	var cap := FLOOR_YINYUE_MAX if FLOOR_STATES.has(id) else 0
	if cap > 0 and state_floor(id) >= cap:
		return
	state_floors[id] = state_floor(id) + 1
	param_mark_dirty()
	param_refresh()

## CP_StateFloor allFloorStates：每个状态多出的层数各补一份状态对象（traitObjects 里）
func floor_states() -> Array:
	var out := []
	for id in state_floors:
		var n := state_floor(int(id)) - 1
		if n > 0:
			var st := state_rec(int(id))
			for i in n:
				out.append(st)
	return out

func add_state_with_context(id: int, random: XRandomStream, ctx: Dictionary) -> void:
	var previous := lifecycle_context
	lifecycle_context = ctx
	add_state(id, random)
	lifecycle_context = previous

func remove_state_with_context(id: int, ctx: Dictionary, automatic := false) -> void:
	var previous := lifecycle_context
	lifecycle_context = ctx
	if automatic:
		remove_state_auto(id)
	else:
		remove_state(id)
	lifecycle_context = previous

func refresh_with_context(random: XRandomStream, ctx: Dictionary) -> void:
	var previous := lifecycle_context
	lifecycle_context = ctx
	refresh_resources(random)
	lifecycle_context = previous

func push_state_result(key: String, id: int) -> void:
	var resources: XResourceContext = lifecycle_context.get("resources")
	if resources != null:
		var result := resources.result(self)
		if not result[key].has(id):
			result[key].append(id)

func add_state(id: int, random: XRandomStream = null) -> void:
	XActor.state_touch(id)  # 只读窗口缓存（O-348）：写入当场作废（整批加减里按状态的类别只作废会变的表，见 XActor.STATE_BATCH）
	if id == 1 and XGuyu.protect(self):
		return  # 谷雨 addState 包装（最外层）：众生之劫代命，生命改 1、不加死亡
	if id == 1 and XTianqiGojoTrial.blocks_death(self):
		return  # 天启篇五条悟试炼怀玉兜底（直接写生命的路）：觉醒前的五条悟、不是茈打的甚尔影子，生命改 1、不加死亡
	# _Fix_StackOverflow: one global lock, including additions to another battler.
	if _adding_state:
		return
	if XAlienBattle.blocks_state(self):
		return  # 异化归墟 addState 包装：归墟者攻击期间不给别人附加状态
	if XAlienBattle.route_state(self, id):
		return  # 异化绝缘拒收、舍身转给队友（addState 包装）
	if XLiuying.blocks_state(self, id):
		return  # 流萤 addState 包装：负面免疫
	if XZhenhuo.blocks_state(self, id):
		return  # 至尊宝真火印记 addState 包装：角色不挂旧追击状态 109
	if XTianqiElementEffects.shield_blocks(self, id):
		return  # 天启篇元素效果（T480）圣护盾：挡下一次对方施加的可解除减益（西游档没有记账，恒假）
	if XTianqiQiling.swallows_state(self, id):
		return  # 法宝浸染器灵（T599）：吞咽（西游档、开关关恒假）
	var alien_rev := XAlienBattle.revision(self, id)
	_adding_state = true
	_add_state(id, random)
	_adding_state = false
	XAlienBattle.after_add_state(self, id, alien_rev)  # 异化囚厄：其他角色得到的 jailStates 转给囚厄者
	XGuyu.after_add_state(self, id)  # 谷雨 addState 包装（原 addState 之后）：谷雨自己倒下就归根
	XTianqiElementEffects.after_add_state(self, id)  # 天启篇元素效果（T480）：旧停手、旧灼伤／麻痹挂上时顶掉元素标记

## T584（O-689）：原版 _Fix_StackOverflow 在 addState 期间把 Game_Battler.refresh 整个吞掉，角色加了压低上限的状态
## （如诛仙 162 舍身剑·燃血 10458 收尾挂的 2720，生命上限×0.01）生命／魔法不夹，要等下一次 setHp／gainHp 才夹，期间能凭旧血量多扛一击。
## 天启篇：锁放开后、这次加状态引发的结算全部跑完（含 XActor.add_state 里百厄成锦觉醒当场去掉减益，T584 R1 修小o P2-1）再看，
## 高于上限就夹回上限；嵌套在别的加状态里（锁还占着）不夹，留给最外层。调用处只在 XActor.add_state 最末。西游档照原版不动；敌人的 refresh 原版就会夹，不经这里。
## false＝天启篇也照原版（不夹）。
static var TQ_ADD_CLAMP := true
func _tq_clamp_after_add() -> void:
	if not TQ_ADD_CLAMP or self is XEnemy or hp <= 0.0 or not XTianqi.active(XState.current):
		return
	var m := mhp
	if hp > m:
		hp = m
	var mm := mmp
	if mp > mm:
		mp = mm


## Game_BattlerBase.addNewState（不查抵抗）：死亡先 die，再进状态表、排序；魔冠的 addNewState 包装在这里。
## 谷雨强制归根被死亡抵抗挡下时也走这里（审查 31 P3-1）
func add_new_state(id: int) -> void:
	if id == 1 and XFleeSpirit.intercept_death(self):
		return
	var was_dead := state_ids.has(1)
	if id == 1:
		XTianqiWeakAffix.note_dying(self)  # 天启篇弱者专属词条（T858）：清状态之前拍快照（没有要用的人不拍）
		hp = 0.0
		# die：clearStates／clearBuffs；异化包装保留疫囊（此刻还没有阵亡状态，算活着）、囚厄接收、绝缘的外来保护等
		XAlienBattle.dying = self
		for sid in state_ids.duplicate():
			if not XResourceContext.permanent(sid) and not XAlienBattle.keeps_state(self, sid):
				state_ids.erase(sid)
				state_turns.erase(sid)
				foe_states_ours.erase(sid)  # T943
				self_costs.erase(sid)  # T1012
				XTianqiSkills.heal_cut_on_clear(self, sid)  # T963 返修 1：倒下清重伤加深层数
		for pid in buffs.size():
			if not XAlienBattle.keeps_buff(self, pid):
				buffs[pid] = 0
				buff_turns[pid] = 0
		XAlienBattle.dying = null
		if not o_hot_cache_revive and hot_at_apply and (self is XEnemy or XActor.passive_state_rebuild):
			# 回退支：被动缓存按新签名重建，krz typestates 表成空表、不脏（角色只在开战后 okadd 真时重建）
			effect_lists.clear()
			effect_snapshot = []
			effect_snapshot_valid = true
		if self is XEnemy:
			XEnemyBook.note_death(self)  # AB_EnemyBook Game_Enemy.die：击败数即时 +1
			XRaven.on_enemy_death(self)  # 渡鸦 Game_Enemy.die 包装：得魂、判铸印
		XRaceBattle.on_death(self)  # 种族 die 包装：清反攻
		XSukuna.on_death(self)  # 宿傩 Game_Actor.die 包装：清战斗数据（领域、适应等状态已随 die 清掉）
		XBlackFlash.on_death(self)  # 黑闪 die 包装：清集中、连闪、觉醒
		XGojo.on_death(self)  # 天启篇五条悟：阵亡清苍印赫印
		XTianqiReid.on_death(self)  # 天启篇轮回者·里德（T915）：记倒下，行动收尾结算转世
		XTianqiFukong.on_death(self)  # 天启篇芙空／咩咩子（T647）：阵亡清战斗内资源
	var restricted := is_restricted()
	if not state_ids.has(id):
		state_ids.append(id)
		_sort_states()
	if FIX_RESTRICT_REMOVE and not restricted and is_restricted():
		on_restrict()
	if id == 1 and not was_dead and state_ids.has(1):
		XDemonCrown.on_death(XState.current, self)  # 魔冠 addNewState 包装：穿着的人新倒下，成长减半
		XTianqiRunewordSigs.on_death(self)  # T680（2O 丹书铁券）：登记本场首位非死期倒下队友（西游档／关开关无动作）


## Game_BattlerBase.resetStateCounts：按状态的回合上下限掷持续回合
func reset_state_counts(id: int, random: XRandomStream = null) -> void:
	var st := XDB.rec("States", id)
	var lo := int(st.get("minTurns", 1))
	var hi := maxi(lo, int(st.get("maxTurns", lo)))
	state_turns[id] = roll_state_duration(lo, hi, random, str(lifecycle_context.get("duration_key", str(id))))

func _add_state(id: int, random: XRandomStream = null) -> void:
	if XDB.rec("States", id).is_empty():
		return
	if bool(XDB.rec("States", id).get("removeByRestriction", false)) and is_restricted():
		return  # isStateAddable 的 isStateRestrict：受限时防御、凌波舞、鸣贝这类加不上
	if XTianqiRunewordSigs.blocks_state(self, id) or XTianqiSuits.blocks_state(self, id):
		return  # T680（2N 镇定）／T778（#181 九天玄女免诅咒类异常）；西游档／关开关恒 false
	if self is XActor and XTianqiWeakB3B.bears(self, id):
		return  # 弱者专属词条 罗琳「无异凡人」（T911）：敌人挂给队友的魅惑、混乱、愤怒由她接走（西游档、条目关着恒假）
	XTianqiSkills.note_put(self, id)  # T952 返修 1：记下这次挂上／刷新
	var fresh := not state_ids.has(id)
	var alien_before = state_turns.get(id) if not fresh else null
	if id == XZhenqi.POJIA_STATE:
		if XTianqi.active(XState.current) and (not XTianqiBrandRealm.daofa_on() or XTianqiBrandRealm.daofa_pojia_turns() <= 0):
			return  # T681 R1（P2-1/P2-3）：天启篇关开关或表配 turns<=0 时不挂破甲状态（西游档不进）
		zq_pojia_rate = XZhenqi.pojia_rate(self)  # 本次行动者有破甲道法时 1−0.5×scale，否则 0.5；天启篇 3C 走 10% 降防（首领减半）
	if id == 1:
		if XFleeSpirit.intercept_death(self):
			return
		if state_ids.has(1) or immortal or traits_set(TRAIT_STATE_RESIST).has(1):
			return
		zq_pojia_rate = 0.5
	if not state_ids.has(id):
		add_new_state(id)
		state_floors.erase(id)  # 新附加从 1 层算起（之前的层数随解除失效）
	var s := XDB.rec("States", id)
	reset_state_counts(id, random)
	XTianqiSkills.heal_cut_on_add(self, id, fresh)  # T963 返修 1：重伤首挂／再中加深（同回合最多加重一次）
	if id == XZhenqi.POJIA_STATE and XTianqiBrandRealm.daofa_on():
		state_turns[id] = XTianqiBrandRealm.daofa_pojia_turns()  # T681 R1（P2-1）：天启篇破甲持续回合读 brand.json pojia.effect.turns
	if id == XAlienBattle.corrosion_id():
		XAlienBattle.sync_corrosion(self)  # 异化 resetStateCounts：沿生命周期时长结算之后同步
	XAlienBattle.on_reset_state(self, id, alien_before)  # 异化 resetStateCounts：附加次数、疫囊回合取较长
	var source := XImportedBalance.acting_battler()
	if source != null:
		state_origins[id] = weakref(source)
	elif fresh and XTianqi.active(XState.current):
		state_origins.erase(id)  # T530 R3（小o P2-7）：天启篇无施加者新挂上的状态不沿用清除前的旧来源；R4（P2-8）西游档不动
	if self is XEnemy:
		XTianqiElements.note_foe_state(self as XEnemy, id, fresh)  # T943
	XTianqiSkillPeak.state_landed(self, id, source)  # T884：几级挂的，和施加者记在同一处
	XTianqiTrumpet.state_added(self, id, source)  # 天启篇号卷三号：自己上的减益回合数 ×1.33
	XTianqiRunewordSigs.on_state_added(self, id, source)  # T680（2N 镇定）：其他控制持续时间 -1 回合（最低 1，西游档／关开关无动作）
	XTianqiSkills.self_cost_on_add(self, id, fresh)  # T1012：自己放招换来的控制记一份，放在回合数全定完之后
	XTianqiSkills.state_cast(id, source)  # T570 R1：普通闪躲每次成功施放给绯红之夜一次保护
	# Game_Battler.addState：新附加的状态 refresh 后由 krz 标 dirty；已有状态（_Fix_StackOverflow 分支）只续回合
	if fresh:
		if lifecycle_context.get("resources") != null:
			refresh_resources(random)
		else:
			param_refresh()
	push_state_result("addedStates", id)
	XTianqiRunewords.note_wire_landed(self)  # T720 R1（P2-2）：仅审计探针开启时确认状态真正上身（常驻零开销）
	if fresh:
		_run_state_effect("apply", s)
		_state_mark_dirty(id)

func roll_state_duration(lo: int, hi: int, random: XRandomStream = null, event_key := "") -> int:
	if lifecycle_context.get("preview", false):
		return floori(0.5 * (hi - lo + 1)) + lo
	if random != null:
		return random.next_int_inclusive(lo, hi, "state_duration", event_key)
	if XState.current != null:
		return XState.current.world_random().next_int_inclusive(lo, hi, "state_duration", event_key)
	if _outside_random == null:
		_outside_random = XRandomStream.create(XRandomStream.hex64(XState._fresh_seed()), "world")
	return _outside_random.next_int_inclusive(lo, hi, "state_duration", event_key)

func remove_state_auto(id: int) -> void:
	_leaving_state = true
	remove_state(id)
	_leaving_state = false

func remove_state(id: int) -> void:
	XActor.state_touch(id)  # 只读窗口缓存（O-348）：写入当场作废（整批加减里按状态的类别只作废会变的表）
	if id == 1 and XGuyu.rooted(self) and XGuyu.internal == 0:
		return  # 谷雨 removeState／revive 包装：归根中去不掉死亡
	if XLiuying.mark_locked(self, id):
		return  # 流萤 Game_Enemy.removeState／eraseState 包装：击破印记不可驱散
	if XAlienBattle.blocks_removal(self, id, _leaving_state):
		return  # 异化疫囊、囚厄、绝缘 removeState 包装：只能自然到期
	if not _leaving_state and XTianqiSkills.self_cost_holds(self, id):
		return  # T1012：自己放招换来的控制，净化、驱散去不掉，只能到期（倒下、战斗结束照清）
	if id == 1 and state_ids.has(id) and hp <= 0.0 and XTianqiHorsemen.blocks_revive(self):
		return  # 天启四骑士：死期死去的人本场不能复活（终焉）
	if id == 1 and state_ids.has(id) and hp <= 0.0 and XTianqiDeathAlien.blocks_revive(self):
		return  # 天启篇死亡线异化：终焉在场的死者、替身换下的、收尸人化形锁住的、丧钟终焉那回合不能复活
	if id == 1 and state_ids.has(id) and hp <= 0.0 and XAlienBattle.route_revive(self):
		return  # 异化 revive 包装（O-108）：连命复活回池，嫁祸的保护者倒下不能复活
	if id == 1 and state_ids.has(id) and hp <= 0.0 and XTianqiQiyinEffects.blocks_revive(self):
		return  # 天启篇灰镰代价：佩戴者不能被复活
	if id == 1 and state_ids.has(id) and hp <= 0.0 and XTianqiBrand.blocks_revive(self):
		return  # 天启篇烙印一条命：过 70% 一场只能被复活一次，过 85% 不能（排在各线之后，不改它们的次序）
	var had := state_ids.has(id)
	if id == 1 and state_ids.has(id) and hp <= 0.0:
		hp = 1.0  # MV removeState(deathStateId) 先 revive，再去除阵亡状态。
		XTianqiFamineAlien.on_revive(self)  # 天启篇饥荒线异化：终焉荒年者在场时这一下回复无效
		XTianqiBrand.on_revive(self)  # 天启篇烙印一条命：记这一场被复活几次
	state_ids.erase(id)
	state_turns.erase(id)
	foe_states_ours.erase(id)  # T943
	if had:
		XTianqiSkills.heal_cut_on_clear(self, id)  # T963 返修 1：到期／净化清重伤加深层数
		XRaceBattle.on_state_removed(self, id)  # 种族：去掉毒鸡汤时清待结算记录
		XLiuying.mark_removed(self, id)  # 流萤：印记被移除时清层
	if id == XZhenqi.POJIA_STATE:
		zq_pojia_rate = 0.5
	# YEP_BuffsStatesCore removeState：不论有没有该状态都清掉它的状态计数（死亡、抵抗等直接去状态的路径不清）
	if state_data.has("_stateCounter"):
		state_data._stateCounter.erase(str(id))
	# Game_Battler.removeState：有该状态才 refresh；krz 的 Game_Enemy.removeState 之后总标 dirty
	if had:
		if lifecycle_context.get("resources") != null:
			refresh_resources(lifecycle_context.get("random"))
		else:
			param_refresh()
		push_state_result("removedStates", id)
		var st := XDB.rec("States", id)
		_run_state_effect("remove", st)
		if _leaving_state:
			_run_state_effect("leave", st)
		state_origins.erase(id)  # remove AND leave still see the original source
	_state_mark_dirty(id)
	XAlienBattle.after_removal(self, id, _leaving_state)

## Game_BattlerBase.stateMotionIndex：按优先级第一个 motion 非 0 的状态（1 abnormal、2 sleep、3 dead；T210 战斗待机动作用）
func state_motion_index() -> int:
	for st in states():
		var m := int(st.get("motion", 0))
		if m != 0:
			return m
	return 0


func _sort_states() -> void:
	# MV：按优先级降序，同优先级按 ID 升序
	state_ids.sort_custom(func(a, b):
		var pa := int(XDB.rec("States", a).get("priority", 0))
		var pb := int(XDB.rec("States", b).get("priority", 0))
		return pa > pb or (pa == pb and a < b))


# ---- 特性 ----
func all_traits() -> Array:
	var out := []
	for o in trait_objects():
		out.append_array(o.get("traits", []))
	return out

func traits_with_id(code: int, id: int) -> Array:
	return all_traits().filter(func(t): return int(t.code) == code and int(t.dataId) == id)

## Game_BattlerBase.debuffRate：特性 12（减益有效度）
func debuff_rate(pid: int) -> float:
	return traits_pi(TRAIT_DEBUFF_RATE, pid)


## MV traitsPi 经 CP_StateFloor（State Added Type: true，正式版启用）改为加算：1＋Σ(值−1)，小于 0 取 0。
## 能力值比率、特殊能力、元素有效度、状态有效度都走这里（正式 traitsPiToSum）。
func traits_pi(code: int, id: int) -> float:
	var v := 1.0
	for t in traits_with_id(code, id):
		v += float(t.value) - 1.0
	return maxf(0.0, v)

func traits_sum(code: int, id: int) -> float:
	var v := 0.0
	for t in traits_with_id(code, id):
		v += float(t.value)
	return v

func traits_sum_all(code: int) -> float:
	var v := 0.0
	for t in all_traits():
		if int(t.code) == code:
			v += float(t.value)
	return v

func traits_set(code: int) -> Array:
	var out := []
	for t in all_traits():
		if int(t.code) == code and not out.has(int(t.dataId)):
			out.append(int(t.dataId))
	return out


# ---- 能力值（MV Game_BattlerBase.param）----
func param_min(i: int) -> float:
	return 1.0 if i == 0 else 0.0

func param_max(_i: int) -> float:
	return 1e30  # 正式版经 YEP_CoreEngine 放开上限

func param_rate(i: int) -> float:
	var r := traits_pi(TRAIT_PARAM, i)
	if self is XEnemy:
		r += XTianqiWeakB5A.slow_fix(self, i)  # 弱者专属词条（T885）：冻疮、敏捷封印和别的减速只算较重的一边；没有这两样恒 0
	return r * XTianqiRunewordSigs.param_rate(self, i) * XTianqiOrbSets.param_rate(self, i) * XTianqiSuits.param_rate(self, i) if self is XEnemy else r  # T680／T764／T778（敌方符文之语／宝珠寒渊／冰冷套装敏捷减益；角色侧在 XActor.param_rate 乘，避免 super 双乘，西游档／关开关恒 1）

func param_buff_rate(i: int) -> float:
	return buffs[i] * 0.25 + 1.0


## 开战（Game_Battler.onBattleStart 标 need_refresh，随后 refreshAllBattlers）：启用缓存，八格变冷后截资源读上限
func param_cache_begin() -> void:
	param_cache_on = true
	param_dirty = true
	param_refresh()

## 战斗结束（inBattle 为假）：不再走缓存
func param_cache_end() -> void:
	param_cache_on = false
	param_dirty = false
	param_cells = []

func param_mark_dirty() -> void:
	XActor.read_touch()  # 只读窗口缓存（O-348）：写入当场作废
	effect_dirty = true
	if param_cache_on:
		param_dirty = true

## T576（O-684）：XResourceContext 里 gain 末尾的标脏（krz gainHp 等之后 need_refresh）。这一步之前只有资源写入，
## 技能表、特性表的输入都没变：只作废只读窗口与跨步保留（同 HP／MP／TP 的写入器），技能表不换代。SKILLS_HOLD 关时同 param_mark_dirty
func param_mark_dirty_resource() -> void:
	if not XActor.SKILLS_HOLD:
		param_mark_dirty()
		return
	XActor._read_gen += 1
	XActor._write_gen += 1
	effect_dirty = true
	if param_cache_on:
		param_dirty = true

## 加减状态末尾的标脏：同 param_mark_dirty，只是整批加减里按状态的类别只作废会变的表（XActor.STATE_BATCH）
func _state_mark_dirty(id: int) -> void:
	XActor.state_touch(id)
	effect_dirty = true
	if param_cache_on:
		param_dirty = true

## 加减一个状态会不会改角色的技能表、特性表（整批加减时哪些表能留到下一步，见 XActor.STATE_BATCH）：
## - STATE_LIGHT：没有特性、也没有挂上／拿掉／到期时要跑的效果（开战自带的状态大多如此，只带确认、受击等时机的效果）——两张表都不变；
## - STATE_TRAITS：有特性但不加技能（特性 43）——特性表变（按特性码取的集合只有用到它那几个码的变），技能表不变；
## - STATE_HARD：其余（加技能的、带挂上／拿掉／到期效果的、阵亡 1、破甲·真气（记录随倍率改写）、查不到的）——按普通写入全部作废。
## 依据：角色的技能表只从状态的特性 43 里读状态（native_skill_ids）；之后的心钢、云裳、异化、渡鸦／米拉、谷雨、屠苏／璇、吞噬、
## 专武吸取、套装、法宝、真气与天启篇的技能视图都不读身上的状态、特性、能力值、HP／MP／TP。特性表读状态只在 trait_objects 的状态段。
## 按状态表对象记，表换了重来；天启篇改写过的状态另记（XTianqiSkills.state_key）。
## T774（奈叶进阶开场卡，仅西游档生效）：无特性、无 remove／leave 效果、apply 效果全为 counter_init 的状态
## （如奈叶领域 1792～1799、1781～1786、1800～1807、1775）只写本人的 _stateCounter，不改技能／装备／特性／其他状态，
## 不再归入 STATE_HARD（不炸 _skills_epoch／_hold_gen／_carry，也不强刷被动缓存）；false 回退为全部归 STATE_HARD。
static var COUNTER_INIT_LIGHT := true
static var _state_counter_init_only := {}

static func _is_counter_init_only(id: int, st: Dictionary) -> bool:
	var key := XTianqiSkills.state_key(id)
	var hit = _state_counter_init_only.get(key)
	if hit != null:
		return bool(hit)
	var traits: Array = st.get("traits", [])
	var ok := id != 1 and id != XZhenqi.POJIA_STATE and not st.is_empty() and traits.is_empty()
	if ok:
		var has_apply := false
		for e in st.get("effects", []):
			var ph := str(e.get("phase", ""))
			if ph in ["remove", "leave"]:
				ok = false
				break
			if ph == "apply":
				if str(e.get("op", "")) != "counter_init":
					ok = false
					break
				has_apply = true
		ok = ok and has_apply
	_state_counter_init_only[key] = ok
	return ok

enum {STATE_LIGHT, STATE_TRAITS, STATE_HARD}
static var _state_classes := {}
static var _state_class_table = null
static func state_class(id: int) -> int:
	var table = XDB._tables.get("States")
	if not is_same(table, _state_class_table):
		_state_class_table = table
		_state_classes = {}
		_state_masks = {}
		_state_counter_init_only = {}
	var ci_light := COUNTER_INIT_LIGHT and (XState.current == null or not XTianqi.active(XState.current))
	var tq := XTianqi.active(XState.current)
	var key := "%s|%d|%d" % [str(XTianqiSkills.state_key(id)), 1 if ci_light else 0, 1 if tq else 0]
	var hit = _state_classes.get(key)
	if hit != null:
		return hit
	var st := state_rec(id)
	var traits: Array = st.get("traits", [])
	var cls := STATE_LIGHT if traits.is_empty() else STATE_TRAITS
	var has_hard_phase := (st.get("effects", []) as Array).any(func(e): return str(e.get("phase", "")) in ["apply", "remove", "leave"])
	if has_hard_phase and ci_light and _is_counter_init_only(id, st):
		has_hard_phase = false
	if id == 1 or id == XZhenqi.POJIA_STATE or st.is_empty() or traits.any(func(t): return int(t.code) == TRAIT_SKILL_ADD) or has_hard_phase:
		cls = STATE_HARD
	if tq and _replace_attack_raw(st) > 0:
		cls = STATE_HARD  # T863：启封道法连击的说明跟着生效的替换普攻走，换普攻的状态增减时技能表要重建
	_state_classes[key] = cls
	var mask := 0
	for t in traits:
		var code := int(t.code)
		mask = -1 if code < 0 or code > 62 else mask | (1 << code)
	_state_masks[XTianqiSkills.state_key(id)] = mask
	return cls

## 状态带的特性码（按位，码 c 在第 c 位；超出 0～62 的算全部）。整批加减时只作废用到这些码的那几项（XActor._carry_slot）
static var _state_masks := {}
static func state_trait_mask(id: int) -> int:
	state_class(id)
	return _state_masks.get(XTianqiSkills.state_key(id), -1)

## 加减状态时跑状态自带的效果。整批加减（XActor.STATE_BATCH）里，效果是任意代码：跑之前把欠着的被动缓存都建好，
## 跑完按「有写入」算（跨步保留的表全部作废）。批外同原来。
## T774：西游档纯 counter_init 状态只写 _stateCounter，不读被动缓存、不改技能与特性，只需推进 _read_gen／_write_gen。
func _run_state_effect(phase: String, st: Dictionary) -> void:
	if XActor._batch_depth > 0 and (st.get("effects", []) as Array).any(func(e): return str(e.get("phase", "")) == phase):
		if phase == "apply" and COUNTER_INIT_LIGHT and (XState.current == null or not XTianqi.active(XState.current)) and _is_counter_init_only(int(st.get("id", 0)), st):
			XStateEffects.run_one(phase, self, st)
			XActor._read_gen += 1  # counter_init 只写 _stateCounter，不改技能／装备／特性：只作废只读能力值窗口，保留 _carry 跨步缓存
			return
		XActor.passive_flush_all()
		XStateEffects.run_one(phase, self, st)
		XActor.read_touch()
	else:
		XStateEffects.run_one(phase, self, st)

## krz Game_Enemy.refresh：need_refresh 为真才让八格变冷，再由原 refresh 截 HP／MP 读上限（生命、魔法上限当场重新填入），最后清 need_refresh。
## 只做缓存这一层，不截资源；截资源的 refresh 是 XResourceContext.refresh（开头调用本函数）。
func param_refresh() -> void:
	if effect_dirty:
		effect_lists.clear()
		effect_snapshot = states().duplicate()
		effect_snapshot_valid = true
		effect_dirty = false
	if not param_cache_on:
		return
	if param_dirty or param_cells.size() != 8:
		param_cells = [null, null, null, null, null, null, null, null]
	param_dirty = false
	param(0)
	param(1)

## 惰性读格：冷格才用 compute 重算并填入
func cached_param(i: int, compute: Callable) -> float:
	if not param_cache_on:
		return compute.call(i)
	if param_cells.size() != 8:
		param_cells = [null, null, null, null, null, null, null, null]
	if param_cells[i] == null:
		param_cells[i] = compute.call(i)
	return param_cells[i]

## T899／T948：状态表的改写换了或切档时，按状态号记的几份都作废；不清的话先读过旧表的状态一直用旧数
static func forget_states() -> void:
	_state_param_cache = {}
	_state_class_table = null
	_state_classes = {}
	_state_masks = {}
	_state_counter_init_only = {}
	_yinyue_2521 = {}
	XActor._state_passive_table = null
	XActor._state_passive_cache = {}

## G_StateParam（未装 YEP_BaseParamControl 的分支）：(基础＋加值)×比率×强化率 之后再加状态备注 <G_ShuXing> 的固定值
func param(i: int) -> float:
	var v0 := param_base(i) + param_plus(i)
	var v := v0 * (param_rate(i) * param_buff_rate(i))
	v += param_state(i, v, v0)
	return roundf(clampf(v, param_min(i), param_max(i)))

## T889：能力值没夹到 0 之前是多少（抗性被减过头时要知道负了多少，XTianqiResist.resist_of）
func param_unclamped(i: int) -> float:
	var v0 := param_base(i) + param_plus(i)
	var v := v0 * param_rate(i) * param_buff_rate(i)
	return roundf(v + param_state(i, v, v0))

## G_StateParam paramState：各状态 <G_ShuXing> 的固定值 × 层数之和。层数取 YEP 状态计数（state_data._stateCounter，
## 状态脚本写入）；v0.62.05 起每个状态只乘自己的层数（state_js_probe counter.carry；v0.28 的层数变量在循环外，会连带后面的状态）。
## pre：这一项在加状态固定值之前的数（T228：天启篇期四把固定值换成 pre 的百分比，XTianqiBase.shuxing_value；关着不读它）
static var _state_param_cache := {}
## orig：基础＋加值（T946 叠加下限用；不传按 pre 算）
func param_state(i: int, pre := 0.0, orig := 0.0) -> float:
	# G_StateParam（v0.62.05）：每个状态只乘自己的层数（_stateCounter），没有层数按 1 层（旧版 ceng 放在循环外会连带后面的状态）
	var v := 0.0
	var counters: Dictionary = state_data.get("_stateCounter", {})
	var shux := XTianqiBase.shuxing_on()
	for id in state_ids:
		var key := XTianqiSkills.state_key(id)  # 天启篇改写过的状态另存一份
		if not _state_param_cache.has(key):
			_state_param_cache[key] = XPower.state_params(XDB.rec("States", id))
		var raw := float(_state_param_cache[key][i])
		if raw == 0.0:
			continue
		var ceng := XStateEffects._truthy_number(counters.get(str(id)))
		if ceng == 0.0:
			ceng = 1.0
		if shux:
			v += XTianqiBase.shuxing_value(int(id), i, raw, pre, ceng)  # 层数一起传进去，乘完再取整（T228 R1）
		else:
			v += raw * ceng
	return XTianqiBase.shuxing_floor(i, v, pre, orig) if shux else v

func xparam(i: int) -> float:
	return traits_sum(TRAIT_XPARAM, i)

func sparam(i: int) -> float:
	var v := traits_pi(TRAIT_SPARAM, i)
	if i == 6 or i == 7:
		return additive_rate(TRAIT_SPARAM, i, v, [])
	return v


# ---- 元素 ----
## 额外的承伤倍率（角色被动 passiveELEMxx），子类提供。
func passive_element_values(_e: int) -> Array:
	return []

static var _element_rate_save_stack: Array = []

## 在显式战斗档上下文中读取目标元素有效度（保留 element_rate(e) 单参签名与子类覆写兼容）
static func element_rate_in(b: XBattler, e: int, save_ctx) -> float:
	if b == null:
		return 1.0
	_element_rate_save_stack.append(save_ctx)
	var r := b.element_rate(e)
	_element_rate_save_stack.pop_back()
	return r

func element_rate(e: int) -> float:
	var ctx_save = _element_rate_save_stack[-1] if not _element_rate_save_stack.is_empty() else XState.current
	if self is XEnemy and ctx_save != null and XTianqiElements.deck_on(ctx_save):
		return XTianqiElements.with_foe_states(self as XEnemy, e, XTianqiElements.static_enemy_rate(self as XEnemy, e, ctx_save))
	if self is XActor and ctx_save != null and XTianqi.active(ctx_save) and XTianqiLedger.ELEM_RESIST_CAP:
		return XTianqiLedger.actor_element_rate(self as XActor, e)
	# 原生链（MV 连乘＋dsPassiveSkill 再乘被动）得到 current，再交给加算池
	var passive := passive_element_values(e)
	var current := traits_pi(TRAIT_ELEMENT_RATE, e)
	# YEP_ElementCore：吸收的元素在倍率为正时降 200%（不是取反），至少吸收 0.01%
	if current > 0.0 and is_absorb_element(e):
		current = minf(current - 2.0, -0.01)
	for p in passive:
		current *= p
	return XYomiJingliu.element_rate(self, e, additive_rate(TRAIT_ELEMENT_RATE, e, current, passive))  # 镜流裂隙演化：寒冰 +0.0111

## 正式版的加算池（installDamageElementRuntime.additiveRate）：多项抗性/减伤按 1+Σ(v-1) 相加，
## 不再连乘；任意一项为 0 视为免疫；敌人不低于 min(0.01, 连乘)。
func additive_rate(code: int, id: int, current: float, passive: Array) -> float:
	var values: Array = traits_with_id(code, id).map(func(t): return float(t.value))
	var passive_product := 1.0
	for p in passive:
		values.append(p)
		passive_product *= p
	if current == 0.0 and is_actor():
		return 0.0
	if values.is_empty():
		return current
	if values.any(func(v): return v == 0.0):
		return 0.0
	var pure := 1.0
	var sum := 1.0
	for v in values:
		pure *= v
		sum = sum + v - 1.0
	if current == 0.0:
		return maxf(minf(0.01, pure), sum)
	var product := traits_pi(code, id) * passive_product
	if current < 0.0:
		if is_absorb_element(id) and product > 0.0:
			return minf(sum - 2.0 + (current - (product - 2.0)), -0.01)
		return current
	var r := sum + current - product
	if not is_actor():
		var low := minf(0.01, product)
		if r < low:
			return low
	return maxf(0.0, r)

## YEP_ElementCore isAbsorbElement：特性对象（角色、职业、装备、状态；敌人、状态）备注
## <Element Absorb: x>、<Element Absorb: x, x>、<Element Absorb: x to y>、<Element Absorb: 名字, 名字>
static var _absorb_cache := {}
func is_absorb_element(e: int) -> bool:
	if self is XEnemy and XTianqiElements.deck_on():
		return false
	if self is XActor and XTianqiLedger.elem_resist_cap_on():
		return false
	for o in trait_objects():
		var note := str(o.get("note", ""))
		if note == "":
			continue
		if not _absorb_cache.has(note):
			_absorb_cache[note] = _parse_element_absorb(note)
		if _absorb_cache[note].has(e):
			return true
	return false

static func _parse_element_absorb(note: String) -> Array:
	var out := []
	var names := {}
	var elements: Array = XDB.system().get("elements", [])
	for i in range(elements.size()):
		names[str(elements[i]).to_upper()] = i
	for line in note.split("\n"):
		var m := RegEx.create_from_string("(?i)<(?:ELEMENT ABSORB):[ ]*(\\d+(?:\\s*,\\s*\\d+)*)>").search(line)
		if m:
			for n in m.get_string(1).split(","):
				out.append(int(n.strip_edges()))
			continue
		m = RegEx.create_from_string("(?i)<(?:ELEMENT ABSORB):[ ](\\d+)[ ](?:THROUGH|to)[ ](\\d+)>").search(line)
		if m:
			for i in range(int(m.get_string(1)), int(m.get_string(2)) + 1):
				out.append(i)
			continue
		m = RegEx.create_from_string("(?i)<(?:ELEMENT ABSORB):[ ](.*)>").search(line)
		if m:
			for n in m.get_string(1).split(","):
				var id := int(names.get(n.to_upper().strip_edges(), 0))
				if id > 0:
					out.append(id)
	return out

## Game_BattlerBase.attackStates／attackStatesRate（特性 32）；角色另加 dsPassiveSkill passiveATKST（XActor）
func attack_states() -> Array:
	return traits_set(TRAIT_ATTACK_STATE)

func attack_states_rate(id: int) -> float:
	return traits_sum(TRAIT_ATTACK_STATE, id)

## Game_BattlerBase.attackTimesAdd：普攻追加次数（特性 34，不小于 0）；角色另加道法「连击」
func attack_times_add() -> float:
	return maxf(traits_sum_all(TRAIT_ATTACK_TIMES), 0.0)

## YEP_WeaponUnleash attackSkillId：按 replace_attack_objects() 的顺序找第一个 <Replace Attack: x>，都没有是技能 1。
## 原版把找到的号缓存到下次 refresh（只在忘记技能而没 refresh 时与即时查不同，正式流程碰不到），这里每次即时查。
## ATTACK_ID_MEMO（O-625，T293 战斗提速）：角色在只读窗口（O-348）里同一代只查一次——逐个状态／装备／技能的备注按整串查表，
## 一次约 70～100 µs，一段伤害里天启篇钩子要问三四次 is_attack。记在 XActor._read_memo，换代即丢。换代来源（refresh_passive 本身不换代）：
## 加减状态（state_touch）、clear_states、param_mark_dirty、学／忘技能、HP／MP／TP 写入、公式帧进出（XAlienBattle.push／pop_formula，FRAME_TOUCH_LAZY 时只在帧改得了能力值读法时）、XEquipment.change（换装当场）；
## 换装走 XEquipment.preview（read_touch）、XEquipment.change（末尾写 hp／mp）、init_equips／release_unequippable（卸了东西时）／release_to_party。
## 直接改 equips[] 又不走这些路径的不换代（与 skills()／特性表的窗口记忆同一前提）。键带 _cat_bare（小猫剑圣空手时装备表、技能表不同）；角色自己的包装（甚尔形态、宿傩、屠苏武具态）在 XActor 里、
## 不进记忆，照旧每次现算。窗口外、敌人照旧每次即时查。false＝回退（每次即时查）。XIYOU_READ_VERIFY=1 时每次命中都重算比对。
static var ATTACK_ID_MEMO := true

func attack_skill_id() -> int:
	if ATTACK_ID_MEMO and XActor.READ_MEMO and XActor._read_depth > 0 and self is XActor:
		var m: Dictionary = (self as XActor)._read_memo()
		var key := "ra1" if (self as XActor)._cat_bare else "ra0"
		if m.has(key):
			if XActor.READ_VERIFY:
				(self as XActor)._read_verify("attack_skill_id", m[key], _attack_skill_id_now())
			return int(m[key])
		var gen := XActor._read_gen
		var fresh := _attack_skill_id_now()
		if gen == XActor._read_gen:  # 算的过程里有写入就不记
			m[key] = fresh
		return fresh
	return _attack_skill_id_now()

func _attack_skill_id_now() -> int:
	for o in replace_attack_objects():
		var id := replace_attack_of(o)
		if id > 0:
			return id
	return ATTACK_SKILL_ID

## Game_Battler.replaceAttackSkillId：状态；敌人再看敌人本身（XEnemy），角色另见 XActor
func replace_attack_objects() -> Array:
	return states()

## Game_Action.isAttack：这一招是不是此刻的「攻击」（item === $dataSkills[attackSkillId()]，物品恒否）；
## 异化投影（逆祷等，item() 是副本）不是同一个对象，恒否
func is_attack(item: Dictionary) -> bool:
	return not item.is_empty() and not XBattleLogic.is_item(item) and (int(item.get("id", 0)) == attack_skill_id() or XTianqiAttackLine.is_form(self, int(item.get("id", 0)))) and not item.has("_alienMode")

## O-478：替换后的普攻（<Replace Attack: x>、甚尔形态、宿傩等）按技能自己的动作演出；false＝原版（isAttack 就挥武器、不放施法动画）
static var REPLACED_ATTACK_OWN_MOTION := true
## 不跟上面开关走、始终照原版挥武器的替换技能：甚尔四形态主技能（游云／万里锁／释魂刀／天逆鉾，挥咒具是设定，协调 11-15 定）、
## 宿傩普攻 10238 咒力体术（运行时恒为普攻，体术挥拳同理）
static var OWN_MOTION_EXCLUDE := [10216, 10217, 10218, 10219, 10238]

## 演出上按「攻击」走（performAttack 挥武器／武器图、castAnimation 不放）：原版就是 is_attack。
## 开关开时，普攻被替换成带技能类型（stypeId>0）的技能，就按普通技能演出（施法／技能动作、施放动画）；
## 没被替换（技能 1）或替换成无技能类型的「攻击」类技能（飞镖、苦无等 stypeId 0）照旧挥武器。只管演出，结算一律看 is_attack。
func attack_motion(item: Dictionary) -> bool:
	if not is_attack(item):
		return false
	if not REPLACED_ATTACK_OWN_MOTION or int(item.get("id", 0)) == ATTACK_SKILL_ID or OWN_MOTION_EXCLUDE.has(int(item.get("id", 0))):
		return true
	return int(item.get("stypeId", 0)) <= 0

## 普通攻击技能记录（指令窗、自动战斗与不能用时的退回用它）
func attack_skill() -> Dictionary:
	return XDB.rec("Skills", attack_skill_id())

const ATTACK_SKILL_ID := 1
static var _replace_attack_cache := {}
static var _replace_attack_line := RegEx.create_from_string("(?i)<(?:ATTACK REPLACE|REPLACE ATTACK):[ ](.*)>")
static var _first_number := RegEx.create_from_string("(\\d+)")

## O-548（T074）：原版 MOD 数据错——夏娜专武贽殿遮那（武器 77）、天外天·贽殿遮那（83）写成 <Replace Attack: 5769>＋<Weapon Unleash 100%: 5769>，
## 5769 是科比的被动「8秒肘击24下」（occasion 3 永不可用），说明写的「普攻变为天破壤碎」实为 10556。开：只对这两把把 5769 换成 10556、
## 去掉 5769 的武器解放（与天启篇 skill_rework weapon:77／83 同口径）；关：逐字照原版（普攻显示成八秒肘击且用不了）
static var SHANA_ZHUANWU_ATTACK_FIX := true
const SHANA_ZHUANWU_WEAPONS := [77, 83]
const SHANA_WRONG_ATTACK := 5769
const SHANA_TIANPO := 10556

static func _is_shana_zhuanwu(o: Dictionary) -> bool:
	return SHANA_ZHUANWU_ATTACK_FIX and o.has("wtypeId") and SHANA_ZHUANWU_WEAPONS.has(int(o.get("base", o.get("id", 0))))

## DataManager.processWULNotetags1：逐行认 <Replace Attack: x>／<Attack Replace: x>，取里面第一串数字（技能名写法正式数据没用到，不认）；
## 多行时后写的盖前面的
static func replace_attack_of(o) -> int:
	var id := _replace_attack_raw(o)
	if id == SHANA_WRONG_ATTACK and _is_shana_zhuanwu(o):
		return SHANA_TIANPO
	return id

static func _replace_attack_raw(o) -> int:
	if not o is Dictionary:
		return 0
	var note := str(o.get("note", ""))
	if note == "":
		return 0
	if _replace_attack_cache.has(note):
		return _replace_attack_cache[note]
	var id := 0
	for line in note.split("\n"):
		var m := _replace_attack_line.search(line)
		if m:
			var n := _first_number.search(m.get_string(1))
			if n:
				id = int(n.get_string(1))
	_replace_attack_cache[note] = id
	return id

## Game_Battler.weaponUnleashes：状态；角色另见 XActor（装备 → 职业 → 角色，不看技能），敌人另见 XEnemy
func weapon_unleash_objects() -> Array:
	return states()

## 按来源顺序逐条列出 <Weapon Unleash x%: 技能>：[技能号, 几率]（加成 <Weapon Unleash: ±x%> 与自定义写法正式数据没用到，不认）
func weapon_unleashes() -> Array:
	var out := []
	for o in weapon_unleash_objects():
		out.append_array(weapon_unleash_of(o))
	return out

static var _weapon_unleash_cache := {}
static var _weapon_unleash_line := RegEx.create_from_string("(?i)<WEAPON UNLEASH[ ](\\d+)([%％]):[ ](.*)>")

## DataManager.processWULNotetags1：逐行认 <Weapon Unleash x%: 技能>，几率 x×0.01，技能取名字里第一串数字（技能名写法正式数据没用到，不认）
static func weapon_unleash_of(o) -> Array:
	var out := _weapon_unleash_raw(o)
	if not out.is_empty() and _is_shana_zhuanwu(o):
		return out.filter(func(u): return int(u[0]) != SHANA_WRONG_ATTACK)
	return out

static func _weapon_unleash_raw(o) -> Array:
	if not o is Dictionary:
		return []
	var note := str(o.get("note", ""))
	if note == "":
		return []
	if _weapon_unleash_cache.has(note):
		return _weapon_unleash_cache[note]
	var out := []
	for line in note.split("\n"):
		var m := _weapon_unleash_line.search(line)
		if m:
			var n := _first_number.search(m.get_string(3))
			if n:
				out.append([int(n.get_string(1)), float(m.get_string(1)) * 0.01])
	_weapon_unleash_cache[note] = out
	return out

## Game_BattlerBase.actionPlusSet：各「追加行动」特性（61 号 0）的几率；角色另加道法「分神」[1]
func action_plus_set() -> Array:
	var out := []
	for t in all_traits():
		if int(t.code) == 61 and int(t.dataId) == 0:
			out.append(float(t.value))
	return out

## 特殊旗标（62）：2 掩护、3 保留 TP；角色另加 dsPassiveSkill passiveSUBS／passivePRETP。掩护还要能行动（BattleLogic 判）
func is_substitute() -> bool:
	return traits_set(62).has(2)

func is_preserve_tp() -> bool:
	return traits_set(62).has(3)

## Game_BattlerBase.attackElements：只取特性 31，可为空（无特性 31 的敌人普攻无属性）；角色的空手物理见 XActor。
func attack_elements() -> Array:
	return traits_set(TRAIT_ATTACK_ELEMENT)


# ---- 资源 ----
## 正式 rpg_οbjects.js 的 maxTp 为 200（角色另有 dsPassiveSkill passiveEXTTP）。
func max_tp() -> float:
	return 200.0


## Game_Battler.refresh：夹资源并同步阵亡状态（序列 HP + 恢复时也必须去除阵亡）。
func refresh_resources(random: XRandomStream = null) -> void:
	var context: XResourceContext = lifecycle_context.get("resources")
	var root := context == null
	if root:
		context = XResourceContext.new()
		context.random = random
		context.seed_result(self, runtime_result)
	context.refresh(self)
	if root:
		runtime_result = context.result(self).duplicate(true)


## YEP_BuffsStatesCore：默认层数 4、绝对上限 8，加上状态／角色／职业／装备／敌人备注的 <Max 能力 Buff/Debuff: ±N>。
func buff_limit(pid: int, positive: bool) -> int:
	var p := XDB.plugin("YEP_BuffsStatesCore")
	var limit := int(p.get("Default Limit", "2"))
	var tag := "BUFF" if positive else "DEBUFF"
	for obj in trait_objects():
		var bonus := 0
		for m in RegEx.create_from_string("(?i)<MAX (.*) " + tag + ": ([+-]\\d+)>").search_all(str(obj.get("note", ""))):
			if XActionSequence.PARAMS.get(m.get_string(1).to_upper(), -1) == pid:
				bonus = int(m.get_string(2))
		limit += bonus
	return clampi(limit, 1, int(p.get("Maximum Limit", "8"))) * (1 if positive else -1)


## Game_BattlerBase.clearStates（PermanentState 保留 <Permanent>）：不 refresh、不标 dirty
func clear_states() -> void:
	XActor.read_touch()  # 只读窗口缓存（O-348）：写入当场作废
	for sid in state_ids.duplicate():
		if XLiuying.mark_locked(self, sid):
			continue  # 流萤 Game_Enemy.clearStates 包装：战斗中击破印记与层数保留
		if not XResourceContext.permanent(sid) and not XAlienBattle.keeps_state(self, sid):
			state_ids.erase(sid)
			state_turns.erase(sid)
			foe_states_ours.erase(sid)  # T943
			self_costs.erase(sid)  # T1012
			if XTianqi.active(XState.current):
				state_origins.erase(sid)  # T530 R3（小o P2-7）：天启篇清状态时来源一并清；R4（P2-8）西游档保留，React 热缓存要读施加者
			XTianqiSkills.heal_cut_on_clear(self, sid)  # T963 返修 1：清状态时清重伤加深层数
			XRaceBattle.on_state_removed(self, sid)


## Game_BattlerBase.recoverAll：清状态后按（可能是旧缓存的）上限回满，YEP_BattleEngineCore 再 refresh（只消费 dirty，不截资源）
func recover_all() -> void:
	if XGuyu.rooted(self) and XGuyu.internal == 0:
		return  # 谷雨 recoverAll 包装：归根中无效
	clear_states()
	resource_death_blocked = false
	hp = mhp
	mp = mmp
	param_refresh()

func is_dead() -> bool:
	return XGuyu.rooted(self) or state_ids.has(1) or (hp <= 0.0 and not immortal and not resource_death_blocked and not traits_set(TRAIT_STATE_RESIST).has(1))

func is_alive() -> bool:
	return not is_dead()

func hp_rate() -> float:
	return hp / maxf(mhp, 1.0)
