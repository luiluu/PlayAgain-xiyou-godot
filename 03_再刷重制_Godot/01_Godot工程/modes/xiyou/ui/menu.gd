class_name XMenu
extends Control
## 地图主菜单，按正式版运行时逐像素复现（参照截图：04_验证/本地结果/原版参照/11～14）：
## - 指令窗 (0,0,240,568)：行高 36、可见 15 行、左对齐，18 条指令与正式版同序（YEP_MainMenuManager＋各运行模块）。
## - 金钱窗 (0,656,240,64)：字号 20 右对齐数值＋图标 416（YEP_MainMenuManager 金钱图标）。
## - 队伍窗 (240,0,1040,720)：可见 5 行、每行 138（MrTS 出战 5 人）；installCombatPowerRuntime 的行布局：
##   头像 144×136（上下各裁 4px）、名字/等级/状态图标/「战力见状态」在左列（x 158、宽 144），
##   称号与 HP/MP/TP 在右列（x 314、宽 686），行高 33；YEP 描边量条与「当前/最大」数值。
## - 选「技能/装备/状态」后光标移到队伍窗选人（整行高亮），确定进入该角色页面，取消回到指令窗。
## - 窗口整体不透明度 30（MOG_MenuBackground）；底图与粒子 XUI.menu_background。
## 尚未重制的指令（反馈；异化工坊 dev.152 起可用、种族祝福 dev.149 起可用、技能页 dev.030 起可用、真气随身闭关第二批起可用、人物图鉴 dev.138 起可用、怪物图鉴 dev.139 起可用、制作 dev.142 起可用、宠物 dev.146 起可用）暂时灰显，原版均可用；见 界面风格.md。
## - 音效照 Window_Selectable：换行播光标音；确定播确定音（灰显指令蜂鸣）；取消播取消音。
## - 正式 v0.24 已移除菜单底部一键存档；快速存档的后端规则仍保留。

signal closed

const PARAM_NAMES := ["最大生命", "最大魔法", "攻击", "防御", "魔攻", "魔防", "敏捷", "幸运"]
const CMD_RECT := Rect2(0, 0, 240, 568)
const GOLD_RECT := Rect2(0, 656, 240, 64)
const STATUS_RECT := Rect2(240, 0, 1040, 720)
const CMD_LH := 36.0
const STATUS_LH := 33.0
const STATUS_ROWS := 5
const GOLD_ICON := 416
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"
const POWER_COLOR := Color8(255, 211, 115)
## [名称, 符号, 已重制]
const COMMANDS := [["物品", "item", true], ["技能", "skill", true], ["装备", "equip", true], ["状态", "status", true],
	["真气", "zhenqi", true], ["整队", "formation", true], ["种族祝福", "race", true], ["宠物", "pet", true],
	["制作", "crafting", true], ["宝珠坊", "orbs", true], ["异化工坊", "alienation", true], ["人物图鉴", "actorBook", true],
	["怪物图鉴", "monsterBook", true], ["成就", "achievement", true], ["存档", "save", true], ["反馈", "feedback", false],
	["设置", "options", true], ["兑换码", "redeem", true], ["返回标题", "gameEnd", true]]
const CMD_VISIBLE := 15
## 无队员时灰显的指令（冻结 v0.28 空队主菜单运行时：物品／技能／装备／状态／真气／整队 enabled=false，其余不变）
const NEEDS_MEMBERS := ["item", "skill", "equip", "status", "zhenqi", "formation"]
## 整队另要至少 2 人：YEP_MainMenuManager「Menu 55 Enabled」= isFormationEnabled（rpg_windows.js：size() >= 2；冻结数据无 137 指令）

var cmd_win: XMVWindow
var gold_win: XMVWindow
var status_win: XMVWindow
var _cmd_index := 0
var _cmd_top := 0
var _actor_index := 0
var _actor_top := 0
var _mode := "command"          # command / actor / page
var _pending := ""              # 选人后要打开的指令
var _selected_actor := 0
var _overlay: Control
## 打开菜单前的地图截图与玩家画面格（设置 → 挂机设置页的背景与范围图；Scene_Map.terminate 的 snapForHangUp）
var map_shot: Texture2D
var player_tile := Vector2.ZERO
## Captured owner of Game_Temp's shared reservation; opening map passes it explicitly.
var event_state: XState = XState.current
## 「真气」：CodexZhenqi.openFromMenu 关菜单回地图后，由地图执行闭关（XZhenqiRetreat）
var zhenqi_requested := false
## 新界面（第 1A 批）：XUiSkin.on() 时主菜单换成 XSkinMainMenu（环＋分组子项＋本局条＋队伍条），旧三个窗口不建；
## 关着时这里是 null，旧代码一行不变。打开各页仍走下面同一套 run_command／open_actor_page。
var skin: XSkinMainMenu


