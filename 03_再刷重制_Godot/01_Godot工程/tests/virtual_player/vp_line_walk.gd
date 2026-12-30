extends "res://tests/virtual_player/virtual_player.gd"
## 【cc·T976】启封走线：在爬塔机器人上加「一条线从开局走到结局」，只查走不走得通，不看输赢数字。用法见 07_开发环境/走线.py。
## 走路、对话、选项、战斗、读档都沿用爬塔机器人的按键；这里只多做：开局去宿主那里领福利、选指定的线、
## 34～36 层的门、每层记一行（WALK_ROW）、隔几层和关键剧情后存读对比、指定的几处故意打输。
## 必胜／必输只在这个工具里改场上数值（_battle_help），不进游戏代码；战斗照样逐回合打完。

const LINE_INDEX := {"war": 0, "death": 1, "plague": 2, "famine": 3}
const SAVE_EVERY := 5
const HP_UP := 5.0e12               # 比攻击高五十倍：中了魅惑、混乱互打时也不能一刀打死自己人
const ATK_UP := 1.0e11
const HELP_MAX := 1.0e13
## 塔门进 20 层直接到这张图，不再打拦路的敌群（T988）
const FLOOR20_MAP := 116
const GATE_TROOP := 453
## 开局福利：[宿主事件号, 选单条目]。每样跑两趟，第二趟还能领到同样的东西就记「重复给」
const WELFARE := [[101, "开局补给"], [101, "寻宝诀下篇"], [6, "限时免费治疗"]]
## 存读对比不看的：在线秒数、存档次数、读档时重取的抽奖随机流、一直在走动的大厅路人、画面淡入的计时
const SAVE_IGNORE := ["playSeconds", "saveCount", "lotteryRandom", "mapEvents", "screen"]
## 断点种类的编号（云端结果只带编号）
const KINDS := ["卡死", "卡住", "走不动", "报错", "落点", "走不到", "层数", "剧情", "没给", "重复给", "存档", "存读不一致", "必胜没赢", "必输没输", "加成没减净"]
const OPEN_TICKS := 2000              # 这么多步还没进大厅：开局画面来回兜圈子，看门狗认不出来
const FLOOR_MINUTES := 25.0           # 必胜同一层走这么久还没过去：记「走不动」收工
const REAL_FLOOR_MINUTES := 15.0      # 真打同一层防死循环上限（分钟）；到上限照实记过不去收工

var line := ""
var must_win := true
var lose_at: Array = []               # 故意打输的地方：opening／层号，每处一次
var rows: Array = []                  # 每层一行
var issues: Array = []                # 断点 {floor, kind, what, map, at, tick}
var saves_checked := 0
var _row := {}
var _row_state := {}
var _errors: ErrorLog
var _helped: XBattleScene = null
var _help_actors: Array = []
var _losing := false
var _lost: Array = []
var _welfare: Array = []
var _welfare_seen := {}
var _welfare_now: Array = []
var _welfare_before := {}
var _welfare_tries := 0
var _save_due := ""
var _saved_dict := {}
var _story_seen: Array = []
var _land_map := -1
var _land_wait := 0
var _fallen := 0
var _save_tries := 0


class ErrorLog extends Logger:
	var lock := Mutex.new()
	var list: Array = []
	func _log_error(function: String, file: String, line_no: int, code: String, rationale: String, _editor: bool, type: int, _bt: Array) -> void:
		if type == ERROR_TYPE_WARNING:
			return
		lock.lock()
		list.append("%s:%d %s %s" % [file, line_no, function, rationale if rationale != "" else code])
		lock.unlock()
	func take() -> Array:
		lock.lock()
		var out := list
		list = []
		lock.unlock()
		return out


func setup_walk(key: String, win: bool, lose: Array) -> void:
	line = key
	must_win = win
	lose_at = lose if win else lose.filter(func(x): return str(x).strip_edges() != "")
	mode = "climb"
	stalemate_turns = 150 if win else 60  # 必胜要把整场打完；真打 60 回合分不出胜负判僵局认输去加刷
	if must_win:
		for sw in ["equip_enabled", "farm_enabled", "zhenqi_enabled", "orbs_enabled", "race_enabled", "lottery_enabled", "spend_enabled",
				"fabao_enabled", "feed_enabled", "bag_enabled", "upgrade_enabled", "advance_enabled", "fragments_enabled", "guard_shop_enabled",
				"blood_enabled", "brand_enabled", "skill_upgrade_enabled", "training_enabled", "jinran_enabled", "runewords_enabled",
				"qiyin_enabled", "trumpet_enabled", "secrets_enabled", "daofa_enabled", "abyss_enabled"]:
			set(sw, false)
	else:
		pass_after = 0                    # 真打严禁放水
		climb_max_defeats = 5             # 真打单层试打上限（5 次真打＋4 轮渐进加刷，到上限照实记过不去）
	_welfare = WELFARE + WELFARE


