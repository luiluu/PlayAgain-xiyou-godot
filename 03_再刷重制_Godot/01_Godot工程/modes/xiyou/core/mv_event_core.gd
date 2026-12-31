class_name MVEventCore
extends RefCounted
## 地图与战斗共用的游标式事件解释器核心（Game_Interpreter 的指令语义只写这一份）。
## advance() 从游标处一直执行到需要外部处理为止，返回请求：
##   {kind: "done"}                          本列表（含公共事件子游标）执行完
##   {kind: "message", msg}                  显示文字／选项／数值输入；处理完调 waiting_frame().resume(应答)
##   {kind: "command", command}              宿主指令（地图：场所移动、战斗、商店、脚本…）；处理完调 waiting_frame().resume(go)
##   以及子类自己的请求（战斗的 forced_action，见 XBattleEventRunner）。
## 公共事件（117）同 MV 的 _childInterpreter 建子游标，子游标发出的请求原样向上传，waiting_frame() 是发出请求的那一层。
## 请求字典里不放游标自己（挂起的协程带着它会让宿主先释放时游标留在内存里）。
## 环境相关的部分是虚函数：_execute_env（本核心不认的指令）、_condition_env、_game_data、_party_members、
## _change_actor_state、_plugin_env、_data_changed、_treasure_popup、_make_child、_map_id、_event_id。
## 地图的 MVInterpreter 在外面包一层 await；战斗的 XBattleEventRunner 由 XBattleLogic 逐步推进。

## 会让 MV 解释器等待（或在消息忙时停住）的指令：执行前先显示待显示的文字
const FLUSH_BEFORE := [101, 102, 103, 104, 201, 205, 217, 221, 222, 230, 261, 301, 302, 303, 353, 354]
## 勾了「等待」才等的指令 → 等待参数下标（225 画面震动 wait(时间)；212 显示动画、213 显示气泡 [角色, 编号, 等待]，
## command212／213 只在勾了等待时 setWaitMode，不勾时接着执行，后面不等待的指令（如 355 提示）先于待显示的文字出现：
## Map004 事件 69「+10级」316 → 212 → 355 原版先 toast 后升级文字，rules-fix9 实测）。把 212、213 移回 FLUSH_BEFORE 即恢复旧的一律先出文字。
const FLUSH_IF_WAIT := {225: 3, 212: 2, 213: 2}
## 只是续行、注释或分支结尾，执行时什么也不做
const PASS_CODES := [401, 405, 408, 655, 404, 412, 604, 0, 108, 505]
## O-100：大厅「更改形象80」（CE463）最后一条 322 写的是 93 号（炭治郎），图像却是天虎令的（与招募天虎令 CE1405 给 104 号的相同），
## 原版用过后炭治郎变成天虎令的样子、天虎令不变。改成写给 104 号。键「公共事件:角色」；设为空字典 {} 恢复原版。
const ACTOR_IMAGE_FIX := {"463:93": 104}
## O-236：新源 v0.62.12 的流萤运行时（installLiuyingRuntime）把 Game_Actor.changeLevel 包成只传 level，
## 316 增减等级勾的「显示升级」被丢掉，原版不再出「升到了 等级」文字（v0.28 有；大厅 EV69 实测）。默认照旧显示，设 false 回到新源原版。
static var LEVEL_UP_SHOW_316 := true
static var skip_common_events := []   # 原为 [1386]（战斗背景，首期无对应系统）：283 更改战斗背景已有宿主入口，events5 起不再跳过
## 对照工具用：全部解释器（含公共事件子游标、战斗事件）合计最多执行的指令数，0 为不限；超过就停止并置 aborted
static var max_steps := 0
static var steps := 0
static var aborted := false
## 对照工具用：≥0 时随机数固定为该值（同参照引擎把 Math.random 固定），默认 −1 不固定
static var fixed_random := -1.0
## 对照工具用：不空时随机数按这串循环取（优先于 fixed_random；随机伙伴要重抽到不重复，固定一个值会死循环），_sequence_at 是下一个
static var random_sequence: Array = []
static var _sequence_at := 0


static func _next_fixed() -> float:
	if not random_sequence.is_empty():
		_sequence_at += 1
		return float(random_sequence[(_sequence_at - 1) % random_sequence.size()])
	return fixed_random

## No-state tooling fallback stays independent of presentation/global RNG.
static var _fallback_random := XRandomStream.create(XRandomStream.fresh_seed(), "world")

static func _world(owner: XState) -> XRandomStream:
	var s := owner if owner != null else XState.current
	return s.world_random() if s != null else _fallback_random

## MV Math.random()
static func random_float(owner: XState = null) -> float:
	return _next_fixed() if fixed_random >= 0.0 or not random_sequence.is_empty() else _world(owner).next_float("event_random")


## MV Math.randomInt(hi − lo + 1) + lo
static func random_int(lo: int, hi: int, owner: XState = null) -> int:
	if fixed_random >= 0.0 or not random_sequence.is_empty():
		return lo + floori((hi - lo + 1) * _next_fixed())
	return _world(owner).next_int_inclusive(lo, hi, "event_random_int")


var list: Array = []
var index := 0
var _branch := {}
var _depth := 0
var skipped: Array = []        # [{code, text}]
## 作为公共事件子游标运行时的公共事件 ID（顶层为 0）
var common_id := 0
## $gameMessage 里还没显示的文字（升级提示等由指令直接 add 的）：到下一个会等待的指令或事件结束时一起显示，
## 同 MV 消息窗在解释器下一次等待时才出现（等级提升各人之间以 \f 分页）。父子游标共用同一个数组。
var pending_lines: Array = []
## installV010UsabilityRuntime：宝箱收获（见 MVInterpreter）；不在宝箱里为 null。父子共用。
var receipt = null
## 本游标最近一条 125～128 的实际所得 {kind, id, amount}（CodexV010Fixes.awardQuantity）
var last_gain := {}
## Result of the most recent313 command; owns no battler/context references.
var last_state_operation := {}
var _child: MVEventCore = null
## 子游标是 setup_child 从外面装上的、本层游标已在下一条：子游标跑完不再前进
var _child_resumes_here := false
## 宿主指令回 false（全军覆没、回标题）后置位；父游标见子游标 halted 也跟着结束
var halted := false
## 正在等待的应答："" 不在等待、"message" 文字、"choice" 选项（_wait_arg＝缩进）、"number" 数值（_wait_arg＝变量）、
## "flush" 待显示文字（应答后不前进）、"command" 宿主指令
var _wait := ""
var _wait_arg = null
## installCasinoBatchRuntime（XCasinoBatch）批量抽奖里整条跑的抽奖公共事件：本抽的记录 {second}，不在批量里为 null。
## 批量时文字（101＋401）跳过、选项（102）选第 0 项、待显示文字不在中途显示；子游标（117、setup_child）跟着带上
var casino_draw = null
## 批量抽奖最外层的那条：缩进 5 的选项记「二阶段」，212 显示动画、230 等待直接跳过（子游标不带）
var casino_root := false
## 抽奖类公共事件（XLotteryRework.EVENTS）里运行时为该事件号，子游标跟着带上；不在抽奖里为 0
var lottery_id := 0
## T055：本游标（存档公共事件 1 的子游标）里的存档要按这些变量的偏移写 {变量: 加多少}，见 XDungeon.save_bias；平时为空
var save_bias := {}
## T446 P3-2：刚被秘籍格拦下的 318 指令位置，用于抑制紧随其后的伪成功 $.toaster（如 CE 1626「融合成功」）
var _secret_blocked_index := -10
## T956 返修 2/3：启封心法 402 路线事务快照与本次物品预约退书凭证（绝不透传给 117 子游标；西游档恒为空）
var _xinfa_tx := {}
var item_use_refund := {}
## T958 P2-4：已经玩家确认消耗专属装备的连续扣料段末尾指令索引（<= 它时 127/128 减装备走已确认放行，不再重复弹框）
var _gear_spend_ok_until := -1


