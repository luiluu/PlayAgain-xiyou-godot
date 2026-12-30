extends Node
## 天启篇大厅 NPC 清理（XTianqiHall，T079／D138）：
## 一、删的 20 件、合并及迁作入口的 12 件在天启篇都不出，宿主照常出；西游档、回退开关关掉都回原样；
## 二、七印祭坛入口 EV048：没有一印揭开时不出（天顶剑提示作废），揭开后出；
## 三、治愈辅 5978 全工程只有 EV057 一处学习入口，天启篇 EV057 不出；五只猫（110～114）数据不动；
## 四、合并选单：治疗（免费冷却、付费扣钱）、卡勒斯的赠礼领后留档、名单挪到改版向导、讨债人并进赌桌、招募／商店分组／传送的宿主不接；
## 五、真地图（XMapScene）里跑宿主选单，功能照旧；
## 六、塔门 EV036 进 20 层不再拦路（T988）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const CATS := [110, 111, 112, 113, 114]
var results: Array = []


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	var kit = Kit.new("xiyou_tianqi_hall")   # 存档、配置都写测试目录，不碰本机设置
	XConfig.whisper_mark("rift1")   # 大厅漩涡过场（EV76）、二阶段过场当作播过：不占住大厅，退出时也不挂在色调等待上
	XConfig.whisper_mark("rift2")
	XConfig.whisper_mark("rift3")   # 漩涡三阶段过场（XRift，Map4 EV205：rift2 看过后下一次进大厅就播）同样占住大厅，一并记成看过
	XConfig.whisper_mark("rift4")   # 漩涡四阶段过场（XRift，Map4 EV208：rift3 看过后下一次进大厅就播，T708）同样占住大厅，一并记成看过
	_lists()
	_hidden()
	_rooms_clean()
	_altar()
	_healing_skill()
	await _hall_text()
	await _live(kit)
	await _floor20()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _plain_state() -> XState:
	var s := XState.new_game_blank()
	s.set_variable(20, 3)
	XState.current = s
	return s


func _ev(map_id: int, event_id: int) -> Dictionary:
	for ev in XDB.map(map_id).get("events", []):
		if ev != null and int(ev.id) == event_id:
			return ev
	return {}


## 真地图数据里的事件，按当前状态选页
func _page_of(map_id: int, event_id: int) -> int:
	var ev := _ev(map_id, event_id)
	if ev.is_empty():
		return -2
	var e := MVEvent.new()
	e.map_id = map_id
	e.event_id = event_id
	e.data = ev
	var p := e._find_page()
	e.free()
	return p


## 一、D138 与 D554／T969：宿主不在删并名单里
func _lists() -> void:
	_check("deleted_21", XTianqiHall.DELETED.size() == 21, XTianqiHall.DELETED)
	_check("merged_12", XTianqiHall.MERGED.size() + [XTianqiHall.ALTAR_EVENT].size() == 12 and not XTianqiHall.MERGED.has(XTianqiHall.ALTAR_EVENT), XTianqiHall.MERGED.keys())  # 48 并 73 改为祭坛入口专门处理
	_check("no_overlap", XTianqiHall.DELETED.all(func(id): return not XTianqiHall.MERGED.has(id)))
	var hosts := XTianqiHall.MERGED.values()
	_check("hosts_not_removed", hosts.all(func(id): return not XTianqiHall.DELETED.has(int(id)) and not XTianqiHall.MERGED.has(int(id))), hosts)
	_check("labels_cover_menu_sources", XTianqiHall.MERGED.keys().all(func(src): return not XTianqiHall.HOSTS.has(int(XTianqiHall.MERGED[src])) or XTianqiHall.LABELS.has(src)))
	_check("t071_events_untouched", [70, 78, 79, 80, 81, 1, 7].all(func(id): return not XTianqiHall.DELETED.has(id) and not XTianqiHall.MERGED.has(id)))
	var text := JSON.stringify([XTianqiHall.HOSTS, XTianqiHall.LABELS, XTianqiHall.ROSTER_LABELS, XTianqiHall.GIVEN_LINE])
	_check("menu_text_no_xiyou", not text.contains("西游") and not text.contains("天道") and not text.contains("教派"), text)


func _hidden() -> void:
	Kit.new_game("jiusi")
	var gone := (XTianqiHall.DELETED + XTianqiHall.MERGED.keys()).filter(func(id): return _ev(4, int(id)).size() > 0 and _page_of(4, int(id)) != -1)
	_check("tq_removed_have_no_page", gone.is_empty(), gone)
	var hosts_shown := [1, 6, 17, 60, 71, 73, 54, 27].filter(func(id): return _page_of(4, id) < 0)
	_check("tq_hosts_shown", hosts_shown.is_empty(), hosts_shown)
	_check("tq_hides_only_hall", not XTianqiHall.hides(5, 41) and not XTianqiHall.hides(4, 70) and not XTianqiHall.hides(4, 62))
	# 西游档：清理一件都不作数
	_plain_state()
	_check("plain_hides_none", (XTianqiHall.DELETED + XTianqiHall.MERGED.keys()).all(func(id): return not XTianqiHall.hides(4, int(id))))
	_check("plain_ev041_shown", _page_of(4, 41) >= 0 and _page_of(4, 47) >= 0 and _page_of(4, 57) >= 0 and _page_of(4, 5) >= 0, [_page_of(4, 41), _page_of(4, 47), _page_of(4, 57)])
	# 回退开关
	Kit.new_game("jiusi")
	XTianqiHall.ENABLED = false
	_check("switch_off_hides_none", (XTianqiHall.DELETED + XTianqiHall.MERGED.keys()).all(func(id): return not XTianqiHall.hides(4, int(id))))
	_check("switch_off_ev041_shown", _page_of(4, 41) >= 0 and _page_of(4, 47) >= 0 and _page_of(4, 57) >= 0)
	XTianqiHall.ENABLED = true
	# 招募：15、19 原版最后一页就是无条件空页，两边都从不出现（清单误记成「实际招募」）
	for id in [15, 19]:
		var pages: Array = _ev(4, id).pages
		var last: Dictionary = pages[pages.size() - 1]
		var c: Dictionary = last.conditions
		_check("recruit_%d_dead_in_original" % id, not (c.switch1Valid or c.switch2Valid or c.variableValid or c.selfSwitchValid or c.itemValid or c.actorValid) \
			and (last.list as Array).all(func(x): return int(x.code) == 0))


