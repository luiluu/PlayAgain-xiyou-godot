class_name XTianqiMiemieziSoul
extends RefCounted
## 【cc·天启篇·T921·未经审查】咩咩子的「灭龙之荒魂」（掉落、保底）和棘王进阶（奉神老妪「进阶」页多的那一阶）。
## 依据：私密仓《天启篇_芙空与咩咩子_进阶与解锁_v0.2》3.2～3.4、第五节、第六节卡四；文字照《T930_新稿文字统一》第三节。
## - 荒魂是表外物品 3425（记录在 XTianqiFukongParts.ITEMS，只在启封档读得到）。
## - 掉落（XDungeon.battle_finished → after_run）：只认 19 层副本「古龙祭坛」（地图 54）的普拉顿（敌群 221），且在副本里（七首之龙借用同一敌群，不走这里）。
##   按副本档位攒 1～4 点，每点有固定几率直接出，攒满必出，出了清零；换档不清零，败退、离开都留着。不吃掉率和难度加成。
##   咩咩子没开放、不在队、已是棘王、已有一团（方桌仓库里的也算）：不掉，进度不动。
## - 随机同芙空的稀有料：由存档种子和本档第几趟算出，读档重打结果一样。存档：flags.tianqi.miemiezi 的 prog、runs，缺当 0。
## - 进阶：XAdvance 的 rank／row／missing／advance 遇到咩咩子转到这里。是不是棘王只认存档里的 king 一处，不另记进阶次数；
##   先查条件再一次做完（写棘王 → 扣金钱 → 扣荒魂），已是棘王就没有下一阶，不会重复扣。
## 开关：ENABLED＝false 不掉、没有这一阶。

static var ENABLED := true

const SOUL := XTianqiFukongParts.SOUL
const MAP := 54
const TROOP := 221
const POINT_RATE := 0.0025
const POINT_CAP := 400
const GOLD := 100000      # 金钱重构关着时的价；开着时取启封第一阶现行价
const TEXT_MISS := "荒魂在龙骸深处躁动（进度 %d/%d）。"


static func on(s) -> bool:
	return ENABLED and s is XState and XTianqiFukongParts.on(s) and not XTianqiPlaceholders.hidden(XTianqiFukong.ACTOR_MIEMIEZI, s)


# ---- 掉落 ----

static func open(s) -> bool:
	return on(s) and s.party.has(XTianqiFukong.ACTOR_MIEMIEZI) and not XTianqiMiemiezi.is_king_saved(s) \
		and XTianqiFukongParts.owned(s, SOUL) == 0


static func progress(s: XState) -> int:
	var d = XTianqiSave.peek(s, XTianqiMiemiezi.SAVE_SECTION)
	return int(d.get("prog", 0)) if d is Dictionary else 0


## 事件战斗打赢（XDungeon.battle_finished）：返回要弹的提示。掷中时东西已进背包，特效只是画面
static func after_run(s, troop: int, map_id: int) -> Array:
	if troop != TROOP or map_id != MAP or not open(s) or not XDungeon.inside(s) or XTianqiQiyin.current() != "":
		return []
	var points := clampi(int(s.variable(XDungeon.VAR_TIER)), 1, 4)
	var d: Dictionary = XTianqiSave.section(s, XTianqiMiemiezi.SAVE_SECTION)
	var prog := int(d.get("prog", 0)) + points
	var runs := int(d.get("runs", 0))
	var roll := XTianqiRandom.drop_hash(int(XTianqiDrop.store(s).get("seed", 0)), "miemiezi_soul", runs)
	d["runs"] = runs + 1
	if prog < POINT_CAP and roll >= POINT_RATE * points:
		d["prog"] = prog
		return [TEXT_MISS % [prog, POINT_CAP]]
	d["prog"] = 0
	var rec := XDB.rec("Items", SOUL)
	var wisp := XTianqiSoulWisp.can_play()
	if wisp:   # 雾火绕一圈落进背包之后再出稀有掉落特效
		XDropFx.suppress_push()
	s.gain_item(SOUL, 1)
	if wisp:
		XDropFx.suppress_pop()
		XTianqiSoulWisp.play(func():
			if is_same(s, XState.current):
				XDropFx.emit_drop(s, rec, {"source": "gain_item"}))
	return [XTianqiFukongParts.TEXT_GOT % ("「%s」" % str(rec.get("name", "")))]