func _retry_timed_out() -> bool:
	if super._retry_timed_out():
		return true
	if not must_win and not _row.is_empty():
		var lim := int(REAL_FLOOR_MINUTES * 60000.0)
		if Time.get_ticks_msec() - int(_row.get("msec", _t0)) >= lim:
			return true
	return false


func _ready() -> void:
	_errors = ErrorLog.new()
	OS.add_logger(_errors)


func _exit_tree() -> void:
	OS.remove_logger(_errors)


# ---------------------------------------------------------------- 记账

## ref：不带中文的线索（奖励键、敌群号、字段路径、脚本行），云端结果里只剩它
func _issue(kind: String, what: String, ref := "") -> void:
	var it := {"floor": _floor, "code": KINDS.find(kind), "ref": ref, "kind": kind, "what": what, "map": _last_map, "tick": ticks,
		"at": [XState.current.x, XState.current.y] if XState.current != null else []}
	if issues.any(func(x): return x.floor == it.floor and x.kind == kind and x.what == what):
		return
	issues.append(it)
	print("WALK_ISSUE=" + JSON.stringify(it))


func _bag(st: XState) -> Dictionary:
	var out := {}
	for id in st.items:
		if int(st.items[id]) != 0:
			out[str(id)] = int(st.items[id])
	return out


## 福利要连精魂、积分一起比
func _purse(st: XState) -> Dictionary:
	var out := _bag(st)
	out["gold"] = int(st.gold)
	out["points"] = int(st.variable(XState.ECO_SCORE_VAR))
	return out


func _gains(before: Dictionary, now: Dictionary) -> Dictionary:
	var out := {}
	for id in now:
		var n: int = now[id] - int(before.get(id, 0))
		if n > 0:
			out[id] = n
	return out


## 纯 ASCII 练度快照（供云端无损收回，避免 clean() 删中文键/值）
func _build_snapshot(st: XState) -> Dictionary:
	if st == null:
		return {}
	var team: Array = st.battle_members()
	var lvs: Array = team.map(func(a): return int(a.level))
	var lv_sum := 0
	var lv_min := 999
	var lv_max := 0
	var atk_sum := 0.0
	var hp_sum := 0.0
	var sk_sum := 0.0
	var sk_cnt := 0
	var jinran_max := 0
	var rw_cnt := 0
	var orb_cnt := 0
	var qiyin_cnt := 0
	var trumpet_cnt := 0
	var secret_cnt := 0
	var daofa_cnt := 0
	var supers := 0
	for a in team:
		var lv := int(a.level)
		lv_sum += lv
		lv_min = mini(lv_min, lv)
		lv_max = maxi(lv_max, lv)
		atk_sum += maxf(float(a.atk), float(a.mat))
		hp_sum += float(a.mhp)
		if Growth.tier_rank(a.actor_id) == 2:
			supers += 1
		if XTianqiSkillLevel.groups_on(st):
			for r in a.mastery_group.values():
				if r is Array and r.size() >= 1:
					sk_sum += float(int(r[0]))
					sk_cnt += 1
		var jit = XTianqiJinran.bound_item(st, a.actor_id)
		if jit is Dictionary:
			jinran_max = maxi(jinran_max, int(XTianqiJinran.state_of(jit).get("tier", 1)))
		if not XTianqiRunewords.active_of(a, st).is_empty():
			rw_cnt += 1
		for eq in a.equips:
			if not (eq is Dictionary) or eq.is_empty():
				continue
			if XTianqiQiyinEquip.is_qiyin(eq):
				qiyin_cnt += 1
			for slot in XOrbs.slots(eq).size():
				if not XOrbs.gem_in_slot(eq, slot).is_empty():
					orb_cnt += 1
		trumpet_cnt += XTianqiTrumpet.learned(a).size()
		secret_cnt += XTianqiSecrets.used_slots(a, st)
		daofa_cnt += XTianqiBrandRealm.daofa_learned_count(a, st)
	var train_lv := 0
	if XTianqiMoney.training_on(st):
		for p in 8:
			train_lv += XTianqiMoney.training_level(st, p)
	var abyss_cnt := 0
	for eq in XTianqi.all_gear(st):
		if eq is Dictionary and bool(eq.get("_codexMerchant29", false)):
			abyss_cnt += 1
	var helper = st.helper()
	var helper_super := 1 if (helper != null and Growth.tier_rank(helper.actor_id) == 2) else 0
	var n := maxi(1, team.size())
	return {
		"lv_avg": snappedf(float(lv_sum) / float(n), 0.1),
		"lv_min": 0 if team.is_empty() else lv_min,
		"lv_max": lv_max,
		"levels": lvs,
		"party": st.battle_slots.slice(0, 5),
		"supers": supers,
		"helper_super": helper_super,
		"atk_avg": roundi(atk_sum / float(n)),
		"hp_avg": roundi(hp_sum / float(n)),
		"skill_lv": snappedf(sk_sum / float(maxi(1, sk_cnt)), 0.1) if sk_cnt > 0 else 0.0,
		"train_lv": train_lv,
		"jinran_tier": jinran_max,
		"rw_cnt": rw_cnt,
		"orb_cnt": orb_cnt,
		"qiyin_cnt": qiyin_cnt,
		"trumpet_cnt": trumpet_cnt,
		"secret_cnt": secret_cnt,
		"daofa_cnt": daofa_cnt,
		"abyss_cnt": abyss_cnt,
		"gold": int(st.gold),
	}


