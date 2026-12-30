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
## - 绑定（P1-9／T809／T844）：is_bound() 拦法宝喂养（XFabaoFeed.reason）与批量／一键／挂机自动出售（XSafeSell.reason、XItemMarks.sellable_gear）；
##   T844（D476）起，西游档圣诞装备可在正常商店单件出售换锻造锤（物品 2867，不给金钱：史诗 1／传说 2／不朽 3／神话 5，按实际品质算；
##   不朽与神话卖前弹确认；SELL_ENABLED=false 回退为全部不可出售）；普通商店／掉落／合成／红袜子可存星级仓库，见面礼件禁存星级仓库。
## - T844（D477）面板上调一档（STAT_BUFF_V844，false 可回滚）：18 件圣诞装备的基础 params 与 customParams 成长整体按高 10 级同部位同品质装备对标；
##   老存档读档（after_load）与星级仓库存取自动按差值迁移实例 params（保留词条／强化／宝珠，迁移前写入备份，开关置 false 可完整回滚）。
## - 全职业：any_class() 只绕活动件的特性 51／52 类型门槛，等级需求、槽型、双持规则照旧（P1-3）。
## - D370：seal_ok() 只豁免状态 1691「难度适应」给的特性 54，其他来源的同槽封印、特性 53 照旧；神武不受 1691 封印本就无事。
## - 两武器互斥：天灾圣诞树与礼物袋双持也不能同穿（weapon_conflict，接在 XEquipment.dual_blocked／release_dual_exclusive）。
## - 档身份（第五节）：发放只在西游档（blocks_gain）；穿戴只在西游档（XXmas.db_xiyou_allowed，读档期按目标档）。
## 开关 ENABLED＝false：不注册定义、不拦（已发的实例在背包里也查不到底件定义）。回退用，正式不关。

static var ENABLED := true
## T844（D476）可回退开关：西游档圣诞装备可在正常出售入口单件出售换锻造锤（2867）；false 回退为全部不可出售
static var SELL_ENABLED := true
## T844（D477）可回退开关：圣诞装备基础面板与等级成长整体上调一档（高 10 级同部位同品质对标）；false 回退原面板与成长
static var STAT_BUFF_V844 := true

## T844（D476）出售换锻造锤口径：锻造锤物品号 2867；按七档实际品质（3 史诗→1、4 传说→2、5 不朽→3、6 神话→5）
const SELL_HAMMER_ID := 2867
const SELL_HAMMERS := {3: 1, 4: 2, 5: 3, 6: 5}
## 不朽（5）与神话（6）活动装备卖前弹一次确认
const SELL_CONFIRM_MIN_GRADE := 5

