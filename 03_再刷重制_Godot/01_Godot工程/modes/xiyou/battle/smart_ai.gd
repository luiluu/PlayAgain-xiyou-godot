class_name XSmartAI
extends RefCounted
## Codex_SmartBattleAI（设置「智能战斗AI（自动战斗）」，默认开）：自动战斗时按收益/代价给每个可用技能与药品打分，选最高分。
## 照正式 v0.18 源码移植通用部分（choose → chooseScored → scoreCandidate），对照探针 mv_oracle/smart_ai_probe.cjs。
## - 候选：已会的技能（scope>0、无 <Hide in Battle>、能用；带公共事件效果的只有附在伤害技能上的「纯能力成长」事件可用；O-627 可另放复活技，见 o_revive_ce，默认关）＋普通攻击，
##   再加持有的消耗品里含效果 11/12/22/34 的。
## - 伤害估算 safeDamage：只算受限的算式（a/b 的能力值、hpRate、状态、熟练度、变量、Math 函数之外的写法一律 0），
##   × 属性有效度 × pdr/mdr × 段数（YEP 行动序列里 ACTION EFFECT 条数，转换器预算为 yepEffects；攻击另加追加次数）
##   × 熟练度（默认每级 +10%）× 被动全局增伤 globalHarmRi（伤害类型 1）× 引入角色平衡（141～166 号 ×0.01）；
##   期望值再 × 命中（XBattleLogic.item_hit：必中被动、YEP_HitAccuracy 公式）×（1−闪避）×（1＋暴击率×0.5）。
## - 分数：伤害效用（威胁度 ×(11000×伤害/剩余HP ＋ 能击杀 7000 ＋ 4000×伤害/本回合最大伤害)）、治疗/复活/回蓝/TP 急需度、
##   增减益与状态收益（长战才计满）、代价倍率（药 0.65；技能按 MP/TP 消耗比例），全体取合计、单体取最佳目标、随机按期望段数。
## - 护盾（ShieldSystem）：剩余 HP 与急需度按 HP＋护盾算；对友方的加盾技能按 shieldEstimate 加分（缺口＝生命上限 80%−现有护盾）。
##   重制版没有 YEP 吸收屏障；shieldPoints 只算原生护盾（天启篇档 o_tianqi_smart_ai 开时再加来源护盾账本 XShieldLedger）。
## - 角色档案 profile（v0.28 registerProfile，只读）：段数 hits 代替行动序列段数、倍率 multiplier、穿透 pierce（防御率＋穿透×(1−防御率)）、
##   单体技能的溅射 splash（其余敌人按期望伤害×溅射算伤害效用）、铺垫 followupSkill／setupActions（付完本技能代价后
##   用后续技能打分〔noSetup，不再铺垫〕，取 max(本分, (本分＋后续)÷(铺垫次数＋1)×0.92×(急需时 0.6))）。
##   另有领域类的 ongoingSkill／ongoingRounds（不在 noSetup 里时，对每个敌人加「后续技能期望伤害×回合数×0.8」的伤害效用，乘代价之前）、
##   holdInLongFight（长战且不急需时 0 分）、铺垫后的角色视图 futureActor（重制写 future：没给 followupSkill 时在视图上
##   把会的伤害技能逐个按 noSetup 打分取最高）、duration（铺垫后受益的行动数 span：max(本分, (本分＋后续×span)÷(铺垫次数＋span)×0.92×急需 0.6)）。
##   登记顺序同原版：插件自带的那条（XSmartAIProfiles：黄泉、流萤、宿傩、渡鸦、米拉）、甚尔（XToji.ai_profile；估伤 10216～10219 走
##   XToji.ai_damage）、云裳。O-131 o_profile_hits 见下；XSmartAIProfiles 另有两个开关。
## - 奈叶小魔炮（5692 只开六选一公共事件，自动战斗不能用）：会 5692 且能用时，候选里的 5703～5709 换成六档魔炮（不必学会、各自能用），
##   估伤按付费后的 MP 算公式、再 ×max(1, ⌊付前 MP×比例/2000⌋)（伤害后多段，见 XNanoha）。参照 nanoha3_probe ai.*。
## - 角色的受控估算、boosts、暴击增量（米拉、渡鸦、黄泉、宿傩）：见 XSmartAIProfiles。镜流 10187～10193、饿狼 10250～10263 的受控估算西游档已移植（见 XSmartAIProfiles）；天启篇重构后它们的公式改成 XTianqiSkills.formula，走下面 o_tianqi_smart_ai 的模块公式分支。
## - 异化行动道具投影（祸祝、恶愿、逆祷，XAlienBattle.project）：见 o_projection。
## - 敌我共用的只读估值零件（范围判断、状态判断、威胁度、增减益、急需度、代价、XDamage 统一预览）在 XBattleEval（T282）；
##   本类是我方策略壳：角色档案、背包、异化投影、魔炮、铺垫、长战判定、挂机表都在这里。天启篇开 o_tianqi_preview_damage 时估伤走 XBattleEval。

const MASTERY_NOTE := "<Custom Damage Mastery Formula:\\s*value\\s*\\*\\s*\\(1\\s*\\+\\s*level\\s*\\*\\s*([\\d.]+)\\)\\s*>"
static var _mastery_re := RegEx.create_from_string("(?i)" + MASTERY_NOTE)  # 热循环里每招都查：预编译（T281 核查 P3-3）
static var _cooldown_re := RegEx.create_from_string("(?i)<Cooldown:\\s*(\\d+)>")
## O-623（T281，优化登记）：天启篇智能 AI 止血。天启篇存档（XTianqiSkills.cards_on）里：① 重构技的模块公式（XTianqiSkills／五条悟 XGojo）参与估伤、估治疗，
## 原来被 formula_safe 一刀切成 0；② 带公共事件的伤害／治疗技（和白名单入口技命运之手 6861）进候选，原来 legal 全禁；
## ③ 护盾量算来源护盾账本、重构护盾技（skill_rework shield.pct）估盾；④ 141～166 号不再 ×0.01、熟练度读天启篇的每级 +3%。
## true＝天启篇走新分支；false＝回到原样。西游档（非天启篇存档）永远不进新分支
static var o_tianqi_smart_ai := true
## O-624（T282，优化登记）：天启篇统一预览估伤。o_tianqi_smart_ai 开着的天启篇存档里，伤害／回复的估算不再用手抄的乘区
## （属性有效度 × pdr/mdr × 熟练度 × 全局增伤 × 档案倍率 × 去 ×6），改走正式结算同一条链 XDamage.calculate(preview)＋finish(不执行)
## （XBattleEval.hit_value）：元素牌组弱点／耐性／免疫／高阶、伤害加成总账五池与九线封顶、统一防御率、天启档位、烙印破防 ×1.3、
## 弱者词条、七印器印、防御减半一次对齐；暴击按真实暴击倍率求期望。公式本身的值仍由下面 _parts 的受控估算给（角色档案的 raw）。
## true＝走统一预览；false＝退回卡 1（T281）的手抄乘区。西游档永远不进。
## 默认开（T900；原来 11-20 因为一次选招 180ms 关着）。耗时看专项 xiyou_tianqi_smart_ai_eval 的 PERF 行；回退设 false。
## 底座 XBattleEval 不看这个开关，敌方 AI（T277）照样用统一预览
static var o_tianqi_preview_damage := true
## 纯公共事件入口、本身没有伤害的技能：天启篇放行并按下面的最小估分（命运之手 6861 → 六选一的 6862～6867）
const TQ_ENTRY_SKILLS := {6861: [6862, 6863, 6864, 6865, 6866, 6867], 7481: [7471], 7482: [7471]}
## 公共事件（含 117 调用的子事件）里出现这些指令自动战斗会卡住、扣钱或离开战斗，不放行：
## 选项 102、输入数字 103、选物品 104、滚字 105、改金币 125、切图 201、战斗／商店／改名 301～303、撤退 340、菜单／存档／GameOver／标题 351～354
const TQ_CE_BLOCK := [102, 103, 104, 105, 125, 201, 301, 302, 303, 340, 351, 352, 353, 354]
## O-121（优化登记）：异化投影一律读投影估值——目标方向、范围、伤害／治疗／增益全按投影后的技能（逆祷的攻击按治疗友方，
## 治疗量照 XAlienBattle.prayer_heal 借治疗技能平分；祸祝按对敌减益与诅咒；恶愿按除自己外的友方，付不起代价记 0 分）。
## 原版 Codex_SmartBattleAI 目标方向与范围读投影（action.item()）、估值读原技能（candidate.item），逆祷的攻击近乎 0 分；
## 全 0 分时退回「普攻打 HP 最低的敌人」（setTarget 敌人序号，投影成友方单体后落到同序号的队友）。
## true＝读投影；false＝照原版混读（方向、范围读投影，估值读原技能，退回目标落到同序号队友）
static var o_projection := true
## O-131（优化登记）：档案给了段数 hits 时，原版仍再乘 action.numRepeats（普攻带追加次数），甚尔游云「5＋追加」段又乘了
## 一次（1＋追加），追加次数大于 0 时估伤翻倍（实战甚尔把目标收成一个，只打 hits 段）。true＝hits 就是总段数；false＝照原版相乘
static var o_profile_hits := true
## T644（小A 核 P2-3）：每次施放前准备 1 回合的招（XTianqiSkills prep），准备回合的估值按「2 回合打出 1 次」摊薄（整数百分比 50%）
const PREP_DILUTE := 0.5
## O-627（T331，优化登记）：自动战斗会放带公共事件的复活技。默认关（协调 11-21：Kyo 还没定西游档放不放，推荐不放；定了要放再翻开）。原版 legalCandidate 一律不放带公共事件的非伤害技，
## 次级复活术 4549、复苏之歌 622、生命赞歌 825、沉鱼萝雁 3760、妙语生花 4829、圣光救赎·圣 5782 这类在自动战斗里从来用不上。
## 现在：目标是倒下的队友（范围 9／10）、会复活（效果 22 解除战斗不能，或伤害类型生命回复）、公共事件（含 117 子事件）里没有 TQ_CE_BLOCK
## 危险指令的技能放进候选（开时西游档、天启篇都生效；天启篇不靠它，O-623 tq_ce_ok 本来就放）；只在有队友倒下时有分（recovery_utility），MP／冷却不够照旧 can_use 挡掉。
## O-628 o_revive_once（默认开，两种档都生效，不看 o_revive_ce）：同一回合同一个倒下的人只安排一次复活（note_revive／revive_planned，技能和道具都算），不全队去救同一个人：
## 在 XBattleLogic.execute 真出手（没被控跳过、没被禁用／封印／打倒）、算出实际目标之后才记，只记实际目标里倒下的我方
## （混乱打偏、挂机表单体复活只救一个时，别的倒下的人照样有人救；T331 核查 r1 P1-1／P2-1）。
## 复活技的公共事件检查比天启篇放行更严（REVIVE_CE_BLOCK，并递归 339 强制行动那招自己的公共事件；P3-1）。
## o_revive_ce：true＝放公共事件复活技；false＝照原版不进候选（默认）。o_revive_once：false＝照原版不记复活安排、谁都可以去救同一个人
static var o_revive_ce := false
static var o_revive_once := true
static var _revive_plan := {"logic": 0, "turn": -1, "targets": {}}
static var _toji_formula_re := RegEx.create_from_string("^CodexToji\\.damage\\(a,b,1021[6-9],this\\)$")
static var _heartsteel_formula_re := RegEx.create_from_string("^CodexHeartsteel\\.damage\\(a,b,this\\)$")

var logic: XBattleLogic
var actor: XActor
var context := {}
var _damage_cache := {}
var _hits_cache := {}
var _view := 0  # 铺垫后的角色视图序号（原版每个视图是新对象，伤害缓存各记各的）；0＝本人
var _views := 0
var scored := []  # 这次选招打过分的候选 [{c, r}]，攒大招（XTianqiAutoPlan）直接取用
var tp_costs := {}  # 这次选招问过的 TP 费用 {技能号: 数}，同上
var pool := []    # 这次选招看过的全部技能（放不放得了都在），同上
var _allow_items := true  # 本次选招放不放背包消耗品（_choose 记下，T703 试算下一动照用）


func _init(l: XBattleLogic, a: XActor) -> void:
	logic = l
	actor = a


## 返回 {skill, target(XBattler 或 null＝全体/随机/自动), score, candidates:[{id, item, score, target}]}；没有可选时 skill 为空
## cannon_only（choose(actor, cannonOnly)）：只在六档魔炮里挑，不看物品、不退回攻击防御，没得挑返回空
## allow_items＝false（T654）：不把背包消耗品放进候选（天启篇智能 AI 关的自动战斗攻击冷却换招用），其余照常
static func choose(l: XBattleLogic, a: XActor, cannon_only := false, allow_items := true) -> Dictionary:
	if not CHOOSE_WINDOW:
		return XSmartAI.new(l, a)._choose(cannon_only, allow_items)
	# 整段选招是只读的估算（几百次读能力值）：包进一个只读窗口（O-348 的机制），同一名角色的技能表、特性表、能力值只算一次。
	# 估算里临时改写角色的几处（付费用后的 MP、铺垫后的视图）改写前后都作废（XActor.read_touch），读到的值和逐次重算一样。
	XActor.read_begin()
	var still := preview_on()  # T900：只在启封的统一预览里记敌人的能力项，西游档照旧
	if still:
		XEnemy.still_begin()
	var ai := XSmartAI.new(l, a)
	if still:
		ai._take_warm()
	var r := ai._choose(cannon_only, allow_items)
	if still:
		XEnemy.still_end()
	XActor.read_end()
	return r


## T900（O-待定）：启封统一预览选一次招要给每个能放的招对每个敌人各走一遍正式伤害链，招多敌多时手机上会顿一下。
## 战斗界面轮到自动行动的人时先分几帧把这些估伤算好（warm_begin → 每帧 warm_step），choose 直接取用；选招过程和结果一字不变。
## 帧与帧之间有任何已知写入（XActor._write_gen 变了）或换了人、换了回合，就整份作废，choose 照旧一次算完。
## 只在 preview_on 时用，西游档不进。回退：WARM_FRAMES = false
static var WARM_FRAMES := true
## 每帧最多算多久（微秒）；单个估伤不拆，会略微超出
const WARM_BUDGET_USEC := 16000
static var _warm := {}
## 专项量数：choose 用上了几次预先算好的估伤
static var warm_hits := 0


static func warm_begin(l: XBattleLogic, a: XActor) -> bool:
	_warm = {}
	if not WARM_FRAMES or not CHOOSE_WINDOW or not preview_on() or not XConfig.smart_ai():
		return false
	_warm = {"ai": XSmartAI.new(l, a), "turn": l.turn, "gen": XActor._write_gen, "jobs": null, "at": 0}
	return true


## 不要了：把预先算的整份扔掉（T945：关了自动、离开战斗）
static func warm_drop() -> void:
	_warm = {}


## 算一帧的量；还没算完返回 true
static func warm_step() -> bool:
	if _warm.is_empty():
		return false
	var ai: XSmartAI = _warm.ai
	if _warm.gen != XActor._write_gen or _warm.turn != ai.logic.turn:
		_warm = {}
		return false
	var end := Time.get_ticks_usec() + WARM_BUDGET_USEC
	XActor.read_begin()
	XEnemy.still_begin()
	if _warm.jobs == null:
		_warm.jobs = ai._warm_jobs()
	while _warm.at < _warm.jobs.size() and Time.get_ticks_usec() < end:
		var job: Array = _warm.jobs[_warm.at]
		ai.expected_damage(ai.actor, job[0], job[1])
		_warm.at += 1
	XEnemy.still_end()
	XActor.read_end()
	_warm.gen = XActor._write_gen  # 估算自己借改 MP 也会换代；这一帧里没有别人写
	return _warm.at < _warm.jobs.size()


## 要预先算的 [目标, 招]：和 _choose 量伤害尺度那一遍同一批（少列、多列都只影响快慢，不影响结果）
func _warm_jobs() -> Array:
	var out := []
	var foes: Array = logic.alive(logic.enemies)
	for s in skill_list() + [XTianqiReid.command_attack(logic, actor)]:
		if not legal(s, false):
			continue
		var rec := valued(s, false)
		if _tq_entry(rec) or not int(rec.get("damage", {}).get("type", 0)) in [1, 5] or not for_opponent(directed(s, false)):
			continue
		for t in foes:
			out.append([t, rec])
	return out


func _take_warm() -> void:
	var w := _warm
	_warm = {}
	if w.is_empty() or w.ai.logic != logic or w.ai.actor != actor or w.turn != logic.turn or w.gen != XActor._write_gen:
		return
	_damage_cache = w.ai._damage_cache
	warm_hits += 1


