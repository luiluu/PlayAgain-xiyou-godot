class_name XActionSequence
extends RefCounted
## YEP 行动序列的规则部分（YEP_BattleEngineCore＋YEP_X_ActSeqPack1），按转换器导出的 yepSeq（与正式解析逐项一致）执行。
## - 五段 setup → whole → target → follow → finish。每段开始时目标重置为全部目标（makeTargets，含连击重复）、IF 栈清空；
##   target 段对每个个别目标各跑一遍（IF 栈在目标之间不清）。DEATH BREAK（行动者阵亡时）与 BREAK ACTION 只结束当前段。
## - IF/ELSE IF/ELSE/END 照 actionConditionsMet：假分支里的 IF 不入栈（YEP 原样）；条件由 eval_condition 按白名单求值，
##   正式版 eval 出错（如敌人没有 _skills）时为假。不认识的写法记入 unknown 并当作假。
## - 规则指令：ACTION EFFECT（可指定目标）、ADD/REMOVE STATE、HP/MP/TP ±（数值、百分比、变量）、ADD/REMOVE 能力 BUFF/DEBUFF。
##   ACTION COMMON EVENT／COMMON EVENT: X 预约公共事件（XBattleCommonEvent，行动结束后由敌群事件检查执行）。
##   CHANGE VARIABLE 照 actionChangeVariable 改变量（开关 CHANGE_VARIABLE）。
##   其余（动画、移动、等待、镜头、音效、开关、EVAL）不影响本函数的结算，跳过。
## - 画面：照执行顺序在记录里插入 seq_phase（段开始）、seq_target（target 段换下一个目标）、seq（每条执行的指令，
##   带当时的目标与画面要用的对象组）与 seq_end，由 XSequencePlayer 逐帧演出；这些条目不影响结算。
## - IMMORTAL 期间 HP 为 0 也不倒下，解除时同步阵亡；资源增减与能力增减后按 MV refresh 同步夹值与阵亡状态。

## 会改数值或状态的指令：执行后记下全体读数（状态栏、血条）
static var STATE_CMD := RegEx.create_from_string("^(?:HP|MP|TP)[ ]|^(?:ADD_STATE|ADD STATE|REMOVE_STATE|REMOVE STATE)[ ]\\d|^(?:ADD|REMOVE)[ ].*[ ](?:BUFF|DEBUFF)|^IMMORTAL$")
## CHANGE VARIABLE 照原版改变量（五河琴里攒火力值，v0.01.07 玩家反馈攒不了）；false＝回退到旧重制（跳过，火力值永远 0）
static var CHANGE_VARIABLE := true
## T178（O-575）原版缺陷：全体技能（范围 2 敌方全体／8 我方全体／10 我方全体倒下）的 target 段对每个目标各跑一遍，
## 段里写「action effect: enemies」这类整组目标时每遍又打整组，n 个敌人时每人挨 n 倍段数（91 豪龙火之术五段、三敌每人 13 段；mv_oracle 实跑同样）。
## true＝target 段里同一行整组写法对同一个人只打一次（第一遍打全组，之后各遍跳过已打过的人；每人段数＝卡面段数，与敌人数无关）；
## 不改成「只打当前目标」：IF 栈在目标之间不清，条件为假时第二个目标起整段不跑（5838／5850 乾坤倒置），只打当前目标会让后面的人一段都挨不到。
## false＝照原版（n 倍）。随机范围（4～6）不动：每人挨的段数本来就与敌人数无关
static var FIX_ALL_SCOPE_REPEAT := true
## T707：西游档行动序列内补原版预约检查点（YEP BattleManager.updateEvent 在 actionList／actionTargetList 放行预约事件）：
## ACTION EFFECT 等触发的状态预约（如贝吉特 2775／2776 → CE 1721／1722）在进入后续段或等待指令、尤其是 finish 的
## ACTION COMMON EVENT（写 1219）前交给解释器执行并清空单槽；同一检查点内多次写入仍按单槽后写覆盖。
## 仅西游档（not XTianqi.active）生效，天启篇零改动；false＝回退到修前（状态预约拖到行动后覆写单槽）。
static var SEQ_CE_CHECKPOINT := true
## T813：西游档天剑·非天（147）「剑*唯一」（10075／10485，每个目标 4 组共 13 段，满编 8 敌 104 段、原节奏单体 2.9 秒、8 敌 18 秒）
## 画面节奏：同一组里后面紧跟着下一条 ACTION EFFECT 的中间段，若只有一条本人的普通命中（状态增减只限没有提示文字的、无倒下、无反击反射、
## 这一段后没有待放行的公共事件），记 compact_hit（XSequencePlayer 跳过约 7 帧的结果日志方法）并改等 FEITIAN_COMPACT_WAIT 帧
## （wait_after，同小猫剑圣段间 WAIT 的接法），每组最后一段与动画、移动照旧。只动画面：结算、随机数、日志条目与弹字数量不变。
## 回退：FEITIAN_COMPACT = false（每段照旧走完整的结果日志方法）。
static var FEITIAN_COMPACT := true
## T928／T960：装备条件段多打的几段不额外回 TP（只启封，见 _in_gear_if）
static var GEAR_SEG_NO_TP := true
## 管 T928 与 T960 接上的这 14 招。3647 汲血连环斩、995 汲血斩的血月段照旧（Kyo 11-27 事项 87 定穿齐后多打多回，卡面写明）
const GEAR_SEG_SKILLS := [282, 288, 321, 448, 449, 463, 793, 794, 939, 944, 949, 1108, 1956, 3890]
const FEITIAN_COMPACT_WAIT := 2
const FEITIAN_ACTOR := 147
const FEITIAN_COMPACT_SKILLS := [10075, 10485]
const ALL_SCOPES := [2, 8, 10]
const PHASES :=["setup", "whole", "target", "follow", "finish"]
const PARAMS := {"MAXHP": 0, "MHP": 0, "MAX HP": 0, "HP": 0, "MAXMP": 1, "MMP": 1, "MAX MP": 1, "MP": 1, "ATK": 2, "STR": 2,
	"DEF": 3, "MAT": 4, "INT": 4, "SPI": 4, "MDF": 5, "RES": 5, "AGI": 6, "SPD": 6, "LUK": 7}

