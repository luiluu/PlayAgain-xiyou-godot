class_name XXmasGear
extends RefCounted
## 【cc·未经审查】圣诞活动 C 卡（T798）：常驻装备定义、全职业穿戴、D370 难度适应豁免、两武器互斥、永久绑定。
## 依据：私密设计仓 重制设定/圣诞活动_v0.6_整理稿.md 第一节「绑定／穿戴」、第三节装备表；
## 接口审 协作交接/核查报告/圣诞_接口审_小o.md P1-3、P1-9、P2-3、3.2、3.5、第五节、第六节 C 行。号段与身份助手在 XXmas（A 卡）。
##
## - 定义常驻：16 件防具（8201～8216）与 2 把武器（4101、4102）经 XXmasRecords 表外注册（永久，不看日期／ENABLED），
##   只在西游档查得到；共享 XDB.table 长度不变。结构照同部位的原版模板件复制，字段重写，只沿用模板的随机词缀行（P2-3「给各底件配真实行」），
##   并在注册时剔掉会改坏活动件身份的词缀：带 <req_actors>／专属、换武器或防具类型、带别的套装标签、改等级需求（pool_ok）。
## - 生成：create() → XGear.roll_item 照常掷随机行；灵影（8215）另强加三条不重复的随机混沌神话（Kyo 定，v0.6 第三节）；
##   冬青棘环领时四选一（opts.holly，记实例 meta xmas_holly；特效实装在 F 卡）。生成后 finalize() 再兜一层：
##   恢复设计等级需求、清专属角色、去掉词缀带进来的别家套装、默认锁定（见面礼件另打 meta.xmas_welcome_gift 禁存星级仓库）。
## - 绑定（P1-9／T809）：is_bound() 拦出售各口（XItemMarks.can_sell／sell／sellable_gear、XSafeSell.reason，卖价按 0 报）与法宝喂养（XFabaoFeed.reason）；
##   解锁后照样不能卖、不能喂法宝。普通商店／掉落／合成／红袜子可存星级仓库；见面礼件因 meta.xmas_welcome_gift 不可存星级仓库。
## - 全职业：any_class() 只绕活动件的特性 51／52 类型门槛，等级需求、槽型、双持规则照旧（P1-3）。
## - D370：seal_ok() 只豁免状态 1691「难度适应」给的特性 54，其他来源的同槽封印、特性 53 照旧；神武不受 1691 封印本就无事。
## - 两武器互斥：天灾圣诞树与礼物袋双持也不能同穿（weapon_conflict，接在 XEquipment.dual_blocked／release_dual_exclusive）。
## - 档身份（第五节）：发放只在西游档（blocks_gain）；穿戴只在西游档（XXmas.db_xiyou_allowed，读档期按目标档）。
## 开关 ENABLED＝false：不注册定义、不拦（已发的实例在背包里也查不到底件定义）。回退用，正式不关。

static var ENABLED := true

## 状态 1691「难度适应」：难度 2～4 被动 5980 开战附加，封宝宝／坐骑／圣器／形态（18／16／15／19）
const SEAL_STATE := 1691
const TRAIT_SEAL := 54

## 旧档品质（<quality:N>）：史诗 4、传说 6、不朽 8、神话 14（XQuality 映射七档）
const Q_EPIC := 4
const Q_LEGEND := 6
const Q_IMMORTAL := 8
const Q_MYTH := 14

## 成长封顶（接口审 P3-2：99 级是建议，数值暂定）
const GROWTH_CAP := 99

## 冬青棘环四选一（v0.6 第三节；沿用旧稿四条，效果实装在 F 卡，状态号段 XXmas.STATE_HOLLY_BASE 起）
const HOLLY_CHOICES := ["煤块投掷", "暖炉余温", "偷塞糖果", "漩涡触角"]
const META_HOLLY := "xmas_holly"
## 见面礼来源标记（Kyo 12-16／T809：见面礼装备只留本档，不可存入星级仓库；解锁、改词条、镶嵌、存读档后保留）
const META_WELCOME_GIFT := "xmas_welcome_gift"
## 说明卡绑定提示文案
const BIND_LINE := "圣诞限定：不可出售、不可喂养法宝"
const WELCOME_BIND_LINE := "圣诞见面礼：不可出售、不可存入星级仓库、不可喂养法宝"

## 灵影必带的随机混沌神话条数（不重复）
const SPIRIT_CHAOS := 3

