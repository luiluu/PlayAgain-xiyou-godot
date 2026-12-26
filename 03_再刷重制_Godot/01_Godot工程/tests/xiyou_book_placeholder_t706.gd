extends Node
## T706 启封图鉴：占位角色（181～187）未解锁只露名字＋剪影，解锁或本机测试模式全貌；西游档图鉴不列。
## 三态：未解锁／已解锁（unlock_override）／测试模式（XTestMode，临时解锁与状态文件）；另查西游档零改动、开关回退、仓库列表不变。
var passed := 0
var total := 0


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok: passed += 1
	else: print("FAIL ", tag, " ", JSON.stringify(detail))


func _ready() -> void:
	_run.call_deferred()


func _tianqi_state() -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	return s


func _tm(on: bool) -> void:
	var dir := "user://t706_testmode"
	DirAccess.make_dir_recursive_absolute(dir)
	XTestMode.unlock_override = dir + "/unlock"
	XTestMode.state_override = dir + "/state_%s" % ("on" if on else "off")
	for p in [XTestMode.unlock_override, XTestMode.state_override]:
		DirAccess.remove_absolute(p)
	var f := FileAccess.open(XTestMode.unlock_override, FileAccess.WRITE)
	f.store_string("1")
	f.close()
	if on:
		var g := FileAccess.open(XTestMode.state_override, FileAccess.WRITE)
		g.store_string("1")
		g.close()


func _tm_off_locked() -> void:
	XTestMode.unlock_override = "user://t706_testmode/none"
	XTestMode.state_override = "user://t706_testmode/none_state"
	DirAccess.remove_absolute(XTestMode.unlock_override)


func _cleanup() -> void:
	for p in ["user://t706_testmode/unlock", "user://t706_testmode/state_on", "user://t706_testmode/state_off"]:
		DirAccess.remove_absolute(p)
	XTestMode.unlock_override = ""
	XTestMode.state_override = ""
	XTianqiPlaceholders.unlock_override = {}


func _run() -> void:
	var ids7 := [181, 182, 183, 184, 185, 186, 187]
	_tm_off_locked()
	# ---- 西游档：图鉴不列占位（零改动）
	var sx := XState.new_game_blank()
	XState.current = sx
	var base := XActorBook.index_ids()
	for id in ids7:
		check("xiyou.not_listed.%d" % id, not base.has(id))
	check("xiyou.not_in_book", not XTianqiPlaceholders.in_book(181))
	check("xiyou.not_silhouette", not XTianqiPlaceholders.book_silhouette(181))
	# ---- 天启篇 ① 未解锁：目录里有，剪影态
	var st := _tianqi_state()
	var ids := XActorBook.index_ids()
	for id in ids7:
		check("locked.listed.%d" % id, ids.has(id))
		check("locked.silhouette.%d" % id, XTianqiPlaceholders.book_silhouette(id))
		var ops := XActorBook.status_ops(id, func(s, size): return 10.0 * s.length())
		var texts := ops.map(func(o): return JSON.stringify(o))
		var joined := "|".join(texts)
		check("locked.ops_name.%d" % id, joined.contains(XTianqiPlaceholders.name_of(id)), joined)
		check("locked.ops_small.%d" % id, ops.size() == 2 + (0 if id > 182 else (1 if id == 181 else 2)), ops.size())   # 只有名字＋说明（芙空、咩咩子另有解锁条件，T922：旧界面一行、两行），没有数值、技能
		var inf := XSkinBookPage.actor_info(id)
		check("locked.skin_info.%d" % id, bool(inf.get("silhouette", false)) and not inf.has("params") and not inf.has("cols"), inf.keys())
		var row := XSkinBookPage.actor_row(id, 0)
		check("locked.row_text.%d" % id, str(row.text) == XTianqiPlaceholders.name_of(id), row)
	# 目录顺序：占位在最后一段，原有角色不受影响
	var base_t: Array = ids.filter(func(i): return not ids7.has(i))
	check("locked.others_same", base_t.size() == ids.size() - 7, [base_t.size(), ids.size()])
	# 图鉴 ok()：剪影不进技能详情
	var book := XActorBook.new()
	add_child(book)
	await get_tree().process_frame
	book.select(ids.find(181))
	book.ok()
	check("locked.no_skills_page", book.mode == "index", book.mode)
	# R1：181／182 走专属图集，183 起仍用占位模板
	check("sheet.181", str(XActorBook.sprite_spec(181).get("key", "")) == "TianqiFukong_SV", XActorBook.sprite_spec(181))
	check("sheet.182", str(XActorBook.sprite_spec(182).get("key", "")) == "TianqiMiemiezi_SV", XActorBook.sprite_spec(182))
	check("sheet.183_template", str(XActorBook.sprite_spec(183).get("key", "")) == "Actor11_1", XActorBook.sprite_spec(183))
	# 仓库列表不受影响（还是隐藏）
	check("locked.warehouse_hidden", XImportedBalance.is_hidden_actor(181) and XTianqiPlaceholders.hidden(181))
	# ---- ② 已解锁：全貌
	XTianqiPlaceholders.unlock_override = {181: true}
	check("unlocked.not_silhouette", not XTianqiPlaceholders.book_silhouette(181))
	check("unlocked.others_still_silhouette", XTianqiPlaceholders.book_silhouette(182))
	var ops_u := XActorBook.status_ops(181, func(s, size): return 10.0 * s.length())
	check("unlocked.full_ops", ops_u.size() > 5, ops_u.size())
	var inf_u := XSkinBookPage.actor_info(181)
	check("unlocked.skin_full", not bool(inf_u.get("silhouette", false)) and inf_u.has("params"), inf_u.keys())
	XTianqiPlaceholders.unlock_override = {}
	# ---- ③ 测试模式：全部全貌；关掉回剪影；仓库仍隐藏
	_tm(true)
	check("testmode.on", XTestMode.enabled())
	for id in ids7:
		check("testmode.full.%d" % id, not XTianqiPlaceholders.book_silhouette(id) and XTianqiPlaceholders.in_book(id))
	check("testmode.listed", XActorBook.index_ids().has(187))
	var ops_t := XActorBook.status_ops(183, func(s, size): return 10.0 * s.length())
	check("testmode.full_ops", ops_t.size() > 5, ops_t.size())
	check("testmode.warehouse_still_hidden", XTianqiPlaceholders.hidden(183))
	_tm(false)
	check("testmode.off_silhouette", XTianqiPlaceholders.book_silhouette(183))
	# 测试模式开着但西游档：仍不列
	_tm(true)
	XState.current = sx
	check("testmode.xiyou_not_listed", not XActorBook.index_ids().has(181))
	check("sheet.xiyou_untouched", str(XActorBook.sprite_spec(181).get("key", "")) != "TianqiFukong_SV")
	# 开关回退：ENABLED=false 回没有这七个号
	XState.current = st
	XTianqiPlaceholders.ENABLED = false
	check("off.not_in_book", not XTianqiPlaceholders.in_book(181) and not XTianqiPlaceholders.book_silhouette(181))
	XTianqiPlaceholders.ENABLED = true
	book.queue_free()
	_cleanup()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
