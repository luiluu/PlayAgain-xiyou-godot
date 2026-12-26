extends Node
## 【cc·T946·未经审查】状态六维加减的统一尺子（abs_rescale.json base.shuxing_rule、XTianqiBase.TUNE_T946）：
## 全库单项不超上限（登记过的例外除外）、同一个原数在六项上一样重、叠加下限、卡面和结算同一个数、关开关退回旧数、西游档不变。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
## 例外只有这些；要加先在 天启篇期四填表生成.py 的 SHUXING_EXEMPT 登记理由，再改这里
const EXEMPT := [1471]
const NOTE_PCT := [1079, 1080, 1086, 1664, 2719]
var passed := 0
var total := 0


func _check(n: String, ok: bool, got = "") -> void:
	total += 1
	passed += 1 if ok else 0
	if not ok:
		print("✗ ", n, " ", str(got).left(700))


func _ready() -> void:
	_run.call_deferred()


func _tune(on: bool, b: XBattler = null) -> void:
	XTianqiBase.TUNE_T946 = on
	if b != null:
		b.param_mark_dirty()
		b.param_refresh()


func _run() -> void:
	var kit := Kit.new("tianqi_shuxing_rule")
	_west()
	_tune(true)
	var s := Kit.new_game()
	s.map_id = 4
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	a.change_level(81)
	_library()
	_floor(a, "我方")
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000946"))
	_floor(lg.enemies.filter(func(x): return not x.hidden)[0], "敌方")
	_riff(lg.enemies.filter(func(x): return not x.hidden)[0])
	lg.end_battle(1)
	_embrace(s, a)
	_tune(true)
	kit.teardown()
	print('TEST_RESULT={"passed":%d,"total":%d}' % [passed, total])
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _library() -> void:
	_tune(true)
	var rule := XTianqiBase.shuxing_rule()
	_check("尺子在表里", rule.get("ref") == 1854.0 and rule.get("cap") == 40.0 and rule.get("min") == 5.0 and rule.get("keep") == 40.0, rule)
	var over := []
	var low := []
	var uneven := []
	var calc := []
	var tip := []
	var by := {}
	var n := 0
	var food := _food()
	for st in XDB.table("States"):
		if not st is Dictionary:
			continue
		var id := int(st.id)
		var rec: Dictionary = XDB.rec("States", id)
		var v := XPower.state_params(rec)
		var e := XTianqiBase.abs_entry("state_shuxing", id)
		if str(e.get("new", {}).get("mode", "")) == "raw":
			continue
		for i in range(2, 8):
			if float(v[i]) == 0.0:
				continue
			n += 1
			var p := XTianqiBase.shuxing_pct(id, i, float(v[i]))
			if id in EXEMPT or id in NOTE_PCT:
				continue
			if absf(p) > float(rule.cap):
				over.append([id, i, p])
			if absf(p) < (1.0 if food.has(id) else float(rule.min)) or signf(p) != signf(float(v[i])):
				low.append([id, i, p])
			if p != XTianqiBase.shuxing_calc(i, float(v[i]), not food.has(id)):
				calc.append([id, i, p])
			if food.has(id):
				continue
			if by.get(int(v[i]), p) != p:
				uneven.append([id, i, v[i], p])
			by[int(v[i])] = p
			if not XTianqiStateTip.effect_text(rec).contains("%d%%" % int(absf(p))) and id in [768, 769, 776, 789, 790]:
				tip.append([id, i, p, XTianqiStateTip.effect_text(rec)])
	_check("全库扫到的格数够多", n > 700, n)
	_check("全库单项不超上限（要例外先登记）", over.is_empty(), over)
	_check("全库不到下限的抬起来、正负号不变", low.is_empty(), low)
	_check("表里的数和尺子现算一致", calc.is_empty(), calc)
	_check("同一个原数在六项上一样重", uneven.is_empty(), uneven)
	_check("状态说明写的是结算的数", tip.is_empty(), tip)
	var ex := []
	var np := []
	for e in XTianqiBase.abs_data().entries:
		if e.kind == "state_shuxing" and e.new.has("exempt"):
			ex.append(int(e.id))
		if e.kind == "state_shuxing" and e.new.has("note_pct"):
			np.append(int(e.id))
	_check("例外名单没多没少", ex == EXEMPT and np == NOTE_PCT, [ex, np])
	# 食物、果汁、合剂不抬 5%：名单＝道具挂的、持续 100 回合以上的；全叠上双攻加的和 T228 时一样多
	var marked := []
	var up := [0.0, 0.0]
	for e in XTianqiBase.abs_data().entries:
		if e.kind == "state_shuxing" and e.new.get("food", false):
			marked.append(int(e.id))
	for id in marked:
		var raw := float(XPower.state_params(XDB.rec("States", id))[4])
		up[1] += XTianqiBase.shuxing_pct(id, 4, raw)
		_tune(false)
		up[0] += XTianqiBase.shuxing_pct(id, 4, raw)
		_tune(true)
	_check("食物类名单没多没少", marked == food.keys() and marked.size() == 33, [marked, food.keys()])
	_check("食物类全叠魔攻没变多", up[0] == up[1] and up[1] > 0.0, up)
	_check("食物类·西瓜 +1%、战斗里挂的同样小照旧 5%", XTianqiBase.shuxing_pct(655, 2, 20.0) == 1.0 and XTianqiBase.shuxing_pct(13, 3, -20.0) == -5.0, [XTianqiBase.shuxing_pct(655, 2, 20.0), XTianqiBase.shuxing_pct(13, 3, -20.0)])
	# 原数 → 百分比，定死几格
	for r in [[50, 5], [100, 5], [150, 8], [250, 13], [500, 27], [1000, 35], [1500, 40], [20000, 40]]:
		_check("尺子 %d" % r[0], range(2, 8).all(func(i): return XTianqiBase.shuxing_calc(i, float(-r[0])) == float(-r[1])), XTianqiBase.shuxing_calc(3, float(-r[0])))
	# 关掉退回旧数
	for r in [[769, 3, -500, -91, -27], [769, 5, -500, -94, -27], [776, 6, -1000, -121, -35], [768, 3, -250, -45, -13], [698, 2, -1000, -54, -35], [1471, 6, 10000, 1214, 1214], [1664, 3, -30, -30, -30], [155, 0, 30000, 278, 278]]:
		_tune(false)
		var off := XTianqiBase.shuxing_pct(r[0], r[1], float(r[2]))
		_tune(true)
		_check("关开关退回 %d/%d" % [r[0], r[1]], off == float(r[3]) and XTianqiBase.shuxing_pct(r[0], r[1], float(r[2])) == float(r[4]), [off, XTianqiBase.shuxing_pct(r[0], r[1], float(r[2]))])