## 美术接口：T805 正式图已入库 content/xiyou/img/christmas/<art>.png（图标号段 XXmas.ICON_RANGE，350000～350099）；
## XUI.icon_texture 与 XItemStatusPainter.large_icon 分流到本类 icon_texture；置 false 回退模板件 IconSet 占位。
static var USE_ART_ICONS := true
const ART_DIR := "res://content/xiyou/img/christmas/"
const ICON_BASE := 350000

## 成就（350071～350079）与称号（350081～350084）图标映射（称号用 T805 四张 128×128 专图，其余五项成就复用同主题 T805 图标）
const EXTRA_ICON_FILES := {
	350071: "icon_calamity_tree",           # 成就 148：树下来客
	350072: "icon_calamity_tree",           # 成就 149：雪林伐木工
	350073: "icon_title_winter_lord",       # 成就 150：凛冬之主
	350074: "icon_holy_winter_elk_king",    # 成就 151：驯鹿成群
	350075: "icon_title_holy_night_rider",  # 成就 152：圣夜驭者
	350076: "icon_santa_robe",              # 成就 153：满身红装
	350077: "icon_title_santa_regular",     # 成就 154：熟客
	350078: "icon_title_night_keeper",      # 成就 155：守岁
	350079: "icon_santa_stocking",          # 成就 156：满袜
	350081: "icon_title_night_keeper",      # 称号 61：守岁人
	350082: "icon_title_winter_lord",       # 称号 62：凛冬之主
	350083: "icon_title_holy_night_rider",  # 称号 63：圣夜驭者
	350084: "icon_title_santa_regular",     # 称号 64：圣诞老人的熟客
}

static var _icon_file_map := {}
static var _icon_cache := {}

