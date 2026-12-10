extends Node
## 【cc·八戒·未经审查】深渊／不朽商人（XAbyssMerchant）对「修复后原版」参照 tests/fixtures/merchant29_oracle.json
## （mv_oracle/merchant29_probe.cjs：新源 v0.62.12 把 CE1439 与商人事件那几条字符串参数改回数组＝v0.62.13 修法，26 例）：
## complete（胜负、敌群、换图、领两次、再进图、出现率与保底、未知存在的不朽／深渊身份键）、draw（三档、分组、生成的装备、扣点、次数上限、错误文字）、装备池。
## 另测：MERCHANT29_FIX＝false（回到 v0.62.12 原版）时 355 只取第一个字符、商人页不成立；商人界面三页的行与标题文字。
var checks := 0
var failures: Array = []
var o: Dictionary
var opened := 0
var toasts: Array = []


class FakeHost:
	extends RefCounted
	var page: Node
	func toast(t: String) -> void:
		page.toasts.append(t)
	func refresh_events() -> void:
		pass
	func open_merchant29() -> void:
		page.opened += 1


class FakeInterp:
	extends RefCounted
	var host: FakeHost


func check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		if failures.size() <= 30:
			print("FAIL ", tag, " ", JSON.stringify(detail).left(1500))


func _ready() -> void:
	_run.call_deferred()


