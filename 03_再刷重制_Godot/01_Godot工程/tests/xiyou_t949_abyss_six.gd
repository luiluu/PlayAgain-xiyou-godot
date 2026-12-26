extends Node
## T949 深渊六式的获取途径（XTianqiAbyssSix）。
## 一、六层未知存在各掉对应一本，别的图、别的敌群不掉；五档难度面板一样；连空递增、出了归零；有书或有人学会就不掷也不计数；
## 二、真打一场（grant）能进背包，26 层和深渊武器各掷各的；三、存读档后计数、已学、下一次的结果都不变；
## 四、人族首领按层开页，扣费正好 150／100，旧双号不上架；五、12 本被动占秘籍格；六、追加段没学强化不放、学了才放、封印后又不放，附带状态同理；
## 七、黯灭幻影没有再动再释放；八、文字没有教派字样；九、开关关掉、西游档零改动。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const S := preload("res://modes/xiyou/core/tianqi_abyss_six.gd")
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
## 层 → [图, 主动书, 主动招, 强化书, 强化, 附带书, 附带, 附带挂的状态, 状态挂给谁, 基础段数, 学了强化多几段]（只有一只敌人时）
const WANT := {
	13: [152, 2457, 6186, 2463, 6192, 2488, 6206, 1009, "foe"],
	15: [160, 2458, 6187, 2465, 6194, 2489, 6207, 1010, "team"],
	20: [176, 2459, 6188, 2467, 6196, 2490, 6208, 1011, "foe"],
	22: [141, 2460, 6189, 2469, 6198, 2491, 6209, 1012, "team"],
	24: [177, 2461, 6190, 2471, 6200, 2492, 6210, 1013, "team"],
	26: [223, 2462, 6191, 2473, 6202, 2493, 6211, 1014, "foe"],
}
var results: Array = []
var kit


class Det extends XBattleLogic:
	func _float(reason: String) -> float:
		match reason:
			"hit", "add_state":
				return 0.0
			"evade", "critical", "counter":
				return 0.9999
		return super._float(reason)


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _state(diff := "jianxian") -> XState:
	var s: XState = Kit.new_game(diff)
	s.actor_max_level = 80
	for a in s.members():
		a.change_level_mv(60)
		a.recover_all()
	return s


func _art(floor_no: int) -> Dictionary:
	return S.data().arts.filter(func(a): return int(a.floor) == floor_no)[0]


## 一直掷到出，最多 n 次；返回第几次出的（0＝没出）
func _until(s: XState, art: Dictionary, n := 200) -> int:
	for i in n:
		if not S.drops(s, int(art.troops[0]), 1.0).is_empty():
			return i + 1
	return 0


func _drops() -> void:
	var panel := []
	for diff in DIFFS:
		var s := _state(diff)
		panel.append(S.chance(XTianqiDrop.half_mult(s)))
		for f in WANT:
			var art := _art(f)
			var bad := []
			for t in art.troops:
				s.map_id = int(art.map)
				XTianqiDrop.store(s).pity.erase(S.pity_key(art))
				var got := []
				for i in 200:
					got = S.drops(s, int(t), 1.0)
					if not got.is_empty():
						break
				if got.size() != 1 or int(got[0].id) != int(WANT[f][1]) or int(got[0].kind) != 1 or int(art.map) != int(WANT[f][0]):
					bad.append([t, got])
			_check("%s_%d层掉对应一本" % [diff, f], bad.is_empty(), bad)
	_check("难度不改概率", panel.all(func(p): return is_equal_approx(p, panel[0]) and p >= 0.03 and p <= 0.06), panel)
	var s2 := _state()
	var before: int = XTianqiDrop.store(s2).pity.size()
	var leak := []
	for art in S.data().arts:
		for m in [37, 50, 51, 161, 162, 164, 167, 174, 210, 211, 22, 121, 175, 4]:  # 别的深渊图、别层未知存在、大厅
			s2.map_id = m
			for i in 40:
				leak.append_array(S.drops(s2, int(art.troops[0]), 1.0))
		s2.map_id = int(art.map)
		for i in 40:
			leak.append_array(S.drops(s2, 767, 1.0) + S.drops(s2, 661, 1.0))  # 同图的研究员、主席
	_check("别层别图别的敌群不掉也不计数", leak.is_empty() and XTianqiDrop.store(s2).pity.size() == before, leak.size())
	# 递增、归零、每层一份
	var a13 := _art(13)
	s2.map_id = 152
	var n := 0
	while S.drops(s2, 454 if n % 2 == 0 else 455, 1.0).is_empty() and n < 200:
		n += 1
		if n == 3:
			_check("13层两只共用一份计数", XTianqiDrop.signature_fails(s2, S.pity_key(a13)) == 3)
	_check("出了归零", n < 200 and XTianqiDrop.signature_fails(s2, S.pity_key(a13)) == 0, n)
	_check("连空越来越容易", XTianqiDrop.signature_chance(0.03, 20, true) > XTianqiDrop.signature_chance(0.03, 0, true) * 20)
	# 长期平均约等于面板
	var hits := 0
	for i in 20000:
		hits += S.drops(s2, 454, 1.0).size()
	_check("长期平均约 3%", absf(hits / 20000.0 - 0.03) < 0.004, hits / 20000.0)
	# 有书／学会后不掷
	var total: int = int(XTianqiDrop.store(s2).pity[S.pity_key(a13)][1])
	s2.gain_item(2457, 1)
	_check("预览：有书就不列", S.preview_rows(s2, 539).is_empty())
	for i in 100:
		S.drops(s2, 454, 1.0)
	_check("背包有书不占掉落", int(XTianqiDrop.store(s2).pity[S.pity_key(a13)][1]) == total)
	s2.gain_item(2457, -1)
	_check("预览列在未知存在身上", S.preview_rows(s2, 539).size() == 1 and XTianqiDrop.troop_rows(s2, 539).any(func(r): return int(r.id) == 2457 and int(r.kind) == 1) and S.preview_rows(s2, 584).size() == 1 and int(S.preview_rows(s2, 584)[0].id) == 2458)
	s2.members()[1].learn_skill(6186)
	for i in 100:
		S.drops(s2, 454, 1.0)
	_check("有人学会不占掉落", int(XTianqiDrop.store(s2).pity[S.pity_key(a13)][1]) == total)


