class_name XTianqiBossEnrage
extends RefCounted
## 【小A·天启篇·T821】启封定回合秒杀首领战前一回合醒目警告与状态栏倒计时（D436）。
## - 仅在启封档生效（XTianqi.active(logic.state)），西游档零改动、零开销。
## - 回合数、敌人号、提示文案均从 tianqi_data/enemy_line.json 的 mechanics.enrage_warnings 读取，不写死。
## - 支持两种触发来源：
##   1. force_skill（默认，键为正整数技能号如 983／8203）：敌群页 code 339 强制首领施放该招；
##   2. troop_wipe（键如 troop_825，trigger_kind == "troop_wipe"）：敌群页 code 313 全队挂死亡或 code 353 直接结束
##      （绝不把 code 333 敌人自灭如雷劫使／神劫使误判为秒杀我方）。
## - 仅对 mode == "live_warning" 的条目在首次秒杀前一回合开头弹出醒目警告（一场一次，与 Troops.json span=0 对齐）；
##   同时核实当前敌群事件页是否仍未触发且非回合条件仍成立，已放过／首领阵亡／条件不成立／被推迟或取消时绝不误弹，
##   且首领状态栏倒计时标记实时撤掉。
## - 本场状态全部挂在 logic 实例 meta（"xtq_enrage"），不放全局 static，读档重进／新开战自动干净重算。
## - 回退开关：ENABLED = false 完全关闭，启封回到改动前。

static var ENABLED := true
## 测试覆盖（正式运行恒空）：覆盖 enrage_warnings 配置表
static var CONFIG_OVERRIDE: Dictionary = {}
## 测试覆盖（正式运行恒 null）：覆盖当前敌群事件页列表（Array）
static var TROOP_PAGES_OVERRIDE = null

const META_KEY := "xtq_enrage"


static func _active(logic) -> bool:
	return ENABLED and logic != null and is_instance_valid(logic) and logic.state != null and XTianqi.active(logic.state)


static func _store(logic) -> Dictionary:
	if not logic.has_meta(META_KEY):
		logic.set_meta(META_KEY, {"warned": {}, "active": {}, "overrides": {}})
	var st = logic.get_meta(META_KEY)
	if not (st is Dictionary):
		st = {"warned": {}, "active": {}, "overrides": {}}
		logic.set_meta(META_KEY, st)
	return st


## 读取 mechanics.enrage_warnings 中 mode == "live_warning" 的条目：{cfg_key(String): Dictionary}
static func config() -> Dictionary:
	var raw: Dictionary = CONFIG_OVERRIDE if not CONFIG_OVERRIDE.is_empty() else XTianqiEnemyLine.table().get("mechanics", {}).get("enrage_warnings", {})
	var out := {}
	if not (raw is Dictionary):
		return out
	for k in raw:
		var ks := str(k)
		if ks.begins_with("_"):
			continue
		var ew = raw[k]
		if not (ew is Dictionary):
			continue
		if str(ew.get("mode", "")) != "live_warning":
			continue
		var tkind := str(ew.get("trigger_kind", "force_skill"))
		if tkind == "force_skill" and not ks.is_valid_int():
			continue
		if tkind != "force_skill" and tkind != "troop_wipe":
			continue
		var tt := int(ew.get("trigger_turn", 0))
		var lt := int(ew.get("lead_turns", 1))
		if tt < 2 or lt < 1:
			continue
		out[ks] = ew
	return out


## 供机制／测试对本场某首领某秒杀项登记推迟或取消（entry_key 可传技能号 int 或配置键 String）：
## opts 支持 {"cancelled": true}、{"delay_turns": int}、{"trigger_turn": int}、{"done": true}
static func set_override(logic, enemy, entry_key, opts: Dictionary) -> void:
	if logic == null or enemy == null or not is_instance_valid(enemy):
		return
	var st := _store(logic)
	var key := "%d:%s" % [enemy.get_instance_id(), str(entry_key)]
	if opts.is_empty():
		(st.overrides as Dictionary).erase(key)
	else:
		st.overrides[key] = opts.duplicate(true)


