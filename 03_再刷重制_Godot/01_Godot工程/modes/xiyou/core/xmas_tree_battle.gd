class_name XXmasTreeBattle
extends RefCounted
## 【cc·T799·未经审查】圣诞活动 D 卡：噬冬古树（树顶特殊挑战）的挂树机制（v0.6 第二节；接口审 P1-10、3.4「树枝挂人」）。
##
## - 每回合开始（排行动顺序之前）古树把一名「活着、没被挂」的队员挂上一根冻枝：敌群里预留的隐藏冻枝格出现（回满），
##   和这名队员绑定，队员挂上「挂树冻住」（19702：不能行动、受治疗 ×0）。挑人用本场规则随机流（只在圣诞树顶场取数）。
## - 冻枝是能选中的敌人，打断（倒下）就放人；被挂的人倒下了，那根冻枝也跟着断。古树倒下时剩下的冻枝一起断（全歼才判赢）。
## - 绑定关系才是准的：「挂树冻住」被驱散、被别的效果清掉，行动收尾和回合开始都会补回（普通治疗、解控救不下来）。
## - 机制败北：活着的队员全都被挂着（含只剩一人还被挂），XBattleLogic.is_lost 直接判输，不经伤害、免死、复活（P1-10）。
## - 只在西游档的树顶敌群生效（XXmasTrial.context 的 kind＝top）；别的战斗这里一条都不跑、不取随机数。

const META := "xmas_tree"


static func _ctx_ok(logic) -> bool:
	if logic == null or not logic.has_meta(XXmasTrial.META):
		return false
	var ctx: Dictionary = logic.get_meta(XXmasTrial.META)
	return str(ctx.get("kind", "")) == XXmasTrial.KIND_TOP and XXmas.is_xiyou_save(logic.state)


static func _fight(logic) -> Dictionary:
	if not logic.has_meta(META):
		logic.set_meta(META, {"bind": {}, "hangs": 0})
	return logic.get_meta(META)


## 开战（XXmasTrial.battle_setup 调）
static func setup(logic) -> void:
	if logic.has_meta(META):
		logic.remove_meta(META)
	if not _ctx_ok(logic):
		return
	_fight(logic)


## 冻枝 → 被挂的队员
static func bindings(logic) -> Dictionary:
	if not logic.has_meta(META):
		return {}
	return logic.get_meta(META).bind


static func is_hung(logic, a) -> bool:
	if not logic.has_meta(META):
		return false
	for e in bindings(logic):
		if is_same(bindings(logic)[e], a):
			return true
	return false


static func hung_actors(logic) -> Array:
	return bindings(logic).values()


## 机制败北：活着的队员全被挂着
static func all_hung(logic) -> bool:
	if not logic.has_meta(META) or bindings(logic).is_empty():
		return false
	var alive: Array = logic.alive(logic.actors)
	if alive.is_empty():
		return false
	for a in alive:
		if not is_hung(logic, a):
			return false
	return true


static func _free_branch_slot(logic) -> int:
	var b := bindings(logic)
	for i in logic.enemies.size():
		var e = logic.enemies[i]
		if not XXmasTrial.is_branch(e) or b.has(e):
			continue
		if e.hidden or e.is_dead():
			return i
	return -1


static func _boss(logic):
	for e in logic.enemies:
		if XXmasTrial.is_top_boss(e):
			return e
	return null


static func _flag_view(logs: Array) -> Array:
	for l in logs:
		if l is Dictionary and l.get("type") == "enemy_change":
			l["tianqi_horseman"] = true  # 画面层借四骑士援军的出场演出（只是画面标记，不走四骑士规则）
	return logs


