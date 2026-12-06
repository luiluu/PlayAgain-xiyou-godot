extends Node
## 【cc·T730 探针，只量不断言】奈叶多段技能卡顿排查（Kyo 12-06）。不改游戏代码；跑法：
##   godot --headless --audio-driver Dummy --path <工程> res://tests/t730_nanoha_lag.tscn            （逻辑＋画面，无渲染）
##   godot --audio-driver Dummy --path <工程> res://tests/t730_nanoha_lag.tscn  T730_ONLY=scene       （有窗口，量真实帧时间）
## 环境变量：T730_ONLY=logic|scene|all（默认 all）、T730_TROOP（默认自动挑敌人最多的敌群）、T730_HITS="1,16,..."。
## 输出一行一条 T730 {...} JSON，最后 TEST_RESULT。
const BIG_HP := 1e15
var out := []


func _ready() -> void:
	_run.call_deferred()


func emit(row: Dictionary) -> void:
	out.append(row)
	print("T730 ", JSON.stringify(row))


func _run() -> void:
	XSave.dir_override = "user://test_t730_nanoha_lag"
	XConfig.path_override = XSave.dir().path_join("options.json")
	var only := OS.get_environment("T730_ONLY")
	if only == "":
		only = "all"
	var troop := int(OS.get_environment("T730_TROOP")) if OS.get_environment("T730_TROOP") != "" else _biggest_troop()
	var hits_env := OS.get_environment("T730_HITS")
	var hits_list := [1, 16, 64, 128, 256, 511, 512, 2000] if hits_env == "" else Array(hits_env.split(",")).map(func(x): return int(x))
	emit({"kind": "env", "troop": troop, "enemies": (XDB.rec("Troops", troop).get("members", []) as Array).size(), "headless": DisplayServer.get_name() == "headless", "popup_show": XConfig.flag("CombatDamageShow")})
	_skills_dump()
	if only in ["all", "logic"]:
		for sid in [5705, 5709]:
			for h in hits_list:
				_logic_case(false, troop, sid, h)
		_logic_micro(troop)
		for sid in [5703, 5706, 5696, 5710]:
			_logic_case(true, troop, sid, 1)
	if only in ["all", "scene"]:
		var scene_hits := [1, 64, 256, 511, 2000] if hits_env == "" else hits_list
		for h in scene_hits:
			await _scene_case(false, troop, 5705, h, true)
		await _scene_case(false, troop, 5705, 511, false)  # 对照：POPUP_QUEUE 关（同帧全建）
		await _scene_case(true, troop, 5706, 1, true)
		await _scene_case(true, troop, 5703, 1, true)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1, "results": [{"name": "probe_ran", "passed": true}]}))
	get_tree().quit.call_deferred(0)


## 本地临时计时（tests/t730p_tmp.gd 在时才有）
func _prof_reset() -> void:
	var c = _prof_class()
	if c != null:
		c.reset()


func _prof_dump() -> Dictionary:
	var c = _prof_class()
	if c == null:
		return {}
	var d := {}
	for k in c.acc:
		d[k] = c.acc[k] / 1000.0
	return d


func _prof_class():
	for g in ProjectSettings.get_global_class_list():
		if g["class"] == "T730P":
			return load(g.path)
	return null


func _biggest_troop() -> int:
	var best := 2
	var n := 0
	var t = XDB.table("Troops")
	for r in (t if t is Array else []):
		if r is Dictionary and (r.get("members", []) as Array).size() > n:
			n = (r.members as Array).size()
			best = int(r.id)
	return best


## 奈叶会的技能里，跟多段有关的字段（西游档／天启篇）
func _skills_dump() -> void:
	for tq in [false, true]:
		var s := _state(tq)
		var n := s.actor(XNanoha.ACTOR)
		var rows := []
		for id in n.skill_ids:
			var r := XDB.rec("Skills", int(id))
			if r.is_empty():
				continue
			var row := {"id": int(id), "name": str(r.get("name", "")), "scope": int(r.get("scope", 0)), "repeats": int(r.get("repeats", 1)), "dmg_type": int(r.get("damage", {}).get("type", 0))}
			for k in ["mpCostCurrentRate", "costHitPer", "postDamageCostRepeat"]:
				if r.has(k):
					row[k] = r[k]
			if r.has("effects") or r.has("seq"):
				row["n_effects"] = (r.get("effects", []) as Array).size()
			rows.append(row)
		emit({"kind": "skills", "tianqi": tq, "rows": rows})
	_reset_tianqi()