var logic: XBattleLogic
var user: XBattler
var skill: Dictionary
var all_targets: Array = []
var targets: Array = []
var logs: Array = []
var unknown: Array = []
## 画面：本条 HP/MP/TP 指令实际增减（[对象, 种类, 数值]），记进 seq 条目给伤害数字用
var _gains: Array = []
var _flags: Array = []
var _true_flags: Array = []
var _break := false
## 当前在跑的段与行号、target 段里整组写法已打过的「行号:对象」（FIX_ALL_SCOPE_REPEAT）
var _phase := ""
var _line := -1
var _group_hit := {}
## 最近一条 ACTION EFFECT 有没有命中（有一个目标没被闪避、没落空就算）：HP／MP／TP 命令带参数 hit 时只在命中后执行（T549 R1 汲血斩命中回血；
## 不用 if 块：YEP 条件栈在假分支里会被内层 end 提前出栈，995 原有的血月三件套嵌套条件会乱）
var _last_hit := false
## 当前在跑的那一段指令表（T268：算本条 ACTION EFFECT 是第几段）
var _list: Array = []
## T838 R1 斩风半伤：all_targets 里每个目标连着 per_target 份，最后 extra_tail.size() 份是多打的（逐份比例，T863）；_ti＝target 段正轮到第几份；
## force_rate＝甚尔主技能自己排段时由 XToji.effects 逐段指定（0＝不是多打的，-1 不指定）
var per_target := 1
var extra_tail: Array = []
var _ti := -1
## T977 随机多目标的普攻：all_targets 先只有第一套（set_size 份），打完一套用 pick 抽下一套接在后面；set_size＝0 时照每个目标连着 per_target 份排
var set_size := 0
var pick := Callable()
var pass_mult := 1  # XXiaoyao 合并结算时每份走几条 ACTION EFFECT
## 数值序列持有独立结果槽；嵌套时只共享当前战斗的Boss域。
var _resources: XResourceContext
## T225 逐段结算：主行动的根序列才有（XBattleStream），每条 ACTION EFFECT 前停下等画面演到
var stream = null
## T707：强制行动中不走序列内事件检查点（同 YEP updateEvent 的 _processingForcedAction 守卫）
var forcing := false
## T707：本序列内是否有状态效果刚写入单槽、等待下一个检查点执行的预约
var _pending_ce := false
## T707 R1/R2：当前是否处于 XSequencePlayer 的 seq_phase…seq_end 块内；检查点产生事件记录时先收束当前块并写入事件记录，
## 之后若外层序列仍有后续指令，再写入 seq_resume＋seq_phase 恢复外层序列演出
var _seq_open := false
## T707 R2：当前阶段是否已发过 seq_phase（用于区分段首续段与段中途续段）
var _phase_entered := false
## T707 R2：本序列是否已执行过 PERFORM FINISH（用于 seq_resume 保留 XActor 的 not_acting 状态）
var _performed_finish := false


static func create(l: XBattleLogic, u: XBattler, rec: Dictionary, list: Array) -> XActionSequence:
	var s := XActionSequence.new()
	s.logic = l
	s.user = u
	s.skill = rec
	s.all_targets = list
	return s


## 有 yepSeq 才走序列；没有（旧数据）时调用方按 repeats 处理
static func has_sequence(rec: Dictionary) -> bool:
	return rec.get("yepSeq") is Dictionary


func run() -> Array:
	_resources = logic._new_lifecycle_resources()
	if logic._action_resources != null:
		_resources.boss_output = logic._action_resources.boss_output
	_seq_open = false
	_pending_ce = false
	_phase_entered = false
	_performed_finish = false
	_sync_state_reserves()
	XXiaoyao.begin_action(logic, user, skill)
	var seq: Dictionary = skill.yepSeq
	for phase in PHASES:
		if phase != "setup":
			_checkpoint()
			if logic.aborted or logic.game_over or XFleeSpirit.has_fled(logic):
				break
		_phase = phase
		_phase_entered = false
		_group_hit.clear()
		targets = all_targets.duplicate()
		_flags.clear()
		_true_flags.clear()
		_break = false
		var list: Array = seq.get(phase, [])
		if phase == "setup":
			_seq_open = true
		if _seq_open:
			_phase_entered = true
			logs.append({"type": "seq_phase", "phase": phase, "empty": list.is_empty()})
		if XXiaoyao.compact_active(logic, user, skill) and (phase == "whole" or phase == "target"):
			if XXiaoyao.run_compact_phase(self, phase, list):
				continue
		if phase == "target":
			if XRimuru.compact_seq_active(logic, user, skill) and XRimuru.run_compact_target(self, list):
				continue
			# createTargetActions：没有目标时仍以空目标跑一遍（setTargets([undefined])）
			var first := true
			_ti = -1
			for t in (all_targets if not all_targets.is_empty() else [null]):
				if not first and _seq_open:
					logs.append({"type": "seq_target"})
				first = false
				_ti += 1
				targets = [t] if t != null else []
				_run_list(list)
				if _break:
					break
				if set_size > 0 and _ti == all_targets.size() - 1:
					_next_set()
		else:
			_run_list(list)
	XXiaoyao.end_action(logic)
	if _seq_open:
		logs.append({"type": "seq_end"})
		_seq_open = false
	return logs


func _run_list(list: Array) -> void:
	_list = list
	for li in list.size():
		var entry = list[li]
		_line = li
		var name := str(entry[0])
		var args: Array = entry[1] if entry.size() > 1 else []
		if not _conditions_met(name):
			continue
		var m := RegEx.create_from_string("(?i)IF[ ](.*)").search(name)
		if m:
			var v = eval_condition(m.get_string(1))
			_flags.append(v == true)
			_true_flags.append(false)
			continue
		var upper := name.to_upper()
		if not _seq_open:
			_open_seq_resume(_phase, _phase_entered)
		if stream != null and upper == "ACTION EFFECT":
			stream.gate()
		var mark := _visual_entry(upper, args)
		logs.append(mark)
		if upper == "PERFORM FINISH":
			_performed_finish = true
		_gains = []
		var log_start := logs.size()
		_command(upper, args)
		if XTianqiQiling.on(logic):
			logs.append_array(XTianqiQiling.take_loose(logic))  # 法宝浸染器灵（T599 R1）：这条指令引出的（解除暂缓倒下、挂状态等）
		XFleeSpirit.check_after_step(logic)
		if XFleeSpirit.has_fled(logic):
			_break = true
		_sync_state_reserves()
		if upper == "ACTION EFFECT" and not _break and not _pending_ce and _feitian_compact_on() and li + 1 < list.size() and str(list[li + 1][0]).to_upper() == "ACTION EFFECT":
			_feitian_compact_mark(logs.slice(log_start))
		if not _gains.is_empty():
			mark.gains = _gains
		if STATE_CMD.search(mark.name):
			mark.views = logic.views()
		mark.broke = _break
		mark.user_dead = user.is_dead()
		if _break:
			return
		if _pending_ce and _yields_checkpoint(upper, args):
			_checkpoint()
			if logic.aborted or logic.game_over or (logic.is_over() and user.is_dead()):
				_break = true
				return


