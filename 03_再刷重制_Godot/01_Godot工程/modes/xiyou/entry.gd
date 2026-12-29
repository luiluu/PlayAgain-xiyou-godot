extends Control
## 西游模式标题：照原版标题画面（titles1/login 底图、MOG_TitlePictureCom 图片指令、MOG_TitleParticles 粒子）。
## 指令：新的游戏 / 旧的回忆（读档）/ 返回版本选择。新游戏默认走天启篇开局（XTianqi：选存档位、五档难度、随机阵容，直接进大厅）；
## XTianqi.ENABLED 关掉时照 MV setupNewGame 从 System 起点（Map001）开始，由原版开局事件选固定存档位、难度、英雄与教派
## （Map001 → Map002 → Map221 → 方桌大厅）。测试直接调 _new_game() 走原版开局。
## 数据未生成时提示先运行转换器（数据来自正式 v0.04，只读转换，不随工程提交）。

const UI = preload("res://core/menu_ui.gd")
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"
## MOG_TitlePictureCom Command Pos 1..3（原版 1280×720 坐标，图片左上角）
const COMMAND_POS := [Vector2(540, 375), Vector2(540, 450), Vector2(540, 525)]

var column: Control                # 窗口页的竖排容器（VBoxContainer）；天启篇开局新界面时是 XTianqiStartPage.stage
var _layer: Control               # 当前页面（标题指令或窗口）
var _commands: Array = []         # [{node, enabled, fn, top, bottom}]
var _sel := 0
var _cursor: TextureRect
var _cursor_t := 0.0
var _tq_title: XTianqiTitle       # 天启篇新标题（O-306）；不用新标题或已换到别的页面时为 null
## 窗口页（_window 建的）的「返回／取消」：取消键（Esc、X／K、手柄 B、虚拟取消键、安卓返回键都发 ui_cancel）照按它。
## 换页（_clear）时清掉；标题页、读档页、设置页等不设，各自照旧（pro-newgame-back2：天启篇开局三页原先只能点按钮退）。
var _back := Callable()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	XDifficultyNotice.ensure(get_tree())
	if not XDB.available():
		theme = UI.make_theme()
		column = UI.layout(self)
		column.add_child(UI.label("尚未生成游戏数据：请先运行 03_转换工具/xiyou_export.py", 20, Color("d8664f")))
		var back := UI.button("返回版本选择")
		back.name = "ReturnToMenu"
		back.pressed.connect(GameApp.return_to_menu)
		column.add_child(back)
		return
	XForceUpdate.begin(get_tree())  # 强制更新（Kyo 11-14）：片头、声明屏放的时候后台查清单，出标题时按结果拦或放行
	XScreenScale.apply(XConfig.flag(XScreenScale.KEY), get_tree())  # 画面平滑（玩家反馈 v0.01；v0.01.06 起各平台默认关）
	XSpeedGear.apply()  # 原版 Drill_SpeedGear：整个游戏每秒 96 帧（1.6 倍），见 speed_gear.gd
	XGraphics.apply(get_tree())  # 画质设置：整数倍缩放、帧率上限、窗口大小、省电模式（默认都不干预）
	theme = XUI.theme()
	_build_background()
	# MOG_TitleSplashScreen：一次运行第一次进标题前先放开场图，放完再出标题指令（XSplashScreen）
	# 天启篇改版（O-259）：默认换成「免费游戏、禁止倒卖」声明屏（XWarningScreen）；WARNING_SCREEN = false 回到三张开场图
	if XSplashScreen.wanted() and XSplashScreen.WARNING_SCREEN:
		# 天启篇启动动画（O-262，v8_cc）：先放动画（合眼）→ 声明屏 → 标题从黑里淡入；XIntroAnim.ENABLED = false 回到只放声明屏
		var intro := XIntroAnim.play(self)
		if intro != null:
			intro.finished.connect(func():
				XWarningScreen.play(self).finished.connect(func():
					_title()
					# 天启篇新标题自己从黑里亮起并睁眼（XTianqiTitle.play_entrance）；原版标题照旧整体淡入
					if _tq_title != null:
						_tq_title.play_entrance()
					else:
						XIntroAnim.fade_in_title(self)))
			return
		XWarningScreen.play(self).finished.connect(_title)
		return
	if XSplashScreen.wanted():
		var sp := XSplashScreen.play(self)
		if sp != null:
			sp.finished.connect(_title)
			return
	_title()


