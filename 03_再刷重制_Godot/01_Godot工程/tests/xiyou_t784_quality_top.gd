extends Node
## T784 专项：西游档装备品质＝底子和所有合入词条里最高的那档（XGear.QUALITY_TOP_V784）。
## 1. 新掉落复现：星辰耀光·洪荒（Armor 4485，底子 9）先合混沌神话（15）、后合两条神话特效（14）：改前★★「神话（神话特效）」，改后★★★「神话（混沌特效）」，
##    颜色、ici 跟着走；除 meta.quality／ici 外逐位一致、不多耗随机数（下一件也一样）。
## 2. 高低按七档再旧档：底子 12（超·神器）＋ 13（Mod专属）词条 → 仍是 12；底子 9 ＋ 最后合 8 的词条 → 不降到 8。
## 3. 老存档：改前掉的那件存档、开关打开读回 → 升到 15，词条、数值、锁定名、插槽、强化、实例号都不动；再存再读结果一样（幂等）；
##    已经比词条高的不降；仓库、身上穿着的也重算；坏件（缺 meta、未知词条、底子不存在）跳过不报错。
## 4. 卖出：挂机卖出开到旧档 0～14（神话★★及以下）、词条保留关掉，带混沌词条的那件改前会卖、改后不卖；保留门槛「神话特效★★及以上」时两边都不卖；
##    品质排序按新品质；法宝喂养按新档归桶。
## 5. 天启篇零变化：天启篇档掉落开关开／关逐位一致；天启篇档读档不迁移。
## 7. R1：跨存档星级仓库旧件列表与取出即按最高档（天启篇档／开关关不动）；词条 table／id 类型坏（System 表名等）跳过不崩；JSON 读回的 float 品质不反向降档。
## 6. 开关回退：QUALITY_TOP_V784 = false 时掉落复现改前★★、读档不改任何东西。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const ARMOR := 4485
const CHAOS := 4897   # 混沌神话词条（<quality:15>）
const MYTH := 4800    # 神话特效词条（<quality:14>）
var checks := 0
var failures: Array = []


func _ready() -> void:
	TestEnv.isolate("xiyou_t784_quality_top")
	_run.call_deferred()


func check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		print("FAIL ", tag, " ", JSON.stringify(detail).left(800))


func _state(tianqi := false) -> XState:
	var s := XState.new_game(2, 1, [8, 9, 10])
	if tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [1]}
	XState.current = s
	return s


## 截图那件：row7 只给混沌神话、row8／row9 只给神话特效（其余行照原配置）
func _shot_rows() -> Array:
	var rows: Array = (XGear.template("armor", ARMOR).equipment.affixes as Array).duplicate(true)
	for k in [7, 8, 9]:
		for c in rows[k].choices:
			c.chance = 100
			c.ids = [CHAOS if k == 7 else MYTH]
	return rows


var _rng := RandomNumberGenerator.new()


func _roll(s: XState, on: bool, rows := [], kind := "armor", id := ARMOR) -> Dictionary:
	XGear.QUALITY_TOP_V784 = on
	_rng.seed = 784
	s.rom = {"x": [], "xn": 0, "xs": [], "xsn": 0, "g": [], "gn": 0, "m": []}
	XGear.roll_fn = func(): return _rng.randf()
	var item := XGear.roll_item(XGear.template(kind, id), s, rows)
	var next := XGear.roll_item(XGear.template(kind, id), s)  # 下一件也一样：不多耗随机数
	XGear.roll_fn = Callable()
	XGear.QUALITY_TOP_V784 = true
	return {"item": item, "next": next}


func _strip(item: Dictionary) -> Dictionary:
	var c := item.duplicate(true)
	c.meta.erase("quality")
	c.meta.erase("ici")
	return c


func _ids(item: Dictionary) -> Array:
	return (item.get("affixIds", []) as Array).map(func(a): return int(a.id))


