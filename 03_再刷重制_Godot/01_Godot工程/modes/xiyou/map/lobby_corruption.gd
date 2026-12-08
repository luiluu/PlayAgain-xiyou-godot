class_name XLobbyCorruption
extends Node2D
## 方桌大厅「初步异化」叠加层（重制版新增，设计稿：私密仓库 重制设定/重制版_大厅初步异化设计稿_v0.1.md，Kyo 11-11 批）。
## 时空漩涡二阶起大厅进入「侵染」：只在漩涡周围 6 格里出现裂纹、褪色、浮砖、光尘、人物染紫、低鸣与滴水，
## 6 位 NPC 与镜子各追加一句（每存档一次），空地上 3 处可调查，进大厅偶尔飘一行小字。
##
## 只叠不改：不写 Map004 的事件表与图块，不改通行、不改原事件的指令；阶段一（或开关关掉）时整层一个节点都不建。
## 浮砖、粒子、气泡、小字都不进存档、不用战斗随机数（自己的 RandomNumberGenerator）。
## 存档里只多一个 flags 键（FLAG_KEY）：说过的话、查过的裂纹、见过的最高阶；旧档没有这个键时当作都没说过。
##
## 阶段统一从 XRift.stage() 读（漩涡二阶段车道的类，按全局类表动态取，两边谁先合进来都能编译）；
## 没有 XRift 时按 FALLBACK_STAGE。测试用 STAGE_OVERRIDE 指定。
## 回退开关 ENABLED = false（O-311）：即使阶段是 2，大厅也回到阶段一的样子（漩涡本体的二阶不受影响）。

## O-311：大厅初步异化叠加层；false 回到阶段一的大厅。
static var ENABLED := true
## O-649：大厅三阶「蚀骨」总开关（设计稿 重制设定/重制版_大厅三阶异化设计稿_v0.2.md；false 完整退回二阶）。
static var STAGE3_ENABLED := true
## 三阶子开关骨架（15 个，默认全 true；任一置 false 精确退回二阶对应表现）
static var STAGE3_GROUND := true          # 3.1 褪色 10 格、裂纹成片、浮砖 5～7 块离地
static var STAGE3_FOUR_COLORS := true     # 3.2 主厅四角四线渗色与 50 粒光尘
static var STAGE3_WALL_VEINS := true      # 3.3 塔门与墙面蚀骨纹
static var STAGE3_DECAY := true           # 3.8 大厅腐烂破败（家具朽坏、盆栽枯死、墙角地缝霉斑、灯光变暗闪烁；Kyo 11-23）
static var STAGE3_BGM_DETUNE := true      # 3.4 BGM 近距微变调
static var STAGE3_BGM_DROP := true        # 3.4 BGM 偶发安全掉拍
static var STAGE3_HUM_DEEP := true        # 3.4 低鸣外扩至 12 格
static var STAGE3_WHISPER := true         # 3.4 低鸣偶发远处低语
static var STAGE3_NPC_FX := true          # 3.5 玩家 5 格染紫、圈内 NPC 浅染/微偏/重影、气泡扩充
static var STAGE3_NPC_LINES := true       # 3.5 5 位 NPC 三阶追加句
static var STAGE3_MIRROR := true          # 3.6 A 镜子三阶升级句＋镜面剪影
static var STAGE3_STUMP := true           # 3.6 B 练功木桩错向影＋追加句
static var STAGE3_INVESTIGATIONS := true  # 3.7 A 裂纹三段＋新调查点
static var STAGE3_NAME_GLITCH := true     # 3.7 B 地图名牌偶发闪字
static var STAGE3_AMBIENT := true         # 3.7 C 三阶新小字与频次微调
## 测试用：> 0 时直接当作这个阶段
# 四阶各组可独立退回三阶；邻厅艺术与闷鸣分开门控。
static var STAGE4_ENABLED := true
static var STAGE4_ART := true
static var STAGE4_VORTEX := true
static var STAGE4_LIGHT_FX := true
static var STAGE4_BGM := true
static var STAGE4_AUDIO_ENV := true
static var STAGE4_NPC_FX := true
static var STAGE4_NPC_LINES := true
static var STAGE4_NAME_GLITCH := true
static var STAGE4_AMBIENT := true
static var STAGE4_ADJACENT := true
## V2 的实机演出入口读取；关闭时走瞬间热切。
static var STAGE4_TRANSFORM := true

static var STAGE_OVERRIDE := 0
## 没有 XRift（漩涡二阶段还没合进来）时的阶段：本次整包定 2
const FALLBACK_STAGE := 2
const MAP_ID := 4
const TS := 48
## 漩涡中心格（EV75 时空漩涡_1；二阶时左右各多一格挡路，见 VORTEX_CELLS）
const CENTER := Vector2i(14, 19)
## 漩涡二阶段车道占用的格子（漩涡与两侧挡路），本层不碰
const VORTEX_CELLS := [Vector2i(13, 19), Vector2i(14, 19), Vector2i(15, 19)]
const RADIUS := 6.0
## 存档 flags 里的键：{"said": [事件号字符串], "crack": 查过裂纹的次数, "maxStage": 见过的最高阶}
const FLAG_KEY := "_remakeLobbyCorruption"
## 漩涡紫
const PURPLE := Color(0.56, 0.36, 0.92)
## 要整只染幽紫的过场事件备注（＝XRift.MOB_NOTE；按字面写，不依赖 XRift 先合）
const MOB_TINT_NOTE := "<codex_rift_alien_mob>"
const CRACK_DARK := Color(0.09, 0.02, 0.13)
## 正式美术（Codex 11-11 原创，content/lobby/）：有图用图，没图（或测试置空）照旧程序画
static var CRACK_TEX := "res://content/lobby/crack_stage2.png"
static var CRACK_GLOW_TEX := "res://content/lobby/crack_stage2_glow.png"
static var SCALE_TEX := "res://content/lobby/canglong_scale.png"
## 三阶贴花热替换口（拆卡 4 就位后零代码替换；无图或测试置空自动走程序占位）
static var CRACK3_TEX := "res://content/lobby/crack_stage3.png"
static var CRACK3_GLOW_TEX := "res://content/lobby/crack_stage3_glow.png"
static var WALL_VEIN_TEX := "res://content/lobby/wall_vein_stage3.png"
static var WALL_VEIN_H_TEX := "res://content/lobby/wall_vein_h_stage3.png"
static var GATE_VEIN_TEX := "res://content/lobby/gate_vein_stage3.png"
## 三阶腐烂破败热替换口（Kyo 11-23；正式图并进 T419 交小o；无图自动走程序占位）
static var DECAY_FURNITURE_TEX := "res://content/lobby/decay_furniture_stage3.png"
static var DECAY_PLANT_TEX := "res://content/lobby/decay_plant_stage3.png"
static var DECAY_MOLD_TEX := "res://content/lobby/decay_mold_stage3.png"
static var DECAY_LAMP_TEX := "res://content/lobby/decay_lamp_stage3.png"
static var WHISPER_AUDIO := "res://content/lobby/rift_whisper_stage3.ogg"
const STAGE3_ART_DIR := "res://content/lobby/"
const STAGE4_ART_PREFIX := STAGE3_ART_DIR + "hall_stage4_"
const STAGE4_GROUND_PARTS := ["backdrop", "foreground", "roots", "runoff"]
const STAGE4_FEST_GROUND_PARTS := ["backdrop_fest", "foreground_fest"]
const STAGE4_VORTEX_PARTS := ["vortex_abyss", "vortex_core"]
const STAGE4_VORTEX_SIZES := [Vector2(2112, 2112), Vector2(768, 384)]
const STAGE4_VORTEX_RADIUS := 5.5
const STAGE4_INTAKE_RADIUS := 15.0
static var STAGE4_FLOAT_SUPPORT_ALPHA := 0.90
const STAGE4_BGM_PATH := STAGE4_ART_PREFIX + "bgm.ogg"
const STAGE4_BGM_FALLBACK := "MZre_Dungeon7"
const STAGE4_FLAME_PATH := STAGE3_ART_DIR + "rift_flame_stage4.ogg"
const STAGE4_MAP_SIZE := Vector2(1392, 1584)
const STAGE4_ART_STAT_MS := 1000

# 缓存失败项，避免每帧碰磁盘。路径接管不经过磁盘，也要立即识别。
class Stage4TextureGroup:
	var _next_stat := 0
	var _entries := {}

	func textures(parts: Array, sizes: Array) -> Array[Texture2D]:
		var now := Time.get_ticks_msec()
		var check_disk := now >= _next_stat
		if check_disk:
			_next_stat = now + STAGE4_ART_STAT_MS
		var result: Array[Texture2D] = []
		for i in parts.size():
			var path := STAGE4_ART_PREFIX + str(parts[i]) + ".png"
			var row: Dictionary = _entries.get(path, {})
			var cached := ResourceLoader.get_cached_ref(path)
			var cached_id := cached.get_instance_id() if cached != null else 0
			var stamp: Array = row.get("stamp", [0, 0])
			var disk_changed := false
			if check_disk:
				var found := [FileAccess.get_modified_time(path), FileAccess.get_modified_time(path + ".import")]
				disk_changed = found != stamp and not row.is_empty()
				stamp = found
			if row.is_empty() or cached_id != row.id or disk_changed:
				var texture := cached as Texture2D
				var use_disk: bool = cached == null or (disk_changed and cached_id == row.id)
				var removed: bool = disk_changed and stamp[0] == 0 and row.stamp[0] != 0
				if use_disk:
					texture = null
					if not removed and ResourceLoader.exists(path, "Texture2D"):
						texture = ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
				row = {"id": cached_id, "stamp": stamp, "texture": texture if texture != null and texture.get_size() == sizes[i] else null}
				_entries[path] = row
			result.append(row.texture)
		return result

static var _stage4_live: XLobbyCorruption
const STAGE3_RIFT_EVENT := 75

## 原事件跑完后追加的一句：事件号 → [脸图, 脸号, 名字, 文字]（名字空＝旁白）
const AFTER_LINES := {
	50: ["", 0, "讨债人", "地上那个？不归我管。它不欠账，它是来收账的。"],
	51: ["", 0, "小讨债人", "呜……那个圈圈，刚才是不是变大了……"],
	52: ["", 0, "小讨债人", "不要看它……看久了，它也看你……"],
	7: ["People12", 6, "大工匠", "先说好，地砖不是我弄裂的。我补过了，第二天又裂回原样。"],
	43: ["", 4, "动保协会成员", "最近的奇珍异兽都不肯靠近大厅中间。我也不肯。"],
	24: ["Nature", 1, "猫哥", "……\n（它没醒，耳朵却一直朝着大厅中间。）"],
	21: ["", 0, "", "……镜子里的你，好像慢了半拍。"],
}
## T420 v0.3 文字审定稿
const STAGE3_AFTER_LINES := {
	1: ["Evil1", 6, "奥尔夫尼", "这大厅本该与神魔之塔各不相干。最近进塔，你没觉得门框比从前凉？"],
	7: ["People12", 6, "大工匠", "这回真不关我的事！连墙根都裂出细纹了，刚才拿锤子敲了两下，里头全是空的。"],
	40: ["", 4, "魂灯商人", "灯火明明没风，火苗却总往墙角偏……那几个角落泛起的光，别盯着看太久。"],
	14: ["People14", 2, "阿伯特", "最近练战技，出招收势总差着半口气——好端端的，像是周遭平白断了一瞬。"],
	17: ["People5_mvt", 4, "衣橱管理员", "衣裳一件没少，可架子底下的影子，怎么数都多出一道……要换形象，麻利些吧。"],
	21: ["", 0, "", "……镜子里站着两个人。另一个就在你肩后半步。回过头，身后什么也没有。"],
	25: ["", 0, "", "……木桩上那道旧刀痕，像是自己合上了。它底下的影子斜着，一直指着大厅中间。"],
}
const STAGE4_AFTER_LINES := {
	50: ["", 0, "讨债人", "地都塌成这样了，居然还敢往这儿跑？……行，账簿没掉进底下，你的买卖照算。"],
	7: ["People12", 6, "大工匠", "我说里头是空的吧！这下全塌透了。我刚拿那些黑根把几块浮砖搭住了，凑合能走，别往下看。"],
	1: ["Evil1", 6, "奥尔夫尼", "连这间屋子自己都保不住原来的模样了……南边刚来了一位不简单的新客，门后塌成那样，倒还肯在那儿落脚。"],
	40: ["", 0, "魂灯商人", "灯芯早灭了，现在烧着的是别处的冷火……南边那扇门里头，还有一圈淡淡的蓝光。"],
	21: ["", 0, "", "……镜子里还是站着你。只是它的影子贴在镜框边上，慢了一拍，才收回去。"],
	25: ["", 0, "", "……木桩底下的枯根已经缠上来了。摸上去不再像木头，倒有点像干硬的骨头。"],
}
const STAGE4_CRACK_TEXT := "旧刀痕被一圈冷黑的焦印盖住了。缝口边浮着几粒淡淡的蓝星，先前掉下来的那东西，一点痕迹也没留下。"
const MIRROR_EVENT := 21
const MIRROR_CELL := Vector2i(9, 26)
const STUMP_EVENT := 25
const STAGE3_GHOST_EVENTS := [40, 17]
const STAGE3_NPC_RADIUS := 10.5
const STAGE3_NPC_REFRESH := 0.05
## 偶尔冒气泡的人：讨债人两个小弟、猫哥。气泡号：6 汗滴、8 省略号
const BUBBLE_EVENTS := [51, 52, 24]
const STAGE3_BUBBLE_EVENTS := [51, 52, 24, 7, 14]
const STAGE4_BUBBLE_EVENTS := [51, 52, 24, 7, 14, 40, 17]
const BUBBLE_IDS := [6, 8]
## 可调查格（踩在上面按确认键）
const CRACK_CELL := Vector2i(14, 22)
const FIXED_FLOAT := Vector2i(11, 17)
const CRACK_TEXTS := ["地砖裂了一道缝。缝里不是土，是很深的颜色。", "你把手伸过去。缝里是凉的，有风。"]
const FLOAT_TEXT := "这块地砖浮起来一指高。按下去，它又慢慢浮回来。"
const SCALE_TEXT := "一片青色的鳞，还是温的。"
const STAGE3_CRACK_TEXT := "缝口边多了一道齐整的焦痕，像是被谁一刀斩过。底下的风，比上次更冷了。"
const STAGE3_WALL_TEXT := "石墙里渗出细密的暗纹，摸上去冰凉发硬。顺着往北看，纹路一路延向高塔门那边。"
const STAGE3_FLOAT_TEXT := "这块地砖离地快有半掌高了。往缝里看，底下不再是白石，暗沉沉地泛着别的颜色。"
## 苍龙破晓落点（XRift.canglong_drop_cell 没给时）：漩涡正南两格
const FALLBACK_DROP := Vector2i(14, 21)
## 进大厅时飘的小字（两成概率、两次至少隔 10 分钟、轮着出）
const AMBIENT_LINES := ["地面轻轻震了一下。", "远处有水声。大厅里没有水。", "你的影子比你先停下。",
	"有人在数数。数得很慢。", "灯没有灭，只是暗了一点。", "背包里的东西，好像挪过位置。"]
const AMBIENT_CHANCE := 0.2
const AMBIENT_GAP_MS := 10 * 60 * 1000
const AMBIENT_SECONDS := 2.5
const STAGE3_AMBIENT_LINES := [
	"墙角的光，好像比上次亮了一点。", "刚才好像漏了一拍。", "高塔门那边，有风往里灌。",
	"有块地砖浮起来，没再落回去。", "有张熟面孔，刚才差点没认出来。"]
const STAGE3_AMBIENT_CHANCE := 0.25
const STAGE3_AMBIENT_GAP_MS := 8 * 60 * 1000
const NAME_GLITCH_LINES := ["方桌……", "方桌？厅", "无人大厅", "空桌大厅", "方桌旧厅"]
const NAME_GLITCH_GAP_MS := 5 * 60 * 1000
const NAME_GLITCH_CHANCE := 0.25
const NAME_GLITCH_DELAY := 1.1
const NAME_GLITCH_SECONDS := 0.28
const STAGE4_NAME_GLITCH_LINES := ["方桌残厅", "无底大厅", "？桌？厅", "方桌……？", "旧厅遗骸"]
const STAGE4_AMBIENT_LINES := [
	"脚下的石板，好像悬在半空。", "漩涡边上，燃着一圈发冷的黑火。", "刚才有道影子，轮廓不太像人。",
	"墙上那几幅画，里头已经空了。", "四个角落的风，冷热都不一样。", "南边那扇门后头，也塌下去了。",
]
const MAX_MOTES := 28
const HUM_FAR := 9.0
const HUM_NEAR := 2.0
const HUM_MAX := 0.3
const HUM_PITCH := 0.70
const STAGE3_HUM_FAR := 12.0
const STAGE3_HUM_MAX := 0.36
const STAGE3_HUM_PITCH := 0.66
const STAGE3_BGM_TRACK := "TCLH-60"
const DETUNE_MIN_PITCH := 0.96
const DETUNE_NEAR := 2.0
const DETUNE_FAR := 5.0
const DETUNE_SECONDS := 0.8
const DROP_WARMUP := 15.0
const DROP_INTERVAL := Vector2(35.0, 65.0)
const DROP_RAMP := 0.10
const DROP_HOLD := 0.15
const DROP_DURATION := 2.0 * DROP_RAMP + DROP_HOLD
const DROP_GAIN := 0.15
const DROP_PITCH := 0.06
const WHISPER_INTERVAL := Vector2(75.0, 110.0)
const WHISPER_RADIUS := 10.0
const WHISPER_GAIN := 0.15
const WHISPER_DURATION := 1.5
const WHISPER_FADE := 0.20

