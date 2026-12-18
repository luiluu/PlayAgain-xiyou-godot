class_name XXmasTrial
extends RefCounted
## 【cc·T799·未经审查】圣诞活动 D 卡：诡异圣诞树「树根」（活动副本）／「树顶」（特殊挑战）三档六场（D353～D374，西游档，天启篇零影响）。
## 依据：私密设计仓 重制设定/圣诞活动_v0.6_整理稿.md 第一、二节；协作交接/核查报告/圣诞_接口审_小o.md 3.1 节、第五节、第六节 D 行。
##
## - 三档固定采用 24／27／30 层守关者的面板、抗性、行动表及三类战斗事件（开场、循环、残血变身）。
##   一阶段与入魔都使用圣诞记录，保留活动外观、零常规战利品和无守层者标签；不运行塔内地图结算。
## - 开战快照难度：真洪荒固定按 8 号倍率；其余按存档难度夹在 2～6，生命再乘本档系数。仓库难度倍率照常。
## - 刷法（v0.6 补）：12-20 起树根、树顶同时开、不限次数；打完原地再战（不用回大厅点对话）。每次开打前重验活动阶段、档身份。
##   已开打的场次按开战快照结算（跨日、跨 01-03 也不丢已赢的）。
## - 噬冬古树（树顶）机制见 XXmasTreeBattle。
## - 结算（热红酒、坐骑、保底、套装掉落）是 E 卡；成就是 I 卡。本卡只交场次上下文（context）和结束事件（on_trial_end），
##   并在存档 flags.xmas_2026.trial 记进树／树根通关数／树顶各档通关数（只记数，不发奖）。
## 开关：ENABLED＝false 或 XXmas.ENABLED＝false：入口不开、敌人敌群表外记录不认（挂树状态是常驻定义，照旧能查）。

static var ENABLED := true

const META := "xmas_trial"        # 本场上下文（logic 的 meta）
const SECTION := "trial"          # 存档 flags.xmas_2026.trial

const KIND_ROOT := "root"
const KIND_TOP := "top"
const KIND_BRANCH := "branch"
const GIFT_VAR := 842

# 第三档 538 的圣诞镜像，两个路线分开保留树根／树顶身份。
const ROOT_PHASE2 := 9710
const TOP_PHASE2 := 9711
# 非洪荒的生命面板系数（只乘一阶段）。保留双攻、双防、敏捷和幸运的原倍率；洪荒存档不乘。
const NON_HONGHUANG_HP_RATE := [130.0, 36.0, 8.0]
# 第三档入魔（538 镜像）后的生命系数，单独调（协调 12-18 定）：目标是普通天灾毕业队入魔后能打完。洪荒存档按原 30 层口径为 1。
const NON_HONGHUANG_PHASE2_HP_RATE := 0.22
# 见面礼口径（协调 12-18 定）：大厅里变量 842 是玩家早年在 30 层交没交礼的陈旧值，圣诞场不读它，固定当作已交礼，开场只走天道领域*伪。

## 树顶冻枝：每只的最大生命＝本档古树最大生命×此比例（数值待实测，交付单列「要 Kyo 过目」）。
## 表里的面板按原守层者基础值×比例；开战时（battle_setup）再按古树实战最大生命（含难度倍率、人数增益等）补到同一比例（R1 P2-3）
const BRANCH_HP_RATE := 0.03
## 冻枝从首领继承的特性只留防御与抗性：属性有效度（11）、防御／魔防比率（21 的 3、5）。反击、再生、闪避、命中、攻击属性一律不带（R1 P2-3）
const BRANCH_KEEP_TRAITS := {11: [], 21: [3, 5]}
## 树顶敌群里预留的冻枝格数（开战全隐藏，挂人时出现；最多 5 人出战）
const BRANCH_SLOTS := 5

## 占位战斗图（美术还在出；正式图名照 content/xiyou/img/christmas/ 留接口，见 ART）
const PLACEHOLDER := {KIND_ROOT: "sj-export", KIND_TOP: "OT02_02_Treant_c-export", KIND_BRANCH: "gblmn"}
## 正式图名（content/xiyou/img/christmas/<名>.png）：T805 噬冬古树（树根／树顶共用）与冻枝，图到位由 battler_name 自动启用
const ART := {
	KIND_ROOT: "battle_winter_maw_tree",
	KIND_TOP: "battle_winter_maw_tree",
	KIND_BRANCH: "battle_winter_maw_frozen_branch",
}
const ART_DIR := "res://content/xiyou/img/christmas/"

