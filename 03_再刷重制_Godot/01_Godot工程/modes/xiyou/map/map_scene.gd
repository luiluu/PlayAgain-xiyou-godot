class_name XMapScene
extends Node2D
## 西游地图场景：图块（下层/上层）、角色、事件、镜头、遇敌，并为事件解释器提供画面服务。
## 只放切片配置 keepEvents 里列出的事件（"*" 为整张图的事件，开局三张图照原版全放）。
## 自动执行事件照 MV：解释器空闲时每帧找第一个满足条件的自动执行事件运行（场所移动后旧事件剩下的指令照常在新地图执行完）。

signal busy_changed(busy: bool)

const TS := MVTiles.TILE_SIZE

var map_id := 0
var map_data: Dictionary
## 283 更改战斗背景（Game_Map.changeBattleback）设的 [背景1, 背景2]，存在 XState.battleback（随存档）；
## 换到别的地图时清掉（Game_Map.setup 重设为地图指定的），同图移动与读档不清（performTransfer 只在换图时 setup）
var battleback_override: Array:
	get:
		return XState.current.battleback if XState.current else []
var lower: MVTilemap
var upper: MVTilemap
var chars: Node2D
var player: MVPlayer
var followers: Array[MVFollower] = []
var events: Array[MVEvent] = []
var camera: Camera2D
var ui: CanvasLayer
var message: XMessageBox
## 场所移动的黑幕（Scene_Base._fadeSprite，fadeOutForTransfer）：原版建出时加在场景最上，盖住窗口和全部界面；
## 自己一层 CanvasLayer（layer 80），在 ui（10）之上；成就弹窗（85，原版之后才加进场景）、提示（XToast 90，原版网页层）、
## 触屏按键（120）仍在它上面（ui-zorder1）
var fader: ColorRect
## 事件 221／222 的淡出淡入（$gameScreen 亮度，Spriteset_Base._fadeSprite）：在地图画面之上、窗口之下，
## 「淡出后显示文字」时文字和选项照样显示在黑底上；跟场所移动的黑幕分开，移动时不会把 221 的黑掀掉（ui-zorder1）
var screen_fader: ColorRect
var screen_fx: XScreenFxView
var bgm: AudioStreamPlayer
var se: AudioStreamPlayer
var bgs: AudioStreamPlayer
var me: AudioStreamPlayer
var hud: Control
var map_hud: XMapHUD
var transfer_page: XMapTransferScene
## 事件打开的独立页面（商店、存档页、仓库、图鉴……，原版各是 SceneManager.push 出去的单独场景），存档键看它决定显示与否。
var _scene_pages: Array = []
## 安卓商店页存档键按了没反应：原版 Mehmet_GhostButtons 只在 Scene_Map／Scene_Menu 建存档键，Scene_Shop 等页面没有；
## 重制这些页面挂在地图下，触屏存档键原规则只排除了战斗与菜单子页面，漏了事件打开的页面，而事件进行中一键存档热键不响应，
## 于是键在、按了没反应。回退开关 = false：回到原规则（这些页面也显示存档键）（cc DH 2026-11-06，O-213）。
static var SCENE_PAGE_HIDES_SAVE := true
var hang_overlay: XHangUpOverlay
var difficulty_notice: XDifficultyNoticeCanvas
## O-015：事件、对话、战斗之外才挂机走动与自动存档（原版事件进行中角色也会继续随机走动，存档可能存进半段剧情）。
const SAFE_HANG_UP := true
var _map_busy := false
## 战斗从开场演出到收尾独占地图，事件自己的 busy 仍由事件负责。
var _battle_active := false
var _in_battle := false  # 战斗画面已接管地图。
var busy: bool:
	get:
		return _map_busy or _battle_active
	set(value):
		_map_busy = value
var encounter_count := 0.0
var skipped_log: Array = []
var toasts: Array = []              # 出现过的提示文字（测试核对用）
var popups: Array = []              # 出现过的获得提示文字（测试核对用）
var animations_shown: Array = []    # 播过的动画 {target: 事件号（玩家 0）, anim, frame: 物理帧号}（测试核对用）
var _pending_popups: Array = []     # 本帧获得的物品（MOG_TreasurePopup 按帧成批，序号决定错开）
var _bgm_name := ""
var _stage4_bgm_replaced := false
var _menu_open := false
var _hotkeys := XMapHotkeys.new()
var _milestone_tick := 0
var _honghuang_clear_tick := 0
var _backup_until := 0
## Scene_Map.create / update：变量 21（副本）为 0 时建出地图传送按钮，建出后到下次换场景前一直在
var _transfer_shown := false
## O-012：事件/对话期间不开放地图传送（原版事件中也能打开并传送）。设 false 恢复。
const SAFE_TRANSFER_BUTTON := true
var _map_name_tween: Tween
## O-011：事件/消息期间不开放地图备份，避免保存一半剧情（解释器当前不序列化）。
const SAFE_HUD_ACTIONS := true
## O-036：这些事件页执行完、事件换到别的页时，接着按新页再执行一次（键「地图:事件:页下标」）。
## 大厅传送门（Map004 事件 36）第 3 页（开关 686「前往20层」）在变量 20＝21 时只关掉 686、什么都不显示，
## 二十层通关后第一次按门没有反应，要再按一次才出楼层菜单；这里关掉后直接出楼层菜单。设 {} 恢复原版。
const RERUN_AFTER_PAGE := {"4:36:2": true}
## O-117：乘飞艇时（含升降中）地图传送按钮不可用、不能开始挂机。原版 MapTransferPlugin 与 XdRs_HangUp 都不看载具，
## 飞行中能把飞艇带进楼层地图、越墙降落，挂机还会带着飞艇乱飞。设 false 恢复原版。
static var SAFE_AIRSHIP_MENU := true  # O-117；测试要切回原版，用 static var
## O-338：原版「确定键、角色下方、无图、只做场所移动」的门（8 号当铺进出、地下水栽培、超越大厅等 34 处）
## 要站上去再按确定，只有鼠标点那格走过去才自动进（Game_Player.triggerTouchActionD1）；安卓摇杆走上去不进，玩家反馈 v0.01。
## 开着时这类门踩上就进（挂机走动不进）；false 回到原版。判定见 MVEvent.is_plain_door。
static var STEP_ON_DOORS := true
## T507（玩家反馈 v0.04「站在传送门／NPC 前按 1 快捷回程，先弹面前的对话，后传送；连点就进了深渊、回程没了」）：
## 快捷键（YEP_ButtonCommonEvents）在物理帧里只「预约」公共事件，要到这一帧的 _process 才开跑；同一物理帧里玩家的确认键／点到了目的地／
## 撞上、踩上的事件只看 busy，就先把面前的事件跑起来，预约的回城排到它后面。原版 Game_Map.update 先 setupStartingEvent
## （预约的公共事件优先），解释器一跑玩家这一帧就动不了。开着时：有预约的公共事件就先跑它，这一下确认／点按／接触不调查地图事件。
## false 回到旧行为。
static var RESERVED_FIRST := true
## Game_Vehicle.maxAltitude：飞艇升到 48 才能飞（canMove 要 isHighest），降到 0 才算下完
const AIRSHIP_MAX_ALTITUDE := 48
## 飞艇影子（Spriteset_Map.createShadow：system/Shadow1，锚点底边中点，z 6 在飞艇 z 5 之上）；挂在飞艇精灵下跟着它的格子位置，
## 不跟高度（位置里减回去）
const AIRSHIP_SHADOW_Z := MVCharacter.ABOVE_UPPER_Z + 1
## 飞艇（Game_Map.airship）的地图精灵：画面上移 altitude（Game_Vehicle.screenY），驾驶或升降中在上层图块之上
var airship: MVCharacter
var airship_shadow: Sprite2D
## 头顶名牌（Star_Designation）：玩家与飞艇的精灵各一张，见 XDesignationPlate
var player_plate: XDesignationPlate
var airship_plate: XDesignationPlate
## Game_Player._vehicleGettingOn／_vehicleGettingOff 与上下载具时的 gatherFollowers（不随档，读档时按飞艇状态补，见 _place_vehicle）
var _vehicle_getting_on := false
var _vehicle_getting_off := false
var _vehicle_gathering := false
## 正在放的地图 BGM（AudioManager.saveBgm：上飞艇时存成 walking_bgm）
var _bgm_audio = null
## 大厅初步异化叠加层（XLobbyCorruption，只在 Map004 且漩涡二阶起才建；换图时释放）
var lobby_fx: XLobbyCorruption
## 四阶变身演出（T743，XLobbyStage4Transform）：事件自走暂停、镜头额外偏移（演出只写这一项）、换图代次、挂起凭据
var cine_hold := false
var cine_offset := Vector2.ZERO
var map_serial := 0
var stage4_hold_releases := 0       # 凭据交还次数（测试核对「只交还一次」）
var stage4_last_run := {}           # 上一次演出的结果（测试与调试读：真实时长、是否跳过／降级）
var _stage4_hold := {}
var _s4_bgm_plan := {}
var _s4_transform: XLobbyStage4Transform
var _s4_transform_running := false
## 冠军庆典大厅叠加层（XFestLobby，只在 Map004 且活动期间才建；换图时释放）
var fest_fx: XFestLobby
## 圣诞活动大厅叠加层（XXmasLobby，T797；只在 Map004 且西游档大厅可见阶段建；换图时释放）
var xmas_fx: XXmasLobby
## 圣诞活动常驻计时器（XXmasClock，T797；PROCESS_MODE_ALWAYS，在线取样红袜资格＋空闲落奖＋在图跨段刷新）
var xmas_clock: XXmasClock
## 西游大厅洪荒碑视觉层（XHonghuangMonumentView，只在 Map004、西游档且开关开着时才建；换图时释放）
var monument_fx: XHonghuangMonumentView
## 天启篇大厅方桌的裂纹（XTianqiTable，只在 Map004、天启篇存档才建；换图时释放）
var tianqi_table: XTianqiTable
var tianqi_knight: MVCharacter  # T1015：36 层路上的本线骑士（没有为 null）
## 正在跑的顶层事件号（run_event 期间；没有为 0）：叠加层看是不是漩涡过场
var running_event_id := 0
## 震屏（224／225 shake_screen）时发出：叠加层给漩涡弹回垫一声闷响
signal screen_shaken


static func slice() -> Dictionary:
	var d = XDB.load_json("slice.json")
	return d if d is Dictionary else {}


func _ready() -> void:
	XGraphics.smooth_node(self)  # 顺滑移动：地图里按物理帧走的人物、镜头在两帧之间补位置（XGraphics.motion_on）
	XPlatform.idle_probe = XHangUp.current_active  # 跨平台二期：后台补跑、挂机不锁屏看这个
	XPlatform.pause_hook = _on_app_pause  # 安卓切后台自动存档（XAutoSave）
	XPlatform.idle_stopper = XHangUp.stop_current  # 通知上按了「停止挂机」（android-bgidle1）
	# MV 画面底色为黑：比画面小的地图（开局 Map001/002 为 17×13）四周是黑的
	var backdrop := CanvasLayer.new()
	backdrop.layer = -100
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(black)
	add_child(backdrop)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	screen_fader = _black_rect()
	ui.add_child(screen_fader)
	message = XMessageBox.new()
	ui.add_child(message)
	var top := CanvasLayer.new()
	top.layer = 80
	add_child(top)
	fader = _black_rect()
	top.add_child(fader)
	_build_hud()
	ui.child_entered_tree.connect(_on_ui_page)
	_update_wide()  # 新界面 4A：宽屏横向铺满
	# EnemyNameColorByDifficulty 的提示位于窗口层之上，随地图快照进入战斗背景。
	difficulty_notice = XDifficultyNoticeCanvas.new()
	ui.add_child(difficulty_notice)
	difficulty_notice.clock.can_paint = _difficulty_notice_active
	bgm = AudioStreamPlayer.new()
	XAudio.bind(bgm, "BGM")
	add_child(bgm)
	se = AudioStreamPlayer.new()
	XAudio.bind(se, "SE")
	add_child(se)
	bgs = AudioStreamPlayer.new()
	XAudio.bind(bgs, "BGS")
	add_child(bgs)
	me = AudioStreamPlayer.new()
	XAudio.bind(me, "ME")
	add_child(me)
	me.finished.connect(_me_finished)
	camera = Camera2D.new()
	add_child(camera)
	screen_fx = XScreenFxView.new()
	screen_fx.camera = camera
	add_child(screen_fx)
	var s := XState.current
	# 天启篇进大厅过场「落印」（T103，XTianqiHallIntro）：只新开局播；load_map 之前先挂底盖住读图，
	# 播完或跳过才跑开局指令（问道号 prompt、refresh_events 放 EV020 首次到达存档），所以过场里不会弹问道号、不会存档
	var intro := XTianqiHallIntro.wanted()
	if intro:
		XTianqiHallIntro.cover(self)
	await load_map(s.map_id, s.x, s.y, s.direction)
	if XTianqi.has_pending():
		if intro:
			_set_busy(true)
			await XTianqiHallIntro.play(self)
		await _run_tianqi_opening()
	XAutosaveNotice.map_ready(self)  # YEP_X_Autosave：Scene_Map.createAllWindows 建 Window_Autosave，刚读过档就出「存档加载成功！」
	XZhenqi.map_start()  # T466：替身守层者首通补发提示
	XFestReward.map_start()  # 冠军庆典：读档时攒下的提示（剩币换精魂、回大厅看庆典）
	XItemMarks.deploy_start(XState.current)  # Scene_Map.start 包装：清出战栏里的超强者并提示
	XStarburstBooks.map_start(XState.current)  # 星爆三本被动书 Scene_Map.start 包装：老存档补发
	xmas_clock = XXmasClock.new()  # T797 圣诞常驻在线计时器（战斗／菜单中照常取样，回地图空闲落奖与跨段刷新）
	add_child(xmas_clock)
	xmas_clock.setup(self)


## 天启篇开局（XTianqi）：新游戏选完存档位、难度、阵容后直接到大厅，先在这里跑完替代原版开局三张图的指令（含引路人问道号），
## 跑完才放开自动执行事件（大厅 EV020 首次到达存档、学难度被动）
func _run_tianqi_opening() -> void:
	_set_busy(true)
	var interp := MVInterpreter.new(self, map_id, 0, XTianqi.take_pending())
	await interp.run()
	if not interp.skipped.is_empty():
		skipped_log.append_array(interp.skipped)
		print("[xiyou] 天启篇开局跳过 %d 条：%s" % [interp.skipped.size(), JSON.stringify(interp.skipped.slice(0, 3))])
	_set_busy(false)
	refresh_events()


## 天启篇通关抽角色（XTianqi.run_draw）：回到大厅、没有别的事件时由小小鱼主持；「稍后再选」留到下次回大厅
var _tianqi_draw_due := false

func _run_tianqi_draw() -> void:
	_set_busy(true)
	await XTianqi.run_draw(self, XState.current)
	await XTianqi.run_line_choice(self, XState.current)  # 选线排在抽角色后面，同一次回大厅里接着问；选了战争线接着跑本线开场
	_set_busy(false)
	refresh_events()


## 天启篇选线（XTianqi.run_line_choice，四线设计稿 v0.4 第 2 节；XTianqi.LINE_EVENT_OPEN）：和抽角色同一个时机，抽完才轮到它
func _run_tianqi_line() -> void:
	_set_busy(true)
	await XTianqi.run_line_choice(self, XState.current)
	_set_busy(false)
	refresh_events()


## 天启篇四线（XTianqiLine）：本线的楼层节点（15 层回声、25 层传闻等）第一次到时说一次（换图时置位，不忙时跑）
var _tianqi_line_due := false

func _run_tianqi_line_arrival() -> void:
	_set_busy(true)
	await XTianqiLine.run_arrival(self, XState.current, map_id)
	_set_busy(false)
	refresh_events()


## Scene_Map.stop 包装：地图上开了别的画面（战斗、商店、各种页面；输入文字 prompt 与批量抽奖的数量框不算）就不再回物品页
func _on_ui_page(node: Node) -> void:
	if not node is XTextPrompt and not node is XCasinoDialog:
		XItemBagReturn.scene_opened(XState.current)
	if not _wide_aware(node):  # 新界面 4A：按 1280 排的旧页面开着时收回 16:9，关了再铺满
		_legacy_pages += 1
		node.tree_exited.connect(func():
			_legacy_pages = maxi(_legacy_pages - 1, 0)
			if is_inside_tree():
				_update_wide.call_deferred(), CONNECT_ONE_SHOT)
		_update_wide()


## ---- 新界面 4A：地图横向铺满（XSkin4A.WIDE_V2）----
## 地图本身（镜头、天气、HUD、对话框、提示条）都按可见宽度摆；旧页面按 1280 排，所以地图只在「没开旧页面、没开菜单」时申请铺满。
## 主菜单（XMenu）、传送页、新皮肤模板页自己会按需 request_wide；战斗自己申请。离开地图时令牌节点跟着释放，拉伸方式自动还原。
var _wide_token: Node = null
var _legacy_pages := 0


## 加进 ui 层但不算「旧页面」的：地图自己的叠加层、黑幕、战斗（自己管铺满）、新皮肤的全屏页（自己管）、大厅氛围小字
func _wide_aware(node: Node) -> bool:
	return node is XSceneFade or node is XBattleScene or node is XDifficultyNoticeCanvas or node is XHangUpOverlay \
		or node == hud or node == message or node == screen_fader or node.is_in_group(XUiSkin.FULLSCREEN_GROUP) \
		or node is Label   # 大厅氛围小字（XLobbyCorruption）


func _update_wide() -> void:
	var want := XSkin4A.wide_on() and is_inside_tree() and not _menu_open and _legacy_pages == 0
	if want and _wide_token == null:
		_wide_token = Node.new()
		_wide_token.name = "WideToken"
		add_child(_wide_token)
		XSkinLayout.request_wide(_wide_token)
	elif not want and _wide_token != null:
		var t := _wide_token
		_wide_token = null
		remove_child(t)   # tree_exiting 里还原拉伸方式（XSkinLayout 计数）
		t.free()


func wide_active() -> bool:
	return _wide_token != null


func _difficulty_notice_active() -> bool:
	return not _in_battle and not _menu_open and transfer_page == null


func _exit_tree() -> void:
	_cancel_stage4_transform()
	_cancel_rift4_anim()
	_drop_stage4_hold()
	# 叫停并行解释器后再发一帧：等着 parallel_frame 的协程当场醒来、看到已叫停就收尾，不留挂起的协程到退出（资源未释放）
	_stop_parallels()
	parallel_frame.emit()
	if XPlatform.pause_hook == Callable(self, "_on_app_pause"):
		XPlatform.pause_hook = Callable()
	# 地图销毁前解除全局计时器的回调，不能留到下一帧再检测已释放的闭包。
	if is_instance_valid(difficulty_notice) and is_instance_valid(difficulty_notice.clock):
		var clock := difficulty_notice.clock
		if clock.can_paint == _difficulty_notice_active:
			clock.can_paint = Callable()


