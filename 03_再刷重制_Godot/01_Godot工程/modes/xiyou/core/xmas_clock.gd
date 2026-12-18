class_name XXmasClock
extends Node
## 【小A·T797·未经审查】圣诞活动常驻在线计时器：红袜子在线取样、地图空闲补发与大厅在图跨段刷新（D358）。
## 依据：重制设定/圣诞活动_v0.6_整理稿.md、协作交接/核查报告/圣诞_接口审_小o.md（P1-1、P1-2、§3.6、第五节、第六节 B 行）。
##
## 设计要点：
## 1. 在线取样与空闲发放严格拆开（P1-1、R1 P2-1）：
##    - 本节点挂在 XMapScene 下并设为 PROCESS_MODE_ALWAYS，不绑角色、事件或空闲判断；
##    - 在地图、长战斗（chars 被禁用）、主菜单或独立页面打开期间照常按实时钟取样；
##    - 只要在红袜窗口 [2026-12-24 23:30, 2026-12-25 00:30) 内处于活跃西游档，立即把资格写入当前档 s.flags["xmas_2026"]，
##      并同步落盘到按档身份绑定的独立轻量账本（xmas_stocking_v1.json，经 XSave.write_text_safely 原子写入），
##      绝不写入战斗／菜单中间态，也不覆盖手动或自动存档位；退出后在窗口外重进本档仍能补发，另一档不受影响，重复重进只发一次。
## 2. 空闲补发、冷读重新生成按实例号幂等恢复与坏标量安全降级（R4 P2-1）：
##    - 仅在回到地图空闲（not busy / not _in_battle / not _menu_open / 无传送页与子页面）时落奖，不再重判窗口，
##      跨过 00:30 离开长战或菜单、或退出重进本档也能照常补发；
##    - 发放成功后把内存置 stocking_delivered=true，同时在账本仅记录少数标量（save_id、eligible、delivered、qualified_at、instance_id、gen_seed），
##      不再保存也不读取任何装备快照（存了也不读），且绝不因手动或自动存档确认而清除记录；
##    - 任何西游档冷读（after_load）时，仅从账本取并严格校验这几个标量（档身份、布尔态、qualified_at 为非负整数、已发实例号为安全范围内正整数 "xg:<N>"，1 <= N <= MAX_INSTANCE_NUM），
##      账本里其他字段一概不读；任一标量不合格即整行忽略并记 WARNING，读档照常成功、不补发、不写旗标、不报脚本错误；
##    - 校验通过且账本记已发、而本档背包／穿戴／仓库里都没有这件红袜（同实例号或任意红袜）时，
##      通过与正常发袜子相同的造物入口（XXmasShop._create_and_add_stocking → XXmasGear 定义）用账本记的同一生成种子（gen_seed，xmas-integ 加）重新生成一只与原件逐项一致的红袜子并保留原实例号；
##      若已有同实例号（或已持有红袜）则不动装备列表（按实例号幂等，旧固定档可补回，任何时点一份档最多一件）；
##      发放失败可重试，已发放后重试或重复重进绝不重送；若某次账本落盘瞬时失败，后续心跳或存读档自动补存重试。
## 3. 跨档隔离与在图跨段刷新（第五节、R1 P3-1）：
##    - 空档与天启篇档完全旁路，绝不建 flags、绝不读写账本、绝不发奖；
##    - 切档、回标题或场景销毁时清掉本节点挂钩与排队状态，资格严格归属当前在线西游档，不跨档广播；
##    - 停在 Map004 期间跨过活动阶段边界或忙态切档时，保留待刷新标记，待回到地图空闲再刷新大厅叠加层与 84～89 事件并更新已显示阶段。

## s.flags["xmas_2026"] 下的红袜子状态键
const FLAG_SOCK_ELIGIBLE := "stocking_eligible"
const FLAG_SOCK_DELIVERED := "stocking_delivered"
const FLAG_SOCK_QUALIFIED_AT := "stocking_qualified_at"
const FLAG_SOCK_INSTANCE_ID := "stocking_instance_id"
## 红袜生成种子（集成 xmas-integ：补发用同一种子重生成，与原件逐项一致）
const FLAG_SOCK_GEN_SEED := "stocking_gen_seed"
## 红袜离档标记（T809 防复制：存入星级仓库或以别的方式离开本档后永不再补发）
const FLAG_SOCK_DEPARTED := "stocking_departed"

## 按档身份绑定的红袜子轻量账本（存放在 XSave.dir()，仅记资格与发奖状态，绝不写战斗／菜单中间态）
const LEDGER_FILE := "xmas_stocking_v1.json"
const LEDGER_VERSION := 1
## 账本实例号与补发抬分配器安全上限（与 XXmasShop 同源：分配器上限 2^31 - 1，实例号上限 2^31 - 2 预留 +1 后继号）
const MAX_NEXT_GEAR_ID := XXmasShop.MAX_NEXT_GEAR_ID
const MAX_INSTANCE_NUM := XXmasShop.MAX_STOCKING_INSTANCE_NUM

## 真实时间取样间隔（秒）；测试注入时钟时每帧即时响应
const SAMPLE_INTERVAL := 0.5

## 是否将红袜资格与已领状态持久化到按档轻量账本（桌面与移动端均生效，绝不写战斗／菜单中间态）
static var PERSIST_ON_QUALIFY := true
## 测试改账本路径；空则跟 XSave.dir()
static var ledger_path_override := ""
## 测试钩子：覆盖账本写盘（Callable(path, text) -> bool），用于模拟写盘失败与补存重试
static var _ledger_write_override: Callable = Callable()
static var _ledger_loaded_path := "<unloaded>"
static var _ledger = null
static var _ledger_error := ""
static var _logged_bad_rows: Dictionary = {}
## T844 R1 P1-1：进程内存态记录「已在本会话卖出本档红袜、尚未随存档落盘」的 XState（instance_id -> WeakRef），
## 防止心跳 sample()/sync_persistence 在玩家存档前提前把 departed=true 写进磁盘账本；不进存档。
static var _sold_pending_save: Dictionary = {}

## 红袜子到账提示语（草稿，待小A 文字审）
static var STOCKING_TOAST := "收到平安夜礼物「圣诞老人的红袜子」，已放入背包！"

var host: XMapScene = null
var _bound_state: XState = null
var _last_lobby_phase := ""
var _pending_lobby_refresh := false
var _last_override_key := "|"
var _sample_accum := 0.0
var _delivering := false


func _init() -> void:
	name = "XmasClock"
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(map: XMapScene) -> void:
	host = map
	_bind_state(XState.current, false)
	tick_now()


