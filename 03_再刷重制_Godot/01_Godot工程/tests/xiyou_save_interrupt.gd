extends Node
## T987：存档、设置、登记写到一半断掉（被杀、改名失败、满盘）都不丢。
## 一、摆残留：把「断在某一步时盘上剩什么」直接摆出来再读（旧代码上也能跑，用来看红）；
## 二、注入：开 STEPWISE（Windows 的分步做法）让 XSafeFile.write 在每一步断掉或失败，再「重启」读。
## 真杀进程：带 -- --kill=<步骤> --dir=<目录> 时只写一次、到那一步 SIGKILL 自己；--after 只读回打印。
## 只用 user:// 下的测试目录；跑的时候 HOME 也指到空临时目录。

const Boot = preload("res://core/boot_patch.gd")

var results := []
var SF = load("res://core/safe_file.gd") if FileAccess.file_exists("res://core/safe_file.gd") else null
var Seal = load("res://modes/xiyou/core/save_seal.gd")
var TR = load("res://modes/xiyou/core/save_transfer.gd")
var dir := ""


func check(tag: String, ok: bool, detail = null) -> bool:
	results.append({"name": tag, "passed": ok})
	if not ok:
		print("FAIL ", tag, " ", JSON.stringify(detail).left(600))
	return ok


func _ready() -> void:
	_run.call_deferred()


func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return ""


func _restart() -> void:  # 当作重开游戏：内存里的目录、配置、账本记忆都清掉
	XSaveSeal.forget_dirs()
	XGlobalVars.reset_cache()
	XStarWarehouse._loaded_path = "<unloaded>"
	XHonghuangTitles.reload_local()
	XDemonCrown.forget_ledger()
	XConfig._loaded_path = "<unloaded>"


func _put(p: String, b) -> void:
	if b == null:
		return
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()


func _clean() -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	if SF != null:
		SF.recovered.clear()
	_restart()


func _names() -> Array:
	return Array(DirAccess.get_files_at(dir))


func _text() -> String:
	return Seal.take_recovered_text() if SF != null else ""


## 摆好 正名／.tmp／.prev（null＝没有）
func _lay(p: String, target, tmp, prev) -> void:
	_clean()
	_put(p, target)
	_put(p + ".tmp", tmp)
	_put(p + ".prev", prev)


func _bytes_of(ext: String, v: int) -> PackedByteArray:
	var t := JSON.stringify({"v": v, "pad": "进度".repeat(50)})
	return XSaveSeal.seal(t) if ext == ".ksv" else t.to_utf8_buffer()


func _v(p: String) -> int:
	_restart()
	var d = XSave._parse(XSaveSeal.read(XSaveSeal.resolve(p)).text)
	return int(d.v) if d is Dictionary else -1


