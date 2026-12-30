class_name XBattleScene
extends Control
## 侧视战斗画面，照原版界面（用户 2026-10-12 要求「界面风格用原版界面风格」）：
## - 布局按 Olivia_SideBattleUI：我方站位 x = 宽/2+128+序号×64、y = 高-235-(5-序号-1)×48；
##   右侧每人一条状态（缩放 0.6：名字、HP/MP/TP 量条、左侧状态图标，轮到谁谁左移 48）；
##   指令窗（宽 220、缩放 0.8）出现在行动角色身旁，技能/物品列表（宽 450）在其右下；
##   选中技能/物品时在列表左侧显示 HelpExtend 说明卡（XHelpCard；原版没有顶部说明栏）。
## - 敌人在敌群编辑器坐标（原版 1280×720 原样使用），1 倍大小；神话偏色、画面上也是 1 倍（ELITE_SCALE，见下）；
##   YEP_X_VisualHpGauge：敌人脚下 12px 粗血条（受伤或选目标时显示，带数值）。
## - 伤害数字照 LGP_BetterDamagePopup 文字弹出（XDamagePopup）。
## - Olivia_BattleSysOTB：行动顺序回合制，轮到谁谁当场选指令；画面下方是行动顺序条（XOTBBar），
##   指令窗里有「逃跑」，没有队伍指令窗，取消不能回到上一人。
## 规则在 XBattleLogic；结束时发出 finished(0 胜利 / 1 逃跑 / 2 战败)。

signal finished(result: int)
## 逃跑成功、消息窗出来之前发（ESCAPE_MAP_AUDIO_EARLY）：地图收掉战斗曲、换回地图曲
signal escape_audio
signal _picked(value)

const BOX := Vector2(1280, 720)           # 原版画面尺寸（坐标基准）
## 神话敌人画面倍数。EliteEnemyPlugins（EliteEnemySize=true）在 updateBitmap→updateScale 里设 1.8 倍，但同一帧稍后
## YEP_X_AnimatedSVEnemies 的 Sprite_Enemy.update 末尾无条件调 updateBreathing，把 scale 改回 spriteScaleX()＋呼吸量
## （本源敌人没有 <Sprite Scale> 备注，即 1），画到屏幕上的神话敌人仍是 1 倍。重制原先照 updateScale 画 1.8 倍，
## 玩家反馈 v0.01「怪物太大了」。回退：ELITE_SCALE = 1.8。
static var ELITE_SCALE := 1.0
const STATUS_SCALE := 0.6
const STATUS_W := 200.0
const STATUS_MOVE := 48.0
const CMD_W := 220.0
const CMD_SCALE := 0.8
const CMD_FADE_FRAMES := 16.0       # Olivia_SideBattleUI updateFadeOut：每帧 −16，255 → 0
const LIST_W := 450.0
const LIST_MAX := 16
const ENEMY_GAUGE_W := 180.0
const OTB_POS := Vector2(58, 618)
const LOG_Y := 92.0                # OTB Log Window Y
const STATES_MAX := 4
const TIANQI_METER_POS := Vector2(272, 66)   # 天启篇本线计量条左上（自动／变速按钮 (272,12) 高 46 之下）
## Codex_MiraRavenMultiFrame：旧式侧视角色（ID < 167）战斗中身体缩放 0.75、最近邻
const ACTOR_SCALE := 0.75

var logic := XBattleLogic.new()
var map_data: Dictionary
## 地图快照（MV Scene_Map.snapForBattleBackground；YEP_MainMenuManager 关闭模糊）
var snapshot: Texture2D
var troop_id := 0
var can_lose := false
var sprites := {}                 # XBattler -> XBattlerSprite
var gauges := {}                  # XEnemy -> {box, timer}
var status_rows := {}             # XActor -> XSideStatus
var party_fold: XPartyFold        # T196 新界面队伍栏展开／收起（旧界面 null）
var turn_marker: XTurnMarker      # T196 新界面当前行动角色头顶的立体标记（旧界面 null）
var field: Node2D
var fx: Node2D
## 渡鸦特效层（XRavenFx，战场里），第一次放时才建
var raven_fx: XRavenFx
var _raven_action_serial := 0
var _raven_cast_key := []
## 这次行动里同技能的命中记录（施放特效画一组用）
var _raven_hits: Array = []
var combo: XComboCounter
var record: XDamageRecord
var ui: Control
## 战斗中的消息窗（BattleManager 的逃跑信息等走 $gameMessage，Scene_Battle 的 Window_Message）
var message: XMessageBox
var help_card: XHelpCard
var boss_panel: XBossStatusPanel
var boss_hp: XBossHpBar
var alien_detail: XRiftAlienStatusUI.DetailCard  # T781：悬停／点按展开的异化完整说明浮卡
var _alien_hover_enemy = null
var log_canvas: XMVCanvas
var _log_lines: Array = []        # [{text, simple}]
var otb: XOTBBar
## 正在等玩家选指令（_command 里 await _command_for 期间）；状态详情只在这时能打开
var inputting := false
var status_panel: XPartyStatusPanel
var cmd_win: XBattleList
var list_win: XBattleList
## 异化百相切换仿形的选择窗（开着时）
var mimic_win: XAlienMimicWindow
var tianqi_meter: XTianqiMeter
var seal_dial: XSkinSealDial
var rule_strip: XSkinRuleStrip  # T386：天启篇战中「本场规则」条（不建为 null）
var tianqi_weak_badges: XTianqiWeakBadges  # 天启篇弱者专属词条的头顶角标（T230）
var tianqi_sear_bar: XTianqiSearBar
## 云裳的选择窗（赠行选人、裁身、七曜元素、收针选人、换锦选状态）
var yun_win: XYunChoicesWindow
## 谷雨赠春／还春选择窗（开着时）
var transfer_win: XGuyuTransferWindow
## 自动／变速两个按钮的容器（O-006 重制新增）。不放 ui：放在画面层与 screen_fx 之间，事件淡出（221）的黑幕盖住它，
## 跟原版画面上的东西一样（ui-zorder1）；不随镜头，胜利时同窗口一起藏。
var low_ui: Control
var auto_btn: Button
var speed_btn: Button
var bgm: AudioStreamPlayer
var se: AudioStreamPlayer
## 战斗 ME（BattleManager.playVictoryMe／playDefeatMe → AudioManager.playMe）。战斗结束时还没放完的由地图接过去接着放
## （原版 ME 不随场景切换停，见 XMapScene.take_battle_me）
var me: AudioStreamPlayer
## ME 放完（AudioManager.stopMe）要不要把 bgm 接着放／从头放、0.5 秒淡入。全灭时原版 stopBgm（不可败）或换回地图曲（可败，
## 由地图接），战斗曲都不再响，所以是 false
var _bgm_after_me := false
var _target_mode := ""            # "enemy" / "ally" / ""
var _target_pool: Array = []
var _target_skill: Dictionary = {}
var _hover = null
## O-112：这次选目标要一起亮的整组（全体／随机范围）；空＝只亮光标那只（原版）
var _target_group: Array = []
## 妖族群攻手选猎物：光标那只标成猎物
var _target_prey := false
var _active: XActor = null
var _origin := Vector2.ZERO       # 原版坐标 → 画面坐标的偏移
var _camera := {}                 # 胜利镜头（见 _victory）
## YEP_X_ActSeqPack3 战斗镜头（行动序列的 CAMERA/ZOOM）；_cam_base 是各画面层的原始位置
var camera := XBattleCamera.new()
var _cam_base := {}
var _cam_applied := false
## 正在演出的行动序列（它自己逐帧推进镜头）
var seq_player: XSequencePlayer
## T225 逐段结算：正在演的这次行动（XBattleStream）；演到哪段才结算哪段
var _stream: XBattleStream = null
## T225：结算没跑完时倒下动画先演完的敌人（掉落要等行动结束 resolve_collapses 才定），行动结束再弹掉落
var _stream_collapsed: Array = []
## 开战转场（XBattleTransition，battlefx1）：地图在转场开着时设 fade_in，开战 24 帧黑幕淡入；
## prestarted_bgm 是地图在遇敌演出第 30 帧放起的战斗 BGM（节点归地图，战斗结束由地图收掉）
var fade_in := false
var prestarted_bgm: AudioStreamPlayer = null
var _fade: XSceneFade
## 事件指令 221／222 淡出淡入、224 闪烁画面的画面层（XBattleScreen，rules-gaps11）
var screen_fx: XBattleScreen
## 自动测试用：强制自动战斗，胜利界面自动关闭。
static var force_auto := false
## O-383：设置「进战斗默认自动」开着时，每场战斗开局自动按钮就是开（玩家反馈：想让自动一直开着，不用每场点）。
## 设置默认关＝照原来开局为关；回退＝设 false（设置页不列这一项，开局恒为关）。挂机另走 XHangUp，不受影响。
static var AUTO_DEFAULT := true
## 怪物图鉴（AB_EnemyBook ResisterTiming 2）本场出现过的敌人 ID：战斗结束时登记
var book_appeared: Array = []
## 战斗内「怪物信息」（AB_EnemyBook，Shift 打开；见 _open_battle_book）
var book_page: XEnemyBookPage


func setup(troop: int, escape: bool, lose: bool, map: Dictionary, background: Texture2D = null, random_encounter := false, heartsteel_hangup := false) -> void:
	troop_id = troop
	snapshot = background
	can_lose = lose
	map_data = map
	logic.can_escape = escape
	logic.yield_forced = true  # 敌群事件里的强制行动一次一帧（XBattleLogic.FORCE_YIELD，T574）
	XBattlePerf.begin(troop, true)  # T785：开战耗时记录（地图开战已开就接着记）
	XBattlePerf.mark("setup")
	logic.setup(troop, XState.current)
	XBattlePerf.mark("logic_setup")
	logic.heartsteel_hangup = heartsteel_hangup
	if heartsteel_hangup:
		XHangUpHeartsteel.init_battle(logic)
	if random_encounter:
		logic.roll_encounter()  # Game_Player.executeEncounter：BattleManager.setup 之后 onEncounter 掷先制／偷袭
	XPetCapture.roll_battle(logic)  # Star_PetSystem 的 Scene_Battle.start 包装：掷可捕捉（名字加「宝宝」）
	logic.auto = force_auto or start_auto()
	book_appeared = XEnemyBook.on_battle_start(XState.current, troop, map, logic.enemies)


## 开局自动按钮的状态（O-383）：开关开着且设置「进战斗默认自动」为 ON
static func start_auto() -> bool:
	return AUTO_DEFAULT and XConfig.flag("codexBattleAutoDefault")


func _ready() -> void:
	XBattlePerf.mark("ready")
	if XBattlePerf.active():
		tree_exiting.connect(XBattlePerf.finish)  # T785：收场写记录
	XSkinBattle.reset_help()  # T107：旧说明卡「详情」展开状态每场重置（开战、收场各清一次）
	tree_exiting.connect(XSkinBattle.reset_help)
	XDropFx.battle_begin()
	tree_exiting.connect(XDropFx.battle_end_cleanup)
	if logic != null and logic.state != null and XTianqi.active(logic.state):
		XSkinNoticeLane.clear_kind("enrage_warning")  # T821：开战清上场残留秒杀警示（西游档不碰）
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	if XSkin4A.wide_on():  # 新界面 4A：宽屏横向铺满（窗口比 16:9 宽才换，离开战斗自动还原）；原版坐标的东西照旧按 _origin 居中
		XSkinLayout.request_wide(self)
	var vs := get_viewport_rect().size
	_origin = Vector2((vs.x - BOX.x) / 2.0, (vs.y - BOX.y) / 2.0)
	_build_background()
	_build_gojo_domain()
	_build_sukuna_domain()
	var dim := XSkin4A.make_dim_layer(vs)  # 新界面 4A（C8）：背景压暗，盖在背景（含领域）上、角色和界面下；关着不加
	if dim != null:
		add_child(dim)
	_build_fukong_ult()
	field = Node2D.new()
	field.position = _origin
	add_child(field)
	fx = Node2D.new()
	fx.position = _origin
	add_child(fx)
	# MOG_ComboCounter：在战斗者与伤害数字之上、窗口之下
	combo = XComboCounter.new()
	combo.position = _origin
	add_child(combo)
	# $gameScreen 的闪烁与淡出淡入（Spriteset_Base 的 _flashSprite／_fadeSprite，rules-gaps11）：在战斗画面之上、伤害记录与窗口之下，不随镜头动
	screen_fx = XBattleScreen.new()
	add_child(screen_fx)
	_build_fukong_ult_cover()
	# 设置「战斗伤害记录」：开战时开着才建（Star_CombatDamageRecord），在战斗画面之上、窗口之下，不随胜利镜头缩放
	if XConfig.flag("CombatDamageRecordKey"):
		record = XDamageRecord.new()
		var members := logic.actors.size()
		record.setup(XState.current.battle_slots if XState.current else [], members)
		record.position += _origin
		record.members_source = func(): return logic.actors  # T267 新界面 2C 卡 B：谁占格（在场 ∪ 有伤害）、伤害统计让战斗窗口
		record.windows_source = record_window_rects
		add_child(record)
	_place_battlers()
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	_build_ui(vs)
	message = XMessageBox.new()
	message.position = _origin
	# 原版窗口层里 Window_Message 排在 Window_OTBDisplay 之后：消息窗底色压在行动顺序条上、头像盖住条的左端（八戒_45 截图对照）。
	# 行动顺序条是 z 8（要在敌人血条 z 5 之上），消息窗同 z、树序在后
	message.z_index = 8
	ui.add_child(message)
	camera.sprites = sprites
	for visual in get_children():
		if visual != ui and visual != low_ui and visual != record and visual != screen_fx and (visual is Control or visual is Node2D):
			_cam_base[visual] = visual.position
	se = AudioStreamPlayer.new()
	XAudio.bind(se, "SE")
	add_child(se)
	me = AudioStreamPlayer.new()
	XAudio.bind(me, "ME")
	add_child(me)
	me.finished.connect(_me_finished)
	if prestarted_bgm != null:
		bgm = prestarted_bgm   # 开战转场第 30 帧已由地图放起（Scene_Map.updateEncounterEffect → BattleManager.playBattleBgm），接着放
	else:
		bgm = new_bgm_player(battle_music())
		add_child(bgm)
		if bgm.stream != null:
			bgm.play()
	# Scene_Battle.start → startFadeIn(fadeSpeed)：黑幕盖在所有东西（含窗口）之上，淡入期间战斗流程等着（isBusy）
	if fade_in:
		_fade = XSceneFade.new()
		_fade.z_index = 100
		add_child(_fade)
		_fade.start_in(XBattleTransition.FADE_FRAMES)
	XBattlePerf.mark("ready_done")
	_main.call_deferred()


## BattleManager.playBattleBgm 放的 $gameSystem.battleBgm()（指令 132 深渊封印战斗前后换歌时用换的）
static func battle_music() -> Dictionary:
	var music: Dictionary = XDB.system().battleBgm
	if XState.current and not XState.current.battle_bgm.is_empty():
		music = XState.current.battle_bgm
	return music


## 战斗 BGM 播放器（还没进树、没开始放；stream 为空表示没有这首）
## 敌群事件 241 播放 BGM（原版 AudioManager.playBgm）：换掉当前战斗曲；空名＝停（同 MV 的 name 为空即 stopBgm）。
## 正在放的就是同名曲（AudioManager.isCurrentBgm 只比名字）时不重放，只更新参数（updateBgmParameters，审查 59 P3-1）
func _change_bgm(music) -> void:
	if not (music is Dictionary):
		return
	var name := str(music.get("name", ""))
	if bgm != null and name != "" and bgm.playing and str(bgm.get_meta("bgm_name", "")) == name:
		XAudio.stop_fade(bgm)
		bgm.volume_db = bgm_volume_db(music)
		return
	if bgm != null:
		XAudio.stop_fade(bgm)
		bgm.stop()
		if bgm != prestarted_bgm:
			bgm.queue_free()
	bgm = new_bgm_player(music)
	add_child(bgm)
	# AudioManager.playBgm：ME 在放（!this._meBuffer 不成立）只换上、不开始，ME 放完 stopMe 再放
	if bgm.stream != null:
		if me != null and me.playing:
			_bgm_after_me = true
		else:
			bgm.play()


## O-508 战斗曲播放器已释放守卫（开关 XAudio.STOP_FADE_GUARD）：bgm 引用的节点归地图（prestarted_bgm），地图收掉后
## 战斗场景收场（胜利）再碰它会报「previously freed」。开着：已释放就跳过；关了永远返回假，胜利分支逐字回到改动前（无条件操作 bgm）
func _bgm_released() -> bool:
	return XAudio.STOP_FADE_GUARD and not is_instance_valid(bgm)


## 战斗收场 replayBgmAndBgs 换回地图曲：战斗曲／胜利曲停掉（地图 start_battle 调）。ME 不在这里停，由地图接过去
func stop_bgm() -> void:
	_bgm_after_me = false
	if bgm != null and is_instance_valid(bgm):
		XAudio.stop_fade(bgm)
		bgm.stop()
		bgm.stream_paused = false


static func new_bgm_player(music: Dictionary) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	XAudio.bind(player, "BGM")
	var p := XDB.audio_path("bgm", str(music.get("name", "")))
	if p != "":
		player.stream = XAppearance.kept_load(p)
		player.volume_db = bgm_volume_db(music)
		player.set_meta("bgm_name", str(music.get("name", "")))
	return player


static func bgm_volume_db(music: Dictionary) -> float:
	return linear_to_db(float(music.get("volume", 90)) / 100.0)


## AudioManager.playMe：先停上一首 ME；有这首就把 BGM 停在原位置（_currentBgm.pos，这里用暂停）、放 ME。
## 放完由 _me_finished（stopMe）把 BGM 接上。没有这首（名字空或缺文件）什么都不动，BGM 照放
func play_me(audio) -> void:
	if me == null:
		return
	me.stop()
	var path := XDB.audio_path("me", str(audio.get("name", ""))) if audio is Dictionary else ""
	if path == "":
		return
	# 停掉的 BGM（stopBgm 清了 _bgmBuffer）ME 放完也不会响；在放的才记位置、放完接上
	_bgm_after_me = bgm != null and (bgm.playing or bgm.stream_paused)
	if _bgm_after_me:
		bgm.stream_paused = true
	me.stream = load(path)
	me.volume_db = linear_to_db(float(audio.get("volume", 90)) / 100.0)
	me.pitch_scale = float(audio.get("pitch", 100)) / 100.0
	me.play()


## AudioManager.stopMe（ME 播完的 stopListener）：BGM 没在放就从记下的位置接着放（暂停的接着放；ME 期间换上、还没开始的
## 从头放），_replayFadeTime 0.5 秒淡入
func _me_finished() -> void:
	if not _bgm_after_me or bgm == null or not is_instance_valid(bgm) or bgm.stream == null:
		return
	if bgm.stream_paused:
		bgm.stream_paused = false
	elif not bgm.playing:
		bgm.play()
	else:
		return
	XAudio.fade_in(bgm)


# ---- 布局 ----
## MV Spriteset_Battle：地图指定了战斗背景才用战斗背景图（YEP_ImprovedBattlebacks 缩放铺满）；
## 否则（世界图块以外）背景图为空，露出进入战斗前的地图快照。
func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.06, 0.07)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var names := ["", ""]
	if bool(map_data.get("specifyBattleback", false)):
		names = [str(map_data.get("battleback1Name", "")), str(map_data.get("battleback2Name", ""))]
	elif snapshot == null:
		# 没有快照（无画面测试）时用系统默认战斗背景
		names = [str(XDB.system().battleback1Name), str(XDB.system().battleback2Name)]
	if snapshot and names == ["", ""]:
		var t := TextureRect.new()
		t.texture = snapshot
		t.position = _origin
		t.size = BOX
		if XSkin4A.wide_on() and snapshot.get_width() > snapshot.get_height() * BOX.x / BOX.y + 1:
			# 新界面 4A：地图铺满时快照本来就是宽的（XMapScene._snapshot 保留宽度），照原尺寸居中铺开，两边不留黑
			var sw := roundf(BOX.y * snapshot.get_width() / float(snapshot.get_height()))
			t.position = Vector2(roundf((get_viewport_rect().size.x - sw) / 2.0), _origin.y)
			t.size = Vector2(sw, BOX.y)
		elif XSkin4A.wide_on() and get_viewport_rect().size.x > BOX.x + 1:
			# 快照只有 16:9（地图当时没铺满）：底下先垫一张放大铺满、压暗的同图，两侧是背景延展而不是黑边
			var ext := TextureRect.new()
			ext.name = "SnapshotExtend"
			ext.texture = snapshot
			ext.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			ext.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ext.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			ext.modulate = Color(0.55, 0.55, 0.55)
			add_child(ext)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(t)
		return
	for i in range(2):
		var p := XDB.img_path("battlebacks%d" % (i + 1), names[i]) if names[i] != "" else ""
		if p == "":
			continue
		var t := TextureRect.new()
		t.texture = XAppearance.kept_load(p)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(t)


## 天启篇五条悟的无量空处：领域开着时在战斗背景上铺一层领域背景（淡入淡出），XGojo.domain_shown 每帧问
var _gojo_domain: TextureRect = null


func _build_gojo_domain() -> void:
	if not ResourceLoader.exists(XGojo.DOMAIN_BG):
		return
	_gojo_domain = TextureRect.new()
	_gojo_domain.texture = load(XGojo.DOMAIN_BG)
	_gojo_domain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gojo_domain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gojo_domain.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_gojo_domain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gojo_domain.modulate.a = 0.0
	_gojo_domain.visible = false
	add_child(_gojo_domain)


func _tick_gojo_domain(delta: float) -> void:
	if _gojo_domain == null:
		return
	var target := 1.0 if XGojo.domain_shown(logic) else 0.0
	_gojo_domain.modulate.a = move_toward(_gojo_domain.modulate.a, target, delta * 2.0)
	_gojo_domain.visible = _gojo_domain.modulate.a > 0.0


## 宿傩伏魔御厨子（XSukunaFx）：展开动画放完起铺领域背景，我方宿傩都没有领域了就淡出
var _sukuna_domain: TextureRect = null
var _sukuna_domain_on := false


func _build_sukuna_domain() -> void:
	if not XSukunaFx.FX or not ResourceLoader.exists(XSukunaFx.SHRINE_BG):
		return
	_sukuna_domain = TextureRect.new()
	_sukuna_domain.texture = load(XSukunaFx.SHRINE_BG)
	_sukuna_domain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sukuna_domain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sukuna_domain.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_sukuna_domain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sukuna_domain.modulate.a = 0.0
	_sukuna_domain.visible = false
	add_child(_sukuna_domain)


func _tick_sukuna_domain(delta: float) -> void:
	if _sukuna_domain == null:
		return
	if _sukuna_domain_on and not XSukunaFx.domain_active(logic):
		_sukuna_domain_on = false
	var target := 1.0 if _sukuna_domain_on else 0.0
	_sukuna_domain.modulate.a = move_toward(_sukuna_domain.modulate.a, target, delta * 2.0)
	_sukuna_domain.visible = _sukuna_domain.modulate.a > 0.0


## 宿傩特效：伏魔御厨子展开（画面中央，放完铺领域背景）、神灶：开（敌群中间）。「显示技能动画」关着时只铺背景
func _sukuna_fx(kind: String) -> void:
	if XConfig.flag("CombatSkillAnimation"):
		var at := BOX / 2.0 - Vector2(0, 40)
		if kind == "flame":
			var foes := logic.enemies.filter(func(e): return sprites.has(e) and e.is_alive())
			if not foes.is_empty():
				at = Vector2.ZERO
				for e in foes:
					at += sprites[e].position - Vector2(0, sprites[e].height() / 2.0)
				at /= foes.size()
		var hold := XConfig.battle_speed()
		if XSukunaFx.play(fx, kind, at, hold) != null:
			await _wait_frames(XSukunaFx.wait_frames(hold))
	if kind == "shrine":
		_sukuna_domain_on = true


## 天启篇芙空／咩咩子四个大招的一次性全屏演出（T656 R1 双节点拆层）：
## _fukong_ult（特效舞台与战场压暗）在背景／领域／压暗层之上、field 之下；
## _fukong_ult_cover（封面停拍与封面压暗）在 screen_fx 之后、record 与 ui 之前；两者均入 _cam_base 跟镜头；西游档不挂载
var _fukong_ult: XTianqiFukongUltFx = null
var _fukong_ult_cover: Control = null


func _build_fukong_ult() -> void:
	_fukong_ult = XTianqiFukongUltFx.mount(self, logic, _origin)


func _build_fukong_ult_cover() -> void:
	_fukong_ult_cover = XTianqiFukongUltFx.mount_cover(self, _fukong_ult, logic)


func _stop_fukong_ult() -> void:
	if _fukong_ult != null and is_instance_valid(_fukong_ult):
		_fukong_ult.stop()
	if _fukong_ult_cover != null and is_instance_valid(_fukong_ult_cover):
		_fukong_ult_cover.visible = false


func _fukong_ult_fx(l: Dictionary, hits: Array = []) -> void:
	if _fukong_ult == null:
		return
	var frames := _fukong_ult.start_for_scene(self, l, hits)
	if frames <= 0:
		return
	var guard := frames + 4
	while guard > 0 and is_instance_valid(_fukong_ult) and _fukong_ult.is_playing():
		await get_tree().physics_frame
		guard -= 1
	_stop_fukong_ult()


## Codex_MiraRavenMultiFrame partyLayout：中线 x = 宽×0.64；1～4 人竖排一列（上 max(高+36, 高×0.32)、下 高×0.73，
## 1 人在 高×0.525）；5 人前后两列交错（x ∓ 50，上 max(高+36, 高×0.30)、下 高×0.75）。
## 角色图高按 72 计（旧式 64×64 侧视图缩放 0.75 后不超过 72）。
static func party_layout(n: int, sprite_h := 72.0, sprite_w := 72.0) -> Array:
	var pts := []
	var cx := roundf(BOX.x * 0.64)
	if n == 5:
		var dx := roundf(maxf(100.0, minf(BOX.x * 0.105, sprite_w + 24.0)) / 2.0)
		var top5 := maxf(sprite_h + 36.0, BOX.y * 0.30)
		var step5 := (BOX.y * 0.75 - top5) / 4.0
		for k in range(5):
			pts.append(Vector2(cx + (dx if k % 2 == 1 else -dx), roundf(top5 + k * step5)))
	else:
		var top := maxf(sprite_h + 36.0, BOX.y * 0.32)
		var step := (BOX.y * 0.73 - top) / (n - 1) if n > 1 else 0.0
		for j in range(n):
			pts.append(Vector2(cx, roundf(BOX.y * 0.525) if n == 1 else roundf(top + j * step)))
	return pts


