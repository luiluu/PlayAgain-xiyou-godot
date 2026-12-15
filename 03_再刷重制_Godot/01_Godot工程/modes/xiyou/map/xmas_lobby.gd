class_name XXmasLobby
extends Node2D
## 【小A·T797·未经审查】圣诞活动大厅叠加层、Map004 补丁与交互入口（D353～D374）。
## 依据：重制设定/圣诞活动_v0.6_整理稿.md、协作交接/核查报告/圣诞_接口审_小o.md（P1-2、P2-1、P2-5、第五节、第六节 B 行）。
##
## 设计要点：
## 1. 自动注册进 XXmasRecords（无须改动 xdb.gd）：
##    - 提供静态 xmas_register_lobby() 供 XXmasRecords 自动发现；
##    - 严格使用保留事件号 84～87（避让原版 1～77、庆典 78～81、洪荒碑 82、黑池 83、漩涡 201～210）；
##    - 站位全部位于方桌大厅西侧冰区空地，远离异化中心 (14,19) 6 格圈，且不改动任何原图块与原 BGM。
## 2. 按阶段显示与交互：
##    - 12-19 及以前 / 非西游档 / 关开关：零事件、零节点、Map004 一个字节不改；
##    - 12-20～12-23（PHASE_PRE_SANTA）：诡异圣诞树（84、87）＋树旁预告（86）；树可进树根／树顶（联调 D 卡 XXmasTrial）；
##    - 12-24～01-02（PHASE_SANTA）：诡异圣诞树（84、87）＋圣诞老人（85，首次见面礼＋平安夜红袜提醒＋圣诞商店＋坐骑合成）；
##    - 01-03～01-05（PHASE_GRACE）：枯萎残树（84、87，可合成灵影）＋圣诞老人（85，收尾期只开兑换与离开，不发见面礼，合成留在残树）；
##    - 01-06 起（PHASE_ENDED）：仅留枯萎残树（84、87，常驻合成圣冬雪夜灵影），圣诞老人离开。
## 3. 美术接口与占位：
##    - 贴图路径统一指向 res://content/xiyou/img/christmas/（正式美术到位后直接覆盖即可生效）；
##    - 贴图尚未到位时自动退回清晰的程序绘制占位（扭曲诡异圣诞树＋睁眼之星、枯萎残树、圣诞老人、结霜木牌与细雪粒子）。

## B 卡本地总开关（false＝大厅圣诞叠加层与事件整套回退关闭）
static var ENABLED := true

const MAP_ID := XXmas.LOBBY_MAP_ID
const TS := 48

## 站位（西侧冰蓝地块，T807 R1 在 T805 (216, 808) 基础上右移 2 格至 (312, 808)，使残树完全避开西墙绪绪 (4,15) 且交互与阻挡格留出 (5,15) 与 (4,16)／(5,16) 西门 EV29「塔外」通道，四阶段实心底图支撑率 ≥99%、远离异化中心 (14,19) 6 格圈）
const TREE_CELL := Vector2i(6, 15)      # XXmas.EV_TREE (84)：诡异圣诞树／枯萎残树主格
const TREE_CELL_R := Vector2i(7, 15)    # XXmas.EV_EXTRA_FIRST (87)：树身右格占位（双格底座，两侧均可交互）
const SANTA_CELL := Vector2i(8, 16)     # XXmas.EV_SANTA (85)：圣诞老人（12-24～01-05；树东侧空地，不压树冠与根部）
const NOTICE_CELL := Vector2i(7, 17)    # XXmas.EV_NOTICE (86)：树旁木牌预告（12-20～12-23；树东南侧空地）

## T805 四阶段大厅西侧冰区摆位（T807 R1 右移 2 格避开西墙 NPC）：两态共用树根像素锚点 (312, 808)
const TREE_ROOT_ANCHOR := Vector2(312.0, 808.0)
const TREE_ALIVE_TOPLEFT := Vector2(144.0, -4.0)     # lobby_eerie_tree.png（336×816）
const TREE_STUMP_TOPLEFT := Vector2(192.0, 621.0)    # lobby_eerie_tree_remnant.png（240×192）
## 树／残树绘制在角色层下方（z=-2：高于地表与四阶变身提层 -4，低于底层事件 -1 与 NPC／玩家 0），避免遮挡西墙原有 NPC 与通行玩家
const TREE_Z_INDEX := -2

const TREE_EV := XXmas.EV_TREE
const TREE_EV_R := XXmas.EV_EXTRA_FIRST
const SANTA_EV := XXmas.EV_SANTA
const NOTICE_EV := XXmas.EV_NOTICE

## 美术资源目录与文件名接口（T805 正式图已入库 content/xiyou/img/christmas/；测试置空走程序占位）
static var ART_DIR := "res://content/xiyou/img/christmas/"
const TREE_ALIVE_FILE := "lobby_eerie_tree.png"
const TREE_STUMP_FILE := "lobby_eerie_tree_remnant.png"
const SANTA_FILE := "$santa_walk.png"
const SANTA_CHAR_NAME := "$santa_walk"
const NOTICE_FILE := "lobby_notice.png"
const SNOW_FILE := "fx_snowflake.png"

## D 卡挑战入口类（动态发现，与 D 卡并行解耦；可由测试替换成替身类名）
static var TRIAL_CLASS := "XXmasTrial"
const TRIAL_ROOT_METHOD := "enter_root"
const TRIAL_TOP_METHOD := "enter_top"
const TRIAL_UNIFIED_METHOD := "enter"

const SNOW_COUNT := 28

var host: XMapScene
var _t := 0.0
var _phase := ""
var _tree_node: Node2D
var _santa_node: Node2D
var _notice_node: Node2D
var _fx_node: Node2D
var _tree_alive_tex: Texture2D
var _tree_stump_tex: Texture2D
var _santa_tex: Texture2D
var _notice_tex: Texture2D
var _snow_tex: Texture2D
var _flakes: Array = []  # {x, y, vx, vy, r, phase}


