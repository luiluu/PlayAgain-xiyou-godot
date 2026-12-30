extends Node
## 【cc·T771·未经审查】启封撤专武（XTianqiWeaponRework）：
## 1) 零产出：发放总闸、掉落行、配方、商店、初始装备、招募、事件、刻印，W93 与普通武器照给；
## 2) 一护剧情：Map043／045／116／213／234 的真实事件页一路跑完，全程没有斩月，变量／自开关／物品照样推进；
## 3) 12 名角色装普通武器时招牌机制生效；旧专武增伤钩子清零；
## 4) 技能 10455、旧吸取、七印刻印停用；5) 西游档零变化；开关回退。

var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", str(detail).left(900))


## 地图事件解释器：文字、选项一律往下走，战斗算赢；别的宿主指令（传送、音效、渐变…）跳过
class Ev extends MVEventCore:
	var map := 0
	var ev := 0
	var texts := []
	var popups := []
	var fought := []

	func _init(m: int, e: int, commands: Array) -> void:
		map = m
		ev = e
		list = commands

	func _map_id() -> int:
		return map

	func _event_id() -> int:
		return ev

	func _notice(_t: String) -> void:
		pass

	func _treasure_popup(rec: Dictionary, n: int) -> void:
		popups.append([int(rec.get("id", 0)), n])

	func _make_child(commands: Array) -> MVEventCore:
		return Ev.new(map, ev, commands)

	func _execute_env(c: Dictionary):
		if int(c.code) == 301:
			fought.append(int(c.parameters[1]))
			_branch[int(c.indent)] = 0
		return null

	func go() -> void:
		max_steps = 5000
		for i in 500:
			var r := advance()
			if r.kind == "done":
				return
			if r.has("msg"):
				texts.append("\n".join(r.msg.get("lines", [])))
			waiting_frame().resume(0)


func _tq(lineup: Array, level := 40) -> XState:
	var s := XTianqi.start_new_game(3, "lianyu", lineup)
	XTianqi.take_pending()
	for id in lineup:
		if not s.party.has(int(id)):
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	s.battle_slots = [0, 0, 0, 0]
	for i in mini(4, lineup.size()):
		s.battle_slots[i] = int(lineup[i])
	s.set_variable(20, 25)
	s.map_id = 4
	XState.current = s
	for id in lineup:
		s.actor(id).change_level(level)
		s.actor(id).refresh_passive()
		s.actor(id).recover_all()
	return s


func _xy(ids: Array, level := 40) -> XState:
	var s := XState.new_game_blank()
	XState.current = s
	XState._become_current(s)
	s.difficulty = 9
	s.party = []
	for id in ids:
		s.actor(id)
		s.party.append(id)
		s.actor(id).change_level(level)
		s.actor(id).refresh_passive()
	return s


func _has(s: XState, base: int) -> bool:
	return s.gear.any(func(e): return e.kind == "weapon" and int(e.base) == base)


func _retired_anywhere(s: XState) -> Array:
	var out := []
	for e in s.gear:
		if XTianqiWeaponRework.retired(str(e.get("kind", "")), int(e.get("base", 0))):
			out.append(int(e.base))
	for a in s.actors.values():
		for e in a.equips:
			if e is Dictionary and XTianqiWeaponRework.retired(str(e.get("kind", "")), int(e.get("base", 0))):
				out.append([a.actor_id, int(e.base)])
	return out


func _rec(m: int, e: int) -> Dictionary:
	for x in XDB.map(m).get("events", []):
		if x != null and int(x.id) == e:
			return x
	return {}


func _page(m: int, e: int) -> int:
	var ev := MVEvent.new()
	ev.map_id = m
	ev.event_id = e
	ev.data = _rec(m, e)
	var p := ev._find_page()
	ev.free()
	return p


## 按当前状态选页并跑完；返回 [页号, 解释器]
func _play(m: int, e: int) -> Array:
	var p := _page(m, e)
	if p < 0:
		return [p, null]
	var it := Ev.new(m, e, _rec(m, e).pages[p].list)
	it.go()
	return [p, it]


func _reload(on: bool) -> void:
	XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS = on
	XTianqiSkills.reload_table()


