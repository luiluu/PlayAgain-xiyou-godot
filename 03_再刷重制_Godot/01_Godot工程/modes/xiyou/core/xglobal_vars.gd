class_name XGlobalVars
extends RefCounted
## 跨存档变量（Drill_VariablesAcrossArchive＋Drill_CoreOfGlobalSave）：插件参数列出的变量／开关（西游：变量 900／899／1000／1476、开关 2281）
## 每次经 setValue 改值（指令 121／122、脚本）就记进全局存储并写盘；新开局（Game_Map.initialize）与读档（extractSaveContents）后，
## 全局存储里有值的格盖掉本局的值。玉皇大帝「能作用于当前存档和所有新存档」、开局 Map002 调公共事件 1322／1328 靠的就是它。
## 文件：西游档 <存档目录>/global.json（封存 global.ksv）；启封档（T903，SPLIT_TIANQI 开）<存档目录>/global_tianqi.json（封存 global_tianqi.ksv），
## 西游与启封各自独立，互不带入；启封内部各档照原版共用。西游档读写文件、键、行为一字不变。
## 注（T903 R1 P3-2）：XSaveSeal 只校验文件内容完整性、不绑定文件名；玩家手动将 global.ksv 改名覆盖成 global_tianqi.ksv 属手动改文件行为，不额外按 mode 拒读。
## 值照原样存：变量存 setValue 收到的原值（正式版不取整，盖回去也是原值），开关存 true/false；存过 0／false 也算有值。
## 正式版内存里的存储整局不清，读档、新开局都不重读文件；这里按路径只读一次，效果相同。

## T903：true＝西游与启封各记一份全局文件（global / global_tianqi），互不带入；false＝回退到共用 global。
static var SPLIT_TIANQI := true
## 测试改路径；空则跟 XSave.dir()（测试的 XSave.dir_override 也跟着走临时目录）
static var path_override := ""
static var tianqi_path_override := ""
static var _loaded_path := "<unloaded>"
## 文件校验失败（XSaveSeal，D28）：本次运行只在内存里改，不写盘（不覆盖原文件）
static var seal_failed := false
static var _switches := {}      # id -> bool（西游）
static var _variables := {}     # id -> 原值（西游）
static var _tq_loaded_path := "<unloaded>"
static var _tq_seal_failed := false
static var _tq_switches := {}   # id -> bool（启封）
static var _tq_variables := {}  # id -> 原值（启封）
static var _id_cache := {}      # 插件参数键 -> id 列表（每次改变量都要查，只解析一次）


static func _ids(key: String) -> Array:
	if _id_cache.has(key):
		return _id_cache[key]
	var raw = XDB.plugin("Drill_VariablesAcrossArchive").get(key, "")
	var parsed = JSON.parse_string(str(raw)) if str(raw) != "" else []
	_id_cache[key] = (parsed if parsed is Array else []).map(func(v): return int(v))
	return _id_cache[key]

static func switch_ids() -> Array:
	return _ids("跨存档的开关")

static func variable_ids() -> Array:
	return _ids("跨存档的变量")


static func is_tianqi_state(s = null, force_tianqi := false) -> bool:
	if not SPLIT_TIANQI:
		return false
	if force_tianqi:
		return true
	var st = s if s != null else XState.current
	return st != null and XTianqi.active(st)


static func path(is_tq := false) -> String:
	if is_tq and SPLIT_TIANQI:
		return XSaveSeal.resolve(tianqi_path_override if tianqi_path_override != "" else XSave.dir().path_join("global_tianqi.json"))
	return XSaveSeal.resolve(path_override if path_override != "" else XSave.dir().path_join("global.json"))  # 封存时 global.ksv


## 清空内存缓存（测试／切换目录用；不命名 reload，避免与 GDScript.reload 重名把静态变量重置回初值）
static func reset_cache() -> void:
	_loaded_path = "<unloaded>"
	_switches = {}
	_variables = {}
	seal_failed = false
	_tq_loaded_path = "<unloaded>"
	_tq_switches = {}
	_tq_variables = {}
	_tq_seal_failed = false


