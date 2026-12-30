class_name XXmasRewards
extends RefCounted
## T800 圣诞活动 E 卡：活动结算、坐骑保底与圣诞老人套装的掉落效果（只西游档，天启篇零改动）。
## 依据：私密仓 重制设定/圣诞活动_v0.6_整理稿.md 第三节「圣诞老人套装效果」「特殊挑战掉落（坐骑）」；
##       协作交接/核查报告/圣诞_接口审_小o.md 3.5 与第六节 E 行。
##
## 一、套装 351（帽袍裤靴＋之影＋礼物袋）
##   - 八维：4 件、6 件写在表外 EquipSuits 351（XEquipSuits 按穿戴者照常累计，替补穿着也有自己的八维）。
##   - 掉落效果（2 件掉率、4 件再提升＋打败首领多掷一次、6 件品质上浮）**不进套装表的 bResult**：原版 team_drop_factor
##     按 s.members() 含替补累计套装掉率，这里只看出战者，全队取件数最高的那一个人（不相加、不叠乘）。
##   - 掉率只放大单独掷概率的普通行：原始分母 > 1 的 dropItems 行、<Enemy Drops> 里低于 100% 的行。
##     分母 ≤ 1／100% 的行算数据上的必掉，不放大；首通、奖杯事件、洪荒奖励、元素之王赐福、活动坐骑、热红酒都不经过这些行。
##   - 4 件多掷：每只打败的首领（XEnemy.boss_id）在胜利结算时把它的普通概率行再掷一次（同一场快照、独立子流、每场只一次），
##     照常过挂机／屏蔽过滤；带 xmas_extra 标记，倒下即发的锁着时也在胜利时发。
##   - 6 件上浮：胜利／倒下入包的非活动装备，有几率在七档品质上升一档，最高不朽（神话不动、不降），只改品质与颜色，不重掷词缀。
## 二、树顶坐骑（固定率，不吃任何掉率加成、不吃 4 件多掷）：四只各自独立掷、各自记保底，保底按存档记（天灾／洪荒分开记）。
##   凛冬巨型雪橇犬 任何难度 1/50；圣冬麋鹿 困难起 1/120；圣冬麋鹿王 第三档天灾 1/500、真洪荒 1/300；
##   圣诞老人的雪橇 第三档天灾 1/888、真洪荒 1/666。保底：连续 N−1 次合格胜利没出，第 N 次必出（同元素之王赐福）。
##   只算不写：rewards() 算出本场结果放 logic 的 meta，grant 时 commit 才发进背包并写保底；实例真入包才清保底、记获得史。
## 三、树根：胜利给热红酒（按档，占位数），不吃掉率。
## 难度按 XXmasTrial 开战快照（ctx.difficulty 已夹到 2～6、真洪荒 8；save_difficulty 原值；honghuang 真洪荒标志）。
##
## 数值都是占位（Kyo 定先按占位上线、测完再调），常量集中在下面。

static var ENABLED := true

const META := "xmas_rewards"         # 本场结算（logic 的 meta）
const META_EXTRA := "xmas_extra_drops"
const SECTION := "rewards"           # 存档 flags.xmas_2026.rewards
const HISTORY_MOUNTS := "mounts"     # 本档获得史：拿到过的活动坐骑底号（I 卡「驯鹿成群」读，合成消费不删）

# ---- 套装（占位数值） ----
const SUIT_ID := 351
const SUIT_NAME := "圣诞老人套装"
## 出战者里件数最高那人达到的门槛 → 普通概率行掉率加成（相加后乘进该行；4 件是总数，不是在 2 件上再加）
const DROP_BONUS := {2: 0.3, 4: 0.6}
const EXTRA_ROLL_PIECES := 4
const UPLIFT_PIECES := 6
const UPLIFT_CHANCE := 0.15
## 八维倍率（4 件、6 件各一档，满足的档位都生效，同 GT_EquipSuitCore）
const PARAM_RATE_4 := 1.1
const PARAM_RATE_6 := 1.25

## 七档 → 升一档后写的旧档品质与颜色（itemGrades：0/1 普通、2 优秀、3 精良、4 史诗、5～7 传说、8～11/13 不朽、12/14/15 神话）
const GRADE_IMMORTAL := 5
const UPLIFT_TO := {0: [2, 2], 1: [3, 3], 2: [4, 4], 3: [6, 6], 4: [8, 9]}

# ---- 树根热红酒（占位：第一～三档每胜） ----
const ROOT_WINE := [1, 2, 3]