func _sources() -> void:
	var s := _tq([13, 148, 104, 179])
	var W := XTianqiWeaponRework.WEAPONS
	check("table_75", W.size() == 75 and not W.has(93), W.size())
	var all_real := W.all(func(i): return not XDB.rec("Weapons", i).is_empty())
	check("table_real_weapons", all_real)
	# 库里带「指定角色」的武器：除利姆露 93 外全在停产表里，一把不漏
	var miss := []
	for w in XDB.table("Weapons"):
		if w is Dictionary and XEquipment._req_actors_re.search(str(w.get("note", ""))) != null and not W.has(int(w.id)) and int(w.id) != 93 and int(w.id) < 10000:
			miss.append(int(w.id))
	check("table_covers_all_req_actors", miss.is_empty(), miss)
	for i in W:
		s.gain_gear("weapon", i, 1)
	check("gain_gear_blocked", _retired_anywhere(s).is_empty(), _retired_anywhere(s))
	s.gain_gear("weapon", 93, 1)
	s.gain_gear("weapon", 2, 1)
	s.gain_gear("armor", 52, 1)
	check("gain_gear_others_ok", _has(s, 93) and _has(s, 2) and s.gear.any(func(e): return e.kind == "armor" and int(e.base) == 52))
	for i in XTianqiWeaponRework.ITEMS:
		s.gain_item(i, 1)
	check("blueprints_blocked", XTianqiWeaponRework.ITEMS.all(func(i): return s.item_count(i) == 0))
	var known := XTianqiWeaponRework.RECIPES.filter(func(i): return XCrafting.known(s, {"id": i, "known": true, "result": {"type": "weapon", "id": 1}}))
	check("recipes_hidden", known.is_empty(), known)
	for i in XTianqiWeaponRework.RECIPES:
		XCrafting.learn(s, i)
	check("recipes_hidden_learned", XTianqiWeaponRework.RECIPES.all(func(i): return not XCrafting.known(s, {"id": i, "result": {"type": "weapon", "id": 1}})))
	# 初始装备：天虎令
	var w104 = s.actor(104).equips[0]
	check("start_weapon_104", w104 is Dictionary and int(w104.base) == XTianqiWeaponRework.PLAIN_WEAPON, w104)
	check("nobody_wears_retired", _retired_anywhere(s).is_empty(), _retired_anywhere(s))
	# 招募（流萤模块）
	var s2 := _tq([1])
	XTianqi._joining = true
	var lines: Array = XLiuying.recruit(s2)
	XTianqi._joining = false
	check("liuying_recruit", _retired_anywhere(s2).is_empty() and not lines.any(func(t): return str(t).contains("专属武器")) and (lines.is_empty() or lines.any(func(t): return str(t).contains("萨姆变身器"))), lines)
	# 全部招募公共事件里的专武指令
	for ce in [1706, 2502, 2508, 2510, 2511, 2512, 2513, 2514, 2515, 2516, 2518, 2519, 2521, 2522, 2523, 2524, 2525]:
		for c in XDB.rec("CommonEvents", ce).get("list", []):
			if int(c.code) == 127:
				var it := Ev.new(4, 1, [c, {"code": 0, "indent": 0, "parameters": []}])
				it.go()
				if XTianqiWeaponRework.WEAPONS.has(int(c.parameters[0])):
					check("ce_%d_no_popup" % ce, it.popups.is_empty(), it.popups)
	check("ce_recruit_none", _retired_anywhere(XState.current).is_empty())
	# 掉落：全部敌人一个不漏
	XState.current = s
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("0000000000000771"))
	var bad := []
	var seen := 0
	for en in XDB.table("Enemies"):
		if not en is Dictionary or str(en.get("name", "")).is_empty():
			continue
		var e := XEnemy.new()
		e.setup(int(en.id), 3)
		for r in lg.drop_chances(e, true):
			seen += 1
			if (int(r.kind) == 2 and W.has(int(r.id))) or (int(r.kind) == 1 and XTianqiWeaponRework.ITEMS.has(int(r.id))):
				bad.append([int(en.id), int(r.kind), int(r.id)])
	check("drops_none", bad.is_empty() and seen > 100, [seen, bad])
	# 商店：EV54 与其他地图里的
	s.set_variable(20, 31)
	var goods := XTianqiSecrets.ev54_tab_goods(s, "fabao")
	check("ev54_no_weapons", goods.size() == 12 and goods.all(func(g): return int(g[0]) == 2), goods)
	var labels := XTianqiSecrets.ev54_menu(s).map(func(x): return str(x[0]))
	check("ev54_renamed", labels.has("传承法宝") and not labels.any(func(t): return t.contains("专武")), labels)
	check("shop_filter", XTianqiWeaponRework.shop_goods(s, [[1, 2019, 0, 0], [2, 4543, 0, 0], [1, 93, 0, 0], [0, 252, 0, 0], [0, 1, 0, 0]]) == [[2, 4543, 0, 0], [1, 93, 0, 0], [0, 1, 0, 0]])
	# 狗灵儿开封失败：不白吃未开封的剑
	var it2 := Ev.new(139, 6, [{"code": 127, "indent": 0, "parameters": [1687, 0, 0, 1, false]}, {"code": 0, "indent": 0, "parameters": []}])
	it2.go()
	check("map139_fail_returns_sword", _has(s, 1577) and not _has(s, 1687) and it2.popups == [[1577, 1]], it2.popups)
	# 刻印：标记作废，没有效果、没有球
	check("engrave_off", XTianqiQiyinEffects.mark_of({"qiyin": {"kind": "engrave", "key": "x"}}).is_empty() and not XTianqiQiyinEffects.mark_of({"qiyin": {"kind": "weapon", "seal": "hei"}}).is_empty())
	# 旧吸取
	check("absorb_off", XActor.absorb_owners(76).is_empty() and not XActor.is_absorb_actor(152) and not s.actor(148).has_absorb_weapon())
	check("no_10455", not s.actors.values().any(func(a): return a.skills().any(func(k): return int(k.id) == 10455)))


