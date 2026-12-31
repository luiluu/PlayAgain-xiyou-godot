class_name XRimuru
extends RefCounted
## 【小A·未经审查】西游档 166 号「利姆露」重做与四阶解封核心模块（T708，依据 Kyo 12-05 定稿 v0.3 及小o R2 复核）。
## 仅在已载入西游档（XState.current != null 且非天启篇）时经 XDB.rec 返回重做副本与表外记录，
## 不修改 XDB.table 共享原表，天启篇零渗漏、零改动。
## - 职业 164 习得表：5 主动（9952 水刃、19611 黑雷、19612 黑炎狱、19613 神之怒、19614 暴食之王·别西卜）＋
##   5 被动（19621 大贤者、19622 捕食者、19623 魔王种觉醒、19624 智慧之王·拉斐尔、19625 誓约之王·乌列尔）；
##   专武 93 替换普攻为 19615 吞噬吧，黑炎！（脱钩要乐奈 5636，0 MP/0 TP、回 20 TP、4 段火暗单体）。
## - 唯一核心资源「捕食」（表外状态 19631～19633，0～3 层，每层魔攻比率 +10%）：出手前快照锁定层数与魔攻，整招结算完一次增／扣／留层。
## - 强化石 155（+2%）／151（+20%）脱钩 CE1218／1219（不动云霄 CE1219 原件），上限 +100% 并入 SkillPass，满点停售。
## - 专武 93 req_level 75（旧档低级经 XEquipment.change 合法卸回包，失败记重试并在战斗有效装备视图 equip_list 整件排除全部贡献，保留实例与异化账本）。
## - 法宝 127 从铁匠铺下架并禁买，入队经 XWarehouse.withdraw + XEquipment.change 自动穿戴；老档全保留零删件、防重发、全量双向同步（含星级仓库 pre_sync 快照）。
## - 闭合小o R2 P2-3（老号角扣件前一次性资格＋494→166 招募识别）与 P2-4（预约覆盖／未执行退还号角、原槽异法宝重试快照、低级 W93 完整视图屏蔽）。
## 开关 REWORK = false 后 clear_cache() 回原版数据；原版参照测试由 XCanglong.original_data() 一并关闭。

static var REWORK := true
## 西游档清理 0 调用死事件 CE 5 中「利姆鲁的图书馆／武器库／城堡」残留文案回正式副本名；false 回原文
static var CE5_CLEANUP := true
## 强化石满 100 点后商店同步下架并禁买；false 仍上架（使用仍拦）
static var STONE_CAP_DELIST := true
## 法宝 127 从 Map132 EV12 铁匠铺下架并禁买；false 回原版
static var FABAO_127_DELIST := true
## T780 战斗卡顿优化（三项独立开关，仅作用于西游档利姆露 166 专属 6 招，全关 100% 退回改前）：
## 1) COMPACT_SEQ：精简 target 阶段演出（全体／连击仅播 1 次去重动画、安全中间段标 compact_hit 跳 7 帧空日志等待），
##    严格保留逐段 _invoke、每段 mark_views、每段公共事件检查点与反击／反射日志（避开 T766 P1/P2-1/P2-2）
static var COMPACT_SEQ := true
## 2) DAMAGE_CACHE：同招内开启只读窗口并按状态／血线／写入代号安全复用 damage.before 预备帧，100% 逐段结算不合批
static var DAMAGE_CACHE := true
## 3) FAST_AI_PREVIEW：智能 AI 估伤复用同招 damage.before 预备帧与同特征目标缓存，消除每动 80～114ms 同步卡顿
static var FAST_AI_PREVIEW := true

const ACTOR := 166
const CLASS_ID := 164
const HORN := 494
const CE_RECRUIT := 2526
const CE_SAVE_NAMES := 5
const WPN_ETERNAL := 93
const WPN_REQ_LEVEL := 75
const ARM_FABAO := 127
const ITEM_STONE_SMALL := 155
const ITEM_STONE_LARGE := 151
const ITEM_WILL_SHARD := 2530

## 强化石封顶参数（全整数，附则 E）
const STONE_MAX := 100
const STONE_SMALL_PTS := 2
const STONE_LARGE_PTS := 20
const STONE_SMALL_PRICE := 2
const STONE_LARGE_PRICE := 18
const FLAG_STONE_PTS := "rimuru_stone_pts"
const FLAG_JOINED_127 := "rimuru_joined_127"
const FLAG_PENDING_127 := "rimuru_pending_equip_127"
const FLAG_PENDING_93 := "rimuru_pending_unequip_93"

## 表外状态号段（仅西游档可读，不改 States 表长与原件）
const ST_PRED1 := 19631
const ST_PRED2 := 19632
const ST_PRED3 := 19633
const ST_SCORCH := 19634
const ST_ETERNAL_APEX := 19635
const PRED_STATES := [ST_PRED1, ST_PRED2, ST_PRED3]
const OUT_STATES := [ST_PRED1, ST_PRED2, ST_PRED3, ST_SCORCH, ST_ETERNAL_APEX]

## 技能号段（9952 表内副本改写；19611～19615 主动表外；19621～19625 被动表外）
const SK_WATER_BLADE := 9952
const SK_BLACK_LIGHTNING := 19611
const SK_HELL_FLARE := 19612
const SK_MEGIDDO := 19613
const SK_BEELZEBUB := 19614
const SK_BLACK_FLAME := 19615
const SK_GREAT_SAGE := 19621
const SK_PREDATOR := 19622
const SK_DEMON_SEED := 19623
const SK_RAPHAEL := 19624
const SK_URIEL := 19625

const EXCLUSIVE_SKILLS := [SK_WATER_BLADE, SK_BLACK_LIGHTNING, SK_HELL_FLARE, SK_MEGIDDO, SK_BEELZEBUB, SK_BLACK_FLAME]
const STACK_GAIN_SKILLS := [SK_WATER_BLADE, SK_BLACK_LIGHTNING, SK_HELL_FLARE, SK_BLACK_FLAME]
const STACK_CONSUME_SKILLS := [SK_MEGIDDO, SK_BEELZEBUB]
const OUT_SKILLS := [SK_BLACK_LIGHTNING, SK_HELL_FLARE, SK_MEGIDDO, SK_BEELZEBUB, SK_BLACK_FLAME,
	SK_GREAT_SAGE, SK_PREDATOR, SK_DEMON_SEED, SK_RAPHAEL, SK_URIEL]
const OLD_SHARED_PASSIVES := [9982, 10018, 9976]
const FIVE_ELEMENTS := [2, 5, 8, 9, 14]  # 火、雷、神圣、黑暗、水

## 职业 164 习得表（西游档副本）
const LEARNINGS := [
	[1, SK_WATER_BLADE],
	[1, SK_GREAT_SAGE],
	[15, SK_BLACK_LIGHTNING],
	[20, SK_PREDATOR],
	[30, SK_HELL_FLARE],
	[45, SK_MEGIDDO],
	[45, SK_DEMON_SEED],
	[60, SK_BEELZEBUB],
	[60, SK_RAPHAEL],
	[75, SK_URIEL],
]

## 全整数技能系数与固定底数（附则 E；R2 P2-2 压回前中期 Lv15 黑雷／Lv30 黑炎狱／Lv45 神之怒）
const SK_BASE := {
	SK_WATER_BLADE: 200,
	SK_BLACK_LIGHTNING: 1000,
	SK_HELL_FLARE: 5000,
	SK_MEGIDDO: 15000,
	SK_BEELZEBUB: 100000,
	SK_BLACK_FLAME: 30000,
}
## [888 折算开启口径, 99 回退口径]（全整数）
const SK_COEF := {
	SK_WATER_BLADE: [75, 75],
	SK_BLACK_LIGHTNING: [450, 450],
	SK_HELL_FLARE: [3000, 3000],
	SK_MEGIDDO: [6000, 6000],
	SK_BEELZEBUB: [66000, 145000],
	SK_BLACK_FLAME: [14500, 25000],
}
## 消费捕食每层增伤整数%
const STACK_BONUS_PCT := {
	SK_MEGIDDO: 20,
	SK_BEELZEBUB: 25,
}
## 整招结算一次的回 TP（不在 _apply 按段重复给）
const CAST_TP_GAIN := {
	SK_WATER_BLADE: 15,
	SK_BLACK_LIGHTNING: 10,
	SK_HELL_FLARE: 10,
	SK_BLACK_FLAME: 20,
}
const BEELZEBUB_HEAL_PCT := 15
const GREAT_SAGE_TP := 15
const GREAT_SAGE_MP_PCT := 10
const GREAT_SAGE_MAT_PCT := 15
const GREAT_SAGE_CRIT_PCT := 30
const PREDATOR_ELEM_PCT := 30
const PREDATOR_HARM_PCT := 30
const DEMON_MHP_PCT := 150
const DEMON_MMP_PCT := 100
const DEMON_STAT_PCT := 40
const DEMON_ELEM_PCT := 35
const DEMON_HARM_PCT := 25
const RAPHAEL_CRIT_PCT := 70
const RAPHAEL_ELEM_PCT := 105
const RAPHAEL_HARM_PCT := 95
const RAPHAEL_APLUS_PCT := 50
const RAPHAEL_MIT_PCT := 15
const URIEL_MHP_PCT := 50
const URIEL_DEF_PCT := 50
const URIEL_PIERCE_PCT := 8
const URIEL_HARM_PCT := 60
const MEGIDDO_MDF_PIERCE_PCT := 30
const BEELZEBUB_MDF_PIERCE_PCT := 25

## 专武 93 与法宝 127 常量（全整数）
const WPN_PARAMS_ORIG := [1500, 1000, 200, 0, 0, 0, 150, 0]
const WPN_PARAMS_NEW := [1500, 1000, 100, 0, 300, 0, 150, 0]
const WPN_ATK_GROW := 10
const WPN_MAT_GROW := 15
const WPN_SKILLPASS := 150
const WPN_BLACK_FLAME_PASS := 200
const WPN_HARM := 240
const WPN_CRIT_HARM := 460
const WPN_ELEM_AMP := 350
const WPN_CRIT_PCT := 300
const WPN_HIT_PCT := 200
const WPN_MAT_RATE_PCT := 160
const WPN_CONFIRM_MULT := 2

const FABAO_BASE_RATE_PCT := 110
const FABAO_MAT_RATE_PCT := 135
const FABAO_CRIT_PCT := 50
const FABAO_GROW_ALL := 15
const FABAO_GROW_EXTRA := 25  # 魔攻、最大魔法每级合计 +40
const FABAO_ELEM_AMP := 50
const FABAO_HARM := 50
const FABAO_SKILLPASS := 50

const _APS_TAIL := " size=18 color=rgba(255,255,255,1) line=false align=0"

## 缓存
static var _rec_cache := {}       # "Table:id:tag" -> [base_ref, copy_dict]
static var _out_sk_cache := {}    # "id:tag" -> copy_dict
static var _out_st_cache := {}    # id -> copy_dict
static var _gear_tpl_cache := {}  # "kind:id" -> [orig_ref, rw_copy]

## 战内单次出手快照（锁 snap_stacks 与 snap_mat，整招结束 finish_action 清理）
static var _action_frame := {}
## T780：智能 AI 单次 choose 内的估伤缓存（按 XBattleEval 实例 ID + view 隔离，结束或换轮自动清理）
static var _ai_eval_id := 0
static var _ai_eval_view := -1
static var _ai_eval_gen := -1
static var _ai_hit_cache := {}
static var _ai_before_cache := {}

## 号角 494 内存级预约与退还事务状态（不进存档）：state_instance_id -> {state: WeakRef, count: int, legacy_grant: bool, executing: bool}
static var _horn_pending := {}
## 小o P3-1：CE 2526 招募事务已自行核过门控（含扣件前老档一次性资格），放行通用入队拦截
static var _join_bypass := false
const NOTICE_MODE := "这个存档里召唤不了利姆露"
const NOTICE_GATE := "时空漩涡还没转到第四阶段，暂时召唤不了利姆露"


## 卡面「×2」改说人话（文字审 P2-5）：倍数是 2 写「翻倍」，否则写「变为N倍」
static func _confirm_text() -> String:
	return "翻倍" if WPN_CONFIRM_MULT == 2 else "变为%d倍" % WPN_CONFIRM_MULT


static func on() -> bool:
	return REWORK


## 仅在已载入西游档（非天启篇、非无存档静态表校验）时生效
static func xiyou_save_on(s: XState = null) -> bool:
	var st := s if s != null else XState.current
	return REWORK and st != null and not XTianqi.active(st)


static func original_data() -> void:
	REWORK = false
	CE5_CLEANUP = false
	STONE_CAP_DELIST = false
	FABAO_127_DELIST = false
	clear_cache()