## 显示的指令：异化隐藏生效（XAlienBattle.hidden，O-283）时去掉「异化工坊」（v0.58 Window_MenuCommand.makeCommandList 包装）
static func commands() -> Array:
	var out := COMMANDS.filter(func(c): return c[1] != "alienation") if XAlienBattle.hidden() else COMMANDS
	if XTianqiPetHide.active():
		out = out.filter(func(c): return c[1] != "pet")  # 天启篇隐藏宠物：没有「宠物」
	if not XRedeemCode.on():
		out = out.filter(func(c): return c[1] != "redeem")  # T786 兑换码：只在西游档、开关开着时显示
	return out


## 指令第 i 项是否可用：已重制，且（需要队员的）队里有人
func command_enabled(i: int) -> bool:
	var cmd: Array = commands()[i]
	if cmd[1] == "formation" and _members().size() < 2:
		return false
	return cmd[2] and not (cmd[1] in NEEDS_MEMBERS and _members().is_empty())


## 按符号问可不可用（新主菜单用；规则同 command_enabled，不在 commands() 里的符号——没做的、被隐藏的——不可用）
func symbol_enabled(sym: String) -> bool:
	for c in commands():
		if c[1] == sym:
			if sym == "formation" and _members().size() < 2:
				return false
			return c[2] and not (sym in NEEDS_MEMBERS and _members().is_empty())
	return false


func command_names() -> Array:
	return commands().map(func(c): return c[0])


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group(XAchievementPopup.MBACK_GROUP)  # 成就弹窗在菜单里框与底只剩 30（MOG_MenuBackground）
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	if XUiSkin.on():
		skin = XSkinMainMenu.new()
		skin.host = self
		add_child(skin)
		return
	cmd_win = XMVWindow.make(self, CMD_RECT, XUI.MENU_WINDOW_OPACITY, _paint_commands)
	cmd_win.canvas.blink = true
	gold_win = XMVWindow.make(self, GOLD_RECT, XUI.MENU_WINDOW_OPACITY, _paint_gold)
	status_win = XMVWindow.make(self, STATUS_RECT, XUI.MENU_WINDOW_OPACITY, _paint_status)
	status_win.canvas.blink = true
	_refresh()


func _members() -> Array:
	return XState.current.members() if XState.current != null else []


func _refresh() -> void:
	if skin != null:
		skin.refresh()
		return
	cmd_win.up_arrow = _cmd_top > 0
	cmd_win.down_arrow = _cmd_top < commands().size() - CMD_VISIBLE
	status_win.up_arrow = _actor_top > 0
	status_win.down_arrow = _actor_top < _members().size() - STATUS_ROWS
	for w in [cmd_win, gold_win, status_win]:
		w.refresh()


# ---- 绘制 ----
func _paint_commands(c: XMVCanvas) -> void:
	for i in range(commands().size()):
		var y := (i - _cmd_top) * CMD_LH
		if y < -CMD_LH or y > c.size.y:
			continue
		if i == _cmd_index:
			c.cursor(Rect2(0, y, c.size.x, CMD_LH), _mode == "command")
		c.text(commands()[i][0], 6, y, c.size.x - 12, "left", XUI.TEXT, XUI.FONT_SIZE, CMD_LH, 1.0 if command_enabled(i) else XUI.DIM.a)


func _paint_gold(c: XMVCanvas) -> void:
	var ww := c.size.x - 12
	c.text(currency_text(c, XState.current.gold, ww - 32), 6, 0, ww - 32 - 4, "right", XUI.TEXT, 20, CMD_LH)
	c.icon(GOLD_ICON, 6 + ww - 32, 2)


func _row_height(c: XMVCanvas) -> float:
	return floorf(c.size.y / STATUS_ROWS)


