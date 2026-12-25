extends Node
## 天启篇环纹（XTianqiRingStyle，数据 modes/xiyou/tianqi_data/ring_styles.json；装备环样式设计 v0.2.1 卡 1）专项：7.5 节逐行——
## 规则表（七印 4／5 件、换一件掉回、微亮三条、七印盖过微亮、旧线净印、遗物完整／残缺、七印神器全队一件、毕业武器、刻印、双持、白名单、开关）；
## 槽位映射（副手那颗亮、不是神器那颗；178 哈基米不出错）；不压字（环心圆距、球框、小点 × 键鼠 100％／触屏 100％／130％ × 常规／哈基米）；
## 层序（_orb_ci 在 _label_ci 之前、都在 ring_top 之前）；位置没动；不变卡（挪光标不重算）；动效档；设置项「装备环纹」（旧配置默认开）；贴图不出正红。
## 带 -- --out=<目录> 且有窗口时另出截图（每套 × 16:9、4:3、20:9 触屏 130％），并测环区正红像素（和默认环比，新增 0）、栏位名对比度。
## 带 -- --off-shot=<文件> 只出一张「ENABLED 关」的装备页截图（逐像素对照用，见交付单）。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const SIZES := [[Vector2i(1280, 720), "16x9"], [Vector2i(960, 720), "4x3"], [Vector2i(1600, 720), "20x9"]]

var results := []
var out_dir := ""
var off_shot := ""
var orb_shots := ""
var fx_shots := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--orb-shots="):
			orb_shots = arg.substr(12)
		elif arg.begins_with("--fx-shots="):
			fx_shots = arg.substr(11)
		elif arg.begins_with("--off-shot="):
			off_shot = arg.substr(11)
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))
	return ok


func frames(n := 2) -> void:
	for i in range(n):
		await get_tree().process_frame


func windowed() -> bool:
	return DisplayServer.get_name() != "headless"


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_ring_style")
	XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS = false  # T771 专武刻印停用；刻印球框的画法还在（回退用），这里开回退开关测
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XUiSkin.touch_override = 0
	if off_shot != "":
		await _off_shot_only()
	elif orb_shots != "":
		await _orb_shots_only()
	elif fx_shots != "":
		await _fx_shots_only()
	else:
		_rules()
		_textures()
		await _orb_fx_frames()
		_intro_kinds()
		await _page()
		await _no_overlap()
		await _motion()
		await _link_cache()
		_settings()
		if out_dir != "" and windowed():
			await _shots()
	XTianqiRingStyle.ENABLED = true
	XTianqiRingStyle.GLINT = true
	XUiSkin.touch_override = -1
	XUiSkin.FORCE = false
	XUiSkin.motion_override = -1
	XFontScale.set_value("global", 100)
	XState.current = null
	await frames(3)
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _state(line := "war") -> XState:
	var s := XState.new_game(3, 1, [8, 9, 10])
	XState.current = s
	s.flags["tianqi"] = {"rules": 1, "difficulty": "jianxian", "line": line}
	s.map_id = 1
	s.set_variable(20, 32)
	return s


static func _gear(mark: Dictionary, extra := {}) -> Dictionary:
	var e := {"id": 1, "name": "测试件", "kind": "armor", "atypeId": 1, "wtypeId": 0, "iconIndex": 97, "etypeId": 1, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "note": ""}
	if not mark.is_empty():
		e["qiyin"] = mark
	e.merge(extra, true)
	return e


static func _set_piece(seal: String) -> Dictionary:
	return _gear({"kind": "set", "seal": seal, "part": "x", "true_seal": false})


static func _clear(a: XActor) -> void:
	for i in a.equips.size():
		a.equips[i] = {}


## 防具 6 格（装备类型 3～8 ＝ 槽位 2～7）
const ARMOR := [2, 3, 4, 5, 6, 7]
const NECK := 8
const ART := 16