func _place_battlers() -> void:
	var horsemen := XTianqiHorsemen.active(logic)  # T997 四骑士战：站位表写的就是画面坐标，不再撑开
	_enemy_fit = {} if horsemen else XBattleLayout.enemy_fit(logic.enemies.map(func(e): return enemy_src_home(e)))  # T126 敌群撑开（整场同一变换）
	for e in logic.enemies:
		_make_enemy_sprite(e)
		_make_enemy_gauge(e)
		_set_enemy_shown(e)
	if horsemen:
		_sort_sprites(logic.enemies.map(func(e): return sprites[e]))
	# 战斗站位（XPartyFormation，设置页「战斗站位」）：编队第 k 位站阵型第 k 个点；原版竖排＝party_layout
	var points := XPartyFormation.points(XPartyFormation.current(), logic.actors.size())
	points = XBattleLayout.actor_points(points, layout_solo())  # T126 站位撑开（XBattleLayout，回退 ENABLED＝false）
	var mine := []
	for i in range(logic.actors.size()):
		var a: XActor = logic.actors[i]
		var s := XBattlerSprite.new()
		field.add_child(s)
		s.layout_mul = XBattleLayout.actor_mul(layout_solo())
		s.fixed_scale = XBattleLayout.actor_size(layout_solo())  # T174 我方统一大小（回退 XBattleLayout.ACTOR_SIZE＝0）
		s.setup(a, ACTOR_SCALE * s.layout_mul)
		s.home = points[i]
		s.position = s.home + Vector2(300, 0)
		sprites[a] = s
		mine.append(s)
	_sort_sprites(mine)


## 我方精灵按脚底 y 排绘制次序（靠下的画在上面）：两排错开、菱形时编队次序与上下次序不一致；
## 原版竖排本来就是自上而下，排完不变。四骑士战的敌人也这样排（T997）。只在这些精灵已占的那几个子节点位置里互换。
func _sort_sprites(mine: Array) -> void:
	var slots := mine.map(func(s): return s.get_index())
	slots.sort()
	var by_y := mine.duplicate()
	by_y.sort_custom(func(a, b): return a.home.y < b.home.y if a.home.y != b.home.y else a.home.x > b.home.x)
	for k in range(by_y.size()):
		field.move_child(by_y[k], slots[k])



var _enemy_fit := {}


## T126：一名成员的敌群算首领战（首领站固定点、另放大，我方用首领战那套站位）
func layout_solo() -> bool:
	return logic.enemies.size() == 1


## 敌人原版脚底：敌群编辑器坐标；YEP_CoreEngine Reposition Battlers：侧视时 y 加 (画面高 − 624) / 2
func enemy_src_home(e: XEnemy) -> Vector2:
	return Vector2(float(e.get_meta("x")), float(e.get_meta("y")) + floorf((BOX.y - 624.0) / 2.0))


## YEP_X_VisualHpGauge：宽 max(180, 图宽)、高 12，底色 19、渐变 20→21，显示当前 HP 数值。
func _make_enemy_sprite(e: XEnemy) -> void:
	var s := XBattlerSprite.new()
	field.add_child(s)
	s.setup(e, ELITE_SCALE if e.elite else 1.0)
	var solo := layout_solo()
	if not (s.look != null and s.look.native_pixels):
		s.rescale(XTianqiHorsemen.add_factor(logic, e, s.height(), XBattleLayout.enemy_factor(s.height(), solo)))
	var br := XSvEnemy.breathing(e)  # 呼吸只给该给的敌人：非 SV 默认呼吸，SV 默认不呼吸；周期读备注（见 XSvEnemy）
	s.breathing = br.on
	s.breath_speed = br.speed
	s.breath_rx = br.rx
	s.breath_ry = br.ry
	s.home = XBattleLayout.enemy_home(enemy_src_home(e), _enemy_fit, solo and not XTianqiHorsemen.active(logic))  # T126 站位撑开（关着＝原版坐标）；四骑士战只有一名敌人时也照站位表（T997）
	s.position = s.home
	s.appeared = e.is_alive()  # Sprite_Enemy.initVisibility
	sprites[e] = s


## 隐藏成员（没出现）不画本体与血条（Sprite_Enemy.updateVisibility）
func _set_enemy_shown(e: XEnemy) -> void:
	sprites[e].visible = not e.hidden
	if gauges.has(e):
		gauges[e].box.visible = not e.hidden


func _make_enemy_gauge(e: XEnemy) -> void:
	var c := XMVCanvas.new()
	c.size = Vector2(640, 100)
	c.clip_contents = false
	c.z_index = 5
	field.add_child(c)
	gauges[e] = {"box": c, "timer": 0.0, "name_timer": 3.0, "cur": e.hp, "disp": e.hp, "drop": 0.0, "icons": {}, "name_alpha": 255.0}
	c.painter = func(canvas): _paint_enemy(canvas, e)


## Window_WeaknessDisplay.updateOpacity（ui12）：隐藏或死了每帧 −16；选中或还在 Weakness Hide Duration（180 帧＝name_timer 3 秒）内直接 255；
## 否则每帧 −16 淡出（原来重制是到点直接消失）。名字与名字旁的状态图标共用这个不透明度。NAME_FADE = false 回到直接消失。
static var NAME_FADE := true


static func name_alpha_step(a: float, gone: bool, showing: bool, frames: float) -> float:
	if not gone and showing:
		return 255.0
	return maxf(0.0, a - 16.0 * frames)


## T781：这只敌人是否应在自己脚下血条下方显示异化状态（西游档活着的异化怪，且顶部首领血条当前未显示它）
func _enemy_has_own_alien_bar(e: XEnemy) -> bool:
	if e == null or e.hidden or bool(view_lite(e).dead):
		return false
	if XRiftAlien.enemy_status(e, logic).is_empty():
		return false
	if boss_hp != null and is_instance_valid(boss_hp) and boss_hp.visible and boss_hp.battler == e and boss_hp.layout_alpha > 0:
		return false
	return true


## T781：在普通敌人血条下方绘制异化状态栏，并记录画面热区供悬停／点按展开
func _paint_enemy_alien_bar(c: XMVCanvas, e: XEnemy, g: Dictionary, bar_bottom_y: float) -> void:
	var st := XRiftAlien.enemy_status(e, logic)
	if st.is_empty():
		g["alien_rect"] = Rect2()
		g["alien_layout"] = {}
		return
	var sp: XBattlerSprite = sprites[e]
	var left_lim := 12.0
	var right_lim := BOX.x - STATUS_W - STATUS_MOVE - 16.0
	var max_w := minf(XRiftAlienStatusUI.ENEMY_BAR_MAX_W, right_lim - left_lim)
	var layout := XRiftAlienStatusUI.layout_bar(st, max_w, 12, 2, 0.0)
	if layout.is_empty():
		g["alien_rect"] = Rect2()
		g["alien_layout"] = {}
		return
	var bw := float(layout.width)
	var bh := float(layout.height)
	var sx := clampf(sp.position.x - bw / 2.0, left_lim, maxf(left_lim, right_lim - bw))
	var local_x := sx - (sp.position.x - 320.0)
	var local_y := bar_bottom_y + 4.0
	var screen_bottom := sp.position.y - 27.0 + local_y + bh
	if screen_bottom > OTB_POS.y - 4.0:
		local_y -= (screen_bottom - (OTB_POS.y - 4.0))
	var local_r := Rect2(roundf(local_x), roundf(local_y), bw, bh)
	var expanded: bool = alien_detail != null and is_instance_valid(alien_detail) and alien_detail.visible and alien_detail.target_enemy == e
	XRiftAlienStatusUI.paint_bar(c, local_r, layout, 1.0, expanded)
	g["alien_layout"] = layout
	if field != null and is_instance_valid(field):
		g["alien_rect"] = Rect2(field.get_transform() * (g.box.position + local_r.position), local_r.size * field.scale)
	else:
		g["alien_rect"] = Rect2(_origin + g.box.position + local_r.position, local_r.size)


## Olivia WeaknessDisplay 名字与 YEP VisualHpGauge 是两个独立窗口。
## 名字居中在 (敌人 x, y−27) 的 640×72 内容位图；HP 内容 (x−90,y−16)，字号 26、居中、12px 粗条。
func _paint_enemy(c: XMVCanvas, e: XEnemy) -> void:
	var g: Dictionary = gauges[e]
	g["alien_rect"] = Rect2()
	var v := view_lite(e)
	var rate: float = v.hp / maxf(v.mhp, 1.0)
	var show_alien := _enemy_has_own_alien_bar(e)
	var name_alpha: float = g.name_alpha / 255.0 if NAME_FADE else (1.0 if not v.dead and (g.name_timer > 0.0 or e == _hover) else 0.0)
	if name_alpha > 0.0:
		var color := _enemy_name_color(e) if rate > 0.5 else XUI.text_color(2 if rate > 0.25 else 10)
		if XSkin2C.names_on():  # T267（T254 R3）：小怪名字一律 TEXT，难度色／半血变色挪到名字前的小菱形
			XSkin2C.enemy_name(c, e.display_name(), color, name_alpha)
		else:
			if XSkin4A.text_on():  # 新界面 4A（A5）：名字垫深色胶囊底，亮背景上也看得清
				var nw := c.text_width(e.display_name(), 18)
				XSkin4A.draw_text_backing(c, 320.0 - nw / 2.0, 26.0, nw, 18, name_alpha)
			c.text(e.display_name(), 0, 0, 640, "center", color, 18, 36, name_alpha)
		XEnemyStateIcon.paint(c, g.icons, XSkin2C.enemy_name_width(c.text_width(e.display_name(), XEnemyStateIcon.NAME_SIZE)), name_alpha)  # 名字右边的状态图标（ui12）；T273：新画法按菱形＋名字的整组宽摆
	if not XBossHpBar.small_gauge_visible(e):  # YEP_X_VisualHpGauge：<HIDE HP GAUGE> 的敌人血条一直不出现（选中也不出）
		if show_alien:
			_paint_enemy_alien_bar(c, e, g, 38.0)
		return
	if XSkinEnemyHp.on() and not (boss_hp != null and boss_hp.is_meter(e)):  # T126 新界面小怪血条（糖果粉细条，一直显示；首领有顶上血弧不画）
		if not v.dead:
			var sp: XBattlerSprite = sprites[e]
			var mtop := XTianqiHorsemenArt.minion_hp_top(e)
			var top_y := mtop if mtop >= 0.0 else XSkinEnemyHp.bar_top(sp.height())
			XSkinEnemyHp.paint(c, 320.0, top_y, XSkinEnemyHp.bar_width(sp.width()),
				v.hp / maxf(v.mhp, 1.0), g.disp / maxf(v.mhp, 1.0))
			if show_alien:
				_paint_enemy_alien_bar(c, e, g, top_y + XSkinEnemyHp.H)
		return
	if not show_alien and g.timer <= 0.0 and g.disp == g.cur and not (_target_mode == "enemy" and e == _hover):
		return
	var w := maxf(ENEMY_GAUGE_W, sprites[e].width())
	var x := 320.0 - w / 2.0
	var large := XXiyouNumber.large(g.disp)
	# 大数血量单独一行，避开正上方的敌人名和状态图标。
	var y := 25.0 if large != "" else 11.0
	var gy := y + 36 - 12 - 2
	c.draw_rect(Rect2(x, gy, w, 12), Color(XUI.text_color(19), 160.0 / 255.0))
	# 血条与数字都画显示值（drawActorHp 的 rate = _displayedValue / mhp）
	var fill := maxf(0, floorf(w * g.disp / maxf(v.mhp, 1.0)) - 4)
	if fill > 0:
		c.gradient(Rect2(x + 2, gy + 2, fill, 8), XUI.text_color(20), XUI.text_color(21))
	var num := XMenu._group(g.disp) if large == "" else large
	if XSkin4A.text_on():  # 新界面 4A（A5）：血量数字垫深色胶囊底
		var tw := c.text_width(num, 26)
		XSkin4A.draw_text_backing(c, x + (w - tw) / 2.0, y + 26.0, tw, 26)
	c.text(num, x, y, w, "center", XUI.TEXT, 26, 36)
	if show_alien:
		_paint_enemy_alien_bar(c, e, g, gy + 12.0)


## EnemyNameColorByDifficulty 只为与数据库原名完全相同的文字上色。
func _enemy_name_color(e: XEnemy) -> Color:
	return XEnemy.name_color(e.display_name(), e.difficulty_id)


# ---- 画面读数 ----
## 演出中显示的战斗者读数：日志里记下的结算后值（XBattleLogic.view_of）。整次行动先结算完才演出，
## 实时状态已是最终值，多段攻击若读实时值第一下就显示最后的血量。不在演出中（或日志没有记）时读实时状态。
var shown := {}            # XBattler -> view

func view(b: XBattler) -> Dictionary:
	return shown[b] if shown.has(b) else logic.view_of(b)


## 只要血量、上限、倒没倒的读数（敌人血条、名字淡入淡出、Boss 血条，每帧都读）。不在演出中时直接读实时状态，
## 不再每帧整份算 view_of（状态格排序、能否行动、指示器……）：敌人身上状态多时（玩家反馈 v0.01.07 敌方异常 22 层）一次要
## 1 毫秒以上，每帧四五次，行动之间整个画面变卡。三项与 view_of 里的取法相同（b.hp、b.mhp、b.is_dead()）。
## 回退：VIEW_LITE = false 回到每次整份 view_of（O-385）。
static var VIEW_LITE := true


func view_lite(b: XBattler) -> Dictionary:
	if shown.has(b) or not VIEW_LITE:
		return view(b)
	return {"hp": b.hp, "mhp": b.mhp, "dead": b.is_dead()}


func show_views(v: Dictionary) -> void:
	for b in v:
		shown[b] = v[b]
		if status_rows.has(b):
			status_rows[b].view = v[b]
			status_rows[b].refresh()
		if sprites.has(b):
			sprites[b].view = v[b]
		if gauges.has(b):
			_refresh_enemy_gauge(b)


func clear_views() -> void:
	shown.clear()
	for row in status_rows.values():
		row.view = {}
	for sp in sprites.values():
		sp.view = {}
	for e in gauges:
		_refresh_enemy_gauge(e)


func _refresh_enemy_gauge(e: XEnemy) -> void:
	gauges[e].box.queue_redraw()


func _show_enemy_gauge(e: XBattler, seconds := 0.5) -> void:
	if not gauges.has(e):
		return
	_refresh_enemy_gauge(e)
	gauges[e].timer = seconds
	gauges[e].name_timer = 3.0


func _build_ui(vs: Vector2) -> void:
	# Boss 血条（MOG_BossHP）：最先加，窗口在它上面（原版 hudField 在窗口层下）
	boss_hp = XSkinBattle.boss_hp()  # 新界面 2B：开着新皮肤是顶上的血弧，关着同 XBossHpBar.new()
	boss_hp.hp_source = func(e): return view_lite(e)
	boss_hp.busy_source = func(): return message._busy
	boss_hp.logic_source = func(): return logic
	boss_hp.alien_hover_cb = _on_alien_bar_hover
	boss_hp.alien_click_cb = _on_alien_bar_click
	boss_hp.alien_expanded_source = func(e): return alien_detail != null and is_instance_valid(alien_detail) and alien_detail.visible and alien_detail.target_enemy == e
	var hp_holder := Node2D.new()
	hp_holder.position = _origin
	ui.add_child(hp_holder)
	hp_holder.add_child(boss_hp)
	boss_hp.setup(logic.enemies)
	# 战斗日志 Window_BattleLog (0,92,1280,388)：每行底下一条黑色 64/255 的带子（x 0、宽 1280、行高 36），
	# <SIMPLE> 行（YEP 行动名：图标＋名字）居中，其余靠左。
	log_canvas = XMVCanvas.new()
	log_canvas.position = _origin + Vector2(0, LOG_Y)
	log_canvas.size = Vector2(1280, 388)
	log_canvas.clip_contents = false
	log_canvas.painter = _paint_log
	ui.add_child(log_canvas)
	# 右侧状态（XSideStatus，按正式版队伍顺序）
	var holder := Control.new()
	holder.position = _origin
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(holder)
	var side_back := XSkinBattle.side_backdrop(holder, logic.actors.size())  # 新界面 2B：队伍紧凑条的面板底（关着不加）
	for i in range(logic.actors.size()):
		var row := XSkinBattle.side_status()  # 新界面 2B：开着是紧凑条的一行，关着同 XSideStatus.new()
		row.setup(logic.actors[i], i)
		holder.add_child(row)
		status_rows[logic.actors[i]] = row
		row.cell_pressed.connect(_open_status)
	# T196：新界面队伍栏可展开／收起（栏头＋裁剪框，各行搬进去）；旧界面返回 null 什么也不动
	party_fold = XPartyFold.attach(holder, side_back, func(): return logic.actors.map(func(m): return status_rows.get(m)).filter(func(r): return r != null and is_instance_valid(r)))
	if party_fold != null:
		party_fold.input_blocked = func(): return (book_page != null and is_instance_valid(book_page)) or (status_panel != null and is_instance_valid(status_panel))  # 小A P3-1：Shift 图鉴、状态详情开着时 Tab 不切
		party_fold.changed.connect(func():
			if swap_lock_tag != null and is_instance_valid(swap_lock_tag) and swap_lock_tag.visible:
				_refresh_swap_lock())
	turn_marker = XTurnMarker.make(self, POPUP_Z - 1)  # T196：头顶行动标记，伤害数字（POPUP_Z）盖在它上面
	_refresh_status()
	# 自动/加速：左上角小窗，避免挡住 OTB（优化 O-006）；让出左上 (20,10,240,74) 给挂机快捷界面。
	# 层次（ui-zorder1）：在 screen_fx 之下（221 淡出的黑幕盖住按钮；原版没有这两个按钮，画面上只剩窗口），
	# 开战淡入黑幕（_fade，z 100）本来就盖住全部
	low_ui = Control.new()
	low_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	low_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(low_ui)
	move_child(low_ui, screen_fx.get_index())
	var side := HBoxContainer.new()
	side.position = _origin + Vector2(272, 12)
	side.add_theme_constant_override("separation", 8)
	low_ui.add_child(side)
	auto_btn = _small_button("自动：关")
	auto_btn.pressed.connect(func():
		logic.auto = not logic.auto
		_refresh_auto()
		if logic.auto:
			_picked.emit("auto"))
	side.add_child(auto_btn)
	speed_btn = _small_button("变速 " + XConfig.battle_speed_text())
	speed_btn.pressed.connect(func():
		XConfig.set_battle_speed(XConfig.battle_speed() % 4 + 1)
		XSound.system(0)
		speed_btn.text = "变速 " + XConfig.battle_speed_text())
	side.add_child(speed_btn)
	_refresh_auto()
	XSkinBattle.style_toggles(side, [auto_btn, speed_btn], _origin)  # 新界面 2B：开着新皮肤换胶囊、挪到挂机界面下（关着什么也不做）
	# 行动顺序条：宽 = 画面宽 - x - 状态宽 - 左移量 - 状态图标 4.5 个
	otb = XSkinBattle.otb()  # 新界面 2B：开着是左下圆头像一排（自己挪到 XSkinOTBBar.POS），关着同 XOTBBar.new()
	otb.position = _origin + OTB_POS
	ui.add_child(otb)
	otb.setup(BOX.x - OTB_POS.x - STATUS_W - STATUS_MOVE - 32 * (STATES_MAX + 0.5))
	# Boss 状态面板（Codex_BossStatusSummary）：只显示，不参与结算；最后加，盖在说明卡上
	boss_panel = XSkinBattle.boss_panel(boss_hp)  # 新界面 2B：开着是血弧下的状态胶囊，关着同 XBossStatusPanel.new()
	boss_panel.position = _origin
	boss_panel.enemies_source = func(): return logic.enemies
	boss_panel.target_source = func(): return _hover if _target_mode == "enemy" else null
	boss_panel.help_source = _boss_panel_help_rect
	boss_panel.logic_source = func(): return logic
	boss_panel.top_offset_source = func(): return boss_hp.alien_bar_height() if boss_hp != null and is_instance_valid(boss_hp) else 0.0
	ui.add_child(boss_panel)
	# T781：西游档异化怪血条下方点击／悬停展开的完整说明浮卡（纯只读，天启篇不会触发）
	alien_detail = XRiftAlienStatusUI.DetailCard.new()
	ui.add_child(alien_detail)
	# 天启篇本线计量（XTianqiMeter：火花、饥饿、死期、病灶）：自动／变速按钮下面；场上没有本线异化怪时不画
	tianqi_meter = XTianqiMeter.make(logic, func(): return status_rows)
	tianqi_meter.position = _origin + TIANQI_METER_POS
	ui.add_child(tianqi_meter)
	seal_dial = XSkinSealDial.make(tianqi_meter, combo)  # T267 新界面 2C 卡 B：本线计量＋连击合成印盘（开关都关时不建）
	if seal_dial != null:
		XSkinSealDial.place(seal_dial, side, _origin)
		ui.add_child(seal_dial)
	# T386 / K1b：战中「本场规则」条（自动／变速圆钮正右侧；天启篇档、新界面、XTianqiBattleRules.ENABLED 都开才建）
	rule_strip = XSkinRuleStrip.make(logic, side, _origin)
	if rule_strip != null:
		rule_strip.arc_source = func(): return boss_hp is XSkinBossArc and is_instance_valid(boss_hp) and boss_hp.visible
		rule_strip.blocker_source = func():
			if list_win != null and is_instance_valid(list_win) and list_win.visible:
				return Rect2(list_win.global_position, list_win.size)
			return Rect2(help_card.global_position, help_card.size) if help_card != null and is_instance_valid(help_card) and help_card.visible else Rect2()
		# 战斗图鉴、角色状态页、首领详情开着：不切规则条、开着的详卡收起（小A T386 核 P1-1、P2-2）
		rule_strip.input_blocked = func(): return (book_page != null and is_instance_valid(book_page)) or (status_panel != null and is_instance_valid(status_panel)) \
			or (boss_panel != null and is_instance_valid(boss_panel) and bool(boss_panel.get("open")))
		ui.add_child(rule_strip)
	# 天启篇弱者专属词条：头顶文字角标（蓄雷格数、传球库存…，只写状态不写词条名；模块不在天启篇档时不建）
	tianqi_weak_badges = XTianqiWeakBadges.make(logic, func(): return sprites)
	if tianqi_weak_badges != null:
		tianqi_weak_badges.blockers = record_window_rects  # T855：不压指令环
		fx.add_child(tianqi_weak_badges)
	# 天启篇烙印的灼痕槽（XTianqiSearBar）：右侧状态栏生命条下面一条细槽；烙印关着、不在天启篇战斗里不画
	tianqi_sear_bar = XTianqiSearBar.make(logic, func(): return status_rows)
	tianqi_sear_bar.position = _origin
	ui.add_child(tianqi_sear_bar)
	XSkinBattleMotion.hud_in([hp_holder, boss_panel, holder, side, otb, tianqi_meter] + ([seal_dial] if seal_dial != null else []) + ([rule_strip] if rule_strip != null else []))  # T096：新界面开战时依次淡入（样稿 .in）；动效关、皮肤关什么也不做


## 说明卡（选技能／物品时右侧的详情）显示时的矩形（减 _origin，原版坐标）；没显示为空
func _boss_panel_help_rect() -> Rect2:
	if help_card == null or not is_instance_valid(help_card) or not help_card.visible:
		return Rect2()
	if list_win == null or not is_instance_valid(list_win) or not list_win.visible:
		return Rect2()
	return Rect2(help_card.position - _origin, help_card.size)


func _small_button(text: String) -> Button:
	var b := XUI.button(text, 46)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", XUI.panel())
	b.custom_minimum_size.x = 120
	# 只认鼠标：不拿键盘焦点。点过之后焦点留在按钮上，空格／J（ui_accept）会先按到它，选技能时又切一次倍速／自动（Kyo 11-06 实机）
	b.focus_mode = Control.FOCUS_NONE
	return b


func _refresh_auto() -> void:
	auto_btn.text = "自动：开" if logic.auto else "自动：关"


func _refresh_status(idle := true) -> void:
	for row in status_rows.values():
		row.refresh()
	_refresh_swap_lock()
	if not idle:
		return
	for s in sprites.values():
		s.refresh_idle()


## 轮到输入指令的角色：状态条左移 48。正式版输入中角色不前进（运行时读数：输入中的角色仍在原位）。
func _set_active(a: XActor) -> void:
	_active = a
	for b in status_rows:
		status_rows[b].active = b == a
	if party_fold != null and is_instance_valid(party_fold):
		party_fold.set_focus(a)  # T196：收起时只露轮到的人（敌人行动时 a 为空，不换）
	if turn_marker != null and is_instance_valid(turn_marker):
		turn_marker.set_target(a)  # T196：头顶标记跟过去


