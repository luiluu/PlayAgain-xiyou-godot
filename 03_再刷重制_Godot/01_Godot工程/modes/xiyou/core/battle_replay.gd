class_name XBattleReplay
extends RefCounted
## Debug artifact only; restores a boundary save and re-executes commands.
const VERSION := 2

static func identity() -> Dictionary:
	var manifest: Dictionary = XDB.load_json("manifest.json")
	return {"schema": VERSION, "rngVersion": XRandomStream.VERSION, "engine": XRandomStream.ENGINE,
		"content": JSON.stringify([manifest.get("inputs", {}), manifest.get("runtimeInputs", {})]).sha256_text(),
		"build": JSON.parse_string(FileAccess.get_file_as_string("res://content/build_info.json"))}

static func valid(data: Dictionary) -> bool:
	return JSON.parse_string(JSON.stringify(data.get("identity"))) == JSON.parse_string(JSON.stringify(identity())) and data.get("initial") is Dictionary and XSave.valid_data(data.initial) and data.get("initialRuntime") is Dictionary and XState.valid_runtime_random(data.initialRuntime) and data.get("battleStart") is Dictionary and XBattleRandom.restore(data.battleStart) != null and data.get("commands") is Array and data.get("random") is Dictionary and XBattleRandom.restore(data.random) != null

static func freeze(value, logic: XBattleLogic):
	if value is XBattler:
		return {"battler": logic.stable_id(value)}
	if value is Object:
		return {"unsupportedObject": value.get_class()}
	if value is Dictionary:
		var out := {}
		for key in value:
			var frozen = freeze(key, logic)
			out[JSON.stringify(frozen) if key is Object else str(key)] = freeze(value[key], logic)
		return out
	if value is Array:
		return value.map(func(child): return freeze(child, logic))
	return value

static func record(logic: XBattleLogic, initial: Dictionary, commands: Array, logs: Array) -> Dictionary:
	return {"identity": identity(), "initial": initial.duplicate(true), "troop": logic.troop_id, "encounter": logic.encounter,
		"initialRuntime": logic.replay_runtime_start.duplicate(true), "battleStart": logic.replay_battle_start.duplicate(true),
		"finalRuntime": logic.state.runtime_random_snapshot(),
		"rules": {"advanceLootOnCollapse": logic.advance_loot_on_collapse}, "commands": commands.duplicate(true),
		"random": logic.random.snapshot(), "journal": _journal(logic.random),
		"logs": freeze(logs, logic), "final": freeze(_final_save(logic), logic),
		"enemies": logic.enemies.map(func(e): return [logic.stable_id(e), e.hp, e.mp, e.tp, e.state_ids.duplicate(), e.state_turns.duplicate(true)])}

## 末态存档：回放不走收口，这场战斗还带着发作换人的留底时，出战栏写留底（T086-a，XTianqiBrand.patch_save；没有留底时原样）
static func _final_save(logic: XBattleLogic) -> Dictionary:
	var d := logic.state.to_dict()
	XTianqiBrand.patch_save(logic, d)
	return d

## 取数记录：rule、reward；天启篇钉住的本场另记布阵流和各奖励子流（西游档与原来逐字节相同）
static func _journal(random: XBattleRandom) -> Dictionary:
	var out := {"rule": random.rule.journal.duplicate(true), "reward": random.reward.journal.duplicate(true)}
	if random.pinned():
		out["setup"] = random.setup.journal.duplicate(true)
		out["subs"] = random.sub_journals()
	return out

static func _snapshot_outer_battle() -> Dictionary:
	return {
		"smart_ai_revive": XSmartAI._revive_plan.duplicate(true),
		"dungeon": XDungeon.battle,
		"honghuang": XHonghuang.power_battle,
		"xuan": XXuanBattle.data,
		"zhenqi_battle": XZhenqi.battle.duplicate(true),
		"zhenqi_pending_trial": XZhenqi.pending_trial,
		"zhenqi_trial_done": XZhenqi.trial_done,
		"zhenqi_pending_scale": XZhenqi.pending_scale,
		"abyss_battle": XAbyssMerchant.battle,
		"abyss_active": XAbyssMerchant.active,
		"fest_in_road": XFestRoad.in_road_battle,
		"fest_streak": XFestRoad.battle_streak,
		"weak_final": XWeakChallenge.final_battle,
		"party_session": XPartySkills._session,
		"shield_rows": XShieldLedger._rows.duplicate(true),
		"shield_absorbed": XShieldLedger.absorbed_total.duplicate(true),
		"shield_active": XShieldLedger.active,
		"shield_logic_ref": XShieldLedger._logic_ref,
		"shield_last_round": XShieldLedger._last_round,
		"ebook_deaths": XEnemyBook._death_counted.duplicate(),
		"ebook_state": XEnemyBook._battle_state,
		"ebook_enemies": XEnemyBook._battle_enemies.duplicate(),
		"se_stack": XStateEffects._stack.duplicate(),
		"se_reserves": XStateEffects._reserves.duplicate(),
		"se_reserve_hands": XStateEffects._reserve_hands.duplicate(),
		"se_forces": XStateEffects._forces.duplicate(),
		"se_units": XStateEffects.battle_units.duplicate(),
		"se_turn": XStateEffects.battle_turn,
		"se_counter_turn": XStateEffects._counter_turn.duplicate(),
		"demon_crown": XDemonCrown.battle,
		"yunshang_id": XYunshangOrders.battle_id,
		"tianqi": XTianqiSave.snapshot_battle_context(),
	}