func _test_drop() -> Dictionary:
	var s := _state()
	var off := _roll(s, false, _shot_rows())
	var on := _roll(s, true, _shot_rows())
	var a: Dictionary = off.item
	var b: Dictionary = on.item
	var ids := _ids(b)
	check("drop/shot_affixes", ids.has(CHAOS) and ids.count(MYTH) == 2 and ids.find(CHAOS) < ids.rfind(MYTH), ids)
	check("drop/old_two_stars", XGear.quality(a) == 14 and XQuality.stars(a) == "★★" and XQuality.label(a, "armor") == "神话（神话特效）",
		[a.meta.get("quality"), XQuality.stars(a), XQuality.label(a, "armor")])
	check("drop/new_three_stars", XGear.quality(b) == 15 and XQuality.stars(b) == "★★★" and XQuality.label(b, "armor") == "神话（混沌特效）"
		and str(b.meta.get("ici")) == "15", [b.meta.get("quality"), b.meta.get("ici"), XQuality.stars(b), XQuality.label(b, "armor")])
	check("drop/new_color", XQuality.color_text(b) == str(XQuality.config().colors[6]) and XGear.color(b) == XQuality.color(b))
	check("drop/only_quality_differs", JSON.stringify(_strip(a)) == JSON.stringify(_strip(b)))
	check("drop/no_extra_rng", JSON.stringify(off.next) == JSON.stringify(on.next) or XGear.quality(on.next) != XGear.quality(off.next)
		and JSON.stringify(_strip(off.next)) == JSON.stringify(_strip(on.next)))
	print("T784 shot: off=%s %s%s | on=%s %s%s" % [a.meta.quality, XQuality.stars(a), XQuality.label(a, "armor"), b.meta.quality, XQuality.stars(b), XQuality.label(b, "armor")])
	# 随机掷 200 件：改后品质＝底子与各词条最高档，且不低于改前
	var low := 0
	var bad := []
	for n in range(200):
		_rng.seed = 1000 + n
		s.rom = {"x": [], "xn": 0, "xs": [], "xsn": 0, "g": [], "gn": 0, "m": []}
		XGear.roll_fn = func(): return _rng.randf()
		var it := XGear.roll_item(XGear.template("armor", ARMOR), s)
		XGear.roll_fn = Callable()
		var want := XGear.quality_rank(XGear.template("armor", ARMOR).meta.quality)
		for i in _ids(it):
			want = maxi(want, XGear.quality_rank(XDB.rec("Armors", i).meta.get("quality")))
		if XGear.quality_rank(it.meta.quality) != want:
			bad.append([n, it.meta.quality, want])
		if XQuality.grade(it) < 5:
			low += 1
	check("drop/random_max", bad.is_empty(), bad.slice(0, 5))
	check("drop/random_not_below_base", low == 0, low)
	return a


