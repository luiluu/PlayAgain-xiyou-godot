class_name XTianqiRelicFx
extends RefCounted
## 【cc·天启篇·T1027·未经审查】专属法宝特效（设计《启封_专属法宝特效_设计_v0.2》第九节，Kyo D577 点头）。
## 第一批 A＋B＋C 共 18 件（T1027）；第二批 D＋E 共 16 件（T1028）。
## - 只在启封档、期四角色卡开着时生效；只认本人身上穿着的那一件（worn）。别人穿、没穿、西游档都不动。
## - 卡面在 skill_rework.json 的 tune.T1022.gear；炭治郎、希格雯、金狐的「下一招」加成写在 actors.conds／skills.crit_if，读这里挂的状态。
## - 这场战斗里的次数、冷却存在战斗对象上（fx），换一场就没了；挂的状态战斗结束就掉。
## - 主招的结算放在行动最后（act_end）：回响、追加、反击都算完了才挂状态、给盾、反击，所以它们不会多给一份。
## 开关：XTianqiBase.TUNE_T1022＝false 后 XTianqiSkills.reload_table()，整批关掉。

# 角色号 → 法宝底号
const RELIC := {93: 4528, 98: 4526, 120: 4567,
	81: 3638, 117: 4556, 129: 4568, 131: 4570, 162: 123,
	88: 1905, 92: 4518, 95: 4522, 100: 4559, 103: 4527, 107: 4571, 123: 4576, 158: 119, 159: 120, 164: 125,
	74: 3832, 82: 3639, 109: 4573, 122: 4575, 148: 139, 149: 138, 176: 4047,
	85: 4515, 96: 4558, 101: 4560, 104: 3550, 115: 4561, 119: 4566, 127: 4562, 130: 4569}
static var quiet_shield := false  # 正在自扣，护盾击破不算
const HANNYA := 3834  # 朵莉亚的第二件：般若

# 挂的状态（skill_rework.json 的 states／new_states）
const ST_SUN := 11721      # 日息：刚放过日之呼吸，下一招水之呼吸 +15%
const ST_WATER := 11722    # 水息
const ST_MOON := 11723     # 月华：下一次灵狐之箭必定暴击
const ST_CARE := 11724     # 心弦：下一次伤害版水疗法／注射 +15%
const ST_READ := 11725     # 余读：下次受击 −25%
const ST_SAKURA := 11726   # 樱闪：闪避 +10%，闪避回 TP
const ST_FLASH := 11727    # 飞雷印：闪避下次非必中单体攻击
const ST_COIL := 11728     # 电磁障：下次受敌方攻击 −40%
const ST_SEASON := 11729   # 移时：本回合「落尘定相笑」按换过的季节放
const ST_STAR := 11730     # 星锤印：对记住的那个目标，下次「丢你」暴击率 +50%
const ST_LIFE_GATE := 10816  # 生门（云霄挂给敌人）
const ST_FIVE := 1828        # 五绝护体
const ST_UNDYING := 2554     # 不死之躯（琴里不灭之躯开战给的）

const SUN := [7097, 7098, 7101, 7102, 7103, 7104, 7106, 7107, 7108, 7110]
const WATER := [7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129]
const ARROW := 7074
const MOON_DANCE := 7072
const HYDRO_HEAL := 5623
const HYDRO_HIT := [5622, 5624, 5625]
const BLEED := [4825, 4826, 4827]        # 道友请留步、慢走、上路
const DOMAINS := [5781, 6257, 6259]      # 蔷薇、速度、神话领域
const SELF_CUT := [5633, 5635, 5637]     # 即兴碎拨、独奏风暴、随性伴音
const BURN_BLOOD := 10458                # 舍身剑·燃血
const DRUM := 5646                       # 基础重鼓

const LEIQIE := [5888, 5889, 5890]       # 雷切、神威雷切、须佐能乎*神威雷切
const SAKURA_FIRE := 7006                # 八重火恒
const FLY_GOD := 7089                    # 飞雷神
const COIN := 10750                      # 超电磁炮·硬币
const HORSE := 6037                      # 怒马凌关
const UNDYING := 10052                   # 不灭之躯
const VAR_FIRE := 1510                   # 琴里火力值
const FORMS := [[10566, 2773], [10565, 2773], [10564, 2772], [10563, 2771]]  # [招, 复活后的状态]。学会超蓝（10566）时前三招已忘掉，照超赛3；不进超蓝
const FORM_STATES := [2567, 2770, 2771, 2772, 2773, 2774]     # 界王拳两档、超赛三档、超蓝

const READ_MP_PCT := 10
const READ_CUT := 25
const COIL_CUT := 40
const DODGE_TP := 15
const GATE_CUT := 15
const FIVE_CUT := 15
const HORSE_COST_PCT := 50               # 自损 20% → 10%
const SHARE_PCT := 30
const FLASH_GAP := 3                     # 每 3 回合限 1 次
const FIRE_NEED := 500
const REVIVE_PCT := 30

const BLEED_SHIELD_PCT := 50
const DOMAIN_SHIELD_PCT := 8
const DOMAIN_TP := 5
const CUT_SHIELD_PCT := 50
const BURN_SHIELD_PCT := 12
const DRUM_TP := 10
const DRUM_GAP := 2                      # 每 2 回合限 1 次

