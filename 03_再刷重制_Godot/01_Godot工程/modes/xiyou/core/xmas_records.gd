class_name XXmasRecords
extends RefCounted
## 【小A·T796·未经审查】圣诞活动表外数据库注册中心与大厅覆盖路由（D353～D374）。
## 依据：协作交接/核查报告/圣诞_接口审_小o.md（P1-2、P2-3、第五节、第六节 A 行）。
##
## 职责：
## 1. 表外记录注册与查询（供 XDB.rec 在 id >= t.size() 时分派）：
##    - 不修改共享 XDB.table(name) 的长度或内容，避免影响天启篇目录及以 table.size() 判边界的旧逻辑。
##    - 返回记录前强制校验西游档身份（XXmas.db_xiyou_allowed()），空档与天启篇档恒返回 {}。
##    - 区分「永久常驻」（permanent=true：装备／坐骑／红袜／套装及其战斗技能与状态，与活动日期及 ENABLED 解耦）
##      与「活动门控」（permanent=false：副本敌人／敌群，受 XXmas.ENABLED 门控）。
##    - 双重真实源冲突校验：拒绝任何落在 XDB.source_size(table) 或当前 base_table 已有非空槽位内的编号，绝不覆盖正式源。
##    - 支持显式注册（register_rec / register_provider）与全局类自动发现（C/D/E/F/G 卡无须再改 xdb.gd；
##      I 卡成就／称号不走 XDB.rec，由 I 卡独占接入 XAchievement／XDesignation）。
## 2. 大厅 Map004 覆盖路由（供 XDB.map(4) 与 B 卡 map/xmas_lobby.gd 对接）：
##    - 缓存键包含档模式（xiyou/tianqi/none）、ENABLED、活动阶段及子模块附加签名。
##    - 跨模式切换（西游 ↔ 启封 ↔ 空档）或跨日切段时自动使 Map004 缓存失效并重做补丁。
##    - 非西游档、活动前或关开关时，对 Map004 一个字节都不改。

## 默认永久常驻的表（装备／红袜／坐骑／套装／配套技能与状态：不随活动结束或关开关卸载，仅守西游档）
const DEFAULT_PERMANENT_TABLES := {
	"Weapons": true,
	"Armors": true,
	"Items": true,
	"Skills": true,
	"States": true,
	"EquipSuits": true,
	"Enemies": false,
	"Troops": false,
}

## 后续实现卡可按全局类自动发现注册表外记录（避免冷启动读档时尚未手动注册、也避免各卡重复修改 xdb.gd）。
## 约定：对应类提供幂等的 `static func xmas_register_records() -> void` 即可在首次查表时自动接入。
const AUTO_RECORD_CLASSES := [
	"XXmasGear",
	"XXmasTrial",
	"XXmasRewards",
	"XXmasGearBattle",
	"XXmasMountBattle",
	"XXmasStockingBattle",
]

## B 卡大厅叠加层全局类自动发现：约定提供幂等的 `static func xmas_register_lobby() -> void`。
const AUTO_LOBBY_CLASSES := [
	"XXmasLobby",
]

## 静态记录表：{table_name: {id: {"rec": Dictionary, "permanent": bool}}}
static var _static_recs := {}
## 惰性构造器表：{table_name: {key: {"fn": Callable, "permanent": bool}}}
static var _providers := {}
## 构造器结果按 (table_name, id) 缓存，随 base_table 引用变化或 clear_cache 清空
static var _provider_cache := {}
static var _table_refs := {}
## 自动发现标记（只在进程首次或 reset_all 后扫描一次）
static var _auto_records_loaded := false
static var _auto_lobby_loaded := false
## 最近一次真实源冲突信息（供测试断言与诊断）
static var last_conflict := ""

## 大厅覆盖路由登记：{key: {"patch_map": Callable, "keep_event": Callable, "cache_extra": Callable}}
static var _lobby_overlays := {}
static var _lobby_stamp := ""
static var _lobby_overlay_rev := 0
static var _lobby_patched := false


# ==== 冲突校验与清理 ====