func _test_rank() -> void:
	var s := _state()
	# 底子 12（超·神器）合 13（Mod专属）词条：13 的七档是不朽，比 12 的神话低，留 12
	var base12 := 0
	var aff13 := 0
	for w in XDB.table("Armors"):
		if not w is Dictionary or str(w.get("name", "")) == "":
			continue
		if base12 == 0 and str(w.get("meta", {}).get("quality", "")) == "12" and (w.get("equipment", {}).get("affixes", []) as Array).is_empty():
			base12 = int(w.id)
		if aff13 == 0:
			for row in w.get("equipment", {}).get("affixes", []):
				for c in row.choices:
					for i in c.ids:
						if aff13 == 0 and str(XDB.rec("Armors", int(i)).get("meta", {}).get("quality", "")) == "13":
							aff13 = int(i)
	var t := XGear.template("armor", base12)
	var rows := [{"kind": "prefix", "choices": [{"chance": 100, "ids": [aff13]}]}]
	var r: Dictionary = _roll(s, true, rows, "armor", base12).item
	check("rank/12_over_13", base12 > 0 and aff13 > 0 and _ids(r).has(aff13) and XGear.quality(r) == 12, [base12, aff13, r.get("meta", {}).get("quality"), _ids(r)])
	check("rank/rank_order", XGear.quality_rank(12) > XGear.quality_rank(13) and XGear.quality_rank("15") > XGear.quality_rank(14)
		and XGear.quality_rank("x") == -1 and XGear.quality_rank(null) == -1 and XGear.quality_rank(16) == -1)
	# R1 P2-3：JSON 读回的 float 品质按数值认（15.0＝15），带小数、字典、数组不认
	check("rank/float_quality", XGear.quality_rank(15.0) == XGear.quality_rank(15) and XGear.quality_rank(12.0) == XGear.quality_rank("12")
		and XGear.quality_rank(" 14 ") == XGear.quality_rank(14) and XGear.quality_rank(14.5) == -1 and XGear.quality_rank(16.0) == -1
		and XGear.quality_rank(-1.0) == -1 and XGear.quality_rank({}) == -1 and XGear.quality_rank([15]) == -1 and XGear.quality_rank(NAN) == -1,
		[XGear.quality_rank(15.0), XGear.quality_rank(14.5)])
	# 底子 9 最后合 8 的词条：不降
	var aff8 := 0
	for row in XGear.template("armor", ARMOR).equipment.affixes:
		for c in row.choices:
			for i in c.ids:
				if aff8 == 0 and str(XDB.rec("Armors", int(i)).meta.get("quality", "")) == "8":
					aff8 = int(i)
	var r2: Dictionary = _roll(s, true, [{"kind": "prefix", "choices": [{"chance": 100, "ids": [aff8]}]}]).item
	var r2o: Dictionary = _roll(s, false, [{"kind": "prefix", "choices": [{"chance": 100, "ids": [aff8]}]}]).item
	check("rank/base_not_lowered", aff8 > 0 and XGear.quality(r2o) == 8 and XGear.quality(r2) == 9 and str(r2.meta.get("ici")) == str(XGear.template("armor", ARMOR).meta.get("ici")),
		[aff8, r2o.meta.get("quality"), r2.meta.get("quality"), r2.meta.get("ici")])


func _load(d: Dictionary) -> XState:
	var s := XState.from_dict(JSON.parse_string(JSON.stringify(d)))
	XState.current = s
	return s


func _find(s: XState, iid: String) -> Dictionary:
	var all := s.gear.duplicate()
	for a in s.actors.values():
		all.append_array(a.raw_equip_list())
	for w in s.warehouses.values():
		for list in w.get("items", {}).values():
			all.append_array(list)
	for e in all:
		if e is Dictionary and str(e.get("instanceId", "")) == iid:
			return e
	return {}


