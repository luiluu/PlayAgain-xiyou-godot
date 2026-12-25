class_name XTianqiQilingGuard
extends RefCounted
## 【cc·天启篇·未经审查】法宝浸染·器灵词条，护主 3 条＋法宝本身 3 条（事项 96，设计稿 天启篇_法宝浸染_v0.5 5.2 第 5～10 条；T601 J3c）。只管启封：
## 挂在 XTianqiQiling.LISTENERS 上，浸染开关关着或西游档时接口不发事件。幅度、次数全在 tianqi_data/jinran.json。
##
## 吞咽 tunyan：每场开头几次（表里的 amp 就是次数）「常规减益」要挂到持有者身上时吞掉。白名单（协调 12-10 定）两道都过才吞：
##   来路：敌人的技能／普攻的附加效果、行动序列、元素效果（XTianqiQiling.source 由这几处设）。敌群事件、首领／骑士／异化机制直接挂的、烙印、死期、七印、自己人挂的都没有来路，不吞；
##   种类：圣佑能挡的那类可解除减益（XTianqiElementEffects._holy_state_ok），或能力值降低。终焉疫源、囚厄这类强加的（forced_state）不吞。
## 挡灾 dangzai：持有者以外的出战队友一下受到超过自己最大生命 line_pct% 的伤害时挡掉 amp%（封顶 cap_pct%）。一下只一个人挡，取比例最高的（一样高按出战次序）；
##   每件 times 次，全队每场 dangzai_team_cap 次。次序：殉印替伤 → 挡灾 → 护盾、免死（XBattleLogic.execute_hp_damage 里排好的）。持有者倒下不挡。
## 哺主 buzhu：自然回合开始（轮到他、选招之前）TP 低于 below 就补，每自然回合 1 次；再动、插队不补。
## 满盈 manying：本命等级到了当前上限，本件其余词条进放大池。没有法宝等级的本命不生效（T913 起本命都有等级）。
## 聚异 juyi：开战时出战位上别人穿着本命的人数（最多 max）× 幅度进放大池，快照。
## 无定 wuding：开战时从行为类 7 条里抽一条本件没有的，按本品阶生效（XTianqiQiling.entries 带上），+幅度只放大这一条。按存档种子＋战斗键抽，读档重打一样。


static func on_event(event: String, logic, ctx: Dictionary) -> void:
	match event:
		"start":
			_start(logic)
		"natural":
			_buzhu(logic, ctx.a, ctx.logs)
		"incoming":
			_dangzai(logic, ctx)
		"state":
			if ctx.source is XEnemy and _common_state(ctx.b, int(ctx.id)) and _tunyan(logic, ctx.b):
				ctx.swallow = true
				ctx.logs.append(_text("器灵吞掉了%s身上的%s。" % [ctx.b.display_name(), XDB.rec("States", int(ctx.id)).get("name", "")]))
		"debuff":
			if ctx.u is XEnemy and _tunyan(logic, ctx.b):
				ctx.swallow = true
				ctx.logs.append(_text("器灵吞掉了%s的能力降低。" % ctx.b.display_name()))


static func _text(t: String) -> Dictionary:
	return {"type": "battle_text", "text": t}


# ---- 开战：法宝本身 ----

static func _start(logic) -> void:
	var all: Array = logic.actors.duplicate()
	var h = logic.state.helper()
	if h is XActor and not all.has(h):
		all.append(h)  # 助力位换上场时也按开战那一刻算
	for a in all:
		_set_wuding(logic, a)
	for a in all:
		var e := _own(logic, a, "manying")
		if not e.is_empty() and at_cap(logic, a):
			XTianqiQiling.add_bonus(logic, a, "manying", XTianqiJinran.base_amp("manying", int(e.tier)))
		e = _own(logic, a, "juyi")
		if not e.is_empty():
			var n: int = logic.actors.filter(func(b): return not is_same(a, b) and XTianqiQiling._unit(logic, b).item != null).size()
			XTianqiQiling.add_bonus(logic, a, "juyi", XTianqiJinran.base_amp("juyi", int(e.tier)) * mini(n, int(XTianqiJinran.affix("juyi").get("max", 3))))