func _battle_and_save() -> void:
	var s := _state()
	for f in [13, 26]:
		var art := _art(f)
		s.map_id = int(art.map)
		# 推到下一次必出
		XTianqiDrop.store(s).pity[S.pity_key(art)] = [5000, 5000]
		var lg := XBattleLogic.new()
		lg.setup(int(art.troops[0]), s, XBattleRandom.create("0000000000000949"))
		for e in lg.enemies:
			e.hp = 0
			e.add_state(1)
		var r := lg.rewards()
		_check("%d层只掷一次" % f, lg.rewards().drops.filter(func(d): return int(d.kind) == 1 and int(d.id) == int(WANT[f][1])).size() == 1 and int(XTianqiDrop.store(s).pity[S.pity_key(art)][1]) == 5001)
		lg.grant(r)
		_check("%d层打赢进背包" % f, s.item_count(int(WANT[f][1])) == 1, r.drops)
	# 26 层和深渊武器各掷各的：带不带这一掷，怪身上的掉落逐条相同
	var seen := []
	for on in [true, false]:
		S.ENABLED = on
		var s2 := _state()
		s2.orb_seed = 949
		XTianqiDrop.store(s2).seed = 949
		s2.map_id = 223
		var rows := []
		for k in 12:
			var lg2 := XBattleLogic.new()
			lg2.setup(647, s2, XBattleRandom.create("00000000000%05d" % k))
			rows.append(lg2.drops_of(lg2.enemies[0]).map(func(d): return [int(d.kind), int(d.get("id", 0))]))
			lg2.rewards()
		seen.append(JSON.stringify(rows))
	S.ENABLED = true
	_check("26层不挤掉深渊武器的掷法", seen[0] == seen[1], seen)
	# 存读档
	var s3 := _state()
	var a15 := _art(15)
	s3.map_id = 160
	for i in 7:
		if not S.drops(s3, 470, 1.0).is_empty():
			break
	var row: Array = XTianqiDrop.store(s3).pity[S.pity_key(a15)].duplicate()
	var who: int = s3.party[0]
	s3.actor(who).learn_skill(6188)
	s3.actor(who).learn_skill(6196)
	XState.current = s3
	kit.save()
	var back: XState = kit.reload()
	var row2: Array = XTianqiDrop.store(back).pity[S.pity_key(a15)]
	back.map_id = 160
	s3.map_id = 160
	var seq_a := range(80).map(func(_i): return S.drops(back, 470, 1.0).size())
	back = kit.reload()
	back.map_id = 160
	var seq_b := range(80).map(func(_i): return S.drops(back, 470, 1.0).size())
	_check("读档计数不变、重掷结果相同", int(row[0]) == int(row2[0]) and int(row[1]) == int(row2[1]) and seq_a == seq_b and seq_a.has(1), [row, row2])
	_check("读档已学不变", back.actor(who).skill_ids.has(6188) and back.actor(who).skill_ids.has(6196) and XTianqiSecrets.occupies_slot(6196) and S.owned(back, _art(20)))