## T813：本次行动是不是西游档非天的剑*唯一（见 FEITIAN_COMPACT）
func _feitian_compact_on() -> bool:
	return FEITIAN_COMPACT and user is XActor and int((user as XActor).actor_id) == FEITIAN_ACTOR and FEITIAN_COMPACT_SKILLS.has(int(skill.get("id", 0))) \
		and logic != null and logic.state != null and not XTianqi.active(logic.state)


## T813：这一条 ACTION EFFECT 只出了一条本人的普通命中（加减的状态都没有提示文字、无倒下、无反击反射）才记紧凑
func _feitian_compact_mark(got: Array) -> void:
	if got.size() != 1:
		return
	var x = got[0]
	if not (x is Dictionary) or str(x.get("type", "")) != "hit" or not is_same(x.get("user"), user) or bool(x.get("counter", false)):
		return
	if bool(x.get("died", false)) or bool(x.get("user_died", false)):
		return
	var changed: Array = (x.get("added", []) as Array) + (x.get("removed", []) as Array)
	for id in changed:
		var st := XDB.rec("States", int(id))
		if st.is_empty() or str(st.get("message1", "")) != "" or str(st.get("message2", "")) != "" or str(st.get("message3", "")) != "" or str(st.get("message4", "")) != "":
			return  # 有提示文字的状态变化照旧走完整结果日志（要显示那行字）
	x["compact_hit"] = true
	if not changed.is_empty():
		x["quiet_status"] = true  # 每段重挂的剑*人问／乱／坏（2726／2730／2732）都没有提示文字，结果日志里只有空转的方法
	x["wait_after"] = FEITIAN_COMPACT_WAIT


## BattleManager.actionConditionsMet
func _conditions_met(name: String) -> bool:
	var ci := _flags.size() - 1
	var m := RegEx.create_from_string("(?i)ELSE[ ]IF[ ](.*)").search(name)
	if m:
		if _flags.is_empty():
			return false
		if _flags[ci]:
			_flags[ci] = false
			_true_flags[ci] = true
		elif not _true_flags[ci]:
			var v = eval_condition(m.get_string(1))
			_flags[ci] = v == true
			_true_flags[ci] = v == true
		return false
	if RegEx.create_from_string("(?i)ELSE[ ]*(.*)").search(name):
		if _flags.is_empty():
			return false
		if _flags[ci]:
			_flags[ci] = false
			_true_flags[ci] = true
		elif not _true_flags[ci]:
			_flags[ci] = true
			_true_flags[ci] = true
		return false
	if name.to_upper() == "END":
		if _flags.is_empty():
			return false
		_flags.pop_back()
		_true_flags.pop_back()
		return false
	return _flags.is_empty() or _flags[ci]


func _command(name: String, args: Array) -> void:
	if name == "ACTION EFFECT":
		if not XToji.effects(self, args):  # 甚尔 actionActionEffect 包装：主技能在第一条里逐段打完，之后的不打
			_action_effect(args)
		return
	if _phase == "target" and _extra_at(_ti) > 0.0 and _extra_at(_ti) < 1.0 and name != "IMMORTAL" and STATE_CMD.search(name) != null:
		return  # T977：目标段每份都跑一遍；尾击那份不挂状态、不回血回能
	if name == "ACTION COMMON EVENT":
		if XTianqiLedger.is_recast(logic):
			return
		var prev := XBattleCommonEvent.direct_reserved(logic)
		XBattleCommonEvent.reserve_action(logic, user, skill, all_targets)  # actionActionCommonEvent：44 效果依次预约（单槽）
		if XBattleCommonEvent.direct_reserved(logic) != prev or skill.get("effects", []).any(func(e): return int(e.get("code", 0)) == 44 and int(e.get("dataId", 0)) > 0):
			_pending_ce = false
		return
	if name == "COMMON EVENT":
		if XTianqiLedger.is_recast(logic):
			return
		var cid := int(str(args[0]).to_int()) if not args.is_empty() else 0
		XBattleCommonEvent.run_or_reserve(logic, cid, user)  # ActSeqPack1 actionCommonEvent
		if cid > 0 and logic._runner == null:
			_pending_ce = false
		return
	if name == "CAT BEGIN" or name == "CAT STRIKE":
		# 小猫剑圣包装 processActionSequence：178 的四个剑技在这里打完全部剑段（XCat.cast）；其余情况原版也什么都不做
		if XCat.casts(user, skill):
			logs.append_array(XCat.cast(logic, user, skill, targets[0] if not targets.is_empty() else null))
		return
	if name == "IMMORTAL":
		# actionImmortal：参数二 eval 成真＝加，否则解除；解除时 HP 为 0 的倒下（removeImmortal → refresh）
		var on := not args.is_empty() and args.size() > 1 and str(args[1]).to_lower() == "true"
		var seen := []
		for t in make_targets(str(args[0]) if not args.is_empty() else ""):
			if seen.has(t):
				continue
			seen.append(t)
			if on:
				t.immortal = true
				continue
			t.param_refresh()  # removeImmortal 对每个目标都 refresh
			XBattleLogic.stale_refreshed(t)  # krz 状态缓存：陈旧状态这时进缓存（raven4）
			if t.immortal:
				t.immortal = false
				if t.hp <= 0.0 and not t.state_ids.has(XBattleLogic.DEATH_STATE):
					logic._die(t)
					logs.append({"type": "collapse", "target": t, "views": logic.views([t])})
		return
	if name == "DEATH BREAK" or name == "BREAK ACTION":
		if name == "BREAK ACTION" or user.is_dead():
			_break = true
		return
	if CHANGE_VARIABLE and name.begins_with("CHANGE VARIABLE "):
		if XTianqiLedger.is_recast(logic):
			return
		_change_variable(name)
		return
	var m :=RegEx.create_from_string("^(?:ADD_STATE|ADD STATE)[ ](\\d+(?:\\s*,\\s*\\d+)*)").search(name)
	if m:
		var add_to := str(args[0]) if not args.is_empty() else ""
		var add_all := make_targets(add_to)
		var add_open := make_team(add_to, add_all)
		for t in add_all:
			for id in _ids(m.get_string(1)):
				if not add_open.has(t) and XTianqiBrand.helps_state(id, true):
					continue  # T902 不合群
				XTianqiQiling.source = user  # 法宝浸染器灵（T601）：吞咽认来路
				if XTianqiSkills.seq_names_user(add_to):
					XTianqiSkills.put_own_state(user, t, id, func(): logic.sequence_add_state(t, id))
				elif XTianqiCombat.foe_lands(logic, user, t, id):  # T1020 返修 1：招式动作里挂给对面的，同技能效果一样看抗性、免疫
					logic.sequence_add_state(t, id)  # 混乱、魅惑时 target 打到自己，不算自己放招的代价
				XTianqiQiling.source = null
		return
	m = RegEx.create_from_string("^(?:REMOVE_STATE|REMOVE STATE)[ ](\\d+(?:\\s*,\\s*\\d+)*)").search(name)
	if m:
		var del_to := str(args[0]) if not args.is_empty() else ""
		var del_all := make_targets(del_to)
		var del_open := make_team(del_to, del_all)
		for t in del_all:
			for id in _ids(m.get_string(1)):
				if XTianqiLedger.is_recast(logic) and is_same(t, user) and not (id in [39, 85]):
					continue  # T826 R1：再释放不二次扣除施法者自身状态层数（T960/T962 例外：State 39 影杀／State 85 风动是追加段临时增幅，必须成对清理）
				if not del_open.has(t) and XTianqiBrand.helps_state(id, false):
					continue  # T902 不合群
				if t.is_state_affected(id):
					t.remove_state(id)
		return
	m = RegEx.create_from_string("^(HP|MP|TP)[ ](.*)").search(name)
	if m:
		if args.any(func(x): return str(x).strip_edges().to_lower() == "hit") and not _last_hit:
			return  # 天启篇改写加的 hit 参数（原版数据没有）：上一段没命中就不执行
		var mod_to := str(args[0]) if not args.is_empty() else ""
		_modify(m.get_string(1), name, make_targets(mod_to), mod_to)
		return
	m = RegEx.create_from_string("^(ADD|REMOVE)[ ](.*)[ ](BUFF|DEBUFF)").search(name)
	if m:
		var pid: int = PARAMS.get(m.get_string(2).strip_edges(), -1)
		if pid < 0:
			return
		var turns := int(args[1]) if args.size() > 1 and int(args[1]) > 0 else 5
		var buff_to := str(args[0]) if not args.is_empty() else ""
		var buff_list := make_targets(buff_to)
		if (m.get_string(1) == "ADD") == (m.get_string(3) == "BUFF"):
			buff_list = make_team(buff_to, buff_list)  # T902 不合群：加强化、解弱化是好处
		for t in buff_list:
			XTianqiQiling.source = user  # 法宝浸染器灵（T601）
			if m.get_string(1) != "ADD" or m.get_string(3) == "BUFF" or XTianqiCombat.foe_debuff_lands(logic, user, t, pid):  # T1020 返修 1
				logic.sequence_buff(t, pid, m.get_string(1) == "ADD", m.get_string(3) == "BUFF", turns)
			XTianqiQiling.source = null
		return