func _table() -> void:
	for ext in [".json", ".ksv"]:
		XSaveSeal.ENABLED = ext == ".ksv"
		var j := dir.path_join("save_7.json")
		var p := dir.path_join("save_7" + ext)
		var old := _bytes_of(ext, 1)
		var new := _bytes_of(ext, 2)
		var half := new.slice(0, new.size() / 2)
		var none := PackedByteArray()
		var bad := old.duplicate()
		bad[bad.size() / 2] = 0
		bad[bad.size() - 1] = 0
		# [名字, 正名, .tmp, .prev, 该读到, 要不要告诉玩家]
		for c in [["tmp_half", old, half, null, 1, false], ["tmp_ready", old, new, null, 1, false],
				["gap_prev", null, new, old, 2, false], ["gap_only_tmp", null, new, null, 2, false],
				["only_prev", null, null, old, 1, true], ["tmp_half_prev", null, half, old, 1, true],
				["tmp_empty_prev", null, none, old, 1, true], ["tmp_bad_prev", null, bad, old, 1, true],
				["done_prev_left", new, null, old, 2, false], ["target_wins_stale_tmp", new, old, null, 2, false],
				["target_wins_both", new, old, old, 2, false], ["target_bad_prev", bad, null, old, 1, true],
				["target_empty_prev", none, null, old, 1, true], ["target_bad_tmp", bad, new, old, 2, false],
				["all_bad", null, half, bad, -1, false], ["tmp_empty_only", null, none, null, -1, false]]:
			var tag := "%s%s" % [c[0], ext]
			_lay(p, c[1], c[2], c[3])
			var got := _v(j)
			check(tag, got == c[4], [got, _names()])
			var said := _text()
			check(tag + ".told", (said.contains("存档 7") and said.contains("上一次完整保存")) == c[5] and _text() == "", said)
			check(tag + ".again", _v(j) == c[4] and _text() == "", _names())
		_lay(p, bad, null, old)
		_v(j)
		check("bad_kept" + ext, _names().any(func(n): return n.begins_with("save_7%s.failed_" % ext) and FileAccess.get_file_as_bytes(dir.path_join(n)) == bad), _names())
	XSaveSeal.ENABLED = true
	# 密钥号认不得（更新的版本写的）：不算坏，不拿旧的顶
	var p2 := dir.path_join("save_7.ksv")
	var alien := _bytes_of(".ksv", 9)
	alien[6] = 200
	_lay(p2, alien, null, _bytes_of(".ksv", 1))
	check("unknown_key_untouched", _v(dir.path_join("save_7.json")) == -1 and FileAccess.get_file_as_bytes(p2) == alien and _text() == "", _names())
	# 封存前的旧 .json 更旧：.ksv 断在空档时不能被它顶上
	_lay(p2, null, _bytes_of(".ksv", 5), null)
	_put(dir.path_join("save_7.json"), JSON.stringify({"v": 1}).to_utf8_buffer())
	check("not_older_json", _v(dir.path_join("save_7.json")) == 5, _names())
	# 过了一小时的唯一一份不能当垃圾扫掉
	_lay(p2, null, _bytes_of(".ksv", 6), null)
	XSaveSlim.sweep_temp([dir], Time.get_unix_time_from_system() + 7200)
	check("sweep_keeps_only_copy", _v(dir.path_join("save_7.json")) == 6, _names())


## 各处存档入口：正名没了、只剩旧的一份
func _entries(aid_state: XState) -> void:
	_clean()
	XState.current = aid_state
	aid_state.gold = 111
	aid_state.map_id = 4
	check("fixture", XSave.save(3) and XSave.save(11) and XSave.save_auto())
	var slot3 := FileAccess.get_file_as_bytes(XSave.path(3))
	var auto := FileAccess.get_file_as_bytes(XSave.auto_path())
	var p3 := XSave.path(3)
	var pa := XSave.auto_path()
	_lay(p3, null, null, slot3)
	check("page.exists", XSave.exists(3) and XSave.summary(3).contains("Lv") and XSave.summary_dict(3).state == "ok")
	check("page.load", XSave.load_slot(3) and XState.current.gold == 111)
	check("page.told", _text().contains("存档 3"))
	_lay(dir.path_join("save_11.ksv"), null, null, slot3)
	check("backup.not_empty_slot", XSave.backup() == 12 and XSave.exists(11), _names())
	_lay(pa, null, null, auto)
	check("auto.load", XSave.exists_auto() and XSave.auto_summary() != "" and XSave.load_auto() and _text().contains("自动存档"))
	# 删掉的不能被旁边留着的又找回来
	for c in [["remove", 3, p3, slot3], ["remove_auto", 0, pa, auto]]:
		_lay(c[2], c[3], c[3], c[3])
		if c[1] > 0:
			XSave.remove(c[1])
		else:
			XSave.remove_auto()
		_restart()
		check(c[0] + ".stays_gone", not (XSave.exists(3) if c[1] > 0 else XSave.exists_auto()) and _names().filter(func(n): return n.contains("save_")).is_empty(), _names())
	# 仓库、全局开关、兑换码、洪荒称号、成长账本
	_clean()
	for c in [["star_warehouse", "星辰仓库", {"version": 1, "mode": "xiyou", "gear": [], "pets": [{"enemy": 5}]}, func():
				XStarWarehouse.ensure_loaded()
				return XStarWarehouse._pets.size() == 1],
			["global", "跨存档记录", {"version": 1, "mode": "xiyou", "switches": {}, "variables": {"77": 5}}, func():
				XGlobalVars.ensure_loaded()
				return XGlobalVars._variables.size() == 1],
			["crown_progress_v1", "成长记录", {"version": 1, "profiles": {"a": {}}, "legacy": {}}, func(): return XDemonCrown.load_ledger().profiles.has("a")],
			["yunshang_orders_v1", "云裳", {"version": 2, "profiles": {"a": {}}, "legacyProfiles": {}}, func():
				XYunshangOrders._ledger = null
				return XYunshangOrders.load_ledger().profiles.has("a")]]:
		_lay(dir.path_join(c[0] + ".ksv"), null, null, XSaveSeal.seal(JSON.stringify(c[2])))
		check("entry." + c[0], c[3].call(), _names())
		check("entry.%s.told" % c[0], _text().contains(c[1]))
	XRedeemCode.machine_id_override = "t987"
	XHonghuangTitles.machine_id_override = "t987"
	_clean()
	XRedeemCode._write_local({}, ["h1"])
	var rb := FileAccess.get_file_as_bytes(XRedeemCode.local_path())
	_lay(XRedeemCode.local_path(), null, null, rb)
	check("entry.redeem", XRedeemCode.read_local().once == ["h1"] and _text().contains("兑换码"))
	_clean()
	XHonghuangTitles._write_local({}, ["h2"])
	rb = FileAccess.get_file_as_bytes(XHonghuangTitles.local_path())
	_lay(XHonghuangTitles.local_path(), null, null, rb)
	check("entry.honghuang", XHonghuangTitles.local_state().used == ["h2"] and _text().contains("洪荒称号"))
	XRedeemCode.machine_id_override = ""
	XHonghuangTitles.machine_id_override = ""