static func _troop_pages(logic) -> Array:
	if TROOP_PAGES_OVERRIDE is Array:
		return TROOP_PAGES_OVERRIDE
	var rec := XDB.rec("Troops", int(logic.troop_id))
	var pages = rec.get("pages", [])
	return pages if pages is Array else []


## 找出敌群页里通过 339 强制指定敌人（enemy_idx 或全体敌人 <0）施放 skill_id 的所有页下标
static func _matching_skill_pages(pages: Array, enemy_idx: int, skill_id: int) -> Array:
	var out := []
	for i in range(pages.size()):
		var pg = pages[i]
		if not (pg is Dictionary):
			continue
		for cmd in pg.get("list", []):
			if not (cmd is Dictionary) or int(cmd.get("code", 0)) != 339:
				continue
			var p: Array = cmd.get("parameters", [])
			if p.size() >= 3 and int(p[0]) == 0 and int(p[2]) == skill_id:
				var target_idx := int(p[1])
				if target_idx < 0 or target_idx == enemy_idx:
					out.append(i)
					break
	return out


## 找出敌群页里全队挂死亡（code 313 [0,0,0,1]）或直接游戏结束（code 353）的页下标；绝不匹配 code 333 敌人自灭
static func _matching_wipe_pages(pages: Array) -> Array:
	var out := []
	for i in range(pages.size()):
		var pg = pages[i]
		if not (pg is Dictionary):
			continue
		for cmd in pg.get("list", []):
			if not (cmd is Dictionary):
				continue
			var code := int(cmd.get("code", 0))
			var p: Array = cmd.get("parameters", [])
			if code == 353 or (code == 313 and p.size() >= 4 and int(p[0]) == 0 and int(p[1]) == 0 and int(p[2]) == 0 and int(p[3]) == 1):
				out.append(i)
				break
	return out


## 敌群页除回合以外的条件此刻是否成立（与 XBattleLogic._page_meets 口径一致）
static func _non_turn_meets(logic, page: Dictionary) -> bool:
	if bool(page.get("xmas_live_boss", false)) and (logic.enemies.is_empty() or not logic.enemies[0].is_alive()):
		return false
	var c: Dictionary = page.get("conditions", {})
	if not (c.get("turnEnding", false) or c.get("turnValid", false) or c.get("enemyValid", false) or c.get("actorValid", false) or c.get("switchValid", false)):
		return false
	if c.get("enemyValid", false):
		var idx := int(c.get("enemyIndex", 0))
		if idx >= logic.enemies.size() or logic.enemies[idx].is_dead() or logic.enemies[idx].hp_rate() * 100.0 > float(c.get("enemyHp", 50)):
			return false
	if c.get("actorValid", false):
		var actor = logic.state.actor(int(c.get("actorId", 1)))
		if actor == null or actor.hp_rate() * 100.0 > float(c.get("actorHp", 50)):
			return false
	if c.get("switchValid", false) and not logic.state.switch(int(c.get("switchId", 1))):
		return false
	return true


## 从 from_turn 起算，敌群页 turnValid 条件下一次成立的回合数；无解返回 -1
static func _next_page_turn(cond: Dictionary, from_turn: int) -> int:
	if not bool(cond.get("turnValid", false)):
		return -1
	var a := int(cond.get("turnA", 0))
	var b := int(cond.get("turnB", 0))
	if b == 0:
		return a if a >= from_turn else -1
	var start := maxi(1, maxi(a, from_turn))
	var rem := ((a % b) + b) % b
	var diff := (rem - (start % b) + b) % b
	return start + diff


static func _enemy_matches(enemy_id: int, cfg: Dictionary) -> bool:
	for x in cfg.get("enemy_ids", []):
		if int(x) == enemy_id:
			return true
	return false


static func _troop_matches(logic, cfg: Dictionary) -> bool:
	var tids = cfg.get("troop_ids", [])
	if not (tids is Array) or tids.is_empty():
		return true
	var cur := int(logic.troop_id)
	for x in tids:
		if int(x) == cur:
			return true
	return false