func state() -> XState:
	return XState.current


## 战斗宿主透传本场规则流；地图保留 fixed_random 的参照接口。
func rule_random() -> XRandomStream:
	return null


func _variable_random(lo: int, hi: int) -> int:
	if lottery_id != 0:
		var r := XLotteryRework.remap(lottery_id, lo, hi, state())
		lo = r[0]
		hi = r[1]
		if XLotteryRework.SAVED_STREAM and fixed_random < 0.0 and random_sequence.is_empty() and state() != null:
			return XLotteryRework.roll(state(), lo, hi)
	var stream := rule_random()
	return stream.next_int_inclusive(lo, hi, "event_variable", _random_event_key()) if stream != null else random_int(lo, hi, state())


func _random_event_key() -> String:
	return ""


## 执行到下一个需要外部处理的地方（见文件头）。还在等应答时调用返回 {kind: "waiting"}。
func advance() -> Dictionary:
	while true:
		if _child != null:
			var r := _child.advance()
			if r.kind != "done":
				return r
			skipped.append_array(_child.skipped)
			if _child.halted:
				# 全军覆没（301 战败不可败）／回标题：整串事件到此为止，不接着跑上层（地图事件、上一级公共事件）后面的指令；
				# 参照引擎 SceneManager.goto 离开地图场景，父解释器不会再往下走
				halted = true
				index = list.size() - 1
				_child_resumes_here = false
			_child = null
			if not _child_resumes_here:
				index += 1
			_child_resumes_here = false
			continue
		if _wait != "":
			return {"kind": "waiting"}
		if not _xinfa_tx.is_empty():
			var at_end := index >= list.size() or aborted or halted
			var left_branch := (not at_end) and int(list[index].get("indent", 0)) <= int(_xinfa_tx.indent)
			if at_end or left_branch:
				var tx := _xinfa_tx
				_xinfa_tx = {}
				XTianqiSecrets.xinfa_commit(state(), tx)
		if index >= list.size() or aborted:
			if _depth == 0 and not pending_lines.is_empty():
				return _flush_request()
			return {"kind": "done"}
		var c: Dictionary = list[index]
		if not pending_lines.is_empty() and casino_draw == null and _waits(c):
			return _flush_request()
		if max_steps > 0:
			steps += 1
			if steps > max_steps:
				aborted = true
				continue
		var r = _execute(c)
		if r == null or (r is bool and r):
			index += 1
		elif r is bool:
			index = list.size()
		elif r is Dictionary:
			if r.kind == "child":
				continue
			return r
	return {"kind": "done"}


## 这条指令会让 MV 解释器等待：先显示待显示的文字
static func _waits(c: Dictionary) -> bool:
	var code := int(c.code)
	if FLUSH_IF_WAIT.has(code):
		var p: Array = c.parameters
		return p.size() > FLUSH_IF_WAIT[code] and bool(p[FLUSH_IF_WAIT[code]])
	return FLUSH_BEFORE.has(code)


## 外部处理完本层发出的请求后调用：选项结果、数值、宿主指令是否继续（false 结束本列表）
func resume(response = null) -> void:
	var w := _wait
	_wait = ""
	match w:
		"", "flush":
			return
		"choice":
			_branch[int(_wait_arg)] = int(response) if response != null else 0
		"gear_confirm":
			var info: Dictionary = _wait_arg
			if int(response) == 0:
				_gear_spend_ok_until = maxi(_gear_spend_ok_until, int(info.get("end_idx", index)))
				return  # 保持当前 index，下一轮 advance 按原顺序执行整段扣料
			XToast.show_text("已取消，未消耗带专属词条的装备。")
			halted = true
			index = list.size()
			return
		"number":
			state().set_variable(int(_wait_arg), int(response) if response != null else 0)
		"command":
			if response is bool and not response:
				halted = true
				index = list.size()
				return
	index += 1


## 正在等应答的那一层（公共事件子游标里发出的请求由子游标应答）
func waiting_frame() -> MVEventCore:
	if _child != null and _child.is_waiting():
		return _child.waiting_frame()
	return self


func is_waiting() -> bool:
	return _wait != "" or (_child != null and _child.is_waiting())


func _request(kind: String, wait: String, data: Dictionary, arg = null) -> Dictionary:
	_wait = wait
	_wait_arg = arg
	data.kind = kind
	return data


func _flush_request() -> Dictionary:
	var lines := pending_lines.map(func(t): return message_text(str(t)))
	pending_lines.clear()
	return _request("message", "flush", {"msg": {"face": "", "index": 0, "background": 0, "position": 2, "lines": lines}})


## installDisplayPreferencesRuntime 包 Game_Message.add：进消息的每行先把「全伤」「全伤害」写成「全属性伤害」（CodexDisplay.text，
## 2026-10-11 起；选项 setChoices 不包）。原来漏了，CE1441 破阵·投影说明显示「全伤+1500%」（八戒 interp1 i1 变体对照发现）
static var _full_dmg: RegEx
static func message_text(t: String) -> String:
	if not t.contains("全伤"):
		return t
	if _full_dmg == null:
		_full_dmg = RegEx.create_from_string("全伤(?:害)?")
	return _full_dmg.sub(t, "全属性伤害", true)


## Game_Message.newPage：已有文字时给最后一行加 \f
func new_page() -> void:
	if not pending_lines.is_empty():
		pending_lines[pending_lines.size() - 1] = str(pending_lines[-1]) + "\f"


