class_name XSequencePlayer
extends RefCounted
## YEP 行动序列的画面部分，逐物理帧复现正式版的行动机（读数见 ui_reference __seqRef 与 tests/fixtures/action_sequence_oracle.json）。
## 结算已由 XActionSequence 做完，这里只按它记下的 seq_phase / seq / seq_target / seq_end 与命中记录演出。
## 每帧顺序同 Scene_Battle.update：镜头（$gameScreen.update）→ 行动机（BattleManager.update，日志窗忙时跳过）
## → 战斗者精灵 → 技能动画（见 _tick_anims）→ 日志窗（Window_BattleLog.update：等待计数每帧 −2，否则检查等待模式，否则执行一个排队方法）。
## - 行动机：phaseChange 一帧换段（下一帧才执行该段指令）；段内指令连续执行到返回 false 为止，段空了当帧转 phaseChange；
##   target 段换下一个目标在同一帧继续；最后一段之后再一帧 endAction。
## - 返回 false（占一帧以上）的指令照正式版各插件：DISPLAY ACTION、CLEAR BATTLE LOG、WAIT 系列、MOTION、FACE、FLOAT、
##   OPACITY、HIDE/SHOW BATTLE HUD、PERFORM ACTION、MOTION WAIT（角色）、ACTION COMMON EVENT、COMMON EVENT、EVAL，
##   以及不认识的行（注释、拆坏的备注标签）。
## - ACTION EFFECT 每个命中在日志窗排 7 个方法（状态有变化再加 3 个），一帧执行一个，期间行动机不前进。
## - 正式版 WY 插件锁死战斗者坐标：移动、前进、后退、击退只计时（WAIT FOR MOVEMENT 照等），画面不动。
## - 公共事件、变量、开关、EVAL 不在这里执行（ACTION COMMON EVENT/COMMON EVENT 只占帧）。

const MESSAGE_SPEED := 16          # Window_BattleLog.messageSpeed
const LOG_WAIT_STEP := 2           # SSEP LogWaitCount Default
const ANIM_BASE_DELAY := 2         # SSEP LogAnime BaseDelay 8，Sprite_Animation.setup 里 ÷2 两次
const ANIM_NEXT_DELAY := 3         # LogAnime NextDelay 12 ÷ 4

var scene: XBattleScene
var user: XBattler
var skill: Dictionary
var tag := ""   # 回响、特效再放的来路，写在招名前面（T979）
var entries: Array = []
var pos := 0
var phase := "phaseChange"
var frame := 0
## 日志窗
var wait_count := 0
var wait_mode := ""
var methods: Array = []
var lines := 0
var base_lines: Array = []
var anims: Array = []
## 测试用：每帧（精灵更新之后）调用 on_frame.call(self)；cmds 记 [帧, 指令名]
var on_frame := Callable()
var cmds: Array = []
var done := false
## ACTION COMMON EVENT / COMMON EVENT 预约了公共事件：下一帧 BattleManager.updateEvent 占掉（事件本身不在这里执行）
var _event_pending := false
## T766 R2/R3：仅西游档李逍遥紧凑分片的 ACTION EFFECT（带 split_reactions 且 XXiaoyao.COMPACT_SEQ 为真）内含多次反击／反射时，
## 第二次及之后的结果段暂存到此队列，等前一次反击／反射的播报横幅与动画等待完成后再继续播放，避免同帧互相覆盖；其余技能与天启篇不拆段
var _pending_results: Array = []
## 正在执行的序列指令（读它的 moves 快照）
var _cur: Dictionary = {}
## 一个物理帧里行动机走几步（1＝原版逐帧）。敌群事件里的强制行动在技能动画关着时快放（XBattleScene.FORCED_FAST，O-568）
var turbo := 1
## T225 逐段结算：记录还没算完时（XBattleStream），读到末尾就调 feed.call(self) 再结算一段、把新记录接到 entries 后面；返回 false＝没有更多了
var feed := Callable()


static func create(s: XBattleScene, action: Dictionary, list: Array) -> XSequencePlayer:
	var p := XSequencePlayer.new()
	p.scene = s
	p.user = action.user
	p.skill = action.skill
	p.tag = str(action.get("tag", ""))
	p.entries = list
	return p


func play() -> void:
	var tree := scene.get_tree()
	scene.seq_player = self
	for sp in scene.sprites.values():
		sp.seq_driven = true
	while not done:
		for _k in maxi(turbo, 1):
			scene.camera.update()
			var running := _live_anims()
			if not _busy():
				_step()
			scene.flush_popups()
			for sp in scene.sprites.values():
				(sp as XBattlerSprite).seq_update()
			_tick_anims(running)
			scene.update_gauges()
			scene.apply_camera()
			if on_frame.is_valid():
				on_frame.call(self)
			_log_update()
			frame += 1
			if done:
				break
		await tree.physics_frame
	for sp in scene.sprites.values():
		sp.seq_driven = false
	for a in _live_anims():
		a.external = false
	scene.seq_player = null


