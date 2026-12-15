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
## 2. 空闲补发、未存档冷读恢复与重试幂等（R2 P2-1）：
##    - 仅在回到地图空闲（not busy / not _in_battle / not _menu_open / 无传送页与子页面）时落奖，不再重判窗口，
##      跨过 00:30 离开长战或菜单、或退出重进本档也能照常补发；
##    - 发放成功后把内存置 stocking_delivered=true，同时在账本记为「已发待落盘」（delivered=true, saved=false）并暂存红袜快照；
##      若未存档即退出并冷读发奖前旧档，XSave 读档后（after_load）检测到本档尚无红袜即同步恢复这同一件与领讫状态，
##      避免永久丢件且绝不落盘战斗／菜单中间态；待玩家手动或自动存档成功（after_save）后将账本标记 saved=true 并清快照；
##      任何时点本档最多一件，发放失败可重试，已发放后重试或重复重进绝不重送；若某次账本落盘瞬时失败，后续心跳自动补存重试。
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


static func ledger_path() -> String:
	var raw := ledger_path_override if ledger_path_override != "" else XSave.dir().path_join(LEDGER_FILE)
	return XSaveSeal.resolve(raw)


## 稳定档身份键：绑定本档不可变 orb_seed 与开局固定存档位（西游档唯一，跨保存／读档／自动存档一致，绝不混用另一档）
static func save_identity(s) -> String:
	if not XXmas.is_xiyou_save(s):
		return ""
	return "xiyou:%d:%d" % [int(s.orb_seed), int(s.fixed_save_slot())]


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
		if int(parsed.get("version", 0)) != LEDGER_VERSION or not (parsed.get("entries") is Dictionary):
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
	var row = entries.get(sid)
	return row if row is Dictionary else {}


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


## 只读查询当前西游档（背包、已穿戴装备栏、大厅仓库）是否已拥有红袜子；绝不建 flags
static func has_stocking(s) -> bool:
	return not _find_stocking(s).is_empty()


static func _valid_stocking_snapshot(d) -> bool:
	return d is Dictionary and XXmas.is_stocking(d) \
		and str(d.get("kind", "")) == "armor" and d.get("base") != null \
		and d.get("params") is Array and (d.get("params") as Array).size() == 8 \
		and d.get("traits") is Array and d.get("meta") is Dictionary and d.get("etypeId") != null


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
	if not bool(entry.get("delivered", false)):
		return false
	if bool(entry.get("saved", false)):
		return false
	if bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false)):
		return false
	if has_stocking(s):
		return false
	return true


static func _persist_state(s, eligible: bool, delivered: bool, qualified_at := -1, instance_id := "", saved := false, item_snapshot: Dictionary = {}) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var sid := save_identity(s)
	if sid == "":
		return false
	var l = _load_ledger()
	if not (l is Dictionary):
		return false
	var entries: Dictionary = l.get("entries", {})
	var cur: Dictionary = entries.get(sid, {}) if entries.get(sid) is Dictionary else {}
	var next_elig := eligible or bool(cur.get("eligible", false))
	var next_deliv := delivered or bool(cur.get("delivered", false))
	var next_saved := saved or bool(cur.get("saved", false))
	var next_qat := int(cur.get("qualified_at", 0))
	if qualified_at > 0 and next_qat <= 0:
		next_qat = qualified_at
	var next_iid := str(cur.get("instance_id", ""))
	if instance_id != "":
		next_iid = instance_id
	var cur_item: Dictionary = cur.get("item", {}) if cur.get("item") is Dictionary else {}
	var next_item: Dictionary = {}
	if not next_saved:
		if not item_snapshot.is_empty() and _valid_stocking_snapshot(item_snapshot):
			next_item = item_snapshot.duplicate(true)
		elif not cur_item.is_empty() and _valid_stocking_snapshot(cur_item):
			next_item = cur_item.duplicate(true)
	if not cur.is_empty() and bool(cur.get("eligible", false)) == next_elig \
			and bool(cur.get("delivered", false)) == next_deliv \
			and bool(cur.get("saved", false)) == next_saved \
			and int(cur.get("qualified_at", 0)) == next_qat \
			and str(cur.get("instance_id", "")) == next_iid \
			and JSON.stringify(cur_item) == JSON.stringify(next_item):
		return true
	var next: Dictionary = l.duplicate(true)
	next["version"] = LEDGER_VERSION
	if not (next.get("entries") is Dictionary):
		next["entries"] = {}
	var row := {
		"eligible": next_elig,
		"delivered": next_deliv,
		"saved": next_saved,
		"qualified_at": next_qat,
		"instance_id": next_iid,
	}
	if not next_item.is_empty():
		row["item"] = next_item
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
	var qat := int(XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0))
	var iid := str(XXmas.flag(s, FLAG_SOCK_INSTANCE_ID, ""))
	if iid == "" and not sock.is_empty():
		iid = str(sock.get("instanceId", ""))
	return _persist_state(s, mem_elig or mem_deliv or not sock.is_empty(), mem_deliv or not sock.is_empty(), qat, iid, false, sock)


