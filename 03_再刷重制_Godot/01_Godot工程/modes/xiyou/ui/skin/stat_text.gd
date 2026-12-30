class_name XStatText
extends RefCounted
## 【cc·T888·未经审查】启封属性标色和改名（D507，Kyo 12-23）。全部只改显示：字段名、存档、数据文字、伤害公式都不动。
## - 颜色：全工程一张表 COLORS；属性名和紧挨着的数值一起上色。箭头和差值照旧绿涨红跌（不从这里走）。
## - 改名：物理防御、防御力、物防 → 物理抗性、物抗；魔法防御、魔防 → 魔法抗性、魔抗；双防 → 双抗。指令、姿态、定位的「防御」不动。
##   只在画字时换，所以读卡面文字的解析器（卡面检查、说明卡、装备检索）看到的还是原文。绝大多数替换前后字数相同，折行和列宽不变。
##   T979（D558）：敏捷、当属性讲的「速度」→ 行动速度；原版说明里的「攻击次数 +N」→ 攻击速度 +N00%；「再释放」按意思分：通用几率 → 战技回响／魔法回响，点名某招的 → 再施放。
##   启封自己的数据和代码里不再写攻击次数、再释放（启封用词扫描.py 拦），这里只管和西游档共用的原版说明；敏捷、速度照 T888 的办法留在数据里，画字时换。
## - 入口：XUiSkin.ds、XSkinArt.bg_string、XMVCanvas.text 已接好，新页面照常调就行；
##   会折行的段落用 runs＋paint 按整段找词（词被折到两行也认得）；「名」「数」分两次画的用 tint(名, 原色)。
## - 只在启封档生效；ENABLED＝false 回到改前。

static var ENABLED := true

## 唯一的颜色表。换颜色只改这里（专项 xiyou_tianqi_stat_text 会查对比度）
const COLORS := {
	"hp": Color("f47c7c"),       # 生命：红（偏软，和神话的玫红、警示的橙分开）
	"heal": Color("86d67f"),     # 治疗、回复：绿
	"mp": Color("6ba6f8"),       # 魔法：蓝
	"mat": Color("bf92f5"),      # 魔法攻击、魔法伤害：紫
	"atk": Color("f0a04b"),      # 物理攻击、物理伤害：橙
	"def": Color("c9b318"),      # 物理抗性：土黄（跟雷电的亮黄、标题的旧金分得开）
	"mdf": Color("5cd3d0"),      # 魔法抗性：青
	"agi": Color("bfe06a"),      # 行动速度：黄绿
	"spd": Color("e8c25a"),      # 攻击速度：麦黄
	"echo": Color("a9b8ff"),     # 战技回响、魔法回响：蓝紫
	"luk": Color("f3a6d2"),      # 幸运：粉
	"cri": Color("f7b39b"),      # 暴击率
	"cdm": Color("e59a86"),      # 暴击伤害（同族，深一档）
	"drain": Color("d9799b"),    # 吸血
	"shield": Color("b7cdea"),   # 护盾
	"pen": Color("d9b48c"),      # 穿透
	"true": Color("ffffff"),     # 真实伤害
	"hit": Color("c4bb80"),      # 命中
	"eva": Color("8cc4aa"),      # 闪避
	"res": Color("9fc9d6"),      # 不分系的抗性（全抗性、异常抗性）
	"tp": Color("46e0b0"),       # 怒气、TP
}

