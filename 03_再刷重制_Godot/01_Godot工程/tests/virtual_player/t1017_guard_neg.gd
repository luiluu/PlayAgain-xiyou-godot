extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T1017：台子自检真拦得住——故意站错，一条条看 RF.check 点不点名。--case=hard 走真的 guard：要打出 REAL_FLOOR_ERROR 并且进程退出码非 0。
## 输出 NEG|例子|CAUGHT 或 MISSED|点名；NEG_DONE|missed=N


func _open(f: int, spoil: Callable) -> XBattleLogic:
	var s: XState = _build_state("C", "lianyu", {"field": [168, 102, 13, 120], "roles": ["输出", "坦克", "辅助", "辅助"], "helper": 6}, f, floor_level_cap(f), "war", 1017).state
	XState._become_current(s)
	spoil.call(s)
	seed(1017)
	var lg := XBattleLogic.new()
	RF.arm(s)
	if f == 34:
		XTianqiSummit.prepare_hongjun(s)
	lg.setup(int(XTianqiSummit.data().hongjun.troop) if f == 34 else int(XGuardianRework.TROOPS.get(f, 0)), s, XBattleRandom.create("1017"))
	return lg


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1017_neg_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	verbose = false
	var map0 := func(s: XState): s.map_id = 0
	if OS.get_cmdline_user_args().has("--case=hard"):
		var lg := _open(31, map0)
		RF.guard(lg, lg.state)
		print("NEG|hard|MISSED|拦不住")
		get_tree().quit(0)
		return
	var cases := {
		"对的站法不该点名": [31, func(_s): pass],
		"31 层图 0": [31, map0],
		"28 层站在 27 层的图": [28, func(s: XState): s.map_id = RF.map_of(27)],
		"11 层站在 10 层的图": [11, func(s: XState): s.map_id = RF.map_of(10)],
		"没调 RF.enter": [28, func(s: XState): s.flags.erase(RF.KEY)],
		"异化关着": [31, func(_s): XTianqiSegAlien.ENABLED = false],
		"发牌关着": [28, func(_s): XTianqiElements.DECK = false],
		"34 层发牌关着": [34, func(_s): XTianqiElements.DECK = false],
		"买的货没了": [28, func(s: XState): XTianqiMoney.money(s).erase("scale")],
		"图不存在": [28, func(s: XState): s.map_id = 9999],
		"没有线": [31, func(s: XState): s.flags.tianqi.line = ""],
		"对的 34 层": [34, func(_s): pass],
		"34 层只有一弱": [34, func(s: XState): XTianqiElements.fixed_deal(s, "hongjun").weak.pop_back()],
		"人比人的台子却带着货": [28, func(_s): RF.goods = false],
	}
	var missed := 0
	for k in cases:
		var on := XTianqiSegAlien.ENABLED
		var deck := XTianqiElements.DECK
		var lg := _open(int(cases[k][0]), cases[k][1])
		var bad: Array = RF.check(lg, lg.state)
		XTianqiSegAlien.ENABLED = on
		XTianqiElements.DECK = deck
		RF.goods = true
		var ok: bool = bad.is_empty() == str(k).begins_with("对的")
		missed += int(not ok)
		print("NEG|%s|%s|%s" % [k, "OK" if ok and bad.is_empty() else "CAUGHT" if ok else "MISSED", " | ".join(bad)])
	print("NEG_DONE|missed=%d" % missed)
	get_tree().quit(int(missed > 0))