func _rules() -> void:
	var s := _state("war")
	var a := s.actor(int(s.party[0]))
	var b := s.actor(int(s.party[1]))
	var c := s.actor(int(s.party[2]))
	var R := XTianqiRingStyle
	_clear(a)
	for k in 4:
		a.equips[ARMOR[k]] = _set_piece("hei")
	var r := R.resolve(a)
	check("rule_set4_no_band", r.band == "" and (r.dots as Dictionary).size() == 4, r)
	check("rule_set4_dots_tint", (r.dots as Dictionary).values().all(func(col): return col == R.seal_tint("hei")), r.dots)
	a.equips[ARMOR[4]] = _set_piece("hei")
	r = R.resolve(a)
	check("rule_set5_band", r.band == "seal_hei" and (r.dots as Dictionary).size() == 5, r)
	check("rule_set5_caption", R.caption_suffix(r) == " · 黑印", R.caption_suffix(r))
	a.equips[ARMOR[4]] = _set_piece("bai")
	r = R.resolve(a)
	check("rule_swap_one_back", r.band == "" and (r.dots as Dictionary).size() == 4 and not (r.dots as Dictionary).has(ARMOR[4]), r)
	# 混穿 3＋3：各球各亮各的色
	_clear(a)
	for k in 6:
		a.equips[ARMOR[k]] = _set_piece("hei" if k < 3 else "mo")
	r = R.resolve(a)
	check("rule_mixed_3_3_dots", r.band == "" and r.dots[ARMOR[0]] == R.seal_tint("hei") and r.dots[ARMOR[5]] == R.seal_tint("mo"), r.dots)
	# 微亮：本线第三档净印
	_clear(a)
	a.equips[NECK] = XTianqiRewards.make_item("seal", "war", 3)
	r = R.resolve(a)
	check("rule_glint_jingyin3", r.band == "glint" and R.caption_suffix(r) == "", r)
	a.equips[NECK] = XTianqiRewards.make_item("seal", "war", 2)
	check("rule_glint_jingyin2_no", R.resolve(a).band == "")
	a.equips[NECK] = XTianqiRewards.make_item("seal", "death", 3)   # 旧线净印（本档走战争）
	check("rule_glint_old_line_no", R.resolve(a).band == "")
	# 微亮另两条：没接恒假；接上就命中
	_clear(a)
	check("rule_glint_hooks_default_false", R.resolve(a).band == "")
	R.orig_set_full_hook = func(_x): return true
	check("rule_glint_orig_set", R.resolve(a).band == "glint")
	R.orig_set_full_hook = Callable()
	R.runeword_hook = func(_x): return true
	check("rule_glint_runeword", R.resolve(a).band == "glint")
	R.GLINT = false
	check("rule_glint_switch_off", R.resolve(a).band == "")
	R.GLINT = true
	# 七印满套盖过微亮
	for k in 5:
		a.equips[ARMOR[k]] = _set_piece("mo")
	check("rule_seal_over_glint", R.resolve(a).band == "seal_mo")
	R.runeword_hook = Callable()
	# 遗物：完整／残缺
	_clear(a)
	a.equips[ART] = XTianqiRewards.make_item("relic", "death", 1, false)
	r = R.resolve(a)
	check("rule_relic_full", r.center == "relic_death" and float(r.center_dim) == 1.0 and r.center_note == "", r)
	a.equips[ART] = XTianqiRewards.make_item("relic", "death", 1, true)
	r = R.resolve(a)
	check("rule_relic_half", r.center == "relic_death" and is_equal_approx(float(r.center_dim), 0.6) and r.center_note == "（残）", r)
	check("rule_relic_caption", R.caption_suffix(r) == " · 死亡遗物（残）", R.caption_suffix(r))
	for k in 5:
		a.equips[ARMOR[k]] = _set_piece("hei")
	check("rule_caption_both", "身上 6 件" + R.caption_suffix(R.resolve(a)) == "身上 6 件 · 黑印 · 死亡遗物（残）", R.caption_suffix(R.resolve(a)))
	# 七印神器：全队只第一个戴的亮
	_clear(a)
	_clear(b)
	_clear(c)
	var akey := str((XTianqiQiyinGear.artifacts()[0] as Dictionary).key)
	var art := func(): return _gear({"kind": "artifact", "key": akey}, {"etypeId": 17})
	a.equips[ART] = art.call()
	r = R.resolve(a)
	check("rule_artifact_solo_no_party", r.center == "qiyin_artifact" and R.caption_suffix(r) == " · 七印神器", r)
	check("rule_artifact_solo_party", R.resolve(a, [a, b]).center == "qiyin_artifact")
	b.equips[ART] = art.call()
	var ra := R.resolve(a, [a, b])
	var rb := R.resolve(b, [a, b])
	check("rule_artifact_two_first_only", ra.center == "qiyin_artifact" and rb.center == "" and rb.center_note == "（未生效）" \
		and R.caption_suffix(rb) == " · 七印神器（未生效）", [ra, rb])
	check("rule_artifact_reorder", R.resolve(b, [b, a]).center == "qiyin_artifact" and R.resolve(a, [b, a]).center == "")
	check("rule_artifact_backup_off", R.resolve(c, [a, b]).center == "")
	c.equips[ART] = art.call()
	check("rule_artifact_backup_inactive", R.resolve(c, [a, b]).center == "" and R.resolve(c, [a, b]).center_note == "（未生效）")
	# 白名单 8 件成长／纪念神器：不改环心
	_clear(a)
	var wl_ok := true
	for id in XTianqiGear.ARTIFACTS:
		var t := XGear.template("armor", int(id))
		if t.is_empty():
			continue
		a.equips[ART] = t
		if R.resolve(a, [a]).center != "" or R.resolve(a, [a]).center_note != "":
			wl_ok = false
	check("rule_whitelist_no_center", wl_ok)
	# 毕业武器：只亮自己那颗；刻印专属武器亮球框；双持两把不同印各自染色
	_clear(a)
	var wk_hei := str((XTianqiQiyinGear.weapons_of_seal("hei")[0] as Dictionary).key)
	var wk_bai := str((XTianqiQiyinGear.weapons_of_seal("bai")[0] as Dictionary).key)
	a.equips[0] = _gear({"kind": "weapon", "seal": "hei", "key": wk_hei, "true_seal": false})
	r = R.resolve(a)
	check("rule_weapon_one_orb", (r.orbs as Dictionary).keys() == [0] and r.orbs[0].tint == R.seal_tint("hei") and r.band == "" and r.center == "", r)
	a.equips[0] = _gear({"kind": "engrave", "key": wk_bai})
	r = R.resolve(a)
	check("rule_engrave_orb", (r.orbs as Dictionary).keys() == [0] and r.orbs[0].tint == R.seal_tint("bai"), r)
	a.equips[0] = _gear({"kind": "weapon", "seal": "hei", "key": wk_hei, "true_seal": false})
	a.equips[1] = _gear({"kind": "weapon", "seal": "bai", "key": wk_bai, "true_seal": false})
	r = R.resolve(a)
	check("rule_dual_two_tints", (r.orbs as Dictionary).size() == 2 and r.orbs[0].tint == R.seal_tint("hei") and r.orbs[1].tint == R.seal_tint("bai"), r)
	# 球框两档（D108／D109）：专属武器（不论刻没刻印）套斜角框＋特效；神话及以上武器淡框；两档都中取特殊；只管槽位 0、1
	# （T047 起默认 ORB_FX＝tiers；这一段在 sweep 档跑，同时就是「改回 sweep＝T044 原样」的回退断言）
	R.ORB_FX = "sweep"
	_clear(a)
	var excl := {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "note": "<req_actors: 1>"}
	a.equips[0] = _gear({}, excl)
	r = R.resolve(a)
	check("tier_exclusive_plain_gold", (r.orbs as Dictionary).keys() == [0] and r.orbs[0].style == "orb_seal" and r.orbs[0].tint == R.seal_tint("") and r.orbs[0].fx == R.ORB_FX, r)
	a.equips[0] = _gear({"kind": "engrave", "key": wk_bai}, excl)
	r = R.resolve(a)
	check("tier_exclusive_engraved_seal_color", r.orbs[0].style == "orb_seal" and r.orbs[0].tint == R.seal_tint("bai"), r)
	var myth := {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "meta": {"quality": "14"}}
	a.equips[1] = _gear({}, myth)
	r = R.resolve(a)
	check("tier_mythic_outline", r.orbs[1].style == "orb_tier" and r.orbs[1].tint == R.orb_tier_tint(XQuality.color(a.equips[1])) and not r.orbs[1].has("fx") and float(r.orbs[1].outline_w) == 2.0, r)
	var mc: Color = r.orbs[1].tint
	check("tier_mythic_not_pure_red", not (mc.r8 >= R.RED_R and mc.g8 <= R.RED_G and mc.b8 <= R.RED_B), mc.to_html())
	a.equips[1] = _gear({}, {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "meta": {"quality": "8"}})
	check("tier_red_quality_swapped_rust", R.orb_tier_tint(Color("ff483c")) == Color("d9925c") and R.orb_tier_tint(Color("fffa32")) == Color("fffa32"))
	check("tier_below_mythic_none", not (R.resolve(a).orbs as Dictionary).has(1))
	var both := excl.duplicate()
	both["meta"] = {"quality": "14"}
	a.equips[1] = _gear({}, both)
	check("tier_both_takes_special", R.resolve(a).orbs[1].style == "orb_seal")
	a.equips[1] = _gear({"kind": "weapon", "seal": "hei", "key": wk_hei, "true_seal": false}, myth)
	check("tier_seal_weapon_still_seal_color", R.resolve(a).orbs[1].tint == R.seal_tint("hei") and R.resolve(a).orbs[1].style == "orb_seal")
	_clear(a)
	a.equips[1] = _gear({}, {"kind": "armor", "atypeId": 1, "etypeId": 3, "meta": {"quality": "14"}})   # 非双持：槽位 1 是神话防具，不出框
	check("tier_slot1_mythic_armor_no_orb", (R.resolve(a).orbs as Dictionary).is_empty(), R.resolve(a).orbs)
	a._cat_bare = true   # 178 哈基米：第 0 格不算，槽位 1 是头盔，神话头盔不出框
	_clear(a)
	a.equips[1] = _gear({}, {"kind": "armor", "atypeId": 1, "etypeId": 3, "meta": {"quality": "14"}})
	check("tier_cat_slot1_mythic_helmet_no_orb", (R.resolve(a).orbs as Dictionary).is_empty(), R.resolve(a).orbs)
	a._cat_bare = false
	_clear(a)
	a.equips[2] = _gear({}, excl)
	a.equips[9] = _gear({}, myth)
	check("tier_only_slots_0_1", (R.resolve(a).orbs as Dictionary).is_empty(), R.resolve(a).orbs)
	a.equips[0] = _gear({}, excl)
	R.ORB_TIERS = false
	check("tier_switch_off_main_behavior", (R.resolve(a).orbs as Dictionary).is_empty())
	R.ORB_TIERS = true
	_clear(a)
	a.equips[5] = _gear({}, {"meta": {"quality": "9"}})
	check("tier_sweep_rollback_no_heirloom", (R.resolve(a).orbs as Dictionary).is_empty(), R.resolve(a).orbs)
	R.ORB_FX = "tiers"
	_clear(a)
	_fx_tiers(a, wk_hei, wk_bai)
	# 备注挂球框
	_clear(a)
	a.equips[9] = _gear({}, {"note": "<ring_style:orb_seal:zhen>"})
	r = R.resolve(a)
	check("rule_item_tag_orb", (r.orbs as Dictionary).has(9) and r.orbs[9].tint == R.seal_tint("zhen"), r)
	check("rule_note_tag_parse", R.note_tag({"note": "x<ring_style:orb_seal>y"}) == ["orb_seal", ""] and R.note_tag({"note": "无"}).is_empty())
	# 开关：ENABLED 关、设置关、非天启篇 → 空
	for k in 5:
		a.equips[ARMOR[k]] = _set_piece("hei")
	check("rule_on_baseline", R.resolve(a).band == "seal_hei")
	R.ENABLED = false
	var off := R.resolve(a)
	check("rule_enabled_off_empty", off.band == "" and (off.orbs as Dictionary).is_empty() and (off.dots as Dictionary).is_empty() and off.sig == "", off)
	R.ENABLED = true
	XConfig.set_flag(R.SETTING, false)
	check("rule_setting_off_empty", R.resolve(a).band == "" and (R.resolve(a).dots as Dictionary).is_empty())
	XConfig.set_flag(R.SETTING, true)
	var xs := XState.new_game(3, 1, [8, 9, 10])
	var xa := xs.actor(int(xs.party[0]))
	for k in 5:
		xa.equips[ARMOR[k]] = _set_piece("hei")
	check("rule_not_tianqi_empty", R.resolve(xa, [], xs).band == "")
	XState.current = s
	# 指纹
	check("rule_sig_changes", R.resolve(a).sig != R.resolve(b).sig and R.resolve(a).sig == R.resolve(a).sig)