func _classify_block(why: String) -> Array:
	# 返回 [end_code, outcome, block_code]（全纯 ASCII）
	if why == "过层" or why == "通关":
		return ["cleared", "win", ""]
	if why == "读档退回":
		return ["reloaded", "reloaded", ""]
	if why == "时间用完":
		return ["timeout", "timeout", "time_limit"]
	if aborted != "":
		if aborted.contains("同一句对话"):
			return ["aborted", "abort", "msg_loop"]
		return ["aborted", "abort", "watchdog_abort"]
	if why.contains("打不过"):
		return ["blocked", "blocked", "guardian_defeat_cap"]
	if why.contains("找不到守层者"):
		return ["blocked", "blocked", "guardian_not_found"]
	if why.contains("走不动") or why.contains("真打超时"):
		return ["blocked", "blocked", "floor_timeout"]
	if why.contains("开不了局"):
		return ["blocked", "blocked", "open_timeout"]
	if why.contains("塔门连着"):
		return ["blocked", "blocked", "door_idle"]
	return ["stopped", "stop", "stopped"]


func _close_row(why: String) -> void:
	if _row.is_empty():
		return
	var st := XState.current
	var cls := _classify_block(why)
	_row["end"] = why
	_row["end_code"] = str(cls[0])
	_row["outcome"] = str(cls[1])
	_row["block_code"] = str(cls[2])
	_row["passed"] = why in ["过层", "通关"]  # 云端结果去掉中文，汇总表认这一格
	_row["sec"] = snappedf((Time.get_ticks_msec() - int(_row.msec)) / 1000.0, 0.1)
	_row["stuck"] = stuck_log.size() - int(_row.stuck0)
	_row["issues"] = issues.filter(func(x): return int(x.floor) == int(_row.floor)).size()
	# 真打汇总：回合、重打次数、试打真打/缓存计数、样本战果、当时练度（纯 ASCII；T995 P1-2/P2-2/P3-1）
	var frow := _floor_row() if not floor_log.is_empty() and int(floor_log[-1].floor) == int(_row.floor) else {}
	var retries := int(frow.get("defeats", 0))
	var sample_losses := int(frow.get("sample_defeats", 0))
	var sample_real := int(frow.get("sample_real", 0))
	var sample_cached := int(frow.get("sample_cached", 0))
	var grind_n := int(frow.get("grind_battles", 0))
	var dungeon_n := int(frow.get("dungeon_kills", 0))
	var turns_win := 0
	var turns_last := 0
	var last_troop := 0
	var trial_troops := [901, 823, 770]  # 心魔／天劫：不算守层者战（P3-1）
	for b in _row.get("battles", []):
		if not (b is Dictionary):
			continue
		var bt := int(b.get("troop", 0))
		if str(cls[1]) != "win" and trial_troops.has(bt):
			continue
		turns_last = int(b.get("turn", 0))
		last_troop = bt
		if str(cls[1]) == "win" and int(b.get("result", -1)) == 0 and not bool(b.get("lose", false)):
			turns_win = turns_last
	var sf: Array = frow.get("sample_fights", [])
	var dealt_pct := -1
	var peak_pct := -1
	var turn_peak_pct := -1
	if not sf.is_empty() and sf[-1] is Dictionary:
		var last_s: Dictionary = sf[-1]
		if str(cls[1]) != "win" or turns_last == 0:
			turns_last = int(last_s.get("turns", 0))
			last_troop = int(last_s.get("troop", 0))
		dealt_pct = int(last_s.get("dealt_pct", -1))
		peak_pct = int(last_s.get("peak_pct", -1))
		turn_peak_pct = int(last_s.get("turn_peak_pct", -1))
	elif not battles.is_empty():
		var lb: Dictionary = battles[-1]
		var lbt := int(lb.get("troop", 0))
		if int(lb.get("floor", -1)) == int(_row.floor) and lb.has("hp0") and (str(cls[1]) == "win" or not trial_troops.has(lbt)):
			dealt_pct = roundi(100.0 * (1.0 - float(lb.get("hp", lb.hp0)) / maxf(1.0, float(lb.hp0))))
	_row["turns_win"] = turns_win
	_row["turns_last"] = turns_last
	_row["retries"] = retries
	_row["sample_losses"] = sample_losses
	_row["sample_real"] = sample_real
	_row["sample_cached"] = sample_cached
	_row["grind"] = grind_n
	_row["dungeon"] = dungeon_n
	_row["last_troop"] = last_troop
	_row["dealt_pct"] = dealt_pct
	_row["peak_pct"] = peak_pct
	_row["turn_peak_pct"] = turn_peak_pct
	_row["build"] = _build_snapshot(st)
	if st != null and _row_state.has("bag"):
		_row["items"] = _gains(_row_state.bag, _bag(st))
		_row["gold"] = int(st.gold) - int(_row_state.gold)
		_row["gear"] = XTianqi.all_gear(st).size() - int(_row_state.gear)
	for k in ["msec", "stuck0"]:
		_row.erase(k)
	rows.append(_row)
	print("WALK_ROW=" + JSON.stringify(_row))
	_row = {}