## ActSeqPack1 actionChangeVariable：CHANGE VARIABLE X op VARIABLE Y／CHANGE VARIABLE X op 值（= += -= *= /= %=，也认不带等号的）。
## 原版右边是 eval；正式数据只有五河琴里的火力值（变量 1510，10055～10058）用到，写的都是整数，这里只认数字与 VARIABLE Y，别的记 unknown。
func _change_variable(name: String) -> void:
	var id := 0
	var op := ""
	var value := 0.0
	var m := RegEx.create_from_string("^CHANGE[ ](?:VARIABLE|VAR)[ ](\\d+)[ ](.*)[ ](?:VARIABLE|VAR)[ ](\\d+)").search(name)
	if m:
		id = int(m.get_string(1))
		op = m.get_string(2)
		value = logic.state.variable(int(m.get_string(3)))
	else:
		m = RegEx.create_from_string("^CHANGE[ ](?:VARIABLE|VAR)[ ](\\d+)[ ](.*?)[ ](.*)").search(name)
		if not m:
			return
		id = int(m.get_string(1))
		op = m.get_string(2)
		var raw := m.get_string(3).strip_edges()
		if not raw.is_valid_float():
			unknown.append(name)
			return
		value = raw.to_float()
	var cur := float(logic.state.variable(id))
	match op:
		"=":
			logic.state.set_variable(id, value)
		"+=", "+":
			logic.state.set_variable(id, cur + value)
		"-=", "-":
			logic.state.set_variable(id, cur - value)
		"*=", "*":
			logic.state.set_variable(id, cur * value)
		"/=", "/":
			logic.state.set_variable(id, cur / value)
		"%=", "%":
			logic.state.set_variable(id, fmod(cur, value))


## BattleManager.actionActionEffect 本体：对指定目标（缺省为当前目标）各 invoke 一次
func _action_effect(args: Array) -> void:
	var list := make_targets(str(args[0])) if not args.is_empty() and str(args[0]) != "" else targets
	if not args.is_empty() and XTianqiEnemyLine.tail_done(user, skill, str(args[0])):
		return  # T993：改打我方全体的余波整招一次
	if list != targets and repeat_fixed():
		list = list.filter(func(x): return _group_once(x))
	if XXiaoyao.run_action_effect(self, args, list):
		return
	# T268 天启篇命运编织者：终极命运逐段换属性、副属性抬下限收窄浮动（XTianqiSkills.seg_view；别的招 seg_on 为假，原记录照用）
	var sk := XTianqiSkills.seg_view(user, skill, _seg_index()) if XTianqiSkills.seg_on(user, skill) else skill
	var form: Array = XTianqiWeakB2A.segment(self, sk, list) if skill.has(XTianqiWeakAffix.SHAPE) else []  # 天启篇弱者专属词条卡 2A（T882）：这一段换系数、属性、打谁
	if not form.is_empty():
		sk = form[0]
		list = form[1]
	var wsk := XTianqiWeakC2B.seg_view(sk, _seg_index()) if sk.has(XTianqiWeakAffix.SHAPE) else {}  # 弱者专属词条 伯伦希尔（T883）：多踢的几段另一份系数
	if not wsk.is_empty():
		sk = wsk
	_last_hit = false
	var whole := _phase != "target" and per_target > 1 and list == all_targets
	var per_set := XTianqiAttackLine.set_len(user, skill)
	var li := -1
	for t0 in list:
		li += 1
		var t = XTianqiWeakAffix.segment_target(logic, user, skill, t0) if t0 != null else null  # 天启篇弱者专属词条：引导者这一段前不合法回原目标、都不合法跳过
		if t == null:
			continue
		if not [9, 10].has(int(skill.get("scope", 0))) and not (XStateEffects.FIX_LOTUS_7303 and int(skill.get("id", 0)) == 7303):
			var wt = XTianqiWeakB1B.seg_redirect(logic, skill, t)  # 天启篇弱者专属词条 桑克莱「战象分三砸」：倒下的人剩的段转给名单里还站着的
			if wt != null:
				t = wt
			var turned = XTianqiAttackLine.redirect(logic, user, skill, t)  # T863 普攻转火（排在战真印之前）
			if turned != null:
				t = turned
			var rt = XTianqiQiyinEffects.seq_redirect(logic, user, skill, t)  # 天启篇战真印（T234）：已倒或 0 血挂 IMMORTAL 的，这一段转给另一个站着的敌人；不转为 null
			if rt != null:
				t = rt
			if t.is_dead():
				continue
		var prev_seg := logic._extra_seg
		var prev_rate := logic._extra_rate
		var at := li if whole else _ti if _phase == "target" else -1
		var rate := _extra_at(at)
		logic._extra_seg = int(sk.get("id", 0)) if rate > 0.0 else 0
		logic._extra_rate = rate
		logic._seg_set = _set_of(at, per_set)
		var prev_gear = logic._gear_seg_user
		logic._gear_seg_user = user if GEAR_SEG_NO_TP and GEAR_SEG_SKILLS.has(int(skill.get("id", 0))) and _in_gear_if() else null
		var got: Array = logic.mark_views(logic._invoke(user, sk, t).filter(func(x): return not (x is Dictionary and x.has("tail_void"))))
		logic._gear_seg_user = prev_gear
		logic._extra_seg = prev_seg
		logic._extra_rate = prev_rate
		logic._seg_set = 0
		for x in got:
			if x is Dictionary and x.get("type") == "hit" and is_same(x.get("user"), user) and not bool(x.get("missed", false)) and not bool(x.get("evaded", false)):
				_last_hit = true
		logs.append_array(got)