## 计算某只首领此刻对应配置项的实际下一次秒杀回合；已死／隐藏／已放过／条件不成立／已取消均返回 -1
static func next_trigger_turn(logic, e: XEnemy, enemy_idx: int, cfg_key: String, cfg: Dictionary) -> int:
	if e == null or not is_instance_valid(e) or e.is_dead() or e.hidden:
		return -1
	if not _enemy_matches(int(e.enemy_id), cfg):
		return -1
	var tkind := str(cfg.get("trigger_kind", "force_skill"))
	if tkind == "troop_wipe" and not _troop_matches(logic, cfg):
		return -1
	var st := _store(logic)
	var overrides_dict: Dictionary = st.overrides
	var ov_key := "%d:%s" % [e.get_instance_id(), cfg_key]
	var ov: Dictionary = overrides_dict.get(ov_key, {})
	if bool(ov.get("cancelled", false)) or bool(ov.get("done", false)):
		return -1
	var cur_turn := maxi(1, int(logic.turn))
	var delay := int(ov.get("delay_turns", 0)) if ov.has("delay_turns") else 0
	var search_from := maxi(1, cur_turn - maxi(0, delay))
	var pages := _troop_pages(logic)
	var matched: Array = _matching_wipe_pages(pages) if tkind == "troop_wipe" else _matching_skill_pages(pages, enemy_idx, int(cfg_key))
	var base_t := -1
	if not matched.is_empty():
		for pi in matched:
			var pg: Dictionary = pages[pi]
			var span := int(pg.get("span", 0))
			if span <= 1 and logic._event_flags.has(pi):
				continue  # span==0 本场已放过，或 span==1 本回合已放过
			if not _non_turn_meets(logic, pg):
				continue  # 前置开关／血量条件当前不成立
			var pt := _next_page_turn(pg.get("conditions", {}), search_from)
			if pt > 0 and (base_t < 0 or pt < base_t):
				base_t = pt
		if base_t < 0:
			return -1
	else:
		if tkind == "troop_wipe" and TROOP_PAGES_OVERRIDE == null:
			return -1  # 事件页全灭项在无对应全灭页时不误弹
		# 无对应敌群 339 页（例如多首领合成测试）：按配置 trigger_turn
		base_t = int(cfg.get("trigger_turn", 0))
		if base_t <= 0:
			return -1
	if ov.has("trigger_turn"):
		base_t = int(ov.get("trigger_turn", -1))
	elif delay != 0:
		base_t += delay
	if base_t < cur_turn:
		return -1
	return base_t