func _open_row(st: XState) -> void:
	_row = {"line": line, "floor": _floor, "msec": Time.get_ticks_msec(), "stuck0": stuck_log.size(), "battles": [], "errors": 0, "saves": 0, "maps": []}
	_row_state = {"bag": _bag(st), "gold": st.gold, "gear": XTianqi.all_gear(st).size()}


## 过完一层：层数只能加一；使徒、影子、骑士、抽角色该给的要在账上，且只有一份
func _check_floor(st: XState, done: int, now: int) -> void:
	if now != done + 1:
		_issue("层数", "打完第 %d 层，层数变成 %d" % [done, now])
	if done == 20 and not _row.is_empty():
		var trips: Array = _row.maps.filter(func(m): return int(m) != LOBBY)
		if trips.is_empty() or int(trips[0]) != FLOOR20_MAP or _row.battles.any(func(b): return int(b.troop) == GATE_TROOP):
			_issue("走不到", "进 20 层没有直接到地图 %d：到过 %s，打过敌群 %s" % [FLOOR20_MAP, str(_row.maps), str(_row.battles.map(func(b): return int(b.troop)))], "gate20")
	if done == 20 or done > 20 and rows.any(func(r): return int(r.floor) == 20):  # 这一趟打过第 20 层：钱包（D568）有且只有一件
		var wallets := XTianqi.all_gear(st).filter(func(g): return g is Dictionary and str(g.get("kind", "")) == "armor" and int(g.get("base", 0)) == XTianqiDrop.WALLET).size()
		if not XTianqiDrop.wallet_claimed(st) or wallets != 1:
			_issue("重复给" if wallets > 1 else "没给", "第 20 层守层者的钱包应有 1 件，实有 %d 件，领取记录 %s" % [wallets, XTianqiDrop.wallet_claimed(st)], "wallet=%d" % wallets)
	if XTianqi.line_of(st) == "" or done < 6:
		return
	var want: Array = ["seal_%s_opening" % line]
	for n in [10, 20, 30]:
		if done >= n:
			want.append("seal_%s_apostle%d" % [line, n])
	if done >= 35:
		want.append("relic_%s_half" % line)
	if done >= 36:
		want.append("relic_%s_full" % line)
	_check_rewards(st, want)


func _check_rewards(st: XState, want: Array) -> void:
	for key in want:
		if not XTianqiRewards.got(st, key):
			_issue("没给", "奖励 %s 没有领取记录" % key, str(key))
	var n := XTianqi.all_gear(st).filter(func(g): return g is Dictionary and str(g.get(XTianqiRewards.FIELD, {}).get("line", "")) == line).size()
	if n < want.size():
		_issue("没给", "净印和遗物应有 %d 件，身上和背包里只有 %d 件" % [want.size(), n])
	elif n > want.size():
		_issue("重复给", "净印和遗物应有 %d 件，实有 %d 件" % [want.size(), n])


