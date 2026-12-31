class_name XTianqiHorsemen
extends RefCounted
## 【cc·天启篇·未经审查】天启四骑士 36 层本体战（四骑士 Boss 数值稿 v0.4、四线剧情与关卡设计稿 v0.4 第 5 节）。
## 战争＝莉co、死亡＝勇者、瘟疫＝混子、饥荒＝小镇做题家。数值表在 tianqi_data/horsemen.json（只读）。
##
## 只对天启篇存档生效（XTianqiCombat.on：XTianqi.active 且五档数值开着），发行构建里还要 XTianqi.RELEASE_OPEN；
## 开关 ENABLED＝false 时 prepare 不收，战斗里各处挂钩一概不动（和没有这个模块一样）。原版档、别的敌人一概不受影响。
##
## 怎么开一场：XTianqiHorsemen.prepare("war") 之后照常开战（敌群随便给，setup 时整组换成骑士＋援军／小怪的位子）。
## 36 层的地图事件还没做（四线内容），先由测试和以后的地图事件调。
##
## 战斗侧（BattleLogic 的挂钩，都先看 active(logic)）：
## - 敌人：骑士借 shell_enemy 的外观，名字、能力值、行动都由本表给（XEnemy.horseman）；不是神话、不吃霸体（Kyo 11-11 09:41）、
##   免疫停手的控制（混乱、眩晕、睡眠等）和即死；没有经验、金钱、掉落。援军、小怪也一样借外观、不掉东西。
## - 生命：艰险为基准 × 骑士单用的血量倍率 hp_rate（0.7／1.0／1.5／3.0／5.0），hp_override 直接给某档（混子证道 288 万）；
##   攻击、魔攻 × balance_table 的敌人攻击；防御、魔防、敏捷（按我方上场平均敏捷的几倍）、系数、冷却、计量、终焉五档一样。
## - 出手：骑士每回合 actions 次（战争另加再动），每次由本模块按阶段和计量选招（decide），结算由 perform 直接扣血
##  （一段＝攻击×系数，减伤、反射、反击、状态脚本同普通首领，过护盾；T1031）。
## - 我方：疫病、病弱、识破、破产、碎甲降最大生命在 actor_param 里乘；绝粮挡住 MP、TP 的恢复；死期死去的人本场不能复活。
##
## 打法（prepare 的第三个参数，cc/pro-tianqi-war 加）：body 本体；survival 开场生存战（战争线：骑士生命锁住、援军第 1／3／5 回合、
## 火花满 10 敌方全体再动、撑过 6 回合退场算赢；饥荒线（cc 饥荒线车道）：开场即绝粮，3 只饿出来的小怪借伐木哥布林 514，骑士吃它们来打你，
## 资历照涨、没有突破；死亡线（cc 死亡线车道）：没有阶段，宝石、神圣剑照原稿出，每 3 回合挂一次死期，有人逃跑就变骑士队长）；
## shadow 35 层影子（战争线：每回合一招焰浪轰击／噼啪三响，带兵临；饥荒线：每回合一招题海战术，带绝粮，没有小怪；
## 死亡线：奇数回合弱化的神圣剑（固定 6 段）、偶数回合给一人挂死期，带终焉：死去的人本场不能复活）。
##
## 瘟疫本体战的混子小弟 A／B／C（天启篇_混子小弟ABC设计 v0.2，Kyo 11-15 D10～D13；cc/hunzi-minions）：A·板砖单体物理打不服最多的人、
## B·喷嚏全体魔法、C·喇叭起哄两人各 +1 不服且在场时嘲讽削伤 −33%；站在混子身后，嘲讽在时打不到；倒下空 2 回合再重混。
##
## 还没做（交付单「未做」）：画面上的计量条和死期、不服标记（现在只在战斗日志里报）；（瘟疫的生存战和影子已由 cc 瘟疫线车道做了）
## 绝粮的「消耗再提高一档」和口粮；骑士队长让免即死、不屈失效；疫病让减益清不掉；识破的爆闪几率。

const PATH := "res://modes/xiyou/tianqi_data/horsemen.json"
const LINES := ["death", "war", "famine", "plague"]
const META := "xhorseman"

## 开关：false＝四骑士战一概不开（prepare 不收、挂钩不动）
static var ENABLED := true
## O-438：评审 v0.1 第 1 条，破产一剑是法术、打的是法防，破产标记原来只降物防，对这一击不起作用；true＝破产同时降法防。false＝照旧只降物防
static var BANKRUPT_MDF := true
## O-439：评审 v0.1 第 2 条，战斗中敌人能力值有 krz 缓存，add_param 后同一行动读到的还是旧值（宝石加攻后的追加普攻、骑士队长、百亿仙剑）；
## true＝天启篇骑士加属性后当场刷新缓存格。false＝照旧等回合边界
static var FRESH_PARAM := true
## 证道骑士规则表（horsemen.json 的 zhengdao 节，全弱者证道资格 v0.4.4 第一节第 3 条；cc/zhengdao-rules-fill）。只在证道 36 层本体战生效。
## 各开关 false＝回到没有这一条的样子（数都是占位，T014 虚拟玩家标）。
## 莉co、混子狂暴（D58、D74）
static var ZD_ENRAGE := true
## 做题家狂暴（D81，与混子同一套）
static var ZD_FAMINE_ENRAGE := true
## 勇者每回合末回一截最大生命（D82「按比例起作用的机制」）
static var ZD_DEATH_REGEN := true
## 莉co每回合末回一截最大生命（D58）
static var ZD_WAR_REGEN := true
## 勇者甲：死期从出战栏最后一格往前点、到某回合起每回合点一人（D32、D54）
static var ZD_DOOM := true
## O-576（T180，发作真换人 v0.2 第三节第 5 条、D201 第 2 件）：死期挂在人身上，不挂在格子上。true＝「到点就死」认这 5 个人
## （上场 4 格＋助力位，doom_people）：四骑士回合末死期扫被挂的所有人（换到助力位照样到点死、日志照报）、35 层影子「不能复活」、
## 死亡线异化收尸人扫新倒下的人与「不能复活」、允许失败战打输复活（lose_revive）。false＝回到只认场上 4 格／出战成员
static var DOOM_FOLLOW := true
## T692（Kyo 12-04 事项 98 抗性线选丙）：骑士／影子／援军／小怪的招式按 horsemen.json 带元素，
## _strike 接 element_rate 与随机词条元素抗性，并按 elem_calib_pct 整数百分比重标 35／36 层承伤。
## false＝回到改前（无属性、不乘元素抗性与重标系数）
static var SKILL_ELEMENTS := true

static var _data: Dictionary = {}
## 下一场开战要换成哪位骑士（prepare 设、setup 取走）
static var _pending := ""
## 下一场的打法（prepare 设、setup 取走）：body 36 层本体；survival 开场「天外裂」生存战；shadow 35 层影子。
## 生存战、影子现在只做了战争线（四线剧情与关卡设计稿 v0.4 第 5.7 节；cc/pro-tianqi-war），别的线 prepare 不收
const MODES := ["body", "survival", "shadow"]
const MODE_LINES := {"survival": ["war", "famine", "plague", "death"], "shadow": ["war", "famine", "plague", "death"]}
static var _pending_mode := "body"
## 正在打的骑士战（BattleLogic）；挂钩先看它，没有就原样返回
static var _logic_ref: WeakRef = null
## 最近一场 36 层骑士本体战是否达成无伤胜利（T845，供测试与结算读取）
static var _last_body_no_damage := false


static func last_body_no_damage() -> bool:
	return _last_body_no_damage


# ---- 数据 ----

static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):  # 发行包里没有（没发行的内容，见 发行内容审计.py）
			return {}
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			push_error("XTianqiHorsemen: 读不到 " + PATH)
			return {}
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("XTianqiHorsemen: JSON 解析失败 " + PATH)
	return _data


static func reload_table() -> void:
	_data = {}


static func knight(line: String) -> Dictionary:
	var k = data().get("knights", {}).get(line)
	return k if k is Dictionary else {}


## 本档骑士血量倍率
static func hp_rate(key: String) -> float:
	return float(data().get("hp_rate", {}).get(key, 0.0))


## 某档骑士本体的能力值：{hp, atk, mat, def, mdf, agi_rate, actions}。hp 按骑士血量倍率（或直接给的那档），攻击、魔攻按共用的敌人攻击倍率。
static func stats(line: String, key: String) -> Dictionary:
	var k := knight(line)
	var row := XTianqiBalance.difficulty(key)
	if k.is_empty() or row.is_empty():
		return {}
	var over: Dictionary = k.get("hp_override", {})
	var hp := float(over[key]) if over.has(key) else roundf(float(k.hp) * hp_rate(key))
	var u := XTianqiBase.boss_hp_unit(bool(k.get("crit_immune", false)))  # 期四首领生命临时折算 U（总开关关着 100，整数百分比，D137／D222；M5 删）
	hp = XTianqiBase.apply_hp_unit(hp, u)
	var atk_rate := float(row.enemy_atk)
	var fw := XTianqiOpeningFold.folded_warehouse_rate()
	return {"hp": hp, "atk": roundf(float(k.get("atk", 0)) * atk_rate) * fw, "mat": roundf(float(k.get("mat", 0)) * atk_rate) * fw,
		"def": float(k.get("def", 0)) * fw, "mdf": float(k.get("mdf", 0)) * fw, "agi_rate": float(k.get("agi_rate", 1.0)),
		"actions": int(k.get("actions", 2)), "name": str(k.get("name", ""))}


## 35 层影子：生命按 35 层守层首领 × 本档敌人血量，攻击是本体（本档）的几成
static func shadow_stats(line: String, key: String) -> Dictionary:
	var body := stats(line, key)
	if body.is_empty():
		return {}
	var sh: Dictionary = data().get("shadow", {})
	var r := float(sh.get("atk_rate", {}).get(line, 1.0))
	var out := body.duplicate()
	out.hp = roundf(float(sh.get("hp", 0)) * float(XTianqiBalance.difficulty(key).enemy_hp))
	var u := XTianqiBase.boss_hp_unit(bool(knight(line).get("crit_immune", false)))  # 期四 U（整数百分比，关着 100）
	out.hp = XTianqiBase.apply_hp_unit(float(out.hp), u)
	out.atk = roundf(float(body.atk) * r)
	out.mat = roundf(float(body.mat) * r)
	out.actions = 1
	return out


## 开场生存战：攻击是本体（本档）的 1 成，生命锁住
static func survival_stats(line: String, key: String) -> Dictionary:
	var body := stats(line, key)
	if body.is_empty():
		return {}
	var r := float(data().get("survival", {}).get("atk_rate", 0.1))
	var out := body.duplicate()
	out.atk = roundf(float(body.atk) * r)
	out.mat = roundf(float(body.mat) * r)
	return out


# ---- 证道骑士规则（zhengdao 节） ----

static func zd_table() -> Dictionary:
	var z = data().get("zhengdao")
	return z if z is Dictionary else {}


## 这场骑士战吃的证道规则（本线那一行）；不是证道本体战返回 {}
static func zd_rule(f: Dictionary) -> Dictionary:
	if f.is_empty() or str(f.get("mode", "")) != "body":
		return {}
	var z := zd_table()
	if z.is_empty() or str(f.get("key", "")) != str(z.get("key", "zhengdao")):
		return {}
	var r = z.get(str(f.get("line", "")))
	return r if r is Dictionary else {}


## 本场从第几回合起狂暴（0＝不狂暴：不是证道本体战、这位骑士没有狂暴，或开关关了）
static func enrage_turn(f: Dictionary) -> int:
	var r := zd_rule(f)
	if not r.has("enrage"):
		return 0
	var on := ZD_FAMINE_ENRAGE if str(f.line) == "famine" else ZD_ENRAGE
	return int(r.enrage) if on else 0


## 骑士本体本回合的狂暴倍率：没到狂暴回合 1；第 R 回合起 2＋enrage_step×(回合−R)
static func enrage_mult(logic) -> float:
	if not active(logic):
		return 1.0
	var r := enrage_turn(fight(logic))
	var t := int(logic.turn)
	if r <= 0 or t < r:
		return 1.0
	return 2.0 + float(zd_table().get("enrage_step", 1.0)) * float(t - r)


## 骑士每回合末回几成最大生命（勇者 D82、莉co D58）；0＝不回
static func zd_regen_rate(f: Dictionary) -> float:
	var r := zd_rule(f)
	match str(f.get("line", "")):
		"death":
			return float(r.get("regen", 0.0)) if ZD_DEATH_REGEN else 0.0
		"war":
			return float(r.get("regen", 0.0)) if ZD_WAR_REGEN else 0.0
	return 0.0


## 勇者甲（D32、D54）这一行；开关关了或不是证道本体战返回 {}
static func zd_doom(f: Dictionary) -> Dictionary:
	if not ZD_DOOM or str(f.get("line", "")) != "death":
		return {}
	return zd_rule(f)