# ---- 树顶坐骑 ----
const DIFF_HARD := 4
const DIFF_CALAMITY := 6
## key：保底计数键；n：分母＝保底次数
const MOUNT_DOG := {"id": XXmas.ARMOR_MOUNT_DOG, "key": "dog", "n": 50}
const MOUNT_ELK := {"id": XXmas.ARMOR_MOUNT_ELK, "key": "elk", "n": 120}
const MOUNT_KING_6 := {"id": XXmas.ARMOR_MOUNT_ELK_KING, "key": "king_6", "n": 500}
const MOUNT_KING_HH := {"id": XXmas.ARMOR_MOUNT_ELK_KING, "key": "king_hh", "n": 300}
const MOUNT_SLEIGH_6 := {"id": XXmas.ARMOR_MOUNT_SLEIGH, "key": "sleigh_6", "n": 888}
const MOUNT_SLEIGH_HH := {"id": XXmas.ARMOR_MOUNT_SLEIGH, "key": "sleigh_hh", "n": 666}


# ==== 表外记录：套装 351 ====

static func xmas_register_records() -> void:
	XXmasRecords.register_rec("EquipSuits", SUIT_ID, suit_rec())


static func _bonus(pieces: int, param_rate: float) -> Dictionary:
	var pr := []
	for i in 8:
		pr.append(param_rate)
	return {"requirePieces": pieces, "states": [], "statesResist": [], "skills": [],
		"paramPlus": [0, 0, 0, 0, 0, 0, 0, 0], "paramRate": pr,
		"xparamPlus": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "xparamRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"sparamPlus": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "sparamRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"bResultPlus": [0, 0, 0], "bResultRate": [1.0, 1.0, 1.0]}


## 套装表记录：只放八维（掉落效果不进 bResult，见文件头）
static func suit_rec() -> Dictionary:
	return {"id": SUIT_ID, "name": SUIT_NAME, "bonuses": [_bonus(4, PARAM_RATE_4), _bonus(6, PARAM_RATE_6)]}


## 装备详情的套装行（gear_info 调；不是圣诞套返回 []）：[{req, text}]，玩家可见文字草稿待小A 审
static func suit_lines(suit_id: int) -> Array:
	if suit_id != SUIT_ID:
		return []
	return [
		{"req": 2, "text": "普通掉落率 +%d%%（仅出战角色生效，不含活动坐骑）" % roundi(float(DROP_BONUS[2]) * 100.0)},
		{"req": 4, "text": "全属性 +%d%%；普通掉落率提升至 +%d%%；击败首领额外判定 1 次掉落（不含活动坐骑）" % [roundi((PARAM_RATE_4 - 1.0) * 100.0), roundi(float(DROP_BONUS[4]) * 100.0)]},
		{"req": 6, "text": "全属性额外 +%d%%；掉落装备 %d%% 概率品质提升 1 阶（上限不朽）" % [roundi((PARAM_RATE_6 - 1.0) * 100.0), roundi(UPLIFT_CHANCE * 100.0)]},
	]


## R1 P3-1：正式装备详情（XHelpCard.detail_rows：gear_detail／skin_gear_detail）与悬浮说明卡（XHelpCard.content）的套装行。
## 照 T778 招牌套（XTianqiSuits.signature_note_view）的写法把 2／4／6 件效果追加进备注；只在套装 351 已登记（西游档）时生效，
## 启封档、不是圣诞套装件的原样返回
static func suit_note_view(obj: Dictionary) -> Dictionary:
	if obj.is_empty() or not (obj.has("wtypeId") or obj.has("atypeId")) or XTianqi.active(XState.current):
		return obj
	var eq = obj.get("equipment", {})
	if not eq is Dictionary or not (eq.get("suits", []) as Array).any(func(v): return int(v) == SUIT_ID):
		return obj
	if XDB.rec("EquipSuits", SUIT_ID).is_empty():
		return obj
	var lines := []
	if str(obj.get("note", "")) != "":
		lines.append(str(obj.note))
	var rows := suit_lines(SUIT_ID)
	rows.reverse()  # APs 每条插在同一位置（后插的在前），倒着追加，显示才是 2→4→6 件
	for row in rows:
		lines.append("<pos=APs text=\\c[3]套装：%s（%d 件）%s size=18 color=rgba(255,255,255,1) line=false align=0>" % [SUIT_NAME, int(row.req), str(row.text)])
	var o := obj.duplicate()
	o["note"] = "\n".join(lines)
	return o


# ==== 套装件数与掉率 ====

static func _xiyou_ok(s) -> bool:
	return ENABLED and s != null and XXmas.is_xiyou_save(s) and not XTianqi.active(s)