func _test_save(old_item: Dictionary) -> void:
	var s := _state()
	var bag := old_item.duplicate(true)
	s.gear.append(bag)
	s.register_gear(bag)
	bag.name = str(bag.name) + "[锁定]"
	bag.upgradeSlots = 3
	bag["boostCount"] = 2
	# 身上穿的、仓库里的也是改前那件（各自一份）
	var worn := old_item.duplicate(true)
	s.register_gear(worn)
	var actor := s.actor(int(s.party[0]))
	var slot := -1
	for i in actor.equip_slots().size():
		if slot < 0 and int(actor.equip_slots()[i]) == int(worn.etypeId) and i < actor.equips.size():
			slot = i
	var worn_ok := slot >= 0
	if worn_ok:
		actor.equips[slot] = worn
	XWarehouse.create(s, "<仓库:1>")
	var ware := old_item.duplicate(true)
	ware.instanceId = "t784-ware"
	var wk = s.warehouses.keys()[0] if not s.warehouses.is_empty() else null
	if wk != null:
		var groups: Dictionary = s.warehouses[wk].get("items", {})
		if groups.is_empty():
			s.warehouses[wk]["items"] = {"armor": [ware]}
		else:
			(groups.values()[0] as Array).append(ware)
	# 比词条高的不降
	var high := old_item.duplicate(true)
	high.instanceId = "t784-high"
	high.meta.quality = "15"
	high.meta.ici = "7"
	s.gear.append(high)
	# 坏件：缺 meta、未知词条、底子不存在
	s.gear.append({"kind": "armor", "base": ARMOR, "instanceId": "t784-nometa", "affixIds": [{"table": "Armors", "id": CHAOS, "kind": "prefix"}]})
	s.gear.append({"kind": "armor", "base": ARMOR, "instanceId": "t784-unknown", "meta": {"quality": "9"}, "affixIds": [{"table": "Armors", "id": 999999, "kind": "prefix"}]})
	s.gear.append({"kind": "armor", "base": 999999, "instanceId": "t784-nobase", "meta": {"quality": "1"}, "affixIds": [{"table": "Armors", "id": CHAOS, "kind": "prefix"}]})
	s.gear.append({"kind": "weapon", "base": 1, "instanceId": "t784-badaffix", "meta": {"quality": "2"}, "affixIds": [{"kind": "prefix"}]})
	# R1 P2-2：词条 table／id 类型不对（System 表名、字典 id、数字表名、非数字 id）跳过不崩；坏项后面的正常词条照算
	var bad_affs := [{"table": "System", "id": 1, "kind": "prefix"}, {"table": "Armors", "id": {"x": 1}, "kind": "prefix"},
		{"table": 5, "id": CHAOS, "kind": "prefix"}, {"table": "Armors", "id": "abc", "kind": "prefix"}, {"table": "Armors", "id": [CHAOS], "kind": "prefix"},
		{"table": "Armors", "id": -3, "kind": "prefix"}, {"table": null, "id": CHAOS, "kind": "prefix"}]
	var sys_only := old_item.duplicate(true)
	sys_only.instanceId = "t784-sys"
	sys_only.meta.quality = "9"
	sys_only.meta.erase("ici")
	sys_only.affixIds = bad_affs.duplicate(true)
	s.gear.append(sys_only)
	var sys_mix := sys_only.duplicate(true)
	sys_mix.instanceId = "t784-sysmix"
	sys_mix.affixIds = bad_affs.duplicate(true) + [{"table": "Armors", "id": CHAOS, "kind": "prefix"}]
	s.gear.append(sys_mix)
	# R1 P2-3：整数写进 meta.quality 的老件（JSON 往返成 15.0），底子 9＋神话特效 14 → 不降到 14
	var num_q := old_item.duplicate(true)
	num_q.instanceId = "t784-numq"
	num_q.meta.quality = 15
	num_q.meta.ici = 15
	num_q.affixIds = [{"table": "Armors", "id": MYTH, "kind": "prefix"}]
	s.gear.append(num_q)
	var num_low := num_q.duplicate(true)
	num_low.instanceId = "t784-numlow"
	num_low.meta.quality = 8
	num_low.meta.erase("ici")
	num_low.affixIds = [{"table": "Armors", "id": CHAOS, "kind": "prefix"}]
	s.gear.append(num_low)
	# 豁免：云裳天衣、魔冠、三法宝（品质有意自定）
	for pair in [["t784-robe", XYunshang.ROBE_FIRST], ["t784-crown", XDemonCrown.ARMOR], ["t784-relic", 4048]]:
		var ex := XGear.template("armor", int(pair[1]))
		ex.instanceId = pair[0]
		ex.meta["quality"] = "4"
		ex.affixIds = [{"table": "Armors", "id": CHAOS, "kind": "prefix"}]
		s.gear.append(ex)
	var d := s.to_dict()
	var bag_id := str(bag.instanceId)
	var worn_id := str(worn.instanceId)
	# 开关关：读档不动
	XGear.QUALITY_TOP_V784 = false
	var s0 := _load(d)
	check("save/off_untouched", XGear.quality(_find(s0, str(bag.instanceId))) == 14 and XGear.quality(_find(s0, "t784-ware")) == 14
		and int(XGear.last_quality_migrate.get("before", 0)) == 0)
	var g0: Array = s0.to_dict().gear
	XGear.QUALITY_TOP_V784 = true
	var s1 := _load(d)
	var st: Dictionary = XGear.last_quality_migrate.duplicate(true)
	print("T784 migrate stat: ", JSON.stringify(st))
	var b1 := _find(s1, bag_id)
	# 开关开／关读回的同一份存档：除被升的那几件的 meta.quality／ici 外逐位一致
	var g1: Array = s1.to_dict().gear
	var same := g0.size() == g1.size()
	for i in mini(g0.size(), g1.size()):
		if not g0[i] is Dictionary or not g0[i].get("meta") is Dictionary:
			same = same and JSON.stringify(g0[i]) == JSON.stringify(g1[i])
		else:
			same = same and JSON.stringify(_strip(g0[i])) == JSON.stringify(_strip(g1[i]))
	check("save/on_off_only_quality_differs", same)
	check("save/bag_upgraded", XGear.quality(b1) == 15 and XQuality.stars(b1) == "★★★" and str(b1.meta.ici) == "15" and XQuality.label(b1, "armor") == "神话（混沌特效）",
		[b1.get("meta")])
	var before: Dictionary = JSON.parse_string(JSON.stringify(bag))
	check("save/bag_rest_same", JSON.stringify(_strip(before)) == JSON.stringify(_strip(b1)), [before.get("name"), b1.get("name")])
	check("save/lock_slots_boost_kept", str(b1.name).ends_with("[锁定]") and int(b1.upgradeSlots) == 3 and int(b1.get("boostCount", 0)) == 2)
	var w1 := _find(s1, worn_id)
	check("save/worn_upgraded", worn_ok and XGear.quality(w1) == 15 and s1.actor(int(s1.party[0])).raw_equip_list().any(func(e): return is_same(e, w1)), [worn_ok, w1.get("meta")])
	var h1 := _find(s1, "t784-ware")
	check("save/warehouse_upgraded", wk != null and XGear.quality(h1) == 15, h1.get("meta"))
	var hi := _find(s1, "t784-high")
	check("save/no_downgrade", str(hi.meta.quality) == "15" and str(hi.meta.ici) == "7", hi.get("meta"))
	check("save/bad_skipped", _find(s1, "t784-nometa").get("meta") == null and str(_find(s1, "t784-unknown").meta.quality) == "9"
		and str(_find(s1, "t784-nobase").meta.quality) == "1" and str(_find(s1, "t784-badaffix").meta.quality) == "2",
		[_find(s1, "t784-unknown").get("meta"), _find(s1, "t784-nobase").get("meta"), _find(s1, "t784-badaffix").get("meta")])
	check("save/exempt_kept", ["t784-robe", "t784-crown", "t784-relic"].all(func(k): return str(_find(s1, k).get("meta", {}).get("quality", "")) == "4"),
		["t784-robe", "t784-crown", "t784-relic"].map(func(k): return _find(s1, k).get("meta", {}).get("quality")))
	var sv := _state()
	sv.gear.append(sys_only.duplicate(true))
	var dv: Dictionary = JSON.parse_string(JSON.stringify(sv.to_dict()))
	var dv_ok := XSave.valid_data(JSON.parse_string(JSON.stringify(dv)))
	var sv1 := _load(dv)
	check("save/valid_data_system_table", dv_ok and str(sv1.gear.back().get("meta", {}).get("quality")) == "9", [dv_ok, sv1.gear.back().get("meta", {}).get("quality")])
	XState.current = s1
	check("save/bad_table_skipped", str(_find(s1, "t784-sys").meta.quality) == "9", _find(s1, "t784-sys").get("meta"))
	check("save/bad_table_then_good", XGear.quality(_find(s1, "t784-sysmix")) == 15, _find(s1, "t784-sysmix").get("meta"))
	var nq := _find(s1, "t784-numq")
	check("save/float_quality_not_lowered", XGear.quality_rank(nq.meta.quality) == XGear.quality_rank(15) and XGear.quality(nq) == 15
		and int(nq.meta.get("ici", 0)) == 15, nq.get("meta"))
	check("save/float_low_upgraded", XGear.quality(_find(s1, "t784-numlow")) == 15, _find(s1, "t784-numlow").get("meta"))
	check("save/counts", int(st.before) == (3 if wk != null else 2) + 2 and (st.changed as Array).size() == int(st.before) and int(st.after) == 0, st)
	# 幂等：再存再读，一样
	var d2 := s1.to_dict()
	var s2 := _load(d2)
	check("save/idempotent", JSON.stringify(s2.to_dict().gear) == JSON.stringify(JSON.parse_string(JSON.stringify(d2)).gear)
		and int(XGear.last_quality_migrate.before) == 0 and JSON.stringify(_find(s2, worn_id)) == JSON.stringify(w1))
	# 天启篇档：读档不迁移
	var dq: Dictionary = JSON.parse_string(JSON.stringify(d))
	dq.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [1]}
	var sq := _load(dq)
	check("tianqi/no_migrate", XGear.quality(_find(sq, bag_id)) == 14 and int(XGear.last_quality_migrate.get("before", 0)) == 0)
	_test_sell(_state(), old_item, b1)
	_test_star_warehouse(old_item)