# D 类
const DRAGON := 2613                     # 升龙霸
const CALM := 266                        # 凝神
const POOL_GAP := 2
const POOL_TP := 10
const SEASONS := [4938, 4939, 4940, 4941]  # 落尘定相笑：春、夏、秋、冬
const SEASON_NAMES := ["春", "夏", "秋", "冬"]
const SHIFT := 11715                     # 移时
const ELBOW := 5762                      # 无情铁肘
const ELBOW_RAGE := 5764                 # 暴怒肘击
const ELBOW_TP := [0, 0, 10, 20]         # 第几次连着放 → 多回的 TP
const BLADES := [6021, 6022, 6023, 6024, 6025, 6026, 6027, 6028, 6039]  # 狂刀的刀招
const BLADE_TP := 50
const BLADE_KINDS := 3
const MOON_FANG := 10551                 # 月牙天冲
const BANKAI := [10540, 10528, 10539]    # 卍解-月牙天冲、卍解-真月牙天冲、王虚的闪光
const FANG_CUT := 10
const FANG_MAX := 3
const SPELLS := [9954, 9955, 9956, 9957, 9958, 9959, 9960, 9961, 9962, 9963, 9964, 9965, 9966, 9967]  # 单放法术、三连、钢琴卡
const SPELL_ULT := [9959, 9960]          # 混沌陨石、阳炎冲击
const SPELL_NEED := 3

# E 类
const CORE := 1306                       # 爱莉「崩坏能」
const CORE_PCT := 10
const POOL := 1121                       # 泳池
const TIDE_AGAIN := 8153                 # 逐浪·再施放
const SONG_AGAIN := 8151                 # 欢歌·再施放
const ICE := 3
const SCISSOR := 5576                    # 金蛟剪·断魂
const TWIN := 5577                       # 双蛟逐月
const SCISSOR_CRITS := 3
const SCISSOR_GAP := 3
const FIRE_STEP := [7485, 7508]          # 红尘一步·烽火无尽
const FIRE_CHAIN := [7486, 7487]         # 红尘轮回、回旋天地
const VAR_SWORD := 1165                  # 剑思
const SWORD_FULL := 10
const SWORD_LEFT := 5
const SWORD_CE := [1406, 1408]           # 烽火无尽的公共事件：加剑思、参悟、冉冉纤尘
const METEOR := 5758                     # 流星锤
const THROW := 5757                      # 丢你
const STAR_CRI := 0.5
const STAR_GAP := 4
const ANON_TP := 5
const ANON_MAX := 2                      # 每回合最多几次
const FOX := 1527                        # 狐火
const ALL_IN := 5725                     # 全力以赴
const CALM_SONG := 5658                  # 和声安抚
const HALF := 50                         # 追加的那一招只打一半


static func on(s = null) -> bool:
	return XTianqiBase.TUNE_T1022 and XTianqiSkills.cards_flag() and XTianqiSkills.cards_on() and XTianqi.active(s if s != null else XState.current)


## 本人身上穿着自己那件专属法宝
static func worn(u, actor: int, base := 0) -> bool:
	return u is XActor and int(u.actor_id) == actor and on() and XTianqiSkills.owns(u, "armor:%d" % (base if base > 0 else int(RELIC[actor])))


## 本场的次数、冷却
static func fx(logic) -> Dictionary:
	if not logic.has_meta("relic_fx"):
		logic.set_meta("relic_fx", {})
	return logic.get_meta("relic_fx")


## 主动那一招真正出手时开帧（XBattleLogic._execute_body，变招之后）。强制行动、追加、反击都不开
static func begin(logic, u, skill: Dictionary, primary: bool) -> void:
	if not primary or not on(logic.state):
		return
	fx(logic).erase("sword_hold")
	fx(logic).act = {"u": u, "skill": skill, "calm": _has(u, CALM), "sword": float(logic.state.variable(VAR_SWORD)) >= SWORD_FULL}


## 每 gap 回合限 1 次：到点了就记下这一次
static func _once(logic, key: String, gap: int) -> bool:
	var f := fx(logic)
	if int(logic.turn) - int(f.get(key, -gap)) < gap:
		return false
	f[key] = int(logic.turn)
	return true


static func _tp(logic, b, v: int) -> void:
	b.tp = float(b.tp) + XTianqiFamineAlien.tp_gain(logic, b, v)


static func _has(b, id: int) -> bool:
	return b.state_ids.has(id)


static func _drop(logic, b, id: int) -> void:
	if _has(b, id):
		logic._state_remove(b, id, true)


## 轮到自己、出手之前（XBattleLogic._act_body，被控跳过也算）：上一次行动留下的「1 回合」到此为止。
## 不用状态自带的行动计数：复制招、公共事件放的招也会减它
static func turn_begin(logic, u) -> void:
	if not (u is XActor) or not on(logic.state):
		return
	_drop(logic, u, ST_READ)
	_drop(logic, u, ST_SAKURA)
	if int(u.actor_id) == 88:
		fx(logic).erase("leiqie")


## 一次行动全部结算完（XBattleLogic._act_body 末尾）。skill＝主招；没放成（被控、被跳过）为 null
static func act_end(logic, u, skill) -> Array:
	var logs := []
	if not on(logic.state):
		return logs
	var act: Dictionary = fx(logic).get("act", {})
	fx(logic).erase("act")
	if u is XActor and u.is_alive() and skill is Dictionary and not XBattleLogic.is_item(skill):
		_cast_done(logic, u, int(skill.get("id", 0)), logs)
		_cast_done_d(logic, u, act if not act.is_empty() and is_same(act.u, u) else {"u": u, "skill": skill}, logs)
		if not act.is_empty() and is_same(act.u, u):
			_cast_done_e(logic, u, act, logs)
	if u is XActor and not act.is_empty() and is_same(act.u, u):
		_mates(logic, u, act, logs)
	_anon(logic)
	_drum(logic, logs)
	settle(logic)
	logs.append_array(flush(logic))
	return logs


## 这次攻击打完：挨过一次就解除的状态、三笠的「本次攻击免疫」都到此为止（回合末再收一次，管公共事件放的招）
static func settle(logic) -> void:
	var f := fx(logic)
	for t in f.get("hit", {}):
		_drop(logic, t, ST_READ)
		_drop(logic, t, ST_COIL)
	for t in f.get("dodged", {}):
		_drop(logic, t, ST_FLASH)
	f.erase("hit")
	f.erase("dodged")
	f.erase("immune")


