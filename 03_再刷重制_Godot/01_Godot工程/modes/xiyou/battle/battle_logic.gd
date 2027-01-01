class_name XBattleLogic
extends RefCounted
## 战斗规则（不含画面）：MV 回合制——全员选好行动后按速度排序依次执行。
## 伤害交给 XDamage（与正式版对照过），这里负责命中/闪避/会心、技能消耗、效果、状态回合、敌人 AI、奖励。
## 每次行动返回一组记录（log），画面层按记录播放；无界面测试也直接用这些记录。
## 另含：技能冷却/预热（YEP_X_SkillCooldowns）、战斗中用物品、反击/魔法反射（MV invokeAction）、神话敌人（XEnemy）。
## 行动顺序按 Olivia_BattleSysOTB（见「回合」一节）。

const DEATH_STATE := 1
const GUARD_SKILL := 2
const ATTACK_SKILL := 1

var troop_id := 0
var actors: Array = []          # XActor（出战）
var nanoha_frame := {}          # 奈叶共享击杀：本次行动打中的敌人（XNanoha.begin／applied／finish）
var enemies: Array = []         # XEnemy
var turn := 0
var toji_previous_shape := -1  # 本场最近一次成功切换前的咒具形态
var can_escape := true
var escaped := false
## MOG_TrPopUpBattle：掉落已在敌人倒下时实时获得，胜利时不再发放物品（$gameTemp._trBatDropLock）
var drop_lock := false
## 每个敌人的掉落（Game_Enemy._treasure.item）：倒下时或结算时第一次取用时抽定，之后不变
var _treasure := {}
var _drop_granted := {}
var _rewards_granted := false
## 开战时出战栏里的饿狼（G._battleGarou）、是否 Boss 战（G._bossBattle）与胜利结算要提示的文字（神之触媒；ui11 起结算画面关后用消息窗显示，见 XBattleScene.victory_messages）
var _garou = null
var _garou_boss := false
var victory_texts: Array = []
## T823：本场胜利 grant 阶段实际入包的全部装备实例与附加掉落记录（纯显示缓冲，不碰逻辑随机流与存档）
var rare_fx_drops: Array = []
## T958：本场实际入包且带弱者专属的武器记录（纯显示用，供胜利结算页标明专属词条）
var _weak_drops: Array = []
## Rule parameter captured at battle start; icon visibility is presentation only.
var advance_loot_on_collapse := false
var auto := false
var state: XState
var random: XBattleRandom
## Debug replay boundaries, captured before enemy setup consumes any random value.
var replay_runtime_start := {}
var replay_battle_start := {}
## 先制／偷袭（XPreempt）：只有随机遇敌掷（roll_encounter）；第一个回合结束清掉
var preemptive := false
var surprise := false
var encounter := false   # 本场是随机遇敌（回放要照着再掷一次）
var _ids := {}
var _action_resources: XResourceContext
var _battle_resources: XResourceContext
var battle_start_effects := {}
var lifecycle_effects: Array = []
var _formula_outcome := {}
var _damage_record := {}
## 魔法反射回行动者自己的这次 apply（导入角色平衡照样缩放）
var _reflecting := false
## T225 逐段结算：战斗画面开的这次行动（XBattleStream，不开时为空）；根序列每条 ACTION EFFECT 前停下等画面
var _stream = null
## T456：VP 量数用回合末按来源拆账（默认 false，正常战斗与西游档零开销、零改动）
var end_turn_audit := false
var end_turn_sources := {}
var end_turn_states := {}
## T538：怪物重标逐状态、逐只敌人四栏记账（XTianqiHpAudit）；只在 end_turn_audit 为真时创建，默认 null，正常战斗与西游档不碰（P1-1：不写静态类注解，走 XTianqiHpAudit.*_of 门面）
var hp_audit = null

func _rule() -> XRandomStream:
	if random == null and state != null and troop_id == 0:
		return state.world_random()
	if random == null:
		random = state.reserve_battle_random() if state != null else XBattleRandom.create(XRandomStream.hex64(XState._fresh_seed()))
	return random.rule_now()  # 天启篇钉住的本场：布阵阶段取 setup 流、结算段取奖励子流（XBattleRandom.phase）；其余就是 rule

func _float(reason: String) -> float:
	return _rule().next_float(reason, str(turn))

func _int(lo: int, hi: int, reason: String) -> int:
	return _rule().next_int_inclusive(lo, hi, reason, str(turn))

func _mod(n: int, reason: String) -> int:
	return _rule().next_index_mod(n, reason, str(turn))

func stable_id(b: XBattler) -> String:
	if _ids.has(b):
		return _ids[b]
	return ("actor:" + str(actors.find(b)) if b is XActor else "enemy:" + str(enemies.find(b)))
## 测试用：>= 0 时固定神话判定（0 必为神话，100 必不是）
var elite_roll := -1.0
## 测试用：敌人等级浮动的随机数（<0 为随机）
var level_roll := -1.0


## O-026：轮回困难（1460/1461）Establish 附加伤害时，原版本次普通伤害的弹字被 gainHp 改写成最后一次附加值
##（如普通伤害 380 弹成 70），true 时普通伤害照实显示；附加的 atk/mat 两次弹字不变。
const ESTABLISH_TRUE_POPUP := true

## krz 状态缓存时序（raven4，审查 43 P3-1／P3-2，参照 raven_reflect_probe 的 refseq.*／refnest.*）：受伤充 TP 在加状态前 refresh 时，
## 新状态的特性要到这名角色下一次 refresh 才进缓存（stale_state_ids，见 raven.gd on_tp_refresh）。true：只在原版真会 refresh 的点清——
## 出手者 useItem 付费后的 refresh、收尾 immortal: targets, false 的 removeImmortal（只刷目标，反射回自己的出手者不在内）、
## 受伤 setHp／setMp（值变了）、回合末；嵌套 apply 同一角色时，进内层前先按外层的标记把外层已加的状态定下来（内层命中扣血再刷掉）。
## false 回到 raven3：每次行动开头清全体，嵌套不处理。
static var STALE_TIMING := true
## O-192（交付单 cc_nezha-raven5 优化登记草稿「清陈旧刷新点」；raven5，审查 45 P3-1／P3-2，参照 raven_reflect_probe 的 refmid.*／refzero）：true 时不经行动的 refresh 也清陈旧——
## 战斗里直接加减状态（313）、加减 buff、回 HP／MP／TP（XResourceContext 的 setHp／setMp／setTp refresh），原版这些都调 refresh；
## 受伤 setHp 按请求的扣血量判（value != 0，原版先比请求值再 CodexRaces.limitHp），不看扣完后的值。false 回到 raven4（只在上面几处清）。
static var STALE_REFRESH_POINTS := true
var _stale_frames: Array = []  # 进行中的 apply（同一角色可嵌套）：{"t": 角色, "before": 进 apply 时的状态}


## 原版对这名角色 refresh 了一次（need_refresh 此时总为真：陈旧状态加上后 krz addState 已置位）：陈旧状态的特性进缓存
static func stale_refreshed(b) -> void:
	if STALE_TIMING and b is XActor and not b.stale_state_ids.is_empty():
		b.stale_state_ids.clear()
		XActor.read_touch()  # 陈旧状态的特性重新算进特性表


static func _mark_stale(t: XActor, before: Array) -> bool:
	var marked := false
	for sid in t.state_ids:
		if not before.has(sid) and not t.stale_state_ids.has(sid):
			t.stale_state_ids.append(sid)  # 伤害充 TP 已在加状态前 refresh：新状态的特性要到下一次 refresh 才进缓存
			marked = true
	return marked

## 敌群事件（Game_Troop._eventFlags）：页序号 → 已执行（span 0 战斗、1 回合各一次；1 在回合开始时清除）
var _event_flags := {}
## 强制行动清掉的首位行动者（OTB startTurn 先取出首位并 makeActions，事件里 forceAction 的 clearActions 把它清空）
var _cleared := {}
## 首位被清掉的那一格已经用掉的人（take_cleared；同 _cleared 一起清）
var _cleared_used := {}
## 敌群事件里尚未翻译、本次跳过的指令（"代码 内容 页"）
var troop_event_skipped: Array = []
## 技能／物品公共事件（XBattleCommonEvent）里尚未翻译、本次跳过的指令（"代码 内容 公共事件N"）
var common_event_skipped: Array = []
## 脚本里 BattleManager.forceAction 记下的强制行动 {user, skill}（只留最后一次，同 _actionForcedBattler）：公共事件跑完、下一次事件检查前结算
var pending_force: Dictionary = {}
## 天启篇西西卡拷贝之眼：15 个复制版（5891～5926）每场各最多被公共事件 1614 强放 2 次（T262 R1）；西游档不限。键＝技能号，值＝已放次数，随战斗对象一起重置
const TQ_COPY_IDS := [5891, 5894, 5896, 5898, 5900, 5904, 5906, 5908, 5910, 5912, 5913, 5918, 5919, 5924, 5926]
const TQ_COPY_MAX := 2
var tq_copy_uses: Dictionary = {}
## 战斗内事件的游标（XBattleEventRunner）：当前页没执行完时非空；本次检查的条件 {first, turn_end, moment, guard}
var _runner: XBattleEventRunner = null
var _check := {}
## 等待画面应答的消息 {token, frame, msg}；token 每场战斗递增，旧 token 无效
var _waiting := {}
var _event_token := 0
## 强制行动之后的停顿（FORCE_YIELD）另用一串负数 token（-1、-2…）：不推进 _event_token，消息记录里的 token 与没有停顿时逐字相同；
## 正负不重号，旧的消息 token 续不了停顿，反过来也一样（T576 返修，小o 合包核 P1-2）
var _yield_token := 0
## 无界面宿主（run_turn）的消息应答：msg -> 选项序号／数值／null；未设置时确认（选项取默认项）
var message_responder: Callable
## makeUniqueNames：敌人 → 字母（出现时才分配）、原名 → 已分配个数
var _letters := {}
var _names_count := {}
## 西游档挂机叠钢模式本场快照（T776，D341）：仅随机遇敌且当时叠钢挂机有效时置 true，整场不变
var heartsteel_hangup := false
## 叠钢模式本场绑定的挂机会话令牌（防战中停挂后重开把旧场重新绑到新会话）
var heartsteel_session_id := 0
## 战中检测到主动停挂或会话失效时置 true（不可逆，优先于胜利收口）
var heartsteel_stop_requested := false
## 叠钢模式请求一次性非胜利安全退场（无进展熔断／无可用佩戴者／战中主动停挂）与原因提示
var heartsteel_exit := false
var heartsteel_exit_reason := ""

func setup(troop: int, s: XState, random_context: XBattleRandom = null) -> void:
	XActor.batch_reset()
	XActor.hold_off()  # T576：上一场万一没走 end_battle，留下的保留在这里关掉
	XGuyu.setup(self)  # 谷雨 BattleManager.setup 包装（原 setup 之前）：reset、activeBattle
	XShieldLedger.setup(self)  # 护盾账本 startBattle 包装：清空、开始记账
	s.sync_difficulty_on_battle()
	XVegetaTune.battle_setup(s)  # 贝吉特优化调整：自我极意功层数每场清零
	XXiyouNerf.battle_setup(s)  # T624 西游档五河琴里火力值（变量 1510）每场清零（开关 XXiyouNerf.FIRE_RESET）
	random = random_context if random_context != null else XTianqiRandom.battle_random(s, troop)  # 天启篇档按战斗键钉住布阵与结算（R3）；西游档同 reserve_battle_random
	replay_runtime_start = s.runtime_random_snapshot()
	replay_battle_start = random.snapshot()
	XTianqiRandom.note_battle(s, random)  # 钉住的本场：这个敌群的计数推到战斗键之后（随存档）
	random.phase = "setup"  # 布阵阶段：钉住时 _rule 取 setup 流（setup 末尾还原）
	_ids.clear()
	turn = 0
	escaped = false
	preemptive = false
	surprise = false
	encounter = false
	drop_lock = false
	heartsteel_hangup = false
	heartsteel_session_id = 0
	heartsteel_stop_requested = false
	heartsteel_exit = false
	heartsteel_exit_reason = ""
	if has_meta("hs_progress"):
		remove_meta("hs_progress")
	_event_flags.clear()
	_cleared.clear()
	_cleared_used.clear()
	troop_event_skipped.clear()
	_clear_event_cursor()
	_letters.clear()
	_names_count.clear()
	_treasure.clear()
	_drop_granted.clear()
	_rewards_granted = false
	_pre_restore_actors = null
	_swap_logs = []
	advance_loot_on_collapse = XConfig.flag("MOG_TrPopUpBattle_Key")
	current_order.clear()
	next_order.clear()
	_acted.clear()
	_speed.clear()
	_orders_made = false
	state = s
	_battle_resources = null
	battle_start_effects.clear()
	lifecycle_effects.clear()
	troop_id = troop
	XWeakChallenge.battle_setup(s, troop)  # 弱者挑战 BattleManager.setup 包装：同步 10357，记最终战判定
	XImportedBalance.set_acting(null)
	XTianqiElements.hand = null  # T943
	XTianqiBrand.sweep(s)  # T086-a：这份存档上还有上一场没还原的发作换人留底，先还原出战栏再开打
	actors = s.battle_members()
	XYomiJingliu.start_battle(self)  # 镜流 startBattle 包装：放血累计清零
	XGuyu.after_load(s)  # 谷雨 startBattle 包装：syncAll（同读档）
	for id in XSkillProgression.RANGES:  # 渡鸦／米拉 startBattle 包装：已建的 167、168 同步解锁技能
		if s.actors.has(id) and XSkillProgression.SYNC_ON_BATTLE_START:
			XSkillProgression.sync(s.actors[id])
	XXuanBattle.start_battle(self)  # 璇 startBattle 包装：建本场数据
	XBinding.start_battle(self)  # 绑定 startBattle 包装（原 startBattle 之后）：在场本体建新数据、去掉形态状态
	_garou = XGarou.start_battle(actors)  # 饿狼 startBattle 包装：同步、记下出战的饿狼
	victory_texts.clear()
	_weak_drops.clear()
	XZhenqi.battle_setup(s, troop)  # 真气：本场路线、楼层、溢出计数（BattleManager.setup）
	enemies.clear()
	var t := XDB.rec("Troops", troop)
	# Game_Troop.setup：所有成员 slot 都建出（隐藏成员也是，序号与敌群成员一致，335 出现时只改隐藏标记）
	var strong_count := XEnemy.deployed_strong_count(actors, s)
	for m in t.get("members", []):
		var e := XEnemy.new().setup(int(m.enemyId), s.difficulty, elite_roll, _rule(), strong_count)
		XTianqi.strip_myth(e, s)  # 天启篇：不出「神话」（XTianqi.NO_MYTH；照样掷，随机流不变）
		e.setup_level(actors.reduce(func(acc, x): return maxi(acc, int(x.level)), 1), level_roll, _rule())
		e.set_meta("x", float(m.x))
		e.set_meta("y", float(m.y))
		e.hidden = bool(m.get("hidden", false))
		enemies.append(e)
	XTianqiQiyinDragonRun.setup(self, s)  # 天启篇七首之龙（prepare 过才换）：借来的普拉顿换成七首之龙（在各线异化之前，名字不带【首领】就不会被按段异化）
	XTianqiHorsemen.setup(self, s)  # 天启四骑士战（prepare 过才换）：整组换成骑士＋援军／小怪的位子
	XFestRing.battle_setup(self)  # 冠军戒指「一穿四」：开战清层数
	XFestRoad.battle_setup(self)  # 冠军庆典·冠军之路：敌人固定吃本档难度倍率（普通版天灾／困难版洪荒），不看存档难度
	XXmasTrial.battle_setup(self)  # T799 圣诞树根／树顶（西游档）：快照难度与洪荒、换一次倍率、建本场上下文与挂树账
	XTianqiGojoTrial.setup(self, s)  # 天启篇五条悟专属试炼（prepare 过才换）：整组换成甚尔／宿傩的影子
	XTianqiWarAlien.setup(self, s)  # 天启篇战争线异化（prepare 过才变）：火花、战狂、战意、号令官、烟火师
	XTianqiFamineAlien.setup(self, s)  # 天启篇饥荒线异化（prepare 过才变）：饥饿、口粮、枯竭者、荒年者、掠夺者、熬夜者、透支者
	XTianqiPlagueAlien.setup(self, s)  # 天启篇瘟疫线异化（prepare 过才变）：病灶、病弱、毒腺、混乱者、挑衅者、传染者、疫源
	XTianqiDeathAlien.setup(self, s)  # 天启篇死亡线异化（prepare 过才变）：死期、宣判者、收尸人、丧钟、替身、骑士队长
	XTianqiEnemyLine.fight_begin(self, s)  # T928（D509）：固定层表的图上，另定了层的场次（主席、骑士线剧情战）记下那一层
	XTianqiSummit.setup(self, s)  # 天启篇 34 层（prepare 过才换）：鸿蒙老祖那只换成鸿钧
	XRiftAlien.setup(self, s)  # 漩涡阶段怪物异化（西游，天启篇存档不动）：二阶只有画面，三阶起稀有、首领、守层者、深渊怪按阶段表异化（自己的随机流）
	XTianqiSegAlien.setup(self, s)  # 天启篇按段异化（四线共用）：6 层起稀有、首领、守层者、深渊怪按段表异化，交给本线异化模块（在各线预设异化、34 层鸿钧之后）
	XTianqiRewards.setup(self, s)  # 天启篇奖励：穿着骑士遗物的人记本场资历、火花
	XTianqiMoney.battle_setup(self, s)  # 天启篇天平「麦」：本层每场开战全队回满
	XTianqiQiyinRule.setup(self, s)  # 天启篇七印祭坛里副本（prepare 过才开）：重标能力值、本印规则
	XGuardianRework.setup(self, s)  # 守层者重算（O-402）：天启篇守层者、鸿钧、七印里副本的血量按层重标（在重标能力值之后）
	XTianqiOpeningFold.apply_troop(self)  # T996（D569）：启封去开场压制类 buff 后按折算表叠进敌人属性（西游档／豁免敌群／统一线最终值跳过）
	XTianqiQiyinDragonRun.setup_rules(self)  # 天启篇七首之龙：七段揭印的规则记录（在里副本规则之后，免得被它清掉）
	XTianqiBrand.battle_setup(self, s)  # 天启篇烙印（开关关着只清标记）：认特殊战／首领战、合成战斗键、档位、生熟（整场不变）
	XEnemyBook.bind_battle(s, enemies)
	_garou_boss = XGarou.boss_battle(enemies)  # 开战时的敌群成员（含隐藏）有没有 Boss 血条
	XZhenqi.troop_setup(enemies.filter(func(e): return not e.hidden), s.difficulty, elite_roll, _rule())  # 瓶颈之战：幻化为参照守层者之力（Game_Troop.setup）
	XGuardianRework.xinmo_setup(self, s)  # 天启篇心魔（T315）：幻化之后换成参照守层者的合成记录，按层重标血量、双防（守层者重算在上面，早于幻化，心魔战在那里跳过）
	XTianqiMaSpar.setup_enemies(self)  # T880 马老师不会倒下
	XTianqiEnemyLine.apply_battle(self, s)  # T993 敌人统一线生效层（默认关）：血、攻、防照表写成最终值，写过的怪跳过上面几层和下一行的找平
	XTianqiResist.setup(self, s)  # T889 启封防御公式只看抗性：定这场算第几层、给敌人定出伤找平数（在所有重标之后）
	XTianqiEnemyLine.shadow_of(self, s)  # 天启篇敌人统一线（T607 E1）影子模式：开关默认关；开着也只读现行数值、出新旧对照与待判，不改敌人
	for i in range(actors.size()):
		_ids[actors[i]] = "actor:%d:%d" % [i, actors[i].actor_id]
	# 包含隐藏 slot；335 出现和 336 变身都不改变本场成员身份。
	for i in range(enemies.size()):
		_ids[enemies[i]] = "enemy:%d:%d" % [i, enemies[i].enemy_id]
	make_unique_names()
	# 异化夺舍：原版锁队在 startBattle 最外层，之前的（敌人等级、强敌计数、逃跑率、成员身份）算上要被夺舍的队友，
	# 原 startBattle 里的（开战移除状态、初始 TP、开战状态效果、预热）与种族包装（锁队之后）不算；锁队本身用全员
	var everyone: Array = actors
	var leaving := XAlienBattle.possession_partners(self)
	if not leaving.is_empty():
		actors = everyone.filter(func(a): return not leaving.has(a))
	XHonghuang.battle_started(state, int(troop_id))  # 洪荒 setup／startBattle 包装：记本场身份（权能掉落用）
	XAbyssMerchant.battle_started(state, int(troop_id))  # 深渊商人 startBattle 包装：记本场（领战利品点用）
	XDemonCrown.begin(state, int(troop_id), func(): return _rule().next_float("demon_crown.roll"), self)  # 魔冠 startBattle 包装（main.js 第 151 行，最外层、原 startBattle 之前）：收编、记穿着的人、掉落战斗开战掷点
	XToji.start_battle(self)  # 甚尔 startBattle 包装（原 startBattle 之前）：设第一形态（随后开战清 removeAtBattleEnd 状态）
	XSukuna.start_battle(self)  # 宿傩 startBattle 包装（之前）：清战斗数据、同步技能
	XTianqiUnlock.start_battle(self, everyone)  # 启封角色解锁（T922）：记出战名单（五条悟最强之名也看它）
	XGojo.start_battle(self)  # 天启篇五条悟：清苍印赫印、领域
	XRimuru.start_battle(self)  # 西游档利姆露：清捕食出手快照（T708）
	XTianqiReid.start_battle(self)  # 天启篇轮回者·里德（T915）：轮盘、轮回层数
	XTianqiFukong.start_battle(self)  # 天启篇芙空／咩咩子（T647）：清龙气、彗尾喷射与下回合最先出手标记
	XBlackFlash.start_battle(self)  # 黑闪 startBattle 包装（宿傩之内）：round 归 0、清数据
	if XStateEffects.FIX_QUEUE_CLEAR:
		XStateEffects.clear_queues()  # rules9 审查 39 P3-5：先清上一场遗留，再移除 removeAtBattleEnd 状态（1307 崩坏能 remove 阶段预约的 CE1505 要留下）
	XTianqiSkills.clear_self_costs(self)  # T1012
	for a in actors:
		XActor.batch_begin()
		for sid in a.state_ids.duplicate():
			if not bool(XDB.rec("States", sid).get("removeAtBattleEnd", false)):
				continue
			_state_remove(a, sid)
		XActor.batch_end()
	_start_battle_effects()
	for b in actors + enemies:
		b.start_warmups()
	_escape_ratio = 0.5 * _avg_agi(everyone) / maxf(_avg_agi(enemies), 1.0)
	# BattleManager.startBattle：inBattle 起敌人走 krz 能力值缓存；逃跑率等开战前的读取不留在格子里
	for e in enemies:
		e.param_cache_begin()
	XRaceBattle.start(self)  # 种族祝福：BattleManager.startBattle 包装清本场数据，出战成员建数据（记开战最大生命）
	actors = everyone
	XYunshang.start_battle(self)  # 云裳 startBattle 包装：建战斗数据、天衣无缝全醒
	XHeartsteel.start_battle(self)  # 心钢 setup／startBattle 包装：清本场账，全队蓄力 2
	XGrowthForge.start_battle()  # 利维坦锻造 setup 包装（第 16 个）：锻造锤每场一次
	XHubris.start_battle(self)  # 狂妄 setup／startBattle 包装：开场名单，清扬名与行动数
	XAlienBattle.start(self)  # 异化：Game_Troop.setup 的遭遇＋startBattle 的锁队、蜕壳护盾与提示
	XTianqiQiyinEffects.start(self)  # 天启篇七印装备：本场数据、全队那一件神器、七印书卷（原版档不建）
	XTianqiAffixBattle.start(self)  # 天启篇词条：本场数据、全队光环、开场护盾、初始 TP
	XTianqiSuitFixed.start(self)  # T721：单件固有特效（#24 饮魔）本场击杀回魔帧与统计
	XTianqiWeakAffix.start(self)  # 天启篇弱者专属词条（批 0A 地基）：本场数据
	XTianqiTrumpet.start(self)  # 天启篇号卷：本场谁学了哪卷、七号齐鸣
	XTianqiElements.start(self)  # 天启篇元素重做：确认牌组、清本场吞没/弱点暴露
	turn_start_logs.append_array(XTianqiRunewordSigs.start(self))  # T680（2L～2O 符文之语招牌）：开战状态、强能 TP、扉页翻牌（西游档为空）
	XTianqiBrandRealm.restore_lingtai_tp(self)  # T681（3C 道法灵台）：开战恢复上场结转的 TP（西游档／关开关无操作）
	XTianqiSuits.start(self)  # T778（2D 十二套招牌套）：初始化本场状态与 #182 古代遗迹开战能量恢复／补足 30（西游档无操作）
	turn_start_logs.append_array(XTianqiOrbSets.start(self))  # T764（宝珠十套共鸣）：快照生效共鸣、坤岳开战护盾（西游档为空）
	XTianqiBreaker.start_battle(self)  # T773 C2（破印兵器）：压阵枪开战护盾与本场初始化
	XTianqiAbyssWeapons.start_battle(self)  # T931 深渊新武器：本场数据
	XSukuna.start_tp(self)  # 宿傩 startBattle 包装（之后）：TP 至少 60
	XCat.trial_start_battle(self)  # 小猫试炼 startBattle 包装（之后）：178 回满、TP 满
	XTianqiFukong.start_states(self)  # 天启篇芙空（T918）：天赫龙核开战龙气补挂状态栏
	XTianqiMiemiezi.start_states(self)  # 天启篇咩咩子（T650）：开战移除状态之后补挂白刺／金刚棘状态栏
	XLiuying.start_battle(self)  # 流萤 startBattle／onBattleStart 包装（原 startBattle 之后，开战移除状态之后）：萨姆形态、负面免疫、免死；萤火清零
	# 本版改过的 BattleManager.startBattle：每场开战预约公共事件 1320「战斗开始时调整变量」，开战第一次事件检查先跑它
	XBattleCommonEvent.reserve(self, XBattleCommonEvent.START_EVENT)
	XNanoha.domain_queue(self)  # 奈叶魔法领域做活（O-183）：领域预约的 2478 排在 1320 之后
	XTianqiHorsemen.start(self)  # 天启四骑士：本线终焉（疫病）、开场援军和小怪
	turn_start_logs.append_array(XTianqiHorsemen.take_logs(self))
	turn_start_logs.append_array(XTianqiWarAlien.take_logs(self))
	turn_start_logs.append_array(XTianqiFamineAlien.take_logs(self))
	turn_start_logs.append_array(XTianqiPlagueAlien.take_logs(self))
	turn_start_logs.append_array(XTianqiDeathAlien.take_logs(self))
	turn_start_logs.append_array(XRiftAlien.take_logs(self))  # 漩涡阶段异化：开场报哪只异化、丧钟倒数
	turn_start_logs.append_array(XTianqiQiyinRule.take_logs(self))  # 七印祭坛：开场报本印规则
	turn_start_logs.append_array(XTianqiXinmoTraits.take_logs(self))  # 天启篇心魔特点（T318）：开场报本段特点
	turn_start_logs.append_array(XTianqiQiling.start(self))  # 法宝浸染器灵（T599）：本场数据（西游档、开关关不建）
	turn_start_logs.append_array(XFleeSpirit.start_battle(self))  # T787：逃跑之灵登记已遇并播开战台词
	XXmasMountBattle.battle_setup(self)  # T802 圣诞G：清本场坐骑账（西游档才建）
	XXmasStockingBattle.battle_setup(self)  # T802 圣诞G：清本场平安夜账
	turn_start_logs.append_array(XXmasMountBattle.present(self, XXmasGearBattle.battle_setup(self)))  # T802 接 F 挂点 1：冻铃开场降敏、偷塞糖果护盾
	XTianqiReid.setup_done(self)  # 天启篇轮回者·里德（T915）：开战清状态之后再挂当前这一道
	random.phase = ""  # 布阵结束：之后（先手偷袭、回合内）取 rule

func _new_lifecycle_resources() -> XResourceContext:
	var resources := XResourceContext.new()
	resources.in_battle = random != null
	resources.random = _rule()
	resources.lifecycle_inputs = {"variables": vars(), "switches": state.switches if state != null else {}, "party_members": actors}
	return resources

## 状态效果里的 $gameTemp.reserveCommonEvent（奈叶身经百战 1780 行动开始预约 2481）：交给战斗公共事件单槽
## 回合开始状态块的弹字（小爱莉被动扣蓝）：start_turn 没有记录列表，存着由调用方接上
var turn_start_logs := []
func take_turn_start_logs() -> Array:
	var out := turn_start_logs
	turn_start_logs = []
	return out


func _turn_start_emit(entry: Dictionary) -> void:
	entry.views = views([entry.target])
	turn_start_logs.append(entry)


func _take_state_reserves() -> void:
	for id in XTianqiOldSkills.zhang_reserves(self, XStateEffects.take_reserves()):
		XBattleCommonEvent.reserve(self, id, null, null, XStateEffects.reserve_hand(id))


## T707：行动序列内把状态脚本刚预约的公共事件即时写入单槽（同原版 $gameTemp.reserveCommonEvent），返回是否实际写入
func flush_seq_state_reserves() -> bool:
	if not XStateEffects.has_reserves():
		return false
	var wrote := false
	for id in XStateEffects.take_reserves():
		if id > 0:
			XBattleCommonEvent.reserve(self, id, null, null, XStateEffects.reserve_hand(id))
			wrote = true
	return wrote


## T707 R1：保存行动序列内预约检查点运行前的外层行动上下文，避免嵌套 339 强制行动覆盖或清空外层 nanoha_frame 及各专属模块施放帧
func _save_seq_action_context() -> Dictionary:
	var ctx := {
		"check": _check,
		"acting": XImportedBalance.acting_battler(),
		"nanoha_frame": nanoha_frame,
		"burn_armed": _burn_armed,
		"action_resources": _action_resources,
		"last_receiver": _last_receiver,
		"reflecting": _reflecting,
		"pending_force": pending_force,
		"garou_frame": XGarou.frame,
		"raven_frame": XRaven.frame,
		"yunshang_frame": XYunshang.frame,
		"yunshang_team_buff": XYunshang.team_buff,
		"bf_cast": XBlackFlash.cast,
		"bf_hit": XBlackFlash.hit,
		"sukuna_cast": XSukuna.cast,
		"sukuna_part": XSukuna.part,
		"sukuna_acting": XSukuna._acting,
		"sukuna_victim": XSukuna._victim,
		"toji_action": XToji.action,
		"tusu_act": XTusu._act,
		"xuan_grants60": XXuanBattle._grants60,
		"xuan_last_target": XXuanBattle._last_target,
		"xuan_main_tonggui": XXuanBattle._main_tonggui,
		"xuan_direct": XXuanBattle._direct,
		"guyu_events": XGuyu._events.duplicate(),
		"guyu_special_done": XGuyu._special_done,
		"guyu_finish_power": XGuyu._finish_power,
		"guyu_shield_value": XGuyu._shield_value,
		"guyu_transfer_mode": XGuyu.transfer_mode,
		"guyu_transfer_ratio": XGuyu.transfer_ratio,
		"zhenhuo_slots": XZhenhuo._slots.duplicate(),
		"zhenhuo_old_queued": XZhenhuo._old_queued.duplicate(),
		"yj_frame": XYomiJingliu._j_frame,
		"yj_marked": XYomiJingliu._marked,
		"yj_spread_rate": XYomiJingliu.spread_rate,
		"mira_due": XMira._due,
		"hs_started": XHeartsteel._started.duplicate(),
		"hs_cast": XHeartsteel._cast.duplicate(),
		"hubris_started": XHubris._started.duplicate(),
		"liuying_frame": XLiuying._frame,
		"liuying_spread_rate": XLiuying.spread_rate,
		"binding_acting": XBinding._acting_ref,
		"has_xrace": has_meta("xrace"),
		"has_xalien": has_meta("xalien"),
		"has_xcat": has_meta("xcat"),
	}
	if ctx.has_xrace:
		var xr: Dictionary = get_meta("xrace")
		ctx["xrace_current"] = xr.get("current")
		ctx["xrace_hit"] = xr.get("hit")
	if ctx.has_xalien:
		var xa: Dictionary = get_meta("xalien")
		ctx["xalien_root"] = xa.get("root")
		ctx["xalien_started"] = xa.get("started")
	if ctx.has_xcat:
		var xc: Dictionary = get_meta("xcat")
		ctx["xcat_cast"] = xc.get("cast")
	return ctx


func _restore_seq_action_context(ctx: Dictionary) -> void:
	_check = ctx.check
	XImportedBalance.set_acting(ctx.acting)
	nanoha_frame = ctx.nanoha_frame
	_burn_armed = ctx.burn_armed
	_action_resources = ctx.action_resources
	_last_receiver = ctx.last_receiver
	_reflecting = ctx.reflecting
	pending_force = ctx.pending_force
	XGarou.frame = ctx.garou_frame
	XRaven.frame = ctx.raven_frame
	XYunshang.frame = ctx.yunshang_frame
	XYunshang.team_buff = ctx.yunshang_team_buff
	XBlackFlash.cast = ctx.bf_cast
	XBlackFlash.hit = ctx.bf_hit
	XSukuna.cast = ctx.sukuna_cast
	XSukuna.part = ctx.sukuna_part
	XSukuna._acting = ctx.sukuna_acting
	XSukuna._victim = ctx.sukuna_victim
	XToji.action = ctx.toji_action
	XTusu._act = ctx.tusu_act
	XXuanBattle._grants60 = ctx.xuan_grants60
	XXuanBattle._last_target = ctx.xuan_last_target
	XXuanBattle._main_tonggui = ctx.xuan_main_tonggui
	XXuanBattle._direct = ctx.xuan_direct
	XGuyu._events = ctx.guyu_events
	XGuyu._special_done = ctx.guyu_special_done
	XGuyu._finish_power = ctx.guyu_finish_power
	XGuyu._shield_value = ctx.guyu_shield_value
	XGuyu.transfer_mode = ctx.guyu_transfer_mode
	XGuyu.transfer_ratio = ctx.guyu_transfer_ratio
	XZhenhuo._slots = ctx.zhenhuo_slots
	XZhenhuo._old_queued = ctx.zhenhuo_old_queued
	XYomiJingliu._j_frame = ctx.yj_frame
	XYomiJingliu._marked = ctx.yj_marked
	XYomiJingliu.spread_rate = ctx.yj_spread_rate
	XMira._due = ctx.mira_due
	XHeartsteel._started = ctx.hs_started
	XHeartsteel._cast = ctx.hs_cast
	XHubris._started = ctx.hubris_started
	XLiuying._frame = ctx.liuying_frame
	XLiuying.spread_rate = ctx.liuying_spread_rate
	XBinding._acting_ref = ctx.binding_acting
	if ctx.has_xrace and has_meta("xrace"):
		var xr: Dictionary = get_meta("xrace")
		xr["current"] = ctx.xrace_current
		xr["hit"] = ctx.xrace_hit
	if ctx.has_xalien and has_meta("xalien"):
		var xa: Dictionary = get_meta("xalien")
		xa["root"] = ctx.xalien_root
		xa["started"] = ctx.xalien_started
	if ctx.has_xcat and has_meta("xcat"):
		var xc: Dictionary = get_meta("xcat")
		xc["cast"] = ctx.xcat_cast


## T707：西游档行动序列内的预约检查点（同 YEP_BattleEngineCore BattleManager.updateEvent 在 actionList／actionTargetList 放行 updateEventMain）。
## 复用现有 XBattleEventRunner，保存并恢复外层行动上下文（_check、nanoha_frame、XImportedBalance acting 及各专属模块施放帧）；不在序列中途挂起 _waiting。
func run_seq_ce_checkpoint() -> Array:
	if aborted or _runner != null or is_event_waiting():
		return []
	if XBattleCommonEvent.direct_reserved(self) <= 0:
		return []
	var prev_ctx := _save_seq_action_context()
	_check = {"first": null, "turn_end": false, "moment": {}, "guard": 0}
	pending_force = {}
	var logs := []
	while not aborted:
		_take_state_reserves()
		if XBattleCommonEvent.direct_reserved(self) <= 0:
			break
		_runner = XBattleCommonEvent.take(self)
		if _runner == null:
			break
		while _runner != null:
			var ce_batch := CMD313_BATCH and _runner.has_meta("common_event") and int(_runner.get_meta("common_event")) in [2478, 2479, 2480, 2481, 2482] and state != null and not XTianqi.active(state)
			var _t774_hold_prev := XActor._hold_on
			if ce_batch:
				if XActor.SKILLS_HOLD:
					XActor._hold_on = true
				XActor.batch_begin()
			var r := _runner.advance()
			if ce_batch:
				XActor.batch_end()
				if not _t774_hold_prev and XActor._hold_on:
					XActor.hold_off()
			var rl := _runner.take_logs()
			logs.append_array(rl)
			match str(r.kind):
				"message":
					if aborted:
						abort_yield = true
						_runner = null
						break
					var frame: MVEventCore = _runner.waiting_frame()
					var response = message_responder.call(r.msg) if message_responder.is_valid() else r.msg.get("default", null)
					frame.resume(response)
				"forced_action":
					pass
				_:
					for sk in _runner.skipped:
						if _runner.has_meta("common_event"):
							common_event_skipped.append("%d %s 公共事件%d" % [int(sk.code), str(sk.text), int(_runner.get_meta("common_event"))])
					_runner = null
					logs.append_array(_take_pending_force())
		if _runner != null:
			_runner = null
	_restore_seq_action_context(prev_ctx)
	return logs


## 优化 O-397（原版缺陷，Kyo 2026-11-07「原版的 bug 要修」；v0.01.07 玩家木桩反馈伤害一场低一场高）：
## 原版 onBattleEnd 先 clearResult 再 removeBattleStates，移除记录留在 _result 里，isStateAddable 又拒绝「本次移除过」的状态，
## 要等地图上走一步（onPlayerWalk 的 clearResult）才清。所以不走动连着开战，上一场结束时去掉的开战状态（dsPassiveSkill
## StartPushState 等：神魔压制、神魔威压伤害×10%，变身、破阵增益……）这一场整批挂不上，隔一场漏一次（贝吉特木桩 762 对 7.61 万）。
## 默认修：开战处理开战状态前只清掉出战成员上一场留下的移除记录（removedStates，其余结果照原版带进开战）；false 回到原版（走一步之前挂不上）。
static var START_CLEAR_RESULT := true


func _start_battle_effects() -> void:
	if START_CLEAR_RESULT:
		for b in state.members():
			if b != null and b.runtime_result is Dictionary and b.runtime_result.has("removedStates"):
				b.runtime_result.removedStates = []
	var _t774_hold_prev := XActor._hold_on
	if CMD313_BATCH and state != null and not XTianqi.active(state) and XActor.SKILLS_HOLD:
		XActor._hold_on = true  # T774：西游档开战阶段临时启用 T576 技能表保留，避免开战被动反复现算；末尾还原，保持 setup 后 _hold_on=false
	XStateEffects.battle_units = {"actors": actors, "enemies": enemies}
	XStateEffects.force_critical = false
	XStateEffects.force_depth = 0
	XStateEffects.chain_depth = 0
	XStateEffects.battle_turn = 0
	XStateEffects._counter_turn.clear()
	XTianqiSkills.clear_fight(self)  # T952 返修 1：上一场没走 end_battle（重来）时，全队身上的本场标记也清
	_battle_resources = _new_lifecycle_resources()
	for b in state.members() + enemies:
		if not _ids.has(b):
			_ids[b] = "reserve:%d" % b.actor_id if b is XActor else stable_id(b)
		_battle_resources.labels[b] = stable_id(b)
		_battle_resources.seed_result(b, b.runtime_result)
	# Native Game_Unit: initialize all unit members, then evaluate Battle effects.
	for members in [actors, enemies]:
		for b in members:
			if not b.is_preserve_tp():
				var initial := float(_mod(25, "initial_tp"))
				_battle_resources.silent_gain(b, "tp", initial - b.tp)
			b.param_mark_dirty()
		var effect_members: Array = state.members() if members == actors else enemies
		for b in effect_members:
			_refresh_battler(b)
			XStateEffects.run("battle", b, _battle_resources.state_context(b))
	_take_state_reserves()
	_battle_start_states()
	XNanoha.domain_start(self, _battle_resources)  # 奈叶魔法领域做活（O-183）：被动加的领域补跑开战块
	var snapshots := {}
	for b in state.members() + enemies:
		snapshots[stable_id(b)] = _battle_resources.snapshot(b).duplicate(true)
	battle_start_effects = {"members": snapshots, "journal": _battle_resources.journal.duplicate(true), "error": _battle_resources.error}
	_battle_resources.publish()
	_battle_resources = null
	if not _t774_hold_prev and XActor._hold_on:
		XActor.hold_off()

func _operation_resources(b: XBattler) -> XResourceContext:
	var resources := _action_resources if _action_resources != null else _battle_resources
	if resources == null:
		resources = _new_lifecycle_resources()
		resources.labels[b] = stable_id(b)
		resources.seed_result(b, b.runtime_result)
	return resources

func _finish_lifecycle_operation(resources: XResourceContext, b: XBattler) -> void:
	if resources != _action_resources and resources != _battle_resources:
		resources.publish()
		# O-400：这份逐次快照只有测试看（lifecycle_effects），角色拍一次要现读三项上限；默认不留。
		# 敌人开着 krz 能力值缓存时读上限会把格子填上（影响之后读到的值），照旧每次都拍。LIFECYCLE_LOG = true 回到全部都留。
		if not LIFECYCLE_LOG and not b.param_cache_on:
			return
		lifecycle_effects.append({"member": stable_id(b), "after": resources.snapshot(b).duplicate(true), "journal": resources.journal.duplicate(true), "error": resources.error})

static var LIFECYCLE_LOG := false

func _state_add(b: XBattler, id: int) -> void:
	var resources := _operation_resources(b)
	resources.add_state(b, id)
	_finish_lifecycle_operation(resources, b)

## Game_Battler.gainHp：走资源上下文（宿傩伤口、异化 wrapHp 帧内归零／烈变加成、连命／嫁祸／空壳路由、首领扣血上限），
## 给模块里不经伤害计算的直接扣血用（渡鸦收割／回响、米拉劫火追加；审查第 14 期 P3）
func gain_hp(b: XBattler, amount: float) -> void:
	var resources := _operation_resources(b)
	resources.gain(b, "hp", amount)
	_finish_lifecycle_operation(resources, b)

func _state_remove(b: XBattler, id: int, automatic := false) -> void:
	var resources := _operation_resources(b)
	b.remove_state_with_context(id, resources.state_context(b), automatic)
	_finish_lifecycle_operation(resources, b)

func _refresh_battler(b: XBattler) -> void:
	if STALE_REFRESH_POINTS:
		stale_refreshed(b)  # raven5（审查 45 P3-2）：313 改状态、加减 buff 等的 Game_Battler.refresh 也重建特性缓存
	var resources := _operation_resources(b)
	b.refresh_with_context(_rule(), resources.state_context(b))
	_finish_lifecycle_operation(resources, b)


## dsPassiveSkill Scene_Battle.start：每个出战角色依次处理开战状态标签——自己、随机队友、随机敌人、随机任一目标、
## 全体敌人、全队；之后刷新所有角色的被动缓存。
func _battle_start_states(list = null) -> void:
	XActor.batch_begin()  # 整批加减状态（XActor.STATE_BATCH）：表跨步保留、被动缓存到末尾再建
	_battle_start_states_now(list)
	XActor.batch_end()

func _battle_start_states_now(list = null) -> void:
	var prev_hand = XTianqiElements.hand
	for a in (actors if list == null else list):
		XTianqiElements.hold(a)  # T943：开战状态没有行动者，记下是谁带来的
		for tag in a.battle_start_state_tags():
			var start_roll := _float("start_state")
			var foe_tag: bool = str(tag[0]) in ["StartRomEmePushState", "StartAEPushState"] and XTianqiCombat.debuff_luck_on(self)
			if start_roll * 100.0 >= float(tag[2]) and not foe_tag:
				continue
			var sid := int(tag[1])
			var start_p := float(tag[2]) / 100.0  # 启封（T1020 返修 1）：挂给对面的看目标抗性、免疫、幸运
			match str(tag[0]):
				"StartPushState":
					_state_add(a, sid)
				"StartRomActPushState":
					var others := actors.filter(func(x): return x != a)
					if not others.is_empty():
						_state_add(others[_mod(others.size(), "start_ally")], sid)
				"StartRomEmePushState":
					var foes := alive(enemies)
					if not foes.is_empty():
						var foe: XBattler = foes[_mod(foes.size(), "start_enemy")]
						if not foe_tag or XTianqiCombat.foe_lands(self, a, foe, sid, start_p, {}, {}, start_roll):
							_state_add(foe, sid)
				"StartRomPushState":
					var all: Array = actors + alive(enemies)
					var any: XBattler = all[_mod(all.size(), "start_any")]
					if XTianqiCombat.foe_lands(self, a, any, sid):  # 几率上面已经掷过；抽到自己人照挂
						_state_add(any, sid)
				"StartAEPushState":
					for e in alive(enemies):
						if not foe_tag or XTianqiCombat.foe_lands(self, a, e, sid, start_p, {}, {}, start_roll):
							_state_add(e, sid)
				"StartWTPushState":
					for x in actors:
						_state_add(x, sid)
	XTianqiElements.hold(prev_hand)
	XTianqiSkills.start_turns(actors if list == null else list, alive(enemies))  # 天启篇技能重构：专属武器开局状态的回合数（金蝉子九锡拳套）
	for a in actors:
		a.refresh_passive()
	for e in enemies:
		e.refresh_passive()


func alive(list: Array) -> Array:
	return list.filter(func(b): return b.is_alive())


# ---- 画面快照：日志写入时记下表现要用的值，表现层只读日志（整次行动先结算完才演出，播放时的实时状态已是最终值） ----
## 一个战斗者此刻的画面读数（血条、状态栏、待机动作、能否行动）
func view_of(b: XBattler) -> Dictionary:
	XActor.read_begin()  # 只读窗口缓存（O-348）：一次快照里同一名角色的技能表、特性表只算一次
	var v := _view_now(b)
	XActor.read_end()
	return v

func _view_now(b: XBattler) -> Dictionary:
	var v := {"hp": b.hp, "mp": b.mp, "tp": b.tp, "mhp": b.mhp, "mmp": b.mmp, "mtp": b.max_tp(), "dead": b.is_dead(),
		"guarding": b.is_guard(), "state_motion": b.state_motion_index(), "can_move": can_move(b), "cell_rows": XSideStatus.cell_rows(b), "shield": b.shield, "look": XAppearance.battler_key(b),
		"guyu_shield": XGuyu.shield_of(b), "guyu_text": XGuyu.status_text(b),
		"domain": XBattleIndicators.domain_shown(b), "flash_awake": XBattleIndicators.outline_shown(b)}  # look：换装卡换图；guyu_*：谷雨花荫与侧栏状态字；domain／flash_awake：领域法阵与黑闪描边（画面用）；state_motion：待机状态动作（T210）
	XTianqiHorsemenArt.view_into(v, b)  # 天启四骑士·勇者（T997）：终末层数（身形变大跟着演出走），别人不加键
	XTianqiReid.view_into(v, b)  # 天启篇轮回者·里德（T925）：神环要的轮盘，别人不加键
	return v


## 全体战斗者 → view_of
func views(list: Array = []) -> Dictionary:
	var out := {}
	XActor.read_begin()
	for b in (list if not list.is_empty() else actors + enemies):
		if b != null and not out.has(b):
			out[b] = view_of(b)
	XActor.read_end()
	return out


## 全体战斗者 → 能否行动（spriteCanMove）与是否活着，行动序列每条指令执行前记一次（MOVE/JUMP/FACE 等按当时的状态）
func move_flags() -> Dictionary:
	var out := {}
	XActor.read_begin()  # 只读窗口缓存（O-348）
	for b in actors + enemies:
		out[b] = [can_move(b), b.is_alive()]
	XActor.read_end()
	return out


## 命中记录（含反击、反射的命中）写入时附上行动者与目标的结算后读数
func mark_views(entries: Array) -> Array:
	for l in entries:
		if l is Dictionary and l.get("type") == "hit":
			if l.has("qiling_views"):
				l.views = l.qiling_views  # 法宝浸染器灵（T599 R1）：后面还接着器灵的一下，这一条停在那之前的血量
				continue
			var list := [l.target]
			if l.get("user") is XBattler:
				list.append(l.user)
			l.views = views(list)
	return entries

func is_won() -> bool:
	if XFleeSpirit.has_fled(self):
		return false
	return alive(enemies).is_empty()

## 敌群事件 353 游戏结束（XBattleEventRunner）：之后按全军覆没收场（rules-gaps6，圣劫使 825 第 30 回合）
var game_over := false

func is_lost() -> bool:
	return game_over or (alive(actors).is_empty() and not XTianqiReid.pending(self) and not XTianqiRelicFx.pending(self)) or XXmasTreeBattle.all_hung(self)  # T799 噬冬古树：活着的全被挂上冻枝＝机制败北

## 敌群事件 340 中止战斗（command340 → BattleManager.abort；审查第 75 期 P3-1）：本页这一帧照常往下跑到停下等待为止，
## 战斗按「中止」收场（结果 1、算逃跑：预约 1308）。原版 checkAbort 在全灭／全歼之前判，所以先于输赢
var aborted := false
## 340 之后解释器停在了等待上（文字、等待等）：原版下一帧起只走 checkAbort，不再判全灭／全歼（见 abort_checks_end）
var abort_yield := false

## 340 所在页这一帧跑完了（没停在等待上）：原版 updateEventMain 的 checkBattleEnd 在 processAbort 之后接着判全灭、全歼
func abort_checks_end() -> bool:
	return aborted and not abort_yield

## 战斗该收场了：中止、逃跑之灵退场、叠钢退场、全歼或全灭（循环与事件检查用；输赢各自另判）
func is_over() -> bool:
	return aborted or XFleeSpirit.has_fled(self) or heartsteel_exit or is_won() or is_lost()

func vars() -> Array:
	return state.variable_array()


# ---- 技能可用 ----
static func is_item(rec: Dictionary) -> bool:
	return rec.has("itypeId")

## YEP_SkillCore 的消耗备注（逐行、冒号后恰一个空格、只认整数）：<MP Cost: n> 改基础 MP、<MP Cost: n%> 记最大 MP 比例，TP、HP 同理（HP 默认 0）。
## 「<MP Cost: 7.5%>」这类带小数的写法原版认不出（7225 降众天华比例为 0）；O-129 开着时 MP 比例认小数（按 7.5% 收）。按备注缓存
## O-129（用户 10-31 定：做）：false＝原版，只扣基础 MP
static var o_decimal_mp_cost := true
static var _note_cost_cache := {}
static func note_costs(skill: Dictionary) -> Dictionary:
	var note := str(skill.get("note", ""))
	var key := note if not o_decimal_mp_cost else "o129:" + note
	if not _note_cost_cache.has(key):
		var out := {}
		for line in note.split("\n"):
			for kind in ["MP", "TP", "HP"]:
				var m := RegEx.create_from_string("(?i)<(?:%s COST):[ ](\\d+)>" % kind).search(line)
				if m != null:
					out[kind.to_lower() + "Cost"] = int(m.get_string(1))
					break
				# O-129：MP 比例认小数（7225 降众天华 <MP Cost: 7.5%>；原版 YEP 正则只认整数，比例 0、只扣基础）
				var digits := "\\d+(?:\\.\\d+)?" if o_decimal_mp_cost and kind == "MP" else "\\d+"
				m = RegEx.create_from_string("(?i)<(?:%s COST):[ ](%s)([%%％])>" % [kind, digits]).search(line)
				if m != null:
					out[kind.to_lower() + "CostPer"] = float(m.get_string(1)) * 0.01
					break
		_note_cost_cache[key] = out
	return _note_cost_cache[key]

## YEP_X_SkillCostItems <Item n Cost: m>（逐行、同一物品累加）：[[物品号, 数量]…]。原版还认武器、防具、按名字、eval 和费率备注，正式数据都没用（参照 target_eval cost.parsed、cost.other_notes）
static var _item_cost_cache := {}
static func skill_item_costs(skill: Dictionary) -> Array:
	var note := str(skill.get("note", ""))
	if not _item_cost_cache.has(note):
		var totals := {}
		for m in RegEx.create_from_string("(?i)<ITEM[ ](\\d+)[ ]COST:[ ](\\d+)>").search_all(note):
			var id := int(m.get_string(1))
			totals[id] = int(totals.get(id, 0)) + int(m.get_string(2))
		var out := []
		for id in totals:
			out.append([id, totals[id]])
		_item_cost_cache[note] = out
	return _item_cost_cache[note]

## Window_SkillList.drawSkillItemCost（Cost Style 2、格式 ×%1、字号 20）：物品排在 TP、MP、HP 右边（包在 drawTpCost 外）。技能列表和战斗列表共用
static func item_cost_rows(skill: Dictionary) -> Array:
	var out := []
	var costs := skill_item_costs(skill)
	for i in range(costs.size() - 1, -1, -1):
		out.append({"text": "×" + str(costs[i][1]), "icon": int(XDB.rec("Items", int(costs[i][0])).get("iconIndex", 0)), "size": 20})
	return out

## Game_Actor.canPaySkillItemCost：队伍持有数不少于费用；敌人不看物品（Game_BattlerBase 恒真）
func can_pay_items(a: XBattler, skill: Dictionary) -> bool:
	if not a.is_actor() or is_item(skill) or XTianqiTrumpet.free_all(a):  # 天启篇号卷六号：第 1 回合不看物品
		return true
	for c in skill_item_costs(skill):
		if state.item_count(int(c[0])) < int(c[1]):
			return false
	return true

## Game_Actor.paySkillItemCost：$gameParty.loseItem（敌人不扣）
func pay_items(a: XBattler, skill: Dictionary) -> void:
	if not a.is_actor() or is_item(skill) or XTianqiTrumpet.free_all(a):  # 天启篇号卷六号：第 1 回合不扣物品
		return
	for c in skill_item_costs(skill):
		state.gain_item(int(c[0]), -int(c[1]))

## YEP_SkillCore skillHpCost：⌊基础＋最大HP×比例⌋、不低于 0；再过熟练度公式（XSkillMastery.cost，正式西游都原样、费用为正时至少 1）。
## 异化空壳在战斗中按开场参照生命上限算（Adv:126），见 XAlienBattle.hp_cost_mhp
static func skill_hp_cost(a: XBattler, skill: Dictionary) -> int:
	if is_item(skill):
		return 0
	var nc := note_costs(skill)
	if not nc.has("hpCost") and not nc.has("hpCostPer"):
		return 0
	if XTianqiSkills.hp_free(a, skill) or XTianqiTrumpet.free_all(a):  # 天启篇技能重构：心法免生命消耗（晴明两仪四象②）；号卷六号第 1 回合
		return 0
	var cost := maxi(0, floori(float(nc.get("hpCost", 0)) + XAlienBattle.hp_cost_mhp(a) * float(nc.get("hpCostPer", 0.0))))
	cost = XTianqiRelicFx.hp_cost(a, skill, cost)  # T1022 阴阳扇·武道
	return XTianqiFamineAlien.hp_cost(a, XTianqiSkillPeak.hp_cost(a, skill, XSkillMastery.cost(a, skill, "hp", cost)))  # YEP_SkillMasteryLevels skillHpCost 包装；天启篇饥荒线化形枯竭者再提高

## canPaySkillHpCost：费用为 0 能付，否则生命要大于费用；异化空壳／嫁祸／连命另看护盾、保护者、生命池（Adv:127）
static func can_pay_hp(a: XBattler, skill: Dictionary) -> bool:
	var cost := skill_hp_cost(a, skill)
	var alien = XAlienBattle.can_pay_hp(a, cost)
	if alien != null:
		return alien
	return cost <= 0 or a.hp > cost

## 最大 MP 比例部分占整笔 MP 的份额（installSkillCostRuntime C.percentShare）
static func percent_share(a: XBattler, skill: Dictionary) -> float:
	var cskill := XRaven.cost_skill(a, skill)
	var nc := note_costs(cskill)
	var per := float(nc.get("mpCostPer", 0.0))
	if per <= 0.0:
		return 0.0
	var pct := a.mmp * per
	var flat := maxf(0.0, float(nc.get("mpCost", cskill.get("mpCost", 0))))
	return pct / (pct + flat) if pct > 0.0 else 0.0

## installSkillCostRuntime 第 5 节：最大 MP 比例部分的合计减耗下限 −100%（挑战加耗最多 ×2）
const PERCENT_FLOOR := -100.0

## 实扣与显示共用的费用（Game_Actor.skillMpCost／skillTpCost 全链）。
## installSkillCostRuntime 最后安装、在最外层：角色的技能带最大 MP 比例且合计减耗低于 −100% 时，按原减耗与按下限各算一次，
## 再按比例部分的份额合成（固定部分、TP 不变）。
## panel：异化缄默的面板费用（A.panelMpCost：mcr 记 1、不按缄默归零）
func skill_cost(a: XBattler, skill: Dictionary, panel := false) -> Dictionary:
	return XTianqiEnemyLine.cost(a, skill, XTianqiFamineAlien.cost(self, a, skill, _skill_cost_floor(a, skill, panel), panel))  # 天启篇饥荒线异化：枯竭者让我方消耗提高（最外层）；T993：启封敌人改招的消耗


func _skill_cost_floor(a: XBattler, skill: Dictionary, panel: bool) -> Dictionary:
	var cost := _skill_cost(a, skill, panel, 0.0)
	if panel or not (a is XActor) or is_item(skill):
		return cost
	var share := percent_share(a, skill)
	var r := consume_reduce(a, skill)
	if XRaven.capped_mp_reduce(a, skill, a.mcr, r) != r:
		return cost  # T775（R2）：西游档渡鸦专属主动技综合加耗已按 ×2.0 封顶，不再重复套 PERCENT_FLOOR
	if share <= 0.0 or r >= PERCENT_FLOOR:
		return cost
	var floored := _skill_cost(a, skill, panel, PERCENT_FLOOR - r)
	cost.mp = maxi(0, floori(floored.mp + (cost.mp - floored.mp) * (1.0 - share)))
	return cost

## dsPassiveSkill 减耗：指定技能＋类型（1 战技、2 魔法）＋全体，相加后封顶 100（只算角色）
static func consume_reduce(a: XBattler, skill: Dictionary, shift := 0.0) -> float:
	if not (a is XActor):
		return 0.0
	var cache: Dictionary = a.passive_cache().get("consumeReduce", {})
	var reduce := float(cache.get("bySkill", {}).get(int(skill.get("id", 0)), 0))
	var stype := int(skill.get("stypeId", 0))
	if stype in [1, 2]:
		reduce += float(cache.get("byType", {}).get("Zj" if stype == 1 else "Mf", 0))
	reduce += float(cache.get("all", 0)) + shift
	return minf(reduce, 100.0)

## shift：加到全体减耗上的量（下限那一遍用）
func _skill_cost(a: XBattler, skill: Dictionary, panel: bool, shift: float) -> Dictionary:
	if is_item(skill):
		return {"mp": 0, "tp": 0}
	var cskill := XRaven.cost_skill(a, skill)
	var nc := note_costs(cskill)
	# YEP skillMpCost：(基础＋最大MP×比例)×mcr 向下取整、不低于 0；skillTpCost：基础＋最大TP×比例 向下取整
	var mp := float(nc.get("mpCost", cskill.get("mpCost", 0))) + a.mmp * (float(nc.get("mpCostPer", 0.0)) + XTianqiWeakC2B.mp_shift(self, a, skill, float(nc.get("mpCostPer", 0.0))))  # 弱者专属词条 孙悟空（T883）：小元气弹耗蓝
	if skill.has("mpCostCurrentRate"):
		mp = floorf(a.mp * float(skill.mpCostCurrentRate))  # YEP <Custom MP Cost>（奈叶大招 5703～5709）：eval 把 cost 改写成 ⌊当前MP×比例⌋，再 ×mcr
	var tp := float(nc.get("tpCost", skill.get("tpCost", 0))) + a.max_tp() * float(nc.get("tpCostPer", 0.0))
	var cost := {"mp": maxi(0, floori(mp * (1.0 if panel else a.mcr))), "tp": maxi(0, floori(tp))}
	cost = {"mp": XSkillMastery.cost(a, skill, "mp", int(cost.mp)), "tp": XSkillMastery.cost(a, skill, "tp", int(cost.tp))}  # YEP_SkillMasteryLevels skillMpCost／TpCost 包装
	if a is XActor:
		var reduce := consume_reduce(a, skill, shift)
		var mp_reduce := reduce if panel else XRaven.capped_mp_reduce(a, skill, a.mcr, reduce)
		cost.mp = floori(cost.mp * (1.0 - mp_reduce / 100.0))
		cost.tp = floori(cost.tp * (1.0 - reduce / 100.0))
	cost = {"mp": XMira.cost(a, skill, int(cost.mp)), "tp": XMira.cost(a, skill, int(cost.tp))}  # 米拉禁忌 skillMpCost／skillTpCost 包装：主动技 ×0.75
	cost.tp = XSukuna.tp_cost(a, skill, int(cost.tp))  # 宿傩 skillTpCost 包装：领域中解／捌减半（种族包装在外）
	cost.mp = XGojo.mp_cost(a, skill, int(cost.mp))  # 天启篇五条悟六眼：苍、赫交替不耗魔法
	if not panel and XAlienBattle.silence_skill(a, skill):
		cost.mp = 0  # 异化缄默 skillMpCost 包装（Adv:132）：选定技能不花 MP，改锁生命上限
	var guyu := XGuyu.mp_cost(a, skill, 1.0 if panel else a.mcr, consume_reduce(a, skill, shift))
	if guyu >= 0:
		cost.mp = guyu  # 谷雨 skillMpCost 包装（米拉、异化之外，种族之内）：五个主动技按最大 MP 比例
	cost.mp = XXuanBattle.mp_cost(a, skill, int(cost.mp))  # 璇 skillMpCost 包装：专属技能按 MP 上限百分比
	cost.mp = XTusu.mp_cost(a, skill, int(cost.mp))  # 屠苏 skillMpCost 包装（谷雨之外、种族之内）：专属技能按比例、噬主费用、书相省蓝
	cost = XTianqiSkillPeak.cost(a, skill, cost)  # 天启篇技能等级：治疗、复活、功能招省消耗（T884）
	cost = XTianqiQiyinEffects.cost(a, skill, cost)  # 天启篇七印装备：黑印 2 件少耗、天平翻倍、默印 5 件免耗
	cost = XTianqiAffixBattle.cost(a, skill, cost)  # 天启篇词条「技能消耗」（全身最多 −50%）
	cost = XTianqiTrumpet.cost(a, skill, cost)  # 天启篇号卷六号：第 1 回合技能不花消耗
	cost = {"mp": XRaceBattle.cost(a, int(cost.mp)), "tp": XRaceBattle.cost(a, int(cost.tp))}
	return XTianqiRelicFx.cost(self, a, skill, cost)  # T1028 狂龙、代理死神战斗许可证：别的减耗都算完再减

## paySkillHpCost：直接减生命（_hp -= 费用，不走伤害）；异化连命扣池、嫁祸扣保护者、空壳扣护盾（Adv:128）
func pay_hp(u: XBattler, skill: Dictionary) -> void:
	var cost := skill_hp_cost(u, skill)
	if not XAlienBattle.pay_hp(self, u, cost):
		var was := u.hp
		u.hp -= cost
		XTianqiRelicFx.paid_hp(u, skill, was - u.hp)  # T1022 碎音冷瑶

## T1018：自动战斗往后排几动时问「TP 攒满、冷却好了能不能放」，只在 XTianqiAutoPlan 问的那一下开
var plan_full := false
## T1018：自动战斗最近几回合的 TP 进出和敌人总血 {XActor: {turn, tp, net, foe_sum, leak, drop}}
var auto_seen := {}

func can_use(a: XBattler, skill: Dictionary) -> bool:
	if skill.is_empty():
		return false
	var occ := int(skill.get("occasion", 0))
	if occ != 0 and occ != 1:
		return false
	if XImportedBalance.is_disabled_actor(a):  # installImportedBalanceRuntime：禁用的导入角色 canUse 全否
		return false
	if is_item(skill):
		return a.is_actor() and state.items.get(int(skill.id), 0) > 0
	if XTianqiQiyinEffects.silenced(self, a) and not a.is_attack(skill) and int(skill.id) != GUARD_SKILL:
		return false  # 天启篇默印 5 件：沉默中只能普攻、防御、用物品
	# 云裳九曲回针 meetsSkillConditions：醒着的针眼每回合一次不看冷却（原版临时把冷却设 0 再判，预热照判）
	if (a.cooldown_left(int(skill.id)) if not XYunshang.eye_bypass(a, skill) else ceili(float(a.warmups.get(int(skill.id), 0)))) > 0 and not plan_full and not XTianqiWeakC2B.no_cooldown(self, a, skill):  # T883：孙悟空有队友在时元气弹不看冷却（独自一人时留下的当回合作废）
		return false
	if XTianqiRelicFx.shift_done(self, skill):  # T1028 移时：每回合 1 次
		return false
	if XTianqiAbyssWeapons.blocks(self, a, skill):  # T932 默风再动那次不能放天技
		return false
	if not XCat.legal(self, a, skill):  # 小猫剑圣的剑技／试炼条件、178 没持剑不能用物理技能
		return false
	if not XTusuXuan.meets(a, skill):  # 屠苏／璇 bindGrowth meetsSkillConditions：没解锁的专属技能、归形
		return false
	if not XHeartsteel.meets(a, skill):  # 心钢 meetsSkillConditions 包装：巨人吞噬要穿着对应的一件、在战斗里、蓄力满
		return false
	if not XXuanBattle.meets(a, skill):  # 璇 meetsSkillConditions 包装：寄星、列星看绑定，星谱战斗外
		return false
	if not XTusu.meets(a, skill):  # 屠苏 meetsSkillConditions：易武／化武／支援／武装技能看武相，武具态只有防御
		return false
	if a.is_actor() and int(skill.stypeId) > 0:
		if not a.traits_set(XBattler.TRAIT_STYPE_ADD).has(int(skill.stypeId)):
			return false
		# 异化缄默 isSkillTypeSealed 包装：选定技能不受魔法沉默封印
		if a.traits_set(XBattler.TRAIT_STYPE_SEAL).has(int(skill.stypeId)) and not XAlienBattle.silence_bypass(a, skill) and not XToji.switch_unsealed(a, skill):  # 甚尔：切换技能不受战技类别封印
			return false
	if a.traits_set(XBattler.TRAIT_SKILL_SEAL).has(int(skill.id)):
		return false
	if not XTianqiSkills.meets(a, skill):  # 天启篇技能重构：点数不够不能放（白起断天休要 3 点杀气）
		return false
	if XTianqiWeakB1C.blocks(self, a, skill):  # 弱者专属词条 白起「长平先赊刀」（T857）：债没还清不能放断天休
		return false
	if XTianqiWeakB3B.blocks(self, a, skill):  # 弱者专属词条 齐格鲁德「逆鳞」（T911）：上回合挨过打，不能主动放愤怒连击
		return false
	if XTianqiWeakC2B.blocks(self, a, skill):  # 弱者专属词条 孙悟空（T883）：元气不够一颗小的
		return false
	if not XTianqiQiyinRule.can_use(self, a, skill):  # 七印祭坛：寂静双数回合、限时用满时只能普攻、防御、用物品
		return false
	if XTianqiRunewordSigs.blocks_use(self, a, skill):  # T680（2N 捆仙绳）：每场限 1 次（西游档恒 false）
		return false
	if XAlienBattle.sealed(self, a, skill):  # 异化蚀术 isSkillSealed 包装：被封印的技能
		return false
	if not wtype_ok(a, skill):
		return false
	if not XSkillProgression.unlocked(a, int(skill.id)):  # 渡鸦／米拉 meetsSkillConditions 包装：没解锁的专属技能不能用
		return false
	if not XGarou.meets(a, skill):  # 饿狼 meetsSkillConditions：未到形态、追击不能用，认真一拳要琦玉模式
		return false
	if not XLiuying.meets(a, skill):  # 流萤 meetsSkillConditions：完全燃烧按自然回合冷却
		return false
	if not XYomiJingliu.meets(a, skill):  # 黄泉 meetsSkillConditions：残梦不满 9 不能用 10174
		return false
	if not XYunshang.meets(a, skill, self):  # 云裳 meetsSkillConditions：没解锁、敕衣点神要有人穿天衣、收针要有人觉醒
		return false
	if not XToji.meets(a, skill):  # 甚尔 meetsSkillConditions：主技能只能用当前形态、切换技能要可切且不是当前形态
		return false
	if not XSukuna.meets(a, skill, self):  # 宿傩 meetsSkillConditions：解锁、领域冷却、神灶要蓄力目标、神灶：开要准备层
		return false
	if not XGojo.meets(a, skill):  # 天启篇五条悟：茈要两种印、形状对；领域开着不能再展开
		return false
	if not XTianqiReid.meets(a, skill):  # 天启篇轮回者·里德（T915）：定、转同一回合各一次
		return false
	if not XTianqiFukong.meets(a, skill):  # 天启篇芙空／咩咩子（T647）：逆喷射突袭需龙气≥1
		return false
	if not XMira.meets(a, skill):  # 米拉 meetsSkillConditions：人形／黑龙技按形态、解放的进阶与等级、劫焰不能单放
		return false
	if not XGuyu.meets(a, skill):  # 谷雨 meetsSkillConditions：五个主动技只有谷雨能用、要解锁，花期／终结／花荫／转移看战斗内状态
		return false
	if XAlienBattle.blocks_skill(a, skill):  # 异化逆祷 meetsSkillConditions：模板外的伤害技能不能用
		return false
	if XAlienBattle.blocks_borrowed(state, a, skill):  # 异化百相、无面 meetsSkillConditions：被替换的、没选中的仿形、来源不会了的借来技能
		return false
	if not can_pay_items(a, skill):  # YEP_X_SkillCostItems canPaySkillCost：物品不够不能用
		return false
	var free := XTianqiTrumpet.free_all(a)  # 天启篇号卷六号：第 1 回合噬主代付、HP 费用都不看（缄默锁上限按面板 MP 算，MP 已是 0）
	var tusu_pay = null if free else XTusu.can_pay(a, skill, float(skill_cost(a, skill).tp))  # 屠苏噬主 canPaySkillCost 包装：屠苏或持武者付得起
	if tusu_pay != null:
		return bool(tusu_pay)
	if XAlienBattle.silence_blocks(self, a, skill):  # 异化缄默 canPaySkillCost：生命上限锁不下了
		return false
	if not free and not can_pay_hp(a, skill):  # YEP_SkillCore canPaySkillCost：先看 HP 费用（号卷六号第 1 回合不看：异化空壳／嫁祸／连命零费也严格比较，会把免费的挡住）
		return false
	var ex := XTianqiWeakAffix.extra_cost_of(self, a, skill)  # 天启篇弱者专属词条额外费用（T858）：没有＝{}，西游档恒 {}
	if not ex.is_empty():
		return XTianqiWeakAffix.extra_can_use(ex, can_pay_mp_tp(a, skill), a.tp >= skill_cost(a, skill).tp)
	return can_pay_mp_tp(a, skill)

func can_pay_mp_tp(a: XBattler, skill: Dictionary) -> bool:
	var c := skill_cost(a, skill)
	var mp = XAlienBattle.glutton_mp(a)  # 异化饕餮 canPaySkillCost：MP 费用看饥饿储备
	return (a.mp if mp == null else float(mp)) >= c.mp and (a.tp >= c.tp or (plan_full and c.tp <= a.max_tp()))

## Game_Actor.isSkillWtypeOk：技能没有武器类型要求，或装着其中一种（敌人恒真）。
## isWtypeEquipped 经 dsPassiveSkill 改写：被动 <SkETypeAll: t> 装着任一列出类型的武器时全部类型都算装着；
## <SkEquipType: t> 有值时只认该类型（正式数据未用）；否则看身上武器的类型。
static func wtype_ok(a: XBattler, skill: Dictionary) -> bool:
	if not a is XActor:
		return true
	var need := [int(skill.get("requiredWtypeId1", 0)), int(skill.get("requiredWtypeId2", 0))]
	if need == [0, 0]:
		return true
	return (need[0] > 0 and wtype_equipped(a, need[0])) or (need[1] > 0 and wtype_equipped(a, need[1]))


static func wtype_equipped(a: XActor, wtype: int) -> bool:
	var weapons := []
	for e in a.equip_list():
		if str(e.get("kind", "")) == "weapon" or e.has("wtypeId"):
			weapons.append(int(e.get("wtypeId", 0)))
	var all_types := []
	var only := 0
	for o in a.equip_list() + a.skills() + a.states():
		var meta: Dictionary = o.get("meta", {})
		if meta.has("SkETypeAll") and str(meta.SkETypeAll).strip_edges().is_valid_int():
			all_types.append(int(str(meta.SkETypeAll).strip_edges()))
		if meta.has("SkEquipType") and str(meta.SkEquipType).strip_edges().is_valid_int() and int(str(meta.SkEquipType).strip_edges()) != 0:
			only = int(str(meta.SkEquipType).strip_edges())
	if all_types.any(func(t): return weapons.has(t)):
		return true
	if only != 0:
		return only == wtype
	return weapons.has(wtype)


## 角色的可用主动技能（隐藏的被动不列出）
func usable_skills(a: XActor) -> Array:
	XActor.read_begin()  # 只读窗口缓存（O-348）：逐个技能判能不能用都是只读
	var out := battle_skills(a).filter(func(s): return can_use(a, s))
	XActor.read_end()
	return out

## 技能列表里显示的全部主动技能（含冷却中/魔法不足的，画面上显示为灰色）
func battle_skills(a: XActor) -> Array:
	var out := []
	for s in a.skills():
		if int(s.id) > GUARD_SKILL and int(s.stypeId) != 4 and not s.get("meta", {}).has("Hide in Battle") and XSukuna.listed(a, s) and XToji.listed(a, s) and XGojo.listed(a, s) and XTianqiReid.listed(a, s) and XTianqiOldSkills.listed(a, s):
			out.append(s)
	out.append_array(XTianqiSkills.battle_extra(a))  # 天启篇技能重构：专属物给的战斗招（诸葛命星：五行移位）
	out.append_array(XTianqiQiyinEffects.battle_skills(a))  # 天启篇默印 5 件：附带技能「万籁俱寂」
	out.append_array(XTianqiRunewordSigs.battle_skills(a))  # T680（2N 捆仙绳）：附带技能「捆仙绳」（西游档为空）
	if XTianqiWeakAffix.on(state):  # 弱者专属词条卡 1C（T857）：此刻换了形态的招（十三娘满层独穹单体、白起赊刀）
		out = out.map(func(s): return XTianqiWeakB5A.view(self, a, XTianqiWeakB1C.view(self, a, s)))  # 卡 5A（T885）：花木兰怒战随兵器
	return out

## 战斗中可用的物品（MV Window_BattleItem：场合为「总是」或「战斗中」且持有）
func battle_items() -> Array:
	var out := []
	for id in state.items.keys():
		var rec := XDB.rec("Items", int(id))
		if not rec.is_empty() and int(state.items[id]) > 0 and [0, 1].has(int(rec.get("occasion", 3))):
			out.append(rec)
	out.sort_custom(func(x, y): return int(x.id) < int(y.id))
	return out


# ---- 目标 ----
## confusable：行动者非强制的正式行动（execute 传 not forcing），带混乱类状态（restriction 1～3）时目标改走 XConfusion
func targets_for(a: XBattler, skill: Dictionary, chosen: XBattler = null, confusable := false) -> Array:
	# 异化 makeTargets 包装：逆祷原 scope 3～6 改随机友方 n 个，恶愿去掉自己
	var n := XAlienBattle.prayer_random_count(skill)
	if n > 0:
		var friends := XTianqiBrand.filter_team(self, a, actors) if a.is_actor() else enemies  # T902：随机挑队友，烙印不合群的跳过
		var out := []
		for i in range(n):
			if not alive(friends).is_empty():
				out.append(_random_target(alive(friends)))
		XYunshang.set_primary(a, out)
		return out
	var tusu_list = XTusu.targets(self, a, skill, chosen)  # 屠苏 makeTargets 包装：自己的和鸣、锁定给持武者，金汤滤掉形态中的本体
	var list := XAlienBattle.filter_targets(a, skill, XYunshang.targets(self, a, skill, (XConfusion.targets(self, a, skill) if confusable and XConfusion.confused(a) and not XTianqiMiemiezi.keeps_own_target(a, skill) else _targets_for(a, skill, chosen)) if tusu_list == null else tusu_list, chosen))  # 云裳云丝展幅、千军入袖收袖 makeTargets 包装在异化之内
	list = XBinding.filter_targets(self, a, skill, list)  # 绑定 makeTargets 包装：敌方对敌技能滤掉形态中的本体
	list = XXuanBattle.extend_targets(a, skill, list)  # 璇 makeTargets 包装：列星期间回光、璃壁加受益者，棱光多打几遍
	list = XTianqiBrand.filter_group(self, a, skill, list)  # 天启篇烙印不合群：队友放的全体友方落不到过 55% 的人身上
	# 天启篇弱者专属词条：下面三层约束这一次生效（不管目标列表改没改，T018 起不再比列表）专属引导就让步
	guide_layers_changed = XTianqiHorsemen.taunting(self, a, list) or XTianqiPlagueAlien.taunting(self, a, skill, list) \
		or XTianqiRewards.taunter(self, a, list) != null
	list = XTianqiHorsemen.filter_targets(self, a, list)  # 天启四骑士：混子嘲讽在时只能打混子
	list = XTianqiPlagueAlien.filter_targets(self, a, skill, list)  # 天启篇瘟疫线异化：挑衅者在时我方单体只能打它
	list = XTianqiRewards.filter_targets(self, a, list, skill)  # 天启篇奖励：混子之盾开场嘲讽
	XYunshang.set_primary(a, list)  # 云裳 startAction 包装：_yunPrimary＝第一个目标
	return list


## 天启篇弱者专属词条：最近一次 targets_for 里四骑士嘲讽、瘟疫挑衅、混子之盾三层约束生效没有（生效即让步，T018）
var guide_layers_changed := false

## execute 的选目标：targets_for 之后接专属引导（排在三层约束之后、定主目标之前）
func _guided_targets(u: XBattler, skill: Dictionary, chosen: XBattler, forcing: bool) -> Array:
	var list := targets_for(u, skill, chosen, not forcing)
	list = XTianqiWeakAffix.guide_targets(self, u, skill, list, guide_layers_changed, forcing)
	XTianqiBrand.note_hit(self, u, list)  # 天启篇烙印出头鸟：记这一回合打过敌人
	return list


func _targets_for(a: XBattler, skill: Dictionary, chosen: XBattler = null) -> Array:
	var foes := enemies if a.is_actor() else actors
	var friends := actors if a.is_actor() else enemies
	var custom := target_eval(skill)
	if not custom.is_empty():
		return _eval_targets(custom, foes, XTianqiBrand.filter_team(self, a, friends) if custom.has("wounded") else friends)  # T902：自动挑伤员，烙印不合群的跳过
	var scope := int(skill.get("scope", 1))
	match scope:
		1:
			if chosen and chosen.is_alive() and foes.has(chosen):
				return [chosen]
			return [_random_target(alive(foes), a, skill)] if not alive(foes).is_empty() else []
		2:
			return alive(foes)
		3, 4, 5, 6:
			var out := []
			for i in range(scope - 2):
				var pool := alive(foes)
				if skill.has(XTianqiEnemyLine.NO_REPEAT):  # T993
					pool = pool.filter(func(b): return not out.has(b))
				if not pool.is_empty():
					out.append(_random_target(pool, a, skill))
			return out
		7:
			if chosen and chosen.is_alive() and friends.has(chosen):
				return [chosen]
			var low := alive(XTianqiBrand.filter_team(self, a, friends))  # T902：没点名（或点的人倒下了）由代码挑，烙印不合群的跳过
			low.sort_custom(func(x, y): return x.hp_rate() < y.hp_rate())
			return low.slice(0, 1)
		8:
			# 树顶借来的守关招只给古树自己加增益，避免疗伤或抬高已出现的冻枝血量。
			if int(skill.get("id", 0)) in [6070, 6071, 6104, 6106, 8111] and XXmasTrial.is_top_boss(a):
				return [a]
			if _lotus_all(skill):
				return friends.duplicate()  # 说明「回复所有队友（包括死亡）」
			return alive(friends)
		9:
			if chosen and chosen.is_dead() and friends.has(chosen):
				return [chosen]
			return friends.filter(func(b): return b.is_dead()).slice(0, 1)
		10:
			return friends.filter(func(b): return b.is_dead())
		11:
			return [a]
	return []

## YEP_TargetCore <Custom Target Eval> 的写法（备注原文，不跑 JS）：全库 46 个技能三种（多于 2 个取 2：36，多于 3 个取 2：9，回春术 1），见 _eval_targets。
## {"more": n}＝随机写法，{"wounded": true}＝回春术 1172；没有这段备注或写法认不出返回 {}（照 scope）
static var _target_eval_cache := {}
static func target_eval(skill: Dictionary) -> Dictionary:
	var note := str(skill.get("note", ""))
	if note.findn("<Custom Target Eval>") < 0:
		return {}
	if not _target_eval_cache.has(note):
		var out := {}
		var body := RegEx.create_from_string("(?is)<Custom Target Eval>(.*?)</Custom Target Eval>").search(note)
		var code := body.get_string(1) if body != null else ""
		var more := RegEx.create_from_string("foes\\.aliveMembers\\(\\)\\.length>(\\d+)").search(code)
		if more != null and "tlist.sort" in code:
			out = {"more": int(more.get_string(1))}
		elif "user.friendsUnit().aliveMembers()" in code and "tlist.sort" in code:
			out = {"wounded": true}
		else:
			push_warning("认不出的 Custom Target Eval：技能 %s" % str(skill.get("id", "?")))
		_target_eval_cache[note] = out
	return _target_eval_cache[note]


## YEP_TargetCore makeEvalTargets。不走 repeatTargets，这些技能 repeats 也都是 1。参照 target_eval
## 随机写法：活着的敌人多于 n 个（36 个技能 n＝2、9 个 n＝3）时打乱取前两个，否则全打。
## 回春术：受伤的友方，缺血比目前最多的还多就排最前、否则排最后，留前三个，不足三个用第一个补，再打乱；没人受伤时原版是三个 undefined，
## 后面什么也不发生（只付了消耗，参照 heal.none.run）。
func _eval_targets(custom: Dictionary, foes: Array, friends: Array) -> Array:
	if custom.has("more"):
		var list := alive(foes)
		return _v8_shuffle(list).slice(0, 2) if list.size() > int(custom.more) else list
	var hurt := []
	var most := 0.0
	for m in alive(friends):
		var lost: float = m.mhp - m.hp
		if lost > 0.0:
			if lost > most and not hurt.is_empty():
				hurt.insert(0, m)
			else:
				hurt.append(m)
			most = maxf(most, lost)
	if hurt.is_empty():
		return []
	hurt = hurt.slice(0, 3)
	while hurt.size() < 3:
		hurt.append(hurt[0])
	return _v8_shuffle(hurt)


## list.sort(function(){return Math.random()-0.5})：每比一次取一个随机数，次数和结果都跟比较结果走。
## 对照 target_eval 夹具（node 探针，1～8 人 × 15 条磁带）按经验定：不足 8 个＝从第二个起逐个二分插入（pivot 与中点比，小于 0 取左）；
## 8 个以上（夹具只到 8）＝V8 TimSort 的先找开头连续段（降序翻转）再二分插入。两段各自逐例吻合；为什么 8 个换了写法没查清，队伍上限 4 人，实际只用到前一段
func _v8_shuffle(source: Array) -> Array:
	var a := source.duplicate()
	var n := a.size()
	if n < 2:
		return a
	var order := func() -> float: return _float("target_eval") - 0.5
	var run := 1
	if n >= 8:
		run = 2
		var descending: bool = order.call() < 0.0
		while run < n:
			var o: float = order.call()
			if (o >= 0.0) if descending else (o < 0.0):
				break
			run += 1
		if descending:
			var head := a.slice(0, run)
			head.reverse()
			for i in run:
				a[i] = head[i]
	for start in range(run, n):
		var pivot = a[start]
		var left := 0
		var right := start
		while left < right:
			var mid := left + ((right - left) >> 1)
			if order.call() < 0.0:
				right = mid
			else:
				left = mid + 1
		for i in range(start, left, -1):
			a[i] = a[i - 1]
		a[left] = pivot
	return a


## MV：按目标的 tgr（受击率）加权随机
## user：选目标的行动者（敌人挑我方时天启篇烙印改权重：外人项、出头鸟；不给＝原样）
## skill：这次行动的招（天启篇六维 T277：六维 AI 决定的这一招按战商改各目标权重，仍只掷一次）
func _random_target(list: Array, user: XBattler = null, skill: Dictionary = {}) -> XBattler:
	var w := []
	for b in list:
		w.append(b.tgr * (XTianqiBrand.aggro_mult(self, user, b) if user != null else 1.0) * XTianqiRunewordSigs.target_weight_mult(self, user, b, skill))  # T680（2N 无色无相）：敌方单体权重 ×0.1
	if user != null and not skill.is_empty():
		w = XTianqiEnemyAI.target_weights(self, user, list, w, skill)
	var total := 0.0
	for x in w:
		total += x
	var r := _float("target") * total
	for i in list.size():
		r -= w[i]
		if r <= 0.0:
			return XBinding.retarget(self, list[i])  # 绑定 randomTarget 包装：敌方行动中抽到形态中的本体就换人
	return XBinding.retarget(self, list[0])


# ---- 敌人 AI（MV Game_Enemy.selectAllActions）----
## 没有可用行动（行动列表空，如木桩；或条件、canUse 全不满足）返回 {}：Game_Enemy.makeActions 不设行动，这一轮不行动（参照 attack_query_probe skip 组）。
func enemy_action(e: XEnemy) -> Dictionary:
	var list: Array = XTianqiEnemyLine.actions(e).filter(func(act): return _meets(e, act) and can_use(e, XDB.foe_skill(int(act.skillId))))
	if list.is_empty():
		return {}
	var rmax := 0
	for act in list:
		rmax = maxi(rmax, int(act.rating))
	var zero := rmax - 3
	list = list.filter(func(act): return int(act.rating) > zero)
	var sum := 0
	for act in list:
		sum += int(act.rating) - zero
	var r := _int(0, sum - 1, "enemy_action")
	for act in list:
		r -= int(act.rating) - zero
		if r < 0:
			return XDB.foe_skill(int(act.skillId))
	return XDB.foe_skill(int(list[0].skillId))

func _meets(e: XEnemy, act: Dictionary) -> bool:
	var p1 := float(act.conditionParam1)
	var p2 := float(act.conditionParam2)
	match int(act.conditionType):
		1:
			var n := turn
			return n == int(p1) if p2 == 0 else (n > 0 and n >= p1 and int(n - p1) % int(p2) == 0)
		2:
			return e.hp_rate() >= p1 and e.hp_rate() <= p2
		3:
			return e.mp / maxf(e.mmp, 1.0) >= p1 and e.mp / maxf(e.mmp, 1.0) <= p2
		4:
			return e.is_state_affected(int(p1))
		5:
			return actors.any(func(a): return a.level >= p1)
		6:
			return state.switch(int(p1))
	return true


## 自动战斗（挂机或自动按钮）一次行动，照正式版 Game_Actor.makeAction 链：
## 智能AI开着（默认）——技能顺序表排了且能用就照表（XdRs_HangUp makeAction），否则 XSmartAI 选；没有可选的退回普通攻击。
## 智能AI关着——照表，否则普通攻击（XdRs_HangUp 的 makeAction 不再走 MV 原生评估）。
func auto_battle_action(a: XActor) -> Array:
	if heartsteel_hangup:
		var hs := XHangUpHeartsteel.decide_actor_action(self, a)
		if not hs.is_empty():
			return hs
	var guyu := XGuyu.auto_action(self, a)  # 谷雨 makeAutoBattleActions 包装（云裳之外：modules.json 谷雨第 37、云裳第 30）：固定判断压过挂机与智能 AI
	if not guyu.is_empty():
		return guyu
	var r := XTusu.auto(self, a, XXuanBattle.auto_action(self, a, tq_attack_swap(a, _auto_battle_action(a))))  # T654：天启篇智能 AI 关着、攻击指令用不了时换招  # 璇 makeAutoBattleActions 包装（屠苏之内）：附身自律时防御，本体救人、寄星；屠苏 makeAutoBattleActions 包装：屠苏自己按规则易武／支援／化武，持武者比武装技能
	XYunshang.auto_battle(self, a)  # 云裳 makeAutoBattleActions 包装（原选择之后）：免费赠行、放行、六衡裁身、收袖
	return r


## T654（Kyo 12-01 事项 125「要，补这条规则」）：天启篇存档、智能 AI 关着的自动战斗（挂机、自动按钮）本来要出「攻击」指令——
## 技能顺序表没排、表里排的是 1 号、表里的招用不了退回、小魔炮挂机退回——而攻击指令此刻因冷却／预热用不了时换招：
## 一、借智能 AI 代选这一下（XSmartAI.choose，allow_items＝false：候选里不放背包消耗品，不替没开智能 AI 的玩家吃药）；
## 二、选不出技能就防御；三、防御也用不了才照原版硬出攻击。
## 只认冷却／预热（小A 核 P2-2 收窄回 Kyo 原话「冷却中」）：TP／MP 不够、武器类型不符、技能类型没有或被封、沉默等别的原因照原版不换。
## 不换的情况（原样返回）：混乱类状态（restriction 1～3，照原版混乱流程，P2-1）、屠苏武具态（屠苏包装另管）、禁用的导入角色、
## 攻击能用、智能 AI 开着、手动、西游档。全体角色通用（看此刻的攻击指令：甚尔各形态主技能、宿傩、<Replace Attack> 装备／状态／技能等）。
## 回退：TQ_AUTO_ATTACK_SWAP = false（照原版：角色行动不查冷却，冷却中照放）
static var TQ_AUTO_ATTACK_SWAP := true


func tq_attack_swap(a: XActor, r: Array) -> Array:
	if not TQ_AUTO_ATTACK_SWAP or r.is_empty() or not (r[0] is Dictionary) or not XTianqi.active(state) or XConfig.smart_ai():
		return r
	var sk: Dictionary = r[0]
	if not a.is_attack(sk) or can_use(a, sk) or not tq_attack_cooling(a, sk):
		return r
	if XConfusion.confused(a) or XTusu.bound_tusu(a) or XImportedBalance.is_disabled_actor(a):
		return r
	var pick := XSmartAI.choose(self, a, false, false)
	if pick.has("skill") and not is_item(pick.skill) and can_use(a, pick.skill):
		return [pick.skill, pick.get("target")]
	var grd := XDB.rec("Skills", GUARD_SKILL)
	if can_use(a, grd):
		return [grd, null]
	return r


## 攻击指令这一下是不是卡在冷却／预热上（同 can_use 那一问：云裳针眼不看冷却时照判预热）
func tq_attack_cooling(a: XActor, sk: Dictionary) -> bool:
	var id := int(sk.get("id", 0))
	return (a.cooldown_left(id) if not XYunshang.eye_bypass(a, sk) else ceili(float(a.warmups.get(id, 0)))) > 0


func _auto_battle_action(a: XActor) -> Array:
	# 异化饕餮 makeAction 包装（Adv:138-142）：原生挂机选技比的是实际 MP（恒 0），饕餮改按手动输入的合法性（canUse 读饥饿储备）
	if XAlienBattle.devours(a):
		var id := int(XHangUpAuto.data(state, "ActSkill").get(a.display_name() + XHangUpAuto.three(turn), 0))
		if id > 2 and a.skills().any(func(x): return int(x.id) == id) and can_use(a, XDB.rec("Skills", id)):
			return [XDB.rec("Skills", id), null]
	# 智能AI开着、表里预定小魔炮（只开六选一公共事件，自动战斗不能用）：只在六档魔炮里挑，没得挑退回普通智能选择（Codex_SmartBattleAI makeAction）
	if XConfig.smart_ai() and XHangUpAuto.scheduled_id(state, self, a, turn) == XSmartAI.CANNON_SKILL:
		var cannon := XSmartAI.choose(self, a, true)
		if not cannon.has("skill"):
			cannon = XSmartAI.choose(self, a)
		if cannon.has("skill"):
			return [cannon.skill, cannon.target]
	var planned := XHangUpAuto.scheduled_skill(state, self, a, turn)
	if XNanoha.AUTO_CANNON and int(planned.get("id", 0)) == XSmartAI.CANNON_SKILL:
		planned = XNanoha.auto_tier(self, a)  # 挂机不弹魔炮六选一（O-545）：直接放凰霞风暴 30%，放不了退厄临星爆 30%，再不行普攻
		if planned.is_empty():
			planned = XTianqiReid.command_attack(self, a)
	if not planned.is_empty():
		return [planned, null]
	if XConfig.smart_ai():
		var r := XSmartAI.choose(self, a)
		if r.has("skill"):
			return [r.skill, r.target]
	return [XTianqiReid.command_attack(self, a), null]  # makeAction：setSkill(attackSkillId)



# ---- 回合（Olivia_BattleSysOTB：行动顺序回合制）----
## 正式版强制使用 OTB（Force Battle System = true）。与 MV 默认回合制不同：
## - 不再「全员先选指令再统一执行」，而是按行动顺序轮到谁、谁当场选指令并立即行动。
## - 每回合开始时同时排好「当前回合」和「下个回合」两条顺序；下一回合直接沿用已排好的顺序。
##   速度 = 敏捷 + 随机(0 ~ 5+敏捷/4 - 1)（Static AGI Calculation = false）；不能行动者速度为无穷大（醒来后排最前）。
## - 技能速度不再参与排序，而是使用后把自己在下个回合的位置前移「速度」格（Action Speed Convert）：
##   攻击速度 -1 → 后移 1 格；防御速度 2000 → 移到最前。物品不移位（只有技能付费时触发）。
## - 增加敏捷增益的技能命中后，目标下个回合前移 1 格（Buff/Debuff AGI Convert）；减益正式版判断写错（两个 if 都判 ADD_BUFF），不移位，
##   O-219 默认修成后移 1 格（agi_convert_shift）。
## - 追加行动（特性 61）：同一人在顺序中连续出现多次；正式版改为每回合最多 5 次（文件末尾的修复段）。
## - 无法行动（死亡、行动限制）的人从当前回合移除；下个回合若一回合后仍不能动也移除；恢复行动时补回顺序末尾。
## 超过上限的追加行动：原 _actionDMG 已被真气取代（installNativeZhenqiRuntime：首回合超额次数记真气，见 XZhenqi）。

const OTB_MAX_ACTIONS := 5
const AGI_PARAM := 6


## 单人本回合 OTB 行动上限：T826 天启篇我方放开至技术熔断阈值（20），西游档与敌方保持 5 零改动
func _otb_max_actions(b: XBattler) -> int:
	if XTianqiLedger.uncap_actions_on() and b is XActor and actors.has(b):
		return XTianqiLedger.ACTION_CB_ACTOR
	return OTB_MAX_ACTIONS

var current_order: Array = []   # 本回合尚未行动的顺序（XBattler，可重复）
var next_order: Array = []      # 下个回合的顺序
var _orders_made := false
var _acted := {}                # XBattler -> 本回合已行动次数（_otbTimesActedThisTurn）
var _speed := {}                # XBattler -> 最近一次排序时的速度
var _escape_ratio := -1.0


## 天启篇战斗中换人（XTianqi.SWAP_IN_BATTLE）：上场的 out 换下、助力位的上来，接手 out 在本回合／下回合顺序里剩下的位置；
## 出战栏两格互换（助力位与上场格）。助力位要活着；超强者换上来不能超过本难度上限；专属模块角色（XActorModules.IDS）开战时另建本场数据，不能换。
## forced：发作强制换人（XTianqiBrand.after_act）。T086-a：发作换人锁定期间谁都不能换（助力位封住）；九死、炼狱带着留底的这一场开临时口子
## （强制换下的超强者许坐助力位、许照锁定规则换回来；设计稿第五节，D201 第 6 件），上场上限照旧每回合都成立
func can_tianqi_swap(out, forced := false) -> bool:
	if not XTianqi.SWAP_IN_BATTLE or not XTianqi.active(state) or not out is XActor or not actors.has(out):
		return false
	var h := state.helper()
	if h == null or h == out or actors.has(h) or not h.is_alive() or XActorModules.IDS.has(h.actor_id) or XActorModules.IDS.has(out.actor_id):
		return false
	if XTianqi.HELPER_RULES and not out.is_alive():
		return false  # 倒下的人不能换（没有阵亡补位；设计稿 v0.4.4 一.2）
	if XTianqiBrand.swap_locked(self):
		return false  # T086-a：发作换下去的人锁定期间，助力位封住
	if XTianqi.HELPER_RULES and not XTianqi.helper_super_ok(state) \
			and (XTianqiSkills.is_super(h.actor_id, true) or XTianqiSkills.is_super(out.actor_id, true)) \
			and not (XTianqiBrand.REAL_SWAP and (forced or (not XTianqiBrand.snap_of(self).is_empty() and XTianqiSkills.is_super(h.actor_id, true)))):
		return false  # D57：本档助力位不许超强者——助力位的超强者不能换上来（读档清理漏了也拦），场上的超强者也不能换进助力位（T086-a 临时口子除外）
	if XTianqiSkills.is_super(h.actor_id, true) and not XTianqiSkills.is_super(out.actor_id, true):
		# 场上超强者（倒下的也算，仍占出战栏）已满额就不能把强者／弱者换成超强者；超强者换超强者、超强者换下强者照常
		return actors.filter(func(a): return a is XActor and XTianqiSkills.is_super(a.actor_id, true)).size() < XTianqi.super_cap(state)
	return true


func tianqi_swap(out: XActor, forced := false) -> XActor:
	if not can_tianqi_swap(out, forced):
		return null
	var h := state.helper()
	XTianqiSkills.prep_leave(self, out)  # T644（小A 核 P2-4）：离场清准备状态与记号，换回来要重新准备
	_swap_logs.append_array(XGojo.leave(self, out))  # T086-a：五条悟离场（发作、手动都算），无量空处当场消散
	XTianqiWeakClear.note_actor(h, state)  # 天启篇全弱者通关资格：换上场的记下（没行动就倒下也算）
	XTianqiUnlock.note_fielded(h)  # 启封角色解锁（T922）：换上来的也算上场
	actors[actors.find(out)] = h
	for list in [current_order, next_order]:
		for k in list.size():
			if list[k] == out:
				list[k] = h
	_acted[h] = _acted.get(out, 0)
	_speed[h] = _speed.get(out, h.agi)
	var si := state.battle_slots.find(out.actor_id)
	state.set_battle_slot(XTianqi.HELPER_SLOT, out.actor_id)
	if si >= 0:
		state.set_battle_slot(si, h.actor_id)
	h.param_mark_dirty()
	h.param_refresh()
	XTianqiRunewordSigs.on_swap(self, out, h)  # T680 R1（P1-1）：换入角色补建符文之语招牌快照，不重置一场一次计次
	XTianqiOrbSets.on_swap(self, out, h)  # T764：助力换入补建宝珠共鸣快照
	if XTianqi.SWAP_INIT:
		_tianqi_enter(h)
	XNanoha.on_swap(self)  # 奈叶魔法领域（T912）：换上来的人和奈叶现在的姿态对齐
	XTianqiQiling.on_swap(self, out, h)  # 法宝浸染器灵（T599）：换下停用、换上接着用
	XTianqiReid.on_swap(self, out, h)  # 天启篇轮回者·里德（T915）：第一次上场建轮盘、木剑给层，再上场接着用
	return h


## 换人时离场收尾的记录（五条悟领域消散）：发作换人由 XTianqiBrand.after_act 并进 act 的记录；手动换人由画面取走播放
var _swap_logs: Array = []

func take_swap_logs() -> Array:
	var out := _swap_logs
	_swap_logs = []
	return out


## T086-a 还原入口（设计稿第三节第 4 条，P1-1）：这一场有发作换人的留底时，出战栏 5 格和在场名单（actors，按留底前 4 格）一起还原，
## 之后烙印份额、法宝经验、真气、打输复活都按发作前的位置算。胜利结算开头（rewards、grant）、收口开头（end_battle）各调一次，
## 画面在调结算之前先调（XBattleScene._tianqi_restore_view，换回图）；第二次调是空的。返回 [[还原前在这一位的人, 还原后的人], …]（画面换图用）。
## 留底的 5 个人和现在出战栏的 5 个人不是同一批就不还原，记一条日志。还原前记下这一刻的在场名单（心魔判胜用，_pre_restore_actors）
var _pre_restore_actors = null

func tianqi_restore() -> Array:
	var snap := XTianqiBrand.take_snap(self)
	if snap.is_empty():
		return []
	var now := state.battle_slots.duplicate()
	if not XTianqiBrand.same_people(snap, now):
		push_warning("XBattleLogic.tianqi_restore: 留底和出战栏不是同一批人，不还原 %s / %s" % [snap, now])
		return []
	_pre_restore_actors = actors.duplicate()
	var pairs := []
	var at := []
	for i in XTianqi.FIGHTERS:
		var cur := int(state.battle_slots[i])
		var want := int(snap[i])
		at.append(actors.find(state.actor(cur)) if cur > 0 and cur != want else -1)
	for i in XTianqi.FIGHTERS:
		var j: int = at[i]
		if j < 0:
			continue
		var old: XActor = actors[j]
		var nw := state.actor(int(snap[i]))
		actors[j] = nw
		pairs.append([old, nw])
	for i in snap.size():
		state.set_battle_slot(i, int(snap[i]))  # 出战栏写入都走 set_battle_slot（同一批人，全弱者资格记的还是这 5 个）
	return pairs


## 心魔判胜用的名单：还原过就用还原前那一刻的在场名单（被考的人那时在不在场、活没活着；设计稿第三节第 4 条「心魔战例外」）
func _trial_actors() -> Array:
	if _pre_restore_actors != null and not (XZhenqi.battle.get("trial", {}) as Dictionary).is_empty():
		return _pre_restore_actors
	return actors


## 审查 78 P3-1（O-281）：换上来的助力位补上开战时出战成员才有的初始化——初始 TP（保留 TP 的不动）、技能预热、
## 开战状态标签（StartPushState 等）、种族本场数据（记此刻最大生命）。开战「battle」状态块与心钢蓄力在开战时已按全队（含助力位）做过，不重做。
func _tianqi_enter(h: XActor) -> void:
	var resources := _operation_resources(h)
	if not h.is_preserve_tp():
		resources.silent_gain(h, "tp", float(_mod(25, "swap_initial_tp")) - h.tp)
	_finish_lifecycle_operation(resources, h)
	h.start_warmups()
	_battle_start_states([h])
	XTianqiWeakB5A.entered(self, [h])  # 弱者专属词条卡 5A（T885）：换上场的花木兰定打法、小痔痔群归一人
	XTianqiFukong.entered(self, h)  # T918 复核 P2-2：芙空、咩咩子第一次换上场补开战层数
	XRaceBattle.state(self, h)
	h.param_mark_dirty()
	h.param_refresh()


## 回合开始（YEP startTurn）：回合数 +1、冷却 -1、排顺序。
func start_turn() -> void:
	XTianqiMaSpar.refill(self)  # T880 切磋：每回合开始满血
	if not end_turn_audit:
		_start_turn_body()
		XTianqiMaSpar.refill(self)
		return
	XTianqiHpAudit.sync_of(self, "before_turn_start")  # T538：回合开始效果（回合初持续伤害、异化等）单记一步
	_start_turn_body()
	XTianqiHpAudit.step_of(self, "turn_start", [], -1, -1, "out_budget")
	XTianqiMaSpar.refill(self)


func _start_turn_body() -> void:
	_tp_once.clear()  # T1021：回合边界，「一次出手」重新计
	XTianqiWeakAffix.turn_begin(self)  # 天启篇弱者专属词条：自然回合开始，每回合次数清零（多动、强制行动、追加不清）
	XStateEffects.battle_turn = turn + 1
	XGuyu.start_turn(turn + 1)  # 谷雨 startTurn 包装（最外层）：原 startTurn 期间 round＝turnCount＋1
	# Game_Troop.increaseTurn：span 1（回合）的页重新可执行
	var pages: Array = XDB.rec("Troops", troop_id).get("pages", [])
	for i in range(pages.size()):
		if int(pages[i].get("span", 0)) == 1:
			_event_flags.erase(i)
	_cleared.clear()
	_cleared_used.clear()
	XRaven.start_turn()  # 渡鸦 BattleManager.startTurn 包装：清「本回合有敌人倒下」
	XYomiJingliu.start_turn(self)  # 镜流 BattleManager.startTurn 包装：月魄满 3
	XMira.start_turn()  # 米拉 BattleManager.startTurn 包装：清劫火累计
	turn += 1
	# YEP_X_SkillCooldowns：Game_Troop.increaseTurn 时双方冷却/预热各减 1
	for b in actors + enemies:
		b.update_cooldowns()
	# installBossDifficultyRuntime 包在 increaseTurn 外；在单位 onTurnStart／refresh 之前同步。
	for e in enemies:
		e.sync_boss_armor(turn % 2 == 0, _rule())
	for b in actors + enemies:
		XStateEffects.run("turn_start", b, {"random": _rule(), "variables": vars(), "emit": _turn_start_emit})  # Custom Turn Start Effect：onTurnStart 内，Unit.refresh 之前
		# krz onTurnStart 标 dirty，Game_Unit.onTurnStart 紧接 refresh：本回合起能力值重新读取
		b.param_mark_dirty()
		b.param_refresh()
	XRimuru.turn_start(self)  # 西游档利姆露大贤者：每回合开始回复 15 TP 与 10% 最大魔法（T708）
	XTianqiTrumpet.turn_begin(self)  # 天启篇号卷五号：阵亡的人下一回合开始时站起来（排顺序之前）
	turn_start_logs.append_array(XTianqiRunewordSigs.turn_begin(self))  # T680（2O 丹书铁券）：全队每场 1 次，首位非死期倒下队友下回合开始 15% 血站起
	turn_start_logs.append_array(XTianqiOrbSets.turn_begin(self))  # T764（坤岳）：第 3、5、7…回合开始获得护盾（不叠加取较高值）
	XTianqiBreaker.start_turn(self)  # T773 C2（破印兵器）：压阵枪每 3 回合护盾、轰雷筒奇数回合充能
	var xmas_down := _xmas_unable_actors()  # T802 R2（P2-2）：圣诞回合初挂点之前，记下现在动不了的我方
	turn_start_logs.append_array(XXmasMountBattle.present(self, XXmasGearBattle.turn_begin(self)))  # T802 接 F 挂点 2：姜饼人下回合复活（R1 P2-2：跟号卷五号、丹书铁券同层，早于古树挂人）
	turn_start_logs.append_array(XXmasTreeBattle.start_turn(self))  # T799 噬冬古树：排顺序之前挂一名队员上冻枝
	turn_start_logs.append_array(XXmasMountBattle.turn_begin(self))  # T802 圣诞G：雪原冲撞（撞晕的这回合排不进）、冬王威压叠层
	turn_start_logs.append_array(XXmasMountBattle.take_logs(self))  # 上面雪原冲撞触发的鹿角／平安夜记录
	turn_start_logs.append_array(XXmasTreeBattle.after_action(self))  # T802 R1（P2-2）：雪原冲撞打断冻枝／打倒古树就当场放人，排顺序前解冻（非树顶战直接空）
	XNanoha.turn_begin(self)  # T927 启封奈叶：每回合开始按当前魔法重判魔法领域 +5%／+10%
	_make_action_orders()
	_xmas_reinsert(xmas_down)  # T802 R2（P2-2）：姜饼人复活、断枝解冻的人补进本回合顺序（上回合已被剔出 next_order）
	XTianqiTrumpet.start_turn(self)  # 天启篇号卷六号：第 1 回合排到所有人前面
	XTianqiRunewordSigs.start_turn(self)  # T680（2N 警觉）：首领战第 1 回合全队行动顺序提前（不多动）
	XTianqiFukong.start_turn(self)  # T647（5.3 挂点 2）：下回合最先出手按当前速度降序置顶 current_order（只管下一回合）
	XTianqiQiyinEffects.start_turn(self)  # 天启篇七印装备：砝码、震印 5 件计数、一力降十会少动一次
	XYunshang.start_turn(self)  # 云裳 startTurn 包装：resetRound（储行加份、神纹自鸣随机唤醒）
	XAlienBattle.start_turn(self)  # 异化 startTurn 包装：镜骸重新充能
	XGuyu.start_turn(turn)  # 谷雨 startTurn 包装：跑完原 startTurn 设回 turnCount
	turn_start_logs.append_array(XTianqiBrand.start_turn(self))  # 天启篇烙印发作：每个能行动的角色掷自己疯、发顺延下来的（开关关着不取数）
	XBinding.start_turn(self)  # 绑定 startTurn 包装（原 startTurn 之后）：行动次数转为充能
	turn_start_logs.append_array(XTianqiHorsemen.start_turn(self))  # 天启四骑士：死期、神圣剑亮目标、援军、疫病、破盾
	turn_start_logs.append_array(XTianqiFamineAlien.start_turn(self))  # 天启篇饥荒线异化：报饥饿
	turn_start_logs.append_array(XTianqiPlagueAlien.start_turn(self))  # 天启篇瘟疫线异化：报病灶
	turn_start_logs.append_array(XTianqiDeathAlien.start_turn(self))  # 天启篇死亡线异化：宣判者挂死期，报死期和丧钟
	turn_start_logs.append_array(XRiftAlien.start_turn(self))  # 漩涡阶段异化：报丧钟
	turn_start_logs.append_array(XTianqiQiyinRule.start_turn(self))  # 七印祭坛：献祭、星坠、寂静
	turn_start_logs.append_array(XTianqiQiyinDragonRun.start_turn(self))  # 七首之龙：星坠等扣过后断首揭印、缓期到点倒下
	turn_start_logs.append_array(XTianqiXinmoTraits.start_turn(self))  # 天启篇心魔特点（T319）：盗形双数回合剥增益、影劫蓄势、同堕重算队伍烙印
	turn_start_logs.append_array(XTianqiQiling.start_turn(self))  # 法宝浸染器灵（T599）：回合开始
	turn_start_logs.append_array(XFleeSpirit.on_turn_start(self))  # T787：逃跑之灵第 3 回合开始逃跑（及回合初 DoT 致死检查）
	turn_start_logs.append_array(XTianqiBossEnrage.start_turn(self))  # T821（D436）：启封定回合秒杀首领战前一回合醒目警告（西游档空）


## 取出下一位行动者；本回合结束时返回 null。
func next_subject() -> XBattler:
	while not current_order.is_empty():
		var b: XBattler = current_order.pop_at(XXmasMountBattle.pick_index(self, current_order))  # T802 圣诞G：灵影骑手／平安夜先手按优先层取（不改队列本身，没有优先效果＝取第 0 个）
		if b.is_alive() and (actors.has(b) or enemies.has(b)):
			if XTianqiLedger.uncap_actions_on() and b is XActor and actors.has(b):
				var acted_b := int(_acted.get(b, 0))
				if acted_b >= XTianqiLedger.ACTION_CB_ACTOR:
					XTianqiLedger.note_cb(self, b, "actor_turn", "otb.next_subject", acted_b, XTianqiLedger.ACTION_CB_ACTOR)
					continue
				var party_acted := XTianqiLedger.party_acted_total(self)
				if party_acted >= XTianqiLedger.ACTION_CB_PARTY:
					XTianqiLedger.note_cb(self, b, "party_turn", "otb.next_subject", party_acted, XTianqiLedger.ACTION_CB_PARTY)
					continue
			XTianqiWeakB1C.turn_ready(self, b)  # 弱者专属词条 天蓬（T857）：余气在选招之前给到这位队友
			XTianqiQiling.turn_ready(self, b)  # 法宝浸染器灵（T601）：自然回合开始，在选招之前
			XYunshang.took(b)  # 云裳 getNextSubject 包装：这次行动的来源（原有／赠行／储行）
			return b
	return null


## 行动者当场决定的行动：敌人按 AI，角色在自动战斗时按自动规则，否则普通攻击。返回 [技能, 目标]。
func decide(b: XBattler) -> Array:
	if b is XEnemy:
		XTianqiEnemyAI.note_decision(self, null, [])  # 天启篇六维（T277）：先清上一次登记，脚本／寂静等别的来源不改点名
		var trial := XTianqiGojoTrial.decide(self, b)  # 天启篇五条悟专属试炼：影子按回合表出招
		if not trial.is_empty():
			return trial
		var horse := XTianqiHorsemen.decide(self, b)  # 天启四骑士：骑士按阶段和计量出招，援军普攻，小怪不出手
		if not horse.is_empty():
			return horse
		var ying := XTianqiXinmoTraits.decide(self, b)  # 天启篇心魔特点【影劫】（T319）：重演回合心魔头一次行动换成【影·原招】（目标照常选）
		if not ying.is_empty():
			return ying
		var hush := XTianqiQiyinRule.decide_enemy(self, b)  # 七印祭坛寂静：双数回合敌人只普攻
		if not hush.is_empty():
			return hush
		var reap := XTianqiDeathAlien.decide_absorbed(self, b)  # 天启篇终焉收尸人：几率改用吸收来的技能
		if not reap.is_empty():
			return XConfusion.prepare_enemy(b, reap)
		var cat := XCat.dragon_action(self, b)  # 小猫试炼巨龙 makeActions 包装：按回合轮换出招，不掷随机数
		if not cat.is_empty():
			return XConfusion.prepare_enemy(b, cat)  # Game_Action.prepare：混乱类状态（restriction 1～3）的敌人行动换成普通攻击，行动选择的随机数照取
		var fright := XTianqiEnemyAI.panic(self, b)  # 天启篇六维（T277）：韧性 E／D 的录表小怪残血慌乱（没资格不取数）
		if not fright.is_empty():
			return XConfusion.prepare_enemy(b, fright)
		var sk := XTianqiEnemyAI.enemy_action(self, b)  # 天启篇六维（T277）：录表敌人按战商等改选招权重，同样只掷一次；没录／开关关＝原版 enemy_action
		var dec := XGuardianRework.single_action(b, XConfusion.prepare_enemy(b, [null if sk.is_empty() else sk, null]))  # T363：12、15、25 层守层者集火招改打一人
		XTianqiEnemyAI.note_decision(self, b, dec)  # 这一招接下来的随机点名按战商改权重（仍只掷一次 target）
		return dec  # 没有行动：同逃跑失败的放弃（processTurn 没有 currentAction 就 endAction）
	var fit := brand_forced(b)  # 天启篇烙印发作：不听指挥（同 BattleScene._command 最顶上那一问；没有发作不取数）
	if not fit.is_empty():
		return fit
	var auto_roar := XTianqiFukong.auto_roar_command(self, b)  # T647（5.3 挂点 3）：受控且咆哮可用时自动放出
	if not auto_roar.is_empty():
		return auto_roar
	return auto_battle_action(b) if auto else [XTianqiReid.command_attack(self, b), null]


## 天启篇烙印发作（稿第四节第 3 条）：行动入口最顶上问一次，排在挂机、场内自动、手动指令窗之前，三条路同一个结果；
## 有就照它行动（[合成技能, 目标]，act 开头换成真的行动），没有返回 []。开关关着、西游档、敌人恒 []
func brand_forced(b: XBattler) -> Array:
	return XTianqiBrand.forced_action(self, b) if b is XActor else []


## 执行一位行动者的一次行动，返回记录。skill 为 null（或 {}）表示放弃本次行动（逃跑失败、敌人没有可用行动）。
func act(u: XBattler, skill, target) -> Array:
	if not end_turn_audit:
		var plain := _act_body(u, skill, target)
		XTianqiMaSpar.refill(self, u)  # T880 切磋：每下结算后回满
		return plain
	XTianqiHpAudit.begin_act_of(self, u, skill)  # T538：行动里打的那一栏（act 前后逐只敌人的血差）
	var out := _act_body(u, skill, target)
	XTianqiHpAudit.end_act_of(self, out)
	XTianqiMaSpar.refill(self, u)
	return out


func _act_body(u: XBattler, skill, target) -> Array:
	var logs := []
	var streaming: bool = _stream != null and _stream.parts.is_empty()  # T225：画面开的这次行动（嵌套的 act 不算）
	if streaming:
		_stream.parts.append(logs)
	XActor.read_reset()  # 只读窗口缓存（O-348）：行动开始时不该有开着的窗口
	if not STALE_TIMING:
		for a in actors:
			if a is XActor:
				a.stale_state_ids.clear()  # raven3：上一个行动之后的 refresh 已重建特性缓存
	var before := _movable_snapshot()
	if is_over() or u.is_dead():
		return logs
	if _exec_depth == 0:
		_tp_once.clear()
	XTianqiLedger.begin_action(self, u)  # T826：新主行动清零单次出手内再释放熔断计数
	XTianqiAffixBattle.reset_recast_plan(self)
	logs.append_array(XTianqiEnemyAI.take_logs(u))  # 天启篇六维（T277）：低韧性慌乱战报
	XTianqiBrand.act_begin(self)  # 天启篇烙印灼痕：开一次新的行动（一次行动对同一个人最多涨一次）
	XTianqiXinmoTraits.act_begin(self, u, skill)  # 天启篇心魔特点（T318／T319）：一次行动对同一个人最多判一次；发作替换之前记是不是发作行动
	XTianqiHorsemen.act_begin(self, u)
	XTianqiBreaker.act_begin(self, u, skill)  # T773 破印兵器：主动出手的行动帧
	XTianqiAbyssWeapons.act_begin(self, u, skill)  # T931 深渊新武器：行动帧
	logs.append_array(XTianqiQiling.act_begin(self, u, skill))  # 法宝浸染器灵（T599）：自然回合开始、行动帧
	XTianqiSuitFixed.begin_action(self, u)  # T721：#24 饮魔整次行动击杀回魔帧（含主段、派生、追加，同行动最多触发 1 次）
	XTianqiSuits.begin_action(self, u, skill if skill is Dictionary else {}, true)  # T778 R1（P1-1）：招牌套外层行动帧，与 act 末尾 end_action 严格成对
	XXmasGearBattle.begin_action(self)  # T802 接 F 挂点 3：一次行动对同一目标之影至多一段
	XXmasMountBattle.begin_action(self)  # T802 圣诞G：一次敌方行动对同一麋鹿穿戴者只顶一次
	if XTianqiBrand.is_fit_command(skill):  # 天启篇烙印发作：哑火换成普攻敌人；发呆、断片、抽自己、六亲不认按放弃行动走（那一下在 perform 里结算）
		var fx := XTianqiBrand.perform(self, u, skill, target)
		logs.append_array(fx.logs)
		skill = fx.skill
		target = fx.target
	if skill is Dictionary and u is XActor:
		skill = XTianqiWeakAffix.skill_view(skill, u)  # 天启篇弱者专属词条批 1：命令里存的是共享记录时也换成本人投影（范围）
		skill = XTianqiWeakB1C.view(self, u, skill)  # 卡 1C（T857）：此刻的形态（赊刀、收网）
		skill = XTianqiWeakB5A.view(self, u, skill)  # 卡 5A（T885）：花木兰怒战随兵器
	XTianqiTierDvup.note_act(self, u, skill)  # T939：再次释放的另号招（换招、变招之后）按这一招的档次吃技能增伤
	var next_prev := XTianqiSkills.next_begin(self, u, skill)  # T952「下一击」
	logs.append_array(XTianqiWeakB1C.take_logs(self))
	XTianqiWeakAffix.root_begin(self, u, skill)  # 天启篇弱者专属词条：开一根（act 末尾 root_end 收）
	XTianqiQiyinRule.on_act(self, u, skill)  # 七印祭坛限时：记我方本回合放了几个技能
	XWeakChallenge.start_action(state, u)  # 弱者挑战 startAction 包装：强者行动则最终战作废
	XTianqiWeakClear.note_actor(u, state)  # 天启篇全弱者通关资格：行动的我方角色和此刻出战栏记下（中途换上来的）
	# 行动无效（敌人没有行动、或 isValid 假整次跳过）：原版 processTurn 不 startAction／endAction，onAllActionsEnd 在
	# _processTurn 里不 updateStateActionEnd（YEP_BattleEngineCore:4166），行动结束的状态不减回合
	var started := true
	var auto_roar := XTianqiFukong.is_auto_roar(self, u, skill)  # T647（5.3 挂点 3）：受控自动咆哮放行一次
	var skipped := false if auto_roar else not can_move(u)
	var overloaded := not skipped and not auto_roar and XGojo.overload(self, u)  # 天启篇五条悟无量空处：信息过载，敌人这次不能行动
	if overloaded:
		skipped = true
		logs.append(XGojo.overload_text(u))
	var elem_skip := "" if (auto_roar or (skipped and can_move(u))) else XTianqiElementEffects.take_skip(self, u, skipped)  # 天启篇元素停手（T480，§3.6）：只跳这一个行动位；被旧控跳过的记停手计数
	if elem_skip != "":
		skipped = true
		logs.append(XTianqiElementEffects.skip_log(self, u, elem_skip))
	if not skipped:
		logs.append_array(XTianqiFukong.before_action(self, u))  # T649（5.3 挂点 7 统一入口，协调定顺序）：先尖刺领域 +1 裂伤，再裂伤流血，最后芙空焦土／侵蚀掉血；被控跳过的不吃
		if u.is_dead() or is_over():
			skill = null  # 行动前掉血致死：这次没有行动（started 假），照常走完末尾收尾（_sync_orders 等）
	XTianqiRelicFx.turn_begin(self, u)  # T1022：「1 回合」的专属法宝状态到自己下次行动前
	XTianqiOrbSets.begin_turn_act(self, u)  # T764（夜行）：轮到自己行动前清除上回合闪避增益（含被控跳过）
	if not skipped:
		XTianqiXinmoTraits.mirror_note(self, u, skill)  # 天启篇心魔特点【影劫】（T323）：判完能不能行动再记挑战者的招，被控跳过的不记
	if skipped:
		# 敌人走 YEP processTurn，不 startAction、不减行动结束的回合；角色走 OTB startOTBInput，没有行动也走 endAction、减回合，专属模块的收尾都不做事（参照 stunned_turn）
		started = u.is_actor()
		skill = null
		XBlackFlash.break_chain(u)  # 黑闪 processTurn／OTB 包装：不能行动连闪归 0
		logs.append({"type": "skip", "user": u})
	elif skill == null or (skill is Dictionary and skill.is_empty()):
		started = false
	elif skill is Dictionary and skill.has("tianqi_horseman"):
		started = false  # 天启四骑士的合成技能：不走原版行动流程，由 XTianqiHorsemen 直接结算
		var prev_hm_root := _horseman_root_kind
		_horseman_root_kind = str(skill.get("tianqi_horseman", ""))
		logs.append_array(XTianqiHorsemen.perform(self, u, skill, target))
		_horseman_root_kind = prev_hm_root
	elif int(skill.id) == GUARD_SKILL and not is_item(skill):
		XBinding.start_action(u)  # 绑定 startAction 包装：validate、记行动者、回归扣充能
		XAlienBattle.start_action(self, u, skill)  # 异化蚀术 startAction 包装：防御也算原有合法行动窗口
		XBlackFlash.begin(u, skill, [])  # 黑闪 startAction 包装：防御也建帧（不 eligible，结束时连闪归 0）
		XSukuna.begin(self, u, skill, [])  # 宿傩 startAction 包装：清上一帧
		if XGarou.next_action_mode():
			XGarou.begin(u, skill)  # 天启篇（T703 R2，小A 核 P1-3）：防御也算饿狼的一次行动，开帧让 finish 收尾关琦玉模式；西游档照旧不开
		XStateEffects.run("action_start", u)  # 防御也走 startAction
		_take_state_reserves()
		# 防御技能在原版也对自己 Game_Action.apply 一次：initiate／select／deselect／conclude 四段都跑（无伤害段）
		u.param_refresh()  # native useItem refresh precedes guard apply
		stale_refreshed(u)
		var gctx := {"attacker": u, "defender": u, "item": skill}
		XStateEffects.run("initiate", u, gctx)
		XStateEffects.run("select", u, gctx)
		u.guarding = true
		XTianqiWeakB5A.guarded(self, u)  # 卡 5A（T885）：防御真做了（被控跳过的不算）
		XTianqiBreaker.note_guard(self, u)  # T773 C2（破印兵器）：记录防御（裂山槌／贯岳／无声录）
		XTianqiAbyssWeapons.note_guard(self, u)  # T931 铁卫
		_user_tp_gain(u, skill)  # apply 命中后的 applyItemUserEffect：防御技能 2 的 tpGain 10（参照 battle_gaps guard.*）
		_otb_user_shift(u, skill)
		XStateEffects.run("deselect", u, gctx)
		XStateEffects.run("conclude", u, gctx)
		logs.append({"type": "guard", "user": u})
	else:
		started = (u.is_actor() and not XTianqiRunewordSigs.blocks_use(self, u, skill)) or can_use(u, skill)  # 同 execute 开头的行动无效判断（非强制；T680 R1 P2-4：捆仙绳超次拒绝）
		if started:
			XBinding.start_action(u)  # 绑定 startAction 包装：validate、记行动者、回归扣充能
		_burn_armed = u  # 天启篇烙印烧命：主行动在 execute 里确实出手时才扣（被禁用、被封、准备时暴毙不扣）
		XNanoha.begin(self)
		logs.append_array(execute(u, skill, target, false, streaming))
		_burn_armed = null
		XNanoha.end_execute(self)
		XImportedBalance.set_acting(null)
		if XTianqiWeakAffix.root_skipped(self):  # T858：付不起额外费用被跳过，收尾同被控跳过的行动（行动末减回合照走）
			skipped = true
			skill = null
	XTianqiSkillPeak.end(self, u)  # T884：主动帧到此为止，之后的追击、反击、再次释放都不算
	XTianqiBreaker.main_end(self)  # T773
	XTianqiAbyssWeapons.main_end(self)  # T931
	XTianqiQiling.main_end(self)  # 法宝浸染器灵（T599）：主动那一招执行完
	XTianqiWeakAffix.set_kind(self, XTianqiWeakAffix.FOLLOW)  # 天启篇弱者专属词条：主动根执行完，之后都是原生追加
	XAlienBattle.idle_window(self, u)  # O-116：敌人能动却没有有效行动，也算蚀术的原有合法行动窗口
	logs.append_array(XXuanBattle.take_logs())  # 璇：换宿主、定星的台词
	# 敌人跳过的回合不走 endAction（审查 35b P2-1）；角色走 startOTBInput，不能行动也 startAction～endAction，只是没有行动（参照 xuan_auto skip_*、stunned_turn）
	var ended: bool = u.is_actor() or (started and not skipped)
	if ended:
		logs.append_array(XTusu.end_action(self, u, skill))  # 屠苏 endAction 包装（原 endAction 之前，在谷雨之外）：贯日消费锁定、敕令消费和鸣，持武者行动后剑气／镇魂（内部施放）
		logs.append_array(XXuanBattle.end_action(self, u, skill))  # 璇 endAction 包装（屠苏之内、谷雨之外）：星契自律，救援回光、列星、宿主攻击后棱光（内部施放）
		XGuyu.end_action()  # 谷雨 endAction 包装（原 endAction 之前）：结束行动事件，代命成立就归根
		logs.append_array(XGuyu.take_visuals())  # 谷雨 queueVisual：本次行动里的归根反馈（画面）
		# 狂妄 112、心钢 111 装得比谷雨 133、屠苏 137 早，在里层：前半段排在它们之后，狂妄（外）先于心钢（审查第 29 期 P3-1）
		XHubris.end_action(self, u, false)  # 狂妄 endAction 包装：结算倒下的敌人、有效行动计数
		XHeartsteel.end_action(u, false)  # 心钢 endAction 包装：不是巨人吞噬的行动减 1 蓄力
	if started and not skipped:
		logs.append_array(XGarou.finish(self, u, skill))  # 饿狼 endAction 包装（原 endAction 之前）：进化、解析、追击、流水回 TP；敌人命中饿狼的进化、解析、反击
		logs.append_array(XSukuna.finish(self, u, skill))  # 宿傩 endAction 包装（原 endAction 之前）：神灶：开、追斩、看破、适应
		logs.append_array(XGojo.finish(self, u, skill))  # 天启篇五条悟：加印、茈清印、六眼再动
		logs.append_array(XRimuru.finish_action(self, u, skill))  # 西游档利姆露：捕食增／扣／留层、回 TP、黑炎灼蚀、别西卜回血（T708）
		logs.append_array(XTianqiReid.finish(self, u, skill))  # 天启篇轮回者·里德（T915）：吸血、全队回复、轮盘进格
		logs.append_array(XTianqiFukong.finish(self, u, skill))  # 天启篇芙空／咩咩子（T647）：龙气、彗尾喷射、赫耀之翼反击、再动预约
		XBlackFlash.finish(self, u, skill)  # 黑闪 endAction 包装（宿傩之内）：集中、连闪、觉醒
		logs.append_array(XYomiJingliu.j_finish(self, u, skill))  # 镜流 endAction 包装（黑闪之内、渡鸦之外）：追加段、霜痕／裂隙、月魄、追加行动
		XToji.finish(self, u, skill)  # 甚尔 endAction 包装（原 endAction 之后，镜流在里层）：切换技能换形态
		logs.append_array(XRaven.finish(self, u, skill))  # 渡鸦 endAction 包装（各专属模块最内层，原 endAction 之前）：冥界收割、回响
		logs.append_array(XYunshang.finish(self, u, skill))  # 云裳 endAction 包装（finishAction）：赊账还债、一身两世复演、衣魂计次
	var hm_acted: bool = skill is Dictionary and skill.has("tianqi_horseman")  # T1031：骑士合成招 started＝false，挨打的人照样要还手
	if hm_acted:
		logs.append_array(XGarou.finish(self, u, skill))
	if ended:
		XRaceBattle.finish(self, logs)  # BattleManager.endAction 的种族包装：毒鸡汤、残响、反攻
		XCat.end_action(self, u, skill)  # BattleManager.endAction 的小猫剑圣包装：剑技收尾、防御喵铃
		XAlienBattle.finish(self, logs)  # 异化 endAction 包装（原 endAction 之后）：镜骸反噬
	elif has_meta("xalien"):
		XAlienBattle.release_seals(self)  # O-116 idle_window 列的封印（关着时没有可解的）
	_acted[u] = int(_acted.get(u, 0)) + 1
	if started:
		XLiuying.end_action(self, u, skill)  # 流萤 endAction 包装（原 endAction 之后）：燃烧后刷新负面免疫与免死
	XYomiJingliu.queue_extra(self, u)  # 镜流 queueJingliu（原 endAction 之后）：追加行动插队
	XGojo.queue_again(self, u)  # 天启篇五条悟六眼：再动插队
	logs.append_array(XTianqiReid.flush(self))  # T915 转世：这次行动里倒下的先结算，再判全灭
	logs.append_array(XTianqiFukong.flush_counters(self))  # T647：保底结算非标准行动（如骑士合成技）触发的赫耀之翼反击
	logs.append_array(XTianqiMiemiezi.flush(self))  # T650 R1（P2-5）：非标准行动（started＝false）里攒下的剥落反击、生态霸主解控反击也保底结算
	XTianqiFukong.queue_again(self, u)  # 天启篇芙空／咩咩子（T647）：再动插队（走 XTianqiLedger.take_extra ≤1）
	logs.append_array(XTianqiQiyinEffects.end_action(self, u, skill))  # 天启篇七印装备：击倒再动、连斩、横扫、再射、放两次、补刀
	XTianqiWeakAffix.push_kind(self, XTianqiWeakAffix.RECAST)
	logs.append_array(XTianqiAffixBattle.end_action(self, u, skill))  # 天启篇词条「再释放」（弱者专属词条：原生再释放）
	XTianqiWeakAffix.pop_kind(self)
	logs.append_array(XTianqiSkills.end_action(self, u, skill))  # 天启篇技能重构：追加释放（每人每回合最多 1 次）
	logs.append_array(XTianqiQiyinEffects.followup_settle(self, u, skill))  # 天启篇 T240：追加出手打倒的也算击倒（叠层、连斩、斩获、再动，最多 3 轮）
	logs.append_array(XTianqiRunewordSigs.end_action(self, u, skill))  # T680（2M 卓越余威／2O 致密咬住／2O 入殓师序列击倒）
	logs.append_array(XTianqiOrbSets.end_action(self, u, skill, started, skipped))  # T764（剑魄消耗／春生急救回复／夜行闪避刷新）
	XTianqiSuits.end_action(self, u, skill, started, skipped)  # T778（2D 招牌套：冰冷延迟击杀／龙人叠双攻／秘术与奥数回蓝）
	logs.append_array(XTianqiBreaker.act_end(self, started or hm_acted, skipped))  # T773 破印兵器：行动收尾（追击、溅射、反击、回能与击倒结算）
	logs.append_array(XTianqiAbyssWeapons.act_end(self, started, skipped))  # T931 深渊新武器：特效结算（破印算完之后）
	logs.append_array(XTianqiQiling.act_end(self, u, skill))  # 法宝浸染器灵（T599）：行动收尾（七首之龙看断首之前）
	logs.append_array(XTianqiQiyinDragonRun.end_action(self))  # 七首之龙：打到段底断首、揭下一道印
	XTianqiSkills.clear_main(u)  # T642：这次行动（含追加释放）定的主目标到此为止，之后的 AI 预演按主目标系数
	if ended:
		XBinding.end_action()  # 绑定 endAction 包装（原 endAction 之后）：清行动者、validate（被控角色也走，参照 xuan_auto skip_validate）
	if started:
		XMira.pay_hp(u, skill)  # 米拉 endAction 包装（原 endAction 之前）：禁忌生命代价
		if not XTianqiReid.is_free(skill):  # T915：定、转不占行动，不减行动结束的状态
			_tick_states(u, 1)
		if not skipped:
			XTianqiSkills.act_spent(self, u)  # 状态行 end_on_act：正常行动一次后解除（潮压）
	if started:
		_mastery_end(u, logs)
		XMira.liberate(self, u, skill)  # 米拉 endAction 包装（原 endAction 之后）：解放·黑龙
		XNanoha.finish(self, u)  # 奈叶 endAction 包装（原 endAction 之后，米拉、渡鸦、镜流、甚尔在里层）：队友击杀给奈叶永久生命／魔法
		logs.append_array(mark_views(XGuyu.after_action(self, u, skill)))  # 谷雨 endAction 包装（原 endAction 之后）afterAction：花期里队友用技能后绽放
	logs.append_array(XTianqiWarAlien.after_action(self, u))  # 天启篇战争线异化：火花、战意满了立刻再动，号令官倒下
	logs.append_array(XTianqiFamineAlien.take_logs(self))  # 天启篇饥荒线异化：口粮、透支、掠夺的日志
	logs.append_array(XTianqiAlienAffix.take_logs(self))  # 天启篇新异化词条：临终
	logs.append_array(XTianqiPlagueAlien.after_action(self, u))  # 天启篇瘟疫线异化：重数减益（病弱、病灶），中毒、混乱、不服的日志
	logs.append_array(XTianqiDeathAlien.after_action(self, u))  # 天启篇死亡线异化：收尸人、宣判者倒下解开死期、化形骑士队长当场结算死期
	logs.append_array(XRiftAlien.take_logs(self))  # 漩涡阶段异化：毒腺中毒的日志
	if started and skill is Dictionary:  # 被晕等跳过行动时 skill 已置空
		logs.append_array(mark_views(XTianqiRewards.after_action(self, u, skill)))  # 天启篇奖励：钥匙串追加普攻、雷火弹
	logs.append_array(XTianqiWeakAffix.root_end(self, u))  # 天启篇弱者专属词条：这一根全部结算完，各条专属出派生（反击、追击），收根
	logs.append_array(XTianqiRelicFx.act_end(self, u, skill if started and not skipped else null))  # T1022 专属法宝特效：整串都结算完才挂状态、给盾、反击、复活
	XTianqiSkills.next_end(self, u, next_prev, started and not skipped)  # T952：整串动作（连击追击、战后追加、专属派生）都结算完才清下一击
	logs.append_array(XTianqiWeakB1C.take_logs(self))  # T857
	logs.append_array(XTianqiBrand.take_logs(self))  # 天启篇烙印灼痕：满了的那一行、当场开始的发作
	logs.append_array(XTianqiXinmoTraits.take_logs(self))  # 天启篇心魔特点（T318）：骨裂叠层／震散；排在烙印之后，「印纹发亮」先于「借势同堕」（T323）
	logs.append_array(XTianqiElementEffects.act_end(self, u, not skipped))  # 天启篇元素效果（T480）：零散段补掷、记完成的行动
	logs.append_array(XTianqiHorsemen.after_action(self, u))  # 天启四骑士：反击、追击、反弹都打完才收：打混子记不服、号令、倒下、转阶段（T1031）
	XTianqiSuitFixed.end_action(self, u)  # T721：#24 饮魔整次行动收尾（确认剩余待定击杀并弹出外层帧）
	XTianqiQiling.act_close(self, logs)  # 法宝浸染器灵（T599 R1）：没走 _die 的倒下补发、剩下没插进去的记录并进来
	XFleeSpirit.check_after_step(self)
	logs.append_array(XFleeSpirit.take_logs(self))  # T787：逃跑之灵半血「手滑炼化」或致死逃跑记录
	logs.append_array(XXmasTreeBattle.after_action(self))  # T799 噬冬古树：断枝放人、古树倒下冻枝全断、被驱散的挂树补回
	logs.append_array(XXmasMountBattle.take_logs(self))  # T802 圣诞G：本次行动里的挂灯、之影、护手、漩涡、鹿角回击、平安夜记录
	logs.append_array(XTianqiReid.flush(self))  # T915：再次释放打出的饿鬼道吸血；再次释放、反伤、破印、骑士等收尾里倒下的当场判转世（排在判败和发作换人之前）
	_sync_orders(before, true)
	resolve_collapses()
	logs.append_array(XTianqiBrand.after_act(self, u))  # T086-a 发作真换人／自动换回：行动收尾全部跑完、人还活着才和助力位对调
	XTianqiEnemyAI.note_decision(self, null, [])  # 天启篇六维（T277 P2-3）：这一次行动的六维点名到此为止（不放在 targets_for：璇自律预检会提前清掉）
	return logs


## T456：回合末拆账辅助（仅 end_turn_audit=true 时调用）
func _audit_enemy_hp() -> float:
	var t := 0.0
	for e in enemies:
		t += maxf(0.0, float(e.hp)) if e.is_alive() else 0.0
	return t


func _audit_step(key: String, before: float, logs: Array = [], from := -1, elem_from := -1) -> float:
	if key != "regen" and end_turn_audit:  # T538：同一步逐只、逐条入四栏（再生另走 regen_post）
		XTianqiHpAudit.step_of(self, key, logs, from, elem_from, "other" if key in ["battler_refresh", "tick_states", "refresh_all"] else "out_budget")
	var after := _audit_enemy_hp()
	var d := before - after
	if d != 0.0:
		end_turn_sources[key] = float(end_turn_sources.get(key, 0.0)) + d
	return after


func _audit_log_states(prefix: String, logs: Array, from_idx: int) -> void:
	for i in range(from_idx, logs.size()):
		var l = logs[i]
		if l is Dictionary and l.get("target") is XEnemy and l.has("state"):
			var hp_d := float(l.get("hp", 0.0))
			if hp_d != 0.0:
				var sk := "%s:%d" % [prefix, int(l.state)]
				end_turn_states[sk] = float(end_turn_states.get(sk, 0.0)) + hp_d


## 回合结束（MV onTurnEnd）：解除防御、再生、状态回合 -1；恢复行动的人只补进下个回合。
func end_turn() -> Array:
	_tp_once.clear()  # T1021：回合末的强制出手另算一次
	var out := _end_turn_body()
	XTianqiRelicFx.turn_end(self)  # T1022：换过的季节、挨打记号到此为止
	out.append_array(XTianqiRelicFx.flush(self))  # T1022 专属法宝复活：回合末掉血倒下的
	out.append_array(XTianqiReid.flush(self))  # T915 转世：回合末掉血倒下的
	XTianqiMaSpar.refill(self)  # T880 切磋：回合末的掉血记「其他」、回满
	return out


func _end_turn_body() -> Array:
	var logs := []
	XTianqiBrand.yy_clear(self)  # T791：回合末独立结算（领域到期等）不沿用上一行动的映元登记
	var aud := end_turn_audit
	var ahp := 0.0
	if aud:
		end_turn_sources.clear()
		end_turn_states.clear()
		ahp = _audit_enemy_hp()
		XTianqiHpAudit.sync_of(self, "before_end_turn")
	for a in actors:
		if a is XActor:
			a.stale_state_ids.clear()  # 回合末 onTurnEnd 标 need_refresh，随后的 refresh 重建特性缓存
			a.rv_tp_refreshed = false
	preemptive = false  # BattleManager.endTurn 开头清先制／偷袭（YEP Battle Engine Core 的 endTurn 包装里也清）
	surprise = false
	var before := _movable_snapshot()
	_acted.clear()
	XAlienBattle.spread_pest(self)  # 异化疫囊 endTurn 包装（原 endTurn 之前）：传播异常与减益
	XCat.end_turn(self)  # BattleManager.endTurn 的小猫剑圣包装：删过期的识破／剑痕
	if aud:
		ahp = _audit_step("pre_other", ahp)
	logs.append_array(XSukuna.end_round(self))  # 宿傩 endTurn 包装（原 endTurn 之前，在米拉外层）：领域斩击、神灶：开、伤口到期
	if aud:
		ahp = _audit_step("pre_sukuna", ahp)
	logs.append_array(XGojo.end_round(self))  # 天启篇五条悟：无量空处计时
	XBlackFlash.end_round(self)  # 黑闪 endTurn 包装（宿傩之内、米拉之外）：觉醒到期
	logs.append_array(XMira.end_turn(self))  # 米拉 endTurn 包装（原 endTurn 之前）：修雷德劫火追加
	if aud:
		ahp = _audit_step("pre_mira", ahp)
	logs.append_array(XYomiJingliu.tq_end_turn(self))  # 天启篇镜流月魄剑匣：本回合扣的队友生命还回一半（原版档为空）
	XRaven.end_turn(self)  # 渡鸦 endTurn 包装（原 endTurn 之前，在米拉之内、宠物捕捉插件之外）：残响、神话形态减一回合
	logs.append_array(XPetCapture.end_turn(self))  # Star_PetSystem 的 endTurn 包装：第 5 回合可捕捉的敌人逃跑
	if aud:
		ahp = _audit_step("pre_other", ahp)
	XTianqiWeakAffix.turn_last(self)  # T1029：虎姐补唱。在状态减回合之前：这回合被控、被沉默到最后的唱不了，唱出来的增益和受击时唱的一样长
	logs.append_array(XTianqiWeakB3B.take_logs(self))
	for b in actors + enemies:
		turn_end_battler(b, logs)
	if aud:
		ahp = _audit_enemy_hp()
	# BattleManager.refreshAllMembers
	for b in actors + enemies:
		b.param_refresh()
	if aud:
		ahp = _audit_step("refresh_all", ahp)
	XHeartsteel.end_turn(self)  # 心钢 endTurn 包装（原 endTurn 之后，装得早在各包装里层）：每回合一次回复最大生命 3%／5%
	XHubris.end_turn(self)  # 狂妄 endTurn 包装：结算倒下的敌人，扬名减 1 回合
	if aud:
		ahp = _audit_step("post_other", ahp)
	logs.append_array(XAlienBattle.round_end(self))  # endTurn 的异化包装（在种族包装之内）：蚀能、腐蚀
	if aud:
		ahp = _audit_step("post_alien", ahp)
	logs.append_array(XRaceBattle.round_end(self))  # endTurn 的种族包装：毒鸡汤结算、残响交接
	if aud:
		ahp = _audit_step("post_race", ahp)
	XYunshang.end_turn(self)  # 云裳 endTurn 包装：六衡裁身回合末清除
	XTusu.end_turn(self)  # 屠苏 endTurn 包装（原 endTurn 之后）：挫势到期
	XShieldLedger.round_end()  # 护盾账本 endTurn 包装（原 endTurn 之后）：撤销到期来源、衰减
	XBinding.end_turn()  # 绑定 endTurn 包装（原 endTurn 之后）：剩余充能交给角色模块，清零
	logs.append_array(XTusu.take_logs())  # 屠苏回合末释放支援的命中
	logs.append_array(XXuanBattle.take_logs())
	XGuyu.end_round()  # 谷雨 endTurn 包装（原 endTurn 之后）endRound：花期到期收束
	if aud:
		ahp = _audit_step("post_other", ahp)
	logs.append_array(XTianqiQiyinEffects.end_turn(self))  # 天启篇七印装备：疫结算与传染、各计时
	if aud:
		ahp = _audit_step("post_qiyin", ahp)
	XTianqiAffixBattle.end_turn(self)  # 天启篇词条：破绽、压制计时；新异化词条：临终必死、带毒续毒
	XTianqiWeakAffix.turn_end(self)  # 天启篇弱者专属词条：每自然回合次数清零、受邀标签摘掉
	logs.append_array(XTianqiWeakB3B.take_logs(self))  # 卡 3B（T911）：沙和尚补放的乱舞、摇光破盾回的 TP
	logs.append_array(XTianqiWeakB3A.take_logs(self))  # 卡 3A（T905）：杰诺撑过昏迷的回血
	XTianqiElements.end_turn(self)  # 天启篇元素重做：回合末清虚空吞没、弱点暴露
	XTianqiRunewordSigs.end_turn(self)  # T680（2L～2O 符文之语招牌回合计时递减与到期清除）
	logs.append_array(XTianqiBrandRealm.end_turn_cleanse(self))  # T681（3C 境支涤尘）：回合末 15% 几率自身清除 1 个可清除减益（西游档／关开关为空）
	XTianqiOrbSets.end_turn(self)  # T764（宝珠共鸣寒渊／雷鸣／曜岳回合计时递减与到期清除）
	XTianqiSuits.end_turn(self)  # T778（2D 招牌套：冰冷减速／云压／龙人双攻／玄女神赐回合递减）
	logs.append_array(XTianqiAbyssWeapons.end_turn(self))  # T932 怒龙之咬
	XTianqiBreaker.end_turn(self)  # T773 C2（破印兵器）：上回合滚存、急影过期、星标与元素减抗递减
	logs.append_array(XTianqiAlienAffix.take_logs(self))  # 天启篇新异化词条：临终
	if aud:
		ahp = _audit_step("post_alien_affix", ahp)
	logs.append_array(XGuyu.take_visuals())  # 谷雨 queueVisual：回合末扣血引起的归根反馈（画面）
	logs.append_array(XTianqiHorsemen.end_turn(self))  # 天启四骑士：死期带走、灼烧、疫病、不服、终末
	if aud:
		ahp = _audit_step("post_horsemen", ahp)
	logs.append_array(XTianqiFamineAlien.end_turn(self))  # 天启篇饥荒线异化：化形熬夜者扣 TP
	logs.append_array(XTianqiPlagueAlien.end_turn(self))  # 天启篇瘟疫线异化：中毒扣血、传染、减益回合
	if aud:
		ahp = _audit_step("post_plague", ahp)
	logs.append_array(XTianqiDeathAlien.end_turn(self))  # 天启篇死亡线异化：死期带走、丧钟倒数
	if aud:
		ahp = _audit_step("post_death", ahp)
	logs.append_array(XRiftAlien.end_turn(self))  # 漩涡阶段异化：毒腺中毒扣血、丧钟倒数
	if aud:
		ahp = _audit_step("post_rift", ahp)
	logs.append_array(XTianqiXinmoTraits.end_turn(self))  # 天启篇心魔特点（T318）：骨裂倒计时、逆流冲刷
	if aud:
		ahp = _audit_step("post_xinmo", ahp)
	logs.append_array(XTianqiQiling.end_turn(self))  # 法宝浸染器灵（T599）：回合末
	XFleeSpirit.check_after_step(self)
	logs.append_array(XFleeSpirit.take_logs(self))  # T787：回合末持续伤害触发半血炼化或致死逃跑
	logs.append_array(XXmasMountBattle.present(self, XXmasGearBattle.turn_end(self)))  # T802 接 F 挂点 6：姜饼人回血、冬青棘环周期
	logs.append_array(XXmasMountBattle.turn_end(self))  # T802 圣诞G：礼物雨（排在回合末各人状态递减之后，两回合是整两回合）
	XXmasStockingBattle.turn_end(self)  # T802：平安夜先手只管标记的那一回合
	logs.append_array(XXmasMountBattle.take_logs(self))
	logs.append_array(XTianqiHorsemen.settle(self))  # 天启四骑士：回合末各种持续掉血都跑完再收倒下、转阶段（T1031）
	_sync_orders(before, false)
	resolve_collapses()
	if aud:
		_audit_step("post_other", ahp)
		XTianqiHpAudit.close_turn_of(self)  # T538：逐只对总账
	return logs


## 单个战斗者的 onTurnEnd。krz 前后各标一次 dirty，中间 regenerateAll 已 refresh（活着时）。
func turn_end_battler(b: XBattler, logs: Array) -> void:
	_turn_end_battler_body(b, logs)
	XTianqiMaSpar.refill(self)


func _turn_end_battler_body(b: XBattler, logs: Array) -> void:
	var aud := end_turn_audit and b is XEnemy
	var aud_actor := end_turn_audit and b is XActor
	var ahp := _audit_enemy_hp() if aud else 0.0
	b.runtime_result = XResourceContext.empty_result()  # Game_Battler.onTurnEnd 首句 clearResult（之前去掉的状态这时起可以再附加）
	b.guarding = false
	b.param_mark_dirty()
	if b.is_alive():
		b.param_refresh()
		if aud:
			ahp = _audit_step("battler_refresh", ahp)
		var n0 := logs.size()
		XExtDot.tick(self, b, logs)  # YEP_X_ExtDoT：regenerateAll 开头的持续伤害／再生（先于 HP 再生率）
		var n0e := logs.size() if (aud or aud_actor) else -1  # T538：元素效果跳伤的日志从这里开始
		XTianqiElementEffects.tick_dot(self, b, logs)  # 天启篇元素效果（T480）：灼烧、寄生跳伤（状态递减之前；西游档没有记账）
		if aud:
			ahp = _audit_step("extdot", ahp, logs, n0, n0e)
			_audit_log_states("extdot", logs, n0)
		elif aud_actor:
			XTianqiHpAudit.step_of(self, "actor_extdot", logs, n0, n0e, "out_budget")  # T538 P2-1：我方寄生跳伤给敌人回血等，单记不混进 battler_refresh
		if b.is_alive():
			var rpre: Dictionary = XTianqiHpAudit.regen_pre_of(self, b) if aud else {}  # T538：再生两侧估值（只读）
			var nr := logs.size()
			_regenerate(b, logs)  # 原 regenerateAll 自带 isAlive：被 DoT 打倒就不再生了
			if aud:
				XTianqiHpAudit.regen_post_of(self, b, rpre, logs, nr)  # T538：再生只记一次净写回
				ahp = _audit_step("regen", ahp)
		elif aud:
			XTianqiHpAudit.check_d273_dead_of(self, b)  # T538 P2-3：火海 243 等在 extdot 打死敌人时也验 D273
		_tick_states(b, 2)
		XTianqiOldSkills.zhang_stuck(self, b)  # T1025：他从不行动，按行动计时的控制、封招每回合算一次
		if aud:
			ahp = _audit_step("tick_states", ahp)
	# Custom Regenerate → Custom Turn End（regenerateAll 外层与 onTurnEnd 不看存活，倒下的也跑）
	# 叠毒等 Regenerate 脚本的扣血按状态各弹一次字（regenerateStateEffects 每个状态 clearResult → eval → startDamagePopup）
	# regenerateStateEffects：进去时活着、脚本后倒下就 performCollapse（叠毒脚本弹字后自己也调一次），紧跟这次弹字；同一次倒下只记一条
	var alive := [b.is_alive()]
	var collapse := func() -> void:
		if alive[0] and b.is_dead():
			alive[0] = false
			logs.append({"type": "collapse", "target": b, "views": views([b])})
	var emit := func(entry: Dictionary) -> void:
		entry.views = views([entry.target])
		logs.append(entry)
		collapse.call()
	var n1 := logs.size()
	XStateEffects.run("regenerate", b, {"random": _rule(), "variables": vars(), "emit": emit})
	collapse.call()
	if aud:
		ahp = _audit_step("state_regen", ahp, logs, n1)
		_audit_log_states("state_regen", logs, n1)
	elif aud_actor:
		XTianqiHpAudit.step_of(self, "actor_state_regen", logs, n1, -1, "out_budget")
	var n2 := logs.size()
	XStateEffects.run("turn_end", b, {"emit": emit})
	if aud:
		ahp = _audit_step("state_turn_end", ahp, logs, n2)
		_audit_log_states("state_turn_end", logs, n2)
	elif aud_actor:
		XTianqiHpAudit.step_of(self, "actor_state_turn_end", logs, n2, -1, "out_budget")
	b.decay_shield()  # ShieldSystem 包在 regenerateAll 最外层，倒下的也衰减
	b.param_mark_dirty()
	XMira.turn_end(self, b, logs)  # 米拉 Game_Actor.onTurnEnd 包装（之后）：不灭龙血回 5%
	XGarou.turn_end(b)  # 饿狼 Game_Actor.onTurnEnd 包装（之后）：清本回合受过伤、琦玉模式
	if aud:
		_audit_step("battler_other", ahp)


## 无界面测试用：跑完一整个回合。commands: actor -> [技能, 目标]（[null, null] 表示放弃）。
func run_turn(commands: Dictionary) -> Array:
	var logs := run_events() if turn == 0 else []
	start_turn()
	XTianqiWeakClear.note_slots(state)  # 天启篇全弱者通关资格：每回合开头记出战栏（助力位不行动也在吃光环）
	logs.append_array(take_turn_start_logs())
	var first := true
	while true:
		var u := next_subject()
		logs.append_array(run_events(u if first else null))
		first = false
		if u == null or is_over():
			break
		var cleared := take_cleared(u)  # 只调一次：它会记「首位这一格已清过」
		var fit := [] if cleared else brand_forced(u)  # 天启篇烙印发作：排在给定指令之前
		var roar := [] if cleared or not fit.is_empty() else XTianqiFukong.auto_roar_command(self, u)  # T647（5.3 挂点 3）：受控自动咆哮
		var cmd: Array = [null, null] if cleared else (fit if not fit.is_empty() else (roar if not roar.is_empty() else ((commands[u] if commands.has(u) else decide(u)) if u is XActor else decide(u))))
		logs.append_array(act(u, cmd[0], cmd[1]))
	if not is_over():
		logs.append_array(end_turn())
		logs.append_array(run_events(null, true))
	return logs


# ---- 敌群事件（Game_Troop.setupBattleEvent / meetsConditions；YEP_BattleEngineCore + OTB 的强制行动）----
## 正式版在 start/turn/turnEnd 阶段每次 update 都检查：开战（第 0 回合）、每回合开始（OTB startTurn 已取出首位行动者）、
## 每次行动结束后、回合最后一人之后、回合结束（turn_end）。一次检查里依次执行所有满足条件的页（每页执行完再找下一页；
## span 2「瞬间」的页每次检查最多一次，避免条件一直成立时死循环）。
## first_subject：回合开始时已取出的首位行动者；它被强制行动时本回合的普通行动被清掉（见 _cleared / cleared_action）。
## 页内指令由 XBattleEventRunner（共用核心 MVEventCore）执行，没翻译的指令记入 troop_event_skipped。返回已提交的记录。
## 遇到 101 文字时停在游标处：记录最后一条是 {type: "message", msg, token}，is_event_waiting() 为 true，
## 画面显示完调 resume_event(token, 应答) 续上（同 MV 消息忙时 BattleManager 不推进）；等待中不能开始新的检查。
## 与源一致，选页时就提交 span≤1 的 event flag；等待中不重新选页，span 1 只在 start_turn 清除。
func troop_events(first_subject: XBattler = null, turn_end := false) -> Array:
	if is_event_waiting():
		return []
	_check = {"first": first_subject, "turn_end": turn_end, "moment": {}, "guard": 0}
	_drain_rounds = 0
	return _drive_events()


## T574（O-681）：敌群事件／预约公共事件里每做完一次 339 强制行动，解释器先停住（同 MV command339 的 setWaitMode('action')：
## 原版等这次行动演完才往下执行），画面演完这一次再续上。原来一次检查里的几次强制行动（如朵莉亚「逐浪」预约的公共事件 1222
## 接连强制放 8151、8153）都在同一帧整段算完，四倍速下一帧三四百毫秒。停住时没有新记录、不选页、不碰战斗状态，续上就从下一条指令
## 接着执行，所以结算的次序、记录与原来一条不差，只是分到了几帧里。只有开了 yield_forced 的宿主（战斗画面 XBattleScene）会停；
## 无界面的 run_events 与直接调 troop_events 的测试、虚拟玩家照旧一次跑完。回退：FORCE_YIELD = false（同原来，一帧算完）
static var FORCE_YIELD := true
var yield_forced := false

## 画面确认消息后续上游标；token 不对（重复确认、上一场战斗的消息）时什么也不做
func resume_event(token: int, response = null) -> Array:
	if _waiting.is_empty() or int(_waiting.token) != token:
		return []
	if bool(_waiting.get("yield", false)):
		_waiting = {}  # 强制行动之后的停顿（FORCE_YIELD）：原来这里不停，直接接着跑；不走下面 340 之后的分支（那是文字确认后的规矩）
		return _drive_events()
	if aborted:
		# 340 之后显示的文字：确认后敌群解释器不再更新（BattleManager 只走 checkAbort），本页后面与上层公共事件都不执行
		_clear_event_cursor()
		return []
	var frame: MVEventCore = _waiting.frame
	_waiting = {}
	frame.resume(response)
	return _drive_events()


func is_event_waiting() -> bool:
	return not _waiting.is_empty()


## 等待中的消息 {token, msg}；不在等待时为空。强制行动之后的停顿（FORCE_YIELD）是 {token, msg: {}, yield: true}，不显示文字，直接 resume_event
func event_waiting() -> Dictionary:
	if _waiting.is_empty():
		return {}
	if bool(_waiting.get("yield", false)):
		return {"token": _waiting.token, "msg": {}, "yield": true}
	return {"token": _waiting.token, "msg": _waiting.msg}


## 无界面宿主：检查一次敌群事件，消息由 message_responder 应答（未设置时确认），一直执行到这次检查结束
func run_events(first_subject: XBattler = null, turn_end := false) -> Array:
	var logs := troop_events(first_subject, turn_end)
	while is_event_waiting():
		var w := event_waiting()
		if bool(w.get("yield", false)):
			logs.append_array(resume_event(int(w.token)))
			continue
		var response = message_responder.call(w.msg) if message_responder.is_valid() else w.msg.get("default", null)
		logs.append_array(resume_event(int(w.token), response))
	return logs


var _drain_rounds := 0


func _drive_events() -> Array:
	if not end_turn_audit:
		return _drive_events_body()
	XTianqiHpAudit.begin_event_of(self)  # T538 P1-2：敌群事件与强制行动分段记账
	var out := _drive_events_body()
	XTianqiHpAudit.end_event_of(self)
	return out


func _drive_events_body() -> Array:
	var logs := []
	var pages: Array = XDB.rec("Troops", troop_id).get("pages", [])
	while not _check.is_empty():
		if aborted and _runner == null:
			break  # 340 之后 checkBattleEnd 返回 true（或下一帧只走 checkAbort），不再取预约公共事件和别的页
		_take_state_reserves()
		for p in XStateEffects.take_forces():
			logs.append_array(_force_action(p, _check.get("first")))  # queueForceAction：预约事件优先，跑 339（倒下了就不行动）
		logs.append_array(XTianqiHorsemen.settle(self))  # 天启四骑士：强制行动、公共事件里打掉的血也在这里收（T1031）
		if _runner == null: _runner = XBattleCommonEvent.take(self)  # setupBattleEvent：预约的公共事件（技能／物品效果 44）先于敌群页
		if _runner == null:
			if is_over() or int(_check.guard) > pages.size():
				break
			_check.guard = int(_check.guard) + 1
			var found := -1
			for i in range(pages.size()):
				if not _event_flags.has(i) and not _check.moment.has(i) and _page_meets(pages[i], bool(_check.turn_end)):
					found = i
					break
			if found < 0:
				# 追加的强制行动／预约在这一轮里又排了新的：接着跑到队列空（上限防止暴击必追加的死循环）
				if XStateEffects.FIX_FORCE_DRAIN and XStateEffects.has_pending_forces() and _drain_rounds < 50:
					_drain_rounds += 1
					_check.guard = int(_check.guard) - 1
					continue
				break
			if int(pages[found].get("span", 0)) <= 1:
				_event_flags[found] = true
			else:
				_check.moment[found] = true
			_runner = XBattleEventRunner.new(self, pages[found].get("list", []), _check.first)
			_runner.set_meta("page", found)
		var ce_batch := CMD313_BATCH and _runner.has_meta("common_event") and int(_runner.get_meta("common_event")) in [2478, 2479, 2480, 2481, 2482] and state != null and not XTianqi.active(state)
		var _t774_hold_prev := XActor._hold_on
		if ce_batch:
			if XActor.SKILLS_HOLD:
				XActor._hold_on = true
			XActor.batch_begin()
		var r := _runner.advance()
		if ce_batch:
			XActor.batch_end()
			if not _t774_hold_prev and XActor._hold_on:
				XActor.hold_off()
		var rl := _runner.take_logs()
		logs.append_array(rl)
		if end_turn_audit:
			XTianqiHpAudit.event_runner_logs_of(self, rl, str(r.kind) == "forced_action")
		match str(r.kind):
			"message":
				if aborted:
					abort_yield = true  # 340 之后停在文字上
				_event_token += 1
				_waiting = {"token": _event_token, "frame": _runner.waiting_frame(), "msg": r.msg}
				logs.append({"type": "message", "msg": r.msg, "token": _event_token})
				return logs
			"forced_action":
				if FORCE_YIELD and yield_forced:
					_yield_token -= 1
					_waiting = {"token": _yield_token, "yield": true}
					return logs
			_:
				for sk in _runner.skipped:
					if _runner.has_meta("common_event"): common_event_skipped.append("%d %s 公共事件%d" % [int(sk.code), str(sk.text), int(_runner.get_meta("common_event"))])
					else: troop_event_skipped.append("%d %s 第%d页" % [int(sk.code), str(sk.text), int(_runner.get_meta("page")) + 1])
				_runner = null
				logs.append_array(_take_pending_force())
	_runner = null
	_check = {}
	return logs


## 退出战斗、重新开战：游标、等待中的消息全部作废
func _clear_event_cursor() -> void:
	_runner = null
	_check = {}
	_waiting = {}
	pending_force = {}


## Scene_Battle.terminate → $gameTroop.onBattleEnd：敌群留在 $gameTroop 里，onBattleEnd 让隐藏成员出现（appear），状态不动；
## 地图上的条件分歧「敌人」读这份（XState.last_troop，不存档）。隐藏成员 is_dead 为 false，原版隐藏时也加不上状态（isStateAddable 要 isAlive），出现后即活着
func _record_last_troop() -> void:
	var out := []
	for e in enemies:
		out.append({"dead": e.is_dead(), "states": e.state_ids.duplicate()})
	state.last_troop = out


## $gameTroop.members()[i]（含隐藏成员）
func enemy_at(i: int) -> XEnemy:
	return enemies[i] if i >= 0 and i < enemies.size() else null


## iterateEnemyIndex：-1 为全体成员（含隐藏），否则该序号
func _enemy_slots(i: int) -> Array:
	if i < 0:
		return range(enemies.size())
	return [i] if i < enemies.size() else []


## 敌人变化的记录：稳定 slot、前后读数（画面按记录刷新同一个成员，不再执行规则）
func _enemy_change(kind: String, slot: int, before: Dictionary) -> Dictionary:
	var e: XEnemy = enemies[slot]
	return {"type": "enemy_change", "kind": kind, "slot": slot, "target": e, "before": before, "after": _enemy_reading(e),
		"views": views([e])}


func _enemy_reading(e: XEnemy) -> Dictionary:
	return {"enemy_id": e.enemy_id, "name": e.display_name(), "hidden": e.hidden, "hp": e.hp, "mp": e.mp, "tp": e.tp,
		"states": e.state_ids.duplicate()}


## 334 敌人完全回复（Game_BattlerBase.recoverAll：清状态、HP/MP 回满；TP、buff 不变；隐藏成员也回复，仍隐藏）。
## krz 能力值缓存：回满读的是缓存里的上限——状态 77 使最大 HP ×0.8 后已读过上限时，清掉 77 仍按旧上限回满；336 变身后
## 缓存还没重算时按变身前的上限（玉皇 466 变 538 后 1399 的 334 按 466 的上限回满）。随后的 refresh 才消费此前的 dirty。
func enemy_recover_all(index: int) -> Array:
	var out := []
	for i in _enemy_slots(index):
		var e: XEnemy = enemies[i]
		var before := _enemy_reading(e)
		# Boss recoverAll can re-add armor: keep that nested duration in this battle's rule stream.
		var resources := _operation_resources(e)
		var previous := e.lifecycle_context
		e.lifecycle_context = resources.state_context(e)
		e.recover_all()
		e.lifecycle_context = previous
		_finish_lifecycle_operation(resources, e)
		_refresh_battler(e)
		e.refresh_passive()
		out.append(_enemy_change("recover", i, before))
	return out


## 335 敌人出现（Game_Enemy.appear）：只去掉隐藏标记，HP/MP/TP/状态不变（死亡的出现后仍死亡），再 makeUniqueNames。
## 行动顺序不当场改：冻结源 AB_EnemyBook 盖掉了 OTB 的 appear 入队，出现的成员到下次重建 next 队列才排进（首次行动在下下回合）。
func enemy_appear(index: int) -> Array:
	var out := []
	for i in _enemy_slots(index):
		var e: XEnemy = enemies[i]
		var before := _enemy_reading(e)
		e.hidden = false
		make_unique_names()
		out.append(_enemy_change("appear", i, before))
	return out


## 336 敌人变身（Game_Enemy.transform）：原地换数据身份，HP/MP 按绝对值保留后截到新上限，TP、状态、buff 不变，
## 不重新抽神话、等级，不走开战流程；原名变了就清字母，再 makeUniqueNames。
## 本工程敌人在轮到时才决定行动（decide），变身后轮到时自然按新形态选招，不另生成待行动。
## CodexBossDifficulty 在原变身前重判Boss，原流程后按当前回合同步2651；人数保留开战快照。
## krz 能力值缓存不随变身清空（变身不标 dirty，内部 refresh 只截资源）：读过的格子留旧形态的值，截 HP 也按缓存上限。
func enemy_transform(index: int, enemy_id: int) -> Array:
	var out := []
	var e := enemy_at(index)
	if e == null or XDB.rec("Enemies", enemy_id).is_empty():
		return out
	var before := _enemy_reading(e)
	var old_name := e.original_name()
	e.boss_difficulty_boss = XEnemy.boss_id(enemy_id)
	XTianqiCombat.keep_floor(e)  # T285 r2（P2-3）：守层者残血变身后暴击闪避仍按原层段（非楼层地图进战也不掉回第一档）
	var line_growth := XTianqiEnemyLine.transform_growth(e)  # T993
	var anchor := XGuardianRework.transform_before(e)  # T317：天启篇守层者变身按本层出伤、能力值不跳（变身前原数据 ÷ 新记录）
	e.enemy_id = enemy_id
	XGuardianRework.transform_after(e, anchor)
	XTianqiEnemyLine.apply_transform(self, e, line_growth)  # T993：变身后的样子也照表写，没写沿用变身前那一行
	XXmasTrial.after_transform(self, e)  # T843：圣诞第三档入魔的生命系数（非洪荒）
	if not e.boss_difficulty_boss and XGuardianRework.transform_floor(e) > 0:
		e.boss_difficulty_boss = true  # T323（T322 核查 P2-1）：天启篇守层者变身成不在首领表的号（30 层→538）仍按首领（首领规则、减益减半、击晕豁免、首领状态栏）；西游档、开关关时 transform_floor 为 0，照原版
	if e.original_name() != old_name:
		e.letter = ""
		_letters.erase(e)
	e.refresh_passive()
	_refresh_battler(e)
	e.sync_boss_armor(turn > 0 and turn % 2 == 0, _rule())
	make_unique_names()
	out.append(_enemy_change("transform", index, before))
	return out


## Game_Troop.makeUniqueNames：出现着（isAlive）且还没字母的成员按原名（originalName，神话带前缀）依次分配 Ａ Ｂ Ｃ…；
## 同名已分配 2 个以上时才显示字母（plural）
func make_unique_names() -> void:
	const TABLE := "ＡＢＣＤＥＦＧＨＩＪＫＬＭＮＯＰＱＲＳＴＵＶＷＸＹＺ"
	for e in enemies:
		if e.is_alive() and not _letters.has(e):
			var n: String = e.original_name()
			var k := int(_names_count.get(n, 0))
			_letters[e] = TABLE[k % TABLE.length()]
			_names_count[n] = k + 1
	for e in enemies:
		if _letters.has(e) and int(_names_count.get(e.original_name(), 0)) >= 2:
			e.letter = _letters[e]


## 313 [0 固定／1 变量, 角色（0 全队）, 0 附加／1 解除, 状态]（command313 / iterateActorEx：全队是战斗成员）
## O-563（T135 奈叶领域开战卡）：原版 command313 每人只 addState／removeState 再 clearResult，不另外 refresh
## （addState 里的 refresh 还被 _Fix_StackOverflow 的锁压住；removeState 只在有该状态时 refresh，这两处 add/remove 自己已照做）。
## 重制原先每人再整套 refresh 一次：领域 CE2478 先拿 8 个状态（开战时一个都没有）再加 8 个，五人就是 80 次多余的 refresh，
## 装备、被动多的存档开战一顿。true＝照原版不另外 refresh；false＝每人再 refresh 一次（原来的做法）
static var CMD313_NO_EXTRA_REFRESH := true
## T774（奈叶进阶开场卡，仅西游档生效）：全队 313（如领域 CE2478／2479）进入 XActor.batch_begin／end，
## 且在开战阶段即打开 XActor._hold_on，复用技能表、特性表与卸装检查；false 回退。
static var CMD313_BATCH := true
## team：对象是全队时谁收得到（T902 烙印不合群由事件游标先过滤）
func _change_actor_state(p: Array, team: Array = actors, by = null) -> void:  # by：放招预约这个公共事件的人（T1012）
	var id := int(p[1]) if int(p[0]) == 0 else int(state.variable(int(p[1])))
	var targets: Array = team.duplicate() if id == 0 else []
	if id > 0:
		var a := state.actor(id)
		if a != null:
			targets = [a]
	var batched := CMD313_BATCH and XActor._batch_depth == 0 and targets.size() > 1 and state != null and not XTianqi.active(state)
	if batched:
		XActor.batch_begin()
	for a in targets:
		if int(p[2]) == 0:
			XTianqiSkills.put_own_state(by, a, int(p[3]), func(): sequence_add_state(a, int(p[3])))
		elif a.is_state_affected(int(p[3])):
			_state_remove(a, int(p[3]))
		if not CMD313_NO_EXTRA_REFRESH:
			_refresh_battler(a)
		a.runtime_result = XResourceContext.empty_result()  # command313 每人最后 actor.clearResult()：刚解除的状态之后的行动里可以再附加（参照 recast_skill_learned）
	if batched:
		XActor.batch_end()


func _page_meets(page: Dictionary, turn_end: bool) -> bool:
	if page.get("xmas_live_boss", false) and not enemies[0].is_alive():
		return false
	var c: Dictionary = page.get("conditions", {})
	if not (c.get("turnEnding", false) or c.get("turnValid", false) or c.get("enemyValid", false) or c.get("actorValid", false) or c.get("switchValid", false)):
		return false
	if c.get("turnEnding", false) and not turn_end:
		return false
	if c.get("turnValid", false):
		var a := int(c.turnA)
		var b := int(c.turnB)
		if b == 0 and turn != a:
			return false
		if b > 0 and (turn < 1 or turn < a or turn % b != a % b):
			return false
	if c.get("enemyValid", false):
		var idx := int(c.enemyIndex)
		if idx >= enemies.size() or enemies[idx].hp_rate() * 100.0 > float(c.enemyHp):
			return false
	if c.get("actorValid", false):
		var actor := state.actor(int(c.actorId))
		if actor == null or actor.hp_rate() * 100.0 > float(c.actorHp):
			return false
	if c.get("switchValid", false) and not state.switch(int(c.switchId)):
		return false
	return true


## 339 [敌我(0 敌人/1 角色), 敌人序号（<0 全体）或角色 ID, 技能, 目标(-2 上次目标、-1 随机、≥0 序号)]：
## 不在阵亡状态的才行动（Game_Interpreter.command339）；Game_Battler.forceAction 不检查能否使用（Game_Action._forcing），
## 行动后 onAllActionsEnd（行动结束的状态回合）；OTB 不计入本回合行动次数。
## from_event：公共事件、敌群事件的 339 指令排出来的才是 true；状态脚本、暴击追加排进来的（take_forces）是 false
func _force_action(p: Array, first_subject: XBattler, from_event := false) -> Array:
	var users := []
	if int(p[0]) == 0:
		if int(p[1]) < 0:
			users = enemies.duplicate()
		elif int(p[1]) < enemies.size():
			users = [enemies[int(p[1])]]
	else:
		var a := state.actor(int(p[1]))
		if a != null and actors.has(a):
			users = [a]
	var logs := []
	var skill := XDB.rec("Skills", int(p[2]))
	if int(p[0]) == 0 and not users.is_empty():
		skill = XDB.foe_skill(int(p[2]))  # 敌人强制行动按敌方视角（T549 R1 P1-1）
	if int(p[0]) == 1 and TQ_COPY_IDS.has(int(p[2])) and XTianqi.active(state):
		var used := int(tq_copy_uses.get(int(p[2]), 0))
		if used >= TQ_COPY_MAX:
			return logs
		tq_copy_uses[int(p[2])] = used + 1
	for u in users:
		if u.is_dead() or skill.is_empty() or not XTianqiOldSkills.force_ok(self, u, int(p[2])):
			continue
		if from_event and XTianqiWeakB3B.mutes(self, u, int(p[2])):  # 弱者专属词条 虎姐「返场」（T911）：说唱改在挨打后
			continue
		if TQ_COPY_IDS.has(int(p[2])):
			XTianqiRelicFx.copied(self, u)  # T1022 亲热天堂
		if from_event:
			XTianqiSkills.force_cut_begin(self, u, int(p[2]))  # T870：祈求者连放牌带出来的招打折；连放中途暴击追加的不打折；西游档不进
		logs.append_array(_forced_run(u, skill, _forced_target(u, skill, int(p[3])), first_subject))
		XTianqiSkills.force_cut_end()
	return logs


## processForcedAction：事件里脚本强制的行动在事件跑完后的下一帧执行（currentAction 是 splice 进去的那个；行动者本回合已行动完，
## _actions 原本是空的）。目标照 decideRandomTarget 随机（targets_for 取数）。倒下了就不行动（startAction 前 action.isValid 不成立）。
func _take_pending_force() -> Array:
	if pending_force.is_empty():
		return []
	var f := pending_force
	pending_force = {}
	var u: XBattler = f.user
	var skill := XDB.skill_for(u, int(f.skill))  # 敌人按敌方视角（T549 R1 P1-1）
	if u.is_dead() or skill.is_empty() or is_over():
		return []
	return _forced_run(u, skill, null, null)


## 强制行动的一次结算（339，以及脚本里的 BattleManager.forceAction，见 pending_force）
func _forced_run(u: XBattler, skill: Dictionary, target: XBattler, first_subject: XBattler) -> Array:
	if not end_turn_audit:
		return _forced_run_body(u, skill, target, first_subject)
	XTianqiHpAudit.begin_act_of(self, u, skill, true)  # T538 P1-2：强制行动归入 action 栏并按招式打标
	var out := _forced_run_body(u, skill, target, first_subject)
	XTianqiHpAudit.end_act_of(self, out)
	return out


func _forced_run_body(u: XBattler, skill: Dictionary, target: XBattler, first_subject: XBattler) -> Array:
	var logs := []
	XTianqiEnemyAI.note_decision(self, null, [])  # 天启篇六维（T277 P2-3）：强制行动不是 decide 来的，不套六维点名
	if u == first_subject:
		_cleared[u] = true
	var before := _movable_snapshot()
	XTianqiBrand.act_begin(self)  # 天启篇烙印灼痕：强制行动也算一次行动
	var next_prev := XTianqiSkills.next_begin(self, u, {})  # T952：强制行动不吃也不耗「下一击」
	XTianqiXinmoTraits.act_begin(self, u, skill)  # 天启篇心魔特点（T318／T319）：强制行动也算一次行动
	XTianqiSuitFixed.begin_action(self, u)  # T721 R2（P1-2）：强制行动建 #24 饮魔行动帧，收尾确认序列延迟阵亡
	XTianqiSuits.begin_action(self, u, skill, true)  # T778 R1（P1-1）：强制行动建招牌套外层帧，与末尾 end_action 成对收尾
	var xmas_frame := XXmasMountBattle.forced_begin(self)  # T802 R1（P2-1）：强制行动也开新行动帧（之影同目标至多一段、鹿角每次敌方行动顶一次），收尾还原
	XTianqiXinmoTraits.mirror_note(self, u, skill)  # 影劫（T323）：强制行动不看能不能动，照记
	skill = XTianqiWeakB5A.view(self, u, XTianqiWeakB1C.view(self, u, XTianqiWeakAffix.skill_view(skill, u)))  # 天启篇弱者专属词条批 1：本人投影（范围）；卡 1C（T857）此刻的形态
	XTianqiWeakAffix.root_begin(self, u, skill)  # 天启篇弱者专属词条：强制行动也是一根（不重置每回合次数）
	XNanoha.begin(self)
	var chain_step: int = 1 if XStateEffects.CHAIN_SKILLS.has(int(skill.get("id", 0))) else 0  # rules9 审查 39 P3-6：只有 5576／5577 自己打出的这一击算防连锁，别的强制行动不算
	XStateEffects.chain_depth += chain_step
	logs.append_array(execute(u, skill, target, true))
	XStateEffects.chain_depth -= chain_step
	XNanoha.end_execute(self)
	XTianqiWeakAffix.set_kind(self, XTianqiWeakAffix.FOLLOW)
	logs.append_array(XXuanBattle.take_logs())  # 璇：换宿主、定星的台词
	logs.append_array(XTusu.end_action(self, u, skill))  # 屠苏 endAction 包装（同 act 的次序）：强制行动也消费锁定、和鸣，持武者放剑气／镇魂（审查第 26 期 P3-1）
	logs.append_array(XXuanBattle.end_action(self, u, skill))  # 璇 endAction 包装（同 act 的次序）
	XGuyu.end_action()  # 谷雨 endAction 包装（同 act 的次序，在屠苏之后）：结束行动事件，代命成立就归根
	logs.append_array(XGuyu.take_visuals())
	XHubris.end_action(self, u, true)  # 狂妄／心钢 endAction 包装（同 act 的次序，在谷雨之内）：强制行动不计行动、不减蓄力
	XHeartsteel.end_action(u, true)
	logs.append_array(XGarou.finish(self, u, skill))
	logs.append_array(XRimuru.finish_action(self, u, skill))
	logs.append_array(XSukuna.finish(self, u, skill, true))
	logs.append_array(XYomiJingliu.j_finish(self, u, skill))
	logs.append_array(XRaven.finish(self, u, skill))
	logs.append_array(XYunshang.finish(self, u, skill))
	XRaceBattle.finish(self, logs)
	XCat.end_action(self, u, skill)
	XAlienBattle.finish(self, logs)
	XMira.pay_hp(u, skill)
	_tick_states(u, 1)
	_mastery_end(u, logs)
	XMira.liberate(self, u, skill)
	XNanoha.finish(self, u)
	logs.append_array(mark_views(XGuyu.after_action(self, u, skill)))  # 谷雨 endAction 包装 afterAction：强制行动也触发花期绽放（同 act，在奈叶之后）
	logs.append_array(XTianqiWeakAffix.root_end(self, u))  # 天启篇弱者专属词条：强制行动这一根收尾
	XTianqiSkills.next_end(self, u, next_prev, false)  # T952：同 act，收根之后
	XTianqiSuitFixed.end_action(self, u)  # T721 R2（P1-2）：强制行动收尾确认 #24 饮魔序列延迟阵亡并弹出帧
	XTianqiSuits.end_action(self, u, skill, true, false)  # T778 R1（P1-1）：强制行动成对收招牌帧，杜绝帧深度残留
	XTianqiSkills.clear_main(u)  # T643 修 T642 P2-1：强制行动收尾清主目标，防止残留污染后续 AI 预演
	logs.append_array(XTianqiBrand.take_logs(self))  # 天启篇烙印灼痕：满了的那一行、当场开始的发作
	logs.append_array(XTianqiXinmoTraits.take_logs(self))  # 天启篇心魔特点（T318）：骨裂叠层／震散；排在烙印之后，「印纹发亮」先于「借势同堕」（T323）
	logs.append_array(XXmasMountBattle.forced_end(self, xmas_frame))  # T802 R1（P2-1）：本次强制行动的之影、鹿角、平安夜记录随它出，不滞留
	_sync_orders(before, true)
	return logs


## 333 [敌人序号（<0 全体）, 0 附加／1 解除, 状态]（Game_Interpreter.command333 / iterateEnemyIndex）：
## 附加照 Game_Battler.addState（同行动序列 ADD STATE），解除照 removeState。十层守层者（敌群 69）第 1 回合给自己加 44「再次行动」。
func _change_enemy_state(p: Array) -> void:
	var targets: Array = enemies.duplicate() if int(p[0]) < 0 else ([enemies[int(p[0])]] if int(p[0]) < enemies.size() else [])
	for e in targets:
		if int(p[1]) == 0:
			sequence_add_state(e, int(p[2]))
		elif e.is_state_affected(int(p[2])):
			_state_remove(e, int(p[2]))
		# 补的截资源对应 addState／removeState 内部的 refresh，原版在 krz 标 dirty 之前：不能当场消费刚标的 dirty
		var dirty: bool = e.param_dirty
		e.param_dirty = false
		_refresh_battler(e)
		e.param_dirty = dirty


## Game_Action.setTarget 的序号按 smoothTarget（该序号不是活着的就取第一个活着的；对阵亡者的技能按 smoothDeadTarget）；
## -1 交给 targets_for 随机。没出现的隐藏敌人既不算活着也不算阵亡，两边都不选。
func _forced_target(u: XBattler, skill: Dictionary, index: int) -> XBattler:
	if index == -1:
		return null
	if index == -2:
		index = u.last_target_index
	var scope := int(skill.get("scope", 1))
	var foe_side := scope <= 6
	var unit: Array = (enemies if u.is_actor() else actors) if foe_side else (actors if u.is_actor() else enemies)
	var dead_ok := [9, 10].has(scope)
	var fits := func(b: XBattler) -> bool: return b.is_dead() if dead_ok else b.is_alive()
	if index >= 0 and index < unit.size() and fits.call(unit[index]):
		return unit[index]
	var pool := unit.filter(fits)
	return pool[0] if not pool.is_empty() else null


## 回合开始时首位行动者的行动被强制行动清掉：本回合只剩 onAllActionsEnd（照 act 的「放弃行动」处理）。只查询，不消耗（测试回合后还看）。
func cleared_action(b: XBattler) -> bool:
	return _cleared.has(b)


## 轮到 b 的这个行动位时调一次：首位被清掉的那一格返回 true（只一次），之后的行动位照常决定行动（rules-gaps8）。
## 原版 forceAction 的 clearActions 清的是首位那次 makeActions 的结果，强制行动在首位里跑完；同一人在当前回合的下一个行动位
## （行动次数 ≥2，如木桩 937）getNextSubject 重新 makeActions、照常出手（木桩 826 HP≤20% 例：强制 6068／6055／6064 之后第 2 位出 8111）。
## 回退：CLEAR_ALL_SLOTS = true 时同旧版，被清掉的人本回合所有行动位都放弃。
static var CLEAR_ALL_SLOTS := false
func take_cleared(b: XBattler) -> bool:
	if not _cleared.has(b):
		return false
	if CLEAR_ALL_SLOTS:
		return true
	if _cleared_used.has(b):
		return false
	_cleared_used[b] = true
	return true


func can_move(b: XBattler) -> bool:
	return b.can_move()

func _restricted(b: XBattler) -> bool:
	for s in b.states():
		if int(s.restriction) >= 4:
			return true
	if XTianqiRunewordSigs.is_stunned(b):
		return true  # T680（2M 冻血冰封／2N 捆仙绳束缚）：不能反击
	return false


## BattleManager.onEncounter（随机遇敌，BattleManager.setup 之后）：两次随机数各取一次，先制与偷袭互斥。
func roll_encounter() -> void:
	encounter = true
	var r := XTianqiGear.apply_preempt(state, XPreempt.rates(state, enemies))  # 天启篇：坐骑先制（上场最高一件，总上限）
	var rolled := XPreempt.roll(_float("encounter_preemptive"), _float("encounter_surprise"), r)
	preemptive = rolled[0]
	surprise = rolled[1]


## OTB makeActionOrdersOTB：当前回合 = 上回合排好的「下个回合」；再排新的「下个回合」。
## 首回合另排一次当前回合（速度重新随机）。排序稳定，同速时我方在前（JS sort 稳定）。
## T802 R2（P2-2）：第 2 回合起本回合顺序沿用上回合的 next_order，倒下／挂冻枝的人早被剔掉了。
## 只在西游档、已排过顺序时记下圣诞挂点（姜饼人复活、古树挂人、雪原冲撞、断枝放人）之前动不了的我方；
## 挂点之间只有圣诞机制，所以挂点后恢复的就是圣诞机制救起来的。原版其他复活／解冻的出手时机不动，天启篇恒空。
func _xmas_unable_actors() -> Array:
	if not _orders_made or not XXmas.is_xiyou_save(state):
		return []
	return actors.filter(func(a): return not can_move(a))


func _xmas_reinsert(down: Array) -> void:
	for a in down:
		if actors.has(a) and can_move(a) and not current_order.has(a):
			_insert_orders(a, current_order)


func _make_action_orders() -> void:
	if _orders_made:
		current_order = next_order
	next_order = _sorted_by_speed(alive(actors) + alive(enemies))
	if not _orders_made:
		# 原 makeActionOrders：偷袭不排我方、先制不排敌方（只首回合；「下个回合」仍是全员）
		current_order = _sorted_by_speed((actors if not surprise else []) + (enemies if not preemptive else []))
		XTianqiSecrets.apply_first_turn_advance(self, current_order)  # T443：九秘行字诀首回合行动提前（第 2 回合恢复）
		_action_times_modification(current_order, true)
	_clear_unable()
	_action_times_modification(next_order)
	_orders_made = true
	XRaceBattle.insert_human(self, current_order)  # 人族九九六（makeActionOrders 的 OTB 分支）


func _sorted_by_speed(list: Array) -> Array:
	var keyed := []
	for i in range(list.size()):
		var b: XBattler = list[i]
		var sp := INF
		if can_move(b):
			var a := b.agi
			sp = a + _int(0, maxi(floori(5 + a / 4.0), 1) - 1, "otb_speed")
		_speed[b] = sp
		keyed.append([sp, i, b])
	keyed.sort_custom(func(x, y): return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
	return keyed.map(func(k): return k[2])


## 追加行动：按 MV makeActionTimes 掷骰，在此人第一次出现的位置连续插入；西游档与敌方每回合最多 5 次，T826 天启篇我方放开至技术熔断（单人 20／全队 60）。
## 首回合的当前顺序（first_current）里，追加次数超过 4 的部分记作真气溢出（XZhenqi.note_overflow，原 _actionDMG）。
func _action_times_modification(order: Array, first_current := false) -> void:
	var uncap := XTianqiLedger.uncap_actions_on()
	for b in actors + enemies:
		if not order.has(b):
			continue
		var existing := order.count(b)
		var max_extra := _otb_max_actions(b) - existing
		if max_extra <= 0:
			continue
		var extra := make_action_times(b) - 1
		if first_current and b is XActor:
			XZhenqi.note_overflow(b, extra)
		if uncap and b is XActor and actors.has(b):
			var party_in_order := 0
			for x in order:
				if x is XActor and actors.has(x):
					party_in_order += 1
			var party_room := maxi(0, XTianqiLedger.ACTION_CB_PARTY - party_in_order)
			if extra > max_extra:
				XTianqiLedger.note_cb(self, b, "actor_turn", "otb.action_times", existing + extra, XTianqiLedger.ACTION_CB_ACTOR)
			if mini(extra, max_extra) > party_room:
				XTianqiLedger.note_cb(self, b, "party_turn", "otb.action_times", party_in_order + mini(extra, max_extra), XTianqiLedger.ACTION_CB_PARTY)
			max_extra = mini(max_extra, party_room)
		var n := mini(extra, max_extra)
		var at := order.find(b)
		for i in range(n):
			order.insert(at, b)


## MV makeActionTimes：每个「追加行动」几率（actionPlusSet，含道法分神的 [1]）各掷一次，成功加 1 次。
func make_action_times(b: XBattler) -> int:
	return XTianqiSkills.cap_actions(b, _make_action_times(b))  # 天启篇：角色每回合最多多行动 1 次


func _make_action_times(b: XBattler) -> int:
	var horse := maxi(XTianqiHorsemen.action_times(self, b), XTianqiGojoTrial.action_times(self, b))  # 天启四骑士、五条悟试炼的影子：每回合固定次数（战争另加再动），不掷追加行动
	if horse > 0:
		return horse
	if XGarou.own(b) and not XTianqiSkills.cards_on():  # 饿狼 makeActionTimes 包装：形态行动次数，不掷追加行动（天启篇改再动 10%，走下面）
		return XGarou.action_times(b)
	var n := 1
	for p in b.action_plus_set():
		if _float("action_times") < float(p):
			n += 1
	return n + XCat.extra_actions(b) + XTianqiWarAlien.extra_actions(self, b)  # 小猫剑圣 makeActionTimes 包装：进阶学了速剑多 1 次；战争线号令官再动


## otbClearActionOrdersOfUnableBattlers
func _clear_unable() -> void:
	var members := actors + enemies
	current_order = current_order.filter(func(b): return members.has(b) and (can_move(b) or XTianqiFukong.keep_controlled_order(self, b)))
	next_order = next_order.filter(func(b): return members.has(b) and b.is_alive() and (can_move(b) or _movable_after_turn_end(b) or XTianqiFukong.keep_controlled_order(self, b)))


## 下个回合是否能动：模拟一次回合结束的状态回合递减（YEP updateStateTurns 会移除到期的回合结束型状态）。
func _movable_after_turn_end(b: XBattler) -> bool:
	if b.is_dead():
		return false
	for id in b.state_ids:
		var st := XDB.rec("States", id)
		if int(st.get("restriction", 0)) < 4:
			continue
		if int(st.get("autoRemovalTiming", 0)) == 2 and int(b.state_turns.get(id, 1)) <= 1:
			continue
		return false
	return true


func _movable_snapshot() -> Dictionary:
	var out := {}
	for b in actors + enemies:
		out[b] = can_move(b)
	return out


## 行动/回合结束后：刚失去行动能力的移出顺序；刚恢复的补回（otbInsertRevivalActionOrders）。
## 回合结束时只补下个回合（正式版 onTurnEnd 临时关闭 Current Turn Wakeup）。
func _sync_orders(before: Dictionary, allow_current: bool) -> void:
	var lost := false
	for b in before:
		var now := can_move(b)
		if before[b] and not now:
			lost = true
		elif not before[b] and now:
			var wake := XTianqiLedger.wake_times(self, b)  # 天启篇回合预算（期三）：醒来补排当前回合不重掷；-1＝不归预算管
			if allow_current and (wake > 0 if wake >= 0 else mini(make_action_times(b), _otb_max_actions(b)) > int(_acted.get(b, 0))):
				_insert_orders(b, current_order)
			_insert_orders(b, next_order)
	if lost:
		_clear_unable()


## otbInsertActionOrders＋v0.62.11 installOtbRestoreCap：插回「行动次数－本回合已行动」次（至少 1），当前回合最多补到上限（含已行动），
## 下个回合最多到上限（已行动照原插件也扣，按本回合的数；otb_probe restore_cap）
func _insert_orders(b: XBattler, order: Array) -> void:
	if order.has(b):
		return
	var acted := int(_acted.get(b, 0))
	var lim := _otb_max_actions(b)
	var room := lim - acted if is_same(order, current_order) else lim  # 按引用比：两个空数组 == 也相等
	if room <= 0:
		return
	var wake := XTianqiLedger.wake_times(self, b) if is_same(order, current_order) else -1  # 天启篇回合预算（期三）：当前回合补排用「1＋多动上限 − 已行动 − 已用预算」，不重掷
	var times := mini(wake if wake >= 0 else maxi(make_action_times(b) - acted, 1), room)
	if times <= 0:
		return
	for i in range(times):
		order.append(b)


## otbNextTurnChange：把 b 在顺序中的每个位置前移 change 格（负数后移），不越过速度无穷大的人。
func _shift(b: XBattler, change: int, current: bool) -> void:
	var order := current_order if current else next_order
	var idx := []
	for i in range(order.size()):
		if order[i] == b:
			idx.append(i)
	if idx.is_empty():
		return
	for i in range(idx.size() - 1, -1, -1):
		order.remove_at(idx[i])
	var minimum := order.size()
	for i in range(order.size()):
		if _speed.get(order[i], 0.0) != INF:
			minimum = i
			break
	for i in idx:
		order.insert(clampi(i - change, minimum, order.size()), b)


## 技能付费时：下个回合位置按技能速度前移（Action Speed Convert）。
func _otb_user_shift(u: XBattler, skill: Dictionary) -> void:
	var change := int(skill.get("speed", 0)) + _note_int(skill, "OTB User Next Turn") + XXuanBattle.manual_first_shift(self, u, skill)
	if change != 0:
		_shift(u, change, false)


## 命中后对目标：OTB Target Current/Next/Follow Turn 备注，及敏捷增益换算的「下个回合 +1」。
func _otb_target_shift(skill: Dictionary, t: XBattler) -> void:
	var cur := _note_int(skill, "OTB Target Current Turn")
	var nxt := _note_int(skill, "OTB Target Next Turn")
	var follow := _note_int(skill, "OTB Target Follow Turn")
	if follow != 0:
		if current_order.has(t):
			cur += follow
		else:
			nxt += follow
	nxt += agi_convert_shift(skill)
	if cur != 0:
		_shift(t, cur, true)
	if nxt != 0:
		_shift(t, nxt, false)


## 优化 O-219（原版缺陷，Kyo 2026-11-07「原版的 bug 要修」）：Olivia_BattleSysOTB otbBuffDebuffAgiConvert 第二个 if 本该判减益
## （EFFECT_ADD_DEBUFF 32），写成了又判增益，敏捷减益（嘤嘤嘤、天坠翼击等 7 个技能）从不让目标后移。默认修：减益后移 1 格；false 回到原版不移。
static var FIX_AGI_DEBUFF_SHIFT := true

## Buff/Debuff AGI Convert：技能备注没写 <OTB Target Next Turn> 时，敏捷增益 +1、敏捷减益 −1（O-219）；画面预览共用
static func agi_convert_shift(skill: Dictionary) -> int:
	if str(skill.get("note", "")).contains("<OTB Target Next Turn:"):
		return 0
	for eff in skill.get("effects", []):
		if int(eff.dataId) != AGI_PARAM:
			continue
		if int(eff.code) == 31:
			return 1
		if int(eff.code) == 32 and FIX_AGI_DEBUFF_SHIFT:
			return -1
	return 0


static func _note_int(rec: Dictionary, tag: String) -> int:
	var m := RegEx.create_from_string("(?i)<" + tag + ":\\s*([+-]\\d+)>").search(str(rec.get("note", "")))
	return int(m.get_string(1)) if m else 0


## Game_Action.numRepeats 的 MV 本体：次数＋普通攻击（isAttack，看此刻的 attackSkillId）时的追加次数，取整
static func attack_repeats(u: XBattler, skill: Dictionary, base: int) -> int:
	return floori(base + XTianqiAttackLine.attack_add(u, skill)) if u.is_attack(skill) else base  # T863：启封主动普攻另加道法连击、指虎


## dsPassiveSkill 的 Game_Action.numRepeats 包装（T046，O-547）：MV 本体之后加被动 atkk，再把 AgainUse 几率
## （AgainUseAll＋按技能类型 AgainUseZj（stypeId 1）／AgainUseMf（stypeId 2）＋AgainUse<技能号>）合计，Math.random×100 < 合计时 +1，取整。
## 来源同 refreshPassiveCache：装备（178 持剑时剑按翻倍视图，同 stat_equips）＋技能＋状态的备注元数据；物品也算（原版 item.id 照查）。
## 原版这层在各 Codex 运行时（渡鸦冥羽、黄泉、云裳双针、流萤）里层，所以这里紧贴 attack_repeats 外面。
## 天启篇（T063，Kyo D124=B）：只读技能重构改写说明写了再释放的来源（改写稿 note_add 的 22 处＋2071、2356，XTianqiSkills.again_use），
## 照原版自由掷、不占每回合多 1 次的预算（不调 XTianqiLedger.take_extra）；atkk 和其余原版再释放标签照旧不读（小猫剑圣 XCat.native_repeats 另读，九线来源照停）。技能卡没开（XTianqiSkills.cards_on）时改写稿不生效，这层也不加。
## 敌人的被动缓存没有 atkk／againUse，不加。
## 小猫剑圣自己的四个剑技原版 numRepeats 恒 1（次数由 XCat.native_repeats 按剑段算），不加。
## 心钢 10227／10228（XHeartsteel.is_skill）不加：原版那一段 _invoke 是空跑（T046 核查 P2），省一次结算。
## 开关 AGAIN_USE＝false 回到 T046 之前（通用出手不读 atkk／AgainUse）；TIANQI_AGAIN＝false 回到 T063 之前（天启篇不读）。
## 11-16 曾临时关（xiyou_raven_fx 渡鸦施放特效偶尔放两次）；T088 判定不是回归：渡鸦 10137 魂海刻度 <AgainUseMf:15>，原版掷中时单体技能
## 施放特效同样放两组（raven_fx_probe again.*），是专项没钉 again_use 这一掷；专项已钉，开回。
static var AGAIN_USE := true
static var TIANQI_AGAIN := true


func passive_repeats(u: XBattler, skill: Dictionary, n: int) -> int:
	if not AGAIN_USE or not u is XActor or XCat.casts(u, skill) or XHeartsteel.is_skill(skill):
		return n
	var p: Dictionary
	if XTianqiLedger.active():
		if not TIANQI_AGAIN or XTianqiLedger.uncap_actions_on():
			# T826（D463）：天启篇所有按概率触发的再释放来源（词条＋角色被动）概率相加，统一在 XTianqiAffixBattle.end_action 只掷一次、完整重放整招
			return n
		p = {"atkk": 0, "again": XTianqiSkills.again_use(u, skill)}
	else:
		p = passive_again(u, skill, u.stat_equips())
	var total := float(n + int(p.atkk))
	if float(p.again) > 0.0 and _float("again_use") * 100.0 < float(p.again):
		total += 1.0
	return floori(total)


## 被动缓存里的 atkk 合计与对这招的 AgainUse 几率合计（dsPassiveSkill refreshPassiveCache：parseInt 取整数部分）；
## 天启篇九线来源（XTianqiLedger.nine_off_source）不算——西游档恒不停
static func passive_again(a, item: Dictionary, equips: Array) -> Dictionary:
	var atkk := 0
	var again := 0
	for o in equips + a.skills() + a.states():
		if not o is Dictionary or XTianqiLedger.nine_off_source(a, o):
			continue
		var meta: Dictionary = o.get("meta", {})
		if meta.has("atkk"):
			var m := RegEx.create_from_string("(\\d+)").search(str(meta.atkk))
			if m:
				atkk += int(m.get_string(1))
		again += again_in(meta, item)
	return {"atkk": atkk, "again": again}


## 一份备注元数据里对这招的 AgainUse 几率：AgainUseAll＋按技能类型 AgainUseZj（stypeId 1）／AgainUseMf（stypeId 2）＋AgainUse<技能号>；物品不分类型
static func again_in(meta: Dictionary, item: Dictionary) -> int:
	var stype := int(item.get("stypeId", 0)) if not is_item(item) else 0
	var by := "AgainUseZj" if stype == 1 else ("AgainUseMf" if stype == 2 else "")
	var own_key := "AgainUse%d" % int(item.get("id", 0))
	var again := 0
	for k in meta:
		var key := str(k)
		if key == "AgainUseAll" or (by != "" and key == by) or key == own_key:
			again += _parse_int(str(meta[k]))
	return again


## JS parseInt(s, 10)：跳过前导空白，可带正负号，取开头的数字；没有数字为 0（原版 NaN 加进去会让几率变 NaN、永不触发，这里按 0）
static func _parse_int(s: String) -> int:
	var m := RegEx.create_from_string("^\\s*([+-]?\\d+)").search(s)
	return int(m.get_string(1)) if m else 0


## Game_BattlerBase.paySkillCost（含各包装）与 YEP 冷却：execute 付费、专项直接付费共用
func pay_skill_cost(u, skill: Dictionary) -> void:
	var free := XTianqiTrumpet.free_all(u)  # 天启篇号卷六号：第 1 回合噬主代付、米拉代价都免，饥荒口粮、透支照扣（MP／TP／HP／物品在各自函数里免；缄默锁上限按面板 MP 算，MP 已是 0）
	var tusu_who = null if free else XTusu.pay_begin(u, skill)  # 屠苏噬主包装在最外层：屠苏自付或持武者三倍代付，里层照走（审查第 24 期 P2-1）
	if not (tusu_who is String and tusu_who.is_empty()):  # ""：都付不起（支付前已查），整次不付
		XNanoha.note_cost(u, skill)  # <Custom MP Cost> 的副作用：付费时那次 skillMpCost 按付前 MP 写 _costmp（段数）
		var c := skill_cost(u, skill)
		var c_raw: Dictionary = XTianqiTrumpet.famine_raw(func(): return skill_cost(u, skill)) if free and XTianqiFamineAlien.hungry(self) else c  # 付费前算：原始费用给饥荒口粮判断
		# 异化 paySkillCost 包装：缄默先锁生命上限（付不起整次不付 MP／TP），饕餮的 MP 费用从饥饿储备扣
		if XAlienBattle.pay_silence(self, u, skill):
			XYomiJingliu.pay(u, skill)  # 黄泉 paySkillCost 包装：10174 扣 9 层残梦
			XMira.pay(u, skill, free)  # 米拉禁忌 paySkillCost 包装：登记生命代价
			var _mp_before_tq := float(u.mp)
			if XTianqiWeakAffix.take_mp_waiver(self, u):
				pass  # 天启篇弱者专属词条（T858）：这一次的魔法已换成额外费用；口粮、熟练度照原费用算
			elif _exec_forcing and XTianqiSkills.forced_free(self, skill):
				pass  # T871：一株莲倒下时自动放不扣魔法（表里 forced_free）；手动放照扣，口粮照原费用算
			elif XAlienBattle.glutton_mp(u) != null:
				XAlienBattle.pay_glutton(u, c.mp)
			else:
				u.mp -= c.mp
			u.tp -= c.tp
			if c.tp > 0 and auto_seen.has(u) and int(auto_seen[u].turn) != int(turn):
				auto_seen[u].turn = -1  # T1018：这一回合是玩家手动放的，没记进攒大招的账；作废，免得下次自动时当成「被敌人抽走的 TP」
			XTianqiBreaker.note_paid_cost(self, u, skill, _mp_before_tq, float(c.mp), float(c.tp))  # T773 C2（破城／万象残页／清净杖实付消耗记录）
			pay_hp(u, skill)  # YEP_SkillCore paySkillCost：MP／TP 之后扣 HP 费用
			pay_items(u, skill)  # YEP_X_SkillCostItems paySkillCost：再扣物品
			XSkillMastery.record(u, skill)  # YEP_SkillMasteryLevels paySkillCost 包装：战斗里记下技能，onAllActionsEnd 计次
			if not free:
				XTianqiFamineAlien.after_pay(self, u, skill, c)  # 天启篇饥荒线异化：零消耗技能交口粮、透支者另扣生命
			elif not XTianqiTrumpet.famine_free(u):  # 号卷六号第 1 回合：口粮、透支照扣（Kyo 11-14），按没有六号时的原始费用判断零消耗
				XTianqiTrumpet.famine_raw(func(): XTianqiFamineAlien.after_pay(self, u, skill, c_raw))
	XTusu.pay_after(u, skill, tusu_who)
	if not XTianqiWeakC2B.no_cooldown(self, u, skill):  # 弱者专属词条 孙悟空「小元气弹」（T883）：元气弹改看元气
		u.pay_cooldown(skill)


## 执行一次行动：消耗、目标、连击、命中、伤害、效果。
## fix2：万古青天一株莲（7303）按说明作用于所有队友，含倒下的
func _lotus_all(skill: Dictionary) -> bool:
	return XStateEffects.FIX_LOTUS_7303 and int(skill.get("id", 0)) == 7303


## 天启篇烙印烧命：act 的主行动交给 execute 前记下行动者，execute 确实出手时扣一次（T118 小A P3②）
var _burn_armed: XBattler = null
var _exec_depth := 0  # 第几层 execute（T884 主动帧认它，里面再施放的不算主动招）

## 天启篇元素效果（T480，§3.1）：一次 execute 是一次行动，开一帧，收尾时统一掷元素效果（西游档、开关关着不开帧）
func execute(u: XBattler, skill: Dictionary, chosen: XBattler, forcing := false, stream_root := false) -> Array:
	_exec_depth += 1
	var framed := XTianqiElementEffects.frame_begin(self, u)
	XTianqiSuitFixed.begin_action(self, u)  # T721 R2（P1-1）：复用外层行动帧不重置上限；独立 execute／异人反击自带独立帧并在退出时确认延迟阵亡
	XTianqiSuits.begin_action(self, u, skill, true)  # T778 R1（P1-1）：所有 execute 出口自带成对招牌帧守卫（外部直调 execute 退出也必归 0）
	XTianqiCombat.begin_action(self, u)  # T783（D344）：启封敌人一次行动最多反击 1 次行动帧（复用外层帧）
	XTianqiOrbSets.begin_exec(self, u)  # T764 R1（P3-1）：剑魄按行动者独立出手帧，嵌套 execute 不互相踩序号
	var prev_forcing := _exec_forcing
	_exec_forcing = forcing
	var prev_hand = XTianqiElements.hold(u)  # T943：这一招里挂的状态算 u 的
	var logs := _execute_body(u, skill, chosen, forcing, stream_root)
	XTianqiElements.hold(prev_hand)
	_exec_forcing = prev_forcing
	XTianqiOrbSets.end_exec(self, u)
	if framed:
		logs.append_array(XTianqiElementEffects.frame_end(self, u))
	XTianqiCombat.end_action(self)
	XTianqiSuits.end_action(self, u, skill, false, true)
	XTianqiSuitFixed.end_action(self, u)
	_exec_depth -= 1
	return logs


func _execute_body(u: XBattler, skill: Dictionary, chosen: XBattler, forcing := false, stream_root := false) -> Array:
	var logs := []
	var primary := not forcing and is_same(_burn_armed, u)
	if stream_root:
		_stream.parts.append(logs)  # T225：主行动这一层的记录也登记进前缀
	# 行动无效（原版没有退回攻击）：敌人走核心 processTurn，isValid 为假整次跳过（不 startAction、不付费）；
	# 角色在 OTB 下输入完（或不能输入时 makeActions 后）直接 startAction，不看 isValid，照原样执行。参照 attack_query_probe skip 组。
	if not forcing and not u.is_actor() and not can_use(u, skill):
		return logs
	if XTianqiRunewordSigs.blocks_use(self, u, skill):  # T680 R1（P2-4）：捆仙绳每场限 1 次，结算入口拒绝超次（西游档恒 false）
		return logs
	XHeartsteel.start_action(u, skill)  # 心钢 startAction 包装：记本次行动、巨人吞噬的施放与冷却
	XHubris.start_action(u)  # 狂妄 startAction 包装：记本次行动（行动结束计数）
	logs.append_array(XTusu.start_action(self, u, skill, chosen))  # 屠苏 startAction 包装（原 startAction 之前）：持武者贯日锁定、敕令和鸣，盾相敌人出手前金汤（内部施放）
	logs.append_array(XXuanBattle.start_action(self, u, skill, chosen))  # 璇 startAction 包装（屠苏之内）：星契自律，敌人出手前璃壁（内部施放）
	XGuyu.begin(u)  # 谷雨 startAction 包装：清特效标记、开行动事件（众生之劫记各人最大生命）
	XGarou.begin(u, skill)  # 饿狼 startAction 包装：开施放帧（记施放开始时的进化层）
	XRaven.begin(u, skill)  # 渡鸦：新行动的施放帧（原版记在 Game_Action 上）
	XZhenhuo.start_action()  # 至尊宝真火印记：新的 Game_Action，按目标的追击格子清空
	XAlienBattle.start_action(self, u, skill)  # 异化蚀术 startAction 包装（最外层）：记上次用的技能、列出要解的封印
	logs.append_array(XYunshang.prepare(self, u, skill))  # 云裳 startAction 包装（prepareAction）：敌人引爆符针、钉影虚弱、余辉、收针
	if u.is_dead():
		return logs  # 被引爆的符针打倒：原版 _subject 清空，整次行动不执行
	var from := skill
	if not XTianqiWeakC2B.holds_form(self, u, skill):  # 弱者专属词条 美娜「先制猫步」（T883）：寒锋不掷变招，选完目标按敏捷定
		var act := XTianqiWeakB2A.trick(self, u, skill, forcing)  # 天启篇弱者专属词条 安东尼「魔术戏法」（T882）：三魔术按幕次出，不掷变招
		if act.is_empty():
			act = XTianqiWeakB3B.crush_form(self, u, skill, forcing)  # 弱者专属词条 罗琳「无异凡人」（T911）：存着碎甲就不掷变招
		skill = act if not act.is_empty() else XTianqiSkills.change_to(self, u, change_to(u, skill))  # TorigoyaMZ_SkillChangeTo：startAction 链里在行动开始状态效果之前；天启篇技能重构的变招
	XStateEffects.run("action_start", u)  # Custom Action Start：BattleManager.startAction 之前（强制行动同）
	_take_state_reserves()
	skill = XTianqiEnemyLine.cast_view(u, skill)  # T993：启封敌人改招的范围；「一次施放」的账从这里起
	var plain_id := int(skill.get("id", 0))
	skill = weapon_unleash(u, skill)  # YEP_WeaponUnleash：行动开始状态效果之后、付费之前
	if primary:
		_unleashed[u] = XTianqiAttackLine.on() and u is XActor and int(skill.get("id", 0)) != plain_id and not XTianqiAttackLine.is_form(u, int(skill.get("id", 0)))
	XTianqiBreaker.note_form(self, u, from, skill)  # T874：普攻变出来的招仍算普攻，主动帧跟着换
	skill = XRaven.project(u, skill)  # T978：神话形态冥羽 3 段
	skill = XTianqiAttackLine.typed(u, skill)  # T881：魔攻高的人 1 号普攻改法术招
	skill = XAlienBattle.project(u, skill)  # 异化行动道具投影（A.project 换掉 Game_Action.item）：祸祝等，之后各处都读投影
	skill = XTianqiRunewordSigs.project_skill(self, u, skill)  # T680（2O 破晓拔剑）：主动普攻改为敌方全体神圣 60%（反击不改）
	# 导入角色平衡：禁用角色／禁用号角的 useItem 直接返回（不扣物品、不付费、不进冷却、不前移），行动（含行动序列）对目标无效
	var blocked := XImportedBalance.blocks(u, skill)
	if not blocked and XTianqiWeakAffix.pay_extra(self, u, skill, chosen) == "skip":  # 天启篇弱者专属词条额外费用（T858）：选招时够、出手前被扣到不够——不付费、不进冷却，这次行动到此为止
		u.param_refresh()
		logs.append(XTianqiWeakAffix.say(XTianqiWeakAffix.SKIP_TEXT))
		return logs
	var _sig_mp_paid := 0.0
	if not blocked and is_item(skill):
		if bool(skill.get("consumable", true)):
			state.gain_item(int(skill.id), -1)
	elif not blocked:
		var _sig_mp_before := maxf(0.0, float(u.mp))
		pay_skill_cost(u, skill)
		_sig_mp_paid = maxf(0.0, _sig_mp_before - maxf(0.0, float(u.mp)))
		_otb_user_shift(u, skill)
	# YEP_BattleEngineCore useItem：付费后 refresh，消费行动者此前的 dirty，并照 Game_BattlerBase.refresh 把 MP／TP 截回 [0, 上限]
	# （付不起时 MP 4 用 5 的技能记 0，不是 -1；沙僧第六期 P1）。被挡的 useItem 原版直接返回、不 refresh，只刷缓存
	if blocked:
		u.param_refresh()
	else:
		u.refresh_resources()
		stale_refreshed(u)  # YEP useItem 的 refresh：出手者自己的陈旧状态进缓存（被挡的 useItem 原版直接返回、不 refresh）
	var act_at := logs.size()  # 「行动」那一条的下标（烧命记录要插在它前面）
	logs.append({"type": "action", "user": u, "skill": skill, "views": views()})
	logs.append_array(XCat.start_action(u, skill))  # 小猫试炼 startAction 包装：巨龙蓄息时日志加一行
	if blocked:
		return logs
	if XToji.suppressed(self, u, skill):  # 甚尔天逆鉾封印 applyGlobal 包装：这次主动技能失效（扣一次），整段序列跳过
		XHeartsteel.suppressed(u)  # 心钢、狂妄 endAction 包装看 _tojiSuppressed：失效的行动不减蓄力、不计行动
		XHubris.suppressed(u)
		return logs
	if _burn_armed != null and is_same(_burn_armed, u):
		_burn_armed = null  # 只扣主行动这一次；里面再施放的 execute 不扣
		var burn := XTianqiBrand.burn(self, u)  # 天启篇烙印烧命：确实出手（付完消耗、没被禁用／封印）才付当前生命 4%（不算受到伤害）
		if not burn.is_empty():
			# T119 返修（小A P1）：结算仍在这里（封印、禁用判完之后），记录插到「行动」之前，
			# 「行动」后面紧跟 battle_text／seq_phase，BattleScene._play 才认得出序列交给 XSequencePlayer；行动那条的血量改成扣完之后
			logs.insert(act_at, burn)
			logs[act_at + 1]["views"] = views()
	XImportedBalance.set_acting(u)  # YEP 附加状态记 BattleManager._subject 为来源
	XTianqiQiyinEffects.begin_action(self, u, skill)  # 天启篇七印装备：行动帧（砝码、倾囊、换系、舍身、蓄势）
	XTianqiAffixBattle.begin_action(self, u, skill)  # 天启篇词条：先声、本次行动的目标与击杀
	XTianqiSkills.begin_action(self, u, skill)  # 天启篇技能重构：记本次行动，追加释放用
	XTianqiRelicFx.begin(self, u, skill, primary)  # T1028 专属法宝特效：主动那一招的帧
	XTianqiSkillPeak.begin(self, u, skill, primary)  # T884：主动帧（余势、孤敌、破绽先手、熟手）
	XTianqiRunewordSigs.begin_action(self, u, skill)  # T680（2L～2O）：递增行动序号次段管控、捆仙绳计次、致密帧
	XTianqiOrbSets.begin_action(self, u, skill)  # T764：递增行动序号，剑魄物理攻击锁定本次行动全程生效
	XTianqiSuits.note_cast(self, u, skill, _sig_mp_paid)  # T778 R1（P1-1／P1-4）：记录最终施放招式与本次实际扣除 MP
	XTianqiWeakAffix.root_skill(self, skill)  # 天启篇弱者专属词条：这一根的那一招（认直接命中）
	# YEP 行动序列（yepSeq）：运行时 repeats 都已改成 1，段数在序列里；Game_Action.numRepeats＝1＋普通攻击（isAttack：此刻的 attackSkillId）的追加次数，
	# makeTargets 把每个目标按 numRepeats 重复（repeatTargets）。
	if XActionSequence.has_sequence(skill):
		var times := XLiuying.repeats(u, skill, XYunshang.repeats(u, skill, XYomiJingliu.begin_action(u, skill, XRaven.repeats(u, skill, passive_repeats(u, skill, attack_repeats(u, skill, 1))))))
		times = XTianqiQiyinEffects.repeats(self, u, skill, times)  # dsPassiveSkill 被动 atkk／AgainUse 在渡鸦里层（passive_repeats；天启篇只读改写稿写的再释放）。天启篇战流派攻击次数 +1。黄泉 numRepeats 包装（也开始新行动）；渡鸦包装在里层、云裳双针 ×2 在外层
		times = XTianqiRunewordSigs.cap_repeats(u, skill, times)  # T680（次段管控）：破晓拔剑全体普攻严格 1 段
		var line := XTianqiAttackLine.cast_plan(self, u, skill, times)  # T838 R1／T863：每个目标最后几段是多打的，各有比例
		times = line.times
		var extra: Array = line.tail
		var list := []
		var guided := _guided_targets(u, skill, chosen, forcing)
		var shaped := XTianqiWeakAffix.reshape(self, u, skill, guided)  # 天启篇弱者专属词条（T856）：选完目标后换形态、换目标
		if not shaped.is_empty():  # 没改写＝空（发行空壳也是空）
			skill = shaped.skill
			guided = shaped.targets
			logs.append_array(shaped.logs)
		XTianqiSkills.set_main(self, u, skill, chosen, guided)  # T642 天启篇全体招主副分算：定主目标（不分主副的招不做事）
		var per := XTianqiAttackLine.set_len(u, skill)
		var pick := Callable()
		if times > per and shaped.is_empty() and XTianqiAttackLine.repicks(u, skill):  # T977：先只排第一套，后面每套打到时再抽
			pick = _repick.bind(u, skill, chosen, forcing)
		for t in guided:
			for i in range(per if pick.is_valid() else maxi(1, times)):
				list.append(t)
		XSmartAI.note_revive(self, u, skill, list)  # O-628（T331）：真出手才记这回合救的是谁（同回合同一个倒下的人只派一次）
		XAlienBattle.set_heal_targets(skill, list.size())  # 逆祷治疗按目标数（含重复）分摊
		XRaceBattle.begin(self, u, skill, list, logs)  # 种族祝福行动根（startAction＋makeTargets 包装），endAction 时 finish
		XAlienBattle.begin(self, u, skill)  # 异化行动根（startAction 包装）
		logs.append_array(mark_views(XToji.begin(self, u, skill, list)))  # 甚尔 startAction 包装（黑闪之内）：切换记形态；武器库追击；主技能收成单目标、记段数
		XBlackFlash.begin(u, skill, list, forcing)  # 黑闪 startAction 包装（宿傩之内）：建施放帧
		logs.append_array(XSukuna.begin(self, u, skill, list))  # 宿傩 startAction 包装：领域展开、施放帧
		logs.append_array(XGojo.begin(self, u, skill))  # 天启篇五条悟：茈记对数、领域展开
		XRimuru.begin_action(u, skill)  # 西游档利姆露：首段前锁定捕食层数与面板魔攻（T708）
		logs.append_array(XTianqiReid.begin(u, skill, primary))  # 天启篇轮回者·里德（T915）：哪一道触发
		logs.append_array(XTianqiFukong.begin(self, u, skill))  # 天启篇芙空／咩咩子（T647）：咆哮解控
		XTianqiBreaker.note_exec(self, u, skill, times - int(line.rest), guided, true)  # T773 R1：同步真实直接段数（贯岳）、出手目标（连珠弩）与首次攻击穿防消费（开膛斧）
		XTianqiAbyssWeapons.note_exec(self, u, skill)  # T931：最终那一招
		if not pick.is_valid() and list.size() != guided.size() * maxi(1, times):
			extra = []  # 甚尔主技能把目标收成一个、自己排段，由 XToji.effects 标
		var plan := XTianqiAffixBattle.note_exec(self, u, skill, times, list, true, primary, extra)
		cast_sequence(u, skill, list, logs, forcing, stream_root, extra, maxi(1, times), pick)
		XTianqiAffixBattle.note_cast_done(self, plan)
		return logs
	var repeats := XLiuying.repeats(u, skill, XYunshang.repeats(u, skill, XYomiJingliu.begin_action(u, skill, XRaven.repeats(u, skill, passive_repeats(u, skill, attack_repeats(u, skill, int(skill.get("repeats", 1))))))))
	repeats = XTianqiQiyinEffects.repeats(self, u, skill, repeats)  # 天启篇战流派攻击次数 +1。黄泉 numRepeats 包装；渡鸦冥羽连葬在里层；流萤（新源第 34 个）在云裳外层
	repeats = XTianqiFukong.repeats(u, skill, repeats)  # 天启篇芙空异化路（T649）：脉动中翼刃连刺 5 段
	repeats = XTianqiRunewordSigs.cap_repeats(u, skill, repeats)  # T680（次段管控）：破晓拔剑全体普攻严格 1 段
	var line := XTianqiAttackLine.cast_plan(self, u, skill, repeats)  # T838 R1／T863：每个目标最后几段是多打的，各有比例
	repeats = line.times
	var extra: Array = line.tail
	var targets := _guided_targets(u, skill, chosen, forcing)
	var shaped := XTianqiWeakAffix.reshape(self, u, skill, targets)  # 天启篇弱者专属词条（T856）：同上
	if not shaped.is_empty():
		skill = shaped.skill
		targets = shaped.targets
		logs.append_array(shaped.logs)
	XTianqiSkills.set_main(self, u, skill, chosen, targets)  # T642：同上
	XSmartAI.note_revive(self, u, skill, targets)  # O-628（T331）：同上
	XAlienBattle.set_heal_targets(skill, targets.size() * maxi(1, repeats))  # 逆祷治疗按目标数（含重复）分摊
	XRaceBattle.begin(self, u, skill, targets, logs)  # 种族祝福行动根（startAction＋makeTargets 包装），endAction 时 finish
	XAlienBattle.begin(self, u, skill)  # 异化行动根（startAction 包装）
	XBlackFlash.begin(u, skill, targets, forcing)  # 黑闪 startAction 包装（宿傩之内）：建施放帧
	logs.append_array(XSukuna.begin(self, u, skill, targets))  # 宿傩 startAction 包装：领域展开、施放帧
	logs.append_array(XGojo.begin(self, u, skill))  # 天启篇五条悟：茈记对数、领域展开
	XRimuru.begin_action(u, skill)  # 西游档利姆露：首段前锁定捕食层数与面板魔攻（T708）
	logs.append_array(XTianqiReid.begin(u, skill, primary))  # 天启篇轮回者·里德（T915）：哪一道触发
	logs.append_array(XTianqiFukong.begin(self, u, skill))  # 天启篇芙空／咩咩子（T647）：咆哮解控
	XTianqiBreaker.note_exec(self, u, skill, repeats - int(line.rest), targets, false)  # T773 R1：同步真实直接段数（贯岳）、出手目标（连珠弩）与首次攻击穿防消费（开膛斧）
	XTianqiAbyssWeapons.note_exec(self, u, skill)  # T931：最终那一招
	var plan := XTianqiAffixBattle.note_exec(self, u, skill, repeats, targets, false, primary, extra)
	var per := XTianqiAttackLine.set_len(u, skill)
	if repeats > per and shaped.is_empty() and XTianqiAttackLine.repicks(u, skill):  # T977：一套一套打，第二套起重抽还活着的
		for k in repeats / per:
			var cut := k * per - (repeats - extra.size())  # 这一套在外源份里从第几段起
			cast_segments(u, skill, targets if k == 0 else _repick(u, skill, chosen, forcing), per, logs, extra.slice(cut, cut + per) if cut >= 0 else [], k)
	else:
		cast_segments(u, skill, targets, repeats, logs, extra)
	XTianqiAffixBattle.note_cast_done(self, plan)
	return logs


## 随机多目标的普攻再抽一套：只从血量大于 0 的敌人里抽，没有就不抽。打到 0 血还挂着 IMMORTAL、等收尾倒下的仍算活着，抽的时候先不放进名单
func _repick(u: XBattler, skill: Dictionary, chosen: XBattler, forcing: bool) -> Array:
	var all := enemies
	enemies = alive(all).filter(func(e): return e.hp > 0.0)
	var out := [] if u.is_dead() or enemies.is_empty() else _guided_targets(u, skill, chosen, forcing)
	enemies = all
	return out


## 首放和再放共用的出手段（T826 R1）。extra＝每个目标最后几段是多打的，逐段比例（T863；斩风 0.5）、_per_target＝targets 里每个目标连着几份；
## 序列路交给 seq.per_target／seq.extra_tail 标段（T838 R1），再放从首放计划取同一个数
func cast_sequence(u: XBattler, skill: Dictionary, targets: Array, logs: Array, forcing := false, stream_root := false, extra := [], _per_target := 1, pick := Callable()) -> void:
	var lotus_before := _lotus_hp(skill, targets)
	var seq := XActionSequence.create(self, u, skill, targets)
	seq.per_target = maxi(1, _per_target)
	seq.extra_tail = extra
	if pick.is_valid():
		seq.set_size = targets.size()
		seq.pick = pick
	seq.forcing = forcing
	if stream_root:
		seq.stream = _stream  # T225：根序列每条 ACTION EFFECT 前停下，画面演到再算
		_stream.parts.append(seq.logs)
	logs.append_array(seq.run())
	logs.append_array(mark_views(_lotus_strike(u, skill, lotus_before.keys(), lotus_before)))


## extra 同上：段循环里最后 extra.size() 段标 _extra_seg、_extra_rate
func cast_segments(u: XBattler, skill: Dictionary, targets: Array, repeats: int, logs: Array, extra := [], set_from := 0) -> void:
	var lotus_before := _lotus_hp(skill, targets)
	var per_set := XTianqiAttackLine.set_len(u, skill)
	for t0 in targets:
		var t: XBattler = t0
		for i in range(maxi(1, repeats)):
			# 天启篇弱者专属词条：引导者这一段前不合法就回原目标、原目标也不合法跳过。每段从 t 重新判，不覆写 t（T035，与序列路 _action_effect 对称）
			var seg = XTianqiWeakAffix.segment_target(self, u, skill, t)
			if seg == null:
				continue
			seg = XTianqiFukong.retarget_segment(self, u, skill, seg, i, targets)  # 天启篇芙空异化路（T649）：残影乱舞·绝每段独立随机存活敌人
			if seg == null:
				break
			var turned = XTianqiAttackLine.redirect(self, u, skill, seg)  # T863 普攻转火（排在战真印之前）
			if turned != null:
				seg = turned
			if seg.is_dead() and not [9, 10].has(int(skill.scope)) and not _lotus_all(skill):
				var nt = XTianqiQiyinEffects.redirect(self, u, skill, seg)  # 天启篇战真印：剩下的段转给另一个敌人（取第一个活着的，每段重判结果相同）
				if nt == null:
					break
				seg = nt
			if u.is_dead():
				break
			var prev_seg := _extra_seg
			var prev_rate := _extra_rate
			var at := i - (maxi(1, repeats) - extra.size())
			_extra_seg = int(skill.get("id", 0)) if at >= 0 else 0
			_extra_rate = float(extra[at]) if at >= 0 else 1.0
			_seg_set = set_from + i / per_set
			logs.append_array(mark_views(_invoke(u, skill, seg).filter(func(x): return not (x is Dictionary and x.has("tail_void")))))
			_seg_set = 0
			_extra_seg = prev_seg
			_extra_rate = prev_rate
			XFleeSpirit.check_after_step(self)
			if XFleeSpirit.has_fled(self):
				break
		if XFleeSpirit.has_fled(self):
			break
	# YEP 默认收尾序列 immortal: targets, false → removeImmortal 逐个 refresh
	for t in targets + XTianqiWeakAffix.finish_targets(self).filter(func(x): return not targets.has(x)):  # 天启篇弱者专属词条：引导失效后回去打的原目标也收尾
		t.param_refresh()
		stale_refreshed(t)
	logs.append_array(mark_views(_lotus_strike(u, skill, targets, lotus_before)))


## T778 R1／R2／R3（P1-2）：区分敌人直接攻击与机制直扣／四骑士机制追加段（供蓝染 MP 代伤与不死蚩尤反伤识别直接伤害）
const _HORSEMAN_DERIVED_KINDS := ["follow"]
var _horseman_root_kind := ""
var _horseman_direct := false
var _horseman_skill := {}  # 正在打的那一招（execute_hp_damage 里 item 是空的，要认单体、群体时看它；T1027）
var _aizen_direct := false
var _folded_damage := false  # T1005（启封）：从已打出伤害折算的追加／溅射／存伤爆发，跳过 execute_hp_damage 里的二次增减伤


func _is_horseman_direct(u: XBattler, skill: Dictionary) -> bool:
	if not (u is XEnemy) or not (skill is Dictionary) or not skill.has("tianqi_horseman"):
		return false
	if bool(skill.get("tianqi_horseman_derived", false)):
		return false
	var kind := str(skill.get("tianqi_horseman", ""))
	if kind.is_empty() or _HORSEMAN_DERIVED_KINDS.has(kind):
		return false
	if not _horseman_root_kind.is_empty() and kind != _horseman_root_kind:
		return false
	return true


## 天启四骑士（XTianqiHorsemen.perform）的一段伤害：照一株莲的做法直接走 executeHpDamage（过护盾、护盾账本），记一条命中
func horseman_strike(u: XBattler, t: XBattler, skill: Dictionary, value: float, critical: bool, cast := {}) -> Dictionary:
	var previous := _action_resources
	_action_resources = _new_lifecycle_resources()
	if previous != null:
		_action_resources.boss_output = previous.boss_output
	_action_resources.boss_output.enter_action(u, t)
	_action_resources.labels = {u: "a", t: "b"}
	var r := {"type": "hit", "user": u, "target": t, "skill": skill, "missed": false, "evaded": false, "critical": critical,
		"success": true, "hp": 0.0, "mp": 0.0, "tp": 0.0, "record_hp": 0.0, "added": [], "removed": [], "died": false}
	_action_resources.result(t).critical = critical
	var u_alive := u.is_alive()
	if not cast.is_empty():
		value = _cast_value(u, t, cast, value, critical, r)
	var hp_before := t.hp
	var prev_hm := _horseman_direct
	var hm_direct := _is_horseman_direct(u, skill)
	_horseman_direct = hm_direct
	var prev_hm_skill := _horseman_skill
	_horseman_skill = skill
	var prev_folded := _folded_damage
	_folded_damage = bool(skill.get("_folded_damage", false)) and XTianqi.active(state)
	# T1028：主招打完也跑挨打方「受击后」的状态脚本（不死之躯等），跟普通首领的 _establish 一样；追加普攻（follow）也跑（普通首领的强制追加、反击都走 apply，同样会跑）；元素免疫的 0 伤害不跑。
	# 普通首领的动作序列里人要到收尾才倒，这里也先撑着，跑完脚本再判倒下；没有这类状态的人原样
	var respond := (hm_direct or str(skill.get("tianqi_horseman", "")) == "follow") and value != 0.0 and t is XActor and XTianqi.active(state) and not t.effect_states("respond", false).is_empty()
	var was_immortal := t.immortal
	if respond:
		t.immortal = true
	execute_hp_damage(u, t, value, false)
	_folded_damage = prev_folded
	_horseman_direct = prev_hm
	_horseman_skill = prev_hm_skill
	var result := _action_resources.result(t)
	result.success = true
	r.hp = result.hpDamage
	r.hp_loss = maxf(0.0, hp_before - t.hp)  # T778 R4（P1-2）：记录主伤段实际净 HP 损失（过护盾/蓝染且不含残血溢出，保留 r.hp/shown 原显示口径）
	r.record_hp = floorf(maxf(0.0, float(r.hp)))
	if respond:
		r.state_value = value
		XStateEffects.run("respond", t, _state_context(u, skill if cast.is_empty() else cast, t, r))
		t.immortal = was_immortal
		_action_resources.refresh(t)
	r.result = result.duplicate(true)
	r.popupQueue = XResourceContext.popup_queue(result)
	r.shown = {"hp": r.hp, "mp": result.mpDamage, "tp": result.tpDamage}
	if not cast.is_empty() and u != t:
		r.user_popups = XResourceContext.popup_queue(_action_resources.result(u))  # 受击脚本的反弹
	_action_resources.publish()
	_action_resources.boss_output.leave_action()
	_action_resources = previous
	if t.hp <= 0.0 and t.is_dead():
		_die(t)
		r.died = true
	XTianqiRelicFx.note_undying(self, t)
	if not cast.is_empty() and u != t:
		if _horseman_root_kind == "":
			XTianqiSkills._reflect(u, t, r)
		else:  # T1031：骑士这一招挨到了，跟 apply 收尾一样记账，收尾时才还得了手（殉印判决、护短、铁壁护腕、剥落反击、饿狼）
			XTianqiQiyinEffects.after_apply(self, u, skill, t, r)
			XTianqiSkills.after_apply(self, u, skill, t, r)  # 里面含 _reflect
			XTianqiBreaker.after_apply(self, u, skill, t, r)
			XTianqiFukong.after_apply(self, u, skill, t, r)
			XGarou.applied(u, skill, t, r, true)
		r.user_died = u_alive and u.is_dead()
		if r.user_died:
			_die(u)
	XTianqiSuits.after_horseman_strike(self, u, skill, t, r, hm_direct)  # T778 R3（P1-2）：四骑士主技能直伤补齐不死蚩尤 6 件反伤挂点（机制追加段 follow 不触发）
	XTianqiAbyssWeapons.horseman_hit(self, u, t, hm_direct)  # T931 镜返：四骑士主技能也算直接命中
	r.views = views([t, u])
	XTianqiWeakAffix.note_hit(self, u, skill, t, r)  # 天启篇弱者专属词条：四骑士主动技的直接命中也发同一个通知（v0.3.1 第二节第 2 条）
	XTianqiBrandRealm.after_hit(self)  # 天启篇逆命境底（T514 核 P1-1）
	return r


## T1031：不经 apply 的敌人直伤（四骑士、五条悟试炼的领域斩击）扣血前的那段，跟普通首领同一条：
## 乘区（XDamage.calculate）→ 出手方脚本 → 固定减伤 → 挨打方脚本。raw＝公式值
func _cast_value(u: XBattler, t: XBattler, cast: Dictionary, raw: float, critical: bool, r: Dictionary) -> float:
	cast["_raw"] = raw
	var prev_record := _damage_record
	_damage_record = r
	var value := _damage_value(u, cast, t, critical, true)
	_damage_record = prev_record
	r.state_value = value
	return value


## 法宝浸染器灵的一下（XTianqiQiling.strike 调，T599）：照 horseman_strike 的做法直接走 executeHpDamage，量由 XTianqiQiling.settle 算。
## 不经 apply（攻击时、命中时、击倒后的挂点都不触发）。目标受击状态里的反弹照现行扣持有者
func qiling_strike(u: XBattler, t: XBattler, skill: Dictionary, raw: float, opts: Dictionary, el: Dictionary) -> Dictionary:
	var previous := _action_resources
	_action_resources = _new_lifecycle_resources()
	if previous != null:
		_action_resources.boss_output = previous.boss_output
	_action_resources.boss_output.enter_action(u, t)
	_action_resources.labels = {u: "a", t: "b"}
	var alive_before := u.is_alive()
	var r := {"type": "hit", "user": u, "target": t, "skill": skill, "missed": false, "evaded": false, "critical": false,
		"success": true, "hp": 0.0, "mp": 0.0, "tp": 0.0, "record_hp": 0.0, "added": [], "removed": [], "died": false}
	var val := XTianqiQiling.settle(self, u, t, raw, opts, el, skill)
	var prev_folded := _folded_damage
	_folded_damage = bool(opts.get("overflow", false)) and XTianqi.active(state)
	execute_hp_damage(u, t, val, false)
	_folded_damage = prev_folded
	var result := _action_resources.result(t)
	result.success = true
	r.result = result.duplicate(true)
	r.hp = result.hpDamage
	r.record_hp = floorf(maxf(0.0, float(r.hp)))
	r.popupQueue = XResourceContext.popup_queue(result)
	r.shown = {"hp": result.hpDamage, "mp": result.mpDamage, "tp": result.tpDamage}
	r.user_popups = XResourceContext.popup_queue(_action_resources.result(u))
	_action_resources.publish()
	_action_resources.boss_output.leave_action()
	_action_resources = previous
	if t.hp <= 0.0 and t.is_dead():
		_die(t)
		r.died = true
	r.user_died = alive_before and u.is_dead()
	if r.user_died:
		_die(u)
	r.views = views([t, u])
	return r


## O-180（rules10）一株莲 7303「对敌方全体造成伤害」（XStateEffects.LOTUS_DAMAGE_7303）：先记队友施放前的生命
func _lotus_hp(skill: Dictionary, targets: Array) -> Dictionary:
	if not (XStateEffects.LOTUS_DAMAGE_7303 and int(skill.get("id", 0)) == 7303):
		return {}
	var out := {}
	for t in targets:
		out[t] = t.hp
	return out


## 一株莲伤害段对一个敌人的属性倍率。原版＝技能属性（6）的有效度；
## T802（T801 复核 P2-2）：施放者穿天灾圣诞树（西游档）时这一段照霜木同化的属性口径——自然／寒冰两系按目标有效抗性取低者、
## 两系各 +30% 穿透（保吸收、低于 100% 不破免疫）、雪绒护手寒冰减伤，跟 XDamage 同一套函数（XXmasGearBattle.choose_assimilation_element／effective_target_resistance）。
## 一株莲这一段原本就不吃增伤（只按回复量折算），霜木的 +50% 自身增伤与按件转入的增伤也不加。
func _lotus_rate(u: XBattler, skill: Dictionary, e: XBattler, element: int) -> float:
	var strike := skill.duplicate()
	strike["damage"] = (skill.get("damage", {}) as Dictionary).duplicate()
	strike.damage["type"] = 1  # 一株莲本身是回复技，伤害段按伤害行动问霜木
	var opts := {"tianqi_logic": self}
	if XXmasGearBattle.assimilation_on(strike, u, opts):
		var frame := {"resistancePierce": 0.0, "resistancePierceByElement": XXmasGearBattle.pierce_by_element(strike, u, {}, opts)}
		var elem := XXmasGearBattle.choose_assimilation_element(e, frame, "normal", opts)
		return XXmasGearBattle.effective_target_resistance(e, elem, frame, opts)
	return e.element_rate(element) if element > 0 else 1.0


## 回复总量（各队友实际回复的生命之和，含拉起倒下的）× 50% × 各敌人的属性有效度（技能属性 6），不暴击；
## 走 executeHpDamage（护盾、真气减伤、Boss 输出照常），每个敌人一行命中记录
func _lotus_strike(u: XBattler, skill: Dictionary, targets: Array, before: Dictionary) -> Array:
	if before.is_empty():
		return []
	var total := 0.0
	for t in targets:
		total += maxf(0.0, t.hp - float(before.get(t, t.hp)))
	var base := floorf(total * XStateEffects.LOTUS_DAMAGE_RATE)
	var logs := []
	if base <= 0.0 or u.is_dead():
		return logs
	var element := int(skill.get("damage", {}).get("elementId", 0))
	for e in alive(enemies if u.is_actor() else actors):
		var previous := _action_resources
		_action_resources = _new_lifecycle_resources()
		if previous != null:
			_action_resources.boss_output = previous.boss_output
		_action_resources.boss_output.enter_action(u, e)
		_action_resources.labels = {u: "a", e: "b"}
		var value := floorf(base * _lotus_rate(u, skill, e, element) * XTianqiResist.mech_rate(self, u, e, "lotus:7303") * XTianqiNoX6.actor_direct_mult(u, e))  # T889（D511）：按回复量算的过一次魔抗；T996：去天启注视同比对齐敌人血量
		var r := {"type": "hit", "user": u, "target": e, "skill": skill, "missed": false, "evaded": false, "critical": false,
			"success": true, "hp": 0.0, "mp": 0.0, "tp": 0.0, "record_hp": 0.0, "added": [], "removed": [], "died": false, "lotus": true}
		execute_hp_damage(u, e, value, false)
		var result := _action_resources.result(e)
		result.success = true
		r.result = result.duplicate(true)
		r.hp = result.hpDamage
		r.record_hp = floorf(maxf(0.0, float(r.hp)))
		r.popupQueue = XResourceContext.popup_queue(result)
		r.shown = {"hp": result.hpDamage, "mp": result.mpDamage, "tp": result.tpDamage}
		_action_resources.publish()
		_action_resources.boss_output.leave_action()
		_action_resources = previous
		if e.hp <= 0.0 and e.is_dead():
			_die(e)
			r.died = true
		logs.append(r)
	return logs


## TorigoyaMZ_SkillChangeTo（BattleManager.startAction 链，在行动开始状态效果与武器解放之前）：技能／物品备注的
## <ChangeTo[id]: 条件> 按备注顺序逐条求值（a＝行动者），第一条为真就换成 id（技能换技能、物品换物品）。
## 不看换出来的能不能用、不递归。条件里的 Math.random() 每求值一次掷一次（rule 流 "changeto"）；
## 求值失败或写法不认识算假（原版 eval 抛错也算假）。参照 skill_change_to_probe。
func change_to(u: XBattler, skill: Dictionary) -> Dictionary:
	if XTianqiEnemyLine.side(u, skill, "ignore_change_to"):
		return skill  # T993
	var season := XTianqiRelicFx.season(self, u, skill)  # T1028 乱时「移时」
	if not season.is_empty():
		return season
	for e in change_to_conditions(skill):
		if _change_to_test(u, str(e[1])):
			return XDB.rec("Items" if is_item(skill) else "Skills", int(e[0]))
	return skill


## 同上，只管条件里不掷随机数的（估伤用，不动随机流）；有随机的原样返回
func change_to_fixed(u: XBattler, skill: Dictionary) -> Dictionary:
	var list := change_to_conditions(skill)
	return skill if list.is_empty() or list.any(func(e): return str(e[1]).contains("random")) else change_to(u, skill)


static var _change_to_cache := {}
static var _change_to_exprs := {}
## MV extractMetadata 的 <键:值>：键含 ChangeTo[数字] 的逐条 [id, 条件]，同键后者覆盖、位置不变（对象键序）。
static func change_to_conditions(rec: Dictionary) -> Array:
	var note := str(rec.get("note", ""))
	if not note.contains("ChangeTo["):
		return []
	if _change_to_cache.has(note):
		return _change_to_cache[note]
	var meta := {}
	var key_re := RegEx.create_from_string("ChangeTo\\[(\\d+)]")
	for m in RegEx.create_from_string("<([^<>:]+)(:?)([^>]*)>").search_all(note):
		if key_re.search(m.get_string(1)):
			meta[m.get_string(1)] = m.get_string(3) if m.get_string(2) == ":" else ""
	var out := []
	for k in meta:
		out.append([int(key_re.search(k).get_string(1)), meta[k]])
	_change_to_cache[note] = out
	return out


## 条件求值：只认正式数据用到的写法（Math.random() 比较、a.hp／a.mhp 算式），换成 Godot Expression；别的标识符一律算假。
func _change_to_test(u: XBattler, code: String) -> bool:
	if not _change_to_exprs.has(code):
		var e := code.strip_edges().replace("小于", "<").replace("大于", ">").replace("&lt;", "<").replace("&gt;", ">")
		e = e.replace("Math.random()", "change_to_roll()")
		var ok := true
		for w in RegEx.create_from_string("[A-Za-z_$][A-Za-z_0-9$.]*").search_all(e):
			if not ["change_to_roll", "a.hp", "a.mhp"].has(w.get_string()):
				ok = false
		var ex := Expression.new()
		_change_to_exprs[code] = ex if ok and ex.parse(e, ["a"]) == OK else null
	var expr: Expression = _change_to_exprs[code]
	if expr == null:
		return false
	var v = expr.execute([u], self, false)
	return not expr.has_execute_failed() and bool(v)


## 条件里的 Math.random()：Expression 以本对象为 base 调用
func change_to_roll() -> float:
	return _float("changeto")


## YEP_SkillCore <After Eval>（Game_Action.apply 每个目标结算完后 eval）里认得的一种写法（cc 悟空 fix5）：
##   var id = target._lastUsedSkill || 1;
##   BattleManager.queueForceAction(user, id, -2);
## 全库只有六耳猕猴的「模仿」856 这么写。_lastUsedSkill 原版没有任何代码写它（fix5 探针在 Object.prototype 上设拦截，整场 0 次），
## 恒为 undefined，所以就是「行动者对上次目标（-2）强制普通攻击 1」：queueForceAction 排进 $gameTemp.forceActionQueue 并 clearResults，
## 这次行动结束后的事件阶段（processForcedAction）立刻插队执行，先于本回合还没行动的人（探针：856 → 强制 1 打倒 a8 → 再轮到 a10）。
## 回退：SKILL_AFTER_EVAL_FORCE = false 回到 fix5 前（不执行，少这一次强制行动）。
static var SKILL_AFTER_EVAL_FORCE := true
static var _after_eval_cache := {}
static var _after_eval_re: RegEx = null


## 技能 <After Eval> 认出的强制行动 [技能, 目标序号]；认不出返回 []（测试也用它数「模仿」带出的强制行动）
static func after_eval_force_of(skill: Dictionary) -> Array:
	var id := int(skill.get("id", 0))
	if not _after_eval_cache.has(id):
		if _after_eval_re == null:
			_after_eval_re = RegEx.create_from_string("<After Eval>\\s*var id = target\\._lastUsedSkill \\|\\| (\\d+);\\s*BattleManager\\.queueForceAction\\(user, id, (-?\\d+)\\);\\s*</After Eval>")
		var m := _after_eval_re.search(str(skill.get("note", "")))
		_after_eval_cache[id] = [int(m.get_string(1)), int(m.get_string(2))] if m != null else []
	return _after_eval_cache[id]


func _after_eval_force(u: XBattler, skill: Dictionary) -> void:
	if not SKILL_AFTER_EVAL_FORCE or is_item(skill):
		return
	var f := after_eval_force_of(skill)
	if f.is_empty():
		return
	if _action_resources != null:
		XStateEffects.queue_force(u, int(f[0]), int(f[1]), _action_resources)
	else:
		XStateEffects.queue_force_quiet(u, int(f[0]), int(f[1]))


## YEP_WeaponUnleash processUnleash（BattleManager.startAction 链）：这一招是此刻的普攻（物品、别的技能不换）时，
## 按 weapon_unleashes() 的顺序逐条试：技能此刻不能用就跳过（不掷），能用才掷一次（rule 流 "unleash"），掷数不大于几率就换成它。
## 「能用」照原版 canUse 含 meetsUsableItemConditions 的 canMove：不能行动（强制行动）时全跳过，原技能照常执行。
## 走 execute 的都算（手动、自动、挂机、智能 AI、强制行动）；反击不走 startAction，不换。参照 weapon_unleash_probe。
func weapon_unleash(u: XBattler, skill: Dictionary) -> Dictionary:
	if is_item(skill) or int(skill.get("id", 0)) != u.attack_skill_id():
		return skill
	for e in u.weapon_unleashes():
		var sk := XDB.rec("Skills", int(e[0]))
		if sk.is_empty() or not can_move(u) or not can_use(u, sk):
			continue
		if _float("unleash") > float(e[1]):
			continue
		return sk
	return skill


## 启封（T977）：这个人这次主行动是普攻解放出来的招（武器 <Weapon Unleash>；变招后仍算普攻的霸王连斩、红丸除外）。
## 固定打一套，不引出回响、震印重施、弓与冠再射、钥匙串
var _unleashed := {}

func unleashed(u) -> bool:
	return bool(_unleashed.get(u, false))


## 新源 v0.35 起（YEP_BattleEngineCore invokeAction 第 2098 行）：敌人被反击判中时先挨这一下、再反击；角色照旧「反击代替挨打」。
## false 回到旧源 v0.28（敌人也是反击代替挨打）。
static var COUNTER_AFTER_HIT := true
## v0.53.01 installCounterGuardRuntime（invokeCounterAttack 包装）：反击者是敌人、却已不在敌群里时跳过这次反击（原版是防 Game_Action 找不到队伍索引报错）。
## 重制的 enemies 开战后不增不减，正常战斗走不到；跟原版一样留着防外部造的敌人。false 不看敌群（v0.53.01 以前）。参照 mv_oracle/counter_guard_probe.cjs。
static var COUNTER_GUARD := true
var counter_guard_skipped := 0
var _last_receiver: XBattler = null
var _substituting: XBattler = null
## T773 R1：_invoke_normal 正在打的目标；这一次 apply 是不是主动那一招的直接命中（null＝不在 apply 里，或西游档）。XTianqiBreaker 读
var _direct_target: XBattler = null
var _hit_direct = null
## 出手处正在打的这一段是外源攻击速度多出来的份时＝技能号，否则 0；_extra_hit＝这一次 apply 就是那一段（XTianqiBreaker.extra_hit），比例不到 1 的是尾击（T977）
var _extra_seg := 0
## T928：正在打装备条件段追加的那几段时的出手者（XActionSequence._in_gear_if），这几段不回 TP
var _gear_seg_user = null
var _extra_rate := 1.0  # T863：那一段的伤害比例
var _steal_seg := {}  # T978：正在结算的这一下的吸血效率和已用掉的单段上限（XTianqiAffixBattle.steal_seg）
var _seg_set := 0  # T977：正在打第几套（0 起），红印按套涨伤
var _exec_forcing := false  # T863：正在跑的 execute 是不是强制行动（怒击之类的普攻不吃连击、指虎）
var _extra_hit := {}
var _tp_once := {}  # T1021：上一次 act()／回合边界起已经按 tpOnce 回过 TP 的人


func is_substituting(b: XBattler) -> bool:
	return b != null and is_same(_substituting, b)

## YEP_BattleEngineCore 的 invokeAction：先判魔法反射（魔法、几率 mrf；YEP_ElementCore 再加属性反弹，任何命中类型），再判反击（物理、目标能行动、几率 cnt），否则正常生效。
## 反射：行动作用到行动者自己。反击：目标对行动者普通攻击，原行动对该目标无效。
## dsPassiveSkill 必中（角色的 SkillCertainHit 被动）时不会被反射/反击。MV 不区分敌我。
func _invoke(u: XBattler, skill: Dictionary, t: XBattler) -> Array:
	var prev_hand = XTianqiElements.hold(u)  # T943：行动收尾的追击、派生直接走这里，不经 execute
	var logs: Array
	if not XTianqiQiling.on(self):
		logs = _invoke_core(u, skill, t)
	else:
		XTianqiQiling.invoke_begin(self)
		logs = XTianqiQiling.invoke_end(self, _invoke_core(u, skill, t))  # 法宝浸染器灵（T599 R1）：监听要播的记录插到触发它的那条命中后面
	XTianqiElements.hold(prev_hand)
	return logs


func _invoke_core(u: XBattler, skill: Dictionary, t: XBattler) -> Array:
	# Game_Battler.setLastTarget（YEP invokeAction）：强制行动「上次目标」用
	u.last_target_index = maxi(0, (actors if t.is_actor() else enemies).find(t))
	var sure := certain_hit(u, skill)
	var yomi_no_cnt := XYomiJingliu.no_counter(u, skill)
	var elem_ref := 0.0 if yomi_no_cnt else XDamage.element_reflect_rate(skill, u, t)
	var mrf := 0.0 if sure else (t.mrf if XDamage.is_magical(skill) else 0.0) + elem_ref  # 属性反弹不看命中类型；T775 西游档黄泉 4 专属技免属性反弹（普通魔反按实际命中类型照旧）
	if mrf > elem_ref:
		var still := XTianqiWeakB3A.still_cut(self, t)  # 弱者专属词条 荒天弟「至尊骨」（T905）：傲立时扣掉金璇波纹功的魔法反射，属性反弹不动
		if still > 0.0:
			mrf = clampf(t.xparam(5) - still, 0.0, 1.0) + elem_ref
	if XHangUpHeartsteel.suppress_party_offense(self) and t.is_actor() and not u.is_actor():
		mrf = 0.0
	if _float("reflection") < mrf:
		_reflecting = true  # 导入角色平衡：反射回行动者自己的结算照样缩放
		var race_prev = XRaceBattle.derived_begin(self)  # 种族：反射是独立数值来源，不是原行动
		XBlackFlash.nested += 1  # 黑闪 invokeMagicReflection 包装
		XTianqiWeakAffix.push_kind(self, XTianqiWeakAffix.COUNTER)  # 天启篇弱者专属词条：原生反射（反射按此刻的目标判，被引导时就是引导者）
		var rs := [skill._hm_strike.call(u)] if skill.has("_hm_strike") else XSukuna.apply(self, u, skill, u) if XSukuna.wraps(u, skill) else [apply(u, skill, u)]  # 宿傩 Game_Action.apply 包装
		XTianqiWeakAffix.pop_kind(self)
		XBlackFlash.nested -= 1
		XRaceBattle.derived_end(self, race_prev)
		_reflecting = false
		for r in rs:
			r.reflected = true
			if not XTianqiLedger.is_recast(self):
				XGarou.applied(u, skill, u, r, true)  # 饿狼 apply 包装：反射回饿狼自己照样记帧，行动结束对自己加解析、进化 +1（DV，审查 42 P3-2，参照 raven_reflect_probe refg.*）
				XRaven.applied(self, u, skill, u, r, true)  # 渡鸦 Game_Action.apply 包装：反射回渡鸦自己时同一个 Game_Action 照样记帧（鸦啄回 MP、黑暗侵蚀、狩猎／回响追加伤害落在渡鸦身上），原版实测 raven_reflect_probe
		return [{"type": "reflect", "user": u, "target": t}] + rs
	var cnt := t.cnt if XDamage.is_physical(skill) and t.is_alive() and not _restricted(t) and not sure and not XGarou.no_counter(t) and not XTianqiFukong.uncounterable(u) and not yomi_no_cnt else 0.0  # 饿狼 itemCnt 包装：不被原生反击；T648 芙空红光路滞空不被反击（5.3 挂点 6）；T775 西游档黄泉 4 专属技免反击
	if XHangUpHeartsteel.suppress_party_offense(self) and t.is_actor() and not u.is_actor():
		cnt = 0.0
	if cnt > 0.0 and XTianqiWeakB3B.stops_counter(self, u, skill, t):  # 弱者专属词条卡 3B（T911）：专属还手不被反击；齐格鲁德逆鳞能出时原生反击让位
		cnt = 0.0
	if cnt > 0.0 and XTianqiAttackLine.seg_tail(self, skill):  # T977：尾击不引反击
		cnt = 0.0
	if cnt > 0.0 and XTianqiCombat.enemy_counter_blocked(self, u, t):  # T783（D344）：启封一次我方行动最多被敌人反击 1 次
		cnt = 0.0
	if cnt > 0.0:
		var cut := XTianqiWeakB3A.still_cut(self, t) + XTianqiWeakB2.counter_cut(self, t)  # 天启篇弱者专属词条批 2B 布兰德瓦登「半人马竞技场」：戴着时扣掉反击 1162 那 30%（别的来源不动）
		if cut > 0.0:
			cnt = clampf(t.xparam(6) - cut, 0.0, 1.0)  # 在未夹的 xparam(6) 上先扣再夹：别的来源叠到 100% 以上时扣完仍可能满（先夹再扣会少算）
	cnt *= XTianqiHorsemen.counter_mult(self, t)  # T1031：识破、破产
	if cnt > 0.0 and XTianqiSkills.counter_rule(t) != null:
		return XTianqiSkills.invoke_counter(self, u, skill, t, cnt)  # 天启篇技能重构的原生反击（布兰德瓦登）：挨打后半伤凌空斩、同一次敌人行动最多反一次
	if _float("counter") < cnt:
		if COUNTER_AFTER_HIT and not t.is_actor():
			# v0.35 起 YEP invokeAction：敌人反击跟在挨打之后——先正常生效；挨打的还是它（没被掩护）、还活着能行动、出手者也活着才反击
			var hit := _invoke_normal(u, skill, t)
			if is_same(_last_receiver, t) and t.is_alive() and can_move(t) and u.is_alive() and not _counter_guarded(t):
				XTianqiCombat.mark_enemy_countered(self, u, t)
				var c := _counter_attack(u, t)
				c[0].after_hit = true  # 画面：同一次 invokeAction，日志外层 pushBaseLine／popBaseLine 只一对（sequence_player._play_results）
				hit.append_array(c)
			return hit
		if _counter_guarded(t):
			return []  # 反击代替挨打（角色、或旧源的敌人），守卫跳过就什么都不发生，同原版
		XTianqiCombat.mark_enemy_countered(self, u, t)
		return _counter_attack(u, t)
	var rw_hit := _invoke_normal(u, skill, t)
	rw_hit.append_array(XTianqiRunewordSigs.after_single_hit_counter(self, u, skill, t))  # T680（2O 怒击）：挨单体攻击后 15% 单段必暴普攻反击（每行动 1 次、每回合 2 次）
	rw_hit.append_array(XTianqiSkills.gear_counter(self, u, t, rw_hit))  # T941（含责）：挨打后按装备的几率反击
	return rw_hit


## CounterGuard：反击者是敌人且不在敌群里（$gameTroop.members() 含隐藏的）就跳过，记一次
func _counter_guarded(t: XBattler) -> bool:
	if COUNTER_GUARD and not t.is_actor() and not enemies.has(t):
		counter_guard_skipped += 1
		return true
	return false


## invokeCounterAttack：反击者对行动者普通攻击。cast 非空时换成这一招（天启篇技能重构的反击招，伤害 × scale）
func _counter_attack(u: XBattler, t: XBattler, cast := {}, scale := 1.0) -> Array:
	XTianqiWeakB3B.countered(self, t)  # 弱者专属词条 齐格鲁德（T911）：同一根里原生反击和逆鳞只出一个
	var race_prev = XRaceBattle.derived_begin(self)  # 种族：反击是独立数值来源，不是原行动
	XBlackFlash.nested += 1  # 黑闪 invokeCounterAttack 包装
	var prev_scale := XTianqiSkills.follow_scale
	XTianqiSkills.follow_scale = scale
	XTianqiSkills.counter_depth += 1  # 反击里的命中：XTianqiSkills.after_apply 认得出（护短不把敌人反击打中队友记成「被打」）
	XTianqiWeakAffix.push_kind(self, XTianqiWeakAffix.COUNTER)  # 天启篇弱者专属词条：原生反击（含技能重构的反击招）
	var framed := XTianqiElementEffects.frame_begin(self, t)  # 天启篇元素效果（T480）：反击是独立行动，单独掷
	var prev_sub := _substituting
	_substituting = null
	XTianqiOrbSets.begin_exec(self, t)  # T764 R1（P3-1）：反击物理命中用到剑魄后当场消耗，不白吃
	var back: Dictionary = t.attack_skill() if cast.is_empty() else cast
	var last := XTianqiTierDvup.swap_last(self, t, int(back.get("id", 0)))  # T939：反击里的派生按反击那一招算，完了还回去
	var r := apply(t, XAlienBattle.project(t, back), u)  # invokeCounterAttack：反击者 setAttack（异化逆祷：反击也读投影）
	XTianqiTierDvup.swap_last(self, t, last)
	XTianqiOrbSets.end_exec(self, t)
	_substituting = prev_sub
	var fx_logs := XTianqiElementEffects.frame_end(self, t) if framed else []
	XTianqiWeakAffix.pop_kind(self)
	XTianqiSkills.follow_scale = prev_scale
	XTianqiSkills.counter_depth -= 1
	XBlackFlash.nested -= 1
	XRaceBattle.derived_end(self, race_prev)
	r.counter = true
	return [{"type": "counter", "user": t, "target": u}, r] + fx_logs


## invokeNormalAction：掩护后正常生效；_last_receiver 记实际挨打的（v0.35 敌人反击判 receiver === target）
func _invoke_normal(u: XBattler, skill: Dictionary, t: XBattler) -> Array:
	if skill.has("_hm_strike"):  # T1031：四骑士的一段，数由骑士自己的结算出
		_last_receiver = t
		return [skill._hm_strike.call(t)] + XToji.reflect(self, t)
	var tt := substitute_for(skill, t)
	if is_same(tt, t):
		tt = XTianqiBrandRealm.hufa_guard_for(self, u, skill, t)  # T681（3C 道法护法）：每场 1 次替残血队友挡下敌方单体伤害（西游档／关开关恒原目标）
	_last_receiver = tt
	var prev_sub := _substituting
	_substituting = tt if not is_same(tt, t) else null
	var prev_direct := _direct_target
	_direct_target = tt
	if not XTianqiLedger.is_recast(self):
		XXuanBattle.note_target(tt)  # 璇 Game_Action.apply 包装：记主行动打到的敌人（棱光跟打）。记在这里不进 apply：子行动是新 Game_Action，黄泉扩散、镜流补段 oldApply 绕过（审查 35b P3-1）
	u = XTusu.apply_subject(u, skill)  # 屠苏 subject 包装：apply 里面各层（饿狼、云裳、渡鸦等）看到的出手者是屠苏
	var used := _lotus_all(skill) or (int(skill.get("scope", 0)) in [9, 10]) == tt.is_dead()
	# 黄泉（modules.json 第 9 个）、甚尔（10）、宿傩（18）的 Game_Action.apply 包装在饿狼（19）、云裳（31）之内：
	# 整次包装跑完再走外层的饿狼记帧与云裳指令／种针／觉醒引爆（沙僧二审 S2-1-03；镜流、渡鸦只管自己的行动，这里没有）
	var wrapped := []
	if XTusu.segments(skill) > 1:
		wrapped = XTusu.apply_segments(self, u, skill, tt)  # 止戈环 60 级 apply 包装（最外层）：点射 2 段、贯日 3 段、敕令 2 段
	elif XLiuying.wraps(u, skill, tt):
		wrapped = XLiuying.apply(self, u, skill, tt)  # 流萤（第 34 个，在云裳、饿狼之外）：付费、护盾、冷却、印记、扩散、单目标额外段、再释放
	elif XYomiJingliu.wraps(u, skill, tt):
		# 黄泉：施集真赤、充残梦、扩散到其余敌人（扩散各次接在主目标之后）
		XYomiJingliu.before_apply(self, u, skill, tt)
		var r := apply(u, skill, tt)
		wrapped = [r] + XYomiJingliu.after_apply(self, u, skill, tt, r)
	elif XSukuna.wraps(u, skill):
		wrapped = XSukuna.apply(self, u, skill, tt)  # 宿傩：捌两段、伤口、神灶蓄力
	elif XToji.wraps(u, skill):
		wrapped = XToji.apply(self, u, skill, tt)  # 甚尔：计段、天逆鉾封印、万里锁溅射
	else:
		wrapped = [null]
	if wrapped != [null]:
		var w_out := wrapped
		if not XTianqiLedger.is_recast(self):
			var last := {}  # 外层看到的 target.result()：对主目标的最后一段
			for x in wrapped:
				if x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), tt) and is_same(x.get("user"), u):
					last = x
			if not last.is_empty():
				XGarou.applied(u, skill, tt, last, used)
			w_out = wrapped + XYunshang.after_wrapped(self, u, skill, tt, wrapped, used)
		_substituting = prev_sub
		_direct_target = prev_direct
		return w_out
	XYomiJingliu.j_before(self, u, skill, tt)  # 镜流 apply 包装（原 apply 之前）：主目标、绽放、放血、记印记
	var r := apply(u, skill, tt)
	if not XTianqiLedger.is_recast(self) and not XTianqiAttackLine.seg_tail(self, skill):
		XGarou.applied(u, skill, tt, r, used)  # 饿狼 Game_Action.apply 包装：本帧命中与伤害、琦玉模式
		XRimuru.on_hit(u, skill, tt, r)  # 西游档利姆露：记录本招敌方实际命中与目标（T708）
		XYomiJingliu.j_applied(u, skill, tt, r, used)  # （j_before 在 apply 之前）  # 镜流 Game_Action.apply 包装：主目标、命中
		XRaven.applied(self, u, skill, tt, r, used)  # 渡鸦 Game_Action.apply 包装：神话形态、鸦啄回 MP、黑暗侵蚀、按目标累计伤害
	var n_out := [r] + XToji.reflect(self, tt)
	if not XTianqiLedger.is_recast(self) and not XTianqiAttackLine.seg_tail(self, skill):
		n_out.append_array(XYunshang.applied(self, u, skill, tt, r, used))  # Game_Action.apply 包装：云裳指令、种针、拆神驱散、觉醒引爆
	_substituting = prev_sub
	_direct_target = prev_direct
	return n_out


## BattleManager.applySubstitute：目标濒死（活着且 hp < mhp/4）、技能不是必中时，同队出战成员里第一个能掩护的替它挨打
## （第一个就是目标自己时不换）。掩护要能行动：特殊旗标同原版；dsPassiveSkill 的 passiveSUBS 原版倒下也挡，改为要能行动（O-048）。
const SUBSTITUTE_NEEDS_MOVE := true

func substitute_for(skill: Dictionary, t: XBattler) -> XBattler:
	if not (t.is_alive() and t.hp < t.mhp / 4.0) or int(skill.get("hitType", 0)) == 0:
		return t
	if XTianqiWeakAffix.guided(self, t):
		return t  # 天启篇弱者专属词条：被专属引导成功的那一个目标，原生掩护不再换人
	for m in (actors if t.is_actor() else enemies):
		if m.is_substitute() and (can_move(m) or not SUBSTITUTE_NEEDS_MOVE and not m.traits_set(62).has(2)):
			return m
	return t


static func certain_hit(u: XBattler, skill: Dictionary) -> bool:
	if not u.is_actor():
		return false
	if XTianqiSkills.is_certain_hit(u, skill):  # T783（D344 方式 β）：启封按档必中白名单（保留物理/魔法身份但真必中、不被反击/魔反）
		return true
	if XTianqiSuits.sure_hit(u, skill):  # T778（#196 冰冷套装 3 件）：冰刺术必中（西游档／关开关恒 false）
		return true
	if XQiyu.certain_skill(u, skill):  # 琦玉 163 的技能必中、不被反击反射（installQiyuDimensionRuntime）
		return true
	if XCat.sure_segment(u):  # 哈基米剑技的必中剑段：itemHit 1、itemEva／itemCnt 0（技能都是物理，魔法反射本来就是 0）
		return true
	var ch: Dictionary = u.passive_cache().get("certainHit", {})
	return bool(ch.get("global", false)) or ch.get("bySkill", {}).has(int(skill.id))


## Game_Action.itemHit 正式版链：dsPassiveSkill 必中被动 → 1；否则 YEP_HitAccuracy 的命中公式
##（参数「Accuracy Formula」，西游为 skillHitRate * (userHitRate - targetEvadeRate) * 1.2；
## userHitRate 物理 user.hit、魔法 user.hit*1.1、必中 10000000；targetEvadeRate 物理 target.eva、魔法 target.mev、必中 0）；
## 最后 installDamageElementRuntime 夹到 0～1。Olivia_AntiPlayerStress 的命中修正在西游关闭（Hit Rate Stacking=false）。
func item_hit(u: XBattler, skill: Dictionary, t: XBattler) -> float:
	if XTianqiBreaker.sure_hit(self, u, skill, t):  # T773：破印兵器·钝锋必中（装备来源，D349）
		return 1.0
	if XLiuying.sure(u, skill):  # 流萤两招 itemHit 包装（新源第 34 个，在谷雨之内、云裳之外；谷雨只管谷雨的技能）：必中
		return 1.0
	if XGuyu.sure_hit(skill):  # 谷雨 itemHit 包装：绽放、终结、治疗必中（T783 启封收紧仅留治疗，终结走白名单）
		return 1.0
	if certain_hit(u, skill) or XYomiJingliu.sure(u, skill) or XYunshang.sure(u, skill) or XGojo.sure(u, skill) or XTianqiReid.sure(u, skill):  # 黄泉技能、云裳伤害技能 itemHit 包装：必中（五条悟领域中的术式也是）
		return 1.0
	if XNumberBoost.sure_hit(skill, u, t):  # 米拉／渡鸦数值池 itemHit 包装（在甚尔里面，影速加成只给甚尔自己）：归属技能打敌人必中（T783 启封收紧走白名单）
		return 1.0
	var base_hit := clampf(_hit_formula("Accuracy Formula", "skillHitRate * (userHitRate - targetEvadeRate)", u, skill, t) + XToji.hit_bonus(u, skill, t), 0.0, 1.0)  # 甚尔 itemHit 包装：天与咒缚影速
	var rw_hit := XTianqiRunewordSigs.item_hit(self, u, skill, t, base_hit)  # T680（2L 曜日第 1 回合普攻必中；2O 一叶障目 -20% 命中）
	var orb_hit := XTianqiOrbSets.item_hit(self, u, skill, t, rw_hit)  # T764（雷鸣）：敌方全体命中率降低（首领减半；西游档原样）
	var br_hit := XTianqiBreaker.target_hit_add(self, u, t)  # T773 C2（点星铳星标）：全队命中 +10%
	return clampf(orb_hit + br_hit, 0.0, 1.0) if br_hit > 0.0 else orb_hit


## itemCri（各包装由内到外；T662 拆出 item_cri_raw 供暴击溢出转化共用同一套 XNumberBoost／crit_after_cev 链）
func item_cri(u: XBattler, skill: Dictionary, dt: XBattler) -> float:
	return clampf(item_cri_raw(u, skill, dt), 0.0, 1.0)


func item_cri_raw(u: XBattler, skill: Dictionary, dt: XBattler) -> float:
	if XTianqiBreaker.no_crit(self, u):  # T773：破印兵器·钝锋禁暴
		return 0.0
	if XTianqiHorsemen.crit_immune(dt):  # 天启四骑士：勇者暴击免疫
		return 0.0
	if XTianqiQiyinRule.no_crit(self, u):  # 七印祭坛魔塔：没有暴击（七印书卷只让敌人不暴击）
		return 0.0
	if XTianqiCombat.crit_immune(dt):  # 免暴击标记（T285 r3）：不经暴击闪避，天启篇暴闪封顶吃不掉
		return 0.0
	if XGuyu.sure(skill):  # 谷雨 itemCri 包装：绽放、终结、治疗不暴击
		return 0.0
	# dsPassiveSkill itemCri：(攻击方暴击率＋被动 critPush)×(1－目标暴击回避)；v0.62.12 installCritFloor：攻击方这一项 ≤0 时按 0 算
	# （修负暴击率碰上 >100% 暴击回避负负得正），下面猫心必暴、云裳加成照旧（Kyo 11-01：必暴可以暴）
	# 米拉／渡鸦数值池 itemCri 包装（在甚尔里面）：渡鸦的非归属动作读面板暴击不带魂海加成
	var cri := XNumberBoost.item_cri(skill, u, dt, func():
		var rate := u.cri + ((u as XActor).crit_push(skill) if u is XActor else 0.0) + XTianqiFukong.cri_bonus(u, dt) + XTianqiRunewordSigs.cri_bonus(self, u, dt) + XTianqiOrbSets.cri_bonus(self, u, skill) + XTianqiSuits.cri_bonus(self, u) + XTianqiRelicFx.cri_bonus(self, u, skill, dt)  # T1028（星锤印）；T778（#181 九天玄女神赐 +8% 暴击）；T764（剑魄下次物理暴击率）；T680（2L 战争呐喊 +8%／洞悉破绽 +10%／2M 致残敌降暴）；T649 芙空异化路：侵蚀每层暴击率 +6%
		return XTianqiCombat.crit_after_cev(rate, u, skill, dt) if bool(skill.damage.critical) else 0.0)  # 甚尔 itemCri 包装：五感时目标暴击闪避 ×0.34；天启篇减法、甚尔底子减半（T285）
	if XCat.weak_segment(u):  # 哈基米必中剑段且学了至圣喵心：itemCri 1
		cri = 1.0
	cri = XYunshang.cri(u, skill, cri)  # 云裳 itemCri 包装：戴织神天梭 +3
	cri = XTianqiSkills.item_cri(u, skill, dt, cri)  # 天启篇技能重构：心法条件必暴
	cri = XTianqiGearBookFx.recast_cri(skill, dt, cri)  # T962：大地祭祀 2 件再放地震术对生命低于 30% 目标必暴
	cri *= XTianqiRewards.cri_mult(u)  # 天启篇奖励：替身的钥匙串（暴击率归零，半强度减半）
	cri = XTianqiQiyinEffects.cri(self, u, cri)  # 天启篇黑印 5 件：一次用掉 5 层砝码必定暴击
	cri = XTianqiTrumpet.cri(u, cri)  # 天启篇号卷四号：暴击率 −10%
	cri = XTianqiRunewordSigs.cri_force(self, u, skill, cri)  # T680（2L 曜日第 1 回合普攻必暴／2O 怒击反击必暴，在敌暴免之后）
	var wv := XTianqiWeakC2B.crit_verdict(self, u)  # 弱者专属词条 涅斐莉「强袭之力」（T883）：整招必暴／整招不暴（本来就必暴的照旧）
	if wv == 0:
		wv = XTianqiWeakB3A.crit_verdict(self, u)  # 曼德斯「匿影术」（T905）：没露馅的下一招整招必暴
	if wv == 0:
		wv = XTianqiSkills.next_crit(self, u)  # T952：换刃、雾蕴杀意的下一击
	if wv != 0 and cri < 1.0:
		cri = 1.0 if wv > 0 else 0.0
	return maxf(0.0, cri)


## itemEva：YEP「Evade Formula」（西游为 0）夹到 0～1。原版闪避已并入命中公式。
func item_eva(u: XBattler, skill: Dictionary, t: XBattler) -> float:
	if XTianqiBreaker.sure_hit(self, u, skill, t):  # T773：破印兵器·钝锋必中
		return 0.0
	if XTianqiSkills.is_certain_hit(u, skill):  # T783（D344 方式 β）：启封白名单必中不被任何闪避拦截
		return 0.0
	if XTianqiSuits.sure_hit(u, skill):  # T778（#196 冰冷套装 3 件）：冰刺术不被闪避（西游档／关开关恒 false）
		return 0.0
	if XLiuying.sure(u, skill):  # 流萤两招 itemEva 包装：不闪避（在甚尔外层，影速不加）
		return 0.0
	if XGuyu.sure_hit(skill) or XCat.sure_segment(u):  # 谷雨 itemEva 包装：绽放、终结、治疗不闪避（T783 启封仅留治疗）；哈基米必中剑段
		return 0.0
	if XYunshang.sure(u, skill) or XSukuna.no_evade(u, skill, t) or XToji.sure(u, skill) or XGojo.sure(u, skill) or XTianqiReid.sure(u, skill) or XTianqiRunewordSigs.no_evade(self, u, skill):  # T680（2L 曜日／2N 鹰眼不闪避）；云裳伤害技能、宿傩斩击打有看破的目标、甚尔五感主技能／武器库 itemEva 包装：不闪避
		return 0.0
	# 镜流黄泉的包装在甚尔里面：必中只把内层闪避压成 0，甚尔照样加目标的影速（审查第 18 期 P3②，参照 toji_eva_probe）
	# 米拉／渡鸦数值池的 itemEva 包装也在甚尔里面（归属技能只打敌人，敌人不会天与咒缚，影速恒 0）
	var base := 0.0 if XYomiJingliu.sure(u, skill) or XNumberBoost.sure_hit(skill, u, t) else _hit_formula("Evade Formula", "0", u, skill, t)
	return clampf(base + XToji.eva_bonus(u, skill, t), 0.0, 1.0)  # 甚尔 itemEva 包装：被打时天与咒缚影速


static var _hit_exprs := {}

func _hit_formula(key: String, fallback: String, u: XBattler, skill: Dictionary, t: XBattler) -> float:
	var p := XDB.plugin("YEP_HitAccuracy")
	var kind := "Physical" if XDamage.is_physical(skill) else "Magical" if XDamage.is_magical(skill) else "Certain"
	var user_rate := _eval_hit(str(p.get("User %s Hit" % kind, "user.hit")), u, t, {})
	var target_rate := 0.0 if XTianqiRunewordSigs.ignore_evade(self, u) else _eval_hit(str(p.get("Target %s Evade" % kind, "0")), u, t, {})  # T680（2N 鹰眼）：攻击不被闪避
	return _eval_hit(str(p.get(key, fallback)), u, t, {"skillHitRate": float(skill.get("successRate", 100)) * 0.01,
		"userHitRate": user_rate, "targetEvadeRate": target_rate})


func _eval_hit(code: String, u: XBattler, t: XBattler, extra: Dictionary) -> float:
	var names := ["user", "target", "a", "b", "subject"] + extra.keys()
	var key := code + "|" + ",".join(names)
	if not _hit_exprs.has(key):
		var e := Expression.new()
		_hit_exprs[key] = e if e.parse(code, names) == OK else null
	var expr: Expression = _hit_exprs[key]
	if expr == null:
		return 0.0
	var v = expr.execute([u, t, u, t, u] + extra.values(), null, false)
	return float(v) if not expr.has_execute_failed() and (v is float or v is int) else 0.0


## 兼容现有扩展：_damage_value 覆写的是已结算终值，不能在其返回后再乘一轮状态倍率。
## 新的基础数值夹具／扩展覆写 _calculate_damage，默认路径会统一执行 Confirm→固定减伤→React。
## push：本次是 _apply 的结算（伤害／治疗时挂状态在 Confirm 之后、React 之前，见 _push_states）；逆祷算预算的内层调用不挂
## （原版逆祷包装在 Codex 之外，内层 heal 动作的结果不进结算，参照 pushstate prayer 读码）
func _damage_value(u: XBattler, skill: Dictionary, t: XBattler, critical: bool, push := false) -> float:
	if skill.get("_alienMode", "") == "prayer":
		return XAlienBattle.prayer_heal(self, u, skill, t)  # 异化逆祷 makeDamageValue 包装：按治疗技能算预算再分摊
	var calc := _calculate_damage(u, skill, t, critical)
	if not _damage_record.is_empty():
		_damage_record["best_row"] = calc.get("breakdown", {}).get("row", {})
		if XTianqiAttackLine.is_tail(self):
			_damage_record["settled"] = float(calc.get("settled", calc.value))  # 取整前的数：不足 1 点的尾击不算
	var ctx := _state_context(u, skill, t, _damage_record)
	if push:
		var sign := float(calc.value)  # 按 makeDamageValue（CodexDamage.calculate）的正负
		var push_row: Dictionary = calc.get("breakdown", {}).get("row", {})
		ctx.after_confirm = func(): _push_states(u, skill, t, sign, push_row)
	return XTusu.segment_value(XToji.record(u, skill, t, calc, XDamage.finish(calc, skill, u, t, true, ctx)))  # 甚尔术师杀手：结算后记反弹；止戈环分段 makeDamageValue 包装：每段 ×1.2/段数


func _calculate_damage(u: XBattler, skill: Dictionary, t: XBattler, critical: bool) -> Dictionary:
	var off := XTianqiSkills.next_mute(self, u)  # T952 返修 1：反击、强制行动、派生不吃「下一招伤害 +N%」
	var res := _calculate_damage_now(u, skill, t, critical)
	XTianqiSkills.next_unmute(u, off)
	return res


func _calculate_damage_now(u: XBattler, skill: Dictionary, t: XBattler, critical: bool) -> Dictionary:
	var raw := _formula_raw(u, skill, t)
	critical = critical or XBlackFlash.boosted(t)  # 黑闪 modifyCritical 包装：黑闪必暴击
	XTianqiAffixBattle.crit_now = critical  # 天启篇词条「坚韧」：伤害钩子里看这一击是不是暴击
	var options := {"critical": critical, "vars": vars(), "rawValue": raw, "random": _rule(),
		"battleRound": maxi(1, turn), "raceAction": true, "tianqi_logic": self}  # 自然回合（原版 round()＝max(1, turnCount)），哈基米巨龙减伤钩子要
	var outcome := _formula_outcome
	# 云裳伤害钩子 split：七曜流霞元素、万法同裳两路、千军入袖收袖的各目标（公式对别的目标重新求值；没有就照常算一次）
	var res := XYunshang.calculate_split(skill, u, t, options, func(pt): return _formula_raw(u, skill, pt))
	_formula_outcome = outcome
	XTianqiAffixBattle.crit_now = false
	return res


## T813：实战求公式时不拍 XFormulaExecution 结果里的 after（双方事后快照，每段约 0.4 毫秒）；_formula_outcome 只用 value 与 diagnostic。
## 回退：FORMULA_NO_AFTER = false（照旧拍）。
static var FORMULA_NO_AFTER := true

## evalDamageFormula(target)：执行公式（实战路径），再经黑闪包装（觉醒 ×1.2、判黑闪）
func _formula_raw(u: XBattler, skill: Dictionary, t: XBattler) -> float:
	if skill.has("_raw"):
		_formula_outcome = {"value": skill._raw}
		return float(skill._raw)  # T1031：_cast_value 自己带来的公式值
	_formula_outcome = XFormulaExecution.run_item(skill, u, t, vars(), state.switches if state != null else {}, true, _rule(), _action_resources, not FORMULA_NO_AFTER)  # T813：after 快照战斗不读
	_formula_outcome.value = XBlackFlash.formula(self, u, skill, t, float(_formula_outcome.value))
	return float(_formula_outcome.value)


func _state_context(u: XBattler, skill: Dictionary, t: XBattler, record := {}) -> Dictionary:
	return {"attacker": u, "defender": t, "item": skill, "resources": _action_resources, "record": record,
		"party_members": actors,
		"variables": vars(), "switches": state.switches if state != null else {}, "random": _rule(),
		"critical": bool(record.get("critical", false)), "value": float(record.get("state_value", 0.0))}


## Game_Action.apply：行动者有道法「破甲」时，期间附加的破甲·真气（2705）用它的倍率（XZhenqi.pojia_actor）
func apply(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
	var prev_hand = XTianqiElements.hold(u)  # T943：反击、追击、派生各自的出手者
	var out := _apply_wrapped(u, skill, t)
	XTianqiElements.hold(prev_hand)
	XTianqiMaSpar.refill(self, u)  # T880 切磋：这一下里不经扣血结算掉的血也记上、回满
	return out


func _apply_wrapped(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
	u = XTusu.apply_subject(u, skill)  # 屠苏 Game_Action.apply／subject 包装（在绑定之外）：武装技能整个 apply 以屠苏为出手者
	XTianqiSkillPeak.apply_begin(u, skill)  # T884：这一下里挂的状态认得出是哪一招
	var r := _apply_body(u, skill, t)
	XTianqiSkillPeak.apply_end()
	return r


func _apply_body(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
	if XBinding.blocks_apply(u, t):
		return XBinding.unused_result(u, skill, t)  # 绑定 Game_Action.apply 包装：敌方效果打不到形态中的本体
	if XGojo.infinity_block(self, u, skill, t):  # 天启篇五条悟无下限：花 1 苍印整次拦下（同闪避）
		var blocked_r := XBinding.unused_result(u, skill, t)
		blocked_r.erase("unused")
		blocked_r.evaded = true
		return blocked_r
	if XTianqiBrandRealm.fenshen_block(self, u, skill, t):  # T681（3C 道法分神）：每场 1 次替身挡下敌方单体技能（西游档／关开关恒 false）
		var blocked_r := XBinding.unused_result(u, skill, t)
		blocked_r.erase("unused")
		blocked_r.evaded = true
		blocked_r.fenshen_blocked = true
		return blocked_r
	var tusu_cmd := XTusu.apply_command(self, u, skill, t)  # 屠苏 Game_Action.apply 包装：归形、易武、化武
	if not tusu_cmd.is_empty():
		return tusu_cmd
	var xuan_cmd := XXuanBattle.apply_command(self, u, skill, t)  # 璇 Game_Action.apply 包装：寄星、转移、回身
	if not xuan_cmd.is_empty():
		return xuan_cmd
	var hp_before := t.hp
	XTianqiQiyinEffects.before_apply(self, u, skill, t)  # 天启篇七印装备：记这一击前的生命（大刀阔斧溢出）
	XTianqiAffixBattle.before_apply(self, u, skill, t)  # 天启篇词条：斩获、回春要的这一击前生命
	var live := t is XEnemy and t.is_alive()
	var states_before: Array = t.state_ids.duplicate() if t is XActor else []
	var frame := {}
	if t is XActor:
		var outer := {}
		if STALE_TIMING:
			for f in _stale_frames:
				if is_same(f.t, t):
					outer = f
		if outer.is_empty():
			t.rv_tp_refreshed = false  # 本次 apply 的受伤充 TP 是否已 refresh（krz 状态缓存时序，见 raven.gd on_tp_refresh）
		else:
			# 嵌套（璇回光内置棱光那种 applyItemUserEffect 里再 apply）：外层已加的状态此刻按外层的标记定下来，
			# 陈旧的话 krz addState 已置 need_refresh，内层命中扣血就会刷掉；外层收尾只再看内层之后新加的
			if t.rv_tp_refreshed and _mark_stale(t, outer.before):
				t.rv_tp_refreshed = false
			outer.before = states_before
		if STALE_TIMING:
			frame = {"t": t, "before": states_before}
			_stale_frames.append(frame)
	var zhenhuo = XZhenhuo.apply_begin(self, u, skill, t)  # 至尊宝真火印记 Game_Action.apply 包装（外层）：记行动前印记、独特技能先挂印记
	var blocked := [false]
	var prev_hit = _hit_direct
	_hit_direct = XTianqiBreaker.hit_direct(self, u, skill, t)  # T773 R1：直接命中来源（斩风、指虎认它）
	var prev_steal := _steal_seg
	_steal_seg = {}
	var prev_extra := _extra_hit
	_extra_hit = XTianqiBreaker.extra_hit(self, u, skill, t, prev_hit)  # 外源攻击速度多出来的那一段；到这次 apply 收尾才还原，后面的钩子认得出尾击
	XTianqiSkillPeak.note_hit(self, u, skill, t)  # T884：数段（破绽先手）
	var abyss_direct = XTianqiAbyssWeapons.direct_begin(self, u, skill, t)  # T931：主动那一招直接打中的
	var r: Dictionary = XGuyu.apply(self, u, skill, t, func() -> Dictionary:
		# 心钢 Game_Action.apply 包装（在谷雨之内，谷雨已置行动执行标记）：巨人吞噬没放成或已结算过，整次不生效（审查第 29 期 P3-2）
		if XHeartsteel.blocks_apply(u, skill):
			blocked[0] = true
			return XBinding.unused_result(u, skill, t)
		return _apply_core(u, skill, t))  # 谷雨 Game_Action.apply 包装：治疗来源、花期／终结生效（没生效整次不结算）、行动执行标记
	if not frame.is_empty():
		_stale_frames.erase(frame)
		states_before = frame.before
	if blocked[0]:
		_steal_seg = prev_steal
		_extra_hit = prev_extra
		_hit_direct = prev_hit
		XTianqiAbyssWeapons.direct_end(self, abyss_direct)
		return r  # 心钢拦下：里层的奈叶、心钢记账都不跑
	if not XTianqiLedger.is_recast(self):
		_after_eval_force(u, skill)  # YEP_SkillCore Game_Action.apply 末尾的 <After Eval>（六耳猕猴「模仿」856）
		XNanoha.applied(self, u, t, live, r)  # 奈叶 Game_Action.apply 包装（谷雨、屠苏、绑定在外层）：队友打中活着的敌人记目标
		XHeartsteel.after_apply(self, u, skill, t, hp_before, r)  # 心钢：命中按权重记本场层数（原版装在奈叶之后，包在奈叶外层）
		if not XTianqiAttackLine.is_tail(self):
			XZhenhuo.apply_end(self, u, skill, t, zhenhuo, r)  # 至尊宝真火印记 apply 包装后半：火伤打中带印记的目标，来源追加横扫千军 1090
	if t is XActor and t.rv_tp_refreshed:
		_mark_stale(t, states_before)
	XTianqiOrbSets.after_apply(self, u, skill, t, r)  # T764 R1（P3-2）：宝珠十套共鸣先于击杀类钩子结算（焚雷／影猎附伤计入 record_hp 且击杀可见，寒渊／雷鸣／曜岳／剑魄触发）
	XTianqiSuits.after_apply(self, u, skill, t, r)  # T778（2D 招牌套：幸运女神暴击闪避回能／蚩尤反伤／奥数波动回蓝与余波／冰冷减速与击杀／云压易伤／玄女驱散神赐）
	XTianqiQiyinEffects.after_apply(self, u, skill, t, r)  # 天启篇七印装备：疫、判决、落星、处决、击倒记录
	var shield_before := t.shield
	XTianqiAffixBattle.after_apply(self, u, skill, t, r)  # 天启篇词条：吸血、斩获、破绽、压制、回春
	XTianqiSkillPeak.overheal(self, u, skill, t, r, hp_before, shield_before)  # T884 盈护：排在回春之后，两样取高的上限
	XTianqiSuitFixed.after_apply(self, u, t, hp_before, r)  # T721：#24 饮魔击杀敌人恢复最大魔法 10%
	XTianqiElements.after_apply(self, u, skill, t, r, r.get("best_row", {}))  # 天启篇元素重做：免疫弹字、虚空吞没、弱点暴露
	if not XTianqiAttackLine.is_tail(self):  # T977：尾击不当一次命中，元素效果、弱者专属词条不记
		XTianqiElementEffects.note_hit(self, u, skill, t, r)  # 天启篇元素效果（T480）：段记录，只记账不掷
	XTianqiRelicFx.after_apply(self, u, t, r)  # T1022 赤染樱闪避回 TP
	XTianqiSkills.after_apply(self, u, skill, t, r)  # 天启篇技能重构：追加释放的目标、反弹（reflect）
	if not XTianqiAttackLine.is_tail(self):
		XTianqiWeakAffix.note_hit(self, u, skill, t, r)  # 天启篇弱者专属词条：主动根的直接有效命中
	XTianqiBreaker.after_apply(self, u, skill, t, r)  # T773 破印兵器：攒段、普攻回能
	XTianqiAbyssWeapons.after_apply(self, u, skill, t, r)  # T931 深渊新武器：按目标记段数和伤害
	XTianqiAbyssWeapons.direct_end(self, abyss_direct)
	var direct = _hit_direct
	_hit_direct = prev_hit
	XTianqiQiling.after_apply(self, u, skill, t, hp_before, r, direct)  # 法宝浸染器灵（T599）：命中、溢出、记账
	XTianqiRunewordSigs.after_apply(self, u, skill, t, r)  # T680（2M～2O 符文之语招牌命中／治疗／束缚／击倒／连携触发）
	XXmasMountBattle.push_gear_logs(self, XXmasGearBattle.after_apply(self, u, skill, t, r))  # T802 接 F 挂点 4：挂灯、之影、护手、漩涡（记录存到行动收尾出）
	XXmasMountBattle.after_apply(self, u, skill, t, r)  # T802 圣诞G：鹿角回击
	_steal_seg = prev_steal
	_extra_hit = prev_extra
	return r


func _apply_core(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
	# 异化恶愿 apply 包装（最外层，Adv:180）：第一次先付代价，付不起整次行动对谁都不生效
	if skill.get("_alienMode", "") == "wish" and not XAlienBattle.pay_wish(u, skill):
		return {"type": "hit", "user": u, "target": t, "skill": skill, "missed": false, "evaded": false, "critical": false,
			"hp": 0.0, "mp": 0.0, "tp": 0.0, "record_hp": 0.0, "added": [], "removed": [], "died": false, "popupQueue": []}
	# 异化饕餮吞噬 apply 包装（Adv:152，在 YEP 包装之外）：吞目标的登记增益状态或增益，结果清空只记成功
	if XAlienBattle.devour(u, skill, t) != null:
		return {"type": "hit", "user": u, "target": t, "skill": skill, "missed": false, "evaded": false, "critical": false,
			"hp": 0.0, "mp": 0.0, "tp": 0.0, "record_hp": 0.0, "added": [], "removed": [], "died": false, "popupQueue": []}
	# 异化百相切换仿形 apply 包装（Affixes:26）：换仿形，不走原 apply
	if XAlienBattle.apply_switch(self, u, skill):
		return {"type": "hit", "user": u, "target": t, "skill": skill, "missed": false, "evaded": false, "critical": false,
			"hp": 0.0, "mp": 0.0, "tp": 0.0, "record_hp": 0.0, "added": [], "removed": [], "died": false, "popupQueue": []}
	var black_flash = XBlackFlash.apply_begin(u, skill, t)  # 黑闪 Game_Action.apply 包装（在异化之内）：本次 apply 的命中帧
	var before = XZhenqi.pojia_actor
	var pojia_u = XTusu.outer_subject(u, skill)  # 真气 apply 包装装在屠苏外面：武装技能读持武者，不是换上来的屠苏（审查第 25 期 P3-2）
	XZhenqi.pojia_actor = pojia_u if (XTianqiBrandRealm.has_tianqi_daofa(pojia_u, "pojia", state) if XTianqi.active(state) else XZhenqi.has_daofa(pojia_u, "pojia")) else null
	var previous_resources := _action_resources
	_action_resources = _new_lifecycle_resources()
	if previous_resources != null:
		_action_resources.boss_output = previous_resources.boss_output
	var xiaoyao_light := XXiaoyao.is_light_fallback(self)
	if xiaoyao_light:
		_action_resources.light = true  # T766 A1：李逍遥退回逐段兜底期间免拍快照（仅西游档）
	_action_resources.boss_output.enter_action(u, t)
	_action_resources.labels = {u: "a"}
	if u != t:
		_action_resources.labels[t] = "b"
	_formula_outcome = {}
	# Game_Action.apply 的 YEP 包装：initiate（行动者）→ select（目标）→ 原 apply → deselect（目标）→ conclude（行动者）；
	# 未命中也四段齐全；导入平衡禁用的行动在更外层直接返回，不跑
	var blocked := XImportedBalance.blocks(u, skill)
	var ctx := _state_context(u, skill, t)
	var hot_before := t.hot_at_apply
	t.hot_at_apply = not t.effect_dirty  # O-288：apply 开始时 krz need_refresh 假
	XStateEffects.force_previous = null
	XStateEffects.force_depth = 0
	XAlienBattle.push_action(u, skill)  # 异化 apply 包装的行动帧（在 YEP 包装之外）：归墟拦截附加状态
	if not blocked:
		XStateEffects.run("initiate", u, ctx)
		XStateEffects.run("select", t, ctx)
	var user_was_alive := u.is_alive()
	var used := not blocked and (_lotus_all(skill) or (int(skill.get("scope", 0)) in [9, 10]) == t.is_dead())  # result.used（testApply：isForDeadFriend() === target.isDead()，复活类打活目标不算）
	var r := _apply(u, skill, t)
	XAlienBattle.after_apply(self, u, skill, t, r)  # 异化 apply 包装：灾疫附加腐蚀
	XAlienBattle.seal_last(self, u, skill, t, used and not r.missed and not r.evaded)  # 异化蚀术 apply 包装：命中后封印
	# BEC apply 包在 BSC 的 deselect 之内：目标、行动者的弹字在 deselect 之前就发了，复活块清结果也不影响这一击的数字
	var shown: Dictionary = _action_resources.result(t).duplicate(true)
	var started_before: int = _action_resources.started_popups.get(t, []).size()
	var user_shown: Array = XResourceContext.popup_queue(_action_resources.result(u)) if u != t else []
	if not blocked:
		XStateEffects.run("deselect", t, ctx)
		XStateEffects.run("conclude", u, ctx)
	t.hot_at_apply = hot_before
	r.died = bool(r.died) and t.is_dead()  # 自动复活（deselect）当场复活：这一击不算击杀
	if ctx.record.has("state_anims"):
		r.state_anims = r.get("state_anims", []) + ctx.record.state_anims  # 复活块的 startAnimation
	XAlienBattle.pop_action()
	var result := _action_resources.result(t)
	result.missed = r.missed
	result.evaded = r.evaded
	result.critical = r.critical
	r.result = result.duplicate(true)
	r.started_popups = _action_resources.started_popups.get(t, [])  # 行动中途 startDamagePopup 的弹字（死而复燃），先于本次结果
	shown.missed = r.missed
	shown.evaded = r.evaded
	shown.critical = r.critical
	r.started_split = started_before
	r.popupQueue = r.started_popups.slice(0, started_before) + XResourceContext.popup_queue(shown) + r.started_popups.slice(started_before)
	r.shown = {"hp": r.hp if ESTABLISH_TRUE_POPUP and r.has("extra") else shown.hpDamage, "mp": shown.mpDamage, "tp": shown.tpDamage}
	if u != t:
		# YEP invokeAction 收尾：目标弹字后 subject().startDamagePopup()（反弹、均衡扣自己的血）；被反弹打死时状态块调 performCollapse
		r.user_popups = user_shown
		r.user_died = user_was_alive and u.is_dead()
	r.effectJournal = [] if xiaoyao_light else _action_resources.journal.duplicate(true)
	r.formulaDiagnostic = _formula_outcome.get("diagnostic", "")
	r.hp = r.hp if ESTABLISH_TRUE_POPUP and r.has("extra") else result.hpDamage
	r.mp = result.mpDamage
	r.tp = result.tpDamage
	r.added = result.addedStates.duplicate()
	r.removed = result.removedStates.duplicate()
	_action_resources.publish()
	_action_resources.boss_output.leave_action()
	_action_resources = previous_resources
	XZhenqi.pojia_actor = before
	XMira.after_apply(u, skill, t, r)  # 米拉 Game_Action.apply 包装：记劫火累计
	XGojo.after_apply(self, u, skill, t, r)  # 天启篇五条悟进阶一：茈·收减速
	XTianqiReid.after_apply(u, skill, r)  # 天启篇轮回者·里德（T915）：饿鬼道记打出的伤害
	XTianqiFukong.after_apply(self, u, skill, t, r)  # 天启篇芙空（T647）：逆喷射突袭附加空间易伤
	XGojo.after_hit(self, t)  # 天启篇五条悟进阶三：自动反转
	XTianqiBrandRealm.after_hit(self)  # 天启篇逆命境底（T514 核 P1-1）：独立回复，不改写这一击的伤害结果和弹字
	XBlackFlash.apply_end(black_flash)
	return r


func _apply(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
	var r := {"type": "hit", "user": u, "target": t, "skill": skill, "missed": false, "evaded": false, "critical": false,
		"hp": 0.0, "mp": 0.0, "record_hp": 0.0, "added": [], "removed": [], "died": false}
	var dmg: Dictionary = skill.damage
	if XImportedBalance.blocks(u, skill):
		return r  # 导入角色平衡：Game_Action.apply 对禁用角色／号角直接返回
	if t.is_dead() and not int(skill.get("scope", 0)) in [9, 10] and not _lotus_all(skill):
		return r
	var physical := XDamage.is_physical(skill)
	var magical := XDamage.is_magical(skill)
	# 异化嫁祸 itemHit／itemEva／itemCri／makeDamageValue／executeDamage 包装：敌人的生命伤害改按保护者结算，效果仍给 t
	var dt: XBattler = XAlienBattle.damage_target(u, skill, t)
	var hit_rate := item_hit(u, skill, dt)
	var eva_rate := item_eva(u, skill, dt)
	if XTianqiRelicFx.dodges(self, u, skill, dt):  # T1022 飞雷印
		r.evaded = true
		return r
	if _float("hit") >= clampf(hit_rate, 0.0, 1.0):
		r.missed = true
		return r
	if _float("evade") < clampf(eva_rate, 0.0, 1.0):
		r.evaded = true
		return r
	var type := int(dmg.type)
	if type > 0:
		r.critical = _float("critical") < item_cri(u, skill, dt) or (XStateEffects.force_critical and not XTianqiBreaker.no_crit(self, u))  # T773 R1：钝锋连必爆也不暴； 必爆：forceCritical 照样抽随机数
		_action_resources.result(dt).critical = r.critical
		if r.critical and XStateEffects.FIX_SCISSORS_CRIT_1068 and u.is_state_affected(1068):
			XStateEffects.queue_force_quiet(u, 5576, (enemies if t is XEnemy else actors).find(t))  # 金剪追加：暴击时追加金蛟剪·断魂
		var previous_record := _damage_record
		_damage_record = r
		var value := _damage_value(XGuyu.owner(u), skill, dt, r.critical, true)  # 谷雨 makeDamageValue 包装：绽放按谷雨算（calcOwner）
		value = XZhenhuo.scale(u, skill, value)  # 至尊宝真火印记 makeDamageValue 包装（最外层）：追击 1090 ×(0.6＋1%×等级)
		value = XTianqiSkills.flat_final(skill, value)  # T549 R2 P2-6：天启篇固定伤害行（凌厉长鞭打队友 100 点真实伤害）不吃结算倍率
		if XBlackFlash.boosted(dt):
			r.critical = true  # 黑闪 modifyCritical：结果记为暴击
			_action_resources.result(dt).critical = true
		_damage_record = previous_record
		if XTianqiAttackLine.is_tail(self) and minf(absf(value), absf(float(r.get("settled", value)))) < 1.0:
			r.missed = true  # T977：尾击折后不足 1 点，当没有这一段（出手处把这条记录丢掉）
			r.critical = false
			r.tail_void = true
			return r
		if XStateEffects.FIX_MARK_5576 and int(skill.get("id", 0)) in [5576, 5577] and dt.is_state_affected(1067):
			value *= XStateEffects.MARK_FACTOR  # 戮仙印记：备注的公式写「放大 400%」，原版那段不生效
		r.state_value = value
		if value == 0.0:
			r.critical = false  # Game_Action.executeDamage：伤害值恰为 0 时暴击标记清掉（饿狼拳法基伤 0 实测，参照 raven_reflect_probe garouzero）
			_action_resources.result(dt).critical = false
		_action_resources.result(dt).success = true
		match type:
			1, 3, 5:
				var hp_pre_elem := dt.hp
				var race_mark := XRaceBattle.before_hp(self, u, skill, dt)
				r.hp = execute_hp_damage(u, dt, value, type == 5, skill)
				var flash := XBlackFlash.take_announced()  # 黑闪 announce：出手者头上弹字、日志一行（画面）
				if not flash.is_empty():
					r.custom_popups = flash
				XRaceBattle.after_hp(self, u, skill, dt, race_mark)
				r.hp_loss = maxf(0.0, hp_pre_elem - dt.hp)  # 天启篇元素效果（T480）段记录：这一段实际扣掉的生命（过护盾后、空蚀前）
				if dt != t:
					r.hit_target = dt  # 实际扣血对象（嫁祸转给保护者）
				XTianqiElements.apply_space_erosion(self, u, skill, dt, maxf(0.0, hp_pre_elem - dt.hp), r.get("best_row", {}), r)
				if dt != t:
					XAlienBattle.sync_relations(self)
				XNanoha.post_damage(self, u, dt, skill, value, r)  # YEP_SkillCore <Post-Damage Eval>（BSC Respond／Establish 之前）：奈叶大招按 _costmp 补段
			2, 4, 6:
				var mp_before := t.mp
				r.mp = execute_mp_damage(u, t, value, type == 6)
				XRaceBattle.after_mp(self, skill, t, mp_before)
		r.record_hp += floorf(maxf(0.0, float(r.hp)))
		if not XTianqiElements.immune_hit(self, u, skill, dt, r):
			_establish(u, t, r)  # 天启篇元素免疫（0%）跳过零伤害触发链：respond／establish 不跑
	for eff in ([] if XTianqiAttackLine.is_tail(self) else skill.get("effects", [])):  # T977：尾击不挂状态
		_effect(u, t, eff, r)
	XTianqiBuffType.cleanse(self, u, skill, t)  # T1029：启封按类型净化（<Remove BuffType>）
	if XTianqiAttackLine.pojia_hit(self, u, skill, t):  # T860：道法破甲，所有主动攻击招命中都能挂
		_effect(u, t, {"code": 21, "dataId": 0, "value1": 1.0, "value2": 0.0, "only": XTianqiAttackLine.POJIA_STATE}, r)
	_otb_target_shift(skill, t)
	_user_tp_gain(u, skill)
	XXuanBattle.user_effect(self, u, skill, t)  # 璇 applyItemUserEffect 包装（原效果之后）：回光净化、璃壁、棱光减益
	XTusu.user_effect(self, u, skill, t)  # 屠苏 applyItemUserEffect 包装（原效果之后）：护阵、挫势
	if t.hp <= 0.0 and t.is_dead():
		_die(t)
		r.died = true
	return r


## dsPassiveSkill 被动缓存的 PushState／RecPushState／PushsubState，由 installDamageElementRuntime 在结算时按 makeDamageValue 的正负挂：
## 正 → pushStates 给目标、pushSelfStates 给自己；负 → recPushStates 给目标（新源 v0.62.02 起只给友方）；只认角色行动者，异化虚空的攻击伤害除外；
## 每条按概率掷（Math.random()*100 < p），目标已有就不挂。由 XDamage.finish 在 Confirm／固定减伤之后、React 之前调（参照 pushstate order.1580）。
var _push_sign := 0.0
## O-134（审查 17 P2）：归墟（异化 void）的攻击类伤害（类型 1／2／5／6）不挂 PushState／PushsubState。原版 installDamageElementRuntime
## 本意如此，但排除写成 CodexAlienation.isAttackDamage(this)，_after 回调是直调的、严格模式下 this 为 undefined，恒为假，排除从没生效
## （正式引擎实测照挂，参照 pushstate void.*）。true 照本意排除；false 恢复原版照挂。
static var VOID_PUSH_EXCLUDE := true

func _push_states(u: XBattler, skill: Dictionary, t: XBattler, sign: float, hit_row := {}) -> void:
	_push_sign = sign
	# 反射回行动者自己时目标就是行动者，照样挂给自己（参照 pushstate invoke.reflect）；反击由反击者结算（invoke.counter）
	var void_attack := XAlienBattle.has(u, "void") and XAlienBattle.attack_damage(skill)
	if not (u is XActor) or sign == 0.0 or (void_attack and VOID_PUSH_EXCLUDE) or XTianqiAttackLine.is_tail(self):
		return
	if sign > 0.0 and t is XEnemy:
		XTianqiOldSkills.zhang_hit(self, u)  # T1025：张三丰「陆地神仙」数队友造成伤害的次数
	if void_attack:
		XAlienBattle.push_action(u, {})  # 原版照挂时归墟的 addState 包装也不拦（参照 void.1580.apply）：垫一层不是攻击的行动帧
	_push_rows(u, t, sign, skill, hit_row)
	if void_attack:
		XAlienBattle.pop_action()


## 已带着的状态不重挂（dsPassiveSkill 第 2048 行）。所以 <State Can Added Floor>、<Max State Floor: 0> 的隐月 1323～1327、2521 原版也叠不上层（CP_StateFloor 的层数只在
## addState 里涨，已带着的状态 isStateAddable 为假；实测恒 1 层）；说明「可无限叠加」与原版代码不符。
## O-178（rules10，Kyo 11-04「说明与代码不符一律按说明走」）：XBattler.FLOOR_YINYUE 开时，隐月已带着就再叠一层（不限层，每层同单层效果）；关回原版。
func _push_rows(u: XBattler, t: XBattler, sign: float, skill := {}, hit_row := {}) -> void:
	var cache: Dictionary = u.passive_cache()
	# 新源 v0.62.02：负值（治疗）时 recPushStates 只给行动者的友方（target.isActor()===subject.isActor()）；打到吸收属性回血的敌人不挂，也不掷
	var rows: Array = cache.get("pushStates", []) if sign > 0.0 else (cache.get("recPushStates", []) if (t is XActor) == (u is XActor) else [])
	if XTianqiWeakB2A.is_arc(skill):
		rows = []  # 天启篇弱者专属词条 娜莎「连环电」（T882）：传出去的电不再判附加状态
	for row in rows:
		var push_roll := _float("push_state") * 100.0
		if sign > 0.0 and XTianqiCombat.foe_debuff(self, u, t):  # 启封（T1020 返修 1）：装备、被动的「命中时挂」和技能同一条判定（抗性、免疫、幸运、该系通过率）
			if XTianqiCombat.foe_lands(self, u, t, int(row.stateId), float(row.probability) / 100.0, skill, hit_row, push_roll / 100.0):
				_push_row_state(t, int(row.stateId))
		elif push_roll < float(row.probability):
			if sign > 0.0 and float(row.probability) < 100.0:  # 启封（T891）：写明几率的该系状态看目标该系抗性，技能、装备一样；掷中了才算，不挪随机
				var through := XTianqiElementEffects.old_state_through(self, u, t, skill, int(row.stateId), hit_row)
				if through < 1.0 and push_roll >= float(row.probability) * through:
					continue
			_push_row_state(t, int(row.stateId))
	if sign > 0.0:
		for row in cache.get("pushSelfStates", []):
			if XTianqiWeakStock.mutes(int(row.stateId)):
				continue  # 天启篇弱者专属词条 町甄（T855）：放出存着的雪豹时不再获得「雾蕴杀意」
			if _float("push_self_state") * 100.0 < float(row.probability):
				_push_row_state(u, int(row.stateId))


func _push_row_state(b: XBattler, id: int) -> void:
	if not b.is_state_affected(id):
		_state_add(b, id)
	elif XBattler.floor_stackable(id):
		b.add_state_floor(id)


## Game_Action.applyItemUserEffect：行动者得 floor(tpGain × tcr)（gainSilentTp）
func _user_tp_gain(u: XBattler, skill: Dictionary) -> void:
	var resources := _operation_resources(u)  # 防御支不经 _apply，没有本次行动的资源上下文
	var gain := 0.0 if _gear_seg_user != null and is_same(u, _gear_seg_user) else floorf(float(skill.get("tpGain", 0)) * u.tcr)  # T928：装备追加的段数不额外回 TP
	if not _extra_hit.is_empty() and is_same(u, _extra_hit.u):
		gain = XTianqiAttackLine.outer_gain(float(_extra_hit.rate), gain)  # D567：外源多打的整套回一半，尾击不回
	if gain > 0.0 and bool(skill.get("tpOnce", false)):  # T1021：连击、追加、再放都算同一次出手
		if _tp_once.has(u):
			gain = 0.0
		_tp_once[u] = true
	resources.silent_gain(u, "tp", XTianqiFamineAlien.tp_gain(self, u, gain))  # 天启篇饥荒线：熬夜者
	_finish_lifecycle_operation(resources, u)


## installBossDifficultyRuntime的最外层普通伤害包装。倍率为1时也floor，非正值及自身代价原样传入。
static func _boss_output_value(u: XBattler, t: XBattler, value: float) -> float:
	if value > 0.0 and t != u:
		return floorf(value * (u.boss_output_rate() if u is XEnemy else 1.0))
	return value


## Game_Action.executeHpDamage（类型 1／3／5），外层到内层：Boss输出→导入平衡→真气（护法减伤、元婴护体，只在战斗中）→ ShieldSystem 护盾吸收、
## 击穿后减半 → 吸取取 min(目标 HP) → 扣血；正伤害 onDamage 按扣量充 TP；吸取再给行动者回血。返回实际扣量。
func execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool, item := {}) -> float:
	var folded := _folded_damage
	_folded_damage = false
	var ql := XTianqiQiling.striking  # 法宝浸染器灵（T599）：器灵这一下跳过只跟出手者有关的几层（专属模块记账、无视护盾、吸血），目标侧、场地规则照过
	var abyss_seg := XTianqiAbyssWeapons.seg_begin(self, item)  # T931：是不是主段自己那一下（引出的附伤不带招）
	value = XTusu.book_heal(value)  # 止戈环 executeHpDamage 包装（最外层）：开刃·书的护持治疗 ×hemingRate
	if not folded:
		value = XTianqiXinmoTraits.hp_damage(self, u, t, value, item)  # 天启篇心魔特点（T318）：心魔打我方的整数倍率（在下面各保命之前）
	value = XTianqiBrandRealm.big_hit(self, t, value)  # 天启篇迎劫境底（T514）：一下超过最大生命一半的部分少受三成（削减在保命之前）
	value = XTianqiRunewordSigs.hp_damage(self, u, t, value, item)  # T680（2L 铜墙铁壁首次减半／2M 天使庇护下次 -30%，在保命之前）
	value = XTianqiAbyssWeapons.hp_value(self, u, t, value)  # T932 蝎螯、戾波、默风、拔枪过热（在各保命之前）
	value = XTianqiQiyinEffects.guard_share(self, t, value)  # 天启篇七印装备：殉印 3 件替挡一半
	value = XTianqiQiling.incoming(self, u, t, value)  # 法宝浸染器灵（T599）：殉印替伤 → 挡灾 → 护盾、免死
	value = XTianqiRelicFx.share(self, u, t, value, _horseman_skill if item.is_empty() and _horseman_direct else item, not ql)  # T1022 贯虹之槊：挡灾之后按余伤转给钟离的盾
	if value > 0.0 and XTianqiRelicFx.immune(self, t):
		value = 0.0  # T1022 红色围巾：这次攻击已经免死过
	var before_saves := value
	value = XTianqiQiyinEffects.cheat_death(self, t, value)  # 天启篇七印装备：灰印 5 件免死
	value = XTianqiAlienAffix.hp_damage(self, u, t, value)  # 天启篇新异化词条「临终」：致命一击留一口气
	value = XTianqiTrumpet.hp_damage(self, u, t, value)  # 天启篇号卷四号：每场一次致命伤留 1 点
	value = XTianqiFukong.hp_damage(self, u, t, value)  # 天启篇芙空（T647）：赫耀之翼有龙气受致命伤留 1 点并预约反击
	if value < before_saves:
		XTianqiRelicFx.saved(self, t)  # T1022 红色围巾：一次攻击只用一条免死，她自己那条在 _execute_hp_damage 里排最后
	var tusu_cuoshi := XTusu.hp_before(u, t, value, item)  # 止戈环 60 级 executeHpDamage 包装（护盾账本之外）：护阵首伤护盾、打前有没有挫势
	var hubris_before := t.hp
	var relic_shield := t.shield  # T1022 震岳擂魂：打之前的护盾
	var fk_shield = null if ql else XTianqiFukong.strip_shield(u, t, item)  # T648（5.3 挂点 5）：红光路龙闪无视护盾，原生护盾与账本护盾都摘下、结算完放回
	var prev_aizen_direct := _aizen_direct
	_aizen_direct = not ql and (not item.is_empty() or _horseman_direct)
	var out := _execute_hp_damage_ledger(u, t, value, drain, item, folded)
	_aizen_direct = prev_aizen_direct
	XTianqiMaSpar.hit(u, t, out)  # T880 切磋：按打出的数记、马上回满（挂在后续各挂钩之前，斩杀、首领分段看到的是满血）
	if not ql:
		XTianqiFukong.restore_shield(t, fk_shield)
	XHubris.after_hp(self, u, t, value, hubris_before)  # 狂妄 executeHpDamage 包装：贡献、本方击杀、首领分段
	if not ql:
		XTusu.hp_after(u, t, value, item, tusu_cuoshi)  # 锻痕、挫势减伤标记的消费与新挂
	if not ql:
		XXuanBattle.hp_after(u, t, value, item)  # 璇 60 级列星：归宿、星幕的消费
	XTianqiBrand.sear_hit(self, u, t, hubris_before)  # 天启篇烙印灼痕：敌人打中我方、生命确实掉了才涨（开关关着不取数）
	XTianqiAbyssWeapons.hurt(self, u, t, hubris_before)  # T931 潜猎：本回合被敌人打掉过血
	XTianqiAbyssWeapons.aegis_heal(self, t)  # T932 护佑：挡下后回血
	XTianqiXinmoTraits.after_hp(self, u, t, value, hubris_before, item)  # 天启篇心魔特点（T318）：沾尘挂弱化、透骨叠／消骨裂
	XTianqiBrandRealm.note_hit(self, t, value, hubris_before)  # 天启篇逆命境底（T514）：只记「真掉了血」，回复等这一击结算完（apply／horseman_strike 末尾）
	XTianqiAbyssWeapons.seg_end(self, abyss_seg)
	XTianqiRelicFx.after_hp(self, u, t, value, relic_shield, not ql and (not item.is_empty() or _horseman_direct))  # T1022 专属法宝特效：破盾、挨打
	return out


func _execute_hp_damage_ledger(u: XBattler, t: XBattler, value: float, drain: bool, item := {}, folded := false) -> float:
	value = XTianqiHorsemen.hp_damage(self, u, t, value)  # 天启四骑士：混子之盾累计、打混子记不服；疫病治疗 −50%
	value = XTianqiWarAlien.hp_damage(self, u, t, value, folded)  # 天启篇战争线异化：交锋加伤（折算伤跳过倍率）、战意记被打、战狂化形加攻
	value = XTianqiFamineAlien.hp_damage(self, u, t, value)  # 天启篇饥荒线异化：掠夺者命中夺 MP、TP
	value = XTianqiPlagueAlien.hp_damage(self, u, t, value, item)  # 天启篇瘟疫线异化：毒腺中毒、混乱者混乱、挑衅者不服与化形群攻减半
	value = XTianqiDeathAlien.hp_damage(self, u, t, value)  # 天启篇死亡线异化：替身被打倒时换一名我方代它倒下
	value = XRiftAlien.hp_damage(self, u, t, value)  # 漩涡阶段异化：化形战狂受伤叠攻、毒腺命中附加中毒
	if not folded:
		value = XTianqiRewards.hp_damage(self, u, t, value, item)  # 天启篇奖励：遗物的受伤、出伤、回复与资历
		value = XTianqiQiyinRule.hp_damage(self, u, t, value)  # 七印祭坛：杀声、献祭、魔塔宝石
	value = XTianqiQiling.cap(t, value)  # 法宝浸染器灵（T599 R1）：单下上限在场地放大之后、段底锁和护盾之前
	value = XTianqiQiyinDragonRun.hp_damage(self, t, value)  # 七首之龙：一次行动最多打到本段底
	value = XGuyu.hp_damage(t, value)  # 护盾账本 executeHpDamage 包装（最外层）：账本先吸收；谷雨记本回合我方受伤（受伤压力）
	# 异化蚀术 executeHpDamage 包装（Adv:124，最外层）：选定技能及其行动根里的正伤害只扣护盾，生命不变
	var ql := XTianqiQiling.striking
	if not ql and XAlienBattle.erosion_shield(self, u, t, value, item):
		var er := _action_resources.result(t)
		er.hpDamage = 0.0
		er.hpAffected = true
		return 0.0
	# 后安装的异化包装在 Boss 输出外层；settled 栈仍只对内层资源结算生效。
	if value > 0.0 and XAlienBattle.blocks_damage(u, t):
		value = 0.0  # 异化逆祷 A.blocksDamage：对敌人的生命伤害全阻断
	value = XAlienBattle.outgoing(self, u, item, value)
	var alien_before := t.hp
	if not _action_resources.boss_output.is_settled(t, "hp"):
		value = _boss_output_value(u, t, value)
	_action_resources.boss_output.enter_settled(t, "hp")
	if not ql:
		value = XYunshang.hp_damage(self, u, t, value)  # 云裳 executeHpDamage 包装：山河作骨分担、赊月偿星记债
	var sukuna_shield := -1.0 if ql else XSukuna.strip_shield(u, t, item)  # 宿傩 executeHpDamage 包装：真伤免护盾
	var sukuna_hp := t.hp
	if drain and XTianqiEnemyLine.applied(u):
		u.foe_line.drain = item  # T993：吸取回血也按这一招的上限封顶
	var out := _execute_hp_damage(u, t, value, drain)
	if not ql:
		_life_steal(u, out, item, t)  # YEP_LifeSteal executeHpDamage 包装（最内层之一：在护盾账本、各 codex 包装之内）：按实际扣量吸血
	if not ql:
		XBlackFlash.after_hp(u, t, sukuna_hp - t.hp, item)  # 黑闪 executeHpDamage 包装（宿傩之内）：记伤害、黑闪成功
	if not ql:
		XSukuna.restore_shield(u, t, sukuna_shield, sukuna_hp)
		XYunshang.after_hp(self, u, t, value, item, sukuna_hp)  # 云裳 executeHpDamage 包装：记每段命中与 _yunTotal、山河作骨守势反击
	_action_resources.boss_output.leave_settled()
	if not ql:
		XAlienBattle.record(self, u, t, maxf(0.0, alien_before - t.hp))
	return out


## YEP_LifeSteal：技能 <HP Life Steal: N%>，见 XLifeSteal。吸血量 ≤0 不掷 RecPushState 也不回血（原版 return）；
## RecPushState 掷骰与挂状态在回血之前，已有的状态也再挂一次（原版直接 addState，参照 life_steal 的 rec.already）。
func _life_steal(u: XBattler, damage: float, item: Dictionary, t: XBattler = null) -> void:
	# 天启篇去全队 ×6（O-470）：先还原成原来的伤害（÷dealt_scale），吸血量再按攻击方自己的血量缩（heal_scale）；西游档两个都是 1
	var steal := XLifeSteal.amount(u, item, damage / XTianqiNoX6.dealt_scale(u, t)) * XTianqiNoX6.heal_scale(u)
	if XGuardianRework.LIFESTEAL_CAP and XTianqi.active(XState.current): steal = XGuardianRework.steal_cap(u, item, damage, steal)  # T392 守层者高倍吸血按天启篇难度封顶
	steal = XTianqiEnemyLine.steal_limit(u, item, turn, steal)  # T993
	steal = XTianqiAffixBattle.weapon_steal(self, u, item, steal, t)  # 名刀饮血：和词条吸血同一套效率，合占一份单段上限
	if steal <= 0.0:
		return
	for row in ([] if XTianqiAttackLine.is_tail(self) else XLifeSteal.push_rows(u)):
		if _float("life_steal_push") * 100.0 < float(row.probability):
			_state_add(u, int(row.stateId))
	_action_resources.gain(u, "hp", XTianqiCombat.heal_amount(u, floorf(steal), "drain", state))


func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
	# Boss输出后按行动者的导入倍率缩放正伤害，之后走真气减伤与护盾
	if value > 0.0 and XImportedBalance.scales(u, t, _reflecting):
		value = XImportedBalance.reduced(value, u)
	if troop_id > 0:
		value = XZhenqi.hp_damage(t, value)
	value = XTianqiQiling.cap(t, value)  # 法宝浸染器灵（T599 R1）：扣血前再夹一次（护盾账本之后还有出手者倍率）
	value = XTianqiAbyssWeapons.absorb_shield(self, u, t, value)  # T931 裂垒：对护盾伤害 +50%；其余照 t.absorb_shield
	value = XTianqiSuits.aizen_mp_absorb(self, u, t, value, _aizen_direct)  # T778 R1（#200 蓝染 3 件）：仅敌人直接伤害，在护盾／阻伤之后、真正落到 HP 扣除前结算 25% MP 代伤
	if drain and not t.spar_dummy:  # T880 切磋：吸取招超过总生命也按打出的数记
		value = minf(value, t.hp)
	# 种族蛮骨（YEP setHp 里的 CodexRaces.limitHp）只限扣血量；受伤充 TP 仍按原值（onDamage(value)）
	var hp_was: float = t.hp
	var loss := XRaceBattle.limit_loss(self, t, value)
	var kept := XTianqiAbyssWeapons.aegis_guard(self, u, t, loss)  # T932 护佑：到这里才是真要掉的血；别的免死都在前面用过了
	if kept != loss:
		loss = kept
		value = kept  # 没打出来的部分不算进扣量、吸血
		XTianqiRelicFx.saved(self, t)
	kept = XXmasStockingBattle.lethal_guard(self, t, loss)  # T802 圣诞G 平安夜：护盾、真气、蛮骨之后真要打到 0 才挡（留 1 点）
	if kept != loss:
		loss = kept
		XTianqiRelicFx.saved(self, t)
	kept = XTianqiRelicFx.scarf(self, t, loss)  # T1022 红色围巾：免死里排最后
	if kept != loss:
		loss = kept
		value = kept
	_action_resources.gain(t, "hp", -loss)
	XXmasStockingBattle.after_guard(self)  # T802：挡下后全队回 50%、99 级记下回合先手
	if (value != 0.0) if STALE_REFRESH_POINTS else (t.hp != hp_was):
		stale_refreshed(t)  # setHp 请求值与当前不同就 refresh（蛮骨限额在比较之后）：之前陈旧的状态从这一击之后生效（本击伤害已算完）
	if value > 0.0:
		_remove_states_by_damage(t)  # Game_Battler.onDamage：先受伤解除，再充 TP
		var tp_before: float = t.tp
		_action_resources.silent_gain(t, "tp", XTianqiFamineAlien.tp_gain(self, t, floorf(50.0 * value / maxf(t.mhp, 1.0) * t.tcr)))  # 天启篇饥荒线：熬夜者
		if t.tp != tp_before:
			XRaven.on_tp_refresh(t)  # setTp 的 refresh：消耗待刷新标记，并让前一击留下的黑暗侵蚀特性缓存生效
	if drain:
		var drained := XTianqiNoX6.drain_gain(u, t, value)
		if XTianqiEnemyLine.applied(u):
			drained = XTianqiEnemyLine.steal_limit(u, u.foe_line.get("drain", {}), turn, drained)  # T993
		_action_resources.gain(u, "hp", XTianqiCombat.heal_amount(u, drained, "drain", state))  # 天启篇去全队 ×6（O-470）：吸取回血我方按 ×6 前算、敌人跟血量同缩
	return value


## Game_Battler.removeStatesByDamage（StateChangeIfRemove「受伤解除」包装）：按 states() 顺序，带 removeByDamage 的状态
## 各掷一次 randomInt(100) < chanceByDamage 就解除（睡眠、眩晕、愤怒等 15 个）；解除后按备注 <SC受伤解除:N> 换状态。
## 审查报告第 8 项：之前漏了，挨打不醒（参照 state_remove_probe）。
func _remove_states_by_damage(t: XBattler) -> void:
	var prev := t.state_ids.duplicate()
	for id in prev:
		var st := XDB.rec("States", id)
		if not bool(st.get("removeByDamage", false)):
			continue
		if floori(_float("remove_by_damage") * 100.0) < int(st.get("chanceByDamage", 100)):
			_state_remove(t, id)
	# checkToRemoveStates：处理完再对之前身上的每个状态 changeState（还在的跳过）
	var resources := _operation_resources(t)
	var previous := t.lifecycle_context
	t.lifecycle_context = resources.state_context(t)
	for id in prev:
		t.change_state_if_removed(id, "受伤解除")
	t.lifecycle_context = previous
	_finish_lifecycle_operation(resources, t)


## Game_Action.executeMpDamage（类型 2／4／6）：Boss输出→导入角色平衡缩放正伤害；MP 伤害（非回复）以目标现有 MP 为上限；
## 吸取再给行动者回 MP。返回结果槽的 MP 伤害。
func execute_mp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
	if not _action_resources.boss_output.is_settled(t, "mp"):
		value = _boss_output_value(u, t, value)
	_action_resources.boss_output.enter_settled(t, "mp")
	var out := _execute_mp_damage(u, t, value, drain)
	_action_resources.boss_output.leave_settled()
	return out


func _execute_mp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
	if value > 0.0 and XImportedBalance.scales(u, t, _reflecting):
		value = XImportedBalance.reduced(value, u)
	if value >= 0.0:
		value = minf(t.mp, value)
	var mp_was: float = t.mp
	_action_resources.gain(t, "mp", -value)
	if t.mp != mp_was:
		stale_refreshed(t)  # setMp 同 setHp
	if drain:
		_action_resources.gain(u, "mp", value)
	return value


## YEP_BuffsStatesCore onPostDamageStateEffects 的 Establish（行动者的状态）：executeDamage 之后、使用效果之前。
## user_param_damage（轮回困难 1460/1461）：行动者每个为正的能力值各一次 target.gainHp(-值)（不经伤害计算，可致死）并弹字。
## 记录 r.extra（附加值列表）；原版普通伤害弹字被改写为最后一次附加值（r.popup_hp，见 ESTABLISH_TRUE_POPUP）。
func _establish(u: XBattler, t: XBattler, r: Dictionary) -> void:
	var ctx := _state_context(u, r.skill, t, r)
	ctx.value = XStateEffects.run("respond", t, ctx)
	if not XTianqiAttackLine.is_tail(self):  # T977：尾击不跑出手者「每次命中后」的状态
		XStateEffects.run("establish", u, ctx)
	if r.has("extra") and not ESTABLISH_TRUE_POPUP:
		r.popup_hp = r.extra[-1]


func _effect(u: XBattler, t: XBattler, eff: Dictionary, r: Dictionary) -> void:
	if XAlienBattle.skips_effect(u, r.get("skill", {}), eff):
		return  # 异化归墟 applyItemEffect 包装：攻击类伤害不附加状态与增减益
	# Menu effects reuse a nested host domain, or own and publish one operation.
	var previous := _action_resources
	var inherited: XResourceContext = t.lifecycle_context.get("resources")
	if bool(t.lifecycle_context.get("preview", false)) or (inherited != null and inherited.preview):
		return
	var owns_context := previous == null and inherited == null
	if previous == null:
		_action_resources = inherited if inherited != null else _new_lifecycle_resources()
		if owns_context:
			for b in [u, t]:
				_action_resources.seed_result(b, b.runtime_result)
	var resources := _action_resources
	var previous_in_battle := resources.in_battle
	resources.in_battle = random != null
	var prev_hand = XTianqiElements.hold(u)  # T943
	_apply_effect(u, t, eff, r)
	XTianqiElements.hold(prev_hand)
	resources.in_battle = previous_in_battle
	_action_resources = previous
	if owns_context:
		_finish_lifecycle_operation(resources, t)


func _apply_effect(u: XBattler, t: XBattler, eff: Dictionary, r: Dictionary) -> void:
	# Learn-skill payloads can omit value1/value2 (native item1998 does).
	# Native effect43 only reads dataId; don't read unrelated numeric fields.
	if int(eff.code) == 43:
		if t is XActor:
			if XPowerBooks.is_power(int(eff.dataId)) and not XPowerBooks.can_learn(t,int(eff.dataId)):
				return
			if XPassiveBooks.refund_if_full(state,int(eff.dataId),r.get("skill",{})):
				return
			t.learn_skill(int(eff.dataId))
			t.refresh_passive()
		return
	var v1 := float(eff.value1)
	var v2 := float(eff.value2)
	if int(eff.code) in [11, 12] and v2 != 0.0 and is_item(r.skill):  # 天启篇期四（总开关关着原样）：药品固定回复换成上限的百分比（abs_rescale.json）
		v2 = XTianqiBase.abs_value("item_fixed_heal", int(r.skill.get("id", 0)), v2, t, "mhp" if int(eff.code) == 11 else "mmp")  # 11 回生命、12 回魔法，各认表里自己那一行
	match int(eff.code):
		11:
			if v1 > 0.0:
				v1 += XTianqiSkillPeak.revive_add(u, r.skill)  # T884：复活招 11～13 级
			var base := t.mhp * v1 + v2
			var v := base * t.rec * (u.pha if is_item(r.skill) else 1.0) * XTianqiSkillPeak.heal_mult(u, r.skill)
			if base > 0.0 and float(r.get("hp", 0.0)) >= 0.0:  # T1034：装备「每次主动治疗 +N」，这一下公式或前一个效果已经回过血就不再加
				v += XTianqiCombat.flat_heal(r.skill, u, state) * t.rec
			# 效果 22 先去阵亡时，目标已经算活着。用本次命中实际移除的状态区分固定复活与治疗。
			if v > 0.0 and t.is_alive() and not _action_resources.result(t).removedStates.has(DEATH_STATE):
				v *= XTianqiHorsemen.heal_mult(self, t)
			var rounded := XTianqiAbyssWeapons.heal_value(self, u, floorf(v))  # T932 默风再动那次治疗减半
			if v > 0.0 and XTianqiCombat.HEAL_REC_UNIFY and XTianqiCombat.on(state):
				rounded = maxf(1.0, rounded)
			if base > 0.0 and rounded == 0.0 and XTianqiCombat.HEAL_REC_UNIFY and XTianqiCombat.on(state):
				return
			v = XTianqiRelicFx.bleed(u, t, r.skill, rounded)  # T1022 豹鸣：扣血最低留 1 点
			var hp_was := t.hp
			_action_resources.gain(t, "hp", v)
			XTianqiRelicFx.bled(u, t, r.skill, hp_was - t.hp)
			r.hp = -v
			r.record_hp = float(r.get("record_hp", 0.0)) + floorf(maxf(0.0, -v))
		12:
			var v := (t.mmp * v1 + v2) * t.rec * (u.pha if is_item(r.skill) else 1.0)
			v = floorf(v)
			_action_resources.gain(t, "mp", v)
			r.mp = -v
		13:
			_action_resources.gain(t, "tp", floorf(v1))
		21:
			var sid := int(eff.dataId)
			var by: XBattler = XZhenqi.pojia_actor if eff.has("only") else u  # 破甲读持武者（屠苏武装招换上来的出手者不带这条道法）
			var ids := by.attack_states() if sid == 0 else [sid]
			if eff.has("only"):
				ids = ids.filter(func(x): return int(x) == int(eff.only))
			elif sid == 0 and XTianqiAttackLine.pojia_rule(self):
				ids = ids.filter(func(x): return int(x) != XTianqiAttackLine.POJIA_STATE)  # T860：破甲在效果循环后面统一挂一次
			for id in ids:
				if XTianqiWeakB2.settle(self, u, t, id, r):  # 天启篇弱者专属词条批 2 露茜「催花」：旧持续回复一次结清，这一次不拿新的（照常掷一次，不挪随机）
					_float("add_state")
					continue
				# 普攻附加状态（itemEffectAddAttackState）另乘行动者的 attackStatesRate（特性 32 的值＋passiveATKST）；
				# 指定状态（YEP_BattleEngineCore itemEffectAddNormalState）对必中（hitType 0）的技能／物品不乘状态有效度与幸运差
				var chance := v1
				if sid == 0:
					var atk_rate := by.attack_states_rate(id)
					chance *= state_rate(t, id) * atk_rate * _luk_rate(u, t, v1 * atk_rate >= 1.0)
				elif int(r.skill.get("hitType", 0)) != 0 or XTianqiCombat.foe_debuff(self, u, t):  # 启封（T1020）：对面挂的状态，必中的招也看目标抗性
					chance *= state_rate(t, id) * _luk_rate(u, t, v1 >= 1.0)
				if sid != 0 and v1 < 1.0 and chance > 0.0 and not is_item(r.skill):
					chance *= XTianqiElementEffects.old_state_through(self, u, t, r.skill, id, r.get("best_row", {}))  # 启封（T891）：写明几率的旧状态看该系抗性；写必定的不动
				var base_chance := chance
				var rw_debuff_add := 0.0
				if u is XActor and t is XEnemy and id != DEATH_STATE and chance > 0.0:
					var rw_cand := XTianqiRunewords.battle_debuff_rate_add(u, r.get("skill", {}))  # T720：2K 减益命中实战接线（防即死／0 有效度，不穿状态免疫；西游档恒 0）
					if rw_cand > 0.0 and XTianqiRunewords.is_debuff_state(id):  # T720 R1（P2-1）：含受治疗减益（坏死等）、元素易伤、封印等全减益状态
						rw_debuff_add = rw_cand
						chance += rw_debuff_add
				var resisted_chance := -1.0
				if (t.traits_set(XBattler.TRAIT_STATE_RESIST).has(id) or XTianqiRunewordSigs.blocks_state(t, id) or XTianqiSuits.blocks_state(t, id)) and not XAlienBattle.forced_state(t, id) and not XTianqiPlagueAlien.forced_state(t, id):  # T680（2N 镇定）／T778（#181 九天玄女免诅咒）；天启篇终焉疫源
					resisted_chance = chance
					chance = 0.0
				# MV addState → isStateAddable 要求活着：本次伤害已致死时照常掷随机数，但不再附加（不进 r.added）
				var roll := _float("add_state")
				if roll < resisted_chance:
					XXuanBattle.blocks_state(t, id)  # 原版照样 addState，抗性在最里层：璇定星在最外层先消耗（审查 33 P3-3，参照 dingxing.resist_effect）
				var rw_applied := false
				if roll < chance and t.is_alive():
					if id == DEATH_STATE:
						t.immortal = false  # itemEffectAddNormalState：附加阵亡前先解除 IMMORTAL
						_state_add(t, DEATH_STATE)
					else:
						if rw_debuff_add > 0.0:
							XTianqiRunewords.arm_wire_land(t)
						XTianqiQiling.source = u  # 法宝浸染器灵（T601）：技能效果挂的
						_state_add(t, id)
						XTianqiQiling.source = null
						if rw_debuff_add > 0.0:
							rw_applied = XTianqiRunewords.take_wire_land()
						r.added.append(id)
						XTianqiSkillPeak.extend_state(self, u, t, id, r.skill)  # T884 绵长；几级挂的在 XBattler._add_state 记
						XTianqiWeakAffix.note_state_added(self, t, id)
						XTianqiWeakB2.note_state(self, u, t, id)  # 天启篇弱者专属词条批 2 露茜：记下持续回复是谁上的
						XTianqiPlagueAlien.on_state_added(self, u, t, id)  # 天启篇瘟疫线异化：疫源让我方减益多几回合
				if rw_debuff_add > 0.0:
					# T720 R1（P2-2）：命中计数放在 _state_add 之后，状态真正通过霸体首领／四骑士／圣护盾等硬拦截上身才记命中
					var rw_resisted := resisted_chance >= 0.0 or (roll < chance and t.is_alive() and not rw_applied)
					XTianqiRunewords.record_debuff_wire("state", base_chance, chance, roll, rw_applied, rw_resisted)
		22:
			if _float("remove_state") < v1 and not XTianqiPlagueAlien.purge_blocked(self, u, t, int(eff.dataId)):  # 天启篇瘟疫线异化：疫源让净化可能失败
				_state_remove(t, int(eff.dataId))
				r.removed.append(int(eff.dataId))
		31:
			sequence_buff(t, int(eff.dataId), true, true, int(v1))
		32:
			XTianqiQiling.source = u  # 法宝浸染器灵（T601）：技能效果挂的。设在这里不设在函数里：心魔特点等机制也调那个函数，不该被吞
			add_debuff_effect(u, t, int(eff.dataId), int(v1), r.get("skill", {}))
			XTianqiQiling.source = null
		42:
			# itemEffectGrow：addParam(dataId, floor(value1))（丹药加最大生命等；敌人没有永久加成账本，不做）
			if t is XActor:
				(t as XActor).add_param(int(eff.dataId), floorf(v1))
		33, 34:
			var id := int(eff.dataId)
			if XAlienBattle.blocks_buff_removal(t, id):
				return  # 异化 removeBuff 包装：疫囊、囚厄的减益不可驱散，绝缘拒绝外来驱散
			if (int(eff.code) == 33 and t.buffs[id] > 0) or (int(eff.code) == 34 and t.buffs[id] < 0):
				t.buffs[id] = 0
				t.buff_turns[id] = 0
				_refresh_battler(t)
				t.param_mark_dirty()  # krz removeBuff


## 行动序列 ADD STATE（Game_Battler.addState → isStateAddable：活着、未抵抗（IMMORTAL 期间阵亡视为抵抗）；阵亡状态直接倒下）
func sequence_add_state(t: XBattler, id: int) -> void:
	if XDB.rec("States", id).is_empty() or XXuanBattle.blocks_state(t, id):  # 璇定星 addState 最外层：事件「更改状态」等直接 addState，抗性挡下的也先消耗（审查 33 P3-3）
		return
	if not t.is_alive():
		return
	if (t.traits_set(XBattler.TRAIT_STATE_RESIST).has(id) and not XAlienBattle.forced_state(t, id) and not XTianqiPlagueAlien.forced_state(t, id)) or (id == DEATH_STATE and t.immortal):  # 天启篇终焉疫源：我方减益免疫无效
		return
	if id == DEATH_STATE:
		_die(t)
		return
	_state_add(t, id)
	XTianqiSkillPeak.extend_seq_state(self, t, id)  # T884 绵长


## 行动序列 HP/MP/TP ±（gainHp/gainMp/gainTp）：HP 归零即倒下
## 返回弹字值：负 HP 与伤害同走护盾吸收链（Game_Battler.gainHp：先吸收、击穿后减半，ShieldSystem）；
## 弹字角色记原值、敌人记减免后（同 XResourceContext.gain）。
## subject：序列的行动者。导入角色平衡：对序列目标的 HP／MP 减少按行动者倍率缩放（actionHpModify／actionMpModify 的 gainHp／gainMp）。
func sequence_gain(t: XBattler, kind: String, value: float, subject: XBattler = null, resources: XResourceContext = null) -> float:
	if value < 0.0 and kind in ["HP", "MP"] and XImportedBalance.scales(subject, t):
		value = -XImportedBalance.reduced(-value, subject)
	value = XTianqiAbyssWeapons.sequence_value(self, subject, t, kind, value)  # T932 默风再动那次减半
	if kind == "HP" and value > 0.0 and subject != null:
		value = XTianqiCombat.heal_amount(t, value, "self_cast" if is_same(t, subject) else "ally_heal", state)  # T963：动作脚本 HP +N 统一吃受疗，扣血不动，敌群事件（subject=null）不动
		if value <= 0.0:
			return 0.0
	if resources != null:
		# 数值行动序列每个目标先clearResult，再gain；沿已对照的Boss→护盾→setter／refresh链。
		# 每次gain只发布本次操作的槽，避免覆盖两条序列指令之间普通行动的新结果。
		resources.slots.clear()
		resources.seed_result(t, XResourceContext.empty_result())
		resources.gain(t, kind.to_lower(), value)
		resources.publish()
		return -float(resources.result(t)[kind.to_lower() + "Damage"])
	var shown := value
	match kind:
		"HP":
			var applied := value
			if value < 0.0:
				applied = -t.absorb_shield(XShieldLedger.hp_gain(t, -value))  # 护盾账本 gainHp／setHp 包装先吸收，再原生护盾
				if not t is XActor:
					shown = applied
			applied = XSukuna.heal(t, applied)  # 宿傩 gainHp 包装：带伤口的受治疗减半
			t.hp = clampf(t.hp + applied, 0.0, t.mhp)
		"MP":
			t.mp = clampf(t.mp + value, 0.0, t.mmp)
		"TP":
			t.tp = clampf(t.tp + value, 0.0, t.max_tp())
	_refresh_battler(t)
	if value != 0.0:
		t.param_mark_dirty()  # krz gainHp／gainMp／gainTp
	return shown


## 行动序列 ADD/REMOVE BUFF/DEBUFF（Game_Battler.addBuff/addDebuff：活着才加，等级 ±2 封顶，回合取较大者；remove 只去同方向）
func sequence_buff(t: XBattler, pid: int, add: bool, buff: bool, turns: int, alien_routed := false) -> void:
	if add:
		if t.is_dead():
			return
		if not buff and XToji.knows(t, XToji.TYRANT):
			return  # 甚尔 Game_Actor.addDebuff 包装：暴君挡弱化（角色上最外层，在异化路由之前）
		if not alien_routed and XAlienBattle.route_buff(self, t, pid, buff, turns):
			return  # 异化 addBuff／addDebuff 包装：绝缘拒收外来、舍身增益转给队友、囚厄接收队友减益
		if not buff and XMira.blocks_debuff(t):
			return  # 米拉终焉 addDebuff 包装
		if not buff and XTianqiWarAlien.blocks_debuff(self, t):
			return  # 天启篇战争线异化：终焉战狂免疫能力值减益
		if not buff and XTianqiQiling.swallows_debuff(self, XTianqiQiling.source, t, pid):
			return  # 法宝浸染器灵（T599、T601）：吞咽，排在别的拦截之后免得白耗次数
		if not buff:
			XTianqiRunewords.note_wire_landed(t)  # T720 R1（P2-2）：仅审计探针开启时确认能力弱化通过全部拦截上身
		if t.buffs[pid] != t.buff_limit(pid, buff):
			t.buffs[pid] += 1 if buff else -1
		if t.buffs[pid] != 0 and t.buff_turns[pid] < turns:
			t.buff_turns[pid] = turns
	elif XAlienBattle.blocks_buff_removal(t, pid):
		return  # 异化 removeBuff 包装
	elif (buff and t.buffs[pid] > 0) or (not buff and t.buffs[pid] < 0):
		t.buffs[pid] = 0
		t.buff_turns[pid] = 0
	_refresh_battler(t)
	if buff or not add:
		t.param_mark_dirty()  # krz 包了 addBuff／removeBuff，没包 addDebuff


## 能力下降挂上的总几率：rate（1＝必定，启封里不看幸运）× 减益有效度 × 幸运差 × 不染境底（T514）× 曜岳异常抗性（T764）
func debuff_chance(u: XBattler, t: XBattler, pid: int, rate := 1.0) -> float:
	return rate * t.debuff_rate(pid) * _luk_rate(u, t, rate >= 1.0) * XTianqiBrandRealm.debuff_rate(t) * XTianqiOrbSets.debuff_rate(t)


## Game_Action.itemEffectAddDebuff：减益有效度 × 幸运差掷一次，中了才加减益
func add_debuff_effect(u: XBattler, t: XBattler, pid: int, turns: int, item: Dictionary = {}) -> bool:
	var base_rate := debuff_chance(u, t, pid)
	var rate := base_rate
	var rw_add := 0.0
	if u is XActor and t is XEnemy and base_rate > 0.0 and not item.is_empty():
		rw_add = XTianqiRunewords.battle_debuff_rate_add(u, item)  # T720：2K 减益命中实战接线（覆盖能力值弱化减益技，西游档恒 0）
		rate += rw_add
	var roll := _float("add_debuff")
	if roll >= rate:
		if rw_add > 0.0:
			XTianqiRunewords.record_debuff_wire("param", base_rate, rate, roll, false)
		return false
	if XTianqiFukong.blocks_debuff(self, u, t, pid):  # 天启篇芙空异化路（T649）：异常转化每回合免第一次负面／减速减益
		if rw_add > 0.0:
			XTianqiRunewords.record_debuff_wire("param", base_rate, rate, roll, false)
		return false
	if rw_add > 0.0:
		XTianqiRunewords.arm_wire_land(t)
	sequence_buff(t, pid, true, false, turns)
	if rw_add > 0.0:
		# T720 R1（P2-2）：命中计数放在 sequence_buff 之后，真正通过死亡／终焉战狂／异化免疫等拦截上身才记命中
		XTianqiRunewords.record_debuff_wire("param", base_rate, rate, roll, XTianqiRunewords.take_wire_land())
	return true


## Game_Action.lukEffectRate：1 + (行动者幸运 − 目标幸运) × 0.001，不低于 0。启封走 XTianqiCombat.debuff_luck（T1020）；
## certain＝写「必定」或几率 100%
func _luk_rate(u: XBattler, t: XBattler, certain := false) -> float:
	if XTianqiCombat.debuff_luck_on(self):
		return XTianqiCombat.debuff_luck(self, u, t, certain)
	return maxf(1.0 + (u.luk - t.luk) * 0.001, 0.0)


func state_rate(b: XBattler, id: int) -> float:
	if XAlienBattle.forced_state(b, id):
		return 1.0  # 异化疫囊、囚厄 stateRate 包装
	return b.traits_pi(XBattler.TRAIT_STATE_RATE, id) * XTianqiAffixBattle.state_rate(b, id) * XTianqiSixDim.control_state_rate(b, id, self) * XTianqiBrandRealm.state_rate(b, id) * XTianqiOrbSets.state_rate(b, id)  # 天启篇词条「异常抵抗」；六维韧性控制抗性（T276，只管控制状态，乘算）；不染境底（T514）；T764 曜岳异常抗性


func _die(b: XBattler) -> void:
	if XFleeSpirit.intercept_death(b):
		return  # T787：逃跑之灵永不倒下，血量留 1 并当场逃跑
	# Resource refresh has already performed death. Never clear permanent states or
	# redraw the death duration when another gain/action observes the same corpse.
	if not b.state_ids.has(DEATH_STATE):
		_state_add(b, DEATH_STATE)
	if XTianqiLedger.is_recast(self) and not nanoha_frame.is_empty():
		(nanoha_frame.get("targets", []) as Array).erase(b)  # T826 R1：再放击倒不触发奈叶队友击杀永久属性奖励
	XTianqiQiling.on_die(self, b)  # 法宝浸染器灵（T599）：倒下
	XTianqiAbyssWeapons.on_die(self, b)  # T931 深渊新武器：倒下清叠层
	XXmasGearBattle.on_actor_died(self, b)  # T802 接 F 挂点 5：姜饼人记倒下回合


## timing 1 = 行动结束，2 = 回合结束（MV autoRemovalTiming）
## YEP_SkillMasteryLevels onAllActionsEnd 包装（原 onAllActionsEnd 之后）：本行动付过费的技能各计一次使用，有升级就在行动者身上放动画 742
func _mastery_end(u: XBattler, logs: Array) -> void:
	var anim := XSkillMastery.all_actions_end(u)
	if anim > 0:
		logs.append({"type": "mastery_up", "target": u, "animation": anim})


## StateChangeIfRemove「SC自动解除」：状态因回合／行动数到期（removeStatesAuto／updateStateTurnTiming）被移除后，
## 若该状态不在身上，改附加备注里的状态（数据里只有 1328 纵横→1329 联宇）。
func _state_change_if_remove(b: XBattler, id: int) -> void:
	if b.state_ids.has(id):
		return
	var text := str(XDB.rec("States", id).get("meta", {}).get("SC自动解除", "")).strip_edges()
	if text.is_valid_int() and int(text) > 0:
		_state_add(b, int(text))


func _tick_states(b: XBattler, timing: int) -> void:
	for id in b.state_ids.duplicate():
		var s := XDB.rec("States", id)
		if int(s.get("autoRemovalTiming", 0)) != timing or id == DEATH_STATE:
			continue
		if XTianqiQiyinRule.keeps_state(self, id, b) and not b.self_costs.has(id):  # 七印祭坛不愈：减益不到期；自己放招的代价净化不掉，照常到期（T1012）
			continue
		if timing == 1 and XTianqiSkills.fresh_self_state(self, b, id):  # T952：挂上的那次行动收尾不算用掉
			continue
		b.state_turns[id] = int(b.state_turns.get(id, 1)) - 1
		XTianqiSkills.self_cost_tick(b, id)
		if b.state_turns[id] <= 0:
			_state_remove(b, id, true)
			_state_change_if_remove(b, id)
		elif not XTianqiSkills.heal_cut_cfg(id).is_empty():
			XActor.read_touch()  # T963 返修 1：重伤回合递减即刻从 40%→30%（50%→40%、60%→50%），作废受疗缓存
			b.param_mark_dirty()
	if timing == 2:
		for i in range(8):
			if b.buff_turns[i] > 0 and not XTianqiQiyinRule.keeps_debuff(self, b.buffs[i], b):  # 七印祭坛不愈：能力值减益不到期
				b.buff_turns[i] -= 1
				if b.buff_turns[i] == 0:
					b.buffs[i] = 0


## 我方 hrg 已含装备、宝珠、被动和封顶。拆出负特性后，剩余正侧才乘受疗与疫病。
func _actor_regen_parts(b: XActor, peak: float, plague: float) -> Array:
	var neg_scale := 1.0
	if not XTianqiLedger.split_caps_on():
		neg_scale = XTianqiSuitFixed.merge_value(b, "xparam", 7, true, XEquipSuits.value(b, "xparam", 7, true))
	var neg := 0.0
	for tr in b.traits_with_id(XBattler.TRAIT_XPARAM, 7):
		neg += minf(0.0, float(tr.value))
	neg *= neg_scale
	var rest := b.hrg - neg
	return [(maxf(0.0, rest) + peak) * maxf(0.0, b.rec) * plague, neg + minf(0.0, rest), neg_scale]


## 正负相加后只取一次整。正负抵消的浮点余量不应误扣 1 点。
static func _actor_regen_delta(b: XBattler, pos: float, neg: float) -> float:
	var amount := b.mhp * (pos + neg)
	var delta := floorf(amount + 1e-9)
	return maxf(1.0, delta) if pos > 0.0 and neg >= 0.0 else delta


## 导入角色平衡：把导入状态里的负 HP 再生部分按 XImportedBalance.DOT_RATE 缩放。
## T332＋T405＋T456：天启篇拆算去掉导入负再生时，逆祷来源的负再生已在 prayer_block 里扣过（记进 dot_prayer、不进 dot_neg），
## 小怪／封顶关闭分支用 rr[0] − dot_neg 避免重复扣翻正；首领封顶开启分支重套 cap_neg_hrg（含本回合 XExtDot 已用预算）。
static func _apply_imported_regen(b: XBattler, rr: Array, prayer_block: float, imported: Array, dh: float, actor_parts := []) -> float:
	var b_rec := float(rr[1])
	var tq_split := bool(rr[2])
	# 原版把这些状态的负 hrg 特性换成 0，再按特性对象原顺序重新求和（不能用 hrg 减去它们：浮点会差，floor 后差 1）
	var states := b.states()
	var hrg := 0.0
	var other_pos := 0.0
	var other_neg := 0.0
	var dot_neg := 0.0  # 导入状态里的非逆祷负再生（原值；逆祷部分已在 prayer_block 里，不能再扣一次，T456）
	var dot_prayer := 0.0  # 其中来源是逆祷者的部分（已在 prayer_block 里，T405 核 P3-1／T456）
	var altered := false
	for o in b.trait_objects():
		var dot_state: bool = imported.has(int(o.get("id", -1))) and states.any(func(x): return is_same(x, o))
		for tr in o.get("traits", []):
			if int(tr.code) != XBattler.TRAIT_XPARAM or int(tr.dataId) != 7:
				continue
			var tv := float(tr.value)
			if dot_state and tv < 0.0:
				altered = true
				var osrc = XImportedBalance.origin(b, int(o.get("id", -1)))
				if osrc != null and XAlienBattle.has(osrc, "prayer"):
					dot_prayer += tv
				else:
					dot_neg += tv
			else:
				hrg += tv
				if tv < 0.0:
					other_neg += tv
				else:
					other_pos += tv
	if not altered:
		return dh
	if not actor_parts.is_empty():
		var other := _actor_regen_delta(b, actor_parts[0], float(actor_parts[1]) - (dot_neg + dot_prayer) * float(actor_parts[2]))
		return other - floorf(maxf(0.0, other - dh) * XImportedBalance.DOT_RATE)
	if tq_split and b is XEnemy:
		var en := b as XEnemy
		if XTianqiCombat.boss_neg_hrg_cap(en) < 0.0:  # 封顶开着：去掉后重套封顶，避免 rr[0] - dot_neg 翻正
			var w := en.warehouse_rate()
			var eff_other_neg := en.cap_neg_hrg(minf(0.0, other_neg - (prayer_block - dot_prayer)), b_rec) if other_neg < 0.0 else 0.0
			var pos_rec := XTianqiCombat.rec_value(en, en.base_sparam_rec()) if XTianqiCombat.HEAL_REC_UNIFY and XTianqiCombat.on() else 1.0
			hrg = other_pos * w * w * pos_rec + eff_other_neg
		else:  # 封顶关着／小怪：逐值回到 T332 原式（dot_neg 已剔除逆祷部分，不重复扣、不翻正）
			hrg = float(rr[0]) - dot_neg
	var other := floorf(b.mhp * hrg * (XTianqiCombat.loss_rec(b_rec) if hrg < 0.0 else b_rec))
	return other - floorf(maxf(0.0, other - dh) * XImportedBalance.DOT_RATE)


func _regenerate(b: XBattler, logs: Array) -> void:
	# krz regenerateHp：floor(mhp × hrg × rec)，含目标的恢复效果率（MP 再生不含）
	# T332（D249 乙）：天启篇敌人负再生不乘仓库倍率、正再生照旧（XEnemy.regen_rates，开关 XTianqiCombat.DOT_NO_WAREHOUSE）
	# 异化逆祷 regenerateHp 包装：敌人身上来源是逆祷者的负再生不算（hrg 扣掉它们再算）；天启篇拆算时在正负拆开后扣（r1 P2-1）
	var prayer_block := XAlienBattle.prayer_regen_block(b)
	var rr: Array = b.regen_rates(prayer_block) if b is XEnemy else [b.hrg - prayer_block if prayer_block != 0.0 else b.hrg, b.rec, false]
	var peak := XTianqiSkillPeak.regen_add(self, b)
	var plague := XTianqiHorsemen.heal_mult(self, b)
	var actor_parts := []
	var dh: float
	if b is XActor and XTianqiCombat.HEAL_REC_UNIFY and XTianqiCombat.on(state):
		actor_parts = _actor_regen_parts(b, peak, plague)
		dh = _actor_regen_delta(b, actor_parts[0], actor_parts[1])
	else:
		var b_rec: float = rr[1]
		var rate := float(rr[0]) + peak
		if rate < 0.0:
			b_rec = XTianqiCombat.loss_rec(b_rec)
		dh = floorf(b.mhp * rate * b_rec * (plague if rate > 0.0 else 1.0))
	# 导入角色平衡：导入角色附加的状态里负的 HP 再生率（持续伤害）那部分 ×0.01（向下取整），其余照常；
	# 两个值都按原顺序先乘 rec 再 floor，之后才拆出导入部分缩放（installImportedBalanceRuntime.js:496／506）
	var imported := []  # 导入角色附加的状态（来源倍率不为 1）
	for id in b.state_ids:
		var src := XImportedBalance.origin(b, id)
		if src != null and src != b and XImportedBalance.outgoing_rate(src) != 1.0:
			imported.append(id)
	if not imported.is_empty():
		dh = _apply_imported_regen(b, rr, prayer_block, imported, dh, actor_parts)
	var dm := floorf(b.mmp * b.mrg)
	var dt := 100.0 * b.trg
	var famine := XTianqiFamineAlien.regen(self, b, dh, dm, dt)  # 天启篇饥荒线异化：荒年者降再生（化形起失效）、熬夜者降回 TP
	dh = famine[0]
	dm = famine[1]
	dt = famine[2]
	var rift := XRiftAlien.regen(self, b, dh, dm)  # 漩涡阶段异化：荒年者降再生（化形我方再生失效）
	dh = rift[0]
	dm = rift[1]
	dh = XTianqiCombat.cap_regen_after_dots(b, dh)  # T453（D273）：本回合火海类持续伤害已用的预算，从再生负值里扣
	if XTianqiQiyinRule.no_regen(self, b):  # 七印祭坛限时：魔法、TP 不恢复
		dm = 0.0
		dt = 0.0
	if dh > 0.0 and not XAlienBattle.routes_regen(b):
		dh = XTianqiBrand.heal(b, dh)  # 天启篇烙印虚不受补（各线之后乘；走 gainHp 改道的在 _gain 里乘）
		dh = XTianqiXinmoTraits.heal(b, dh)  # 天启篇心魔特点【逆流】（T318）：高血减半（虚不受补减过的不再减）、低血提高
	var alien_hp := b.hp
	if dh < 0.0 and XBinding.blocks_hp_loss(b):
		dh = 0.0  # 璇附身期间 Game_Actor.gainHp 包装直接返回：持续伤害不扣、不吸护盾、不弹字（审查第 34 期 P2-1）
	if end_turn_audit and b is XEnemy:
		XTianqiHpAudit.note_regen_mid_of(self, b, dh)  # T538 P2-2／P2-3：记录折减后、clamp＋护盾前的 dh 供 regen_diag 与 D273
	if dh != 0.0:
		var shown := dh
		if dh < 0.0:
			# regenerateHp：先按 maxSlipDamage 夹到 hp−1，再吸收护盾、减半（弹字同 gainHp：角色记夹后原值，敌人记减免后）
			shown = maxf(dh, -maxf(b.hp - 1.0, 0.0))
			dh = -b.absorb_shield(XShieldLedger.hp_gain(b, -shown))  # 护盾账本 setHp 包装先吸收，再原生护盾
			if not b is XActor:
				shown = dh
		dh = XSukuna.heal(b, dh)  # 宿傩 gainHp 包装：带伤口的再生回复减半
		shown = XSukuna.heal(b, shown)
		b.hp = clampf(b.hp + dh, 1.0, b.mhp) if dh < 0.0 else minf(b.mhp, b.hp + dh)
		if shown != 0.0:  # 生命 1 时夹成 0，原版不调 gainHp、不弹字
			logs.append({"type": "regen", "target": b, "hp": -shown, "views": views([b])})
	if b.hp != alien_hp and XAlienBattle.routes_regen(b):
		# 异化 regenerateHp 包装（Adv:108-109）：先照原样再生，再退回、按实际差值走 gainHp（空壳、嫁祸不回，舍身转队友，连命进池）
		var delta := b.hp - alien_hp
		b.hp = alien_hp
		var resources := _operation_resources(b)
		resources.gain(b, "hp", delta)
		_finish_lifecycle_operation(resources, b)
	if dm != 0.0:
		var alien_mp := b.mp
		b.mp = clampf(b.mp + dm, 0.0, b.mmp)
		if b.mp > alien_mp and XAlienBattle.route_hollow_mp(b, b.mp - alien_mp):
			b.mp = alien_mp  # 异化 regenerateMp 包装：空壳的回蓝变护盾
	b.tp = minf(b.max_tp(), b.tp + dt)


## MV：逃跑率在战斗开始时算一次（0.5×我方平均敏捷/敌方平均敏捷），每失败一次 +0.1。
## 逃跑失败在 OTB 下只消耗这名角色的本次行动（由画面层调用 act(u, null, null)）。
func try_escape() -> bool:
	if XTianqiMaSpar.running:  # T880 切磋随时可以收手，不掷随机数
		escaped = true
		return true
	if XTianqiHorsemen.blocks_escape(self) or XTianqiDeathAlien.blocks_escape(self):  # 天启四骑士：死亡骑士战逃跑必定失败（没变身的当场变身骑士队长）；死亡线骑士队长异化在场同样
		escaped = false
		return false
	XBlackFlash.escape(self)  # 黑闪 processEscape 包装：连闪归 0
	escaped = preemptive or _float("escape") < _escape_ratio  # processEscape：先制必成功，不掷随机数
	if not escaped:
		_escape_ratio += 0.1
	return escaped

func _avg_agi(list: Array) -> float:
	var l := list
	var s := 0.0
	for b in l:
		s += b.agi
	return s / maxf(l.size(), 1.0)


# ---- 奖励（经验、金钱；物品掉落见 _roll_drops）----
## BattleManager.makeRewards（正式版 rpg_managers）：金钱 goldTotal×5、经验 expTotal×8。
## 经验：Game_Enemy.exp 被后装的 EliteEnemy 改写成「数据库经验 × 神话倍率」，Vitsuno 难度的经验／金钱倍率包在里层、被盖掉不生效
## （参照 battle_gaps reward.*：难度 1～13 奖励相同；O-130 开关默认按难度乘，见下）；GT_EquipSuitCore 在 expTotal／goldTotal 外再套套装。
## 金钱：dsPassiveSkill 的 goldTotal 按出战成员的每个 passiveGRUP 依次 rate += v×0.01×rate，floor(Σ gold×rate × 金钱双倍)。
## O-130（Kyo 10-31 定：加回来）：难度表的经验／金钱倍率照 Vitsuno 本来的挂点乘在每只敌人的 exp／gold 上；false＝原版（被 EliteEnemy 盖掉、不生效）
static var o_difficulty_reward := true
## 萨姆残核只掷一次（rewards() 会被多处调用）
func _liuying_core() -> Array:
	if not has_meta("liuying_core"):
		set_meta("liuying_core", XLiuying.core_drops(self))
	return get_meta("liuying_core")


## 元素之王的赐福只掷一次（西游档未知存在图＋第二层深渊固定 1/888＋保底，不吃掉率加成；计数在 grant 里写）
func _elemental_king_drops() -> Array:
	if not has_meta("elemental_king_drops"):
		set_meta("elemental_king_drops", XElementalKing.battle_drops(self))
	return get_meta("elemental_king_drops")


func rewards() -> Dictionary:
	tianqi_restore()  # T086-a：胜利结算前还原出战栏＋在场名单（读 actors 的套装金钱率等按发作前的位置）
	if heartsteel_hangup:
		return {"exp": 0, "gold": 0, "drops": []}  # T776 西游档挂机叠钢模式：不产出常规掉落、经验、金币及附加掉落
	if XTianqiGojoTrial.no_rewards(self):
		return {"exp": 0, "gold": 0, "drops": []}  # 天启篇五条悟专属试炼：没有任何战斗奖励
	var exp := 0
	var gold := 0.0
	var drops := []
	var gold_rate := 1.0
	# GT_EquipSuitCore 用 $gameParty.members()，战斗中即出战成员
	var reward_members := actors
	for a in actors:
		for v in a.passive_values("passiveGRUP"):
			gold_rate += XActor._num(v) * 0.01 * gold_rate  # 原式 rate += v×0.01×rate（与连乘差在末位，会差一档取整）
	var rates := _difficulty_rates() if o_difficulty_reward else [1.0, 1.0]
	for e in enemies:
		if e.hidden:
			continue  # deadMembers：没出现的成员不算
		# O-130：Vitsuno 的挂点是 Game_Enemy.exp／gold（每只敌人 floor(值×倍率)），在 expTotal／goldTotal、套装与 ×8／×5 之前
		exp += floori(e.exp_reward() * float(rates[0]))
		gold += floorf(e.gold_reward() * float(rates[1])) * gold_rate
		var rolled := drops_of(e)
		if XTestMode.enabled() and not XEnemy.boss_id(e.enemy_id):
			for d in rolled:
				d["boost"] = true  # 测试模式：普通敌人掉的装备词缀加速（XTestMode.roll_affixes）
		drops.append_array(rolled)
	drops.append_array(XMira.abyss_bonus(self))  # 米拉 makeRewards 包装：深渊地图 1/30 黑龙进阶石
	drops.append_array(_liuying_core())  # 流萤 makeRewards 包装（第 34 个，奖励最后）：萨姆残核
	drops.append_array(XXmasRewards.battle_drops(self))  # T800 圣诞树顶坐骑（固定率＋按档保底，不吃掉率）；只算不写，grant 时 commit
	drops.append_array(XXmasRewards.extra_drops(self))  # T800 圣诞老人套装 4 件：打败的首领普通概率行再掷一次（只算出战者）
	drops.append_array(_elemental_king_drops())  # 西游档：未知存在图＋第二层深渊全部敌人固定 1/888 掉落「元素之王的赐福」＋888 只保底（T622；不吃掉率、不被屏蔽）
	drops.append_array(_tag_src(XTianqiDrop.battle_drops(self), "generic"))  # 天启篇通用掉落：每场掷一次（带 generic 标记，倒下即发的锁不拦它，见 grant）
	drops.append_array(_tag_src(XTianqiDrop.battle_troop_drops(self), "troop"))  # T834 启封绝世、神话收藏、极光剑一：按敌群每场掷一次（带 tq_troop 标记，倒下即发的锁不拦它，见 grant）
	drops.append_array(XTianqiJinran.battle_drops(self))  # 天启篇法宝浸染（T602 J4）：启封普通战斗三档与 1～30 守层者（含替身）首胜异源（不吃难度／掉率、不被屏蔽）
	drops = _tianqi_gainable(drops)  # T688：附加掉落里被背包入口挡下的也拿掉（敌人掉落在 drops_of 里已滤）
	var gold_total := floorf(gold * (2.0 if state.party_ability(4) else 1.0))
	var out := {"exp": int(XEquipSuits.reward(reward_members, exp, 0)) * 8 * XTestMode.exp_rate(), "gold": int(XEquipSuits.reward(reward_members, gold_total, 1)) * 5, "drops": drops}
	# 真气 makeRewards 包装（装在奖励插件之后）：幻化之战清掉物品（含地图额外掉落）；v0.45 神兵试炼经验、金钱也为 0
	if enemies.any(func(e): return e.zq_trial_loot):
		out.drops = []
	if enemies.any(func(e): return e.zq_weapon_trial):
		out.exp = 0
		out.gold = 0
	XTianqiAffixBattle.rewards(self, out)  # 天启篇词条「阅历」：经验、金钱（全队相加，助力位也算）
	XTianqiMoney.battle_gold(self, out)  # 天启篇金钱重构：金钱加成相加后递减、乘难度奖励倍率（阅历并进同一桶）
	XTianqiTrumpet.gold(self, out)  # 天启篇号卷七号：金钱 −30%
	return out


func _difficulty_rates() -> Array:
	return Array(str(XDB.plugin("Vitsuno_Difficulty").get("%d : Drop Rate" % state.difficulty, "1,1,1,1,1")).split(",")).map(func(x): return float(x))


## 敌人的掉落（MOG_TrPopUpBattle 把 makeDropItems 的结果存进 _treasure：倒下动画结束时抽一次，结算沿用同一份）。
## 挂机屏蔽掉落（XdRs，在 MOG 之内）与屏蔽掉落（SiShiTan PingBi，在 MOG 之外）都作用在这份结果上。
func drops_of(e: XEnemy) -> Array:
	if heartsteel_hangup or e.zq_trial_loot:
		return []
	var id := stable_id(e)
	if not _treasure.has(id):
		var sub := random.reward_for(id + "|drop")  # 天启篇钉住时按敌人分子流（谁先倒下不串号）；没钉住就是 reward
		_treasure[id] = _tianqi_gainable(XPingbi.filter_drops(state, XHangUp.shield_drops(state, XTianqiGear.reroll_drops(_tag_src(_roll_drops(e), id), func(): return sub.next_float("tianqi_reroll", id)))))  # 天启篇：删除栏位的防具重抽
	return _treasure[id].duplicate(true)


## T688 天启篇：背包入口会悄悄挡下的物品（宠物口粮、魔兽要诀、捕获道具、号角、下架丹药，XState.item_gain_blocked）
## 掷完以后从掉落里拿掉，倒下弹图标、结算页、入包看到的是同一份；掷骰不变（不动随机流）。西游档原样返回
func _tianqi_gainable(drops: Array) -> Array:
	if not XTianqi.active(state):
		return drops
	return drops.filter(func(d): return int(d.get("kind", 0)) != 1 or not state.item_gain_blocked(int(d.id)))


func drop_snapshot(e: XEnemy) -> Array:
	return _treasure.get(stable_id(e), []).duplicate(true)


func resolve_collapses() -> void:
	for e in enemies:
		if e.is_dead():
			resolve_collapse(e)
	XFestRing.on_collapses(self)  # 冠军戒指「一穿四」：新倒下的敌人给佩戴者加层


func resolve_collapse(e: XEnemy) -> void:
	var candidates := drops_of(e)
	var token := stable_id(e)
	if advance_loot_on_collapse and not _drop_granted.has(token):
		_drop_granted[token] = true
		if not candidates.is_empty():
			drop_lock = true
			gain_drops(candidates)


## 掉落行 → 掉落项；带 count 的行（XTianqiSect）一次掉多个
static func _drop_entry(c: Dictionary) -> Dictionary:
	var d := {"kind": c.kind, "id": c.id}
	if c.has("count"):
		d["count"] = int(c.count)
	return d


func _roll_drops(e: XEnemy) -> Array:
	if random == null:
		random = XBattleRandom.create(XRandomStream.hex64(XState._fresh_seed())) # standalone fixture owner; real battles initialize in setup
	var drops := []
	for c in drop_chances(e):
		if c.has("sig"):  # 天启篇招牌掉落：递增概率，结果由存档里的种子和次数定（读档重打一样）
			if XTianqiDrop.roll_signature(state, str(c.sig), float(c.chance), bool(c.get("fine", false))):
				var sd := _drop_entry(c)
				sd["sig"] = str(c.sig)  # sig 带到 gain_drops 当装备随机身份的来源键
				drops.append(sd)
		elif random.reward_for(stable_id(e) + "|drop").next_float("extra_drop" if c.extra else "drop", stable_id(e)) < c.chance:
			drops.append(_drop_entry(c))
	return drops


## 各掉落这一次掉出的概率（参照 battle_drop_probe）：MV makeDropItems 的 Math.random()×分母 < dropItemRate()，
## dropItemRate＝EliteEnemy（双倍掉落 ? 1 : 0.2，×神话倍率）×全队掉率（套装、出战 passiveIRUP 连乘、亡魂汲取 +1），同怪物图鉴
## （XAlienBattle.drop_item_rate）。<Enemy Drops> 的 x% 运行时并进 dropItems（分母 100/x），同一式。
## 难度不影响：Vitsuno_Difficulty 的按序号掉率在原版整段注释掉了。原来这里按难度「Drop Rate」×(1＋出战 passiveIRUP 最大值)×套装算，
## 没有 0.2 底、没有亡魂汲取，难度 2 时约多掉十几倍（悟空 drops1 改）。
## all_rows＝true：连天启篇交给通用掉落的那些行也列出来（异化装备挑本体用，XTianqiAlienGear.bodies）
func drop_chances(e: XEnemy, all_rows := false) -> Array:
	var rate := XAlienBattle.drop_item_rate(state, e) * XTianqiAffixBattle.drop_mult(self) * XTianqiFamineAlien.drop_mult(self)  # 天启篇饥荒线「荒年」：掉落减少  # 天启篇词条「物品掉落」（全队相加，助力位也算）
	var tq_drop := XTianqiDrop.bonus_on(state)
	if tq_drop:  # 天启篇掉落重构：全队加成相加后递减、难度倍率；没有寻宝猎人 ×5、神话怪 ×5（XTianqiDrop）
		rate = 0.0  # 按行取（T830-C1）：招牌开着用 tq_mults，关着用 tq_rates
	var out := []
	var di: Array = e.data().get("dropItems", [])
	var sig := tq_drop and XTianqiDrop.signature_on(state)  # 天启篇招牌掉落：按品质定范围、递增概率（_roll_drops 认 sig 键）
	var xm := XXmasRewards.drop_mult(self) if not tq_drop else 1.0  # T800 圣诞老人套装 2／4 件：只放大单独掷概率的行（分母 > 1／低于 100%），只看出战者
	var famine := XTianqiFamineAlien.drop_mult(self) if tq_drop else 1.0  # 荒年乘在加成之后，封顶在它之后夹
	var tq_mults: Array = XTianqiDrop.row_mults(state, XTianqiDrop._members(self)) if sig else []  # T830-C1：材料、装备各用各的倍率
	var tq_half := XTianqiDrop.half_mult(state, XTianqiDrop._members(self)) if sig else 1.0  # T834：二档稀有款只吃一半全队加成
	var tq_rates: Array = [XTianqiDrop.table_rate(self, 1) * famine, XTianqiDrop.table_rate(self, 2) * famine] if tq_drop and not sig else []
	for drop: Dictionary in di:
		if int(drop.kind) > 0 and float(drop.denominator) > 0 and XTianqiDrop.row_open(state, int(drop.kind), int(drop.dataId), 1.0 / float(drop.denominator), all_rows, e.enemy_id):  # 天启篇：精良及以下的装备交给通用掉落；C2 过滤 <0.003 删栏防具
			if not tq_rates.is_empty():
				rate = XTianqiDrop.row_mult(tq_rates, int(drop.kind))
			var row := {"kind": int(drop.kind), "id": int(drop.dataId), "chance": rate / float(drop.denominator), "extra": false}
			if xm != 1.0:
				if XXmasRewards.row_rolls(float(drop.denominator)):
					row["chance"] = float(row.chance) * xm
				else:
					row["xmas_sure"] = true  # 数据上的必掉：不放大、4 件多掷不掷它
			if sig:
				row.chance = XTianqiDrop.row_chance(state, int(drop.kind), int(drop.dataId), 1.0 / float(drop.denominator), e.enemy_id, tq_mults, tq_half, famine)
				if XTianqiDrop.fine_row(int(drop.kind), 1.0 / float(drop.denominator), int(drop.dataId)):
					row["fine"] = true
				row["sig"] = "%d:%d:%d" % [e.enemy_id, int(drop.kind), int(drop.dataId)]
			out.append(row)
	var extras := _extra_drops(e.data())
	extras.append_array(XTianqiSuitEnd.drop_rows(state, e.enemy_id).map(func(x): return {"kind": x.kind, "id": x.id, "rate": x.rate}))  # T762：火语套装挂 20 层火系怪（天启篇）
	for extra in extras:
		if XTianqiDrop.row_open(state, int(extra.kind), int(extra.id), float(extra.rate), all_rows, e.enemy_id):
			if not tq_rates.is_empty():
				rate = XTianqiDrop.row_mult(tq_rates, int(extra.kind))
			var row := {"kind": extra.kind, "id": extra.id, "chance": extra.rate * rate, "extra": true}
			if xm != 1.0:
				if float(extra.rate) < 1.0:
					row["chance"] = float(row.chance) * xm
				else:
					row["xmas_sure"] = true
			if sig:
				row.chance = XTianqiDrop.row_chance(state, int(extra.kind), int(extra.id), float(extra.rate), e.enemy_id, tq_mults, tq_half, famine)
				if XTianqiDrop.fine_row(int(extra.kind), float(extra.rate), int(extra.id)):
					row["fine"] = true
				row["sig"] = "%d:%d:%d" % [e.enemy_id, int(extra.kind), int(extra.id)]
			out.append(row)
	out = XTianqiSect.drop_rows(state, e.enemy_id, out)  # 天启篇教派连带内容：研究日志去掉、夏娜心魔换碎片（XTianqiSect）
	out = XTianqiOrbs.drop_rows(state, out)  # 天启篇原作旧宝珠不再掉（T518）
	out = XTianqiWeaponRework.drop_rows(state, out)  # T771 启封撤专武：专武、图纸不掉
	out = XTianqiSlotSwap.drop_rows(state, e.enemy_id, out)  # T868：只教被藏配方的灵兽图纸不掉
	return XTianqiSecrets.filter_drop_rows(state, out)  # T443：封禁功法书（炎黄后裔 2237／九阳淬体图 2240）天启篇不掉


## 把掉落放进背包（BattleManager.gainDropItems / SpriteEnemyTrP.gainDropItems）
func gain_drops(drops: Array) -> void:
	var uplift := XXmasRewards.uplift_on(self)  # T800 圣诞老人套装 6 件：入包的非活动装备有几率品质上浮一档
	for d in drops:
		if d.get("xmas_mount", false):
			continue  # T800 圣诞树顶坐骑由 XXmasRewards.commit 发（真入包才写保底）
		if d.get("boost", false):
			XTestMode.boost_depth += 1
		var gear_before: int = state.gear.size()
		match int(d.kind):
			1: state.gain_item(d.id, int(d.get("count", 1)))  # count：XTianqiSect 掉落行一次掉几个
			2:
				state.gain_gear("weapon", d.id, 1, _gear_src(d))  # 招牌掉落走掉落账，来源键稳定；天启篇钉住的本场带战斗来源键；其余照 instanceId
				if XTianqi.active(state) and state.gear.size() > gear_before:
					var wk := XTianqiWeakAffix.item_key(state.gear[-1])
					if wk != "":
						_weak_drops.append({"id": int(d.id), "key": wk})
			3: state.gain_gear("armor", d.id, 1, _gear_src(d))
		if uplift and [2, 3].has(int(d.kind)) and not d.get("elem_king", false):
			XXmasRewards.uplift_new(self, gear_before)
		if d.get("wallet_first", false) and state.gear.size() > gear_before:
			XItemMarks.toggle_lock(state, state.gear[-1])  # T988：钱包每档只有一件，进背包就锁上
		if d.get("boost", false):
			XTestMode.boost_depth -= 1


## 掉落装备的来源键：招牌掉落 sig|键；天启篇钉住的本场 src（_tag_src 打的 b|战斗键|敌人|第几件）；都没有＝空（照 instanceId）
static func _gear_src(d: Dictionary) -> String:
	return "sig|" + str(d.sig) if d.has("sig") else str(d.get("src", ""))


## 天启篇钉住的本场：给掉落里的装备打来源键 b|战斗键|who|第几件（XState.gain_gear 按它派生随机身份、词条、底子）；没钉住原样返回
func _tag_src(drops: Array, who: String) -> Array:
	if random == null or not random.pinned():
		return drops
	for k in drops.size():
		var d = drops[k]
		if d is Dictionary and [2, 3].has(int(d.get("kind", 0))) and not d.has("sig"):
			d["src"] = "b|%s|%s|%d" % [random.battle_key, who, k]
	return drops


## YEP_ExtraEnemyDrops：<Enemy Drops> Item/Weapon/Armor x: y% </Enemy Drops>
static func _extra_drops(d: Dictionary) -> Array:
	var out := []
	var m := RegEx.create_from_string("(?is)<Enemy Drops>(.*?)</Enemy Drops>").search(str(d.get("note", "")))
	if m == null:
		return out
	for line in m.get_string(1).split("\n"):
		var lm := RegEx.create_from_string("(?i)(Item|Weapon|Armor)\\s+(\\d+):\\s*([\\d.]+)%").search(line)
		if lm:
			out.append({"kind": {"item": 1, "weapon": 2, "armor": 3}[lm.get_string(1).to_lower()], "id": int(lm.get_string(2)), "rate": float(lm.get_string(3)) / 100.0})
	return out


## 发放奖励，返回升级信息 [{actor, levels}]
func grant(r: Dictionary) -> Array:
	tianqi_restore()  # T086-a：胜利结算开头还原（事件中止时敌人全灭那条路也经过这里）
	if _rewards_granted:
		return []
	_rewards_granted = true
	if heartsteel_hangup:
		return []  # T776 西游档挂机叠钢模式：不发常规奖励与独立发物／成长，仅在 end_battle 保留心钢入账
	if XTianqiGojoTrial.no_rewards(self):
		return []  # 天启篇五条悟专属试炼：不发经验、金钱、掉落、法宝经验、真气等
	XTianqiSkillAffix.note_victory(self)  # 技能等级词条（T873）：记下打完时的队伍，掷词条和重铸都认它
	_phase("grant")  # 天启篇钉住的本场：发奖里的规则取数（不朽之书、升级）走结算子流
	var garou_text := XGarou.credit_victory(state, _garou, _garou_boss)  # 饿狼 processVictory 包装：累计突破、神之触媒
	if garou_text != "":
		victory_texts.append(garou_text)
	XXuanChart.credit_victory(state, actors, enemies)  # 璇 endBattle 包装：出战的璇胜利一场攒星砂（含 Boss 的敌群多给）
	XStarburstBooks.on_victory(self)  # 星爆三本被动书 endBattle(0) 包装（真气、云裳外层，真气胜利结算之前）：8／18 层守层者、13 层不朽存在
	XZhenqi.on_victory(state, _trial_actors(), XZhenqi.troop_members(troop_id, enemies, state.difficulty))  # 真气胜利结算（含没出场的隐藏成员）（BattleManager.endBattle(0)；每场一次）
	XTianqiBrand.settle(self)  # 天启篇烙印（开关关着不动）：首领战打赢后首通、再打、烙实，记首胜
	state.gain_gold(r.gold)
	var fx_gear_before := state.gear.size()
	if not drop_lock:
		gain_drops(r.drops)
	else:
		gain_drops((r.drops as Array).filter(func(d): return d.get("generic", false) or d.get("elem_king", false) or d.get("jinran", false) or d.get("xmas_extra", false) or d.get("mira_abyss", false) or d.get("liuying_core", false) or d.get("tq_troop", false)))  # 天启篇通用掉落、西游档元素之王的赐福、启封法宝浸染异源、圣诞Boss额外掉落及深渊黑龙进阶石／萨姆残核（西游与天启均放行，T683／T685）不是哪只怪倒下时发的，锁着也要发
	XTianqiDrop.f33_commit(state, r.drops)  # T868：33 层首杀天道制裁记已领
	XTianqiDrop.wallet_commit(state, r.drops)  # D568：第 20 层守层者首胜的钱包记已领
	XXmasRewards.commit(self, r)  # T800 圣诞：树顶坐骑入包＋保底、树根热红酒（不受倒下即发的锁影响）
	XElementalKing.commit(self, r)  # T622 西游档：元素之王的赐福 888 只保底计数写进存档（本场掉了就重算）
	XTianqiJinran.commit_battle(self, r)  # T602 启封法宝浸染（J4）：仅胜利结算提交 1～30 层守层者（含替身）首胜去重
	XAlienBattle.grant(self)  # 异化 gainDropItems 包装：异化敌人倒下就发奖励装备
	XRiftAlien.grant(self)  # 漩涡阶段异化：倒下的异化怪点亮图鉴、按级掷一件原版异化装备（自己的随机流）
	XTianqiAlienGear.grant(self)  # 天启篇异化装备：本线异化怪倒下按级掷（侵染 3%…终焉必掉），本体从它的掉落表里挑
	XTianqiDrop.grant_sold(self)  # 天启篇通用掉落：挂机屏蔽掉落时低于门槛的折成钱
	XTianqiBreaker.grant_battle(self)  # T773 C2（破印兵器）：22～31 层试锋胚／破印阶与 30/31 层破印铁掉落
	XTianqiWeakAffix.grant_guardian_first_pity(self, r)  # T958 D548：12 层起守层者首杀保底 1 条队内弱者专属传说武器（一档一次）
	victory_texts.append_array(XTianqiElements.grant_higher_books(self))  # 天启篇元素重做：炼狱/证道掉落高阶转换书（单档每本限一次）
	if state.gear.size() > fx_gear_before:
		for fi in range(fx_gear_before, state.gear.size()):
			rare_fx_drops.append(state.gear[fi])
	if XTianqi.active(state) and not _weak_drops.is_empty():
		for wd in _weak_drops:
			for d in r.get("drops", []):
				if d is Dictionary and int(d.get("kind", 0)) == 2 and int(d.get("id", 0)) == int(wd.id) and str(d.get("weak_key", "")) == "":
					d["weak_key"] = str(wd.key)
					break
		_weak_drops.clear()
	# MV BattleManager.gainExp：全队（含阵亡与后备）都得经验；后备按 System「后备成员获得经验」（optExtraExp）
	var ups := []
	var bench_rate := 1.0 if bool(XDB.system().get("optExtraExp", false)) else 0.0
	var helper := state.helper()
	for a in state.members():
		var n: int = a.gain_exp(r.exp, 1.0 if actors.has(a) or a == helper else bench_rate, _rule())  # 天启篇助力位拿满经验
		if n > 0:
			ups.append({"actor": a, "levels": n})
	# CP_MagicWeapon 包在 gainRewards 之后：法宝经验（$gameTroop.members()：enemies 已含没出场的隐藏成员）
	XMagicWeapon.gain_victory_exp(state.members(), actors, enemies)
	XLiuying.gain_rewards(actors)  # 流萤 gainRewards 包装：出战且戴专武，逐火
	_phase("")
	return ups


## 天启篇钉住的本场换取数段（XBattleRandom.phase）；没有本场随机时不动
func _phase(name: String) -> void:
	if random != null:
		random.phase = name


## result：0 胜、1 逃、2 败，-1 不跑胜逃败效果（测试夹具等）。
## Custom Victory／Escape／Defeat Effect 只对我方（含后备），在原 endBattle 之前；胜利时 processVictory 已先 removeBattleStates。
func end_battle(result := -1) -> void:
	XTianqiSkills.clear_self_costs(self)  # T1012：先清账，下面去状态才去得掉
	XTianqiEnemyLine.fight_end()  # T928：这一场另定的层到此为止（掉落、经验在这之前已经算完）
	XActor.hold_off()  # T576：技能 id 表的保留不带出战斗
	tianqi_restore()  # T086-a：收口开头再还原一次（打输、逃跑、事件中止、回标题都经过这里；结算前已还原过的是空的）
	XTianqiEnemyAI.note_decision(self, null, [])  # 天启篇六维（T277 r1 P3-1）：不在静态变量里留上一场的敌人
	XActor.batch_reset()
	XTianqiBrand.end(self)  # 天启篇烙印：这一场结束，一条命、虚不受补不再拦
	var weak_award := XWeakChallenge.before_end(self, result)  # 弱者挑战 endBattle 包装（原 endBattle 之前判定，之后发）
	XAlienBattle.restore_gear(self)  # 异化 endBattle 包装（Adv:196，最外层，原 endBattle 之前）：吞器、献器空出的装备栏放回
	_phase("end|guyu")  # 天启篇钉住的本场：谷种金缮石按自己的结算子流
	XGuyu.end_battle(self, result)  # 谷雨 endBattle 包装（原 endBattle 之前）：清储备与花期、生命夹回，胜利掉谷种金缮石
	_phase("end")  # 结束时的其余规则取数（首领护甲、胜逃败效果）
	for e in enemies:
		e.sync_boss_armor(false, _rule())
	if result == 0:
		for b in state.members():
			XActor.batch_begin()  # 整批加减状态（XActor.STATE_BATCH）：一名角色的战斗状态一批拿完
			for id in b.state_ids.duplicate():
				if bool(XDB.rec("States", id).get("removeAtBattleEnd", false)):
					var held: bool = b.state_ids.has(id)
					_state_remove(b, id)
					if held and XTianqiSkills.end_down(id):
						_state_add(b, DEATH_STATE)  # T908：超蓝战斗结束时才结算倒下（中途被解除不倒）
			XActor.batch_end()
	if result >= 0 and result <= 2:
		XStateEffects.run_unit(["victory", "escape", "defeat"][result], state.members(), {"random": _rule(), "variables": vars()})
	_clear_event_cursor()
	XAlienBattle.end(self, result)  # 异化 endBattle 包装：胜利补发、结算、清锁队
	XTianqiHorsemen.end(self)  # 天启四骑士：清本场的标记（疫病、识破等不带出战斗）
	XTianqiWarAlien.end(self)  # 天启篇战争线异化：清本场异化
	XTianqiFamineAlien.end(self)  # 天启篇饥荒线异化：清本场异化
	XTianqiPlagueAlien.end(self)  # 天启篇瘟疫线异化：清本场异化
	XTianqiDeathAlien.end(self)  # 天启篇死亡线异化：清本场异化
	XRiftAlien.end(self)  # 漩涡阶段异化：清本场异化与画面标记
	XTianqiRewards.end(self)  # 天启篇奖励：清遗物的本场记录
	XXmasTrial.battle_end(self)  # T799 圣诞树根／树顶：留本场上下文给原地再战结算
	XXmasTreeBattle.end(self)  # T799 噬冬古树：放下所有人、清本场挂树账
	XXmasGearBattle.end_battle(self)  # T802 接 F 挂点 7：清挂灯、姜饼人等本场账
	XXmasMountBattle.end_battle(self)  # T802 圣诞G：清本场坐骑账
	XXmasStockingBattle.end_battle(self)  # T802 圣诞G：清平安夜账、摘先手标记
	XTianqiQiyinRule.end(self, result)  # 七印祭坛：清本场规则；31～35 层野外打赢掉印钥
	XTianqiBreaker.finish(self)  # T773 破印兵器：清本场数据
	XTianqiAbyssWeapons.finish(self)  # T931 深渊新武器：清本场数据
	XTianqiQiling.finish(self)  # 法宝浸染器灵（T599）：记账、清本场数据
	XTianqiQiyinEffects.finish(self)  # 天启篇七印装备：清本场数据
	XTianqiAffixBattle.finish(self)  # 天启篇词条：清本场数据
	XTianqiSuitFixed.finish(self)  # T721：清 #24 饮魔行动帧
	XTianqiWeakAffix.finish(self)  # 天启篇弱者专属词条：库存、格数、标签全清
	XTianqiTrumpet.finish(self)  # 天启篇号卷：清本场数据
	XFestRing.finish(self)  # 冠军戒指「一穿四」：层数清零
	XTianqiElements.finish(self)  # 天启篇元素重做：清本场数据
	XTianqiRunewordSigs.finish(self)  # T680（2L～2O 符文之语招牌）：清本场数据
	XTianqiOrbSets.finish(self)  # T764（宝珠十套共鸣）：清本场数据
	XTianqiSuits.finish(self)  # T778（2D 招牌套）：清本场运行态（冰冷击杀层数等清零）
	XTianqiSkills.finish(self)  # 天启篇技能重构：清牛马之魂反击后加成等本场标记
	XTianqiXinmoTraits.end(self)  # 天启篇心魔特点（T318）：清本场状态
	XZhenqi.on_battle_end()  # 瓶颈之战输了／逃了：未能突破（胜利已在 grant 结算）
	XYomiJingliu.end_battle()  # 黄泉 endBattle 包装：残梦清零
	XLiuying.end_battle(self)  # 流萤 endBattle 包装：去掉形态、免疫、免死，清本场字段
	XSukuna.end_battle(self)  # 宿傩 endBattle 包装：清战斗数据与领域、适应、觉醒状态
	XTianqiUnlock.end_battle(self, result)  # 启封角色解锁（T922）：记结果和回合数
	XGojo.end_battle(self)  # 天启篇五条悟：清苍印赫印、领域
	XRimuru.end_battle()  # 西游档利姆露：清出手快照（T708）
	XTianqiReid.end_battle(self)  # 天启篇轮回者·里德（T915）
	XTianqiFukong.end_battle(self)  # 天启篇芙空／咩咩子（T647）：清战斗内临时数据与下回合最先出手标记
	var hs := heartsteel_hangup
	XHubris.end_battle(self, 1 if hs else result)  # 狂妄 endBattle 包装（在心钢外层）：胜利存盛名，清扬名（叠钢战不写盛名）
	XHeartsteel.end_battle(result)  # 心钢 endBattle 包装：胜利存层数
	if hs and result == 0 and XHeartsteel.last_committed_gain > 0:
		XHangUp.add_heartsteel_session_stacks(state, XHeartsteel.last_committed_gain, heartsteel_session_id)
	XYunshang.end_battle(self, 1 if hs else result)  # 云裳 endBattle 包装：不朽天丝，结清赊账、结束衣魂，清战斗数据、御风、余辉、符针（叠钢战不发不朽天丝）
	XBlackFlash.end_battle(self)  # 黑闪 endBattle 包装
	XToji.end_battle(self)  # 甚尔 endBattle 包装：清形态
	XMira.end_battle(state)  # 米拉 endBattle 包装：删黑龙形态等状态，清代价与劫火
	XGarou.clear_battle()  # 饿狼 endBattle 包装：清进化、解析、琦玉
	XRaven.end_battle(state)  # 渡鸦 endBattle 包装：清神话形态
	XShieldLedger.end_battle()  # 护盾账本 endBattle 包装（finally）：清空
	XXuanBattle.end_battle(state)  # 璇 endBattle 包装（finally）：清标记与本场数据
	XBinding.end_battle(self)  # 绑定 endBattle 包装（finally）：清数据与形态状态
	XTusu.clear(state, self)  # 屠苏 endBattle 包装（finally）：清全队持武／锁定／和鸣状态与本场数据
	# Game_Unit.onBattleEnd 先退出战斗，再对全队（含后备）调用 onBattleEnd。
	# ShieldSystem Scene_Battle.terminate：全队与敌群护盾清零
	for e in enemies:
		e.shield = 0.0
		e.param_cache_end()
	_record_last_troop()
	for b in state.members():
		b.runtime_result = XResourceContext.empty_result()  # Game_Battler.onBattleEnd 首句 clearResult，再 removeBattleStates
		b.shield = 0.0
		b.immortal = false
		b.guarding = false
		b.buffs.fill(0)
		b.buff_turns.fill(0)
		# T681（3C 道法灵台）：在清 TP 前按比例结转带入下一场（西游档／关开关无操作）
		XTianqiBrandRealm.save_lingtai_tp(self, b)
		XTianqiSuits.save_ancient_tp(self, b)  # T778（#182 古代遗迹 2 件）：战后清 TP 前保留 50% 当前能量（上限 50）带入下一场
		# MV Game_Battler.onBattleEnd：clearTp（保留 TP 时不清）
		if not b.is_preserve_tp():
			b.tp = 0.0
		b.end_battle_cooldowns()
		XActor.batch_begin()
		for id in b.state_ids.duplicate():
			if bool(XDB.rec("States", id).get("removeAtBattleEnd", false)):
				var held: bool = b.state_ids.has(id)
				_state_remove(b, id)
				if held and XTianqiSkills.end_down(id):
					_state_add(b, DEATH_STATE)  # T908：超蓝战斗结束时才结算倒下（中途被解除不倒）
		b.refresh_passive()
		XActor.batch_end()
		b.hp = minf(b.hp, b.mhp)
		b.mp = minf(b.mp, b.mmp)
	# 原 endBattle 之后：利维坦锻造包装掷心之钢、再掷锻造锤（Map176 来源 108／165、570～575、20%），狂妄包装再掷狂妄（各 10%，不朽未知存在 454／455 胜利、每场一次）
	if not hs:
		_phase("end|heartsteel")  # 天启篇钉住的本场：心之钢、锻造锤、狂妄各掷各的结算子流
		XHeartsteel.clear_reward(self, result)
		_phase("end|forge")
		XGrowthForge.award_core(self, result)
		_phase("end|hubris")
		XHubris.clear_reward(self, result)
	_phase("")
	XHonghuang.battle_ended(1 if hs else result)  # 洪荒 endBattle 包装：记胜负（叠钢战不触发权能掉落）
	XAbyssMerchant.battle_ended(1 if hs else result)  # 深渊商人 endBattle 包装：记胜负（叠钢战不记战利品点）
	XDemonCrown.finish(state, 1 if hs else result)  # 魔冠 endBattle 包装（最外层，原 endBattle 之后）：胜利成长、掉落，遭遇序号＋1（叠钢战不涨成长不掉落）
	XWeakChallenge.after_end(state, weak_award)  # 弱者挑战：五名弱者通关混沌鸿蒙老祖 → 本局／全局标记、全员 10357、成就 142