static func _zd_regen(logic, f: Dictionary, logs: Array) -> void:
	var rate := zd_regen_rate(f)
	var kn = f.knight
	if rate <= 0.0 or not kn.is_alive() or kn.hp >= kn.mhp:
		return
	var heal := XTianqiCombat.heal_amount(kn, floorf(float(kn.mhp) * rate), "regen_end", logic.state)  # T963：证道骑士回合末回复吃受疗
	if heal <= 0.0:
		return
	var before: float = kn.hp
	kn.hp = minf(float(kn.mhp), float(kn.hp) + heal)
	kn.refresh_resources()
	if float(kn.hp) != before:
		logs.append({"type": "regen", "target": kn, "hp": before - float(kn.hp), "views": logic.views([kn])})


# ---- 开关与开战 ----

## 这份存档能打骑士战：开关开着、天启篇存档按五档数值跑、发行构建里天启篇已开放
static func allowed(s: XState = null) -> bool:
	if s == null:
		s = XState.current
	return ENABLED and XTianqiCombat.on(s) and (XTianqi.RELEASE_OPEN or not ReleaseEntry.is_release())


## 下一场战斗换成这位骑士（line：death／war／famine／plague）。不收时返回 false。
static func prepare(line: String, s: XState = null, mode := "body") -> bool:
	if not LINES.has(line) or not allowed(s) or not MODES.has(mode) or (mode != "body" and not MODE_LINES[mode].has(line)):
		_pending = ""
		_pending_mode = "body"
		return false
	_pending = line
	_pending_mode = mode
	XTianqiHorsemenArt.preload_line(line)
	return true


static func pending() -> String:
	return _pending


## 正在打骑士战的 logic（不是就 null）
static func active_logic():
	var l = _logic_ref.get_ref() if _logic_ref != null else null
	return l if l != null and l.has_meta(META) else null


static func fight(logic) -> Dictionary:
	return logic.get_meta(META) if logic != null and logic.has_meta(META) else {}


static func active(logic) -> bool:
	return logic != null and logic.has_meta(META) and ENABLED


## BattleLogic.setup：敌群成员建完后调。有 prepare 过的骑士就把整组换成骑士＋援军／小怪的位子（都先藏着，开战时按规则出场）。
static func setup(logic, s: XState) -> void:
	if logic.has_meta(META):
		logic.remove_meta(META)
	var line := _pending
	var mode := _pending_mode
	_pending = ""
	_pending_mode = "body"
	if line == "" or not allowed(s):
		return
	var key := str(s.flags.tianqi.get("difficulty", ""))
	var st := stats(line, key) if mode == "body" else (survival_stats(line, key) if mode == "survival" else shadow_stats(line, key))
	if st.is_empty():
		return
	var shell: Dictionary = data().get("shell_enemy", {})
	var agi := _avg_agi(logic.actors)
	logic.enemies.clear()
	var kn := XEnemy.new()
	kn.setup_horseman(int(shell.get("knight", 1)), _knight_rec(int(shell.get("knight", 1)), st, agi, line), true)
	var spots: Dictionary = data().get("layout", {}).get(line, {})
	_place(kn, spots.knight)
	logic.enemies.append(kn)
	var slots := 0
	match line:
		"war":
			slots = int(knight(line).reinforce.max_adds)
		"famine":
			slots = 0 if mode == "shadow" else int(knight(line).start_adds)  # 影子没有异化追加（不吃小怪）
		"plague":
			slots = int(knight(line).adds.max) if mode == "body" else 0  # 混子小弟只上本体战；生存战、35 层影子不上（v0.2 第 4.4 节）
	if slots == 0:
		_place(kn, spots.get("solo", spots.knight))  # 场上只有骑士自己
	var adds := []
	var minion_keys := []
	for i in range(slots):
		var e := XEnemy.new()
		var sv: Dictionary = data().get("survival", {})
		var add_shell := int(sv.get("add_enemy_" + line, sv.get("add_enemy", 0))) if mode == "survival" else 0
		var mkey := minion_key_at(i) if line == "plague" else ""
		if add_shell > 0:
			e.setup_horseman(add_shell, _survival_add_rec(add_shell, key, line))
		elif mkey != "":
			e.setup_horseman(minion_shell(mkey), _minion_rec(minion_shell(mkey), mkey, key))
		else:
			e.setup_horseman(int(shell.get("add", 2)), _add_rec(int(shell.get("add", 2)), line, key))
		_place(e, spots.adds[i])
		e.hidden = true
		logic.enemies.append(e)
		adds.append(e)
		minion_keys.append(mkey)
	var f := {"line": line, "mode": mode, "key": key, "knight": kn, "adds": adds, "minion_keys": minion_keys, "base": st, "phase": 1, "marks": {},
		"queue": [], "down": {}, "acted": {}, "survived": false}
	match line:
		"death":
			f.merge({"gems": 0, "unique": 0, "captain": false, "doom_last": 0, "finale": 0, "sword_target": null})
		"war":
			f.merge({"sparks": 0, "layer": 1, "cd": {}, "kindled": false, "fire_up": 0.0, "barrage": false})
		"famine":
			f.merge({"seniority": 0, "broke1": false, "broke2": false})
		"plague":
			# minion_down：小弟（A／B／C）倒下的回合；minion_seen：出过场的
			f.merge({"taunt": true, "shield_acc": 0.0, "shield_open": false, "broken_turn": -1, "plague_down": 0.0, "last_add": 0,
				"minion_down": {}, "minion_seen": {}})
	logic.set_meta(META, f)
	_logic_ref = weakref(logic)
	XTianqiHorsemenArt.preload_line(line)
	XTianqiHorsemenArt.sync_fight(logic)


## 站位（horsemen.json 的 layout，T997）：脚底画面坐标（1280×720）；敌群坐标的 y 比画面少 48（XBattleScene.enemy_src_home 会加回来）
static func _place(e: XEnemy, p: Array) -> void:
	e.set_meta("x", float(p[0]))
	e.set_meta("y", float(p[1]) - floorf((XBattleScene.BOX.y - 624.0) / 2.0))


## 援军、小怪的放大倍数 k 按 layout.add_cap 封顶（h＝原图显示高，不缩小）；别的敌人原样
static func add_factor(logic, e, h: float, k: float) -> float:
	if not is_add(logic, e) or h <= 0.0:
		return k
	return clampf(float(data().layout.add_cap) / h, 1.0, k)


static func _avg_agi(list: Array) -> float:
	var sum := 0.0
	for a in list:
		sum += float(a.agi)
	return sum / maxf(1.0, float(list.size()))


## 骑士的合成记录：借外观（battlerName 等），名字、能力值换掉，行动、备注、掉落、经验金钱清空
static func _knight_rec(shell_id: int, st: Dictionary, agi: float, line := "") -> Dictionary:
	var rec: Dictionary = XDB.rec("Enemies", shell_id).duplicate(true)
	var fw := XTianqiOpeningFold.folded_warehouse_rate()
	rec.name = str(st.name)
	rec.params = [float(st.hp), 1000.0 * fw, float(st.atk), float(st.def), float(st.mat), float(st.mdf), roundf(agi * float(st.agi_rate)) * fw, 100.0 * fw]
	rec.actions = []
	rec.note = "NoElite"
	rec.meta = {}
	rec.traits = []
	rec.dropItems = []
	rec.exp = 0
	rec.gold = 0
	if line != "":
		XTianqiHorsemenArt.dress_knight(rec, line)
	return rec


## 援军、小怪：艰险数值 × 本档敌人血量／攻击（它们是本线普通怪，照共用倍率）
static func _add_rec(shell_id: int, line: String, key: String) -> Dictionary:
	var a: Dictionary = data().get("adds", {})
	var row := XTianqiBalance.difficulty(key)
	var fw := XTianqiOpeningFold.folded_warehouse_rate()
	var rec: Dictionary = XDB.rec("Enemies", shell_id).duplicate(true)
	rec.name = {"war": "兵临的援军", "famine": "饿出来的小怪", "plague": "混出来的小怪"}.get(line, "援军")
	rec.params = [roundf(float(a.hp) * float(row.enemy_hp)), 100.0 * fw, roundf(float(a.atk) * float(row.enemy_atk)) * fw, float(a.def) * fw,
		roundf(float(a.atk) * float(row.enemy_atk)) * fw, float(a.def) * fw, 100.0 * fw, 100.0 * fw]
	rec.actions = []
	rec.note = "NoElite"
	rec.meta = {}
	rec.traits = []
	rec.dropItems = []
	rec.exp = 0
	rec.gold = 0
	XTianqiHorsemenArt.dress_minion(rec, line)
	return rec


## 混子小弟 A／B／C 的表（knights.plague.minions）
static func minions() -> Dictionary:
	var m = knight("plague").get("minions")
	return m if m is Dictionary else {}


## 瘟疫第 i 个小怪位是哪只小弟（照 order：A／B／C）；表里没有就 ""
static func minion_key_at(i: int) -> String:
	var order: Array = minions().get("order", [])
	return str(order[i]) if i >= 0 and i < order.size() else ""


static func minion(mkey: String) -> Dictionary:
	var m = minions().get(mkey)
	return m if m is Dictionary else {}


## 外观底壳：每只小弟的底壳敌人号（实际新美术由 XTianqiHorsemenArt.dress_minion 覆写；关开关时回退底壳）
static func minion_shell(mkey: String) -> int:
	return int(minion(mkey).get("shell", data().get("shell_enemy", {}).get("add", 2)))


## 混子小弟：生命 × 本档敌人血量，攻击、魔攻是共用小怪攻击 × 本档敌人攻击，防御、魔防照表
static func _minion_rec(shell_id: int, mkey: String, key: String) -> Dictionary:
	var rec := _add_rec(shell_id, "plague", key)
	var m := minion(mkey)
	var row := XTianqiBalance.difficulty(key)
	var fw := XTianqiOpeningFold.folded_warehouse_rate()
	rec.name = str(m.get("name", rec.name))
	rec.params[0] = roundf(float(m.get("hp", 0)) * float(row.enemy_hp))
	rec.params[3] = float(m.get("def", rec.params[3])) * fw if m.has("def") else rec.params[3]
	rec.params[5] = float(m.get("mdf", rec.params[5])) * fw if m.has("mdf") else rec.params[5]
	XTianqiHorsemenArt.dress_minion(rec, mkey)
	return rec


## 这只敌人是哪只混子小弟（"A"／"B"／"C"；不是返回 ""）
static func minion_key_of(logic, e) -> String:
	if not active(logic):
		return ""
	var f := fight(logic)
	var i: int = f.adds.find(e)
	var keys: Array = f.get("minion_keys", [])
	return str(keys[i]) if i >= 0 and i < keys.size() else ""


## 生存战的援军：开场在第 5 层左右，借本线开场地图的普通怪（survival.add_enemy，六层火焰哥布林）原数值 × 本档敌人血量／攻击；
## 行动由本模块给（普攻），不掉东西、不给经验
static func _survival_add_rec(shell_id: int, key: String, line := "war") -> Dictionary:
	var row := XTianqiBalance.difficulty(key)
	var fw := XTianqiOpeningFold.folded_warehouse_rate()
	var rec: Dictionary = XDB.rec("Enemies", shell_id).duplicate(true)
	var p: Array = rec.get("params", [1, 1, 1, 1, 1, 1, 1, 1]).duplicate()
	rec.name = {"famine": "饿出来的小怪"}.get(line, "兵临的援军")
	rec.params = [roundf(float(p[0]) * float(row.enemy_hp)), float(p[1]) * fw, roundf(float(p[2]) * float(row.enemy_atk)) * fw, float(p[3]) * fw,
		roundf(float(p[4]) * float(row.enemy_atk)) * fw, float(p[5]) * fw, float(p[6]) * fw, float(p[7]) * fw]
	rec.actions = []
	rec.note = "NoElite"
	rec.meta = {}
	rec.traits = []
	rec.dropItems = []
	rec.exp = 0
	rec.gold = 0
	return rec


static func mode_of(logic) -> String:
	return str(fight(logic).get("mode", "body")) if active(logic) else ""


## 生存战撑过了（第 survive_turns 回合结束时骑士退场，算胜利）
static func survived(logic) -> bool:
	return active(logic) and bool(fight(logic).get("survived", false))


## 开战（BattleLogic.setup 末尾）：本线终焉与开场的援军、小怪
static func start(logic) -> void:
	_last_body_no_damage = false
	if not active(logic):
		return
	var f := fight(logic)
	f["no_damage"] = true
	f["enemy_hit_pending"] = false
	var snap := {}
	for a in doom_people(logic):
		snap[a] = float(a.hp)
		if a.is_dead():
			f["no_damage"] = false
	f["hp_snap"] = snap
	match str(f.line):
		"war":
			_reinforce(logic, f)
		"famine":
			for e in f.adds:
				_summon(logic, f, e)
		"plague":
			var p: Dictionary = knight("plague").plague
			f.plague_down = float(p.down_start)
			for a in logic.actors:
				_mark(f, a).plague = true
			_say(f, "瘟疫笼罩了战场：我方全体染上疫病。")
	_flush_params(logic)


static func end(logic) -> void:
	if logic != null and logic.has_meta(META):
		var f := fight(logic)
		var won_body: bool = str(f.get("mode", "")) == "body" and f.get("knight") != null and (f.knight as XEnemy).is_dead() and not logic.alive(logic.actors).is_empty()
		var no_dmg: bool = won_body and bool(f.get("no_damage", false)) and _actors_unharmed(logic, f)
		_last_body_no_damage = no_dmg
		if no_dmg:
			XTianqiTitles.on_knight_no_damage(logic.state)
		logic.remove_meta(META)
		for a in logic.actors:
			if a is XBattler:
				a.param_mark_dirty()
		f.clear()
	_logic_ref = null


