class_name XZhenqi
extends RefCounted
## 真气（installNativeZhenqiRuntime，CodexZhenqi）第一批：积累、境界、加成值、提示。参照 mv_oracle/zhenqi_probe.cjs → generated/oracle/zhenqi.json
## （tests/xiyou_zhenqi 逐项比）。
## - 每个角色一份 XActor.zhenqi = {qi, firsts, realm, pending, daofa, spec}（同原版 actor._codexZhenqi），随存档；旧档缺省为新角色的初值。
## - 来源（只在战斗胜利结算时记一次，规则层：BattleLogic.grant 调 on_victory）：
##   溢出再动——OTB 首回合排序时追加次数超过 4 的部分每次 1 点（note_overflow），每场每人最多 10；
##   守层者（GUARDIANS 敌群→楼层）——每条路线每层首通 10×层×路线系数，每次胜利再 3×层×系数；
##   非守层者敌群里有 Boss——bossReward(层, 系数)，层取守层者层、本图楼层或修行进度层。只有活着的出战成员得。
## - 加成 rate = √(1＋真气÷10)，境界 9（真仙）起每级再 ×1.1。西游档把真气与天道合算加成的 1/100
##   计入我方对敌伤害（growthMultiplier），修行页与闭关页同步显示。APPLY_TO_DAMAGE 关闭时对敌伤害倍率恢复为 1。
## - 第二批（文件后半）：闭关菜单节点、瓶颈之战、突破、突破奖励与道法、灵根降服、奖励技能数值（参照 zhenqi_probe「break.*」，tests/xiyou_zhenqi_break）。
## - 第三批：道法的运行时钩子（连击、分神、金身、护法减伤与掩护、灵台保留 TP、破甲 2705、元婴护体，接在 XBattler／XActor／BattleLogic）、
##   神兵试炼（weapon 页、_pendingScale）、降服时含没出场的隐藏成员（troop_members）。参照 zhenqi_probe「daofa.*」「weapon.*」「hidden.*」
##  （tests/xiyou_zhenqi_daofa）。金身的护盾加成 shield_effect_bonus 由 XBattler.shield_effect_bonus（ShieldSystem）调用。
##   天道使者旧档回退不移植（重制版不读 MV 存档）。

const DIV := 10.0
const OVERFLOW_CAP := 10
const COEF := {"first": 10, "guardian": 3, "boss": 3}
const ROUTES := [
	{"key": "normal", "name": "普通", "coef": 1}, {"key": "hard", "name": "困难", "coef": 2}, {"key": "hell", "name": "地狱", "coef": 3},
	{"key": "calamity", "name": "天灾", "coef": 5}, {"key": "doom", "name": "灭世", "coef": 8}, {"key": "primordial", "name": "洪荒", "coef": 13}]
const GUARDIANS := {4: 1, 5: 2, 8: 3, 22: 4, 28: 5, 245: 5, 39: 6, 52: 7, 53: 8, 67: 9, 69: 10, 109: 11, 110: 12, 111: 13, 118: 14, 138: 15, 172: 16,
	173: 17, 174: 18, 333: 19, 456: 20, 457: 21, 458: 22, 459: 23, 460: 24, 461: 25, 462: 26, 463: 27, 464: 28, 465: 29, 466: 30, 467: 31, 468: 32, 469: 33}
## 替身守层者（O-657，T466）：13～30 层守层者事件按开局教派换敌群——天道使者雕像（开关 2302）、攻击引路人（2303）
## 打【求道者】748～765，轮回归来（2307）打【我们联合】798～814（26 层仍是 761）。原版 GUARDIANS 不认它们，非求道者雕像的玩家
## 13～30 层不记首通、只给 Boss 奖励（T464 查清）。这里另起一张表，只在 battle_setup 给真气认层（battle.standInFloor），
## 不并进 GUARDIANS（天启篇掉落 tianqi_drop、心魔／神兵试炼取守层者、星爆书礼都读它或 guardianFloor，口径不变）。
const STAND_IN_GUARDIANS := {748: 13, 749: 14, 750: 15, 751: 16, 752: 17, 753: 18, 754: 19, 755: 20, 756: 21, 757: 22, 758: 23, 759: 24,
	760: 25, 761: 26, 762: 27, 763: 28, 764: 29, 765: 30, 798: 13, 799: 14, 800: 15, 801: 16, 802: 17, 803: 18, 804: 19, 805: 20,
	806: 21, 807: 22, 808: 23, 809: 24, 810: 25, 811: 27, 812: 28, 813: 29, 814: 30}
## 替身守层者的教派开关（任一开着＝这局 13～30 层打替身）
const STAND_IN_SECT_SWITCHES := [2302, 2303, 2307]
## 回退：STAND_IN_FIRSTS = false 回到原版（替身只给 Boss 奖励、不记首通，读档也不补发）
static var STAND_IN_FIRSTS := true
## 读档补发只跑一次的标记（flags 键；本局打过一场替身守层者时也记上，表示首通已在实时记，不再补）
const STAND_IN_MARK := "zqStandInFirsts"
const STAND_IN_FLOORS := [13, 30]
## 读档补发攒下的提示（进地图时放，map_start）
static var _pending_notice: Array = []
## 测试看：最近一次读档补发的明细 {actor_id: 补的点数}
static var last_backfill := {}
const REALMS := [
	{"name": "炼气", "need": 0, "world": "人界"},
	{"name": "筑基", "need": 600, "world": "人界", "trial": "心魔", "scale": 1, "choice": {"split": 30}},
	{"name": "结丹", "need": 2500, "world": "人界", "trial": "心魔", "scale": 1, "fixed": "jindan", "choice": {"split": 50}},
	{"name": "元婴", "need": 6000, "world": "人界", "trial": "心魔", "scale": 1, "fixed": "yuanying", "choice": {"split": 70}},
	{"name": "化神", "need": 18000, "world": "人界", "trial": "心魔", "scale": 1, "choice": {"split": 99}},
	{"name": "炼虚", "need": 36000, "world": "灵界", "trial": "心魔", "scale": 2, "fixed": "lianxu", "choice": {"all": 333}},
	{"name": "合体", "need": 66000, "world": "灵界", "trial": "心魔", "scale": 2, "choice": {"all": 333}},
	{"name": "大乘", "need": 88000, "world": "灵界", "trial": "心魔", "scale": 2, "fixed": "dacheng", "choice": {"all": 500}},
	{"name": "渡劫", "need": 111000, "world": "灵界", "trial": "天劫", "scale": 3, "fixed": "dujie", "choice": {"all": 666}},
	{"name": "真仙", "need": 150000, "world": "仙界", "trial": "天劫", "scale": 5, "fixed": "xianyuan", "choice": {"all": 1000}},
	{"name": "金仙", "need": 222000, "world": "仙界", "trial": "天劫", "scale": 8, "fixed": "xianyuan", "choice": {"all": 1000}},
	{"name": "太乙", "need": 300000, "world": "仙界", "trial": "天劫", "scale": 13, "fixed": "xianyuan", "choice": {"all": 1000}},
	{"name": "大罗", "need": 388000, "world": "仙界", "trial": "天劫", "scale": 21, "fixed": "xianyuan", "choice": {"all": 1000}},
	{"name": "道祖", "need": 500000, "world": "仙界", "trial": "天劫", "scale": 34, "fixed": "xianyuan", "choice": {"all": 1000}}]
const TRIAL_TROOP := {"心魔": 901, "天劫": 823}
const HEART_TROOP := {1: 770}
const LINGGEN_ELEMENTS := [1, 2, 3, 4, 5, 6, 7, 8, 9]
const DAOFA := ["lianji", "fenshen", "lingtai", "benming", "linggen", "huichun", "jinshen", "pojia", "hufa"]
const DAOFA_NAME := {"lianji": "连击", "fenshen": "分神", "lingtai": "灵台", "benming": "本命兵", "linggen": "灵根", "huichun": "回春", "jinshen": "金身", "pojia": "破甲", "hufa": "护法"}
const COMP_ANCHORS := [[12, 1.0], [21, 15.0], [33, 111.0]]
const SUB3 := ["初期", "中期", "后期"]
const CN := "零一二三四五六七八九十"
## 西游档真气×天道加成接回伤害链（T463，Kyo 11-24 D283：合算 1 + (rate × comp - 1) / 100）。
## 仅西游档（not XTianqi.active(s)）生效，天启篇零改动；false＝回退为不乘进伤害、修行页与闭关页照原版显示。
static var APPLY_TO_DAMAGE := true
const DAMAGE_SCALE := 0.01
## 神兵试炼：没有 <CodexZhenqi: weapon N> 标签时按敌人编号认的神兵 Boss（Z.WEAPON_BOSS）；对手强度＝修行进度层守层者 ×2
const WEAPON_BOSS := {20: 11, 40: 2, 51: 5, 52: 2, 419: 2, 420: 2, 421: 2, 655: 4, 664: 9, 667: 4}
const WEAPON_TRIAL_SCALE := 2
## 真气 v0.45 五条（换源跟到 v0.62.12，O-310·真气 v0.45）：神兵试炼每类一位、分页；试炼不给真气、经验金钱为 0；
## 指定道法分页并保留掷出结果；灵根新备注 <CodexZhenqiLinggen>。false＝回到 v0.28 行为（文件末尾 _v028 各函数）
static var V045 := true
## 破甲·真气（道法「破甲」passiveATKST2705）
const POJIA_STATE := 2705

## 本场战斗（BattleManager.setup 时的 Z._battle 与 Z._ovf）；不存档，换档清空
static var battle := {}
## 天启篇烙印存在这份数据里的三个键（XTianqiBrand；from_save 只保留、不新建）
const BRAND_KEYS := ["brand", "brand_carved", "brand_realm"]


# ---- 数据 ----
static func default_data() -> Dictionary:
	return {"qi": 0, "firsts": {}, "realm": 0, "pending": [], "daofa": {}, "spec": {}}


## Z.data：没有就建初值（原版 migrate 只回收 MV 旧档的 _actionDMG 与补发楼层，重制版新档为空操作）
static func data(a: XActor) -> Dictionary:
	if a.zhenqi.is_empty():
		a.zhenqi = default_data()
	return a.zhenqi


