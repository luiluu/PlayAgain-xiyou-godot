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
	await _famine_treasure_clear()
	await _full_party_art_no_overlap()
	await _war_full_layout_clear()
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


## T999 返修1／T1004 塌团接入：做题家满员（3 塌团）无互盖，二／三阶左侧法宝距 B ≥6 px、三阶待机右侧法宝不压 A 身体
func _famine_treasure_clear() -> void:
	var sc := _battle("famine")
	var lg := sc.logic
	var f := XTianqiHorsemen.fight(lg)
	var kn: XEnemy = lg.enemies[0]
	var sp_k: XBattlerSprite = sc.sprites[kn]
	var add_a: XEnemy = f.adds[0]
	var add_b: XEnemy = f.adds[1]
	var add_c: XEnemy = f.adds[2]
	var sp_a: XBattlerSprite = sc.sprites[add_a]
	var sp_b: XBattlerSprite = sc.sprites[add_b]
	var sp_c: XBattlerSprite = sc.sprites[add_c]
	_check("famine_bc_coords", sp_b.home == Vector2(134, 250) and sp_c.home == Vector2(134, 577)
		and sp_k.home == Vector2(232, 450) and sp_a.home == Vector2(349, 418),
		[sp_b.home, sp_c.home, sp_k.home, sp_a.home])
	await get_tree().process_frame
	var rects := {}
	for e in lg.enemies:
		rects[e] = _ui_rects(sc, e)
	var b_ui: Dictionary = rects[add_b]
	_check("famine_b_on_screen", b_ui.plate.position.x >= 6.0 and b_ui.body.position.y >= 150.0, [b_ui.plate, b_ui.body])
	var fam_over := _find_overlaps(lg.enemies, rects, true)
	var c_hp: Rect2 = rects[add_c].hp
	_check("famine_full_no_overlap", fam_over.is_empty() and c_hp.end.y <= XSkinOTBBar.occupied_rect().position.y, [fam_over, c_hp])
	for phase in [2, 3]:
		f.seniority = 5 if phase == 2 else 10
		XTianqiHorsemen._check_phase(lg, f)
		XTianqiHorsemenArt.update_sprite(sp_k)
		var layer := (sp_k.sprite as Sprite2D).get_node_or_null("horsemen_famine_treasures") as Sprite2D
		var img := layer.texture.get_image()
		if img.is_compressed():
			img.decompress()
		var min_gap := 9999.0
		var idle_r_gap := 9999.0
		for m in ["walk", "thrust", "spell", "swing", "damage"]:
			for fi in range(3):
				var reg: Rect2i = Rect2i(sp_k.look.frame(m, fi).rect)
				var sub := img.get_region(reg)
				var used := sub.get_used_rect()
				if not used.has_area():
					continue
				var origin := sp_k.home - Vector2(reg.size.x / 2.0, reg.size.y)
				# 左侧法宝（x < 格中线 96）校验与 B 身体／名牌／血条／状态图标的最小间隙
				var left_w := mini(used.end.x, int(reg.size.x / 2)) - used.position.x
				if left_w > 0:
					var lsub := sub.get_region(Rect2i(used.position.x, used.position.y, left_w, used.size.y))
					var lused := lsub.get_used_rect()
					if lused.has_area():
						var trect := Rect2(origin + Vector2(used.position.x + lused.position.x, used.position.y + lused.position.y), Vector2(lused.size))
						for ur in [b_ui.body, b_ui.plate, b_ui.hp, b_ui.icon]:
							var dx := maxf(ur.position.x - trect.end.x, maxf(0.0, trect.position.x - ur.end.x))
							var dy := maxf(ur.position.y - trect.end.y, maxf(0.0, trect.position.y - ur.end.y))
							min_gap = minf(min_gap, maxf(dx, dy))
				# 待机帧右侧法宝（x >= 格中线 96）不得压住塌团 A 身体
				if m == "walk":
					var rsub := sub.get_region(Rect2i(int(reg.size.x / 2), 0, int(reg.size.x / 2), reg.size.y))
					var rused := rsub.get_used_rect()
					if rused.has_area():
						var rrect := Rect2(origin + Vector2(int(reg.size.x / 2) + rused.position.x, rused.position.y), Vector2(rused.size))
						var ab: Rect2 = rects[add_a].body
						var dx := maxf(ab.position.x - rrect.end.x, maxf(0.0, rrect.position.x - ab.end.x))
						var dy := maxf(ab.position.y - rrect.end.y, maxf(0.0, rrect.position.y - ab.end.y))
						idle_r_gap = minf(idle_r_gap, maxf(dx, dy))
		_check("famine_p%d_treasure_clear_b" % phase, min_gap >= 6.0, min_gap)
		if phase == 3:
			_check("famine_p3_idle_treasure_clear_a", idle_r_gap >= 3.0, idle_r_gap)
	sc.queue_free()
	await get_tree().process_frame


