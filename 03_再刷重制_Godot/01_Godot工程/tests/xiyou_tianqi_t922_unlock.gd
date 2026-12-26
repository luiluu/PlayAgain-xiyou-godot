extends Node
## T922：芙空 181、咩咩子 182 正式解锁（XTianqiUnlock）。
## 一、规则：真走 36 层决战的结算（run_final／rechallenge → after_final），芙空看难度和回合、咩咩子看芙空先解锁＋上过场；
##     败退、逃跑、没打完、换了存档、同一场重复结算都不算；同一场不连着解锁两人；记进配置盘上，换存档还在。
## 二、没解锁：同种子随机阵容、抽取池、超强者名单、更衣、图鉴、公共事件都跟名单里没有他俩时一样。
## 三、解锁后：九死起进池，档位权重不变；抽进队真能用；开局选人页有强弱档、没称号；图鉴全貌。
## 四、西游档零变化、发行构建按正式条件、本机自选互不影响、里德不放开。
## 五、真地图真战斗打一场 36 层：回合数、名单、提示真的接上。
## 带窗口且传 -- --out=<目录> 时另截提示、图鉴条件行、随机阵容，电脑 1280×720 与手机 2340×1080。

const TestEnv := preload("res://tests/xiyou_test_env.gd")
const BOTH := [181, 182]
const KEYS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"


class Host extends RefCounted:
	var said := []
	var fight := Callable()  # (logic) → 结果
	func show_text(_f: String, _i: int, lines: Array) -> void:
		said.append_array(lines)
	func show_text_with_choices(_f: String, _i: int, _l: Array, options: Array, _c: int) -> int:
		return options.size() - 1
	func start_battle(troop: int, _e: bool, _l: bool, _r := false) -> int:
		var l := XBattleLogic.new()
		l.setup(troop, XState.current)
		return fight.call(l)
	func toasts() -> Array:
		return said.filter(func(t): return str(t).contains("已解锁伙伴"))


var passed := 0
var total := 0
var out_dir := ""
var pool_part := false  # 场景 xiyou_tianqi_t922_unlock_pool 跑二、三、四；本场景跑一、五
var weak := []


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
	runner.set("pool_part", name == "TianqiT922UnlockPool")
	get_tree().root.add_child.call_deferred(runner)