func _rooms_clean() -> void:
	var s := Kit.new_game("jiusi")
	var hidden_bad := []
	for mid in XTianqiHall.ROOM_DELETED:
		for eid in XTianqiHall.ROOM_DELETED[mid]:
			if not XTianqiHall.hides(int(mid), int(eid)) or _page_of(int(mid), int(eid)) != -1:
				hidden_bad.append([mid, eid])
	_check("t969_room_deleted_hidden", hidden_bad.is_empty(), hidden_bad)
	_check("t969_ev63_hidden", XTianqiHall.hides(4, 63) and _page_of(4, 63) == -1)
	# 保留事件（含不封门与核心 NPC）
	var kept := {18: [1, 2, 6, 10], 132: [1, 2, 6, 7, 12, 15], 149: [1, 2], 195: [6, 7, 8, 13, 14, 16, 17, 18, 19, 20], 204: [1, 2]}
	var kept_bad := []
	for mid in kept:
		for eid in kept[mid]:
			if XTianqiHall.hides(int(mid), int(eid)):
				kept_bad.append([mid, eid])
	_check("t969_kept_not_hidden", kept_bad.is_empty(), kept_bad)
	# 阿卡拉道具店追加 188 魂灯、1990 填孔器配方，炼狱起追加 3044 封卷；技能书店不追加，不重复追加
	var akara_items := [[0, 1, 0, 0, false], [0, 2, 0, 0]]
	var akara_books := [[0, 1839, 0, 0, false], [0, 15, 0, 0]]
	var got_items := XTianqiHall.shop_goods(s, 4, 6, akara_items)
	_check("t969_akara_soul_lamp", got_items.any(func(g): return int(g[0]) == 0 and int(g[1]) == 188), got_items)
	_check("t969_akara_fill_recipe", got_items.any(func(g): return int(g[0]) == 0 and int(g[1]) == 1990), got_items)
	_check("t969_akara_no_forget_jiusi", not got_items.any(func(g): return int(g[0]) == 0 and int(g[1]) == 3044), got_items)
	var s_ly := Kit.new_game("lianyu")
	var got_ly := XTianqiHall.shop_goods(s_ly, 4, 6, akara_items)
	_check("t969_akara_forget_lianyu", got_ly.any(func(g): return int(g[0]) == 0 and int(g[1]) == 3044), got_ly)
	XState.current = s
	_check("t969_akara_no_dup", XTianqiHall.shop_goods(s, 4, 6, got_items).size() == got_items.size())
	_check("t969_akara_books_untouched", XTianqiHall.shop_goods(s, 4, 6, akara_books) == akara_books)
	# 回退开关
	XTianqiHall.ENABLED = false
	_check("t969_rollback_rooms", not XTianqiHall.hides(132, 14) and not XTianqiHall.hides(4, 63) and XTianqiHall.shop_goods(s, 4, 6, akara_items) == akara_items)
	XTianqiHall.ENABLED = true
	# 西游档零变动
	var plain := _plain_state()
	var plain_bad := []
	for mid in XTianqiHall.ROOM_DELETED:
		for eid in XTianqiHall.ROOM_DELETED[mid]:
			if XTianqiHall.hides(int(mid), int(eid)):
				plain_bad.append([mid, eid])
	_check("t969_plain_untouched", plain_bad.is_empty() and not XTianqiHall.hides(4, 63) and XTianqiHall.shop_goods(plain, 4, 6, akara_items) == akara_items, plain_bad)


func _altar() -> void:
	var s := Kit.new_game("jiusi")
	_check("altar_locked_hidden", not XTianqiQiyin.intercepts(s, 4, 48) and XTianqiHall.hides(4, 48) and _page_of(4, 48) == -1)
	s.set_variable(20, 32)   # 打过 31 层：白、红两印揭开
	_check("altar_open_shown", XTianqiQiyin.intercepts(s, 4, 48) and not XTianqiHall.hides(4, 48) and _page_of(4, 48) >= 0)
	_plain_state()
	_check("altar_plain_shown", not XTianqiHall.hides(4, 48) and _page_of(4, 48) >= 0)


## 三、治愈辅：扫全部地图与公共事件，学 5978 的只有大厅 EV057
func _healing_skill() -> void:
	var where := []
	for f in DirAccess.get_files_at(XDB.BASE + "maps"):
		if not f.begins_with("Map") or not f.ends_with(".json"):
			continue
		var mid := int(f.substr(3, 3))
		for ev in XDB.map(mid).get("events", []):
			if ev == null:
				continue
			for p in ev.pages:
				if _teaches(p.list, 5978):
					where.append("%d:%d" % [mid, int(ev.id)])
					break
	for ce in XDB.table("CommonEvents"):
		if ce is Dictionary and _teaches(ce.get("list", []), 5978):
			where.append("ce:%d" % int(ce.id))
	_check("heal_skill_only_ev057", where == ["4:57"], where)
	Kit.new_game("jiusi")
	_check("heal_skill_entry_gone_tq", _page_of(4, 57) == -1)
	_plain_state()
	_check("heal_skill_entry_plain", _page_of(4, 57) >= 0)
	# 五只猫：数据还在，EV057 原数据照旧送这五只（没改 generated）
	_check("cats_data_kept", CATS.all(func(id): return str(XDB.rec("Actors", id).get("name", "")) != ""), CATS.map(func(id): return XDB.rec("Actors", id).get("name", "")))
	var adds := []
	for c in _ev(4, 57).pages[0].list:
		if int(c.code) == 129 and int(c.parameters[1]) == 0:
			adds.append(int(c.parameters[0]))
	_check("ev057_data_unchanged", CATS.all(func(id): return adds.has(id)), adds)