func _ichigo() -> void:
	var s := _tq([148])
	# 真实入口：Map043 EV22 第 2 页（自开关 A）把 1568 置 1
	s.set_self_switch(43, 22, "A", true)
	var r := _play(43, 22)
	check("ichigo_43_22", s.variable(1568) == 1 and s.self_switch(43, 22, "B"), r[0])
	r = _play(43, 23)
	check("ichigo_43_23_wake", r[0] == 0 and s.variable(1570) == 1 and s.item_count(3053) == 1 and s.self_switch(43, 23, "A") and r[1].fought == [2015] and r[1].popups.all(func(p): return p[0] != 53), [r[0], r[1].popups])
	r = _play(43, 23)
	check("ichigo_43_23_after", r[0] == 1 and not "\n".join(r[1].texts).contains("斩月") and not "\n".join(r[1].texts).contains("刷孔"), r[1].texts)
	r = _play(45, 10)
	check("ichigo_45_10_bankai", r[0] == 0 and s.variable(1575) == 1 and s.item_count(3054) == 1 and s.self_switch(45, 10, "B"), r[0])
	r = _play(45, 10)
	check("ichigo_45_10_reward", r[0] == 1 and s.self_switch(45, 10, "A") and s.gear.any(func(e): return e.kind == "armor" and int(e.base) == 130) and "\n".join(r[1].texts).contains("做的好"), [r[0], r[1].texts])
	r = _play(45, 10)
	check("ichigo_45_10_after", r[0] == 2 and not "\n".join(r[1].texts).contains("斩月"), r[1].texts)
	# 卍解二：1576 由 Map116 EV13 给
	r = _play(116, 13)
	check("ichigo_116_13", s.variable(1576) == 1, [r[0], s.variable(1576)])
	s.set_variable(1576, 1)
	r = _play(213, 2)
	check("ichigo_213_2_bankai2", r[0] == 0 and s.variable(1577) == 1 and s.variable(1578) == 1 and s.item_count(3061) == 1, r[0])
	r = _play(213, 2)
	check("ichigo_213_2_reward", r[0] == 1 and s.self_switch(213, 2, "A") and "\n".join(r[1].texts).contains("做的好"), [r[0], r[1].texts])
	r = _play(213, 2)
	check("ichigo_213_2_after", r[0] == 2 and not "\n".join(r[1].texts).contains("斩月"), r[1].texts)
	# 虚化终章
	s.gain_item(1982, 1)
	s.gain_item(3049, 200)
	for i in 3:
		r = _play(234, 22)
	check("ichigo_234_22_end", s.variable(1558) == 1 and s.actor(148).skill_ids.has(10513), [r[0], s.variable(1557), s.variable(1558)])
	for k in XTianqiWeaponRework.HIDDEN_EVENTS:
		check("ichigo_hidden_" + str(k), _page(int(k.get_slice(":", 0)), int(k.get_slice(":", 1))) == -1)
	check("ichigo_never_had_weapon", _retired_anywhere(s).is_empty(), _retired_anywhere(s))
	# 五张图里，页面条件一处都没有要武器的；分支条件里要武器的都只在刷孔、合武器里（隐藏的五个＋三个改台词的）
	var gates := []
	for m in [43, 45, 145, 213, 234]:
		for x in XDB.map(m).get("events", []):
			if x == null:
				continue
			for pg in x.pages:
				if pg.list.any(func(c): return int(c.code) == 111 and int(c.parameters[0]) == 9 and XTianqiWeaponRework.WEAPONS.has(int(c.parameters[1]))):
					var key := "%d:%d" % [m, int(x.id)]
					if not XTianqiWeaponRework.HIDDEN_EVENTS.has(key) and not XTianqiWeaponRework.MESSAGES.has(key):
						gates.append(key)
	check("ichigo_no_weapon_gate_left", gates.is_empty(), gates)


func _battle(s: XState) -> XBattleLogic:
	XEnemy.force_roll = 100.0
	var lg := XBattleLogic.new()
	lg.elite_roll = 100.0
	lg.setup(357, s, XBattleRandom.create("0000000000000771"))
	for e in lg.enemies:
		e.hp = e.mhp
	return lg


func _dual_wear(a: XActor) -> bool:
	return a.equip_slots().slice(0, 2) == [1, 1]