func check(label: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", label, " ", JSON.stringify(detail))


func _frames(n := 4) -> void:
	for _i in n:
		await get_tree().process_frame


func _wait(cond: Callable, timeout := 6000) -> bool:
	for _i in timeout:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _lock(keys := []) -> void:
	XConfig.ensure_loaded()
	XConfig._values["codexTianqiUnlocks"] = keys.duplicate()
	XTianqiPlaceholders.unlock_override = {}


func _is(ids: Array) -> bool:
	return BOTH.all(func(id): return XTianqiPlaceholders.formally_unlocked(id) == ids.has(id))


## 36 层决战前的存档；slots 是出战栏（第 5 格助力位）。芙空还没解锁也能放进来（override 只在建队时开）
func _state(diff: String, slots: Array) -> XState:
	var s := XTianqi.start_new_game(3, diff, weak.slice(0, 5))
	XTianqi.take_pending()
	XState.current = s
	XTianqi._joining = true
	for id in slots:
		s.add_actor(int(id))
	XTianqi._joining = false
	s.battle_slots = slots.duplicate()
	s.map_id = 4
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = "war"
	XTianqiWarLine.progress(s)["stage"] = XTianqiWarLine.STAGE_DONE
	return s


## 打一场：过 rounds 回合后收成 result；mid 在收场前跑
func _fight(s: XState, rounds: int, result := 0, mid := Callable(), re := false) -> Host:
	XState.current = s
	var h := Host.new()
	h.fight = func(l):
		for _i in rounds:
			l.start_turn()
		if mid.is_valid():
			mid.call(l)
		if result >= 0:
			l.end_battle(result)
		return maxi(result, 0)  # result＝-1：战斗没收场就回来（中途退出）
	if re:
		await XTianqiSummit.rechallenge(h, s, 36)
	else:
		await XTianqiWarLine.run_final(h, s)
	return h


func _run() -> void:
	var dir := TestEnv.isolate("xiyou_tianqi_t922_unlock" + ("_pool" if pool_part else ""))
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XMessageBox.auto = true
	XBattleScene.force_auto = true
	XGojo.unlock_override = 0
	XTianqiWarLine.reload_table()
	XTianqiHorsemen.reload_table()
	_lock()
	weak = XTianqi.pool("lianyu")[XTier.WEAK].filter(func(id): return not XActorModules.IDS.has(id))
	if out_dir != "":
		await _real()
	elif pool_part:
		_locked()
		await _unlocked()
		await _others()
	else:
		await _fukong()
		await _miemiezi()
		await _persist()
		await _real()
	if out_dir != "":
		await _screens()
	XTianqi.local_free_pick_override = ""
	XState.current = null
	_lock()
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 一、规则 ----

func _fukong() -> void:
	var five := weak.slice(0, 5)
	var limit := int(XTianqiUnlock.rule(181).max_rounds)
	check("rule.limit", limit > 1, limit)
	for row in [["lianyu", limit, 0, true], ["zhengdao", 1, 0, true], ["lianyu", limit + 1, 0, false], ["jiusi", 1, 0, false], ["xunchang", 1, 0, false],
			["lianyu", 1, 1, false], ["lianyu", 1, 2, false], ["lianyu", 1, -1, false]]:
		_lock()
		var h := await _fight(_state(row[0], five), row[1], row[2])
		check("fukong.%s_%d回合_结果%d" % [row[0], row[1], row[2]], _is([181] if row[3] else []) and h.toasts().size() == (1 if row[3] else 0), [XConfig._values.codexTianqiUnlocks, h.toasts()])
	# 回合数只看数据表里那一个数
	var r: Dictionary = XTianqiRewards.data().unlocks.fukong
	r.max_rounds = limit + 5
	_lock()
	await _fight(_state("lianyu", five), limit + 5)
	check("fukong.limit_from_table", _is([181]) and XTianqiUnlock.condition_text(181).contains("%d 回合内" % (limit + 5)))
	r.max_rounds = limit
	# 已解锁再赢：不再提示、不重复记；终焉试炼（再挑战）也算
	_lock(["fukong"])
	var h2 := await _fight(_state("lianyu", five), 1)
	check("fukong.once", h2.toasts().is_empty() and XConfig._values.codexTianqiUnlocks == ["fukong"])
	_lock()
	h2 = await _fight(_state("lianyu", five), 1, 0, Callable(), true)
	check("fukong.rechallenge", _is([181]) and h2.toasts().size() == 1)
	# 同一场再结算一遍（连点、重复调）不算第二次；上一场没清干净也轮不到别的存档
	var s := XState.current
	_lock()
	await XTianqiRewards.after_final(h2, s, "war", 0, "rechallenge36")
	check("fukong.settled_once", _is([]))
	XTianqiUnlock.fight = {"state": s.get_instance_id(), "fielded": five, "result": 0, "rounds": 1}
	var other := _state("lianyu", five)
	await XTianqiRewards.after_final(h2, other, "war", 0)
	check("fukong.other_save", _is([]))
	check("fukong.toast", XTianqiUnlock.toast(181) == "已解锁伙伴「芙空」：此后开局阵容与通关招募中皆可遇见。" and XTianqiUnlock.toast(182) == "已解锁伙伴「咩咩子」：此后开局阵容与通关招募中皆可遇见。")
	await _lines()


## 另三条线的 36 层骑士（T922 复核 P3-3）：打赢都解锁，提示一次；超回合不解锁
func _lines() -> void:
	var limit := int(XTianqiUnlock.rule(181).max_rounds)
	for key in ["famine", "plague", "death"]:
		for rounds in [limit, limit + 1]:
			_lock()
			var s := _state("lianyu", weak.slice(0, 5))
			s.flags.tianqi["line"] = key
			XTianqiLine.progress(key, s)["stage"] = XTianqiWarLine.STAGE_DONE
			var h := Host.new()
			h.fight = func(l):
				for _i in rounds:
					l.start_turn()
				l.end_battle(0)
				return 0
			var r := -1
			match key:
				"famine":
					r = await XTianqiFamineLine.run_final(h, s)
				"plague":
					r = await XTianqiPlagueLine.run_final(h, s)
				"death":
					r = await XTianqiDeathLine.run_final(h, s)
			var ok: bool = rounds <= limit
			check("line.%s.%d回合" % [key, rounds], r == 0 and _is([181] if ok else []) and h.toasts().size() == (1 if ok else 0), [r, XConfig._values.codexTianqiUnlocks, h.toasts()])


func _miemiezi() -> void:
	var a := weak.slice(0, 5)
	var fk := [181, a[0], a[1], a[2], a[3]]
	# 芙空没解锁：带着芙空（本机自选那种档）赢，只解锁芙空，不连着给咩咩子
	XTianqiPlaceholders.unlock_override = {181: true}
	var s := _state("lianyu", fk)
	_lock()
	await _fight(s, 1)
	check("mie.not_same_fight", XTianqiPlaceholders.formally_unlocked(181) and not XTianqiPlaceholders.formally_unlocked(182))
	# 带着芙空、超过回合也行，哪个难度都看
	var h := await _fight(s, 12)
	check("mie.any_rounds", _is(BOTH) and h.toasts().size() == 1 and str(h.toasts()[0]).begins_with("已解锁伙伴「咩咩子」"), h.toasts())
	_lock(["fukong"])
	await _fight(_state("jiusi", fk), 1)
	check("mie.jiusi_no", _is([181]))
	await _fight(_state("zhengdao", fk), 9)
	check("mie.zhengdao", _is(BOTH))
	_lock(["fukong"])
	await _fight(_state("lianyu", a), 1)
	check("mie.needs_fukong_fielded", _is([181]))
	for res in [1, 2, -1]:
		await _fight(_state("lianyu", fk), 1, res)
		check("mie.result%d_no" % res, _is([181]))
	# 中途倒下也算
	await _fight(_state("lianyu", fk), 4, 0, func(l):
		var f: XActor = l.actors[0]
		f.hp = 0
		f.add_state(1)
		check("mie.dead_setup", int(f.actor_id) == 181 and not f.is_alive()))
	check("mie.dead_counts", _is(BOTH))
	# 证道的助力位：一直没换上来不算；换上来算；开场在场、后来换下去也算
	var helper := [a[0], a[1], a[2], a[3], 181]
	_lock(["fukong"])
	await _fight(_state("zhengdao", helper), 1)
	check("mie.helper_not_fielded", _is([181]))
	await _fight(_state("zhengdao", helper), 1, 0, func(l): check("mie.swap_in", l.tianqi_swap(l.actors[0]) != null))
	check("mie.helper_swapped_in", _is(BOTH))
	_lock(["fukong"])
	await _fight(_state("zhengdao", fk), 1, 0, func(l): check("mie.swap_out", l.tianqi_swap(l.actors[0]) != null and not l.actors.any(func(x): return int(x.actor_id) == 181)))
	check("mie.swapped_out_counts", _is(BOTH))


func _persist() -> void:
	_lock()
	await _fight(_state("lianyu", weak.slice(0, 5)), 1)
	XConfig._loaded_path = "<unloaded>"  # 丢掉内存，从盘上读
	XConfig._values = {}
	XState.current = null
	check("persist.disk", _is([181]))
	# 单独记一次就要落盘：整场结算里别处也会写配置，会把漏写盖住
	_lock()
	XConfig._write()  # 盘上也清空，不然读回来的是上一场写的
	XConfig.tianqi_unlock_mark("fukong")
	XConfig._loaded_path = "<unloaded>"
	XConfig._values = {}
	check("persist.mark_writes", _is([181]))
	check("persist.not_exported", XConfigTransfer.PROGRESS.has("codexTianqiUnlocks") and not XConfigTransfer.current_settings().has("codexTianqiUnlocks"))
	var other := _state("jianxian", weak.slice(0, 5))
	check("persist.other_save", not XTianqiPlaceholders.hidden(181, other) and XTianqiPlaceholders.hidden(182, other))


# ---- 二、没解锁 ----

func _snapshot() -> Dictionary:
	XState.current = null  # 开新局时当前没有启封存档
	var rolls := []
	for key in KEYS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261225
		for _i in 200:
			rolls.append(XTianqi.roll_lineup(key, rng))
	var s := _state("lianyu", weak.slice(0, 5))
	s.orb_seed = 20261225  # 抽角色的种子由它派生
	var offers := []
	for n in 6:
		s.flags.tianqi["draws"] = n
		s.flags.tianqi.erase("offer")
		offers.append(XTianqi.draw_offer(s))
	var clothes := []
	for c in 8:
		clothes.append(XChangeClothes.list(c).map(func(d): return int(d.id)))
	var l := XBattleLogic.new()
	l.elite_roll = 100.0
	l.setup(2, s)
	XBattleEventRunner.new(l, XDB.rec("CommonEvents", 17).list).advance()  # 扫 1～998 号角色
	return {"rolls": rolls, "pools": KEYS.map(func(k): return XTianqi.pool(k)), "offers": offers, "clothes": clothes,
		"supers": [XTianqiSkills.ids(XTier.SUPER, true), XTianqiSkills.ids(XTier.SUPER)], "event": s.actors.keys()}


func _locked() -> void:
	_lock()
	for id in BOTH:
		XTianqiSkills._tier.erase(id)  # 基线：超强者名单里没有他俩（T922 之前）
	var base := _snapshot()
	XTianqiSkills.reload_table()
	XTianqiSkills.data()
	var now := _snapshot()
	check("locked.in_roster", BOTH.all(func(id): return XTianqiSkills._tier.get(id) == XTier.SUPER))
	print("LOCKED_HASH=", hash(now.rolls), " ", hash(now.offers), " ", hash(now.pools), " ", hash(now.clothes), " ", hash(now.supers))
	for k in base:
		check("locked.same." + k, now[k] == base[k])
	check("locked.none", not str(now).contains("181") and not str(now).contains("182"))
	var s := XState.current
	for id in BOTH:
		var inf := XSkinBookPage.actor_info(id)
		var hint: Array = inf.get("hint", [])
		check("locked.book.%d" % id, bool(inf.get("silhouette", false)) and not inf.has("params") and hint.size() == 2 and hint[0] == "尚未解锁", inf)
		check("locked.hidden.%d" % id, XTianqiPlaceholders.hidden(id, s) and XImportedBalance.is_disabled_actor(id, s))
	check("locked.cond.181", XTianqiUnlock.condition_text(181) == "解锁条件：于炼狱或证道难度，%d 回合内击败 36 层骑士" % int(XTianqiUnlock.rule(181).max_rounds), XTianqiUnlock.condition_text(181))
	check("locked.cond.182", XTianqiUnlock.condition_text(182) == "解锁条件：解锁芙空后，携芙空上场，于炼狱或证道难度击败 36 层骑士", XTianqiUnlock.condition_text(182))
	var ops := XActorBook.status_ops(182, func(t, _z): return 10.0 * t.length())
	check("locked.old_book", "".join(PackedStringArray(ops.slice(2).map(func(o): return o[1]))) == XTianqiUnlock.condition_text(182), ops)
	check("locked.no_cond_others", [183, 184, 185, 186, 187].all(func(id): return XTianqiPlaceholders.silhouette_lines(id) == ["尚未解锁"]))


# ---- 三、解锁后 ----

func _unlocked() -> void:
	var p0 := KEYS.map(func(k): return XTianqi.pool(k))
	_lock(["fukong", "miemiezi"])
	for i in KEYS.size():
		var p := XTianqi.pool(KEYS[i])
		check("open.pool." + KEYS[i], p[XTier.SUPER] == p0[i][XTier.SUPER] + (BOTH if i >= 2 else []) and p[XTier.STRONG] == p0[i][XTier.STRONG] and p[XTier.WEAK] == p0[i][XTier.WEAK], p[XTier.SUPER])
	for key in ["jianxian", "jiusi", "lianyu", "zhengdao"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var seen := {}
		var bad := 0
		for _i in 500:
			var one := XTianqi.roll_lineup(key, rng)
			bad += 0 if XTianqi.lineup_ok(key, one) else 1
			for id in one:
				seen[id] = int(seen.get(id, 0)) + 1
		var sup: Array = XTianqi.pool(key)[XTier.SUPER]
		var mean: float = sup.reduce(func(t, id): return t + int(seen.get(id, 0)), 0) / float(maxi(sup.size(), 1))
		var near := BOTH.all(func(id): return absf(int(seen.get(id, 0)) - mean) <= 5.0 * sqrt(mean))  # 和别的超强者一样常见
		check("open.roll." + key, bad == 0 and (near and mean > 10.0 if key != "jianxian" else not seen.has(181) and not seen.has(182)), [bad, mean, seen.get(181), seen.get(182)])
	# 抽进队：真能用
	var s := _state("lianyu", weak.slice(0, 5))
	s.map_id = 4
	check("open.not_auto_join", not s.party.has(181) and not s.party.has(182))
	s.flags.tianqi["draws"] = 4
	s.flags.tianqi["offer"] = [181, 182, 95, 107, 108]
	check("open.draw_pool", BOTH.all(func(id): return XTianqi.draw_pool(s, [XTier.SUPER]).has(id)))
	check("open.draw_ready", XTianqi.draw_ready(s), [XTianqi.draws_earned(s), XTianqi.draws_used(s)])
	check("open.take", XTianqi.take_draw(s, 181) and s.party.has(181) and s.actor(181).class_id == XTianqiFukong.CLASS_FUKONG
		and s.actor(181).raw_equip_list().any(func(e): return e is Dictionary and int(e.get("base", 0)) == 8121))
	check("open.label", XTianqi._actor_label(182) == "咩咩子【超强者】", XTianqi._actor_label(182))
	check("open.roster", XTianqiSkills.ids(XTier.SUPER).slice(-2) == BOTH)
	var clothes := []
	for c in 8:
		clothes.append_array(XChangeClothes.list(c).map(func(d): return int(d.id)))
	check("open.clothes", BOTH.all(func(id): return clothes.has(id)))
	check("open.book", BOTH.all(func(id): return not XTianqiPlaceholders.book_silhouette(id) and XSkinBookPage.actor_info(id).has("params")))
	# 存盘冷读：人还在
	var before := s.party.duplicate()
	check("open.save", XSave.save(1))
	XState.current = null
	check("open.cold_load", XSave.load_slot(1) and XState.current.party == before and XState.current.actor(181).class_id == XTianqiFukong.CLASS_FUKONG)
	# 开局选人页
	XState.current = null
	var page := await _lineup_page([181, 182, weak[0], weak[1], weak[2]])
	var want_titles := ["银翼天空霸主", "无尽噬龙暴君"]
	for i in 2:
		var texts: Array = page.find_child("TianqiActor%d" % i, true, false).find_children("*", "Label", true, false).map(func(n): return n.text)
		check("open.card.%d" % BOTH[i], texts.has(XTianqiPlaceholders.name_of(BOTH[i])) and texts.has(want_titles[i]) and texts.has(XTier.SUPER) and texts.size() == (4 if i == 0 else 3), texts)  # 名字、称号、档位（1 号位多一个角标）
	page.queue_free()
	await _frames()


func _lineup_page(lineup: Array) -> Node:
	var p := XTianqiStartPage.new()
	add_child(p)
	await _frames(2)
	p.build_lineup(3, "lianyu", lineup, func(): pass)
	await _frames(40)
	return p


# ---- 四、别的档、别的入口 ----

func _others() -> void:
	# 西游档：解锁与否，看到的、战斗里的都一样
	var snap := func() -> Array:
		var x := XState.new_game(3, 23, [8, 9, 10])
		XState.current = x
		for id in BOTH:
			x.add_actor(id)
		var l := XBattleLogic.new()
		l.elite_roll = 100.0
		l.setup(2, x)
		l.start_turn()
		l.end_battle(0)
		return [x.party, x.actors.keys(), XActorBook.index_ids(), range(8).map(func(c): return XChangeClothes.list(c).map(func(d): return int(d.id))),
			XTier.ids(XTier.SUPER), XTianqiSkills.ids(XTier.SUPER), XTianqiUnlock.fight.is_empty(), XTianqiUnlock.starters.is_empty()]
	_lock()
	var a: Array = snap.call()
	_lock(["fukong", "miemiezi"])
	var b: Array = snap.call()
	check("west.same", a == b and a[6] and a[7] and not a[0].has(181), [a[0], b[0]])
	_lock()
	var x := XState.current
	XTianqiUnlock.fight = {"state": x.get_instance_id(), "fielded": [181], "result": 0, "rounds": 1}
	check("west.no_settle", XTianqiUnlock.settle(x).is_empty() and _is([]))
	# 里德、四骑士：配置里硬塞键也不放开
	_lock(["reincarnated_reid", "knight_war", "fukong"])
	check("reid.closed", [183, 184, 185, 186, 187].all(func(id): return not XTianqiPlaceholders.formally_unlocked(id)) and not XTianqi.pool("zhengdao")[XTier.SUPER].has(183))
	# 发行构建：没有本机自选，照正式条件解锁、进池
	var open0 := XTianqi.RELEASE_OPEN
	XTianqi.RELEASE_OPEN = true
	ReleaseEntry.simulate_release = true
	_lock()
	check("release.locked", not XTianqi.pool("lianyu")[XTier.SUPER].has(181))
	var h := await _fight(_state("lianyu", weak.slice(0, 5)), 1)
	check("release.unlock", _is([181]) and h.toasts().size() == 1 and XTianqi.pool("lianyu")[XTier.SUPER].has(181) and not XTianqi.local_free_pick())
	ReleaseEntry.simulate_release = false
	XTianqi.RELEASE_OPEN = open0
	# 本机自选：没解锁时照旧只进自选池；解锁后不重复列
	var flag := XSave.dir().path_join("free_pick_t922")
	var f := FileAccess.open(flag, FileAccess.WRITE)
	f.store_string("1")
	f.close()
	XTianqi.local_free_pick_override = flag
	XState.current = null
	_lock()
	check("pick.locked", BOTH.all(func(id): return XTianqi.free_pick_pool("lianyu")[XTier.SUPER].count(id) == 1 and not XTianqi.pool("lianyu")[XTier.SUPER].has(id)))
	_lock(["fukong"])
	var sup: Array = XTianqi.free_pick_pool("lianyu")[XTier.SUPER]
	check("pick.unlocked", BOTH.all(func(id): return sup.count(id) == 1) and XTianqi.pool("lianyu")[XTier.SUPER].has(181) and not XTianqi.pool("lianyu")[XTier.SUPER].has(182), sup)
	# 用自选的芙空打赢：规则一样，解锁芙空、不连着给咩咩子
	_lock()
	var s := XTianqi.start_new_game(3, "lianyu", [181] + weak.slice(0, 4))
	XTianqi.take_pending()
	XState.current = s
	for id in s.flags.tianqi.lineup:
		s.add_actor(int(id))
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = "war"
	XTianqiWarLine.progress(s)["stage"] = XTianqiWarLine.STAGE_DONE
	await _fight(s, 1)
	check("pick.win", s.battle_slots.has(181) and _is([181]))
	XTianqi.local_free_pick_override = ""
	DirAccess.remove_absolute(flag)
	# 回退开关
	XTianqiUnlock.ENABLED = false
	_lock(["fukong"])
	check("off", _is([]) and XTianqiUnlock.condition_text(181) == "")
	XTianqiUnlock.ENABLED = true
	_lock()


# ---- 五、真地图真战斗 ----

func _real() -> void:
	_lock()
	var s := _state("lianyu", weak.slice(0, 5))
	s.map_id = 4
	s.x = XTianqi.HALL_POS.x
	s.y = XTianqi.HALL_POS.y
	s.flags.tianqi["draws"] = XTianqi.DRAW_MAX  # 大厅里不再弹抽角色
	for id in s.party:
		s.actor(id).change_level(99)
		s.actor(id).recover_all()
	get_tree().change_scene_to_file(MAP_SCENE)
	var ready := await _wait(func(): return get_tree().current_scene is XMapScene and get_tree().current_scene.player != null and not get_tree().current_scene.busy, 3000)
	check("real.map", ready)
	if not ready:
		return
	var m := get_tree().current_scene as XMapScene
	var got := []
	_final(m, s, got)
	Engine.time_scale = 6.0
	var turns := [0]
	for _i in 20000:
		if not got.is_empty() or not XTianqiUnlock.fight.is_empty() and int(XTianqiUnlock.fight.result) == 0:
			break
		for b in m.find_children("*", "", true, false).filter(func(n): return n is XBattleScene):
			turns[0] = maxi(turns[0], int(b.logic.turn))
			for e in b.logic.enemies:
				if e.is_alive():
					e.hp = 0.0
					e.add_state(1)  # 骑士直接倒下：要看的是真战斗画面走完收场后，名单、回合、结果都接上
		await get_tree().process_frame
	Engine.time_scale = 1.0
	var f := XTianqiUnlock.fight.duplicate(true)
	check("real.record", int(f.get("result", -1)) == 0 and int(f.rounds) == turns[0] and turns[0] >= 1 and f.fielded == weak.slice(0, 4), [f, turns[0]])
	if out_dir != "":
		XMessageBox.auto = false
		var shown := await _wait_toast(m)
		check("real.toast_shown", shown)
		await _shots("解锁提示", func(): await get_tree().create_timer(6.0).timeout)  # 等字出全、成就弹窗散掉
		XMessageBox.auto = true
		return
	await _wait(func(): return not got.is_empty(), 6000)
	check("real.unlock", got == [0] and _is([181] if turns[0] <= int(XTianqiUnlock.rule(181).max_rounds) else []), [got, turns[0]])
	await _wait(func(): return not m.busy, 600)
	await _frames(30)
	m.queue_free()
	await _frames(10)


func _final(m: XMapScene, s: XState, got: Array) -> void:
	got.append(await XTianqiWarLine.run_final(m, s))


## 一句一句按过去，停在解锁那句
func _wait_toast(m: XMapScene) -> bool:
	for _i in 4000:
		if str(m.message._msg.get("lines", [])).contains("已解锁伙伴"):
			await _frames(60)
			return true
		if _i % 10 == 0:
			for down in [true, false]:
				var ev := InputEventAction.new()
				ev.action = "ui_accept"
				ev.pressed = down
				Input.parse_input_event(ev)
				await get_tree().process_frame
		await get_tree().process_frame
	return false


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


func _drop() -> void:
	for c in get_children():
		c.queue_free()


func _screens() -> void:
	_lock()
	var m := get_tree().current_scene
	if m != null:
		m.queue_free()
	await _frames(3)
	XState.current = _state("lianyu", weak.slice(0, 5))
	await get_tree().create_timer(6.0).timeout  # 等成就弹窗散掉
	for skin in [true, false]:
		XConfig._values["codexUiSkin"] = skin
		for id in BOTH:
			await _shots("图鉴剪影_%s%s" % [XTianqiPlaceholders.name_of(id), "" if skin else "_旧界面"], func():
				_drop()
				var book := XActorBook.new()
				add_child(book)
				await _frames(4)
				book.select(XActorBook.index_ids().find(id))
				await _frames(20))
	XConfig._values["codexUiSkin"] = true
	_drop()
	# 解锁后：随机阵容真抽到两人（从种子 1 起找第一个同时有他俩的炼狱阵容）
	XState.current = null
	_lock(["fukong", "miemiezi"])
	var rng := RandomNumberGenerator.new()
	var lineup := []
	for sd in range(1, 20000):
		rng.seed = sd
		lineup = XTianqi.roll_lineup("lianyu", rng)
		if lineup.has(181) and lineup.has(182):
			print("ROLL_SEED=", sd, " ", lineup)
			break
	await _shots("随机阵容抽到", func():
		_drop()
		await _lineup_page(lineup))
	_drop()
