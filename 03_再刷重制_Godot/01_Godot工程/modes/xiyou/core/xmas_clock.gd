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
## 2. 空闲补发、冷读按实例号幂等恢复与坏账本安全降级（R3 P2-1）：
##    - 仅在回到地图空闲（not busy / not _in_battle / not _menu_open / 无传送页与子页面）时落奖，不再重判窗口，
##      跨过 00:30 离开长战或菜单、或退出重进本档也能照常补发；
##    - 发放成功后把内存置 stocking_delivered=true，同时在账本记下 delivered=true、instance_id 与完整红袜快照 item，
##      且该快照不因手动或自动存档确认而清除（不再依赖 saved 标记判断落盘）；
##    - 任何西游档冷读（after_load）时，先严格校验整行与快照装备字段（qualified_at 等为整数，params／traits／meta／augmentSlots 等逐项核对），
##      任一不合格即整行忽略并记一条警告日志，读档照常成功、不补发、不报脚本错误；
##    - 校验通过且账本记已发、而本档背包／穿戴／仓库里都没有这件红袜（同实例号或任意红袜）时，按快照补回同一件红袜与领讫状态；
##      若已有同实例号（或已持有红袜）则不动装备列表（按实例号幂等，任何时点一份档最多一件）；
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

## 按档身份绑定的红袜子轻量账本（存放在 XSave.dir()，仅记资格与发奖状态，绝不写战斗／菜单中间态）
const LEDGER_FILE := "xmas_stocking_v1.json"
const LEDGER_VERSION := 1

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

## 红袜子到账提示语（草稿，待小A 文字审）
static var STOCKING_TOAST := "平安夜礼物：获得「圣诞老人的红袜子」！（已放入背包）"

var host: XMapScene = null
var _bound_state: XState = null
var _last_lobby_phase := ""
var _pending_lobby_refresh := false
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
		return not is_nan(v) and not is_inf(v) and floor(v) == v
	return false


static func _is_num_value(v) -> bool:
	if v is int:
		return true
	if v is float:
		return not is_nan(v) and not is_inf(v)
	return false


static func _valid_instance_id(iid: String) -> bool:
	var trimmed := iid.strip_edges()
	if trimmed == "" or trimmed != iid:
		return false
	if iid.begins_with("xg:"):
		var num_part := iid.substr(3)
		return num_part != "" and num_part.is_valid_int() and int(num_part) >= 0
	return true


static func _log_bad_row(sid: String, reason: String) -> void:
	_ledger_error = "bad_row:" + reason
	var key := "%s|%s" % [sid, reason]
	if _logged_bad_rows.has(key):
		return
	_logged_bad_rows[key] = true
	push_warning("XXmasClock: 忽略损坏的红袜账本行 %s（%s）" % [sid, reason])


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
			return null
		var json := JSON.new()
		if json.parse(str(r.text)) != OK or not (json.data is Dictionary):
			_ledger_error = "corrupt"
			_ledger = null
			_ledger_loaded_path = p
			return null
		var parsed: Dictionary = json.data
		var ver = parsed.get("version")
		if not _is_int_value(ver) or int(ver) != LEDGER_VERSION or not (parsed.get("entries") is Dictionary):
			_ledger_error = "bad_schema"
			_ledger = null
			_ledger_loaded_path = p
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
	var err := _validate_ledger_row(row)
	if err != "":
		_log_bad_row(sid, err)
		return {}
	return row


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