func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.theme = XUI.theme()
	ui.add_child(hud)
	map_hud = XMapHUD.new()
	hud.add_child(map_hud)
	# XdRs_HangUp 的快捷界面与挂机提示：地图和战斗都显示，放在 ui 最上层（战斗开始时再提到最上）
	hang_overlay = XHangUpOverlay.new()
	ui.add_child(hang_overlay)
	hang_overlay.toggle_requested.connect(toggle_hang_up)
	map_hud.backup_requested.connect(backup_game)
	map_hud.transfer_requested.connect(open_transfer)
	map_hud.return_requested.connect(return_to_hub)
	# 地图名（Olivia_MapDisplayNameCore，正式版改为居中）：窗口宽 1280、高 36，从 y=18 滑到 48 淡入，停留，再滑到 78 淡出（各 60 帧）
	var plate := XMVCanvas.new()
	plate.name = "MapNamePlate"
	plate.size = Vector2(1280, 36)
	plate.position = Vector2(0, 18)
	plate.modulate.a = 0.0
	plate.painter = _paint_map_name
	hud.add_child(plate)


var map_name_text := ""
## T361（F-09）回退开关：新皮肤地名横幅底提到 0.95、字晚于底淡入、淡入淡出缩到 0.3 秒（滑动仍 1 秒）；false＝回到底 0.84、整块 1 秒淡
static var MAP_NAME_BACKDROP_V2 := true
var _map_name_fade := 1.0  # T361 P1-1：地名横幅淡入进度（底先到满、字后出）

## 正式版改过的 Window_MapName.refresh：暗底从 640−80×1.5 起、宽＝字宽＋160（左半由透明渐到 0.6 黑、右半渐回透明），
## 文字以 640 为中心
func _paint_map_name(c: XMVCanvas) -> void:
	var text := displayed_map_name()
	if text == "":
		return
	if XUiSkin.on():
		var vw := c.size.x
		var cx := vw / 2.0
		var f := XUiSkin.font("title")
		var fs := XUiSkin.FS_CARD
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var bw := maxf(280.0, tw + 112.0)
		var bh := 44.0
		var bx := cx - bw / 2.0
		# T361（F-09）：底 0.84→0.95（纯白雪地上字对比 ≥ 4.5:1）；淡入淡出时字比底晚出（相对透明度 clamp(2m−1)/m）
		var dark := Color(0.04, 0.04, 0.05, 0.95 if MAP_NAME_BACKDROP_V2 else 0.84)
		# 与 difficulty_notice 同口径：淡入进度 v 前半段只升底（modulate＝min(1, 2v)），v≥0.5 底已满后字才出
		var m := c.modulate.a
		var ta := (clampf(_map_name_fade * 2.0 - 1.0, 0.0, 1.0) / maxf(m, 0.001) if m > 0.0 else 0.0) if MAP_NAME_BACKDROP_V2 else 1.0
		var clear := Color(0.04, 0.04, 0.05, 0.0)
		var wing := 56.0
		c.gradient(Rect2(bx - wing, 0.0, wing, bh), clear, dark)
		c.draw_rect(Rect2(bx, 0.0, bw, bh), dark)
		c.gradient(Rect2(bx + bw, 0.0, wing, bh), dark, clear)
		var gold := Color(XUiSkin.GOLD, 0.55)
		c.draw_line(Vector2(bx, 0.5), Vector2(bx + bw, 0.5), gold, 1.0)
		c.draw_line(Vector2(bx, bh - 0.5), Vector2(bx + bw, bh - 0.5), gold, 1.0)
		var tick_x1 := bx + 18.0
		var tick_x2 := bx + bw - 18.0
		var mid_y := bh / 2.0
		for tx_d in [tick_x1, tick_x2]:
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(tx_d, mid_y - 3.5), Vector2(tx_d + 3.5, mid_y),
				Vector2(tx_d, mid_y + 3.5), Vector2(tx_d - 3.5, mid_y)
			]), Color(XUiSkin.GOLD, 0.85))
		var tx := roundf(cx - tw / 2.0)
		var ty := roundf(bh / 2.0 + fs * 0.36)
		c.draw_string(f, Vector2(tx, ty + 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.8 * ta))
		c.draw_string(f, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(XUiSkin.TEXT, ta))
		return
	c.font = XUI.font()
	c.clean_text = false
	var tw := c.text_width(text)
	var distance := 80.0
	var w := tw + distance * 2.0
	var bx := 640.0 - distance * 1.5
	var dark := Color(0, 0, 0, 0.6)
	var clear := Color(0, 0, 0, 0)
	c.gradient(Rect2(bx, 0, w / 2.0, 36), clear, dark)
	c.gradient(Rect2(bx + w / 2.0, 0, w / 2.0, 36), dark, clear)
	c.text(text, 640.0 - w / 2.0 + distance, 0, tw + 2, "left", XUI.TEXT, 26, 34)


func displayed_map_name() -> String:
	if is_instance_valid(lobby_fx) and lobby_fx.name_glitch_text != "":
		return lobby_fx.name_glitch_text
	return map_name_text


func _show_current_map_name(entering := false) -> void:
	var text := str(map_data.get("displayName", ""))
	# 天启篇 34～36 层、七印祭坛借图时用新名字
	_show_map_name(XTianqiQiyin.map_name(XState.current, map_id, XTianqiSummit.map_name(XState.current, map_id, text)), entering)


func _show_map_name(text: String, entering := false) -> void:
	# 快速连续场所移动时，上一张地图的 tween 不能继续改新地图名的位置/透明度。
	if _map_name_tween:
		_map_name_tween.kill()
	if is_instance_valid(lobby_fx):
		lobby_fx.clear_name_glitch()
	var plate: XMVCanvas = hud.find_child("MapNamePlate", true, false)
	if XUiSkin.on():
		plate.size = Vector2(get_viewport().get_visible_rect().size.x, 44.0)
		plate.clean_text = true
	else:
		plate.size = Vector2(1280, 36)
		plate.clean_text = false
	map_name_text = text
	plate.queue_redraw()
	if text == "":
		plate.modulate.a = 0.0
		return
	plate.position.y = 18
	plate.modulate.a = 0.0
	_map_name_fade = 0.0
	_map_name_tween = plate.create_tween()
	var t := _map_name_tween
	var fast := MAP_NAME_BACKDROP_V2 and XUiSkin.on()
	t.tween_property(plate, "position:y", 48.0, 1.0)
	if fast:   # 字的透明度跟着 modulate 算，淡入淡出时每步重画
		t.parallel().tween_method(_plate_alpha.bind(plate), 0.0, 1.0, 0.3)
	else:
		t.parallel().tween_property(plate, "modulate:a", 1.0, 1.0)
	if entering and is_instance_valid(lobby_fx) and lobby_fx.roll_name_glitch(text):
		var fade_in := 0.3 if fast else 1.0
		var start := fade_in + XLobbyCorruption.NAME_GLITCH_DELAY - 1.0 # 滑入占了首秒
		t.tween_interval(start)
		t.tween_callback(lobby_fx.start_name_glitch.bind(plate))
		var glitch_seconds := lobby_fx.name_glitch_seconds()
		t.tween_interval(glitch_seconds)
		t.tween_callback(lobby_fx.clear_name_glitch)
		var remaining := 1.0 - start - glitch_seconds
		if remaining > 0.0:
			t.tween_interval(remaining)
	else:
		t.tween_interval(1.0)
	t.tween_property(plate, "position:y", 78.0, 1.0)
	if fast:
		t.parallel().tween_method(_plate_alpha.bind(plate), 1.0, 0.0, 0.3).set_delay(0.7)
	else:
		t.parallel().tween_property(plate, "modulate:a", 0.0, 1.0)


func _plate_alpha(v: float, plate: CanvasItem) -> void:
	_map_name_fade = v
	plate.modulate.a = minf(1.0, v * 2.0) if MAP_NAME_BACKDROP_V2 and XUiSkin.on() else v
	plate.queue_redraw()


func load_map(id: int, x: int, y: int, d: int) -> void:
	var s := XState.current
	# 离图或同图重定位：先撤演出（快照、镜头、特效、输入、本次音量写入），再丢挂起凭据
	map_serial += 1
	var s4_unlanded := _s4_transform_running or not _stage4_hold.is_empty()   # 演出或漫画凭据还挂着（热切前后都算，下面再看大厅落没落）
	_cancel_stage4_transform()
	_cancel_rift4_anim()
	_drop_stage4_hold()
	_tianqi_draw_due = id == XTianqi.HALL_MAP  # 天启篇：每次到大厅查一次通关抽角色
	_tianqi_line_due = true  # 天启篇四线：每次换图查一次楼层节点
	# Game_Player.performTransfer：新地图 ID 与当前相同时不 $gameMap.setup，事件（位置、朝向、强制路线、页、消除）原样保留，
	# 只重新放置玩家与跟随者（locate：synchronize、makeEncounterCount）；场景本身照常重建（地图名、自动播放、传送按钮）
	if id == map_id and id == s.map_id and chars != null and is_instance_valid(chars):
		XMapTransfer.on_arrive(s, id)
		_reset_transfer_button()
		_clear_treasure_popups()
		camera.reparent(self)
		for c in followers + [player]:
			if c != null and is_instance_valid(c):
				chars.remove_child(c)
				c.queue_free()
		# T743 R1 P2-1：同图重定位不重建大厅。演出在热切前被撤（或漫画凭据挂着、演出还没开）时阶段号已是 4、大厅仍三阶，
		# 旧解释器又按 map_serial 收掉、不会再调入口；而 _place_party 的自动放曲按阶段号放四阶曲。这里先把大厅瞬间落到四阶
		# （同跳过终态、同换图回来与读档），画面、maxStage 与曲配套。热切后被撤的已是四阶，refresh 不会走到
		if s4_unlanded and id == XLobbyCorruption.MAP_ID and is_instance_valid(lobby_fx) and not lobby_fx._s4_applied:
			lobby_fx.refresh_stage4()
		_place_party(x, y, d)
		_show_current_map_name()
		return
	# 换图：旧图事件的并行解释器随 $gameMap.setup 丢弃，这里先叫停，免得等待中的协程在节点释放前后接着执行
	if is_instance_valid(lobby_fx):
		lobby_fx.suspend_stage3_audio()
	if map_id == XLobbyCorruption.MAP_ID and not XTianqi.active(s):
		bgm.pitch_scale = 1.0
	_stop_parallels()
	for n in [lower, upper, chars]:
		if n:
			n.queue_free()
	events.clear()
	if id != s.map_id:
		s.battleback = []
		s.erased_events.clear()
		s.map_events = {}
	map_id = id
	map_data = XDB.map(id)
	XAlienBattle.on_map_setup(s, s.map_id, id)  # Leviathan Game_Map.setup 包装：未知存在记来源地图（异化 Boss 来源用）
	XYunshangOrders.on_map_setup(s, s.map_id, id)  # 云裳 Game_Map.setup 包装：未知战斗记来源地图（不朽天丝用）
	XAbyssMerchant.on_map_setup(s, s.map_id, id)  # 深渊商人 Game_Map.setup 包装：商人路线地图开新一轮
	XRift.on_map_setup(id)  # 时空漩涡二阶段：记进图次数（rift2 不在刚播完 rift1 的同一次进大厅播）
	XRift.backfill_from_save(s, id)  # T486：旧档自开关 A 开着、配置缺 rift1／rift2 时补记（重装导回存档卡二阶）
	s.map_id = id
	XTianqiMoney.scale_sync(s)  # 天启篇天平：进了别的层就清掉（只管买时那一层）
	XEnemyBook.on_map_setup(s, map_data)  # AB_EnemyBook Game_Map.setup：记遇敌表敌人的出没地图
	XMapTransfer.on_arrive(s, id)
	_reset_transfer_button()
	var tile_data := XHonghuangMonument.tile_map_data(id, map_data, s)
	lower = MVTilemap.new()
	lower.z_index = -10
	add_child(lower)
	lower.setup(tile_data, false)
	lower.open_cells = MVTilemap.opened_cells(id, tile_data)
	chars = Node2D.new()
	chars.y_sort_enabled = true
	add_child(chars)
	upper = MVTilemap.new()
	upper.z_index = 10
	add_child(upper)
	upper.setup(tile_data, true)
	XLobbyDebugNpc.sync(s)  # installTestGateRuntime：进地图先对齐开关 2501（测试模式 99 级 NPC）
	var keep_cfg = slice().get("keepEvents", {}).get(str(id), [])
	var keep: Array = keep_cfg.map(func(v): return int(v)) if keep_cfg is Array else []
	for ev in map_data.events:
		if ev == null or (keep_cfg is Array and not keep.has(int(ev.id)) and not XRift.keep_event(id, int(ev.id), s) and not XLobbyDebugNpc.keep_event(id, int(ev.id)) and not XFestLobby.keep_event(id, int(ev.id)) and not XXmasRecords.lobby_keep_event(id, int(ev.id), s) and not XHonghuangMonument.keep_event(id, int(ev.id)) and not XTianqiJinranPool.keep_event(id, int(ev.id)) and not XTianqiWelfare.intercepts(s, id, int(ev.id))):
			continue
		var e := MVEvent.new()
		e.tilemap = lower
		chars.add_child(e)
		if s.erased_events.has(int(ev.id)):
			e.erased = true
			e.page_index = -2   # refresh 照空页设置（透明、可穿过）
		e.setup_event(id, ev)
		events.append(e)
	# 读档：套回存档时的事件状态（只此一次；之后存档由 _snapshot_events 现取）
	if int(s.map_events.get("mapId", 0)) == id:
		var saved: Dictionary = s.map_events.get("events", {})
		for e in events:
			if saved.get(str(e.event_id)) is Dictionary:
				e.restore_state(saved[str(e.event_id)])
	s.map_events = {}
	relocate_race_guide()
	s.map_event_snapshot = _snapshot_events
	lower.tile_events = _tile_events_at
	_clear_treasure_popups()
	_place_party(x, y, d)
	_setup_lobby_fx()
	_show_current_map_name(true)
	var level_note := XTianqiSkillText.hall_toast(id)  # 天启篇：技能等级上限提升，回大厅提示一次（T886）
	if level_note != "":
		XToast.show_text(level_note)
	_setup_fest_fx()
	_setup_xmas_fx()
	_setup_monument_fx()
	_setup_tianqi_look()
	sync_tianqi_knight()
	if xmas_clock != null and is_instance_valid(xmas_clock):
		xmas_clock.on_map_loaded(id)


## 天启篇画面（庚）：大厅方桌的裂纹（XTianqiTable）、6～30 层的本线色调（XTianqiLook.apply_floor_tint）；换图时重建
func _setup_tianqi_look() -> void:
	if tianqi_table != null and is_instance_valid(tianqi_table):
		tianqi_table.queue_free()
	tianqi_table = null
	if map_id == XTianqiTable.MAP_ID and XTianqiTable.wanted(XState.current) != "":
		tianqi_table = XTianqiTable.new()
		add_child(tianqi_table)
		tianqi_table.setup()
	XTianqiLook.apply_floor_tint(self, XState.current, map_id)


## T1015：36 层决战路上的本线骑士小人（该不该站见 XTianqiSummit.knight_spot）；换图时调
func sync_tianqi_knight() -> void:
	_drop_tianqi_knight()
	var spot := XTianqiSummit.knight_spot(XState.current, map_id)
	if spot.is_empty():
		return
	var art := XTianqiHorsemenArt.walk_name(str(spot[0]))
	if art == "":
		return
	tianqi_knight = MVCharacter.new()
	tianqi_knight.tilemap = lower
	chars.add_child(tianqi_knight)
	tianqi_knight.set_image(art, 0)
	tianqi_knight.set_direction(int(spot[1][2]))
	tianqi_knight.locate(int(spot[1][0]), int(spot[1][1]))


## 先隐藏、移出场景树再释放，撤掉的当帧就看不见
func _drop_tianqi_knight() -> void:
	if tianqi_knight != null and is_instance_valid(tianqi_knight):
		tianqi_knight.visible = false
		if tianqi_knight.get_parent() != null:
			tianqi_knight.get_parent().remove_child(tianqi_knight)
		tianqi_knight.queue_free()
	tianqi_knight = null


## 天启篇选线的四张竖卡（XTianqi.run_line_choice 调；返回 0～3，「再想想」-1）
func pick_line(lines: Array, playable: Array) -> int:
	return await XTianqiLineCards.pick(self, lines, playable)


## 大厅异化随地图重建；相连地图的三阶画层跟随各自的下层图块释放。
func _setup_lobby_fx() -> void:
	if lobby_fx != null and is_instance_valid(lobby_fx):
		lobby_fx.queue_free()
	lobby_fx = null
	if map_id == XLobbyCorruption.MAP_ID and XLobbyCorruption.active():
		lobby_fx = XLobbyCorruption.new()
		add_child(lobby_fx)
		lobby_fx.setup(self)
	else:
		XLobbyStage3Adjacent.attach(map_id, lower, upper, self)


## 冠军庆典：换图时先拆旧的，到了大厅且活动进行中（开关开着）再建
func _setup_fest_fx() -> void:
	if fest_fx != null and is_instance_valid(fest_fx):
		fest_fx.queue_free()
	fest_fx = null
	if map_id == XFestLobby.MAP_ID and XFestLobby.decor():
		fest_fx = XFestLobby.new()
		add_child(fest_fx)
		fest_fx.setup(self)


## T797 圣诞活动：换图或跨段时先拆旧的，到了西游大厅且处于可见阶段再建（天启档与活动前不建）
func _setup_xmas_fx() -> void:
	if xmas_fx != null and is_instance_valid(xmas_fx):
		if xmas_fx.get_parent() == self:
			remove_child(xmas_fx)
		xmas_fx.queue_free()
	xmas_fx = null
	if map_id == XXmas.LOBBY_MAP_ID and XXmasLobby.ENABLED and XXmas.lobby_visible(XState.current):
		xmas_fx = XXmasLobby.new()
		add_child(xmas_fx)
		xmas_fx.setup(self)


## T797 在图跨段刷新：停留在 Map004 期间跨过圣诞活动阶段或切档时，仅重折 84～89 圣诞事件与圣诞叠加层，不动原地图事件与玩家位置
func refresh_xmas_lobby() -> void:
	if map_id != XXmas.LOBBY_MAP_ID or chars == null or not is_instance_valid(chars):
		return
	var s := XState.current
	XXmasRecords.reload_lobby_map()
	map_data = XDB.map(map_id)
	for i in range(events.size() - 1, -1, -1):
		var ev_node: MVEvent = events[i]
		if is_instance_valid(ev_node) and XXmas.is_lobby_event_id(ev_node.event_id):
			if ev_node.get_parent() != null:
				ev_node.get_parent().remove_child(ev_node)
			ev_node.queue_free()
			events.remove_at(i)
	if map_data is Dictionary and map_data.get("events") is Array:
		for ev in map_data.events:
			if ev == null or not XXmas.is_lobby_event_id(int(ev.id)):
				continue
			if not XXmasRecords.lobby_keep_event(map_id, int(ev.id), s):
				continue
			var e := MVEvent.new()
			e.tilemap = lower
			chars.add_child(e)
			e.setup_event(map_id, ev)
			events.append(e)
	_setup_xmas_fx()


