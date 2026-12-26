extends "res://tests/xiyou_tianqi_weak_b1b.gd"
## 天启篇弱者专属词条卡 2A 七人（T882：6 吕布、19 安东尼、30 西凉女帝、55 橙、66 娜莎、90 艾琳、91 宇智波·鼬）专项。设计稿 v0.6 第四、五、七节；夹具沿用卡 1B 的。
## 用法：… xiyou_tianqi_weak_2a.tscn [-- --only=w6,w19 --seed=N]。--seed 只换战斗骰子（西凉女帝的点数）

const B := preload("res://modes/xiyou/core/tianqi_weak_b2a.gd")
const NAMES := {"w6": "辕门斩", "w19": "魔术戏法", "w30": "倾城一掷", "w55": "破伤风射线", "w66": "连环电", "w90": "三法·莫名剑术", "w91": "双龙"}
const LEARN := {"w6": [164], "w19": [6929, 731], "w30": [596, 597, 4922], "w55": [2076, 2078, 2082], "w66": [4508], "w90": [7451, 10726], "w91": [7471, 7472, 7473]}
const MAIN := {"w6": 164, "w19": 6929, "w30": 597, "w55": 2078, "w66": 4508, "w90": 7451, "w91": 7472}
const WHO := {"w6": 6, "w19": 19, "w30": 30, "w55": 55, "w66": 66, "w90": 90, "w91": 91}
const MIN_CHECKS := {"w6": 24, "w19": 34, "w30": 24, "w55": 34, "w66": 26, "w90": 26, "w91": 31}

var _sd := 0
var _objs := []  # 招式拷贝里混进了对象的（伤害模块只收纯数值）


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_weak_2a")
	XMessageBox.auto = true
	var only := WHO.keys()
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--only="):
			only = Array(x.substr(7).split(","))
		elif x.begins_with("--seed="):
			_sd = int(x.substr(7))
	_table2()
	for k in only:
		var n0 := results.size()
		call("_" + k)
		_common(WHO[k], k, MAIN[k])
		_common2(k)
		_check(k + "_all_ran", results.size() - n0 >= int(MIN_CHECKS[k]), results.size() - n0)  # 中途脚本报错会少跑一段
	XTianqiWeakAffix.test_entries.clear()
	_check("values_only", _objs.is_empty(), _objs)
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, "" if r.passed else " " + str(r.detail).left(600))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 夹具 ----

func _hero(key: String, n := 3) -> Array:
	XTianqiWeakAffix.test_entries.clear()
	var lg := _logic([WHO[key], 1, 2])
	for i in _sd:
		lg._int(1, 6, "test")
	while lg.enemies.size() > n:
		lg.enemies.pop_back()
	var a := _ready_actor(lg, WHO[key], LEARN[key], key)
	if a.skill_ids.has(513):
		a.forget_skill(513)  # 吕布自带灭爸：夹具里追加必中，单独一项才学回来
	for x in lg.actors:
		x.hp = x.mhp  # 升到 99 级血没跟上，自损招会把自己烧死
	return [lg, a, lg.enemies]


## 测试兵器本人装不上，读档会被摘掉：换成一把他真能装的
func _real_weapon(a: XActor, key: String) -> void:
	if a.can_equip(a.equips[0]):
		return
	for id in range(1, 400):
		if XDB.rec("Weapons", id).is_empty():
			continue
		var w: Dictionary = a.make_equip("weapon", id)
		if not w.is_empty() and a.can_equip(w):
			w[XTianqiWeakAffix.ITEM_KEY] = {"key": key}
			a.equips[0] = w
			break
	a.param_mark_dirty()
	a.param_refresh()


func _kill(e) -> void:
	e.hp = 0.0
	e.add_state(1)


## 直接伤害的命中行（带着那一段真正用的招）
func _rows(logs: Array, u, id := 0) -> Array:
	for l in logs:
		if l is Dictionary and str(l.get("type", "")) == "hit" and l.skill.has(XTianqiWeakAffix.SHAPE) and XModuleRegistry.value_copy(l.skill[XTianqiWeakAffix.SHAPE]) == null:
			_objs.append(l.skill.id)
	return logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), u) and (id == 0 or int(l.skill.get("id", 0)) == id) and not bool(l.get("missed", false)) and not bool(l.get("evaded", false)))


## 那一段的系数：公式值 ÷ 那项属性（不含目标档位乘区）
func _coef(u, row: Dictionary, stat := "atk") -> float:
	var v := XTianqiSkills.formula(u, row.target, row.skill) / XTianqiSkills.level_scale(u) / float(u.param(XTianqiSkills.STATS.find(stat)))
	return snappedf(v, 0.001)


## 这一趟里再次释放之前、之后各自的命中行
func _split(logs: Array, u, id: int) -> Array:
	var at := -1
	for i in logs.size():
		if logs[i] is Dictionary and logs[i].get("type") == "action" and bool(logs[i].get("recast", false)):
			at = i
			break
	return [_rows(logs, u, id), []] if at < 0 else [_rows(logs.slice(0, at), u, id), _rows(logs.slice(at), u, id)]


func _idx(lg, rows: Array) -> Array:
	return rows.map(func(r): return lg.enemies.find(r.target))


func _badge(lg, b) -> String:
	return "／".join(XTianqiWeakAffix.badges(lg, b))


func _stock(lg, a, key: String) -> Dictionary:
	return XTianqiWeakAffix.stock(lg, a, key)


