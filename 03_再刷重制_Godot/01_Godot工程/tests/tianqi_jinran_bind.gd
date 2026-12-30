extends Node
## 法宝浸染 J2 接线专项（T598；设计稿 天启篇_法宝浸染_v0.5 3.2「最小验收」、4.1、4.5、4.6、第十节；D300 三人口径）。
## 块名前的数字＝派单验收号；3.2 最小验收逐项一个块（mv_ 前缀）。每项都断言「恰好一件本命；入队后身上穿着的就是 bound 实例，或它在背包且登记了重试」。

const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _new(lineup: Array) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		_join(s, int(id))
	s.map_id = 0
	XState.current = s
	return s


## 入队（同 take_draw：add_actor 后 wear_left）
func _join(s: XState, id: int) -> void:
	XState.current = s
	XTianqi._joining = true
	s.add_actor(id)
	XTianqi._joining = false
	XTianqi.wear_left(s, id)


func _owned(s: XState) -> Array:
	return J._owned(s)


## 这个人名下带 jinran 的件（按本命表的合法底本）
func _marked(s: XState, id: int) -> Array:
	var bases := J.legal_bases(id)
	return _owned(s).filter(func(e): return bases.has(int(e.get("base", 0))) and e.get(J.FIELD) is Dictionary)


func _worn(s: XState, id: int, item) -> bool:
	return item != null and s.actor(id).raw_equip_list().any(func(e): return is_same(e, item))


## 合同：恰好一件本命；穿着，或在背包且登记了重试（retry 为真时）
func _one(s: XState, id: int, need_worn := true) -> Array:
	var it = J.bound_item(s, id)
	var m := _marked(s, id)
	var ok: bool = it != null and m.size() == 1 and is_same(m[0], it)
	if ok and need_worn:
		ok = _worn(s, id, it) or (s.gear.any(func(e): return is_same(e, it)) and (J._retry.get(id, []) as Array).has(str(it.instanceId)))
	return [ok, {"id": id, "bound": it != null, "marked": m.size(), "worn": _worn(s, id, it),
		"base": int(it.get("base", 0)) if it != null else 0}]


func _count_base(s: XState, base: int) -> int:
	return _owned(s).filter(func(e): return str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == base).size()


func _save(s: XState) -> Dictionary:
	return JSON.parse_string(JSON.stringify(s.to_dict()))


func _reload(d: Dictionary) -> XState:
	var s := XState.from_dict(JSON.parse_string(JSON.stringify(d)))
	XState.current = s
	return s


func _js(x) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(x)))


func _slot_of(a: XActor, item) -> int:
	for i in range(a.equips.size()):
		if is_same(a.equips[i], item):
			return i
	return -1


## 现开放名册（同 J0 口径：三档候选去掉停用的，加五条悟、轮回者·里德）
func _roster() -> Array:
	var ids := []
	for t in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTianqiSkills.ids(t, true):
			if not XImportedBalance.is_disabled_actor(int(id)) and not ids.has(int(id)):
				ids.append(int(id))
	if not ids.has(XGojo.ACTOR):
		ids.append(XGojo.ACTOR)
	if not XTianqiReid.locked(XTianqiReid.ACTOR) and not ids.has(XTianqiReid.ACTOR):
		ids.append(XTianqiReid.ACTOR)
	ids.sort()
	return ids


func _weak(n: int, skip: Array = []) -> Array:
	return XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id) \
		and not skip.has(int(id)) and J.benming_row(int(id)).has("base") and not J.benming_row(int(id)).has("side") \
		and not J.benming_row(int(id)).has("up") and XTianqi.horn_gifts(int(id)).gear.is_empty()).slice(0, n)


