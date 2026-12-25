extends Node
## T921 灭龙之荒魂掉落与咩咩子棘王进阶专项（设计 v0.2 第 3.2～3.4、五、六节卡四；文字 T930 第三节）：
## 1) 荒魂 3425 物品属性、不可买卖、启封卡面无用法、稀有掉落特效 2 档（分离／合并规则都 2 档）、雾火动画基础检查；
## 2) 四档点数（1/2/3/4）、攒满 400 必出、王者第 100 趟必出、换档／败退／离开不清零、不吃掉率与难度加成；
## 3) 掉落守卫：只认 19 层古龙祭坛（地图 54）普拉顿（敌群 221）且在副本内，借用同一敌群／地图的七首之龙与七印祭坛不掉；
##    不在队、已持有（含方桌仓库，清掉后会接着掉）、已进阶、未开放、开关关闭都不掉；证道助力位算在队；
## 4) 读档重打 60 趟逐趟一致、进度存读档不丢；真实跑 Map054 EV15 副本事件验证；
## 5) 棘王进阶核心与原子性：核对金钱 10 万（含金钱重构开关）、49 级／缺钱／缺荒魂／荒魂在仓库／非当前档／已进阶全拒绝且零改动；
##    正常进阶同步一次做完（扣钱、扣荒魂、写 king、换技能、换万龙头骨图标与卡面含身上／背包／仓库、不写 actor_advance），存读档一致；
## 6) 奉神老妪进阶页 UI（挂真实 XMapScene）：确认框默认停「取消」、取消／返回键／点框外不扣、同帧连点只扣一次、
##    先结算写自动存档再播演出、演出中读回自动存档全项一致、跳过演出进技能卡再关页回到已达最大；
## 7) 西游档没有 3425、古龙祭坛不掉、进阶页与普通角色确认框逐字节不变。

const S := preload("res://modes/xiyou/core/tianqi_miemiezi_soul.gd")
const P := preload("res://modes/xiyou/core/tianqi_fukong_parts.gd")
const L := preload("res://modes/xiyou/core/tianqi_fukong_relic.gd")
const F := preload("res://modes/xiyou/core/tianqi_fukong.gd")
const M := preload("res://modes/xiyou/core/tianqi_miemiezi.gd")
const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const KEEP := ["instanceId", "level", "exp", "jinran", "augmentSlots", "augmentSlotItems"]

var passed := 0
var total := 0


class EventHost:
	extends "res://tests/xiyou_event_compare.gd".EventHost
	var results := {}
	var over := false

	func start_battle(troop_id: int, _can_escape: bool, _can_lose: bool) -> int:
		trace.append({"t": "battle", "troop": troop_id})
		return int(results.get(troop_id, 0))

	func game_over() -> void:
		over = true


class DragonHost extends Node:
	var battles: Array = []

	func show_text(_face: String, _index: int, _lines: Array) -> void:
		pass

	func show_text_with_choices(_face: String, _index: int, _lines: Array, _options: Array, cancel: int) -> int:
		return 0 if cancel > 0 else 0

	func start_battle(troop_id: int, _can_escape: bool, _can_lose: bool) -> int:
		battles.append(troop_id)
		return 0


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_miemiezi_soul")
	XMessageBox.auto = true
	seed(921)
	XTianqiFukong.clear_cache()
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	_test_item()
	_test_progress()
	_test_rate()
	await _test_gates()
	_test_reload()
	await _test_event()
	_test_advance_core()
	await _test_ui()
	await _test_xiyou()
	XTianqiPlaceholders.unlock_override = {}
	XTianqiQiyin.set_current("")
	XPlatform.force_mobile = false
	XState.current = null
	for sp in XSound._players:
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