func _paint_status(c: XMVCanvas) -> void:
	var rh := _row_height(c)
	var members := _members()
	var battle := XState.current.battle_members()
	for i in range(members.size()):
		var ry := (i - _actor_top) * rh
		if ry < -rh or ry > c.size.y:
			continue
		var a: XActor = members[i]
		if _mode == "actor" and i == _actor_index:
			c.cursor(Rect2(0, ry, c.size.x, rh))
		if not XTianqiQiyinLook.paint_face(c, a, 1, ry + 1, 144, rh - 2, 1.0 if battle.has(a) else XUI.DIM.a):  # 天启篇七印头像框
			c.face(str(a.data().faceName), int(a.data().faceIndex), 1, ry + 1, 144, rh - 2, 1.0 if battle.has(a) else XUI.DIM.a)
		_paint_actor(c, a, 158.0, ry, c.size.x - 158.0 - 6.0)


## installCombatPowerRuntime 的 drawActorSimpleStatus：主菜单行（行高 33、「战力见状态」）与
## 技能/装备页的 Window_SkillStatus（行高 36、「战力 N」，没有估算时写「战力 …」）共用。
func _paint_actor(c: XMVCanvas, a: XActor, x: float, y: float, width: float) -> void:
	paint_actor_status(c, a, x, y, width, STATUS_LH, XPower.menu_text(a))


static func paint_actor_status(c: XMVCanvas, a: XActor, x: float, y: float, width: float, lh := STATUS_LH, power := "战力见状态") -> void:
	var gap := 144.0 + 12.0
	var x2 := x + gap
	var left_w := gap - 12.0
	var right_w := maxf(0.0, minf(width - gap - 6.0, c.size.x - x2))
	var name := a.display_name()
	var code := str(a.nickname).strip_edges()
	if code == "" or code == name:
		var cls := str(a.class_data().get("name", "")).strip_edges()
		code = cls if cls != name else ""
	c.text(name, x, y, left_w, "left", _hp_color(a), XUI.FONT_SIZE, lh)
	c.text(code, x2, y, right_w, "left", XUI.TEXT, XUI.FONT_SIZE, lh)
	# 等级：「Lv」系统色，数值在最大等级位数宽度内右对齐
	var lv_w := c.text_width("Lv")
	c.text("Lv", x, y + lh, lv_w, "left", XUI.SYSTEM, XUI.FONT_SIZE, lh)
	c.text(_group(a.level), x + lv_w, y + lh, c.text_width(_group(a.max_level())), "right", XUI.TEXT, XUI.FONT_SIZE, lh)
	var n := 0
	for st in a.states():
		if int(st.get("iconIndex", 0)) > 0 and n < floori(left_w / 32.0):
			c.icon(int(st.iconIndex), x + n * 32, y + lh * 2 + 2)
			n += 1
	c.text(power, x, y + lh * 3, left_w, "left", POWER_COLOR, 21, lh)
	_param(c, "HP", a.hp, a.mhp, x2, y + lh, right_w, "hp", _hp_color(a), lh)
	_param(c, "MP", a.mp, a.mmp, x2, y + lh * 2, right_w, "mp", XUI.TEXT, lh)
	var tp_cols: Array = XUI.GAUGES.tp
	c.gauge(x2, y + lh * 3, right_w, a.tp / a.max_tp(), tp_cols[0], tp_cols[1], lh)
	c.text("TP", x2, y + lh * 3, 44, "left", XUI.SYSTEM, XUI.FONT_SIZE, lh)
	c.text(str(int(a.tp)), x2 + right_w - 64, y + lh * 3, 64, "right", XUI.TEXT, XUI.FONT_SIZE, lh)