func _table2() -> void:
	var ents: Dictionary = XTianqiWeakAffix.data().entries
	for k in NAMES:
		var e: Dictionary = ents[k]
		_check(k + "_row", str(e.name) == NAMES[k] and int(e.actor) == WHO[k] and bool(e.enabled) == (k != "w48") and str(e.card) != "" and not str(e.card).contains("\\"), e.name)
	_check("line_w6", str(ents.w6.proj["164"].line).contains("×%d%%" % int(ents.w6.b2a.two_pct)) and str(ents.w6.proj["164"].line).contains("×%d%%" % int(ents.w6.b2a.many_pct)))
	_check("line_w19", str(ents.w19.proj["4846"].line).contains("×%d%%" % int(ents.w19.b2a.aoe_mpct)))
	_check("line_w30", str(ents.w30.proj["597"].line).contains("×%d%%" % int(ents.w30.b2a.pip_pct)) and str(ents.w30.proj["597"].line).contains("×%d%%" % int(ents.w30.b2a.echo_pct)))
	_check("line_w55", str(ents.w55.proj["2078"].line).contains("×%d%%" % (100 + int(ents.w55.b2a.bonus_pct))))
	_check("line_w66", ["ball_pct", "arc_mpct", "back_mpct"].all(func(f): return str(ents.w66.proj["4508"].line).contains("×%d%%" % int(ents.w66.b2a[f]))))
	_check("line_w91", ["main_pct", "side_pct"].all(func(f): return str(ents.w91.proj["7472"].line).contains("×%d%%" % int(ents.w91.b2a[f]))))


## 七人都要过的：卡面说明、战斗结束与读档从零起、西游档不进挂点
func _common2(key: String) -> void:
	var h := _hero(key)
	var lg: RollLogic = h[0]
	var a: XActor = h[1]
	_check(key + "_wears", B.wears(lg, a, key))
	for sid in XTianqiWeakAffix.entry(key).proj:
		_check("%s_text_%s" % [key, sid], str(XTianqiWeakAffix.skill_view(XDB.rec("Skills", int(sid)), a).get("note", "")).contains(XTianqiWeakAffix.entry(key).proj[sid].line))
	_act(lg, a, MAIN[key], h[2][0])
	_exclusive(a, "")
	var l := _act(lg, a, MAIN[key], h[2][0])
	_check(key + "_unequip_native", _rows(l, a).all(func(r): return not r.skill.has(XTianqiWeakAffix.SHAPE)) and _badge(lg, a) == "" and _badge(lg, h[2][0]) == "", [_badge(lg, a), _badge(lg, h[2][0])])
	_exclusive(a, key)
	_real_weapon(a, key)
	_act(lg, a, MAIN[key], h[2][0])
	var s2 := XState.from_dict(lg.state.to_dict())
	lg.end_battle(0)
	XState.current = s2
	var lg2 := RollLogic.new()
	lg2.setup(144, s2, XBattleRandom.create("t882"))
	var a2: XActor = s2.actor(WHO[key])
	var fresh := _badge(lg2, a2)
	_check(key + "_load_fresh", B.wears(lg2, a2, key) and fresh == ("下一幕 火" if key == "w19" else "") and lg2.enemies.all(func(e): return _badge(lg2, e) == ""), [fresh, XTianqiWeakAffix.keys_of(a2), a2.is_dead()])
	lg2.end_battle(0)


# ---- 6 吕布 ----
func _w6() -> void:
	var h := _hero("w6")
	var lg: RollLogic = h[0]
	var a: XActor = h[1]
	var e: Array = h[2]
	_check("w6_three_foes", e.size() == 3, e.size())
	var r := _rows(_act(lg, a, 164, e[1]), a, 164)
	_check("w6_sweep3", _idx(lg, r) == [0, 1, 2, 0, 1, 2, 0, 1, 2] and r.all(func(x): return _near(_coef(a, x) * 100, 75)), [_idx(lg, r), r.map(func(x): return _coef(a, x))])
	_kill(e[2])
	r = _rows(_act(lg, a, 164, e[1], false), a, 164)
	_check("w6_sweep2", _idx(lg, r) == [0, 1, 0, 1, 0, 1] and r.all(func(x): return _near(_coef(a, x) * 100, 100)), [_idx(lg, r), r.map(func(x): return _coef(a, x))])
	# 第一段扫倒一名：后两段倾泻给剩下的
	e[0].hp = 1.0
	r = _rows(_act(lg, a, 164, e[0], false), a, 164)
	_check("w6_pour", _idx(lg, r) == [0, 1, 1, 1] and r.map(func(x): return _coef(a, x)) == [1.0, 1.0, 2.0, 2.0], [_idx(lg, r), r.map(func(x): return _coef(a, x))])
	# 开场只有一名：原样
	r = _rows(_act(lg, a, 164, e[1], false), a, 164)
	_check("w6_single_native", _idx(lg, r) == [1, 1, 1] and r.all(func(x): return not x.skill.has(XTianqiWeakAffix.SHAPE)), _idx(lg, r))
	# 再次释放照首放每段的打法，不重新数
	h = _hero("w6")
	lg = h[0]
	a = h[1]
	e = h[2]
	_kill(e[2])
	_recast_gear(a)
	lg.recast = true
	e[0].hp = 1.0
	var sp := _split(_act(lg, a, 164, e[1], false), a, 164)
	_check("w6_recast_plan", _idx(lg, sp[0]) == [0, 1, 1, 1] and _idx(lg, sp[1]) == [1, 1, 1] and sp[1].map(func(x): return _coef(a, x)) == [1.0, 2.0, 2.0], [_idx(lg, sp[0]), _idx(lg, sp[1]), sp[1].map(func(x): return _coef(a, x))])
	lg.recast = false
	a.equips[1] = null
	# 灭爸：原生的再放一次也照首放
	h = _hero("w6")
	lg = h[0]
	a = h[1]
	e = h[2]
	_learn2(a, [513])
	r = _rows(_act(lg, a, 164, e[0]), a, 164)
	_check("w6_follow_plan", _idx(lg, r) == [0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2] and r.all(func(x): return _near(_coef(a, x) * 100, 75)), _idx(lg, r))
	# 混乱：不改
	var other := _rows(_act(lg, a, 316, e[0]), a)
	_check("w6_other_skill", other.all(func(x): return not x.skill.has(XTianqiWeakAffix.SHAPE)))
	lg.end_battle(0)