func _reset_tianqi() -> void:
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()


func _state(tq: bool) -> XState:
	var s: XState
	if tq:
		s = XTianqi.start_new_game(3, "jiusi", [XNanoha.ACTOR])  # 九死起 super_cap≥1，超强者奈叶能上阵
		XTianqi.take_pending()
		XTianqi._joining = true
		s.add_actor(XNanoha.ACTOR)
		XTianqi._joining = false
		s.map_id = 4
		if not s.battle_slots.has(XNanoha.ACTOR) and s.battle_slots.size() > 0:
			s.battle_slots[0] = XNanoha.ACTOR  # 量数用：直接把奈叶放进出战第一格
	else:
		_reset_tianqi()
		s = XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
		s.switches[2494] = true
		s.party.clear()
		s.battle_slots.clear()
		s.add_actor(XNanoha.ACTOR)
	XState.current = s
	var n := s.actor(XNanoha.ACTOR)
	s.switches[2494] = true  # 挑战开关：超强者奈叶才能出战
	n.change_level_mv(99)
	n.add_param(0, 1e12)  # 量数时别被敌人先打死（只抬生命上限，不影响奈叶出招伤害）
	n.param_mark_dirty()
	n.param_refresh()
	n.recover_all()
	return s


func _rig_enemies(logic: XBattleLogic) -> void:
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()


## 让 ⌊MP×比例/每段⌋＝hits：mmp 抬到够、当前 MP 设好
func _set_mp(n: XActor, skill: Dictionary, hits: int) -> void:
	var rate := float(skill.get("mpCostCurrentRate", 0.9))
	var per := float(skill.get("costHitPer", 2000))
	var mp := ceilf((hits + 0.5) * per / maxf(rate, 0.01))
	if n.mmp < mp:
		n.add_param(1, mp - n.mmp + 10.0)
		n.param_mark_dirty()
		n.param_refresh()
	n.mp = mp


func _logic(tq: bool, troop: int) -> Array:
	var s := _state(tq)
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create("0000000000000730"))
	_rig_enemies(logic)
	logic.troop_events()
	if tq and logic.actors.is_empty():
		emit({"kind": "tq_dbg", "slots": s.battle_slots, "party": s.party, "members": s.battle_members().map(func(a): return a.actor_id) if s.has_method("battle_members") else "?"})
	return [logic, s.actor(XNanoha.ACTOR)]


func _count_logs(logs: Array, sid: int) -> Dictionary:
	var lines := 0
	var extras := 0
	for l in logs:
		if l is Dictionary and l.get("skill", {}).get("id", 0) == sid and l.has("target"):
			lines += 1
			extras += (l.get("extra", []) as Array).size()
	return {"log_rows": logs.size(), "hit_lines": lines, "extra_popups": extras}


## 逻辑层：一次 act 的耗时（同一帧里同步跑完＝一次卡帧），段数 vs ms；对照同一技能关掉补段
func _logic_case(tq: bool, troop: int, sid: int, hits: int) -> void:
	var row := {"kind": "logic", "tianqi": tq, "skill": sid, "hits": hits}
	for variant in ["on", "off"]:
		var b := _logic(tq, troop)
		var logic: XBattleLogic = b[0]
		var n: XActor = b[1]
		var skill := XDB.rec("Skills", sid).duplicate(true)
		if variant == "off":
			if tq:
				continue
			skill.postDamageCostRepeat = false
		if not tq:
			_set_mp(n, skill, hits)
		else:
			n.mp = n.mmp
		var hp0: float = logic.enemies.reduce(func(a, e): return a + e.hp, 0.0)
		if ClassDB.class_exists("T730P") or true:
			_prof_reset()
		var t0 := Time.get_ticks_usec()
		var logs := logic.act(n, skill, logic.enemies[0])
		var us := Time.get_ticks_usec() - t0
		row[variant + "_prof_ms"] = _prof_dump()
		var hp1: float = logic.enemies.reduce(func(a, e): return a + e.hp, 0.0)
		row[variant + "_ms"] = us / 1000.0
		row[variant + "_dmg"] = hp0 - hp1
		row[variant + "_costmp"] = int(n.get_meta("costmp", 0))
		var cnt := _count_logs(logs, sid)
		for k in cnt:
			row[variant + "_" + k] = cnt[k]
	if row.has("off_ms") and int(row.get("on_extra_popups", 0)) > 0:
		row["per_extra_us"] = (float(row.on_ms) - float(row.off_ms)) * 1000.0 / float(row.on_extra_popups)
	emit(row)
	_reset_tianqi()


