class_name XSaveScene
extends Control
## 存档／读档页（正式 YEP_SaveCore＋SaveHistory_FullData 的 Scene_File：标题「旧的回忆」是读档模式 Scene_Load，
## 一键存档还没存过档时打开存档模式 Scene_Save）。按正式 v0.28 运行时读数复现（tests/fixtures/save_page_oracle.json，
## 截图 04_验证/本地结果/原版参照/存读档页/）：
## - 帮助 (0,0,1280,100)：两行说明窗，文字 (6,0)；选格时「请选择一个文件插槽。」，操作窗里随选中项换说明。
## - 列表 (0,100,240,620)：30 格、行高 36、可见 16 行；图标 907（有档）／905（空）在 (2,y+2)，「文件 N」x 36 宽 180，
##   空格整行半透明。读档模式初始选最近保存的一格（按存档时间），存档模式选最近存读的一格；首行为选中行上两行。
## - 操作 (240,100,1040,64)：读取／保存／删除横排三格（宽 329、间距 12，文字居中）。读取＝这格是有效存档，
##   保存＝存档模式，删除＝这格有文件。列表确定后激活操作窗，读档模式停在读取、存档模式停在保存；未激活不画光标。
## - 信息 (240,164,1040,556)，内容 1012×528：顶上游戏名（居中）；队伍前 5 格每格宽 202：头像 (列×202＋29, 36)、
##   名字 y 180、「Lv 等级」y 216（字号 20）；数据两列（宽 506，右边留 6）从 y 252 起每行 36、底 #202040 不透明度 160：
##   左列 地点（居中）、保存次数、游戏时间、「精魂:」金钱、变量 20、变量 206（名字字号 20、下移 3，值右对齐），
##   右列 存档容量（O-042：实际文件大小，见 file_size）。空格只画整块暗底与居中的「空」（系统色）。
## - 确认 (居中，宽＝说明宽＋40，高 136)：说明 (6,0)，「是／否」两行居中；读取总要确认，保存在这格已有档时确认，删除确认。
## 保存次数取存档的 saveCount（XState.save_count，XSave.save 写盘前加 1；旧档没有这一项按 0）。
## T292 新界面（天启篇，XUiSkin.on() 且 XSkinSavePage.ENABLED 时）：同一套状态，换成左列表＋右大牌画（XSkinSavePage）；
## 标题「旧的回忆」还没有当前存档，由 entry.gd 传 use_skin（天启篇新标题传真、重制版旧标题传假）。新皮肤关着时下面一行不变。

signal closed
signal loaded

const HELP_RECT := Rect2(0, 0, 1280, 100)
const LIST_RECT := Rect2(0, 100, 240, 620)
const ACTION_RECT := Rect2(240, 100, 1040, 64)
const INFO_RECT := Rect2(240, 164, 1040, 556)
const LH := 36.0
const ACTIONS := [["读取", "load"], ["保存", "save"], ["删除", "delete"]]
const COL_W := 202.0
const DATA_Y := 252.0
const FACE_TOP := 36.0
const DARK_ALPHA := 160.0 / 255.0