func _skip_branch() -> void:
	var indent := int(list[index].get("indent", 0))
	while index + 1 < list.size() and int(list[index + 1].get("indent", 0)) > indent:
		index += 1


## T958 P2-4：这一条是否是扣料指令（125 减钱、126 减物品、127/128 减武器/护甲）
static func _is_spend_cmd(c: Dictionary) -> bool:
	var code := int(c.get("code", 0))
	var p: Array = c.get("parameters", [])
	if code == 125 and p.size() >= 1:
		return int(p[0]) == 1
	if code in [126, 127, 128] and p.size() >= 2:
		return int(p[1]) == 1
	return false


## T958 P2-4：连续扣料段中间允许跳过的不改结果纯显示／音频／注释／等待类指令
static func _is_spend_noop_cmd(code: int) -> bool:
	return code in [0, 108, 408, 212, 213, 221, 222, 223, 224, 225, 230, 241, 242, 243, 244, 245, 246, 249, 250, 251]


## T958 P2-4：从 from_idx 往后扫描同一缩进连续的扣料指令，累计每个 (kind, gid) 需扣数量并收集会被动到的带弱者专属装备
func _peek_spend_exclusives(from_idx: int) -> Dictionary:
	var base_indent := int(list[from_idx].get("indent", 0))
	var need_order := []
	var need_map := {}  # "weapon:1415" -> {kind, gid, n}
	var end_idx := from_idx
	var i := from_idx
	while i < list.size():
		var c: Dictionary = list[i]
		if int(c.get("indent", 0)) != base_indent:
			break
		var code := int(c.get("code", 0))
		if _is_spend_cmd(c):
			end_idx = i
			if code in [127, 128]:
				var p: Array = c.get("parameters", [])
				var kind := "weapon" if code == 127 else "armor"
				var gid := int(p[0])
				var n := _operand(int(p[2]), int(p[3]))
				var key := "%s:%d" % [kind, gid]
				if not need_map.has(key):
					need_order.append(key)
					need_map[key] = {"kind": kind, "gid": gid, "n": 0}
				need_map[key].n = int(need_map[key].n) + n
			i += 1
			continue
		if _is_spend_noop_cmd(code):
			i += 1
			continue
		break
	var items := []
	for key in need_order:
		var row: Dictionary = need_map[key]
		for e in XGearSpend.exclusive_in_take(state(), str(row.kind), int(row.gid), int(row.n)):
			if not items.any(func(x): return is_same(x, e)):
				items.append(e)
	return {"end_idx": end_idx, "items": items}