## 站位：首领左侧中间，冻枝在它右边散开
const BOSS_POS := [214, 400]
const BRANCH_POS := [[330, 250], [370, 330], [330, 420], [420, 290], [420, 380]]

const NAMES := {KIND_ROOT: "诡异圣诞树·树根", KIND_TOP: "噬冬古树", KIND_BRANCH: "冻枝"}
const KIND_LABEL := {KIND_ROOT: "树根（活动副本）", KIND_TOP: "树顶（特殊挑战）"}


static func on() -> bool:
	return ENABLED and XXmas.ENABLED


# ==== 号段解码 ====

## 敌人号 → [档, 类]；不是本卡的返回 []
static func decode_enemy(id: int) -> Array:
	if id == ROOT_PHASE2:
		return [2, KIND_ROOT]
	if id == TOP_PHASE2:
		return [2, KIND_TOP]
	var i := XXmas.ROOT_ENEMY_IDS.find(id)
	if i >= 0:
		return [i, KIND_ROOT]
	i = XXmas.TOP_BOSS_IDS.find(id)
	if i >= 0:
		return [i, KIND_TOP]
	i = XXmas.TOP_BRANCH_IDS.find(id)
	if i >= 0:
		return [i, KIND_BRANCH]
	return []


## 敌群号 → [档, 路（root／top）]
static func decode_troop(id: int) -> Array:
	var i := XXmas.ROOT_TROOP_IDS.find(id)
	if i >= 0:
		return [i, KIND_ROOT]
	i = XXmas.TOP_TROOP_IDS.find(id)
	if i >= 0:
		return [i, KIND_TOP]
	return []


static func troop_id(kind: String, tier: int) -> int:
	var t := XXmas.tier_info(tier)
	if t.is_empty():
		return 0
	return int(t.root_troop) if kind == KIND_ROOT else int(t.top_troop)


static func is_branch(e) -> bool:
	return e is XEnemy and XXmas.TOP_BRANCH_IDS.has(int(e.enemy_id))


static func is_top_boss(e) -> bool:
	return e is XEnemy and (e.enemy_id == TOP_PHASE2 or XXmas.TOP_BOSS_IDS.has(e.enemy_id))


# ==== 表外记录（XXmasRecords 自动发现） ====

static func xmas_register_records() -> void:
	XXmasRecords.register_provider("Enemies", "xmas_trial", func(id, table): return enemy_rec(int(id), table) if on() else {}, false)
	XXmasRecords.register_provider("Troops", "xmas_trial", func(id, _table): return troop_rec(int(id)) if on() else {}, false)
	XXmasRecords.register_provider("States", "xmas_trial", func(id, table): return state_rec(int(id), table), true)


## 战斗图：正式图到了用正式图，没到用占位
static func battler_name(kind: String) -> String:
	var art := str(ART.get(kind, ""))
	if art != "" and ResourceLoader.exists(ART_DIR + art + ".png"):
		return art
	return str(PLACEHOLDER.get(kind, ""))


## 本卡美术的实际路径（给 XDB.img_path 的 sv_enemies 路由用；仅西游档、正式图未到返回 ""）
static func battler_path(name: String) -> String:
	if not on() or not XXmas.db_xiyou_allowed() or not ART.values().has(name):
		return ""
	var p := ART_DIR + name + ".png"
	return p if ResourceLoader.exists(p) else ""