func _build_background() -> void:
	# 用天启篇新标题时，设置、调按键位置、读档等子页也垫新底图，不再露出原版 PlayAgain 底图和粒子（XTianqiTitle.ENABLED = false 回原版）
	if XTianqiTitle.available():
		var bg := TextureRect.new()
		bg.name = "TianqiSubpageBg"
		bg.texture = load(XTianqiTitle.BG)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(bg)
		return
	var p := XDB.img_path("titles1", str(XDB.system().get("title1Name", "")))
	if p != "":
		var t := TextureRect.new()
		t.texture = load(p)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(t)
	var vs := get_viewport_rect().size
	# MOG_TitleParticles P1：向左上缓慢飘、加算混合
	var pp := XDB.img_path("titles2", "Particles")
	if pp != "":
		var parts := CPUParticles2D.new()
		parts.texture = load(pp)
		parts.amount = 25
		parts.lifetime = 12.0
		parts.preprocess = 12.0
		parts.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		parts.emission_rect_extents = vs / 2.0
		parts.position = vs / 2.0
		parts.direction = Vector2(-1, -0.3)
		parts.spread = 15.0
		parts.gravity = Vector2.ZERO
		parts.initial_velocity_min = 25.0
		parts.initial_velocity_max = 60.0
		parts.angular_velocity_min = -70.0
		parts.angular_velocity_max = 70.0
		parts.color_ramp = Gradient.new()
		parts.color_ramp.set_color(0, Color(1, 1, 1, 0))
		parts.color_ramp.add_point(0.2, Color(1, 1, 1, 1))
		parts.color_ramp.add_point(0.8, Color(1, 1, 1, 1))
		parts.color_ramp.set_color(parts.color_ramp.get_point_count() - 1, Color(1, 1, 1, 0))
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		parts.material = mat
		add_child(parts)


func _clear() -> void:
	if _layer:
		_layer.queue_free()
	_layer = Control.new()
	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	_commands.clear()
	_cursor = null
	column = null
	_tq_title = null
	_back = Callable()


## 原版坐标（1280×720）换算到当前画面：横向居中对齐，纵向按比例。
## 正在标题页（有图片指令），不在读档、设置等子页（XPlatform 判断返回键是不是到了顶层）。
func is_title_page() -> bool:
	return not _commands.is_empty() or (_tq_title != null and _tq_title.is_title_page())


func _pos(p: Vector2) -> Vector2:
	var vs := get_viewport_rect().size
	return Vector2(p.x + (vs.x - 1280.0) / 2.0, p.y * vs.y / 720.0)


func _title() -> void:
	_clear()
	XSaveSeal.settle_dir(XSave.dir())
	var recovered := XSaveSeal.take_recovered_text()
	if recovered != "":  # 上次保存断在半路、只找回旧的那份：先说一句再进标题
		_notice("存档恢复", recovered)
		return
	if XTianqiTitle.available():
		_tq_build_title()
		return
	var any := false
	for i in range(1, XSave.SLOTS + 1):
		any = any or XSave.exists(i)
	_add_picture_command(0, "新的游戏", true, _on_new_game)
	_add_picture_command(1, "旧的回忆", any, _choose_save)
	# 发行构建没有版本选择，不放「返回版本选择」（BI）。
	if not ReleaseEntry.skips_menu():
		var back := _add_picture_command(-1, "返回版本选择", true, GameApp.return_to_menu)
		back.name = "ReturnToMenu"
	var ver := XUI.label(ReleaseEntry.app_name() if ReleaseEntry.is_release() or ReleaseEntry.is_qifeng() else "重制开发版 · 首期：开局区域", 18, XUI.DIM)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = get_viewport_rect().size - Vector2(330, 40)
	_layer.add_child(ver)
	_add_feedback()
	if XPlatform.is_touch():
		_add_transfer_buttons()
	if XSave.exists_auto():
		_add_auto_button()
	_report_entry_state()
	# 光标与初始选中（审查报告第 16 项：原先误放在 _load_auto 末尾，标题没有光标，读自动存档失败后才冒出来）
	var cp := XDB.img_path("titles2", "Cursor")
	if cp != "":
		_cursor = TextureRect.new()
		_cursor.texture = load(cp)
		_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(_cursor)
	# 原版 selectLast：上回按过的项 → 有存档选「旧的回忆」（XTianqiTitle.initial_index，MV_SELECT_LAST 关掉回第一项）
	_sel = XTianqiTitle.initial_index(_commands.map(func(c): return [str(c.get("key", "")), bool(c.enabled)]))
	_select(_sel, true)
	XForceUpdate.on_title(self, _layer, false)  # T369：重制版旧标题，更新页旧样式
	_whats_new_hook()