var mode := "load"                  # load / save
var _phase := "list"                # list / action / confirm
var index := 0
var top := 0
var act := 0
var confirm_index := 0
var confirm_text := ""
## 提示框（notice）的标题：空＝存档校验失败那条（新界面照旧画校验失败标题）；T627 限格提示传「无法保存」
var notice_title := ""
var help_text := ""
var help_win: XMVWindow
var list_win: XMVWindow
var action_win: XMVWindow
var info_win: XMVWindow
var confirm_win: XMVWindow
var confirm_back: Control
var confirm_background: Control
var _cache := {}                    # 格 → 读出的存档字典（无效为 null）
var _failed := {}                   # 格 → 存档校验失败（XSaveSeal：被改过或坏了；原文件留着）
var dark_rects: Array = []          # 信息窗最近一次画的暗底（测试核对用）
## T292：null＝按 XUiSkin.on() 定（地图、菜单里打开）；标题「旧的回忆」由打开它的地方传 true／false
var use_skin = null
var skin: XSkinSavePage


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	var op := XUI.MENU_WINDOW_OPACITY
	help_win = XMVWindow.make(self, HELP_RECT, op, _paint_help)
	list_win = XMVWindow.make(self, LIST_RECT, op, _paint_list)
	action_win = XMVWindow.make(self, ACTION_RECT, op, _paint_action)
	info_win = XMVWindow.make(self, INFO_RECT, op, _paint_info)
	# MV WindowLayer 会清掉确认窗矩形内下层窗口的内容；保留菜单底图，避免头像透过确认框。
	confirm_back = Control.new()
	confirm_back.clip_contents = true
	confirm_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(confirm_back)
	confirm_background = get_child(0).duplicate()
	confirm_back.add_child(confirm_background)
	confirm_background.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	confirm_win = XMVWindow.make(self, Rect2(0, 0, 300, 136), op, _paint_confirm)
	confirm_win.visible = false
	for w in [list_win, action_win, confirm_win]:
		w.canvas.blink = true
	index = first_index()
	top = clampi(index - 2, 0, maxi(0, XSave.SLOTS - page_rows()))
	help_text = str(XDB.plugin("YEP_SaveCore").get("Select Help", "请选择一个文件插槽。"))
	if skin_wanted():
		act = 0 if mode == "load" else 1   # 新页列表上就亮着默认那枚按钮
		skin = XSkinSavePage.new(self, get_parent() is XMenu)
		add_child(skin)
	_refresh()


## T292：建不建新页（回退开关 XSkinSavePage.ENABLED；标题进来看 use_skin，其余看 XUiSkin.on()）
func skin_wanted() -> bool:
	if not XSkinSavePage.ENABLED:
		return false
	if use_skin != null:
		return bool(use_skin)
	return XUiSkin.on()


func plugin(key: String, def := "") -> String:
	return str(XDB.plugin("YEP_SaveCore").get(key, def))


func page_rows() -> int:
	return floori((LIST_RECT.size.y - XMVWindow.PADDING * 2) / LH)


# ---- 数据 ----
## 这格的存档（有效才返回字典）
func data(slot: int):
	if not _cache.has(slot):
		var d = null
		_failed.erase(slot)
		if XSave.exists(slot):
			var r := XSave.read_file(XSave.path(slot))
			_failed[slot] = str(r.status) == "failed"
			d = XSave._parse(r.text)
			if not XSave.valid_data(d):
				d = null
		_cache[slot] = d
	return _cache[slot]


## 这格存档校验失败（D28）：列表、信息窗标「存档校验失败」，读取弹提示
func seal_failed(slot: int) -> bool:
	data(slot)
	return bool(_failed.get(slot, false))


func slot() -> int:
	return index + 1


## Scene_Load：最近保存的一格（按存档时间）；Scene_Save：最近存读的一格
func first_index() -> int:
	if mode == "save":
		return maxi(0, XSave.current_slot - 1)
	var best := 0
	var best_at := ""
	for i in range(1, XSave.SLOTS + 1):
		var d = data(i)
		# savedAt 只到秒：同一秒存的几格取编号大的（正式版用毫秒时间戳）
		if d != null and str(d.get("savedAt", "")) >= best_at:
			best_at = str(d.get("savedAt", ""))
			best = i - 1
	return best


func action_enabled(i: int) -> bool:
	match str(ACTIONS[i][1]):
		"load":
			return data(slot()) != null or seal_failed(slot())
		"save":
			return mode == "save" and not XTianqiZhengdaoWipe.save_blocked(XState.current, slot())  # T627：证道局别的格「保存」灰掉
		_:
			return XSave.exists(slot())


# ---- 刷新与绘制 ----
func _refresh() -> void:
	confirm_back.visible = confirm_win.visible
	confirm_back.position = confirm_win.position
	confirm_back.size = confirm_win.size
	confirm_background.position = -confirm_back.position
	confirm_background.size = size
	list_win.up_arrow = top > 0
	list_win.down_arrow = top + page_rows() < XSave.SLOTS
	for w in [help_win, list_win, action_win, info_win, confirm_win]:
		w.refresh()
	if skin != null:
		skin.sync()   # 新界面：旧窗口都藏起来，按状态重画新页