static func _actors_unharmed(logic, f: Dictionary) -> bool:
	var snap: Dictionary = f.get("hp_snap", {})
	for a in doom_people(logic):
		if a.is_dead():
			return false
		if snap.has(a) and float(a.hp) < float(snap[a]):
			return false
	return true


static func _refresh_hp_snap(logic, f: Dictionary, check_enemy_loss: bool) -> void:
	var snap: Dictionary = f.get("hp_snap", {})
	for a in doom_people(logic):
		if a.is_dead():
			f["no_damage"] = false
		elif check_enemy_loss and snap.has(a) and float(a.hp) < float(snap[a]):
			f["no_damage"] = false
		snap[a] = float(a.hp)
	f["hp_snap"] = snap


# ---- 查询 ----

static func is_knight(logic, b) -> bool:
	return active(logic) and b != null and is_same(fight(logic).knight, b)


static func is_add(logic, b) -> bool:
	return active(logic) and b != null and fight(logic).adds.has(b)


static func _mark(f: Dictionary, a) -> Dictionary:
	if not f.marks.has(a):
		f.marks[a] = {}
	for k in f.marks[a]:
		_permit_known(str(k), MARK_PERMIT)
	return f.marks[a]


# ---- 登记表（T858，弱者专属词条批 0B-3）：每个技能、标记能不能被弱者专属动 ----
## 四格：guide 可引导、move 可转移、bear 可代受、purge 可净化。没写的格＝否；影子、小弟和本体同一个键同一个结果。
## 只有「单体、没有预告、没有计时」的普通技放行引导：盾击、拍板砖。打喷嚏（稿里建议放）实际打全体，引导不了，不放；
## 援军普攻、上岸剑法也是单体，先不放（要放只改这里）。标记一条都不放。
## 新加技能或标记要在这里登记，漏了：测试报错（permit_missing），正式环境当「否」。
const SKILL_PERMIT := {
	"finale": [], "holy_sword": [], "doom_cast": [], "red": [], "blue": [], "holy": [], "follow": [],
	"fireworks": [], "bomb": [], "kindle": [], "wave": [], "crackle": [], "add_attack": [],
	"sword_rain": [], "bankrupt": [], "sea": [], "landing": [],
	"defy_cry": [], "bash": ["guide"], "minion_brick": ["guide"], "minion_sneeze": [], "minion_cheer": [],
}
const MARK_PERMIT := {
	"doom": [], "no_revive": [], "burn": [], "defiance": [], "shrapnel": [], "mhp_down": [], "seen": [], "plague": [], "bankrupt": [], "frail": [],
	"poison": [], "defy": [],  # 瘟疫线异化
	"dead": [], "lock": [], "absorbed": [],  # 死亡线异化（doom、no_revive 同名）
	"revived": [], "mmp_down": [],  # 饥荒线异化
	"sparks": [], "cmd_buff": [], "cmd_down": [],  # 战争线异化
}
static var permit_missing := []
static var permit_mute := []  # 测试用：故意造的假键照记漏登记、不打 ERROR（测试工具见 ERROR 就判红）


static func _permit_known(key: String, table: Dictionary) -> bool:
	if table.has(key):
		return true
	if not permit_missing.has(key):
		permit_missing.append(key)
		if not permit_mute.has(key):
			push_error("四骑士登记表漏了「%s」（XTianqiHorsemen.SKILL_PERMIT／MARK_PERMIT）" % key)
	return false


static func permits(key: String, action: String) -> bool:
	if SKILL_PERMIT.has(key):
		return (SKILL_PERMIT[key] as Array).has(action)
	return MARK_PERMIT.has(key) and (MARK_PERMIT[key] as Array).has(action)


## 单体普通技选完目标：登记表放行的可以被弱者专属引导（chosen 不空＝目标是锁定的，不引导）
static func _guided(logic, u, skill: Dictionary, chosen, t):
	return t if t == null else XTianqiWeakAffix.guide_targets(logic, u, skill, [t], chosen != null)[0]


static func mark_of(logic, a) -> Dictionary:
	return fight(logic).get("marks", {}).get(a, {}) if active(logic) else {}


static func _say(f: Dictionary, text: String) -> void:
	f.queue.append({"type": "battle_text", "text": text})


static func take_logs(logic) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	var out: Array = f.queue
	f.queue = []
	return out


static func _alive_actors(logic) -> Array:
	return logic.actors.filter(func(a): return a.is_alive())


## 死期认人的「这 5 个人」：场上的 actors，加上不在场上的助力位（手动或发作换下去的人坐在这里）。DOOM_FOLLOW 关掉只回场上
static func doom_people(logic) -> Array:
	var out: Array = logic.actors.duplicate()
	if not DOOM_FOLLOW or logic.state == null:
		return out
	var h = logic.state.helper()
	if h != null and not out.has(h):
		out.append(h)
	return out


## 允许失败的战斗打输后（MV updateBattleEnd）复活到 1 血的人：出战成员；DOOM_FOLLOW 开着再加助力位
## （换下去的人可能死在助力位：四骑士死期、宣判者死期、七首之龙灰印缓期）。关掉照原版只扫出战成员
static func lose_revive(s: XState) -> void:
	if s == null:
		return
	var members: Array = s.battle_members()
	if DOOM_FOLLOW:
		var h := s.helper()
		if h != null and not members.has(h):
			members.append(h)
	for member in members:
		if member.is_dead():
			member.hp = 1.0
			member.refresh_resources()


static func _hp_ratio(f: Dictionary) -> float:
	return f.knight.hp_rate()


## 阶段：死亡、瘟疫按血量 66%／33%；战争按血量换算火药配方（两层一阶段）；饥荒只看资历
static func phase_of(f: Dictionary) -> int:
	if str(f.line) == "famine":
		var lines: Array = knight("famine").seniority.lines
		return 3 if int(f.seniority) >= int(lines[1]) else (2 if int(f.seniority) >= int(lines[0]) else 1)
	var th: Array = data().get("phase_hp", [0.66, 0.33])
	var r := _hp_ratio(f)
	return 3 if r <= float(th[1]) else (2 if r <= float(th[0]) else 1)


## 战争：血量到了几层火药配方（开场 1 层，之后每 1/6 一层）
static func war_layer(hp_ratio: float) -> int:
	var n := 1
	for t in knight("war").layers:
		if hp_ratio <= float(t):
			n += 1
	return n


# ---- 回合 ----

## BattleLogic.start_turn 末尾（行动顺序已排）：死期、援军、疫病、阶段变化。日志放进 turn_start_logs。
static func start_turn(logic) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	var turn := int(logic.turn)
	f.acted = {}
	if bool(f.survived):
		return take_logs(logic)
	_check_phase(logic, f)
	var er := enrage_turn(f)
	if er > 0 and turn >= er:
		_say(f, ("%s狂暴了：" % str(f.base.name) if turn == er else "狂暴：") + "伤害 ×%s。" % XTianqiBalance._num_text(enrage_mult(logic)))
	match str(f.line):
		"death":
			_death_turn_start(logic, f, turn)
		"war":
			var r: Dictionary = knight("war").reinforce
			if str(f.mode) == "survival":
				if turn > 1 and data().survival.war_waves.any(func(w): return int(w) == turn):
					_reinforce(logic, f)
			elif turn > 1 and (turn - 1) % int(r.every) == 0:
				_reinforce(logic, f)
		"plague":
			_plague_turn_start(logic, f, turn)
	_flush_params(logic)
	return take_logs(logic)


## BattleLogic.end_turn（回合末各人结算之后）：死期带走、灼烧、疫病、不服、识破到期。
static func end_turn(logic) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	f.counter_now = {}
	var logs := []
	for a in logic.actors.duplicate():
		var m := _mark(f, a)
		if m.get("doom", false):
			m.doom = false
			if a.is_alive():
				m.no_revive = true
				_say(f, "%s的死期到了。" % a.display_name())
				logs.append_array(take_logs(logic))
				_lose_hp(logic, a, a.hp + a.shield, logs, true)
		if a.is_alive() and int(m.get("burn", 0)) > 0:
			m.burn = int(m.burn) - 1
			_lose_hp(logic, a, floorf(a.mhp * float(knight("war").wave.burn)), logs)
		if a.is_alive() and m.get("plague", false):
			_lose_hp(logic, a, floorf(a.mhp * float(knight("plague").plague.dot) * enrage_mult(logic)), logs)  # 证道狂暴：疫病掉血同乘
		for k in ["seen", "shrapnel"]:
			if int(m.get(k, 0)) > 0:
				m[k] = int(m[k]) - 1
	# 死期跟着人走（DOOM_FOLLOW）：被换到助力位的人到点照样死；灼烧、疫病这些持续掉血的下场暂停（照现行，只扫场上）
	for a in doom_people(logic):
		if logic.actors.has(a):
			continue
		var m: Dictionary = f.marks.get(a, {})
		if m.get("doom", false):
			m.doom = false
			if a.is_alive():
				m.no_revive = true
				_say(f, "%s的死期到了。" % a.display_name())
				logs.append_array(take_logs(logic))
				_lose_hp(logic, a, a.hp + a.shield, logs, true)
	if str(f.line) == "plague":
		var p: Dictionary = knight("plague").plague
		f.plague_down = minf(float(p.down_cap), float(f.plague_down) + float(p.down_per))
		# v0.2：回合末小怪不再给不服，改由混子小弟C·喇叭出手「起哄」
	if str(f.line) == "death" and int(f.phase) >= 3:  # 阶段只进不退（圣水加最大生命会把血量比例往回拉）
		f.finale = mini(int(knight("death").finale.full), int(f.finale) + 1)
		_say(f, "终末 %d／%d。" % [int(f.finale), int(knight("death").finale.full)])
	_zd_regen(logic, f, logs)
	_refresh_hp_snap(logic, f, true)
	if str(f.mode) == "survival" and not bool(f.survived) and int(logic.turn) >= int(data().survival.survive_turns) and not _alive_actors(logic).is_empty():
		_survive(logic, f)
	_flush_params(logic)
	logs.append_array(take_logs(logic))
	return logs


## 生存战撑满回合：骑士和援军一起退场（算胜利，没有经验和掉落）
static func _survive(logic, f: Dictionary) -> void:
	f.survived = true
	_say(f, "%s%s：「……今天先到这里。」" % [str(f.base.name), {"famine": "合上了卷子", "plague": "放低了盾"}.get(str(f.line), "收起了引信")])
	for e in [f.knight] + f.adds:
		if e.is_alive():
			e.hp = 0.0
			e.refresh_resources()
			logic._die(e)
			f.queue.append({"type": "collapse", "target": e, "views": logic.views([e])})


static func _check_phase(logic, f: Dictionary) -> void:
	if str(f.mode) != "body":
		return  # 生存战（生命锁住）和影子没有阶段、配方
	var p := phase_of(f)
	if str(f.line) == "war":
		var layer := war_layer(_hp_ratio(f))
		while int(f.layer) < layer:
			f.layer = int(f.layer) + 1
			_say(f, ["", "连珠爆竹", "碎甲弹片", "莉co特调", "引信已燃", "满天星火", "炮火连天"][int(f.layer)] + "：火药配方第 %d 层。" % int(f.layer))
			if int(f.layer) >= 6:
				f.sparks = maxi(int(f.sparks), int(knight("war").sparks.full))
	if p <= int(f.phase):
		return
	while int(f.phase) < p:
		f.phase = int(f.phase) + 1
		var elem_msg := XTianqiElements.on_horsemen_phase(logic, f.knight, int(f.phase))
		if elem_msg != "":
			_say(f, elem_msg)
		match str(f.line):
			"death":
				if int(f.phase) == 2:
					_captain(logic, f)
				elif int(f.phase) == 3:
					_say(f, "终局：终末开始叠层。")
			"famine":
				if int(f.phase) == 2:
					f.broke1 = true
					_say(f, "噫~我中了！")
				elif int(f.phase) == 3:
					f.broke2 = true
					var up := float(knight("famine").sword_rain.all_up)
					for i in [2, 3, 4, 5, 6]:
						f.knight.add_param(i, float(f.knight.data().params[i]) * up)
					fresh_param(f.knight)
					_say(f, "今日方知我是我：领悟绝招·百亿剑雨。")
			"plague":
				if int(f.phase) == 2:
					f.shield_open = true
					f.shield_acc = 0.0
					_say(f, "混子之盾出现了。")
				elif int(f.phase) == 3:
					_say(f, "病入膏肓。")
	XTianqiHorsemenArt.sync_fight(logic)


# ---- 死亡·勇者 ----