func _run() -> void:
	XMessageBox.auto = true
	XTestMode.unlock_override = "user://test_tianqi_jinran_bind_no_unlock"  # 本机开着测试模式：这里一律按关着测
	print("XTestMode enabled=", XTestMode.enabled(), " unlocked=", XTestMode.unlocked())
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {XTianqiReid.ACTOR: true}  # T915：轮回者·里德开放时也在名册里
	J.ENABLED = true

	# ---- 6 本命表＝现开放名册＋还没开放、已配好专属法宝的 181 芙空、182 咩咩子（T918） ----
	var roster := _roster()
	var table: Dictionary = J.data().get("benming", {})
	var tk := table.keys().map(func(k): return int(k))
	tk.sort()
	var want_tk := roster + [181, 182]
	want_tk.sort()
	_check("6_table_is_roster", roster.size() == 155 and tk == want_tk, [roster.size(), tk.size(), want_tk.filter(func(x): return not tk.has(x)), tk.filter(func(x): return not want_tk.has(x))])

	# ---- 5 逐人对齐：每人一个新档单独入队，断言合同（自选的五人断言「等玩家选」且没生成） ----
	var bad := []
	var picks := []
	for id in roster:
		var s := _new([])
		_join(s, id)
		var row := J.benming_row(id)
		if row.has("pick"):
			var opts := J.pick_options(s, id)
			if J.bound_item(s, id) != null or _marked(s, id).size() != 0 or opts.size() != (row.pick as Array).size():
				bad.append({"id": id, "pick": opts.size()})
			picks.append(id)
			continue
		var r := _one(s, id)
		if not r[0] or int(r[1].base) != (int(row.base) if not row.has("forms") else int(r[1].base)) or _count_base(s, int(row.base)) != 1:
			bad.append(r[1])
	_check("5_all_roster_bound", bad.is_empty(), bad.slice(0, 8))
	_check("5_pick_five", picks == [3, 79, 96, 99, 105], picks)

	# ---- 3.2 最小验收 ----
	# 首次开局阵容
	var lineup := _weak(5)
	var s0 := _new(lineup)
	var ok0 := lineup.size() == 5
	for id in lineup:
		ok0 = ok0 and _one(s0, int(id))[0]
	_check("mv_lineup", ok0, lineup.map(func(id): return _one(s0, int(id))[1]))
	# 后续通关招募（没有号角赠品的人：生成一件、穿上）
	var nogift := int(_weak(1, lineup)[0])
	_join(s0, nogift)
	_check("mv_draw_nogift", _one(s0, nogift)[0] and _count_base(s0, int(J.benming_row(nogift).base)) == 1, _one(s0, nogift)[1])
	# 号角给法宝的人（84 小毒：号角赠品 4514，激活的就是那件赠品，没多生成）
	_join(s0, 84)
	_check("mv_horn_gift", _one(s0, 84)[0] and _count_base(s0, 4514) == 1 and str(J.bound_item(s0, 84).get("instanceId")) != "", _one(s0, 84)[1])
	# 原装带法宝的人（92：原装 4518）
	_join(s0, 92)
	_check("mv_native", _one(s0, 92)[0] and _count_base(s0, 4518) == 1, _one(s0, 92)[1])

	# 13 个模块角色；屠苏、璇单列：绑定的是身上那件遗物，背包里没有多出的同名件
	var mod_bad := []
	for id in [167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179]:
		var sm := _new([])
		_join(sm, id)
		var r := _one(sm, id)
		if not r[0]:
			mod_bad.append(r[1])
	_check("mv_modules_13", mod_bad.is_empty(), mod_bad)
	for pair in [[176, 4047, "mv_tusu"], [177, 4048, "mv_xuan"]]:
		var st := _new([])
		_join(st, int(pair[0]))
		var it = J.bound_item(st, int(pair[0]))
		var bag_same := st.gear.filter(func(e): return str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == int(pair[1])).size()
		_check(pair[2], _worn(st, int(pair[0]), it) and int(it.base) == int(pair[1]) and bag_same == 0 and _count_base(st, int(pair[1])) == 1,
			[_worn(st, int(pair[0]), it), bag_same, _count_base(st, int(pair[1]))])
	# 模块发货前背包里已有一件未穿的合法件（屠苏）：恰好一件本命、穿着
	var sp := _new([])
	sp.gain_gear("armor", 4047, 1)
	_join(sp, 176)
	_check("mv_module_prebag", _one(sp, 176)[0] and _marked(sp, 176).size() == 1, [_one(sp, 176)[1], _count_base(sp, 4047)])

	# 五条悟：眼罩是本命；不能被喂掉（预览和实际都拦）
	var sg := _new([])
	_join(sg, XGojo.ACTOR)
	var mask = J.bound_item(sg, XGojo.ACTOR)
	_check("mv_gojo_bound", _one(sg, XGojo.ACTOR)[0] and mask != null and int(mask.base) == XGojo.ARMOR, _one(sg, XGojo.ACTOR)[1])
	_join(sg, nogift)
	var fb = J.bound_item(sg, nogift)
	var ga := sg.actor(XGojo.ACTOR)
	XEquipment.change(sg, ga, _slot_of(ga, mask), null)  # 脱下放进背包，才轮得到喂入判断
	var pre := XFabaoFeed.feed(sg, fb, [mask], null, true)
	var real := XFabaoFeed.feed(sg, fb, [mask], sg.actor(nogift), false)
	_check("mv_gojo_no_feed", XFabaoFeed.reason(sg, fb, mask) == "本命法宝不可喂入" and int(pre.used) == 0 and int(real.used) == 0
		and sg.gear.any(func(e): return is_same(e, mask)), [XFabaoFeed.reason(sg, fb, mask), pre.used, real.used])
	J.ENABLED = false
	_check("mv_gojo_feed_off", XFabaoFeed.reason(sg, fb, mask) != "本命法宝不可喂入", XFabaoFeed.reason(sg, fb, mask))
	J.ENABLED = true

	# 旧档：开关关着入队（没绑），摆成已穿／未穿／多件／无实例，开开关读档迁移
	var ids4 := _weak(4)
	J.ENABLED = false
	var so := _new(ids4)
	J.ENABLED = true
	var a_worn := int(ids4[0])
	var a_bag := int(ids4[1])
	var a_multi := int(ids4[2])
	var a_none := int(ids4[3])
	var pre_ok := so.flags.tianqi.get("jinran") == null and _owned(so).all(func(e): return not e.has(J.FIELD))
	for id in [a_worn, a_bag, a_multi]:
		so.gain_gear("armor", int(J.benming_row(id).base), 1)
	var w_item = so.gear[so.gear.size() - 3]
	XTianqi._wear_items(so, so.actor(a_worn), [w_item])
	so.gain_gear("armor", int(J.benming_row(a_multi).base), 1)
	var multi := so.gear.filter(func(e): return int(e.get("base", 0)) == int(J.benming_row(a_multi).base))
	XMagicWeapon.gain_exp(multi[1], 5000.0, null)  # 后拿的那件等级高：该挑它
	var hi_iid := str(multi[1].instanceId)
	var old_save := _save(so)
	var mig := _reload(old_save)
	_check("mv_old_preoff", pre_ok)
	_check("mv_old_worn", _one(mig, a_worn)[0] and _worn(mig, a_worn, J.bound_item(mig, a_worn)), _one(mig, a_worn)[1])
	_check("mv_old_bag", _one(mig, a_bag, false)[0] and not _worn(mig, a_bag, J.bound_item(mig, a_bag)), _one(mig, a_bag, false)[1])
	_check("mv_old_multi", _one(mig, a_multi, false)[0] and str(J.bound_item(mig, a_multi).instanceId) == hi_iid
		and _count_base(mig, int(J.benming_row(a_multi).base)) == 2, [str(J.bound_item(mig, a_multi).instanceId), hi_iid])
	_check("mv_old_none", _one(mig, a_none, false)[0] and mig.gear.any(func(e): return is_same(e, J.bound_item(mig, a_none))), _one(mig, a_none, false)[1])
	# 迁移可重复执行：再读一次、再跑一次 after_load，结果逐字同
	var once := _js(_save(mig))
	XTianqiSave.after_load(mig)
	var twice := _reload(_save(mig))
	_check("mv_old_idempotent", _js(_save(mig)) == once and _js(_save(twice)) == once)
	# 读档重来同一结果：同一份旧档读两次，生成的那件和掷的第 1 格一模一样
	var again := _reload(old_save)
	_check("mv_reload_same", _js(J.bound_item(again, a_none)) == _js(J.bound_item(_reload(old_save), a_none))
		and _js(J.bound_item(again, a_none)) == _js(J.bound_item(_reload(once_dict(once)), a_none)))

	# 重复入队：离队前脱下本命，再入队穿回的是原本命实例
	var sr := _new(_weak(1))
	var rid := int(sr.party[0])
	var rit = J.bound_item(sr, rid)
	var riid := str(rit.instanceId)
	var ra := sr.actor(rid)
	XEquipment.change(sr, ra, _slot_of(ra, rit), null)
	sr.remove_actor(rid)
	_join(sr, rid)
	_check("mv_rejoin", _one(sr, rid)[0] and str(J.bound_item(sr, rid).instanceId) == riid and _worn(sr, rid, J.bound_item(sr, rid))
		and _marked(sr, rid).size() == 1, _one(sr, rid)[1])
	# 玩家脱下本命后读档不被强制换回
	XEquipment.change(sr, ra, _slot_of(ra, J.bound_item(sr, rid)), null)
	var sl := _reload(_save(sr))
	_check("mv_off_stays_off", not _worn(sl, rid, J.bound_item(sl, rid)) and str(J.bound_item(sl, rid).instanceId) == riid and _one(sl, rid, false)[0])

	# 开关关→开→关：关时本命锁解除，玩家自己的出售锁照旧
	var sw := _new(_weak(1))
	var wid := int(sw.party[0])
	var wit = J.bound_item(sw, wid)
	var wa := sw.actor(wid)
	XEquipment.change(sw, wa, _slot_of(wa, wit), null)
	var lock_on := not XItemMarks.can_sell(wit) and XSafeSell.reason(sw, wit) == "本命" and not XItemMarks.sellable_gear(sw, range(16)).has(wit)
	var gold0 := sw.gold
	XItemMarks.sell(sw, wit, 1)
	var sell_blocked := sw.gold == gold0 and sw.gear.any(func(e): return is_same(e, wit))
	wit.name = str(wit.name) + XItemMarks.LOCK  # 玩家自己点的出售锁
	J.ENABLED = false
	var off_ok := not J.is_benming(sw, wit) and XItemMarks.is_locked(sw, wit) and XSafeSell.reason(sw, wit) == "锁定"
	wit.name = str(wit.name).replace(XItemMarks.LOCK, "")
	var off_sellable := XItemMarks.can_sell(wit) == XItemMarks.can_sell(_strip(wit))
	J.ENABLED = true
	_check("mv_switch_lock_on", lock_on and sell_blocked, [XItemMarks.can_sell(wit), XSafeSell.reason(sw, wit), sell_blocked])
	_check("mv_switch_off", off_ok and off_sellable)
	_check("mv_switch_on_again", J.is_benming(sw, wit) and not XItemMarks.can_sell(wit) and _one(sw, wid, false)[0])

	# 强化换件（P2-1）：狗逍遥本命紫电走真实换装 XEquipment.change 换上紫电*极，返回时当场搬走完整 jinran 与绑定表；补重复换装、读档、未能穿上及四组全覆
	var su := _new([])
	_join(su, 1)
	var a1 := su.actor(1)
	a1.change_level(80)
	var u0 = J.bound_item(su, 1)
	u0[J.FIELD].tier = 4
	u0[J.FIELD].slots = [{"key": "suiji", "tone": "nong"}, {"key": "dangzai", "tone": "dan"}, {"key": "manying", "tone": "dan"}]
	u0[J.FIELD].pending = {"kind": "wash", "slot": 2, "old": {"key": "dangzai", "tone": "dan"}, "cands": [{"key": "yishi", "tone": "nong"}]}
	u0[J.FIELD].wash_marks = 3
	u0[J.FIELD].n = 7
	var keep := _js(u0[J.FIELD])
	var u_slot := _slot_of(a1, u0)
	su.gain_gear("armor", 4512, 1)
	var up: Dictionary = su.gear[su.gear.size() - 1]
	var ch_ok := XEquipment.change(su, a1, u_slot, up)
	var u1 = J.bound_item(su, 1)
	_check("mv_upgrade_move", ch_ok and is_same(u1, up) and str(J.book(su).bound.get("1", "")) == str(up.instanceId)
		and _js(up[J.FIELD]) == keep and not u0.has(J.FIELD) and _marked(su, 1).size() == 1,
		[ch_ok, u1 != null and is_same(u1, up), u0.has(J.FIELD)])
	# 重复换装：穿回旧件、再穿第二件强化件、再穿回原强化件，绑定始终留在原强化件 up
	su.gain_gear("armor", 4512, 1)
	var up2: Dictionary = su.gear[su.gear.size() - 1]
	var rep1 := XEquipment.change(su, a1, u_slot, u0)
	var rep2 := XEquipment.change(su, a1, u_slot, up2)
	var rep3 := XEquipment.change(su, a1, u_slot, up)
	_check("mv_upgrade_repeat", rep1 and rep2 and rep3 and is_same(J.bound_item(su, 1), up)
		and _js(up[J.FIELD]) == keep and not u0.has(J.FIELD) and not up2.has(J.FIELD) and _marked(su, 1).size() == 1,
		[rep1, rep2, rep3, is_same(J.bound_item(su, 1), up), u0.has(J.FIELD), up2.has(J.FIELD)])
	var ul := _reload(_save(su))
	_check("mv_upgrade_reload", int(J.bound_item(ul, 1).base) == 4512 and _js(J.bound_item(ul, 1)[J.FIELD]) == keep and _one(ul, 1)[0])
	# 未能穿上：不在背包／错槽位，XEquipment.change 返回 false，绑定表与旧件原样不动
	var suf := _new([])
	_join(suf, 1)
	var af1 := suf.actor(1)
	var uf0 = J.bound_item(suf, 1)
	var keep_f := _js(uf0[J.FIELD])
	var uf0_iid := str(uf0.instanceId)
	var uf_slot := _slot_of(af1, uf0)
	var ghost_up := XGear.create("armor", 4512, suf)
	suf.register_gear(ghost_up)
	var fail_absent := not XEquipment.change(suf, af1, uf_slot, ghost_up)
	suf.gain_gear("armor", 4512, 1)
	var up_bad_slot: Dictionary = suf.gear[suf.gear.size() - 1]
	var fail_slot := not XEquipment.change(suf, af1, 0, up_bad_slot)
	_check("mv_upgrade_fail_no_move", fail_absent and fail_slot and is_same(J.bound_item(suf, 1), uf0)
		and str(J.book(suf).bound.get("1", "")) == uf0_iid and _js(uf0[J.FIELD]) == keep_f
		and not ghost_up.has(J.FIELD) and not up_bad_slot.has(J.FIELD),
		[fail_absent, fail_slot, str(J.book(suf).bound.get("1", "")) == uf0_iid])
	# 其余三组表内强化件（茉蕾 7、命运编织者 94、奈叶 108）均当场搬迁
	var up_all_bad := []
	for spec in [[7, 4513], [94, 4521], [108, 4574]]:
		var st4 := _new([])
		_join(st4, int(spec[0]))
		var ax := st4.actor(int(spec[0]))
		ax.change_level(80)
		var b0 = J.bound_item(st4, int(spec[0]))
		var b_slot := _slot_of(ax, b0)
		if b_slot < 0:
			var sls := ax.equip_slots()
			b_slot = sls.find(13)
		b0[J.FIELD].tier = 3
		b0[J.FIELD].n = 4
		var bkeep := _js(b0[J.FIELD])
		st4.gain_gear("armor", int(spec[1]), 1)
		var bu: Dictionary = st4.gear[st4.gear.size() - 1]
		var ok4 := XEquipment.change(st4, ax, b_slot, bu)
		if not (ok4 and is_same(J.bound_item(st4, int(spec[0])), bu) and _js(bu[J.FIELD]) == bkeep and not b0.has(J.FIELD)):
			up_all_bad.append([spec, ok4, is_same(J.bound_item(st4, int(spec[0])), bu)])
	_check("mv_upgrade_all_four", up_all_bad.is_empty(), up_all_bad)

	# P2-1（R2）：基础件存于普通方桌仓库时，穿强化件当场搬走完整 jinran 并清仓库旧件；保存→读档稳定；关开关穿强化→开开关读档同样恢复
	var p2_dir := "user://test_jinran_bind_p2_1"
	var p2_abs := ProjectSettings.globalize_path(p2_dir)
	DirAccess.make_dir_recursive_absolute(p2_abs)
	var prev_save_dir := XSave.dir_override
	XSave.dir_override = p2_dir
	var sup_wh := _new([])
	_join(sup_wh, 1)
	var a_p2 := sup_wh.actor(1)
	a_p2.change_level(80)
	var p2_base = J.bound_item(sup_wh, 1)
	p2_base[J.FIELD].tier = 4
	p2_base[J.FIELD].slots = [{"key": "suiji", "tone": "nong"}, {"key": "dangzai", "tone": "dan"}, {"key": "manying", "tone": "dan"}]
	p2_base[J.FIELD].pending = {"kind": "wash", "slot": 2, "old": {"key": "dangzai", "tone": "dan"}, "cands": [{"key": "yishi", "tone": "nong"}]}
	p2_base[J.FIELD].wash_marks = 4
	p2_base[J.FIELD].n = 11
	var p2_keep := _js(p2_base[J.FIELD])
	var p2_slot := _slot_of(a_p2, p2_base)
	XEquipment.change(sup_wh, a_p2, p2_slot, null)
	XWarehouse.create(sup_wh, "<测试方桌搬迁:99>")
	var p2_dep := XWarehouse.deposit(sup_wh, "armor", p2_base)
	sup_wh.gain_gear("armor", 4512, 1)
	var p2_up: Dictionary = sup_wh.gear[sup_wh.gear.size() - 1]
	var p2_ch := XEquipment.change(sup_wh, a_p2, p2_slot, p2_up)
	var p2_now_ok: bool = p2_dep and p2_ch and is_same(J.bound_item(sup_wh, 1), p2_up) \
		and str(J.book(sup_wh).bound.get("1", "")) == str(p2_up.instanceId) \
		and p2_up.get(J.FIELD) is Dictionary and _js(p2_up[J.FIELD]) == p2_keep \
		and not p2_base.has(J.FIELD) and not J.is_benming(sup_wh, p2_base) and _marked(sup_wh, 1).size() == 1
	XState.current = sup_wh
	var p2_saved := XSave.save(2)
	var p2_loaded := p2_saved and XSave.load_slot(2)
	var sup_re := XState.current
	var p2_re_bm = J.bound_item(sup_re, 1)
	XWarehouse.open(sup_re, "<测试方桌搬迁>")
	var p2_re_wh := XWarehouse.stored(sup_re, "armor")
	var p2_re_old_clean := p2_re_wh.size() == 1 and not (p2_re_wh[0].rec as Dictionary).has(J.FIELD)
	var p2_re_wd := p2_re_old_clean and XWarehouse.withdraw(sup_re, "armor", p2_re_wh[0].rec)
	var p2_re_old_item: Dictionary = p2_re_wh[0].rec if p2_re_old_clean else {}
	_check("mv_upgrade_from_ph_wh", p2_now_ok and p2_loaded and p2_re_bm != null and int(p2_re_bm.base) == 4512
		and _worn(sup_re, 1, p2_re_bm) and _js(p2_re_bm[J.FIELD]) == p2_keep and _marked(sup_re, 1).size() == 1
		and p2_re_wd and not p2_re_old_item.has(J.FIELD) and not J.is_benming(sup_re, p2_re_old_item),
		[p2_now_ok, p2_saved, p2_loaded, p2_re_bm != null and int(p2_re_bm.base) == 4512, p2_re_old_clean])
	# P2-1 读档恢复路径：旧基础件在方桌仓库，关开关穿上强化件并保存，重开开关读档后搬迁
	var sup_off := _new([])
	_join(sup_off, 1)
	var a_p2r := sup_off.actor(1)
	a_p2r.change_level(80)
	var p2r_base = J.bound_item(sup_off, 1)
	p2r_base[J.FIELD].tier = 4
	p2r_base[J.FIELD].pending = {"kind": "wash", "slot": 1, "old": {"key": "suiji", "tone": "dan"}, "cands": [{"key": "suihen", "tone": "nong"}]}
	p2r_base[J.FIELD].n = 12
	var p2r_keep := _js(p2r_base[J.FIELD])
	var p2r_slot := _slot_of(a_p2r, p2r_base)
	XEquipment.change(sup_off, a_p2r, p2r_slot, null)
	XWarehouse.create(sup_off, "<测试方桌读档:99>")
	var p2r_dep := XWarehouse.deposit(sup_off, "armor", p2r_base)
	J.ENABLED = false
	sup_off.gain_gear("armor", 4512, 1)
	var p2r_up: Dictionary = sup_off.gear[sup_off.gear.size() - 1]
	var p2r_ch := XEquipment.change(sup_off, a_p2r, p2r_slot, p2r_up)
	XState.current = sup_off
	var p2r_saved := XSave.save(3)
	J.ENABLED = true
	var p2r_loaded := p2r_saved and XSave.load_slot(3)
	var sup_off_re := XState.current
	var p2r_bm = J.bound_item(sup_off_re, 1)
	XWarehouse.open(sup_off_re, "<测试方桌读档>")
	var p2r_wh := XWarehouse.stored(sup_off_re, "armor")
	_check("mv_upgrade_from_ph_wh_reload", p2r_dep and p2r_ch and p2r_loaded and p2r_bm != null and int(p2r_bm.base) == 4512
		and _worn(sup_off_re, 1, p2r_bm) and _js(p2r_bm[J.FIELD]) == p2r_keep and _marked(sup_off_re, 1).size() == 1
		and p2r_wh.size() == 1 and not (p2r_wh[0].rec as Dictionary).has(J.FIELD),
		[p2r_dep, p2r_ch, p2r_loaded, p2r_bm != null and int(p2r_bm.base) == 4512, p2r_wh.size()])
	XSave.dir_override = prev_save_dir
	for f in DirAccess.get_files_at(p2_abs):
		DirAccess.remove_absolute(p2_abs.path_join(f))
	DirAccess.remove_absolute(p2_abs)

	# 星级仓库拦本命（P1-1）：启封开开关时列表不列本命、deposit_gear 拒收且实例号／绑定表／品阶／待选原样；普通方桌仓库保号；西游档和关开关原行为
	var wh_path := "user://test_jinran_bind_star_wh.json"
	XStarWarehouse.path_override = wh_path
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	var swh := _new([])
	_join(swh, 1)
	var awh := swh.actor(1)
	var bm = J.bound_item(swh, 1)
	bm[J.FIELD].tier = 4
	bm[J.FIELD].pending = {"kind": "wash", "slot": 1, "old": {"key": "suiji", "tone": "dan"}, "cands": [{"key": "suihen", "tone": "nong"}]}
	bm[J.FIELD].n = 9
	var bm_iid := str(bm.instanceId)
	var bm_keep := _js(bm[J.FIELD])
	var bound_keep := _js(J.book(swh).bound)
	XEquipment.change(swh, awh, _slot_of(awh, bm), null)  # 卸下本命进背包
	XState.current = swh
	var star_list_on := XStarWarehouse.carried_gear()
	var star_dep_on := XStarWarehouse.deposit_gear(swh, bm)
	_check("mv_star_wh_block_benming", not star_list_on.any(func(e): return is_same(e, bm))
		and star_dep_on == "不可存放" and swh.gear.any(func(e): return is_same(e, bm))
		and str(bm.instanceId) == bm_iid and _js(J.book(swh).bound) == bound_keep
		and int(bm[J.FIELD].tier) == 4 and _js(bm[J.FIELD]) == bm_keep and XStarWarehouse.gear().is_empty(),
		[star_dep_on, str(bm.instanceId) == bm_iid, XStarWarehouse.gear().size()])
	# 普通方桌仓库保号存取：存入后读档不另生成、取出恢复原实例和全部浸染状态
	XWarehouse.create(swh, "<测试方桌:99>")
	var ph_dep := XWarehouse.deposit(swh, "armor", bm)
	var swh_re := _reload(_save(swh))
	XWarehouse.open(swh_re, "<测试方桌>")
	var stored_list := XWarehouse.stored(swh_re, "armor")
	var ph_same_after_load := stored_list.size() == 1 and str(stored_list[0].rec.instanceId) == bm_iid \
		and str(J.book(swh_re).bound.get("1", "")) == bm_iid and _marked(swh_re, 1).is_empty()
	var ph_wd := stored_list.size() == 1 and XWarehouse.withdraw(swh_re, "armor", stored_list[0].rec)
	var bm_back = J.bound_item(swh_re, 1)
	_check("mv_ph_wh_keeps_benming", ph_dep and ph_same_after_load and ph_wd and bm_back != null
		and str(bm_back.instanceId) == bm_iid and _js(bm_back[J.FIELD]) == bm_keep,
		[ph_dep, ph_same_after_load, ph_wd, bm_back != null])
	# 关开关时星级仓库恢复原行为（列出并可存取）
	XState.current = swh_re
	J.ENABLED = false
	var star_list_off := XStarWarehouse.carried_gear()
	var star_dep_off := XStarWarehouse.deposit_gear(swh_re, bm_back)
	var star_wd_off := not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(swh_re, XStarWarehouse.gear()[0])
	J.ENABLED = true
	_check("mv_star_wh_off_normal", star_list_off.any(func(e): return is_same(e, bm_back)) and star_dep_off == "" and star_wd_off,
		[star_dep_off, star_wd_off])
	# P1-1（R2）：关开关星级仓库存→取（重编号）→真存档→重开开关→真读档：仍只有原本命、品阶与待选原样、不补发一阶新本命
	var p1_dir := "user://test_jinran_bind_p1_1"
	var p1_abs := ProjectSettings.globalize_path(p1_dir)
	DirAccess.make_dir_recursive_absolute(p1_abs)
	var prev_save_dir_p1 := XSave.dir_override
	var prev_wh_path_p1 := XStarWarehouse.path_override
	XSave.dir_override = p1_dir
	XStarWarehouse.path_override = p1_dir.path_join("star_wh.json")
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	var swh_rt := _new([])
	_join(swh_rt, 1)
	var awh_rt := swh_rt.actor(1)
	var rt_bm = J.bound_item(swh_rt, 1)
	rt_bm[J.FIELD].tier = 4
	rt_bm[J.FIELD].pending = {"kind": "wash", "slot": 1, "old": {"key": "suiji", "tone": "dan"}, "cands": [{"key": "suihen", "tone": "nong"}]}
	rt_bm[J.FIELD].wash_marks = 5
	rt_bm[J.FIELD].n = 15
	var rt_orig_iid := str(rt_bm.instanceId)
	var rt_orig_sid := str(rt_bm.get("tq_seed_id", ""))
	var rt_keep := _js(rt_bm[J.FIELD])
	var rt_pending_keep := _js(J.pending(swh_rt, 1))
	XEquipment.change(swh_rt, awh_rt, _slot_of(awh_rt, rt_bm), null)
	XState.current = swh_rt
	var rt_block_on := XStarWarehouse.deposit_gear(swh_rt, rt_bm) == "不可存放"
	J.ENABLED = false
	var rt_dep_off := XStarWarehouse.deposit_gear(swh_rt, rt_bm)
	var rt_wd_off := not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(swh_rt, XStarWarehouse.gear()[0])
	var rt_back: Dictionary = swh_rt.gear[swh_rt.gear.size() - 1] if not swh_rt.gear.is_empty() else {}
	var rt_renumbered := not rt_back.is_empty() and str(rt_back.get("instanceId", "")) != rt_orig_iid \
		and str(rt_back.get("tq_seed_id", "")) == rt_orig_sid
	var rt_saved := XSave.save(1)
	J.ENABLED = true
	var rt_loaded := rt_saved and XSave.load_slot(1)
	var swh_rt_re := XState.current
	var rt_re_bm = J.bound_item(swh_rt_re, 1)
	var rt_re_ok: bool = rt_block_on and rt_dep_off == "" and rt_wd_off and rt_renumbered and rt_loaded \
		and rt_re_bm != null and _marked(swh_rt_re, 1).size() == 1 and _count_base(swh_rt_re, 3672) == 1 \
		and str(J.book(swh_rt_re).bound.get("1", "")) == str(rt_re_bm.instanceId) \
		and str(rt_re_bm.get("tq_seed_id", "")) == rt_orig_sid \
		and int(rt_re_bm[J.FIELD].tier) == 4 and _js(rt_re_bm[J.FIELD]) == rt_keep \
		and _js(J.pending(swh_rt_re, 1)) == rt_pending_keep and J.is_benming(swh_rt_re, rt_re_bm)
	var rt_choose_ok: bool = rt_re_ok and J.choose(swh_rt_re, 1, 0).has("ok") and J.pending(swh_rt_re, 1) == null
	_check("mv_star_wh_off_roundtrip_rebind", rt_re_ok and rt_choose_ok,
		[rt_block_on, rt_dep_off, rt_wd_off, rt_renumbered, rt_loaded, _marked(swh_rt_re, 1).size(),
			_count_base(swh_rt_re, 3672), int(rt_re_bm[J.FIELD].tier) if rt_re_bm != null else 0, rt_choose_ok])
	# P1-1 跨档防伪：另一启封档的四阶紫电经星级仓库带入本档（关开关取出→保存→开开关读档），不能被本档误认为原绑定
	var s_foreign := _new([])
	s_foreign.orb_seed = int(swh_rt.orb_seed) + 777777
	_join(s_foreign, 1)
	var af := s_foreign.actor(1)
	var f_bm = J.bound_item(s_foreign, 1)
	f_bm[J.FIELD].tier = 4
	var f_sid := str(f_bm.get("tq_seed_id", ""))
	XEquipment.change(s_foreign, af, _slot_of(af, f_bm), null)
	XState.current = s_foreign
	J.ENABLED = false
	var f_dep := XStarWarehouse.deposit_gear(s_foreign, f_bm)
	# 档 A：本档狗逍遥原本已有自己的一阶本命，假设丢失后只剩档 B 的四阶紫电在背包，重开开关读档绝不认领档 B 的件
	J.ENABLED = true
	var s_local := _new([])
	s_local.orb_seed = int(swh_rt.orb_seed) + 888888
	_join(s_local, 1)
	var al := s_local.actor(1)
	var l_bm = J.bound_item(s_local, 1)
	var l_orig_sid := str(l_bm.get("tq_seed_id", ""))
	XEquipment.change(s_local, al, _slot_of(al, l_bm), null)
	s_local.lose_gear(l_bm, false)
	XState.current = s_local
	J.ENABLED = false
	var f_wd := not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(s_local, XStarWarehouse.gear()[0])
	var f_saved := XSave.save(2)
	J.ENABLED = true
	var f_loaded := f_saved and XSave.load_slot(2)
	var s_local_re := XState.current
	var l_re_bm = J.bound_item(s_local_re, 1)
	var foreign_in_bag := s_local_re.gear.filter(func(e): return str(e.get("tq_seed_id", "")) == f_sid)
	_check("mv_star_wh_cross_save_no_steal", f_dep == "" and f_wd and f_loaded and f_sid != l_orig_sid
		and l_re_bm != null and str(l_re_bm.get("tq_seed_id", "")) != f_sid and int(l_re_bm[J.FIELD].tier) == 1
		and foreign_in_bag.size() == 1 and not J.is_benming(s_local_re, foreign_in_bag[0]),
		[f_dep, f_wd, f_loaded, str(l_re_bm.get("tq_seed_id", "")) == f_sid if l_re_bm != null else false, foreign_in_bag.size()])
	# P1-1（R3）同源分档防伪 ①：绑定前从同一存档分出两档（共享 orb_seed 与 tq_seed_id），外档后来取得的四阶本命经星级仓库带回本档，本档绝不认领
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	for p in [XStarWarehouse.path(), p1_dir.path_join("star_wh.json"), p1_dir.path_join("star_wh.ksv")]:
		var ap := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(ap):
			DirAccess.remove_absolute(ap)
	var fork_root := _new([])
	var fork_snap := _save(fork_root)
	var fork_b := _reload(fork_snap)
	_join(fork_b, 1)
	var fb_a := fork_b.actor(1)
	var fb_bm = J.bound_item(fork_b, 1)
	fb_bm[J.FIELD].tier = 4
	fb_bm[J.FIELD].pending = {"kind": "wash", "slot": 1, "old": {"key": "suiji", "tone": "dan"}, "cands": [{"key": "suihen", "tone": "nong"}]}
	fb_bm[J.FIELD].n = 19
	var fb_sid := str(fb_bm.get("tq_seed_id", ""))
	XEquipment.change(fork_b, fb_a, _slot_of(fb_a, fb_bm), null)
	XState.current = fork_b
	J.ENABLED = false
	var fb_dep := XStarWarehouse.deposit_gear(fork_b, fb_bm)
	J.ENABLED = true
	var fork_a := _reload(fork_snap)
	_join(fork_a, 1)
	var fa_a := fork_a.actor(1)
	var fa_bm = J.bound_item(fork_a, 1)
	var fa_sid := str(fa_bm.get("tq_seed_id", ""))
	XEquipment.change(fork_a, fa_a, _slot_of(fa_a, fa_bm), null)
	fork_a.lose_gear(fa_bm, false)
	XState.current = fork_a
	J.ENABLED = false
	var fa_wd := not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(fork_a, XStarWarehouse.gear()[0])
	var fa_saved := XSave.save(3)
	J.ENABLED = true
	var fa_loaded := fa_saved and XSave.load_slot(3)
	var fork_a_re := XState.current
	var fa_re_bm = J.bound_item(fork_a_re, 1)
	var fa_tier4 := fork_a_re.gear.filter(func(e): return int(e.get("base", 0)) == 3672 and e.get(J.FIELD) is Dictionary and int(e[J.FIELD].get("tier", 0)) == 4)
	_check("mv_star_wh_fork_before_bind_no_steal", fb_dep == "" and fa_wd and fa_loaded and fb_sid != "" and fb_sid == fa_sid
		and fa_re_bm != null and int(fa_re_bm[J.FIELD].tier) == 1
		and fa_tier4.size() == 1 and not is_same(fa_re_bm, fa_tier4[0]) and not J.is_benming(fork_a_re, fa_tier4[0]),
		[fb_dep, fa_wd, fa_loaded, fb_sid == fa_sid, int(fa_re_bm[J.FIELD].tier) if fa_re_bm != null else 0, fa_tier4.size(),
			J.is_benming(fork_a_re, fa_tier4[0]) if fa_tier4.size() == 1 else false])
	# P1-1（R3）同源分档防伪 ②：绑定一阶后复制同一存档分出本档与外档，外档后来升到四阶经星级仓库带回本档，本档绝不认领
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	for p in [XStarWarehouse.path(), p1_dir.path_join("star_wh.json"), p1_dir.path_join("star_wh.ksv")]:
		var ap := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(ap):
			DirAccess.remove_absolute(ap)
	var clone_root := _new([])
	_join(clone_root, 1)
	var clone_snap := _save(clone_root)
	var clone_b := _reload(clone_snap)
	var cb_a := clone_b.actor(1)
	var cb_bm = J.bound_item(clone_b, 1)
	cb_bm[J.FIELD].tier = 4
	cb_bm[J.FIELD].pending = {"kind": "wash", "slot": 1, "old": {"key": "suiji", "tone": "dan"}, "cands": [{"key": "suihen", "tone": "nong"}]}
	cb_bm[J.FIELD].n = 21
	XEquipment.change(clone_b, cb_a, _slot_of(cb_a, cb_bm), null)
	XState.current = clone_b
	J.ENABLED = false
	var cb_dep := XStarWarehouse.deposit_gear(clone_b, cb_bm)
	J.ENABLED = true
	var clone_a := _reload(clone_snap)
	var ca_a := clone_a.actor(1)
	var ca_bm = J.bound_item(clone_a, 1)
	XEquipment.change(clone_a, ca_a, _slot_of(ca_a, ca_bm), null)
	clone_a.lose_gear(ca_bm, false)
	XState.current = clone_a
	J.ENABLED = false
	var ca_wd := not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(clone_a, XStarWarehouse.gear()[0])
	var ca_saved := XSave.save(4)
	J.ENABLED = true
	var ca_loaded := ca_saved and XSave.load_slot(4)
	var clone_a_re := XState.current
	var ca_re_bm = J.bound_item(clone_a_re, 1)
	var ca_tier4 := clone_a_re.gear.filter(func(e): return int(e.get("base", 0)) == 3672 and e.get(J.FIELD) is Dictionary and int(e[J.FIELD].get("tier", 0)) == 4)
	_check("mv_star_wh_fork_after_bind_no_steal", cb_dep == "" and ca_wd and ca_loaded
		and ca_re_bm != null and int(ca_re_bm[J.FIELD].tier) == 1
		and ca_tier4.size() == 1 and not is_same(ca_re_bm, ca_tier4[0]) and not J.is_benming(clone_a_re, ca_tier4[0]),
		[cb_dep, ca_wd, ca_loaded, int(ca_re_bm[J.FIELD].tier) if ca_re_bm != null else 0, ca_tier4.size(),
			J.is_benming(clone_a_re, ca_tier4[0]) if ca_tier4.size() == 1 else false])
	# P1-1（R3）同档连续两次星级仓库往返 ＋ 仓库同时含本档与外档同种本命时仅认回本档凭条那件（且不残留 tq_jinran_wh）
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	for p in [XStarWarehouse.path(), p1_dir.path_join("star_wh.json"), p1_dir.path_join("star_wh.ksv")]:
		var ap := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(ap):
			DirAccess.remove_absolute(ap)
	var dbl := _new([])
	_join(dbl, 1)
	var ad := dbl.actor(1)
	var d_bm = J.bound_item(dbl, 1)
	d_bm[J.FIELD].tier = 4
	d_bm[J.FIELD].pending = {"kind": "wash", "slot": 1, "old": {"key": "suiji", "tone": "dan"}, "cands": [{"key": "suihen", "tone": "nong"}]}
	d_bm[J.FIELD].n = 23
	var d_keep := _js(d_bm[J.FIELD])
	var d_sid := str(d_bm.get("tq_seed_id", ""))
	XEquipment.change(dbl, ad, _slot_of(ad, d_bm), null)
	XState.current = dbl
	J.ENABLED = false
	var d_dep1 := XStarWarehouse.deposit_gear(dbl, d_bm)
	var d_wd1 := not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(dbl, XStarWarehouse.gear()[0])
	var d_mid: Dictionary = dbl.gear[dbl.gear.size() - 1] if not dbl.gear.is_empty() else {}
	var d_dep2 := not d_mid.is_empty() and XStarWarehouse.deposit_gear(dbl, d_mid) == ""
	var d_wd2 := not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(dbl, XStarWarehouse.gear()[0])
	var d_saved := XSave.save(5)
	J.ENABLED = true
	var d_loaded := d_saved and XSave.load_slot(5)
	var dbl_re := XState.current
	var d_re_bm = J.bound_item(dbl_re, 1)
	var dbl_ok: bool = d_dep1 == "" and d_wd1 and d_dep2 and d_wd2 and d_loaded \
		and d_re_bm != null and not d_re_bm.has(J.WH_KEY) \
		and _marked(dbl_re, 1).size() == 1 and _count_base(dbl_re, 3672) == 1 \
		and str(d_re_bm.get("tq_seed_id", "")) == d_sid and _js(d_re_bm[J.FIELD]) == d_keep \
		and J.is_benming(dbl_re, d_re_bm)
	# 混合仓库：本档存 1 阶拿凭条 A，同源外档存 4 阶拿凭条 B，本档误取外档 4 阶不认领、取回自己 1 阶准确恢复
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	for p in [XStarWarehouse.path(), p1_dir.path_join("star_wh.json"), p1_dir.path_join("star_wh.ksv")]:
		var ap := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(ap):
			DirAccess.remove_absolute(ap)
	var mix_root := _new([])
	_join(mix_root, 1)
	var mix_snap := _save(mix_root)
	var mix_a := _reload(mix_snap)
	var ma_a := mix_a.actor(1)
	var ma_bm = J.bound_item(mix_a, 1)
	var ma_keep := _js(ma_bm[J.FIELD])
	XEquipment.change(mix_a, ma_a, _slot_of(ma_a, ma_bm), null)
	XState.current = mix_a
	J.ENABLED = false
	var ma_dep := XStarWarehouse.deposit_gear(mix_a, ma_bm)
	J.ENABLED = true
	var mix_b := _reload(mix_snap)
	var mb_a := mix_b.actor(1)
	var mb_bm = J.bound_item(mix_b, 1)
	mb_bm[J.FIELD].tier = 4
	mb_bm[J.FIELD].n = 25
	XEquipment.change(mix_b, mb_a, _slot_of(mb_a, mb_bm), null)
	XState.current = mix_b
	J.ENABLED = false
	var mb_dep := XStarWarehouse.deposit_gear(mix_b, mb_bm)
	# 本档把两件都取回来（先取外档 4 阶，再取自己 1 阶），存档并开开关读档：应精确恢复自己那件 1 阶，外档 4 阶不锁
	XState.current = mix_a
	var mix_wd_b := XStarWarehouse.gear().size() == 2 and XStarWarehouse.withdraw_gear(mix_a, XStarWarehouse.gear()[1])
	var mix_wd_a := XStarWarehouse.gear().size() == 1 and XStarWarehouse.withdraw_gear(mix_a, XStarWarehouse.gear()[0])
	var mix_saved := XSave.save(6)
	J.ENABLED = true
	var mix_loaded := mix_saved and XSave.load_slot(6)
	var mix_a_re := XState.current
	var mix_re_bm = J.bound_item(mix_a_re, 1)
	var mix_foreign := mix_a_re.gear.filter(func(e): return int(e.get("base", 0)) == 3672 and e.get(J.FIELD) is Dictionary and int(e[J.FIELD].get("tier", 0)) == 4)
	var mix_ok: bool = ma_dep == "" and mb_dep == "" and mix_wd_b and mix_wd_a and mix_loaded \
		and mix_re_bm != null and int(mix_re_bm[J.FIELD].tier) == 1 and _js(mix_re_bm[J.FIELD]) == ma_keep \
		and not mix_re_bm.has(J.WH_KEY) and _count_base(mix_a_re, 3672) == 2 \
		and mix_foreign.size() == 1 and not mix_foreign[0].has(J.WH_KEY) and not J.is_benming(mix_a_re, mix_foreign[0])
	_check("mv_star_wh_off_double_roundtrip_and_mixed", dbl_ok and mix_ok, [dbl_ok, mix_ok])
	# P2-1（R5）：外档四阶件凭条对不上不被认本命，穿上后取系数仍等于原品质底子，不吃四阶倍率；本档真本命设四阶仍正常吃倍率
	var p21_foreign: Dictionary = mix_foreign[0] if mix_foreign.size() == 1 else {}
	XState.current = mix_a_re
	var p21_a := mix_a_re.actor(1)
	var p21_slot := p21_a.equip_slots().find(13)
	var p21_wore := not p21_foreign.is_empty() and p21_slot >= 0 and XEquipment.change(mix_a_re, p21_a, p21_slot, p21_foreign) and _worn(mix_a_re, 1, p21_foreign)
	var p21_plain: Dictionary = _strip(p21_foreign) if p21_wore else {}
	var p21_foreign_p := XTianqiGear.fabao_param(p21_foreign, 0) if p21_wore else -1.0
	var p21_plain_p := XTianqiGear.fabao_param(p21_plain, 0) if p21_wore else -2.0
	var p21_magic_ok := p21_wore and XActor.magic_param(p21_foreign, 0) == XActor.magic_param(p21_plain, 0)
	var p21_coef_plain := p21_wore and p21_foreign_p > 0.0 and p21_foreign_p == p21_plain_p and p21_magic_ok and J.item_coef_pct(p21_foreign, 100) == 100
	mix_re_bm[J.FIELD].tier = 4
	var p21_real_boost := XTianqiGear.fabao_param(mix_re_bm, 0) > XTianqiGear.fabao_param(_strip(mix_re_bm), 0)
	_check("mv_star_wh_foreign_coef_plain", p21_wore and not J.is_benming(mix_a_re, p21_foreign) and p21_coef_plain and p21_real_boost,
		[p21_wore, p21_foreign_p, p21_plain_p, p21_magic_ok, J.item_coef_pct(p21_foreign, 100), p21_real_boost])
	# P2-2（R5）：开→有四阶带词条待选本命→关→存星级仓库→保存→开→读档（不另绑、不清凭条）→开开关取回：仍是原本命，品阶／词条／待选不丢
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	for p in [XStarWarehouse.path(), p1_dir.path_join("star_wh.json"), p1_dir.path_join("star_wh.ksv")]:
		var ap := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(ap):
			DirAccess.remove_absolute(ap)
	var p22 := _new([])
	_join(p22, 1)
	var a22 := p22.actor(1)
	var bm22 = J.bound_item(p22, 1)
	bm22[J.FIELD].tier = 4
	bm22[J.FIELD].slots = [{"key": "suiji", "tone": "nong"}, {"key": "dangzai", "tone": "dan"}, {"key": "manying", "tone": "dan"}]
	bm22[J.FIELD].pending = {"kind": "wash", "slot": 2, "old": {"key": "dangzai", "tone": "dan"}, "cands": [{"key": "yishi", "tone": "nong"}]}
	bm22[J.FIELD].wash_marks = 4
	bm22[J.FIELD].n = 27
	var keep22 := _js(bm22[J.FIELD])
	var sid22 := str(bm22.get("tq_seed_id", ""))
	XEquipment.change(p22, a22, _slot_of(a22, bm22), null)
	XState.current = p22
	J.ENABLED = false
	var dep22 := XStarWarehouse.deposit_gear(p22, bm22)
	var saved22 := XSave.save(7)
	J.ENABLED = true
	var loaded22 := saved22 and XSave.load_slot(7)
	var p22_re := XState.current
	var ensure22 := J.ensure_bound(p22_re, 1, false)
	var no_rebind22: bool = loaded22 and ensure22.get("state") == "bound" and ensure22.get("item") == null \
		and J.bound_item(p22_re, 1) == null \
		and _marked(p22_re, 1).is_empty() and _count_base(p22_re, 3672) == 0 \
		and J._has_wh_receipt(p22_re, 1)
	var wd22 := no_rebind22 and not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(p22_re, XStarWarehouse.gear()[0])
	var back22 = J.bound_item(p22_re, 1)
	var restored22: bool = wd22 and back22 != null and not back22.has(J.WH_KEY) \
		and str(J.book(p22_re).bound.get("1", "")) == str(back22.instanceId) \
		and str(back22.get("tq_seed_id", "")) == sid22 and _js(back22[J.FIELD]) == keep22 \
		and _marked(p22_re, 1).size() == 1 and _count_base(p22_re, 3672) == 1 \
		and J.is_benming(p22_re, back22) and XStarWarehouse.deposit_gear(p22_re, back22) == "不可存放"
	var saved22b := restored22 and XSave.save(8)
	var loaded22b := saved22b and XSave.load_slot(8)
	var p22_re2 := XState.current
	var back22b = J.bound_item(p22_re2, 1)
	var boost22b: bool = back22b != null and XTianqiGear.fabao_param(back22b, 0) > XTianqiGear.fabao_param(_strip(back22b), 0)
	_check("mv_star_wh_stored_reload_withdraw", dep22 == "" and no_rebind22 and restored22 and loaded22b
		and back22b != null and _js(back22b[J.FIELD]) == keep22 and _marked(p22_re2, 1).size() == 1 and boost22b,
		[dep22, no_rebind22, wd22, restored22, loaded22b, boost22b])
	# P1-2（T640）：同档取消未存档的取出（含写盘失败回滚重试与连续两次取消）从仓库事务快照恢复原凭条与本档记录，读原档取回开浸染仍是四阶本命且待选可结算
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	for p in [XStarWarehouse.path(), p1_dir.path_join("star_wh.json"), p1_dir.path_join("star_wh.ksv")]:
		var ap := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(ap):
			DirAccess.remove_absolute(ap)
	var cs1 := _new([])
	_join(cs1, 1)
	var a_cs1 := cs1.actor(1)
	var bm_cs1 = J.bound_item(cs1, 1)
	bm_cs1[J.FIELD].tier = 4
	bm_cs1[J.FIELD].slots = [{"key": "suiji", "tone": "nong"}, {"key": "dangzai", "tone": "dan"}, {"key": "manying", "tone": "dan"}]
	bm_cs1[J.FIELD].pending = {"kind": "wash", "slot": 2, "old": {"key": "dangzai", "tone": "dan"}, "cands": [{"key": "yishi", "tone": "nong"}]}
	bm_cs1[J.FIELD].wash_marks = 3
	bm_cs1[J.FIELD].n = 29
	var cs1_keep := _js(bm_cs1[J.FIELD])
	var cs1_pending_keep := _js(J.pending(cs1, 1))
	var cs1_sid := str(bm_cs1.get("tq_seed_id", ""))
	XEquipment.change(cs1, a_cs1, _slot_of(a_cs1, bm_cs1), null)
	XState.current = cs1
	J.ENABLED = false
	var cs1_dep := XStarWarehouse.deposit_gear(cs1, bm_cs1)
	var cs1_tok := str(XStarWarehouse.gear()[0].get(J.WH_KEY, "")) if XStarWarehouse.gear().size() == 1 else ""
	var cs1_saved1 := cs1_dep == "" and cs1_tok != "" and XSave.save(9)
	var cs1_wd_tmp := cs1_saved1 and XStarWarehouse.withdraw_gear(cs1, XStarWarehouse.gear()[0])
	var cs1_tmp: Dictionary = cs1.gear[cs1.gear.size() - 1] if cs1_wd_tmp else {}
	var cs1_consumed: bool = cs1_wd_tmp and not J._has_wh_receipt(cs1, 1) \
		and str(cs1.flags.tianqi.jinran.get("wh_rebound", {}).get("1", "")) == str(cs1_tmp.get("instanceId", ""))
	XStarWarehouse.seal_failed = true
	var cs1_rb_err := XStarWarehouse.deposit_gear(cs1, cs1_tmp)
	var cs1_rb_ok: bool = cs1_rb_err == XStarWarehouse.SEAL_FAILED and not cs1_tmp.has(J.WH_KEY) \
		and XStarWarehouse._pending.size() == 1 and not J._has_wh_receipt(cs1, 1)
	XStarWarehouse.seal_failed = false
	var cs1_back1 := XStarWarehouse.deposit_gear(cs1, cs1_tmp)
	var cs1_restored1: bool = cs1_back1 == "" and XStarWarehouse.gear().size() == 1 \
		and str(XStarWarehouse.gear()[0].get(J.WH_KEY, "")) == cs1_tok \
		and str(cs1.flags.tianqi.jinran.get("wh_receipts", {}).get("1", "")) == cs1_tok \
		and not cs1.flags.tianqi.jinran.has("wh_rebound")
	# 同会话连续第二次临时取出再取消：仍保持原凭条与本档记录
	var cs1_wd_tmp2 := cs1_restored1 and XStarWarehouse.withdraw_gear(cs1, XStarWarehouse.gear()[0])
	var cs1_tmp2: Dictionary = cs1.gear[cs1.gear.size() - 1] if cs1_wd_tmp2 else {}
	var cs1_back2 := XStarWarehouse.deposit_gear(cs1, cs1_tmp2) if cs1_wd_tmp2 else "skip"
	var cs1_restored2: bool = cs1_back2 == "" and XStarWarehouse.gear().size() == 1 \
		and str(XStarWarehouse.gear()[0].get(J.WH_KEY, "")) == cs1_tok \
		and str(cs1.flags.tianqi.jinran.get("wh_receipts", {}).get("1", "")) == cs1_tok \
		and not cs1.flags.tianqi.jinran.has("wh_rebound")
	# 读原档、取回原件并保存、开浸染读档：仍是四阶本命且待选可结算
	var cs1_load1 := cs1_restored2 and XSave.load_slot(9)
	var cs1_re := XState.current
	var cs1_wd_real := cs1_load1 and not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(cs1_re, XStarWarehouse.gear()[0])
	var cs1_saved2 := cs1_wd_real and XSave.save(10)
	J.ENABLED = true
	var cs1_load2 := cs1_saved2 and XSave.load_slot(10)
	var cs1_fin := XState.current
	var cs1_bm = J.bound_item(cs1_fin, 1)
	var cs1_fin_ok: bool = cs1_load2 and cs1_bm != null and not cs1_bm.has(J.WH_KEY) \
		and not J._has_wh_receipt(cs1_fin, 1) and str(cs1_bm.get("tq_seed_id", "")) == cs1_sid \
		and int(cs1_bm[J.FIELD].tier) == 4 and _js(cs1_bm[J.FIELD]) == cs1_keep \
		and _marked(cs1_fin, 1).size() == 1 and _count_base(cs1_fin, 3672) == 1 \
		and J.is_benming(cs1_fin, cs1_bm) and _js(J.pending(cs1_fin, 1)) == cs1_pending_keep
	var cs1_choose_ok: bool = cs1_fin_ok and J.choose(cs1_fin, 1, 0).has("ok") and J.pending(cs1_fin, 1) == null
	_check("mv_star_wh_cancel_same_save", cs1_consumed and cs1_rb_ok and cs1_restored1 and cs1_restored2 and cs1_choose_ok,
		[cs1_consumed, cs1_rb_ok, cs1_restored1, cs1_restored2, cs1_fin_ok, cs1_choose_ok])
	# P1-2（T640）：外档（天启外档与西游档）临时取出未保存即放回（含写盘失败回滚重试），仅随实物退回原凭条、不改外档记录，原档读档取回开浸染仍是四阶本命且待选可结算
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	for p in [XStarWarehouse.path(), p1_dir.path_join("star_wh.json"), p1_dir.path_join("star_wh.ksv")]:
		var ap := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(ap):
			DirAccess.remove_absolute(ap)
	var cf1 := _new([])
	_join(cf1, 1)
	var a_cf1 := cf1.actor(1)
	var bm_cf1 = J.bound_item(cf1, 1)
	bm_cf1[J.FIELD].tier = 4
	bm_cf1[J.FIELD].slots = [{"key": "suiji", "tone": "nong"}, {"key": "dangzai", "tone": "dan"}, {"key": "manying", "tone": "dan"}]
	bm_cf1[J.FIELD].pending = {"kind": "wash", "slot": 2, "old": {"key": "dangzai", "tone": "dan"}, "cands": [{"key": "yishi", "tone": "nong"}]}
	bm_cf1[J.FIELD].wash_marks = 4
	bm_cf1[J.FIELD].n = 31
	var cf1_keep := _js(bm_cf1[J.FIELD])
	var cf1_pending_keep := _js(J.pending(cf1, 1))
	var cf1_sid := str(bm_cf1.get("tq_seed_id", ""))
	XEquipment.change(cf1, a_cf1, _slot_of(a_cf1, bm_cf1), null)
	XState.current = cf1
	J.ENABLED = false
	var cf1_dep := XStarWarehouse.deposit_gear(cf1, bm_cf1)
	var cf1_tok := str(XStarWarehouse.gear()[0].get(J.WH_KEY, "")) if XStarWarehouse.gear().size() == 1 else ""
	var cf1_saved1 := cf1_dep == "" and cf1_tok != "" and XSave.save(11)
	# 天启外档临时取出、未保存即放回（先验证写盘失败回滚）
	J.ENABLED = true
	var cf2 := _new([])
	cf2.orb_seed = int(cf1.orb_seed) + 999991
	_join(cf2, 1)
	var cf2_jr_before := _js(cf2.flags.tianqi.get("jinran"))
	J.ENABLED = false
	XState.current = cf2
	var cf2_wd := cf1_saved1 and XStarWarehouse.withdraw_gear(cf2, XStarWarehouse.gear()[0])
	var cf2_tmp: Dictionary = cf2.gear[cf2.gear.size() - 1] if cf2_wd else {}
	XStarWarehouse.seal_failed = true
	var cf2_rb_err := XStarWarehouse.deposit_gear(cf2, cf2_tmp)
	var cf2_rb_ok: bool = cf2_rb_err == XStarWarehouse.SEAL_FAILED and not cf2_tmp.has(J.WH_KEY) \
		and XStarWarehouse._pending.size() == 1
	XStarWarehouse.seal_failed = false
	var cf2_back := XStarWarehouse.deposit_gear(cf2, cf2_tmp)
	var cf2_ok: bool = cf2_wd and cf2_rb_ok and cf2_back == "" and XStarWarehouse.gear().size() == 1 \
		and str(XStarWarehouse.gear()[0].get(J.WH_KEY, "")) == cf1_tok \
		and _js(cf2.flags.tianqi.get("jinran")) == cf2_jr_before
	# 西游外档临时取出、未保存即放回：仅退回原凭条，西游档零写入
	var cf_xy := XState.new_game_blank()
	XState.current = cf_xy
	var cf_xy_wd := cf2_ok and XStarWarehouse.withdraw_gear(cf_xy, XStarWarehouse.gear()[0])
	var cf_xy_tmp: Dictionary = cf_xy.gear[cf_xy.gear.size() - 1] if cf_xy_wd else {}
	var cf_xy_back := XStarWarehouse.deposit_gear(cf_xy, cf_xy_tmp) if cf_xy_wd else "skip"
	var cf_xy_ok: bool = cf_xy_wd and cf_xy_back == "" and XStarWarehouse.gear().size() == 1 \
		and str(XStarWarehouse.gear()[0].get(J.WH_KEY, "")) == cf1_tok \
		and not cf_xy.flags.has("tianqi")
	# 原档读档、取回原件并保存、开浸染读档：仍是四阶本命且待选可结算
	var cf1_load1 := cf_xy_ok and XSave.load_slot(11)
	var cf1_re := XState.current
	var cf1_wd_real := cf1_load1 and not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(cf1_re, XStarWarehouse.gear()[0])
	var cf1_saved2 := cf1_wd_real and XSave.save(12)
	J.ENABLED = true
	var cf1_load2 := cf1_saved2 and XSave.load_slot(12)
	var cf1_fin := XState.current
	var cf1_bm = J.bound_item(cf1_fin, 1)
	var cf1_fin_ok: bool = cf1_load2 and cf1_bm != null and not cf1_bm.has(J.WH_KEY) \
		and not J._has_wh_receipt(cf1_fin, 1) and str(cf1_bm.get("tq_seed_id", "")) == cf1_sid \
		and int(cf1_bm[J.FIELD].tier) == 4 and _js(cf1_bm[J.FIELD]) == cf1_keep \
		and _marked(cf1_fin, 1).size() == 1 and _count_base(cf1_fin, 3672) == 1 \
		and J.is_benming(cf1_fin, cf1_bm) and _js(J.pending(cf1_fin, 1)) == cf1_pending_keep
	var cf1_choose_ok: bool = cf1_fin_ok and J.choose(cf1_fin, 1, 0).has("ok") and J.pending(cf1_fin, 1) == null
	_check("mv_star_wh_cancel_foreign_save", cf2_ok and cf_xy_ok and cf1_choose_ok,
		[cf2_ok, cf_xy_ok, cf1_fin_ok, cf1_choose_ok])
	XSave.dir_override = prev_save_dir_p1
	XStarWarehouse.path_override = prev_wh_path_p1
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	for f in DirAccess.get_files_at(p1_abs):
		DirAccess.remove_absolute(p1_abs.path_join(f))
	DirAccess.remove_absolute(p1_abs)
	# 西游档时星级仓库照原行为（即使 ENABLED=true 也能列出并存取）
	var sy_wh := XState.new_game_blank()
	XState.current = sy_wh
	var plain_wh_id := 0
	for r in XDB.table("Armors"):
		if r is Dictionary and str(r.get("name", "")) != "" and not XStarWarehouse.push_dct(r) and int(r.get("etypeId", 0)) == 3:
			plain_wh_id = int(r.id)
			break
	sy_wh.gain_gear("armor", plain_wh_id, 1)
	var sy_item: Dictionary = sy_wh.gear[sy_wh.gear.size() - 1]
	var sy_list := XStarWarehouse.carried_gear()
	var sy_dep := XStarWarehouse.deposit_gear(sy_wh, sy_item)
	var sy_wd := not XStarWarehouse.gear().is_empty() and XStarWarehouse.withdraw_gear(sy_wh, XStarWarehouse.gear()[0])
	_check("mv_star_wh_xiyou_normal", plain_wh_id > 0 and sy_list.any(func(e): return is_same(e, sy_item)) and sy_dep == "" and sy_wd,
		[plain_wh_id, sy_dep, sy_wd])
	XStarWarehouse.path_override = ""
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	for p in [wh_path, wh_path.replace(".json", ".ksv")]:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			DirAccess.remove_absolute(abs_p)

	# ---- 7 D300 艾坤：入队不自动给，从 12 件里自选一件当本命；旧档已穿合法件不绕过首次自选（P2-3） ----
	var sk := _new([])
	_join(sk, 3)
	var ak_opts := J.pick_options(sk, 3)
	var ak_none := J.bound_item(sk, 3) == null and _marked(sk, 3).is_empty() and ak_opts.size() == 12
	var ak := J.pick(sk, 3, 4150)
	_check("7_aikun_pick", ak_none and ak.has("ok") and _one(sk, 3)[0] and int(J.bound_item(sk, 3).base) == 4150 and J.pick_options(sk, 3).is_empty()
		and J.pick(sk, 3, 4151).has("error"), [ak_none, ak])
	var akl := _reload(_save(sk))
	_check("7_aikun_reload", int(J.bound_item(akl, 3).base) == 4150 and _one(akl, 3)[0])
	# P2-3：艾坤关开关时已穿合法件 4147、背包另有 4150；开开关读档进待选、保持穿戴；选身上优先原地绑定，选背包复用背包实例
	J.ENABLED = false
	var sk_old := _new([])
	_join(sk_old, 3)
	sk_old.actor(3).change_level(80)
	sk_old.gain_gear("armor", 4147, 1)
	var ak_worn: Dictionary = sk_old.gear[sk_old.gear.size() - 1]
	var ak_worn_iid := str(ak_worn.instanceId)
	XTianqi._wear_items(sk_old, sk_old.actor(3), [ak_worn])
	sk_old.gain_gear("armor", 4150, 1)
	var ak_bag: Dictionary = sk_old.gear[sk_old.gear.size() - 1]
	var ak_bag_iid := str(ak_bag.instanceId)
	var sk_old_save := _save(sk_old)
	J.ENABLED = true
	var sk_m1 := _reload(sk_old_save)
	var sk_pending_ok := J.bound_item(sk_m1, 3) == null and _marked(sk_m1, 3).is_empty() \
		and J.pick_options(sk_m1, 3).size() == 12 \
		and sk_m1.actor(3).raw_equip_list().any(func(e): return str(e.get("instanceId", "")) == ak_worn_iid)
	var sk_p1 := J.pick(sk_m1, 3, 4147)
	var sk_m1_re := _reload(_save(sk_m1))
	_check("7_aikun_old_worn_pick_worn", sk_pending_ok and sk_p1.has("ok")
		and str(J.bound_item(sk_m1, 3).instanceId) == ak_worn_iid and _worn(sk_m1, 3, J.bound_item(sk_m1, 3))
		and _count_base(sk_m1, 4147) == 1 and str(J.bound_item(sk_m1_re, 3).instanceId) == ak_worn_iid
		and _worn(sk_m1_re, 3, J.bound_item(sk_m1_re, 3)),
		[sk_pending_ok, sk_p1, _count_base(sk_m1, 4147)])
	var sk_m2 := _reload(sk_old_save)
	var sk_p2 := J.pick(sk_m2, 3, 4150)
	var sk_m2_re := _reload(_save(sk_m2))
	_check("7_aikun_old_worn_pick_bag", sk_p2.has("ok") and str(J.bound_item(sk_m2, 3).instanceId) == ak_bag_iid
		and _count_base(sk_m2, 4150) == 1 and _marked(sk_m2, 3).size() == 1
		and str(J.bound_item(sk_m2_re, 3).instanceId) == ak_bag_iid and _worn(sk_m2_re, 3, J.bound_item(sk_m2_re, 3)),
		[sk_p2, _count_base(sk_m2, 4150)])

	# ---- 8 D300 西西卡：亲热天堂是本命，带土的面具照常给、照常穿，不是本命；覆盖新招、旧档、重入队、卖出与复用（P2-4） ----
	var sx := _new([])
	_join(sx, 88)
	var mask88 := sx.actor(88).raw_equip_list().filter(func(e): return int(e.get("base", 0)) == 1906)
	_check("8_xixika", _one(sx, 88)[0] and int(J.bound_item(sx, 88).base) == 1905 and mask88.size() == 1 and not J.is_benming(sx, mask88[0])
		and not mask88[0].has(J.FIELD) and _count_base(sx, 1906) == 1, [_one(sx, 88)[1], mask88.size()])
	sx.remove_actor(88)
	_join(sx, 88)
	_check("8_xixika_rejoin_no_extra", _count_base(sx, 1906) == 1 and _count_base(sx, 1905) == 1)
	# 卖掉普通副件后再离队重入队：不重复发
	var a88 := sx.actor(88)
	var m88: Dictionary = a88.raw_equip_list().filter(func(e): return int(e.get("base", 0)) == 1906)[0]
	XEquipment.change(sx, a88, _slot_of(a88, m88), null)
	XItemMarks.sell(sx, m88, 1)
	var sold_gone := _count_base(sx, 1906) == 0
	sx.remove_actor(88)
	_join(sx, 88)
	_check("8_xixika_sold_no_regive", sold_gone and _count_base(sx, 1906) == 0 and _count_base(sx, 1905) == 1,
		[sold_gone, _count_base(sx, 1906)])
	# 旧档迁移：关开关入队并穿旧头饰、无面具 → 开开关读档：本命绑定、旧头饰保留、面具补进背包并记发放；重入队与再读档不重复发
	var old_hat_id := 0
	for r in XDB.table("Armors"):
		if r is Dictionary and int(r.get("etypeId", 0)) == 3 and int(r.get("id", 0)) != 1906 \
				and str(r.get("name", "")) != "" and str(r.get("meta", {}).get("req_actors", "")).strip_edges() == "":
			old_hat_id = int(r.id)
			break
	J.ENABLED = false
	var sx_old := _new([])
	_join(sx_old, 88)
	sx_old.actor(88).change_level(80)
	sx_old.gain_gear("armor", old_hat_id, 1)
	var old_hat: Dictionary = sx_old.gear[sx_old.gear.size() - 1]
	var old_hat_iid := str(old_hat.instanceId)
	XTianqi._wear_items(sx_old, sx_old.actor(88), [old_hat])
	var sx_old_save := _save(sx_old)
	J.ENABLED = true
	var sx_mig := _reload(sx_old_save)
	var kept_hat := sx_mig.actor(88).raw_equip_list().any(func(e): return str(e.get("instanceId", "")) == old_hat_iid)
	var bag_mask := sx_mig.gear.filter(func(e): return str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == 1906)
	var sx_mig_once := _js(_save(sx_mig))
	var sx_mig2 := _reload(_save(sx_mig))
	sx_mig2.remove_actor(88)
	_join(sx_mig2, 88)
	_check("8_xixika_old_migrate", old_hat_id > 0 and _one(sx_mig, 88, false)[0] and int(J.bound_item(sx_mig, 88).base) == 1905
		and kept_hat and bag_mask.size() == 1 and not J.is_benming(sx_mig, bag_mask[0]) and not bag_mask[0].has(J.FIELD)
		and _count_base(sx_mig, 1906) == 1 and _js(_save(_reload(_save(sx_mig)))) == sx_mig_once
		and _count_base(sx_mig2, 1906) == 1,
		[kept_hat, bag_mask.size(), _count_base(sx_mig, 1906), _count_base(sx_mig2, 1906)])
	# 已有普通副件复用：背包已有 1906（新招复用并穿；旧档迁移复用留背包、保留旧头饰）
	var sx_pre := _new([])
	sx_pre.gain_gear("armor", 1906, 1)
	var pre_mask_iid := str(sx_pre.gear[sx_pre.gear.size() - 1].instanceId)
	_join(sx_pre, 88)
	var reused_new := sx_pre.actor(88).raw_equip_list().any(func(e): return str(e.get("instanceId", "")) == pre_mask_iid) and _count_base(sx_pre, 1906) == 1
	J.ENABLED = false
	var sx_pre_old := _new([])
	_join(sx_pre_old, 88)
	sx_pre_old.actor(88).change_level(80)
	sx_pre_old.gain_gear("armor", old_hat_id, 1)
	var old_hat2: Dictionary = sx_pre_old.gear[sx_pre_old.gear.size() - 1]
	var old_hat2_iid := str(old_hat2.instanceId)
	XTianqi._wear_items(sx_pre_old, sx_pre_old.actor(88), [old_hat2])
	sx_pre_old.gain_gear("armor", 1906, 1)
	var pre_mask2_iid := str(sx_pre_old.gear[sx_pre_old.gear.size() - 1].instanceId)
	var sx_pre_old_save := _save(sx_pre_old)
	J.ENABLED = true
	var sx_pre_mig := _reload(sx_pre_old_save)
	var reused_old := _count_base(sx_pre_mig, 1906) == 1 \
		and sx_pre_mig.gear.any(func(e): return str(e.get("instanceId", "")) == pre_mask2_iid) \
		and sx_pre_mig.actor(88).raw_equip_list().any(func(e): return str(e.get("instanceId", "")) == old_hat2_iid)
	_check("8_xixika_reuse_side", reused_new and reused_old, [reused_new, reused_old])

	# ---- 9 D300 小明：选一件当本命，其余八件照原版可换穿；旧档已穿合法件不绕过首次自选（P2-3） ----
	var sxm := _new([])
	_join(sxm, 99)
	var xm := J.pick(sxm, 99, 4991)
	sxm.actor(99).change_level(80)
	var other_ok := true
	for ob in range(4992, 5000):
		sxm.gain_gear("armor", ob, 1)
		var oi: Dictionary = sxm.gear[sxm.gear.size() - 1]
		if not XTianqi._wear_items(sxm, sxm.actor(99), [oi]).is_empty():
			other_ok = false
		if int(J.bound_item(sxm, 99).base) != 4991 or J.is_benming(sxm, oi):
			other_ok = false
	var xml := _reload(_save(sxm))
	var worn_other := xml.actor(99).raw_equip_list().filter(func(e): return int(e.get("base", 0)) == 4999)
	_check("9_xiaoming", xm.has("ok") and other_ok and worn_other.size() == 1 and int(J.bound_item(xml, 99).base) == 4991
		and not _worn(xml, 99, J.bound_item(xml, 99)) and XItemMarks.can_sell(worn_other[0]) == XItemMarks.can_sell(_strip(worn_other[0]))
		and not J.is_benming(xml, worn_other[0]) and _marked(xml, 99).size() == 1, [xm, other_ok, worn_other.size()])
	J.ENABLED = false
	var sxm_old := _new([])
	_join(sxm_old, 99)
	sxm_old.actor(99).change_level(80)
	sxm_old.gain_gear("armor", 4992, 1)
	var xm_worn: Dictionary = sxm_old.gear[sxm_old.gear.size() - 1]
	var xm_worn_iid := str(xm_worn.instanceId)
	XTianqi._wear_items(sxm_old, sxm_old.actor(99), [xm_worn])
	var sxm_old_save := _save(sxm_old)
	J.ENABLED = true
	var sxm_mig := _reload(sxm_old_save)
	var xm_wait := J.bound_item(sxm_mig, 99) == null and J.pick_options(sxm_mig, 99).size() == 9 \
		and sxm_mig.actor(99).raw_equip_list().any(func(e): return str(e.get("instanceId", "")) == xm_worn_iid)
	var xm_pick := J.pick(sxm_mig, 99, 4992)
	var sxm_mig_re := _reload(_save(sxm_mig))
	_check("9_xiaoming_old_worn_pick", xm_wait and xm_pick.has("ok")
		and str(J.bound_item(sxm_mig, 99).instanceId) == xm_worn_iid and _count_base(sxm_mig, 4992) == 1
		and str(J.bound_item(sxm_mig_re, 99).instanceId) == xm_worn_iid and _worn(sxm_mig_re, 99, J.bound_item(sxm_mig_re, 99)),
		[xm_wait, xm_pick])

	# ---- 4.1 C 案：fabao_param 按品阶乘倍率；通用法宝不变 ----
	var sc := _new([])
	_join(sc, nogift)
	var ci = J.bound_item(sc, nogift)
	var plain := _strip(ci)
	var p1 := [XTianqiGear.fabao_param(ci, 0), XTianqiGear.fabao_param(plain, 0)]
	ci[J.FIELD].tier = 4
	var orig_pct := roundi(float(XTianqiGear.gear_base().get("grades", {}).get(XTianqiAffixRoll.QUALITY_KEYS[clampi(XQuality.grade(ci), 0, 6)], 1.0)) * 100.0)
	var p4 := XTianqiGear.fabao_param(ci, 0)
	var want := floorf(XTianqiGear.fabao_param(plain, 0) * float(J.coef_pct(orig_pct, 4)) / float(orig_pct))
	J.ENABLED = false
	var poff := XTianqiGear.fabao_param(ci, 0)
	J.ENABLED = true
	_check("coef_c_tier1_same", p1[0] == p1[1] and p1[0] > 0.0, p1)
	_check("coef_c_tier4", absf(p4 - want) <= 1.0 and p4 > p1[0], [p4, want, orig_pct])
	_check("coef_c_off", poff == p1[1], [poff, p1[1]])

	# ---- 3 通用法宝：不带 req_actors 的法宝不受影响（能卖、能喂入判断照旧、底子照旧） ----
	var gen := {}
	for r in XDB.table("Armors"):
		if r is Dictionary and r.get("meta", {}).has("Magic Weapon") and str(r.meta.get("req_actors", "")).strip_edges() == "" and str(r.get("name", "")) != "":
			gen = r
			break
	sc.gain_gear("armor", int(gen.id), 1)
	var gi: Dictionary = sc.gear[sc.gear.size() - 1]
	J.ENABLED = false
	var g_off := [XItemMarks.can_sell(gi), XSafeSell.reason(sc, gi), XTianqiGear.fabao_param(gi, 0), XFabaoFeed.reason(sc, ci, gi)]
	J.ENABLED = true
	var g_on := [XItemMarks.can_sell(gi), XSafeSell.reason(sc, gi), XTianqiGear.fabao_param(gi, 0), XFabaoFeed.reason(sc, ci, gi)]
	_check("3_generic_fabao", not gen.is_empty() and _js(g_on) == _js(g_off) and not J.is_benming(sc, gi) and not gi.has(J.FIELD), [g_on, g_off])

	# ---- 4 西游档：入队不绑、不写 flags、不锁 ----
	var sy := XState.new_game_blank()
	XState.current = sy
	sy.add_actor(nogift)
	sy.add_actor(84)
	var y_items := _owned(sy)
	_check("4_xiyou_off", not XTianqi.active(sy) and y_items.all(func(e): return not e.has(J.FIELD)) and not sy.flags.has("tianqi")
		and J.ensure_bound(sy, nogift, true).state == "off" and y_items.all(func(e): return not J.is_benming(sy, e)))

	# ---- 开关关着：入队不绑、after_load 不动；门面 _migrate 关开关不写档，开开关正常迁移（P2-2） ----
	J.ENABLED = false
	var sf := _new(_weak(2))
	var f_ok := _owned(sf).all(func(e): return not e.has(J.FIELD)) and sf.flags.tianqi.get("jinran") == null \
		and not (sf.flags.tianqi.get("v", {}) as Dictionary).has("jinran")
	var sfl := _reload(_save(sf))
	_check("off_no_bind", f_ok and _owned(sfl).all(func(e): return not e.has(J.FIELD)) and sfl.flags.tianqi.get("jinran") == null
		and not (sfl.flags.tianqi.get("v", {}) as Dictionary).has("jinran"))
	# 未登记版本的已有分区 {bound:{}, sentinel:7}：关开关读档原样不补 got、不记版本；开开关读档补 got、保留 sentinel 并记版本 1
	var sf_raw := _save(sf)
	sf_raw.flags.tianqi["jinran"] = {"bound": {}, "sentinel": 7}
	if sf_raw.flags.tianqi.get("v") is Dictionary:
		sf_raw.flags.tianqi.v.erase("jinran")
	var sf_off_mig := _reload(sf_raw)
	var off_unreg_ok := _js(sf_off_mig.flags.tianqi.get("jinran")) == _js({"bound": {}, "sentinel": 7}) \
		and not (sf_off_mig.flags.tianqi.get("v", {}) as Dictionary).has("jinran")
	# 已有待选的版本 1 分区：关开关读档原样，开开关恢复
	J.ENABLED = true
	var sf_v1 := _new(_weak(1))
	var v1_id := int(sf_v1.party[0])
	var v1_bm = J.bound_item(sf_v1, v1_id)
	v1_bm[J.FIELD].tier = 2
	v1_bm[J.FIELD].pending = {"kind": "pick", "slot": 2, "old": {"key": "suiji", "tone": "dan"}, "cands": [{"key": "yishi", "tone": "nong"}]}
	var v1_save := _save(sf_v1)
	var v1_sec_keep := _js(v1_save.flags.tianqi.jinran)
	var v1_item_keep := _js(v1_bm[J.FIELD])
	J.ENABLED = false
	var sf_v1_off := _reload(v1_save)
	var off_v1_ok := _js(sf_v1_off.flags.tianqi.get("jinran")) == v1_sec_keep \
		and XTianqiSave.version(sf_v1_off, "jinran") == 1 \
		and _owned(sf_v1_off).any(func(e): return e.get(J.FIELD) is Dictionary and _js(e[J.FIELD]) == v1_item_keep)
	J.ENABLED = true
	var sf_on_mig := _reload(sf_raw)
	var on_unreg_ok: bool = int(sf_on_mig.flags.tianqi.jinran.get("sentinel", 0)) == 7 \
		and sf_on_mig.flags.tianqi.jinran.get("got") is Array \
		and XTianqiSave.version(sf_on_mig, "jinran") == 1 \
		and bool(_one(sf_on_mig, int(sf_on_mig.party[0]), false)[0])
	var sf_v1_on := _reload(_save(sf_v1_off))
	var on_v1_ok := J.pending(sf_v1_on, v1_id) is Dictionary and _js(J.bound_item(sf_v1_on, v1_id)[J.FIELD]) == v1_item_keep \
		and XTianqiSave.version(sf_v1_on, "jinran") == 1
	_check("off_facade_no_write", off_unreg_ok and off_v1_ok and on_unreg_ok and on_v1_ok,
		[off_unreg_ok, off_v1_ok, on_unreg_ok, on_v1_ok])

	# 存档登记：jinran 进了 WIRED
	_check("save_wired", XTianqiSave.WIRED.has("jinran") and XTianqiSave.version(mig, "jinran") == 1)

	J.ENABLED = false
	XGojo.unlock_override = -1
	XTestMode.unlock_override = ""
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", JSON.stringify(x.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func once_dict(js: String) -> Dictionary:
	return JSON.parse_string(js)


## 去掉 jinran 的同件拷贝（比底子、比能不能卖用）
func _strip(item: Dictionary) -> Dictionary:
	var c := item.duplicate(true)
	c.erase(J.FIELD)
	return c