## 每件定义。tpl＝结构与随机词缀行来源（同部位原版件）；focus＝成长侧重的能力下标（0 生命 1 魔力 2 物攻 3 物防 4 魔攻 5 魔防 6 敏捷 7 幸运）；
## req＝需求等级（0＝不限）；icon_off＝美术图标相对 ICON_BASE 的偏移；art＝美术文件名（不带扩展名）。
## 成长数值是暂定占位（见 growth_of），待 Kyo 落表。
const DEFS := {
	"weapon:4101": {"name": "天灾圣诞树", "etype": 1, "wtype": 3, "tpl": 1414, "q": Q_IMMORTAL, "req": 70, "focus": [2, 4],
		"icon_off": 1, "art": "icon_calamity_tree",
		"fx": ["挂灯：攻击时为敌人挂灯，满三盏引爆，按攻击与魔攻较高者对敌方全体造成一段自然／寒冰伤害",
			"霜木同化：所有伤害转为自然／寒冰（取敌人抗性较低的一系），自然、寒冰抗性穿透30%且两系伤害提高；其余装备最高单系属性增伤亦转为自然、寒冰加成（每件不重复，不含光环与临时增益）",
			"不可与圣诞老人的礼物袋同时装备"],
		"desc": "武器\n大厅那棵古树上折下的一截。枝头的灯还亮着。"},
	"weapon:4102": {"name": "圣诞老人的礼物袋", "etype": 1, "wtype": 3, "tpl": 1093, "q": Q_LEGEND, "req": 50, "focus": [2, 4],
		"icon_off": 2, "art": "icon_santa_sack", "suit": true,
		"fx": ["圣诞老人套装件", "不可与天灾圣诞树同时装备"],
		"desc": "武器\n鼓鼓囊囊，掂着比看着沉。"},
	"armor:8201": {"name": "圣诞老人的帽子", "etype": 3, "tpl": 3760, "q": Q_LEGEND, "req": 50, "focus": [0, 5],
		"icon_off": 11, "art": "icon_santa_hat", "suit": true, "fx": ["圣诞老人套装件"], "desc": "头部\n帽尖的绒球有点秃了。"},
	"armor:8202": {"name": "圣诞老人的红袍", "etype": 4, "tpl": 3761, "q": Q_LEGEND, "req": 50, "focus": [0, 3],
		"icon_off": 12, "art": "icon_santa_robe", "suit": true, "fx": ["圣诞老人套装件"], "desc": "盔甲\n红得发旧，袖口缝过好几回。"},
	"armor:8203": {"name": "圣诞老人的厚绒裤", "etype": 5, "tpl": 3763, "q": Q_LEGEND, "req": 50, "focus": [3, 5],
		"icon_off": 13, "art": "icon_santa_trousers", "suit": true, "fx": ["圣诞老人套装件"], "desc": "裤子\n厚得能挡住北风。"},
	"armor:8204": {"name": "圣诞老人的雪地靴", "etype": 7, "tpl": 1857, "q": Q_LEGEND, "req": 50, "focus": [6, 7],
		"icon_off": 14, "art": "icon_santa_boots", "suit": true, "fx": ["圣诞老人套装件"], "desc": "鞋子\n踩过很多屋顶。"},
	"armor:8205": {"name": "圣诞老人之影", "etype": 19, "tpl": 5203, "q": Q_LEGEND, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"icon_off": 15, "art": "icon_santa_shadow", "suit": true,
		"fx": ["圣诞老人套装件", "攻击时召唤圣诞老人，追加一段寒冰伤害", "不受「难度适应」封印"],
		"desc": "形态\n身后多了一道影子，比你自己还像圣诞老人。"},
	"armor:8206": {"name": "冬青棘环", "etype": 9, "tpl": 1097, "q": Q_LEGEND, "req": 50, "focus": [0],
		"icon_off": 21, "art": "icon_holly_thorn_torc", "fx": [], "desc": "项链\n冬青叶的边是锯齿，戴久了会扎人。"},
	"armor:8207": {"name": "冻铃", "etype": 10, "tpl": 3754, "q": Q_LEGEND, "req": 50, "focus": [6],
		"icon_off": 22, "art": "icon_frost_bell_ring", "fx": ["开战时摇铃，敌方全体敏捷降低两回合"], "desc": "戒指\n摇不响，但敌人听得见。"},
	"armor:8208": {"name": "雪绒护手", "etype": 6, "tpl": 1095, "q": Q_LEGEND, "req": 50, "focus": [3],
		"icon_off": 23, "art": "icon_snowfur_gloves", "fx": ["受到的寒冰伤害降低；攻击有几率冰冻"], "desc": "护手\n里子是雪绒，外面结了一层霜。"},
	"armor:8209": {"name": "姜饼人", "etype": 14, "tpl": 4236, "q": Q_LEGEND, "req": 50, "focus": [0],
		"icon_off": 24, "art": "icon_gingerbread_companion",
		"fx": ["回合结束时随机为一名受伤队员回复生命", "穿戴者倒下后，下回合以30%生命复活（每场战斗一次）"], "desc": "灵兽\n缺了一条腿，跑得照样快。"},
	"armor:8210": {"name": "枯冬青花冠", "etype": 12, "tpl": 3008, "q": Q_LEGEND, "req": 50, "focus": [2],
		"icon_off": 25, "art": "icon_withered_holly_crown", "fx": ["生命越低，攻击越高"], "desc": "护符\n叶子早枯了，刺还在。"},
	"armor:8211": {"name": "凛冬巨型雪橇犬", "etype": 16, "tpl": 4472, "q": Q_EPIC, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"icon_off": 31, "art": "icon_winter_sled_dog",
		"fx": ["雪原冲撞：每回合开始有几率扑向敌方一人，造成伤害并眩晕一回合", "不受「难度适应」封印"], "desc": "坐骑\n比人高，尾巴一甩能扫倒一排。"},
	"armor:8212": {"name": "圣冬麋鹿", "etype": 16, "tpl": 4472, "q": Q_LEGEND, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"icon_off": 32, "art": "icon_holy_winter_elk",
		"fx": ["鹿角回击：受到攻击时以鹿角反击，被顶中的敌人受治疗大幅降低", "不受「难度适应」封印"], "desc": "坐骑\n角上挂着冰凌。"},
	"armor:8213": {"name": "圣冬麋鹿王", "etype": 16, "tpl": 4472, "q": Q_IMMORTAL, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"icon_off": 33, "art": "icon_holy_winter_elk_king",
		"fx": ["冬王威压：敌方全体每回合攻击、魔攻降低，最多叠三层", "不受「难度适应」封印"], "desc": "坐骑\n鹿群跟着它走。"},
	"armor:8214": {"name": "圣诞老人的雪橇", "etype": 16, "tpl": 4472, "q": Q_IMMORTAL, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"icon_off": 34, "art": "icon_santa_sleigh",
		"fx": ["礼物雨：每回合结束随机祝福我方两名存活队员，生命、魔法、TP回满，承伤减半两回合", "不受「难度适应」封印"],
		"desc": "坐骑\n后座还堆着没送完的礼物。"},
	"armor:8215": {"name": "圣冬雪夜灵影", "etype": 16, "tpl": 4472, "q": Q_MYTH, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"icon_off": 35, "art": "icon_winter_night_spirit",
		"fx": ["必带三条不重复随机混沌神话特效", "穿戴者必定先手，每回合我方全队先于敌方行动（穿戴者阵亡或不能行动时失效）",
			"不可被红袜子吸取", "不受「难度适应」封印"],
		"desc": "坐骑\n雪夜里只看得见它的眼睛。"},
	"armor:8216": {"name": "圣诞老人的红袜子", "etype": 17, "tpl": 4536, "q": Q_IMMORTAL, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"icon_off": 41, "art": "icon_santa_stocking",
		"fx": ["袜中藏珍：可吸取装备特效（穿戴者1／35／60级开放1／2／3格，三格不可重复，混沌神话最多1条；装备后于技能页「专武·特效吸取」打开）",
			"平安夜：每场战斗全队一次，队员受到致命伤时替其抵挡（留1点生命，机制即死无效）并使全队回复50%生命；穿戴者99级后，获救者下回合必定先手"],
		"desc": "神武\n平安夜挂在床头的那只。"},
}