## 打完一套，再抽一套还活着的接在后面；抽不到就到此为止。前面的目标挂着 IMMORTAL 的话新抽到的也挂上（收尾时一起解除）
func _next_set() -> void:
	if all_targets.size() / set_size * XTianqiAttackLine.set_len(user, skill) >= per_target:
		return
	var immortal := all_targets.any(func(t): return t.immortal)
	for t in pick.call():
		for i in XTianqiAttackLine.set_len(user, skill):
			t.immortal = t.immortal or immortal
			all_targets.append(t)


## all_targets 的第 at 份是第几套（0 起）
func _set_of(at: int, per_set: int) -> int:
	if at < 0:
		return 0
	return at / set_size if set_size > 0 else at % per_target / per_set


## all_targets 的第 at 份是多打的那一段时的伤害比例，不是为 0
func _extra_at(at: int) -> float:
	var i := -1
	if at >= 0:
		var copy := at / set_size * XTianqiAttackLine.set_len(user, skill) if set_size > 0 else at % per_target
		i = copy - (per_target - extra_tail.size())
	return float(extra_tail[i]) if i >= 0 else 0.0


## T928（协调定）：启封里，本条 ACTION EFFECT 在「穿着某件装备才多打」的条件段里。这几段只加伤害，不再各回一次 TP
## （八倍镜让「死亡弹幕*灭」从回 25 变 40）。西游档恒 false
func _in_gear_if() -> bool:
	if not (user is XActor) or logic == null or logic.state == null or not XTianqi.active(logic.state):
		return false
	var st := []
	for i in mini(_line, _list.size()):
		var name := str(_list[i][0]).strip_edges().to_lower()
		if name.begins_with("if "):
			st.append(name.contains("user.hasweapon(") or name.contains("user.hasarmor("))
		elif name.begins_with("else") and not st.is_empty():
			st[-1] = false
		elif name == "end":
			st.pop_back()
	return st.has(true)


## 本条 ACTION EFFECT 在这一段指令表里是第几条（0 起，条件块里的也算）
func _seg_index() -> int:
	var n := 0
	for i in mini(_line, _list.size()):
		if str(_list[i][0]).to_upper() == "ACTION EFFECT":
			n += 1
	return n


## FIX_ALL_SCOPE_REPEAT：全体技能 target 段里整组写法的 ACTION EFFECT 要去重
func repeat_fixed() -> bool:
	return FIX_ALL_SCOPE_REPEAT and _phase == "target" and ALL_SCOPES.has(int(skill.get("scope", 0)))


## 本次 target 段里这一行还没打过 t：记下并返回 true
func _group_once(t) -> bool:
	if t == null:
		return true
	var k := "%d:%d" % [_line, t.get_instance_id()]
	if _group_hit.has(k):
		return false
	_group_hit[k] = true
	return true


func _seq_ce_enabled() -> bool:
	return SEQ_CE_CHECKPOINT and logic != null and logic.state != null and not XTianqi.active(logic.state)


func _sync_state_reserves() -> void:
	if not _seq_ce_enabled():
		return
	if logic.flush_seq_state_reserves():
		_pending_ce = true


func _checkpoint() -> void:
	if not _pending_ce or forcing or not _seq_ce_enabled():
		return
	_pending_ce = false
	var had_reserved := XBattleCommonEvent.direct_reserved(logic) > 0
	var ev := logic.run_seq_ce_checkpoint()
	if had_reserved or not ev.is_empty():
		XXiaoyao.invalidate_damage_cache(logic)
	if ev.is_empty():
		return
	if _seq_open:
		logs.append({"type": "seq_end"})
		_seq_open = false
	logs.append_array(ev)


## T707 R2：检查点事件插入后恢复外层 XSequencePlayer 续段；seq_resume 与 seq_phase 紧邻写入且早于 stream.gate()，
## 保证逐段流与同步结算都能识别续段入口并接续 player.feed。
func _open_seq_resume(phase: String, mid_phase: bool) -> void:
	logs.append({"type": "seq_resume", "user": user, "skill": skill, "after_finish": _performed_finish})
	var p := {"type": "seq_phase", "phase": phase, "empty": false}
	if mid_phase:
		p["resume"] = true
	logs.append(p)
	_seq_open = true
	_phase_entered = true


## YEP 在当前指令返回 false（交还下一帧）时，BattleManager.update 会先走 updateEvent()
func _yields_checkpoint(name: String, args: Array) -> bool:
	match name:
		"WAIT", "ANI WAIT", "ANIWAIT", "ANIMATION WAIT", \
		"WAIT FOR ANIMATION", "WAIT FOR EFFECT", "WAIT FOR MOVEMENT", \
		"WAIT FOR NEW LINE", "WAIT FOR POPUPS", "WAIT FOR FLOAT", \
		"WAIT FOR JUMP", "WAIT FOR OPACITY", "WAIT FOR CAMERA", "WAIT FOR ZOOM", \
		"CLEAR BATTLE LOG", "DISPLAY ACTION", \
		"FADE IN", "FADE OUT", "FLASH SCREEN", "TINT SCREEN", "SHAKE SCREEN", \
		"HIDE BATTLE HUD", "SHOW BATTLE HUD", \
		"COLLAPSE", "REFRESH STATUS", "REFRESH WINDOW":
			return true
		"PERFORM ACTION":
			return user is XActor
		"MOTION WAIT":
			var list := make_targets(str(args[0])) if not args.is_empty() else []
			return not list.is_empty() and list[0] is XActor
		"EVAL", "SCRIPT":
			return not args.is_empty()
	if name.begins_with("MOTION ") or name.begins_with("FACE ") or name.begins_with("FLOAT ") or name.begins_with("OPACITY "):
		return true
	return false