func _live_anims() -> Array:
	return scene.fx.get_children().filter(func(n): return n is MVAnimation and n.is_inside_tree())


## Spriteset_Battle.update 里的动画：先移除上一帧播完的（Sprite_Base.updateAnimationSprites），再推进其余的。
## 本帧行动机新建的动画由 Sprite_Battler.updateAnimation 加进战场子节点，正式版本帧的 forEach 走不到它，下一帧才开始推进。
func _tick_anims(running: Array) -> void:
	for a in _live_anims():
		a.external = true
	for a in running:
		if is_instance_valid(a) and a.is_inside_tree():
			a.tick()


func _busy() -> bool:
	return wait_count > 0 or wait_mode != "" or not methods.is_empty()


# ---- 行动机 ----
func _step() -> void:
	if _event_pending:
		_event_pending = false
		return
	if not _pending_results.is_empty():
		var batch := _pending_results
		_pending_results = []
		_play_results_chunk(batch)
		return
	if phase == "phaseChange":
		if not _has(pos) or entries[pos].type == "seq_end":
			done = true
			return
		var e: Dictionary = entries[pos]
		pos += 1
		phase = "actionTargetList" if e.get("phase", "") == "target" else "actionList"
		return
	while _has(pos):
		var e: Dictionary = entries[pos]
		match e.type:
			"seq_phase", "seq_end":
				phase = "phaseChange"
				return
			"seq_target":
				pos += 1
			"seq":
				pos += 1
				cmds.append([frame, e.name])
				_cur = e
				if e.has("views"):
					scene.show_views(e.views)
				if not _exec(e):
					return
			_:
				if e.has("qiling_log"):
					_play_results([e])  # 法宝浸染器灵（T599 R1）：跟在不取结算记录的指令后面
				pos += 1
	phase = "phaseChange"


## T225：第 i 条在不在（不在就让 feed 再结算一段）。一条 ACTION EFFECT 的结算记录总是和它同一批到，_results 不用等
func _has(i: int) -> bool:
	while i >= entries.size():
		if not feed.is_valid() or not feed.call(self):
			return false
	return true


## 紧跟在指令后面的结算记录（命中、反击、反射、倒下）
func _results() -> Array:
	var out := []
	while pos < entries.size() and not str(entries[pos].type).begins_with("seq"):
		out.append(entries[pos])
		pos += 1
	return out


func _sprite(b) -> XBattlerSprite:
	return scene.sprites.get(b)


func _speed_frames(n: float) -> int:
	return ceili(n / (5 - XConfig.battle_speed()))


## Game_Battler.spriteCanMove：能行动（restriction < 4 且活着）。读当前指令执行时记下的快照（XActionSequence 的 moves），
## 后发生的反击致死等不影响之前指令的跳跃、移动与朝向；没有快照（旧记录）时读实时状态。
func can_move(b: XBattler) -> bool:
	var f = _cur.get("moves", {}).get(b)
	if f != null:
		return f[0]
	return b.is_alive() and not b.states().any(func(st): return int(st.get("restriction", 0)) >= 4)


## 当前指令执行时是否活着（快照）
func _alive(b: XBattler) -> bool:
	var f = _cur.get("moves", {}).get(b)
	return f[1] if f != null else b.is_alive()