## 清空惰性记录缓存、大厅缓存戳并作废已缓存的 Map004（保留已注册的记录与回调；切档或测试重置用）
static func clear_cache() -> void:
	_provider_cache.clear()
	_table_refs.clear()
	_lobby_stamp = ""
	_lobby_patched = false
	XDB._tables.erase("map:%d" % XXmas.LOBBY_MAP_ID)
	last_conflict = ""


## 完全重置全部注册项、缓存与自动发现标记（测试夹具 teardown 用）
static func reset_all() -> void:
	_static_recs.clear()
	_providers.clear()
	_lobby_overlays.clear()
	_lobby_overlay_rev = 0
	_auto_records_loaded = false
	_auto_lobby_loaded = false
	clear_cache()


## 当调用方省略 base_table（传入默认空数组）时，解析为 XDB.table(table_name) 同一份共享表，
## 确保冲突校验、构造器入参与按表引用失效的缓存口径完全一致，避免空表构造污染缓存。
static func _resolve_base_table(table_name: String, base_table: Array) -> Array:
	if not base_table.is_empty():
		return base_table
	if not XXmas.DB_RANGES.has(table_name):
		return []
	var shared = XDB.table(table_name)
	return shared if shared is Array else []


## 检查 (table_name, id) 是否与正式源或当前共享表冲突：
## 1) 省略 base_table 时先解析为同一份 XDB.table(table_name)，id < tbl.size() 视为与当前共享表冲突；
## 2) id < XDB.source_size(table_name) 视为与正式源原表冲突。
static func source_conflicts(table_name: String, id: int, base_table: Array = []) -> bool:
	if id <= 0:
		return true
	var tbl := _resolve_base_table(table_name, base_table)
	if not tbl.is_empty() and id < tbl.size():
		return true
	var src_len := XDB.source_size(table_name)
	if src_len > 0 and id < src_len:
		return true
	return false


## 审计全套圣诞表外号段与当前正式源／XDB.table 的碰撞情况；返回冲突列表（空数组＝零冲突）
static func audit_collisions() -> Array:
	var issues: Array = []
	for table_name in XXmas.DB_RANGES:
		var bounds: Array = XXmas.DB_RANGES[table_name]
		var lo := int(bounds[0])
		var hi := int(bounds[1])
		var src_len := XDB.source_size(table_name)
		if lo < src_len:
			issues.append("%s 圣诞起始号 %d < 正式源表长 %d" % [table_name, lo, src_len])
		var live = XDB.table(table_name)
		if live is Array and lo < (live as Array).size():
			for id in range(lo, mini(hi + 1, (live as Array).size())):
				if live[id] != null:
					issues.append("%s 表内槽位 %d 已被占用" % [table_name, id])
	# 检查 Map004 原始事件表是否占用 84～89
	var raw_map = XDB.load_json("maps/Map%03d.json" % XXmas.LOBBY_MAP_ID)
	if raw_map is Dictionary and raw_map.get("events") is Array:
		var evs: Array = raw_map.events
		for ev_id in range(int(XXmas.LOBBY_EVENT_RANGE[0]), int(XXmas.LOBBY_EVENT_RANGE[1]) + 1):
			if ev_id < evs.size() and evs[ev_id] != null:
				issues.append("Map%03d 原事件 %d 已被占用" % [XXmas.LOBBY_MAP_ID, ev_id])
	return issues


# ==== 表外记录注册接口（供 C/D/E/F/G 卡调用；I 卡成就／称号直连 XAchievement／XDesignation） ====

static func _default_permanent(table_name: String) -> bool:
	return bool(DEFAULT_PERMANENT_TABLES.get(table_name, true))


## 显式注册一条静态表外记录（拷贝入库，自动补齐 id 与 _xmas=true 标记）。
## 校验表名合法、在圣诞号段内、且不与正式源碰撞；不合法时返回 false。
static func register_rec(table_name: String, id: int, rec: Dictionary, permanent = null) -> bool:
	if not XXmas.in_db_range(table_name, id) or rec.is_empty():
		return false
	if source_conflicts(table_name, id):
		last_conflict = "%s:%d 与正式源冲突，拒绝注册" % [table_name, id]
		return false
	var copy: Dictionary = rec.duplicate(true)
	copy["id"] = id
	copy["_xmas"] = true
	var perm: bool = _default_permanent(table_name) if permanent == null else bool(permanent)
	if not _static_recs.has(table_name):
		_static_recs[table_name] = {}
	_static_recs[table_name][id] = {"rec": copy, "permanent": perm}
	_erase_provider_cache(table_name, id)
	return true


