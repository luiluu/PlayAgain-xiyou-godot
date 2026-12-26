extends "res://tests/xiyou_tianqi_elem_resist.gd"
## T891 追加（D510）：技能自带、写明几率的旧状态（灼伤、冰冷、碎甲、麻痹）也看该系抗性。
## 12 条逐条、开关开关各抽一遍比倍率；装备、套装给的同样乘；写「必定」的、跟元素无关的不动；弱点不加成、免疫归零、敌打我按我方抗性。

const M := 1000


func _run() -> void:
	XTianqiJinran.ENABLED = false
	XTianqiBase.PHASE4 = false
	XTianqiSkills.MASTERY = false
	XTianqiSkills.BOSS_RULE = false  # T945：夹具借七印首领的牌组，会被当成首领；1 回合控制对首领无效，这里只量抗性，先关掉
	XTianqiSkills.CARDS = true  # 重构后的几率（闪电鞭 20%、三法 10%……）在角色卡里
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	seed(20261223)
	XEnemy.force_roll = 100.0  # 普通怪别随机变精英、神话
	var s := _tq_state()
	s.random_master = XRandomStream.hex64(20261223)  # T912：战斗主流从这里派生，不写死就每次跑都换一套随机（全局 seed 管不到）
	_test_table_complete()
	_test_texts()
	_test_affix_resist(s)
	_test_old_states(s)
	XTianqiElements.EFFECT_RESIST = true
	XTianqiElements.reload_table()
	XTianqiNature.reload_table()
	XTianqiSkills.CARDS = false
	XTianqiSkills.BOSS_RULE = true
	XEnemy.force_roll = -1.0
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL:%s -> %s" % [r.name, str(r.detail)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


# ---- 旧状态（技能自带、写明几率） ----

const R := 0.4  # 夹具里目标对每一系的有效度（抗性 60%）
const OLD_HIT := {8059: 10852, 7120: 1619, 6026: 1822, 3643: 521, 4810: 521, 5084: 16, 2225: 100, 7225: 1082, 3650: 274}  # 技能效果：技能 → 状态
const OLD_PUSH := {4540: 722, 4541: 723, 4542: 724, 4543: 725, 4544: 726, 4545: 727, 4546: 728, 4547: 729, 3850: 599, 3852: 600, 4536: 100, 4532: 522, 4533: 523, 2776: 21}  # 造成伤害时附加（被动）：技能 → 状态
const OLD_RATE := {8059: 0.2, 7120: 0.3, 6026: 0.25, 3643: 0.5, 4810: 0.5, 5084: 0.01, 2225: 0.2, 7225: 0.2, 3650: 0.05}


## 普通怪借副本首领那条路拿一副「全系都抗」的牌：不带首领状态抗性，挂不挂只看几率
func _resist_all(s: XState) -> XBattleLogic:
	var lg := _normal_logic(s)
	var en: XEnemy = lg.enemies[0]
	var rec: Dictionary = (XDB.rec("Enemies", en.enemy_id) as Dictionary).duplicate(true)
	rec.merge({"_ref": "qiyin", "_qiyin_boss": true}, true)
	en.horseman = {"rec": rec}
	XTianqiElements.store(s).fixed["dungeon_boss:qiyin_%d" % en.enemy_id] = {"weak": [], "resist": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 14, 15], "immune": []}
	XTianqiElements.data().rates.resist = R
	return lg


## 真招换成 5 点固定伤害（怪不会死），其余字段（号、系、命中类型、效果）都是重构后的真数据
func _soft(a, id: int) -> Dictionary:
	var sk: Dictionary = XDB.skill_for(a, id).duplicate(true)
	var st := _stub(id, int(sk.damage.elementId))
	sk.damage = st.damage
	sk.hitType = 0 if id == 3650 else 1
	sk.repeats = 1
	return sk


func _drop(t, sids: Array) -> void:
	for sid in sids:
		if t.state_ids.has(sid):
			t.remove_state(sid)