func _learn2(a: XActor, ids: Array) -> void:
	for id in ids:
		if not a.skill_ids.has(int(id)):
			a.learn_skill(int(id))
	a.param_mark_dirty()
	a.param_refresh()


# ---- 19 安东尼 ----
func _w19() -> void:
	var h := _hero("w19")
	var lg: RollLogic = h[0]
	var a: XActor = h[1]
	var e: Array = h[2]
	_check("w19_badge_start", _badge(lg, a) == "下一幕 火", _badge(lg, a))
	var base := {}
	for sid in [21, 26, 16]:
		var tmp = e[2]
		lg._state_add(tmp, sid)
		base[sid] = int(tmp.state_turns.get(sid, 0))
		lg._state_remove(tmp, sid)
	var l := _act(lg, a, 6929, e[0])
	_check("w19_act1_fire", _idx(lg, _rows(l, a, 6929)) == [0, 0, 0] and _badge(lg, a) == "下一幕 冰", [_idx(lg, _rows(l, a, 6929)), _badge(lg, a)])
	_check("w19_fire_longer", int(e[0].state_turns.get(21, 0)) == base[21] + 1, [base, e[0].state_turns])
	l = _act(lg, a, 6929, e[0])
	var r := _rows(l, a, 4846)
	_check("w19_act2_ice", _idx(lg, r) == [0, 1, 2] and r.map(func(x): return roundi(_coef(a, x, "mat") * 100)) == [240, 220, 220], [_idx(lg, r), r.map(func(x): return _coef(a, x, "mat"))])
	_check("w19_ice_longer", e.all(func(x): return int(x.state_turns.get(26, 0)) == base[26] + 1), e.map(func(x): return x.state_turns))
	_check("w19_badge_elec", _badge(lg, a) == "下一幕 电", _badge(lg, a))
	l = _act(lg, a, 6929, e[0])
	r = _rows(l, a, 4847)
	_check("w19_act3_elec", _idx(lg, r) == [0, 1, 2] and e.all(func(x): return int(x.state_turns.get(16, 0)) == base[16] + 1), [_idx(lg, r), e.map(func(x): return x.state_turns)])
	_check("w19_finale_badge", _badge(lg, a) == "下一幕 火 陨星+1", _badge(lg, a))
	# 终章：五颗全砸一名
	l = _act(lg, a, 731, e[1])
	r = _rows(l, a, 731)
	_check("w19_finale", r.size() == 5 and r.all(func(x): return is_same(x.target, r[0].target)) and _texts(l).contains("陨星"), _idx(lg, r))
	r = _rows(_act(lg, a, 731, e[1]), a, 731)
	_check("w19_finale_once", r.size() == 4 and _badge(lg, a) == "下一幕 火", [r.size(), _badge(lg, a)])
	# 陨星在三幕之间：没演完不变
	_act(lg, a, 6929, e[0])
	_check("w19_storm_mid", _rows(_act(lg, a, 731, e[1]), a, 731).size() == 4 and _badge(lg, a) == "下一幕 冰")
	# 再次释放：重放这一幕，不往下翻（换第 1 格装备会清库存，重新摆到第二幕）
	_recast_gear(a)
	_stock(lg, a, "w19").act = 1
	lg.recast = true
	l = _act(lg, a, 6929, e[0])
	var sp := _split(l, a, 4846)
	_check("w19_recast_same_act", _idx(lg, sp[0]) == [0, 1, 2] and _idx(lg, sp[1]) == [0, 1, 2] and _badge(lg, a) == "下一幕 电", [_idx(lg, sp[0]), _idx(lg, sp[1]), _badge(lg, a)])
	_check("w19_recast_turns", int(e[0].state_turns.get(26, 0)) == base[26] + 1, e[0].state_turns)
	lg.recast = false
	a.equips[1] = null
	# 被封印（天逆鉾）、付不起额外费用被跳过：招没放出来，幕次不翻，第三幕也不白得陨星（小A P2-1）
	var s := _stock(lg, a, "w19")
	s.act = 2
	s.last = 1
	s.finale = false
	lg._state_add(a, XToji.SEAL)
	l = _act(lg, a, 6929, e[0])
	_check("w19_sealed_no_turn", _rows(l, a).is_empty() and not a.state_ids.has(XToji.SEAL) and _badge(lg, a) == "下一幕 电" and int(s.last) == 1, [_rows(l, a).size(), a.state_ids, _badge(lg, a), s])
	s.act = 2
	s.last = 1
	s.finale = false
	XTianqiWeakAffix.test_entries["w19"].extra_cost = {"skills": [4847], "kind": "hp", "pct": 50, "replace_mp": false, "fallback": "block"}
	a.hp = 1.0
	l = _act(lg, a, 6929, e[0])
	_check("w19_skipped_no_turn", _texts(l).contains(XTianqiWeakAffix.SKIP_TEXT) and _rows(l, a).is_empty() and _badge(lg, a) == "下一幕 电" and int(s.last) == 1, [_texts(l), _badge(lg, a), s])
	XTianqiWeakAffix.test_entries["w19"].erase("extra_cost")
	a.hp = a.mhp
	s.act = 2
	s.finale = false
	l = _act(lg, a, 6929, e[0])
	_check("w19_after_seal", _rows(l, a, 4847).size() == 3 and _badge(lg, a) == "下一幕 火 陨星+1", _badge(lg, a))
	# 混乱时不翻幕、不得陨星（1224b 手改）
	s = _stock(lg, a, "w19")
	s.act = 2
	s.erase("finale")
	lg._state_add(a, 124)
	l = _act(lg, a, 6929, e[0])
	_check("w19_confused_no_turn", XConfusion.confused(a) and not _rows(l, a).is_empty() and int(s.act) == 2 and not s.has("finale"), [XConfusion.confused(a), _rows(l, a).size(), s.duplicate()])
	lg._state_remove(a, 124)
	s.act = 0
	s.finale = true
	# 这一次没挂上：身上原有的不续（小A P3-2）
	s.finale = false
	e[0].state_turns[21] = 5
	if not e[0].state_ids.has(21):
		lg._state_add(e[0], 21)
		e[0].state_turns[21] = 5
	lg.resist = 21
	_act(lg, a, 6929, e[0])
	_check("w19_resisted_not_longer", int(e[0].state_turns.get(21, 0)) == 5, e[0].state_turns)
	lg.resist = 0
	# 使多打（4848）：合计不变，条件照旧
	_stock(lg, a, "w19").act = 1
	_learn2(a, [4848])
	r = _rows(_act(lg, a, 6929, e[0]), a, 4846)
	_check("w19_4848_total", r.size() == 9 and roundi(_coef(a, r[0], "mat") * 100) == 87, [r.size(), _coef(a, r[0], "mat")])
	# 三咒凝魄（6925）：不变招，整条不生效
	_learn2(a, [6925])
	_check("w19_6925_off", not B.wears(lg, a, "w19") and _badge(lg, a) == "")
	# 6930（带三咒凝魄）：强制再放一次不往下翻
	h = _hero("w19")
	lg = h[0]
	a = h[1]
	e = h[2]
	_learn2(a, [6927])
	l = _act(lg, a, 6930, e[0])
	_check("w19_6930_act", _rows(l, a, 6930).size() == _rows(l, a).size() and int(_stock(lg, a, "w19").get("act", 0)) == 1, [_rows(l, a).size(), _stock(lg, a, "w19")])
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 6930))
	var forced := B.trick(lg, a, XDB.rec("Skills", 6930), true)
	XTianqiWeakAffix.root_end(lg)
	_check("w19_forced_same", int(forced.get("id", 0)) == 6930 and int(_stock(lg, a, "w19").act) == 1, forced.get("id"))
	lg.end_battle(0)