## T460 洪荒碑：换图时先拆旧的，到了西游大厅且开关开着时再建（天启档不建）
func _setup_monument_fx() -> void:
	if monument_fx != null and is_instance_valid(monument_fx):
		monument_fx.queue_free()
	monument_fx = null
	if map_id == XHonghuangMonument.MAP_ID and XHonghuangMonument.monument_active(XState.current):
		monument_fx = XHonghuangMonumentView.new()
		add_child(monument_fx)
		monument_fx.setup(self)


## 存档时的当前地图事件状态（XState.to_dict 调用）
func _snapshot_events() -> Dictionary:
	var out := {}
	for e in events:
		if is_instance_valid(e):
			out[str(e.event_id)] = e.save_state()
	return {"mapId": map_id, "events": out}


## MOG_TreasurePopup：换地图时上一张图的获得提示不带过来（场所移动之后才执行的获得指令照常出现在新地图）
func _clear_treasure_popups() -> void:
	for n in get_children():
		if n is XTreasurePopup:
			n.queue_free()


## 放玩家与跟随者、镜头、地图名、自动播放、遇敌步数（换图与同图移动共用）
func _place_party(x: int, y: int, d: int) -> void:
	# 队伍跟随在玩家之前加入（Spriteset_Map 先倒序放跟随、最后放玩家；同一行时玩家画在最上面）。
	# MV 的跟随者总是存在，显示与否看 Game_Followers._visible（XState.followers_visible，refresh_party_sprites 里套用）。
	followers.clear()
	for i in range(XState.MAX_BATTLE_MEMBERS - 1, 0, -1):
		var f := MVFollower.new()
		f.member_index = i
		f.tilemap = lower
		chars.add_child(f)
		f.synchronize(Vector2i(x, y), d if d > 0 else 2)
		followers.push_front(f)
	player = MVPlayer.new()
	player.dash = not bool(map_data.get("disableDashing", false))
	player.tilemap = lower
	chars.add_child(player)
	player_plate = XDesignationPlate.new()
	player.add_child(player_plate)
	player.locate(x, y)
	player.direction = d if d > 0 else 2
	# 队伍跟随（System 显示队伍跟随）：出战成员第 2～5 人，场所移动后叠在玩家脚下
	if not followers.is_empty():
		player.before_step.connect(_followers_step)
	refresh_party_sprites()
	player.stepped.connect(_on_player_step)
	player.action_pressed.connect(_on_action)
	player.touch_target_reached.connect(_on_touch_arrived)
	player.touch_action.connect(_on_touch_action)
	# 循环方向不限镜头（Game_Map.setDisplayPos／scrollLeft 在循环地图上不夹边）
	const FREE := 10000000
	camera.limit_left = -FREE if lower.loop_x else 0
	camera.limit_top = -FREE if lower.loop_y else 0
	camera.limit_right = FREE if lower.loop_x else lower.width * TS
	camera.limit_bottom = FREE if lower.loop_y else lower.height * TS
	camera.reparent(player)
	camera.position = Vector2(0, -TS / 2.0)
	camera.reset_smoothing()
	_place_vehicle()
	# Game_Map.autoplay：乘载具时只记下地图 BGM（saveWalkingBgm2），继续放载具的
	if bool(map_data.get("autoplayBgm", false)):
		if in_vehicle():
			XState.current.walking_bgm = (map_data.bgm as Dictionary).duplicate() if map_data.get("bgm") is Dictionary else null
		else:
			play_bgm(map_data.get("bgm", {}))
	if bool(map_data.get("autoplayBgs", false)):
		play_bgs(map_data.get("bgs", {}))
	_make_encounter_count()


func _process(delta: float) -> void:
	if _stage4_bgm_replaced and map_id == XLobbyCorruption.MAP_ID and not bgm.stream_paused \
			and (not XLobbyCorruption.STAGE4_ENABLED or not XLobbyCorruption.STAGE4_BGM) \
			and not XTianqi.active(XState.current):
		_stage4_bgm_replaced = false
		_replace_bgm(XLobbyCorruption.STAGE3_BGM_TRACK, _bgm_audio)
	if XState.current:
		XState.current.play_seconds += XSpeedGear.real_seconds(delta)  # 游戏时间按真实时间，不随变速齿轮变快（同原版 frameCount）
		# Star_PetSystem：新游戏／读档后每 5 分钟查一次神秘生物刷新（改事件独立开关，见 XPetCapture）
		var pet_notes = XPetCapture.tick(XState.current)
		if pet_notes != null:
			refresh_events()
			for t in pet_notes:
				XToast.show_text(str(t))
	if player:
		var hanging := XHangUp.is_active(XState.current)
		_sync_player_input()
		player.auto_step = _hang_up_step if hanging else Callable()
		hang_overlay.visible = not _menu_open and transfer_page == null
		hang_overlay.refresh()
		_update_plates()
		var s := XState.current
		s.x = player.grid.x
		s.y = player.grid.y
		s.direction = player.direction
		# 循环地图：角色画在离玩家最近的那一份上（玩家越过边缘后其他角色跟着换份）
		if lower.loop_x or lower.loop_y:
			lower.view_anchor = player.real
			for c in chars.get_children():
				if c is MVCharacter:
					c._sync_position()
		map_hud.refresh()
		if not _transfer_shown and XState.current.variable(21) == 0:
			_transfer_shown = true
		map_hud.transfer_button.visible = _transfer_shown
		map_hud.set_actions_enabled(not busy and not _menu_open and not player.is_moving(), not _menu_open,
			not _menu_open and not (SAFE_TRANSFER_BUTTON and busy) and not _vehicle_menu_locked())
	if not _pending_popups.is_empty():
		_flush_popups()
	if not busy and not _menu_open and player:
		# Game_Map.setupStartingEvent：预约的公共事件先于自动执行事件
		if XState.current.peek_common_event() > 0:
			run_reserved_common_event(XState.current)
		else:
			_check_autorun()
			if not busy and _tianqi_draw_due:
				_tianqi_draw_due = false
				if map_id == XTianqi.HALL_MAP and XTianqi.draw_ready(XState.current):
					_run_tianqi_draw()
				elif map_id == XTianqi.HALL_MAP and XTianqi.line_ready(XState.current):
					_run_tianqi_line()
			if not busy and _tianqi_line_due:
				_tianqi_line_due = false
				if XTianqiLine.arrival_beat(XState.current, map_id) != "":
					_run_tianqi_line_arrival()
		# installItemBagContinuationRuntime：物品页预约的公共事件跑完（没有别的预约、事件与文字）就回物品页
		if not busy and transfer_page == null and not XHangUp.is_active(XState.current):
			var back := XItemBagReturn.take(XState.current, false)
			if not back.is_empty():
				open_menu(back)
		if not busy and transfer_page == null:
			_check_honghuang_broadcast()
		if not busy and transfer_page == null:
			_honghuang_clear_tick += 1  # T493 返修 P2-1：独立计数器节流（同 _check_milestone），不靠物理帧号取模
			if _honghuang_clear_tick % 30 == 0:
				_check_honghuang_clear()
		if not busy and transfer_page == null:
			_check_milestone()
	if not busy and (Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("mv_menu")) and not XMessageBox.consumed_input_this_frame() and not XKeyMap.menu_call_blocked(_menu_closed_frame, Engine.get_process_frames()):
		open_menu()


# ---- 碰撞：同层事件挡路 ----
func is_blocked(cell: Vector2i, who: MVCharacter) -> bool:
	for e in events:
		if e != who and e.grid == cell and e.is_normal_priority() and not e.through and not e.page.is_empty():
			return true
	# Game_Event.isCollidedWithPlayerCharacters → Game_Player.isCollided：玩家穿透（乘飞艇）时不挡事件
	if who != player and player and player.grid == cell and not player.through:
		return true
	return false


## Game_Player.showFollowers/hideFollowers（指令 216、设置「队列跟随」）
func set_followers_visible(v: bool) -> void:
	XState.current.followers_visible = v
	refresh_party_sprites()


## 指令 214 暂时消除：本次进图期间该事件不再出现（Game_Event.erase）；记进 XState.erased_events 随档保存
func erase_event(id: int) -> void:
	if not XState.current.erased_events.has(id):
		XState.current.erased_events.append(id)
	for e in events:
		if e.event_id == id:
			e.erased = true
			e.page_index = -2
			e.refresh()


func refresh_events() -> void:
	for e in events:
		e.refresh()
	refresh_party_sprites()


## Game_Player.refresh / Game_Followers.refresh：队首的行走图给玩家，其余出战成员给队伍跟随
func refresh_party_sprites() -> void:
	if player == null:
		return
	var s := XState.current
	var leader: XActor = s.leader() if s else null
	if leader:
		# 更衣的替换形象只换玩家（Star_ChangeClothes 改 Game_Player 的 characterName／characterIndex，见 XChangeClothes）
		var img := XChangeClothes.player_image(s, str(leader.data().characterName), int(leader.data().characterIndex))
		player.set_image(img[0], img[1])
	else:
		player.set_image("", 0)
	for f in followers:
		f.refresh_image()
		f.visible = s == null or s.followers_visible
	for c in followers + [player]:
		XTianqiReidHalo.update_map(c)  # 天启篇轮回者·里德：队首或跟随时背后有六道神环（T925）


## Game_Followers.updateMove：从最后一个开始各追前一个人
func _followers_step() -> void:
	for i in range(followers.size() - 1, -1, -1):
		var target: MVCharacter = followers[i - 1] if i > 0 else player
		followers[i].chase(target, player.move_speed)


## Game_Followers.gather（指令 217）：收拢后才开始回城动画。
func gather_followers() -> void:
	while is_instance_valid(player) and player.is_moving():
		await get_tree().physics_frame
	# Game_Followers.areGathered 只看显示中的跟随者
	while followers.any(func(f): return f.visible and f.character_name != "" and (f.is_moving() or f.grid != player.grid)):
		if not followers.any(func(f): return f.is_moving()):
			_followers_step()
		await get_tree().physics_frame


# ---- 触发 ----
## Game_Party.onPlayerWalk（YEP_CoreEngine 包装同）：全队含后备各自 Game_Actor.onPlayerWalk，开头 clearResult。
## 上场结束时去掉的 removeAtBattleEnd 状态留在 removedStates 里，走一步才清，下一场开战标签才能再挂上。
static func on_player_walk(s: XState) -> void:
	for a in s.members():
		if a != null:
			a.runtime_result = XResourceContext.empty_result()

func _on_player_step() -> void:
	if busy or _menu_open or _in_battle:
		return
	# Game_Player.increaseSteps：乘载具时不计队伍步数（isNormal）
	if not in_vehicle():
		XState.current.steps += 1
	on_player_walk(XState.current)
	if _reserved_first():
		return
	# 玩家接触：踩上「角色下方/上方」事件，或撞上同层事件时在 _on_bump 处理；乘飞艇时不触发（canStartLocalEvents）
	for e in events:
		if can_start_local_events() and e.grid == player.grid and [1, 2].has(e.trigger()) and not e.is_normal_priority():
			await run_event(e)
			return
	if STEP_ON_DOORS and can_start_local_events() and not XHangUp.is_active(XState.current):
		for e in events:
			if e.grid == player.grid and e.is_plain_door():
				await run_event(e)
				return
	if not map_data.encounterList.is_empty() and not XTianqiSummit.no_encounter(XState.current, map_id) and not XTianqiQiyin.no_encounter(XState.current, map_id):  # 天启篇：旧 34 层（158）、七印祭坛和里副本不随机遇敌
		if can_encounter():
			encounter_count -= encounter_progress_value(lower.is_bush(player.grid.x, player.grid.y), XState.current.party_ability(0))
		if encounter_count <= 0:
			await _encounter()


## RESERVED_FIRST：有预约的公共事件（快捷键、枫叶、物品）还没开跑时，地图事件让它先跑；返回 true 表示这一下让掉了
func _reserved_first() -> bool:
	if not RESERVED_FIRST or busy or _menu_open or XState.current == null or XState.current.peek_common_event() <= 0:
		return false
	run_reserved_common_event(XState.current)
	return true


func _on_action() -> void:
	if busy or _reserved_first():
		return
	# Game_Player.triggerButtonAction：先上下载具；乘飞艇时不触发确认键事件（canStartLocalEvents）
	if get_on_off_vehicle() or not can_start_local_events():
		return
	var front := player.front_cell(player.direction)
	for e in events:
		if e.grid == player.grid and e.trigger() == 0 and not e.is_normal_priority():
			await _run_action_event(e)
			return
	for e in events:
		if e.grid == front and [0, 1, 2].has(e.trigger()) and e.is_normal_priority():
			await _run_action_event(e)
			return
	# 大厅初步异化的可调查格（踩在上面按确认键；没有事件时才轮到）
	if lobby_fx != null and is_instance_valid(lobby_fx) and lobby_fx.is_investigation(player.grid):
		await lobby_fx.on_action(player.grid)
		return
	# 天启篇大厅的方桌（面朝桌子按确认键；没有事件时才轮到）
	if tianqi_table != null and is_instance_valid(tianqi_table) and XTianqiTable.is_table(front):
		await tianqi_table.on_action(self)


## 点按的 D1／D2（MVPlayer.touch_action，照冻结 MV Game_Player.triggerTouchActionD1／D2）：
## D1 只管脚下——飞艇上下、脚下「确定键、角色下方」事件、大厅可调查格；D2 只管面前一格——同层「确定键／接触」事件、天启篇方桌。
## 不像确认键（_on_action）那样脚下、面前一起查（P1-3：点脚下却开了面前的 NPC）
func _on_touch_action(d2: bool) -> void:
	if busy or _reserved_first():
		return
	if not d2:
		if get_on_off_vehicle() or not can_start_local_events():
			return
		for e in events:
			if e.grid == player.grid and e.trigger() == 0 and not e.is_normal_priority():
				await _run_action_event(e)
				return
		if lobby_fx != null and is_instance_valid(lobby_fx) and lobby_fx.is_investigation(player.grid):
			await lobby_fx.on_action(player.grid)
		return
	if not can_start_local_events():
		return
	var front := player.front_cell(player.direction)
	for e in events:
		if e.grid == front and [0, 1, 2].has(e.trigger()) and e.is_normal_priority():
			await _run_action_event(e)
			return
	if tianqi_table != null and is_instance_valid(tianqi_table) and XTianqiTable.is_table(front):
		await tianqi_table.on_action(self)


## Game_Player.triggerTouchActionD1：点了某格走到那里停下（wasMoving 且目的地＝脚下）时，脚下「确定键、角色下方」的事件启动；
## 乘飞艇时那格是升降（get_on_off_vehicle 里处理脚下飞艇），不查事件
func _on_touch_arrived() -> void:
	if busy or _reserved_first() or not can_start_local_events() or in_vehicle():
		return
	for e in events:
		if e.grid == player.grid and e.trigger() == 0 and not e.is_normal_priority():
			await _run_action_event(e)
			return


## 确认键启动的事件；大厅初步异化：原事件整段跑完、还在大厅时，再追加一句（不插进原指令表）
func _run_action_event(e: MVEvent) -> void:
	var ev_id := e.event_id
	var after := lobby_fx != null and is_instance_valid(lobby_fx) and lobby_fx.wants_after(e)
	await run_event(e)
	if after and lobby_fx != null and is_instance_valid(lobby_fx) and map_id == XLobbyCorruption.MAP_ID and not busy:
		await lobby_fx.after_event(ev_id)


## 跑一段不属于任何地图事件的指令（叠加层的追加台词、调查文字）：占 busy，跑完刷新事件
func run_command_list(list: Array) -> void:
	_set_busy(true)
	var interp := MVInterpreter.new(self, map_id, 0, list)
	await interp.run()
	_set_busy(false)
	refresh_events()


## 并行事件解释器的帧（MVInterpreter._frame／_tick）：先于事件节点更新（父节点先处理），同原版 Game_Map.update 里事件依次 update
signal parallel_frame


func _physics_process(_delta: float) -> void:
	if parallel_active():
		parallel_frame.emit()
	_update_hotkeys()
	_hang_up_physics()
	_update_shake()
	_update_flash()
	if XState.current and not _menu_open:
		XState.current.screen.update()
		if not _in_battle:
			_update_vehicle()
	_sync_player_input()  # 父节点先于 MVPlayer 更新，掉帧时同一渲染帧也可能走多个物理步。
	_sync_followers_look()
	# installTestGateRuntime 每帧兜底：测试模式开关切了就刷新事件（重制每 30 帧查一次，读解锁文件不每帧做）
	if Engine.get_physics_frames() % 30 == 0 and XLobbyDebugNpc.sync(XState.current):
		refresh_events()
	# 玩家朝同层事件走却被挡住：MV 的 checkEventTriggerTouch（触发 1/2）；挂机中不能手动移动；乘飞艇时不触发
	if busy or player == null or player.is_moving() or XHangUp.is_active(XState.current) or not can_start_local_events():
		return
	var d := player._input_dir()
	if d == 0:
		return
	var front := player.front_cell(d)
	for e in events:
		if e.grid == front and [1, 2].has(e.trigger()) and e.is_normal_priority():
			if not _reserved_first():
				run_event(e)
			return


## Game_Map.tileEventsXy：该格上当前页图像是图块、优先级「角色下方」的事件的图块编号（通行判定用）
func _tile_events_at(x: int, y: int) -> Array:
	var out := []
	for e in events:
		if e.tile_id > 0 and e.priority_type == 0 and e.grid.x == x and e.grid.y == y:
			out.append(e.tile_id)
	return out


## T460 洪荒首通一次性播报：标题／读档进西游档且地图空闲时弹一次，每档只弹一次（天启档不弹）
func _check_honghuang_broadcast() -> void:
	if not XHonghuangMonument.is_entry_armed():
		return
	var lines := XHonghuangMonument.consume_broadcast(XState.current, map_id)
	if lines.is_empty():
		return
	_run_honghuang_broadcast(lines)


func _run_honghuang_broadcast(lines: Array[String]) -> void:
	_set_busy(true)
	await show_text("", 0, lines)
	if not is_inside_tree():
		return
	_set_busy(false)
	refresh_events()


## T493：西游档通关洪荒（打赢 33 层，含已通关的老存档）自动解锁称号洪荒证道；T845：天启档补发已达成的启封称号
func _check_honghuang_clear() -> void:
	if XHonghuangTitles.check_clear(XState.current):
		toast(XHonghuangTitles.TOAST_ZHENGDAO)
	for title_name in XTianqiTitles.check_idle(XState.current):
		if not XTianqiTitles.pending(str(title_name)):  # 91～95 走下面的对话框，别弹两遍
			toast(XTianqiTitles.TOAST_PREFIX + str(title_name))
	_show_pending_titles()