## HelpExtend：Window_BattleSkill/BattleItem.updateHelp 让说明卡跟着选中行（列表左侧，见 XHelpCard.place_for_row）。
func _help(entry = null) -> void:
	if help_card == null:
		help_card = XHelpCard.new()
		# 原版说明卡是场景直属精灵，在窗口层（含 OTB 行动顺序条，z 8）之上
		help_card.z_index = 10
		ui.add_child(help_card)
	if not (entry is Dictionary) or list_win == null or not is_instance_valid(list_win) or list_win.index < 0 or not XSkinBattle.help_card_shown():  # T096：新界面默认收起，「详情」展开
		help_card.visible = false
		return
	XHelpCard.scene_actor = _active  # 黑闪说明卡读 scene._skillWindow._actor
	# 心钢 Window_BattleSkill.updateHelp 包装：巨人吞噬换成 H.skillHelpView（带就绪／冷却状态行）
	help_card.show_for(XGrowthHelp.skill_view(entry, _active) if XHelpCard.kind_of(entry) == "skill" else entry)
	ui.move_child(help_card, -1)
	# 选中行：纵向取该行，横向取整个列表窗口（卡片外发光不压到窗口边框）
	var row := list_win.row_rect()
	row.position -= _origin
	help_card.place_for_row(row, true)
	if XSkinBattle.on() and XUiSkin.CORE_V2:
		help_card.position = XSkinBattle.help_card_pos(help_card.position, help_card.size)   # 收口批：不盖左下行动顺序条
	help_card.position += _origin


## Window_BattleLog.addText：在日志里再加一行（最多 10 行，多了挤掉最早的）
func _log_add(text: String) -> void:
	_log_lines.append({"text": text, "simple": false})
	if _log_lines.size() > 10:
		_log_lines.pop_front()
	log_canvas.queue_redraw()


## YEP displayAction 不清日志时（饿狼追击／反击直接 apply）：再加一行「<SIMPLE>\i[图标]名字」
func _log_add_action(skill: Dictionary, user = null) -> void:
	_log_lines.append({"text": "\\i[%d]%s" % [int(skill.get("iconIndex", 0)), XTianqiSkillText.log_prefix(user, skill) + str(skill.get("name", ""))], "simple": true})
	if _log_lines.size() > 10:
		_log_lines.pop_front()
	log_canvas.queue_redraw()


func _banner(text: String) -> void:
	_log_lines = [] if text == "" else [{"text": text, "simple": false}]
	log_canvas.queue_redraw()


## YEP_BattleEngineCore displayAction：日志一行「<SIMPLE>\i[图标]名字」居中
func _log_action(skill: Dictionary, user = null, tag := "") -> void:
	_log_lines = [{"text": "\\i[%d]%s" % [int(skill.get("iconIndex", 0)), ("" if tag == "" else tag + " · ") + XTianqiSkillText.log_prefix(user, skill) + str(skill.get("name", ""))], "simple": true}]
	log_canvas.queue_redraw()


## T357（F-02）：首领信息区亮着时，日志／横幅整体让到它下面 12px，不盖血量数字；false 回到原位
static var LOG_BELOW_BOSS := true

func _paint_log(c: XMVCanvas) -> void:
	var dy := 0.0
	if LOG_BELOW_BOSS and not _log_lines.is_empty():
		var info := boss_info_rect()
		if info.has_area():
			dy = maxf(0.0, info.end.y + 12.0 - (log_canvas.position.y + 14.0))
	for i in range(_log_lines.size()):
		var y := 14.0 + dy + i * 36.0
		c.draw_rect(Rect2(0, y, 1280, 36), Color(0, 0, 0, 64.0 / 255.0))
		var t := XMVText.new(XMVText.convert_escapes(XStatText.show(str(_log_lines[i].text))), 0, 0)
		var w := t.run()
		var x := 14.0 + ((1252.0 - w) / 2.0 if _log_lines[i].simple else 0.0)
		XMVText.paint(c, t.glyphs, x, y)


## 每帧推进胜利镜头（MV Game_Screen：zoomScale 与镜头点按剩余帧数线性逼近目标）。
## YEP_X_VisualHpGauge updateHpPosition：HP（画面读数）变了就按 Gauge Duration 定每帧滑动量 ceil(差/时长)，
## 显示值逐帧靠近，到达为止；滑动中血条保持显示。
func update_gauges() -> void:
	var dur := maxf(1.0, float(XDB.plugin("YEP_X_VisualHpGauge").get("Gauge Duration", "30")))
	for e in gauges:
		var g: Dictionary = gauges[e]
		var hp: float = view_lite(e).hp
		if hp != g.cur:
			g.cur = hp
			g.drop = ceilf(absf(g.disp - hp) / dur)
		if g.disp > g.cur:
			g.disp = maxf(g.disp - g.drop, g.cur)
		elif g.disp < g.cur:
			g.disp = minf(g.disp + g.drop, g.cur)


func _physics_process(_delta: float) -> void:
	if logic != null and logic.heartsteel_hangup and not logic.heartsteel_stop_requested:
		XHangUpHeartsteel.poll_session_stop(logic)
	if _fade != null and _fade.busy():
		_fade.step()
		XBattleTransition.note({"phase": "in", "fade": _fade.opacity})
	if screen_fx != null:
		screen_fx.step()   # Scene_Battle.update → $gameScreen.update（每帧，先于事件）
	_update_state_animations()
	if seq_player == null:
		flush_popups()       # 行动序列演出中由 XSequencePlayer 每帧在结算之后出
		update_gauges()      # 行动序列演出中由 XSequencePlayer 每帧在精灵之后更新
	if _camera.is_empty() and seq_player == null:
		camera.update()
		apply_camera()
	if _camera.is_empty() or _camera.t >= _camera.frames:
		return
	_camera.t += 1
	var k: float = float(_camera.t) / float(_camera.frames)
	var zoom: float = lerpf(1.0, float(_camera.scale), k)
	var cam: Vector2 = (_camera.from as Vector2).lerp(_camera.to, k)
	var screen := (BOX / 2.0 - cam * zoom).clamp(BOX - BOX * zoom, Vector2.ZERO).round()
	for visual in _camera.base:
		var b: Vector2 = _camera.base[visual]
		visual.scale = Vector2.ONE * zoom
		visual.position = _origin + screen + (b - _origin) * zoom


## Spriteset_Battle.updatePosition：场景层（背景、战斗者、动画、伤害数字）按镜头缩放与平移；窗口层不动。
func apply_camera() -> void:
	if not _camera.is_empty():
		return
	if not camera.active() and not _cam_applied:
		return
	var zoom := camera.scale
	var screen := camera.screen_offset()
	for visual in _cam_base:
		if not is_instance_valid(visual):
			continue
		var b: Vector2 = _cam_base[visual]
		visual.scale = Vector2.ONE * zoom
		visual.position = _origin + screen + (b - _origin) * zoom
	_cam_applied = camera.active()


func _process(delta: float) -> void:
	XBattlePerf.frame()  # T785：长帧记录（不记时立即返回）
	_tick_gojo_domain(delta)
	_tick_sukuna_domain(delta)
	for e in gauges:
		var g: Dictionary = gauges[e]
		g.box.position = sprites[e].position + Vector2(-320, -27.0 + XTianqiHorsemenArt.nameplate_drop(e, sprites[e].layout_mul))
		g.timer = maxf(0, g.timer - delta)
		g.name_timer = maxf(0, g.name_timer - delta)
		XEnemyStateIcon.tick(g.icons, e, delta * 60.0)  # Sprite_StateIcon 每帧计数（按 60 帧／秒折算）
		g.name_alpha = name_alpha_step(g.name_alpha, bool(view_lite(e).dead) or e.hidden, g.name_timer > 0.0 or e == _hover, delta * 60.0)
		g.box.queue_redraw()
	_sync_alien_detail()


## T781：悬停异化状态条预览完整说明（非点按锁定时自动收起）
func _on_alien_bar_hover(e, anchor: Rect2, entered: bool) -> void:
	if alien_detail == null or not is_instance_valid(alien_detail):
		return
	if entered:
		if alien_detail.pinned:
			return
		var st := XRiftAlien.enemy_status(e, logic)
		if st.is_empty():
			return
		ui.move_child(alien_detail, -1)
		alien_detail.show_for(e, st, anchor, false, _origin)
	else:
		if not alien_detail.pinned and alien_detail.target_enemy == e:
			alien_detail.hide_card()


## T781：点按异化状态条切换锁定展开完整说明（PC 与手机触屏通用）
func _on_alien_bar_click(e, anchor: Rect2) -> void:
	if alien_detail == null or not is_instance_valid(alien_detail):
		return
	if alien_detail.visible and alien_detail.pinned and alien_detail.target_enemy == e:
		alien_detail.hide_card()
		return
	var st := XRiftAlien.enemy_status(e, logic)
	if st.is_empty():
		alien_detail.hide_card()
		return
	ui.move_child(alien_detail, -1)
	alien_detail.show_for(e, st, anchor, true, _origin)


## T781：命中哪只普通异化怪脚下的异化状态条
func _enemy_alien_bar_at(pos: Vector2) -> Dictionary:
	for e in gauges:
		var g: Dictionary = gauges[e]
		var r: Rect2 = g.get("alien_rect", Rect2())
		if r.has_area() and r.has_point(pos):
			return {"enemy": e, "rect": r}
	return {}


## T781：每帧同步展开中的异化说明浮卡（敌人退场则收起，丧钟倒数变化则刷新）
func _sync_alien_detail() -> void:
	if alien_detail == null or not is_instance_valid(alien_detail) or not alien_detail.visible:
		return
	var e = alien_detail.target_enemy
	if e == null or not (e is XEnemy) or e.hidden or bool(view_lite(e).dead):
		alien_detail.hide_card()
		return
	var st := XRiftAlien.enemy_status(e, logic)
	if st.is_empty():
		alien_detail.hide_card()
		return
	alien_detail.sync_status(st)


# ---- 主循环（OTB）----
func _main() -> void:
	# YEP_BattleEngineCore Show Emerge Text = false：开战不显示「出现了」；
	# MV Sprite_Actor.startEntryMotion：从右侧 300px 处 30 帧线性走到原位（全员同时）；
	# 入场移动结束前不开始（Spriteset_Battle.isBusy）
	var entry_frames := XBattleTiming.move_frames(ENTRY_FRAMES)
	for f in range(1, entry_frames + 1):
		for a in logic.actors:
			var sp: XBattlerSprite = sprites[a]
			sp.position = sp.home + Vector2(300.0 * (entry_frames - f) / entry_frames, 0)
		await get_tree().physics_frame
	# 开战淡入没走完时战斗流程照原版等着（Scene_Battle.update：isBusy 时不 updateBattleProcess）；入场移动和淡入同时走
	while _fade != null and _fade.busy():
		await get_tree().physics_frame
	# BattleManager.displayStartMessages：先制「%1先发制人！」／偷袭「%1被偷袭了！」（YEP Show Pre-Emptive／Surprise Text 开；
	# 快速战斗的 XdRs_HangUp 包装跳过开场文字）。原版文字与入场移动同时进行，这里入场后再显示
	var start_text := XPreempt.start_text(logic)
	if start_text != "" and not XHangUp.fast_fighting(XState.current):
		await message.run({"lines": [start_text]})
	var first := true
	XBattlePerf.mark("entry_done")
	# 敌群事件：开战（第 0 回合）检查一次
	await _play_troop_events(logic.troop_events())
	XBattlePerf.mark("troop_ev0_done")
	if _check_heartsteel_stop() and not logic.aborted and not logic.is_lost():
		await _heartsteel_exit()
		return
	while true:
		logic.start_turn()
		if PACE_GAPS:
			# Window_BattleLog.startTurn：push('wait')，等 messageSpeed 16（SSEP 每帧减 2＝8 帧）；下一帧 updateTurn 才取第一位，
			# 原版再过 2 帧行动序列才出第一条（角色 actionList 一帧＋DISPLAY ACTION 一帧，敌人 phaseChange 两帧）。
			# 重制 act 当帧就开序列，这 2 帧在重制里算在每次行动的尾巴上（行动之间两边总帧数一样）；回合交界的等待
			# 从「伤害数字飘完」算起，不经过上一次行动的尾巴，所以在这里补上
			await _pace_frames(int(16.0 / XSequencePlayer.LOG_WAIT_STEP) + 3)
		XBattlePerf.mark_act("turn_start")
		await _play(logic.take_turn_start_logs())
		if not first:
			otb.advance_turn()
		otb.show_orders(XXmasMountBattle.project(logic, logic.current_order), XXmasMountBattle.project(logic, logic.next_order, 1), first)
		first = false
		if _check_heartsteel_stop() and not logic.aborted and not logic.is_lost():
			await _heartsteel_exit()
			return
		# XdRs_HangUp 的 updateTurn：挂机逃跑条件成立就 processEscape（逃跑率 1）；叠钢模式仅在本场快照禁用逃跑
		if not logic.heartsteel_hangup and XHangUp.should_escape(XState.current, logic.enemies):
			await _escape_success()
			return
		var turn_first := true
		while not logic.is_over():
			if _check_heartsteel_stop():
				break
			var u := logic.next_subject()
			# 每位行动之前（及最后一人之后）检查敌群事件；回合首位已在 OTB startTurn 取出
			await _play_troop_events(logic.troop_events(u if turn_first else null))
			turn_first = false
			if _check_heartsteel_stop() or u == null or logic.is_over():
				break
			otb.on_subject(u)
			otb.show_orders(XXmasMountBattle.project(logic, logic.current_order), XXmasMountBattle.project(logic, logic.next_order, 1))
			XBattlePerf.mark_act("cmd", ("a%d" % (u as XActor).actor_id) if u is XActor else "e")
			var cmd = [null, null] if logic.take_cleared(u) else await _command(u)
			if cmd is String and cmd == "escaped":
				return
			if cmd is String and cmd == "heartsteel_exit":
				break
			_close_windows()
			_set_active(null)
			XBattlePerf.mark_act("act", str(int(cmd[0].get("id", 0))) if cmd[0] is Dictionary else "0")
			var logs: Array
			if XBattleStream.PER_SEGMENT:
				_stream = XBattleStream.start(logic, u, cmd[0], cmd[1])  # T225：先算到第一段之前，后面演到哪段算哪段
				logs = _stream.out
				XBattlePerf.mark_act("play")
				await _play(logs)
				_stream_finish()
			else:
				logs = logic.act(u, cmd[0], cmd[1])
				XBattlePerf.mark_act("play")
				await _play(logs)
			XBattlePerf.mark_act("played")
			XBattlePerf.act_done()
			if _tianqi_swap_out != null:
				await _tianqi_swap(_tianqi_swap_out)
			for l in logs:
				if str(l.get("type", "")) == "tianqi_swap":
					await _tianqi_swap_view(l.out, l["in"], l)  # T086-a 发作换人／自动换回：逻辑层已对调，画面照记录换图＋演出（T182，XTianqiSwapView）
			await _play_after_swap(logs.filter(func(x): return x.has("after_swap")))
			if PACE_GAPS:
				await _pace_frames(1)  # endAction 之后那一帧阶段是 turn，下一帧 updateTurn 才取下一位（逐次行动起点间隔与原版一样，见 battle_pace）
			if not logic.is_lost() and _check_heartsteel_stop():
				break
			if (logic.is_won() or logic.is_lost()) and XBattleCommonEvent.reserved(logic) > 0: await _play_troop_events(logic.troop_events())  # 打完最后一击，预约的公共事件照样跑（YEP checkBattleEnd）
			otb.clear_subject()
			otb.show_orders(XXmasMountBattle.project(logic, logic.current_order), XXmasMountBattle.project(logic, logic.next_order, 1))
			_refresh_status()
			if _check_heartsteel_stop():
				break
		# T787：逃跑之灵自行逃跑收场（不进胜利结算、不给经验与击杀、弹普通消息窗后按结果 1 退出战斗）
		if XFleeSpirit.has_fled(logic):
			await _flee_spirit_end()
			return
		# 事件 340 中止战斗（BattleManager.checkAbort 在全灭、全歼之前）：逃跑音效、不出消息，结果 1，算逃跑（预约 1308）
		if logic.aborted and not logic.game_over:  # 340 之后又 353：原版切到结束画面，按全灭收场（下面）
			await _abort_battle()
			return
		# BattleManager.checkBattleEnd（rpg_managers.js 2614）先判 $gameParty.isAllDead 再判 $gameTroop.isAllDead：
		# 反伤、自爆同时打死最后一个敌人和最后一个我方时算输（审查第 75 期 P2-1，原来先判赢）
		if XTianqiMaSpar.running and logic.is_lost():  # T880 切磋里全员倒下＝收场报数，不走战败
			await _spar_end("都倒下了，到此为止。")
			return
		if logic.is_lost():
			if logic.heartsteel_hangup and XHangUp.is_active(XState.current) and (logic.heartsteel_session_id == 0 or XHangUp.active_session_id(XState.current) == logic.heartsteel_session_id):
				XHangUp.clear(XState.current)  # 原生全灭清本轮挂机态（不依赖 deathStop）
			if not can_lose:
				XTianqiZhengdaoWipe.on_defeat(XState.current)  # T627：证道全灭即删档，判输那一刻就删（战败消息、淡出之前；小o 核 P1-2）
			await _defeat()
			XEnemyBook.on_battle_end(XState.current, book_appeared, logic.enemies)
			logic.end_battle(2)
			# MV updateBattleEnd：允许失败时，只将阵亡出战成员复活到 1 HP。事件 353 游戏结束不看可不可输（原版直接 goto Scene_Gameover，
			# 不走 updateBattleEnd，不复活；地图那边见 XMapScene.last_battle_game_over，审查第 75 期 P3-1）
			if can_lose and not logic.game_over:
				XTianqiHorsemen.lose_revive(XState.current)  # 出战成员；天启篇死期认人（DOOM_FOLLOW）再加助力位
			finished.emit(2)
			return
		# T776 确定性收口：在正式进入胜利结算前消费战中主动停挂（哪怕停挂与最后一击全歼撞在同一行动，也走停挂退场并清本场心钢账）
		if _check_heartsteel_stop():
			await _heartsteel_exit()
			return
		if logic.is_won():
			otb.hide_bar()
			await _victory()
			reserve_battle_end_event(XState.current, 0)
			finished.emit(0)
			return
		if logic.heartsteel_exit:
			await _heartsteel_exit()
			return
		if PACE_GAPS:
			# YEP endTurn：场上还有伤害数字（isPopupPlaying）就先不结束回合，每帧再试
			while popups_pending() or _popups.values().any(func(l): return l.any(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion())):
				await get_tree().physics_frame
		await _play(logic.end_turn())
		if XFleeSpirit.has_fled(logic):
			await _flee_spirit_end()
			return
		if PACE_GAPS:
			# MV endTurn 给每个战斗成员（我方＋敌群全员）push 一条 popupDamage，日志窗一帧执行一条；之后一帧 updateTurnEnd → startTurn
			await _pace_frames(logic.actors.size() + logic.enemies.size())
		await _play_troop_events(logic.troop_events(null, true))
		if XTianqiMaSpar.turns_up(logic):  # T880 打满 10 回合自动收场
			await _spar_end("十回合到了。")
			return
		otb.show_orders(XXmasMountBattle.project(logic, logic.current_order), XXmasMountBattle.project(logic, logic.next_order, 1))
		_refresh_status()
		# T776：正式回合末敌群事件（复活／变身／出场页）全部完成后，再消费停挂与采样周期熔断
		if logic.heartsteel_hangup and not logic.aborted and not logic.is_lost():
			if _check_heartsteel_stop():
				await _heartsteel_exit()
				return
			if not logic.is_won():
				XHangUpHeartsteel.on_turn_end(logic)
				if logic.heartsteel_exit:
					await _heartsteel_exit()
					return
		# 全员不能行动时也交还一帧，保留自动/速度按钮与窗口响应。
		await get_tree().process_frame


## 敌群事件里的强制行动（339，如炎龙守护者开场连放三招）在「显示技能动画」关着时快放：行动序列一个物理帧走 FORCED_FAST_STEPS 步
## （O-568，T157 玩家反馈开战卡）。原版同样逐帧演（ui_reference 量 776 号开场三招：OFF 档 187 帧、三倍档 163 帧，约 3 秒，
## 画面上只有招式名和数字），重制照原版是 166／154 帧；快放后约三分之一。只改演出节奏，结算在播放前已做完，不影响结果。
## 回退：FORCED_FAST = false（逐帧，同原版）
static var FORCED_FAST := true
const FORCED_FAST_STEPS := 3
var _troop_event_play := false


## 敌群事件里的行动序列快放几步（见 FORCED_FAST）
func _seq_turbo() -> int:
	if FORCED_FAST and _troop_event_play and not XConfig.flag("CombatSkillAnimation"):
		return FORCED_FAST_STEPS
	return 1


## 原版战斗流程里行动之间、回合交界的空帧（ui_reference/battle_pace_ref.cjs 逐帧：行动之间 1 帧、轮到角色再 1 帧；回合末
## 等伤害数字飘完，再按战斗成员数逐帧执行 popupDamage，回合开始日志窗等 8 帧）。复现原版，不登 O 号；
## PACE_GAPS = false 回到不留空帧（tests/xiyou_battle_pace 两支都测）
static var PACE_GAPS := true


func _pace_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## 敌群事件的记录：强制行动（同普通行动）、敌人回复／出现／变身；101 文字停住规则，消息窗确认后续上游标再播后面的记录。
## 自动／挂机时消息窗按已有设置自动翻页；快速战斗也照样执行规则。
func _play_troop_events(logs: Array) -> void:
	while true:
		var rest := logs.filter(func(l): return l.type != "message")
		for l in rest:
			if l.type == "enemy_change":
				_apply_enemy_change(l)
		if not rest.is_empty():
			_troop_event_play = true
			await _play(rest)
			_troop_event_play = false
			_sync_appeared()
			otb.show_orders(XXmasMountBattle.project(logic, logic.current_order), XXmasMountBattle.project(logic, logic.next_order, 1))
			_refresh_status()
		if not logic.is_event_waiting():
			return
		var w := logic.event_waiting()
		if bool(w.get("yield", false)):
			logs = logic.resume_event(int(w.token))  # 强制行动之后的停顿（XBattleLogic.FORCE_YIELD）：上面演完这一次，接着算下一条
			continue
		var response = await message.run(w.msg)
		logs = logic.resume_event(int(w.token), response)


## 敌人变化：出现时显示本体与血条，变身时换战斗图（同一个成员，按记录刷新，不再执行规则）；
## 没出现（隐藏或已倒下）的成员此刻活着就淡入（Sprite_Enemy.setupEffect → startAppear：335 出现、334 复活）
func _apply_enemy_change(l: Dictionary) -> void:
	var e: XEnemy = l.target
	if l.kind == "appear" or l.kind == "transform":
		book_appeared.append(e.enemy_id)
	if not sprites.has(e):
		return
	if l.kind == "transform" and int(l.before.enemy_id) != int(l.after.enemy_id):
		var old: XBattlerSprite = sprites[e]
		_make_enemy_sprite(e)
		sprites[e].appeared = old.appeared
		field.move_child(sprites[e], old.get_index())
		old.queue_free()
	_set_enemy_shown(e)
	if not sprites[e].appeared and not bool(l.after.hidden) and not bool(l.get("views", {}).get(e, {}).get("dead", true)):
		sprites[e].appear()
	if l.has("views"):
		show_views(l.views)


## 记录播完后再对一次 Sprite_Enemy.setupEffect（同一页里先被强制行动打倒、后被 334 复活的成员，倒下演出在复活记录之后才播）
func _sync_appeared() -> void:
	for e in logic.enemies:
		if sprites.has(e) and not sprites[e].appeared and e.is_alive():
			sprites[e].appear()


## BattleManager.processEscape 成功：逃跑音效，消息窗「<队名>开始逃跑了！」（等按键；挂机中按 messageCount 自动翻页），结束战斗（结果 1）
## 开关（O-254，Kyo 2026-11-11「按你设计优化一下」）：true＝照原版 processEscape，逃跑消息一出来就停战斗曲、换回地图曲淡入
## （displayEscapeSuccessMessage 只排文字，紧接 processAbort → replayBgmAndBgs）；false＝等消息窗关掉、战斗发 finished 后才换（原重制）
static var ESCAPE_MAP_AUDIO_EARLY := true

func _escape_success() -> void:
	if XTianqiMaSpar.running:
		await _spar_end("这就收手了？")
		return
	_set_active(null)  # T197 小A P3：逃跑成功关窗后清当前行动者，等消息窗时头顶宝石不再淡入
	boss_hp.ended()
	_close_windows()
	_end_record()
	otb.hide_bar()
	logic.escaped = true
	XSound.system(8)
	if ESCAPE_MAP_AUDIO_EARLY:
		escape_audio.emit()
	await message.run({"lines": [escape_text()]})
	XEnemyBook.on_battle_end(XState.current, book_appeared, logic.enemies)
	logic.end_battle(1)
	reserve_battle_end_event(XState.current, 1)
	finished.emit(1)


## T880 马老师切磋收场：报全队总伤害和每人伤害，不结算任何东西（当前状态是复制份，收场后整份丢掉）
func _spar_end(reason: String) -> void:
	_set_active(null)
	boss_hp.ended()
	_close_windows()
	_end_record()
	otb.hide_bar()
	logic.escaped = true
	await message.run(XTianqiMaSpar.result_message(logic, reason))
	logic.end_battle(1)
	finished.emit(0)


## T787：逃跑之灵退场收尾——停战斗界面、换回地图曲、弹普通消息窗（两行，固定留下「一份反馈」），按结果 1 退出战斗（不给击杀与经验）
func _flee_spirit_end() -> void:
	_set_active(null)
	boss_hp.ended()
	_close_windows()
	_end_record()
	otb.hide_bar()
	logic.escaped = true
	if ESCAPE_MAP_AUDIO_EARLY:
		escape_audio.emit()
	await message.run({"lines": XFleeSpirit.escape_message_lines()})
	logic.end_battle(1)
	reserve_battle_end_event(XState.current, 1)
	finished.emit(1)


## BattleManager.processDefeat → displayDefeatMessage：消息窗「<队名>被击败了。」（TextManager.defeat，等按键；挂机中按已有设置
## 自动翻页）；快速战斗跳过失败信息（XdRs_HangUp，见 XHangUp）。rules-battle-pixel2 对照 v0.62.12 截图 bp2_defeat_f30 改：
## 重制原来在战斗日志行显示「全军覆没……」1.2 秒，原版是底部整宽消息窗（与逃跑同一个窗）。
func _defeat() -> void:
	_fade_seal_dial_on_defeat()
	boss_hp.ended()
	otb.hide_bar()
	_close_windows()
	_end_record()
	_defeat_me()
	if not XHangUp.fast_fighting(XState.current):
		await _defeat_message()