func _wipe_case() -> void:  # 证道落败删档：旁边的一起删，不复活
	_clean()
	var s := XState.new_game_blank()
	s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": XTianqiZhengdaoWipe.KEY, "lineup": []}
	XState.current = s
	if not XTianqiZhengdaoWipe.applies(s):
		check("wipe.fixture", false, "不是证道档")
		return
	XSave.save_auto()
	var b := FileAccess.get_file_as_bytes(XSave.auto_path())
	for c in [[b, b, b], [null, null, b], [null, b, null]]:
		_lay(dir.path_join("save_auto.ksv"), c[0], c[1], c[2])
		var r := XTianqiZhengdaoWipe.on_wipe(s)
		_restart()
		check("wipe.gone", bool(r.auto_deleted) and not XSave.exists_auto(), [r, _names()])


func _options() -> void:
	XConfig.path_override = dir.path_join("options.json")
	_clean()
	XConfig.ensure_loaded()
	XConfig._values.bgmVolume = 11
	XConfig._write()
	var p := XConfig.path()
	var old := FileAccess.get_file_as_bytes(p)
	XConfig._values.bgmVolume = 22
	XConfig._write()
	var new := FileAccess.get_file_as_bytes(p)
	for c in [["gap", null, new, old, 22, false], ["only_tmp", null, new, null, 22, false], ["prev", null, null, old, 11, true],
			["bad_prev", new.slice(0, 40), null, old, 11, true], ["stale_tmp", new, old, null, 22, false]]:
		_lay(p, c[1], c[2], c[3])
		XConfig.ensure_loaded()
		check("options." + c[0], int(XConfig._values.bgmVolume) == c[4], XConfig._values.bgmVolume)
		check("options.%s.told" % c[0], _text().contains("设置") == c[5])


func _registry() -> void:
	XUpdateInstall.dir = dir.path_join("upd")
	DirAccess.make_dir_recursive_absolute(XUpdateInstall.dir)
	var sp := XUpdateInstall.state_path()
	var st := {"file": "patch_1_2.pck", "sha256": "x", "size": 1, "base": 1, "code": 2, "confirmed": true, "boots": 0, "prev": null}
	var b := JSON.stringify(st).to_utf8_buffer()
	_put(sp + ".tmp", b)
	check("registry.install", XUpdateInstall.registered_code(1) == 2)
	DirAccess.remove_absolute(sp)
	_put(sp + ".tmp", b)
	Boot.prepare(sp)
	check("registry.boot", FileAccess.file_exists(sp))
	_put(sp + ".tmp", b)
	check("registry.rollback", XUpdateInstall.rollback(true) == 0 and XUpdateInstall.registered_code(1) == 0, DirAccess.get_files_at(XUpdateInstall.dir))
	XWhatsNew.path = XUpdateInstall.dir.path_join("whatsnew.json")
	_put(XWhatsNew.path + ".tmp", JSON.stringify({"code": 5, "version": "1", "date": "d", "notes": ["n"], "seen": false}).to_utf8_buffer())
	check("whatsnew", int(XWhatsNew._read().get("code", 0)) == 5)
	XWhatsNew.path = XWhatsNew.FILE
	for f in DirAccess.get_files_at(XUpdateInstall.dir):
		DirAccess.remove_absolute(XUpdateInstall.dir.path_join(f))
	DirAccess.remove_absolute(XUpdateInstall.dir)
	XUpdateInstall.dir = Boot.DIR