func _exit_tree() -> void:
	host = null
	_bound_state = null
	_last_lobby_phase = ""
	_pending_lobby_refresh = false
	_last_override_key = "|"
	_sample_accum = 0.0
	_delivering = false


## XMapScene.load_map 完成后同步当前大厅阶段基线，避免刚载完图又重复刷新一次
func on_map_loaded(new_map_id: int) -> void:
	var s := XState.current
	if s != _bound_state:
		_bind_state(s, false)
	_last_lobby_phase = XXmas.phase(s) if new_map_id == XXmas.LOBBY_MAP_ID else ""
	_pending_lobby_refresh = false


func _flush_lobby_refresh(cur_phase: String) -> void:
	_last_lobby_phase = cur_phase
	_pending_lobby_refresh = false
	if host != null and is_instance_valid(host) and host.has_method("refresh_xmas_lobby"):
		host.refresh_xmas_lobby()


func _bind_state(s, sync_overlay := true) -> void:
	_bound_state = s if s is XState else null
	_sample_accum = 0.0
	_delivering = false
	if host != null and is_instance_valid(host) and host.map_id == XXmas.LOBBY_MAP_ID:
		var cur_phase := XXmas.phase(_bound_state)
		var has_stale_visual := host.xmas_fx != null and not XXmas.lobby_visible(_bound_state)
		if sync_overlay and (_last_lobby_phase != cur_phase or has_stale_visual):
			_pending_lobby_refresh = true
		if _pending_lobby_refresh and is_idle_for_delivery(host):
			_flush_lobby_refresh(cur_phase)
	else:
		_last_lobby_phase = ""
		_pending_lobby_refresh = false


# ==== 按档身份与安全轻量持久化账本（R1 P2-1） ====

static func reset_test_hooks() -> void:
	_ledger_write_override = Callable()
	ledger_path_override = ""
	_sold_pending_save.clear()
	reload_ledger()


static func reload_ledger() -> void:
	_ledger = null
	_ledger_loaded_path = "<unloaded>"
	_ledger_error = ""
	_logged_bad_rows.clear()


static func ledger_path() -> String:
	var raw := ledger_path_override if ledger_path_override != "" else XSave.dir().path_join(LEDGER_FILE)
	return XSaveSeal.resolve(raw)


## 稳定档身份键：绑定本档不可变 orb_seed 与开局固定存档位（西游档唯一，跨保存／读档／自动存档一致，绝不混用另一档）
static func save_identity(s) -> String:
	if not XXmas.is_xiyou_save(s):
		return ""
	return "xiyou:%d:%d" % [int(s.orb_seed), int(s.fixed_save_slot())]


static func _is_int_value(v) -> bool:
	if v is int:
		return true
	if v is float:
		return not is_nan(v) and not is_inf(v) and absf(v) <= 9007199254740991.0 and floor(v) == v
	return false


static func _valid_save_identity(v) -> bool:
	if not (v is String):
		return false
	var sid: String = v
	var parts := sid.split(":")
	if parts.size() != 3 or parts[0] != "xiyou":
		return false
	if parts[1] == "" or not parts[1].is_valid_int() or str(int(parts[1])) != parts[1]:
		return false
	if parts[2] == "" or not parts[2].is_valid_int():
		return false
	var slot_n := int(parts[2])
	return slot_n >= 0 and str(slot_n) == parts[2]


## 严格解析红袜实例号：仅接受安全范围内的 "xg:<正整数>"（1 <= N <= MAX_INSTANCE_NUM；
## 拒绝 0、负数、超上限／超大值、前导零、正号、空白、任意串与非字符串）
static func _parse_instance_num(v) -> int:
	return XXmasShop._parse_safe_instance_num(v)


static func _warn_once(key: String, msg: String) -> void:
	if _logged_bad_rows.has(key):
		return
	_logged_bad_rows[key] = true
	push_warning(msg)


static func _log_bad_row(sid: String, reason: String) -> void:
	_ledger_error = "bad_row:" + reason
	_warn_once("%s|%s" % [sid, reason], "XXmasClock: 忽略损坏的红袜账本行 %s（%s）" % [sid, reason])


static func _load_ledger():
	var p := ledger_path()
	if p == _ledger_loaded_path and _ledger != null:
		if FileAccess.file_exists(p) or (_ledger.entries as Dictionary).is_empty():
			return _ledger
	var fresh := {"version": LEDGER_VERSION, "entries": {}}
	if FileAccess.file_exists(p):
		var r := XSaveSeal.read(p)
		if str(r.status) == "failed":
			_ledger_error = "seal_failed"
			_ledger = null
			_ledger_loaded_path = p
			_warn_once("<file>|%s|seal_failed" % p, "XXmasClock: 忽略损坏的红袜账本文件 %s（seal_failed）" % p)
			return null
		var json := JSON.new()
		if json.parse(str(r.text)) != OK or not (json.data is Dictionary):
			_ledger_error = "corrupt"
			_ledger = null
			_ledger_loaded_path = p
			_warn_once("<file>|%s|corrupt" % p, "XXmasClock: 忽略损坏的红袜账本文件 %s（corrupt）" % p)
			return null
		var parsed: Dictionary = json.data
		var ver = parsed.get("version")
		if not _is_int_value(ver) or int(ver) != LEDGER_VERSION or not (parsed.get("entries") is Dictionary):
			_ledger_error = "bad_schema"
			_ledger = null
			_ledger_loaded_path = p
			_warn_once("<file>|%s|bad_schema" % p, "XXmasClock: 忽略损坏的红袜账本文件 %s（bad_schema）" % p)
			return null
		fresh = parsed
	_ledger = fresh
	_ledger_loaded_path = p
	_ledger_error = ""
	return _ledger


static func _ledger_entry(s) -> Dictionary:
	var sid := save_identity(s)
	if sid == "":
		return {}
	var l = _load_ledger()
	if not (l is Dictionary):
		return {}
	var entries: Dictionary = l.get("entries", {})
	if not entries.has(sid):
		return {}
	var row = entries.get(sid)
	var err := _validate_ledger_row(row, sid)
	if err != "":
		_log_bad_row(sid, err)
		return {}
	return _extract_ledger_scalars(row, sid)


static func _write_ledger(next: Dictionary) -> bool:
	var p := ledger_path()
	var text := JSON.stringify(next)
	var ok := bool(_ledger_write_override.call(p, text)) if _ledger_write_override.is_valid() else XSave.write_text_safely(p, text, true)
	if not ok:
		_ledger_error = "write_failed"
		return false
	_ledger = next
	_ledger_loaded_path = p
	_ledger_error = ""
	return true


