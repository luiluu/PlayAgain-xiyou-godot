extends "res://tests/xiyou_tianqi_t826_uncap.gd"
## 【T826 R2】震印「再次释放」照首放计划、再放和首放合起来最多被反击 1 次（D344）、宿傩神灶、申公豹三招、重铸后回退。
## 都走真实的 act；反击、再释放的掷骰按名字定死，其余随机数恒 0.5。

const Q := preload("res://modes/xiyou/core/tianqi_qiyin_effects.gd")


class TagLogic extends XBattleLogic:
	var tags := {}
	func _float(tag := "") -> float:
		return float(tags.get(tag, 0.5))


func _run() -> void:
	var cap := XTianqiCombat.ENEMY_CNT_MRF_CAP
	XTianqiCombat.ENEMY_CNT_MRF_CAP = false  # 反击率按 100% 打，不受启封敌人反击封顶影响
	_test_zhen_full_cast()
	_test_zhanfeng_half_recast()
	_test_counter_once()
	XTianqiCombat.ENEMY_CNT_MRF_CAP = cap
	_test_kamado()
	_test_shen_gongbao()
	_test_rollback_after_reforge()
	_test_liuying_card()
	_test_brambo()
	var passed := 0
	for r in results:
		if r.passed:
			passed += 1
		else:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## breaker＝改戴这把破印武器（词条照挂），并固定战斗随机种子，好让两场逐段比
## 开一场：施招人穿震印 5 件（zhen）或再释放武器（affix），foes 个高血敌人，counter＝敌人反击率 100%
func _open(id: int, foes: int, entry: String, counter := 0.0, rank := 0, breaker := "") -> Dictionary:
	var s := _tq_state([id, 2, 3, 4])
	s.set_switch(2494, true)  # 超强角色可出战
	if not s.battle_members().has(s.actor(id)):
		s.party.clear()
		s.battle_slots.clear()
		XTianqi._joining = true
		for who in [id, 2, 3, 4]:
			s.add_actor(who)
		XTianqi._joining = false
	var a := s.actor(id)
	a.change_level(60)
	if rank > 0:
		s.actor_advance[id] = rank
	if id == XLiuying.ACTOR:
		XLiuying.sync(a, s)
	a.keep_unequippable = true
	if entry in ["affix", "both"]:
		a.equips[0] = _make_gear("weapon", 1, 12, 75, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}], "r2_w")
	if breaker != "":
		var w := XTianqiBreaker.make(breaker, "seal", s)
		s.register_gear(w)
		XTianqiAffixRoll.set_affixes(w, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}] if entry in ["affix", "both"] else [])
		a.equips[0] = w
		a.equips[1] = null
	if entry in ["zhen", "both"]:
		var parts := ["head", "body", "hands", "waist", "legs"]
		for i in parts.size():
			var inst := XGear.create("armor", 1, s)
			Q.mark(inst, {"kind": "set", "seal": "zhen", "part": parts[i], "true_seal": false})
			while a.equips.size() <= i + 1:
				a.equips.append({})
			a.equips[i + 1] = inst
	a.add_param(0, 5000000)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	a.tp = a.max_tp()
	var L := TagLogic.new()
	L.tags = {"counter": 0.0, "tianqi_affix_recast": 0.0 if entry in ["affix", "both"] else 0.99}
	L.setup(2, s, null if breaker == "" else XBattleRandom.create(XRandomStream.hex64(1222)))
	_check("fixture_%d_%s_on_field" % [id, entry], L.actors.has(a))
	var es := []
	var data: Array = []
	for i in foes:
		var e := XEnemy.new().setup(1, 50, 1.0)
		_boost_hp(e)
		var d: Dictionary = e.data()
		if counter > 0.0 and data.is_empty():
			data = [d, d.get("traits", [])]
			d["traits"] = (d.get("traits", []) as Array).filter(func(t): return not (int(t.code) == 22 and int(t.dataId) == 6)) + [{"code": 22, "dataId": 6, "value": counter}]
		e.param_mark_dirty()
		e.param_refresh()
		es.append(e)
	L.enemies = es
	L.turn = 3
	Q.start_turn(L)
	return {"s": s, "a": a, "L": L, "es": es, "data": data}


func _close(k: Dictionary) -> void:
	if not k.data.is_empty():
		k.data[0]["traits"] = k.data[1]
	k.L.end_battle(0)