# ==== XXmasRecords 自动发现与地图补丁 ====

## 供 XXmasRecords._ensure_auto_lobby() 自动发现调用（幂等）
static func xmas_register_lobby() -> void:
	XXmasRecords.register_lobby_overlay("xmas_lobby", {
		"patch_map": Callable(XXmasLobby, "patch_map"),
		"keep_event": Callable(XXmasLobby, "keep_event"),
		"cache_extra": Callable(XXmasLobby, "cache_extra"),
	})


static func cache_extra() -> String:
	return "%d|%s" % [1 if ENABLED else 0, ART_DIR]


static func _make_event(id: int, ev_name: String, cell: Vector2i, tag: String, char_name := "", walk := false) -> Dictionary:
	var cond := {
		"actorId": 1, "actorValid": false, "itemId": 1, "itemValid": false,
		"selfSwitchCh": "A", "selfSwitchValid": false,
		"switch1Id": 1, "switch1Valid": false, "switch2Id": 1, "switch2Valid": false,
		"variableId": 1, "variableValid": false, "variableValue": 0,
	}
	var page := {
		"conditions": cond,
		"directionFix": not walk,
		"image": {"tileId": 0, "characterName": char_name, "direction": 2, "pattern": 1, "characterIndex": 0},
		"list": [
			{"code": 108, "indent": 0, "parameters": ["CodexXmas." + tag]},
			{"code": 0, "indent": 0, "parameters": []},
		],
		"moveFrequency": 3,
		"moveRoute": {"list": [{"code": 0, "parameters": []}], "repeat": true, "skippable": false, "wait": false},
		"moveSpeed": 3,
		"moveType": 0,
		"priorityType": 1,
		"stepAnime": false,
		"through": false,
		"trigger": 0,
		"walkAnime": walk,
	}
	return {"id": id, "name": ev_name, "note": "<CodexXmas>", "pages": [page], "x": cell.x, "y": cell.y}


## XDB.img_path("characters", name) 的圣诞行走图路由（仅西游档生效，天启篇返回 ""）
static func character_path(char_name: String) -> String:
	if not ENABLED or not XXmas.ENABLED or not XXmas.db_xiyou_allowed() or ART_DIR == "":
		return ""
	if char_name != SANTA_CHAR_NAME:
		return ""
	var p := ART_DIR + SANTA_FILE
	return p if ResourceLoader.exists(p) else ""


## 返回某活动阶段下应当存在于 Map004 的圣诞事件编号清单
static func phase_event_ids(ph: String) -> Array:
	if not ENABLED:
		return []
	match ph:
		XXmas.PHASE_PRE_SANTA:
			return [TREE_EV, TREE_EV_R, NOTICE_EV]
		XXmas.PHASE_SANTA, XXmas.PHASE_GRACE:
			return [TREE_EV, TREE_EV_R, SANTA_EV]
		XXmas.PHASE_ENDED:
			return [TREE_EV, TREE_EV_R]
	return []


## XDB.map(4) 经 XXmasRecords.patch_lobby_map 转发调用：仅向空闲保留槽 84～87 注入当期事件，不改原图块与 BGM
static func patch_map(map_id: int, data, ph: String) -> void:
	if not ENABLED or map_id != MAP_ID or not (data is Dictionary):
		return
	var active_ids := phase_event_ids(ph)
	if active_ids.is_empty():
		return
	var events: Array = data.get("events", [])
	for ev_id in active_ids:
		if not XXmasRecords.lobby_event_slot_free(events, int(ev_id)):
			return
	var max_id := 0
	for ev_id in active_ids:
		max_id = maxi(max_id, int(ev_id))
	while events.size() <= max_id:
		events.append(null)
	var tree_alive := ph == XXmas.PHASE_PRE_SANTA or ph == XXmas.PHASE_SANTA
	var tree_name := "诡异圣诞树" if tree_alive else "枯萎残树"
	events[TREE_EV] = _make_event(TREE_EV, tree_name, TREE_CELL, "tree")
	events[TREE_EV_R] = _make_event(TREE_EV_R, tree_name, TREE_CELL_R, "tree")
	if active_ids.has(SANTA_EV):
		var santa_has_sheet := character_path(SANTA_CHAR_NAME) != ""
		events[SANTA_EV] = _make_event(SANTA_EV, "圣诞老人", SANTA_CELL, "santa", SANTA_CHAR_NAME if santa_has_sheet else "", santa_has_sheet)
	if active_ids.has(NOTICE_EV):
		events[NOTICE_EV] = _make_event(NOTICE_EV, "树旁预告", NOTICE_CELL, "notice")


## map_scene 切片白名单查询（经 XXmasRecords.lobby_keep_event 转发）
static func keep_event(map_id: int, ev_id: int, s = null) -> bool:
	if not ENABLED or map_id != MAP_ID or not XXmas.is_lobby_event_id(ev_id):
		return false
	var ph := XXmas.phase(s) if s != null else XXmas.current_phase()
	return phase_event_ids(ph).has(ev_id)


## XMapScene.run_event 拦截入口：严格守西游档与大厅可见阶段，天启篇绝不命中
static func intercepts(s, map_id: int, ev_id: int) -> bool:
	if not ENABLED or map_id != MAP_ID or not XXmas.is_lobby_event_id(ev_id):
		return false
	if not XXmas.is_xiyou_save(s) or not XXmas.lobby_visible(s):
		return false
	return phase_event_ids(XXmas.phase(s)).has(ev_id)


# ==== D 卡挑战动态发现 ====