## 返回 null／true 前进到下一条；false 结束本列表；字典为请求（见 advance）
func _execute(c: Dictionary):
	var p: Array = c.get("parameters", [])
	var indent := int(c.get("indent", 0))
	var code := int(c.code)
	if _gear_spend_ok_until >= 0 and index > _gear_spend_ok_until:
		_gear_spend_ok_until = -1
	if casino_draw == null and _is_spend_cmd(c) and index > _gear_spend_ok_until and XGearSpend.on(state()):
		var scan := _peek_spend_exclusives(index)
		var exc: Array = scan.items
		if not exc.is_empty():
			var msg := {"face": "", "index": 0, "background": 0, "position": 2, "lines": Array(XGearSpend.exclusive_confirm_body(state(), exc).split("\n"))}
			_choice_params(msg, [["确认消耗", "取消"], 1, 1, 2, 0])
			return _request("message", "gear_confirm", {"msg": msg}, {"end_idx": int(scan.end_idx)})
	if casino_draw != null:
		match code:
			101:
				while index + 1 < list.size() and int(list[index + 1].code) == 401:
					index += 1
				return null
			102:
				if casino_root and indent == 5:
					casino_draw.second = true
				_branch[indent] = 0
				return null
			212, 230:
				if casino_root:
					return null
	if code == 355 and XAbyssMerchant.extra_reward(state(), str(p[0])):  # T928：启封里补的那条换成整份通关奖励 CE1439
		code = 117
		p = [XAbyssMerchant.REWARD_EVENT]
	match code:
		101:
			# MV command101：文字、紧跟的选项/数值输入合成一条消息
			var msg := {"face": str(p[0]), "index": int(p[1]), "background": int(p[2]) if p.size() > 2 else 0,
				"position": int(p[3]) if p.size() > 3 else 2, "lines": []}
			while index + 1 < list.size() and int(list[index + 1].code) == 401:
				index += 1
				msg.lines.append(message_text(XLotteryRework.text(lottery_id, str(list[index].parameters[0]), state()) if lottery_id != 0 else str(list[index].parameters[0])))
			msg = XTianqiSect.rewrite_message(state(), _map_id(), _event_id(), msg)
			msg = XTianqiHallText.rewrite_message(state(), _map_id(), _event_id(), msg)
			msg = XTianqiWeaponRework.rewrite_message(state(), _map_id(), _event_id(), msg)  # T771 一护剧情里问斩月在不在背包的台词
			msg = XTianqiMaSpar.rewrite_message(state(), _map_id(), _event_id(), msg)  # T880 主席、勇者之塔入口补建议层数
			if index + 1 < list.size() and int(list[index + 1].code) == 102:
				index += 1
				_merge_choices(index)
				_choice_params(msg, list[index].parameters)
				msg = XTianqiHallText.rewrite_choices(state(), _map_id(), _event_id(), msg)
				return _request("message", "choice", {"msg": msg}, int(list[index].indent))
			elif index + 1 < list.size() and int(list[index + 1].code) == 103:
				index += 1
				return _number_request(msg, list[index].parameters)
			return _request("message", "message", {"msg": msg})
		102:
			var msg := {}
			_merge_choices(index)
			_choice_params(msg, list[index].parameters)
			msg = XTianqiHallText.rewrite_choices(state(), _map_id(), _event_id(), msg)
			return _request("message", "choice", {"msg": msg}, indent)
		103:
			return _number_request({}, p)
		402:
			if _branch.get(indent) != int(p[0]):
				_skip_branch()
			elif common_id > 0 or (p.size() > 1 and str(p[1]).contains("心法")):
				var allow_meta := _depth == 0 and _event_id() == 0 and item_use_refund.is_empty()
				var ref_ctx := item_use_refund if (_depth == 0 and _event_id() == 0) else {}
				_xinfa_tx = XTianqiSecrets.xinfa_begin(state(), common_id, list, index, int(p[0]), indent, ref_ctx, allow_meta)
		403:
			if _branch.get(indent) != -2:
				_skip_branch()
		111:
			var ok := _condition(p)
			_branch[indent] = ok
			if not ok:
				_skip_branch()
		411:
			if _branch.get(indent) != false:
				_skip_branch()
		112:
			pass
		413:
			# 回到对应的循环开始
			var i := index
			while i > 0:
				i -= 1
				if int(list[i].code) == 112 and int(list[i].indent) == indent:
					index = i
					break
		113:
			while index + 1 < list.size():
				index += 1
				if int(list[index].code) == 413 and int(list[index].indent) < indent:
					break
		115:
			return false
		117:
			var ce_id := int(p[0])
			if skip_common_events.has(ce_id):
				skipped.append({"code": 117, "text": "公共事件 %d（首期跳过）" % ce_id})
			else:
				var ce := XDB.rec("CommonEvents", ce_id)
				if not ce.is_empty() and _depth < 30:
					var run_list := XTianqiCountFix.event_list(state(), ce_id, XTianqiOldSkills.edit(ce_id, ce.get("list", [])))  # T847：启封按背包实有数重读持有数；T1025：事件里再调的公共事件也用老招改写后的指令
					_child = _make_child(XTianqiDrop.boss_event_list(state(), ce_id, run_list))  # T830-C5：启封档的副本首领附加
					_child._depth = _depth + 1
					_child.common_id = ce_id
					_child.lottery_id = ce_id if XLotteryRework.is_lottery(ce_id) else lottery_id
					_child.pending_lines = pending_lines
					_child.receipt = receipt
					_child.casino_draw = casino_draw
					_child.save_bias = XDungeon.save_bias(list, index, ce_id)
					return {"kind": "child"}
		118:
			pass
		119:
			# 跳转标签（Game_Interpreter.command119 / jumpTo）：找同名标签，分支记录按缩进清空
			for i in range(list.size()):
				if int(list[i].code) == 118 and str(list[i].parameters[0]) == str(p[0]):
					_branch.clear()
					index = i
					break
		121:
			for id in range(int(p[0]), int(p[1]) + 1):
				state().set_switch(id, int(p[2]) == 0)
			_data_changed()
		122:
			_set_variables(p)
			_data_changed()
		123:
			if _event_id() > 0:
				state().set_self_switch(_map_id(), _event_id(), str(p[0]), int(p[1]) == 0)
				_data_changed()
		125:
			var v := _operand(int(p[1]), int(p[2]))
			var before := state().gold
			state().gain_gold(v if int(p[0]) == 0 else -v)
			_treasure_popup({}, v if int(p[0]) == 0 else -v)
			_record_gain("gold", 0, state().gold - before, str(XDB.system().get("currencyUnit", "")))
		126:
			var n := _operand(int(p[2]), int(p[3]))
			var iid := int(p[0])
			if int(p[1]) == 0 and n > 0:
				iid = XTianqiSlotSwap.event_item(state(), iid)  # T868：只教被藏配方的图纸换成同价材料
			var before := state().item_count(iid)
			var got := state().gain_item(iid, n if int(p[1]) == 0 else -n)
			if XTianqi.active(state()) and int(p[1]) == 0 and n > 0:
				if got > 0:  # T688 天启篇：弹窗按实际进包数；被挡下（宠物道具、号角、下架丹药）就不弹
					_treasure_popup(XDB.rec("Items", iid), got)
			else:
				_treasure_popup(XDB.rec("Items", iid), n if int(p[1]) == 0 else -n)
			_record_gain("item", iid, state().item_count(iid) - before, str(XDB.rec("Items", iid).get("name", "")))
			_data_changed()
		127, 128:
			var n := _operand(int(p[2]), int(p[3]))
			var kind := "weapon" if code == 127 else "armor"
			var gid := int(p[0])
			var swap := XTianqiSlotSwap.swap(state(), gid) if kind == "armor" and int(p[1]) == 0 and n > 0 else []  # T868：启封没有的栏位装备
			if not swap.is_empty() and swap[0] == "item":
				var got := state().gain_item(int(swap[1]), n * int(swap[2]))
				if got > 0:
					_treasure_popup(XDB.rec("Items", int(swap[1])), got)
				_record_gain("item", int(swap[1]), got, str(XDB.rec("Items", int(swap[1])).get("name", "")))
				_data_changed()
				return
			if not swap.is_empty():
				gid = int(swap[1])
			if int(p[1]) == 0 and n > 0:
				gid = XTianqiWeaponRework.event_weapon(state(), kind, gid)  # T771 启封撤专武
			var src := "event|%d|%d|%d|%s:%d" % [_map_id(), _event_id(), common_id, kind, gid]
			var rec := XDB.rec("Weapons" if code == 127 else "Armors", gid)
			var had := state().gear_count(kind, gid)
			if int(p[1]) == 1 and index <= _gear_spend_ok_until and XGearSpend.on(state()):
				XGearSpend.run_with_exclusive(func(): state().gain_gear(kind, gid, -n, src))
			else:
				state().gain_gear(kind, gid, n if int(p[1]) == 0 else -n, src)  # 来源键（XTianqiRandom.on_register）
			if int(p[1]) == 1 and XGearSpend.on(state()):
				n = had - state().gear_count(kind, gid)  # T854：锁定、本命没扣的不弹「失去」
			if not (int(p[1]) == 1 and n == 0 and XGearSpend.on(state())) and not (int(p[1]) == 0 and n > 0 and XTianqiWeaponRework.blocks_gear(state(), kind, gid)):  # T771：没给就不弹「获得」
				_treasure_popup(rec, n if int(p[1]) == 0 else -n)
			# 装备都是独立物品（YEP_ItemCore）：原版按数据库原件数 $gameParty.numItems 计，所得恒为 0，不进宝箱收获
			_record_gain(kind, int(p[0]) if swap.is_empty() else gid, 0, str(rec.get("name", "")))
		129:
			if int(p[1]) == 0:
				state().add_actor(int(p[0]), _notice)  # 超强者在地狱以下不入队：提示走本解释器（地图为宿主提示）
			else:
				state().remove_actor(int(p[0]))
			_data_changed()
		261:
			# 播放电影 [文件名]（CE1514／1516 宇智波鼬的「血轮眼开」「幻术世界」）：command261 等文字放完才放（FLUSH_BEFORE），
			# 解释器等到片子放完（waitMode 'video'）。画面交给环境：地图宿主 play_movie、战斗记 movie 记录，都由 XMoviePlayer 放
			if str(p[0]) != "":
				return _play_movie(str(p[0]))
		323:
			# 更改载具图像 [载具, 行走图, 序号]（飞艇改造包 CE487～500）：记进飞艇状态随档，地图上的飞艇精灵照它画（XMapScene._refresh_airship_sprite）
			var v := state().vehicle(int(p[0]))
			if not v.is_empty():
				v.characterName = str(p[1])
				v.characterIndex = int(p[2])
		140:
			# 更改载具 BGM [载具, BGM]（Game_Vehicle.setBgm）：记下随档；上飞艇时才放（甲二）
			var v := state().vehicle(int(p[0]))
			if not v.is_empty():
				v.bgm = (p[1] as Dictionary).duplicate() if p[1] is Dictionary else null
		202:
			# 设置载具位置 [载具, 0 直接／1 变量, 图, x, y]（Game_Vehicle.setLocation）：楼层回大厅、CE10／240／1002、
			# 神魔战场门把飞艇停到 Map069／186。只改位置，朝向不动（上下与飞行在 XMapScene.get_on_vehicle 等）
			var v := state().vehicle(int(p[0]))
			if not v.is_empty():
				var direct := int(p[1]) == 0
				v.mapId = int(p[2]) if direct else int(state().variable(int(p[2])))
				v.x = int(p[3]) if direct else int(state().variable(int(p[3])))
				v.y = int(p[4]) if direct else int(state().variable(int(p[4])))
		132:
			state().battle_bgm = (p[0] as Dictionary).duplicate() if p[0] is Dictionary else {}
		136:
			# 更改禁止遇敌 [0 禁止 1 允许]
			state().encounter_enabled = int(p[0]) != 0
		311, 312, 326:
			# 增减 HP／MP／TP [指定方式, 角色/变量, 0 增 1 减, 操作数类型, 操作数(, 允许死亡)]（Game_Interpreter.command311／312／326）
			var value := float(_operand(int(p[3]), int(p[4])))
			if int(p[2]) == 1:
				value = -value
			for a in _team_give(_actors_ex(int(p[0]), int(p[1])), int(p[0]), int(p[1]), value > 0.0):
				_change_resource(a, code, value, bool(p[5]) if code == 311 and p.size() > 5 else false)
		313:
			_change_actor_state(p)
		314:
			var targets := _actors_ex(int(p[0]), int(p[1])) if XTianqi.active(state()) else _party_members()  # 完全恢复 [指定方式, 角色/变量]（Game_Interpreter.command314）；T902 启封档认参数，西游档保持原样全队恢复
			for a in _team_give(targets, int(p[0]), int(p[1]), true, true):
				a.recover_all()
		316:
			# 增减等级 [指定方式, 角色/变量, 0 增 1 减, 操作数类型, 操作数, 显示升级]；角色 0 为全队（iterateActorEx）
			var value := _operand(int(p[3]), int(p[4]))
			if int(p[2]) == 1:
				value = -value
			for a in _actors_ex(int(p[0]), int(p[1])):
				var before: int = a.level
				var learned: Array = a.change_level_mv(a.level + value)
				if bool(p[5]) and LEVEL_UP_SHOW_316 and a.level > before:
					_display_level_up(a, learned)
		317:
			# 更改能力值 [指定方式, 角色/变量, 能力编号, 0 增 1 减, 操作数类型, 操作数]；Game_Actor.addParam 后 refresh 把 HP／MP 截到上限
			var amount := _operand(int(p[4]), int(p[5]))
			if int(p[3]) == 1:
				amount = -amount
			for a in _actors_ex(int(p[0]), int(p[1])):
				XParamPlus.add(state(), a.actor_id, int(p[2]), amount)
				a.hp = minf(a.hp, a.mhp)
				a.mp = minf(a.mp, a.mmp)
		318:
			# 增减技能 [指定方式, 角色/变量, 0 学会 1 遗忘, 技能]；角色 0 为全队
			var aid := int(p[1]) if int(p[0]) == 0 else int(state().variable(int(p[1])))
			var targets: Array = _party_members() if aid == 0 else ([state().actor(aid)] if not XDB.rec("Actors", aid).is_empty() and not XTianqiPlaceholders.absent(aid, state()) else [])
			for a in targets:
				if int(p[2]) == 0:
					if not _xinfa_tx.is_empty() and a.skill_ids.has(int(p[3])):
						continue
					var sec_reason := XTianqiSecrets.learn_reason(a, int(p[3]), state())
					if not sec_reason.is_empty():
						_secret_blocked_index = index
						if _xinfa_tx.is_empty():
							XSound.system(3)
							XToast.show_text(sec_reason, true)
						else:
							_xinfa_tx["slot_blocked"] = true
						continue
					a.learn_skill(int(p[3]))
				else:
					a.forget_skill(int(p[3]))
				a.refresh_passive()
		320, 324:
			# 更改名字／称号 [角色, 文字]（Game_Interpreter.command320／324）
			var a := _event_actor(int(p[0]))
			if a != null:
				if code == 320:
					a.set_looks({"name": str(p[1])})
				else:
					a.nickname = str(p[1])
		321:
			# 更改职业 [角色, 职业, 保留经验]
			var a := _event_actor(int(p[0]))
			if a != null and not XDB.rec("Classes", int(p[1])).is_empty():
				a.change_class(int(p[1]), bool(p[2]))
		322:
			# 更改角色图像 [角色, 行走图, 序号, 脸图, 序号, 战斗图]；之后 $gamePlayer.refresh（地图上刷新队首与跟随的行走图）
			var a := _event_actor(int(ACTOR_IMAGE_FIX.get("%d:%d" % [common_id, int(p[0])], int(p[0]))))
			if a != null:
				a.set_looks({"characterName": str(p[1]), "characterIndex": int(p[2]), "faceName": str(p[3]),
					"faceIndex": int(p[4]), "battlerName": str(p[5])})
			_data_changed()
		356:
			# 要宿主画面的插件指令（怪物图鉴 EnemyBook open）交给宿主，其余在这里执行
			if _host_plugin(str(p[0])):
				return _request("command", "command", {"command": c})
			_plugin_command(str(p[0]))
		601:
			if _branch.get(indent) != 0:
				_skip_branch()
		602:
			if _branch.get(indent) != 1:
				_skip_branch()
		603:
			if _branch.get(indent) != 2:
				_skip_branch()
		_:
			if PASS_CODES.has(code):
				return null
			return _execute_env(c)
	return null


