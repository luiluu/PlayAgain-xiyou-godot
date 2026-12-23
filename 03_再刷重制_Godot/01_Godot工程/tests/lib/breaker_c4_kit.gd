extends RefCounted
## T835 破印兵器掉落测试共用：方案 4.1 的数（照抄方案原文，不读游戏数据表）、四个入口的真战斗、独立算的期望场数。只给测试 preload。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const DIFF_NAMES := {"xunchang": "寻常", "jianxian": "艰险", "jiusi": "九死", "lianyu": "炼狱", "zhengdao": "证道"}
const ENTRIES := ["f31", "trial_boss", "abyss_elite", "trial_elite"]
const ENTRY_NAMES := {"f31": "31层强敌／牢妲30层", "trial_boss": "22～27层试锋首领", "abyss_elite": "28～30层深渊精英", "trial_elite": "22～27层试锋精英"}
const RATE := {"f31": [0.30, 0.33, 0.34, 0.35, 0.36], "trial_boss": [0.25, 0.275, 0.285, 0.295, 0.305],
	"abyss_elite": [0.22, 0.242, 0.25, 0.26, 0.27], "trial_elite": [0.18, 0.198, 0.205, 0.215, 0.225]}
const CAP := {"f31": [0.58, 0.63, 0.66, 0.68, 0.70], "trial_boss": [0.48, 0.53, 0.55, 0.58, 0.60],
	"abyss_elite": [0.43, 0.48, 0.50, 0.52, 0.55], "trial_elite": [0.35, 0.39, 0.41, 0.43, 0.45]}
const OLD_RATE := {"f31": 0.30, "trial_boss": 0.25, "abyss_elite": 0.22, "trial_elite": 0.18, "guardian": 0.35}
const OLD_DIFF := [1.0, 1.1, 1.3, 1.5, 1.8]


static func set_bonus(b: float) -> void:
	XTianqiDrop.table().bonus["tiers"] = [[1000, b]]


static func state(diff: String, b := 0.0) -> XState:
	var s := Kit.new_game(diff)
	s.battle_members()[0].learn_skill(509)
	set_bonus(b)
	return s


static func party(b: float) -> float:
	return 1.0 + minf(95.0, b * 155.0 / (b + 155.0)) / 100.0


static func plan_rate(entry: String, di: int, b: float) -> float:
	return minf(float(CAP[entry][di]), float(RATE[entry][di]) * party(b))


static func layer_map(floor_no: int) -> int:
	for m in XAbyssMerchant.LAYERS:
		if str(XAbyssMerchant.LAYERS[m]) == str(floor_no):
			return int(m)
	return 0


static func logic(s: XState, map_id: int, troop: int, inside := 0) -> XBattleLogic:
	s.map_id = map_id
	s.set_variable(XDungeon.VAR_INSIDE, inside)
	var lg := XBattleLogic.new()
	lg.setup(troop, s)
	return lg


## 某个可反复入口的一场真战斗
static func entry_logic(s: XState, entry: String) -> XBattleLogic:
	match entry:
		"f31":
			return logic(s, 148, 125)
		"abyss_elite":
			return logic(s, layer_map(28), 2)
		"trial_elite":
			return logic(s, layer_map(24), 2)
	for troop in range(3, 400):  # 试锋首领：第一个有首领怪的敌群，放在 24 层副本里
		if XZhenqi.GUARDIANS.has(troop) or XZhenqi.STAND_IN_GUARDIANS.has(troop) or not XDB.table("Troops")[troop] is Dictionary or XDB.table("Troops")[troop].members.is_empty():
			continue
		var lg := logic(s, layer_map(24), troop, 1)
		if lg.enemies.any(func(e): return not e.hidden and (XZhenqi.is_boss_enemy(e) or XBossStatus.is_boss(e))):
			return lg
	return null


## 递增概率＋第 pity 次必出时平均几场一把（独立写的算式，不调游戏函数）
static func expected(p: float, pity := 20) -> float:
	var lo := 0.0
	var hi := p
	for i in 60:
		var c := (lo + hi) / 2.0
		if 1.0 / _mean(c, 100000) > p:
			hi = c
		else:
			lo = c
	return _mean(lo, pity)


static func _mean(c: float, pity: int) -> float:
	var left := 1.0
	var out := 0.0
	var n := 0
	while left > 1e-12:
		n += 1
		var hit := 1.0 if n >= pity else minf(1.0, c * n)
		out += n * left * hit
		left *= 1.0 - hit
	return out