## 取消注册单条静态记录（测试还原用）
static func unregister_rec(table_name: String, id: int) -> void:
	if _static_recs.has(table_name):
		(_static_recs[table_name] as Dictionary).erase(id)
	_erase_provider_cache(table_name, id)


## 注册按需记录构造器：provider.call(id: int, base_table: Array) -> Dictionary（不认该 id 返回 {}）
static func register_provider(table_name: String, key: String, provider: Callable, permanent = null) -> bool:
	if not XXmas.DB_RANGES.has(table_name) or key == "" or not provider.is_valid():
		return false
	var perm: bool = _default_permanent(table_name) if permanent == null else bool(permanent)
	if not _providers.has(table_name):
		_providers[table_name] = {}
	_providers[table_name][key] = {"fn": provider, "permanent": perm}
	_provider_cache.erase(table_name)
	return true


## 取消注册指定 key 的构造器（测试还原用）
static func unregister_provider(table_name: String, key: String) -> void:
	if _providers.has(table_name):
		(_providers[table_name] as Dictionary).erase(key)
	_provider_cache.erase(table_name)


static func _erase_provider_cache(table_name: String, id: int) -> void:
	if _provider_cache.has(table_name):
		(_provider_cache[table_name] as Dictionary).erase(id)


## 自动发现已合入的圣诞模块（只在首次命中圣诞号段时执行一次）
static func _ensure_auto_records() -> void:
	if _auto_records_loaded:
		return
	_auto_records_loaded = true
	var want := {}
	for cls_name in AUTO_RECORD_CLASSES:
		want[cls_name] = true
	for c in ProjectSettings.get_global_class_list():
		var name := str(c.get("class", ""))
		if not want.has(name):
			continue
		var scr = load(str(c.get("path", "")))
		if scr != null and scr.get_script_method_list().any(func(m): return m.name == "xmas_register_records"):
			scr.call("xmas_register_records")


static func _ensure_auto_lobby() -> void:
	if _auto_lobby_loaded:
		return
	_auto_lobby_loaded = true
	var want := {}
	for cls_name in AUTO_LOBBY_CLASSES:
		want[cls_name] = true
	for c in ProjectSettings.get_global_class_list():
		var name := str(c.get("class", ""))
		if not want.has(name):
			continue
		var scr = load(str(c.get("path", "")))
		if scr != null and scr.get_script_method_list().any(func(m): return m.name == "xmas_register_lobby"):
			scr.call("xmas_register_lobby")


static func _entry_allowed(permanent: bool) -> bool:
	return true if permanent else XXmas.ENABLED


# ==== XDB.rec 表外分派入口 ====

## XDB.rec 在 id >= t.size() 时询问：先做 O(1) 号段预筛，再校验西游档身份与真实源冲突。
## 显式传入 s 时按 is_xiyou_save(s) 判断；未传 s（XDB.rec 路径）按 db_xiyou_allowed() 判断。
static func has_out_rec(table_name: String, id: int, base_table: Array = [], s = null) -> bool:
	if not XXmas.in_db_range(table_name, id):
		return false
	var allowed := XXmas.is_xiyou_save(s) if s != null else XXmas.db_xiyou_allowed()
	if not allowed:
		return false
	var resolved_table := _resolve_base_table(table_name, base_table)
	if source_conflicts(table_name, id, resolved_table):
		last_conflict = "%s:%d 与共享表或正式源冲突，拒绝覆盖" % [table_name, id]
		return false
	_ensure_auto_records()
	var stat_tbl = _static_recs.get(table_name)
	if stat_tbl is Dictionary and (stat_tbl as Dictionary).has(id):
		var entry: Dictionary = stat_tbl[id]
		if _entry_allowed(bool(entry.get("permanent", true))):
			return true
	var prov_tbl = _providers.get(table_name)
	if prov_tbl is Dictionary and not (prov_tbl as Dictionary).is_empty():
		var built := _resolve_provider(table_name, id, resolved_table)
		return not built.is_empty()
	return false