## 单独一格写着的属性名 → 颜色键（「名」「数」分两次画的地方用；这里可以放单看会有歧义的「魔法」「攻击」「防御」）
const NAMES := {
	"生命": "hp", "生命值": "hp", "最大生命": "hp", "最大生命值": "hp", "生命上限": "hp", "HP": "hp",
	"魔法": "mp", "魔法值": "mp", "最大魔法": "mp", "最大魔法值": "mp", "魔法上限": "mp", "法力": "mp", "MP": "mp",
	"攻击": "atk", "攻击力": "atk", "物攻": "atk", "物理攻击": "atk", "力量": "atk",
	"防御": "def", "防御力": "def", "物防": "def", "物理防御": "def", "物抗": "def", "物理抗性": "def",
	"魔攻": "mat", "魔法攻击": "mat", "智力": "mat", "技能伤害": "mat",
	"魔防": "mdf", "魔法防御": "mdf", "魔抗": "mdf", "魔法抗性": "mdf",
	"敏捷": "agi", "速度": "agi", "行动速度": "agi", "攻击速度": "spd", "战技回响": "echo", "魔法回响": "echo", "幸运": "luk",
	"命中": "hit", "命中率": "hit", "闪避": "eva", "闪避率": "eva", "回避率": "eva", "物理闪避": "eva", "魔法闪避": "eva", "暴击闪避": "eva",
	"暴击": "cri", "暴击率": "cri", "暴击伤害": "cdm", "爆伤": "cdm", "暴伤": "cdm", "爆伤加成": "cdm", "反击": "cdm", "反击率": "cdm", "魔法消耗": "mp",
	"生命回复": "hp", "生命自动回复": "hp", "生命自动回复率": "hp", "生命恢复速率": "hp", "魔法回复": "mp", "魔法自动回复": "mp", "魔法自动回复率": "mp", "魔法恢复速率": "mp", "魔法消耗率": "mp",
	"魔法闪避率": "eva", "物理闪避率": "eva", "暴击闪避率": "eva", "魔法反射": "eva", "魔法反射率": "eva", "恢复效果": "heal", "受疗": "heal", "药剂恢复率": "heal", "药剂效果": "heal",
	"TP 回复": "tp", "TP 充能": "tp", "能量自动回复": "tp", "能量自动回复率": "tp", "特技恢复速率": "tp", "特技补充率": "tp",
	"吸血": "drain", "护盾": "shield", "穿透": "pen", "治疗": "heal", "治疗效果": "heal", "回复效果": "heal", "怒气": "tp", "TP": "tp",
}

## 整句里找词：[颜色键, 正则片段]，按次序认第一个。单看有歧义的词（魔法、攻击、命中、速度）要后面跟着数才算
const _SIGNED := "(?=\\s*[：:＋+\\-−－×xX*]\\s*\\d)"
const _WORDS := [
	["true", "真实伤害|真伤"],
	["cdm", "暴击伤害|爆击伤害|爆伤|暴伤"],
	["eva", "暴击闪避率?|物理闪避率?|魔法闪避率?|闪避率?|回避率"],
	["cri", "被暴击率?|暴击率?"],
	["mat", "(?:最大)?(?:魔法攻击力?|魔攻|魔法伤害|技能伤害|(?:[凡玄天]技、?)+伤害|(?<!心)[法魔]伤(?![害势口痕者]))"],
	["atk", "(?:最大(?=[物魔攻行敏]))?(?:物理攻击力?|物攻|攻击力|双攻|物理伤害|(?<![怪猎])物伤(?![害势口痕者])|(?<!普通)(?<!每次)(?<!次)攻击" + _SIGNED + ")"],
	["mdf", "(?:最大)?(?:魔法抗性|魔抗)"],
	["def", "(?:最大)?(?:物理抗性|物抗|双抗)"],
	["hp", "最大生命值?|生命上限|生命值|当前生命|生命(?![之力体])|血量|(?<![A-Za-z])HP(?![A-Za-z])"],
	["mp", "最大魔法值?|魔法上限|魔法值|法力值?|魔法消耗|(?<=生命[、和与])魔法(?![攻抗伤闪])|魔法" + _SIGNED + "|(?:\\d[\\d,]*+\\s*)?(?<![A-Za-z])MP(?![A-Za-z])"],
	["spd", "攻击速度"],
	["echo", "(?:战技|魔法)回响"],
	["agi", "(?:最大(?=[物魔攻行]))?(?:行动速度|敏捷|(?<![击手动])速度" + _SIGNED + ")"],
	["luk", "(?:最大)?(?:幸运)"],
	["drain", "吸血"],
	["shield", "护盾"],
	["pen", "穿透率?"],
	["heal", "治疗量?|回复量?|(?<!不可)(?<!无法)(?<!不能)(?<!不)(?<!请)恢复(?!后再来|默认|原|为|生效|成长|对应成长|对应订单|配套)量?"],
	["hit", "命中率|命中" + _SIGNED],
	["res", "全(?:元素|属性|系)?抗性?|所有抗性|元素抗性|异常抗性|减益抗性|减益抵抗|属性抗性"],
	["tp", "怒气|(?:\\d[\\d,]*+\\s*)?(?<![A-Za-z])TP(?![A-Za-z])"],
]
const _NUM := "[＋+\\-−－×xX*]?\\s*\\d[\\d,.]*+(?:\\s*[%％万亿])?"
## 紧跟在后面的数算同一项；后面是「2回合」「3段」这种计数的不算
const _AFTER := "(?:(?:\\s*[：:]\\s*|\\s*各?\\s*)(?=[＋+\\-−－×xX*\\s：:各]|\\d[\\d.]*+[%％]|(?<=[：:\\s各]))" + _NUM + "(?:\\s*(?:→|～|~|/)\\s*" + _NUM + ")?(?!\\s*(?:回合|层|段|次|个|名|阶|级|秒|颗|件|点TP)))?"
## 紧贴在前面的百分比（「无视25%双抗」「回复 2%最大生命」）
const _BEFORE := "(?:\\d[\\d.]*+\\s*[%％]\\s*(?:的|目标|自身|自己)?)?"