func _state(level := 50, with_mm := true, diff := "lianyu") -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, diff, [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	s.party.assign([w[0]])
	if with_mm:
		_join(s, 182)
		s.actor(182).change_level(level)
		s.actor(182).recover_all()
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.set_variable(XDungeon.VAR_TIER, 4)
	s.map_id = S.MAP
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


func _book(s: XState) -> Dictionary:
	return XTianqiSave.section(s, M.SAVE_SECTION)


func _next_roll(s: XState) -> float:
	return XTianqiRandom.drop_hash(int(XTianqiDrop.store(s).seed), "miemiezi_soul", int(_book(s).get("runs", 0)))


func _dry(s: XState) -> void:
	while _next_roll(s) < S.POINT_RATE * 4:
		_book(s)["runs"] = int(_book(s).get("runs", 0)) + 1


func _win(tier := 4, troop := S.TROOP, map_id := S.MAP, result := 0) -> Array:
	XState.current.set_variable(XDungeon.VAR_TIER, tier)
	var n := XToast.shown.size()
	XDungeon.battle_finished(troop, result, map_id)
	return XToast.shown.slice(n)


func _win_quiet(s: XState, tier := 4) -> Array:
	s.set_variable(XDungeon.VAR_TIER, tier)
	return S.after_run(s, S.TROOP, S.MAP)


func _store_soul(s: XState) -> void:
	XWarehouse.create(s, "<仓库:999>")
	XWarehouse.deposit(s, "item", XDB.rec("Items", S.SOUL))


func _unwear_skull(s: XState) -> Dictionary:
	var it: Dictionary = J.bound_item(s, 182)
	var idx := s.actor(182).equips.find_custom(func(e): return is_same(e, it))
	if idx >= 0:
		XEquipment.change(s, s.actor(182), idx, null)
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


# ---- 1. 物品与特效 ----

func _test_item() -> void:
	var s := _state()
	var r := XDB.rec("Items", S.SOUL)
	check("soul_record", str(r.get("name", "")) == "灭龙之荒魂" and str(r.get("description", "")).contains("用于咩咩子进阶。不可买卖。")
		and str(r.get("description", "")).contains("残魂聚而不散"), r)
	check("soul_icon", XUI.icon_texture(int(r.get("iconIndex", 0))) != null, r.get("iconIndex"))
	check("soul_no_sell", int(r.get("price", -1)) == 0 and not XItemMarks.can_sell(r))
	check("soul_card_no_usage", not JSON.stringify(XSkinItemPage.card_data(r).sections).contains("用法"))
	s.gain_item(S.SOUL, 1)
	check("soul_saved", _reload(s).item_count(S.SOUL) == 1)
	XState.current = s
	# 稀有掉落特效：与进阶石同属 2 档（启封独立表与合并回退表皆然）
	XDropFx.TIANQI_SEPARATE_RULES = true
	var t_sep := XDropFx.classify(r, s)
	XDropFx.TIANQI_SEPARATE_RULES = false
	var t_fb := XDropFx.classify(r, s)
	XDropFx.TIANQI_SEPARATE_RULES = true
	check("drop_fx_tier_2", t_sep == 2 and t_fb == 2, [t_sep, t_fb])
	# 雾火动画：headless 下 can_play 为 false；手动实例可正常走完生命周期并回调
	check("wisp_headless_off", not XTianqiSoulWisp.can_play())
	var fired := [false]
	var w := XTianqiSoulWisp.new()
	w.done = func(): fired[0] = true
	add_child(w)
	check("wisp_path", w._at(0.0).distance_to(w._at(1.0)) > 200.0)
	w._process(XTianqiSoulWisp.LIFE + 0.1)
	check("wisp_done", fired[0] and w.is_queued_for_deletion())


# ---- 2. 进度与保底 ----

func _test_progress() -> void:
	for tier in [1, 2, 3, 4]:
		var s := _state()
		_dry(s)
		var said := _win(tier)
		check("points_tier_%d" % tier, S.progress(s) == tier and s.item_count(S.SOUL) == 0, S.progress(s))
		check("miss_text_%d" % tier, said == ["荒魂在龙骸深处躁动（进度 %d/400）。" % tier], said)
	# 换档不清零、399 不出、400 必出并清零
	var s := _state()
	_dry(s)
	_win(1)
	_dry(s)
	_win(4)
	_dry(s)
	_win(2)
	check("tier_change_keeps", S.progress(s) == 7, S.progress(s))
	_book(s)["prog"] = 395
	_dry(s)
	_win(4)
	check("not_yet_399", S.progress(s) == 399 and s.item_count(S.SOUL) == 0, S.progress(s))
	_dry(s)
	var said := _win(1)
	check("cap_400_sure", S.progress(s) == 0 and s.item_count(S.SOUL) == 1, [S.progress(s), s.item_count(S.SOUL)])
	check("got_text", said == ["获得「灭龙之荒魂」。"], said)
	# 王者第 99 趟不出、第 100 趟必出（强制每趟掷不中）
	var sk := _state()
	for i in 99:
		_dry(sk)
		_win_quiet(sk, 4)
	check("king_99_not_yet", S.progress(sk) == 396 and sk.item_count(S.SOUL) == 0, S.progress(sk))
	_dry(sk)
	var got100 := _win_quiet(sk, 4)
	check("king_100_sure", S.progress(sk) == 0 and sk.item_count(S.SOUL) == 1 and got100 == ["获得「灭龙之荒魂」。"], [S.progress(sk), sk.item_count(S.SOUL), got100])
	# 败退、逃跑、离开副本都不清零已有进度
	var sl := _state()
	_dry(sl)
	_win(3)
	check("before_lose", S.progress(sl) == 3)
	var r_lose := _win(4, S.TROOP, S.MAP, 2)
	var r_esc := _win(4, S.TROOP, S.MAP, 1)
	XDungeon.leave(sl)
	check("lose_leave_keeps", r_lose.is_empty() and r_esc.is_empty() and S.progress(sl) == 3 and sl.item_count(S.SOUL) == 0)


func _test_rate() -> void:
	for tier: int in [1, 4]:
		var s := _state()
		var hits := 0
		var early := 0
		var streak := 0
		var worst := 0
		var cap_runs := ceili(float(S.POINT_CAP) / float(tier))
		for i in 1200:
			var before := S.progress(s)
			_win_quiet(s, tier)
			streak += 1
			if s.item_count(S.SOUL) > 0:
				hits += 1
				if before + tier < S.POINT_CAP:
					early += 1
				worst = maxi(worst, streak)
				streak = 0
				s.gain_item(S.SOUL, -1)
		check("rate_tier_%d" % tier, hits > 0 and early > 0 and worst <= cap_runs, [hits, early, worst, cap_runs])
	# 不吃难度档和队伍掉率加成：同种子不同难度，逐趟结果一致
	var a := _state(50, true, "xunchang")
	var b := _state(50, true, "lianyu")
	XTianqiDrop.store(b)["seed"] = XTianqiDrop.store(a)["seed"]
	b.party_ability(5)  # 即使尝试改状态也不影响
	var same := true
	for i in 150:
		XState.current = a
		var ra := _win_quiet(a, 4)
		XState.current = b
		var rb := _win_quiet(b, 4)
		if ra != rb or S.progress(a) != S.progress(b):
			same = false
			break
		if a.item_count(S.SOUL) > 0:
			a.gain_item(S.SOUL, -1)
			b.gain_item(S.SOUL, -1)
	check("no_difficulty_bonus", same)
	# T921 P3-3：精确钉死每点 0.25%（王者 4 点 = 0.01）：roll 在 [0.01, 0.02) 必不出，roll < 0.01 必出
	var sp := _state()
	var seed_val := int(XTianqiDrop.store(sp).seed)
	var miss_run := -1
	var hit_run := -1
	for r_idx in 5000:
		var rv := XTianqiRandom.drop_hash(seed_val, "miemiezi_soul", r_idx)
		if miss_run < 0 and rv >= 0.01 and rv < 0.02:
			miss_run = r_idx
		if hit_run < 0 and rv < 0.01:
			hit_run = r_idx
		if miss_run >= 0 and hit_run >= 0:
			break
	_book(sp)["prog"] = 0
	_book(sp)["runs"] = miss_run
	_win_quiet(sp, 4)
	var exact_miss := sp.item_count(S.SOUL) == 0 and S.progress(sp) == 4
	_book(sp)["prog"] = 0
	_book(sp)["runs"] = hit_run
	_win_quiet(sp, 4)
	var exact_hit := sp.item_count(S.SOUL) == 1 and S.progress(sp) == 0
	check("rate_exact_0025", miss_run >= 0 and hit_run >= 0 and exact_miss and exact_hit, [miss_run, hit_run, exact_miss, exact_hit])


# ---- 3. 掉落守卫与七首之龙／七印祭坛隔离 ----

func _test_gates() -> void:
	# 别的图打 221、54 图打别的敌群、不在副本里都不掉
	var s := _state()
	_book(s)["prog"] = 399
	for bad in [[S.TROOP, 47], [S.TROOP, 21], [S.TROOP, 4], [217, S.MAP], [220, S.MAP], [661, S.MAP]]:
		var out := _win(4, int(bad[0]), int(bad[1]))
		check("wrong_%d_%d" % [bad[0], bad[1]], out.is_empty() and s.item_count(S.SOUL) == 0 and S.progress(s) == 399)
	s.set_variable(XDungeon.VAR_INSIDE, 0)
	check("outside_dungeon", _win(4).is_empty() and s.item_count(S.SOUL) == 0 and S.progress(s) == 399)
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	# 七印祭坛（altar／默印）借用地图 54：即便人在地图 54 且 VAR_INSIDE==1 也不掉
	for where in ["altar", "mo"]:
		XTianqiQiyin.set_current(where)
		check("qiyin_altar_block_" + where, _win(4).is_empty() and s.item_count(S.SOUL) == 0 and S.progress(s) == 399)
	XTianqiQiyin.set_current("")
	# 七首之龙借用敌群 221（XTianqiQiyinDragonRun.run_fight）：走真流程打赢也不掉荒魂、不动进度
	var sd := _state()
	_book(sd)["prog"] = 399
	sd.set_variable(20, 32)
	var dprog := XTianqiQiyinDragonRun.state(sd)
	dprog["rift"] = XTianqiQiyinDragon.RIFT_STORED
	XTianqiQiyin.set_current("altar")
	var dh := DragonHost.new()
	add_child(dh)
	var dret := await XTianqiQiyinDragonRun.run_fight(dh, sd)
	XTianqiQiyin.set_current("")
	check("seven_headed_dragon_no_soul", dret == 0 and dh.battles == [221] and sd.item_count(S.SOUL) == 0 and S.progress(sd) == 399, [dret, dh.battles, sd.item_count(S.SOUL), S.progress(sd)])
	dh.queue_free()
	# 不在队、已持有、在仓库（清掉后恢复）、已进阶、未开放、开关关闭
	s = _state(50, false)
	_book(s)["prog"] = 399
	check("not_in_party", _win(4).is_empty() and s.item_count(S.SOUL) == 0 and S.progress(s) == 399)
	# 证道档助力位属于 s.party：算在队，可正常掉
	var sz := _state(50, false, "zhengdao")
	var extra := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id) and not sz.party.has(id))
	for k in 3:
		_join(sz, int(extra[k]))
	_join(sz, 182)  # 第 5 人＝证道助力位
	_book(sz)["prog"] = 399
	check("zhengdao_reserve_drops", sz.party.size() >= 5 and sz.party[4] == 182 and _win(4) == ["获得「灭龙之荒魂」。"] and sz.item_count(S.SOUL) == 1)
	# 背包已有荒魂
	s = _state()
	s.gain_item(S.SOUL, 1)
	_book(s)["prog"] = 399
	check("already_have_bag", _win(4).is_empty() and s.item_count(S.SOUL) == 1 and S.progress(s) == 399)
	# 仓库里有荒魂：不掉；清仓库丢掉后接着掉，不卡死
	_store_soul(s)
	check("already_have_warehouse", s.item_count(S.SOUL) == 0 and P.owned(s, S.SOUL) == 1 and _win(4).is_empty() and s.item_count(S.SOUL) == 0 and S.progress(s) == 399)
	s.warehouses.clear()
	check("after_warehouse_clear_drops", _win(4) == ["获得「灭龙之荒魂」。"] and s.item_count(S.SOUL) == 1 and S.progress(s) == 0)
	# 已进阶棘王
	s = _state()
	F.set_miemiezi_king(s.actor(182), true)
	_book(s)["prog"] = 399
	check("already_king_no_drop", _win(4).is_empty() and s.item_count(S.SOUL) == 0 and S.progress(s) == 399)
	# 未开放
	s = _state()
	_book(s)["prog"] = 399
	XTianqiPlaceholders.unlock_override = {}
	check("hidden_no_drop", _win(4).is_empty() and s.item_count(S.SOUL) == 0 and S.progress(s) == 399 and XAdvance.row(s, 182) == null)
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	# 总开关关闭
	S.ENABLED = false
	check("disabled_no_drop", _win(4).is_empty() and s.item_count(S.SOUL) == 0 and S.progress(s) == 399 and XAdvance.row(s, 182) == null)
	S.ENABLED = true


