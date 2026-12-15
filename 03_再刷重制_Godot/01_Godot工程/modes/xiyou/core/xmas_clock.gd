class_name XXmasClock
extends Node
## 【小A·T797·未经审查】圣诞活动常驻在线计时器：红袜子在线取样、地图空闲补发与大厅在图跨段刷新（D358）。
## 依据：重制设定/圣诞活动_v0.6_整理稿.md、协作交接/核查报告/圣诞_接口审_小o.md（P1-1、P1-2、§3.6、第五节、第六节 B 行）。
##
## 设计要点：
## 1. 在线取样与空闲发放严格拆开（P1-1）：
##    - 本节点挂在 XMapScene 下并设为 PROCESS_MODE_ALWAYS，不绑角色、事件或空闲判断；
##    - 在地图、长战斗（chars 被禁用）、主菜单或独立页面打开期间照常按实时钟取样；
##    - 只要在红袜窗口 [2026-12-24 23:30, 2026-12-25 00:30) 内处于活跃西游档，立即把资格写入当前档 s.flags["xmas_2026"]。
## 2. 空闲补发与重试幂等：
##    - 仅在回到地图空闲（not busy / not _in_battle / not _menu_open / 无传送页与子页面）时落奖，不再重判窗口，
##      跨过 00:30 离开长战或菜单也能照常补发；
##    - 发放成功后才置 stocking_delivered=true，发放失败可重试，已发放后重试绝不重送。
## 3. 跨档隔离与在图跨段刷新（第五节）：
##    - 空档与天启篇档完全旁路，绝不建 flags、绝不发奖；
##    - 切档、回标题或场景销毁时清掉本节点挂钩与排队状态，资格严格归属当前在线西游档，不跨档广播；
##    - 停在 Map004 期间跨过活动阶段边界（如 12-23→12-24、01-02→01-03、01-05→01-06）且地图空闲时，仅重折圣诞大厅叠加层与 84～89 事件。

## s.flags["xmas_2026"] 下的红袜子状态键
const FLAG_SOCK_ELIGIBLE := "stocking_eligible"
const FLAG_SOCK_DELIVERED := "stocking_delivered"
const FLAG_SOCK_QUALIFIED_AT := "stocking_qualified_at"
const FLAG_SOCK_INSTANCE_ID := "stocking_instance_id"

## 真实时间取样间隔（秒）；测试注入时钟时每帧即时响应
const SAMPLE_INTERVAL := 0.5

## 取得资格时若恰好处于手机端空闲态，借现有 XAutoSave.checkpoint 做一次轻量落盘（桌面或战斗／菜单中按 XAutoSave 规则跳过，不干扰手动存档位）
static var PERSIST_ON_QUALIFY := true

## 红袜子到账提示语（草稿，待小A 文字审）
static var STOCKING_TOAST := "平安夜礼物：获得「圣诞老人的红袜子」！（已放入背包）"

var host: XMapScene = null
var _bound_state: XState = null
var _last_lobby_phase := ""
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
	_sample_accum = 0.0
	_delivering = false


## XMapScene.load_map 完成后同步当前大厅阶段基线，避免刚载完图又重复刷新一次
func on_map_loaded(new_map_id: int) -> void:
	var s := XState.current
	if s != _bound_state:
		_bind_state(s, false)
	_last_lobby_phase = XXmas.phase(s) if new_map_id == XXmas.LOBBY_MAP_ID else ""


func _bind_state(s, sync_overlay := true) -> void:
	_bound_state = s if s is XState else null
	_sample_accum = 0.0
	_delivering = false
	var cur_phase := XXmas.phase(_bound_state)
	if host != null and is_instance_valid(host) and host.map_id == XXmas.LOBBY_MAP_ID:
		var need_refresh := sync_overlay and (_last_lobby_phase != cur_phase or (host.xmas_fx != null and not XXmas.lobby_visible(_bound_state)))
		_last_lobby_phase = cur_phase
		if need_refresh and is_idle_for_delivery(host) and host.has_method("refresh_xmas_lobby"):
			host.refresh_xmas_lobby()
	else:
		_last_lobby_phase = ""