static func _ids(text: String) -> Array:
	return Array(text.split(",")).map(func(x): return int(x.strip_edges()))


## actionHpModify / actionMpModify / actionTpModify：变量写法在前（带 % 的变量写法因此永远走不到，照原样）
func _modify(kind: String, name: String, list: Array, spec := "") -> void:
	var change := 0.0
	var percent := false
	var m := RegEx.create_from_string("(?i)^" + kind + "[ ]([+-])(?:VARIABLE|VAR)[ ](\\d+)").search(name)
	if m:
		change = js_parse_int(logic.state.variable(int(m.get_string(2))))
		if m.get_string(1) == "-":
			change = -change
	else:
		m = RegEx.create_from_string("(?i)^" + kind + "[ ]([+-]\\d+)([%％])").search(name)
		if m:
			change = float(m.get_string(1).to_float())
			percent = true
		else:
			m = RegEx.create_from_string("(?i)^" + kind + "[ ]([+-]\\d+)").search(name)
			if not m:
				return
			change = m.get_string(1).to_float()  # parseInt(很长的数字串) 是大浮点数
	if change > 0.0:
		list = make_team(spec, list)  # T902 不合群
	# actionHp/MpModify 的最内层覆盖 processActionSequence 的 _targets 域。
	_resources.boss_output.enter_targets(user, list)
	for t in list:
		if XTianqiLedger.is_recast(logic) and is_same(t, user) and change < 0.0:
			continue  # T826：再释放不二次扣除施法者自身 HP／MP／TP
		if percent and change < 0.0 and kind == "HP" and XTianqiSkills.boss_pct_immune(user, t, int(skill.get("id", 0))):
			continue  # 天启篇：卡里按目标生命比例扣血的招对首领无效（曹操枭雄霸气、希格雯心意注射）
		if kind == "HP" and change < 0.0 and not is_same(t, user):  # T993：雷劫每人每次施放只扣一次；写死扣血的那条去掉
			var line_pct := XTianqiEnemyLine.seq_hp_pct(user, skill, t) if percent else -1
			if line_pct == 0 or (not percent and XTianqiEnemyLine.side(user, skill, "strip_seq_fixed_hp")):
				continue
			if line_pct > 0:
				change = -float(line_pct)
		var base: float = t.mhp if kind == "HP" else (t.mmp if kind == "MP" else t.max_tp())
		var v := js_parse_int(base * change * 0.01 if percent else change)
		if _phase == "target" and v > 0.0 and kind != "HP":
			v = XTianqiAttackLine.outer_gain(_extra_at(_ti), v)  # D567：外源多打的整套回一半
		if kind == "HP" and v < 0.0 and not percent and not is_same(t, user):  # T889（D511）：动作序列里写死扣多少血的过一次抗性（按生命比例的不过）
			var pass_mult := XTianqiResist.mech_rate(logic, user, t, "seq:%d" % int(skill.get("id", 0)))
			var dir_mult := XTianqiNoX6.actor_direct_mult(user, t) if absf(v) < 1e12 else 1.0  # T996：非即死固定扣血对齐敌人翻倍血量
			if pass_mult * dir_mult != 1.0:
				v = -maxf(1.0, floorf(-v * pass_mult * dir_mult))
		if logic.end_turn_audit and percent and kind == "HP" and t is XEnemy and v != 0.0:
			XTianqiHpAudit.note_target_dep_of(logic, t, "seq_hp_pct")
		var got := logic.sequence_gain(t, kind, v, user, _resources if kind in ["HP", "MP"] else null)
		if not (kind == "HP" and v > 0.0 and got == 0.0 and XTianqiCombat.HEAL_REC_UNIFY and XTianqiCombat.on(logic.state)):
			_gains.append([t, kind, got])
	_resources.boss_output.leave_action()


## JS parseInt(数字)：先转成字符串，绝对值 ≥ 1e21 时是指数写法，只取到小数点/e 之前（-1e+33 → -1）
static func js_parse_int(v: float) -> float:
	if absf(v) >= 1e21 or (absf(v) > 0.0 and absf(v) < 1e-6):
		var mantissa := absf(v) / pow(10.0, floorf(log(absf(v)) / log(10.0)))
		# log(10^n) 的舍入可能让指数少 1；规范化后再取首位。
		while mantissa >= 10.0:
			mantissa /= 10.0
		while mantissa < 1.0:
			mantissa *= 10.0
		return floorf(mantissa) * (-1.0 if v < 0 else 1.0)
	return floorf(absf(v)) * (-1.0 if v < 0 else 1.0)


## BattleManager.makeActionTargets（已移植并有规则参照的写法；其余暂为空表）
func make_targets(spec: String) -> Array:
	var s := XTianqiEnemyLine.seq_spec(user, skill, spec).to_upper()  # T993：原序列误写成打敌方自己的，启封改打我方
	var friends := logic.actors if user is XActor else logic.enemies
	var foes := logic.enemies if user is XActor else logic.actors
	match s:
		"SUBJECT", "USER":
			return [user]
		"TARGET", "TARGETS":
			return targets.filter(func(t): return t != null)
		"ACTORS", "EXISTING ACTORS", "ALIVE ACTORS":
			return logic.alive(logic.actors)
		"ACTORS ALL", "ALL ACTORS", "PARTY":
			return logic.actors.duplicate()
		"ENEMIES", "EXISTING ENEMIES", "ALIVE ENEMIES", "TROOP", "TROOPS":
			return logic.alive(logic.enemies)
		"ENEMIES ALL", "ALL ENEMIES":
			return logic.enemies.duplicate()
		"FRIEND", "FRIENDS", "ALLIES":
			return logic.alive(friends)
		"OPPONENT", "OPPONENTS", "RIVALS", "FOES":
			return logic.alive(foes)
		"ALL ALIVE":
			return logic.alive(logic.actors) + logic.alive(logic.enemies)
		"FIRST":
			return [targets[0]] if not targets.is_empty() and targets[0] != null else []
	for kind in ["ACTOR", "ENEMY"]:
		var m := RegEx.create_from_string(kind + "[ ](\\d+)").search(s)
		if m:
			var members: Array = logic.actors if kind == "ACTOR" else logic.enemies
			var at := int(m.get_string(1))
			if at < members.size() and (not members[at] is XEnemy or not members[at].hidden):
				return [members[at]]
	return []