## 成长占位：侧重项每级加多少（暂定，待 Kyo 落表）；品质越高乘得越多
const GROWTH_STEP := [30.0, 10.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0]
const GROWTH_QMUL := {Q_EPIC: 0.8, Q_LEGEND: 1.0, Q_IMMORTAL: 1.5, Q_MYTH: 2.0}

const PROVIDER_KEY := "xmas_gear"


# ==== 定义查询 ====

static func key_of(kind: String, base_id: int) -> String:
	return "%s:%d" % [kind, base_id]


static func def_of(kind: String, base_id: int) -> Dictionary:
	return DEFS.get(key_of(kind, base_id), {})


## 装备实例或记录是不是圣诞活动件（只看底号，不看档）
static func is_xmas(rec) -> bool:
	return XXmas.is_xmas_gear(rec)


## 绑定件：不能卖、不能喂法宝（Kyo 12-16／T809 起放开存星级仓库，见面礼件另由 is_welcome_gift 拦）。解了锁也算。
static func is_bound(rec) -> bool:
	return ENABLED and rec is Dictionary and XXmas.is_xmas_gear(rec)


## 见面礼送出的装备：带专用 meta 标记，只留本档，不可存入星级仓库（解锁、改词条、镶嵌、冷读后仍在）
static func is_welcome_gift(rec) -> bool:
	if not ENABLED or not (rec is Dictionary) or not XXmas.is_xmas_gear(rec):
		return false
	var meta = rec.get("meta")
	return meta is Dictionary and bool((meta as Dictionary).get(META_WELCOME_GIFT, false))


## 给见面礼装备打上专用绑定标记并更新说明卡文案（注明不可存入星级仓库）
static func mark_welcome_gift(item: Dictionary) -> void:
	if item.is_empty():
		return
	var meta: Dictionary = item.get("meta") if item.get("meta") is Dictionary else {}
	meta[META_WELCOME_GIFT] = true
	item["meta"] = meta
	var note := str(item.get("note", ""))
	if note.contains(WELCOME_BIND_LINE):
		return
	if note.contains(BIND_LINE):
		item["note"] = note.replace(BIND_LINE, WELCOME_BIND_LINE)
	else:
		var line := "<pos=APs text=\\c[2]%s size=18 color=rgba(255,255,255,1) line=false align=0>" % WELCOME_BIND_LINE
		item["note"] = (note + "\n" + line) if note != "" else line


static func _kind_of(rec: Dictionary) -> String:
	if rec.has("kind"):
		return str(rec.kind)
	return "weapon" if rec.has("wtypeId") else "armor"


static func _base_of(rec: Dictionary) -> int:
	return int(rec.get("base", rec.get("id", 0)))


# ==== 表外注册（XXmasRecords 自动发现调） ====

static func xmas_register_records() -> void:
	if not ENABLED:
		return
	XXmasRecords.register_provider("Weapons", PROVIDER_KEY, _provide.bind("weapon"), true)
	XXmasRecords.register_provider("Armors", PROVIDER_KEY, _provide.bind("armor"), true)


static func _provide(id: int, base_table: Array, kind: String) -> Dictionary:
	var d := def_of(kind, id)
	if d.is_empty():
		return {}
	var tpl_id := int(d.tpl)
	if tpl_id <= 0 or tpl_id >= base_table.size() or not base_table[tpl_id] is Dictionary:
		push_error("XXmasGear: %s %d 的模板 %d 不在表里" % [kind, id, tpl_id])
		return {}
	return build(kind, id, base_table[tpl_id], base_table)