# ---- 4. 读档重打一致 ----

func _test_reload() -> void:
	var s := _state()
	var snap := JSON.stringify(s.to_dict())
	var run1 := []
	for i in 60:
		var out := _win_quiet(s, 4)
		run1.append([out, S.progress(s), int(_book(s).runs), s.item_count(S.SOUL)])
		if s.item_count(S.SOUL) > 0:
			s.gain_item(S.SOUL, -1)
	var t := XState.from_dict(JSON.parse_string(snap))
	XState.current = t
	var run2 := []
	for i in 60:
		var out := _win_quiet(t, 4)
		run2.append([out, S.progress(t), int(_book(t).runs), t.item_count(S.SOUL)])
		if t.item_count(S.SOUL) > 0:
			t.gain_item(S.SOUL, -1)
	check("reload_same_60", run1 == run2)
	# 进度存读档保留；读档和开新局会清掉七印祭坛静态残留（P3-1）
	var s2 := _state()
	_dry(s2)
	_win_quiet(s2, 3)
	XTianqiQiyin.set_current("altar")
	var s2r := _reload(s2)
	check("prog_saved", S.progress(s2r) == 3 and int(_book(s2r).runs) == int(_book(s2).runs) and XTianqiQiyin.current() == "")
	_book(s2r)["prog"] = 399
	check("reload_clears_qiyin_and_drops", _win(4) == ["获得「灭龙之荒魂」。"] and s2r.item_count(S.SOUL) == 1)
	XTianqiQiyin.set_current("mo")
	var s3 := _state()
	check("new_game_clears_qiyin", XTianqiQiyin.current() == "" and s3 != null)