static func _find_stocking(s) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {}
	for g in s.gear:
		if XXmas.is_stocking(g):
			return g
	for a in s.actors.values():
		for e in a.raw_equip_list():
			if XXmas.is_stocking(e):
				return e
	for w in s.warehouses.values():
		if w is Dictionary:
			var items = w.get("items")
			if items is Dictionary:
				var armors = items.get("armor")
				if armors is Array:
					for g in armors:
						if XXmas.is_stocking(g):
							return g
	return {}


static func _find_stocking_by_id(s, iid: String) -> Dictionary:
	if not XXmas.is_xiyou_save(s) or iid == "":
		return {}
	for g in s.gear:
		if XXmas.is_stocking(g) and str(g.get("instanceId", "")) == iid:
			return g
	for a in s.actors.values():
		for e in a.raw_equip_list():
			if XXmas.is_stocking(e) and str(e.get("instanceId", "")) == iid:
				return e
	for w in s.warehouses.values():
		if w is Dictionary:
			var items = w.get("items")
			if items is Dictionary:
				var armors = items.get("armor")
				if armors is Array:
					for g in armors:
						if XXmas.is_stocking(g) and str(g.get("instanceId", "")) == iid:
							return g
	return {}


## 只读查询当前西游档（背包、已穿戴装备栏、大厅仓库）是否已拥有红袜子；绝不建 flags
static func has_stocking(s) -> bool:
	return not _find_stocking(s).is_empty()


static func _mark_sold_pending_save(s) -> void:
	if s is XState:
		_sold_pending_save[s.get_instance_id()] = weakref(s)


static func _is_sold_pending_save(s) -> bool:
	if not (s is XState):
		return false
	var key: int = (s as XState).get_instance_id()
	if not _sold_pending_save.has(key):
		return false
	var wr = _sold_pending_save.get(key)
	var obj = wr.get_ref() if wr is WeakRef else null
	if obj == null or not is_same(obj, s):
		_sold_pending_save.erase(key)
		return false
	return true


static func _clear_sold_pending_save(s) -> void:
	if s is XState:
		_sold_pending_save.erase((s as XState).get_instance_id())


## 判断这只红袜子是否明确标记为别的档发放的外档借入件
static func _is_foreign_stocking(s, rec: Dictionary) -> bool:
	if not XXmas.is_stocking(rec) or not XXmas.is_xiyou_save(s):
		return false
	var origin := XXmasShop.stocking_origin_save_of(rec)
	if origin == "":
		return false
	var sid := save_identity(s)
	return sid != "" and origin != sid


## 查询磁盘账本中本档是否已经发过红袜（含 T809 之前的旧版缺 departed 已发行）
static func _ledger_is_delivered(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var sid := save_identity(s)
	if sid == "":
		return false
	var l = _load_ledger()
	if not (l is Dictionary):
		return false
	var entries: Dictionary = l.get("entries", {})
	if not entries.has(sid):
		return false
	var raw_row = entries.get(sid)
	var err := _validate_ledger_row(raw_row, sid)
	if err == "":
		return bool((raw_row as Dictionary).get("delivered", false))
	return _is_legacy_row_missing_departed(raw_row, sid)


## 判断这只红袜子是否归属本档已发放的红袜子（T844 R1 P2-1）：
## - 本档尚未发放过红袜（即便已有待发资格 eligible=true）时恒返回 false，借入的外档件绝不冒充本档发放件；
## - 实例带 xmas_stocking_origin_save 时严格按归属档身份核对；
## - 旧实例未带 origin_save 时，按本档记录的实例号与生成种子核对（排除明确不同种子／不同实例号的外档件）。
static func _is_own_stocking(s, rec: Dictionary) -> bool:
	if not XXmas.is_stocking(rec) or not XXmas.is_xiyou_save(s):
		return false
	if _is_foreign_stocking(s, rec):
		return false
	var mem_deliv := bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false))
	var mem_dep := bool(XXmas.flag(s, FLAG_SOCK_DEPARTED, false))
	var has_hist := XXmas.has_history(s, "special", "stocking")
	var ledger_deliv := _ledger_is_delivered(s)
	if not (mem_deliv or mem_dep or has_hist or ledger_deliv):
		return false
	var sid := save_identity(s)
	var origin := XXmasShop.stocking_origin_save_of(rec)
	if origin != "":
		return sid != "" and origin == sid
	var entry := _ledger_entry(s)
	var own_iid := str(XXmas.flag(s, FLAG_SOCK_INSTANCE_ID, ""))
	if own_iid == "" and not entry.is_empty():
		own_iid = str(entry.get("instance_id", ""))
	var own_seed := -1
	var raw_seed = XXmas.flag(s, FLAG_SOCK_GEN_SEED, -1)
	if XXmasShop.valid_stocking_seed(raw_seed):
		own_seed = int(raw_seed)
	elif not entry.is_empty() and XXmasShop.valid_stocking_seed(entry.get("gen_seed", -1)):
		own_seed = int(entry.get("gen_seed", -1))
	var rec_iid := str(rec.get("instanceId", ""))
	var rec_seed := XXmasShop.stocking_seed_of(rec)
	if own_iid != "" and rec_iid == own_iid:
		return true
	if own_seed >= 0 and rec_seed >= 0:
		return rec_seed == own_seed
	if own_iid != "" and rec_iid != "" and rec_iid != own_iid:
		return false
	return true


## 查找本档内的非外档红袜子（优先返回归属本档的那只，跳过明确归属外档的借入红袜子）
static func _find_own_stocking(s) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {}
	var candidates := []
	for g in s.gear:
		if XXmas.is_stocking(g):
			candidates.append(g)
	for a in s.actors.values():
		for e in a.raw_equip_list():
			if XXmas.is_stocking(e):
				candidates.append(e)
	for w in s.warehouses.values():
		if w is Dictionary:
			var items = w.get("items")
			if items is Dictionary:
				var armors = items.get("armor")
				if armors is Array:
					for g in armors:
						if XXmas.is_stocking(g):
							candidates.append(g)
	for g in candidates:
		if _is_own_stocking(s, g):
			return g
	for g in candidates:
		if not _is_foreign_stocking(s, g):
			return g
	return {}


