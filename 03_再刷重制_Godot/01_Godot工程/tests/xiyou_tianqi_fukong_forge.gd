extends Node
## T920 铁匠给天赫龙核升阶专项（设计 v0.2 第 2.2 节、第六节卡三；文字 T930 第三节）：
## 1) 选路锁死：选过后接口改不动、铁匠不再列、存读档一样；测试口子在发行构建里无效；35 级不自动变；
## 2) 两条路各走一遍：实例号、等级、经验、品阶、词条、宝珠、锁定不变，只扣一块零件，技能整套换；穿着／在背包都行；
## 3) 确认框默认停「取消」，取消、返回键、点框外都不扣；连点「确认」只算一次；演出中途关掉、跳过、读档都不丢；
## 4) 不在队、级数不够、倒下、龙核在仓库／没了、零件没有／在仓库，各一句提示，什么都不动；
## 5) 进阶页指路；选定后稀有料不掉、配方不列；奈叶那条照旧；西游档、没开放时不出现。

const G := preload("res://modes/xiyou/core/tianqi_fukong_forge.gd")
const P := preload("res://modes/xiyou/core/tianqi_fukong_parts.gd")
const L := preload("res://modes/xiyou/core/tianqi_fukong_relic.gd")
const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const JF := preload("res://modes/xiyou/core/tianqi_jinran_forge.gd")
const F := preload("res://modes/xiyou/core/tianqi_fukong.gd")
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const KEEP := ["instanceId", "level", "exp", "jinran", "augmentSlots", "augmentSlotItems"]

var passed := 0
var total := 0


## 铁匠对话的宿主：picks 依次作答（按文字找选项），said 记说过的话
class Host extends Control:
	var picks: Array = []
	var asked: Array = []
	var said: Array = []

	func show_text_with_choices(_face: String, _index: int, lines: Array, options: Array, cancel: int) -> int:
		asked.append({"lines": lines, "options": options, "cancel": cancel})
		var want = picks.pop_front()
		return cancel if want == null else options.find(want)

	func show_text(_face: String, _index: int, lines: Array) -> void:
		said.append_array(lines)

	func page() -> XTianqiAwakenPage:
		for c in get_children():
			if c is XTianqiAwakenPage and not c.is_queued_for_deletion():
				return c
		return null


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_fukong_forge")
	XMessageBox.auto = true
	XTianqiFukong.clear_cache()
	XTianqiPlaceholders.unlock_override = {181: true}
	F.test_free_route = false
	_test_lock()
	await _test_routes()
	await _test_cancel()
	await _test_reasons()
	_test_after()
	_test_advance_page()
	_test_nanoha()
	_test_hidden()
	XTianqiPlaceholders.unlock_override = {}
	XState.current = null
	for sp in XSound._players:   # 音效还在播就退出会报资源没释放
		if is_instance_valid(sp):
			sp.stop()
	await get_tree().create_timer(0.5, true, false, true).timeout
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 工具 ----

func _join(s: XState, id: int) -> void:
	XTianqi._joining = true
	s.add_actor(id)
	XTianqi._joining = false


func _state(level := 50, parts := true) -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	s.party.assign([w[0]])
	_join(s, 181)
	s.actor(181).change_level(level)
	s.actor(181).recover_all()
	if parts:
		s.gain_item(P.STAR_FIRE, 1)
		s.gain_item(P.VEIN_BONE, 1)
	return s


func _reload(s: XState) -> XState:
	var t := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState.current = t
	J.after_load(t)
	return t


func _js(v) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)), "", true)


func _keep(item) -> String:
	var d := {}
	for k in KEEP:
		d[k] = item.get(k)
	return _js(d)


func _parts(s: XState) -> Array:
	return [s.item_count(P.STAR_FIRE), s.item_count(P.VEIN_BONE)]


## 没动过：路线、零件、龙核样子
func _untouched(s: XState) -> bool:
	var core = J._bound_source(s, 181)
	return F.route_of(s) == "base" and _parts(s) == [1, 1] and (core == null or int(core.base) == L.CORE)