## R1 P2-1：跨存档星级仓库里的旧件，西游档列表显示与取出都按最高档（不用再存读两次）；天启篇档、开关关都不动
func _star_reload() -> void:
	XStarWarehouse._loaded_path = "<unloaded>"


func _star_deposit(old_item: Dictionary, iid: String) -> void:
	var s := _state()
	var e: Dictionary = JSON.parse_string(JSON.stringify(old_item))  # 存进去的是 JSON 读回的样子
	e.instanceId = iid
	s.gear.append(e)
	s.register_gear(e)
	XGear.QUALITY_TOP_V784 = false  # 存入时照旧（存的就是旧品质）
	var r := XStarWarehouse.deposit_gear(s, e)
	XGear.QUALITY_TOP_V784 = true
	check("star/deposit_" + iid, r == "" and XGear.quality(XStarWarehouse.gear().back()) == 14, [r, XStarWarehouse.last_error])


func _test_star_warehouse(old_item: Dictionary) -> void:
	XStarWarehouse.path_override = OS.get_user_data_dir().path_join("t784_star_warehouse.json")
	DirAccess.remove_absolute(XStarWarehouse.path())
	XStarWarehouse.o_withdraw_txn = false  # 取出即落定：本专项换档重读仓库，不想让没存档的取出退回仓库
	_star_reload()
	_star_deposit(old_item, "t784-star-a")
	# 天启篇档看列表、取出：不动
	_star_reload()
	var tq := _state(true)
	check("star/tianqi_list_untouched", XStarWarehouse.withdrawable_gear().all(func(e): return XGear.quality(e) == 14))
	check("star/tianqi_withdraw_untouched", XStarWarehouse.withdraw_gear(tq, XStarWarehouse.gear()[0]) and XGear.quality(tq.gear.back()) == 14, tq.gear.back().get("meta"))
	# 开关关：西游档列表、取出都不动
	_star_deposit(old_item, "t784-star-b")
	_star_reload()
	var s0 := _state()
	XGear.QUALITY_TOP_V784 = false
	var off_list := XStarWarehouse.withdrawable_gear().all(func(e): return XGear.quality(e) == 14)
	var off_wd := XStarWarehouse.withdraw_gear(s0, XStarWarehouse.gear()[0]) and XGear.quality(s0.gear.back()) == 14
	XGear.QUALITY_TOP_V784 = true
	check("star/off_untouched", off_list and off_wd)
	# 西游档：重读仓库后不看列表直接取出 → 取出即★★★
	_star_deposit(old_item, "t784-star-c")
	_star_reload()
	var s1 := _state()
	var raw: Dictionary = XStarWarehouse.gear()[0]
	check("star/stored_old", XGear.quality(raw) == 14)
	check("star/withdraw_upgraded", XStarWarehouse.withdraw_gear(s1, raw) and XGear.quality(s1.gear.back()) == 15 and str(s1.gear.back().meta.get("ici")) == "15"
		and XQuality.stars(s1.gear.back()) == "★★★", s1.gear.back().get("meta"))
	check("star/withdraw_rest_same", _ids(s1.gear.back()) == _ids(old_item) and str(s1.gear.back().name) == str(old_item.name),
		[_ids(s1.gear.back()), _ids(old_item), s1.gear.back().name, old_item.name])
	# 西游档：重读仓库后看列表 → 列表里就是★★★，取出也是
	_star_deposit(old_item, "t784-star-d")
	_star_reload()
	var s2 := _state()
	var shown := XStarWarehouse.withdrawable_gear()
	check("star/list_upgraded", shown.size() == 1 and XGear.quality(shown[0]) == 15 and XQuality.stars(shown[0]) == "★★★",
		shown.map(func(e): return [e.get("instanceId"), e.get("meta", {}).get("quality"), XQuality.stars(e)]))
	check("star/list_withdraw", XStarWarehouse.withdraw_gear(s2, shown[0]) and XGear.quality(s2.gear.back()) == 15)
	XStarWarehouse.o_withdraw_txn = true
	XStarWarehouse.path_override = ""
	_star_reload()