static func _trial_script() -> Variant:
	if TRIAL_CLASS == "":
		return null
	for c in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == TRIAL_CLASS:
			var scr = load(str(c.path))
			if scr == null:
				return null
			var on = scr.get("ENABLED")
			if on != null and not bool(on):
				return null
			var methods: Array = scr.get_script_method_list().map(func(m): return str(m.name))
			if methods.has(TRIAL_ROOT_METHOD) or methods.has(TRIAL_TOP_METHOD) or methods.has(TRIAL_UNIFIED_METHOD):
				return scr
			return null
	return null


static func trial_ready() -> bool:
	return _trial_script() != null


# ==== 对话与交互入口（玩家可见文字均为草稿，待小A 文字审） ====

static func _host_ok(map_host) -> bool:
	return map_host != null and is_instance_valid(map_host) and map_host.is_inside_tree()


static func say(map_host, lines: Array) -> void:
	for row in lines:
		if not _host_ok(map_host):
			return
		var speaker := str(row[0])
		var rows := str(row[1]).split("\n")
		var shown: Array = []
		for i in range(rows.size()):
			shown.append(("\\n<%s>%s" % [speaker, rows[i]]) if i == 0 and speaker != "" else rows[i])
		await map_host.show_message({"face": "", "index": 0, "background": 0, "position": 2, "lines": shown})


static func choose(map_host, options: Array, prompt_lines: Array = [], cancel_idx := -2) -> int:
	if not _host_ok(map_host) or options.is_empty():
		return -1
	var cancel := (options.size() - 1) if cancel_idx == -2 else cancel_idx
	return int(await map_host.show_message({
		"face": "", "index": 0, "background": 0, "position": 2,
		"lines": prompt_lines, "choices": options,
		"cancel": cancel, "default": 0,
		"choice_position": 2, "choice_background": 0,
	}))


## 事件总分派（由 XMapScene.run_event 拦截调用）
static func run_event(map_host, s, ev_id: int) -> void:
	if not _host_ok(map_host) or not XXmas.is_xiyou_save(s) or not XXmas.lobby_visible(s):
		return
	match ev_id:
		TREE_EV, TREE_EV_R:
			await _talk_tree(map_host, s)
		SANTA_EV:
			await _talk_santa(map_host, s)
		NOTICE_EV:
			await _talk_notice(map_host, s)


## 树旁木牌预告（12-20～12-23）
static func _talk_notice(map_host, s) -> void:
	if not XXmas.pre_santa(s):
		return
	await say(map_host, [
		["树旁木牌", "木牌上钉着一张结霜的字条：\n「12 月 24 日，有人会来收拾这棵树。留好手里的热红酒。」"],
	])


## 诡异圣诞树（12-20～01-02）与枯萎残树（01-03 起）
static func _talk_tree(map_host, s) -> void:
	if XXmas.tree_alive(s):
		# 首次接触诡异圣诞树：记档并触发「树下来客」成就事件
		if not bool(XXmas.flag(s, "tree_entered", false)):
			XXmas.set_flag(s, "tree_entered", true)
			XXmasShop.notify_achievement(s, "enter_tree", {"phase": XXmas.phase(s)})
		await say(map_host, [
			["诡异圣诞树", "比大厅还要高大的扭曲古树扎根在石砖之间。枝条间悬着冻住的人影与锈蚀的铜铃，树顶那颗星正缓缓睁开一只冷冽的眼睛。"],
		])
		while _host_ok(map_host):
			if not XXmas.trial_open(s):
				await say(map_host, [["诡异圣诞树", "寒气已经散去，古树正在枯萎。"]])
				return
			var pick := await choose(map_host, [
				"深入树根（活动副本 · 掉落热红酒）",
				"攀登树顶（特殊挑战 · 掉落坐骑）",
				"离开",
			])
			if pick == 0:
				await _enter_trial(map_host, s, "root")
				return
			elif pick == 1:
				await _enter_trial(map_host, s, "top")
				return
			else:
				return
		return
	if XXmas.stump_visible(s):
		await say(map_host, [
			["枯萎残树", "诡异圣诞树已经枯萎，只剩下一截覆霜的残桩，树心深处仍留着微弱的星夜余晖。"],
		])
		while _host_ok(map_host):
			if not XXmas.craft_open(s):
				return
			var pick := await choose(map_host, [
				"合成「圣冬雪夜灵影」（需雪橇＋麋鹿王）",
				"离开",
			])
			if pick == 0:
				await _craft_flow(map_host, s, "枯萎残树", false)
			else:
				return


static func _enter_trial(map_host, s, branch: String) -> void:
	if not XXmas.trial_open(s):
		await say(map_host, [["诡异圣诞树", "活动挑战已关闭。"]])
		return
	var scr = _trial_script()
	if scr == null:
		var label := "树根活动副本" if branch == "root" else "树顶特殊挑战"
		await say(map_host, [["诡异圣诞树", "%s正在布置中，敬请期待。" % label]])
		return
	var methods: Array = scr.get_script_method_list().map(func(m): return str(m.name))
	if branch == "root" and methods.has(TRIAL_ROOT_METHOD):
		await scr.call(TRIAL_ROOT_METHOD, map_host, s)
	elif branch == "top" and methods.has(TRIAL_TOP_METHOD):
		await scr.call(TRIAL_TOP_METHOD, map_host, s)
	elif methods.has(TRIAL_UNIFIED_METHOD):
		await scr.call(TRIAL_UNIFIED_METHOD, map_host, s, branch)