static func _mark(logic, key: String, t) -> void:
	var f := fx(logic)
	if not f.has(key):
		f[key] = {}
	f[key][t] = true


## 自己放完一招
static func _cast_done(logic, u, id: int, _logs: Array) -> void:
	match int(u.actor_id):
		88:  # 复制招由公共事件在行动之后放出，放出来时看这个记号（copied）
			fx(logic).leiqie = LEIQIE.has(id)
		92:
			if id == SAKURA_FIRE and worn(u, 92):
				logic._state_add(u, ST_SAKURA)
		103:
			if id == FLY_GOD and worn(u, 103):
				_flash(logic, u)
		158:
			if id == COIN and worn(u, 158):
				logic._state_add(u, ST_COIL)
		93:
			if worn(u, 93):  # 日、水只留最近放的那一种；功能招不打断
				if SUN.has(id):
					_drop(logic, u, ST_WATER)
					logic._state_add(u, ST_SUN)
				elif WATER.has(id):
					_drop(logic, u, ST_SUN)
					logic._state_add(u, ST_WATER)
		98:
			if id == ARROW:
				_drop(logic, u, ST_MOON)
			elif id == MOON_DANCE and worn(u, 98):
				logic._state_add(u, ST_MOON)
		120:
			if HYDRO_HIT.has(id):
				_drop(logic, u, ST_CARE)
			elif id == HYDRO_HEAL and worn(u, 120):
				logic._state_add(u, ST_CARE)
		117:
			if DOMAINS.has(id) and worn(u, 117) and int(fx(logic).get("domain", -1)) != int(logic.turn):
				fx(logic).domain = int(logic.turn)
				for t in logic.alive(logic.actors):
					_give_shield(u, t, float(u.mhp) * DOMAIN_SHIELD_PCT / 100.0)
					_tp(logic, t, DOMAIN_TP)
		162:
			if id == BURN_BLOOD and worn(u, 162):  # 这时生命已经降到 1 点（XTianqiSkills.end_action）
				_give_shield(u, u, float(u.mhp) * BURN_SHIELD_PCT / 100.0)


## 给盾：同技能卡的护盾（XTianqiSkills.after_formula），吃施放者的护盾加成
static func _give_shield(u, t, value: float) -> void:
	var v := floorf(value * XTianqiRunewords.battle_shield_mult(u))
	if v <= 0.0:
		return
	XTianqiRunewordSigs.set_shield_caster(u)
	t.add_shield(v)
	XTianqiRunewordSigs.set_shield_caster(null)


## 豹鸣：扣血最低留 1 点（XBattleLogic._apply_effect 效果码 11 扣血前问）
static func bleed(u, t, skill: Dictionary, v: float) -> float:
	return maxf(v, minf(0.0, 1.0 - float(t.hp))) if v < 0.0 and BLEED.has(int(skill.get("id", 0))) and worn(u, 81) else v


## 豹鸣：按实际掉的生命给盾
static func bled(u, t, skill: Dictionary, lost: float) -> void:
	if lost > 0.0 and BLEED.has(int(skill.get("id", 0))) and worn(u, 81):
		_give_shield(u, t, lost * BLEED_SHIELD_PCT / 100.0)


## 碎音冷瑶：付完生命消耗（XBattleLogic.pay_hp）。回响不付生命，走不到
static func paid_hp(u, skill: Dictionary, lost: float) -> void:
	if lost > 0.0 and SELF_CUT.has(int(skill.get("id", 0))) and worn(u, 129):
		_give_shield(u, u, lost * CUT_SHIELD_PCT / 100.0)


## XBattleLogic.execute_hp_damage 末尾：这一下打完。shield_before＝打之前的护盾；direct＝真出手打的（反弹、灼伤不算挨打）
static func after_hp(logic, u, t, value: float, shield_before: float, direct: bool) -> void:
	if value <= 0.0 or not (t is XActor) or not (u is XEnemy) or not on(logic.state):
		return
	if direct and worn(t, 119):
		fx(logic).anon = t
	if direct and (_has(t, ST_READ) or _has(t, ST_COIL)):
		_mark(logic, "hit", t)
	if shield_before > 0.0 and float(t.shield) <= 0.0 and worn(t, 131):
		fx(logic).drum_foe = u


## 震岳擂魂：整次攻击打完再反击击破者
static func _drum(logic, logs: Array) -> void:
	var f := fx(logic)
	var foe = f.get("drum_foe")
	f.erase("drum_foe")
	if foe == null or not foe.is_alive() or int(logic.turn) - int(f.get("drum_turn", -DRUM_GAP)) < DRUM_GAP:
		return
	for t in logic.actors:
		if worn(t, 131) and t.is_alive() and logic.can_move(t) and XTianqiHorsemen.counter_mult(logic, t) > 0.0:
			f.drum_turn = int(logic.turn)
			var cast: Dictionary = XDB.rec("Skills", DRUM).duplicate()
			cast.tpGain = DRUM_TP
			logs.append_array(logic.mark_views(logic._counter_attack(foe, t, cast)))


# ---- C 类 ----

## 亲热天堂：雷切系带出了复制招（XBattleLogic 强制行动，15 个复制版）。一次出手带几门都只算 1 次
static func copied(logic, u) -> void:
	if not worn(u, 88) or not bool(fx(logic).get("leiqie", false)):
		return
	fx(logic).leiqie = false
	u.mp = minf(float(u.mmp), float(u.mp) + floorf(float(u.mmp) * READ_MP_PCT / 100.0))
	logic._state_add(u, ST_READ)


## 仁爱之剑：给生命比例最低、身上还没有印的队友
static func _flash(logic, u) -> void:
	var f := fx(logic)
	if int(logic.turn) - int(f.get("flash_turn", -FLASH_GAP)) < FLASH_GAP:
		return
	var best = _lowest(XTianqiBrand.filter_team(logic, u, logic.alive(logic.actors)).filter(func(x): return not is_same(x, u) and not _has(x, ST_FLASH)))
	if best != null:
		f.flash_turn = int(logic.turn)
		logic._state_add(best, ST_FLASH)