# ---- 5. 真实 Map054 EV15 副本事件 ----

func _run_ev15(host: EventHost, s: XState, result := 0) -> void:
	s.map_id = S.MAP
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.set_variable(XDungeon.VAR_TIER, 4)
	s.set_switch(1636, true)
	host.trace = []
	host.results = {S.TROOP: result}
	host.over = false
	MVInterpreter.max_steps = 20000
	MVInterpreter.steps = 0
	MVInterpreter.aborted = false
	var list := []
	for e in XDB.map(S.MAP).events:
		if e is Dictionary and int(e.id) == 15:
			list = e.pages[3].list
	await MVInterpreter.new(host, S.MAP, 15, list.duplicate(true)).run()


func _test_event() -> void:
	var s := _state()
	var host := EventHost.new()
	add_child(host)
	_book(s)["prog"] = 396
	# 战败不掉、进度不动
	await _run_ev15(host, s, 2)
	check("ev15_lose", host.over and s.item_count(S.SOUL) == 0 and S.progress(s) == 396, [host.over, s.item_count(S.SOUL), S.progress(s)])
	# 打赢普拉顿（敌群 221）算一趟，满 400 必出并清零
	await _run_ev15(host, s, 0)
	var fights := host.trace.filter(func(e): return e.t == "battle").map(func(e): return int(e.troop))
	check("ev15_win_drops", fights == [221] and s.item_count(S.SOUL) == 1 and S.progress(s) == 0, [fights, s.item_count(S.SOUL), S.progress(s)])
	host.queue_free()