func _inject() -> void:
	if not check("inject.available", SF != null):
		return
	var was: bool = SF.STEPWISE
	for step_on in [true, false]:
		SF.STEPWISE = step_on
		# [哪几步出事, 怎么出事, 写的返回值（断掉的不看）, 重启后该读到, 说不说]
		for c in [["aside", "die", null, 1, false], ["put", "die", null, 2 if step_on else 1, false], ["clean", "die", null, 2, false],
				["aside", "fail", false, 1, false], ["put", "fail", false, 1, false], ["put,back", "fail", false, 1, true], ["", "", true, 2, false]]:
			if not step_on and (str(c[0]).contains("aside") or c[0] == "clean" or c[0] == "put,back"):
				continue
			for ext in [".ksv", ".json"]:
				XSaveSeal.ENABLED = ext == ".ksv"
				_clean()
				var j := dir.path_join("save_7.json")
				var p := dir.path_join("save_7" + ext)
				XSaveSeal.write_file(p, JSON.stringify({"v": 1}))
				SF.hook = func(s): return c[1] if s in str(c[0]).split(",") else ""
				var ok := XSaveSeal.write_file(p, JSON.stringify({"v": 2}))
				SF.hook = Callable()
				var tag := "inject.%s.%s.%s%s" % ["win" if step_on else "posix", c[0], c[1], ext]
				check(tag, (c[2] == null or ok == c[2]) and _v(j) == c[3], [ok, _names()])
				check(tag + ".told", (_text() != "") == c[4])
				check(tag + ".write_again", XSaveSeal.write_file(p, JSON.stringify({"v": 3})) and _v(j) == 3 and _names().filter(func(n): return n.ends_with(".tmp") or n.ends_with(".prev")).is_empty(), _names())
	# 两种做法写出来的字一样
	XSaveSeal.ENABLED = false
	var got := []
	for step_on in [true, false]:
		SF.STEPWISE = step_on
		_clean()
		var p := dir.path_join("save_7.json")
		XSaveSeal.write_file(p, "{}")
		XSaveSeal.write_file(p, JSON.stringify({"v": "同"}))
		got.append(FileAccess.get_file_as_bytes(p))
	check("same_bytes", got[0] == got[1] and got[0] == JSON.stringify({"v": "同"}).to_utf8_buffer())
	XSaveSeal.ENABLED = true
	SF.STEPWISE = was


func _export() -> void:
	_clean()
	var p := dir.path_join("导出.json")
	check("export.ok", TR.write_file(p, "内容") == "" and FileAccess.get_file_as_string(p) == "内容" and _names().size() == 1, _names())
	if not "write_limit_for_tests" in TR:
		check("export.checked", false, "旧代码不核对")
		return
	for lim in [0, 3]:
		TR.write_limit_for_tests = lim
		check("export.full_keeps_old.%d" % lim, TR.write_file(p, "新的内容") != "" and FileAccess.get_file_as_string(p) == "内容" and _names().size() == 1, _names())
		var q := dir.path_join("新.json")
		check("export.full_no_file.%d" % lim, TR.write_file(q, "新的内容") != "" and not FileAccess.file_exists(q))
		check("export.content_uri_way.%d" % lim, TR._write_direct(q, "新的内容".to_utf8_buffer()) != "" and not FileAccess.file_exists(q))
	TR.write_limit_for_tests = -1
	check("export.content_uri_ok", TR._write_direct(p, "直写".to_utf8_buffer()) == "" and FileAccess.get_file_as_string(p) == "直写")


## 盘上还有没有一份完整的（哪个名字都算，留底的 .failed_ 也算）
func _sound_somewhere() -> bool:
	for n in _names():
		var b := FileAccess.get_file_as_bytes(dir.path_join(n))
		var t := str(XSaveSeal.unseal(b).get("text", "")) if XSaveSeal.is_sealed(b) else b.get_string_from_utf8()
		if XSave._parse(t) is Dictionary:
			return true
	return false


