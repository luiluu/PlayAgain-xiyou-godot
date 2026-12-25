extends Node
## 【cc·T548·未经审查】天启篇魔冠头顶（7940）成长只算最高层往下 3 层内的战斗（Kyo 11-26 事项 79「最高层往下3层内。改到启封档」）。
## - 纯数据：crown_floor_ok_facts 窗口 3（主塔／野外、深渊封顶 29、王者副本、七印里副本、终局战口径同 floor_ok_facts）；三人的 5 不变。
## - 真天启篇档：高层胜利涨、低层胜利不涨不减（这一场照常结算、遭遇序号＋1、重打不重掷）；低层倒下照旧减半。
## - 回退开关 CROWN_FLOOR 两态；表里 crown_window 改了跟着变；说明卡天启篇有提示行、西游档没有。
## - 真实 XBattleLogic.setup＋end_battle(0)（返修 P1-1／P3-1）：七印 7 个里副本＋Boss 场、四骑士 36 层图本体、大厅再挑战 35 层影子／36 层本体都涨；SL 重打不重掷。
## - 西游档：低层照涨，说明行与改前逐字一样（隔离）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const G := preload("res://modes/xiyou/core/tianqi_growth.gd")
var results: Array = []
var kit: Kit
var s: XState
var wearer: XActor


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _map_of_floor(f: int) -> int:
	for i in range(1, 1000):
		var info := XDB.rec("MapInfos", i)
		if info.is_empty() or str(info.get("name", "")).begins_with("深渊"):
			continue
		if XDungeon.map_floor(i) == f:
			return i
	return 0


func _wear(st: XState, a: XActor) -> void:
	a._lv = maxi(a._lv, 60)  # 头顶有等级要求
	st.gain_gear("armor", XDemonCrown.ARMOR, 1)
	var it: Dictionary = st.gear.filter(XDemonCrown.is_gear).back()
	var slot := a.equip_slots().find(17)
	if not XEquipment.change(st, a, slot, it):
		a.equips[slot] = it
		st.gear.erase(it)
	a.refresh_passive()


func _bonus(st: XState, a: XActor) -> float:
	return XDemonCrown.bonus(XDemonCrown.gear(a))


func _fight(st: XState, map_id: int, result := 0, during = null) -> void:
	st.map_id = map_id
	XDemonCrown.begin(st, 3, func(): return 0.5)
	if during != null:
		(during as Callable).call()
	XDemonCrown.finish(st, result)


func _die_once(a: XActor) -> void:
	a.add_state(1)
	a.remove_state(1)
	a.hp = 1.0


func _rows(st: XState) -> Dictionary:
	var p = XDemonCrown.record(st)
	return p.battles if p != null else {}


## 说明原文去掉空行（describe 每重写一次都多留空行，是改前就有的，不算差别）
func _note(st: XState, a: XActor) -> String:
	return "\n".join(str(XDemonCrown.gear(a).get("note", "")).split("\n", false))


func _facts() -> void:
	G.reload_table()
	var F := G.crown_floor_ok_facts
	_check("cw_window_3", G.crown_window() == 3)
	_check("cw_33_30", F.call({"progress": 33, "map_floor": 30}))
	_check("cw_33_33", F.call({"progress": 33, "map_floor": 33}))
	_check("cw_33_29_no", not F.call({"progress": 33, "map_floor": 29}))
	_check("cw_10_7", F.call({"progress": 10, "map_floor": 7}))
	_check("cw_10_6_no", not F.call({"progress": 10, "map_floor": 6}))
	_check("cw_2_0", F.call({"progress": 2, "map_floor": 0}))  # 开局（已通 2 层）大厅层号 0 也算：0 ≥ −1
	_check("cw_abyss_26", F.call({"progress": 33, "map_floor": 26, "abyss": true}))  # min(33,29)−3＝26
	_check("cw_abyss_25_no", not F.call({"progress": 33, "map_floor": 25, "abyss": true}))
	_check("cw_abyss_0_no", not F.call({"progress": 2, "map_floor": 0, "abyss": true}))
	_check("cw_king", F.call({"progress": 33, "map_floor": 1, "king": true}))
	_check("cw_qiyin", F.call({"progress": 33, "map_floor": 0, "qiyin": true}))
	_check("cw_finale", F.call({"progress": 33, "map_floor": 0, "finale": true}))
	# 三人的窗口 5 不动
	_check("three_window_5", G.floor_ok_facts({"progress": 33, "map_floor": 28}) and not G.floor_ok_facts({"progress": 33, "map_floor": 27}))
	_check("three_abyss_24", G.floor_ok_facts({"progress": 33, "map_floor": 24, "abyss": true}))
	# 三人总开关关掉不影响头顶，头顶开关关掉不影响三人
	G.ENABLED = false
	_check("crown_ignores_growth_switch", not F.call({"progress": 33, "map_floor": 29}))
	G.ENABLED = true
	G.CROWN_FLOOR = false
	_check("crown_switch_off_facts", F.call({"progress": 33, "map_floor": 1}))
	_check("three_ignore_crown_switch", not G.floor_ok_facts({"progress": 33, "map_floor": 27}))
	G.CROWN_FLOOR = true
	# 表里改窗口跟着变
	var fr: Dictionary = G.data().floor_rule
	fr.crown_window = 1
	_check("cw_table_1", F.call({"progress": 33, "map_floor": 32}) and not F.call({"progress": 33, "map_floor": 31}))
	fr.crown_window = 3