static func _death_turn_start(logic, f: Dictionary, turn: int) -> void:
	if str(f.mode) == "shadow":
		return  # 35 层影子：死期和神圣剑都是它自己的那一招（_death_shadow_pick），回合开始不挂
	var k := knight("death")
	var interval := int(k.doom.phase_interval) if int(f.phase) >= 3 else int(k.doom.interval)
	if str(f.mode) == "survival":
		interval = int(data().survival.doom_interval)  # 开场生存战每 3 回合（数值稿 v0.4 第 7 节，已确认）
	var zd := zd_doom(f)
	if int(zd.get("doom_every_from", 0)) > 0 and turn >= int(zd.doom_every_from):
		interval = 1  # 勇者甲（D54）：证道到这一回合起死期每回合点一人
	if turn - int(f.doom_last) >= interval:
		var live := _alive_actors(logic).filter(func(a): return not _mark(f, a).get("doom", false))
		if not live.is_empty():
			# 勇者甲（D32）：证道从出战栏最后一格往前点（actors 照出战栏顺序，换人原位替换）；别的档照旧随机
			var t = live[live.size() - 1] if bool(zd.get("doom_from_last", false)) else live[logic._int(0, live.size() - 1, "horseman_doom")]
			f.doom_last = turn
			if XTianqiRewards.doom_spared(logic, t, str(f.mode) != "survival"):  # 天启篇奖励：净印·长明（终焉无效：本体、影子）
				_say(f, "死期落在%s身上，被净印挡下，只损失了 50%% 生命。" % t.display_name())
			else:
				_mark(f, t).doom = true
				_say(f, "死期：%s会在本回合结束时死去。" % t.display_name())
	# 神圣剑提前一回合亮出目标（已确认）：下一回合放的，这回合开始就选好
	var every := int(k.holy_sword.every)
	if (turn + 1) % every == 0:
		var live := _alive_actors(logic)
		if not live.is_empty():
			f.sword_target = live[logic._int(0, live.size() - 1, "horseman_sword")]
			_say(f, "勇者的剑指向了%s（下回合神圣剑）。" % f.sword_target.display_name())


static func _captain(logic, f: Dictionary) -> void:
	if bool(f.captain):
		return
	f.captain = true
	var up := float(knight("death").captain)
	f.knight.add_param(2, float(f.base.atk) * up)
	f.knight.add_param(3, float(f.base.def) * up)
	fresh_param(f.knight)
	logic.can_escape = false
	_say(f, "勇者变身骑士队长：逃跑必定失败。")


## BattleLogic.try_escape：死亡骑士战里逃跑必定失败；还没变身就当场变身（原稿「有人逃跑就变身」）
static func blocks_escape(logic) -> bool:
	if not active(logic):
		return false
	var f := fight(logic)
	if str(f.line) != "death":
		return false
	_captain(logic, f)
	return true


# ---- 战争·莉co ----

## 补一波援军：一波 per_wave 只，场上最多 max_adds 只（藏着或倒下的位子拿来用）
static func _reinforce(logic, f: Dictionary) -> void:
	var r: Dictionary = knight("war").reinforce
	var n := 0
	for e in f.adds:
		if n >= int(r.per_wave):
			break
		if e.is_alive():
			continue
		_summon(logic, f, e)
		n += 1
	if n > 0:
		_say(f, "兵临：援军到了 %d 只。" % n)


static func _summon(logic, f: Dictionary, e) -> void:
	var idx: int = logic.enemies.find(e)
	if idx < 0:
		return
	f.down.erase(e)
	if e.is_dead():
		f.queue.append_array(logic.enemy_recover_all(idx))
	if e.hidden:
		f.queue.append_array(logic.enemy_appear(idx))
	e.hp = e.mhp
	for l in f.queue:
		if l is Dictionary and l.get("type") == "enemy_change":
			l["tianqi_horseman"] = true


static func war_extra_actions(logic) -> int:
	var f := fight(logic)
	var others: int = logic.alive(logic.enemies).filter(func(e): return not is_same(e, f.knight)).size()
	return mini(int(knight("war").max_extra), floori(others / 2.0))


# ---- 瘟疫·混子 ----

static func _plague_turn_start(logic, f: Dictionary, turn: int) -> void:
	var k := knight("plague")
	# 破盾的下一回合嘲讽解除，再下一回合恢复
	if int(f.broken_turn) >= 0:
		if turn == int(f.broken_turn) + 1:
			f.taunt = false
			_say(f, "盾碎了：这一回合不服来打我失效。" + ("小弟们露出来了。" if f.adds.any(func(e): return e.is_alive()) else ""))
		elif turn > int(f.broken_turn) + 1:
			f.taunt = true
			f.broken_turn = -1
			f.shield_acc = 0.0
	XTianqiHorsemenArt.sync_fight(logic)
	if int(f.phase) >= 2 and turn - int(f.last_add) >= int(k.adds.every):
		var e = _next_minion(f, turn)
		if e != null:
			_summon(logic, f, e)
			_join_orders(logic, e)
			f.last_add = turn
			var mkey := str(f.minion_keys[f.adds.find(e)])
			f.minion_seen[mkey] = true
			_say(f, "%s混出来了：「%s」" % [e.display_name(), {"A": "谁不服？站出来！", "B": "阿——阿——", "C": "大哥说不服，那就是不服！"}.get(mkey, "")])
	for a in _alive_actors(logic):
		if _mark(f, a).get("plague", false) and logic._float("horseman_plague_confuse") < float(k.plague.confuse):
			_confuse(logic, a)


## 小弟在回合开始混出时本回合行动顺序已排完（BattleLogic._make_action_orders 在 start_turn 之前，藏着／倒下的不在里面）：
## 补进本回合顺序的末尾（出场当回合就出手，v0.2 稿、骑士.py 同口径），下个回合的顺序里也补上（不然要到 T＋2 才动）
static func _join_orders(logic, e) -> void:
	if not logic.current_order.has(e):
		logic.current_order.append(e)
	if not logic.next_order.has(e):
		logic.next_order.append(e)


## 这一回合该混出哪只小弟：没上场、且（没出过场，或倒下后已空满 respawn_gap 个整回合）；
## 没出过的先出（照 order），其次倒下最早的。都不行返回 null
static func _next_minion(f: Dictionary, turn: int):
	var gap := int(minions().get("respawn_gap", 2))
	var best = null
	var best_rank := []
	for i in f.adds.size():
		var e = f.adds[i]
		if e.is_alive():
			continue
		var mkey := str(f.minion_keys[i])
		var seen := bool(f.minion_seen.get(mkey, false))
		var down_t := int(f.minion_down.get(mkey, 0))
		if seen and turn - down_t <= gap:
			continue  # 第 T 回合倒下，最早第 T＋gap＋1 回合开始时回来
		var rank := [1 if seen else 0, down_t if seen else 0, i]
		if best == null or rank < best_rank:
			best = e
			best_rank = rank
	return best


static func _confuse(logic, a) -> void:
	var id := int(data().get("confusion_state", 124))
	logic._state_add(a, id)
	if a.is_state_affected(id):
		a.state_turns[id] = 1


static func _defiance(logic, f: Dictionary, a, n: int) -> void:
	var k: Dictionary = knight("plague").defiance
	var m := _mark(f, a)
	m.defiance = int(m.get("defiance", 0)) + n
	if int(m.defiance) >= int(k.full):
		m.defiance = 0
		_confuse(logic, a)
		_say(f, "%s不服到失控了。" % a.display_name())
		var mates: Array = _alive_actors(logic).filter(func(x): return not is_same(x, a))
		if not mates.is_empty():
			var to = mates[logic._int(0, mates.size() - 1, "horseman_defiance_pass")]
			_defiance(logic, f, to, int(k.pass))  # 传过去的 3 层也要立即再判一次满 6（稿 5.3「满 6 层失控」；Kyo 11-15，#016 P3）；每次失控都清零，传递必收敛


## 混子之盾：累计伤害到最大生命的 22%（第三阶段 33%）就碎
static func _shield_hit(f: Dictionary, value: float, turn: int) -> void:
	if not bool(f.shield_open) or value <= 0.0:
		return
	if int(f.broken_turn) >= 0:
		return  # 碎盾后到嘲讽恢复前（碎的当回合剩余＋解除的那回合）的伤害不记入累计；碎盾时已清零，恢复后从 0 重新攒（Kyo 11-15，#016）
	f.shield_acc = float(f.shield_acc) + value
	var k: Dictionary = knight("plague").shield
	var need := float(f.knight.mhp) * float(k.break3 if int(f.phase) >= 3 else k.break) * XTianqiPlagueLine.shield_need_mult()  # 瘟疫线 25 层捡了盾碎片：降低
	if float(f.shield_acc) >= need and int(f.broken_turn) < 0:
		f.shield_acc = 0.0
		f.broken_turn = turn
		XTianqiHorsemenArt.sync_enemy(f.knight, "plague", false, false)
		_say(f, "混子之盾碎了！下回合他挡不住身后的小弟。")


# ---- 骑士出手 ----

## 骑士本回合行动次数（BattleLogic.make_action_times）；不是骑士返回 -1
static func action_times(logic, b) -> int:
	if not is_knight(logic, b):
		return -1
	var f := fight(logic)
	var n := int(f.base.actions)
	if str(f.line) == "war":
		n += war_extra_actions(logic)
	return n


## 骑士和小怪的行动（BattleLogic.decide）：返回 [合成技能, 目标]；不是本模块的敌人返回 []
static func decide(logic, b) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	if is_add(logic, b):
		var mkey := minion_key_of(logic, b)
		if mkey != "":
			return _minion_pick(mkey)
		# 援军普攻；饥荒的小怪不主动攻击
		return [_skill("add_attack", "攻击", 1, 1, float(data().adds.coef), false, int(data().adds.get("element", 0))), null] if str(f.line) == "war" else [{}, null]
	if not is_knight(logic, b):
		return []
	var i := int(f.acted.get(b, 0))
	f.acted[b] = i + 1
	_check_phase(logic, f)
	match str(f.line):
		"death":
			return _death_shadow_pick(logic, f) if str(f.mode) == "shadow" else _death_pick(logic, f, i)
		"war":
			return _war_shadow_pick(logic, f) if str(f.mode) == "shadow" else _war_pick(logic, f)
		"famine":
			if str(f.mode) == "shadow":  # 35 层影子：每回合一招弱化的题海战术
				return [_skill("sea", "题海战术", 2, 1, float(knight("famine").sea.coef), false, int(knight("famine").sea.get("element", 0))), null]
			return _famine_pick(logic, f, i)
		"plague":
			if str(f.mode) == "shadow":  # 35 层影子：每回合一次弱化的不服来打我（全体 +1 不服，盾击一人）（cc 瘟疫线车道）
				return [_skill("defy_cry", "不服来打我", 1, 1, float(knight("plague").shadow_cry.coef), false, int(knight("plague").shadow_cry.get("element", 0))), null]
			return [_skill("bash", "盾击", 1, 1, float(knight("plague").bash.coef), false, int(knight("plague").bash.get("element", 0))), null]
	return [{}, null]


## 合成技能：带 tianqi_horseman 标记，BattleLogic.act 见到它就交给 perform；画面只用名字
static func _skill(kind: String, name: String, scope: int, hits: int, coef: float, magical: bool, elem := 0) -> Dictionary:
	_permit_known(kind, SKILL_PERMIT)
	return {"id": 0, "tianqi_horseman": kind, "name": name, "scope": scope, "hits": hits, "coef": coef, "magical": magical,
		"animationId": 0, "iconIndex": 0, "message1": "", "message2": "", "note": "", "meta": {}, "effects": [],
		"damage": {"type": 1, "elementId": elem if SKILL_ELEMENTS else 0, "formula": "0", "variance": 0, "critical": false}, "repeats": 1, "stypeId": 0,
		"mpCost": 0, "tpCost": 0, "speed": 0, "successRate": 100, "hitType": 0}


static func _with_element(skill: Dictionary, elem: int) -> Dictionary:
	var out := skill.duplicate(true)
	if not out.has("damage") or not (out.damage is Dictionary):
		out["damage"] = {"type": 1, "elementId": 0, "formula": "0", "variance": 0, "critical": false}
	out.damage["elementId"] = elem if SKILL_ELEMENTS else 0
	return out


## 混子小弟每回合出手一次：A 拍板砖（单体物理，打不服最多的人，目标出手时再挑）、B 打喷嚏（全体魔法）、C 起哄（两人各 +1 不服，不打伤害）
static func _minion_pick(mkey: String) -> Array:
	var m := minion(mkey)
	match mkey:
		"A":
			return [_skill("minion_brick", str(m.get("skill", "拍板砖")), 1, 1, float(m.get("coef", 1.0)), false, int(m.get("element", 0))), null]
		"B":
			return [_skill("minion_sneeze", str(m.get("skill", "打喷嚏")), 2, 1, float(m.get("coef", 0.5)), bool(m.get("magical", true)), int(m.get("element", 0))), null]
		"C":
			return [_skill("minion_cheer", str(m.get("skill", "起哄")), 2, 0, 0.0, false), null]
	return [{}, null]


## 混子小弟A：我方活着的人里不服层数最多的；一样多时带标签随机（horseman_minion_target）
static func _most_defiance(logic, f: Dictionary):
	var live := _alive_actors(logic)
	if live.is_empty():
		return null
	var top := -1
	var pool := []
	for a in live:
		var n := int(_mark(f, a).get("defiance", 0))
		if n > top:
			top = n
			pool = [a]
		elif n == top:
			pool.append(a)
	return pool[0] if pool.size() == 1 else pool[logic._int(0, pool.size() - 1, "horseman_minion_target")]