## 出战者里圣诞套件数最高那人的件数（替补不算）
static func suit_pieces(members: Array) -> int:
	var best := 0
	for a in members:
		if a is XActor:
			best = maxi(best, int(XEquipSuits.counts(a).get(SUIT_ID, 0)))
	return best


static func bonus_of(pieces: int) -> float:
	var b := 0.0
	for need in DROP_BONUS:
		if pieces >= int(need):
			b = maxf(b, float(DROP_BONUS[need]))
	return b


## 本场普通概率行的倍率（XBattleLogic.drop_chances 调）；不适用时 1.0
static func drop_mult(logic) -> float:
	if logic == null or not _xiyou_ok(logic.state):
		return 1.0
	return 1.0 + bonus_of(suit_pieces(logic.actors))


## 图鉴／地图预览（XMapTransfer.drops 调）：按当前档的出战成员
static func preview_mult(s) -> float:
	if not _xiyou_ok(s):
		return 1.0
	return 1.0 + bonus_of(suit_pieces(s.battle_members()))


## 这一行算不算「单独掷概率」：dropItems 原始分母 > 1、<Enemy Drops> 低于 100%
static func row_rolls(denominator: float) -> bool:
	return denominator > 1.0


# ==== 4 件：打败首领多掷一次 ====

## 胜利结算时每只打败的首领把普通概率行再掷一次（rewards() 只掷一次，结果缓存在 meta）
static func extra_drops(logic) -> Array:
	if logic == null:
		return []
	if logic.has_meta(META_EXTRA):
		return (logic.get_meta(META_EXTRA) as Array).duplicate(true)
	var out := []
	var s = logic.state
	if _xiyou_ok(s) and logic.random != null and suit_pieces(logic.actors) >= EXTRA_ROLL_PIECES:
		for e in logic.enemies:
			if e.hidden or e.is_alive() or e.zq_trial_loot or not XEnemy.boss_id(int(e.enemy_id)):
				continue
			var sid: String = logic.stable_id(e)
			var sub: XRandomStream = logic.random.xmas_for(sid + "|xmas_extra")
			var rolled := []
			for c in logic.drop_chances(e):
				if c.has("sig") or bool(c.get("xmas_sure", false)):
					continue
				if sub.next_float("xmas_extra", sid) < float(c.chance):
					rolled.append(XBattleLogic._drop_entry(c))
			for d in XPingbi.filter_drops(s, XHangUp.shield_drops(s, rolled)):
				d["xmas_extra"] = true
				out.append(d)
	logic.set_meta(META_EXTRA, out)
	return out.duplicate(true)


# ==== 6 件：品质上浮 ====

static func uplift_on(logic) -> bool:
	return logic != null and _xiyou_ok(logic.state) and suit_pieces(logic.actors) >= UPLIFT_PIECES


## 七档里升一档（最高不朽）。返回改了没有；活动件、没有品质标记、已是不朽／神话的不动
static func uplift_item(item: Dictionary) -> bool:
	if XXmasGear.is_xmas(item) or not XQuality.has_quality(item):
		return false
	var g := XQuality.grade(item)
	if g >= GRADE_IMMORTAL or not UPLIFT_TO.has(g):
		return false
	var to: Array = UPLIFT_TO[g]
	var meta: Dictionary = item.meta
	var as_str: bool = meta.get("quality") is String
	meta["quality"] = str(to[0]) if as_str else int(to[0])
	if meta.has("ici") or as_str:
		meta["ici"] = str(to[1]) if meta.get("ici") is String or as_str else int(to[1])
	item["xmas_uplift"] = true
	return true


## gain_drops 发完一件后调：背包里 from 之后新加的实例各掷一次
static func uplift_new(logic, from: int) -> void:
	var s: XState = logic.state
	for i in range(maxi(0, from), s.gear.size()):
		var item = s.gear[i]
		if not item is Dictionary or XXmasGear.is_xmas(item) or not XQuality.has_quality(item) or XQuality.grade(item) >= GRADE_IMMORTAL:
			continue
		if logic.random.xmas_for("xmas_uplift").next_float("xmas_uplift", str(item.get("instanceId", i))) < UPLIFT_CHANCE:
			uplift_item(item)


# ==== 树顶坐骑与树根热红酒 ====