## 提取单个精灵可见图层列表：每项 {img, region: Rect2i, dst: Rect2, flip_h: bool}（画面坐标）
func _sprite_layers(sp: XBattlerSprite, include_extras := true) -> Array:
	var out := []
	var body := sp.sprite as Sprite2D
	var bimg := body.texture.get_image()
	if bimg.is_compressed():
		bimg.decompress()
	var breg := Rect2i(body.region_rect) if body.region_enabled else Rect2i(Vector2i.ZERO, bimg.get_size())
	var bo := body.offset - (Vector2(breg.size) / 2.0 if body.centered else Vector2.ZERO)
	out.append({"img": bimg, "region": breg, "dst": Rect2(sp.position + bo * body.scale.abs(), Vector2(breg.size) * body.scale.abs()), "flip_h": body.flip_h})
	if include_extras:
		for extra in [sp.get_node_or_null("horsemen_plague_shield"), body.get_node_or_null("horsemen_famine_treasures")]:
			if extra != null and extra.visible:
				var t := extra as Sprite2D
				var eimg := t.texture.get_image()
				if eimg.is_compressed():
					eimg.decompress()
				var ereg := Rect2i(t.region_rect) if t.region_enabled else Rect2i(Vector2i.ZERO, eimg.get_size())
				var eo := t.offset - (Vector2(ereg.size) / 2.0 if t.centered else Vector2.ZERO)
				out.append({"img": eimg, "region": ereg, "dst": Rect2(sp.position + t.position + eo * t.scale.abs(), Vector2(ereg.size) * t.scale.abs()), "flip_h": t.flip_h})
	return out


func _layer_alpha_at(layer: Dictionary, screen_pt: Vector2) -> float:
	var dst: Rect2 = layer.dst
	if not dst.has_point(screen_pt):
		return 0.0
	var reg: Rect2i = layer.region
	var u := (screen_pt.x - dst.position.x) / maxf(dst.size.x, 0.001)
	var v := (screen_pt.y - dst.position.y) / maxf(dst.size.y, 0.001)
	if bool(layer.flip_h):
		u = 1.0 - u
	var px := clampi(reg.position.x + floori(u * reg.size.x), reg.position.x, reg.end.x - 1)
	var py := clampi(reg.position.y + floori(v * reg.size.y), reg.position.y, reg.end.y - 1)
	return (layer.img as Image).get_pixel(px, py).a


func _layers_bounds(layers: Array) -> Rect2:
	var out := Rect2()
	for layer in layers:
		var img: Image = layer.img
		var reg: Rect2i = layer.region
		var used := Rect2(img.get_region(reg).get_used_rect())
		if not used.has_area():
			continue
		if bool(layer.flip_h):
			used.position.x = reg.size.x - used.end.x
		var dst: Rect2 = layer.dst
		var sx := dst.size.x / maxf(float(reg.size.x), 1.0)
		var sy := dst.size.y / maxf(float(reg.size.y), 1.0)
		var r := Rect2(dst.position + Vector2(used.position.x * sx, used.position.y * sy), Vector2(used.size.x * sx, used.size.y * sy))
		out = r if not out.has_area() else out.merge(r)
	return out