## 返修 1 矩阵：正名（没了／空的／半截）× 完整的一份在哪 × 写成功、各步失败或断掉、删档 × 四个写盘入口 × 两种替换做法。
## 完整的旧份：.prev 是 11、.tmp 是 22；这次写 33。除了主动删档，任何一格盘上都要有一份完整的，重开都读得到。
func _matrix() -> void:
	XConfig.path_override = dir.path_join("options.json")
	XConfig.ensure_loaded()
	var ops := ["", "tmp:fail", "tmp:die", "aside:fail", "aside:die", "put:fail", "put,back:fail", "put:die", "clean:die", "keep:fail", "settle:fail", "delete"]
	var was: bool = SF.STEPWISE if SF != null else false
	for kind in ["ksv", "json", "xmas", "options"]:
		XSaveSeal.ENABLED = kind != "json"
		var p: String = dir.path_join({"ksv": "save_7.ksv", "json": "save_7.json", "xmas": "xmas_stocking_v1.json", "options": "options.json"}[kind])
		var make := func(v: int) -> PackedByteArray:
			var t := JSON.stringify({"v": v, "bgmVolume": v})
			return XSaveSeal.seal(t) if kind == "ksv" else t.to_utf8_buffer()
		var put := func() -> bool:
			if kind == "options":
				XConfig._values = {"v": 33, "bgmVolume": 33}
				return XConfig._write()
			if kind == "xmas":
				return XSave.write_text_safely(p, JSON.stringify({"v": 33}))
			return XSaveSeal.write_file(p, JSON.stringify({"v": 33}))
		var get_v := func() -> int:
			_restart()
			if kind == "options":
				XConfig.ensure_loaded()
				return int(XConfig._values.bgmVolume)
			var d = XSave._parse(XSaveSeal.read(p).text)
			return int(d.v) if d is Dictionary else -1
		var half: PackedByteArray = make.call(11)
		half = half.slice(0, half.size() / 2)
		for target in [["gone", null], ["empty", PackedByteArray()], ["half", half]]:
			for side in ["prev", "tmp", "both", "prev_badtmp"]:
				for step_on in [true, false]:
					for op in ops:
						if SF != null:
							SF.STEPWISE = step_on
						_lay(p, target[1], {"prev": null, "tmp": make.call(22), "both": make.call(22), "prev_badtmp": half}[side], null if side == "tmp" else make.call(11))
						if kind == "options":
							XConfig._loaded_path = p  # 当作已经读过、直接再写
						var tag := "matrix.%s.%s.%s.%s.%s" % [kind, target[0], side, "win" if step_on else "posix", op if op != "" else "ok"]
						if op == "delete":
							check(tag, SF.remove(p) if FileAccess.file_exists(p) else SF.discard(p))
							_restart()
							check(tag + ".gone", str(XSaveSeal.read(p).status) == "missing", _names())
							continue
						var hit := [false]
						if op != "":
							SF.hook = func(st):
								if st in op.split(":")[0].split(","):
									hit[0] = true
									return op.split(":")[1]
								return ""
							if kind == "options" and op == "tmp:fail":
								XConfig.write_limit_for_tests = 3
								hit[0] = true
						var ok: bool = put.call()
						SF.hook = Callable()
						XConfig.write_limit_for_tests = -1
						check(tag + ".one_left", _sound_somewhere(), _names())
						var v: int = get_v.call()
						var fine: bool = v == 33 if ok else v in [11, 22, 33]
						check(tag, fine and (ok or hit[0]), [ok, v, hit[0], _names()])
						if op == "" or not hit[0]:
							check(tag + ".clean", _names().filter(func(n): return n.ends_with(".tmp") or n.ends_with(".prev")).is_empty(), _names())
	XSaveSeal.ENABLED = true
	if SF != null:
		SF.STEPWISE = was
	XConfig.write_limit_for_tests = -1