## 这一场有资格掷的坐骑（按开战快照）
static func mount_plan(ctx: Dictionary) -> Array:
	if ctx.is_empty() or str(ctx.get("kind", "")) != XXmasTrial.KIND_TOP:
		return []
	var hh := bool(ctx.get("honghuang", false))
	var out := [MOUNT_DOG]
	if hh or int(ctx.get("difficulty", 0)) >= DIFF_HARD:
		out.append(MOUNT_ELK)
	if int(ctx.get("tier", -1)) == 2:
		if hh:
			out.append(MOUNT_KING_HH)
			out.append(MOUNT_SLEIGH_HH)
		elif int(ctx.get("save_difficulty", 0)) == DIFF_CALAMITY:
			out.append(MOUNT_KING_6)
			out.append(MOUNT_SLEIGH_6)
	return out


static func root_wine(ctx: Dictionary) -> int:
	if ctx.is_empty() or str(ctx.get("kind", "")) != XXmasTrial.KIND_ROOT:
		return 0
	var t := int(ctx.get("tier", -1))
	return int(ROOT_WINE[t]) if t >= 0 and t < ROOT_WINE.size() else 0


## 存档里各坐骑的保底计数（只读，不建键）
static func pity_of(s, key: String) -> int:
	var r = XXmas.peek_section(s, SECTION, {})
	if not r is Dictionary or not r.get("pity") is Dictionary:
		return 0
	return maxi(0, int(r.pity.get(key, 0)))


static func _pity_dict(s) -> Dictionary:
	var r = XXmas.ensure_section(s, SECTION)
	if not r.get("pity") is Dictionary:
		r["pity"] = {}
	return r.pity


## 本场活动结算（XBattleLogic.rewards 调，只算一次、不写存档）：返回坐骑掉落项（kind 3、带 xmas_mount），热红酒记在 meta
static func battle_drops(logic) -> Array:
	if logic == null:
		return []
	if logic.has_meta(META):
		return (logic.get_meta(META).drops as Array).duplicate(true)
	var out := []
	var s = logic.state
	if not _xiyou_ok(s) or logic.random == null:
		return out
	var ctx := XXmasTrial.context(logic)
	if ctx.is_empty():
		return out
	var plan := []
	for m in mount_plan(ctx):
		var key := str(m.key)
		var n := int(m.n)
		var before := pity_of(s, key)
		var hit: bool = logic.random.xmas_for("xmas|" + key).next_float("xmas_mount", key) < 1.0 / float(n)
		var by_pity := false
		if not hit and before + 1 >= n:
			hit = true
			by_pity = true
		plan.append({"id": int(m.id), "key": key, "n": n, "before": before, "hit": hit, "pity": by_pity})
		if hit:
			out.append({"kind": 3, "id": int(m.id), "xmas_mount": true, "xmas_key": key})
	logic.set_meta(META, {"wine": root_wine(ctx), "plan": plan, "drops": out, "committed": false, "granted": []})
	return out.duplicate(true)


## 胜利发奖（XBattleLogic.grant 调）：发坐骑进背包、写保底与获得史、加热红酒。只写一次
static func commit(logic, r: Dictionary) -> void:
	if logic == null or not logic.has_meta(META):
		return
	var m: Dictionary = logic.get_meta(META)
	if bool(m.committed):
		return
	m["committed"] = true
	var s = logic.state
	if not _xiyou_ok(s):
		return
	var wine := int(m.wine)
	if wine > 0:
		XXmas.add_wine(s, wine)
		logic.victory_texts.append("获得 %s ×%d" % [XXmas.CURRENCY_NAME, wine])
	var kept := {}  # 结算里还在的坐骑项（被别处清掉的不发）
	for d in r.get("drops", []):
		if d is Dictionary and bool(d.get("xmas_mount", false)):
			kept[str(d.get("xmas_key", ""))] = true
	if m.plan.is_empty():
		return
	var pity := _pity_dict(s)
	for p in m.plan:
		var key := str(p.key)
		if not bool(p.hit):
			pity[key] = int(p.before) + 1
			continue
		var inst := XXmasGear.grant(s, "armor", int(p.id)) if kept.has(key) else {}
		if inst.is_empty():
			pity[key] = int(p.before) + 1  # 没真入包：这场照没出记，下一场合格胜利到线仍补
			continue
		pity[key] = 0
		XXmas.record_history(s, HISTORY_MOUNTS, int(p.id))
		XXmasAchievements.on_mount_obtained(s, int(p.id))  # xmas-integ：I 卡驯鹿成群（真入包才算）
		(m.granted as Array).append(int(p.id))
		if XTestMode.enabled():
			print("[XTestMode] T800 圣诞坐骑：%s 掉落（%s，保底计数 %d → 0）" % [str(inst.get("name", "")), "保底" if bool(p.pity) else "自然", int(p.before)])
