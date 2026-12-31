extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T1017：台子自检真拦得住——故意站错，一条条看 RF.check 点不点名。--case=hard 走真的 guard：要打出 REAL_FLOOR_ERROR 并且进程退出码非 0。
## 输出 NEG|例子|CAUGHT 或 MISSED|点名；NEG_DONE|missed=N


var wrong_troop := false
const MOB := 1   # 随便一只小怪


func _open(f: int, spoil: Callable) -> XBattleLogic:
	var s: XState = _build_state("C", "lianyu", {"field": [168, 102, 13, 120], "roles": ["输出", "坦克", "辅助", "辅助"], "helper": 6}, f, floor_level_cap(f), "war", 1017).state
	XState._become_current(s)
	spoil.call(s)
	seed(1017)
	var lg := XBattleLogic.new()
	var troop := int(XTianqiSummit.data().hongjun.troop) if f == 34 else int(XGuardianRework.TROOPS.get(f, 0))
	RF.expect(f, "war")
	RF.arm(s, troop)
	if f == 34:
		XTianqiSummit.prepare_hongjun(s)
	lg.setup(int(XGuardianRework.TROOPS[27]) if wrong_troop else troop, s, XBattleRandom.create("1017"))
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
		# 小o 返修 1 核查的反例：开打前把存档改掉，台子要拿作业要的比，不许跟着变
		"34 层弱点写成 9999": [34, func(s: XState): XTianqiElements.fixed_deal(s, "hongjun").weak[0] = 9999],
		"34 层换成另一副合格的牌": [34, func(s: XState): var d: Dictionary = XTianqiElements.fixed_deal(s, "hongjun"); var w = d.weak; d.weak = d.resist; d.resist = w],
		"28 层的牌换成 27 层的": [28, func(s: XState): var d: Dictionary = XTianqiElements.ensure_deck(s); d["28"] = d["27"].duplicate(true)],
		"线改成死亡": [28, func(s: XState): s.flags.tianqi.line = "death"],
		"线连同记录一起改成死亡": [28, func(s: XState): s.flags.tianqi.line = "death"; s.flags[RF.KEY_LINE] = "death"],
		"打错敌群": [28, func(_s): wrong_troop = true],
		"进度多一层": [28, func(s: XState): s.set_variable(20, 29)],
		"毕业队冒充首次到层": [28, func(s: XState): s.set_variable(20, 36)],
		"等级超过这一层": [28, func(s: XState): s.battle_members()[0].change_level(75)],
	}
	var missed := 0
	for k in cases:
		var on := XTianqiSegAlien.ENABLED
		var deck := XTianqiElements.DECK
		var lg := _open(int(cases[k][0]), cases[k][1])
		var bad: Array = RF.check(lg, lg.state) + RF.level_bad(lg.state)
		RF._ask = {}
		wrong_troop = false
		XTianqiSegAlien.ENABLED = on
		XTianqiElements.DECK = deck
		RF.goods = true
		var ok: bool = bad.is_empty() == str(k).begins_with("对的")
		missed += int(not ok)
		print("NEG|%s|%s|%s" % [k, "OK" if ok and bad.is_empty() else "CAUGHT" if ok else "MISSED", " | ".join(bad)])
	missed += _ledger()
	print("NEG_DONE|missed=%d" % missed)
	get_tree().quit(int(missed > 0))