## 严格校验红袜子装备快照：所有核心与常见装备字段类型必须与正常装备完全一致，逐项核对 params／traits／meta／augmentSlots 等；
## 返回空串表示合法，否则返回具体失败原因（绝不触发脚本类型转换错误）
static func _validate_stocking_snapshot(d) -> String:
	if not (d is Dictionary):
		return "snapshot_not_dict"
	var rec: Dictionary = d
	if not (rec.get("kind") is String) or str(rec["kind"]) != "armor":
		return "bad_kind"
	if not rec.has("base") or not _is_int_value(rec["base"]) or int(rec["base"]) != XXmas.ARMOR_STOCKING:
		return "bad_base"
	if not rec.has("id") or not _is_int_value(rec["id"]) or int(rec["id"]) != XXmas.ARMOR_STOCKING:
		return "bad_id"
	if not rec.has("etypeId") or not _is_int_value(rec["etypeId"]) or int(rec["etypeId"]) != 17:
		return "bad_etypeId"
	if rec.has("atypeId") and (not _is_int_value(rec["atypeId"]) or int(rec["atypeId"]) < 0):
		return "bad_atypeId"
	if not rec.has("instanceId") or not (rec["instanceId"] is String) or not _valid_instance_id(str(rec["instanceId"])):
		return "bad_instanceId"
	if not rec.has("name") or not (rec["name"] is String) or str(rec["name"]).strip_edges() == "":
		return "bad_name"
	if not rec.has("price") or not _is_int_value(rec["price"]) or int(rec["price"]) != 0:
		return "bad_price"
	if rec.has("_xmas") and (not (rec["_xmas"] is bool) or not bool(rec["_xmas"])):
		return "bad_xmas_tag"
	for sk in ["baseName", "description", "note"]:
		if rec.has(sk) and not (rec[sk] is String):
			return "bad_" + sk
	for ik in ["iconIndex", "upgradeSlots", "originalUpgradeSlots", "boostCount"]:
		if rec.has(ik) and (not _is_int_value(rec[ik]) or int(rec[ik]) < 0):
			return "bad_" + ik
	# params：必须为 8 项有限数字数组
	if not (rec.get("params") is Array):
		return "bad_params"
	var params: Array = rec["params"]
	if params.size() != 8:
		return "bad_params_len"
	for i in range(8):
		if not _is_num_value(params[i]):
			return "bad_params_%d" % i
	# traits：必须为数组，逐项核对 code／dataId／value
	if not (rec.get("traits") is Array):
		return "bad_traits"
	for t in rec["traits"]:
		if not (t is Dictionary):
			return "bad_trait_item"
		var td: Dictionary = t
		if not td.has("code") or not _is_int_value(td["code"]):
			return "bad_trait_code"
		if not td.has("dataId") or not _is_int_value(td["dataId"]):
			return "bad_trait_dataId"
		if not td.has("value") or not _is_num_value(td["value"]):
			return "bad_trait_value"
	# meta：必须为字典，键为 String、值为标量，PushDct／quality／ici 形状合法
	if not (rec.get("meta") is Dictionary):
		return "bad_meta"
	var meta: Dictionary = rec["meta"]
	for mk in meta:
		if not (mk is String):
			return "bad_meta_key"
		var mv = meta[mk]
		if not (mv is bool or mv is String or _is_num_value(mv)):
			return "bad_meta_val:" + str(mk)
	if meta.has(XXmas.PUSH_DCT) and (not (meta[XXmas.PUSH_DCT] is bool) or not bool(meta[XXmas.PUSH_DCT])):
		return "bad_meta_push_dct"
	for qk in ["quality", "ici"]:
		if meta.has(qk):
			var qv = meta[qk]
			var q_ok := _is_int_value(qv) or (qv is String and str(qv).strip_edges().is_valid_int())
			if not q_ok:
				return "bad_meta_" + qk
	if rec.has("yep") and not (rec["yep"] is Dictionary):
		return "bad_yep"
	if rec.has("affixIds"):
		if not (rec["affixIds"] is Array):
			return "bad_affixIds"
		for af in rec["affixIds"]:
			if not (af is Dictionary):
				return "bad_affix_item"
			var afd: Dictionary = af
			if not (afd.get("table") is String) or not _is_int_value(afd.get("id")) or not (afd.get("kind") is String):
				return "bad_affix_fields"
	if rec.has("upgrades"):
		if not (rec["upgrades"] is Array):
			return "bad_upgrades"
		for u in rec["upgrades"]:
			if not (u is String or u is bool or _is_num_value(u)):
				return "bad_upgrade_item"
	if rec.has("equipment"):
		if not (rec["equipment"] is Dictionary):
			return "bad_equipment"
		var eq: Dictionary = rec["equipment"]
		for ek in ["slots", "slotVariance", "variance"]:
			if eq.has(ek) and not _is_int_value(eq[ek]):
				return "bad_equipment_" + ek
		if eq.has("affixes") and not (eq["affixes"] is Array):
			return "bad_equipment_affixes"
		if eq.has("suits"):
			if not (eq["suits"] is Array):
				return "bad_equipment_suits"
			for suit_id in eq["suits"]:
				if not _is_int_value(suit_id):
					return "bad_equipment_suit_id"
	# XOrbs 宝珠插槽三件套逐项校验
	var has_aug_slots := rec.has("augmentSlots")
	var aug_len := -1
	if has_aug_slots:
		if not (rec["augmentSlots"] is Array):
			return "bad_augmentSlots"
		var slots: Array = rec["augmentSlots"]
		aug_len = slots.size()
		for slot_t in slots:
			if not (slot_t is String):
				return "bad_augmentSlots_item"
	if rec.has("augmentSlotEnable"):
		if not has_aug_slots or not (rec["augmentSlotEnable"] is Array):
			return "bad_augmentSlotEnable"
		var en: Array = rec["augmentSlotEnable"]
		if en.size() != aug_len:
			return "bad_augmentSlotEnable_len"
		for flag_v in en:
			if not (flag_v is bool):
				return "bad_augmentSlotEnable_item"
	if rec.has("augmentSlotItems"):
		if not has_aug_slots or not (rec["augmentSlotItems"] is Array):
			return "bad_augmentSlotItems"
		var held: Array = rec["augmentSlotItems"]
		if held.size() != aug_len:
			return "bad_augmentSlotItems_len"
		for held_v in held:
			if not (held_v is String):
				return "bad_augmentSlotItems_item"
	if not XSave._valid_gear(rec):
		return "invalid_gear"
	return ""


