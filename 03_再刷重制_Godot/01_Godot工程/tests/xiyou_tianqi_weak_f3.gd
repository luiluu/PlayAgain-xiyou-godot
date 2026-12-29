extends "res://tests/xiyou_tianqi_weak_b2.gd"
## 天启篇弱者专属词条样板复核（F3）：T826 起「再次释放」是整招重放，浸染（T839）默认开，这两样都是样板做完以后才有的。
## ① 整招重放（词条 recast、震印 5 件两条路）里：水门那 30% 照扣、只推一次；露茜不重复结清；魔雷不多蓄格；艾坤不多入库、不多传球；
##    投掷吃敌人反击合计最多 1 次；克洛什重放仍是单体。② 大玉螺旋丸不刻印；再动得到的飞雷神不再触发。
## ③ 反击坦（42）、护犊（86）：同一根里首放加重放都打中，只还手一次。④ 浸染开着：只扣反击招那 30%，本命法宝给的照留；五雷按 40% 换算。
## ⑤ F3 定的两处收法：42 反击后下一次投掷减半、86 每 2 回合最多追 1 次。
## 都走真实的 act；掷骰按名字定死，其余恒 0.5（必中、不暴击、无浮动差）。

const Q := preload("res://modes/xiyou/core/tianqi_qiyin_effects.gd")
const BRAND := 42
const ZHANG := 86
const KLOSS := 17
const RECAST := [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}]


class TagLogic extends XBattleLogic:
	var tags := {}
	func _float(tag := "") -> float:
		return float(tags.get(tag, 0.5))


func _run() -> void:
	XTianqiJinran.ENABLED = false
	XMessageBox.auto = true
	var cap := XTianqiCombat.ENEMY_CNT_MRF_CAP
	XTianqiCombat.ENEMY_CNT_MRF_CAP = false  # 敌人反击率按 100% 打，不受启封封顶影响
	for entry in ["affix", "zhen"]:
		_minato_recast(entry)
		if entry == "affix":  # 震印 5 件的再放只给伤害招，治疗招走不到
			_lucy_recast(entry)
		_molei_recast(entry)
		_aikun_recast(entry)
		_brand_throw_recast(entry)
		_kloss_recast(entry)
	XTianqiCombat.ENEMY_CNT_MRF_CAP = cap
	for entry in ["", "affix", "zhen"]:
		_brand_owe(entry)
	_zhang_every_turn()
	_same_root_counter_once()
	_jinran_on()
	XTianqiWeakAffix.test_entries.clear()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _logic(lineup: Array) -> XBattleLogic:
	seed(20261223)
	var s := _state(lineup)
	var lg := TagLogic.new()
	lg.tags = {"counter": 0.0, "tianqi_affix_recast": 0.99, "tianqi_skill_follow": 0.99}
	lg.setup(2, s, XBattleRandom.create(XRandomStream.hex64(1222)))  # 固定战斗随机种子：戴、不戴两场逐招可比
	for a in lg.actors:
		a.change_level(99)
		a.param_refresh()
	for e in lg.enemies:
		e.add_param(0, 1e12)
		e.param_refresh()
		e.recover_all()
	return lg


## 开一场：第一个人戴 key（空＝不戴），重放来源 affix＝词条再释放、zhen＝震印 5 件、空＝不重放
func _open(id: int, key: String, entry: String, skills: Array, mate_skills := []) -> Dictionary:
	var lg: TagLogic = _logic([id, 1, 2])
	var u: XActor = lg.state.actor(id)
	_learn(u, skills)
	if key != "":
		_on(key)
		_exclusive(u, key)
	if mate_skills.is_empty():
		_recast_gear(lg, u, entry)
	else:  # 重放来源给队友（开回合前就要穿好，震印在回合开始时上膛）
		_learn(lg.state.actor(1), mate_skills)
		_recast_gear(lg, lg.state.actor(1), entry)
	_fresh(lg)
	lg.turn = 3
	Q.start_turn(lg)
	XTianqiWeakAffix.turn_begin(lg)
	return {"lg": lg, "u": u, "e0": lg.enemies[0]}