func _rework() -> void:
	var was: bool = SF.STEPWISE
	SF.STEPWISE = true
	var p := dir.path_join("save_7.ksv")
	# 更新的封存版本：长度对不对齐都原样不动，也不覆盖
	for n in [200, 203, 6, 30]:
		var alien := XSaveSeal.MAGIC.to_ascii_buffer()
		alien.resize(n)
		alien[4] = XSaveSeal.VERSION + 1
		_lay(p, alien, null, _bytes_of(".ksv", 1))
		check("future.read.%d" % n, _v(dir.path_join("save_7.json")) == -1 and FileAccess.get_file_as_bytes(p) == alien and _names().size() == 2, _names())
		check("future.write.%d" % n, not XSaveSeal.write_file(p, "{}") and FileAccess.get_file_as_bytes(p) == alien, _names())
		_lay(p, null, null, alien)
		check("future.side.%d" % n, not Seal.missing(p) and XSaveSeal.failed(p) and FileAccess.get_file_as_bytes(p + ".prev") == alien, _names())
		check("future.side_write.%d" % n, XSaveSeal.write_file(p, JSON.stringify({"v": 3})) and _names().any(func(f): return FileAccess.get_file_as_bytes(dir.path_join(f)) == alien), _names())
	# 归不了位的一份：不当成空格，也不被清理扫掉
	_lay(p, null, _bytes_of(".ksv", 5), null)
	SF.hook = func(s): return "fail" if s == "settle" else ""
	XSaveSlim.sweep_temp([dir], Time.get_unix_time_from_system() + 7200)
	check("stuck.not_empty", XSave.exists(7) and XSave.seal_failed(7) and FileAccess.file_exists(p + ".tmp"), _names())
	SF.hook = Callable()
	check("stuck.later_ok", _v(dir.path_join("save_7.json")) == 5)
	# 删掉、重存成功的，不再说恢复过
	XState.current = XState.new_game(3, 1, [8, 9, 10])
	_clean()
	XSave.save(3)
	XSave.save_auto()
	var b := FileAccess.get_file_as_bytes(XSave.path(3))
	var a := FileAccess.get_file_as_bytes(XSave.auto_path())
	_lay(XSave.path(3), null, null, b)
	check("told.removed", XSave.remove(3) and _text() == "")
	_lay(XSave.auto_path(), null, null, a)
	XSave.remove_auto()
	check("told.auto_removed", not XSave.exists_auto() and _text() == "")
	_clean()
	XSave.save(3)
	SF.hook = func(s): return "fail" if s in ["put", "back"] else ""
	check("told.fail", not XSave.save(3))
	SF.hook = Callable()
	check("told.refound", XSave.exists(3) and SF.recovered.size() == 1, SF.recovered)
	check("told.saved_again", XSave.save(3) and _text() == "")
	var alien_auto := a.duplicate()
	alien_auto[6] = 200
	_lay(XSave.auto_path(), alien_auto, null, a)
	XSave.remove_auto()
	check("auto.unknown_kept", not XSave.exists_auto() and _text() == "" and _names().any(func(n): return n.contains("save_auto.ksv.failed_")), _names())
	# 红袜账本：从 .prev、从旧版随机名临时文件找回
	var x := dir.path_join("xmas_stocking_v1.json")
	var l := JSON.stringify({"version": XXmasClock.LEDGER_VERSION, "entries": {"k": {}}}).to_utf8_buffer()
	_lay(x, null, null, l)
	XXmasClock._ledger_loaded_path = "<unloaded>"
	check("xmas.prev", (XXmasClock._load_ledger().entries as Dictionary).has("k") and _text().contains("圣诞红袜记录"), _names())
	_clean()
	_put(x + ".0123456789abcdef.tmp", l)
	XSaveSeal.settle_dir(dir)
	check("xmas.old_random_tmp", FileAccess.get_file_as_bytes(x) == l and _text() == "", _names())
	# 导入设置前的备份：放过一小时也不会被扫掉
	_clean()
	_put(dir.path_join("options_before_import.json.tmp"), "{}".to_utf8_buffer())
	XSaveSlim.sweep_temp([dir], Time.get_unix_time_from_system() + 7200)
	check("import_backup.kept", FileAccess.file_exists(dir.path_join("options_before_import.json")) and _text() == "", _names())
	# 登记、退回提示：正名坏了也接上；看过的提示不会再冒出来
	XUpdateInstall.dir = dir.path_join("upd")
	DirAccess.make_dir_recursive_absolute(XUpdateInstall.dir)
	var sp := XUpdateInstall.state_path()
	for via in ["boot", "install"]:
		_put(sp, PackedByteArray())
		_put(sp + ".tmp", JSON.stringify({"base": 1, "code": 2, "confirmed": true}).to_utf8_buffer())
		if via == "boot":
			Boot.settle(sp)
		check("registry.bad_target." + via, XUpdateInstall.registered_code(1) == 2)
	var rb := XUpdateInstall.dir.path_join(Boot.ROLLED_BACK_NAME)
	_put(rb + ".tmp", JSON.stringify({"code": 9, "reason": "r"}).to_utf8_buffer())
	check("rolled_back.tmp", int(XUpdateInstall.take_rollback_notice().get("code", 0)) == 9 and XUpdateInstall.take_rollback_notice().is_empty())
	for f in DirAccess.get_files_at(XUpdateInstall.dir):
		DirAccess.remove_absolute(XUpdateInstall.dir.path_join(f))
	DirAccess.remove_absolute(XUpdateInstall.dir)
	XUpdateInstall.dir = Boot.DIR
	# 触屏按键：玩家自己摆的位置断在空档也找回，写失败不丢
	var Touch = load("res://core/touch_controls.gd")
	var keep_path: String = Touch.SETTINGS_PATH
	var tp := dir.path_join("touch_controls.json")
	Touch.SETTINGS_PATH = tp
	_lay(tp, PackedByteArray(), null, JSON.stringify({"hidden": true}).to_utf8_buffer())
	var tc = Touch.new()
	tc._load()
	check("touch.found", tc.hidden, _names())
	_lay(tp, PackedByteArray(), null, JSON.stringify({"hidden": true}).to_utf8_buffer())
	SF.hook = func(st): return "fail" if st == "put" else ""
	tc._save()
	SF.hook = Callable()
	tc.hidden = false
	tc._load()
	check("touch.kept", tc.hidden, _names())
	tc.free()
	Touch.SETTINGS_PATH = keep_path
	SF.STEPWISE = was