## 严格校验账本单行（只读并校验少数标量，行内 item 等其他字段一概不读）：
## - 档身份 save_id（若存在）与 expected_sid 须合法且一致
## - eligible / delivered 须为 bool，已发必须已获资格
## - qualified_at 须为非负整数
## - instance_id：已发时须为安全范围内的 "xg:<正整数>"（1 <= N <= MAX_INSTANCE_NUM），未发时须为空串 ""
## - gen_seed：已发未离档时须为 0～XXmasShop.MAX_STOCKING_GEN_SEED 的整数（补发用同一种子重生成）；已离档时若存在亦须合法；未发时不许有
## - departed（T809 防复制）：已发时须为 bool（旧账本缺该键一律安全降级为不补发）；未发时不许有
## 返回空串表示合法，否则返回具体失败原因（绝不触发脚本类型转换错误）
static func _validate_ledger_row(row, expected_sid := "") -> String:
	if not (row is Dictionary):
		return "row_not_dict"
	if expected_sid != "" and not _valid_save_identity(expected_sid):
		return "bad_save_id"
	var d: Dictionary = row
	if d.has("save_id"):
		if not _valid_save_identity(d["save_id"]):
			return "bad_save_id"
		if expected_sid != "" and str(d["save_id"]) != expected_sid:
			return "save_id_mismatch"
	if not d.has("eligible") or not (d["eligible"] is bool):
		return "bad_eligible"
	if not d.has("delivered") or not (d["delivered"] is bool):
		return "bad_delivered"
	if not d.has("qualified_at") or not _is_int_value(d["qualified_at"]) or int(d["qualified_at"]) < 0:
		return "bad_qualified_at"
	if not d.has("instance_id") or not (d["instance_id"] is String):
		return "bad_instance_id"
	var elig := bool(d["eligible"])
	var deliv := bool(d["delivered"])
	var iid: String = d["instance_id"]
	if deliv:
		if not elig:
			return "delivered_without_eligible"
		if _parse_instance_num(iid) <= 0:
			return "delivered_bad_instance_id"
		var dep_valid := d.has("departed") and (d["departed"] is bool)
		var is_dep := dep_valid and bool(d["departed"])
		if not is_dep:
			if not d.has("gen_seed") or not XXmasShop.valid_stocking_seed(d["gen_seed"]):
				return "delivered_bad_gen_seed"
		elif d.has("gen_seed") and not XXmasShop.valid_stocking_seed(d["gen_seed"]):
			return "delivered_bad_gen_seed"
		if not dep_valid:
			return "delivered_bad_departed"
	else:
		if iid != "":
			return "unexpected_instance_id_before_delivery"
		if d.has("gen_seed"):
			return "unexpected_gen_seed_before_delivery"
		if d.has("departed"):
			return "unexpected_departed_before_delivery"
	return ""


## 判断是否为 T809 之前的旧版已发账本行（仅缺 departed 键，其余标量全部合法）：
## 冷读时安全降级为不补发，但在红袜子离档时允许升级写入 departed=true，不卡死旧档存仓。
static func _is_legacy_row_missing_departed(raw_row, expected_sid: String) -> bool:
	if not (raw_row is Dictionary):
		return false
	var d: Dictionary = raw_row
	if d.has("departed") or not bool(d.get("delivered", false)):
		return false
	var probe := d.duplicate(true)
	probe["departed"] = true
	return _validate_ledger_row(probe, expected_sid) == ""


## 从通过校验的账本行中只提取这 7 个标量，彻底隔离并丢弃行内任何其他字段（含旧快照 item）
static func _extract_ledger_scalars(row, expected_sid: String) -> Dictionary:
	if _validate_ledger_row(row, expected_sid) != "":
		return {}
	var d: Dictionary = row
	var deliv := bool(d["delivered"])
	var inst_num := _parse_instance_num(d["instance_id"]) if deliv else 0
	var has_seed := deliv and d.has("gen_seed") and XXmasShop.valid_stocking_seed(d["gen_seed"])
	return {
		"save_id": expected_sid,
		"eligible": bool(d["eligible"]),
		"delivered": deliv,
		"qualified_at": int(d["qualified_at"]),
		"instance_id": ("xg:%d" % inst_num) if deliv else "",
		"gen_seed": int(d["gen_seed"]) if has_seed else -1,
		"departed": bool(d["departed"]) if deliv else false,
	}


static func _has_instance_id(s: XState, iid: String) -> bool:
	if iid == "":
		return false
	for g in s.gear:
		if g is Dictionary and str(g.get("instanceId", "")) == iid:
			return true
	for a in s.actors.values():
		for e in a.raw_equip_list():
			if e is Dictionary and str(e.get("instanceId", "")) == iid:
				return true
	for w in s.warehouses.values():
		if w is Dictionary:
			var items = w.get("items")
			if items is Dictionary:
				for cat in ["weapon", "armor"]:
					var arr = items.get(cat)
					if arr is Array:
						for g in arr:
							if g is Dictionary and str(g.get("instanceId", "")) == iid:
								return true
	return false


static func _needs_recovery(s, entry: Dictionary) -> bool:
	if not XXmas.is_xiyou_save(s) or entry.is_empty():
		return false
	if _validate_ledger_row(entry, save_identity(s)) != "":
		return false
	if not bool(entry["delivered"]):
		return false
	if bool(entry.get("departed", true)):
		return false
	if bool(XXmas.flag(s, FLAG_SOCK_DEPARTED, false)) or bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false)):
		return false
	if XXmas.has_history(s, "special", "stocking"):
		return false
	var expected_iid := str(entry["instance_id"])
	if not _find_stocking_by_id(s, expected_iid).is_empty():
		return false
	if not _find_own_stocking(s).is_empty():
		return false
	return true