## 照模板件建一条定义：字段重写，只沿用模板随机词缀行（剔掉坏词缀）
static func build(kind: String, id: int, template: Dictionary, affix_table: Array) -> Dictionary:
	var d := def_of(kind, id)
	var out: Dictionary = template.duplicate(true)
	out["id"] = id
	out["_xmas"] = true
	out["name"] = str(d.name)
	out["description"] = str(d.desc)
	out["iconIndex"] = icon_of(kind, id, int(template.get("iconIndex", 0)))
	out["etypeId"] = int(d.etype)
	if kind == "weapon":
		out["wtypeId"] = int(d.get("wtype", template.get("wtypeId", 1)))
	out["price"] = 0
	out["params"] = (template.get("params", [0, 0, 0, 0, 0, 0, 0, 0]) as Array).duplicate()
	var traits := []
	for t in template.get("traits", []):
		# 模板带的学技能（灵兽 43）不带进来；武器保留攻击属性 31 和双手封副手 54:2，其余照搬
		if t is Dictionary and int(t.get("code", 0)) != 43:
			traits.append(t.duplicate())
	out["traits"] = traits
	out.erase("yep")
	out.erase("customParams")
	out["note"] = note_of(kind, id)
	var meta := XTianqiSkills.parse_meta(str(out.note))
	out["meta"] = meta
	out["customParams"] = custom_params(kind, id)
	var eq: Dictionary = (template.get("equipment", {}) as Dictionary).duplicate(true)
	eq["affixes"] = clean_rows(eq.get("affixes", []), affix_table)
	eq["suits"] = [XXmas.SUIT_ID] if bool(d.get("suit", false)) else []
	eq["variance"] = 0
	eq["requirements"] = {"actors": []}
	out["equipment"] = eq
	return out


static func icon_of(kind: String, id: int, fallback: int) -> int:
	if not USE_ART_ICONS:
		return fallback
	return ICON_BASE + int(def_of(kind, id).get("icon_off", 0))


## 正式图标文件路径（美术接口；文件不在时调用方回落占位）
static func art_path(kind: String, id: int) -> String:
	var d := def_of(kind, id)
	return "" if d.is_empty() else ART_DIR + str(d.art) + ".png"


static func _ensure_icon_map() -> void:
	if not _icon_file_map.is_empty():
		return
	for k in DEFS:
		var d: Dictionary = DEFS[k]
		_icon_file_map[ICON_BASE + int(d.icon_off)] = str(d.art)
	for idx in EXTRA_ICON_FILES:
		_icon_file_map[int(idx)] = str(EXTRA_ICON_FILES[idx])


## 350000～350099 圣诞活动图标号段判断（装备 13 件、坐骑 5 个、成就 9 项、称号 4 个）
static func is_icon(index: int) -> bool:
	if index < int(XXmas.ICON_RANGE[0]) or index > int(XXmas.ICON_RANGE[1]):
		return false
	_ensure_icon_map()
	return _icon_file_map.has(index)


## 按图标号查正式 PNG 路径（不属圣诞号段返回 ""）
static func icon_path(index: int) -> String:
	if not is_icon(index):
		return ""
	return ART_DIR + str(_icon_file_map[index]) + ".png"


## XUI.icon_texture（size=32）与 XItemStatusPainter.large_icon（size=128）分流入口：
## 经 ResourceLoader.exists + load 读导入贴图；尺寸不等时最近邻缩放并缓存（32×32 装备与 128×128 称号像素图均保清晰）。
static func icon_texture(index: int, size := 32) -> AtlasTexture:
	if not is_icon(index) or size <= 0:
		return null
	var key := "%d:%d" % [index, size]
	if _icon_cache.has(key):
		return _icon_cache[key]
	var p := icon_path(index)
	if p == "" or not ResourceLoader.exists(p):
		return null
	var tex := load(p) as Texture2D
	if tex == null:
		return null
	var a := AtlasTexture.new()
	if tex.get_size() == Vector2(size, size):
		a.atlas = tex
		a.region = Rect2(0, 0, size, size)
	else:
		var img := tex.get_image()
		if img == null or img.is_empty():
			return null
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img = img.duplicate() as Image
		img.resize(size, size, Image.INTERPOLATE_NEAREST)
		a.atlas = ImageTexture.create_from_image(img)
		a.region = Rect2(0, 0, size, size)
	_icon_cache[key] = a
	return a