static func _valid_stocking_snapshot(d) -> bool:
	return _validate_stocking_snapshot(d) == ""


## 严格校验账本单行：所有字段类型与一致性均须合格；返回空串表示合法，否则返回错误原因
static func _validate_ledger_row(row) -> String:
	if not (row is Dictionary):
		return "row_not_dict"
	var d: Dictionary = row
	if not d.has("eligible") or not (d["eligible"] is bool):
		return "bad_eligible"
	if not d.has("delivered") or not (d["delivered"] is bool):
		return "bad_delivered"
	if not d.has("qualified_at") or not _is_int_value(d["qualified_at"]) or int(d["qualified_at"]) < 0:
		return "bad_qualified_at"
	if not d.has("instance_id") or not (d["instance_id"] is String):
		return "bad_instance_id"
	if d.has("saved") and not (d["saved"] is bool):
		return "bad_saved"
	var elig := bool(d["eligible"])
	var deliv := bool(d["delivered"])
	var iid := str(d["instance_id"])
	if deliv:
		if not elig:
			return "delivered_without_eligible"
		if iid == "" or not _valid_instance_id(iid):
			return "delivered_bad_instance_id"
		if not d.has("item"):
			return "delivered_missing_item"
		var snap_err := _validate_stocking_snapshot(d["item"])
		if snap_err != "":
			return "bad_item:" + snap_err
		if str((d["item"] as Dictionary).get("instanceId", "")) != iid:
			return "instance_id_mismatch"
	else:
		if d.has("item"):
			return "unexpected_item_before_delivery"
	return ""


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
	if _validate_ledger_row(entry) != "":
		return false
	if not bool(entry["delivered"]):
		return false
	var expected_iid := str(entry["instance_id"])
	if not _find_stocking_by_id(s, expected_iid).is_empty():
		return false
	if has_stocking(s):
		return false
	return true