# ---- 环境钩子（子类覆盖）----

## 本核心不认的指令：地图交给宿主，战斗处理敌人相关指令；默认记进 skipped
## 播放电影（261）的环境钩子：返回 null 前进，字典为请求（见 advance）；核心本身没有画面，什么也不做
func _play_movie(_name: String):
	return null


func _execute_env(c: Dictionary):
	var p: Array = c.get("parameters", [])
	var text := str(p[0]) if p.size() > 0 else ""
	skipped.append({"code": int(c.code), "text": text.left(80)})
	return null


## Game_Interpreter.setupChild 从外面调（ActSeqPack1 COMMON EVENT 在事件运行中，见 XBattleCommonEvent.run_or_reserve）：
## 换掉本层已有的子游标（被换掉的 117 公共事件剩下的指令不再执行，与原版同），子游标跑完接着本层游标处往下。
## 本层没有子游标时游标已停在下一条指令上（339 返回前已前进），跑完不再前进；换掉的是 117 子游标时 117 还没前进，照常前进；
## 换掉的是先前装上的子游标时沿用它的标记。
func setup_child(commands: Array, ce_id := 0) -> void:
	if _child != null:
		skipped.append_array(_child.skipped)
	else:
		_child_resumes_here = true
	_child = _make_child(commands)
	_child._depth = _depth + 1
	_child.common_id = ce_id
	_child.lottery_id = ce_id if XLotteryRework.is_lottery(ce_id) else lottery_id
	_child.pending_lines = pending_lines
	_child.receipt = receipt
	_child.casino_draw = casino_draw