static func clear_cache() -> void:
	_rec_cache.clear()
	_out_sk_cache.clear()
	_out_st_cache.clear()
	_gear_tpl_cache.clear()
	_clear_ai_cache()
	for suffix in ["", ":xy", ":rm"]:
		XActor._magic_growth_cache.erase("armor:%d%s" % [ARM_FABAO, suffix])
		XActor._custom_param_cache.erase("weapon:%d%s" % [WPN_ETERNAL, suffix])
	XActor.read_touch()
	XActor.skills_touch()


static func _clear_ai_cache() -> void:
	_ai_eval_id = 0
	_ai_eval_view = -1
	_ai_eval_gen = -1
	_ai_hit_cache.clear()
	_ai_before_cache.clear()


static func skill_coef(id: int) -> int:
	if not SK_COEF.has(id):
		return 0
	var pair: Array = SK_COEF[id]
	return int(pair[0]) if XMagicWeapon.SCALE_99_TO_888 else int(pair[1])


## ---- 捕食层数与战斗生命周期 ----

static func predation_stacks(b) -> int:
	if b == null:
		return 0
	if b.is_state_affected(ST_PRED3):
		return 3
	if b.is_state_affected(ST_PRED2):
		return 2
	if b.is_state_affected(ST_PRED1):
		return 1
	return 0


static func set_predation(logic, b: XBattler, stacks: int) -> void:
	if b == null:
		return
	var target := clampi(stacks, 0, 3)
	var want_id := ST_PRED1 if target == 1 else (ST_PRED2 if target == 2 else (ST_PRED3 if target == 3 else 0))
	for sid in PRED_STATES:
		if sid != want_id and b.is_state_affected(sid):
			if logic != null and logic.has_method("_state_remove"):
				logic._state_remove(b, sid)
			else:
				b.remove_state(sid)
	if want_id > 0 and not b.is_state_affected(want_id):
		if logic != null and logic.has_method("_state_add"):
			logic._state_add(b, want_id)
		else:
			b.add_state(want_id)


static func start_battle(_logic) -> void:
	_action_frame.clear()
	_clear_ai_cache()


static func end_battle() -> void:
	_action_frame.clear()
	_clear_ai_cache()


## 回合开始（19621 大贤者：+15 TP、+10% 最大魔法）
static func turn_start(logic) -> void:
	if not xiyou_save_on() or logic == null:
		return
	for a in logic.actors:
		if not (a is XActor) or int(a.actor_id) != ACTOR or not a.is_alive():
			continue
		if a.skill_ids.has(SK_GREAT_SAGE):
			var mp_gain := floorf(a.mmp * float(GREAT_SAGE_MP_PCT) / 100.0)
			if mp_gain > 0.0:
				a.mp = minf(a.mmp, a.mp + mp_gain)
			a.tp = minf(a.max_tp(), a.tp + float(GREAT_SAGE_TP))


## 单次出招首段之前锁定捕食层数与面板魔攻
static func begin_action(u: XBattler, skill: Dictionary) -> void:
	_action_frame.clear()
	if not xiyou_save_on() or not (u is XActor) or int(u.actor_id) != ACTOR:
		return
	var sid := int(skill.get("id", 0))
	if not EXCLUSIVE_SKILLS.has(sid):
		return
	_action_frame = {
		"actor": u,
		"skill_id": sid,
		"stacks": predation_stacks(u),
		"mat": float(u.mat),
		"hits": 0,
		"hit_targets": [],
		"dmg_cache": {},
	}


## ---- T780：战斗性能优化（COMPACT_SEQ / DAMAGE_CACHE / FAST_AI_PREVIEW） ----

static func _is_exclusive_cast(u, skill: Dictionary) -> bool:
	return xiyou_save_on() and u is XActor and int(u.actor_id) == ACTOR and EXCLUSIVE_SKILLS.has(int(skill.get("id", 0)))


## DAMAGE_CACHE：利姆露 6 招公式纯只读，允许 XDamage.calculate 保持 XActor 只读窗口
static func use_read_window(item: Dictionary, a: XBattler) -> bool:
	return DAMAGE_CACHE and _is_exclusive_cast(a, item)


static func _can_cache_before(item: Dictionary, a: XBattler, b: XBattler, options: Dictionary) -> bool:
	if not DAMAGE_CACHE or _action_frame.is_empty():
		return false
	if not is_same(_action_frame.get("actor"), a) or int(_action_frame.get("skill_id", 0)) != int(item.get("id", 0)):
		return false
	if not _is_exclusive_cast(a, item) or b == null:
		return false
	if options.has("_batch_report") or options.has("moduleRegistry") or options.has("moduleFacts") or options.has("operationId"):
		return false
	if XActorDamageHooks.RECORD != null:
		return false
	return true


static func _before_cache_key(item: Dictionary, a: XBattler, b: XBattler, options: Dictionary) -> String:
	var a_low := 1 if (a.mhp > 0.0 and a.hp / a.mhp <= 0.3) else 0
	var b_low := 1 if (b.mhp > 0.0 and b.hp / b.mhp <= 0.3) else 0
	var race_d: Dictionary = XRaceBattle.data_of(a)
	var race_tag := -1 if race_d.is_empty() else int(race_d.get("race", -1))
	var eq_sig := ""
	if a is XActor:
		for e in (a as XActor).equips:
			eq_sig += "," + (str(e.get("instanceId", e.get("id", 0))) if e is Dictionary else "0")
	var save_ctx: XState = XState.current
	if options is Dictionary:
		var lg = options.get("tianqi_logic")
		if lg != null:
			var st = lg.get("state")
			if st is XState:
				save_ctx = st
			elif lg is Object and "state" in lg:
				save_ctx = null
	var save_sig := "null" if save_ctx == null else "%d:%d" % [save_ctx.get_instance_id(), 1 if XTianqi.active(save_ctx) else 0]
	return "%s|%d|%d|%d|%d|%d|%d|%d|%s|%s|%s" % [
		save_sig,
		b.get_instance_id(),
		int(item.get("id", 0)),
		1 if bool(options.get("critical", false)) else 0,
		1 if bool(options.get("preview", not options.has("random"))) else 0,
		a_low,
		b_low,
		race_tag,
		str(a.state_ids),
		str(b.state_ids),
		eq_sig,
	]


## 命中则返回 {facts, frame, trace}（由 damage.gd 走 _batch_report 复用），否则返回空字典
static func cached_before(item: Dictionary, a: XBattler, b: XBattler, options: Dictionary) -> Dictionary:
	if not _can_cache_before(item, a, b, options):
		return {}
	var cache: Dictionary = _action_frame.get("dmg_cache", {})
	var key := _before_cache_key(item, a, b, options)
	var hit = cache.get(key)
	return hit if hit is Dictionary else {}


static func store_before(item: Dictionary, a: XBattler, b: XBattler, options: Dictionary, snap: Dictionary) -> void:
	if snap.is_empty() or not _can_cache_before(item, a, b, options):
		return
	var cache: Dictionary = _action_frame.get("dmg_cache", {})
	cache[_before_cache_key(item, a, b, options)] = snap


## COMPACT_SEQ：判断当前序列是否启用西游档利姆露紧凑 target 演出
static func compact_seq_active(logic, u: XBattler, skill: Dictionary) -> bool:
	return COMPACT_SEQ and logic != null and _is_exclusive_cast(u, skill)


## 精简 target 阶段演出：
## - 仅在 list 为纯利姆露标准结构（MOTION / ANIMATION / WAIT / ACTION EFFECT）时接管，否则返回 false 退回原 _run_list；
## - 严格保持 all_targets 外层 + 每段 ACTION EFFECT 内层原序逐段 _invoke（不合批、不改随机流、不跳狂妄分段与击杀账）；
## - 每段保留 logic.mark_views（不丢中间段状态／护盾／血条快照）；
## - 每段后严格执行 _sync_state_reserves + _checkpoint（不吞并公共事件检查点，避开 T766 P2-1）；
## - 仅对无反击／反射／状态变化／阵亡且非收尾的己方命中打 compact_hit（避开 T766 P2-2）。
static func run_compact_target(seq: XActionSequence, list: Array) -> bool:
	if seq == null or not compact_seq_active(seq.logic, seq.user, seq.skill):
		return false
	if list.is_empty():
		return false
	var eff_args_list: Array = []
	var anim_id := int(seq.skill.get("animationId", 0))
	var has_chant := false
	for entry in list:
		if not (entry is Array) or entry.is_empty():
			return false
		var upper := str(entry[0]).to_upper()
		var args: Array = entry[1] if entry.size() > 1 else []
		if upper == "ACTION EFFECT":
			eff_args_list.append(args)
		elif upper == "WAIT":
			continue
		elif upper == "MOTION CHANT":
			has_chant = true
		elif upper.begins_with("ANIMATION "):
			var aid := int(upper.substr(10).strip_edges().to_int())
			if aid > 0:
				anim_id = aid
		else:
			# 遇到 IF / 状态 / 资源 / 公共事件等非标准指令，直接退回原 _run_list
			return false
	if eff_args_list.is_empty():
		return false

	var iter_targets: Array = seq.all_targets if not seq.all_targets.is_empty() else [null]
	var alive_dedup: Array = []
	var first_non_null = null
	for t in iter_targets:
		if t == null:
			continue
		if first_non_null == null:
			first_non_null = t
		if not t.is_dead() and not alive_dedup.has(t):
			alive_dedup.append(t)
	var anim_targets: Array = alive_dedup if not alive_dedup.is_empty() else ([first_non_null] if first_non_null != null else [])

	# 1) 开场仅 1 次施法动作 + 1 次去重技能动画（全屏 position==3 仅传 1 目标，消除 8 次叠播）
	seq._list = list
	if not seq._seq_open:
		seq._open_seq_resume("target", seq._phase_entered)
	if has_chant:
		seq.targets = [anim_targets[0]] if not anim_targets.is_empty() else []
		var cm := seq._visual_entry("MOTION CHANT", ["user"])
		cm.broke = false
		cm.user_dead = seq.user.is_dead()
		seq.logs.append(cm)
	if anim_id > 0 and not anim_targets.is_empty():
		var anim_data := XDB.rec("Animations", anim_id)
		var anim_a0: Array = [anim_targets[0]] if int(anim_data.get("position", 1)) == 3 else anim_targets.duplicate()
		seq.targets = anim_a0
		var am := {
			"type": "seq",
			"name": "ANIMATION %d" % anim_id,
			"args": ["target"],
			"targets": anim_a0,
			"a0": anim_a0,
			"moves": seq.logic.move_flags(),
			"broke": false,
			"user_dead": seq.user.is_dead(),
		}
		seq.logs.append(am)

	# 2) 按原 all_targets × eff_args_list 严格逐段结算
	var n_t := iter_targets.size()
	var n_e := eff_args_list.size()
	var seg_since_gate := 0
	for ti in n_t:
		var t = iter_targets[ti]
		if ti > 0 and seq._seq_open:
			seq.logs.append({"type": "seq_target"})
		seq.targets = [t] if t != null else []
		# 按目标开头交还 XBattleStream
		if seq.stream != null and (n_t > 1 or seg_since_gate == 0):
			seq.stream.gate()
			seg_since_gate = 0
		for ei in n_e:
			# 每 2 段分片交还 XBattleStream，保证单次 pull < 12ms、不跨 33ms 帧尖峰
			var mid_split := n_t > 1 and n_e >= 4 and ei > 0 and ei % 2 == 0
			if not seq._seq_open:
				seq._open_seq_resume("target", seq._phase_entered)
			if n_t == 1 and ei > 0:
				var wm := {
					"type": "seq",
					"name": "WAIT",
					"args": ["2"],
					"targets": seq.targets.duplicate(),
					"a0": [],
					"moves": seq.logic.move_flags(),
					"broke": false,
					"user_dead": seq.user.is_dead(),
				}
				seq.logs.append(wm)
			elif mid_split:
				var mw := {
					"type": "seq",
					"name": "WAIT",
					"args": ["1"],
					"targets": seq.targets.duplicate(),
					"a0": [],
					"moves": seq.logic.move_flags(),
					"broke": false,
					"user_dead": seq.user.is_dead(),
				}
				seq.logs.append(mw)
			if seq.stream != null and ((n_t == 1 and ei > 0 and seg_since_gate >= 2) or mid_split):
				seq.stream.gate()
				seg_since_gate = 0
			var eff_args: Array = eff_args_list[ei]
			seq._line = ei
			var mark := seq._visual_entry("ACTION EFFECT", eff_args)
			seq.logs.append(mark)
			seq._gains = []
			var before_len := seq.logs.size()
			seq._action_effect(eff_args)
			var got_slice: Array = seq.logs.slice(before_len)
			var is_last_slot := (ti == n_t - 1) and (ei == n_e - 1)
			var has_cr := false
			for x in got_slice:
				if x is Dictionary and str(x.get("type", "")) in ["counter", "reflect"]:
					has_cr = true
					break
			if not has_cr and not is_last_slot:
				for x in got_slice:
					if x is Dictionary and str(x.get("type", "")) == "hit" \
							and is_same(x.get("user"), seq.user) \
							and not bool(x.get("counter", false)) \
							and (x.get("added", []) as Array).is_empty() \
							and (x.get("removed", []) as Array).is_empty() \
							and not bool(x.get("died", false)):
						x["compact_hit"] = true
			seq._sync_state_reserves()
			mark.broke = seq._break
			mark.user_dead = seq.user.is_dead()
			seg_since_gate += 1
			if seq._break:
				return true
			# 每段后（除最末段交给 follow 段首 checkpoint）严格放行公共事件检查点，次数与原序列完全一致
			if not is_last_slot and seq._pending_ce:
				seq._checkpoint()
				if seq.logic.aborted or seq.logic.game_over or (seq.logic.is_over() and seq.user.is_dead()):
					seq._break = true
					return true
		# 全体／连击目标间插 1 帧短节拍，错开弹字并配合流式分片
		if n_t > 1 and ti < n_t - 1 and seq._seq_open:
			var tw := {
				"type": "seq",
				"name": "WAIT",
				"args": ["1"],
				"targets": seq.targets.duplicate(),
				"a0": [],
				"moves": seq.logic.move_flags(),
				"broke": false,
				"user_dead": seq.user.is_dead(),
			}
			seq.logs.append(tw)
	return true


