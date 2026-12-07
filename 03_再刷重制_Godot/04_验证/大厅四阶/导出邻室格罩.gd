extends SceneTree
## 大厅四阶卡 V1a：无头导出七张直连地图的格罩与门坐标到 adjacent_geometry.json。
## 只读生成后的地图与图块组 JSON，不加载贴图、不依赖渲染。
##
## 用法（在仓库根或 Godot 工程目录均可）：
##   03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy \
##     --user-data-dir /tmp/godot_v1a --path 03_再刷重制_Godot/01_Godot工程 \
##     -s ../04_验证/大厅四阶/导出邻室格罩.gd [-- --out <输出路径>]

const MAP_IDS := [18, 40, 132, 187, 195, 224, 225]
const FOREGROUND_MAPS := {18: true, 40: true, 132: true, 195: true, 224: true}
const A1_MAPS := {187: true, 195: true, 225: true}
const LOBBY_MAP_ID := 4
## 与 fest_lobby.gd:_patch_furniture() 同口径的庆典期出口迁位（Map004 事件 ID -> 迁位后的大厅格）。
const FEST_LOBBY_MOVED_EXITS := {
	70: [11, 5],
}
const TILE_SIZE := MVTiles.TILE_SIZE
const A1_SIZE := [768, 576]
const DATA_BASE := "res://modes/xiyou/generated/"

## 与 MVTilemap._build_chunks() 一致的水面格判定（供 V1b 直接复用同口径）：
## 仅看下层（upper=false），四层原始图块含 A1 且下层绘制列表 _water_split > 0。
static func water_at(tm, x: int, y: int) -> bool:
	if not (MVTiles.is_a1(tm.tile(x, y, 0)) or MVTiles.is_a1(tm.tile(x, y, 1))
			or MVTiles.is_a1(tm.tile(x, y, 2)) or MVTiles.is_a1(tm.tile(x, y, 3))):
		return false
	return _water_split(tm._tiles_at(x, y)) > 0


## 与 MVTilemap._water_split() 同口径（mv_tilemap.gd:142-147）。
static func _water_split(ids: Array) -> int:
	for i in range(ids.size() - 1, -1, -1):
		var id: int = int(ids[i])
		if id > 0 and id < 10000 and MVTiles.is_a1(id):
			return i + 1
	return 0


## 与 MVTilemap._tiles_at() 一致的上层可见图块判定（upper=true）。
static func has_upper_tile(tm_upper, x: int, y: int) -> bool:
	for id in tm_upper._tiles_at(x, y):
		if MVTiles.is_visible(int(id)):
			return true
	return false


func _initialize() -> void:
	var out_path := _resolve_out_path()
	var payload := _build_payload()
	if payload.is_empty():
		quit(1)
		return
	var json_text := JSON.stringify(payload, "  ", false) + "\n"
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		push_error("无法写入导出文件：%s（错误码 %d）" % [out_path, FileAccess.get_open_error()])
		quit(1)
		return
	f.store_string(json_text)
	f.close()
	print("导出完成：%s（%d 张地图，%d 字节）" % [out_path, MAP_IDS.size(), json_text.to_utf8_buffer().size()])
	quit(0)


func _load_json(rel_path: String) -> Variant:
	var full := DATA_BASE + rel_path
	if not FileAccess.file_exists(full):
		push_error("缺少生成数据文件：%s" % full)
		return null
	var text := FileAccess.get_file_as_string(full)
	var parsed = JSON.parse_string(text)
	if parsed == null:
		push_error("JSON 解析失败：%s" % full)
	return parsed


func _resolve_out_path() -> String:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size():
			return args[i + 1]
	var project_dir := ProjectSettings.globalize_path("res://").rstrip("/")
	return project_dir.get_base_dir().path_join("04_验证/大厅四阶/adjacent_geometry.json")


func _make_tilemap(mv_tilemap_cls, map_id: int, map_data: Dictionary, flags: Array, upper_layer: bool):
	var tm = mv_tilemap_cls.new()
	tm.map = map_data
	tm.upper = upper_layer
	tm.width = int(map_data.width)
	tm.height = int(map_data.height)
	tm.data = map_data.data
	var scroll := int(map_data.get("scrollType", 0))
	tm.loop_x = scroll == 2 or scroll == 3
	tm.loop_y = scroll == 1 or scroll == 3
	tm.flags = flags
	tm.open_cells = mv_tilemap_cls.opened_cells(map_id, map_data)
	return tm


