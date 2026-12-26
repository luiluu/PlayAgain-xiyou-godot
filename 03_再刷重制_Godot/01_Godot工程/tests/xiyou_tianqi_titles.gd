extends Node
## 【小A·T845】启封称号专项（养成线重做方案 v0.3 第 6 节）：
## 1) 25 条新称号（四线×五档 20 条＋全弱者＋七号齐鸣＋七印集齐＋五件七印神器＋骑士无伤）全部有条件、达成即得、不重复发；
## 2) 全部不加任何数值（佩戴前后 8 项属性、xparam、sparam 严格相等）；
## 3) 存档列表（新界面 XSkinSavePage＋旧界面 XSaveScene）、大厅头顶（XDesignationPlate，证道专属流光最显眼）、选线画面（XTianqiLineCards）三处可见佩戴称号；
## 4) 原版 30 条与老存档已解锁的都在；
## 5) 西游档零改动；发行开关 RELEASE_OPEN、证道开关 ZHENGDAO_OPEN、回退开关 ENABLED 全部验证。
## 窗口模式加 -- --out=<目录> 输出 3 张实机验收截图（存档页、大厅头顶名牌、选线画面）。

var passed := 0
var total := 0
var out_dir := ""


func _check(label: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", label, " ", JSON.stringify(detail))


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _new_tq(line := "war", diff := "lianyu", party := [8, 9, 10, 11]) -> XState:
	var s := XState.new_game(3, int(party[0]), party.slice(1))
	s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": diff, "lineup": party.duplicate(), "line": line}
	s.map_id = XTianqi.HALL_MAP
	s.actor_name = "启封旅者"
	XState.current = s
	return s


func _clear_global() -> void:
	XConfig.designations().clear()
	XConfig.ensure_loaded()
	XConfig._values["codexTianqiBadges"] = []
	XConfig._values["codexTianqiQiyinParts"] = []
	XConfig._values["codexTianqiArtifacts"] = []
	XTianqiTitles.clear_pending()


func _run() -> void:
	var save_dir := OS.get_user_data_dir().path_join("test_tianqi_titles_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(save_dir)
	XSave.dir_override = save_dir
	XMessageBox.auto = true
	var prev_rel := ReleaseEntry.simulate_release
	var prev_open := XTianqi.RELEASE_OPEN
	var prev_zd := XTianqi.ZHENGDAO_OPEN
	var prev_en := XTianqiTitles.ENABLED
	var prev_fest := XFest.ENABLED
	var prev_xmas := XXmas.ENABLED
	var prev_hh := XHonghuangTitles.ENABLED
	var prev_skin := XConfig.flag("codexUiSkin")

	_test_defs_and_zero_stats()
	_test_release_and_rollback_gates()
	await _test_20_line_diff_clears()
	await _test_weak_clear()
	_test_trumpet_chorus()
	_test_qiyin_all_sets()
	_test_qiyin_all_artifacts()
	_test_knight_no_damage()
	_test_idle_catchup_and_legacy_preserved()
	_test_pending_notice()
	await _test_map_notice()
	_test_xiyou_zero_impact()
	await _test_three_ui_views()

	# 还原全局开关与清理临时存档
	ReleaseEntry.simulate_release = prev_rel
	XTianqi.RELEASE_OPEN = prev_open
	XTianqi.ZHENGDAO_OPEN = prev_zd
	XTianqiTitles.ENABLED = prev_en
	XFest.ENABLED = prev_fest
	XXmas.ENABLED = prev_xmas
	XHonghuangTitles.ENABLED = prev_hh
	XConfig.set_flag("codexUiSkin", prev_skin)
	for i in range(1, XSave.SLOTS + 1):
		XSave.remove(i)
	DirAccess.remove_absolute(save_dir)
	XSave.dir_override = ""
	for pl in XSound._players:
		if is_instance_valid(pl):
			pl.stop()
			pl.stream = null
	await get_tree().create_timer(0.2, true, false, true).timeout
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _test_defs_and_zero_stats() -> void:
	_clear_global()
	var defs := XTianqiTitles.all_defs()
	_check("defs.count_25", defs.size() == 25, defs.size())
	var seen_ids := {}
	var zhengdao_flows := 0
	var non_zd_flows := 0
	for d in defs:
		var id := int(d.id)
		seen_ids[id] = true
		var is_zd := str(d.get("diff", "")) == "zhengdao"
		var st := XTianqiTitles.flow_style(str(d.name))
		if is_zd:
			if st == XTianqiTitles.FLOW_ZHENGDAO:
				zhengdao_flows += 1
		elif st != "":
			non_zd_flows += 1
	_check("defs.unique_71_95", seen_ids.size() == 25 and seen_ids.has(71) and seen_ids.has(95), seen_ids.size())
	var icons_ok := defs.all(func(d): return XUI.icon_texture(int(d.icon)) != null)
	_check("defs.all_25_icons_valid", icons_ok)
	_check("defs.zhengdao_4_flow", zhengdao_flows == 4 and non_zd_flows == 0, [zhengdao_flows, non_zd_flows])
	var c0 := XTianqiTitles.flow_color(XTianqiTitles.FLOW_ZHENGDAO, 0, 10, 0.0)
	var c1 := XTianqiTitles.flow_color(XTianqiTitles.FLOW_ZHENGDAO, 0, 10, 0.8)
	var ol = XTianqiTitles.flow_outline(XTianqiTitles.FLOW_ZHENGDAO, 0.5)
	_check("defs.zhengdao_flow_dynamic", c0 != c1 and ol is Color, [c0, c1, ol])

	# 零数值断言：戴上前、戴上证道称号、戴上挑战称号后全部 8 项属性＋xparam＋sparam 严格一致
	var s := _new_tq("war", "zhengdao")
	var a := s.actor(8)
	var snap := func() -> Array:
		var out := []
		for i in range(8):
			out.append(a.param(i))
		for i in range(10):
			out.append(a.xparam(i))
		for i in range(10):
			out.append(a.sparam(i))
		return out
	var base: Array = snap.call()
	for tid in [XTianqiTitles.clear_title_id("war", "zhengdao"), XTianqiTitles.TITLE_WEAK_CLEAR, XTianqiTitles.TITLE_KNIGHT_NO_DAMAGE]:
		XTianqiTitles.unlock(tid, s)
		var td := XTianqiTitles.title_def(tid)
		s.designation = {"name": td.name, "icon": td.icon, "color": td.color}
		a.param_mark_dirty()
		_check("zero_stats.%d" % tid, snap.call() == base)


func _test_release_and_rollback_gates() -> void:
	_clear_global()
	var s := _new_tq("war", "zhengdao")
	# 模拟发行构建且天启未开放：整套关闭
	ReleaseEntry.simulate_release = true
	XTianqi.RELEASE_OPEN = false
	_check("gate.release_closed_off", not XTianqiTitles.on(s))
	_check("gate.release_closed_no_rows", XTianqiTitles.table_rows(s).is_empty())
	_check("gate.release_closed_no_unlock", XTianqiTitles.on_line_clear(s, "war", "zhengdao") == "" and not XDesignation.unlocked(75))
	# 模拟发行已开放：正常开放
	XTianqi.RELEASE_OPEN = true
	_check("gate.release_open_on", XTianqiTitles.on(s))
	_check("gate.release_open_rows", XTianqiTitles.table_rows(s).size() == 25)
	_check("gate.release_open_unlock", XTianqiTitles.on_line_clear(s, "war", "zhengdao") == "已清除异化·战争线〔证道〕" and XDesignation.unlocked(75))
	ReleaseEntry.simulate_release = false
	XTianqi.RELEASE_OPEN = false

	# 回退开关 ENABLED = false：不列、不解锁、不流光、存档与选线不展示
	XTianqiTitles.ENABLED = false
	s.designation = {"name": "已清除异化·战争线〔证道〕", "icon": 310801, "color": "#ffe17d"}
	_check("rollback.off_no_rows", XTianqiTitles.table_rows(s).is_empty())
	_check("rollback.off_no_unlock", XTianqiTitles.on_weak_clear(s) == "" and not XDesignation.unlocked(XTianqiTitles.TITLE_WEAK_CLEAR))
	_check("rollback.off_no_flow", XTianqiTitles.flow_style("已清除异化·战争线〔证道〕", s) == "")
	_check("rollback.off_no_save_dg", XTianqiTitles.save_designation(s.to_dict()).is_empty())
	_check("rollback.off_no_worn_dg", XTianqiTitles.worn_designation(s).is_empty())
	XTianqiTitles.ENABLED = true
	_check("rollback.on_preserved", XDesignation.unlocked(75) and XTianqiTitles.flow_style("已清除异化·战争线〔证道〕", s) == XTianqiTitles.FLOW_ZHENGDAO)


class _FakeFinalHost:
	extends RefCounted
	var texts := []
	var battle_result := 0
	func show_text(_f: String, _i: int, lines: Array) -> void:
		texts.append_array(lines)
	func start_battle(_troop: int, _can_escape: bool, _can_lose: bool) -> int:
		return battle_result


func _test_20_line_diff_clears() -> void:
	_clear_global()
	XTianqi.ZHENGDAO_OPEN = true
	var unlocked_count := 0
	for line in XTianqiTitles.LINE_ORDER:
		for diff in XTianqiTitles.DIFF_ORDER:
			var s := _new_tq(line, diff)
			var lp := XTianqiLine.progress(line, s)
			lp["stage"] = XTianqiLine.stage_done(line)
			var host := _FakeFinalHost.new()
			var id := XTianqiTitles.clear_title_id(line, diff)
			var want := "已清除异化·%s线〔%s〕" % [XTianqiTitles.LINE_NAMES[line], XTianqiTitles.DIFF_NAMES[diff]]
			var r := await XTianqiLine.run_final(host, s, line)
			var first_ok := r == 0 and XDesignation.unlocked(id) and str(XTianqiTitles.title_def(id).name) == want
			var dup := XTianqiTitles.on_line_clear(s, line, diff)
			if first_ok and dup == "":
				unlocked_count += 1
			else:
				print("FAIL clear ", line, " ", diff, " ", [r, XDesignation.unlocked(id), dup])
	_check("clear.all_20_unique_idempotent", unlocked_count == 20, unlocked_count)
	XTianqi.ZHENGDAO_OPEN = false


func _test_weak_clear() -> void:
	_clear_global()
	# 反例：含超强者不给称号
	var super_ids := XTianqiSkills.ids(XTier.SUPER, true)
	var weak_ids := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XTianqiWeakClear.is_growth(int(id)))
	_check("weak.pool_ready", not super_ids.is_empty() and weak_ids.size() >= 4, [super_ids.size(), weak_ids.size()])
	if super_ids.is_empty() or weak_ids.size() < 4:
		return
	var s_bad := _new_tq("war", "jianxian", [int(weak_ids[0]), int(weak_ids[1]), int(weak_ids[2]), int(super_ids[0])])
	XTianqiWeakClear.begin(s_bad)
	await XTianqiWeakClear.finish(null, s_bad, 0)
	_check("weak.non_weak_denied", not XDesignation.unlocked(XTianqiTitles.TITLE_WEAK_CLEAR))
	# 正例：全弱者通关 36 层 → 触发 reward → 解锁 91；再次调用幂等不重复发
	var s_ok := _new_tq("war", "zhengdao", [int(weak_ids[0]), int(weak_ids[1]), int(weak_ids[2]), int(weak_ids[3])])
	XTianqiWeakClear.begin(s_ok)
	var got: bool = await XTianqiWeakClear.finish(null, s_ok, 0)
	_check("weak.clear_unlocked", got and XDesignation.unlocked(XTianqiTitles.TITLE_WEAK_CLEAR))
	_check("weak.clear_idempotent", XTianqiTitles.on_weak_clear(s_ok) == "")


func _test_trumpet_chorus() -> void:
	_clear_global()
	var s := _new_tq("war", "lianyu", [8, 9, 10, 11])
	var scrolls := XTianqiTrumpet.scrolls()
	_check("trumpet.7_scrolls", scrolls.size() == 7, scrolls.size())
	if scrolls.size() < 7:
		return
	# 只学 6 卷：不齐鸣、不解锁
	for i in range(6):
		s.actor([8, 9, 10, 11][i % 4]).learn_skill(int(scrolls[i].skill))
	var logic1 := XBattleLogic.new()
	logic1.setup(1, s)
	_check("trumpet.6_no_unlock", not XTianqiTrumpet.chorus(logic1) and not XDesignation.unlocked(XTianqiTitles.TITLE_TRUMPET_CHORUS))
	logic1.end_battle(0)
	# 补第 7 卷：开战触发七号齐鸣即解锁 92
	s.actor(11).learn_skill(int(scrolls[6].skill))
	var logic2 := XBattleLogic.new()
	logic2.setup(1, s)
	_check("trumpet.7_unlocked", XTianqiTrumpet.chorus(logic2) and XDesignation.unlocked(XTianqiTitles.TITLE_TRUMPET_CHORUS))
	_check("trumpet.idempotent", XTianqiTitles.on_trumpet_chorus(s) == "")
	logic2.end_battle(0)


func _test_qiyin_all_sets() -> void:
	_clear_global()
	var s := _new_tq("war", "lianyu")
	var total_parts := XTianqiQiyinArt.SEALS.size() * XTianqiQiyinArt.PARTS.size()
	var cnt := 0
	var premature := false
	for seal in XTianqiQiyinArt.SEALS:
		for part in XTianqiQiyinArt.PARTS:
			cnt += 1
			XTianqiQiyinLook.note({"kind": "set", "seal": seal, "part": part})
			if cnt < total_parts and XDesignation.unlocked(XTianqiTitles.TITLE_QIYIN_ALL_SETS):
				premature = true
	_check("qiyin_sets.not_premature", not premature)
	_check("qiyin_sets.unlocked_on_42", XDesignation.unlocked(XTianqiTitles.TITLE_QIYIN_ALL_SETS))
	_check("qiyin_sets.idempotent", XTianqiTitles.on_qiyin_look_updated(s) == "")


func _test_qiyin_all_artifacts() -> void:
	_clear_global()
	var keys := XTianqiQiyinDrop.artifact_keys()
	_check("qiyin_art.5_keys", keys.size() == 5, keys.size())
	if keys.size() < 5:
		return
	# 跨存档累计：档 1 拿 3 件，档 2 拿余下 2 件 → 第 5 件瞬间解锁
	var s1 := _new_tq("war", "lianyu")
	for i in range(3):
		var res := XTianqiTitles.on_artifact_gained(s1, str(keys[i]))
		_check("qiyin_art.first3_not_yet_%d" % i, res == "" and not XDesignation.unlocked(XTianqiTitles.TITLE_QIYIN_ALL_ARTIFACTS))
	var s2 := _new_tq("famine", "jiusi")
	var r4 := XTianqiTitles.on_artifact_gained(s2, str(keys[3]))
	_check("qiyin_art.4th_not_yet", r4 == "" and not XDesignation.unlocked(XTianqiTitles.TITLE_QIYIN_ALL_ARTIFACTS))
	var r5 := XTianqiTitles.on_artifact_gained(s2, str(keys[4]))
	_check("qiyin_art.5th_unlocked", r5 == "神兵归" and XDesignation.unlocked(XTianqiTitles.TITLE_QIYIN_ALL_ARTIFACTS))
	_check("qiyin_art.idempotent", XTianqiTitles.on_artifact_gained(s2, str(keys[4])) == "")


func _run_knight_case(line: String, mode: String, action: String) -> bool:
	var s := _new_tq(line, "xunchang", [8])
	var a := s.actor(8)
	a.change_level(60)
	a.recover_all()
	var ok := XTianqiHorsemen.prepare(line, s, mode)
	if not ok:
		return false
	var logic := XBattleLogic.new()
	logic.setup(1, s)
	var f := XTianqiHorsemen.fight(logic)
	var kn: XEnemy = f.knight
	match action:
		"strike_hurt":
			a.shield = 0.0
			XTianqiHorsemen._strike(logic, kn, a, {"id": 1, "name": "test", "magical": false, "damage": {"elementId": 0}}, 5000.0, false)
			kn.hp = 0.0
			logic._die(kn)
		"dot_hurt":
			var logs := []
			XTianqiHorsemen._lose_hp(logic, a, 100.0, logs, false)
			kn.hp = 0.0
			logic._die(kn)
		"shield_block":
			a.shield = 999999.0
			XTianqiHorsemen._strike(logic, kn, a, {"id": 1, "name": "test", "magical": false, "damage": {"elementId": 0}}, 500.0, false)
			kn.hp = 0.0
			logic._die(kn)
		"clean_win":
			kn.hp = 0.0
			logic._die(kn)
	logic.end_battle(0)
	return XTianqiHorsemen.last_body_no_damage()


func _test_knight_no_damage() -> void:
	_clear_global()
	# 反例：生存战、35 层影子、本体战被打掉血、本体战吃 DOT 掉血都不解锁
	_check("no_dmg.survival_denied", not _run_knight_case("war", "survival", "clean_win") and not XDesignation.unlocked(XTianqiTitles.TITLE_KNIGHT_NO_DAMAGE))
	_check("no_dmg.shadow_denied", not _run_knight_case("war", "shadow", "clean_win") and not XDesignation.unlocked(XTianqiTitles.TITLE_KNIGHT_NO_DAMAGE))
	_check("no_dmg.strike_hurt_denied", not _run_knight_case("war", "body", "strike_hurt") and not XDesignation.unlocked(XTianqiTitles.TITLE_KNIGHT_NO_DAMAGE))
	_check("no_dmg.dot_hurt_denied", not _run_knight_case("war", "body", "dot_hurt") and not XDesignation.unlocked(XTianqiTitles.TITLE_KNIGHT_NO_DAMAGE))
	# 正例：护盾完全吸收实扣 HP=0 仍算无伤并解锁 95
	_check("no_dmg.shield_block_ok", _run_knight_case("war", "body", "shield_block") and XDesignation.unlocked(XTianqiTitles.TITLE_KNIGHT_NO_DAMAGE))
	# 正例：干净无伤击杀返回 true 且不重复发
	_check("no_dmg.clean_win_ok", _run_knight_case("war", "body", "clean_win") and XTianqiTitles.on_knight_no_damage(XState.current) == "")


func _test_idle_catchup_and_legacy_preserved() -> void:
	_clear_global()
	# 老存档已解锁的原版称号（1 号征服者、16 号）在天启档仍保留
	XConfig.designations()["1"] = true
	XConfig.designations()["16"] = true
	var s := _new_tq("death", "zhengdao", [8, 9, 10, 11])
	s.flags.tianqi["reincarnate"] = true
	XTianqiSave.section(s, XTianqiWeakClear.FLAG)["zhengdao"] = {"line": "death", "members": [8, 9, 10, 11]}
	var scrolls := XTianqiTrumpet.scrolls()
	for i in range(scrolls.size()):
		s.actor([8, 9, 10, 11][i % 4]).learn_skill(int(scrolls[i].skill))
	for seal in XTianqiQiyinArt.SEALS:
		for part in XTianqiQiyinArt.PARTS:
			XConfig.tianqi_qiyin_part_mark("%s:%s" % [seal, part])
	var qp := XTianqiQiyin.progress(s)
	qp["artifacts_got"] = XTianqiQiyinDrop.artifact_keys()

	var gained := XTianqiTitles.check_idle(s)
	_check("idle.gained_5", gained.size() == 5, gained)
	_check("idle.second_empty", XTianqiTitles.check_idle(s).is_empty())
	# 原版 30 条＋老解锁全部保留
	var tbl := XDesignation.table()
	var orig_count := tbl.filter(func(d): return int(d.id) >= 1 and int(d.id) <= 30).size()
	_check("legacy.30_present", orig_count == 30, orig_count)
	_check("legacy.unlocked_preserved", XDesignation.unlocked(1) and XDesignation.unlocked(16))
	var idx1 := tbl.map(func(d): return int(d.id)).find(1)
	XDesignation.apply_choice(s, idx1)
	_check("legacy.pick_original_works", str(s.designation.get("name", "")) == "征服者")


func _test_pending_notice() -> void:
	_clear_global()
	var names := XTianqiTitles.all_defs().filter(func(d): return int(d.id) >= 91).map(func(d): return str(d.name))
	_check("names.d483", names == ["负归无名", "七卷之主", "印灵", "神兵归", "小小骑士，可笑可笑"], names)
	var s := _new_tq("war", "lianyu")
	XTianqiTitles.on_trumpet_chorus(s)
	XTianqiTitles.on_knight_no_damage(s)
	XTianqiTitles.on_knight_no_damage(s)
	var xy_tmp := XState.new()
	_check("pending.xiyou_empty", XTianqiTitles.take_pending(xy_tmp).is_empty())
	var got := XTianqiTitles.take_pending(s)
	_check("pending.once", got == ["七卷之主", "小小骑士，可笑可笑"] and XTianqiTitles.take_pending(s).is_empty(), got)
	# T948 P3：换档（含新开西游档）自动清掉上一档尚未弹出的待弹称号
	XTianqiTitles._pending.assign(["七卷之主"])
	var xy := XState.new_game(3, 1, [8, 9, 10])
	_check("pending.cleared_on_switch", XTianqiTitles._pending.is_empty() and XTianqiTitles.take_pending(xy).is_empty() and XTianqiTitles.take_pending(s).is_empty(), XTianqiTitles._pending)


## 真地图：待弹的称号在地图空闲时弹对话框，只弹一次
func _test_map_notice() -> void:
	_clear_global()
	for k in ["rift1", "rift2", "rift3"]:
		XConfig.whisper_mark(k)  # 大厅漩涡过场当作播过，不占住地图
	var s := _new_tq("war", "lianyu")
	var at: Vector2i = Vector2i(8, 8)
	s.x = at.x
	s.y = at.y
	var map := XMapScene.new()
	add_child(map)
	await _frames(90)
	XMessageBox.transcript.clear()
	XTianqiTitles.on_knight_no_damage(s)
	await _frames(90)
	var hits := JSON.stringify(XMessageBox.transcript).count("获得称号：小小骑士，可笑可笑")
	_check("map.notice_once", hits == 1 and not map.busy, [hits, map.busy, XMessageBox.transcript])
	map.queue_free()
	await _frames(3)


func _test_xiyou_zero_impact() -> void:
	_clear_global()
	XFest.ENABLED = false
	XXmas.ENABLED = false
	XHonghuangTitles.ENABLED = false
	var s := XState.new_game(3, 1, [8, 9, 10])
	XState.current = s
	_check("xiyou.off", not XTianqiTitles.on(s))
	var tbl := XDesignation.table()
	var has_tq := tbl.any(func(d): return XTianqiTitles.is_tianqi_title(int(d.id)))
	_check("xiyou.table_no_tq", not has_tq and tbl.size() == 31, tbl.size())
	_check("xiyou.no_clear_unlock", XTianqiTitles.on_line_clear(s, "war", "zhengdao") == "")
	_check("xiyou.no_weak_unlock", XTianqiTitles.on_weak_clear(s) == "")
	_check("xiyou.no_chorus_unlock", XTianqiTitles.on_trumpet_chorus(s) == "")
	_check("xiyou.no_qiyin_unlock", XTianqiTitles.on_qiyin_look_updated(s) == "")
	_check("xiyou.no_art_unlock", XTianqiTitles.on_artifact_gained(s, "wu_shuang") == "")
	_check("xiyou.no_knight_unlock", XTianqiTitles.on_knight_no_damage(s) == "")
	_check("xiyou.idle_empty", XTianqiTitles.check_idle(s).is_empty())
	s.designation = {"name": "征服者", "icon": 1468, "color": "#7b68ee"}
	_check("xiyou.save_dg_empty", XTianqiTitles.save_designation(s.to_dict()).is_empty())
	_check("xiyou.worn_dg_empty", XTianqiTitles.worn_designation(s).is_empty())


func _test_three_ui_views() -> void:
	_clear_global()
	XConfig.set_flag("codexUiSkin", true)
	# 清掉前面测试成就触发留下的全局弹窗，免得盖住验收截图顶部
	for child in get_tree().root.get_children():
		if child != self and child is CanvasLayer:
			child.queue_free()
	await _frames(2)
	# 1) 存档列表：格 1 天启证道称号、格 2 天启挑战称号、格 3 西游档原版称号
	var s1 := _new_tq("war", "zhengdao", [8, 9, 10, 11])
	var zd_def := XTianqiTitles.title_def(XTianqiTitles.clear_title_id("war", "zhengdao"))
	s1.designation = {"name": zd_def.name, "icon": zd_def.icon, "color": zd_def.color}
	s1.flags.tianqi["reincarnate"] = true
	s1.play_seconds = 3661.0
	XSave.save(1)

	var s2 := _new_tq("famine", "lianyu", [8, 9, 10, 11])
	var wk_def := XTianqiTitles.title_def(XTianqiTitles.TITLE_WEAK_CLEAR)
	s2.designation = {"name": wk_def.name, "icon": wk_def.icon, "color": wk_def.color}
	s2.play_seconds = 1234.0
	XSave.save(2)

	var s4 := _new_tq("plague", "lianyu", [8, 9, 10, 11])
	var kn_def := XTianqiTitles.title_def(XTianqiTitles.TITLE_KNIGHT_NO_DAMAGE)
	s4.designation = {"name": kn_def.name, "icon": kn_def.icon, "color": kn_def.color}
	s4.play_seconds = 36000.0
	XSave.save(4)

	var s3 := XState.new_game(3, 1, [8, 9, 10])
	s3.map_id = 4
	s3.designation = {"name": "征服者", "icon": 1468, "color": "#7b68ee"}
	XState.current = s3
	XSave.save(3)

	# 新界面存档页验证
	XState.current = s1
	var sp := XSaveScene.new()
	sp.mode = "load"
	sp.use_skin = true
	add_child(sp)
	await _frames(3)
	sp.index = 0
	sp._refresh()
	await _frames(2)
	var row1: Dictionary = sp.skin.slot_row(1)
	var row2: Dictionary = sp.skin.slot_row(2)
	var row3: Dictionary = sp.skin.slot_row(3)
	var ci1: Dictionary = sp.skin.card_info()
	_check("ui.save_skin_row1_title", (row1.get("tags", []) as Array).any(func(t): return str(t.get("text", "")) == "战·证道"), row1)
	_check("ui.save_skin_row1_no_loc", str(row1.get("sub", "x")) == "" and str(ci1.get("title", "")) == "方桌大厅", [row1, ci1.get("title")])
	var row4: Dictionary = sp.skin.slot_row(4)
	var tag4 := str(((row4.get("tags", [{}]) as Array)[0] as Dictionary).get("text", ""))
	_check("ui.save_skin_row4_knight_tag", tag4 == "可笑可笑", row4)
	_check("ui.save_skin_card1_dg", str(ci1.get("designation", {}).get("name", "")) == str(zd_def.name) and bool(ci1.get("designation", {}).get("zhengdao", false)), ci1.get("designation"))
	_check("ui.save_skin_row2_title", (row2.get("tags", []) as Array).any(func(t): return str(t.get("text", "")) == "负归无名"), row2)
	_check("ui.save_skin_row3_xiyou_clean", not str(row3.get("sub", "")).contains("征服者") and not row3.has("tags"), row3)
	await _shot("01_save_list_titles")
	sp.index = 3
	sp._refresh()
	await _frames(2)
	_check("ui.save_skin_card4_full_name", str(sp.skin.card_info().get("designation", {}).get("name", "")) == "小小骑士，可笑可笑", sp.skin.card_info())
	await _shot("05_save_card_knight")
	sp.queue_free()
	await _frames(2)

	# 旧界面存档页验证（西游档零改动，天启档可见称号）
	var sp_old := XSaveScene.new()
	sp_old.mode = "load"
	sp_old.use_skin = false
	add_child(sp_old)
	await _frames(2)
	sp_old.index = 0
	sp_old.top = 0
	var rc_list := _RecCanvas.new()
	rc_list.size = sp_old.list_win.canvas.size
	sp_old._paint_list(rc_list)
	var list_texts := rc_list.texts
	_check("ui.save_old_list_tq_and_xiyou", list_texts.any(func(t): return t.contains(str(zd_def.name))) and not list_texts.any(func(t): return t.contains("征服者")), list_texts)
	rc_list.free()
	var rc_info := _RecCanvas.new()
	rc_info.size = sp_old.info_win.canvas.size
	sp_old._paint_info(rc_info)
	_check("ui.save_old_info_tq", rc_info.texts.any(func(t): return t == str(zd_def.name)), rc_info.texts)
	rc_info.free()
	sp_old.index = 2
	var rc_info3 := _RecCanvas.new()
	rc_info3.size = sp_old.info_win.canvas.size
	sp_old._paint_info(rc_info3)
	_check("ui.save_old_info_xiyou_clean", not rc_info3.texts.any(func(t): return t == "征服者" or t == XTianqiTitles.SAVE_LABEL), rc_info3.texts)
	rc_info3.free()
	sp_old.queue_free()
	await _frames(2)

	# 2) 大厅头顶名牌验证（真实大厅背景下并排对照：证道专属流光 vs 炼狱通关 vs 挑战称号）
	XState.current = s1
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.10, 0.14, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(bg)
	var cap := XUI.label("大厅头顶名牌对照：证道专属流光（左） · 炼狱通关（中） · 骑士无伤（右）", 20, Color(0.85, 0.82, 0.78))
	cap.position = Vector2(0, 120)
	cap.size = Vector2(1280, 32)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(cap)
	var s_ly := _new_tq("famine", "lianyu", [8, 9, 10, 11])
	var ly_def := XTianqiTitles.title_def(XTianqiTitles.clear_title_id("famine", "lianyu"))
	s_ly.designation = {"name": ly_def.name, "icon": ly_def.icon, "color": ly_def.color}
	var samples := [[s1, 240.0], [s_ly, 550.0], [s4, 860.0]]
	for row in samples:
		var st_i: XState = row[0]
		XState.current = st_i
		var vp := SubViewport.new()
		vp.size = Vector2i(int(XDesignationPlate.W), int(XDesignationPlate.H))
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		stage.add_child(vp)
		var pl := XDesignationPlate.new()
		vp.add_child(pl)
		pl.refresh(st_i)
		await _frames(2)
		var tr := TextureRect.new()
		tr.texture = vp.get_texture()
		tr.position = Vector2(float(row[1]), 260.0)
		tr.size = Vector2(XDesignationPlate.W, XDesignationPlate.H)
		stage.add_child(tr)
	XState.current = s1
	_check("ui.plate_zd_flow", XDesignationPlate._flow_style_of(str(zd_def.name), s1) == XTianqiTitles.FLOW_ZHENGDAO)
	_check("ui.plate_ly_static", XDesignationPlate._flow_style_of(str(ly_def.name), s_ly) == "")
	await _shot("02_hall_plate_zhengdao")
	stage.queue_free()
	await _frames(2)

	# 3) 选线画面验证（右上角安全区铭牌，不压标题与四张卡，也避开顶部居中成就弹窗）
	XState.current = s1
	XConfig.tianqi_badge_mark("war")
	var cards := XTianqiLineCards.new()
	cards.lines = XTianqi.LINES
	cards.playable = [true, true, true, true]
	add_child(cards)
	await _frames(3)
	_check("ui.line_cards_title_shown", cards.worn_title_name() == str(zd_def.name), cards.worn_title_name())
	_check("ui.line_cards_no_overlap", cards._title_badge.position.y + cards._title_badge.size.y <= cards._title.position.y + 4.0 and cards._title_badge.position.x > 640.0,
		[cards._title_badge.position, cards._title_badge.size, cards._title.position])
	await _shot("03_line_cards_title")
	cards.queue_free()
	await _frames(2)
	s1.designation = {"name": kn_def.name, "icon": kn_def.icon, "color": kn_def.color}
	var cards2 := XTianqiLineCards.new()
	cards2.lines = XTianqi.LINES
	cards2.playable = [true, true, true, true]
	add_child(cards2)
	await _frames(3)
	_check("ui.line_cards_knight_fits", cards2.worn_title_name() == str(kn_def.name) and cards2._title_badge.position.x > 640.0 and cards2._title_badge.position.x + cards2._title_badge.size.x <= get_viewport().get_visible_rect().size.x,
		[cards2._title_badge.position, cards2._title_badge.size])
	await _shot("04_line_cards_knight")
	cards2.queue_free()
	await _frames(2)


class _RecCanvas:
	extends XMVCanvas
	var texts: Array = []
	func text(s: String, _x: float, _y: float, _max_w: float, _align := "left", _color := XUI.TEXT, _size := XUI.FONT_SIZE, _lh := XUI.LINE_HEIGHT, _alpha := 1.0, _zoom := 1.0, _pivot := Vector2.ZERO, _outline := OUTLINE) -> void:
		texts.append(s)
	func icon(_idx: int, _x: float, _y: float, _alpha := 1.0, _size := 32.0) -> void:
		pass
	func face(_name: String, _idx: int, _x: float, _y: float, _w := 144.0, _h := 144.0, _alpha := 1.0) -> void:
		pass
	func cursor(_r: Rect2, _active := true) -> void:
		pass
