extends "res://tests/xiyou_tianqi_weak_b3b.gd"
## 弱者专属词条卡 3A（T905）、3B（T911）、5B（T906）三批一起开（合批 1224f）：
## 同一根里的反击（荒天弟扣反击率、齐格鲁德逆鳞让原生反击让位）和同一个回合末的战报（沙和尚补乱舞、杰诺回血）互不顶掉。

const B3A = preload("res://modes/xiyou/core/tianqi_weak_b3a.gd")
const BATCH := ["w15", "w26", "w60", "w64", "w72", "w83", "w9", "w27", "w35", "w39", "w54", "w89", "w48", "w68", "w76"]


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_weak_b3_mix")
	XMessageBox.auto = true
	seed(20261225)
	for k in BATCH:
		_check(k + "_default_on", XTianqiWeakAffix.data().entries.has(k) and bool(XTianqiWeakAffix.data().entries[k].enabled))
		_on(k)
	_counters()
	_turn_end()
	XTianqiWeakAffix.test_entries.clear()
	_check("all_ran", results.size() >= 24, results.size())
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", str(r.detail).left(400))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _cnt_gear(a: XActor, v: float) -> void:
	a.equips[1] = {"kind": "armor", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [{"code": 22, "dataId": 6, "value": v}], "etypeId": 3}
	a.param_mark_dirty()
	a.param_refresh()


## 敌人一招打全体，两个人都带原生反击：各走各的规则
func _counters() -> void:
	var lg := _logic([83, 27, 39, 64])
	var huang := _ready_actor(lg, 83, [5985, 5995], "w83")
	var sigurd := _ready_actor(lg, 27, [386], "w27")
	_tough(lg)
	var e: XEnemy = lg.enemies[0]
	lg.turn = 1
	huang.add_state(193)
	_cnt_gear(huang, 0.0)
	_cnt_gear(huang, 1.0 - huang.xparam(6))  # 夹具的反击掷点恒 0.999：配满才会反击，傲立扣掉一份就不反击
	_cnt_gear(sigurd, 1.5)
	_check("mix_cut_ready", B3A.standing(lg, huang) and huang.cnt >= 0.9999 and B3A.still_cut(lg, huang) > 0.0 and sigurd.cnt >= 1.0 and B3A.still_cut(lg, sigurd) == 0.0, [huang.cnt, sigurd.cnt])
	sigurd.tp = 100
	var logs := _foe_act(lg, e, null, [], true)
	_check("mix_one_counter", _user_acts(logs, sigurd, 386) == 1 and _hits(logs, sigurd) == 2, [_acts(logs), _hits(logs, sigurd)])
	_check("mix_still_no_counter", _hits(logs, huang) == 0 and int(_st(lg, huang, "w83").get("bone", 0)) == 1, [_hits(logs, huang), _st(lg, huang, "w83")])
	logs = _foe_act(lg, e, null, [], true)
	_check("mix_native_after", _user_acts(logs, sigurd, 386) == 0 and _hits(logs, sigurd, e) == 1 and _hits(logs, huang) == 0, [_acts(logs), _hits(logs, sigurd), _hits(logs, huang)])
	# 单体招被荒天弟引走（前面两次群攻各给一份宝骨，这里是第三份）：齐格鲁德没挨打，逆鳞不出、不占次数
	_next_turn(lg)
	huang.add_state(193)
	sigurd.tp = 100
	logs = _foe_act(lg, e, sigurd)
	_check("mix_guided_away", _user_acts(logs, sigurd, 386) == 0 and XTianqiWeakAffix.turn_count(lg, sigurd, "w27") == 0 and int(_st(lg, huang, "w83").get("bone", 0)) == 3, [_acts(logs), _st(lg, huang, "w83")])
	lg.end_battle(0)


## 盾散和眩晕醒落在同一个回合末：两份战报都在，血也真回了
func _turn_end() -> void:
	var lg := _logic([39, 64, 1, 2])
	var sha := _ready_actor(lg, 39, [1112, 1113], "w39")
	var jie := _ready_actor(lg, 64, [2358], "w64")
	_tough(lg)
	lg.start_turn()
	_act(lg, sha, 1112)
	# T998：234 修复为 turns=2（与沙盾同跨两个回合末），同回合施放 2358 使盾散与眩晕醒落在同一个回合末
	jie.hp = floorf(jie.mhp * 0.5)
	_act(lg, jie, 2358, lg.enemies[0])
	lg.end_turn()
	lg.start_turn()
	_check("mix_waiting", bool(_st(lg, jie, "w64").get("wait", false)) and jie.state_ids.has(234) and not lg.can_move(jie) and _shields(lg) == 4, [jie.state_ids, _shields(lg)])
	var hp: float = jie.hp
	var logs: Array = lg.end_turn()
	_check("mix_dance", _shields(lg) == 0 and _user_acts(logs, sha, 1114) == 1 and _texts(logs).contains("补放「流沙乱舞」"), _texts(logs))
	_check("mix_rise", _texts(logs).contains("领袖精神") and jie.hp - hp >= jie.mhp * 0.29, [(jie.hp - hp) / jie.mhp, _texts(logs)])
	_check("mix_dance_first", _texts(logs).find("流沙乱舞") < _texts(logs).find("领袖精神"), _texts(logs))
	lg.start_turn()
	logs = lg.end_turn()
	_check("mix_once", not _texts(logs).contains("领袖精神") and _user_acts(logs, sha, 1114) == 0, _texts(logs))
	lg.end_battle(0)