## 公共事件子游标（同类、同环境）；_depth、common_id、pending_lines、receipt 由调用方设置
func _make_child(commands: Array) -> MVEventCore:
	var sub := MVEventCore.new()
	sub.list = commands
	return sub


func _map_id() -> int:
	return 0


func _event_id() -> int:
	return 0


## 开关、变量、物品等改变后（地图：刷新事件页）
func _data_changed() -> void:
	pass


## MOG_TreasurePopup（地图才有）
## 解释器里的系统提示（超强者不能入队等，原版 $.toaster）：默认右上角提示，地图交给宿主
func _notice(text: String) -> void:
	XToast.show_text(text)


func _treasure_popup(_rec: Dictionary, _amount: int) -> void:
	pass


## $gameParty.members()：地图是全队，战斗是出战成员
func _party_members() -> Array:
	return state().members()


## Game_Interpreter.changeHp（活着才改；不允许死亡时最多扣到 1）、Game_Battler.gainMp／gainTp；之后 refresh（HP 归零即倒下）
func _change_resource(a: XActor, code: int, value: float, allow_death: bool) -> void:
	match code:
		311:
			if a.is_dead():
				return
			if not allow_death and a.hp <= -value:
				value = 1.0 - a.hp
			if XAlienBattle.gain_hp_outside(a, value):
				return  # 异化 gainHp 包装（生命池、嫁祸、空壳、舍身、绝缘；在原版的不致死夹值之后）
			var applied := -a.absorb_shield(-value) if value < 0.0 else value
			a.hp = clampf(a.hp + applied, 0.0, a.mhp)
		312:
			if XAlienBattle.gain_mp_outside(a, value):
				return  # 异化 gainMp 包装（空壳回蓝变护盾、饕餮无效、绝缘拒收外来回蓝）
			a.mp = clampf(a.mp + value, 0.0, a.mmp)
		326:
			a.tp = clampf(a.tp + value, 0.0, a.max_tp())
	a.refresh_resources(rule_random())
	if code == 311:
		XAlienBattle.after_outside_hp(a)  # gainHp 包装末尾 A.syncRelations：嫁祸保护者的生命与倒下同步给嫁祸者
	if value != 0.0:
		a.param_mark_dirty()


## $gameActors.actor(id)：数据库有这个角色才有（没建过的现建）
func _event_actor(id: int) -> XActor:
	return state().actor(id) if id > 0 and not XDB.rec("Actors", id).is_empty() and not XTianqiPlaceholders.absent(id, state()) else null  # 没开放的占位角色当不存在


## 313 [指定方式, 角色/变量, 0 附加 1 解除, 状态]
func _change_actor_state(p: Array) -> void:
	var members := _actors_ex(int(p[0]), int(p[1]))
	var resources: XResourceContext
	for a in members:
		var inherited: XResourceContext = a.lifecycle_context.get("resources")
		if bool(a.lifecycle_context.get("preview", false)) or (inherited != null and inherited.preview):
			last_state_operation = {"preview":true}
			return
		if inherited != null:
			resources = inherited
	var owns := resources == null
	if owns:
		resources = XResourceContext.new()
		resources.random = rule_random()
		resources.lifecycle_inputs = {"variables":state().variable_array(), "switches":state().switches}
	var before := {}
	for a in members:
		if owns or not resources.slots.has(a):
			resources.seed_result(a, a.runtime_result)
		if not resources.labels.has(a):
			resources.labels[a] = "actor:%d" % a.actor_id
		before[str(a.actor_id)] = resources.snapshot(a).duplicate(true)
	var journal_start := resources.journal.size()
	var previous_in_battle := resources.in_battle
	resources.in_battle = false
	for a in members:
		if int(p[2]) == 0:
			resources.add_state(a, int(p[3]))
		else:
			resources.remove_state(a, int(p[3]))
		# Native command313 clears each target after the operation, including inherited domains.
		resources.seed_result(a, XResourceContext.empty_result())
	resources.in_battle = previous_in_battle
	if owns:
		resources.publish()
	var after := {}
	for a in members:
		after[str(a.actor_id)] = resources.snapshot(a).duplicate(true)
	last_state_operation = {"before":before, "after":after, "journal":resources.journal.slice(journal_start).duplicate(true), "error":resources.error}


## 本核心不认的条件类型；返回 null 记进 skipped 并视为不成立
func _condition_env(_p: Array):
	return null


## 本核心不认的插件指令；认得返回 true
func _plugin_env(_args: PackedStringArray, _line: String) -> bool:
	return false


## 由宿主画面执行的插件指令（地图解释器覆盖）
func _host_plugin(_line: String) -> bool:
	return false


## Game_Interpreter.gameDataOperand（变量操作数「游戏数据」）；认不出的返回 null
func _game_data(type: int, p1: int, p2: int):
	var s := state()
	match type:
		0: return s.item_count(p1)
		1: return XGearSpend.event_count(s, list, index, "weapon", p1)
		2: return XGearSpend.event_count(s, list, index, "armor", p1)
		3:
			if XDB.rec("Actors", p1).is_empty():
				return 0
			var a := s.actor(p1)
			match p2:
				0: return a.level
				1: return a.exp_total
				2: return a.hp
				3: return a.mp
			if p2 >= 4 and p2 <= 11:
				return a.param(p2 - 4)
			return 0
		6:
			var m := s.members()
			return m[p1].actor_id if p1 >= 0 and p1 < m.size() else 0
		7:
			match p1:
				0: return s.map_id
				1: return s.members().size()
				2: return s.gold
				3: return s.steps
				4: return floori(s.play_seconds)
	return null


# ---- 共用指令语义 ----