## T291（T273 核查 P3-2）：全灭不走衔接层，印盘按 T254 稿 0.12 秒淡出（动效关直接隐藏），不留在战斗截图里。DEFEAT_FADE 关＝不管
func _fade_seal_dial_on_defeat() -> void:
	if not XSkin2C.DEFEAT_FADE or not XSkin2C.handoff_on() or seal_dial == null or not is_instance_valid(seal_dial):
		return
	if XUiSkin.motion() == XUiSkin.Motion.OFF:
		seal_dial.hide()
		return
	seal_dial.create_tween().tween_property(seal_dial, "modulate:a", 0.0, XSkin2C.HO_OUT)


## BattleManager.processDefeat：displayDefeatMessage 只是把文字排进消息窗，紧接着 playDefeatMe（Defeat2），所以 ME 和
## 「被击败了」同时出来；快速战斗跳过消息也照放（XdRs_HangUp 只包了 displayDefeatMessage）。战斗曲停掉、ME 放完也不再响
## （可败 replayBgmAndBgs 换回地图曲，由地图接；不可败 stopBgm）
func _defeat_me() -> void:
	play_me(XDB.system().get("defeatMe", {}))
	_bgm_after_me = false
	if bgm != null:
		XAudio.stop_fade(bgm)
		bgm.stop()
		bgm.stream_paused = false


## 失败信息（测试里的快速战斗子类覆写成只等一帧）
func _defeat_message() -> void:
	await message.run({"lines": [defeat_text()]})


## TextManager.defeat.format($gameParty.name())
func defeat_text() -> String:
	return str(XDB.system().terms.messages.get("defeat", "%1被击败了。")).replace("%1", XPreempt.party_name(logic.actors))


## 事件 340 中止战斗：BattleManager.checkAbort → playEscape、_escaped＝true → processAbort（removeBattleStates、endBattle(1)），
## updateBattleEnd 走「逃跑」那支预约 1308。没有消息窗（不同于逃跑成功的「开始逃跑了」）
## 340 所在页同一帧跑完（logic.abort_checks_end）时，原版 checkBattleEnd 里 checkAbort 恒返回 false，processAbort 之后接着判：
## - 我方全灭 → processDefeat（被击败消息、endBattle(2)）：301 分支结果改写成 2；但 _escaped 已置，updateBattleEnd 走「逃跑」那支，
##   预约 1308、不复活、不去结束画面（XMapScene.last_battle_escaped）
## - 敌群全灭 → processVictory（结算、奖励、endBattle(0)），结果 0
## 原版这两种 endBattle 要跑两遍（先 1 后 2／0，各模块的 endBattle 包装也跑两遍）；重制只按最后的结果跑一遍（O-257，
## ABORT_DOUBLE_END 打开时先补跑一遍 end_battle(1)）
static var ABORT_DOUBLE_END := false

func _abort_battle() -> void:
	logic.escaped = true
	XSound.system(8)
	if logic.abort_checks_end() and logic.is_lost():
		if ABORT_DOUBLE_END:
			logic.end_battle(1)
		await _defeat()
		XEnemyBook.on_battle_end(XState.current, book_appeared, logic.enemies)
		logic.end_battle(2)
		reserve_battle_end_event(XState.current, 1)  # 逃跑那支：预约 1308
		finished.emit(2)
		return
	if logic.abort_checks_end() and logic.is_won():
		if ABORT_DOUBLE_END:
			logic.end_battle(1)
		otb.hide_bar()
		await _victory()
		reserve_battle_end_event(XState.current, 0)
		finished.emit(0)
		return
	boss_hp.ended()
	_close_windows()
	_end_record()
	otb.hide_bar()
	XEnemyBook.on_battle_end(XState.current, book_appeared, logic.enemies)
	logic.end_battle(1)
	reserve_battle_end_event(XState.current, 1)
	finished.emit(1)


## 检查本场叠钢挂机会话是否已主动停挂或被新会话取代（同步锁死 heartsteel_stop_requested）
func _check_heartsteel_stop() -> bool:
	return logic.heartsteel_hangup and XHangUpHeartsteel.poll_session_stop(logic)


## T776 叠钢模式安全退场（熔断或战中主动停挂）：不复用敌群事件 340 中止，不触发 abort_checks_end 反落胜败；
## 置 escaped 返回地图不进 GameOver、停挂不重新拉战、end_battle(1) 清本场心钢账与全部状态。
func _heartsteel_exit() -> void:
	_set_active(null)
	boss_hp.ended()
	_close_windows()
	_end_record()
	otb.hide_bar()
	logic.escaped = true
	XSound.system(2)
	if XHangUp.is_active(XState.current) and (logic.heartsteel_session_id == 0 or XHangUp.active_session_id(XState.current) == logic.heartsteel_session_id):
		XHangUp.stop(XState.current)
	XEnemyBook.on_battle_end(XState.current, book_appeared, logic.enemies)
	logic.end_battle(1)
	reserve_battle_end_event(XState.current, 1)
	if logic.heartsteel_exit_reason != "":
		XToast.show_text(logic.heartsteel_exit_reason)
	finished.emit(1)


## MV BattleManager.updateBattleEnd（rpg_managers.js 2696）：没逃跑且全灭时，可输就复活到 1 血、不可输去游戏结束，两种都不预约；
## 其余（胜利、逃跑）预约公共事件 1308「战斗结束变量清除」（清太极之力、查克拉、命运连锁、一护技能号等战斗变量，町甄纯真值回初值，
## 欠债减一）。单槽，覆盖战斗里留下的预约（同 $gameTemp.reserveCommonEvent）；回地图后 XMapScene 照常跑（地图事件跑完才轮到它）。
## 参照 tests/fixtures/battle_end_ce_oracle.json（GD5）。设 0 关掉＝重制原来不预约的样子
static var BATTLE_END_COMMON_EVENT := 1308

static func reserve_battle_end_event(s: XState, result: int) -> void:
	if BATTLE_END_COMMON_EVENT > 0 and s != null and result != 2:
		s.reserve_common_event(BATTLE_END_COMMON_EVENT)


## 逃跑失败：逃跑音效，消息窗两行「<队名>开始逃跑了！」「\.但是没有逃跑成功！」，等按键后这次行动结束（OTB endAction）
func _escape_failure() -> void:
	XSound.system(8)
	await message.run({"lines": [escape_text(), "\\." + str(XDB.system().terms.messages.escapeFailure)]})


## TextManager.escapeStart.format($gameParty.name())：出战 1 人时为其名字，否则 partyName「%1的队伍」
func escape_text() -> String:
	return str(XDB.system().terms.messages.escapeStart).replace("%1", XPreempt.party_name(logic.actors))


## 这位现在归自动选招（自动战斗或挂机，且能行动）
func _auto_turn(u) -> bool:
	return u is XActor and logic.can_move(u) and (logic.auto or XHangUp.is_active(XState.current))


## 轮到 u：敌人/自动/不能行动时直接决定；角色由玩家选。逃跑在这里处理，成功时结束战斗并返回 "escaped"。
func _command(u: XBattler):
	# 叠钢战守卫：一旦原挂机会话已停挂，绝不进入手动指令窗，立刻退场；仍在挂机中则直接走叠钢自动指令
	if logic.heartsteel_hangup:
		if _check_heartsteel_stop():
			return "heartsteel_exit"
		if u is XActor:
			return logic.auto_battle_action(u) if logic.can_move(u) else [null, null]
	# 天启篇烙印发作（不听指挥一回合）：排在挂机、场内自动、手动指令窗三条路之前，三条路同一个结果（稿第四节第 3 条；开关关着恒空）
	var fit := logic.brand_forced(u)
	if not fit.is_empty():
		return fit
	var auto_roar := XTianqiFukong.auto_roar_command(logic, u)  # T647（5.3 挂点 3）：受控且咆哮可用时自动放出解控并再动
	if not auto_roar.is_empty():
		return auto_roar
	if u is XActor and XTianqiElementEffects.pending_skip(logic, u):
		return logic.decide(u)  # 天启篇元素停手（T480）：这一位会被跳过，不开指令窗
	if _auto_turn(u) and XSmartAI.warm_begin(logic, u):
		while XSmartAI.warm_step():  # T900：启封智能选招的估伤分几帧算，免得一帧里算完顿一下
			await get_tree().process_frame
			if not is_inside_tree():  # T945：等帧时战斗界面被撤走，这一轮不再往下走
				XSmartAI.warm_drop()
				return "escaped"
			if not _auto_turn(u):  # T945：等帧时玩家关了自动／挂机，下面照手动走
				XSmartAI.warm_drop()
				break
	# 挂机中队员按自动战斗行动（Game_BattlerBase.isAutoBattle）
	if u is XActor and logic.can_move(u) and XHangUp.is_active(XState.current):
		# 技能顺序表／智能战斗AI（XBattleLogic.auto_battle_action）
		return logic.auto_battle_action(u)
	if not (u is XActor) or logic.auto or not logic.can_move(u) or XConfusion.confused(u):  # 混乱类状态：canInput 假，没有指令窗，直接普通攻击（自动战斗在上面先走）
		return logic.decide(u)
	_set_active(u)
	XSkinBattle.turn_cue(self, u)  # T096：新界面换人提示（旧金圈＋「某某 的回合」），只是画面
	while true:
		inputting = true
		var r = await _command_for(u)
		inputting = false
		if logic.auto or (r is String and r == "auto"):
			_close_windows()
			return logic.decide(u)
		if r is Array:
			return r
		if r is String and r == "tianqiSwap":
			_tianqi_swap_out = u  # 这次行动放弃，演出完再换（XBattleLogic.tianqi_swap）
			return [null, null]
		if r is String and r == "escape":
			_close_windows()
			if logic.try_escape():
				await _escape_success()
				return "escaped"
			await _escape_failure()
			return [null, null]
		# "back"：OTB 没有队伍指令窗，取消不回到上一人，重新显示指令
	return null


## 天启篇换人：换下的角色图与右侧状态行原地换成助力位的；换不了（这期间助力位倒下等）就什么也不做
var _tianqi_swap_out: XActor = null

func _tianqi_swap(out: XActor) -> void:
	_tianqi_swap_out = null
	var h := logic.tianqi_swap(out)
	if h == null:
		return
	await _play(logic.take_swap_logs())  # T086-a：五条悟离场无量空处消散
	await _tianqi_swap_view(out, h)
	await _play_after_swap(XTianqiQiling.take_swap(logic))


## 法宝浸染器灵（T599 R1）：换人引出的记录，等角色图换好再播
func _play_after_swap(logs: Array) -> void:
	if logs.is_empty():
		return
	for l in logs:
		l.erase("after_swap")
	await _play(logs)


## 换人的画面：out 的角色图与状态行原地换成 h 的（逻辑层已经对调好；手动换人、发作换人、自动换回共用）。
## rec 是逻辑层的 tianqi_swap 记录：forced（发作强制换下）、auto（自动换回）走 T182 演出——被换下的闪红淡出、上场的淡入、
## 日志报一句停一下，不弹对话框（挂机、自动战斗不卡）；没有记录（玩家自己点的）照旧对话框那句。记录的人没有图只换不演
func _tianqi_swap_view(out: XActor, h: XActor, rec := {}) -> void:
	if not sprites.has(out) or sprites.has(h):
		return
	var kind := XTianqiSwapView.kind_of(rec)
	if kind == "manual":
		_swap_sprite(out, h)
		_refresh_status()
		await message.run({"lines": ["%s退下，%s上场了！" % [out.display_name(), h.display_name()]]})
		return
	var old: XBattlerSprite = sprites[out]
	if kind == "forced":
		old.flash(Color(1, 0.3, 0.3))
	await _tween_alpha(old, 0.0, XTianqiSwapView.FADE_OUT_FRAMES)
	_swap_sprite(out, h)
	_refresh_status()
	var s: XBattlerSprite = sprites[h]
	s.modulate.a = 0.0
	_log_add(XTianqiSwapView.line(kind, out, h))
	await _tween_alpha(s, 1.0, XTianqiSwapView.FADE_IN_FRAMES)
	await _wait_frames(XTianqiSwapView.HOLD_FRAMES)


## 整个角色图（含状态图标等子节点）的不透明度在 frames 物理帧内线性变到 to（演出用；图被收掉了就停）
func _tween_alpha(node: CanvasItem, to: float, frames: int) -> void:
	var from := node.modulate.a
	for i in range(1, maxi(frames, 1) + 1):
		await get_tree().physics_frame
		if not is_instance_valid(node):
			return
		node.modulate.a = lerpf(from, to, float(i) / maxi(frames, 1))


## T182：助力位锁定一行（队伍面板下面）、变灰指令的原因（指令窗旁边）。都只读逻辑层（XTianqiSwapView）
var swap_lock_tag: PanelContainer
var cmd_reason_tag: PanelContainer


func _refresh_swap_lock() -> void:
	var text := XTianqiSwapView.hud_text(logic) if logic != null else ""
	if swap_lock_tag == null:
		if text == "" or ui == null:
			return
		swap_lock_tag = XTianqiSwapView.make_tag()
		if swap_lock_tag == null:
			return  # 发行空壳（天启篇脚本换成空壳）返回 null
		swap_lock_tag.name = "TianqiSwapLock"
		ui.add_child(swap_lock_tag)
	XTianqiSwapView.set_tag(swap_lock_tag, text)
	if text == "":
		return
	var r := party_rect()
	var w := swap_lock_tag.get_combined_minimum_size().x
	var right := _origin.x + BOX.x - w - 8  # 旧界面队伍面板右边伸出画面（HOME_X 1080＋宽 296），夹回画面里（T182 核查 P3-1）
	var top_left := Vector2(minf(r.end.x - w, right), r.end.y + 4) if r.size != Vector2.ZERO else Vector2(right, _origin.y + 8)
	swap_lock_tag.global_position = top_left


## 指令窗光标停在变灰、带原因的一项（现在只有助力位锁着时的「换人」）时，在指令窗下边写原因；别的项或关窗时收起
func _cmd_reason(opts: Array, i: int) -> void:
	var text := ""
	if i >= 0 and i < opts.size() and not bool(opts[i].get("enabled", true)):
		text = str(opts[i].get("reason", ""))
	elif i >= 0 and i < opts.size() and str(opts[i].key) == "attack":  # T979：攻击速度过 100% 时写当前打几套
		text = "".join(PackedStringArray(XTianqiAttackLine.card_rows(_active, opts[i].preview).map(func(r): return str(r[0]))))
	if cmd_reason_tag == null:
		if text == "" or ui == null:
			return
		cmd_reason_tag = XTianqiSwapView.make_tag(11)
		if cmd_reason_tag == null:
			return  # 发行空壳（天启篇脚本换成空壳）返回 null
		cmd_reason_tag.name = "CmdReason"
		ui.add_child(cmd_reason_tag)
	XTianqiSwapView.set_tag(cmd_reason_tag, text)
	if text == "" or cmd_win == null or not is_instance_valid(cmd_win):
		return
	var rect: Rect2 = (cmd_win.get_global_transform() * (cmd_win as XSkinBattleRing).drawn_rect()) if cmd_win is XSkinBattleRing else cmd_win.get_global_rect()
	var sz := cmd_reason_tag.get_combined_minimum_size()
	var p := Vector2(rect.get_center().x - sz.x / 2.0, rect.end.y + 6)
	var lo := _origin + Vector2(4, 4)
	var hi := _origin + BOX - sz - Vector2(4, 4)
	if p.y > hi.y:
		p.y = rect.position.y - sz.y - 6  # 下边放不下放上边
	cmd_reason_tag.global_position = Vector2(clampf(p.x, lo.x, maxf(lo.x, hi.x)), clampf(p.y, lo.y, maxf(lo.y, hi.y)))


## T086-a 胜利结算之前的还原钩子：逻辑层还原出战栏＋在场名单（XBattleLogic.tianqi_restore），画面把图和状态行换回发作之前的人，
## 胜利姿势、升级对照表才找得到他们。只换图不演出（还原演出归 T182）；先把旧图、旧状态行都取下来再建，同一个人前后换了位置也不会取错
func _tianqi_restore_view() -> void:
	var pairs := logic.tianqi_restore()
	if pairs.is_empty():
		return
	var olds := []
	for p in pairs:
		olds.append([sprites.get(p[0]), status_rows.get(p[0])])
	for p in pairs:
		sprites.erase(p[0])
		status_rows.erase(p[0])
	for k in pairs.size():
		if olds[k][0] != null and olds[k][1] != null:
			_swap_sprite_from(olds[k][0], olds[k][1], pairs[k][1])
	_refresh_status()


func _swap_sprite(out: XActor, h: XActor) -> void:
	var old: XBattlerSprite = sprites[out]
	var row: XSideStatus = status_rows[out]
	sprites.erase(out)
	status_rows.erase(out)
	_swap_sprite_from(old, row, h)


func _swap_sprite_from(old: XBattlerSprite, row: XSideStatus, h: XActor) -> void:
	var s := XBattlerSprite.new()
	field.add_child(s)
	field.move_child(s, old.get_index())  # 换上的人接替原来的绘制次序（站位交错时靠下的要画在上面）
	s.layout_mul = XBattleLayout.actor_mul(layout_solo())
	s.fixed_scale = XBattleLayout.actor_size(layout_solo())
	s.setup(h, ACTOR_SCALE * s.layout_mul)
	s.home = old.home
	s.position = old.home
	old.queue_free()
	sprites[h] = s
	var nr := XSkinBattle.side_status()  # 新界面 2B（关着同 XSideStatus.new()）
	nr.setup(h, logic.actors.find(h))
	row.get_parent().add_child(nr)
	row.get_parent().move_child(nr, row.get_index())
	nr.cell_pressed.connect(_open_status)
	row.queue_free()
	status_rows[h] = nr
	if party_fold != null and is_instance_valid(party_fold):
		party_fold.replaced(row.actor, h)  # T196：换上的人接替焦点、新行按折叠状态摆好
	if turn_marker != null and is_instance_valid(turn_marker):
		turn_marker.replaced(row.actor, h)


## 状态详情（installEquipmentStatusRuntime open('status')）：点右侧状态格打开。正式版打开时 BattleManager.update 整个停住、
## 激活的窗口失活，关掉再激活；重制的战斗由协程推进，只在等指令（inputting）时能打开，打开期间指令窗收不到按键与点击
## （面板吃掉输入），关掉后照旧。演出中点状态格不响应。
func _open_status(a: XActor) -> void:
	if not inputting or (status_panel != null and is_instance_valid(status_panel)):
		return
	var saved := []
	for w in [cmd_win, list_win]:
		if w != null and is_instance_valid(w) and w.active:
			w.active = false
			w.canvas.queue_redraw()
			saved.append(w)
	# 网页覆盖层在画布之上：单独一层 95，盖住地图的挂机图标、行动顺序条和提示（90），触屏按键（120）仍在上面
	var top := CanvasLayer.new()
	top.layer = 95
	add_child(top)
	status_panel = XSkinBattle.status_panel(top, logic.actors.filter(func(m): return m is XActor), a)  # 新界面 2B（关着同 XPartyStatusPanel.open）
	status_panel.closed.connect(func():
		status_panel = null
		top.queue_free()
		for w in saved:
			if is_instance_valid(w):
				w.active = true
				w.canvas.queue_redraw())


func _close_windows() -> void:
	for w in [cmd_win, list_win, mimic_win, yun_win, transfer_win]:
		if w and is_instance_valid(w):
			XSkinBattleMotion.dismiss(w)  # T096：新界面的环／列表淡出后再释放；其余同 queue_free
	cmd_win = null
	list_win = null
	mimic_win = null
	yun_win = null
	transfer_win = null
	_help()
	_cmd_reason([], -1)
	otb.clear_preview()


## 选指令时预览：自己下个回合的位置（技能速度＋OTB User Next Turn），以及选中目标的位移。
func _preview(a: XBattler, skill, targets: Array = []) -> void:
	if skill == null:
		otb.clear_preview()
		return
	var entries := []
	var cur_order := XXmasMountBattle.project(logic, logic.current_order)  # T802 R1 P3-4：预览位按 OTB 条同一套投影排（灵影、平安夜先手）
	var next_order := XXmasMountBattle.project(logic, logic.next_order, 1)
	if not XBattleLogic.is_item(skill):
		entries.append([a, "n", next_order, int(skill.get("speed", 0)) + XBattleLogic._note_int(skill, "OTB User Next Turn") + XXuanBattle.manual_first_shift(logic, a, skill), logic._speed])
	var cur := XBattleLogic._note_int(skill, "OTB Target Current Turn")
	var nxt := XBattleLogic._note_int(skill, "OTB Target Next Turn")
	nxt += XBattleLogic.agi_convert_shift(skill)  # 敏捷增益 +1、减益 −1（O-219）
	var follow := XBattleLogic._note_int(skill, "OTB Target Follow Turn")
	for t in targets:
		if logic._speed.get(t, 0.0) == INF:
			continue
		var c := cur + (follow if logic.current_order.has(t) else 0)
		var n := nxt + (0 if logic.current_order.has(t) else follow)
		entries.append([t, "c", cur_order, c, logic._speed])
		entries.append([t, "n", next_order, n, logic._speed])
	otb.set_preview(entries)


## 指令（Window_ActorCommand＋OTB）：攻击（YEP_WeaponUnleash：替换后的技能与名字）、加入的技能类型（按编号；CP_MagicWeapon 不列 3～6，没有该类技能也列出；
## 渡鸦／宿傩／饿狼照 XActorModules.battle_skill_types 固定几栏）、
## 防御、物品、逃跑（OTB Escape Actor Window：总是列出，不能逃时灰显）；云裳的天衣指令（XYunshang.command_entries）；魔族再加「血契：开／关」。
func _command_entries(a: XActor) -> Array:
	var terms: Array = XDB.system().terms.commands
	var atk := XTianqiReid.command_attack(logic, a)
	var grd := XDB.rec("Skills", XBattleLogic.GUARD_SKILL)
	var opts := [{"text": XTianqiReid.command_text(a, atk), "key": "attack", "enabled": logic.can_use(a, atk), "preview": atk}]
	var stypes: Array = XDB.system().skillTypes
	var forced = XActorModules.battle_skill_types(a)  # 渡鸦／宿傩／饿狼 addSkillCommands 包装：固定几栏、照次序
	if XTusu.bound_tusu(a):
		forced = []  # 屠苏 addSkillCommands 包装：武具态只有一栏「易武」（技能类型 1）
		opts.append({"text": "易武", "key": "stype:1"})
	var have := _stype_have(a, forced == [])  # T215：天启篇某类技能一个都没有就不列
	if forced != null:
		for t in forced:
			if have.is_empty() or have.has(int(t)):
				opts.append({"text": str(stypes[int(t)]), "key": "stype:%d" % int(t)})
	var added := a.traits_set(XBattler.TRAIT_STYPE_ADD) if forced == null else []
	added.sort()
	for t in added:
		if not [3, 4, 5, 6].has(int(t)) and int(t) < stypes.size() and (have.is_empty() or have.has(int(t))):
			opts.append({"text": str(stypes[int(t)]), "key": "stype:%d" % int(t)})
	opts.append({"text": str(terms[3]), "key": "guard", "enabled": logic.can_use(a, grd), "preview": grd})
	opts.append({"text": str(terms[4]), "key": "item"})
	var swap_opt := XTianqiSwapView.command_entry(logic, a)  # 天启篇：和助力位换（用掉这次行动）；T182 助力位锁着时变灰带原因
	if not swap_opt.is_empty():
		opts.append(swap_opt)
	opts.append({"text": str(terms[1]), "key": "escape", "enabled": logic.can_escape})
	opts = XTusu.command_entries(logic, a, opts)  # 屠苏 makeCommandList 包装：持武者技能栏去重；武具态插「武相支援」、防御改「待命」
	opts.append_array(XXuanBattle.command_entries(logic, a))  # 璇 makeCommandList 包装：附身时「回身」
	opts.append_array(XYunshang.command_entries(a))  # 云裳 makeCommandList 包装（种族之前装）：赠行、放行、裁身、收袖、七曜元素
	# installNativeRaceRuntime makeCommandList 包装：魔族在最后加「血契：开／关」
	var blood := XRaceBattle.blood_command_text(a)
	if blood != "":
		opts.append({"text": blood, "key": "raceBlood"})
	return opts


## T215（Kyo 11-18「渡鸦为什么会有其他」「所有角色统一，某类技能一个都没有时不显示该指令」）：
## 原版 addSkillCommands 不看有没有技能，渡鸦／宿傩／饿狼／云裳写死 [魔法,战技,其他] 全列。天启篇改成：该类下点开列表里一个技能都没有就不列。
## 「有没有」照点开列表用的那份：logic.battle_skills(a)（Window_BattleSkill 的 actor.skills()：含装备、状态给的，含冷却／魔法不足灰显的）按 stypeId 分。
## 返回有技能的类型集合；开关关、不是天启篇、屠苏武具态（固定「易武」）返回空数组＝不过滤。回退：HIDE_EMPTY_STYPE = false
static var HIDE_EMPTY_STYPE := true


func _stype_have(a: XActor, bound_tusu: bool) -> Array:
	if not HIDE_EMPTY_STYPE or bound_tusu or not XTianqi.active(XState.current):  # 天启篇存档；不用 XTianqiBase.on（还挂着默认关的 PHASE4 总开关，用了等于没生效）
		return []
	var out := []
	for sk in logic.battle_skills(a):
		var t := int(sk.get("stypeId", 0))
		if not out.has(t):
			out.append(t)
	if out.is_empty():
		out.append(-1)  # 一个技能都没有：全不列（非空数组才表示「要过滤」）
	return out


## 右侧队伍面板（各行连同新皮肤的面板底）合起来的范围（画面坐标；没有行为空）
func party_rect() -> Rect2:
	if party_fold != null and is_instance_valid(party_fold):
		return party_fold.panel_global_rect()  # T196：栏头＋现在露出的行（收起时只一行）
	var r := Rect2()
	for row in status_rows.values():
		if not (row is Control):
			continue
		for c in (row as Control).get_parent().get_children():
			if c is Control and (c as Control).is_visible_in_tree():
				var g := (c as Control).get_global_rect()
				r = g if r.size == Vector2.ZERO else r.merge(g)
		break
	return r