func _exec(e: Dictionary) -> bool:
	var name: String = e.name
	var args: Array = e.args
	var a0: Array = e.get("a0", [])
	var cam := XConfig.flag("battleCamera")
	# ---- YEP_X_ActSeqPack3 镜头 ----
	match name:
		"CAMERA CLAMP ON", "CAMERA CLAMP OFF":
			if cam:
				scene.camera.clamp_on = name == "CAMERA CLAMP ON"
			return true
		"CAMERA FOCUS", "FOCUS CAMERA":
			if not cam:
				return true
			if a0.is_empty():
				return false
			scene.camera.focus = a0
			var t := XBattleCamera.focus_type(str(args[1]).to_upper() if args.size() > 1 else "CENTER")
			scene.camera.focus_x = t[0]
			scene.camera.focus_y = t[1]
			scene.camera.cam_dur = _speed_frames(_num(args, 2, 30))
			return true
		"CAMERA OFFSET", "OFFSET CAMERA":
			if cam and not args.is_empty():
				var v := _num(args, 1, 100)
				match str(args[0]).to_upper():
					"LEFT": scene.camera.off_x = -v
					"RIGHT": scene.camera.off_x = v
					"UP": scene.camera.off_y = -v
					"DOWN": scene.camera.off_y = v
			return true
		"CAMERA PAN", "PAN CAMERA":
			if cam and not args.is_empty():
				var v := _num(args, 1, 100)
				match str(args[0]).to_upper():
					"LEFT": scene.camera.cam_x -= v
					"RIGHT": scene.camera.cam_x += v
					"UP": scene.camera.cam_y -= v
					"DOWN": scene.camera.cam_y += v
				scene.camera.cam_dur = int(_num(args, 2, 30))
			return true
		"CAMERA SCREEN":
			return _camera_screen(args, a0) if cam else true
		"RESET CAMERA":
			scene.camera.reset(int(_num(args, 0, 30)))
			return true
		"RESET ZOOM":
			scene.camera.zoom_to(1.0, int(_num(args, 0, 30)))
			return true
		"WAIT FOR CAMERA":
			if not cam:
				return true
			wait_mode = "camera"
			return false
		"WAIT FOR ZOOM":
			if not cam:
				return true
			wait_mode = "zoom"
			return false
		"ZOOM":
			if not cam:
				return true
			var a := str(args[0]) if not args.is_empty() else ""
			var m := RegEx.create_from_string("(\\d+)([%％])").search(a)
			var s := float(m.get_string(1)) * 0.01 if m else a.to_float()
			scene.camera.zoom_to(s if s != 0.0 else 1.0, int(_num(args, 1, 30)))
			return true
	# ---- YEP_X_ActSeqPack2 ----
	if name == "ATTACK ANIMATION":
		_attack_animation(a0, args.size() > 1 and str(args[1]).to_upper() == "MIRROR")
		return true
	if name == "ENEMY EFFECT":
		if a0.is_empty():
			return true
		for t in a0:
			if t is XEnemy and args.size() > 1:
				match str(args[1]).to_upper():
					"WHITEN": _whiten(t)
					"BLINK": _sprite(t).blink()
		return true
	var sub: Array = e.get("sub", [])
	if name.begins_with("FACE ") and not sub.is_empty():
		return _face(sub, args)
	if name in ["FADE IN", "FADE OUT", "FLASH SCREEN", "TINT SCREEN", "SHAKE SCREEN"]:
		return false
	if name.begins_with("FLOAT ") and not sub.is_empty():
		_float_or_jump(sub, args, true)
		return false
	if name == "HIDE BATTLE HUD" or name == "SHOW BATTLE HUD":
		scene.ui.visible = name == "SHOW BATTLE HUD"
		return false
	if name.begins_with("JUMP ") and not sub.is_empty():
		_float_or_jump(sub, args, false)
		return true
	if name.begins_with("MOTION "):
		return _motion(name.substr(7), args, a0)
	if name.begins_with("MOVE ") and not sub.is_empty():
		return _move(sub, args, a0)
	if name.begins_with("OPACITY ") and not sub.is_empty():
		var a := str(args[0]) if not args.is_empty() else ""
		var v := -1.0
		var m := RegEx.create_from_string("(\\d+)([%％])").search(a)
		if m:
			v = clampf(floorf(float(m.get_string(1)) * 0.01 * 255.0), 0.0, 255.0)
		else:
			m = RegEx.create_from_string("(\\d+)").search(a)
			if m:
				v = float(m.get_string(1))
		if v >= 0.0:
			for t in sub:
				_sprite(t).setup_opacity(v, _speed_frames(_num(args, 1, 12)))
		return false
	match name:
		"WAIT FOR FLOAT":
			wait_mode = "float"
			return false
		"WAIT FOR JUMP":
			wait_mode = "jump"
			return false
		"WAIT FOR OPACITY":
			wait_mode = "opacity"
			return false
	# ---- YEP_X_ActSeqPack1 ----
	if RegEx.create_from_string("^(?:ADD|REMOVE)[ ](.*)[ ](?:BUFF|DEBUFF)").search(name) \
			or RegEx.create_from_string("^(?:ADD_STATE|ADD STATE|REMOVE_STATE|REMOVE STATE)[ ]\\d").search(name):
		return not a0.is_empty()
	var am := RegEx.create_from_string("ANIMATION[ ](\\d+)").search(name)
	if am:
		var id := int(am.get_string(1))
		if id <= 0 or a0.is_empty():
			return false
		_normal_animation(a0, id)
		return true
	if name in ["BGM", "MUSIC", "SONG", "BGS", "AMBIENCE", "ME", "FANFARE"]:
		return true
	if name == "BREAK ACTION" or name == "COLLAPSE" or name == "COMMON EVENT" or name in ["REFRESH STATUS", "REFRESH WINDOW"]:
		if name == "BREAK ACTION":
			phase = "phaseChange"
		if name == "COMMON EVENT":
			_event_pending = int(_num(args, 0, 0)) > 0
		_play_results(_results())
		return false
	if name.begins_with("CHANGE SWITCH") or name.begins_with("CHANGE VARIABLE") or name.begins_with("GOLD "):
		return true
	if RegEx.create_from_string("(?:GAIN|LOSE)[ ](.*)[ ](\\d+)").search(name):
		return true
	if name == "EVAL" or name == "SCRIPT":
		return args.is_empty()
	if name in ["SE", "SOUND", "SFX"]:
		_se(args)
		return true
	var hm := RegEx.create_from_string("^(HP|MP|TP)[ ]").search(name)
	if hm:
		if a0.is_empty():
			return false
		var show := args.any(func(x): return str(x).to_upper() == "SHOW")
		for g in e.get("gains", []):
			if show:
				if g[1] != "TP":
					scene._popup(g[0], -float(g[2]), false, "", g[1] == "MP")
				_push_results(false)
		return true
	# ---- YEP_BattleEngineCore ----
	match name:
		"":
			return true
		"ACTION ANIMATION":
			_action_animation(a0 if not args.is_empty() and str(args[0]) != "" else e.targets)
			return true
		"ACTION COMMON EVENT":
			_event_pending = skill.get("effects", []).any(func(ef): return int(ef.get("code", 0)) == 44 and int(ef.get("dataId", 0)) > 0)
			return false
		"ACTION EFFECT":
			if XXiaoyao.COMPACT_SEQ and bool(e.get("split_reactions", false)):
				return not _play_results_chunk(_results())
			_play_results(_results())
			return true
		"ANI WAIT", "ANIWAIT", "ANIMATION WAIT":
			wait_count = int(_num(args, 0, 0)) * XConfig.battle_speed()
			return false
		"CAST ANIMATION":
			_cast_animation()
			return true
		"CLEAR BATTLE LOG":
			_clear_log()
			return false
		"DEATH BREAK":
			_play_results(_results())
			if e.get("broke", false):
				phase = "phaseChange"
				return false
			return true
		"DISPLAY ACTION":
			methods.append(["addText", skill, user])
			return false
		"IMMORTAL":
			_play_results(_results())
			return true
		"MOTION WAIT":
			return _motion_wait(a0)
		"PERFORM ACTION":
			_perform_action()
			if user is XActor:
				wait_count += int(XDB.plugin("SSEP_BattleSpeedUp_v2").get("YEP Battle MotionWait", "20")) / _ssep()
				return false
			return true
		"PERFORM FINISH":
			_perform_finish()
			return true
		"PERFORM START":
			_sprite(user).refresh_idle()
			return true
		"WAIT":
			wait_count = _speed_frames(_num(args, 0, 0))
			return false
		"WAIT FOR ANIMATION":
			wait_mode = "animation"
			return false
		"WAIT FOR EFFECT":
			wait_mode = "effect"
			return false
		"WAIT FOR MOVEMENT":
			wait_mode = "movement"
			return false
		"WAIT FOR NEW LINE":
			if lines > (base_lines.back() if not base_lines.is_empty() else 0):
				wait_count = MESSAGE_SPEED
			return false
		"WAIT FOR POPUPS":
			wait_mode = "popups"
			return false
	# 不认识的行：BattleManager.processActionSequence 返回 false
	_play_results(_results())
	return false


