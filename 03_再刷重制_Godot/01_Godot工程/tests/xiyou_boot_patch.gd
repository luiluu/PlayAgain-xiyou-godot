extends Node
## 自动更新第 0 批：补丁叠加载入（core/boot_patch.gd）。
## 用 PCKPacker 现做一个小补丁包（工程里没有的路径），验登记、校验、载入的各分支；只写 user://_test_boot_patch/，跑完删掉。
## 发行模板里「补丁替换已有脚本、数据、图」由 07_开发环境/补丁叠加验证.py 在包内确认，这里只验载入器自己的判断。

const BootPatchScript := preload("res://core/boot_patch.gd")
const DIR := "user://_test_boot_patch"
const PROBE_JSON := "res://_boot_patch_probe/data.json"
const PROBE_GD := "res://_boot_patch_probe/lib.gd"
var results: Array = []

func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)

func _check(name: String, ok: bool) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL " + name)

func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _state(d: Dictionary) -> String:
	var p := DIR.path_join("active.json")
	_write(p, JSON.stringify(d))
	return p

func _cleanup() -> void:
	var da := DirAccess.open(DIR)
	if da:
		for n in da.get_files():
			da.remove(n)
		DirAccess.remove_absolute(DIR)

func _run() -> void:
	_cleanup()
	DirAccess.make_dir_recursive_absolute(DIR)
	# 做补丁包
	_write(DIR.path_join("src.json"), '{"v":"patched"}')
	_write(DIR.path_join("src.gd"), "extends RefCounted\nstatic func version() -> String:\n\treturn \"patched\"\n")
	var pk := PCKPacker.new()
	pk.pck_start(DIR.path_join("p.pck"))
	pk.add_file(PROBE_JSON, DIR.path_join("src.json"))
	pk.add_file(PROBE_GD, DIR.path_join("src.gd"))
	_check("补丁包做出来了", pk.flush() == OK)
	var pck := DIR.path_join("p.pck")
	var sha := FileAccess.get_sha256(pck)
	var size := FileAccess.open(pck, FileAccess.READ).get_length()
	var base: int = BootPatchScript.base_code()
	_check("底包编号读得到", base > 0)
	var good := {"file": "p.pck", "sha256": sha, "size": size, "base": base, "code": base + 1}

	# 自动加载顺序：BootPatch 在 GameApp 前面
	var proj := FileAccess.get_file_as_string("res://project.godot")
	var i := proj.find("BootPatch=")
	_check("BootPatch 是第一个自动加载", i > 0 and i < proj.find("GameApp=") and proj.find("[autoload]") < i)
	_check("启动时没有补丁、照常启动", BootPatchScript.result["loaded"] == false)

	# 不载入的各分支
	var r: Dictionary = BootPatchScript.apply(DIR.path_join("none.json"))
	_check("没有登记", not r["loaded"] and r["reason"] == "没有登记")
	_write(DIR.path_join("active.json"), "{坏的")
	r = BootPatchScript.apply(DIR.path_join("active.json"))
	_check("登记不是 JSON", not r["loaded"] and r["reason"] == "登记坏了")
	for bad_name in ["../p.pck", "a/p.pck", "", "..\\p.pck"]:
		var d := good.duplicate()
		d["file"] = bad_name
		r = BootPatchScript.apply(_state(d))
		_check("文件名带路径或为空：" + bad_name, not r["loaded"] and r["reason"] == "登记坏了")
	var d2 := good.duplicate()
	d2["base"] = base - 1
	r = BootPatchScript.apply(_state(d2))
	_check("底包不符", not r["loaded"] and r["reason"] == "底包不符")
	_check("底包不符时清掉过期 active.json", not FileAccess.file_exists(DIR.path_join("active.json")))
	# T500：旧底包（477/485、470/475 等）残留：prepare 不误写退回提示，apply 清掉 active.json 与旧底包 pck/part，保留本底包 pck
	_write(DIR.path_join("patch_477_485.pck"), "old477")
	_write(DIR.path_join("patch_477_485.pck.part"), "old477part")
	_write(DIR.path_join("patch_470_475.pck"), "old470")
	var keep_cur_pck := DIR.path_join("patch_%d_%d.pck" % [base, base + 2])
	_write(keep_cur_pck, "keepcur")
	var stale_unconfirmed := {"file": "patch_477_485.pck", "sha256": sha, "size": size, "base": 477, "code": 485, "confirmed": false, "boots": 2, "prev": null}
	BootPatchScript.prepare(_state(stale_unconfirmed))
	_check("T500 旧底包残留 prepare 不误写 rolled_back.json", not FileAccess.file_exists(DIR.path_join(BootPatchScript.ROLLED_BACK_NAME)))
	var stale_477 := {"file": "patch_477_485.pck", "sha256": sha, "size": size, "base": 477, "code": 485, "confirmed": true, "boots": 0, "prev": null}
	r = BootPatchScript.apply(_state(stale_477))
	_check("T500 477/485 残留 apply 拒载并清掉 active.json 与旧底包补丁、保留本底包补丁",
		not r["loaded"] and r["reason"] == "底包不符"
		and not FileAccess.file_exists(DIR.path_join("active.json"))
		and not FileAccess.file_exists(DIR.path_join("patch_477_485.pck"))
		and not FileAccess.file_exists(DIR.path_join("patch_477_485.pck.part"))
		and not FileAccess.file_exists(DIR.path_join("patch_470_475.pck"))
		and FileAccess.file_exists(keep_cur_pck))
	DirAccess.remove_absolute(keep_cur_pck)
	d2 = good.duplicate()
	d2["file"] = "q.pck"
	r = BootPatchScript.apply(_state(d2))
	_check("文件不在", not r["loaded"] and r["reason"] == "文件不在")
	d2 = good.duplicate()
	d2["size"] = size + 1
	r = BootPatchScript.apply(_state(d2))
	_check("字节数不符", not r["loaded"] and r["reason"] == "字节数不符")
	d2 = good.duplicate()
	d2["sha256"] = "0".repeat(64)
	r = BootPatchScript.apply(_state(d2))
	_check("校验不符", not r["loaded"] and r["reason"] == "校验不符")
	# 截断的包：字节数、SHA 照截断后的填也对不上原登记
	var bytes := FileAccess.get_file_as_bytes(pck)
	var cut := FileAccess.open(DIR.path_join("cut.pck"), FileAccess.WRITE)
	cut.store_buffer(bytes.slice(0, bytes.size() / 2))
	cut.close()
	d2 = good.duplicate()
	d2["file"] = "cut.pck"
	d2.erase("size")
	r = BootPatchScript.apply(_state(d2))
	_check("截断的包（不给字节数也靠 SHA 拦住）", not r["loaded"] and r["reason"] == "校验不符")
	BootPatchScript.enabled = false
	r = BootPatchScript.apply(_state(good))
	_check("开关关着不载入", not r["loaded"] and r["reason"] == "开关关着")
	BootPatchScript.enabled = true
	_check("以上都没把补丁载进来", not FileAccess.file_exists(PROBE_JSON))

	# 载入
	r = BootPatchScript.apply(_state(good))
	_check("校验通过就载入", r["loaded"] and r["reason"] == "已载入" and r["code"] == base + 1 and r["base"] == base)
	var j = JSON.parse_string(FileAccess.get_file_as_string(PROBE_JSON))
	_check("补丁里的数据读得到", typeof(j) == TYPE_DICTIONARY and j.get("v") == "patched")
	var lib = load(PROBE_GD)
	_check("补丁里的脚本能载入并运行", lib != null and lib.version() == "patched")

	# T981 第10条：写盘失败（目录占位、打得开但写出 0 字节／半截）返回 false、原文件不动；退回／计数写失败时本次不载入坏补丁
	var bad_dir := DIR.path_join("blocked_dir")
	DirAccess.make_dir_recursive_absolute(bad_dir)
	_check("写入被目录占用的路径返回 false", not BootPatchScript._write(bad_dir, {"a": 1}))
	var ok_path := DIR.path_join("ok.json")
	_check("写入正常路径返回 true", BootPatchScript._write(ok_path, {"a": 1}))
	var orig_ok := FileAccess.get_file_as_bytes(ok_path)
	for lim in [0, 5]:
		BootPatchScript.write_limit_for_tests = lim
		var wr: bool = BootPatchScript._write(ok_path, {"a": 2, "extra": "overflow"})
		BootPatchScript.write_limit_for_tests = -1
		_check("写盘截断(%d字节)返回 false 且原文件不动且不留 tmp" % lim,
			(not wr) and FileAccess.get_file_as_bytes(ok_path) == orig_ok and not FileAccess.file_exists(ok_path + ".tmp"))
	# 自动退回写登记失败（T985）：prepare 返回 false、原登记不动、不写 rolled_back.json，紧接着 apply 不再载入坏补丁
	var prev_good := good.duplicate()
	prev_good["confirmed"] = true
	prev_good["boots"] = 0
	var bad_patch := good.duplicate()
	bad_patch["code"] = base + 2
	bad_patch["confirmed"] = false
	bad_patch["boots"] = BootPatchScript.MAX_BOOTS
	bad_patch["prev"] = prev_good
	var sp_fail := _state(bad_patch)
	var sp_before := FileAccess.get_file_as_bytes(sp_fail)
	var rb_path := DIR.path_join(BootPatchScript.ROLLED_BACK_NAME)
	DirAccess.remove_absolute(rb_path)
	BootPatchScript.write_limit_for_tests = 0
	var prep_ok: bool = BootPatchScript.prepare(sp_fail)
	BootPatchScript.write_limit_for_tests = -1
	var apply_skip: Dictionary = BootPatchScript.apply(sp_fail)
	_check("自动退回写登记失败：prepare 返回 false、原登记不动、不写退回提示",
		(not prep_ok) and FileAccess.get_file_as_bytes(sp_fail) == sp_before and not FileAccess.file_exists(rb_path))
	_check("自动退回写登记失败后本次启动不载入坏补丁（走底包防连环重启）",
		not apply_skip["loaded"] and str(apply_skip["reason"]).contains("改用底包"))
	# 启动计数 boots+1 写不进时同样返回 false 并跳过本次载入
	var unconf := bad_patch.duplicate()
	unconf["boots"] = 0
	sp_fail = _state(unconf)
	sp_before = FileAccess.get_file_as_bytes(sp_fail)
	BootPatchScript.write_limit_for_tests = 0
	var prep_boot_ok: bool = BootPatchScript.prepare(sp_fail)
	BootPatchScript.write_limit_for_tests = -1
	var apply_boot_skip: Dictionary = BootPatchScript.apply(sp_fail)
	_check("启动计数写不进：prepare 返回 false、原登记不动且本次不载入未确认补丁",
		(not prep_boot_ok) and FileAccess.get_file_as_bytes(sp_fail) == sp_before and not apply_boot_skip["loaded"])
	# confirm 写盘失败返回 false 且不误标 confirmed=true
	var saved_res: Dictionary = BootPatchScript.result.duplicate()
	BootPatchScript.result["confirmed"] = false
	BootPatchScript.write_limit_for_tests = 0
	var conf_ok: bool = BootPatchScript.confirm(sp_fail)
	BootPatchScript.write_limit_for_tests = -1
	_check("confirm 写盘失败返回 false 且不误标已确认", (not conf_ok) and BootPatchScript.result["confirmed"] == false)
	BootPatchScript.result = saved_res
	DirAccess.remove_absolute(bad_dir)

	_cleanup()
	var passed := results.filter(func(x): return x["passed"]).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size(), "results": results}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
