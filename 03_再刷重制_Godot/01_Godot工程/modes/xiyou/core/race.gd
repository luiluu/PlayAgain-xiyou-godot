class_name XRace
extends RefCounted
## 种族祝福（installNativeRaceRuntime）的菜单侧数据与操作；选单页在 ui/race_menu.gd，参照 race_menu_probe.cjs（测试 tests/xiyou_race_menu）。
## 存档 XState.race：default 开局默认（$gameSystem._codexRaceDefault，-1＝未选）、guideChosen（_codexRaceGuideChosen）、
## actors 每名角色 {race, rank, free, blood, legacy}（Game_Actor._codexRace；race -1＝未选，rank 1～7，free 下次换族免费，
## blood 魔族血契开关，legacy 旧技能推出的 [{race, rank}]）。种族技能 CodexRaces.skills[race][rank-1] 写在角色技能里（sync）。
## 原版角色建出、入队、学会种族技能时就补上数据（migrateActor）；这里在 XState.actor 建出角色时补（on_actor_created），读到旧档里没有的也补。
## 战斗与能力值效果（七族增伤、猎物、血契扣血、回响、反攻、能力值倍率、鬼族耗蓝）在 race_battle.gd（XRaceBattle）。

const SWITCHES := [285, 282, 283, 284, 286, 287, 281]   # 神妖人魔鬼灵蛮 → 开关
const RANKS := ["Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ", "Ⅴ", "Ⅵ", "Ⅶ"]
## T677（3D，预算稿 v0.16 九.6＋D290；养成方案 v0.3 第七节）：天启篇七阶强度（全整数百分数）
const TIANQI_RATES_PCT := [3, 5, 6, 8, 10, 12, 15]
## 魔族独立乘区拆两段（常驻物理＋血契同乘区相加，合等于 TIANQI_RATES_PCT，单次严格 ≤+15%，不连乘）
const TIANQI_DEMON_BASE_PCT := [2, 3, 4, 5, 7, 8, 10]
const TIANQI_DEMON_BLOOD_PCT := [1, 2, 2, 3, 3, 4, 5]
## 人族九九六概率与毒鸡汤比例（P3-1：全整数百分数，满 7 阶各 7%，连乘期望 1.07×1.07＝1.1449 ≤ +15%）
const TIANQI_HUMAN_PCT := [1, 2, 3, 4, 5, 6, 7]


static func config() -> Dictionary:
	var c = XDB.table("CodexRaces")
	return c if c is Dictionary else {}


## 按指定存档阶位叠算天启篇 3B 髓火加成（满 7 阶封顶 7 阶；西游档或回退关着恒返回夹紧后的原阶位；髓火查询沿用显式存档 s）
static func effective_rank_for(a, rank: int, s: XState = null) -> int:
	var st := s if s != null else XState.current
	var max_r := maxi(1, (config().get("rates", []) as Array).size())
	var rk := clampi(rank, 1, max_r)
	if not a is XActor or st == null or config().is_empty():
		return rk
	if not XRaceBattle.tianqi_3d_on(st):
		return rk
	var bonus := XTianqiBrandRealm.race_rank_bonus(a, st)
	return clampi(rk + bonus, 1, max_r)


## T677（3D）有效阶位统一入口（T716 已接 T676 3B 髓火「种族祝福按高一阶算」）：
## 满 7 阶再叠髓火封顶 7 阶，不扩第 8 阶；西游档或回退关着恒返回原始阶位；髓火查询沿用显式传入的存档 s。
static func effective_rank(a, s: XState = null) -> int:
	if not a is XActor:
		return 0
	var st := s if s != null else XState.current
	if st == null or config().is_empty():
		return 0
	var all = st.race.get("actors", {})
	var d = all.get(str(a.actor_id), {}) if all is Dictionary else {}
	if not (d is Dictionary) or d.is_empty() or int(d.get("race", -1)) < 0:
		return 0
	return effective_rank_for(a, int(d.get("rank", 1)), st)


## 按阶位取天启篇 3D 强度（1～7 阶 → 0.03～0.15）
static func tianqi_rate_for_rank(rank: int) -> float:
	var idx := clampi(rank - 1, 0, TIANQI_RATES_PCT.size() - 1)
	return float(TIANQI_RATES_PCT[idx]) / 100.0


static func tianqi_demon_base_for_rank(rank: int) -> float:
	var idx := clampi(rank - 1, 0, TIANQI_DEMON_BASE_PCT.size() - 1)
	return float(TIANQI_DEMON_BASE_PCT[idx]) / 100.0


static func tianqi_demon_blood_for_rank(rank: int) -> float:
	var idx := clampi(rank - 1, 0, TIANQI_DEMON_BLOOD_PCT.size() - 1)
	return float(TIANQI_DEMON_BLOOD_PCT[idx]) / 100.0


