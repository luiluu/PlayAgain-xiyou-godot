class_name XTianqiWarAlien
extends RefCounted
## 【cc·天启篇·未经审查】战争线异化怪的战斗规则（四线异化 v0.8 第 2.2、3.2 节；四线剧情与关卡设计稿 v0.4 第 4.2、5.1 节）。
## 只给战争线自己的几场战斗用：开场第 1 节「异兆」、第 2 节「蔓延」，10／20／30 层的使徒守层者（XTianqiWarLine 开战前 prepare）。
## 1～30 层「按段异化」（第 3.3 节，四线共用的异化判定）在 XTianqiSegAlien：它抽好哪只、什么级、什么种类后调这里的 apply。
##
## 怎么开一场：XTianqiWarAlien.prepare("omen") 之后照常开战（敌群是原版的），setup 时按预设把指定的敌人变成异化怪：
## - 级（侵染／蚀骨／化形／终焉）：生命 ×1.25／×1.5／×2／×3，名字前加「级·」。
## - 种类：战狂（八项属性 ×1.5／×2／×3／×5；化形起每次受伤攻击 +5%）、战意（每被攻击一次叠 1 层，满 6／5／3／2 层立刻再动，
##   层数照设计稿附录避开 4）、号令官（存活时同场所有怪属性 +10／20／30／50%、每回合再动 0／1／1／2 次；化形起被打倒时其他怪各立刻行动一次）、
##   烟火师（每次行动火花额外 +1；化形起火花满触发再动时自己多动一次；随机雷电段数没做）。
## - 终焉效果（cc/tianqi-alien-finale）：战狂免疫能力值减益（BattleLogic.sequence_buff）；号令官同场每多一只活着的怪自己多再动 1 次（上限 3）；
##   烟火师火花满时额外对我方全体轰炸一次（T407 起按每人生命上限 finale_bomb_pct%×交锋，护盾照吸；回退口径攻击×系数×攻÷(攻＋防)×出伤倍率）；战意满层那次再动伤害 ×2。
##   战意化形起：满层再动时清掉自己一个减益（能力值减益或减益状态）。连击兵这个种类还没做。
## - 火花（本线核心计量）：异化怪每行动 +1，满 10（终焉在场时 6）全体异化怪立刻再动一次，火花归零。
## - 交锋（线规则）：场上有异化怪时，从第 3 回合起双方伤害每回合 +10%（上限 +100%）。
## 计量和层数现在只在战斗日志里报（battle_text），没有专门的计量条（画面归 B 界面车道）。
##
## 开关：XTianqiWarLine.ENABLED（战争线整条）；只认天启篇存档、发行构建里还要 XTianqi.RELEASE_OPEN。没 prepare 的战斗一概不动。

const META := "xwar_alien"
## O-639（T394）：终焉烟火师轰炸乘攻击方出伤倍率（XEnemy.output_scale；守层者按层重算的那个，其余敌人是 1 不变），系数读表 finale_bomb。
## 原来轰炸直接按攻击力算、漏乘倍率：31～33 层守层者攻击 264 万、倍率约 1e-5，普通招每下打我方约 500，轰炸一下每人约 390 万，第 1 回合团灭。
## 回退：BOMB_SCALE = false（不乘倍率、系数回到原来的 BOMB_LEGACY_COEF）。
static var BOMB_SCALE := true
const BOMB_LEGACY_COEF := 1.5
## O-650（T407，D260）：轰炸改按我方每人生命上限百分比扣血（表 finale_bomb_pct，整数 %），交锋照乘、护盾照吸，不看攻防、不乘出伤倍率。
## T394 修后按攻击算每下只扣 0.1%～0.9% 血，近乎装饰；T407 两轮量 5～20%，取 5（交锋叠上每下 6%～10%、无秒杀，8% 起烟火师场胜率掉一半）。回退：BOMB_PCT = false（回到 T394 的攻击×系数×出伤倍率口径，BOMB_SCALE 照旧管它）。
static var BOMB_PCT := true
## 量数用：每下轰炸 [扣的血÷生命上限]（只在 BOMB_STATS_ON 时记，游戏里不开）
static var BOMB_STATS_ON := false
static var bomb_stats: Array = []

static var _pending := ""


static func data() -> Dictionary:
	return XTianqiWarLine.data().get("alien", {})