## D113 四档（T047）：分档、多档取高、栏位、回退
func _fx_tiers(a: XActor, wk_hei: String, wk_bai: String) -> void:
	var R := XTianqiRingStyle
	var F := XSkinOrbFx
	var excl := {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "note": "<req_actors: 1>"}
	var myth := {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "meta": {"quality": "14"}}
	var plain_w := {"kind": "weapon", "wtypeId": 1, "etypeId": 1}
	var zy := {"alien": {"uid": "alien-1", "tq": {"line": "war", "level": "zhongyan"}}}
	var grad := {"kind": "weapon", "seal": "hei", "key": wk_hei, "true_seal": false}
	var eng := {"kind": "engrave", "key": wk_bai}
	check("fx_rank_order", F.rank("flame") > F.rank("seal7") and F.rank("seal7") > F.rank("stars") and F.rank("stars") > F.rank("glint") and F.rank("glint") > F.rank(""))
	check("fx_default_tiers", R.ORB_FX == "tiers")
	# 每一档单独命中
	a.equips[0] = _gear(eng, excl)
	var r := R.resolve(a)
	check("fx_flame_engraved_exclusive", r.orbs[0].fx == "flame" and r.orbs[0].style == "orb_seal" and r.orbs[0].tint == R.seal_tint("bai"), r.orbs)
	_clear(a)
	a.equips[1] = _gear({}, plain_w.merged(zy))
	r = R.resolve(a)
	check("fx_flame_zhongyan_weapon", (r.orbs as Dictionary).keys() == [1] and r.orbs[1].fx == "flame" and r.orbs[1].style == "orb_seal" and r.orbs[1].tint == R.seal_tint(""), r.orbs)
	_clear(a)
	a.equips[ARMOR[1]] = _gear({}, zy)
	check("fx_zhongyan_armor_no_flame", (R.resolve(a).orbs as Dictionary).is_empty(), R.resolve(a).orbs)
	a.equips[ARMOR[1]] = {}
	a.equips[0] = _gear({}, plain_w.merged({"alien": {"tq": {"line": "war", "level": "jiehuo"}}}))
	check("fx_lower_alien_no_flame", (R.resolve(a).orbs as Dictionary).is_empty(), R.resolve(a).orbs)
	a.equips[0] = _gear(grad)
	r = R.resolve(a)
	check("fx_seal7_graduation", r.orbs[0].fx == "seal7" and r.orbs[0].tint == R.seal_tint("hei"), r.orbs)
	_clear(a)
	a.equips[0] = _gear({}, excl)
	check("fx_stars_exclusive", R.resolve(a).orbs[0].fx == "stars" and R.resolve(a).orbs[0].tint == R.seal_tint(""), R.resolve(a).orbs)
	_clear(a)
	a.equips[ARMOR[3]] = _gear({}, {"meta": {"quality": "9"}})   # 传家宝防具：不在武器栏也出
	a.equips[ART] = _gear({}, {"etypeId": 17, "note": "<KyoUnique: 测试>"})   # 独特物件在神器栏
	a.equips[NECK] = _gear({}, {"etypeId": 9, "meta": {"quality": "8"}})   # 不朽非传家宝：不出
	r = R.resolve(a)
	check("fx_stars_any_slot", (r.orbs as Dictionary).has(ARMOR[3]) and r.orbs[ARMOR[3]].fx == "stars" and (r.orbs as Dictionary).has(ART) and r.orbs[ART].fx == "stars"
		and r.orbs[ART].style == "orb_seal" and not (r.orbs as Dictionary).has(NECK), r.orbs)
	_clear(a)
	a.equips[0] = _gear({}, myth)
	r = R.resolve(a)
	check("fx_glint_mythic_outline", r.orbs[0].style == "orb_tier" and r.orbs[0].fx == "glint" and r.orbs[0].tint == R.orb_tier_tint(XQuality.color(a.equips[0])) and float(r.orbs[0].outline_w) == 2.0, r.orbs)
	_clear(a)
	a.equips[9] = _gear({}, myth)
	a.equips[ARMOR[0]] = _gear({}, {"meta": {"quality": "14"}})
	check("fx_glint_weapon_slots_only", (R.resolve(a).orbs as Dictionary).is_empty(), R.resolve(a).orbs)
	_clear(a)
	a.equips[1] = _gear({}, {"kind": "armor", "atypeId": 1, "etypeId": 3, "meta": {"quality": "14"}})
	check("fx_glint_not_on_armor_slot1", (R.resolve(a).orbs as Dictionary).is_empty())
	# 同时命中两档：取高
	_clear(a)
	a.equips[0] = _gear(eng, excl.merged({"meta": {"quality": "14"}}))   # 灵焰＋双星＋微光 → 灵焰
	a.equips[1] = _gear(grad, myth)   # 七印封缄＋微光 → 七印封缄
	r = R.resolve(a)
	check("fx_two_tiers_flame_over_stars_glint", r.orbs[0].fx == "flame", r.orbs)
	check("fx_two_tiers_seal7_over_glint", r.orbs[1].fx == "seal7" and r.orbs[1].style == "orb_seal", r.orbs)
	a.equips[0] = _gear(grad, plain_w.merged(zy).merged({"note": "<KyoUnique: 测试>", "meta": {"quality": "9"}}))   # 毕业武器带终焉核＋独特＋传家宝 → 灵焰
	check("fx_two_tiers_flame_over_seal7", R.resolve(a).orbs[0].fx == "flame" and R.resolve(a).orbs[0].tint == R.seal_tint("hei"), R.resolve(a).orbs)
	check("fx_two_tiers_seal7_over_stars", R.fx_tier(_gear(grad, {"kind": "weapon", "note": "<KyoUnique: 测试>"}), 0) == "seal7")
	a.equips[1] = _gear({}, excl.merged({"meta": {"quality": "14"}}))   # 双星＋微光 → 双星
	check("fx_two_tiers_stars_over_glint", R.resolve(a).orbs[1].fx == "stars" and R.resolve(a).orbs[1].style == "orb_seal", R.resolve(a).orbs)
	check("fx_two_tiers_zhongyan_heirloom", R.fx_tier(_gear({}, plain_w.merged(zy).merged({"meta": {"quality": "9"}})), 0) == "flame")
	check("fx_tier_unit_glint_slot_gate", R.fx_tier(_gear({}, myth), 0) == "glint" and R.fx_tier(_gear({}, myth), 1) == "glint" and R.fx_tier(_gear({}, myth), 2) == "")
	# 指纹带上特效档：同框同色换档也算变
	_clear(a)
	a.equips[0] = _gear({}, excl)
	var s1: String = R.resolve(a).sig
	a.equips[0] = _gear({}, plain_w.merged(zy))
	check("fx_sig_has_tier", s1 != R.resolve(a).sig, [s1, R.resolve(a).sig])
	# 开关
	R.ORB_TIERS = false
	check("fx_tiers_switch_off_empty", (R.resolve(a).orbs as Dictionary).is_empty())
	R.ORB_TIERS = true
	R.ORB_FX = "sweep"
	check("fx_sweep_rollback_zhongyan_none", (R.resolve(a).orbs as Dictionary).is_empty(), R.resolve(a).orbs)
	a.equips[0] = _gear({}, excl)
	check("fx_sweep_rollback_t044", R.resolve(a).orbs[0].fx == "sweep")
	R.ORB_FX = "tiers"
	_clear(a)