static func _death_pick(logic, f: Dictionary, i: int) -> Array:
	var k := knight("death")
	var turn := int(logic.turn)
	if i == 0 and int(f.finale) >= int(k.finale.full):
		return [_skill("finale", "现在一切结束了", 2, 1, float(k.finale.coef), false, int(k.finale.get("element", 0))), null]
	if i == 1 and turn % int(k.holy_sword.every) == 0:
		var t = f.sword_target if f.sword_target != null and f.sword_target.is_alive() else null
		return [_skill("holy_sword", "神圣剑", 1, maxi(1, int(f.unique)), float(k.holy_sword.coef), false, int(k.holy_sword.get("element", 0))), t]
	var kind: String = ["red", "blue", "holy"][int(f.gems) % 3]
	return [_skill(kind, {"red": "红宝石", "blue": "蓝宝石", "holy": "圣水"}[kind], 11, 0, 0.0, false), null]


## 35 层影子：每回合一招，奇数回合弱化的神圣剑（固定 shadow.holy_sword_hits 段，不看独有技能次数）、偶数回合给一人挂死期
static func _death_shadow_pick(logic, f: Dictionary) -> Array:
	if int(logic.turn) % 2 == 1:
		return [_skill("holy_sword", "神圣剑", 1, int(data().shadow.holy_sword_hits), float(knight("death").holy_sword.coef), false, int(knight("death").holy_sword.get("element", 0))), null]
	return [_skill("doom_cast", "现在一切结束了", 1, 0, 0.0, false), null]


static func _war_pick(logic, f: Dictionary) -> Array:
	var k := knight("war")
	var cd: Dictionary = f.cd
	var turn := int(logic.turn)
	var layer := int(f.layer)
	if int(f.sparks) >= int(k.sparks.full) and int(cd.get("fireworks", 0)) <= turn:
		var hits := int(k.fireworks.hits) + (int(k.fireworks.bonus_hits) if layer >= 5 else 0)
		return [_skill("fireworks", "漫天烟火", 2, hits, float(k.fireworks.coef), true, int(k.fireworks.get("element", 0))), null]
	if int(f.sparks) >= int(k.bomb.need) and int(cd.get("bomb", 0)) <= turn:
		var shrapnel := layer >= 2
		return [_skill("bomb", "雷火弹·碎甲" if shrapnel else "雷火弹", 2, int(k.bomb.fire_hits) + (int(k.bomb.shrapnel_hits) if shrapnel else 0),
			float(k.bomb.coef), true, int(k.bomb.get("fire_element", 0))), null]
	if int(cd.get("kindle", 0)) <= turn:
		return [_skill("kindle", "添柴加火", 11, 0, 0.0, true), null]
	if turn % 2 == 1:
		var hits := int(k.wave.hits) + (int(k.wave.bonus_hits) if layer >= 1 else 0) + (int(k.wave.kindle_hits) if bool(f.kindled) else 0)
		return [_skill("wave", "焰浪轰击", 2, hits, float(k.wave.coef), true, int(k.wave.get("element", 0))), null]
	return [_skill("crackle", "噼啪三响", 1, int(k.crackle.hits) + (int(k.crackle.bonus_hits) if layer >= 1 else 0), float(k.crackle.coef), true, int(k.crackle.get("element", 0))), null]


## 35 层影子：每回合一招，奇数回合焰浪轰击、偶数回合噼啪三响（弱化：只用基础段数，不吃火花和配方）
static func _war_shadow_pick(logic, f: Dictionary) -> Array:
	var k := knight("war")
	if int(logic.turn) % 2 == 1:
		return [_skill("wave", "焰浪轰击", 2, int(k.wave.hits), float(k.wave.coef), true, int(k.wave.get("element", 0))), null]
	return [_skill("crackle", "噼啪三响", 1, int(k.crackle.hits), float(k.crackle.coef), true, int(k.crackle.get("element", 0))), null]


static func _famine_pick(logic, f: Dictionary, i: int) -> Array:
	var k := knight("famine")
	var turn := int(logic.turn)
	if i == 0:
		if bool(f.broke2) and turn % int(k.sword_rain.every) == 0:
			return [_skill("sword_rain", "绝招·百亿剑雨", 2, int(k.sword_rain.hits), float(k.sword_rain.coef), true, int(k.sword_rain.get("element", 0))), null]
		if bool(f.broke1) and turn % int(k.bankrupt.every) == 0:
			return [_skill("bankrupt", "混招·破产一剑", 1, 1, float(k.bankrupt.coef), true, int(k.bankrupt.get("element", 0))), null]
		return [_skill("sea", "题海战术", 2, 1, float(k.sea.coef), false, int(k.sea.get("element", 0))), null]
	return [_skill("landing", "上岸剑法", 1, 1, float(k.landing.coef), false, int(k.landing.get("element", 0))), null]


## XBattleLogic.act 开头：上一次行动连同收尾、公共事件都完了，挨打时的反击倍率作废；轮到我方后打到混子的才算他自己打的
static func act_begin(logic, u) -> void:
	if not active(logic):
		return
	fight(logic).counter_now = {}
	if u is XActor:
		fight(logic).foe_turn = false


## 执行一次骑士／小怪的行动，返回日志（action、hit、battle_text、regen、collapse）
static func perform(logic, u, skill: Dictionary, chosen) -> Array:
	var f := fight(logic)
	f.foe_turn = true
	XTianqiSkills.begin_action(logic, u, skill)  # T1031：记第几次行动，「同一次敌人行动最多反击一次」认它
	XTianqiRunewordSigs.begin_action(logic, u, skill)
	XTianqiQiyinEffects.begin_action(logic, u, skill)
	XGarou.begin(u, skill)
	var logs := [{"type": "action", "user": u, "skill": skill, "views": logic.views()}]
	var kind := str(skill.tianqi_horseman)
	match kind:
		"add_attack":
			var t = _pick_target(logic, chosen, u)
			if t != null:
				var mult := 1.0 + (float(knight("war").add_fire_up) if int(f.get("layer", 0)) >= 6 else 0.0)
				logs.append_array(_hit(logic, u, t, skill, float(u.atk) * float(skill.coef) * mult, false))
		"red", "blue", "holy":
			var g: Dictionary = knight("death").gems
			if kind == "red":
				u.add_param(2, float(f.base.atk) * float(g.red))
			elif kind == "blue":
				u.add_param(3, float(f.base.def) * float(g.blue))
			else:
				var plus := float(f.base.hp) * float(g.holy)
				u.add_param(0, plus)
				u.hp += plus
			fresh_param(u)
			f.gems = int(f.gems) + 1
			f.unique = int(f.unique) + 1
			logs.append_array(_follow_up(logic, f, u))
		"holy_sword":
			var t = _pick_target(logic, chosen, u)
			for _n in range(int(skill.hits)):
				if not u.is_alive():  # T778 R4（P1-5）：攻击者被反伤等击倒后立刻中止后续段数
					break
				if t == null or not t.is_alive():
					t = _pick_target(logic, null, u)
				if t == null:
					break
				logs.append_array(_hit(logic, u, t, skill, float(u.atk) * float(skill.coef), false))
			f.sword_target = null
			f.unique = int(f.unique) + 1
			if u.is_alive() and str(f.mode) != "shadow":  # 影子没有异化追加和原稿追加普攻，只放这一招；攻击者倒下立刻停手
				logs.append_array(_follow_up(logic, f, u))
		"doom_cast":
			var live := _alive_actors(logic).filter(func(a): return not _mark(f, a).get("doom", false))
			if not live.is_empty():
				var t = live[logic._int(0, live.size() - 1, "horseman_doom")]
				_mark(f, t).doom = true
				_say(f, "死期：%s会在本回合结束时死去。" % t.display_name())
		"finale":
			for t in _alive_actors(logic):
				if not u.is_alive():  # T778 R4（P1-5）：攻击者倒下立刻中止后续目标
					break
				logs.append_array(_hit(logic, u, t, skill, float(u.atk) * float(skill.coef), false))
			f.finale = 0
		"defy_cry":
			for a in _alive_actors(logic):
				_defiance(logic, f, a, int(knight("plague").shadow_cry.per_add))
			var t = _pick_target(logic, chosen, u)
			if t != null:
				logs.append_array(_hit(logic, u, t, skill, float(u.atk) * (1.0 - float(knight("plague").self_atk_down)) * float(skill.coef), false))
		"bash":
			var t = _guided(logic, u, skill, chosen, _pick_target(logic, chosen, u))
			if t != null:
				logs.append_array(_hit(logic, u, t, skill, float(u.atk) * (1.0 - float(knight("plague").self_atk_down)) * float(skill.coef), false))
		"minion_brick":
			var t = _guided(logic, u, skill, chosen, _most_defiance(logic, f))
			if t != null:
				_say(f, "%s拍了%s一板砖。" % [u.display_name(), t.display_name()])
				logs.append_array(take_logs(logic))
				logs.append_array(_hit(logic, u, t, skill, float(u.atk) * float(skill.coef), false))
		"minion_sneeze":
			for t in _alive_actors(logic):
				if not u.is_alive():  # T778 R4（P1-5）：攻击者倒下立刻中止后续目标
					break
				logs.append_array(_hit(logic, u, t, skill, float(u.mat) * float(skill.coef), false))
		"minion_cheer":
			var live := _alive_actors(logic)
			var picked := []
			var n := mini(int(minion("C").get("defiance_targets", 2)), live.size())
			for _n in range(n):
				var t = live[logic._int(0, live.size() - 1, "horseman_defiance")]
				live.erase(t)
				picked.append(t)
			if not picked.is_empty():
				_say(f, "%s起哄：%s不服 +1。" % [u.display_name(), "、".join(picked.map(func(x): return x.display_name()))])
			for t in picked:
				if t.is_alive():
					_defiance(logic, f, t, 1)
		"fireworks", "bomb", "kindle", "wave", "crackle":
			logs.append_array(_war_perform(logic, f, u, skill, chosen))
		"sea", "landing", "bankrupt", "sword_rain":
			logs.append_array(_famine_perform(logic, f, u, skill, chosen))
	_check_kills(logic, f)
	logs.append_array(take_logs(logic))
	return logs


## 勇者：每放一次独有技能追加一次普攻
static func _follow_up(logic, f: Dictionary, u) -> Array:
	if u == null or not u.is_alive():  # T778 R4（P1-5）：攻击者倒下不触发追加普攻
		return []
	var t = _pick_target(logic, null, u)
	if t == null:
		return []
	var d := knight("death")
	return _hit(logic, u, t, _skill("follow", "追加普攻", 1, 1, float(d.follow_coef), false, int(d.get("follow_element", 0))),
		float(u.atk) * float(d.follow_coef), false)


static func _war_perform(logic, f: Dictionary, u, skill: Dictionary, chosen) -> Array:
	var k := knight("war")
	var kind := str(skill.tianqi_horseman)
	var turn := int(logic.turn)
	var layer := int(f.layer)
	var logs := []
	var mat := float(u.mat)
	match kind:
		"fireworks":
			var over := maxi(0, int(f.sparks) - int(k.sparks.full))
			var mult := (1.0 + float(k.fireworks.over_per) * over) * (1.0 + (float(k.fireworks.fuse) if layer >= 4 else 0.0))
			f.sparks = int(f.sparks) - int(k.sparks.full)
			f.cd["fireworks"] = turn + int(k.fireworks.cooldown) + 1
			for _n in range(int(skill.hits)):
				if not u.is_alive():  # T778 R4（P1-5）：攻击者倒下立刻中止后续段数与目标
					break
				for t in _alive_actors(logic):
					if not u.is_alive():
						break
					logs.append_array(_war_hit(logic, f, u, t, skill, mat * float(skill.coef) * mult, true, 0.0))
		"bomb":
			f.sparks = int(f.sparks) - int(k.bomb.cost)
			f.cd["bomb"] = turn + int(k.bomb.cooldown) + 1
			var mult := 1.0 + (float(k.bomb.special) if layer >= 3 else 0.0)
			var crit_up := float(k.bomb.special_crit) if layer >= 3 else 0.0
			var thunder: int = logic._int(1, int(k.bomb.rand_hits), "horseman_bomb")
			var fire_sk := _with_element(skill, int(k.bomb.get("fire_element", 0)))
			var thunder_sk := _with_element(skill, int(k.bomb.get("thunder_element", 0)))
			var hit_any := false
			var struck := {}  # T778 R5（P2-5）：只给这次真被打到的人挂碎甲（反伤击倒骑士后未受击的不挂）
			for n in range(int(skill.hits) + thunder):
				if not u.is_alive():
					break
				var fire := n < int(skill.hits)
				var hit_sk := fire_sk if fire else thunder_sk
				for t in _alive_actors(logic):
					if not u.is_alive():
						break
					var rows := _war_hit(logic, f, u, t, hit_sk, mat * float(skill.coef) * mult, fire, crit_up)
					logs.append_array(rows)
					if _landed(rows, u, t):
						hit_any = true
						struck[t] = true
			if hit_any:
				f.fire_up = minf(float(k.bomb.fire_cap), float(f.fire_up) + float(k.bomb.fire_up))
				if layer >= 2:
					for t in _alive_actors(logic):
						if not struck.has(t):
							continue
						var m := _mark(f, t)
						m.shrapnel = int(k.bomb.turns)
						m.mhp_down = minf(float(k.bomb.mhp_cap), float(m.get("mhp_down", 0.0)) + float(k.bomb.mhp_down))
		"kindle":
			f.sparks = int(f.sparks) + int(k.kindle.sparks)
			f.kindled = true
			f.cd["kindle"] = turn + int(k.kindle.cooldown) + 1
		"wave":
			f.kindled = false
			var mult := 1.0
			if int(f.sparks) > 0 and logic._float("horseman_wave") < float(k.wave.spark_chance):
				f.sparks = int(f.sparks) - 1
				mult = float(k.wave.spark_mult)
			var struck := {}  # T778 R5（P2-5）：只给这次真被打到的人挂灼烧
			for _n in range(int(skill.hits)):
				if not u.is_alive():
					break
				for t in _alive_actors(logic):
					if not u.is_alive():
						break
					var rows := _war_hit(logic, f, u, t, skill, mat * float(skill.coef) * mult, true, 0.0)
					logs.append_array(rows)
					if _landed(rows, u, t):
						struck[t] = true
			for t in _alive_actors(logic):
				if struck.has(t):
					_mark(f, t).burn = int(k.wave.turns)
		"crackle":
			var t = _pick_target(logic, chosen, u)
			for _n in range(int(skill.hits)):
				if not u.is_alive():
					break
				if t == null or not t.is_alive():
					t = _pick_target(logic, null, u)
				if t == null:
					break
				var rnd: int = logic._int(1, int(k.crackle.rand_hits), "horseman_crackle")
				logs.append_array(_war_hit(logic, f, u, t, skill, mat * float(skill.coef) * rnd, true, 0.0))
			f.sparks = int(f.sparks) + 1
	# 每次行动 +1 火花（炮火连天起 +3）
	f.sparks = int(f.sparks) + XTianqiRewards.spark_gain(logic, int(k.sparks.barrage_per) if layer >= 6 else int(k.sparks.per_action))  # 天启篇奖励：净印·止戈
	return logs


