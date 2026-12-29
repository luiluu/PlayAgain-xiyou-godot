class_name XTianqiWorkshop
extends RefCounted
## T969（D554／D560）：启封黑作坊（Map217 晶石／Map218 药丸／Map219 零件）改投料加工。
## - 只管启封（XTianqi.active），西游档与原版地图 JSON 零改动；回退开关 ENABLED 设 false 回到原版。
## - 取消派人打工与踢角色，隐藏 EV002..010 打工魂与 Map217 EV020 隐藏测试 NPC；不依赖原版打工位开关，9 座加工台常驻可用。
## - 时间记真实系统时间戳（Unix 秒），存读档、换层、关游戏再开时间照走、成品不丢；投料先预检再原子扣料，满包不吞成品，未完工可全额撤回原料。

static var ENABLED := true
## 测试用时间注入（>=0 时替代系统时间；切档清缓存重置为 -1）
static var clock_override := -1

const SECTION := "workshop"
const MAPS := [217, 218, 219]
const MANAGER_EVENT_217 := 11
const MANAGER_EVENT_INJECTED := 101
const MANAGER_CELL := Vector2i(1, 2)
const MANAGER_NAME := "作坊管事"
const MANAGER_CHAR := "PF_17"
const MANAGER_CHAR_INDEX := 5
const WORKER_EVENTS := [2, 3, 4, 5, 6, 7, 8, 9, 10]
const HIDDEN_217_EXTRA := [20]
const PATCH_MARK := "_tq_workshop_patched"
const SLOT_COUNT := 9
const DURATION_SEC := 60
const OUT_COUNT := 2

const MAP_TITLES := {
	217: "晶石作坊",
	218: "药丸作坊",
	219: "零件作坊",
}