static func _persist_state(s, eligible: bool, delivered: bool, qualified_at := -1, instance_id := "", item_snapshot: Dictionary = {}) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var sid := save_identity(s)
	if sid == "":
		return false
	var l = _load_ledger()
	if not (l is Dictionary):
		return false
	var entries: Dictionary = l.get("entries", {})
	var cur: Dictionary = {}
	if entries.has(sid):
		var raw_cur = entries.get(sid)
		var cur_err := _validate_ledger_row(raw_cur)
		if cur_err == "":
			cur = raw_cur
		else:
			_log_bad_row(sid, cur_err)
			return false
	var next_elig := eligible or bool(cur.get("eligible", false))
	var next_deliv := delivered or bool(cur.get("delivered", false))
	var next_qat := int(cur.get("qualified_at", 0))
	if qualified_at > 0 and next_qat <= 0:
		next_qat = qualified_at
	var next_iid := str(cur.get("instance_id", ""))
	if next_iid == "" and instance_id != "" and _valid_instance_id(instance_id):
		next_iid = instance_id
	# 快照不因存盘确认而清除：已有合法快照保持不变，尚无快照且传入合法快照则写入
	var cur_item: Dictionary = cur.get("item", {}) if cur.get("item") is Dictionary else {}
	var next_item: Dictionary = {}
	if next_deliv:
		if not cur_item.is_empty() and _valid_stocking_snapshot(cur_item):
			next_item = cur_item.duplicate(true)
			if next_iid == "":
				next_iid = str(next_item.get("instanceId", ""))
		elif not item_snapshot.is_empty() and _valid_stocking_snapshot(item_snapshot):
			next_item = item_snapshot.duplicate(true)
			next_iid = str(next_item.get("instanceId", ""))
		else:
			return false
		next_elig = true
	var row := {
		"eligible": next_elig,
		"delivered": next_deliv,
		"qualified_at": next_qat,
		"instance_id": next_iid,
	}
	if not next_item.is_empty():
		row["item"] = next_item
	if _validate_ledger_row(row) != "":
		return false
	if not cur.is_empty() and not cur.has("saved") \
			and bool(cur.get("eligible", false)) == next_elig \
			and bool(cur.get("delivered", false)) == next_deliv \
			and int(cur.get("qualified_at", 0)) == next_qat \
			and str(cur.get("instance_id", "")) == next_iid \
			and JSON.stringify(cur_item) == JSON.stringify(next_item):
		return true
	var next: Dictionary = l.duplicate(true)
	next["version"] = LEDGER_VERSION
	if not (next.get("entries") is Dictionary):
		next["entries"] = {}
	next["entries"][sid] = row
	return _write_ledger(next)


## 补存内存中的红袜资格／已领状态到按档账本（用于瞬时写盘失败后的重试；绝不写战斗／菜单中间态）
static func sync_persistence(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var mem_elig := bool(XXmas.flag(s, FLAG_SOCK_ELIGIBLE, false))
	var mem_deliv := bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false))
	var sock := _find_stocking(s)
	if not mem_elig and not mem_deliv and sock.is_empty():
		return false
	var raw_qat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
	var qat := int(raw_qat) if _is_int_value(raw_qat) and int(raw_qat) >= 0 else 0
	var iid := str(sock.get("instanceId", "")) if not sock.is_empty() else str(XXmas.flag(s, FLAG_SOCK_INSTANCE_ID, ""))
	return _persist_state(s, mem_elig or mem_deliv or not sock.is_empty(), mem_deliv or not sock.is_empty(), qat, iid, sock)