## 天启篇 3D 人族九九六概率／毒鸡汤比例（1～7 阶全整数 1%～7%，满阶 1.07×1.07 ≤ 1.15）
static func tianqi_human_rate_for_rank(rank: int) -> float:
	var idx := clampi(rank - 1, 0, TIANQI_HUMAN_PCT.size() - 1)
	return float(TIANQI_HUMAN_PCT[idx]) / 100.0


## 原始阶位强度（西游档，以及天启篇不缩的旁项：蛮族生命、鬼族最大魔法／消耗、灵族武器本体、蛮族首击上限）
static func raw_rate_for_rank(rank: int) -> float:
	var rates: Array = config().get("rates", [])
	if rates.is_empty():
		return 0.0
	return float(rates[clampi(rank - 1, 0, rates.size() - 1)])


## 蛮族首击上限比例（原版 0.75 − 2×raw，含原版 0.45→0.50 特判；1～7 阶 65/63/55/51/50/39/35%，天启篇保持原版不缩）
static func barb_cap_rate_for_rank(rank: int) -> float:
	var cap_rate := 0.75 - 2.0 * raw_rate_for_rank(rank)
	if absf(cap_rate - 0.45) < 1e-9:
		cap_rate = 0.5
	return cap_rate


static func state(s: XState) -> Dictionary:
	if not s.race.has("actors"):
		s.race["actors"] = {}
	if not s.race.has("default"):
		s.race["default"] = -1
	return s.race


static func default_race(s: XState) -> int:
	return int(state(s).default)


static func race_name(r: int) -> String:
	return str(config().names[r])


## skillInfo：种族技能 → {race, rank}；不是种族技能返回空
static func skill_info(id: int) -> Dictionary:
	var skills: Array = config().get("skills", [])
	for r in skills.size():
		for n in skills[r].size():
			if int(skills[r][n]) == id:
				return {"race": r, "rank": n + 1}
	return {}


static func race_skill(r: int, rank: int) -> int:
	return int(config().skills[r][rank - 1])


## data：角色的种族数据（没有就按 migrateActor 补上）
static func data(s: XState, a: XActor) -> Dictionary:
	var all: Dictionary = state(s).actors
	var key := str(a.actor_id)
	if not all.has(key):
		_migrate_actor(s, a)
	return all[key]


## Game_Actor.setup 包装（migrateActor）：角色一建出就补种族数据（种族数据表在才做）
static func on_actor_created(s: XState, a: XActor) -> void:
	if XTianqiPlaceholders.absent(a.actor_id, s):
		return  # 核查 P1-1（R2）：隐藏占位角色不建种族记录
	if not config().is_empty() and not state(s).actors.has(str(a.actor_id)):
		_migrate_actor(s, a)


static func rate(s: XState, a: XActor) -> float:
	var d := data(s, a)
	if int(d.race) < 0:
		return 0.0
	var r := effective_rank(a, s)
	if r <= 0:
		return 0.0
	return tianqi_rate_for_rank(r) if XRaceBattle.tianqi_3d_on(s) else raw_rate_for_rank(r)


## migrateActor：按已学会的种族技能推出种族（只有一族就是它，多族记 -1 待选），阶位取最高；都没有就用开局默认
static func _migrate_actor(s: XState, a: XActor) -> void:
	var old := []
	for id in a.skill_ids:
		var info := skill_info(id)
		if not info.is_empty():
			old.append(info)
	var rank := 1
	var types := []
	for x in old:
		rank = maxi(rank, int(x.rank))
		if not types.has(int(x.race)):
			types.append(int(x.race))
	var r: int = types[0] if types.size() == 1 else (-1 if types.size() > 1 else default_race(s))
	state(s).actors[str(a.actor_id)] = {"race": r, "rank": rank, "free": true, "blood": false, "legacy": old}
	sync(s, a)


## sync：去掉角色身上所有种族技能，再按当前种族与阶位加一个
static func sync(s: XState, a: XActor) -> void:
	var d: Dictionary = state(s).actors[str(a.actor_id)]
	var kept: Array[int] = []
	for id in a.skill_ids:
		if skill_info(id).is_empty():
			kept.append(id)
	if int(d.race) >= 0:
		kept.append(race_skill(int(d.race), int(d.rank)))
	kept.sort()
	a.skill_ids = kept
	a.refresh_passive()


## Game_Actor.learnSkill 包装：学会种族技能不走原 learnSkill——没数据就按该技能建（换族免费），同族阶位取较大，
## 别族不变；再 sync（角色身上只留当前种族该阶的一个）。返回 true＝已接管。原版入口：兑换大厅「修复种族技能」等事件 318。
static func learn(s: XState, a: XActor, id: int) -> bool:
	if s == null or config().is_empty():
		return false
	var info := skill_info(id)
	if info.is_empty():
		return false
	var all: Dictionary = state(s).actors
	var key := str(a.actor_id)
	if not all.has(key):
		all[key] = {"race": int(info.race), "rank": int(info.rank), "free": true, "blood": false, "legacy": []}
	elif int(all[key].race) == int(info.race):
		all[key].rank = maxi(int(all[key].rank), int(info.rank))
	sync(s, a)
	return true