## 逐像素统计两组图层在画面上的真实不透明像素重叠数（alpha > 0.1）
func _pixel_overlap(layers_a: Array, layers_b: Array) -> int:
	var cnt := 0
	for la in layers_a:
		for lb in layers_b:
			var inter: Rect2 = (la.dst as Rect2).intersection(lb.dst as Rect2)
			if not inter.has_area():
				continue
			var x0 := floori(inter.position.x)
			var y0 := floori(inter.position.y)
			var x1 := ceili(inter.end.x)
			var y1 := ceili(inter.end.y)
			for y in range(y0, y1):
				for x in range(x0, x1):
					var pt := Vector2(x + 0.5, y + 0.5)
					if _layer_alpha_at(la, pt) > 0.1 and _layer_alpha_at(lb, pt) > 0.1:
						cnt += 1
	return cnt


func _rect_layer_overlap(rect: Rect2, layers: Array) -> int:
	var cnt := 0
	for layer in layers:
		var inter := rect.intersection(layer.dst as Rect2)
		if not inter.has_area():
			continue
		var x0 := floori(inter.position.x)
		var y0 := floori(inter.position.y)
		var x1 := ceili(inter.end.x)
		var y1 := ceili(inter.end.y)
		for y in range(y0, y1):
			for x in range(x0, x1):
				if _layer_alpha_at(layer, Vector2(x + 0.5, y + 0.5)) > 0.1:
					cnt += 1
	return cnt