## 天启篇新标题（XTianqiTitle，O-306）：五项功能从这里传进去；版本号、导入导出、「继续」照原版标题加，挪进它的 extras 层（跟菜单一起淡入）。
## 原版 login 底图与粒子（_build_background）留在下面，被新底图整个盖住；读档、选存档位等子页仍以它为背景。
func _tq_build_title() -> void:
	var any := false
	for i in range(1, XSave.SLOTS + 1):
		any = any or XSave.exists(i)
	var actions := {
		"new_game": _on_new_game,
		"load": _choose_save,
		"options": _tq_open_options,
		"achievements": _tq_open_achievements,
		"check_update": _tq_check_update,
	}
	# 发行构建没有版本选择，不放「返回版本选择」（BI）
	if not ReleaseEntry.skips_menu():
		actions["back_to_menu"] = GameApp.return_to_menu
	_tq_title = XTianqiTitle.new()
	_tq_title.setup(actions, [] if any else ["load"])
	_layer.add_child(_tq_title)
	var before := _layer.get_child_count()
	var ver := XUI.label(ReleaseEntry.app_name() if ReleaseEntry.is_release() or ReleaseEntry.is_qifeng() else "重制开发版 · 首期：开局区域", 18, XUI.DIM)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = get_viewport_rect().size - Vector2(330, 40)
	_layer.add_child(ver)
	_add_feedback()
	if XPlatform.is_touch():
		_add_transfer_buttons()
	if XSave.exists_auto():
		_add_auto_button()
	for n in _layer.get_children().slice(before):
		n.reparent(_tq_title.extras, false)
	_report_entry_state()
	XSaveSlim.sweep_once()  # 残留临时文件：每次启动进标题清一次（XSaveSlim.TEMP_FILES）
	# 自动更新接线（update-check1 交付单）：进标题静默查一次（一天最多一次，只在发行构建），按钮红点看上次结果，查完刷新
	var client := XUpdateClient.instance(get_tree())
	_tq_title.set_badge("check_update", client.has_update())
	if not client.checked.is_connected(_tq_on_update_checked):
		client.checked.connect(_tq_on_update_checked)
	client.auto_check()
	XForceUpdate.on_title(self, _layer, _tq_title != null and XTianqiTitle.skin_on())  # T369：新样式要天启发行门＋界面风格（O-467）；低于清单的最低可玩版本：盖强制更新框，不能进标题
	_whats_new_hook()


func _tq_on_update_checked(_result: Dictionary) -> void:
	if _tq_title != null and is_instance_valid(_tq_title):
		_tq_title.set_badge("check_update", XUpdateClient.instance(get_tree()).has_update())


## 发行包存档封存自检结果（只读，不写盘、不触碰或输出密钥内容与路径；T423）：
## active 为真要求 XSaveSeal.active_now() 为真且内存封存／解封闭环通过；format 对应导出格式（v2 或明文 v1）。
static func save_seal_report() -> Dictionary:
	var sealed := XSaveSeal.active_now()
	var fmt := XSaveTransfer.FORMAT
	if sealed:
		var probe := XSaveSeal.seal("{}")
		var back := XSaveSeal.unseal(probe) if not probe.is_empty() else {"ok": false}
		if bool(back.get("ok", false)) and str(back.get("text", "")) == "{}":
			fmt = XSaveTransfer.FORMAT_SEALED
		else:
			sealed = false
	return {"active": sealed, "format": fmt}


## 冒烟状态输出（仅命令行带 --report-entry 时打印，不改流程）：标题「继续」与存档封存生效状态。
func _report_entry_state() -> void:
	if not OS.get_cmdline_user_args().has("--report-entry"):
		return
	print("AUTO_SAVE_PRESENT=%s" % XSave.exists_auto())
	var seal := save_seal_report()
	print("SAVE_SEAL_ACTIVE=%s" % bool(seal.active))
	print("SAVE_EXPORT_FORMAT=%s" % str(seal.format))


## 更新装好、重启进标题后弹一次「本次更新内容」（XWhatsNewPage，update-whatsnew）。天启篇新标题走新皮肤，重制版旧标题走旧样式。
## 查清单（强制更新的启动检查、每天一次的静默检查）回来时可能刚补记了这一版的说明（整包首次启动），人还在标题就再试一次。
func _whats_new_hook() -> void:
	if not XWhatsNew.ENABLED:
		return
	var client := XUpdateClient.instance(get_tree())
	if not client.checked.is_connected(_whats_new_on_checked):
		client.checked.connect(_whats_new_on_checked)
	XWhatsNewPage.show_pending(self, _tq_title != null)


func _whats_new_on_checked(_result: Dictionary) -> void:
	_whats_new_after_frames(2)