## 结局落定：通关记录、节点、抽角色次数
func _check_end(st: XState) -> void:
	_check_floor(st, 36, 37)
	var p := XTianqiLine.progress(line, st)
	if not bool(p.get("cleared", false)) or not bool(st.flags.tianqi.get("reincarnate", false)):
		_issue("没给", "打赢 36 层，通关标记没记上")
	for beat in XTianqiLine.data(line).get("beats", {}):
		if not XTianqiLine.seen(line, st, str(beat)):
			_issue("剧情", "楼层节点 %s 一路没出现" % beat, str(beat))
	for n in [34, 35, 36]:
		var c := XTianqiRewards.cores(st).filter(func(x): return str(x.get("from", "")) == str(n)).size()
		if c != 1:
			_issue("没给" if c == 0 else "重复给", "第 %d 层的终焉核有 %d 颗" % [n, c], "core%d=%d" % [n, c])
	if XTianqi.draw_ready(st):
		_issue("没给", "通关抽角色还有次数没抽：该抽 %d 次，抽了 %d 次" % [XTianqi.draws_earned(st), XTianqi.draws_used(st)])


# ---------------------------------------------------------------- 每一步

func _note_screen(obs: Dictionary) -> void:
	super(obs)
	for e in _errors.take():
		if not _row.is_empty():
			_row.errors += 1
		_issue("报错", str(e), str(e).get_slice(" ", 0))
	if obs.has("map") and obs.map.map_id != _land_map:
		_land_map = obs.map.map_id
		_land_wait = 3
		if not _row.is_empty() and not _row.maps.has(_land_map):
			_row.maps.append(_land_map)
	elif _land_wait > 0 and obs.screen == "map" and not obs.map.player.is_moving():
		_land_wait -= 1                   # 只查真要玩家自己走的图；剧情里一路说完就送走的不算
		if _land_wait == 0:
			_check_landing(obs.map)
	if rows.is_empty() and _row.is_empty() and ticks > OPEN_TICKS and climb_stop == "":
		_issue("走不动", "走了 %d 步还没开成局，停在 %s" % [OPEN_TICKS, obs.screen], str(obs.screen))
		climb_stop = "开不了局"
	if not _row.is_empty() and Time.get_ticks_msec() - int(_row.msec) > (FLOOR_MINUTES if must_win else REAL_FLOOR_MINUTES) * 60000.0:
		if must_win:
			_issue("走不动", "同一层走了 %d 分钟还没过去" % int(FLOOR_MINUTES))
			climb_stop = "第 %d 层走不动" % _floor
		else:
			climb_stop = "第 %d 层真打超时（超过 %d 分钟）" % [_floor, int(REAL_FLOOR_MINUTES)]


func _check_landing(map: XMapScene) -> void:
	var p: MVPlayer = map.player
	if not [2, 4, 6, 8].any(func(d): return p.can_pass_at(p.grid, d)):
		_issue("落点", "传到地图 %d 的 %s，四面都走不出去" % [map.map_id, str(p.grid)])
		return
	var door := _find_event(map, func(x): return x.event_id == _door_id) if map.map_id == LOBBY and _door_id > 0 else null
	if door != null:
		var dist: Dictionary = _bfs(p).dist
		if not [2, 4, 6, 8].any(func(d): return dist.has(p.tilemap.round_cell(door.grid + MVCharacter.dir_offset(d)))):
			_issue("落点", "传到大厅的 %s，走不到塔门" % str(p.grid))


func _watchdog(obs: Dictionary) -> bool:
	var n := stuck_log.size()
	var hit := super(obs)
	if stuck_log.size() > n:
		_issue("卡死" if aborted != "" else "卡住", "画面 %s 有 %d 帧没变化：%s" % [obs.screen, stuck_frames * (4 if obs.screen == "battle" else 1), str(transcript.slice(-1))], "%s:%d" % [obs.screen, int(_last_map)])
	return hit


func _act(obs: Dictionary) -> void:
	if obs.has("entry"):                  # 证道的「全灭删档」二次确认：光标默认停「再想想」，挪到确认那枚
		var dlg = obs.entry.find_child("ZhengdaoConfirm", true, false)
		if dlg is XSkinConfirm and not dlg.is_queued_for_deletion():
			await _tap("accept" if dlg.index == 0 else "left")
			await _frames(4)
			return
	if obs.screen == "map_busy":
		var layer: Node = obs.map.get_node_or_null("TianqiLineCards")
		if layer != null and layer.get_child_count() > 0:
			var cards: XTianqiLineCards = layer.get_child(0)
			if not cards._done:
				await _tap("right" if cards.index != int(LINE_INDEX[line]) else "accept")
				await _frames(2)
				return
	await super(obs)


