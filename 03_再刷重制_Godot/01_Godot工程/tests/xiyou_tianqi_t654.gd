extends Node
## T654（Kyo 12-01 事项 125「要，补这条规则」）：天启篇智能 AI 关着的自动战斗，攻击指令用不了（冷却中等）时换招专项。
## 一、甚尔第三形态释魂刀冷却中：智能 AI 关的自动战斗不出释魂刀，换成智能 AI 代选的可用技能（不吃物品）；
## 二、攻击能用时照出攻击（不变）；
## 三、智能 AI 开着：tq_attack_swap 原样返回（智能 AI 路径不变）；手动（auto 关）decide 照旧出攻击指令；
## 四、选不出技能（全部技能冷却）退防御；
## 五、通用：宿傩普攻 10238 冷却中同样换招；
## 六、回退 XBattleLogic.TQ_AUTO_ATTACK_SWAP＝false：照原版冷却中照放；
## 七、西游档零改动（同样冷却中照放）。

const T541 = preload("res://tests/xiyou_t541_equip_skills.gd")
const TOJI := 171
const SUKUNA := XSukuna.ACTOR
var results: Array = []
var _h


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _setup(id: int) -> Array:
	var s := XTianqi.start_new_game(3, "lianyu", [id])
	XTianqi.take_pending()
	if not s.party.has(id):
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	var slots := [id]
	while slots.size() < XState.MAX_BATTLE_MEMBERS:
		slots.append(0)
	s.battle_slots = slots
	s.set_variable(20, 25)
	s.map_id = 4
	XState.current = s
	var a: XActor = s.actor(id)
	a.change_level(81)
	a.refresh_passive()
	a.recover_all()
	var lg: XBattleLogic = _h._make_dummy_battle(s, 2, "0000000000000654")
	return [s, lg, a, lg.enemies[0]]


func _toji_shape3(toji: XActor) -> void:
	for sh in XToji.SHAPES:
		toji.remove_state(sh)
	toji.add_state(XToji.SHAPES[2])


func _id(r: Array) -> int:
	return int((r[0] as Dictionary).get("id", 0)) if not r.is_empty() and r[0] is Dictionary else -1


func _is_item(r: Array) -> bool:
	return not r.is_empty() and r[0] is Dictionary and XBattleLogic.is_item(r[0])