## 强制更新「正在检查」框查完放行时隔一帧才关（XForceUpdate._wait），隔两帧再弹。用一次性连接不用 await：标题节点中途被换掉时连接自动断开。
func _whats_new_after_frames(left: int) -> void:
	if not is_inside_tree():
		return
	if left > 0:
		var next := _whats_new_after_frames.bind(left - 1)
		if not get_tree().process_frame.is_connected(next):
			get_tree().process_frame.connect(next, CONNECT_ONE_SHOT)
		return
	if is_title_page():
		XWhatsNewPage.show_pending(self, _tq_title != null)


## 新标题「游戏设置」：没读档也能开（XOptionsScene 对 XState.current 为空都有判断），关掉回标题
func _tq_open_options() -> void:
	_clear()
	var page := XOptionsScene.new()
	page.name = "OptionsPage"
	_layer.add_child(page)
	page.closed.connect(_title)


## 新标题「游戏成就」：显示全局已得的成就（本局计数为 0），关掉回标题
func _tq_open_achievements() -> void:
	_clear()
	var page := XAchievementScene.new()
	page.name = "AchievementPage"
	_layer.add_child(page)
	page.closed.connect(_title)


## 新标题「检查更新」：打开更新页（XUpdatePage，联网查清单、下载补丁、退回）
func _tq_check_update() -> void:
	XUpdatePage.open(self, _tq_title != null and XTianqiTitle.skin_on())  # T369：天启发行门＋界面风格（O-467，标题上没有存档，不问 XUiSkin.on()）

## 标题右下角「问题反馈 QQ 群」（XFeedback，Kyo 11-13）：版本说明上面一行，点一下复制群号；不抢键盘焦点。
## 有问卷时群号行上面再放「填写反馈问卷」
func _add_feedback() -> void:
	if not XFeedback.SHOW:
		return
	var b := XFeedback.make_button(16)
	_layer.add_child(b)
	var vs := get_viewport_rect().size
	var sz := b.get_combined_minimum_size()
	b.size = sz
	b.position = Vector2(vs.x - sz.x - 12.0, vs.y - 40.0 - sz.y - 6.0)
	# 反馈问卷（XFeedback.has_form，腾讯问卷）：群号行上面一行，点了复制游戏信息并打开问卷
	if XFeedback.has_form():
		var f := XFeedback.make_form_button(16)
		_layer.add_child(f)
		var fs := f.get_combined_minimum_size()
		f.size = fs
		f.position = Vector2(vs.x - fs.x - 12.0, b.position.y - fs.y)

## 切后台时自动存的档（XAutoSave）：有就在左上角放一个「继续」，手动存档后那份就删了、按钮也就没了
func _add_auto_button() -> void:
	var insets := XPlatform.safe_insets(get_viewport())
	var b := Button.new()
	b.name = "ContinueAuto"
	b.text = "继续（切后台时自动存的档）"
	b.position = Vector2(maxf(8.0, insets[0]), maxf(8.0, insets[1]))
	b.size = Vector2(280, 40)
	b.add_theme_font_size_override("font_size", 16)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(_confirm_auto)
	_layer.add_child(b)


func _confirm_auto() -> void:
	_window("继续（切后台自动存档）")
	column.add_child(XUI.label(XSave.auto_summary()))
	column.add_child(XUI.label("读的是切到后台那一刻的进度；你的存档位不受影响。手动存一次档后，这份自动存档就作废。", 18, XUI.DIM))
	_add(XUI.button("读取"), _load_auto)
	_add_back("取消", _title)
	_focus_first()


func _load_auto() -> void:
	if XSave.load_auto():
		XHonghuangMonument.arm_entry()
		get_tree().change_scene_to_file(MAP_SCENE)
	else:
		_notice("自动存档", (XSaveSeal.FAIL_TEXT + "，这份自动存档无法读取。" + XSaveSeal.FAIL_HINT) if XSave.auto_seal_failed() else "这份自动存档读不出来。")


## 图片指令：Command_N.png 上半为选中（彩色），下半为未选中（灰）；没有图片的用文字代替。
func _add_picture_command(image: int, text: String, enabled: bool, fn: Callable) -> Button:
	var idx := _commands.size()
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = _pos(COMMAND_POS[idx])
	b.size = Vector2(200, 52)
	b.disabled = not enabled
	# key 与新标题同名（XTianqiTitle.last_key／initial_index 用）：图 0 新的游戏、1 旧的回忆、-1 返回版本选择
	var cmd := {"node": b, "enabled": enabled, "fn": fn, "key": ["new_game", "load"][image] if image in [0, 1] else "back_to_menu"}
	var p := XDB.img_path("titles2", "Command_%d" % image) if image >= 0 else ""
	if p != "":
		var tex: Texture2D = load(p)
		var h := tex.get_height() / 2.0
		cmd.top = _atlas(tex, Rect2(0, 0, tex.get_width(), h))
		cmd.bottom = _atlas(tex, Rect2(0, h, tex.get_width(), h))
		var tr := TextureRect.new()
		tr.texture = cmd.bottom
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tr)
		cmd.rect = tr
		b.size = Vector2(tex.get_width(), h)
	else:
		b.text = text
		b.add_theme_font_size_override("font_size", 34)
		b.add_theme_constant_override("outline_size", 8)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_color_override("font_color", Color("a0a0a0"))
		b.add_theme_color_override("font_hover_color", Color("ffd36b"))
		b.size = Vector2(200, 52)
	b.modulate.a = 1.0 if enabled else 0.45
	b.mouse_entered.connect(func(): if enabled: _select(idx))
	b.pressed.connect(func(): _activate(idx))
	_layer.add_child(b)
	_commands.append(cmd)
	return b