func _test_sell(s: XState, old_item: Dictionary, new_item: Dictionary) -> void:
	var c := XHangUpAuto.sell_config(s)
	for q in range(16):
		c["quality%d" % q] = q <= 14  # 神话★★及以下
	var a := old_item.duplicate(true)
	a.instanceId = "t784-sell-old"
	var b := new_item.duplicate(true)
	b.instanceId = "t784-sell-new"
	b.name = str(old_item.name)
	s.gear = [a, b]
	c["keepAffixTier41"] = -1
	var p := XSafeSell.plan(s)
	check("sell/tier_off_old_sold_new_kept", p.sell.any(func(e): return is_same(e, a)) and not p.sell.any(func(e): return is_same(e, b))
		and not p.keep.any(func(k): return is_same(k.item, b)), [p.sell.size(), p.keep.size()])
	c["keepAffixTier41"] = 7  # 神话特效★★及以上
	p = XSafeSell.plan(s)
	check("sell/tier7_neither_sold", p.sell.is_empty(), p.sell.map(func(e): return e.instanceId))
	# 一键出售「神话」档、默认保留门槛（不朽及以上）：词条保留
	c.erase("keepAffixTier41")
	p = XSafeSell.plan(s, 6)
	check("sell/onekey_myth_kept", p.sell.is_empty() and p.keep.any(func(k): return is_same(k.item, b)), [p.sell.size(), p.keep.map(func(k): return k.reason)])
	# 品质排序：新那件排在改前那件前面
	check("sort/by_quality", XGear.quality(b) > XGear.quality(a))
	# 法宝喂养归桶：都在神话档（6），不会混进不朽以下的整档喂入
	check("feed/grade", XFabaoFeed.grade_of(b) == 6)