static func note_of(kind: String, id: int) -> String:
	var d := def_of(kind, id)
	var q := int(d.q)
	var req := int(d.req)
	var lines := ["<req_level:%d>" % req, "<ici:%d>" % q, "<quality:%d>" % q, "<xmas_gear>"]
	var line := func(text: String) -> String:
		return "<pos=APs text=%s size=18 color=rgba(255,255,255,1) line=false align=0>" % text
	lines.append(line.call("等级需求：%s" % ("无" if req <= 0 else str(req))))
	for fx in d.get("fx", []):
		lines.append(line.call("\\c[1]特效：" + str(fx)))
	lines.append(line.call("\\c[1]成长：属性随等级提升（%d级封顶）" % GROWTH_CAP))
	lines.append(line.call("全职业可装备"))
	lines.append(line.call("\\c[2]" + BIND_LINE))
	return "\n".join(lines)


## 编好的 customParams（与转换器 <Custom Parameters> 同格式，XActor.custom_param 读底件原件）
static func custom_params(kind: String, id: int) -> Dictionary:
	var d := def_of(kind, id)
	var focus: Array = d.get("focus", [])
	var mul := float(GROWTH_QMUL.get(int(d.q), 1.0))
	var terms := []
	for i in 8:
		terms.append({"k": 0.0, "level": (float(GROWTH_STEP[i]) * mul) if focus.has(i) else 0.0, "vars": {}})
	return {"params": terms, "ignored": [], "levelCap": GROWTH_CAP}


## 随机词缀行只留不改坏活动件身份的词缀；整行空了就去掉
static func clean_rows(rows: Array, affix_table: Array) -> Array:
	var out := []
	for row in rows:
		if not row is Dictionary:
			continue
		var r: Dictionary = row.duplicate(true)
		var choices := []
		for c in r.get("choices", []):
			var ids := []
			for n in c.get("ids", []):
				var aid := int(n)
				if aid > 0 and aid < affix_table.size() and affix_table[aid] is Dictionary and pool_ok(affix_table[aid]):
					ids.append(aid)
			if not ids.is_empty():
				var cc: Dictionary = c.duplicate(true)
				cc["ids"] = ids
				choices.append(cc)
		if not choices.is_empty():
			r["choices"] = choices
			out.append(r)
	return out


static var _req_actors_re := RegEx.create_from_string("(?i)<req_actors\\s*:")

## 词缀能不能进活动件的池：不带专属角色、不换武器／防具类型、不带套装、不改等级需求
static func pool_ok(affix: Dictionary) -> bool:
	var meta = affix.get("meta", {})
	if meta is Dictionary:
		for k in ["prefixSuffixReplaceWeaponType", "prefixSuffixReplaceArmorType", "req_level", "req_actors"]:
			if (meta as Dictionary).has(k):
				return false
	if _req_actors_re.search(str(affix.get("note", ""))) != null:
		return false
	var eq = affix.get("equipment", {})
	if eq is Dictionary:
		var suits = eq.get("suits", [])
		if suits is Array and not suits.is_empty():
			return false
		var req = eq.get("requirements", {})
		if req is Dictionary and not (req.get("actors", []) as Array).is_empty():
			return false
	return true


# ==== 生成与发放 ====

## 发放只在西游档（第五节：启封、空档不进）
static func blocks_gain(s, kind: String, base_id: int) -> bool:
	return ENABLED and XXmas.is_xmas_gear_base(kind, base_id) and not XXmas.is_xiyou_save(s)


## 造一件活动装备实例（不入包）。opts.holly＝冬青棘环四选一下标（0～3，缺省 -1＝未选）。非西游档返回 {}
static func create(s, kind: String, base_id: int, opts := {}) -> Dictionary:
	if not ENABLED or not XXmas.is_xiyou_save(s) or not XXmas.is_xmas_gear_base(kind, base_id):
		return {}
	var item := XGear.template(kind, base_id)
	if item.is_empty():
		return {}
	var forced := []
	if kind == "armor" and base_id == XXmas.ARMOR_MOUNT_SPIRIT:
		# xmas-integ：合成（XXmasShop.craft_spirit_mount）已在同一事务里掷好三条混沌并要回报 chaos_ids，传了就用它的，不另掷
		var given = opts.get("forced_affixes", [])
		forced = given if given is Array and not given.is_empty() else spirit_chaos(s)
	item = XGear.roll_item(item, s, [], forced)
	if item.is_empty():
		return {}
	finalize(s, item, opts)
	return item