## O-392：智能选招整段共用一个只读窗口（自动战斗每次轮到角色时算一遍，原来每读一项能力值各开各的窗口、
## 技能表与特性表重算几百遍，电脑上一次 0.25 秒以上、手机上一两秒，开战第一下和每次行动前都停）。
## false＝照原来每次读取各算各的。XIYOU_READ_VERIFY=1 时窗口里每次命中都重算比对（同 O-348）。
static var CHOOSE_WINDOW := true

## O-654：西游档最近离开的形态，扣切换成本后的分数须高出当前直接攻击 25% 才考虑切回。
## false 恢复原评分。只作用于智能选招，预设顺序与手动切换照常。
static var TOJI_SWITCH_HYSTERESIS := true
const TOJI_RETURN_MARGIN := 1.25

## O-667（T506，可回退开关，仅西游档生效）：西游档「治疗＋安全追击 CE」同类技能统一放行并计追击收益
## （云霄 5567／5571、小毒 5541、绯红蔷薇 5781、朵莉亚 8152／8155、刘备 73、茉蕾 108、露茜 623、小白龙 1118、
## 碧池 1170、玉兔精 3759、克莱德 4550、申公豹 4828、町甄 5525／5527／5528、金狐 7072、赤狐 7059 等）。
## 原版 Codex_SmartBattleAI.legalCandidate 一律拦截带公共事件的非伤害技，导致自动战斗永远不放这些技能。
## true＝西游档（非天启篇）对非复活的友方治疗／追击治疗技能且公共事件无危险指令、含我方 339 追击者放行，并按当前条件
## 把可触发的 339 追击收益计入评分（避开原版探针角色 1／8／9／10）；false＝退回原版（一律拦截）。
## 天启篇存档（XTianqi.active）走天启智能 AI（tq_ce_ok），本开关不介入、天启篇零改动；复活技仍归 o_revive_ce 独立控制。
static var o_xiyou_heal_ce := true
const XIYOU_HEAL_CE_EXCLUDE_ACTORS := [1, 8, 9, 10]  # 避开原版 smart_ai 对照探针队伍
## 白名单：仅允许结构／条件／加减状态／我方 339 追击与无环 117 子事件；循环（112/113/413）、跳转（118/119）、
## 改开关（121/123）、改职业（321）、传送（201）、存档（352）及任意改变量／脚本一律拒绝。
const HEAL_CE_ALLOW_CODES := [0, 108, 408, 111, 411, 412, 117, 313, 333, 339]
const HEAL_CE_COUNTER_VARS := {987: 320, 91: 320, 143: 320, 1309: 372, 1310: 372, 1311: 372}  # 已审核角色战斗计数器（毒奶增伤 / 纯真值）
static var _toaster_script_re := RegEx.create_from_string("^\\$\\.toaster\\(\\{\\s*message\\s*:\\s*'[^']*'(?:\\s*\\+\\s*\\$gameVariables\\.value\\((?:320|372)\\))?\\s*\\}\\);?$")
static var _ce43_state_re := RegEx.create_from_string("^(?:var\\s+actor[123]\\s*=\\s*\\$gameActors\\.actor\\(1[345]\\)|actor[123]\\.addState\\(708\\));?$")
static var _follow_state_re := RegEx.create_from_string("^(?:ADD_STATE|ADD STATE)[ ](\\d+(?:\\s*,\\s*\\d+)*)")


# ---- 数据判断（敌我共用的在 XBattleEval，这里转发，外部调用不变）----
static func is_item(rec: Dictionary) -> bool:
	return XBattleEval.is_item(rec)


static func scope_of(rec: Dictionary) -> int:
	return XBattleEval.scope_of(rec)


static func for_opponent(rec: Dictionary) -> bool:
	return XBattleEval.for_opponent(rec)


static func for_friend(rec: Dictionary) -> bool:
	return XBattleEval.for_friend(rec)


static func for_user(rec: Dictionary) -> bool:
	return XBattleEval.for_user(rec)


static func for_dead_friend(rec: Dictionary) -> bool:
	return XBattleEval.for_dead_friend(rec)


static func for_all(rec: Dictionary) -> bool:
	return XBattleEval.for_all(rec)


static func for_random(rec: Dictionary) -> bool:
	return XBattleEval.for_random(rec)


static func num_targets(rec: Dictionary) -> int:
	return XBattleEval.num_targets(rec)


## 天启篇档的新分支开没开（开关开＋当前是天启篇存档且角色卡开着）
static func tq_on() -> bool:
	return o_tianqi_smart_ai and XTianqiSkills.cards_on()


## 天启篇统一预览估伤开没开（tq_on 且 o_tianqi_preview_damage）
static func preview_on() -> bool:
	return o_tianqi_preview_damage and tq_on()


static func _tq_module(rec: Dictionary) -> bool:
	return XBattleEval.tq_module(rec)


static func is_boss(e: XBattler) -> bool:
	return XBattleEval.is_boss(e)


## 公共事件只含注释/改能力值时才算安全（usefulCommonEvent）
static func useful_common_event(id: int) -> bool:
	var ev := XDB.rec("CommonEvents", id)
	if ev.is_empty():
		return false
	return ev.get("list", []).all(func(c): return int(c.code) in [0, 108, 408, 317])


func can_use(rec: Dictionary) -> bool:
	return logic.can_use(actor, rec) and (is_item(rec) or XHangUpAuto.wtype_ok(actor, rec))


## actor.skills()：宿傩的 skills 包装在战斗中另滤一遍（空间斩／次元斩、领域有准备层时的神灶、没有准备层时的神灶：开不列，XSukuna.listed）
func skill_list() -> Array:
	return actor.skills().filter(func(s): return XSukuna.listed(actor, s) and XTianqiReid.listed(actor, s) and XTianqiOldSkills.listed(actor, s))


## legalCandidate
func legal(rec: Dictionary, item: bool) -> bool:
	if rec.is_empty() or scope_of(rec) == 0 or str(rec.get("note", "")).containsn("<hide in battle>") or not can_use(rec) or XNanoha.ai_skip(actor, rec):
		return false
	for e in rec.get("effects", []):
		if int(e.code) == 44:
			var dmg_type := int(rec.get("damage", {}).get("type", 0))
			if not item and tq_on() and tq_ce_ok(rec, dmg_type, int(e.dataId)):
				continue
			if not item and o_revive_ce and revives(rec) and not _ce_dangerous(int(e.dataId), {}, true):
				continue
			if not item and _xiyou_heal_ce_ok(rec, int(e.dataId)):
				continue
			if item or not dmg_type in [1, 2, 5, 6] or not useful_common_event(int(e.dataId)):
				return false
	return true


## 西游档「治疗＋安全追击 CE」放行：仅非天启篇、非原版探针角色、非复活友方技能，
## CE 通过严格白名单扫描（无循环／跳转／改开关／改职业／传送／存档／递归环，且含我方 339 追击），
## 且本技能为治疗（damage.type==3）或追击链含治疗技（如朵莉亚 8155 天籁／赤狐 7059 妖狐之舞）。
func _xiyou_heal_ce_ok(rec: Dictionary, ce_id: int) -> bool:
	if not o_xiyou_heal_ce or XTianqi.active(logic.state) or actor.actor_id in XIYOU_HEAL_CE_EXCLUDE_ACTORS:
		return false
	if not for_friend(rec) or for_dead_friend(rec):
		return false
	var info := {"has_339": false, "has_heal_339": false}
	if not _heal_ce_safe_scan(ce_id, {}, 0, info) or not bool(info.has_339):
		return false
	return int(rec.get("damage", {}).get("type", 0)) == 3 or bool(info.has_heal_339)


## 白名单式安全扫描：实时校验 CE 指令、条件类型、窄白名单计数器／提示，并严格拒绝任何递归环（path.has）或超深调用。
static func _heal_ce_safe_scan(ce_id: int, path: Dictionary, depth: int, info: Dictionary) -> bool:
	if depth > 4 or path.has(ce_id):
		return false
	var ev := XDB.rec("CommonEvents", ce_id)
	if ev.is_empty():
		return false
	var next_path := path.duplicate()
	next_path[ce_id] = true
	for c in ev.get("list", []):
		var code := int(c.code)
		var ps = c.get("parameters", [])
		if code == 111:
			if not (ps is Array) or ps.is_empty() or not (int(ps[0]) in [0, 1, 4]):
				return false
		elif code == 117:
			if not (ps is Array) or ps.is_empty() or not _heal_ce_safe_scan(int(ps[0]), next_path, depth + 1, info):
				return false
		elif code == 339:
			if not (ps is Array) or ps.size() < 3 or int(ps[0]) != 1:
				return false
			var fsk := XDB.rec("Skills", int(ps[2]))
			if fsk.is_empty():
				return false
			if scope_of(fsk) > 0:
				info.has_339 = true
				if int(fsk.get("damage", {}).get("type", 0)) == 3:
					info.has_heal_339 = true
			for fe in fsk.get("effects", []):
				if int(fe.code) == 44 and not _heal_ce_safe_scan(int(fe.dataId), next_path, depth + 1, info):
					return false
		elif code in HEAL_CE_ALLOW_CODES:
			continue
		elif code == 122:
			if not _heal_ce_var_allowed(ce_id, ps):
				return false
		elif code in [355, 655]:
			if not _heal_ce_script_allowed(ce_id, ps):
				return false
		else:
			return false
	return true


## 仅放行已核实的既有角色局部随机／战斗计数器 122，其余任意改变量一律拒绝。
static func _heal_ce_var_allowed(ce_id: int, ps) -> bool:
	if not (ps is Array):
		return false
	if ce_id == 91 and ps.size() >= 6 and int(ps[0]) == 82 and int(ps[1]) == 82 and int(ps[2]) == 0 and int(ps[3]) == 2 and int(ps[4]) == 1 and int(ps[5]) == 100:
		return true
	if HEAL_CE_COUNTER_VARS.has(ce_id) and ps.size() >= 5:
		var vid := int(HEAL_CE_COUNTER_VARS[ce_id])
		return int(ps[0]) == vid and int(ps[1]) == vid and int(ps[2]) == 1 and int(ps[3]) == 0
	return false


## 仅放行已核实的既有只读 toast 提示与 CE 43 给刘关张加状态 708，其余任意脚本一律拒绝。
static func _heal_ce_script_allowed(ce_id: int, ps) -> bool:
	if not (ps is Array) or ps.is_empty():
		return false
	var text := str(ps[0]).strip_edges()
	if ce_id in [987, 91, 143, 1309, 1310, 1311]:
		return _toaster_script_re.search(text) != null
	if ce_id == 43:
		return _ce43_state_re.search(text) != null
	return false


## 技能最后一个 44 效果的公共事件 ID（同 XBattleCommonEvent.reserve_action 单槽覆盖语义）
static func _last_ce_id(rec: Dictionary) -> int:
	var ce_id := 0
	for e in rec.get("effects", []):
		if int(e.code) == 44:
			ce_id = int(e.dataId)
	return ce_id


## 判断技能是否仅因 o_xiyou_heal_ce 放行进候选（原版 legalCandidate 会因其 44 效果拒绝）
func _is_xiyou_heal_ce_added(rec: Dictionary) -> bool:
	if not o_xiyou_heal_ce or XTianqi.active(logic.state) or actor.actor_id in XIYOU_HEAL_CE_EXCLUDE_ACTORS:
		return false
	var dmg_type := int(rec.get("damage", {}).get("type", 0))
	var added := false
	for e in rec.get("effects", []):
		if int(e.code) != 44:
			continue
		var ce_id := int(e.dataId)
		if tq_on() and tq_ce_ok(rec, dmg_type, ce_id):
			continue
		if o_revive_ce and revives(rec) and not _ce_dangerous(ce_id, {}, true):
			continue
		if dmg_type in [1, 2, 5, 6] and useful_common_event(ce_id):
			continue
		if _xiyou_heal_ce_ok(rec, ce_id):
			added = true
	return added


## 西游档「治疗＋安全追击 CE」的追击额外收益（只读，不递归铺垫）：
## 按当前战局条件静态解析 CE 里会触发的我方 339 追击技能，累加其预期打分（含 yepSeq.follow 敌方减益）。
## 有未安排复活的倒地队友时不加追击分，且将追击技能预期伤害并入 sub.damageScale 防止相对伤害分失真压过复活。
func _xiyou_heal_ce_bonus(rec: Dictionary, item: bool, ctx: Dictionary, d: Dictionary) -> float:
	if item or not o_xiyou_heal_ce or XTianqi.active(logic.state) or actor.actor_id in XIYOU_HEAL_CE_EXCLUDE_ACTORS:
		return 0.0
	if not for_friend(d) or for_dead_friend(d) or rec.has("_alienOriginal") or d.has("_alienOriginal"):
		return 0.0
	if ctx.friends.any(func(t): return t.is_dead() and not revive_planned(logic, t)):
		return 0.0
	var ce_id := _last_ce_id(rec)
	if ce_id <= 0 or not _xiyou_heal_ce_ok(rec, ce_id):
		return 0.0
	var entries := _collect_ce_339(ce_id, {}, 0)
	if entries.is_empty():
		return 0.0
	var sub := ctx.duplicate()
	sub.noSetup = true
	var follow_scale := float(ctx.get("damageScale", 0.0))
	for entry in entries:
		var caster: XActor = entry.caster
		var fsk := XDB.rec("Skills", int(entry.skill_id))
		if fsk.is_empty() or not for_opponent(fsk) or not (int(fsk.get("damage", {}).get("type", 0)) in [1, 5]):
			continue
		var ai_s: XSmartAI = self if caster == actor else XSmartAI.new(logic, caster)
		var reps := maxf(1.0, num_targets(fsk) / maxf(1.0, ctx.foes.size())) if for_random(fsk) else 1.0
		for t in ctx.foes:
			follow_scale = maxf(follow_scale, ai_s.expected_damage(caster, t, fsk) * reps)
	sub.damageScale = follow_scale
	var bonus := 0.0
	for entry in entries:
		var caster: XActor = entry.caster
		var fsk := XDB.rec("Skills", int(entry.skill_id))
		if fsk.is_empty() or scope_of(fsk) == 0:
			continue
		var ai_c: XSmartAI = self if caster == actor else XSmartAI.new(logic, caster)
		var sc := float(ai_c.score_candidate(fsk, false, sub).score) + _follow_seq_state_bonus(fsk, ctx)
		bonus += sc * float(entry.weight)
	return bonus


## 补算追击技能 yepSeq.follow 里对敌方附加的有害状态收益（如云霄 5572 的状态 1062）
func _follow_seq_state_bonus(fsk: Dictionary, ctx: Dictionary) -> float:
	if ctx.foes.is_empty() or not (fsk.get("yepSeq") is Dictionary):
		return 0.0
	var follow_cmds: Array = fsk.yepSeq.get("follow", [])
	if follow_cmds.is_empty():
		return 0.0
	var bonus := 0.0
	for entry in follow_cmds:
		if not (entry is Array) or entry.size() < 2:
			continue
		var cmd := str(entry[0]).strip_edges().to_upper()
		var m := _follow_state_re.search(cmd)
		if m == null:
			continue
		var args: Array = entry[1] if entry[1] is Array else []
		var tgt_spec := str(args[0]).strip_edges().to_upper() if not args.is_empty() else ""
		if not (tgt_spec in ["ENEMIES", "EXISTING ENEMIES", "ALIVE ENEMIES", "TROOP", "TROOPS", "OPPONENT", "OPPONENTS", "RIVALS", "FOES"]):
			continue
		for id_s in m.get_string(1).split(","):
			var st_id := int(id_s.strip_edges())
			if st_id <= 1 or not harmful_state(st_id):
				continue
			var st := XDB.rec("States", st_id)
			var val := 11000.0 if int(st.get("restriction", 0)) > 0 else 4200.0
			for t in ctx.foes:
				if not t.is_state_affected(st_id) and not t.traits_set(XBattler.TRAIT_STATE_RESIST).has(st_id) \
						and not (XBattleEval._hyper_armor(t) and XEnemy.boss_control_state(st_id)):
					var prob := minf(1.0, maxf(0.0, logic.state_rate(t, st_id)))
					bonus += val * prob * (1.0 if bool(ctx.longFight) else 0.18)
	return bonus