const CACHE_MAX := 4000
static var plain := false        # 画闲文时临时打开：只改名、不上色
static var _re: RegEx
static var _guard: RegEx
static var _keys := []          # 第 k 个捕获组 → 颜色键
static var _rename := []        # [[RegEx, 换成], …]
static var _show_cache := {}
static var _runs_cache := {}


static func on() -> bool:
	return ENABLED and XTianqi.active(XState.current)


# ---- 改名 ----

## 画出来的字：旧称呼换成新称呼。反复调用结果不变
static func show(s: String) -> String:
	if not (s.contains("防") or s.contains("敏捷") or s.contains("速度") or s.contains("释放") or s.contains("攻击次数") or s.contains("法力") or s.contains("＋")) or not on():
		return s
	if _show_cache.has(s):
		return _show_cache[s]
	if _rename.is_empty():
		for p in [
			# 带元素名的是那一系的抗性，要排在所有「防御」规则前面；「全防御」是物抗、魔抗一起
			["(火焰|寒冰|大地|雷电|自然|奥术|神圣|黑暗|虚空|混沌|空间|水|风)(?:系|属性)?防御(?![姿状形者])", "${1}抗性"], ["奥数防御", "奥术抗性"], ["全防御", "双抗"],
			["物理防御力?", "物理抗性"], ["魔法防御力?", "魔法抗性"], ["防御力", "物理抗性"],
			["物防", "物抗"], ["魔防", "魔抗"], ["双防(?!御)", "双抗"],
			# 无视、穿透的是「这一下该算的那道」，物理打物抗、魔法打魔抗，所以写双抗
			["压制防御", "压制双抗"],   # 甚尔的敏锐五感（toji.gd:299-301）物抗、魔抗均乘 0.9
			["(无视[^，。；、（）\\n]{0,12}?)防御(?![姿状形])", "${1}双抗"],
			["(\\d+[%％]\\s*的?)防御(?![姿状形效])", "${1}双抗"],   # 也管到「魔攻+10% 防御+15%」（水遁*大瀑布）：那招实际物抗、魔抗都加，正好
			["防御(?=更高|越高)", "双抗"], ["防御(?=最多按)", "物抗"],   # 武道解析（garou.gd:655）只减物抗；敏锐五感（10206）源文已写双抗
			# 单写「防御」：逐条对过代码（T888 返修），和别的属性并列、「所有」「全体」「提升500」「-500防御」「随使用者等级」这些两抗都动；
			# 后面直接跟加减数的（终级防御+100、紫薯月饼+5、破点「敏捷、防御-300」、词条「防御:+12」）只动物抗
			["(所有|全体)防御", "${1}双抗"],
			["防御(?=\\s*[xX*]\\s*\\d)", "物抗"], ["偏重生命与防御", "偏重生命与物抗"],   # 公式里的「-防御x0.5」、圣诞红袍（只加物抗）
			["变为防御", "变为双抗"], ["防御(?=有关|当前蓝量)", "双抗"],   # 身经百战；木遁、沸遁、溶遁、熔遁（血继自带的加成都是两抗）
			["防御(?=\\s*[：:]?\\s*[＋+\\-−－×]\\s*\\d|[：:]\\s*\\d)", "物抗"],
			["防御(?=[、与和](?:魔抗|魔法抗性))", "物抗"],   # 已经另写了魔抗
			["防御(?=[、与和](?:魔攻|敏捷|幸运|抗性))", "双抗"],
			["((?:生命|魔法|敏捷|魔攻|幸运|物攻)[、与和])防御(?![姿状形效])", "${1}双抗"],
			["([＋+\\-−－]\\d+)防御(?![姿状形效])", "${1}双抗"],
			["防御(?=(?:下降|减少|提升|降低|提高)\\d|\\d|敏捷|随使用)", "双抗"],
			["防御强化", "双抗强化"],
			["最大法力", "最大魔法"], ["法力回复", "魔法回复"],
			# ---- T979 行动速度（名字里指明加哪项属性的也换；敏捷护盾光环是专名，「轻盈敏捷」是形容词）
			["(?<!轻盈)敏捷(?!护盾光环)", "行动速度"],
			# 「速度」只换当属性讲的：带数、比快慢、和别的属性并列；出手速度、手速、飞行速度、速度补正不动
			["(?<![动击手的翔行放应度])速度(?=\\s*(?:各|额外|独立乘以|增加|提高|降低)?\\s*[＋+\\-−－×xX*]?\\s*\\d)", "行动速度"],
			["(?<![动击手的翔行放应度])速度(?=[、和与]幸运|高于|提供|幸运|与其他|÷)", "行动速度"], ["(?<=己·|狗·|敌·|自身|对手|敌人|物攻、|魔抗、|物攻与|点|\\d )速度(?![之快])", "行动速度"], ["(?<=剑技每段均有|人形时物攻、魔攻 ×1.1，)速度", "行动速度"],
			# ---- T979 攻击速度：写实际能拿到的数，自带、装备各最多 +100%，原文写几次都一样。「攻击次数：3」是这一招打几段
			["（另加额外攻击次数）", ""],   # 冥羽连葬：启封段数固定（T978）
			["攻击次数(?=\\s*[：:]\\s*\\d)", "段数"],
			["(?:额外|普通|普攻)?攻击次数\\s*(?:增加|加)?\\s*[:：]?\\s*[＋+]?\\s*(\\d+)", "攻击速度 +100%"],
			# ---- T979 回响：几率通用的是回响，点名某招的是再施放
			["(?:你的)?(战技|魔法)(?:技能)?有\\s*(\\d+)\\s*%\\s*的?(?:几率|概率)再次释放", "$1回响 +$2%"],
			["(?<!独特)(?:你的)?(?:所有)?技能有\\s*(\\d+)\\s*%\\s*的?(?:几率|概率)再次释放", "战技回响、魔法回响各 +$1%"],
			["你有\\s*(\\d+)\\s*%\\s*的?(?:几率|概率)再次释放魔法", "魔法回响 +$1%"], ["你有\\s*(\\d+)\\s*%\\s*的?(?:几率|概率)再次释放(?:技能)?", "战技回响、魔法回响各 +$1%"],
			["(战技|魔法)再次?释放(?:概率|几率)?(?=\\s*[＋+]\\s*\\d)", "$1回响"],
			["再动[，,、]\\s*再次?释放\\s*[＋+]\\s*(\\d+(?:\\.\\d+)?\\s*%)", "再动、战技回响、魔法回响各 +$1"],
			["(?:技能)?再次?释放(?:概率|几率)?\\s*[＋+]\\s*(\\d+(?:\\.\\d+)?\\s*%)", "战技回响、魔法回响各 +$1"],
			["再动([，,、])再释放(?=[，,、])", "再动$1战技回响$1魔法回响"],
			["(?:如果|若)?(?:该|此)技能击(?:杀|倒)敌人后?，?则?再次?释放(?:一次)?", "此技能击倒敌人后再施放一次"], ["(?:有\\s*)?(\\d+\\s*%)\\s*的?(?:几率|概率)再次?释放(?:该|此)技能", "$1 概率再施放一次"],
			["(?<![·\\-])会?再次?释放(?=$|[，。；、,;）)])", "再施放一次"],
			["再次?释放(?=[一\\d]|\\s\\d)", "再施放 "], ["再次?释放", "再施放"], ["再施放 一", "再施放一"], ["再施放  ", "再施放 "],
			["(?<=[\\x{4e00}-\\x{9fff}A-Za-z])(\\s*)＋(?=\\d)", "$1+"],   # 写加成的加号统一半角；算式里的不动
		]:
			_rename.append([RegEx.create_from_string(p[0]), p[1]])
	var out := s
	for r in _rename:
		out = (r[0] as RegEx).sub(out, r[1], true)
	if _show_cache.size() >= CACHE_MAX:
		_show_cache.clear()
	_show_cache[s] = out
	return out