## T845：91～95 达成提示，弹法同通关称号（对话框）；战斗里达成的回到地图空闲时才弹，挂机、菜单开着时先留着
func _show_pending_titles() -> void:
	if busy or _menu_open or _in_battle or XHangUp.is_active(XState.current):
		return
	var names := XTianqiTitles.take_pending(XState.current)
	if names.is_empty():
		return
	_set_busy(true)
	for title_name in names:
		await show_text("", 0, ["\\c[2]%s%s\\c[0]" % [XTianqiTitles.TOAST_PREFIX, str(title_name)]])
		if not is_inside_tree():
			return
	_set_busy(false)
	refresh_events()


## 修行指引区段里程碑（installNativeGuidanceRuntime 的 Scene_Map.update）：没有事件在跑时每 30 帧查一次，
## 修行进度层所在区段没看过就记看过、显示本段说明（每段一次）
func _check_milestone() -> void:
	_milestone_tick += 1
	if _milestone_tick % 30:
		return
	var s := XState.current
	var seg := XGuide.pending_milestone(s)
	if seg.is_empty():
		return
	XGuide.seen(s, "seg:" + str(seg.key), true)
	_set_busy(true)
	var interp := MVInterpreter.new(self, map_id, 0, XGuide.page_list(XGuide.milestone_texts(seg)))
	await interp.run()
	_set_busy(false)
	refresh_events()


## Game_Map.setupAutorunEvent / Game_Event.checkEventTriggerAuto：列表多于一条（末尾结束指令之外还有内容）才启动
func _check_autorun() -> void:
	for e in events:
		if e.trigger() == 3 and e.command_list().size() > 1:
			run_event(e)
			return


## 并行事件（触发 4，Game_Event.updateParallel）：每个并行页一个独立的解释器，由 MVEvent 每帧在没有解释器时调来起一个。
## 不占 busy：不锁玩家、不挡确定键／接触／自动执行事件，也不触发 XDungeon.event_finished（那是顶层事件的收尾）。
## 跑完置空，下一帧从头再跑；换页、消除（MVEvent.stop_parallel）、换图（load_map）时 cancel，在下一个等待点结束。
func start_parallel(e: MVEvent) -> void:
	if not parallel_active() or e.command_list().size() <= 1 or not is_instance_valid(e):
		return
	var interp := MVInterpreter.new(self, map_id, e.event_id, e.command_list())
	interp.parallel = true
	e.parallel_interp = interp
	await interp.run()
	if not interp.skipped.is_empty():
		skipped_log.append_array(interp.skipped)
	if is_instance_valid(e) and e.parallel_interp == interp:
		e.parallel_interp = null
		e.parallel_done_frame = Engine.get_physics_frames()


## Scene_Map 在最上层、$gameMap 照常更新的时候（菜单、战斗、各种画面、传送页开着时并行事件停住）
func parallel_active() -> bool:
	return not _menu_open and not _in_battle and transfer_page == null and not scene_page_open()


func _stop_parallels() -> void:
	for e in events:
		if is_instance_valid(e):
			e.stop_parallel()


## 并行事件里的文字：等别的文字、事件结束再显示，显示期间同样锁住玩家（Game_Message 忙时玩家不能动）
func show_parallel_message(msg: Dictionary) -> int:
	while busy:
		await get_tree().process_frame
	_set_busy(true)
	var r := await show_message(msg)
	_set_busy(false)
	return r


## Game_CharacterBase.isNearTheScreen：角色中心离画面中心横竖都不超过一屏（1280×720）
func near_screen(c: MVCharacter) -> bool:
	if camera == null or not camera.is_inside_tree():
		return true
	var at := c.real
	if lower and (lower.loop_x or lower.loop_y):
		at += lower.loop_shift(c.real)
	var d := (at + Vector2(0.5, 0.5)) * TS - camera.get_screen_center_position()
	return absf(d.x) <= 1280.0 and absf(d.y) <= 720.0


func run_event(e: MVEvent) -> void:
	if busy or e.command_list().is_empty():
		return
	# 天启篇（XTianqiLine.run_door）：大厅去楼层的门，没选线不放人去 6 层；本线开场没打完就接着打开场
	if XTianqiLine.is_door(map_id, e.event_id) and XTianqiLine.door_blocked(XState.current):
		_set_busy(true)
		await XTianqiLine.run_door(self, XState.current)
		_set_busy(false)
		refresh_events()
		return
	# 天启篇七印祭坛（XTianqiQiyin）：大厅 EV048、32／33 层古龙祭坛门，有一印揭开后进祭坛
	if XTianqiQiyin.intercepts(XState.current, map_id, e.event_id):
		_set_busy(true)
		await XTianqiQiyin.run_event(self, XState.current, map_id, e.event_id)
		_set_busy(false)
		refresh_events()
		return
	# 启封法宝浸染（XTianqiJinranPool，T603）：大厅 EV083 黑池打开异源池窗口
	if XTianqiJinranPool.intercepts(XState.current, map_id, e.event_id):
		_set_busy(true)
		await XTianqiJinranPool.run(self, XState.current)
		_set_busy(false)
		refresh_events()
		return
	# 圣诞活动大厅交互（XXmasLobby，T797）：仅西游档且 Map004 圣诞事件号段（84～89）
	if XXmasLobby.intercepts(XState.current, map_id, e.event_id):
		_set_busy(true)
		await XXmasLobby.run_event(self, XState.current, e.event_id)
		_set_busy(false)
		refresh_events()
		return
	# 天启篇教派连带内容（XTianqiSect）：各包接管的事件（包甲没有）
	if XTianqiSect.intercepts(XState.current, map_id, e.event_id):
		_set_busy(true)
		await XTianqiSect.run_event(self, XState.current, map_id, e.event_id)
		_set_busy(false)
		refresh_events()
		return
	# 天启篇天平（XTianqiMoney）：大厅 EV043（原宠物商店）换成天平
	if XTianqiMoney.intercepts(XState.current, map_id, e.event_id):
		_set_busy(true)
		await XTianqiMoney.run_scale(self, XState.current)
		_set_busy(false)
		refresh_events()
		return
	# 启封马老师切磋（XTianqiMaSpar，T880）：一层方间林地 EV009
	if XTianqiMaSpar.intercepts(XState.current, map_id, e.event_id):
		_set_busy(true)
		await XTianqiMaSpar.run_event(self, XState.current)
		_set_busy(false)
		refresh_events()
		return
	# 天启篇大厅牢妲（XTianqiTrim，O-405）：只剩挑战守层者，难度开关和怪物难度属性不出
	if XTianqiTrim.intercepts(XState.current, map_id, e.event_id):
		_set_busy(true)
		await XTianqiTrim.run_laoda(self, XState.current)
		_set_busy(false)
		refresh_events()
		return
	# 天启篇人族首领 EV054 货架重整（XTianqiSecrets，T443）：无丹药空店、按三重分级上架、含 K8 丁一插槽
	if XTianqiSecrets.ev54_intercepts(XState.current, map_id, e.event_id):
		_set_busy(true)
		await XTianqiSecrets.run_ev54(self, XState.current)
		_set_busy(false)
		refresh_events()
		return
	# 天启篇大厅 NPC 清理（XTianqiHall，T079）：并进来的 NPC 在宿主开口时多一层选单
	if XTianqiHall.intercepts(self, XState.current, map_id, e.event_id):
		_set_busy(true)
		await XTianqiHall.run_host(self, XState.current, e)
		_set_busy(false)
		refresh_events()
		return
	# 天启篇 31～36 层重做（XTianqiSummit）：门在 34 层以上接新 34～36 层、158 的决战事件不跑、打过 34 层后再挑战多几位
	if XTianqiSummit.intercepts(XState.current, map_id, e.event_id):
		_set_busy(true)
		var handled: bool = await XTianqiSummit.run_event(self, XState.current, map_id, e.event_id)
		_set_busy(false)
		if handled:
			refresh_events()
			return
	_set_busy(true)
	# Game_Event.start → lock：确定键／接触启动的事件执行期间，该事件停下自主移动（强制路线照走）
	if [0, 1, 2].has(e.trigger()):
		e.locked = true
	if not e.direction_fix and e.trigger() == 0:
		e.set_direction(MVCharacter.reverse_dir(player.direction))
	var ev_id := e.event_id
	var rerun_key := "%d:%d:%d" % [map_id, ev_id, e.page_index]
	if map_id == XLobbyCorruption.MAP_ID and ev_id in [XRift.VORTEX, XRift.BLOCK_L, XRift.BLOCK_R]:
		XRift.sync_live_vortex_text([e])
	var interp := MVInterpreter.new(self, map_id, ev_id, e.command_list())
	running_event_id = ev_id
	if is_instance_valid(lobby_fx) and lobby_fx.rift_event_running():
		lobby_fx.suspend_stage3_audio()
	await interp.run()
	running_event_id = 0
	# 事件里若有场所移动，旧地图的事件节点已释放，之后不能再访问 e
	if not interp.skipped.is_empty():
		skipped_log.append_array(interp.skipped)
		print("[xiyou] 事件 %d 跳过 %d 条：%s" % [ev_id, interp.skipped.size(), JSON.stringify(interp.skipped.slice(0, 3))])
	if is_instance_valid(e):
		e.locked = false
	_set_busy(false)
	refresh_events()
	if RERUN_AFTER_PAGE.has(rerun_key) and is_instance_valid(e) and "%d:%d:%d" % [map_id, ev_id, e.page_index] != rerun_key:
		await run_event(e)


func _set_busy(b: bool) -> void:
	if not b and _game_over_locked:
		return   # 游戏结束画面期间到回标题为止一直 busy（事件收尾的 _set_busy(false) 也解不开）
	busy = b
	# 同帧跑完的公共事件（如战后清理）立即锁输入，但只有跨到地图更新时才清点地目标。
	_sync_player_input(false)
	busy_changed.emit(busy)


func _sync_player_input(clear_blocked_destination := true) -> void:
	if not is_instance_valid(player):
		return
	player.input_enabled = not busy and not _menu_open and not _in_battle and not XHangUp.is_active(XState.current) and vehicle_can_move()
	if clear_blocked_destination and not player.input_enabled and MVPlayer.MV_CLEAR_DEST:
		player.clear_destination()  # Scene_Map.updateDestination：不能动时立即清目的地。


func _set_battle_active(active: bool) -> void:
	var was_busy := busy
	_battle_active = active
	_sync_player_input()
	if busy != was_busy:
		busy_changed.emit(busy)


func _release_touch_controls() -> bool:
	return is_instance_valid(XTouchControls.instance) and XTouchControls.instance.release_all()


# ---- 遇敌（MV Game_Player.makeEncounterCount / makeEncounterTroopId）----
func _make_encounter_count() -> void:
	var n := int(map_data.get("encounterStep", 30))
	var stream := XState.current.world_random()
	encounter_count = stream.next_int_inclusive(0, n - 1, "encounter_steps") + stream.next_int_inclusive(0, n - 1, "encounter_steps") + 1

func _encounter() -> void:
	if busy or _menu_open or _in_battle:
		return
	_make_encounter_count()
	var region := lower.region(player.grid.x, player.grid.y)
	var list: Array = map_data.encounterList.filter(func(en): return en.regionSet.is_empty() or en.regionSet.has(float(region)) or en.regionSet.has(region))
	var total := 0
	for en in list:
		total += int(en.weight)
	if total <= 0:
		return
	var hs_battle := XHangUp.heartsteel_mode_on(XState.current)
	var troop := XHangUpHeartsteel.pick_encounter_troop(list, XState.current.world_random()) if hs_battle else -1
	if troop <= 0:
		troop = encounter_troop(list, XState.current.world_random().next_int_inclusive(0, total - 1, "encounter_troop"))
	# 设置「禁用遇敌」：仍重置步数并抽敌群，只是不进战斗（executeEncounter 返回 false）
	if troop <= 0 or XConfig.flag("ydgb"):
		return
	if XFleeSpirit.roll_encounter(XState.current, map_id):
		troop = XFleeSpirit.TROOP_ID  # 西游档 20层 喜乐天低概率遇逃跑之灵（每存档仅一次，天启篇与关开关不触发）
	XAutoSave.battle_checkpoint(self)  # 开战前检查点（O-221），要在置 busy 之前
	var result: int = await start_battle(troop, true, false, true, hs_battle)  # 随机遇敌：BattleManager.onEncounter 掷先制／偷袭
	# 随机遇敌不可败，全灭走 Scene_Gameover（O-244 补：原来不看返回值，人 0 血留在地图；挂机快速战斗同走这里）
	if result == 2 and not last_battle_escaped:
		await game_over()


## Game_Player.canEncounter：没有「无遇敌」队伍能力、遇敌未被指令 136 禁止、不乘飞艇、不在强制移动路线中
func can_encounter() -> bool:
	var s := XState.current
	return not s.party_ability(1) and s.encounter_enabled and not in_airship() and not player.is_route_forcing()


## Game_Player.encounterProgressValue：草丛 2、否则 1，「遇敌减半」队伍能力 ×0.5；设置「步步遇敌」时 100（每步必遇）。
static func encounter_progress_value(bush: bool, half := false) -> float:
	if XConfig.flag("yd100"):
		return 100.0
	return (2.0 if bush else 1.0) * (0.5 if half else 1.0)


## Game_Player.makeEncounterTroopId（正式核心改动版）：r 为 0～权重和−1 的随机数。
## 设置「定向遇怪」开着时改按敌群档位定向（XEncounterTarget.pick），下面原版算法只在关着时走。
## 「极其稀有」boss 取权重和−1、「只遇稀有」Boss 取权重和−2 作为抽签值；「只遇罕见」BOSS 时每项都减权重和−1。
static func encounter_troop(list: Array, r: int) -> int:
	var total := 0
	for en in list:
		total += int(en.weight)
	if total <= 0:
		return 0
	var targeted := XEncounterTarget.pick(list, r, total)  # 设置「定向遇怪」（O-384）：按档定向；关着照原版
	if targeted >= 0:
		return targeted
	var value := total - 1 if XConfig.flag("boss") else (total - 2 if XConfig.flag("Boss") else r)
	for en in list:
		value -= total - 1 if XConfig.flag("BOSS") else int(en.weight)
		if value < 0:
			return int(en.troopId)
	return 0


# ---- 飞艇（Game_Player／Game_Vehicle 的载具部分；全工程只有飞艇在用，小船、大船原版没放出来）----
func in_vehicle() -> bool:
	return XState.current != null and XState.current.vehicle_type != "walk"


## 头顶名牌：玩家精灵透明时随精灵隐藏；飞艇的那张只在玩家坐着它、位置重合时显示（Star_Designation updateOther）
func _update_plates() -> void:
	var s := XState.current
	if player_plate != null:
		player_plate.place(0.0 if player.is_object() else 6.0)
		player_plate.visible = not player.transparent
		player_plate.refresh(s)
	if airship_plate != null and is_instance_valid(airship):
		airship_plate.place(0.0 if airship.is_object() else 6.0)
		airship_plate.visible = in_airship() and airship.real == player.real
		airship_plate.refresh(s)


func in_airship() -> bool:
	return XState.current != null and XState.current.vehicle_type == "airship"


## Game_Player.canStartLocalEvents：乘飞艇时确认键、接触都不触发地图事件（自动执行、并行照常）
func can_start_local_events() -> bool:
	return not in_airship()


## Game_Player.canMove 的载具部分：收拢跟随、上下过程中不能动；飞艇升到最高才能飞（Game_Vehicle.canMove）
func vehicle_can_move() -> bool:
	if _vehicle_gathering or _vehicle_getting_on or _vehicle_getting_off:
		return false
	return not in_airship() or int(XState.current.vehicle("airship").altitude) >= AIRSHIP_MAX_ALTITUDE


## O-117：乘飞艇时（vehicle_type 不是走路，含升降中）锁地图传送与挂机
func _vehicle_menu_locked() -> bool:
	return SAFE_AIRSHIP_MENU and in_vehicle()


## Game_Player.getOnOffVehicle
func get_on_off_vehicle() -> bool:
	return get_off_vehicle() if in_vehicle() else get_on_vehicle()


## Game_Player.getOnVehicle：飞艇要站在同一格（Game_Vehicle.pos 只认停在本图的）；收拢跟随后在 _update_vehicle 里上
func get_on_vehicle() -> bool:
	var s := XState.current
	var v := s.vehicle("airship")
	if int(v.mapId) == map_id and int(v.x) == player.grid.x and int(v.y) == player.grid.y:
		s.vehicle_type = "airship"
		_vehicle_getting_on = true
		_vehicle_gathering = true
	return _vehicle_getting_on


## Game_Player.getOffVehicle：能降落时朝下、跟随叠到脚下、熄火放回地图 BGM、速度 4、取消穿透、重算遇敌步数；降到最低才变回走路
func get_off_vehicle() -> bool:
	if not airship_land_ok(player.grid):
		return false
	var s := XState.current
	var v := s.vehicle(s.vehicle_type)
	player.set_direction(2)
	for f in followers:
		f.synchronize(player.grid, player.direction)
	# Game_Vehicle.getOff：resetDirection、replayWalkingBgm
	v.driving = false
	v.direction = 4
	if s.walking_bgm is Dictionary:
		play_bgm(s.walking_bgm)
	_vehicle_getting_off = true
	player.vehicle_speed = 0
	player.move_speed = 4
	s.player_move_speed = 4   # Game_Player.getOffVehicle：setMoveSpeed(4)
	player.through = false
	_make_encounter_count()
	_vehicle_gathering = true
	return true


## Game_Vehicle.isLandOk（飞艇）：Game_Map.isAirshipLandOk 且该格没有事件。Game_Map.eventsXy 含暂时消除的事件；
## 切片没放的事件按原位置算（原版它们都在图上）
func airship_land_ok(c: Vector2i) -> bool:
	if not lower.is_airship_land_ok(c.x, c.y):
		return false
	var placed := {}
	for e in events:
		placed[e.event_id] = true
		if e.grid == c:
			return false
	for ev in map_data.get("events", []):
		if ev != null and not placed.has(int(ev.id)) and int(ev.x) == c.x and int(ev.y) == c.y:
			return false
	return true