## 战斗指令「血契」：data(a).blood 取反（原版 raceBlood 处理器，指令窗随后 setup 重画）
static func toggle_blood(s: XState, a: XActor) -> void:
	var d := data(s, a)
	d.blood = not bool(d.blood)


## R.migrate：开关 281～287 恰好开了一个时把它当开局默认，再给全队补数据
static func migrate(s: XState) -> void:
	if default_race(s) < 0:
		var chosen := []
		for i in SWITCHES.size():
			if s.switch(SWITCHES[i]):
				chosen.append(i)
		if chosen.size() == 1:
			state(s).default = chosen[0]
	for a in s.members():
		data(s, a)


static func label(s: XState, a: XActor) -> String:
	var d := data(s, a)
	if int(d.race) < 0:
		return "待选择种族祝福"
	return race_name(int(d.race)) + "族祝福·" + RANKS[int(d.rank) - 1] + "阶"


static func _fmt_pct(pct: float) -> String:
	var t := roundi(pct * 10.0)
	if t % 10 == 0:
		return "%d%%" % (t / 10)
	return "%.1f%%" % (float(t) / 10.0)


## 天启篇 3D 菜单文案（玩家可见文字，待换家文字审；西游档不走这里）
static func tianqi_effects(r: int, rank: int) -> Array:
	var idx := clampi(rank - 1, 0, TIANQI_RATES_PCT.size() - 1)
	var q_pct := float(TIANQI_RATES_PCT[idx])
	var raw_pct := raw_rate_for_rank(rank) * 100.0
	match r:
		0:  # 神
			return [
				"法术伤害、治疗量+%s" % _fmt_pct(q_pct),
				"每回合首次有效法术攻击忽略%s剩余魔防" % _fmt_pct(q_pct / 2.0),
			]
		1:  # 妖
			return [
				"攻击猎物时忽略%s剩余双防" % _fmt_pct(q_pct),
				"对猎物伤害+%s，猎物生命不高于30%%时提高至+%s" % [_fmt_pct(q_pct / 2.0), _fmt_pct(q_pct)],
				"单体沿用目标，群攻只强化一名猎物",
			]
		2:  # 人
			var h_pct := float(TIANQI_HUMAN_PCT[idx])
			var line2 := ("每回合%s概率增加一次完整行动（计入回合额外行动上限）" % _fmt_pct(h_pct)) if XRaceBattle.TIANQI_HUMAN_996 else ("主动伤害+%s" % _fmt_pct(h_pct))
			return [
				"八项基础属性+3%",
				line2,
				"本人有效主动伤害的%s于回合末结算为毒鸡汤" % _fmt_pct(h_pct),
			]
		3:  # 魔
			var db := float(TIANQI_DEMON_BASE_PCT[idx])
			var dbl := float(TIANQI_DEMON_BLOOD_PCT[idx])
			return [
				"物理伤害+%s，暴击伤害+%s" % [_fmt_pct(db), _fmt_pct(q_pct / 2.0)],
				"血契：每回合首次物理技能支付3%%最大生命，物理伤害再+%s（合计+%s）" % [_fmt_pct(dbl), _fmt_pct(db + dbl)],
				"默认关闭，手动生命至少30%，挂机至少50%时发动",
			]
		4:  # 鬼
			return [
				"最大魔法值+%s，普通MP、TP消耗-%s" % [_fmt_pct(raw_pct), _fmt_pct(raw_pct / 2.0)],
				"连续两回合使用同一伤害或治疗技能，产生%s残响（每回合一次）" % _fmt_pct(q_pct),
				"不复制控制、复活或其他技能效果",
			]
		5:  # 灵
			return [
				"武器本体正向属性+%s（宝珠、套装不算武器本体）" % _fmt_pct(raw_pct / 2.0),
				"普攻及匹配武器技能伤害+%s，双持技能增伤只算一次" % _fmt_pct(q_pct),
			]
		6:  # 蛮
			return [
				"最大生命+%s" % _fmt_pct(raw_pct),
				"每回合首个伤血敌方技能，整招生命损失不超过最大生命的%s" % _fmt_pct(barb_cap_rate_for_rank(rank) * 100.0),
				"单招实际损血、耗盾合计达到最大生命10%%，下次反攻该攻击者伤害+%s（每回合最多一次）" % _fmt_pct(q_pct),
			]
	return []