## 单独一格的属性名：「防御」在这里就是物抗
static func label(name: String) -> String:
	return "物抗" if name == "防御" and on() else show(name)


## 说明文字刚从数据取出来时过一遍：老文案的「物理抗性」「无视敌人物抗」指物理系元素，写全成「物理系抗性」，不跟新的物理抗性撞名。
## 只能对原文调一次（改名后的「物理抗性」不能再过）
static func source(s: String) -> String:
	if not s.contains("抗") or not on():
		return s
	return RegEx.create_from_string("(无视(?:目标|敌人|敌方)?)物抗").sub(s.replace("物理抗性", "物理系抗性"), "${1}物理系抗性", true)


## 搜索用：新称呼换回数据里的旧称呼（物理抗性、物抗 → 物防）；旧词原样，所以新旧两种都搜得到
static func old_word(w: String) -> String:
	if not on():
		return w
	w = w.replace("命中率", "命中")   # T907：启封名目统一写「命中」，搜旧词照样找得到
	w = w.replace("行动速度", "敏捷")   # T979
	if not w.contains("抗"):
		return w
	for p in [["物理抗性", "物防"], ["魔法抗性", "魔防"], ["物抗", "物防"], ["魔抗", "魔防"], ["双抗", "双防"]]:
		w = w.replace(p[0], p[1])
	return w