func _run() -> void:
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	seed(20261201)
	XConfig.path_override = "user://test_xiyou_tianqi_t654_options.json"  # 不读本机真实设置
	XConfig.ensure_loaded()
	var smart_was = XConfig._values.get("codexSmartAI")
	XConfig._values["codexSmartAI"] = false  # 只改内存，不写设置文件
	_h = T541.new()
	_check("default_on", XBattleLogic.TQ_AUTO_ATTACK_SWAP)

	# 一、甚尔释魂刀冷却中
	var st := _setup(TOJI)
	var s: XState = st[0]
	var lg: XBattleLogic = st[1]
	var toji: XActor = st[2]
	_check("tianqi_active", XTianqi.active(s) and lg.actors.has(toji))
	_toji_shape3(toji)
	_check("attack_is_shihun", toji.attack_skill_id() == 10218, toji.attack_skill_id())
	toji.cooldowns[10218] = 3.0
	var atk := toji.attack_skill()
	_check("attack_unusable", not lg.can_use(toji, atk))
	var r := lg.auto_battle_action(toji)
	_check("swap_not_shihun", _id(r) != 10218 and _id(r) > 0 and not _is_item(r) and lg.can_use(toji, r[0]), [_id(r), toji.cooldowns])
	var raw := lg._auto_battle_action(toji)
	_check("raw_was_attack", _id(raw) == 10218, _id(raw))
	var pick := XSmartAI.choose(lg, toji)
	_check("swap_eq_smart_pick", pick.has("skill") and _id(r) == int(pick.skill.id), [_id(r), pick.get("skill", {}).get("id")])
	print("T654 甚尔释魂刀冷却中换成：", _id(r), " ", str((r[0] as Dictionary).get("name", "")))
	# 决定入口（挂机／自动按钮走 decide）
	lg.auto = true
	_check("decide_auto_swaps", _id(lg.decide(toji)) != 10218, _id(lg.decide(toji)))
	# 三之一、手动不变：decide 在 auto 关时照旧给攻击指令（指令窗另有灰显）
	lg.auto = false
	_check("manual_unchanged", _id(lg.decide(toji)) == 10218, _id(lg.decide(toji)))

	# 二、攻击能用时不换
	toji.cooldowns.erase(10218)
	_check("usable_keeps_attack", lg.can_use(toji, atk) and _id(lg.auto_battle_action(toji)) == 10218, _id(lg.auto_battle_action(toji)))
	toji.cooldowns[10218] = 3.0

	# 三之二、智能 AI 开着：换招函数原样返回，自动战斗结果＝原路径
	XConfig._values["codexSmartAI"] = true
	var same := [atk, null]
	_check("smart_on_passthrough", lg.tq_attack_swap(toji, same) == same)
	_check("smart_on_same_as_raw", _id(lg.auto_battle_action(toji)) == _id(XTusu.auto(lg, toji, XXuanBattle.auto_action(lg, toji, lg._auto_battle_action(toji)))))
	XConfig._values["codexSmartAI"] = false

	# 四、技能全冷却：退防御
	for sk in toji.skills():
		if int(sk.id) > XBattleLogic.GUARD_SKILL:
			toji.cooldowns[int(sk.id)] = 9.0
	s.items.clear()
	var g := lg.auto_battle_action(toji)
	_check("all_cooldown_guard", _id(g) == XBattleLogic.GUARD_SKILL, _id(g))
	toji.cooldowns.clear()

	# 六、回退
	toji.cooldowns[10218] = 3.0
	XBattleLogic.TQ_AUTO_ATTACK_SWAP = false
	_check("rollback_original", _id(lg.auto_battle_action(toji)) == 10218)
	XBattleLogic.TQ_AUTO_ATTACK_SWAP = true
	lg.end_battle(0)

	# 五、宿傩（攻击指令恒 10238）同样适用
	st = _setup(SUKUNA)
	lg = st[1]
	var suk: XActor = st[2]
	_check("sukuna_attack", suk.attack_skill_id() == 10238, suk.attack_skill_id())
	suk.cooldowns[10238] = 2.0
	var rs := lg.auto_battle_action(suk)
	_check("sukuna_swap", _id(rs) != 10238 and _id(rs) > 0 and lg.can_use(suk, rs[0]), _id(rs))
	lg.end_battle(0)

	# 七、西游档零改动
	var s3: XState = _h._make_xiyou([TOJI], 25)
	XState.current = s3
	s3.battle_slots = [TOJI, 0, 0, 0, 0].slice(0, XState.MAX_BATTLE_MEMBERS)
	s3.actor(TOJI).change_level(81)
	s3.actor(TOJI).recover_all()
	var lx: XBattleLogic = _h._make_dummy_battle(s3, 2, "0000000000000654")
	var tx: XActor = s3.actor(TOJI)
	if not lx.actors.has(tx):
		lx.actors.append(tx)  # 这份西游空档的出战栏没排进甚尔（battle_members 为空，没深究）；这里只看选招，直接挂进 actors
	_toji_shape3(tx)
	tx.cooldowns[10218] = 3.0
	_check("xiyou_inactive", not XTianqi.active(s3) and lx.actors.has(tx), [XTianqi.active(s3), lx.actors.map(func(x): return x.actor_id)])
	_check("xiyou_unchanged", _id(lx.auto_battle_action(tx)) == 10218, _id(lx.auto_battle_action(tx)))
	lx.end_battle(0)
	XState.current = null
	XConfig._values["codexSmartAI"] = smart_was
	_h.free()

	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", JSON.stringify(x.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