## 合批 1230b 交叉断言（T997 × T999）：四条线站位与新图合在一起，满员（含终末 5 层、5 援军、做题家 1/2/3 阶法宝、混子开盾＋三小弟）无互盖
func _full_party_art_no_overlap() -> void:
	XTianqiHorsemenArt.ENABLED = true
	var cases := [
		["death_0", "death", 0, false, 1],
		["death_5", "death", 5, false, 1],
		["war_full", "war", 0, false, 1],
		["famine_p1_full", "famine", 0, false, 1],
		["famine_p2_full", "famine", 0, false, 2],
		["famine_p3_full", "famine", 0, false, 3],
		["plague_full_shield", "plague", 0, true, 2],
	]
	for row in cases:
		var tag: String = row[0]
		var line: String = row[1]
		var finale_n: int = row[2]
		var shield_on: bool = row[3]
		var phase: int = row[4]
		var sc := _battle(line, "body")
		var lg := sc.logic
		var f := XTianqiHorsemen.fight(lg)
		var kn: XEnemy = lg.enemies[0]
		for e in f.adds:
			if not e.is_alive() or e.hidden:
				XTianqiHorsemen._summon(lg, f, e)
			sc._set_enemy_shown(e)
			sc.sprites[e].appeared = true
		if line == "death":
			f.finale = finale_n
		elif line == "famine":
			f.seniority = 0 if phase == 1 else (5 if phase == 2 else 10)
			XTianqiHorsemen._check_phase(lg, f)
		elif line == "plague" and shield_on:
			f.phase = 2
			f.shield_open = true
			f.broken_turn = -1
		XTianqiHorsemenArt.sync_fight(lg)
		for e in lg.enemies:
			XTianqiHorsemenArt.update_sprite(sc.sprites[e])
		if line == "death" and finale_n > 0:
			await get_tree().create_timer(2.5).timeout
		else:
			await get_tree().process_frame
			await get_tree().process_frame
		# 1. 新图接入确认
		var art_ok := XTianqiHorsemenArt.is_animated_knight(kn)
		if line == "plague":
			var sh := sc.sprites[kn].get_node_or_null("horsemen_plague_shield") as Sprite2D
			art_ok = art_ok and sh != null and sh.visible and f.adds.size() == 3 and f.adds.all(func(m): return XTianqiHorsemenArt.is_animated_minion(m))
		elif line == "famine" and phase >= 2:
			var tl := (sc.sprites[kn].sprite as Sprite2D).get_node_or_null("horsemen_famine_treasures") as Sprite2D
			art_ok = art_ok and tl != null and tl.visible
		_check("cross_art_active_" + tag, art_ok)
		# 2. 提取敌方全体像素图层、实像素包围盒、独立名牌框与独立小血条框，以及我方最左实像素
		var enemies: Array = lg.enemies.filter(func(e): return not e.hidden and e.is_alive())
		var all_layers := []
		var plates := []
		var hp_bars := []
		var ui_oob := []
		var party_left := 1e9
		for a in lg.actors:
			party_left = minf(party_left, _layers_bounds(_sprite_layers(sc.sprites[a], false)).position.x)
		for e in enemies:
			var sp: XBattlerSprite = sc.sprites[e]
			var layers := _sprite_layers(sp, true)
			all_layers.append(layers)
			var b := _layers_bounds(layers)
			var gbox: XMVCanvas = sc.gauges[e].box
			var nw := XSkin2C.enemy_name_width(gbox.text_width(e.display_name(), 18))
			var pr := Rect2(gbox.position + Vector2(320.0 - nw / 2.0, 4.0), Vector2(nw, 24.0))
			plates.append(pr)
			var hr := Rect2()
			if XBossHpBar.small_gauge_visible(e) and XSkinEnemyHp.on() and not (sc.boss_hp != null and sc.boss_hp.is_meter(e)):
				var mtop := XTianqiHorsemenArt.minion_hp_top(e)
				var top_y := mtop if mtop >= 0.0 else XSkinEnemyHp.bar_top(sp.height())
				var bw := XSkinEnemyHp.bar_width(sp.width())
				hr = Rect2(gbox.position + Vector2(320.0 - bw / 2.0 - 1.0, top_y - 1.0), Vector2(bw + 2.0, XSkinEnemyHp.H + 2.0))
			hp_bars.append(hr)
			if b.position.x < 0.0 or b.position.y < 0.0 or b.end.x >= party_left:
				ui_oob.append("body_%s(%s)" % [e.display_name(), b])
			if pr.position.x < 0.0 or pr.position.y < 0.0 or pr.end.x > 1280.0 or pr.end.y > 640.0:
				ui_oob.append("plate_%s(%s)" % [e.display_name(), pr])
			if hr.has_area() and (hr.position.x < 0.0 or hr.position.y < 0.0 or hr.end.x > 1280.0 or hr.end.y > 640.0):
				ui_oob.append("hp_%s(%s)" % [e.display_name(), hr])
		var body_px_over := []
		var ui_over := []
		var new_art_ui_body_over := []
		for i in enemies.size():
			for j in enemies.size():
				if i < j:
					var px := _pixel_overlap(all_layers[i], all_layers[j])
					if px > 0:
						body_px_over.append("%d×%d(%dpx)" % [i, j, px])
					if plates[i].intersects(plates[j]):
						ui_over.append("plate%d×plate%d" % [i, j])
					if hp_bars[i].has_area() and hp_bars[j].has_area() and hp_bars[i].intersects(hp_bars[j]):
						ui_over.append("hp%d×hp%d" % [i, j])
				if hp_bars[j].has_area() and plates[i].intersects(hp_bars[j]):
					ui_over.append("plate%d×hp%d" % [i, j])
			# 新图成员（四骑士本体＋混子三小弟）名牌／血条不得压住自身像素；全员新图线（death／plague）任意 UI 不得压住任何敌人实像素
			if XTianqiHorsemenArt.is_animated_battler(enemies[i]):
				var self_p := _rect_layer_overlap(plates[i], all_layers[i])
				if self_p > 0:
					new_art_ui_body_over.append("self_plate%d(%dpx)" % [i, self_p])
				if hp_bars[i].has_area():
					var self_h := _rect_layer_overlap(hp_bars[i], all_layers[i])
					if self_h > 0:
						new_art_ui_body_over.append("self_hp%d(%dpx)" % [i, self_h])
			if line in ["death", "plague"]:
				for j in enemies.size():
					var pb := _rect_layer_overlap(plates[i], all_layers[j])
					if pb > 0:
						new_art_ui_body_over.append("plate%d×body%d(%dpx)" % [i, j, pb])
					if hp_bars[i].has_area():
						var hb := _rect_layer_overlap(hp_bars[i], all_layers[j])
						if hb > 0:
							new_art_ui_body_over.append("hp%d×body%d(%dpx)" % [i, j, hb])
		_check("cross_in_bounds_" + tag, ui_oob.is_empty(), ui_oob)
		_check("cross_bodies_pixel_no_overlap_" + tag, body_px_over.is_empty(), body_px_over)
		_check("cross_ui_no_overlap_" + tag, ui_over.is_empty(), ui_over)
		_check("cross_art_ui_body_no_overlap_" + tag, new_art_ui_body_over.is_empty(), new_art_ui_body_over)
		# 3. 满员点击每个敌人身体中心都能精准点中本人
		sc._target_pool = enemies
		var click_bad := []
		for e in enemies:
			var sp: XBattlerSprite = sc.sprites[e]
			var hit = sc._nearest_target(sc._origin + sp.home + Vector2(sp.body_center_x(), -sp.height() / 2.0))
			if not is_same(hit, e):
				click_bad.append(e.display_name())
		_check("cross_full_click_" + tag, click_bad.is_empty(), click_bad)
		sc.queue_free()
		await get_tree().process_frame