static func enemy_rec(id: int, table: Array) -> Dictionary:
	var d := decode_enemy(id)
	if d.is_empty():
		return {}
	var tier: int = d[0]
	var kind: String = d[1]
	var phase2 := id == ROOT_PHASE2 or id == TOP_PHASE2
	var t := XXmas.tier_info(tier)
	var ref_id := int(t.ref_enemy_phase2) if phase2 else int(t.ref_enemy)
	if ref_id <= 0 or ref_id >= table.size() or not table[ref_id] is Dictionary:
		return {}
	var ref: Dictionary = table[ref_id]
	var out: Dictionary = ref.duplicate(true)
	out["id"] = id
	out["name"] = str(NAMES[kind])
	out["battlerName"] = battler_name(kind)
	out["battlerHue"] = 0
	out["exp"] = 0
	out["gold"] = 0
	out["dropItems"] = []
	var p: Array = []
	for i in 8:
		var rp: Array = ref.get("params", [])
		p.append(float(rp[i]) if i < rp.size() else 0.0)
	var boss := XEnemy.boss_id(ref_id)
	var absorb := ""
	var ref_meta: Dictionary = ref.get("meta", {}) if ref.get("meta") is Dictionary else {}
	if ref_meta.has("Element Absorb"):
		absorb = "<Element Absorb:%s>\n" % str(ref_meta["Element Absorb"])
	if kind == KIND_BRANCH:
		# 冻枝：血量是本档古树的一小截，防御照古树，不出手（只是挂人的枝条，打断放人）
		out["params"] = [floor(p[0] * BRANCH_HP_RATE), 0, 0, p[3], 0, p[5], floor(p[6] * 0.5), 0].map(func(v): return int(v))
		out["actions"] = []
		out["traits"] = (ref.get("traits", []) as Array).filter(func(t): return _branch_keeps(t)).map(func(t): return (t as Dictionary).duplicate())
		boss = false
	else:
		out["params"] = p.map(func(v): return int(v))
	var label := "树根" if kind == KIND_ROOT else ("树顶" if kind == KIND_TOP else "树顶冻枝")
	out["note"] = "NoElite\n<EnemyNote>\n圣诞活动·%s（第%d档）\n</EnemyNote>\n%s%s<EnemyRace: 3>\n<Hide HP Gauge>\n<Breathing Speed: 11>\n<DontEsc>" % [
		label, tier + 1, absorb, "<Boss>\n" if boss else ""]
	var meta: Dictionary = ref_meta.duplicate(true) if kind != KIND_BRANCH else {}
	if kind == KIND_BRANCH and ref_meta.has("Element Absorb"):
		meta["Element Absorb"] = ref_meta["Element Absorb"]
	for k in ["hp", "mp", "atk", "def", "mat", "mdf", "agi", "luk", "Enemy Drops", "/Enemy Drops", "Sideview Battler", "Sideview No Collapse",
			"Sideview Weapon", "Sideview Show Shadow", "elite", "boss", "Boss", "EnemyNote", "/EnemyNote"]:
		meta.erase(k)
	if boss:
		meta["Boss"] = true
	out["meta"] = meta
	return out


static func _branch_keeps(t) -> bool:
	if not t is Dictionary or not BRANCH_KEEP_TRAITS.has(int(t.get("code", 0))):
		return false
	var ids: Array = BRANCH_KEEP_TRAITS[int(t.code)]
	return ids.is_empty() or ids.has(int(t.get("dataId", -1)))


static func troop_rec(id: int) -> Dictionary:
	var d := decode_troop(id)
	if d.is_empty():
		return {}
	var tier: int = d[0]
	var kind: String = d[1]
	var t := XXmas.tier_info(tier)
	var members := []
	if kind == KIND_ROOT:
		members.append({"enemyId": int(t.root_enemy), "x": BOSS_POS[0], "y": BOSS_POS[1], "hidden": false})
	else:
		members.append({"enemyId": int(t.top_boss), "x": BOSS_POS[0], "y": BOSS_POS[1], "hidden": false})
		for i in BRANCH_SLOTS:
			members.append({"enemyId": int(t.top_branch), "x": int(BRANCH_POS[i][0]), "y": int(BRANCH_POS[i][1]), "hidden": true})
	return {"id": id, "name": "圣诞活动·%s·第%d档" % [NAMES[kind], tier + 1], "members": members, "pages": _battle_pages(t, kind)}