## Olivia updatePosition：x = 角色 x + 图宽/2（64/2），y = 角色 y − 图高（64）；再收在画面内。列表另加 (16, 16)。
func _place_near_actor(w: XBattleList, a: XActor, offset := Vector2.ZERO) -> void:
	var s: XBattlerSprite = sprites[a]
	if w.has_method("place_for_actor"):  # 新界面 2A：指令环、新列表自己按角色摆（XSkinBattleRing／XSkinBattleSkillList）
		if w is XSkinBattleRing and BIG_MAKE_ROOM and BIG_RING_COMPACT and (w as XSkinBattleRing).entries.size() > 6 and big_body_rect(a).has_area():
			(w as XSkinBattleRing).compact = true  # T208：大型变身 7 项起的环不放大（跟 6 项的米拉黑龙一样大）
			(w as XSkinBattleRing).relayout()
		w.place_for_actor(s.position, BOX)
		if w is XSkinBattleRing and XSkinBattleRing.fixed_corner() and not XUiSkin.TOUCH_RING_FIXED:
			_ring_follow(w as XSkinBattleRing, s.position)  # T126／D171：触屏也跟着角色（环自己的 fixed_corner 还认 TOUCH_V2，这里改摆）
		w.position += _origin
		if w is XSkinBattleRing:
			(w as XSkinBattleRing).push_below(boss_info_rect(), _origin.y + BOX.y - XSkinBattleRing.MARGIN)  # T190：任何项数的指令环都不压首领信息区（不相交就不动）
		if w is XSkinBattleRing and XUiSkin.TOUCH_V2 and XUiSkin.touch():
			XSkin4A.avoid_touch_keys(w, _origin.x + XSkinBattleRing.MARGIN)  # 新界面 4A：触屏指令环（固定右下或跟着角色）让开 A／B 键组
			var ring := w as XSkinBattleRing
			var dr := ring.get_global_transform() * ring.drawn_rect()
			XSkin4A.avoid_rect(w, dr, party_rect(), _origin.x + XSkinBattleRing.MARGIN)  # 再让开右上队伍面板（5 人出战时面板高到环顶）
		make_room_for_big(w, a)  # T208：大型变身行动时让开身体（普通大小角色不动）
		return
	var p := XPartyFormation.window_anchor(s.position + Vector2(32, -64))
	w.place(minf(BOX.x - w.size.x, p.x) + offset.x, minf(BOX.y - w.size.y, p.y) + offset.y)
	w.position += _origin


## ---- T208 大型变身行动时指令菜单让开身体 ----
## Kyo 11-18「战斗中指令栏会挡住大型精灵」→「指令栏按A」：米拉黑龙、渡鸦神话等按 BIG_FORM_H 放大的形态行动时，
## 指令环（连同上方「某某的行动」）和战技／物品列表若压到它的身体可见框：
## ① 外侧：整块往左挪到右边离身体 BIG_ROOM_GAP（上下不动；压到左下行动顺序条再抬到条上方；指令环压首领信息区就往下挪）；
##    指令环见 RING_BESIDE（R2：压队友也留在身边，左边不行试右边）；
##    列表另让开首领信息区（顶边压到它下沿以下，放不下就减行数滚动）；挪完出屏、压身体、行动顺序条或首领信息区，
##    或（只看指令环；列表照原摆法本来就盖前排）压到别的队友、队伍面板，就改 ②；
## ② 画面下方中间：贴画面底、横向居中，压到行动顺序条就往右让开（再压身体就贴身体左边、抬到条上方）；②也不行就按 ① 的位置。
## 普通大小角色（不压身体）一步也不挪，位置同 T208 前逐像素一样。只是画面。
## 回退：BIG_MAKE_ROOM = false（菜单照旧贴着角色摆，会压龙身）。
static var BIG_MAKE_ROOM := true
## R2（Kyo 11-18「指令环位置不行。我还是要在精灵身边。哪怕挡一下别的角色」）：指令环只躲自己的身体——贴身体左边，
## 左边出屏／压首领信息区挪不开时贴右边；压前排队友不再算放不下，两侧都不行才用 ② 下方中间。回退：false＝R1（压队友就落下方中间）
static var RING_BESIDE := true
## T208（Kyo 11-18「渡鸦那个怎么这么大。米拉的挺合适的」）：渡鸦神话 7 项（多「其他」）走 T190 七项排法，半径被放大到相邻两项竖向 ≥34，
## 环高约 330；大型变身改用紧凑排法（XSkinBattleRing.compact：半径同 6 项、各项竖向等距 34）。回退：false
static var BIG_RING_COMPACT := true
## T215（T208 核查 P2-1）：boss_info_rect 在血弧显示首领时把血条矩形并进 300 宽的弧区。回退：false
static var BOSS_INFO_MERGE_BAR := true
const BIG_ROOM_GAP := 8.0
## 指令环选中项放大（1.2 倍）、弦星描边的余量
const BIG_ROOM_PAD := 6.0


## a 若正以大型变身（外观键含 XBattleLayout.BIG_FORM_KEYS，且 BIG_FORM_H 比普通身高大）出现，返回其身体可见框（原版坐标）；否则空矩形
func big_body_rect(a: XBattler) -> Rect2:
	var s: XBattlerSprite = sprites.get(a)
	if s == null or not is_instance_valid(s) or XBattleLayout.BIG_FORM_H <= XBattleLayout.TARGET_RANGE.y:
		return Rect2()
	var key := str(s._look_key)
	if not XBattleLayout.BIG_FORM_KEYS.any(func(k): return key.contains(k)):
		return Rect2()
	return body_rect(s)


## 精灵身体可见框（原版坐标）：脚底居中、宽 width()、高 height()（同选择光标、专项 _body）
static func body_rect(s: XBattlerSprite) -> Rect2:
	return Rect2(s.position + Vector2(s.body_center_x() - s.width() / 2.0, -s.height()), Vector2(s.width(), s.height()))


## 菜单实际画出来的范围（原版坐标）：指令环＝各项＋「某某的行动」（加放大余量），列表＝整块
func menu_rect(w: Control) -> Rect2:
	if w is XSkinBattleRing:
		var ring := w as XSkinBattleRing
		var r := Rect2()
		for it: Rect2 in ring.item_rects():
			r = it if not r.has_area() else r.merge(it)
		return Rect2(ring.position - _origin + r.position, r.size).grow(BIG_ROOM_PAD)
	return Rect2(w.position - _origin, w.size)


## T208：w（指令环或战技／物品列表，已按普通摆法摆好、ui 坐标）压到大型变身的身体时挪开（见上）
func make_room_for_big(w: Control, a: XActor) -> void:
	if not BIG_MAKE_ROOM or w == null:
		return
	var body := big_body_rect(a)
	if not body.has_area() or not menu_rect(w).intersects(body):
		return
	var keep := w.position
	var keep_rows: int = (w as XSkinBattleSkillList).rows if w is XSkinBattleSkillList else 0  # T215：回退别的摆法时恢复（P3-1）
	_hug_center = false
	if w is XSkinBattleRing and RING_BESIDE:
		body = ring_hug_rect(a, body)  # R4：指令环贴身体主体（渡鸦神话＝斗篷躯干），竖向对躯干中段
	_beside_body(w, body)
	if _room_ok(w, a, body, true):
		return
	var outer := w.position
	var outer_rows: int = (w as XSkinBattleSkillList).rows if w is XSkinBattleSkillList else 0
	if w is XSkinBattleRing and RING_BESIDE:
		w.position = keep
		_beside_body(w, body, true)  # R2：左边放不下再贴身体右边
		if _room_ok(w, a, body, true):
			return
	w.position = keep
	if keep_rows > 0:
		(w as XSkinBattleSkillList).set_rows(keep_rows)  # T215 P3-1：_beside_body 缩过的行数先还原，下方中间那档按原行数摆
	_place_bottom_center(w, body)
	if _room_ok(w, a, body, false):
		return
	w.position = outer  # 都不行（极少：画面太窄）：至少不压身体
	if outer_rows > 0:
		(w as XSkinBattleSkillList).set_rows(outer_rows)


## 整块往左挪到右边离身体 BIG_ROOM_GAP；压到行动顺序条就抬到条上方。
## 列表（协调预筛 P1-1：挪到画面中间后表头被首领信息区的「详情」胶囊盖住）另要让开首领信息区：顶边压到它下沿以下，
## 底边再碰行动顺序条（或画面底）就减行数滚动（XSkinBattleSkillList.fit_rows）
## R2 指令环（right＝贴身体右边）：压到首领信息区就往下挪到它下沿以下（再碰行动顺序条、出屏由 _room_ok 判不行）
func _beside_body(w: Control, body: Rect2, right := false) -> void:
	if right:
		w.position.x += body.end.x + BIG_ROOM_GAP - menu_rect(w).position.x
	else:
		w.position.x -= menu_rect(w).end.x - (body.position.x - BIG_ROOM_GAP)
	var otb := XSkinOTBBar.occupied_rect()
	if menu_rect(w).intersects(otb):
		w.position.y -= menu_rect(w).end.y - (otb.position.y - XSkinBattleSkillList.OTB_GAP)
	if w is XSkinBattleRing and RING_BESIDE:
		if _hug_center:
			w.position.y += body.get_center().y - (w as XSkinBattleRing).ring_center().y + _origin.y  # R4：环心对躯干中段
			var mo := menu_rect(w)
			if mo.intersects(otb):
				w.position.y -= mo.end.y - (otb.position.y - XSkinBattleSkillList.OTB_GAP)
		var z := _boss_zone()
		var need := 0.0
		for r: Rect2 in ring_item_rects(w as XSkinBattleRing):   # R4：逐项看（不拿整环外框），环顶那两项在头侧时不被弧左边那一截连累
			if z.has_area() and r.intersects(z):
				need = maxf(need, z.end.y + BIG_ROOM_GAP - r.position.y)
		w.position.y += need
	if w is XSkinBattleSkillList:
		var zone := _boss_zone()
		if zone.has_area() and menu_rect(w).intersects(zone):
			w.position.y += zone.end.y + BIG_ROOM_GAP - menu_rect(w).position.y
			var m := menu_rect(w)
			var floor_y := BOX.y - XSkinBattleRing.MARGIN
			if Rect2(m.position.x, m.position.y, m.size.x, BOX.y).intersects(otb):
				floor_y = otb.position.y - XSkinBattleSkillList.OTB_GAP
			(w as XSkinBattleSkillList).fit_rows(floor_y - m.position.y)


## T208 R4（Kyo 11-18「这个指令环感觉都不是渡鸦的指令环」）：渡鸦神话的外框含左伸的镰刀和右展的翅膀，按外框贴身时环离斗篷躯干
## 七八十像素、弧心正好包着前排两个小队友。各形态的身体主体（占外框的比例：x、y、宽、高，量自 200 档待机图），指令环贴它的左沿、
## 环心对它的竖向中段；允许压住镰刀杆、斗篷和翅膀外沿，不压脸（兜帽 x 约 0.35～0.56）。没列的形态（米拉黑龙）照外框、竖向照常（环心＝脚底上 32）
const BIG_CORE := {"RavenMythic": Rect2(0.316, 0.15, 0.37, 0.78)}
## R4 开关：false＝回 R3（贴外框）
static var RING_HUG_CORE := true
var _hug_center := false


## 指令环要贴的身体框：列在 BIG_CORE 的形态按比例取主体（并让 _beside_body 把环心对它的竖向中段），其余＝外框
func ring_hug_rect(a: XBattler, body: Rect2) -> Rect2:
	_hug_center = false
	var s: XBattlerSprite = sprites.get(a)
	if not RING_HUG_CORE or s == null:
		return body
	var key := str(s._look_key)
	for k in BIG_CORE:
		if key.contains(k):
			var f: Rect2 = BIG_CORE[k]
			_hug_center = true
			return Rect2(body.position + body.size * f.position, body.size * f.size)
	return body


## 指令环各项与「某某的行动」的矩形（原版坐标，加放大余量）
## T267 伤害统计要让的战斗窗口（战斗画面坐标）：指令环各项（不加放大余量）＋原因条、战技／魔法／物品列表、说明卡、其余选择窗
func record_window_rects() -> Array:
	var out := []
	if cmd_win != null and is_instance_valid(cmd_win) and cmd_win.is_visible_in_tree():
		if cmd_win is XSkinBattleRing:
			var ring := cmd_win as XSkinBattleRing
			for r: Rect2 in ring.item_rects():   # 项框上下各收 6：框比字高（圆钮余量），按看得见的字算（稿：6 项环「逃跑」下沿约 671）
				out.append(Rect2(ring.position - _origin + r.position, r.size).grow_individual(0, -6, 0, -6))
		else:
			out.append(menu_rect(cmd_win))
	if cmd_reason_tag != null and is_instance_valid(cmd_reason_tag) and cmd_reason_tag.is_visible_in_tree():
		out.append(Rect2(cmd_reason_tag.global_position - _origin, cmd_reason_tag.size))
	for w in [list_win, mimic_win, yun_win, transfer_win]:
		if w != null and is_instance_valid(w) and w.is_visible_in_tree():
			out.append(menu_rect(w))
	if help_card != null and is_instance_valid(help_card) and help_card.is_visible_in_tree():
		out.append(Rect2(help_card.global_position - _origin, help_card.size))
	return out


func ring_item_rects(ring: XSkinBattleRing) -> Array:
	return ring.item_rects().map(func(r: Rect2): return Rect2(ring.position - _origin + r.position, r.size).grow(BIG_ROOM_PAD))


## 首领信息区（原版坐标；没有为空）
func _boss_zone() -> Rect2:
	var zone := boss_info_rect()
	return Rect2(zone.position - _origin, zone.size) if zone.has_area() else Rect2()


## 画面下方中间：菜单画出来的范围横向居中、底边离画面底 MARGIN；压到行动顺序条就往右让开；
## 往右让开又压到身体（大型变身站前排、身体伸到画面中间）就贴身体左边、抬到条上方
func _place_bottom_center(w: Control, body: Rect2) -> void:
	var m := menu_rect(w)
	var mg := XSkinBattleRing.MARGIN
	w.position += Vector2(BOX.x / 2.0 - m.get_center().x, BOX.y - mg - m.end.y)
	var otb := XSkinOTBBar.occupied_rect()
	m = menu_rect(w)
	if m.intersects(otb):
		w.position.x += otb.end.x + mg - m.position.x
	if menu_rect(w).intersects(body):
		_beside_body(w, body)


## 挪完的位置能不能用：不出屏、不压身体、不压行动顺序条；列表两档、指令环外侧那档不压首领信息区；指令环外侧另不压队伍面板、别的队友
func _room_ok(w: Control, a: XActor, body: Rect2, outer: bool) -> bool:
	var m := menu_rect(w)
	var screen := Rect2(Vector2.ZERO, BOX).grow(0.5)
	if not screen.encloses(m) or m.intersects(body) or m.intersects(XSkinOTBBar.occupied_rect()):
		return false
	var zone := _boss_zone()
	if w is XSkinBattleRing and RING_BESIDE:
		if outer and zone.has_area() and ring_item_rects(w as XSkinBattleRing).any(func(r): return r.intersects(zone)):
			return false
	elif (outer or w is XSkinBattleSkillList) and zone.has_area() and m.intersects(zone):
		return false  # 列表两档都要让开首领信息区（P1-1）
	if not outer or not (w is XSkinBattleRing):
		return true  # 列表不查队友、队伍面板（照原摆法本来就盖前排）
	var pr := party_rect()
	if pr.has_area() and m.intersects(Rect2(pr.position - _origin, pr.size)):
		return false
	if RING_BESIDE:
		return true  # R2（Kyo 11-18「我还是要在精灵身边。哪怕挡一下别的角色」）：压队友可以
	for o in logic.actors:
		if o == a or not sprites.has(o) or not (sprites[o] as XBattlerSprite).visible:
			continue
		if m.intersects(body_rect(sprites[o]).grow(-6.0)):
			return false
	return true


## 首领信息区（顶上血弧的名字、血量、详情／状态胶囊、弱抗行）的矩形，ui 坐标（已加 _origin）；没有首领信息返回空矩形（T190）
func boss_info_rect() -> Rect2:
	if boss_panel == null or not is_instance_valid(boss_panel) or not boss_panel is XSkinBossStatus:
		return Rect2()
	var bp := boss_panel as XSkinBossStatus
	var bar_r := Rect2(bp.position + bp.bar.position, bp.bar.size)
	if not bp.arc_shows_boss():
		return bar_r if bp.visible else Rect2()
	var x0 := _origin.x + XSkinBossArc.CENTER.x - 150.0
	var y0 := _origin.y + XSkinBossArc.NAME_Y - 6.0
	var arc := Rect2(x0, y0, 300.0, maxf(bar_r.end.y - y0, 0.0))
	if BOSS_INFO_MERGE_BAR and bar_r.has_area():
		arc = arc.merge(bar_r)  # T215（T208 核查 P2-1）：首领信息区长时条比 300 宽，并进来，环不压右侧详情按钮
	return arc


## 指令环跟着角色摆（同 XSkinBattleRing.place_for_actor 不固定右下那一支）：环心＝脚底＋OFFSET，整环收在画面里
func _ring_follow(ring: XSkinBattleRing, feet: Vector2) -> void:
	var m := XSkinBattleRing.MARGIN
	var p := feet + XSkinBattleRing.OFFSET - ring.center
	p.x = clampf(p.x, m, maxf(m, BOX.x - ring.size.x - m))
	p.y = clampf(p.y, m, maxf(m, BOX.y - ring.size.y - m))
	ring.position = p


func _command_for(a: XActor):
	var opts := _command_entries(a)
	var last_index := initial_command_index(a, opts)
	while true:
		_close_windows()
		cmd_win = XSkinBattle.command(ui, opts, CMD_W, a)  # 新界面 2A：开着新皮肤是指令环，关着同 XBattleList.create
		cmd_win.cancel_enabled = false
		cmd_win.index_changed.connect(func(i): _preview(a, opts[i].get("preview") if i >= 0 else null); _cmd_reason(opts, i))
		cmd_win.chosen.connect(func(i): _picked.emit(opts[i].key))
		cmd_win.select(last_index)
		_place_near_actor(cmd_win, a)
		_cmd_reason(opts, cmd_win.index)  # T182：摆好位置再放原因条（select 时窗还没摆）
		var pick = await _picked
		last_index = cmd_win.index if cmd_win else 0
		if pick is String and pick == "auto":
			return "auto"
		if pick is String and pick not in ["back", "cancel"]:
			a.last_command = pick if XConfig.flag("commandRemember") else ""
		if pick is String and pick.begins_with("stype:"):
			cmd_win.active = false
			var action = await _pick_action_list(a, logic.battle_skills(a).filter(func(x): return XTusu.battle_listed(a, x, int(pick.substr(6)))), false)  # 屠苏 Window_BattleSkill.includes 包装
			if logic.auto:
				return "auto"
			if action is Array:
				return action
			continue
		match pick:
			"attack":
				var atk := XTianqiReid.command_attack(logic, a)  # YEP_WeaponUnleash commandAttack：attackSkillId
				var t = await _pick_target(atk, a, false)
				if logic.auto:
					return "auto"
				if t != null:
					return [atk, t]
			"guard":
				return [XDB.rec("Skills", XBattleLogic.GUARD_SKILL), null]
			"xuanReturn":
				return [XDB.rec("Skills", XTusuXuan.skill_id(XXuanBattle.XUAN, "return")), a]
			"tusuSupport":
				# 屠苏 codexTusuSupport 处理器：用当前武相的支援（不能用时重画指令窗）；选目标取消回指令窗（onEnemyCancel／onActorCancel 包装）
				var sk := XTusu.support_skill(a)
				if sk.is_empty() or not logic.can_use(a, sk):
					opts = _command_entries(a)
					continue
				a.last_battle_skill = int(sk.id)
				cmd_win.active = false
				var t = await _pick_target(sk, a)
				if logic.auto:
					return "auto"
				if t != null:
					return [sk, t]
			"raceBlood":
				# 原版处理器：切换后 setup(actor) 重画指令窗再激活（光标照 selectLast：记忆指令开时停在血契，否则回第一项）
				XRace.toggle_blood(logic.state, a)
				opts = _command_entries(a)
				last_index = initial_command_index(a, opts)
			"yunSleeve", "yunRelease":
				# 原版处理器：切换收袖／放行后 setup(actor) 重画指令窗（光标照 selectLast）
				if pick == "yunSleeve":
					XYunshang.sleeve[a] = not bool(XYunshang.sleeve.get(a, false))
				else:
					XYunshang.release(logic, a)
				opts = _command_entries(a)
				last_index = initial_command_index(a, opts)
			"yunGift", "yunCut", "yunElement":
				cmd_win.active = false
				if await _yun_command(a, pick):
					opts = _command_entries(a)
					last_index = initial_command_index(a, opts)
				if logic.auto:
					return "auto"
			"escape":
				return "escape"
			"tianqiSwap":
				return "tianqiSwap"
			"item":
				cmd_win.active = false
				var action = await _pick_action_list(a, battle_item_order(logic.state, logic.battle_items()), true)
				if logic.auto:
					return "auto"
				if action is Array:
					return action
			"back", "cancel":
				return "back"
	return null


## 目标取消后返回刚才的技能/物品列表；再次取消才回指令（MV onEnemyCancel/onActorCancel）。
func _pick_action_list(a: XActor, entries: Array, items: bool):
	var index := initial_action_index(a, entries, items)
	while not logic.auto:
		var entry = await _pick_from_list(a, entries, items, index)
		if not entry is Dictionary or logic.auto:
			return null
		index = entries.find(entry)
		# 异化百相 onSkillOk 包装（Workshop:34）：切换仿形先开选仿形窗，取消回技能列表（不记选择）；选定后照原 onSkillOk 继续
		var mimic := not items and int(entry.id) == XAlienBattle.switch_id()
		if mimic:
			var pick = await _pick_mimic(a)
			if logic.auto:
				return null
			if pick == null:
				continue
			XAlienBattle.choose_mimic(a, pick)
		# 云裳 onSkillOk 包装（异化之内）：收针先选觉醒者，没醒的换锦先选自己的状态；取消回技能列表
		var yun := {}
		if not items and int(entry.id) == XYunshang.GATHER:
			var t = await _yun_pick(XYunshang.gather_rows(logic))
			if logic.auto:
				return null
			if t == null:
				continue
			yun.gather = t.target
		if not items and XYunshang.exchange_needs_pick(a, entry):
			var m = await _yun_pick(XYunshang.exchange_rows(a, false))
			if logic.auto:
				return null
			if m == null:
				continue
			yun.mine = int(m.id)
		# Scene_Battle.onSkillOk/onItemOk：先记选择，再选目标；取消目标也保留。
		if items:
			logic.state.last_item = int(entry.id)
		else:
			a.last_battle_skill = int(entry.id)
		var target = await _pick_target(entry, a)
		while target is XEnemy and yun.has("mine"):
			# 云裳 onEnemyOk 包装：选完敌人再选它的状态；取消回选敌
			var th = await _yun_pick(XYunshang.exchange_rows(target, true))
			if logic.auto:
				return null
			if th != null:
				yun.theirs = int(th.id)
				break
			target = await _pick_target(entry, a)
		if target != null:
			if yun.has("gather"):
				XYunshang.wake_target = yun.gather  # action._yunWakeTarget
			if yun.has("mine"):
				XYunshang.exchange_pick = [yun.mine, int(yun.get("theirs", 0))]  # action._yunExchangeSelf／_yunExchangeEnemy
			return [entry, target]
		XGuyu.transfer_mode = "give"  # 谷雨 onActorCancel 包装：回技能列表（原版选择记在这次输入的行动上，下次选转移重新开窗）
		XGuyu.transfer_ratio = 0.5
		if mimic:
			XAlienBattle.choose_mimic(a, 0)  # 原版选择记在这次输入的行动上，取消后不会带到别的回合
	return null


## 云裳指令窗的三项选择（第 535 行处理器）：赠行选人→免费赠 2 次；裁身选一项（觉醒选两项）→Y.cut；七曜选元素。
## 选完返回真（原版 setup(actor) 重画指令窗）；任何一步取消返回假（只把指令窗激活回来，选过的作废）
func _yun_command(a: XActor, key: String) -> bool:
	match key:
		"yunGift":
			var r = await _yun_pick(XYunshang.gift_rows(logic, a))
			if r == null:
				return false
			XYunshang.free_gift(logic, a, r.target)
		"yunCut":
			var chosen := []
			while true:
				var r = await _yun_pick(XYunshang.cut_rows(chosen))
				if r == null:
					return false
				chosen.append(int(r.id))
				if not (XYunshang.awake(a) and chosen.size() < 2):
					break
			XYunshang.cut(a, chosen)
		"yunElement":
			var r = await _yun_pick(XYunshang.element_rows(a))
			if r == null:
				return false
			XYunshang.setting(a).element = int(r.id)
			XYunshang.element_round[a] = XYunshang.round
	return true


## 开一个云裳选择窗（XYunChoicesWindow），返回选中的那一行（Dictionary）；取消返回 null
func _yun_pick(rows: Array):
	yun_win = XYunChoicesWindow.for_rows(ui, rows)
	yun_win.position += _origin
	var w := yun_win
	w.chosen.connect(func(i): _picked.emit(w.entries[i]))
	w.cancelled.connect(func(): _picked.emit("cancel"))
	var r = await _picked
	if is_instance_valid(w):
		w.queue_free()
	if yun_win == w:
		yun_win = null
	return r if r is Dictionary else null


## 异化百相的选仿形窗（Window_AlienMimic）：列出仿形记录，当前仿形不可选。返回选中的技能号，取消返回 null
func _pick_mimic(a: XActor):
	var d = XAlienBattle.locked(a)
	if d == null:
		return null
	mimic_win = XAlienMimicWindow.for_records(ui, d.get("observed", []), int(d.get("selected", 0)))
	mimic_win.position += _origin
	var w := mimic_win
	w.chosen.connect(func(i): _picked.emit(int(w.ids[i])))
	w.cancelled.connect(func(): _picked.emit("cancel"))
	var r = await _picked
	if is_instance_valid(w):
		w.queue_free()
	mimic_win = null
	return r if r is int else null