## 四档帧图：二值 alpha、半径 ≤ 28、不出正红、会动、静帧固定；nav 动效档
func _orb_fx_frames() -> void:
	var F := XSkinOrbFx
	for kind in F.KINDS:
		var ok := true
		var maxr := 0.0
		var reds := 0
		var lit := 0
		for fr in [0, F.STILL, F.FRAMES - 1]:
			var img := F.image(kind, fr)
			for y in F.SIZE:
				for x in F.SIZE:
					var p := img.get_pixel(x, y)
					if p.a8 != 0 and p.a8 != 255:
						ok = false
					if p.a8 > 0:
						lit += 1
						maxr = maxf(maxr, Vector2(x - F.C, y - F.C).length())
						if p.r8 >= XTianqiRingStyle.RED_R and p.g8 <= XTianqiRingStyle.RED_G and p.b8 <= XTianqiRingStyle.RED_B:
							reds += 1
		check("fxframe_%s_binary_alpha" % kind, ok)
		check("fxframe_%s_within_28" % kind, maxr <= 28.0 and lit > 0, maxr)
		check("fxframe_%s_no_red" % kind, reds == 0, reds)
		check("fxframe_%s_animates" % kind, F.image(kind, 0).get_data() != F.image(kind, F.STILL).get_data())
		print("ORB_FX_MAX_R %s=%.2f" % [kind, maxr])
	# T062 加亮版：七印、双星整圈 36 帧都要二值 alpha、半径 ≤ 28、没有正红；并钉住深蓝描边、七印内圈点、双星星头暖白中心
	for kind in ["seal7", "stars"]:
		var all_ok := true
		var outline := 0
		for fr in F.FRAMES:
			var im := F.image(kind, fr)
			for y in F.SIZE:
				for x in F.SIZE:
					var p := im.get_pixel(x, y)
					if p.a8 == 0:
						continue
					if p.a8 != 255 or Vector2(x - F.C, y - F.C).length() > 28.0 or (p.r8 >= XTianqiRingStyle.RED_R and p.g8 <= XTianqiRingStyle.RED_G and p.b8 <= XTianqiRingStyle.RED_B):
						all_ok = false
					if p.to_html(false) == "171c32":
						outline += 1
		check("fxbright_%s_36frames_clean" % kind, all_ok)
		check("fxbright_%s_has_navy_outline" % kind, outline > 40, outline)
	var star := F.image("stars", F.STILL)
	var head := 0
	for y in F.SIZE:
		for x in F.SIZE:
			if star.get_pixel(x, y).to_html(false) == "fff7d6":
				head += 1
	check("fxbright_stars_head_centre_warm", head == 2, head)
	check("fxbright_seal7_inner_dot", F.image("seal7", 0).get_pixelv(Vector2i(F.C + 20, F.C)).to_html(false) == "e2fff6")
	var g22 := F.image("glint", 0, 22.0)
	var gr := 0.0
	for y in F.SIZE:
		for x in F.SIZE:
			if g22.get_pixel(x, y).a8 > 0:
				gr = maxf(gr, Vector2(x - F.C, y - F.C).length())
	check("fxframe_glint_follows_orb_r", gr <= 23.5 and gr >= 21.5, gr)
	check("fxframe_still_fixed", F.frame_of("flame", 0.37, 0.5, true) == F.STILL and F.frame_of("flame", 0.0, 0.0, false) == 0 and F.frame_of("flame", 0.72, 0.0, false) == F.FRAMES / 2)
	var b0 := F.built
	F.texture("stars", 3)
	F.texture("stars", 3)
	check("fxframe_cached", F.built <= b0 + 1)
	# nav：减动效（简化、关）停在静帧；全部会动
	var rn := XSkinRingNav.new()
	rn.size = Vector2(800, 600)
	rn.items = [{"name": "甲"}, {"name": "乙"}]
	var ft := XTianqiRingStyle.texture("ring_orb_frame.png", "orb")
	rn.orb_frames = {0: {"tex": ft, "tint": Color.WHITE, "fx": "stars"}, 1: {"outline": Color("d9925c"), "outline_w": 2.0, "fx": "glint"}}
	add_child(rn)
	for lvl in [XUiSkin.Motion.OFF, XUiSkin.Motion.SIMPLE]:
		XUiSkin.motion_override = lvl
		rn._spin = 0.8
		rn.queue_redraw()
		await frames(2)
		check("fxnav_still_motion_%d" % lvl, rn.orb_fx_drawn.get(0, []) == ["stars", F.STILL] and rn.orb_fx_drawn.get(1, []) == ["glint", F.STILL], rn.orb_fx_drawn)
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	rn._spin = 0.0
	rn.queue_redraw()
	await frames(1)
	var f0: Array = rn.orb_fx_drawn.get(0, [])
	rn._spin = 0.5
	rn.queue_redraw()
	await frames(1)
	check("fxnav_full_animates", not f0.is_empty() and rn.orb_fx_drawn.get(0, []) != f0 or not XUiSkin.breathing(), [f0, rn.orb_fx_drawn])
	check("fxnav_offhand_half_phase", F.frame_of("stars", 0.0, 0.5, false) == F.FRAMES / 2)
	# 帧耗时：13 栏全亮（13 颗斜角框＋特效），_draw_layers 每帧微秒（同 T034 的 200 帧平均口径）；对照 T044 sweep、无特效
	var items := []
	for k in 13:
		items.append({"name": "栏%d" % k})
	rn.items = items
	rn._spin = 0.3
	var res := {}
	for mode in ["none", "sweep", "stars", "flame", "seal7", "mix"]:
		var fr := {}
		for k in 13:
			var fx: String = mode if mode != "none" and mode != "mix" else ("" if mode == "none" else ["flame", "seal7", "stars", "stars"][k % 4])
			fr[k] = {"tex": ft, "tint": Color.WHITE, "fx": fx}
		rn.orb_frames = fr
		rn._draw_layers()   # 预热（帧贴图生成）
		var t0 := Time.get_ticks_usec()
		for f in 200:
			rn._spin += 0.016
			rn._draw_layers()
		res[mode] = (Time.get_ticks_usec() - t0) / 200.0
	print("ORB_FX_US（13 栏全亮 _draw_layers，200 帧平均，动效全部）" + JSON.stringify(res))
	check("fxperf_13_lit_reasonable", float(res.stars) < float(res.sweep) * 3.0 + 200.0, res)
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	rn.queue_free()
	await frames(1)


func _textures() -> void:
	var R := XTianqiRingStyle
	R.reload_table()
	var reds := {}
	for key in (R.data().styles as Dictionary):
		var st := R.style(key)
		var art: Dictionary = st.get("art", {})
		for k in art:
			if k == "band" or k == "frame":
				var t := R.texture(str(art[k]), {"band": "band", "frame": "orb" if st.layer == "orb" else "center"}[k])
				if st.layer == "orb":
					for seal in (R.data().seal_tints as Dictionary):
						reds[key + ":" + seal] = R.red_pixels(t, R.seal_tint(seal))
				else:
					reds[key + ":" + k] = R.red_pixels(t)
			elif k == "circle":
				var ct := R.texture(str(art.circle), "circle")
				var tint := Color.html(str(art.get("circle_tint", "#ffffff")))
				reds[key + ":circle"] = R.red_pixels(ct, tint) if ct != null else -1
	check("tex_no_red", reds.values().all(func(n): return n == 0), reds)
	check("tex_hong_circle_tinted", reds.get("seal_hong:circle") == 0 and R.red_pixels(R.texture("res://content/tianqi/qiyin/circles/hong.png", "circle")) > 0,
		"hong.png 原图该有正红、染色后没有")
	var band := R.placeholder("band")
	var center := R.placeholder("center")
	var orb := R.placeholder("orb")
	check("tex_placeholder_sizes", band.get_size() == Vector2(288, 288) and center.get_size() == Vector2(96, 96) and orb.get_size() == Vector2(56, 56))
	check("tex_seal_tints_7", (R.data().seal_tints as Dictionary).size() == 7 and XTianqiQiyinGear.seal_keys().all(func(k): return (R.data().seal_tints as Dictionary).has(k)))
	# 占位图尺寸规矩：环心框 33～38、尖到 46 且在 12 点 ±15° 内；球框身 ≤ 24、斜角饰 ≤ 28
	var ci := center.get_image()
	var co := orb.get_image()
	var c_ok := true
	for y in 96:
		for x in 96:
			if ci.get_pixel(x, y).a > 0.0:
				var p := Vector2(x + 0.5, y + 0.5) - Vector2(48, 48)
				var d := p.length()
				if d < 33.0 or d > 46.0 or (d > 38.0 and absf(rad_to_deg(p.angle()) + 90.0) > 15.0):
					c_ok = false
	var o_ok := true
	for y in 56:
		for x in 56:
			if co.get_pixel(x, y).a > 0.0:
				var p := Vector2(x + 0.5, y + 0.5) - Vector2(28, 28)
				if p.length() > 28.0 or (p.length() > 24.0 and absf(absf(p.x) - absf(p.y)) > 1.5):
					o_ok = false
	check("tex_center_bounds", c_ok)
	check("tex_orb_bounds", o_ok)


func _intro_kinds() -> void:
	var R := XTianqiRingStyle
	var none := R.empty_result()
	var seal := R.empty_result()
	seal.band = "seal_hei"
	var glint := R.empty_result()
	glint.band = "glint"
	var relic := R.empty_result()
	relic.center = "relic_death"
	var half := relic.duplicate()
	half.center_dim = 0.6
	var orb := R.empty_result()
	orb.orbs = {0: {"style": "orb_seal", "tint": Color.WHITE}}
	check("intro_seal_burn", R.intro_kind(none, seal) == "burn")
	check("intro_glint_fade", R.intro_kind(none, glint) == "fade" and R.intro_kind(glint, none) == "fade")
	check("intro_off_fade", R.intro_kind(seal, none) == "fade")
	check("intro_glint_to_seal_burn", R.intro_kind(glint, seal) == "burn")
	check("intro_relic_burn_half_fade", R.intro_kind(none, relic) == "burn" and R.intro_kind(none, half) == "fade")
	check("intro_orb_only_none", R.intro_kind(none, orb) == "")


# ---- 装备页 ----

func _build_equip(cat := false) -> XEquipScene:
	var s := _state("war")
	if cat:
		s.party.erase(XCat.ACTOR)
		s.party.insert(0, XCat.ACTOR)
	var page := XEquipScene.new()
	add_child(page)
	await frames(4)
	return page