## 道具用了挂上、持续 100 回合以上、六维有加减的状态（同 天启篇期四填表生成.py shuxing_food），按编号排
func _food() -> Dictionary:
	var ids := []
	for it in XDB.table("Items"):
		for e in it.get("effects", []) if it is Dictionary else []:
			var id := int(e.dataId)
			if int(e.code) == 21 and id > 0 and not ids.has(id) and int(XDB.rec("States", id).get("maxTurns", 0)) >= 100 \
					and XPower.state_params(XDB.rec("States", id)).slice(2).any(func(x): return float(x) != 0.0):
				ids.append(id)
	ids.sort()
	var out := {}
	for id in ids:
		out[id] = true
	return out


## 129 号即兴碎拨：照设计稿只减敌人造成的伤害 10%，不再减双攻
func _riff(e: XBattler) -> void:
	var base := range(8).map(func(i): return e.param(i))
	e.add_state(1157)
	e.param_mark_dirty()
	_check("即兴碎拨挂上了", e.state_ids.has(1157))
	_check("即兴碎拨不减双攻", range(8).map(func(i): return e.param(i)) == base, [base, e.param(2), e.param(4)])
	_check("即兴碎拨只留伤害 −10%", str(XDB.rec("States", 1157).note).contains("<passiveHarmRi:-10>") and not str(XDB.rec("States", 1157).note).contains("ShuXing"), XDB.rec("States", 1157).note)
	e.remove_state(1157)
	e.param_mark_dirty()