func _shop() -> void:
	var s := _state()
	s.map_id = 4
	var bad := []
	for v in range(1, 32):
		s.set_variable(20, v)
		var ids := XTianqiSecrets.ev54_tab_goods(s, "abyss").map(func(g): return int(g[1]))
		var want := []
		for f in WANT:
			if v >= f:
				want.append_array([WANT[f][3], WANT[f][5]])
		var menu := XTianqiSecrets.ev54_menu(s).any(func(o): return str(o[0]) == "深渊秘传")
		if ids != want or menu != (v >= 13) or not XTianqiSecrets.ev54_tab_goods(s, "gongfa_t1").all(func(g): return not want.has(int(g[1]))):
			bad.append([v, ids])
	_check("货架按 13、15、20、22、24、26 层开页，旧双号不上架", bad.is_empty(), bad)
	var price_bad := []
	for f in WANT:
		for p in [[WANT[f][3], 150], [WANT[f][5], 100]]:
			var sr := XItemMarks.sell_rewards(XDB.rec("Items", int(p[0])))
			if sr.buy_items != {2530: int(p[1])} or not sr.buy_vars.is_empty() or int(XDB.rec("Items", int(p[0])).price) != 0:
				price_bad.append([p, sr])
	_check("只收人道意志碎片，强化 150、附带 100", price_bad.is_empty(), price_bad)
	# 真开店买：扣费
	s.gain_item(2530, 260 - s.item_count(2530))
	s.gold = 777
	XState.current = s
	var shop := XShop.new()
	shop.setup(XTianqiSecrets.ev54_tab_goods(s, "abyss"), false)
	add_child(shop)
	await get_tree().process_frame
	var data := shop._buy_data()
	var boost: Dictionary = data.filter(func(e): return int(e.gid) == 2463)[0]
	var attach: Dictionary = data.filter(func(e): return int(e.gid) == 2488)[0]
	_check("商店列 12 本，够碎片才买得起", data.size() == 12 and shop._buy_enabled(boost) and shop._buy_enabled(attach), data.size())
	for e in [boost, attach]:  # 走商店自己的确定键：选中 → 数量窗 → 付款
		shop._mode = "buy"
		shop._buy_index = data.find(e)
		shop._ok()
		shop._number = 1
		shop._ok()
	_check("买两本正好扣 250 碎片、不扣钱", s.item_count(2530) == 10 and s.gold == 777 and s.item_count(2463) == 1 and s.item_count(2488) == 1, [s.item_count(2530), s.gold, s.item_count(2463), s.item_count(2488)])
	shop._drop_cache()
	_check("碎片不够买不了", not shop._buy_enabled(shop._buy_data()[0]))
	shop.queue_free()


func _hits(s: XState, a: XActor, id: int) -> Dictionary:
	var lg := Det.new()
	lg.setup(454, s, XBattleRandom.create("0000000000000949"))
	for e in lg.enemies:
		e.add_param(0, 1e12)
		e.param_mark_dirty()
		e.hp = e.mhp
	for m in lg.actors:
		m.recover_all()
		m.tp = 100.0
		m.cooldowns.clear()
	var n := 0
	for x in lg.act(a, XDB.rec("Skills", id), lg.enemies[0]):
		if x is Dictionary and x.get("type") == "hit" and is_same(x.get("user"), a) and int(x.get("skill", {}).get("id", 0)) == id:
			n += 1
	return {"n": n, "foe": lg.enemies[0].state_ids.duplicate(), "team": lg.actors.map(func(m): return m.state_ids.duplicate())}