## 进标题说一句，点「返回」进标题，不再说第二遍
func _title() -> void:
	XSaveSeal.ENABLED = true
	XState.current = XState.new_game(3, 1, [8, 9, 10])
	_clean()
	XSave.save(3)
	_lay(XSave.path(3), null, null, FileAccess.get_file_as_bytes(XSave.path(3)))
	var e = load("res://modes/xiyou/entry.tscn").instantiate()
	add_child(e)
	if e.is_title_page() or e.column == null:
		e._title()
	await get_tree().process_frame
	var labels: Array = e.find_children("*", "Label", true, false).map(func(l): return l.text)
	check("title.told", labels.any(func(t): return t.contains("存档 3") and t.contains("上一次完整保存")), labels)
	e._title()
	await get_tree().process_frame
	check("title.after", e.is_title_page() and XSave.exists(3))
	e.queue_free()
	await get_tree().process_frame


func _run() -> void:
	dir = _arg("dir")
	if dir != "":
		XSave.dir_override = dir
		var j := dir.path_join("save_7.json")
		if _arg("kill") != "":
			SF.STEPWISE = true
			XSaveSeal.write_file(XSaveSeal.resolve(j), JSON.stringify({"v": 1}))
			SF.hook = func(s):
				if s == _arg("kill"):
					OS.kill(OS.get_process_id())
				return ""
			XSaveSeal.write_file(XSaveSeal.resolve(j), JSON.stringify({"v": 2}))
			print("NOT_KILLED")
		else:
			print("FOUND files=%s v=%d told=%s" % [_names(), _v(j), _text().replace("\n", " ")])
		get_tree().quit()
		return
	dir = OS.get_user_data_dir().path_join("test_save_interrupt_%d" % OS.get_process_id())
	XSave.dir_override = dir
	XConfig.path_override = dir.path_join("cfg/none.json")
	DirAccess.make_dir_recursive_absolute(dir.path_join("cfg"))
	_table()
	_entries(XState.new_game(3, 1, [8, 9, 10]))
	_wipe_case()
	_registry()
	_export()
	_inject()
	_options()
	_matrix()
	_rework()
	await _title()
	_clean()
	for f in DirAccess.get_files_at(dir.path_join("cfg")):
		DirAccess.remove_absolute(dir.path_join("cfg").path_join(f))
	DirAccess.remove_absolute(dir.path_join("cfg"))
	DirAccess.remove_absolute(dir)
	XSave.dir_override = ""
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit(0 if passed == results.size() else 1)