## FAST_AI_PREVIEW：西游档利姆露 6 招智能 AI 估伤复用同招 damage.before 预备帧与同特征目标缓存，
## 结果与 XBattleEval.hit_value（XDamage.preview_detail）逐位一致，单次选招从 ~96ms 降到 ~12ms。
static func ai_preview_hit(ev: XBattleEval, a: XBattler, t: XBattler, rec: Dictionary, raw: float) -> float:
	if not FAST_AI_PREVIEW or ev == null or a == null or t == null:
		return ev.hit_value(a, t, rec, raw)
	var eid := ev.get_instance_id()
	if _ai_eval_id != eid or _ai_eval_view != ev.view or _ai_eval_gen != XActor._write_gen:
		_ai_eval_id = eid
		_ai_eval_view = ev.view
		_ai_eval_gen = XActor._write_gen
		_ai_hit_cache.clear()
		_ai_before_cache.clear()

	var sid := int(rec.get("id", 0))
	var check_wk := bool(ev.opts.get("check_weakness", true))
	var race_d: Dictionary = XRaceBattle.data_of(a)
	var race_empty := race_d.is_empty() or int(race_d.get("race", -1)) < 0
	var safe_enemy := (t is XEnemy) and race_empty and XActorDamageHooks.RECORD == null \
		and XBlackFlash.damage_ops(t).is_empty() and not XAlienBattle.has(t, "inversebone")

	# 1) 同特征敌人直接复用最终预览伤
	var sig := ""
	if safe_enemy:
		var erates := ""
		if check_wk:
			for el in XDamage.action_elements(rec, a):
				erates += ",%d:%.4f" % [int(el), t.element_rate(int(el))]
		sig = "%d|%d|%.6f|%d|%.4f|%.4f|%.4f|%d|%d|%d|%s|%s|%s" % [
			a.get_instance_id(), sid, raw, int((t as XEnemy).enemy_id),
			t.mdf, t.mdr, t.grd, 1 if t.is_guard() else 0,
			1 if check_wk else 0, 1 if XGuardianRework.neutral(t) else 0,
			str(t.state_ids), str(t.buffs), erates
		]
		if _ai_hit_cache.has(sig):
			return float(_ai_hit_cache[sig])

	# 2) 不同种敌人复用同招 _batch_report 跳过 XModuleRegistry.dispatch 深度冻结
	var o := {"critical": false, "vars": ev.vars(), "rawValue": raw, "battleRound": maxi(1, ev.logic.turn), "tianqi_logic": ev.logic}
	if not check_wk:
		o.elements = [0]
	var bkey := "%d|%d|%s" % [a.get_instance_id(), sid, str(a.state_ids)]
	var val := 0.0
	if safe_enemy and _ai_before_cache.has(bkey):
		o._batch_report = _ai_before_cache[bkey]
		val = float(XDamage.preview_detail(rec, a, t, o).value)
	elif safe_enemy:
		o._capture_report = true
		var det := XDamage.preview_detail(rec, a, t, o)
		val = float(det.value)
		if det.has("_batch_report"):
			_ai_before_cache[bkey] = det._batch_report
	else:
		val = ev.hit_value(a, t, rec, raw)

	if sig != "":
		_ai_hit_cache[sig] = val
	return val


## 记录本次出招对敌方的实际命中
static func on_hit(u: XBattler, skill: Dictionary, target: XBattler, r: Dictionary) -> void:
	if _action_frame.is_empty():
		return
	if not is_same(_action_frame.get("actor"), u) or int(_action_frame.get("skill_id", 0)) != int(skill.get("id", 0)):
		return
	if target == null or target == u:
		return
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	_action_frame["hits"] = int(_action_frame.get("hits", 0)) + 1
	var ht: Array = _action_frame["hit_targets"]
	if not ht.has(target):
		ht.append(target)


## 整招全部命中段完成后统一结算一次（回 TP、黑炎灼蚀、别西卜回血、捕食叠层／消费／乌列尔留层）
static func finish_action(logic, u: XBattler, _skill: Dictionary) -> Array:
	var logs := []
	if _action_frame.is_empty():
		return logs
	if not is_same(_action_frame.get("actor"), u):
		return logs
	var frame := _action_frame.duplicate()
	_action_frame.clear()
	if not xiyou_save_on() or not (u is XActor) or int(u.actor_id) != ACTOR:
		return logs
	var sid := int(frame.skill_id)
	var snap_stacks := int(frame.stacks)
	var hits := int(frame.hits)
	var hit_targets: Array = frame.hit_targets

	# 1) 整招一次回 TP（命中至少 1 段）
	if hits > 0 and CAST_TP_GAIN.has(sid) and u.is_alive():
		var gain := floorf(float(CAST_TP_GAIN[sid]) * u.tcr)
		if gain > 0.0:
			u.tp = minf(u.max_tp(), u.tp + gain)

	# 2) 黑炎狱：命中目标附加一次 19634 黑炎灼蚀（魔防 -20%，2 回合）
	if sid == SK_HELL_FLARE and hits > 0:
		for t in hit_targets:
			if t is XBattler and t.is_alive():
				if logic != null and logic.has_method("_state_add"):
					if XTianqiCombat.foe_lands(logic, u, t, ST_SCORCH):
						logic._state_add(t, ST_SCORCH)
				else:
					t.add_state(ST_SCORCH)

	# 3) 暴食之王·别西卜：整招后回复自身 15% 最大生命（仅一次）
	if sid == SK_BEELZEBUB and u.is_alive():
		var heal := floorf(u.mhp * float(BEELZEBUB_HEAL_PCT) / 100.0)
		if heal > 0.0:
			if logic != null and logic.has_method("gain_hp"):
				logic.gain_hp(u, heal)
			else:
				u.hp = minf(u.mhp, u.hp + heal)

	# 4) 捕食层数更新（整招仅一次）
	if u.is_alive():
		if STACK_GAIN_SKILLS.has(sid):
			if u.skill_ids.has(SK_PREDATOR) and hits > 0:
				set_predation(logic, u, mini(3, snap_stacks + 1))
		elif STACK_CONSUME_SKILLS.has(sid):
			if u.skill_ids.has(SK_URIEL) and snap_stacks >= 1:
				set_predation(logic, u, 1)
			else:
				set_predation(logic, u, 0)
	return logs


## 模块公式（XFormulaExecution "rimuru"）：全整数系数，支持快照锁定与 AI 预览
static func formula(a, item: Dictionary) -> float:
	if a == null:
		return 0.0
	var id := int(item.get("id", 0))
	if not SK_BASE.has(id):
		return 0.0
	var use_snap := not _action_frame.is_empty() and is_same(_action_frame.get("actor"), a) and int(_action_frame.get("skill_id", 0)) == id
	var mat := float(_action_frame.mat) if use_snap else float(a.mat)
	var stacks := int(_action_frame.stacks) if use_snap else predation_stacks(a)
	var base := float(SK_BASE[id])
	var coef := float(skill_coef(id))
	var mastery := float(a.skillMasteryLevel(id)) if a.has_method("skillMasteryLevel") else 0.0
	var raw := (base + mat * coef) * (1.0 + mastery)
	if STACK_BONUS_PCT.has(id):
		raw = raw * float(100 + stacks * int(STACK_BONUS_PCT[id])) / 100.0
	return raw


## 伤害钩子（XActorDamageHooks）：强制 6 招走 magical 模式，并为神之怒／别西卜附加魔防穿透
static func damage_ops(item: Dictionary, a: XBattler) -> Array:
	if not xiyou_save_on() or not (a is XActor):
		return []
	var id := int(item.get("id", 0))
	if not EXCLUSIVE_SKILLS.has(id):
		return []
	var ops := [{"op": "set", "field": "mode", "value": "magical"}]
	if id == SK_MEGIDDO:
		ops.append({"op": "mul", "field": "magicalDefenseRate", "value": float(100 - MEGIDDO_MDF_PIERCE_PCT) / 100.0})
	elif id == SK_BEELZEBUB:
		ops.append({"op": "mul", "field": "magicalDefenseRate", "value": float(100 - BEELZEBUB_MDF_PIERCE_PCT) / 100.0})
	return ops


## 誓约之王·乌列尔（19625）物防／魔防比率 +50%（XActorModules.param_rate）
static func param_rate(a, i: int) -> float:
	if XActor.GATE_HOIST and (not (a is XActor) or int(a.actor_id) != ACTOR):
		return 1.0  # T785：每次读能力值都调，先比角色号（都是只读判断，次序不影响结果）
	if not xiyou_save_on() or not (a is XActor) or int(a.actor_id) != ACTOR:
		return 1.0
	if (i == 3 or i == 5) and a.skill_ids.has(SK_URIEL):
		return float(100 + URIEL_DEF_PCT) / 100.0
	return 1.0


## 强化石点数并入 SkillPass（XActorModules.passive_cache）
static func passive_cache(a, c: Dictionary) -> void:
	if XActor.GATE_HOIST and (not (a is XActor) or int(a.actor_id) != ACTOR):
		return  # T785：同 param_rate，先比角色号
	if not xiyou_save_on() or not (a is XActor) or int(a.actor_id) != ACTOR:
		return
	var pts := stone_pts(XState.current)
	if pts <= 0:
		return
	var add := float(pts) / 100.0
	for sid in EXCLUSIVE_SKILLS:
		var row: Dictionary = c.skillPass.get(sid, {"rate": 0.0, "flat": 0.0})
		row.rate = float(row.get("rate", 0.0)) + add
		c.skillPass[sid] = row


## 低级专武 W93（level < 75）未合法卸下前，从战斗有效装备视图 equip_list 排除其全部贡献（P2-4 闭合）
static func is_suppressed_w93(a, e) -> bool:
	if not (a is XActor) or not (e is Dictionary) or not xiyou_save_on():
		return false
	return str(e.get("kind", "")) == "weapon" and int(e.get("base", e.get("id", 0))) == WPN_ETERNAL and int(a.level) < WPN_REQ_LEVEL


static func has_suppressed_w93(a) -> bool:
	if not (a is XActor) or not xiyou_save_on() or int(a.level) >= WPN_REQ_LEVEL:
		return false
	for e in a.equips:
		if e is Dictionary and is_suppressed_w93(a, e):
			return true
	return false


## ---- 强化石（155 小 +2% / 151 大 +20%，上限 +100%，满点停售） ----

static func stone_pts(s: XState) -> int:
	if s == null:
		return 0
	return clampi(int(s.flags.get(FLAG_STONE_PTS, 0)), 0, STONE_MAX)


static func is_stone_item(item) -> bool:
	if not (item is Dictionary) or item.has("instanceId"):
		return false
	var id := int(item.get("id", 0))
	return id == ITEM_STONE_SMALL or id == ITEM_STONE_LARGE


static func owns_rimuru(s: XState) -> bool:
	return s != null and (s.party.has(ACTOR) or s.saved_actors.has(ACTOR))


static func stones_on_sale(s: XState = null) -> bool:
	var st := s if s != null else XState.current
	if not xiyou_save_on(st):
		return false
	if not XImportedBalance.rimuru_gate_met() or not owns_rimuru(st):
		return false
	if STONE_CAP_DELIST and stone_pts(st) >= STONE_MAX:
		return false
	return true


static func stone_buy_blocked(s: XState, item_id: int) -> bool:
	if item_id != ITEM_STONE_SMALL and item_id != ITEM_STONE_LARGE:
		return false
	if not xiyou_save_on(s):
		return false
	return not stones_on_sale(s)


static func fabao_127_delisted(s: XState = null) -> bool:
	var st := s if s != null else XState.current
	if not FABAO_127_DELIST:
		return false
	if st != null and XTianqi.active(st):
		return false
	return REWORK or XImportedBalance.RELEASE_RIMURU