## 只借原敌群的战斗页。塔层入口和胜利事件仍由各自地图负责。
static func _battle_pages(t: Dictionary, kind: String) -> Array:
	var src: Array = XDB.rec("Troops", int(t.ref_troop)).get("pages", [])
	var pages := src.slice(0, 2).duplicate(true)  # 依原顺序：循环、开场
	for pg in pages:
		pg.list = _gift_paid(pg.list)
	if int(t.ref_enemy_phase2) == 0 or src.size() < 3:
		return pages
	var phase2: Dictionary = src[2].duplicate(true)
	phase2["xmas_live_boss"] = true
	# 去掉塔内玉帝肖像和自报身份，保留变身与随后的领域、回归。
	phase2.list = (phase2.list as Array).filter(func(c): return int(c.code) not in [101, 401])
	for c in phase2.list:
		if int(c.code) == 336:
			c.parameters[1] = ROOT_PHASE2 if kind == KIND_ROOT else TOP_PHASE2
	pages.append(phase2)
	return pages


## 把「如果 842＝0（没交见面礼）……否则……」换成否则分支（已交礼：公共事件 1400、天道领域*伪）。
static func _gift_paid(list: Array) -> Array:
	var out := []
	var i := 0
	while i < list.size():
		var c: Dictionary = list[i]
		var p: Array = c.get("parameters", [])
		if int(c.code) != 111 or p.size() < 5 or int(p[0]) != 1 or int(p[1]) != GIFT_VAR:
			out.append(c)
			i += 1
			continue
		var ind := int(c.indent)
		var in_else := false
		i += 1
		while i < list.size():
			var d: Dictionary = list[i]
			if int(d.indent) == ind and int(d.code) == 411:
				in_else = true
			elif int(d.indent) == ind and int(d.code) == 412:
				i += 1
				break
			elif in_else and int(d.indent) > ind and int(d.code) != 0:
				var e := d.duplicate(true)
				e.indent = int(d.indent) - 1
				out.append(e)
			i += 1
	return out


## 第三档入魔：生命按本档难度倍率×入魔系数重算（非洪荒）；只认 538 镜像。
static func after_transform(logic, e) -> void:
	if not (e is XEnemy) or not (e.enemy_id == ROOT_PHASE2 or e.enemy_id == TOP_PHASE2):
		return
	var ctx := context(logic)
	if ctx.is_empty() or bool(ctx.honghuang):
		return
	var rates: Array = XEnemy.difficulty_rates(int(ctx.difficulty))
	rates[0] = float(rates[0]) * NON_HONGHUANG_PHASE2_HP_RATE
	e._rates = rates


static func compensation_floor(s, id: int) -> int:
	if not on() or not XXmas.is_xiyou_save(s):
		return 0
	var d := decode_troop(id)
	return 0 if d.is_empty() else int(XXmas.tier_info(d[0]).floor)


## 挂树冻住（19702）：不能行动、受治疗为 0、不随受伤／行动／回合解除；只有冻枝被打断才放（XXmasTreeBattle 维持）。
## 被驱散了也会在行动收尾补回（绑定关系才是准的）。
static func state_rec(id: int, table: Array) -> Dictionary:
	if id != XXmas.STATE_TREE_FROZEN:
		return {}
	var base: Dictionary = table[1082] if table.size() > 1082 and table[1082] is Dictionary else {}
	var out: Dictionary = base.duplicate(true)
	out["id"] = id
	out["name"] = "寒枝束缚"
	out["iconIndex"] = 1170
	out["restriction"] = 4
	out["autoRemovalTiming"] = 0
	out["minTurns"] = 1
	out["maxTurns"] = 1
	out["chanceByDamage"] = 0
	out["removeByDamage"] = false
	out["removeByRestriction"] = false
	out["removeAtBattleEnd"] = true
	out["removeByWalking"] = false
	out["motion"] = 3
	out["overlay"] = 7
	out["priority"] = 90
	out["traits"] = [{"code": 23, "dataId": 2, "value": 0.0}]  # 受治疗 ×0（普通治疗救不下来）
	out["effects"] = []
	out["message1"] = "被悬上了冻枝！"
	out["message2"] = "被悬上了冻枝！"
	out["message3"] = ""
	out["message4"] = "挣脱冻枝，落回地面。"
	out["note"] = ""
	out["meta"] = {}
	return out


