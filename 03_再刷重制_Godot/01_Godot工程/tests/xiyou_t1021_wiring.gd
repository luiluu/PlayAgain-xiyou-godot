extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
## T1021 四个角色的接线毛病专项。每项关开关（改前）和开开关（改后）各量一遍：
## 一、朵莉亚逐浪先开泳池再欢歌·再施放（次数不变）；二、天籁、悦耳对队友必中；三、全库对友方的主动技不走命中判定；
## 四、雷加尔投石术、兽魂、苍龙物攻魔攻取高；五、顾应剑法、混元太极、万剑归宗·三段一次出手回 10 TP；六、爽世能拿法杖、书；七、卡面；八、西游档原样。

const DUET := 8151
const TIDE := 8153
## 10448 铜焰蓄息是西游试炼巨龙（敌人）的招；2542 四海平生只由公共事件 364 强制放出，启封里挂 364 的 2529 已去掉那条效果
const ENEMY_OR_UNREACHABLE := [10448, 2542]


func _sw(on: bool) -> void:
	XTianqiBase.TUNE_T1021 = on
	XTianqiSkills.reload_table()


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_t1021_wiring")
	seed(20261231)
	XTianqiSkills.reload_table()
	_tide_order()
	_ally_hit()
	_ally_scan()
	_shaman()
	_liu()
	_soyo()
	_cards()
	_raw()
	_sw(true)
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1021_wiring", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _tide_order() -> void:
	var dmg := {}
	for on in [false, true]:
		_sw(on)
		var lg := _logic([96, 13], {96: [8152]})
		var u := lg.state.actor(96)
		var e = lg.enemies[0]
		e.measure_hp_mult = 1e6
		var seen := []
		var total := 0.0
		var logs := lg.act(u, XDB.rec("Skills", 8152), null)
		logs.append_array(lg.run_events(u))
		for x in logs:
			if x is Dictionary and str(x.get("type", "")) == "action" and is_same(x.get("user"), u):
				seen.append(int(x.skill.id))
			if x is Dictionary and str(x.get("type", "")) == "hit" and int(x.get("skill", {}).get("id", 0)) == DUET:
				total += float(x.get("hp", 0.0))
		dmg[on] = total
		_check("tide_order_%s" % on, seen == ([8152, TIDE, DUET] if on else [8152, DUET, TIDE]), seen)
	_check("tide_pool_doubles", dmg[false] > 0.0 and dmg[true] > dmg[false] * 1.6, dmg)


## 队友幸运远高于施放者时：改前挂不上，改后每次都挂上
## 注：T1020 已令启封同阵营幸运倍数恒 1；此处单测 T1021 把 hitType 改 0 的回退对照，临时关 DEBUFF_LUCK 还原原版高幸运差阻断
func _ally_hit() -> void:
	var prev_luck := XTianqiCombat.DEBUFF_LUCK
	for row in [[96, 8155, 1124], [96, 4442, 704]]:
		for pair in [[false, false], [false, true], [true, true]]:  # [减益幸运开关, T1021 开关]；末一组是默认配置
			XTianqiCombat.DEBUFF_LUCK = pair[0]
			var on: bool = pair[1]
			_sw(on)
			var lg := _logic([row[0], 13], {row[0]: [row[1]]})
			var u := lg.state.actor(row[0])
			var t := lg.state.actor(13)
			t.add_param(7, 100000.0)
			var got := 0
			for i in 12:
				t.remove_state(row[2])
				u.mp = u.mmp
				lg.execute(u, XDB.rec("Skills", row[1]), t, true)
				got += int(t.is_state_affected(row[2]))
			_check("ally_%d_%s%s" % [row[1], on, "_default" if pair[0] else ""], got == (12 if on else 0), got)
	XTianqiCombat.DEBUFF_LUCK = prev_luck


## 我方能用的技能里，对队友、对自己的主动技都不走命中判定
func _ally_scan() -> void:
	for on in [false, true]:
		_sw(on)
		_state([96])
		var ids := {}
		for i in XDB.table("Skills").size():
			ids[i] = true
		for k in XTianqiSkills.data().get("new_skills", {}):
			ids[int(k)] = true
		var bad := []
		for i in ids:
			var s := XDB.rec("Skills", i)
			if s.is_empty() or int(s.get("stypeId", 0)) == 4 or s.get("meta", {}).has("Hide in Battle"):
				continue
			if int(s.get("scope", 0)) >= 7 and int(s.get("hitType", 0)) != 0 and not ENEMY_OR_UNREACHABLE.has(i):
				bad.append([i, str(s.get("name", ""))])
		print("友方走命中判定（开关 %s）：" % on, bad)
		_check("ally_scan_%s" % on, bad.is_empty() == on, bad)