# ---- 30 西凉女帝 ----
func _w30() -> void:
	var h := _hero("w30")
	var lg: RollLogic = h[0]
	var a: XActor = h[1]
	var e: Array = h[2]
	var seen := {"twin": 0, "plain": 0, "reroll": 0}
	var bad := []
	for i in 40:
		var hot := i % 2 == 1
		if hot:
			_act(lg, a, 596, e[0])
			if _badge(lg, a) != "可重掷":
				bad.append("badge")
		var l := _act(lg, a, 597 if i % 4 < 2 else 4922, e[0])
		var r := _rows(l, a, 597 if i % 4 < 2 else 4922)
		var dice: Array = r[0].skill[XTianqiWeakAffix.SHAPE].dice
		var twin: bool = dice[0] == dice[1]
		var cf: Array = r.map(func(x): return _coef(a, x))
		var want := []
		for k in 6:
			want.append(snappedf(dice[k / 3] * 0.55, 0.001))
		if twin:
			want.append(1.0)
		if cf != want or _idx(lg, r).slice(0, 6) != [0, 1, 2, 0, 1, 2]:
			bad.append([dice, cf, _idx(lg, r)])
		seen["twin" if twin else "plain"] += 1
		if _texts(l).contains("重掷"):
			seen.reroll += 1
			if not hot:
				bad.append("cold reroll")
		elif hot and not twin:
			bad.append("hot no reroll")
		if _badge(lg, a) != "":
			bad.append("badge stays")
	_check("w30_dice", bad.is_empty() and seen.twin > 0 and seen.plain > 0 and seen.reroll > 0, [seen, bad.slice(0, 3)])
	# 重掷只动小的那枚
	var keep := true
	for i in 20:
		_act(lg, a, 596, e[0])
		var t := _texts(_act(lg, a, 597, e[0]))
		var m := RegEx.create_from_string("掷出 (\\d) 点与 (\\d) 点(?:，较小一枚重掷为 (\\d))?").search(t)
		if m.get_string(1) != m.get_string(2) and m.get_string(3) == "":
			keep = false
	_check("w30_reroll_text", keep)
	# 防御、别的招隔开：不重掷
	_act(lg, a, 596, e[0])
	lg.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), a)
	_check("w30_guard_breaks", _badge(lg, a) == "", [_badge(lg, a), _stock(lg, a, "w30")])
	_act(lg, a, 596, e[0])
	_act(lg, a, 1, e[0])
	_check("w30_other_breaks", _badge(lg, a) == "", _stock(lg, a, "w30"))
	# 被控跳过一回合：上一手仍是飞花
	_act(lg, a, 596, e[0])
	_next_turn(lg)
	_check("w30_skip_keeps", _badge(lg, a) == "可重掷")
	# 再次释放沿用点数
	_recast_gear(a)
	lg.recast = true
	var ok := true
	for i in 6:
		var sp := _split(_act(lg, a, 597, e[0]), a, 597)
		ok = ok and not (sp[1] as Array).is_empty() and sp[0].map(func(x): return _coef(a, x)) == sp[1].map(func(x): return _coef(a, x))
	_check("w30_recast_same", ok)
	lg.recast = false
	lg.end_battle(0)