func _tianqi() -> void:
	s = Kit.new_game()
	s.set_variable(20, 34)  # 已通主塔 33 层
	var hi := _map_of_floor(31)
	var edge := _map_of_floor(30)
	var lo := _map_of_floor(29)
	var low := _map_of_floor(1)
	_check("tq_maps", hi > 0 and edge > 0 and lo > 0 and low > 0, [hi, edge, lo, low])
	wearer = s.battle_members()[0]
	_wear(s, wearer)
	_check("tq_wear", not XDemonCrown.gear(wearer).is_empty())
	s.map_id = low
	_check("tq_real_low_no", not G.crown_floor_ok(s))
	s.map_id = edge
	_check("tq_real_edge_ok", G.crown_floor_ok(s))
	# 高层赢：涨
	_fight(s, hi)
	var b1 := _bonus(s, wearer)
	_check("tq_hi_grows", b1 > 0.99, b1)
	_fight(s, edge)
	var b2 := _bonus(s, wearer)
	_check("tq_edge_grows", b2 > b1, [b1, b2])
	# 低层赢：不涨、不减，这一场照常结算、序号＋1
	var seq := int(s.flags.get(XDemonCrown.SEQ_FLAG, 0))
	_fight(s, lo)
	_check("tq_lo_no_grow", _bonus(s, wearer) == b2, [b2, _bonus(s, wearer)])
	_check("tq_lo_seq", int(s.flags.get(XDemonCrown.SEQ_FLAG, 0)) == seq + 1)
	_check("tq_lo_settled", not _rows(s).has("b:%d" % seq) or bool(_rows(s)["b:%d" % seq].get("settled", false)), _rows(s))
	_fight(s, low)
	_check("tq_low_no_grow", _bonus(s, wearer) == b2)
	# 低层倒下：照旧减半
	_fight(s, low, 0, func(): _die_once(wearer))
	var b3 := _bonus(s, wearer)
	_check("tq_low_death_halves", is_equal_approx(b3, b2 * 0.5), [b2, b3])
	# 低层输：不涨（本来就不涨）
	_fight(s, low, 1)
	_check("tq_low_lose", _bonus(s, wearer) == b3)
	# 说明卡：天启篇有提示行，显示在成长行下面（同位置后插的在前，所以提示行写在前）
	var note := _note(s, wearer)
	var hint_at := note.find("text=" + XDemonCrown.HINT_MARK)
	var grow_at := note.find("text=成长：八项全属性")
	_check("tq_hint_note", hint_at >= 0 and grow_at > hint_at and note.count("text=" + XDemonCrown.HINT_MARK) == 1 and note.contains("仅最高层往下 3 层内、高难与终局副本获胜时成长"), note)
	var card := "\n".join(XHelpCard.content(XDemonCrown.gear(wearer), "armor", false, 400.0).map(func(r): return str(r[0])))
	var c_grow := card.find("成长：八项全属性")
	var c_hint := card.find("往下 3 层内")
	_check("tq_hint_card_below_growth", c_grow >= 0 and c_hint > c_grow, card)
	_check("tq_hint_card_text", card.replace("\n", "").contains("※仅最高层往下 3 层内、高难与终局副本获胜时成长") and not card.contains("※※"), card)  # T892／T893 定稿
	print("CARD_TEXT=", JSON.stringify(card))
	XDemonCrown.describe(XDemonCrown.gear(wearer))
	_check("tq_hint_once_after_redescribe", _note(s, wearer).count("text=" + XDemonCrown.HINT_MARK) == 1)
	# 回退开关关掉：低层照涨，提示行去掉
	G.CROWN_FLOOR = false
	_fight(s, low)
	_check("tq_off_low_grows", _bonus(s, wearer) > b3, [b3, _bonus(s, wearer)])
	XDemonCrown.describe(XDemonCrown.gear(wearer))
	_check("tq_off_no_hint", not _note(s, wearer).contains("text=" + XDemonCrown.HINT_MARK))
	G.CROWN_FLOOR = true
	XDemonCrown.describe(XDemonCrown.gear(wearer))
	# 读档后照判：存读一次，低层仍不涨
	s = kit.roundtrip()
	wearer = s.actor(int(wearer.actor_id))
	var b4 := _bonus(s, wearer)
	_fight(s, low)
	_check("tq_reload_low_no_grow", s != null and _bonus(s, wearer) == b4, b4)
	_fight(s, hi)
	_check("tq_reload_hi_grows", _bonus(s, wearer) > b4)