## 仅限利姆露使用，满 100 点拒用不扣道具；返回 {"ok": bool, "msg": String}
static func use_stone(s: XState, target, item_id: int) -> Dictionary:
	if not xiyou_save_on(s) or s == null:
		return {"ok": false, "msg": "这个存档里用不了利姆露强化石"}
	if item_id != ITEM_STONE_SMALL and item_id != ITEM_STONE_LARGE:
		return {"ok": false, "msg": "无效的强化石"}
	if s.item_count(item_id) <= 0:
		return {"ok": false, "msg": "强化石数量不足"}
	if not (target is XActor) or int(target.actor_id) != ACTOR:
		return {"ok": false, "msg": "只有利姆露能够吸收强化石中的魔素"}
	var cur := stone_pts(s)
	if cur >= STONE_MAX:
		return {"ok": false, "msg": "利姆露的技能强化已达上限（+100%）"}
	var gain := STONE_SMALL_PTS if item_id == ITEM_STONE_SMALL else STONE_LARGE_PTS
	var nxt := mini(STONE_MAX, cur + gain)
	s.gain_item(item_id, -1)
	s.flags[FLAG_STONE_PTS] = nxt
	(target as XActor).refresh_passive()
	if nxt >= STONE_MAX:
		return {"ok": true, "msg": "利姆露的技能强化已达上限（+100%）"}
	return {"ok": true, "msg": "利姆露专属主动技能伤害+%d%%（当前+%d%%）" % [nxt - cur, nxt]}


## ---- 号角 494 提交点预检、预约未执行退款（P2-3 / P2-4）与 CE 2526 原子招募 ----

static func is_rimuru_horn(item) -> bool:
	return item is Dictionary and not item.has("instanceId") and int(item.get("id", 0)) == HORN


## 小o P3-1：通用入队口（事件、调试、别的模块直接 XState.add_actor）在四阶前且无老档资格时不放 166 入队，
## 免得绕过号角门控白拿法宝 127；返回空串代表放行。已在队伍／角色仓库、开关关（REWORK／RELEASE_RIMURU）照旧。
static func join_block_reason(s: XState, id: int) -> String:
	if id != ACTOR or _join_bypass or not xiyou_save_on(s):
		return ""
	if not XImportedBalance._rimuru_mode_open(s):
		return ""
	if s.party.has(ACTOR) or s.saved_actors.has(ACTOR) or XImportedBalance.rimuru_horn_on_sale(s):
		return ""
	return NOTICE_GATE


## 在 item_scene._use_direct 扣件前拦死（零消耗）；返回空串代表放行
static func horn_use_block_reason(s: XState, item: Dictionary) -> String:
	if not is_rimuru_horn(item):
		return ""
	if s == null:
		return "当前无法使用伙伴号角"
	if XTianqi.active(s) or XImportedBalance.horn_id_disabled(HORN, s):
		return NOTICE_MODE
	if not XItemMarks.can_acquire_actor(s, ACTOR):
		return XItemMarks.SUPER_NOTICE
	if not XImportedBalance.rimuru_horn_on_sale(s):
		return NOTICE_GATE
	if s.party.has(ACTOR) or s.saved_actors.has(ACTOR):
		return "利姆露已在队伍或角色仓库中，无需重复召唤"
	if s.peek_common_event() == CE_RECRUIT:
		return "利姆露正在赶来，请先回到地图上"
	return ""


## 扣 1 支号角后立刻挂载一次性内存事务令牌（含扣件前的老档一次性资格 legacy_grant）
static func arm_horn_use(s: XState, legacy_grant: bool) -> void:
	if s == null:
		return
	var sid := s.get_instance_id()
	var prev: Dictionary = _horn_pending.get(sid, {})
	var cnt := int(prev.get("count", 0)) + 1
	_horn_pending[sid] = {
		"state": weakref(s),
		"count": cnt,
		"legacy_grant": bool(prev.get("legacy_grant", false)) or legacy_grant,
		"executing": false,
	}


static func pending_horn_count(s: XState) -> int:
	if s == null:
		return 0
	var row = _horn_pending.get(s.get_instance_id())
	if not (row is Dictionary):
		return 0
	return int(row.get("count", 0))


## map_scene.run_common_event 真正开始跑 CE 2526 时标记 executing，防止 clear_common_event 误退
static func begin_ce2526(s: XState) -> void:
	if s == null:
		return
	var row = _horn_pending.get(s.get_instance_id())
	if row is Dictionary:
		row["executing"] = true


## map_scene.run_common_event 跑完（或 CE 为空／中途异常未消费令牌）保底结算退还
static func end_ce2526(s: XState) -> void:
	if s == null:
		return
	var sid := s.get_instance_id()
	var row = _horn_pending.get(sid)
	if not (row is Dictionary):
		return
	row["executing"] = false
	var cnt := int(row.get("count", 0))
	if cnt > 0:
		_horn_pending.erase(sid)
		s.gain_item(HORN, cnt)


## 单槽预约被另一事件覆盖、或外部直接 clear_common_event 丢弃 2526 时立刻退还号角（闭合 P2-4）
static func on_reservation_discarded(s: XState, old_ce_id: int) -> void:
	if s == null or old_ce_id != CE_RECRUIT:
		return
	var sid := s.get_instance_id()
	var row = _horn_pending.get(sid)
	if not (row is Dictionary) or bool(row.get("executing", false)):
		return
	var cnt := int(row.get("count", 0))
	_horn_pending.erase(sid)
	if cnt > 0:
		s.gain_item(HORN, cnt)


## 切换当前存档时若旧档留有未执行的预约号角，先行退还
static func flush_unrun_horn(s: XState) -> void:
	if s == null:
		return
	var sid := s.get_instance_id()
	var row = _horn_pending.get(sid)
	if not (row is Dictionary) or bool(row.get("executing", false)):
		return
	var cnt := int(row.get("count", 0))
	_horn_pending.erase(sid)
	if cnt > 0:
		s.gain_item(HORN, cnt)


static func _take_horn_token(s: XState) -> Dictionary:
	if s == null:
		return {"from_horn": false, "legacy_grant": false}
	var sid := s.get_instance_id()
	var row = _horn_pending.get(sid)
	if not (row is Dictionary) or int(row.get("count", 0)) <= 0:
		return {"from_horn": false, "legacy_grant": false}
	var cnt := int(row.get("count", 0)) - 1
	var lg := bool(row.get("legacy_grant", false))
	if cnt <= 0:
		_horn_pending.erase(sid)
	else:
		row["count"] = cnt
	return {"from_horn": true, "legacy_grant": lg}


## CE 2526 原子招募事务（西游档副本脚本调用；闭合 P2-3 单支老号角与 P2-4 失败退款／不误发装备）
static func recruit_via_ce2526(s: XState, notice := Callable()) -> bool:
	var tok := _take_horn_token(s)
	var from_horn := bool(tok.from_horn)
	var legacy_grant := bool(tok.legacy_grant)
	var emit := func(msg: String):
		if notice.is_valid():
			notice.call(msg)
		else:
			XToast.show_text(msg)
	if s == null:
		return false
	var was_in_party := s.party.has(ACTOR)
	var was_in_warehouse := s.saved_actors.has(ACTOR)
	var mode_ok := XImportedBalance._rimuru_mode_open(s)
	var gate_ok := XImportedBalance.rimuru_horn_on_sale(s) or (from_horn and legacy_grant and mode_ok)
	var diff_ok := XItemMarks.can_acquire_actor(s, ACTOR)
	if was_in_party or was_in_warehouse:
		if from_horn:
			s.gain_item(HORN, 1)
			emit.call("利姆露已在队伍或角色仓库中，无需重复召唤")
		return false
	if not mode_ok:
		if from_horn:
			s.gain_item(HORN, 1)
			emit.call(NOTICE_MODE)
		return false
	if not diff_ok:
		if from_horn:
			s.gain_item(HORN, 1)
		emit.call(XItemMarks.SUPER_NOTICE)
		return false
	if not gate_ok:
		if from_horn:
			s.gain_item(HORN, 1)
			emit.call(NOTICE_GATE)
		return false

	_join_bypass = true
	s.add_actor(ACTOR, notice)
	_join_bypass = false
	if was_in_party or not s.party.has(ACTOR):
		if from_horn:
			s.gain_item(HORN, 1)
			emit.call("利姆露入队失败，已退还伙伴号角")
		return false

	# 本次新入队成功：全本档无 W93 才发 1 把入背包（不重复发 A127；A127 由 on_join 统一穿戴）
	if not _save_has_gear(s, "weapon", WPN_ETERNAL):
		s.gain_gear("weapon", WPN_ETERNAL, 1, "horn|weapon:%d" % WPN_ETERNAL)
	on_join(s, notice)
	emit.call("伙伴 %s 加入队伍" % XTextFix.actor_name(ACTOR, "利姆露"))
	return true


## ---- 首次入队自动穿戴法宝 127、普通仓取出事务、原槽异法宝重试、低级 W93 卸装（P2-4 / P2-5） ----

static func _fabao_slot(a: XActor) -> int:
	if a == null:
		return -1
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == 13:
			return i
	return -1


static func _is_gear_base(e, kind: String, base_id: int) -> bool:
	return e is Dictionary and str(e.get("kind", "")) == kind and int(e.get("base", e.get("id", 0))) == base_id


static func _save_has_gear(s: XState, kind: String, base_id: int) -> bool:
	if s == null:
		return false
	for a in s.actors.values():
		for e in a.raw_equip_list():
			if _is_gear_base(e, kind, base_id):
				return true
	for e in s.gear:
		if _is_gear_base(e, kind, base_id):
			return true
	for w in s.warehouses.values():
		var list: Array = w.get("items", {}).get(kind, [])
		for e in list:
			if _is_gear_base(e, kind, base_id):
				return true
	return false


static func _gear_quality_tuple(s: XState, item: Dictionary) -> Array:
	var is_locked := 1 if (XItemMarks.is_locked(s, item) or XAlienation.locked(item)) else 0
	var orbs := 0
	for slot_item in item.get("augmentSlotItems", []):
		if slot_item != null and str(slot_item) != "" and str(slot_item) != "0":
			orbs += 1
	var invest := (item.get("upgrades", []) as Array).size() + orbs \
		+ (item.get("affixIds", []) as Array).size() + (item.get("runewords", []) as Array).size()
	var lv := int(item.get("level", 1))
	var xp := int(item.get("exp", 0))
	var psum := 0.0
	for v in item.get("params", []):
		psum += float(v)
	return [is_locked, invest, lv, xp, psum]


## 返回 a 是否严格优于 b（品质元组降序，全项并列按原容器下标升序）
static func _better_candidate(a_row: Dictionary, b_row: Dictionary) -> bool:
	var qa: Array = a_row.q
	var qb: Array = b_row.q
	for i in qa.size():
		if qa[i] != qb[i]:
			return qa[i] > qb[i]
	return int(a_row.idx) < int(b_row.idx)


static func _pick_best_qualified(s: XState, a: XActor, slot: int, list: Array) -> Dictionary:
	var best := {}
	for i in list.size():
		var e = list[i]
		if not _is_gear_base(e, "armor", ARM_FABAO):
			continue
		if not XEquipment.fits(a, slot, e) or not XAlienation.can_change(s, a, slot, e):
			continue
		var cand := {"item": e, "idx": i, "q": _gear_quality_tuple(s, e)}
		if best.is_empty() or _better_candidate(cand, best):
			best = cand
	return best


static func _pending_slot_snapshot(cur) -> Dictionary:
	if cur is Dictionary and not cur.is_empty():
		return {
			"active": true,
			"prev_id": str(cur.get("instanceId", "")),
			"prev_base": int(cur.get("base", cur.get("id", 0))),
			"prev_kind": str(cur.get("kind", "")),
		}
	return {"active": true, "prev_id": "", "prev_base": 0, "prev_kind": ""}


static func _same_slot_item(cur, snap) -> bool:
	if not (snap is Dictionary):
		return false
	var prev_id := str(snap.get("prev_id", ""))
	var prev_base := int(snap.get("prev_base", 0))
	if cur == null or (cur is Dictionary and cur.is_empty()):
		return prev_id == "" and prev_base == 0
	if not (cur is Dictionary):
		return false
	if prev_id != "":
		return str(cur.get("instanceId", "")) == prev_id
	return prev_base > 0 and int(cur.get("base", cur.get("id", 0))) == prev_base and str(cur.get("kind", "")) == str(snap.get("prev_kind", ""))