func _bump(page: XEquipScene) -> void:
	page._cand_rev += 1
	page._refresh()
	await frames(2)


func _page() -> void:
	XSkinEquipPage.LAYOUT = 3
	var page := await _build_equip()
	var sk: XSkinEquipPage = page.skin
	var ring := sk.ring
	var a := page.actor()
	check("page_branched", XSkinEquipPage.branched() and ring.items.size() == 13)
	var pos0 := []
	for i in ring.items.size():
		pos0.append(ring.item_pos(i))
	var r0 := ring.orb_radius
	check("page_default_plain", ring.style_art.is_empty() and ring.orb_frames.is_empty() and ring.labels_on == "parent" and ring.style == XSkinEquipPage.base_style())
	# 副手穿毕业武器：亮的是副手那颗（items[i].key == 1），不是神器那颗（第 1 项）
	_clear(a)
	var wk := str((XTianqiQiyinGear.weapons_of_seal("hei")[0] as Dictionary).key)
	a.equips[1] = _gear({"kind": "weapon", "seal": "hei", "key": wk, "true_seal": false})
	await _bump(page)
	var lit: Array = ring.orb_frames.keys()
	check("page_slot_map_offhand", lit.size() == 1 and int(ring.items[int(lit[0])].key) == 1 and int(lit[0]) != 1, [lit, ring.items.map(func(it): return it.key)])
	check("page_slot_map_not_artifact", int(ring.items[1].key) != 1, ring.items[1].key)
	check("page_layers_on", ring.ring_layers() and ring.labels_on == "label_ci")
	# 层序：_orb_ci → _label_ci → _art_ci，都在子控件 ring_top 之前；没设 draw_index
	check("page_layer_order", ring.layer_order == ["band_ci(behind)", "parent", "orb_ci", "label_ci", "art_ci", "children"] and ring_top_after(ring, sk))
	# 套装 5 件＋遗物：环身、环心、说明
	for k in 5:
		a.equips[ARMOR[k]] = _set_piece("hei")
	a.equips[ART] = XTianqiRewards.make_item("relic", "death", 1, false)
	await _bump(page)
	check("page_band_art", ring.style_art.get("band") is Texture2D and ring.style_art.get("circle") is Texture2D and ring.orb_dots.size() == 5)
	check("page_caption", sk.caption() == "已装备 7 件 · 黑印 · 死亡遗物", sk.caption())
	var cf := sk.center_frame()
	var cr := sk.center_frame_rect(cf) if cf != null else Rect2()
	check("page_center_frame", cf != null and cr.size == Vector2(96, 96) and cr.position == cr.position.round() \
		and cr.get_center().distance_to(ring.center()) <= 0.71, [cr, ring.center()])
	# 位置没动
	var same := true
	for i in ring.items.size():
		if ring.item_pos(i) != pos0[i]:
			same = false
	check("page_positions_same", same and ring.orb_radius == r0)
	# 挪光标不重算
	var calls := XTianqiRingStyle.resolve_calls
	for k in 13:
		page._unhandled_input(_key("ui_down"))
	check("page_cursor_no_resolve", XTianqiRingStyle.resolve_calls == calls, XTianqiRingStyle.resolve_calls - calls)
	# 换出战顺序：重算
	var s := XState.current
	s._ensure_slots()
	var bs := s.battle_slots.duplicate()
	var tmp = bs[0]
	bs[0] = bs[1]
	bs[1] = tmp
	s.battle_slots = bs
	page._refresh()
	check("page_order_resolves", XTianqiRingStyle.resolve_calls == calls + 1, XTianqiRingStyle.resolve_calls - calls)
	# 亲手换装才演：同一人同一顺序下换上第 5 件 → 演 burn；换人不演
	XUiSkin.motion_override = XUiSkin.Motion.SIMPLE
	a.equips[ARMOR[4]] = {}
	await _bump(page)
	a.equips[ARMOR[4]] = _set_piece("hei")
	await _bump(page)
	check("page_intro_on_equip", ring.intro_kind == "burn" and ring.intro_t < 1.0, [ring.intro_kind, ring.intro_t])
	# P2-1：演出进行中换出战顺序（切人同理）→ 演出作废，不串半途铺开、说明不闪旧金
	var sw := s.battle_slots.duplicate()
	var sw0 = sw[0]
	sw[0] = sw[1]
	sw[1] = sw0
	s.battle_slots = sw
	page._refresh()
	check("page_switch_cancels_intro", ring.intro_kind == "" and ring.intro_t == 1.0 and sk._intro_ms == -1 and ring.fade_from.is_empty(), [ring.intro_kind, ring.intro_t, sk._intro_ms])
	# P2-2：脱下一件 → fade，旧环快照淡出（旧环心框也留着）；0.3 秒后清掉
	a.equips[ARMOR[4]] = {}
	await _bump(page)
	check("page_takeoff_fade", ring.intro_kind == "fade" and ring.intro_t < 1.0 and not ring.fade_from.is_empty() and ring.fade_from.get("art", {}).get("band") is Texture2D, [ring.intro_kind, ring.intro_t])
	check("page_takeoff_center_ghost", sk._center_fade_from != null, sk._center_fade_from)
	ring.intro_t = 0.0   # 带窗口时真帧也在走，钉回起点再量
	ring.advance(0.15)
	check("page_takeoff_half", ring.intro_alpha() > 0.4 and ring.intro_alpha() < 0.6 and not ring.fade_from.is_empty(), ring.intro_alpha())
	ring.advance(0.2)
	check("page_takeoff_done", ring.intro_t == 1.0 and ring.fade_from.is_empty())
	a.equips[ARMOR[4]] = _set_piece("hei")   # 穿回去，后面的断言接着用满套
	await _bump(page)
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	# 开关关：环回默认，名字回父层
	XTianqiRingStyle.ENABLED = false
	await _bump(page)
	check("page_enabled_off_plain", ring.style_art.is_empty() and ring.orb_frames.is_empty() and ring.orb_dots.is_empty() and ring.labels_on == "parent" \
		and ring.style == XSkinEquipPage.base_style() and sk.center_frame() == null and sk.caption() == "已装备 7 件", sk.caption())
	# 挪光标耗时增量：开关开／关交替各挪 13 格，量 9 轮各取最快一趟（负载只会让耗时变大；单趟抖动约 1 毫秒，比门还大）；门仍是 0.5 毫秒
	var cost := {true: [], false: []}
	for r in 9:
		for on in ([true, false] if r % 2 == 0 else [false, true]):
			XTianqiRingStyle.ENABLED = on
			await _bump(page)
			var t1 := Time.get_ticks_usec()
			for k in 13:
				page._unhandled_input(_key("ui_down"))
			cost[on].append((Time.get_ticks_usec() - t1) / 13.0)
	XTianqiRingStyle.ENABLED = false
	await _bump(page)
	cost[true].sort()
	cost[false].sort()
	var styled_us: float = cost[true][0]
	var plain_us: float = cost[false][0]
	print("RING_SYNC_US styled=%.1f plain=%.1f" % [styled_us, plain_us], cost)
	check("page_cursor_cost", styled_us - plain_us <= 500.0, [styled_us, plain_us])
	XTianqiRingStyle.ENABLED = true
	page.queue_free()
	await frames(3)
	# 178 哈基米（没有副手）：武器那颗亮，不出错
	var cp := await _build_equip(true)
	var ca := cp.actor()
	check("cat_first", ca.actor_id == XCat.ACTOR, ca.actor_id)
	ca.equips[0] = _gear({"kind": "weapon", "seal": "hei", "key": wk, "true_seal": false})
	await _bump(cp)
	var cl: Array = cp.skin.ring.orb_frames.keys()
	check("cat_weapon_orb", cl.size() == 1 and int(cp.skin.ring.items[int(cl[0])].key) == 0, cl)
	cp.queue_free()
	await frames(3)


## ring_top 是环的子控件：子控件画在环的子画布项之后（它是 _init 之后才 add_child 的）
func ring_top_after(ring: XSkinRingNav, sk: XSkinEquipPage) -> bool:
	return sk.ring_top.get_parent() == ring and sk.ring_top.z_index == 0 and sk.ring_top.get_index() == 0


# ---- 不压字（7.5 v0.2.1 口径） ----