static func preset(key: String) -> Dictionary:
	var p = XTianqiWarLine.data().get("presets", {}).get(key)
	return p if p is Dictionary else {}


## 下一场战斗按这个预设异化（omen／spread／apostle10／apostle20／apostle30）。不收时返回 false。
static func prepare(key: String, s: XState = null) -> bool:
	if preset(key).is_empty() or not XTianqiWarLine.allowed(s):
		_pending = ""
		return false
	_pending = key
	return true


static func pending() -> String:
	return _pending


static func active(logic) -> bool:
	return logic != null and logic.has_meta(META)


static func fight(logic) -> Dictionary:
	return logic.get_meta(META) if active(logic) else {}


static func tier_info(tier: String) -> Dictionary:
	var t = data().get("tiers", {}).get(tier)
	return t if t is Dictionary else {}


static func kind_info(kind: String) -> Dictionary:
	var k = data().get("kinds", {}).get(kind)
	return k if k is Dictionary else {}


## 某只敌人的异化记录 {tier, kind, idx, fervor, rage}；不是异化怪为空
static func unit(logic, e) -> Dictionary:
	return fight(logic).get("units", {}).get(e, {}) if active(logic) else {}


static func is_alien(logic, e) -> bool:
	return not unit(logic, e).is_empty()


## BattleLogic.setup：敌群建完后调（四骑士 setup 之后）
static func setup(logic, s: XState) -> void:
	if logic.has_meta(META):
		logic.remove_meta(META)
	var key := _pending
	_pending = ""
	if key == "" or not XTianqiWarLine.allowed(s):
		return
	var p := preset(key)
	var picks := _pick_units(logic.enemies, p.get("units", "all"))
	apply(logic, s, key, picks.map(func(e): return {"enemy": e, "tier": str(p.tier), "kind": str(p.kind)}))


## 本线异化种类里已经做好战斗规则的（按段异化 XTianqiSegAlien 只从这里面抽；连击兵还没做）
static func kinds() -> Array:
	return data().get("kinds", {}).keys()


## 把指定的敌人变成异化怪（预设和按段异化共用）：list 每项 {enemy, tier, kind}；返回 true＝这场有异化
static func apply(logic, s: XState, key: String, list: Array) -> bool:
	if logic.has_meta(META):
		logic.remove_meta(META)
	if list.is_empty() or not XTianqiWarLine.allowed(s):
		return false
	var f := {"preset": key, "units": {}, "sparks": 0, "queue": [], "hit": {}, "cmd_buff": {}, "cmd_down": {}}
	for row in list:
		var e = row.enemy
		var tier := str(row.tier)
		var kind := str(row.kind)
		var ti := tier_info(tier)
		var ki := kind_info(kind)
		if ti.is_empty() or ki.is_empty():
			continue
		var idx := int(ti.get("idx", 0))
		f.units[e] = {"tier": tier, "kind": kind, "idx": idx, "fervor": 0, "rage": 0.0}
		if kind == "berserk":
			var m := float(ki.mult[idx])
			for i in range(8):
				e.add_param(i, e.param_base_unscaled(i) * (m - 1.0))
		e.add_param(0, e.param_base_unscaled(0) * (float(ti.hp) - 1.0) * (float(ki.mult[idx]) if kind == "berserk" else 1.0))
		e.hp = e.mhp
		e.mp = e.mmp
		e.set_meta("tianqi_prefix", str(ti.name) + "·")
	if f.units.is_empty():
		return false
	logic.set_meta(META, f)
	_apply_commander(logic, f)
	var names := PackedStringArray()
	for e in f.units:
		names.append("%s（%s·%s）" % [e.original_name(), str(tier_info(str(f.units[e].tier)).name), str(kind_info(str(f.units[e].kind)).name)])
	_say(f, "战场上燃起了火花：%s。异化怪每次行动积 1 点火花，满 %d 点全体再次行动 1 次。" % ["、".join(names), spark_full(logic)])
	for e in f.units:
		if str(f.units[e].kind) == "fervor":
			_say(f, "战意：每被攻击一次叠一层，满 %d 层再次行动 1 次。" % int(kind_info("fervor").full[int(f.units[e].idx)]))
			break
	return true


static func _pick_units(enemies: Array, spec) -> Array:
	var list := enemies.filter(func(e): return not e.hidden)
	if spec is Array:
		var out := []
		for i in spec:
			if int(i) >= 0 and int(i) < list.size():
				out.append(list[int(i)])
		return out
	if str(spec) == "guardian":
		var g := list.filter(func(e): return str(e.original_name()).contains("守层者"))
		return g if not g.is_empty() else list.slice(0, 1)
	return list