func _ssep() -> int:
	return maxi(1, int(XDB.plugin("SSEP_BattleSpeedUp_v2").get("BattleSpeed (Default)", "2")))


static func _num(args: Array, i: int, fallback: float) -> float:
	if i >= args.size():
		return fallback
	var t := str(args[i]).strip_edges()
	return t.to_float() if t.is_valid_float() and t.to_float() != 0.0 else fallback


# ---- 日志窗 ----
func _log_update() -> void:
	if wait_count > 0:
		wait_count = maxi(0, wait_count - LOG_WAIT_STEP)
		return
	if wait_mode != "":
		if _waiting(wait_mode):
			return
		wait_mode = ""
	if methods.is_empty():
		return
	var m: Array = methods.pop_front()
	match m[0]:
		"addText":
			lines += 1
			scene._log_action(m[1], m[2], tag)
			wait_count = MESSAGE_SPEED
		"pushBaseLine":
			base_lines.append(lines)
		"popBaseLine":
			var b: int = base_lines.pop_back() if not base_lines.is_empty() else 0
			if lines > b:
				lines = b
				if lines == 0:
					scene._banner("")
		"waitForNewLine":
			if lines > (base_lines.back() if not base_lines.is_empty() else 0):
				wait_count = MESSAGE_SPEED
		"wait":
			wait_count = _speed_frames(float(m[1]))