func _recast_gear(lg: TagLogic, u: XActor, entry: String) -> void:
	u.keep_unequippable = true
	if entry == "affix":
		_wear_affix(u, RECAST)
		lg.tags["tianqi_affix_recast"] = 0.0
	elif entry == "zhen":
		var parts := ["head", "body", "hands", "waist", "legs"]
		for i in parts.size():
			var inst := XGear.create("armor", 1, lg.state)
			Q.mark(inst, {"kind": "set", "seal": "zhen", "part": parts[i], "true_seal": false})
			while u.equips.size() <= i + 1:
				u.equips.append(null)
			u.equips[i + 1] = inst
	u.param_mark_dirty()
	u.param_refresh()


func _close(k: Dictionary, key := "") -> void:
	k.lg.end_battle(0)
	if key != "":
		_off(key)


## 出手者 u 放的招 id，首放、重放各打出多少伤害：[首放, 重放…]
func _casts(logs: Array, u, id: int) -> Array:
	var out := [0.0]
	for l in logs:
		if not (l is Dictionary):
			continue
		if l.get("type") == "action" and is_same(l.get("user"), u) and bool(l.get("recast", false)):
			out.append(0.0)
		elif l.get("type") == "hit" and is_same(l.get("user"), u) and int(l.get("skill", {}).get("id", 0)) == id:
			out[-1] += float(l.get("hp", 0.0))
	return out


func _text_count(logs: Array, part: String) -> int:
	return _texts(logs).filter(func(x): return x.contains(part)).size()


# ---- 103 ----
func _minato_recast(entry: String) -> void:
	var got := {}
	for key in ["", "w103"]:
		var k := _open(MINATO, key, entry, [7089, 7091])
		var dmg: Dictionary = XDB.rec("Skills", 7089).damage  # 开局会重建技能记录，开场后再取
		var vari = dmg.get("variance", 0)
		dmg.variance = 0  # 浮动清零：比值才准
		var foes: Array = k.lg.alive(k.lg.enemies)
		k.lg.next_order = foes + k.lg.actors.duplicate()
		var logs := _act(k.lg, k.u, 7089)
		var row := {"casts": _casts(logs, k.u, 7089), "say": _text_count(logs, "黄色闪光")}
		if key == "":
			row.again = _casts(_act(k.lg, k.u, 7089), k.u, 7089)
		else:
			row.push = XTianqiWeakAffix.turn_count(k.lg, k.e0, "w103_push")
			row.clean = XTianqiWeakAffix.cut.is_empty()
			# 再动得到的飞雷神（同一回合又轮到他）：全额、不推
			var nxt: Array = k.lg.next_order.duplicate()
			k.lg.current_order.push_front(k.u)
			logs = _act(k.lg, k.u, 7089)
			row.again = _casts(logs, k.u, 7089)
			row.again_say = _text_count(logs, "黄色闪光")
			row.again_same = k.lg.next_order == nxt
			# 大玉螺旋丸：首放、重放都不刻印、不推、不扣伤害
			_next_turn(k.lg)
			for e in foes:
				e.remove_state(10830)
			nxt = k.lg.next_order.duplicate()
			logs = _act(k.lg, k.u, 7091)
			row.big = _casts(logs, k.u, 7091)
			row.big_say = _text_count(logs, "黄色闪光")
			row.big_mark = foes.any(func(e): return e.state_ids.has(10830))
			row.big_same = k.lg.next_order == nxt
			row.big_used = XTianqiWeakAffix.turn_count(k.lg, k.u, "w103")
		dmg.variance = vari
		got[key] = row
		_close(k, key)
	var off: Array = got[""].casts
	var on: Array = got.w103.casts
	_check("minato_replay_cut_%s" % entry, off.size() == 2 and on.size() == 2 and range(2).all(func(i): return off[i] > 0.0 and absf(on[i] / off[i] - 0.7) < 0.04), [off, on])
	_check("minato_replay_push_once_%s" % entry, got.w103.say == 1 and got.w103.push == 1 and got.w103.clean, got.w103)
	_check("minato_extra_action_plain_%s" % entry, got.w103.again_say == 0 and got.w103.again_same and absf(got.w103.again[0] / got[""].again[0] - 1.0) < 0.05, [got.w103.again, got[""].again])
	_check("minato_big_rasengan_no_mark_%s" % entry, got.w103.big[0] > 0.0 and got.w103.big_say == 0 and not got.w103.big_mark and got.w103.big_same and got.w103.big_used == 0, got.w103)