func _no_overlap() -> void:
	var cases := [["key100", 0, 100], ["touch100", 1, 100], ["f130", 1, 130]]
	for cat in [false, true]:
		for cs in cases:
			XUiSkin.touch_override = cs[1]
			XFontScale.set_value("global", cs[2])
			var page := await _build_equip(cat)
			var ring: XSkinRingNav = page.skin.ring
			var tag := "%s_%s" % ["cat" if cat else "std", cs[0]]
			var bad := []
			for sel in range(-1, ring.items.size()):
				ring.index = maxi(sel, 0)
				ring._scales.clear()
				if sel < 0:   # 全部未选中：选中号挪到范围外
					ring.index = ring.items.size() + 5
				var labels := []
				for i in ring.items.size():
					labels.append(ring.label_layout(i).rect)
				var c := ring.center()
				for i in labels.size():
					var rc: Rect2 = labels[i]
					# ① 环心框按圆判：名框到环心最近距离 > 38；名框不碰 12 点 ±15° 扇形（38～46）
					if _rect_dist(rc, c) <= 38.0:
						bad.append(["center", sel, i, _rect_dist(rc, c)])
					if _rect_hits_sector(rc, c, 38.0, 46.0, -90.0, 15.0):
						bad.append(["tip", sel, i])
				for j in ring.items.size():
					var k := ring.item_scale(j)
					var p := ring.item_pos(j)
					# ② 球框：圆 24k＋四个 45° 斜角饰到 28k，不碰别的栏位名
					for i in labels.size():
						if i == j:
							continue
						if _rect_dist(labels[i], p) <= 24.0 * k or _diag_hits(labels[i], p, 24.0 * k, 28.0 * k):
							bad.append(["frame", sel, j, i])
					# 正上方武器那颗：框身圆到本名框 > 0
					if int(ring.items[j].key) == 0 and _rect_dist(labels[j], p) <= 24.0 * k:
						bad.append(["weapon_own", sel, j, _rect_dist(labels[j], p)])
				# ③ 小点（防具 6 颗）：不碰任何名框、连线、别的球
				for j in ring.items.size():
					if not ARMOR.has(int(ring.items[j].key)):
						continue
					var dr := ring.dot_rect(j)
					for i in labels.size():
						if dr.intersects(labels[i]):
							bad.append(["dot_label", sel, j, i])
					for o in ring.items.size():
						if o != j and _rect_dist(dr, ring.item_pos(o)) <= ring.orb_radius * ring.item_scale(o):
							bad.append(["dot_orb", sel, j, o])
					for path in ring.links:
						for q in ring.link_route(path):
							if _rect_dist(dr, c + q) <= 2.3 + 1.5:
								bad.append(["dot_link", sel, j])
								break
			check("nooverlap_" + tag, bad.is_empty(), bad.slice(0, 8))
			page.queue_free()
			await frames(3)
	XUiSkin.touch_override = 0
	XFontScale.set_value("global", 100)


static func _rect_dist(r: Rect2, p: Vector2) -> float:
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return q.distance_to(p)


static func _rect_hits_sector(r: Rect2, c: Vector2, r0: float, r1: float, deg: float, half: float) -> bool:
	for k in 31:
		var a := deg_to_rad(deg - half + 2.0 * half * k / 30.0)
		for rr in range(int(r0), int(r1) + 1):
			if r.has_point(c + Vector2.from_angle(a) * rr):
				return true
	return false


static func _diag_hits(r: Rect2, p: Vector2, r0: float, r1: float) -> bool:
	for a in [45.0, 135.0, 225.0, 315.0]:
		for t in 9:
			if r.has_point(p + Vector2.from_angle(deg_to_rad(a)) * lerpf(r0, r1, t / 8.0)):
				return true
	return false


# ---- 动效档 ----

func _motion() -> void:
	var rn := XSkinRingNav.new()
	rn.items = [{"name": "甲"}, {"name": "乙"}]
	XUiSkin.motion_override = XUiSkin.Motion.SIMPLE
	rn.play_intro("burn")
	var sp := rn._spin
	rn.advance(0.3)
	check("motion_simple_intro_plays", rn.intro_t > 0.4 and rn.intro_t < 0.6 and rn._spin == sp and rn.ring_motion_level() == 1, rn.intro_t)
	rn.advance(0.4)
	check("motion_simple_intro_done", rn.intro_t == 1.0)
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	rn.play_intro("fade")
	rn.advance(0.15)
	check("motion_full_fade_half", rn.intro_alpha() > 0.4 and rn.intro_alpha() < 0.6 and rn._spin > sp, rn.intro_alpha())
	rn.play_intro("fade", {"style": {}, "art": {}, "motion": {}})
	check("motion_fade_ghost_kept", not rn.fade_from.is_empty())
	rn.advance(0.4)
	check("motion_fade_ghost_cleared", rn.fade_from.is_empty() and rn.intro_t == 1.0)
	rn.play_intro("fade", {"style": {}})
	rn.cancel_intro()
	check("motion_cancel_intro", rn.intro_kind == "" and rn.intro_t == 1.0 and rn.fade_from.is_empty() and rn.intro_alpha() == 1.0)
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	rn.play_intro("fade", {"style": {}})
	check("motion_off_no_ghost", rn.fade_from.is_empty())
	rn.play_intro("burn")
	check("motion_off_one_frame", rn.intro_t == 1.0 and rn.ring_motion_level() == 0)
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	XConfig.set_flag("codexScreenFx", false)
	rn.play_intro("burn")
	check("motion_fx_off_one_frame", rn.intro_t == 1.0 and rn.ring_motion_level() == 0)
	XConfig.set_flag("codexScreenFx", true)
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	rn.free()


# ---- T034 连线稳态缓存 ----

func _link_cache() -> void:
	var rn := XSkinRingNav.new()
	rn.size = Vector2(800, 600)
	rn.items = [{"name": "甲"}, {"name": "乙"}, {"name": "丙"}]
	rn.style = {"link_style": 2}
	rn.links = [[Vector2(0, -100), Vector2(80, -60)]]
	rn.link_items = [[1]]
	rn.links_elbowed = true
	var base := rn.link_rebuilds
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var c := rn.center()
	rn.link_data(c, rn.links[0], 0, 1, XSkinRingNav.LINK_STYLES[2], false, 0)
	check("link_cache_first_builds", rn.link_rebuilds == base + 1, rn.link_rebuilds)
	for k in 30:   # 稳态（呼吸只动 _spin）：不重建
		rn._spin += 0.016
		rn.link_data(c, rn.links[0], 0, 1, XSkinRingNav.LINK_STYLES[2], false, 0)
	check("link_cache_steady_no_rebuild", rn.link_rebuilds == base + 1, rn.link_rebuilds)
	rn.link_data(c, rn.links[0], 0, 1, XSkinRingNav.LINK_STYLES[2], true, 0)
	check("link_cache_hot_rebuilds", rn.link_rebuilds == base + 2)
	rn.link_data(c, rn.links[0], 0, 1, XSkinRingNav.LINK_STYLES[3], true, 0)
	check("link_cache_style_rebuilds", rn.link_rebuilds == base + 3)
	rn.link_data(c + Vector2(5, 0), rn.links[0], 0, 1, XSkinRingNav.LINK_STYLES[3], true, 0)
	check("link_cache_center_rebuilds", rn.link_rebuilds == base + 4)
	rn.orb_radius += 2.0
	rn.link_data(c + Vector2(5, 0), rn.links[0], 0, 1, XSkinRingNav.LINK_STYLES[3], true, 0)
	check("link_cache_radius_rebuilds", rn.link_rebuilds == base + 5)
	# 3 点路径（C 摆法）：link_curve 切换必须重建；path／缩放变更重建
	var p3: Array = [Vector2(0, -100), Vector2(40, -90), Vector2(80, -60)]
	var s3: Dictionary = XSkinRingNav.LINK_STYLES[2]
	rn.style = {"link_style": 2, "link_curve": false}
	var d1 := rn.link_data(c, p3, 0, 1, s3, false, 5)
	var n1 := rn.link_rebuilds
	rn.style = {"link_style": 2, "link_curve": true}
	var d2 := rn.link_data(c, p3, 0, 1, s3, false, 5)
	check("link_cache_curve_toggle_rebuilds", rn.link_rebuilds == n1 + 1 and d1.abs != d2.abs, rn.link_rebuilds)
	rn.link_data(c, p3, 0, 1, s3, false, 5)
	check("link_cache_curve_same_hits", rn.link_rebuilds == n1 + 1)
	rn.link_data(c, [Vector2(0, -100), Vector2(40, -90), Vector2(80, -61)], 0, 1, s3, false, 5)
	check("link_cache_path_rebuilds", rn.link_rebuilds == n1 + 2)
	XUiSkin.motion_override = XUiSkin.Motion.SIMPLE   # 非 OFF 才读 _scales
	rn._scales[0] = 1.2
	rn.link_data(c, [Vector2(0, -100), Vector2(40, -90), Vector2(80, -61)], 0, 1, s3, false, 5)
	check("link_cache_sr_rebuilds", rn.link_rebuilds == n1 + 3 or not XSkinSelScale.ENABLED, rn.link_rebuilds)
	rn._scales[1] = 1.3
	rn.link_data(c, [Vector2(0, -100), Vector2(40, -90), Vector2(80, -61)], 0, 1, s3, false, 5)
	check("link_cache_ss_rebuilds", rn.link_rebuilds == n1 + 4 or not XSkinSelScale.ENABLED, rn.link_rebuilds)
	rn.style = {"link_style": 2}
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	rn.free()
	# 真实 _draw＋Motion.FULL 呼吸：稳态不重建
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	var live := XSkinRingNav.new()
	live.size = Vector2(800, 600)
	live.items = [{"name": "甲"}, {"name": "乙"}]
	live.style = {"link_style": 2}
	live.links = [p3]
	live.link_items = [[1]]
	live.links_elbowed = true
	add_child(live)
	await frames(3)
	var r0 := live.link_rebuilds
	var sp0 := live._spin
	for i in 20:
		live.advance(0.016)
		await frames(1)
	check("link_cache_live_draw_built", r0 >= 1 and live.ring_draws >= 0, r0)
	check("link_cache_live_breath_no_rebuild", live.link_rebuilds == r0 and live._spin > sp0 or not XUiSkin.breathing(), [r0, live.link_rebuilds, live._spin, sp0])
	live.queue_free()
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	rn = XSkinRingNav.new()
	rn.size = Vector2(800, 600)
	rn.items = [{"name": "甲"}, {"name": "乙"}, {"name": "丙"}]
	c = rn.center()
	# 帧耗时对照（13 条枝 × 200 帧，微秒/帧）：改前＝每帧重建（清缓存）；改后＝命中缓存
	var paths := []
	var its := []
	for k in 13:
		paths.append([Vector2(0, -100), Vector2(80, -60 + k)])
		its.append([k])
	rn.links = paths
	rn.link_items = its
	var st: Dictionary = XSkinRingNav.LINK_STYLES[4]
	var t0 := Time.get_ticks_usec()
	for f in 200:
		for k in 13:
			rn._link_cache.erase(k)
			rn.link_data(c, paths[k], 0, 1, st, false, k)
	var rebuild_us := (Time.get_ticks_usec() - t0) / 200.0
	t0 = Time.get_ticks_usec()
	for f in 200:
		for k in 13:
			rn.link_data(c, paths[k], 0, 1, st, false, k)
	var hit_us := (Time.get_ticks_usec() - t0) / 200.0
	print("LINK_CACHE_US（13 条 2 点枝、rebuild 档的 erase 计入）rebuild=%.1f hit=%.1f" % [rebuild_us, hit_us])
	rn.free()