func _passives() -> void:
	for f in WANT:
		var w: Array = WANT[f]
		var s := _state("zhengdao")
		var a: XActor = s.members()[0]
		a.learn_skill(int(w[2]))
		var used := XTianqiSecrets.used_slots(a, s)
		var r0 := _hits(s, a, int(w[2]))
		var pub := func(r: Dictionary) -> bool:
			return (r.foe as Array).has(int(w[7])) if w[8] == "foe" else (r.team as Array).all(func(ids): return ids.has(int(w[7])))
		_check("%d层没学强化：六段、不挂附带状态" % f, r0.n == 6 and not pub.call(r0), r0)
		a.learn_skill(int(w[4]))
		_check("%d层强化占一格" % f, XTianqiSecrets.occupies_slot(int(w[4])) and XTianqiSecrets.used_slots(a, s) == used + 1)
		var r1 := _hits(s, a, int(w[2]))
		_check("%d层学了强化：八段" % f, r1.n == 8 and not pub.call(r1), r1)
		a.learn_skill(int(w[6]))
		_check("%d层附带占一格" % f, XTianqiSecrets.occupies_slot(int(w[6])) and XTianqiSecrets.used_slots(a, s) == used + 2)
		var r2 := _hits(s, a, int(w[2]))
		_check("%d层学了附带：挂状态" % f, r2.n == 8 and pub.call(r2), r2)
		# 封印：两本都不生效
		s.gold = 1e12
		var ok1 := XTianqiSecrets.ui_exec_action(s, a, "seal", int(w[4]))
		var ok2 := XTianqiSecrets.ui_exec_action(s, a, "seal", int(w[6]))
		var r3 := _hits(s, a, int(w[2]))
		_check("%d层封印后追加段和状态都没有" % f, ok1 and ok2 and r3.n == 6 and not pub.call(r3), [ok1, ok2, r3])
		# 旧双号单独学了也不多段
		var b: XActor = s.members()[1]
		b.learn_skill(int(w[2]))
		b.learn_skill(int(w[4]) + 1)
		_check("%d层旧双号不多段" % f, _hits(s, b, int(w[2])).n == 6)
	# 叠加：同一个人学两招的强化，招式增伤各管各的，系别增伤相加
	var s2 := _state("zhengdao")
	var c: XActor = s2.members()[0]
	c.learn_skill(6192)
	c.learn_skill(6200)
	var elem := c.passive_values("passiveELUP01").map(func(v): return str(v))
	_check("物理两本强化：物理各 +10%，招式增伤各管各的", elem.filter(func(v): return v.begins_with("10")).size() == 2 and c.passive_values("SkillPass6186").size() == 1 and c.passive_values("SkillPass6190").size() == 1, [elem, c.passive_values("SkillPass6186")])
	# 黯灭幻影：挂上后没有再动、再释放
	c.learn_skill(6210)
	c.add_state(1013)
	var plain: XActor = s2.members()[1]
	_check("黯灭幻影不给再动再释放", c.action_plus_set() == plain.action_plus_set() and c.passive_values("AgainUseAll").is_empty() and not (XDB.rec("States", 1013).traits as Array).any(func(t): return int(t.code) == 61), [c.action_plus_set(), plain.action_plus_set()])


func _texts() -> void:
	var s := _state()
	XState.current = s
	var bad := []
	var re := RegEx.create_from_string("天道使者|求道者|教派|天道之力|研究日志|肝帝积分|×?40|必中")
	for f in WANT:
		for k in [1, 3, 5]:
			var it := XDB.rec("Items", int(WANT[f][k]))
			if re.search(str(it.note) + str(it.description)) != null or not str(it.note).contains(str(f) + " 层"):
				bad.append([it.name, it.note])
		for k in [2, 4, 6]:
			var sk := XDB.rec("Skills", int(WANT[f][k]))
			var shown := str(sk.description) + "".join(Array(str(sk.note).split("\n")).filter(func(l): return l.begins_with("<pos")))
			if re.search(shown) != null:
				bad.append([sk.name, shown])
	_check("书和技能说明没有教派字样和原版旧数", bad.is_empty(), bad)


func _off() -> void:
	S.ENABLED = false
	var s := _state()
	s.map_id = 152
	s.set_variable(20, 30)
	var none := range(100).all(func(_i): return S.drops(s, 454, 1.0).is_empty())
	_check("开关关掉：不掉、不上架、说明回原版", none and XTianqiSecrets.ev54_tab_goods(s, "abyss").is_empty() and str(XDB.rec("Items", 2463).note).contains("+300%"))
	S.ENABLED = true
	var x := XState.new()
	XState.current = x
	x.map_id = 152
	x.set_variable(20, 30)
	var a := x.actor(1)
	a.skill_ids.append_array([6186, 6192])
	var raw: Array = XDB.table("Items")
	var same := true
	for id in range(2457, 2475) + range(2488, 2494):
		same = same and is_same(XDB.rec("Items", id), raw[id])
	var raw_sk: Array = XDB.table("Skills")
	var sk_same := range(6186, 6212).all(func(id): return str(XDB.rec("Skills", id).note) == str(raw_sk[id].note) and str(XDB.rec("Skills", id).description) == str(raw_sk[id].description))
	var seq := XActionSequence.create(null, a, raw_sk[6186], [])
	_check("西游档：书和技能逐条原样", same and sk_same, [same, sk_same])
	_check("西游档：不掉、不上架、预览没有、存档不长东西", S.drops(x, 454, 1.0).is_empty() and S.shelf(x, "abyss", 30).is_empty() and S.preview_rows(x, 539).is_empty() and not x.flags.has("tianqi"))
	_check("西游档：学过就算学过", seq._knows(a, 6192) and not seq._knows(a, 6193))


func _run() -> void:
	kit = Kit.new("xiyou_t949_abyss_six")
	_drops()
	_battle_and_save()
	await _shop()
	_passives()
	_texts()
	_off()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
