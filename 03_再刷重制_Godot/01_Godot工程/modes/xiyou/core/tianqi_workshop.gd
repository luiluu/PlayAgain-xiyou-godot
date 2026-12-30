class_name XTianqiWorkshop
extends RefCounted
## T969（D554／D560）：启封黑作坊（Map217 晶石／Map218 药丸／Map219 零件）改投料加工。
## - 只管启封（XTianqi.active），西游档与原版地图 JSON 零改动；回退开关 ENABLED 设 false 回到原版。
## - 取消派人打工与踢角色，隐藏 EV002..010 打工魂与 Map217 EV020 隐藏测试 NPC；不依赖原版打工位开关，9 座炉子常驻可用。
## - 支持单炉批量投料（1 份／5 份／全投）排队依次加工，工期按份数累加，炼好一份即可先取一份，未炼完的余份可停炉如数退料；
##   管事处支持跨坊一键收货与本坊一键投料（均匀分满空炉）。
## - 时间记真实系统时间戳（Unix 秒），存读档、换层、关游戏再开时间照走、成品不丢；兼容单份旧结构存档，拦截坏数据（负数、越界、超大份数）。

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
const MAX_BATCH := 999
const MAX_DURATION_SEC := 86400

const MAP_TITLES := {
	217: "晶石作坊",
	218: "药丸作坊",
	219: "零件作坊",
}

const FURNACE_NAMES := {
	217: "晶石炉",
	218: "药炉",
	219: "锻炉",
}