func _paint_help(c: XMVCanvas) -> void:
	var t := XMVText.new(XMVText.convert_escapes(help_text), 6, 0, c.size.x - 12)
	t.run()
	XMVText.paint(c, t.glyphs)


func _paint_list(c: XMVCanvas) -> void:
	for i in range(top, mini(XSave.SLOTS, top + page_rows())):
		var y := (i - top) * LH
		if i == index:
			c.cursor(Rect2(0, y, c.size.x, LH), _phase == "list")
		var valid := data(i + 1) != null
		var a := 1.0 if valid else XUI.DIM.a
		c.icon(int(plugin("Saved Icon" if valid else "Empty Icon", "0")), 2, y + 2, a)
		c.text("%s %d" % [str(XDB.system().get("terms", {}).get("messages", {}).get("file", "文件")), i + 1], 36, y, 180, "left", XUI.TEXT, XUI.FONT_SIZE, LH, a)
		if seal_failed(i + 1):
			c.text(XSaveSeal.FAIL_TEXT, 36, y, c.size.x - 40, "right", XUI.DEATH, 18, LH)
		var line := save_line(data(i + 1))
		if line != "" and c.is_inside_tree():   # 天启篇选过线的档：这一格右边一道本线颜色（四线设计稿 v0.4 第 2.1 节第 6 步；XTianqiLook.SAVE_COLOR）
			c.draw_rect(Rect2(c.size.x - 8, y + 6, 4, LH - 12), XTianqiLook.main_color(line))
		var dg := XTianqiTitles.save_designation(data(i + 1))  # T845：天启档左列表行尾显示佩戴称号（西游档返空，零改动）
		if not dg.is_empty():
			var dcol: Color = Color("#ffd447") if bool(dg.get("zhengdao", false)) else (dg.color as Color)
			c.text(str(dg.name), 102, y, c.size.x - 114, "right", dcol, 14, LH)


func action_rect(i: int) -> Rect2:
	var w := floorf((ACTION_RECT.size.x - XMVWindow.PADDING * 2 - 12.0 * 2) / 3.0)
	return Rect2(i * (w + 12.0), 0, w, LH)


func _paint_action(c: XMVCanvas) -> void:
	for i in range(ACTIONS.size()):
		var r := action_rect(i)
		if _phase in ["action", "confirm", "notice"] and i == act:
			c.cursor(r, _phase == "action")
		c.text(plugin(["Load Command", "Save Command", "Delete Command"][i], ACTIONS[i][0]), r.position.x + 6, 0, r.size.x - 12, "center",
			XUI.TEXT, XUI.FONT_SIZE, LH, 1.0 if action_enabled(i) else XUI.DIM.a)


func _dark(c: XMVCanvas, r: Rect2) -> void:
	dark_rects.append(Rect2(r.position + Vector2.ONE, r.size - Vector2(2, 2)))
	if not c.is_inside_tree():
		return   # 测试用的记录画布
	c.draw_rect(Rect2(r.position + Vector2.ONE, r.size - Vector2(2, 2)), Color(XUI.GAUGE_BACK, DARK_ALPHA))


