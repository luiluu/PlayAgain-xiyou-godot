class_name XTianqiFukongRelic
extends RefCounted
## 【cc·天启篇·T918·未经审查】芙空（181）、咩咩子（182）的专属法宝：天赫龙核（三形态）、万龙头骨。
## 依据：私密仓《天启篇_芙空与咩咩子_进阶与解锁_v0.2》2.1、3.1；名字和文字照《T930_新稿文字统一》第三节。
## - 只在启封档读得到：护甲 8121～8124 是表外记录（XDB.rec → has_armor／armor_rec），原表不加行，西游档零改动。
## - 入队绑定、浸染、喂入、不能卖／喂掉都走本命表（jinran.json 的 benming：181 base 8121、forms 8122／8123；182 base 8124）。
## - 每级成长照 T913 五条悟眼罩（XGojo.FABAO_NOTE）同一组数，两人主攻是物攻，把物攻、魔攻两项对调。
## - 升阶（卡二 XTianqiFukongParts）原地换形态：set_form 只换名字、说明、图标、备注和底本号，实例号、等级、经验、浸染、宝珠、锁定都不动。
## - 联动只认身上穿着的那件，换形态后只剩新的那条：
##   天赫龙核 开战龙气 +1；·坠星 高空俯冲爆破后龙气 +1；·黑脉 侵蚀被引爆后残留 1 层（引爆层数最多的那个，一样多取排前面的）；
##   万龙头骨 平时开战棘刺 +2，棘王每场首次剥落金刚棘后长回 1 层。
## - 棘王进阶（以后的卡）只要照常调 XTianqiFukong.set_miemiezi_king，头骨的图标和卡面跟着换（sync_skull），底本号不变。
## 开关：ENABLED＝false 两件法宝都没有记录；LINK_* 逐条关联动；PER_BATTLE＝true 时坠星、黑脉两条由「每 2 回合 1 次」改每场 1 次（设计 2.1 的退法）。

static var ENABLED := true
static var LINK_CORE := true
static var LINK_STAR := true
static var LINK_VEIN := true
static var LINK_SKULL := true
static var LINK_SKULL_KING := true
static var PER_BATTLE := false

const CORE := 8121
const CORE_STAR := 8122
const CORE_VEIN := 8123
const SKULL := 8124
const CORES := [CORE, CORE_STAR, CORE_VEIN]
const ARMORS := [CORE, CORE_STAR, CORE_VEIN, SKULL]
const FORM_OF_ROUTE := {"base": CORE, "red": CORE_STAR, "alien": CORE_VEIN}

const TEMPLATE_ARMOR := 4581  # 宿傩「神武解」（同眼罩）
const SLOT_TYPE := 13
const LINK_GAP := 2           # 每 2 回合限 1 次
const START_QI := 1
const START_SPIKES := 2

## 同 XGojo.FABAO_NOTE，物攻、魔攻对调（天启篇数据校验.py 读这一行，并查和眼罩那组对得上）
const FABAO_NOTE := "\n<Magic Weapon>\n<Init Exp: 0>\n<Init Level: 1>\n<Max Level: 888>\n<mhp Param +17 per Level>\n<mmp Param +19 per Level>\n<atk Param +32 per Level>\n<def Param +17 per Level>\n<mat Param +15 per Level>\n<mdf Param +17 per Level>\n<agi Param +18 per Level>\n<luk Param +15 per Level>\n<quality:9>\n<ici:9>"

const LORE_CORE := "天坠巨龙躯壳焚尽，唯有这颗龙核仍在搏动。"
const LORE_SKULL := "每吞噬一头巨龙，头骨额面便多浮现一张龙首。"
const NAMES := {CORE: "天赫龙核", CORE_STAR: "天赫龙核·坠星", CORE_VEIN: "天赫龙核·黑脉", SKULL: "万龙头骨"}

# ---- 图标（content/tianqi/fukong_miemiezi_icons/NN.png，32×32；XUI.icon_texture 分流；发行包不带） ----
const ICON_BASE := 360000
const ICON_COUNT := 11
const ICON_DIR := "res://content/tianqi/fukong_miemiezi_icons/"
const ICONS := {CORE: 1, CORE_STAR: 2, CORE_VEIN: 3, SKULL: 4}
const ICON_SKULL_KING := 5
static var _icons := {}

static var _recs := {}


static func on(s = null) -> bool:
	return ENABLED and XTianqiFukong.ENABLED and XTianqi.active(s if s != null else XState.current)