const MANAGER_GREETINGS := {
	217: "这里专炼瓜果晶石。瓜果入炉后尽管去闯荡，回来取货便是。",
	218: "这里专制小药丸。大麻叶与精神叶入炉慢焙，人走开了，火也不会断。",
	219: "这里专打机关零件。铁锭、铜锭入炉即可，不必守着。",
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


## 校验整数值（允许 JSON 读入的整浮点，拦截 bool、字符串、小数、NaN/Inf 与溢出浮点）
static func _is_int_val(v) -> bool:
	if v is int:
		return true
	if v is float:
		return is_finite(v) and v == floor(v) and absf(v) <= 9007199254740991.0
	return false


## 校验并归一化单炉存档槽位：
## - 老结构（只有 recipe／started_at／duration，无 total 与 collected）按 total=1, collected=0 读入；
## - 坏数据（负数、零、超过 MAX_BATCH 的超大份数、非法已收数、非法时间或跨房配方）一律拦住返回空字典。
static func _normalize_job(raw, expected_map := 0) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var rk := str(raw.get("recipe", ""))
	if not RECIPES.has(rk):
		return {}
	var rec: Dictionary = RECIPES[rk]
	if expected_map > 0 and int(rec.map) != expected_map:
		return {}
	if not raw.has("started_at") or not _is_int_val(raw.get("started_at")):
		return {}
	var started := int(raw.get("started_at"))
	if started <= 0:
		return {}
	var dur := int(rec.duration)
	if raw.has("duration"):
		if not _is_int_val(raw.get("duration")):
			return {}
		dur = int(raw.get("duration"))
		if dur < 1 or dur > MAX_DURATION_SEC:
			return {}
	var total := 1
	if raw.has("total"):
		if not _is_int_val(raw.get("total")):
			return {}
		total = int(raw.get("total"))
		if total < 1 or total > MAX_BATCH:
			return {}
	var collected := 0
	if raw.has("collected"):
		if not _is_int_val(raw.get("collected")):
			return {}
		collected = int(raw.get("collected"))
		if collected < 0 or collected >= total:
			return {}
	return {
		"recipe": rk,
		"started_at": started,
		"duration": dur,
		"total": total,
		"collected": collected,
	}


static func fill(d: Dictionary) -> void:
	if not d.get("slots") is Dictionary:
		d["slots"] = {}
		return
	var raw_slots: Dictionary = d["slots"]
	var cleaned := {}
	for k in raw_slots:
		var ks := str(k)
		var parts := ks.split(":")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var mid := int(parts[0])
		var slot := int(parts[1])
		if not is_workshop_map(mid) or slot < 1 or slot > SLOT_COUNT or slot_key(mid, slot) != ks:
			continue
		var norm := _normalize_job(raw_slots[k], mid)
		if not norm.is_empty():
			cleaned[ks] = norm
	d["slots"] = cleaned


static func _slots(s: XState) -> Dictionary:
	return XTianqiSave.section(s, SECTION).slots


static func _peek_slots(s: XState) -> Dictionary:
	var d = XTianqiSave.peek(s, SECTION)
	return d.get("slots", {}) if d is Dictionary and d.get("slots") is Dictionary else {}


static func slot_key(map_id: int, slot: int) -> String:
	return "%d:%d" % [map_id, slot]


## 3×3 排布的 9 座炉子：按坐标 (x, y) 映射为炉号 1..9，不在炉区返回 0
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
	# 1. 9 座炉子（54 个格）去掉原版打工位开关条件，常驻显示 P0 台面贴图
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
		return true  # 水栽培南门：直入晶石作坊，进门可找管事互切三间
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


# ---- 核心纯逻辑（多份排队／计时／逐份收货／撤回余料／一键投料，供界面与专项共用）----

static func job_of(s: XState, map_id: int, slot: int) -> Dictionary:
	if not on(s) or not is_workshop_map(map_id) or slot < 1 or slot > SLOT_COUNT:
		return {}
	return _normalize_job(_peek_slots(s).get(slot_key(map_id, slot)), map_id)


static func _elapsed_sec(job: Dictionary, now := -1) -> int:
	if job.is_empty():
		return 0
	var t := now if now >= 0 else now_sec()
	var started := int(job.get("started_at", t))
	return maxi(0, t - started)  # 防系统时钟回拨：不扣负也不误清炉


static func completed_batches(job: Dictionary, now := -1) -> int:
	if job.is_empty():
		return 0
	var dur := maxi(1, int(job.get("duration", DURATION_SEC)))
	var total := maxi(1, int(job.get("total", 1)))
	return mini(total, int(_elapsed_sec(job, now) / dur))


static func ready_batches(job: Dictionary, now := -1) -> int:
	if job.is_empty():
		return 0
	var coll := maxi(0, int(job.get("collected", 0)))
	return maxi(0, completed_batches(job, now) - coll)


## P2-1：系统时钟回拨导致 started_at 落在将来时，改写成从此刻接着炼（保留已收份数）
static func _reanchor_slot(s: XState, map_id: int, slot: int, now := -1) -> Dictionary:
	var job := job_of(s, map_id, slot)
	if job.is_empty():
		return {}
	var t := now if now >= 0 else now_sec()
	if int(job.get("started_at", 0)) > t:
		var dur := maxi(1, int(job.get("duration", DURATION_SEC)))
		var coll := maxi(0, int(job.get("collected", 0)))
		var updated := job.duplicate()
		updated["started_at"] = maxi(1, t - coll * dur)
		_slots(s)[slot_key(map_id, slot)] = updated
		return updated
	return job


static func _reanchor_all(s: XState, now := -1) -> void:
	if not on(s):
		return
	for mid in MAPS:
		for slot in range(1, SLOT_COUNT + 1):
			_reanchor_slot(s, mid, slot, now)


static func pending_batches(job: Dictionary, now := -1) -> int:
	if job.is_empty():
		return 0
	var total := maxi(1, int(job.get("total", 1)))
	return maxi(0, total - maxi(completed_batches(job, now), int(job.get("collected", 0))))


## 距离下一份出炉还剩多少秒（全部完工时返回 0）
static func next_ready_sec(job: Dictionary, now := -1) -> int:
	if job.is_empty() or pending_batches(job, now) <= 0:
		return 0
	var dur := maxi(1, int(job.get("duration", DURATION_SEC)))
	var rem := dur - (_elapsed_sec(job, now) % dur)
	return rem if rem > 0 else dur


## 距离整炉全部出炉还剩多少秒
static func remaining_sec(job: Dictionary, now := -1) -> int:
	if job.is_empty():
		return 0
	var dur := maxi(1, int(job.get("duration", DURATION_SEC)))
	var total := maxi(1, int(job.get("total", 1)))
	var eff_elapsed := maxi(_elapsed_sec(job, now), int(job.get("collected", 0)) * dur)
	return maxi(0, total * dur - eff_elapsed)


static func is_ready(job: Dictionary, now := -1) -> bool:
	return ready_batches(job, now) > 0


static func _item_name(id: int) -> String:
	return str(XDB.rec("Items", id).get("name", "物品#%d" % id))


static func _inputs_text(rec: Dictionary, batches := 1) -> String:
	var parts := []
	for inp in rec.inputs:
		parts.append("%s×%d" % [_item_name(int(inp.id)), int(inp.count) * batches])
	return "＋".join(parts)


static func _fmt_time(sec: int) -> String:
	var s := maxi(0, sec)
	if s < 60:
		return "%d 秒" % s
	var mins := int(s / 60)
	var rem := s % 60
	if mins >= 60:
		var hrs := int(mins / 60)
		var m2 := mins % 60
		return "%d 小时" % hrs if m2 == 0 else "%d 小时 %d 分钟" % [hrs, m2]
	return "%d 分钟" % mins if rem == 0 else "%d 分 %d 秒" % [mins, rem]


## 现有行囊原料最多够投几份（受 cap 封顶，默认单炉上限 MAX_BATCH）
static func max_affordable(s: XState, recipe_key: String, cap := MAX_BATCH) -> int:
	if not on(s) or not RECIPES.has(recipe_key) or cap <= 0:
		return 0
	var rec: Dictionary = RECIPES[recipe_key]
	var limit := cap
	for inp in rec.inputs:
		var need := int(inp.count)
		if need <= 0:
			return 0
		var afford := int(s.item_count(int(inp.id)) / need)
		limit = mini(limit, afford)
	return maxi(0, limit)


static func empty_slots(s: XState, map_id: int) -> Array:
	var out := []
	if not on(s) or not is_workshop_map(map_id):
		return out
	for slot in range(1, SLOT_COUNT + 1):
		if job_of(s, map_id, slot).is_empty():
			out.append(slot)
	return out


static func can_start(s: XState, map_id: int, slot: int, recipe_key: String, batches := 1) -> Dictionary:
	if not on(s) or not is_workshop_map(map_id) or slot < 1 or slot > SLOT_COUNT:
		return {"ok": false, "reason": "invalid"}
	if batches < 1 or batches > MAX_BATCH:
		return {"ok": false, "reason": "bad_batches"}
	if not RECIPES.has(recipe_key) or int(RECIPES[recipe_key].map) != map_id:
		return {"ok": false, "reason": "bad_recipe"}
	if not job_of(s, map_id, slot).is_empty():
		return {"ok": false, "reason": "busy"}
	var rec: Dictionary = RECIPES[recipe_key]
	var missing := []
	for inp in rec.inputs:
		var iid := int(inp.id)
		var need := int(inp.count) * batches
		var have := s.item_count(iid)
		if have < need:
			missing.append("%s（需 %d，现有 %d）" % [_item_name(iid), need, have])
	if not missing.is_empty():
		return {"ok": false, "reason": "short", "missing": missing}
	return {"ok": true}


## 原子投料：先全量预检，再同步扣料并记账，绝不白扣
static func start_job(s: XState, map_id: int, slot: int, recipe_key: String, batches := 1) -> Dictionary:
	var chk := can_start(s, map_id, slot, recipe_key, batches)
	if not bool(chk.get("ok", false)):
		return chk
	var rec: Dictionary = RECIPES[recipe_key]
	for inp in rec.inputs:
		s.gain_item(int(inp.id), -int(inp.count) * batches)
	var entry := {
		"recipe": recipe_key,
		"started_at": now_sec(),
		"duration": int(rec.duration),
		"total": batches,
		"collected": 0,
	}
	_slots(s)[slot_key(map_id, slot)] = entry
	return {"ok": true, "job": entry}


## 管事一键投料：挑一种配方，把手头够投的份数均匀分满当前作坊所有空炉
static func bulk_start(s: XState, map_id: int, recipe_key: String) -> Dictionary:
	if not on(s) or not is_workshop_map(map_id):
		return {"ok": false, "reason": "invalid"}
	if not RECIPES.has(recipe_key) or int(RECIPES[recipe_key].map) != map_id:
		return {"ok": false, "reason": "bad_recipe"}
	var empties := empty_slots(s, map_id)
	if empties.is_empty():
		return {"ok": false, "reason": "no_empty"}
	var total := max_affordable(s, recipe_key, empties.size() * MAX_BATCH)
	var rec: Dictionary = RECIPES[recipe_key]
	if total <= 0:
		var missing := []
		for inp in rec.inputs:
			var iid := int(inp.id)
			var need := int(inp.count)
			var have := s.item_count(iid)
			if have < need:
				missing.append("%s（每份需 %d，现有 %d）" % [_item_name(iid), need, have])
		return {"ok": false, "reason": "short", "missing": missing}
	# 原子预检总原料，再一次性扣料写入各空炉
	for inp in rec.inputs:
		if s.item_count(int(inp.id)) < int(inp.count) * total:
			return {"ok": false, "reason": "short", "missing": []}
	for inp in rec.inputs:
		s.gain_item(int(inp.id), -int(inp.count) * total)
	var used := mini(empties.size(), total)
	var base := int(total / used)
	var rem := total % used
	var ts := now_sec()
	var slots_dict := _slots(s)
	for i in used:
		var slot := int(empties[i])
		var cnt := base + (1 if i < rem else 0)
		slots_dict[slot_key(map_id, slot)] = {
			"recipe": recipe_key,
			"started_at": ts,
			"duration": int(rec.duration),
			"total": cnt,
			"collected": 0,
		}
	return {
		"ok": true,
		"recipe": recipe_key,
		"total_batches": total,
		"slots_used": used,
		"min_per_slot": base,
		"max_per_slot": base + (1 if rem > 0 else 0),
		"max_duration": (base + (1 if rem > 0 else 0)) * int(rec.duration),
	}


## 收取单炉已炼好成品：炼好一份即可先取一份；按行囊剩余空间能收几份收几份，满包绝不吞货
static func collect_job(s: XState, map_id: int, slot: int) -> Dictionary:
	if not on(s):
		return {"ok": false, "reason": "off"}
	var job := _reanchor_slot(s, map_id, slot)
	if job.is_empty():
		return {"ok": false, "reason": "empty"}
	var rdy := ready_batches(job)
	if rdy <= 0:
		return {"ok": false, "reason": "pending", "remaining": next_ready_sec(job)}
	var rec: Dictionary = RECIPES[str(job.recipe)]
	var out_id := int(rec.output.id)
	var out_cnt := int(rec.output.count)
	if s.item_gain_blocked(out_id):
		return {"ok": false, "reason": "bag_full", "item_id": out_id, "count": out_cnt}
	var space := XState.item_max(out_id) - s.item_count(out_id)
	var take := mini(rdy, int(space / out_cnt))
	if take <= 0:
		return {"ok": false, "reason": "bag_full", "item_id": out_id, "count": out_cnt}
	s.gain_item(out_id, take * out_cnt)
	var new_collected := int(job.collected) + take
	var total := int(job.total)
	if new_collected >= total:
		_slots(s).erase(slot_key(map_id, slot))
	else:
		var updated := job.duplicate()
		updated["collected"] = new_collected
		_slots(s)[slot_key(map_id, slot)] = updated
	return {
		"ok": true,
		"item_id": out_id,
		"count": take * out_cnt,
		"batches": take,
		"name": _item_name(out_id),
		"left_ready": rdy - take,
		"left_pending": pending_batches(job),
		"partial_full": take < rdy,
	}


## 停炉撤回余下未炼完份数的原料：已炼好未取的份数原样保留在炉里，满包装不下退料则不撤回
static func cancel_job(s: XState, map_id: int, slot: int) -> Dictionary:
	if not on(s):
		return {"ok": false, "reason": "off"}
	var job := _reanchor_slot(s, map_id, slot)
	if job.is_empty():
		return {"ok": false, "reason": "empty"}
	var pend := pending_batches(job)
	if pend <= 0:
		return {"ok": false, "reason": "all_ready"}
	var rec: Dictionary = RECIPES[str(job.recipe)]
	for inp in rec.inputs:
		var iid := int(inp.id)
		var cnt := int(inp.count) * pend
		if s.item_gain_blocked(iid) or s.item_count(iid) + cnt > XState.item_max(iid):
			return {"ok": false, "reason": "bag_full", "item_id": iid}
	for inp in rec.inputs:
		s.gain_item(int(inp.id), int(inp.count) * pend)
	var comp := completed_batches(job)
	var coll := int(job.collected)
	if comp <= coll:
		_slots(s).erase(slot_key(map_id, slot))
	else:
		var updated := job.duplicate()
		updated["total"] = comp
		_slots(s)[slot_key(map_id, slot)] = updated
	return {
		"ok": true,
		"cancelled_batches": pend,
		"kept_ready": maxi(0, comp - coll),
		"refunded": rec.inputs,
	}


## 一键收货（跨三间作坊）：已炼好的份数一并收齐，装不下的暂留炉中
static func collect_all_ready(s: XState) -> Dictionary:
	var got := {}
	var full := 0
	var batches := 0
	var slots_touched := 0
	if not on(s):
		return {"collected": 0, "slots": 0, "items": got, "full": 0}
	for mid in MAPS:
		for slot in range(1, SLOT_COUNT + 1):
			var job := _reanchor_slot(s, mid, slot)
			if is_ready(job):
				var res := collect_job(s, mid, slot)
				if bool(res.get("ok", false)):
					batches += int(res.batches)
					slots_touched += 1
					var nm := str(res.name)
					got[nm] = int(got.get(nm, 0)) + int(res.count)
					if bool(res.get("partial_full", false)):
						full += 1
				elif str(res.get("reason", "")) == "bag_full":
					full += 1
	return {"collected": batches, "slots": slots_touched, "items": got, "full": full}


## 三间作坊当前可收取的总份数
static func ready_count(s: XState) -> int:
	if not on(s):
		return 0
	var n := 0
	for mid in MAPS:
		for slot in range(1, SLOT_COUNT + 1):
			n += ready_batches(job_of(s, mid, slot))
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
	_reanchor_all(s)
	var rdy := ready_count(s)
	var empties := empty_slots(s, cur_map).size()
	var first_label := "一键收货（可取 %d 份）" % rdy if rdy > 0 else "查看各坊炉火"
	var bulk_label := "一键投料（空炉 %d 座）" % empties if empties > 0 else "一键投料（无空炉）"
	var opts := [
		[first_label, ["all"]],
		[bulk_label, ["bulk"]],
	]
	for mid in MAPS:
		if mid != cur_map:
			opts.append(["去%s" % MAP_TITLES[mid], ["go", mid]])
	opts.append(["告辞", []])
	var labels := opts.map(func(o): return str(o[0]))
	var pick: int = await host.show_text_with_choices(
		"", 0,
		["\\n<%s>%s" % [MANAGER_NAME, str(MANAGER_GREETINGS.get(cur_map, ""))]],
		labels, labels.size() - 1
	)
	if pick < 0 or pick >= opts.size():
		return
	var act: Array = opts[pick][1]
	if act.is_empty():
		return
	var kind := str(act[0])
	if kind == "all":
		if rdy > 0:
			var res := collect_all_ready(s)
			var lines := []
			var parts := []
			for nm in res.items:
				parts.append("%s×%d" % [nm, int(res.items[nm])])
			if not parts.is_empty():
				lines.append("\\n<%s>炼好的都在这儿了：%s。" % [MANAGER_NAME, "、".join(parts)])
			if int(res.full) > 0:
				lines.append("行囊满了，还有 %d 炉没取完，腾出地方再来。" % int(res.full))
			if lines.is_empty():
				lines.append("\\n<%s>行囊满了，成品先留在炉里，腾出地方再来。" % MANAGER_NAME)
			await host.show_text("", 0, lines)
		else:
			await _show_overview(host, s)
	elif kind == "bulk":
		await _run_manager_bulk(host, s, cur_map)
	elif kind == "go":
		var target := int(act[1])
		if target != cur_map:
			await host.transfer(target, 2, 2, 4)


static func _run_manager_bulk(host, s: XState, cur_map: int) -> void:
	var empties := empty_slots(s, cur_map)
	if empties.is_empty():
		await host.show_text("", 0, ["\\n<%s>九座炉子都占着，等空出来再投料吧。" % MANAGER_NAME])
		return
	var keys: Array = MAP_RECIPES.get(cur_map, [])
	var page := 0
	var per_page := 5
	var max_cap := empties.size() * MAX_BATCH
	while true:
		var start_idx := page * per_page
		var slice := keys.slice(start_idx, mini(start_idx + per_page, keys.size()))
		var labels := []
		var actions := []
		for rk in slice:
			var r: Dictionary = RECIPES[str(rk)]
			var can_n := max_affordable(s, str(rk), max_cap)
			var tail := "可炼 %d 份" % can_n if can_n > 0 else "材料不足"
			labels.append("%s（%s，%s）" % [str(r.label), _inputs_text(r), tail])
			actions.append(["bulk", str(rk)])
		if keys.size() > per_page:
			if start_idx + per_page < keys.size():
				labels.append("下一页")
				actions.append(["page", page + 1])
			else:
				labels.append("上一页")
				actions.append(["page", 0])
		labels.append("返回")
		actions.append([])
		var pick: int = await host.show_text_with_choices(
			"", 0,
			["\\n<%s>还有 %d 座%s空着。选一种，我把材料平分到各炉。" % [MANAGER_NAME, empties.size(), str(FURNACE_NAMES.get(cur_map, "炉子"))]],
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
		var res := bulk_start(s, cur_map, rk)
		if bool(res.get("ok", false)):
			var r: Dictionary = RECIPES[rk]
			var min_p := int(res.min_per_slot)
			var max_p := int(res.max_per_slot)
			var per_txt := "每炉 %d 份" % min_p if min_p == max_p else "每炉 %d～%d 份" % [min_p, max_p]
			await host.show_text("", 0, [
				"\\n<%s>%d 份「%s」已分入 %d 座%s（%s），约 %s 后全部炼好。炼好的可以先取。" % [
					MANAGER_NAME, int(res.total_batches), str(r.label), int(res.slots_used),
					str(FURNACE_NAMES.get(cur_map, "炉子")), per_txt, _fmt_time(int(res.max_duration)),
				]
			])
		elif str(res.get("reason", "")) == "short":
			await host.show_text("", 0, ["\\n<%s>材料不足：%s。" % [MANAGER_NAME, "；".join(res.missing)]])
		elif str(res.get("reason", "")) == "no_empty":
			await host.show_text("", 0, ["\\n<%s>九座炉子都占着，等空出来再投料吧。" % MANAGER_NAME])
		return


static func _show_overview(host, s: XState) -> void:
	_reanchor_all(s)
	var summary := []
	for mid in MAPS:
		var busy := 0
		var rdy := 0
		var pend := 0
		for slot in range(1, SLOT_COUNT + 1):
			var job := job_of(s, mid, slot)
			if not job.is_empty():
				busy += 1
				rdy += ready_batches(job)
				pend += pending_batches(job)
		if busy == 0:
			summary.append("%s：九炉皆空" % MAP_TITLES[mid])
		else:
			var parts := []
			if rdy > 0:
				parts.append("炼好 %d 份" % rdy)
			if pend > 0:
				parts.append("在炼 %d 份" % pend)
			summary.append("%s：%d 炉在用（%s），%d 炉空着" % [MAP_TITLES[mid], busy, "、".join(parts), SLOT_COUNT - busy])
	await host.show_text("", 0, ["\\n<%s>" % MANAGER_NAME + "；".join(summary) + "。"])


static func _run_slot(host, s: XState, map_id: int, slot: int) -> void:
	var title := "%d号%s" % [slot, str(FURNACE_NAMES.get(map_id, "炉子"))]
	var job := _reanchor_slot(s, map_id, slot)
	if not job.is_empty():
		await _run_active_slot(host, s, map_id, slot, title, job)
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
			["\\n<%s>炉子空着，火已生好。要炼什么？每份约 %s。" % [title, _fmt_time(DURATION_SEC)]],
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
		var back := await _pick_batch_and_start(host, s, map_id, slot, title, rk)
		if not back:
			return


## 选份数并投料：返回 true 表示玩家选了「换一种」回到配方列表，false 表示本次交互结束
static func _pick_batch_and_start(host, s: XState, map_id: int, slot: int, title: String, rk: String) -> bool:
	var r: Dictionary = RECIPES[rk]
	var avail := max_affordable(s, rk)
	if avail <= 0:
		var chk := can_start(s, map_id, slot, rk, 1)
		await host.show_text("", 0, ["\\n<%s>材料不足：%s。" % [title, "；".join(chk.get("missing", []))]])
		return false
	var dur := int(r.duration)
	var out_cnt := int(r.output.count)
	var opt5 := "投 5 份（约 %s）" % _fmt_time(5 * dur) if avail >= 5 else "投 5 份（材料不足）"
	var labels := [
		"投 1 份（约 %s）" % _fmt_time(dur),
		opt5,
		"全投（共 %d 份，约 %s）" % [avail, _fmt_time(avail * dur)],
		"换一种",
	]
	var pick: int = await host.show_text_with_choices(
		"", 0,
		["\\n<%s>炼制「%s」：每份用 %s，得 %d 件，需 %s。现有材料够投 %d 份，要投几份？" % [
			title, str(r.label), _inputs_text(r), out_cnt, _fmt_time(dur), avail,
		]],
		labels, 3
	)
	if pick < 0 or pick == 3:
		return pick == 3
	var batches := 1 if pick == 0 else (5 if pick == 1 else avail)
	var res := start_job(s, map_id, slot, rk, batches)
	if bool(res.get("ok", false)):
		if batches == 1:
			await host.show_text("", 0, ["\\n<%s>材料已入炉，约 %s 后得「%s」×%d。" % [title, _fmt_time(dur), _item_name(int(r.output.id)), out_cnt]])
		else:
			await host.show_text("", 0, [
				"\\n<%s>材料已入炉，共 %d 份「%s」（可得 %d 件），每份约 %s，炼好的可以先取。" % [
					title, batches, str(r.label), batches * out_cnt, _fmt_time(dur),
				]
			])
	elif str(res.get("reason", "")) == "short":
		await host.show_text("", 0, ["\\n<%s>材料不足：%s。" % [title, "；".join(res.missing)]])
	return false


static func _run_active_slot(host, s: XState, map_id: int, slot: int, title: String, job: Dictionary) -> void:
	var rec: Dictionary = RECIPES[str(job.recipe)]
	var out_name := _item_name(int(rec.output.id))
	var out_cnt := int(rec.output.count)
	var rdy := ready_batches(job)
	var pend := pending_batches(job)
	if rdy > 0 and pend == 0:
		var pick: int = await host.show_text_with_choices(
			"", 0,
			["\\n<%s>%d 份「%s」（共 %d 件）全部炼好了。" % [title, rdy, out_name, rdy * out_cnt]],
			["开炉收货", "暂存炉中"], 1
		)
		if pick == 0:
			await _do_collect_msg(host, s, map_id, slot, title)
		return
	if rdy > 0 and pend > 0:
		var pick: int = await host.show_text_with_choices(
			"", 0,
			["\\n<%s>「%s」已炼好 %d 份（共 %d 件），还有 %d 份在炼，下一份约 %s 后出炉。" % [
				title, out_name, rdy, rdy * out_cnt, pend, _fmt_time(next_ready_sec(job)),
			]],
			["先收已炼好的（%d 份）" % rdy, "停炉，取回材料（%d 份）" % pend, "再等等"], 2
		)
		if pick == 0:
			await _do_collect_msg(host, s, map_id, slot, title)
		elif pick == 1:
			await _do_cancel_msg(host, s, map_id, slot, title)
		return
	# 尚无成品，正在烧制
	var prompt := ""
	if pend == 1:
		prompt = "\\n<%s>正炼「%s ×%d」，约 %s 后出炉。" % [title, out_name, out_cnt, _fmt_time(next_ready_sec(job))]
	else:
		prompt = "\\n<%s>正炼「%s」（共 %d 份），下一份约 %s 后出炉，全部炼好约需 %s。" % [
			title, out_name, pend, _fmt_time(next_ready_sec(job)), _fmt_time(remaining_sec(job)),
		]
	var pick: int = await host.show_text_with_choices("", 0, [prompt], ["再等等", "停炉，取回材料"], 0)
	if pick == 1:
		await _do_cancel_msg(host, s, map_id, slot, title)


static func _do_collect_msg(host, s: XState, map_id: int, slot: int, title: String) -> void:
	var res := collect_job(s, map_id, slot)
	if bool(res.get("ok", false)):
		var msg := "\\n<%s>已收下 %s ×%d。" % [title, str(res.name), int(res.count)]
		if int(res.get("left_ready", 0)) > 0:
			msg += "行囊满了，还有 %d 份留在炉里。" % int(res.left_ready)
		elif int(res.get("left_pending", 0)) > 0:
			msg += "还有 %d 份在炼。" % int(res.left_pending)
		await host.show_text("", 0, [msg])
	elif str(res.get("reason", "")) == "bag_full":
		await host.show_text("", 0, ["\\n<%s>行囊放不下了，腾出地方再来取。" % title])


static func _do_cancel_msg(host, s: XState, map_id: int, slot: int, title: String) -> void:
	var res := cancel_job(s, map_id, slot)
	if bool(res.get("ok", false)):
		var msg := "\\n<%s>炉火已熄，%d 份材料退回行囊。" % [title, int(res.cancelled_batches)]
		if int(res.get("kept_ready", 0)) > 0:
			msg += "炼好的 %d 份还在炉里，随时可取。" % int(res.kept_ready)
		await host.show_text("", 0, [msg])
	elif str(res.get("reason", "")) == "all_ready":
		await host.show_text("", 0, ["\\n<%s>这一炉刚好炼完，直接收货吧。" % title])
	elif str(res.get("reason", "")) == "bag_full":
		await host.show_text("", 0, ["\\n<%s>行囊放不下退回的材料，腾出地方再停炉。炉子还在烧。" % title])