## T844（D477）老存档实例面板迁移版本号与备份键（存档级备份在 s.flags["xmas_2026"]["stat_v844_backup"]，实例级在 _xmas_stat_v0_bak）
const STAT_V844 := 1
const META_STAT_VER := "_xmas_stat_v"
const META_STAT_BAK := "_xmas_stat_v0_bak"
const FLAG_STAT_BAK := "stat_v844_backup"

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
## 说明卡绑定提示文案（T844 D476 更新为可出售换锻造锤；保留旧文案常量用于老存档双向同步与回退）
const OLD_BIND_LINE := "圣诞限定：不可出售、不可喂养法宝"
const OLD_WELCOME_BIND_LINE := "圣诞见面礼：不可出售、不可存入星级仓库、不可喂养法宝"
const BIND_LINE := "圣诞限定：可出售换锻造锤、不可喂养法宝"
const WELCOME_BIND_LINE := "圣诞见面礼：可出售换锻造锤、不可存入星级仓库、不可喂养法宝"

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
## req＝需求等级（0＝不限）；icon_off＝美术图标相对 ICON_BASE 的偏移；art＝美术文件名（不带扩展名）；
## base_params／growth＝T844（D477）按高 10 级同部位同品质装备对标后的基础面板与每级成长；bench＝对标游戏原装备（kind／id）。
const DEFS := {
	"weapon:4101": {"name": "天灾圣诞树", "etype": 1, "wtype": 3, "tpl": 1414, "q": Q_IMMORTAL, "req": 70, "focus": [2, 4],
		"base_params": [0, 1500, 500, 0, 500, 0, 100, 50], "growth": [0.0, 0.0, 20.0, 0.0, 20.0, 0.0, 0.0, 0.0],
		"bench": {"kind": "weapon", "id": 2023},
		"icon_off": 1, "art": "icon_calamity_tree",
		"fx": ["挂灯：攻击为目标挂灯，满 3 盏引爆，按物攻与魔攻较高者对敌方全体造成 1 段自然／寒冰伤害",
			"霜木同化：所有伤害转为自然／寒冰（取敌人抗性较低的一系），自然、寒冰抗性穿透30%且两系伤害提高；其余装备最高单系属性增伤亦转为自然、寒冰加成（每件不重复，不含光环与临时增益）",
			"不可与「圣诞老人的礼物袋」同时装备"],
		"desc": "武器\n大厅那棵古树上折下的一截。枝头的灯还亮着。"},
	"weapon:4102": {"name": "圣诞老人的礼物袋", "etype": 1, "wtype": 3, "tpl": 1093, "q": Q_LEGEND, "req": 50, "focus": [2, 4],
		"base_params": [0, 0, 280, 0, 280, 0, 70, 0], "growth": [0.0, 0.0, 8.0, 0.0, 8.0, 0.0, 0.0, 0.0],
		"bench": {"kind": "weapon", "id": 1364},
		"icon_off": 2, "art": "icon_santa_sack", "suit": true,
		"fx": ["圣诞老人套装件", "不可与天灾圣诞树同时装备"],
		"desc": "武器\n鼓鼓囊囊，掂着比看着沉。"},
	"armor:8201": {"name": "圣诞老人的帽子", "etype": 3, "tpl": 3760, "q": Q_LEGEND, "req": 50, "focus": [0, 5],
		"base_params": [1500, 1500, 75, 100, 75, 100, 75, 75], "growth": [40.0, 0.0, 0.0, 0.0, 0.0, 4.0, 0.0, 0.0],
		"bench": {"kind": "armor", "id": 2929},
		"icon_off": 11, "art": "icon_santa_hat", "suit": true, "fx": ["圣诞老人套装件"], "desc": "头部\n帽尖的绒球有点秃了。"},
	"armor:8202": {"name": "圣诞老人的红袍", "etype": 4, "tpl": 3761, "q": Q_LEGEND, "req": 50, "focus": [0, 3],
		"base_params": [1800, 500, 60, 100, 60, 100, 70, 70], "growth": [45.0, 0.0, 0.0, 4.5, 0.0, 0.0, 0.0, 0.0],
		"bench": {"kind": "armor", "id": 3762},
		"icon_off": 12, "art": "icon_santa_robe", "suit": true, "fx": ["圣诞老人套装件"], "desc": "盔甲\n红得发旧，袖口缝过好几回。"},
	"armor:8203": {"name": "圣诞老人的厚绒裤", "etype": 5, "tpl": 3763, "q": Q_LEGEND, "req": 50, "focus": [3, 5],
		"base_params": [1000, 1000, 80, 100, 80, 100, 40, 40], "growth": [0.0, 0.0, 0.0, 4.5, 0.0, 4.5, 0.0, 0.0],
		"bench": {"kind": "armor", "id": 3763},
		"icon_off": 13, "art": "icon_santa_trousers", "suit": true, "fx": ["圣诞老人套装件"], "desc": "裤子\n厚得能挡住北风。"},
	"armor:8204": {"name": "圣诞老人的雪地靴", "etype": 7, "tpl": 1857, "q": Q_LEGEND, "req": 50, "focus": [6, 7],
		"base_params": [750, 500, 20, 60, 20, 65, 60, 30], "growth": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 4.5, 4.5],
		"bench": {"kind": "armor", "id": 2857},
		"icon_off": 14, "art": "icon_santa_boots", "suit": true, "fx": ["圣诞老人套装件"], "desc": "鞋子\n踩过很多屋顶。"},
	"armor:8205": {"name": "圣诞老人之影", "etype": 19, "tpl": 5203, "q": Q_LEGEND, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"base_params": [3600, 1200, 560, 560, 560, 560, 560, 560], "growth": [45.0, 15.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0],
		"bench": {"kind": "armor", "id": 5203},
		"icon_off": 15, "art": "icon_santa_shadow", "suit": true,
		"fx": ["圣诞老人套装件", "攻击召唤圣诞老人，追加 1 段寒冰伤害", "不受「难度适应」封印"],
		"desc": "形态\n身后多了一道影子，比你自己还像圣诞老人。"},
	"armor:8206": {"name": "冬青棘环", "etype": 9, "tpl": 1097, "q": Q_LEGEND, "req": 50, "focus": [0],
		"base_params": [1000, 1000, 80, 35, 80, 35, 75, 30], "growth": [50.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		"bench": {"kind": "armor", "id": 2948},
		"icon_off": 21, "art": "icon_holly_thorn_torc", "fx": [], "desc": "项链\n冬青叶的边是锯齿，戴久了会扎人。"},
	"armor:8207": {"name": "冻铃", "etype": 10, "tpl": 3754, "q": Q_LEGEND, "req": 50, "focus": [6],
		"base_params": [800, 800, 70, 55, 70, 55, 75, 35], "growth": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 5.0, 0.0],
		"bench": {"kind": "armor", "id": 3696},
		"icon_off": 22, "art": "icon_frost_bell_ring", "fx": ["开战摇铃，敌方全体行动速度降低（2 回合）"], "desc": "戒指\n摇不响，但敌人听得见。"},
	"armor:8208": {"name": "雪绒护手", "etype": 6, "tpl": 1095, "q": Q_LEGEND, "req": 50, "focus": [3],
		"base_params": [600, 500, 35, 65, 35, 55, 20, 15], "growth": [0.0, 0.0, 0.0, 5.0, 0.0, 0.0, 0.0, 0.0],
		"bench": {"kind": "armor", "id": 3697},
		"icon_off": 23, "art": "icon_snowfur_gloves", "fx": ["寒冰承伤降低；攻击概率附加冰冻"], "desc": "护手\n里子是雪绒，外面结了一层霜。"},
	"armor:8209": {"name": "姜饼人", "etype": 14, "tpl": 4236, "q": Q_LEGEND, "req": 50, "focus": [0],
		"base_params": [2000, 1600, 260, 80, 260, 80, 120, 120], "growth": [50.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		"bench": {"kind": "armor", "id": 4252},
		"icon_off": 24, "art": "icon_gingerbread_companion",
		"fx": ["回合末随机为 1 名受伤队友回复生命", "倒下后下回合以 30% 生命复活（每场限 1 次）"], "desc": "灵兽\n缺了一条腿，跑得照样快。"},
	"armor:8210": {"name": "枯冬青花冠", "etype": 12, "tpl": 3008, "q": Q_LEGEND, "req": 50, "focus": [2],
		"base_params": [400, 400, 80, 60, 60, 60, 60, 60], "growth": [0.0, 0.0, 8.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		"bench": {"kind": "armor", "id": 3008},
		"icon_off": 25, "art": "icon_withered_holly_crown", "fx": ["按自身已损生命比例提升攻击"], "desc": "护符\n叶子早枯了，刺还在。"},
	"armor:8211": {"name": "凛冬巨型雪橇犬", "etype": 16, "tpl": 4472, "q": Q_EPIC, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"base_params": [1800, 1300, 2500, 800, 2500, 800, 150, 200], "growth": [150.0, 100.0, 50.0, 50.0, 50.0, 50.0, 4.0, 4.0],
		"bench": {"kind": "armor", "id": 4486},
		"icon_off": 31, "art": "icon_winter_sled_dog",
		"fx": ["雪原冲撞：回合初概率扑击 1 名敌人，造成伤害并眩晕 1 回合", "不受「难度适应」封印"], "desc": "坐骑\n比人高，尾巴一甩能扫倒一排。"},
	"armor:8212": {"name": "圣冬麋鹿", "etype": 16, "tpl": 4472, "q": Q_LEGEND, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"base_params": [2000, 1500, 2700, 1000, 2700, 1000, 200, 250], "growth": [160.0, 105.0, 55.0, 55.0, 55.0, 55.0, 6.0, 6.0],
		"bench": {"kind": "armor", "id": 4486},
		"icon_off": 32, "art": "icon_holy_winter_elk",
		"fx": ["鹿角回击：受击时以鹿角反击，命中目标受疗大幅降低", "不受「难度适应」封印"], "desc": "坐骑\n角上挂着冰凌。"},
	"armor:8213": {"name": "圣冬麋鹿王", "etype": 16, "tpl": 4472, "q": Q_IMMORTAL, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"base_params": [2400, 1800, 3000, 1300, 3000, 1300, 250, 300], "growth": [170.0, 110.0, 60.0, 60.0, 60.0, 60.0, 8.0, 8.0],
		"bench": {"kind": "armor", "id": 4486},
		"icon_off": 33, "art": "icon_holy_winter_elk_king",
		"fx": ["冬王威压：每回合令敌方全体物攻、魔攻降低（上限 3 层）", "不受「难度适应」封印"], "desc": "坐骑\n鹿群跟着它走。"},
	"armor:8214": {"name": "圣诞老人的雪橇", "etype": 16, "tpl": 4472, "q": Q_IMMORTAL, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"base_params": [2400, 1800, 3000, 1300, 3000, 1300, 250, 300], "growth": [170.0, 110.0, 60.0, 60.0, 60.0, 60.0, 8.0, 8.0],
		"bench": {"kind": "armor", "id": 4473},
		"icon_off": 34, "art": "icon_santa_sleigh",
		"fx": ["礼物雨：回合末随机祝福 2 名存活队友，回复全部生命、魔法与 TP，承伤 −50%（2 回合）", "不受「难度适应」封印"],
		"desc": "坐骑\n后座还堆着没送完的礼物。"},
	"armor:8215": {"name": "圣冬雪夜灵影", "etype": 16, "tpl": 4472, "q": Q_MYTH, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"base_params": [3000, 2400, 3600, 1800, 3600, 1800, 350, 400], "growth": [200.0, 130.0, 75.0, 75.0, 75.0, 75.0, 12.0, 12.0],
		"bench": {"kind": "armor", "id": 4473},
		"icon_off": 35, "art": "icon_winter_night_spirit",
		"fx": ["必带 3 条不重复混沌神话特效", "自身必定先手，每回合我方全队先于敌方行动（自身倒下或无法行动时失效）",
			"不可被红袜子吸取", "不受「难度适应」封印"],
		"desc": "坐骑\n雪夜里只看得见它的眼睛。"},
	"armor:8216": {"name": "圣诞老人的红袜子", "etype": 17, "tpl": 4536, "q": Q_IMMORTAL, "req": 0, "focus": [0, 1, 2, 3, 4, 5, 6, 7],
		"base_params": [6000, 6000, 340, 640, 340, 740, 300, 300], "growth": [50.0, 30.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0],
		"bench": {"kind": "armor", "id": 4279},
		"icon_off": 41, "art": "icon_santa_stocking",
		"fx": ["袜中藏珍：可吸取装备特效（1／35／60 级开放 1／2／3 格，不可重复，混沌神话上限 1 条；装备后于技能页「专武·特效吸取」操作）",
			"平安夜：队友受致命伤时替其抵挡并保留 1 点生命（机制即死无效），同时全队回复 50% 生命（全队每场限 1 次）；自身 99 级后，获救者下回合必定先手"],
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


## 绑定件：不能喂法宝，批量／一键／挂机出售始终跳过（Kyo 12-16／T809 起放开存星级仓库，见面礼件另由 is_welcome_gift 拦；
## T844 D476 起西游档可在正常出售入口单件出售换锻造锤，由 sell_allowed／blocks_sell 控制）。解了锁也算绑定件。
static func is_bound(rec) -> bool:
	return ENABLED and rec is Dictionary and XXmas.is_xmas_gear(rec)


static func bind_line_text() -> String:
	return BIND_LINE if SELL_ENABLED else OLD_BIND_LINE


static func welcome_bind_line_text() -> String:
	return WELCOME_BIND_LINE if SELL_ENABLED else OLD_WELCOME_BIND_LINE


## 圣诞活动件的实际七档品质（0～6）：读实例 meta.quality（含词条掷出的品质上浮，兼容 JSON 反序列化的整数 float），
## 缺省回落底件定义品质。非圣诞件返回 -1。
static func actual_quality_grade(rec) -> int:
	if not (rec is Dictionary) or not XXmas.is_xmas_gear(rec):
		return -1
	var meta = rec.get("meta")
	if meta is Dictionary and (meta as Dictionary).has("quality"):
		var q := XGear._int_of((meta as Dictionary).get("quality"))
		if q >= 0 and q <= 15:
			return XQuality.grade_of(q)
	var d := def_of(_kind_of(rec), _base_of(rec))
	if not d.is_empty():
		return XQuality.grade_of(int(d.q))
	return XQuality.grade(rec)


## T844（D476）：出售这件圣诞活动装备可得多少把锻造锤（史诗 1、传说 2、不朽 3、神话 5，按实际品质算）；非圣诞件返回 0
static func sell_hammers(rec) -> int:
	var g := actual_quality_grade(rec)
	return int(SELL_HAMMERS.get(g, 0)) if g >= 0 else 0


## T844（D476）：这件圣诞装备在当前／指定档是否允许单件出售换锻造锤（严格西游档守卫，天启篇恒返回 false）
static func sell_allowed(rec, s = null) -> bool:
	if not ENABLED or not SELL_ENABLED or not (rec is Dictionary) or not XXmas.is_xmas_gear(rec):
		return false
	var allowed := XXmas.is_xiyou_save(s) if s != null else XXmas.db_xiyou_allowed()
	return allowed and sell_hammers(rec) > 0


## T844（D476）：出售口是否拦下（非圣诞件不拦；圣诞件在关开关或非西游档时拦下）
static func blocks_sell(rec, s = null) -> bool:
	return is_bound(rec) and not sell_allowed(rec, s)


## T844（D476）：是否需要在卖前弹一次确认（仅不朽、神话活动装备）
static func needs_sell_confirm(rec, s = null) -> bool:
	return sell_allowed(rec, s) and actual_quality_grade(rec) >= SELL_CONFIRM_MIN_GRADE


## T844（D476）：不朽／神话活动装备卖前确认文案
static func sell_confirm_text(rec) -> String:
	return "出售可获锻造锤 ×%d，确认出售？" % sell_hammers(rec)


## T844 R1（P2-4）：校验当前档能否完整收下标示的锻造锤数量（不超过 9999 上限）；收不下返回 false
static func can_receive_sell_hammers(s, rec, number := 1) -> bool:
	if not (s is XState) or number <= 0:
		return false
	var hammers := sell_hammers(rec) * number
	if hammers <= 0:
		return false
	return s.item_count(SELL_HAMMER_ID) + hammers <= XState.item_max(SELL_HAMMER_ID)


## T844 R1（P2-4）：锻造锤容量不足时的游戏提示文案
static func sell_hammer_cap_notice(rec, number := 1) -> String:
	var hammers := maxi(1, sell_hammers(rec) * maxi(1, number))
	return "锻造锤持有将超上限（本次可获 ×%d），装备已保留" % hammers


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
	var want := welcome_bind_line_text()
	if note.contains(want):
		return
	for prev in [WELCOME_BIND_LINE, OLD_WELCOME_BIND_LINE, BIND_LINE, OLD_BIND_LINE]:
		if note.contains(prev):
			item["note"] = note.replace(prev, want)
			return
	var line := "<pos=APs text=\\c[2]%s size=18 color=rgba(255,255,255,1) line=false align=0>" % want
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
	var base_ps: Array = (d.get("base_params", []) as Array) if STAT_BUFF_V844 else []
	out["params"] = base_ps.duplicate() if base_ps.size() == 8 else (template.get("params", [0, 0, 0, 0, 0, 0, 0, 0]) as Array).duplicate()
	out[META_STAT_VER] = STAT_V844 if STAT_BUFF_V844 else 0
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
	lines.append(line.call("\\c[1]成长：属性随等级提升（上限 %d 级）" % GROWTH_CAP))
	lines.append(line.call("全职业可装备"))
	lines.append(line.call("\\c[2]" + bind_line_text()))
	return "\n".join(lines)


## 编好的 customParams（与转换器 <Custom Parameters> 同格式，XActor.custom_param 读底件原件）
static func custom_params(kind: String, id: int, buffed = null) -> Dictionary:
	var d := def_of(kind, id)
	if d.is_empty():
		return {"params": [], "ignored": [], "levelCap": GROWTH_CAP}
	var use_buff := STAT_BUFF_V844 if buffed == null else bool(buffed)
	var growth: Array = d.get("growth", [])
	var focus: Array = d.get("focus", [])
	var mul := float(GROWTH_QMUL.get(int(d.q), 1.0))
	var terms := []
	for i in 8:
		var lv_step := float(growth[i]) if (use_buff and growth.size() == 8) else ((float(GROWTH_STEP[i]) * mul) if focus.has(i) else 0.0)
		terms.append({"k": 0.0, "level": lv_step, "vars": {}})
	return {"params": terms, "ignored": [], "levelCap": GROWTH_CAP}


# ==== T844（D477）面板上调与老存档迁移／回滚 ====

## 改前（v0）基础 8 维面板（取原模板件 params）
static func old_base_params(kind: String, id: int) -> Array:
	var d := def_of(kind, id)
	if d.is_empty():
		return [0, 0, 0, 0, 0, 0, 0, 0]
	var tbl_name := "Weapons" if kind == "weapon" else "Armors"
	var tpl := XDB.rec(tbl_name, int(d.tpl))
	var ps = tpl.get("params", [])
	if ps is Array and (ps as Array).size() == 8:
		var out := []
		for i in 8:
			out.append(int(roundf(float(ps[i]))))
		return out
	return [0, 0, 0, 0, 0, 0, 0, 0]


## 改后（v1）基础 8 维面板
static func new_base_params(kind: String, id: int) -> Array:
	var d := def_of(kind, id)
	var ps = d.get("base_params", [])
	if ps is Array and (ps as Array).size() == 8:
		var out := []
		for i in 8:
			out.append(int(roundf(float(ps[i]))))
		return out
	return old_base_params(kind, id)


## 单件 v0 → v1 基础面板差值（8 维整数）
static func stat_delta(kind: String, id: int) -> Array:
	var old_p := old_base_params(kind, id)
	var new_p := new_base_params(kind, id)
	var out := []
	for i in 8:
		out.append(int(new_p[i]) - int(old_p[i]))
	return out


## 给定人物等级 lv 时的圣诞装备完整 8 维面板（基础 params ＋ customParams 成长，不含词条）
static func panel_at(kind: String, id: int, lv: int, buffed := true) -> Array:
	var base := new_base_params(kind, id) if buffed else old_base_params(kind, id)
	var cp := custom_params(kind, id, buffed)
	var terms: Array = cp.get("params", [])
	var cap := float(cp.get("levelCap", GROWTH_CAP))
	var eff := minf(float(lv), cap) if cap > 0.0 else float(lv)
	var out := []
	for i in 8:
		var g := float(terms[i].k) + float(terms[i].level) * eff if i < terms.size() else 0.0
		out.append(int(roundf(float(base[i]) + g)))
	return out


## 对标原版装备信息（{"kind": "weapon"|"armor", "id": int}）
static func benchmark_of(kind: String, id: int) -> Dictionary:
	var b = def_of(kind, id).get("bench", {})
	return b if b is Dictionary else {}


## D477（T844 R1 P2-2）：对标件计算时采用的人物等级（固定等级件同 lv；不限等级件取 min(lv + 10, GROWTH_CAP)）
static func benchmark_level_for(kind: String, id: int, lv: int) -> int:
	var d := def_of(kind, id)
	if int(d.get("req", 0)) <= 0:
		return mini(lv + 10, GROWTH_CAP)
	return lv


## 对标原版装备在人物等级 lv 时的实际造装 8 维面板（经 XGear.template 含备注属性覆盖 ＋ customParams 等级成长）
static func benchmark_panel_at(kind: String, id: int, lv: int) -> Array:
	var b := benchmark_of(kind, id)
	if b.is_empty():
		return [0, 0, 0, 0, 0, 0, 0, 0]
	var tpl := XGear.template(str(b.kind), int(b.id))
	if tpl.is_empty():
		return [0, 0, 0, 0, 0, 0, 0, 0]
	var bench_lv := benchmark_level_for(kind, id, lv)
	var ps: Array = tpl.get("params", [0, 0, 0, 0, 0, 0, 0, 0])
	var cp = tpl.get("customParams", {})
	var terms: Array = cp.get("params", []) if cp is Dictionary else []
	var cap := float(cp.get("levelCap", 0)) if cp is Dictionary else 0.0
	var eff := minf(float(bench_lv), cap) if cap > 0.0 else float(bench_lv)
	var out := []
	for i in 8:
		var v := float(ps[i]) if i < ps.size() else 0.0
		if i < terms.size() and terms[i] is Dictionary:
			v += float(terms[i].get("k", 0.0)) + float(terms[i].get("level", 0.0)) * eff
		out.append(int(roundf(v)))
	return out


## 切换 D477 面板开关并清理表外与角色成长缓存（测试与回滚用）
static func set_stat_buff(on: bool) -> void:
	STAT_BUFF_V844 = on
	XXmasRecords.clear_cache()
	for k in DEFS:
		for suf in ["", ":xy", ":xm0", ":xm1"]:
			XActor._custom_param_cache.erase(str(k) + suf)


## 同步单件圣诞装备说明卡里的绑定行（SELL_ENABLED 开／关双向一致）
static func _sync_bind_note(item: Dictionary) -> bool:
	var note := str(item.get("note", ""))
	if note == "":
		return false
	var is_wg := is_welcome_gift(item)
	var want := welcome_bind_line_text() if is_wg else bind_line_text()
	var prev := (OLD_WELCOME_BIND_LINE if SELL_ENABLED else WELCOME_BIND_LINE) if is_wg else (OLD_BIND_LINE if SELL_ENABLED else BIND_LINE)
	if prev != want and note.contains(prev):
		item["note"] = note.replace(prev, want)
		return true
	return false


static func _record_save_backup(s, item: Dictionary, kind: String, base: int, bak: Array) -> void:
	if not (s is XState) or not XXmas.is_xiyou_save(s) or bak.size() != 8:
		return
	var iid := str(item.get("instanceId", ""))
	if iid == "":
		return
	var bmap: Dictionary = XXmas.ensure_section(s, FLAG_STAT_BAK, false)
	if not bmap.has(iid):
		bmap[iid] = {"kind": kind, "base": base, "params": bak.duplicate()}


## T844（D477）单件实例面板双向同步（v0 ↔ v1）：
## - 升到 v1 前先把旧 params 备份到实例 _xmas_stat_v0_bak；record_save_backup=true 时按当前 instanceId 记入存档
##   flags["xmas_2026"]["stat_v844_backup"][instanceId]（星级仓库列表预览传 false 不污染当前档，确认取出分配新号后再按新号补记）；
## - 用新旧基础面板差值 delta 叠加到实例 params，完整保留既有随机词条、强化与宝珠增量；
## - 关 STAT_BUFF_V844 时减去同一差值并恢复旧 customParams，实现无损回滚；重复调用幂等。
static func sync_stat_item(item: Dictionary, s = null, record_save_backup := true) -> bool:
	if not ENABLED or item.is_empty() or not XXmas.is_xmas_gear(item):
		return false
	var kind := _kind_of(item)
	var base := _base_of(item)
	if def_of(kind, base).is_empty():
		return false
	var changed := _sync_bind_note(item)
	var cur_v := int(item.get(META_STAT_VER, 0))
	var want_v := STAT_V844 if STAT_BUFF_V844 else 0
	if cur_v == want_v:
		if want_v == STAT_V844 and record_save_backup:
			var existing_bak = item.get(META_STAT_BAK)
			if existing_bak is Array and (existing_bak as Array).size() == 8:
				_record_save_backup(s, item, kind, base, existing_bak)
		return changed
	var delta := stat_delta(kind, base)
	var raw_ps = item.get("params", [])
	var ps := []
	for i in 8:
		ps.append(int(roundf(float(raw_ps[i]))) if raw_ps is Array and i < (raw_ps as Array).size() else 0)
	if want_v == STAT_V844 and cur_v < STAT_V844:
		var bak := ps.duplicate()
		item[META_STAT_BAK] = bak
		if record_save_backup:
			_record_save_backup(s, item, kind, base, bak)
		for i in 8:
			ps[i] = int(ps[i]) + int(delta[i])
		item["params"] = ps
		item["customParams"] = custom_params(kind, base, true).duplicate(true)
		item[META_STAT_VER] = STAT_V844
		return true
	if want_v == 0 and cur_v >= STAT_V844:
		for i in 8:
			ps[i] = int(ps[i]) - int(delta[i])
		item["params"] = ps
		item["customParams"] = custom_params(kind, base, false).duplicate(true)
		item.erase(META_STAT_VER)
		item.erase(META_STAT_BAK)
		return true
	return changed


## 供星级仓库存取等外围入口调用（严格守西游档；天启篇与空档恒为空操作；预览传 record_save_backup=false 不写当前档备份）
static func sync_gear_for_state(s, item: Dictionary, record_save_backup := true) -> bool:
	if not XXmas.is_xiyou_save(s):
		return false
	return sync_stat_item(item, s, record_save_backup)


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
	item[META_STAT_VER] = STAT_V844 if STAT_BUFF_V844 else 0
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
	if xiyou:
		# T844（D477／D476）：西游老存档既有圣诞装备（背包、穿戴栏、本地仓库）按差值同步面板与绑定文案（迁移前备份、可回滚、幂等）
		for g in s.gear:
			if g is Dictionary and XXmas.is_xmas_gear(g):
				sync_stat_item(g, s)
		for w in s.warehouses.values():
			if w is Dictionary and w.get("items") is Dictionary:
				var items: Dictionary = w.items
				for k in ["weapon", "armor"]:
					var arr = items.get(k)
					if arr is Array:
						for g in arr:
							if g is Dictionary and XXmas.is_xmas_gear(g):
								sync_stat_item(g, s)
	for a in s.actors.values():
		var removed := []
		var stat_changed := false
		if xiyou:
			for e in a.equips:
				if e is Dictionary and XXmas.is_xmas_gear(e) and sync_stat_item(e, s):
					stat_changed = true
			removed = release_conflict(a)
		else:
			for i in a.equips.size():
				var e = a.equips[i]
				if e is Dictionary and not e.is_empty() and XXmas.is_xmas_gear(e):
					removed.append(e)
					a.equips[i] = null
		if removed.is_empty():
			if stat_changed:
				XActor.read_touch()
				a.param_mark_dirty()
			continue
		s.gear.append_array(removed)
		XActor.read_touch()
		a.refresh_passive()
		out.append_array(removed)
	return out