## 账本文件损坏、本档账本行损坏／旧版缺 departed、或本档已记离档时，安全降级为拒绝再补发／新发
static func _ledger_blocks_grant(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var sid := save_identity(s)
	if sid == "":
		return false
	var l = _load_ledger()
	if not (l is Dictionary):
		return true
	var entries: Dictionary = l.get("entries", {})
	if not entries.has(sid):
		return false
	var row = entries.get(sid)
	var err := _validate_ledger_row(row, sid)
	if err != "":
		_log_bad_row(sid, err)
		return true
	return bool((row as Dictionary).get("departed", false))


static func _has_other_stocking(s, exclude: Dictionary) -> bool:
	if not XXmas.is_xiyou_save(s):
		return false
	for g in s.gear:
		if XXmas.is_stocking(g) and not is_same(g, exclude):
			return true
	for a in s.actors.values():
		for e in a.raw_equip_list():
			if XXmas.is_stocking(e) and not is_same(e, exclude):
				return true
	for w in s.warehouses.values():
		if w is Dictionary and w.get("items") is Dictionary and (w.items as Dictionary).get("armor") is Array:
			for g in (w.items as Dictionary)["armor"]:
				if XXmas.is_stocking(g) and not is_same(g, exclude):
					return true
	return false


## 当前档红袜的生成种子：优先取红袜实例 meta，没找到红袜时取内存旗标；都没有返回 -1
static func _seed_for(s, sock: Dictionary) -> int:
	var v := XXmasShop.stocking_seed_of(sock) if not sock.is_empty() else -1
	if v >= 0:
		return v
	var raw = XXmas.flag(s, FLAG_SOCK_GEN_SEED, -1)
	return int(raw) if XXmasShop.valid_stocking_seed(raw) else -1


static func _persist_state(s, eligible: bool, delivered: bool, qualified_at := -1, instance_id := "", gen_seed := -1, departed := false) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var sid := save_identity(s)
	if not _valid_save_identity(sid):
		return false
	var l = _load_ledger()
	if not (l is Dictionary):
		return false
	var entries: Dictionary = l.get("entries", {})
	var cur: Dictionary = {}
	var cur_raw: Dictionary = {}
	if entries.has(sid):
		var raw_cur = entries.get(sid)
		var cur_err := _validate_ledger_row(raw_cur, sid)
		if cur_err == "":
			cur_raw = raw_cur
			cur = _extract_ledger_scalars(raw_cur, sid)
		elif departed and _is_legacy_row_missing_departed(raw_cur, sid):
			cur_raw = raw_cur
			var probe: Dictionary = (raw_cur as Dictionary).duplicate(true)
			probe["departed"] = true
			cur = _extract_ledger_scalars(probe, sid)
		else:
			_log_bad_row(sid, cur_err)
			return false
	var next_departed := departed or bool(cur.get("departed", false)) or bool(XXmas.flag(s, FLAG_SOCK_DEPARTED, false))
	var next_elig := eligible or bool(cur.get("eligible", false))
	var next_deliv := delivered or bool(cur.get("delivered", false)) or next_departed
	var next_qat := int(cur.get("qualified_at", 0))
	if qualified_at > 0 and next_qat <= 0:
		next_qat = qualified_at
	var next_iid := str(cur.get("instance_id", ""))
	if next_iid == "":
		var parsed_num := _parse_instance_num(instance_id)
		if parsed_num > 0:
			next_iid = "xg:%d" % parsed_num
	var next_seed := int(cur.get("gen_seed", -1))
	if next_seed < 0 and XXmasShop.valid_stocking_seed(gen_seed):
		next_seed = gen_seed
	if next_deliv:
		if _parse_instance_num(next_iid) <= 0:
			return false
		if not next_departed and not XXmasShop.valid_stocking_seed(next_seed):
			return false
		next_elig = true
	else:
		next_iid = ""
		next_departed = false
	var row := {
		"save_id": sid,
		"eligible": next_elig,
		"delivered": next_deliv,
		"qualified_at": next_qat,
		"instance_id": next_iid,
	}
	if next_deliv:
		if XXmasShop.valid_stocking_seed(next_seed):
			row["gen_seed"] = next_seed
		row["departed"] = next_departed
	if _validate_ledger_row(row, sid) != "":
		return false
	if not cur.is_empty() and cur_raw.size() == row.size() \
			and str(cur_raw.get("save_id", "")) == sid \
			and bool(cur.get("eligible", false)) == next_elig \
			and bool(cur.get("delivered", false)) == next_deliv \
			and int(cur.get("qualified_at", 0)) == next_qat \
			and str(cur.get("instance_id", "")) == next_iid \
			and int(cur.get("gen_seed", -1)) == int(row.get("gen_seed", -1)) \
			and bool(cur.get("departed", false)) == bool(row.get("departed", false)) \
			and cur_raw.has("departed") == row.has("departed"):
		return true
	var next: Dictionary = l.duplicate(true)
	next["version"] = LEDGER_VERSION
	if not (next.get("entries") is Dictionary):
		next["entries"] = {}
	next["entries"][sid] = row
	return _write_ledger(next)


## 红袜子存入星级仓库前登记「已离档」（T809 防复制）：
## - 非红袜子或非西游档：零操作放行；
## - 本档从未有过红袜子资格／发奖／账本记录（例如借取外档红袜子后又存回）：不污染本档账本，直接放行；
## - 若只是取消本局未存档的取出且本档仍留有另一只红袜子：不动本档账本；
## - 其余情况：在账本写入 departed=true（永久单调锁，永不再补发）并同步内存旗标；账本损坏或写盘失败则拒存，防复制。
static func before_star_deposit(s, rec: Dictionary, undo := {}) -> Dictionary:
	if not XXmas.is_stocking(rec) or not XXmas.is_xiyou_save(s):
		return {"ok": true, "touched": false}
	if not undo.is_empty() and _has_other_stocking(s, rec):
		return {"ok": true, "touched": false}
	if not _is_own_stocking(s, rec):
		return {"ok": true, "touched": false}
	var sid := save_identity(s)
	var prev_has_row := false
	var prev_row = null
	if PERSIST_ON_QUALIFY:
		var l = _load_ledger()
		if not (l is Dictionary):
			return {"ok": false, "touched": false, "error": XStarWarehouse.STOCKING_LEDGER_BLOCKED}
		var entries: Dictionary = l.get("entries", {})
		prev_has_row = entries.has(sid)
		if prev_has_row:
			prev_row = (entries[sid] as Dictionary).duplicate(true) if entries[sid] is Dictionary else entries[sid]
	var prev_had_data := XXmas.has_data(s)
	var prev_flag_exists := prev_had_data and (s.flags[XXmas.FLAG_KEY] as Dictionary).has(FLAG_SOCK_DEPARTED)
	var prev_flag_val = (s.flags[XXmas.FLAG_KEY] as Dictionary).get(FLAG_SOCK_DEPARTED) if prev_flag_exists else null
	var prev_origin := XXmasShop.stocking_origin_save_of(rec)
	var added_origin := false
	if prev_origin == "" and sid != "":
		var rmeta: Dictionary = rec.get("meta") if rec.get("meta") is Dictionary else {}
		rmeta[XXmasShop.META_STOCKING_ORIGIN_SAVE] = sid
		rec["meta"] = rmeta
		added_origin = true
	if PERSIST_ON_QUALIFY:
		var raw_qat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
		var qat := int(raw_qat) if _is_int_value(raw_qat) and int(raw_qat) >= 0 else 0
		var iid := str(rec.get("instanceId", ""))
		if _parse_instance_num(iid) <= 0:
			iid = str(XXmas.flag(s, FLAG_SOCK_INSTANCE_ID, ""))
		if not _persist_state(s, true, true, qat, iid, _seed_for(s, rec), true):
			if added_origin and rec.get("meta") is Dictionary:
				(rec["meta"] as Dictionary).erase(XXmasShop.META_STOCKING_ORIGIN_SAVE)
			return {"ok": false, "touched": false, "error": XStarWarehouse.STOCKING_LEDGER_BLOCKED}
	XXmas.set_flag(s, FLAG_SOCK_DEPARTED, true)
	return {
		"ok": true,
		"touched": true,
		"sid": sid,
		"prev_has_row": prev_has_row,
		"prev_row": prev_row,
		"prev_had_data": prev_had_data,
		"prev_flag_exists": prev_flag_exists,
		"prev_flag_val": prev_flag_val,
		"rec": rec,
		"added_origin": added_origin,
	}


## 星级仓库写盘失败时回滚红袜子离档登记
static func rollback_star_deposit(s, token: Dictionary) -> void:
	if not bool(token.get("touched", false)):
		return
	if bool(token.get("added_origin", false)):
		var r = token.get("rec")
		if r is Dictionary and r.get("meta") is Dictionary:
			(r["meta"] as Dictionary).erase(XXmasShop.META_STOCKING_ORIGIN_SAVE)
	if XXmas.is_xiyou_save(s):
		if not bool(token.get("prev_had_data", false)):
			s.flags.erase(XXmas.FLAG_KEY)
		elif XXmas.has_data(s):
			var d: Dictionary = s.flags[XXmas.FLAG_KEY]
			if bool(token.get("prev_flag_exists", false)):
				d[FLAG_SOCK_DEPARTED] = token.get("prev_flag_val")
			else:
				d.erase(FLAG_SOCK_DEPARTED)
	if not PERSIST_ON_QUALIFY:
		return
	var sid := str(token.get("sid", ""))
	if sid == "":
		return
	var l = _load_ledger()
	if not (l is Dictionary):
		return
	var next: Dictionary = l.duplicate(true)
	if not (next.get("entries") is Dictionary):
		next["entries"] = {}
	if bool(token.get("prev_has_row", false)):
		next["entries"][sid] = token.get("prev_row")
	else:
		(next["entries"] as Dictionary).erase(sid)
	_write_ledger(next)


## 红袜子以星级仓库／商店出售以外的方式离开本档（如重置本档方桌仓库）：
## 仅在本件确属本档发放的红袜子时记已离档并落盘账本，外档借入件绝不污染本档待发资格或账本（T844 R1 P2-1）
static func on_stocking_lost(s, rec: Dictionary) -> void:
	if not _is_own_stocking(s, rec):
		return
	XXmas.set_flag(s, FLAG_SOCK_DEPARTED, true)
	if PERSIST_ON_QUALIFY:
		var raw_qat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
		var qat := int(raw_qat) if _is_int_value(raw_qat) and int(raw_qat) >= 0 else 0
		var iid := str(rec.get("instanceId", ""))
		if _parse_instance_num(iid) <= 0:
			iid = str(XXmas.flag(s, FLAG_SOCK_INSTANCE_ID, ""))
		_persist_state(s, true, true, qat, iid, _seed_for(s, rec), true)


## 商店卖出红袜子（T844 R1 P1-1／P2-1）：
## - 仅在本件确属本档发放的红袜子时生效；外档借入件卖出零影响本档待发资格与账本；
## - 离档位先只记入当前档内存 flags（随存档一起写盘），绝不先于存档落盘到外部账本；
##   若玩家不存档退出／重读旧档，账本仍未记 departed，原袜可保留／补回且无锤；
##   若玩家保存存档，after_save 成功写盘后再将 departed=true 落盘到账本，重读有锤无袜永不补发。
static func on_stocking_sold(s, rec: Dictionary) -> void:
	if not _is_own_stocking(s, rec):
		return
	XXmas.set_flag(s, FLAG_SOCK_DEPARTED, true)
	_mark_sold_pending_save(s)


## 补存内存中的红袜资格／已领／离档状态到按档账本（用于瞬时写盘失败后的重试；绝不写战斗／菜单中间态）
static func sync_persistence(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	if _is_sold_pending_save(s):
		return false  # T844 R1 P1-1：卖出红袜尚未随存档落盘，禁止心跳提前把 departed 写进磁盘账本
	var mem_elig := bool(XXmas.flag(s, FLAG_SOCK_ELIGIBLE, false))
	var mem_deliv := bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false))
	var mem_dep := bool(XXmas.flag(s, FLAG_SOCK_DEPARTED, false))
	var sock := _find_own_stocking(s)
	if not mem_elig and not mem_deliv and not mem_dep:
		return false
	# T809 防复制：本档本次会话已发过红袜，但背包／穿戴／方桌仓库里都已没有它 → 说明以别的方式离开了本档，记 departed 永不再补发
	if mem_deliv and sock.is_empty() and not mem_dep:
		mem_dep = true
		XXmas.set_flag(s, FLAG_SOCK_DEPARTED, true)
	var raw_qat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
	var qat := int(raw_qat) if _is_int_value(raw_qat) and int(raw_qat) >= 0 else 0
	var iid := str(sock.get("instanceId", "")) if not sock.is_empty() else str(XXmas.flag(s, FLAG_SOCK_INSTANCE_ID, ""))
	return _persist_state(s, mem_elig or mem_deliv or mem_dep or not sock.is_empty(), mem_deliv or mem_dep or not sock.is_empty(), qat, iid, _seed_for(s, sock), mem_dep)