# ---- 设置项 ----

func _settings() -> void:
	var p := XConfig.path_override
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	XConfig._loaded_path = "<unloaded>"
	check("setting_default_on_no_file", XConfig.flag("codexRingStyle"))
	for pair in [[{"bgmVolume": 40}, true], [{"codexRingStyle": false}, false], [{"codexRingStyle": "abc"}, true], [{"codexRingStyle": 0}, true]]:
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_string(JSON.stringify(pair[0]))
		f.close()
		XConfig._loaded_path = "<unloaded>"
		check("setting_load_" + JSON.stringify(pair[0]), XConfig.flag("codexRingStyle") == pair[1], XConfig.flag("codexRingStyle"))
	XConfig.set_flag("codexRingStyle", true)
	check("setting_saved", XConfig.flag("codexRingStyle"))
	_state("war")
	var opt := XOptionsScene.new()
	opt._build_list()
	var syms: Array = opt._list.map(func(o): return str(o[1]))
	check("setting_row_after_motion", syms.has("codexRingStyle") and syms.find("codexRingStyle") == syms.find("codexUiMotion") + 1, syms)
	check("setting_row_onoff", opt.status_text(syms.find("codexRingStyle")) == "ON", opt.status_text(syms.find("codexRingStyle")))
	XUiSkin.FORCE = false
	var keep := XState.current
	XState.current = XState.new_game(3, 1, [8, 9, 10])   # 西游存档：新皮肤不可选，这一行不列
	opt._build_list()
	check("setting_row_hidden_xiyou", not opt._list.any(func(o): return str(o[1]) == "codexRingStyle"))
	XState.current = keep
	XUiSkin.FORCE = true
	opt.free()


# ---- 截图（带窗口） ----

func _loadout(a: XActor, kind: String) -> void:
	_clear(a)
	var wk := str((XTianqiQiyinGear.weapons_of_seal("hei")[0] as Dictionary).key)
	match kind:
		"hei":
			for k in 5:
				a.equips[ARMOR[k]] = _set_piece("hei")
			a.equips[ARMOR[5]] = _set_piece("mo")
			a.equips[0] = _gear({"kind": "weapon", "seal": "hei", "key": wk, "true_seal": false})
		"mo":
			for k in 5:
				a.equips[ARMOR[k]] = _set_piece("mo")
		"death":
			a.equips[ART] = XTianqiRewards.make_item("relic", "death", 1, false)
			for k in 3:
				a.equips[ARMOR[k]] = _set_piece("hong")
		"death_half":
			a.equips[ART] = XTianqiRewards.make_item("relic", "death", 1, true)
		"glint":
			a.equips[NECK] = XTianqiRewards.make_item("seal", "war", 3)
		"tiers":   # D108／D109：0 号未刻印专属武器（斜角＋特效）、1 号神话武器（品质色淡框）
			a.equips[0] = _gear({}, {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "note": "<req_actors: 1>"})
			a.equips[1] = _gear({}, {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "meta": {"quality": "14"}})
		"hong":
			for k in 5:
				a.equips[ARMOR[k]] = _set_piece("hong")
		"xun":
			for k in 5:
				a.equips[ARMOR[k]] = _set_piece("xun")


func _shot_page(kind: String, sz: Array, touch: bool, downs: int) -> XEquipScene:
	get_window().size = sz[0]
	XUiSkin.touch_override = 1 if touch else 0
	XFontScale.set_value("global", 130 if touch else 100)
	await frames(4)
	var page := await _build_equip()
	_loadout(page.actor(), kind)
	await _bump(page)
	for k in downs:
		page._unhandled_input(_key("ui_down"))
	await frames(4)
	return page


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for sz in SIZES:
		var touch: bool = sz[1] == "20x9"
		for kind in ["hei", "mo", "death", "death_half", "glint", "hong", "xun"]:
			if sz[1] != "16x9" and kind in ["hong", "xun"]:
				continue
			var page := await _shot_page(kind, sz, touch, 0)
			var img := await _grab()
			var name := "ring_%s_%s%s" % [kind, sz[1], "_触屏130" if touch else ""]
			check("shot_" + name, img.save_png(out_dir.path_join(name + ".png")) == OK)
			if sz[1] == "16x9":
				await _red_and_contrast(page, img, kind)
			page.queue_free()
			await frames(3)
	# 脱下一件、淡出到一半（0.15 秒）：旧黑印环与新默认环叠着，各约半透明
	var pg := await _shot_page("hei", SIZES[0], false, 0)
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	pg.actor().equips[ARMOR[4]] = {}
	await _bump(pg)
	pg.skin.ring.intro_t = 0.0
	pg.skin.ring.advance(0.15)
	pg.skin.ring.queue_redraw()
	pg.skin.ring_top.queue_redraw()
	var fimg := await _grab()
	check("shot_fade_half", fimg.save_png(out_dir.path_join("ring_脱下淡出一半_16x9.png")) == OK and pg.skin.ring.intro_alpha() > 0.4)
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	pg.queue_free()
	await frames(3)
	XUiSkin.touch_override = 0
	XFontScale.set_value("global", 100)
	get_window().size = SIZES[0][0]
	await frames(4)