## 搜索用：这个词现在写成什么（含它自己）。旧词、简称也找得到新写法（T979）
static func new_words(w: String) -> Array:
	return [w] + ALIAS.get(w, []) if on() else [w]


const ALIAS := {"攻速": ["攻击速度"], "攻击次数": ["攻击速度"], "连击": ["攻击速度"], "再释放": ["回响", "再施放"], "再次释放": ["回响", "再施放"], "敏捷": ["行动速度"], "速度": ["行动速度", "攻击速度"]}


# ---- 颜色 ----

## 属性名的颜色；不认识返回 null
static func color_of(name: String):
	var n := name.strip_edges().trim_suffix("：").trim_suffix(":")
	if NAMES.has(n):
		return COLORS[NAMES[n]]
	return null


## 正文、次要字这类没有别的意思的颜色才换；品质名、金标题、涨跌色、停用的暗灰都不动
static func neutral(c: Color) -> bool:
	return c.s < 0.25 and c.v >= 0.6


## 「名」「数」分两次画时给每一格取色：name 是属性名、base 是没有属性意思的颜色才换
static func tint(name: String, base: Color) -> Color:
	if not on() or not neutral(base):
		return base
	var c = color_of(name)
	return Color(c as Color, base.a) if c is Color else base


## 整格就是一项的字（「物抗+5%」「敏捷」），给只能一种颜色的 Label 用；混着别的字就照原色
static func whole(s: String, base: Color) -> Color:
	var c := tint(s, base)
	if c != base or not on() or not neutral(base):
		return c
	var t := show(s)
	var rs := runs(t)
	return Color(rs[0][2] as Color, base.a) if rs.size() == 1 and rs[0][0] == 0 and rs[0][1] == t.length() else base