func _mechanics() -> void:
	var L := XTianqiWeaponRework.INNATE_LEVEL
	var s := _tq([13, 86, 87, 154], L)
	# 双持
	for id in [13, 86]:
		var a := s.actor(id)
		a.change_level(L - 1)
		check("dual_%d_below" % id, not a.is_dual_wield() and not _dual_wear(a))
		a.change_level(L)
		check("dual_%d_on" % id, a.is_dual_wield() and _dual_wear(a))
	check("dual_others_off", not s.actor(87).is_dual_wield() and not s.actor(154).is_dual_wield())
	# 双持真装上两把普通武器
	var lb := s.actor(13)
	lb.equips[0] = lb.make_equip("weapon", 2)
	lb.equips[1] = lb.make_equip("weapon", 2)
	lb.read_touch()
	check("dual_13_two_plain", lb.release_unequippable().is_empty() and lb.equips[1] is Dictionary, lb.equips[1])
	# 招牌普攻
	var s2 := _tq([165, 76, 106, 1], L)
	for id in XTianqiWeaponRework.ATTACKS:
		var st: XState = s if s.party.has(id) else s2
		XState.current = st
		var a := st.actor(id)
		var want := int(XTianqiWeaponRework.ATTACKS[id][0])
		check("attack_%d" % id, a.attack_skill_id() == want and not XDB.rec("Skills", want).is_empty(), a.attack_skill_id())
		if id != 106:
			a.change_level(L - 1)
			check("attack_%d_below" % id, a.attack_skill_id() != want, a.attack_skill_id())
			a.change_level(L)
	var gy := s2.actor(106)
	gy.change_level(1)
	check("attack_106_lv1", gy.attack_skill_id() == 7222)
	gy.change_level(L)
	# 甘雨双系：两系分别在敌人身上变弱，伤害都按更有利的那系
	var lg := _battle(s2)
	var e: XEnemy = lg.enemies[0]
	for sid in [7222, 7223, 7224, 7225, 7226]:
		var multi: Array = XDB.rec("Skills", sid).get("yep", {}).get("multipleElements", [])
		check("ganyu_multi_%d" % sid, multi.has(0) and multi.has(3 if sid == 7222 else 1), multi)
	var dmg := func(sid: int) -> float: return XDamage.preview_hit(XDB.rec("Skills", sid), gy, e)
	for sid in [7222, 7223]:
		var both: float = dmg.call(sid)
		var rec := XDB.rec("Skills", sid)
		var solo := []
		var flip := rec.duplicate(true)
		flip.yep = {}
		flip.damage.elementId = 3
		solo.append(XDamage.preview_hit(flip, gy, e))
		flip = flip.duplicate(true)
		flip.damage.elementId = 1
		solo.append(XDamage.preview_hit(flip, gy, e))
		check("ganyu_best_%d" % sid, both > 0.0 and is_equal_approx(both, maxf(solo[0], solo[1])), [both, solo])
	lg.end_battle(0)
	# 金蝉子：学会 692（40 级）就开局 2 回合
	var s3 := _tq([29, 70, 76, 78], 40)
	var l3 := _battle(s3)
	check("jin_692_learned", s3.actor(29).skill_ids.has(692))
	check("jin_start_66", s3.actor(29).is_state_affected(66) and int(s3.actor(29).state_turns.get(66, 0)) == 2, [s3.actor(29).state_ids, s3.actor(29).state_turns.get(66)])
	# 紫霞：第 3 段命中后其余敌人吃一半；被打的那个不多吃；别的段不溅
	var zx := s3.actor(70)
	var hp0 := l3.enemies.map(func(x): return x.hp)
	var logs := l3.act(zx, XDB.rec("Skills", 2774), l3.enemies[0])
	var hits := logs.filter(func(r): return r is Dictionary and r.get("type") == "hit" and is_same(r.get("target"), l3.enemies[0]) and is_same(r.get("user"), zx))
	var third := float(hits[2].hp) if hits.size() >= 3 else -1.0
	var lost := []
	for i in l3.enemies.size():
		lost.append(hp0[i] - l3.enemies[i].hp)
	var sum := 0.0
	for h in hits:
		sum += float(h.hp)
	check("zixia_three_hits", hits.size() == 3 and third > 0.0, hits.size())
	check("zixia_splash_half", lost.size() >= 2 and range(1, lost.size()).all(func(i): return is_equal_approx(lost[i], floorf(third * 0.5))), [third, lost])
	check("zixia_main_no_bonus", is_equal_approx(lost[0], sum), [lost[0], sum])
	# 单体：只剩一个敌人，不多打
	for i in range(1, l3.enemies.size()):
		l3.enemies[i].hp = 0.0
		l3._die(l3.enemies[i])
	var h0: float = l3.enemies[0].hp
	logs = l3.act(zx, XDB.rec("Skills", 2774), l3.enemies[0])
	check("zixia_single_no_splash", logs.filter(func(r): return r is Dictionary and r.get("type") == "regen").is_empty() and l3.enemies[0].hp < h0)
	l3.end_battle(0)
	# 白晶晶：骨毒基础 1 层必上，25% 再上一层
	var l4 := _battle(s3)
	var bjj := s3.actor(76)
	var two := 0
	var n := 400
	for i in n:
		var foe: XEnemy = l4.enemies[0]
		foe.remove_state(502)
		foe.state_data.erase("_tq_stack_502")
		XTianqiSkills._on_hit(l4, bjj, XDB.rec("Skills", 10720), foe, {})
		var k := int(foe.state_data.get("_tq_stack_502", 0))
		if k == 2:
			two += 1
		elif k != 1:
			check("bjj_stack_range", false, k)
	check("bjj_25pct_extra", two > n * 0.17 and two < n * 0.33, two)
	# 十三娘：独穹 V／MAX 必追同级夜瞳
	for p in [[3747, 3918], [3748, 3919]]:
		var fo: Array = XTianqiSkills._follow_of(s3.actor(78), XDB.rec("Skills", p[0]))
		check("night_eye_%d" % p[0], fo.any(func(x): return int(x[0].id) == p[1] and float(x[1]) == 1.0), fo.map(func(x): return [x[0].id, x[1]]))
	l4.end_battle(0)
	# 麒麟星三誓、病娇斩杀线、旧钩子清零：看合并后的表
	var d := XTianqiSkills.data()
	var f: Array = d.actors["142"].follow
	check("qilin_25", f.size() == 2 and f.all(func(r): return is_equal_approx(float(r.rate), 0.25) and not r.has("rate_add_with")), f)
	var s5 := _tq([142, 155, 148, 1], 60)
	s5.actor(142).learn_skill(10109)
	check("qilin_follow_live", XTianqiSkills._follow_of(s5.actor(142), XDB.rec("Skills", 10098)).any(func(x): return int(x[0].id) == 10099 and is_equal_approx(float(x[1]), 0.25)))
	var l5 := _battle(s5)
	var bj := s5.actor(155)
	var fe: XEnemy = l5.enemies[0]
	var ratio := func(pct: float) -> float:
		fe.hp = floorf(fe.mhp * pct)
		return XTianqiSkills.formula(bj, fe, XDB.rec("Skills", 10020))
	var base: float = ratio.call(0.5)
	check("bingjiao_25", is_equal_approx(ratio.call(0.24) / base, 1.5) and is_equal_approx(ratio.call(0.3) / base, 1.0), [ratio.call(0.24), ratio.call(0.3), base])
	l5.end_battle(0)
	var hooks := []
	_scan(d.actors, "actors", hooks)
	_scan(d.skills, "skills", hooks)
	check("old_hooks_cleared", hooks.is_empty(), hooks)
	check("immunity_ids_empty", (XTianqiLedger.data().split_caps.immunity_fold.weapon_ids as Array).is_empty())


## 合并后的表里还有没有专武钩子（"e<号>"、"weapon:<号>"）
func _scan(o, path: String, out: Array) -> void:
	if o is Dictionary:
		for k in o:
			if _is_hook(str(k)):
				out.append(path + "/" + str(k))
			_scan(o[k], path + "/" + str(k), out)
	elif o is Array:
		for i in o.size():
			_scan(o[i], path + "/%d" % i, out)
	elif o is String and _is_hook(o):
		out.append(path + "=" + o)


func _is_hook(t: String) -> bool:
	var id := t.substr(1) if t.begins_with("e") else (t.substr(7) if t.begins_with("weapon:") else "")
	return id.is_valid_int() and XTianqiWeaponRework.WEAPONS.has(int(id))