func _waiting(mode: String) -> bool:
	match mode:
		"movement":
			return scene.sprites.values().any(func(s): return s.move_left > 0)
		"animation":
			anims = anims.filter(func(a): return is_instance_valid(a) and a.is_inside_tree())
			# Spriteset_Battle.isAnimationPlaying 包装：渡鸦施放特效没放完也算
			return not anims.is_empty() or (scene.raven_fx != null and scene.raven_fx.busy())
		"effect":
			return scene.sprites.values().any(func(s): return s.effect_left > 0)
		"float":
			return scene.sprites.values().any(func(s): return s.is_floating())
		"jump":
			return scene.sprites.values().any(func(s): return s.is_jumping())
		"opacity":
			return scene.sprites.values().any(func(s): return s.is_changing_opacity())
		"camera":
			return scene.camera.is_panning()
		"zoom":
			return scene.camera.is_zooming()
		"popups":
			return scene.popups_pending() or scene._popups.values().any(func(l): return l.any(func(p): return is_instance_valid(p)))
	return false


func _clear_log() -> void:
	lines = 0
	scene._banner("")


## displayActionResults：pushBaseLine ×2、popupDamage ×2、（状态变化时 pushBaseLine、waitForNewLine、popBaseLine）、
## waitForNewLine、popBaseLine ×2。外层那对 pushBaseLine／popBaseLine 是 YEP invokeAction 的，一次 invokeAction 只一对：
## 新源敌人先挨打再反击（COUNTER_AFTER_HIT）时，挨打的结果不收外层、反击的结果不开外层（新源 s104 反击致死逐帧读数）
func _push_results(status: bool, open := true, close := true) -> void:
	if open:
		methods.append(["pushBaseLine"])
	methods.append(["pushBaseLine"])
	methods.append(["popupDamage"])
	methods.append(["popupDamage"])
	if status:
		methods.append(["pushBaseLine"])
		methods.append(["waitForNewLine"])
		methods.append(["popBaseLine"])
	methods.append(["waitForNewLine"])
	methods.append(["popBaseLine"])
	if close:
		methods.append(["popBaseLine"])


## 查找同一批结果中第二次反击／反射组的起始下标；不足两次时返回 -1
static func _split_before_next_reaction(list: Array) -> int:
	var seen := 0
	for i in list.size():
		var t := str(list[i].get("type", ""))
		if t == "counter" or t == "reflect":
			seen += 1
			if seen >= 2:
				# 若该反击是 after_hit（紧跟在触发它的主击 hit 后），连同前一条主击一起留给下一段，
				# 保持 counter_next / after_hit_counter 外层 pushBaseLine/popBaseLine 成对
				if t == "counter" and bool(list[i].get("after_hit", false)) and i >= 1 and str(list[i - 1].get("type", "")) == "hit" and not bool(list[i - 1].get("counter", false)):
					return i - 1
				return i
	return -1


## 播放一段 ACTION EFFECT 结果；若包含多次反击／反射，在第二次前拆段暂存并交还播放循环，返回 true 表示已拆段需让出本帧
func _play_results_chunk(list: Array) -> bool:
	var split := _split_before_next_reaction(list)
	if split <= 0:
		_play_results(list)
		return false
	_play_results(list.slice(0, split))
	_pending_results = list.slice(split)
	return true