func _paint_info(c: XMVCanvas) -> void:
	dark_rects = []
	var d = data(slot())
	var w := c.size.x
	if d == null:
		# drawInvalidText：没有存档信息时整块暗底＋「空」；校验失败的档写「存档校验失败」和原文件留着的说明
		_dark(c, Rect2(0, 0, w, c.size.y))
		if seal_failed(slot()):
			c.text(XSaveSeal.FAIL_TEXT, 0, floorf(c.size.y / 2.0) - LH, w, "center", XUI.SYSTEM, XUI.FONT_SIZE, LH)
			c.text(XSaveSeal.FAIL_HINT, 0, floorf(c.size.y / 2.0), w, "center", XUI.TEXT, 20, LH)
			return
		c.text(plugin("Empty Game Text", "空"), 0, floorf((c.size.y - LH) / 2.0), w, "center", XUI.SYSTEM, XUI.FONT_SIZE, LH)
		return
	c.text(str(XDB.system().get("gameTitle", "")), 0, 0, w, "center", XUI.TEXT, XUI.FONT_SIZE, LH)
	var cols := XState.MAX_BATTLE_MEMBERS
	var dw := floorf(w / cols)
	var party: Array = d.party
	for i in range(mini(cols, party.size())):
		var id := int(party[i])
		var rec := XTianqiFukong.actor_rec_for(id, XSave._is_tianqi_data(d), XDB.rec("Actors", id))
		var row: Dictionary = d.actors.get(str(id), {})
		c.face(str(rec.get("faceName", "")), int(rec.get("faceIndex", 0)), i * dw, FACE_TOP, dw, 144)
		c.text(XTextFix.actor_name_in(id, XSave._is_tianqi_data(d), str(rec.get("name", ""))), i * dw, 180, dw, "center", XUI.TEXT, 20, LH)  # 按存档自己的档位取名（T562 P2-1）
		var lv_text := "\\c[16]%s \\c[0]%s" % [str(XDB.system().get("terms", {}).get("basic", ["", "", "Lv"])[1] if XDB.system().get("terms", {}).get("basic", []).size() > 1 else "Lv"), XMenu._group(int(row.get("level", 1)))]
		var t := XMVText.new(XMVText.convert_escapes(lv_text), 0, 0, dw, 20)
		t.run()
		var tw := _width(t.glyphs)
		XMVText.paint(c, t.glyphs, i * dw + floorf(maxf(0, dw - tw) / 2.0), 216)
	# 数据两列：左列地点等，右列存档容量
	var cw := floorf(w / 2.0)
	var left := ["location", "save count", "playtime", "gold count", "variable 20", "variable 206"]
	var canvas_font := c.font
	if not XSave._is_tianqi_data(d):
		c.font = GameFont.xiyou()
	for i in range(left.size()):
		_data_row(c, d, str(left[i]), 0, DATA_Y + i * LH, cw - 6)
	c.font = canvas_font
	_data_row(c, d, "file size", cw, DATA_Y, cw - 6)
	var line := save_line(d)
	if line != "":
		var l := XTianqi.line_info(line)
		var y := DATA_Y + LH
		_dark(c, Rect2(cw, y, cw - 6, LH))
		if c.is_inside_tree():
			c.draw_rect(Rect2(cw + 1, y + 1, 4, LH - 2), XTianqiLook.main_color(line))
		c.text("天启之路", cw + 12, y, cw - 30, "left", XUI.SYSTEM, 20, LH)
		c.text("%s·%s%s" % [str(l.get("name", "")), str(l.get("knight", "")), clear_mark(d, line) + XTianqiWeakClear.save_mark(d)], cw, y, cw - 12, "right", XTianqiLook.main_color(line), 20, LH)
	var dg := XTianqiTitles.save_designation(d)  # T845：天启档右信息窗显示佩戴称号（西游档返空，零改动）
	if not dg.is_empty():
		var dy := DATA_Y + (2.0 if line != "" else 1.0) * LH
		var dcol: Color = Color("#ffd447") if bool(dg.get("zhengdao", false)) else (dg.color as Color)
		_dark(c, Rect2(cw, dy, cw - 6, LH))
		if c.is_inside_tree():
			c.draw_rect(Rect2(cw + 1, dy + 1, 4, LH - 2), dcol)
		c.text(XTianqiTitles.SAVE_LABEL, cw + 12, dy, cw - 30, "left", XUI.SYSTEM, 20, LH)
		if int(dg.get("icon", 0)) > 0:
			c.icon(int(dg.icon), cw + 74, dy + 2)
		c.text(str(dg.name), cw + 110, dy, cw - 122, "right", dcol, 20, LH)


## 这一档通关过本线（36 层打赢骑士，XTianqiLine.run_final 记 flags.tianqi.reincarnate；字段名沿用旧的「可轮回」）
static func can_reincarnate(d) -> bool:
	return d is Dictionary and d.get("flags", {}).get("tianqi", {}) is Dictionary and bool(d.flags.tianqi.get("reincarnate", false))


## 读档界面线名后面的通关标记：「　已清除异化·战争线」（Kyo 11-14 由「可轮回」改名；只改显示，旧档照常显示新名字）；没通关为空串
static func clear_mark(d, line: String) -> String:
	return "　" + XTianqiLine.clear_title(line) if can_reincarnate(d) else ""


