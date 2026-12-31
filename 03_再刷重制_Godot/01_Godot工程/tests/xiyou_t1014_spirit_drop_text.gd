extends Node
## T1014 专项：全库精魂掉落率说明与实际结算一致（含反向检查、39 件装备 3 种子无词条核对、12 本技能书与老档隔离）。
const Kit := preload("res://tests/lib/tq_save_kit.gd")

const T1009_REAL_GEAR := {
	"Weapons:1610": 5,
	"Armors:478": 5,
	"Armors:522": 10,
	"Armors:625": 5,
	"Armors:1877": 5,
	"Armors:2543": 5,
	"Armors:2608": 5,
	"Armors:3605": 5,
	"Armors:3612": 5,
	"Armors:3653": 5,
	"Armors:3712": 5,
	"Armors:3731": 5,
	"Armors:4243": 5,
	"Armors:4374": 5,
}

const T1009_ZERO_ARMORS := [
	513, 617, 622, 983, 1014, 1078, 1576, 1622, 1720, 1824, 1825, 1860, 2513,
	2601, 2617, 3704, 3764, 3933, 3950, 3955, 3956, 3958, 3977, 4012, 4019,
]

## 12 本加精魂技能书：[道具ID, 学会的技能ID, 预期精魂掉落率%]
const GOLD_BOOKS := [
	[783, 2753, 10],
	[792, 2754, 10],
	[803, 2785, 10],
	[1264, 3233, 10],
	[1651, 7198, 10],
	[2252, 6552, 5],
	[2253, 6553, 8],
	[2263, 6563, 10],
	[2293, 7169, 3],
	[2294, 7170, 5],
	[3219, 11319, 10],
	[2303, 6603, 10],
]

const GOLD_ORBS := [780, 2003, 2055]

var _pass := 0
var _total := 0


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, got = "") -> void:
	_total += 1
	_pass += 1 if ok else 0
	if not ok:
		print("  FAIL ", name, "  ", got)


static func _card_text(d: Dictionary) -> String:
	var parts := [str(d.get("title", "")), str(d.get("desc", ""))]
	for sec in d.get("sections", []):
		if not sec is Dictionary:
			continue
		parts.append(str(sec.get("title", "")))
		for n in sec.get("nums", []):
			if n is Dictionary:
				parts.append("%s %s" % [str(n.get("name", "")), str(n.get("num", ""))])
		for r in sec.get("kv_rows", []):
			if r is Dictionary:
				parts.append("%s %s" % [str(r.get("head", r.get("label", ""))), str(r.get("text", ""))])
		for r in sec.get("rows", []):
			if r is Dictionary:
				parts.append(str(r.get("text", "")))
	return "\n".join(PackedStringArray(parts))


static func _gear_build_text(card: Dictionary) -> String:
	var parts := [str(card.get("desc", ""))]
	for n in card.get("nums", []):
		parts.append("%s %s" % [str(n.get("name", "")), str(n.get("num", ""))])
	for r in card.get("rows", []):
		parts.append("%s %s" % [str(r.get("head", r.get("label", ""))), str(r.get("text", ""))])
	for r in card.get("suits", []):
		parts.append("%s %s" % [str(r.get("head", r.get("label", ""))), str(r.get("text", ""))])
	return "\n".join(PackedStringArray(parts))


static func _help_text(rows: Array) -> String:
	return "\n".join(PackedStringArray(rows.map(func(r): return str(r[0]))))


func _run() -> void:
	var kit := Kit.new("t1014_spirit_drop_text")
	XUiSkin.FORCE = true
	var s: XState = Kit.new_game()
	var a: XActor = s.members()[0]
	XTianqiSecrets._ensure_index()

	_check_39_t1009_gear(s)
	_check_all_gear(s, a)
	_check_all_books_and_items(s, a)
	_check_west_unchanged()

	XUiSkin.FORCE = false
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": _pass, "total": _total}))
	get_tree().quit(0 if _pass == _total else 1)