func _play_results(list: Array) -> void:
	for i in list.size():
		var l: Dictionary = list[i]
		match l.type:
			"hit":
				if scene._hit_visual(l):
					scene._collapse_visual(l.target)
				# 同一次 invokeAction 里「挨打→反击→反击的结果」：外层 pushBaseLine／popBaseLine 只一对
				var counter_next: bool = i + 1 < list.size() and list[i + 1].type == "counter" and list[i + 1].get("after_hit", false)
				var after_hit_counter: bool = i >= 1 and list[i - 1].type == "counter" and list[i - 1].get("after_hit", false)
				# 倒下也算状态变化（MV 结算时附加了无法战斗状态，addedStateObjects 里有它）
				# T766／T780 共用：紧凑多段中间段标 compact_hit 且无状态变化、不涉反击外层配对时，跳过冗余 7 帧空日志等待
				var has_status: bool = not (l.added.is_empty() and l.removed.is_empty()) or bool(l.died)
				# T813：非天剑*唯一的紧凑段另带 quiet_status（加减的状态都没有提示文字，结果日志只空转），状态变化不挡紧凑（倒下仍挡）
				var quiet: bool = XActionSequence.FEITIAN_COMPACT and bool(l.get("quiet_status", false)) and not bool(l.died)
				if not (bool(l.get("compact_hit", false)) and (not has_status or quiet) and not counter_next and not after_hit_counter):
					_push_results(has_status, not after_hit_counter, not counter_next)
				if l.has("wait_after"):
					methods.append(["wait", l.wait_after])  # 小猫剑圣段间 WAIT 6（XCat.cast）
			"counter":
				# displayCounter：addText 直接加一行并 wait()（等 messageSpeed），再放攻击动画、waitForAnimation
				lines += 1
				wait_count = MESSAGE_SPEED
				scene._banner(str(XDB.system().terms.messages.counterAttack).replace("%1", l.user.display_name()))
				# showAttackAnimation(反击者, [行动者])：双持角色两把武器都放（武器 2 镜像）
				for pair in scene._attack_animations(l.user):
					var a := scene._start_animation(pair[0], l.target)
					if a:
						if pair[1]:
							a.scale.x = -1.0
						anims.append(a)
				wait_mode = "animation"
			"reflect":
				# displayReflection：同 displayCounter（addText＋wait，放技能动画、waitForAnimation）
				lines += 1
				wait_count = MESSAGE_SPEED
				scene._banner(str(XDB.system().terms.messages.magicReflection).replace("%1", l.target.display_name()))
				# 技能动画走 showNormalAnimation，渡鸦施放特效包装同样换掉
				if not scene.raven_cast(user, skill, [l.user]):
					var a := scene._start_animation(int(skill.get("animationId", 0)), l.user)
					if a:
						anims.append(a)
				wait_mode = "animation"
			"battle_text":
				if l.has("qiling_log"):  # 法宝浸染器灵（T599 R1）；别的字幕在序列里照旧不播
					scene._log_add(str(l.text))
					if l.has("pop") and scene.sprites.has(l.pop.target):
						scene._custom_popup(l.pop.target, str(l.pop.text), int(l.pop.format), true)
			"collapse":
				scene.show_views(l.get("views", {}))
				scene._collapse_visual(l.target)
	scene._refresh_status(false)


# ---- 动画 ----
## Window_BattleLog.showNormalAnimation：画面中央的动画每个目标都放（不延迟），其余按目标依次延迟
func _normal_animation(targets: Array, id: int, mirror := false) -> void:
	if id <= 0:
		return
	# installRavenSkillEffectsRuntime 的 showNormalAnimation 包装：本次行动技能的动画、渡鸦放 10122～10127 时换成施放特效，不放原动画
	if id == int(skill.get("animationId", 0)) and scene.raven_cast(user, skill, targets):
		return
	var data := XDB.rec("Animations", id)
	var delay := ANIM_BASE_DELAY
	var seen := []
	for t in targets:
		if seen.has(t):
			continue
		seen.append(t)
		var a := scene._start_animation(id, t)
		if a == null:
			continue
		if mirror:
			a.scale.x = -1.0
		if int(data.get("position", 1)) != 3:
			a.wait = delay
			delay += ANIM_NEXT_DELAY
		anims.append(a)


## showAttackAnimation／showActorAtkAniMirror：双持角色两把武器各调一次 showNormalAnimation（各自从基础延迟起算）
func _attack_animation(targets: Array, mirror := false) -> void:
	for pair in scene._attack_animations(user, mirror):
		_normal_animation(targets, pair[0], pair[1])


func _action_animation(targets: Array) -> void:
	var id := int(skill.get("animationId", 0))
	if id < 0:
		_attack_animation(targets)
	else:
		_normal_animation(targets, id)


## castAnimation：备注 <Cast Animation: n>，否则按命中类型（必中 0、物理 52、魔法 51）；普通攻击、防御、物品不放
func _cast_animation() -> void:
	if XBattleLogic.is_item(skill) or user.attack_motion(skill) or int(skill.id) == XBattleLogic.GUARD_SKILL:  # YEP !isAttack()&&!isGuard()；O-478 替换普攻按技能演出时放（XBattler.attack_motion）
		return
	var id := 0
	var meta: Dictionary = skill.get("meta", {})
	if meta.has("Cast Animation"):
		id = int(str(meta["Cast Animation"]).strip_edges())
	else:
		var p := XDB.plugin("YEP_BattleEngineCore")
		id = int(p.get(["Certain Hit Animation", "Physical Animation", "Magical Animation"][clampi(int(skill.get("hitType", 0)), 0, 2)], "0"))
	if id > 0:
		_normal_animation([user], id)


func _se(args: Array) -> void:
	if args.is_empty():
		return
	var p := XDB.plugin("YEP_X_ActSeqPack1")
	var name := str(args[0])
	var path := XDB.audio_path("se", name)
	if path == "" or scene.se == null:
		return
	scene.se.stream = MVAnimation.cached_load(path)
	scene.se.volume_db = linear_to_db(_num(args, 1, float(p.get("Default Volume", "90"))) / 100.0)
	scene.se.pitch_scale = _num(args, 2, float(p.get("Default Pitch", "100"))) / 100.0
	scene.se.play()