## 一次行动里首放（0）、第几次再放（1、2）各打每个敌人几段、被反击几次
func _tally(logs: Array, a, es: Array, only := 0) -> Dictionary:
	var hits := [es.map(func(_e): return 0)]
	var counters := [0]
	for lg in logs:
		if not (lg is Dictionary):
			continue
		var ty := str(lg.get("type", ""))
		if ty == "action" and is_same(lg.get("user"), a) and bool(lg.get("recast", false)):
			hits.append(es.map(func(_e): return 0))
			counters.append(0)
		elif ty == "counter" and is_same(lg.get("target"), a):
			counters[-1] += 1
		elif ty == "hit" and is_same(lg.get("user"), a) and es.has(lg.get("target")) and (only == 0 or int(lg.skill.id) == only):
			hits[-1][es.find(lg.get("target"))] += 1
	return {"hits": hits, "counters": counters}


## T977：技能不吃攻速。戴斩风的冥羽、甚尔主招，首放和词条／震印再放都没有尾击，段数各次相同
func _test_zhanfeng_half_recast() -> void:
	for c in [[XRaven.ACTOR, XRaven.FEATHER, 1, 0, true, 2], [XRaven.ACTOR, XRaven.FEATHER, 2, 2, false, 2],
			[XToji.ACTOR, XToji.MAIN[3], 1, 0, true, 1], [XToji.ACTOR, XToji.MAIN[2], 1, 0, true, 2]]:
		for entry in ["affix", "zhen", "both"]:
			var got := _half_casts(c, entry)
			_check("zhanfeng_no_tail_%s_%d_%dfoe_%s" % [entry, c[1], c[2], "seq" if c[4] else "plain"],
				got.size() == (3 if entry == "both" else 2) and got.all(func(x): return x.all(func(f): return f.size() == int(c[5]) and f.all(func(v): return v > f[0] * 0.8))), got)


## 返回 [每次释放（首放、再放…）][每个敌人][每段伤害]
func _half_casts(c: Array, entry: String) -> Array:
	var k := _open(int(c[0]), int(c[2]), entry, 0.0, 0, "zhanfeng")
	var sk: Dictionary = XDB.rec("Skills", int(c[1])).duplicate(true)
	sk.damage.variance = 0
	if int(c[3]) > 0:
		sk.scope = int(c[3])
	if not c[4]:
		sk.erase("yepSeq")
	var out := [k.es.map(func(_e): return [])]
	for lg in k.L.act(k.a, sk, k.es[0]):
		if not (lg is Dictionary) or not is_same(lg.get("user"), k.a):
			continue
		if str(lg.get("type", "")) == "action" and bool(lg.get("recast", false)):
			out.append(k.es.map(func(_e): return []))
		elif str(lg.get("type", "")) == "hit" and int(lg.skill.id) == int(c[1]) and k.es.has(lg.get("target")):
			out[-1][k.es.find(lg.target)].append(float(lg.hp))
	_close(k)
	return out


func _test_zhen_full_cast() -> void:
	for c in [[162, 10456, 1, [9]], [162, 10458, 1, [9]], [97, 7057, 1, [2]], [179, XLiuying.TIANHUO, 3, [5, 5, 5]]]:
		var k := _open(int(c[0]), int(c[2]), "zhen")
		var armed := bool(Q._unit(k.L, k.a).double_armed)
		var logs: Array = k.L.act(k.a, _find_skill(k.a, int(c[1])), k.es[0])
		var t := _tally(logs, k.a, k.es)
		var tags := logs.filter(func(x): return x is Dictionary and x.has("tag")).map(func(x): return x.tag)
		_check("zhen_%d_tag" % c[1], tags == ["特效"], tags)  # T979：战斗记录写「特效 · 招名」
		_check("zhen_%d_same_segments" % c[1], armed and t.hits == [c[3], c[3]], [armed, t])
		_close(k)
	# 震印和词条同一次行动都触发：两次再放都是整招
	var kb := _open(97, 1, "both")
	var tb := _tally(kb.L.act(kb.a, _find_skill(kb.a, 7057), kb.es[0]), kb.a, kb.es)
	_check("zhen_and_affix_both_full", tb.hits == [[2], [2], [2]], tb)
	_close(kb)
	# 词条模块关着没有首放计划：退回逐个目标打一下，不报错
	var on := XTianqiAffixBattle.ENABLED
	XTianqiAffixBattle.ENABLED = false
	var kc := _open(97, 1, "zhen")
	var mark := not XTianqiAffixBattle._active(kc.L)
	var before: float = kc.es[0].hp
	kc.L.act(kc.a, _find_skill(kc.a, 7057), kc.es[0])
	_check("zhen_without_affix_module", mark and kc.es[0].hp < before)
	_close(kc)
	XTianqiAffixBattle.ENABLED = on