func _atlas(tex: Texture2D, r: Rect2) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = r
	return a


func _select(i: int, instant := false) -> void:
	_sel = i
	for j in range(_commands.size()):
		var c: Dictionary = _commands[j]
		if c.has("rect"):
			c.rect.texture = c.top if j == i else c.bottom
		elif j == i:
			c.node.add_theme_color_override("font_color", Color("ffd36b"))
		else:
			c.node.add_theme_color_override("font_color", Color("a0a0a0"))
	if instant and _cursor:
		_cursor.position = _cursor_target()


func _cursor_target() -> Vector2:
	var b: Button = _commands[_sel].node
	# MOG：光标在指令左侧，-3,-5 偏移，左右轻微滑动
	return b.position + Vector2(-_cursor.size.x - 3, (b.size.y - _cursor.size.y) / 2.0 - 5)


func _activate(i: int) -> void:
	var c: Dictionary = _commands[i]
	if c.enabled:
		XTianqiTitle.last_key = str(c.get("key", ""))  # Window_TitleCommand.processOk 记 _lastCommandSymbol
		c.fn.call()


func _process(delta: float) -> void:
	if _cursor and not _commands.is_empty():
		_cursor_t += delta
		var slide := pingpong(_cursor_t * 20.0, 15.0) - 7.5
		var target := _cursor_target() + Vector2(slide * 0.6, 0)
		_cursor.position = _cursor.position.lerp(target, minf(1.0, delta * 12.0))


func _unhandled_input(event: InputEvent) -> void:
	if _commands.is_empty():
		# 窗口页：取消键退回上一页（标题页、读档页等 _back 无效，不管）
		if _back.is_valid() and event.is_action_pressed("ui_cancel"):
			XKeyMap.handled(self)
			_back.call()
		return
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
		var step := 1 if event.is_action_pressed("ui_down") else -1
		var n := _commands.size()
		var i := _sel
		for k in range(n):
			i = (i + step + n) % n
			if _commands[i].enabled:
				break
		_select(i)
		XKeyMap.handled(self)
	elif event.is_action_pressed("ui_accept"):
		_activate(_sel)
		XKeyMap.handled(self)


## 标题以外的页面：居中的 MV 窗口，标题用系统色。
func _window(title: String, width := 640.0) -> VBoxContainer:
	_clear()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", XUI.panel())
	panel.custom_minimum_size.x = width
	_layer.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	panel.add_child(col)
	col.add_child(XUI.label(title, XUI.FONT_SIZE, XUI.SYSTEM))
	column = col
	panel.resized.connect(func(): panel.position = (get_viewport_rect().size - panel.size) / 2.0)
	return col


func _add(b: Button, fn: Callable) -> void:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(fn)
	column.add_child(b)


## 窗口页的「返回／取消」按钮：同时登记成取消键的去处（见 _back）
func _add_back(text: String, fn: Callable) -> void:
	var b := XUI.button(text)
	b.name = "WindowBack"
	_add(b, fn)
	_back = fn


## 平台三期：原版二合一包标题右上的「导入存档」「导出存档」（只在触屏；虚拟按键「隐藏按键」在它们右边）。
## 刘海机右缩进或调过按键位置，「隐藏按键」（存档键回退成所有页面显示时连同存档键）挡在这一行时，两个按钮整体往左让（审查 50 P2-1）。
func _add_transfer_buttons() -> void:
	var top := maxf(8.0, XPlatform.safe_insets(get_viewport())[1])
	var right := 1160.0
	var pad := XTouchControls.instance
	if pad != null:
		var row := Rect2(940.0, top, 220.0, 40.0)
		for key in ["hide", "save"]:
			if pad.rects.has(key) and (key == "hide" or pad.save_shown()) and (pad.rects[key] as Rect2).intersects(row):
				right = minf(right, (pad.rects[key] as Rect2).position.x - 10.0)
	for spec in [["ImportSave", "导入存档", right - 220.0, _import_save], ["ExportSave", "导出存档", right - 105.0, _export_save]]:
		var b := Button.new()
		b.name = spec[0]
		b.text = spec[1]
		b.position = Vector2(spec[2], top)
		b.size = Vector2(105, 40)
		b.add_theme_font_size_override("font_size", 16)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(spec[3])
		_layer.add_child(b)


