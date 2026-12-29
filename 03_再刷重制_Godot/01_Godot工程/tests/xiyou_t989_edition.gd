extends Node
## T989 两种包：默认是西游版（启封锁着、更新地址和导出文件照旧），导出特征 qifeng_edition 是启封独立包（直接进启封、自己的目录和通道）。
## 改 ReleaseEntry.edition／BootPatch.edition 模拟启封包；真包由 07_开发环境/启封测试包.py 实跑。存档、更新目录都用测试目录。

const DIR := "user://test_xiyou_t989_edition"
const TITLE := "res://modes/xiyou/entry.tscn"
const BootPatchScript := preload("res://core/boot_patch.gd")
var results: Array = []


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func check(name: String, ok: bool, note = "") -> void:
	results.append(ok)
	if not ok:
		print("FAIL %s %s" % [name, note])


## 工程设置在带这些导出特征的包里读到什么
func setting(name: String, features: PackedStringArray) -> String:
	return str(ProjectSettings.get_setting_with_override_and_custom_features(name, features))


func as_edition(e: String, release := true) -> void:
	ReleaseEntry.edition = e
	BootPatchScript.edition = e
	ReleaseEntry.simulate_release = release
	XTianqi.RELEASE_OPEN = e != ""
	XUpdateClient.channel_urls = XUpdateClient.default_urls()


func _run() -> void:
	XSave.dir_override = DIR
	XConfig.path_override = DIR.path_join("options.json")
	_defaults()
	_presets()
	_one_switch()
	_lock()
	_update()
	_transfer()
	await _title_flow()
	as_edition("", false)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	DirAccess.remove_absolute(DIR)
	var passed := results.count(true)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 没有特征时：西游版，启封锁着
func _defaults() -> void:
	check("default_is_xiyou", ReleaseEntry.edition == "" and not ReleaseEntry.is_qifeng() and BootPatchScript.edition == "")
	check("default_locked", not XTianqi.RELEASE_OPEN)
	var name := "application/config/name"
	var dir := "application/config/custom_user_dir_name"
	var xiyou := PackedStringArray(["template", "release", "tianqi_release"])
	var qifeng := PackedStringArray(["template", "release", "tianqi_release", "qifeng_edition"])
	check("xiyou_name", setting(name, xiyou) == ReleaseEntry.APP_NAME and ReleaseEntry.app_name() == "再刷一把：天启篇")
	check("xiyou_dir", setting(dir, xiyou) == "KYO/再刷重制", setting(dir, xiyou))
	check("qifeng_name", setting(name, qifeng) == ReleaseEntry.QIFENG_NAME, setting(name, qifeng))
	check("qifeng_dir", setting(dir, qifeng) == "KYO/再刷天启篇_启封", setting(dir, qifeng))
	check("qifeng_dir_safe_name", not RegEx.create_from_string('[:*?"<>|\\\\]').search(setting(dir, qifeng)))
	for a in [setting(dir, xiyou), setting(dir, PackedStringArray())]:
		check("dirs_not_nested", not a.begins_with(setting(dir, qifeng)) and not setting(dir, qifeng).begins_with(a), a)


func _presets() -> void:
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	var ids := {}
	var paths := {}
	var qifeng := 0
	for s in cfg.get_sections():
		if s.ends_with(".options"):
			continue
		var pname := str(cfg.get_value(s, "name"))
		var feats := str(cfg.get_value(s, "custom_features", "")).split(",")
		var is_q := pname.ends_with("启封")
		qifeng += int(is_q)
		check("feature_only_on_qifeng " + pname, feats.has("qifeng_edition") == is_q)
		var path := str(cfg.get_value(s, "export_path"))
		check("export_path_unique " + pname, not paths.has(path) and not (is_q and path.contains(":")))
		paths[path] = true
		var id := str(cfg.get_value(s + ".options", "application/bundle_identifier", cfg.get_value(s + ".options", "package/unique_name", "")))
		if id != "":
			var key := str(cfg.get_value(s, "platform")) + id
			check("app_id_unique " + pname, not ids.has(key), id)
			ids[key] = true
	check("three_qifeng_presets", qifeng == 3)