# ==== 只读状态查询（绝不建 flags） ====

static func stocking_eligible(s) -> bool:
	return bool(XXmas.flag(s, FLAG_SOCK_ELIGIBLE, false))


static func stocking_delivered(s) -> bool:
	return bool(XXmas.flag(s, FLAG_SOCK_DELIVERED, false))


static func stocking_pending(s) -> bool:
	return XXmas.is_xiyou_save(s) and stocking_eligible(s) and not stocking_delivered(s)


# ==== 在线取样与空闲落奖 ====

## 仅做在线资格取样：不看 busy／_in_battle／_menu_open；
## 只要在红袜窗口 [23:30, 00:30) 且为西游档，立即落记到当前档 s；返回 true 表示本轮新取得资格。
static func sample(s, map_host = null) -> bool:
	if not XXmas.ENABLED or not XXmas.is_xiyou_save(s):
		return false
	if stocking_delivered(s) or stocking_eligible(s):
		return false
	if not XXmas.in_sock_window(s):
		return false
	XXmas.set_flag(s, FLAG_SOCK_ELIGIBLE, true)
	XXmas.set_flag(s, FLAG_SOCK_QUALIFIED_AT, XXmas.now_unix())
	if PERSIST_ON_QUALIFY and map_host != null and is_instance_valid(map_host) and XAutoSave.blocker(map_host) == "":
		XAutoSave.checkpoint(map_host, "xmas_sock")
	return true


## 判断地图当前是否适合弹出红袜子到账或重折大厅叠加层
static func is_idle_for_delivery(map_host) -> bool:
	if map_host == null or not is_instance_valid(map_host) or not map_host.is_inside_tree():
		return false
	if map_host.player == null:
		return false
	if map_host.busy or map_host._in_battle or map_host._menu_open:
		return false
	if map_host.transfer_page != null:
		return false
	if map_host.has_method("scene_page_open") and map_host.scene_page_open():
		return false
	return true


## 地图空闲时把已取得资格的红袜子发入当前西游档（不重判窗口，跨 00:30 后照常补发；失败不置已领，已领后重试绝不重送）
static func try_deliver(map_host, s = null) -> Dictionary:
	var target = s if s != null else XState.current
	if not XXmas.ENABLED:
		return {"ok": false, "why": "disabled"}
	if not XXmas.is_xiyou_save(target):
		return {"ok": false, "why": "not_xiyou"}
	if stocking_delivered(target):
		return {"ok": false, "why": "already_delivered"}
	if not stocking_eligible(target):
		return {"ok": false, "why": "not_eligible"}
	if not is_idle_for_delivery(map_host):
		return {"ok": false, "why": "not_idle"}
	var res := XXmasShop.grant_stocking(target)
	if not bool(res.get("ok", false)):
		return {"ok": false, "why": str(res.get("why", "grant_failed"))}
	var inst: Dictionary = res.get("item", {})
	XXmas.set_flag(target, FLAG_SOCK_DELIVERED, true)
	XXmas.set_flag(target, FLAG_SOCK_INSTANCE_ID, str(inst.get("instanceId", "")))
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
	# 1. 在线取样（战斗、菜单、事件、子页期间均照常执行；非西游档直接返回，零建键）
	if XXmas.ENABLED and XXmas.is_xiyou_save(s):
		sample(s, host)
	# 2. 地图空闲时：红袜子落奖 + 大厅跨段刷新（含总开关切关时撤下叠加层）
	if not is_idle_for_delivery(host):
		return
	if XXmas.ENABLED and XXmas.is_xiyou_save(s) and not _delivering and stocking_pending(s):
		_delivering = true
		try_deliver(host, s)
		_delivering = false
	if host.map_id == XXmas.LOBBY_MAP_ID:
		var cur_phase := XXmas.phase(s)
		if _last_lobby_phase != cur_phase:
			var had_prev := _last_lobby_phase != ""
			_last_lobby_phase = cur_phase
			if had_prev and host.has_method("refresh_xmas_lobby"):
				host.refresh_xmas_lobby()