# ---- 动作、朝向、浮空、跳跃、移动 ----
func _perform_action() -> void:
	if user is XActor:
		scene._perform_action(user, skill)
	else:
		var hm_m := XTianqiHorsemenArt.action_motion(user, skill)
		if hm_m != "":
			_sprite(user).set_motion(hm_m)
		else:
			_whiten(user)


func _whiten(b: XBattler) -> void:
	var sp := _sprite(b)
	sp.flash(Color(1, 1, 1))
	sp.effect_left = maxi(sp.effect_left, 16)


## actionPerformFinish（ASP3 先把缩放与镜头 30 帧复位）：行动者 performActionEnd，活着的全员 spriteReturnHome
func _perform_finish() -> void:
	scene.camera.zoom_to(1.0, 30)
	scene.camera.reset(30)
	for b in (scene.logic.actors + scene.logic.enemies).filter(_alive):
		var sp := _sprite(b)
		if can_move(b):
			sp.set_mirror(false)
			sp.move_left = XBattleTiming.move_frames(12)
		sp.refresh_idle()
	if user is XActor:
		_sprite(user).not_acting = true  # T206：performActionEnd 已清 acting，refreshMotion 不再按行动中播 walk
	_sprite(user).refresh_idle()


func _motion_wait(a0: Array) -> bool:
	if not a0.is_empty() and a0[0] is XActor:
		wait_count += 12
		return false
	return true


## actionMotionTarget
func _motion(kind: String, args: Array, movers: Array) -> bool:
	var k := kind.strip_edges().to_lower()
	if k == "wait":
		return _motion_wait(movers)
	if k == "standby":
		k = "wait"
	if movers.is_empty():
		return true
	var weapon := not (args.size() > 1 and str(args[1]).to_upper() == "NO WEAPON")
	for b in movers:
		var sp := _sprite(b)
		match k:
			"attack":
				if b is XActor:
					var v := (b as XActor).attack_visual()
					sp.set_motion("swing" if XAppearance.cat_visual(b) else v.motion)  # 小猫剑圣 performAttack 包装：改挥舞
					if int(v.image) > 0:
						sp.start_weapon(int(v.image))
				elif b is XEnemy and XSvEnemy.is_sv(b as XEnemy):  # Game_Enemy.performAttack：forceMotion(attackMotion)＋startWeaponAnimation(weaponImageId)
					var ev := XSvEnemy.attack_visual(b as XEnemy)
					sp.set_motion(ev.motion)
					if int(ev.image) > 0:
						sp.start_weapon(int(ev.image))
			"randattack":
				var rng := RandomNumberGenerator.new()
				rng.randomize()
				sp.set_motion(["thrust", "swing", "missile"][rng.randi() % 3])
			"thrust", "swing", "missile":
				sp.set_motion(k)
				if b is XActor and weapon:
					var v := (b as XActor).attack_visual()
					if int(v.image) > 0:
						sp.start_weapon(int(v.image))
				elif b is XEnemy and weapon and XSvEnemy.is_sv(b as XEnemy):
					var ev := XSvEnemy.attack_visual(b as XEnemy)
					if int(ev.image) > 0:
						sp.start_weapon(int(ev.image))
			"walk", "move":
				sp.set_motion("walk")
			"damage", "hit":
				sp.set_motion("damage")
			_:
				sp.set_motion(k if k in ["wait", "chant", "guard", "evade", "skill", "spell", "item", "escape", "victory",
					"dying", "abnormal", "sleep", "dead"] else "wait")
	return false


func _face_point(b: XBattler, px: float, away := false) -> void:
	if not can_move(b):
		return
	var sp := _sprite(b)
	var right := sp.position.x > px
	# 角色朝左为正向：点在左边时朝前；敌人朝右为正向
	var forward := right if b is XActor else not right
	sp.set_mirror(forward == away)


func _face(movers: Array, args: Array) -> bool:
	var cmd := str(args[0]).to_upper() if not args.is_empty() else ""
	match cmd:
		"FORWARD", "NORMAL":
			for b in movers:
				if can_move(b):
					_sprite(b).set_mirror(false)
		"BACKWARD", "MIRROR":
			for b in movers:
				if can_move(b):
					_sprite(b).set_mirror(true)
		"HOME", "ORIGIN":
			for b in movers:
				_face_point(b, _sprite(b).home.x)
		_:
			var away := cmd.begins_with("AWAY FROM ")
			var spec := cmd.substr(10) if away else cmd
			var group: Array = _cur.get("face_group", []) if _cur.has("face_group") \
				else XActionSequence.create(scene.logic, user, skill, []).visual_targets(spec)
			if group.is_empty():
				return false
			var x := 0.0
			for t in group:
				x += _sprite(t).position.x
			for b in movers:
				_face_point(b, x / group.size(), away)
	return false