# ==== 开战（XBattleLogic.setup 建完敌人后调） ====

## 难度快照：真洪荒 8；否则存档难度夹在 2～6
static func difficulty_of(s) -> int:
	if XHonghuang.is_honghuang(s):
		return 8
	return clampi(int(s.difficulty), 2, 6)


static func battle_setup(logic) -> void:
	if logic.has_meta(META):
		logic.remove_meta(META)
	var s = logic.state
	if not on() or not XXmas.is_xiyou_save(s):
		return
	var d := decode_troop(int(logic.troop_id))
	if d.is_empty():
		return
	var diff := difficulty_of(s)
	var ctx := {"kind": str(d[1]), "tier": int(d[0]), "troop": int(logic.troop_id), "difficulty": diff,
		"honghuang": XHonghuang.is_honghuang(s), "save_difficulty": int(s.difficulty), "date": XXmas.today(),
		"phase": XXmas.phase(s), "serial": 0}
	# 场次校验（R1 P3-2）：run 开打前登记的场次（同一敌群、同一份档）才盖上场次号；别处开的同号敌群场次号 0，run 不认
	if not _armed.is_empty() and int(_armed.troop) == int(logic.troop_id) and (_armed.save as WeakRef).get_ref() == s:
		ctx["serial"] = int(_armed.serial)
	_armed = {}
	logic.set_meta(META, ctx)
	var rates := XEnemy.difficulty_rates(diff)
	if not bool(ctx.honghuang):
		rates[0] = float(rates[0]) * float(NON_HONGHUANG_HP_RATE[int(ctx.tier)])
	var boss = null
	for e in logic.enemies:
		if decode_enemy(int(e.enemy_id)).is_empty():
			continue
		e._rates = rates
		e.recover_all()
		if is_top_boss(e):
			boss = e
	if boss != null:
		_fit_branch_hp(logic, boss)
	XXmasTreeBattle.setup(logic)


## 冻枝血量按古树开战时的实战最大生命×BRANCH_HP_RATE（本场固定，之后古树面板再变也不跟）：用敌人的 paramPlus 补差
static func _fit_branch_hp(logic, boss) -> void:
	var target := floorf(float(boss.mhp) * BRANCH_HP_RATE)
	for e in logic.enemies:
		if not is_branch(e) or target <= 0.0:
			continue
		for _i in 2:  # 先按倍率反推，再按取整后的差补一次
			var now := float(e.mhp)
			if now == target:
				break
			var k := now / maxf(1.0, float(e.param_base_unscaled(0)) + float(e.param_plus(0)))
			e.add_param(0, (target - now) / maxf(k, 0.000001))
		e.recover_all()


## 本场上下文（E／G／I 卡用）：{kind, tier, troop, difficulty, honghuang, save_difficulty, date, phase}；不是圣诞场返回 {}
## XBattleLogic.end_battle 调：留下本场上下文给 run 结算（场景层只回结果号）
static func battle_end(logic) -> void:
	if logic != null and logic.has_meta(META):
		last_context = (logic.get_meta(META) as Dictionary).duplicate()


static func context(logic) -> Dictionary:
	if logic == null or not logic.has_meta(META):
		return {}
	return logic.get_meta(META)


# ==== 存档记数（只记数，不发奖） ====

## flags.xmas_2026.trial：entered 进过树；root_wins 树根累计通关（三档合计）；top_wins {t1,t2,t3}；top3_hard 第三档天灾／洪荒通关数
static func progress(s) -> Dictionary:
	if not XXmas.is_xiyou_save(s):
		return {}
	var r = XXmas.ensure_section(s, SECTION)
	if not r is Dictionary:
		return {}
	if not r.has("entered"):
		r["entered"] = false
	if not r.has("root_wins"):
		r["root_wins"] = 0
	if not r.get("top_wins") is Dictionary:
		r["top_wins"] = {}
	if not r.has("top3_hard"):
		r["top3_hard"] = 0
	return r


static func root_wins(s) -> int:
	var r = XXmas.peek_section(s, SECTION, {})
	return int(r.get("root_wins", 0)) if r is Dictionary else 0


## 结束事件（E 卡结算、I 卡成就挂这里）：cb.call(s, info)；info＝context＋{result: 0 胜 1 逃 2 败}
static var _listeners: Array = []