func initial_command_index(a: XActor, entries: Array) -> int:
	if not XConfig.flag("commandRemember"):
		return 0
	var key := a.last_command
	if key.begins_with("stype:"):
		var skill := XDB.rec("Skills", a.last_battle_skill)
		if not skill.is_empty():
			key = "stype:%d" % int(skill.stypeId)
	var i := entries.find_custom(func(e): return str(e.key) == key)
	if i < 0 and a.last_command.begins_with("stype:"):
		i = entries.find_custom(func(e): return str(e.key).begins_with("stype:"))
	return maxi(0, i)


func initial_action_index(a: XActor, entries: Array, items: bool) -> int:
	var id := logic.state.last_item if items else a.last_battle_skill
	return maxi(0, entries.find_custom(func(e): return int(e.id) == id))


## Window_BattleItem 的列表：$gameParty.canUse 的物品（battle_items，按 ID）再经 Window_ItemList.makeItemList 的
## Star_ItemTop／Star_ShopOnekey 改写——与物品页共用 XItemMarks.apply_list（置顶的逐个移到最前）。
## 不走 Codex 装备检索排序（只在物品页、装备页），不画 NEW、不记看过（见 XItemRow）。返回原记录（行动与战斗记录用原名）。
static func battle_item_order(s: XState, items: Array) -> Array:
	return XItemMarks.apply_list(s, items.map(func(r): return {"rec": r, "item": r})).map(func(d): return d.item)


## 技能/物品列表的一行：技能右侧照 YEP 消耗（TP 图标 1268 色 29、MP 图标 1269 色 23，字号 20）；
## 冷却「nCD」色 6、预热「nWU」色 4（图标 1045）。
## 物品：名字带「[锁定]」「[置顶]」标记（XItemMarks.decorate，O-030 只画在列表里），名字宽扣「×0,000」（YEP numberWidth），
## 右侧「×数量」千分位、字号 20（YEP_CoreEngine drawItemNumber）。
func _list_entry(a: XActor, e: Dictionary, items: bool) -> Dictionary:
	if items:
		return item_list_row(logic.state, e, logic.can_use(a, e))
	var row := {"text": str(e.name), "icon": int(e.get("iconIndex", 0)), "enabled": logic.can_use(a, e), "costs": []}
	var pre := XTianqiSkillText.prefix(a, int(e.id), str(e.name))   # T886：13 级的技能名前加「极限·」
	if pre != "":
		if XSkinBattle.on():
			row.prefix = pre
		else:
			row.text = pre + row.text
	var wu := int(ceilf(float(a.warmups.get(int(e.id), 0))))
	var cd := int(ceilf(float(a.cooldowns.get(int(e.id), 0))))
	if wu > 0:
		row.costs = [{"text": "%dWU" % wu, "color": XUI.text_color(4), "icon": 1045}]
	elif cd > 0:
		row.costs = [{"text": "%dCD" % cd, "color": XUI.text_color(6), "icon": 1045}]
	else:
		row.costs = XBattleLogic.item_cost_rows(e)
		var c := logic.skill_cost(a, e)
		var burn := XTianqiWeakB5B.hp_cost_info(logic, a, e)  # 弱者专属词条 莉娜「燃血」（T906／T910）：余烬里额外（或替代）付生命
		if bool(burn.replace_mp):
			c = {"mp": 0, "tp": c.tp}
		if c.tp > 0:
			row.costs.append({"text": "%sTP" % XMenu._group(c.tp), "color": XUI.text_color(29), "icon": 1268})
		if c.mp > 0:
			row.costs.append({"text": "%sMP" % XXiyouNumber.grouped(c.mp), "color": XUI.text_color(23), "icon": 1269})
		var hp := XBattleLogic.skill_hp_cost(a, e) + int(burn.hp)
		if hp > 0:
			row.costs.append({"text": "%sHP" % XXiyouNumber.grouped(hp), "color": XUI.text_color(18), "icon": 1266})  # YEP drawHpCost
		var custom := XSkillScene.custom_cost_row(e, XBattleList.FS)  # YEP drawCustomDisplayCost（Olivia 缩放后的标准字号）
		if not custom.is_empty():
			row.costs.append(custom)
		var elem_badge := XTianqiElements.skill_badge(a, e, logic.enemies, logic)
		if not elem_badge.is_empty():
			row.costs.append(elem_badge)
	return row


static func item_list_row(s: XState, e: Dictionary, enabled: bool) -> Dictionary:
	return {"text": str(XItemMarks.decorate(s, e).name), "icon": int(e.get("iconIndex", 0)), "enabled": enabled, "reserve": "×0,000",
		"costs": [{"text": "×" + XMenu._group(s.item_count(int(e.id))), "size": 20}]}


## Window_BattleSkill / Window_BattleItem（宽 450、最多 16 行），贴在角色旁 (+16, +16)。
func _pick_from_list(a: XActor, entries: Array, items: bool, initial_index := 0):
	_close_list()
	XActor.read_begin()  # 只读窗口缓存（O-348）：逐行算能不能用、费用都是只读
	var rows := entries.map(func(e): return _list_entry(a, e, items))
	if XSkinBattle.on():
		rows = XSkinBattle.decorate_all(logic, a, entries, rows, items)  # 新界面 2A：不能用的原因、目标、用完剩多少（只读）
	XActor.read_end()
	var title := str(cmd_win.entries[cmd_win.index].text) if cmd_win != null and is_instance_valid(cmd_win) and cmd_win.index >= 0 and cmd_win.index < cmd_win.entries.size() else ""
	list_win = XSkinBattle.list(ui, rows, LIST_W, items, a, title)  # 关着同 XBattleList.create(ui, rows, LIST_W)
	list_win.index_changed.connect(func(i):
		if i >= 0 and i < entries.size():
			_help(entries[i])
			_preview(a, null if items else entries[i]))
	list_win.chosen.connect(func(i): _picked.emit(entries[i]))
	list_win.cancelled.connect(func(): _picked.emit("cancel"))
	list_win.select(initial_index)
	_place_near_actor(list_win, a, Vector2(16, 16))
	_help(entries[list_win.index] if list_win.index >= 0 and list_win.index < entries.size() else null)
	while true:
		var r = await _picked
		if r is Dictionary and not items and XGuyu.key(r) == "transfer":
			var t = await _pick_transfer(a)
			if t is String and t == "cancel":
				# returnToSkills：技能窗重新可操作，说明卡回到选中行
				list_win.active = true
				_help(entries[list_win.index] if list_win.index >= 0 and list_win.index < entries.size() else null)
				continue
			if not t is bool:
				r = t
		if r is Dictionary:
			_close_list()
			return r
		if r is String and (r == "cancel" or r == "back" or r == "auto"):
			_close_list()
			if cmd_win:
				cmd_win.active = true
			return null


## 谷雨 onSkillOk 包装（installNativeGuyuRuntime 530～562）：选了「借一枝春色」先开赠春／还春选择窗——技能窗留着但不可操作、
## 说明卡收起；选定把方向与比例写进这次行动（XGuyu.transfer_mode／transfer_ratio，行动结束设回）再选目标，取消回技能列表。
## 选定时再校一次（choose 处理器）：没有能转的目标就重画、留在窗里。返回 true（选定）、"cancel" 或别的 _picked（自动、退回）。
func _pick_transfer(a: XActor):
	list_win.active = false
	_help()
	transfer_win = XGuyuTransferWindow.for_actor(ui, a)
	transfer_win.position += _origin
	var w := transfer_win
	w.chosen.connect(func(i): _picked.emit({"guyu_transfer": i}))
	w.cancelled.connect(func(): _picked.emit("cancel"))
	var out = null
	while true:
		var r = await _picked
		if r is Dictionary and r.has("guyu_transfer"):
			var e: Dictionary = w.entries[int(r.guyu_transfer)]
			if not XGuyu.can_transfer(a, str(e.mode), float(e.ratio)):
				w.entries = XGuyu.transfer_commands(a)
				w.refresh()
				continue
			XGuyu.transfer_mode = str(e.mode)
			XGuyu.transfer_ratio = float(e.ratio)
			out = true
		else:
			out = r
		break
	if is_instance_valid(w):
		w.queue_free()
	transfer_win = null
	return out


func _close_list() -> void:
	if list_win and is_instance_valid(list_win):
		XSkinBattleMotion.dismiss(list_win)  # T096：新界面收起淡出后再释放；其余同 queue_free
	list_win = null
	_help()


## 选目标：单体点敌人（或我方）；全体／随机／自身也先进一步确认（YEP Select Help Window），确认后返回占位目标。
## forced：YEP onSelectAction 的 forceSelection（技能、物品列表确定后）；攻击指令（YEP_WeaponUnleash commandAttack）先判 needsSelection，不强制。
func _pick_target(skill: Dictionary, a: XActor, forced := true):
	# 异化行动道具投影（原版换掉 Game_Action.item）：选目标读投影后的技能（祸祝选敌人、逆祷攻击选友方），
	# 下面的 scope、forceSelection、妖族猎物、行动顺序预览都用它；说明卡读技能窗的原技能，选目标时不显示，不受影响
	skill = XAlienBattle.project(a, skill)
	if XAlienBattle.prayer_random_count(skill) > 0:
		return a  # 逆祷 needsSelection 包装（Aff:48）：原 scope 3～6 改随机友方，不选（在 forceSelection 之外）
	var scope := int(skill.get("scope", 1))
	# 种族 needsSelection 包装：妖族的全体伤害也选一名敌人，选中的记作猎物（onEnemyOk 包装），行动对象仍是全体
	var prey_pick := XRaceBattle.needs_prey_selection(a, skill)
	# T642 天启篇全体招主副分算：写了副系数的全体招要选一名敌人当主目标（闪红，同猎物），选的那位作为行动目标传给 execute；行动对象仍是全体
	var main_pick := XTianqiSkills.splits(skill)
	# 原版 Game_Action.needsSelection 包装：scope 0 永不选；forceSelection 时其余都选。帮助窗是 HelpExtend 的说明卡，
	# 没有 setBattler（YEP 在 updateHelp 里调用时抛错被吞），所以「All Enemies」之类的范围文字和全体高亮（startAllSelection）原版都不出现。
	var confirm := forced and scope != 0
	if not [1, 7, 9].has(scope) and not prey_pick and not main_pick and not confirm:
		return a
	var foe := (scope >= 1 and scope <= 6) or prey_pick or main_pick
	var pool: Array
	if foe:
		pool = XSukuna.selectable_enemies(a, skill, logic.alive(logic.enemies))  # 宿傩 Window_BattleEnemy.refresh 包装：神灶只列蓄力的敌人
	elif scope == 7:
		pool = XXuanBattle.filter_pick(a, skill, logic.alive(logic.actors))  # 璇 Window_BattleActor 包装：寄星只能选合法宿主
	elif scope == 9:
		pool = logic.actors.filter(func(x): return x.is_dead())
	elif scope == 11:
		# Window_BattleActor.autoSelect：自身锁定在行动者
		pool = [a]
	else:
		# 全体我方（8／10）：cursorAll＋锁定，但 startAllSelection 没跑到，只有第 1 位亮光标
		pool = [logic.actors[0]] if not logic.actors.is_empty() else []
	if pool.is_empty():
		return null
	_target_mode = "enemy" if foe else "ally"
	_target_pool = pool
	_target_group = _select_all_group(scope, prey_pick or main_pick)
	_target_prey = (prey_pick or main_pick) and SELECT_ALL_HIGHLIGHT
	# Olivia_SideBattleUI 选敌／选我方窗激活时每帧 updateFadeOut：指令窗不透明度每帧 −16，16 帧淡到 0（不先 hide）；
	# 技能／物品窗 onSelectAction 时已 hide。取消回来 updatePosition→updateFadeIn 立刻 255。
	var cmd_was_active := false
	var cmd_fade: Tween = null
	if cmd_win and is_instance_valid(cmd_win):
		cmd_was_active = cmd_win.active
		cmd_win.active = false
		cmd_fade = cmd_win.create_tween()
		cmd_fade.tween_property(cmd_win, "modulate:a", 0.0, CMD_FADE_FRAMES / 60.0)
	_help()
	_target_skill = skill
	# YEP Enemy Auto Select = furthestRight（敌方范围都一样，含全体与随机）；我方默认第一人。
	var initial = pool[0]
	if foe and pool.any(func(b): return XTianqiHorsemen.is_knight(logic, b)):
		initial = pool.filter(func(b): return XTianqiHorsemen.is_knight(logic, b))[0]  # T997：换站位前骑士一直在最右、默认指着他，照旧
	elif foe:
		for b in pool:
			if sprites[b].home.x > sprites[initial].home.x:
				initial = b
	_select_target(initial)
	var r = await _picked
	while true:
		if r is XBattler and pool.has(r) and XYunshang.rejects_target(a, skill, r):
			XSound.system(3)  # 云裳 onActorOk 包装：敕衣点神选没穿天衣的、赠行选自己——蜂鸣，留在选人
		elif r is XActor and XGuyu.key(skill) == "transfer" and not bool(XGuyu.transfer_preview(a, r, XGuyu.transfer_mode, XGuyu.transfer_ratio).valid):
			# 谷雨 onActorOk 包装：转移的预览不合法（自己、归根的、储备不足或已满）时蜂鸣、留在选目标，说明卡再写一次
			XSound.system(3)
			_select_target(r)
		else:
			break
		r = await _picked
	_target_mode = ""
	_target_pool = []
	_target_group = []
	_target_prey = false
	_target_skill = {}
	_select_target(null)
	otb.clear_preview()
	_help()
	if cmd_fade:
		cmd_fade.kill()
	if cmd_win and is_instance_valid(cmd_win):
		cmd_win.modulate.a = 1.0
		cmd_win.active = cmd_was_active
	if r is XBattler and pool.has(r):
		if prey_pick:
			XRaceBattle.set_manual_prey(logic, a, skill, r)
		if main_pick:
			return r  # T642：主目标
		if prey_pick:
			return a
		# 全体／随机／自身：选的那一位只是确认（makeTargets 不看序号），行动对象照旧
		return r if [1, 7, 9].has(scope) else a
	return null


func _gui_input(event: InputEvent) -> void:
	var pos := Vector2.INF
	if event is InputEventMouseMotion:
		if not (event.device == InputEvent.DEVICE_ID_EMULATION and not XTouchControls.battle_tap_allowed()):
			var hit_bar := _enemy_alien_bar_at(event.position)
			if not hit_bar.is_empty():
				_alien_hover_enemy = hit_bar.enemy
				_on_alien_bar_hover(hit_bar.enemy, hit_bar.rect, true)
			elif _alien_hover_enemy != null:
				var prev = _alien_hover_enemy
				_alien_hover_enemy = null
				_on_alien_bar_hover(prev, Rect2(), false)
		if _target_mode != "":
			if not XTouchControls.battle_tap_allowed() and event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			# 鼠标指向的候选目标视为「被选中」：顺序条上放大闪烁，并预览位移
			var h = _nearest_target(event.position)
			if h != null and h != _hover:
				_select_target(h)
		elif list_win is XSkinBattleSkillList and (event.device != InputEvent.DEVICE_ID_EMULATION or XTouchControls.battle_tap_allowed()) and _mouse_to_window(event):
			accept_event()  # 改版皮肤的列表按住能拖着滚，移动也要交过去，不然松手会当成点了一下、把招放出去；老列表不拖，不转
		return
	if event is InputEventMouseButton and message != null and message.is_visible_in_tree() and message.is_busy():
		# 战斗里的 101 消息：左键翻页／关闭、右键、滚轮交给消息窗（它在 _unhandled_input 里收；本场景 STOP 会先收下，
		# 真实分发时到不了消息窗——battlefix2 用真实事件测出来的）
		message._unhandled_input(event)
		accept_event()
		return
	# T781：点按普通异化怪血条下方的异化状态条（或已打开的说明浮卡外空白）开关完整说明，PC 与手机触屏均可用
	# 手机端 emulate_mouse_from_touch 会同帧发出 ScreenTouch＋模拟鼠标左键（device==DEVICE_ID_EMULATION），
	# 此处只认 ScreenTouch 与桌面真鼠标左键，并对模拟鼠标左键直接吞掉防二次切换／防穿透
	if XRiftAlienStatusUI.is_emulated_mouse_press(event):
		var emu_hit := _enemy_alien_bar_at(event.position)
		if (not emu_hit.is_empty() and _target_mode != "enemy") \
			or (alien_detail != null and is_instance_valid(alien_detail) and ((alien_detail.visible and alien_detail.pinned) or alien_detail.touch_handled_recently())):
			accept_event()
			return
	elif XRiftAlienStatusUI.is_tap_press(event):
		var tap_pos: Vector2 = event.position
		var hit_bar := _enemy_alien_bar_at(tap_pos)
		if not hit_bar.is_empty() and _target_mode != "enemy":
			if event is InputEventScreenTouch and alien_detail != null and is_instance_valid(alien_detail):
				if not XKeyMap.first_press(alien_detail):
					accept_event()
					return
				alien_detail.mark_touch_handled()
			_on_alien_bar_click(hit_bar.enemy, hit_bar.rect)
			accept_event()
			return
		if alien_detail != null and is_instance_valid(alien_detail) and alien_detail.visible and alien_detail.pinned:
			if event is InputEventScreenTouch:
				if not XKeyMap.first_press(alien_detail):
					accept_event()
					return
				alien_detail.mark_touch_handled()
			alien_detail.hide_card()
			accept_event()
			return
	# 手机按键设置「战斗点击操作：仅屏幕按键」（改版 battleTouch 默认关，Window_BattleXxx.processTouch 不处理）：
	# 触屏点按（含 Godot 由第一指转出的鼠标）不选战斗选项与目标；消息窗翻页照旧（上面先处理）
	if not XTouchControls.battle_tap_allowed() and (event is InputEventScreenTouch or (event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION)):
		return
	# 改版皮肤的列表等松手才算点（按下可能是要拖），松手也要交过去；老列表只认按下，收到松手不做事
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _target_mode == "" and _mouse_to_window(event):
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed:
		# 不在选目标时，左键／滚轮交给开着的技能（物品）列表或指令窗（Window_Selectable.processTouch／processWheel）：
		# 本场景铺满全屏、MOUSE_FILTER_STOP，点击在这里就被收下，到不了列表的 _unhandled_input（Kyo 11-06 实机：鼠标选不了战技）
		if _target_mode == "" and event.button_index != MOUSE_BUTTON_RIGHT and _mouse_to_window(event):
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_picked.emit("cancel" if _target_mode != "" or list_win != null else "back")
			return
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
	if pos == Vector2.INF or _target_mode == "":
		return
	var best = _nearest_target(pos)
	if best != null:
		_picked.emit(best)


## 鼠标键（和拖动列表时的移动）转给开着、可操作的列表（先技能／物品列表，再指令窗）；坐标换成窗口父节点里的坐标（XBattleList._hit 按 position 算）
func _mouse_to_window(event: InputEventMouse) -> bool:
	for w in [list_win, cmd_win]:
		if w == null or not is_instance_valid(w) or not w.active or not w.is_visible_in_tree():
			continue
		var e := event.duplicate() as InputEventMouse
		e.position = (w.get_parent() as CanvasItem).get_global_transform().affine_inverse() * event.global_position
		w._unhandled_input(e)
		return true
	return false


func _nearest_target(pos: Vector2):
	# T926 P2-1：点中启封敌人角标（含名牌右侧摆位）优先选中所属敌人，与别敌图重叠时以角标所属为准
	if _target_mode == "enemy" and tianqi_weak_badges != null and is_instance_valid(tianqi_weak_badges):
		var hit := tianqi_weak_badges.enemy_at_point(pos, _target_pool)
		if hit != null:
			return hit
	var best = null
	var best_d := 1e9
	for b in _target_pool:
		var s: XBattlerSprite = sprites[b]
		var c := _origin + s.position + Vector2(s.body_center_x(), -s.height() / 2.0)
		var d := c.distance_to(pos)
		if d < best_d and d < maxf(90.0, s.height()):
			best_d = d
			best = b
	return best


## 优化 O-112（用户 2026-10-29 定）：全体／随机范围的技能选目标时，这次会打到的整组一起亮（YEP 本意 startAllSelection，
## 原版因 HelpExtend 说明卡缺 setBattler 没跑到）；箭头光标仍只在光标那只、可移动、默认最右。妖族群攻手选猎物时整组亮、
## 光标那只闪红当猎物。false 照原版：只亮光标那只（全体我方只亮第 1 位）。
static var SELECT_ALL_HIGHLIGHT := true


## 要一起亮的整组：敌方全体（2）／随机（3～6）＝活着的敌人；我方全体（8）＝活着的队友，（10）＝倒下的队友；
## 妖族手选猎物（全体伤害）＝活着的敌人。单体、自身、开关关掉时为空。
func _select_all_group(scope: int, prey_pick: bool) -> Array:
	if not SELECT_ALL_HIGHLIGHT:
		return []
	if prey_pick or (scope >= 2 and scope <= 6):
		return logic.alive(logic.enemies)
	if scope == 8:
		return logic.alive(logic.actors)
	if scope == 10:
		return logic.actors.filter(func(x): return x.is_dead())
	return []


func _select_target(b) -> void:
	_hover = b
	var group: Array = _target_group if b != null else []
	for actor in status_rows:
		status_rows[actor].selected = actor == b or group.has(actor)
	for who in sprites:
		var s: XBattlerSprite = sprites[who]
		if s.selected and who.is_alive():
			s.sprite.modulate = Color.WHITE
		s.selected = who == b or group.has(who)
		s.show_cursor = who == b
		s.prey = _target_prey and who == b
	otb.set_selected(group if not group.is_empty() else ([b] if b != null else []))
	if b != null:
		_preview(_active, _target_skill, [b])
	if b is XEnemy and _target_mode == "enemy":
		_poison_help(b)
	elif b is XActor and _target_mode == "ally" and XGuyu.key(_target_skill) == "transfer":
		_transfer_help(b)
	XSkinBattle.target_hint(self, b, _target_skill, group)  # 新界面 2A：目标提示（关着什么也不做）


## 优化 O-107：选敌时的毒鸡汤说明卡贴在该敌人旁边，选到没有毒鸡汤的敌人就收起。
## false 照原版：卡片位置从上一张卡的位置再按 setItem 修正（每次都会再挪一次），选到没有毒鸡汤的敌人时上一段文字留着。
static var POISON_HELP_NEAR := true

## Window_BattleEnemy.updateHelp 的种族包装：本回合有人在该敌人身上记了毒鸡汤时，说明卡（Sprite_ItemHelp.setText）写「敌人名＋说明」；
## YEP 的 setBattler 说明卡上没有（异常被吞），所以没有毒鸡汤时原版什么也不画。
func _poison_help(e: XEnemy) -> void:
	var info := XRaceBattle.poison_info(logic, e)
	if info == "":
		if POISON_HELP_NEAR and help_card != null:
			help_card.visible = false
		return
	_text_help(e.display_name() + "\n" + info, e, "right", POISON_HELP_NEAR)


## 优化 O-140：转移选目标时的说明卡贴在该队员左侧。false 照原版：每次换目标（Window_BattleActor.select）都 setText，
## 卡片从上一张卡的位置再按 setItem 修正一次（同 O-107 关掉时的毒鸡汤卡）。
static var TRANSFER_HELP_NEAR := true

## 谷雨 guyuUpdateTransferHelp（Window_BattleActor.select 包装）：选队友时说明卡写 G.transferText（方向、比例、去向、储备量；不合法时是原因）
func _transfer_help(t: XActor) -> void:
	_text_help(XGuyu.transfer_text(_active, t, XGuyu.transfer_mode, XGuyu.transfer_ratio), t, "left", TRANSFER_HELP_NEAR)


## Sprite_ItemHelp.setText 的说明卡：near 时贴在战斗者图（连同脚下约 40px）的 side 一侧；否则照原版从上一张卡的位置再修正
func _text_help(text: String, b: XBattler, side: String, near: bool) -> void:
	if help_card == null:
		_help()
	help_card.show_text(text)
	ui.move_child(help_card, -1)
	var p := help_card.position - _origin  # 画布坐标（1280×720）
	if near:
		# 战斗者图（脚底居中）连同脚下的名字与血条（约 176 宽）的一侧，放不下就放另一侧
		var sp: XBattlerSprite = sprites[b]
		var w := maxf(sp.width(), 180.0)
		help_card.place_near(Rect2(sp.position - Vector2(w / 2.0, sp.height()), Vector2(w, sp.height() + 40.0)), side)
	else:
		# Sprite_ItemHelp.setItem：在上一张卡的位置上再修正一次
		var sz := help_card.size
		p.x += 52 if p.x < 900 else -10
		if p.y < 220:
			p.y += 32
		if p.y > 400:
			p.y -= 100
		if p.y > 500:
			p.y -= 250
		if p.x + sz.x > 1280:
			p.x = 1280 - sz.x - 30
		if p.y + sz.y > 720:
			p.y = 720 - sz.y - 30
		help_card.position = p
	help_card.position += _origin


## 玩家反馈（v0.01.06，O-375）：原版选敌／选我方窗也是 Window_Selectable，确定、取消认 Input.isRepeated（按住 24 帧后每 6 帧一次），
## 按住确定能从技能列表一路确认到目标、连续出招。重制的选目标原先只认新按下，按住确定会停在选目标。现在确定、取消也认回显（连发）。
## 回退开关 HOLD_OK_TARGET = false：选目标只认新按下。
static var HOLD_OK_TARGET := true