static func _try_equip_127(s: XState, a: XActor, notice := Callable()) -> bool:
	var emit := func(msg: String):
		if notice.is_valid():
			notice.call(msg)
		else:
			XToast.show_text(msg)
	var slot := _fabao_slot(a)
	if slot < 0:
		return false
	if _is_gear_base(a.equips[slot], "armor", ARM_FABAO):
		s.flags[FLAG_JOINED_127] = true
		s.flags.erase(FLAG_PENDING_127)
		return true

	# 优先 1：背包合格候选
	var best_row := _pick_best_qualified(s, a, slot, s.gear)
	var best = best_row.get("item") if not best_row.is_empty() else null

	# 优先 2：本档普通仓库合格候选（仓库键名升序遍历，复用 XWarehouse.withdraw 取出进包）
	if best == null and not s.warehouses.is_empty():
		var wh_keys := s.warehouses.keys()
		wh_keys.sort()
		var wh_best := {}
		var wh_name := ""
		for wk in wh_keys:
			var w: Dictionary = s.warehouses[wk]
			var armors: Array = w.get("items", {}).get("armor", [])
			var cand := _pick_best_qualified(s, a, slot, armors)
			if not cand.is_empty():
				if wh_best.is_empty() or _better_candidate(cand, wh_best):
					wh_best = cand
					wh_name = str(wk)
		if not wh_best.is_empty() and wh_name != "":
			var prev_active := XWarehouse.last_active
			XWarehouse.last_active = wh_name
			var withdrew := XWarehouse.withdraw(s, "armor", wh_best.item)
			XWarehouse.last_active = prev_active
			if withdrew:
				best = wh_best.item

	# 优先 3：全本档无任一 Armor 127（跨档星级仓库不参与去重）才新造 1 件入背包
	if best == null and not _save_has_gear(s, "armor", ARM_FABAO):
		var before_sz := s.gear.size()
		s.gain_gear("armor", ARM_FABAO, 1, "horn|armor:%d" % ARM_FABAO)
		if s.gear.size() > before_sz and _is_gear_base(s.gear.back(), "armor", ARM_FABAO):
			best = s.gear.back()

	var cur_slot = a.equips[slot]
	if best != null:
		var ok := XEquipment.change(s, a, slot, best)
		if ok and _is_gear_base(a.equips[slot], "armor", ARM_FABAO):
			s.flags[FLAG_JOINED_127] = true
			s.flags.erase(FLAG_PENDING_127)
			return true

	# 换装失败或无合格候选：不置完成标，保留 best 在背包零丢件，记录原槽快照供解锁后精准重试（P2-4）
	s.flags[FLAG_PENDING_127] = _pending_slot_snapshot(cur_slot)
	emit.call("永恒吞噬已放进背包（法宝栏暂时不能换装，恢复后会自动装上，也可以手动装）")
	return false


## 首次入队触发（由 XState.add_actor 与 recruit_via_ce2526 幂等调用）
static func on_join(s: XState, notice := Callable()) -> bool:
	if not xiyou_save_on(s) or s == null:
		return false
	if bool(s.flags.get(FLAG_JOINED_127, false)):
		return true
	if not (s.actors.has(ACTOR) or s.party.has(ACTOR) or s.saved_actors.has(ACTOR)):
		return false
	var a: XActor = s.actor(ACTOR)
	if a == null:
		return false
	return _try_equip_127(s, a, notice)


## 重试未完成的入队穿戴 127 与旧档低级 W93 卸装（在 after_load 与 XAlienation.resolve 之后调用）
static func retry_pending_equips(s: XState, notice := Callable()) -> int:
	if not xiyou_save_on(s) or s == null:
		return 0
	var changed := 0
	# 1) 重试入队穿戴 127（区分原槽始终未换 vs 玩家后续主动换装，闭合 P2-4）
	var pend127 = s.flags.get(FLAG_PENDING_127)
	var pend127_on: bool = (pend127 is bool and bool(pend127)) or (pend127 is Dictionary and bool(pend127.get("active", false)))
	if pend127_on and not bool(s.flags.get(FLAG_JOINED_127, false)):
		var a: XActor = s.actor(ACTOR) if (s.actors.has(ACTOR) or s.party.has(ACTOR) or s.saved_actors.has(ACTOR)) else null
		if a != null:
			var slot := _fabao_slot(a)
			if slot >= 0:
				var cur = a.equips[slot]
				if _is_gear_base(cur, "armor", ARM_FABAO):
					s.flags[FLAG_JOINED_127] = true
					s.flags.erase(FLAG_PENDING_127)
					changed += 1
				elif cur == null or (cur is Dictionary and cur.is_empty()) or (pend127 is Dictionary and _same_slot_item(cur, pend127)):
					if _try_equip_127(s, a, notice):
						changed += 1
				else:
					# 玩家主动换上了别的法宝：尊重手操，不再强行覆盖
					s.flags[FLAG_JOINED_127] = true
					s.flags.erase(FLAG_PENDING_127)
					changed += 1

	# 2) 重试旧档 <75 级已穿 W93 的合法卸装
	if bool(s.flags.get(FLAG_PENDING_93, false)):
		var res := _unequip_low_level_w93(s, notice)
		changed += int(res.changed)
	return changed


static func _unequip_low_level_w93(s: XState, notice := Callable()) -> Dictionary:
	var emit := func(msg: String):
		if notice.is_valid():
			notice.call(msg)
		else:
			XToast.show_text(msg)
	var changed := 0
	var still_pending := false
	for a in s.actors.values():
		if not (a is XActor) or int(a.level) >= WPN_REQ_LEVEL:
			continue
		for slot in a.equips.size():
			var e = a.equips[slot]
			if not _is_gear_base(e, "weapon", WPN_ETERNAL):
				continue
			if a.can_equip(e):
				continue
			var ok := XEquipment.change(s, a, slot, null)
			if ok:
				changed += 1
				emit.call("天外天·永恒吞噬需%d级才能穿戴，已自动卸回背包" % WPN_REQ_LEVEL)
			else:
				still_pending = true
				emit.call("天外天·永恒吞噬需%d级才能穿戴，等当前的锁定／异化选择结束后会自动卸回背包" % WPN_REQ_LEVEL)
	if still_pending:
		s.flags[FLAG_PENDING_93] = true
	elif s.flags.has(FLAG_PENDING_93):
		s.flags.erase(FLAG_PENDING_93)
		changed += 1
	return {"changed": changed, "pending": still_pending}


## ---- 读档双向同步（W93 / A127）、老档技能迁移与星级仓库同步 ----

static func is_tracked_gear(item) -> bool:
	if not (item is Dictionary):
		return false
	var kind := str(item.get("kind", ""))
	var base_id := int(item.get("base", item.get("id", 0)))
	return (kind == "weapon" and base_id == WPN_ETERNAL) or (kind == "armor" and base_id == ARM_FABAO)


static func sync_gear_for_state(s: XState, item: Dictionary) -> bool:
	var want_rework := REWORK and s != null and not XTianqi.active(s)
	return sync_gear_item(item, want_rework)


## XState.from_dict 末尾调用：双向同步 W93/A127、西游档老 166 技能迁移、低级 W93 合法卸下与待穿 127 重试
static func after_load(s: XState, notice := Callable()) -> int:
	if s == null:
		return 0
	var want_rework := REWORK and not XTianqi.active(s)
	var all := s.gear.duplicate()
	for a in s.actors.values():
		all.append_array(a.raw_equip_list())
	for w in s.warehouses.values():
		for list in w.get("items", {}).values():
			for v in list:
				if v is Dictionary:
					all.append(v)
	var seen := []
	var changed := 0
	for item in all:
		if not (item is Dictionary) or seen.any(func(x): return is_same(x, item)):
			continue
		seen.append(item)
		if sync_gear_item(item, want_rework):
			changed += 1

	# 西游档已有 166 的技能迁移（仅动 166 自身技能列表，保留通用技能书，绝不动共享原件）
	var rm: XActor = s.actors.get(ACTOR)
	if rm != null:
		if want_rework:
			for old_sk in OLD_SHARED_PASSIVES:
				if rm.skill_ids.has(old_sk):
					rm.skill_ids.erase(old_sk)
					changed += 1
			for pair in LEARNINGS:
				if int(rm.level) >= int(pair[0]) and not rm.skill_ids.has(int(pair[1])):
					rm.skill_ids.append(int(pair[1]))
					changed += 1
		else:
			for out_sk in OUT_SKILLS:
				if rm.skill_ids.has(out_sk):
					rm.skill_ids.erase(out_sk)
					changed += 1
			for st_id in OUT_STATES:
				if rm.state_ids.has(st_id):
					rm.state_ids.erase(st_id)
					rm.state_turns.erase(st_id)
					changed += 1

	if want_rework:
		var u_res := _unequip_low_level_w93(s, notice)
		changed += int(u_res.changed)
		changed += retry_pending_equips(s, notice)

	if changed > 0:
		for a in s.actors.values():
			a.param_mark_dirty()
			a.refresh_passive()
	return changed


static func _gear_pair(kind: String, base_id: int) -> Array:
	var tbl := "Weapons" if kind == "weapon" else "Armors"
	var arr = XDB.table(tbl)
	if not (arr is Array) or base_id <= 0 or base_id >= arr.size() or not (arr[base_id] is Dictionary):
		return []
	var orig: Dictionary = arr[base_id]
	var key := "%s:%d" % [kind, base_id]
	var cached = _gear_tpl_cache.get(key)
	if cached is Array and cached.size() == 2 and is_same(cached[0], orig):
		return cached
	var rw: Dictionary = orig.duplicate(true)
	if kind == "weapon" and base_id == WPN_ETERNAL:
		_patch_weapon_93(rw)
	elif kind == "armor" and base_id == ARM_FABAO:
		_patch_fabao_127(rw)
	var pair := [orig, rw]
	_gear_tpl_cache[key] = pair
	return pair


static func _traits_prefix_eq(own: Array, prefix: Array) -> bool:
	if own.size() < prefix.size():
		return false
	for i in prefix.size():
		if JSON.stringify(own[i]) != JSON.stringify(prefix[i]):
			return false
	return true


static func _base_trait_prefix_len(own_traits: Array, orig_traits: Array, rw_traits: Array) -> int:
	if _traits_prefix_eq(own_traits, orig_traits):
		return orig_traits.size()
	if _traits_prefix_eq(own_traits, rw_traits):
		return rw_traits.size()
	return -1


static func _base_note_prefix_len(own_note: String, orig_note: String, rw_note: String) -> int:
	if own_note.begins_with(orig_note):
		return orig_note.length()
	if own_note.begins_with(rw_note):
		return rw_note.length()
	return -1