# ---- 55 橙 ----
func _w55() -> void:
	var h := _hero("w55")
	var lg: RollLogic = h[0]
	var a: XActor = h[1]
	var e: Array = h[2]
	var l := _act(lg, a, 2076, e[0])
	var full: float = _rows(l, a, 2076)[0].hp
	_check("w55_no_wound_native", not _rows(l, a, 2076)[0].skill.has(XTianqiWeakAffix.SHAPE) and full > 0.0)
	_act(lg, a, 2078, e[0])
	_check("w55_open", e[0].is_state_affected(10806) and _badge(lg, e[0]) == "伤口 5" and _badge(lg, e[1]) == "", _badge(lg, e[0]))
	l = _act(lg, a, 2076, e[0])
	var cut: float = _rows(l, a, 2076)[0].hp
	var sums: Dictionary = B._sums(lg, a)
	_check("w55_cut", absf(cut / full - 0.8) < 0.12 and _near(sums.get(e[0], 0.0), cut * 0.25), [full, cut, sums.get(e[0])])
	var bare := XDamage.preview_hit(XDB.rec("Skills", 2076), a, e[0], {"tianqi_logic": lg, "vars": lg.vars()})
	var shp := XDamage.preview_hit(B._copy(XDB.rec("Skills", 2076), "w55", {"wounded": [B._uid(e[0])], "cut": 20}), a, e[0], {"tianqi_logic": lg, "vars": lg.vars()})
	_check("w55_cut_exact", absf(shp / bare - 0.8) < 0.002, shp / bare)
	# 打没伤口的：不减不记
	l = _act(lg, a, 2076, e[1])
	_check("w55_other_target", not _rows(l, a, 2076)[0].skill.has(XTianqiWeakAffix.SHAPE) and not sums.has(e[1]))
	# 队友打他：不记
	var before: float = sums.get(e[0], 0.0)
	_act(lg, lg.actors[1], 1, e[0])
	_check("w55_mate_no_store", sums.get(e[0]) == before)
	# 水果枪（公式走广义武学书那一支）也减、也记
	var fruit := XDamage.preview_hit(XDB.rec("Skills", 3931), a, e[0], {"tianqi_logic": lg, "vars": lg.vars()})
	var fruit2 := XDamage.preview_hit(B._copy(XDB.rec("Skills", 3931), "w55", {"wounded": [B._uid(e[0])], "cut": 20}), a, e[0], {"tianqi_logic": lg, "vars": lg.vars()})
	_check("w55_fruit", fruit > 0.0 and absf(fruit2 / fruit - 0.8) < 0.002, [fruit, fruit2])
	# 爆发
	l = _act(lg, a, 2078, e[0])
	var r := _rows(l, a, 2078)
	var want := minf(floorf(before * 1.5), B.burst_cap(lg, a, e[0]))
	_check("w55_burst", r.size() == 2 and _near(r[1].hp, want) and not bool(r[1].critical) and _texts(l).contains("伤口炸开"), [r.map(func(x): return x.hp), want, before])
	_check("w55_reopen", _badge(lg, e[0]) == "伤口 5" and not B._sums(lg, a).has(e[0]))
	_check("w55_empty_no_burst", _rows(_act(lg, a, 2078, e[0]), a, 2078).size() == 1)
	# 上限
	B._sums(lg, a)[e[0]] = 1e12
	r = _rows(_act(lg, a, 2078, e[0]), a, 2078)
	var ray := XDamage.preview_hit(XDB.rec("Skills", 2078), a, e[0], {"tianqi_logic": lg, "vars": lg.vars()})
	_check("w55_cap", r.size() == 2 and r[1].hp < 1e12 and absf(B.burst_cap(lg, a, e[0]) / ray - 8.0 / 3.0) < 0.02 and _near(r[1].hp, B.burst_cap(lg, a, e[0])), [r[1].hp, B.burst_cap(lg, a, e[0]) / ray])
	# 5 回合到期；坏死先没了伤口还在，再命中照爆
	B._sums(lg, a)[e[0]] = 100.0
	lg._state_remove(e[0], 10806)
	_check("w55_wound_alone", _badge(lg, e[0]) == "伤口 5")
	for i in 5:
		_next_turn(lg)
	l = _act(lg, a, 2078, e[0])
	_check("w55_expire", _rows(l, a, 2078).size() == 1 and not _texts(l).contains("炸开"), _texts(l))
	# 免疫坏死：不留伤口
	for x in e:
		XTianqiWeakMarks.take(lg, a, "w55", x)
	lg._state_remove(e[0], 10806)
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 2078))
	XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", 2078))
	XTianqiWeakAffix.note_hit(lg, a, XDB.rec("Skills", 2078), e[0], {"type": "hit", "hp": 10.0})
	XTianqiWeakAffix.root_end(lg)
	_check("w55_immune", _badge(lg, e[0]) == "")
	# 再次释放的炮火照八成，但不再记
	_recast_gear(a)
	_act(lg, a, 2078, e[0])
	lg.recast = true
	var sp := _split(_act(lg, a, 2076, e[0]), a, 2076)
	_check("w55_recast_not_stored", sp[1].size() == 1 and sp[1][0].skill.has(XTianqiWeakAffix.SHAPE) and _near(B._sums(lg, a).get(e[0], 0.0), sp[0][0].hp * 0.25), [B._sums(lg, a).get(e[0]), sp[0].map(func(x): return x.hp), sp[1].map(func(x): return x.hp)])
	# 光线再次释放：只爆一次、只开一次
	l = _act(lg, a, 2078, e[0])
	_check("w55_ray_recast_once", _rows(l, a, 2078).size() == 3 and l.filter(func(x): return x is Dictionary and str(x.get("text", "")).contains("炸开")).size() == 1 and _badge(lg, e[0]) == "伤口 5", _rows(l, a, 2078).size())
	lg.recast = false
	# 目标倒下：伤口作废
	_kill(e[0])
	XTianqiWeakAffix.root_begin(lg, a, {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	_check("w55_dead_gone", not XTianqiWeakMarks.has(lg, a, "w55", e[0]) and not B._sums(lg, a).has(e[0]))
	lg.end_battle(0)


# ---- 66 娜莎 ----
func _w66() -> void:
	var h := _hero("w66")
	var lg: RollLogic = h[0]
	var a: XActor = h[1]
	var e: Array = h[2]
	var l := _act(lg, a, 4508, e[1])
	var r := _rows(l, a, 4508)
	var w := XTianqiSkills.formula(a, e[1], XDB.rec("Skills", 4508)) / XTianqiSkills.level_scale(a) / a.mat
	_check("w66_arcs", _idx(lg, r) == [1, 1, 1, 0, 2] and absf(_coef(a, r[0], "mat") - 0.9 * w) < 0.01 and absf(_coef(a, r[3], "mat") - 1.5 * w) < 0.01, [_idx(lg, r), r.map(func(x): return _coef(a, x, "mat")), w])
	# 传到麻痹的：弹回主目标
	lg._state_add(e[2], 10852)
	_check("w66_numb_on", B.numb(e[2]))
	r = _rows(_act(lg, a, 4508, e[1]), a, 4508)
	_check("w66_back", _idx(lg, r) == [1, 1, 1, 2, 0, 1] and absf(_coef(a, r[5], "mat") - 0.6 * w) < 0.01, [_idx(lg, r), r.map(func(x): return _coef(a, x, "mat"))])
	# 麻痹的那名躲开了传电：不弹（小A P2-2①）；躲的是没麻痹的，照弹
	lg.dodger = e[2]
	_check("w66_back_needs_hit", _idx(lg, _rows(_act(lg, a, 4508, e[1]), a, 4508)) == [1, 1, 1, 0], _idx(lg, _rows(_act(lg, a, 4508, e[1]), a, 4508)))
	lg.dodger = e[0]
	_check("w66_back_other_dodged", _idx(lg, _rows(_act(lg, a, 4508, e[1]), a, 4508)) == [1, 1, 1, 2, 1])
	lg.dodger = null
	# 传电途中敌人还手：还手那一下的元素效果照记（小A P2-2②）
	var hit_back := XDB.rec("Skills", 4508).duplicate()
	hit_back.scope = 1
	lg.answer = {"u": e[0], "skill": hit_back, "target": a}
	_act(lg, a, 4508, e[1])
	a.hp = a.mhp
	_check("w66_answer_counted", lg.answer_segs.size() == 2 and lg.answer_segs[1] == lg.answer_segs[0] + 1, lg.answer_segs)
	# 只有主目标麻痹：不弹
	lg._state_remove(e[2], 10852)
	lg._state_add(e[1], 10852)
	_check("w66_main_numb", _idx(lg, _rows(_act(lg, a, 4508, e[1]), a, 4508)) == [1, 1, 1, 0, 2])
	lg._state_remove(e[1], 10852)
	# 神雷落九天：有别人时没有 +10%，只剩一敌才有
	_learn2(a, [5450])
	r = _rows(_act(lg, a, 4508, e[1]), a, 4508)
	_check("w66_no_5450", absf(_coef(a, r[0], "mat") - 0.9 * w) < 0.01 and absf(_coef(a, r[3], "mat") - 1.5 * w) < 0.01, r.map(func(x): return _coef(a, x, "mat")))
	# 传电不判附加状态、不判雷属性麻痹；电球本身照判
	_learn2(a, [4536])
	var rolls := {"arc": 0, "ball": 0}
	var arc := B.arc_cast(a, 150)
	for i in 30:
		var n0: int = lg.random.count if "count" in lg.random else 0
		lg._push_states(a, arc, e[0], 1.0)
		rolls.arc += (1 if B.numb(e[0]) else 0) + ((lg.random.count if "count" in lg.random else 0) - n0)
	for i in 80:
		lg._push_states(a, XDB.rec("Skills", 4508), e[2], 1.0)
	rolls.ball = 1 if B.numb(e[2]) else 0
	_check("w66_arc_no_push", rolls.arc == 0 and rolls.ball == 1, rolls)
	for x in e:
		for sid in [10852, 10944, 100, 274, 2042, 2043]:
			lg._state_remove(x, sid)
	# 再次释放：重放电球，不再传。T826 的 can_recast_skill 见说明里有「召唤」就排除，电球术的说明正好写着「召唤雷之元素」，
	# 现在放不出第二遍；这里先钉住现状，再临时换掉说明，把重放那条路真跑一遍
	_recast_gear(a)
	lg.recast = true
	var rec := XDB.rec("Skills", 4508)
	_check("w66_recast_blocked_now", not XTianqiAffixBattle.can_recast_skill(lg, a, rec))
	var old_desc = rec.description
	rec.description = ""
	XTianqiWeakAffix._views.clear()
	var sp := _split(_act(lg, a, 4508, e[1]), a, 4508)
	rec.description = old_desc
	XTianqiWeakAffix._views.clear()
	var both := _idx(lg, sp[0] + sp[1])
	_check("w66_recast", not sp[1].is_empty() and both.count(1) == 6 and both.count(0) == 1 and both.count(2) == 1 and sp[1].filter(func(x): return is_same(x.target, e[1])).all(func(x): return absf(_coef(a, x, "mat") - 0.9 * w) < 0.01), [_idx(lg, sp[0]), _idx(lg, sp[1])])
	lg.recast = false
	a.equips[1] = null
	# 主目标被打倒：照传，不弹
	lg._state_add(e[0], 10852)
	for x in e:
		x.hp = x.mhp
	e[1].hp = 1.0
	r = _rows(_act(lg, a, 4508, e[1], false), a, 4508)
	_check("w66_main_dead", _idx(lg, r).count(0) == 1 and _idx(lg, r).count(2) == 1 and _idx(lg, r).back() != 1, _idx(lg, r))
	# 仅余一敌：原样
	_kill(e[1])
	_kill(e[2])
	r = _rows(_act(lg, a, 4508, e[0], false), a, 4508)
	_check("w66_single", _idx(lg, r) == [0, 0, 0] and not r[0].skill.has(XTianqiWeakAffix.SHAPE) and absf(_coef(a, r[0], "mat") - 1.1 * w) < 0.01, [_idx(lg, r), _coef(a, r[0], "mat"), w])
	lg.end_battle(0)


# ---- 90 艾琳 ----
func _w90() -> void:
	var h := _hero("w90")
	var lg: RollLogic = h[0]
	var a: XActor = h[1]
	var e: Array = h[2]
	var r := _rows(_act(lg, a, 10726, e[0]), a, 10726)
	_check("w90_no_intent", r.size() == 2 and not r[0].skill.has(XTianqiWeakAffix.SHAPE), r.size())
	var base := XTianqiSkills.formula(a, e[0], XDB.rec("Skills", 7451))
	r = _rows(_act(lg, a, 7451, e[0]), a, 7451)
	_check("w90_sword", r.map(func(x): return int(x.skill.damage.elementId)) == [8, 9, 1] and r.all(func(x): return _near(XTianqiSkills.formula(a, e[0], x.skill), base)), r.map(func(x): return x.skill.damage.elementId))
	_check("w90_badge", _badge(lg, a) == "三色剑意", _badge(lg, a))
	_act(lg, a, 7451, e[0])
	r = _rows(_act(lg, a, 10726, e[0]), a, 10726)
	_check("w90_weave", r.map(func(x): return int(x.skill.damage.elementId)) == [8, 9, 1] and r.map(func(x): return _coef(a, x)) == [3.0, 3.0, 2.0], [r.map(func(x): return x.skill.damage.elementId), r.map(func(x): return _coef(a, x))])
	_check("w90_spent", _badge(lg, a) == "" and _rows(_act(lg, a, 10726, e[0]), a, 10726).size() == 2)
	# 算招式本身的属性：弱点按原生那档
	var kinds := []
	for el in [8, 9]:
		var c := B._seg(B._copy(XDB.rec("Skills", 7451), "w90", {"n": 3}), {"el": el})
		kinds.append(int(XDamage.preview_detail(c, a, e[0], {"tianqi_logic": lg, "vars": lg.vars()}).element))
	_check("w90_native_element", kinds == [8, 9], kinds)
	_check("w90_db_clean", int(XDB.rec("Skills", 7451).damage.elementId) == 1 and int(XDB.rec("Skills", 10726).damage.elementId) == 8)
	# 没打中不留
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 7451))
	XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", 7451))
	XTianqiWeakAffix.reshape(lg, a, XDB.rec("Skills", 7451), [e[0]])
	XTianqiWeakAffix.root_end(lg)
	_check("w90_miss", _badge(lg, a) == "")
	# 再次释放光暗交织：照三段，剑意只用一份
	_recast_gear(a)
	_act(lg, a, 7451, e[0])
	lg.recast = true
	var sp := _split(_act(lg, a, 10726, e[0]), a, 10726)
	_check("w90_recast", sp[0].size() == 3 and sp[1].map(func(x): return int(x.skill.damage.elementId)) == [8, 9, 1] and _badge(lg, a) == "", [sp[0].size(), sp[1].size()])
	lg.recast = false
	lg.end_battle(0)