## 天启篇存档选的线（开关关掉、不是天启篇存档、没选线为空串）
static func save_line(d) -> String:
	return XTianqiLook.line_of_save(d) if XTianqiLook.SAVE_COLOR else ""


static func _width(glyphs: Array) -> float:
	var r := 0.0
	for g in glyphs:
		r = maxf(r, float(g.x) + float(g.get("w", 32.0 if g.has("icon") else 0.0)) + (4.0 if g.has("icon") else 0.0))
	return r


func _data_row(c: XMVCanvas, d: Dictionary, kind: String, dx: float, dy: float, dw: float) -> void:
	_dark(c, Rect2(dx, dy, dw, LH))
	var x := dx + 6
	var tw := dw - 12
	match kind:
		"location":
			var name := str(XDB.map(int(d.mapId)).get("displayName", ""))
			if name == "":
				name = str(XDB.rec("MapInfos", int(d.mapId)).get("name", ""))
			c.text(name, x, dy, tw, "center", XUI.TEXT, 20, LH)
		"save count":
			c.text(plugin("Save Count", "保存次数"), x, dy, tw, "left", XUI.SYSTEM, 20, LH)
			c.text(XMenu._group(int(d.get("saveCount", 0))), x, dy, tw, "right", XUI.TEXT, 20, LH)
		"playtime":
			c.text(plugin("Playtime", "游戏时间"), x, dy, tw, "left", XUI.SYSTEM, 20, LH)
			c.text(playtime(float(d.playSeconds)), x, dy, tw, "right", XUI.TEXT, 20, LH)
		"gold count":
			c.text(plugin("Gold Count", "%1:").replace("%1", str(XDB.system().get("currencyUnit", ""))), x, dy, tw, "left", XUI.SYSTEM, 20, LH)
			c.text(XXiyouNumber.grouped(int(d.gold), XSave._is_tianqi_data(d)), x, dy, tw, "right", XUI.TEXT, 20, LH)
		"variable 20", "variable 206":
			var id := int(kind.get_slice(" ", 1))
			var vname := RegEx.create_from_string("<<(.*?)>>").sub(str(XDB.system().variables[id]), "")
			var t := XMVText.new(XMVText.convert_escapes("\\c[16]" + vname), x, dy + 3, tw, 20)
			t.run()
			XMVText.paint(c, t.glyphs)
			var value := int(d.variables.get(str(id), 0))
			var number := XXiyouNumber.grouped(value, XSave._is_tianqi_data(d)) if id == XState.ECO_SCORE_VAR else XMenu._group(value)
			c.text(number, x, dy, tw, "right", XUI.TEXT, 20, LH)
		"file size":
			c.text(plugin("File Size", "存档容量：%1KB").get_slice("：", 0) + "：" + file_size(slot()), x, dy, tw, "center", XUI.TEXT, 20, LH)


## $gameSystem.playtimeText：时:分:秒 各两位
static func playtime(sec: float) -> String:
	var s := floori(sec)
	return "%02d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]


## 存档容量。O-042：正式 drawFileSize 把 encodeURI(存档字符串) 里 %XX 的个数当字节数（只数非 ASCII、空格、引号等要转义的
## 字节），并不是存档大小；Godot 默认显示实际存档文件大小（B／KB／MB 一位小数）。REAL_FILE_SIZE 设 false 恢复原版算法。
static var REAL_FILE_SIZE := true
const URI_KEEP := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789;,/?:@&=+$-_.!~*'()#"

static func file_size(slot_no: int) -> String:
	var bytes := 0
	if REAL_FILE_SIZE:
		var f := FileAccess.open(XSave.path(slot_no), FileAccess.READ)
		if f == null:
			return "0B"
		bytes = f.get_length()
		f.close()
	else:
		for ch in XSaveSeal.read_text(XSave.path(slot_no)):
			if not URI_KEEP.contains(ch):
				bytes += ch.to_utf8_buffer().size()
	if bytes < 1024:
		return "%dB" % bytes
	if bytes < 1048576:
		return "%.1fKB" % (bytes / 1024.0)
	return "%.1fMB" % (bytes / 1048576.0)