## 莉co一段：暴击 33%（×1.5）、火伤加成、碎甲后火雷伤害 +33%
static func _war_hit(logic, f: Dictionary, u, t, skill: Dictionary, base: float, fire: bool, crit_up: float) -> Array:
	var k := knight("war")
	var crit: bool = logic._float("horseman_crit") < float(k.crit) + crit_up
	var v := base * (float(k.crit_mult) / 1.5 if crit else 1.0)  # T1031：暴击的 ×1.5 由 XDamage 乘（挨打方的减暴击伤害才认得出），这里只补表里和 1.5 不同的部分
	if fire:
		v *= 1.0 + float(f.fire_up)
	if int(_mark(f, t).get("shrapnel", 0)) > 0:
		v *= 1.0 + float(k.bomb.resist_down)
	return _hit(logic, u, t, skill, v, crit)


static func _famine_perform(logic, f: Dictionary, u, skill: Dictionary, chosen) -> Array:
	var k := knight("famine")
	var kind := str(skill.tianqi_horseman)
	var logs := []
	# 资历：每层技能伤害 +3%，突破后翻倍；结党：吞同场一只小怪 50% 最大生命，这一次伤害 +33%
	var per := float(k.seniority.per) * (2.0 if bool(f.broke1) else 1.0)
	var mult := 1.0 + per * int(f.seniority)
	var food: Array = f.adds.filter(func(e): return e.is_alive())
	if not food.is_empty():
		var e = food[0]
		logs.append_array(_devour(logic, f, e))
		mult *= 1.0 + float(k.devour_up)
	var magical := kind in ["bankrupt", "sword_rain"]
	var power := float(u.mat) if magical else float(u.atk)
	var targets := []
	if int(skill.scope) == 2:
		targets = _alive_actors(logic)
	else:
		var t = _pick_target(logic, chosen, u)
		if t != null:
			targets = [t]
	if kind == "bankrupt" and not targets.is_empty():
		_mark(f, targets[0]).bankrupt = true
		_flush_params(logic)
	var struck := {}  # T778 R5（P2-5）：识破只挂给这次真被打到的人
	for _n in range(int(skill.hits)):
		if not u.is_alive():  # T778 R4（P1-5）：攻击者倒下立刻中止后续段数与目标
			break
		for t in targets:
			if not u.is_alive():
				break
			if not t.is_alive():
				continue
			var rows := _hit(logic, u, t, skill, power * float(skill.coef) * mult, false)
			logs.append_array(rows)
			if not _landed(rows, u, t):  # 被反击、反射掉的这一段没打到他
				continue
			struck[t] = true
			if t.is_dead():
				_seniority(logic, f, int(k.seniority.ko))
	for t in targets:
		var m := _mark(f, t)
		if kind in ["sea", "landing"] and struck.has(t):
			m.seen = int(k.seen.turns)
		m.erase("bankrupt")
	_flush_params(logic)
	return logs


static func _devour(logic, f: Dictionary, e) -> Array:
	var logs := []
	var bite := floorf(float(e.mhp) * float(knight("famine").devour))
	_lose_hp(logic, e, bite, logs)
	for l in logs:
		if l is Dictionary:
			l["horsemen_devour"] = true
			l["devourer"] = f.knight
	if e.is_dead():
		f.down[e] = true
		_seniority(logic, f, int(knight("famine").seniority.kill))
		_say(f, "饿：又召来一只小怪。")
		_summon(logic, f, e)
	return logs


static func _seniority(logic, f: Dictionary, n: int) -> void:
	f.seniority = int(f.seniority) + n
	_say(f, "资历 %d 层。" % int(f.seniority))
	_check_phase(logic, f)


## u：出手的骑士。没给 chosen（自由点名）时按骑士战商加权（天启篇六维 T277，协调 11-20 Q2＝B），仍只掷一次 horseman_target；
## 脚本锁死的 chosen 原样；没录、1 档、开关关＝原版均匀
static func _pick_target(logic, chosen, u = null):
	if chosen != null and chosen is XBattler and chosen.is_alive() and logic.actors.has(chosen):
		return chosen
	var live := _alive_actors(logic)
	if live.is_empty():
		return null
	var w := XTianqiEnemyAI.knight_target_weights(logic, u, live)
	if w.is_empty():
		return live[logic._int(0, live.size() - 1, "horseman_target")]
	var total := 0
	for x in w:
		total += int(x)
	var r: int = logic._int(0, total - 1, "horseman_target")
	for i in live.size():
		r -= int(w[i])
		if r < 0:
			return live[i]
	return live[-1]


## 骑士／影子／援军／小怪带元素后的承伤重标整数百分比（horsemen.json elem_calib_pct；默认 100，关开关恒 100）
static func elem_calib_pct(f: Dictionary) -> int:
	if not SKILL_ELEMENTS or f.is_empty():
		return 100
	var tbl = data().get("elem_calib_pct", {})
	if not (tbl is Dictionary):
		return 100
	var mode_tbl = tbl.get(str(f.get("mode", "")), {})
	if not (mode_tbl is Dictionary):
		return 100
	return maxi(1, int(mode_tbl.get(str(f.get("line", "")), 100)))


## 骑士式伤害对目标的元素有效度（与 damage.gd 我方受击同口径：t.element_rate(elem) × 随机词条元素抗性；吸收为负、免疫为 0）
static func strike_element_rate(t, elem: int, s = null) -> float:
	if not SKILL_ELEMENTS or elem <= 0 or not (t is XActor):
		return 1.0
	var st = s if s != null else XState.current
	if not XTianqi.active(st):
		return 1.0
	var rate := float(t.element_rate(elem))
	if rate > 0.0 and XTianqiAffixBattle.RESIST_PER_ELEMENT:
		rate *= XTianqiAffixBattle.element_resist_mult(t, elem)
	return rate


## 骑士打我方一段：攻×系数×通过率×我方档位承伤，过护盾。rate＞0＝T889 启封新公式的通过率（XTianqiResist.strike_rate），
## 不传＝旧公式 攻÷(攻＋防)
static func hit_value(power: float, def: float, base: float, taken: float, rate := 0.0) -> float:
	var pass_rate := rate if rate > 0.0 else power / maxf(1.0, power + maxf(0.0, def))
	return floorf(maxf(0.0, base * pass_rate * taken))


## T1031：骑士的一段打在一个人身上，反射、反击照普通首领同一套（BattleLogic._invoke_core），轮到真打时回来调 _strike。
## 骑士的招一律打得中、不找人掩护（合成招 hitType 0，照旧），只放开反射和反击
static func _hit(logic, u, t, skill: Dictionary, base: float, critical: bool) -> Array:
	var cast := cast_of(skill)
	fight(logic).get_or_add("counter_now", {})[t] = _counter_marks(logic, t)
	cast["_hm_strike"] = func(to) -> Dictionary: return _strike(logic, u, to, skill, base, critical)
	return logic._invoke(u, cast, t)


## 结算用的那份招：命中类型照招式写物理／魔法（原来的 0 会让受击脚本认不出物理、魔法），
## 号用每招各自的负数（「全知全能」按招式号认同一招，全是 0 会把骑士所有招当成一招）
static func cast_of(skill: Dictionary) -> Dictionary:
	var cast := skill.duplicate() if SKILL_ELEMENTS else _with_element(skill, 0)
	cast["hitType"] = 2 if bool(skill.get("magical", false)) else 1
	var i := SKILL_PERMIT.keys().find(str(skill.get("tianqi_horseman", "")))
	cast["id"] = -1 - (i if i >= 0 else SKILL_PERMIT.size())  # 不能是 0：0 是好几处「没有招」的默认值
	return cast


## 这一段真打到 t 了没有（被反击顶掉、被反射回去的不算）
static func _landed(rows: Array, u, t) -> bool:
	return rows.any(func(r): return r is Dictionary and str(r.get("type", "")) == "hit" and is_same(r.get("user"), u) and is_same(r.get("target"), t))


## base＝攻×系数×本招加成。通过率、承伤、防御、元素、状态脚本全走普通首领那条（XDamage.calculate → finish，在 horseman_strike 里算），
## 这里只乘骑士自己的：证道狂暴、元素重标
static func _strike(logic, u, t, skill: Dictionary, base: float, critical: bool) -> Dictionary:
	var f := fight(logic)
	if is_same(u, f.get("knight")):
		base *= enrage_mult(logic)  # 证道狂暴：只乘骑士本体（援军、小怪、混子小弟不乘）
	if SKILL_ELEMENTS and int(skill.get("damage", {}).get("elementId", 0)) > 0:
		base *= float(elem_calib_pct(f)) / 100.0
	var hp_before: float = float(t.hp) if t is XActor else 0.0
	var hit: Dictionary = logic.horseman_strike(u, t, skill, base, critical, cast_of(skill))
	if t is XActor and (float(t.hp) < hp_before or t.is_dead() or float(hit.hp_loss) >= hp_before):  # T1028：倒下又被不死之躯救起的也算受过伤
		f["no_damage"] = false
	return hit


## 我方每个「挨打后打回去」的入口都问这里：识破时反击几率 −33%，破产时反击失效（四骑士数值稿 v0.5 饥荒线两行）。
## 按这次行动里他挨那一下时的标记算：破产打完就摘、识破打完才挂，等收尾再看标记就错了（逆鳞之怒这类排队到收尾才打的）
static func counter_mult(logic, t) -> float:
	if not t is XActor or not active(logic):
		return 1.0
	return float(fight(logic).get("counter_now", {}).get(t, _counter_marks(logic, t)))


static func _counter_marks(logic, t) -> float:
	var m: Dictionary = fight(logic).get("marks", {}).get(t, {})
	if m.get("bankrupt", false):
		return 0.0
	return 1.0 - float(knight("famine").seen.counter_down) if int(m.get("seen", 0)) > 0 else 1.0


static func _lose_hp(logic, t, n: float, logs: Array, through_shield := false) -> void:
	if n <= 0.0 or not t.is_alive():
		return
	var before: float = t.hp
	var v: float = n if through_shield else float(t.absorb_shield(n))
	if through_shield:
		t.shield = 0.0
	t.hp = maxf(0.0, t.hp - v)
	t.refresh_resources()
	if t is XActor and (t.hp < before or t.is_dead()) and active(logic):
		fight(logic)["no_damage"] = false
	logs.append({"type": "regen", "target": t, "hp": before - t.hp, "views": logic.views([t])})
	if t.is_dead():
		logic._die(t)
		logs.append({"type": "collapse", "target": t, "views": logic.views([t])})


## 倒下的结算：援军倒下给莉co火花（号令），我方倒下记饥荒资历另算；骑士倒下时援军、小怪一起散去
static func _check_kills(logic, f: Dictionary) -> void:
	for e in f.adds:
		if e.is_dead() and not f.down.has(e):
			f.down[e] = true
			if str(f.line) == "war":
				f.sparks = int(f.sparks) + int(knight("war").sparks.rally)
			var mkey := minion_key_of(logic, e)
			if mkey != "" and f.knight.is_alive():
				f.minion_down[mkey] = int(logic.turn)  # 重混从倒下回合起算
				_say(f, "%s：「%s」" % [e.display_name(), {"A": "砖……砖碎了……", "B": "……阿嚏。", "C": "喇叭……给我留着……"}.get(mkey, "")])
	if f.knight.is_dead():
		for e in f.adds:
			if e.is_alive():
				e.hp = 0.0
				e.refresh_resources()
				logic._die(e)
				f.queue.append({"type": "collapse", "target": e, "views": logic.views([e])})