## 真打一下拿到伤害明细，再对着同一份明细反复走「这一条技能效果」或「造成伤害时附加」那一步（整下重打一千遍太慢）
func _count(lg, u, sk: Dictionary, t, sid: int, n: int) -> int:
	_drop(t, t.state_ids.duplicate())  # 上一轮剩下的状态别带进来
	t.hp = t.mhp
	var row: Dictionary = {}
	for i in 20:
		row = lg.apply(u, sk, t).get("best_row", {})
		if not row.is_empty():
			break
	var effs: Array = sk.effects.filter(func(x): return int(x.code) == 21 and int(x.dataId) == sid)
	var got := 0
	for i in n:
		_drop(t, t.state_ids.duplicate())
		t.hp = t.mhp
		if effs.is_empty():
			lg._push_states(u, sk, t, 5.0, row)
		else:
			lg._apply_effect(u, t, effs[0], {"skill": sk, "added": [], "best_row": row})
		got += int(t.state_ids.has(sid))
	return got


func _pair(lg, u, sk: Dictionary, t, sid: int, n := M) -> Array:
	XTianqiElements.EFFECT_RESIST = false
	var off := _count(lg, u, sk, t, sid, n)
	XTianqiElements.EFFECT_RESIST = true
	return [off / float(n), _count(lg, u, sk, t, sid, n) / float(n)]


## 开关开的挂上率应是关的 R 倍（两边都是抽样，容差按合并方差 5 倍）
func _ratio_ok(p: Array, rate: float, n := M) -> bool:
	var sd := sqrt((p[0] * (1.0 - p[0]) * rate * rate + p[1] * (1.0 - p[1])) / n)
	return p[0] > 0.0 and absf(p[1] - p[0] * rate) <= 5.0 * sd


## 先作废技能表缓存再重建被动，顺序反了会照旧技能表建
func _renew(a: XActor) -> void:
	a.read_touch()
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()


## 自动盘点：凡是带几率挂上去、效果是「只对一系易伤」的状态，都得在归系表里归到那一系（八千梦 799 就是按名字归系漏掉的）
func _test_table_complete() -> void:
	var rated := {}
	var re := RegEx.create_from_string("<PushState\\s*(\\d+)\\s*:\\s*([\\d.]+)")
	for kind in ["Skills", "Weapons", "Armors", "States"]:
		for i in XDB.table(kind).size():
			var rec = XDB.rec(kind, i)
			if not rec is Dictionary or rec.is_empty():
				continue
			for m in re.search_all(str(rec.get("note", ""))):
				if float(m.get_string(2)) < 100.0:
					rated.get_or_add(int(m.get_string(1)), []).append("%s%d" % [kind, i])
			for e in rec.get("effects", []):
				if int(e.get("code", 0)) == 21 and float(e.get("value1", 0.0)) > 0.0 and float(e.value1) < 1.0:
					rated.get_or_add(int(e.dataId), []).append("%s%d" % [kind, i])
	var missing := []
	var seen := []
	for sid in rated:
		var vul := {}
		for t in XDB.rec("States", sid).get("traits", []):
			if int(t.get("code", 0)) == XBattler.TRAIT_ELEMENT_RATE and float(t.value) > 1.0:
				vul[int(t.dataId)] = true
		if vul.size() != 1 or not (XTianqiElements.data().base_elements as Array).has(float(vul.keys()[0])):
			continue
		seen.append(sid)
		if XTianqiElementEffects.old_state_element(sid) != int(vul.keys()[0]):
			missing.append([sid, vul.keys()[0], rated[sid]])
	print("OLD 盘点：带几率状态 %d 个，单系易伤 %s" % [rated.size(), str(seen)])
	_check("old_table_covers_single_element_vulnerability", seen.has(799) and missing.is_empty(), [seen, missing])