## 回合开始（XBattleLogic._start_turn_body，排行动顺序之前）：挂一人
static func start_turn(logic) -> Array:
	var out: Array = []
	if not _ctx_ok(logic) or not logic.has_meta(META):
		return out
	out.append_array(_sync(logic))
	var boss = _boss(logic)
	if boss == null or not boss.is_alive():
		return out
	var cands: Array = logic.alive(logic.actors).filter(func(a): return not is_hung(logic, a))
	if cands.is_empty():
		return out
	var slot := _free_branch_slot(logic)
	if slot < 0:
		return out
	var a = cands[logic._mod(cands.size(), "xmas_tree.hang")]
	var e = logic.enemies[slot]
	var ch: Array = []
	if e.is_dead() or e.hidden:
		ch.append_array(logic.enemy_recover_all(slot))
	if e.hidden:
		ch.append_array(logic.enemy_appear(slot))
	e.hp = e.mhp
	out.append_array(_flag_view(ch))
	var f := _fight(logic)
	f.bind[e] = a
	f.hangs = int(f.hangs) + 1
	_hang_state(logic, a)
	out.append({"type": "battle_text", "text": "%s把%s挂上了冻枝！" % [boss.display_name(), a.display_name()]})
	if all_hung(logic):
		out.append({"type": "battle_text", "text": "全队都被挂上了冻枝……"})
	return out


## 行动收尾（XBattleLogic._act_body，resolve_collapses 之前）：断枝放人、被挂的人倒下断枝、古树倒下全断、被驱散补回
static func after_action(logic) -> Array:
	if not _ctx_ok(logic) or not logic.has_meta(META):
		return []
	return _sync(logic)


static func _sync(logic) -> Array:
	var out: Array = []
	var b := bindings(logic)
	var boss = _boss(logic)
	var boss_down: bool = boss == null or boss.is_dead()
	for e in b.keys():
		var a = b[e]
		if e.is_dead():
			b.erase(e)
			_release(logic, a, out)
			continue
		if a == null or a.is_dead() or not logic.actors.has(a):
			b.erase(e)
			_kill_branch(logic, e, out)
			if a != null and a.state_ids.has(XXmas.STATE_TREE_FROZEN):
				logic._state_remove(a, XXmas.STATE_TREE_FROZEN)
			continue
		if boss_down:
			b.erase(e)
			_kill_branch(logic, e, out)
			_release(logic, a, out)
			continue
		if not a.state_ids.has(XXmas.STATE_TREE_FROZEN):
			_hang_state(logic, a)  # 被驱散：绑定还在就补回
	if boss_down:
		for e in logic.enemies:
			if XXmasTrial.is_branch(e) and e.is_alive():
				_kill_branch(logic, e, out)
	return out


## 挂上「挂树冻住」：先走正常加状态；被角色自己的负面免疫、暴君、异化绝缘等挡下时照样挂（机制来源，接口审 P1-10），
## 走不查抵抗的 add_new_state（Game_BattlerBase.addNewState）再刷新
static func _hang_state(logic, a) -> void:
	logic._state_add(a, XXmas.STATE_TREE_FROZEN)
	if a.state_ids.has(XXmas.STATE_TREE_FROZEN) or not a.is_alive():
		return
	a.add_new_state(XXmas.STATE_TREE_FROZEN)
	a.reset_state_counts(XXmas.STATE_TREE_FROZEN, null)
	logic._refresh_battler(a)


static func _release(logic, a, out: Array) -> void:
	if a == null:
		return
	if a.state_ids.has(XXmas.STATE_TREE_FROZEN):
		logic._state_remove(a, XXmas.STATE_TREE_FROZEN)
	if a.is_alive():
		out.append({"type": "battle_text", "text": "%s从冻枝上掉了下来。" % a.display_name()})


static func _kill_branch(logic, e, out: Array) -> void:
	if e.is_dead() or e.hidden:
		return
	e.hp = 0
	logic._die(e)
	out.append({"type": "collapse", "target": e, "views": logic.views([e])})


## 收场（XBattleLogic.end_battle）：放下所有人、清本场
static func end(logic) -> void:
	if logic == null:
		return
	if logic.has_meta(META):
		logic.remove_meta(META)
	if logic.state == null:
		return
	for a in logic.state.members():
		if a.state_ids.has(XXmas.STATE_TREE_FROZEN):
			a.remove_state(XXmas.STATE_TREE_FROZEN)
