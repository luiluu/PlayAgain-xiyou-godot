class_name XSafeFile
extends RefCounted
## 换掉一个现有文件：任何一刻被杀、改名失败，盘上都至少有一份完整的（旧的或新的），下次读之前自动认出来（T987）。
##
## 为什么：Windows 上 DirAccess.rename 目标已存在时先删目标再移（drivers/windows/dir_access_windows.cpp），中间断掉旧的就没了。
## Mac、安卓是 rename() 一步盖上，照旧直接改名，不多花时间。
## Windows（STEPWISE）：新的写进 .tmp 并核对 → 旧的改名 .prev → .tmp 改成正名 → 删 .prev。
## 找回（settle）：正名完整就只用正名；正名没了或坏了，先用完整的 .tmp（新的），再用完整的 .prev（旧的，记进 recovered 告诉玩家）。
## 正名打不开（被占用）、认不得（新版写的）时什么都不动。坏掉的正名改名 .failed_<时间> 留着。
## 只防进程断掉和改名失败；断电时系统还没真正写到盘上的那部分管不了（Godot 没有 fsync），靠读的时候核对。
## boot_patch.gd 不能引用本类，补丁登记在那边自带一份简单的。

const TMP := ".tmp"
const PREV := ".prev"
enum { SOUND, BAD, UNSURE }

static var STEPWISE := OS.get_name() == "Windows"
## 从 .prev 找回来的文件名（旧的）；标题页取走说一句（XSaveSeal.take_recovered_text）
static var recovered: Array[String] = []
## 测试用：hook.call(步骤名) 返回 "die"（当场断掉，什么都不再做）／"fail"（这一步失败）／""。步骤：aside、put、back、clean
static var hook := Callable()


static func _at(step: String) -> String:
	return str(hook.call(step)) if hook.is_valid() else ""


## 把核对过的 tmp 换成 target。失败：旧的还在（正名或 .prev），tmp 删掉，返回 false
static func swap(tmp: String, target: String) -> bool:
	var old := target + PREV
	var aside := STEPWISE and FileAccess.file_exists(target)
	if aside:
		var a := _at("aside")
		if a == "die":
			return false
		if a == "fail" or (FileAccess.file_exists(old) and DirAccess.remove_absolute(old) != OK) or DirAccess.rename_absolute(target, old) != OK:
			DirAccess.remove_absolute(tmp)
			return false
	var p := _at("put")
	if p == "die":
		return false
	if p != "fail" and DirAccess.rename_absolute(tmp, target) == OK:
		if aside and _at("clean") != "die":
			DirAccess.remove_absolute(old)
		return true
	DirAccess.remove_absolute(tmp)  # 先删新的再退旧的：已经报了失败，之后不能又冒出来
	if aside and _at("back") == "":
		DirAccess.rename_absolute(old, target)  # 退不回也不要紧，.prev 还在，下次读时找回
	return false


## 写 .tmp → 关掉后读回逐字节核对 → swap。limit>=0 是测试用：只写得进前 limit 字节
static func write(target: String, bytes: PackedByteArray, limit := -1) -> bool:
	var tmp := target + TMP
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes if limit < 0 else bytes.slice(0, mini(limit, bytes.size())))
	f.close()
	if FileAccess.get_file_as_bytes(tmp) != bytes:
		DirAccess.remove_absolute(tmp)
		return false
	return swap(tmp, target)


## 默认的完整核对：能解析成 JSON 对象
static func json_state(path: String, _target: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return UNSURE
	var text := f.get_buffer(f.get_length()).get_string_from_utf8()
	f.close()
	var j := JSON.new()
	return SOUND if j.parse(text) == OK and j.data is Dictionary else BAD


## 读 target 之前调：需要时找回（规则见文件头）。check.call(文件, target) 返回 SOUND／BAD／UNSURE
static func settle(target: String, check := json_state) -> void:
	var sides := [target + TMP, target + PREV].filter(func(p): return FileAccess.file_exists(p))
	if sides.is_empty():
		return
	var there := FileAccess.file_exists(target)
	if there:
		var st: int = check.call(target, target)
		if st == SOUND:
			DirAccess.remove_absolute(target + PREV)
		if st != BAD:
			return
	for side in sides:
		if check.call(side, target) != SOUND:
			continue
		if there and DirAccess.rename_absolute(target, XSaveSeal.unique_name("%s.failed_%s" % [target, XSaveSeal._stamp()])) != OK:
			return
		if DirAccess.rename_absolute(side, target) != OK:
			return
		if side.ends_with(PREV):
			recovered.append(target.get_file())
		else:
			DirAccess.remove_absolute(target + PREV)
		push_warning("XSafeFile: 上次没写完，已找回：%s ← %s" % [target, side.get_file()])
		return


## 删掉 target 和旁边留着的（先删旁边的：不然删掉的档会被找回来）
static func remove(target: String) -> bool:
	return discard(target) and DirAccess.remove_absolute(target) == OK


static func discard(target: String) -> bool:
	for p in [target + TMP, target + PREV]:
		if FileAccess.file_exists(p) and DirAccess.remove_absolute(p) != OK:
			return false
	return true