## T902：脚本点名全队（不是技能自己的目标）给好处时，去掉烙印不合群的队友；点名单体、目标、自己的原样返回
const TEAM_SPECS := ["ACTORS", "EXISTING ACTORS", "ALIVE ACTORS", "ACTORS ALL", "ALL ACTORS", "PARTY", "FRIEND", "FRIENDS", "ALLIES", "ALL ALIVE"]


func make_team(spec: String, list: Array) -> Array:
	return XTianqiBrand.filter_team(logic, user, list) if TEAM_SPECS.has(spec.strip_edges().to_upper()) else list


# ---- 画面 ----
## 指令名里的对象（MOVE/FACE/FLOAT/JUMP/OPACITY 后面那段）与第一个参数，按执行当时的状态解析好（BattleManager.makeActionTargets）
func _visual_entry(name: String, args: Array) -> Dictionary:
	var e := {"type": "seq", "name": name, "args": args, "user": user, "targets": targets.filter(func(t): return t != null),
		"moves": logic.move_flags()}
	var m := RegEx.create_from_string("^(?:FACE|FLOAT|JUMP|MOVE|OPACITY)[ ](.*)$").search(name)
	if m:
		e.sub = visual_targets(m.get_string(1))
	if not args.is_empty():
		e.a0 = visual_targets(str(args[0]))
		# FACE …：朝向的参照组（FACE 目标 / AWAY FROM 目标）也按执行当时解析
		if name.begins_with("FACE "):
			var cmd := str(args[0]).to_upper()
			e.face_group = visual_targets(cmd.substr(10) if cmd.begins_with("AWAY FROM ") else cmd)
	return e


## YEP makeActionTargets 的全部写法（画面用；不改规则用的 make_targets）
func visual_targets(spec: String) -> Array:
	var s := XTianqiEnemyLine.seq_spec(user, skill, spec).strip_edges().to_upper()  # T993：动画跟着结算改
	var mine: Array = logic.actors if user is XActor else logic.enemies
	var foes: Array = logic.enemies if user is XActor else logic.actors
	var live := func(list: Array) -> Array: return logic.alive(list)
	var dead := func(list: Array) -> Array: return list.filter(func(b): return b.is_dead())
	var not_user := func(list: Array) -> Array: return logic.alive(list).filter(func(b): return b != user)
	match s:
		"SUBJECT", "USER": return [user]
		"TARGET", "TARGETS": return targets.filter(func(t): return t != null)
		"ACTORS", "EXISTING ACTORS", "ALIVE ACTORS": return live.call(logic.actors)
		"ACTORS ALL", "ALL ACTORS", "PARTY": return logic.actors.duplicate()
		"DEAD ACTORS", "DEAD ACTOR": return dead.call(logic.actors)
		"ACTORS NOT USER", "ACTORS NOT SUBJECT": return not_user.call(logic.actors)
		"ENEMIES", "EXISTING ENEMIES", "ALIVE ENEMIES", "TROOP", "TROOPS": return live.call(logic.enemies)
		"ENEMIES ALL", "ALL ENEMIES": return logic.enemies.duplicate()
		"DEAD ENEMIES", "DEAD ENEMY": return dead.call(logic.enemies)
		"ENEMIES NOT USER", "ENEMIES NOT SUBJECT", "TROOP NOT USER", "TROOP NOT SUBJECT": return not_user.call(logic.enemies)
		"FRIEND", "FRIENDS", "ALLIES": return live.call(mine)
		"ALL FRIENDS", "ALL ALLIES": return mine.duplicate()
		"DEAD FRIEND", "DEAD FRIENDS", "DEAD ALLIES": return dead.call(mine)
		"OPPONENT", "OPPONENTS", "RIVALS", "FOES": return live.call(foes)
		"ALL OPPONENTS", "ALL RIVALS", "ALL FOES": return foes.duplicate()
		"DEAD OPPONENT", "DEAD OPPONENTS", "DEAD RIVALS", "DEAD FOES": return dead.call(foes)
		"FRIENDS NOT USER", "ALLIES NOT USER": return not_user.call(mine)
		"ALL ALIVE": return live.call(mine) + live.call(foes)
		"ALL MEMBERS": return mine + foes
		"ALL DEAD": return dead.call(mine) + dead.call(foes)
		"ALL NOT USER": return not_user.call(mine) + not_user.call(foes)
		"FOCUS", "PARTICIPANTS":
			var list := targets.filter(func(t): return t != null)
			if not list.has(user):
				list.append(user)
			return list
		"NOT FOCUS", "NONPARTICIPANTS":
			# 倒下的敌人不算（侧视敌人倒下后仍显示的除外，这里没有）；倒下的角色仍算
			return (mine + foes).filter(func(b): return b != user and not targets.has(b) and (b.is_alive() or b is XActor))
		"FIRST":
			return [targets[0]] if not targets.is_empty() and targets[0] != null else []
	var m := RegEx.create_from_string("^ACTOR[ ](\\d+)").search(s)
	if m:
		var i := int(m.get_string(1))
		return [logic.actors[i]] if i < logic.actors.size() else []
	m = RegEx.create_from_string("^ENEMY[ ](\\d+)").search(s)
	if m:
		var i := int(m.get_string(1))
		return [logic.enemies[i]] if i < logic.enemies.size() else []
	m = RegEx.create_from_string("(?:FRIEND|ALLY)[ ](\\d+)").search(s)
	if m:
		var i := int(m.get_string(1))
		return [mine[i]] if i < mine.size() else []
	m = RegEx.create_from_string("(?:OPPONENT|FOE|RIVAL)[ ](\\d+)").search(s)
	if m:
		var i := int(m.get_string(1))
		return [foes[i]] if i < foes.size() else []
	m = RegEx.create_from_string("(?:CHAR|CHARA|CHARACTER)[ ](\\d+)").search(s)
	if m:
		return logic.actors.filter(func(a): return (a as XActor).actor_id == int(m.get_string(1)))
	return []


# ---- 条件 ----
## 正式版 eval(text) 的白名单翻译：按 &&、|| 拆开（无括号嵌套），逐项求值；出错（原版抛异常）整体为假。
func eval_condition(raw: String):
	var text := raw
	var c := text.find("//")
	if c >= 0:
		text = text.substr(0, c)
	text = text.strip_edges()
	var ors := text.split("||")
	var any := false
	for part in ors:
		var all := true
		for atom in part.split("&&"):
			var v = _atom(atom.strip_edges())
			if v == null:
				return false
			if not v:
				all = false
		if all:
			any = true
	return any


## 学过没有。启封里封印着的秘籍不生效，招式按没学算（追加段不放、附带状态不挂，T949）；认这场战斗自己的存档，不看当前存档；西游档 is_sealed 恒为 false
func _knows(a: XActor, id: int) -> bool:
	return a.skill_ids.has(id) and not XTianqiSecrets.is_sealed(a, id, logic.state if logic != null else null)