func _paint_confirm(c: XMVCanvas) -> void:
	if _phase == "notice":
		# 存档校验失败的提示（D28）：两行说明＋「确定」
		var lines := confirm_text.split("\n")
		for i in range(lines.size()):
			c.text(lines[i], 6, LH * i, c.size.x - 12, "center", XUI.TEXT, 20 if i > 0 else XUI.FONT_SIZE, LH)
		c.cursor(Rect2(0, LH * lines.size(), c.size.x, LH))
		c.text("确定", 6, LH * lines.size(), c.size.x - 12, "center", XUI.TEXT, XUI.FONT_SIZE, LH)
		return
	var t := XMVText.new(XMVText.convert_escapes(confirm_text), 6, 0, c.size.x)
	t.run()
	XMVText.paint(c, t.glyphs)
	for i in range(2):
		var y := LH * (i + 1)
		if i == confirm_index:
			c.cursor(Rect2(0, y, c.size.x, LH))
		c.text(plugin(["Confirm Yes", "Confirm No"][i], ["是", "否"][i]), 6, y, c.size.x - 12, "center", XUI.TEXT, XUI.FONT_SIZE, LH)


# ---- 操作 ----
func _unhandled_input(event: InputEvent) -> void:
	if skin != null and skin.input(event):
		XKeyMap.handled(self)
		return
	var handled := true
	if event.is_action_pressed("ui_cancel"):
		cancel()
	elif event.is_action_pressed("ui_accept"):
		ok()
	elif event.is_action_pressed("ui_down", true):
		move(1, not event.is_echo())
	elif event.is_action_pressed("ui_up", true):
		move(-1, not event.is_echo())
	elif event.is_action_pressed("ui_right", true) and _phase == "action":
		move(1, not event.is_echo())
	elif event.is_action_pressed("ui_left", true) and _phase == "action":
		move(-1, not event.is_echo())
	elif _phase == "list" and XMenu.page_dir(event) != 0:
		page(XMenu.page_dir(event))
	else:
		handled = false
	if handled:
		XKeyMap.handled(self)


func _gui_input(event: InputEvent) -> void:
	if skin != null:
		return   # 新布局的点击由各组件自己接（XSkinSavePage）
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		cancel()
		return
	if _phase == "list" and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if Rect2(list_win.position, list_win.size).has_point(event.position):
			top = clampi(top + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, maxi(0, XSave.SLOTS - page_rows()))
			_refresh()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var active := list_win if _phase == "list" else (action_win if _phase == "action" else confirm_win)
	var p: Vector2 = event.position - active.position - Vector2.ONE * XMVWindow.PADDING
	if not Rect2(Vector2.ZERO, active.canvas.size).has_point(p):
		return
	match _phase:
		"list":
			var row := floori(p.y / LH)
			var i := top + row
			if row >= page_rows() or i >= XSave.SLOTS:
				return
			if i == index:
				ok()
			else:
				index = i
				XSound.system(0)
		"action":
			for i in range(ACTIONS.size()):
				if action_rect(i).has_point(p):
					if i == act:
						ok()
					else:
						act = i
						XSound.system(0)
						_update_action_help()
					break
		"notice":
			ok()
		"confirm":
			var i := floori(p.y / LH) - 1
			if i not in [0, 1]:
				return
			if i == confirm_index:
				ok()
			else:
				confirm_index = i
				XSound.system(0)
	_refresh()


func move(d: int, wrap := true) -> void:
	match _phase:
		"list":
			var old := index
			index = XMenu._move(index, d, XSave.SLOTS, wrap)
			top = XMenu._scroll_to(index, top, page_rows())
			if old != index:
				XSound.system(0)
		"action":
			var old := act
			act = XMenu._move(act, d, ACTIONS.size(), wrap)
			if old != act:
				XSound.system(0)
			_update_action_help()
		"confirm":
			confirm_index = XMenu._move(confirm_index, d, 2, wrap)
			XSound.system(0)
	_refresh()


## 通用翻页（YEP_SaveCore 的存档列表不接管 pageup／pagedown）
func page(d: int) -> void:
	var old := index
	var r := XMenu.page(top, index, XSave.SLOTS, page_rows(), d)
	top = r[0]
	index = r[1]
	if old != index:
		XSound.system(0)
	_refresh()


