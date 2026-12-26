extends Node
## T937：本机自选（XTianqi.local_free_pick）能选芙空 181、咩咩子 182、轮回者·里德 183。
## 一、闸门关：三人在候选池、自选池、lineup_ok、抽角色、超强者名单里都没有；
## 二、闸门开：只进自选池（九死起才有），四骑士不放；pool、同种子随机阵容、抽角色、超强者名单、图鉴剪影跟闸门关时一样；没选他们的天启篇档和西游档照旧隐藏；
## 三、标题自选弹窗真点选三人（证道 2＋1）→ 真开局进大厅 → 职业、技能、本命法宝、头像、行走图、战斗图；
## 四、真打两场（助力位不上场，里德换上来再打一场）；五、存盘后冷读（当前档为空，同重开游戏）三人原样还在；
## 六、闸门关着冷读同一份：不崩，三人原样挪进角色仓库（T922 二期改的规则，照五条悟；原来是丢掉），其余人和背包原样；再存、再开闸门能原样取出；七、模拟发行恒为关。
## 带窗口且传 -- --out=<目录> 时另截自选弹窗、三人同队地图、队伍菜单、战斗，1280×720 与 2340×1080 各一张。

const TestEnv := preload("res://tests/xiyou_test_env.gd")
const THREE := [181, 182, 183]
const KNIGHTS := [184, 185, 186, 187]
const KEYS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const SLOT := 4  # 证道局只能存回绑定格
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"

var passed := 0
var total := 0
var out_dir := ""
var flag := ""
var zd_flag := ""
var lineup: Array = []