# ---- 91 宇智波·鼬 ----
func _w91() -> void:
	var h := _hero("w91")
	var lg: RollLogic = h[0]
	var a: XActor = h[1]
	var e: Array = h[2]
	var o := {"tianqi_logic": lg, "vars": lg.vars()}
	var l := _act(lg, a, 7472, e[0])
	_check("w91_first", _rows(l, a, 7472).size() == 15 and _badge(lg, a) == "待水龙 2" and not _rows(l, a, 7472)[0].skill.has(XTianqiWeakAffix.SHAPE), [_rows(l, a, 7472).size(), _badge(lg, a)])
	_act(lg, a, 7471, e[0])
	_check("w91_other_keeps", _badge(lg, a) == "待水龙 2")
	_next_turn(lg)
	_next_turn(lg)
	_check("w91_two_turns", _badge(lg, a) == "待水龙 0", _badge(lg, a))
	l = _act(lg, a, 7473, e[0])
	var r := _rows(l, a, 7473)
	var sh: Dictionary = r[0].skill.get(XTianqiWeakAffix.SHAPE, {})
	_check("w91_merge", r.size() == 15 and int(sh.get("main_pct", 0)) == 150 and int(sh.get("side_pct", 0)) == 50 and _texts(l).contains("双龙"), [r.size(), _texts(l)])
	var ms: Array = e.filter(func(x): return B._uid(x) == int(sh.get("main", 0)))
	var m: XEnemy = ms[0] if not ms.is_empty() else e[0]
	var side: XEnemy = e.filter(func(x): return x != m)[0]
	var ok := []
	for t in [m, side]:
		ok.append(snappedf(XDamage.preview_hit(r[0].skill, a, t, o) / XDamage.preview_hit(XDB.rec("Skills", 7473), a, t, o), 0.01))
	_check("w91_ratio", ok == [1.5, 0.5], ok)
	_check("w91_cold", m.is_state_affected(26) and not m.is_state_affected(10810) and int(m.state_turns.get(26, 0)) == int(side.state_turns.get(10810, -1)) and side.is_state_affected(10810) and not side.is_state_affected(26), [m.state_turns, side.state_turns])
	_check("w91_once", _badge(lg, a) == "")
	# 收束后重新计：下一条又是第一条
	l = _act(lg, a, 7472, e[0])
	_check("w91_restart", not _rows(l, a, 7472)[0].skill.has(XTianqiWeakAffix.SHAPE) and _badge(lg, a) == "待水龙 2")
	# 同一条龙：刷新，不收束
	_next_turn(lg)
	l = _act(lg, a, 7472, e[0])
	_check("w91_same_dragon", not _rows(l, a, 7472)[0].skill.has(XTianqiWeakAffix.SHAPE) and _badge(lg, a) == "待水龙 2")
	for i in 3:
		_next_turn(lg)
	_check("w91_expired", _badge(lg, a) == "" and not _rows(_act(lg, a, 7473, e[0]), a, 7473)[0].skill.has(XTianqiWeakAffix.SHAPE))
	_check("w91_wait_fire", _badge(lg, a) == "待火龙 2", _badge(lg, a))
	# 火龙后到：不动冰冷；再次释放照样 150／50，不当成新的一条
	for x in e:
		lg._state_remove(x, 26)
	_recast_gear(a)
	_act(lg, a, 7473, e[0])
	for x in e:
		lg._state_remove(x, 26)
	lg.recast = true
	l = _act(lg, a, 7472, e[0])
	var sp := _split(l, a, 7472)
	_check("w91_fire_last", sp[0].size() == 15 and sp[0][0].skill.has(XTianqiWeakAffix.SHAPE) and e.all(func(x): return not x.is_state_affected(26)))
	_check("w91_recast", sp[1].size() == 15 and sp[1][0].skill[XTianqiWeakAffix.SHAPE].main == sp[0][0].skill[XTianqiWeakAffix.SHAPE].main and _badge(lg, a) == "", [sp[1].size(), _badge(lg, a)])
	lg.recast = false
	a.equips[1] = null
	# 只剩一敌照样合流
	_act(lg, a, 7472, e[0])
	_kill(e[1])
	_kill(e[2])
	r = _rows(_act(lg, a, 7473, e[0], false), a, 7473)
	_check("w91_single", r.size() == 5 and int(r[0].skill.get(XTianqiWeakAffix.SHAPE, {}).get("main", 0)) == B._uid(e[0]), r.size())
	# 首领：平常的冰冷减半成 1 回合，合流加深的留 2 回合
	for id in [26, 10810]:
		lg._state_remove(e[0], id)
	e[0].boss_difficulty_boss = true
	_act(lg, a, 7473, e[0], false)
	var plain := int(e[0].state_turns.get(10810, 0))
	lg._state_remove(e[0], 10810)
	XTianqiWeakAffix.stock(lg, a, "w91").id = 0
	_act(lg, a, 7472, e[0], false)
	_act(lg, a, 7473, e[0], false)
	_check("w91_boss_cold", plain == 1 and e[0].is_state_affected(26) and not e[0].is_state_affected(10810) and int(e[0].state_turns.get(26, 0)) == 2, [plain, e[0].state_turns])
	# T945：原标记为假、只有启封首领判定认得出的首领一样
	lg._state_remove(e[0], 26)
	e[0].boss_difficulty_boss = false
	var rec: Dictionary = e[0].data().duplicate(true)
	rec["_qiyin_boss"] = true
	e[0].horseman = {"rec": rec, "knight": false}
	XTianqiWeakAffix.stock(lg, a, "w91").id = 0
	_act(lg, a, 7472, e[0], false)
	_act(lg, a, 7473, e[0], false)
	_check("w91_boss_cold_unflagged", e[0].is_state_affected(26) and int(e[0].state_turns.get(26, 0)) == 2, e[0].state_turns)
	lg.end_battle(0)