## 每帧（地图 update，战斗与菜单中不跑）：Game_Vehicle.updateAirshipAltitude、Game_Followers 收拢、Game_Player.updateVehicle
func _update_vehicle() -> void:
	var s := XState.current
	if player == null or not is_instance_valid(player):
		return
	var v := s.vehicle("airship")
	if bool(v.driving) and int(v.altitude) < AIRSHIP_MAX_ALTITUDE:
		v.altitude = int(v.altitude) + 1
	elif not bool(v.driving) and int(v.altitude) > 0:
		v.altitude = int(v.altitude) - 1
	if _vehicle_gathering:
		if not followers.any(func(f): return f.is_moving()):
			_followers_step()
		if _followers_gathered():
			_vehicle_gathering = false
	if in_vehicle() and not _vehicle_gathering:
		if _vehicle_getting_on:
			if not player.is_moving():
				_finish_get_on(v)
		elif _vehicle_getting_off:
			if int(v.altitude) <= 0:
				# Game_Player.updateVehicleGetOff
				_vehicle_getting_off = false
				s.vehicle_type = "walk"
				player.transparent = false
				player.queue_redraw()
		elif bool(v.driving):
			# 原版不在上下过程中就是驾驶中；这里多判一次 driving，测试直接改 vehicle_type 时不把停着的飞艇拖走
			_sync_vehicle(v)
	_refresh_airship_sprite(v)


## Game_Followers.areGathered：显示中的跟随都停下、站在玩家格上
func _followers_gathered() -> bool:
	return not followers.any(func(f): return f.visible and f.character_name != "" and (f.is_moving() or f.grid != player.grid))


## Game_Player.updateVehicleGetOn＋Game_Vehicle.getOn：朝向取飞艇的、速度 6、透明、穿透；存下地图 BGM 放飞艇的
func _finish_get_on(v: Dictionary) -> void:
	player.set_direction(int(v.direction))
	player.vehicle_speed = 6
	_vehicle_getting_on = false
	player.transparent = true
	player.through = true
	player.queue_redraw()
	v.driving = true
	XState.current.walking_bgm = _bgm_audio.duplicate() if _bgm_audio is Dictionary else null
	_play_vehicle_bgm(v)


## Game_Vehicle.playBgm：140 改过的，否则 System 的飞艇 BGM
func _play_vehicle_bgm(v: Dictionary) -> void:
	play_bgm(v.bgm if v.bgm is Dictionary else XDB.system().get("airship", {}).get("bgm", {}))


## Game_Vehicle.syncWithPlayer
func _sync_vehicle(v: Dictionary) -> void:
	v.mapId = map_id
	v.x = player.grid.x
	v.y = player.grid.y
	v.direction = player.direction


## Game_Follower.update（每个逻辑帧；进图放好飞艇后也跑一次）：透明、不透明度跟着玩家（上下飞艇时与玩家同帧变透明）
func _sync_followers_look() -> void:
	if player == null or not is_instance_valid(player):
		return
	for f in followers:
		if f.transparent != player.transparent or f.opacity != player.opacity:
			f.transparent = player.transparent
			f.opacity = player.opacity
			f.queue_redraw()


## 进图与同图移动（Game_Player.locate → Game_Vehicle.refresh）：驾驶中的飞艇跟到当前图玩家处，玩家照飞行状态；建飞艇精灵。
## 读档时不在存档里的上下过程按高度补：在载具上但没驾驶、高度为 0＝正在上，高度大于 0＝正在下
func _place_vehicle() -> void:
	var s := XState.current
	var v := s.vehicle("airship")
	if in_airship():
		if bool(v.driving):
			_vehicle_getting_on = false
			_vehicle_getting_off = false
			player.transparent = true
			player.through = true
			player.vehicle_speed = 6
			_sync_vehicle(v)
			_play_vehicle_bgm(v)
		elif not _vehicle_getting_on and not _vehicle_getting_off:
			if int(v.altitude) > 0:
				_vehicle_getting_off = true
				player.transparent = true
			else:
				_vehicle_getting_on = true
		elif _vehicle_getting_off:
			player.transparent = true
	if airship != null and is_instance_valid(airship):
		airship.queue_free()
	airship = MVCharacter.new()
	airship.name = "Airship"
	airship.tilemap = lower
	# Game_Vehicle.initMoveSpeed：飞艇 6。驾驶中每帧先抄玩家上一帧的位置、再按自己的速度走一帧，与玩家同速才正好重合（行走动画也按 6）
	airship.move_speed = 6
	chars.add_child(airship)
	airship.locate(int(v.x), int(v.y))
	airship_plate = XDesignationPlate.new()
	airship.add_child(airship_plate)
	airship_shadow = Sprite2D.new()
	airship_shadow.name = "AirshipShadow"
	var shadow_path := XDB.img_path("system", "Shadow1")
	airship_shadow.texture = load(shadow_path) if shadow_path != "" else null
	airship_shadow.centered = false
	if airship_shadow.texture != null:
		airship_shadow.offset = -Vector2(airship_shadow.texture.get_width() / 2.0, airship_shadow.texture.get_height())
	airship_shadow.z_index = AIRSHIP_SHADOW_Z
	airship_shadow.z_as_relative = false
	airship.add_child(airship_shadow)
	_refresh_airship_sprite(v)
	_sync_followers_look()


## Game_Vehicle.refresh／updateAirship：只在停在本图时显示；驾驶中跟着玩家、在角色上方并播放行走动画，停着时在角色下方
func _refresh_airship_sprite(v: Dictionary) -> void:
	if airship == null or not is_instance_valid(airship):
		return
	if airship.character_name != str(v.characterName) or airship.character_index != int(v.characterIndex):
		airship.set_image(str(v.characterName), int(v.characterIndex))
	airship.transparent = int(v.mapId) != map_id
	if bool(v.driving):
		airship.grid = player.grid
		airship.real = player.real
	elif airship.grid != Vector2i(int(v.x), int(v.y)):
		airship.locate(int(v.x), int(v.y))
	airship.direction = int(v.direction)
	airship.walk_anime = bool(v.driving)
	airship.step_anime = int(v.altitude) >= AIRSHIP_MAX_ALTITUDE
	airship.priority_type = 0 if int(v.altitude) <= 0 else 2
	airship.altitude = int(v.altitude)
	airship._sync_position()
	_update_airship_shadow()


## Spriteset_Map.updateShadow：shadowX／Y＝飞艇不算高度的 screenX／Y（含行走图上移 6），透明度 255×高度÷48（不看飞艇是否透明）
func _update_airship_shadow() -> void:
	if airship_shadow == null or not is_instance_valid(airship_shadow):
		return
	airship_shadow.position = Vector2(0, airship.altitude - (0.0 if airship.is_object() else 6.0))
	airship_shadow.modulate.a = float(airship.altitude) / AIRSHIP_MAX_ALTITUDE


# ---- 解释器服务 ----
func show_text(face: String, idx: int, lines: Array) -> void:
	await message.show_text(face, idx, lines)

func show_text_with_choices(face: String, idx: int, lines: Array, options: Array, cancel_type: int) -> int:
	return await message.show_text_with_choices(face, idx, lines, options, cancel_type)

## 文字/选项/数值输入（XMessageBox.run 的参数）
func show_message(msg: Dictionary) -> int:
	return await message.run(msg)

## 指令 225 画面震动（Game_Screen.startShake／updateShake，每帧一次；Spriteset_Base 只横向偏移）
## Game_Screen.startFlash／updateFlash：颜色 [r, g, b, 强度]，每帧强度 ×(d−1)/d 直到 d 为 0；盖在地图上、窗口下
var _flash := {"color": Color(0, 0, 0, 0), "duration": 0}
var _flash_rect: ColorRect

func flash_screen(color: Array, duration: int) -> void:
	if _flash_rect == null:
		var layer := CanvasLayer.new()
		layer.layer = 5
		add_child(layer)
		_flash_rect = ColorRect.new()
		_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_flash_rect)
	_flash.color = Color(float(color[0]) / 255.0, float(color[1]) / 255.0, float(color[2]) / 255.0, float(color[3]) / 255.0)
	_flash.duration = duration
	_flash_rect.color = _flash.color

func _update_flash() -> void:
	if _flash.duration <= 0:
		return
	var d: int = _flash.duration
	_flash.color.a *= float(d - 1) / float(d)
	_flash.duration = d - 1
	if _flash_rect != null:
		_flash_rect.color = _flash.color

var _shake := {"power": 0.0, "speed": 0.0, "duration": 0, "dir": 1, "value": 0.0}

func shake_screen(power: int, speed: int, duration: int) -> void:
	_shake.power = float(power)
	_shake.speed = float(speed)
	_shake.duration = duration
	screen_shaken.emit()

func _update_shake() -> void:
	var k: Dictionary = _shake
	if k.duration > 0 or k.value != 0.0:
		var delta: float = k.power * k.speed * k.dir / 10.0
		if k.duration <= 1 and k.value * (k.value + delta) < 0:
			k.value = 0.0
		else:
			k.value += delta
		if k.value > k.power * 2:
			k.dir = -1
		if k.value < -k.power * 2:
			k.dir = 1
		k.duration -= 1
	_apply_camera_offset()


## 镜头偏移＝遇敌缩放偏移＋演出偏移（cine_offset）＋震屏
func _apply_camera_offset() -> void:
	if camera:
		camera.offset = _zoom_offset + cine_offset + Vector2(roundf(_shake.value) / camera.zoom.x, 0)

static func _black_rect() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate.a = 0.0
	return r

## 淡出淡入的帧数：Game_Interpreter.fadeSpeed／Scene_Base.fadeSpeed 都是 24 帧（0.4 秒；原来写成 0.3 秒）
const FADE_FRAMES := 24
## 传送提速（T224，Kyo 11-18「传送动画速度要优化」，O-605）：
## - 「光柱」动画 117（37 帧、地图 rate 4＝约 2.47 秒）：原版 602 处显示动画里 597 处是「等它播完」再场所移动（传送阵、回城等），
##   地图上播它改 rate 2（约 1.23 秒，帧序、闪光、音效时间点都按帧照旧，只是快一倍）。
## - 场所移动黑幕（201、地图传送页）淡出淡入各 24 帧→12 帧（0.4→0.2 秒）；事件 221／222 的淡出淡入不动。
## 合计一次光柱传送约 3.3 秒→1.7 秒（读图另算，见交付单量数）。false＝回到原版。
static var FAST_TRANSFER := true
const TRANSFER_ANIM := 117
const TRANSFER_ANIM_RATE := 2
const TRANSFER_FADE_FRAMES := 12

## 事件 221／222（解释器调）：淡出淡入画面，窗口不被盖住
func fade(out: bool) -> void:
	await _tween_alpha(screen_fader, out)

## 场所移动：黑幕盖住全部。fade_type 是 201 的第 6 个参数（Game_Player.fadeType）：0 黑、1 白、2 不淡出
## （Scene_Map.fadeOutForTransfer／fadeInForTransfer；原来一律黑、也不认「无」）
func transfer_fade(out: bool, fade_type := 0) -> void:
	if fade_type == 2:
		return
	fader.color = Color.WHITE if fade_type == 1 else Color.BLACK
	await _tween_alpha(fader, out, TRANSFER_FADE_FRAMES if FAST_TRANSFER else FADE_FRAMES)

func _tween_alpha(rect: ColorRect, out: bool, frames := FADE_FRAMES) -> void:
	var t := create_tween()
	t.tween_property(rect, "modulate:a", 1.0 if out else 0.0, frames / 60.0)
	await t.finished

func transfer(id: int, x: int, y: int, d: int, fade_type := 0) -> void:
	if XDB.map(id).is_empty() or not slice().get("maps", []).map(func(v): return int(v)).has(id):
		# 文字审 19-001：玩家不看内部地图号；号写进日志便于查是哪条事件指过来的（重制已开放全部原版路线，正常走不到这里）
		push_warning("场所移动到没收录的地图：Map%03d" % id)
		await message.show_text("", 0, ["\\c[2]（该区域暂未开放）"])
		return
	await transfer_fade(true, fade_type)
	await load_map(id, x, y, d if d > 0 else player.direction)
	await transfer_fade(false, fade_type)

func _resolve_bgm_path(target: String) -> String:
	if target.is_empty():
		return ""
	if target.begins_with("res://"):
		return target if ResourceLoader.exists(target) else ""
	return XDB.audio_path("bgm", target)


func _replace_bgm(target: String, audio: Dictionary) -> bool:
	var path := _resolve_bgm_path(target)
	var stream := load(path) as AudioStream if not path.is_empty() else null
	if stream == null:
		return false
	if is_instance_valid(lobby_fx):
		lobby_fx.reset_stage3_bgm()
	XAudio.stop_fade(bgm)
	bgm.stop()
	_bgm_name = target
	var source := str(audio.get("name", ""))
	_stage4_bgm_replaced = source == XLobbyCorruption.STAGE3_BGM_TRACK and target != source
	_bgm_audio = audio.duplicate()
	_bgm_audio["name"] = target
	bgm.stream = stream
	if map_id == XLobbyCorruption.MAP_ID and not XTianqi.active(XState.current):
		bgm.pitch_scale = 1.0
	bgm.volume_db = linear_to_db(float(audio.get("volume", 90)) / 100.0)
	bgm.stream_paused = false
	bgm.play(0.0)
	return true


func play_bgm(audio) -> void:
	var source := str(audio.get("name", "")) if audio is Dictionary else ""
	if source.is_empty():
		if is_instance_valid(lobby_fx):
			lobby_fx.reset_stage3_bgm()
		XAudio.stop_fade(bgm)
		bgm.stop()
		bgm.stream = null
		_bgm_name = ""
		_stage4_bgm_replaced = false
		_bgm_audio = null
		return
	var target := XLobbyCorruption.stage4_bgm_override(map_id, source)
	if target == _bgm_name:
		return
	if not _replace_bgm(target, audio) and target != source and (source != _bgm_name or bgm.stream == null):
		_replace_bgm(source, audio)


func refresh_stage4_lobby(apply_bgm := false) -> bool:
	if not is_inside_tree() or map_id != XLobbyCorruption.MAP_ID:
		return false
	var switched := is_instance_valid(lobby_fx) and lobby_fx.refresh_stage4()
	if apply_bgm:
		apply_stage4_bgm(false, 0.0)
	return switched


func apply_stage4_bgm(was_suspended := false, resume_pos := 0.0) -> void:
	if not is_inside_tree() or map_id != XLobbyCorruption.MAP_ID or not is_instance_valid(bgm):
		return
	var target := XLobbyCorruption.stage4_bgm_override(map_id, _bgm_name)
	var audio: Dictionary = _bgm_audio if _bgm_audio is Dictionary else {}
	if target != _bgm_name and _replace_bgm(target, audio):
		XAudio.fade_in(bgm, 1.2)
	elif was_suspended and bgm.stream != null:
		bgm.stream_paused = false
		if not bgm.playing:
			bgm.play(resume_pos)
		XAudio.fade_in(bgm)


## XMapScene：西游四阶变身演出唯一入口。返回时大厅要么已是四阶，要么因守卫失败保持原状；
## 无论哪种，本次挂起的 BGM 凭据都在这里交还且只交还一次。（T743，设计稿 v0.5 第 4 节）
func play_stage4_transform() -> void:
	var s := XState.current
	if s == null or XTianqi.active(s):
		return   # 天启篇：不截快照、不碰音频、不写任何键（天启篇不注入 rift4，不会有凭据）
	if _s4_transform_running:
		return   # 演出进行中又被调：立即返回，不等、不交凭据、不动音轨
	if not is_inside_tree() or map_id != XLobbyCorruption.MAP_ID:
		return
	if is_instance_valid(lobby_fx) and lobby_fx._s4_applied:
		_release_stage4_hold()   # 已是四阶：只交还凭据（有就交，没有什么都不做），不重放
		return
	var guard := XLobbyCorruption.STAGE4_TRANSFORM and is_instance_valid(lobby_fx) and XLobbyCorruption.stage4_active(s) \
		and not XLobbyCorruption.stage4_ground_textures().is_empty()
	if not guard:
		# 路径④：瞬间热切（T729），再按凭据交还；没有凭据照 T729 换曲
		refresh_stage4_lobby(false)
		if _stage4_hold.is_empty():
			apply_stage4_bgm(false, 0.0)
		else:
			_release_stage4_hold()
		return
	_s4_transform_running = true
	if not _stage4_hold.is_empty() and bool(_stage4_hold.get("fx_paused", false)) and not bool(_stage4_hold.get("fx_resumed", false)):
		lobby_fx.set_process(true)
		_stage4_hold["fx_resumed"] = true
	if _stage4_hold.is_empty():
		_s4_bgm_plan = _stage4_bgm_plan()
	var node := XLobbyStage4Transform.new()
	_s4_transform = node
	lobby_fx.add_child(node)
	node.setup(self, lobby_fx)
	var serial := map_serial
	var was_cancelled: bool = await node.finished
	stage4_last_run = {"elapsed": node.elapsed_real(), "skipped": node.skipped, "degraded": node.degraded,
		"cancelled": was_cancelled, "simple": node.simple, "debris": node.debris_spawned, "hot_cut_frame": node.hot_cut_frame}
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if was_cancelled or serial != map_serial:
		_s4_transform_running = false
		_drop_stage4_hold()
		return
	if node.degraded and is_instance_valid(lobby_fx):
		lobby_fx.refresh_stage4()
	_release_stage4_hold()
	if is_instance_valid(node):
		await node.hold_input_until_release()
	if is_instance_valid(node):
		if node.still_held():
			node.enter_echo_guard()
		else:
			node.queue_free()
	if _s4_transform == node:
		_s4_transform = null
	_s4_transform_running = false


## 漫画 18.5 秒的预载信号（T724 卡 4 的 lobby_transform_prepare 接这里）：只预载，不截图、不改画面，重复调用无副作用
func stage4_transform_prepare() -> void:
	if map_id != XLobbyCorruption.MAP_ID or XTianqi.active(XState.current):
		return
	XLobbyStage4Transform.preload_assets()


func _cancel_stage4_transform() -> void:
	if is_instance_valid(_s4_transform):
		_s4_transform.cancel()
		if _s4_transform.get_parent() != null:
			_s4_transform.get_parent().remove_child(_s4_transform)
		_s4_transform.queue_free()
	_s4_transform = null
	_s4_transform_running = false


## 漫画开播时调（T724 卡 5 在 play_rift4_anim() 开头用它替代自己的暂停代码）：停淡入、暂停 BGM、停低鸣与滴水、
## 暂停 lobby_fx（事件没在跑时），状态存进凭据，由 play_stage4_transform() 收尾时交还（只一次）
func begin_stage4_hold() -> void:
	if not _stage4_hold.is_empty() or XTianqi.active(XState.current):
		return
	if is_instance_valid(lobby_fx):
		lobby_fx.suspend_stage3_audio()
	var playing := bgm != null and bgm.playing and not bgm.stream_paused
	var hold := {"bgm_was_playing": playing, "bgm_pos": bgm.get_playback_position() if playing else 0.0,
		"prev_name": _bgm_name, "stream": bgm.stream, "volume_db": _bgm_target_db(), "paused_by_hold": false,
		"fx_paused": false, "fx_resumed": false, "map_serial": map_serial}
	XAudio.stop_fade(bgm)
	bgm.volume_db = float(hold.volume_db)
	if playing:
		bgm.stream_paused = true
		hold.paused_by_hold = true
	if lobby_fx != null and is_instance_valid(lobby_fx):
		if lobby_fx._hum != null and is_instance_valid(lobby_fx._hum):
			lobby_fx._hum.stop()
		if lobby_fx._drip != null and is_instance_valid(lobby_fx._drip):
			lobby_fx._drip.stop()
		if lobby_fx._ambient != null and is_instance_valid(lobby_fx._ambient):
			lobby_fx._ambient.queue_free()
			lobby_fx._ambient = null
		if not lobby_fx.rift_event_running() and lobby_fx.is_processing():
			lobby_fx.set_process(false)
			hold.fx_paused = true
	_stage4_hold = hold