## Window_Base.drawActorHp/Mp＋YEP drawCurrentAndMax
static func _param(c: XMVCanvas, label: String, cur: float, mx: float, x: float, y: float, w: float, kind: String, color: Color, lh := STATUS_LH) -> void:
	var cols: Array = XUI.GAUGES[kind]
	c.gauge(x, y, w, cur / maxf(mx, 1.0), cols[0], cols[1], lh)
	c.text(label, x, y, 44, "left", XUI.SYSTEM, XUI.FONT_SIZE, lh)
	var current := XXiyouNumber.grouped(cur)
	var maximum := XXiyouNumber.grouped(mx)
	var vw := c.text_width(maximum)
	if XXiyouNumber.large(cur) != "" or XXiyouNumber.large(mx) != "":
		vw = minf(maxf(vw, c.text_width(current)), maxf(w - c.text_width(label) - 4.0, 1.0))
	var sw := c.text_width("/")
	var x1 := x + w - vw
	var xs := x1 - sw
	var x3 := xs - vw
	if x3 >= x + c.text_width("HP"):
		c.text(current, x3, y, vw, "right", color, XUI.FONT_SIZE, lh)
		c.text("/", xs, y, sw, "right", XUI.TEXT, XUI.FONT_SIZE, lh)
		c.text(maximum, x1, y, vw, "right", XUI.TEXT, XUI.FONT_SIZE, lh)
	else:
		c.text(current, x1, y, vw, "right", color, XUI.FONT_SIZE, lh)


static func _hp_color(a: XActor) -> Color:
	if a.is_dead():
		return XUI.DEATH
	if a.hp < a.mhp / 4.0:
		return XUI.CRISIS
	return XUI.TEXT


## YEP drawCurrencyValue：千位逗号的金额（字号 20）宽过 avail（金额区宽减图标 32）时整段换成 Gold Overlap「A lotta」（显示时换成 GOLD_OVERLAP_ZH）
const GOLD_OVERLAP := "A lotta"
## 天启篇玩家看到的兜底字（GOLD_OVERLAP 仍是原版参照值，gold_cap 专项逐字对原版）
const GOLD_OVERLAP_ZH := "极多"
static func currency_text(c: XMVCanvas, value, avail: float) -> String:
	var t := str(value) if value is String else XXiyouNumber.grouped(value)
	return GOLD_OVERLAP_ZH if c.text_width(t, 20) > avail else t


## Yanfly.Util.toGroup：千位逗号
## 整数写成字符串。int() 只到 ±9223372036854775807，更大的值（伤害、木桩血量上了千京）转出来是溢出值
## （玩家反馈 v0.01.07 画面出现 9223372036854775808）：超出时按浮点数原样写出全部整数位。
## 回退：BIG_INT_TEXT = false 回到直接 str(int())（O-387）。
static var BIG_INT_TEXT := true
const INT_SAFE := 9.2e18


static func int_text(v: float) -> String:
	if BIG_INT_TEXT and absf(v) >= INT_SAFE:
		return String.num(v, 0)
	return str(int(v))


static func _group(v: float) -> String:
	var s := int_text(v)
	var neg := s.begins_with("-")
	if neg:
		s = s.substr(1)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out


# ---- 操作 ----
func _gui_input(event: InputEvent) -> void:
	if _mode == "page" or skin != null:
		return
	if event is InputEventMouseButton and event.pressed:
		var p: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			var d := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			if CMD_RECT.has_point(p):
				_cmd_top = clampi(_cmd_top + d, 0, maxi(0, commands().size() - CMD_VISIBLE))
			elif STATUS_RECT.has_point(p):
				_actor_top = clampi(_actor_top + d, 0, maxi(0, _members().size() - STATUS_ROWS))
			_refresh()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_click(p)