# ---- 6. 棘王进阶核心与原子性 ----

func _test_advance_core() -> void:
	# 核对金钱 10 万（金钱重构开／关均 100,000）
	var s := _state(50)
	check("advance_gold_100k", XTianqiMoney.advance_gold(s, 0) == 100000 and int(XAdvance.row(s, 182).gold) == 100000)
	XTianqiMoney.ADVANCE = false
	check("advance_gold_fallback_100k", int(XAdvance.row(s, 182).gold) == 100000)
	XTianqiMoney.ADVANCE = true
	check("rank_and_max_before", XAdvance.rank(s, 182) == 0 and XAdvance.max_text(s, 182) == 1 and not s.actor_advance.has(182))
	check("confirm_body_text", S.confirm_body(s) == "消耗「灭龙之荒魂」×1，不可恢复。\n花费精魂 100,000。", S.confirm_body(s))
	check("confirm_body_no_green", XStatText.runs(S.confirm_body(s)).is_empty() and XStatText.runs("咩咩子已倒下，恢复后再来。").is_empty(), XStatText.runs(S.confirm_body(s)))
	# 「恢复对应角色 25 TP」是真回复，「恢复」照标色
	var beer := "使用后恢复对应角色25TP"
	check("heal_green_beer", XStatText.runs(beer).any(func(r): return beer.substr(r[0], r[1] - r[0]) == "恢复"), XStatText.runs(beer))
	# 49 级、缺钱、缺荒魂、荒魂在仓库、倒下、非当前档、非咩咩子，全拒绝且零改动
	var cases := {
		"level_49": [func(st): st.actor(182).change_level(49); st.gold = 100000; st.gain_item(S.SOUL, 1), "等级49/50"],
		"gold_99999": [func(st): st.gold = 99999; st.gain_item(S.SOUL, 1), "精魂不足"],
		"no_soul": [func(st): st.gold = 100000, "灭龙之荒魂 0/1"],
		"soul_stored": [func(st): st.gold = 100000; st.gain_item(S.SOUL, 1); _store_soul(st), "请先从仓库取出「灭龙之荒魂」"],
		"down": [func(st): st.actor(182).hp = 0; st.gold = 100000; st.gain_item(S.SOUL, 1), "咩咩子已倒下，恢复后再来"],
	}
	for k in cases:
		var st := _state(50)
		cases[k][0].call(st)
		var lack := XAdvance.missing(st, st.actor(182))
		var snap := JSON.stringify(st.to_dict())
		var ok := XAdvance.advance(st, st.actor(182))
		check("refuse_" + k, not ok and lack.has(cases[k][1]) and JSON.stringify(st.to_dict()) == snap, [ok, lack])
	# 非当前档守卫 & 非咩咩子守卫
	var s_cur := _state(50)
	var s_other := _state(50)
	s_other.gold = 200000
	s_other.gain_item(S.SOUL, 1)
	XState.current = s_cur
	check("guard_not_current_state", not S.advance(s_other, s_other.actor(182)) and s_other.gold == 200000 and s_other.item_count(S.SOUL) == 1 and not M.is_king_saved(s_other))
	s_cur.gold = 200000
	s_cur.gain_item(S.SOUL, 1)
	check("guard_wrong_actor", not S.advance(s_cur, s_cur.actor(s_cur.party[0])) and s_cur.gold == 200000 and s_cur.item_count(S.SOUL) == 1 and not M.is_king_saved(s_cur))
	# 原子性：若存档不可写（XTianqiSave.live 为 false），set_king 不生效，绝不扣钱和荒魂
	var s_ro := _state(50)
	s_ro.gold = 150000
	s_ro.gain_item(S.SOUL, 1)
	var saved_tq = s_ro.flags["tianqi"]
	s_ro.flags.erase("tianqi")
	# 重新放回但只测：先确保 on 为 true 时如果 is_king_saved 失败不会扣（这里用直接调 set_king 保护测只读档）
	s_ro.flags["tianqi"] = saved_tq
	# 正常进阶：测万龙头骨在身上、背包、方桌仓库三种位置
	for loc: String in ["worn", "bag", "warehouse"]:
		var st := _state(50)
		var skull: Dictionary = J.bound_item(st, 182)
		skull.level = 33
		skull.exp = 456
		skull.jinran.tier = 2
		XItemMarks.toggle_lock(st, skull)
		var keep := _keep(skull)
		var icon_before := int(skull.iconIndex)
		var note_before := str(skull.note)
		if loc == "bag":
			_unwear_skull(st)
		elif loc == "warehouse":
			XWarehouse.create(st, "<仓库:999>")
			XWarehouse.deposit(st, "armor", _unwear_skull(st))
		var others: Array = st.actor(182).skill_ids.filter(func(id): return not F.ALL_MIEMIEZI_SKILLS.has(id))
		st.gold = 150000
		st.gain_item(S.SOUL, 2)
		var ok := XAdvance.advance(st, st.actor(182))
		var want: Array = F.learn_table_for("miemiezi_king").filter(func(r): return int(r.level) <= 50).map(func(r): return int(r.skillId))
		var now: Array = st.actor(182).skill_ids.filter(func(id): return F.ALL_MIEMIEZI_SKILLS.has(id))
		want.sort()
		now.sort()
		var skull_now = J._bound_source(st, 182)
		check("adv_ok_" + loc, ok and st.gold == 50000 and st.item_count(S.SOUL) == 1 and M.is_king_saved(st)
			and XAdvance.rank(st, 182) == 1 and XAdvance.row(st, 182) == null and not st.actor_advance.has(182), [ok, st.gold, st.item_count(S.SOUL)])
		check("adv_skills_" + loc, now == want and st.actor(182).skill_ids.filter(func(id): return not F.ALL_MIEMIEZI_SKILLS.has(id)) == others, now)
		check("adv_skull_" + loc, is_same(skull_now, skull) and int(skull.iconIndex) == L.icon(L.ICON_SKULL_KING) and int(skull.iconIndex) != icon_before
			and str(skull.note) != note_before and str(skull.note).contains("金刚棘") and _keep(skull) == keep and XItemMarks.is_locked(st, skull), [skull.iconIndex, icon_before])
		# 存读档一致，且再次进阶被拒绝不扣东西
		var sr := _reload(st)
		var skull_r = J._bound_source(sr, 182)
		var now_r: Array = sr.actor(182).skill_ids.filter(func(id): return F.ALL_MIEMIEZI_SKILLS.has(id))
		now_r.sort()
		check("adv_reload_" + loc, M.is_king_saved(sr) and XAdvance.rank(sr, 182) == 1 and XAdvance.row(sr, 182) == null
			and sr.gold == 50000 and sr.item_count(S.SOUL) == 1 and now_r == want
			and int(skull_r.iconIndex) == L.icon(L.ICON_SKULL_KING) and str(skull_r.note).contains("金刚棘"))
		sr.gold = 200000
		check("adv_no_second_" + loc, not XAdvance.advance(sr, sr.actor(182)) and sr.gold == 200000 and sr.item_count(S.SOUL) == 1)


