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
## - R1（小o 复核 P1-2、P2-1、P2-2）：挂树是机制来源，强挂不进普通加状态（不消耗璇的定星、不取世界随机流，固定 1 回合记数）；
##   被挂的人身上记 HUNG_META，流萤负面免疫刷新、状态抵抗刷新都放过这个状态（forced），直接回血（gainHp 正向）也挡住（blocks_heal）。

const META := "xmas_tree"
## 被挂队员身上的标记（只在本场树顶战存在；放人、倒下、收场都摘）
const HUNG_META := "xmas_tree_hung"


static func _ctx_ok(logic) -> bool:
	if logic == null or not logic.has_meta(XXmasTrial.META):
		return false
	var ctx: Dictionary = logic.get_meta(XXmasTrial.META)
	return str(ctx.get("kind", "")) == XXmasTrial.KIND_TOP and XXmas.is_xiyou_save(logic.state)


## 机制持有的状态：刷新里抹负面／抵抗状态的地方放过（XLiuying.after_refresh、XResourceContext._refresh_base）
static func forced(b, id: int) -> bool:
	return id == XXmas.STATE_TREE_FROZEN and b is Object and b.has_meta(HUNG_META)


## 直接回血（XResourceContext.gain 的正向 HP）：被挂着时不回
static func blocks_heal(b) -> bool:
	return b is Object and b.has_meta(HUNG_META)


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
	out.append({"type": "battle_text", "text": "【噬冬古树】%s 将 %s 悬上了冻枝！" % [boss.display_name(), a.display_name()]})
	if all_hung(logic):
		out.append({"type": "battle_text", "text": "全队皆已悬于冻枝，寒意吞没了一切……"})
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
			_unmark(logic, a)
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


## 挂上「挂树冻住」：机制来源（接口审 P1-10），不走普通加状态（不问负面免疫、暴君、异化绝缘、璇的定星这些拦截器），
## 直接 add_new_state（Game_BattlerBase.addNewState，含 onRestrict）＋固定 1 回合（不自动解除，回合数只是记账，不掷随机）再刷新。
static func _hang_state(logic, a) -> void:
	if a == null or not a.is_alive():
		return
	a.set_meta(HUNG_META, true)  # 先标记：下面的刷新里流萤免疫、状态抵抗就不会抹掉它
	if not a.state_ids.has(XXmas.STATE_TREE_FROZEN):
		a.add_new_state(XXmas.STATE_TREE_FROZEN)
		a.state_turns[XXmas.STATE_TREE_FROZEN] = 1
		a._state_mark_dirty(XXmas.STATE_TREE_FROZEN)
	logic._refresh_battler(a)


## 摘标记并去掉状态（放人、被挂的人倒下或离队）
static func _unmark(logic, a) -> void:
	if a == null:
		return
	if a.has_meta(HUNG_META):
		a.remove_meta(HUNG_META)
	if a.state_ids.has(XXmas.STATE_TREE_FROZEN):
		if logic != null:
			logic._state_remove(a, XXmas.STATE_TREE_FROZEN)
		else:
			a.remove_state(XXmas.STATE_TREE_FROZEN)


static func _release(logic, a, out: Array) -> void:
	if a == null:
		return
	_unmark(logic, a)
	if a.is_alive():
		out.append({"type": "battle_text", "text": "冻枝应声而断，%s 脱困落地！" % a.display_name()})


static func _kill_branch(logic, e, out: Array) -> void:
	if e.is_dead() or e.hidden:
		return
	e.hp = 0
	logic._die(e)
	out.append({"type": "collapse", "target": e, "views": logic.views([e])})


## 收场（XBattleLogic.end_battle）：放下所有人、清本场。没有本场挂树账（普通战斗、启封战）直接返回，不碰队伍（R1 P3-1）
static func end(logic) -> void:
	if logic == null or not logic.has_meta(META):
		return
	var who: Array = bindings(logic).values()
	logic.remove_meta(META)
	if logic.state != null:
		who.append_array(logic.state.members())
	who.append_array(logic.actors)
	for a in who:
		if a != null and (a.has_meta(HUNG_META) or a.state_ids.has(XXmas.STATE_TREE_FROZEN)):
			if a.has_meta(HUNG_META):
				a.remove_meta(HUNG_META)
			if a.state_ids.has(XXmas.STATE_TREE_FROZEN):
				a.remove_state(XXmas.STATE_TREE_FROZEN)