## 物攻拉到远高于魔攻：改后跟物攻走，改前跟魔攻走
func _shaman() -> void:
	for on in [false, true]:
		_sw(on)
		for id in [227, 5135, 5136, 5137, 5138, 5140, 5896]:
			var who := 88 if id == 5896 else 25  # 5896＝西西卡复制版苍龙
			var lg := _logic([who, 13], {who: [id]})
			var u := lg.state.actor(who)
			u.add_param(2, 1000000.0)
			var e = lg.enemies[0]
			var coef := float(XTianqiSkills.spec(id).damage.coef)
			var v := XTianqiSkills.formula(u, e, XDB.rec("Skills", id))
			var by_atk: float = v / (u.atk * coef)
			var by_mat: float = v / (u.mat * coef)
			var near := by_atk if on else by_mat
			# 等级缩放等公共乘区两边相同：只要除完是同一个小数量级的数就说明跟的是这一项
			_check("shaman_%d_%s" % [id, on], (u.atk > u.mat * 20) and near > 0.0 and (by_atk < by_mat * 0.1) and (v > u.mat * coef * 10.0) == on, [v, u.atk, u.mat, by_atk, by_mat])


## T771 强制换上的三招普攻：回 TP 跟「攻击」一样（打空不回、乘 TP 回复率、强制出手也算），只多一条：一次出手只回一次
func _liu() -> void:
	for row in [[13, 2864], [87, 5848], [165, 10753]]:
		for on in [false, true]:
			_sw(on)
			var seg := {}
			var traits: Array = XDB.rec("Classes", int(XDB.rec("Actors", row[0]).classId)).traits
			traits.append({"code": 23, "dataId": 5, "value": 1.5})  # TP 回复率
			for combo in [false, true]:
				if combo:
					traits.append({"code": 34, "dataId": 0, "value": 1})
				var lg := _liu_logic(row[0])
				var u := lg.state.actor(row[0])
				var want := floorf(10.0 * u.tcr) if on else 0.0
				var atk := u.attack_skill_id()
				var logs := lg.act(u, u.attack_skill(), lg.enemies[0])
				seg[combo] = _hits(logs, row[1])
				_check("tp_%d_%s_%s" % [row[1], combo, on], atk == row[1] and u.tcr > 1.4 and is_equal_approx(u.tp, want), [atk, u.tp, u.tcr, seg[combo]])
				# 同一次出手里追加、再放：不再回
				lg._force_action([1, row[0], row[1], -2], null)
				_check("tp_follow_%d_%s_%s" % [row[1], combo, on], is_equal_approx(u.tp, want), [u.tp, want])
				# 过了回合边界的强制出手另算一次
				lg.start_turn()
				u.tp = 0.0
				lg._force_action([1, row[0], row[1], -2], null)
				_check("tp_turn_%d_%s_%s" % [row[1], combo, on], is_equal_approx(u.tp, want), [u.tp, want])
				# 单独一次强制出手（反击之类）：跟「攻击」一样会回，也只回一次
				lg = _liu_logic(row[0])
				u = lg.state.actor(row[0])
				lg._force_action([1, row[0], row[1], -2], null)
				_check("tp_forced_%d_%s_%s" % [row[1], combo, on], is_equal_approx(u.tp, want), [u.tp, want])
				if combo:
					traits.pop_back()
			# 连击要真的多打，才算量到了「两套也只回一次」
			_check("tp_combo_hits_%d_%s" % [row[1], on], seg[false] > 0 and seg[true] > seg[false], seg)
			# 打空：和「攻击」一样不回
			var lg := _liu_logic(row[0])
			var u := lg.state.actor(row[0])
			var rec: Dictionary = u.attack_skill()
			var was := [rec.hitType, rec.successRate]
			rec.hitType = 1
			rec.successRate = 0
			lg.act(u, rec, lg.enemies[0])
			_check("tp_miss_%d_%s" % [row[1], on], u.tp == 0.0, u.tp)
			rec.hitType = was[0]
			rec.successRate = was[1]
			# 对照「攻击」本身
			lg = _liu_logic(row[0])
			u = lg.state.actor(row[0])
			lg.act(u, XDB.rec("Skills", 1), lg.enemies[0])
			_check("tp_attack_ref_%d_%s" % [row[1], on], is_equal_approx(u.tp, floorf(10.0 * u.tcr)), [u.tp, u.tcr])
			traits.pop_back()