## 双向同步单件 W93 / A127 实例（保留随机浮动、强化、宝珠、词缀、符文之语）
static func sync_gear_item(item: Dictionary, want_rework: bool) -> bool:
	if not is_tracked_gear(item):
		return false
	var kind := str(item.get("kind", ""))
	var base_id := int(item.get("base", item.get("id", 0)))
	var pair := _gear_pair(kind, base_id)
	if pair.size() != 2:
		return false
	var orig: Dictionary = pair[0]
	var rw: Dictionary = pair[1]
	var target: Dictionary = rw if want_rework else orig
	var changed := false

	# 1) W93 基础 params 差值双向同步（保留随机浮动与强化）
	if kind == "weapon" and base_id == WPN_ETERNAL and item.get("params") is Array and (item.params as Array).size() >= 8:
		var has_ver := int(item.get("_rimuruParamsVer", 0)) == 1
		if want_rework and not has_ver:
			for i in 8:
				item.params[i] = float(item.params[i]) + float(WPN_PARAMS_NEW[i] - WPN_PARAMS_ORIG[i])
			item["_rimuruParamsVer"] = 1
			changed = true
		elif not want_rework and has_ver:
			for i in 8:
				item.params[i] = float(item.params[i]) - float(WPN_PARAMS_NEW[i] - WPN_PARAMS_ORIG[i])
			item.erase("_rimuruParamsVer")
			changed = true

	# 2) traits 前缀替换，保留后缀词缀／强化／符文之语 traits
	var own_traits: Array = item.get("traits", [])
	var orig_traits: Array = orig.get("traits", [])
	var rw_traits: Array = rw.get("traits", [])
	var tgt_traits: Array = target.get("traits", [])
	if not _traits_prefix_eq(own_traits, tgt_traits):
		var plen := _base_trait_prefix_len(own_traits, orig_traits, rw_traits)
		if plen >= 0:
			item.traits = tgt_traits.duplicate(true) + own_traits.slice(plen).duplicate(true)
			changed = true

	# 3) note 前缀替换，保留词缀／符文之语追加备注
	var own_note := str(item.get("note", ""))
	var orig_note := str(orig.get("note", ""))
	var rw_note := str(rw.get("note", ""))
	var tgt_note := str(target.get("note", ""))
	var replaced_old_note := ""
	if not own_note.begins_with(tgt_note):
		var nlen := _base_note_prefix_len(own_note, orig_note, rw_note)
		if nlen >= 0:
			replaced_old_note = own_note.left(nlen)
			item.note = tgt_note + own_note.substr(nlen)
			changed = true

	# 4) meta 差异键同步（保留词缀／符文之语叠加）
	var orig_meta: Dictionary = orig.get("meta", {})
	var rw_meta: Dictionary = rw.get("meta", {})
	var tgt_meta: Dictionary = target.get("meta", {})
	var diff_keys := {}
	for k in orig_meta:
		if not rw_meta.has(k) or orig_meta[k] != rw_meta[k]:
			diff_keys[k] = true
	for k in rw_meta:
		if not orig_meta.has(k) or orig_meta[k] != rw_meta[k]:
			diff_keys[k] = true
	if replaced_old_note != "":
		for m in RegEx.create_from_string("<([^<>:]+)(?::[^>]*)?>").search_all(replaced_old_note):
			var mk := m.get_string(1)
			if not tgt_meta.has(mk):
				diff_keys[mk] = true
	var desired_meta := {}
	for k in diff_keys:
		if tgt_meta.has(k):
			desired_meta[k] = tgt_meta[k]
	var default_tbl := "Weapons" if kind == "weapon" else "Armors"
	for affix in item.get("affixIds", []):
		if not (affix is Dictionary):
			continue
		var af_rec := XDB.rec(str(affix.get("table", default_tbl)), int(affix.get("id", 0)))
		var af_meta: Dictionary = af_rec.get("meta", {})
		for k in af_meta:
			if diff_keys.has(k):
				desired_meta[k] = af_meta[k]
	var rw_tpls := XXufeng._runeword_templates(item, kind)
	if not rw_tpls.is_empty():
		var numeric := RegEx.create_from_string("^\\s*(-?\\d+(?:\\.\\d+)?)\\s*(%?)\\s*$")
		var tag_re := RegEx.create_from_string("<([^<>:]+)(:?)([^>]*)>")
		for tpl in rw_tpls:
			for m in tag_re.search_all(str(tpl.get("note", ""))):
				var rk := m.get_string(1)
				if not diff_keys.has(rk):
					continue
				if m.get_string(2) != ":":
					desired_meta[rk] = true
					continue
				var old_m := numeric.search(str(desired_meta.get(rk, "")))
				var extra_m := numeric.search(m.get_string(3))
				desired_meta[rk] = " " + str(float(old_m.get_string(1)) + float(extra_m.get_string(1))) \
					+ (old_m.get_string(2) if old_m.get_string(2) != "" else extra_m.get_string(2)) if (old_m and extra_m) else m.get_string(3)
	var own_meta: Dictionary = item.get("meta", {})
	if not (own_meta is Dictionary):
		own_meta = {}
		item["meta"] = own_meta
	for k in diff_keys:
		if desired_meta.has(k):
			if not own_meta.has(k) or own_meta[k] != desired_meta[k]:
				own_meta[k] = desired_meta[k]
				changed = true
		elif own_meta.has(k):
			own_meta.erase(k)
			changed = true

	# 5) customParams（W93 成长表）
	if target.has("customParams"):
		if JSON.stringify(item.get("customParams", {})) != JSON.stringify(target.customParams):
			item["customParams"] = target.customParams.duplicate(true)
			changed = true

	# 6) yep.elementAmplify（覆盖原版／重做并集所有元素键，杜绝旧 800% 残留，同时保留词缀／符文之语／强化／宝珠叠加）
	var orig_ea: Dictionary = orig.get("yep", {}).get("elementAmplify", {})
	var rw_ea: Dictionary = rw.get("yep", {}).get("elementAmplify", {})
	var tgt_ea: Dictionary = target.get("yep", {}).get("elementAmplify", {})
	var all_eks := {}
	for ek in orig_ea:
		all_eks[str(ek)] = true
	for ek in rw_ea:
		all_eks[str(ek)] = true
	if not all_eks.is_empty():
		var base_calc := {}
		for ek in all_eks:
			base_calc[ek] = float(tgt_ea.get(ek, 0.0))
		for affix in item.get("affixIds", []):
			if not (affix is Dictionary):
				continue
			var af_rec := XDB.rec(str(affix.get("table", default_tbl)), int(affix.get("id", 0)))
			var af_ea: Dictionary = af_rec.get("yep", {}).get("elementAmplify", {})
			for ek in base_calc:
				if af_ea.has(ek):
					base_calc[ek] = float(base_calc[ek]) + float(af_ea[ek])
		for tpl in rw_tpls:
			var tpl_ea: Dictionary = tpl.get("yep", {}).get("elementAmplify", {})
			for ek in base_calc:
				if tpl_ea.has(ek):
					base_calc[ek] = float(base_calc[ek]) + float(tpl_ea[ek])
		for upg in item.get("upgrades", []):
			if not (upg is Dictionary) or not upg.has("item"):
				continue
			var u_item := XDB.rec("Items", int(upg.item))
			var u_rule := XGearUpgrade.rule(u_item)
			for eff in u_rule.get(kind, []):
				if eff is Dictionary and str(eff.get("op", "")) == "element":
					var ek := str(int(eff.get("element", 0)))
					if base_calc.has(ek):
						base_calc[ek] = float(base_calc[ek]) + float(eff.get("value", 0.0))
		var orb_ea := XXufeng._orb_element_amplify(item)
		for ek in base_calc:
			if orb_ea.has(ek):
				base_calc[ek] = float(base_calc[ek]) + float(orb_ea[ek])
		var own_yep: Dictionary = item.get("yep", {}) if item.get("yep") is Dictionary else {}
		var own_ea: Dictionary = (own_yep.get("elementAmplify", {}) as Dictionary).duplicate() if own_yep.get("elementAmplify") is Dictionary else {}
		var ea_changed := false
		for ek in base_calc:
			var want_v := snappedf(float(base_calc[ek]), 0.0001)
			if is_zero_approx(want_v) and not tgt_ea.has(ek):
				if own_ea.has(ek):
					own_ea.erase(ek)
					ea_changed = true
			elif not own_ea.has(ek) or not is_equal_approx(float(own_ea[ek]), want_v):
				own_ea[ek] = want_v
				ea_changed = true
		if ea_changed:
			own_yep["elementAmplify"] = own_ea
			item["yep"] = own_yep
			changed = true

	return changed


## ---- XDB.rec 表内／表外记录分派（仅西游档，绝不动共享原表） ----

static func touches(table_name: String, id: int) -> bool:
	match table_name:
		"Classes":
			return id == CLASS_ID
		"Skills":
			return id == SK_WATER_BLADE
		"Weapons":
			return id == WPN_ETERNAL
		"Armors":
			return id == ARM_FABAO
		"Items":
			return id == ITEM_STONE_SMALL or id == ITEM_STONE_LARGE
		"CommonEvents":
			return id == CE_RECRUIT or (CE5_CLEANUP and id == CE_SAVE_NAMES)
	return false


static func has_out(table_name: String, id: int) -> bool:
	if table_name == "States":
		return OUT_STATES.has(id)
	if table_name == "Skills":
		return OUT_SKILLS.has(id)
	return false


static func out_rec(table_name: String, id: int, _t: Array) -> Dictionary:
	if not REWORK:
		return {}
	if table_name == "States":
		if _out_st_cache.has(id):
			return _out_st_cache[id]
		var st := _build_out_state(id)
		_out_st_cache[id] = st
		return st
	if table_name == "Skills":
		var tag := "%d:%s" % [id, "s1" if XMagicWeapon.SCALE_99_TO_888 else "s0"]
		if _out_sk_cache.has(tag):
			return _out_sk_cache[tag]
		var sk := _build_out_skill(id)
		_out_sk_cache[tag] = sk
		return sk
	return {}


static func rec(table_name: String, id: int, base: Dictionary) -> Dictionary:
	if not REWORK or base.is_empty():
		return base
	var tag := "%s:%d:%s:%d" % [table_name, id, "s1" if XMagicWeapon.SCALE_99_TO_888 else "s0", 1 if CE5_CLEANUP else 0]
	var cached = _rec_cache.get(tag)
	if cached is Array and cached.size() == 2 and is_same(cached[0], base):
		return cached[1]
	var r: Dictionary = base.duplicate(true)
	match table_name:
		"Classes":
			if id == CLASS_ID:
				r.learnings = LEARNINGS.map(func(l): return {"level": l[0], "skillId": l[1], "note": ""})
		"Skills":
			if id == SK_WATER_BLADE:
				_patch_water_blade_9952(r)
		"Weapons":
			if id == WPN_ETERNAL:
				_patch_weapon_93(r)
		"Armors":
			if id == ARM_FABAO:
				_patch_fabao_127(r)
		"Items":
			if id == ITEM_STONE_SMALL:
				_patch_stone(r, ITEM_STONE_SMALL)
			elif id == ITEM_STONE_LARGE:
				_patch_stone(r, ITEM_STONE_LARGE)
		"CommonEvents":
			if id == CE_RECRUIT:
				_patch_ce_2526(r)
			elif id == CE_SAVE_NAMES and CE5_CLEANUP:
				_patch_ce_5(r)
	_rec_cache[tag] = [base, r]
	return r


## ---- 记录构造与逐项补丁 ----

static func _aps(text: String) -> String:
	return "<pos=APs text=%s%s>" % [text, _APS_TAIL]


## 说明卡伤害公式行（T767，系数随 XMagicWeapon.SCALE_99_TO_888 动态生成，与 formula() 实算一致）
static func _damage_line(id: int) -> String:
	var base := int(SK_BASE[id])
	var coef := skill_coef(id)
	var expr := "每段(%d+己·魔攻*%d)*(1+技能等级)" % [base, coef]
	if STACK_BONUS_PCT.has(id):
		expr += "*(1+捕食层数*%d%%)" % int(STACK_BONUS_PCT[id])
	return "\\c[1]伤害:" + expr


static func _make_seq(hits: int, anim_id: int, tgt: String) -> Dictionary:
	var target: Array = [["motion chant", ["user"]], ["Animation %d" % anim_id, [tgt]]]
	var lines := PackedStringArray(["<Target Action>", "motion chant: user", "Animation %d: %s" % [anim_id, tgt]])
	for i in hits:
		target.append(["wait", ["4"]])
		target.append(["action effect", [tgt]])
		lines.append("wait: 4")
		lines.append("action effect: %s" % tgt)
	lines.append("</Target Action>")
	return {
		"seq": {
			"setup": [["CLEAR BATTLE LOG"], ["DISPLAY ACTION"], ["IMMORTAL", ["TARGETS", "TRUE"]], ["PERFORM START"], ["WAIT FOR MOVEMENT"], ["CAST ANIMATION"], ["WAIT FOR ANIMATION"]],
			"whole": [],
			"target": target,
			"follow": [],
			"finish": [["IMMORTAL", ["TARGETS", "FALSE"]], ["WAIT FOR NEW LINE"], ["CLEAR BATTLE LOG"], ["PERFORM FINISH"], ["WAIT FOR MOVEMENT"], ["WAIT FOR EFFECT"], ["ACTION COMMON EVENT"]],
		},
		"lines": lines,
		"effects": hits,
	}


static func _make_damage(id: int, elem_id: int) -> Dictionary:
	var base := int(SK_BASE[id])
	var coef := skill_coef(id)
	var f_js := "(%d+a.mat*%d)*(1+user.skillMasteryLevel(item.id))" % [base, coef]
	var f_gd := "(%d+a.mat*%d)*(1+a.skillMasteryLevel(%d))" % [base, coef, id]
	return {
		"critical": true,
		"elementId": elem_id,
		"type": 1,
		"variance": 0,
		"custom": false,
		"formula": f_js,
		"formulaGd": f_gd,
		"formulaProgram": {"version": 1, "status": "module", "module": "rimuru"},
	}


static func _patch_water_blade_9952(s: Dictionary) -> void:
	s.name = "水刃"
	s.description = "魔法\n凝聚高压水刃连续斩击"
	s.iconIndex = 1109
	s.animationId = 82
	s.stypeId = 2
	s.occasion = 1
	s.scope = 1
	s.hitType = 0
	s.mpCost = 0
	s.tpCost = 0
	s.tpGain = 0  # 整招结算一次回 15 TP（finish_action）
	s.repeats = 1
	s.successRate = 100
	s.effects = []  # 脱钩空事件 CE 1715
	s.damage = _make_damage(SK_WATER_BLADE, 14)
	var sq := _make_seq(2, 82, "target")
	s.yepSeq = sq.seq
	s.yepEffects = sq.effects
	var lines := PackedStringArray([
		"<quality:5>", "<ici:5>",
		_aps("目标：敌方单体"),
		_aps("消耗：无"),
		_aps(_damage_line(SK_WATER_BLADE)),
		_aps("\\c[1]效果：凝聚高压水刃连斩2段水属性魔法伤害，命中回复15点TP；习得「捕食者」后叠加1层「捕食」"),
	])
	lines.append_array(sq.lines)
	s.note = "\n".join(lines)
	s.meta = XZhenqi.extract_meta(s.note)


