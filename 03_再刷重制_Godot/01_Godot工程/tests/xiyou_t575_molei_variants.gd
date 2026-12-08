extends Node
## T575：魔雷老人 533 天罡五雷按备注 <ChangeTo[5156～5160]: 随机> 行动开始换招（天启篇不删这条 ChangeTo），
## 换到的 5157～5160 原先不在改写表，按原版公式（×30／×35 …）结算打出 29 亿。补表后断言：
## 一、533 备注里每个 ChangeTo 目标在天启篇都有改写行，且伤害公式与 533 改写后完全一致；
## 二、蓄雷词条（w23）的五雷招名单覆盖这些目标；
## 三、西游档（不套卡）下这些招仍是原版记录，公式不被改。

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	var s := XTianqi.start_new_game(3, "jianxian", [23])
	XTianqi.take_pending()
	XState.current = s
	var base: Dictionary = XDB.rec("Skills", 533)
	var targets: Array = []
	for e in XBattleLogic.change_to_conditions(base):
		targets.append(int(e[0]))
	_check("targets_5156_to_5160", targets == [5156, 5157, 5158, 5159, 5160], targets)
	var f533 := str(XDB.rec("Skills", 533).get("damage", {}).get("formula", ""))
	for id in targets:
		var rec: Dictionary = XDB.rec("Skills", id)
		var f := str(rec.get("damage", {}).get("formula", ""))
		_check("rework_row_%d" % id, XTianqiSkills.has(id) and f.replace(str(id), "N") == f533.replace("533", "N"), [f, f533])
		_check("not_original_formula_%d" % id, not f.contains("* 3") and not f.contains("*3"), f)
	var casts: Array = XTianqiWeakAffix.entry("w23").get("thunder", {}).get("casts", [])
	for id in targets:
		_check("w23_casts_%d" % id, casts.map(func(c): return int(c)).has(id), casts)
	# 西游档：同一份记录不套卡，5157 仍是原版公式
	XTianqiSkills.CARDS = false
	XTianqiBase.PHASE4 = false
	XState.current = XState.new()
	var orig := str(XDB.rec("Skills", 5157).get("damage", {}).get("formula", ""))
	_check("xiyou_mode_untouched", orig.ends_with("* 30"), orig)
	XTianqiBase.PHASE4 = true
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