func _ready() -> void:
	if has_meta("runner"):
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--out="):
				out_dir = arg.substr(6)
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func check(label: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", label, " ", JSON.stringify(detail))


func _scene() -> Node:
	return get_tree().current_scene


func _frames(n := 4) -> void:
	for _i in n:
		await get_tree().process_frame


func _wait(cond: Callable, timeout := 6000) -> bool:
	for _i in timeout:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _map_idle(map_id: int) -> bool:
	var s = _scene()
	return s is XMapScene and s.map_id == map_id and s.player != null and not s.busy


func _touch(path: String, on: bool) -> void:
	if on:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("1")
		f.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _gate(on: bool) -> void:
	_touch(flag, on)


## 同种子随机阵容：五档各 200 次
func _rolls() -> Array:
	var out := []
	for key in KEYS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261225
		for _i in 200:
			out.append(XTianqi.roll_lineup(key, rng))
	return out


func _pools() -> Array:
	return KEYS.map(func(k): return XTianqi.pool(k))


func _none(ids: Array) -> bool:
	return not (THREE + KNIGHTS).any(func(id): return ids.has(id))


func _run() -> void:
	var dir := TestEnv.isolate("xiyou_tianqi_t937_local_pick")
	flag = dir.path_join("free_pick_t937")
	zd_flag = dir.path_join("zhengdao_t937")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XMessageBox.auto = true
	XBattleScene.force_auto = out_dir == ""
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XTianqiPlaceholders.unlock_override = {}
	_gate(false)
	_touch(zd_flag, true)
	XTianqi.local_free_pick_override = flag
	XTianqi.local_zhengdao_override = zd_flag
	Engine.time_scale = 6.0 if out_dir == "" else 1.0
	_pool_rules()
	await _pick_and_open()
	if XState.current != null and THREE.all(func(id): return XState.current.party.has(id)):
		await _battle()
		if _scene() != null:
			_scene().queue_free()  # 收掉大厅再冷读：地图场景不能在当前档为空时跑帧
		await _frames(3)
		_persist()
	_release()
	Engine.time_scale = 1.0
	_gate(false)
	_touch(zd_flag, false)
	XTianqi.local_free_pick_override = ""
	XTianqi.local_zhengdao_override = ""
	XState.current = null
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _pool_rules() -> void:
	XState.current = null
	var w: Array = XTianqi.pool("lianyu")[XTier.WEAK]
	var base_rolls := _rolls()
	var base_pools := _pools()
	var super_ids := XTianqiSkills.ids(XTier.SUPER, true)
	# 一、关
	check("off.pools", base_pools.all(func(p): return p.values().all(func(l): return _none(l))))
	check("off.free_pool_empty", KEYS.all(func(k): return XTianqi.free_pick_pool(k).is_empty()))
	check("off.super_ids", _none(super_ids))
	for id in THREE:
		check("off.%d" % id, not XTianqiPlaceholders.unlocked(id) and XTianqiPlaceholders.hidden(id) and XTianqiSkills.tier_of(id, true) == ""
			and not XTianqi.lineup_ok("lianyu", [id, w[0], w[1], w[2], w[3]]))
	# 二、开
	_gate(true)
	check("on.gate", XTianqi.local_free_pick())
	for i in KEYS.size():
		var fp := XTianqi.free_pick_pool(KEYS[i])
		var sup: Array = fp[XTier.SUPER]
		var want: Array = base_pools[i][XTier.SUPER] + (THREE if i >= 2 else [])
		check("on.free_pool." + KEYS[i], sup == want and fp[XTier.WEAK] == base_pools[i][XTier.WEAK] and fp[XTier.STRONG] == base_pools[i][XTier.STRONG], sup)
	for id in THREE:
		check("on.%d.tier" % id, XTianqiSkills.tier_of(id, true) == XTier.SUPER)
		check("on.%d.lineup" % id, not XTianqi.lineup_ok("xunchang", [id, w[0], w[1], w[2], w[3]]) and not XTianqi.lineup_ok("jianxian", [id, w[0], w[1], w[2], w[3]])
			and XTianqi.lineup_ok("jiusi", [id, w[0], w[1], w[2], w[3]]) and not XTianqi.lineup_ok("jiusi", [w[0], w[1], w[2], w[3], id]))
	check("on.super_cap", not XTianqi.lineup_ok("jiusi", [181, 182, w[0], w[1], w[2]]) and XTianqi.lineup_ok("lianyu", [181, 183, w[0], w[1], w[2]])
		and not XTianqi.lineup_ok("lianyu", [181, 182, 183, w[0], w[1]]) and XTianqi.lineup_ok("zhengdao", [181, 182, w[0], w[1], 183]))
	check("on.knights_closed", KNIGHTS.all(func(id): return not XTianqiPlaceholders.unlocked(id) and not XTianqi.lineup_ok("lianyu", [id, w[0], w[1], w[2], w[3]])))
	check("on.pools_same", _pools() == base_pools)
	check("on.rolls_same", _rolls() == base_rolls)
	check("on.super_ids_same", XTianqiSkills.ids(XTier.SUPER, true) == super_ids)
	# 没选他们的天启篇档：照旧隐藏、抽角色没有、公共事件 17（扫 1～998）不建人
	var s := XTianqi.start_new_game(3, "lianyu", w.slice(0, 5))
	XTianqi.take_pending()
	check("on.unpicked_hidden", THREE.all(func(id): return XTianqiPlaceholders.hidden(id, s) and XImportedBalance.is_disabled_actor(id, s)))
	check("on.draw_pool", _none(XTianqi.draw_pool(s, [XTier.WEAK, XTier.STRONG, XTier.SUPER])))
	var l := XBattleLogic.new()
	l.elite_roll = 100.0
	l.setup(2, s)
	XBattleEventRunner.new(l, XDB.rec("CommonEvents", 17).list).advance()
	check("on.unpicked_no_create", _none(s.actors.keys()), s.actors.keys())
	# 选了一个的：只放这一个，抽角色仍没有另外两个
	s = XTianqi.start_new_game(3, "lianyu", [181, w[0], w[1], w[2], w[3]])
	XTianqi.take_pending()
	check("on.picked_only", not XTianqiPlaceholders.hidden(181, s) and XTianqiPlaceholders.hidden(182, s) and XTianqiPlaceholders.hidden(183, s))
	check("on.picked_draw_pool", _none(XTianqi.draw_pool(s, [XTier.SUPER])))
	check("on.book_silhouette", THREE.all(func(id): return XTianqiPlaceholders.book_silhouette(id, s)))
	# 西游档
	var x := XState.new_game(3, 23, [8, 9, 10])
	XState.current = x
	for id in THREE:
		x.add_actor(id)
	check("on.xiyou_hidden", _none(x.party) and _none(x.actors.keys()) and THREE.all(func(id): return XTianqiPlaceholders.hidden(id, x) and not XActorBook.index_ids().has(id)))
	XState.current = null


# ---- 标题自选 → 开局 ----

func _find(root: Node, n: String) -> Node:
	return root.find_child(n, true, false)


func _pick_and_open() -> void:
	check("enter", GameApp.enter_mode("xiyou"))
	await _wait(func(): return _scene() != null and _scene().has_method("_tq_lineup"), 600)
	var entry := _scene()
	var p := XTianqi.pool("zhengdao")
	lineup = [181, 182, p[XTier.WEAK][0], p[XTier.STRONG][0], 183]
	entry._tq_lineup(SLOT, "zhengdao", [])
	await _frames()
	(_find(entry, "TianqiFreePick") as Button).pressed.emit()
	await _frames()
	var dlg := _find(entry, "TianqiFreePickModal") as XTianqiFreePick
	check("ui.open", dlg != null)
	if dlg == null:
		return
	(_find(dlg, "FreePickTier_super") as Button).pressed.emit()
	await _frames()
	for id in THREE:
		var b := _find(dlg, "FreePickActor_%d" % id) as Button
		var texts := b.find_children("*", "Label", true, false).map(func(n): return n.text) if b != null else []
		check("ui.card.%d" % id, texts.has(XTianqiPlaceholders.name_of(id)) and texts.any(func(t): return t.begins_with("%s · #%d" % [XTier.SUPER, id])), texts)
		check("ui.face.%d" % id, b != null and b.find_children("*", "TextureRect", true, false).any(func(n): return n.texture != null))
	(_find(dlg, "FreePickTier_all") as Button).pressed.emit()
	await _frames()
	for i in lineup.size():
		(_find(dlg, "FreePickSlot%d" % i) as Button).pressed.emit()
		(_find(dlg, "FreePickActor_%d" % lineup[i]) as Button).pressed.emit()
	await _frames()
	check("ui.picked", dlg._picked == lineup, dlg._picked)
	if out_dir != "":
		(_find(dlg, "FreePickTier_super") as Button).pressed.emit()
		var sc := _find(dlg, "FreePickScroll") as ScrollContainer
		await _shots("自选弹窗", func():
			await _frames(4)
			sc.scroll_vertical = 100000)
	var ok_btn := _find(dlg, "FreePickApply") as Button
	check("ui.apply_enabled", not ok_btn.disabled)
	ok_btn.pressed.emit()
	await _frames()
	XMessageBox.auto_answers = ["自选测试"]
	(_find(entry, "TianqiConfirm") as Button).pressed.emit()
	var s := XState.current
	var reached := await _wait(func(): return _map_idle(4) and s.self_switch(4, 20, "A"), 20000)
	check("open.hall", reached)
	check("open.party", s.party == lineup and s.battle_slots == lineup, [s.party, s.battle_slots])
	if not reached:
		return
	var want := {181: [XTianqiFukong.CLASS_FUKONG, 8121, "TianqiFukong"], 182: [XTianqiFukong.CLASS_MIEMIEZI, 8124, "TianqiMiemiezi"], 183: [XTianqiReid.CLASS, 8002, ""]}
	for id in THREE:
		var a := s.actor(id)
		var learn := []
		if id == 183:
			learn = [11701, 11710]
		else:
			learn = XTianqiFukong.learn_table_for(XTianqiFukong.form_of(a)).filter(func(r): return int(r.get("level", 1)) <= 1).map(func(r): return int(r.skillId))
		check("open.%d.class" % id, a.class_id == want[id][0], a.class_id)
		check("open.%d.skills" % id, not learn.is_empty() and learn.all(func(k): return a.skill_ids.has(k)), [learn, a.skill_ids])
		check("open.%d.relic" % id, _bases(a).has(want[id][1]), _bases(a))
		check("open.%d.bound" % id, XTianqiJinran.bound_item(s, id) != null)
		var r := XDB.rec("Actors", id)
		for pair in [["faces", "faceName"], ["characters", "characterName"], ["sv_actors", "battlerName"]]:
			var path := XDB.img_path(pair[0], str(r.get(pair[1], "")))
			check("open.%d.%s" % [id, pair[0]], path != "" and ResourceLoader.exists(path) and (want[id][2] == "" or path.contains(want[id][2])), path)
	await _wait(func(): return _map_idle(4), 2000)
	if out_dir != "":
		s.followers_visible = true
		await _shots("三人同队地图", func():
			_scene().queue_free()
			await _frames(2)
			get_tree().change_scene_to_file(MAP_SCENE)
			await _wait(func(): return _map_idle(4), 3000)
			var m := _scene() as XMapScene
			m.set_followers_visible(true)
			for d in [2, 2, 2, 2, 6, 6]:  # 走几步，跟随者排开
				m.player.move_straight(d)
				await _wait(func(): return not m.player.is_moving() and not m.followers.any(func(f): return f.is_moving()), 300)
			await get_tree().create_timer(9.0).timeout)  # 等进图提示散掉


func _bases(a: XActor) -> Array:
	return a.raw_equip_list().filter(func(e): return e is Dictionary and str(e.get("kind", "")) == "armor").map(func(e): return int(e.get("base", 0)))


# ---- 战斗 ----

func _battle() -> void:
	var s := XState.current
	for id in s.party:
		s.actor(id).change_level(60)
		s.actor(id).recover_all()
	# 助力位不上场：第一场芙空＋咩咩子，第二场把咩咩子换到助力位、里德上场
	var swapped := [lineup[0], lineup[4], lineup[2], lineup[3], lineup[1]]
	if out_dir != "":
		_scene().queue_free()
		await _frames(2)
		await _shots("队伍菜单", func():
			_drop_children()
			var menu := XMenu.new()
			add_child(menu)
			await _frames(20))
		_drop_children()
	for row in [["战斗", lineup, [181, 182]], ["战斗_里德上场", swapped, [181, 183]]]:
		s.battle_slots = row[1].duplicate()
		for id in s.party:
			s.actor(id).recover_all()
		if out_dir != "":
			await _shots(row[0], func():
				_drop_children()
				var sb := _new_battle()
				await _wait(func(): return sb.cmd_win != null, 600)
				await _frames(30))
			_drop_children()
			continue
		var b := _new_battle()
		var got := []
		b.finished.connect(func(r): got.append(r))
		var fielded: Array = b.logic.actors.map(func(a): return int(a.actor_id))
		check(row[0] + ".fielded", row[2].all(func(id): return fielded.has(id)), fielded)
		check(row[0] + ".can_act", THREE.all(func(id): return not XImportedBalance.is_disabled_actor(s.actor(id))))
		await _wait(func(): return not got.is_empty(), 30000)
		check(row[0] + ".won", got == [0], got)
		b.queue_free()
		await _frames()
	s.battle_slots = lineup.duplicate()


func _drop_children() -> void:
	for c in get_children():
		c.queue_free()


func _new_battle() -> XBattleScene:
	var b := XBattleScene.new()
	b.setup(2, true, false, {"specifyBattleback": true, "battleback1Name": "DemonCastle1", "battleback2Name": "DemonCastle1"})
	add_child(b)
	return b


# ---- 存读 ----

func _digest(s: XState, ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		var a: XActor = s.actors.get(id)
		if a == null:
			out[id] = null
			continue
		var sk := a.skill_ids.duplicate()
		sk.sort()
		out[id] = [a.class_id, a.level, a.exp_total, sk, a.raw_equip_list().map(func(e): return str(e.get("instanceId", "")) if e is Dictionary else ""), a.mhp]
	return out


func _cold(slot: int) -> XState:
	XState.current = null
	return XState.current if XSave.load_slot(slot) else null


func _persist() -> void:
	var s := XState.current
	var others := lineup.filter(func(id): return not THREE.has(id))
	var bag := s.gear.size()
	var want := _digest(s, lineup)
	check("save.write", XSave.save(SLOT))
	var origin := FileAccess.get_file_as_bytes(XSave.path(SLOT))
	var t := _cold(SLOT)
	check("load_on.loaded", t != null)
	if t == null:
		return
	check("load_on.party", t.party == lineup and t.battle_slots == lineup, [t.party, t.battle_slots])
	check("load_on.warehouse_empty", _none(t.saved_actors), t.saved_actors)
	var got := _digest(t, lineup)
	for id in lineup:
		check("load_on.same.%d" % id, got[id] == want[id], [want[id], got[id]])
	# 六、关着读
	_gate(false)
	t = _cold(SLOT)
	check("load_off.loaded", t != null)
	if t == null:
		return
	check("load_off.three_parked", t.party == others and THREE.all(func(id): return t.saved_actors.count(id) == 1) and _digest(t, THREE) == _digest_of(want, THREE) and others.all(func(id): return t.battle_slots.has(id)) and _none(t.battle_slots), [t.party, t.battle_slots])
	check("load_off.others_same", _digest(t, others) == _digest_of(want, others), [_digest(t, others), _digest_of(want, others)])
	check("load_off.bag_same", t.gear.size() == bag, [bag, t.gear.size()])
	var parked := XActorWarehouse.list(t, false)
	check("load_off.warehouse_grey", THREE.all(func(id): return parked.has(id) and not XActorWarehouse.enabled(id) and XActorWarehouse.withdraw(t, parked.find(id)) == "disabled"), parked)
	check("load_off.members_ok", t.members().size() == others.size() and t.battle_members().size() == others.size())
	# 关着没存：原档不动，开回来三人还在
	_gate(true)
	t = _cold(SLOT)
	check("reopen_unsaved.back", t.party == lineup and _digest(t, lineup) == want)
	# 关着又存了：三人连等级装备留在角色仓库，开回来原样取出
	_gate(false)
	t = _cold(SLOT)
	check("load_off.resave", XSave.save(SLOT))
	_gate(true)
	t = _cold(SLOT)
	check("reopen_saved.party", t != null and t.party == others)
	var stored := XActorWarehouse.list(t, false)
	check("reopen_saved.in_warehouse", THREE.all(func(id): return stored.has(id)), stored)
	check("reopen_saved.withdraw", THREE.all(func(id): return XActorWarehouse.withdraw(t, XActorWarehouse.list(t, false).find(id)) == "ok" and t.party.has(id)))
	check("reopen_saved.same", _digest(t, THREE) == _digest_of(want, THREE), [_digest(t, THREE), _digest_of(want, THREE)])
	# 法宝脱在背包里时关着读、存、再开
	var f := FileAccess.open(XSave.path(SLOT), FileAccess.WRITE)
	f.store_buffer(origin)
	f.close()
	t = _cold(SLOT)
	var a := t.actor(183)
	var slot := a.equips.find_custom(func(e): return e is Dictionary and int(e.get("base", 0)) == 8002)
	t.gear.append(a.equips[slot])
	a.equips[slot] = null
	check("bag.save", XSave.save(SLOT))
	_gate(false)
	t = _cold(SLOT)
	check("bag.load_off", t != null and t.gear.any(func(e): return int(e.get("base", 0)) == 8002))
	check("bag.rec_kept", str(XDB.rec("Armors", 8002).get("name", "")) != "")
	check("bag.off_pages", XTianqiSave.held_gear(t).size() > 0 and XSave.save(SLOT))
	_gate(true)
	# 五条悟 180 走同一条冷读链：解锁了也不能被当成停用挪出队
	var gojo_was := XGojo.unlock_override
	XGojo.unlock_override = 1
	t = _cold(SLOT)
	XTianqi._joining = true
	t.add_actor(XGojo.ACTOR)
	XTianqi._joining = false
	var had := t.party.has(XGojo.ACTOR)
	XSave.save(SLOT)
	t = _cold(SLOT)
	check("gojo.cold_load_kept", had and t.party.has(XGojo.ACTOR) and not t.saved_actors.has(XGojo.ACTOR), [had, t.party, t.saved_actors])
	XGojo.unlock_override = gojo_was


func _digest_of(d: Dictionary, ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		out[id] = d[id]
	return out


# ---- 发行 ----

func _release() -> void:
	_gate(true)
	var w: Array = XTianqi.pool("lianyu")[XTier.WEAK]
	var closed := func() -> bool:
		for id in THREE:
			if XTianqiPlaceholders.unlocked(id) or not XTianqiPlaceholders.hidden(id) or XTianqiSkills.tier_of(id, true) != "" or XTianqi.lineup_ok("lianyu", [id, w[0], w[1], w[2], w[3]]):
				return false
		return XTianqi.free_pick_pool("lianyu").is_empty()
	check("release.control_open", not closed.call())
	ReleaseEntry.simulate_release = true
	check("release.simulated", closed.call())
	ReleaseEntry.simulate_release = false
	XTianqi.simulate_release_feature = true
	check("release.feature", closed.call())
	XTianqi.simulate_release_feature = false
	XTianqi.local_free_pick_override = ""
	check("release.test_scene", closed.call())
	XTianqi.local_free_pick_override = flag


# ---- 截图 ----

func _shots(tag: String, prepare: Callable) -> void:
	for v in [["电脑", 1280, 720, 0], ["手机", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		get_window().size = Vector2i(v[1], v[2])
		await _frames(6)
		await prepare.call()
		await _frames(10)
		await RenderingServer.frame_post_draw
		var file := out_dir.path_join("%s_%s.jpg" % [tag, v[0]])
		check("shot.%s.%s" % [tag, v[0]], get_viewport().get_texture().get_image().save_jpg(file, 0.92) == OK, file)