## 骑士这边掉完血统一收一次：倒下（援军号令、小怪散去）和转阶段。重复调不会多算（f.down、f.phase、f.layer 都只进不退）。
## 只有三处调：一次行动里所有反击、追击都打完（after_action）；公共事件与强制行动每停一次（BattleLogic._drive_events_body）；回合末持续掉血都跑完（BattleLogic.end_turn）
static func settle(logic) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	_check_kills(logic, f)
	_check_phase(logic, f)
	return take_logs(logic)


## 一次行动结束（BattleLogic.act 末尾，反击都打完之后）：打过混子的人 +1 不服，再统一收倒下和转阶段
static func after_action(logic, u) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	if str(f.line) == "plague" and u is XActor and bool(f.get("hit_knight", {}).get(u, false)):
		f.hit_knight.erase(u)
		_defiance(logic, f, u, int(knight("plague").defiance.get("per_add", 1)))
	var logs := settle(logic)
	var enemy_loss := (u is XEnemy) or bool(f.get("enemy_hit_pending", false))
	f["enemy_hit_pending"] = false
	_refresh_hp_snap(logic, f, enemy_loss)
	if str(f.line) == "war" and str(f.mode) == "survival" and not bool(f.survived):
		var full := int(data().survival.war_spark_full)
		if int(f.sparks) >= full:
			f.sparks = 0
			var again: Array = logic.alive(logic.enemies)
			for i in range(again.size() - 1, -1, -1):
				logic.current_order.push_front(again[i])
			_say(f, "火花满了：敌方全体再动！")
	logs.append_array(take_logs(logic))
	return logs


# ---- 挂钩（战斗外、别的模块里调） ----

## 疫病与证道狂暴的受治疗倍率。只在各治疗入口乘一次，持续扣血与已结算的派生回复不经这里。
static func heal_mult(logic, t) -> float:
	if not t is XActor or not active(logic):
		return 1.0
	var f := fight(logic)
	var mult := 1.0
	if f.marks.get(t, {}).get("plague", false):
		mult *= 1.0 - float(knight("plague").plague.heal_down)
	if str(f.line) == "plague" and enrage_mult(logic) > 1.0:
		mult *= float(zd_table().get("plague_enrage_heal", 0.5))
	return mult


## BattleLogic.execute_hp_damage：混子之盾累计、打混子的人记一笔；普通治疗在这里乘疫病倍率。
static func hp_damage(logic, u, t, value: float) -> float:
	if not active(logic):
		return value
	var f := fight(logic)
	if value > 0.0 and t is XActor and not (u is XActor):
		f["enemy_hit_pending"] = true
	if value > 0.0 and str(f.mode) == "survival" and is_same(t, f.knight):
		return minf(value, maxf(0.0, float(t.hp) - 1.0))  # 生存战：骑士生命锁住，打不完
	if value < 0.0 and t is XActor:
		var mult := heal_mult(logic, t)
		return minf(-1.0, value * mult) if mult > 0.0 and XTianqiCombat.HEAL_REC_UNIFY and XTianqiCombat.on(logic.state) else value * mult
	if value > 0.0 and is_same(t, f.knight) and str(f.line) == "plague" and u is XActor:
		if not f.has("hit_knight"):
			f.hit_knight = {}
		if not (bool(f.get("foe_turn", false)) or XTianqiQiling.striking or XTianqiWeaponRework.deriving or XTianqiWeakAffix.not_own_action(logic)):  # 法宝浸染器灵（T599）、紫霞溅射（T771）与弱者专属词条的派生、原生反击／反射打到混子：盾照扣，不记到出手者「这次行动打过混子」上（v0.3.1 第二节第 3 条）；T1031：骑士行动时（含收尾、公共事件）打回去的也一样
			f.hit_knight[u] = true
		_shield_hit(f, value, int(logic.turn))
	return value


## 七印追加伤（疫、判决、落星、溢出、处决，T793）：不经 execute_hp_damage 的额外扣血也认骑士机制：生存战锁血、混子之盾累计。
## 与 hp_damage 同口径，但不记「这次行动打过混子」（hit_knight，那是命中记账）；返回夹后的伤害
static func extra_loss(logic, t, value: float) -> float:
	if value <= 0.0 or not active(logic):
		return value
	var f := fight(logic)
	if not is_same(t, f.knight):
		return value
	if str(f.mode) == "survival":
		return minf(value, maxf(0.0, float(t.hp) - 1.0))
	if str(f.line) == "plague":
		_shield_hit(f, value, int(logic.turn))
	return value


## XTianqiCombat.damage_mult：打到骑士身上的倍率（混子自我修养减伤 11%，嘲讽在时再 −22%；混子小弟C·喇叭在场时嘲讽削伤改 −33%）
static func taken_mult(b) -> float:
	var logic = active_logic()
	if logic == null or not is_knight(logic, b):
		return 1.0
	var f := fight(logic)
	if str(f.line) != "plague":
		return 1.0
	var k := knight("plague")
	var taunt := float(k.taunt_reduce)
	if _minion_alive(logic, f, "C"):
		taunt = float(minion("C").get("taunt_reduce", taunt))
	return (1.0 - float(k.self_reduce)) * ((1.0 - taunt) if bool(f.taunt) else 1.0)


static func _minion_alive(_logic, f: Dictionary, mkey: String) -> bool:
	var keys: Array = f.get("minion_keys", [])
	var i := keys.find(mkey)
	return i >= 0 and i < f.adds.size() and f.adds[i].is_alive()


## BattleLogic.item_cri：勇者暴击免疫
static func crit_immune(dt) -> bool:
	var logic = active_logic()
	return logic != null and is_knight(logic, dt) and bool(knight(str(fight(logic).line)).get("crit_immune", false))


## BattleLogic.targets_for：混子嘲讽在时，我方打敌人的技能只能打混子
## 【口径 Kyo 11-15，#016 P3】混子嘲讽是**全体挑衅**：群攻也只能打混子、小怪打不到（与同线异化「挑衅者」只限单体不同，那条群攻不受限）。
## 二阶段小怪「不攻击、只传不服」，群攻清不掉，只有碎混子之盾那一回合能清——这是想要的设计，不改；设计稿四骑士数值稿已写明。
static func filter_targets(logic, a, list: Array) -> Array:
	if not taunting(logic, a, list):
		return list
	var f := fight(logic)
	var out := []
	var any_foe := false
	for t in list:
		if t is XEnemy:
			any_foe = true
		else:
			out.append(t)
	if any_foe:
		out.append(f.knight)
	return out


## 混子嘲讽这一次生效没有（我方行动、列表里有敌人、瘟疫骑士嘲讽中）：弱者专属词条看它让步，不看目标列表改没改（T018，小A 核 T015 契约漏洞 1）
static func taunting(logic, a, list: Array) -> bool:
	if not active(logic) or not a is XActor:
		return false
	var f := fight(logic)
	return str(f.line) == "plague" and bool(f.taunt) and f.knight.is_alive() and list.any(func(t): return t is XEnemy)


## XEnemy.add_state：骑士免疫停手的控制和即死（生命没归零时挂不上死亡）
static func blocks_state(e, id: int) -> bool:
	if e == null or e.horseman.is_empty() or not bool(e.horseman.get("knight", false)):
		return false
	if id == 1:
		return e.hp > 0.0
	return XEnemy.boss_control_state(id)


## XBattler.remove_state(1)：死期死去的人本场不能复活
static func blocks_revive(b) -> bool:
	var logic = active_logic()
	if logic == null or not b is XActor:
		return false
	var f := fight(logic)
	if str(f.get("line", "")) == "death" and str(f.get("mode", "")) == "shadow" and doom_people(logic).has(b):
		return true  # 35 层影子带本线终焉：死去的人本场不能复活
	return bool(mark_of(logic, b).get("no_revive", false))


## XResourceContext.gain：绝粮下我方 MP、TP 在战斗中不能恢复
static func starved(b, resource: String, amount: float) -> bool:
	if amount <= 0.0 or not resource in ["mp", "tp"] or not b is XActor:
		return false
	var logic = active_logic()
	return logic != null and str(fight(logic).line) == "famine" and logic.actors.has(b)


## XActor.param：疫病、病弱（全属性）、识破和破产（防御）、碎甲（最大生命）
static func actor_param(a, i: int, v: float) -> float:
	if _logic_ref == null:
		return v
	var logic = active_logic()
	if logic == null:
		return v
	var f := fight(logic)
	var m: Dictionary = f.marks.get(a, {})
	if m.is_empty():
		return v
	var mult := 1.0
	if m.get("plague", false):
		var k := knight("plague")
		var debuffs := debuff_count(f, m)
		mult *= (1.0 - float(f.plague_down)) * (1.0 - minf(float(k.frail.cap), XTianqiRewards.frail_per(a, float(k.frail.per)) * debuffs))  # 天启篇奖励：净印·清心
	if i == 3:
		if int(m.get("seen", 0)) > 0:
			mult *= 1.0 - float(knight("famine").seen.def_down)
		if m.get("bankrupt", false):
			mult *= 1.0 - float(knight("famine").bankrupt.def_down)
	if i == 5 and BANKRUPT_MDF and m.get("bankrupt", false):
		mult *= 1.0 - float(knight("famine").bankrupt.def_down)
	if i == 0 and float(m.get("mhp_down", 0.0)) > 0.0:
		mult *= 1.0 - float(m.mhp_down)
	return roundf(v * mult) if mult != 1.0 else v


## 病弱数的减益：疫病、不服、嘲讽（混子在场且嘲讽着）、识破、破产、灼烧、碎甲
static func debuff_count(f: Dictionary, m: Dictionary) -> int:
	var n := 0
	n += 1 if m.get("plague", false) else 0
	n += 1 if int(m.get("defiance", 0)) > 0 else 0
	n += 1 if str(f.line) == "plague" and bool(f.get("taunt", false)) else 0
	for k in ["seen", "burn", "shrapnel"]:
		n += 1 if int(m.get(k, 0)) > 0 else 0
	n += 1 if m.get("bankrupt", false) else 0
	return n


## 加属性后当场让缓存格变冷（同 alien_battle 的做法），FRESH_PARAM 关掉时不动
static func fresh_param(b) -> void:
	if FRESH_PARAM and b != null:
		b.param_refresh()


static func _flush_params(logic) -> void:
	for a in logic.actors:
		a.param_mark_dirty()


# ---- 战中「本场规则」条（T386 / K1b）：只读出口，零逻辑修改、零随机数；玩家可见文字照小A 文字审定稿（T387） ----

const WAR_FORMULAS := ["", "连珠爆竹", "碎甲弹片", "莉co特调", "引信已燃", "满天星火", "炮火连天"]
## 配方每层的一句效果（小A T386 核查报告文字复审定稿）
const WAR_FORMULA_BRIEF := ["", "多段爆竹轰击", "雷火弹附加碎甲，削减我方最大生命", "雷火弹伤害与暴击提升", "「漫天烟火」伤害提升", "「漫天烟火」段数 ×2",
	"每次行动火花 +3，援军伤害提升"]