## 按账本里已校验通过的标量重新生成一只全新红袜子补回当前西游档（走与正常发放相同的造物入口；已有同实例号或已有红袜时绝不补发，一份档最多一件）
static func _restore_stocking_to_save(s: XState, entry: Dictionary) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {}
	var sid := save_identity(s)
	var clean := _extract_ledger_scalars(entry, sid)
	if clean.is_empty() or not bool(clean["delivered"]):
		return {}
	var expected_iid := str(clean["instance_id"])
	var existing := _find_stocking_by_id(s, expected_iid)
	if existing.is_empty():
		existing = _find_own_stocking(s)
	var qat := int(clean["qualified_at"])
	if not existing.is_empty():
		var raw_eqat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
		var eqat := int(raw_eqat) if _is_int_value(raw_eqat) and int(raw_eqat) > 0 else qat
		XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
		if eqat > 0:
			XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, eqat)
		XXmas.set_flag(s, FLAG_SOCK_DELIVERED, true)
		XXmas.set_flag(s, FLAG_SOCK_INSTANCE_ID, str(existing.get("instanceId", "")))
		var eseed := _seed_for(s, existing)
		if eseed >= 0:
			XXmas.set_flag(s, FLAG_SOCK_GEN_SEED, eseed)
		XXmas.record_history(s, "special", "stocking")
		_ensure_vigil(s)
		return existing
	var target_iid := "" if _has_instance_id(s, expected_iid) else expected_iid
	var inst := XXmasShop._create_and_add_stocking(s, target_iid, int(clean["gen_seed"]))
	if inst.is_empty():
		return {}
	XXmas.record_history(s, "special", "stocking")
	var iid := str(inst.get("instanceId", ""))
	XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
	if qat > 0:
		XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, qat)
	XXmas.set_flag(s, FLAG_SOCK_DELIVERED, true)
	XXmas.set_flag(s, FLAG_SOCK_INSTANCE_ID, iid)
	XXmas.set_flag(s, FLAG_SOCK_GEN_SEED, int(clean["gen_seed"]))
	_ensure_vigil(s)
	return inst