# ---- 31 ----
func _lucy_recast(entry: String) -> void:
	var k := _open(LUCY, "w31", entry, [623])
	var lg: TagLogic = k.lg
	XTianqiWeakAffix._store(lg)["regen_src"] = {}
	for a in lg.actors:
		a.add_state(55)
		a.state_turns[55] = 3
		XTianqiWeakAffix._store(lg).regen_src[a] = k.u
		a.hp = maxf(1.0, a.mhp * 0.1)
	_fresh_mp(k.u)
	var logs := lg.act(k.u, XDB.rec("Skills", 623), null)
	var casts := logs.filter(func(l): return l is Dictionary and l.get("type") == "action" and bool(l.get("recast", false))).size()
	var per: Array = lg.actors.map(func(a): return _text_count(logs, "催花：%s 的持续回复立即结算" % a.display_name()))
	_check("lucy_replay_settle_once_%s" % entry, casts == (0 if entry == "affix" else 1) and per.all(func(n): return n == 1), [casts, per, _texts(logs)])
	_close(k, "w31")


# ---- 23 ----
func _molei_recast(entry: String) -> void:
	var k := _open(MOLEI, "w23", entry, [327, 5083])
	var ns := []
	var falls := 0
	var casts := []
	for i in 3:
		XTianqiSkills._fstore(k.lg).used.erase(k.u)
		k.lg.turn += 3  # 震印 5 件每 3 回合一次
		Q.start_turn(k.lg)
		XTianqiWeakAffix.turn_end(k.lg)
		XTianqiWeakAffix.turn_begin(k.lg)
		var logs := _act(k.lg, k.u, 327, k.e0)
		casts.append(_casts(logs, k.u, 327).size())
		ns.append(int(XTianqiWeakAffix.stock(k.lg, k.u, "w23").get("n", -1)))
		falls += _actions(logs, k.u, 533)
	_check("molei_replay_no_extra_gauge_%s" % entry, casts == [2, 2, 2] and ns == [1, 2, 0] and falls == 1, [casts, ns, falls])
	_close(k, "w23")


# ---- 3 ----
func _aikun_recast(entry: String) -> void:
	var k := _open(AIKUN, "w3", entry, [506, 1235, 3514])
	k.lg.tags["tianqi_skill_follow"] = 0.0
	var logs := _act(k.lg, k.u, 506, k.e0)
	_check("aikun_replay_stock_once_%s" % entry, _casts(logs, k.u, 506).size() == 2 and int(XTianqiWeakAffix.stock(k.lg, k.u, "w3").get("n", 0)) == 3 and _text_count(logs, "球来蓄势") == 1 and _actions(logs, k.u, 4370) == 0, [_casts(logs, k.u, 506), int(XTianqiWeakAffix.stock(k.lg, k.u, "w3").get("n", 0)), _texts(logs)])
	_close(k, "w3")
	# 队友那一根带重放：传球仍只 1 次、只扣 1 个
	k = _open(AIKUN, "w3", entry, [506, 1235, 3514], [188])
	var mate: XActor = k.lg.state.actor(1)
	XTianqiWeakAffix.stock(k.lg, k.u, "w3").n = 3
	logs = _act(k.lg, mate, 188, k.e0)
	_check("aikun_mate_replay_pass_once_%s" % entry, _casts(logs, mate, 188).size() == 2 and _text_count(logs, "艾坤传球！") == 1 and int(XTianqiWeakAffix.stock(k.lg, k.u, "w3").get("n", 0)) == 2, [_casts(logs, mate, 188), int(XTianqiWeakAffix.stock(k.lg, k.u, "w3").get("n", 0)), _texts(logs)])
	_close(k, "w3")