func _liu_logic(actor: int) -> XBattleLogic:
	var lg := _logic([actor, 25])
	for e in lg.enemies:
		e.measure_hp_mult = 1e6
	lg.state.actor(actor).tp = 0.0
	return lg


func _soyo() -> void:
	for on in [false, true]:
		_sw(on)
		var a := _state([130]).actor(130)
		for w in [6, 10]:
			var fit: Array = XDB.table("Weapons").filter(func(x): return x is Dictionary and int(x.get("wtypeId", 0)) == w and str(x.get("name", "")) != "")
			_check("soyo_wtype_%d_%s" % [w, on], a.traits_set(51).has(w) == on and fit.any(func(x):
				var it := XGear.template("weapon", int(x.id))
				return not it.is_empty() and a.can_equip(it)) == on, a.traits_set(51))


func _cards() -> void:
	for on in [false, true]:
		_sw(on)
		_state([96])
		var halo := str(XDB.rec("Skills", 8149).note)
		_check("card_halo_%s" % on, halo.contains("寒冰伤害 +10%") == on and halo.contains("寒冰伤害 +20%") != on, halo)
		_check("halo_real", str(XDB.rec("Skills", 5804).note).contains("<passiveELUP03:10%>"))
		var mask := str(XTianqiSkills.gear_view(XGear.template("armor", 3834)).get("note", ""))
		_check("card_mask_%s" % on, mask.contains("专属:人鱼歌姬") == on and mask.contains("专属:半边天") != on, mask)
		_check("card_tide_%s" % on, str(XDB.rec("Skills", 8152).note).contains("欢歌·再施放") == on)
		# 面板层（玩家实际看到的卡）：skill_categories 的 panel_overrides 会盖过上面的备注
		var tide := _panel(8152)
		_check("panel_tide_%s" % on, tide.contains("再追加「欢歌·再施放」") == on and tide.contains("随后开启泳池（逐浪·再施放）"), tide)
		for id in [2864, 5848, 10753]:
			var card := _panel(id)
			_check("panel_tp_%d_%s" % [id, on], card.contains("每次出手命中后回复 10 TP（限 1 次）") == on, card)
		if on:  # 合批 1231c 核查 P3-3：两张带折算倍数的卡钉住折算值
			var n5848 := str(XDB.rec("Skills", 5848).note)
			_check("card_fold_5848", n5848.contains("伤害：物理攻击×48%＋魔法攻击×48%＋物理抗性×15%＋魔法抗性×15%＋行动速度×36%＋幸运×49.5%"), n5848)
			var n10753 := str(XDB.rec("Skills", 10753).note)
			_check("card_fold_10753", n10753.contains("伤害：每个敌人每段 物理攻击×17%＋行动速度×40.8%"), n10753)
		var pup := _panel(5139)
		_check("panel_5139_%s" % on, pup.contains("自然伤害 +10%") == on, pup)
		_check("card_shaman_%s" % on, [227, 5134, 5135, 5136, 5137, 5138, 5139, 5140, 5896].all(func(i): return str(XDB.rec("Skills", i).note).contains("取高") == on))


func _panel(id: int) -> String:
	return str(XSkinBookPage.help_card_data(XDB.rec("Skills", id), "skill", false, 600.0))


func _raw() -> void:
	_sw(true)
	var s := XState.new_game_blank(false)
	XState._become_current(s)
	var raw: Array = XDB.table("Skills")
	var ids: Array = XTianqiSkills.data().tune.T1021.skills.keys().map(func(k): return int(k))
	var bad := ids.filter(func(i): return i != 10637 and i < raw.size() and str(XDB.rec("Skills", i)) != str(raw[i]))
	_check("xiyou_skills_raw", bad.is_empty() and not XTianqi.active(s), bad)
	var ce: Array = XDB.table("CommonEvents")[1222].list
	_check("xiyou_tide_raw", XTianqiOldSkills.edit(1222, ce) == ce)
	XTianqi._joining = true
	s.add_actor(130)
	XTianqi._joining = false
	_check("xiyou_no_staff", s.actor(130) != null and not s.actor(130).traits_set(51).has(6))