## 读档：缺项给默认值，数字统一为整数
static func from_save(d) -> Dictionary:
	var out := default_data()
	if d is Dictionary:
		out.qi = int(d.get("qi", 0))
		out.realm = int(d.get("realm", 0))
		for k in d.get("firsts", {}):
			out.firsts[str(k)] = 1
		out.pending = Array(d.get("pending", [])).map(func(x): return int(x))
		for k in d.get("daofa", {}):
			out.daofa[str(k)] = int(d.daofa[k])
		out.spec = d.get("spec", {}) if d.get("spec", {}) is Dictionary else {}
		if d.get("daofaStages") is Dictionary:
			out.daofaStages = {}
			for k in d.daofaStages:
				out.daofaStages[str(k)] = int(d.daofaStages[k])
		# v0.45 指定道法：本境界掷出的道法（与灵根／本命兵的随机项）在选定前随存档保留，返回不重掷
		var roll = d.get("pendingDaofaRoll")
		if roll is Dictionary and roll.has("realm") and roll.has("key"):
			out.pendingDaofaRoll = {"realm": int(roll.realm), "key": str(roll.key)}
			if roll.get("random") != null:
				out.pendingDaofaRoll.random = int(roll.random)
		# 天启篇烙印（XTianqiBrand，T117）：只在读进来的数据里本来就有时原样留，不新建（西游档读出来再存回去逐字节不变）
		for k in BRAND_KEYS:
			if d.has(k) and (d[k] is int or d[k] is float):  # 坏档塞了别的类型：不认（原样丢弃，不报错）
				out[k] = int(d[k])
		# 天启篇境支（XTianqiBrandRealm，T514）：同上只在本来就有时留；键、值一律转字符串
		if d.get(XTianqiBrandRealm.KEY) is Dictionary:
			var bb := {}
			for k in d[XTianqiBrandRealm.KEY]:
				bb[str(k)] = str(d[XTianqiBrandRealm.KEY][k])
			out[XTianqiBrandRealm.KEY] = bb
		# 天启篇 3C 道法（XTianqiBrandRealm，T681）：钉住的道法候选与灵台结转 TP，只在本来就有时原样留（西游档零改动）
		var droll = d.get(XTianqiBrandRealm.DAOFA_ROLL_KEY)
		if droll is Dictionary and droll.has("realm") and droll.get("choices") is Array:
			var ch := []
			for c in droll.choices:
				ch.append(str(c))
			var rs := {}
			if droll.get("random_spec") is Dictionary:
				for rk in droll.random_spec:
					rs[str(rk)] = int(droll.random_spec[rk])
			out[XTianqiBrandRealm.DAOFA_ROLL_KEY] = {"realm": int(droll.realm), "choices": ch, "random_spec": rs}
		if d.has(XTianqiBrandRealm.DAOFA_TP_KEY) and (d[XTianqiBrandRealm.DAOFA_TP_KEY] is int or d[XTianqiBrandRealm.DAOFA_TP_KEY] is float):
			out[XTianqiBrandRealm.DAOFA_TP_KEY] = int(d[XTianqiBrandRealm.DAOFA_TP_KEY])
		# 天启篇符文之语生效槽位（XTianqiRunewords）：只在读进来的数据里本来就有时原样留（西游档零改动）
		if d.has(XTianqiRunewords.ZHENQI_SLOT_KEY) and (d[XTianqiRunewords.ZHENQI_SLOT_KEY] is int or d[XTianqiRunewords.ZHENQI_SLOT_KEY] is float):
			out[XTianqiRunewords.ZHENQI_SLOT_KEY] = int(d[XTianqiRunewords.ZHENQI_SLOT_KEY])
	return out


# ---- 路线、楼层 ----
static func route(s: XState) -> Dictionary:
	var tq := XTianqiTrim.route(s)  # 天启篇：按吸收的旧路线取系数（O-412），名字用五档档名
	if not tq.is_empty():
		var coef := int(tq.get("zhenqi_coef", 1))
		var base: Dictionary = ROUTES[0]
		for r in ROUTES:
			if int(r.coef) <= coef:
				base = r  # 系数相同的旧路线（comp_for、首通记录按它的 key）
		var out := base.duplicate()
		out.name = str(XTianqi.difficulty(str(s.flags.tianqi.get("difficulty", ""))).get("name", base.name))
		return out
	if s.switch(2483) or s.switch(2463):
		return ROUTES[5]
	if s.switch(2487) or s.switch(2462):
		return ROUTES[4]
	if s.switch(2489) or s.switch(2461):
		return ROUTES[3]
	if s.switch(2494):
		return ROUTES[2]
	if s.switch(2500):
		return ROUTES[1]
	return ROUTES[0]


static func progress_floor(s: XState) -> int:
	return clampi(int(s.variable(20)) - 1, 0, 33)


## parseFloor：「N层」阿拉伯数字或「一～三十几层」中文数字
static func parse_floor(text: String) -> int:
	var m := RegEx.create_from_string("(\\d+)\\s*层").search(text)
	if m:
		return int(m.get_string(1))
	m = RegEx.create_from_string("([一二三四五六七八九十]+)层").search(text)
	if m == null:
		return 0
	var t := m.get_string(1)
	if not t.contains("十"):
		return CN.find(t)
	var p := t.split("十")
	return (CN.find(p[0]) if p[0] != "" else 1) * 10 + (CN.find(p[1]) if p.size() > 1 and p[1] != "" else 0)


## Z.mapFloor：MapInfos 的地图名，其次地图显示名
static func map_floor(map_id: int) -> int:
	var run := XTianqiSummit.floor_on(map_id)  # 34～36 层和开场生存战的借图（T1016），同 XDungeon.map_floor
	if run >= 0:
		return run
	var fixed := XTianqiEnemyLine.fixed_floor(map_id)  # 启封的固定层表（D509，T928），同 XDungeon.map_floor
	if fixed > 0:
		return fixed
	var info := XDB.rec("MapInfos", map_id)
	var f := parse_floor(str(info.get("name", "")))
	# 显示名只在已转换的地图里有（切片外与地图号 0 不读，免得 XDB 报读取失败）
	if f == 0 and map_id > 0 and FileAccess.file_exists(XDB.BASE + "maps/Map%03d.json" % map_id):
		f = parse_floor(str(XDB.map(map_id).get("displayName", "")))
	return f


static func allowed_realm(s: XState) -> int:
	var f := progress_floor(s)
	return REALMS.size() - 1 if f >= 33 else mini(6, f / 5)


static func required_floor(realm: int) -> int:
	return 0 if realm <= 0 else (realm * 5 if realm <= 6 else 33)


static func major_by_qi(qi: float) -> int:
	for i in range(REALMS.size() - 1, 0, -1):
		if qi >= REALMS[i].need:
			return i
	return 0


# ---- 加成与境界 ----
static func rate(a: XActor) -> float:
	var d := data(a)
	var x := sqrt(1.0 + float(d.qi) / DIV)
	for i in range(9, mini(int(d.realm), REALMS.size() - 1) + 1):
		x *= 1.1
	return x


static func gate(s: XState, a: XActor) -> Dictionary:
	var d := data(a)
	var i := int(d.realm) + 1
	var req := required_floor(i)
	var ok := i < REALMS.size()
	return {"required": req, "passed": progress_floor(s), "unlocked": ok and progress_floor(s) >= req,
		"ready": ok and int(d.qi) >= int(REALMS[i].need)}


static func cn_num(n: int) -> String:
	if n <= 10:
		return "十" if n == 10 else CN[n]
	if n < 20:
		return "十" + CN[n - 10]
	return CN[n / 10] + "十" + (CN[n % 10] if n % 10 else "")


## Z.state：境界名（炼气 1～13 层、其余初期／中期／后期、到下一境门槛未突破为「大圆满」、道祖每 10 万一重）、加成、门槛
static func state_of(s: XState, a: XActor) -> Dictionary:
	var d := data(a)
	var i := int(d.realm)
	var qi := int(d.qi)
	var capped := major_by_qi(qi) > i
	var name := ""
	if i == REALMS.size() - 1:
		name = "道祖" + cn_num(mini(floori((qi - int(REALMS[i].need)) / 100000.0) + 1, 99)) + "重"
	elif capped:
		name = REALMS[i].name + "大圆满"
	else:
		var lo := float(REALMS[i].need)
		var hi := float(REALMS[i + 1].need)
		var n := 13 if i == 0 else 3
		var k := mini(n - 1, floori((qi - lo) / (hi - lo) * n))
		name = REALMS[i].name + (cn_num(k + 1) + "层" if i == 0 else SUB3[k])
	var next = REALMS[i + 1] if i < REALMS.size() - 1 else null
	var g := gate(s, a)
	return {"name": name, "realm": i, "world": REALMS[i].world, "qi": qi, "rate": rate(a), "capped": capped,
		"next": next.name if next else null, "need": maxi(0, int(next.need) - qi) if next else 0, "pending": d.pending.size(),
		"gate": g, "canBreak": capped and g.unlocked}


static func describe(s: XState, a: XActor) -> String:
	var st := state_of(s, a)
	var shown := display_rate(s, a)
	return "%s %s ×%.1f" % [st.world, st.name, shown]


# ---- 天道补偿与 Boss 奖励 ----
static func comp_for(route_key: String, floor: int) -> float:
	var coef := 1.0
	for r in ROUTES:
		if r.key == route_key:
			coef = float(r.coef)
	var pts := COMP_ANCHORS.map(func(p): return [p[0], pow(p[1], coef / 13.0)])
	if floor <= pts[0][0]:
		return pts[0][1]
	for i in range(1, pts.size()):
		if floor <= pts[i][0]:
			var a: Array = pts[i - 1]
			var b: Array = pts[i]
			var t := float(floor - a[0]) / float(b[0] - a[0])
			return exp(log(a[1]) + (log(b[1]) - log(a[1])) * t)
	return pts[pts.size() - 1][1]


## 加成部分取原版 1/100：1 + (原倍率 - 1) / 100（原倍率 ≤ 1 时保持不变；Kyo 11-24 D283）
static func scale_bonus(orig: float) -> float:
	if orig <= 1.0:
		return orig
	return 1.0 + (orig - 1.0) * DAMAGE_SCALE


## 真气×天道在指定路线与楼层的合算实际倍率（T463，Kyo 11-24 D283）：
## 仅西游档（not XTianqi.active(s)）且 APPLY_TO_DAMAGE 开启时生效，天启篇与关开关恒返回 1.0。
static func combined_mult(a: XActor, route_key: String, floor_n: int, s: XState = null) -> float:
	var st := s if s != null else XState.current
	if not APPLY_TO_DAMAGE or st == null or XTianqi.active(st):
		return 1.0
	var prod := rate(a) * comp_for(route_key, floor_n)
	return scale_bonus(prod) if prod > 0.0 else 1.0


## 无天道补偿（comp=1）时的实际生效真气倍率；关开关或天启篇返回 1.0。
static func effective_rate(a: XActor, s: XState = null) -> float:
	var st := s if s != null else XState.current
	if not APPLY_TO_DAMAGE or st == null or XTianqi.active(st):
		return 1.0
	return scale_bonus(rate(a))


## 界面显示用单真气倍率：APPLY_TO_DAMAGE 开启（西游档）显示实际生效 1+(rate-1)/100；关闭时照原版 rate（兼容参照测试）。
static func display_rate(s: XState, a: XActor) -> float:
	if APPLY_TO_DAMAGE and s != null and not XTianqi.active(s):
		return scale_bonus(rate(a))
	return rate(a)