## 特征只在两处读：ReleaseEntry 和 BootPatch
func _one_switch() -> void:
	var hits: Array = []
	for root in ["res://core", "res://modes", "res://scenes"]:
		_scan(root, hits)
	hits.sort()
	check("feature_read_in_two_places", hits == ["res://core/boot_patch.gd", "res://core/release_entry.gd"], hits)


func _scan(dir: String, hits: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and FileAccess.get_file_as_string(dir.path_join(f)).contains('has_feature("qifeng_edition")'):
			hits.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if d != "generated":
			_scan(dir.path_join(d), hits)


## 发行锁：西游正式包锁着启封，启封包反过来
func _lock() -> void:
	var tq := XState.new_game_blank()
	tq.flags["tianqi"] = {"rules": 1, "difficulty": "normal", "lineup": []}
	as_edition("")
	check("xiyou_release_new_game_locked", not XTianqi.new_game_enabled())
	check("xiyou_release_rules_locked", not XTianqiLine.open_for(tq) and not XTianqiAffixBattle.on(tq) and not XTianqiTitle.skin_on())
	check("xiyou_release_alien_hidden", XAlienBattle.hidden())
	as_edition("qifeng")
	check("qifeng_new_game_open", XTianqi.new_game_enabled())
	check("qifeng_rules_open", XTianqiLine.open_for(tq) and XTianqiAffixBattle.on(tq) and XTianqiTitle.skin_on())
	check("qifeng_alien_open", not XAlienBattle.hidden())
	check("qifeng_no_debug_unlock", not XTestMode.unlocked() and not XTianqi.local_free_pick() and not XTianqi.local_zhengdao())
	ReleaseEntry.simulate_release = false
	check("qifeng_debug_skips_menu", ReleaseEntry.skips_menu())
	as_edition("", false)
	check("xiyou_debug_keeps_menu", not ReleaseEntry.skips_menu())


func _manifest(edition: String) -> String:
	var d := {"schema": 1, "latest": {"version": "9.9", "code": 999999, "date": "", "notes": []}, "bases": {}}
	if edition != "":
		d["edition"] = edition
	return JSON.stringify(d)


func _update() -> void:
	as_edition("")
	var xiyou_urls := XUpdateClient.channel_urls
	check("xiyou_channel", XUpdateClient.open() and xiyou_urls.size() == 4 and Array(xiyou_urls).all(func(u): return u.contains("/godot2/channel.json")))
	check("xiyou_reads_own_manifest_only", not XUpdateCheck.parse(_manifest("")).is_empty() and XUpdateCheck.parse(_manifest("qifeng")).is_empty())
	var st := {"file": "p.pck"}
	XUpdateInstall._mark_edition(st)
	check("xiyou_register_unchanged", st == {"file": "p.pck"})
	check("xiyou_version_name", XUpdateClient.release_version() != "")
	as_edition("qifeng")
	check("qifeng_channel_closed", XUpdateClient.channel_urls.is_empty() and not XUpdateClient.open())
	XForceUpdate.allow_headless = true
	check("qifeng_no_forced_check", not XForceUpdate.wanted())
	XForceUpdate.allow_headless = false
	check("qifeng_reads_own_manifest_only", XUpdateCheck.parse(_manifest("")).is_empty() and not XUpdateCheck.parse(_manifest("qifeng")).is_empty())
	check("qifeng_not_xiyou_version", XUpdateClient.release_version() == "" and XUpdateClient.release_base_from_build_info() == 0)
	# 补丁登记拿错目录：两边都不认、不计数、不删
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := DIR.path_join("active.json")
	for pair in [["", "qifeng"], ["qifeng", ""]]:
		ReleaseEntry.edition = pair[0]
		var reg := {"file": "p.pck", "sha256": "0".repeat(64), "base": BootPatchScript.base_code(), "code": 1, "confirmed": false, "boots": 0}
		XUpdateInstall._mark_edition(reg)
		var text := JSON.stringify(reg)
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		BootPatchScript.edition = pair[1]
		BootPatchScript.prepare(path)
		check("patch_of_other_edition_ignored " + str(pair), BootPatchScript.apply(path)["reason"] == "不是这个游戏的补丁"
			and FileAccess.get_file_as_string(path) == text)
		BootPatchScript.edition = pair[0]
		check("patch_of_own_edition_goes_on " + str(pair), BootPatchScript.apply(path)["reason"] == "文件不在")
	DirAccess.remove_absolute(path)


func _transfer() -> void:
	var xiyou := XState.new_game_blank()
	xiyou.add_actor(1)
	var tq := XState.new_game_blank()
	tq.add_actor(1)
	tq.flags["tianqi"] = {"rules": 1, "difficulty": "normal", "lineup": []}
	var files := {}
	for row in [["xiyou", "", xiyou], ["qifeng", "qifeng", tq]]:
		as_edition(row[1], false)
		XState.current = row[2]
		check("save " + row[0], XSave.save(1))
		var out := XSaveTransfer.export_text(1)
		files[row[0]] = DIR.path_join(row[0] + ".export")
		check("export " + row[0], out.has("text") and XSaveTransfer.write_file(files[row[0]], str(out.get("text", ""))) == "", out.get("error", ""))
	check("xiyou_export_id_unchanged", FileAccess.get_file_as_string(files["xiyou"]).contains('"org.kyo.xiyou.remake"'))
	as_edition("", false)
	check("xiyou_file_name", XSaveTransfer.file_name(1).begins_with("再刷重制存档01_") and XSaveTransfer.file_name(1, true).begins_with("再刷一把天启篇存档01_") and ReleaseEntry.file_name() == "再刷一把")
	check("xiyou_reads_xiyou", XSaveTransfer.read_import(files["xiyou"]).has("data"))
	check("xiyou_rejects_qifeng", XSaveTransfer.read_import(files["qifeng"]).get("error") == "这不是本游戏的 JSON 存档")
	as_edition("qifeng", false)
	check("qifeng_file_name", XSaveTransfer.file_name(1, true).begins_with("再刷天启篇_启封_存档01_"))
	var got := XSaveTransfer.read_import(files["qifeng"])
	check("qifeng_reads_qifeng", got.has("data") and XSaveTransfer.import_to(2, got.data) == "")
	check("qifeng_rejects_xiyou", XSaveTransfer.read_import(files["xiyou"]).has("error"))
	# 没包外层的裸西游档：读和写两道都拦，原来那格不动
	var before := FileAccess.get_file_as_bytes(XSave.path(2))
	var raw = JSON.parse_string(JSON.stringify(xiyou.to_dict()))
	check("qifeng_rejects_bare_xiyou", XSaveTransfer.import_to(2, raw) == XSaveTransfer.NOT_QIFENG_TEXT and FileAccess.get_file_as_bytes(XSave.path(2)) == before)
	XState.current = null


## 启封包：入口菜单直接跳标题，「新的游戏」进启封开局，没有版本选择
func _title_flow() -> void:
	if not XDB.available():
		return
	as_edition("qifeng")
	get_tree().change_scene_to_file("res://scenes/entry_menu.tscn")
	for i in 8:
		await get_tree().process_frame
	var title := get_tree().current_scene
	check("qifeng_boots_to_title", title != null and title.scene_file_path == TITLE)
	check("qifeng_no_version_select", title.find_child("ReturnToMenu", true, false) == null and title.find_child("XiyouEntry", true, false) == null)
	check("qifeng_title_name", title.find_children("*", "Label", true, false).any(func(l): return l.text == ReleaseEntry.QIFENG_NAME))
	title._on_new_game()
	await get_tree().process_frame
	check("qifeng_new_game_is_tianqi", title.column != null and title.find_children("*", "XTianqiStartPage", true, false).size() == 1)