func has_stage4_hold() -> bool:
	return not _stage4_hold.is_empty()


## BGM 当前的目标音量：淡入／淡出还在走时取登记的目标值，不拿半路的小音量当原音量（P3-12）
func _bgm_target_db() -> float:
	var old = bgm.get_meta("fade_tween") if bgm.has_meta("fade_tween") else null
	if old is Tween and old.is_valid():
		return float(bgm.get_meta("fade_target", bgm.volume_db))
	return bgm.volume_db


## 像素路径（无凭据）开演时：算好四阶曲并预载；要换曲且新曲读得到，热切后才把旧曲淡到静音（不停流）
func _stage4_bgm_plan() -> Dictionary:
	var target := XLobbyCorruption.stage4_bgm_override(map_id, _bgm_name)
	var plan := {"target": target, "volume_db": _bgm_target_db(), "fade": false, "faded": false, "serial": map_serial}
	if target != _bgm_name and bgm.stream != null:
		var path := _resolve_bgm_path(target)
		var stream := load(path) as AudioStream if not path.is_empty() and not XLobbyStage4Transform.TEST_FAIL_BGM_PRELOAD else null
		plan.fade = stream != null
		if stream == null:
			plan.target = _bgm_name   # 新曲读不到：旧曲从头到尾不动，收尾也不换
	return plan


## 热切后 0.8 秒把旧曲淡到静音：tween 照 XAudio 登记 fade_tween／fade_target，收尾 stop_fade 能撤（P3-12 另外显式复原音量）。
## 演出按真实秒走，淡出也按真实秒（R1 P3-1：随 time_scale 时 2 倍速约 1.2 秒就静音）
func _stage4_fade_old_bgm() -> void:
	if _s4_bgm_plan.is_empty() or not bool(_s4_bgm_plan.fade) or bool(_s4_bgm_plan.faded) or bgm == null or not bgm.is_inside_tree():
		return
	_s4_bgm_plan.faded = true
	XAudio.stop_fade(bgm)
	var target := float(_s4_bgm_plan.volume_db)
	bgm.volume_db = target
	var gain := db_to_linear(target)
	var tween := bgm.create_tween()
	tween.set_ignore_time_scale(true)
	bgm.set_meta("fade_tween", tween)
	bgm.set_meta("fade_target", target)
	tween.tween_method(func(k: float): bgm.volume_db = linear_to_db(maxf((1.0 - k) * gain, 0.0001)), 0.0, 1.0, 0.8)


## 只由 play_stage4_transform() 收尾（和路径④）调：有凭据按凭据交还，没有按像素路径的计划换曲；交还后清掉。
## 收尾的淡入按真实秒（R1 P3-1：演出按真实秒，末帧后 1.2 秒淡入不随变速齿轮缩短）
func _release_stage4_hold() -> void:
	if not _stage4_hold.is_empty():
		var hold := _stage4_hold
		_stage4_hold = {}
		stage4_hold_releases += 1
		if int(hold.map_serial) != map_serial or bgm == null:
			return
		XAudio.stop_fade(bgm)
		bgm.volume_db = float(hold.volume_db)
		if bool(hold.bgm_was_playing):
			var target := XLobbyCorruption.stage4_bgm_override(map_id, str(hold.prev_name))
			var audio: Dictionary = _bgm_audio if _bgm_audio is Dictionary else {}
			if target != str(hold.prev_name) and not XLobbyStage4Transform.TEST_FAIL_BGM_REPLACE and _replace_bgm(target, audio):
				XAudio.fade_in(bgm, 1.2, true)
			else:
				bgm.volume_db = float(hold.volume_db)
				bgm.stream_paused = false
				if not bgm.playing and bgm.stream != null:
					bgm.play(float(hold.bgm_pos))
				XAudio.fade_in(bgm, XAudio.REPLAY_FADE, true)
		elif bool(hold.paused_by_hold):
			bgm.stream_paused = false
		if bool(hold.fx_paused) and not bool(hold.fx_resumed) and is_instance_valid(lobby_fx):
			lobby_fx.set_process(true)
		return
	if _s4_bgm_plan.is_empty():
		return
	var plan := _s4_bgm_plan
	_s4_bgm_plan = {}
	if int(plan.serial) != map_serial or bgm == null:
		return
	if bool(plan.faded):
		# R1 P3-2：只有本次演出发起过淡出才收它、复原音量；没淡出（新曲读不到、庆典不换曲）时别人的淡入照走
		XAudio.stop_fade(bgm)
		bgm.volume_db = float(plan.volume_db)
	var target := str(plan.target)
	if target != _bgm_name:
		var audio: Dictionary = _bgm_audio if _bgm_audio is Dictionary else {}
		if not XLobbyStage4Transform.TEST_FAIL_BGM_REPLACE and _replace_bgm(target, audio):
			XAudio.fade_in(bgm, 1.2, true)
		elif bool(plan.faded):
			bgm.volume_db = float(plan.volume_db)
			XAudio.fade_in(bgm, XAudio.REPLAY_FADE, true)


## 换图／场景释放时调：撤淡入淡出、复原本次写过的音量、清凭据；不续播旧流也不换曲，交给新地图自动放曲
func _drop_stage4_hold() -> void:
	if not _s4_bgm_plan.is_empty():
		var plan := _s4_bgm_plan
		_s4_bgm_plan = {}
		if bgm != null and int(plan.serial) <= map_serial and bool(plan.faded):
			XAudio.stop_fade(bgm)   # R1 P3-2：同收尾，只撤本次发起的淡出
			bgm.volume_db = float(plan.volume_db)
	if _stage4_hold.is_empty():
		return
	var hold := _stage4_hold
	_stage4_hold = {}
	# T743 R1 P3-4（T753 P3-1）：非事件态挂凭据后在开演前换图／同图重定位，必须同步恢复 lobby_fx.set_process(true)
	if bool(hold.fx_paused) and not bool(hold.fx_resumed) and is_instance_valid(lobby_fx):
		lobby_fx.set_process(true)
	if bgm == null or not is_instance_valid(bgm):
		return
	if bgm.stream != hold.stream:
		return   # 已经不是凭据那条流（别的地图换过曲）：不去碰
	XAudio.stop_fade(bgm)
	bgm.volume_db = float(hold.volume_db)
	if bool(hold.paused_by_hold):
		bgm.stream_paused = false
		bgm.stop()
		_bgm_name = ""   # 新地图 autoplay 同名曲时从头放，不续播旧位置


## 事件指令 261 播放电影（MVInterpreter._host_command）：XMoviePlayer 盖在画面上，放完再接着执行
func play_movie(name: String) -> void:
	var movie := XMoviePlayer.start(name)
	if movie != null:
		await movie.finished


## 三阶漫画动画（T430，分镜 v0.5）：暂停大厅 BGM 并让 lobby_fx 低鸣／氛围小字让路，截当前视口传给 XRift3Anim，
## 播完（自然结束或跳过）直接恢复大厅 BGM（不摆 XUFENG_EV 上地图）并返回解释器。
func play_rift3_anim(allow_placeholder := false) -> void:
	if not XRift3Anim.available() and not allow_placeholder:
		return
	if is_instance_valid(lobby_fx):
		lobby_fx.suspend_stage3_audio()
	var bgm_was_playing := bgm != null and bgm.playing and not bgm.stream_paused
	var bgm_pos := bgm.get_playback_position() if bgm_was_playing else 0.0
	if bgm_was_playing:
		XAudio.stop_fade(bgm)
		bgm.stream_paused = true
	var fx_paused := false
	if lobby_fx != null and is_instance_valid(lobby_fx):
		if lobby_fx._hum != null and is_instance_valid(lobby_fx._hum):
			lobby_fx._hum.stop()
		if lobby_fx._drip != null and is_instance_valid(lobby_fx._drip):
			lobby_fx._drip.stop()
		if lobby_fx._ambient != null and is_instance_valid(lobby_fx._ambient):
			lobby_fx._ambient.queue_free()
			lobby_fx._ambient = null
		if not lobby_fx.rift_event_running() and lobby_fx.is_processing():
			lobby_fx.set_process(false)
			fx_paused = true
	var vp_tex: Texture2D = null
	if DisplayServer.get_name() != "headless":
		var vp := get_viewport()
		var raw_tex := vp.get_texture() if vp != null else null
		var img := raw_tex.get_image() if raw_tex != null else null
		if img != null and not img.is_empty():
			vp_tex = ImageTexture.create_from_image(img)
	var anim := XRift3Anim.play(self, vp_tex, allow_placeholder)
	if anim != null:
		await anim.finished
	if not is_inside_tree():
		return
	if fx_paused and lobby_fx != null and is_instance_valid(lobby_fx):
		lobby_fx.set_process(true)
	if bgm_was_playing and bgm != null and is_instance_valid(bgm):
		bgm.stream_paused = false
		if not bgm.playing and bgm.stream != null:
			bgm.play(bgm_pos)
		XAudio.fade_in(bgm)


func _cancel_rift4_anim() -> void:
	var anim := get_node_or_null(XRift4Anim.NODE_NAME)
	if anim != null and is_instance_valid(anim):
		XRift4Anim.missed_lines.clear()
		if anim.has_method("_finish"):
			anim._finish()
		if anim.get_parent() != null:
			anim.get_parent().remove_child(anim)
		anim.queue_free()


## 四阶利姆露现身漫画动画（T754 卡 5；分镜 v0.3＋大厅 v0.5 §4.2/§4.7/§6.2）：
## 西游档专属（XTianqi.active 守卫）；开播挂 begin_stage4_hold() 托管 BGM 与 lobby_fx；截当前三阶视口传给 XRift4Anim；
## 将 18.5s 预载信号 lobby_transform_prepare 绑到 stage4_transform_prepare()（仅预载不热切）；
## 漫画结束时不热切大厅、不释放 BGM 凭据，交由后续补播与 play_stage4_transform() 统一收尾。
func play_rift4_anim(allow_placeholder := false) -> void:
	var s := XState.current
	if s == null or XTianqi.active(s):
		return
	if not XRift4Anim.available() and not allow_placeholder:
		return
	if not is_inside_tree() or map_id != XLobbyCorruption.MAP_ID:
		return
	begin_stage4_hold()
	var vp_tex: Texture2D = null
	if DisplayServer.get_name() != "headless":
		var vp := get_viewport()
		var raw_tex := vp.get_texture() if vp != null else null
		var img := raw_tex.get_image() if raw_tex != null else null
		if img != null and not img.is_empty():
			vp_tex = ImageTexture.create_from_image(img)
	var anim := XRift4Anim.play(self, vp_tex, allow_placeholder)
	if anim == null:
		_release_stage4_hold()
		return
	anim.lobby_transform_prepare.connect(stage4_transform_prepare, CONNECT_ONE_SHOT)
	await anim.finished


func play_se(audio) -> void:
	var p := XDB.audio_path("se", str(audio.get("name", ""))) if audio is Dictionary else ""
	if p != "":
		se.stream = load(p)
		se.play()


func play_bgs(audio: Dictionary) -> void:
	var path := XDB.audio_path("bgs", str(audio.get("name", "")))
	XAudio.stop_fade(bgs)
	bgs.stop()
	if path != "":
		bgs.stream = load(path)
		bgs.volume_db = linear_to_db(float(audio.get("volume", 90)) / 100.0)
		bgs.pitch_scale = float(audio.get("pitch", 100)) / 100.0
		bgs.play()


## AudioManager.stopMe：ME 放完，暂停着的 BGM 接着放、_replayFadeTime 0.5 秒淡入（原来直接接上、不淡入）
func _me_finished() -> void:
	if bgm.stream_paused:
		bgm.stream_paused = false
		XAudio.fade_in(bgm)


## BattleManager.replayBgmAndBgs → AudioManager.replayBgm／replayBgs：开战时停在原位置的地图曲、环境音接着放、
## _replayFadeTime 0.5 秒淡入（原来回地图直接接上、不淡入）。接过来的战斗 ME 还在放时地图曲等它放完（_me_finished）再淡入
func _replay_map_audio() -> void:
	if me.playing:
		bgm.stream_paused = true
	elif bgm.stream_paused:
		bgm.stream_paused = false
		XAudio.fade_in(bgm)
	if bgs.stream_paused:
		bgs.stream_paused = false
		XAudio.fade_in(bgs)


## 战斗结束时战斗 ME（胜利 Victory2／全灭 Defeat2）还没放完：原版 ME 不随 Scene_Battle 结束停，回地图接着放，
## 地图曲（replayBgmAndBgs 换回的）等它放完才响（AudioManager.playBgm 的 !this._meBuffer），再 0.5 秒淡入。
## 这里把战斗的 ME 播放器的曲子和位置接到地图自己的 me 上；返回是否接了
func take_battle_me(battle: XBattleScene) -> bool:
	if battle == null or battle.me == null or not battle.me.playing:
		return false
	me.stop()
	me.stream = battle.me.stream
	me.volume_db = battle.me.volume_db
	me.pitch_scale = battle.me.pitch_scale
	var pos := battle.me.get_playback_position()
	battle.me.stop()
	me.play(pos)
	return true


func play_me(audio: Dictionary) -> void:
	if is_instance_valid(lobby_fx):
		lobby_fx.reset_stage3_bgm()
	me.stop()
	var path := XDB.audio_path("me", str(audio.get("name", "")))
	bgm.stream_paused = path != ""
	if path != "":
		me.stream = load(path)
		me.volume_db = linear_to_db(float(audio.get("volume", 90)) / 100.0)
		me.pitch_scale = float(audio.get("pitch", 100)) / 100.0
		me.play()

## 战斗：返回 0 胜利 1 逃跑 2 战败（MV 语义）
## 上一场战斗是被事件 353 游戏结束收场的（原版直接 goto Scene_Gameover，可输的战斗也一样；301 据此走结束画面，审查第 75 期 P3-1）
var last_battle_game_over := false
## 上一场战斗按「逃跑」收场（_escaped：逃跑成功、340 中止）：即使 340 同帧全灭把结果改写成 2，updateBattleEnd 也只 pop 回地图，
## 不去结束画面、不复活（GB13）
var last_battle_escaped := false
## 新界面 2C 全灭页（T265）：本场敌群号（B 版写「倒在谁面前」）、全灭那场战斗最后一帧（灭印的去色底）。运行时字段，不进存档
var last_battle_troop := 0
var last_battle_shot: Texture2D = null

func start_battle(troop_id: int, can_escape: bool, can_lose: bool, random_encounter := false, heartsteel_hangup := false) -> int:
	if _battle_active or _in_battle:
		return -1  # 已有战斗占用地图，未开战。
	_set_battle_active(true)  # 先锁住新步，让已开始的这一步滑完再停角色节点。
	_release_touch_controls()
	if not random_encounter:
		await XTianqiLine.before_battle(self, XState.current, troop_id)  # 天启篇四线：10／20／30 层守层者变使徒，先放骑士的声音
	# BattleManager.saveBgmAndBgs/playBattleBgm：地图音乐不能和战斗音乐叠播，返回保留播放位置。
	if is_instance_valid(lobby_fx):
		lobby_fx.suspend_stage3_audio()
	me.stop()
	if map_id == XLobbyCorruption.MAP_ID and not XTianqi.active(XState.current):
		bgm.pitch_scale = 1.0
	bgm.stream_paused = true
	bgs.stream_paused = true
	var transition := XBattleTransition.enabled()
	if transition:
		XSound.system(7)  # Scene_Map.launchBattle：SoundManager.playBattleStart（Battle1）
	var hud_was := hud.visible
	hud.visible = false
	XBattlePerf.begin(troop_id)  # T785：开战耗时记录（只发行包西游档，收场写进存档目录）
	var shot := await _snapshot()
	XBattlePerf.mark("snapshot")
	XPartySkills.battle_start(XState.current)  # BattleManager.startBattle 包装：装备学技能变了刷共享、成员变了刷羁绊
	last_battle_troop = troop_id
	last_battle_shot = null
	var battle := XBattleScene.new()
	battle.setup(troop_id, can_escape, can_lose, battle_map(), shot, random_encounter, heartsteel_hangup)
	# 遇敌演出（XBattleTransition）：地图层拉近、第 30 帧放战斗 BGM 并淡出；窗口层（HUD）不缩放，照样在黑幕下
	var fade: XSceneFade = null
	if transition:
		hud.visible = hud_was
		fade = await _encounter_effect(battle)
	# 原版战斗没有 _tipSpr；只保留快照里的那一帧，活提示在后台继续倒数。
	difficulty_notice.hide()
	hud.visible = false
	battle.fade_in = transition
	ui.add_child(battle)
	ui.move_child(hang_overlay, -1)
	if fade != null:
		fade.queue_free()   # 战斗自己的黑幕接着从 255 淡入
	_in_battle = true
	# 战斗期间 Scene_Map 不更新（$gameMap／$gamePlayer.update 都不跑）：地图上的玩家、事件、跟随者不走动、不取随机数。
	# 挂机计时在本场景 _physics_process，照常走。
	chars.process_mode = Node.PROCESS_MODE_DISABLED
	battle.escape_audio.connect(func():   # O-254：逃跑消息出来时就换回地图曲（收场时下面几步再调一次，已换过的不动）
		battle.stop_bgm()
		take_battle_me(battle)
		_replay_map_audio())
	var result: int = await battle.finished
	if result == 0:
		_drop_tianqi_knight()  # T1015：打赢了，还盖着战斗画面时就撤掉路上的骑士，回地图后的台词、结算时平台是空的
	last_battle_game_over = battle.logic.game_over
	last_battle_escaped = battle.logic.escaped and not battle.logic.game_over
	if last_battle_game_over and XSkin2C.gameover_on() and DisplayServer.get_name() != "headless":
		var img := get_viewport().get_texture().get_image()
		last_battle_shot = ImageTexture.create_from_image(img) if img != null and not img.is_empty() else null   # T265 核查 P3：取帧失败不建空贴图
	# BattleManager.replayBgmAndBgs 在战斗收场时就调（胜利是关结算画面的 endVictoryPhase，全灭／逃跑在 process 里），
	# 早于 Scene_Battle 的淡出：战斗曲（或胜利曲）这时停，地图曲接着放、淡入；没放完的 ME 地图接过来
	battle.stop_bgm()
	take_battle_me(battle)
	_replay_map_audio()
	var out: XSceneFade = null
	if transition:
		# Scene_Battle.stop：淡出 24 帧（全灭去结束画面 48 帧）；回地图后 Scene_Map.start 的淡入第 2 帧就被 Codex_MapSceneRecovery 清掉，只暗一帧
		out = XSceneFade.new()
		out.mouse_filter = Control.MOUSE_FILTER_STOP
		ui.add_child(out)
		out.start_out(XBattleTransition.SLOW_FADE_FRAMES if result == 2 and not last_battle_escaped and (not can_lose or last_battle_game_over) else XBattleTransition.FADE_FRAMES)
		while out.busy():
			out.step()
			XBattleTransition.note({"phase": "out", "fade": out.opacity})
			await get_tree().physics_frame
		_end_battle_bgm(battle)
	battle.queue_free()
	if out != null:
		out.start_in(XBattleTransition.FADE_FRAMES)
		out.step()
		XBattleTransition.note({"phase": "back", "fade": out.opacity})
		await get_tree().physics_frame
		out.queue_free()
	# 等正常释放，避免入场协程还在运行时把节点移出树，也让连续事件战各自独占地图。
	if is_instance_valid(battle) and battle.is_inside_tree():
		await battle.tree_exited
	if is_instance_valid(chars):
		chars.process_mode = Node.PROCESS_MODE_INHERIT
	_in_battle = false
	difficulty_notice.clock.paint()
	# Scene_Battle.terminate → refrishHangUp：死亡停止；仍在挂机就自动吃药、按场数自动卖出
	XHangUp.after_battle(XState.current)
	if XHangUp.is_active(XState.current):
		var logic := XBattleLogic.new()
		logic.state = XState.current
		XHangUpAuto.after_battle_recovery(XState.current, logic)
		if XHangUpAuto.after_battle_sell(XState.current) >= 0:
			XToast.show_text("装备出售完成")
	hud.visible = true
	XItemMarks.deploy_start(XState.current)  # 战后回地图＝Scene_Map.start
	XStarburstBooks.map_start(XState.current)  # 星爆三本被动书 Scene_Map.start 包装：老存档补发
	_reset_transfer_button()
	_replay_map_audio()   # 上面收场时已接上；中途被别的事停了的再补一次（已在放的不动）
	refresh_events()
	if not random_encounter:
		await XTianqiRewards.after_map_battle(self, XState.current, troop_id, result)  # 天启篇奖励：使徒掉净印、31～33 层终焉 Boss 掉核
		await XTianqiSect.after_map_battle(self, XState.current, troop_id, result)  # 天启篇教派连带内容包乙：20 层使徒打赢，小小鱼松第二重枷锁
	if _release_touch_controls():
		await get_tree().process_frame  # 合成的松键要等输入缓冲派发，同一渲染帧里仍可能有地图物理步。
	_set_battle_active(false)
	return result