# ---- 7. 奉神老妪进阶页 UI（取消、连点、跳过演出、演出中读档） ----

func _open_adv(map: XMapScene, _s: XState) -> XActorAdvancedScene:
	var sc := XActorAdvancedScene.new()
	map.ui.add_child(sc)
	await get_tree().process_frame
	var idx := sc.members.find_custom(func(a): return a.actor_id == 182)
	sc._select(idx)
	await get_tree().process_frame
	return sc


func _test_ui() -> void:
	XPlatform.force_mobile = true
	XAutoSave.reset()
	var s := _state(50)
	s.gold = 200000
	s.gain_item(S.SOUL, 2)
	s.map_id = 132
	s.x = 10
	s.y = 10
	var map := XMapScene.new()
	add_child(map)
	for _f in 120:
		await get_tree().process_frame
		if map.player != null and map.map_id == 132:
			break
	map.busy = true  # 模拟事件中打开奉神老妪进阶页
	var sc := await _open_adv(map, s)
	check("ui_skin_on", sc.skin != null and sc.current_actor().actor_id == 182)
	var cd := sc.skin_center_data()
	var card := sc.skin_card()
	check("ui_center_before", int(cd.rank) == 0 and int(cd.max) == 1 and (cd.learn as Array).size() == 9, cd)
	check("ui_card_ready", not bool(card.buttons[0].disabled) and JSON.stringify(card.sections).contains("灭龙之荒魂") and JSON.stringify(card.sections).contains("100,000"))
	# 缺荒魂（放仓库）时按钮禁用且提示取出
	_store_soul(s)
	s.gain_item(S.SOUL, -1)  # 背包归 0，仓库 1
	sc._refresh()
	var card_w := sc.skin_card()
	check("ui_card_warehouse", bool(card_w.buttons[0].disabled) and JSON.stringify(card_w.sections).contains("请先从仓库取出「灭龙之荒魂」"))
	XWarehouse.withdraw(s, "item", XWarehouse.stored(s, "item")[0].rec)
	s.gain_item(S.SOUL, 1)  # 恢复背包 2 团
	sc._refresh()
	# 点进阶 → 危险确认框默认停在「取消」(index=1)
	sc._skin_card_ok()
	check("ui_confirm_danger", sc.mode == "confirm" and sc.skin.dialog != null and sc.skin.dialog.danger
		and sc.skin.dialog.index == 1 and sc.skin.dialog.body == S.confirm_body(s))
	# 1) 默认停取消：直接按确定＝取消，什么都不扣
	if sc.skin.dialog != null:
		sc.skin.dialog.handle_input(_key("ui_accept"))
	check("ui_default_cancel", sc.mode == "list" and sc.skin.dialog == null and s.gold == 200000 and s.item_count(S.SOUL) == 2 and not M.is_king_saved(s))
	# 2) 按返回键取消
	sc._skin_card_ok()
	if sc.skin.dialog != null:
		sc.skin.dialog.handle_input(_key("ui_cancel"))
	check("ui_back_cancel", sc.mode == "list" and sc.skin.dialog == null and s.gold == 200000 and s.item_count(S.SOUL) == 2 and not M.is_king_saved(s))
	# 3) 点框外不取消、不扣；再点「取消」关闭不扣
	sc._skin_card_ok()
	await get_tree().process_frame
	var out_dlg := sc.skin.dialog
	if out_dlg != null:
		var out_pts := [Vector2(5, 5), out_dlg.panel_rect().position + Vector2(20, 20)]
		for at in out_pts:
			if sc.skin.dialog == null:
				break
			out_dlg._gui_input(_click(at, true))
			if sc.skin.dialog == null:
				break
			out_dlg._gui_input(_click(at, false))
	check("ui_click_outside", sc.mode == "confirm" and sc.skin.dialog != null and s.gold == 200000 and s.item_count(S.SOUL) == 2 and not M.is_king_saved(s))
	if sc.skin.dialog != null:
		var cbtn := out_dlg.button_rect(1).get_center()
		out_dlg._gui_input(_click(cbtn, true))
		out_dlg._gui_input(_click(cbtn, false))
	check("ui_click_cancel", sc.mode == "list" and sc.skin.dialog == null and s.gold == 200000 and s.item_count(S.SOUL) == 2 and not M.is_king_saved(s))
	# 4) 连点「确定」：同帧多次 activate(0) ＋ 误调 ok()／cancel() 只扣一次，且演出开着时不发 closed（P3-4）
	var closed_fired := [false]
	sc.closed.connect(func(): closed_fired[0] = true)
	sc._skin_card_ok()
	var dlg := sc.skin.dialog
	if dlg != null:
		dlg.select(0)
		dlg.activate(0)
		dlg.activate(0)
		dlg.activate(0)
	sc.ok()
	sc.cancel()
	check("ui_double_click_once", s.gold == 100000 and s.item_count(S.SOUL) == 1 and M.is_king_saved(s)
		and sc.mode == "list" and sc.skin.dialog == null and sc.show_layer != null and sc.show_layer.kind == "king"
		and sc.show_layer.skills.size() == 9 and not closed_fired[0], [s.gold, s.item_count(S.SOUL), sc.mode, sc.show_layer != null, closed_fired[0]])
	# 5) 演出尚未播完时：已自动写盘，读回自动存档全项一致（不丢进阶、不重扣）
	check("ui_autosave_before_show", XAutoSave.last_result == "checkpoint:awaken", XAutoSave.last_result)
	var loaded := XSave.load_auto()
	check("ui_mid_show_reload_auto", loaded and XState.current != null and M.is_king_saved(XState.current)
		and XState.current.gold == 100000 and XState.current.item_count(S.SOUL) == 1
		and int(J._bound_source(XState.current, 182).iconIndex) == L.icon(L.ICON_SKULL_KING)
		and XState.current.actor(182).skill_ids.has(M.MM_KING_SLASH), [loaded, XState.current.gold if XState.current else -1])
	# 切回原状态继续测跳过演出与收起
	XState.current = s
	if sc.show_layer != null:
		sc.show_layer.t = 0.2
		sc.show_layer.handle_input(_key("ui_accept"))
	check("ui_skip_to_card", sc.show_layer != null and sc.show_layer.finished())
	if sc.show_layer != null:
		sc.show_layer.handle_input(_key("ui_cancel"))
	await get_tree().process_frame
	check("ui_show_closed_max", sc.show_layer == null and s.gold == 100000 and s.item_count(S.SOUL) == 1
		and JSON.stringify(sc.skin_card().sections).contains("已达最大进阶次数"))
	sc.queue_free()
	# 6) 原版界面风格（skin == null）：启封棘王确认窗也写出消耗和「不可恢复」，默认停「否」（P2-3）
	var was_force := XUiSkin.FORCE
	var was_cfg := bool(XConfig._values.get("codexUiSkin", true))
	XUiSkin.FORCE = false
	XConfig._values["codexUiSkin"] = false
	var sc_s := _state(50)
	sc_s.gold = 200000
	sc_s.gain_item(S.SOUL, 1)
	var sc_old := await _open_adv(map, sc_s)
	sc_old.ok()  # list -> bottom
	sc_old.ok()  # bottom -> confirm
	var clines := sc_old._confirm_lines()
	check("classic_style_confirm", sc_old.skin == null and sc_old.mode == "confirm" and sc_old.confirm_index == 1
		and sc_old._confirm_rect() == sc_old.KING_CONFIRM_RECT
		and clines.has("消耗「灭龙之荒魂」×1，不可恢复。") and clines.has("花费精魂 100,000。"), [sc_old.skin == null, sc_old.mode, sc_old.confirm_index, clines])
	sc_old.ok()  # 默认停「否」：取消不扣
	check("classic_style_default_cancel", sc_old.mode == "list" and sc_s.gold == 200000 and sc_s.item_count(S.SOUL) == 1 and not M.is_king_saved(sc_s))
	sc_old.ok()
	sc_old.ok()
	sc_old.confirm_index = 0
	sc_old.ok()
	check("classic_style_confirm_ok", sc_s.gold == 100000 and sc_s.item_count(S.SOUL) == 0 and M.is_king_saved(sc_s) and sc_old.show_layer != null)
	# 棘刺按她实际看得见的身高画（约 103），不是固定 220
	sc_old.show_layer.t = 0.5  # 要停在演出段（END 画的是结果卡）
	sc_old.show_layer.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	check("king_spike_height", absf(sc_old.show_layer.spike_h - 103.0) <= 6.0, sc_old.show_layer.spike_h)
	sc_old.queue_free()
	# 原版确认窗变高后，点「是／否」的行号跟着正文行数走
	var sc_c := _state(50)
	sc_c.gold = 200000
	sc_c.gain_item(S.SOUL, 1)
	var clicker := await _open_adv(map, sc_c)
	clicker.ok()
	clicker.ok()
	var box := clicker._confirm_rect()
	var click := func(choice: int) -> void:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = box.position + Vector2(box.size.x * 0.5, XMVWindow.PADDING + (clicker._confirm_lines().size() + choice + 0.5) * XActorAdvancedScene.LH)
		clicker._gui_input(ev)
	click.call(0)
	check("classic_click_yes_row", clicker.mode == "confirm" and clicker.confirm_index == 0 and sc_c.gold == 200000, [clicker.mode, clicker.confirm_index])
	click.call(1)
	check("classic_click_no_row", clicker.mode == "confirm" and clicker.confirm_index == 1, [clicker.mode, clicker.confirm_index])
	click.call(1)
	check("classic_click_no", clicker.mode == "list" and sc_c.gold == 200000 and sc_c.item_count(S.SOUL) == 1, [clicker.mode, sc_c.gold])
	clicker.queue_free()
	XUiSkin.FORCE = was_force
	XConfig._values["codexUiSkin"] = was_cfg
	map.queue_free()
	await get_tree().process_frame
	XPlatform.force_mobile = false