func _teaches(list: Array, skill: int) -> bool:
	for c in list:
		if int(c.code) == 318 and int(c.parameters[2]) == 0 and int(c.parameters[3]) == skill:
			return true
		if (int(c.code) == 355 or int(c.code) == 655) and str(c.parameters[0]).contains("learnSkill(%d)" % skill):
			return true
	return false


func _labels(map: XMapScene, s: XState, id: int) -> Array:
	return XTianqiHall.menu(map, s, id).map(func(o): return str(o[0]))


func _event(map: XMapScene, id: int) -> MVEvent:
	for e in map.events:
		if e.event_id == id:
			return e
	return null


## 六、T988／D566：塔门进 20 层跟别的层一样直接传进去；西游档数据不变
func _floor20() -> void:
	_plain_state()
	var plain := JSON.stringify(_ev(4, 36))
	var raw: Dictionary = XDB.load_json("maps/Map004.json").events[36]
	XTextFix.patch_map(4, {"events": range(36).map(func(_i): return null) + [raw]})
	_check("floor20_plain_untouched", plain == JSON.stringify(raw) and plain.contains("天才灵魂") and plain.contains("453"))
	for start in [[19, 47], [20, 116], [21, 117]]:
		for page in 2:
			var s := Kit.new_game("jiusi")
			s.map_id = 4
			s.x = 14
			s.y = 25
			s.set_variable(20, int(start[0]))
			if page == 1:
				s.self_switches["4,36,A"] = true
			var map := XMapScene.new()
			add_child(map)
			for _f in 300:
				await get_tree().process_frame
				if map.player != null and map.map_id == 4 and not map.busy:
					break
			var id := "%d_%d" % [int(start[0]), page]
			_check("floor%s_page" % id, _page_of(4, 36) == page, _page_of(4, 36))
			XMessageBox.auto_answers = [0]
			XMessageBox.transcript.clear()
			await map.run_event(_event(map, 36))
			for _f in 300:
				if map.map_id == int(start[1]) and not map.busy:
					break
				await get_tree().process_frame
			_check("floor%s_arrive" % id, map.map_id == int(start[1]) and s.map_id == int(start[1]), [map.map_id, s.map_id])
			_check("floor%s_quiet" % id, not "\n".join(XMessageBox.transcript).contains("天才灵魂") and not s.switches.get(686, false), XMessageBox.transcript)
			map.queue_free()
			await get_tree().process_frame
	var list_text := JSON.stringify(_ev(4, 36))
	_check("floor20_no_fight", not list_text.contains("天才灵魂") and not list_text.contains("453"))
	XTianqiHall.FLOOR20_FREE = false
	XDB._tables.erase("map:4")
	_check("floor20_switch_off", JSON.stringify(_ev(4, 36)) == plain)
	XTianqiHall.FLOOR20_FREE = true
	XDB._tables.erase("map:4")


