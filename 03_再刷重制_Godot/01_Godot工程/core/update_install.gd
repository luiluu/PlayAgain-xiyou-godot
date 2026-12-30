class_name XUpdateInstall
extends Node
## 自动更新第②批：补丁下载（多源、断点续传、校验）、登记、存档备份、退回。
## 补丁只写用户目录 user://updates/，不碰安装目录；登记好的补丁下次启动由 core/boot_patch.gd 载入。
##
## 下载：依次试清单里的每个地址。已下的字节留在 <名字>.part，重试或下次再点时带 Range 头接着下
## （新收到的字节先落在 <名字>.chunk，收完或中断后并进 .part）；服务器不认 Range（回 200）就整份重下。
## 下完比字节数和 SHA-256，对上才改名成正式文件；对不上删掉重来一次，再不行换下一个地址。
## 登记：先备份存档目录（留最近 KEEP_BACKUPS 份），再写 active.json（confirmed=false，prev＝原来那份），提示重启。
## 退回：rollback() 回上一份或安装包自带内容，下次启动生效。

signal progress(done: int, total: int)
signal finished(ok: bool, message: String)

const BootPatchScript := preload("res://core/boot_patch.gd")
const NODE_NAME := "UpdateInstall"
const KEEP_BACKUPS := 3
const SAVE_DIR := "user://modes"
const BACKUP_DIR_NAME := "save_backup"
const OTHER_NAME := "active.other.json"  # 另一版的登记（T989）
const STALL_SEC := 30
const MAX_REDIRECTS := 4

## O-276 开关：false 回退为不在游戏内装补丁（检查更新页照「要换整包」提示去 QQ 群）。
static var ENABLED := true
static var dir := BootPatchScript.DIR
## 只给测试用：允许本机 http 地址（正式清单的补丁地址必须全是 https，XUpdateCheck.valid_patch 管着）。
static var allow_http_for_tests := false
## 只给测试用：>=0 时接续传块／收续传块只写得进这么多字节，之后当写盘失败（模拟磁盘写满）。
static var append_limit_for_tests := -1
static var chunk_limit_for_tests := -1
## 要备份的存档目录（所有模式的存档都在它下面）；测试里换成假目录。
static var save_dir := SAVE_DIR

## 上一次退回时登记没能改成（磁盘满、只读、被占用）：现场没动。
static var rollback_failed := false

var busy := false
## 上一次下载因为本机写不进而停下（不是网络问题）。
var write_failed := false
var _cancelled := false
var _cut_code := 0
var _url_re := RegEx.create_from_string("^(https?)://([^/:]+)(?::(\\d+))?(/.*)?$")


static func instance(tree: SceneTree) -> XUpdateInstall:
	var n := tree.root.get_node_or_null(NODE_NAME) as XUpdateInstall
	if n == null:
		n = XUpdateInstall.new()
		n.name = NODE_NAME
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child(n)
	return n


static func state_path() -> String:
	return dir.path_join("active.json")


static func file_name(base: int, code: int) -> String:
	return "patch_%d_%d.pck" % [base, code]


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var j := JSON.new()
	return j.data if j.parse(FileAccess.get_file_as_string(path)) == OK else null


