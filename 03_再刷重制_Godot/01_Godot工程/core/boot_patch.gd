extends Node
## 自动更新第 0 批（技术验证，Kyo 2026-11-11「安排开工」；O-274）。
## 第一个自动加载，排在 GameApp 前面：在 _init 里把用户目录里已校验的补丁包叠到底包上。
## 引擎按顺序逐个载入自动加载脚本，所以这里载入补丁之后，GameApp 及其后所有脚本、数据、图都读到补丁里的版本。
## 本脚本一旦运行就不能再被补丁替换，所以写得尽量短，**不引用任何带 class_name 的脚本**（引用了就会先于补丁载入）。
## 第 0 批做「登记了、校验过就载入」；第②批加启动计数与自动退回（prepare／confirm）。下载与登记在 XUpdateInstall。
##
## 用户目录约定：
##   user://updates/active.json   {"file": "x.pck", "sha256": "…", "size": 123, "base": 453, "code": 470,
##                                 "confirmed": false, "boots": 0, "prev": {上一份的同样几项} 或 null}
##   user://updates/rolled_back.json  自动退回后留的提示 {"code": 被退回的号, "reason": "启动失败"}
##   user://updates/<file>        补丁包本体
## 不载入的情况（都只记原因、照常用底包启动）：开关关着、没有登记、登记坏了、文件不在、字节数或 SHA-256 对不上、
## 补丁对应的底包编号不是本包的编号。

const DIR := "user://updates"
const STATE_FILE := "user://updates/active.json"
const BUILD_INFO := "res://content/build_info.json"
const ROLLED_BACK_NAME := "rolled_back.json"
const MAX_BOOTS := 2
const CONFIRM_FRAMES := 180

## O-274 开关：false 回退为不认任何补丁（只用安装包自带内容）。
static var enabled := true
## 哪一版的包（""＝西游版，"qifeng"＝启封独立包，T989）：登记里的 edition 对不上就不认，两边的补丁拿错目录也装不上。
## 与 ReleaseEntry.edition 同一个导出特征；本脚本不能引用带 class_name 的脚本，所以自己查。
static var edition := "qifeng" if OS.has_feature("qifeng_edition") else ""
## 本次启动的结果，给界面和测试看：{"loaded": bool, "reason": String, "code": int, "base": int}
static var result := {"loaded": false, "reason": "未运行", "code": 0, "base": 0}
## 本次启动因登记写盘/退回失败而跳过补丁载入（按 state_path 记，避免坏补丁连环重启）
static var _skip_paths: Dictionary = {}
## 测试用：非负时只写入前 N 字节，模拟打得开但满盘写不进（0 字节或半截）
static var write_limit_for_tests := -1
var _frames := 0


func _init() -> void:
	prepare(STATE_FILE)
	result = apply(STATE_FILE)
	if result["loaded"] or result["reason"] != "没有登记":
		print("BOOT_PATCH loaded=%s reason=%s base=%d code=%d" % [result["loaded"], result["reason"], result["base"], result["code"]])
	set_process(result["loaded"] and not result.get("confirmed", true))


## 新补丁第一次启动后还没确认过：主循环带着当前场景跑满 CONFIRM_FRAMES 帧就算启动成功。
func _process(_delta: float) -> void:
	if get_tree().current_scene == null:
		return
	_frames += 1
	if _frames >= CONFIRM_FRAMES:
		confirm(STATE_FILE)
		set_process(false)


## 启动计数与自动退回（第②批）。新装的补丁在登记里是 confirmed=false：每次启动先把 boots 加一；
## 已经试过 MAX_BOOTS 次还没确认（启动中途崩了、卡死被杀），就退回上一份（登记里的 prev；没有就退回安装包自带内容），
## 并留一条 rolled_back.json 给界面提示。必须在载入补丁之前做。
static func prepare(state_path: String) -> bool:
	_skip_paths.erase(state_path)
	settle(state_path)
	if not enabled or not FileAccess.file_exists(state_path):
		return true
	var st = _json(state_path)
	if typeof(st) != TYPE_DICTIONARY or st.get("confirmed", true) == true:
		return true
	if str(st.get("edition", "")) != edition:
		return true  # 另一版的补丁：apply() 不认，这里也不计数
	var cur_base := base_code()
	if cur_base > 0 and int(st.get("base", -1)) != cur_base:
		return true  # T500：旧底包残留由 apply() 静默清理，不当成本底包启动失败写退回提示
	var boots := int(st.get("boots", 0))
	if boots < MAX_BOOTS:
		st["boots"] = boots + 1
		if not _write(state_path, st):
			_skip_paths[state_path] = true
			return false
		return true
	var note := {"code": int(st.get("code", 0)), "reason": "启动失败"}
	var prev = st.get("prev")
	if typeof(prev) == TYPE_DICTIONARY and prev.get("file") is String:
		prev["confirmed"] = true
		prev["prev"] = null
		if not _write(state_path, prev):
			_skip_paths[state_path] = true
			return false
	else:
		if not _drop(state_path):
			push_warning("BootPatch: 退回删除登记失败：%s" % state_path)
			_skip_paths[state_path] = true
			return false
	_write(state_path.get_base_dir().path_join(ROLLED_BACK_NAME), note)
	return true