## T806 R1：冷读补发／已带袜读回时补登本档「守岁」（与正常入包同一成就入口；本档已达或 ach_paid 已记则不重复发奖，启封档不计）
static func _ensure_vigil(s) -> void:
	if XXmasShop.ACH_CLASS == "" or not XXmas.is_xiyou_save(s):
		return
	XXmasAchievements.on_stocking_obtained(s)


## XSave._load_data 末尾调用：
## 1) 仅西游档生效，天启篇与空档零读写；
## 2) 只取并严格校验账本标量（档身份、布尔态、qualified_at 为整数、实例号为安全范围正整数），其他字段一概不读；坏行整行忽略并记 WARNING，读档照常成功、不补发、不改旗标、不报脚本错误；
## 3) 若账本记已发且本档背包／穿戴／仓库里已有同实例号（或已有红袜），不动装备列表（仅同步旗标，必要时补存账本标量）；
## 4) 若账本记已发且本档背包／穿戴／仓库里没有该红袜，走与正常发放相同的造物入口重新生成一只全新红袜子补回（按实例号幂等，一份档最多一件）。
static func after_load(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var entry := _ledger_entry(s)
	var sock := _find_own_stocking(s)
	if not sock.is_empty():
		var mem_elig := bool(XXmas.flag(s, FLAG_SOCK_ELIGIBLE, false))
		var mem_deliv := bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false))
		var mem_dep := bool(XXmas.flag(s, FLAG_SOCK_DEPARTED, false))
		var owns_clock_record := mem_elig or mem_deliv or mem_dep or not entry.is_empty()
		if owns_clock_record:
			if not mem_deliv:
				var qat_fix := int(entry.get("qualified_at", 0)) if not entry.is_empty() else 0
				XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
				if qat_fix > 0:
					XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, qat_fix)
				XXmas.set_flag(s, FLAG_SOCK_DELIVERED, true)
				XXmas.set_flag(s, FLAG_SOCK_INSTANCE_ID, str(sock.get("instanceId", "")))
				var fseed := _seed_for(s, sock)
				if fseed >= 0:
					XXmas.set_flag(s, FLAG_SOCK_GEN_SEED, fseed)
				XXmas.record_history(s, "special", "stocking")
			# 账本完好且尚未记录本档已发／实例号时（如先前写盘失败后读回带袜自动档），自愈补写标量记录；从星级仓库借入的红袜不建账本
			if _ledger_error == "" and (entry.is_empty() or not bool(entry.get("delivered", false)) or _parse_instance_num(entry.get("instance_id", "")) <= 0):
				var raw_qat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
				var qat_done := int(raw_qat) if _is_int_value(raw_qat) and int(raw_qat) > 0 else (int(entry.get("qualified_at", 0)) if not entry.is_empty() else 0)
				var iid_done := str(sock.get("instanceId", ""))
				_persist_state(s, true, true, qat_done, iid_done, _seed_for(s, sock), mem_dep or bool(entry.get("departed", false)))
			_ensure_vigil(s)
		return false
	# 已落盘的离档存档冷读：若当年存档写成功但账本瞬时写失败，这里自愈补写 departed=true
	if bool(XXmas.flag(s, FLAG_SOCK_DEPARTED, false)):
		if _ledger_error == "" and (entry.is_empty() or not bool(entry.get("departed", false))):
			sync_persistence(s)
		return false
	if not _needs_recovery(s, entry):
		return false
	return not _restore_stocking_to_save(s, entry).is_empty()


## XSave.save / XSave.save_auto 成功写盘后调用：
## 仅同步本档自身已获资格／已领／已离档的西游档标量到账本，绝不因存盘确认清除记录，也不替星级仓库转入的外档红袜新建补发账本。
static func after_save(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	_clear_sold_pending_save(s)
	var mem_elig := bool(XXmas.flag(s, FLAG_SOCK_ELIGIBLE, false))
	var mem_deliv := bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false))
	var mem_dep := bool(XXmas.flag(s, FLAG_SOCK_DEPARTED, false))
	var entry := _ledger_entry(s)
	if not mem_elig and not mem_deliv and not mem_dep and entry.is_empty():
		return false
	var sock := _find_own_stocking(s)
	if not sock.is_empty():
		var raw_qat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
		var qat := int(raw_qat) if _is_int_value(raw_qat) and int(raw_qat) >= 0 else 0
		var iid := str(sock.get("instanceId", ""))
		return _persist_state(s, true, true, qat, iid, _seed_for(s, sock), mem_dep or bool(entry.get("departed", false)))
	if mem_dep or mem_elig or mem_deliv:
		return sync_persistence(s)
	return false


# ==== 只读状态查询（绝不建 flags） ====

static func stocking_eligible(s) -> bool:
	if not XXmas.is_xiyou_save(s):
		return false
	if bool(XXmas.flag(s, FLAG_SOCK_ELIGIBLE, false)) or not _find_own_stocking(s).is_empty():
		return true
	return bool(_ledger_entry(s).get("eligible", false))


static func stocking_delivered(s) -> bool:
	if not XXmas.is_xiyou_save(s):
		return false
	if bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false)) or bool(XXmas.flag(s, FLAG_SOCK_DEPARTED, false)) or not _find_own_stocking(s).is_empty():
		return true
	return bool(_ledger_entry(s).get("departed", false))


static func stocking_pending(s) -> bool:
	return XXmas.is_xiyou_save(s) and stocking_eligible(s) and not stocking_delivered(s) and not _ledger_blocks_grant(s)


# ==== 在线取样与空闲落奖 ====

## 仅做在线资格取样：不看 busy／_in_battle／_menu_open；
## 只要在红袜窗口 [23:30, 00:30) 且为西游档，立即落记到当前档 s 并原子写入按档轻量账本；返回 true 表示本轮新取得资格。
static func sample(s, _map_host = null) -> bool:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s):
		return false
	if stocking_delivered(s):
		sync_persistence(s)
		return false
	if _ledger_blocks_grant(s):
		return false
	if stocking_eligible(s):
		sync_persistence(s)
		return false
	if not XXmas.in_sock_window(s):
		return false
	var now_u := XXmas.now_unix()
	XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
	XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, now_u)
	_persist_state(s, true, false, now_u, "")
	return true


