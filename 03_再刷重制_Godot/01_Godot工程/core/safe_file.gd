class_name XSafeFile
extends RefCounted
## 换掉一个现有文件：任何一刻被杀、改名失败，盘上都至少有一份完整的（旧的或新的），下次读之前自动认出来（T987）。
##
## 为什么：Windows 上 DirAccess.rename 目标已存在时先删目标再移（drivers/windows/dir_access_windows.cpp），中间断掉旧的就没了。
## Mac、安卓是 rename() 一步盖上，照旧直接改名，不多花时间。
## Windows（STEPWISE）：新的写进 .tmp 并核对 → 旧的改名 .prev → .tmp 改成正名 → 删 .prev。
## 找回（settle）：正名完整就只用正名；正名没了或坏了，先用完整的 .tmp（新的），再用完整的 .prev（旧的，记进 recovered 告诉玩家）。
## 正名打不开（被占用）、认不得（新版写的）时什么都不动。坏掉的正名改名 .failed_<时间> 留着。
## 写只有 write 一个入口：先找回，旁边还有归不了位的完整一份就不写。没有另一份完整的落了盘，不动最后一份完整的。
## 只防进程断掉和改名失败；断电时系统还没真正写到盘上的那部分管不了（Godot 没有 fsync），靠读的时候核对。
## boot_patch.gd 不能引用本类，补丁登记在那边自带一份简单的。

const TMP := ".tmp"
const PREV := ".prev"
enum { SOUND, BAD, UNSURE }

static var STEPWISE := OS.get_name() == "Windows"
## 写失败的次数：调用方记着「找回检查过」的，变了要重新看
static var failures := 0
## 本进程里写失败过的文件：之后又写成了，就不用再说「回退到旧的」
static var _failed_here := {}
## 从 .prev 找回来的文件名（旧的）；标题页取走说一句（XSaveSeal.take_recovered_text）
static var recovered: Array[String] = []
## 测试用：hook.call(步骤名) 返回 "die"（当场断掉，什么都不再做）／"fail"（这一步失败）／""。步骤：tmp（只写进一半）、aside、put、back、clean；找回时 keep（坏正名改名留底）、settle（归位）
static var hook := Callable()


static func _at(step: String) -> String:
	return str(hook.call(step)) if hook.is_valid() else ""


## 写文件：找回 → 写 .tmp → 关掉后读回逐字节核对 → 替换。失败返回 false，原来完整的那份还在。
## limit>=0 是测试用：只写得进前 limit 字节
static func write(target: String, bytes: PackedByteArray, check := json_state, limit := -1) -> bool:
	if _write(target, bytes, check, limit):
		if _failed_here.erase(target):
			_forget(target)
		return true
	failures += 1
	_failed_here[target] = true
	return false


static func _write(target: String, bytes: PackedByteArray, check: Callable, limit: int) -> bool:
	if not settle(target, check):
		# 旁边那份打不开、认不得：挪开留着再写；归不了位的完整一份、打不开的正名：不写
		for side in [target + TMP, target + PREV]:
			if FileAccess.file_exists(side) and check.call(side, target) == UNSURE:
				DirAccess.rename_absolute(side, _spare(target))
		if not settle(target, check):
			return false
	if FileAccess.file_exists(target) and FileAccess.open(target, FileAccess.READ) == null:
		return false  # 打不开的正名里可能是完整的一份：不盖
	var tmp := target + TMP
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var t := _at("tmp")
	if t != "":
		limit = bytes.size() / 2
	f.store_buffer(bytes if limit < 0 else bytes.slice(0, mini(limit, bytes.size())))
	f.close()
	if t == "die":
		return false
	if FileAccess.get_file_as_bytes(tmp) != bytes:
		DirAccess.remove_absolute(tmp)
		return false
	return _swap(tmp, target)


## 把核对过的 tmp 换成 target（只由 _write 调：前面已找回，.prev 不会是唯一完整的一份）。失败：旧的还在（正名或 .prev），tmp 删掉
static func _swap(tmp: String, target: String) -> bool:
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
		if FileAccess.file_exists(old) and _at("clean") != "die":
			DirAccess.remove_absolute(old)
		return true
	DirAccess.remove_absolute(tmp)  # 先删新的再退旧的：已经报了失败，之后不能又冒出来
	if aside and _at("back") == "":
		DirAccess.rename_absolute(old, target)  # 退不回也不要紧，.prev 还在，下次读时找回
	return false


## 默认的完整核对：能解析成 JSON 对象或数组
static func json_state(path: String, _target := "") -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return UNSURE
	var text := f.get_buffer(f.get_length()).get_string_from_utf8()
	f.close()
	var j := JSON.new()
	return SOUND if j.parse(text) == OK and (j.data is Dictionary or j.data is Array) else BAD


## 读、写 target 之前调：需要时找回（规则见文件头）。check.call(文件, target) 返回 SOUND／BAD／UNSURE。
## 返回 false＝旁边留着可能完整的一份、现在归不了位（被占用、认不得）：别当成没有档，也别写、别清
static func settle(target: String, check := json_state) -> bool:
	var sides := [target + TMP, target + PREV].filter(func(p): return FileAccess.file_exists(p))
	if sides.is_empty():
		return true
	var there := FileAccess.file_exists(target)
	if there:
		var st: int = check.call(target, target)
		if st == SOUND:
			DirAccess.remove_absolute(target + PREV)
		if st != BAD:
			return st == SOUND
	var unsure := false
	for side in sides:
		var st: int = check.call(side, target)
		unsure = unsure or st == UNSURE
		if st != SOUND:
			continue
		if there and (_at("keep") != "" or DirAccess.rename_absolute(target, _spare(target)) != OK):
			return false
		if _at("settle") != "" or DirAccess.rename_absolute(side, target) != OK:
			return false
		if side.ends_with(PREV):
			recovered.append(target.get_file())
		else:
			DirAccess.remove_absolute(target + PREV)
		push_warning("XSafeFile: 上次没写完，已找回：%s ← %s" % [target, side.get_file()])
		return true
	return not unsure


## 留底用的不重名文件名
static func _spare(target: String) -> String:
	var base := "%s.failed_%s" % [target, Time.get_datetime_string_from_system().replace(":", "").replace("-", "")]
	var p := base
	var n := 1
	while FileAccess.file_exists(p):
		n += 1
		p = "%s_%d" % [base, n]
	return p


static func _forget(target: String) -> void:
	var file := target.get_file()
	recovered.assign(recovered.filter(func(n): return n != file))


## 删掉 target 和旁边留着的（先删旁边的：不然删掉的档会被找回来）
static func remove(target: String) -> bool:
	if not discard(target) or DirAccess.remove_absolute(target) != OK:
		return false
	_forget(target)  # 档都删了，标题页不用再说它恢复过
	return true


static func discard(target: String) -> bool:
	for p in [target + TMP, target + PREV]:
		if FileAccess.file_exists(p) and DirAccess.remove_absolute(p) != OK:
			return false
	return true