func _test_counter_once() -> void:
	for c in [[162, 10456], [97, 7057], [54, 2067]]:
		for entry in ["zhen", "affix", "both"]:
			var k := _open(int(c[0]), 1, entry, 1.0)
			var t := _tally(k.L.act(k.a, _find_skill(k.a, int(c[1])), k.es[0]), k.a, k.es)
			_check("counter_%d_%s_once" % [c[1], entry], t.counters.size() == (3 if entry == "both" else 2) and t.counters[0] == 1 and _sum(t.counters) == 1, t)
			_close(k)
	# 首放没被反击、再放时才掷中：最多 1 次；震印和词条两次再放也共用这 1 次
	for entry in ["zhen", "affix", "both"]:
		var k := _open(162, 1, entry, 1.0)
		k.L.tags["counter"] = 0.999
		k.data[0]["traits"][-1]["value"] = 0.5
		k.es[0].param_mark_dirty()
		k.es[0].param_refresh()
		var sk := _find_skill(k.a, 10456)
		var L: TagLogic = k.L
		# 首放按 0.999 掷不中；再放窗口（is_recast）里换成必中
		var W := LateCounter.new()
		W.tags = {"tianqi_affix_recast": L.tags["tianqi_affix_recast"]}
		W.setup(2, k.s)
		W.enemies = k.es
		W.turn = 3
		Q.start_turn(W)
		var t := _tally(W.act(k.a, sk, k.es[0]), k.a, k.es)
		_check("counter_late_%s_once" % entry, t.counters[0] == 0 and t.counters.size() >= 2 and _sum(t.counters) == 1, t)
		W.end_battle(0)
		_close(k)


class LateCounter extends TagLogic:
	func _float(tag := "") -> float:
		if tag == "counter":
			return 0.0 if XTianqiLedger.is_recast(self) else 0.999
		return super(tag)


func _sum(a: Array) -> int:
	var n := 0
	for x in a:
		n += int(x)
	return n


func _test_kamado() -> void:
	for entry in ["affix", "zhen"]:
		for marked in [false, true]:
			var k := _open(XSukuna.ACTOR, 2, entry, 0.0, 3)
			XSukuna.target_data(k.es[0]).charged = marked
			XSukuna.target_data(k.es[1]).charged = false
			var t := _tally(k.L.act(k.a, _find_skill(k.a, 10232), k.es[0]), k.a, k.es, 10232)  # 收招追斩 10236 不算
			if marked:
				_check("kamado_marked_%s" % entry, t.hits.size() == 2 and t.hits == [[2, 0], [2, 0]], t)  # T865：神灶补足设计的两段
			else:
				_check("kamado_unmarked_no_recast_%s" % entry, t.hits == [[0, 0]], t)
			_close(k)
	# 首放把标记过的目标打倒：旁边没标记的不挨再放
	var kd := _open(XSukuna.ACTOR, 2, "affix", 0.0, 3)
	XSukuna.target_data(kd.es[0]).charged = true
	kd.es[0].hp = 1.0
	var td := _tally(kd.L.act(kd.a, _find_skill(kd.a, 10232), kd.es[0]), kd.a, kd.es, 10232)
	_check("kamado_target_down_no_redirect", kd.es[0].is_dead() and _sum(td.hits.map(func(h): return h[1])) == 0, td)
	_close(kd)


func _test_shen_gongbao() -> void:
	for id in [4825, 4826, 4827]:
		var k := _open(81, 1, "both")
		var pal: XActor = k.L.actors[1]
		pal.recover_all()
		var hp0: float = pal.hp
		var sk := XDB.rec("Skills", id)
		var logs: Array = k.L.act(k.a, sk, pal)
		var cut := 0.5 if id == 4827 else 0.3
		var recasts := logs.filter(func(l): return l is Dictionary and bool(l.get("recast", false))).size()
		_check("sgb_%d_no_recast" % id, bool(XTianqiSkills.spec(id).get("no_recast", false)) and recasts == 0 and pal.is_alive()
			and absf(pal.hp / hp0 - (1.0 - cut)) < 0.05 and not XTianqiAffixBattle.can_recast_skill(k.L, k.a, sk), [recasts, pal.hp / hp0])
		_check("sgb_%d_keeps_zhen_ready" % id, bool(Q._unit(k.L, k.a).double_armed))
		_check("sgb_%d_text" % id, (XTianqiSkills.spec(id).get("desc", []) as Array).has("效果：不触发回响"))
		_close(k)