func _float_or_jump(movers: Array, args: Array, is_float: bool) -> void:
	var cmd := str(args[0]) if not args.is_empty() else ""
	var frames := _speed_frames(_num(args, 1, 12))
	var peak := 1.0
	var pixels := 0.0
	var m := RegEx.create_from_string("(\\d+)([%％])").search(cmd)
	if m:
		peak = float(m.get_string(1)) * 0.01
	else:
		m = RegEx.create_from_string("(\\d+)").search(cmd)
		if m:
			pixels = float(m.get_string(1))
			peak = 0.0
	for b in movers:
		if not can_move(b):
			continue
		var sp := _sprite(b)
		var rate := peak + pixels / sp.frame_size().y
		if is_float:
			sp.setup_float(rate, frames)
		else:
			sp.setup_jump(rate, frames)


## actionMove：坐标被锁，只记移动帧数、动作与朝向（与目标位置比较）
func _move(movers: Array, args: Array, dest: Array) -> bool:
	var cmd := str(args[0]).to_upper() if not args.is_empty() else ""
	var frames := 12.0
	match cmd:
		"HOME", "ORIGIN", "RETURN":
			frames = _num(args, 1, 12)
			for b in movers:
				_start_move(b, frames)
				_sprite(b).set_motion("walk" if cmd != "RETURN" else "evade")
				if cmd != "RETURN":
					_face_point(b, _sprite(b).home.x)
				elif can_move(b):
					_sprite(b).set_mirror(false)
			return true
		"FORWARD", "FORWARDS", "BACKWARD", "BACKWARDS":
			frames = _num(args, 2, 12)
			for b in movers:
				_start_move(b, frames)
				_sprite(b).set_motion("walk")
				if can_move(b):
					_sprite(b).set_mirror(cmd.begins_with("BACKWARD"))
			return true
		"POINT", "POSITION", "COORDINATE", "SCREEN", "SCREEN POS", "COORDINATES":
			frames = _num(args, 3, 12)
			for b in movers:
				_start_move(b, frames)
				_sprite(b).set_motion("walk")
			return true
	if dest.is_empty():
		return false
	frames = _num(args, 2, 12)
	var x := 0.0
	for t in dest:
		x += _sprite(t).position.x
	for b in movers:
		_start_move(b, frames)
		_face_point(b, x / dest.size())
	return true


func _start_move(b: XBattler, frames: float) -> void:
	if can_move(b):
		_sprite(b).move_left = XBattleTiming.move_frames(int(frames))


func _camera_screen(args: Array, a0: Array) -> bool:
	if args.is_empty():
		return true
	var cmd := str(args[0]).to_upper()
	var c := scene.camera
	var points := {"TOP LEFT": Vector2(0, 0), "UPPER LEFT": Vector2(0, 0), "FAR LEFT": Vector2(0, 360), "ABSOLUTE LEFT": Vector2(0, 360),
		"BOTTOM LEFT": Vector2(0, 720), "LOWER LEFT": Vector2(0, 720), "TOP CENTER": Vector2(640, 0), "UPPER CENTER": Vector2(640, 0),
		"CENTER": Vector2(640, 360), "MIDDLE": Vector2(640, 360), "BOTTOM CENTER": Vector2(640, 720), "LOWER CENTER": Vector2(640, 720),
		"TOP RIGHT": Vector2(1280, 0), "UPPER RIGHT": Vector2(1280, 0), "FAR RIGHT": Vector2(1280, 360), "ABSOLUTE RIGHT": Vector2(1280, 360),
		"BOTTOM RIGHT": Vector2(1280, 720), "LOWER RIGHT": Vector2(1280, 720)}
	if points.has(cmd):
		c.cam_x = points[cmd].x
		c.cam_y = points[cmd].y
		c.cam_dur = int(_num(args, 1, 30))
		return true
	if cmd in ["POINT", "POSITION", "COORDINATE", "SCREEN", "SCREEN POS", "COORDINATES"]:
		c.cam_x = _num(args, 1, 0)
		c.cam_y = _num(args, 2, 0)
		c.cam_dur = int(_num(args, 3, 30))
		return true
	if a0.is_empty():
		return false
	var t := XBattleCamera.focus_type(str(args[1]).to_upper() if args.size() > 1 else "")
	c.cam_x = c.target_pos_x(a0, t[0])
	c.cam_y = c.target_pos_y(a0, t[1])
	c.cam_dur = int(_num(args, 2, 30))
	return true