## T548 返修（小A 核查 P1-1／P3-1）：走真实 XBattleLogic.setup＋end_battle(0)。
## 结算在 endBattle 最外层，四骑士／七印里副本的标记那时已清，所以开战时留快照；这里核七印 7 个里副本、四骑士本体（36 层图）、大厅再挑战 35 层影子／36 层本体都涨，
## 普通低层不涨，SL 读回开战前档重打同一遭遇序号不涨不重掷。
func _real(st: XState, map_id: int, troop: int, prep = null) -> XBattleLogic:
	st.map_id = map_id
	if prep != null:
		(prep as Callable).call()
	var lg := XBattleLogic.new()
	lg.setup(troop, st)
	return lg


func _real_fight(tag: String, map_id: int, troop: int, want_grow: bool, prep = null, check_meta := "", want_floor = null) -> void:
	var a := s.actor(int(wearer.actor_id))
	var b0 := _bonus(s, a)
	var seq := int(s.flags.get(XDemonCrown.SEQ_FLAG, 0))
	var lg := _real(s, map_id, troop, prep)
	var before_ok := G.crown_floor_ok(s, lg)
	var meta_on := check_meta == "" or lg.has_meta(check_meta)
	lg.end_battle(0)
	var b1 := _bonus(s, a)
	_check("e2e_%s_meta" % tag, meta_on, check_meta)
	_check("e2e_%s_before" % tag, before_ok == (want_grow if want_floor == null else bool(want_floor)), [before_ok, XTianqiGrowth.facts(s, lg)])
	_check("e2e_%s_%s" % [tag, "grows" if want_grow else "no_grow"], (b1 > b0) == want_grow, [b0, b1, map_id, troop])
	_check("e2e_%s_seq" % tag, int(s.flags.get(XDemonCrown.SEQ_FLAG, 0)) == seq + 1)