static func _rate(b) -> float:
	return float(b.hp) / maxf(1.0, float(b.mhp))


static func _lowest(list: Array):
	var best = null
	for x in list:
		if best == null or _rate(x) < _rate(best):
			best = x
	return best


## 飞雷印：命中检定之前问（XBattleLogic._apply）。整招每段都躲，打完解除
static func dodges(logic, u, skill: Dictionary, t) -> bool:
	if not _has(t, ST_FLASH) or not (u is XEnemy) or int(skill.get("scope", 0)) != 1 or int(skill.get("hitType", 0)) == 0 or not on(logic.state):
		return false
	_mark(logic, "dodged", t)
	return true


## 赤染樱：樱闪期间躲开一次攻击回 TP，每回合 1 次。本作的闪避并进了命中率，敌人没打中就算闪开
static func after_apply(logic, u, t, r: Dictionary) -> void:
	_note_hit(logic, u, t, r)
	if int(r.get("skill", {}).get("id", 0)) == TIDE_AGAIN and _has(t, POOL) and worn(u, 96):  # 再放一次状态会先重置回合，不会越叠越长
		t.state_turns[POOL] = int(t.state_turns.get(POOL, 0)) + 1
	note_undying(logic, t)  # 不管谁打的：混乱的队友、自己也会触发「不死之躯」
	if not (t is XActor) or not (u is XEnemy):
		return
	if (bool(r.get("missed", false)) or bool(r.get("evaded", false))) and _has(t, ST_SAKURA) and worn(t, 92) and int(fx(logic).get("dodge_turn", -1)) != int(logic.turn):
		fx(logic).dodge_turn = int(logic.turn)
		_tp(logic, t, DODGE_TP)


## 承伤：敌人打我方时单独乘（XDamage 天启篇乘区、骑士的 _strike）
static func taken_mult(b, a, item: Dictionary) -> float:
	if not (b is XActor) or not (a is XEnemy) or not on():
		return 1.0
	var m := 1.0
	var scope := int(item.get("scope", 0))
	if _has(b, ST_READ) and worn(b, 88):
		m *= (100.0 - READ_CUT) / 100.0
	if _has(b, ST_COIL) and worn(b, 158):
		m *= (100.0 - COIL_CUT) / 100.0
	if scope == 1 and _has(b, ST_FIVE) and worn(b, 123):
		m *= (100.0 - FIVE_CUT) / 100.0
	if scope == 2 and _has(a, ST_LIFE_GATE) and XState.current.battle_members().any(func(x): return worn(x, 100) and x.is_alive()):
		m *= (100.0 - GATE_CUT) / 100.0
	return m


## 阴阳扇·武道：怒马凌关自损减半（XBattleLogic.skill_hp_cost）
static func hp_cost(u, skill: Dictionary, cost: int) -> int:
	return cost * HORSE_COST_PCT / 100 if int(skill.get("id", 0)) == HORSE and worn(u, 123) else cost


## 贯虹之槊：挡灾之后剩下的单体直接伤害，三成转给钟离的护盾，只扣盾（XBattleLogic.execute_hp_damage）
static func share(logic, u, t, value: float, item: Dictionary, direct: bool) -> float:
	if value <= 0.0 or not direct or not (t is XActor) or not (u is XEnemy) or int(item.get("scope", 0)) != 1:
		return value
	for z in logic.actors:
		if z is XActor and int(z.actor_id) == 107 and not is_same(z, t) and z.is_alive() and float(z.shield) > 0.0 and worn(z, 107):
			if logic.alive(logic.actors).any(func(x): return not is_same(x, z) and _rate(x) < _rate(t)):
				return value  # 有别的队友比他更残
			var take := minf(floorf(value * SHARE_PCT / 100.0), float(z.shield))
			z.shield = float(z.shield) - take  # 转来的不算钟离挨打：不触发他自己的护盾击破
			XTianqiRunewordSigs.on_native_shield_revoked(z, take, float(z.shield))
			return value - take
	return value


## 红色围巾（三笠）：这次攻击已经免死过，后面的段不再掉血，也不再耗别的免死（XBattleLogic.execute_hp_damage，各免死之前问）
static func immune(logic, t) -> bool:
	return t is XActor and int(t.actor_id) == 95 and logic.has_meta("relic_fx") and (fx(logic).get("immune", {}) as Dictionary).has(t)


## 别的免死替她挡下了这一击：一次攻击只用一条，围巾留着，这次攻击后面的段照样不掉血
static func saved(logic, t) -> void:
	if t is XActor and int(t.actor_id) == 95 and t.is_alive() and on(logic.state) and not bool(fx(logic).get("scarf", false)) and worn(t, 95):
		_mark(logic, "immune", t)


## 围巾自己：护盾、击穿减半、别的免死都算完，真要掉的血够打倒才触发，留 1 点（XBattleLogic._execute_hp_damage 扣血前）
static func scarf(logic, t, loss: float) -> float:
	if loss <= 0.0 or not (t is XActor) or int(t.actor_id) != 95 or not t.is_alive() or loss < float(t.hp) or not on(logic.state):
		return loss
	if bool(fx(logic).get("scarf", false)) or not worn(t, 95) or XTianqiQiyinEffects.doom_kill or XTianqiDeathAlien.breaks_saves(logic) \
			or t.traits_set(XBattler.TRAIT_STATE_RESIST).has(1):  # 本来就不会倒的不触发
		return loss
	fx(logic).scarf = true
	_mark(logic, "immune", t)
	return maxf(0.0, float(t.hp) - 1.0)


