class_name XTianqiJinranPool
extends RefCounted
## 【cc·天启篇·未经审查】大厅黑池（T603 J5；设计稿 天启篇_法宝浸染_v0.5 9.1）：方桌大厅 Map004 追加 EV83，走过去确认打开「异源池」窗口（XTianqiJinranPage）。
## 事件号：原版 1～77、庆典 78～81、洪荒碑 82、漩涡 201～208，83 是空的。
## 只在启封存档且 XTianqiJinran.ENABLED 开着时存在：patch_map（XDB.map 读大厅时追加）、keep_event（切片放行）、intercepts（开口）三处都先问 on()，
## 关着或西游档一个字节都不改。黑池覆盖三格宽，事件只占中间一格。

const MAP := 4
const EVENT_ID := 83
const CELL := Vector2i(6, 21)
const SPRITE := ["!$Codex_Jinran_Pool", 0]

const SPRITE_PATH := "res://content/tianqi/jinran/!$Codex_Jinran_Pool.png"

static var _stamp := ""


## 西游代码（XDB.img_path、XAppearance.walk）只问下面两个函数，不直接取 SPRITE：发行空壳把数组常量清成 []，外面写 SPRITE[0] 会整片编译不过（T846）
static func is_sprite(name: String) -> bool:
	return name == str(SPRITE[0])


## 黑池行走图的路径；不是黑池、或图不在包里＝""
static func sprite_path(name: String) -> String:
	if not is_sprite(name) or not ResourceLoader.exists(SPRITE_PATH):
		return ""
	return SPRITE_PATH


static func on(s = null) -> bool:
	return XTianqiJinran.on(s if s != null else XState.current)


## 地图缓存里的大厅是按当时的存档和开关补的：状态变了作废重读
static func cache_stale() -> bool:
	var st := str(on())
	if st == _stamp:
		return false
	var first := _stamp == ""
	_stamp = st
	return not first or on()


static func patch_map(map_id: int, data) -> void:
	if map_id != MAP or not on() or not data is Dictionary:
		return
	var events: Array = data.get("events", [])
	if EVENT_ID < events.size() and events[EVENT_ID] != null:
		return
	while events.size() <= EVENT_ID:
		events.append(null)
	events[EVENT_ID] = _event()


static func keep_event(map_id: int, event_id: int) -> bool:
	return map_id == MAP and event_id == EVENT_ID and on()


static func intercepts(s, map_id: int, event_id: int) -> bool:
	return map_id == MAP and event_id == EVENT_ID and on(s)


static func _event() -> Dictionary:
	var cond := {"actorId": 1, "actorValid": false, "itemId": 1, "itemValid": false, "selfSwitchCh": "A", "selfSwitchValid": false,
		"switch1Id": 1, "switch1Valid": false, "switch2Id": 1, "switch2Valid": false, "variableId": 1, "variableValid": false, "variableValue": 0}
	var page := {"conditions": cond, "directionFix": true,
		"image": {"tileId": 0, "characterName": str(SPRITE[0]), "direction": 2, "pattern": 1, "characterIndex": int(SPRITE[1])},
		"list": [{"code": 355, "indent": 0, "parameters": ["CodexJinran.open();"]}, {"code": 0, "indent": 0, "parameters": []}],
		"moveFrequency": 3, "moveRoute": {"list": [{"code": 0, "parameters": []}], "repeat": true, "skippable": false, "wait": false},
		"moveSpeed": 3, "moveType": 0, "priorityType": 1, "stepAnime": false, "through": false, "trigger": 0, "walkAnime": false}
	return {"id": EVENT_ID, "name": "黑池", "note": "<CodexJinran>", "pages": [page], "x": CELL.x, "y": CELL.y}


## 开窗口，等玩家关
static func run(host, s: XState) -> void:
	var page := XTianqiJinranPage.new()
	page.setup(host, s)
	var hud = host.get("hud")
	var hud_was: bool = hud.visible if hud is CanvasItem else false
	if hud is CanvasItem:
		hud.visible = false
	if host.has_method("_add_scene_page"):
		host._add_scene_page(page)
	else:
		(host as Node).add_child(page)
	await page.closed
	if is_instance_valid(page):
		if page.get_parent() != null:
			page.get_parent().remove_child(page)
		page.queue_free()
	if hud is CanvasItem and is_instance_valid(hud):
		hud.visible = hud_was