func _choice_override(choices: Array) -> int:
	if choices.size() == 2 and str(choices[0]) == "挑战" and str(choices[1]) == "返回大厅":
		return 0                          # 34～36 层进图后问上不上
	if choices.size() == 2 and str(choices[0]) == "确定" and str(choices[1]) == "返回":
		return 0
	if _intent != "welfare" or _welfare_now.is_empty():
		return -1
	if _welfare_now[2] and choices.has(XTianqiWelfare.BACK):
		return choices.find(XTianqiWelfare.BACK)
	if int(_welfare_now[0]) == XTianqiWelfare.EVENT_ID and choices.has(XTianqiHall.LEAVE):
		return choices.find(XTianqiHall.LEAVE) if _welfare_now[2] else 0   # 方桌执事：先进「赠礼」那一项，条目在下一层
	if choices.has(XTianqiHall.LEAVE) or choices.has(XTianqiWelfare.BACK):
		for i in choices.size():
			if str(choices[i]).contains(str(_welfare_now[1])):
				_welfare_now[2] = true
				return i
		return choices.find(XTianqiHall.LEAVE)
	return 0


func _act_climb(obs: Dictionary) -> void:
	var st := XState.current
	var now := int(st.variable(FLOOR_VAR))
	var before := _floor
	if now != before:
		if before >= 0 and now > before:
			_check_floor(st, before, now)
			if before % SAVE_EVERY == 0 or before >= 33:
				_save_due = "过第 %d 层" % before
			_close_row("过层")
		elif before >= 0:
			_close_row("读档退回")
			_door_id = 0                  # 证道输了是删档重开，旧的塔门号不作数
	if XTianqiSummit.top_cleared(st):
		_check_end(st)
		if _saved_dict.is_empty() and not _story_seen.has("end"):
			_story_seen.append("end")
			_save_due = "结局"
		if (_save_due == "" or _on_one_life(st)) and _saved_dict.is_empty():
			_mark("line_cleared")
			climb_stop = "通关"
			return
	await super(obs)
	if _row.is_empty() and _floor >= 0 and climb_stop == "" and XState.current != null:
		_open_row(XState.current)


# ---------------------------------------------------------------- 大厅：福利、存读对比

func _climb_lobby(map: XMapScene, st: XState) -> void:
	if not _saved_dict.is_empty():
		_compare_save(st)
	if XRace.guide_chosen(st) and await _do_welfare(map, st):
		return
	if XTianqiLine.opening_done(line, st) and not _story_seen.has("opening"):
		_story_seen.append("opening")
		_save_due = "开场打完"
	if _save_due != "" and not _on_one_life(st):
		await _save_and_reload(map, st)
		return
	await super(map, st)


## 证道一命通关：读档会改变这一档的命数，不做存读和故意打输
func _on_one_life(st: XState) -> bool:
	return str(st.flags.tianqi.get("difficulty", "")) == "zhengdao"


func _do_welfare(map: XMapScene, st: XState) -> bool:
	if resumed_from != "":
		return false                      # 接着走的档，福利开局领过了
	if not _welfare_now.is_empty():
		var key := "%d|%s" % [_welfare_now[0], _welfare_now[1]]
		if _welfare_now[2] or _welfare_tries >= 3:
			if not _welfare_now[2] and not _welfare_seen.has(key):
				print("WALK_NOTE=福利条目 %s 这一档没有列出" % key)
			_judge_welfare(_welfare_now, _gains(_welfare_before, _purse(st)))
			_welfare_now = []
			_welfare_tries = 0
			return true
	elif _welfare.is_empty():
		return false
	else:
		_welfare_now = (_welfare.pop_front() as Array) + [false]
		_welfare_before = _purse(st)
	var e := _find_event(map, func(x): return x.event_id == int(_welfare_now[0]))
	if e == null or not _aim(map, e, "welfare"):
		_issue("走不到", "福利宿主事件 %d 找不到或走不到" % int(_welfare_now[0]))
		_welfare_now = []
		return true
	if _arrived(map.player):
		_welfare_tries += 1
	await _goto_target(map)
	return true


## 第一趟该给的（赠礼表里的精魂、积分、道具）一样不能少，第二趟什么都不该再给
func _judge_welfare(row: Array, got: Dictionary) -> void:
	var key := "%d|%s" % [row[0], row[1]]
	if _welfare_seen.has(key):
		if not got.is_empty():
			_issue("重复给", "福利 %s 第二趟又给了 %s" % [key, JSON.stringify(got)], JSON.stringify(got))
		return
	_welfare_seen[key] = got
	_note_growth("福利 %s" % key, got)
	if int(row[0]) != XTianqiWelfare.EVENT_ID:
		return
	var gift: Dictionary = XTianqiWelfare.GIFTS.values().filter(func(g): return g.label == row[1]).front()
	var want := {"gold": int(gift.get("gold", 0)), "points": int(gift.get("points", 0))}
	for id in gift.get("items", {}):
		want[str(id)] = int(gift.items[id])
	var short := want.keys().filter(func(k): return int(got.get(k, 0)) < int(want[k]))
	if not short.is_empty():
		_issue("没给", "福利 %s 该给 %s，实得 %s" % [key, JSON.stringify(want), JSON.stringify(got)], ",".join(PackedStringArray(short)))