## 取一条圣诞表外记录（同样做西游档守卫与真实源冲突保护；不符合条件返回 {}）
static func out_rec(table_name: String, id: int, base_table: Array = [], s = null) -> Dictionary:
	if not XXmas.in_db_range(table_name, id):
		return {}
	var allowed := XXmas.is_xiyou_save(s) if s != null else XXmas.db_xiyou_allowed()
	if not allowed:
		return {}
	var resolved_table := _resolve_base_table(table_name, base_table)
	if source_conflicts(table_name, id, resolved_table):
		last_conflict = "%s:%d 与共享表或正式源冲突，拒绝覆盖" % [table_name, id]
		return {}
	_ensure_auto_records()
	var stat_tbl = _static_recs.get(table_name)
	if stat_tbl is Dictionary and (stat_tbl as Dictionary).has(id):
		var entry: Dictionary = stat_tbl[id]
		if _entry_allowed(bool(entry.get("permanent", true))):
			return entry["rec"]
	return _resolve_provider(table_name, id, resolved_table)


static func _resolve_provider(table_name: String, id: int, base_table: Array) -> Dictionary:
	var prov_tbl = _providers.get(table_name)
	if not (prov_tbl is Dictionary) or (prov_tbl as Dictionary).is_empty():
		return {}
	var resolved_table := _resolve_base_table(table_name, base_table)
	if not resolved_table.is_empty():
		var prev_ref = _table_refs.get(table_name)
		if prev_ref == null or not is_same(prev_ref, resolved_table):
			_provider_cache.erase(table_name)
			_table_refs[table_name] = resolved_table
		var tbl_cache: Dictionary = _provider_cache.get(table_name, {})
		if tbl_cache.has(id):
			var cached: Dictionary = tbl_cache[id]
			if _entry_allowed(bool(cached.get("permanent", true))):
				return cached["rec"]
			return {}
	var keys: Array = (prov_tbl as Dictionary).keys()
	keys.sort()
	for k in keys:
		var info: Dictionary = prov_tbl[k]
		var perm := bool(info.get("permanent", true))
		if not _entry_allowed(perm):
			continue
		var fn: Callable = info["fn"]
		if not fn.is_valid():
			continue
		var raw = fn.call(id, resolved_table)
		if raw is Dictionary and not (raw as Dictionary).is_empty():
			var out: Dictionary = (raw as Dictionary).duplicate(true)
			out["id"] = id
			out["_xmas"] = true
			if not resolved_table.is_empty():
				if not _provider_cache.has(table_name):
					_provider_cache[table_name] = {}
				_provider_cache[table_name][id] = {"rec": out, "permanent": perm}
			return out
	return {}


# ==== 大厅覆盖路由接口（供 XDB.map(4) 与 B 卡 map/xmas_lobby.gd 使用） ====

## 注册大厅覆盖层钩子。hooks 支持可选键：
## - "patch_map": Callable(map_id: int, data: Dictionary, phase: String) -> void
## - "keep_event": Callable(map_id: int, ev_id: int, s) -> bool
## - "cache_extra": Callable() -> String（当子模块自身开关或美术状态变化时触发大厅缓存重读）
static func register_lobby_overlay(key: String, hooks: Dictionary) -> bool:
	if key == "" or hooks.is_empty():
		return false
	_lobby_overlays[key] = hooks.duplicate()
	_lobby_overlay_rev += 1
	return true


## 取消注册大厅覆盖层钩子（测试还原用）
static func unregister_lobby_overlay(key: String) -> void:
	if _lobby_overlays.erase(key):
		_lobby_overlay_rev += 1