static func icon(n: int) -> int:
	return ICON_BASE + n


static func is_icon(index: int) -> bool:
	return index > ICON_BASE and index < ICON_BASE + ICON_COUNT


static func icon_texture(index: int) -> AtlasTexture:
	if _icons.has(index):
		return _icons[index]
	var p := ICON_DIR + "%02d.png" % (index - ICON_BASE)
	if not ResourceLoader.exists(p):
		return null
	var a := AtlasTexture.new()
	a.atlas = load(p)
	a.region = Rect2(Vector2.ZERO, a.atlas.get_size())
	_icons[index] = a
	return a


# ---- 装备记录 ----

static func has_armor(id: int) -> bool:
	return ARMORS.has(id) and on()


static func armor_rec(id: int, base_table: Array) -> Dictionary:
	return _build(id, id == SKULL and XTianqiMiemiezi.is_king_now(), base_table) if has_armor(id) else {}


## 效果行（T930 第三节）
static func effect_text(id: int, king := false) -> String:
	var limit := "每场" if PER_BATTLE else "每 %d 回合" % LINK_GAP
	match id:
		CORE:
			return "开战时龙气 +%d" % START_QI
		CORE_STAR:
			return "施放「高空俯冲爆破」后，龙气 +1（%s限 1 次）" % limit
		CORE_VEIN:
			return "目标身上的「侵蚀」被引爆后，残留 1 层「侵蚀」（%s限 1 次）" % limit
		SKULL:
			return "每场首次剥落「金刚棘」后，立即长回 1 层" if king else "开战时棘刺 +%d" % START_SPIKES
	return ""


static func _build(id: int, king: bool, base_table: Array) -> Dictionary:
	var key := "%d:%s:%s" % [id, king, PER_BATTLE]
	if _recs.has(key):
		return _recs[key]
	if base_table.size() <= TEMPLATE_ARMOR or not base_table[TEMPLATE_ARMOR] is Dictionary:
		return {}
	var actor := XTianqiFukong.ACTOR_MIEMIEZI if id == SKULL else XTianqiFukong.ACTOR_FUKONG
	var who := XTianqiPlaceholders.name_of(actor)
	var r: Dictionary = (base_table[TEMPLATE_ARMOR] as Dictionary).duplicate(true)
	r.id = id
	r.name = NAMES[id]
	r.description = "法宝\n" + (LORE_SKULL if id == SKULL else LORE_CORE)
	r.iconIndex = icon(ICON_SKULL_KING if king else int(ICONS[id]))
	r.price = 0
	r.traits = []
	r.note = "<req_level:1>\n<req_actors: %d>\n<pos=APs text=\\c[2]专属：%s size=18 color=rgba(255,255,255,1) line=false align=0>\n<pos=APs text=\\c[1]效果：%s size=18 color=rgba(255,255,255,1) line=false align=0>" % [actor, who, effect_text(id, king)]
	r.note += FABAO_NOTE
	r.meta = XTianqiSkills.parse_meta(r.note)
	if r.get("equipment") is Dictionary:
		r.equipment.requirements = {"actors": [actor]}
		r.equipment.variance = 0
	_recs[key] = r
	return r


# ---- 原地换形态 ----

## 把实例从 old 记录的样子换成 neu 的样子：实例自己多出来的（改过的名字、词条说明、备注行、meta）留着，其余字段不动
static func _reshape(item: Dictionary, old: Dictionary, neu: Dictionary) -> void:
	for k in ["name", "baseName", "description", "tianqi_desc_base", "note"]:
		if item.has(k):
			var field: String = {"baseName": "name", "tianqi_desc_base": "description"}.get(k, k)
			var was := str(item[k])
			item[k] = str(neu[field]) if was == str(old[field]) else was.replace(str(old[field]), str(neu[field]))
	var meta: Dictionary = item.get("meta", {})
	for k in old.meta:
		if not neu.meta.has(k):
			meta.erase(k)
	for k in neu.meta:
		if not old.meta.has(k):
			meta[k] = neu.meta[k]
	item.meta = meta
	item.iconIndex = neu.iconIndex
	if int(item.get("id", 0)) == int(old.id):
		item.id = neu.id
	item.base = float(neu.id)