static func on_trial_end(cb: Callable) -> void:
	if cb.is_valid() and not _listeners.has(cb):
		_listeners.append(cb)


static func off_trial_end(cb: Callable) -> void:
	_listeners.erase(cb)


## 第一次进树（交互打开选单时调）
static func note_enter(s) -> void:
	var r := progress(s)
	if not r.is_empty() and not bool(r.entered):
		r["entered"] = true


## 一场打完（按开战快照记，不重验日期）
static func settle(s, ctx: Dictionary, result: int) -> Dictionary:
	var info := ctx.duplicate()
	info["result"] = result
	if ctx.is_empty() or not XXmas.is_xiyou_save(s):
		return info
	if result == 0:
		var r := progress(s)
		if str(ctx.kind) == KIND_ROOT:
			r["root_wins"] = int(r.get("root_wins", 0)) + 1
		else:
			var key := str(XXmas.tier_info(int(ctx.tier)).key)
			var tw: Dictionary = r.top_wins
			tw[key] = int(tw.get(key, 0)) + 1
			if int(ctx.tier) == 2 and (bool(ctx.get("honghuang", false)) or int(ctx.get("save_difficulty", 0)) == 6):  # 明确的天灾或真洪荒
				r["top3_hard"] = int(r.get("top3_hard", 0)) + 1
	XXmasAchievements.on_trial_settled(s, info)  # xmas-integ：I 卡伐木工／凛冬之主（原先没人挂 on_trial_end）
	for cb in _listeners.duplicate():
		if (cb as Callable).is_valid():
			(cb as Callable).call(s, info)
	return info


# ==== 流程（B 卡大厅树 EV084 调 enter） ====

const SPEAKER := "\\n<诡异圣诞树>"

## 最近一场的上下文（XBattleLogic 收场时留下；场景层拿不到 logic 时用）
static var last_context := {}
## run 开打前登记的场次（battle_setup 认领后清空）：{serial, troop, save: WeakRef}
static var _armed := {}
static var _serial := 0


static func _say(host, lines: Array) -> void:
	await host.show_text("", 0, lines)


static func _ask(host, lines: Array, choices: Array, cancel: int) -> int:
	return int(await host.show_text_with_choices("", 0, lines, choices, cancel))


## 现在能不能开打（每场开打前都重验）
static func can_start(s) -> bool:
	return on() and XXmas.is_xiyou_save(s) and XXmas.trial_open(s)


static func tier_label(tier: int) -> String:
	if tier == 2:
		return "第3档（%d层最终首领强度）" % int(XXmas.tier_info(tier).floor)
	return "第%d档（%d层守关强度）" % [tier + 1, int(XXmas.tier_info(tier).floor)]


## 大厅树入口（B 卡 XXmasLobby._enter_trial 按方法名找：先 enter_root／enter_top(host, s)，再 enter(host, s, branch)）。
## B 卡已经让玩家选过分路时直接进选档；enter 不带分路（或分路不认识）时自己问树根／树顶（R1 P1-1）
static func enter_root(host, s = null) -> void:
	await enter(host, s, KIND_ROOT)


static func enter_top(host, s = null) -> void:
	await enter(host, s, KIND_TOP)


static func enter(host, s = null, branch := "") -> void:
	if s == null:
		s = XState.current
	if not can_start(s):
		await _say(host, [SPEAKER + "古树静默矗立，通道尚未开启。"])
		return
	if s.battle_members().is_empty():
		await _say(host, [SPEAKER + "请先编组出战队伍后再来挑战。"])
		return
	note_enter(s)
	var kind := str(branch)
	if kind != KIND_ROOT and kind != KIND_TOP:
		var opts := [KIND_LABEL[KIND_ROOT], KIND_LABEL[KIND_TOP], "离开"]
		var pick := await _ask(host, [SPEAKER + "扭曲的枝条间挂着冻住的人影和锈铃。往哪儿去？"], opts, 2)
		if pick < 0 or pick > 1:
			return
		kind = KIND_ROOT if pick == 0 else KIND_TOP
	var tier := await _pick_tier(host, kind)
	if tier < 0:
		return
	await run(host, s, kind, tier)