## 本场战斗的原版天道补偿（battle_setup 已算入 battle.comp；非战斗态为 1.0）
static func battle_comp() -> float:
	return float(battle.get("comp", 1.0)) if not battle.is_empty() else 1.0


## 接入伤害链（XDamage._calculate 的 growthMultiplier，Kyo 11-24 D283 合算）：
## 仅西游档（XState.current != null 且非天启篇）、我方打敌人、非参考预览时生效。
static func damage_mult(a: XBattler, b: XBattler, options := {}) -> float:
	if not APPLY_TO_DAMAGE or bool(options.get("reference", false)):
		return 1.0
	if not (a is XActor) or not (b is XEnemy):
		return 1.0
	var s := XState.current
	if s == null or XTianqi.active(s):
		return 1.0
	var prod := rate(a as XActor) * battle_comp()
	return scale_bonus(prod) if prod > 0.0 else 1.0


## Z.bossReward：1～15 层保留 1/3，16～25 层 1/2，26 层起 2/3；JS Math.round
static func boss_reward(f: int, c: int) -> int:
	var r := 1.0 / 3.0 if f <= 15 else (0.5 if f <= 25 else 2.0 / 3.0)
	return _js_round(float(COEF.boss) * f * c * r)


# ---- Boss 判定（CodexBossDifficulty.isBoss 的 bossId，再加名字标记）----
static var _mog_boss := {}
const BOSS_TAGS: PackedStringArray = ["首领", "守层者", "守护者", "被封印者", "未知存在", "超级Boos", "超级Boss", "霸主", "前所未见", "终焉恐惧", "神兵"]


static func is_boss_enemy(e: XEnemy) -> bool:
	if _mog_boss.is_empty():
		var p := XDB.plugin("MOG_BossHP")
		for k in p:
			if RegEx.create_from_string("^boss-\\d+$").search(str(k)) and str(p[k]).is_valid_int():
				_mog_boss[int(p[k])] = true
		_mog_boss[-1] = true
	var d := e.data()
	if _mog_boss.has(int(d.get("id", 0))):
		return true
	if RegEx.create_from_string("(?i)<boss(?:\\s*:[^>]*)?\\s*>|BOSS级怪物").search(str(d.get("note", ""))):
		return true
	return RegEx.create_from_string("【(" + "|".join(BOSS_TAGS) + ")】").search(str(d.get("name", ""))) != null


# ---- 战斗钩子（BattleLogic 调用）----
## BattleManager.setup：记本场路线、守层者层、楼层与天道补偿，清溢出计数
static func battle_setup(s: XState, troop_id: int) -> void:
	var trial := pending_trial
	var scaled := pending_scale
	pending_trial = {}
	pending_scale = {}
	if not trial.is_empty() and int(trial.troopId) != troop_id:
		trial = {}
	if not scaled.is_empty() and int(scaled.troopId) != troop_id:
		scaled = {}
	var r := route(s)
	var gf := int(GUARDIANS.get(troop_id, 0))
	var f := gf
	if f == 0 and not trial.is_empty():
		f = int(trial.ref.floor)
	if f == 0:
		f = map_floor(s.map_id)
	if f == 0:
		f = progress_floor(s)
	if not scaled.is_empty():
		f = int(scaled.ref.floor)
	var sf := 0
	if STAND_IN_FIRSTS and gf == 0 and trial.is_empty() and scaled.is_empty() and not XTianqi.active(s):  # 天启篇不认（真气由烙印取代）
		sf = int(STAND_IN_GUARDIANS.get(troop_id, 0))
		if sf > 0:
			f = sf
			s.flags[STAND_IN_MARK] = 1  # 首通从此实时记：以后读这份档不再补发
	battle = {"troopId": troop_id, "trial": trial, "scaled": scaled, "route": r, "guardianFloor": 0 if not trial.is_empty() else gf, "standInFloor": sf, "floor": f, "comp": comp_for(r.key, f), "ovf": {}}
	var xmas_floor := XXmasTrial.compensation_floor(s, troop_id)
	if xmas_floor > 0:
		battle["xmas_reward_floor"] = f  # 活动普通胜场的真气奖励仍按原来的进度层结算
		battle["floor"] = xmas_floor
		battle["comp"] = comp_for(r.key, xmas_floor)
	for a in s.members():
		data(a)
		a.zq_guard = false  # 元婴护体每场一次


## 读档补发（XSave._load_data）：本局 13～30 层打的是替身守层者（教派开关 2302／2303／2307 任一开着）、还没补过的西游档，
## 按修行进度已通关的层（13～min(30, 进度层)），给当前队伍全员（出战＋后备，party）补当前路线缺的首通真气（10×层×路线系数，
## 只补首通、不补每胜），已有「路线:层」的跳过；补完打标记只补一次。口径 Kyo 11-24 定（事项53）。天启篇档不碰。
static func backfill_stand_in(s: XState) -> Dictionary:
	last_backfill = {}
	_pending_notice.clear()  # 只留这一次读档的提示（上一档没进地图就又读档时不叠）
	if s == null or not STAND_IN_FIRSTS or XTianqi.active(s) or s.flags.get(STAND_IN_MARK):
		return {}
	if not STAND_IN_SECT_SWITCHES.any(func(id): return s.switch(int(id))):
		return {}
	var top := mini(int(STAND_IN_FLOORS[1]), progress_floor(s))
	if top < int(STAND_IN_FLOORS[0]):
		return {}  # 还没过 13 层：不用补，也不打标记（之后打替身时 battle_setup 记上）
	s.flags[STAND_IN_MARK] = 1
	var r := route(s)
	var c := int(r.coef)
	var out := {}
	for a in s.members():
		if a == null:
			continue
		var d := data(a)
		var g := 0
		for fl in range(int(STAND_IN_FLOORS[0]), top + 1):
			var key := "%s:%d" % [r.key, fl]
			if not d.firsts.has(key):
				d.firsts[key] = 1
				g += COEF.first * fl * c
		if g > 0:
			d.qi = int(d.qi) + g  # 同原版 migrate 补发楼层：直接加，不逐人弹境界提示
			out[a.actor_id] = g
	last_backfill = out
	if not out.is_empty():
		var total := 0
		for v in out.values():
			total += int(v)
		var span := "第%d层" % top if top == int(STAND_IN_FLOORS[0]) else "第%d～%d层" % [int(STAND_IN_FLOORS[0]), top]
		_pending_notice.append("已补发%s路线%s守层者首通真气：%d 名队员共 +%d" % [r.name, span, out.size(), total])
	return out


## 地图场景建好（map_scene）：放出读档补发攒下的提示
static func map_start() -> void:
	for m in _pending_notice:
		_toast(str(m))
	_pending_notice.clear()


## otbActionTimesModification（只在首回合的当前顺序）：追加次数 extra 超过 4 的部分记为溢出
static func note_overflow(a: XActor, extra: int) -> void:
	if battle.is_empty() or extra <= 4:
		return
	battle.ovf[a.actor_id] = int(battle.ovf.get(a.actor_id, 0)) + (extra - 4)


## Z.onVictory：活着的出战成员按来源记真气（每场只记一次：记完清空本场），弹提示
static func on_victory(s: XState, actors: Array, enemies: Array) -> Array:
	var b := battle
	battle = {}
	if b.is_empty():
		return []
	if V045 and not b.scaled.is_empty():
		# v0.45：神兵试炼只记试炼完成（有人活着），不记真气
		if actors.any(func(a): return a.is_alive()):
			unlock_specs(s, enemies, b)
		return []
	if not b.trial.is_empty():
		b.trial.won = actors.any(func(a): return a.is_alive() and a.actor_id == int(b.trial.actorId))
		trial_done = b.trial
		return []
	unlock_specs(s, enemies, b)
	if XTianqiBrand.on(s):
		return []  # 天启篇烙印开着：真气不再涨，打赢后的烙印由 XTianqiBrand.settle 结算（BattleLogic.grant）
	# 替身守层者（STAND_IN_FIRSTS）与正牌同口径：首通＋每胜，不再算 Boss 奖励
	var gfl := int(b.guardianFloor) if int(b.guardianFloor) else int(b.get("standInFloor", 0))
	# 圣诞入魔形态照原记录失去战斗用 Boss 标记，仍是同一场圣诞首领胜场。
	var xmas_boss := b.has("xmas_reward_floor")
	var boss := gfl == 0 and (xmas_boss or enemies.any(func(e): return is_boss_enemy(e)))
	var c := int(b.route.coef)
	var f := gfl if gfl else int(b.get("xmas_reward_floor", b.floor))
	var lines := []
	var out := []
	for a in actors:
		if not a.is_alive():
			continue
		var d := data(a)
		var g := mini(OVERFLOW_CAP, int(b.ovf.get(a.actor_id, 0)))
		var first := false
		if gfl:
			var key := "%s:%d" % [b.route.key, f]
			if not d.firsts.has(key):
				d.firsts[key] = 1
				first = true
				g += COEF.first * f * c
			g += COEF.guardian * f * c
		elif boss and f > 0:
			g += boss_reward(f, c)
		if g > 0:
			gain(s, a, g)
			lines.append("%s +%d%s" % [a.display_name(), g, "（首通）" if first else ""])
			out.append([a.actor_id, g, first])
	if not lines.is_empty():
		_toast("真气 " + "，".join(lines))
	return out


## Z.gain：加真气；刚到大圆满提示突破条件，境界名变化提示「真气精进」
static func gain(s: XState, a: XActor, amount: int) -> void:
	if amount <= 0:
		return
	var d := data(a)
	var before: String = state_of(s, a).name
	var was_capped := major_by_qi(int(d.qi)) > int(d.realm)
	d.qi = int(d.qi) + amount
	var st := state_of(s, a)
	if st.capped and not was_capped:
		var tail: String = "打开菜单「真气」闭关突破" + str(st.next) if st.canBreak else "通关第%d层后可突破" % int(st.gate.required)
		_toast("%s 已至%s大圆满，%s" % [a.display_name(), REALMS[int(d.realm)].name, tail])
	elif st.name != before:
		_toast("%s 真气精进：%s" % [a.display_name(), st.name])


static var toasts: Array = []      # 本进程发过的真气提示（测试核对）


static func _toast(msg: String) -> void:
	toasts.append(msg)
	XToast.show_text(msg, false, "zhenqi")


# ---- 显示格式（CodexGuide.format）----
static func group(n: float) -> String:
	var v := absf(n)
	var t := str(int(XPower.js_round(v)))
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(t.length() - 3)
	return ("−" if n < 0 else "") + t + out


