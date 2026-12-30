extends Node
## T997 四骑士站位专项：horsemen.json 的 layout 进战场（脚底、绘制次序、补位、默认目标）、勇者终末变大（只是画面）、战斗结果跟站位无关。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
## 各线身体右缘不许越过：普通首领战敌方最右可见像素中位数 344（tests/tools/t997_shots.gd --base 量 525 只单只首领）＋Kyo 看图后右移的 60
const BOSS_RIGHT := 404.0
var results: Array = []


class SceneProbe extends XBattleScene:
	func _main() -> void:
		pass


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state(line: String) -> XState:
	var lineup := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 4)
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = line
	XState.current = s
	for id in lineup:
		s.actor(id).add_param(0, 20000000.0)
		s.actor(id).recover_all()
	return s


func _battle(line: String, mode := "body") -> SceneProbe:
	XTianqiHorsemen.prepare(line, _state(line), mode)
	var sc := SceneProbe.new()
	sc.fade_in = false
	sc.setup(1, false, true, {})
	add_child(sc)
	return sc


func _run() -> void:
	XMessageBox.auto = true
	TestEnv.isolate("xiyou_t997_horsemen_layout")
	XUiSkin.FORCE = true
	for line in XTianqiHorsemen.LINES:
		for mode in XTianqiHorsemen.MODES:
			await _spots(line, mode)
	await _refill()
	await _default_target()
	await _finale()
	_same_result()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _spots(line: String, mode: String) -> void:
	var sc := _battle(line, mode)
	var tag := "%s_%s" % [line, mode]
	var spots: Dictionary = XTianqiHorsemen.data().layout[line]
	var f := XTianqiHorsemen.fight(sc.logic)
	var solo: bool = f.adds.is_empty()  # 只有骑士自己：普通首领位
	var kp: Array = spots.get("solo", spots.knight) if solo else spots.knight
	var want := [Vector2(kp[0], kp[1])]
	for i in f.adds.size():
		want.append(Vector2(spots.adds[i][0], spots.adds[i][1]))
	var got: Array = sc.logic.enemies.map(func(e): return sc.sprites[e].home)
	_check("spots_" + tag, got == want, [got, want])
	var far := sc.logic.enemies.filter(func(e):
		var sp: XBattlerSprite = sc.sprites[e]
		return sp.home.x + sp.body_center_x() + sp.width() / 2.0 > BOSS_RIGHT + 6.0)  # 图宽含几像素透明边
	_check("gap_" + tag, far.is_empty(), far.map(func(e): return [sc.sprites[e].home, sc.sprites[e].width()]))
	sc._target_pool = sc.logic.enemies
	var missed := sc.logic.enemies.filter(func(e):
		var sp: XBattlerSprite = sc.sprites[e]
		return not is_same(sc._nearest_target(sc._origin + sp.home + Vector2(sp.body_center_x(), -sp.height() / 2.0)), e))
	_check("click_hits_self_" + tag, missed.is_empty(), missed.size())
	var order: Array = sc.logic.enemies.duplicate()
	order.sort_custom(func(a, b): return sc.sprites[a].get_index() < sc.sprites[b].get_index())
	var ys := order.map(func(e): return sc.sprites[e].home.y)
	var sorted := ys.duplicate()
	sorted.sort()
	_check("lower_on_top_" + tag, ys == sorted, ys)
	sc.queue_free()
	await get_tree().process_frame


## 援军按空位补，箭尖先补；倒下的位子别人不挪
func _refill() -> void:
	var sc := _battle("war")
	var lg := sc.logic
	var f := XTianqiHorsemen.fight(lg)
	_check("first_wave_front", range(5).map(func(i): return f.adds[i].is_alive() and not f.adds[i].hidden) == [true, true, true, false, false])
	var homes: Array = f.adds.map(func(e): return sc.sprites[e].home)
	for i in [0, 2]:
		f.adds[i].hp = 0.0
		f.adds[i].refresh_resources()
		lg._die(f.adds[i])
	XTianqiHorsemen._summon(lg, f, f.adds.filter(func(e): return not e.is_alive())[0])
	_check("tip_dead_tip_back", f.adds[0].is_alive() and not f.adds[2].is_alive())
	XTianqiHorsemen._reinforce(lg, f)
	_check("wave_fills_all_holes", f.adds.all(func(e): return e.is_alive()))
	_check("nobody_moved", f.adds.map(func(e): return sc.sprites[e].home) == homes)
	sc.queue_free()
	await get_tree().process_frame