func _test_tianqi() -> void:
	var s := _state(true)
	var off := _roll(s, false)
	s = _state(true)
	var on := _roll(s, true)
	check("tianqi/drop_identical", JSON.stringify(off.item) == JSON.stringify(on.item) and JSON.stringify(off.next) == JSON.stringify(on.next))
	s = _state(true)
	var off2 := _roll(s, false, _shot_rows())
	s = _state(true)
	var on2 := _roll(s, true, _shot_rows())
	check("tianqi/shot_rows_identical", JSON.stringify(off2.item) == JSON.stringify(on2.item))
	var aff8 := 0
	for row in XGear.template("armor", ARMOR).equipment.affixes:
		for c in row.choices:
			for i in c.ids:
				if aff8 == 0 and str(XDB.rec("Armors", int(i)).meta.get("quality", "")) == "8":
					aff8 = int(i)
	var low_rows := [{"kind": "prefix", "choices": [{"chance": 100, "ids": [aff8]}]}]
	s = _state(true)
	var off3 := _roll(s, false, low_rows)
	s = _state(true)
	var on3 := _roll(s, true, low_rows)
	check("tianqi/low_affix_identical", _ids(on3.item).has(aff8) and XGear.quality(on3.item) == 8 and JSON.stringify(off3.item) == JSON.stringify(on3.item),
		[_ids(on3.item), on3.item.get("meta", {}).get("quality")])


func _run() -> void:
	var old_item := _test_drop()
	_test_rank()
	_test_save(old_item)
	_test_tianqi()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t784_quality_top", "passed": checks - failures.size(), "total": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)