## 琴里：学了不灭之躯、活着、身上却没有「不死之躯」了＝那一次已经用掉
static func note_undying(logic, a) -> void:
	if a is XActor and int(a.actor_id) == 159 and a.is_alive() and not _has(a, ST_UNDYING) and a.skill_ids.has(UNDYING):
		fx(logic).undying_used = true


static func _can_revive(logic, a) -> bool:
	if not (a is XActor) or not a.is_dead():
		return false
	var f := fx(logic)
	match int(a.actor_id):
		159:
			return bool(f.get("undying_used", false)) and not bool(f.get("fire_revived", false)) and float(logic.state.variable(VAR_FIRE)) >= FIRE_NEED and worn(a, 159)
		164:
			return not bool(f.get("saiyan_revived", false)) and worn(a, 164)
	return false


## 倒下了、还没结算复活：这一刻不判全灭（XBattleLogic.is_lost）
static func pending(logic) -> bool:
	return on(logic.state) and logic.actors.any(func(a): return _can_revive(logic, a))


## 行动最后、回合末各问一次：到这时还躺着，说明别的复活都没用上，一次倒下只会用掉一条
static func flush(logic) -> Array:
	var logs := []
	if not on(logic.state):
		return logs
	for a in logic.actors:
		if not _can_revive(logic, a):
			continue
		var f := fx(logic)
		logic._state_remove(a, 1)
		if not a.is_alive():
			continue
		a.hp = maxf(1.0, floorf(float(a.mhp) * REVIVE_PCT / 100.0))
		if int(a.actor_id) == 159:
			f.fire_revived = true
			logic.state.set_variable(VAR_FIRE, 0)
		else:
			f.saiyan_revived = true
			for id in FORM_STATES:
				_drop(logic, a, id)
			for form in FORMS:
				if a.skill_ids.has(form[0]):
					logic._state_add(a, form[1])
					break
		logs.append({"type": "battle_text", "text": "%s 的「%s」生效，重新站了起来！" % [a.display_name(), str(XDB.rec("Armors", int(RELIC[int(a.actor_id)])).get("name", ""))]})
		logs.append({"type": "regen", "target": a, "hp": -float(a.hp), "views": logic.views([a])})
	return logs


## 主动那一招自己打中了谁：回响、追加、多打的尾段、别的模块放的招都不记
static func _note_hit(logic, u, t, r: Dictionary) -> void:
	if not logic.has_meta("relic_fx"):
		return
	var act: Dictionary = fx(logic).get("act", {})
	if act.is_empty() or not is_same(act.u, u) or int(r.get("skill", {}).get("id", 0)) != int(act.skill.get("id", 0)) or XTianqiSuits._is_non_direct_context(logic) or XTianqiAttackLine.is_tail(logic):
		return
	if not act.has("hit"):
		act.merge({"aim": {}, "hit": {}, "crit": {}, "fox": []})
	act.aim[t] = true
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	act.hit[t] = true
	if bool(r.get("critical", false)):
		act.crit[t] = int(act.crit.get(t, 0)) + 1
	if _has(t, FOX) and not act.fox.has(t) and _deals(act.skill):  # 纯减益、功能招不算
		act.fox.append(t)


# ---- D 类：省耗、回能、不占行动 ----

## act.skill＝变招之后真正放出去的那一招（防御不出手，就是防御自己）
static func _cast_done_d(logic, u, act: Dictionary, logs: Array) -> void:
	var skill: Dictionary = act.skill
	var id := int(skill.get("id", 0))
	var f := fx(logic)
	match int(u.actor_id):
		74:  # 「醉步」的两份凝神在收根时已经结算完，这里才返
			if id == DRAGON and bool(act.get("calm", false)) and worn(u, 74) and _once(logic, "pool_turn", POOL_GAP):
				if XTianqiWeakB5A.wears(logic, u, "w74"):
					XTianqiWeakB5A._gain_calm(logic, u)
				elif not _has(u, CALM):
					logic._state_add(u, CALM)
				_tp(logic, u, POOL_TP)
		82:
			if id == SHIFT and worn(u, 82) and _once(logic, "shift_turn", 1):
				_shift(logic, u, logs)
		109:
			if id == ELBOW and worn(u, 109):
				f.elbow = mini(int(f.get("elbow", 0)) + 1, ELBOW_TP.size() - 1)
				if not (act.get("hit", {}) as Dictionary).is_empty():
					_tp(logic, u, ELBOW_TP[f.elbow])
			elif id != ELBOW_RAGE:
				f.erase("elbow")
		122:
			if not worn(u, 122):
				return
			if bool(f.get("blade_free", false)):  # 用掉的这一招不算进下一轮
				if BLADES.has(id) and base_tp(u, skill) >= BLADE_TP:
					f.blade_free = false
					f.blades = []
			elif _deals(skill) and not u.is_attack(skill):
				var seen: Array = f.get("blades", [])
				f.blades = [id] if seen.has(id) else seen + [id]
				f.blade_free = f.blades.size() >= BLADE_KINDS
		148:
			if BANKAI.has(id):
				f.erase("fang")
			elif id == MOON_FANG and worn(u, 148):
				f.fang = mini(int(f.get("fang", 0)) + 1, FANG_MAX)
		149:
			if not SPELLS.has(id):  # 普攻、防御、别的招不改「上一招」
				return
			if int(f.get("spell", 0)) != id and worn(u, 149):
				f.spells = int(f.get("spells", 0)) + 1
				if f.spells >= SPELL_NEED:
					f.spells = 0
					for k in SPELL_ULT:
						if u.cooldowns.has(k):
							u.cooldowns[k] = maxf(0.0, float(u.cooldowns[k]) - 1.0)
			f.spell = id
		176:
			if XTusu.key_of(skill).begins_with("yiwu.") and worn(u, 176) and _once(logic, "yiwu_turn", 1):
				XTianqiLedger.note_free(logic, u)
				logic.current_order.push_front(u)


static func _deals(skill: Dictionary) -> bool:
	return int(skill.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]