## 判断地图当前是否适合弹出红袜子到账或重折大厅叠加层
static func is_idle_for_delivery(map_host) -> bool:
	if map_host == null or not is_instance_valid(map_host) or not map_host.is_inside_tree():
		return false
	if map_host.player == null:
		return false
	if map_host.busy or map_host._in_battle or map_host._menu_open or map_host._s4_transform_running:
		return false
	if map_host.transfer_page != null:
		return false
	if map_host.has_method("scene_page_open") and map_host.scene_page_open():
		return false
	return true


## 地图空闲时把已取得资格的红袜子发入当前西游档（不重判窗口，跨 00:30 或退出重进本档后照常补发；
## 失败不置已领可重试；成功后写入仅含标量的按档账本，已领后重试或重复重进绝不重送，任何时点本档最多一件）
static func try_deliver(map_host, s = null) -> Dictionary:
	var target = s if s != null else XState.current
	if not XXmas.ENABLED:
		return {"ok": false, "why": "disabled"}
	if not XXmas.is_xiyou_save(target):
		return {"ok": false, "why": "not_xiyou"}
	var own_existing := _find_own_stocking(target)
	if not own_existing.is_empty():
		var existing := own_existing
		var ledger_row := _ledger_entry(target)
		var raw_eqat = XXmas.flag(target, FLAG_SOCK_QUALIFIED_AT, 0)
		var eqat := int(raw_eqat) if _is_int_value(raw_eqat) and int(raw_eqat) > 0 else int(ledger_row.get("qualified_at", 0))
		XXmas.set_flag(target, FLAG_SOCK_ELIGIBLE, true)
		if eqat > 0:
			XXmas.set_flag(target, FLAG_SOCK_QUALIFIED_AT, eqat)
		XXmas.set_flag(target, FLAG_SOCK_DELIVERED, true)
		XXmas.set_flag(target, FLAG_SOCK_INSTANCE_ID, str(existing.get("instanceId", "")))
		var eseed := _seed_for(target, existing)
		if eseed >= 0:
			XXmas.set_flag(target, FLAG_SOCK_GEN_SEED, eseed)
		XXmas.record_history(target, "special", "stocking")
		sync_persistence(target)
		_ensure_vigil(target)
		return {"ok": false, "why": "already_delivered"}
	if stocking_delivered(target):
		sync_persistence(target)
		return {"ok": false, "why": "already_delivered"}
	if not stocking_eligible(target):
		return {"ok": false, "why": "not_eligible"}
	if not is_idle_for_delivery(map_host):
		return {"ok": false, "why": "not_idle"}
	# 兜底：若未经 XSave.load_slot（如直接 from_dict）冷读进图且账本记已发，按标量重新生成红袜子而不重复发奖
	var entry := _ledger_entry(target)
	if _needs_recovery(target, entry):
		var restored := _restore_stocking_to_save(target, entry)
		if restored.is_empty():
			return {"ok": false, "why": "grant_failed"}
		return {"ok": true, "why": "", "item": restored, "recovered": true}
	if (not entry.is_empty() and bool(entry.get("delivered", false))) or _ledger_blocks_grant(target):
		return {"ok": false, "why": "already_delivered"}
	var res := XXmasShop.grant_stocking(target)
	if not bool(res.get("ok", false)):
		return {"ok": false, "why": str(res.get("why", "grant_failed"))}
	var inst: Dictionary = res.get("item", {})
	var iid := str(inst.get("instanceId", ""))
	var raw_qat = XXmas.flag(target, FLAG_SOCK_QUALIFIED_AT, 0)
	var qat := int(raw_qat) if _is_int_value(raw_qat) and int(raw_qat) > 0 else int(entry.get("qualified_at", 0))
	XXmas.set_flag(target, FLAG_SOCK_ELIGIBLE, true)
	if qat > 0:
		XXmas.set_flag(target, FLAG_SOCK_QUALIFIED_AT, qat)
	XXmas.set_flag(target, FLAG_SOCK_DELIVERED, true)
	XXmas.set_flag(target, FLAG_SOCK_INSTANCE_ID, iid)
	var gseed := XXmasShop.stocking_seed_of(inst)
	if gseed >= 0:
		XXmas.set_flag(target, FLAG_SOCK_GEN_SEED, gseed)
	_persist_state(target, true, true, qat, iid, gseed)
	if map_host.has_method("toast"):
		map_host.toast(STOCKING_TOAST)
	else:
		XToast.show_text(STOCKING_TOAST)
	return {"ok": true, "why": "", "item": inst}


func _process(delta: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	var s := XState.current
	if s != _bound_state:
		_bind_state(s, true)
	var override_key := XXmas.NOW_OVERRIDE + "|" + XXmas.TODAY_OVERRIDE
	var override_changed := override_key != _last_override_key
	if override_changed:
		_last_override_key = override_key
		_sample_accum = 0.0
	var override_on := override_key != "|"
	if not override_on and not override_changed and not _pending_lobby_refresh:
		_sample_accum += XSpeedGear.real_seconds(delta)
		if _sample_accum < SAMPLE_INTERVAL:
			return
		_sample_accum = 0.0
	tick_now()


## 立即执行一次取样＋空闲落奖＋大厅跨段检测（供测试单步推进及 _process 调用）
func tick_now() -> void:
	if host == null or not is_instance_valid(host):
		return
	var s := XState.current
	if s != _bound_state:
		_bind_state(s, true)
	# 1. 在线取样与持久化补存（战斗、菜单、事件、子页期间均照常执行；非西游档直接返回，零建键）
	if XXmas.ENABLED and XXmas.is_xiyou_save(s):
		sample(s, host)
	# 忙态（如在 GM 工具／设置菜单中切换圣诞日期或关闭测试模式）先记下待刷新标记，回地图空闲首帧立即重折大厅
	if host.map_id == XXmas.LOBBY_MAP_ID and _last_lobby_phase != "":
		var phase_now := XXmas.phase(s)
		if _last_lobby_phase != phase_now or (host.xmas_fx != null and not XXmas.lobby_visible(s)):
			_pending_lobby_refresh = true
	# 2. 地图空闲时：红袜子落奖 + 大厅跨段／切档刷新（含总开关切关或忙态切启封档后撤下叠加层）
	if not is_idle_for_delivery(host):
		return
	if XXmas.ENABLED and XXmas.is_xiyou_save(s) and not _delivering and stocking_pending(s):
		_delivering = true
		try_deliver(host, s)
		_delivering = false
	if host.map_id == XXmas.LOBBY_MAP_ID:
		var cur_phase := XXmas.phase(s)
		var has_stale_visual := host.xmas_fx != null and not XXmas.lobby_visible(s)
		if _pending_lobby_refresh or has_stale_visual or (_last_lobby_phase != cur_phase and _last_lobby_phase != ""):
			_flush_lobby_refresh(cur_phase)
		elif _last_lobby_phase == "":
			_last_lobby_phase = cur_phase