## CodexGuide.format.mult
static func mult(v: float) -> String:
	if not (v > 0):
		return "×0"
	if v >= 1000:
		return "×" + group(v)
	if v >= 1:
		return "×" + _fixed(v, 1)
	if v >= 0.1:
		return "×" + _fixed(v, 2)
	var e := floori(log(v) / log(10.0))
	if v >= 1e-4:
		# Number(v.toPrecision(2)).toFixed(max(2, 1−e))
		var p := pow(10.0, e - 1)
		return "×" + _fixed(roundf(v / p) * p, maxi(2, 1 - e))
	return "×" + _fixed(v / pow(10, e), 1) + "e" + str(e)


## JS toFixed（四舍五入到 n 位小数，补零）
static func _fixed(v: float, n: int) -> String:
	return String.num(snappedf(v, pow(10, -n)), n).pad_decimals(n)


# ==== 第二批：突破、瓶颈之战、突破奖励与道法（installNativeZhenqiRuntime 89～90、199～278、291～334 行）====
# 闭关流程原版用 interp.setupChild 插入「文字＋选项」指令列，选项回调 CodexZhenqi._cb。这里拆成两层：
# menu(s, node) 按节点给出 {lines, options:[{label, next}], next?, battle?}，记账（突破、学奖励技能、记道法）只在节点里做；
# 画面（XZhenqiRetreat）只负责显示文字、选项与开战，按选中项的 next 走下一个节点。参照 zhenqi_probe「break.*」逐项比。

## 瓶颈之战：startTrial 记下、BattleManager.setup 吃掉（敌群不符就作废）；战斗结束（胜负）写进 trial_done，_trialEnd 结算
static var pending_trial := {}
static var trial_done := {}
## 神兵试炼（Z._pendingScale）：{ref, master, wtype, troopId}；BattleManager.setup 吃掉（敌群不符就作废）
static var pending_scale := {}
## 正在 Game_Action.apply 的行动者（有破甲道法时；BattleLogic.apply 设定）
static var pojia_actor = null
## 测试注入 Math.randomInt 的序列（空时用本局 world 流）
static var rand_seq: Array = []


static func _random_int(s: XState, n: int) -> int:
	if not rand_seq.is_empty():
		return int(rand_seq.pop_front()) % n
	return s.world_random().next_index_mod(n, "zhenqi_daofa")


# ---- 奖励技能（备注 <CodexZhenqi: 键>）----
static var _skills := {}


static func skill_key(key: String) -> int:
	if _skills.is_empty():
		var re := RegEx.create_from_string("<CodexZhenqi:\\s*([^>]+)>")
		for sk in XDB.table("Skills"):
			if sk is Dictionary:
				var note := str(sk.get("note", ""))
				if WEAPON_TYPES_CACHE and not note.contains("<CodexZhenqi"):
					continue  # 先按字面筛，几千条技能备注不必都跑正则（胜利结算第一次要停约 0.07 秒，见 weapon_types）
				var m := re.search(note)
				if m:
					_skills[m.get_string(1).strip_edges()] = int(sk.id)
		_skills[""] = 0
	return int(_skills.get(key, 0))


static func learn_key(a: XActor, key: String) -> int:
	var id := skill_key(key)
	if id and not a.skill_ids.has(id):
		a.learn_skill(id)
	return id


static func grant_fixed(a: XActor, i: int) -> void:
	var f := str(REALMS[i].get("fixed", ""))
	if f != "":
		learn_key(a, "fixed:xianyuan:%d" % i if f == "xianyuan" else "fixed:" + f)


## Z.refreshRewards：奖励被动随境界（daofaScale）与技能变化重算
static func refresh_rewards(a: XActor) -> void:
	a.refresh_passive()
	a.refresh_resources()


## Z.breakthrough：真气够、楼层门槛已过才突破；升一境、学固定奖励、记一笔待选奖励
static func breakthrough(s: XState, a: XActor) -> bool:
	var d := data(a)
	var i := int(d.realm) + 1
	if i >= REALMS.size() or int(d.qi) < int(REALMS[i].need) or not gate(s, a).unlocked:
		return false
	d.realm = i
	grant_fixed(a, i)
	d.pending.append(i)
	_toast("%s 突破至%s！" % [a.display_name(), REALMS[i].name])
	refresh_rewards(a)
	return true


static func has_daofa(a, key: String) -> bool:
	return a is XActor and not a.zhenqi.is_empty() and int(a.zhenqi.daofa.get(key, 0)) != 0


## Z.daofaScale：道法与奖励被动按当前境界的缩放（炼气 1/4、筑基 1/3、结丹 1/2、元婴 2/3、化神起 1）
static func daofa_scale(a: XActor) -> float:
	var i := int(a.zhenqi.get("realm", 0)) if a and not a.zhenqi.is_empty() else 0
	return 1.0 if i >= 5 else (2.0 / 3.0 if i >= 4 else (0.5 if i == 3 else (1.0 / 3.0 if i == 2 else 0.25)))


# ---- 道法的运行时效果（第三批）----
## Game_Battler.shieldEffectBonus：道法「金身」加 daofaScale（自身获得的护盾 ×(1＋加成)），XBattler.shield_effect_bonus 里加上。
## 天启篇 3C（T681 R1 P2-3）：天启篇（XTianqi.active）一律分流至 XTianqiBrandRealm.daofa_shield_in_bonus，与烙印／境支／道法开关解耦，关任意开关均返回 0 不泄漏原版 +100%（西游档零改动）
static func shield_effect_bonus(b) -> float:
	if XTianqi.active(XState.current):
		return XTianqiBrandRealm.daofa_shield_in_bonus(b)
	return daofa_scale(b) if has_daofa(b, "jinshen") else 0.0


## Game_Action.executeHpDamage（战斗中、我方、正伤害）：护法 ×(1−0.3×scale) 四舍五入；
## 学了元婴（fixed:yuanying）的每场一次，生命大于 1 时致命伤保留 1 点（zq_guard，battle_setup 清）。
## 天启篇 3C（T681 R1 P2-3）：天启篇（XTianqi.active）一律不走原版护法 -30%（天启篇护法 -10% 走 XTianqiBrandRealm 承伤池），关任意开关均不泄漏原版（西游档零改动）
static func hp_damage(t: XBattler, value: float) -> float:
	var a := t as XActor
	if a == null or value <= 0.0:
		return value
	if has_daofa(a, "hufa") and not XTianqi.active(XState.current):
		value = float(_js_round(value * (1.0 - 0.3 * daofa_scale(a))))
	var yid := skill_key("fixed:yuanying")
	if yid and a.skill_ids.has(yid) and not t.zq_guard and t.hp > 1.0 and value >= t.hp:
		value = t.hp - 1.0
		t.zq_guard = true
	return value


## 破甲·真气附加时的双防倍率：本次行动者（pojia_actor）有破甲道法时 1−0.5×scale，否则 0.5（原状态）；
## 天启篇 3C（T681 R1 P2-3）：天启篇（XTianqi.active）一律分流至 XTianqiBrandRealm.daofa_pojia_rate，关任意开关均返回 1.0 不泄漏原版 ×0.5（西游档零改动）
static func pojia_rate(target = null) -> float:
	if XTianqi.active(XState.current):
		return XTianqiBrandRealm.daofa_pojia_rate(pojia_actor, target)
	return 1.0 - 0.5 * daofa_scale(pojia_actor) if pojia_actor != null else 0.5


## states() 里的破甲·真气：倍率不是 0.5 时改写特性 21 的 3／5 号与说明文字（缓存每个倍率一份）
static var _pojia_views := {}
static func pojia_state(st: Dictionary, rate: float) -> Dictionary:
	if is_equal_approx(rate, 0.5):
		return st
	if not _pojia_views.has(rate):
		var v := st.duplicate()
		v.traits = st.get("traits", []).map(func(t): return (t.merged({"value": rate}, true) if int(t.code) == 21 and [3, 5].has(int(t.dataId)) else t))
		v.note = str(st.get("note", "")).replace("双防×0.5", "双防×" + _pct(rate))
		_pojia_views[rate] = v
	return _pojia_views[rate]


## $gameTroop.members()：出场的敌人按敌群顺序，加上没出场的隐藏成员（只看数据与 Boss 判定；不掷神话）
static func troop_members(troop_id: int, enemies: Array, difficulty: int) -> Array:
	var mem: Array = XDB.rec("Troops", troop_id).get("members", []) if troop_id else []
	if not mem.any(func(m): return bool(m.get("hidden", false))):
		return enemies
	var out := []
	var k := 0
	for m in mem:
		if bool(m.get("hidden", false)):
			out.append(XEnemy.new().setup(int(m.enemyId), difficulty, 100.0))
		elif k < enemies.size():
			out.append(enemies[k])
			k += 1
	out.append_array(enemies.slice(k))
	return out


## Z.weaponMasters（v0.45）：敌人备注 <CodexZhenqi: weapon N> 的神兵之仙，每类武器（weapon_types）只取第一位；
## 敌群须只有它一个、且不隐藏；按武器类型排序
static func weapon_masters() -> Array:
	if not V045:
		return _weapon_masters_v028()
	var out := []
	var seen := {}
	var pool := weapon_types()
	var re := RegEx.create_from_string("<CodexZhenqi:\\s*weapon\\s+(\\d+)>")
	for e in XDB.table("Enemies"):
		if not e is Dictionary:
			continue
		var m := re.search(str(e.get("note", "")))
		if m == null:
			continue
		var w := int(m.get_string(1))
		if not pool.has(w) or seen.has(w):
			continue
		for t in XDB.table("Troops"):
			var mem: Array = t.get("members", []) if t is Dictionary else []
			if mem.size() == 1 and int(mem[0].enemyId) == int(e.id) and not bool(mem[0].get("hidden", false)):
				seen[w] = true
				out.append({"enemyId": int(e.id), "name": str(e.name), "wtype": w, "troopId": int(t.id)})
				break
	out.sort_custom(func(x, y): return int(x.wtype) < int(y.wtype))
	return out


## Z.weaponTypes（v0.45）：有名字、有对应本命兵技能（daofa:benming:N）、且有该类型武器的武器类型
## （原版另排除 CodexV029.hiddenGear，v0.62.12 恒为 false）
## 战斗胜利结算（unlock_specs）每场都要算一遍：扫全部武器（四千件）＋本命兵技能表，桌面约 3～4 毫秒、第一次 70 毫秒以上，
## 手机上是退出战斗时的一下卡顿（玩家反馈 v0.01.07）。数据库不变，按武器表、技能表、系统表留一份；拿到的是副本。
## 回退：WEAPON_TYPES_CACHE = false 回到每次现算、技能备注逐条跑正则（O-386）。
static var WEAPON_TYPES_CACHE := true
static var _weapon_types_memo := []
static var _weapon_types_key := []


static func weapon_types() -> Array:
	if not WEAPON_TYPES_CACHE:
		return _weapon_types_now()
	var key := [XDB.table("Weapons"), XDB.table("Skills"), XDB.system()]
	if _weapon_types_key.size() != key.size() or not range(key.size()).all(func(i): return is_same(_weapon_types_key[i], key[i])):
		_weapon_types_memo = _weapon_types_now()
		_weapon_types_key = key
	return _weapon_types_memo.duplicate()