## 火花满几点触发：终焉级在场时少一些
static func spark_full(logic) -> int:
	var sp: Dictionary = data().get("sparks", {})
	for e in fight(logic).get("units", {}):
		if e.is_alive() and str(fight(logic).units[e].tier) == "zhongyan":
			return int(sp.full_zhongyan)
	return int(sp.full)


## 号令官存活：同场其他怪（含小怪）属性提高；号令官倒下就收回
static func _apply_commander(logic, f: Dictionary) -> void:
	var cmd = _commander(logic, f)
	var rate := 0.0
	if cmd != null:
		rate = float(kind_info("commander").buff[int(f.units[cmd].idx)])
	for e in logic.enemies:
		var want := rate if e.is_alive() else 0.0
		var have := float(f.cmd_buff.get(e, 0.0))
		if is_equal_approx(want, have):
			continue
		for i in range(2, 8):
			e.add_param(i, e.param_base_unscaled(i) * (want - have))
		f.cmd_buff[e] = want


static func _commander(logic, f: Dictionary):
	for e in f.units:
		if e.is_alive() and str(f.units[e].kind) == "commander":
			return e
	return null


static func _say(f: Dictionary, text: String) -> void:
	f.queue.append({"type": "battle_text", "text": text})


static func take_logs(logic) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	var out: Array = f.queue
	f.queue = []
	return out


## BattleLogic.make_action_times：号令官在场时同场所有怪每回合多动几次
static func extra_actions(logic, b) -> int:
	if not active(logic) or not b is XEnemy:
		return 0
	var f := fight(logic)
	var cmd = _commander(logic, f)
	if cmd == null:
		return 0
	var n := int(kind_info("commander").extra[int(f.units[cmd].idx)])
	if is_same(b, cmd) and int(f.units[cmd].idx) >= 3:  # 终焉号令官：同场每多一只活着的怪自己多再动 1 次
		var others: int = logic.alive(logic.enemies).filter(func(e): return not is_same(e, cmd)).size()
		n += mini(int(kind_info("commander").get("finale_cap", 3)), others)
	return n


## BattleLogic.act 末尾：火花、战意、号令官倒下
static func after_action(logic, u) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	var again := []
	var ru: Dictionary = f.units.get(u, {})
	if int(ru.get("boost", 0)) > 0:
		ru.boost = 0  # 战意终焉：加倍的那次再动打完了（它满层后排在最前，下一次行动就是那次再动）
	if is_alien(logic, u):
		var n := int(data().sparks.per_action) + (int(kind_info("pyro").spark_extra) if str(f.units[u].kind) == "pyro" else 0)
		f.sparks = int(f.sparks) + XTianqiRewards.spark_gain(logic, n)  # 天启篇奖励：净印·止戈几率不加
		var full := spark_full(logic)
		if int(f.sparks) >= full:
			f.sparks = 0
			for e in f.units:
				if e.is_alive():
					again.append(e)
					if str(f.units[e].kind) == "pyro" and int(f.units[e].idx) >= 2:
						again.append(e)  # 烟火师化形：自己再多动一次
			_say(f, "火花满了（%d 点）：异化怪全体再动！" % full)
			for e in f.units:
				if e.is_alive() and str(f.units[e].kind) == "pyro" and int(f.units[e].idx) >= 3:
					_bomb(logic, f, e)  # 烟火师终焉：火花满额外全体轰炸
		else:
			_say(f, "火花 %d／%d。" % [int(f.sparks), full])
	# 战意：这一次行动里被我方打到的战意怪各叠一层
	for e in f.hit.keys():
		var r: Dictionary = f.units.get(e, {})
		if r.is_empty() or not e.is_alive():
			continue
		r.fervor = int(r.fervor) + 1
		var need := int(kind_info("fervor").full[int(r.idx)])
		if int(r.fervor) >= need:
			r.fervor = 0
			again.append(e)
			_say(f, "%s战意满了：再次行动！" % e.display_name())
			if int(r.idx) >= 2:
				_cleanse_one(logic, f, e)  # 战意化形：再动时清掉自己一个减益
			if int(r.idx) >= 3:
				r.boost = 1  # 战意终焉：这次再动伤害 ×2（它这次再动结束时清）
		else:
			_say(f, "%s战意 %d／%d。" % [e.display_name(), int(r.fervor), need])
	f.hit = {}
	# 号令官倒下：收回加成；化形起其他怪各立刻行动一次
	for e in f.units:
		if str(f.units[e].kind) == "commander" and e.is_dead() and not f.cmd_down.has(e):
			f.cmd_down[e] = true
			_say(f, "号令官倒下了。")
			if int(f.units[e].idx) >= 2:
				for o in logic.alive(logic.enemies):
					again.append(o)
	_apply_commander(logic, f)
	for i in range(again.size() - 1, -1, -1):
		logic.current_order.push_front(again[i])
	return take_logs(logic)