# ---- 42 投掷打反击怪 ----
func _brand_throw_recast(entry: String) -> void:
	var k := _open(BRAND, "w42", entry, [1159, 1162, 3710])
	var d: Dictionary = k.e0.data()
	var keep: Array = d.get("traits", [])
	d["traits"] = keep.filter(func(t): return not (int(t.code) == 22 and int(t.dataId) == 6)) + [{"code": 22, "dataId": 6, "value": 1.0}]
	k.e0.param_mark_dirty()
	k.e0.param_refresh()
	var logs := _act(k.lg, k.u, 1159, k.e0)
	var cnt := logs.filter(func(l): return l is Dictionary and l.get("type") == "counter" and is_same(l.get("target"), k.u)).size()
	d["traits"] = keep
	_check("brand_throw_replay_countered_once_%s" % entry, _casts(logs, k.u, 1159).size() == 2 and cnt == 1 and _text_count(logs, "受邀") == 1 and _text_count(logs, "半人马竞技场：%s 反击" % k.u.display_name()) == 0, [_casts(logs, k.u, 1159), cnt, _texts(logs)])
	_close(k, "w42")


# ---- 17 ----
func _kloss_recast(entry: String) -> void:
	var k := _open(KLOSS, "w17", entry, [188])
	var logs := _act(k.lg, k.u, 188, k.e0)
	var side := 0
	for e in k.lg.enemies:
		if not is_same(e, k.e0):
			side += _hits(logs, k.u, e)
	var c := _casts(logs, k.u, 188)
	_check("kloss_replay_single_%s" % entry, k.lg.enemies.size() >= 2 and c.size() == 2 and c[1] > 0.0 and side == 0, [c, side])
	_close(k, "w17")


# ---- 42 收力（F3 数值）：反击过，下一次投掷减半（连重放一起），用掉就清；没反击过不减 ----
func _brand_owe(entry: String) -> void:
	var k := _open(BRAND, "w42", entry, [1159, 1162])
	var ally: XActor = k.lg.state.actor(1)
	var got := []
	var badge := []
	for i in 4:  # 第 3 次投掷之前让敌人打一下（被引过来、吃反击）
		if i == 2:
			_fresh_mp(ally)
			ally.hp = ally.mhp
			k.u.hp = k.u.mhp
			var logs := _act(k.lg, k.e0, 1, ally)
			badge.append([_text_count(logs, "半人马竞技场：%s 反击" % k.u.display_name()), XTianqiWeakAffix.badges(k.lg, k.u)])
		k.lg.turn = 3 * (i + 2) - 1
		_next_turn(k.lg)
		Q.start_turn(k.lg)
		got.append(_casts(_act(k.lg, k.u, 1159, k.e0), k.u, 1159))
		badge.append(XTianqiWeakAffix.badges(k.lg, k.u))
	var n := 1 if entry == "" else 2
	var ok := got.all(func(c): return c.size() == n)
	for j in (n if ok else 0):
		ok = ok and absf(got[2][j] / got[1][j] - 0.5) < 0.02 and absf(got[3][j] / got[1][j] - 1.0) < 0.02
	_check("brand_owe_next_throw_half_%s" % ("plain" if entry == "" else entry), ok, got)
	_check("brand_owe_badge_%s" % ("plain" if entry == "" else entry), badge == [[], [], [1, ["收力"]], [], []], badge)
	_close(k, "w42")


# ---- 86：每回合都守、最多追 1 次；要扣了血才追 ----
func _zhang_every_turn() -> void:
	var k := _open(ZHANG, "w86", "", [5860, 5863])
	var a1: XActor = k.lg.state.actor(1)
	var rows := []
	for i in 8:
		var ward = XTianqiWeakB2.ward_of(k.lg, k.u)
		var chased := 0
		if i != 0:  # 第 1 回合没人挨打：不追
			var sk := XDB.rec("Skills", 1)
			XTianqiWeakAffix.root_begin(k.lg, k.e0, sk)
			XTianqiWeakAffix.note_hit(k.lg, k.e0, sk, ward if ward != null else a1, {"type": "hit", "hp": 1.0})
			chased = _text_count(XTianqiWeakAffix.root_end(k.lg), "追击")
		rows.append([ward != null, chased])
		_fresh(k.lg)
		_next_turn(k.lg)
	# 护盾全吸、0 伤害：不追、不占本回合次数（同原生护短的「扣了血」）；同一回合真掉血了照追
	_next_turn(k.lg)
	var zero := []
	for hp in [0.0, 1.0]:
		var sk0 := XDB.rec("Skills", 1)
		XTianqiWeakAffix.root_begin(k.lg, k.e0, sk0)
		XTianqiWeakAffix.note_hit(k.lg, k.e0, sk0, XTianqiWeakB2.ward_of(k.lg, k.u), {"type": "hit", "hp": hp})
		zero.append(_text_count(XTianqiWeakAffix.root_end(k.lg), "追击"))
	_check("zhang_shielded_no_chase", zero == [0, 1], zero)
	_check("zhang_chase_every_turn", rows == [[true, 0], [true, 1], [true, 1], [true, 1], [true, 1], [true, 1], [true, 1], [true, 1]], rows)
	_close(k, "w86")