func _e2e() -> void:
	s = Kit.new_game()
	s.set_variable(20, 34)  # 已通主塔 33 层
	wearer = s.battle_members()[0]
	_wear(s, wearer)
	var low := _map_of_floor(1)
	var hi := _map_of_floor(31)
	# 普通战：高层涨、低层不涨（对照）
	_real_fight("plain_hi", hi, 1, true)
	_real_fight("plain_low", low, 1, false)
	# 七印 7 个里副本（借来的地图都在 0～19 层，低于 33−3）：照样涨
	var qd: Dictionary = XTianqiQiyin.data().get("seals", {})
	for k in XTianqiQiyin.seal_keys():
		var info: Dictionary = qd[k]
		var troops: Array = info.get("troops", [])
		var key := str(k)
		_real_fight("qiyin_" + key, int(info.map), int(troops[0]), true, func(): XTianqiQiyinRule.prepare(key), XTianqiQiyinRule.META)
	# 七印 Boss 场（第三场）也算
	var mo: Dictionary = qd["mo"]
	_real_fight("qiyin_mo_boss", int(mo.map), int(mo.troops[2]), true, func(): XTianqiQiyinRule.prepare("mo", true), XTianqiQiyinRule.META)
	# 四骑士：36 层正打本体（Map 158，层号 20）、大厅再挑战 36 层本体、35 层影子
	_real_fight("horse_body_158", 158, 0, true, func(): XTianqiHorsemen.prepare("war", s), XTianqiHorsemen.META)
	_real_fight("horse_body_lobby", 4, 0, true, func(): XTianqiHorsemen.prepare("death", s), XTianqiHorsemen.META)
	_real_fight("horse_shadow_lobby", 4, 0, true, func(): XTianqiHorsemen.prepare("plague", s, "shadow"), XTianqiHorsemen.META)
	# 回退开关关掉：普通低层照涨（回到 T548 之前）
	G.CROWN_FLOOR = false
	_real_fight("off_plain_low", low, 1, true)
	G.CROWN_FLOOR = true
	# 结算时标记确实已清（不留快照就会判错，这条看的是根因还在、快照有用）
	var lg := _real(s, 158, 0, func(): XTianqiHorsemen.prepare("war", s))
	lg.end_battle(0)
	_check("e2e_meta_cleared_after_end", not G.crown_floor_ok(s, lg), XTianqiGrowth.facts(s, lg))
	# T901：启封档不写外部账本，成长与序号随本档保存；低层赢不涨、读回同档序号复原，改打高层正常涨层；Map162 掉落按确定性随机流读档同结果
	_check("e2e_tq_no_external_ledger", XDemonCrown.record(s) == null and not FileAccess.file_exists(XDemonCrown.path()))
	_check("e2e_sl_save", kit.save())
	var seq := int(s.flags.get(XDemonCrown.SEQ_FLAG, 0))
	_real_fight("sl_first", low, 1, false)
	s = kit.reload()
	_check("e2e_sl_reload_seq", s != null and int(s.flags.get(XDemonCrown.SEQ_FLAG, 0)) == seq)
	_real_fight("sl_again", low, 1, false)
	s = kit.reload()
	_real_fight("sl_hi_same_ordinal", hi, 1, true, null, "", true)  # T901：启封本档记成长，读回战前档改打高层正常涨层
	# 同档读档重打同一场 Map162 合格深渊：确定性掉落掷点完全一致
	s = kit.reload()
	s.map_id = 162
	var r1 := XDemonCrown.tq_drop_roll(s, seq, 539)
	s = kit.reload()
	s.map_id = 162
	var r2 := XDemonCrown.tq_drop_roll(s, seq, 539)
	_check("e2e_sl_drop_roll_same", absf(r1 - r2) < 1e-12, [r1, r2])


func _xiyou() -> void:
	var x := XState.new_game(2, 1, [8, 9, 10])
	XState.current = x
	x.battle_slots = [1, 8, 9, 10]
	x.set_variable(20, 34)
	_check("xy_not_tianqi", not XTianqi.active(x))
	var a: XActor = x.actor(1)
	_wear(x, a)
	var note_on := _note(x, a)
	G.CROWN_FLOOR = false
	XDemonCrown.describe(XDemonCrown.gear(a))
	var note_off := _note(x, a)
	G.CROWN_FLOOR = true
	XDemonCrown.describe(XDemonCrown.gear(a))
	_check("xy_note_same", note_on == note_off and note_on == _note(x, a) and not note_on.contains("text=" + XDemonCrown.HINT_MARK), [note_on, note_off])
	_check("xy_hint_empty", G.crown_hint(x) == "" and G.crown_floor_ok(x))
	var low := _map_of_floor(1)
	var b0 := _bonus(x, a)
	_fight(x, low)
	_check("xy_low_grows", _bonus(x, a) > b0, [b0, _bonus(x, a)])
	_fight(x, 4)
	_check("xy_grows_again", _bonus(x, a) > b0 + 1.5)


func _run() -> void:
	XTianqi.JOIN_GIFTS = false
	kit = Kit.new("xiyou_demon_crown_floor")
	XDemonCrown.path_override = ProjectSettings.globalize_path(kit.dir).path_join("crown_progress_test.json")
	DirAccess.remove_absolute(XDemonCrown.path_override)
	XDemonCrown.forget_ledger()
	XDemonCrown.storage_error = ""
	_facts()
	_tianqi()
	_e2e()
	XDemonCrown.forget_ledger()
	XDemonCrown.storage_error = ""
	_xiyou()
	XDemonCrown.path_override = ""
	XDemonCrown.forget_ledger()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