static func _pick_tier(host, kind: String) -> int:
	var opts := []
	for i in XXmas.TIERS.size():
		opts.append(tier_label(i))
	opts.append("返回")
	var lines := [SPEAKER + "%s：请选择挑战档位。首领强度对应各层守关，并随当前难度增强。" % KIND_LABEL[kind]]
	if kind == KIND_TOP:
		lines.append("噬冬古树每回合会将一名队员悬于冻枝（无法行动、不可受疗与驱散）；击断冻枝方可解救，全队皆被挂上即判战败。")
	var t := await _ask(host, lines, opts, opts.size() - 1)
	return t if t >= 0 and t < XXmas.TIERS.size() else -1


## 开打并原地再战：每场开打前重验阶段与档身份
static func run(host, s, kind: String, tier: int) -> void:
	while true:
		if not can_start(s):
			await _say(host, [SPEAKER + "寒气散去，古树不再回应。"])
			return
		if XState.current != s:
			return  # 换档了：host.start_battle 开的是当前档，不替别的档开打
		last_context = {}
		_serial += 1
		var serial := _serial
		var troop := troop_id(kind, tier)
		_armed = {"serial": serial, "troop": troop, "save": weakref(s)}
		var result: int = await host.start_battle(troop, true, true)
		_armed = {}
		if result < 0:
			return  # 地图正忙，没开战
		await _drain_reserved(host, s)  # 胜／逃预约的战后清理（1308）先跑完再问再战（R1 P2-4）
		# 只兑现本次开战盖了场次号、同一份档的快照；对不上（快照丢了、换了档、别处的同号敌群）不计胜、不发结束事件（R1 P3-2）
		var ctx: Dictionary = last_context.duplicate()
		if ctx.is_empty() or int(ctx.get("serial", 0)) != serial or int(ctx.get("troop", 0)) != troop or XState.current != s:
			await _say(host, [SPEAKER + "本场战果未能记录，请重新进入。"])
			return
		ctx.erase("serial")
		settle(s, ctx, result)
		if result == 2:
			recover_party(s)
		var head := "挑战获胜！" if result == 0 else ("已撤出战斗。" if result == 1 else "挑战失败……队伍状态已恢复。")
		var opts := ["再战一场（%s·第%d档）" % [str(KIND_LABEL[kind]).get_slice("（", 0), tier + 1], "换一档", "离开"]
		var pick := await _ask(host, [head], opts, 2)
		if pick == 0:
			continue
		if pick == 1:
			var t := await _pick_tier(host, kind)
			if t < 0:
				return
			tier = t
			continue
		return


## 战后预约的公共事件（BattleScene 胜／逃预约的 1308「战斗结束变量清除」）：大厅入口的事件还占着地图（busy），
## XMapScene.run_reserved_common_event 要等它跑完才消费；原地连打时单槽会被下一场覆盖，所以每场打完就地跑掉。
## 跑法同藏宝图批量（XTreasureBatch.run_one）：先清槽再执行，期间又预约的接着跑（上限 8 个）。测试替身可给 run_reserved_inline(s)
## 先确认同档再清：地图解释器的 state() 读当前档，换档后清旧档预约会把 1308 跑进新档（R2）；不同档一律不动，每跑一个前再确认
static func _drain_reserved(host, s) -> void:
	if s == null or s != XState.current or s.peek_common_event() <= 0:
		return
	if host != null and host.has_method("run_reserved_inline"):
		await host.run_reserved_inline(s)
		return
	if not host is XMapScene:
		return
	var n := 0
	while s == XState.current and s.peek_common_event() > 0 and n < 8:
		var id: int = s.peek_common_event()
		s.clear_common_event()
		n += 1
		var ce := XDB.rec("CommonEvents", id)
		if ce.is_empty():
			continue
		XItemBagReturn.event_started(s, id)
		var interp := MVInterpreter.new(host, int(host.map_id), 0, ce.list)
		interp.common_id = id
		await interp.run()


## 输了回满（照冠军之路：原地再战不用回大厅）
static func recover_party(s) -> void:
	for a in s.members():
		a.recover_all()