## 发一件进背包：造好、登记实例号、入包。返回实例（没发成返回 {}）
static func grant(s, kind: String, base_id: int, opts := {}) -> Dictionary:
	var inst := create(s, kind, base_id, opts)
	if inst.is_empty():
		return {}
	s.register_gear(inst)
	s.gear.append(inst)
	return inst


## 灵影的三条随机混沌神话（深渊商人混沌池，不重复）：forced_affixes 格式 [{table,id,kind}]
static func spirit_chaos(s) -> Array:
	var pool := []
	for a in XAbyssMerchant.config().get("affixes", {}).get("chaos", []):
		if a is Dictionary and XGear.valid_affix(str(a.get("db", "Armors")), int(a.get("id", 0))):
			pool.append({"table": str(a.get("db", "Armors")), "id": int(a.id), "kind": "suffix"})
	var out := []
	while out.size() < SPIRIT_CHAOS and not pool.is_empty():
		var i := clampi(floori(XGear.roll(s) * pool.size()), 0, pool.size() - 1)
		out.append(pool[i])
		pool.remove_at(i)
	return out


## 生成后兜底：绑定、等级需求、全职业、去掉别家套装、默认锁定；冬青棘环记下选项
static func finalize(s, item: Dictionary, opts := {}) -> void:
	var kind := _kind_of(item)
	var base := _base_of(item)
	var d := def_of(kind, base)
	if d.is_empty():
		return
	if USE_ART_ICONS:
		# 词缀若带 prefixSuffixReplaceIcon 会把圣诞图标改回旧 IconSet，落定前恢复圣诞专图号
		item["iconIndex"] = icon_of(kind, base, int(item.get("iconIndex", 0)))
	var meta: Dictionary = item.get("meta") if item.get("meta") is Dictionary else {}
	meta.erase(XXmas.PUSH_DCT)
	meta["req_level"] = str(int(d.req))
	meta.erase("req_actors")
	if kind == "armor" and base == XXmas.ARMOR_HOLLY_RING:
		var h := int(opts.get("holly", -1))
		meta[META_HOLLY] = h if h >= 0 and h < HOLLY_CHOICES.size() else -1
		if h >= 0 and h < HOLLY_CHOICES.size():
			item["description"] = str(item.get("description", "")) + "\n领取时选定：" + str(HOLLY_CHOICES[h]) + "——" + str(XXmasShop.HOLLY_CHOICES[h].get("desc", ""))
	item["meta"] = meta
	if str(opts.get("source", "")) == "xmas_welcome_gift" or bool(opts.get("welcome_gift", false)):
		mark_welcome_gift(item)
	var eq: Dictionary = item.get("equipment") if item.get("equipment") is Dictionary else {}
	eq["requirements"] = {"actors": []}
	eq["suits"] = [XXmas.SUIT_ID] if bool(d.get("suit", false)) else []
	item["equipment"] = eq
	if s is XState and not XItemMarks.is_locked(s, item):
		XItemMarks.toggle_lock(s, item)


static func holly_choice(item) -> int:
	if not item is Dictionary or not item.get("meta") is Dictionary:
		return -1
	var m: Dictionary = item.meta
	var v = m.get(META_HOLLY, m.get("xmas_holly_trait", -1))  # xmas-integ：兼容 T797 旧写法（xmas_holly_trait 英文键）
	if v is String or v is StringName:
		return XXmasShop.holly_index(v)
	if (v is int or v is float) and int(v) >= 0 and int(v) < HOLLY_CHOICES.size() and float(v) == floorf(float(v)):
		return int(v)
	return -1


# ==== 穿戴 ====

## 活动件能不能在当前档穿（读档期按目标档；启封、空档一律不能）
static func wear_allowed(item: Dictionary) -> bool:
	return not ENABLED or not XXmas.is_xmas_gear(item) or XXmas.db_xiyou_allowed()


## 全职业：活动件跳过特性 51／52 的类型门槛（只在西游档）
static func any_class(item: Dictionary) -> bool:
	return ENABLED and XXmas.is_xmas_gear(item) and XXmas.db_xiyou_allowed()


## D370：etype 这一格的特性 54 封印是不是全部来自状态 1691（有别的来源就不算）
static func only_seal_1691(a, etype: int) -> bool:
	var found := false
	for o in a.trait_objects():
		if not o is Dictionary:
			continue
		for t in o.get("traits", []):
			if t is Dictionary and int(t.get("code", 0)) == TRAIT_SEAL and int(t.get("dataId", 0)) == etype:
				if int(o.get("id", 0)) == SEAL_STATE and o.has("autoRemovalTiming"):
					found = true
				else:
					return false
	return found