## 只读解析公共事件在当前战局条件下会触发的我方 339 追击指令（支持 111/411/412、122 随机变量概率、117 子事件与次级 44 追击）
func _collect_ce_339(ce_id: int, seen: Dictionary, depth: int) -> Array:
	if depth > 4 or seen.has(ce_id):
		return []
	var ev := XDB.rec("CommonEvents", ce_id)
	if ev.is_empty():
		return []
	var seen_next := seen.duplicate()
	seen_next[ce_id] = true
	var out := []
	var stack := []
	var rand_vars := {}
	for c in ev.get("list", []):
		var code := int(c.code)
		var ind := int(c.get("indent", 0))
		while not stack.is_empty() and int(stack.back().indent) > ind:
			stack.pop_back()
		var ps: Array = c.get("parameters", []) if c.get("parameters") is Array else []
		var cur_w := 1.0 if stack.is_empty() else float(stack.back().weight)
		if code == 111:
			var prob := 0.0 if cur_w <= 0.0 else _eval_ce_cond(ps, rand_vars)
			stack.append({"indent": ind, "weight": cur_w * prob, "else_weight": cur_w * (1.0 - prob)})
		elif code == 411:
			if not stack.is_empty() and int(stack.back().indent) == ind:
				var top: Dictionary = stack.back()
				top.weight = float(top.else_weight)
				top.else_weight = 0.0
		elif code == 412:
			if not stack.is_empty() and int(stack.back().indent) == ind:
				stack.pop_back()
		elif cur_w <= 0.0:
			continue
		elif code == 122 and ps.size() >= 6 and int(ps[0]) == int(ps[1]) and int(ps[2]) == 0 and int(ps[3]) == 2:
			rand_vars[int(ps[0])] = [int(ps[4]), int(ps[5])]
		elif code == 117 and not ps.is_empty():
			for sub_e in _collect_ce_339(int(ps[0]), seen_next, depth + 1):
				out.append({"caster": sub_e.caster, "skill_id": sub_e.skill_id, "weight": float(sub_e.weight) * cur_w})
		elif code == 339 and ps.size() >= 3 and int(ps[0]) == 1:
			var caster := _alive_actor_by_id(int(ps[1]))
			if caster == null:
				continue
			var sid := int(ps[2])
			out.append({"caster": caster, "skill_id": sid, "weight": cur_w})
			var fsk := XDB.rec("Skills", sid)
			var sub_ce := _last_ce_id(fsk)
			if sub_ce > 0 and _heal_ce_safe_scan(sub_ce, seen_next, depth + 1, {}):
				for sub_e in _collect_ce_339(sub_ce, seen_next, depth + 1):
					out.append({"caster": sub_e.caster, "skill_id": sub_e.skill_id, "weight": float(sub_e.weight) * cur_w})
	return out


func _alive_actor_by_id(aid: int) -> XActor:
	for a in logic.actors:
		if a is XActor and a.actor_id == aid and a.is_alive():
			return a
	return null


## 只读求值公共事件 111 条件分支：返回 0.0（假）、1.0（真）或随机变量分支的精确概率 [0, 1]
func _eval_ce_cond(p: Array, rand_vars: Dictionary) -> float:
	if p.is_empty():
		return 0.0
	match int(p[0]):
		0:
			return 1.0 if p.size() >= 3 and logic.state.switch(int(p[1])) == (int(p[2]) == 0) else 0.0
		1:
			if p.size() < 5:
				return 0.0
			var vid := int(p[1])
			var rhs := float(p[3]) if int(p[2]) == 0 else logic.state.variable(int(p[3]))
			var op := int(p[4])
			if rand_vars.has(vid):
				var rng: Array = rand_vars[vid]
				var lo := mini(int(rng[0]), int(rng[1]))
				var hi := maxi(int(rng[0]), int(rng[1]))
				var total := hi - lo + 1
				if total <= 0:
					return 0.0
				var hits := 0
				for v in range(lo, hi + 1):
					if _cmp_ce_var(float(v), rhs, op):
						hits += 1
				return float(hits) / float(total)
			return 1.0 if _cmp_ce_var(logic.state.variable(vid), rhs, op) else 0.0
		4:
			if p.size() < 3:
				return 0.0
			var aid := int(p[1])
			var target_actor: XActor = null
			for a in logic.actors:
				if a is XActor and a.actor_id == aid:
					target_actor = a
					break
			if target_actor == null:
				return 0.0
			match int(p[2]):
				0: return 1.0
				3: return 1.0 if p.size() >= 4 and target_actor.skills().any(func(k): return int(k.id) == int(p[3])) else 0.0
				4: return 1.0 if p.size() >= 4 and target_actor.has_base_equip("weapon", int(p[3])) else 0.0
				5: return 1.0 if p.size() >= 4 and target_actor.has_base_equip("armor", int(p[3])) else 0.0
				6: return 1.0 if p.size() >= 4 and target_actor.is_state_affected(int(p[3])) else 0.0
			return 0.0
	return 0.0


static func _cmp_ce_var(lhs: float, rhs: float, op: int) -> bool:
	match op:
		0: return lhs == rhs
		1: return lhs >= rhs
		2: return lhs <= rhs
		3: return lhs > rhs
		4: return lhs < rhs
		5: return lhs != rhs
	return false


## 天启篇放行的公共事件技：只放天启篇重构表里的技能（XTianqiSkills.has）和白名单入口技，且整条公共事件（递归 117）里没有危险指令。
## 重构表之外的老技能（如 345 一掷千金：扣金币、钱不够弹 101 并全队 3000 致死伤）一律照旧封
static func tq_ce_ok(rec: Dictionary, dmg_type: int, ce_id: int) -> bool:
	var id := int(rec.get("id", 0))
	if not (XTianqiSkills.has(id) or TQ_ENTRY_SKILLS.has(id)):
		return false
	if not (dmg_type in [1, 2, 3, 4, 5, 6] or TQ_ENTRY_SKILLS.has(id)):
		return false
	return not _ce_dangerous(ce_id, {})


## 复活技能／道具：目标是倒下的队友（范围 9／10），且解除战斗不能（效果 22 状态 1）或伤害类型是生命回复（同 recovery_utility 给 60000 的口径）
static func revives(rec: Dictionary) -> bool:
	if rec.is_empty() or not for_dead_friend(rec):
		return false
	return int(rec.get("damage", {}).get("type", 0)) == 3 \
		or rec.get("effects", []).any(func(e): return int(e.code) == 22 and int(e.dataId) == 1)


## 本回合已安排过复活的倒下队友（o_revive_once 关时恒假）
static func revive_planned(l: XBattleLogic, t: XBattler) -> bool:
	if not o_revive_once or int(_revive_plan.logic) != l.get_instance_id() or int(_revive_plan.turn) != l.turn:
		return false
	return (_revive_plan.targets as Dictionary).has(t.get_instance_id())


## 复活技能／道具真出手时（XBattleLogic.execute 算出实际目标之后）记下目标里倒下的我方；o_revive_once 关时不记
static func note_revive(l: XBattleLogic, a: XBattler, rec, targets: Array) -> void:
	if not o_revive_once or not a is XActor or not rec is Dictionary or not revives(rec):
		return
	if int(_revive_plan.logic) != l.get_instance_id() or int(_revive_plan.turn) != l.turn:
		_revive_plan = {"logic": l.get_instance_id(), "turn": l.turn, "targets": {}}
	for t in targets:
		if t is XActor and t.is_dead():
			_revive_plan.targets[t.get_instance_id()] = true


## 复活技放行时另加拦的指令（天启篇 tq_ce_ok 不用这份）：文字 101、增减物品／武器／防具／队员 126～129、学技能 318
const REVIVE_CE_BLOCK := [101, 126, 127, 128, 129, 318]


## strict（复活技用）：另拦 REVIVE_CE_BLOCK，并递归 339 强制行动那招的公共事件（效果 44）
static func _ce_dangerous(ce_id: int, seen: Dictionary, strict := false) -> bool:
	if seen.has(ce_id):
		return false
	seen[ce_id] = true
	var ev := XDB.rec("CommonEvents", ce_id)
	if ev.is_empty():
		return true
	for c in ev.get("list", []):
		var code := int(c.code)
		if code in TQ_CE_BLOCK or (strict and code in REVIVE_CE_BLOCK):
			return true
		if code == 117:
			var ps = c.get("parameters", [])
			if not ps is Array or ps.is_empty() or _ce_dangerous(int(ps[0]), seen, strict):
				return true
		if strict and code == 339:
			var fp = c.get("parameters", [])
			if not fp is Array or fp.size() < 3:
				return true
			for fe in XDB.rec("Skills", int(fp[2])).get("effects", []):
				if int(fe.code) == 44 and _ce_dangerous(int(fe.dataId), seen, true):
					return true
	return false


static func harmful_state(id: int) -> bool:
	return XBattleEval.harmful_state(id)


# ---- 伤害估算 ----
## Codex_SmartBattleAI 只让「安全的」算式参与估算：替换已知只读写法后只剩算术就算，否则 0
static func formula_safe(formula: String) -> bool:
	return XBattleEval.formula_safe(formula)


## 角色档案（registerProfile 依次问，第一个非空的）：插件自带的那条、甚尔、云裳。
## 自带那条对黄泉、流萤总返回对象（原版后面的就问不到）；O-316（o_profile_chain） 开时接着问，把溅射并进后面的结果
static func profile(a: XBattler, rec: Dictionary) -> Dictionary:
	var p := XSmartAIProfiles.profile(a, rec)
	if not p.is_empty() and not (XSmartAIProfiles.o_profile_chain and XSmartAIProfiles.splash_only(a)):
		return p
	var q := XToji.ai_profile(a, rec)
	if q.is_empty():
		q = XYunshang.ai_profile(a, rec)
	if p.is_empty() or q.is_empty():
		return q if p.is_empty() else p
	if not q.has("splash"):
		q.splash = p.splash
	return q


const CANNON_SKILL := 5692
## 小魔炮六档的功率（cannonPower）
const CANNON_POWER := {5703: 0.3, 5704: 0.6, 5705: 0.9, 5706: 0.3, 5708: 0.6, 5709: 0.9}


## cannonOptions：奈叶会 5692 且能用时，六档里能用的
func cannon_options() -> Array:
	if actor.actor_id != XNanoha.ACTOR or not actor.skill_ids.has(5692) or not can_use(XDB.rec("Skills", 5692)):
		return []
	return CANNON_POWER.keys().map(func(id): return XDB.rec("Skills", int(id))).filter(func(s): return not s.is_empty() and can_use(s))


## T774（奈叶进阶开场卡，仅西游档生效；R1 删去倒拨 _read_gen／_write_gen）：
## 奈叶六档小魔炮估值临时扣 MP 时不再调全局 XActor.read_touch()（避免反复炸掉 _skills_epoch／_hold_gen 重算技能 id 表），
## 改为只依靠 a.mp setter 推进 _read_gen／_write_gen 使能力值只读窗口与跨步缓存按 MP 变化正常失效（兼容 MPUP／MPLW 等依赖 MP 的被动，如 298 装备:溢满）。
## false 回退为原 read_touch。
static var NANOHA_CANNON_SOFT_TOUCH := true