## MV processTouch：点到当前选中的行即确定，点到别的行先选中。
func _click(p: Vector2) -> void:
	var cp := p - CMD_RECT.position - Vector2(XMVWindow.PADDING, XMVWindow.PADDING)
	if _mode == "command" and CMD_RECT.has_point(p):
		var i := _cmd_top + floori(cp.y / CMD_LH)
		if i >= 0 and i < commands().size():
			if i == _cmd_index:
				_ok()
			else:
				_cmd_index = i
				XSound.system(0)
				_refresh()
		return
	var sp := p - STATUS_RECT.position - Vector2(XMVWindow.PADDING, XMVWindow.PADDING)
	if _mode == "actor" and STATUS_RECT.has_point(p):
		var i := _actor_top + floori(sp.y / _row_height(status_win.canvas))
		if i >= 0 and i < _members().size():
			if i == _actor_index:
				_ok()
			else:
				_actor_index = i
				XSound.system(0)
				_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if _mode == "page" or skin != null:  # 新界面由 XSkinMainMenu 自己收键
		return
	if event.is_action_pressed("ui_cancel"):
		XKeyMap.handled(self)
		_cancel()
	elif event.is_action_pressed("ui_accept"):
		XKeyMap.handled(self)
		_ok()
	elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true):
		XKeyMap.handled(self)
		var d := 1 if event.is_action_pressed("ui_down", true) else -1
		var wrap := not event.is_echo()
		var before := [_cmd_index, _actor_index]
		if _mode == "command":
			_cmd_index = _move(_cmd_index, d, commands().size(), wrap)
			_cmd_top = _scroll_to(_cmd_index, _cmd_top, CMD_VISIBLE)
		elif _mode == "actor":
			_actor_index = _move(_actor_index, d, _members().size(), wrap)
			_actor_top = _scroll_to(_actor_index, _actor_top, STATUS_ROWS)
		if before != [_cmd_index, _actor_index]:
			XSound.system(0)
		_refresh()
	elif _mode == "command" and page_dir(event) != 0:
		# Window_MenuCommand 不接管 pageup／pagedown：走通用翻页（队伍窗只 5 行，选人时不翻）
		XKeyMap.handled(self)
		var before := _cmd_index
		var r := page(_cmd_top, _cmd_index, commands().size(), CMD_VISIBLE, page_dir(event))
		_cmd_top = r[0]
		_cmd_index = r[1]
		if before != _cmd_index:
			XSound.system(0)
		_refresh()


static func _move(i: int, d: int, n: int, wrap: bool) -> int:
	var j := i + d
	if j < 0:
		return n - 1 if wrap else 0
	if j >= n:
		return 0 if wrap else n - 1
	return j


static func _scroll_to(i: int, top: int, visible: int) -> int:
	if i < top:
		return i
	if i >= top + visible:
		return i - visible + 1
	return top


# ---- 列表滚轮、翻页（公共处理，ui9）----
## 回退开关：false 回到 ui9 前（各列表不认 PageUp／PageDown／Q／W 翻页，商店、技能、宠物页不接滚轮）
static var LIST_PAGING := true


## Window_Selectable.processCursorMove 的翻页键：PageDown／E 返回 1，PageUp／Q 返回 -1，其余 0。
## 原版 isTriggered（不连发）。键位照正式版运行时的 Input.keyMapper（YEP_ButtonCommonEvents 改写：Q＝pageup、E＝pagedown、
## W＝up；generated/oracle/party.json 的 keys），不是 MK_Sanfu_KeyConfig 参数表里的 Q／W。
static func page_dir(event: InputEvent) -> int:
	if not LIST_PAGING or event == null:
		return 0
	if event.is_action_pressed("ui_page_down"):
		return 1
	if event.is_action_pressed("ui_page_up"):
		return -1
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if k == KEY_E:
			return 1
		if k == KEY_Q:
			return -1
	return 0


## 换角色键：正式版运行时 Input.keyMapper（YEP_ButtonCommonEvents 改过）Q＝pageup、E＝pagedown、W＝up
## （generated/oracle/party.json 的 keys）；装备指令窗、状态页 setHandler('pageup'/'pagedown') 换角色（YEP_EquipCore、JAH_StatusMenuCore）。按住不连发。
static func actor_key(key: InputEventKey, code: Key) -> bool:
	if key == null or not key.pressed or key.echo:
		return false
	return (key.physical_keycode if key.physical_keycode != 0 else key.keycode) == code


## 鼠标滚轮：下 1、上 -1、其余 0（Window_Selectable.processWheel 的方向）
static func wheel_dir(event: InputEvent) -> int:
	if not LIST_PAGING or not (event is InputEventMouseButton) or not event.pressed:
		return 0
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		return 1
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		return -1
	return 0


## Window_Selectable.scrollDown／scrollUp：只滚窗口（topRow ± 1，夹在 0～maxTopRow），光标不动。
## total 是总项数，visible 是可见行数，cols 是列数。
static func wheel(top: int, total: int, visible: int, d: int, cols := 1) -> int:
	var rows := ceili(total / float(maxi(1, cols)))
	return clampi(top + d, 0, maxi(0, rows - visible))