## YEP_X_ExtMesPack1 setupExtendedChoices：同一缩进上一组选项结束（404）后紧跟另一组「显示选项」时并成一个窗口，
## 删去中间的 404 与 102、后面的选项分支（402）续编号；后一组的默认项与取消项按前面已有的项数平移。
## 与原版一样直接改指令列表（同一事件再次执行时已是合并后的样子）。ci 为第一组 102 的位置。
func _merge_choices(ci: int) -> void:
	var params: Array = list[ci].parameters
	var indent := int(list[ci].indent)
	var total := 0
	var i := ci + 1
	while i < list.size():
		var c: Dictionary = list[i]
		if int(c.indent) == indent:
			if int(c.code) == 404 and not (i + 1 < list.size() and int(list[i + 1].code) == 102):
				break
			elif int(c.code) == 102:
				var cp: Array = c.parameters
				if int(cp[2]) >= 0:
					params[2] = int(cp[2]) + total
				if int(cp[1]) >= 0:
					params[1] = int(cp[1]) + total
				elif int(cp[1]) == -2:
					params[1] = -2
				params[0].append_array(cp[0])
				list.remove_at(i - 1)
				list.remove_at(i - 1)
				i -= 2
			elif int(c.code) == 402:
				c.parameters[0] = total
				total += 1
		i += 1


## Game_Interpreter.setupChoices：[选项, 取消类型, 默认, 位置, 背景]
func _choice_params(msg: Dictionary, cp: Array) -> void:
	msg.choices = cp[0]
	msg.cancel = int(cp[1])
	msg.default = int(cp[2]) if cp.size() > 2 else 0
	msg.choice_position = int(cp[3]) if cp.size() > 3 else 2
	msg.choice_background = int(cp[4]) if cp.size() > 4 else 0


## Game_Interpreter.setupNumInput：[变量, 位数]
func _number_request(msg: Dictionary, np: Array) -> Dictionary:
	var var_id := int(np[0])
	msg.digits = int(np[1])
	msg.number_value = int(state().variable(var_id))
	return _request("message", "number", {"msg": msg}, var_id)


## 插件指令：Vitsuno_Difficulty「Difficulty SetID N」；Mehmet_GhostButtons 只记标记（重制版没有虚拟按钮）；
## XdRs_HangUp「EnableHangUp / ProhibitHangUp」开关挂机（XHangUp.enabled）；其余交给 _plugin_env
func _plugin_command(line: String) -> void:
	var args := line.split(" ", false)
	if args.is_empty():
		return
	match args[0]:
		"Difficulty":
			if args.size() >= 3 and args[1] == "SetID":
				# installWeakChallengeRuntime：混沌（9）时公共事件 714 难度修复不改难度
				if common_id == 714 and state().difficulty == 9:
					return
				XDungeon.set_difficulty(state(), int(args[2]), self)
				return
		"GhostButtons":
			state().flags["GhostButtons"] = args[1] if args.size() > 1 else ""
			return
		"maxlevel", "MaxLevel", "MAXLEVEL":
			# YEP_CoreEngine：maxlevel add N（在当前上限上加）/ maxlevel equal N
			if args.size() > 2 and str(args[2]).is_valid_int():
				var s := state()
				if str(args[1]).to_lower() == "add":
					s.actor_max_level = s.max_level() + int(args[2])
					return
				if str(args[1]).to_lower() == "equal":
					s.actor_max_level = XTianqiSummit.clamp_max_level(s, int(args[2]))  # 天启篇：30 层 75、33 层 80、35 层后 81
					return
		"ProhibitHangUp", "EnableHangUp":
			XDungeon.set_hang_up(state(), args[0] == "EnableHangUp")
			return
		"ShopInventory":
			XShopStock.plugin_command(state(), args)  # KMS_ShopInventory 限购（八戒车道）
			return
		"EnemyBook":
			if XEnemyBook.plugin_command(state(), args):  # AB_EnemyBook 登记（八戒车道）
				return
		"crafting":
			if XCrafting.plugin_command(state(), args):  # hc.js 制作：设计图学会配方（八戒车道）
				return
		"PHWarehouse":
			if XWarehouse.plugin_command(state(), args):  # PH_Warehouse create／remove（show 交给宿主）
				return
		"itemslot":
			# 地图快捷栏 MKR_MapItemSlot（itemslot show／hide，公共事件 485）：plugins.js 没装载，原版没有插件认它，无操作（oracle script_gaps unloaded.*）
			if args.size() == 2 and args[1] in ["show", "hide"]:
				return
		"MobileUI":
			# 手机端虚拟按键 MobileUI（CE7「虚拟按键」，没有调用方）：plugins.js 没装载，原版没有插件认它，无操作（oracle script_gaps unloaded.mobileUI）
			if args.size() == 3 and args[1] == "hide":
				return
		"SceneManager.push(Scene_StarSaveWarehouse)":
			# 黄金大厅 Map041 EV1「存放」误写成插件指令的一行：原版没有插件认它，无操作（紧跟的同句脚本才打开星级仓库）
			return
		"Autosave", "EnableAutosave", "DisableAutosave":
			# YEP_X_Autosave：Enable／DisableAutosave 开关 $gameSystem.setAutosave（随存档）；「Autosave」在允许时存到最近用过的
			# 存档位（没手动存过就不存）。公共事件 5 是 Enable→Autosave→Disable，之后的 Autosave 不再写档。
			# 存好弹「存档成功！」小字（Scene_Map.performAutosave 的 _autosaveMsgWindow.reveal，见 XAutosaveNotice）
			if args[0] == "EnableAutosave":
				state().allow_autosave = true
			elif args[0] == "DisableAutosave":
				state().allow_autosave = false
			elif state().allow_autosave and XSave.current_slot > 0:
				if XSave.save(XSave.current_slot):
					XAutosaveNotice.saved()
			return
		"MagicWeaponAllGainExp", "MagicWeaponLevelUp":
			XMagicWeapon.plugin_command(state(), args)  # CP_MagicWeapon：法宝经验丹、强制升级
			return
		"StarEIBook":
			# Star_EquipInlayBook：GetAll／RomGet 解锁图鉴条目。正式版只在打开图鉴前 GetAll，图鉴总是全部列出（见 XInlayBook），不记解锁
			if args.size() >= 2 and ["getall", "romget"].has(args[1].to_lower()):
				return
	if _plugin_env(args, line):
		return
	skipped.append({"code": 356, "text": line.left(80)})


## Game_Interpreter.iterateActorEx：0 指定（ID 0 为全队）、1 按变量
func _actors_ex(kind: int, param: int) -> Array:
	var s := state()
	var id := param if kind == 0 else int(s.variable(param))
	if id == 0:
		return _party_members()
	return [s.actor(id)] if not XDB.rec("Actors", id).is_empty() and not XTianqiPlaceholders.absent(id, s) else []