func _unhandled_input(event: InputEvent) -> void:
	if book_page != null:
		return
	if alien_detail != null and is_instance_valid(alien_detail) and alien_detail.visible and alien_detail.pinned and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		alien_detail.hide_card()
		XKeyMap.handled(self)
		return
	if rule_strip != null and is_instance_valid(rule_strip) and rule_strip.try_toggle_input(event):  # T386：R／LB 开关「本场规则」
		XKeyMap.handled(self)
		return
	# AB_EnemyBook v1.28：角色指令窗、技能／物品列表开着且可操作时按 Shift（ShortCutButtonName）打开「怪物信息」
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SHIFT and _target_mode == "" and not logic.auto:
		var w: XBattleList = list_win if list_win != null and list_win.active else (cmd_win if cmd_win != null and cmd_win.active else null)
		if w != null and w.is_visible_in_tree():
			XKeyMap.handled(self)
			_open_battle_book(w)
			return
	if _target_mode != "":
		var i := _target_pool.find(_hover)
		if event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_down", true):
			_select_target(_target_pool[(i + 1) % _target_pool.size()])
		elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_up", true):
			_select_target(_target_pool[posmod(i - 1, _target_pool.size())])
		elif event.is_action_pressed("ui_accept", HOLD_OK_TARGET):
			_picked.emit(_hover)
		elif event.is_action_pressed("ui_cancel", HOLD_OK_TARGET):
			_picked.emit("cancel")
		else:
			return
		XKeyMap.handled(self)
	elif event.is_action_pressed("ui_cancel"):
		_picked.emit("cancel" if list_win != null else "back")


## Scene_Battle.battleEnemyBook：发出窗口先停（播确定音），图鉴关掉（取消）后回到它
func _open_battle_book(w: XBattleList) -> void:
	XSound.system(1)
	w.active = false
	book_page = XEnemyBookPage.new()
	book_page.setup_battle(logic.enemies)
	ui.add_child(book_page)
	if _origin.x > 0.0 and XSkin4A.wide_on():  # 新界面 4A：铺满的战斗里旧图鉴页按 1280 排，收在中间 16:9
		book_page.offset_left = _origin.x
		book_page.offset_right = -_origin.x
	await book_page.closed
	book_page.queue_free()
	book_page = null
	if is_instance_valid(w):
		w.active = true


# ---- 播放行动记录 ----
## 正式版运行时逐帧读数（地图 5 普通攻击）：行动开始即在日志显示行动名；第 12 帧角色做动作（不前进），
## 再 2 帧出伤害数字；第 41 帧日志清空，第 52 帧轮到下一位（OFF 档）。技能动画由局外配置控制。
const ENTRY_FRAMES := 30
const ACT_MOTION_FRAMES := 12
const ACT_HIT_FRAMES := 2
const FIT_TEXT_FRAMES := 36  # 天启篇烙印发作那一行的停留（约 0.6 秒，发呆／断片／抽自己等没有序列演出）
const FLEE_TEXT_FRAMES := 48  # T787：逃跑之灵开战／半血／逃跑台词停留（约 0.8 秒）
const ACT_LOG_FRAMES := 41
const ACT_END_FRAMES := 52


## 敌群事件／战斗里的公共事件的画面指令（XBattleEventRunner 记的 event_view）：
## 221／222 Game_Interpreter.command221／222：startFadeOut／startFadeIn(fadeSpeed 24)，事件等 24 帧；
## 224 command224：startFlash(颜色, 帧数)，勾了等待才等。battleback 卷动只是记录，不演。
## 原版 wait(n) 把 _waitCount 设 n，之后 n 帧都在 updateWaitCount 里空转，第 n＋1 帧才跑下一条
## （参照 battle_screen_fx_oracle：221 在 k=1，101 在 k=26；222 在 k=119，224 在 k=144），所以这里等 n＋1 帧。
func _event_view(l: Dictionary) -> void:
	if l.has("fade"):
		screen_fx.start_fade(str(l.fade) == "out", XBattleScreen.FADE_SPEED)
		await _wait_frames(XBattleScreen.FADE_SPEED + 1)
	elif l.has("flash"):
		screen_fx.start_flash(l.flash, int(l.duration))
		if bool(l.get("wait", false)):
			await _wait_frames(int(l.duration) + 1)


func _wait_frames(n: int) -> void:
	for i in range(maxi(n, 0)):
		await get_tree().physics_frame


## T225：logs 是正在逐段结算的那次行动的记录时，再结算一段（拿到新记录或刚结束返回 true）
func _stream_pull(logs: Array) -> bool:
	return _stream != null and is_same(logs, _stream.out) and _stream.pull()


## T225：这次行动剩下的结算一次做完、收线程；倒下时等着定掉落的敌人这时弹掉落
func _stream_finish() -> void:
	if _stream == null:
		return
	_stream.finish()
	_stream = null
	var list := _stream_collapsed.duplicate()
	_stream_collapsed.clear()
	for e in list:
		_enemy_collapsed(e)


func _exit_tree() -> void:
	XSmartAI.warm_drop()  # T945：预先算的估伤攥着这一场，离开就放掉
	if logic != null and logic.state != null and XTianqi.active(logic.state):
		XSkinNoticeLane.clear_kind("enrage_warning")  # T821：离战清理秒杀警示，读档重进零残留（西游档不碰）
	_stop_fukong_ult()
	if _stream != null:
		_stream.finish()  # 战斗中途被关掉：剩下的段算完、收线程（不留挂着的线程）
		_stream = null


func _play(logs: Array) -> void:
	var started := Engine.get_physics_frames()
	var acting := false
	var i := 0
	while i < logs.size() or _stream_pull(logs):
		if i >= logs.size():
			continue
		var l: Dictionary = logs[i]
		i += 1
		if _offstage_target(l) or l.has("after_swap"):  # after_swap：法宝浸染器灵换人时的记录，换完图再播（T599 R1）
			continue
		if l.type in ["action", "regen", "collapse"] and l.has("views"):
			show_views(l.views)
		# YEP 行动序列：行动记录后面跟着 seq_* 条目时交给 XSequencePlayer 逐帧演出（到 seq_end 为止）
		# 行动记录与序列之间可能夹着各模块 startAction 包装的记录（宿傩终式的字、里德的神环、种族提示、甚尔武器库先打的一下）：
		# 启封都不打断序列（T925 返修）；西游档照旧只放过字（_sequence_at）。字先进日志，别的等这次行动开演时当场放
		var k := _sequence_at(l, logs, i)
		if k >= 0:
			var is_resume: bool = str(l.type) == "seq_resume"
			var lead := logs.slice(i, k)
			for t in lead:
				if str(t.type) == "battle_text":
					_log_add(str(t.text))
			i = k
			if acting:
				await _finish_action(started)
				acting = false
			var j := i
			while j < logs.size() and logs[j].type != "seq_end":
				j += 1
			var s0 := i
			combo.action_started()
			if l.user is XActor:
				sprites[l.user].not_acting = (is_resume and bool(l.get("after_finish", false))) or int(l.skill.get("id", 0)) == XBattleLogic.GUARD_SKILL  # T206：防御指令不算 acting；T707 R2：PERFORM FINISH 后续段保持 not_acting
				_set_active(l.user)
			if not is_resume and XSukunaFx.shrine_action(l):
				await _sukuna_fx("shrine")
			if not is_resume and XTianqiFukongUltFx.ult_action(logic, l):
				await _fukong_ult_fx(l)
			for t in lead:
				_lead_visual(t)
			var player := XSequencePlayer.create(self, l, logs.slice(i, j + 1))
			player.turbo = _seq_turbo()
			if j >= logs.size() and _stream != null and is_same(logs, _stream.out):
				# T225：序列还没结算完，演到末尾再结算一段，接到 seq_end 为止
				# 演出器由参数传进来，不在闭包里抓（抓了就成环：场景中途拆掉时演出器和它的协程还活着）
				player.feed = func(p: XSequencePlayer) -> bool:
					if not _stream_pull(logs):
						return false
					var n := s0 + p.entries.size()
					while n < logs.size():
						p.entries.append(logs[n])
						n += 1
						if str(logs[n - 1].type) == "seq_end":
							p.feed = Callable()
							break
					return true
			await player.play()
			player.feed = Callable()
			j = s0 + player.entries.size() - 1
			combo.action_ended()
			_banner("")
			_set_active(null)
			_refresh_status()
			i = j + 1
			continue
		match l.type:
			"action":
				if acting:
					await _finish_action(started)
				started = Engine.get_physics_frames()
				while _stream_pull(logs):
					pass  # T225：不走序列的行动（没有分段停点）要往后看命中记录，剩下的先算完
				_raven_action_serial += 1
				_raven_hits = logs.slice(i).filter(func(x): return x.type == "hit" and is_same(x.get("user"), l.user) and int(x.skill.get("id", 0)) == int(l.skill.get("id", 0)))
				acting = true
				combo.action_started()
				var s: XBattlerSprite = sprites[l.user]
				_log_action(l.skill, l.user, str(l.get("tag", "")))
				if l.user is XActor:
					sprites[l.user].not_acting = int(l.skill.get("id", 0)) == XBattleLogic.GUARD_SKILL  # T206：防御指令不算 acting
					_set_active(l.user)
				if XSukunaFx.shrine_action(l):
					await _sukuna_fx("shrine")
					started = Engine.get_physics_frames()
				if XTianqiFukongUltFx.ult_action(logic, l):
					await _fukong_ult_fx(l, _raven_hits)
					started = Engine.get_physics_frames()
				var devour_prey: XBattlerSprite = null
				if i < logs.size() and str(logs[i].get("type", "")) == "regen" and bool(logs[i].get("horsemen_devour", false)):
					var dt = logs[i].get("target")
					if XTianqiHorsemenArt.is_animated_minion(dt) and sprites.has(dt):
						devour_prey = sprites[dt]
						devour_prey.set_motion("evade")
				await _wait_frames(ACT_MOTION_FRAMES)
				var hit_wait := ACT_HIT_FRAMES
				if l.user is XActor:
					_perform_action(l.user, l.skill)
				else:
					var hm_m := XTianqiHorsemenArt.action_motion(l.user, l.skill)
					if hm_m != "":
						s.set_motion(hm_m)
						if int(l.skill.get("hits", 1)) == 0:
							# 宝石、蓄势等无命中停顿，先播过三格再刷新待机或接追加。
							hit_wait = 3 * XBattlerSprite.MOTION_SPEED
						elif devour_prey != null:
							# 塌团 S05 第 0/1/2 格共 18 帧：前已等 12 帧，再等 5 帧让 S05 末帧清晰呈现并与做题家动作对齐
							hit_wait = XBattlerSprite.MOTION_SPEED - 1
					else:
						# MV Game_Enemy.performAction：白色闪一下
						s.flash(Color(1, 1, 1))
				await _wait_frames(hit_wait)
			"hit":
				if l.has("garou_trigger"):
					_log_add_action(l.skill, l.get("user"))  # 饿狼 G.trigger 追击／反击：displayAction 加一行技能名，再放动画、弹伤害
				await _show_hit(l)
			"reid_dao", "reid_layer":
				XTianqiReidHalo.note(sprites.get(l.user), l)  # 天启篇轮回者·里德（T925）：神环换到这一刻的轮盘，走满一圈闪一次
			"toast":
				XToast.show_text(str(l.text))
			"enrage_warning":
				_show_enrage_warning(l)
			"mastery_up":
				_start_animation(int(l.animation), l.target)  # YEP_SkillMasteryLevels onAllActionsEnd：升级动画（不镜像，不等）
			"se":
				play_se(l.se)
			"bgm":
				_change_bgm(l.bgm)
			"event_view":
				await _event_view(l)
			"movie":
				var movie := XMoviePlayer.start(str(l.name))   # 事件指令 261：放完再往下演（原版解释器等 video）
				if movie != null:
					await movie.finished
			"battle_text":
				if l.has("flee_spirit"):
					_banner(str(l.text))
					await _wait_frames(FLEE_TEXT_FRAMES)
				else:
					_log_add(str(l.text))  # BattleManager._logWindow.push('addText')（宿傩「发动了神灶：开！」等）
				if l.has("pop") and sprites.has(l.pop.target):
					_custom_popup(l.pop.target, str(l.pop.text), int(l.pop.format), true)  # 天启篇元素效果（T482）：效果名、免疫＋效果名、圣佑抵挡、麻痹／冰冻跳字
				if l.has("sukuna_fx"):
					await _sukuna_fx(str(l.sukuna_fx))
				if l.has("tianqi_fit"):
					await _wait_frames(FIT_TEXT_FRAMES)  # 天启篇烙印发作：没有序列演出，停一下让人看清再往下（T119 返修，小A P3①）
			"enemy_change":
				if l.kind == "vanish" or l.has("tianqi_horseman"):  # 天启四骑士：援军、小怪战斗中出场
					_apply_enemy_change(l)  # die＋hide（XPetCapture：逃跑；被捕的在公共事件 173 里，由 _play_troop_events 处理）
			"counter":
				# YEP Show Counter Text：日志「%1的反击！」
				_banner(str(XDB.system().terms.messages.counterAttack).replace("%1", l.user.display_name()))
				await _wait_frames(18)
			"reflect":
				# YEP Show Reflect Text：日志「%1反射了魔法！」
				_banner(str(XDB.system().terms.messages.magicReflection).replace("%1", l.target.display_name()))
				_start_animation(_reflect_animation(), l.target)
				await _wait_frames(12)
			"guard":
				sprites[l.user].set_motion("guard")
			"regen":
				if l.has("animation"):  # 状态 Regenerate 脚本（叠毒）的 target.startAnimation
					_start_animation(int(l.animation), l.target)
				_regen_popups(l)
				if l.has("raven"):
					# 渡鸦 directDamage：startDamagePopup＋performDamage（敌人闪烁、角色受伤动作），再放收割／回响特效
					_perform_damage(l.target)
					_raven_fx(str(l.raven), l.target)
			"collapse":
				# 行动序列 IMMORTAL 解除时 HP 为 0 的倒下；饥荒塌团被做题家吞食致死则对上动作后吞完消失
				var cs: XBattlerSprite = sprites[l.target]
				if gauges.has(l.target):
					gauges[l.target].box.visible = false
					gauges[l.target].timer = 0.0
				if bool(l.get("horsemen_devour", false)) and XTianqiHorsemenArt.is_animated_minion(l.target):
					var toward := Vector2.ZERO
					var dev = l.get("devourer")
					if dev != null and sprites.has(dev):
						toward = sprites[dev].position
					await cs.devour_vanish(toward)
				else:
					await cs.collapse()
				if l.target is XEnemy:
					_enemy_collapsed(l.target)
			"guyu_visual":
				sprites[l.target].guyu_visual(str(l.kind))
			"skip":
				pass
		_refresh_status()
	if acting:
		await _finish_action(started)
	_stop_fukong_ult()
	_banner("")
	_set_active(null)
	clear_views()
	XMiraSwordFx.vanish_all(sprites.values())
	for s in sprites.values():
		s.position = s.home


## 行动（或续段）l 后面从第 from 条起的序列开头，没有就是 -1。西游档逐条照改前的规则（Kyo：只修启封）：
## 行动后面只放过 battle_text，夹了别的就不走序列；续段必须紧跟
func _sequence_at(l: Dictionary, logs: Array, from: int) -> int:
	if not l.type in ["action", "seq_resume"]:
		return -1
	if XTianqi.active(logic.state):
		return _seq_start(logs, from)
	var k := from
	while l.type == "action" and k < logs.size() and str(logs[k].type) == "battle_text":
		k += 1
	return k if k < logs.size() and str(logs[k].type) == "seq_phase" else -1


## 从第 from 条往后找这次行动的序列开头（seq_phase）；先碰到下一次行动或序列里的别的记录、或者找到头，就是没有序列（-1）
static func _seq_start(logs: Array, from: int) -> int:
	for k in range(from, logs.size()):
		var type := str(logs[k].type)
		if type == "seq_phase":
			return k
		if type == "action" or type.begins_with("seq"):
			return -1
	return -1


## 夹在行动与序列之间的一条：当场放、不等待，随后序列照常开演（原版 startAction 包装里也是同步做完就进序列）
func _lead_visual(l: Dictionary) -> void:
	if _offstage_target(l) or l.has("after_swap"):
		return
	match str(l.type):
		"reid_dao", "reid_layer":
			XTianqiReidHalo.note(sprites.get(l.user), l)
		"toast":
			XToast.show_text(str(l.text))
		"enrage_warning":
			_show_enrage_warning(l)
		"hit":
			if _hit_visual(l):
				_collapse_visual(l.target)
		"regen":
			show_views(l.get("views", {}))
			_regen_popups(l)
		"collapse":
			show_views(l.get("views", {}))
			_collapse_visual(l.target)


func _show_enrage_warning(l: Dictionary) -> void:
	var text := str(l.get("text", "")).strip_edges()
	if text == "":
		return
	if XSkinNoticeLane.on():
		XSkinNoticeLane.push({
			"kind": "enrage_warning",
			"key": "enrage|%s|%d" % [str(l.get("enrage_key", l.get("skill_id", 0))), int(l.get("trigger_turn", 0))],
			"title": text,
			"icon": int(l.get("icon", 0)),
			"color": XUiSkin.TEXT_HI,
			"warn": true,
			"urgent": true,
		})
	else:
		XToast.show_text(text, true)
	if boss_panel != null and is_instance_valid(boss_panel):
		boss_panel.battler = boss_panel.locate() if XBossStatusPanel.panel_enabled() else null
		boss_panel.visible = boss_panel.battler != null
		boss_panel.refresh(true)
		boss_panel._layout()


func _regen_popups(l: Dictionary) -> void:
	if float(l.hp) != 0.0:
		_popup(l.target, float(l.hp), false)  # regen 记录与 hpDamage 同号：正伤害、负回复
	if float(l.get("mp", 0.0)) != 0.0:
		_popup(l.target, float(l.mp), false, "", true)


## 画面守卫（T180，发作真换人 v0.2 第三节第 5 条）：记录的目标不在场上、没有角色图（死期跟着人走，人会死在助力位上）时
## 只报日志、不演出——倒下、掉血弹字、受伤闪烁、动画、谷雨特效都要按角色取图。不设开关：只是把会报错的地方改成不演出。
const OFFSTAGE_SKIP := ["collapse", "regen", "mastery_up", "guyu_visual"]
var offstage_skipped: Array = []  # 测试看：跳过的记录类型


func _offstage_target(l: Dictionary) -> bool:
	if not str(l.get("type", "")) in OFFSTAGE_SKIP:
		return false
	var t = l.get("target")
	if not t is XActor or sprites.has(t):  # 只放过角色（会坐助力位）；敌人缺图是别的问题，照旧报错（T180 返修 P2-2）
		return false
	offstage_skipped.append(str(l.type))
	print("[战斗画面] %s 的目标 %s 不在场上（没有角色图），只记日志不演出" % [str(l.type), t.display_name()])
	return true


## 行动收尾：到第 41 帧清日志、第 52 帧结束（已超过就不再等）。
func _finish_action(started: int) -> void:
	await _wait_frames(started + ACT_LOG_FRAMES - Engine.get_physics_frames())
	_banner("")
	await _wait_frames(started + ACT_END_FRAMES - Engine.get_physics_frames())
	combo.action_ended()


## MV Game_Actor.performAction：物品 item、普通攻击按武器（YEP_WeaponAnimation）、防御 guard、魔法 spell、其余 skill。
func _perform_action(a: XActor, skill: Dictionary) -> void:
	var s: XBattlerSprite = sprites[a]
	if XBattleLogic.is_item(skill):
		s.set_motion("item")
	elif a.attack_motion(skill):  # action.isAttack()：原版替换后的技能也按武器动作；O-478 起带技能类型的替换技能按技能动作（XBattler.attack_motion）
		var v := a.attack_visual()
		s.set_motion("swing" if XAppearance.cat_visual(a) else v.motion)  # installNativeCharacterVisualRuntime performAttack：小猫剑圣原动作之后再要挥舞
		if int(v.image) > 0:
			s.start_weapon(int(v.image))
	elif int(skill.id) == XBattleLogic.GUARD_SKILL:
		s.set_motion("guard")
	else:
		# Game_Action.isMagicSkill：技能类型在 System.magicSkills 里
		var magic: Array = XDB.system().get("magicSkills", [])
		s.set_motion("spell" if magic.has(int(skill.get("stypeId", 0))) or magic.has(float(skill.get("stypeId", 0))) else "skill")
	XMiraSwordFx.on_skill(s, int(skill.id))  # 米拉黑龙头顶召剑层（只有 10151 黑日焚界召剑，Kyo 11-15）
	var xt := XXuanTusuArt.motion_for(a, skill)  # ArtPack performAction 包装：专属技能绑定动作（盖在上面）
	if xt != "":
		s.set_motion(xt)
	XXuanTusuArt.note_cast(a, skill)
	# 谷雨 performAction 包装（原 performAction 之后）：五个主动技换自己的动作（治疗 spell、花期 chant、转移 item、花荫 guard、终结 skill）
	var own := XGuyu.action_motion(a, skill)
	if own != "":
		s.set_motion(own)


func _reflect_animation() -> int:
	return int(XDB.plugin("YEP_BattleEngineCore").get("Reflect Animation", "0"))


func _show_hit(l: Dictionary) -> void:
	var hit_hold := 13
	if str(l.skill.get("tianqi_horseman", "")) == "follow":
		var motion := XTianqiHorsemenArt.action_motion(l.user, l.skill)
		if motion != "" and sprites.has(l.user):
			sprites[l.user].set_motion(motion)
			await _wait_frames(ACT_HIT_FRAMES)
			hit_hold = 3 * XBattlerSprite.MOTION_SPEED
	var t: XBattler = l.target
	var ts: XBattlerSprite = sprites[t]
	var anim_id := int(l.skill.animationId)
	# 普通攻击动画（-1）照 showAttackAnimation：双持角色两把武器的动画同时放
	var pairs := _attack_animations(l.user) if anim_id < 0 else [[anim_id, false]]
	var started := []
	if _raven_cast(l):  # 渡鸦 V.play：这几个技能换成矢量施放特效，同一次行动的其余目标画在同一组里
		pairs = []
		while raven_fx.busy():
			await get_tree().physics_frame
	for p in pairs:
		var a := _start_animation(p[0], t)
		if a:
			if p[1]:
				a.scale.x = -1.0
			started.append(a)
	for a in started:
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			await a.done
	if _hit_visual(l):
		await ts.collapse()
		if t is XEnemy:
			_enemy_collapsed(t)
	await _wait_frames(hit_hold)


## 一次命中的画面（连击计数、伤害记录、伤害数字、闪烁/受伤/闪避动作、敌人血条）；倒下时返回 true（由调用方演倒下）
func _hit_visual(l: Dictionary) -> bool:
	var t: XBattler = l.target
	var ts: XBattlerSprite = sprites[t]
	var hit: bool = not (l.missed or l.evaded)
	show_views(l.get("views", {}))
	for p in l.get("toji_anims", []):
		var a := _start_animation(int(p[0]), t)  # 角色形象 apply 包装：甚尔武器库／反弹／游云追加段命中时 target.startAnimation(动画, false, 延迟)
		if a:
			a.wait = int(p[1])
	for p in l.get("state_anims", []):
		if sprites.has(p[1]):
			_start_animation(int(p[0]), p[1])  # 护盾 React：target.startAnimation（破盾动画，在本次弹字之前）
	for c in l.get("custom_popups", []):
		_custom_popup(c.target, str(c.text), int(c.format))  # 黑闪 announce：customPopup(label, 2)
		_log_add(str(c.log))  # _logWindow.push('addText', 名字＋打出了＋label)
	if t is XEnemy:
		boss_hp.applied(t, float(view(t).hp))  # MOG_BossHP：Game_Action.apply 记命中的 Boss
	if not bool(l.get("no_combo", false)):
		combo.applied(l.user, t, hit, int(l.skill.get("damage", {}).get("type", 0)), XComboCounter.hit_value(l), int(l.get("combo_hits", 1)))
	if record and hit:
		record.record(l.user, t, float(l.get("record_hp", l.hp)), str(l.qiling.name) if l.has("qiling") else "")
	if not hit:
		_popup(t, 0, false, "miss")
		ts.set_motion("evade")
	else:
		# 行动中途 startDamagePopup 拷下的弹字（死而复燃的回血、回蓝、TP），先于本次结果
		var started: Array = l.get("started_popups", [])
		var split: int = l.get("started_split", started.size())
		_show_result_popups(t, started.slice(0, split))
		# 轮回困难 Establish 的附加伤害：先于本次伤害各弹一次（gainHp＋startDamagePopup）
		for v in l.get("extra", []):
			_popup(t, float(v), false)
		# T766：合批多段弹字（保留每段暴击样式，受每目标 96 上限约束）
		for ep in l.get("extra_popups", []):
			_popup(t, float(ep[0]), bool(ep[1]))
		# 弹的是 deselect 之前的结果（复活块清了结果槽，这一击的数字照弹），复活块自己的弹字跟在后面
		var shown: Dictionary = l.get("shown", {"hp": l.hp, "mp": l.mp, "tp": l.get("tp", 0.0)})
		# 本次结果的弹字行（popupQueue 中段，前后是行动中途拷下的弹字）
		var q: Array = l.get("popupQueue", [])
		var mid: Array = q.slice(split, q.size() - (started.size() - split))
		# hpAffected 时伤害为 0 也弹「0」（LGP startDamagePopup 按 hpAffected 拷 HP 行；正式版读数 s10250）；天启篇元素免疫已弹「无效」时不再叠「0」
		if not bool(l.get("element_immune", false)) and (float(shown.hp) != 0.0 or l.has("popup_hp") or mid.any(func(row): return bool(row.get("hpAffected", false)))):
			if not bool(l.get("suppress_main_popup", false)):
				_popup(t, float(l.get("popup_hp", shown.hp)), l.critical)
			# MV performDamage：敌人闪烁（requestEffect blink），角色做受伤动作；仅合批日志显式标记 batched_damaged 且开关开启时补判
			if float(shown.hp) > 0.0 or (XXiaoyao.BATCH_HITS and bool(l.get("batched_damaged", false))):
				_perform_damage(t)
		if float(shown.mp) != 0.0:
			_popup(t, float(shown.mp), false, "", true)
		if float(shown.tp) != 0.0:
			_popup(t, float(shown.tp), false, "", false, true)
		# 本次结果的状态行：不画，但占一帧队列
		for row in mid:
			if _is_status_row(row):
				_popup(t, 0, false, "state")
		_show_result_popups(t, started.slice(split))
		if t is XEnemy:
			_show_enemy_gauge(t)
	if sprites.has(l.user):
		_show_result_popups(l.user, l.get("user_popups", []))
		if l.get("user_died", false):
			_collapse_visual(l.user)
	for kind in l.get("raven_fx", []):
		# 渡鸦 Game_Action.apply 包装：神话封解 ring、伤害技能每次 slash；有施放特效的技能不再画（legacyFx 包装）
		if not (str(kind) in ["slash", "ring"] and _raven_styled(l)):
			_raven_fx(str(kind), t)
	if l.died:
		if gauges.has(t):
			gauges[t].box.visible = false
			gauges[t].timer = 0.0
		return true
	return false