## 胶囊标签（金字、只有一种颜色）：开头就是属性的跟着属性走（「HP 380 / 482」），别的照旧
static func lead(s: String, base: Color) -> Color:
	var rs := runs(show(s))
	return Color(rs[0][2] as Color, base.a) if not rs.is_empty() and rs[0][0] == 0 else base


## 量条旁的淡粉、淡蓝、淡青数字（HP_TEXT 这三个常量）换成表里的生命、魔法、怒气色
static func bar_text(c: Color) -> Color:
	for p in [[XUiSkin.HP_TEXT, "hp"], [XUiSkin.MP_TEXT, "mp"], [XUiSkin.TP_TEXT, "tp"]]:
		if is_equal_approx(c.r, p[0].r) and is_equal_approx(c.g, p[0].g) and is_equal_approx(c.b, p[0].b):
			return Color(COLORS[p[1]] as Color, c.a)
	return c


static func _compile() -> void:
	var parts := []
	_keys = []
	for w in _WORDS:
		parts.append("(" + str(w[1]) + ")")
		_keys.append(str(w[0]))
	var els := []
	for e in range(1, XHelpCard.ELEMENT_COLORS.size()):
		var n := str(XDB.system().get("elements", [])[e]) if e < (XDB.system().get("elements", []) as Array).size() else ""
		if n != "" and n != "治疗":
			els.append(n)
			parts.insert(0, "(%s(?:系|属性)?(?:抗性|伤害|元素|增幅|承伤|穿透|加成|伤(?![口痕者])))" % n if n != "物理" else "(物理系(?:抗性|伤害))")
			_keys.insert(0, e)
	for a in [["火", 2], ["冰", 3], ["雷", 5], ["暗", 9]]:   # 装备上的简写「火伤、物伤+50%」（排除「以火伤敌」）
		parts.append("(%s伤(?![害势口痕者敌]))" % a[0])
		_keys.append(a[1])
	_guard = RegEx.create_from_string("[\\d，。；：:、%％]")
	# 「」『』《》【】里的是招名、物品名，整段跳过
	_re = RegEx.create_from_string("「[^」]*」|『[^』]*』|《[^》]*》|【[^】]*】|" + _BEFORE + "(?:" + "|".join(parts) + ")" + _AFTER)


static func _key_color(k) -> Color:
	return Color(XHelpCard.ELEMENT_COLORS[k]) if k is int else COLORS[k]


## 一段（已改名的）字里要上色的区间：[[起, 止, 颜色], …]。没有数字也没有标点的短词当名字看，不上色
static func runs(s: String) -> Array:
	if s.length() < 3 or plain or not on():
		return []
	if _runs_cache.has(s):
		return _runs_cache[s]
	if _re == null:
		_compile()
	var out := []
	if _guard.search(s) != null:
		for m in _re.search_all(s):
			for g in range(1, m.get_group_count() + 1):
				if m.get_start(g) >= 0 and m.get_end(g) > m.get_start(g):
					out.append([m.get_start(), m.get_end(), _key_color(_keys[g - 1])])
					break
	for g in [["玄·", "fine"], ["天·", "perfect"]]:   # T907：词条行开头的成色字（洗词条、吸收、七印）跟装备卡小方块同色
		var at := 3 if s.begins_with("〔吸〕") else 0
		if s.substr(at, 2) == g[0]:
			out.push_front([at, at + 1, XTianqiAffixText.grade_color(g[1])])
	if _runs_cache.size() >= CACHE_MAX:
		_runs_cache.clear()
	_runs_cache[s] = out
	return out