func _atom(a: String):
	var target: XBattler = targets[0] if not targets.is_empty() else null
	var m: RegExMatch
	m = _re("^(user|target)\\._skills\\.includes\\((\\d+)\\)$").search(a)
	if m:
		var b := _who(m.get_string(1), target)
		if not (b is XActor):
			return null
		return _knows(b, int(m.get_string(2)))
	m = _re("^user\\.hasSkill\\((\\d+)\\)$").search(a)
	if m:
		if not (user is XActor):
			return null
		return _knows(user, int(m.get_string(1)))
	m = _re("^user\\.has(Armor|Weapon)\\(\\$data(Armors|Weapons)\\[(\\d+)\\]\\)$").search(a)
	if m:
		if not (user is XActor):
			return null
		return (user as XActor).has_base_equip("armor" if m.get_string(1) == "Armor" else "weapon", int(m.get_string(3)))
	m = _re("^user\\.attackMotion\\(\\)\\s*(!==|===|!=|==)\\s*'(\\w+)'$").search(a)
	if m:
		var eq: bool = attack_motion(user) == m.get_string(2)
		return not eq if m.get_string(1).begins_with("!") else eq
	m = _re("^(user|target)\\._states\\.includes\\((\\d+)\\)$").search(a)
	if m:
		var b := _who(m.get_string(1), target)
		return null if b == null else b.state_ids.has(int(m.get_string(2)))
	m = _re("^user\\.friendsUnit\\(\\)\\.aliveMembers\\(\\)\\[(\\d+)\\]\\.isStateAffected\\((\\d+)\\)$").search(a)
	if m:
		var alive := logic.alive(logic.actors if user is XActor else logic.enemies)
		var i := int(m.get_string(1))
		if i >= alive.size():
			return null
		return (alive[i] as XBattler).is_state_affected(int(m.get_string(2)))
	m = _re("^user\\.friendsUnit\\(\\)\\.aliveMembers\\(\\)\\[(\\d+)\\]\\s*!=\\s*user$").search(a)
	if m:
		var alive := logic.alive(logic.actors if user is XActor else logic.enemies)
		var i := int(m.get_string(1))
		return true if i >= alive.size() else alive[i] != user
	m = _re("^user\\.friendsUnit\\(\\)\\.aliveMembers\\(\\)\\.length\\s*(>=|<=|>|<|==|===)\\s*(\\d+)$").search(a)
	if m:
		return _compare(float(logic.alive(logic.actors if user is XActor else logic.enemies).size()), m.get_string(1), float(m.get_string(2)))
	m = _re("^(user|target)\\.states\\(\\)\\.length\\s*(>=|<=|>|<|==|===)\\s*(\\d+)$").search(a)
	if m:
		var b := _who(m.get_string(1), target)
		return null if b == null else _compare(float(b.states().size()), m.get_string(2), float(m.get_string(3)))
	# 新源 v0.62.x 舍身剑等：`user.hp < user.mhp * 0.5`（右边能力值乘常数；JS 按 double 算）
	m = _re("^(user|target)\\.(agi|atk|def|mat|mdf|luk|hp|mp|mhp|mmp|tp)\\s*(>=|<=|>|<|==|===)\\s*(user|target)\\.(agi|atk|def|mat|mdf|luk|hp|mp|mhp|mmp|tp)\\s*\\*\\s*(\\d+(?:\\.\\d+)?)$").search(a)
	if m:
		var lb := _who(m.get_string(1), target)
		var rb2 := _who(m.get_string(4), target)
		if lb == null or rb2 == null:
			return null
		if logic.end_turn_audit:
			if lb is XEnemy and m.get_string(2) in ["hp", "mhp"]:
				XTianqiHpAudit.note_target_dep_of(logic, lb, "seq_cond_hp")
			if rb2 is XEnemy and m.get_string(5) in ["hp", "mhp"]:
				XTianqiHpAudit.note_target_dep_of(logic, rb2, "seq_cond_hp")
		return _compare(float(lb.get(m.get_string(2))), m.get_string(3), float(rb2.get(m.get_string(5))) * float(m.get_string(6)))
	m = _re("^(user|target)\\.(agi|atk|def|mat|mdf|luk|hp|mp|mhp|mmp|tp)\\s*(>=|<=|>|<|==|===)\\s*(user|target)?\\.?(agi|atk|def|mat|mdf|luk|hp|mp|mhp|mmp|tp)?(\\d+(?:\\.\\d+)?)?$").search(a)
	if m:
		var left := _who(m.get_string(1), target)
		if left == null:
			return null
		if logic.end_turn_audit and left is XEnemy and m.get_string(2) in ["hp", "mhp"]:
			XTianqiHpAudit.note_target_dep_of(logic, left, "seq_cond_hp")
		var right: float
		if m.get_string(6) != "":
			right = float(m.get_string(6))
		else:
			var rb := _who(m.get_string(4), target)
			if rb == null or m.get_string(5) == "":
				return null
			if logic.end_turn_audit and rb is XEnemy and m.get_string(5) in ["hp", "mhp"]:
				XTianqiHpAudit.note_target_dep_of(logic, rb, "seq_cond_hp")
			right = float(rb.get(m.get_string(5)))
		return _compare(float(left.get(m.get_string(2))), m.get_string(3), right)
	if a == "true":
		return true
	if a == "false":
		return false
	unknown.append(a)
	return null


func _who(name: String, target: XBattler) -> XBattler:
	return user if name == "user" else target


static func _compare(l: float, op: String, r: float) -> bool:
	match op:
		">=": return l >= r
		"<=": return l <= r
		">": return l > r
		"<": return l < r
	return l == r


static func _re(p: String) -> RegEx:
	return RegEx.create_from_string(p)


## YEP_BattleEngineCore Game_Actor.attackMotion：第一把武器的武器类型 → System attackMotions 的 type（0 突刺 1 挥舞 2 射击）；
## 敌人与无对应类型时为 thrust。
static func attack_motion(b: XBattler) -> String:
	if b is XEnemy:  # Game_Enemy.attackMotion：SV 敌人读 <Sideview Weapon>／Attack Motion，其余 thrust
		var ev := XSvEnemy.attack_visual(b as XEnemy)
		return ev.motion if ev.motion != "" else "thrust"
	if not (b is XActor):
		return "thrust"
	var w := (b as XActor).first_weapon()
	var wtype := int(w.get("wtypeId", 0)) if not w.is_empty() else 0
	var motions: Array = XDB.system().get("attackMotions", [])
	if wtype < 0 or wtype >= motions.size() or not motions[wtype] is Dictionary:
		return "thrust"
	return ["thrust", "swing", "missile"][clampi(int(motions[wtype].get("type", 0)), 0, 2)]