func _extract_lobby_exits(map004: Dictionary) -> Dictionary:
	var by_target := {}
	for mid in MAP_IDS:
		by_target[mid] = []
	var seen := {}
	var events: Array = map004.get("events", [])
	for ev in events:
		if not (ev is Dictionary):
			continue
		var ev_id := int(ev.get("id", 0))
		var ex := int(ev.get("x", 0))
		var ey := int(ev.get("y", 0))
		for page in ev.get("pages", []):
			if not (page is Dictionary):
				continue
			for cmd in page.get("list", []):
				if not (cmd is Dictionary) or int(cmd.get("code", 0)) != 201:
					continue
				var params: Array = cmd.get("parameters", [])
				if params.size() < 4 or int(params[0]) != 0:
					continue
				var target_id := int(params[1])
				if not by_target.has(target_id):
					continue
				var tx := int(params[2])
				var ty := int(params[3])
				var key := "%d:%d:%d:%d:%d:%d" % [target_id, ev_id, ex, ey, tx, ty]
				if seen.has(key):
					continue
				seen[key] = true
				by_target[target_id].append({
					"event_id": ev_id,
					"lobby_cell": [ex, ey],
					"entry_cell": [tx, ty],
				})
				if FEST_LOBBY_MOVED_EXITS.has(ev_id):
					var moved_cell: Array = FEST_LOBBY_MOVED_EXITS[ev_id]
					var fx := int(moved_cell[0])
					var fy := int(moved_cell[1])
					var fkey := "%d:%d:%d:%d:%d:%d" % [target_id, ev_id, fx, fy, tx, ty]
					if not seen.has(fkey):
						seen[fkey] = true
						by_target[target_id].append({
							"event_id": ev_id,
							"lobby_cell": [fx, fy],
							"entry_cell": [tx, ty],
							"variant": "festival",
						})
	for mid in MAP_IDS:
		by_target[mid].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a.event_id) != int(b.event_id):
				return int(a.event_id) < int(b.event_id)
			if int(a.entry_cell[1]) != int(b.entry_cell[1]):
				return int(a.entry_cell[1]) < int(b.entry_cell[1])
			if int(a.entry_cell[0]) != int(b.entry_cell[0]):
				return int(a.entry_cell[0]) < int(b.entry_cell[0])
			if int(a.lobby_cell[1]) != int(b.lobby_cell[1]):
				return int(a.lobby_cell[1]) < int(b.lobby_cell[1])
			return int(a.lobby_cell[0]) < int(b.lobby_cell[0])
		)
	return by_target


func _extract_return_doors(map_data: Dictionary) -> Array:
	var out: Array = []
	var seen := {}
	for ev in map_data.get("events", []):
		if not (ev is Dictionary):
			continue
		var ev_id := int(ev.get("id", 0))
		var rx := int(ev.get("x", 0))
		var ry := int(ev.get("y", 0))
		for page in ev.get("pages", []):
			if not (page is Dictionary):
				continue
			for cmd in page.get("list", []):
				if not (cmd is Dictionary) or int(cmd.get("code", 0)) != 201:
					continue
				var params: Array = cmd.get("parameters", [])
				if params.size() < 4 or int(params[0]) != 0:
					continue
				if int(params[1]) != LOBBY_MAP_ID:
					continue
				var lx := int(params[2])
				var ly := int(params[3])
				var key := "%d:%d:%d:%d:%d" % [ev_id, rx, ry, lx, ly]
				if seen.has(key):
					continue
				seen[key] = true
				out.append({
					"event_id": ev_id,
					"return_cell": [rx, ry],
					"lobby_cell": [lx, ly],
				})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.return_cell[0]) != int(b.return_cell[0]):
			return int(a.return_cell[0]) < int(b.return_cell[0])
		if int(a.return_cell[1]) != int(b.return_cell[1]):
			return int(a.return_cell[1]) < int(b.return_cell[1])
		return int(a.event_id) < int(b.event_id)
	)
	return out


## 按地图图块与 open_cells 判通行（不看玩家配置里的「穿墙」开关 cq）。
static func _is_passable_raw(tm, x: int, y: int, d: int) -> bool:
	if x < 0 or y < 0 or x >= int(tm.width) or y >= int(tm.height):
		return false
	if not tm.open_cells.is_empty() and tm.open_cells.has(Vector2i(x, y)):
		return true
	return tm.check_passage(x, y, (1 << (d / 2 - 1)) & 0x0f)


## 原图涉水格是否有可踩原支撑（任一方向在原图块上可通行，即非纯不可踩 A1）。
static func _has_original_water_support(tm, x: int, y: int) -> bool:
	return (_is_passable_raw(tm, x, y, 2) or _is_passable_raw(tm, x, y, 4)
			or _is_passable_raw(tm, x, y, 6) or _is_passable_raw(tm, x, y, 8))


func _bfs_walkable(tm, starts: Array) -> Dictionary:
	var visited := {}
	var queue: Array[Vector2i] = []
	for s in starts:
		var v := Vector2i(int(s[0]), int(s[1]))
		if v.x >= 0 and v.y >= 0 and v.x < int(tm.width) and v.y < int(tm.height) and not visited.has(v):
			visited[v] = true
			queue.append(v)
	var dirs := [
		[2, Vector2i(0, 1), 8],
		[4, Vector2i(-1, 0), 6],
		[6, Vector2i(1, 0), 4],
		[8, Vector2i(0, -1), 2],
	]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		for item in dirs:
			var d: int = item[0]
			var delta: Vector2i = item[1]
			var rev: int = item[2]
			var nxt := cur + delta
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= int(tm.width) or nxt.y >= int(tm.height):
				continue
			if visited.has(nxt):
				continue
			if _is_passable_raw(tm, cur.x, cur.y, d) and _is_passable_raw(tm, nxt.x, nxt.y, rev):
				visited[nxt] = true
				queue.append(nxt)
	return visited