## 卡面写的 TP 消耗（没减过）
static func base_tp(a, skill: Dictionary) -> float:
	var nc := XBattleLogic.note_costs(skill)
	return float(nc.get("tpCost", skill.get("tpCost", 0))) + a.max_tp() * float(nc.get("tpCostPer", 0.0))


## 狂刀攒满三种、一护攒着月牙时的 TP 消耗（XBattleLogic._skill_cost 最后）。界面、能不能放、自动战斗都走这一处
static func cost(logic, a, skill: Dictionary, c: Dictionary) -> Dictionary:
	if not (a is XActor) or int(c.tp) <= 0 or not logic.has_meta("relic_fx"):
		return c
	var f := fx(logic)
	var id := int(skill.get("id", 0))
	if bool(f.get("blade_free", false)) and BLADES.has(id) and base_tp(a, skill) >= BLADE_TP and worn(a, 122):
		return {"mp": c.mp, "tp": 0}
	if int(f.get("fang", 0)) > 0 and BANKAI.has(id) and worn(a, 148):
		return {"mp": c.mp, "tp": maxi(0, int(c.tp) - int(f.fang) * FANG_CUT)}
	return c


## 止戈环：这回合已经白换过一次，不能再易武（XTusu.meets、auto_action）
static func yiwu_done(logic, a) -> bool:
	return logic != null and logic.has_meta("relic_fx") and int(fx(logic).get("yiwu_turn", -1)) == int(logic.turn) and worn(a, 176)


## 移时：这回合换过一次就不能再放，冷却被别的效果刷掉也一样（XBattleLogic.can_use）
static func shift_done(logic, skill: Dictionary) -> bool:
	return int(skill.get("id", 0)) == SHIFT and logic.has_meta("relic_fx") and int(fx(logic).get("shift_turn", -1)) == int(logic.turn)


static func _shift(logic, u, logs: Array) -> void:
	var id := _next_season(logic, u)
	fx(logic).season = [int(logic.turn), id]
	logic._state_add(u, ST_SEASON)
	logs.append({"type": "battle_text", "text": "%s 移时换季：%s" % [u.display_name(), SEASON_NAMES[SEASONS.find(id)]]})


static func _next_season(logic, u) -> int:
	return SEASONS[(SEASONS.find(int(logic.change_to(u, XDB.rec("Skills", SEASONS[0])).id)) + 1) % SEASONS.size()]


## 移时换过的季节，只管这一回合（XBattleLogic.change_to 最前面）；没换过返回 {}
static func season(logic, u, skill: Dictionary) -> Dictionary:
	if not (u is XActor) or int(skill.get("id", 0)) != SEASONS[0] or not logic.has_meta("relic_fx") or not worn(u, 82):
		return {}
	var row: Array = fx(logic).get("season", [])
	return XDB.rec("Skills", row[1]) if not row.is_empty() and int(row[0]) == int(logic.turn) else {}


## 回合末
static func turn_end(logic) -> void:
	if fx(logic).has("season"):
		fx(logic).erase("season")
		for a in logic.actors:
			_drop(logic, a, ST_SEASON)
	settle(logic)


# ---- E 类：追加、队友行动后、受击、回合末 ----

## 追加放一招：照原生追加的写法（XTianqiSkills._cast），不带公共事件，不再引出回响和别的追加。bare＝也不回 TP、不挂状态
static func _extra(logic, u, id: int, targets: Array, pct: int, logs: Array, bare := false) -> void:
	targets = targets.filter(func(t): return t.is_alive())
	if targets.is_empty() or not u.is_alive() or logic.is_over():
		return
	var cast := XTianqiWeakAffix.skill_view(XDB.rec("Skills", id), u).duplicate()
	cast.effects = [] if bare else cast.effects.filter(func(e): return int(e.code) != 44)
	if bare:
		cast.tpGain = 0
	var st := XTianqiSkills._fstore(logic)
	var prev := XTianqiSkills.follow_scale
	st.depth = int(st.depth) + 1
	XTianqiSkills.follow_scale = pct / 100.0
	logs.append_array(XTianqiSkills._cast(logic, u, cast, targets))
	XTianqiSkills.follow_scale = prev
	st.depth = int(st.depth) - 1


static func _cast_done_e(logic, u, act: Dictionary, logs: Array) -> void:
	var id := int(act.skill.get("id", 0))
	var f := fx(logic)
	match int(u.actor_id):
		101:
			if id == SCISSOR and (act.get("crit", {}) as Dictionary).values().any(func(n): return n >= SCISSOR_CRITS) and not logic.alive(logic.enemies).is_empty() \
					and worn(u, 101) and _once(logic, "scissor_turn", SCISSOR_GAP):
				_extra(logic, u, TWIN, logic.alive(logic.enemies), HALF, logs)
		104:
			if FIRE_STEP.has(id) and bool(act.get("sword", false)) and worn(u, 104):
				var main: Array = (act.get("aim", {}) as Dictionary).keys().filter(func(t): return t.is_alive())
				if main.is_empty():
					main = logic.alive(logic.enemies)
				_extra(logic, u, FIRE_CHAIN[0], main.slice(0, 1), HALF, logs)
				_extra(logic, u, FIRE_CHAIN[1], logic.alive(logic.enemies), HALF, logs)
				logic.state.set_variable(VAR_SWORD, SWORD_LEFT)
				f.sword_hold = true
		115:
			if id == METEOR and worn(u, 115):
				var hit: Array = (act.get("hit", {}) as Dictionary).keys().filter(func(t): return t.is_alive())
				if not hit.is_empty() and _once(logic, "star_turn", STAR_GAP):
					f.star = hit[0]
					logic._state_add(u, ST_STAR)
			elif id == THROW and _has(u, ST_STAR) and (act.get("aim", {}) as Dictionary).has(f.get("star")):
				_drop(logic, u, ST_STAR)
		130:
			if id == CALM_SONG and worn(u, 130):
				for t in XTianqiBrand.filter_team(logic, u, logic.alive(logic.actors)):
					if not is_same(t, u):
						XTianqiSuits.cleanse_one_debuff(logic, t, true)