static func _weapon_types_now() -> Array:
	var names: Array = XDB.system().get("weaponTypes", [])
	var has := {}
	for wp in XDB.table("Weapons"):
		if wp is Dictionary and str(wp.get("name", "")) != "":
			has[int(wp.get("wtypeId", 0))] = true
	var out := []
	for id in range(1, names.size()):
		if str(names[id]) != "" and skill_key("daofa:benming:%d" % id) and has.has(id):
			out.append(id)
	return out


## Z.specState 的 learned45：值为 true 或正数才算
static func _learned(map: Dictionary, k) -> bool:
	var v = map.get(str(k))
	if v is bool:
		return v
	return (v is int or v is float) and float(v) > 0


## Z.specState：完成过试炼的武器类型一定可指定（旧档只有 weaponTrials 的补上 w）
static func spec_state(s: XState) -> Dictionary:
	var sp := s.zhenqi_spec
	for part in ["w", "e", "weaponTrials"]:
		if not sp.get(part) is Dictionary:
			sp[part] = {}
	for k in sp.weaponTrials:
		if _learned(sp.weaponTrials, k) and not _learned(sp.w, k):
			sp.w[str(k)] = 1
	return sp


## Z.knownSpecs：本命兵（weapon_types 里已解锁的）／灵根（1～9 里已解锁的）可直接指定的项
static func known_specs(s: XState, key: String) -> Array:
	var sp := spec_state(s)
	var pool: Array = weapon_types() if key == "benming" else LINGGEN_ELEMENTS
	var map: Dictionary = sp.w if key == "benming" else sp.e
	return pool.filter(func(x): return _learned(map, x))


## Z.patchRewards：数据库载入时把筑基～化神属性奖励改成 30/50/70/99%、金丹 20%、元婴 50%（备注里的被动值与说明文字）
static func patch_rewards(table: Array) -> void:
	var values := [30, 50, 70, 99]
	var tag_re := RegEx.create_from_string("<CodexZhenqi:\\s*([^>]+)>")
	var attr_re := RegEx.create_from_string("^attr:(atk|def|sup):[1-4]$")
	var pas_re := RegEx.create_from_string("(?i)(<passive(?:PBST\\d|XPBST\\d|CrHarmRi):\\s*)[\\d.]+(%?>)")
	var txt_re := RegEx.create_from_string("\\+\\d+(?:\\.\\d+)?%")
	for sk in table:
		if not sk is Dictionary:
			continue
		var m := tag_re.search(str(sk.get("note", "")))
		if m == null:
			continue
		var tag := m.get_string(1)
		var value := 0
		if tag == "fixed:jindan":
			value = 20
		elif tag == "fixed:yuanying":
			value = 50
		elif attr_re.search(tag):
			value = values[int(tag.right(1)) - 1]
		else:
			continue
		var note := pas_re.sub(str(sk.note), "${1}%d${2}" % value, true)
		note = txt_re.sub(note, "+%d%%" % value, true)
		if note != sk.note:
			sk.note = note
			sk.meta = extract_meta(note)


## DataManager.extractMetadata
static func extract_meta(note: String) -> Dictionary:
	var out := {}
	for m in RegEx.create_from_string("<([^<>:]+)(:?)([^>]*)>").search_all(note):
		out[m.get_string(1)] = m.get_string(3) if m.get_string(2) == ":" else true
	return out


## Z.skillView：道法技能的被动值与说明按 daofaScale 缩放（武器 WPNM、元素 ELUP、治疗 HEUP、TP 上限 EXTTP；本命兵、灵根、回春、
## 金身、灵台、护法、破甲的说明文字）。缓存键＝技能 ID＋缩放（技能数据只在载入时改）。
static var _views := {}


## 技能号 → [备注原文, 道法标签（没有为 ""）]：skills() 每次都对每个技能的备注跑一遍正则，一次行动几千次；备注没变就直接取
## 回退：DAOFA_TAG_CACHE = false（每次跑正则，同原来）
static var DAOFA_TAG_CACHE := true
static var _daofa_tags := {}
static var _daofa_re: RegEx

static func skill_view(sk: Dictionary, a: XActor) -> Dictionary:
	var sk_note := str(sk.get("note", ""))
	var cached = _daofa_tags.get(sk.get("id"))
	var tag := ""
	if DAOFA_TAG_CACHE and cached != null and cached[0] == sk_note:
		tag = cached[1]
	else:
		if _daofa_re == null:
			_daofa_re = RegEx.create_from_string("<CodexZhenqi:\\s*(daofa:[^>]+)>")
		var m := _daofa_re.search(sk_note)
		tag = m.get_string(1) if m != null else ""
		_daofa_tags[sk.get("id")] = [sk_note, tag]
	if tag == "":
		return sk
	if XTianqi.active(XState.current):
		return XTianqiBrandRealm.daofa_skill_view(sk, tag, a)  # T681 R1（P2-3）：天启篇一律走天启道法视图（剥原版大额被动标签，关任意开关均不泄漏原版 +333%；西游档不进）
	var factor := daofa_scale(a)
	var key := "%d|%s" % [int(sk.id), str(factor)]
	if _views.has(key):
		return _views[key]
	var v := sk.duplicate()
	var note := str(sk.get("note", ""))
	var out := ""
	var at := 0
	for pm in RegEx.create_from_string("(?i)(<passive(?:WPNM\\d+|ELUP\\d+|HEUP|EXTTP):\\s*)([\\d.]+)(%?>)").search_all(note):
		out += note.substr(at, pm.get_start() - at) + pm.get_string(1) + str(_js_round(float(pm.get_string(2)) * factor)) + pm.get_string(3)
		at = pm.get_end()
	note = out + note.substr(at)
	if tag.begins_with("daofa:benming:"):
		note = note.replace("物攻、魔攻+333%", "物攻、魔攻+%d%%" % _js_round(333 * factor))
	elif tag.begins_with("daofa:linggen:"):
		note = note.replace("伤害+500%", "伤害+%d%%" % _js_round(500 * factor))
	elif tag == "daofa:huichun":
		note = note.replace("治疗量+100%", "治疗量+%d%%" % _js_round(100 * factor))
	elif tag == "daofa:jinshen":
		note = note.replace("护盾+100%", "护盾+%s%%" % _pct(100 * factor))
	elif tag == "daofa:lingtai":
		note = note.replace("TP上限+100", "TP上限+%d" % _js_round(100 * factor))
	elif tag == "daofa:hufa":
		note = note.replace("伤害-30%", "伤害-%s%%" % _pct(30 * factor))
	elif tag == "daofa:pojia":
		note = note.replace("双防×0.5", "双防×" + _pct(1 - 0.5 * factor))
	v.note = note
	v.meta = extract_meta(note)
	_views[key] = v
	return v


static func _js_round(x: float) -> int:
	return int(XPower.js_round(x))


## String(Math.round(v*100)/100)
static func _pct(v: float) -> String:
	var r := XPower.js_round(v * 100) / 100.0
	return str(int(r)) if r == floorf(r) else str(r)


# ---- 瓶颈之战 ----
## 守层者敌群里第一个对应该层的（第 5 层有 28 与 245，取 28）
static func guardian_troop_of_floor(f: int) -> int:
	var best := 0
	var keys := GUARDIANS.keys()
	keys.sort()
	for t in keys:
		if int(GUARDIANS[t]) == f and (best == 0 or int(t) != 245):
			best = int(t)
	return best


## Z.trialRef：对手强度＝修行进度层（至少 1）的守层者首个敌人，× 该境界倍数
static func trial_ref(s: XState, i: int) -> Dictionary:
	var f := maxi(1, progress_floor(s))
	var t := guardian_troop_of_floor(f)
	var mem: Array = XDB.rec("Troops", t).get("members", []) if t else []
	return {"floor": f, "troopId": t, "enemyId": int(mem[0].enemyId) if not mem.is_empty() else 0, "scale": int(REALMS[i].scale)}


## Game_Troop.setup 之后：幻化的敌人能力值取参照敌人的 paramBase，生命／攻击／魔攻 ×倍数，回满；不掉落（XEnemy.zq_ref／zq_trial_loot）
static func troop_setup(enemies: Array, difficulty: int, elite_roll := -1.0, random: XRandomStream = null) -> void:
	var t: Dictionary = battle.get("trial", {})
	if t.is_empty():
		t = battle.get("scaled", {})  # 神兵试炼同样幻化
	if t.is_empty() or int(t.ref.enemyId) == 0:
		return
	var ref := XEnemy.new().setup(int(t.ref.enemyId), difficulty, elite_roll, random)
	XTianqi.strip_myth(ref, XState.current)  # 天启篇：参照敌人也不按「神话」取能力值
	var p := []
	for i in range(8):
		p.append(ref.param_base_raw(i))
	for e in enemies:
		e.zq_ref = {"p": p, "k": float(t.ref.scale)}
		e.zq_trial_loot = true
		e.zq_weapon_trial = V045 and not battle.get("scaled", {}).is_empty()  # v0.45：神兵试炼经验、金钱为 0
		e.recover_all()


## 战斗结束（XBattleLogic.end_battle）：胜利已由 on_victory 结算并清空；输了、逃了时瓶颈之战记为未通过
static func on_battle_end() -> void:
	if not battle.is_empty() and not battle.get("trial", {}).is_empty():
		battle.trial.won = false
		trial_done = battle.trial
	battle = {}