## 三阶「蚀骨」视觉常量（数值避开 4；客观坐标与既有名称除外）
const STAGE3_RADIUS := 10.0
const STAGE3_FLOAT_MAX_DIST := 9.2
const STAGE3_FLOAT_NEAR_DIST := 5.0
const FIXED_FLOAT_S3 := Vector2i(18, 16)
const STAGE3_INVEST_CELL := Vector2i(12, 9)   # 北隔墙调查点，浮砖避开
const STAGE3_CRACK_SEED := 0x53B9
const STAGE3_CRACK_BREATH := 5.0
const STAGE3_WALL_BREATH := 5.5
const STAGE3_WALL_ALPHA_MAX := 0.65
const STAGE3_CORNER_BREATH := 7.0
const STAGE3_CORNER_RADIUS := 3.0
const STAGE3_CORNER_ALPHA := 0.18
const STAGE3_CORNER_ALPHA_STATIC := 0.08
const STAGE3_MOTE_RADIUS := 9.0
const STAGE3_CENTRAL_MOTES := 36
const STAGE3_CORNER_MOTES_EACH := 3
const STAGE3_MAX_MOTES := 50
const STAGE3_BRIGHT_CAP := 2
const STAGE3_BRIGHT_MIN := 18.0
const STAGE3_BRIGHT_MAX := 28.0
## 主厅四角四线渗色（西北死亡、东北战争、西南饥荒、东南瘟疫；暂定色值见设计稿 3.2）
const STAGE3_CORNERS := [
	{"id": "death", "cell": Vector2i(5, 10), "base": Color("#DCE6F2"), "mote": Color("#5B8FC5"), "accent": Color("#5B8FC5")},
	{"id": "war", "cell": Vector2i(23, 10), "base": Color("#E85D2A"), "mote": Color("#F2B85B"), "accent": Color("#E85D2A")},
	{"id": "famine", "cell": Vector2i(5, 23), "base": Color("#C8B57C"), "mote": Color("#2A2520"), "accent": Color("#B83B3B")},
	{"id": "plague", "cell": Vector2i(23, 23), "base": Color("#6FA856"), "mote": Color("#5E3A73"), "accent": Color("#6FA856")},
]
const STAGE4_CORNER_RADIUS := 6.5
const STAGE4_CORNER_COLORS := [Color("#5EB5FF"), Color("#FF6A2A"), Color("#B89A52"), Color("#6AD44E")]
const STAGE4_CORNER_CENTERS := [Vector2(6.5, 10.5), Vector2(22.5, 10.5), Vector2(6.5, 23.5), Vector2(22.5, 23.5)]
const STAGE4_MOTE_AREAS := [Rect2(3, 5, 9, 13), Rect2(17, 5, 9, 13), Rect2(3, 18, 9, 12), Rect2(17, 18, 9, 12)]
const STAGE4_MOTE_DRIFT := [Vector2(5, 7), Vector2(0, -14), Vector2(3, 10), Vector2(0, -7)]
const STAGE4_EMBER_COLORS := [Color("#5CD4FF"), Color("#8F5CEB")]
## 墙面与高塔之门蚀骨纹位置（Map004 实测墙格；北隔墙横贴 2×1 限 y=8，东西墙竖贴 1×2 避开 y=16 通道）
const STAGE3_GATE_CELL := Vector2i(13, 3)     # 3×2 跨 (13..15, 3..4)，中空留 (14, 3..4) 门洞
const STAGE3_NORTH_WALLS := [Vector2i(10, 8), Vector2i(17, 8)]
const STAGE3_WEST_WALLS := [Vector2i(3, 12), Vector2i(3, 20)]
const STAGE3_EAST_WALLS := [Vector2i(25, 12), Vector2i(25, 20)]
## 三阶腐烂破败层（STAGE3_DECAY，Kyo 11-23）选点与参数（均按 Map004 实测坐标，不改图块与通行）
const STAGE3_DECAY_DIM_BASE := 0.11           # 全厅基础压暗（原雪亮大理石沉下来）
const STAGE3_DECAY_DIM_FLICKER := 0.13        # 偶发闪烁时额外压暗峰值
const STAGE3_DECAY_FLICKER_MIN := 7.0
const STAGE3_DECAY_FLICKER_MAX := 15.0
const STAGE3_DECAY_FLICKER_DUR := 0.35
## 家具朽坏（发灰发黑＋缺角裂木；fest_hide=true 在庆典清桌/奖杯占位期自动隐藏；avoid_mirror=true 避开镜面中央）
const STAGE3_DECAY_FURNITURE := [
	{"id": "center_table", "cell": Vector2i(13, 11), "size": Vector2i(3, 1), "fest_hide": true, "avoid_mirror": false},
	{"id": "center_chair", "cell": Vector2i(14, 10), "size": Vector2i(1, 1), "fest_hide": true, "avoid_mirror": false},
	{"id": "wardrobe", "cell": Vector2i(8, 26), "size": Vector2i(1, 2), "fest_hide": false, "avoid_mirror": false},
	{"id": "vanity", "cell": Vector2i(9, 26), "size": Vector2i(1, 2), "fest_hide": false, "avoid_mirror": true},
	{"id": "north_table_w", "cell": Vector2i(10, 9), "size": Vector2i(1, 1), "fest_hide": false, "avoid_mirror": false},
	{"id": "north_table_e", "cell": Vector2i(18, 9), "size": Vector2i(1, 1), "fest_hide": false, "monument_hide": true, "avoid_mirror": false},
	{"id": "south_rail_e", "cell": Vector2i(18, 26), "size": Vector2i(3, 1), "fest_hide": false, "avoid_mirror": false},
	{"id": "north_rail_w", "cell": Vector2i(6, 7), "size": Vector2i(5, 1), "fest_hide": false, "avoid_mirror": false},
	{"id": "north_rail_e", "cell": Vector2i(18, 7), "size": Vector2i(5, 1), "fest_hide": false, "avoid_mirror": false},
]
## 枯死盆栽（墙脚装饰位，均实测无事件、不压栏杆柱、不改通行）
const STAGE3_DECAY_PLANTS := [
	Vector2i(5, 9), Vector2i(23, 9),
	Vector2i(3, 14), Vector2i(25, 14),
	Vector2i(7, 8), Vector2i(21, 8),
]
## 墙角与地缝霉斑（贴墙根与瓷砖缝）
const STAGE3_DECAY_MOLDS := [
	Vector2i(4, 10), Vector2i(24, 10), Vector2i(4, 23), Vector2i(24, 23),
	Vector2i(4, 14), Vector2i(4, 20), Vector2i(24, 14), Vector2i(24, 20),
	Vector2i(7, 9), Vector2i(21, 9),
	Vector2i(8, 25), Vector2i(10, 27), Vector2i(17, 25), Vector2i(20, 27),
	Vector2i(11, 15), Vector2i(17, 21),
]
## 真实灯具（变暗昏黄＋偶发闪烁；中央红桌双烛台在庆典清桌时自动隐藏）
const STAGE3_DECAY_LAMPS := [
	{"id": "table_candle_w", "cell": Vector2i(13, 11), "fest_hide": true},
	{"id": "table_candle_e", "cell": Vector2i(15, 11), "fest_hide": true},
	{"id": "north_candle_w", "cell": Vector2i(10, 8), "fest_hide": false},
	{"id": "north_candle_e", "cell": Vector2i(18, 8), "fest_hide": false, "monument_hide": true},
	{"id": "floor_lamp_se", "cell": Vector2i(17, 26), "fest_hide": false},
]

static var _rift_script: Variant = false   # false 未查；null 没有 XRift；否则脚本
static var _ambient_last_ms := -AMBIENT_GAP_MS
static var _ambient_index := 0
static var _name_glitch_last_ms := -NAME_GLITCH_GAP_MS
static var _name_glitch_index := 0
## 天启篇会话内去重（T415：不写存档 _remakeLobbyCorruption／maxStage，也不改 flags.tianqi；按 XState 实例 ID 隔离）
static var _tq_said_session := {}
static var _tq_crack_session := {}

var host: XMapScene
var rng := RandomNumberGenerator.new()
var floats: Array[Vector2i] = []
var _float_lift := {}        # 格 → 当前抬起像素
var _t := 0.0
var _s3 := false             # 建层时是否处于三阶激活态（非天启篇、总闸开、stage >= 3）
var _s4_applied := false
var _s4_art_ready := false
var _s4_vortex_ready := false
var _s4_ground: Array[Texture2D] = []
var _s4_reveal := 1.0
var _art_under: Node2D
var _art_abyss: Sprite2D
var _art_core: Sprite2D
var _art_veil: ColorRect
var _s4_old_vortex: Sprite2D
var _s4_floor_images: Array[Image] = []
var _stage4_ground_cache := Stage4TextureGroup.new()
var _stage4_vortex_cache := Stage4TextureGroup.new()
var _art_void: Node2D
var _art_vortex_s3: Texture2D
var _s4_lighting := false
var _s4_lamp_layer: Node2D
var _s4_motes := false
var _s4_flame: AudioStreamPlayer2D
var _next_flame := 0.0
var _flame_left := 0.0
var _next_shape_ghost := 0.0
var _shape_ghost: Sprite2D
var _ambient_is_stage4 := false
var _cracks: Array = []      # [PackedVector2Array]
var _crack_base: Node2D
var _crack_glow: Node2D
var _cracks3: Array = []     # 三阶次生裂纹主缝 [PackedVector2Array]
var _cracks3_sub: Array = [] # 三阶次生裂纹支网 [PackedVector2Array]
var _crack3_base: Node2D
var _crack3_glow: Node2D
var _crack3_is_tex := false
var _desat: Sprite2D
var _corners_node: Node2D
var _corner_sprites: Array[Sprite2D] = []
var _wall_veins_node: Node2D
var _gate_vein_node: Node2D
var _wall_vein_items: Array[Node2D] = []
var _wall_veins_is_tex := false
var _gate_vein_is_tex := false
var _decay_molds_node: Node2D
var _decay_mold_items: Array[Node2D] = []
var _decay_furniture_node: Node2D
var _decay_furniture_items: Array = []   # [{node: Node2D, fest_hide: bool}]
var _decay_plants_node: Node2D
var _decay_plant_items: Array[Node2D] = []
var _decay_light_node: Node2D
var _decay_dim_node: Node2D
var _decay_lamp_items: Array = []        # [{node: Node2D, fest_hide: bool, phase: float}]
var _decay_dim_alpha := 0.0
var _decay_next_flicker := 0.0
var _decay_flicker_left := 0.0
var _decay_last_fest := -1               # -1 未初始化，0/1 缓存上帧庆典态，避免每帧反复刷可见性
var _decay_tex_used := {"furniture": false, "plant": false, "mold": false, "lamp": false}
var _art_backdrop: Sprite2D
var _art_foreground: Sprite2D
var _art_runoff: Sprite2D
var _art_roots: Sprite2D
var _art_vortex: Sprite2D
var _art_backdrops: Array[Texture2D] = []
var _art_foregrounds: Array[Texture2D] = []
var _art_variant := -1
var _art_upper: MVTilemap
var _art_upper_hidden := false
var _art_vortex_event: MVEvent
var _art_vortex_hidden := false
var _art_vortex_material: Material
static var _art_vortex_mask: ShaderMaterial
var _floats_node: Node2D
var _motes_node: Node2D
var _motes: Array = []       # {p: Vector2, v: Vector2, a: float, r: float, bright: bool, life: float, corner: int, col: Color}
var _next_bright := 0.0
var _scale_node: Node2D
var _scale_cell := Vector2i(-1, -1)
var _scale_tex: Texture2D
var _hum: AudioStreamPlayer
var _drip: AudioStreamPlayer2D
var _thud: AudioStreamPlayer
var _next_drip := 0.0
var _next_bubble := 0.0
var _ambient: Label
var _ambient_is_stage3 := false
var _atmosphere_rng := RandomNumberGenerator.new()
var _detune_pitch := 1.0
var _bgm_drop_in := 0.0
var _bgm_drop_elapsed := -1.0
var _bgm_base_db := 0.0
var _whisper: AudioStreamPlayer2D
var _whisper_in := 0.0
var _whisper_elapsed := 0.0
var name_glitch_text := ""
var _name_glitch_plate: CanvasItem
var _tinted: Array = []
var _s3_npc_fx := false
var _s3_npc_lines := false
var _s3_mirror := false
var _s3_stump := false
var _s3_investigations := false
# 换图时角色可能先于大厅叠加层释放，按实例编号追踪渲染状态。
var _npc_fx: Dictionary[int, int] = {}  # 事件实例编号 → 影斑实例编号
var _npc_y_offsets: Dictionary[int, Vector2] = {}  # 原生 Y、叠加后的 Y
var _shadow_texture: GradientTexture2D
var _stump_shadow: Sprite2D
var _crack_scorch: Node2D
var _next_npc_refresh := 0.0
var _next_wall_tremor := 0.0
var _wall_tremor_until := 0.0
var _dialogue_ghost: Sprite2D
var _ghost_speaker_id := 0
var _ghost_started := 0.0
var _mirror_ghost: Sprite2D
var _mirror_pending := false


## 当前阶段（1 或 2…）：开关关掉时当作 1
static func stage() -> int:
	if STAGE_OVERRIDE > 0:
		return STAGE_OVERRIDE
	var scr = _rift()
	if scr != null:
		return int(scr.call("stage"))
	return FALLBACK_STAGE


## 大厅要不要叠这一层
static func active() -> bool:
	return ENABLED and stage() >= 2


## 大厅三阶「蚀骨」要不要激活（显式排除天启篇存档；不传参读 XState.current，传 null 返回 false）
static func stage3_active(s: Variant = false) -> bool:
	var st: Variant = XState.current if s is bool else s
	return ENABLED and STAGE3_ENABLED and stage() >= 3 and st is XState and not XTianqi.active(st)


static func stage4_active(s: Variant = false) -> bool:
	var st: Variant = XState.current if s is bool else s
	return ENABLED and STAGE3_ENABLED and STAGE4_ENABLED and st is XState \
		and not XTianqi.active(st) and XRift.stage() >= 4 and (STAGE_OVERRIDE <= 0 or STAGE_OVERRIDE >= 4)


## Group A：常态四件必填，庆典两件各自回退到常态。保留演出接口的六槽顺序。
static func stage4_ground_textures() -> Array[Texture2D]:
	if not STAGE4_ART:
		return []
	var live := _stage4_lobby()
	var cache := live._stage4_ground_cache if live != null else Stage4TextureGroup.new()
	var parts := STAGE4_GROUND_PARTS + STAGE4_FEST_GROUND_PARTS
	var sizes := []
	sizes.resize(parts.size())
	sizes.fill(STAGE4_MAP_SIZE)
	var textures := cache.textures(parts, sizes)
	var backdrop := textures[0]
	var foreground := textures[1]
	var roots := textures[2]
	var runoff := textures[3]
	if backdrop == null or foreground == null or roots == null or runoff == null:
		return []
	return [backdrop, textures[4] if textures[4] != null else backdrop,
		foreground, textures[5] if textures[5] != null else foreground, roots, runoff]


## 只在主厅实例内持有纹理缓存。离厅释放，地图数据预检也不留下常驻副本。
static func _stage4_lobby() -> XLobbyCorruption:
	if is_instance_valid(_stage4_live) and not _stage4_live.is_queued_for_deletion() \
			and is_instance_valid(_stage4_live.host) and _stage4_live.host.map_id == MAP_ID \
			and _stage4_live.host.lobby_fx == _stage4_live:
		return _stage4_live
	return null


## 现有调查接口只看是否有贴图。主厅已建图时读取同一帧提交的涡组；
## 预载地图则复用 A、B 校验。输入事件先于 _process 时也不会读到下一帧的调查句。
static func stage4_vortex_texture(s: XState) -> Texture2D:
	if not stage4_active(s):
		return null
	var live := _stage4_lobby()
	if s == XState.current and live != null:
		return live._art_abyss.texture if live._s4_vortex_ready else null
	var pair := _stage4_vortex_textures(stage4_ground_textures())
	return pair[0] if not pair.is_empty() else null


static func _stage4_vortex_textures(ground: Array[Texture2D]) -> Array[Texture2D]:
	if not STAGE4_VORTEX or ground.is_empty():
		return []
	var live := _stage4_lobby()
	var cache := live._stage4_vortex_cache if live != null else Stage4TextureGroup.new()
	var textures := cache.textures(STAGE4_VORTEX_PARTS, STAGE4_VORTEX_SIZES)
	if textures.has(null):
		textures.clear()
	return textures


static func _load_stage4_texture(path: String, size: Vector2) -> Texture2D:
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	var texture := load(path) as Texture2D
	return texture if texture != null and texture.get_size() == size else null


static func stage4_bgm_override(map_id: int, bgm_name: String) -> String:
	if map_id != MAP_ID or bgm_name != STAGE3_BGM_TRACK or not STAGE4_BGM \
			or not stage4_active() or XFestLobby.decor():
		return bgm_name
	return STAGE4_BGM_PATH if ResourceLoader.exists(STAGE4_BGM_PATH) else STAGE4_BGM_FALLBACK


func _stage4_on() -> bool:
	return _s4_applied and host.map_id == MAP_ID and stage4_active()


func refresh_stage4(handover_vortex := false) -> bool:
	var s := XState.current
	if not is_instance_valid(host) or not host.is_inside_tree() or host.map_id != MAP_ID or not stage4_active(s):
		return false
	if _s4_applied:
		_refresh_stage4_art(handover_vortex)
		return true
	var r := record(s)
	r["maxStage"] = maxi(int(r.get("maxStage", 1)), 4)
	_s4_applied = true
	XRift.clear_cache()
	_refresh_stage4_art(handover_vortex)
	_prepare_stage4_atmosphere()
	clear_name_glitch()
	if is_instance_valid(_ambient):
		_ambient.hide()
		_ambient.queue_free()
		_ambient = null
	XRift.sync_live_vortex_text(host.events)
	_maybe_ambient.call_deferred()
	return true


func take_old_vortex() -> Sprite2D:
	var sprite := _s4_old_vortex
	_s4_old_vortex = null
	return sprite


func stage4_layer(layer_name: String) -> CanvasItem:
	match layer_name:
		"under": return _art_under
		"void": return _art_void
		"abyss": return _art_abyss
		"core": return _art_core
		"veil": return _art_veil
		"backdrop": return _art_backdrop if _s4_art_ready else null
		"runoff": return _art_runoff if _s4_art_ready else null
		"roots": return _art_roots if _s4_art_ready else null
		"foreground": return _art_foreground if _s4_art_ready else null
		"corner_lights": return _corners_node
		"motes": return _motes_node
		"floats": return _floats_node
		"vortex_s3": return _art_vortex
	return null


func set_stage4_reveal(t: float) -> void:
	_s4_reveal = clampf(t, 0.0, 1.0)
	_update_corner_lights()
	if _motes_node != null:
		_motes_node.modulate.a = _s4_reveal if _s4_lighting else 1.0
	if _floats_node != null:
		_floats_node.queue_redraw()


func _s3_ground() -> bool:
	return _s3 and STAGE3_ENABLED and STAGE3_GROUND


func _s3_four_colors() -> bool:
	return _s3 and STAGE3_ENABLED and STAGE3_FOUR_COLORS


func _s3_wall_veins() -> bool:
	return _s3 and STAGE3_ENABLED and STAGE3_WALL_VEINS


func _s3_decay() -> bool:
	return _s3 and STAGE3_ENABLED and STAGE3_DECAY


func stage3_on() -> bool:
	return _s3 and STAGE3_ENABLED


static func _rift() -> Variant:
	if _rift_script is bool:
		_rift_script = null
		for c in ProjectSettings.get_global_class_list():
			if str(c.get("class", "")) == "XRift":
				var scr = load(str(c.path))
				if scr != null and scr.get_script_method_list().any(func(m): return m.name == "stage"):
					_rift_script = scr
				break
	return _rift_script


## 苍龙破晓被甩出的落点（青色的鳞放这里）
static func drop_cell() -> Vector2i:
	var scr = _rift()
	if scr != null and scr.get_script_method_list().any(func(m): return m.name == "canglong_drop_cell"):
		return scr.call("canglong_drop_cell")
	return FALLBACK_DROP


## 苍龙破晓过场播过没有（rift2，跨存档记在配置）
static func canglong_dropped() -> bool:
	return XConfig.whisper_seen("rift2")


## 存档里本层的记录（没有就建）
static func record(s: XState) -> Dictionary:
	if not s.flags.get(FLAG_KEY) is Dictionary:
		s.flags[FLAG_KEY] = {"said": [], "crack": 0, "maxStage": 1}
	var r: Dictionary = s.flags[FLAG_KEY]
	if not r.get("said") is Array:
		r["said"] = []
	return r


## 画面特效（设置页「画面特效」）：关掉时不放粒子、不飘小字
static func fx_on() -> bool:
	return XGraphics.fx_on()  # 「画面特效」开着且没开省电模式