## 标记当前补丁启动成功，之后不再计数。
static func confirm(state_path: String) -> bool:
	settle(state_path)
	var st = _json(state_path)
	if typeof(st) == TYPE_DICTIONARY and st.get("confirmed", true) != true:
		st["confirmed"] = true
		st["boots"] = 0
		if not _write(state_path, st):
			return false
	result["confirmed"] = true
	return true


static func _write(path: String, d: Dictionary) -> bool:
	settle(path)
	var bytes := JSON.stringify(d).to_utf8_buffer()
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("BootPatch: 写入失败（无法打开）：%s（err=%d）" % [tmp, FileAccess.get_open_error()])
		return false
	var slice := bytes if write_limit_for_tests < 0 else bytes.slice(0, mini(write_limit_for_tests, bytes.size()))
	f.store_buffer(slice)
	f.close()
	if FileAccess.get_file_as_bytes(tmp) != bytes:
		DirAccess.remove_absolute(tmp)
		push_warning("BootPatch: 写入校验失败（内容不完整）：%s" % path)
		return false
	if DirAccess.rename_absolute(tmp, path) != OK:
		if FileAccess.file_exists(path):  # Windows 改名先删旧的：旧的已经没了就留着 tmp，下次 settle 接上
			DirAccess.remove_absolute(tmp)
		push_warning("BootPatch: 写入替换失败：%s" % path)
		return false
	return true


## 正名没了或坏了、旁边的 .tmp 是完整的（Windows 改名改到一半断掉）：接着用。
## 自带一份：本文件不能引用带 class_name 的脚本；XUpdateInstall 也不调这里新加的函数（旧底包里先载入的本文件没有）。
static func settle(path: String) -> void:
	if not FileAccess.file_exists(path + ".tmp") or typeof(_json(path + ".tmp")) != TYPE_DICTIONARY:
		return
	if not FileAccess.file_exists(path) or typeof(_json(path)) != TYPE_DICTIONARY:
		DirAccess.rename_absolute(path + ".tmp", path)


## 删登记：旁边的 .tmp 先删，不然又被接上
static func _drop(path: String) -> bool:
	if FileAccess.file_exists(path + ".tmp") and DirAccess.remove_absolute(path + ".tmp") != OK:
		return false
	return DirAccess.remove_absolute(path) == OK


## 底包自己的开发编号。必须在载入补丁之前读（补丁里也带 build_info.json，载入后读到的就是新号了）。
static func base_code() -> int:
	var d = _json(BUILD_INFO)
	if typeof(d) != TYPE_DICTIONARY:
		return 0
	return str(d.get("developmentVersion", "")).trim_prefix("dev.").to_int()


## 读 JSON；坏了返回 null，不打引擎报错（JSON.parse_string 坏内容会打 ERROR）。
static func _json(path: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(FileAccess.get_file_as_string(path)) == OK else null


## 清理不属于当前底包的过期 active.json 及旧底包补丁文件（只删 patch_<非本底包>_*.pck/.part/.chunk，不碰存档与 save_backup）。
static func _cleanup_stale_base(state_path: String, cur_base: int) -> void:
	_drop(state_path)
	var da := DirAccess.open(state_path.get_base_dir())
	if da == null:
		return
	var keep_prefix := "patch_%d_" % cur_base
	for f in da.get_files():
		if f.begins_with("patch_") and not f.begins_with(keep_prefix) and (f.ends_with(".pck") or f.ends_with(".part") or f.ends_with(".chunk")):
			da.remove(f)


## 读登记、校验、载入。state_path 可换，给测试用。
static func apply(state_path: String) -> Dictionary:
	var out := {"loaded": false, "reason": "", "code": 0, "base": base_code()}
	if not enabled:
		out["reason"] = "开关关着"
		return out
	if _skip_paths.has(state_path):
		_skip_paths.erase(state_path)
		out["reason"] = "登记写入失败，已改用底包"
		return out
	if not FileAccess.file_exists(state_path):
		out["reason"] = "没有登记"
		return out
	var st = _json(state_path)
	if typeof(st) != TYPE_DICTIONARY or not (st.get("file") is String) or not (st.get("sha256") is String):
		out["reason"] = "登记坏了"
		return out
	var file := str(st["file"])
	if file.is_empty() or file.contains("/") or file.contains("\\") or file.contains(".."):
		out["reason"] = "登记坏了"
		return out
	if str(st.get("edition", "")) != edition:
		out["reason"] = "不是这个游戏的补丁"
		return out
	out["code"] = int(st.get("code", 0))
	if int(st.get("base", -1)) != out["base"]:
		if out["base"] > 0:
			_cleanup_stale_base(state_path, out["base"])
		out["reason"] = "底包不符"
		return out
	var path := state_path.get_base_dir().path_join(file)
	if not FileAccess.file_exists(path):
		out["reason"] = "文件不在"
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or (st.has("size") and f.get_length() != int(st["size"])):
		out["reason"] = "字节数不符"
		return out
	f = null
	# 截断的包 load_resource_pack 也可能返回 true 却什么都没换（小工程实测），所以一定先比 SHA。
	if FileAccess.get_sha256(path) != str(st["sha256"]).to_lower():
		out["reason"] = "校验不符"
		return out
	if not ProjectSettings.load_resource_pack(path, true):
		out["reason"] = "载入失败"
		return out
	out["loaded"] = true
	out["reason"] = "已载入"
	out["confirmed"] = st.get("confirmed", true) == true
	return out