## 按 ~ 存档（同玩家），经菜单的「返回标题」回标题；之后爬塔机器人会从「旧的回忆」把这一格读回来，回到大厅再对账
func _save_and_reload(map: XMapScene, st: XState) -> void:
	var count := st.save_count
	await _tap("tilde", 3)
	await _frames(10)
	if st.save_count == count:
		_save_again("按存档键没存上", "key")
		return
	_saved_dict = _plain(st)
	for id in st.mv_param_plus:           # 工具自查：必胜／必输的加成漏进存档，后面的结果就不作数
		if (st.mv_param_plus[id] as Array).any(func(v): return absf(float(v)) >= HP_UP * 0.5):
			_issue("加成没减净", "角色 %s 的永久加成里留着工具的加成" % str(id), str(id))
	await _tap("cancel", 3)
	await _frames(10)
	var menu := _find_ui(map, XMenu) if is_instance_valid(map) else null
	if menu == null:
		_saved_dict = {}
		_save_again("菜单打不开，回不了标题", "menu")
		return
	_save_tries = 0
	menu._to_title()
	await _frames(10)


## 回大厅的对话正好弹出来会把键吃掉：等它走完再来一遍，连着四次不成才算断点
func _save_again(what: String, ref: String) -> void:
	_save_tries += 1
	if _save_tries >= 4:
		_issue("存档", "%s：%s（试了 %d 次）" % [_save_due, what, _save_tries], ref)
		_save_tries = 0
		_save_due = ""


## 存盘再读回该是什么样（写盘时有意不写的选项表、失效标记由 XSaveSlim 自己去掉）
func _plain(st: XState) -> Dictionary:
	return JSON.parse_string(JSON.stringify(XSaveSlim.as_reloaded(st.to_dict())))


func _compare_save(st: XState) -> void:
	var now := _plain(st)
	var diff: Array = []
	_diff("", _saved_dict, now, diff)
	if not diff.is_empty():
		_issue("存读不一致", "%s：%s" % [_save_due, "；".join(PackedStringArray(diff.slice(0, 12)))], str(diff[0]).get_slice(" ", 0))
	saves_checked += 1
	if not _row.is_empty():
		_row.saves += 1
	print("WALK_SAVE=%s 差 %d 处" % [_save_due, diff.size()])
	_saved_dict = {}
	_save_due = ""


func _diff(path: String, a, b, out: Array) -> void:
	if a is Dictionary and b is Dictionary:
		for k in a:
			if path == "" and SAVE_IGNORE.has(k):
				continue
			if not b.has(k):
				out.append("%s/%s 读回没有了" % [path, k])
			else:
				_diff("%s/%s" % [path, k], a[k], b[k], out)
		for k in b:
			if not a.has(k):
				out.append("%s/%s 读回多出来" % [path, k])
	elif a is Array and b is Array and a.size() == b.size():
		for i in a.size():
			_diff("%s/%d" % [path, i], a[i], b[i], out)
	elif a != b:
		out.append("%s %s→%s" % [path, str(a).left(40), str(b).left(40)])


# ---------------------------------------------------------------- 战斗：必胜／必输（只在工具里）

func _process(_dt: float) -> void:
	var map := _scene()
	var b: XBattleScene = _find_ui(map, XBattleScene) if map is XMapScene and map.ui != null else null
	if b == null or b.logic.state == null or b.logic.actors.is_empty():
		return
	if b != _helped:
		_helped = b
		_start_help(b)
	_battle_help(b)
	if verbose and Engine.get_process_frames() % 300 == 0:
		_log("战斗中 帧 %d 敌群 %d 回合 %d 敌 %s 我 %s" % [Engine.get_process_frames(), b.logic.troop_id, b.logic.turn, str(b.logic.enemies.map(func(e): return e.hp)), str(b.logic.actors.map(func(a): return a.hp))])


func _lose_key(b: XBattleScene) -> String:
	var st: XState = b.logic.state
	if _on_one_life(st):
		return ""
	if XTianqi.line_of(st) != "" and not XTianqiLine.opening_done(line, st):
		return "opening"
	return str(int(st.variable(FLOOR_VAR)))


func _start_help(b: XBattleScene) -> void:
	var key := _lose_key(b)
	_losing = lose_at.has(key) and not _lost.has(key) and not b.logic.enemies.is_empty()
	if _losing:
		_lost.append(key)
	var rec := {"troop": int(b.logic.troop_id), "lose": _losing}
	b.finished.connect(_end_help.bind(b, rec), CONNECT_ONE_SHOT)
	if not (must_win or _losing):
		return
	_help_actors = []
	if not _losing:
		XActor.test_param_max = HELP_MAX
	for a in b.logic.actors:
		_help_actors.append(a.actor_id)
		_param_help(b.logic.state, a.actor_id, 1.0)