## 一句话结果页（导入导出用）
func _notice(title: String, text: String) -> void:
	_window(title)
	column.add_child(XUI.label(text))
	_add_back("返回", _title)
	_focus_first()


## 导出：选已有存档 → 系统「另存为」（原版 exportSave）
func _export_save() -> void:
	var slots := range(1, XSave.SLOTS + 1).filter(func(n): return XSave.exists(n))
	if slots.is_empty():
		_notice("导出存档", "还没有可导出的存档，请先在游戏中保存。")
		return
	_window("导出存档：选择存档（导出最近一次保存的进度）")
	for slot in slots:
		_add(XUI.button(XSave.summary(slot)), _export_slot.bind(slot))
	_add_back("取消", _title)
	_focus_first()


func _export_slot(slot: int) -> void:
	var out := XSaveTransfer.export_text(slot)
	if out.has("error"):
		_notice("导出存档", "存档未导出：" + str(out.error))
		return
	var opened := XSaveTransfer.pick(true, XSaveTransfer.file_name(slot, bool(out.get("tianqi", false))), func(path: String):
		if path == "":
			_title()
			return
		var err := XSaveTransfer.write_file(path, out.text)
		_notice("导出存档", "存档未导出：" + err if err != "" else "已导出存档 %d。" % slot))
	if not opened:
		_notice("导出存档", "这台设备打不开系统文件选择，导出不了。")


## 导入：先选 JSON、检查格式，再选存档位（原版 importsavejson → prepareJSONImport）
func _import_save() -> void:
	var opened := XSaveTransfer.pick(false, "", func(path: String):
		if path == "":
			_title()
			return
		var got := XSaveTransfer.read_import(path)
		if got.has("error"):
			_notice("导入存档", "存档未导入：" + str(got.error))
			return
		_choose_import_slot(got.data, got.get("crown", {}) if got.get("crown") is Dictionary else {}))
	if not opened:
		_notice("导入存档", "这台设备打不开系统文件选择，导入不了。")


func _choose_import_slot(data: Dictionary, crown: Dictionary = {}) -> void:
	_window("导入存档：选择存档位（已有存档会先备份一份再覆盖）")
	var grid := GridContainer.new()
	grid.columns = 2
	column.add_child(grid)
	for slot in range(1, XSave.SLOTS + 1):
		var b := XUI.button(XSave.summary(slot))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_import_slot.bind(slot, data, crown))
		grid.add_child(b)
	_fit_slot_grid(grid)
	_add_back("取消", _title)
	_focus_first()


func _import_slot(slot: int, data: Dictionary, crown: Dictionary = {}) -> void:
	var err := XSaveTransfer.import_to(slot, data, crown)
	_notice("导入存档", "存档未导入：" + err if err != "" else "已导入到存档 %d，可在「旧的回忆」读取。" % slot)


## 旧的回忆：YEP_SaveCore 的读档页（XSaveScene 读档模式）；读到档进地图，取消回标题
func _choose_save() -> void:
	_clear()
	var page := XSaveScene.new()
	page.name = "LoadPage"
	page.mode = "load"
	page.use_skin = XTianqiTitle.available() and XTianqiTitle.skin_on()   # T292：天启篇新标题进来用新界面，重制版旧标题保持旧界面（O-467）
	_layer.add_child(page)
	page.loaded.connect(func():
		XHonghuangMonument.arm_entry()
		get_tree().change_scene_to_file(MAP_SCENE))
	page.closed.connect(_title)


func _focus_first() -> void:
	for c in column.get_children():
		if c is Button and not c.disabled:
			c.grab_focus.call_deferred()
			return
		if c is GridContainer and c.get_child_count() > 0:
			c.get_child(0).grab_focus.call_deferred()
			return


## 标题「新的游戏」：天启篇开局（XTianqi.new_game_enabled：开关开着，发行构建另要 RELEASE_OPEN）或原版开局
func _on_new_game() -> void:
	if XTianqi.new_game_enabled():
		_tq_slot()
	else:
		_new_game()


# ---- 天启篇开局（XTianqi）：选存档位 → 选难度 → 随机阵容 → 进大厅 ----
var _tq_rng := RandomNumberGenerator.new()