func _west() -> void:
	var s := _xy([13, 86, 104, 106])
	s.gain_gear("weapon", 52, 1)
	s.gain_gear("weapon", 2019, 1)
	s.gain_item(1053, 1)
	check("west_gain", _has(s, 52) and _has(s, 2019) and s.item_count(1053) == 1)
	check("west_start_104", int(s.actor(104).equips[0].base) == 1925, s.actor(104).equips[0])
	check("west_recipe", XCrafting.known(s, {"id": 102, "known": true, "result": {"type": "weapon", "id": 1}}))
	check("west_no_innate", not s.actor(13).is_dual_wield() and not s.actor(86).is_dual_wield() and XTianqiWeaponRework.innate_attack(s.actor(106)) == 0 and s.actor(106).attack_skill_id() != 7222)
	check("west_absorb", XActor.absorb_owners(76) == [152] and XActor.is_absorb_actor(152))
	check("west_shop", XTianqiWeaponRework.shop_goods(s, [[1, 2019, 0, 0]]).size() == 1)
	check("west_events_shown", not XTianqiWeaponRework.hides(145, 11))
	check("west_msg_same", XTianqiWeaponRework.rewrite_message(s, 43, 23, {"lines": ["背包没有斩月"]}).lines == ["背包没有斩月"])
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("0000000000000771"))
	var hit := false
	for id in [584, 585, 586, 587, 588, 927, 928]:
		var e := XEnemy.new()
		e.setup(id, 3)
		hit = hit or lg.drop_chances(e, true).any(func(r): return int(r.kind) == 2 and XTianqiWeaponRework.WEAPONS.has(int(r.id)))
	check("west_drops_kept", hit)
	check("west_engrave_flag_tianqi_only", not XTianqiSkills.cards_on())


func _rollback() -> void:
	XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS = false
	XTianqiSkills.reload_table()
	var s := _tq([13, 104, 106, 148])
	s.gain_gear("weapon", 52, 1)
	s.gain_item(1053, 1)
	s.set_variable(20, 31)
	check("off_gain", _has(s, 52) and s.item_count(1053) == 1)
	check("off_start", int(s.actor(104).equips[0].base) == 1925)
	check("off_menu", XTianqiSecrets.ev54_menu(s).any(func(x): return str(x[0]) == "法宝与专武") and XTianqiSecrets.ev54_tab_goods(s, "fabao").size() == 19)
	check("off_dual", not s.actor(13).is_dual_wield() and s.actor(106).attack_skill_id() != 7222)
	check("off_hooks", XTianqiSkills.data().actors["104"].conds.size() == 3)
	check("off_engrave", not XTianqiQiyinEffects.mark_of({"qiyin": {"kind": "engrave", "key": "x"}}).is_empty())
	check("off_absorb", XActor.absorb_owners(76) == [152])
	XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS = true
	XTianqiSkills.reload_table()


# ---- 退回返修 R1（小o 核）：P2-1 星级仓库、P2-2 深渊商人、P2-3 紫霞溅射过首领段底、P3-1 卡面 ----

const RETIRED_W := 52     # 停产专武：启封不能发、不能取
const PLAIN_W := 2         # 普通武器：两档都照常

func _fresh_wh() -> void:
	XSave.dir_override = "user://test_t771_r1"
	DirAccess.make_dir_recursive_absolute("user://test_t771_r1")
	for f in ["star_warehouse.json", "star_warehouse.json.tmp", "star_warehouse.ksv"]:
		DirAccess.remove_absolute("user://test_t771_r1".path_join(f))
	XStarWarehouse.path_override = ""
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	XStarWarehouse.last_error = ""
	XStarWarehouse.o_save_now = true
	XStarWarehouse.o_alien_reset = true
	XStarWarehouse.o_block_bound = true
	XStarWarehouse.o_withdraw_txn = true


func _wh_has(base: int) -> bool:
	return XStarWarehouse.gear().any(func(e): return int(e.get("base", 0)) == base)


func _r1_warehouse() -> void:
	_fresh_wh()
	var sx := _xy([1, 8, 9, 10])
	# 专武带「不可存放」标记，正常存入走不通；仓库文件是跨档共用的，直接放一件（等于西游档旧存入或旧版本留下的）
	var bad := XGear.create("weapon", RETIRED_W, sx)
	bad.erase("instanceId")
	XStarWarehouse.gear().append(bad)
	sx.gain_gear("weapon", PLAIN_W, 1)
	var d2 := XStarWarehouse.deposit_gear(sx, sx.gear.back())
	check("r1wh_deposit_xiyou", d2 == "" and _wh_has(RETIRED_W) and _wh_has(PLAIN_W), [d2, XStarWarehouse.last_error])
	var st := _tq([13, 104, 106, 148])
	check("r1wh_list_hides_retired", not XStarWarehouse.withdrawable_gear().any(func(e): return int(e.base) == RETIRED_W) and XStarWarehouse.withdrawable_gear().any(func(e): return int(e.base) == PLAIN_W))
	var rec_bad: Dictionary = XStarWarehouse.gear().filter(func(e): return int(e.base) == RETIRED_W)[0]
	check("r1wh_withdraw_refused", not XStarWarehouse.withdraw_gear(st, rec_bad) and not _has(st, RETIRED_W) and _wh_has(RETIRED_W))
	var rec_ok: Dictionary = XStarWarehouse.gear().filter(func(e): return int(e.base) == PLAIN_W)[0]
	check("r1wh_plain_withdraw", XStarWarehouse.withdraw_gear(st, rec_ok) and _has(st, PLAIN_W) and not _wh_has(PLAIN_W))
	# 切回西游档：照常列、照常取
	var sy := _xy([1, 8, 9, 10])
	check("r1wh_xiyou_lists", XStarWarehouse.withdrawable_gear().any(func(e): return int(e.base) == RETIRED_W))
	rec_bad = XStarWarehouse.gear().filter(func(e): return int(e.base) == RETIRED_W)[0]
	check("r1wh_xiyou_withdraw", XStarWarehouse.withdraw_gear(sy, rec_bad) and _has(sy, RETIRED_W) and not _wh_has(RETIRED_W))
	XSave.dir_override = ""