## R.effects：该族该阶种族技能的说明按「；」拆开；天启篇 3D 开着时返回天启篇说明
static func effects(r: int, rank: int, s: XState = null) -> Array:
	if XRaceBattle.tianqi_3d_on(s):
		var tq := tianqi_effects(r, rank)
		if not tq.is_empty():
			return tq
	var sk := XDB.rec("Skills", race_skill(r, rank))
	return Array(str(sk.get("description", "")).split("；")) if not sk.is_empty() else []


## R.setDefault：记开局默认，没选种族也没有旧技能的角色改成这一族，开关只开对应的一个
static func set_default(s: XState, r: int, in_menu := false) -> bool:
	if r < 0 or r > 6:
		return false
	state(s).default = r
	for a in s.members():
		var d := data(s, a)
		if int(d.race) < 0 and (d.legacy as Array).is_empty():
			d.race = r
			sync(s, a)
	for key in state(s).actors.keys():
		if XDB.rec("Actors", int(key)).is_empty() or XTianqiPlaceholders.absent(int(key), s):
			continue  # 核查 P1-1（R2）：无效／隐藏占位号不经 s.actor 建空对象
		var d: Dictionary = state(s).actors[key]
		if int(d.race) < 0 and (d.legacy as Array).is_empty():
			d.race = r
			sync(s, s.actor(int(key)))
	for i in SWITCHES.size():
		s.set_switch(SWITCHES[i], i == r)
	state(s).guideChosen = true
	XToast.show_text("开局默认祝福：" + race_name(r) + "族", in_menu, "race")
	return true


## R.relocateGuide 的「已选过」：选过族、有开局默认、向导自开关 A，或七族开关任一开着
static func guide_chosen(s: XState) -> bool:
	return bool(state(s).get("guideChosen", false)) or default_race(s) >= 0 or s.self_switch(4, 22, "A") \
		or SWITCHES.any(func(id): return s.switch(id))


static func _member(s: XState, a: XActor) -> bool:
	return a != null and s.party.has(a.actor_id)


## 换族、进阶后按原比例恢复生命与法力（能力值变了，比例不变；生命为 0 的仍为 0）
static func _keep_ratio(s: XState, a: XActor, fn: Callable) -> void:
	var ratio := a.hp / a.mhp if a.mhp > 0 else 0.0
	var mp_ratio := a.mp / a.mmp if a.mmp > 0 else 0.0
	fn.call()
	a.hp = maxf(1.0, floorf(a.mhp * ratio)) if ratio > 0 else 0.0
	a.mp = floorf(a.mmp * mp_ratio)


## R.change：换族（每名角色第一次免费，之后消耗忘情水），血契关掉，旧技能记录清空
static func change(s: XState, a: XActor, r: int) -> Dictionary:
	if not _member(s, a) or r < 0 or r > 6:
		return {"ok": false, "reason": "只能在战斗外调整队伍角色"}
	var d := data(s, a)
	if int(d.race) == r:
		return {"ok": false, "reason": "已经是这个种族"}
	var water := int(config().water)
	if not bool(d.free) and s.item_count(water) < 1:
		return {"ok": false, "reason": "需要一份忘情水"}
	_keep_ratio(s, a, func():
		if not bool(d.free):
			s.gain_item(water, -1)
		d.free = false
		d.race = r
		d.blood = false
		d.legacy = []
		sync(s, a))
	state(s).guideChosen = true
	return {"ok": true}


## R.upgrade：消耗该阶进阶石（七族通用）升一阶
static func upgrade(s: XState, a: XActor, rank: int) -> Dictionary:
	if not _member(s, a) or rank < 2 or rank > 7:
		return {"ok": false, "reason": "只能在战斗外进阶"}
	var d := data(s, a)
	var stone := int(config().stones[rank - 2])
	if int(d.race) < 0:
		return {"ok": false, "reason": "请先选择一种祝福"}
	if int(d.rank) != rank - 1:
		return {"ok": false, "reason": "需要先拥有第%d阶祝福" % (rank - 1)}
	if s.item_count(stone) < 1:
		return {"ok": false, "reason": "缺少" + str(XDB.rec("Items", stone).get("name", ""))}
	_keep_ratio(s, a, func():
		s.gain_item(stone, -1)
		d.rank = rank
		sync(s, a))
	return {"ok": true}


## R.claimInbox：种族补给暂存箱（背包满时没拿到的进阶石）能放多少放多少
static func claim_inbox(s: XState) -> void:
	var inbox = s.race_supply.get("inbox", null)
	if not (inbox is Dictionary):
		return
	for k in inbox.keys():
		var id := int(k)
		var n := mini(int(inbox[k]), maxi(0, 9999 - s.item_count(id)))
		if n > 0:
			s.gain_item(id, n)
			inbox[k] = int(inbox[k]) - n
		if int(inbox[k]) <= 0:
			inbox.erase(k)