func _check_39_t1009_gear(s: XState) -> void:
	# 1. 39 件按多种子（无随机词条）实测 income_bonus 并查原始特性
	for seed_val in Kit.SEEDS:
		s.orb_seed = int(seed_val)
		var st := Kit.new_game("jianxian", "war", int(seed_val))
		var act: XActor = st.members()[0]
		var base_gold := XTianqiMoney.income_bonus([act], st)
		for key in T1009_REAL_GEAR:
			var db: String = str(key).get_slice(":", 0)
			var gid := int(str(key).get_slice(":", 1))
			var kind := "weapon" if db == "Weapons" else "armor"
			var g := XGear.create(kind, gid, st)
			g["tianqi_affixes"] = []
			act.equips.fill(null)
			act.equips[maxi(act.equip_slots().find(int(g.get("etypeId", 1))), 0)] = g
			act.refresh_passive()
			var bonus := XTianqiMoney.income_bonus([act], st) - base_gold
			_check("39件真加_seed%d_%s" % [seed_val, key], roundi(bonus) == int(T1009_REAL_GEAR[key]), bonus)
		for aid in T1009_ZERO_ARMORS:
			var g := XGear.create("armor", aid, st)
			g["tianqi_affixes"] = []
			act.equips.fill(null)
			act.equips[maxi(act.equip_slots().find(int(g.get("etypeId", 1))), 0)] = g
			act.refresh_passive()
			var bonus := XTianqiMoney.income_bonus([act], st) - base_gold
			var raw: Dictionary = XDB.table("Armors")[aid]
			var raw_note := str(raw.get("note", ""))
			var raw_grup := raw_note.contains("passiveGRUP")
			var raw_suits: Array = raw.get("equipment", {}).get("suits", [])
			var suit_has_grup := false
			for sid in raw_suits:
				var fbs := XTianqiSuitFixed.fixed_bonuses(int(sid))
				for fb in fbs:
					var br: Array = fb.get("bResultPlus", [0, 0, 0])
					if br.size() > 1 and not is_zero_approx(float(br[1])):
						suit_has_grup = true
			_check("39件实为0_seed%d_A%d" % [seed_val, aid],
				is_zero_approx(bonus) and not raw_grup and not suit_has_grup,
				[bonus, raw_grup, suit_has_grup])
	XState.current = s
	XTextFix.sync_mode()


func _check_all_gear(s: XState, a: XActor) -> void:
	a.equips.fill(null)
	a.skill_ids = []
	a.refresh_passive()
	var base_gold := XTianqiMoney.income_bonus([a], s)
	var share := {}
	var pos_count := 0
	var zero_count := 0
	for db in ["Weapons", "Armors"]:
		var tbl: Array = XDB.table(db)
		var kind := "weapon" if db == "Weapons" else "armor"
		for i in range(1, tbl.size()):
			var raw = tbl[i]
			if not raw is Dictionary or str(raw.get("name", "")) == "":
				continue
			var g := XGear.create(kind, i, s)
			g["tianqi_affixes"] = []
			a.equips.fill(null)
			a.equips[maxi(a.equip_slots().find(int(g.get("etypeId", 1))), 0)] = g
			XSkillShare.refresh(s, share)
			a.refresh_passive()
			var bonus := XTianqiMoney.income_bonus([a], s) - base_gold
			var card := XTianqiGearCard.build(g, null)
			var card_d := XSkinItemPage.card_data(g, false)
			var txt_build := _gear_build_text(card)
			var txt_skin := _card_text(card_d)
			var tag := "%s:%d" % [db, i]
			if absf(bonus) > 1e-6:
				pos_count += 1
				var pct := roundi(bonus)
				var want := "精魂掉落率 +%d%%" % pct
				var want_hc := "精魂掉落率+%d%%" % pct
				var hc := _help_text(XHelpCard.content(g, kind))
				_check("装备正检_T1009名单_" + tag, T1009_REAL_GEAR.get(tag, -1) == pct, [bonus, T1009_REAL_GEAR.get(tag, -1)])
				_check("装备正检_gear_card_" + tag, txt_build.contains(want) and not txt_build.contains("精魂获取"), txt_build)
				_check("装备正检_skin_" + tag, txt_skin.contains(want) and not txt_skin.contains("精魂获取"), txt_skin)
				_check("装备正检_help_card_" + tag, hc.contains(want_hc), hc)
			else:
				zero_count += 1
				var bad := txt_build.contains("精魂掉落率") or txt_build.contains("精魂获取") or txt_build.contains("精魂掉落") \
					or txt_skin.contains("精魂掉落率") or txt_skin.contains("精魂获取") or txt_skin.contains("精魂掉落")
				if bad:
					_check("装备反检_零加成不许写_" + tag, false, [txt_build, txt_skin])
	_check("装备正检总数为14", pos_count == 14, pos_count)
	_check("装备反检总数覆盖全库", zero_count > 1000, zero_count)