## Window_Selectable.cursorPagedown／cursorPageup：返回 [top, index]。
## 下：topRow + 页行数 < 总行数 时，topRow ＋ 页行数（夹到 maxTopRow），index ＋ 页项数（封顶末项）；
## 上：topRow > 0 时对称；最后一页再按下、第一页再按上不动（不回绕）。select 再 ensureCursorVisible。
static func page(top: int, index: int, total: int, visible: int, d: int, cols := 1) -> Array:
	cols = maxi(1, cols)
	if total <= 0:
		return [top, index]
	var rows := ceili(total / float(cols))
	var max_top := maxi(0, rows - visible)
	if d > 0 and top + visible < rows:
		top = mini(top + visible, max_top)
		index = mini(index + visible * cols, total - 1)
	elif d < 0 and top > 0:
		top = maxi(top - visible, 0)
		index = maxi(index - visible * cols, 0)
	top = _scroll_to(floori(index / float(cols)), top, visible)
	return [top, index]


func _ok() -> void:
	if _mode == "command":
		var cmd: Array = commands()[_cmd_index]
		if not command_enabled(_cmd_index):
			XSound.system(3)
			return
		XSound.system(1)
		run_command(cmd[1])
	elif _mode == "actor":
		XSound.system(1)
		open_actor_page(_pending, _actor_index)


## 选好人后打开技能／状态／装备页（旧菜单选人窗、新主菜单队伍条共用）
func open_actor_page(sym: String, actor_index: int) -> void:
	_selected_actor = actor_index
	match sym:
		"skill":
			_open_detail(XSkillScene.new())
		"status":
			_show_status()
		"equip":
			_show_equip()


## 执行一条指令（确定音、可用与否由调用方处理）；技能／装备／状态转到选人
func run_command(sym: String) -> void:
	match sym:
		"item":
			_show_items()
		"skill", "equip", "status":
			_pending = sym
			_mode = "actor"
			_actor_index = clampi(_selected_actor, 0, _members().size() - 1)
			_actor_top = _scroll_to(_actor_index, _actor_top, STATUS_ROWS)
			_refresh()
		"save":
			# 正式版「存档」是公共事件 1（Menu 84 Ext）：回到地图后存到开局选的固定存档位
			event_state.reserve_common_event(int(str(XDB.plugin("YEP_MainMenuManager").get("Menu 84 Ext", "1"))))
			closed.emit()
		"achievement":
			# 「成就」是公共事件 431（Menu 79 Ext）：回到地图后 SceneManager.push(Scene_AchievementBook)，关闭回地图
			event_state.reserve_common_event(int(str(XDB.plugin("YEP_MainMenuManager").get("Menu 79 Ext", "431"))))
			closed.emit()
		"monsterBook":
			# 「怪物图鉴」是公共事件 2（Menu 83 Ext）：回到地图后插件指令 EnemyBook open，关闭回地图
			event_state.reserve_common_event(int(str(XDB.plugin("YEP_MainMenuManager").get("Menu 83 Ext", "2"))))
			closed.emit()
		"actorBook":
			# 「人物图鉴」是公共事件 3（Menu 82 Ext）：回到地图后 SceneManager.push(Scene_ActorBook)，关闭回地图
			event_state.reserve_common_event(int(str(XDB.plugin("YEP_MainMenuManager").get("Menu 82 Ext", "3"))))
			closed.emit()
		"options":
			var page := XOptionsScene.new()
			page.map_shot = map_shot
			page.player_tile = player_tile
			_open_detail(page)
		"pet":
			# 「宠物」是公共事件 169（Menu 80 Ext）：回到地图后 SceneManager.push(Scene_PetSystem)，关闭回地图
			event_state.reserve_common_event(int(str(XDB.plugin("YEP_MainMenuManager").get("Menu 80 Ext", "169"))))
			closed.emit()
		"race":
			# installNativeRaceRuntime：Scene_Menu 的 codexRace → CodexRaces.openMenu（XRaceMenu）
			_open_detail(XRaceMenu.new())
		"crafting":
			# hc.js Scene_Menu.commandRecipe：SceneManager.push(Scene_Crafting)（从菜单进可以制作）
			_open_detail(XCraftingScene.new())
		"formation":
			# Scene_Menu.commandFormation → YEP_PartySystem 的 Scene_Party
			_open_detail(XPartyScene.new())
		"zhenqi":
			zhenqi_requested = true
			closed.emit()
		"alienation":
			# installAlienationWorkshop：CodexAlienation.openWorkshop（原版是盖在菜单上的网页叠加层，见 XAlienWorkshop）
			if not XAlienBattle.hidden():  # O-283：v0.58 隐藏时工坊打不开（A.openWorkshop 返回 false）
				_open_detail(XAlienWorkshop.new())
		"orbs":
			# installNativeOrbRuntime：CodexOrbs.open → 宝珠坊（XOrbShop）
			_open_detail(XOrbShop.new())
		"redeem":
			_show_redeem()
		"gameEnd":
			_show_game_end()