## 队友主动出手结算完：般若跟唱、小铃兰补一招。两条互不引出
static func _mates(logic, u, act: Dictionary, logs: Array) -> void:
	for m in logic.actors:
		if is_same(m, u) or not (m is XActor) or not m.is_alive() or not logic.can_move(m):
			continue
		match int(m.actor_id):
			96:
				if _has(m, POOL) and _deals(act.skill) and not u.is_attack(act.skill) and XDamage.action_elements(act.skill, u).has(ICE) \
						and worn(m, 96, HANNYA) and _once(logic, "song_turn", 1):
					_extra(logic, m, SONG_AGAIN, logic.alive(logic.enemies), 100, logs)
			127:
				var fox: Array = act.get("fox", []).filter(func(t): return t.is_alive())
				if not fox.is_empty() and worn(m, 127) and _once(logic, "fox_turn", 1):
					_extra(logic, m, ALL_IN, fox.slice(0, 1), HALF, logs, true)


## 青芜鸣弦：敌方一次行动打完，她掉过生命或护盾就全队回 TP
static func _anon(logic) -> void:
	var f := fx(logic)
	var a = f.get("anon")
	f.erase("anon")
	if a == null or not a.is_alive():
		return
	var n: Array = f.get("anon_n", [-1, 0])
	n = [int(logic.turn), int(n[1]) + 1 if int(n[0]) == int(logic.turn) else 1]
	f.anon_n = n
	if n[1] <= ANON_MAX:
		for t in logic.alive(logic.actors):
			_tp(logic, t, ANON_TP)


## 星锤印：只对记住的那个目标（XBattleLogic.item_cri_raw）
static func cri_bonus(logic, u, skill: Dictionary, t) -> float:
	return STAR_CRI if int(skill.get("id", 0)) == THROW and _has(u, ST_STAR) and is_same(fx(logic).get("star"), t) and worn(u, 115) else 0.0


## 水晶花：崩坏能只扣爱莉自己当前生命的 10%（XStateEffects 状态脚本扣血处，最低留 1 点在 state_cost）
static func core_cost(id: int, u, b, amount: float) -> float:
	if id != CORE or amount >= 0.0 or not worn(u, 85):
		return amount
	return -ceilf(float(b.hp) * CORE_PCT / 100.0) if is_same(u, b) else 0.0


## 上面这笔自扣算代价、不算挨打：扣掉护盾时只减盾，不触发护盾击破（XStateEffects 扣血前后开关，XTianqiRunewordSigs 两处击破钩子问）
static func self_cost(id: int, u, b) -> bool:
	return id == CORE and is_same(u, b) and worn(u, 85)


## 满 10 点放的烽火无尽：随后的公共事件不再加剑思（XTianqiOldSkills.edit）
static func sword_edit(id: int, list: Array) -> Array:
	var logic = XAlienBattle.active_logic()
	if not SWORD_CE.has(id) or logic == null or not logic.has_meta("relic_fx") or not bool(fx(logic).get("sword_hold", false)):
		return list
	return list.filter(func(c): return not (int(c.code) == 122 and int(c.parameters[0]) == VAR_SWORD) and not (int(c.code) == 355 and str(c.parameters[0]).contains("当前剑思")))


# ---- 自动战斗（T1037）：估伤、往后排几动、不占行动的招，都来这里问。只读，不记次数、不挂状态 ----

static var AI := true  # 回退：false＝自动战斗照 T1018 的样子，不认下面这些


static func ai_on(logic) -> bool:
	return AI and on(logic.state)


## 每 gap 回合 1 次的，这回合还轮得到吗（只看不记）
static func _ready(logic, key: String, gap: int) -> bool:
	return not logic.has_meta("relic_fx") or int(logic.turn) - int(fx(logic).get(key, -gap)) >= gap


## 这一招打完会带出来的追加：[{by 谁放, cast 哪招, weight 打几成（含几率）, main 单体招打谁, all 单体招也打全体}]。hits(rec)＝每人几段；main＝主目标
static func ai_casts(logic, u, rec: Dictionary, main, foes: Array, hits: Callable) -> Array:
	var out := []
	if not ai_on(logic) or foes.is_empty():
		return out
	var id := int(rec.get("id", 0))
	var half := HALF / 100.0
	if id == SCISSOR and worn(u, 101) and _ready(logic, "scissor_turn", SCISSOR_GAP):
		var none := 1.0
		for t in foes:
			var p: float = clampf(logic.item_cri(u, rec, t), 0.0, 1.0) * clampf(logic.item_hit(u, rec, t) * (1.0 - logic.item_eva(u, rec, t)), 0.0, 1.0)
			none *= 1.0 - _at_least(roundi(hits.call(rec)), SCISSOR_CRITS, p)
		out.append({"by": u, "cast": XDB.rec("Skills", TWIN), "weight": half * (1.0 - none), "main": main})
	if FIRE_STEP.has(id) and float(logic.state.variable(VAR_SWORD)) >= SWORD_FULL and worn(u, 104):
		for k in FIRE_CHAIN:
			out.append({"by": u, "cast": XDB.rec("Skills", k), "weight": half, "main": main, "all": k == FIRE_CHAIN[1]})
	if not _deals(rec):
		return out
	for m in logic.actors:  # 队友的法宝跟着这一招补一下，功劳算给引出来的人
		if is_same(m, u) or not (m is XActor) or not int(m.actor_id) in [96, 127] or not m.is_alive() or not logic.can_move(m):
			continue
		if int(m.actor_id) == 96:
			if _has(m, POOL) and not u.is_attack(rec) and XDamage.action_elements(rec, u).has(ICE) and worn(m, 96, HANNYA) and _ready(logic, "song_turn", 1):
				out.append({"by": m, "cast": XDB.rec("Skills", SONG_AGAIN), "weight": 1.0, "main": main})
		else:
			var fox: Array = (foes if int(rec.get("scope", 1)) != 1 else [main]).filter(func(t): return t != null and _has(t, FOX))
			if not fox.is_empty() and worn(m, 127) and _ready(logic, "fox_turn", 1):
				out.append({"by": m, "cast": XDB.rec("Skills", ALL_IN), "weight": half, "main": fox[0]})
	return out


