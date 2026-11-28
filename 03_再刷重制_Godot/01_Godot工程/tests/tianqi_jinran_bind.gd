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


## 现开放名册（同 J0 口径：三档候选去掉停用的，加五条悟）
func _roster() -> Array:
	var ids := []
	for t in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTianqiSkills.ids(t, true):
			if not XImportedBalance.is_disabled_actor(int(id)) and not ids.has(int(id)):
				ids.append(int(id))
	if not ids.has(XGojo.ACTOR):
		ids.append(XGojo.ACTOR)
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
	J.ENABLED = true

	# ---- 6 本命表＝现开放名册 ----
	var roster := _roster()
	var table: Dictionary = J.data().get("benming", {})
	var tk := table.keys().map(func(k): return int(k))
	tk.sort()
	_check("6_table_is_roster", roster.size() == 154 and tk == roster, [roster.size(), tk.size(), roster.filter(func(x): return not tk.has(x)), tk.filter(func(x): return not roster.has(x))])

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
	_check("mv_gojo_no_feed", XFabaoFeed.reason(sg, fb, mask) == "本命不能喂入" and int(pre.used) == 0 and int(real.used) == 0
		and sg.gear.any(func(e): return is_same(e, mask)), [XFabaoFeed.reason(sg, fb, mask), pre.used, real.used])
	J.ENABLED = false
	_check("mv_gojo_feed_off", XFabaoFeed.reason(sg, fb, mask) != "本命不能喂入", XFabaoFeed.reason(sg, fb, mask))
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

	# 强化换件：狗逍遥本命紫电，换上紫电*极后 bound、jinran 整份跟过去
	var su := _new([])
	_join(su, 1)
	var u0 = J.bound_item(su, 1)
	var keep := _js(u0[J.FIELD])
	su.gain_gear("armor", 4512, 1)
	var up: Dictionary = su.gear[su.gear.size() - 1]
	XTianqi._wear_items(su, su.actor(1), [up])
	J.ensure_bound(su, 1, false)
	var u1 = J.bound_item(su, 1)
	_check("mv_upgrade_move", is_same(u1, up) and _js(up[J.FIELD]) == keep and not u0.has(J.FIELD) and _marked(su, 1).size() == 1,
		[u1 != null and is_same(u1, up), u0.has(J.FIELD)])
	var ul := _reload(_save(su))
	_check("mv_upgrade_reload", int(J.bound_item(ul, 1).base) == 4512 and _one(ul, 1)[0])

	# ---- 7 D300 艾坤：入队不自动给，从 12 件里自选一件当本命 ----
	var sk := _new([])
	_join(sk, 3)
	var ak_opts := J.pick_options(sk, 3)
	var ak_none := J.bound_item(sk, 3) == null and _marked(sk, 3).is_empty() and ak_opts.size() == 12
	var ak := J.pick(sk, 3, 4150)
	_check("7_aikun_pick", ak_none and ak.has("ok") and _one(sk, 3)[0] and int(J.bound_item(sk, 3).base) == 4150 and J.pick_options(sk, 3).is_empty()
		and J.pick(sk, 3, 4151).has("error"), [ak_none, ak])
	var akl := _reload(_save(sk))
	_check("7_aikun_reload", int(J.bound_item(akl, 3).base) == 4150 and _one(akl, 3)[0])

	# ---- 8 D300 西西卡：亲热天堂是本命，带土的面具照常给、照常穿，不是本命 ----
	var sx := _new([])
	_join(sx, 88)
	var mask88 := sx.actor(88).raw_equip_list().filter(func(e): return int(e.get("base", 0)) == 1906)
	_check("8_xixika", _one(sx, 88)[0] and int(J.bound_item(sx, 88).base) == 1905 and mask88.size() == 1 and not J.is_benming(sx, mask88[0])
		and not mask88[0].has(J.FIELD) and _count_base(sx, 1906) == 1, [_one(sx, 88)[1], mask88.size()])
	sx.remove_actor(88)
	_join(sx, 88)
	_check("8_xixika_rejoin_no_extra", _count_base(sx, 1906) == 1 and _count_base(sx, 1905) == 1)

	# ---- 9 D300 小明：选一件当本命，其余八件照原版可换穿 ----
	var sxm := _new([])
	_join(sxm, 99)
	var xm := J.pick(sxm, 99, 4991)
	sxm.gain_gear("armor", 4992, 1)
	var other: Dictionary = sxm.gear[sxm.gear.size() - 1]
	var xa := sxm.actor(99)
	var swapped := XTianqi._wear_items(sxm, xa, [other]).is_empty()
	var xml := _reload(_save(sxm))
	var worn_other := xml.actor(99).raw_equip_list().filter(func(e): return int(e.get("base", 0)) == 4992)
	_check("9_xiaoming", xm.has("ok") and swapped and worn_other.size() == 1 and int(J.bound_item(xml, 99).base) == 4991
		and not _worn(xml, 99, J.bound_item(xml, 99)) and XItemMarks.can_sell(worn_other[0]) == XItemMarks.can_sell(_strip(worn_other[0]))
		and not J.is_benming(xml, worn_other[0]) and _marked(xml, 99).size() == 1, [xm, swapped, worn_other.size()])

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

	# ---- 开关关着：入队不绑、after_load 不动 ----
	J.ENABLED = false
	var sf := _new(_weak(2))
	var f_ok := _owned(sf).all(func(e): return not e.has(J.FIELD)) and sf.flags.tianqi.get("jinran") == null
	var sfl := _reload(_save(sf))
	_check("off_no_bind", f_ok and _owned(sfl).all(func(e): return not e.has(J.FIELD)) and sfl.flags.tianqi.get("jinran") == null)
	J.ENABLED = true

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