## 圣诞老人（12-24～01-05；收尾期 01-03～01-05 只留商店兑换和离开，不发见面礼，合成留在残树，R1 P3-2）
static func _talk_santa(map_host, s) -> void:
	if not XXmas.santa_arrived(s):
		return
	var santa_ev: MVEvent = null
	if map_host is XMapScene and map_host.player != null:
		for e in map_host.events:
			if is_instance_valid(e) and e.event_id == SANTA_EV:
				santa_ev = e
				santa_ev.turn_toward_character(map_host.player)
				break
	await _talk_santa_body(map_host, s)
	if is_instance_valid(santa_ev):
		santa_ev.set_direction(2)


static func _talk_santa_body(map_host, s) -> void:
	if XXmas.in_grace(s):
		await say(map_host, [
			["圣诞老人", "嚯嚯，那棵古树已经枯萎啦。我还在这儿多留几天，手里的热红酒抓紧来换掉吧！想合成坐骑的话，去旁边的枯萎残树就行。"],
		])
		await _santa_menu(map_host, s)
		return
	# PHASE_SANTA（12-24～01-02）：未领见面礼先打招呼＋平安夜提醒＋发见面礼
	if XXmas.welcome_gift_open(s) and not XXmasShop.welcome_gift_claimed(s):
		await say(map_host, [
			["圣诞老人", "嚯嚯嚯！终于赶到了。那棵诡异圣诞树偷吞了我的旧行囊，把好些宝贝都卷了进去！"],
			["圣诞老人", "先收下这点见面礼吧——拿热红酒来，我可以帮你把散落的好东西一件件换回来。"],
			["圣诞老人", "对了，别忘了！12 月 24 日 23:30 到 12 月 25 日 00:30 之间，只要开着游戏，回到地图就能收到我准备的「圣诞老人的红袜子」！"],
		])
		if not _host_ok(map_host):
			return
		await _run_welcome_gift(map_host, s)
		if not _host_ok(map_host):
			return
	else:
		await say(map_host, [
			["圣诞老人", "嚯嚯，又见面了！今天想换点什么，还是来合成坐骑？"],
		])
	await _santa_menu(map_host, s)


static func _run_welcome_gift(map_host, s) -> void:
	var res := XXmasShop.claim_welcome_gift(s, -1, true)
	if not bool(res.get("ok", false)) and str(res.get("why", "")) == "need_holly_choice":
		# 抽到冬青棘环：已锁定待领条目，必须四选一定死（不允许取消重掷）
		var hk := await _pick_holly_trait(map_host, "圣诞老人", false)
		if not _host_ok(map_host):
			return
		res = XXmasShop.claim_welcome_gift(s, hk, false)
	if not bool(res.get("ok", false)):
		return
	var item: Dictionary = res.get("item", {})
	var item_name := str(item.get("baseName", item.get("name", ""))).replace(XItemMarks.LOCK, "")
	var msg := "获得见面礼：热红酒 ×%d" % int(res.get("wine", 0))
	if item_name != "":
		msg += "、「%s」" % item_name
	map_host.toast(msg)


static func _santa_menu(map_host, s) -> void:
	while _host_ok(map_host):
		if not XXmas.santa_arrived(s):
			await say(map_host, [["圣诞老人", "时间不早了，我该赶回雪原啦，明年见！"]])
			return
		var opts: Array = []
		var acts: Array = []
		if XXmasShop.shop_open(s):
			opts.append("圣诞商店（热红酒：%d）" % XXmas.wine(s))
			acts.append("shop")
		if _craft_open_for_source(s, true):
			opts.append("合成「圣冬雪夜灵影」")
			acts.append("craft")
		if XXmas.welcome_gift_open(s):
			opts.append("平安夜红袜提醒")
			acts.append("remind")
		opts.append("离开")
		var pick := await choose(map_host, opts)
		if pick < 0 or pick >= acts.size():
			return
		match str(acts[pick]):
			"shop":
				await _shop_flow(map_host, s)
			"craft":
				# R2 P3-2：选中旧菜单项时重验老人处当天可合成（跨零点进入 01-03 收尾期或 01-06 即拒）
				if not _craft_open_for_source(s, true):
					await _say_santa_craft_closed(map_host, s)
					continue
				await _craft_flow(map_host, s, "圣诞老人", true)
			"remind":
				await say(map_host, [
					["圣诞老人", "12 月 24 日 23:30 到 12 月 25 日 00:30 之间只要开着游戏（在地图、战斗或菜单里都算），记下资格后回到地图空闲时就会收到「圣诞老人的红袜子」哦！"],
				])


## 返回 0～3 整数下标（T798／T801 口径，xmas-integ）；可取消时取消返回 -1
static func _pick_holly_trait(map_host, speaker: String, allow_cancel: bool) -> int:
	var opts: Array = []
	for c in XXmasShop.HOLLY_CHOICES:
		opts.append("%s（%s）" % [str(c.name), str(c.desc)])
	var cancel_idx := -1
	if allow_cancel:
		opts.append("取消")
		cancel_idx = opts.size() - 1
	var pick := await choose(map_host, opts, ["\\n<%s>为「冬青棘环」选定一条永久特效（选后定死）：" % speaker], cancel_idx)
	if pick < 0 or pick >= XXmasShop.HOLLY_CHOICES.size():
		return -1 if allow_cancel else 0
	return pick