func _cancel() -> void:
	if _mode in ["actor", "command"]:
		XSound.system(2)
	if _mode == "actor":
		_mode = "command"
		_refresh()
	elif _mode == "command":
		closed.emit()


func _cur() -> XActor:
	var s := XState.current
	_selected_actor = clampi(_selected_actor, 0, s.party.size() - 1)
	return s.actor(s.party[_selected_actor])


func _show_status() -> void:
	_open_detail(XStatusPage.new())

func _show_equip() -> void:
	_open_detail(XEquipScene.new())

## 还在主菜单（指令窗或选人），没进子页面：Scene_Menu 本身（触屏存档键只在这里和地图显示）。
func is_top_level() -> bool:
	return _mode != "page"


## 子页面盖在菜单上；关闭后回到指令窗（MV 返回 Scene_Menu 时指令窗活动、选中上次指令）。
func _open_detail(page: Control) -> void:
	_mode = "page"
	for node in get_children():
		if node is CanvasItem:
			node.hide()
	if "actor_index" in page:
		page.actor_index = _selected_actor
	add_child(page)
	page.closed.connect(func():
		if "actor_index" in page:
			_selected_actor = page.actor_index
		# 子页面用了带公共事件的物品：整个菜单关掉，地图接着执行预约的公共事件
		if "to_map" in page and page.to_map:
			page.queue_free()
			closed.emit()
			return
		page.queue_free()
		for node in get_children():
			if node is CanvasItem and node != page:
				node.show()
		_mode = "command"
		_refresh())


func _show_items() -> void:
	_open_detail(XItemScene.new())


## v0.10 一键存档（installV010UsabilityRuntime CodexQuickSave.run）：存到最近一次存/读档的格，成功提示「已保存到存档 N。」，
## 失败蜂鸣并提示；新游戏后还没存过档时改为打开选格的存档页（Scene_Save）。菜单留在指令窗。
func _quick_save() -> void:
	var slot := XSave.current_slot
	if slot < 1 or slot > XSave.SLOTS:
		_show_save()
		return
	if XSave.save(slot):
		XSound.system(5)
		XToast.show_text("已保存到存档 %d。" % slot, true)
	else:
		XSound.system(3)
		XToast.show_text("存档失败，请通过存档菜单重试。", true)


## 选格存档页（YEP 的 Scene_Save；只在一键存档还没有存档格时打开）：XSaveScene 存档模式，整页
func _show_save() -> void:
	var page := XSaveScene.new()
	page.mode = "save"
	page.loaded.connect(_reload_after_load)
	_open_detail(page)


func _reload_after_load() -> void:
	XHonghuangMonument.arm_entry()
	get_tree().change_scene_to_file.call_deferred(MAP_SCENE)


## T786 主菜单「兑换码」弹窗：叠在当前主菜单（旧／新皮肤）之上，关掉后回到指令窗
func _show_redeem() -> void:
	if not XRedeemCode.on():
		return
	_mode = "page"
	var dlg := XRedeemDialog.new()
	add_child(dlg)
	dlg.closed.connect(func():
		dlg.queue_free()
		_mode = "command"
		_refresh())


## Scene_GameEnd：背景不透明度 128，窗口 (520,310,240,100)，「回到标题 / 取消」。
func _show_game_end() -> void:
	var page := XGameEndPanel.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_open_detail(page)
	for node in get_children():
		if (node is TextureRect) or (node is CPUParticles2D) or (skin != null and node.name == "SkinBackdrop"):  # 新界面的黑底
			node.show()
	page.to_title.connect(_to_title)


func _to_title() -> void:
	XState._become_current(null)
	get_tree().change_scene_to_file("res://modes/xiyou/entry.tscn")
