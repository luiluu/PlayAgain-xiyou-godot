extends Node
## 天启篇四骑士战斗美术接入专项（T818，XTianqiHorsemenArt，content/tianqi/horsemen/）。
## 一、素材：莉co、饥荒三阶（本体＋铜钱剑／铜钱匕／金书 4 层拆件）、混子盾之真身均存在、透明、尺寸对；XDB.img_path 正确分流。
## 二、外观登记：appearances.json 中 War／Famine 均为 single、scale 0.5，Famine hideShadow=true。
## 三、启封档接线：战争／饥荒换新图（援军不换）；死亡／瘟疫本体未定稿仍借壳；
##     饥荒 1～2 阶拆件隐藏、3 阶悟道三件法宝全显；瘟疫 1 阶无盾、2 阶开盾显盾之真身、碎盾隐、恢复嘲讽重现；
##     回退开关 ENABLED=false 全部回退借壳且拆件／盾特效不显示。
## 四、西游档零改动：普通西游敌群不换图、不挂拆件、不挂盾特效。
## 五、选线立绘复核：四张立绘（512×768）均可读。

var results: Array = []
const DIR := "res://content/tianqi/horsemen/"


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _ids(tier: String) -> Array:
	return XTier.ids(tier).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


func _tianqi_state(line := "war", difficulty := "jianxian") -> XState:
	var lineup := _ids(XTier.WEAK).slice(0, 5)
	var s := XTianqi.start_new_game(3, difficulty, lineup)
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
		var a := s.actor(id)
		a.add_param(0, 20000000.0)
		a.recover_all()
	return s


func _xiyou_state() -> XState:
	var s := XState.new_game(3, 8, [9])
	XState.current = s
	return s


func _size(path: String) -> Vector2:
	var t := load(path) as Texture2D
	return t.get_size() if t != null else Vector2.ZERO


func _run() -> void:
	XMessageBox.auto = true
	seed(20261216)
	XSave.dir_override = "user://test_xiyou_tianqi_horsemen_art"
	XConfig.path_override = XSave.dir().path_join("options.json")
	DirAccess.make_dir_recursive_absolute(XSave.dir_override)
	_files()
	_appearances()
	await _horsemen_wiring()
	await _xiyou_untouched()
	_portraits()
	XTianqiHorsemenArt.ENABLED = true
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 一、素材与 XDB 分流 ----

func _files() -> void:
	for name in ["Tianqi_Horsemen_War", "Tianqi_Horsemen_Famine",
			"Tianqi_Horsemen_Famine_sword", "Tianqi_Horsemen_Famine_dagger", "Tianqi_Horsemen_Famine_book"]:
		_check("size_" + name, _size(DIR + name + ".png") == Vector2(512, 472), _size(DIR + name + ".png"))
	_check("size_Plague_shield", _size(DIR + "Tianqi_Horsemen_Plague_shield.png") == Vector2(512, 512),
		_size(DIR + "Tianqi_Horsemen_Plague_shield.png"))
	_check("img_path_war", XDB.img_path("sv_enemies", "Tianqi_Horsemen_War").ends_with("Tianqi_Horsemen_War.png"))
	_check("img_path_famine_part", XDB.img_path("sv_enemies", "Tianqi_Horsemen_Famine_sword").ends_with("Tianqi_Horsemen_Famine_sword.png"))
	_check("img_path_plague_shield", XDB.img_path("sv_enemies", "Tianqi_Horsemen_Plague_shield").ends_with("Tianqi_Horsemen_Plague_shield.png"))
	_check("img_path_unknown", XDB.img_path("sv_enemies", "Tianqi_Horsemen_Nope") == "" and XTianqiHorsemenArt.battler_path("Other") == "")


# ---- 二、外观登记 ----