## 新界面（T102，开局界面提案 v0.2）：门同标题页 XTianqiTitle.skin_on()（「界面风格」选原版、发行没开放时照旧画 MV 窗口）。
## 三页画在 XTianqiStartPage 里，column 指向它的 stage（测试和 _btn_text 照旧在 column 里找按钮），取消键交给页面的 cancel()。
func _tq_skin() -> bool:
	return XTianqiTitle.skin_on()


func _tq_page() -> XTianqiStartPage:
	_clear()
	var p := XTianqiStartPage.new()
	_layer.add_child(p)
	return p


## 原版 Map001 开头选的固定存档位，之后存档都存这一格（证道删档也靠它）。
## focus_slot：新界面光标停哪一格（从难度页退回时停在刚才那格；0＝第一个空格）
func _tq_slot(focus_slot := 0) -> void:
	if _tq_skin():
		var p := _tq_page()
		p.build_slots(focus_slot, _tq_difficulty, _title)
		column = p.stage
		_back = p.cancel
		return
	_window("选择存档位（开局后一直存在这一格）", 760.0)
	var grid := GridContainer.new()
	grid.columns = 2
	column.add_child(grid)
	for slot in range(1, 11):
		var b := XUI.button(XSave.summary(slot))
		b.name = "TianqiSlot%d" % slot
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_tq_slot_chosen.bind(slot))
		grid.add_child(b)
	_fit_slot_grid(grid)
	_add_back("返回", _title)
	_focus_first()


## 存档位两列（T095，Kyo 11-16「左列选中不显示光标」）：存档摘要长（角色名＋地图名＋时间）时两列加起来比屏幕宽，
## 面板左边出了屏幕，左列的光标（选中条左边的小三角）画在屏幕外。两列放不下就改一列（10 格＋返回一列也放得下）
func _fit_slot_grid(grid: GridContainer) -> void:
	var panel := grid.get_parent().get_parent() as Control
	if panel == null:
		return
	var fit := func():
		if grid.columns > 1 and panel.size.x > get_viewport_rect().size.x - 32.0:
			grid.columns = 1
			panel.reset_size.call_deferred()   # 面板不在容器里，不会自己缩回去
	panel.resized.connect(fit)


func _tq_slot_chosen(slot: int) -> void:
	if not XSave.exists(slot):
		_tq_difficulty(slot)
		return
	_window("%d 号存档位已有存档" % slot)
	column.add_child(XUI.label("开始新的一局后，第一次到达方桌大厅时会覆盖这一格。"))
	_add(XUI.button("覆盖它"), _tq_difficulty.bind(slot))
	_add_back("换一格", _tq_slot)
	_focus_first()


## 五档难度（证道暂未开放）。focus_key：新界面从阵容页退回时光标停在刚才那档
func _tq_difficulty(slot: int, focus_key := "") -> void:
	if _tq_skin():
		var p := _tq_page()
		p.build_difficulty(slot, focus_key, func(key: String): _tq_lineup(slot, key, []), _tq_slot.bind(slot))
		column = p.stage
		_back = p.cancel
		return
	_window("选择难度", 760.0)
	for d in XTianqi.DIFFICULTIES:
		var lock := XTianqi.locked(d.key)
		var b := XUI.button("%s　　%s%s" % [d.name, d.desc, "（暂未开放）" if lock else ""], 76)
		b.name = "TianqiDifficulty_" + str(d.key)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var tex := XTianqi.badge_path(d)
		if ResourceLoader.exists(tex):
			b.icon = load(tex)
			b.expand_icon = false
			b.add_theme_constant_override("icon_max_width", 64)
		b.disabled = lock
		if XTianqiZhengdaoWipe.confirm_needed(str(d.key)):
			_add(b, _tq_zhengdao_confirm.bind(slot))   # T627：证道全灭即删档，二次确认
		else:
			_add(b, _tq_lineup.bind(slot, str(d.key), []))
	_add_back("返回", _tq_slot)
	_focus_first()


## 证道二次确认（T627，旧窗口画法；新界面在 XTianqiStartPage._confirm_zhengdao）：光标默认停「再想想」
func _tq_zhengdao_confirm(slot: int) -> void:
	_window(XTianqiZhengdaoWipe.confirm_title(), 760.0)
	column.add_child(XUI.label(XTianqiZhengdaoWipe.confirm_body(slot)))
	var yes := XUI.button(XTianqiZhengdaoWipe.CONFIRM_YES)
	yes.name = "ZhengdaoConfirmYes"
	_add(yes, _tq_lineup.bind(slot, XTianqiZhengdaoWipe.KEY, []))
	_add_back(XTianqiZhengdaoWipe.CONFIRM_NO, _tq_difficulty.bind(slot, XTianqiZhengdaoWipe.KEY))
	var no := column.get_node_or_null("WindowBack") as Button
	if no != null:
		no.grab_focus.call_deferred()