## 正红：同一页、同一选中，环纹开的截图里环区新增的正红像素（默认环本来就有的红框、光弧不算）＝ 0；
## 字看得清：栏位名框里，名字隐去后的底色取 90 分位亮度，选中 ≥ 7、其余 ≥ 4.5（红印、殉印法阵各测一次）
func _red_and_contrast(page: XEquipScene, styled: Image, kind: String) -> void:
	var ring: XSkinRingNav = page.skin.ring
	var gr := ring.get_global_rect()
	XTianqiRingStyle.ENABLED = false
	await _bump(page)
	var plain := await _grab()
	XTianqiRingStyle.ENABLED = true
	await _bump(page)
	# 排除选中项红框（补画的那圈和原来那圈叠在一起，抗锯齿边会多几个像素过门）：选中球心 ±（r−4～r+4）的圆环
	var sp := gr.position + ring.item_pos(ring.index)
	var sr := ring.orb_radius * ring.item_scale(ring.index)
	var added := []
	for y in range(int(gr.position.y), int(gr.end.y)):
		for x in range(int(gr.position.x), int(gr.end.x)):
			if _red(styled.get_pixel(x, y)) and not _red(plain.get_pixel(x, y)):
				if absf(Vector2(x + 0.5, y + 0.5).distance_to(sp) - sr) <= 4.0:
					continue
				if Vector2(x + 0.5, y + 0.5).distance_to(gr.position + ring.center()) <= 33.0:   # 头像本身（有环心框时缩到 33，角色立绘里的红眼睛不算环纹）
					continue
				added.append(Vector2i(x, y))
	check("red_added_zero_" + kind, added.is_empty(), [added.size(), added.slice(0, 6)])
	# 底色：名字不画再截一张
	var bg := await _grab_hidden(page)
	var worst := []
	for i in ring.items.size():
		var lay := ring.label_layout(i)
		var rc: Rect2 = lay.rect
		rc.position += gr.position
		var lum := []
		for y in range(int(rc.position.y), int(rc.end.y)):
			for x in range(int(rc.position.x), int(rc.end.x)):
				lum.append(_lum(bg.get_pixel(x, y)))
		if lum.is_empty():
			continue
		lum.sort()
		var l90: float = lum[int(lum.size() * 0.9)]
		var txt := Color.WHITE if i == ring.index else XSkinArt.bg_text_2()
		var cr := (_lum(txt) + 0.05) / (l90 + 0.05)
		if cr < (7.0 if i == ring.index else 4.5):
			worst.append([i, snappedf(cr, 0.01)])
	check("contrast_" + kind, worst.is_empty(), worst)


func _grab_hidden(page: XEquipScene) -> Image:
	var ring: XSkinRingNav = page.skin.ring
	ring.hide_labels = true
	ring.queue_redraw()
	await frames(2)
	var img := await _grab()
	ring.hide_labels = false
	ring.queue_redraw()
	await frames(2)
	return img


static func _red(c: Color) -> bool:
	return c.r8 >= XTianqiRingStyle.RED_R and c.g8 <= XTianqiRingStyle.RED_G and c.b8 <= XTianqiRingStyle.RED_B


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)


## 逐像素对照用：ENABLED 关、16:9、穿黑印 5 件＋毕业武器＋死亡遗物，停在第 0 栏，存一张
## 球框两档的特效候选截图：20:9 触屏 130％，微光扫过、呼吸亮度各一张（定在动画里一个看得清的相位），再加特效关、开关关各一张对照
func _orb_shots_only() -> void:
	DirAccess.make_dir_recursive_absolute(orb_shots)
	var R := XTianqiRingStyle
	var sz: Array = SIZES[2]
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	var cases := [["sweep", "sweep", 0.9], ["breath", "breath", 1.0], ["无特效", "", 0.0]]
	for c in cases:
		R.ORB_FX = c[1]
		var page := await _shot_page("tiers", sz, true, 4)
		page.skin.ring._spin = c[2]
		page.skin.ring.queue_redraw()
		page.skin.ring_top.queue_redraw()
		var img := await _grab()
		check("orb_shot_" + c[0], img.save_png(orb_shots.path_join("球框两档_%s_20x9_触屏130.png" % c[0])) == OK)
		page.queue_free()
		await frames(3)
	R.ORB_FX = "sweep"
	R.ORB_TIERS = false
	var pg := await _shot_page("tiers", sz, true, 4)
	check("orb_shot_off", (await _grab()).save_png(orb_shots.path_join("球框两档_开关关_20x9_触屏130.png")) == OK)
	R.ORB_TIERS = true
	pg.queue_free()
	await frames(3)
	XUiSkin.motion_override = XUiSkin.Motion.OFF


## T047 四档特效截图：每档 16:9（键鼠 100％）、20:9（触屏 130％）各一张＋环区放大，另加 20:9 的 13 栏混合一张；动效全部、定相位
func _fx_loadout(a: XActor, kind: String, keys: Array) -> void:
	_clear(a)
	var wk := str((XTianqiQiyinGear.weapons_of_seal("hei")[0] as Dictionary).key)
	var wb := str((XTianqiQiyinGear.weapons_of_seal("bai")[0] as Dictionary).key)
	var excl := {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "note": "<req_actors: 1>"}
	var myth := {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "meta": {"quality": "14"}}
	match kind:
		"flame":
			a.equips[0] = _gear({"kind": "engrave", "key": wb}, excl)
			a.equips[1] = _gear({}, {"kind": "weapon", "wtypeId": 1, "etypeId": 1, "alien": {"uid": "alien-shot", "origin": "boss", "affix": "inversebone", "pool": ["inversebone"], "config": {}, "plainName": "测试件", "lastName": "", "tq": {"line": "war", "level": "zhongyan"}}})
		"seal7":
			a.equips[0] = _gear({"kind": "weapon", "seal": "hei", "key": wk, "true_seal": false})
			a.equips[1] = _gear({"kind": "weapon", "seal": "bai", "key": wb, "true_seal": false})
		"stars":
			a.equips[0] = _gear({}, excl)
			a.equips[ARMOR[2]] = _gear({}, {"meta": {"quality": "9"}})
			a.equips[ART] = _gear({}, {"etypeId": 17, "note": "<KyoUnique: 测试>"})
		"glint":
			a.equips[0] = _gear({}, myth)
			a.equips[1] = _gear({}, myth)
		"mix":   # 13 栏都有东西：0 灵焰、1 神话微光、其余一半双星（传家宝／独特）一半普通件
			a.equips[0] = _gear({"kind": "engrave", "key": wb}, excl)
			a.equips[1] = _gear({}, myth)
			var n := 0
			for k in keys:
				if int(k) <= 1 or int(k) >= a.equips.size():
					continue
				a.equips[int(k)] = _gear({}, {"meta": {"quality": "9"}} if n % 2 == 0 else {"note": "<KyoUnique: 测试>"} if n % 4 == 1 else {"meta": {"quality": "6"}})
				n += 1


func _fx_shots_only() -> void:
	DirAccess.make_dir_recursive_absolute(fx_shots)
	XTianqiRingStyle.ORB_FX = "tiers"
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	var names := {"flame": "灵焰外溢", "seal7": "七印封缄", "stars": "双星巡轨", "glint": "微光扫框", "mix": "13栏混合"}
	for kind in ["flame", "seal7", "stars", "glint", "mix"]:
		for sz in [SIZES[0], SIZES[2]]:
			if kind == "mix" and sz[1] != "20x9":
				continue
			var touch: bool = sz[1] == "20x9"
			get_window().size = sz[0]
			XUiSkin.touch_override = 1 if touch else 0
			XFontScale.set_value("global", 130 if touch else 100)
			await frames(4)
			var page := await _build_equip()
			var keys := []
			for it in page.skin.ring.items:
				keys.append(int(it.get("key", -1)))
			_fx_loadout(page.actor(), kind, keys)
			await _bump(page)
			for k in 4:
				page._unhandled_input(_key("ui_down"))
			await frames(4)
			page.skin.ring._spin = 0.25
			page.skin.ring.queue_redraw()
			var img := await _grab()
			var tag := "%s_%s%s" % [names[kind], sz[1], "_触屏130" if touch else ""]
			check("fx_shot_" + tag, img.save_png(fx_shots.path_join("球框四档_%s.png" % tag)) == OK)
			var ring: XSkinRingNav = page.skin.ring
			var c := ring.get_global_transform_with_canvas() * ring.center()
			var far := ring.radius
			for i in ring.items.size():
				far = maxf(far, (ring.item_pos(i) - ring.center()).length())
			var half := int(far + 60.0)
			var rc := Rect2i(Vector2i(c) - Vector2i(half, half), Vector2i(half * 2, half * 2)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			var crop := img.get_region(rc)
			crop.resize(rc.size.x * 2, rc.size.y * 2, Image.INTERPOLATE_NEAREST)
			check("fx_shot_zoom_" + tag, crop.save_png(fx_shots.path_join("球框四档_%s_放大.png" % tag)) == OK)
			page.queue_free()
			await frames(3)
	XUiSkin.motion_override = XUiSkin.Motion.OFF


func _off_shot_only() -> void:
	get_window().size = SIZES[0][0]
	await frames(4)
	XTianqiRingStyle.ENABLED = false
	var page := await _build_equip()
	_loadout(page.actor(), "hei")
	page._cand_rev += 1
	page._refresh()
	await frames(6)
	var img := await _grab()
	check("off_shot_saved", img.save_png(off_shot) == OK)
	page.queue_free()
	await frames(3)


func _key(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e