static func _shop_flow(map_host, s) -> void:
	while _host_ok(map_host):
		if not XXmasShop.shop_open(s):
			await say(map_host, [["圣诞老人", "圣诞商店已经打烊了。"]])
			return
		var opts: Array = []
		for row in XXmasShop.SHOP_ITEMS:
			var rem := XXmasShop.left(s, str(row.key))
			var status := "已拥有" if rem <= 0 else "%d 热红酒" % int(row.price)
			opts.append("%s（%s）[%s]" % [str(row.name), str(row.slot), status])
		opts.append("返回")
		var pick := await choose(map_host, opts, ["\\n<圣诞老人>圣诞商店（当前热红酒：%d，每件限购 1）：" % XXmas.wine(s)])
		if pick < 0 or pick >= XXmasShop.SHOP_ITEMS.size():
			return
		var row: Dictionary = XXmasShop.SHOP_ITEMS[pick]
		var key := str(row.key)
		if XXmasShop.left(s, key) <= 0:
			await say(map_host, [["圣诞老人", "「%s」你已经拿过啦，每件只能换一次。" % str(row.name)]])
			continue
		await say(map_host, [["圣诞老人", "【%s】（%s）\n%s\n需要热红酒：%d" % [str(row.name), str(row.slot), str(row.desc), int(row.price)]]])
		if not _host_ok(map_host):
			return
		var holly_choice := -1
		if int(row.base) == XXmas.ARMOR_HOLLY_RING:
			holly_choice = await _pick_holly_trait(map_host, "圣诞老人", true)
			if holly_choice < 0:
				continue
		else:
			var ok_pick := await choose(map_host, ["确认兑换（消耗 %d 热红酒）" % int(row.price), "再看看"])
			if ok_pick != 0:
				continue
		var res := XXmasShop.buy(s, key, holly_choice)
		if bool(res.get("ok", false)):
			map_host.toast("兑换成功：获得「%s」（剩余热红酒：%d）" % [str(row.name), XXmas.wine(s)])
		else:
			match str(res.get("why", "")):
				"closed":
					await say(map_host, [["圣诞老人", "圣诞商店已经打烊了。"]])
					return
				"sold_out":
					await say(map_host, [["圣诞老人", "这件装备已经换过了。"]])
				"wine":
					await say(map_host, [["圣诞老人", "热红酒还不够呢，去诡异圣诞树的树根多刷点再来吧！"]])
				_:
					await say(map_host, [["圣诞老人", "兑换未能完成，没有扣除热红酒。"]])


static func _mount_label(s: XState, inst: Dictionary, idx: int) -> String:
	var raw_name := str(inst.get("name", ""))
	var iid := str(inst.get("instanceId", "#%d" % (idx + 1)))
	var lock_tag := " [已锁定]" if XItemMarks.is_locked(s, inst) else ""
	var aff_cnt := (inst.get("affixIds", []) as Array).size() if inst.get("affixIds") is Array else 0
	return "%d. %s（%s，%d 词条）%s" % [idx + 1, raw_name.replace(XItemMarks.LOCK, ""), iid, aff_cnt, lock_tag]


## 按来源重验当前阶段是否允许合成（R2 P3-2）：
## - 圣诞老人入口：仅 PHASE_SANTA（12-24～01-02）可合成，跨入 01-03 收尾期或 01-06 结束后即拒；
## - 枯萎残树入口：PHASE_GRACE（01-03～01-05）与 PHASE_ENDED（01-06 起）照常可合成。
static func _craft_open_for_source(s, is_santa: bool) -> bool:
	if not XXmasShop.craft_open(s):
		return false
	if is_santa:
		return XXmas.santa_arrived(s) and not XXmas.in_grace(s)
	return XXmas.stump_visible(s)


static func _say_santa_craft_closed(map_host, s) -> void:
	if XXmas.in_grace(s):
		await say(map_host, [["圣诞老人", "嚯嚯，古树已经枯萎啦，合成坐骑请去旁边的枯萎残树吧！"]])
	else:
		await say(map_host, [["圣诞老人", "现在不能在我这儿合成「圣冬雪夜灵影」啦，去旁边的枯萎残树吧。"]])


static func _craft_flow(map_host, s, speaker: String, is_santa := false) -> void:
	var santa_src := is_santa or speaker == "圣诞老人"
	if not _craft_open_for_source(s, santa_src):
		if santa_src:
			await _say_santa_craft_closed(map_host, s)
		else:
			await say(map_host, [[speaker, "现在还不能合成「圣冬雪夜灵影」。"]])
		return
	var elks := XXmasShop.bag_mounts(s, XXmas.ARMOR_MOUNT_ELK_KING)
	var sleighs := XXmasShop.bag_mounts(s, XXmas.ARMOR_MOUNT_SLEIGH)
	if elks.is_empty() or sleighs.is_empty():
		var miss: Array = []
		if elks.is_empty():
			miss.append("圣冬麋鹿王")
		if sleighs.is_empty():
			miss.append("圣诞老人的雪橇")
		await say(map_host, [[speaker, "背包中缺少合成材料：%s。\n（如已穿戴在角色身上，请先卸下放入背包。）" % "、".join(miss)]])
		return
	var chosen_elk: Dictionary = elks[0]
	if elks.size() > 1:
		var opts: Array = []
		for i in range(elks.size()):
			opts.append(_mount_label(s, elks[i], i))
		opts.append("取消")
		var pick := await choose(map_host, opts, ["\\n<%s>请选择要消耗的「圣冬麋鹿王」具体实例：" % speaker])
		if pick < 0 or pick >= elks.size() or not _host_ok(map_host):
			return
		if not _craft_open_for_source(s, santa_src):
			if santa_src:
				await _say_santa_craft_closed(map_host, s)
			else:
				await say(map_host, [[speaker, "现在还不能合成「圣冬雪夜灵影」。"]])
			return
		chosen_elk = elks[pick]
	var chosen_sleigh: Dictionary = sleighs[0]
	if sleighs.size() > 1:
		var opts: Array = []
		for i in range(sleighs.size()):
			opts.append(_mount_label(s, sleighs[i], i))
		opts.append("取消")
		var pick := await choose(map_host, opts, ["\\n<%s>请选择要消耗的「圣诞老人的雪橇」具体实例：" % speaker])
		if pick < 0 or pick >= sleighs.size() or not _host_ok(map_host):
			return
		if not _craft_open_for_source(s, santa_src):
			if santa_src:
				await _say_santa_craft_closed(map_host, s)
			else:
				await say(map_host, [[speaker, "现在还不能合成「圣冬雪夜灵影」。"]])
			return
		chosen_sleigh = sleighs[pick]
	var any_locked := XItemMarks.is_locked(s, chosen_elk) or XItemMarks.is_locked(s, chosen_sleigh)
	var warn := "将消耗所选的「圣冬麋鹿王」与「圣诞老人的雪橇」，合成全新神话坐骑「圣冬雪夜灵影」（必带 3 条不重复随机混沌神话词缀；原词条、礼物雨与冬王威压不继承）。"
	if any_locked:
		warn += "\n注意：所选坐骑当前处于锁定状态，确认合成将一并消耗。"
	var confirm := await choose(map_host, ["确认合成", "取消"], ["\\n<%s>%s" % [speaker, warn]])
	if confirm != 0 or not _host_ok(map_host):
		return
	# R2 P3-2：最终成交前再次重验来源与当天可合成（防 01-02 23:59 打开老人确认窗、跨零点进入 01-03 收尾期后成交）
	if not _craft_open_for_source(s, santa_src):
		if santa_src:
			await _say_santa_craft_closed(map_host, s)
		else:
			await say(map_host, [[speaker, "现在还不能合成「圣冬雪夜灵影」。"]])
		return
	var res := XXmasShop.craft_spirit_mount(s, chosen_elk, chosen_sleigh, true)
	if bool(res.get("ok", false)):
		map_host.toast("合成成功：获得神话坐骑「圣冬雪夜灵影」！（已放入背包）")
		await say(map_host, [[speaker, "星夜之影凝聚成型！「圣冬雪夜灵影」已收入背包。"]])
	else:
		await say(map_host, [[speaker, "合成未能完成，两只坐骑均已原样保留。"]])