## 随机阵容：5 人，第一个是 1 号位；不满意就重抽，次数不限。本机开发闸门开启时（XTianqi.local_free_pick）允许按当前难度规则自选角色。
func _tq_lineup(slot: int, key: String, lineup: Array) -> void:
	if lineup.is_empty():
		_tq_rng.randomize()
		lineup = XTianqi.roll_lineup(key, _tq_rng)
	if _tq_skin():
		var p := _tq_page()
		var b: Dictionary = p.build_lineup(slot, key, lineup, _tq_difficulty.bind(slot, key),
			func(picked: Array): _tq_lineup(slot, key, picked))
		(b.reroll as Button).pressed.connect(func(): _tq_lineup(slot, key, []))
		(b.confirm as Button).pressed.connect(_tq_start.bind(slot, key, lineup))
		(b.back as Button).pressed.connect(_tq_difficulty.bind(slot, key))
		column = p.stage
		_back = p.cancel
		return
	var d := XTianqi.difficulty(key)
	var super_cap := int(d.super_cap)
	var cap_text := "无法获得超强者" if super_cap <= 0 else "同一场最多上阵 %d 名超强者" % super_cap
	if super_cap > 0 and XTianqi.HELPER_RULES and bool(d.get("helper_super", false)):
		cap_text += "，助力位可再放 1 名"  # D57：只有证道的助力位能放超强者
	_window("随机阵容 · %s（%s）" % [d.name, cap_text], 760.0)
	for i in lineup.size():
		var row := _tq_actor_row(int(lineup[i]), i == 0)
		row.name = "TianqiActor%d" % i   # 同新界面的角色卡：测试按名字和 meta 取阵容
		row.set_meta("actor_id", int(lineup[i]))
		row.set_meta("actor_name", XTextFix.actor_rec_name(int(lineup[i]), true))
		column.add_child(row)
	var roll := XUI.button("重新随机")
	roll.name = "TianqiReroll"
	_add(roll, func(): _tq_lineup(slot, key, []))
	if XTianqi.local_free_pick():
		var fp_btn := XUI.button("自选角色（开发）")
		fp_btn.name = "TianqiFreePick"
		_add(fp_btn, func():
			var prev_back := _back
			var dlg := XTianqiFreePick.open(_layer, key, lineup, 0,
				func(picked: Array): _tq_lineup(slot, key, picked),
				func():
					_back = prev_back
					if is_instance_valid(fp_btn):
						fp_btn.grab_focus())
			if dlg != null:
				_back = dlg.cancel)
	var ok := XUI.button("就是他们了")
	ok.name = "TianqiConfirm"
	_add(ok, _tq_start.bind(slot, key, lineup))
	_add_back("返回", _tq_difficulty.bind(slot))
	_focus_first()


func _tq_actor_row(id: int, first: bool) -> Control:
	var rec := XTianqiFukong.actor_rec_for(id, true, XDB.rec("Actors", id))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var face := TextureRect.new()
	face.custom_minimum_size = Vector2(56, 56)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if str(rec.get("faceName", "")) != "":
		face.texture = XUI.face_texture(str(rec.faceName), int(rec.get("faceIndex", 0)))
	row.add_child(face)
	var tier := XTianqiSkills.tier_of(id, true)  # 天启篇档位名单
	var fallback_color := XUI.text_color(17) if tier == XTier.SUPER else XUI.text_color(23) if tier == XTier.STRONG else XUI.TEXT
	var color := XTianqiActorQuality.legacy_color_for_tier(tier, fallback_color, true)
	var lbl := XUI.label("%s%s" % [XTextFix.actor_rec_name(id, true), "　（1 号位）" if first else ""])
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	row.add_child(XUI.label(tier, XUI.FONT_SIZE, color))
	if not XTianqiActorQuality.on(null, true):
		return row
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.12, 0.72)
	sb.border_color = Color(color, 0.78)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", sb)
	card.add_child(row)
	return card


func _tq_start(slot: int, key: String, lineup: Array) -> void:
	if not XTianqi.lineup_ok(key, lineup):
		_tq_lineup(slot, key, [])
		return
	XTianqi.start_new_game(slot, key, lineup)
	get_tree().change_scene_to_file(MAP_SCENE)


## Scene_Title.commandNewGame → DataManager.setupNewGame：空队伍、难度为初始值，站在 Map001 起点，开局事件自动执行
func _new_game() -> void:
	XState.new_game_blank()
	XHonghuangMonument.arm_entry()
	get_tree().change_scene_to_file(MAP_SCENE)