## 补段里每一下的分步单价：absorb_shield、snapshot、refresh、整条 gain（gainHp 包装链＋两次快照＋journal＋refresh）、journal 深拷贝
func _logic_micro(troop: int) -> void:
	var b := _logic(false, troop)
	var logic: XBattleLogic = b[0]
	var e: XEnemy = logic.enemies[0]
	var rc: XResourceContext = logic._new_lifecycle_resources()
	rc.labels = {b[1]: "a", e: "b"}
	var N := 2000
	var row := {"kind": "micro", "N": N}
	var t0 := Time.get_ticks_usec()
	for i in N:
		e.absorb_shield(1.0)
	row["absorb_shield_us"] = (Time.get_ticks_usec() - t0) / float(N)
	t0 = Time.get_ticks_usec()
	for i in N:
		rc.snapshot(e)
	row["snapshot_us"] = (Time.get_ticks_usec() - t0) / float(N)
	t0 = Time.get_ticks_usec()
	for i in N:
		rc.refresh(e)
	row["refresh_us"] = (Time.get_ticks_usec() - t0) / float(N)
	t0 = Time.get_ticks_usec()
	for i in N:
		e.param_mark_dirty_resource()
		e.param_refresh()
	row["dirty_param_refresh_us"] = (Time.get_ticks_usec() - t0) / float(N)
	t0 = Time.get_ticks_usec()
	for i in N:
		rc.gain(e, "hp", -1.0)
	row["gain_full_us"] = (Time.get_ticks_usec() - t0) / float(N)
	t0 = Time.get_ticks_usec()
	for i in N:
		rc._gain(e, "hp", -1.0)
	row["gain_inner_us"] = (Time.get_ticks_usec() - t0) / float(N)
	row["journal_len"] = rc.journal.size()
	t0 = Time.get_ticks_usec()
	var dup := rc.journal.slice(0, 511).duplicate(true)
	row["journal_dup511_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	row["dup_len"] = dup.size()
	emit(row)


func _new_scene(tq: bool, troop: int) -> XBattleScene:
	_state(tq)
	var scene := XBattleScene.new()
	scene.setup(troop, true, false, XDB.map(5))
	add_child(scene)
	for i in 30:
		await get_tree().physics_frame
	for i in 1200:
		if scene.inputting:
			break
		await get_tree().physics_frame
	_rig_enemies(scene.logic)
	return scene


## 画面层：act 那一帧的同步耗时＋_play 演完的帧数、墙钟、逐帧处理时间、同时存活弹字数峰值
func _scene_case(tq: bool, troop: int, sid: int, hits: int, queue: bool) -> void:
	var scene := await _new_scene(tq, troop)
	var row := {"kind": "scene", "tianqi": tq, "skill": sid, "hits": hits, "popup_queue": queue, "inputting": scene.inputting}
	XBattleScene.POPUP_QUEUE = queue
	var logic := scene.logic
	var n: XActor = XState.current.actor(XNanoha.ACTOR)
	var nb: XBattler = null
	for a in logic.actors:
		if a == n or (a is XActor and a.actor_id == XNanoha.ACTOR):
			nb = a
	if nb == null:
		nb = n
	var skill := XDB.rec("Skills", sid)
	if not tq:
		_set_mp(nb, skill, hits)
	else:
		nb.mp = nb.mmp
	row["dbg"] = {"over": logic.is_over(), "dead": nb.is_dead(), "hp": nb.hp, "actors": logic.actors.map(func(a): return a.actor_id if a is XActor else -1), "enemies": logic.enemies.size(), "frames": Engine.get_physics_frames()}
	# 走战斗画面真实路径：XBattleStream（T225 逐段结算）＋ _play；量每个物理帧之间的墙钟间隔
	var done := [false]
	var holder := [null]
	var play := func():
		if XBattleStream.PER_SEGMENT:
			scene._stream = XBattleStream.start(logic, nb, skill, logic.enemies[0])
			holder[0] = scene._stream
			await scene._play(scene._stream.out)
			scene._stream_finish()
		else:
			var lg := logic.act(nb, skill, logic.enemies[0])
			holder[0] = lg
			await scene._play(lg)
		done[0] = true
	var f0 := Engine.get_physics_frames()
	var w0 := Time.get_ticks_usec()
	var gap_max := 0.0
	var gaps := []
	var peak := 0
	var frames := 0
	var last := Time.get_ticks_usec()
	play.call()
	row["start_ms"] = (Time.get_ticks_usec() - w0) / 1000.0  # 开招那一帧同步花掉的（流式：算到第一段之前）
	var st = holder[0]
	for i in 20000:
		if done[0]:
			break
		await get_tree().physics_frame
		frames += 1
		var now := Time.get_ticks_usec()
		var g := (now - last) / 1000.0
		gaps.append(g)
		gap_max = maxf(gap_max, g)
		last = now
		var c := 0
		for ch in scene.fx.get_children():
			if ch is XDamagePopup:
				c += 1
		peak = maxi(peak, c)
	if st is XBattleStream:
		row["stream_max_pull_ms"] = st.max_pull_usec / 1000.0
		row["stream_pulls"] = st.pulls
		row["stream_start_ms"] = st.start_usec / 1000.0
		row["log_rows"] = st.out.size()
		row.merge(_count_logs(st.out, sid))
	elif st is Array:
		row.merge(_count_logs(st, sid))
	gaps.sort()
	row["gap_p50_ms"] = gaps[gaps.size() / 2] if not gaps.is_empty() else 0.0
	row["gap_p95_ms"] = gaps[int(gaps.size() * 0.95)] if not gaps.is_empty() else 0.0
	row["frames_over_33ms"] = gaps.filter(func(x): return x > 33.4).size()
	row["frames_over_100ms"] = gaps.filter(func(x): return x > 100.0).size()
	# _play 演完后弹字队列还在一帧一个地出（回合结束 PACE_GAPS 要等它出完）：接着量到弹字出完、全部消失
	var d0 := Time.get_ticks_usec()
	var dframes := 0
	var dgap := 0.0
	last = Time.get_ticks_usec()
	var dgaps := []
	for i in 20000:
		if not (scene.popups_pending() or scene._popups.values().any(func(l): return l.any(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion()))):
			break
		await get_tree().physics_frame
		dframes += 1
		var now2 := Time.get_ticks_usec()
		dgap = maxf(dgap, (now2 - last) / 1000.0)
		dgaps.append((now2 - last) / 1000.0)
		last = now2
		var c2 := 0
		for ch in scene.fx.get_children():
			if ch is XDamagePopup:
				c2 += 1
		peak = maxi(peak, c2)
	dgaps.sort()
	row["drain_frames"] = dframes
	row["drain_wall_ms"] = (Time.get_ticks_usec() - d0) / 1000.0
	row["drain_gap_max_ms"] = dgap
	row["drain_gap_p50_ms"] = dgaps[dgaps.size() / 2] if not dgaps.is_empty() else 0.0
	row["drain_gap_p95_ms"] = dgaps[int(dgaps.size() * 0.95)] if not dgaps.is_empty() else 0.0
	row["done"] = done[0]
	row["play_frames"] = Engine.get_physics_frames() - f0
	row["play_wall_ms"] = (Time.get_ticks_usec() - w0) / 1000.0
	row["frame_gap_max_ms"] = gap_max
	row["popup_peak"] = peak
	emit(row)
	XBattleScene.POPUP_QUEUE = true
	scene.queue_free()
	for i in 3:
		await get_tree().physics_frame
	_reset_tianqi()