## startDamagePopup 拷下的结果逐行弹（血、蓝、TP；状态行建一个不画的占位，见 XDamagePopup.setup_state）
func _show_result_popups(t: XBattler, rows: Array) -> void:
	for p in rows:
		if p.hpAffected:
			_popup(t, float(p.hpDamage), false)
		if float(p.mpDamage) != 0.0:
			_popup(t, float(p.mpDamage), false, "", true)
		if float(p.tpDamage) != 0.0:
			_popup(t, float(p.tpDamage), false, "", false, true)
		if _is_status_row(p):
			_popup(t, 0, false, "state")


## 弹数在原版 children 那次更新里被摘掉：紧跟其后加入的下一个弹数这一帧少更新一次（见 XDamagePopup.skip）
func _popup_removed(p: XDamagePopup) -> void:
	for i in range(p.get_index() + 1, fx.get_child_count()):
		var q := fx.get_child(i)
		if q is XDamagePopup and not q.is_queued_for_deletion():
			q.skip = 1
			return


static func _is_status_row(p: Dictionary) -> bool:
	return not (p.get("addedStates", []) as Array).is_empty() or not (p.get("removedStates", []) as Array).is_empty()


## MV Game_Battler.performDamage：敌人闪烁（requestEffect blink），角色做受伤动作
func _perform_damage(t: XBattler) -> void:
	if t is XEnemy:
		if XTianqiHorsemenArt.is_animated_battler(t):
			sprites[t].set_motion("damage")
		else:
			sprites[t].blink()
	else:
		sprites[t].set_motion("damage")


## 渡鸦 R.Fx.play：特效层在战场里、战斗者之上，第一次用时才建
func _raven_layer() -> XRavenFx:
	if raven_fx == null:
		raven_fx = XRavenFx.new()
		field.add_child(raven_fx)
	return raven_fx


func _raven_fx(kind: String, t: XBattler) -> void:
	_raven_layer().play(kind, sprites[t].position, t)


func _raven_styled(l: Dictionary) -> bool:
	return l.user is XActor and int(l.user.actor_id) == XRaven.ACTOR and XRavenFx.STYLES.has(int(l.skill.get("id", 0)))


## 这次行动的所有目标画一组（Window_BattleLog.showNormalAnimation 收到整个目标表），只留动画的第一个音效；放过返回真，其余目标返回真但不再放
func _raven_cast(l: Dictionary) -> bool:
	if not _raven_styled(l):  # 不看「显示技能动画」：开关在里层 startAnimation，V.play 在外层
		return false
	var key := [l.user, int(l.skill.id), _raven_action_serial]
	if _raven_cast_key == key:
		return true
	_raven_cast_key = key
	return raven_cast(l.user, l.skill, (_raven_hits if not _raven_hits.is_empty() else [l]).map(func(r): return r.target))


## CodexRavenEffects.play（installRavenSkillEffectsRuntime）：渡鸦放 10122～10127 时换成矢量施放特效，一次调用一组（目标去重、
## 每个目标脚下往上 clamp(高×0.45, 40, 100)），从施放者头上 48 处飞出；只留动画的第一个音效。不是渡鸦、技能没有样式、没有目标精灵返回假
## （照原动画）。行动序列的 showNormalAnimation（XSequencePlayer._normal_animation）与非序列的命中显示都走这里
func raven_cast(user, skill: Dictionary, targets: Array) -> bool:
	if not (user is XActor and int(user.actor_id) == XRaven.ACTOR and XRavenFx.STYLES.has(int(skill.get("id", 0)))):
		return false
	var spots := []
	var seen := []
	for t in targets:
		if seen.has(t) or not sprites.has(t):
			continue
		seen.append(t)
		var s: XBattlerSprite = sprites[t]
		spots.append(s.position - Vector2(0, clampf(s.height() * 0.45, 40.0, 100.0)))
	if spots.is_empty():
		return false
	var origin: Vector2 = sprites[user].position - Vector2(0, 48) if sprites.has(user) else Vector2(1280 * 0.67, 720 * 0.45)
	_raven_layer().play_cast(int(skill.id), spots, origin)
	for timing in XDB.rec("Animations", int(skill.animationId)).get("timings", []):
		var cue = timing.get("se")
		if cue is Dictionary and str(cue.get("name", "")) != "":
			play_se(cue)
			break
	return true


## 行动序列里的倒下：不等倒下演完（正式版 performCollapse 只启动效果，WAIT FOR EFFECT 才等）
func _collapse_visual(t: XBattler) -> void:
	if gauges.has(t):
		gauges[t].box.visible = false
		gauges[t].timer = 0.0
	var cs: XBattlerSprite = sprites[t]
	var finish := func():
		await cs.collapse()
		if t is XEnemy:
			_enemy_collapsed(t)
	finish.call()


## YEP_X_VisualStateFX：每个战斗者按当前状态的 <State Animation> 循环放动画（见 XVisualStateFx）。
## 号变了才换（含变 0 清掉）；播完同一帧接着播（updateLoop）；不透明度与可见跟着战斗者。不受"战斗技能动画"开关管（那是 Game_Battler.startAnimation 的开关，状态动画走 Sprite_Battler.startStateAnimation）。
var _state_anims := {}   # XBattler -> {"id": int, "node": MVAnimation}


func _update_state_animations() -> void:
	for b in sprites.keys():
		var s: XBattlerSprite = sprites[b]
		if not is_instance_valid(s):
			continue
		var want := XVisualStateFx.animation_id(b)
		var cur: Dictionary = _state_anims.get(b, {"id": 0, "node": null})
		if int(cur.id) != want:
			if cur.node != null and is_instance_valid(cur.node):
				(cur.node as MVAnimation).finish()
			cur = {"id": want, "node": null}
			if want > 0:
				var a := _start_animation(want, b, true)
				if a:
					a.external = true
					cur.node = a
			_state_anims[b] = cur
		var n = cur.node
		if n != null and is_instance_valid(n):
			var node := n as MVAnimation
			node.tick()
			if not node.playing():  # Sprite_StateAnimation.updateLoop → setupDuration：同一帧接着重播
				node.duration = node.anim.frames.size() * node.rate + 1
				node.frame = 0
			node.visible = s.visible and s.appeared
			node.modulate.a = s.seq_opacity / 255.0


## 关闭时连动画音效也跳过（正式版 Game_Battler.startAnimation 直接返回）。地图动画不受这个开关影响。
## state_ani＝状态循环动画（Sprite_Battler.startStateAnimation），不看这个开关
func _start_animation(id: int, target: XBattler, state_ani := false) -> MVAnimation:
	if id <= 0 or (not state_ani and not XConfig.flag("CombatSkillAnimation")):
		return null
	var data := XDB.rec("Animations", id)
	if not MVAnimation.usable(data):
		return null
	var ts: XBattlerSprite = sprites[target]
	# Sprite_Animation.updatePosition 用目标的帧高（_mainSprite／Sprite_Enemy.height，不含身体缩放）
	var place := func() -> Vector2:
		var h := ts.height() / ts.body_scale
		match int(data.get("position", 1)):
			0: return ts.position - Vector2(0, h)
			1: return ts.position - Vector2(0, h / 2.0)
			3: return BOX / 2.0
		return ts.position
	var a := MVAnimation.play(fx, id, place.call(), false, XConfig.battle_speed())
	if a:
		a.target = ts            # 目标闪光、隐藏作用在被打的战斗者上
		# updatePosition：每帧跟随目标；头上／中心的再随目标浮空、跳跃抬高（YEP_X_ActSeqPack2，见 XBattlerSprite.anim_lift）
		var pos := int(data.get("position", 1))
		a.follow = func() -> Vector2: return place.call() - Vector2(0, ts.anim_lift() if pos in [0, 1] else 0.0)
	return a


## Game_Actor.attackAnimationId1／2：weapons()[0] 的动画（空手 bareHandsAnimationId 1）与 weapons()[1] 的动画（没有为 0，不放）。
## YEP_WeaponAnimation 的 <Weapon Animation: x> 冻结数据里没有用到，不处理。敌人两个都是同一个攻击动画。
func _attack_animation_ids(u: XBattler) -> Array:
	if u is XActor:
		var weapons := (u as XActor).equip_list().filter(func(e): return e.kind == "weapon")
		if weapons.is_empty():
			return [1, 0]
		return [int(weapons[0].animationId), int(weapons[1].animationId) if weapons.size() > 1 else 0]
	var id := int(XDB.plugin("YEP_BattleEngineCore").get("Enemy Attack Animation", "1"))
	return [id, id]


## 普通攻击动画的 [[动画, 镜像]…]。角色：MV showActorAttackAnimation 武器 1 不镜像＋武器 2 镜像；
## MIRROR 时 YEP showActorAtkAniMirror 武器 1 镜像＋武器 2 不镜像（YEP_BattleEngineCore.js:5617）。
## 敌人只放 id1（侧视 showEnemyAttackAnimation 不镜像，MIRROR 时镜像）。
func _attack_animations(u: XBattler, mirror := false) -> Array:
	var ids := _attack_animation_ids(u)
	if u is XActor:
		return [[ids[0], mirror], [ids[1], not mirror]]
	return [[ids[0], mirror]]


func _attack_animation(u: XBattler) -> int:
	return _attack_animation_ids(u)[0]


## 伤害数字（XDamagePopup，LGP_BetterDamagePopup）。位置：敌人 = 脚底 + (0, −图高/2 + 16)（MOG Center Y-Axis），
## 角色 = 脚底；同一目标仍存活的回复弹数决定纵向锚点（XDamagePopup.anchor_y）。text: "miss" 显示 Miss。
const POPUP_Z := 7
var _popups := {}          # XBattler -> Array[XDamagePopup]
var _custom_pops := {}      # XBattler -> Array[XDamagePopup]，天启篇元素提示（头顶叠放用）


## 原版 Sprite_Battler.setupDamagePopup 每帧每个战斗者只取一个弹数（LGP popupQueue），同一次结算的几个弹数隔帧出、
## 多段技能各段按各自 ACTION EFFECT 当帧出；重制原来同帧全建、叠在一个位置（Kyo 11-06 实机 2）。POPUP_QUEUE = false 回到同帧全建。
static var POPUP_QUEUE := true
var _popup_queue := {}     # XBattler -> Array[参数]
var _popup_frame := {}     # XBattler -> 上次出弹数的物理帧


func _popup(b: XBattler, value: float, critical: bool, text := "", is_mp := false, is_tp := false) -> void:
	if not XConfig.flag("CombatDamageShow"):
		return
	if not sprites.has(b):
		return
	var args := [value, critical, text, is_mp, is_tp]
	if not POPUP_QUEUE:
		_spawn_popup(b, args)
		return
	var q: Array = _popup_queue.get(b, [])
	q.append(args)
	_popup_queue[b] = q
	if seq_player == null:
		flush_popups()  # 不在行动序列里（回合末再生、敌群事件等）：当场出，同一战斗者本帧已出过的排到下一帧


## 每物理帧在本帧结算之后（行动序列里由 XSequencePlayer 在 _step 后调；其它时候在 _physics_process）每个战斗者出一个
## 排队的弹数。先后照原版 Spriteset 里战斗者精灵的更新顺序（YEP 按画面 y 排，同 y 敌人在前），新弹数加进 Spriteset
## 的先后决定了谁被「摘掉后跳一次更新」影响（XDamagePopup.skip）。
func flush_popups() -> void:
	if not XConfig.flag("CombatDamageShow"):
		return  # LGP setupDamagePopup：伤害数字关着时不出，队列留着
	var now := Engine.get_physics_frames()
	var due := []
	for b in _popup_queue.keys():
		var q: Array = _popup_queue[b]
		if q.is_empty() or not sprites.has(b):
			_popup_queue.erase(b)
		elif _popup_frame.get(b, -1) != now:
			due.append(b)
	due.sort_custom(_sprite_order)
	for b in due:
		var q: Array = _popup_queue[b]
		_spawn_popup(b, q.pop_front())
		if q.is_empty():
			_popup_queue.erase(b)


func _sprite_order(a: XBattler, b: XBattler) -> bool:
	var ya: float = sprites[a].position.y
	var yb: float = sprites[b].position.y
	if ya != yb:
		return ya < yb
	if (a is XEnemy) != (b is XEnemy):
		return a is XEnemy
	var la: Array = logic.enemies if a is XEnemy else logic.actors
	return la.find(a) < la.find(b)


## 把排队的弹数全部出完（测试与战斗收尾用）
func drain_popups() -> void:
	for b in _popup_queue.keys():
		for args in _popup_queue[b]:
			if sprites.has(b):
				_spawn_popup(b, args)
	_popup_queue.clear()


func popups_pending() -> bool:
	return _popup_queue.values().any(func(q): return not q.is_empty())


func _spawn_popup(b: XBattler, args: Array) -> void:
	var value: float = args[0]
	var critical: bool = args[1]
	var text: String = args[2]
	var is_mp: bool = args[3]
	var is_tp: bool = args[4]
	_popup_frame[b] = Engine.get_physics_frames()
	var s: XBattlerSprite = sprites[b]
	var live: Array = _popups.get(b, []).filter(func(x): return is_instance_valid(x))
	var p := XDamagePopup.new()
	p.position = s.position + (Vector2.ZERO if b is XActor else Vector2(0, -s.height() / s.body_scale / 2.0 + 16))
	# 原版弹出数加在 Spriteset_Battle 里（LGP_BetterDamagePopup 第 665 行），在窗口层之下：在敌人血条（z 5）之上、行动顺序条／消息窗（z 8）与帮助卡（z 10）之下
	p.z_index = POPUP_Z
	if text == "state":
		p.setup_state()
	else:
		p.setup(value, is_mp, critical, text == "miss", b is XActor, live.filter(func(x): return x.is_heal()).size(), is_tp)
	fx.add_child(p)
	p.on_removed = _popup_removed
	# 原版 setupDamagePopup 建出的 Sprite_Damage 当帧就随父层更新一次（正式版读数首帧 [89, −0.3, 0.7]），之后每帧两次
	p._update()
	live.append(p)
	_popups[b] = live


## LGP customPopup(文字, 格式)：格式 2 伤害色、1 回复色，原地不动，最后 10 次淡出（设置「战斗伤害显示」关掉时不弹）
func _custom_popup(b: XBattler, text: String, format: int, at_head := false) -> void:
	if not XConfig.flag("CombatDamageShow"):
		return
	var s: XBattlerSprite = sprites[b]
	var p := XDamagePopup.new()
	if at_head:
		# T482 返修 R2（小o P1-2、P2-3）：元素提示停在受影响单位头顶（精灵脚底原点上移一个身高），不压我方脚边、不盖敌方名牌；
		# 同一目标上还没消失的提示往上叠一格，多元素同帧结算时不重叠。旧自定义跳字（黑闪等）不传 at_head，原坐标不动
		var live_c: Array = _custom_pops.get(b, []).filter(func(x): return is_instance_valid(x))
		# 按占用位分配：取最小的没被还活着的提示占用的一格（先消失的是第一条时，第三条补进第一格，不压第二条）
		var used := {}
		for x in live_c:
			used[int(x.get_meta("pop_slot", 0))] = true
		var slot := 0
		while used.has(slot):
			slot += 1
		p.set_meta("pop_slot", slot)
		var top := s.position + Vector2(0, -s.height() - 14.0 - 26.0 * slot)
		p.position = Vector2(top.x, maxf(top.y, 20.0))
		live_c.append(p)
		_custom_pops[b] = live_c
	else:
		p.position = s.position + (Vector2.ZERO if b is XActor else Vector2(0, -s.height() / s.body_scale / 2.0 + 16))
	p.z_index = POPUP_Z
	p.setup_custom(text, format)
	p.on_removed = _popup_removed
	fx.add_child(p)
	p._update()  # 同 _spawn_popup：建出当帧更新一次


## MOG_TrPopUpBattle：敌人倒下动画结束时抽定它的掉落（不论设置）；开着「掉落动画」就立即获得、弹出图标，
## 并锁住胜利时的物品发放（结算画面照样列出）。所以开着时，逃跑前打倒的敌人的掉落也会留下（同原版）。
func _enemy_collapsed(e: XEnemy) -> void:
	if _stream != null and not _stream.done:
		if not _stream_collapsed.has(e):  # P3-1：倒下→复活→再倒下只弹一次
			_stream_collapsed.append(e)  # T225：还在逐段结算，掉落要等行动结束（resolve_collapses）才定
		return
	var drops := logic.drop_snapshot(e)
	if drops.is_empty():
		return
	XDropFx.on_battle_collapse_drops(XState.current, drops, logic.auto)  # T823：不绑旧默认关开关；1档原地轻闪，2～4档入胜场快照兜底
	if not XConfig.flag("MOG_TrPopUpBattle_Key"):
		return
	var p := XDropPopup.new()
	p.setup(sprites[e], sprites[e].height(), drops.map(func(d): return XDB.rec(["", "Items", "Weapons", "Armors"][int(d.kind)], int(d.id))))
	field.add_child(p)


## BattleManager.endBattle：伤害记录随即移除（胜利时在结算镜头之前）
func _end_record() -> void:
	if record:
		remove_child(record)      # 先移出，胜利镜头收集子节点时不会收到待释放的记录窗
		record.queue_free()
		record = null


## 胜利：先发放一次奖励，再放大胜利镜头，最后显示 Olivia 的结算布局。
func _victory() -> void:
	# 新界面 2C 卡 U（T273）：最后一击这一帧先拍印盘、伤害统计第一名菱形的快照（在 _end_record、end_battle 之前），冻结在衔接层里；
	# 衔接层挂在战斗场景下、不进胜利镜头。伤害统计照旧当帧置空，节点交给衔接层只淡出。开关关、旧皮肤、没有印盘时为 null，一行不变
	var handoff := XSkin2C.handoff_make(seal_dial, record)
	if handoff != null:
		add_child(handoff)
		handoff.take_record(record)
		handoff.snapshot_drops(field)   # T291：当帧把场上史诗以上掉落（含已淡出的）拍进快照，等待期里镜头推近后再换算位置
		record = null
	_tianqi_restore_view()  # T086-a：调结算之前先还原出战栏＋在场名单，图和状态行换回发作之前的人
	boss_hp.ended()
	_close_windows()
	_end_record()
	for a in logic.alive(logic.actors):
		sprites[a].set_motion("victory")
	var before := {}
	for a in logic.actors:
		before[a] = {"exp": a.exp_total, "level": a.level}
	# 新界面 2C（T265）：结算页要知道是不是首领战（落印全套／半程），天启篇助力位不在出战名单里、也拿满经验，发经验前另拍一份快照
	var skin_info := {}
	if XSkin2C.victory_on():
		var h: XActor = logic.state.helper() if logic.state != null else null
		if h != null and not logic.actors.has(h):
			before[h] = {"exp": h.exp_total, "level": h.level}
			skin_info.helper = h
		skin_info.boss = logic.enemies.any(func(e): return XTianqiCombat.boss_or(e, boss_hp.is_meter(e) or boss_hp.is_extended_enemy(e)))
	var r := logic.rewards()
	logic.grant(r)
	XEnemyBook.on_battle_end(XState.current, book_appeared, logic.enemies)
	logic.end_battle(0)
	var params := XDB.plugin("Olivia_VictorySequenceUI")
	# Olivia BattleManager.processVictory：playVictoryMe（Victory2）再 playVictoryBgm（Ship3）。ME 在放时 AudioManager.playBgm
	# 只换上新曲、不开始放（!this._meBuffer），等 ME 放完 stopMe 从头放、0.5 秒淡入；没有 ME 时直接放
	play_me(XDB.system().get("victoryMe", {}))
	var bgm_gone := _bgm_released()
	if not bgm_gone:
		XAudio.stop_fade(bgm)
		bgm.stop()
		bgm.stream_paused = false
	var music := "" if bgm_gone else XDB.audio_path("bgm", str(params.get("Victory Screen BGM", "Ship3")))
	if music != "":
		bgm.stream = XAppearance.kept_load(music)
		bgm.volume_db = linear_to_db(float(params.get("Victory Screen BGM Volume", 90)) / 100)
		bgm.set_meta("bgm_name", str(params.get("Victory Screen BGM", "Ship3")))
		_bgm_after_me = true
		if not me.playing:
			bgm.play()
	elif not bgm_gone:
		bgm.stream = null
	# 胜利镜头（YEP_X_ActSeqPack3 战斗镜头）：镜头点从画面中心 (640,360) 移到 (700,460)、放大 1→2，
	# 都在 300 帧内线性完成；场景层位置 = −镜头点×放大 + 画面中心，并夹在放大后的画面内。结算文字不缩放。
	# 行动序列镜头还没复位完时先归位，胜利镜头从原始画面开始
	for visual in _cam_base:
		if is_instance_valid(visual):
			visual.position = _cam_base[visual]
			visual.scale = Vector2.ONE
	camera = XBattleCamera.new()
	camera.sprites = sprites
	if str(params.get("Victory Screen Zoom", "true")) == "true":
		_camera = {"from": BOX / 2.0, "to": Vector2(float(params.get("Victory Screen Zoom X", 700)), float(params.get("Victory Screen Zoom Y", 460))),
			"scale": float(params.get("Victory Screen Zoom Scale", 2)), "frames": int(params.get("Victory Screen Zoom Duration", 300)), "t": 0, "base": {}}
		# T174：站位撑开后镜头对准我方整队（XBattleLayout.VICTORY_FOCUS，回退＝false 照原版定点）
		var bodies := []
		for a in logic.actors:
			var sp: XBattlerSprite = sprites.get(a)
			if sp != null and sp.visible:
				bodies.append(Rect2(sp.home - Vector2(sp.width() / 2.0, sp.height()), Vector2(sp.width(), sp.height())))
		var focus := XBattleLayout.victory_focus(bodies, float(_camera.scale), layout_solo())
		if not focus.is_empty():
			_camera.to = focus.to
			_camera.scale = focus.scale
		for visual in get_children():
			if visual != ui and visual != low_ui and visual != record and visual != handoff and (visual is Control or visual is Node2D):
				_camera.base[visual] = visual.position
	await get_tree().create_timer(float(params.get("Victory Screen Hide Window Delay", 500)) / 1000).timeout
	for node in ui.get_children():
		if node is CanvasItem:
			node.hide()
	low_ui.hide()
	_hide_field_ui_for_result()
	await get_tree().create_timer(maxf(0, float(params.get("Victory Screen Display Delay", 1000)) / 1000 - float(params.get("Victory Screen Hide Window Delay", 500)) / 1000)).timeout
	# T823：胜利后统一播一次合并稀有掉落演出（挂机只走顶部小条绝不阻塞；非挂机 4 档停住待按后再进结算）
	await XDropFx.on_battle_victory(self, logic, r, XHangUp.is_active(XState.current))
	# 挂机中：Window_BattleVictoryActorSub 一建出就把 _victoryPhase 设回 false，结算画面不出现、直接回地图
	if XHangUp.is_active(XState.current):
		if handoff != null and is_instance_valid(handoff):
			handoff.queue_free()   # 卡 U：挂机不弹结算，衔接层等待期满直接释放
		return
	if handoff != null and is_instance_valid(handoff):
		handoff.collect_drops(field)   # 卡 U：场上还在的史诗以上掉落（镜头已推近，取这一刻的屏幕坐标）
		skin_info.handoff = handoff
	var screen := XVictoryScreen.new()
	screen.setup(r, before, logic.actors, logic.auto, skin_info)
	ui.add_child(screen)
	await screen.continued
	await victory_messages()


## T291（T273 发现②）：结算页出来时，画在 field 上的敌人名字／血条／状态图标（z 5）和首领状态胶囊（自己每帧把 visible 设回来）
## 不再压在结算页上。同 ui 那批一起在 0.5 秒隐藏；RESULT_CLEAR 关＝照旧留着。新旧皮肤都一样
func _hide_field_ui_for_result() -> void:
	if rule_strip != null and is_instance_valid(rule_strip):
		rule_strip.fade_out()  # T386：规则条随结算一并淡出
	if not XSkin2C.RESULT_CLEAR:
		return
	for e in gauges:
		if is_instance_valid(gauges[e].box):
			gauges[e].box.hide()
	if boss_panel != null and is_instance_valid(boss_panel):
		boss_panel.hide()
		boss_panel.process_mode = Node.PROCESS_MODE_DISABLED   # 不让它的 _process 又把自己显示回来
	if alien_detail != null and is_instance_valid(alien_detail):
		alien_detail.hide_card()


## 胜利后要提示的文字（饿狼「获得神之触媒」等，logic.victory_texts）。优化 O-190（ui11）：原版在结算画面期间塞进
## 战斗日志，只露约半秒、还吞掉一次确定（battlelog2）；这里改成结算画面关掉后用消息窗正常显示一次，按确定关。
## VICTORY_TEXT_MESSAGE = false 回到重制原来的样子（不显示）。挂机直接回地图时不弹（不打断挂机）。
static var VICTORY_TEXT_MESSAGE := true


func victory_messages() -> void:
	if not VICTORY_TEXT_MESSAGE or logic.victory_texts.is_empty():
		return
	message.visible = true
	for t in logic.victory_texts:
		await message.run({"lines": [str(t)]})


## 事件指令 250 播放音效（战斗里的公共事件）：同地图 XMapScene.play_se，音量／音调不读
func play_se(audio) -> void:
	var p := XDB.audio_path("se", str(audio.get("name", ""))) if audio is Dictionary else ""
	if p != "" and se:
		se.stream = load(p)
		se.play()