static func _base_skill(id: int) -> Dictionary:
	return {
		"id": id, "animationId": 0, "damage": {"critical": false, "elementId": 0, "formula": "0", "type": 0, "variance": 0, "custom": false},
		"description": "", "effects": [], "hitType": 0, "iconIndex": 0, "message1": "", "message2": "",
		"mpCost": 0, "name": "", "note": "", "occasion": 3, "repeats": 1, "requiredWtypeId1": 0, "requiredWtypeId2": 0,
		"scope": 0, "speed": 0, "stypeId": 4, "successRate": 100, "tpCost": 0, "tpGain": 0, "messageType": 1, "meta": {},
		"yepEffects": 1,
	}


static func _build_out_skill(id: int) -> Dictionary:
	var s := _base_skill(id)
	var lines := PackedStringArray()
	match id:
		SK_BLACK_LIGHTNING:
			s.name = "黑雷"
			s.description = "魔法\n召下黑色雷霆，劈向敌方全体"
			s.iconIndex = 503
			s.animationId = 236
			s.stypeId = 2
			s.occasion = 1
			s.scope = 2
			s.mpCost = 100
			s.tpCost = 10
			s.damage = _make_damage(id, 5)
			var sq := _make_seq(2, 236, "target")
			s.yepSeq = sq.seq
			s.yepEffects = sq.effects
			lines = PackedStringArray([
				"<quality:6>", "<ici:6>", "<Cooldown: 1>",
				_aps("目标：敌方全体"),
				_aps("冷却：1回合"),
				_aps(_damage_line(id)),
				_aps("\\c[1]效果：召下黑色雷霆，造成2段雷电属性魔法伤害，命中回复10点TP；习得「捕食者」后叠加1层「捕食」"),
			])
			lines.append_array(sq.lines)
		SK_HELL_FLARE:
			s.name = "黑炎狱"
			s.description = "魔法\n黑色火焰困住目标，并烧蚀它的魔防"
			s.iconIndex = 1095
			s.animationId = 67
			s.stypeId = 2
			s.occasion = 1
			s.scope = 1
			s.mpCost = 250
			s.tpCost = 20
			s.damage = _make_damage(id, 2)
			var sq := _make_seq(3, 67, "target")
			s.yepSeq = sq.seq
			s.yepEffects = sq.effects
			lines = PackedStringArray([
				"<quality:7>", "<ici:7>", "<Cooldown: 1>",
				_aps("目标：敌方单体"),
				_aps("冷却：1回合"),
				_aps(_damage_line(id)),
				_aps("\\c[1]效果：附加「黑炎灼蚀」，使目标魔防降低20%，持续2回合"),
				_aps("\\c[1]效果：以黑色火焰困住目标，造成3段火焰属性魔法伤害，命中回复10点TP；习得「捕食者」后叠加1层「捕食」"),
			])
			lines.append_array(sq.lines)
		SK_MEGIDDO:
			s.name = "神之怒"
			s.description = "魔法\n把日光折成光束，一齐轰向敌方全体"
			s.iconIndex = 488
			s.animationId = 100
			s.stypeId = 2
			s.occasion = 1
			s.scope = 2
			s.mpCost = 500
			s.tpCost = 35
			s.damage = _make_damage(id, 8)
			var sq := _make_seq(5, 100, "target")
			s.yepSeq = sq.seq
			s.yepEffects = sq.effects
			lines = PackedStringArray([
				"<quality:8>", "<ici:8>", "<Cooldown: 2>",
				_aps("目标：敌方全体"),
				_aps("冷却：2回合"),
				_aps(_damage_line(id)),
				_aps("\\c[1]效果：施放前持有的「捕食」每层使本次伤害+%d%%；施放后清空「捕食」；已习得「誓约之王·乌列尔」且原有「捕食」时，保留1层" % STACK_BONUS_PCT[SK_MEGIDDO]),
				_aps("\\c[1]效果：把日光折成光束，造成5段神圣属性魔法伤害，无视目标%d%%魔防" % MEGIDDO_MDF_PIERCE_PCT),
			])
			lines.append_array(sq.lines)
		SK_BEELZEBUB:
			s.name = "暴食之王·别西卜"
			s.description = "魔法\n究极技能，张开黑色漩涡，把目标吞进去"
			s.iconIndex = 536
			s.animationId = 473
			s.stypeId = 2
			s.occasion = 1
			s.scope = 1
			s.mpCost = 800
			s.tpCost = 50
			s.damage = _make_damage(id, 9)
			var sq := _make_seq(6, 473, "target")
			s.yepSeq = sq.seq
			s.yepEffects = sq.effects
			lines = PackedStringArray([
				"<quality:9>", "<ici:9>", "<Warmup: 2>", "<Cooldown: 10>",
				_aps("目标：敌方单体"),
				_aps("准备时间：1回合"),
				_aps("冷却：10回合"),
				_aps(_damage_line(id)),
				_aps("\\c[1]效果：施放前持有的「捕食」每层使本次伤害+%d%%；施放后清空「捕食」；已习得「誓约之王·乌列尔」且原有「捕食」时，保留1层" % STACK_BONUS_PCT[SK_BEELZEBUB]),
				_aps("\\c[1]效果：张开黑色漩涡吞噬目标，造成6段黑暗属性魔法伤害，无视目标%d%%魔防，施放后回复自身15%%最大生命" % BEELZEBUB_MDF_PIERCE_PCT),
			])
			lines.append_array(sq.lines)
		SK_BLACK_FLAME:
			s.name = "吞噬吧，黑炎！"
			s.description = "魔法\n装备专武后代替普通攻击，黑炎扑向敌人"
			s.iconIndex = 1088
			s.animationId = 67
			s.stypeId = 2
			s.occasion = 1
			s.scope = 1
			s.mpCost = 0
			s.tpCost = 0
			s.damage = _make_damage(id, 2)
			s["yep"] = {"multipleElements": [9]}
			var sq := _make_seq(4, 67, "target")
			s.yepSeq = sq.seq
			s.yepEffects = sq.effects
			lines = PackedStringArray([
				"<quality:9>", "<ici:9>",
				_aps("目标：敌方单体"),
				_aps("消耗：无"),
				_aps(_damage_line(id)),
				_aps("\\c[1]效果：黑炎化作奔流扑向目标，造成4段火焰与黑暗双属性魔法伤害，命中回复20点TP；习得「捕食者」后叠加1层「捕食」"),
			])
			lines.append_array(sq.lines)
		SK_GREAT_SAGE:
			s.name = "大贤者"
			s.description = "被动\n冷静解析战局的独有技能"
			s.iconIndex = 403
			lines = PackedStringArray([
				"<quality:6>", "<ici:6>",
				"<passivePBST4:%d%%>" % GREAT_SAGE_MAT_PCT,
				"<passiveXPBST2:%d>" % GREAT_SAGE_CRIT_PCT,
				_aps("\\c[1]效果：每回合开始回复15点TP与10%最大魔法；魔攻+15%，暴击率+30%"),
				_aps("说明：20级习得「捕食者」后，常规技能可积累「捕食」（上限3层）用于强化大招"),
			])
		SK_PREDATOR:
			s.name = "捕食者"
			s.description = "被动\n吞噬敌方魔素化为己用"
			s.iconIndex = 538
			lines = PackedStringArray([
				"<quality:7>", "<ici:7>",
				"<passiveELUP02:%d%%>" % PREDATOR_ELEM_PCT,
				"<passiveELUP05:%d%%>" % PREDATOR_ELEM_PCT,
				"<passiveELUP08:%d%%>" % PREDATOR_ELEM_PCT,
				"<passiveELUP09:%d%%>" % PREDATOR_ELEM_PCT,
				"<passiveELUP14:%d%%>" % PREDATOR_ELEM_PCT,
				"<passiveHarmRi:%d>" % PREDATOR_HARM_PCT,
				_aps("\\c[1]效果：水刃、黑雷、黑炎狱与「吞噬吧，黑炎！」命中叠加1层「捕食」（上限3层，每层魔攻+10%）"),
				_aps("\\c[1]效果：水、火焰、雷电、神圣、黑暗伤害+30%，最终伤害+30%"),
			])
		SK_DEMON_SEED:
			s.name = "魔王种觉醒"
			s.description = "被动\n跨入魔王种境界，魔素总量暴涨"
			s.iconIndex = 526
			lines = PackedStringArray([
				"<quality:8>", "<ici:8>",
				"<passivePBST0:%d%%>" % DEMON_MHP_PCT,
				"<passivePBST1:%d%%>" % DEMON_MMP_PCT,
				"<passivePBST2:%d%%>" % DEMON_STAT_PCT,
				"<passivePBST3:%d%%>" % DEMON_STAT_PCT,
				"<passivePBST4:%d%%>" % DEMON_STAT_PCT,
				"<passivePBST5:%d%%>" % DEMON_STAT_PCT,
				"<passivePBST6:%d%%>" % DEMON_STAT_PCT,
				"<passivePBST7:%d%%>" % DEMON_STAT_PCT,
				"<passiveELUP02:%d%%>" % DEMON_ELEM_PCT,
				"<passiveELUP05:%d%%>" % DEMON_ELEM_PCT,
				"<passiveELUP08:%d%%>" % DEMON_ELEM_PCT,
				"<passiveELUP09:%d%%>" % DEMON_ELEM_PCT,
				"<passiveELUP14:%d%%>" % DEMON_ELEM_PCT,
				"<passiveHarmRi:%d>" % DEMON_HARM_PCT,
				"<passiveCrHarmRi:%d>" % DEMON_HARM_PCT,
				_aps("\\c[1]效果：最大生命+150%，最大魔法+100%，物攻、物防、魔攻、魔防、敏捷、幸运+40%"),
				_aps("\\c[1]效果：水、火焰、雷电、神圣、黑暗伤害+35%，最终伤害与暴击伤害+25%"),
			])
		SK_RAPHAEL:
			s.name = "智慧之王·拉斐尔"
			s.description = "被动\n究极技能，全自动高速演算，输出与生存一并强化"
			s.iconIndex = 1049
			lines = PackedStringArray([
				"<quality:9>", "<ici:9>",
				"<passiveXPBST2:%d>" % RAPHAEL_CRIT_PCT,
				"<passiveELUP02:%d%%>" % RAPHAEL_ELEM_PCT,
				"<passiveELUP05:%d%%>" % RAPHAEL_ELEM_PCT,
				"<passiveELUP08:%d%%>" % RAPHAEL_ELEM_PCT,
				"<passiveELUP09:%d%%>" % RAPHAEL_ELEM_PCT,
				"<passiveELUP14:%d%%>" % RAPHAEL_ELEM_PCT,
				"<passiveHarmRi:%d>" % RAPHAEL_HARM_PCT,
				"<passiveCrHarmRi:%d>" % RAPHAEL_HARM_PCT,
				"<passiveAPLUS:%d%%>" % RAPHAEL_APLUS_PCT,
				"<passiveSPBST6:-%d>" % RAPHAEL_MIT_PCT,
				"<passiveSPBST7:-%d>" % RAPHAEL_MIT_PCT,
				_aps("\\c[1]效果：暴击率+70%，水、火焰、雷电、神圣、黑暗伤害+105%，最终伤害与暴击伤害+95%"),
				_aps("\\c[1]效果：再次行动几率+50%；受到的物理与魔法伤害降低15%"),
			])
		SK_URIEL:
			s.name = "誓约之王·乌列尔"
			s.description = "被动\n究极技能，空间支配与魔素誓约守护"
			s.iconIndex = 587
			lines = PackedStringArray([
				"<quality:9>", "<ici:9>",
				"<passivePBST0:%d%%>" % URIEL_MHP_PCT,
				"<passivePBST1:%d%%>" % URIEL_MHP_PCT,
				"<DepassiveHarmRe02:%d%%>" % URIEL_PIERCE_PCT,
				"<DepassiveHarmRe05:%d%%>" % URIEL_PIERCE_PCT,
				"<DepassiveHarmRe08:%d%%>" % URIEL_PIERCE_PCT,
				"<DepassiveHarmRe09:%d%%>" % URIEL_PIERCE_PCT,
				"<DepassiveHarmRe14:%d%%>" % URIEL_PIERCE_PCT,
				"<passiveHarmRi:%d>" % URIEL_HARM_PCT,
				"<passiveCrHarmRi:%d>" % URIEL_HARM_PCT,
				_aps("\\c[1]效果：最大生命与最大魔法+50%，物防与魔防+50%，最终伤害与暴击伤害+60%"),
				_aps("\\c[1]效果：无视目标%d%%水、火焰、雷电、神圣、黑暗抗性；若施放「神之怒」或「暴食之王·别西卜」前已有至少1层「捕食」，施放后保留1层" % URIEL_PIERCE_PCT),
			])
	s.note = "\n".join(lines)
	s.meta = XZhenqi.extract_meta(s.note)
	return s