static func _restore_outer_battle(ctx: Dictionary) -> void:
	XSmartAI._revive_plan = ctx.smart_ai_revive
	XDungeon.battle = ctx.dungeon
	XHonghuang.power_battle = ctx.honghuang
	XXuanBattle.data = ctx.xuan
	XZhenqi.battle = ctx.zhenqi_battle
	XZhenqi.pending_trial = ctx.zhenqi_pending_trial
	XZhenqi.trial_done = ctx.zhenqi_trial_done
	XZhenqi.pending_scale = ctx.zhenqi_pending_scale
	XAbyssMerchant.battle = ctx.abyss_battle
	XAbyssMerchant.active = ctx.abyss_active
	XFestRoad.in_road_battle = ctx.fest_in_road
	XFestRoad.battle_streak = ctx.fest_streak
	XWeakChallenge.final_battle = ctx.weak_final
	XPartySkills._session = ctx.party_session
	XShieldLedger._rows = ctx.shield_rows
	XShieldLedger.absorbed_total = ctx.shield_absorbed
	XShieldLedger.active = ctx.shield_active
	XShieldLedger._logic_ref = ctx.shield_logic_ref
	XShieldLedger._last_round = ctx.shield_last_round
	XEnemyBook._death_counted = ctx.ebook_deaths
	XEnemyBook._battle_state = ctx.ebook_state
	XEnemyBook._battle_enemies = ctx.ebook_enemies
	XStateEffects._stack = ctx.se_stack
	XStateEffects._reserves = ctx.se_reserves
	XStateEffects._reserve_hands = ctx.se_reserve_hands
	XStateEffects._forces = ctx.se_forces
	XStateEffects.battle_units = ctx.se_units
	XStateEffects.battle_turn = ctx.se_turn
	XStateEffects._counter_turn = ctx.se_counter_turn
	XDemonCrown.battle = ctx.demon_crown
	XYunshangOrders.battle_id = ctx.yunshang_id
	XTianqiSave.restore_battle_context(ctx.tianqi)


static func replay(data: Dictionary) -> Dictionary:
	if not valid(data):
		return {"available": false, "diagnostic": "replay_version_or_structure_mismatch"}
	var prior := XState.current
	var outer := _snapshot_outer_battle()
	var state := XState.from_dict(data.initial.duplicate(true))
	if state == null:
		XState._become_current(prior)
		_restore_outer_battle(outer)
		return {"available": false, "diagnostic": "replay_invalid_initial_state"}
	state.restore_runtime_random(data.initialRuntime)
	var logic := XBattleLogic.new()
	logic.setup(int(data.troop), state, XBattleRandom.restore(data.battleStart))
	if bool(data.get("encounter", false)):
		logic.roll_encounter()  # 随机遇敌：先制／偷袭照原样再掷（旧记录没有这个字段＝事件战斗）
	logic.advance_loot_on_collapse = bool(data.rules.advanceLootOnCollapse)
	logic.auto = true
	var logs := []
	var commands := []
	var diagnostic := ""
	for cmd in data.commands:
		if not cmd is Dictionary or not cmd.has_all(["turn", "user", "skill", "target", "automatic"]):
			diagnostic = "invalid_replay_command"
			break
		while logic.turn < int(cmd.turn):
			if logic.turn > 0:
				logs.append_array(logic.end_turn())
			logic.start_turn()
			logs.append_array(logic.take_turn_start_logs())
		var user := logic.next_subject()
		if user == null or logic.stable_id(user) != str(cmd.user):
			diagnostic = "replay_subject_mismatch"
			break
		var chosen: XBattler
		for b in logic.actors + logic.enemies:
			if logic.stable_id(b) == str(cmd.target):
				chosen = b
		var skill := XDB.rec("Items" if cmd.get("kind", "skill") == "item" else "Skills", int(cmd.skill))
		var fit := logic.brand_forced(user)  # 天启篇烙印发作：同战斗里一样排在最前，照本场状态重算（开关关着恒空）
		if not fit.is_empty():
			logs.append_array(logic.act(user, fit[0], fit[1]))
			commands.append(cmd)
			continue
		if bool(cmd.automatic):
			var decision := logic.decide(user)
			if (0 if decision[0] == null else int(decision[0].id)) != int(cmd.skill):  # 0：敌人没有可用行动
				diagnostic = "replay_ai_mismatch"
				break
			skill = decision[0] if decision[0] is Dictionary else {}  # 复核 P3-3：自动出招照 decide 给的行动执行（物品、合成技能不按技能表重查），不只取目标
			chosen = decision[1]
		logs.append_array(logic.act(user, skill, chosen))
		commands.append(cmd)
	if diagnostic.is_empty():
		var actual := record(logic, data.initial, commands, logs)
		for key in ["logs", "final", "finalRuntime", "enemies", "random", "journal"]:
			if JSON.parse_string(JSON.stringify(actual[key])) != JSON.parse_string(JSON.stringify(data[key])):
				diagnostic = "replay_result_mismatch:" + key
				break
	XTianqiBrand.release(logic)  # T086-a：回放的战斗对象到此为止，留底登记跟着放开（不残留到下一场）
	XState._become_current(prior)
	_restore_outer_battle(outer)
	return {"available": diagnostic.is_empty(), "diagnostic": diagnostic}