## T1004 灯芯接入：莉co 满员（5 只灯芯）对称 V 阵身体／名牌／血条零互盖、UI 控件之间零互盖、底排不压行动条小圆顶（641）
func _war_full_layout_clear() -> void:
	var sc := _battle("war")
	var lg := sc.logic
	var f := XTianqiHorsemen.fight(lg)
	for e in f.adds:
		if not e.is_alive() or e.hidden:
			XTianqiHorsemen._summon(lg, f, e)
		sc._set_enemy_shown(e)
		sc.sprites[e].appeared = true
	await get_tree().process_frame
	var rects := {}
	for e in lg.enemies:
		rects[e] = _ui_rects(sc, e)
	var body_ui_over := _find_overlaps(lg.enemies, rects, false)
	var ui_ui_over := _find_ui_only_overlaps(lg.enemies, rects)
	var e_hp: Rect2 = rects[f.adds[4]].hp
	_check("war_full_no_overlap", body_ui_over.is_empty() and ui_ui_over.is_empty() and e_hp.end.y <= 636.0,
		[body_ui_over, ui_ui_over, e_hp])
	sc.queue_free()
	await get_tree().process_frame


func _ui_rects(sc: SceneProbe, e: XEnemy) -> Dictionary:
	var sp: XBattlerSprite = sc.sprites[e]
	var gb: XMVCanvas = sc.gauges[e].box
	var nw := XSkin2C.enemy_name_width(gb.text_width(e.display_name(), 18))
	var plate := Rect2(gb.position + Vector2(320.0 - nw / 2.0, 4.0), Vector2(nw, 24.0))
	var hp := Rect2()
	if XBossHpBar.small_gauge_visible(e):
		var bw := XSkinEnemyHp.bar_width(sp.width())
		var mtop := XTianqiHorsemenArt.minion_hp_top(e)
		var top_y := mtop if mtop >= 0.0 else XSkinEnemyHp.bar_top(sp.height())
		hp = Rect2(gb.position + Vector2(320.0 - bw / 2.0 - 1.0, top_y - 1.0), Vector2(bw + 2.0, XSkinEnemyHp.H + 2.0))
	var icon := Rect2(gb.position + XEnemyStateIcon.icon_center(nw) - Vector2(16.0, 16.0), Vector2(32.0, 32.0))
	return {"body": XBattleScene.body_rect(sp), "plate": plate, "hp": hp, "icon": icon}


func _find_overlaps(list: Array, rects: Dictionary, include_icon: bool) -> Array:
	var keys := ["body", "plate", "hp", "icon"] if include_icon else ["body", "plate", "hp"]
	var bad := []
	for i in range(list.size()):
		for j in range(i + 1, list.size()):
			for k1 in keys:
				for k2 in keys:
					var r1: Rect2 = rects[list[i]][k1]
					var r2: Rect2 = rects[list[j]][k2]
					if r1.has_area() and r2.has_area() and r1.intersects(r2):
						bad.append([i, k1, j, k2, r1.intersection(r2)])
	return bad


func _find_ui_only_overlaps(list: Array, rects: Dictionary) -> Array:
	var keys := ["plate", "hp", "icon"]
	var bad := []
	for i in range(list.size()):
		for j in range(i + 1, list.size()):
			for k1 in keys:
				for k2 in keys:
					var r1: Rect2 = rects[list[i]][k1]
					var r2: Rect2 = rects[list[j]][k2]
					if r1.has_area() and r2.has_area() and r1.intersects(r2):
						bad.append([i, k1, j, k2, r1.intersection(r2)])
	return bad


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
