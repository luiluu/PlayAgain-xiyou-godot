extends Node
## T876 量数辅助：导出全部状态在启封档（或 --xiyou 西游档）里的生效记录，供扫「限时却带永久标记」与改前改后比对。
## 用法：godot --headless --path . res://tests/virtual_player/t876_state_dump.tscn -- --out=<文件> [--table=Skills] [--xiyou]
const Kit := preload("res://tests/lib/tq_save_kit.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var kit := Kit.new("t876_state_dump")
	var out_path := ""
	var tianqi := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		elif a == "--xiyou":
			tianqi = false
	var s := XState.new_game(XTianqi.legacy_of("lianyu"), 1, [])
	if tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "lianyu", "lineup": [1]}
	XState._become_current(s)
	var table := "States"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--table="):
			table = a.trim_prefix("--table=")
	var rows := {}
	for id in range(1, 11200):
		var r := XDB.rec(table, id)
		if not r.is_empty():
			rows[str(id)] = r
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, "", true))
	f.close()
	kit.teardown()
	print("T876_DUMP tianqi=%s active=%s n=%d" % [tianqi, XTianqi.active(s), rows.size()])
	get_tree().quit(0)