func _r1_merchant() -> void:
	var s := _tq([13, 104, 106, 148])
	s.map_id = 160
	s.flags[XAbyssMerchant.RUN_FLAG] = {"sequence": 1, "claimed": true, "appeared": true, "used": 0, "seed": 1,
		"identity": {"key": "abyss:", "kind": "深渊商人"},
		"pool": XDB.table("CodexMerchants").routes["160"].pool.duplicate(true)}  # T928 起启封这张图的货架换过了；拿原表的池试「停产件不当本体」
	check("r1m_route_no_retired", not XAbyssMerchant.route(160).pool.any(func(d): return XTianqiWeaponRework.retired("weapon", int(d.id)) and str(d.db) == "Weapons"))
	var pool_bad := XAbyssMerchant.pool(s, "武器").filter(func(d): return XTianqiWeaponRework.retired("weapon", int(d.id)))
	check("r1m_pool_has_retired", not pool_bad.is_empty(), pool_bad)  # 原表的池里确有停产武器，下面的排除才有意义
	for shelf in ["treasure", "collection"]:
		check("r1m_bodies_" + shelf, not XTianqiMerchant.bodies(s, "武器", shelf).any(func(d): return XTianqiWeaponRework.retired("weapon", int(d.id))))
	var got_bad := []
	for seed_i in 60:
		s.flags[XAbyssMerchant.RUN_FLAG].used = 0
		s.flags[XAbyssMerchant.RUN_FLAG].seed = seed_i * 7919
		XAbyssMerchant.ledger(s).balances["abyss:"] = 300
		var got = XTianqiMerchant.draw(s, "treasure", "武器")
		if got is Dictionary and XTianqiWeaponRework.retired("weapon", int(got.get("base", 0))):
			got_bad.append(seed_i)
	check("r1m_draw_never_retired", got_bad.is_empty() and not _retired_anywhere(s).any(func(b): return true), [got_bad, _retired_anywhere(s)])
	# 西游档同路线：货架候选不动（停产只在启封）
	var sx := _xy([1, 8, 9, 10])
	sx.map_id = 160
	check("r1m_xiyou_pool_same", XAbyssMerchant.pool(sx, "武器").filter(func(d): return XTianqiWeaponRework.retired("weapon", int(d.id))).size() == pool_bad.size())


func _dragon_state() -> XState:
	var s := _tq([70, 8, 9, 10], 40)
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = "war"
	XTianqiWarLine.progress(s)["stage"] = XTianqiWarLine.STAGE_DONE
	XTianqiQiyin.set_current("")
	return s


## 七首之龙战斗里加一个普通敌人当主目标：紫霞对它放剑气，龙是旁敌
func _dragon_battle(s: XState) -> XBattleLogic:
	XEnemy.force_roll = 100.0
	XTianqiQiyinDragonRun.prepare("jianxian")
	var lg := XBattleLogic.new()
	lg.elite_roll = 100.0
	lg.setup(int(XTianqiQiyinDragonRun.fight_info().troop), s, XBattleRandom.create("0000000000000771"))
	var foe := XEnemy.new().setup(1, 1)
	foe.hp = foe.mhp
	lg.enemies.append(foe)
	return lg


func _r1_splash() -> void:
	var s := _dragon_state()
	var lg := _dragon_battle(s)
	var dragon := XTianqiQiyinDragonRun.dragon(lg)
	check("r1s_dragon_active", XTianqiQiyinDragonRun.active(lg) and dragon != null and lg.enemies.size() == 2, lg.enemies.size())
	if dragon == null:
		return
	var main: XEnemy = lg.enemies[1]
	var floors: Array = XTianqiQiyinDragonRun.fight(lg).floors
	var floor_hp := float(floors[0])
	dragon.hp = floor_hp + 10.0   # 离本段底 10 点
	main.hp = main.mhp
	var zx := s.actor(70)
	var logs := lg.act(zx, XDB.rec("Skills", 2774), main)
	var hits := logs.filter(func(r): return r is Dictionary and r.get("type") == "hit" and is_same(r.get("target"), main))
	var to_dragon := logs.filter(func(r): return r is Dictionary and r.get("type") == "hit" and is_same(r.get("target"), dragon))
	check("r1s_three_hits", hits.size() == 3, hits.size())
	check("r1s_dragon_floor_held", dragon.hp >= floor_hp and dragon.hp < floor_hp + 10.0 + 0.5 and is_equal_approx(dragon.hp, floor_hp) , [dragon.hp, floor_hp])
	check("r1s_dragon_once", to_dragon.size() == 1 and float(to_dragon[0].hp) <= 10.0, to_dragon.size())
	lg.end_battle(0)
	# 主目标被第三段打死：照样溅射；护盾也吸收（走正常扣血）；旁敌只吃一次
	var base := _battle(s)
	var h := []
	var zx2 := s.actor(70)
	base.enemies[0].hp = base.enemies[0].mhp * 10.0
	var l0 := base.act(zx2, XDB.rec("Skills", 2774), base.enemies[0])
	for r in l0:
		if r is Dictionary and r.get("type") == "hit" and is_same(r.get("target"), base.enemies[0]):
			h.append(float(r.hp))
	base.end_battle(0)
	if h.size() == 3:
		var b2 := _battle(s)
		var z3 := s.actor(70)
		b2.enemies[0].hp = h[0] + h[1] + 1.0
		var others := []
		for i in range(1, b2.enemies.size()):
			others.append(b2.enemies[i].hp)
		var l1 := b2.act(z3, XDB.rec("Skills", 2774), b2.enemies[0])
		check("r1s_main_dead", b2.enemies[0].is_dead(), b2.enemies[0].hp)
		var lost_ok := true
		var times := []
		for i in range(1, b2.enemies.size()):
			var n := l1.filter(func(r): return r is Dictionary and r.get("type") == "hit" and is_same(r.get("target"), b2.enemies[i])).size()
			times.append(n)
			if not is_equal_approx(others[i - 1] - b2.enemies[i].hp, floorf(h[2] * 0.5)):
				lost_ok = false
		check("r1s_dead_main_still_splashes_once", lost_ok and times.all(func(n): return n == 1), [times, h])
		b2.end_battle(0)
	else:
		check("r1s_baseline_hits", false, h)