## 把账本里已校验通过的红袜快照按实例号补回当前西游档（已有同实例号或已有红袜时绝不补发，一份档最多一件）
static func _restore_stocking_to_save(s: XState, entry: Dictionary) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {}
	if _validate_ledger_row(entry) != "" or not bool(entry["delivered"]):
		return {}
	var expected_iid := str(entry["instance_id"])
	var existing := _find_stocking_by_id(s, expected_iid)
	if existing.is_empty():
		existing = _find_stocking(s)
	var qat := int(entry["qualified_at"])
	if not existing.is_empty():
		var raw_eqat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
		var eqat := int(raw_eqat) if _is_int_value(raw_eqat) and int(raw_eqat) > 0 else qat
		XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
		if eqat > 0:
			XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, eqat)
		XXmas.set_flag(s, FLAG_SOCK_DELIVERED, true)
		XXmas.set_flag(s, FLAG_SOCK_INSTANCE_ID, str(existing.get("instanceId", "")))
		XXmas.record_history(s, "special", "stocking")
		return existing
	var saved_item: Dictionary = entry["item"]
	var inst: Dictionary = saved_item.duplicate(true)
	var orig_iid := str(inst.get("instanceId", ""))
	if _has_instance_id(s, orig_iid):
		inst.erase("instanceId")
	inst = XXmasShop._finalize_xmas_instance(s, inst, "armor", XXmas.ARMOR_STOCKING, {"source": "xmas_stocking"})
	s.register_gear(inst)
	s.gear.append(inst)
	if not s.owns_gear(inst):
		return {}
	XXmas.record_history(s, "special", "stocking")
	var iid := str(inst.get("instanceId", ""))
	XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
	if qat > 0:
		XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, qat)
	XXmas.set_flag(s, FLAG_SOCK_DELIVERED, true)
	XXmas.set_flag(s, FLAG_SOCK_INSTANCE_ID, iid)
	return inst


## XSave._load_data 末尾调用：
## 1) 仅西游档生效，天启篇与空档零读写；
## 2) 先严格校验账本整行与快照装备字段，坏行直接忽略并记日志，读档照常成功、不补发、不改旗标、不报脚本错误；
## 3) 若账本记已发且本档背包／穿戴／仓库里已有同实例号（或已有红袜），不动装备列表（仅同步旗标，必要时补存账本快照）；
## 4) 若账本记已发且本档背包／穿戴／仓库里没有该红袜，按快照补回这同一件（按实例号幂等，一份档最多一件）。
static func after_load(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var entry := _ledger_entry(s)
	var sock := _find_stocking(s)
	if not sock.is_empty():
		var mem_deliv := bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false))
		if not mem_deliv:
			var qat_fix := int(entry.get("qualified_at", 0)) if not entry.is_empty() else 0
			XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
			if qat_fix > 0:
				XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, qat_fix)
			XXmas.set_flag(s, FLAG_SOCK_DELIVERED, true)
			XXmas.set_flag(s, FLAG_SOCK_INSTANCE_ID, str(sock.get("instanceId", "")))
			XXmas.record_history(s, "special", "stocking")
		# 账本完好且尚未记录本档已发／快照时（如先前写盘失败后读回带袜自动档），自愈补写并保留快照
		if _ledger_error == "" and (entry.is_empty() or not bool(entry.get("delivered", false)) or not entry.has("item")):
			var raw_qat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
			var qat_done := int(raw_qat) if _is_int_value(raw_qat) and int(raw_qat) > 0 else (int(entry.get("qualified_at", 0)) if not entry.is_empty() else 0)
			var iid_done := str(sock.get("instanceId", ""))
			_persist_state(s, true, true, qat_done, iid_done, sock)
		return false
	if not _needs_recovery(s, entry):
		return false
	return not _restore_stocking_to_save(s, entry).is_empty()


## XSave.save / XSave.save_auto 成功写盘后调用：
## 仅同步已持有红袜或已获资格的西游档到账本，活动期内绝不因存盘确认清除红袜快照；普通档与非西游档零操作。
static func after_save(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var sock := _find_stocking(s)
	if not sock.is_empty():
		var raw_qat = XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0)
		var qat := int(raw_qat) if _is_int_value(raw_qat) and int(raw_qat) >= 0 else 0
		var iid := str(sock.get("instanceId", ""))
		return _persist_state(s, true, true, qat, iid, sock)
	if bool(XXmas.flag(s, FLAG_SOCK_ELIGIBLE, false)):
		return sync_persistence(s)
	return false