func _check_all_books_and_items(s: XState, a: XActor) -> void:
	a.equips.fill(null)
	var gold_book_ids := {}
	for row in GOLD_BOOKS:
		gold_book_ids[int(row[0])] = true
		var iid := int(row[0])
		var sid := int(row[1])
		var want_pct := int(row[2])

		a.skill_ids = []
		a.refresh_passive()
		var g0 := XTianqiMoney.income_bonus([a], s)
		var d0 := XTianqiDrop.party_bonus(s, [a])
		var e0 := a.sparam(9)
		a.skill_ids = [sid]
		a.refresh_passive()
		var g_delta := XTianqiMoney.income_bonus([a], s) - g0
		var d_delta := XTianqiDrop.party_bonus(s, [a]) - d0
		var e_delta := (a.sparam(9) - e0) * 100.0
		_check("技能书结算_I%d_S%d" % [iid, sid], roundi(g_delta) == want_pct, g_delta)

		var rec := XDB.rec("Items", iid)
		var skin_txt := _card_text(XSkinItemPage.card_data(rec, false))
		var want_str := "精魂掉落率 +%d%%" % want_pct
		_check("技能书正检_skin_I%d" % iid,
			skin_txt.contains(want_str) and not skin_txt.contains("精魂获取") and not skin_txt.contains("资源获取") and not skin_txt.contains("精魂掉落 +"),
			skin_txt)
		if iid == 783:
			_check("783暴爽加_三项实际效果各写一行",
				roundi(g_delta) == 10 and roundi(d_delta) == 10 and roundi(e_delta) == 10
				and skin_txt.contains("精魂掉落率 +10%")
				and skin_txt.contains("物品掉落率 +10%")
				and skin_txt.contains("经验获取率 +10%"),
				[g_delta, d_delta, e_delta, skin_txt])
		if iid in [783, 792, 803, 1264, 2293, 2294, 3219]:
			var hc_txt := _help_text(XHelpCard.content(rec, "item"))
			_check("技能书旧说明卡_I%d" % iid,
				hc_txt.contains(want_str) and not hc_txt.contains("+60%") and not hc_txt.contains("+30%") and not hc_txt.contains("+14%") and not hc_txt.contains("精魂+10%"),
				hc_txt)

	# 3 颗加精魂的宝珠顺带复核
	for oid in GOLD_ORBS:
		var rec := XDB.rec("Items", oid)
		var skin_txt := _card_text(XSkinItemPage.card_data(rec, false))
		_check("宝珠正检_I%d" % oid, skin_txt.contains("精魂掉落率") and not skin_txt.contains("精魂获取"), skin_txt)

	# 反向检查：全库 Items（含秘籍表虚拟道具）凡是没加精魂的，不许出现「精魂掉落率」或「精魂获取」
	var itbl: Array = XDB.table("Items")
	var checked_ids := []
	for i in range(1, itbl.size()):
		if itbl[i] is Dictionary and str(itbl[i].get("name", "")) != "":
			checked_ids.append(i)
	for sk_row in XTianqiSecrets.data().get("skills", {}).values():
		if sk_row is Dictionary and int(sk_row.get("item", 0)) > 0:
			var vid := int(sk_row.item)
			if not checked_ids.has(vid):
				checked_ids.append(vid)

	var rev_fail := []
	for iid in checked_ids:
		if gold_book_ids.has(iid) or GOLD_ORBS.has(iid):
			continue
		var rec := XDB.rec("Items", iid)
		if rec.is_empty():
			continue
		# 确认学到的角色技能确实不加精魂（508 宠物技能、1718 号卷扣钱除外）
		var sids := []
		for ef in rec.get("effects", []):
			if int(ef.get("code", 0)) == 43 and int(ef.get("dataId", 0)) > 0:
				sids.append(int(ef.dataId))
		for csid in (XTianqiSecrets._ce_item_info.get(iid, {}) as Dictionary).get("skills", []):
			if not sids.has(int(csid)):
				sids.append(int(csid))
		for sid in sids:
			if iid == 508:
				continue
			a.skill_ids = [int(sid)]
			a.refresh_passive()
			if XTianqiMoney.income_bonus([a], s) > 1e-6:
				rev_fail.append(["unexpected_gold_item", iid, sid, XTianqiMoney.income_bonus([a], s)])
		var skin_txt := _card_text(XSkinItemPage.card_data(rec, false))
		if skin_txt.contains("精魂掉落率") or skin_txt.contains("精魂获取"):
			rev_fail.append(["bad_text_skin", iid, str(rec.get("name", "")), skin_txt])
		if not sids.is_empty():
			var hc_txt := _help_text(XHelpCard.content(rec, "item"))
			if hc_txt.contains("精魂掉落率") or hc_txt.contains("精魂获取"):
				rev_fail.append(["bad_text_hc", iid, str(rec.get("name", "")), hc_txt])
	_check("道具与技能书反检_零加成不许写精魂掉落率", rev_fail.is_empty(), rev_fail)


func _check_west_unchanged() -> void:
	var ws := XState.new_game(2, 1, [8, 9])
	XState.current = ws
	XTextFix.sync_mode()
	_check("老档_783保持原版说明", str(XDB.rec("Items", 783).note).contains("学习后掉宝、精魂、经验+60%"), XDB.rec("Items", 783).note)
	_check("老档_792保持原版说明", str(XDB.rec("Items", 792).note).contains("学习后掉宝、精魂+30%"), XDB.rec("Items", 792).note)
	_check("老档_803保持原版说明", str(XDB.rec("Items", 803).note).contains("物品掉落+7%，精魂掉落率+14%"), XDB.rec("Items", 803).note)
	_check("老档_1264保持原版说明", str(XDB.rec("Items", 1264).note).contains("掉宝+5%，精魂+10%"), XDB.rec("Items", 1264).note)
	_check("老档_2753技能保持原版", str(XDB.rec("Skills", 2753).note).contains("精魂掉落率+100%"), XDB.rec("Skills", 2753).note)
	_check("老档_2293保持原版", str(XDB.rec("Items", 2293).note).contains("使用后学会被动技能"), XDB.rec("Items", 2293).note)
	_check("老档_4374装备保持原版", str(XDB.rec("Armors", 4374).note).contains("物品掉落率提高15%，精魂掉落率提高15%"), XDB.rec("Armors", 4374).note)