## 灵根可指定的元素：击败带 <Element Absorb: …> 的 Boss（1～9 号元素，第一次提示）。$gameSystem._codexZhenqiSpec.e
## 本命兵（.w）只由神兵试炼解锁：本场是神兵试炼、打倒的是那位神兵之仙、武器类型相符；第一次完成记 weaponTrials 并提示。
## enemies 含没出场的隐藏成员（troop_members）：原版 $gameTroop.members() 也算它们。
static func unlock_specs(s: XState, enemies: Array, b := {}) -> void:
	if not V045:
		_unlock_specs_v028(s, enemies, b)
		return
	var sp := s.zhenqi_spec
	spec_state(s)
	# v0.45 第六段：旧 <Element Absorb> 照认，再加只给灵根的 <CodexZhenqiLinggen>；同元素只解锁、只提示一次
	var res := [RegEx.create_from_string("(?i)<Element Absorb:\\s*([\\d,\\s]+)>"), RegEx.create_from_string("(?i)<CodexZhenqiLinggen:\\s*([\\d,\\s]+)>")]
	var types := weapon_types()
	var tag_re := RegEx.create_from_string("<CodexZhenqi:\\s*weapon\\s+(\\d+)>")
	var scaled: Dictionary = b.get("scaled", {})
	for e in enemies:
		var tm := tag_re.search(str(e.data().get("note", "")))
		var w := int(tm.get_string(1)) if tm else int(WEAPON_BOSS.get(e.enemy_id, 0))
		if not scaled.is_empty():
			# v0.45：神兵试炼只认那位神兵之仙（倒下、没隐藏、武器类型在 weapon_types 里），不顺带降服灵根
			if e.enemy_id == int(scaled.master) and w == int(scaled.wtype) and e.is_dead() and not e.hidden and types.has(w):
				var first := not _learned(sp.weaponTrials, w)
				sp.w[str(w)] = 1
				sp.weaponTrials[str(w)] = 1
				if first:
					_toast("神兵试炼完成：本命兵可指定「%s」" % str(XDB.system().weaponTypes[w]))
			continue
		if not XTianqiCombat.boss_or(e, is_boss_enemy(e)):
			continue
		var els := []
		for re in res:
			for m in re.search_all(str(e.data().get("note", ""))):
				for x in m.get_string(1).split(","):
					var n := int(x.strip_edges()) if x.strip_edges().is_valid_int() else 0
					if LINGGEN_ELEMENTS.has(n) and not els.has(n):
						els.append(n)
		for n in els:
			if not sp.e.has(str(n)):
				sp.e[str(n)] = 1
				# e.originalName()：神话敌人带「【神话】」前缀（EliteEnemy），不含同名后缀字母
				var oname: String = (XEnemy.elite_title() if e.elite else "") + str(e.data().get("name", ""))
				_toast("降服 %s：灵根可指定「%s」" % [oname, str(XDB.system().elements[n])])


# ---- 闭关菜单（节点）----
## 节点：{"page": retreat|actor|trial|trial_end|pick|daofa|daofa_done, ...}；返回 {lines, options:[{label, next}], next, battle}
static func menu(s: XState, node: Dictionary) -> Dictionary:
	match str(node.page):
		"retreat": return _retreat(s, int(node.get("p", 0)))
		"actor": return _actor_page(s, s.actors[int(node.id)])
		"trial": return _start_trial(s, s.actors[int(node.id)])
		"trial_end": return _trial_end(s)
		"carve": return _brand_carve(s, s.actors[int(node.id)], bool(node.get("ok", false)))
		"branch": return XTianqiBrandRealm.page(s, s.actors[int(node.id)])  # 天启篇境支（T514）
		"branch_pick": return XTianqiBrandRealm.pick_page(s, s.actors[int(node.id)], int(node.get("r", 1)), bool(node.get("from_trial", false)))
		"branch_set": return XTianqiBrandRealm.set_page(s, s.actors[int(node.id)], int(node.get("r", 1)), str(node.get("k", "")), bool(node.get("from_trial", false)))
		"daofa_list", "daofa_pick", "daofa_spec_tq", "daofa_set_tq": return XTianqiBrandRealm.page(s, s.actors[int(node.id)], node)  # 天启篇 3C 道法（T681）
		"pick": return _pick_flow(s, s.actors[int(node.id)])
		"attr":
			var a: XActor = s.actors[int(node.id)]
			var d := data(a)
			if V045 and (d.pending.is_empty() or int(d.pending[0]) != int(node.get("i", d.pending[0])) or not skill_key(str(node.key))):
				return {}
			learn_key(a, str(node.key))
			d.pending.pop_front()
			if V045:
				d.erase("pendingDaofaRoll")
			refresh_rewards(a)
			return _pick_flow(s, a)
		"daofa": return _roll_daofa(s, s.actors[int(node.id)], int(node.i))
		"daofa_spec": return _pick_specialization(s, s.actors[int(node.id)], int(node.i), str(node.k), int(node.get("p", 0)))
		"daofa_done":
			if not V045:
				return _daofa_done_v028(s, s.actors[int(node.id)], node)
			return _finish_daofa(s, s.actors[int(node.id)], int(node.i), str(node.k), int(node.get("value", 0)), str(node.get("mode", "")))
		"weapon": return _weapon_menu(s, int(node.get("p", 0)))
		"weapon_start":
			if not V045:
				return _start_weapon_v028(s, int(node.k))
			return _start_weapon(s, node.get("m", {}))
	return {}


static func _ask(lines: Array, options: Array) -> Dictionary:
	return {"lines": lines.slice(0, 4), "options": options}


static func _tell(lines: Array, next = null) -> Dictionary:
	return {"lines": lines.slice(0, 4), "options": [], "next": next}


static func _retreat(s: XState, page: int) -> Dictionary:
	var members := s.members()
	var size := 4
	var pages := maxi(1, ceili(members.size() / float(size)))
	page = clampi(page, 0, pages - 1)
	var opts := []
	for a in members.slice(page * size, (page + 1) * size):
		if XTianqiBrand.on(s):
			var bp := XTianqiBrand.panel(s, a)
			opts.append({"label": "%s %s%s" % [a.display_name(), str(bp.text), "［可战心魔］" if bool(bp.plus) else ""], "next": {"page": "actor", "id": a.actor_id}})
			continue
		var st := state_of(s, a)
		var tag := "［待选奖励］" if st.pending else ("［可突破］" if st.canBreak else ("［通关%d层后突破］" % int(st.gate.required) if st.capped else ""))
		opts.append({"label": "%s %s ×%.1f%s" % [a.display_name(), st.name, display_rate(s, a), tag], "next": {"page": "actor", "id": a.actor_id}})
	if page > 0:
		opts.append({"label": "上一页（%d/%d）" % [page, pages], "next": {"page": "retreat", "p": page - 1}})
	if page + 1 < pages:
		opts.append({"label": "下一页（%d/%d）" % [page + 2, pages], "next": {"page": "retreat", "p": page + 1}})
	opts.append({"label": "神兵试炼（指定本命兵武器）", "next": {"page": "weapon"}})
	opts.append({"label": "离开", "next": null})
	if XTianqiBrand.on(s):
		return _ask(XTianqiBrand.TEXT_RETREAT, opts)
	return _ask(["\\C[6]闭关之所\\C[0]", "真气达到大圆满、通关对应楼层后，打赢瓶颈之战突破。", "突破后获得境界奖励。"], opts)


static func _actor_page(s: XState, a: XActor) -> Dictionary:
	if XTianqiBrand.on(s):
		return _brand_page(s, a)
	var st := state_of(s, a)
	var shown := display_rate(s, a)
	var rate_line := "真气 %d　加成 ×%.1f" % [st.qi, shown]
	if APPLY_TO_DAMAGE and not XTianqi.active(s):
		var r := route(s)
		var fl := clampi(int(s.variable(20)) if int(s.variable(20)) else 1, 1, 33)
		if comp_for(r.key, fl) > 1.0001:
			rate_line = "真气 %d　加成 ×%.1f（本层连同天道 ×%.1f）" % [st.qi, shown, combined_mult(a, r.key, fl, s)]
	var lines := ["\\C[6]%s\\C[0]：%s %s" % [a.display_name(), st.world, st.name], rate_line]
	if st.next == null:
		lines.append("已至最高境界")
	elif not st.capped:
		lines.append("距%s%s %d 真气" % [st.next, "还需" if XTianqi.active(s) else "还差", st.need])
	elif st.canBreak:
		lines.append("已到瓶颈，可挑战「%s」突破%s" % [REALMS[st.realm + 1].trial, st.next])
	else:
		lines.append("需先通关第%d层，当前已通关%d层" % [int(st.gate.required), int(st.gate.passed)])
	var opts := []
	if st.pending:
		opts.append({"label": "选择突破奖励（%d）" % st.pending, "next": {"page": "pick", "id": a.actor_id}})
	if st.canBreak:
		opts.append({"label": "挑战瓶颈之战", "next": {"page": "trial", "id": a.actor_id}})
	opts.append({"label": "返回", "next": {"page": "retreat"}})
	opts.append({"label": "离开", "next": null})
	return _ask(lines, opts)


static func _start_trial(s: XState, a: XActor) -> Dictionary:
	if XTianqiBrand.on(s):
		return _brand_trial(s, a)
	var d := data(a)
	var i := int(d.realm) + 1
	var g := gate(s, a)
	if not g.ready or not g.unlocked:
		return _tell(["需先通关第%d层，当前已通关%d层。" % [int(g.required), int(g.passed)] if g.ready else "真气尚未达到下一境界。"])
	if not s.battle_members().has(a):
		return _tell(["%s 不在出战队伍中。" % a.display_name(), "请先把%s编入出战队伍再闭关。" % a.display_name()])
	var ref := trial_ref(s, i)
	var kind := str(REALMS[i].trial)
	var troop := int(HEART_TROOP.get(a.actor_id, 0)) if kind == "心魔" else 0
	if troop == 0:
		troop = int(TRIAL_TROOP[kind])
	pending_trial = {"actorId": a.actor_id, "target": i, "ref": ref, "kind": kind, "troopId": troop}
	return {"lines": ["\\C[6]%s\\C[0]幻化为第%d层守层者之力（×%d）。" % [kind, ref.floor, ref.scale], "%s必须坚持到战斗结束，才能突破%s。" % [a.display_name(), REALMS[i].name]],
		"options": [], "battle": troop, "next": {"page": "trial_end"}}


static func _trial_end(s: XState) -> Dictionary:
	var t := trial_done
	trial_done = {}
	pending_trial = {}
	if t.is_empty():
		return {}
	var a: XActor = s.actors[int(t.actorId)]
	if bool(t.get("brand", false)):
		var name := XTianqiBrand.stage_name(int(t.target))
		if bool(t.get("won", false)) and XTianqiBrand.stand(a):
			var nxt := {"page": "branch_pick", "id": a.actor_id, "r": XTianqiBrand.realm(a), "from_trial": true} if XTianqiBrandRealm.on(s) and not XTianqiBrandRealm.branches(XTianqiBrand.realm(a)).is_empty() else {"page": "actor", "id": a.actor_id}  # 立境当场选境支（T514）；不染/砥柱/迎劫选完直跳悟道法（T681）
			return _tell(["\\C[6]%s 的烙印加深至「%s」！\\C[0]" % [a.display_name(), name]], nxt)
		return _tell(["%s 的烙印未能加深至「%s」。" % [a.display_name(), name], "（挑战心魔的角色须存活到战斗结束）"], {"page": "actor", "id": a.actor_id})
	if bool(t.get("won", false)) and breakthrough(s, a):
		return _tell(["\\C[6]%s 突破至%s！\\C[0]" % [a.display_name(), REALMS[int(t.target)].name]], {"page": "pick", "id": a.actor_id})
	return _tell(["%s 未能突破。" % a.display_name(), "（突破的角色需活到战斗结束）"], {"page": "actor", "id": a.actor_id})