## 分账归类的反例：没飘字的掉血不许算即死，明确挂死亡状态的才算；连动两次只记一次被封；终战没轮到的记 cut
func _ledger() -> int:
	var bad := 0
	for sure in [false, true]:
		var lg := _open(28, func(_s): pass)
		var e: XEnemy = lg.enemies.filter(func(x): return not x.hidden)[0]
		e.hp = minf(14688000.0, e.mhp)
		var hp: int = int(e.hp)
		var sp = Split.new(lg)
		if sure:
			sp.killing(e, 1)
		e.hp = 0.0
		if not e.state_ids.has(1):
			e.state_ids.append(1)
		sp._take("e", [])
		var f: Dictionary = sp.done().foe
		var ok: bool = [f.i, f.e, f.q, f.bal] == ([hp, 0, 0, 0] if sure else [0, hp, hp, 0])
		bad += int(not ok)
		print("NEG|%s|%s|%s" % ["明确挂死亡状态" if sure else "回合末没飘字倒下", "CAUGHT" if ok else "MISSED", f])
	var lg := _open(28, func(_s): pass)
	lg.start_turn()
	var sp = Split.new(lg)
	sp.turn_started([])
	var u: XActor = lg.actors[0]
	sp._seal0[u] = -1   # 当成开战后又被封了一类招
	for i in 2:
		sp.before(u, [XDB.rec("Skills", 1), null])
	var seal: Dictionary = sp.done().seal
	var ok: bool = seal[str(u.actor_id)].mute == 1 and seal[str(u.actor_id)].turns == 1 and seal[str(lg.actors[1].actor_id)].cut == 1 and seal[str(lg.actors[1].actor_id)].stuck == 0
	print("NEG|多动只记一次被封、终战补收|%s|%s" % ["CAUGHT" if ok else "MISSED", seal])
	return bad + int(not ok) + _who()


func _add(lg: XBattleLogic, id: int) -> XEnemy:
	var e: XEnemy = XEnemy.new().setup(id, lg.state.difficulty)
	lg.enemies.append(e)
	return e


func _fell(sp, e: XEnemy) -> void:
	e.hp = 0.0
	e.state_ids.append(1)
	sp._take("n", [], "168", 3333)


## 敌人身份（返修3，小o P2-4）：开场和新敌人一出现就登记，首领一次没动就倒也在账上，从敌先动不许顶成首领
func _who() -> int:
	var bad := 0
	var say := func(what: String, ok: bool, d: Dictionary) -> int:
		print("NEG|%s|%s|%s mob_only=%s" % [what, "CAUGHT" if ok else "MISSED", d.boss, d.mob_only])
		return int(not ok)
	var hit := [XDB.rec("Skills", 1), null]
	for add_first in [false, true]:   # 首领没出手先倒；从敌先动、首领再倒
		var lg := _open(28, func(_s): pass)
		var boss: XEnemy = lg.enemies.filter(func(x): return not x.hidden)[0]
		var add := _add(lg, MOB)
		var sp = Split.new(lg)
		if add_first:
			sp.before(add, hit)
			sp.after(add, hit, [])
		_fell(sp, boss)
		var d: Dictionary = sp.done()
		var b: Dictionary = d.boss.get(sp.key(boss), {})
		var a: Dictionary = d.boss.get(sp.key(add), {})
		bad += say.call("从敌先动、首领没动就倒" if add_first else "首领没动就倒", b.get("main") == true and b.can == 0 and a.get("main") == false and a.act == int(add_first) and not d.mob_only and d.kills.size() == 1 and d.kills[0][4] == sp.key(boss), d)
	var lg := _open(28, func(_s): pass)   # 两名首领一先一后倒，中间第二名动过一次
	var one: XEnemy = lg.enemies.filter(func(x): return not x.hidden)[0]
	var two := _add(lg, one.enemy_id)
	var sp = Split.new(lg)
	_fell(sp, one)
	sp.before(two, hit)
	sp.after(two, hit, [])
	_fell(sp, two)
	var d: Dictionary = sp.done()
	bad += say.call("两名首领一先一后倒", [one, two].all(func(e): return d.boss[sp.key(e)].main) and d.boss[sp.key(one)].can == 0 and d.boss[sp.key(two)].act == 1 and d.kills.map(func(k): return k[4]) == [sp.key(one), sp.key(two)], d)
	lg = _open(28, func(_s): pass)   # 首领倒下后才召出援军，援军一次没动
	one = lg.enemies.filter(func(x): return not x.hidden)[0]
	sp = Split.new(lg)
	_fell(sp, one)
	var late := _add(lg, MOB)
	d = sp.done()
	bad += say.call("首领倒下后才召出援军", d.boss[sp.key(one)].main and d.boss.has(sp.key(late)) and not d.boss[sp.key(late)].main and d.boss[sp.key(late)].can == 0 and not d.mob_only, d)
	lg = _open(28, func(_s): pass)   # 纯杂兵：没有首领，写明
	lg.enemies.clear()
	_add(lg, MOB)
	d = Split.new(lg).done()
	return bad + say.call("纯杂兵写明没有首领", d.mob_only and d.boss.size() == 1, d)