func safe_damage(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	var power := float(CANNON_POWER.get(int(rec.get("id", 0)), 0.0)) if a is XActor and a.actor_id == XNanoha.ACTOR else 0.0
	# 天启篇技能重构把六档的比例费用与伤害后多段关掉（skill_rework.json fields），没有付前 MP 换段数这回事，照普通技能估
	if power <= 0.0 or not bool(rec.get("postDamageCostRepeat", false)):
		return _safe_damage(a, t, rec)
	# YEP 先付比例费用再算公式；previewCost 不留 _costmp（skill_cost 本就不写）
	var before_mp := maxf(0.0, a.mp)
	var hits := maxi(1, floori(before_mp * power / 2000.0))
	if NANOHA_CANNON_SOFT_TOUCH and (logic.state == null or not XTianqi.active(logic.state)):
		a.mp = maxf(0.0, before_mp - float(logic.skill_cost(a, rec).mp))
		var value := _safe_damage(a, t, rec)
		a.mp = before_mp
		return value * hits
	a.mp = maxf(0.0, before_mp - float(logic.skill_cost(a, rec).mp))
	XActor.read_touch()  # 临时改了 MP：只读窗口里记的值作废（CHOOSE_WINDOW）
	var value := _safe_damage(a, t, rec)
	a.mp = before_mp
	XActor.read_touch()
	return value * hits


## 公式只读预览（正式 choose 暂时把 Math.random 固定为0.5；预览不能抽走实战随机数）；天启篇重构技带五条悟茈预览标记
func _tq_preview(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	var dmg: Dictionary = rec.get("damage", {})
	var preview := rec.duplicate()
	preview.damage = dmg.duplicate()
	if dmg.get("formulaGd") is String:
		preview.damage.formulaGd = dmg.formulaGd.replace("randf()", "0.5")
	XGojo.ai_preview = tq_on() and _tq_module(rec)  # 五条悟茈：预览期读当前对数（只读）
	var value := XDamage.eval_formula(preview, a, t, eval_core().vars())  # 变量表一次选招只拼一次（选招只读，变量不变）
	XGojo.ai_preview = false
	return value


## 统一预览估值内核（我方：user＝本角色；铺垫视图的序号跟着本对象走，缓存各记各的）
var _ev: XBattleEval


func eval_core() -> XBattleEval:
	if _ev == null:
		_ev = XBattleEval.new(logic, actor, logic.actors, logic.alive(logic.enemies))
	_ev.view = _view
	return _ev


## 这招走不走统一预览（天启篇 o_tianqi_preview_damage；伤害、吸取、回复类型）
static func previewed(rec: Dictionary) -> bool:
	return preview_on() and int(rec.get("damage", {}).get("type", 0)) in [1, 2, 3, 4, 5, 6]


## 公式值（带公式自己的符号）、角色档案、段数；不安全的算式返回空（估 0）
func _parts(a: XBattler, t: XBattler, rec: Dictionary) -> Dictionary:
	var dmg: Dictionary = rec.get("damage", {})
	var tq_rec := tq_on() and _tq_module(rec)  # 天启篇重构技：公式、段数已是重构后的，不叠旧西游的受控估算、档案段数／倍率／穿透、boosts、暴击增量
	var p := {} if tq_rec else profile(a, rec)
	var value := 0.0
	var id := int(rec.get("id", 0))
	if tq_rec:
		value = _tq_preview(a, t, rec)
	elif id >= 10216 and id <= 10219 and _toji_formula_re.search(str(dmg.get("formula", ""))) != null:
		value = XToji.ai_damage(a, t, id, int(p.get("extra", 0)))  # 甚尔主技能：受控的估算函数
	elif (id == XHeartsteel.SKILL or id == XHeartsteel.LEV_SKILL) and _heartsteel_formula_re.search(str(dmg.get("formula", ""))) != null:
		value = XHeartsteel.ai_damage(a, t, id)  # 巨人吞噬：受控的估算函数
	elif XSmartAIProfiles.raw(a, t, rec) != null:
		value = float(XSmartAIProfiles.raw(a, t, rec))  # 米拉、渡鸦、黄泉、宿傩：受控的估算函数
	elif XTusu.ai_raw(a, t, rec) != null:
		value = float(XTusu.ai_raw(a, t, rec))  # CodexAIEstimators：屠苏的武装、支援、本体技能（超强者持武的武装技能 0）
	elif XLiuying.ai_raw(a, t, rec) != null:
		value = float(XLiuying.ai_raw(a, t, rec))  # CodexAIEstimators：流萤两招的公式值
	elif XYunshang.ai_raw(logic, a, t, rec) != null:
		value = float(XYunshang.ai_raw(logic, a, t, rec))  # CodexAIEstimators：云裳公式（防取 0）
	elif XRimuru.FAST_AI_PREVIEW and XRimuru.xiyou_save_on() and a is XActor and int(a.actor_id) == XRimuru.ACTOR and XRimuru.EXCLUSIVE_SKILLS.has(id):
		value = XRimuru.formula(a, rec)  # T780：利姆露 6 招直接走纯只读模块公式，免每敌深拷技能记录
	else:
		if not formula_safe(str(dmg.get("formula", "0"))):
			return {}
		value = _tq_preview(a, t, rec)
	var repeats := float(XBattleLogic.attack_repeats(a, rec, 1)) if tq_rec else float(XSmartAIProfiles.repeats(a, rec, XYunshang.repeats(a, rec, XBattleLogic.attack_repeats(a, rec, 1))))  # action.numRepeats：普攻（isAttack，看 attackSkillId）时加追加次数；云裳双针 ×2；黄泉、流萤、渡鸦的段数包装
	if tq_on():
		repeats = XTianqiAttackLine.effective(a, rec, repeats)  # T977/合批1230a：启封普通普攻（tq_rec=false）同样按攻速折尾击，免 attack_repeats 向上取整高估
	if p.has("hits") and o_profile_hits:
		repeats = float(p.hits)
	else:
		repeats *= float(p.hits) if p.has("hits") else seq_hits(a, rec)
	if tq_rec and previewed(rec):
		repeats = tq_hits(a, rec)  # 统一预览：模块钩子按实战段数折了单段（流萤 1/5、1/9，游云 ×0.2，双针 ×0.555），段数要对齐实战（T282 核查 P1-1）
	elif tq_rec and XToji.own(a) and XToji.MAIN.find(id) == 2:
		repeats = float(XToji.shihun_hits())  # T644（小o 核 P2-1）：天启篇释魂刀实战按 XToji 段数逐段打（第一条 ACTION EFFECT 打完全部段），不按序列条数
	return {"raw": value, "profile": p, "tq_rec": tq_rec, "repeats": clampf(repeats, 1, 32)}


## 天启篇重构技的实战段数（只读）：照 XBattleLogic.execute 的包装次序——普攻追加次数 → 渡鸦冥羽 → 黄泉／镜流 → 云裳双针 ×2 → 流萤
## 普攻按攻击速度折（XTianqiAttackLine.effective），再 × 行动序列 ACTION EFFECT 条数（seq_hits）；甚尔游云收成单目标、按 XToji 记的段数（5＋追加＋觉醒）。
## 不调会写状态的 begin_action（XYomiJingliu／XLiuying／XTianqiQiyinEffects.repeats 都记行动帧）；被动再释放（AgainUse）是概率，不算
func tq_hits(a: XBattler, rec: Dictionary) -> float:
	var key := "%d|%d|%f|%f|%f|%d" % [a.get_instance_id(), int(rec.get("id", 0)), a.hp, a.mp, a.tp, _view]  # T1018：一次选招里同一招要问很多遍，和估伤缓存同一套键
	if not _hits_cache.has(key):
		_hits_cache[key] = _tq_hits(a, rec)
	return _hits_cache[key]


func _tq_hits(a: XBattler, rec: Dictionary) -> float:
	rec = XRaven.project(a, rec)
	var id := int(rec.get("id", 0))
	var tp := XToji.ai_profile(a, rec)
	if tp.has("hits") and XToji.MAIN.find(id) in [0, 2]:  # T644：释魂刀同游云，按 XToji 记的段数（天启篇 2）
		return float(tp.hits)
	var has_seq := XActionSequence.has_sequence(rec)
	var base_rep := 1 if has_seq else maxi(1, int(rec.get("repeats", 1)))  # T998：对齐 XBattleLogic.execute，无序列技能读 skill.repeats（如 182 咩咩子 2/4/5/6 段）
	var n := XRaven.repeats(a, rec, XBattleLogic.attack_repeats(a, rec, base_rep))
	if XYomiJingliu._j_action(a, rec):
		n = int(XYomiJingliu.J_REPEATS[id])
	elif XYomiJingliu._yomi_action(a, rec):
		n = XYomiJingliu.repeats(a, id)
	n = XYunshang.repeats(a, rec, n)
	if XLiuying._action(a, rec):
		n = 5 + (1 if XLiuying.learned(a, XLiuying.XING_HE) else 0) if id == XLiuying.TIANHUO else 9  # 同 XLiuying.repeats 天启篇一支
	if not has_seq:
		n = XTianqiFukong.repeats(a, rec, n)
	return XTianqiAttackLine.effective(a, rec, float(maxi(1, n))) * seq_hits(a, rec)  # T863：多打的几下按比例折


## 不暴击的一次施放总伤：原招打 t，加上装备配书特效（再次释放／追放／挂状态）落在 t 身上的那份（t 是主目标）
func _safe_damage(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	var v := _core_damage(a, t, rec)
	return v + gear_add(a, t, t, rec, false) if v > 0.0 else v


## T962 返修（P2-1）：装备配书特效的估伤方案（XTianqiGearBookFx.ai_plan），一次选招里每招只取一次。西游档、没穿的恒空
var _gear_plans := {}


func _gear_plan(a: XBattler, rec: Dictionary) -> Dictionary:
	if not a is XActor or not int(rec.get("damage", {}).get("type", 0)) in [1, 5]:
		return {}
	var key := "%d|%d|%d" % [a.get_instance_id(), int(rec.get("id", 0)), _view]
	if not _gear_plans.has(key):
		_gear_plans[key] = {} if is_item(rec) else XTianqiGearBookFx.ai_plan(a, rec)
	return _gear_plans[key]


## 主目标是 main 时，这批特效落在 o 身上的伤害（原招本身不算）。expect＝false 按不暴击（对实战非暴击伤害）；true 计暴击、命中（选招用）。
## 原招原目标重放只跟着主目标（全体招由调用方逐个目标当主目标算）；追放按那一招自己的范围：全体人人有、随机按人数均摊、单体只给主目标。
## 状态按 XExtDot.expected_tick 算下一次回合末那一跳，已经挂着同一状态的不再计（不叠层）。首放引出的元素易伤、打倒后改指别人都不估
func gear_add(a: XBattler, main: XBattler, o: XBattler, rec: Dictionary, expect: bool) -> float:
	var plan := _gear_plan(a, rec)
	if plan.is_empty():
		return 0.0
	var out := 0.0
	var ticks: Array = plan.states.duplicate()
	for sub in plan.subs:
		var sr: Dictionary = sub.rec
		var share := 1.0 if is_same(o, main) else 0.0
		if not sub.same:
			if for_random(sr):
				share = num_targets(sr) / maxf(1.0, logic.alive(logic.enemies).size())
			elif for_all(sr):
				share = 1.0 if is_same(o, main) or not XTianqiSkills.splits(sr) else XTianqiSkills.sub_ratio(a, o, sr)
		if share <= 0.0:
			continue
		var force := false
		if float(sub.crit_hp) > 0.0:  # 大地祭祀：再放时看的是首放打完以后的血线
			force = (o.hp - _cast_value(a, o, rec, expect)) / maxf(1.0, o.mhp) < float(sub.crit_hp)
		out += _cast_value(a, o, sr, expect, force) * float(sub.times) * share
		for e in sr.get("effects", []):
			if int(e.code) == 21 and float(e.value1) >= 1.0 and not ticks.has(int(e.dataId)):
				ticks.append(int(e.dataId))
	for id in ticks:
		if not o.is_state_affected(int(id)):
			out += XExtDot.expected_tick(logic, a, o, int(id))
	return out


## 一招单放一次打 t 的伤害（不含再次释放／追放）
func _cast_value(a: XBattler, t: XBattler, rec: Dictionary, expect: bool, force_crit := false) -> float:
	if not previewed(rec):
		return _core_damage(a, t, rec)
	var parts := _parts(a, t, rec)
	if parts.is_empty():
		return 0.0
	var raw := maxf(0.0, float(parts.raw))
	if not expect and not force_crit:
		return eval_core().hit_value(a, t, rec, raw) * float(parts.repeats) * _temp_rate(a, rec, float(parts.repeats))
	if force_crit:
		var d := eval_core().hit_detail(a, t, rec, raw)
		return maxf(0.0, float(d.value)) * maxf(1.0, float(d.criticalIf)) * float(parts.repeats)
	return eval_core().expected_damage(a, t, rec, raw, float(parts.repeats)) * _temp_rate(a, rec, float(parts.repeats), t)


## 临时增幅的加段（风动法帽魔攻 +5%、影子兜帽暴击率 +50%）让整招变成几倍；t 给了才计暴击
func _temp_rate(a: XBattler, rec: Dictionary, repeats: float, t: XBattler = null) -> float:
	var temps: Array = _gear_plan(a, rec).get("temps", [])
	if temps.is_empty():
		return 1.0
	var p := 0.0
	var ci := 1.0
	if t != null and bool(rec.get("damage", {}).get("critical", false)):
		p = clampf(logic.item_cri(a, rec, t), 0.0, 1.0)
		ci = maxf(1.0, float(eval_core().hit_detail(a, t, rec, maxf(0.0, float(_parts(a, t, rec).get("raw", 0.0)))).criticalIf))
	var base := 1.0 - p + p * ci
	var more := 0.0
	for e in temps:
		var p2 := clampf(p + float(e.crit), 0.0, 1.0) if t != null else 0.0
		more += float(e.n) * (float(e.mult) * (1.0 - p2 + p2 * ci) - base)
	return 1.0 + more / (maxf(1.0, repeats) * base)


func _core_damage(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	var parts := _parts(a, t, rec)
	if parts.is_empty():
		return 0.0
	var dmg: Dictionary = rec.get("damage", {})
	var type := int(dmg.get("type", 0))
	var rimuru_preview := XRimuru.xiyou_save_on() and a is XActor and int(a.actor_id) == XRimuru.ACTOR and XRimuru.EXCLUSIVE_SKILLS.has(int(rec.get("id", 0)))
	if previewed(rec) or rimuru_preview:
		# 统一预览：一段的结算值（正式乘区链，不暴击）× 段数。档案的倍率、穿透和 boosts 不再叠：正式链里这些来源各自生效
		var ev := eval_core()
		if type in [3, 4]:
			return ev.heal_value(a, t, rec, float(parts.raw)) * float(parts.repeats)
		if rimuru_preview and XRimuru.FAST_AI_PREVIEW:
			return XRimuru.ai_preview_hit(ev, a, t, rec, maxf(0.0, float(parts.raw))) * float(parts.repeats)
		return ev.hit_value(a, t, rec, maxf(0.0, float(parts.raw))) * float(parts.repeats) * _temp_rate(a, rec, float(parts.repeats))
	var value := float(parts.raw)
	var p: Dictionary = parts.profile
	var tq_rec: bool = parts.tq_rec
	if type in [3, 4]:
		value = -value
	var element := int(dmg.get("elementId", 0))
	var rate := t.element_rate(element) if element > 0 else 1.0
	var defense := 1.0
	if not type in [3, 4]:
		defense = t.pdr if int(rec.get("hitType", 0)) == 1 else t.mdr if int(rec.get("hitType", 0)) == 2 else 1.0
	if float(p.get("pierce", 0.0)) > 0.0 and defense < 1.0:
		defense += float(p.pierce) * (1.0 - defense)
	var level := maxf(0.0, float(a.skillMasteryLevel(int(rec.id)))) if not is_item(rec) else 0.0
	var m := _mastery_re.search(str(rec.get("note", "")))
	var mastery := 1.0 + level * (float(m.get_string(1)) if m else 0.10)
	if tq_on() and XTianqiSkills.mastery_on() and not is_item(rec):
		var line_rate := XTianqiAttackLine.level_rate(rec, a)  # T881 普攻等级
		mastery = (line_rate if line_rate >= 0.0 else XTianqiSkillPeak.mastered(rec, a, 1.0, int(level))) * XTianqiSkillPeak.effect_mult(rec, a, {"tianqi_logic": logic, "preview": true})  # 天启篇：每级 +3%、上限 10 级；11 级以上和 13 级新效果（T884）
	var extra := float(p.get("multiplier", 1.0)) * (1.0 if tq_rec else XSmartAIProfiles.boosts(a, rec))
	if type == 1 and a is XActor:
		extra *= maxf(0.0, 1.0 + float(a.passive_cache().get("globalHarmRi", 0.0)))
	var balance := 1.0
	var aid_raw := int(a.data().get("id", 0)) if a is XActor else 0
	if not tq_on() and a is XActor and aid_raw >= 141 and aid_raw <= 166 and type in [1, 2, 5, 6]:
		var rimuru_exempt := aid_raw == XRimuru.ACTOR and (XRimuru.xiyou_save_on() or XImportedBalance.released_actor(XRimuru.ACTOR))
		if rimuru_exempt:
			balance = 1.0
		else:
			balance = XImportedBalance.outgoing_rate(a) if (FIX_IMPORTED_AI_BALANCE and not XTianqi.active(XState.current)) else 0.01
	var tq := XTianqiNoX6.dealt_scale(a, t) if type in [1, 5] else 1.0  # 天启篇去全队 ×6（O-470）：AI 估伤本来不含 ×6，目标血量缩了它也跟着缩，选目标、选招和原来一样
	return maxf(0.0, value) * rate * defense * float(parts.repeats) * _temp_rate(a, rec, float(parts.repeats)) * extra * mastery * balance * tq


## T702（A1）：西游档 141～166 估伤去掉 v0.28 的 ×0.01 残留，按原版 Codex_SmartBattleAI.js:213 改读 XImportedBalance.outgoing_rate(a)（v0.36 起为 1.0）。
## false 恢复旧 ×0.01 行为；天启篇存档（无论新 AI 开关开或关）不受影响。
static var FIX_IMPORTED_AI_BALANCE := true


## O-544（优化登记）：行动序列段数按 IF 条件算。原版 sequenceHits 本想判 `if user._skills.includes(N)`／`isStateAffected`，
## 但 YEP 把 if 行整行存成名字（"IF USER._SKILLS.INCLUDES(5702)"），name==='IF' 从不成立，条件里的 ACTION EFFECT 全算上（转换器 yepEffects 照此）。
## 奈叶星光 5710 没学魔力强化 5702 时实打 2 段、AI 按 7 段估，伤害高估三倍多，自动战斗永远选星光、不放小魔炮（玩家 11-16 报）。
## true＝只看行动者自己的条件（技能、状态、装备、能力值、队友数等，同 XActionSequence.eval_condition），条件为假的分支里的段数不算；
## 带 target 的、认不出的条件照旧全算（不知真假时两个分支都算，同原版）。false＝照原版用 yepEffects
static var o_seq_if_hits := true
var _seq_hits_cache := {}


func seq_hits(a: XBattler, rec: Dictionary) -> float:
	var all := float(rec.get("yepEffects", 1))
	if not o_seq_if_hits or not rec.get("yepSeq") is Dictionary:
		return all
	var key := "%d|%d|%d" % [a.get_instance_id(), int(rec.get("id", 0)), _view]
	if _seq_hits_cache.has(key):
		return _seq_hits_cache[key]
	var dry := XActionSequence.create(logic, a, rec, [])  # 只借条件求值，不跑序列
	var skipped := 0
	for phase in ["whole", "target"]:
		var stack := []  # {parent, truth: true/false/null(不知道), taken}
		var active := true
		for entry in rec.yepSeq.get(phase, []):
			var name := str(entry[0]).strip_edges()
			var up := name.to_upper()
			if up.begins_with("ELSE IF ") or up == "ELSE" or up.begins_with("ELSE "):
				if stack.is_empty():
					continue
				var top: Dictionary = stack.back()
				if up.begins_with("ELSE IF "):
					var t2 = _seq_truth(dry, name.substr(8))
					top.truth = null if t2 == null or top.truth == null else (t2 and not top.taken)
				else:
					top.truth = null if top.truth == null else not top.taken
				if top.truth == true:
					top.taken = true
				active = top.parent and top.truth != false
			elif up == "END" or up == "END IF":
				if not stack.is_empty():
					active = stack.pop_back().parent
			elif up.begins_with("IF "):
				var t = _seq_truth(dry, name.substr(3))
				stack.append({"parent": active, "truth": t, "taken": t == true})
				active = active and t != false
			elif up == "ACTION EFFECT" and not active:
				skipped += 1
	var v := maxf(1.0, all - float(skipped))
	_seq_hits_cache[key] = v
	return v


## 条件真假；带 target、认不出的返回 null（不知道）
func _seq_truth(dry: XActionSequence, cond: String):
	var text := cond.split("//")[0].strip_edges()
	if text.contains("target"):
		return null
	var before := dry.unknown.size()
	var v = dry.eval_condition(text)
	if dry.unknown.size() > before:
		return null
	return v == true


## T990：启封 scope=1 但在 yepSeq 有效分支里含 ACTION EFFECT enemies 的段数占比（如 64:2358 为 1.0，74:2609 为 0.5）；西游档恒 0.0
var _seq_all_cache := {}
func seq_all_ratio(a: XBattler, rec: Dictionary) -> float:
	if not tq_on() or is_item(rec) or scope_of(rec) != 1 or not rec.get("yepSeq") is Dictionary:
		return 0.0
	var key := "%d|%d|%d" % [a.get_instance_id(), int(rec.get("id", 0)), _view]
	if _seq_all_cache.has(key):
		return float(_seq_all_cache[key])
	var dry := XActionSequence.create(logic, a, rec, [])
	var total_eff := 0
	var all_eff := 0
	for phase in ["whole", "target"]:
		var stack := []
		var active := true
		for entry in rec.yepSeq.get(phase, []):
			var name := str(entry[0]).strip_edges()
			var up := name.to_upper()
			if up.begins_with("ELSE IF ") or up == "ELSE" or up.begins_with("ELSE "):
				if stack.is_empty():
					continue
				var top: Dictionary = stack.back()
				if up.begins_with("ELSE IF "):
					var t2 = _seq_truth(dry, name.substr(8))
					top.truth = null if t2 == null or top.truth == null else (t2 and not top.taken)
				else:
					top.truth = null if top.truth == null else not top.taken
				if top.truth == true:
					top.taken = true
				active = top.parent and top.truth != false
			elif up == "END" or up == "END IF":
				if not stack.is_empty():
					active = stack.pop_back().parent
			elif up.begins_with("IF "):
				var tv = _seq_truth(dry, name.substr(3))
				stack.append({"parent": active, "truth": tv, "taken": tv == true})
				active = active and tv != false
			elif up == "ACTION EFFECT" and active:
				total_eff += 1
				if entry.size() > 1 and entry[1] is Array:
					for arg in entry[1]:
						var s := str(arg).strip_edges().to_lower()
						if s == "enemies" or s == "all opponents":
							all_eff += 1
							break
	var ratio := float(all_eff) / float(total_eff) if total_eff > 0 and all_eff > 0 else 0.0
	_seq_all_cache[key] = ratio
	return ratio


static func _marks(id: int) -> bool:
	return XStateEffects.FIX_MARK_5576 and (id == 5576 or id == 5577)


## 戮仙印记让 repeats 段平均变成几倍；had＝开打前这一招之外已经先打过几段（每段都可能挂上）
func _mark_rate(t: XBattler, repeats: float, had := 0) -> float:
	if t.is_state_affected(1067):
		return XStateEffects.MARK_FACTOR
	var p := clampf(logic.state_rate(t, 1067), 0.0, 1.0)
	var acc := 0.0
	var n := maxi(1, roundi(repeats))
	for k in n:
		acc += 1.0 + (1.0 - pow(1.0 - p, float(k + had))) * (XStateEffects.MARK_FACTOR - 1.0)
	return acc / float(n)


## T1037：跟在 lead 后面打出来的 cast 对 t 的期望伤害：lead 先挂上的印记，这时候已经在了
func _led_damage(by: XBattler, t: XBattler, cast: Dictionary, lead: Dictionary) -> float:
	var v := expected_damage(by, t, cast)
	if lead.is_empty() or not _marks(int(lead.id)) or not _marks(int(cast.id)):
		return v
	var n := tq_hits(by, cast)
	return v * _mark_rate(t, n, roundi(tq_hits(by, lead))) / _mark_rate(t, n)


## T990/T998：启封多段技能首段挂状态后的后段增伤（target_state_any、101 琼霄 5576/5577 戮仙印记 1067 ×4、pushStates/effects 属性易伤如赤珠指环 797）
func _self_cond_rate(a: XBattler, t: XBattler, rec: Dictionary, repeats: float) -> float:
	if not tq_on() or is_item(rec) or t == null:
		return 1.0
	var total_mult := 1.0
	var sid_rec := int(rec.get("id", 0))
	# T998：101 琼霄 5576/5577 戮仙印记 1067 增伤（battle_logic.gd:4203：命中带 1067 目标 ×MARK_FACTOR）
	if _marks(sid_rec):
		total_mult *= _mark_rate(t, repeats)
	var add_states := {}
	for e in rec.get("effects", []):
		if int(e.get("code", 0)) == 21 and int(e.get("dataId", 0)) > 0 and float(e.get("value1", 0.0)) > 0.0:
			var sid := int(e.dataId)
			add_states[sid] = maxf(float(add_states.get(sid, 0.0)), float(e.value1))
	if a is XActor:
		for ps in (a as XActor).passive_cache().get("pushStates", []):
			var sid := int(ps.get("stateId", 0))
			var pv := float(ps.get("probability", 0.0)) / 100.0
			if sid > 0 and pv > 0.0:
				add_states[sid] = maxf(float(add_states.get(sid, 0.0)), pv)
	if add_states.is_empty():
		return total_mult
	if repeats > 1.0:
		var sp := XTianqiSkills.spec(sid_rec)
		var conds: Array = sp.get("damage", {}).get("conds", [])
		for c in conds:
			if not c is Dictionary or str(c.get("if", "")) != "target_state_any":
				continue
			var states: Array = c.get("states", [])
			if states.any(func(x): return t.state_ids.has(int(x))):
				continue
			var prob := 0.0
			for st_raw in states:
				var st := int(st_raw)
				if add_states.has(st):
					prob = maxf(prob, clampf(float(add_states[st]) * logic.state_rate(t, st), 0.0, 1.0))
			var m := float(c.get("mult", 1.0))
			if prob > 0.0 and m > 1.0:
				total_mult *= (1.0 + (repeats - 1.0) * (1.0 + prob * (m - 1.0))) / repeats
	# T998：多段／随机多段首段挂上带属性承伤倍率 >1 的状态（如 4288 赤珠指环 797 火承伤 ×1.3），后续打到同一目标的段吃该倍率
	var rand_n := num_targets(rec) if for_random(rec) else 0
	if repeats > 1.0 or rand_n > 1:
		var elems := XDamage.action_elements(rec, a)
		if not elems.is_empty():
			var n_foes := maxi(1, logic.alive(logic.enemies).size()) if rand_n > 1 else 1
			var hits_n := maxi(1, roundi(repeats)) * (rand_n if rand_n > 1 else 1)
			for st_id in add_states:
				var sid := int(st_id)
				if t.state_ids.has(sid):
					continue
				var st_rec := XDB.rec("States", sid)
				if st_rec.is_empty():
					continue
				var boost := 1.0
				for tr in st_rec.get("traits", []):
					if int(tr.get("code", 0)) == XBattler.TRAIT_ELEMENT_RATE and elems.has(int(tr.get("dataId", 0))):
						boost = maxf(boost, float(tr.get("value", 1.0)))
				if boost <= 1.0:
					continue
				var prob := clampf(float(add_states[st_id]) * logic.state_rate(t, sid), 0.0, 1.0)
				if prob <= 0.0:
					continue
				var per_hit_p := prob / float(n_foes)
				var acc := 0.0
				for k in hits_n:
					acc += 1.0 + (1.0 - pow(1.0 - per_hit_p, float(k))) * (boost - 1.0)
				total_mult *= acc / float(hits_n)
	return total_mult


## T998：启封 establish 阶段按本次 HP 伤害追加扣血的状态倍率（92 八重樱 7005→1299 额外等额一段；徐凤年 2530~2537 / 1407 hit_extra_pct）
func _establish_extra_mult(a: XBattler, rec: Dictionary) -> float:
	if not tq_on() or a == null or not int(rec.get("damage", {}).get("type", 0)) in [1, 5]:
		return 1.0
	var extra := 0.0
	for sid in a.state_ids:
		var id := int(sid)
		if id == 1299:
			extra += 1.0
		elif XTianqiSkills.HIT_EXTRA_ON:
			var st_sp: Dictionary = XTianqiSkills.data().get("states", {}).get(str(id), {})
			if st_sp.has("hit_extra_pct"):
				extra += float(st_sp.hit_extra_pct) / 100.0
	return 1.0 + extra


## T998/T1003：单个无法行动状态对自身造成的下回合起丢动回数（auto=2 扣掉当回合末的 1 回合）
static func _stun_state_turns(st_id: int, resist: Array) -> int:
	if st_id <= 1 or resist.has(st_id):
		return 0
	var st := XDB.rec("States", st_id)
	if int(st.get("restriction", 0)) < 4:
		return 0
	var auto := int(st.get("autoRemovalTiming", 0))
	var turns := int(st.get("maxTurns", 0))
	if auto == 2 and turns >= 2:
		return turns - 1
	return 0


## T998/T1003：启封技能 self_states／yepSeq 有效分支／CE 给自己挂无法行动状态（如 64:2358→234、6:164→30、153:10006/10008→10896、153:10007→10826、122/123:6039→1833），返回下回合起丢掉的行动回合数
var _self_stun_cache := {}
func _self_stun_turns(a: XBattler, rec: Dictionary) -> int:
	if not tq_on() or is_item(rec) or a == null:
		return 0
	var sid := int(rec.get("id", 0))
	var key := "%d|%d|%d" % [a.get_instance_id(), sid, _view]
	if _self_stun_cache.has(key):
		return int(_self_stun_cache[key])
	var resist := a.traits_set(XBattler.TRAIT_STATE_RESIST)
	var stun_turns := 0
	for ss in XTianqiSkills.spec(sid).get("self_states", []):
		stun_turns = maxi(stun_turns, _stun_state_turns(int(ss), resist))
	if sid == 6039:  # CE 2471 给 122/123 挂 1833 恨锁天地·己
		stun_turns = maxi(stun_turns, _stun_state_turns(1833, resist))
	if rec.get("yepSeq") is Dictionary:
		var dry := XActionSequence.create(logic, a, rec, [])
		for phase in ["whole", "target", "follow", "finish"]:
			var stack := []
			var active := true
			for entry in rec.yepSeq.get(phase, []):
				var name := str(entry[0]).strip_edges()
				var up := name.to_upper()
				if up.begins_with("ELSE IF ") or up == "ELSE" or up.begins_with("ELSE "):
					if stack.is_empty():
						continue
					var top: Dictionary = stack.back()
					if up.begins_with("ELSE IF "):
						var t2 = _seq_truth(dry, name.substr(8))
						top.truth = null if t2 == null or top.truth == null else (t2 and not top.taken)
					else:
						top.truth = null if top.truth == null else not top.taken
					if top.truth == true:
						top.taken = true
					active = top.parent and top.truth != false
				elif up == "END" or up == "END IF":
					if not stack.is_empty():
						active = stack.pop_back().parent
				elif up.begins_with("IF "):
					var tv = _seq_truth(dry, name.substr(3))
					stack.append({"parent": active, "truth": tv, "taken": tv == true})
					active = active and tv != false
				elif active:
					var m := _follow_state_re.search(up)
					if m != null and entry.size() > 1 and entry[1] is Array and not entry[1].is_empty() and str(entry[1][0]).strip_edges().to_upper() == "USER":
						for id_s in m.get_string(1).split(","):
							stun_turns = maxi(stun_turns, _stun_state_turns(int(id_s.strip_edges()), resist))
	_self_stun_cache[key] = stun_turns
	return stun_turns


## T990：启封刘备 543 三英合击（CE 92：在场存活的刘备 634／关羽 633／张飞 632 各出一击）
const TQ_TRIO_543 := [[13, 634], [14, 633], [15, 632]]


func expected_damage(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	var key := "%s|%d|%d|%f|%f|%f|%f|%d" % [str(a.get_instance_id()), t.get_instance_id(), int(rec.id), a.hp, a.mp, t.hp, a.tp, _view]
	if _damage_cache.has(key):
		return _damage_cache[key]
	if tq_on() and not is_item(rec) and int(rec.get("id", 0)) == 543:
		var trio_sum := 0.0
		for pair in TQ_TRIO_543:
			var aid := int(pair[0])
			var sub_id := int(pair[1])
			var sub_rec := XDB.rec("Skills", sub_id)
			if sub_rec.is_empty():
				continue
			for m in logic.actors:
				if m.is_alive() and int(m.actor_id) == aid:
					trio_sum += expected_damage(m, t, sub_rec)
					break
		_damage_cache[key] = trio_sum
		return trio_sum
	var v := 0.0
	if previewed(rec) and not (CANNON_POWER.has(int(rec.get("id", 0))) and bool(rec.get("postDamageCostRepeat", false))):
		var parts := _parts(a, t, rec)  # 统一预览：暴击按真实暴击倍率（XDamage critical）求期望，不再用 ×(1＋暴击率×0.5)
		if not parts.is_empty():
			var reps := float(parts.repeats)
			var cat_reps := XCat.ai_hits(logic, a, t, rec)
			if cat_reps > 0.0:
				reps = cat_reps
			v = eval_core().expected_damage(a, t, rec, float(parts.raw), reps) * _temp_rate(a, rec, reps, t) * XYunshang.mountain_bank_mult(a, rec) * _self_cond_rate(a, t, rec, reps) * _establish_extra_mult(a, rec)
		if v > 0.0:
			v += gear_add(a, t, t, rec, true)
		_damage_cache[key] = v
		return v
	var damage := safe_damage(a, t, rec)
	if damage > 0.0 and react_zero(a, t, rec):
		damage = 0.0
	if damage > 0.0:
		var hit := logic.item_hit(a, rec, t) * (1.0 - logic.item_eva(a, rec, t))
		var crit := clampf(logic.item_cri(a, rec, t), 0.0, 1.0) if bool(rec.get("damage", {}).get("critical", false)) else 0.0  # 原版 action.itemCri(target)：整条包装链（甚尔、critPush、暴击下限等）
		var old := not (tq_on() and _tq_module(rec))  # 天启篇重构技：不叠旧西游米拉／渡鸦的期望倍率和暴击增量
		v = damage * (XSmartAIProfiles.expected_rate(a, rec) if old else 1.0) * hit * (1.0 + crit * (0.5 + (XSmartAIProfiles.crit_bonus(a, rec) if old else 0.0)))
	_damage_cache[key] = v
	return v


## T317：天启篇卡 1 手抄乘区不看目标身上的 React；目标挂着「这类伤害记 0」（破阵 1047／1048 按伤害类型挡、元素护盾）时这一招估 0，
## 不然二阶段破阵下自动战斗一直放被挡的招。只判「整下挡掉」（React 试算 1000 点得 0），其余 React 倍率照旧不进卡 1；
## 统一预览（previewed）本来就走正式链含 React，不经这里。西游档不进。回退：`XSmartAI.o_tianqi_react_zero = false`
static var o_tianqi_react_zero := true
func react_zero(a: XBattler, t: XBattler, rec: Dictionary) -> bool:
	if not o_tianqi_react_zero or not tq_on() or not int(rec.get("damage", {}).get("type", 0)) in [1, 5]:
		return false
	if t.effect_states("react", false).is_empty():
		return false
	return XDamage.apply_state_effects(1000.0, rec, a, t, [], "react", false) <= 0.0


# ---- 打分 ----
## T900：一次选招里同一批敌人的威胁度只算一次（每个候选、每个目标都要用；读双方三项能力值）。换视图各记各的
var _threat_cache := {}

func threat(t: XBattler, foes: Array) -> float:
	if not preview_on():
		return XBattleEval.threat_in(t, foes)
	var key := [t.get_instance_id(), _view, foes.size(), foes.map(func(f): return f.get_instance_id())]
	if not _threat_cache.has(key):
		_threat_cache[key] = XBattleEval.threat_in(t, foes)
	return _threat_cache[key]


## shieldPoints：原生护盾（没有吸收屏障与来源护盾账本）
static func shield_points(t: XBattler) -> float:
	return XBattleEval.shield_points(t, tq_on())  # 天启篇：来源护盾账本（谷雨、屠苏、璇等）也是血


## shieldEstimate：公式整条是「b／target.addShield(式子); 0」（对自己时也认 a／user）且式子只含能力值与 Math 函数时，
## 按本次行动预演（不写入）得到的护盾增量，已含受益者护盾加成；其余 0。
static var _shield_formula_re := RegEx.create_from_string("^(?:b|target)\\.addShield\\((.+)\\)\\s*;\\s*0\\s*$")
static var _self_shield_re := RegEx.create_from_string("^(?:a|user)\\.addShield\\((.+)\\)\\s*;\\s*0\\s*$")
static var _shield_reads_re := RegEx.create_from_string("(?:a|b|user|target)\\.(?:mhp|mmp|hp|mp|atk|def|mat|mdf|agi|luk|level)\\b")
static var _shield_math_re := RegEx.create_from_string("Math\\.(?:floor|ceil|round|max|min|abs|pow|sqrt)\\b")
static var _shield_plain_re := RegEx.create_from_string("^[\\d\\s.+*/()%\\-,]+$")
func shield_estimate(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	var tq := tq_shield(a, t, rec)  # 天启篇重构护盾技先认（T281 核查 P3-1：旧 addShield 正则先命中时会盖掉重构后的盾量）
	if tq > 0.0:
		return tq
	var formula := str(rec.get("damage", {}).get("formula", ""))
	var m := _shield_formula_re.search(formula)
	if m == null and a == t:
		m = _self_shield_re.search(formula)
	if m == null:
		return 0.0
	var stripped := _shield_math_re.sub(_shield_reads_re.sub(m.get_string(1), "1", true), "1", true)
	if _shield_plain_re.search(stripped) == null:
		return 0.0
	var out := XFormulaExecution.run_item(rec, a, t, eval_core().vars(), {}, false)
	if not out.get("available", false):
		return 0.0
	var gained := 0.0
	for e in out.effectJournal:
		if e.resource == "shield" and e.receiver == ("a" if a == t else "b"):
			gained += maxf(0.0, float(e.actualDelta))
	return gained


## 天启篇重构护盾技（skill_rework shield {pct, self}）：施放者生命上限 × pct，对自己时也算给自己的
func tq_shield(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	if not tq_on() or is_item(rec):
		return 0.0
	var sh: Dictionary = XTianqiSkills.spec(int(rec.get("id", 0))).get("shield", {})
	if sh.is_empty() or (bool(sh.get("self", false)) and a != t):
		return 0.0
	return floorf(float(a.mhp) * float(sh.get("pct", 0.0)) * XTianqiSkillPeak.shield_mult(a, int(rec.id)))


static func _tq_entry(rec: Dictionary) -> bool:
	return tq_on() and TQ_ENTRY_SKILLS.has(int(rec.get("id", 0)))


## 入口技自己没有伤害：取它登记的各个落点技能对这个目标的期望伤害平均
func tq_entry_damage(t: XBattler, rec: Dictionary) -> float:
	var ids: Array = TQ_ENTRY_SKILLS.get(int(rec.get("id", 0)), [])
	var sum := 0.0
	for id in ids:
		var sub := XDB.rec("Skills", int(id))
		if not sub.is_empty():
			sum += expected_damage(actor, t, sub)
	return sum / maxf(1.0, float(ids.size()))


func damage_utility(t: XBattler, damage: float, foes: Array, ctx := {}) -> float:
	var hp := maxf(1.0, t.hp + shield_points(t))
	var effective := minf(hp, maxf(0.0, damage))
	if effective <= 0.0:
		return 0.0
	var relative := 4000.0 * effective / float(ctx.damageScale) if float(ctx.get("damageScale", 0.0)) > 0.0 else 0.0
	if ctx.get("prepTurn", false):  # T644/T990：准备回合本回合不出伤：不吃斩杀加分，启封保留相对伤害分再按 2 回合摊薄（防高血首领下估 0）
		return threat(t, foes) * (11000.0 * effective / hp + (relative if tq_on() else 0.0)) * PREP_DILUTE
	return threat(t, foes) * (11000.0 * effective / hp + (7000.0 if damage >= hp else 0.0) + relative)


func healing_amount(t: XBattler, rec: Dictionary, item: bool, mp: bool) -> float:
	var type := 4 if mp else 3
	var mx := t.mmp if mp else t.mhp
	var amount := safe_damage(actor, t, rec) * _rec_factor(t, rec) if int(rec.get("damage", {}).get("type", 0)) == type else 0.0
	if not mp and XAlienBattle._mode(rec) == "prayer":
		var healer := XAlienBattle.prayer_healer(logic, actor, rec)
		amount = safe_damage(actor, t, healer) * _rec_factor(t, healer) / float(prayer_targets(rec))
	for e in rec.get("effects", []):
		if int(e.code) == (12 if mp else 11):
			var base := mx * float(e.value1) + float(e.value2)
			if not mp and base > 0.0 and amount <= 0.0:
				base += XTianqiCombat.flat_heal(rec, actor, logic.state)  # T1034：同 _apply_effect，一招只加一次
			amount += base * maxf(0.0, t.rec) * (maxf(0.0, actor.pha) if item else 1.0)
	return maxf(0.0, amount)


## 受益者回复效果率：统一预览的回复值已含（XDamage._healing 乘 b.rec），不再乘
static func _rec_factor(t: XBattler, rec: Dictionary) -> float:
	return 1.0 if previewed(rec) else maxf(0.0, t.rec)


## dir：目标方向读的技能（原版 action.item()，即投影），缺省同 rec
func recovery_utility(t: XBattler, rec: Dictionary, item: bool, dir := {}) -> float:
	if for_dead_friend(rec if dir.is_empty() else dir) and t.is_dead():
		var revives: bool = rec.get("effects", []).any(func(e): return int(e.code) == 22 and int(e.dataId) == 1)
		return 60000.0 if revives or int(rec.get("damage", {}).get("type", 0)) == 3 else 0.0
	if t.is_dead():
		return 0.0
	var tp := 0.0
	for e in rec.get("effects", []):
		if int(e.code) == 13:
			tp += float(e.value1)
	return eval_core().recovery_score(t, healing_amount(t, rec, item, false), healing_amount(t, rec, item, true), tp, tq_on())


func benefit(t: XBattler, rec: Dictionary, ctx: Dictionary, dir := {}, debuff_rate := 1.0) -> float:
	return eval_core().benefit(t, rec, bool(ctx.longFight), for_opponent(rec if dir.is_empty() else dir), for_friend(rec if dir.is_empty() else dir), debuff_rate)


## T902：手里有大招能放时，这一招附带减益的分乘几（XBattleEval.debuff_ready_rate）。比的是打到全体敌人身上的总伤：群攻不会因为每个人吃得少就被当成小招
func debuff_rate_of(rec: Dictionary, ctx: Dictionary, dir := {}) -> float:
	if not bool(ctx.get("bigReady", false)) or XBattleEval.is_item(rec) or not int(rec.get("damage", {}).get("type", 0)) in [1, 5]:
		return 1.0
	return eval_core().debuff_ready_rate(rec, float(logic.skill_cost(actor, rec).tp), total_damage(rec, ctx.foes, dir), maxf(float(ctx.damageScale), float(ctx.get("totalScale", 0.0))))


## 这一招打到全体敌人身上的期望总伤：单体取最高的目标；随机几段按段数；全体合计，分主副的挑一位吃主伤
## 单体招以 main 为主目标时，装备特效打到别人身上的合计（锋芒、猛击之伤、全体巨剑术、风魔炮随机两次）
func gear_spill(main: XBattler, rec: Dictionary, foes: Array) -> float:
	if _gear_plan(actor, rec).is_empty():
		return 0.0
	return foes.reduce(func(acc, o): return acc + (0.0 if is_same(o, main) else gear_add(actor, main, o, rec, true)), 0.0)


## T990：启封镜流 10190 碎月穿霜主目标带月隙 2629 时，对其余活敌的扩散比例（同 yomi_jingliu.gd:191-192）
func _jingliu_gap_splash(a: XBattler, t: XBattler, rec: Dictionary) -> float:
	if not tq_on() or is_item(rec) or not XTianqiBase.TUNE_T935:
		return 0.0
	if int(rec.get("id", 0)) == 10190 and XYomiJingliu._j_action(a, rec) and t != null and t.state_ids.has(XYomiJingliu.J_GAP):
		return 0.5
	return 0.0


## T998（P2-1）：启封镜流 10192 寒川映月主目标 7 段后对全体活敌（含主目标）各追一段 2.0 系数（同 yomi_jingliu.gd:193-194, 647-652）
func _jingliu_all_ratio(a: XBattler, rec: Dictionary) -> float:
	if not tq_on() or is_item(rec):
		return 0.0
	if int(rec.get("id", 0)) == 10192 and XYomiJingliu._j_action(a, rec):
		var per := float(XTianqiSkills.spec(10192).get("damage", {}).get("coef", 1.0))
		return (2.0 / maxf(0.01, per)) / maxf(1.0, tq_hits(a, rec))
	return 0.0


## T998：派生技能单段只读预览（不写入 _hit_cache，避免不同 ignore/coef 串缓存）
func _preview_raw_hit(sub_rec: Dictionary, o: XBattler, raw: float) -> float:
	var opt := {"critical": false, "vars": eval_core().vars(), "rawValue": maxf(0.0, raw), "battleRound": maxi(1, logic.turn), "tianqi_logic": logic}
	var detail := XDamage.preview_detail(sub_rec, actor, o, opt)
	var normal := float(detail.value)
	if not is_finite(normal) or normal <= 0.0:
		return 0.0
	var p := clampf(logic.item_cri(actor, sub_rec, o), 0.0, 1.0) if bool(sub_rec.get("damage", {}).get("critical", false)) else 0.0
	var hit := logic.item_hit(actor, sub_rec, o) * (1.0 - logic.item_eva(actor, sub_rec, o))
	return normal * (1.0 - p + p * maxf(1.0, float(detail.criticalIf))) * hit * _establish_extra_mult(actor, sub_rec)


## T998/T1003：启封 skill_rework.json follow 链（如 47 酒剑仙 1200→1205→1206）与 182 咩咩子收尾派生的目标级追加伤害
## 一次选招里按「招＋主目标（＋活敌集合＋视图）」缓存（返回只读字典，调用方不可写入）
var _in_extra_est := false
var _tq_extra_cache := {}
var _tq_follow_cache := {}
func _tq_extra_per_foe(rec: Dictionary, main: XBattler, foes: Array) -> Dictionary:
	var out := {}
	if not tq_on() or is_item(rec) or _in_extra_est or foes.is_empty() or not (actor is XActor):
		return out
	var sid := int(rec.get("id", 0))
	var aid_iid := actor.get_instance_id()
	var mid := main.get_instance_id() if main != null else 0
	var fkey := ""
	for f in foes:
		fkey += ",%d" % f.get_instance_id()
	var key := "%d|%d|%d|%d|%s" % [aid_iid, sid, mid, _view, fkey]
	if _tq_extra_cache.has(key):
		return _tq_extra_cache[key]
	_in_extra_est = true
	if XTianqiMiemiezi.own(actor):
		var mm_add := XTianqiMiemiezi.ai_derived(logic, actor, rec, main, foes, Callable(self, "_preview_raw_hit"))
		for o in mm_add:
			out[o] = float(out.get(o, 0.0)) + float(mm_add[o])
	if int(rec.get("damage", {}).get("type", 0)) in [1, 5]:  # T1018：至尊宝真火印记，火焰招打中带印记的目标必追一次横扫千军（原来没算，真火连击被估低一半）
		for f in (foes if for_all(directed(rec, false)) else [main]):
			var chaser = XZhenhuo.chase_owner(logic, actor, rec, f)
			if chaser != null:
				out[f] = float(out.get(f, 0.0)) + expected_damage(chaser, f, XDB.rec("Skills", XZhenhuo.CHASE)) * XZhenhuo.scale_of(chaser)
	for x in XTianqiRelicFx.ai_casts(logic, actor, rec, main, foes, func(r): return tq_hits(actor, r)):  # T1037：专属法宝带出来的追加（自己的、队友跟着补的）
		_accum_follow_cast(out, x.cast, x.main, foes, x.weight, x.get("all", false), x.by, rec)
	var xtqs = logic.get_meta("xtqs", {})
	var follow_used := xtqs is Dictionary and int(xtqs.get("used", {}).get(actor, -1)) == int(logic.turn)
	if not follow_used and int(rec.get("damage", {}).get("type", 0)) in [1, 5]:
		var fckey := "%d|%d|%d" % [aid_iid, sid, _view]
		var cands: Array
		if _tq_follow_cache.has(fckey):
			cands = _tq_follow_cache[fckey]
		else:
			cands = XTianqiSkills._follow_of(actor, rec)
			cands = XTianqiWeakB1B.drop_follow(logic, actor, rec, XTianqiWeakStock.mask(logic, actor, cands))
			cands = XTianqiWeakB3B.follow(logic, actor, rec, cands)
			cands = XTianqiWeakB5A.follow(logic, actor, rec, cands)
			cands = cands.filter(func(c): return not XTianqiWeakC2B.drops_follow(logic, actor, c[0]))
			_tq_follow_cache[fckey] = cands
		var rem := 1.0
		for c in cands:
			var rate := clampf(float(c[1]), 0.0, 1.0)
			var prob := rem * rate
			rem *= (1.0 - rate)
			if prob <= 0.0 or (c.size() > 5 and c[5]):  # T1029：打倒了才追的不算进预计伤害
				continue
			var cast: Dictionary = XTianqiWeakB2A.follow_form(logic, actor, c[0])
			var scale := float(c[2])
			_accum_follow_cast(out, cast, main, foes, prob * scale)
			for cid in (c[4] if c.size() > 4 else []):
				var link := XDB.rec("Skills", int(cid))
				if not link.is_empty():
					_accum_follow_cast(out, link, main, foes, prob * scale, true)
			var then: Dictionary = c[3] if c.size() > 3 and c[3] is Dictionary else {}
			if not then.is_empty() and not bool(then.get("on_kill", false)) and (not then.has("need_skill") or XTianqiSkills.owns(actor, then.need_skill)):
				var t_rate := clampf(float(then.get("rate", 0.0)), 0.0, 1.0)
				var nxt := XDB.rec("Skills", int(then.get("cast", 0)))
				if t_rate > 0.0 and not nxt.is_empty():
					_accum_follow_cast(out, nxt, main, foes, prob * t_rate)
	_in_extra_est = false
	_tq_extra_cache[key] = out
	return out


func _accum_follow_cast(out: Dictionary, cast: Dictionary, main: XBattler, foes: Array, weight: float, force_all := false, by: XBattler = null, lead := {}) -> void:
	if cast.is_empty() or weight <= 0.0 or not int(cast.get("damage", {}).get("type", 0)) in [1, 5] or not for_opponent(cast):
		return
	by = actor if by == null else by
	var sc := 2 if force_all else scope_of(cast)
	if force_all and not lead.is_empty():
		weight *= 1.0 + seq_all_ratio(by, cast) * (foes.size() - 1)  # 对每个人各跑一遍序列，里面打全体的那一段人人都再挨一次
	if sc == 2:
		if XTianqiSkills.splits(cast):
			var best_t: XBattler = main if main != null and foes.has(main) else foes[0]
			var best_gain := -INF
			for o in foes:
				var full := _led_damage(by, o, cast, lead)
				var g := full * (1.0 - XTianqiSkills.sub_ratio(by, o, cast))
				if g > best_gain:
					best_gain = g
					best_t = o
			for o in foes:
				var ratio := 1.0 if is_same(o, best_t) else XTianqiSkills.sub_ratio(by, o, cast)
				out[o] = float(out.get(o, 0.0)) + _led_damage(by, o, cast, lead) * ratio * weight
		else:
			for o in foes:
				out[o] = float(out.get(o, 0.0)) + _led_damage(by, o, cast, lead) * weight
	elif sc in [3, 4, 5, 6]:
		var mult := float(num_targets(cast)) / float(foes.size()) * weight
		for o in foes:
			out[o] = float(out.get(o, 0.0)) + _led_damage(by, o, cast, lead) * mult
	else:
		var tgt: XBattler = main if main != null and foes.has(main) else foes[0]
		out[tgt] = float(out.get(tgt, 0.0)) + _led_damage(by, tgt, cast, lead) * weight


func total_damage(rec: Dictionary, foes: Array, dir := {}) -> float:
	var d: Dictionary = rec if dir.is_empty() else dir
	if foes.is_empty() or not for_opponent(d):
		return 0.0
	var vals := foes.map(func(t): return expected_damage(actor, t, rec))
	if for_random(d):
		var rsum := float(vals.reduce(func(x, y): return x + y, 0.0)) / foes.size() * num_targets(d)
		for ex in _tq_extra_per_foe(rec, foes[0], foes).values():
			rsum += float(ex)
		return rsum
	var seq_r := 0.0 if for_all(d) else seq_all_ratio(actor, rec)
	var j_all := _jingliu_all_ratio(actor, rec)
	if not for_all(d) and seq_r < 1.0:
		var totals := vals.duplicate()
		for i in foes.size():
			totals[i] += gear_spill(foes[i], rec, foes)
			if j_all > 0.0:
				totals[i] += float(vals[i]) * j_all
			var jsp := maxf(_jingliu_gap_splash(actor, foes[i], rec), maxf(j_all, seq_r))
			if jsp > 0.0:
				for j in foes.size():
					if j != i:
						totals[i] += float(vals[j]) * jsp
			for ex in _tq_extra_per_foe(rec, foes[i], foes).values():
				totals[i] += float(ex)
		return totals.max()
	var total := 0.0
	var gain := 0.0
	var main_best: XBattler = foes[0]
	for i in foes.size():
		var part := float(vals[i]) * (XTianqiSkills.sub_ratio(actor, foes[i], rec) if XTianqiSkills.splits(rec) else 1.0)
		total += part
		if float(vals[i]) - part > gain:
			gain = float(vals[i]) - part
			main_best = foes[i]
	var out_sum := total + gain
	for ex in _tq_extra_per_foe(rec, main_best, foes).values():
		out_sum += float(ex)
	return out_sum


func cost_multiplier(rec: Dictionary, item: bool) -> float:
	return 0.65 if item else eval_core().cost_multiplier(rec)


static func has_cooldown(rec: Dictionary) -> bool:
	if rec.has("_alienOriginal"):  # 逆祷投影照抄治愈的备注，冷却看原技能
		rec = XDB.rec("Skills", int(rec._alienOriginal))
	var m := _cooldown_re.search(str(rec.get("note", "")))
	return m != null and int(m.get_string(1)) > 0


## 逆祷投影治疗平分的目标数（_alienHealTargets，不含连击）：友方单体 1，原 scope 3～6 随机 n 个，其余全体存活友方
func prayer_targets(rec: Dictionary) -> int:
	var n := XAlienBattle.prayer_random_count(rec)
	if n > 0:
		return n
	return 1 if scope_of(rec) == 7 else maxi(1, logic.alive(context.friends).size())


## 目标方向读的技能：异化投影（原版 action.item()）；候选与返回的仍是原技能，execute 再投影
func directed(rec: Dictionary, item: bool) -> Dictionary:
	return rec if item else XAlienBattle.project(actor, rec)


## 估值读的技能：o_projection 开时为投影，关时照原版读原技能（candidate.item）
func valued(rec: Dictionary, item: bool) -> Dictionary:
	if not item and tq_on() and XTianqiRelicFx.AI:
		rec = logic.change_to_fixed(actor, rec)  # T1037：看血量换招的（落尘定相笑四季），按真放出去的那一招估
	return directed(rec, item) if o_projection else rec


const AID_MAX := 0.75  # 减益占分数最多认到这么多（折成这一招伤害的 3 倍）

## scoreCandidate：返回 {score, target, aid}（aid＝敌人身上的减益值这一招伤害的几倍，T1037）。rec 是估值读的技能（valued），dir 是目标方向与范围读的（directed，缺省同 rec）
func score_candidate(rec: Dictionary, item: bool, ctx: Dictionary, dir := {}) -> Dictionary:
	var d: Dictionary = rec if dir.is_empty() else dir
	if not item:  # T644（小A 核 P2-3）：天启篇每次施放前准备的招（prep）。本回合刚准备过（同回合二动）再选仍只准备：0 分；这次只会准备：按铺垫摊薄估
		var ph := XTianqiSkills.prep_phase(logic, actor, rec)
		if ph == "same":
			return {"score": 0.0, "target": null}
		if ph == "prep" and not ctx.get("prepTurn", false):
			ctx = ctx.duplicate()
			ctx.prepTurn = true
	var targets: Array = ctx.foes if for_opponent(d) else [actor] if for_user(d) else \
		ctx.friends.filter(func(t): return (t.is_dead() and not revive_planned(logic, t)) if for_dead_friend(d) else t.is_alive())
	targets = XAlienBattle.filter_targets(actor, rec, targets)  # 恶愿：除自己外
	if for_friend(d) and eval_core().big_first():
		targets = XTianqiBrand.filter_group(logic, actor, d, targets)  # T878：烙印过 55% 的队友收不到别人的全体技能（出手时同一道过滤），原来照给分，露茜满血每回合白唱
	var p := profile(actor, rec)
	if p.is_empty() and not item:
		p = tq_garou_profile(rec)
	if p.has("targetAllowed"):
		targets = targets.filter(func(t): return p.targetAllowed.call(t, ctx, self))  # 档案的目标限制（云裳敕衣点神、赠行）
	if targets.is_empty() or (XAlienBattle._mode(rec) == "wish" and not XAlienBattle.wish_affordable(actor, rec)):
		return {"score": 0.0, "target": null}
	var dmg_type := int(rec.get("damage", {}).get("type", 0))
	var splash := float(p.get("splash", 0.0))
	var seq_r := 0.0 if (item or not for_opponent(d) or for_all(d)) else seq_all_ratio(actor, rec)
	var seq_all := seq_r >= 1.0
	var rows := []
	var debuff_rate := debuff_rate_of(rec, ctx, d) if for_opponent(d) else 1.0
	for t in targets:
		var score := recovery_utility(t, rec, item, d) if for_friend(d) else 0.0
		var hit_damage := 0.0
		var hit_score := 0.0
		if for_friend(d):
			var gap := maxf(0.0, t.mhp * 0.8 - shield_points(t))
			score += 16000.0 * minf(gap, shield_estimate(actor, t, rec)) / maxf(1.0, t.mhp) * (1.0 if ctx.longFight else 0.12)
		var aid := benefit(t, rec, ctx, d, debuff_rate)
		score += aid
		var buffs := eval_core().buff_points
		if p.has("targetUtility"):
			score += float(p.targetUtility.call(t, ctx, self))  # 档案的目标收益（云裳御风、换锦、赠行、储行、敕衣点神）
		if for_opponent(d) and dmg_type in [1, 5]:
			hit_damage = expected_damage(actor, t, rec)
			var j_all := _jingliu_all_ratio(actor, rec)
			var tq_ex := {} if (for_all(d) or for_random(d) or seq_all) else _tq_extra_per_foe(rec, t, ctx.foes)
			var main_dmg := hit_damage * (1.0 + j_all) + float(tq_ex.get(t, 0.0))
			hit_score = damage_utility(t, main_dmg, ctx.foes, ctx)
			score += hit_score
			if not for_all(d) and not for_random(d) and not _gear_plan(actor, rec).is_empty():  # T962：装备特效溅到别的敌人身上的，逐个计收益
				for o in ctx.foes:
					if o != t:
						score += damage_utility(o, gear_add(actor, t, o, rec, true), ctx.foes, ctx)
			var eff_splash := maxf(splash, maxf(_jingliu_gap_splash(actor, t, rec), maxf(j_all, 0.0 if seq_all else seq_r)))
			if eff_splash > 0.0 and not for_all(d) and not seq_all:
				for o in ctx.foes:
					if o != t:
						score += damage_utility(o, expected_damage(actor, o, rec) * eff_splash, ctx.foes, ctx)
			if not tq_ex.is_empty():
				for o in ctx.foes:
					if o != t and float(tq_ex.get(o, 0.0)) > 0.0:
						score += damage_utility(o, float(tq_ex[o]), ctx.foes, ctx)
		elif for_opponent(d) and tq_on() and TQ_ENTRY_SKILLS.has(int(rec.get("id", 0))):
			hit_damage = tq_entry_damage(t, rec)  # 命运之手这类纯公共事件入口：按六选一的平均估（最小可用，卡 2 再统一）
			hit_score = damage_utility(t, hit_damage, ctx.foes, ctx)
			score += hit_score
		elif for_opponent(d) and dmg_type in [2, 6]:
			score += 4000.0 * minf(t.mp, expected_damage(actor, t, rec)) / maxf(1.0, t.mmp)
		rows.append({"target": t, "score": score, "hitDamage": hit_damage, "hitScore": hit_score, "buffs": buffs, "aid": aid})
	var best: Dictionary = rows[0]
	var total := 0.0
	for r in rows:
		if r.score > best.score:
			best = r
		total += r.score
	var prayer_n := XAlienBattle.prayer_random_count(rec)  # 逆祷原 scope 3～6：投影 scope 8，实际随机友方 n 个
	var random := for_random(d) or prayer_n > 0
	var score := 0.0 if random else total if (for_all(d) or seq_all) else float(best.score)
	if not random and for_friend(d) and eval_core().big_first():  # T878：增益分封顶，有大招／爆发能放时再打折
		var buffs := 0.0
		for r in rows:
			buffs += float(r.buffs)
		score += eval_core().buff_adjust(buffs if for_all(d) else float(best.buffs), bool(ctx.get("bigReady", false)), float(ctx.get("buffScale", 1.0)))
	var main_pick = null
	var merged_ex := false
	if not item and for_all(d) and not random and for_opponent(d) and dmg_type in [1, 5] and XTianqiSkills.splits(rec):
		# T642 天启篇全体招主副分算：上面每位都按主目标估；改成每位吃副伤、再加上「挑一位吃主伤」多出来的收益最大的那位，它就是主目标
		var gain := -INF
		total = 0.0
		for r in rows:
			var sub_score := damage_utility(r.target, float(r.hitDamage) * XTianqiSkills.sub_ratio(actor, r.target, rec), ctx.foes, ctx)
			total += float(r.score) - float(r.hitScore) + sub_score
			if float(r.hitScore) - sub_score > gain:
				gain = float(r.hitScore) - sub_score
				main_pick = r.target
		var ex_sp := _tq_extra_per_foe(rec, main_pick if main_pick != null else ctx.foes[0], ctx.foes)
		if ex_sp.is_empty():
			score = total + maxf(0.0, gain)
		else:
			# T1003（P3-2）：追击与主招先合成每敌总伤再折分，避免主招已打死的敌人追击再拿一份分
			score = 0.0
			for r in rows:
				var base_d := float(r.hitDamage) if is_same(r.target, main_pick) else float(r.hitDamage) * XTianqiSkills.sub_ratio(actor, r.target, rec)
				score += float(r.score) - float(r.hitScore) + damage_utility(r.target, base_d + float(ex_sp.get(r.target, 0.0)), ctx.foes, ctx)
		merged_ex = true
	if random:
		var weight_sum := 0.0
		for t in targets:
			weight_sum += maxf(0.0, t.tgr)
		if weight_sum <= 0.0:
			weight_sum = targets.size()
		var n := maxf(1.0, prayer_n if prayer_n > 0 else num_targets(d))
		var ex_rand := {} if (item or not for_opponent(d) or not dmg_type in [1, 5]) else _tq_extra_per_foe(rec, ctx.foes[0], ctx.foes)
		var weighted := 0.0
		for i in targets.size():
			var w := maxf(0.0, targets[i].tgr) / weight_sum
			var r: Dictionary = rows[i]
			weighted += (r.score - r.hitScore) * (1.0 - pow(1.0 - w, n))
			var tot_d := float(r.hitDamage) * n * w + float(ex_rand.get(targets[i], 0.0))
			if tot_d > 0.0:
				weighted += damage_utility(targets[i], tot_d, ctx.foes, ctx)
		score = weighted * 0.9
		merged_ex = true
	if not merged_ex and not item and for_opponent(d) and dmg_type in [1, 5] and (for_all(d) or seq_all):
		var ex_all := _tq_extra_per_foe(rec, ctx.foes[0], ctx.foes)
		if not ex_all.is_empty():
			# T1003（P3-2）：普通全体／seq_all 同样把追击合进每敌总伤再折分
			for r in rows:
				var ex_v := float(ex_all.get(r.target, 0.0))
				if ex_v > 0.0:
					score += damage_utility(r.target, float(r.hitDamage) + ex_v, ctx.foes, ctx) - float(r.hitScore)
	if p.has("ongoingSkill") and not ctx.get("noSetup", false):
		var ongoing := XDB.rec("Skills", int(p.ongoingSkill))
		for t in (ctx.foes if not ongoing.is_empty() else []):
			score += damage_utility(t, expected_damage(actor, t, ongoing) * float(p.get("ongoingRounds", 1)) * 0.8, ctx.foes, ctx)
	if not ctx.get("noSetup", false):
		score += _xiyou_heal_ce_bonus(rec, item, ctx, d)
		if not item and tq_on() and XTianqiRelicFx.AI:
			for c in XTianqiSkills.spec(int(rec.get("id", 0))).get("ai_casts", []):  # T1037：技能行 ai_casts：放完由公共事件带出来的招（逐浪开泳池、再唱一遍），一起算分；自己没有 without 状态时乘 x（前一招刚好把它挂上）
				var sub := ctx.duplicate()
				sub.noSetup = true
				var x := float(c.get("x", 1.0)) if not actor.is_state_affected(int(c.get("without", 0))) else 1.0
				score += float(score_candidate(XDB.rec("Skills", int(c.id)), false, sub).score) * x
	var aid_all := 0.0  # T1037：分数里敌人身上的减益占多少，给往后排几动用（XTianqiAutoPlan）
	if for_opponent(d) and dmg_type in [1, 5] and score > 0.0:
		for r in rows:
			aid_all += maxf(0.0, float(r.aid)) if for_all(d) or seq_all or is_same(r, best) and not random else 0.0
		if random:
			aid_all = maxf(0.0, float(best.aid)) * 0.9
	var aid_base := score
	score *= cost_multiplier(rec, item)
	var self_stun := 0 if item else _self_stun_turns(actor, rec)
	if self_stun > 0 and for_opponent(d) and not ctx.foes.is_empty():
		var clear_main: XBattler = main_pick if main_pick != null else (null if (for_all(d) or random) else best.target)
		if not _clears_all_foes(rec, d, ctx.foes, clear_main, splash, seq_r, seq_all):
			score /= float(1 + self_stun)
	if p.get("holdInLongFight", false) and ctx.longFight and not ctx.urgent:
		score = 0.0
	if not item and not ctx.longFight and has_cooldown(rec):
		score *= 0.94
	if not ctx.get("noSetup", false) and (p.has("followupSkill") or p.has("future")):
		var steps := maxf(1.0, float(p.get("setupActions", 1)) + 1.0)
		var span := maxf(1.0, float(p.get("duration", 1)))
		score = maxf(score, (score + _followup_score(rec, p, ctx) * span) / (steps - 1.0 + span) * 0.92 * (0.6 if ctx.urgent else 1.0))
	var share := clampf(aid_all / aid_base, 0.0, AID_MAX) if aid_base > 0.0 else 0.0
	var out := {"score": score, "target": main_pick if main_pick != null else null if for_all(d) or random else best.target, "aid": share / (1.0 - share)}
	if p.has("prepareTarget"):
		out.prepare = p.prepareTarget.bind(best.target, ctx, self)  # 选中这个候选时再记（原版记在各候选自己的 action 上）
	return out


## T1003（P3-3）：逐个敌人判断这一招能否击杀全部活敌（血量悬殊时总伤够但没打死每一只不算清场）
func _clears_all_foes(rec: Dictionary, d: Dictionary, foes: Array, main_t: XBattler, splash: float, seq_r: float, seq_all: bool) -> bool:
	if foes.is_empty() or not for_opponent(d):
		return false
	var dmg_type := int(rec.get("damage", {}).get("type", 0))
	var entry := tq_on() and TQ_ENTRY_SKILLS.has(int(rec.get("id", 0)))
	if not (dmg_type in [1, 5] or entry):
		return false
	var ref_main: XBattler = main_t if main_t != null else foes[0]
	var tq_ex := _tq_extra_per_foe(rec, ref_main, foes) if dmg_type in [1, 5] else {}
	if for_random(d):
		var weight_sum := 0.0
		for o in foes:
			weight_sum += maxf(0.0, o.tgr)
		if weight_sum <= 0.0:
			weight_sum = foes.size()
		var n := maxf(1.0, num_targets(d))
		for o in foes:
			var w := maxf(0.0, o.tgr) / weight_sum
			var dmg := (tq_entry_damage(o, rec) if entry else expected_damage(actor, o, rec)) * n * w + float(tq_ex.get(o, 0.0))
			if dmg < float(o.hp) + shield_points(o):
				return false
		return true
	if for_all(d) or seq_all:
		var splits := dmg_type in [1, 5] and XTianqiSkills.splits(rec)
		for o in foes:
			var base := tq_entry_damage(o, rec) if entry else expected_damage(actor, o, rec)
			if splits and not is_same(o, ref_main):
				base *= XTianqiSkills.sub_ratio(actor, o, rec)
			if base + float(tq_ex.get(o, 0.0)) < float(o.hp) + shield_points(o):
				return false
		return true
	var j_all := _jingliu_all_ratio(actor, rec) if dmg_type in [1, 5] else 0.0
	var eff_splash := maxf(splash, maxf(_jingliu_gap_splash(actor, ref_main, rec), maxf(j_all, seq_r))) if dmg_type in [1, 5] else 0.0
	var has_gear := dmg_type in [1, 5] and not _gear_plan(actor, rec).is_empty()
	for o in foes:
		var dmg := 0.0
		if is_same(o, ref_main):
			var base := tq_entry_damage(o, rec) if entry else expected_damage(actor, o, rec)
			dmg = base * (1.0 + j_all) + float(tq_ex.get(o, 0.0))
		else:
			if has_gear:
				dmg += gear_add(actor, ref_main, o, rec, true)
			if eff_splash > 0.0:
				dmg += expected_damage(actor, o, rec) * eff_splash
			dmg += float(tq_ex.get(o, 0.0))
		if dmg < float(o.hp) + shield_points(o):
			return false
	return true


## T703（Kyo 12-05，T699 诊断）：天启篇饿狼星空的「模式：拳一」10262 本身没伤害、恒 0 分，智能选招从来不放，
## 每场一次的认真一拳 10263 也就放不出来。天启篇琦玉模式持续到饿狼的下一次行动（XGarou.TQ_SAITAMA_NEXT_ACTION，跨回合不关；
## 那个开关关时照原版回合结束关，就只认「这一回合后面还轮得到饿狼」，OTB 再动连排在当前回合顺序里）。
## 认真一拳已会且没用过（冷却 0）、付完模式后 TP 还够认真一拳、「模式＋认真一拳」两动的伤害摊到每动（认真一拳期望伤害÷2）
## 高过此刻别的伤害招一动的期望伤害（合适时机：伽马射线暴、核分裂重力拳冷却中只剩核分裂这类），而且在「付完模式、模式开着、
## 七印限时记上这一招（同回合）／冷却过一回合（下回合）」的视图上把下一动整个选一遍、选出来的确实是认真一拳时
## （R1，小A 核 P1-1／P1-2：下一动会改吃药、认真一拳被封印／逆祷／限时用满／费用不够时都不铺垫），
## 给模式挂铺垫档案：followupSkill＝认真一拳、setupActions 0，模式就按认真一拳的分×0.92 估；下一动认真一拳照常打分。
## 比伤害不比分：伤害效用对本回合最大伤害归一，分数和伤害不成比例，按通用铺垫摊薄（÷2）连两次核分裂都比不过。不满足照旧恒 0 分。
## 只看饿狼 10262、只在天启篇（tq_on）走，西游档与别的角色不进。true＝上面这样；false＝照旧（模式恒 0 分、智能选招不放）
static var TQ_GAROU_SERIOUS := true


func tq_garou_profile(rec: Dictionary) -> Dictionary:
	if not TQ_GAROU_SERIOUS or int(rec.get("id", 0)) != XGarou.MODE or not tq_on() or not XGarou.own(actor) or XGarou.saitama:
		return {}
	var same_turn := logic.current_order.has(actor)
	if not actor.skill_ids.has(XGarou.SERIOUS) or actor.cooldown_left(XGarou.SERIOUS) > 0 or not (same_turn or XGarou.next_action_mode()):
		return {}
	var serious := XDB.rec("Skills", XGarou.SERIOUS)
	if serious.is_empty() or actor.tp - float(logic.skill_cost(actor, rec).tp) < float(logic.skill_cost(actor, serious).tp):
		return {}
	var foes: Array = logic.alive(logic.enemies)
	if foes.is_empty():
		return {}
	var pair := 0.0
	for t in foes:
		pair = maxf(pair, expected_damage(actor, t, serious))
	var best := 0.0
	for s in skill_list():
		var sid := int(s.get("id", 0))
		if sid == XGarou.MODE or sid == XGarou.SERIOUS or not int(s.get("damage", {}).get("type", 0)) in [1, 5] or not legal(s, false):
			continue
		best = maxf(best, _tq_garou_dmg(valued(s, false), foes))
	var attack := actor.attack_skill()
	if legal(attack, false):
		best = maxf(best, _tq_garou_dmg(valued(attack, false), foes))
	if pair / 2.0 <= best or not _tq_garou_next_serious(rec, same_turn):
		return {}
	return {"future": "garou", "setupActions": 0, "followupSkill": XGarou.SERIOUS}


## R1（小A 核 P1-1／P1-2）：放了模式之后的下一动真的会选认真一拳吗——付完模式的 MP／TP／HP 与冷却、开着琦玉模式，
## 同回合再动时七印限时记上模式这一招，下回合时各技能冷却先过一回合、七印换成下回合的样子（R2，小A 核 P2-1：寂静双数回合沉默，
## 单数回合开模式、下一动落在沉默回合就放不了认真一拳，不空开），然后把下一动整个选一遍（_choose 试算，不记目标）；
## 估完全部还原。选出来不是认真一拳（会改吃药、治疗，或认真一拳被封印、逆祷、限时用满、费用不够）就不铺垫
func _tq_garou_next_serious(rec: Dictionary, same_turn: bool) -> bool:
	var c := logic.skill_cost(actor, rec)
	var hp_cost := float(XBattleLogic.skill_hp_cost(actor, rec))
	var saved := [actor.hp, actor.mp, actor.tp, actor.cooldowns.duplicate(), actor.warmups.duplicate()]
	var f := XTianqiQiyinRule.fight(logic)
	var f_saved := f.duplicate(true)
	var token := XSmartAIProfiles.enter(actor, "garou")
	actor.mp = maxf(0.0, saved[1] - float(c.mp))
	actor.tp = maxf(0.0, saved[2] - float(c.tp))
	actor.hp = maxf(1.0, saved[0] - hp_cost)
	actor.pay_cooldown(rec)
	if same_turn:
		XTianqiQiyinRule.on_act(logic, actor, rec)
	else:
		actor.update_cooldowns()
		XTianqiQiyinRule.preview_next_turn(logic)  # R2（小A 核 P2-1）：下回合的七印计数清零、寂静按下回合单双数开关
	XActor.read_touch()  # 付了代价、进了模式视图：只读窗口里记的值作废（CHOOSE_WINDOW）
	var pick := XSmartAI.new(logic, actor)._choose(false, _allow_items, true)
	XSmartAIProfiles.leave(token)
	actor.hp = saved[0]
	actor.mp = saved[1]
	actor.tp = saved[2]
	actor.cooldowns = saved[3]
	actor.warmups = saved[4]
	if XTianqiQiyinRule.active(logic):
		f.clear()
		f.merge(f_saved)
	XActor.read_touch()  # 还原：同上
	return int(pick.get("skill", {}).get("id", 0)) == XGarou.SERIOUS


## 一动的期望伤害（T703 比模式时机用）：单体取最高的目标；全体合计，主副分算的挑一位吃主伤、其余按副系数
func _tq_garou_dmg(rec: Dictionary, foes: Array) -> float:
	if not for_opponent(rec):
		return 0.0
	var vals := foes.map(func(t): return expected_damage(actor, t, rec))
	if not for_all(rec):
		return vals.max()
	var total := 0.0
	var gain := 0.0
	for i in foes.size():
		var sub := float(vals[i]) * (XTianqiSkills.sub_ratio(actor, foes[i], rec) if XTianqiSkills.splits(rec) else 1.0)
		total += sub
		gain = maxf(gain, float(vals[i]) - sub)
	return total + gain


## 铺垫后的后续技能分：付完本技能的 MP／TP／HP 代价（原版 Object.create 出的 future）后按 noSetup 打分。
## 档案给了 followupSkill 就只算它（不查能不能用）；没给（只有铺垫后的角色视图 future）就在视图上把会的、能用的伤害技能逐个算，取最高。
## 不是伤害技能不算
func _followup_score(rec: Dictionary, p: Dictionary, ctx: Dictionary) -> float:
	var c := logic.skill_cost(actor, rec)
	var hp_cost := float(XBattleLogic.skill_hp_cost(actor, rec))
	var saved := [actor.hp, actor.mp, actor.tp, _view]
	var token := XSmartAIProfiles.enter(actor, str(p.future)) if p.has("future") else {}
	actor.mp = maxf(0.0, saved[1] - float(c.mp))
	actor.tp = maxf(0.0, saved[2] - float(c.tp))
	actor.hp = maxf(1.0, saved[0] - hp_cost)
	_views += 1
	_view = _views
	XActor.read_touch()  # 进了铺垫后的视图、付了代价：只读窗口里记的值作废（CHOOSE_WINDOW）
	var sub := ctx.duplicate()
	sub.noSetup = true
	var best := 0.0
	if p.has("followupSkill"):
		var follow := XDB.rec("Skills", int(p.followupSkill))
		if int(follow.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]:
			best = maxf(best, float(score_candidate(follow, false, sub).score))
	else:
		for s in skill_list():
			if int(s.get("damage", {}).get("type", 0)) in [1, 2, 5, 6] and legal(s, false):
				best = maxf(best, float(score_candidate(valued(s, false), false, sub, directed(s, false)).score))
	if not token.is_empty():
		XSmartAIProfiles.leave(token)
	actor.hp = saved[0]
	actor.mp = saved[1]
	actor.tp = saved[2]
	_view = saved[3]
	XActor.read_touch()  # 视图与代价还原：同上
	return best


## dry＝true（T703 试算下一动）：只挑不记——选中候选的 prepareTarget（记复活目标之类）不调
## 退出前一律清空 scored：score_candidate 里的 prepare 闭包会绑定 self（如云裳换锦），留在成员数组里会成环泄漏整场战斗对象
func _choose(cannon_only := false, allow_items := true, dry := false) -> Dictionary:
	var res := _choose_body(cannon_only, allow_items, dry)
	scored.clear()
	return res


func _choose_body(cannon_only := false, allow_items := true, dry := false) -> Dictionary:
	_allow_items = allow_items
	var friends: Array = logic.actors
	var foes: Array = logic.alive(logic.enemies)
	var attack := XTianqiReid.command_attack(logic, actor)  # T915：183 是当前这一道。$dataSkills[actor.attackSkillId()]
	if not cannon_only and not dry and XTianqiReid.own(actor) and not foes.is_empty():
		var first := XTianqiReid.ai_first(logic, actor, expected_damage(actor, foes[0], attack))  # T915：要不要先放定、转（不占行动，放完再选一次）
		if not first.is_empty():
			return {"skill": first, "target": actor}
	var candidates := []
	pool = skill_list()
	for s in pool:
		if legal(s, false) and int(s.id) != 5692:
			candidates.append({"rec": s, "item": false, "eval": valued(s, false), "dir": directed(s, false)})
	if not cannon_only and legal(attack, false) and not candidates.any(func(c): return int(c.rec.id) == int(attack.id)):
		candidates.append({"rec": attack, "item": false, "eval": valued(attack, false), "dir": directed(attack, false)})
	var cannons := cannon_options()
	if cannon_only or not cannons.is_empty():
		candidates = [] if cannon_only else candidates.filter(func(c): return not CANNON_POWER.has(int(c.rec.id)))
		for cs in cannons:
			candidates.append({"rec": cs, "item": false, "eval": valued(cs, false), "dir": directed(cs, false)})
	var hold := XTianqiWeakB5A.ai_hold(logic, actor)  # T900：陈手里两份凝神、升龙霸放得出来时，醉拳先不放（会把两份一起用掉）
	if hold > 0 and candidates.any(func(c): return not c.item and int(c.rec.id) == XTianqiWeakB5A.dragon()):
		candidates = candidates.filter(func(c): return c.item or int(c.rec.id) != hold)
	var rates := friends.map(func(t): return 0.0 if t.is_dead() else (t.hp + shield_points(t)) / maxf(1.0, t.mhp))
	var worst: float = rates.min() if not rates.is_empty() else 1.0  # 血量（含护盾）比例最低的队友，倒下的算 0
	var urgent := worst < 0.25
	context = {"friends": friends, "foes": foes, "urgent": urgent, "worst": worst, "longFight": false, "damageScale": 0.0}
	var scale := 0.0
	var big_first := eval_core().big_first()
	for c in candidates:
		var rec: Dictionary = c.eval
		var entry := _tq_entry(rec)  # 命运之手这类入口技也算本回合能打出的伤害（T281 核查 P2-3）
		if not (entry or int(rec.get("damage", {}).get("type", 0)) in [1, 5]) or not for_opponent(c.dir):
			continue
		if XTianqiSkills.prep_phase(logic, actor, rec) in ["prep", "same"]:
			continue  # T644（小A 核 P2-3）：这次只会准备的招本回合不出伤，不算进本回合伤害尺度
		if big_first and float(logic.skill_cost(actor, c.rec).tp) >= XBattleEval.TQ_BIG_TP:
			context.bigReady = true  # T878：手里有大招／爆发能放（legal 过了才进候选）
		var reps := maxf(1.0, num_targets(c.dir) / maxf(1.0, foes.size())) if for_random(c.dir) else 1.0
		for t in foes:
			scale = maxf(scale, (tq_entry_damage(t, rec) if entry else expected_damage(actor, t, rec)) * reps)
	context.damageScale = scale
	if bool(context.get("bigReady", false)):
		var totals := candidates.filter(func(c): return int(c.eval.get("damage", {}).get("type", 0)) in [1, 5] and for_opponent(c.dir) and not XTianqiSkills.prep_phase(logic, actor, c.eval) in ["prep", "same"]) \
			.map(func(c): return total_damage(c.eval, foes, c.dir))
		context.totalScale = maxf(scale, totals.max()) if not totals.is_empty() else scale
	var best_attack := 0.0
	var no_setup := context.duplicate()
	no_setup.noSetup = true
	for c in candidates:
		if (int(c.eval.get("damage", {}).get("type", 0)) in [1, 5] or _tq_entry(c.eval)) and not XTianqiSkills.prep_phase(logic, actor, c.eval) in ["prep", "same"]:  # T644：准备回合不算本回合最好的一击
			best_attack = maxf(best_attack, float(score_candidate(c.eval, false, no_setup, c.dir).score))
	var whole := 0.0
	for t in foes:
		whole += damage_utility(t, t.hp + shield_points(t), foes)
	context.longFight = not foes.is_empty() and best_attack < whole * 0.92
	context.buffScale = XBattleEval.buff_scale(best_attack) * (XBattleEval.TQ_WEAK_BUFF if XBattleEval.hit_share(scale, foes) < XBattleEval.TQ_WEAK_HIT else 1.0)
	var ids := logic.state.items.keys().map(func(k): return int(k))
	ids.sort()
	for id in ([] if cannon_only or not allow_items else ids):
		var it := XDB.rec("Items", id)
		if bool(it.get("consumable", false)) and legal(it, true) and it.get("effects", []).any(func(e): return int(e.code) in [11, 12, 22, 34]):
			candidates.append({"rec": it, "item": true, "eval": it, "dir": it})
	var best := {}
	var best_score := 0.0
	var ranking := []
	var return_skill := 0
	if TOJI_SWITCH_HYSTERESIS and logic.toji_previous_shape >= 0 and XToji.own(actor):
		return_skill = XToji.SWITCH[logic.toji_previous_shape]
	var w48_hold := XTianqiWeakB5B.ai_hold(logic, actor, candidates, bool(context.longFight), self)  # T910：莉娜「燃血」按先裂焱→炎帝→凡技蓄焰→裂焱引爆选招（含收尾与 30% 血线保护）
	var w48_has_alt := not w48_hold.is_empty() and candidates.any(func(c): return not c.item and not w48_hold.has(int(c.rec.id)) and int(c.rec.id) != int(attack.id))
	scored = []
	var best_revive := 0.0
	for c in candidates:
		var r := score_candidate(c.eval, c.item, context, c.dir)
		if w48_has_alt and not c.item and w48_hold.has(int(c.rec.id)):
			r.score = 0.0
		if not c.item and int(c.rec.id) == return_skill and r.score <= best_attack * TOJI_RETURN_MARGIN:
			r.score = 0.0
		if revives(c.dir) and float(r.score) > best_revive:
			best_revive = float(r.score)
		scored.append({"c": c, "r": r})
	# T910（P2-1）：燃血低血代价压分只让不付血的技能胜过付血凡技，不让角色退成普攻（普攻自己能直接收尾时除外）
	if XTianqiWeakB5B.ember(logic, actor) > 0 and not foes.is_empty():
		var atk_eval := valued(attack, false)
		var atk_dir := directed(attack, false)
		var atk_kills := foes.size() == 1 and expected_damage(actor, foes[0], atk_eval) >= float(foes[0].hp) + shield_points(foes[0])
		if not atk_kills:
			var atk_dmg := total_damage(atk_eval, foes, atk_dir)
			var has_better_bleed := scored.any(func(row):
				var c: Dictionary = row.c
				return not c.item and int(c.rec.id) != int(attack.id) and float(row.r.score) > 0.0 and int(XTianqiWeakB5B.hp_cost_info(logic, actor, c.rec).hp) > 0 and total_damage(c.eval, foes, c.dir) > atk_dmg)
			if has_better_bleed:
				for row in scored:
					if not row.c.item and int(row.c.rec.id) == int(attack.id):
						row.r.score = 0.0
	for item_row in scored:
		var c: Dictionary = item_row.c
		var r: Dictionary = item_row.r
		if best_revive > 0.0 and not c.item and _is_xiyou_heal_ce_added(c.rec) and float(r.score) >= best_revive:
			r.score = maxf(0.0, best_revive - 1.0)
		ranking.append({"id": int(c.rec.id), "item": c.item, "score": roundf(r.score), "target": r.target})
		if r.score > best_score:
			best_score = r.score
			best = {"skill": c.rec, "target": r.target, "prepare": r.get("prepare", Callable())}
	if best.is_empty() and not cannon_only and not foes.is_empty() and legal(attack, false):
		var low: XBattler = foes.reduce(func(x, y): return y if y.hp < x.hp else x)
		best = {"skill": attack, "target": low}
		if not o_projection and scope_of(directed(attack, false)) == 7:  # 原版 setTarget(敌人序号)，投影成友方单体后按同序号取队友（smoothTarget）
			var i := logic.enemies.find(low)
			best.target = friends[i] if i >= 0 and i < friends.size() and friends[i].is_alive() else logic.alive(friends)[0]
	if best.is_empty() and not cannon_only:
		var guard := XDB.rec("Skills", XBattleLogic.GUARD_SKILL)
		if can_use(guard):
			best = {"skill": guard, "target": actor}
	if not dry and not cannon_only and not best.is_empty():  # T1018：启封里再往后看几动（攒大招、凑条件），更划算就换
		XTianqiAutoPlan.watch(self)
		var plan := XTianqiAutoPlan.pick(self, best)
		if not plan.is_empty():
			best = plan
		else:
			for s in XTianqiSkills.battle_extra(actor):  # T1037：法宝给的、不占行动的招（移时）：放完以后最好的一手比现在强才先放，放完马上再选一次
				if bool(XTianqiSkills.spec(int(s.id)).get("free_action", false)) and legal(s, false) \
						and XTianqiRelicFx.ai_free(logic, actor, s, func(r): return float(score_candidate(valued(r, false), false, context, directed(r, false)).score) if legal(r, false) else 0.0) > best_score + 1.0:
					return {"skill": s, "target": actor}
		XTianqiAutoPlan.chosen(self, best.get("skill"))
	if not dry and best.get("prepare", Callable()).is_valid():
		XActor.read_touch()  # 记下选中的候选是写入：前后都作废（CHOOSE_WINDOW）
		best.prepare.call()
		XActor.read_touch()
	best.erase("prepare")
	ranking.sort_custom(func(x, y): return x.score > y.score)
	best["score"] = best_score
	best["candidates"] = ranking.slice(0, 6)
	return best