# ==== 只读状态查询（绝不建 flags） ====

static func stocking_eligible(s) -> bool:
	if not XXmas.is_xiyou_save(s):
		return false
	if bool(XXmas.flag(s, FLAG_SOCK_ELIGIBLE, false)) or has_stocking(s):
		return true
	return bool(_ledger_entry(s).get("eligible", false))


static func stocking_delivered(s) -> bool:
	if not XXmas.is_xiyou_save(s):
		return false
	return bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false)) or has_stocking(s)


static func stocking_pending(s) -> bool:
	return XXmas.is_xiyou_save(s) and stocking_eligible(s) and not stocking_delivered(s)


# ==== 在线取样与空闲落奖 ====

## 仅做在线资格取样：不看 busy／_in_battle／_menu_open；
## 只要在红袜窗口 [23:30, 00:30) 且为西游档，立即落记到当前档 s 并原子写入按档轻量账本；返回 true 表示本轮新取得资格。
static func sample(s, _map_host = null) -> bool:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s):
		return false
	if stocking_delivered(s):
		sync_persistence(s)
		return false
	if stocking_eligible(s):
		sync_persistence(s)
		return false
	if not XXmas.in_sock_window(s):
		return false
	var now_u := XXmas.now_unix()
	XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
	XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, now_u)
	_persist_state(s, true, false, now_u, "", {})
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
## 失败不置已领可重试；成功后写入带完整快照的按档账本，已领后重试或重复重进绝不重送，任何时点本档最多一件）
static func try_deliver(map_host, s = null) -> Dictionary:
	var target = s if s != null else XState.current
	if not XXmas.ENABLED:
		return {"ok": false, "why": "disabled"}
	if not XXmas.is_xiyou_save(target):
		return {"ok": false, "why": "not_xiyou"}
	if has_stocking(target):
		var existing := _find_stocking(target)
		var ledger_row := _ledger_entry(target)
		var raw_eqat = XXmas.flag(target, FLAG_SOCK_QUALIFIED_AT, 0)
		var eqat := int(raw_eqat) if _is_int_value(raw_eqat) and int(raw_eqat) > 0 else int(ledger_row.get("qualified_at", 0))
		XXmas.set_flag(target, FLAG_SOCK_ELIGIBLE, true)
		if eqat > 0:
			XXmas.set_flag(target, FLAG_SOCK_QUALIFIED_AT, eqat)
		XXmas.set_flag(target, FLAG_SOCK_DELIVERED, true)
		XXmas.set_flag(target, FLAG_SOCK_INSTANCE_ID, str(existing.get("instanceId", "")))
		XXmas.record_history(target, "special", "stocking")
		sync_persistence(target)
		return {"ok": false, "why": "already_delivered"}
	if stocking_delivered(target):
		sync_persistence(target)
		return {"ok": false, "why": "already_delivered"}
	if not stocking_eligible(target):
		return {"ok": false, "why": "not_eligible"}
	if not is_idle_for_delivery(map_host):
		return {"ok": false, "why": "not_idle"}
	# 兜底：若未经 XSave.load_slot（如直接 from_dict）冷读进图且账本记已发，按快照恢复同一件红袜子而不重复发奖
	var entry := _ledger_entry(target)
	if _needs_recovery(target, entry):
		var restored := _restore_stocking_to_save(target, entry)
		if restored.is_empty():
			return {"ok": false, "why": "grant_failed"}
		return {"ok": true, "why": "", "item": restored, "recovered": true}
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
	_persist_state(target, true, true, qat, iid, inst)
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
	var override_on := XXmas.NOW_OVERRIDE != "" or XXmas.TODAY_OVERRIDE != ""
	if not override_on:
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