## 回合开始挂点（XBattleLogic._start_turn_body 末尾调，此时 logic.turn 已递增）：
## 返回要播放的 enrage_warning 日志数组；西游档或开关关闭恒返回 []。
static func start_turn(logic) -> Array:
	if not _active(logic):
		return []
	var cfg_map := config()
	if cfg_map.is_empty():
		return []
	var st := _store(logic)
	var warned_dict: Dictionary = st.warned
	var cur_turn := int(logic.turn)
	var logs := []
	var emitted_texts := {}
	var next_active := {}
	var prev_active: Dictionary = st.get("active", {})
	for idx in range(logic.enemies.size()):
		var e = logic.enemies[idx]
		if not (e is XEnemy) or not is_instance_valid(e) or e.is_dead() or e.hidden:
			continue
		var eid_key := str(e.get_instance_id())
		var e_items := []
		for ck in cfg_map:
			var cfg_key := str(ck)
			var cfg: Dictionary = cfg_map[cfg_key]
			if not _enemy_matches(int(e.enemy_id), cfg):
				continue
			var t_hit := next_trigger_turn(logic, e, idx, cfg_key, cfg)
			if t_hit < cur_turn:
				continue
			var lead := maxi(1, int(cfg.get("lead_turns", 1)))
			var warn_t := t_hit - lead
			var warn_key := "%d:%s:%d" % [e.get_instance_id(), cfg_key, t_hit]
			var sid := int(cfg_key) if cfg_key.is_valid_int() else 0
			var sk := XDB.rec("Skills", sid) if sid > 0 else {}
			var sk_name := str(cfg.get("name", sk.get("name", "")))
			var sk_icon := int(sk.get("iconIndex", 0))
			var text := str(cfg.get("warning_text", "")).strip_edges()
			if cur_turn == warn_t:
				if not warned_dict.has(warn_key):
					warned_dict[warn_key] = true
					if text != "" and not emitted_texts.has(text):
						emitted_texts[text] = true
						logs.append({
							"type": "enrage_warning",
							"enrage_key": cfg_key,
							"enemy": e,
							"enemy_id": int(e.enemy_id),
							"skill_id": sid,
							"skill_name": sk_name,
							"icon": sk_icon,
							"trigger_turn": t_hit,
							"warn_turn": cur_turn,
							"text": text,
						})
				e_items.append({
					"enrage_key": cfg_key,
					"skill_id": sid,
					"skill_name": sk_name,
					"icon": sk_icon,
					"trigger_turn": t_hit,
					"remaining": t_hit - cur_turn,
					"text": text,
				})
			elif cur_turn > warn_t and cur_turn <= t_hit:
				# 此前已弹过警告（例如第 9／19／29 回合已弹，现在来到释放回合开头）：保留状态栏倒计时并更新为「本回合」
				var was_warned: bool = warned_dict.has(warn_key)
				if not was_warned and prev_active.has(eid_key):
					for old_it in prev_active[eid_key]:
						if str(old_it.get("enrage_key", "")) == cfg_key and int(old_it.get("trigger_turn", 0)) == t_hit:
							was_warned = true
							break
				if was_warned:
					e_items.append({
						"enrage_key": cfg_key,
						"skill_id": sid,
						"skill_name": sk_name,
						"icon": sk_icon,
						"trigger_turn": t_hit,
						"remaining": t_hit - cur_turn,
						"text": text,
					})
		if not e_items.is_empty():
			next_active[eid_key] = e_items
	st["active"] = next_active
	return logs


## 首领状态栏实时只读查询：返回该首领「已弹过警告且此刻仍待释放」的倒计时条目数组。
## 一旦首领倒下、敌群页已放过、前置条件不再成立、或被推迟超出预警窗／取消，立刻返回 []，状态栏标记同步撤掉。
static func status_for(logic, enemy) -> Array:
	if not _active(logic) or not (enemy is XEnemy) or not is_instance_valid(enemy) or enemy.is_dead() or enemy.hidden:
		return []
	if not logic.has_meta(META_KEY):
		return []
	var st := _store(logic)
	var eid_key := str(enemy.get_instance_id())
	var raw_items = st.get("active", {}).get(eid_key, [])
	if not (raw_items is Array) or raw_items.is_empty():
		return []
	var idx: int = logic.enemies.find(enemy)
	if idx < 0:
		return []
	var cfg_map := config()
	var cur_turn := int(logic.turn)
	var out := []
	for it in raw_items:
		var ck := str(it.get("enrage_key", str(int(it.get("skill_id", 0)))))
		if not cfg_map.has(ck):
			continue
		var cfg: Dictionary = cfg_map[ck]
		var t_hit := next_trigger_turn(logic, enemy, idx, ck, cfg)
		var lead := maxi(1, int(cfg.get("lead_turns", 1)))
		if t_hit < cur_turn or cur_turn < t_hit - lead:
			continue  # 已放过／取消／推迟到预警窗外／条件失效 → 立即撤掉
		var row: Dictionary = it.duplicate()
		row["trigger_turn"] = t_hit
		row["remaining"] = t_hit - cur_turn
		row["countdown"] = XTianqiBattleRules.countdown_text(t_hit - cur_turn)
		row["badge"] = badge_text(row)
		out.append(row)
	return out


## 状态栏简短标记文案（如「魔星降世 · 下回合」「灭世雷劫 · 本回合」）
static func badge_text(item: Dictionary) -> String:
	var nm := str(item.get("skill_name", "")).strip_edges()
	var cd := str(item.get("countdown", XTianqiBattleRules.countdown_text(int(item.get("remaining", 0)))))
	return ("%s · %s" % [nm, cd]) if nm != "" else cd
