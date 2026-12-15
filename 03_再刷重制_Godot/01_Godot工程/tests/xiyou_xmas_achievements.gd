extends Node
## 【小A·T804】圣诞活动 I 卡专项：九项成就（148～156）与四称号（61～64）。
## 覆盖：九项触发与奖励、1000 次、历史账去重、发奖幂等、满袜商店关后给精魂、全档称号、启封／空档隔离与成就计数不变。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit


func _ready() -> void:
	_run.call_deferred()


func _c(label: String, ok: bool, detail = null) -> void:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(600))


func _new() -> XState:
	var s := XState.new_game(3, 1, [8])
	XState.current = s
	return s


func _run() -> void:
	kit = Kit.new("xiyou_xmas_achievements")
	XSave.dir_override = "user://test_xiyou_xmas_ach"
	XConfig.path_override = ""
	XFest.ENABLED = false
	XMessageBox.auto = true
	XAchievement.time_override = "2026年12月24日 0:0:0"
	var popup_sound := str(XAchievementPopup.settings().get("Popup Sound", ""))
	XSound._cache[popup_sound] = null
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	XConfig.achievements().clear()
	XConfig.designations().clear()

	var s := _new()
	# 定义
	for key in XXmasAchievements.ROWS:
		var id := int(XXmas.ACHIEVEMENT_IDS[key])
		_c("def_" + key, XAchievement.def(id).get("name", "") == XXmasAchievements.ROWS[key].name, id)
	_c("titles_defined", XXmas.TITLES.size() == 4)
	_c("ids_listed_xiyou", XAchievement.ids().has(148) and XAchievement.ids().has(156))

	# 1 树下来客
	var w0 := XXmas.wine(s)
	_c("enter_tree", XXmasAchievements.on_enter_tree(s) and XAchievement.party_has(s, 148) and XXmas.wine(s) == w0 + XXmasAchievements.WINE_FEW)
	_c("enter_tree_once", not XXmasAchievements.on_enter_tree(s) and XXmas.wine(s) == w0 + XXmasAchievements.WINE_FEW)

	# 2 伐木工 1000 次
	for i in 999:
		XXmasAchievements.on_root_clear(s)
	_c("lumber_999", not XAchievement.party_has(s, 149) and XXmasAchievements.root_clears(s) == 999)
	var wl := XXmas.wine(s)
	XXmasAchievements.on_root_clear(s)
	_c("lumber_1000", XAchievement.party_has(s, 149) and XXmas.wine(s) == wl + XXmasAchievements.WINE_NORMAL)
	XXmasAchievements.on_root_clear(s)
	_c("lumber_1001_no_repay", XXmas.wine(s) == wl + XXmasAchievements.WINE_NORMAL)

	# 3 凛冬之主：仅第三档且天灾／洪荒
	_c("winter_lord_tier1", not XXmasAchievements.on_top_clear(s, 1, true))
	_c("winter_lord_normal", not XXmasAchievements.on_top_clear(s, 2, false))
	_c("winter_lord_ok", XXmasAchievements.on_top_clear(s, 2, true) and XDesignation.unlocked(62) and XAchievement.party_has(s, 150))

	# 4 驯鹿成群：合成用掉不影响
	for b in [8211, 8212, 8213]:
		XXmasAchievements.on_mount_obtained(s, b)
	_c("herd_3", not XAchievement.party_has(s, 151))
	var wm := XXmas.wine(s)
	XXmasAchievements.on_mount_obtained(s, 8214)
	_c("herd_4", XAchievement.party_has(s, 151) and XXmas.wine(s) == wm + XXmasAchievements.WINE_MANY)

	# 5 圣夜驭者
	_c("holy_rider", XXmasAchievements.on_holy_rider(s) and XDesignation.unlocked(63))

	# 6 满身红装：武器／防具分表比对，防具 4102 霸王腕不算礼物袋
	var armor5 := [{"kind": "armor", "base": 8201}, {"kind": "armor", "base": 8202}, {"kind": "armor", "base": 8203}, {"kind": "armor", "base": 8204}, {"kind": "armor", "base": 8205}]
	_c("all_red_no_weapon", not XXmasAchievements.check_all_red(s, armor5))
	_c("all_red_armor4102_no", not XXmasAchievements.check_all_red(s, armor5 + [{"kind": "armor", "base": 4102}]))
	_c("all_red_5", not XXmasAchievements.check_all_red(s, [{"kind": "weapon", "base": 4102}] + armor5.slice(0, 4)))
	_c("all_red_6", XXmasAchievements.check_all_red(s, [{"kind": "weapon", "base": 4102}] + armor5))

	# 7 熟客：12 件（含武器 4101／4102 与防具），kind 区分；清单外忽略
	_c("regular_unlisted", not XXmasAchievements.on_shop_gear_owned(s, "armor", 4102) and not XXmas.has_history(s, "shop_owned", "armor:4102"))
	var done := false
	for e in XXmas.SHOP_EQUIP_BASES:
		_c("regular_partial_" + str(e.base), not XAchievement.party_has(s, 154))
		done = XXmasAchievements.on_shop_gear_owned(s, str(e.kind), int(e.base))
	_c("regular_done", done and XDesignation.unlocked(64) and XAchievement.party_has(s, 154))

	# 奖励行在 evalText（成就页读它），不重复「奖励：」，满袜精魂整万格式
	for key in XXmasAchievements.ROWS:
		var d := XAchievement.def(int(XXmas.ACHIEVEMENT_IDS[key]))
		_c("evalText_" + key, str(d.evalText) != "" and not str(d.evalText).contains("奖励") and str(d.show) == "", d.evalText)
	_c("evalText_full", XAchievement.def(156).evalText == "热红酒 ×30（商店关闭后改为 10 万精魂）", XAchievement.def(156).evalText)

	# 8 守岁
	_c("vigil", XXmasAchievements.on_stocking_obtained(s) and XDesignation.unlocked(61))

	# 9 满袜：商店开着给热红酒；关后给精魂（新档）
	_c("full_2", not XXmasAchievements.check_full_stocking(s, 2))
	var wf := XXmas.wine(s)
	_c("full_in_shop", XXmasAchievements.check_full_stocking(s, 3) and XXmas.wine(s) == wf + XXmasAchievements.WINE_NORMAL)
	var s2 := _new()
	XXmas.TODAY_OVERRIDE = "2027-01-08"
	var g0 := s2.gold
	XConfig.achievements().erase("156")
	_c("full_after_shop", XXmasAchievements.check_full_stocking(s2, 3) and s2.gold == g0 + XXmasAchievements.SOUL_FULL_STOCKING and XXmas.wine(s2) == 0)
	XXmas.TODAY_OVERRIDE = "2026-12-24"

	# 发奖幂等：已付过奖但成就没记（模拟异常）→ 补记成就不重复发奖
	var s3 := _new()
	XXmas.record_history(s3, "ach_paid", "enter_tree")
	_c("retry_no_double", XXmasAchievements.on_enter_tree(s3) and XXmas.wine(s3) == 0 and XAchievement.party_has(s3, 148))

	# 存档往返后历史账仍有效
	var back := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_c("roundtrip_history", XXmas.has_history(back, "mounts", 8214) and XXmas.has_history(back, "ach_paid", "vigil"))

	# 称号：全档共享、纯展示
	_c("title_in_table", XDesignation.table().any(func(d): return int(d.id) == 61) and XDesignation.table().any(func(d): return int(d.id) == 64))
	XDesignation.apply_choice(s, XDesignation.table().map(func(d): return int(d.id)).find(61))
	_c("title_choose", s.designation.get("name", "") == "守岁人" and s.designation.get("color", "") == "#f4c95d")

	# 隔离：启封档
	var tq := Kit.new_game()
	XState.current = tq
	var before_ids := XAchievement.ids().size()
	_c("tq_ids_hidden", not XAchievement.ids().has(148) and not XAchievement.ids().has(156))
	var tq_dict_before := JSON.stringify(tq.to_dict())
	_c("tq_no_grant", not XXmasAchievements.on_enter_tree(tq) and not XXmasAchievements.on_stocking_obtained(tq))
	XAchievement.reward(150, tq)
	_c("tq_reward_blocked", not XAchievement.party_has(tq, 150) and JSON.stringify(tq.to_dict()) == tq_dict_before and XXmasAchievements.on_root_clear(tq) == 0)
	_c("tq_count_unchanged", XAchievement.count(tq)[1] == before_ids)
	# 已解锁称号对启封档仍展示（全档共享）
	_c("tq_title_shared", XDesignation.table().any(func(d): return int(d.id) == 61))
	# 空档
	XState.current = null
	_c("null_hidden", not XAchievement.ids().has(148) and not XXmasAchievements.grant(null, "vigil"))

	# 总开关关：成就定义整件消失
	XState.current = s
	XXmas.ENABLED = false
	_c("disabled_hides", not XAchievement.ids().has(148) and XXmasAchievements.title_rows().is_empty())
	XXmas.ENABLED = true
	_c("enabled_back", XAchievement.ids().has(148) and XAchievement.def(148).name == "树下来客")

	# count(s) 按实参档：当前档是西游档时查启封档分母不含圣诞成就，反之亦然
	XState.current = s
	var cnt_tq: Array = XAchievement.count(tq)
	_c("count_arg_tq", cnt_tq[1] == before_ids, cnt_tq)
	XState.current = tq
	_c("count_arg_xiyou", XAchievement.count(s)[1] == before_ids + 9, XAchievement.count(s))

	# 启封档活动期内看不到未解锁的圣诞称号
	XConfig.designations().clear()
	XState.current = tq
	_c("tq_titles_locked_hidden", XXmasAchievements.title_rows().is_empty())

	# 01-06 之后未解锁的称号不再列 ???，已解锁的照列
	XState.current = s
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	_c("titles_during_all4", XXmasAchievements.title_rows().size() == 4)
	XXmas.TODAY_OVERRIDE = "2027-01-08"
	_c("titles_ended_none", XXmasAchievements.title_rows().is_empty())
	XDesignation.unlock(63)
	_c("titles_ended_unlocked_only", XXmasAchievements.title_rows().size() == 1 and int(XXmasAchievements.title_rows()[0].id) == 63)
	XXmas.TODAY_OVERRIDE = "2026-12-24"

	XXmas.reset_clock_overrides()
	XAchievement.time_override = ""
	XConfig.achievements().clear()
	XConfig.designations().clear()
	XState.current = null
	kit.teardown()
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