## 叠加：四个大减（150 诅咒、329 苍灭、769 斩魄、776 魔拥）一起挂，双抗、敏捷停在原值 40%，攻不管；关掉就穿到底
func _floor(b: XBattler, who: String) -> void:
	_tune(true, b)
	var base := range(8).map(func(i): return b.param(i))
	for id in [150, 329, 769, 776]:
		b.add_state(id)
	b.param_mark_dirty()
	_check(who + " 四个都挂上", [150, 329, 769, 776].all(func(x): return b.state_ids.has(x)), b.state_ids)
	for i in [3, 5, 6]:
		var want := float(base[i]) * 0.4
		_check("%s 叠加下限 %d" % [who, i], float(base[i]) > 0.0 and absf(b.param(i) - want) <= maxf(2.0, want * 0.01), [base[i], b.param(i)])
	_check(who + " 攻不受下限管", absf(b.param(2) - float(base[2]) * 0.46) <= maxf(2.0, float(base[2]) * 0.01), [base[2], b.param(2)])
	_tune(false, b)
	_check(who + " 关掉没有下限", b.param(3) == 0.0 and b.param(6) == 0.0 and XTianqiResist.resist_of(b, 3) < 0.0, [b.param(3), b.param(6)])
	_tune(true, b)
	_check(who + " 开着抗性不会变负", XTianqiResist.resist_of(b, 3) > 0.0 and XTianqiResist.resist_of(b, 5) > 0.0)
	for id in [150, 329, 769, 776]:
		b.remove_state(id)
	b.param_mark_dirty()
	_check(who + " 摘掉回原样", range(8).map(func(i): return b.param(i)) == base)
	# 别的来源已经压到 40% 以下：这类状态不再往下加；只压到 50% 的，再加到 40% 为止；增益不受影响
	_check("下限·已在下面", XTianqiBase.shuxing_floor(3, -270.0, 300.0, 1000.0) == 0.0)
	_check("下限·加到为止", XTianqiBase.shuxing_floor(3, -270.0, 500.0, 1000.0) == -100.0)
	_check("下限·比率抬高过的按抬高后算", XTianqiBase.shuxing_floor(3, -1900.0, 2000.0, 1000.0) == -1200.0)
	_check("下限·增益、攻不管", XTianqiBase.shuxing_floor(3, 270.0, 300.0, 1000.0) == 270.0 and XTianqiBase.shuxing_floor(2, -900.0, 1000.0, 1000.0) == -900.0)


## 魔魂之拥：开场敌我全体都挂魔拥
func _embrace(s: XState, a: XActor) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	a.equips[0] = XGear.template("weapon", 1847)
	a.param_mark_dirty()
	a.refresh_passive()
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000946"))
	lg._battle_start_states()
	_check("魔拥敌我全体", lg.actors.all(func(x): return x.state_ids.has(776)) and lg.alive(lg.enemies).all(func(x): return x.state_ids.has(776)))
	lg.end_battle(1)


func _west() -> void:
	for k in [1842, 1847, 1852]:
		var runs := []
		for on in [false, false, true]:
			runs.append(_west_fight(on, k))
		for q in runs[0].size():
			if runs[0][q] != runs[1][q] or runs[0][q] != runs[2][q]:
				print("DBG ", k, " ", q, "\n", runs[0][q], "\n", runs[1][q], "\n", runs[2][q])
				break
		_check("西游档对照本身没有随机 %d" % k, runs[0] == runs[1] and runs[0].size() >= 18, runs[0].size())
		_check("西游档同种子对照 %d" % k, runs[0] == runs[2], [runs[0].size(), runs[2].size()])


func _west_fight(on: bool, weapon: int) -> Array:
	var s := XState.new_game(3, 8, [9])
	XState.current = s
	XTextFix.sync_mode()
	_tune(on)
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	a.change_level(80)
	a.equips[0] = XGear.template("weapon", weapon)
	a.param_mark_dirty()
	a.refresh_passive()
	var out := []
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000946"))
	lg._battle_start_states()
	for id in [150, 698]:  # 正常能读到标签的两个，敌我各挂一个
		a.add_state(id)
		lg.enemies[0].add_state(id)
	for i in 6:
		if a.is_alive() and not lg.alive(lg.enemies).is_empty():
			lg.act(a, a.attack_skill(), lg.alive(lg.enemies)[0])
		for e in lg.alive(lg.enemies):
			if a.is_alive():
				lg.act(e, e.attack_skill() if e.has_method("attack_skill") else XDB.rec("Skills", 1), a)
		lg.end_turn()
		for b in lg.actors + lg.enemies:
			out.append([b.hp, b.state_ids.duplicate(), range(8).map(func(x): return b.param(x))])
	lg.end_battle(1)
	return out