## 首领状态窗、燃霜、元素抗性词条的说明
func _test_texts() -> void:
	var line := "灼伤、冰冷、碎甲、麻痹等概率状态，触发概率随对应抗性降低。"
	var tips := [[[2], []], [[], [3]], [[], []]].map(func(x): return XTianqiElements.profile_tooltip({"weak": [4], "resist": x[0], "immune": x[1]}))
	XTianqiElements.EFFECT_RESIST = false
	var off := XTianqiElements.profile_tooltip({"weak": [4], "resist": [2], "immune": []})
	XTianqiElements.EFFECT_RESIST = true
	_check("text_boss_tooltip", str(tips[0]).contains("抗性（伤害、状态概率 −33%）：火焰\n" + line) and str(tips[1]).contains(line) and not str(tips[2]).contains(line)
		and off.contains("抗性（-33%）：火焰") and not off.contains(line), [tips, off])
	var br := FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/breaker_weapons.json")
	var af := FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/affix_text.json")
	_check("text_ranshuang_and_affix", br.contains("命中时 35% 概率附加 2 回合灼烧或冻伤（受目标火／冰抗性降低）") and br.contains("\"status_chance\": 35, \"status_turns\": 2")
		and af.contains("对应元素状态的触发概率同样降低"))


## 元素抗性词条说明写了「触发概率同样降低」：穿上雷抗 40% 的件，敌人挂麻痹的通过率 ×0.6，别系不动
func _test_affix_resist(s: XState) -> void:
	_reset()
	_natures({})
	_actor_natures({})
	var lg := _normal_logic(s)
	var a: XActor = s.battle_members()[0]
	var en: XEnemy = lg.enemies[0]
	var worn: Array = a.equips.duplicate()
	var keep_un := a.keep_unequippable
	a.keep_unequippable = true
	var got := []
	for affixes in [[], [{"key": "element_resist", "tier": 4, "grade": "perfect", "value": 40, "extra": {"element": "thunder"}}]]:
		a.equips[1] = {"kind": "armor", "name": "T891雷抗件", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3, "tianqi_affixes": affixes}
		_renew(a)
		XTianqiAffixBattle.start(lg)
		got.append([XTianqiElementEffects.old_state_through(lg, en, a, _stub(98990, 5), 100), XTianqiElementEffects.old_state_through(lg, en, a, _stub(98990, 2), 18)])
	a.equips.assign(worn)
	a.keep_unequippable = keep_un
	_renew(a)
	XTianqiAffixBattle.start(lg)
	print("OLD 雷抗词条 40%%：[麻痹, 灼伤] 通过率 %s" % str(got))
	_check("affix_element_resist_lowers_state", got[0][0] > 0.0 and is_equal_approx(got[1][0], got[0][0] * 0.6) and is_equal_approx(got[1][1], got[0][1]), got)
	_reset()


func _wear_suit(a: XActor, sid: int, n: int) -> void:
	a.keep_unequippable = true
	for i in a.equips.size():
		a.equips[i] = {}
	for i in n:
		a.equips[i + 1] = {"kind": "armor", "name": "T891件%d" % sid, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3 + i,
			"meta": {"req_level": "1"}, "equipment": {"suits": [sid]}}
	_renew(a)


func _with_skill(a: XActor, id: int, body: Callable) -> void:
	a.skill_ids.append(id)
	_renew(a)
	body.call()
	a.skill_ids.erase(id)
	_renew(a)