## 遇敌演出要用的战斗 BGM（归地图；战斗拿去当自己的 bgm，打完由 _end_battle_bgm 收掉）
var _battle_bgm: AudioStreamPlayer
## 遇敌演出时地图镜头的额外偏移（世界坐标）；_update_shake 在它上面加震屏
var _zoom_offset := Vector2.ZERO


## Scene_Map.updateEncounterEffect（XBattleTransition）：60 帧，镜头以玩家为中心缩放，第 30 帧放战斗 BGM、开始 24 帧淡出。
## 返回盖在画面最上层的黑幕（演出完是全黑），由调用方在战斗画面放好后移除。期间挡住鼠标（原版场景已停用、不收输入）。
func _encounter_effect(battle: XBattleScene) -> XSceneFade:
	var fade := XSceneFade.new()
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(fade)
	var base := encounter_zoom_base()
	for n in range(1, XBattleTransition.ENCOUNTER_FRAMES + 1):
		var q := XBattleTransition.zoom_at(n)
		apply_encounter_zoom(base, q)
		if n == XBattleTransition.BGM_FRAME:
			_battle_bgm = XBattleScene.new_bgm_player(XBattleScene.battle_music())
			add_child(_battle_bgm)
			if _battle_bgm.stream != null:
				_battle_bgm.play()
			battle.prestarted_bgm = _battle_bgm
			fade.start_out(XBattleTransition.FADE_FRAMES)
		fade.step()
		XBattleTransition.note({"phase": "encounter", "n": n, "zoom": q, "fade": fade.opacity, "bgm": _battle_bgm != null})
		await get_tree().physics_frame
	reset_encounter_zoom(base)  # Game_Screen.onBattleStart → clearZoom：战斗画面盖住后镜头复原
	return fade


## 遇敌演出开始时的镜头：缩放中心（$gamePlayer.screenX／screenY，非物件角色上移 6，再上移 24）、画面左上角的世界坐标、原来的镜头边界。
## 演出期间放开边界，免得拉近时被地图边夹住（原版 spriteset 整体缩放，不看地图边）。
func encounter_zoom_base() -> Dictionary:
	var ct := get_viewport().get_canvas_transform()
	var at := ct * player.global_position + Vector2(0, -(0.0 if player.is_object() else 6.0) - XBattleTransition.ZOOM_LIFT)
	var base := {"at": Vector2(floorf(at.x + 0.5), floorf(at.y + 0.5)), "top_left": camera.get_screen_center_position() - XSkin4A.view_size(self) / 2.0,
		"limits": [camera.limit_left, camera.limit_top, camera.limit_right, camera.limit_bottom]}
	const FREE := 10000000
	camera.limit_left = -FREE
	camera.limit_top = -FREE
	camera.limit_right = FREE
	camera.limit_bottom = FREE
	return base


## 镜头缩放 q：画面坐标 s 变成 shift＋q·s（Spriteset_Base.updatePosition），Camera2D 画面左上角的世界坐标因此是 top_left − shift／q
func apply_encounter_zoom(base: Dictionary, q: float) -> void:
	var screen := XSkin4A.view_size(self)  # 新界面 4A：铺满时按可见宽度（关着 1280×720）
	var shift := XBattleTransition.zoom_shift(base.at, q)
	camera.zoom = Vector2(q, q)
	_zoom_offset = ((base.top_left as Vector2) - shift / q + screen / (2.0 * q)) - camera.global_position
	camera.offset = _zoom_offset + cine_offset + Vector2(roundf(_shake.value) / q, 0)


func reset_encounter_zoom(base: Dictionary) -> void:
	camera.zoom = Vector2.ONE
	_zoom_offset = Vector2.ZERO
	camera.offset = cine_offset + Vector2(roundf(_shake.value), 0)
	camera.limit_left = base.limits[0]
	camera.limit_top = base.limits[1]
	camera.limit_right = base.limits[2]
	camera.limit_bottom = base.limits[3]


func _end_battle_bgm(battle: XBattleScene) -> void:
	if _battle_bgm != null and is_instance_valid(_battle_bgm):
		_battle_bgm.stop()
		_battle_bgm.queue_free()
	_battle_bgm = null
	battle.prestarted_bgm = null


## 截图时先藏起触屏虚拟按键（O-351）；false 照旧连按键一起截。
static var SNAP_HIDE_TOUCH := true


## Scene_Map.snapForBattleBackground：隐藏窗口层（对话框、地图名、菜单按钮）后截取地图画面，
## 裁成 1280×720 画布范围。无画面（测试）时返回 null。
func _snapshot() -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	# 窗口层（对话框、地图名）不进截图：snapForBattleBackground 隐藏窗口层，Scene_Map.terminate 先隐藏地图名
	var plate: CanvasItem = hud.find_child("MapNamePlate", true, false)
	var was := message.visible
	var plate_was := plate.visible if plate else false
	var diff_was := difficulty_notice.visible if (difficulty_notice != null and XUiSkin.on()) else false
	message.visible = false
	if plate:
		plate.visible = false
	if diff_was:
		difficulty_notice.visible = false
	# 触屏虚拟按键（CanvasLayer 120，在根视口里）也不进截图：否则战斗背景（这张快照）里留着一份 A／B，
	# 跟上面活的按键叠成两份（玩家反馈 v0.01.01）。原版 Mehmet_GhostButtons 的按键是场景子节点，同样会被截进去，按原版缺陷修掉。
	var pad := XTouchControls.instance if SNAP_HIDE_TOUCH else null
	if is_instance_valid(pad):
		pad.hide_for_snapshot()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	message.visible = was
	if plate:
		plate.visible = plate_was
	if diff_was and is_instance_valid(difficulty_notice):
		difficulty_notice.visible = diff_was
	if img == null or img.is_empty():
		return null
	var ft := get_viewport().get_final_transform()
	var r := Rect2i(Rect2(ft.origin, ft.get_scale() * get_viewport().get_visible_rect().size)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.size.x <= 0 or r.size.y <= 0:
		return null
	var want := Vector2i(1280, 720)
	if wide_active() and r.size.y > 0 and r.size.x * 9 > r.size.y * 16 + 4:
		# 新界面 4A：铺满时，地图够宽（或横向循环）就保留宽度（战斗背景照原尺寸铺开）；地图比画面窄（两边是黑的）只取中间 16:9，
		# 战斗那边再垫一张放大压暗的同图把两侧延展出来
		var vw := get_viewport().get_visible_rect().size.x
		if lower != null and (lower.loop_x or lower.width * TS >= vw - 1.0):
			want.x = maxi(1280, roundi(720.0 * r.size.x / r.size.y))
		else:
			var cw := roundi(r.size.y * 16.0 / 9.0)
			r = Rect2i(r.position.x + (r.size.x - cw) / 2, r.position.y, cw, r.size.y)
	img = img.get_region(r)
	# MV 快照是 1280×720 位图；高分屏截到的大图缩回画布尺寸，放大镜头时才会和原版一样柔化
	if img.get_size() != want:
		img.resize(want.x, want.y, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)


## Game_Map.adjustX/Y($gamePlayer.x/y)：玩家所在格减去画面左上角（以格计，镜头未对齐格时有小数）
func player_screen_tile() -> Vector2:
	if player == null or camera == null:
		return Vector2.ZERO
	var origin := camera.get_screen_center_position() - Vector2(1280, 720) / 2.0
	return Vector2(player.grid) - origin / TS


## 主菜单「真气」：Game_Map.setupStartingEvent 里由地图解释器执行 CodexZhenqi.retreat（事件 ID 为 0）
func run_zhenqi_retreat() -> void:
	if busy:
		return
	_set_busy(true)
	await XZhenqiRetreat.run(self)
	_set_busy(false)
	refresh_events()


## Consume the captured session's shared slot; an old menu cannot drain a new game.
func run_reserved_common_event(owner: XState) -> void:
	if owner == null or owner != XState.current or busy or _menu_open or owner.peek_common_event() <= 0:
		return
	await run_common_event(owner.peek_common_event(), owner)


## 公共事件（事件 ID 为 0）。预约消费按原版先 setup 游标，再 clear，再执行。
func run_common_event(id: int, reservation: XState = null) -> void:
	var ce := XDB.rec("CommonEvents", id)
	if busy:
		return
	if ce.is_empty():
		# 预约了不存在的公共事件：清槽，免得 _process 每帧看到预约而永远不查自动执行事件（原版此处直接报错）
		if reservation != null:
			reservation.clear_common_event()
		return
	_set_busy(true)
	var interp := MVInterpreter.new(self, map_id, 0, XTianqiOldSkills.edit(id, ce.list))
	interp.common_id = id
	interp.item_use_refund = XTianqiSecrets.bind_item_use(reservation, id) if reservation != null else {"none": true}
	var rm_ce := id == XRimuru.CE_RECRUIT and reservation != null
	if rm_ce:
		XRimuru.begin_ce2526(reservation)
	if reservation != null:
		reservation.clear_common_event()
		XItemBagReturn.event_started(reservation, id)
	await interp.run()
	if rm_ce:
		XRimuru.end_ce2526(reservation)
	if not interp.skipped.is_empty():
		skipped_log.append_array(interp.skipped)
	_set_busy(false)
	refresh_events()


# ---- 角色、动画、提示、输入、存档 ----
## Game_Interpreter.character：-1 玩家，0 本事件，N 为该事件（不在本图则为空）
func character(id: int, this_event: int) -> MVCharacter:
	if id < 0:
		return player
	var want := this_event if id == 0 else id
	for e in events:
		if e.event_id == want:
			return e
	return null


## 在角色身上播 MV 动画（Sprite_Animation：0 头上 1 中心 2 脚下 3 画面中央）
func show_animation(ch: MVCharacter, anim_id: int) -> MVAnimation:
	var a := XDB.rec("Animations", anim_id)
	if a.is_empty():
		return null
	var at := ch.position - Vector2(0, 0.0 if ch.is_object() else 6.0)
	match int(a.get("position", 1)):
		0:
			at.y -= ch.sprite_height()
		1:
			at.y -= ch.sprite_height() / 2.0
		3:
			at = camera.get_screen_center_position()
	animations_shown.append({"target": ch.event_id if ch is MVEvent else 0, "anim": anim_id, "frame": Engine.get_physics_frames()})
	var anim := MVAnimation.play(self, anim_id, at, false, TRANSFER_ANIM_RATE if FAST_TRANSFER and anim_id == TRANSFER_ANIM else 4)
	if anim:
		anim.z_index = 50
		anim.target = ch    # Sprite_Animation._target 是这个角色：flashScope 1 闪光、3 隐藏作用在它身上
	return anim


## 测试用：非空时代替真的切到标题（只记「回标题」被调用，不加载 entry 场景）
static var return_to_title_hook := Callable()

func return_to_title() -> void:
	if return_to_title_hook.is_valid():
		return_to_title_hook.call()
		return
	XState._become_current(null)
	get_tree().change_scene_to_file.call_deferred("res://modes/xiyou/entry.tscn")


## $.toaster 提示（AXY_Toast 样式，见 XToast）
func toast(text: String) -> void:
	if XCasinoBatch.drawing:  # 批量抽奖每抽静音 $.toaster（installCasinoBatchRuntime）
		return
	toasts.append(XToast.plain(text))
	XToast.show_text(text, _menu_open)


## 原版的 prompt(提示, 默认)：输入一行文字，取消返回空。自动测试时取 auto_answers 里排在最前的字符串。
## 优化 O-010：原版是 NW.js 浏览器自带的输入框（与游戏画面风格无关），这里默认用 MV 窗口皮肤的 XTextPrompt；
## NATIVE_PROMPT 设 true 改用系统输入框（DisplayServer.dialog_input_text，最接近原版的浏览器对话框）。
const NATIVE_PROMPT := false

func input_text(prompt: String, default := "") -> String:
	if XMessageBox.auto:
		if not XMessageBox.auto_answers.is_empty() and XMessageBox.auto_answers[0] is String:
			return str(XMessageBox.auto_answers.pop_front())
		return default
	if NATIVE_PROMPT and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_INPUT):
		var box := [null]
		DisplayServer.dialog_input_text("", prompt, default, func(t: String): box[0] = t)
		while box[0] == null:
			await get_tree().process_frame
		return str(box[0])
	var dlg := XTextPrompt.new()
	dlg.setup(prompt, default)
	_add_scene_page(dlg)
	var text: String = await dlg.closed
	dlg.queue_free()
	return text


## MOG_TreasurePopup：在 ID 为 event_id 的事件处浮出「图标 名字 x 数量」。事件按 ID 在当前地图上找（场所移动后旧事件的
## 后续指令也照此找新地图上同 ID 的事件，与原版相同）；该事件未放到地图上时用地图数据里的初始格子。
func treasure_popup(rec: Dictionary, amount: int, event_id: int) -> void:
	_pending_popups.append([rec, amount, event_id])


func _flush_popups() -> void:
	var list := _pending_popups
	_pending_popups = []
	for i in range(list.size()):
		var at = _event_screen_pos(int(list[i][2]))
		if at == null:
			continue
		var pop := XTreasurePopup.new()
		pop.z_index = 60
		pop.setup(list[i][0], int(list[i][1]), at, i, list.size())
		add_child(pop)
		popups.append(pop.text())


## Game_CharacterBase.screenX/screenY 的世界坐标：格子中心、脚下减行走图偏移 6（物件不减）
func _event_screen_pos(id: int):
	for e in events:
		if e.event_id == id:
			return e.position - Vector2(0, 0.0 if e.is_object() else 6.0)
	for ev in map_data.get("events", []):
		if ev is Dictionary and int(ev.id) == id:
			return Vector2((float(ev.x) + 0.5) * TS, (float(ev.y) + 1.0) * TS - 6.0)
	return null


## 切后台（XPlatform.pause_hook）：能存就存一份自动存档
func _on_app_pause(now_msec: int) -> void:
	XAutoSave.on_pause(self, now_msec)


## DataManager.saveGame(固定存档位)
func save_game(slot: int) -> bool:
	return slot > 0 and XSave.save(slot)


## 把事件打开的独立页面挂到 ui 上并记下（见 _scene_pages）。
func _add_scene_page(page: Node) -> void:
	ui.add_child(page)
	_scene_pages.append(page)
	# 玩家反馈 v0.01.09：Esc／手柄 B／触屏「取消」关掉商店等页面的同一帧，地图 _process 还看得到「取消刚按下」，
	# 事件当帧收尾放开 busy 就立刻又开菜单。同关菜单：关页面那帧记下，本帧不开（XKeyMap.menu_call_blocked）。
	# 原版 popScene 回 Scene_Map 至少隔一帧，Input.isTriggered 已过，不会再开。
	if page.has_signal("closed"):
		page.connect("closed", func(_a = null, _b = null): _menu_closed_frame = Engine.get_process_frames(), CONNECT_ONE_SHOT)


## 有没有事件打开的独立页面还开着（关掉、已排队释放的不算）。
func scene_page_open() -> bool:
	_scene_pages = _scene_pages.filter(func(p): return is_instance_valid(p) and p.is_inside_tree() and not p.is_queued_for_deletion())
	return not _scene_pages.is_empty()


func open_shop(goods: Array, purchase_only: bool) -> void:
	# T1011：先按原货单判「纯宝珠商店」（prepare_policy 内 XTianqiOrbs.shop_goods 会滤空旧宝珠）
	var orb_only := XItemMarks.shop_orb_only(goods)
	# KMS_ShopInventory 在 Scene_Shop.prepare 补货并取走 apply 的库存组（先于宝珠商店的 start 关店）
	goods = XShopStock.prepare_policy(goods)   # v0.41 外层：被动书加价、库存外观（见 XShopStock.policy）
	var stock_group := XShopStock.open(XState.current)
	# 宝珠运行时：只卖宝珠的商店（如二十一层神秘使者、深渊 758/759 分支）一打开就提示并关闭（Scene_Shop.start → popScene）
	if orb_only or XItemMarks.shop_orb_only(goods):
		toast(XItemMarks.ORB_SHOP_TEXT)
		XShopStock.close_policy()
		return
	var shop := XShop.new()
	shop.setup(goods, purchase_only, stock_group)
	_add_scene_page(shop)
	await shop.closed
	shop.queue_free()
	XShopStock.close_policy()