static func _file_size(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else 0


## 把 src 的内容接到 dst 后面（分块，不整份读进内存），全部写完且没报错才删掉 src 返回 true（没有 src 也算成功）。
## 写不进：dst 截回原长度、src 留着，返回 false。
static func _append(dst: String, src: String) -> bool:
	if not FileAccess.file_exists(src):
		return true
	var existed := FileAccess.file_exists(dst)
	var old := _file_size(dst)
	var r := FileAccess.open(src, FileAccess.READ)
	if r == null:
		return false
	var w := FileAccess.open(dst, FileAccess.READ_WRITE if existed else FileAccess.WRITE)
	if w == null:
		return false
	var total := r.get_length()
	var wrote := 0
	w.seek_end()
	while wrote < total:
		var buf := r.get_buffer(1 << 20)
		if append_limit_for_tests >= 0 and wrote + buf.size() > append_limit_for_tests:
			w.store_buffer(buf.slice(0, append_limit_for_tests - wrote))
			break
		if buf.is_empty() or not w.store_buffer(buf):
			break
		wrote += buf.size()
	w.flush()
	var ok := wrote == total and w.get_error() == OK
	w.close()
	r.close()
	if ok and _file_size(dst) == old + total:
		if DirAccess.remove_absolute(src) != OK:
			FileAccess.open(src, FileAccess.WRITE)  # 删不掉就截成空，下次不会再接一遍
		return true
	push_warning("补丁续传写盘失败：" + dst)
	if not existed:
		DirAccess.remove_absolute(dst)
	else:
		var cut := FileAccess.open(dst, FileAccess.READ_WRITE)
		if cut:
			cut.resize(old)
	return false


## 用从头下的 src 整份换掉 dst。换不成返回 false；旧 dst 还在时删掉 src（它是文件开头，下次不能接在 dst 后面）。
static func _replace(src: String, dst: String) -> bool:
	DirAccess.remove_absolute(dst)
	if DirAccess.rename_absolute(src, dst) == OK:
		return true
	push_warning("补丁续传写盘失败：" + dst)
	if FileAccess.file_exists(dst) or DirAccess.dir_exists_absolute(dst):
		DirAccess.remove_absolute(src)
	return false


## 剩余空间够不够（至少补丁的 2 倍；查不到剩余空间时不拦）。
static func enough_space(size: int) -> bool:
	var da := DirAccess.open("user://")
	var free := da.get_space_left() if da else 0
	return free <= 0 or free >= size * 2


func cancel() -> void:
	_cancelled = true


## 下载并校验。patch：{code, size, sha256, urls}（XUpdateCheck.evaluate 给的）。成功返回正式文件路径，失败返回 ""。
## 已下的部分留着（取消、断网、关游戏都一样），下次接着下。
func download(patch: Dictionary, base: int) -> String:
	if busy:
		return ""
	write_failed = false
	if not ENABLED or not (XUpdateCheck.valid_patch(patch) or (allow_http_for_tests and patch.get("urls") is Array)):
		return ""
	busy = true
	_cancelled = false
	DirAccess.make_dir_recursive_absolute(dir)
	var total := int(patch["size"])
	var sha := str(patch["sha256"]).to_lower()
	var final := dir.path_join(file_name(base, int(patch["code"])))
	var part := final + ".part"
	var chunk := final + ".chunk"
	var ok := FileAccess.file_exists(final) and _file_size(final) == total and FileAccess.get_sha256(final) == sha
	var restarted := false
	var i := 0
	var urls: Array = patch["urls"]
	if not _append(part, chunk):  # 上次关游戏时留下的续传字节
		write_failed = not ok
	while not ok and not write_failed and not _cancelled and i < urls.size():
		var have := _file_size(part)
		if have > total:
			DirAccess.remove_absolute(part)
			have = 0
		if have < total:
			var code := await _fetch_to(str(urls[i]), chunk, have, total)
			if write_failed:  # 本机写不进，换地址也没用：收到的这截不要，.part 原样留着
				DirAccess.remove_absolute(chunk)
				break
			var got := _file_size(chunk)
			if code == 206 and have > 0 and got > 0:
				write_failed = not _append(part, chunk)  # 续上了
			elif code == 200 and got == total:
				write_failed = not _replace(chunk, part)  # 服务器不认 Range 或本来就是从头下：整份换上
			elif code == 0 and _cut_code == 206 and have > 0 and got > 0:
				write_failed = not _append(part, chunk)  # 续传到一半断了：收到的是好的，接上，换下一个地址
				i += 1
			elif code == 0 and _cut_code == 200 and got > have:
				write_failed = not _replace(chunk, part)  # 从头下到一半断了（比已有的多）：当新的开头留着，换下一个地址接着下
				i += 1
			else:
				DirAccess.remove_absolute(chunk)  # 连不上、状态码不对、200 但不是整份（如占位页）：这次收到的不要
				i += 1
			progress.emit(mini(_file_size(part), total), total)
			continue
		if FileAccess.get_sha256(part) == sha:
			DirAccess.remove_absolute(final)
			ok = DirAccess.rename_absolute(part, final) == OK
			write_failed = not ok
		else:
			DirAccess.remove_absolute(part)  # 内容不对：同一个地址整份重来一次，再不对换地址
			if restarted:
				i += 1
			restarted = true
	busy = false
	return final if ok else ""


## 发一次 GET，边收边写到 to（HTTPRequest 的 download_file 在断线时会把没下完的文件删掉，续不了，所以这里用 HTTPClient 自己写）。
## have>0 时带 Range。返回状态码；连不上、超时（STALL_SEC 秒没有新字节）、半路断线、取消都返回 0，已收到的字节留在 to 里。
func _fetch_to(url: String, to: String, have: int, total: int) -> int:
	var redirects := 0
	while redirects <= MAX_REDIRECTS:
		var m := _url_re.search(url)
		if m == null:
			return 0
		var tls := m.get_string(1) == "https"
		var port := m.get_string(3).to_int() if m.get_string(3) != "" else (443 if tls else 80)
		var path := m.get_string(4) if m.get_string(4) != "" else "/"
		_cut_code = 0
		var hc := HTTPClient.new()
		if hc.connect_to_host(m.get_string(2), port, TLSOptions.client() if tls else null) != OK:
			return 0
		if not await _poll_until(hc, [HTTPClient.STATUS_CONNECTED]):
			return 0
		var headers := PackedStringArray(["Accept: */*", "User-Agent: xiyou-godot-update"])
		if have > 0:
			headers.append("Range: bytes=%d-" % have)
		if hc.request(HTTPClient.METHOD_GET, path, headers) != OK:
			return 0
		if not await _poll_until(hc, [HTTPClient.STATUS_BODY, HTTPClient.STATUS_CONNECTED]):
			return 0
		var code := hc.get_response_code()
		if code in [301, 302, 303, 307, 308]:
			var loc := ""
			for h in hc.get_response_headers():
				if h.to_lower().begins_with("location:"):
					loc = h.substr(9).strip_edges()
			hc.close()
			if not loc.begins_with("http"):
				return 0
			if tls and not loc.begins_with("https://"):
				return 0  # 不从 https 降到 http
			url = loc
			redirects += 1
			continue
		if code != 200 and code != 206:
			hc.close()
			_cut_code = code
			return code  # T824：403/404/5xx 等错误响应直接切下一个源，不写 .chunk、不发虚假进度
		var f := FileAccess.open(to, FileAccess.WRITE)
		if f == null:
			hc.close()
			write_failed = true
			return 0
		var got := 0
		var last_ms := Time.get_ticks_msec()
		var last_report := 0
		var complete := false
		while not _cancelled:
			hc.poll()
			var st := hc.get_status()
			if st == HTTPClient.STATUS_BODY:
				var chunk := hc.read_response_body_chunk()
				if chunk.size() > 0:
					if chunk_limit_for_tests >= 0 and got + chunk.size() > chunk_limit_for_tests:
						f.store_buffer(chunk.slice(0, chunk_limit_for_tests - got))
						write_failed = true
						break
					if not f.store_buffer(chunk):
						write_failed = true
						break
					got += chunk.size()
					last_ms = Time.get_ticks_msec()
					if last_ms - last_report >= 250:
						last_report = last_ms
						progress.emit(mini(have + got, total) if code == 206 else mini(got, total), total)
					continue
			elif st == HTTPClient.STATUS_CONNECTED:
				complete = true
				break
			else:
				break  # 断线或出错
			if Time.get_ticks_msec() - last_ms > STALL_SEC * 1000:
				break
			await get_tree().process_frame
		f.close()
		if _file_size(to) != got:
			write_failed = true
		var expect := hc.get_response_body_length()
		hc.close()
		_cut_code = code  # 半路断了也记下状态码：206 的半截能直接接上，200 的半截是文件开头
		if _cancelled or not complete or (expect >= 0 and got != expect):
			return 0
		return code
	return 0


## 轮询到某个状态；出错、超时、取消返回 false。
func _poll_until(hc: HTTPClient, want: Array) -> bool:
	var start := Time.get_ticks_msec()
	while not _cancelled:
		hc.poll()
		var st := hc.get_status()
		if want.has(st) and st != HTTPClient.STATUS_REQUESTING:
			return true
		if not [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING].has(st):
			return false
		if Time.get_ticks_msec() - start > STALL_SEC * 1000:
			return false
		await get_tree().process_frame
	return false


## 备份存档目录到 updates/save_backup/<时间>_to<号>/，只留最近 KEEP_BACKUPS 份。返回备份目录（没有存档目录返回 ""）。
static func backup_saves(code: int, src := save_dir) -> String:
	if not DirAccess.dir_exists_absolute(src):
		return ""
	var root := dir.path_join(BACKUP_DIR_NAME)
	var stamp := Time.get_datetime_string_from_system(true).replace(":", "").replace("-", "").replace("T", "_")
	var dst := root.path_join("%s_to%d" % [stamp, code])
	var n := 1
	while DirAccess.dir_exists_absolute(dst):
		n += 1
		dst = root.path_join("%s_%d_to%d" % [stamp, n, code])
	if not _copy_dir(src, dst):
		return ""
	var da := DirAccess.open(root)
	var names := Array(da.get_directories())
	names.sort()
	while names.size() > KEEP_BACKUPS:
		_remove_dir(root.path_join(names.pop_front()))
	return dst


static func _copy_dir(src: String, dst: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(dst) != OK:
		return false
	var da := DirAccess.open(src)
	if da == null:
		return false
	for f in da.get_files():
		if da.copy(src.path_join(f), dst.path_join(f)) != OK:
			return false
	for d in da.get_directories():
		if not _copy_dir(src.path_join(d), dst.path_join(d)):
			return false
	return true


static func _remove_dir(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	for f in da.get_files():
		da.remove(f)
	for d in da.get_directories():
		_remove_dir(path.path_join(d))
	DirAccess.remove_absolute(path)


## 启封独立包的登记记上是哪一版（BootPatch.apply 只认自己的，T989）；西游版不加这一项，登记内容照旧。
static func _mark_edition(st: Dictionary) -> void:
	if ReleaseEntry.edition != "":
		st["edition"] = ReleaseEntry.edition


## 是不是自己这一版的登记（西游版没有 edition 这一项）。
static func _own(st) -> bool:
	return typeof(st) == TYPE_DICTIONARY and str(st.get("edition", "")) == ReleaseEntry.edition


## 另一版的登记占着 active.json 时，登记自己的之前原样挪到旁边，不盖掉；挪不动就不登记。
## 走 XSafeFile.write：先安全落盘到 active.other.json，再删原 active.json，挪一半断掉两边都不丢。
static func _set_other_aside() -> bool:
	_state()  # 另一版若上次断写只剩 active.json.tmp，先接回正名再挪
	var st = _read_json(state_path())
	if typeof(st) != TYPE_DICTIONARY or _own(st):
		return true
	var bytes := FileAccess.get_file_as_bytes(state_path())
	if bytes.is_empty():
		return false
	if not XSafeFile.write(dir.path_join(OTHER_NAME), bytes):
		return false
	return _drop_state()


## 挪到旁边的那份登记用到的补丁文件：清旧补丁时留着。
static func _other_files() -> Array:
	var p := dir.path_join(OTHER_NAME)
	XSafeFile.settle(p)
	var st = _read_json(p)
	if typeof(st) != TYPE_DICTIONARY:
		return []
	var out := [st.get("file")]
	if typeof(st.get("prev")) == TYPE_DICTIONARY:
		out.append(st["prev"].get("file"))
	return out


## 登记补丁（文件已在 dir 里并校验过）。先备份存档；备份失败就不登记。prev 记下现在生效的那份，给退回用。
static func register(patch: Dictionary, base: int) -> bool:
	var name := file_name(base, int(patch["code"]))
	var path := dir.path_join(name)
	if _file_size(path) != int(patch["size"]) or FileAccess.get_sha256(path) != str(patch["sha256"]).to_lower():
		return false
	if DirAccess.dir_exists_absolute(save_dir) and backup_saves(int(patch["code"])) == "":
		return false
	var cur = _state()
	var prev = null
	if typeof(cur) == TYPE_DICTIONARY and int(cur.get("base", -1)) == base:
		if cur.get("file") is String and cur.get("confirmed", true) == true and cur["file"] != name:
			prev = {"file": cur["file"], "sha256": cur.get("sha256", ""), "size": cur.get("size", 0), "base": cur.get("base", 0), "code": cur.get("code", 0)}
			_mark_edition(prev)  # 退回时整份拿来当登记
		elif _own(cur.get("prev")) and int(cur["prev"].get("base", -1)) == base:
			prev = cur["prev"]  # 现在这份还没确认过：上一份仍是它的上一份（仅限同底包，T500 防旧底包污染 prev）
	var st := {"file": name, "sha256": str(patch["sha256"]).to_lower(), "size": int(patch["size"]), "base": base,
		"code": int(patch["code"]), "confirmed": false, "boots": 0, "prev": prev}
	_mark_edition(st)
	if not _set_other_aside():
		return false
	if not _save_state(st):
		return false
	_drop_state(dir.path_join(BootPatchScript.ROLLED_BACK_NAME))
	_prune([name, str(prev["file"]) if prev != null else ""])
	return true


## 删掉用不到的旧补丁文件（现在这份和上一份留着；正在被引擎占用删不掉的不管，下次再删）。
static func _prune(keep: Array) -> void:
	keep = keep + _other_files()
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if (f.ends_with(".pck") or f.ends_with(".part") or f.ends_with(".chunk")) and not keep.has(f):
			da.remove(f)


## 清理不属于当前底包的过期 active.json 及旧底包补丁文件（T500；不碰存档和 save_backup）。
static func _cleanup_stale_base(cur_base: int) -> void:
	_drop_state()
	var da := DirAccess.open(dir)
	if da == null:
		return
	var keep_prefix := "patch_%d_" % cur_base
	for f in da.get_files():
		if f.begins_with("patch_") and not f.begins_with(keep_prefix) and (f.ends_with(".pck") or f.ends_with(".part") or f.ends_with(".chunk")):
			da.remove(f)


## 现在登记着的当前底包补丁编号（没有或底包不符为 0；底包不符时自动清理过期登记与旧底包补丁）。
static func registered_code(expected_base := -1) -> int:
	var cur = _state()
	if typeof(cur) != TYPE_DICTIONARY:
		return 0
	var want := expected_base if expected_base > 0 else XUpdateClient.base_code()
	if want > 0 and int(cur.get("base", -1)) != want:
		_cleanup_stale_base(want)
		return 0
	return int(cur.get("code", 0))


## 已登记、还没重启生效的当前底包补丁编号（没有或底包不符为 0）。
static func pending_code(expected_base := -1) -> int:
	var want := expected_base if expected_base > 0 else XUpdateClient.base_code()
	var c := registered_code(want)
	if c <= 0:
		return 0
	var running := int(BootPatchScript.result.get("code", 0)) if BootPatchScript.result.get("loaded", false) else 0
	if c == running:
		return 0
	# T500：若登记已 confirmed=true 却在本次启动未能载入（例如补丁文件缺失/损坏），绝非待重启新补丁，清掉防死循环
	var cur = _state()
	if typeof(cur) == TYPE_DICTIONARY and cur.get("confirmed", false) == true and not BootPatchScript.result.get("loaded", false):
		_drop_state()
		return 0
	return c


## 退回：to_base＝true 直接回安装包自带内容；否则回上一份（没有上一份或上一份不属于当前底包也回自带内容）。下次启动生效。
## 返回退回后登记的编号（0＝安装包自带）。登记改不成：告警、返回仍在用的编号、现场不动（rollback_failed＝true）。
static func rollback(to_base := false, reason := "手动退回") -> int:
	rollback_failed = false
	var cur = _state()
	if typeof(cur) != TYPE_DICTIONARY:
		return 0
	var prev = cur.get("prev")
	var cur_base := XUpdateClient.base_code()
	var back := 0
	var saved := false
	if not to_base and _own(prev) and prev.get("file") is String and (cur_base <= 0 or int(prev.get("base", -1)) == cur_base):
		prev["confirmed"] = true
		prev["prev"] = null
		saved = _save_state(prev)
		back = int(prev.get("code", 0))
	else:
		saved = _drop_state()
	if not saved:
		rollback_failed = true
		push_warning("退回失败：登记改不成 " + state_path())
		return int(cur.get("code", 0))
	_save_state({"code": int(cur.get("code", 0)), "reason": reason}, dir.path_join(BootPatchScript.ROLLED_BACK_NAME))
	return back


## 先写临时文件、核对无误再改名盖上：写不进时原登记一个字节都不动。
static func _save_state(st: Dictionary, path := state_path()) -> bool:
	_state(path)  # 旁边留着完整的先归位，别被这次的临时文件盖掉
	var tmp := path + ".tmp"
	var text := JSON.stringify(st)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(tmp, path) == OK:
		return true
	if FileAccess.file_exists(path):  # Windows 改名先删旧的：旧的已经没了就留着 tmp，下次接上（_state、BootPatch.settle）
		DirAccess.remove_absolute(tmp)
	return false


## 读登记或退回提示；正名没了或坏了、旁边的 .tmp 完整就先接上（同 BootPatch.settle；旧底包里的 BootPatch 没有那个函数，这里自带）。
## 只对 active.json 按 edition 过滤另一版（T989），退回提示 rolled_back.json 不带 edition，不过滤。
static func _state(path := state_path()) -> Variant:
	var tmp := path + ".tmp"
	if typeof(_read_json(tmp)) == TYPE_DICTIONARY and typeof(_read_json(path)) != TYPE_DICTIONARY:
		DirAccess.rename_absolute(tmp, path)
	var st = _read_json(path)
	return null if path == state_path() and typeof(st) == TYPE_DICTIONARY and not _own(st) else st


static func _drop_state(path := state_path()) -> bool:
	var tmp := path + ".tmp"
	if FileAccess.file_exists(tmp) and DirAccess.remove_absolute(tmp) != OK:
		return false
	return DirAccess.remove_absolute(path) == OK


## 自动退回后留下的提示（读一次就删）：{"code", "reason"}；没有返回空字典。
static func take_rollback_notice() -> Dictionary:
	var p := dir.path_join(BootPatchScript.ROLLED_BACK_NAME)
	var d = _state(p)
	if FileAccess.file_exists(p):
		_drop_state(p)
	return d if typeof(d) == TYPE_DICTIONARY else {}


## 重启游戏让补丁生效：桌面端自动重开，安卓只能退出让玩家自己再点开。
static func restart(tree: SceneTree) -> void:
	if OS.get_name() != "Android":
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
	tree.quit()