## 把账本里「已发待落盘」的红袜子恢复进当前西游档，保证冷读旧档时物品与领讫状态一致且任何时点本档最多一件
static func _restore_stocking_to_save(s: XState, entry: Dictionary) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {}
	var existing := _find_stocking(s)
	if not existing.is_empty():
		var eqat := int(XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0))
		if eqat <= 0:
			eqat = int(entry.get("qualified_at", 0))
		XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
		if eqat > 0:
			XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, eqat)
		XXmas.set_flag(s, FLAG_SOCK_DELIVERED, true)
		XXmas.set_flag(s, FLAG_SOCK_INSTANCE_ID, str(existing.get("instanceId", "")))
		XXmas.record_history(s, "special", "stocking")
		return existing
	var qat := int(entry.get("qualified_at", 0))
	var inst := {}
	var saved_item = entry.get("item")
	if _valid_stocking_snapshot(saved_item):
		inst = (saved_item as Dictionary).duplicate(true)
		var orig_iid := str(inst.get("instanceId", ""))
		if _has_instance_id(s, orig_iid):
			inst.erase("instanceId")
		inst = XXmasShop._finalize_xmas_instance(s, inst, "armor", XXmas.ARMOR_STOCKING, {"source": "xmas_stocking"})
		s.register_gear(inst)
		s.gear.append(inst)
		if not s.owns_gear(inst):
			return {}
		XXmas.record_history(s, "special", "stocking")
	else:
		# 兼容仅记了 delivered=true 的旧版账本：走统一发奖接口兜底补发一件，并把快照回写账本（saved 仍保持 false）
		var res := XXmasShop.grant_stocking(s)
		if not bool(res.get("ok", false)):
			return {}
		inst = res.get("item", {})
		_persist_state(s, true, true, qat, str(inst.get("instanceId", "")), false, inst)
	var iid := str(inst.get("instanceId", ""))
	XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
	if qat > 0:
		XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, qat)
	XXmas.set_flag(s, FLAG_SOCK_DELIVERED, true)
	XXmas.set_flag(s, FLAG_SOCK_INSTANCE_ID, iid)
	return inst


## XSave._load_data 末尾调用：
## 1) 仅西游档生效，天启篇与空档零读写；
## 2) 若账本记为「已发待落盘」且旧档里尚无红袜子，读档当下即恢复那同一件红袜子与领讫状态（saved 维持 false 直到真正存盘）；
## 3) 若读进来的档已含红袜子或已落盘领讫标记，则不再补发，并把尚未标 saved=true 的账本自愈补齐。
static func after_load(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var entry := _ledger_entry(s)
	var sock := _find_stocking(s)
	var mem_deliv := bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false))
	if not sock.is_empty() or mem_deliv:
		if not sock.is_empty() and not mem_deliv:
			var qat_fix := int(entry.get("qualified_at", 0))
			XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
			if qat_fix > 0:
				XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, qat_fix)
			XXmas.set_flag(s, FLAG_SOCK_DELIVERED, true)
			XXmas.set_flag(s, FLAG_SOCK_INSTANCE_ID, str(sock.get("instanceId", "")))
			XXmas.record_history(s, "special", "stocking")
		if not entry.is_empty() and not bool(entry.get("saved", false)):
			var qat_done := int(XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, int(entry.get("qualified_at", 0))))
			var iid_done := str(XXmas.flag(s, FLAG_SOCK_INSTANCE_ID, str(sock.get("instanceId", ""))))
			_persist_state(s, true, true, qat_done, iid_done, true, {})
		return false
	if not _needs_recovery(s, entry):
		return false
	return not _restore_stocking_to_save(s, entry).is_empty()


## XSave.save / XSave.save_auto 成功写盘后调用：
## 若当前西游档已领到红袜子，确认已随存档落盘（账本置 saved=true 并清空暂存快照）；非西游档零操作。
static func after_save(s) -> bool:
	if not PERSIST_ON_QUALIFY or not XXmas.is_xiyou_save(s):
		return false
	var sock := _find_stocking(s)
	var mem_deliv := bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false))
	if mem_deliv or not sock.is_empty():
		var qat := int(XXmas.flag(s, FLAG_SOCK_QUALIFIED_AT, 0))
		var iid := str(XXmas.flag(s, FLAG_SOCK_INSTANCE_ID, str(sock.get("instanceId", ""))))
		return _persist_state(s, true, true, qat, iid, true, {})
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
	if bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false)) or has_stocking(s):
		return true
	var entry := _ledger_entry(s)
	if not bool(entry.get("delivered", false)):
		return false
	# 只有账本已确认随存档落盘（saved=true）才视作旧档已领；
	# 「已发待落盘」且本档尚无红袜时返回 false（令物品与领讫状态一致，供读档或进图恢复）
	return bool(entry.get("saved", false))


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
	_persist_state(s, true, false, now_u, "", false, {})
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
## 失败不置已领可重试；成功后记为「已发待落盘」写入按档账本，已领后重试或重复重进绝不重送，任何时点本档最多一件）
static func try_deliver(map_host, s = null) -> Dictionary:
	var target = s if s != null else XState.current
	if not XXmas.ENABLED:
		return {"ok": false, "why": "disabled"}
	if not XXmas.is_xiyou_save(target):
		return {"ok": false, "why": "not_xiyou"}
	if has_stocking(target):
		var existing := _find_stocking(target)
		var eqat := int(XXmas.flag(target, FLAG_SOCK_QUALIFIED_AT, int(_ledger_entry(target).get("qualified_at", 0))))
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
	# 兜底：若未经 XSave.load_slot（如直接 from_dict）冷读进图且账本为「已发待落盘」，恢复同一件红袜子而不重复发奖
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
	var qat := int(XXmas.flag(target, FLAG_SOCK_QUALIFIED_AT, 0))
	if qat <= 0:
		qat = int(entry.get("qualified_at", 0))
	XXmas.set_flag(target, FLAG_SOCK_ELIGIBLE, true)
	if qat > 0:
		XXmas.set_flag(target, FLAG_SOCK_QUALIFIED_AT, qat)
	XXmas.set_flag(target, FLAG_SOCK_DELIVERED, true)
	XXmas.set_flag(target, FLAG_SOCK_INSTANCE_ID, iid)
	_persist_state(target, true, true, qat, iid, false, inst)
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