## 这件活动件能不能穿过 etype 格的封印（只豁免 1691；物品为空＝问这一格对活动件开不开）
static func seal_ok(a, etype: int, item = null) -> bool:
	if not ENABLED or not XXmas.db_xiyou_allowed():
		return false
	if item is Dictionary and not item.is_empty() and not XXmas.is_seal_1691_exempt(item):
		return false
	if item == null and (not _has_exempt_slot(etype) or not _owns_exempt(a, etype)):
		return false  # 问格子开不开：没有豁免件时照旧封着（无活动路径零变化）
	return only_seal_1691(a, etype)


## 身上或当前档背包里有没有这一格的豁免件（之影、活动坐骑）
static func _owns_exempt(a, etype: int) -> bool:
	var pools: Array = [a.equips]
	if XState.current != null:
		pools.append(XState.current.gear)
	for list in pools:
		for e in list:
			if e is Dictionary and int(e.get("etypeId", 0)) == etype and XXmas.is_seal_1691_exempt(e):
				return true
	return false


static func _has_exempt_slot(etype: int) -> bool:
	for k in DEFS:
		if str(k).begins_with("armor:") and XXmas.SEAL_1691_EXEMPT_ARMOR_IDS.has(int(str(k).get_slice(":", 1))) and int(DEFS[k].etype) == etype:
			return true
	return false


## 两把活动武器互斥（双持职业也不能同穿）：slot 之外的武器栏有没有和 item 冲突的
static func weapon_conflict(a, slot: int, item) -> bool:
	if not ENABLED or not item is Dictionary or item.is_empty() or _kind_of(item) != "weapon":
		return false
	if not XXmas.EXCLUSIVE_WEAPON_PAIR.has(_base_of(item)):
		return false
	var slots: Array = a.equip_slots()
	for i in range(mini(a.equips.size(), slots.size())):
		if i != slot and int(slots[i]) == 1 and XXmas.is_xmas_weapon_conflict(item, a.equips[i]):
			return true
	return false


## 旧档或别的入口已同时穿着两把：只留排在前面的一把，其余卸下（由调用方退回背包）
static func release_conflict(a) -> Array:
	var removed := []
	if not ENABLED:
		return removed
	var slots: Array = a.equip_slots()
	var kept = null
	for i in range(mini(a.equips.size(), slots.size())):
		var e = a.equips[i]
		if int(slots[i]) != 1 or not e is Dictionary or e.is_empty() or not XXmas.EXCLUSIVE_WEAPON_PAIR.has(_base_of(e)) or _kind_of(e) != "weapon":
			continue
		if kept == null:
			kept = e
			continue
		if XXmas.is_xmas_weapon_conflict(kept, e):
			removed.append(e)
			a.equips[i] = null
			XActor.read_touch()
	return removed


# ==== 读档收敛（T798 R1：复核 P2-1、P2-2） ====

## XState.from_dict 末尾（_become_current 之后、各模块 after_load 之前）调一次，只动活动件，普通装备不碰：
## - 西游档：同一角色两个武器栏同时穿着天灾圣诞树和礼物袋（旧档或别的入口留下的）→ 只留排在前面的一把，
##   另一把原样（实例号、词条、绑定都不动）退回背包。左右手哪种顺序都留前一把；收敛后再读是空操作（幂等）。
## - 启封档、空档（不是西游档）：穿戴栏里的活动件（复制件、异常记录）一律卸下退回背包，不参与面板；背包里照旧拒穿、拒卖。
## 不走 release_unequippable：那条会顺带按原版规则卸普通装备（历史卸装行为），这里只收敛到活动件。返回本次卸下的件。
static func after_load(s) -> Array:
	var out := []
	if not ENABLED or not s is XState:
		return out
	var xiyou := XXmas.is_xiyou_save(s)
	for a in s.actors.values():
		var removed := []
		if xiyou:
			removed = release_conflict(a)
		else:
			for i in a.equips.size():
				var e = a.equips[i]
				if e is Dictionary and not e.is_empty() and XXmas.is_xmas_gear(e):
					removed.append(e)
					a.equips[i] = null
		if removed.is_empty():
			continue
		s.gear.append_array(removed)
		XActor.read_touch()
		a.refresh_passive()
		out.append_array(removed)
	return out