# ---- 42／86：敌人同一根里首放加重放都打中，只还手一次 ----
func _same_root_counter_once() -> void:
	for row in [[BRAND, "w42", [1159, 1162], "半人马竞技场：%s 反击"], [ZHANG, "w86", [5860, 5863], "太极宗师：%s 追击"]]:
		var k := _open(row[0], row[1], "", row[2])
		var hit: XActor = k.u
		if row[0] == ZHANG:
			hit = XTianqiWeakB2.ward_of(k.lg, k.u)
		else:
			XTianqiWeakAffix.mark_guide(k.lg, k.e0, k.u, "w42")
		var sk := XDB.rec("Skills", 1)
		XTianqiWeakAffix.root_begin(k.lg, k.e0, sk)
		XTianqiWeakAffix.note_hit(k.lg, k.e0, sk, hit, {"type": "hit", "hp": 1.0})
		XTianqiWeakAffix.set_kind(k.lg, XTianqiWeakAffix.FOLLOW)  # 震印那条重放在 FOLLOW 里
		XTianqiWeakAffix.note_hit(k.lg, k.e0, sk, hit, {"type": "hit", "hp": 1.0})
		XTianqiWeakAffix.push_kind(k.lg, XTianqiWeakAffix.RECAST)  # 词条那条重放在 RECAST 里
		XTianqiWeakAffix.note_hit(k.lg, k.e0, sk, hit, {"type": "hit", "hp": 1.0})
		XTianqiWeakAffix.pop_kind(k.lg)
		var n := XTianqiWeakAffix.hits_on(XTianqiWeakAffix._frame(k.lg), hit)
		var logs := XTianqiWeakAffix.root_end(k.lg)
		_check("%s_replay_one_strike_back" % row[1], n == 1 and _text_count(logs, row[3] % k.u.display_name()) == 1, [n, _texts(logs)])
		_close(k, row[1])


# ---- 浸染开着（正式局面）：入队自带本命法宝 ----
func _jinran_on() -> void:
	XTianqiJinran.ENABLED = true
	var k := _open(BRAND, "", "", [1159, 1162])
	var raw: float = k.u.xparam(6)
	_on("w42")
	_exclusive(k.u, "w42")
	var cut := XTianqiWeakB2.counter_cut(k.lg, k.u)
	_check("jinran_brand_only_cuts_own_30", is_equal_approx(raw, 0.4) and is_equal_approx(k.u.xparam(6) - cut, 0.1), [raw, k.u.xparam(6), cut])
	_close(k, "w42")
	k = _open(MOLEI, "w23", "", [327, 5083])
	k.u.param_refresh()
	var cands := XTianqiSkills._follow_of(k.u, XDB.rec("Skills", 327))
	XTianqiWeakAffix.stock(k.lg, k.u, "w23").n = 2
	XTianqiWeakAffix.root_begin(k.lg, k.u, XDB.rec("Skills", 327))
	XTianqiWeakAffix._frame(k.lg).main = k.e0
	var w := XTianqiWeakB2.thunder(k.lg, k.u, cands, false)
	XTianqiWeakAffix.root_end(k.lg)
	_check("jinran_molei_pct_120", not (w.fall as Array).is_empty() and int(w.fall[1]) == 120, [cands.map(func(c): return [c[0].id, c[1]]), (w.fall as Array).slice(1, 2)])
	_close(k, "w23")
	XTianqiJinran.ENABLED = false