func setup(map: XMapScene) -> void:
	host = map
	name = "LobbyCorruption"
	z_index = -9   # 在下层图块（-10）之上、人物（0）之下
	rng.randomize()
	var s := XState.current
	_s4_applied = stage4_active(s)
	if s and not XTianqi.active(s):
		var r := record(s)
		var stage_seen := 4 if _s4_applied else mini(stage(), 3)
		r["maxStage"] = maxi(int(r.get("maxStage", 1)), stage_seen)
	_s3 = stage3_active(s)
	if _s3:
		_atmosphere_rng.randomize()
		_bgm_drop_in = DROP_WARMUP + _atmosphere_rng.randf_range(DROP_INTERVAL.x, DROP_INTERVAL.y)
		_whisper_in = _atmosphere_rng.randf_range(WHISPER_INTERVAL.x, WHISPER_INTERVAL.y)
	# 这五个子开关随地图初始化，演出中途不重挂节点。
	_s3_npc_fx = _s3 and STAGE3_NPC_FX
	_s3_npc_lines = _s3 and STAGE3_NPC_LINES
	_s3_mirror = _s3 and STAGE3_MIRROR
	_s3_stump = _s3 and STAGE3_STUMP
	_s3_investigations = _s3 and STAGE3_INVESTIGATIONS
	_build_desat()
	if _s3:
		_stage4_live = self
		_art_vortex_event = _event_by_id(STAGE3_RIFT_EVENT)
		_art_vortex_s3 = _stage3_texture("hall_stage3_vortex.png")
	if _s4_applied:
		_s4_ground = stage4_ground_textures()
	_build_stage_art()
	_refresh_vortex_art()
	_update_stage3_art(XFestLobby.decor())
	_s4_lighting = _stage4_on() and STAGE4_LIGHT_FX
	_build_corners()
	if _s4_applied:
		XRift.sync_live_vortex_text(host.events)
	_build_decay_molds()
	_build_cracks()
	_pick_floats()
	_floats_node = _layer(_draw_floats)
	_scale_node = _layer(_draw_scale)
	_scale_node.hide()
	if SCALE_TEX != "" and ResourceLoader.exists(SCALE_TEX):
		_scale_tex = load(SCALE_TEX)
	_motes_node = _layer(_draw_motes)
	_update_mote_depth()
	_build_wall_veins()
	_build_decay_props()
	if _s3_stump:
		_build_stump_shadow()
	if _s3_investigations and XConfig.whisper_seen("rift3"):
		_crack_scorch = _layer(_draw_crack_scorch)
	_build_audio()
	_next_drip = rng.randf_range(60.0, 90.0)
	_next_bubble = rng.randf_range(50.0, 95.0) if _s3_npc_fx else rng.randf_range(20.0, 60.0)
	if _s3_npc_fx:
		_next_wall_tremor = rng.randf_range(5.0, 8.0)
	_next_bright = rng.randf_range(STAGE3_BRIGHT_MIN, STAGE3_BRIGHT_MAX) if _s3_four_colors() else rng.randf_range(20.0, 30.0)
	_decay_next_flicker = rng.randf_range(STAGE3_DECAY_FLICKER_MIN, STAGE3_DECAY_FLICKER_MAX)
	if _s4_applied:
		_prepare_stage4_atmosphere()
	_maybe_ambient.call_deferred()


func _prepare_stage4_atmosphere() -> void:
	_next_npc_refresh = _t
	_next_shape_ghost = _t + rng.randf_range(9.0, 16.0)
	_next_flame = rng.randf_range(38.0, 62.0)
	if STAGE4_AUDIO_ENV:
		_whisper_in = _atmosphere_rng.randf_range(55.0, 85.0)
	if STAGE4_NPC_FX:
		_next_bubble = rng.randf_range(42.0, 80.0)
	# 漫画遮挡期可暂停本节点逐帧处理，露底前这里同步提交全部视觉状态。
	var fest := XFestLobby.decor()
	_update_ground_fx(fest)
	_update_lighting(0.0, fest)
	_update_motes(0.0)
	_motes_node.queue_redraw()
	_update_tint()


func _exit_tree() -> void:
	if is_instance_valid(_s4_old_vortex):
		_s4_old_vortex.queue_free()
	if _stage4_live == self:
		_stage4_live = null
	suspend_stage3_audio()
	if _art_upper_hidden and is_instance_valid(_art_upper):
		_art_upper.show()
	if _art_vortex_hidden and is_instance_valid(_art_vortex_event):
		_art_vortex_event.material = _art_vortex_material
	for instance_id in _npc_fx.keys():
		_clear_npc_fx(instance_id)
	if is_instance_valid(_stump_shadow) and not _stump_shadow.is_queued_for_deletion():
		_stump_shadow.hide()
		_stump_shadow.queue_free()
	for c in _tinted:
		if is_instance_valid(c):
			c.self_modulate = Color.WHITE
	_tinted.clear()
	if is_instance_valid(_ambient):
		_ambient.queue_free()


static func cell_px(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * TS, (c.y + 0.5) * TS)