# ---- 退回返修 R2（小o 复核 R1）：P2-5 溅射候选走嘲讽过滤、P2-4 溅射是派生伤害、P3-2 按实际扣血记账 ----

func _plague_lg() -> XBattleLogic:
	var s := _tq([70, 8, 9, 10], 40)
	XTianqiHorsemen.prepare("plague", s)
	var lg := XBattleLogic.new()
	lg.setup(0, s)
	for a in lg.actors:
		a.add_param(0, 20000000.0)
		a.recover_all()
	return lg


func _guard_all(lg: XBattleLogic) -> Dictionary:
	var c := {}
	for a in lg.actors:
		c[a] = [XDB.rec("Skills", 2), null]
	return c


func _zixia(lg: XBattleLogic) -> XActor:
	return lg.actors.filter(func(a): return a.actor_id == 70)[0]


func _r2_horseman() -> void:
	var lg := _plague_lg()
	var kn: XEnemy = lg.enemies[0]
	var f := XTianqiHorsemen.fight(lg)
	var zx := _zixia(lg)
	var sk := XDB.rec("Skills", 2774)
	kn.hp = kn.mhp * 0.6
	for i in 3:
		lg.run_turn(_guard_all(lg))
	var adds: Array = f.adds.filter(func(e): return e.is_alive())
	check("r2h_minions_out", not adds.is_empty() and bool(f.taunt), [adds.size(), f.taunt])
	if adds.is_empty():
		return
	# P2-5：全体嘲讽期间，溅射候选只剩混子（和群攻一致），小弟打不到
	var pool_t := XTianqiWeaponRework.splash_pool(lg, zx, sk, adds[0])
	check("r2h_pool_taunt_only_knight", pool_t.size() == 1 and is_same(pool_t[0], kn), pool_t.size())
	check("r2h_pool_main_knight_empty", XTianqiWeaponRework.splash_pool(lg, zx, sk, kn).is_empty())
	var hp_adds := adds.map(func(e): return e.hp)
	var l1 := lg.act(zx, sk, kn)
	var hit_adds := l1.filter(func(r): return r is Dictionary and r.get("type") == "hit" and adds.has(r.get("target")))
	check("r2h_taunt_adds_untouched", hit_adds.is_empty() and range(adds.size()).all(func(i): return is_equal_approx(adds[i].hp, hp_adds[i])), hit_adds.size())
	# 嘲讽解除（碎盾窗口）：群攻能打到小弟，候选也放开
	f.taunt = false
	var main: XEnemy = adds[0]
	var pool_f := XTianqiWeaponRework.splash_pool(lg, zx, sk, main)
	check("r2h_pool_open_when_untaunted", pool_f.any(func(e): return is_same(e, kn)), pool_f.size())
	# P2-4：打小弟、溅射到混子，不记「打过混子」、不消耗不服、不失控；混子照样承伤
	var mk: Dictionary = XTianqiHorsemen.mark_of(lg, zx)
	mk.defiance = 5
	var kn_hp := kn.hp
	var l2 := lg.act(zx, sk, main)
	var to_kn := l2.filter(func(r): return r is Dictionary and r.get("type") == "hit" and is_same(r.get("target"), kn))
	check("r2h_splash_hit_knight", to_kn.size() == 1 and kn.hp < kn_hp, [to_kn.size(), kn_hp, kn.hp])
	check("r2h_defiance_kept", int(mk.get("defiance", 0)) == 5 and not zx.is_state_affected(124), [mk.get("defiance"), zx.is_state_affected(124)])
	check("r2h_no_hit_mark", not f.get("hit_knight", {}).has(zx), f.get("hit_knight"))
	# 对照：直接打混子（主动打过）照样 +1 不服并按规则消耗
	f.taunt = true
	mk.defiance = 5
	lg.act(zx, XDB.rec("Skills", 1), kn)
	check("r2h_direct_hit_still_counts", int(mk.get("defiance", 0)) != 5, mk.get("defiance"))
	lg.end_battle(0)