## 烟火师终焉：对我方全体轰炸一次（同骑士 perform 的口径：攻击×系数×攻÷(攻＋防)，交锋照乘；T394 起再乘攻击方出伤倍率）
static func _bomb(logic, f: Dictionary, e) -> void:
	var coef := float(kind_info("pyro").get("finale_bomb", 16)) if BOMB_SCALE else BOMB_LEGACY_COEF
	var scale := float(e.output_scale) if BOMB_SCALE and e is XEnemy else 1.0  # T394：同 XDamage.finish 乘守层者出伤倍率
	var pct := int(kind_info("pyro").get("finale_bomb_pct", 0)) if BOMB_PCT else 0  # T407：按生命上限百分比
	var atk: float = maxf(1.0, float(e.atk))
	var hit := 0
	for a in logic.alive(logic.actors):
		var v: float
		if pct > 0:
			v = floorf(float(a.mhp) * float(pct) / 100.0 * clash_mult(logic))
		else:
			var rate := XTianqiResist.strike_rate(logic, e, a, false)  # T889：启封新公式只看抗性；0＝旧公式
			v = floorf(atk * coef * (rate if rate > 0.0 else atk / (atk + maxf(0.0, float(a.def)))) * clash_mult(logic) * scale)
		if v <= 0.0:
			continue
		var before: float = a.hp
		a.hp = maxf(0.0, a.hp - float(a.absorb_shield(v)))
		if BOMB_STATS_ON:
			bomb_stats.append((before - a.hp) / maxf(1.0, float(a.mhp)))
		a.refresh_resources()
		f.queue.append({"type": "regen", "target": a, "hp": before - a.hp, "views": logic.views([a])})
		if a.is_dead():
			logic._die(a)
			f.queue.append({"type": "collapse", "target": a, "views": logic.views([a])})
		hit += 1
	if hit > 0:
		_say(f, "%s的烟火落了下来：我方全体被轰炸。" % e.display_name())


## 战意化形：清掉自己一个减益（先能力值减益，再减益状态）
static func _cleanse_one(logic, f: Dictionary, e) -> void:
	for i in e.buffs.size():
		if int(e.buffs[i]) < 0:
			logic.sequence_buff(e, i, false, false, 0)
			_say(f, "%s甩掉了一个减益。" % e.display_name())
			return
	for st in e.states():
		var id := int(st.get("id", 0))
		if id != 1 and XBossStatus.kind_of(st) == "Debuff":
			logic._state_remove(e, id)
			_say(f, "%s甩掉了一个减益。" % e.display_name())
			return


## BattleLogic.sequence_buff：终焉战狂免疫能力值减益
static func blocks_debuff(logic, t) -> bool:
	if not active(logic):
		return false
	var r: Dictionary = fight(logic).units.get(t, {})
	return not r.is_empty() and str(r.kind) == "berserk" and int(r.idx) >= 3


## 交锋：场上有异化怪时，从第 3 回合起每回合伤害 +10%，上限 +100%
static func clash_mult(logic) -> float:
	if not active(logic):
		return 1.0
	var f := fight(logic)
	if not f.units.keys().any(func(e): return e.is_alive()):
		return 1.0
	var c: Dictionary = data().clash
	var n := int(logic.turn) - int(c.from_turn) + 1
	return 1.0 + minf(float(c.cap), float(c.per_turn) * maxf(0.0, float(n)))