# ---- 天启篇烙印（XTianqiBrand 开着时代替真气那几页；T117）----
static func _brand_page(s: XState, a: XActor) -> Dictionary:
	var bp := XTianqiBrand.panel(s, a)
	var realms: Array = XTianqiBrand.data().get("nodes", {}).get("realms", [])
	var r := XTianqiBrand.realm(a)
	var bonus := roundi((XTianqiBrand.mult(a, s) - 1.0) * 100.0 + 0.000001)
	var lines := ["\\C[6]%s\\C[0]：烙印「%s」%s" % [a.display_name(), str(realms[r]) if r < realms.size() else "", "" if XTianqiBrand.carved(a) else "（未刻印）"],
		"%s %s　伤害 \\C[3]+%d%%\\C[0]" % [XTianqiBrand.bar_text(s, a), str(bp.text), bonus]]
	var gz := XTianqiBase.gaze_row(s)
	if not gz.is_empty():
		lines.append("%s　%s" % [str(gz[0]), str(gz[1])])
	if bool(bp.plus):
		lines.append(XTianqiBrand.TEXT_BOTTLENECK % [a.display_name(), XTianqiBrand.stage_name(r)])
	var opts := []
	if not XTianqiBrand.carved(a):
		opts.append({"label": "进行刻印", "next": {"page": "carve", "id": a.actor_id}})
	if bool(bp.plus):
		opts.append({"label": "挑战心魔", "next": {"page": "trial", "id": a.actor_id}})
	if XTianqiBrandRealm.on(s) and r >= 1:
		opts.append({"label": XTianqiBrandRealm.TEXT_MENU % [XTianqiBrandRealm.picked_count(a), r], "next": {"page": "branch", "id": a.actor_id}})  # 天启篇境支（T514）
	if XTianqiBrandRealm.daofa_on(s) and r >= 1:
		var dl := XTianqiBrandRealm.daofa_learned_count(a, s)
		var dp := XTianqiBrandRealm.daofa_pending_count(a, s)
		var dcap := XTianqiBrandRealm.daofa_max_count()
		var dlabel := "道法（已悟 %d/%d｜待悟 %d）" % [dl, dcap, dp] if dp > 0 else "道法（已悟 %d/%d）" % [dl, dcap]
		opts.append({"label": dlabel, "next": {"page": "daofa_list", "id": a.actor_id}})  # 天启篇 3C 道法（T681）
	opts.append({"label": "返回", "next": {"page": "retreat"}})
	opts.append({"label": "离开", "next": null})
	return _ask(lines, opts)


static func _brand_carve(s: XState, a: XActor, ok: bool) -> Dictionary:
	if not XTianqiBrand.on(s) or XTianqiBrand.carved(a):
		return _actor_page(s, a)
	if not ok:
		return _ask(["\\C[6]%s\\C[0] 刻印" % a.display_name()] + XTianqiBrand.TEXT_CARVE_WARN,
			[{"label": "刻印", "next": {"page": "carve", "id": a.actor_id, "ok": true}}, {"label": "返回", "next": {"page": "actor", "id": a.actor_id}}])
	XTianqiBrand.carve(a)
	return _tell(["\\C[6]%s 刻下了烙印。\\C[0]" % a.display_name()], {"page": "actor", "id": a.actor_id})


## 心魔（立境）：gate 只看节点＋甲二，不看层数；对手照瓶颈之战幻化（心魔战自己的规则不在本卡）
static func _brand_trial(s: XState, a: XActor) -> Dictionary:
	if not XTianqiBrand.can_stand(a):
		return _tell(["烙印尚未达到「%s」上限，暂不可挑战心魔。" % XTianqiBrand.stage_name(XTianqiBrand.realm(a)) if not XTianqiBrand.at_node(a) else "未刻印到此为止，先进行「刻印」才能继续挑战心魔。"])
	if not s.battle_members().has(a):
		return _tell(["%s 不在出战队伍中。" % a.display_name(), "请先把%s编入出战队伍再战心魔。" % a.display_name()])
	var i := XTianqiBrand.realm(a) + 1
	var ref := trial_ref(s, 1)
	var troop := int(HEART_TROOP.get(a.actor_id, 0))
	if troop == 0:
		troop = int(TRIAL_TROOP["心魔"])
	pending_trial = {"actorId": a.actor_id, "target": i, "ref": ref, "kind": "心魔", "troopId": troop, "brand": true}
	var lines := ["\\C[6]心魔\\C[0]幻化为第%d层守层者之力。" % ref.floor, "%s必须坚持到战斗结束，烙印才能加深至「%s」。" % [a.display_name(), XTianqiBrand.stage_name(i)]]
	var tl := XTianqiXinmoTraits.trial_line(s, i)  # 天启篇心魔特点（T318）：本段心魔的特点与一句话说明
	if tl != "":
		lines.append(tl)
	return {"lines": lines, "options": [], "battle": troop, "next": {"page": "trial_end"}}


static func _pick_flow(s: XState, a: XActor) -> Dictionary:
	var d := data(a)
	if d.pending.is_empty():
		return _actor_page(s, a)
	var i := int(d.pending[0])
	var R: Dictionary = REALMS[i]
	var ch: Dictionary = R.choice
	var opts := []
	var id := a.actor_id
	if ch.has("split"):
		opts.append({"label": "攻击属性 +%d%%（物攻、魔攻）" % ch.split, "next": {"page": "attr", "id": id, "i": i, "key": "attr:atk:%d" % i}})
		opts.append({"label": "防御属性 +%d%%（生命、物防、魔防）" % ch.split, "next": {"page": "attr", "id": id, "i": i, "key": "attr:def:%d" % i}})
		opts.append({"label": "辅助属性 +%d%%（敏捷、幸运、魔法上限）" % ch.split, "next": {"page": "attr", "id": id, "i": i, "key": "attr:sup:%d" % i}})
	else:
		opts.append({"label": "全属性 +%d%%" % ch.all, "next": {"page": "attr", "id": id, "i": i, "key": "attr:all:%d" % i}})
	var left := DAOFA.filter(func(k): return not int(d.daofa.get(k, 0)))
	if not left.is_empty():
		opts.append({"label": "道法（随机一项，剩 %d 种）" % left.size(), "next": {"page": "daofa", "id": id, "i": i}})
	opts.append({"label": "稍后再选", "next": null})
	return _ask(["\\C[6]%s\\C[0] %s突破奖励：自选一项" % [a.display_name(), R.name], "属性：稳定提升；道法：对特定打法大幅加成。"], opts)


## Z.rollDaofa（v0.45）：在没领悟的道法里随机一项；掷出的结果记在 pendingDaofaRoll，选定前返回、读档都不重掷。
## 本命兵／灵根转 Z.pickSpecialization，其余直接 Z.finishDaofa
static func _roll_daofa(s: XState, a: XActor, i: int) -> Dictionary:
	if not V045:
		return _roll_daofa_v028(s, a, i)
	var d := data(a)
	if d.pending.is_empty() or int(d.pending[0]) != i or i < 0 or i >= REALMS.size() or i > int(d.realm):
		return {}
	var left := DAOFA.filter(func(k): return not int(d.daofa.get(k, 0)))
	if left.is_empty():
		return {}
	var roll = d.get("pendingDaofaRoll")
	if not roll is Dictionary or int(roll.get("realm", -1)) != i or not left.has(str(roll.get("key", ""))):
		roll = {"realm": i, "key": left[_random_int(s, left.size())]}
		d.pendingDaofaRoll = roll
	var k := str(roll.key)
	if k == "benming" or k == "linggen":
		return _pick_specialization(s, a, i, k, 0)
	return _finish_daofa(s, a, i, k, 0, "")


## Z.pickSpecialization：可指定项每页 4 个（「指定「X」」），翻页，「随机（X）」，「稍后再选」（保留本次结果）；
## 没有可指定项时直接按随机项领悟
static func _pick_specialization(s: XState, a: XActor, i: int, k: String, page: int) -> Dictionary:
	var d := data(a)
	var roll = d.get("pendingDaofaRoll")
	if not roll is Dictionary or int(roll.get("realm", -1)) != i or str(roll.get("key", "")) != k or d.pending.is_empty() or int(d.pending[0]) != i or int(d.daofa.get(k, 0)):
		return {}
	var is_w := k == "benming"
	var pool: Array = weapon_types() if is_w else LINGGEN_ELEMENTS
	var names: Array = XDB.system().weaponTypes if is_w else XDB.system().elements
	var known := known_specs(s, k)
	var size := 4
	var pages := maxi(1, ceili(known.size() / float(size)))
	if roll.get("random") == null or not pool.has(int(roll.random)):
		roll.random = pool[_random_int(s, pool.size())]
	var rnd := int(roll.random)
	if known.is_empty():
		return _finish_daofa(s, a, i, k, rnd, "random")
	page = clampi(page, 0, pages - 1)
	var id := a.actor_id
	var opts := []
	for x in known.slice(page * size, (page + 1) * size):
		opts.append({"label": "指定「%s」" % names[x], "next": {"page": "daofa_done", "id": id, "i": i, "k": k, "value": x, "mode": "choose"}})
	if page > 0:
		opts.append({"label": "上一页", "next": {"page": "daofa_spec", "id": id, "i": i, "k": k, "p": page - 1}})
	if page + 1 < pages:
		opts.append({"label": "下一页", "next": {"page": "daofa_spec", "id": id, "i": i, "k": k, "p": page + 1}})
	opts.append({"label": "随机（%s）" % names[rnd], "next": {"page": "daofa_done", "id": id, "i": i, "k": k, "value": rnd, "mode": "random"}})
	opts.append({"label": "稍后再选", "next": null})
	return _ask(["领悟道法「%s」：" % DAOFA_NAME[k], "已完成试炼的武器可直接指定。" if is_w else "已领悟的元素可直接指定。",
		"第%d／%d页；稍后再选会保留本次结果。" % [page + 1, pages]], opts)


## Z.finishDaofa：核对仍是本次掷出的道法、指定项确实可指定，学会技能后记道法与所选项（d.spec），清掉 pendingDaofaRoll
static func _finish_daofa(s: XState, a: XActor, i: int, k: String, value: int, mode: String) -> Dictionary:
	var d := data(a)
	var roll = d.get("pendingDaofaRoll")
	if not roll is Dictionary or int(roll.get("realm", -1)) != i or str(roll.get("key", "")) != k or d.pending.is_empty() or int(d.pending[0]) != i or int(d.daofa.get(k, 0)):
		return {}
	var special := k == "benming" or k == "linggen"
	if special:
		var pool: Array = weapon_types() if k == "benming" else LINGGEN_ELEMENTS
		if not pool.has(value) or (mode == "choose" and not known_specs(s, k).has(value)):
			return {}
	var key := "daofa:" + k + (":%d" % value if special else "")
	var sid := skill_key(key)
	if not sid:
		return {}
	learn_key(a, key)
	if not a.skill_ids.has(sid):
		return {}
	d.daofa[k] = 1
	if not d.has("daofaStages"):
		d.daofaStages = {}
	d.daofaStages[k] = i
	if not d.get("spec") is Dictionary:
		d.spec = {}
	if special:
		d.spec[k] = value
	d.pending.pop_front()
	d.erase("pendingDaofaRoll")
	refresh_rewards(a)
	var names: Array = XDB.system().weaponTypes if k == "benming" else XDB.system().elements
	var label: String = str(DAOFA_NAME[k]) + ("·" + str(names[value]) if special else "")
	return _tell(["%s 领悟道法「%s」！" % [a.display_name(), label]], {"page": "pick", "id": a.actor_id})