## 天赫龙核换到这条路的形态；不是龙核、已是那个形态或没有这条路返回 false
static func set_form(item, route: String) -> bool:
	if not on() or not item is Dictionary or not CORES.has(int(item.get("base", 0))) or not FORM_OF_ROUTE.has(route):
		return false
	var from := int(item.base)
	var to := int(FORM_OF_ROUTE[route])
	if from == to:
		return false
	_reshape(item, XDB.rec("Armors", from), XDB.rec("Armors", to))
	XActor.read_touch()
	return true


## 万龙头骨的图标和卡面跟着棘王与否换（set_king 之后、咩咩子等级变动时调）；判断同实战形态（is_king_now，含 50 级）；底本号不变
static func sync_skull(s: XState) -> void:
	if not on(s):
		return
	var item = XTianqiJinran._bound_source(s, XTianqiFukong.ACTOR_MIEMIEZI)
	if not item is Dictionary or int(item.get("base", 0)) != SKULL:
		return
	var king := XTianqiMiemiezi.is_king_now(s)
	var t: Array = XDB.table("Armors")
	var old := _build(SKULL, not king, t)
	var neu := _build(SKULL, king, t)
	if int(item.get("iconIndex", 0)) == int(neu.iconIndex):
		return
	_reshape(item, old, neu)
	XActor.read_touch()


static func wears(a, id: int) -> bool:
	return on() and a is XActor and a.raw_equip_list().any(func(e): return e is Dictionary and str(e.get("kind", "armor")) == "armor" and int(e.get("base", 0)) == id)


# ---- 联动（芙空、咩咩子战斗文件的挂点调） ----

## 每 2 回合（PER_BATTLE 时每场）限 1 次：能用就记下并返回 true
static func _take(d: Dictionary, turn: int) -> bool:
	if d.has("relic_turn") and (PER_BATTLE or turn - int(d.relic_turn) < LINK_GAP):
		return false
	d.relic_turn = turn
	return true


## 开战送的龙气层数
static func start_qi(a) -> int:
	return START_QI if LINK_CORE and XTianqiFukong.own_fukong(a) and wears(a, CORE) else 0


## 高空俯冲爆破放完（XTianqiFukongRed.finish）。三条「放完之后」的联动：施放者被反伤打倒了就不给、不占次数、不出战报
static func after_dive(logic, u) -> Array:
	if not LINK_STAR or not u.is_alive() or not wears(u, CORE_STAR) or not _take(XTianqiFukong.temp(u), int(logic.turn)):
		return []
	XTianqiFukong.add_qi(logic, u, 1)
	return [{"type": "battle_text", "text": "「天赫龙核·坠星」回燃，%s 龙气 +1！" % u.display_name()}]


## 横扫引爆完（XTianqiFukongAlien.finish）：rows＝[[目标, 引爆层数]…]，按目标次序；只给引爆最多且还活着的那个
static func after_detonate(logic, u, rows: Array) -> Array:
	if not LINK_VEIN or not u.is_alive() or not wears(u, CORE_VEIN):
		return []
	var best = null
	var most := 0
	for r in rows:
		if int(r[1]) > most and r[0].is_alive():
			best = r[0]
			most = int(r[1])
	if best == null or not _take(XTianqiFukong.temp(u), int(logic.turn)):
		return []
	XTianqiFukongAlien.add_erosion(logic, best, 1, u)
	return [{"type": "battle_text", "text": "「天赫龙核·黑脉」搏动，%s 残留 1 层「侵蚀」！" % best.display_name()}]


## 开战送的棘刺层数（棘王开战本来就满，不送）
static func start_spikes(a) -> int:
	return START_SPIKES if LINK_SKULL and not XTianqiMiemiezi.is_king(a) and XTianqiMiemiezi.knows(a, XTianqiMiemiezi.MM_REGEN_SPIKE) and wears(a, SKULL) else 0


## 棘王自己的招剥落金刚棘之后（XTianqiMiemiezi._finish_cast）：每场第一次长回 1 层
static func after_strip(logic, u) -> Array:
	var d := XTianqiMiemiezi.temp(u)
	if not LINK_SKULL_KING or not u.is_alive() or bool(d.get("skull_used", false)) or not XTianqiMiemiezi.is_king(u) or not wears(u, SKULL):
		return []
	d.skull_used = true
	XTianqiMiemiezi.set_diamond(logic, u, XTianqiMiemiezi.diamond(u) + 1)
	return [{"type": "battle_text", "text": "「万龙头骨」震鸣，%s 长回 1 层「金刚棘」！" % u.display_name()}]