static func ensure_loaded(is_tq := false) -> void:
	var use_tq := is_tq and SPLIT_TIANQI
	var p := path(use_tq)
	if use_tq:
		if p == _tq_loaded_path:
			return
		_tq_loaded_path = p
		_tq_switches = {}
		_tq_variables = {}
		_tq_seal_failed = false
	else:
		if p == _loaded_path:
			return
		_loaded_path = p
		_switches = {}
		_variables = {}
		seal_failed = false
	if not FileAccess.file_exists(p):
		return
	var r := XSaveSeal.read(p)
	if str(r.status) == "failed":
		if use_tq:
			_tq_seal_failed = true
		else:
			seal_failed = true
		push_warning("XGlobalVars: 跨存档变量文件" + XSaveSeal.FAIL_TEXT + "，不读、不覆盖：" + p)
		return
	var json := JSON.new()  # 不用 parse_string：损坏时不往日志打错误
	var d = json.data if json.parse(str(r.text)) == OK else null
	if not d is Dictionary:
		return  # 损坏的文件按空处理（正式版 JSON.parse 会直接报错停机）；下次改值时整份重写
	var sw = d.get("switches", {})
	var vars = d.get("variables", {})
	var dst_sw := _tq_switches if use_tq else _switches
	var dst_vars := _tq_variables if use_tq else _variables
	for k in (sw if sw is Dictionary else {}):
		if str(k).is_valid_int() and sw[k] is bool:
			dst_sw[int(k)] = sw[k]
	for k in (vars if vars is Dictionary else {}):
		if str(k).is_valid_int() and (vars[k] is float or vars[k] is int):
			dst_vars[int(k)] = vars[k]


## 内存里的全局存储（只读副本，测试与调试用）
static func stored(is_tq := false) -> Dictionary:
	var use_tq := is_tq and SPLIT_TIANQI
	ensure_loaded(use_tq)
	return {"switches": (_tq_switches if use_tq else _switches).duplicate(),
		"variables": (_tq_variables if use_tq else _variables).duplicate()}


## Game_Switches.setValue 之后
static func on_switch(id: int, on: bool, s = null) -> void:
	if not switch_ids().has(id):
		return
	var use_tq := is_tianqi_state(s)
	ensure_loaded(use_tq)
	if use_tq:
		_tq_switches[id] = on
	else:
		_switches[id] = on
	_save(use_tq)


## Game_Variables.setValue 之后：存原值（取整前）
static func on_variable(id: int, value, s = null) -> void:
	if not variable_ids().has(id):
		return
	var use_tq := is_tianqi_state(s)
	ensure_loaded(use_tq)
	if use_tq:
		_tq_variables[id] = value
	else:
		_variables[id] = value
	_save(use_tq)


## 新开局、读档后：全局存储里有值的格盖掉本局（不经 setValue，不触发写盘）
static func apply(s: XState, force_tianqi := false) -> void:
	var use_tq := is_tianqi_state(s, force_tianqi)
	ensure_loaded(use_tq)
	var src_vars := _tq_variables if use_tq else _variables
	var src_sw := _tq_switches if use_tq else _switches
	for id in variable_ids():
		if src_vars.has(id):
			s.variables[id] = src_vars[id]
	for id in switch_ids():
		if src_sw.has(id):
			s.switches[id] = src_sw[id]


## 同 XSave：先写临时文件再替换；写盘失败只丢这一次（内存里仍有，本次运行照常生效），不影响游戏
static func _save(is_tq := false) -> bool:
	var use_tq := is_tq and SPLIT_TIANQI
	var p := path(use_tq)
	var failed := _tq_seal_failed if use_tq else seal_failed
	if failed or DirAccess.make_dir_recursive_absolute(p.get_base_dir()) != OK:
		return false
	var src_sw := _tq_switches if use_tq else _switches
	var src_vars := _tq_variables if use_tq else _variables
	var sw := {}
	var vars := {}
	for k in src_sw:
		sw[str(k)] = src_sw[k]
	for k in src_vars:
		vars[str(k)] = src_vars[k]
	# 临时文件 → 读回核对 → 改名（XSaveSeal.write_file：.ksv 封存、.json 明文）
	if not XSaveSeal.write_file(p, JSON.stringify({"version": 1, "mode": "tianqi" if use_tq else "xiyou", "switches": sw, "variables": vars})):
		return false
	return true