## n 次里至少中 k 次的几率
static func _at_least(n: int, k: int, p: float) -> float:
	var miss := 0.0
	var c := 1.0
	for i in mini(k, n + 1):
		miss += c * pow(p, i) * pow(1.0 - p, n - i)
		c = c * (n - i) / (i + 1)
	return clampf(1.0 - miss, 0.0, 1.0)


## 攒次数的法宝（连着放、换着放才省 TP、多回 TP、减冷却）给往后排几动用的小账：[哪一种, 现在攒到哪]；没有返回 []
static func ai_book(logic, a) -> Array:
	if not int(a.actor_id) in [109, 122, 148, 149] or not ai_on(logic) or not worn(a, int(a.actor_id)):
		return []
	var f: Dictionary = fx(logic) if logic.has_meta("relic_fx") else {}
	match int(a.actor_id):
		109:
			return ["chain", int(f.get("elbow", 0))]
		148:
			return ["fang", int(f.get("fang", 0))]
		122:
			return ["kinds", [0] if bool(f.get("blade_free", false)) else _sorted(f.get("blades", []))]  # 放过哪几招，不分先后；[0]＝下一刀免费
		149:
			return ["swap", {"last": int(f.get("spell", 0)), "n": int(f.get("spells", 0))}]
	return []


static func _sorted(list: Array) -> Array:
	var out := list.map(func(x): return int(x))
	out.sort()
	return out


## 账还没用掉时，这一招不靠法宝要花多少 TP（狂龙、许可证减掉的加回来）
static func ai_full_tp(logic, a, rec: Dictionary) -> float:
	var f: Dictionary = fx(logic) if logic.has_meta("relic_fx") else {}
	var keep := [f.get("blade_free"), f.get("fang")]
	f.erase("blade_free")
	f.erase("fang")
	var v := float(logic.skill_cost(a, rec).tp)
	if keep[0] != null:
		f.blade_free = keep[0]
	if keep[1] != null:
		f.fang = keep[1]
	return v


## 排几动时放了 o 这一招（o：id、c 不靠法宝的 TP 消耗、deal 会不会打伤、atk 是不是普攻、big 够不够 50 TP 的刀招）：
## [新的账, 实花多少 TP, 多回多少 TP, 混沌陨石和阳炎冲击减几回合冷却]
static func ai_step(kind: String, st, o: Dictionary) -> Array:
	match kind:
		"chain":
			if o.id == ELBOW:
				var n := mini(int(st) + 1, ELBOW_TP.size() - 1)
				return [n, o.c, ELBOW_TP[n], 0]
			return [st if o.id == ELBOW_RAGE else 0, o.c, 0, 0]
		"fang":
			if BANKAI.has(o.id):
				return [0, maxf(0.0, o.c - int(st) * FANG_CUT), 0, 0]
			return [mini(int(st) + 1, FANG_MAX) if o.id == MOON_FANG else st, o.c, 0, 0]
		"kinds":
			if st == [0]:
				return [[], 0.0, 0, 0] if o.big else [st, o.c, 0, 0]
			if not o.deal or o.atk:
				return [st, o.c, 0, 0]
			if st.has(o.id):
				return [[o.id], o.c, 0, 0]
			return [[0] if st.size() + 1 >= BLADE_KINDS else _sorted(st + [o.id]), o.c, 0, 0]
		"swap":
			if not SPELLS.has(o.id) or st.last == o.id:
				return [st, o.c, 0, 0]
			var full: bool = st.n + 1 >= SPELL_NEED
			return [{"last": o.id, "n": 0 if full else st.n + 1}, o.c, 0, int(full)]
	return [st, o.c, 0, 0]


## 攒满账以后减冷却，减的是不是这一招
static func ai_cut(id: int) -> bool:
	return id in SPELL_ULT


## 再攒 far 动以内，这一招最少要花多少 TP（决定要不要把它排进来等）
static func ai_soon(book: Array, rec: Dictionary, a, cost: float, far: int) -> float:
	if book.is_empty():
		return cost
	var id := int(rec.get("id", 0))
	if book[0] == "fang" and BANKAI.has(id):
		return maxf(0.0, cost - mini(far, FANG_MAX - int(book[1])) * FANG_CUT)
	if book[0] == "kinds" and ai_big(a, rec) and (book[1] == [0] or BLADE_KINDS - book[1].size() <= far):
		return 0.0
	return cost


static func ai_big(a, rec: Dictionary) -> bool:
	return BLADES.has(int(rec.get("id", 0))) and base_tp(a, rec) >= BLADE_TP


## 不占行动、先放了再出手的招 free：放完之后自己最好的那一手能打几分（score 按换过的样子给一招打分）。不归这里管的返回 0
static func ai_free(logic, u, free: Dictionary, score: Callable) -> float:
	if int(free.get("id", 0)) != SHIFT or not ai_on(logic) or not worn(u, 82) or not u.skills().any(func(s): return int(s.id) == SEASONS[0]):  # 按等级给的招不在 skill_ids 里
		return 0.0
	var f := fx(logic)
	var was = f.get("season")
	f.season = [int(logic.turn), _next_season(logic, u)]
	var v: float = score.call(XDB.rec("Skills", SEASONS[0]))
	if was == null:
		f.erase("season")
	else:
		f.season = was
	return v