## 选敌默认还是指着骑士（换站位前他一直在最右）
func _default_target() -> void:
	for line in ["war", "famine", "plague"]:
		var sc := _battle(line)
		sc._active = sc.logic.actors[0]
		sc._pick_target(XDB.rec("Skills", 1), sc.logic.actors[0])
		await get_tree().process_frame
		_check("default_target_" + line, is_same(sc._hover, sc.logic.enemies[0]))
		sc._picked.emit("cancel")
		await get_tree().process_frame
		sc.queue_free()
		await get_tree().process_frame


func _finale() -> void:
	_check("finale_steps", [0, 1, 3, 5, 9].map(func(n): return roundi(XTianqiHorsemenArt.finale_scale(n) * 100.0)) == [100, 105, 115, 125, 125])
	var sc := _battle("death")
	var kn: XEnemy = sc.logic.enemies[0]
	var sp: XBattlerSprite = sc.sprites[kn]
	await get_tree().process_frame
	var h := sp.height()
	var before := [kn.mhp, kn.atk, kn.def, kn.agi]
	XTianqiHorsemen.fight(sc.logic).finale = 5
	await get_tree().create_timer(2.5).timeout
	_check("finale_grown", is_equal_approx(sp.body_scale, 1.25) and absf(sp.height() - h * 1.25) < 0.5 and sp.position == sp.home
		and is_equal_approx(sp.cursor.position.y, -sp.height()), [sp.body_scale, sp.height(), h, sp.position])
	_check("finale_crisp", sp.sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and (not XGraphics.crisp_on() or bool((sp.sprite.material as ShaderMaterial).get_shader_parameter("crisp"))))
	var gbox: Control = sc.gauges[kn].box
	_check("finale_plate_moves", gbox.position.y > sp.position.y - 27.0 + XTianqiHorsemenArt.NAMEPLATE_DROP, gbox.position.y)
	_check("finale_only_looks", before == [kn.mhp, kn.atk, kn.def, kn.agi])
	# 演出里按读数走：读数还是 5 层时不缩
	sc.show_views(sc.logic.views())
	XTianqiHorsemen.fight(sc.logic).finale = 0
	await get_tree().create_timer(0.5).timeout
	_check("finale_waits_for_play", is_equal_approx(sp.body_scale, 1.25), sp.body_scale)
	sp.view = {}
	sc.clear_views()
	await get_tree().create_timer(2.5).timeout
	_check("finale_back", is_equal_approx(sp.body_scale, 1.0), sp.body_scale)
	sc.queue_free()
	await get_tree().process_frame


## 同种子打 6 回合，把站位全改掉再打一遍：每人血量与日志条数逐项相同
func _same_result() -> void:
	for line in XTianqiHorsemen.LINES:
		var runs := []
		var start := _state(line)  # 新档自带的装备是随机掷的：同一份存档读三次
		var base := start.to_dict()
		for moved in [false, false, true]:
			XTianqiHorsemen.reload_table()
			var spots: Dictionary = XTianqiHorsemen.data().layout[line]
			for p in ([spots.knight] + spots.adds) if moved else []:
				p[0] = 500 - p[0]
				p[1] = p[1] + 90
			seed(20261230)
			var s := XState.from_dict(base.duplicate(true))
			s.random_master = XRandomStream.hex64(20261230)  # 随机流不进存档，每次读完再钉
			s.orb_seed = 7319
			XState.current = s
			XTianqiHorsemen.prepare(line, s)
			var lg := XBattleLogic.new()
			lg.setup(0, s)
			var trace := []
			for t in 6:
				var acts := {}
				for a in lg.actors:
					acts[a] = [XDB.rec("Skills", 1), lg.enemies[0]]
				var logs := lg.run_turn(acts)
				trace.append([logs.size(), (lg.actors + lg.enemies).map(func(b): return [b.hp, b.mp, b.tp, b.state_ids.duplicate()])])
			lg.end_battle(0)
			runs.append(trace)
		_check("same_seed_repeats_" + line, runs[0] == runs[1], _first_diff(runs[0], runs[1]))
		_check("same_result_" + line, runs[0] == runs[2], _first_diff(runs[0], runs[2]))
	XTianqiHorsemen.reload_table()


func _first_diff(a: Array, b: Array) -> Array:
	for t in a.size():
		if a[t] != b[t]:
			for i in a[t][1].size():
				if a[t][1][i] != b[t][1][i]:
					return [t, i, a[t][0], b[t][0], a[t][1][i], b[t][1][i]]
			return [t, a[t][0], b[t][0]]
	return []
