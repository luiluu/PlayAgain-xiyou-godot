extends Node
## T711 西游档 142 天海麒麟星对狂刀定锚（Kyo 12-05 D309 小改）专项：
## 三誓人剑／地剑／天剑公式与卡面「基础伤害」行换成整数定锚系数（魔攻 14/24/43、除魔值 96/1000），
## 单招伤害约为改前 0.96 倍；开关 XQilinxing.ANCHOR_T711 关回 T702 原系数；天启篇、共享原表零改动；original_data 一并关。
## Boss 实战倍数量数不在这里跑（慢），见 tests/virtual_player/t711_qilin_bench.gd 与交付单。

var passed := 0
var total := 0
const IDS := [10098, 10099, 10100]


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail).left(400))


func _ready() -> void:
	_run.call_deferred()


func _xiyou(lv := 50) -> XState:
	var s := XState.new_game_blank()
	s.random_master = XRandomStream.hex64(20261205)
	s.actor_max_level = 99
	s.set_switch(2494, true)
	s.set_variable(20, 19)
	s.set_variable(1540, 290)
	XState.current = s
	s.add_actor(142)
	for i in 5:
		s.set_battle_slot(i, 142 if i == 0 else 0)
	var a := s.actor(142)
	a.change_level(lv)
	a.param_mark_dirty()
	a.refresh_passive()
	for sid in a.skill_ids:
		a.mastery_levels[sid] = 24
	a.recover_all()
	return s


func _card_line(id: int) -> String:
	for line in str(XDB.rec("Skills", id).get("note", "")).split("\n"):
		if line.contains("基础伤害："):
			return line
	return ""


func _preview(s: XState, id: int) -> float:
	var logic := XBattleLogic.new()
	logic.setup(333, s, XBattleRandom.create(str(s.random_master)))
	var v := XDamage.preview_hit(XDB.rec("Skills", id), logic.actors[0], logic.enemies[0], {"vars": logic.vars()})
	logic.end_battle(0)
	return v


func _run() -> void:
	var was_en := XQilinxing.ENABLED
	var was_bf := XQilinxing.GAP_BACKFILL
	var was_an := XQilinxing.ANCHOR_T711
	var was_ai := XSmartAI.FIX_IMPORTED_AI_BALANCE
	XQilinxing.ENABLED = true
	XQilinxing.ANCHOR_T711 = true
	XQilinxing.clear_cache()

	# 1. 系数全整数（附则 E）
	check("int_coefficients", IDS.all(func(id): return typeof(XQilinxing.ANCHOR_MAT[id]) == TYPE_INT) and typeof(XQilinxing.ANCHOR_DEMON_PERMILLE) == TYPE_INT,
		[XQilinxing.ANCHOR_MAT, XQilinxing.ANCHOR_DEMON_PERMILLE])
	check("coefficients_values", XQilinxing.ANCHOR_MAT == {10098: 14, 10099: 24, 10100: 43} and XQilinxing.ANCHOR_DEMON_PERMILLE == 96)

	# 2. 西游档：公式与卡面
	var s := _xiyou()
	for id in IDS:
		var f := str(XDB.rec("Skills", id).damage.formula)
		check("formula_%d" % id, f == XQilinxing.anchor_formula(id) and f.contains("a.mat*%d+" % int(XQilinxing.ANCHOR_MAT[id])) and f.contains("v[1540]*96/1000") and not f.contains("0.1"), f)
		var gd := str(XDB.rec("Skills", id).damage.formulaGd)
		check("formula_gd_%d" % id, gd.contains("a.skillMasteryLevel(%d)" % id) and gd.contains("v[1540]*96/1000") and not gd.contains("user."), gd)
		var line := _card_line(id)
		check("card_%d" % id, line.contains(XQilinxing.anchor_card_line(id)) and not line.contains("0.1") and line.ends_with("align=0>"), line)
		check("raw_table_%d_untouched" % id, str(XDB.table("Skills")[id].damage.formula).contains("(v[1540]*0.1)"))
	# T702 序列补丁仍在（机制不动）
	check("t702_seq_kept", str(XDB.rec("Skills", 10098).note).contains("if user.hasSkill(10111)"))

	# 3. 单招伤害约为改前 0.96 倍（同一存档、同一 Boss，预览不暴击）
	var on := {}
	for id in IDS:
		on[id] = _preview(s, id)
	XQilinxing.ANCHOR_T711 = false
	XQilinxing.clear_cache()
	var off := {}
	for id in IDS:
		off[id] = _preview(s, id)
		check("off_formula_%d" % id, str(XDB.rec("Skills", id).damage.formula) == str(XDB.table("Skills")[id].damage.formula))
		check("off_card_%d" % id, _card_line(id).contains("除魔值*0.1"), _card_line(id))
	for id in [10098, 10100]:  # 10099 火在 F19 被吸收（负值），只比两招
		var r := float(on[id]) / maxf(1.0, float(off[id]))
		check("ratio_%d" % id, float(off[id]) > 0.0 and r > 0.94 and r < 0.97, [on[id], off[id], r])
	XQilinxing.ANCHOR_T711 = true
	XQilinxing.clear_cache()

	# 4. 天启篇零影响
	var t := XState.new_game_blank(true)
	t.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION}
	XState.current = t
	XQilinxing.clear_cache()
	for id in IDS:
		check("tianqi_untouched_%d" % id, not str(XDB.rec("Skills", id).damage.formula).contains("96/1000"), str(XDB.rec("Skills", id).damage.formula))

	# 5. 原版参照关开关
	XQilinxing.original_data()
	check("original_data_turns_off", not XQilinxing.ANCHOR_T711)

	XQilinxing.ENABLED = was_en
	XQilinxing.GAP_BACKFILL = was_bf
	XQilinxing.ANCHOR_T711 = was_an
	XSmartAI.FIX_IMPORTED_AI_BALANCE = was_ai
	XQilinxing.clear_cache()
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