static func battle_rules(logic) -> Array:
	if not active(logic):
		return []
	var f := fight(logic)
	var line := str(f.get("line", ""))
	var mode := str(f.get("mode", "body"))
	var turn := int(logic.turn)
	var M := XTianqiBattleRules.MINUS
	var zd := not zd_rule(f).is_empty()
	var out := []
	var base := {"line": line, "icon": int(XTianqiBattleRules.LINE_ICONS.get(line, 0)), "tone": "line", "priority": 20}
	var o := {}
	# ---- 各线共用：生存战、狂暴、证道再生 ----
	if mode == "survival":
		var full := int(data().survival.survive_turns)
		var rem := maxi(0, full - turn)
		o = base.duplicate()
		o.merge({"icon": 0, "tone": "gold", "badge": "生存战", "counter": "剩 %d 回合" % rem, "countdown": rem}, true)
		out.append(XTianqiBattleRules.entry("horsemen:survival:turns", "horsemen", "生存战", "骑士生命最低保留 1 点，无法击倒；撑过第 %d 回合即胜。" % full, o))
	var er := enrage_turn(f)
	if er > 0:
		o = base.duplicate()
		o["badge"] = "证道"
		var mult := enrage_mult(logic)
		if turn >= er:
			o.merge({"counter": "×%s" % XTianqiBalance._num_text(mult), "countdown": 0, "tone": "warn", "priority": 10}, true)
		else:
			var n := er - turn
			o.merge({"counter": XTianqiBattleRules.countdown_text(n), "countdown": n, "tone": "warn" if n <= 2 else "gold", "priority": 10 if n <= 1 else 20}, true)
		var mt := XTianqiBalance._num_text(maxf(2.0, mult))
		var text := "第 %d 回合起狂暴，骑士伤害大幅提升（×%s）" % [er, mt]
		text += "，且我方受到治疗减半。" if line == "plague" else "。"
		out.append(XTianqiBattleRules.entry("horsemen:%s:enrage" % line, "horsemen", "狂暴", text, o))
	var rr := zd_regen_rate(f)
	if rr > 0.0:
		o = base.duplicate()
		o.merge({"icon": 0, "tone": "gold", "priority": 40, "badge": "证道", "counter": "每回合 +%s" % _pct_text(rr)}, true)
		out.append(XTianqiBattleRules.entry("horsemen:%s:zd_regen" % line, "horsemen", "证道·再生", "每回合末回复最大生命 %s。" % _pct_text(rr), o))
	match line:
		"death":
			out.append_array(_death_rules(logic, f, mode, turn, zd, base))
		"war":
			out.append_array(_war_rules(logic, f, mode, turn, base))
		"famine":
			o = base.duplicate()
			o.merge({"counter": "禁回 MP／TP", "tone": "warn"}, true)
			out.append(XTianqiBattleRules.entry("horsemen:famine:starve", "horsemen", "绝粮", "本场我方魔法（MP）与 TP 均无法恢复。", o))
			o = base.duplicate()
			o.merge({"counter": "2 回合", "priority": 30}, true)
			out.append(XTianqiBattleRules.entry("horsemen:famine:seen", "horsemen", "识破",
				"被「题海战术」「上岸剑法」命中后，2 回合内物防 −22%，概率反击触发率 −33%（必定反击、反弹与魔法反射不受影响）。", o))
			if mode == "body":
				var k := knight("famine")
				var sen := int(f.get("seniority", 0))
				o = base.duplicate()
				o.merge({"counter": "%d 层" % sen, "value": float(sen), "max_value": float(k.seniority.lines[1])}, true)
				if bool(f.get("broke2", false)):
					var every := int(k.sword_rain.every)
					var rem := (every - turn % every) % every
					o.merge({"badge": "百亿剑雨", "tone": "warn", "detail_extra": "每 %d 回合施放「百亿剑雨」（%s）" % [every, XTianqiBattleRules.countdown_text(rem)]}, true)
				out.append(XTianqiBattleRules.entry("horsemen:famine:seniority", "horsemen", "资历",
					"每层技能伤害 +3%；满 5 层升至 +6% 并解锁「破产一剑」（受击时双防 −66% 且无法反击，反弹与魔法反射不受影响）；满 10 层全属性 +33% 并领悟「百亿剑雨」。", o))
			if not f.adds.is_empty():
				var n := 0
				for e in f.adds:
					if e.is_alive():
						n += 1
				o = base.duplicate()
				o.merge({"counter": "在场 %d 名" % n, "priority": 30}, true)
				out.append(XTianqiBattleRules.entry("horsemen:famine:devour", "horsemen", "结党",
					"行动前吞噬 1 名小怪 50% 生命，本次伤害 +33%；若吞噬致死，将再召唤 1 名并叠 1 层「资历」。", o))
		"plague":
			out.append_array(_plague_rules(logic, f, mode, turn, base))
	return out


static func _pct_text(v: float) -> String:
	var p := snappedf(v * 100.0, 0.1)
	return ("%d%%" % roundi(p)) if is_equal_approx(p, roundf(p)) else ("%s%%" % str(p))


static func _death_rules(logic, f: Dictionary, mode: String, turn: int, zd: bool, base: Dictionary) -> Array:
	var out := []
	var k := knight("death")
	var o := {}
	if mode == "shadow":
		o = base.duplicate()
		o.merge({"counter": "禁复活", "tone": "warn", "badge": "终焉"}, true)
		out.append(XTianqiBattleRules.entry("horsemen:death:shadow_no_revive", "horsemen", "死之终焉",
			"本场倒下的我方无法复活；奇数回合施放 %d 段「神圣剑」，偶数回合点名「死期」。" % int(data().shadow.holy_sword_hits), o))
		return out
	# 死期：照 _death_turn_start 的间隔算下一次（只读）
	var interval := int(k.doom.phase_interval) if int(f.phase) >= 3 else int(k.doom.interval)
	if mode == "survival":
		interval = int(data().survival.doom_interval)
	var zr := zd_doom(f)
	var every_from := int(zr.get("doom_every_from", 0))
	if every_from > 0 and turn + 1 >= every_from:
		interval = 1
	var marked := PackedStringArray()
	for a in doom_people(logic):
		if bool(f.marks.get(a, {}).get("doom", false)) and a.is_alive():
			marked.append(a.display_name())
	o = base.duplicate()
	var extra := PackedStringArray()
	if not marked.is_empty():
		o.merge({"counter": "本回合末", "countdown": 0, "tone": "warn", "priority": 10}, true)
		extra.append("当前点名：%s（换至助力位仍生效）" % "、".join(marked))
	else:
		var rem := maxi(1, int(f.doom_last) + interval - turn)
		o.merge({"counter": XTianqiBattleRules.countdown_text(rem), "countdown": rem, "tone": "warn" if rem <= 1 else "line", "priority": 10 if rem <= 1 else 20}, true)
	if not zr.is_empty() and (bool(zr.get("doom_from_last", false)) or every_from > 0):
		o["badge"] = "证道"
		extra.append("证道：从末位倒序点名，第 %d 回合起每回合点名。" % every_from)
	o["detail_extra"] = "\n".join(extra)
	var dtext := "每回合开始点名 1 人" if interval <= 1 else "每 %d 回合点名 1 人" % interval
	out.append(XTianqiBattleRules.entry("horsemen:death:doom", "horsemen", "死期", dtext + "，回合末必死且本场无法复活（换至助力位仍生效）。", o))
	# 神圣剑
	var every := int(k.holy_sword.every)
	var srem := (every - turn % every) % every if turn > 0 else every  # 开战第 0 回合：第一次在第 every 回合
	o = base.duplicate()
	var hits := maxi(1, int(f.get("unique", 0)))
	o.merge({"countdown": srem, "counter": "%s · %d 段" % [XTianqiBattleRules.countdown_text(srem), hits], "tone": "warn" if srem <= 1 else "line", "priority": 10 if srem <= 1 else 20}, true)
	var st = f.get("sword_target")
	if srem == 1 and st != null and is_instance_valid(st) and st.is_alive():
		o["detail_extra"] = "剑锋指向：%s" % st.display_name()
	out.append(XTianqiBattleRules.entry("horsemen:death:holy_sword", "horsemen", "神圣剑", "每 %d 回合发动多段斩击（当前 %d 段，按已施放的不同技能数计）。" % [every, hits], o))
	# 终末（第 3 阶段起，本体战）
	if mode == "body" and int(f.phase) >= 3:
		var full := int(k.finale.full)
		var fin := int(f.get("finale", 0))
		o = base.duplicate()
		o.merge({"counter": "%d / %d" % [fin, full], "value": float(fin), "max_value": float(full), "countdown": full - fin,
			"tone": "warn" if full - fin <= 1 else "line", "priority": 10 if full - fin <= 1 else 20}, true)
		out.append(XTianqiBattleRules.entry("horsemen:death:finale", "horsemen", "终末", "第 3 阶段起每回合末叠 1 层，满 %d 层施放全体终结「现在一切结束了」。" % full, o))
	# 骑士队长（变身后）
	if bool(f.get("captain", false)):
		o = base.duplicate()
		o.merge({"counter": "禁逃跑", "badge": "已变身", "priority": 30}, true)
		out.append(XTianqiBattleRules.entry("horsemen:death:captain", "horsemen", "骑士队长", "本场逃跑必定失败；物攻、物防各 +%s，且免疫暴击。" % _pct_text(float(k.captain)), o))
	return out


static func _war_rules(logic, f: Dictionary, mode: String, turn: int, base: Dictionary) -> Array:
	var out := []
	var k := knight("war")
	var r: Dictionary = k.reinforce
	var o := base.duplicate()
	var rem := -1
	if mode == "survival":
		for w in data().survival.war_waves:
			if int(w) > turn:
				rem = int(w) - turn
				break
	else:
		var ev := int(r.every)
		rem = ev - posmod(turn - 1, ev)
	var alive := 0
	for e in f.adds:
		if e.is_alive():
			alive += 1
	var extra := war_extra_actions(logic)
	o["detail_extra"] = "在场援军：%d / %d（骑士额外行动 +%d）" % [alive, int(r.max_adds), extra]
	if rem > 0:
		o.merge({"counter": XTianqiBattleRules.countdown_text(rem), "countdown": rem, "tone": "warn" if rem <= 1 else "line", "priority": 10 if rem <= 1 else 20}, true)
	else:
		o["counter"] = "%d / %d" % [alive, int(r.max_adds)]
	var text := "第 1、3、5 回合召唤援军；每有 2 名援军在场，骑士额外行动 +1。" if mode == "survival" else \
		"每 %d 回合增援 %d 名（场上上限 %d 名）；每有 2 名援军在场，骑士额外行动 +1。" % [int(r.every), int(r.per_wave), int(r.max_adds)]
	out.append(XTianqiBattleRules.entry("horsemen:war:reinforce", "horsemen", "兵临", text, o))
	if mode == "body":
		var layer := clampi(int(f.get("layer", 1)), 1, 6)
		o = base.duplicate()
		o.merge({"counter": "%d 层" % layer, "tone": "warn" if layer >= 5 else "line",
			"detail_extra": "当前火花：%d / %d · 火元素伤害 +%s" % [int(f.get("sparks", 0)), int(k.sparks.full), _pct_text(float(f.get("fire_up", 0.0)))]}, true)
		out.append(XTianqiBattleRules.entry("horsemen:war:layer", "horsemen", "配方", "当前配方「%s」（第 %d 层）：%s。" % [WAR_FORMULAS[layer], layer, WAR_FORMULA_BRIEF[layer]], o))
	elif mode == "survival":
		var full := int(data().survival.war_spark_full)
		var sp := int(f.get("sparks", 0))
		o = base.duplicate()
		o.merge({"counter": "%d / %d" % [sp, full], "value": float(sp), "max_value": float(full), "tone": "warn" if sp >= full - 3 else "line"}, true)
		out.append(XTianqiBattleRules.entry("horsemen:war:survival_sparks", "horsemen", "火花", "骑士与援军积满 %d 点火花时，敌方全体再次行动 1 次。" % full, o))
	return out


static func _plague_rules(logic, f: Dictionary, mode: String, turn: int, base: Dictionary) -> Array:
	var out := []
	var k := knight("plague")
	var p: Dictionary = k.plague
	var M := XTianqiBattleRules.MINUS
	var o := base.duplicate()
	o.merge({"counter": "%s%s" % [M, _pct_text(float(f.get("plague_down", 0.0)))], "tone": "warn"}, true)
	out.append(XTianqiBattleRules.entry("horsemen:plague:plague", "horsemen", "疫病",
		"全体染疫：每回合末失去最大生命 %s，受疗 %s%s，并有概率混乱；全属性初始 %s%s，每回合再降 %s（上限 %s%s）。" % [
			_pct_text(float(p.dot)), M, _pct_text(float(p.heal_down)), M, _pct_text(float(p.down_start)), _pct_text(float(p.down_per)), M, _pct_text(float(p.down_cap))], o))
	# 混子之盾／嘲讽
	o = base.duplicate()
	var name := "混子之盾"
	var text := ""
	var bt := int(f.get("broken_turn", -1))
	if bt >= 0 and turn == bt + 1:
		name = "盾碎"
		o.merge({"counter": "可攻小弟", "tone": "buff", "priority": 10}, true)
		text = "护盾已碎，本回合嘲讽失效，可直接清除小弟。"
	elif bt >= 0:
		name = "盾碎"
		o.merge({"counter": "下回合", "countdown": 1, "tone": "buff", "priority": 10}, true)
		text = "护盾已碎，下回合嘲讽失效，可直接清除小弟。"
	elif bool(f.get("shield_open", false)):
		var sk: Dictionary = k.shield
		var rate := float(sk.break3 if int(f.phase) >= 3 else sk.break) * XTianqiPlagueLine.shield_need_mult()
		var need := float(f.knight.mhp) * rate
		var acc := float(f.get("shield_acc", 0.0))
		o.merge({"counter": "%d%%" % roundi(100.0 * acc / maxf(1.0, need)), "value": acc, "max_value": need}, true)
		if int(f.phase) >= 3:
			o["badge"] = "第 3 阶段"
		text = "全体嘲讽中，只能攻击混子；累计造成其最大生命 %s 伤害可碎盾，下回合解除嘲讽。" % _pct_text(rate)
	else:
		o["counter"] = "嘲讽中"
		text = "全体嘲讽中，我方只能攻击混子；小弟在场时混子承伤降低。"
	if bool(f.get("taunt", true)) or bt >= 0:
		out.append(XTianqiBattleRules.entry("horsemen:plague:shield", "horsemen", name, text, o))
	# 不服
	var dk: Dictionary = k.defiance
	var top := 0
	var parts := PackedStringArray()
	for a in logic.actors:
		var n := int(f.marks.get(a, {}).get("defiance", 0))
		if n > 0:
			top = maxi(top, n)
			parts.append("%s %d" % [a.display_name(), n])
	o = base.duplicate()
	o.merge({"counter": "最高 %d / %d" % [top, int(dk.full)], "tone": "warn" if top >= int(dk.full) - 2 else "line", "priority": 30}, true)
	if not parts.is_empty():
		o["detail_extra"] = "当前「不服」：%s" % "、".join(parts)
	out.append(XTianqiBattleRules.entry("horsemen:plague:defiance", "horsemen", "不服",
		"攻击混子或遭小弟起哄会叠加「不服」，满 %d 层陷入混乱并向随机队友传染 %d 层。" % [int(dk.full), int(dk.pass)], o))
	return out