static func _build_out_state(id: int) -> Dictionary:
	var st := {
		"id": id, "autoRemovalTiming": 0, "chanceByDamage": 100, "traits": [],
		"iconIndex": 538, "maxTurns": 1, "minTurns": 1, "motion": 0, "name": "",
		"note": "", "overlay": 0, "priority": 60, "removeAtBattleEnd": true,
		"removeByDamage": false, "removeByRestriction": false, "removeByWalking": false,
		"restriction": 0, "stepsToRemove": 100, "message1": "", "message2": "", "message3": "", "message4": "",
		"messageType": 1, "meta": {}, "effects": [],
	}
	match id:
		ST_PRED1:
			st.name = "捕食·一"
			st.traits = [{"code": 21, "dataId": 4, "value": 1.10}]
			st.note = "<BuffType:增益>\n<StateNote>\n捕食 1 层：魔攻能力值+10%\n</StateNote>\n<Permanent>"
		ST_PRED2:
			st.name = "捕食·二"
			st.traits = [{"code": 21, "dataId": 4, "value": 1.20}]
			st.note = "<BuffType:增益>\n<StateNote>\n捕食 2 层：魔攻能力值+20%\n</StateNote>\n<Permanent>"
		ST_PRED3:
			st.name = "捕食·三"
			st.traits = [{"code": 21, "dataId": 4, "value": 1.30}]
			st.note = "<BuffType:增益>\n<StateNote>\n捕食 3 层：魔攻能力值+30%\n</StateNote>\n<Permanent>"
		ST_SCORCH:
			st.name = "黑炎灼蚀"
			st.iconIndex = 1072
			st.autoRemovalTiming = 2
			st.minTurns = 2
			st.maxTurns = 2
			st.traits = [{"code": 21, "dataId": 5, "value": 0.80}]
			st.note = "<BuffType:减益>\n<StateNote>\n黑炎灼蚀：魔防-20%（持续2回合）\n</StateNote>"
		ST_ETERNAL_APEX:
			st.name = "永恒吞噬·极"
			st.iconIndex = 512
			st.note = "<BuffType:增益>\n<StateNote>\n利姆露专属主动技能伤害%s\n</StateNote>\n<Permanent>" % _confirm_text()
			st.effects = [{
				"phase": "confirm",
				"op": "mul",
				"cond": "nonzero",
				"hpOnly": false,
				"k": float(WPN_CONFIRM_MULT),
				"round": "ceil",
				"onlySkills": EXCLUSIVE_SKILLS.duplicate(),
			}]
	st.meta = XZhenqi.extract_meta(st.note)
	return st


static func _patch_weapon_93(w: Dictionary) -> void:
	w.params = WPN_PARAMS_NEW.duplicate()
	w["_rimuruParamsVer"] = 1
	w.traits = [
		{"code": 22, "dataId": 2, "value": float(WPN_CRIT_PCT) / 100.0},
		{"code": 22, "dataId": 0, "value": float(WPN_HIT_PCT) / 100.0},
		{"code": 21, "dataId": 4, "value": float(WPN_MAT_RATE_PCT) / 100.0},
		{"code": 61, "dataId": 0, "value": 1.0},
	]
	w["yep"] = {"elementAmplify": {
		"2": float(WPN_ELEM_AMP) / 100.0,
		"5": float(WPN_ELEM_AMP) / 100.0,
		"8": float(WPN_ELEM_AMP) / 100.0,
		"9": float(WPN_ELEM_AMP) / 100.0,
		"14": float(WPN_ELEM_AMP) / 100.0,
	}}
	w["customParams"] = {
		"params": [
			{"k": 0.0, "level": 0.0, "vars": {}},
			{"k": 0.0, "level": 0.0, "vars": {}},
			{"k": 0.0, "level": float(WPN_ATK_GROW), "vars": {}},
			{"k": 0.0, "level": 0.0, "vars": {}},
			{"k": 0.0, "level": float(WPN_MAT_GROW), "vars": {}},
			{"k": 0.0, "level": 0.0, "vars": {}},
			{"k": 0.0, "level": 0.0, "vars": {}},
			{"k": 0.0, "level": 0.0, "vars": {}},
		],
		"ignored": [],
	}
	var lines := PackedStringArray([
		"  <Disassemble Pool: 3>",
		"   item 236",
		"  </Disassemble Pool: 3>",
		"  <Disassemble Pool: 4>",
		"   item 640",
		"  </Disassemble Pool: 4>",
		"<Replace Attack: %d>" % SK_BLACK_FLAME,
		"<Weapon Unleash 100%%: %d>" % SK_BLACK_FLAME,
		"<StartPushState%d: 100%%>" % ST_ETERNAL_APEX,
		"<req_level:%d>" % WPN_REQ_LEVEL,
		"<req_actors:%d>" % ACTOR,
		"<ici:11>",
		"<quality:9>",
		"<dh:531>",
		"<Random Variance: 150>",
		_aps("\\c[2]专属：利姆露 ｜ 等级需求：%d" % WPN_REQ_LEVEL),
		_aps("\\c[1]特效：吞噬星空（普通攻击变为「吞噬吧，黑炎！」，该招伤害+%d%%，其余专属主动伤害+%d%%）" % [WPN_BLACK_FLAME_PASS, WPN_SKILLPASS]),
		_aps("\\c[1]特效：永恒吞噬·极（专属主动技能的伤害在所有加成之后再%s）" % _confirm_text()),
		_aps("\\c[1]特效：最终伤害+%d%%，暴击伤害+%d%%，再次行动几率+100%%，魔攻能力值+%d%%" % [WPN_HARM, WPN_CRIT_HARM, WPN_MAT_RATE_PCT - 100]),
		_aps("\\c[1]特效：水、火焰、雷电、神圣、黑暗伤害+%d%%，暴击率+%d%%，命中率+%d%%" % [WPN_ELEM_AMP, WPN_CRIT_PCT, WPN_HIT_PCT]),
		_aps("\\c[1]特效：成长（魔攻每级+%d，物攻每级+%d）" % [WPN_MAT_GROW, WPN_ATK_GROW]),
		"<Element Amplify 2: +%d%%>" % WPN_ELEM_AMP,
		"<Element Amplify 5: +%d%%>" % WPN_ELEM_AMP,
		"<Element Amplify 8: +%d%%>" % WPN_ELEM_AMP,
		"<Element Amplify 9: +%d%%>" % WPN_ELEM_AMP,
		"<Element Amplify 14: +%d%%>" % WPN_ELEM_AMP,
		"<passiveHarmRi:%d>" % WPN_HARM,
		"<passiveCrHarmRi:%d>" % WPN_CRIT_HARM,
		"<SkillPass%d:%d%%>" % [SK_WATER_BLADE, WPN_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_BLACK_LIGHTNING, WPN_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_HELL_FLARE, WPN_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_MEGIDDO, WPN_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_BEELZEBUB, WPN_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_BLACK_FLAME, WPN_BLACK_FLAME_PASS],
		"<Custom Parameters>",
		"atk += user.level * %d; mat += user.level * %d;" % [WPN_ATK_GROW, WPN_MAT_GROW],
		"</Custom Parameters>",
	])
	w.note = "\n".join(lines)
	w.meta = XZhenqi.extract_meta(w.note)


static func _patch_fabao_127(a: Dictionary) -> void:
	var base_r := float(FABAO_BASE_RATE_PCT) / 100.0
	var mat_r := float(FABAO_MAT_RATE_PCT) / 100.0
	a.traits = [
		{"code": 21, "dataId": 0, "value": base_r},
		{"code": 21, "dataId": 1, "value": base_r},
		{"code": 21, "dataId": 2, "value": base_r},
		{"code": 21, "dataId": 3, "value": base_r},
		{"code": 21, "dataId": 4, "value": mat_r},
		{"code": 21, "dataId": 5, "value": base_r},
		{"code": 21, "dataId": 6, "value": base_r},
		{"code": 21, "dataId": 7, "value": base_r},
		{"code": 22, "dataId": 2, "value": float(FABAO_CRIT_PCT) / 100.0},
	]
	a["yep"] = {"elementAmplify": {
		"2": float(FABAO_ELEM_AMP) / 100.0,
		"5": float(FABAO_ELEM_AMP) / 100.0,
		"8": float(FABAO_ELEM_AMP) / 100.0,
		"9": float(FABAO_ELEM_AMP) / 100.0,
		"14": float(FABAO_ELEM_AMP) / 100.0,
	}}
	var grow_hi := FABAO_GROW_ALL + FABAO_GROW_EXTRA
	var lines := PackedStringArray([
		"<req_level:1>",
		"<Random Variance: 20>",
		"<quality:8>",
		"<ici:9>",
		"<req_actors: %d>" % ACTOR,
		"<StartPushState%d: 100%%>" % ST_PRED1,
		_aps("\\c[2]专属：利姆露 ｜ 等级需求：1"),
		_aps("\\c[1]特效：其余属性能力值+%d%%，魔攻能力值+%d%%，暴击率+%d%%" % [FABAO_BASE_RATE_PCT - 100, FABAO_MAT_RATE_PCT - 100, FABAO_CRIT_PCT]),
		_aps("\\c[1]特效：法宝每级增加%d点全属性，魔攻与最大魔法额外+%d" % [FABAO_GROW_ALL, FABAO_GROW_EXTRA]),
		_aps("\\c[1]特效：水、火焰、雷电、神圣、黑暗伤害+%d%%，终伤与暴击伤害+%d%%" % [FABAO_ELEM_AMP, FABAO_HARM]),
		_aps("\\c[1]特效：利姆露全部专属主动技能伤害+%d%%；战斗开始时自带1层「捕食」" % FABAO_SKILLPASS),
		"<Magic Weapon>",
		"<Init Exp: 0>",
		"<Init Level: 1>",
		"<mhp Param +%d per Level>" % FABAO_GROW_ALL,
		"<mmp Param +%d per Level>" % grow_hi,
		"<atk Param +%d per Level>" % FABAO_GROW_ALL,
		"<mat Param +%d per Level>" % grow_hi,
		"<def Param +%d per Level>" % FABAO_GROW_ALL,
		"<mdf Param +%d per Level>" % FABAO_GROW_ALL,
		"<agi Param +%d per Level>" % FABAO_GROW_ALL,
		"<luk Param +%d per Level>" % FABAO_GROW_ALL,
		"<Element Amplify 2: +%d%%>" % FABAO_ELEM_AMP,
		"<Element Amplify 5: +%d%%>" % FABAO_ELEM_AMP,
		"<Element Amplify 8: +%d%%>" % FABAO_ELEM_AMP,
		"<Element Amplify 9: +%d%%>" % FABAO_ELEM_AMP,
		"<Element Amplify 14: +%d%%>" % FABAO_ELEM_AMP,
		"<passiveHarmRi:%d>" % FABAO_HARM,
		"<passiveCrHarmRi:%d>" % FABAO_HARM,
		"<SkillPass%d:%d%%>" % [SK_WATER_BLADE, FABAO_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_BLACK_LIGHTNING, FABAO_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_HELL_FLARE, FABAO_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_MEGIDDO, FABAO_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_BEELZEBUB, FABAO_SKILLPASS],
		"<SkillPass%d:%d%%>" % [SK_BLACK_FLAME, FABAO_SKILLPASS],
	])
	a.note = "\n".join(lines)
	a.meta = XZhenqi.extract_meta(a.note)


static func _patch_stone(item: Dictionary, id: int) -> void:
	item.effects = []  # 脱钩空事件 CE 1218 与云霄 CE 1219（不动 CE 1219 原件）
	item.price = 0
	var is_small := id == ITEM_STONE_SMALL
	var pts := STONE_SMALL_PTS if is_small else STONE_LARGE_PTS
	var price := STONE_SMALL_PRICE if is_small else STONE_LARGE_PRICE
	var q := 5 if is_small else 9
	var ici := 5 if is_small else 11
	var other_name := "利姆露强化石·大" if is_small else "利姆露强化石"
	var lines := PackedStringArray([
		"<quality:%d>" % q,
		"<ici:%d>" % ici,
		"<item %d Buy Price: %d>" % [ITEM_WILL_SHARD, price],
		_aps("\\c[1]效果：仅限利姆露使用，使其专属主动技能伤害永久+%d%%（与%s合计上限+%d%%）" % [pts, other_name, STONE_MAX]),
	])
	item.note = "\n".join(lines)
	item.meta = XZhenqi.extract_meta(item.note)


static func _patch_ce_2526(ce: Dictionary) -> void:
	ce.list = [
		{"code": 355, "indent": 0, "parameters": ["XRimuru.recruit_via_ce2526();"]},
		{"code": 0, "indent": 0, "parameters": []},
	]


static func _patch_ce_5(ce: Dictionary) -> void:
	var reps := {
		"利姆鲁的图书馆": "海岸洞窟",
		"利姆鲁的武器库": "哥布林英雄谷",
		"利姆鲁城堡": "哀嚎迷窟",
	}
	for c in ce.get("list", []):
		if c is Dictionary and int(c.get("code", 0)) == 401 and (c.get("parameters", []) as Array).size() > 0:
			var t := str(c.parameters[0])
			for k in reps:
				if t.contains(k):
					t = t.replace(k, reps[k])
			c.parameters[0] = t