func _r2_stats() -> void:
	var s := _dragon_state()
	var lg := _battle(s)
	var zx := s.actor(70)
	var a: XEnemy = lg.enemies[0]
	var b: XEnemy = lg.enemies[1]
	a.hp = a.mhp * 10.0
	b.hp = 1.0
	var logs := lg.act(zx, XDB.rec("Skills", 2774), a)
	var rows := logs.filter(func(r): return r is Dictionary and r.get("type") == "hit" and is_same(r.get("target"), b))
	check("r2s_one_hp_row", rows.size() == 1 and is_equal_approx(float(rows[0].hp), 1.0) and is_equal_approx(float(rows[0].record_hp), 1.0) and bool(rows[0].died), rows.map(func(r): return [r.hp, r.record_hp]))
	check("r2s_one_hp_popup", rows[0].popupQueue.filter(func(p): return bool(p.get("hpAffected", false))).all(func(p): return is_equal_approx(float(p.hpDamage), 1.0)) if rows.size() == 1 else false)
	check("r2s_normal_row_combo", not bool(rows[0].get("no_combo", false)) if rows.size() == 1 else false)
	lg.end_battle(0)
	# 盾全吸收：0 伤害，不进连击
	var lg2 := _battle(s)
	var a2: XEnemy = lg2.enemies[0]
	var b2: XEnemy = lg2.enemies[1]
	a2.hp = a2.mhp * 10.0
	b2.shield = 1.0e12
	var hp_b := b2.hp
	var logs2 := lg2.act(s.actor(70), XDB.rec("Skills", 2774), a2)
	var rows2 := logs2.filter(func(r): return r is Dictionary and r.get("type") == "hit" and is_same(r.get("target"), b2))
	check("r2s_shield_row", rows2.size() == 1 and is_equal_approx(b2.hp, hp_b) and is_equal_approx(float(rows2[0].hp), 0.0) and bool(rows2[0].get("no_combo", false)), rows2.map(func(r): return [r.hp, r.get("no_combo")]))
	lg2.end_battle(0)


## 四骑士各线（本体＋生存战）真实战斗探针：紫霞打一个非骑士的旁敌（没有就打骑士），溅射别撞规则：
## 生存战骑士锁血≥1、每行记账不超过目标实际掉的血、骑士不被溅射打死在锁血之外
func _r2_four() -> void:
	XTianqiAttackLine.REDIRECT = false  # T863：主目标倒下后普攻会转火，那几行是普通命中，不是这里要查的溅射
	for line in ["death", "war", "famine", "plague"]:
		for mode in ["body", "survival"]:
			var s := _tq([70, 8, 9, 10], 40)
			if not XTianqiHorsemen.prepare(line, s, mode):
				continue
			var lg := XBattleLogic.new()
			lg.setup(0, s)
			for a in lg.actors:
				a.add_param(0, 20000000.0)
				a.recover_all()
			var zx := _zixia(lg)
			var f := XTianqiHorsemen.fight(lg)
			var kn = f.get("knight")
			var foes: Array = lg.alive(lg.enemies).filter(func(e): return not is_same(e, kn))
			var main = foes[0] if not foes.is_empty() else kn
			var before := {}
			for e in lg.enemies:
				before[e] = e.hp
			var logs := lg.act(zx, XDB.rec("Skills", 2774), main)
			var ok := true
			var why := []
			for r in logs:
				if r is Dictionary and r.get("type") == "hit" and r.get("target") is XEnemy and not is_same(r.target, main):  # 主目标的三段是普通命中（记应打的数），只查溅射行
					var e: XEnemy = r.target
					if float(r.record_hp) > float(before[e]) + 0.5:
						ok = false
						why.append(["over", e.display_name(), r.record_hp, before[e]])
			if mode == "survival" and kn != null:
				ok = ok and kn.hp >= 1.0
			check("r2f_%s_%s" % [line, mode], ok, why)
			lg.end_battle(0)
	XTianqiAttackLine.REDIRECT = true


func _r1_text() -> void:
	var d = XTianqiSkills.data()
	for id in ["2774", "2399"]:
		var desc := "\n".join(d.skills[id].get("desc", [])) if d.skills.has(id) else ""
		check("r1t_%s_splash_text" % id, desc.contains("第 3 段命中后") and not desc.contains("必中"), desc)
		check("r1t_%s_phys_hit" % id, int(d.skills[id].get("hit_type", 0)) == 1 and not bool(d.skills[id].get("certain_hit", false)), d.skills[id])


## 浸染开着：器灵随击另算，剑气对旁敌仍只溅射一次；多开几档，确保碰到过器灵
func _r1_splash_jinran() -> void:
	XTianqiJinran.ENABLED = true
	var spirit := 0
	var bad := []
	for i in 30:
		var s := _dragon_state()
		var lg := _dragon_battle(s)
		var dragon := XTianqiQiyinDragonRun.dragon(lg)
		var logs := lg.act(s.actor(70), XDB.rec("Skills", 2774), lg.enemies[1])
		var on_dragon := logs.filter(func(r): return r is Dictionary and r.get("type") == "hit" and is_same(r.get("target"), dragon))
		var own := on_dragon.filter(func(r): return int((r.get("skill", {}) as Dictionary).get("id", 0)) == 2774).size()
		if own != 1:
			bad.append([i, own])
		spirit += logs.filter(func(r): return r is Dictionary and r.get("type") == "hit" and str((r.get("skill", {}) as Dictionary).get("name", "")) == "器灵").size()
		lg.end_battle(0)
		if spirit > 0 and i >= 9:
			break
	XTianqiJinran.ENABLED = false
	check("r1s_jinran_splash_once", bad.is_empty() and spirit > 0, [bad, spirit])


func _run() -> void:
	XMessageBox.auto = true
	seed(20261210)
	# 本命「器灵」随击按几率多打一下（T839 起浸染默认开），本专项逐下数伤害：整场关着浸染，另在 _r1_splash_jinran 验开着时溅射照旧
	var jinran_on := XTianqiJinran.ENABLED
	XTianqiJinran.ENABLED = false
	_sources()
	_ichigo()
	_mechanics()
	_west()
	_rollback()
	_r1_warehouse()
	_r1_merchant()
	_r1_splash()
	_r1_splash_jinran()
	_r2_horseman()
	_r2_stats()
	_r2_four()
	_r1_text()
	XState.current = null
	XTianqiJinran.ENABLED = jinran_on
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)