func _unique_sorted_cells(raw_cells: Array) -> Array:
	var seen := {}
	var out: Array = []
	for c in raw_cells:
		var k := "%d,%d" % [int(c[0]), int(c[1])]
		if not seen.has(k):
			seen[k] = true
			out.append([int(c[0]), int(c[1])])
	out.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[1]) != int(b[1]):
			return int(a[1]) < int(b[1])
		return int(a[0]) < int(b[0])
	)
	return out


func _build_payload() -> Dictionary:
	var mv_tilemap_cls = load("res://modes/xiyou/map/mv_tilemap.gd")
	if mv_tilemap_cls == null:
		push_error("加载 MVTilemap 脚本失败")
		return {}
	var map004 = _load_json("maps/Map%03d.json" % LOBBY_MAP_ID)
	var tilesets = _load_json("db/Tilesets.json")
	if not (map004 is Dictionary) or not (tilesets is Array):
		push_error("读取 Map004 或 Tilesets 失败")
		return {}
	var lobby_exits := _extract_lobby_exits(map004)
	var map_order: Array = []
	var maps_dict := {}
	for mid in MAP_IDS:
		var key := "Map%03d" % mid
		map_order.append(key)
		var map_data = _load_json("maps/Map%03d.json" % mid)
		if not (map_data is Dictionary):
			push_error("读取 %s 失败" % key)
			return {}
		var ts_id := int(map_data.tilesetId)
		var ts: Dictionary = tilesets[ts_id] if ts_id >= 0 and ts_id < tilesets.size() and tilesets[ts_id] is Dictionary else {}
		var flags: Array = ts.get("flags", [])
		var lower = _make_tilemap(mv_tilemap_cls, mid, map_data, flags, false)
		var upper = _make_tilemap(mv_tilemap_cls, mid, map_data, flags, true)
		var w := int(lower.width)
		var h := int(lower.height)

		var exits: Array = lobby_exits[mid]
		var entry_cells_raw: Array = []
		for ex in exits:
			entry_cells_raw.append(ex.entry_cell)
		var entry_cells := _unique_sorted_cells(entry_cells_raw)

		var return_doors := _extract_return_doors(map_data)
		var return_cells_raw: Array = []
		for rd in return_doors:
			return_cells_raw.append(rd.return_cell)
		var return_cells := _unique_sorted_cells(return_cells_raw)

		var walked := _bfs_walkable(lower, entry_cells)
		var walk_rows: Array = []
		for y in range(h):
			var row := ""
			for x in range(w):
				row += "#" if walked.has(Vector2i(x, y)) else "."
			walk_rows.append(row)

		var events: Array = []
		var event_cell_set := {}
		for ev in map_data.get("events", []):
			if not (ev is Dictionary):
				continue
			var eid := int(ev.get("id", 0))
			var ex := int(ev.get("x", 0))
			var ey := int(ev.get("y", 0))
			events.append([eid, ex, ey])
			event_cell_set[Vector2i(ex, ey)] = true
		events.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))

		var water_cells: Array = []
		var water_walk_cells: Array = []
		var water_event_cells: Array = []
		var water_support_cells: Array = []
		var upper_cells: Array = []
		for y in range(h):
			for x in range(w):
				var v := Vector2i(x, y)
				if water_at(lower, x, y):
					water_cells.append([x, y])
					if walked.has(v):
						water_walk_cells.append([x, y])
					if event_cell_set.has(v):
						water_event_cells.append([x, y])
					if _has_original_water_support(lower, x, y):
						water_support_cells.append([x, y])
				if has_upper_tile(upper, x, y):
					upper_cells.append([x, y])

		lower.free()
		upper.free()

		maps_dict[key] = {
			"map_id": mid,
			"size": {
				"tiles": [w, h],
				"pixels": [w * TILE_SIZE, h * TILE_SIZE],
			},
			"layers": {
				"foreground": FOREGROUND_MAPS.has(mid),
				"a1": A1_MAPS.has(mid),
			},
			"walk_rows": walk_rows,
			"events": events,
			"doors": {
				"lobby_exits": exits,
				"entry_cells": entry_cells,
				"return_doors": return_doors,
				"return_cells": return_cells,
			},
			"water_cells": water_cells,
			"water_walk_cells": water_walk_cells,
			"water_event_cells": water_event_cells,
			"water_support_cells": water_support_cells,
			"upper_cells": upper_cells,
		}

	return {
		"schema": "adjacent_geometry_v1",
		"tile_size": TILE_SIZE,
		"a1_size": A1_SIZE,
		"map_order": map_order,
		"maps": maps_dict,
	}