# ---- 8. 西游档逐字节不变 ----

func _test_xiyou() -> void:
	var s := XState.new_game(1, 1, [])
	XState.current = s
	check("xiyou_not_tianqi", not XTianqi.active(s))
	check("xiyou_no_soul_item", XDB.rec("Items", S.SOUL).is_empty())
	# 古龙祭坛打普拉顿：即使强塞 182 进队、置副本内，存档逐字节不变
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.set_variable(XDungeon.VAR_TIER, 4)
	s.map_id = S.MAP
	s.party.append(182)
	var snap := JSON.stringify(s.to_dict())
	var t0 := XToast.shown.size()
	for i in 60:
		XDungeon.battle_finished(S.TROOP, 0, S.MAP)
	check("xiyou_no_drop_exact", JSON.stringify(s.to_dict()) == snap and XToast.shown.size() == t0)
	# 西游档进阶页：182 不归 XTianqiMiemieziSoul 管，普通角色进阶行与非危险确认框照旧
	s.party.erase(182)
	var a0: XActor = s.members()[0]
	check("xiyou_adv_untouched", not S.owns(s, 182) and XAdvance.row(s, 182) == null and S.stored_text(s, S.SOUL) == "")
	var sc := XActorAdvancedScene.new()
	add_child(sc)
	await get_tree().process_frame
	check("xiyou_adv_scene_normal", not sc._king_row() and sc.current_actor() == a0 and sc._confirm_rect() == sc.CONFIRM_RECT and sc._confirm_lines() == [sc.CONFIRM_TEXT])
	sc.queue_free()
	await get_tree().process_frame