func _update_action_help() -> void:
	help_text = plugin(["Load Help", "Save Help", "Delete Help"][act], "")


func ok() -> void:
	match _phase:
		"list":
			XSound.system(1)
			_phase = "action"
			act = 0 if mode == "load" else 1
			_update_action_help()
		"action":
			if mode == "save" and str(ACTIONS[act][1]) == "save" and XTianqiZhengdaoWipe.save_blocked(XState.current, slot()):
				_start_notice(XTianqiZhengdaoWipe.one_slot_text(XState.current), "无法保存")   # T627：证道局只许存回绑定格，按了说清楚
				_refresh()
				return
			if not action_enabled(act):
				XSound.system(3)
				return
			match str(ACTIONS[act][1]):
				"load":
					if data(slot()) == null and seal_failed(slot()):
						_start_notice(XSaveSeal.FAIL_TEXT + "，无法读取。\n" + XSaveSeal.FAIL_HINT)
					else:
						_start_confirm("要读取这份存档吗？")
				"save":
					if XSave.exists(slot()):
						_start_confirm("要覆盖这份存档吗？")
					else:
						_perform("save")
				_:
					_start_confirm("要删除这份存档吗？")
		"notice":
			XSound.system(1)
			confirm_win.visible = false
			_phase = "action"
		"confirm":
			XSound.system(1)
			confirm_win.visible = false
			if confirm_index == 0:
				_perform(str(ACTIONS[act][1]))
			else:
				_phase = "action"
	_refresh()


func cancel() -> void:
	XSound.system(2)
	match _phase:
		"list":
			closed.emit()
			return
		"action":
			_back_to_list()
		"confirm", "notice":
			confirm_win.visible = false
			_phase = "action"
	_refresh()


func _back_to_list() -> void:
	_phase = "list"
	help_text = plugin("Select Help", "请选择一个文件插槽。")


## startConfirmWindow：宽按说明文字＋内边距，居中
func _start_confirm(text: String) -> void:
	XSound.system(1)
	confirm_text = text
	confirm_index = 0
	var t := XMVText.new(XMVText.convert_escapes(text), 0, 0, 1280)
	t.run()
	var w := _width(t.glyphs) + XMVWindow.PADDING * 2 + 12.0
	confirm_win.size = Vector2(w, LH * 3 + XMVWindow.PADDING * 2)
	confirm_win.position = Vector2(floorf((1280.0 - w) / 2.0), floorf((720.0 - confirm_win.size.y) / 2.0))
	confirm_win.visible = true
	_phase = "confirm"


## 只有「确定」的提示框（存档校验失败）：宽按最长一行，高＝行数＋1
func _start_notice(text: String, title := "") -> void:
	notice_title = title
	XSound.system(3)
	confirm_text = text
	confirm_index = 0
	var lines := text.split("\n")
	var w := 0.0
	for i in range(lines.size()):
		var t := XMVText.new(lines[i], 0, 0, 1280, 20 if i > 0 else XUI.FONT_SIZE)
		t.run()
		w = maxf(w, _width(t.glyphs))
	w += XMVWindow.PADDING * 2 + 24.0
	confirm_win.size = Vector2(w, LH * (lines.size() + 1) + XMVWindow.PADDING * 2)
	confirm_win.position = Vector2(floorf((1280.0 - w) / 2.0), floorf((720.0 - confirm_win.size.y) / 2.0))
	confirm_win.visible = true
	_phase = "notice"


func _perform(kind: String) -> void:
	match kind:
		"load":
			if XSave.load_slot(slot()):
				XPartySkills.loaded(XState.current)  # Star_LeadActor 的 DataManager.loadGame 包装：读档后刷新领袖／羁绊／技能共享
				XSound.system(6)
				loaded.emit()
				return
			XSound.system(3)
			_back_to_list()
		"save":
			if XSave.save(slot()):
				XSound.system(5)
				_cache.erase(slot())
			else:
				XSound.system(3)
			_back_to_list()
		"delete":
			XSound.play(plugin("Delete Filename", "Damage2"), int(plugin("Delete Volume", "100")), int(plugin("Delete Pitch", "150")))
			XSave.remove(slot())
			_cache.erase(slot())
			_back_to_list()