func _unwear(s: XState) -> Dictionary:
	var it: Dictionary = J.bound_item(s, 181)
	XEquipment.change(s, s.actor(181), s.actor(181).equips.find_custom(func(e): return is_same(e, it)), null)
	return it


func _key(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func _click(at: Vector2, down: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	return e


## 走完铁匠选单到弹确认框
func _open(s: XState, route: String) -> Host:
	var h := Host.new()
	h.size = Vector2(1280, 720)
	add_child(h)
	h.picks = [G.LABEL, G.route_label(s, route)]
	JF.run(h, s, null)
	await get_tree().process_frame
	return h


# ---- 1. 锁死 ----

func _test_lock() -> void:
	for route in ["red", "alien"]:
		var s := _state()
		var a := s.actor(181)
		check("no_auto_" + route, F.form_of(a) == "fukong_base" and F.route_of(s) == "base")
		check("smith_takes_fukong_only_" + route, JF.offers(s).is_empty() and G.offered(s) and JF.intercepts(s, JF.MAP, JF.EVENT_ID))
		check("lock_first_" + route, F.set_fukong_route(a, route) and F.route_of(s) == route)
		var other := "alien" if route == "red" else "red"
		var skills: Array = a.skill_ids.duplicate()
		for to in [other, "base", "nope"]:
			check("lock_%s_to_%s" % [route, to], not F.set_fukong_route(a, to) and F.route_of(s) == route and a.skill_ids == skills)
		check("lock_same_ok_" + route, F.set_fukong_route(a, route))
		var t := _reload(s)
		check("lock_reload_" + route, F.route_of(t) == route and not F.set_fukong_route(t.actor(181), other) and F.route_of(t) == route)
		check("lock_not_offered_" + route, not G.offered(t) and not JF.intercepts(t, JF.MAP, JF.EVENT_ID))
		check("lock_upgrade_refused_" + route, G.upgrade(t, other).has("error") and _parts(t) == [1, 1])
		check("lock_same_upgrade_refused_" + route, G.upgrade(t, route).has("error") and _parts(t) == [1, 1])  # 同一条路再升一次也不许扣零件
		F.test_free_route = true
		ReleaseEntry.simulate_release = true
		check("release_ignores_test_hatch_" + route, not F.set_fukong_route(t.actor(181), other) and F.route_of(t) == route)
		ReleaseEntry.simulate_release = false
		check("test_hatch_" + route, F.set_fukong_route(t.actor(181), other) and F.route_of(t) == other)
		F.test_free_route = false


# ---- 2. 两条路 ----

func _test_routes() -> void:
	for route: String in ["red", "alien"]:
		for worn: bool in [true, false]:
			var tag := "%s_%s" % [route, "worn" if worn else "bag"]
			var s := _state()
			var core: Dictionary = J.bound_item(s, 181)
			core.level = 37
			core.exp = 123
			core.jinran.tier = 3
			core.augmentSlots = ["防具宝珠", "防具宝珠"]
			core.augmentSlotEnable = [true, true]
			core.augmentSlotItems = [XOrbs.NONE, XOrbs.NONE]
			XOrbs.install_to_slot(core, XDB.rec("Items", 451), 0)
			if not worn:
				_unwear(s)
			XItemMarks.toggle_lock(s, core)
			var keep := _keep(core)
			var others: Array = s.actor(181).skill_ids.filter(func(id): return not F.ALL_FUKONG_SKILLS.has(id))
			var h := await _open(s, route)
			check("menu_" + tag, h.asked.size() == 2 and h.asked[0].options == [JF.SHOP, G.LABEL, JF.LEAVE]
				and h.asked[1].options == ["坠星火（红光）", "黑脉翼骨（异化）", "返回"] and h.asked[1].cancel == 2, h.asked)
			check("warn_" + tag, str(h.asked[1].lines[0]).contains("这一锤落下便不可逆转，可想好了？"), h.asked[1].lines)
			var pg := h.page()
			check("dialog_" + tag, pg != null and pg.dlg != null and pg.dlg.danger and pg.dlg.index == 1 and pg.dlg.buttons.map(func(b): return b.text) == ["确认", "取消"]
				and pg.dlg.title == "为「天赫龙核」装入%s？" % G.part_name(route) and pg.dlg.body.begins_with("选定后不可更换。")
				and pg.dlg.body.contains("坠星火（红光）") and pg.dlg.body.contains("黑脉翼骨（异化）") and pg.dlg.body.contains("切换为%s路线" % G.ROUTE_NAME[route]))
			check("nothing_before_confirm_" + tag, _untouched(s))
			var d := pg.dlg
			d.select(0)
			d.activate(0)
			d.activate(0)   # 连点
			pg._chosen(0)
			var left := [0, 1] if route == "red" else [1, 0]
			check("once_" + tag, _parts(s) == left and F.route_of(s) == route, _parts(s))
			check("form_" + tag, is_same(G._core(s), core) and int(core.base) == L.FORM_OF_ROUTE[route] and _keep(core) == keep and XItemMarks.is_locked(s, core) and str(core.augmentSlotItems[0]) == "item 451", [core.base, keep, _keep(core)])
			check("worn_" + tag, s.actor(181).raw_equip_list().any(func(e): return is_same(e, core)) == worn and L.wears(s.actor(181), int(core.base)) == worn)
			var want: Array = F.learn_table_for("fukong_" + route).filter(func(r): return int(r.level) <= 50).map(func(r): return int(r.skillId))
			var now: Array = s.actor(181).skill_ids.filter(func(id): return F.ALL_FUKONG_SKILLS.has(id))
			want.sort()
			now.sort()
			check("skills_" + tag, now == want and s.actor(181).skill_ids.filter(func(id): return not F.ALL_FUKONG_SKILLS.has(id)) == others, now)
			# 演出刚开始就读档（切后台、关窗口）：结果已在存档里
			check("show_open_" + tag, pg.show_layer != null and pg.show_layer.skills.size() == want.size())
			var t := _reload(s)
			check("mid_show_reload_" + tag, F.route_of(t) == route and _parts(t) == left and _js(J.bound_item(t, 181)) == _js(core) and not G.offered(t))
			XState.current = s
			pg.show_layer.t = 0.1
			pg.handle_input(_key("ui_accept"))
			check("skip_to_card_" + tag, pg.show_layer.finished() and not pg._done)
			pg.handle_input(_key("ui_cancel"))
			check("closed_" + tag, pg._done and _parts(s) == left)
			await get_tree().process_frame
			check("page_gone_" + tag, h.page() == null)
			h.queue_free()


# ---- 3. 取消 ----

func _test_cancel() -> void:
	var s := _state()
	var h := await _open(s, "red")
	var pg := h.page()
	pg.handle_input(_key("ui_accept"))   # 默认停在取消：直接按确定＝取消
	check("default_is_cancel", pg._done and _untouched(s))
	h.queue_free()
	h = await _open(s, "alien")
	pg = h.page()
	pg.handle_input(_key("ui_cancel"))   # 返回键、手机返回键都是这个动作
	check("back_key", pg._done and _untouched(s))
	h.queue_free()
	h = await _open(s, "red")
	pg = h.page()
	var out_dlg := pg.dlg
	var out_pts := [Vector2(5, 5), out_dlg.panel_rect().position + Vector2(20, 20)]
	for at in out_pts:
		if pg.dlg == null:
			break
		out_dlg._gui_input(_click(at, true))
		if pg.dlg == null:
			break
		out_dlg._gui_input(_click(at, false))
	check("click_outside", pg.dlg != null and not pg._done and _untouched(s))
	if pg.dlg != null:
		var bt := pg.dlg.button_rect(1).get_center()
		pg.dlg._gui_input(_click(bt, true))
		pg.dlg._gui_input(_click(bt, false))
	check("click_cancel", pg._done and _untouched(s))
	h.queue_free()
	# 「确认」要先选中再点一次；第三下、第四下已没有确认框
	h = await _open(s, "red")
	pg = h.page()
	var dlg := pg.dlg
	var yes := dlg.button_rect(0).get_center()
	dlg._gui_input(_click(yes, true))
	dlg._gui_input(_click(yes, false))
	check("first_click_selects", _untouched(s) and dlg.index == 0)
	for i in 3:
		dlg._gui_input(_click(yes, true))
		dlg._gui_input(_click(yes, false))
	check("clicks_once", _parts(s) == [0, 1] and F.route_of(s) == "red")
	pg.close()   # 不关就放掉宿主，铁匠那段协程会一直挂着
	h.queue_free()
	# 铁匠选单里返回、离开
	s = _state()
	for picks in [[JF.LEAVE], [G.LABEL, G.BACK], [G.LABEL, null]]:
		h = Host.new()
		add_child(h)
		h.picks = picks
		await JF.run(h, s, null)
		check("menu_back_%s" % [picks], h.page() == null and h.said.is_empty() and _untouched(s))
		h.queue_free()


# ---- 4. 提示 ----

func _test_reasons() -> void:
	var cases := {
		"not_in_party": [func(s): s.party.erase(181), "芙空不在队伍中", ""],
		"level_34": [func(s): s.actor(181).change_level(34), "芙空 35 级以后再来", ""],
		"down": [func(s): s.actor(181).hp = 0, "芙空已倒下，恢复后再来", ""],
		"core_stored": [func(s): _store_core(s), "请先从仓库取出「天赫龙核」", ""],
		"core_gone": [func(s): s.lose_gear(_unwear(s), false), "没有找到「天赫龙核」", ""],
		"no_part": [func(s): s.gain_item(P.STAR_FIRE, -1), "未持有「坠星火」，可在工坊「打造」中制作", "坠星火（红光）（未持有）"],
		"part_stored": [func(s): _store_part(s), "请先从仓库取出「坠星火」", "坠星火（红光）"],
	}
	for k in cases:
		var s := _state()
		cases[k][0].call(s)
		check("still_listed_" + k, G.offered(s))
		var before := [F.route_of(s), _parts(s), s.actor(181).skill_ids.duplicate()]
		var h := Host.new()
		add_child(h)
		h.picks = [G.LABEL] + ([cases[k][2]] if cases[k][2] != "" else [])
		await JF.run(h, s, null)
		check("say_" + k, h.said.size() == 1 and str(h.said[0]).contains(str(cases[k][1]) + "。") and h.page() == null, [h.said, h.asked])
		check("refuse_" + k, G.upgrade(s, "red").get("error", "") == cases[k][1] and [F.route_of(s), _parts(s), s.actor(181).skill_ids] == before)
		h.queue_free()
	# 35 级整就行；只有一块也行
	var s35 := _state(35)
	s35.gain_item(P.VEIN_BONE, -1)
	check("level_35_ok", G.upgrade(s35, "red").has("ok") and F.form_of(s35.actor(181)) == "fukong_red")
	# 取出来就能升
	var sw := _state()
	_store_core(sw)
	var kept := _keep(J._bound_source(sw, 181))
	XWarehouse.withdraw(sw, "armor", XWarehouse.stored(sw, "armor")[0].rec)
	check("after_withdraw", G.upgrade(sw, "alien").has("ok") and int(J.bound_item(sw, 181).base) == L.CORE_VEIN and _keep(J.bound_item(sw, 181)) == kept, G.reason(sw))


func _store_core(s: XState) -> void:
	XWarehouse.create(s, "<仓库:999>")
	XWarehouse.deposit(s, "armor", _unwear(s))


func _store_part(s: XState) -> void:
	XWarehouse.create(s, "<仓库:999>")
	XWarehouse.deposit(s, "item", XDB.rec("Items", P.STAR_FIRE))


# ---- 5. 选定之后、进阶页 ----

func _test_after() -> void:
	for route in ["red", "alien"]:
		var s := _state()
		check("recipes_before_" + route, XCrafting.recipes().any(func(r): return int(r.id) == P.RECIPE_STAR))
		G.upgrade(s, route)
		XTianqiSave.section(s, "fukong")["prog"] = P.POINT_CAP - 1
		s.set_variable(XDungeon.VAR_INSIDE, 1)
		s.set_variable(XDungeon.VAR_TIER, 4)
		s.map_id = P.MAP
		XDungeon.battle_finished(P.LAST_TROOP, 0, P.MAP)
		check("no_drop_after_" + route, s.item_count(P.RED_SOURCE) == 0 and s.item_count(P.ALIEN_SOURCE) == 0 and P.progress(s) == P.POINT_CAP - 1)
		check("no_recipe_after_" + route, not XCrafting.recipes().any(func(r): return int(r.id) in [P.RECIPE_STAR, P.RECIPE_VEIN]))
		var left := P.VEIN_BONE if route == "red" else P.STAR_FIRE
		check("spare_part_kept_" + route, s.item_count(left) == 1 and not XItemMarks.can_sell(XDB.rec("Items", left)))


func _card(s: XState, skin := true) -> Array:
	XUiSkin.FORCE = skin
	var pg := XActorAdvancedScene.new()
	add_child(pg)
	pg._select(s.party.find(181))
	var out := [pg.skin_card(), pg.skin_center_data(), pg.skin.roster.rows[pg.index] if pg.skin != null and "rows" in pg.skin.roster else {}]
	pg.ok()
	out.append(pg.mode)
	pg.free()
	return out


func _test_advance_page() -> void:
	var s := _state(20, false)
	var c := _card(s)
	var txt := JSON.stringify(c[0])
	check("guide_text", txt.contains("前往兑换大厅炼器师处为「天赫龙核」升阶") and txt.contains("还差：等级20/35、坠星火或黑脉翼骨") and not txt.contains("已达最大"), c[0])
	check("guide_no_button", bool(c[0].buttons[0].disabled) and c[3] == "list" and int(c[1].rank) == 0 and int(c[1].max) == 1, [c[0].buttons, c[3]])
	s = _state()
	txt = JSON.stringify(_card(s)[0])
	check("guide_ready", txt.contains("✓ 等级") and txt.contains("✓ 坠星火") and not txt.contains("还差"), txt)
	for route in ["red", "alien"]:
		var t := _state()
		G.upgrade(t, route)
		c = _card(t)
		check("guide_done_" + route, JSON.stringify(c[0]).contains("已选定%s路线" % G.ROUTE_NAME[route]) and not JSON.stringify(c[0]).contains("前往") and int(c[1].rank) == 1, c[0])
	XUiSkin.FORCE = false


# ---- 奈叶、没开放、西游档 ----

func _test_nanoha() -> void:
	var s := _state()
	var id := 0
	for k in JF.rows().keys():
		if not str(k).begins_with("_"):
			id = int(k)
	_join(s, id)
	J.ensure_bound(s, id, true)
	check("nanoha_listed", JF.offers(s) == [id] and G.offered(s), JF.offers(s))
	G.upgrade(s, "red")
	check("nanoha_still_after", JF.offers(s) == [id] and not G.offered(s) and JF.intercepts(s, JF.MAP, JF.EVENT_ID))
	check("nanoha_check_same", str(JF.check(s, id).get("error", "")) == "击破第 %d 层后开启" % int(JF.row(id).floor), JF.check(s, id))


func _test_hidden() -> void:
	var s := _state()
	XTianqiPlaceholders.unlock_override = {}
	check("locked_hidden", not G.offered(s) and not JF.intercepts(s, JF.MAP, JF.EVENT_ID) and G.upgrade(s, "red").has("error") and F.route_of(s) == "base")
	XTianqiPlaceholders.unlock_override = {181: true}
	var x := XState.new_game(1, 1, [])
	XState.current = x
	check("xiyou_hidden", not G.offered(x) and not JF.intercepts(x, JF.MAP, JF.EVENT_ID) and G.upgrade(x, "red").has("error"))