## 四、五：真地图
func _live(kit) -> void:
	var s := Kit.new_game("jiusi")
	s.map_id = 4
	s.x = 14
	s.y = 25
	var map := XMapScene.new()
	add_child(map)
	for _f in 300:
		await get_tree().process_frame
		if map.player != null and map.map_id == 4 and not map.busy:
			break
	_check("live_in_hall", map.map_id == 4 and not map.busy, [map.map_id, map.busy])
	# 选单内容
	var l6 := _labels(map, s, 6)
	_check("menu6_heals", l6 == ["买东西／治疗", "限时免费治疗", "付费治疗", "离开"], l6)
	_check("guide_not_merge_host", _labels(map, s, 1).is_empty())
	var l71 := _labels(map, s, 71)
	_check("menu71_roster_speed", l71.has("强者名单") and l71.has("超强者名单") and l71.has("调节移动速度"), l71)
	_check("menu73_tip", _labels(map, s, 73).has("商人交易提示") and not _labels(map, s, 73).has("符文图鉴"), _labels(map, s, 73))
	_check("menu17_repair", _labels(map, s, 17).has("修复形象"), _labels(map, s, 17))
	_check("menu8_cleanup", _labels(map, s, 8).has("整理存档"), _labels(map, s, 8))
	_check("menu60_no_debt", _labels(map, s, 60).is_empty(), _labels(map, s, 60))   # 没欠债：讨债人不成立，赌桌照原样
	s.set_variable(206, -3000)
	_check("menu60_debt", _labels(map, s, 60) == ["赌局", "欠债限制与福利", "离开"], _labels(map, s, 60))
	s.set_variable(206, 0)
	# 招募、商店分组、传送：宿主不接；源本来就下架
	_check("no_menu_recruit_shop_door", XTianqiHall.menu(map, s, 15).is_empty() and XTianqiHall.menu(map, s, 54).is_empty() and XTianqiHall.menu(map, s, 27).is_empty())
	_check("o410_still_hides_65_66", XTianqiTrim.hides(4, 65) and XTianqiTrim.hides(4, 66) and XTianqiHall.source_page(map, 65).is_empty() and XTianqiHall.source_page(map, 66).is_empty())
	_check("shop54_still_xiandao", XTianqiTrim.shop_goods(s, 4, 54, [[2, XTianqiTrim.DIVINE_PAGE_FIRST, 0, 0]]).any(func(g): return int(g[1]) == int(XTianqiTrim.XIANDAO[1])))
	_check("intercepts_hosts", XTianqiHall.intercepts(map, s, 4, 6) and XTianqiHall.intercepts(map, s, 4, 101) and not XTianqiHall.intercepts(map, s, 4, 1) and not XTianqiHall.intercepts(map, s, 4, 62) and not XTianqiHall.intercepts(map, s, 5, 6))
	# 付费治疗：扣 1000 金、回满
	var a := s.actor(s.party[0])
	a.hp = 1.0
	s.gold = 5000
	XMessageBox.auto_answers = [2, 0]
	await map.run_event(_event(map, 6))
	_check("paid_heal_cost", s.gold == 4000, s.gold)
	_check("paid_heal_full", is_equal_approx(a.hp, a.mhp), [a.hp, a.mhp])
	# 限时免费治疗：回满并记下时间；马上再来不回
	a.hp = 1.0
	XMessageBox.auto_answers = [1, 0]
	await map.run_event(_event(map, 5 + 1))
	_check("free_heal_full", is_equal_approx(a.hp, a.mhp) and s.variable(163) > -600, [a.hp, s.variable(163)])
	a.hp = 1.0
	XMessageBox.auto_answers = [1, 0]
	await map.run_event(_event(map, 6))
	_check("free_heal_cooldown", is_equal_approx(a.hp, 1.0), a.hp)
	_check("free_heal_gold_untouched", s.gold == 4000, s.gold)
	# 宿主自己那一项：阿卡拉原页照跑（离开）
	XMessageBox.auto_answers = [0, 3]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 6))
	_check("host_own_page", XMessageBox.transcript.has("选择：离开") and XMessageBox.transcript.has("选择：买东西／治疗"), XMessageBox.transcript)
	# 奥尔夫尼只留下登塔指路、等级规则与徽章问询。
	var before_guide := _welfare_inventory(s)
	XMessageBox.auto_answers = [1]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 1))
	var guide := "\n".join(XMessageBox.transcript)
	_check("guide_rules_only", guide.contains("沿红毯向北") and guide.contains("10级") and not guide.contains("捕诱器")
		and not guide.contains("更换称号") and not guide.contains("改名字") and before_guide == _welfare_inventory(s), guide)
	s.gain_item(113, 1)
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 1))
	_check("guide_story_switch", s.switch(44) and "\n".join(XMessageBox.transcript).contains("知识贤者"), XMessageBox.transcript.duplicate())
	# 派蒙 70：写清去蜜雪冰城，先不去不传送；牢妲 62：31 层起开放页
	s.set_switch(2481, true)
	s.set_variable(20, 31)
	map.refresh_events()
	XMessageBox.auto_answers = [1]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 70))
	var ev70_said := "\n".join(XMessageBox.transcript)
	_check("live_ev70_t133", ev70_said.contains("蜜雪冰城传送点") and ev70_said.contains("各种福利补给和兑换") and ev70_said.contains("选择：先不去") and not ev70_said.contains("宝宝巴士") and not ev70_said.contains("测试补给") and map.map_id == 4, XMessageBox.transcript.duplicate())
	# 大工匠 7、镜子 21、牢妲 62
	XMessageBox.auto_answers = [3]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 7))
	var ev7_said := "\n".join(XMessageBox.transcript)
	_check("live_ev7_t133", ev7_said.contains("重复刷怪觉得累的话") and ev7_said.contains("“L”或“G”") and ev7_said.contains("挂机按钮") and not ev7_said.contains("嘿嘿嘿"), XMessageBox.transcript.duplicate())
	XMessageBox.auto_answers = []
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 21))
	var ev21_said := "\n".join(XMessageBox.transcript)
	_check("live_ev21_t133", ev21_said.contains("镜面蒙着一层淡淡的灰雾") and ev21_said.contains("高塔里的影子") and not ev21_said.contains("迈达斯"), XMessageBox.transcript.duplicate())
	XMessageBox.auto_answers = [5]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 62))
	var ev62_said := "\n".join(XMessageBox.transcript)
	_check("live_ev62_t133", ev62_said.contains("想要再次挑战强大的守层者吗？"), XMessageBox.transcript.duplicate())
	s.set_switch(2481, false)
	s.set_variable(20, 1)
	map.refresh_events()
	# 改版向导 71、商店向导 73
	XMessageBox.auto_answers = [0, 0, 0, 1, 5]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 71))
	var ev71_said := "\n".join(XMessageBox.transcript)
	_check("live_ev71_t133", ev71_said.contains("再刷一把·天启篇") and ev71_said.contains("天启篇要点") and ev71_said.contains("选择：下一页") and ev71_said.contains("装备检索、批量抽奖、法宝喂养") and not ev71_said.contains("用丹") and not ev71_said.contains("战力评估") and not ev71_said.contains("KYO改版") and not ev71_said.contains("v0.62"), XMessageBox.transcript.duplicate())
	XMessageBox.auto_answers = [0, 1, 4]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 73))
	var ev73_said := "\n".join(XMessageBox.transcript)
	_check("live_ev73_t133", ev73_said.contains("天启篇主要货币") and ev73_said.contains("天平") and ev73_said.contains("神器栏的仙道模式") and not ev73_said.contains("神武与仙道模式") and not ev73_said.contains("天道币") and not ev73_said.contains("动保协会"), XMessageBox.transcript.duplicate())
	# 名单：改版向导说
	XMessageBox.auto_answers = [_labels(map, s, 71).find("强者名单")]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 71))
	var said := XMessageBox.transcript.duplicate()
	_check("roster_by_guide", said.any(func(t): return str(t).contains("强者名单（")) and not said.any(func(t): return str(t).contains("破阵")), said)
	# 移动速度（并进改版向导）：选「快」，说话人已统一成改版向导（transcript 剥去名框，名框由 _hall_text 锁定）
	XMessageBox.auto_answers = [_labels(map, s, 71).find("调节移动速度"), 1]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 71))
	_check("speed_menu_ran", XMessageBox.transcript.has("选择：快") and "\n".join(XMessageBox.transcript).contains("队伍在地图上的移动速度"), XMessageBox.transcript.duplicate())
	# 希禾 60 并进来的欠债源 50：跑完整欠债对话
	s.set_variable(206, -3000)
	XMessageBox.auto_answers = [_labels(map, s, 60).find("欠债限制与福利"), 1]
	XMessageBox.transcript.clear()
	await map.run_event(_event(map, 60))
	var ev50_said := "\n".join(XMessageBox.transcript)
	_check("live_ev50_speaker_he", ev50_said.contains("换作别人我早就不客气了") and not ev50_said.contains("喂给史莱姆"), XMessageBox.transcript.duplicate())
	s.set_variable(206, 0)
	s = await _welfare(map, s, kit)
	# 回退开关：宿主不弹选单
	XTianqiHall.ENABLED = false
	_check("switch_off_no_menu", XTianqiHall.menu(map, s, 6).is_empty() and not XTianqiHall.intercepts(map, s, 4, 6))
	XTianqiHall.ENABLED = true
	# 西游档：不接
	var plain := _plain_state()
	_check("plain_no_menu", XTianqiHall.menu(map, plain, 6).is_empty() and not XTianqiHall.intercepts(map, plain, 4, 1))
	XState.current = s
	XMessageBox.auto_answers = []
	map.queue_free()
	for _f in 60:   # 淡入淡出、提示条的计时器跑完再退，免得退出时报资源还在用（偶发）
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout


class _FakeLaodaHost extends RefCounted:
	var calls := []
	func show_text_with_choices(face: String, idx: int, lines: Array, options: Array, _cancel: int) -> int:
		calls.append({"face": face, "idx": idx, "lines": lines, "options": options})
		return options.size() - 1


func _welfare_inventory(s: XState) -> Array:
	return [s.gold, int(s.variable(206)), s.item_count(2530), s.item_count(2201), s.item_count(2294),
		s.item_count(1908), s.item_count(316), s.item_count(406)]


func _welfare(map: XMapScene, s: XState, kit) -> XState:
	var npc := _event(map, 101)
	_check("welfare_map_event", npc != null and npc.grid == Vector2i(17, 9)
		and npc.page.image.characterName == "SF_People2" and npc.page.image.characterIndex == 1)
	if npc == null:
		return s
	var tq_map := XDB.map(4)
	var plain := _plain_state()
	var plain_map := XDB.map(4)
	_check("welfare_absent_in_plain", plain_map.events.size() <= 101 or plain_map.events[101] == null)
	_check("welfare_plain_guide_original", plain_map.events[1].pages.size() == 4
		and JSON.stringify(plain_map.events[1]).contains("SaveActorName") and not plain.flags.has("tianqi"))
	XState.current = s
	_check("welfare_map_repatched", XDB.map(4).events[101] == tq_map.events[101])
	var before := _welfare_inventory(s)

	var book := s.item_count(2294)
	s.gain_item(2294, XState.item_max(2294) - book)
	var full := _welfare_inventory(s)
	_check("welfare_full_bag_no_receipt", XTianqiWelfare.claim(s, "xunbao_2") == XTianqiWelfare.BAG_FULL
		and _welfare_inventory(s) == full and not XTianqiWelfare.gift_rows(s)[1][2])
	s.gain_item(2294, book - s.item_count(2294))

	XMessageBox.auto_answers = [0, 0]
	XMessageBox.transcript.clear()
	await map.run_event(npc)
	var after_opening := _welfare_inventory(s)
	_check("welfare_opening_once", after_opening == [before[0] + 5000000, before[1] + 4500, before[2] + 20,
		before[3] + 26, before[4], before[5], before[6], before[7]], after_opening)
	_check("welfare_opening_noted", "\n".join(XMessageBox.transcript).contains("赠礼已交付"))
	_check("welfare_pending_first", XTianqiWelfare.gift_rows(s).map(func(row): return row[1]) == ["寻宝诀下篇", "开局补给〔已领〕"])
	XMessageBox.auto_answers = [0, 1]
	XMessageBox.transcript.clear()
	await map.run_event(npc)
	_check("welfare_opening_repeat", _welfare_inventory(s) == after_opening
		and "\n".join(XMessageBox.transcript).contains("这份赠礼已经交付"))

	XMessageBox.auto_answers = [0, 0]
	await map.run_event(npc)
	var after_book := _welfare_inventory(s)
	var expected := after_opening.duplicate()
	expected[4] += 1
	_check("welfare_book_once", after_book == expected)
	XMessageBox.auto_answers = [0, 1]
	await map.run_event(npc)
	_check("welfare_book_repeat", _welfare_inventory(s) == after_book)
	_check("welfare_sources_unmarked", [1, 9, 58].all(func(id): return not s.self_switch(4, id, "A")))
	# T968 × T966 交叉：方桌执事赠礼含宝珠时名字与品质色走新口径（兼测现有赠礼表与启封宝珠入包路径）
	var bad_gift_orbs := []
	for gkey in XTianqiWelfare.GIFTS:
		var gitems: Dictionary = XTianqiWelfare.GIFTS[gkey].get("items", {})
		for gid in gitems:
			if XOrbs.is_orb_item(int(gid)):
				var grec: Dictionary = XDB.rec("Items", int(gid))
				var gsp := XOrbs.spec_of(grec)
				var gcol := XQuality.list_color(grec)
				if not gsp.is_empty():
					if str(grec.get("name", "")).contains("宝珠·") or not gcol.is_equal_approx(XOrbs.tier_color(int(gsp.get("rank", 1)))):
						bad_gift_orbs.append([gkey, gid, grec.get("name", ""), gcol])
				elif not XOrbs.seal_of(grec).is_empty():
					if not str(grec.get("name", "")).begins_with("神秘珠·"):
						bad_gift_orbs.append([gkey, gid, grec.get("name", "")])
	s.gain_item(2951, 1)
	var orb_rec: Dictionary = XDB.rec("Items", 2951)
	var orb_col := XQuality.list_color(orb_rec)
	var orb_card := XSkinItemPage.card_data(orb_rec, false)
	var seal_rec: Dictionary = XDB.rec("Items", 3031)
	s.gain_item(2951, -1)
	_check("welfare_orb_gift_new_name_color", bad_gift_orbs.is_empty()
		and str(orb_rec.get("name", "")) == "斩铁" and not str(orb_rec.get("name", "")).contains("宝珠·")
		and XOrbs.plain_name(2951, s) == "斩铁（神耀）"
		and orb_col.is_equal_approx(XOrbs.tier_color(5))
		and XOrbs.orb_name_color(orb_rec, s).is_equal_approx(XOrbs.tier_color(5))
		and str(orb_card.title) == "斩铁" and (orb_card.title_color as Color).is_equal_approx(XOrbs.tier_color(5))
		and str(seal_rec.get("name", "")) == "神秘珠·原初",
		[bad_gift_orbs, orb_rec.get("name", ""), orb_col, orb_card.get("title", ""), seal_rec.get("name", "")])

	XMessageBox.auto_answers = [4, "远行者"]
	await map.run_event(npc)
	_check("welfare_name_changed", s.actor_name == "远行者")
	XMessageBox.auto_answers = [4, ""]
	await map.run_event(npc)
	_check("welfare_name_cancel", s.actor_name == "远行者")
	XMessageBox.auto_answers = [4, "  远行者 "]
	XMessageBox.transcript.clear()
	await map.run_event(npc)
	_check("welfare_name_spaces_only", s.actor_name == "远行者" and not "\n".join(XMessageBox.transcript).contains("名册已记下"), XMessageBox.transcript.duplicate())
	var titles := XDesignation.table()
	for id in range(71, 96):
		XDesignation.unlock(id)
		var idx := titles.find_custom(func(row): return int(row.id) == id)
		XMessageBox.auto_answers = [3, idx]
		await map.run_event(npc)
		_check("welfare_title_%d" % id, idx >= 0 and s.designation.get("name") == titles[idx].name)

	XMessageBox.auto_answers = [1]
	map.run_event(npc)
	await get_tree().process_frame
	var dialog := map.ui.get_node_or_null("RedeemDialog") as XRedeemDialog
	_check("welfare_redeem_opens", dialog != null and map.busy)
	if dialog != null:
		_check("welfare_redeem_pending", not dialog.submit().ok and not FileAccess.file_exists(XRedeemCode.local_path()))
		dialog.close_dialog()
	await get_tree().process_frame
	XMessageBox.auto_answers = [2]
	XMessageBox.transcript.clear()
	await map.run_event(npc)
	_check("welfare_no_formal_unlock", "\n".join(XMessageBox.transcript).contains("名册上暂无可补领的角色。"))

	var override := XTianqiPlaceholders.unlock_override.duplicate()
	var difficulty := str(s.flags.tianqi.difficulty)
	XTianqiPlaceholders.unlock_override[XTianqiReid.ACTOR] = true
	s.flags.tianqi.difficulty = "xunchang"
	XMessageBox.auto_answers = [2, 0]
	XMessageBox.transcript.clear()
	await map.run_event(npc)
	_check("welfare_actor_low_difficulty", "\n".join(XMessageBox.transcript).contains("此人须在九死及以上难度方能入队。"), XMessageBox.transcript.duplicate())
	s.flags.tianqi.difficulty = difficulty
	s.saved_actors.append(XTianqiReid.ACTOR)
	XMessageBox.auto_answers = [2, 0]
	XMessageBox.transcript.clear()
	await map.run_event(npc)
	_check("welfare_actor_held", "\n".join(XMessageBox.transcript).contains("此人已在你的队伍中。"), XMessageBox.transcript.duplicate())
	s.saved_actors.erase(XTianqiReid.ACTOR)
	XTianqiPlaceholders.unlock_override = override

	var loaded: XState = kit.roundtrip()
	_check("welfare_record_on_disk", loaded != null and kit.raw().flags.tianqi.welfare.claimed == {"opening_pack": true, "xunbao_2": true})
	if loaded == null:
		return s
	for i in 2:
		XMessageBox.auto_answers = [0, i]
		XMessageBox.transcript.clear()
		await map.run_event(npc)
		_check("welfare_loaded_repeat_%d" % i, _welfare_inventory(loaded) == after_book
			and "\n".join(XMessageBox.transcript).contains("这份赠礼已经交付"))
	Kit.new_game("jiusi")
	_check("welfare_new_save_unclaimed", XTianqiWelfare.gift_rows(XState.current).all(func(row): return not row[2]))
	XState.current = plain
	_check("welfare_plain_claim_blocked", XTianqiWelfare.claim(plain, "opening_pack") == ""
		and not plain.flags.has("tianqi") and XDB.map(4) == plain_map)
	XState.current = loaded
	return loaded