## T902：全队指令（对象 0）给好处时谁收得到。地图上原样；战斗里去掉烙印不合群的队友（XBattleEventRunner）
func _team_give(members: Array, _kind: int, _param: int, _good: bool, _fallen := false) -> Array:
	return members


## Game_Actor.displayLevelUp：新的一页写「%1升到了 %2 %3！」，再逐个「学会了%1！」
func _display_level_up(a: XActor, learned: Array) -> void:
	var terms: Dictionary = XDB.system().terms
	new_page()
	pending_lines.append(str(terms.messages.levelUp).replace("%1", a.display_name()).replace("%2", str(terms.basic[0])).replace("%3", str(a.level)))
	for id in learned:
		pending_lines.append(str(terms.messages.obtainSkill).replace("%1", str(XDB.rec("Skills", int(id)).get("name", ""))))


## installV010UsabilityRuntime：记下 125～128 的实际所得（数量差，不计负数），宝箱里并入收获清单
func _record_gain(kind: String, id: int, amount: int, name: String) -> void:
	amount = maxi(0, amount)
	last_gain = {"kind": kind, "id": id, "amount": amount}
	if receipt != null and amount > 0:
		var key := "%s:%d" % [kind, id]
		for r in receipt.rows:
			if r.key == key:
				r.amount += amount
				return
		receipt.rows.append({"key": key, "name": name, "amount": amount})


func _operand(type: int, value: int) -> int:
	return int(state().variable(value)) if type != 0 else value


func _set_variables(p: Array) -> void:
	if XTianqiSkillLevel.skips_cap_write(_map_id(), _event_id(), int(p[0]), int(p[1])):
		return  # 天启篇技能上限按层数算，进塔那扇门不再抬变量 8
	var value := 0.0
	match int(p[3]):
		0: value = float(p[4])
		1: value = state().variable(int(p[4]))
		2:
			value = _variable_random(int(p[4]), int(p[5]))
			if int(p[0]) == XTianqiSkills.FATE_VAR:  # T268 天启篇命运骰子：每场一次重掷（先判变量号，别的赋值不多调函数）
				value = XTianqiSkills.fate_roll(self, value, func(): return _variable_random(int(p[4]), int(p[5])))
		3:
			var gd = _game_data(int(p[4]), int(p[5]), int(p[6]))
			if gd == null:
				skipped.append({"code": 122, "text": "游戏数据 %d,%d,%d" % [int(p[4]), int(p[5]), int(p[6])]})
				return
			value = float(gd)
		4:
			var r = MVScript.eval_expr(str(p[4]))
			if r == null or not (r is float or r is int or r is bool):
				skipped.append({"code": 122, "text": "脚本 " + str(p[4]).left(60)})
				return
			value = float(r)
		_:
			skipped.append({"code": 122, "text": "变量操作数类型 %d" % int(p[3])})
			return
	for id in range(int(p[0]), int(p[1]) + 1):
		var old := state().variable(id)
		var r := value
		match int(p[2]):
			1: r = old + value
			2: r = old - value
			3: r = old * value
			4: r = old / value if value != 0 else old
			5: r = fmod(old, value) if value != 0 else old
		state().set_variable(id, r)


func _condition(p: Array) -> bool:
	var s := state()
	match int(p[0]):
		0:
			return s.switch(int(p[1])) == (int(p[2]) == 0)
		1:
			var v1 := s.variable(int(p[1]))
			var v2 := float(p[3]) if int(p[2]) == 0 else s.variable(int(p[3]))
			match int(p[4]):
				0: return v1 == v2
				1: return v1 >= v2
				2: return v1 <= v2
				3: return v1 > v2
				4: return v1 < v2
				5: return v1 != v2
		2:
			return _event_id() > 0 and s.self_switch(_map_id(), _event_id(), str(p[1])) == (int(p[2]) == 0)
		4:
			# 角色 [4, 角色, 种类, 值]（Game_Interpreter.command111）：0 在队 1 名字 2 职业 3 技能 4 武器 5 防具 6 状态
			var aid := int(p[1])
			if XDB.rec("Actors", aid).is_empty():
				return false
			match int(p[2]):
				0:
					# $gameParty.members().contains(actor)：地图上是全队，战斗中只是出战成员（后备不算，interp7 对 cond111_oracle）
					return _party_members().any(func(a): return a.actor_id == aid)
				1: return s.actor(aid).display_name() == str(p[3])
				2: return s.actor(aid).class_id == int(p[3])
				3: return s.actor(aid).skills().any(func(k): return int(k.id) == int(p[3]))
				4, 5:
					# 按底材编号比（未对照独立装备实例的 hasWeapon/hasArmor）
					var kind := "weapon" if int(p[2]) == 4 else "armor"
					return s.actor(aid).equip_list().any(func(e): return e.get("kind", "") == kind and int(e.get("base", 0)) == int(p[3]))
				6: return s.actor(aid).is_state_affected(int(p[3]))
			return false
		7:
			var g := float(p[1])
			match int(p[2]):
				0: return s.gold >= g
				1: return s.gold <= g
				2: return s.gold < g
		8:
			return s.item_count(int(p[1])) > 0
		9, 10:
			# 武器／防具 [9|10, 编号, 含装备]（YEP_ItemCore Game_Party.hasItem）：背包里按底材编号有一件；含装备时再看队员身上（isAnyMemberEquipped）
			var kind := "weapon" if int(p[0]) == 9 else "armor"
			if XGearSpend.event_count(s, list, index, kind, int(p[1])) > 0:  # T854：启封后面要扣这件的，只数能扣的
				return true
			return bool(p[2]) and s.members().any(func(a): return a.equip_list().any(func(e): return e.get("kind", "") == kind and int(e.get("base", 0)) == int(p[1])))
		12:
			# 脚本条件：白名单表达式（MVScript.eval_expr，挂机门 XdRsData.hangUp.GuaJiStartBettleOk 见 XHangUp.gate）；认不出的视为 false
			var code := str(p[1])
			var r = MVScript.eval_expr(code)
			if r != null:
				return bool(r)
			skipped.append({"code": 111, "text": "脚本条件 " + code.left(60)})
			return false
		13:
			# 载具 [13, 0/1/2]：$gamePlayer.vehicle() === $gameMap.vehicle(p1)，走路时为 false（乘飞艇时 vehicle_type 为 airship，见 XMapScene.get_on_vehicle）
			var i := int(p[1])
			return i >= 0 and i < XState.VEHICLE_TYPES.size() and s.vehicle_type == XState.VEHICLE_TYPES[i]
	var env = _condition_env(p)
	if env != null:
		return bool(env)
	skipped.append({"code": 111, "text": "条件类型 %d" % int(p[0])})
	return false