func _test_rollback_after_reforge() -> void:
	var s := _tq_state([1, 2, 3, 4])
	var two := _make_gear("armor", 3, 12, 75, [{"key": "reaction", "tier": 4, "grade": "perfect", "extra": {}}, {"key": "recast", "tier": 4, "grade": "fine", "extra": {"variant": "zhan"}}], "r2_head")
	var neck := _make_gear("armor", 9, 12, 65, [{"key": "reaction", "tier": 3, "grade": "perfect", "extra": {}}], "r2_neck")
	s.gear = [two, neck]
	var disk := func(st: XState) -> Dictionary: return JSON.parse_string(JSON.stringify(st.to_dict()))
	var on := XState.from_dict(disk.call(s))
	var head: Dictionary = on.gear[0]
	var made := str(head.tianqi_affixes[1].key)
	# 玩家花钱重铸第一格
	on.gold = 100000000
	var cost0 := on.gold
	var got := XTianqiReforge.reforge(on, head, 0)
	var other := JSON.stringify(head.tianqi_affixes[0])
	XTianqiAffixRoll.MIGRATE_ACTION_AFFIXES = false
	var back := XState.from_dict(disk.call(on))
	XTianqiAffixRoll.MIGRATE_ACTION_AFFIXES = true
	var h: Dictionary = back.gear[0]
	_check("rollback_keeps_reforged_slot", on.gold < cost0 and str(h.tianqi_affixes[0].key) == str(JSON.parse_string(other).key) and not XTianqiAffixTable.is_action_rare(str(h.tianqi_affixes[0].key)), [got, h.tianqi_affixes, other])
	_check("rollback_restores_untouched_slot", made != "recast" and str(h.tianqi_affixes[1].key) == "recast" and str(h.tianqi_affixes[1].grade) == "fine", h.tianqi_affixes)
	_check("rollback_restores_tier", str(back.gear[1].tianqi_affixes[0].key) == "reaction" and int(back.gear[1].tianqi_affixes[0].tier) == 3, back.gear[1].tianqi_affixes)
	_check("rollback_clears_marks", not h.has("tq_affix_bak") and not h.has("tq_affix_v") and not back.gear[1].has("tq_affix_bak"))
	# 再开回来：重铸结果还在，另一格重新迁移
	var again := XState.from_dict(disk.call(back))
	_check("reenable_keeps_reforged_slot", str(again.gear[0].tianqi_affixes[0].key) == str(h.tianqi_affixes[0].key) and str(again.gear[0].tianqi_affixes[1].key) == made, again.gear[0].tianqi_affixes)


## 流萤两张卡在天启篇写天启篇的数，不再写原版的「20%概率再释放一次」；西游档照旧
func _test_liuying_card() -> void:
	var s := _tq_state([179, 2, 3, 4])
	for r in [0, 3]:
		s.actor_advance[179] = r
		XLiuying.sync(s.actor(179), s)
		for id in [XLiuying.TIANHUO, XLiuying.RANSHAO]:
			var txt := JSON.stringify(XHelpCard._content(_find_skill(s.actor(179), id), "skill"))
			_check("liuying_card_tq_%d_r%d" % [id, r], txt.contains("习得过载") and txt.contains("+10%") and not txt.contains("概率再释放") and not txt.contains("3888"), txt.left(1500))
	_xy_state([179, 2, 3, 4])
	var old := JSON.stringify(XHelpCard._content(XDB.rec("Skills", XLiuying.TIANHUO), "skill"))
	_check("liuying_card_xiyou_unchanged", old.contains("20%概率再释放一次（不再消耗）") and old.contains("3888") and not old.contains("习得过载"), old.left(1500))


## T979 返修：布兰博「魔力回旋」去掉再释放时漏了换伤，补伤害 +13%；同一招有它没它各打一次
func _test_brambo() -> void:
	var dmg := []
	for with in [true, false]:
		var k := _open(62, 1, "none")
		if with:
			_check("brambo_learned", k.a.skill_ids.has(2298), k.a.skill_ids)
			_check("brambo_no_echo", XTianqiEcho.chance(k.a, "mo") == 0.0 and XTianqiEcho.chance(k.a, "zhan") == 0.0)
			_check("brambo_card", JSON.stringify(XHelpCard.content(XDB.rec("Skills", 2298), "skill")).contains("伤害 +13%"))
		else:
			k.a.skill_ids.erase(2298)
			k.a.param_mark_dirty()
			k.a.refresh_passive()
			k.a.read_touch()
		var sk: Dictionary = _find_skill(k.a, 4506).duplicate(true)
		sk.damage.variance = 0
		var sum := 0.0
		for lg in k.L.act(k.a, sk, k.es[0]):
			if lg is Dictionary and str(lg.get("type", "")) == "hit" and is_same(lg.get("user"), k.a):
				sum += float(lg.hp)
		dmg.append(sum)
		_close(k)
	_check("brambo_harm_13", dmg[1] > 0.0 and absf(dmg[0] / dmg[1] - 1.13) < 0.005, dmg)