# ==== 大厅叠加层实例（美术接口 + 程序占位绘制） ====

static func tex_of(file_name: String) -> Texture2D:
	if ART_DIR == "" or file_name == "":
		return null
	var p := ART_DIR + file_name
	return load(p) if ResourceLoader.exists(p) else null


func setup(map: XMapScene) -> void:
	host = map
	name = "XmasLobby"
	z_index = 19
	_phase = XXmas.phase(XState.current)
	_tree_alive_tex = tex_of(TREE_ALIVE_FILE)
	_tree_stump_tex = tex_of(TREE_STUMP_FILE)
	_santa_tex = tex_of(SANTA_FILE)
	_notice_tex = tex_of(NOTICE_FILE)
	_snow_tex = tex_of(SNOW_FILE)
	# 树／残树按 T805 树根像素锚点 (216, 808) 定位，放在角色层下方（TREE_Z_INDEX = -2），确保西墙 NPC（仓库管理员／人族首领／求道者／绪绪）与玩家完整可见
	_tree_node = _deco(Vector2(0.0, TREE_ROOT_ANCHOR.y), _draw_tree)
	_tree_node.z_index = TREE_Z_INDEX
	# 圣诞老人已有 $santa_walk.png 时由 SANTA_EV 原生 MVEvent 渲染（3×4 行走图＋对话转向），仅在无贴图占位模式画 _santa_node
	if (_phase == XXmas.PHASE_SANTA or _phase == XXmas.PHASE_GRACE) and _santa_tex == null:
		_santa_node = _deco(Vector2(0.0, float((SANTA_CELL.y + 1) * TS)), _draw_santa)
	if _phase == XXmas.PHASE_PRE_SANTA:
		_notice_node = _deco(Vector2(0.0, float((NOTICE_CELL.y + 1) * TS)), _draw_notice)
	_fx_node = Node2D.new()
	_fx_node.draw.connect(_draw_fx)
	add_child(_fx_node)
	_seed_flakes()


func _deco(pos: Vector2, cb: Callable) -> Node2D:
	var n := Node2D.new()
	n.position = pos
	n.draw.connect(cb.bind(n))
	host.chars.add_child(n)
	return n


func _exit_tree() -> void:
	for n in [_tree_node, _santa_node, _notice_node]:
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
	_tree_node = null
	_santa_node = null
	_notice_node = null


func tree_is_alive() -> bool:
	return _phase == XXmas.PHASE_PRE_SANTA or _phase == XXmas.PHASE_SANTA


func tree_textured() -> bool:
	return (_tree_alive_tex != null) if tree_is_alive() else (_tree_stump_tex != null)


func santa_textured() -> bool:
	return _santa_tex != null


func _tree_center_x() -> float:
	return TREE_ROOT_ANCHOR.x


func _draw_tree(n: Node2D) -> void:
	var cx := _tree_center_x()
	if tree_is_alive():
		if _tree_alive_tex != null:
			n.draw_texture(_tree_alive_tex, TREE_ALIVE_TOPLEFT - Vector2(0.0, TREE_ROOT_ANCHOR.y))
			return
		_draw_eerie_tree_placeholder(n, cx)
	else:
		if _tree_stump_tex != null:
			n.draw_texture(_tree_stump_tex, TREE_STUMP_TOPLEFT - Vector2(0.0, TREE_ROOT_ANCHOR.y))
			return
		_draw_stump_placeholder(n, cx)