## 计算大厅缓存签名：不可见（启封档／空档／活动前／关开关）时不触发圣诞自动发现也不调用 cache_extra，
## 保证启封档零额外回调且连续读 Map004 命中同一缓存对象；从可见切到不可见时签名变化仍触发失效重读。
static func lobby_cache_key(s = null) -> String:
	var mode := XXmas.save_mode_tag(s)
	var ph := XXmas.phase(s) if s != null else XXmas.current_phase()
	var visible := XXmas.lobby_visible(s) if s != null else XXmas.current_lobby_visible()
	if not visible:
		return "%s|%d|%s" % [mode, 1 if XXmas.ENABLED else 0, ph]
	_ensure_auto_lobby()
	var extras: Array = []
	var keys: Array = _lobby_overlays.keys()
	keys.sort()
	for k in keys:
		var h: Dictionary = _lobby_overlays[k]
		var extra_fn = h.get("cache_extra")
		if extra_fn is Callable and (extra_fn as Callable).is_valid():
			extras.append("%s=%s" % [str(k), str((extra_fn as Callable).call())])
	return "%s|%d|%s|%d|%s" % [mode, 1 if XXmas.ENABLED else 0, ph, _lobby_overlay_rev, ";".join(extras)]


## XDB.map(4) 每次读大厅前调用：档模式、开关、活动阶段或覆盖层签名变化时作废旧缓存
static func lobby_cache_stale() -> bool:
	var key := lobby_cache_key()
	if key == _lobby_stamp:
		return false
	var first := _lobby_stamp == ""
	_lobby_stamp = key
	var stale := not first or _lobby_patched or XXmas.current_lobby_visible()
	if stale:
		_lobby_patched = false
	return stale


## 主动清掉大厅地图缓存并重置缓存戳（跨日刷新或测试切开关时调用）
static func reload_lobby_map() -> void:
	_lobby_stamp = ""
	_lobby_patched = false
	XDB._tables.erase("map:%d" % XXmas.LOBBY_MAP_ID)


## XDB.map(4) 载入大厅时调用：严格守西游档与可见阶段，按注册序转发给大厅覆盖层；
## 非西游档、关开关或活动开始前不触发自动发现，对 Map004 一个字节都不改。
static func patch_lobby_map(map_id: int, data) -> void:
	if map_id != XXmas.LOBBY_MAP_ID or not (data is Dictionary):
		return
	if not XXmas.current_lobby_visible():
		return
	_ensure_auto_lobby()
	if _lobby_overlays.is_empty():
		return
	var ph := XXmas.current_phase()
	var keys: Array = _lobby_overlays.keys()
	keys.sort()
	for k in keys:
		var h: Dictionary = _lobby_overlays[k]
		var patch_fn = h.get("patch_map")
		if patch_fn is Callable and (patch_fn as Callable).is_valid():
			(patch_fn as Callable).call(map_id, data, ph)
			_lobby_patched = true


## map_scene 载入事件时询问的白名单路由：
## - 显式传入 s 时按 XXmas.lobby_visible(s) 守卫并把 s 传给回调；
## - 省略 s 时恢复目标档守卫（XXmas.current_lobby_visible()，感知 XTextFix._loading_tq）；
##   若正处于 XState.from_dict 读档期间（XTextFix._loading_tq != null），默认路径拿不到正在读的目标档对象，
##   直接拒绝以防误把上一份档传给回调（读档期需要判定时由调用方显式传目标档 s）；
## - 非读档期省略 s 时使用 XState.current 传给回调，不可见或拒绝路径不触发自动发现与回调。
static func lobby_keep_event(map_id: int, ev_id: int, s = null) -> bool:
	if map_id != XXmas.LOBBY_MAP_ID or not XXmas.is_lobby_event_id(ev_id):
		return false
	var save = s
	if save != null:
		if not XXmas.lobby_visible(save):
			return false
	else:
		if not XXmas.current_lobby_visible() or XTextFix._loading_tq != null:
			return false
		save = XState.current
	_ensure_auto_lobby()
	var keys: Array = _lobby_overlays.keys()
	keys.sort()
	for k in keys:
		var h: Dictionary = _lobby_overlays[k]
		var keep_fn = h.get("keep_event")
		if keep_fn is Callable and (keep_fn as Callable).is_valid():
			if bool((keep_fn as Callable).call(map_id, ev_id, save)):
				return true
	return false


## 辅助：检查 Map004 的某个圣诞事件号在给定 events 数组里是否空闲（供 B 卡打补丁前防撞）
static func lobby_event_slot_free(events: Array, ev_id: int) -> bool:
	if not XXmas.is_lobby_event_id(ev_id):
		return false
	return ev_id >= events.size() or events[ev_id] == null