func _layer(cb: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(cb)
	add_child(n)
	return n


func _stage3_texture(file: String) -> Texture2D:
	var path := STAGE3_ART_DIR + file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _art_sprite(label: String, tex: Texture2D, z: int) -> Sprite2D:
	if tex == null:
		return null
	var sprite := Sprite2D.new()
	sprite.name = label
	sprite.texture = tex
	sprite.centered = false
	sprite.z_as_relative = false
	sprite.z_index = z
	add_child(sprite)
	return sprite


## 图层只管画面。通行和事件继续由原 Map004 驱动。
func _build_stage_art() -> void:
	_s4_art_ready = not _s4_ground.is_empty()
	if _s4_art_ready:
		_build_stage4_ground()
	else:
		_build_stage3_ground()


func _refresh_stage4_art(handover_vortex := false) -> void:
	var ground: Array[Texture2D] = []
	if _stage4_on():
		ground = stage4_ground_textures()
	var ground_changed := _s4_ground != ground
	if ground_changed:
		_s4_ground = ground
		_rebuild_stage_art()
		_update_ground_fx(XFestLobby.decor())
	_refresh_vortex_art(handover_vortex)
	_update_stage3_art(XFestLobby.decor())


func _rebuild_stage_art() -> void:
	for node in [_art_backdrop, _art_foreground, _art_runoff, _art_roots, _art_under]:
		_remove_art(node)
	if _art_upper_hidden and is_instance_valid(_art_upper):
		_art_upper.show()
	_art_upper_hidden = false
	_desat.show()
	_art_backdrop = null
	_art_foreground = null
	_art_runoff = null
	_art_roots = null
	_art_under = null
	_art_void = null
	_art_abyss = null
	_art_variant = -1
	_art_backdrops.clear()
	_art_foregrounds.clear()
	_s4_floor_images.clear()
	_build_stage_art()
	var ground_order := _desat.get_index() + 1
	for node in [_art_under, _art_backdrop, _art_foreground, _art_runoff, _art_roots]:
		if node != null:
			move_child(node, ground_order)
			ground_order += 1
	_pick_floats()
	_floats_node.queue_redraw()


func _build_stage4_ground() -> void:
	var textures := _s4_ground
	_art_backdrops.assign([textures[0], textures[1]])
	_art_foregrounds.assign([textures[2], textures[3]])
	for backdrop in _art_backdrops:
		if not _s4_floor_images.is_empty() and backdrop == _art_backdrops[0]:
			continue
		var image := backdrop.get_image()
		if image != null and image.is_compressed() and image.decompress() != OK:
			image = null
		_s4_floor_images.append(image)
	_art_upper = host.upper
	_art_under = Node2D.new()
	_art_under.name = "Stage4Under"
	add_child(_art_under)
	_art_void = _art_sprite("Stage4Void", _load_stage4_texture(STAGE4_ART_PREFIX + "void_bg.png", STAGE4_MAP_SIZE), -10)
	if _art_void == null:
		_art_void = _layer(_draw_stage4_void)
		_art_void.name = "Stage4VoidFallback"
		_art_void.z_as_relative = false
		_art_void.z_index = -10
	_art_void.reparent(_art_under, false)
	_art_backdrop = _art_sprite("Stage4Backdrop", textures[0], -9)
	_art_foreground = _art_sprite("Stage4Foreground", textures[2], 10)
	_art_runoff = _art_sprite("Stage4Runoff", textures[5], -9)
	_art_roots = _art_sprite("Stage4Roots", textures[4], -9)


func _draw_stage4_void() -> void:
	_art_void.draw_rect(Rect2(Vector2.ZERO, STAGE4_MAP_SIZE), Color("#100C1C"))
	for i in STAGE4_CORNER_CENTERS.size():
		var ink: Color = STAGE4_CORNER_COLORS[i]
		var point: Vector2 = STAGE4_CORNER_CENTERS[i] * TS
		for ring in range(5, 0, -1):
			_art_void.draw_circle(point, ring * 46.0, Color(ink, 0.008))
	var stars := RandomNumberGenerator.new()
	stars.seed = 0x729
	for i in 160:
		var point := Vector2(stars.randf() * STAGE4_MAP_SIZE.x, stars.randf() * STAGE4_MAP_SIZE.y)
		_art_void.draw_circle(point, stars.randf_range(0.7, 1.8), Color(0.60, 0.53, 0.78, stars.randf_range(0.15, 0.45)))


func _build_stage3_ground() -> void:
	if _s3_decay():
		var ground := _stage3_texture("hall_stage3_backdrop.png")
		var front := _stage3_texture("hall_stage3_foreground.png")
		var fest_ground := _stage3_texture("hall_stage3_backdrop_fest.png")
		var fest_front := _stage3_texture("hall_stage3_foreground_fest.png")
		if ground != null and front != null and fest_ground != null and fest_front != null:
			_art_upper = host.upper
			_art_backdrops.assign([ground, fest_ground])
			_art_foregrounds.assign([front, fest_front])
			_art_backdrop = _art_sprite("Stage3Backdrop", ground, -9)
			_art_foreground = _art_sprite("Stage3Foreground", front, 10)
	if _s3_four_colors():
		_art_runoff = _art_sprite("Stage3Runoff", _stage3_texture("hall_stage3_runoff.png"), -9)
		_art_roots = _art_sprite("Stage3Roots", _stage3_texture("hall_stage3_roots.png"), -9)


func _remove_art(node: Node) -> void:
	if is_instance_valid(node):
		node.get_parent().remove_child(node)
		node.queue_free()


func _refresh_vortex_art(handover_vortex := false) -> void:
	if not is_instance_valid(_art_vortex_event):
		return
	var pair := _stage4_vortex_textures(_s4_ground)
	var was_ready := _s4_vortex_ready
	_s4_vortex_ready = not pair.is_empty()
	if _s4_vortex_ready:
		if _art_abyss == null:
			_art_abyss = _new_stage4_vortex("Stage4VortexAbyss", pair[0], -10)
			_art_abyss.reparent(_art_under, false)
		if _art_core == null:
			_art_core = _new_stage4_vortex("Stage4VortexCore", pair[1], -7)
			_build_stage4_veil()
		if _art_abyss.texture != pair[0]:
			_art_abyss.texture = pair[0]
		if _art_core.texture != pair[1]:
			_art_core.texture = pair[1]
		if _art_vortex != null:
			if handover_vortex:
				if is_instance_valid(_s4_old_vortex):
					_s4_old_vortex.queue_free()
				_s4_old_vortex = _art_vortex
				remove_child(_art_vortex)
			else:
				_remove_art(_art_vortex)
			_art_vortex = null
	else:
		for node in [_art_abyss, _art_core, _art_veil]:
			_remove_art(node)
		_art_abyss = null
		_art_core = null
		_art_veil = null
		if _art_vortex == null and _art_vortex_s3 != null:
			_art_vortex = _art_sprite("Stage3Vortex", _art_vortex_s3, -7)
			_art_vortex.centered = true
			_art_vortex.hframes = 8
			_art_vortex.vframes = 4
			_art_vortex.position = Vector2(CENTER * TS) + Vector2(TS * 0.5, 8.0)
	if was_ready != _s4_vortex_ready:
		XRift.sync_live_vortex_text(host.events)


func _new_stage4_vortex(label: String, texture: Texture2D, depth: int) -> Sprite2D:
	var sprite := _art_sprite(label, texture, depth)
	sprite.centered = true
	sprite.position = cell_px(CENTER)
	sprite.hframes = 4
	sprite.vframes = 4
	return sprite


func _build_stage4_veil() -> void:
	var veil := ColorRect.new()
	veil.name = "Stage4VortexVeil"
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.z_as_relative = false
	veil.z_index = -6
	var radius := STAGE4_VORTEX_RADIUS * TS
	veil.position = cell_px(CENTER) - Vector2.ONE * radius
	veil.size = Vector2.ONE * radius * 2.0
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float angle_offset;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 528.0;
	float r = length(p) / 264.0;
	float theta = atan(p.y, p.x + 0.0001);
	float arms = pow(max(0.0, cos(3.0 * (theta - r * 4.5 - angle_offset))), 6.0);
	float alpha = 0.30 * arms * smoothstep(0.10, 0.28, r) * (1.0 - smoothstep(0.78, 1.0, r));
	vec2 pit = abs(p - vec2(0.0, 144.0));
	if (max(pit.x, pit.y) <= 12.0) {
		alpha *= 0.5;
	}
	COLOR = vec4(vec3(0.36, 0.67, 1.0), alpha * COLOR.a);
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	veil.material = material
	_art_veil = veil
	add_child(veil)


func _update_stage3_art(fest: bool) -> void:
	if _art_backdrop != null:
		var decay := _s4_art_ready or _s3_decay()
		var variant := int(fest)
		if _art_variant != variant:
			_art_variant = variant
			_art_backdrop.texture = _art_backdrops[variant]
			_art_foreground.texture = _art_foregrounds[variant]
		_art_backdrop.visible = decay
		_art_foreground.visible = decay
		_desat.visible = not decay
		if is_instance_valid(_art_upper):
			_art_upper.visible = not decay
			_art_upper_hidden = decay
	if _art_void != null:
		var glow := 0.96 + 0.04 * sin(_t * TAU / 9.0) if fx_on() else 1.0
		_art_void.modulate = Color(glow, glow, glow)
	var colors := _s4_art_ready or _s3_four_colors()
	if _art_runoff != null:
		_art_runoff.visible = colors
	if _art_roots != null:
		_art_roots.visible = colors
	_update_vortex_visual()


func _update_vortex_visual() -> void:
	var has_event := is_instance_valid(_art_vortex_event)
	var show_rift := stage3_on() and has_event and not _art_vortex_event.erased \
		and _art_vortex_event.visible and _art_vortex_event.opacity > 0 and _has_walk_sprite(_art_vortex_event)
	var opacity := _art_vortex_event.opacity / 255.0 if show_rift else 0.0
	var animated := fx_on()
	if _art_vortex != null:
		_art_vortex.visible = show_rift
		_art_vortex.frame = int(_t * 12.0) % 32 if animated else 8
		_art_vortex.modulate.a = opacity
	if _s4_vortex_ready:
		var frame := int(_t * 8.0) % 16 if animated else 8
		for sprite in [_art_abyss, _art_core]:
			sprite.visible = show_rift
			sprite.modulate.a = opacity
			sprite.frame = frame
		_art_veil.visible = show_rift
		_art_veil.self_modulate.a = opacity
		(_art_veil.material as ShaderMaterial).set_shader_parameter("angle_offset", fposmod(_t, 2.0) * TAU / 6.0 if animated else PI / 3.0)
	var mask := show_rift and (_art_vortex != null or _s4_vortex_ready)
	if has_event and mask != _art_vortex_hidden:
		if mask:
			_art_vortex_material = _art_vortex_event.material
			if _art_vortex_mask == null:
				var shader := Shader.new()
				shader.code = "shader_type canvas_item; void fragment() { COLOR.a = 0.0; }"
				_art_vortex_mask = ShaderMaterial.new()
				_art_vortex_mask.shader = shader
			_art_vortex_event.material = _art_vortex_mask
		else:
			_art_vortex_event.material = _art_vortex_material
		_art_vortex_hidden = mask


func _build_desat() -> void:
	var s3 := _s3_ground()
	var rad := STAGE3_RADIUS if s3 else RADIUS
	var g := Gradient.new()
	if s3:
		g.set_color(0, Color(0.78, 0.76, 0.83))
		g.set_color(1, Color.WHITE)
		g.add_point(0.5, Color(0.89, 0.88, 0.92))
	else:
		g.set_color(0, Color(0.88, 0.87, 0.9))
		g.set_color(1, Color.WHITE)
		g.add_point(0.5, Color(0.94, 0.935, 0.95))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = int(rad * 2 * TS)
	tex.height = int(rad * 2 * TS)
	_desat = Sprite2D.new()
	_desat.texture = tex
	_desat.position = cell_px(CENTER)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_desat.material = m
	add_child(_desat)


## 主厅四角四线贴地渗色（仅三阶且 STAGE3_FOUR_COLORS 开着时构建；最大不透明度 0.18，7.0 秒错相呼吸）
func _build_corners() -> void:
	_corner_sprites.clear()
	if not (_s4_lighting or _s3_four_colors()):
		return
	_corners_node = Node2D.new()
	_corners_node.name = "Stage4Corners" if _s4_lighting else "Stage3Corners"
	add_child(_corners_node)
	var radius := STAGE4_CORNER_RADIUS if _s4_lighting else STAGE3_CORNER_RADIUS
	var sz := int(radius * 2 * TS)
	for i in STAGE3_CORNERS.size():
		var cfg: Dictionary = STAGE3_CORNERS[i]
		var base: Color = cfg.base
		var mote: Color = cfg.mote
		if _s4_lighting:
			base = STAGE4_CORNER_COLORS[i]
			mote = base
		var core := base.lerp(mote, 0.45)
		var g := Gradient.new()
		g.set_color(0, Color(core.r, core.g, core.b, 1.0))
		g.set_color(1, Color(mote.r, mote.g, mote.b, 0.0))
		g.add_point(0.5, Color(mote.r, mote.g, mote.b, 0.55))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = sz
		tex.height = sz
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.position = STAGE4_CORNER_CENTERS[i] * TS if _s4_lighting else cell_px(cfg.cell)
		sp.modulate.a = STAGE3_CORNER_ALPHA_STATIC if not fx_on() else STAGE3_CORNER_ALPHA * 0.8
		sp.visible = _s4_lighting or _art_runoff == null or _s4_art_ready
		_corners_node.add_child(sp)
		_corner_sprites.append(sp)


func _update_lighting(dt: float, fest: bool) -> void:
	var stage4_light := _stage4_on() and STAGE4_LIGHT_FX
	if _s4_lighting != stage4_light:
		_s4_lighting = stage4_light
		if _corners_node != null:
			_remove_art(_corners_node)
			_corners_node = null
		_build_corners()
	_update_corner_lights()

	_update_decay(dt, fest)
	if stage4_light and _s4_lamp_layer == null:
		_build_stage4_lamps()
	if _s4_lamp_layer == null:
		return
	_s4_lamp_layer.visible = stage4_light
	if not stage4_light:
		return
	var monument := XHonghuangMonument.monument_active(XState.current)
	for i in STAGE3_DECAY_LAMPS.size():
		var lamp := _s4_lamp_layer.get_child(i + 1) as Sprite2D
		var cfg: Dictionary = STAGE3_DECAY_LAMPS[i]
		lamp.visible = not (fest and cfg.fest_hide) and not (monument and cfg.get("monument_hide", false))
		var wave := absf(sin(_decay_flicker_left * TAU / STAGE3_DECAY_FLICKER_DUR))
		lamp.modulate.a = 0.58 + 0.24 * wave if fx_on() else 0.58


func _update_corner_lights() -> void:
	if _corners_node != null:
		_corners_node.visible = _s4_lighting or _s3_four_colors()
		var base := 0.12 if _s4_lighting else STAGE3_CORNER_ALPHA_STATIC
		var peak := 0.24 if _s4_lighting else STAGE3_CORNER_ALPHA
		var period := 6.5 if _s4_lighting else STAGE3_CORNER_BREATH
		var fx := fx_on()
		for i in _corner_sprites.size():
			_corner_sprites[i].visible = _s4_lighting or _art_runoff == null or _s4_art_ready
			var breath := 0.5 + 0.5 * sin(_t * TAU / period + i * TAU / 4.0)
			var floor_alpha := base if _s4_lighting else 0.10
			_corner_sprites[i].modulate.a = (lerpf(floor_alpha, peak, breath) if fx else base) * (_s4_reveal if _s4_lighting else 1.0)


func _build_stage4_lamps() -> void:
	_s4_lamp_layer = Node2D.new()
	_s4_lamp_layer.name = "Stage4Lights"
	_s4_lamp_layer.z_as_relative = false
	_s4_lamp_layer.z_index = 15
	add_child(_s4_lamp_layer)
	var dim := Node2D.new()
	dim.draw.connect(func(): dim.draw_rect(Rect2(Vector2.ZERO, STAGE4_MAP_SIZE), Color(0.05, 0.02, 0.13, 0.13)))
	_s4_lamp_layer.add_child(dim)
	var halo := _make_lamp_dim_tex(Color(0.36, 0.72, 0.97, 0.45), Color(0.33, 0.14, 0.62, 0.36))
	for cfg in STAGE3_DECAY_LAMPS:
		var lamp := Sprite2D.new()
		lamp.texture = halo
		lamp.position = cell_px(cfg.cell)
		_s4_lamp_layer.add_child(lamp)


## 裂纹：固定种子，从漩涡边缘向外辐射，最长 3 格；正南那条固定通到可调查的裂缝格；三阶先在底下叠 11×11 次生网
func _build_cracks() -> void:
	if _s3_ground():
		_build_stage3_cracks()
	# 正式贴花：336×336（7×7 格），图心对准漩涡中心；微光层单独一张，跟程序画法一样 6 秒呼吸（三阶加快到 5 秒）
	if CRACK_TEX != "" and ResourceLoader.exists(CRACK_TEX):
		_crack_glow = Node2D.new()
		if CRACK_GLOW_TEX != "" and ResourceLoader.exists(CRACK_GLOW_TEX):
			var g := Sprite2D.new()
			g.texture = load(CRACK_GLOW_TEX)
			g.position = cell_px(CENTER)
			_crack_glow.add_child(g)
		add_child(_crack_glow)
		_crack_base = Node2D.new()
		var b := Sprite2D.new()
		b.texture = load(CRACK_TEX)
		b.position = cell_px(CENTER)
		_crack_base.add_child(b)
		add_child(_crack_base)
		return
	var r := RandomNumberGenerator.new()
	r.seed = 0x51A7
	var c := cell_px(CENTER)
	var n := 11
	for i in n:
		var ang := TAU * i / n + r.randf_range(-0.2, 0.2)
		var length := r.randf_range(1.2, 2.6) * TS
		var line := _crack_line(r, c, ang, 1.15 * TS, length)
		_cracks.append(line)
		# 一半的裂纹中途分一小叉
		if r.randf() < 0.5 and line.size() > 4:
			var at := line[line.size() / 2]
			_cracks.append(_crack_line(r, at, ang + r.randf_range(0.5, 0.9) * (1 if r.randf() < 0.5 else -1), 0.0, r.randf_range(0.3, 0.6) * TS))
	# 最长的一道：正南到 (14,22)
	_cracks.append(_crack_line(r, c, PI / 2, 1.1 * TS, (CRACK_CELL.y - CENTER.y) * TS - 0.6 * TS))
	_crack_glow = _layer(_draw_cracks.bind(true))
	_crack_base = _layer(_draw_cracks.bind(false))


## 三阶 11×11 格（528×528，最远 5.5 格）网状次生裂纹：有正式图用图，没图按固定种子 0x53B9 程序续画
func _build_stage3_cracks() -> void:
	_cracks3.clear()
	_cracks3_sub.clear()
	_crack3_is_tex = false
	if CRACK3_TEX != "" and ResourceLoader.exists(CRACK3_TEX):
		_crack3_glow = Node2D.new()
		if CRACK3_GLOW_TEX != "" and ResourceLoader.exists(CRACK3_GLOW_TEX):
			var g := Sprite2D.new()
			g.texture = load(CRACK3_GLOW_TEX)
			g.position = cell_px(CENTER)
			_crack3_glow.add_child(g)
		add_child(_crack3_glow)
		_crack3_base = Node2D.new()
		var b := Sprite2D.new()
		b.texture = load(CRACK3_TEX)
		b.position = cell_px(CENTER)
		_crack3_base.add_child(b)
		add_child(_crack3_base)
		_crack3_is_tex = true
		return
	var r := RandomNumberGenerator.new()
	r.seed = STAGE3_CRACK_SEED
	var c := cell_px(CENTER)
	var max_r := 5.35 * TS   # 严守 11×11 格（528×528，半宽 5.5 格）边界
	var spokes := 15
	var mids: Array[Vector2] = []
	for i in spokes:
		var ang := TAU * i / spokes + r.randf_range(-0.16, 0.16)
		var start := r.randf_range(1.75, 2.35) * TS
		var length := minf(r.randf_range(1.8, 3.0) * TS, max_r - start)
		var main_line := _crack_line_clamped(r, c, ang, start, length, c, max_r)
		_cracks3.append(main_line)
		if main_line.size() > 3:
			var mid_idx := mini(main_line.size() - 2, maxi(2, int(main_line.size() * 0.55)))
			var mid_pt: Vector2 = main_line[mid_idx]
			mids.append(mid_pt)
			# 主次生裂纹生出 1～2 条交错斜支
			var branches := 2 if r.randf() < 0.65 else 1
			for bi in branches:
				var sign := 1.0 if (bi % 2 == 0) else -1.0
				var b_ang := ang + sign * r.randf_range(0.55, 1.05)
				var b_pt: Vector2 = main_line[mini(main_line.size() - 2, maxi(1, mid_idx + (bi * 2 - 1)))]
				_cracks3_sub.append(_crack_line_clamped(r, b_pt, b_ang, 0.0, r.randf_range(0.7, 1.35) * TS, c, max_r))
	# 相邻次生主缝之间连几道交错桥接细纹，形成成片裂网
	for i in mids.size():
		if i % 2 == 0 and mids.size() > 2:
			var a: Vector2 = mids[i]
			var b: Vector2 = mids[(i + 1) % mids.size()]
			if a.distance_to(b) < 2.9 * TS:
				_cracks3_sub.append(_bridge_line(r, a, b))
	# 正南裂纹 (14,22) 附近顺延两道斜向细支，衔接二阶最长主缝
	var south_tip := cell_px(CRACK_CELL) - Vector2(0, 0.2 * TS)
	_cracks3.append(_crack_line_clamped(r, south_tip, PI / 2 + 0.55, 0.0, 1.15 * TS, c, max_r))
	_cracks3.append(_crack_line_clamped(r, south_tip, PI / 2 - 0.52, 0.0, 1.05 * TS, c, max_r))
	_crack3_glow = _layer(_draw_cracks3.bind(true))
	_crack3_base = _layer(_draw_cracks3.bind(false))


func _crack_line(r: RandomNumberGenerator, c: Vector2, ang: float, start: float, length: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var d := start
	var a := ang
	pts.append(c + Vector2.from_angle(a) * d)
	while d < start + length:
		d += r.randf_range(6.0, 11.0)
		a = ang + r.randf_range(-0.09, 0.09)
		pts.append(c + Vector2.from_angle(a) * minf(d, start + length) + Vector2(r.randf_range(-1.2, 1.2), r.randf_range(-1.2, 1.2)))
	return pts


func _crack_line_clamped(r: RandomNumberGenerator, origin: Vector2, ang: float, start: float, length: float, center: Vector2, max_r: float) -> PackedVector2Array:
	var raw := _crack_line(r, origin, ang, start, length)
	var out := PackedVector2Array()
	for pt in raw:
		var rel := pt - center
		if rel.length() > max_r:
			pt = center + rel.normalized() * max_r
		out.append(pt)
	return out


func _bridge_line(r: RandomNumberGenerator, a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var segs := 5
	var dir := (b - a).normalized()
	var perp := Vector2(-dir.y, dir.x)
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var jitter := 0.0 if (i == 0 or i == segs) else r.randf_range(-5.5, 5.5)
		pts.append(a.lerp(b, t) + perp * jitter)
	return pts


func _draw_cracks(glow: bool) -> void:
	var n := _crack_glow if glow else _crack_base
	for pts in _cracks:
		if glow:
			n.draw_polyline(pts, Color(PURPLE, 0.3), 3.5, true)
		else:
			n.draw_polyline(pts, Color(CRACK_DARK, 0.85), 1.5, true)


func _draw_cracks3(glow: bool) -> void:
	var n := _crack3_glow if glow else _crack3_base
	for pts in _cracks3:
		if glow:
			n.draw_polyline(pts, Color(PURPLE, 0.36), 5.0, true)
		else:
			n.draw_polyline(pts, Color(CRACK_DARK, 0.9), 2.1, true)
	for pts in _cracks3_sub:
		if glow:
			n.draw_polyline(pts, Color(PURPLE, 0.22), 3.0, true)
		else:
			n.draw_polyline(pts, Color(CRACK_DARK, 0.72), 1.2, true)


# ---- 墙面与高塔之门蚀骨纹（仅三阶且 STAGE3_WALL_VEINS 开着时构建）----

func _build_wall_veins() -> void:
	_wall_vein_items.clear()
	_gate_vein_node = null
	_wall_veins_is_tex = false
	_gate_vein_is_tex = false
	if not _s3_wall_veins():
		return
	_wall_veins_node = Node2D.new()
	_wall_veins_node.name = "Stage3WallVeins"
	_wall_veins_node.z_as_relative = false
	_wall_veins_node.z_index = -8   # 在下层墙面（-10）之上、人物（0）与上层图块（10）之下
	_wall_veins_node.modulate.a = 0.55
	add_child(_wall_veins_node)

	# 1. 正北高塔之门左右门框（3×2 格 144×96，中空留门洞；庆典横幅期间自动隐藏）
	_gate_vein_node = Node2D.new()
	_gate_vein_node.name = "GateVeins"
	_gate_vein_node.position = Vector2(STAGE3_GATE_CELL * TS)
	if GATE_VEIN_TEX != "" and ResourceLoader.exists(GATE_VEIN_TEX):
		var sp := Sprite2D.new()
		sp.texture = load(GATE_VEIN_TEX)
		sp.position = Vector2(1.5 * TS, 1.0 * TS)
		_gate_vein_node.add_child(sp)
		_gate_vein_is_tex = true
	else:
		var lines := _gen_gate_veins(0x6A7E)
		_gate_vein_node.draw.connect(_draw_vein_lines.bind(_gate_vein_node, lines))
	_gate_vein_node.visible = not XFestLobby.decor()
	_wall_veins_node.add_child(_gate_vein_node)
	_wall_vein_items.append(_gate_vein_node)

	# 2. 主厅北隔墙横纹（2×1 格 96×48，严格限 y=8 单行）
	var has_h := WALL_VEIN_H_TEX != "" and ResourceLoader.exists(WALL_VEIN_H_TEX)
	var h_tex: Texture2D = load(WALL_VEIN_H_TEX) if has_h else null
	for i in STAGE3_NORTH_WALLS.size():
		var cell: Vector2i = STAGE3_NORTH_WALLS[i]
		var n := Node2D.new()
		n.position = Vector2(cell * TS)
		if h_tex != null:
			var sp := Sprite2D.new()
			sp.texture = h_tex
			sp.position = Vector2(TS, TS * 0.5)
			sp.flip_h = (i == 1)
			n.add_child(sp)
		else:
			var lines := _gen_horiz_veins(0x7101 + i * 19, i == 0)
			n.draw.connect(_draw_vein_lines.bind(n, lines))
		_wall_veins_node.add_child(n)
		_wall_vein_items.append(n)

	# 3. 主厅东西墙竖纹（1×2 格 48×96，避开 y=16 通道；东西墙不同种子避免机械镜像）
	var has_v := WALL_VEIN_TEX != "" and ResourceLoader.exists(WALL_VEIN_TEX)
	var v_tex: Texture2D = load(WALL_VEIN_TEX) if has_v else null
	for i in STAGE3_WEST_WALLS.size():
		var cell: Vector2i = STAGE3_WEST_WALLS[i]
		var n := Node2D.new()
		n.position = Vector2(cell * TS)
		if v_tex != null:
			var sp := Sprite2D.new()
			sp.texture = v_tex
			sp.position = Vector2(TS * 0.5, TS)
			n.add_child(sp)
		else:
			var lines := _gen_vert_veins(0x7201 + i * 29, true)
			n.draw.connect(_draw_vein_lines.bind(n, lines))
		_wall_veins_node.add_child(n)
		_wall_vein_items.append(n)
	for i in STAGE3_EAST_WALLS.size():
		var cell: Vector2i = STAGE3_EAST_WALLS[i]
		var n := Node2D.new()
		n.position = Vector2(cell * TS)
		if v_tex != null:
			var sp := Sprite2D.new()
			sp.texture = v_tex
			sp.position = Vector2(TS * 0.5, TS)
			sp.flip_h = true
			n.add_child(sp)
		else:
			var lines := _gen_vert_veins(0x7307 + i * 31, false)
			n.draw.connect(_draw_vein_lines.bind(n, lines))
		_wall_veins_node.add_child(n)
		_wall_vein_items.append(n)
	_wall_veins_is_tex = has_v and has_h and _gate_vein_is_tex


func _gen_gate_veins(seed_val: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	var main_lines: Array = []
	var sub_lines: Array = []
	# 左右门柱各自在 [6..43] 与 [101..138] 攀爬，中空 [48..96] 严留门洞
	for side in [0, 1]:
		var x_min := 6.0 if side == 0 else 101.0
		var x_max := 43.0 if side == 0 else 138.0
		var inner_x := 38.0 if side == 0 else 106.0
		var dir_x := 1.0 if side == 0 else -1.0
		for k in 2:
			var pts := PackedVector2Array()
			var x := clampf(inner_x - dir_x * (6.0 + k * 13.0) + r.randf_range(-2.0, 2.0), x_min, x_max)
			var y := 92.0
			pts.append(Vector2(x, y))
			var top_y := 16.0 if k == 0 else 32.0
			while y > top_y:
				y = maxf(top_y, y - r.randf_range(7.0, 11.0))
				x = clampf(x + dir_x * r.randf_range(-3.0, 4.5), x_min, x_max)
				pts.append(Vector2(x, y))
				if y < 82.0 and y > top_y + 10.0 and r.randf() < 0.5:
					var b := PackedVector2Array()
					b.append(Vector2(x, y))
					var bx := clampf(x + dir_x * r.randf_range(5.0, 11.0), x_min, x_max)
					var by := clampf(y - r.randf_range(6.0, 12.0), 10.0, 90.0)
					b.append(Vector2(lerpf(x, bx, 0.5) + r.randf_range(-2.0, 2.0), lerpf(y, by, 0.5)))
					b.append(Vector2(bx, by))
					sub_lines.append(b)
			main_lines.append(pts)
	return {"main": main_lines, "sub": sub_lines}


func _gen_horiz_veins(seed_val: int, toward_right: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	var main_lines: Array = []
	var sub_lines: Array = []
	var dx := 1.0 if toward_right else -1.0
	# 横贴 96×48，所有点严格限制在白石护墙板正中 x:[6..90], y:[10..38]，绝不盖到 y=7 或 y=9 地砖
	for k in 2:
		var pts := PackedVector2Array()
		var x := (10.0 if toward_right else 86.0) + dx * k * 12.0
		var y := 36.0 - k * 5.0
		pts.append(Vector2(x, y))
		for _step in 8:
			x = clampf(x + dx * r.randf_range(8.0, 11.5), 6.0, 90.0)
			y = clampf(y - r.randf_range(1.6, 3.8) + r.randf_range(-1.2, 1.2), 10.0, 38.0)
			pts.append(Vector2(x, y))
			if r.randf() < 0.45:
				var b := PackedVector2Array()
				b.append(Vector2(x, y))
				b.append(Vector2(clampf(x + dx * r.randf_range(4.0, 10.0), 6.0, 90.0), clampf(y + r.randf_range(-6.0, 5.0), 10.0, 38.0)))
				sub_lines.append(b)
		main_lines.append(pts)
	return {"main": main_lines, "sub": sub_lines}


func _gen_vert_veins(seed_val: int, west_side: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	var main_lines: Array = []
	var sub_lines: Array = []
	# Map004 东西墙白石内壁分别贴在 x=3 右缘（30..46）与 x=25 左缘（2..18），贴白石面画，绝不漂到墙外黑边
	var x_min := 30.0 if west_side else 2.0
	var x_max := 46.0 if west_side else 18.0
	var dir_in := 1.0 if west_side else -1.0
	for k in 2:
		var pts := PackedVector2Array()
		var x := clampf((42.0 if west_side else 6.0) - dir_in * k * 6.0, x_min, x_max)
		var y := 89.0 - k * 8.0
		pts.append(Vector2(x, y))
		while y > 10.0 + k * 12.0:
			y = maxf(6.0, y - r.randf_range(7.0, 11.0))
			x = clampf(x + r.randf_range(-3.0, 3.0), x_min, x_max)
			pts.append(Vector2(x, y))
			if y < 80.0 and y > 18.0 and r.randf() < 0.5:
				var b := PackedVector2Array()
				b.append(Vector2(x, y))
				b.append(Vector2(clampf(x - dir_in * r.randf_range(4.0, 9.0), x_min, x_max), clampf(y - r.randf_range(5.0, 11.0), 6.0, 90.0)))
				sub_lines.append(b)
		main_lines.append(pts)
	return {"main": main_lines, "sub": sub_lines}


func _draw_vein_lines(n: Node2D, data: Dictionary) -> void:
	for pts in data.main:
		n.draw_polyline(pts, Color(PURPLE, 0.42), 4.5, true)
		n.draw_polyline(pts, Color(CRACK_DARK, 0.92), 2.0, true)
	for pts in data.sub:
		n.draw_polyline(pts, Color(PURPLE, 0.28), 2.8, true)
		n.draw_polyline(pts, Color(CRACK_DARK, 0.78), 1.2, true)


# ---- 大厅腐烂破败层（STAGE3_DECAY，Kyo 11-23：墙角地缝霉斑、家具朽坏、枯死盆栽、灯光变暗闪烁）----

func _build_decay_molds() -> void:
	_decay_mold_items.clear()
	_decay_tex_used["mold"] = false
	if not _s3_decay():
		return
	_decay_molds_node = Node2D.new()
	_decay_molds_node.name = "Stage3DecayMolds"
	add_child(_decay_molds_node)   # z_index 继承 -9，贴在地面之上、裂纹与浮砖之下
	var has_tex := DECAY_MOLD_TEX != "" and ResourceLoader.exists(DECAY_MOLD_TEX)
	var tex: Texture2D = load(DECAY_MOLD_TEX) if has_tex else null
	_decay_tex_used["mold"] = has_tex
	for i in STAGE3_DECAY_MOLDS.size():
		var cell: Vector2i = STAGE3_DECAY_MOLDS[i]
		var n := Node2D.new()
		n.position = Vector2(cell * TS)
		if tex != null:
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.position = Vector2(TS * 0.5, TS * 0.5)
			sp.modulate.a = 0.75
			n.add_child(sp)
		else:
			var blobs := _gen_mold_cluster(0x5D17 + i * 37)
			n.draw.connect(_draw_mold_cluster.bind(n, blobs))
		_decay_molds_node.add_child(n)
		_decay_mold_items.append(n)


func _gen_mold_cluster(seed_val: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	var outer: Array = []
	var mid: Array = []
	var specks: Array = []
	var cx := r.randf_range(16.0, 32.0)
	var cy := r.randf_range(16.0, 32.0)
	for _i in 3:
		outer.append([Vector2(cx + r.randf_range(-11.0, 11.0), cy + r.randf_range(-11.0, 11.0)), r.randf_range(9.0, 16.0), Vector2(r.randf_range(0.7, 1.3), r.randf_range(0.6, 1.1)), r.randf_range(-0.8, 0.8)])
	for _i in 5:
		mid.append([Vector2(cx + r.randf_range(-10.0, 10.0), cy + r.randf_range(-10.0, 10.0)), r.randf_range(5.0, 9.5), Vector2(r.randf_range(0.7, 1.2), r.randf_range(0.6, 1.1)), r.randf_range(-1.0, 1.0)])
	for _i in 9:
		specks.append([Vector2(cx + r.randf_range(-15.0, 15.0), cy + r.randf_range(-15.0, 15.0)), r.randf_range(1.6, 3.6)])
	return {"outer": outer, "mid": mid, "specks": specks}


func _draw_mold_cluster(n: Node2D, data: Dictionary) -> void:
	for b in data.outer:
		n.draw_set_transform(b[0], b[3], b[2])
		n.draw_circle(Vector2.ZERO, b[1], Color(0.24, 0.23, 0.14, 0.26))
	for b in data.mid:
		n.draw_set_transform(b[0], b[3], b[2])
		n.draw_circle(Vector2.ZERO, b[1], Color(0.16, 0.23, 0.15, 0.42))
	n.draw_set_transform(Vector2.ZERO)
	for s in data.specks:
		n.draw_circle(s[0], s[1], Color(0.08, 0.10, 0.07, 0.56))


func _build_decay_props() -> void:
	_decay_furniture_items.clear()
	_decay_plant_items.clear()
	_decay_lamp_items.clear()
	_decay_tex_used["furniture"] = false
	_decay_tex_used["plant"] = false
	_decay_tex_used["lamp"] = false
	_decay_dim_alpha = 0.0
	if not _s3_decay():
		return
	var fest := XFestLobby.decor()

	# 1) 家具朽坏（发灰发黑＋缺角裂木；z=-8 在下层家具之上、人物之下）
	_decay_furniture_node = Node2D.new()
	_decay_furniture_node.name = "Stage3DecayFurniture"
	_decay_furniture_node.z_as_relative = false
	_decay_furniture_node.z_index = -8
	add_child(_decay_furniture_node)
	var has_ftex := DECAY_FURNITURE_TEX != "" and ResourceLoader.exists(DECAY_FURNITURE_TEX)
	var ftex: Texture2D = load(DECAY_FURNITURE_TEX) if has_ftex else null
	_decay_tex_used["furniture"] = has_ftex
	for i in STAGE3_DECAY_FURNITURE.size():
		var cfg: Dictionary = STAGE3_DECAY_FURNITURE[i]
		var n := Node2D.new()
		n.position = Vector2(cfg.cell * TS)
		var sz := Vector2(cfg.size * TS)
		if ftex != null:
			var sp := Sprite2D.new()
			sp.texture = ftex
			sp.position = sz * 0.5
			var tw := maxf(1.0, float(ftex.get_width()))
			var th := maxf(1.0, float(ftex.get_height()))
			sp.scale = Vector2(sz.x / tw, sz.y / th)
			n.add_child(sp)
		else:
			var geom := _gen_furniture_decay(0x5F21 + i * 53, sz, bool(cfg.avoid_mirror))
			n.draw.connect(_draw_furniture_decay.bind(n, geom))
		var fh := bool(cfg.fest_hide)
		var mh := bool(cfg.get("monument_hide", false))
		n.visible = not (fh and fest) and not (mh and XHonghuangMonument.monument_active(XState.current))
		_decay_furniture_node.add_child(n)
		_decay_furniture_items.append({"node": n, "fest_hide": fh, "monument_hide": mh})

	# 2) 盆栽／植物枯死（墙脚与栏柱脚装饰位，均无事件、不改通行；z=-8）
	_decay_plants_node = Node2D.new()
	_decay_plants_node.name = "Stage3DecayPlants"
	_decay_plants_node.z_as_relative = false
	_decay_plants_node.z_index = -8
	add_child(_decay_plants_node)
	var has_ptex := DECAY_PLANT_TEX != "" and ResourceLoader.exists(DECAY_PLANT_TEX)
	var ptex: Texture2D = load(DECAY_PLANT_TEX) if has_ptex else null
	_decay_tex_used["plant"] = has_ptex
	for i in STAGE3_DECAY_PLANTS.size():
		var cell: Vector2i = STAGE3_DECAY_PLANTS[i]
		var n := Node2D.new()
		n.position = Vector2(cell * TS)
		if ptex != null:
			var sp := Sprite2D.new()
			sp.texture = ptex
			sp.position = Vector2(TS * 0.5, TS * 0.5)
			n.add_child(sp)
		else:
			var pdata := _gen_withered_plant(0x5B33 + i * 29)
			n.draw.connect(_draw_withered_plant.bind(n, pdata))
		_decay_plants_node.add_child(n)
		_decay_plant_items.append(n)

	# 3) 灯光变暗与偶发闪烁（z=15 在上层图块之上，不影响 CanvasLayer UI）
	_decay_light_node = Node2D.new()
	_decay_light_node.name = "Stage3DecayLights"
	_decay_light_node.z_as_relative = false
	_decay_light_node.z_index = 15
	add_child(_decay_light_node)
	_decay_dim_alpha = STAGE3_DECAY_DIM_BASE
	_decay_dim_node = Node2D.new()
	var map_w := float(host.lower.width * TS) if (host != null and host.lower != null) else float(29 * TS)
	var map_h := float(host.lower.height * TS) if (host != null and host.lower != null) else float(33 * TS)
	_decay_dim_node.draw.connect(_draw_decay_dim.bind(_decay_dim_node, Rect2(Vector2.ZERO, Vector2(map_w, map_h))))
	_decay_dim_node.modulate.a = _decay_dim_alpha
	_decay_light_node.add_child(_decay_dim_node)

	var has_ltex := DECAY_LAMP_TEX != "" and ResourceLoader.exists(DECAY_LAMP_TEX)
	var ltex: Texture2D = load(DECAY_LAMP_TEX) if has_ltex else _make_lamp_dim_tex()
	_decay_tex_used["lamp"] = has_ltex
	for i in STAGE3_DECAY_LAMPS.size():
		var cfg: Dictionary = STAGE3_DECAY_LAMPS[i]
		var sp := Sprite2D.new()
		sp.texture = ltex
		sp.position = cell_px(cfg.cell)
		sp.modulate.a = 0.62
		var fh := bool(cfg.fest_hide)
		var mh := bool(cfg.get("monument_hide", false))
		sp.visible = not (fh and fest) and not (mh and XHonghuangMonument.monument_active(XState.current))
		_decay_light_node.add_child(sp)
		_decay_lamp_items.append({"node": sp, "fest_hide": fh, "monument_hide": mh, "phase": i * 1.37})


func _gen_furniture_decay(seed_val: int, sz: Vector2, avoid_mirror: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	var top_y := 32.0 if avoid_mirror else 3.0
	var body := Rect2(Vector2(3.0, top_y), Vector2(maxf(8.0, sz.x - 6.0), maxf(8.0, sz.y - top_y - 3.0)))
	var chips: Array = []
	# 缺角三角形：放在家具边角处模拟朽烂崩缺
	var corners := [
		[Vector2(body.position.x, body.position.y), Vector2(1.0, 0.0), Vector2(0.0, 1.0)],
		[Vector2(body.end.x, body.position.y), Vector2(-1.0, 0.0), Vector2(0.0, 1.0)],
		[Vector2(body.position.x, body.end.y), Vector2(1.0, 0.0), Vector2(0.0, -1.0)],
		[Vector2(body.end.x, body.end.y), Vector2(-1.0, 0.0), Vector2(0.0, -1.0)],
	]
	for idx in [0, 3] if r.randf() < 0.5 else [1, 2]:
		var c = corners[idx]
		var p0: Vector2 = c[0]
		var w := r.randf_range(7.0, 13.0)
		var h := r.randf_range(6.0, 11.0)
		var poly := PackedVector2Array([p0, p0 + c[1] * w, p0 + c[1] * (w * 0.55) + c[2] * (h * 0.55), p0 + c[2] * h])
		chips.append(poly)
	var cracks: Array = []
	var crack_n := clampi(int(sz.x / TS) + 1, 2, 5)
	for _i in crack_n:
		var sx := r.randf_range(body.position.x + 5.0, body.end.x - 5.0)
		var sy := r.randf_range(body.position.y + 5.0, body.end.y - 5.0)
		var pts := PackedVector2Array([Vector2(sx, sy)])
		for _s in 3:
			sx = clampf(sx + r.randf_range(-9.0, 9.0), body.position.x + 2.0, body.end.x - 2.0)
			sy = clampf(sy + r.randf_range(-7.0, 7.0), body.position.y + 2.0, body.end.y - 2.0)
			pts.append(Vector2(sx, sy))
		cracks.append(pts)
	var stains: Array = []
	for _i in clampi(int(sz.x / TS) + 2, 3, 6):
		stains.append([Vector2(r.randf_range(body.position.x + 6.0, body.end.x - 6.0), r.randf_range(body.position.y + 6.0, body.end.y - 6.0)), r.randf_range(5.0, 11.0)])
	return {"body": body, "chips": chips, "cracks": cracks, "stains": stains}


func _draw_furniture_decay(n: Node2D, g: Dictionary) -> void:
	# 整体发灰发黑去色层
	n.draw_rect(g.body, Color(0.09, 0.09, 0.10, 0.42), true)
	for st in g.stains:
		n.draw_circle(st[0], st[1], Color(0.06, 0.07, 0.06, 0.34))
	# 木板裂纹
	for pts in g.cracks:
		n.draw_polyline(pts, Color(0.05, 0.04, 0.04, 0.85), 1.6, true)
	# 边角朽烂缺角＋浅灰断茬边
	for poly in g.chips:
		n.draw_colored_polygon(poly, Color(0.04, 0.03, 0.04, 0.90))
		n.draw_polyline(poly, Color(0.35, 0.33, 0.30, 0.65), 1.2, true)


func _gen_withered_plant(seed_val: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	var stems: Array = []
	var leaves: Array = []
	var fallen: Array = []
	var base := Vector2(24.0, 26.0)
	for i in 5:
		var ang := -PI * 0.85 + float(i) * (PI * 0.7 / 4.0) + r.randf_range(-0.12, 0.12)
		var mid := base + Vector2(cos(ang) * r.randf_range(7.0, 11.0), sin(ang) * r.randf_range(8.0, 13.0))
		# 枯枝前端向下垂萎
		var tip := mid + Vector2(cos(ang) * r.randf_range(5.0, 9.0), r.randf_range(3.0, 9.0))
		stems.append(PackedVector2Array([base, mid, tip]))
		leaves.append([tip, r.randf_range(2.8, 4.2), Color(0.46, 0.37, 0.16, 0.92) if i % 2 == 0 else Color(0.32, 0.25, 0.12, 0.92)])
		leaves.append([mid.lerp(tip, 0.55), r.randf_range(2.2, 3.2), Color(0.38, 0.31, 0.14, 0.88)])
	for _i in 3:
		fallen.append([Vector2(r.randf_range(8.0, 40.0), r.randf_range(38.0, 45.0)), r.randf_range(1.8, 2.8), r.randf_range(-1.0, 1.0)])
	return {"stems": stems, "leaves": leaves, "fallen": fallen}


func _draw_withered_plant(n: Node2D, d: Dictionary) -> void:
	# 底座阴影
	n.draw_set_transform(Vector2(24.0, 41.0), 0.0, Vector2(1.0, 0.35))
	n.draw_circle(Vector2.ZERO, 13.0, Color(0, 0, 0, 0.32))
	n.draw_set_transform(Vector2.ZERO)
	# 灰褐裂纹陶盆
	var pot := PackedVector2Array([Vector2(15.0, 27.0), Vector2(33.0, 27.0), Vector2(30.0, 41.0), Vector2(18.0, 41.0)])
	n.draw_colored_polygon(pot, Color(0.30, 0.25, 0.22, 0.95))
	n.draw_polyline(pot, Color(0.12, 0.10, 0.09, 0.9), 1.4, true)
	n.draw_rect(Rect2(Vector2(13.0, 24.0), Vector2(22.0, 4.5)), Color(0.36, 0.30, 0.26, 0.96), true)
	# 陶盆裂纹
	n.draw_polyline(PackedVector2Array([Vector2(22.0, 28.0), Vector2(24.0, 33.0), Vector2(21.0, 39.0)]), Color(0.08, 0.06, 0.06, 0.92), 1.3, true)
	# 枯萎下垂枝条与枯黄叶片
	for pts in d.stems:
		n.draw_polyline(pts, Color(0.24, 0.19, 0.12, 0.95), 2.0, true)
	for lf in d.leaves:
		n.draw_set_transform(lf[0], 0.4, Vector2(1.3, 0.65))
		n.draw_circle(Vector2.ZERO, lf[1], lf[2])
	# 散落枯叶
	for fl in d.fallen:
		n.draw_set_transform(fl[0], fl[2], Vector2(1.4, 0.55))
		n.draw_circle(Vector2.ZERO, fl[1], Color(0.40, 0.31, 0.15, 0.82))
	n.draw_set_transform(Vector2.ZERO)


func _draw_decay_dim(n: Node2D, rect: Rect2) -> void:
	n.draw_rect(rect, Color(0.05, 0.04, 0.08, 1.0), true)


func _make_lamp_dim_tex(core := Color(0.36, 0.28, 0.13, 0.45), ring := Color(0.08, 0.07, 0.11, 0.36)) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, core)   # 中心病态昏黄暗火
	g.set_color(1, Color(0.05, 0.04, 0.08, 0.0))    # 必须在 add_point 之前改末点，确保外缘平滑归零透明
	g.add_point(0.38, ring) # 中圈烟熏压暗阴影
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = int(2.6 * TS)
	tex.height = int(2.6 * TS)
	return tex


func _update_decay(dt: float, fest: bool) -> void:
	var on := _s3_decay()
	if _decay_molds_node != null:
		_decay_molds_node.visible = on and not _s4_art_ready
	if _decay_furniture_node != null:
		_decay_furniture_node.visible = on and not _s4_art_ready
	if _decay_plants_node != null:
		_decay_plants_node.visible = on and not _s4_art_ready
	if _decay_light_node != null:
		_decay_light_node.visible = on and not _s4_lighting
	if not (on or _s4_lighting):
		_decay_dim_alpha = 0.0
		return
	var fest_i := 1 if fest else 0
	var mon_on := XHonghuangMonument.monument_active(XState.current)
	var state_i := fest_i + (2 if mon_on else 0)
	if state_i != _decay_last_fest:
		_decay_last_fest = state_i
		for row in _decay_furniture_items:
			var n: Node2D = row.node
			if is_instance_valid(n):
				n.visible = not (bool(row.fest_hide) and fest) and not (bool(row.get("monument_hide", false)) and mon_on)
		for row in _decay_lamp_items:
			var sp: Node2D = row.node
			if is_instance_valid(sp):
				sp.visible = not (bool(row.fest_hide) and fest) and not (bool(row.get("monument_hide", false)) and mon_on)
	# 偶发灯光闪烁（关「画面特效」时仅保持静态压暗，不闪烁）
	var fx := fx_on()
	var flicker_add := 0.0
	if fx:
		if _decay_flicker_left > 0.0:
			_decay_flicker_left = maxf(0.0, _decay_flicker_left - dt)
			var u := 1.0 - _decay_flicker_left / STAGE3_DECAY_FLICKER_DUR
			# 双闪脉冲（0.15 与 0.65 两波急暗回弹）
			var wave := absf(sin(u * PI * 2.0))
			flicker_add = STAGE3_DECAY_DIM_FLICKER * wave
		else:
			_decay_next_flicker -= dt
			if _decay_next_flicker <= 0.0:
				_decay_flicker_left = STAGE3_DECAY_FLICKER_DUR
				_decay_next_flicker = rng.randf_range(8.0, 14.0) if _s4_lighting else rng.randf_range(STAGE3_DECAY_FLICKER_MIN, STAGE3_DECAY_FLICKER_MAX)
	else:
		_decay_flicker_left = 0.0
	_decay_dim_alpha = 0.13 if _s4_lighting else STAGE3_DECAY_DIM_BASE + flicker_add
	if _decay_dim_node != null:
		_decay_dim_node.modulate.a = _decay_dim_alpha
	var lamp_wave := (0.35 if flicker_add > 0.03 else 0.0)
	for row in _decay_lamp_items:
		var sp: Node2D = row.node
		if is_instance_valid(sp) and sp.visible:
			var sway := 0.06 * sin(_t * 3.1 + float(row.phase)) if fx else 0.0
			sp.modulate.a = clampf(0.62 + sway + lamp_wave, 0.25, 0.95)


## 浮砖：二阶固定 (11,17)＋随机 1～2 块；三阶固定 (11,17) 与 (18,16)＋10 格内随机 3～5 块（总 5～7 块）
func _pick_floats() -> void:
	floats.clear()
	_float_lift.clear()
	var s3 := _s4_art_ready or _s3_ground()
	var fixed: Array[Vector2i] = [FIXED_FLOAT]
	if s3:
		fixed.append(FIXED_FLOAT_S3)
	for fc in fixed:
		if float_ok(fc):
			floats.append(fc)
	var span := 10 if s3 else 6
	var cand: Array[Vector2i] = []
	for y in range(CENTER.y - span, CENTER.y + span + 1):
		for x in range(CENTER.x - span, CENTER.x + span + 1):
			var c := Vector2i(x, y)
			if not floats.has(c) and float_ok(c):
				cand.append(c)
	var want := rng.randi_range(4, 6) if _s4_art_ready else (rng.randi_range(3, 5) if s3 else rng.randi_range(1, 2))
	while want > 0 and not cand.is_empty():
		var c: Vector2i = cand.pop_at(rng.randi_range(0, cand.size() - 1))
		if floats.all(func(f): return absi(f.x - c.x) + absi(f.y - c.y) > 2):
			floats.append(c)
			want -= 1
	for f in floats:
		_float_lift[f] = _float_rest_lift(f)


func _float_rest_lift(c: Vector2i) -> float:
	if not _s3_ground():
		return 6.0
	return 11.0 if Vector2(c - CENTER).length() <= STAGE3_FLOAT_NEAR_DIST + 0.001 else 7.0


func float_ok(c: Vector2i) -> bool:
	var s3 := _s4_art_ready or _s3_ground()
	var d := Vector2(c - CENTER).length()
	var max_d := STAGE3_FLOAT_MAX_DIST if s3 else (RADIUS - 0.8)
	if d < 2.0 or d > max_d:
		return false
	# 漩涡上下左右的弹回路线与苍龙走位（竖 x 12～16、横 y 18～20，天然避开庆典事件格 (12/14/15/16,10)）
	if (c.x >= CENTER.x - 2 and c.x <= CENTER.x + 2) or (c.y >= CENTER.y - 1 and c.y <= CENTER.y + 1):
		return false
	if c == CRACK_CELL or c == drop_cell() or (s3 and c == STAGE3_INVEST_CELL):
		return false
	if host == null or host.lower == null or not host.lower.is_valid(c):
		return false
	if s3:
		if not [2, 4, 6, 8].all(func(dir): return host.lower.is_passable(c.x, c.y, dir)):
			return false
	else:
		if not [2, 4, 6, 8].any(func(dir): return host.lower.is_passable(c.x, c.y, dir)):
			return false
	if _s4_art_ready:
		for image in _s4_floor_images:
			if image == null or image.is_empty():
				return false
			# 中心、四角都承重，浮砖才能从带透明裂谷的底图裁出来。
			for offset in [Vector2i(24, 24), Vector2i(0, 0), Vector2i(47, 0), Vector2i(0, 47), Vector2i(47, 47)]:
				if image.get_pixelv(c * TS + offset).a < STAGE4_FLOAT_SUPPORT_ALPHA:
					return false
	return not host.events.any(func(e): return is_instance_valid(e) and e.grid == c)


func _occupied(c: Vector2i) -> bool:
	if host.player and host.player.grid == c:
		return true
	return host.followers.any(func(f): return is_instance_valid(f) and f.visible and f.grid == c)


func _draw_floats() -> void:
	var tm := host.lower
	if tm == null:
		return
	var s3 := _s3_ground()
	var prev := tm._canvas
	tm._canvas = _floats_node
	var reveal_lift := smoothstep(1.6 / 2.2, 1.0, _s4_reveal) if _s4_art_ready else 1.0
	for f in floats:
		var lift := float(_float_lift.get(f, 0.0)) * reveal_lift
		if _s4_art_ready and lift < 0.5:
			continue
		var p := Vector2(f * TS)
		if s3 and lift > 0.5:
			# 三阶近圈离地更明显：原格位露出一圈极窄暗紫地缝，底影加浓
			var k := clampf(lift / 11.0, 0.0, 1.0)
			var pit := Rect2(p + Vector2(2.0, 2.0), Vector2(TS - 4.0, TS - 4.0))
			_floats_node.draw_rect(pit, Color(CRACK_DARK, 0.45 * k), true)
			_floats_node.draw_rect(pit, Color(PURPLE, 0.32 * k), false, 1.5)
		# 底下一小圈影子
		_floats_node.draw_set_transform(p + Vector2(TS / 2.0, TS - 6), 0.0, Vector2(1.0, 0.32 if s3 else 0.3))
		var shadow_a := (0.16 + lift * 0.028) if s3 else (0.12 + lift * 0.03)
		_floats_node.draw_circle(Vector2.ZERO, TS * (0.44 if s3 else 0.42), Color(0, 0, 0, clampf(shadow_a, 0.0, 0.55)))
		_floats_node.draw_set_transform(Vector2.ZERO)
		if _art_backdrop != null and _art_backdrop.visible:
			var cell_rect := Rect2(p, Vector2(TS, TS))
			_floats_node.draw_texture_rect_region(_art_backdrop.texture,
				Rect2(p - Vector2(0, roundf(lift)), cell_rect.size), cell_rect)
			continue
		for id in tm._tiles_at(f.x, f.y):
			if id > 0:
				tm._draw_id(id, int(p.x), int(p.y - roundf(lift)))
	tm._canvas = prev


# ---- 青色的鳞 ----

func _draw_scale() -> void:
	if _scale_cell.x < 0:
		return
	var p := cell_px(_scale_cell) + Vector2(0, 8)
	if _scale_tex != null:
		_scale_node.draw_texture(_scale_tex, p - _scale_tex.get_size() / 2.0)
		return
	var shine := 0.5 + 0.5 * sin(_t * 2.0)
	_scale_node.draw_set_transform(p, -0.5, Vector2(1.0, 0.62))
	_scale_node.draw_circle(Vector2.ZERO, 7.0, Color(0.18, 0.66, 0.68))
	_scale_node.draw_circle(Vector2(-2, -2), 3.5, Color(0.55, 0.92, 0.88, 0.5 + 0.4 * shine))
	_scale_node.draw_set_transform(Vector2.ZERO)


## 测试看：裂纹用的是不是正式贴花
func crack_textured() -> bool:
	return _crack_base != null and _crack_base.get_child_count() > 0


## 测试看：三阶视觉各层状态与热替换口
func desat_radius_cells() -> float:
	if _desat == null or _desat.texture == null:
		return 0.0
	return _desat.texture.get_width() / (2.0 * TS)


func has_stage3_cracks() -> bool:
	return _crack3_base != null and _crack3_base.visible


func crack3_textured() -> bool:
	return _crack3_is_tex


func corner_count() -> int:
	if _corners_node == null or not _corners_node.visible:
		return 0
	return _corner_sprites.size()


func wall_vein_count() -> int:
	if _wall_veins_node == null or not _wall_veins_node.visible:
		return 0
	var n := 0
	for item in _wall_vein_items:
		if is_instance_valid(item) and item.visible:
			n += 1
	return n


func gate_vein_visible() -> bool:
	return _wall_veins_node != null and _wall_veins_node.visible and _gate_vein_node != null and _gate_vein_node.visible


func wall_veins_textured() -> bool:
	return _wall_veins_is_tex


func gate_vein_textured() -> bool:
	return _gate_vein_is_tex


func decay_furniture_count() -> int:
	if _decay_furniture_node == null or not _decay_furniture_node.visible:
		return 0
	var n := 0
	for row in _decay_furniture_items:
		if is_instance_valid(row.node) and row.node.visible:
			n += 1
	return n


func decay_plant_count() -> int:
	if _decay_plants_node == null or not _decay_plants_node.visible:
		return 0
	return _decay_plant_items.size()


func decay_mold_count() -> int:
	if _decay_molds_node == null or not _decay_molds_node.visible:
		return 0
	return _decay_mold_items.size()


func decay_lamp_count() -> int:
	if is_instance_valid(_s4_lamp_layer) and _s4_lamp_layer.visible:
		return _s4_lamp_layer.get_children().filter(func(node): return node is Sprite2D and node.visible).size()
	if _decay_light_node == null or not _decay_light_node.visible:
		return 0
	var n := 0
	for row in _decay_lamp_items:
		if is_instance_valid(row.node) and row.node.visible:
			n += 1
	return n


func decay_dim_alpha() -> float:
	return _decay_dim_alpha


func decay_textured() -> Dictionary:
	return _decay_tex_used.duplicate()


## 测试用：立即触发一次腐烂灯光闪烁（正常游戏由独立 rng 定时触发）
func trigger_decay_flicker() -> void:
	if _s3_decay() and fx_on():
		_decay_flicker_left = STAGE3_DECAY_FLICKER_DUR


func scale_cell() -> Vector2i:
	return _scale_cell


# ---- 光尘 ----

func _spawn_mote(bright := false, max_rad := RADIUS, min_rad := 1.6) -> Dictionary:
	var c := cell_px(CENTER)
	if bright:
		var a := rng.randf() * TAU
		return {"p": c, "v": Vector2.from_angle(a) * 22.0, "a": 0.9, "r": 2.6, "bright": true, "life": 2.0 * TS / 22.0, "corner": -1, "col": Color(0.85, 0.75, 1.0)}
	var ang := rng.randf() * TAU
	var dist := rng.randf_range(min_rad, max_rad) * TS
	return {"p": c + Vector2.from_angle(ang) * dist, "v": Vector2.ZERO, "a": rng.randf_range(0.3, 0.55),
		"r": rng.randf_range(1.5, 2.6), "bright": false, "life": 0.0, "corner": -1, "col": PURPLE.darkened(0.15)}


func _spawn_corner_mote(ci: int) -> Dictionary:
	var cfg: Dictionary = STAGE3_CORNERS[ci]
	var origin := cell_px(cfg.cell)
	var ang := rng.randf() * TAU
	var dist := rng.randf_range(0.25, STAGE3_CORNER_RADIUS - 0.35) * TS
	var col: Color = cfg.accent if (ci == 2 and rng.randf() < 0.3) else cfg.mote
	var speed := Vector2(rng.randf_range(-5.0, 5.0), rng.randf_range(-9.0, -3.5))
	return {"p": origin + Vector2.from_angle(ang) * dist, "v": speed, "a": rng.randf_range(0.35, 0.62),
		"r": rng.randf_range(1.6, 2.5), "bright": false, "life": rng.randf_range(3.0, 6.0), "corner": ci, "col": col}


func _spawn_stage4_mote(kind: int) -> Dictionary:
	if kind < 4:
		var area: Rect2 = STAGE4_MOTE_AREAS[kind]
		var point := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y)) * TS
		return {"p": point, "v": STAGE4_MOTE_DRIFT[kind], "corner": kind, "kind": kind,
			"col": STAGE4_CORNER_COLORS[kind], "r": rng.randf_range(1.0, 2.4), "life": rng.randf_range(3.0, 7.0)}
	if kind == 4:
		var inward := _spawn_mote(false, STAGE4_INTAKE_RADIUS, STAGE4_VORTEX_RADIUS)
		inward["kind"] = kind
		return inward
	if kind == 5:
		var p := cell_px(CENTER) + Vector2.from_angle(rng.randf() * TAU) * (STAGE4_VORTEX_RADIUS * TS)
		if rng.randf() < 0.3:
			p = cell_px(VORTEX_CELLS[rng.randi_range(0, VORTEX_CELLS.size() - 1)])
		return {"p": p, "v": Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-16.0, -7.0)),
			"corner": -1, "kind": kind, "col": STAGE4_EMBER_COLORS[rng.randi_range(0, 1)],
			"r": rng.randf_range(1.3, 2.5), "life": rng.randf_range(2.0, 4.5)}
	return {"p": cell_px(CENTER), "v": Vector2(rng.randf_range(-20.0, 20.0), rng.randf_range(36.0, 54.0)),
		"corner": -1, "kind": kind, "col": Color("#98DEFF"), "r": rng.randf_range(1.2, 2.4), "life": rng.randf_range(2.2, 3.8)}


func _update_stage4_motes(dt: float) -> void:
	if _motes.is_empty():
		for kind in 6:
			for i in (8 if kind < 4 else (24 if kind == 4 else 16)):
				_motes.append(_spawn_stage4_mote(kind))
	var center := cell_px(CENTER)
	for i in range(_motes.size() - 1, -1, -1):
		var m: Dictionary = _motes[i]
		var kind: int = m.kind
		if kind == 4:
			var to := center - Vector2(m.p)
			if to.length() <= STAGE4_VORTEX_RADIUS * TS:
				_motes[i] = _spawn_stage4_mote(kind)
				continue
			m.v = to.normalized() * 22.0
		else:
			m.life -= dt
			if kind == 6 and m.life <= 0.0:
				_motes.remove_at(i)
				continue
			if m.life <= 0.0 or (kind < 4 and not STAGE4_MOTE_AREAS[kind].has_point(Vector2(m.p) / TS)):
				_motes[i] = _spawn_stage4_mote(kind)
				continue
		m.p += (Vector2(m.v) + Vector2(sin(_t * 1.7 + i) * 4.0, 0.0)) * dt
	_next_bright -= dt
	if _next_bright <= 0.0:
		_next_bright = rng.randf_range(12.0, 20.0)
		while _motes.size() < 80:
			_motes.append(_spawn_stage4_mote(6))


func _draw_stage4_motes() -> void:
	for i in _motes.size():
		var m: Dictionary = _motes[i]
		var p: Vector2 = m.p
		var r: float = m.r
		var col := Color(m.col, 0.34 + 0.15 * sin(_t * 2.5 + i))
		match int(m.kind):
			0:
				_motes_node.draw_line(p - Vector2(r, 0.0), p + Vector2(r, 0.0), col, 1.0)
				_motes_node.draw_line(p - Vector2(0.0, r), p + Vector2(0.0, r), col, 1.0)
			1, 5:
				_motes_node.draw_line(p + Vector2(0.0, r * 2.2), p, col, r)
			2:
				_motes_node.draw_rect(Rect2(p, Vector2(r * 2.4, r)), col)
			_:
				_motes_node.draw_circle(p, r * 1.8, Color(col, col.a * 0.25))
				_motes_node.draw_circle(p, r, col)


func _update_mote_depth() -> void:
	_motes_node.z_as_relative = not _s4_lighting
	_motes_node.z_index = -5 if _s4_lighting else 0
	_motes_node.modulate.a = _s4_reveal if _s4_lighting else 1.0


func _update_motes(dt: float) -> void:
	if _s4_motes != _s4_lighting:
		_update_mote_depth()
		_s4_motes = _s4_lighting
		_motes.clear()
		_next_bright = rng.randf_range(12.0, 20.0) if _s4_motes else rng.randf_range(STAGE3_BRIGHT_MIN, STAGE3_BRIGHT_MAX)
	if not fx_on():
		_motes.clear()
		return
	if _s4_motes:
		_update_stage4_motes(dt)
		return
	var s3c := _s3_four_colors()
	var c := cell_px(CENTER)
	if not s3c:
		# 退回二阶（28 粒上限、纯幽紫、6 格吸附）
		for i in range(_motes.size() - 1, -1, -1):
			if int(_motes[i].get("corner", -1)) >= 0:
				_motes.remove_at(i)
		while _motes.size() > MAX_MOTES:
			_motes.pop_back()
		while _motes.size() < MAX_MOTES - 1:
			_motes.append(_spawn_mote(false, RADIUS))
		for i in range(_motes.size() - 1, -1, -1):
			var m: Dictionary = _motes[i]
			if m.bright:
				m.p += m.v * dt
				m.life -= dt
				m.a = clampf(m.life, 0.0, 0.9)
				if m.life <= 0.0:
					_motes.remove_at(i)
				continue
			var to: Vector2 = c - m.p
			var d: float = to.length()
			if d < 0.8 * TS:
				_motes[i] = _spawn_mote(false, RADIUS)
				continue
			m.v = m.v.lerp(to.normalized() * lerpf(10.0, 26.0, 1.0 - d / (RADIUS * TS)) + Vector2(0, -3), clampf(dt * 2.0, 0.0, 1.0))
			m.p += m.v * dt
		_next_bright -= dt
		if _next_bright <= 0.0:
			_next_bright = rng.randf_range(20.0, 30.0)
			if _motes.size() < MAX_MOTES:
				_motes.append(_spawn_mote(true, RADIUS))
		return

	# 三阶：36 中央幽紫（9 格吸附）＋ 四角各 3 粒本线色微尘（12 粒，仅在各自 3 格内缓飘）＋ 最多 2 粒逆向亮尘 ＝ 50 上限
	var central_n := 0
	var bright_n := 0
	var corner_n := [0, 0, 0, 0]
	var max_dist_px := STAGE3_MOTE_RADIUS * TS
	var corner_rad_px := STAGE3_CORNER_RADIUS * TS
	for i in range(_motes.size() - 1, -1, -1):
		var m: Dictionary = _motes[i]
		var ci: int = int(m.get("corner", -1))
		if m.bright:
			m.p += m.v * dt
			m.life -= dt
			m.a = clampf(m.life, 0.0, 0.9)
			if m.life <= 0.0:
				_motes.remove_at(i)
			else:
				bright_n += 1
			continue
		if ci >= 0:
			var origin := cell_px(STAGE3_CORNERS[ci].cell)
			m.life -= dt
			m.p += m.v * dt
			if m.life <= 0.0 or Vector2(m.p).distance_to(origin) > corner_rad_px:
				_motes[i] = _spawn_corner_mote(ci)
			corner_n[ci] += 1
			continue
		var to: Vector2 = c - m.p
		var d: float = to.length()
		if d < 0.8 * TS:
			_motes[i] = _spawn_mote(false, STAGE3_MOTE_RADIUS)
		else:
			m.v = m.v.lerp(to.normalized() * lerpf(10.0, 26.0, clampf(1.0 - d / max_dist_px, 0.0, 1.0)) + Vector2(0, -3), clampf(dt * 2.0, 0.0, 1.0))
			m.p += m.v * dt
		central_n += 1
	while central_n < STAGE3_CENTRAL_MOTES and _motes.size() < STAGE3_MAX_MOTES:
		_motes.append(_spawn_mote(false, STAGE3_MOTE_RADIUS))
		central_n += 1
	for ci in STAGE3_CORNERS.size():
		while corner_n[ci] < STAGE3_CORNER_MOTES_EACH and _motes.size() < STAGE3_MAX_MOTES:
			_motes.append(_spawn_corner_mote(ci))
			corner_n[ci] += 1
	_next_bright -= dt
	if _next_bright <= 0.0:
		_next_bright = rng.randf_range(STAGE3_BRIGHT_MIN, STAGE3_BRIGHT_MAX)
		if bright_n < STAGE3_BRIGHT_CAP and _motes.size() < STAGE3_MAX_MOTES:
			_motes.append(_spawn_mote(true, STAGE3_MOTE_RADIUS))


func _draw_motes() -> void:
	if _s4_motes:
		_draw_stage4_motes()
		return
	var c := cell_px(CENTER)
	var corner_rad_px := STAGE3_CORNER_RADIUS * TS
	for m in _motes:
		var ci: int = int(m.get("corner", -1))
		if ci >= 0:
			var origin := cell_px(STAGE3_CORNERS[ci].cell)
			var edge_fade := clampf((corner_rad_px - Vector2(m.p).distance_to(origin)) / (0.8 * TS), 0.0, 1.0)
			var col: Color = m.col
			_motes_node.draw_circle(m.p, m.r * 1.9, Color(col, m.a * edge_fade * 0.22))
			_motes_node.draw_circle(m.p, m.r, Color(col, m.a * edge_fade))
			continue
		var fade := 1.0 if m.bright else clampf((Vector2(m.p).distance_to(c) - 0.8 * TS) / TS, 0.0, 1.0)
		var col := Color(0.85, 0.75, 1.0) if m.bright else PURPLE.darkened(0.15)   # 白色大理石上浅紫看不见，用深一点的紫
		if m.bright:
			_motes_node.draw_circle(m.p, m.r * 2.4, Color(PURPLE, m.a * 0.25))
		_motes_node.draw_circle(m.p, m.r, Color(col, m.a * fade))


func mote_count() -> int:
	return _motes.size()


func corner_mote_count() -> int:
	var n := 0
	for m in _motes:
		if int(m.get("corner", -1)) >= 0:
			n += 1
	return n


# ---- 声音 ----

func _build_audio() -> void:
	_hum = AudioStreamPlayer.new()
	XAudio.bind(_hum, "BGS")
	var hp := XDB.audio_path("bgs", "Darkness")
	if hp != "":
		var st = load(hp)
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			st.loop = true
		_hum.stream = st
	_hum.pitch_scale = HUM_PITCH
	_hum.volume_db = -80.0
	add_child(_hum)
	_drip = AudioStreamPlayer2D.new()
	_drip.bus = XAudio.bus("BGS")
	var dp := XDB.audio_path("bgs", "Drips")
	if dp != "":
		_drip.stream = load(dp)
	_drip.position = cell_px(CENTER)
	_drip.volume_db = linear_to_db(0.18)
	_drip.max_distance = 1600.0
	add_child(_drip)
	_thud = AudioStreamPlayer.new()
	XAudio.bind(_thud, "SE")
	var tp := XDB.audio_path("se", "Earth2")
	if tp != "":
		_thud.stream = load(tp)
	_thud.pitch_scale = 0.7
	_thud.volume_db = linear_to_db(0.5)
	add_child(_thud)
	if host.has_signal("screen_shaken"):
		host.screen_shaken.connect(_on_shake)


func _stage3_atmosphere() -> bool:
	return ENABLED and stage3_on() and host.map_id == MAP_ID


func _distance_to_center() -> float:
	return host.player.real.distance_to(Vector2(CENTER))


## 漩涡低鸣的线性音量：二阶 9 格、三阶 12 格，战斗和漩涡过场暂停。
func hum_level() -> float:
	var s4 := _stage4_on() and STAGE4_AUDIO_ENV
	var deep := _stage3_atmosphere() and STAGE3_HUM_DEEP
	if host.player == null or host._in_battle or ((deep or s4) and host.bgm.stream_paused) or rift_event_running():
		return 0.0
	if s4:
		return lerpf(0.40, 0.08, clampf(inverse_lerp(2.0, 20.0, _distance_to_center()), 0.0, 1.0))
	var far := STAGE3_HUM_FAR if deep else HUM_FAR
	var peak := STAGE3_HUM_MAX if deep else HUM_MAX
	return peak * clampf((far - _distance_to_center()) / (far - HUM_NEAR), 0.0, 1.0)


func rift_event_running() -> bool:
	if not host.busy or host.running_event_id <= 0:
		return false
	for ev in host.map_data.get("events", []):
		if ev is Dictionary and int(ev.id) == host.running_event_id:
			return str(ev.get("name", "")).begins_with("时空漩涡_")
	return false


func _update_audio(dt: float) -> void:
	var s4 := _stage4_on() and STAGE4_AUDIO_ENV
	if _s3:
		var seconds := XSpeedGear.real_seconds(dt)
		_update_stage3_bgm(seconds)
		_update_whisper(seconds)
	var lv := hum_level()
	if _hum.stream != null:
		_hum.pitch_scale = 0.60 if s4 else (STAGE3_HUM_PITCH if _stage3_atmosphere() and STAGE3_HUM_DEEP else HUM_PITCH)
		if lv <= 0.001:
			if _hum.playing:
				_hum.stop()
		else:
			if not _hum.playing:
				_hum.play()
			_hum.volume_db = lerpf(_hum.volume_db, linear_to_db(lv), clampf(dt * 3.0, 0.0, 1.0))
	if s4:
		_stop_drip()
		_update_stage4_flame(XSpeedGear.real_seconds(dt))
		return
	if is_instance_valid(_s4_flame) and _s4_flame.playing:
		_s4_flame.stop()
	_next_drip -= dt
	if _next_drip <= 0.0:
		_next_drip = rng.randf_range(60.0, 90.0)
		if _drip.stream != null and not host._in_battle and not rift_event_running():
			_drip.play(rng.randf_range(0.0, maxf(0.0, _drip.stream.get_length() - 1.0)))
			get_tree().create_timer(0.6).timeout.connect(_stop_drip)


func _update_stage4_flame(dt: float) -> void:
	if host._in_battle or host.bgm.stream_paused or rift_event_running():
		if is_instance_valid(_s4_flame):
			_s4_flame.stop()
		return
	if is_instance_valid(_s4_flame) and _s4_flame.playing:
		_flame_left -= dt
		if _flame_left <= 0.0:
			_s4_flame.stop()
	_next_flame -= dt
	if _next_flame > 0.0:
		return
	_next_flame = rng.randf_range(38.0, 62.0)
	if _s4_flame == null:
		_s4_flame = AudioStreamPlayer2D.new()
		_s4_flame.bus = XAudio.bus("BGS")
		_s4_flame.position = cell_px(CENTER)
		_s4_flame.max_distance = 1600.0
		_s4_flame.volume_db = linear_to_db(0.16)
		if ResourceLoader.exists(STAGE4_FLAME_PATH):
			_s4_flame.stream = load(STAGE4_FLAME_PATH) as AudioStream
		if _s4_flame.stream == null:
			var path := XDB.audio_path("se", "Fire2")
			if not path.is_empty():
				_s4_flame.stream = load(path) as AudioStream
			_s4_flame.pitch_scale = 0.42
		add_child(_s4_flame)
	if _s4_flame.stream != null:
		_flame_left = 1.2
		_s4_flame.play()


func _stage3_audio_quiet() -> bool:
	return quiet() and (host.message == null or not host.message.is_busy())


func _update_stage3_bgm(dt: float) -> void:
	_bgm_drop_in -= dt
	var due := _bgm_drop_in <= 0.0
	if due:
		_bgm_drop_in = _atmosphere_rng.randf_range(DROP_INTERVAL.x, DROP_INTERVAL.y)
	var bgm := host.bgm
	if not _stage3_atmosphere() or host.player == null or host._bgm_name != STAGE3_BGM_TRACK \
			or not bgm.playing or bgm.stream_paused or host._in_battle or rift_event_running() \
			or host._menu_open or host.transfer_page != null or host.scene_page_open():
		reset_stage3_bgm()
		return

	var was_detuned := _detune_pitch != 1.0
	if STAGE3_BGM_DETUNE:
		var proximity := 1.0 - clampf(inverse_lerp(DETUNE_NEAR, DETUNE_FAR, _distance_to_center()), 0.0, 1.0)
		var target := lerpf(1.0, DETUNE_MIN_PITCH, proximity)
		_detune_pitch = move_toward(_detune_pitch, target, (1.0 - DETUNE_MIN_PITCH) / DETUNE_SECONDS * dt)
	else:
		_detune_pitch = 1.0

	var was_dropping := _bgm_drop_elapsed >= 0.0
	if due or was_dropping:
		var fading := _bgm_fading(bgm)
		var bus := AudioServer.get_bus_index(bgm.bus)
		var allowed := STAGE3_BGM_DROP and not fading and _stage3_audio_quiet() \
				and bgm.volume_db > -80.0 and not AudioServer.is_bus_mute(bus)
		if was_dropping:
			_bgm_drop_elapsed += dt
			if not allowed or _bgm_drop_elapsed >= DROP_DURATION:
				_restore_drop_gain(bgm, fading)
		elif allowed:
			_bgm_base_db = bgm.volume_db
			_bgm_drop_elapsed = 0.0

	if _bgm_drop_elapsed >= 0.0:
		var down := clampf(_bgm_drop_elapsed / DROP_RAMP, 0.0, 1.0)
		var up := clampf((_bgm_drop_elapsed - DROP_RAMP - DROP_HOLD) / DROP_RAMP, 0.0, 1.0)
		bgm.volume_db = _bgm_base_db + linear_to_db(lerpf(1.0, DROP_GAIN, down - up))
		bgm.pitch_scale = _detune_pitch - DROP_PITCH * (1.0 - up)
	elif was_detuned or was_dropping or _detune_pitch != 1.0:
		bgm.pitch_scale = _detune_pitch


func _bgm_fading(bgm: AudioStreamPlayer) -> bool:
	var fade = bgm.get_meta("fade_tween") if bgm.has_meta("fade_tween") else null
	return fade is Tween and fade.is_valid()


func _restore_drop_gain(bgm: AudioStreamPlayer, fading: bool) -> void:
	_bgm_drop_elapsed = -1.0
	# XAudio 先接管时，其 tween 独占播放器音量。
	if not fading:
		bgm.volume_db = _bgm_base_db


## 播曲、淡入、切图或过场接管播放器之前，先撤掉大厅的修饰。
func reset_stage3_bgm() -> void:
	if _detune_pitch == 1.0 and _bgm_drop_elapsed < 0.0:
		return
	if is_instance_valid(host) and is_instance_valid(host.bgm):
		var bgm := host.bgm
		if _bgm_drop_elapsed >= 0.0:
			_restore_drop_gain(bgm, _bgm_fading(bgm))
		bgm.pitch_scale = 1.0
	_detune_pitch = 1.0
	_bgm_drop_elapsed = -1.0


func suspend_stage3_audio() -> void:
	reset_stage3_bgm()
	if is_instance_valid(_s4_flame):
		_s4_flame.stop()
	if _s4_applied and is_instance_valid(_hum):
		_hum.stop()
	if is_instance_valid(_whisper):
		_whisper.stop()


func _build_whisper() -> void:
	_whisper = AudioStreamPlayer2D.new()
	_whisper.bus = XAudio.bus("BGS")
	_whisper.position = cell_px(CENTER)
	_whisper.max_distance = 960.0
	if WHISPER_AUDIO != "" and ResourceLoader.exists(WHISPER_AUDIO):
		_whisper.stream = load(WHISPER_AUDIO) as AudioStream
	if _whisper.stream == null:
		var path := XDB.audio_path("se", "Wind5")
		if path != "":
			_whisper.stream = load(path)
		_whisper.pitch_scale = 0.58
	add_child(_whisper)


func _update_whisper(dt: float) -> void:
	_whisper_in -= dt
	var due := _whisper_in <= 0.0
	if due:
		if _stage4_on() and STAGE4_AUDIO_ENV:
			_whisper_in = _atmosphere_rng.randf_range(55.0, 85.0)
		else:
			_whisper_in = _atmosphere_rng.randf_range(WHISPER_INTERVAL.x, WHISPER_INTERVAL.y)
	var playing := is_instance_valid(_whisper) and _whisper.playing
	if not due and not playing:
		return
	if not (_stage3_atmosphere() and STAGE3_WHISPER and host.player != null \
			and not host.bgm.stream_paused and _stage3_audio_quiet() and _distance_to_center() <= WHISPER_RADIUS):
		if playing:
			_whisper.stop()
		return
	if due and not playing:
		if _whisper == null:
			_build_whisper()
		if _whisper.stream != null:
			_whisper_elapsed = 0.0
			_whisper.volume_db = -80.0
			_whisper.play()
		return
	_whisper_elapsed += dt
	if _whisper_elapsed >= WHISPER_DURATION:
		_whisper.stop()
	else:
		var envelope := minf(_whisper_elapsed, WHISPER_DURATION - _whisper_elapsed) / WHISPER_FADE
		_whisper.volume_db = linear_to_db(maxf(0.0001, WHISPER_GAIN * clampf(envelope, 0.0, 1.0)))


func _stop_drip() -> void:
	if is_instance_valid(_drip):
		_drip.stop()


## 调查漩涡被弹回时（EV75 的震屏）多垫一声闷响
func _on_shake() -> void:
	if _thud.stream != null and rift_event_running():
		_thud.play()


# ---- 人物染紫、气泡 ----

func _update_tint() -> void:
	var stage4_npcs := _stage4_on() and STAGE4_NPC_FX
	var npc_fx := stage4_npcs or (_s3_npc_fx and stage3_on())
	var refresh_npcs := npc_fx and _t >= _next_npc_refresh
	if refresh_npcs:
		_next_npc_refresh = _t + STAGE3_NPC_REFRESH
		if _t >= _next_wall_tremor:
			_wall_tremor_until = _t + 0.16
			_next_wall_tremor = _t + rng.randf_range(5.0, 8.0)
	for e in host.events:
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		# XRift EV207 保留专用的整只染紫。
		if str(e.data.get("note", "")) == MOB_TINT_NOTE:
			if e.self_modulate != PURPLE:
				e.self_modulate = PURPLE
				if not _tinted.has(e):
					_tinted.append(e)
		elif refresh_npcs:
			if stage4_npcs:
				_update_stage4_npc(e)
			else:
				_update_npc_fx(e)
	if not _npc_fx.is_empty() and (refresh_npcs or not npc_fx):
		for instance_id in _npc_fx.keys():
			var e := instance_from_id(instance_id) as MVEvent
			if not npc_fx or not is_instance_valid(e) or e.is_queued_for_deletion():
				_clear_npc_fx(instance_id)
	_update_shape_ghost(stage4_npcs)
	var chars: Array = [host.player] + host.followers
	for c in chars:
		if not is_instance_valid(c):
			continue
		var d: float = c.real.distance_to(Vector2(CENTER))
		var k := clampf((5.0 - d) / 3.0, 0.0, 1.0) * 0.25 if npc_fx else clampf((2.5 - d) / 1.5, 0.0, 1.0) * 0.15
		var col := Color.WHITE.lerp(PURPLE, k)
		if c.self_modulate != col:
			c.self_modulate = col
			if not _tinted.has(c):
				_tinted.append(c)


func _update_npc_fx(e: MVEvent) -> void:
	var id := e.event_id
	var instance_id := e.get_instance_id()
	var d2 := (e.grid - CENTER).length_squared()
	if e.erased or not _has_walk_sprite(e) or id == 67 or (id >= 75 and id <= 81) \
			or (id >= 201 and id <= 207) or d2 > STAGE3_NPC_RADIUS * STAGE3_NPC_RADIUS:
		if _npc_fx.has(instance_id):
			_clear_npc_fx(instance_id)
		return
	var col := Color.WHITE.lerp(PURPLE, lerpf(0.18, 0.12, sqrt(d2) / STAGE3_NPC_RADIUS))
	if e.self_modulate != col:
		e.self_modulate = col
	if not _npc_fx.has(instance_id):
		_npc_fx[instance_id] = _add_shadow(e, Vector2(0.0, -3.0), 0.24).get_instance_id()
	var shadow := instance_from_id(_npc_fx[instance_id]) as Sprite2D
	shadow.self_modulate = Color(1.0, 1.0, 1.0, 0.24)
	var offset := 0.0
	if id >= 50 and id <= 52:
		offset = -5.0
	elif (e.grid.x == 4 or e.grid.x == 24) and _t < _wall_tremor_until:
		# 沿墙竖向微颤，避免横移进墙。
		offset = -1.0 if _wall_tremor_until - _t > 0.08 else 1.0
	_apply_npc_y(e, instance_id, offset)


func _stage4_npc_candidate(e: MVEvent) -> bool:
	var id := e.event_id
	return not e.erased and _has_walk_sprite(e) and host.lower.is_valid(e.grid) and id != 67 \
		and not (id >= 75 and id <= 82) and not (id >= 201 and id <= 210)


func _update_stage4_npc(e: MVEvent) -> void:
	var instance_id := e.get_instance_id()
	if not _stage4_npc_candidate(e):
		if _npc_fx.has(instance_id):
			_clear_npc_fx(instance_id)
		return
	var color := PURPLE
	if e.grid.x < 12 or e.grid.x > 16:
		var corner := int(e.grid.x > 16) + 2 * int(e.grid.y >= 18)
		color = STAGE4_CORNER_COLORS[corner]
	if not _npc_fx.has(instance_id):
		_npc_fx[instance_id] = _add_shadow(e, Vector2(0.0, -3.0), 0.24).get_instance_id()
	var shadow := instance_from_id(_npc_fx[instance_id]) as Sprite2D
	shadow.self_modulate = Color(Color.WHITE.lerp(color, 0.7), 0.32)
	var distance := e.real.distance_to(host.player.real) if host.player != null else 7.0
	var tint := 0.28 * clampf(inverse_lerp(7.0, 2.0, distance), 0.0, 1.0)
	e.self_modulate = Color.WHITE.lerp(PURPLE.lerp(STAGE4_EMBER_COLORS[0], 0.15), tint)
	_apply_npc_y(e, instance_id, 0.0)


func _update_shape_ghost(enabled: bool) -> void:
	if not enabled or not fx_on():
		if is_instance_valid(_shape_ghost):
			_shape_ghost.hide()
			_shape_ghost.queue_free()
			_shape_ghost = null
		return
	if _t < _next_shape_ghost or not quiet():
		return
	_next_shape_ghost = _t + rng.randf_range(9.0, 16.0)
	var candidates := host.events.filter(func(e): return is_instance_valid(e) and _stage4_npc_candidate(e) and host.near_screen(e))
	if candidates.is_empty():
		return
	var actor: MVEvent = candidates[rng.randi_range(0, candidates.size() - 1)]
	_shape_ghost = _make_ghost(actor, Color(0.25, 0.10, 0.46), 0.30)
	_shape_ghost.position = actor.position + Vector2(rng.randf_range(3.0, 5.0), 0.0)
	_shape_ghost.scale = Vector2(1.06, 1.12)
	add_child(_shape_ghost)
	var tween := _shape_ghost.create_tween()
	tween.tween_property(_shape_ghost, "modulate:a", 0.0, 0.22)
	tween.tween_callback(_shape_ghost.queue_free)


func _apply_npc_y(e: MVEvent, instance_id: int, offset: float) -> void:
	var current := e.frames_offset.y
	var prior: Vector2 = _npc_y_offsets.get(instance_id, Vector2(current, current))
	# 原生换页或换图可以重设 frames_offset，清除效果时保留新值。
	var base := prior.x if current == prior.y else current
	if current != base + offset:
		e.frames_offset.y = base + offset
		e.queue_redraw()
	if offset == 0.0:
		_npc_y_offsets.erase(instance_id)
	else:
		_npc_y_offsets[instance_id] = Vector2(base, base + offset)


func _clear_npc_fx(instance_id: int) -> void:
	var shadow := instance_from_id(_npc_fx[instance_id]) as Sprite2D
	if is_instance_valid(shadow) and not shadow.is_queued_for_deletion():
		shadow.hide()
		shadow.queue_free()
	var e := instance_from_id(instance_id) as MVEvent
	if is_instance_valid(e):
		e.self_modulate = Color.WHITE
		_apply_npc_y(e, instance_id, 0.0)
	else:
		_npc_y_offsets.erase(instance_id)
	_npc_fx.erase(instance_id)


func _add_shadow(anchor: Node2D, offset: Vector2, alpha: float) -> Sprite2D:
	if _shadow_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0.12, 0.035, 0.17))
		gradient.set_color(1, Color(0.12, 0.035, 0.17, 0.0))
		_shadow_texture = GradientTexture2D.new()
		_shadow_texture.gradient = gradient
		_shadow_texture.width = 36
		_shadow_texture.height = 12
		_shadow_texture.fill = GradientTexture2D.FILL_RADIAL
		_shadow_texture.fill_from = Vector2(0.5, 0.5)
		_shadow_texture.fill_to = Vector2(1.0, 0.5)
	var shadow := Sprite2D.new()
	shadow.texture = _shadow_texture
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shadow.z_as_relative = false
	shadow.z_index = -8
	shadow.position = offset
	shadow.self_modulate.a = alpha
	anchor.add_child(shadow)
	return shadow


func _build_stump_shadow() -> void:
	var stump := _event_by_id(STUMP_EVENT)
	if stump == null:
		return
	var toward := Vector2(CENTER - stump.grid).normalized()
	_stump_shadow = _add_shadow(stump, toward * 11.0 - Vector2(0.0, 3.0), 0.28)
	_stump_shadow.rotation = toward.angle()
	_stump_shadow.scale.y = 0.65


func _draw_crack_scorch() -> void:
	var center := cell_px(CRACK_CELL)
	_crack_scorch.draw_polyline(PackedVector2Array([center + Vector2(-8, 3), center, center + Vector2(6, -4)]), Color(0.23, 0.08, 0.29, 0.82), 2.0, true)


func _event_by_id(id: int) -> MVEvent:
	for e in host.events:
		if is_instance_valid(e) and e.event_id == id and not e.erased:
			return e
	return null


static func _has_walk_sprite(c: MVCharacter) -> bool:
	return c.visible and not c.transparent and not c._anim_hidden and c.opacity > 0 and c.character_name != "" and c._tex != null


func _make_ghost(source: MVCharacter, ink: Color, alpha: float) -> Sprite2D:
	var ghost := Sprite2D.new()
	ghost.name = "CorruptionGhost"
	var mat := ShaderMaterial.new()
	mat.shader = XBattlerSprite.body_shader()
	mat.set_shader_parameter("blend", ink)
	ghost.material = mat
	ghost.region_enabled = true
	ghost.region_filter_clip_enabled = true
	ghost.centered = false
	ghost.z_as_relative = false
	ghost.z_index = 1
	ghost.modulate.a = alpha
	_sample_ghost(ghost, source)
	return ghost


static func _sample_ghost(ghost: Sprite2D, source: MVCharacter) -> void:
	ghost.texture = source._tex
	var walk := source._walk
	var size: Vector2 = walk.cell
	var seq: Array = walk.sequence
	var pattern: int = seq[source.pattern % seq.size()]
	var row: int = walk.rows.get(source.direction, 0)
	ghost.region_rect = Rect2(Vector2(walk.origin) + Vector2(pattern * size.x, row * size.y), size)
	ghost.offset = source.frames_shift() - Vector2(size.x / 2.0, size.y + (0.0 if source.is_object() else 6.0))


func _start_dialogue_ghost(id: int) -> void:
	var speaker := _event_by_id(id)
	if speaker == null or not _has_walk_sprite(speaker):
		return
	_dialogue_ghost = _make_ghost(speaker, Color(0.40, 0.23, 0.65), 0.32)
	add_child(_dialogue_ghost)
	_ghost_speaker_id = id
	_ghost_started = _t
	_update_dialogue_ghost()


func _update_dialogue_ghost() -> void:
	var speaker := _event_by_id(_ghost_speaker_id)
	if speaker == null or not _has_walk_sprite(speaker) or not stage3_on():
		_dialogue_ghost.hide()
		return
	_dialogue_ghost.show()
	_sample_ghost(_dialogue_ghost, speaker)
	_dialogue_ghost.position = speaker.position + Vector2(3.0 + sin((_t - _ghost_started) * TAU / 0.25), 0.0)


func _start_mirror_ghost() -> void:
	var source := host.player
	if not is_instance_valid(source) or not _has_walk_sprite(source):
		return
	var mirror := _event_by_id(MIRROR_EVENT)
	if mirror == null or mirror.grid != MIRROR_CELL:
		return
	var ghost := _make_ghost(source, Color(0.26, 0.12, 0.37), 0.44)
	_mirror_ghost = ghost
	add_child(ghost)
	var size := ghost.region_rect.size
	ghost.scale = Vector2.ONE * minf(1.0, minf(30.0 / size.x, 34.0 / size.y))
	ghost.offset = Vector2(-size.x / 2.0, -size.y / 2.0)
	ghost.position = cell_px(MIRROR_CELL) - Vector2(0.0, 3.0)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.6)
	tw.tween_callback(ghost.queue_free)


func _update_bubbles(dt: float) -> void:
	_next_bubble -= dt
	if _next_bubble > 0.0:
		return
	var s4 := _stage4_on() and STAGE4_NPC_FX
	var s3 := _s3_npc_fx and stage3_on()
	_next_bubble = rng.randf_range(42.0, 80.0) if s4 else (rng.randf_range(50.0, 95.0) if s3 else rng.randf_range(60.0, 120.0))
	if not quiet():
		return
	var pool := STAGE4_BUBBLE_EVENTS if s4 else (STAGE3_BUBBLE_EVENTS if s3 else BUBBLE_EVENTS)
	var id: int = pool[rng.randi_range(0, pool.size() - 1)]
	for e in host.events:
		if is_instance_valid(e) and e.event_id == id and not e.erased and e.character_name != "" and host.near_screen(e):
			e.start_balloon(BUBBLE_IDS[rng.randi_range(0, BUBBLE_IDS.size() - 1)])


## 地图上没有事件、窗口、菜单、战斗、别的页面
func quiet() -> bool:
	return not host.busy and not host.cine_hold and not host._menu_open and not host._in_battle and host.transfer_page == null and not host.scene_page_open()


# ---- 氛围小字 ----

func name_glitch_enabled() -> bool:
	return (_stage4_name_glitch() or (_stage3_atmosphere() and STAGE3_NAME_GLITCH)) and fx_on()


func _stage4_name_glitch() -> bool:
	return _stage4_on() and STAGE4_NAME_GLITCH


func name_glitch_seconds() -> float:
	return 0.30 if _stage4_name_glitch() else NAME_GLITCH_SECONDS


func roll_name_glitch(text: String) -> bool:
	var s4 := _stage4_name_glitch()
	return text == "方桌大厅" and name_glitch_enabled() \
		and Time.get_ticks_msec() - _name_glitch_last_ms >= (3 * 60 * 1000 if s4 else NAME_GLITCH_GAP_MS) \
		and _atmosphere_rng.randf() < (0.35 if s4 else NAME_GLITCH_CHANCE)


func start_name_glitch(plate: CanvasItem) -> void:
	if not name_glitch_enabled():
		return
	_name_glitch_last_ms = Time.get_ticks_msec()
	var pool := STAGE4_NAME_GLITCH_LINES if _stage4_name_glitch() else NAME_GLITCH_LINES
	name_glitch_text = pool[_name_glitch_index % pool.size()]
	_name_glitch_index += 1
	_name_glitch_plate = plate
	plate.queue_redraw()


func clear_name_glitch() -> void:
	name_glitch_text = ""
	if is_instance_valid(_name_glitch_plate):
		_name_glitch_plate.queue_redraw()
	_name_glitch_plate = null


func _stage3_ambient() -> bool:
	return _stage3_atmosphere() and STAGE3_AMBIENT


func _stage4_ambient() -> bool:
	return _stage4_on() and STAGE4_AMBIENT


func ambient_gap_ms() -> int:
	if _stage4_ambient():
		return 6 * 60 * 1000
	return STAGE3_AMBIENT_GAP_MS if _stage3_ambient() else AMBIENT_GAP_MS


func ambient_chance() -> float:
	if _stage4_ambient():
		return 0.30
	return STAGE3_AMBIENT_CHANCE if _stage3_ambient() else AMBIENT_CHANCE


func _maybe_ambient() -> void:
	if not fx_on() or Time.get_ticks_msec() - _ambient_last_ms < ambient_gap_ms():
		return
	var roll := (_atmosphere_rng if _stage3_ambient() or _stage4_ambient() else rng).randf()
	if roll >= ambient_chance():
		return
	await get_tree().create_timer(1.5).timeout
	if not is_inside_tree() or is_queued_for_deletion() or not fx_on() or not quiet() \
			or Time.get_ticks_msec() - _ambient_last_ms < ambient_gap_ms() or roll >= ambient_chance():
		return
	show_ambient()


func show_ambient() -> Label:
	_ambient_last_ms = Time.get_ticks_msec()
	_ambient_is_stage4 = _stage4_ambient()
	_ambient_is_stage3 = not _ambient_is_stage4 and _stage3_ambient()
	var pool := STAGE4_AMBIENT_LINES if _ambient_is_stage4 else (AMBIENT_LINES + STAGE3_AMBIENT_LINES if _ambient_is_stage3 else AMBIENT_LINES)
	var text: String = pool[_ambient_index % pool.size()]
	_ambient_index += 1
	if is_instance_valid(_ambient):
		_ambient.hide()
		_ambient.queue_free()
	_ambient = Label.new()
	_ambient.text = text
	_ambient.add_theme_font_override("font", XUI.font())
	_ambient.add_theme_font_size_override("font_size", 22)
	_ambient.add_theme_color_override("font_color", Color(0.72, 0.72, 0.76))
	_ambient.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_ambient.add_theme_constant_override("outline_size", 4)
	_ambient.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ambient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ambient.position = Vector2(0, 640)
	_ambient.size = Vector2(XSkin4A.view_size(host).x, 40)  # 新界面 4A：铺满时按可见宽度居中（关着 1280）
	_ambient.modulate.a = 0.0
	host.ui.add_child(_ambient)
	var tw := _ambient.create_tween()
	tw.tween_property(_ambient, "modulate:a", 1.0, 0.4)
	tw.tween_interval(AMBIENT_SECONDS - 0.8)
	tw.tween_property(_ambient, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_ambient.queue_free)
	return _ambient


# ---- 每帧 ----

func _update_ground_fx(fest: bool) -> void:
	var s3g := _s3_ground()
	var crack_period := STAGE3_CRACK_BREATH if s3g else 6.0
	var crack_alpha := 0.35 + 0.65 * (0.5 + 0.5 * sin(_t * TAU / crack_period))
	_crack_glow.modulate.a = crack_alpha
	_crack_base.visible = not _s4_art_ready
	_crack_glow.visible = not _s4_art_ready
	if _crack3_base != null:
		_crack3_base.visible = s3g and not _s4_art_ready
	if _crack3_glow != null:
		_crack3_glow.visible = s3g and not _s4_art_ready
		if s3g:
			_crack3_glow.modulate.a = crack_alpha
	if _wall_veins_node != null:
		var s3w := _s3_wall_veins()
		_wall_veins_node.visible = s3w and not _s4_art_ready
		if s3w:
			_wall_veins_node.modulate.a = 0.38 + (STAGE3_WALL_ALPHA_MAX - 0.38) * (0.5 + 0.5 * sin(_t * TAU / STAGE3_WALL_BREATH))
			if _gate_vein_node != null:
				_gate_vein_node.visible = not fest
	if is_instance_valid(_crack_scorch):
		_crack_scorch.visible = stage3_on() and not _s4_art_ready


func _process(dt: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	if name_glitch_text != "" and not name_glitch_enabled():
		clear_name_glitch()
	if is_instance_valid(_ambient) and (not fx_on() or (_ambient_is_stage3 and not _stage3_ambient()) or (_ambient_is_stage4 and not _stage4_ambient())):
		_ambient.hide()
		_ambient.queue_free()
		_ambient = null
	_t += dt
	if _s4_applied:
		_refresh_stage4_art()
	var s3g := _s3_ground()
	var fest := XFestLobby.decor() if (_wall_veins_node != null or _decay_light_node != null or _art_backdrop != null) else false
	if not _s4_applied:
		_update_stage3_art(fest)
	_update_ground_fx(fest)
	_update_lighting(dt, fest)
	var moved := false
	for f in floats:
		var target := 0.0
		if not _occupied(f):
			if s3g:
				var near := Vector2(f - CENTER).length() <= STAGE3_FLOAT_NEAR_DIST + 0.001
				target = (11.0 + 2.0 * sin(_t * TAU / STAGE3_CRACK_BREATH + f.x)) if near else (7.0 + 1.5 * sin(_t * TAU / STAGE3_CRACK_BREATH + f.x))
			else:
				target = 6.0 + 1.5 * sin(_t * TAU / 4.0 + f.x)
		var cur: float = _float_lift[f]
		var nv := move_toward(cur, target, dt * (40.0 if target < cur - 2.0 else 3.0))
		if absf(nv - cur) > 0.01:
			_float_lift[f] = nv
			moved = true
	if moved:
		_floats_node.queue_redraw()
	# D268：三阶漩涡吞掉青鳞。调查子开关关闭时沿用二阶调查与青鳞。
	var want_scale := drop_cell() if not (_s3_investigations and stage3_on()) and canglong_dropped() else Vector2i(-1, -1)
	if want_scale != _scale_cell:
		_scale_cell = want_scale
		_scale_node.visible = _scale_cell.x >= 0
	if _scale_cell.x >= 0:
		_scale_node.queue_redraw()
	_update_motes(dt)
	_motes_node.queue_redraw()
	_update_audio(dt)
	_update_tint()
	if is_instance_valid(_stump_shadow):
		var stump := _stump_shadow.get_parent() as MVEvent
		_stump_shadow.visible = stage3_on() and not stump.erased and _has_walk_sprite(stump)
	if is_instance_valid(_dialogue_ghost):
		_update_dialogue_ghost()
	_update_bubbles(dt)


# ---- 追加台词与调查 ----

## 天启篇会话内已说追记表（不写存档）
static func _tq_said(s: XState) -> Array:
	var key := s.get_instance_id()
	if _tq_said_session.size() > 16:
		for k in _tq_said_session.keys():
			if not is_instance_id_valid(k):
				_tq_said_session.erase(k)
	if not _tq_said_session.has(key):
		_tq_said_session[key] = []
	return _tq_said_session[key]


## 这次确认键启动的事件跑完后要不要追加一句（启动前判定：事件在表里、当前页有内容、本存档还没说过；天启篇走会话内去重、不写存档）
func wants_after(e: MVEvent) -> bool:
	var s := XState.current
	if s == null:
		return false
	if not AFTER_LINES.has(e.event_id) and not (_s3 and STAGE3_AFTER_LINES.has(e.event_id)) and not STAGE4_AFTER_LINES.has(e.event_id):
		return false
	return e.command_list().size() > 1 and _after_key(e.event_id, _said(s), _s3 and stage3_active(s)) != ""


func after_event(event_id: int) -> void:
	var s := XState.current
	if s == null or not is_instance_valid(host) or host.map_id != MAP_ID:
		return
	var s3 := _s3 and stage3_active(s)
	if not AFTER_LINES.has(event_id) and (not s3 or not STAGE3_AFTER_LINES.has(event_id)) and not STAGE4_AFTER_LINES.has(event_id):
		return
	var said := _said(s)
	var key := _after_key(event_id, said, s3)
	if key == "":
		return
	var row: Array
	if key.begins_with("s4:"):
		row = STAGE4_AFTER_LINES[event_id]
	elif key.begins_with("s3:"):
		row = STAGE3_AFTER_LINES[event_id]
		if event_id == MIRROR_EVENT:
			_mirror_pending = true
			_start_mirror_ghost()
			await get_tree().create_timer(0.3).timeout
			_mirror_pending = false
			# 剪影期间仍可走动；转场、换档或另开窗口时不抢占新事件。
			if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(host) \
					or host.map_id != MAP_ID or XState.current != s or not stage3_active(s) or not quiet():
				if is_instance_valid(_mirror_ghost):
					_mirror_ghost.hide()
					_mirror_ghost.queue_free()
				return
		elif _s3_npc_fx and STAGE3_GHOST_EVENTS.has(event_id):
			_start_dialogue_ghost(event_id)
	else:
		var custom := XTianqiHallText.corruption_after(s, event_id)
		row = custom if not custom.is_empty() else AFTER_LINES[event_id]
	said.append(key)
	await host.run_command_list(text_list(row[0], row[1], row[2], row[3]))
	if is_instance_valid(_dialogue_ghost):
		_dialogue_ghost.hide()
		_dialogue_ghost.queue_free()
		_dialogue_ghost = null


static func _said(s: XState) -> Array:
	return _tq_said(s) if XTianqi.active(s) else (record(s).said as Array)


func _after_key(id: int, said: Array, s3: bool) -> String:
	var key := str(id)
	var s4_key := "s4:" + key
	if _stage4_on() and STAGE4_NPC_LINES and STAGE4_AFTER_LINES.has(id):
		return s4_key if not said.has(s4_key) else ""
	var old_line := AFTER_LINES.has(id) and not said.has(key)
	var s3_key := "s3:" + key
	if s3:
		if id == MIRROR_EVENT and _s3_mirror and not old_line:
			return s3_key if not _mirror_pending and not said.has(s3_key) else ""
		if (id == STUMP_EVENT and _s3_stump) or (_s3_npc_lines and STAGE3_AFTER_LINES.has(id) and id != MIRROR_EVENT and id != STUMP_EVENT):
			return s3_key if not said.has(s3_key) else ""
	return key if old_line else ""


static func text_list(face: String, idx: int, who: String, text: String) -> Array:
	var list := [{"code": 101, "indent": 0, "parameters": [face, idx, 0, 2, ""]}]
	var lines := text.split("\n")
	for i in lines.size():
		var line := lines[i]
		if i == 0 and who != "":
			line = "\\n<%s>%s" % [who, line]
		list.append({"code": 401, "indent": 0, "parameters": [line]})
	list.append({"code": 0, "indent": 0, "parameters": []})
	return list


## 确认键：玩家脚下是可调查格就显示文字，返回是否处理了
func on_action(cell: Vector2i) -> bool:
	var text := ""
	if cell == CRACK_CELL:
		var s := XState.current
		if s != null and not XTianqi.active(s):
			var r := record(s)
			var count := int(r.get("crack", 0))
			if _stage4_on() and STAGE4_NPC_LINES:
				text = STAGE4_CRACK_TEXT
				r["s4_crack"] = true
			elif _investigations_on() and XConfig.whisper_seen("rift3") and count >= 2 and not bool(r.get("s3_crack", false)):
				text = STAGE3_CRACK_TEXT
				r["s3_crack"] = true
			else:
				text = CRACK_TEXTS[mini(count, 1)]
				r["crack"] = count + 1
		elif s != null:
			var key := s.get_instance_id()
			if _tq_crack_session.size() > 16:
				for k in _tq_crack_session.keys():
					if not is_instance_id_valid(k):
						_tq_crack_session.erase(k)
			var n := int(_tq_crack_session.get(key, 0))
			text = CRACK_TEXTS[mini(n, 1)]
			_tq_crack_session[key] = n + 1
		else:
			text = CRACK_TEXTS[0]
	else:
		text = _prop_investigation_text(cell)
	if text == "":
		return false
	await host.run_command_list(text_list("", 0, "", text))
	return true


func is_investigation(cell: Vector2i) -> bool:
	return cell == CRACK_CELL or _prop_investigation_text(cell) != ""


func _prop_investigation_text(cell: Vector2i) -> String:
	if _investigations_on():
		if cell == STAGE3_INVEST_CELL:
			return STAGE3_WALL_TEXT
		if cell == FIXED_FLOAT_S3 and floats.has(FIXED_FLOAT_S3):
			return STAGE3_FLOAT_TEXT
		# 三阶改查东侧浮砖。西侧固定砖仅保留原地面演出。
		return ""
	if cell == FIXED_FLOAT and floats.has(FIXED_FLOAT):
		return FLOAT_TEXT
	if _scale_cell.x >= 0 and cell == _scale_cell:
		return SCALE_TEXT
	return ""


func _investigations_on() -> bool:
	return _s3_investigations and stage3_active()