## Z.weaponMenu（v0.45）：神兵之仙每页 4 个（［试炼完成］／［已领悟］），翻页、返回闭关首页、离开
static func _weapon_menu(s: XState, page := 0) -> Dictionary:
	if not V045:
		return _weapon_menu_v028(s)
	var sp := spec_state(s)
	var f := maxi(1, progress_floor(s))
	var names: Array = XDB.system().weaponTypes
	var ms := weapon_masters()
	var size := 4
	var pages := maxi(1, ceili(ms.size() / float(size)))
	page = clampi(page, 0, pages - 1)
	var opts := []
	for m in ms.slice(page * size, (page + 1) * size):
		var tag := "［试炼完成］" if _learned(sp.weaponTrials, m.wtype) else ("［已领悟］" if _learned(sp.w, m.wtype) else "")
		opts.append({"label": "%s（%s）%s" % [m.name, names[m.wtype], tag], "next": {"page": "weapon_start", "m": m}})
	if page > 0:
		opts.append({"label": "上一页", "next": {"page": "weapon", "p": page - 1}})
	if page + 1 < pages:
		opts.append({"label": "下一页", "next": {"page": "weapon", "p": page + 1}})
	opts.append({"label": "返回", "next": {"page": "retreat"}})
	opts.append({"label": "离开", "next": null})
	return _ask(["\\C[6]神兵试炼\\C[0]：第%d／%d页；领悟本命兵时可指定已完成的武器。" % [page + 1, pages],
		"对手采用第%d层守层者之力 ×%d。" % [f, WEAPON_TRIAL_SCALE], "此处主动挑战获胜才算完成；试炼不结算常规战利品。"], opts)


## Z.startWeaponTrial：核对仍是有效的神兵之仙、没有别的待开试炼；对手＝修行进度层守层者 ×2（不能逃、可以输）；打完不回菜单
static func _start_weapon(s: XState, m: Dictionary) -> Dictionary:
	# 原版另判 $gameParty.inBattle()：重制闭关菜单只在地图上跑，不用判
	if m.is_empty() or not pending_scale.is_empty() or not pending_trial.is_empty():
		return {}
	var valid := weapon_masters().any(func(x): return int(x.enemyId) == int(m.enemyId) and int(x.wtype) == int(m.wtype) and int(x.troopId) == int(m.troopId))
	if not valid:
		return {}
	var ref := trial_ref(s, 1)
	if not int(ref.enemyId):
		return {}
	ref.scale = WEAPON_TRIAL_SCALE
	pending_scale = {"ref": ref, "master": int(m.enemyId), "wtype": int(m.wtype), "troopId": int(m.troopId)}
	return {"lines": ["\\C[6]%s\\C[0]：「来，让我看看你配不配用%s。」" % [m.name, XDB.system().weaponTypes[int(m.wtype)]]], "options": [], "battle": int(m.troopId), "next": null}


# ---- v0.28 行为（XZhenqi.V045 = false 时用；照换源前 d1b41749 原样保留）----

## Z.weaponMasters：敌人备注 <CodexZhenqi: weapon N> 的神兵之仙，取首个成员是它的敌群
static func _weapon_masters_v028() -> Array:
	var out := []
	var re := RegEx.create_from_string("<CodexZhenqi:\\s*weapon\\s+(\\d+)>")
	for e in XDB.table("Enemies"):
		if not e is Dictionary:
			continue
		var m := re.search(str(e.get("note", "")))
		if m == null:
			continue
		for t in XDB.table("Troops"):
			if t is Dictionary and not t.get("members", []).is_empty() and int(t.members[0].enemyId) == int(e.id):
				out.append({"enemyId": int(e.id), "name": str(e.name), "wtype": int(m.get_string(1)), "troopId": int(t.id)})
				break
	return out


## 灵根可指定的元素：击败带 <Element Absorb: …> 的 Boss（1～9 号元素，第一次提示）。$gameSystem._codexZhenqiSpec.e
## 本命兵（.w）只由神兵试炼解锁：本场是神兵试炼、打倒的是那位神兵之仙、武器类型相符；第一次完成记 weaponTrials 并提示。
## enemies 含没出场的隐藏成员（troop_members）：原版 $gameTroop.members() 也算它们。
static func _unlock_specs_v028(s: XState, enemies: Array, b := {}) -> void:
	var sp := s.zhenqi_spec
	var re := RegEx.create_from_string("(?i)<Element Absorb:\\s*([\\d,\\s]+)>")
	var tag_re := RegEx.create_from_string("<CodexZhenqi:\\s*weapon\\s+(\\d+)>")
	var scaled: Dictionary = b.get("scaled", {})
	for e in enemies:
		var tm := tag_re.search(str(e.data().get("note", "")))
		var w := int(tm.get_string(1)) if tm else int(WEAPON_BOSS.get(e.enemy_id, 0))
		if not scaled.is_empty() and e.enemy_id == int(scaled.master) and w == int(scaled.wtype) and e.is_dead() and w:
			if not sp.has("weaponTrials"):
				sp.weaponTrials = {}
			sp.w[str(w)] = 1
			if not sp.weaponTrials.has(str(w)):
				sp.weaponTrials[str(w)] = 1
				_toast("神兵试炼完成：本命兵可指定「%s」" % str(XDB.system().weaponTypes[w]))
		if not XTianqiCombat.boss_or(e, is_boss_enemy(e)):
			continue
		for m in re.search_all(str(e.data().get("note", ""))):
			for x in m.get_string(1).split(","):
				var n := int(x.strip_edges()) if x.strip_edges().is_valid_int() else 0
				if LINGGEN_ELEMENTS.has(n) and not sp.e.has(str(n)):
					sp.e[str(n)] = 1
					# e.originalName()：神话敌人带「【神话】」前缀（EliteEnemy），不含同名后缀字母
					var oname: String = (XEnemy.elite_title() if e.elite else "") + str(e.data().get("name", ""))
					_toast("降服 %s：灵根可指定「%s」" % [oname, str(XDB.system().elements[n])])


## Z.rollDaofa：在没领悟的道法里随机一项；本命兵／灵根有已降服的武器类型／元素时可指定，否则随机
static func _roll_daofa_v028(s: XState, a: XActor, i: int) -> Dictionary:
	var d := data(a)
	var left := DAOFA.filter(func(k): return not int(d.daofa.get(k, 0)))
	var k: String = left[_random_int(s, left.size())]
	var id := a.actor_id
	if k == "benming" or k == "linggen":
		var is_w := k == "benming"
		var pool: Array = range(1, 13) if is_w else LINGGEN_ELEMENTS
		var names: Array = XDB.system().weaponTypes if is_w else XDB.system().elements
		var known_d: Dictionary = s.zhenqi_spec.w if is_w else s.zhenqi_spec.e
		var known := []
		for x in known_d:
			if pool.has(int(x)):
				known.append(int(x))
		known.sort()
		var rnd: int = pool[_random_int(s, pool.size())]
		var done := func(x: int) -> Dictionary:
			return {"page": "daofa_done", "id": id, "k": k, "i": i, "key": "daofa:%s:%d" % [k, x], "label": "%s·%s" % [DAOFA_NAME[k], names[x]]}
		if known.is_empty():
			return _daofa_done_v028(s, a, done.call(rnd))
		var opts := known.map(func(x): return {"label": "指定「%s」" % names[x], "next": done.call(x)})
		opts.append({"label": "随机（%s）" % names[rnd], "next": done.call(rnd)})
		return _ask(["领悟道法「%s」：" % DAOFA_NAME[k], "已降服过的首领可让你指定%s。" % ("武器类型" if is_w else "元素")], opts)
	return _daofa_done_v028(s, a, {"page": "daofa_done", "id": id, "k": k, "i": i, "key": "daofa:" + k, "label": DAOFA_NAME[k]})


static func _daofa_done_v028(_s: XState, a: XActor, node: Dictionary) -> Dictionary:
	var d := data(a)
	d.daofa[str(node.k)] = 1
	if not d.has("daofaStages"):
		d.daofaStages = {}
	d.daofaStages[str(node.k)] = int(node.i)
	learn_key(a, str(node.key))
	d.pending.pop_front()
	refresh_rewards(a)
	return _tell(["%s 领悟道法「%s」！" % [a.display_name(), node.label]], {"page": "pick", "id": a.actor_id})


## Z.weaponMenu：神兵之仙列表（［试炼完成］／［已领悟·未完成试炼］）、返回闭关首页、离开
static func _weapon_menu_v028(s: XState) -> Dictionary:
	var sp := s.zhenqi_spec
	var f := maxi(1, progress_floor(s))
	var names: Array = XDB.system().weaponTypes
	var opts := []
	var ms := weapon_masters()
	for k in range(ms.size()):
		var m: Dictionary = ms[k]
		var w := str(m.wtype)
		var tag := "［试炼完成］" if sp.get("weaponTrials", {}).has(w) else ("［已领悟·未完成试炼］" if sp.w.has(w) else "")
		opts.append({"label": "%s（%s）%s" % [m.name, names[m.wtype], tag], "next": {"page": "weapon_start", "k": k}})
	opts.append({"label": "返回", "next": {"page": "retreat"}})
	opts.append({"label": "离开", "next": null})
	return _ask(["\\C[6]神兵试炼\\C[0]：降服神兵之仙，领悟道法「本命兵」时即可指定该武器类型。",
		"对手强度＝第%d层守层者 ×%d。须在此主动挑战并获胜，野外击败同名首领不算完成。" % [f, WEAPON_TRIAL_SCALE]], opts)


## Z.startWeaponTrial：对手＝修行进度层守层者 ×2（不能逃、可以输）；打完不回菜单
static func _start_weapon_v028(s: XState, k: int) -> Dictionary:
	var m: Dictionary = weapon_masters()[k]
	var ref := trial_ref(s, 1)
	ref.scale = WEAPON_TRIAL_SCALE
	pending_scale = {"ref": ref, "master": m.enemyId, "wtype": m.wtype, "troopId": m.troopId}
	return {"lines": ["\\C[6]%s\\C[0]：「来，让我看看你配不配用%s。」" % [m.name, XDB.system().weaponTypes[m.wtype]]], "options": [], "battle": int(m.troopId), "next": null}