static func _own(logic, a, key: String) -> Dictionary:
	for e in XTianqiQiling.own_entries(logic, a):
		if e.key == key:
			return e
	return {}


## 本命等级到没到当前上限
static func at_cap(logic, a) -> bool:
	var it = XTianqiQiling._unit(logic, a).item
	if not XMagicWeapon.is_magic(it):
		return false
	return XMagicWeapon.level_of(it) >= XMagicWeapon.max_level_in(it, logic.state)


static func _set_wuding(logic, a) -> void:
	var mine := XTianqiQiling.own_entries(logic, a)
	var e := _own(logic, a, "wuding")
	if e.is_empty():
		return
	var pool: Array = XTianqiJinran.all_keys().filter(func(k): return not XTianqiJinran.is_amplifier(k) and not mine.any(func(x): return x.key == k))
	if pool.is_empty():
		return
	var r = logic.random
	var bk: String = r.battle_key if r is XBattleRandom and r.pinned() else XTianqiRandom.battle_key(logic.state, int(logic.troop_id))
	var st := XTianqiRandom.save_stream(logic.state, "jinran|wuding|%d|%s" % [int(a.actor_id), bk])
	var key := str(pool[st.next_index_mod(pool.size(), "jinran_wuding")])
	XTianqiQiling._unit(logic, a).wuding = key
	XTianqiQiling.add_bonus(logic, a, "wuding", XTianqiJinran.base_amp("wuding", int(e.tier)), key)


# ---- 护主 ----

static func _buzhu(logic, a, logs: Array) -> void:
	var n := XTianqiQiling.amp(logic, a, "buzhu")
	if n <= 0 or not a.is_alive() or a.tp >= float(XTianqiJinran.affix("buzhu").get("below", 30)) or not XTianqiQiling.spend_turn(logic, a, "buzhu"):
		return
	var before: float = a.tp
	var res = logic._operation_resources(a)
	res.silent_gain(a, "tp", minf(XTianqiFamineAlien.tp_gain(logic, a, float(n)), maxf(0.0, a.max_tp() - a.tp)))  # 熬夜者照样减
	logic._finish_lifecycle_operation(res, a)
	if a.tp > before:
		logs.append(_text("器灵给%s补了 %d 点 TP。" % [a.display_name(), int(a.tp - before)]))


static func _dangzai(logic, ctx: Dictionary) -> void:
	var t = ctx.t
	var row := XTianqiJinran.affix("dangzai")
	if float(ctx.value) <= t.mhp * float(row.get("line_pct", 30)) / 100.0:
		return
	var times: Array = row.get("times", [1])
	var best = null
	var best_pct := 0
	var best_cap := 0
	for a in logic.actors:
		if is_same(a, t) or not (a is XActor) or not a.is_alive():
			continue
		var e := XTianqiQiling.entry(logic, a, "dangzai")
		if e.is_empty():
			continue
		var cap := int(times[clampi(int(e.tier), 1, times.size()) - 1])
		var pct := mini(int(row.get("cap_pct", 50)), XTianqiQiling.amp(logic, a, "dangzai", e))
		if pct > best_pct and XTianqiQiling.left(logic, a, "dangzai", cap) > 0:
			best = a
			best_pct = pct
			best_cap = cap
	if best == null or not XTianqiQiling.team_spend(logic, "dangzai", int(XTianqiJinran.data().get("dangzai_team_cap", 4))):
		return
	XTianqiQiling.spend(logic, best, "dangzai", best_cap)
	var off := floorf(float(ctx.value) * best_pct / 100.0)
	ctx.value = float(ctx.value) - off
	ctx.logs.append(_text("%s的器灵替%s挡下 %d%%。" % [best.display_name(), t.display_name(), best_pct]))


static func _tunyan(logic, b) -> bool:
	var n := XTianqiQiling.amp(logic, b, "tunyan")
	return n > 0 and XTianqiQiling.spend(logic, b, "tunyan", n)


static func _common_state(b, id: int) -> bool:
	return XTianqiElementEffects._holy_state_ok(b, id) and not XAlienBattle.forced_state(b, id) and not XTianqiPlagueAlien.forced_state(b, id)
