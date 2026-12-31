extends Node
## 【cc·T1018】普攻被换成技能的人被封时的指令栏截图：--out=<目录>，带窗口跑
const TestEnv = preload("res://tests/xiyou_test_env.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	TestEnv.isolate("t1018_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XGuide.MILESTONE_ENABLED = false
	get_window().size = Vector2i(1280, 720)
	for row in [[54, 272], [60, 2503]]:
		var id := int(row[0])
		seed(1018)
		var s := XTianqi.start_new_game(3, "jianxian", [id])
		XTianqi.take_pending()
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		s.party.assign([id])
		s.battle_slots.assign([id, 0, 0, 0])
		s.map_id = 4
		XState._become_current(s)
		s.actor(id).change_level(75)
		if id == 60:
			s.actor(id).learn_skill(3896)
		s.actor(id).recover_all()
		var b := XBattleScene.new()
		b.setup(4, true, false, XDB.map(5))
		b.logic._state_add(s.actor(id), int(row[1]))
		add_child(b)
		for i in 1200:
			if b.cmd_win != null and b.cmd_win.active:
				break
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		print("SHOT|", id, "|", s.actor(id).attack_skill_id(), "|", s.actor(id).state_ids, "|", b._command_entries(s.actor(id)).map(func(e): return [e.text, e.get("enabled", true)]))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("t1018_sealed_%d.png" % id))
		b.bgm.stop()
		b.queue_free()
		await get_tree().process_frame
	get_tree().quit()