func _draw_eerie_tree_placeholder(n: Node2D, cx: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 2.2) if XGraphics.fx_on() else 0.5
	# 脚下霜影与扭曲树根
	n.draw_colored_polygon(_ellipse(Vector2(cx, -4.0), 54.0, 16.0, 20), Color(0.04, 0.06, 0.10, 0.48))
	n.draw_rect(Rect2(cx - 16.0, -42.0, 32.0, 38.0), Color(0.18, 0.12, 0.10))
	n.draw_rect(Rect2(cx - 16.0, -42.0, 32.0, 38.0), Color(0.06, 0.04, 0.05), false, 2.0)
	# 四层扭曲深寒松冠（高 210 像素，突出「比大厅还高」的气势）
	var tiers := [
		{"y0": -34.0, "y1": -98.0, "hw": 58.0, "skew": -4.0, "col": Color(0.07, 0.19, 0.16)},
		{"y0": -78.0, "y1": -142.0, "hw": 46.0, "skew": 5.0, "col": Color(0.08, 0.23, 0.20)},
		{"y0": -120.0, "y1": -180.0, "hw": 34.0, "skew": -3.0, "col": Color(0.10, 0.27, 0.24)},
		{"y0": -158.0, "y1": -206.0, "hw": 20.0, "skew": 2.0, "col": Color(0.13, 0.31, 0.28)},
	]
	for t in tiers:
		var y0 := float(t.y0)
		var y1 := float(t.y1)
		var hw := float(t.hw)
		var sk := float(t.skew)
		var pts := PackedVector2Array([
			Vector2(cx - hw, y0),
			Vector2(cx + hw, y0),
			Vector2(cx + sk, y1),
		])
		n.draw_colored_polygon(pts, t.col)
		n.draw_polyline(PackedVector2Array([pts[0], pts[2], pts[1], pts[0]]), Color(0.03, 0.08, 0.08), 2.0)
		# 枝梢积霜
		n.draw_line(Vector2(cx - hw + 6.0, y0 - 2.0), Vector2(cx - hw * 0.4, y0 - 6.0), Color(0.75, 0.88, 0.96, 0.65), 2.0)
		n.draw_line(Vector2(cx + hw - 6.0, y0 - 2.0), Vector2(cx + hw * 0.4, y0 - 6.0), Color(0.75, 0.88, 0.96, 0.65), 2.0)
	# 挂饰：冻住的人影（冰蓝吊坠）与锈铃（暗铜圆点）
	for p in [Vector2(cx - 28.0, -56.0), Vector2(cx + 24.0, -68.0), Vector2(cx - 16.0, -112.0), Vector2(cx + 18.0, -124.0)]:
		n.draw_line(p + Vector2(0, -8), p, Color(0.55, 0.65, 0.72, 0.75), 1.2)
		n.draw_circle(p + Vector2(0, 3), 4.5, Color(0.62, 0.86, 0.98, 0.82))
	for b in [Vector2(cx - 38.0, -44.0), Vector2(cx + 34.0, -48.0), Vector2(cx + 6.0, -92.0), Vector2(cx - 22.0, -142.0)]:
		n.draw_circle(b, 4.0, Color(0.64, 0.36, 0.18))
		n.draw_circle(b + Vector2(-1.0, -1.0), 1.5, Color(0.92, 0.70, 0.38))
	# 树顶睁开的眼睛之星
	var star_p := Vector2(cx + 2.0, -214.0)
	n.draw_circle(star_p, 16.0 + 3.0 * pulse, Color(0.95, 0.32, 0.20, 0.16 + 0.14 * pulse))
	n.draw_colored_polygon(PackedVector2Array([
		star_p + Vector2(0, -13), star_p + Vector2(4, -4), star_p + Vector2(13, 0),
		star_p + Vector2(4, 4), star_p + Vector2(0, 13), star_p + Vector2(-4, 4),
		star_p + Vector2(-13, 0), star_p + Vector2(-4, -4),
	]), Color(0.96, 0.78, 0.28))
	n.draw_colored_polygon(_ellipse(star_p, 7.0, 4.0, 14), Color(0.98, 0.96, 0.92))
	n.draw_circle(star_p, 2.8, Color(0.82, 0.12, 0.14))
	n.draw_circle(star_p, 1.2, Color(0.08, 0.02, 0.04))


func _draw_stump_placeholder(n: Node2D, cx: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 1.6) if XGraphics.fx_on() else 0.5
	n.draw_colored_polygon(_ellipse(Vector2(cx, -4.0), 46.0, 14.0, 20), Color(0.04, 0.05, 0.08, 0.42))
	var stump := PackedVector2Array([
		Vector2(cx - 32.0, -4.0), Vector2(cx + 34.0, -4.0),
		Vector2(cx + 22.0, -44.0), Vector2(cx + 8.0, -52.0),
		Vector2(cx - 4.0, -42.0), Vector2(cx - 22.0, -48.0),
	])
	n.draw_colored_polygon(stump, Color(0.24, 0.19, 0.17))
	n.draw_polyline(stump, Color(0.08, 0.06, 0.06), 2.0, true)
	# 断口覆霜与微弱星夜余晖（提示可合成灵影）
	n.draw_colored_polygon(_ellipse(Vector2(cx, -44.0), 20.0, 6.0, 16), Color(0.68, 0.78, 0.86, 0.72))
	n.draw_circle(Vector2(cx, -44.0), 7.0 + 2.0 * pulse, Color(0.55, 0.82, 1.0, 0.25 + 0.20 * pulse))
	n.draw_circle(Vector2(cx, -44.0), 3.0, Color(0.90, 0.96, 1.0, 0.85))