static func norm(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[str(k)] = norm(v[k])
		return out
	if v is Array:
		return v.map(func(x): return norm(x))
	return v


func interp() -> FakeInterp:
	var h := FakeHost.new()
	h.page = self
	var i := FakeInterp.new()
	i.host = h
	return i


func fresh() -> XState:
	var s := XState.new_game_blank()
	XState.current = s
	s.party.clear()
	for id in [1, 8, 9, 10]:
		s.add_actor(id)
	s.map_id = 4
	toasts = []
	opened = 0
	XAbyssMerchant.battle = {}
	XAbyssMerchant.active = false
	MVEventCore.fixed_random = 0.5
	return s


func goto(s: XState, map: int, seed := 0.5) -> void:
	MVEventCore.fixed_random = seed
	XAlienBattle.on_map_setup(s, s.map_id, map)
	XYunshangOrders.on_map_setup(s, s.map_id, map)
	XAbyssMerchant.on_map_setup(s, s.map_id, map)
	s.map_id = map
	MVEventCore.fixed_random = 0.5


func fight(s: XState, troop: int, result) -> void:
	XAbyssMerchant.battle_started(s, troop)
	if result != null:
		XAbyssMerchant.battle_ended(int(result))


func complete(s: XState, appear: float) -> bool:
	MVEventCore.fixed_random = appear
	var ok: bool = await XAbyssMerchant.complete(s, interp())
	MVEventCore.fixed_random = 0.5
	return ok


func snap(s: XState) -> Dictionary:
	var r = XAbyssMerchant.run(s)
	var l = s.flags.get(XAbyssMerchant.LEDGER_FLAG)
	return norm({"run": null if r == null else {"sequence": r.sequence, "claimed": r.claimed, "appeared": r.appeared, "used": r.used, "seed": r.seed,
			"identity": r.get("identity"), "pool": (r.pool as Array).size() if r.has("pool") else null},
		"ledger": null if l == null else l.duplicate(true), "has": XAbyssMerchant.has_merchant(s), "toasts": toasts.duplicate(), "pushed": opened})


func want_snap(a: Dictionary) -> Dictionary:
	return norm({"run": a.run, "ledger": a.ledger, "has": a.has, "toasts": a.toasts, "pushed": (a.pushed as Array).size()})


func case_of(id: String) -> Dictionary:
	for c in o.cases:
		if c.id == id:
			return c
	return {}


func _run() -> void:
	XAbyssMerchant.NO_FORCE_OPEN = false   # 原版对照：出现就弹出商人界面；T621 不强制弹出由 xiyou_t621_merchant 核
	o = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/merchant29_oracle.json"))
	check("source", o.sourceIdentity.runtimeInputs == XDB.load_json("manifest.json").runtimeInputs)
	check("cases", o.cases.size() == 26 and o.cases.all(func(c): return c.errors.is_empty()))
	var c := XAbyssMerchant.config()
	check("config", norm({"costs": c.costs, "reward": c.reward, "encounterRate": c.encounterRate, "pity": c.pity, "visitLimit": c.visitLimit}) == norm(o.config), o.config)
	XAbyssMerchant.LAYER_LEDGER = false  # 原版对照段：每图／来源／不朽分账（T224 按层合账的回退支）
	await complete_cases()
	XAbyssMerchant.KEEP_BASE_AFFIXES = false  # 原版对照段：商人装备只留买的那条（T547 保留底装备随机词条的回退支）
	await draw_cases()
	XAbyssMerchant.KEEP_BASE_AFFIXES = true
	keep_base_cases()
	pool_cases()
	await fix_switch()
	await ui_layout()
	ui_rows()
	XAbyssMerchant.LAYER_LEDGER = true
	await layer_cases()
	MVEventCore.fixed_random = -1.0
	print("TEST_RESULT=" + JSON.stringify({"passed": checks - failures.size(), "total": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)


func complete_cases() -> void:
	for x in o.cases:
		var id := str(x.id)
		if not id.begins_with("complete.") or not x.setup.has("rolls"):
			continue
		var s := fresh()
		var rolls: Array = x.setup.rolls
		goto(s, int(x.setup.map), float(rolls[0]))
		var before := snap(s)
		check(id + ".before", norm(before.run) == norm(x.observed.before.run), [before.run, x.observed.before.run])
		fight(s, int(x.setup.troop), x.setup.result)
		await complete(s, float(rolls[1]))
		var got := snap(s)
		check(id, got == want_snap(x.observed.after), [got, x.observed.after])
		check(id + ".page", MVEvent.merchant29_present() == (int(x.observed.after.page if x.observed.after.page != null else 0) == 1), [MVEvent.merchant29_present(), x.observed.after.page])
	var s := fresh()
	goto(s, 37)
	var ok: bool = await XAbyssMerchant.complete(s, interp())
	check("complete.no_battle", not ok and snap(s) == want_snap(case_of("complete.no_battle").observed.after), snap(s))
	s = fresh()
	goto(s, 37)
	fight(s, int(XAbyssMerchant.route(37).troops[0]), 0)
	await complete(s, 0.9)
	var second := await complete(s, 0.1)
	check("complete.twice", second == bool(case_of("complete.twice").observed.second) and snap(s) == want_snap(case_of("complete.twice").observed.after), snap(s))
	s = fresh()
	goto(s, 37)
	fight(s, int(XAbyssMerchant.route(37).troops[0]), 0)
	goto(s, 38)
	ok = await XAbyssMerchant.complete(s, interp())
	check("complete.left_map", not ok and snap(s) == want_snap(case_of("complete.left_map").observed.after), snap(s))
	s = fresh()
	goto(s, 37)
	fight(s, int(XAbyssMerchant.route(37).troops[0]), 0)
	goto(s, 4)
	goto(s, 37)
	ok = await XAbyssMerchant.complete(s, interp())
	check("complete.reenter", not ok and snap(s) == want_snap(case_of("complete.reenter").observed.after), snap(s))
	s = fresh()
	var rounds := []
	for i in 4:
		goto(s, 4)
		goto(s, 37)
		fight(s, int(XAbyssMerchant.route(37).troops[0]), 0)
		await complete(s, 0.9)
		var sn := snap(s)
		rounds.append({"appeared": sn.run.appeared, "misses": sn.ledger.misses, "balances": sn.ledger.balances, "toasts": sn.toasts})
	check("complete.pity", norm(rounds) == norm(case_of("complete.pity").observed.rounds), rounds)
	for tag in ["abyss", "immortal", "legacy"]:
		var x := case_of("unknown." + tag)
		if x.is_empty():
			continue
		s = fresh()
		var origin = x.setup.origin
		if origin == null:
			s.set_variable(107, 2)
		s.map_id = 4 if origin == null else int(origin)
		goto(s, int(x.setup.map))
		fight(s, int(x.observed.troop), 0)
		check("unknown.%s.immortal" % tag, XYunshangOrders.immortal_clear(s, int(x.observed.troop)) == bool(x.observed.immortal))
		await complete(s, 0.1)
		check("unknown." + tag, snap(s) == want_snap(x.observed.after), [snap(s), x.observed.after])


func present(map: int, bal: int) -> XState:
	var s := fresh()
	goto(s, map)
	fight(s, int(XAbyssMerchant.route(map).troops[0]), 0)
	await complete(s, 0.1)
	XAbyssMerchant.ledger(s).balances[str(XAbyssMerchant.run(s).identity.key)] = bal
	XAbyssMerchant.active = false
	return s


func view(i) -> Dictionary:
	if i is String:
		return {"ok": false, "error": i}
	return norm({"ok": true, "item": {"base": int(i.base), "name": i.name, "params": i.params, "affix": i._codexExtraAffix29, "slots": i.upgradeSlots}})


func want_view(r: Dictionary) -> Dictionary:
	if not r.ok:
		return {"ok": false, "error": r.error}
	return norm({"ok": true, "item": {"base": r.item.base, "name": r.item.name, "params": r.item.params, "affix": r.item.affix, "slots": r.item.slots}})


func draw_cases() -> void:
	for x in o.cases:
		var id := str(x.id)
		if not id.begins_with("draw.t"):
			continue
		var s: XState = await present(int(x.setup.map), 500)
		var g := "" if x.setup.group == null else str(x.setup.group)
		check(id + ".pool", XAbyssMerchant.pool(s, g).size() == int(x.observed.pool), XAbyssMerchant.pool(s, g).size())
		var before := s.gear.size()
		var got := view(XAbyssMerchant.draw(s, int(x.setup.tier), g))
		var want := want_view(x.observed)
		check(id, got == want, [got, want])
		var key := str(XAbyssMerchant.run(s).identity.key)
		check(id + ".after", XAbyssMerchant.balance(s, key) == int(x.observed.balance) and int(XAbyssMerchant.run(s).used) == int(x.observed.used)
			and s.gear.size() - before == (1 if want.ok else 0), [XAbyssMerchant.balance(s, key), XAbyssMerchant.run(s).used])
	var seq := case_of("draw.sequence")
	var s: XState = await present(37, 500)
	var out := []
	for n in 4:
		out.append(view(XAbyssMerchant.draw(s, 0, "武器")))
	check("draw.sequence", out == (seq.observed.out as Array).map(func(r): return want_view(r)), out)
	check("draw.sequence.after", XAbyssMerchant.balance(s, "abyss:37") == int(seq.observed.balance) and int(XAbyssMerchant.run(s).used) == int(seq.observed.used))
	s = await present(37, 29)
	check("draw.poor", view(XAbyssMerchant.draw(s, 0, "武器")) == want_view(case_of("draw.poor").observed.r))
	s = fresh()
	goto(s, 37)
	check("draw.no_merchant", view(XAbyssMerchant.draw(s, 0, "武器")) == want_view(case_of("draw.no_merchant").observed.r))
	s = await present(37, 500)
	check("draw.bad_tier", view(XAbyssMerchant.draw(s, 3, "武器")) == want_view(case_of("draw.bad_tier").observed.r))


func pool_cases() -> void:
	for x in o.cases:
		if not str(x.id).begins_with("pool."):
			continue
		var map := int(x.setup.map)
		var got := (XAbyssMerchant.route(map).pool as Array).map(func(d): return [str(d.db), int(d.id), str(XAbyssMerchant.item(d).name), XAbyssMerchant.group(d)])
		check(str(x.id), str(XAbyssMerchant.route(map).name) == str(x.observed.name) and norm(got) == norm(x.observed.pool), got)


## 回退开关 O-286：MERCHANT29_FIX＝false 时 355 只取第一个字符（v0.62.12 原版），商人页不成立
func fix_switch() -> void:
	var s: XState = await present(37, 500)
	check("fix.on.page", MVEvent.merchant29_present())
	MVEvent.MERCHANT29_FIX = false
	check("fix.off.page", not MVEvent.merchant29_present())
	var ce: Array = XDB.rec("CommonEvents", 1439).list
	var last: Dictionary = ce.filter(func(cmd): return int(cmd.code) == 355).back()
	check("fix.off.raw", str(last.parameters[0]) == "i" and str(last.get("mvStringParameters", "")).ends_with("complete(this);"), last)
	MVEvent.MERCHANT29_FIX = true
	check("fix.on.has", XAbyssMerchant.has_merchant(s))


## T547（XAbyssMerchant.KEEP_BASE_AFFIXES）：西游档商人买的装备保留底装备自带的随机词条行、照普通掉落掷，买的那条必出且排第一。
## 同一份随机数下，商人装备除买的那条以外的词条＝同底装备普通生成（XGear.create）掷出的词条，即条数与词条池同普通装备。
func _merchant_item(s: XState, d: Dictionary, affix: Dictionary, seed: int) -> Dictionary:
	var made := XAbyssMerchant.generate(s, d, affix, XAbyssMerchant.seed_random(seed))
	s.gear.erase(made)
	return made


func _plain_item(s: XState, d: Dictionary, seed: int) -> Dictionary:
	var saved := {}
	for k in ["x", "xn", "xs", "xsn"]:
		saved[k] = s.rom.get(k)
	s.rom.x = []
	s.rom.xn = 0
	s.rom.xs = []
	s.rom.xsn = 0
	XGear.roll_fn = XAbyssMerchant.seed_random(seed)
	var made := XGear.create("weapon" if str(d.db) == "Weapons" else "armor", int(d.id), s)
	XGear.roll_fn = Callable()
	for k in saved:
		if saved[k] == null:
			s.rom.erase(k)
		else:
			s.rom[k] = saved[k]
	return made


func keep_base_cases() -> void:
	const N := 400
	var s := fresh()
	var pool: Array = XAbyssMerchant.route(37).pool
	var bases := {"Armors": pool.filter(func(d): return str(d.db) == "Armors" and not (XDB.rec("Armors", int(d.id)).get("equipment", {}).get("affixes", []) as Array).is_empty()),
		"Weapons": pool.filter(func(d): return str(d.db) == "Weapons" and not (XDB.rec("Weapons", int(d.id)).get("equipment", {}).get("affixes", []) as Array).is_empty())}
	check("keep.bases", not bases.Armors.is_empty() and not bases.Weapons.is_empty(), [bases.Armors.size(), bases.Weapons.size()])
	for db in ["Armors", "Weapons"]:
		var d: Dictionary = bases[db][0]
		for cat in XAbyssMerchant.CATEGORIES:
			var bought: Dictionary = XAbyssMerchant.candidates(cat, db)[0]
			var bought_q := XGear.quality(XDB.rec(str(bought.db), int(bought.id)))
			var first_ok := true
			var same_ok := true
			var grade_ok := true
			var extra := 0
			var plain_extra := 0
			var old_extra := 0
			var lower_rolls := 0  # 随机行掷出比买的档位低的品质（就是 P1-1 会被降档的情形）
			var higher_kept := 0  # 随机行掷出比买的档位高的品质，且成品保住了那个高品质
			for seed in range(1, N + 1):
				var m := _merchant_item(s, d, bought, seed * 7919)
				var p := _plain_item(s, d, seed * 7919)
				var ids: Array = m.affixIds
				var ok1: bool = not ids.is_empty() and int(ids[0].id) == int(bought.id) and str(ids[0].table) == str(bought.db) \
					and norm(m._codexExtraAffix29) == norm({"db": str(bought.db), "id": int(bought.id)})
				if first_ok and not ok1:
					print("T547 bought_first 不符：", JSON.stringify([ids, m._codexExtraAffix29, bought]))
				first_ok = first_ok and ok1
				same_ok = same_ok and norm(ids.slice(1)) == norm(p.affixIds)
				extra += ids.size() - 1
				plain_extra += (p.affixIds as Array).size()
				XAbyssMerchant.KEEP_BASE_AFFIXES = false
				var o_item := _merchant_item(s, d, bought, seed * 7919)
				XAbyssMerchant.KEEP_BASE_AFFIXES = true
				old_extra += (o_item.affixIds as Array).size() - 1
				var top_q := bought_q
				for r in ids.slice(1):
					var rq_meta: Dictionary = XDB.rec(str(r.table), int(r.id)).get("meta", {})
					if not rq_meta.has("quality"):
						continue
					var rq := clampi(int(rq_meta.quality), 0, 15)
					if rq < bought_q:
						lower_rolls += 1
					top_q = maxi(top_q, rq)
				if top_q > bought_q and XGear.quality(m) == top_q:
					higher_kept += 1
				# 品质与星级：不低于只带买的那条（回退支），也不低于掷出的最高品质
				var ok2: bool = XGear.quality(m) >= XGear.quality(o_item) and XGear.quality(m) == top_q \
					and XQuality.stars(m).length() >= XQuality.stars(o_item).length()
				if grade_ok and not ok2:
					print("T547 降档：", JSON.stringify([cat, db, XGear.quality(m), XGear.quality(o_item), top_q, XQuality.stars(m), XQuality.stars(o_item), ids]))
				grade_ok = grade_ok and ok2
			print("T547 %s/%s 底装备 %d：%d 次商人抽取，买的以外共 %d 条随机词条（同底普通生成 %d 条；回退支 %d 条）；低于买的品质的随机行 %d 条，高于且保住 %d 次" % [db, cat, int(d.id), N, extra, plain_extra, old_extra, lower_rolls, higher_kept])
			check("keep.%s.%s.bought_first" % [db, cat], first_ok)
			check("keep.%s.%s.same_as_plain" % [db, cat], same_ok)
			check("keep.%s.%s.rolls_some" % [db, cat], extra > 0, extra)
			check("keep.%s.%s.rollback_none" % [db, cat], old_extra == 0, old_extra)
			check("keep.%s.%s.grade_kept" % [db, cat], grade_ok)
			if cat != "mod":
				check("keep.%s.%s.lower_exercised" % [db, cat], lower_rolls > 0, lower_rolls)
	# 买 Mod 档、随机行掷出更高品质（神话）再掷出低品质：成品保住最高的神话，不被买的 Mod 或后面的低品质行拉低
	var dA: Dictionary = bases.Armors[0]
	var low_id := 0
	for row in XDB.rec("Armors", int(dA.id)).get("equipment", {}).get("affixes", []):
		for choice in row.choices:
			for n in choice.ids:
				var mq: Dictionary = XDB.rec("Armors", int(n)).get("meta", {})
				if low_id == 0 and mq.has("quality") and clampi(int(mq.quality), 0, 15) < 13:
					low_id = int(n)
	var mod_b: Dictionary = XAbyssMerchant.candidates("mod", "Armors")[0]
	var myth_b: Dictionary = XAbyssMerchant.candidates("mythic", "Armors")[0]
	var myth_rec := XDB.rec(str(myth_b.db), int(myth_b.id))
	var blue := XGear.template("armor", int(dA.id))
	var up := XGear.roll_item(blue, s, [{"kind": "suffix", "choices": [{"chance": 100, "ids": [int(myth_b.id)]}]},
		{"kind": "suffix", "choices": [{"chance": 100, "ids": [low_id]}]}], [{"table": str(mod_b.db), "id": int(mod_b.id), "kind": "prefix"}])
	var up_ids: Array = up.get("affixIds", []).map(func(r): return int(r.id))
	check("keep.mod_rolls_higher_kept", low_id > 0 and up_ids == [int(mod_b.id), int(myth_b.id), low_id]
		and XGear.quality(up) == XGear.quality(myth_rec) and str(up.meta.get("ici")) == str(myth_rec.get("meta", {}).get("ici")),
		[low_id, up_ids, XGear.quality(up), up.meta.get("ici")])
	# 普通掉落（不传 forced_affixes）：T784 起西游档也保最高档（神话）；开关 QUALITY_TOP_V784 关掉时照原版，后合的低品质行覆写
	var plain_rows := [{"kind": "suffix", "choices": [{"chance": 100, "ids": [int(myth_b.id)]}]},
		{"kind": "suffix", "choices": [{"chance": 100, "ids": [low_id]}]}]
	var plain := XGear.roll_item(XGear.template("armor", int(dA.id)), s, plain_rows.duplicate(true))
	check("keep.plain_top_t784", XGear.quality(plain) == XGear.quality(myth_rec), [XGear.quality(plain)])
	XGear.QUALITY_TOP_V784 = false
	var plain_off := XGear.roll_item(XGear.template("armor", int(dA.id)), s, plain_rows.duplicate(true))
	XGear.QUALITY_TOP_V784 = true
	check("keep.plain_unprotected", XGear.quality(plain_off) == XGear.quality(XDB.rec("Armors", low_id)), [XGear.quality(plain_off)])
	# 天启篇档不走保留：跟回退支一样只留买的那条
	var d0: Dictionary = bases.Armors[0]
	var b0: Dictionary = XAbyssMerchant.candidates("mod", "Armors")[0]
	s.flags["tianqi"] = {"rules": 1}
	var tq_extra := 0
	for seed in range(1, 51):
		tq_extra += (_merchant_item(s, d0, b0, seed * 7919).affixIds as Array).size() - 1
	s.flags.erase("tianqi")
	check("keep.tianqi_unchanged", tq_extra == 0, tq_extra)


## 商人界面三页的行与标题（照 Scene_Merchant29 home29／preview29／tiers29）
func ui_rows() -> void:
	var s: XState = await present(37, 100)
	check("ui.home.info", XMerchant29Page.home_info(s) == ["深渊商人　深渊:无垠虚空", "战利品点 100　剩余抽取 3 次"], XMerchant29Page.home_info(s))
	var rows := XMerchant29Page.home_rows(s).map(func(r): return [r.text, r.get("enabled", true)])
	check("ui.home.rows", rows == [["查看本副本完整装备池", true], ["抽取武器", true], ["抽取防具", true], ["抽取饰品", true], ["离开", true]], rows)
	var tiers := XMerchant29Page.tier_rows(s).map(func(r): return [r.text, r.enabled])
	check("ui.tiers", tiers == [["30点　必出1条Mod特效", true], ["90点　必出1条神话特效", true], ["150点　必出1条混沌神话特效", false]], tiers)
	var pool := XMerchant29Page.pool_rows(37)
	check("ui.pool", pool.size() == 21 and pool[0].text == "冰霜之王的泪滴　饰品", pool.slice(0, 2))


## 期二版面（Scene_Merchant29.create／list29／updateHelp／render29／turn29）
func ui_layout() -> void:
	var s: XState = await present(37, 100)
	var page := XMerchant29Page.new()
	add_child(page)
	check("ui2.rects", page.header.position == Vector2(0, 0) and page.header.size == Vector2(1280, 100)
		and page.list.position == Vector2(0, 100) and page.list.size == Vector2(550, 620)
		and page.detail.position == Vector2(550, 100) and page.detail.size == Vector2(730, 556)
		and page.nav.position == Vector2(550, 656) and page.nav.size == Vector2(730, 64), [page.list.size, page.detail.size])
	check("ui2.home", page.title_lines == XMerchant29Page.home_info(s) and page.detail_rows == [["确认选择；取消返回上一级。", 22, "#ffffff", false, 0]]
		and page.nav_text() == "◀ 上一页     1／1     下一页 ▶", [page.detail_rows, page.nav_text()])
	page.list.select(1)
	page._home_pick(page.rows[1])
	check("ui2.tier.help", page.title_lines[0] == "武器抽奖　深渊:无垠虚空" and str(page.detail_rows[0][0]) == "消耗本路线战利品点30；装备本体和具体特效随机。", page.detail_rows)
	page.list.select(2)
	page._ok.call(page.rows[2])
	check("ui2.tier.error", page.detail_key.begins_with("text:") and str(page.detail_rows[0][0]) != "" and int(XAbyssMerchant.run(s).used) == 0, page.detail_rows)
	page._back.call()
	page._home_pick(page.rows[0])
	var it: Dictionary = page.rows[0].item
	var want := XHelpCard.desc_params(it, 1 if XHelpCard.kind_of(it) == "weapon" else 2)
	check("ui2.pool.detail", page.title_lines[0] == "深渊:无垠虚空　完整装备池（21件）" and page.detail_rows == want and page.page == 0, page.detail_rows.slice(0, 2))
	# 详情分页：内容高 528，每页 488；长文字超出一屏时 1＋ceil(溢出／488) 页，翻到末页不越界
	page.set_text("\n".join(range(40).map(func(i): return "第%d行" % i)))
	var ch := 556.0 - 28.0
	var want_pages := maxi(1, 1 + ceili(maxf(0.0, page.full_h - ch) / (ch - 40.0)))
	check("ui2.pages", page.pages == want_pages and page.pages >= 2, [page.full_h, page.pages])
	page.turn(1)
	check("ui2.turn", page.page == 1 and page.origin_y == minf(page.full_h - ch, ch - 40.0) and page.nav_text() == "◀ 上一页     2／%d     下一页 ▶" % page.pages, [page.origin_y, page.nav_text()])
	page.turn(99)
	page.turn(1)
	check("ui2.turn.end", page.page == page.pages - 1 and page.origin_y == page.full_h - ch, page.origin_y)
	page.turn(-99)
	check("ui2.turn.start", page.page == 0 and page.origin_y == 0.0)
	page._pool_pick(page.rows[1])
	check("ui2.pool.pick", page.detail_key.begins_with("item:") and page.page == mini(1, page.pages - 1), [page.page, page.pages])
	page.queue_free()


## T224 按层合账（XAbyssMerchant.LAYER_LEDGER）：每层两份——深渊一份（同层各深渊图）、未知存在一份（普通和不朽共用）；
## 旧存档分开的点数并进对应那份；按难度、出现概率给点（TIERED_REWARD）：13 层低 8 高 14，15～22 层低 8 高 11，其余 10
func layer_cases() -> void:
	var s := fresh()
	s.flags[XAbyssMerchant.LEDGER_FLAG] = {"sequence": 3, "balances": {"abyss:37": 20, "abyss:38": 4, "abyss:152:from:37": 10, "immortal:152:from:38": 5, "abyss:999": 3},
		"misses": {"abyss:37": 1, "abyss:38": 2, "abyss:152:from:37": 1}}
	var l := XAbyssMerchant.ledger(s)
	check("layer.merge.abyss", int(l.balances.get("layer:13:abyss", 0)) == 24 and not l.balances.has("abyss:37") and not l.balances.has("abyss:38"), l.balances)
	check("layer.merge.unknown", int(l.balances.get("layer:13:unknown", 0)) == 15 and not l.balances.has("immortal:152:from:38")
		and not l.balances.has("abyss:152:from:37"), l.balances)
	check("layer.merge.other", int(l.balances.get("abyss:999", 0)) == 3 and l.balances.size() == 3, l.balances)
	check("layer.merge.misses", int(l.misses.get("layer:13:abyss", 0)) == 2 and int(l.misses.get("layer:13:unknown", 0)) == 1 and l.misses.size() == 2, l.misses)
	check("layer.merge.record", norm(l.merged) == {"abyss:37": 20, "abyss:38": 4, "abyss:152:from:37": 10, "immortal:152:from:38": 5}, l.get("merged"))
	XAbyssMerchant.ledger(s)
	check("layer.merge.once", int(l.balances.get("layer:13:abyss", 0)) == 24 and int(l.balances.get("layer:13:unknown", 0)) == 15, l.balances)
	# 同层 37（低难 8）、38（高难 14）共一份深渊点
	goto(s, 37)
	fight(s, 145, 0)
	check("layer.claim.37", await complete(s, 0.9) and str(XAbyssMerchant.run(s).identity.key) == "layer:13:abyss" and XAbyssMerchant.balance(s, "layer:13:abyss") == 32
		and toasts.back() == "获得本层深渊战利品点＋8（本层共 32 点）。深渊商人出现了。", [XAbyssMerchant.run(s), l.balances, toasts])
	# 保底按这一份算：并账后深渊份已连续 2 次没出现（＝pity−1）→ 这次必出
	check("layer.pity", bool(XAbyssMerchant.run(s).appeared) and int(l.misses.get("layer:13:abyss", -1)) == 0, [XAbyssMerchant.run(s), l.misses])
	goto(s, 38)
	fight(s, 152, 0)
	check("layer.claim.38", await complete(s, 0.9) and XAbyssMerchant.balance(s, "layer:13:abyss") == 46 and toasts.back() == "获得本层深渊战利品点＋14（本层共 46 点）。", [l.balances, toasts])
	check("layer.miss.38", not bool(XAbyssMerchant.run(s).appeared) and int(l.misses.get("layer:13:abyss", -1)) == 1 and int(l.misses.get("layer:13:unknown", -1)) == 1, l.misses)
	# 152 普通（来源 37）8、不朽（来源 38）14，共一份未知存在点，跟深渊那份不通
	goto(s, 152)
	s.flags[XYunshangOrders.ORIGIN_FLAG] = 37
	fight(s, 454, 0)
	var who: Dictionary = XAbyssMerchant.battle.identity
	check("layer.152.normal", await complete(s, 0.9) and str(who.key) == "layer:13:unknown" and str(who.kind) == "深渊商人"
		and XAbyssMerchant.balance(s, "layer:13:unknown") == 23 and toasts.back() == "获得本层未知存在战利品点＋8（本层共 23 点）。", [who, l.balances, toasts])
	check("layer.152.pity", not bool(XAbyssMerchant.run(s).appeared) and int(l.misses.get("layer:13:unknown", -1)) == 2, l.misses)
	goto(s, 37)
	goto(s, 152)
	s.flags[XYunshangOrders.ORIGIN_FLAG] = 38
	fight(s, 454, 0)
	who = XAbyssMerchant.battle.identity
	check("layer.152.immortal", await complete(s, 0.9) and str(who.key) == "layer:13:unknown" and str(who.kind) == "不朽商人"
		and XAbyssMerchant.balance(s, "layer:13:unknown") == 37 and toasts.back() == "获得本层未知存在战利品点＋14（本层共 37 点）。不朽商人出现了。", [who, l.balances, toasts])
	check("layer.apart", XAbyssMerchant.balance(s, "layer:13:abyss") == 46 and int(l.misses.get("layer:13:unknown", -1)) == 0 and int(l.misses.get("layer:13:abyss", -1)) == 1,
		[l.balances, l.misses])
	# 单图层、其它层
	s.map_id = 223
	check("layer.identity.unknown26", str(XAbyssMerchant.identity(s, 647).key) == "layer:26:unknown")
	s.map_id = 184
	check("layer.identity.abyss26", str(XAbyssMerchant.identity(s, 0).key) == "layer:26:abyss" and bool(XAbyssMerchant.identity(s, 0).high))
	s.map_id = 175
	check("layer.identity.single", str(XAbyssMerchant.identity(s, 0).key) == "layer:25:abyss" and bool(XAbyssMerchant.identity(s, 0).high))
	s.map_id = 113
	check("layer.identity.low", str(XAbyssMerchant.identity(s, 0).key) == "layer:天之上:abyss" and not bool(XAbyssMerchant.identity(s, 0).high))
	# 抽取扣在所属那份；点数不足的提示跟着那份
	var cur = XAbyssMerchant.run(s)
	s.map_id = 152
	check("layer.draw.unknown", XAbyssMerchant.draw(s, 0, "") is Dictionary and XAbyssMerchant.balance(s, "layer:13:unknown") == 7
		and XAbyssMerchant.balance(s, "layer:13:abyss") == 46, l.balances)
	check("layer.draw.short", str(XAbyssMerchant.draw(s, 0, "")) == "本层未知存在战利品点不足。")
	# 升级前就开着的这一轮（身份还是旧键）：读、扣都落到所属那份
	s.map_id = 37
	cur.identity = {"key": "abyss:37", "kind": "深渊商人", "map": 37}
	cur.used = 0
	check("layer.oldkey.balance", XAbyssMerchant.balance(s, "abyss:37") == 46)
	var got = XAbyssMerchant.draw(s, 0, "")
	check("layer.oldkey.draw", got is Dictionary and XAbyssMerchant.balance(s, "layer:13:abyss") == 16 and not l.balances.has("abyss:37"), [got if got is String else "ok", l.balances])
	# 按难度给点的回退：每场照配置 10
	# 按层表：每层低／高难点数（同层未知存在普通／不朽同一行），表外 10
	var want := {37: [8, 14], 50: [8, 11], 52: [8, 11], 56: [8, 11], 58: [8, 11], 164: [8, 11], 167: [8, 11],
		152: [8, 14], 160: [8, 11], 161: [8, 11], 162: [8, 11], 176: [8, 11], 141: [8, 11],
		107: [10, 10], 110: [10, 10], 113: [10, 10], 174: [10, 10], 175: [10, 10], 184: [10, 10], 211: [10, 10], 216: [10, 10], 159: [10, 10],
		177: [10, 10], 223: [10, 10], 210: [10, 10]}
	var got_t := {}
	for m in want:
		got_t[m] = [XAbyssMerchant.reward_of({"map": m, "high": false}), XAbyssMerchant.reward_of({"map": m, "high": true})]
	check("layer.tier.table", norm(got_t) == norm(want), got_t)
	check("layer.tier.high_maps", [38, 51, 53, 57, 59, 165, 168].all(func(m): return XAbyssMerchant.high_abyss(m))
		and not [37, 50, 52, 56, 58, 164, 167, 107, 110, 113].any(func(m): return XAbyssMerchant.high_abyss(m)))
	# 期望：13 层 2/3×8＋1/3×14、15～22 层 1/3×8＋2/3×11 都正好 10
	check("layer.tier.mean", (2 * 8 + 14) == 30 and (8 + 2 * 11) == 30)
	XAbyssMerchant.TIERED_REWARD = false
	check("layer.tier.off", XAbyssMerchant.reward_of({"map": 38, "high": true}) == 10 and XAbyssMerchant.reward_of({"map": 37, "high": false}) == 10)
	XAbyssMerchant.TIERED_REWARD = true
	# 回退：关掉后照原版分开记、每场 10，已并过的不拆回
	XAbyssMerchant.LAYER_LEDGER = false
	s.map_id = 37
	check("layer.off.identity", str(XAbyssMerchant.identity(s, 145).key) == "abyss:37" and int(XAbyssMerchant.ledger(s).balances.get("layer:13:abyss", 0)) == 16
		and XAbyssMerchant.reward_of(XAbyssMerchant.identity(s, 145)) == 10)
	XAbyssMerchant.LAYER_LEDGER = true