# ---- 进阶（XAdvance 转过来） ----

static func owns(s, actor_id: int) -> bool:
	return actor_id == XTianqiFukong.ACTOR_MIEMIEZI and on(s)


static func rank(s: XState) -> int:
	return 1 if XTianqiMiemiezi.is_king_saved(s) else 0


## 进阶表那一行的样子；已是棘王返回 null（没有下一阶）
static func row(s: XState):
	if XTianqiMiemiezi.is_king_saved(s):
		return null
	var gold := XTianqiMoney.advance_gold(s, 0)
	return {"id": 0, "actor": XTianqiFukong.ACTOR_MIEMIEZI, "num": 0, "max": 1, "level": XTianqiMiemiezi.KING_LEVEL,
		"gold": gold if gold >= 0 else GOLD, "items": [[SOUL, 1]], "learn": learns(s), "forget": []}


## 进阶后学会的（现在的等级，不到门槛按门槛算），已经会的不列
static func learns(s: XState) -> Array:
	var a := s.actor(XTianqiFukong.ACTOR_MIEMIEZI)
	var lv := maxi(int(a.level), XTianqiMiemiezi.KING_LEVEL)
	return XTianqiFukong.learn_table_for("miemiezi_king").filter(func(r): return int(r.level) <= lv and not a.skill_ids.has(int(r.skillId))) \
		.map(func(r): return int(r.skillId))


## 荒魂存在仓库里时说清楚要取出；其余照 XAdvance 原来的写法
static func stored_text(s: XState, item_id: int) -> String:
	if item_id != SOUL or not on(s) or s.item_count(SOUL) > 0 or XTianqiFukongParts.owned(s, SOUL) == 0:
		return ""
	return "请先从仓库取出「%s」" % str(XTianqiFukongParts.ITEMS[SOUL].name)


## 咩咩子倒下时不能进阶（和芙空铁匠升阶口径一致）
static func lack(s: XState, a: XActor) -> Array:
	if a != null and owns(s, a.actor_id) and not a.is_alive():
		return ["咩咩子已倒下，恢复后再来"]
	return []


## 一次做完；条件不够或已是棘王什么都不动，返回 false
static func advance(s: XState, a: XActor) -> bool:
	if a == null or not owns(s, a.actor_id) or not is_same(s, XState.current):
		return false
	var r = row(s)
	if r == null or not XAdvance.missing(s, a).is_empty():
		return false
	XTianqiFukong.set_miemiezi_king(a, true)
	if not XTianqiMiemiezi.is_king_saved(s):
		return false
	s.gain_gold(-int(r.gold))
	s.gain_item(SOUL, -1)
	a.refresh_passive()
	return true


## 确认框正文（T930：消耗荒魂、不可恢复；金钱另起一行）
static func confirm_body(s: XState) -> String:
	var r = row(s)
	if r == null:
		return ""
	return "消耗「%s」×1，不可恢复。\n花费%s %s。" % [str(XTianqiFukongParts.ITEMS[SOUL].name), str(XDB.system().get("currencyUnit", "")), XXiyouNumber.grouped(int(r.gold))]


## 演出（XTianqiAwakenShow）要的东西
static func show_data(a: XActor, learned: Array) -> Dictionary:
	return {"kind": "king", "from": XTianqiFukongRelic.icon(int(XTianqiFukongParts.ITEMS[SOUL].icon)), "to": XTianqiFukongRelic.icon(XTianqiFukongRelic.ICON_SKULL_KING),
		"battler": str(a.data().get("battlerName", "")), "title": XAdvance.DONE_TEXT, "sub": "咩咩子已成为棘王，习得以下技能", "skills": learned}
