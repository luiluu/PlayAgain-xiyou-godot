extends Node
## 法宝浸染 J4 材料「异源」专项（T602；定稿 天启篇_法宝浸染_v0.5 第 8.1／14 节，J0 第五节）。
## 逐条验证派单 8 项验收：输不发、逃不发、读档不发、首胜只一次（含替身）、挂机和手打一样、
## 不吃难度倍率和掉率加成、楼层图和副本认层对、牢妲 EV062 再战 30～33 不发首胜量；
## 以及 7 类来源（物品 3401、普通战斗三档、副本首领四档、1～30 守层者＋10／20／30 节点、
## 31～33 守层者、34～36 首胜与再挑战、藏宝图宝点）、开关关着与西游档零改动。

const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
var results: Array = []


class SilentHost extends RefCounted:
	var lines: Array = []
	func show_text(_face: String, _idx: int, texts: Array) -> void:
		for t in texts:
			lines.append(str(t))


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _ids(tier: String) -> Array:
	return XTier.ids(tier).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


func _tianqi_state(diff := 3, line := "war") -> XState:
	var lineup := _ids(XTier.WEAK).slice(0, 5)
	var s := XTianqi.start_new_game(diff, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.flags.tianqi["line"] = line
	s.map_id = 4
	s.set_variable(20, 1)
	XState.current = s
	return s


func _find_floor_map(want_floor: int) -> int:
	var infos = XDB.table("MapInfos")
	if not infos is Array:
		return 0
	for i in range(1, infos.size()):
		if infos[i] is Dictionary and XDungeon.map_floor(i) == want_floor:
			return i
	return 0


func _find_non_floor_map() -> int:
	return 4  # 大厅 Map004，map_floor == 0


func _find_ordinary_troop() -> int:
	var troops = XDB.table("Troops")
	if not troops is Array:
		return 1
	for i in range(1, troops.size()):
		if XZhenqi.GUARDIANS.has(i) or XZhenqi.STAND_IN_GUARDIANS.has(i):
			continue
		var t = troops[i]
		if not t is Dictionary:
			continue
		var ms: Array = t.get("members", [])
		if ms.is_empty():
			continue
		var ok := true
		for m in ms:
			if bool(m.get("hidden", false)) or XEnemy.boss_id(int(m.get("enemyId", 0))):
				ok = false
				break
		if ok:
			return i
	return 1


func _find_dungeon_boss_troop() -> int:
	var troops = XDB.table("Troops")
	if not troops is Array:
		return 0
	for i in range(1, troops.size()):
		if XZhenqi.GUARDIANS.has(i) or XZhenqi.STAND_IN_GUARDIANS.has(i):
			continue
		var t = troops[i]
		if not t is Dictionary:
			continue
		for m in t.get("members", []):
			if not bool(m.get("hidden", false)) and XEnemy.boss_id(int(m.get("enemyId", 0))):
				return i
	return 0


func _make_logic(s: XState, troop_id: int) -> XBattleLogic:
	XState.current = s
	var logic := XBattleLogic.new()
	logic.setup(troop_id, s)
	return logic


func _win_battle(s: XState, troop_id: int, drop_lock := false) -> Dictionary:
	var logic := _make_logic(s, troop_id)
	logic.drop_lock = drop_lock
	var r := logic.rewards()
	logic.grant(r)
	logic.end_battle(0)
	return {"logic": logic, "rewards": r}


func _save_copy(s: XState) -> Dictionary:
	return JSON.parse_string(JSON.stringify(s.to_dict()))


func _reload(d: Dictionary) -> XState:
	var s := XState.from_dict(JSON.parse_string(JSON.stringify(d)))
	XState.current = s
	XTianqiSave.after_load(s)
	return s


func _guardian_troop_for(floor_no: int, prefer_stand_in := false) -> int:
	if prefer_stand_in:
		for t in XZhenqi.STAND_IN_GUARDIANS:
			if int(XZhenqi.STAND_IN_GUARDIANS[t]) == floor_no:
				return int(t)
	for t in XZhenqi.GUARDIANS:
		if int(XZhenqi.GUARDIANS[t]) == floor_no:
			return int(t)
	return 0


func _run() -> void:
	XMessageBox.auto = true
	var prev_unlock := XTestMode.unlock_override
	XTestMode.unlock_override = "user://test_tianqi_jinran_material_no_unlock"
	var prev_enabled := J.ENABLED
	var prev_override := J.material_override
	var prev_tape := J.drop_roll_tape.duplicate()
	var prev_battle_counts := XDungeon.battle_end_counts
	J.ENABLED = true
	J.material_override = 0
	J.drop_roll_tape = []
	XDungeon.battle_end_counts = true

	var m5 := _find_floor_map(5)
	var m15 := _find_floor_map(15)
	var m25 := _find_floor_map(25)
	var m_hall := _find_non_floor_map()
	var ord_troop := _find_ordinary_troop()
	var boss_troop := _find_dungeon_boss_troop()
	_check("setup_env", m5 > 0 and m15 > 0 and m25 > 0 and ord_troop > 0 and boss_troop > 0,
		[m5, m15, m25, ord_troop, boss_troop])

	# ---- 0. 物品「异源」（3401）定义、不可卖、启封可见／西游隐藏 ----
	var mid := J.material_id()
	var s := _tianqi_state()
	var rec := XDB.rec("Items", mid)
	_check("item_3401_tianqi", mid == 3401 and str(rec.get("name", "")) == "异源"
		and int(rec.get("price", -1)) == 0 and not XItemMarks.can_sell(rec)
		and not bool(rec.get("consumable", true)) and int(rec.get("occasion", 0)) == 3
		and XState.item_max(mid) == 9999, rec)
	s.gain_item(mid, 12)
	var gain_ok := s.item_count(mid) == 12
	var aid0 := int(s.party[0])
	J.ensure_bound(s, aid0, true)
	J.ok_tape = [0]
	var adv := J.advance(s, aid0)
	var spend_ok := adv.has("ok") and s.item_count(mid) == 2
	J.ok_tape = []
	s.gain_item(mid, -s.item_count(mid))
	_check("item_3401_bag_and_spend", gain_ok and spend_ok and s.item_count(mid) == 0, [gain_ok, spend_ok, adv])

	var plain := XState.new_game(3, 1, [8, 9, 10])
	XState.current = plain
	_check("item_3401_xiyou_hidden", XDB.rec("Items", mid).is_empty(), XDB.rec("Items", mid))
	XState.current = s

	# ---- 1 & 2. 验收 1（输不发）＆ 验收 2（逃不发）----
	s = _tianqi_state()
	s.map_id = m25
	s.set_variable(20, 10)
	var g10 := _guardian_troop_for(10)
	# 普通战输／逃
	J.drop_roll_tape = [0]
	var l_lose := _make_logic(s, ord_troop)
	l_lose.end_battle(2)  # 败：不走 rewards/grant
	var l_esc := _make_logic(s, ord_troop)
	l_esc.end_battle(1)  # 逃：不走 rewards/grant
	# 守层者只预览 rewards 不 grant：不发、不写 got
	var l_prev := _make_logic(s, g10)
	var prev_r := l_prev.rewards()
	var preview_has := (prev_r.drops as Array).filter(func(d): return int(d.id) == mid).size() == 12
	_check("1_2_battle_lose_escape_preview", s.item_count(mid) == 0 and not J.has_got(s, "g:10") and preview_has,
		[s.item_count(mid), J.has_got(s, "g:10"), preview_has])
	J.drop_roll_tape = []

	# 副本首领输／逃
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.set_variable(XDungeon.VAR_TIER, 4)
	J.drop_roll_tape = [0, 0]
	XDungeon.battle_finished(boss_troop, 2, m25)
	XDungeon.boss_reward(s)
	XDungeon.battle_finished(boss_troop, 1, m25)
	XDungeon.boss_reward(s)
	_check("1_2_dungeon_lose_escape", s.item_count(mid) == 0 and J.drop_roll_tape.size() == 2,
		[s.item_count(mid), J.drop_roll_tape.size()])
	J.drop_roll_tape = []

	# 31～33 与 34～36 输／逃
	var host := SilentHost.new()
	s.set_variable(20, 31)
	await XTianqiRewards.after_map_battle(host, s, 467, 2)
	await XTianqiRewards.after_map_battle(host, s, 467, 1)
	await XTianqiRewards.after_hongjun(host, s, 2)
	await XTianqiRewards.after_hongjun(host, s, 1, "rechallenge34")
	await XTianqiRewards.after_shadow(host, s, "war", 2)
	await XTianqiRewards.after_shadow(host, s, "war", 1, "rechallenge35")
	await XTianqiRewards.after_final(host, s, "war", 2)
	await XTianqiRewards.after_final(host, s, "war", 1, "rechallenge36")
	_check("1_2_rewards_lose_escape", s.item_count(mid) == 0 and not J.has_got(s, "g:31")
		and not J.has_got(s, "jinran|summit|34") and not J.has_got(s, "jinran|summit|35")
		and not J.has_got(s, "jinran|summit|36"))

	# ---- 3. 验收 3（读档不发）----
	s = _tianqi_state()
	s.set_variable(20, 10)
	var snap_before := _save_copy(s)
	_win_battle(s, g10)
	var after_win_cnt := s.item_count(mid)
	var snap_after := _save_copy(s)
	# 读回战前存档：0 个异源、got 无 g:10
	var s_pre := _reload(snap_before)
	var pre_ok := s_pre.item_count(mid) == 0 and not J.has_got(s_pre, "g:10")
	# 读回战后存档：不重复发、仍为 12；再打 10 层也不再发
	var s_post := _reload(snap_after)
	var post_load_cnt := s_post.item_count(mid)
	_win_battle(s_post, g10)
	_check("3_reload_no_grant", after_win_cnt == 12 and pre_ok and post_load_cnt == 12
		and s_post.item_count(mid) == 12 and J.has_got(s_post, "g:10"),
		[after_win_cnt, pre_ok, post_load_cnt, s_post.item_count(mid)])

	# ---- 4. 验收 4（首胜只一次、含替身）＋ 10／20／30 节点 ＋ 31～33 ＋ 34～36 ----
	s = _tianqi_state()
	var sum5 := 0
	var sum10 := 0
	var sum20 := 0
	var sum30 := 0
	var vscreen_30 := 0
	for fl in range(1, 31):
		s.set_variable(20, fl)
		var use_si := (fl in [13, 15, 20, 21, 25, 30])
		var tid := _guardian_troop_for(fl, use_si)
		var res := _win_battle(s, tid, fl == 30)  # 30 层同时测 drop_lock=true
		if fl == 30:
			var grouped := XVictoryScreen.grouped_drops(res.rewards.drops)
			for g in grouped:
				if int(g.kind) == 1 and int(g.id) == mid:
					vscreen_30 = int(g.count)
		if fl == 5:
			sum5 = s.item_count(mid)
		elif fl == 10:
			sum10 = s.item_count(mid)
		elif fl == 20:
			sum20 = s.item_count(mid)
		elif fl == 30:
			sum30 = s.item_count(mid)
	_check("4_guardian_1_30_cumulative", sum5 == 10 and sum10 == 30 and sum20 == 90 and sum30 == 180 and vscreen_30 == 36,
		[sum5, sum10, sum20, sum30, vscreen_30])

	# 同层替身／原版互换重复打（即使 var 20 未加）：绝不再发首胜量
	var before_dup := s.item_count(mid)
	s.set_variable(20, 20)
	_win_battle(s, _guardian_troop_for(20, false))  # 20 层此前用替身打过，现换原版 456
	_win_battle(s, _guardian_troop_for(20, true))
	s.set_variable(20, 30)
	_win_battle(s, _guardian_troop_for(30, false))  # 30 层此前用替身打过，现换原版 466
	_check("4_stand_in_dedup_once", s.item_count(mid) == before_dup, [before_dup, s.item_count(mid)])

	# 34 层鸿钧借 469 敌群不误认 33 层首胜
	host = SilentHost.new()
	s.set_variable(20, 33)
	XTianqiSummit.prepare_hongjun(s)
	var l_hj := _make_logic(s, 469)
	var r_hj := l_hj.rewards()
	l_hj.grant(r_hj)
	await XTianqiRewards.after_map_battle(host, s, 469, 0)
	var hj_no_33 := s.item_count(mid) == before_dup and not J.has_got(s, "g:33")
	# 31～33 真实守层者首胜各 +8（累计 180+24=204）；再打不发
	var l_31 := _make_logic(s, 467)  # 顺便清掉 _last="hongjun"
	l_31.rewards()
	l_31.grant(l_31.rewards())
	s.set_variable(20, 31)
	await XTianqiRewards.after_map_battle(host, s, 467, 0)
	s.set_variable(20, 32)
	await XTianqiRewards.after_map_battle(host, s, 468, 0)
	s.set_variable(20, 33)
	await XTianqiRewards.after_map_battle(host, s, 469, 0)
	var sum33 := s.item_count(mid)
	await XTianqiRewards.after_map_battle(host, s, 467, 0)
	await XTianqiRewards.after_map_battle(host, s, 469, 0)
	_check("4_guardian_31_33_and_hongjun_excl", hj_no_33 and sum33 == 204 and s.item_count(mid) == 204
		and J.has_got(s, "g:31") and J.has_got(s, "g:32") and J.has_got(s, "g:33"),
		[hj_no_33, sum33, s.item_count(mid)])

	# 34～36 首胜各 +10（只一次，来源键 jinran|summit|层）＆ 再挑战各 +6（可重复）
	var c0 := s.item_count(mid)
	await XTianqiRewards.after_hongjun(host, s, 0, "34")
	await XTianqiRewards.after_hongjun(host, s, 0, "34")  # 重复首胜调用不再发
	var c34 := s.item_count(mid) - c0
	await XTianqiRewards.after_shadow(host, s, "war", 0, "35")
	await XTianqiRewards.after_shadow(host, s, "war", 0, "35")
	var c35 := s.item_count(mid) - c0 - c34
	await XTianqiRewards.after_final(host, s, "war", 0, "36")
	await XTianqiRewards.after_final(host, s, "war", 0, "36")
	var c36 := s.item_count(mid) - c0 - c34 - c35
	var c_rep0 := s.item_count(mid)
	await XTianqiRewards.after_hongjun(host, s, 0, "rechallenge34")
	await XTianqiRewards.after_hongjun(host, s, 0, "rechallenge34")
	await XTianqiRewards.after_shadow(host, s, "war", 0, "rechallenge35")
	await XTianqiRewards.after_final(host, s, "war", 0, "rechallenge36")
	var c_rep := s.item_count(mid) - c_rep0
	# 未记首胜的旧通关档直接再挑战，只给再挑战量 6 不给首胜量 10
	var s_old34 := _tianqi_state()
	await XTianqiRewards.after_hongjun(host, s_old34, 0, "rechallenge34")
	_check("4_summit_34_36_first_and_repeat", c34 == 10 and c35 == 10 and c36 == 10 and c_rep == 24
		and J.has_got(s, "jinran|summit|34") and J.has_got(s, "jinran|summit|35") and J.has_got(s, "jinran|summit|36")
		and s_old34.item_count(mid) == 6 and not J.has_got(s_old34, "jinran|summit|34"),
		[c34, c35, c36, c_rep, s_old34.item_count(mid)])

	# ---- 5. 验收 5（挂机和手打一样，且不被屏蔽掉落／挂机自动卖影响）----
	var s_man := _tianqi_state()
	s_man.orb_seed = 602001  # 固定存档种子，消除 80 场 4.2% 随机零命中的偶发抖动
	s_man.map_id = m25
	var s_hu := _reload(_save_copy(s_man))  # 同一存档种子，真实比对挂机与手打
	s_hu.hang_up_active = true
	s_hu.hang_up_origin = Vector2i(1, 1)
	var hu_cfg := XHangUp.settings(s_hu)
	hu_cfg.DropShield = true
	s_hu.pingbi_quality = [true, true, true, true, true, true, true]
	var hu_active := XHangUp.is_active(s_hu)
	var man_hits := 0
	var hu_hits := 0
	var same_every := true
	for k in 80:
		var bm := s_man.item_count(mid)
		var bh := s_hu.item_count(mid)
		_win_battle(s_man, ord_troop, true)
		_win_battle(s_hu, ord_troop, true)
		var dm := s_man.item_count(mid) - bm
		var dh := s_hu.item_count(mid) - bh
		man_hits += dm
		hu_hits += dh
		if dm != dh:
			same_every = false
	XHangUpAuto.after_battle_sell(s_hu)
	_check("5_hangup_equals_manual", hu_active and same_every and man_hits > 0 and man_hits == hu_hits and s_hu.item_count(mid) == hu_hits,
		[hu_active, same_every, man_hits, hu_hits, s_hu.item_count(mid)])

	# ---- 6. 验收 6（不吃难度倍率和掉率加成）＋ 普通战斗三档 ＋ 副本首领四档 ----
	var s_lo := _tianqi_state(1)  # 最低难度
	var s_hi := _tianqi_state(5, "famine")  # 最高难度＋饥荒线＋寻宝猎人＋亡魂汲取
	for a in s_hi.members():
		a.add_state(19)  # 寻宝猎人等状态
	s_hi.set_variable(20, 26)
	s_lo.set_variable(20, 26)
	var band_ok := true
	for pair in [[m5, 8], [m15, 21], [m25, 42]]:
		var mp: int = pair[0]
		var pm: int = pair[1]
		for st: XState in [s_lo, s_hi]:
			st.map_id = mp
			var b0 := st.item_count(mid)
			J.drop_roll_tape = [pm - 1]
			_win_battle(st, ord_troop)
			var hit := st.item_count(mid) - b0
			J.drop_roll_tape = [pm]
			_win_battle(st, ord_troop)
			var miss := st.item_count(mid) - b0 - hit
			if hit != 1 or miss != 0:
				band_ok = false
	_check("6_ordinary_bands_no_diff_drop_mult", band_ok)

	# 副本首领四档（不吃难度倍率与掉率加成，且每场限一次，副本内 Boss 战不在 battle_drops 双重掷）
	var dg_ok := true
	for tier in range(1, 5):
		var mult: int = [4, 6, 8, 10][tier - 1]
		var pm := 42 * mult
		for st: XState in [s_lo, s_hi]:
			st.set_variable(XDungeon.VAR_INSIDE, 1)
			st.set_variable(XDungeon.VAR_TIER, tier)
			var b0 := st.item_count(mid)
			J.drop_roll_tape = [pm - 1]
			XDungeon.battle_finished(boss_troop, 0, m25)
			var t1 := XDungeon.boss_reward(st)
			var hit := st.item_count(mid) - b0
			# 同一场再调一次 boss_reward 不双发
			J.drop_roll_tape = [0]
			XDungeon.boss_reward(st)
			var dup := st.item_count(mid) - b0 - hit
			J.drop_roll_tape = [pm]
			XDungeon.battle_finished(boss_troop, 0, m25)
			XDungeon.boss_reward(st)
			var miss := st.item_count(mid) - b0 - hit - dup
			if hit != 1 or dup != 0 or miss != 0 or not t1.any(func(x): return str(x).contains("异源")):
				dg_ok = false
	# 副本内 Boss 战在 battle_drops 不额外掷普通战斗
	s_lo.map_id = m25
	s_lo.set_variable(XDungeon.VAR_INSIDE, 1)
	J.drop_roll_tape = [0]
	var b_dg := s_lo.item_count(mid)
	_win_battle(s_lo, boss_troop)
	var dg_no_double := s_lo.item_count(mid) == b_dg and J.drop_roll_tape.size() == 1
	J.drop_roll_tape = []
	s_lo.set_variable(XDungeon.VAR_INSIDE, 0)
	s_hi.set_variable(XDungeon.VAR_INSIDE, 0)
	_check("6_dungeon_4tiers_oneshot_no_double", dg_ok and dg_no_double, [dg_ok, dg_no_double])

	# ---- 7. 验收 7（楼层图和副本认层对）----
	var s_fl := _tianqi_state()
	# 楼层图优先：进度在 31（进度层 30），但身处 5 层图 → 仍按 5 层（8‰）而非 21+（42‰）
	s_fl.set_variable(20, 31)
	s_fl.map_id = m5
	J.drop_roll_tape = [8]  # 8 < 42 但不小于 8 → 若误认进度层会掉，正确认楼层图则不掉
	var fl_b := s_fl.item_count(mid)
	_win_battle(s_fl, ord_troop)
	var map_wins_over_var := s_fl.item_count(mid) == fl_b
	# 不带层名的图（大厅／无层名副本）：按进度层−1
	s_fl.map_id = m_hall
	s_fl.set_variable(20, 1)  # 进度层 0 → 不掉
	J.drop_roll_tape = [0]
	_win_battle(s_fl, ord_troop)
	var floor0_no_drop := s_fl.item_count(mid) == fl_b
	s_fl.set_variable(20, 16)  # 进度层 15 → 21‰
	J.drop_roll_tape = [20, 21]
	_win_battle(s_fl, ord_troop)
	var p15_hit := s_fl.item_count(mid) - fl_b
	_win_battle(s_fl, ord_troop)
	var p15_miss := s_fl.item_count(mid) - fl_b - p15_hit
	# 副本首领认层：不带层名副本按进度层−1（var20=16 → 15 层 × 王者 10 = 210‰）
	s_fl.set_variable(XDungeon.VAR_INSIDE, 1)
	s_fl.set_variable(XDungeon.VAR_TIER, 4)
	var df0 := s_fl.item_count(mid)
	J.drop_roll_tape = [209, 210]
	XDungeon.battle_finished(boss_troop, 0, m_hall)
	XDungeon.boss_reward(s_fl)
	var d15_hit := s_fl.item_count(mid) - df0
	XDungeon.battle_finished(boss_troop, 0, m_hall)
	XDungeon.boss_reward(s_fl)
	var d15_miss := s_fl.item_count(mid) - df0 - d15_hit
	J.drop_roll_tape = []
	_check("7_floor_map_and_dungeon_layer", map_wins_over_var and floor0_no_drop
		and p15_hit == 1 and p15_miss == 0 and d15_hit == 1 and d15_miss == 0,
		[map_wins_over_var, floor0_no_drop, p15_hit, p15_miss, d15_hit, d15_miss])

	# ---- 8. 验收 8（J0 第五节：牢妲 EV062 再战 30～33 走 guardian late_repeat，异源不发首胜量）----
	var s_ld := _tianqi_state()
	s_ld.map_id = m_hall
	s_ld.set_variable(20, 30)
	_win_battle(s_ld, XTianqiTrim.GUARDIAN_TROOPS[30])
	var ld_first30 := s_ld.item_count(mid)
	s_ld.set_variable(20, 31)
	# 牢妲再战 30 层：XTianqiDrop.guardian_grades 仍走 late_repeat（6 件），异源 0
	var grades30 = XTianqiDrop.guardian_grades(s_ld, XTianqiTrim.GUARDIAN_TROOPS[30])
	var late_ok := grades30 is Array and (grades30[1] as Array).size() == 6
	J.drop_roll_tape = [0]
	_win_battle(s_ld, XTianqiTrim.GUARDIAN_TROOPS[30])
	var ld_repeat30_zero := s_ld.item_count(mid) == ld_first30 and J.drop_roll_tape.size() == 1
	J.drop_roll_tape = []
	# 已过 30～33 层的旧档（无 got、var20=34）去牢妲再战 30～33：全 0，不补发首胜量
	var s_ld_old := _tianqi_state()
	s_ld_old.map_id = m_hall
	s_ld_old.set_variable(20, 34)
	_win_battle(s_ld_old, XTianqiTrim.GUARDIAN_TROOPS[30])
	await XTianqiRewards.after_map_battle(host, s_ld_old, XTianqiTrim.GUARDIAN_TROOPS[31], 0)
	await XTianqiRewards.after_map_battle(host, s_ld_old, XTianqiTrim.GUARDIAN_TROOPS[32], 0)
	await XTianqiRewards.after_map_battle(host, s_ld_old, XTianqiTrim.GUARDIAN_TROOPS[33], 0)
	_check("8_laoda_30_33_late_repeat_no_first", ld_first30 == 36 and late_ok and ld_repeat30_zero
		and s_ld_old.item_count(mid) == 0,
		[ld_first30, late_ok, ld_repeat30_zero, s_ld_old.item_count(mid)])

	# ---- 9. 藏宝图宝点（1～3 个，不改写原始宝点表；兼容 T688 过滤被挡物品后的候选长度）----
	var s_tr := _tianqi_state()
	var spot: Dictionary = XTreasureMap.spots()[1]
	var orig_items: Array = spot.item
	var orig_len := orig_items.size()
	var base_items: Array = orig_items.filter(func(i): return not bool(s_tr.call("item_gain_blocked", int(i)))) if s_tr.has_method("item_gain_blocked") else orig_items
	var base_len := base_items.size()
	var ext_len := base_len + 1
	var got_cnts := []
	for want_k in range(3):
		# 找 v 满足 v % 80 < 20、v % ext_len == base_len（命中追加的异源）、(v / 80) % 3 == want_k
		var found_v := -1
		for cand in range(1, 50000):
			if cand % 80 < 20 and cand % ext_len == base_len and (cand / 80) % 3 == want_k:
				found_v = cand
				break
		s_tr.gain_item(int(spot.ticket), 1)
		s_tr.rom = {"g": [found_v], "gn": 0, "m": []}
		var b_tr := s_tr.item_count(mid)
		var dig_out := {"toasts": [], "reserve": 0}
		XTreasureMap._dig(s_tr, spot, dig_out)
		got_cnts.append(s_tr.item_count(mid) - b_tr)
	_check("9_treasure_spot_1_to_3", got_cnts == [1, 2, 3] and (spot.item as Array).size() == orig_len,
		[got_cnts, (spot.item as Array).size(), orig_len])

	# ---- 10. 真气试炼不发异源 ----
	var s_tr2 := _tianqi_state()
	s_tr2.map_id = m25
	J.drop_roll_tape = [0]
	var l_trial := _make_logic(s_tr2, ord_troop)
	for e in l_trial.enemies:
		e.zq_trial_loot = true
	var r_trial := l_trial.rewards()
	l_trial.grant(r_trial)
	_check("10_trial_no_jinran", s_tr2.item_count(mid) == 0 and J.drop_roll_tape.size() == 1)
	J.drop_roll_tape = []

	# ---- 11. 开关关着（ENABLED=false）＆ 西游档零改动 ----
	J.ENABLED = false
	var s_off := _tianqi_state()
	s_off.map_id = m25
	s_off.set_variable(20, 10)
	J.drop_roll_tape = [0, 0]
	_win_battle(s_off, g10)
	_win_battle(s_off, ord_troop)
	XDungeon.battle_finished(boss_troop, 0, m25)
	XDungeon.boss_reward(s_off)
	await XTianqiRewards.after_map_battle(host, s_off, 467, 0)
	await XTianqiRewards.after_hongjun(host, s_off, 0, "34")
	var off_ok := s_off.item_count(mid) == 0 and s_off.flags.tianqi.get("jinran") == null
	J.drop_roll_tape = []

	J.ENABLED = true
	var xy := XState.new_game(3, 1, [8, 9, 10])
	XState.current = xy
	xy.map_id = m25
	xy.set_variable(20, 10)
	var xy_flags0 := JSON.stringify(xy.flags)
	J.drop_roll_tape = [0, 0]
	_win_battle(xy, g10)
	_win_battle(xy, ord_troop)
	XDungeon.battle_finished(boss_troop, 0, m25)
	XDungeon.boss_reward(xy)
	await XTianqiRewards.after_map_battle(host, xy, 467, 0)
	await XTianqiRewards.after_hongjun(host, xy, 0, "34")
	var xy_tr := J.treasure_item_id(xy)
	J.drop_roll_tape = []
	_check("11_off_and_xiyou_zero_change", off_ok and xy.item_count(mid) == 0
		and xy_tr == 0 and JSON.stringify(xy.flags) == xy_flags0,
		[off_ok, xy.item_count(mid), xy_tr])

	# ---- 12. logic.random 为空时调 battle_drops：走天启存档随机流，可复现、不调全局随机 ----
	var s_nr := _tianqi_state()
	s_nr.map_id = m25
	J.drop_roll_tape = []
	var proto_nr := _make_logic(s_nr, ord_troop)
	var nr_enemies := proto_nr.enemies
	var hit_seed := -1
	var miss_seed := -1
	for cand_seed in range(1, 500):
		s_nr.orb_seed = cand_seed
		var probe := XBattleLogic.new()
		probe.state = s_nr
		probe.troop_id = ord_troop
		probe.enemies = nr_enemies
		probe.random = null
		var got_nr := J.battle_drops(probe)
		if got_nr.size() == 1 and hit_seed < 0:
			hit_seed = cand_seed
		elif got_nr.is_empty() and miss_seed < 0:
			miss_seed = cand_seed
		if hit_seed > 0 and miss_seed > 0:
			break
	var nr_repro := hit_seed > 0 and miss_seed > 0
	var nr_no_global := true
	if nr_repro:
		for pair in [[hit_seed, 1], [miss_seed, 0]]:
			s_nr.orb_seed = int(pair[0])
			var want_cnt := int(pair[1])
			seed(602999)
			var g_expect := randi()
			seed(602999)
			var l_a := XBattleLogic.new()
			l_a.state = s_nr
			l_a.troop_id = ord_troop
			l_a.enemies = nr_enemies
			l_a.random = null
			var d_a := J.battle_drops(l_a)
			var g_after := randi()
			if g_after != g_expect:
				nr_no_global = false
			seed(111111)
			var l_b := XBattleLogic.new()
			l_b.state = s_nr
			l_b.troop_id = ord_troop
			l_b.enemies = nr_enemies
			l_b.random = null
			var d_b := J.battle_drops(l_b)
			seed(999999)
			var l_c := XBattleLogic.new()
			l_c.state = s_nr
			l_c.troop_id = ord_troop
			l_c.enemies = nr_enemies
			l_c.random = null
			var d_c := J.battle_drops(l_c)
			if d_a.size() != want_cnt or JSON.stringify(d_a) != JSON.stringify(d_b) \
				or JSON.stringify(d_a) != JSON.stringify(d_c) or l_a.random != null:
				nr_repro = false
			if want_cnt == 1 and (d_a.is_empty() or int(d_a[0].id) != mid):
				nr_repro = false
	_check("12_null_random_reproducible_no_global_rng", nr_repro and nr_no_global,
		[hit_seed, miss_seed, nr_repro, nr_no_global])

	# 还原静态状态
	XTestMode.unlock_override = prev_unlock
	J.ENABLED = prev_enabled
	J.material_override = prev_override
	J.drop_roll_tape = prev_tape
	XDungeon.battle_end_counts = prev_battle_counts

	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", JSON.stringify(x.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