## BattleLogic.execute_hp_damage：交锋加伤；战意记被打；战狂化形受伤加攻（folded=true 只跳倍率，保留战意／战狂受击结算）
static func hp_damage(logic, u, t, value: float, folded := false) -> float:
	if not active(logic) or value <= 0.0:
		return value
	var f := fight(logic)
	if not folded:
		value *= clash_mult(logic)
		var ru: Dictionary = f.units.get(u, {})
		if int(ru.get("boost", 0)) > 0 and t is XActor:
			value *= float(kind_info("fervor").get("finale_mult", 2.0))  # 战意终焉：满层那次再动伤害加倍
	var r: Dictionary = f.units.get(t, {})
	if not r.is_empty() and u is XActor:
		if str(r.kind) == "fervor":
			f.hit[t] = true
		elif str(r.kind) == "berserk" and int(r.idx) >= 2 and not XTianqiAttackLine.is_tail(logic):
			t.add_param(2, t.param_base_unscaled(2) * float(kind_info("berserk").rage_per_hit))
	return value


static func end(logic) -> void:
	if logic != null and logic.has_meta(META):
		var f := fight(logic)
		for e in f.get("units", {}):
			if e.has_meta("tianqi_prefix"):
				e.remove_meta("tianqi_prefix")
		logic.remove_meta(META)
		f.clear()


# ---- 战中「本场规则」条（T386 / K1b）：只读出口，零逻辑修改、零随机数；玩家可见文字照小A 文字审定稿（T387） ----

static func battle_rules(logic) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	var kinds := XTianqiBattleRules.alien_kinds(f)
	if kinds.is_empty():
		return []
	var out := []
	var base := {"line": "war", "icon": XTianqiBattleRules.LINE_ICONS.war, "tone": "line", "priority": 30}
	for kind in kinds:
		var idx := int(kinds[kind])
		var ki := kind_info(str(kind))
		var o := base.duplicate()
		o["badge"] = XTianqiBattleRules.tier_badge(idx)
		o["counter"] = XTianqiBattleRules.tier_name(idx)
		var text := ""
		match str(kind):
			"fervor":
				var best := [0, int(ki.full[idx])]
				for e in f.units:
					var u: Dictionary = f.units[e]
					if e.is_alive() and str(u.kind) == "fervor":
						var need := int(ki.full[int(u.idx)])
						if best[1] - best[0] > need - int(u.fervor):
							best = [int(u.fervor), need]
				o["counter"] = "%d / %d" % best
				o["value"] = float(best[0])
				o["max_value"] = float(best[1])
				if best[1] - best[0] <= 1:
					o["tone"] = "warn"
					o["priority"] = 10
				text = XTianqiBattleRules.tier_tail("每次受击叠 1 层「战意」，满 %d 层再次行动 1 次。" % best[1], idx, "再动时净化 1 个减益。", "再动伤害 ×2。")
			"commander":
				o["counter"] = "敌方 +%s" % XTianqiBattleRules.pct(float(ki.buff[idx]))
				text = XTianqiBattleRules.tier_tail("在场时敌方全体属性 +%s，每回合额外行动 %d 次。" % [XTianqiBattleRules.pct(float(ki.buff[idx])), int(ki.extra[idx])],
					idx, "倒下时敌方全体再动。", "随存活敌人数追加再动。")
			"berserk":
				text = XTianqiBattleRules.tier_tail("基础属性大幅强化。", idx, "每次受击攻击 +5%。", "免疫能力减益。")
			"pyro":
				var n := int(data().sparks.per_action) + int(ki.get("spark_extra", 1))
				o["counter"] = "火花 +%d" % n
				text = XTianqiBattleRules.tier_tail("每次行动额外积蓄 %d 点火花。" % n, idx, "满火花时额外再动。", "满火花时触发全体轰炸。")
				if idx >= 3:
					o["tone"] = "warn"
		out.append(XTianqiBattleRules.entry("alien:war:" + str(kind), "alien", str(ki.get("name", kind)), text, o))
	var c: Dictionary = data().clash
	var m := clash_mult(logic)
	var co := base.duplicate()
	co["priority"] = 20
	co["counter"] = ("伤害 +%s" % XTianqiBattleRules.pct(m - 1.0)) if m > 1.0 else "第 %d 回合起" % int(c.from_turn)
	out.append(XTianqiBattleRules.entry("alien:war:clash", "alien", "交锋",
		"有异化敌人在场时，第 %d 回合起敌我双方伤害每回合 +%s（上限 +%s）。" % [int(c.from_turn), XTianqiBattleRules.pct(float(c.per_turn)), XTianqiBattleRules.pct(float(c.cap))], co))
	return out