## 全灭（301 战败不可败、353 游戏结束）。O-244（Kyo 2026-11-08 定）：默认同原版——游戏结束画面（Scene_Gameover：
## 停 BGM／BGS、放 gameoverMe、「菜」字图）→ 点一下回标题，读档恢复（副本开关、变量跟着存档回去，不会留脏状态）。
## 回退：GAME_OVER_TO_LOBBY = true 回到 10-12 起的旧做法（弹「全军覆没……将在方桌大厅复活。」、回满、传回大厅 Map004，副本状态不清）。
static var GAME_OVER_TO_LOBBY := false
## 游戏结束画面起到回标题为止锁住 busy（O-244 补：解释器 await game_over 后收尾 _set_busy(false) 不能把地图放开）
var _game_over_locked := false

func game_over() -> void:
	# 证道全灭即删档（T627，XTianqiZhengdaoWipe）：不可败战斗在判输那一刻（XBattleScene）已经删过，这里取结果；没删过的（可败战斗里 353）
	# 任何 await 之前现在删。再出说明、结束画面、回标题；证道档不走 GAME_OVER_TO_LOBBY（档都删了，不能回大厅接着玩）。别的档什么都不做
	var zd := XTianqiZhengdaoWipe.take_result(XState.current)
	if bool(zd.get("applies", false)):
		_set_busy(true)
		_game_over_locked = true
		await message.show_text("", 0, XTianqiZhengdaoWipe.notice_lines(zd))
	elif GAME_OVER_TO_LOBBY:
		_game_over_locked = false
		await message.show_text("", 0, ["全军覆没……将在方桌大厅复活。"])
		for a in XState.current.members():
			a.recover_all()
		await transfer(4, 14, 23, 8)
		return
	_set_busy(true)
	_game_over_locked = true
	bgm.stop()
	bgs.stop()
	_bgm_name = ""
	_stage4_bgm_replaced = false
	play_me(XDB.system().get("gameoverMe", {}))
	var screen := XGameOverScreen.new()
	screen.battle_shot = last_battle_shot
	screen.summary = XSkin2C.gameover_summary(XState.current, last_battle_troop)
	last_battle_shot = null
	ui.add_child(screen)
	await screen.finished
	me.stop()
	return_to_title()

## 事件「打开存档画面」352：SceneManager.push(Scene_Save)（YEP 存档页，存档模式），关闭后回到地图
func open_save() -> void:
	hud.visible = false
	var page := XSaveScene.new()
	page.mode = "save"
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 公共事件 431「成就」：SceneManager.push(Scene_AchievementBook)，关闭后回到地图（事件接着往下执行）
func open_achievements() -> void:
	hud.visible = false
	var page := XAchievementScene.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 公共事件 3「人物图鉴」：SceneManager.push(Scene_ActorBook)，关闭后回到地图
func open_actor_book() -> void:
	hud.visible = false
	var page := XActorBook.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 公共事件 2「怪物图鉴」：插件指令 EnemyBook open（SceneManager.push(Scene_EnemyBook)），关闭后回到地图
func open_enemy_book() -> void:
	hud.visible = false
	var page := XEnemyBookPage.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 仓库（PHWarehouse show <名字> → Scene_Warehouse）：仓库管理员「装备道具仓库」，关闭后回到地图
func open_warehouse() -> void:
	hud.visible = false
	var page := XWarehouseScene.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 角色仓库（SceneManager.push(Star_Scene_ActorWarehouse)）：仓库管理员「角色仓库」，关闭后回到地图；
## 存取时原版 $gamePlayer.refresh／$gameMap.requestRefresh，所以回地图后刷新队首行走图与事件页
func open_actor_warehouse() -> void:
	hud.visible = false
	var page := XActorWarehouseScene.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true
	refresh_events()


## 星级仓库（SceneManager.push(Scene_StarSaveWarehouse／Scene_StarWarehouse)）：通用仓库管理员「存放」「取出」，关闭后回到地图
func open_star_warehouse(save_mode: bool) -> void:
	hud.visible = false
	var page := XStarWarehouseScene.new()
	page.save_mode = save_mode
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 更衣（SceneManager.push(Scene_ChangeClothes)）：衣橱管理员「查看衣橱」，关闭后回到地图；
## 替换／还原形象改的是玩家行走图（原版 characterName 每帧现取），回地图后刷新队首行走图
func open_change_clothes() -> void:
	hud.visible = false
	var page := XChangeClothesScene.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true
	refresh_party_sprites()


## 屏蔽掉落（SiShiTan-PingBi「pingbizhuangbei」→ SceneManager.push(Scene_PingbiMenu)）：公共事件 486、P 键，关闭回到地图
func open_pingbi() -> void:
	hud.visible = false
	var page := XPingbiScene.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 角色进阶（SceneManager.push(Scene_ActorAdvanced)）：奉神老妪「进阶」，关闭后回到地图
func open_actor_advanced() -> void:
	hud.visible = false
	var page := XActorAdvancedScene.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 技能遗忘（Star.RunForgetSkill，遗忘河之水 → 公共事件 83）：物品选中的角色，关闭后回到地图；没有选中角色时原版读 null 出错，不打开
func open_forget_skill(actor_id: int) -> void:
	if actor_id <= 0 or XDB.rec("Actors", actor_id).is_empty():
		return
	hud.visible = false
	var page := XForgetSkillScene.new().setup(XState.current.actor(actor_id))
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 装备镶嵌图鉴（SceneManager.push(Scene_EquipInlayBook)）：魂灯商人「查看图鉴」，关闭后回到地图
func open_inlay_book() -> void:
	hud.visible = false
	var page := XInlayBook.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 宝珠坊（CodexOrbs.open()，T1011）：世界之眼／21 层神秘使者直接打开现成宝珠坊，关闭后回到地图
func open_orb_shop() -> void:
	hud.visible = false
	var page := XOrbShop.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 深渊／不朽商人：CodexAbyssMerchant.openCurrent → SceneManager.push(Scene_Merchant29)，关闭后回到地图（事件等它关掉，见 XAbyssMerchant）
func open_merchant29() -> void:
	hud.visible = false
	var page := XMerchant29Page.new()
	ui.add_child(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 公共事件 9011「天衣铺」：CodexYunshang.openCrafting() → SceneManager.push(Scene_Yunshang)，关闭后回到地图
func open_yunshang_shop() -> void:
	hud.visible = false
	var page := XYunshangShop.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 公共事件 9014「屠苏器谱」：CodexTusu.openForge() → B.openMenu → Scene_CodexBindMenu（XTusuForge），关闭后回到地图
func open_tusu_forge() -> void:
	hud.visible = false
	var page := XTusuForge.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 公共事件 9015「璇的星谱」：CodexXuan.openStarchart() → B.openMenu → Scene_CodexBindMenu（XXuanChartPage），关闭后回到地图
func open_xuan_chart() -> void:
	hud.visible = false
	var page := XXuanChartPage.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 公共事件 169「宠物」：SceneManager.push(Scene_PetSystem)，关闭后回到地图
func open_pets() -> void:
	hud.visible = false
	var page := XPetScene.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 修炼（SceneManager.push(Scene_ActorAttributePlusPoints)）：魔塔教师、二十六层小萝莉等，关闭后回到地图
func open_training() -> void:
	hud.visible = false
	var page := XTrainingScene.new()
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true


## 种族祝福（CodexRaces.openMenu → Scene_CodexBindMenu）：种族向导与进阶石公共事件，关闭后回到地图
func open_race_menu(rank := 0) -> void:
	hud.visible = false
	var page := XRaceMenu.new()
	page.rank = rank
	_add_scene_page(page)
	await page.closed
	page.queue_free()
	hud.visible = true
	relocate_race_guide()


## R.relocateGuide（installNativeRaceRuntime）：大厅种族向导（EV22，备注 <CodexRaceGuide>）开局站在入塔门口，
## 选过族后挪到赌场 EV47 右边一格、面朝下，把门口让出来。进大厅（Game_Map.setup）与选族后各摆一次。
func relocate_race_guide() -> void:
	if map_id != 4:
		return
	var guide: MVEvent = null
	var gambler: Dictionary = {}
	for e in events:
		if e.event_id == 22 and str(e.data.get("note", "")) == "<CodexRaceGuide>":
			guide = e
	for ev in map_data.events:
		if ev is Dictionary and int(ev.id) == 47:
			gambler = ev
	if guide == null or gambler.is_empty():
		return
	var to := Vector2i(int(gambler.x) + 1, int(gambler.y)) if XRace.guide_chosen(XState.current) else Vector2i(int(guide.data.x), int(guide.data.y))
	if guide.grid != to:
		guide.locate(to.x, to.y)
		guide.set_direction(2)


## 菜单或事件页面（_add_scene_page）关掉的那一帧：本帧地图不开菜单（XKeyMap.menu_call_blocked）
var _menu_closed_frame := -1


## 触屏战斗「信息」键（XTouchControls.BATTLE_INFO_BUTTON）：只在战斗中显示。
func touch_info_visible() -> bool:
	return _in_battle


## 触屏存档键（XTouchControls.SAVE_MAP_MENU_ONLY）：照原版只在地图与主菜单（Scene_Map／Scene_Menu）显示；战斗中、菜单进了子页面不显示。
func touch_save_visible() -> bool:
	if _in_battle:
		return false
	if SCENE_PAGE_HIDES_SAVE and scene_page_open():
		return false
	if _menu_open:
		for c in ui.get_children():
			if c is XMenu:
				return (c as XMenu).is_top_level()
	return true


func open_menu(resume_items: Dictionary = {}) -> void:
	# 挂机中不能呼叫菜单（Scene_Map.isMenuCalled）
	if busy or _menu_open or XHangUp.is_active(XState.current):
		return
	XAutoSave.checkpoint(self, "menu")  # 进主菜单的安全检查点（O-221·自动存档检查点）
	_menu_open = true
	_sync_player_input()
	_update_wide()  # 新界面 4A：菜单（及其旧子页）按 1280 排，地图先收回铺满（主菜单自己再按需铺满）
	var owner := XState.current
	XSound.system(1)  # Scene_Map.callMenu：SoundManager.playOk
	# Scene_Map.terminate：snapForBackground／snapForHangUp（含地图 HUD），挂机设置页的背景与范围图
	var shot := await _snapshot()
	hud.visible = false
	var menu := XMenu.new()
	menu.event_state = owner
	menu.map_shot = shot
	menu.player_tile = player_screen_tile()
	ui.add_child(menu)
	if not resume_items.is_empty():
		XItemScene.restore_return(menu,resume_items)
	await menu.closed
	var zhenqi := menu.zhenqi_requested
	menu.queue_free()
	if _release_touch_controls():
		await get_tree().process_frame
	_menu_open = false
	_sync_player_input()
	_update_wide.call_deferred()
	_menu_closed_frame = Engine.get_process_frames()  # 同一次 Esc 关菜单后本帧不再开（XKeyMap.menu_call_blocked）
	XItemMarks.deploy_start(XState.current)  # 回地图＝Scene_Map.start
	XStarburstBooks.map_start(XState.current)  # 星爆三本被动书 Scene_Map.start 包装：老存档补发
	hud.visible = true
	_reset_transfer_button()
	await run_reserved_common_event(owner)
	if zhenqi:
		await run_zhenqi_retreat()
	# 整队/换人后队首与跟随的行走图
	refresh_party_sprites()


func backup_game() -> void:
	if _menu_open or (SAFE_HUD_ACTIONS and busy) or Time.get_ticks_msec() < _backup_until:
		return
	if player and player.is_moving():
		return
	busy = true
	busy_changed.emit(true)
	if XTianqiZhengdaoWipe.backup_blocked(XState.current):  # T627：证道局只许存回绑定格，不能备份到别的格
		XSound.system(3)
		await message.show_text("", 0, [XTianqiZhengdaoWipe.one_slot_text(XState.current)])
		busy = false
		busy_changed.emit(false)
		return
	var slot := XSave.backup()
	if slot > 0:
		_backup_until = Time.get_ticks_msec() + 2000
		XSound.system(5)
		await message.show_text("", 0, ["✅ 备份完成", "存入【%d】号存档" % slot])
	else:
		if slot < 0:
			XSound.system(3)  # 原版备份已满时不放音效；写入失败是 O-011 新增的提示
		await message.show_text("", 0, ["⚠️ 备份已满，请清理旧存档" if slot == 0 else "备份失败，请重试。"])
	busy = false
	busy_changed.emit(false)


# ---- 挂机（XdRs_HangUp，数据与规则见 XHangUp）----
## G 键与快捷界面按钮（XdRsData.hangUp.set）；菜单与传送页不是挂机场景，不响应
func toggle_hang_up() -> void:
	var s := XState.current
	if s == null or _menu_open or transfer_page != null:
		return
	if XHangUp.is_active(s):
		XHangUp.stop(s)
		return
	if XHangUp.KEY_ENABLES and not XHangUp.enabled(s):
		# 挂机被禁用：照 L 键的公共事件开启（或在副本里提示），不直接开始（O-373，见 XHangUp.KEY_ENABLES）
		var ce := XMapHotkeys.event_of(KEY_L)
		if ce > 0 and hotkeys_open():
			s.reserve_common_event(ce)
		return
	if _vehicle_menu_locked():
		XSound.system(3)
		return
	var has_enemy: bool = not (map_data.get("encounterList", []) as Array).is_empty()
	var pre := XHangUpHeartsteel.preflight_start(s, map_data, lower.region(player.grid.x, player.grid.y)) if has_enemy else {"ok": true, "error": "", "warn": ""}
	if not bool(pre.ok):
		XSound.system(3)
		if str(pre.error) != "" and not busy:
			_set_busy(true)
			await message.show_text("", 0, [str(pre.error)], 0, 1)
			_set_busy(false)
		return
	var tip := XHangUp.ready_start(s, has_enemy, player.grid)
	if tip != "" and not busy:
		_set_busy(true)
		await message.show_text("", 0, [tip], 0, 1)
		_set_busy(false)
	elif str(pre.warn) != "" and XHangUp.is_active(s):
		XToast.show_text(str(pre.warn))


## YEP_ButtonCommonEvents（见 XMapHotkeys）：地图页面、没有事件和文字时按键预约公共事件；走动、挂机、载具都不挡
func hotkeys_open() -> bool:
	return XState.current != null and player != null and not busy and not _menu_open and transfer_page == null and can_start_local_events()


func _update_hotkeys() -> void:
	var id := _hotkeys.step(Input.is_physical_key_pressed)
	if id > 0 and hotkeys_open():
		XState.current.reserve_common_event(id)


func _unhandled_input(event: InputEvent) -> void:
	# Scene_Map.isMenuCalled：TouchInput.isCancelled（右键、两指点按）也呼出菜单。回退开关 XKeyMap.MV_MAP_RIGHT_MENU
	if XKeyMap.MV_MAP_RIGHT_MENU and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if not busy and not XMessageBox.consumed_input_this_frame() and not XKeyMap.menu_call_blocked(_menu_closed_frame, Engine.get_process_frames()):
			XKeyMap.handled(self)
			open_menu()
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_G:
		toggle_hang_up()
		XKeyMap.handled(self)


## Game_Player.updateHangUp：有遇敌表时在范围内随机走、出范围往回走；没有遇敌表时回原点
func _hang_up_step() -> Array:
	var s := XState.current
	if (SAFE_HANG_UP and busy) or _menu_open or transfer_page != null:
		return []
	player.move_speed = player.walk_speed()
	# 回原点照 moveTowardPosition 的 deltaXFrom：循环地图上朝较近的一边走
	var back_to: Vector2i = player.grid + lower.delta(s.hang_up_origin, player.grid)
	if map_data.get("encounterList", []).is_empty():
		return XHangUp.toward(player.grid, back_to)
	return XHangUp.next_dirs(s, player.grid, back_to)


## 挂机计时（地图与战斗场景每帧）；满存档间隔后回到地图时存到开局固定存档位
func _hang_up_physics() -> void:
	var s := XState.current
	if s == null or _menu_open or transfer_page != null:
		return
	XHangUp.tick(s)
	if s.hang_up_save_pending and not _in_battle and not (SAFE_HANG_UP and busy):
		s.hang_up_save_pending = false
		var slot := int(s.flags.get("SaveGameId", 0))
		if slot > 0 and XSave.save(slot):
			XSound.system(5)
			_set_busy(true)
			await message.show_text("", 0, [str(XHangUp.params().get("saveWord", ""))], 0, 1)
			_set_busy(false)


## 换场景（场所移动、菜单/战斗返回）后重新按变量 21 决定是否有地图传送按钮
func _reset_transfer_button() -> void:
	_transfer_shown = XState.current != null and XState.current.variable(21) == 0
	if map_hud:
		map_hud.transfer_button.visible = _transfer_shown


## Sprite_MapTransferButton → Scene_MapTransfer：截图（不含地图名）作背景；确认传送后从黑场淡入新地图（Laser1 已在页内播放）。
func open_transfer() -> void:
	if _menu_open or (SAFE_TRANSFER_BUTTON and busy) or _vehicle_menu_locked():
		return
	XSound.system(1)
	_set_busy(true)
	var shot := await _snapshot()
	hud.visible = false
	var page := XMapTransferScene.new()
	page.background = shot
	_add_scene_page(page)
	transfer_page = page
	var target: Dictionary = await page.closed
	page.queue_free()
	transfer_page = null
	hud.visible = true
	if not target.is_empty():
		fader.modulate.a = 1.0
		await load_map(int(target.map), int(target.x), int(target.y), 8)
		await transfer_fade(false)
	else:
		_reset_transfer_button()
	_set_busy(false)
	refresh_events()


## TCLH_levelUP_button：枫叶只预约公共事件 10（带副本限制），不能直接绕过事件传送。
## 原版在事件或移动中点击也会预约，等当前事件结束后执行。
func return_to_hub() -> void:
	if _menu_open:
		return
	play_se({"name": "Coin"})
	var owner := XState.current
	owner.reserve_common_event(10)
	await run_reserved_common_event(owner)


## 开战时交给 XBattleScene 的地图数据：283 改过战斗背景就当作「地图指定」这两张（Spriteset_Battle.battleback1Name 先看 $gameMap）
func battle_map() -> Dictionary:
	if battleback_override.is_empty():
		return map_data
	var bmap := map_data.duplicate()
	bmap.specifyBattleback = true
	bmap.battleback1Name = battleback_override[0]
	bmap.battleback2Name = battleback_override[1]
	return bmap


## 283 更改战斗背景：之后在本图开的战斗用这两张图（三十一层可选首领、Map055 引路人前的公共事件 1387）
func change_battleback(name1: String, name2: String) -> void:
	XState.current.battleback = [name1, name2]