## 配方表：recipe_key -> {map, label, inputs: [{id, count}], output: {id, count}, duration}
## 换算依据原版一轮（60 秒，随机 1~3 期望 2 件）：晶石由 10 瓶果汁改直投 10 瓜果；药丸与零件投入量照原版。
const RECIPES := {
	"watermelon": {"map": 217, "label": "西瓜晶石", "inputs": [{"id": 934, "count": 10}], "output": {"id": 1025, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"chili": {"map": 217, "label": "辣椒晶石", "inputs": [{"id": 936, "count": 10}], "output": {"id": 1026, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"coconut": {"map": 217, "label": "椰子晶石", "inputs": [{"id": 938, "count": 10}], "output": {"id": 1027, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"walnut": {"map": 217, "label": "核桃晶石", "inputs": [{"id": 940, "count": 10}], "output": {"id": 1028, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"mango": {"map": 217, "label": "芒果晶石", "inputs": [{"id": 942, "count": 10}], "output": {"id": 1029, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"pear": {"map": 217, "label": "梨子晶石", "inputs": [{"id": 944, "count": 10}], "output": {"id": 1030, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"strawberry": {"map": 217, "label": "草莓晶石", "inputs": [{"id": 946, "count": 10}], "output": {"id": 1031, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"peach": {"map": 217, "label": "桃桃晶石", "inputs": [{"id": 948, "count": 10}], "output": {"id": 1032, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"grape": {"map": 217, "label": "葡萄晶石", "inputs": [{"id": 950, "count": 10}], "output": {"id": 1033, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"cactus": {"map": 217, "label": "仙掌晶石", "inputs": [{"id": 952, "count": 10}], "output": {"id": 1034, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"pill_red": {"map": 218, "label": "红色小药丸", "inputs": [{"id": 898, "count": 50}, {"id": 900, "count": 50}], "output": {"id": 1043, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"pill_green": {"map": 218, "label": "绿色小药丸", "inputs": [{"id": 898, "count": 100}, {"id": 900, "count": 100}], "output": {"id": 1044, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"pill_blue": {"map": 218, "label": "蓝色小药丸", "inputs": [{"id": 898, "count": 150}, {"id": 900, "count": 150}], "output": {"id": 1045, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"pill_black": {"map": 218, "label": "黑色小药丸", "inputs": [{"id": 898, "count": 200}, {"id": 900, "count": 200}], "output": {"id": 1046, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"part_screw": {"map": 219, "label": "螺丝", "inputs": [{"id": 1810, "count": 10}, {"id": 1811, "count": 10}], "output": {"id": 1047, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"part_nut": {"map": 219, "label": "螺母", "inputs": [{"id": 1810, "count": 10}, {"id": 1811, "count": 10}], "output": {"id": 1048, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"part_gear": {"map": 219, "label": "齿轮", "inputs": [{"id": 1810, "count": 10}, {"id": 1811, "count": 10}], "output": {"id": 1049, "count": OUT_COUNT}, "duration": DURATION_SEC},
	"part_spring": {"map": 219, "label": "弹簧", "inputs": [{"id": 1810, "count": 10}, {"id": 1811, "count": 10}], "output": {"id": 1050, "count": OUT_COUNT}, "duration": DURATION_SEC},
}

const MAP_RECIPES := {
	217: ["watermelon", "chili", "coconut", "walnut", "mango", "pear", "strawberry", "peach", "grape", "cactus"],
	218: ["pill_red", "pill_green", "pill_blue", "pill_black"],
	219: ["part_screw", "part_nut", "part_gear", "part_spring"],
}


static func on(s) -> bool:
	return ENABLED and s != null and XTianqi.active(s)


static func is_workshop_map(map_id: int) -> bool:
	return MAPS.has(map_id)


static func now_sec() -> int:
	if clock_override >= 0:
		return clock_override
	return int(Time.get_unix_time_from_system())


static func reset_clock() -> void:
	clock_override = -1


static func fill(d: Dictionary) -> void:
	if not d.get("slots") is Dictionary:
		d["slots"] = {}


static func _slots(s: XState) -> Dictionary:
	return XTianqiSave.section(s, SECTION).slots


static func _peek_slots(s: XState) -> Dictionary:
	var d = XTianqiSave.peek(s, SECTION)
	return d.get("slots", {}) if d is Dictionary and d.get("slots") is Dictionary else {}


static func slot_key(map_id: int, slot: int) -> String:
	return "%d:%d" % [map_id, slot]


## 3×3 排布的 9 座加工台：按坐标 (x, y) 映射为工位号 1..9，不在台区返回 0
static func slot_of_pos(x: int, y: int) -> int:
	var col := 0 if x >= 5 and x <= 7 else (1 if x >= 10 and x <= 12 else (2 if x >= 15 and x <= 17 else -1))
	var row := 0 if y >= 4 and y <= 5 else (1 if y >= 8 and y <= 9 else (2 if y >= 12 and y <= 13 else -1))
	if col < 0 or row < 0:
		return 0
	return col * 3 + row + 1


static func is_manager_event(map_id: int, event_id: int) -> bool:
	return (map_id == 217 and event_id == MANAGER_EVENT_217) or ((map_id == 218 or map_id == 219) and event_id == MANAGER_EVENT_INJECTED)


static func is_workstation_event(map_id: int, ev: Dictionary) -> bool:
	if not is_workshop_map(map_id) or ev.is_empty():
		return false
	var eid := int(ev.get("id", 0))
	if eid == 1 or WORKER_EVENTS.has(eid) or is_manager_event(map_id, eid):
		return false
	if map_id == 217 and (eid in [12, 13] or HIDDEN_217_EXTRA.has(eid)):
		return false
	if (map_id == 218 or map_id == 219) and eid in [11, 12]:
		return false
	return slot_of_pos(int(ev.get("x", -1)), int(ev.get("y", -1))) > 0


# ---- 地图运行时补丁与缓存校验（XDB.map）----

static func cache_stale(map_id: int, data) -> bool:
	if not is_workshop_map(map_id) or not data is Dictionary:
		return false
	return bool(data.get(PATCH_MARK, false)) != on(XState.current)


static func patch_map(map_id: int, data) -> void:
	if not is_workshop_map(map_id) or not on(XState.current) or not data is Dictionary:
		return
	var events: Array = data.get("events", [])
	# 1. 9 座加工台（54 个格）去掉原版打工位开关条件，常驻显示 P0 台面贴图
	for i in events.size():
		var ev = events[i]
		if not ev is Dictionary or not is_workstation_event(map_id, ev):
			continue
		var pages: Array = ev.get("pages", [])
		if pages.is_empty():
			continue
		var p0: Dictionary = (pages[0] as Dictionary).duplicate(true)
		var cond: Dictionary = p0.get("conditions", {})
		cond["switch1Valid"] = false
		cond["switch2Valid"] = false
		cond["variableValid"] = false
		cond["selfSwitchValid"] = false
		p0["list"] = [{"code": 0, "indent": 0, "parameters": []}]
		ev["pages"] = [p0]
	# 2. Map217 EV011 去掉选一次后消失的 P1；Map218/219 注入同位常驻作坊管事 EV101
	if map_id == 217 and events.size() > MANAGER_EVENT_217 and events[MANAGER_EVENT_217] is Dictionary:
		var m_ev: Dictionary = events[MANAGER_EVENT_217]
		var m_pages: Array = m_ev.get("pages", [])
		if not m_pages.is_empty():
			var mp0: Dictionary = (m_pages[0] as Dictionary).duplicate(true)
			mp0["list"] = [{"code": 0, "indent": 0, "parameters": []}]
			m_ev["pages"] = [mp0]
			m_ev["name"] = MANAGER_NAME
	elif map_id == 218 or map_id == 219:
		if events.size() <= MANAGER_EVENT_INJECTED:
			events.resize(MANAGER_EVENT_INJECTED + 1)
		events[MANAGER_EVENT_INJECTED] = _make_manager_event()
	data[PATCH_MARK] = true


static func _make_manager_event() -> Dictionary:
	return {
		"id": MANAGER_EVENT_INJECTED,
		"name": MANAGER_NAME,
		"note": "",
		"x": MANAGER_CELL.x,
		"y": MANAGER_CELL.y,
		"pages": [{
			"conditions": {
				"actorId": 1, "actorValid": false, "itemId": 1, "itemValid": false,
				"selfSwitchCh": "A", "selfSwitchValid": false,
				"switch1Id": 1, "switch1Valid": false, "switch2Id": 1, "switch2Valid": false,
				"variableId": 1, "variableValid": false, "variableValue": 0,
			},
			"directionFix": false,
			"image": {"characterIndex": MANAGER_CHAR_INDEX, "characterName": MANAGER_CHAR, "direction": 2, "pattern": 1, "tileId": 0},
			"list": [{"code": 0, "indent": 0, "parameters": []}],
			"moveFrequency": 3,
			"moveRoute": {"list": [{"code": 0, "parameters": []}], "repeat": true, "skippable": false, "wait": false},
			"moveSpeed": 3,
			"moveType": 0,
			"priorityType": 1,
			"stepAnime": false,
			"through": false,
			"trigger": 0,
			"walkAnime": true,
		}],
	}


# ---- 事件隐藏与拦截（经 XTianqiHall 统一挂接）----

static func hides(map_id: int, event_id: int) -> bool:
	if not is_workshop_map(map_id) or not on(XState.current):
		return false
	if WORKER_EVENTS.has(event_id):
		return true
	if map_id == 217 and HIDDEN_217_EXTRA.has(event_id):
		return true
	return false


static func intercepts(s, map_id: int, event_id: int) -> bool:
	if not on(s):
		return false
	if map_id == 187 and event_id == 102:
		return true  # 水栽培南门：启封不依赖原版打工位开关，直入晶石作坊（进门可找管事互切三间）
	if not is_workshop_map(map_id):
		return false
	if is_manager_event(map_id, event_id):
		return true
	if event_id == 1 or WORKER_EVENTS.has(event_id):
		return false
	if map_id == 217 and (event_id in [12, 13] or HIDDEN_217_EXTRA.has(event_id)):
		return false
	if (map_id == 218 or map_id == 219) and event_id in [11, 12]:
		return false
	return true


# ---- 核心纯逻辑（投料／计时／收货／撤回，供界面与专项共用）----

static func job_of(s: XState, map_id: int, slot: int) -> Dictionary:
	if not on(s) or slot < 1 or slot > SLOT_COUNT:
		return {}
	var v = _peek_slots(s).get(slot_key(map_id, slot))
	return v if v is Dictionary and RECIPES.has(str(v.get("recipe", ""))) else {}


static func remaining_sec(job: Dictionary, now := -1) -> int:
	if job.is_empty():
		return 0
	var t := now if now >= 0 else now_sec()
	var dur := maxi(1, int(job.get("duration", DURATION_SEC)))
	var started := int(job.get("started_at", t))
	var elapsed := t - started
	if elapsed < 0:
		return dur  # 防系统时钟回拨：不扣负也不误清空
	return maxi(0, dur - elapsed)


static func is_ready(job: Dictionary, now := -1) -> bool:
	return not job.is_empty() and remaining_sec(job, now) == 0


static func _item_name(id: int) -> String:
	return str(XDB.rec("Items", id).get("name", "物品#%d" % id))


static func _inputs_text(rec: Dictionary) -> String:
	var parts := []
	for inp in rec.inputs:
		parts.append("%s×%d" % [_item_name(int(inp.id)), int(inp.count)])
	return "＋".join(parts)


static func can_start(s: XState, map_id: int, slot: int, recipe_key: String) -> Dictionary:
	if not on(s) or not is_workshop_map(map_id) or slot < 1 or slot > SLOT_COUNT:
		return {"ok": false, "reason": "invalid"}
	if not RECIPES.has(recipe_key) or int(RECIPES[recipe_key].map) != map_id:
		return {"ok": false, "reason": "bad_recipe"}
	if not job_of(s, map_id, slot).is_empty():
		return {"ok": false, "reason": "busy"}
	var rec: Dictionary = RECIPES[recipe_key]
	var missing := []
	for inp in rec.inputs:
		var iid := int(inp.id)
		var need := int(inp.count)
		var have := s.item_count(iid)
		if have < need:
			missing.append("%s（需 %d，现有 %d）" % [_item_name(iid), need, have])
	if not missing.is_empty():
		return {"ok": false, "reason": "short", "missing": missing}
	return {"ok": true}


## 原子投料：先全量预检，再同步扣料并记账，绝不白扣
static func start_job(s: XState, map_id: int, slot: int, recipe_key: String) -> Dictionary:
	var chk := can_start(s, map_id, slot, recipe_key)
	if not bool(chk.get("ok", false)):
		return chk
	var rec: Dictionary = RECIPES[recipe_key]
	for inp in rec.inputs:
		s.gain_item(int(inp.id), -int(inp.count))
	var entry := {
		"recipe": recipe_key,
		"started_at": now_sec(),
		"duration": int(rec.duration),
	}
	_slots(s)[slot_key(map_id, slot)] = entry
	return {"ok": true, "job": entry}


## 收取单槽成品：满包或被拦绝不清空槽位
static func collect_job(s: XState, map_id: int, slot: int) -> Dictionary:
	if not on(s):
		return {"ok": false, "reason": "off"}
	var job := job_of(s, map_id, slot)
	if job.is_empty():
		return {"ok": false, "reason": "empty"}
	var rem := remaining_sec(job)
	if rem > 0:
		return {"ok": false, "reason": "pending", "remaining": rem}
	var rec: Dictionary = RECIPES[str(job.recipe)]
	var out_id := int(rec.output.id)
	var out_cnt := int(rec.output.count)
	if s.item_gain_blocked(out_id) or s.item_count(out_id) + out_cnt > XState.item_max(out_id):
		return {"ok": false, "reason": "bag_full", "item_id": out_id, "count": out_cnt}
	s.gain_item(out_id, out_cnt)
	_slots(s).erase(slot_key(map_id, slot))
	return {"ok": true, "item_id": out_id, "count": out_cnt, "name": _item_name(out_id)}


## 未完工撤回原料：满包装不下退料则不撤回，绝不白扣
static func cancel_job(s: XState, map_id: int, slot: int) -> Dictionary:
	if not on(s):
		return {"ok": false, "reason": "off"}
	var job := job_of(s, map_id, slot)
	if job.is_empty():
		return {"ok": false, "reason": "empty"}
	var rec: Dictionary = RECIPES[str(job.recipe)]
	for inp in rec.inputs:
		var iid := int(inp.id)
		var cnt := int(inp.count)
		if s.item_gain_blocked(iid) or s.item_count(iid) + cnt > XState.item_max(iid):
			return {"ok": false, "reason": "bag_full", "item_id": iid}
	for inp in rec.inputs:
		s.gain_item(int(inp.id), int(inp.count))
	_slots(s).erase(slot_key(map_id, slot))
	return {"ok": true, "refunded": rec.inputs}


## 一键收取全部已完工成品（跨三间作坊），满包的槽位自动保留不动
static func collect_all_ready(s: XState) -> Dictionary:
	var got := {}
	var full := 0
	if not on(s):
		return {"collected": 0, "items": got, "full": 0}
	var count := 0
	for mid in MAPS:
		for slot in range(1, SLOT_COUNT + 1):
			var job := job_of(s, mid, slot)
			if is_ready(job):
				var res := collect_job(s, mid, slot)
				if bool(res.get("ok", false)):
					count += 1
					var nm := str(res.name)
					got[nm] = int(got.get(nm, 0)) + int(res.count)
				elif str(res.get("reason", "")) == "bag_full":
					full += 1
	return {"collected": count, "items": got, "full": full}


static func ready_count(s: XState) -> int:
	if not on(s):
		return 0
	var n := 0
	for mid in MAPS:
		for slot in range(1, SLOT_COUNT + 1):
			if is_ready(job_of(s, mid, slot)):
				n += 1
	return n


# ---- 交互入口 ----

static func run(host, s: XState, e: MVEvent) -> void:
	if not on(s):
		return
	if e.map_id == 187 and e.event_id == 102:
		await host.transfer(217, 11, 1, 2)
		return
	if is_manager_event(e.map_id, e.event_id):
		await _run_manager(host, s, e.map_id)
		return
	var slot := slot_of_pos(e.grid.x, e.grid.y)
	if slot <= 0:
		return
	await _run_slot(host, s, e.map_id, slot)


static func _run_manager(host, s: XState, cur_map: int) -> void:
	var rdy := ready_count(s)
	var first_label := "一键收取成品（%d）" % rdy if rdy > 0 else "查看全部工位进度"
	var opts := [
		[first_label, ["all"]],
		["留在晶石作坊" if cur_map == 217 else "前往晶石作坊", ["go", 217]],
		["留在药丸作坊" if cur_map == 218 else "前往药丸作坊", ["go", 218]],
		["留在零件作坊" if cur_map == 219 else "前往零件作坊", ["go", 219]],
		["离开", []],
	]
	var labels := opts.map(func(o): return str(o[0]))
	var pick: int = await host.show_text_with_choices(
		"", 0,
		["\\n<作坊管事>此处已改为投料加工，无需派人看守。原料入炉后，无论换层或暂离，工期照常推进。"],
		labels, labels.size() - 1
	)
	if pick < 0 or pick >= opts.size():
		return
	var act: Array = opts[pick][1]
	if act.is_empty():
		return
	if str(act[0]) == "all":
		if rdy > 0:
			var res := collect_all_ready(s)
			var lines := []
			var parts := []
			for nm in res.items:
				parts.append("%s×%d" % [nm, int(res.items[nm])])
			if not parts.is_empty():
				lines.append("\\n<作坊管事>已收齐成品：%s。" % "、".join(parts))
			if int(res.full) > 0:
				lines.append("另有 %d 处工位因行囊已满暂留在炉台上，腾出空余后再来取即可。" % int(res.full))
			if lines.is_empty():
				lines.append("\\n<作坊管事>行囊已满，成品暂留在炉台上，腾出空余后再来取即可。")
			await host.show_text("", 0, lines)
		else:
			await _show_overview(host, s)
	elif str(act[0]) == "go":
		var target := int(act[1])
		if target != cur_map:
			await host.transfer(target, 2, 2, 4)


static func _show_overview(host, s: XState) -> void:
	var summary := []
	for mid in MAPS:
		var busy := 0
		var rdy := 0
		for slot in range(1, SLOT_COUNT + 1):
			var job := job_of(s, mid, slot)
			if not job.is_empty():
				busy += 1
				if is_ready(job):
					rdy += 1
		summary.append("%s：运行 %d/%d（可收 %d）" % [MAP_TITLES[mid], busy, SLOT_COUNT, rdy])
	await host.show_text("", 0, ["\\n<作坊管事>" + "；".join(summary) + "。"])


static func _run_slot(host, s: XState, map_id: int, slot: int) -> void:
	var title := "%s·%d号工位" % [MAP_TITLES.get(map_id, "作坊"), slot]
	var job := job_of(s, map_id, slot)
	if not job.is_empty():
		var rec: Dictionary = RECIPES[str(job.recipe)]
		var rem := remaining_sec(job)
		if rem == 0:
			var pick: int = await host.show_text_with_choices(
				"", 0,
				["\\n<%s>「%s ×%d」已加工完毕。" % [title, _item_name(int(rec.output.id)), int(rec.output.count)]],
				["收取成品", "暂不收取"], 1
			)
			if pick == 0:
				var res := collect_job(s, map_id, slot)
				if bool(res.get("ok", false)):
					await host.show_text("", 0, ["\\n<%s>已收下 %s ×%d。" % [title, str(res.name), int(res.count)]])
				elif str(res.get("reason", "")) == "bag_full":
					await host.show_text("", 0, ["\\n<%s>行囊中此物已满，腾出空余后再来收取。" % title])
		else:
			var pick: int = await host.show_text_with_choices(
				"", 0,
				["\\n<%s>正在加工「%s ×%d」，还需约 %d 秒。" % [title, _item_name(int(rec.output.id)), int(rec.output.count), rem]],
				["继续等待", "撤回原料（全额退还）"], 0
			)
			if pick == 1:
				var res := cancel_job(s, map_id, slot)
				if bool(res.get("ok", false)):
					await host.show_text("", 0, ["\\n<%s>已停炉撤料，原料如数退回行囊。" % title])
				elif str(res.get("reason", "")) == "bag_full":
					await host.show_text("", 0, ["\\n<%s>行囊已满，暂无法退还原料，炉台照常运行。" % title])
		return
	var keys: Array = MAP_RECIPES.get(map_id, [])
	var page := 0
	var per_page := 5
	while true:
		var start_idx := page * per_page
		var slice := keys.slice(start_idx, mini(start_idx + per_page, keys.size()))
		var labels := []
		var actions := []
		for rk in slice:
			var r: Dictionary = RECIPES[str(rk)]
			labels.append("%s（%s → ×%d）" % [str(r.label), _inputs_text(r), int(r.output.count)])
			actions.append(["craft", str(rk)])
		if keys.size() > per_page:
			if start_idx + per_page < keys.size():
				labels.append("下一页")
				actions.append(["page", page + 1])
			else:
				labels.append("上一页")
				actions.append(["page", 0])
		labels.append("离开")
		actions.append([])
		var pick: int = await host.show_text_with_choices(
			"", 0,
			["\\n<%s>炉台空闲。投入原料后 %d 秒即可收取成品。" % [title, DURATION_SEC]],
			labels, labels.size() - 1
		)
		if pick < 0 or pick >= actions.size():
			return
		var act: Array = actions[pick]
		if act.is_empty():
			return
		if str(act[0]) == "page":
			page = int(act[1])
			continue
		var rk := str(act[1])
		var res := start_job(s, map_id, slot, rk)
		if bool(res.get("ok", false)):
			var r: Dictionary = RECIPES[rk]
			await host.show_text("", 0, ["\\n<%s>原料已入炉，正在加工「%s ×%d」，约 %d 秒后可来收取。" % [title, _item_name(int(r.output.id)), int(r.output.count), int(r.duration)]])
		elif str(res.get("reason", "")) == "short":
			await host.show_text("", 0, ["\\n<%s>原料不足：%s。" % [title, "；".join(res.missing)]])
		return