## 必胜加血加攻；必输把物攻、魔攻压到底（血由 _battle_help 每帧压到 1）。sign -1＝收场减回
## 加成记在能力值永久加成同一处，收场立刻原数减回，不会落进存档（存读对比会把漏减的报出来）
func _param_help(st: XState, id: int, sign: float) -> void:
	if not _losing:
		XParamPlus.add(st, id, 0, HP_UP * sign)
	for i in [2, 4]:
		XParamPlus.add(st, id, i, ATK_UP * sign * (-1.0 if _losing else 1.0))
	if sign < 0.0 and (st.mv_param_plus[str(id)] as Array).all(func(v): return float(v) == 0.0):
		st.mv_param_plus.erase(str(id))


func _battle_help(b: XBattleScene) -> void:
	if _losing:
		for a in b.logic.actors:
			if a.is_alive() and a.hp > 1.0:
				a.hp = 1.0
		for e in b.logic.enemies:
			if e.is_alive() and e.hp < e.mhp:
				e.hp = e.mhp
	elif not _help_actors.is_empty():
		for a in b.logic.actors:
			if a.is_alive():
				a.hp = a.mhp
				a.mp = a.mmp


func _end_help(result: int, b: XBattleScene, rec: Dictionary) -> void:
	for id in _help_actors:
		_param_help(b.logic.state, id, -1.0)
	_help_actors = []
	XActor.test_param_max = 0.0
	rec["result"] = result
	rec["turn"] = int(b.logic.turn)
	if not _row.is_empty():
		_row.battles.append(rec)
	if must_win and not _losing and result != 0:
		_fallen += 1
		_issue("必胜没赢", "敌群 %d 第 %d 回合结束，结果 %d" % [rec.troop, rec.turn, result], "troop%d" % rec.troop)
		if _fallen >= 3:
			climb_stop = "必胜开着还输了三场"
	if _losing and result == 0:
		_issue("必输没输", "敌群 %d" % rec.troop, "troop%d" % rec.troop)
	_losing = false


func _on_defeat() -> void:
	if must_win or _losing:
		defeats += 1                      # 必胜模式或故意打输只看能不能回来，不练级
		_floor_row()["defeats"] = int(_floor_row().get("defeats", 0)) + 1
		return
	super()


func report() -> Dictionary:
	var stop_why := climb_stop if climb_stop != "" else aborted if aborted != "" else "收工"
	# 找不到守层者、塔门空转、时间用完这几种停机由爬塔机器人自己收工，不经 _issue：在停的那层补一条断点
	if not milestones.has("line_cleared") and not issues.any(func(x): return x.floor == _floor and x.kind in ["走不动", "卡死"]):
		_issue("走不动", "没走到结局就停了：%s" % stop_why, "stop")
	if _row.is_empty() and rows.is_empty():
		_row = {"line": line, "floor": maxi(0, _floor), "msec": _t0, "stuck0": 0, "battles": [], "errors": 0, "saves": 0, "maps": []}
	_close_row(stop_why)
	for key in lose_at:
		if not _lost.has(str(key)):
			print("WALK_NOTE=没打到故意输的地方 %s" % str(key))
	var rep := super()
	var cleared_floor := 0
	for r in rows:
		if str(r.get("outcome", "")) == "win":
			cleared_floor = maxi(cleared_floor, int(r.get("floor", 0)))
	if milestones.has("line_cleared"):
		cleared_floor = maxi(cleared_floor, 36)
	var stop_cls := _classify_block("通关" if milestones.has("line_cleared") else stop_why)
	var gstats := growth_stats.duplicate()
	gstats["equip_changes"] = equip_changes
	gstats["upgrades"] = upgrade_uses
	gstats["fabao_feeds"] = fabao_feeds
	gstats["advances"] = advances
	gstats["formations"] = formations
	rep["walk"] = {
		"line": line, "must_win": must_win, "real": not must_win,
		"cleared_floor": cleared_floor, "stop_code": str(stop_cls[0]), "block_code": str(stop_cls[2]),
		"sec": snappedf(float(Time.get_ticks_msec() - _t0) / 1000.0, 0.1),
		"sample_real_runs": ff.sample_real_runs if ff != null else 0,
		"sample_cache_hits": ff.sample_cache_hits if ff != null else 0,
		"growth_stats": gstats,
		"rows": rows, "issues": issues, "saves": saves_checked, "lost": _lost, "cleared": milestones.has("line_cleared"),
	}
	return rep