func _draw_santa(n: Node2D) -> void:
	var cx := (float(SANTA_CELL.x) + 0.5) * float(TS)
	if _santa_tex != null:
		var sz := _santa_tex.get_size()
		# 3×4 单人行走图（144×192，每格 48×48）兜底切朝下站立帧（第 1 列第 0 行）
		if SANTA_FILE.begins_with("$") and int(sz.x) % 3 == 0 and int(sz.y) % 4 == 0:
			var fw := sz.x / 3.0
			var fh := sz.y / 4.0
			n.draw_texture_rect_region(_santa_tex, Rect2(cx - fw * 0.5, -fh - 6.0, fw, fh), Rect2(fw, 0.0, fw, fh))
			return
		n.draw_texture(_santa_tex, Vector2(cx - sz.x * 0.5, -sz.y))
		return
	# 程序占位：红袍白须圣诞老人＋礼物袋
	n.draw_colored_polygon(_ellipse(Vector2(cx, -3.0), 17.0, 6.0, 14), Color(0.0, 0.0, 0.0, 0.35))
	# 身后棕色礼物袋
	n.draw_circle(Vector2(cx + 12.0, -22.0), 10.0, Color(0.52, 0.34, 0.16))
	n.draw_circle(Vector2(cx + 12.0, -22.0), 10.0, Color(0.22, 0.12, 0.05), false, 1.5)
	# 红袍与白边
	n.draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 14.0, -6.0), Vector2(cx + 14.0, -6.0),
		Vector2(cx + 10.0, -34.0), Vector2(cx - 10.0, -34.0),
	]), Color(0.80, 0.12, 0.15))
	n.draw_rect(Rect2(cx - 14.0, -9.0, 28.0, 4.0), Color(0.96, 0.96, 0.98))
	n.draw_rect(Rect2(cx - 11.0, -21.0, 22.0, 4.0), Color(0.14, 0.10, 0.08))
	n.draw_rect(Rect2(cx - 3.0, -21.0, 6.0, 4.0), Color(0.95, 0.78, 0.22))
	# 头、白胡子、红帽
	n.draw_circle(Vector2(cx, -40.0), 9.0, Color(0.98, 0.84, 0.72))
	n.draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 8.0, -37.0), Vector2(cx + 8.0, -37.0), Vector2(cx, -25.0),
	]), Color(0.97, 0.97, 0.99))
	n.draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 10.0, -45.0), Vector2(cx + 10.0, -45.0), Vector2(cx + 5.0, -58.0),
	]), Color(0.82, 0.12, 0.16))
	n.draw_rect(Rect2(cx - 10.0, -47.0, 20.0, 3.5), Color(0.97, 0.97, 0.99))
	n.draw_circle(Vector2(cx + 6.0, -58.0), 3.0, Color(0.98, 0.98, 1.0))


func _draw_notice(n: Node2D) -> void:
	var cx := (float(NOTICE_CELL.x) + 0.5) * float(TS)
	if _notice_tex != null:
		var sz := _notice_tex.get_size()
		n.draw_texture(_notice_tex, Vector2(cx - sz.x * 0.5, -sz.y))
		return
	n.draw_colored_polygon(_ellipse(Vector2(cx, -3.0), 14.0, 5.0, 12), Color(0.0, 0.0, 0.0, 0.32))
	n.draw_rect(Rect2(cx - 3.0, -26.0, 6.0, 23.0), Color(0.36, 0.24, 0.14))
	n.draw_rect(Rect2(cx - 15.0, -40.0, 30.0, 18.0), Color(0.48, 0.34, 0.20))
	n.draw_rect(Rect2(cx - 15.0, -40.0, 30.0, 18.0), Color(0.18, 0.11, 0.06), false, 1.5)
	n.draw_rect(Rect2(cx - 10.0, -36.0, 20.0, 10.0), Color(0.92, 0.90, 0.84))
	n.draw_line(Vector2(cx - 7.0, -32.0), Vector2(cx + 7.0, -32.0), Color(0.42, 0.28, 0.20), 1.2)
	n.draw_line(Vector2(cx - 7.0, -29.0), Vector2(cx + 4.0, -29.0), Color(0.42, 0.28, 0.20), 1.2)


# ---- 局部细雪氛围粒子（纯确定性相位，不碰随机流，受 XGraphics.fx_on 控制） ----

func _seed_flakes() -> void:
	_flakes.clear()
	var cx := _tree_center_x()
	var foot_y := TREE_ROOT_ANCHOR.y
	for i in range(SNOW_COUNT):
		var k := float(i) / float(SNOW_COUNT)
		_flakes.append({
			"x": cx + (fmod(k * 7.31, 1.0) - 0.5) * 320.0,
			"y": foot_y - 680.0 + fmod(k * 3.77, 1.0) * 660.0,
			"vy": 14.0 + fmod(k * 5.13, 1.0) * 18.0,
			"r": 1.4 + fmod(k * 2.91, 1.0) * 1.8,
			"phase": k * TAU,
		})


func _draw_fx() -> void:
	if not XGraphics.fx_on() or not tree_is_alive():
		return
	var foot_y := TREE_ROOT_ANCHOR.y
	var top_y := foot_y - 680.0
	for f in _flakes:
		var pos := Vector2(float(f.x) + sin(_t * 1.4 + float(f.phase)) * 8.0, float(f.y))
		var fade := clampf(minf(pos.y - top_y, foot_y - pos.y) / 48.0, 0.0, 1.0)
		if _snow_tex != null:
			_fx_node.draw_texture(_snow_tex, pos - _snow_tex.get_size() * 0.5, Color(1, 1, 1, fade * 0.85))
		else:
			_fx_node.draw_circle(pos, float(f.r), Color(0.86, 0.94, 1.0, fade * 0.78))


func flake_count() -> int:
	return _flakes.size() if (XGraphics.fx_on() and tree_is_alive()) else 0


func _process(dt: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	if not XGraphics.fx_on():
		return
	_t += dt
	if is_instance_valid(_tree_node):
		_tree_node.queue_redraw()
	if tree_is_alive():
		var foot_y := TREE_ROOT_ANCHOR.y
		for f in _flakes:
			f.y = float(f.y) + float(f.vy) * dt
			if float(f.y) > foot_y:
				f.y = foot_y - 680.0
		if is_instance_valid(_fx_node):
			_fx_node.queue_redraw()


static func _ellipse(center: Vector2, rx: float, ry: float, segs: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs):
		var a := TAU * float(i) / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