func _test_old_states(s: XState) -> void:
	_reset()
	_natures({})
	_actor_natures({})
	XTianqiElements.EFFECTS = false  # 只看旧状态自己那一次判定
	var lg := _resist_all(s)
	var a: XActor = s.battle_members()[0]
	var en: XEnemy = lg.enemies[0]
	a.recover_all()
	var bad := []
	for id in OLD_HIT:
		var sid: int = OLD_HIT[id]
		var sk := _soft(a, id)
		var eff: Array = sk.effects.filter(func(x): return int(x.code) == 21 and int(x.dataId) == sid)
		if eff.size() != 1 or not is_equal_approx(float(eff[0].value1), OLD_RATE[id]):
			bad.append([id, "数据", eff, sk.effects])
			continue
		eff[0].value1 = maxf(0.5, float(eff[0].value1))  # 1%、5% 的抽样看不清，判定前统一拨到 50%，比的是倍率
		var p := _pair(lg, a, sk, en, sid)
		print("OLD 技能效果 %d %s 状态%d 原%d%%：抗 60%% 倍率 %.3f（夹具几率 %.3f→%.3f）" % [id, sk.name, sid, roundi(OLD_RATE[id] * 100), p[1] / maxf(p[0], 1e-9), p[0], p[1]])
		if not _ratio_ok(p, R):
			bad.append([id, p])
	_check("old_skill_effects_x_resist", bad.is_empty(), bad)
	# 写「必定」的不动：降众天华的冻裂
	var sure := _pair(lg, a, _soft(a, 7225), en, 1081, 300)
	_check("old_certain_unchanged", sure[0] > 0.0 and absf(sure[0] - sure[1]) < 0.1, sure)
	# 造成伤害时附加
	bad = []
	for id in OLD_PUSH:
		_with_skill(a, id, func():
			var sid: int = OLD_PUSH[id]
			var rows: Array = a.passive_cache().get("pushStates", []).filter(func(x): return int(x.stateId) == sid)
			for elem in ([1, XTianqiElementEffects.old_state_element(sid)] if id in [4536, 4532, 4533, 2776] else [1]):  # 普通物理招、同系招各一遍
				var p := _pair(lg, a, _stub(98990, elem), en, sid)
				print("OLD 伤害附加 %d 状态%d 原%s%% 招系%d：%.3f→%.3f" % [id, sid, str(rows.map(func(x): return x.probability)), elem, p[0], p[1]])
				if rows.size() != 1 or not _ratio_ok(p, R):
					bad.append([id, elem, rows, p]))
	_check("old_push_states_x_resist", bad.is_empty(), bad)
	# 拳抚夕月的致盲、眩晕、沉默跟元素无关：通过率恒 1；冰封血脉看寒冰。斩沉是物理易伤，没有抗性档，不乘
	var free := []
	_with_skill(a, 4376, func():
		for x in a.passive_cache().get("pushStates", []):
			free.append([int(x.stateId), XTianqiElementEffects.old_state_through(lg, a, en, _stub(98990, 9), int(x.stateId))]))
	_check("old_unrelated_states_untouched", free.size() == 4 and free.all(func(x): return is_equal_approx(x[1], R if x[0] == 72 else 1.0))
		and XTianqiElementEffects.old_state_through(lg, a, en, _stub(98990, 1), 730) == 1.0, free)
	# 施放时先掷好的（命运两招）：拨到必中签，看落到目标身上的比例
	for id in [6865, 6867]:
		var cp: Dictionary = XTianqiSkills.spec(id).cast_pick
		var keep = cp.rate
		cp.rate = 100
		var tally := {}
		for on in [false, true]:
			XTianqiElements.EFFECT_RESIST = on
			for i in 800:
				_drop(en, en.state_ids.duplicate())
				_drop(a, [10831, 10832])
				en.hp = en.mhp
				a.hp = a.mhp
				a.mp = a.mmp
				var sk := _soft(a, id)
				sk.hitType = 0
				XTianqiSkills.begin_action(lg, a, sk)
				var f: Dictionary = XTianqiSkills._fstore(lg).act
				var pk: Dictionary = f.get("pick", {})
				lg.apply(a, sk, en)
				if pk.has("foe"):
					var c: Array = tally.get_or_add([int(pk.foe), on], [0, 0])
					c[0] += int(en.state_ids.has(int(pk.foe)))
					c[1] += 1
				XTianqiSkills._fstore(lg).act = {}
		cp.rate = keep
		var ok := tally.size() == (2 if id == 6865 else 6)
		for k in tally:
			var want := R if k[1] else 1.0
			var got: float = tally[k][0] / float(tally[k][1])
			ok = ok and absf(got - want) <= 5.0 * sqrt(want * (1.0 - want) / tally[k][1]) + 1e-9
		print("OLD 施放时掷 %d 原%d%%：%s" % [id, int(keep), str(tally)])
		_check("old_cast_pick_%d" % id, ok, tally)
	# 装备给的命中附加：写明几率的同样乘，必定的（冷月护腿的冰封血脉）不动
	var old = a.equips[0]
	var keep_un := a.keep_unequippable
	a.keep_unequippable = true
	bad = []
	for g in [[1841, 21, R], [1841, 26, R], [4105, 628, R], [4105, 72, 1.0], [4101, 627, R], [4302, 802, R], [4292, 799, R]]:
		var w: Dictionary = (XDB.table("Armors")[g[0]] as Dictionary).duplicate(true)
		w.kind = "armor"
		a.equips[0] = w
		_renew(a)
		var gp := _pair(lg, a, _stub(98990, 1), en, g[1])
		var pr: Array = a.passive_cache().get("pushStates", []).filter(func(x): return int(x.stateId) == g[1]).map(func(x): return x.probability)
		print("OLD 装备附加 %s 状态%d 原%s%%：%.3f→%.3f" % [w.name, g[1], str(pr), gp[0], gp[1]])
		if pr.size() != 1 or not _ratio_ok(gp, g[2]):
			bad.append([g, pr, gp])
	a.equips[0] = old
	a.keep_unequippable = keep_un
	_renew(a)
	_check("old_gear_push_x_resist", bad.is_empty(), bad)
	# 套装自己记层的两条：冰冷套装 20% 降敏、云压套装 30% 云压
	bad = []
	var worn: Array = a.equips.duplicate()
	for g in [[196, 3, "ice_slow", 3], [210, 2, "yunya", 9]]:
		_wear_suit(a, g[0], g[1])
		var got := [0, 0]
		for on in 2:
			XTianqiElements.EFFECT_RESIST = on == 1
			for i in M:
				XTianqiSuits.sig_debug_state(lg)[g[2]].erase(en)
				XTianqiSuits.after_apply(lg, a, _stub(98990, g[3]), en, {"hp": 100.0, "missed": false, "evaded": false, "critical": false, "best_row": {"element": g[3], "resistance": R}})
				got[on] += int(XTianqiSuits.sig_debug_state(lg)[g[2]].has(en))
		XTianqiElements.EFFECT_RESIST = true
		var sp := [got[0] / float(M), got[1] / float(M)]
		print("OLD 套装 %d %s：%.3f→%.3f" % [g[0], g[2], sp[0], sp[1]])
		if not _ratio_ok(sp, R):
			bad.append([g, sp])
	a.equips.assign(worn)
	a.keep_unequippable = keep_un
	_renew(a)
	_check("old_suit_procs_x_resist", bad.is_empty(), bad)
	# 敌打我：按我方该系有效度
	var th := []
	var st: Array = XDB.table("States")
	var rid := st.size()
	st.append({"id": rid, "name": "T891雷抗", "traits": [{"code": XBattler.TRAIT_ELEMENT_RATE, "dataId": 5, "value": 0.4}],
		"note": "", "meta": {}, "iconIndex": 0, "restriction": 0, "autoRemovalTiming": 0, "removeAtBattleEnd": true})
	th.append(XTianqiElementEffects.old_state_through(lg, en, a, _stub(98990, 5), 100))
	a.add_state(rid)
	th.append(XTianqiElementEffects.old_state_through(lg, en, a, _stub(98990, 5), 100))
	th.append(XTianqiElementEffects.old_state_through(lg, en, a, _stub(98990, 5), 18))
	a.remove_state(rid)
	st.pop_back()
	_check("old_enemy_hits_us", th[1] < th[0] * 0.5 and th[1] > 0.0 and th[2] > th[1], th)
	# 弱点不加成、免疫归零、自己人之间不乘
	var card: Dictionary = XTianqiElements.store(s).fixed["dungeon_boss:qiyin_%d" % en.enemy_id]
	card.resist = []
	card.weak = [2]
	card.immune = [3]
	var edge := [2, 3, 5].map(func(e): return XTianqiElementEffects.old_state_through(lg, a, en, _stub(98990, e), {2: 18, 3: 22, 5: 100}[e]))
	edge.append(XTianqiElementEffects.old_state_through(lg, a, a, _stub(98990, 3), 22))
	_check("old_edges", edge == [1.0, 0.0, 1.0, 1.0], edge)
	XTianqiElements.store(s).fixed.erase("dungeon_boss:qiyin_%d" % en.enemy_id)
	XTianqiElements.EFFECTS = true
	_reset()