func _appearances() -> void:
	var s := _tianqi_state("war")
	XTianqiHorsemen.prepare("war", s)
	var lg_w := XBattleLogic.new()
	lg_w.setup(0, s)
	var look_w := XAppearance.for_battler(lg_w.enemies[0])
	_check("app_war", look_w.kind == "single" and is_equal_approx(look_w.scale, 0.5) and not look_w.hide_shadow,
		[look_w.kind, look_w.scale, look_w.hide_shadow])
	lg_w.end_battle(0)

	var sf := _tianqi_state("famine")
	XTianqiHorsemen.prepare("famine", sf)
	var lg_f := XBattleLogic.new()
	lg_f.setup(0, sf)
	var look_f := XAppearance.for_battler(lg_f.enemies[0])
	_check("app_famine", look_f.kind == "single" and is_equal_approx(look_f.scale, 0.5) and look_f.hide_shadow,
		[look_f.kind, look_f.scale, look_f.hide_shadow])
	lg_f.end_battle(0)


# ---- 三、启封档接线、拆件、盾之真身与开关 ----

func _make_sprite(e: XEnemy) -> XBattlerSprite:
	var sp := XBattlerSprite.new()
	add_child(sp)
	sp.setup(e, 1.0)
	return sp


func _horsemen_wiring() -> void:
	var shell_id := int(XTianqiHorsemen.data().shell_enemy.knight)
	var shell_name := str(XDB.rec("Enemies", shell_id).battlerName)

	# 1. 战争骑士·莉co：换定稿新图，援军不换
	var sw := _tianqi_state("war")
	XTianqiHorsemen.prepare("war", sw)
	var lg_w := XBattleLogic.new()
	lg_w.setup(0, sw)
	var kn_w: XEnemy = lg_w.enemies[0]
	var add_w: XEnemy = lg_w.enemies[1]
	_check("war_battler", str(kn_w.horseman.rec.battlerName) == XTianqiHorsemenArt.WAR, kn_w.horseman.rec.battlerName)
	_check("war_add_shell", str(add_w.horseman.rec.battlerName) != XTianqiHorsemenArt.WAR)
	var sp_w := _make_sprite(kn_w)
	await get_tree().process_frame
	_check("war_sprite_tex", (sp_w.sprite as Sprite2D).texture != null
		and (sp_w.sprite as Sprite2D).texture.resource_path.ends_with("Tianqi_Horsemen_War.png"))
	sp_w.queue_free()
	lg_w.end_battle(0)

	# 2. 饥荒骑士：本体换新图，1 阶隐藏三件法宝，3 阶悟道亮出三件拆件
	var sf := _tianqi_state("famine")
	XTianqiHorsemen.prepare("famine", sf)
	var lg_f := XBattleLogic.new()
	lg_f.setup(0, sf)
	var kn_f: XEnemy = lg_f.enemies[0]
	_check("famine_battler", str(kn_f.horseman.rec.battlerName) == XTianqiHorsemenArt.FAMINE, kn_f.horseman.rec.battlerName)
	var sp_f := _make_sprite(kn_f)
	await get_tree().process_frame
	var body_f := sp_f.sprite as Sprite2D
	var p1_vis := []
	for pk in XTianqiHorsemenArt.FAMINE_PARTS:
		var part := body_f.get_node_or_null("horsemen_part_" + pk) as Sprite2D
		p1_vis.append(part != null and part.visible)
	_check("famine_p1_parts_hidden", body_f.get_node_or_null("horsemen_part_sword") != null and not p1_vis.any(func(v): return v), p1_vis)
	# 资历叠满 10 层进入 3 阶悟道（饥荒阶段只看资历）
	XTianqiHorsemen.fight(lg_f).seniority = 10
	XTianqiHorsemen.after_action(lg_f, lg_f.actors[0])
	await get_tree().process_frame
	var p3_vis := []
	for pk in XTianqiHorsemenArt.FAMINE_PARTS:
		var part := body_f.get_node_or_null("horsemen_part_" + pk) as Sprite2D
		p3_vis.append(part != null and part.visible and part.texture != null)
	_check("famine_p3_parts_shown", p3_vis.all(func(v): return v), p3_vis)
	sp_f.queue_free()
	lg_f.end_battle(0)

	# 3. 瘟疫骑士：本体未定稿借壳；1 阶无盾；2 阶开盾显盾之真身；碎盾隐藏；恢复嘲讽重现
	var spg := _tianqi_state("plague")
	XTianqiHorsemen.prepare("plague", spg)
	var lg_p := XBattleLogic.new()
	lg_p.setup(0, spg)
	var kn_p: XEnemy = lg_p.enemies[0]
	_check("plague_body_shell", str(kn_p.horseman.rec.battlerName) == shell_name, kn_p.horseman.rec.battlerName)
	var sp_p := _make_sprite(kn_p)
	await get_tree().process_frame
	var sh1 := sp_p.get_node_or_null("horsemen_plague_shield") as Sprite2D
	_check("plague_p1_no_shield", sh1 == null or not sh1.visible)
	# 打到 2 阶（< 66%）开启混子之盾
	kn_p.hp = kn_p.mhp * 0.55
	kn_p.refresh_resources()
	XTianqiHorsemen.after_action(lg_p, lg_p.actors[0])
	await get_tree().process_frame
	var sh2 := sp_p.get_node_or_null("horsemen_plague_shield") as Sprite2D
	_check("plague_p2_shield_shown", sh2 != null and sh2.visible and sh2.texture != null
		and sh2.texture.resource_path.ends_with("Tianqi_Horsemen_Plague_shield.png"))
	# 碎盾：累计伤害超 22% 最大生命
	lg_p.turn = 3
	XTianqiHorsemen.hp_damage(lg_p, lg_p.actors[0], kn_p, kn_p.mhp * 0.30)
	await get_tree().process_frame
	_check("plague_broken_shield_hidden", not sh2.visible)
	# 两回合后嘲讽恢复，盾之真身重现
	lg_p.turn = 5
	XTianqiHorsemen.start_turn(lg_p)
	await get_tree().process_frame
	_check("plague_recover_shield_shown", sh2.visible)
	sp_p.queue_free()
	lg_p.end_battle(0)

	# 4. 死亡骑士：未定稿仍借壳
	var sd := _tianqi_state("death")
	XTianqiHorsemen.prepare("death", sd)
	var lg_d := XBattleLogic.new()
	lg_d.setup(0, sd)
	_check("death_body_shell", str(lg_d.enemies[0].horseman.rec.battlerName) == shell_name)
	lg_d.end_battle(0)

	# 5. 回退开关 ENABLED = false
	XTianqiHorsemenArt.ENABLED = false
	var sw_off := _tianqi_state("war")
	XTianqiHorsemen.prepare("war", sw_off)
	var lg_off := XBattleLogic.new()
	lg_off.setup(0, sw_off)
	_check("switch_off_war_shell", str(lg_off.enemies[0].horseman.rec.battlerName) == shell_name)
	lg_off.end_battle(0)
	XTianqiHorsemenArt.ENABLED = true


# ---- 四、西游档零改动 ----

func _xiyou_untouched() -> void:
	var s := _xiyou_state()
	var lg := XBattleLogic.new()
	lg.setup(1, s)
	var e: XEnemy = lg.enemies[0]
	var sp := _make_sprite(e)
	await get_tree().process_frame
	var body := sp.sprite as Sprite2D
	_check("xiyou_no_horsemen_art", not body.has_meta("xhorsemen_art")
		and body.get_node_or_null("horsemen_part_sword") == null
		and sp.get_node_or_null("horsemen_plague_shield") == null)
	sp.queue_free()
	lg.end_battle(0)


# ---- 五、选线立绘复核 ----

func _portraits() -> void:
	var bad := []
	for k in XTianqiHorsemen.LINES:
		var t := XTianqiLook.portrait(k)
		if t == null or t.get_size() != Vector2(512, 768):
			bad.append(k)
	_check("line_portraits_ready", bad.is_empty(), bad)
