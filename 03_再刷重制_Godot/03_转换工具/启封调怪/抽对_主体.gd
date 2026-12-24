extends Node
## T612 前置：抽对主体（由 抽对.gd 在自动加载就绪后再载入）。照游戏的路开战——真地图场景 → start_battle → 战斗场景摆出来，再从场上的敌人读数；和 取数.gd 的旁路开战逐项对。
## 用法同 取数.gd：-- <in.json> <out.json>，in 里 {"jobs": [{..., "diff": 难度键}]}。只读，临时 HOME 跑。
var out := []
var bad := []
var kit


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var cfg = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var K = load("res://tests/lib/tq_save_kit.gd")
	kit = K.new("t612_live")
	load("res://modes/xiyou/core/tianqi_seg_alien.gd").ENABLED = false
	await get_tree().process_frame
	for job in cfg.jobs:
		await _one(K, job)
		print("ONE ", job.key, " 帧 ", Engine.get_process_frames(), " 秒 ", Time.get_ticks_msec() / 1000)
	var f := FileAccess.open(a[1], FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows": out, "errors": bad}))
	f.close()
	kit.teardown()
	print("DUMP_OK")
	get_tree().quit(0)


func _one(K, job: Dictionary) -> void:
	var st = K.new_game(str(job.diff))
	st.set_variable(20, int(job.prog))
	st.map_id = int(job.map)
	var XZ = load("res://modes/xiyou/core/zhenqi.gd")
	var info := {}
	var troop := int(job.troop)
	var sp: Dictionary = job.get("special", {})
	match str(sp.get("kind", "")):
		"xinmo":  # 照闭关页：把烙印推到节点，走 _brand_trial 自己开的那场
			var who = st.battle_members()[0]
			XZ.data(who)
			load("res://modes/xiyou/core/tianqi_brand.gd")._ensure_keys(who)
			who.zhenqi["brand"] = 1000000
			var r: Dictionary = XZ._brand_trial(st, who)
			if not r.has("battle"):
				bad.append([job.key, "闭关页不给打", r])
				return
			troop = int(r.battle)
		"qiyin":
			load("res://modes/xiyou/core/tianqi_qiyin_rule.gd").prepare(str(sp.seal), bool(sp.boss), {})
		"hongjun":
			load("res://modes/xiyou/core/tianqi_summit.gd").prepare_hongjun(st)
	var map = load("res://modes/xiyou/map/map_scene.gd").new()
	get_tree().root.add_child(map)
	for _f in 600:
		await get_tree().process_frame
		if map.player != null and map.map_id == int(job.map) and not map.busy:
			break
	info["map"] = map.map_id
	map.start_battle(troop, false, true)
	var battle = null
	for _f in 1200:
		await get_tree().process_frame
		for c in map.ui.get_children():
			if c is XBattleScene:
				battle = c
		if battle != null and battle.is_node_ready() and battle.logic.enemies.size() > 0 and battle.get("sprites") != null:
			break
	if battle == null:
		bad.append([job.key, "没开起来"])
		map.queue_free()
		return
	for _f in 20:
		await get_tree().process_frame
	var es := []
	for e in battle.logic.enemies:
		es.append({"id": int(e.enemy_id), "name": str(e.data().get("name", "")), "hp": e.mhp, "now": e.hp, "atk": roundi(e.param(2)), "def": roundi(e.param(3)), "mat": roundi(e.param(4)), "mdf": roundi(e.param(5)),
			"agi": roundi(e.param(6)), "out": e.output_scale, "harm": e._passive_cache.get("harmRe", {}).duplicate(), "hidden": bool(e.hidden)})
	out.append({"key": job.key, "diff": job.diff, "map": info.map, "party": battle.logic.actors.size(), "turn": int(battle.logic.turn), "enemies": es})
	XZ.battle = {}
	map.queue_free()
	for _f in 5:
		await get_tree().process_frame