## 六、T133 大厅引导文案 + 合并菜单说话人统一（全页静态扫 + 牢妲脸图 + 回退 + 西游档不动）
func _hall_text() -> void:
	var s := Kit.new_game("jiusi")
	# 1. 小A T079 文字审 P3 落地
	_check("t079_p3_given", XTianqiHall.GIVEN_LINE == "给你，收好了。", XTianqiHall.GIVEN_LINE)
	# 2. 7 个改文案 NPC 全页跑 rewrite_message / rewrite_choices：零西游词
	var forbidden := ["神魔之塔", "天道币", "逆天币", "天道加持", "天道使者", "洪荒", "灭世", "天灾", "地狱", "混沌难度", "混沌鸿蒙", "鸿蒙", "求道者", "赌狗", "动保协会", "宝宝巴士", "捕捉网", "捕诱器", "迈达斯", "遗忘符", "战力评估"]
	var leak := []
	var ev73_faces := []
	var ev71_all := ""
	for eid in [1, 7, 21, 70, 71, 73]:
		var ev := _ev(4, eid)
		for p in ev.get("pages", []):
			var lst: Array = p.get("list", [])
			for i in lst.size():
				var cmd: Dictionary = lst[i]
				if int(cmd.code) == 101:
					var face := str(cmd.parameters[0])
					var idx := int(cmd.parameters[1])
					var lines := []
					var j := i + 1
					while j < lst.size() and int(lst[j].code) == 401:
						lines.append(str(lst[j].parameters[0]))
						j += 1
					var msg := {"face": face, "index": idx, "lines": lines}
					msg = XTianqiSect.rewrite_message(s, 4, eid, msg)
					msg = XTianqiHallText.rewrite_message(s, 4, eid, msg)
					if eid == 73 and i in [13, 15, 17, 19]:
						ev73_faces.append(int(msg.index))
					var joined := "\n".join(msg.lines)
					if eid == 71:
						ev71_all += joined + "\n"
					for bad in forbidden:
						if joined.contains(bad):
							leak.append([eid, i, bad, joined])
				elif int(cmd.code) == 102:
					var raw_choices: Array = cmd.parameters[0]
					var m2 := {"choices": raw_choices.duplicate()}
					m2 = XTianqiHallText.rewrite_choices(s, 4, eid, m2)
					if m2.choices.size() != raw_choices.size():
						leak.append([eid, "choice_size", i, raw_choices.size(), m2.choices.size()])
					var cj := "|".join(m2.choices)
					if eid == 71:
						ev71_all += cj + "\n"
					for bad in forbidden:
						if cj.contains(bad):
							leak.append([eid, "choice", i, bad, cj])
	_check("npcs_no_xiyou_leaks", leak.is_empty(), leak)
	var ev71_forbidden := ["Boss", "boss", "神武", "12.27", "×0.01", "境界", "大境界", "大圆满", "赌场", "移植", "真气", "闭关", "道法", "本命兵", "灵根", "兵仙", "神兵试炼", "丹药批量使用", "用丹", "已停用，不能招募", "胡桃、利姆露"]
	var ev71_leaks := ev71_forbidden.filter(func(b): return ev71_all.contains(b))
	_check("ev71_t139_no_residue", ev71_leaks.is_empty(), ev71_leaks)
	_check("ev71_t411_tq_disabled_list", ev71_all.contains("部分伙伴尚未开放") and ev71_all.contains("苍龙破晓、北凉柿子、胡桃则按各自定位正常开放") and not ev71_all.contains("已停用，不能招募"), "missing t411 tianqi EV071 rewrite")
	_check("ev71_t139_wording_locked", ev71_all.contains("助力位与后备均不计入") and ev71_all.contains("36层四骑士不吃霸体、改用各自阶段规则") and ev71_all.contains("阶段成长与突破奖励机制正随版本重制接入中") and ev71_all.contains("取消了旧版的超额行动增伤机制") and ev71_all.contains("成长与试炼") and ev71_all.contains("成长查看说明") and ev71_all.contains("超额行动与体系") and ev71_all.contains("神器装备与打造") and ev71_all.contains("抽奖与法宝喂养") and ev71_all.contains("成长机制怎么看") and ev71_all.contains("品质、检索与排序") and ev71_all.contains("开放与停用角色") and ev71_all.contains("丹药下架与法宝喂养"), "missing t139 wording")
	_check("ev73_fixed_face_index", ev73_faces == [6, 6, 6, 6], ev73_faces)
	_check("p2_p3_wording_locked", XTianqiHall.hides(4, 26) and ev71_all.contains("封卷") and ev71_all.contains("号卷不返还") and ev71_all.contains("每卷每个存档只掉一次") and ev71_all.contains("虚空、混沌、空间转换书只在\\c[4]炼狱、证道\\c[0]难度10层起首次击败守层者时掉落（每本每个存档只掉一次）") and ev71_all.contains("寻常、艰险、九死、炼狱、证道\\c[0]五种难度，具体数值以") and ev71_all.contains("（暂未开放）将一命通关") and ev71_all.contains("下一页|返回"), [ ev71_all.contains("封卷"), ev71_all.contains("（暂未开放）将一命通关")])
	# 3. 牢妲 face = naxida#0 + 新台词
	var fake := _FakeLaodaHost.new()
	await XTianqiTrim.run_laoda(fake, s)
	_check("laoda_face_and_copy", fake.calls.size() == 1 and str(fake.calls[0].face) == "naxida" and int(fake.calls[0].idx) == 0 and str(fake.calls[0].lines[0]).contains("想要再次挑战强大的守层者吗？"), fake.calls)
	# 4. 所有合并菜单源事件（101+401）说话人、头像统一到宿主，零旧说话人残留
	var old_speakers := ["<奇怪的老妪>", "<贪财的老妪>", "<小爱莉>", "<形象修复员>", "<大叔>", "<猫哥>", "<魂灯商人>", "<滑稽商人>", "<小盖盖>", "<天虎令>", "<讨债人>"]
	var bad_merged := []
	for src in XTianqiHallText.MERGED_SPEAKERS:
		var sp: Array = XTianqiHallText.MERGED_SPEAKERS[src]
		var ev := _ev(4, int(src))
		for p in ev.get("pages", []):
			var lst: Array = p.get("list", [])
			for i in lst.size():
				if int(lst[i].code) == 101:
					var lines := []
					var j := i + 1
					while j < lst.size() and int(lst[j].code) == 401:
						lines.append(str(lst[j].parameters[0]))
						j += 1
					var msg := {"face": str(lst[i].parameters[0]), "index": int(lst[i].parameters[1]), "lines": lines}
					msg = XTianqiHallText.rewrite_message(s, 4, int(src), msg)
					var joined := "\n".join(msg.lines)
					if str(msg.face) != str(sp[0]) or int(msg.index) != int(sp[1]) or not str(msg.lines[0]).contains("<%s>" % str(sp[2])):
						bad_merged.append([src, i, msg.face, msg.index, msg.lines[0]])
					for old in old_speakers:
						if joined.contains(old):
							bad_merged.append([src, "old", old, joined])
	_check("merged_speakers_unified", bad_merged.is_empty(), bad_merged)
	# 5. 二阶段异化追记（24 仓库管理员、50 希禾）
	var c24 := XTianqiHallText.corruption_after(s, 24)
	var c50 := XTianqiHallText.corruption_after(s, 50)
	_check("corruption_after_unified", c24.size() == 4 and c24[2] == "仓库管理员" and c24[0] == "People14" and c50.size() == 4 and c50[2] == "希禾" and c50[0] == "face1", [c24, c50])
	# 6. 回退开关 + 西游档原样
	var sample_msg := {"face": "face1", "index": 7, "lines": ["\\n<福利助手>宝宝巴士快乐大本营~"]}
	var sample_ch := {"choices": ["前往宝宝巴士", "不去！"]}
	XTianqiHallText.ENABLED = false
	_check("hall_text_rollback", XTianqiHallText.rewrite_message(s, 4, 70, sample_msg.duplicate(true)) == sample_msg and XTianqiHallText.rewrite_choices(s, 4, 70, sample_ch.duplicate(true)) == sample_ch and XTianqiHallText.corruption_after(s, 50).is_empty())
	XTianqiHallText.ENABLED = true
	var plain := _plain_state()
	_check("plain_text_untouched", XTianqiHallText.rewrite_message(plain, 4, 70, sample_msg.duplicate(true)) == sample_msg and XTianqiHallText.rewrite_choices(plain, 4, 70, sample_ch.duplicate(true)) == sample_ch and XTianqiHallText.corruption_after(plain, 24).is_empty())
	# T411／T708：核对西游档改版向导 EV071 停用名单实机原文（删苍龙破晓、徐凤年与利姆露，不走天启篇文案）
	XState.current = plain
	var plain_ev71_lines := []
	for p in _ev(4, 71).get("pages", []):
		for c in p.get("list", []):
			if int(c.code) == 401 and str(c.parameters[0]).contains("已停用，不能招募"):
				var pm := XTianqiHallText.rewrite_message(plain, 4, 71, {"face": "", "index": 0, "lines": [str(c.parameters[0])]})
				plain_ev71_lines.append("\n".join(pm.lines))
	var plain_ev71 := "\n".join(plain_ev71_lines)
	_check("plain_ev71_disabled_list", plain_ev71.contains("花橙、落芸、胡桃、初代萌王、赛维里昂圣剑、人形自动人偶已停用，不能招募") and not plain_ev71.contains("苍龙破晓") and not plain_ev71.contains("徐凤年") and not plain_ev71.contains("利姆露") and not plain_ev71.contains("天启篇候选池"), plain_ev71)
	# T969 大项四：人族首领去丹药空项与天道旧词、传送室错名与缺字、当铺教派残句、向导现位置指路（零蜜雪冰城）
	var ev54_labels := XTianqiSecrets.ev54_menu(s).map(func(o): return str(o[0]))
	var ev54_greeting := str(XTianqiSecrets.data().get("ev54_shop", {}).get("greeting", ""))
	_check("t969_ev54_clean", not ev54_labels.any(func(l): return l.contains("丹药")) and not ev54_greeting.contains("天道"), [ev54_labels, ev54_greeting])
	var m31_6 := XTianqiHallText.rewrite_message(s, 31, 6, {"face": "", "index": 0, "lines": ["\\n<大神机械实验室>"]})
	var m31_5 := XTianqiHallText.rewrite_message(s, 31, 5, {"face": "", "index": 0, "lines": ["缺少\\c[4]特级副本挑符文\\c[0]！"]})
	var m31_3 := XTianqiHallText.rewrite_message(s, 31, 3, {"face": "SF_People2", "index": 5, "lines": ["\\n<传送法师>当年这里是有一些\\c[4]魔法阵\\c[0]的"]})
	_check("t969_map31_fixed", m31_6.lines == ["\\n<副本工会>"] and str(m31_5.lines[0]).contains("特级副本挑战符文") and "\n".join(m31_3.lines).contains("哥布林王国"), [m31_6, m31_5, m31_3])
	var m204_1 := XTianqiHallText.rewrite_message(s, 204, 1, {"face": "Soldiers", "index": 4, "lines": ["\\n<当铺掌柜>如今天道扭曲，你能持有此币"]})
	_check("t969_map204_fixed", not "\n".join(m204_1.lines).contains("天道") and "\n".join(m204_1.lines).contains("肝帝积分"), m204_1)
	var ev73_all := ""
	for p in _ev(4, 73).get("pages", []):
		for c in p.get("list", []):
			if int(c.code) == 401:
				var rw := XTianqiHallText.rewrite_message(s, 4, 73, {"face": "People5_mvt", "index": 6, "lines": [str(c.parameters[0])]})
				ev73_all += "\n".join(rw.lines) + "\n"
	_check("t969_ev73_current_layout", not ev73_all.contains("蜜雪冰城") and ev73_all.contains("卡勒斯") and ev73_all.contains("中间商（进阶材料）") and ev73_all.contains("知识厅堂") and ev73_all.contains("水栽培与黑作坊") and ev73_all.contains("魔塔外围"), ev73_all)
	_check("t969_ev71_middleman_materials", ev71_all.contains("练型者雷枝\\c[0]，可在兑换大厅的中间商处用人道意志碎片兑换") and ev71_all.contains("苦寒晶壳\\c[0]，可在兑换大厅的中间商处用人道意志碎片兑换"), "missing middleman material guidance")
	_check("t969_room_text_plain_untouched", XTianqiHallText.rewrite_message(plain, 31, 6, {"face": "", "index": 0, "lines": ["\\n<大神机械实验室>"]}).lines == ["\\n<大神机械实验室>"]
		and XTianqiHallText.rewrite_message(plain, 204, 1, {"face": "", "index": 0, "lines": ["\\n<当铺掌柜>如今天道扭曲"]}).lines == ["\\n<当铺掌柜>如今天道扭曲"])
	XState.current = s