## 一段字 → [[字, 颜色], …]，拼起来就是改名后的原文
static func spans(s: String, base: Color) -> Array:
	var t := show(s)
	var out := []
	var at := 0
	if neutral(base):
		for r in runs(t):
			if r[0] > at:
				out.append([t.substr(at, r[0] - at), base])
			out.append([t.substr(r[0], r[1] - r[0]), Color(r[2], base.a)])
			at = r[1]
	if at < t.length():
		out.append([t.substr(at), base])
	return out


## 已经分好色的一串：没有特别颜色的那几段再按属性拆
static func refine(list: Array) -> Array:
	if not on():
		return list
	var out := []
	for sp in list:
		out.append_array(spans(str(sp[0]), sp[1]))
	return out


## 画 s 的 [from, to) 这一截（s 要先过 show），按整段的词上色；没有可上色的返回 false，由调用方照原样画。
## outline_px＞0 时先描边
static func paint(ci: CanvasItem, font: Font, pos: Vector2, s: String, from: int, to: int, fs: int, base: Color, outline_px := 0, outline_col := Color.BLACK) -> bool:
	if not neutral(base):
		return false
	var rs := runs(s)
	if rs.is_empty():
		return false
	var pieces := []
	var at := from
	for r in rs:
		var a := maxi(int(r[0]), from)
		var b := mini(int(r[1]), to)
		if b <= a:
			continue
		if a > at:
			pieces.append([s.substr(at, a - at), base])
		pieces.append([s.substr(a, b - a), Color(r[2], base.a)])
		at = b
	if at == from:
		return false
	if at < to:
		pieces.append([s.substr(at, to - at), base])
	var x := pos.x
	for p in pieces:
		p.append(x)
		if outline_px > 0 and base.a > 0.0:
			ci.draw_string_outline(font, Vector2(x, pos.y), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline_px, outline_col)
		x += font.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	for p in pieces:
		ci.draw_string(font, Vector2(p[2], pos.y), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, p[1])
	return true


## 整串画（带对齐和限宽，超宽截到放得下的字数，同 draw_string）；不用上色返回 false
static func paint_line(ci: CanvasItem, font: Font, pos: Vector2, s: String, align: int, width: float, fs: int, base: Color, outline_px := 0, outline_col := Color.BLACK) -> bool:
	if align == HORIZONTAL_ALIGNMENT_FILL or not neutral(base) or runs(s).is_empty():
		return false
	var to := s.length()
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if width > 0.0:
		while to > 0 and w > width:
			to -= 1
			w = font.get_string_size(s.substr(0, to), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			pos.x += (width - w) / 2.0
		elif align == HORIZONTAL_ALIGNMENT_RIGHT:
			pos.x += width - w
	return paint(ci, font, pos, s, 0, to, fs, base, outline_px, outline_col)


# ---- 减伤百分比（D508，等 T889 的公式）----

## T889 的「这个抗性在当前层减伤多少」接这里：Callable(actor: XActor, param: int) -> float，0～1；param 3＝物抗、5＝魔抗。没接＝不显示
static var mitigation_fn := Callable()


## 物抗、魔抗数值后面的小字，如「减伤 43%」；别的属性、没接函数时是空串
static func mitigation(a: XActor, param: int) -> String:
	if a == null or not (param in [3, 5]) or not mitigation_fn.is_valid() or not on():
		return ""
	return "减伤 %d%%" % roundi(float(mitigation_fn.call(a, param)) * 100.0)
