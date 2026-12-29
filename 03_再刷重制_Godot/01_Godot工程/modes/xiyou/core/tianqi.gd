class_name XTianqi
extends RefCounted
## 天启篇第一批：新开局（Kyo 2026-11-10「目前的入口就是天启篇」，按数值重构方案第五～七节）。
## 新游戏 → 选存档位 → 选难度（五档，证道暂锁）→ 随机阵容（5 人、无限重抽，第一个是 1 号位）→ 方桌大厅 → 引路人问道号。
## 原版开局 Map001（存档位、难度、名字、天道使者规则）→ Map002（选英雄、初始化）→ Map221（教派）整段跳过，
## 它们留下的状态由 opening_commands 拼成一份事件指令，在大厅里用原版事件解释器一次跑完（顺序照原版），
## 跑完再由 Map004 EV020 的首次到达自动事件存档并按难度学被动，与原版相同。
##
## 规则版本记在存档 flags["tianqi"]（rules／difficulty／lineup）。新规则只认 active(s)：原版开局建的档、测试直接建的状态都不受影响，
## 还原期的原版对照照旧。
##
## 本批不动数值：五档先各借一档原版难度（legacy，寻常＝简单 … 证道＝天灾）跑原版的难度分支，难度被动、天道诅咒等留到数值批按新难度表重做。
## 删掉的东西：开局对话与选择、教派（2301／2302 不再设）、宝宝路线（五档里没有）、伙伴号角里德（招募改通关抽角色，下一批）、羁绊（XBonds.enabled）。

## 开关（O-260）：true＝新游戏走天启篇开局；false＝回到原版 Map001 开局。
static var ENABLED := true
## 发行开关（O-307）：Kyo 11-11「新整包只有天启篇的标题和载入界面，完整天启篇内容以后单独更新」。
## false＝发行构建（ReleaseEntry.is_release）里新游戏走原版开局，天启篇规则（都只认存档里的天启篇标记）一条都不生效；
## 开发版、测试照 ENABLED。天启篇做完发补丁把它改成 true 即开放。
## 启封独立包（T989）反过来：发行构建里就是开着的。西游版恒为 false。
static var RELEASE_OPEN := ReleaseEntry.is_qifeng()
## 证道一命通关：Kyo 平衡好之前不开放（数值重构方案第五节），选难度页显示锁定。
static var ZHENGDAO_OPEN := false
## 本机开证道（事项 117，Kyo 11-29「要，只在本机开」）：开发构建里 user://modes/xiyou/zhengdao_unlock 这个文件在就当证道已开放
## （照测试模式解锁文件：user:// 在工程外，不进 Git、不进导出包；内容随意）。发行构建（ReleaseEntry.is_release）一律不读；
## 测试改了存档目录（XSave.dir_override）或截图模式也不读，免得 Kyo 本机的文件带偏专项。只管选难度页的锁，
## 五条悟「最强之名」的认哪档难度照旧看 ZHENGDAO_OPEN（公共规则不因本机文件变）。删掉这个文件就回到锁定。
const LOCAL_ZHENGDAO_PATH := "user://modes/xiyou/zhengdao_unlock"
## 测试用：非空时替代上面的路径
static var local_zhengdao_override := ""
## 本机开局自选角色（方案 A，沿用事项 117 证道开关模式；未来任何发行版硬隔离禁用）：
## 必须同时满足：
##   1) 构建硬闸门 _free_pick_build_allowed()：非发行构建（not ReleaseEntry.is_release()，即 OS.is_debug_build() 为真且非模拟发行）
##      且不含三大发行预设的 custom_features="tianqi_release"（not OS.has_feature("tianqi_release")）。
##      三大平台发行预设均用 --export-release 导出且带 tianqi_release，未来天启篇正式开放后仍恒为 false，反编译或手建文件均无效。
##   2) 非测试／非截图隔离（复用 _local_allowed，避免本机工作树跑专项或截图被本机开关影响）。
##   3) 本机开关文件存在：user://modes/xiyou/free_pick_unlock（位于工程外、不入 Git、不进 .pck；删掉即随时还原关闭）。
## 自选严格遵守当前难度候选池（pool）、超强者上限（super_cap）及助力位规则（lineup_ok），不放宽 XItemMarks.enforce_party。
const LOCAL_FREE_PICK_PATH := "user://modes/xiyou/free_pick_unlock"
## 测试用：非空时替代上面的路径（仍受 _free_pick_build_allowed 硬拦，模拟发行或 tianqi_release 必返 false）
static var local_free_pick_override := ""
## 测试用：模拟发行预设的 custom_features="tianqi_release"（true 时 _free_pick_build_allowed 恒为 false）
static var simulate_release_feature := false

const RULES_VERSION := 1
const HALL_MAP := 4
const HALL_POS := Vector3i(14, 23, 8)  # 原版 Map002／Map221 进大厅的场所移动（x, y, 朝向）
const LINEUP_SIZE := 5
## 上场 4 人＋1 个助力位（出战栏第 5 格，下标 4）
const FIGHTERS := 4
const HELPER_SLOT := 4
const GUIDE_NAME := "小小鱼"
const BADGE_DIR := "res://modes/xiyou/ui/tianqi/"

## 五档难度（数值重构方案第五、六节；D265 起不再设弱者人数下限，五档 min_weak 均为 0）。
## legacy：第一、二批借用的原版难度（Vitsuno 难度号，2 简单 3 普通 4 困难 5 地狱 6 天灾）；第三批起只在 UNIFIED_LEGACY＝false 时用。
## super_cap（同一场上阵的超强者上限）、min_weak（D265 起五档均为 0，不再限制）、候选池的档位：第三批起只认数值表
## （XTianqiBalance，balance_table.json），difficulty() 把它们并进来，这里不再写一份。
const DIFFICULTIES := [
	{"key": "xunchang", "name": "寻常", "desc": "初入高塔，熟悉玩法", "legacy": 2, "badge": "01_xunchang.png"},
	{"key": "jianxian", "name": "艰险", "desc": "标准体验", "legacy": 3, "badge": "02_jianxian.png"},
	{"key": "jiusi", "name": "九死", "desc": "需要搭配与养成", "legacy": 4, "badge": "03_jiusi.png"},
	{"key": "lianyu", "name": "炼狱", "desc": "敌人大幅强化，可上阵更多超强者", "legacy": 5, "badge": "04_lianyu.png"},
	{"key": "zhengdao", "name": "证道", "desc": "一命通关，全灭即抹除存档", "legacy": 6, "badge": "05_zhengdao.png"},
]
## 第三批（XTianqiCombat）：五档在数值上都按「艰险」跑，艰险借原版普通（3）。开关（O-278，与 XTianqiCombat.ENABLED 一起）：
## true＝开局一律走原版普通难度分支，难度差别只来自数值表（敌人血量、攻击等）；false＝回到第二批，各档借各自的原版难度。
static var UNIFIED_LEGACY := true
const NUMERIC_LEGACY := 3

## 开关（O-267）：true＝天启篇存档只能在大厅通关抽角色，号角拿不到、商店不卖，事件和别的入口不再让新角色入队；
## false＝照原版（号角、招募事件照旧）。
static var NO_RECRUIT := true
## 开关（O-279）：true＝天启篇存档不学一线生机 6212、天道注视 6213（公共事件 1330 整段不做；Kyo 11-08 数值重构「删掉一线生机和天道注视」）；
## false＝照原版。
static var NO_HEAVEN_GAZE := true
## 开关（O-268）：true＝战斗中多一条「换人」指令，和助力位互换（用掉这次行动）；false＝不能换
static var SWAP_IN_BATTLE := true
## 开关（O-281，审查 78 P3-1）：true＝换上来的助力位补开战初始化（初始 TP、预热、开战状态标签、种族本场数据）；
## false＝照第二批，换上来什么都不补
static var SWAP_INIT := true
## 开关（O-513，全弱者证道 D57／D76／D77）：true＝助力位只有数值表 roster.helper_super 为真的难度（证道）能放超强者；
## 整队页放人和两格互换、读档／进图清理（enforce_party）、随机阵容、战斗中换人都按「上场前 4 格超强者 ≤ super_cap、
## 助力位是超强者时本档要 helper_super」整栏校验；证道随机阵容最多 super_cap＋1 个超强者（多的那个在第 5 位）；
## 证道旧档上场多出的超强者先挪进助力位。false＝照旧：助力位任何难度都能放超强者，整队页只查被放进去的那个人，
## 随机阵容最多 super_cap 个。（上限 0/0/1/2/2 是数值表的数，不归这个开关）
static var HELPER_RULES := true
## 开关（Kyo 11-11「关」；四线异化 v0.8 第 2.3 节）：true＝天启篇存档不出原版的 1% 异化遭遇（XAlienBattle.setup_encounter），
## 异化只走天启篇自己的按段异化和各线预设，免得同一只怪生命加成叠两次；false＝照原版。西游档、发行版不受影响。
static var NO_LEGACY_ALIEN := true
## 开关（同上）：true＝天启篇存档里怪物不变「【神话】」（EliteEnemy：能力 ×3.5、经验金钱 ×1.2、掉率 ×5、放大偏色）；
## 照原版照样掷一次（随机流不变），掷中了也当普通怪。false＝照原版。
static var NO_MYTH := true
## 开关（O-449）：true＝装备重铸、锁词条重铸、异化词条兜底和重抽、通关抽角色候选的随机由存档种子派生
## （存档种子＋对象标识＋该对象随存档的次数，见 save_roll），先存档再掷、读档再掷结果相同；false＝回到全局随机（可读档重掷）
static var SEED_FROM_SAVE := true


## ---- 随机门面搬家后的同名转发（cc/save-rng-facade R1）：实现在 XTianqiRandom（core/tianqi_random.gd），派生字符串一字未改。
## 保留一个发行版本后删；新代码直接调 XTianqiRandom。开关 SEED_FROM_SAVE 仍在上面（O-449）。
static func save_stream(s: XState, key: String) -> XRandomStream:
	return XTianqiRandom.save_stream(s, key)


static func save_roll(s: XState, key: String) -> Callable:
	return XTianqiRandom.save_roll(s, key)


static func seeds_on(s: XState) -> bool:
	return XTianqiRandom.seeds_on(s)


static func has_seed_id(item) -> bool:
	return XTianqiRandom.has_seed_id(item)


static func on_register(s: XState, item: Dictionary, source := "") -> void:
	XTianqiRandom.on_register(s, item, source)


static func before_renumber(s: XState, item: Dictionary) -> void:
	XTianqiRandom.before_renumber(s, item)


static func all_gear(s: XState) -> Array:
	return XTianqiRandom.all_gear(s)


static func assign_all(s: XState) -> void:
	XTianqiRandom.assign_all(s)


static func seed_id(s: XState, item: Dictionary) -> String:
	return XTianqiRandom.seed_id(s, item)


static func item_roll(s: XState, item: Dictionary, domain: String) -> Callable:
	return XTianqiRandom.item_roll(s, item, domain)


## 通关抽角色（数值重构方案「招募改成通关抽角色」，Kyo 11-08 定的表）：每通关 5 层一次，最多 6 次。
## 每档 6 行，依次是第 1～6 次：[档位, 几选一]；几选一为 0＝自选（档位内本局还没有的全部）。不能重抽。
const DRAW_EVERY := 5
const DRAW_MAX := 6
const _W := ["弱者"]
const _S := ["强者"]
const _U := ["超强者"]
const _WS := ["弱者", "强者"]
const _SU := ["强者", "超强者"]
const _ALL := ["弱者", "强者", "超强者"]
const DRAW_TABLE := {
	"xunchang": [[_W, 1], [_W, 1], [_W, 1], [_WS, 1], [_S, 1], [_WS, 0]],
	"jianxian": [[_W, 1], [_W, 2], [_WS, 2], [_S, 2], [_S, 3], [_WS, 0]],
	"jiusi": [[_W, 2], [_WS, 2], [_S, 3], [_SU, 3], [_U, 3], [_ALL, 0]],
	"lianyu": [[_W, 3], [_WS, 3], [_S, 3], [_SU, 5], [_U, 5], [_ALL, 0]],
	"zhengdao": [[_W, 5], [_WS, 5], [_S, 5], [_U, 5], [_ALL, 0], [_ALL, 0]],
}
## T830-C5（D467）：开局 5 人与第 20 层混合通关抽先按权重抽档位、再在档内均匀抽人（高难度更容易见到超强者）；
## false（或掉率重设计总开关 XTianqiDrop.REDESIGN_V10 关）＝按人头均匀抽
static var CHAR_WEIGHTED_V10 := true
## 开局每一格的档位权重 [弱者, 强者, 超强者]；超强者到上限后，剩下的格子按弱、强的比例抽
const LINEUP_WEIGHTS := {
	"xunchang": [60, 40, 0], "jianxian": [52, 48, 0], "jiusi": [46, 42, 12], "lianyu": [38, 44, 18], "zhengdao": [30, 46, 24],
}
## 第 20 层（第 4 次，从 0 数是 3）混合档位的权重：弱＋强、强＋超强；其余各次照旧按人头均匀
const MIX_DRAW_INDEX := 3
const MIX_WEIGHTS := {"弱者": {"弱者": 55, "强者": 45}, "强者": {"强者": 65, "超强者": 35}}
## T847（掉率重设计 v1.0 4.2 第 4 条）：开局赠礼按难度发，寻常／艰险没有。每档 [配方号, …]、肝帝积分抽奖券张数（原版 Map001 困难／地狱／天灾那三档的东西）。
## false＝不发。只在 UNIFIED_LEGACY 下发（关掉时各档借原版难度分支，原版自己会给）
static var OPENING_GIFT_V10 := true
const OPENING_GIFTS := {"jiusi": [[1395], 50], "lianyu": [[1395, 1396], 80], "zhengdao": [[1395, 1396, 1397], 100]}
const OPENING_TICKET := 1639
const OPENING_GIFT_LINE := "往上的路不好走，抽奖秘本和肝帝积分券先收着。秘本得从一星起按顺序用。"
## 抽角色、开局阵容入队时为真（NO_RECRUIT 下只有这两处能让新角色入队）
static var _joining := false

## 开局要在大厅里跑的指令（start_new_game 放进来，地图场景 take_pending 取走）；不存档。
static var _pending: Array = []


static func difficulty(key: String) -> Dictionary:
	for d in DIFFICULTIES:
		if d.key == key:
			var out: Dictionary = d.duplicate()
			var row := XTianqiBalance.difficulty(key)
			out["super_cap"] = int(row.get("super_cap", 0))
			out["min_weak"] = int(row.get("min_weak", 0))
			out["helper_super"] = bool(row.get("helper_super", false))
			out["secret_cap_bonus"] = int(row.get("secret_cap_bonus", 0))
			out["pool"] = row.get("pool", [])
			return out
	return {}


## 开局借的原版难度号：UNIFIED_LEGACY 下五档都是 NUMERIC_LEGACY（普通）
static func legacy_of(key: String) -> int:
	return NUMERIC_LEGACY if UNIFIED_LEGACY else int(difficulty(key).get("legacy", NUMERIC_LEGACY))


static func locked(key: String) -> bool:
	return key == "zhengdao" and not zhengdao_open()


## 证道开放了没有：公共开关，或（开发构建、没改存档目录）本机有 zhengdao_unlock 文件
static func zhengdao_open() -> bool:
	return ZHENGDAO_OPEN or local_zhengdao()


static func local_zhengdao() -> bool:
	if ReleaseEntry.is_release():
		return false
	if local_zhengdao_override != "":
		return FileAccess.file_exists(local_zhengdao_override)
	if not _local_allowed(XSave.dir_override, XConfig.screenshot_mode(), _test_scene()):
		return false
	return FileAccess.file_exists(LOCAL_ZHENGDAO_PATH)


## 本机开局自选的构建硬闸门（方案 A）：非发行构建且不含三大发行预设的 tianqi_release 特性。
static func _free_pick_build_allowed() -> bool:
	return not ReleaseEntry.is_release() \
		and not simulate_release_feature \
		and not OS.has_feature("tianqi_release")


## 本机开局自选角色是否开启：构建硬闸门＋非测试／非截图隔离＋本机开关文件存在。
## 发行构建中恒为 false，即使手动建文件或改存档也完全无效。
static func local_free_pick() -> bool:
	if not _free_pick_build_allowed():
		return false
	if local_free_pick_override != "":
		return FileAccess.file_exists(local_free_pick_override)
	if not _local_allowed(XSave.dir_override, XConfig.screenshot_mode(), _test_scene()):
		return false
	var frame := Engine.get_process_frames()  # 选了占位角色的档，战斗里一帧会问很多次（T937）：同一帧只看一次盘
	if _free_pick_seen[0] != frame:
		_free_pick_seen = [frame, FileAccess.file_exists(LOCAL_FREE_PICK_PATH)]
	return _free_pick_seen[1]


static var _free_pick_seen := [-1, false]


## 读不读真实的本机文件：测试改了存档目录、截图模式、主场景是 res://tests/ 下的专项，一律不读（Kyo 本机所有工作树共用同一个 user 目录）
static func _local_allowed(dir_override: String, screenshot: bool, test_scene: bool) -> bool:
	return dir_override == "" and not screenshot and not test_scene


## 这次启动的主场景是不是专项（并行测试、单跑都把 res://tests/….tscn 放在命令行上）
static func _test_scene() -> bool:
	for a in OS.get_cmdline_args():
		if str(a).begins_with("res://tests/"):
			return true
	return false


static func badge_path(d: Dictionary) -> String:
	return BADGE_DIR + str(d.get("badge", ""))


## 这份存档按天启篇规则（新开局建的档）
## 「新的游戏」走不走天启篇开局：ENABLED 且（不是发行构建或发行已开放）
static func new_game_enabled() -> bool:
	return ENABLED and (RELEASE_OPEN or not ReleaseEntry.is_release())


static func active(s: XState) -> bool:
	return s != null and s.flags.get("tianqi") is Dictionary and int(s.flags.tianqi.get("rules", 0)) >= 1


## 这一档不出原版 1% 异化遭遇
static func legacy_alien_off(s: XState) -> bool:
	return NO_LEGACY_ALIEN and active(s)


## 这一档不出「神话」：掷中了也改回普通怪（能力值、经验、金钱、掉率、图像都按普通算），回满
static func strip_myth(e: XEnemy, s: XState) -> void:
	if not NO_MYTH or not active(s) or e == null or not e.elite:
		return
	e.elite = false
	e.elite_hue = 0.0
	e.refresh_passive()
	e.recover_all()


static func difficulty_of(s: XState) -> Dictionary:
	return difficulty(str(s.flags.tianqi.get("difficulty", ""))) if active(s) else {}


## 本档同一场能上阵的超强者人数（不是天启篇存档返回 -1＝照原版规则）
static func super_cap(s: XState) -> int:
	var d := difficulty_of(s)
	return int(d.super_cap) if not d.is_empty() else -1


## 本档助力位能不能放超强者（D57：只有数值表 helper_super 为真的档，即证道）；HELPER_RULES 关掉时照旧都能放。不是天启篇存档返回 true（不管）
static func helper_super_ok(s: XState) -> bool:
	return not active(s) or helper_super_key(str(s.flags.tianqi.get("difficulty", "")))


static func helper_super_key(key: String) -> bool:
	return not HELPER_RULES or bool(difficulty(key).get("helper_super", false))


## 随机阵容最多几个超强者：上场上限，助力位能放超强者的档再加 1（D76：证道 2＋1）；HELPER_RULES 关掉时只算上场上限
static func lineup_super_max(key: String) -> int:
	var d := difficulty(key)
	return int(d.get("super_cap", 0)) + (1 if HELPER_RULES and bool(d.get("helper_super", false)) else 0)


# ---- 随机阵容 ----

## 能抽到的角色：有名字、分了档（XTier）、没停用（导入角色 143～145、157、160 等）。
## 候选池按数值表本档的 pool：寻常、艰险只出弱者和强者，九死起全部。
static func pool(key: String) -> Dictionary:
	var d := difficulty(key)
	var allowed: Array = d.get("pool", [])
	var out := {XTier.WEAK: [], XTier.STRONG: [], XTier.SUPER: []}
	for tier in out:
		if not allowed.has(tier):
			continue
		for id in XTianqiSkills.ids(tier, true):
			if not _disabled(id):
				out[tier].append(id)
	return out


## 候选池里停用的角色；五条悟只看最强之名解锁没有（开新局时当前存档还不是天启篇，XGojo.hidden 不作数）
static func _disabled(id: int) -> bool:
	if id == XImportedBalance.CANGLONG and not XImportedBalance.CANGLONG_TIANQI:
		return true  # T815（D428）：苍龙破晓招式未改写，暂移出启封抽取池与随机阵容；放回只改 XImportedBalance.CANGLONG_TIANQI = true
	if id == XImportedBalance.XUFENG and not XImportedBalance.XUFENG_TIANQI:
		return true  # T411：徐凤年天启篇技能卡未接线前不进候选池
	if id == XImportedBalance.RIMURU and not XImportedBalance.RIMURU_TIANQI:
		return true  # T708：利姆露天启篇双保险隔离（开新局抽阵容时 XState.current 尚未切入天启篇）
	if id == XTianqiReid.ACTOR:
		return XTianqiReid.pool_locked()  # T915：同五条悟，开新局时只看开放了没有
	if XTianqiFukong.owns_actor(id):
		return not XTianqiPlaceholders.formally_unlocked(id)  # T922：芙空、咩咩子同上
	return XGojo.locked(id) if id == XGojo.ACTOR else XImportedBalance.is_disabled_actor(id)


## 抽一次阵容（D265：不再设弱者人数下限）：从本档候选池抽满 5 人（超强者不超过本难度上限；CHAR_WEIGHTED_V10 开着先抽档位，关着按人头均匀），最后打乱顺序（第一个是 1 号位）。
static func roll_lineup(key: String, rng: RandomNumberGenerator) -> Array:
	var d := difficulty(key)
	var p := pool(key)
	var picked := []
	var supers := 0
	var max_supers := lineup_super_max(key)
	var rest: Array = []
	if char_weighted() and LINEUP_WEIGHTS.has(key):
		picked = _weighted_lineup(p, LINEUP_WEIGHTS[key], max_supers, rng)
	else:
		rest = p[XTier.WEAK] + p[XTier.STRONG] + p[XTier.SUPER]
		_shuffle(rest, rng)
	for id in rest:
		if picked.size() >= LINEUP_SIZE:
			break
		if XTianqiSkills.is_super(id, true):
			if supers >= max_supers:
				continue
			supers += 1
		picked.append(id)
	_shuffle(picked, rng)
	if HELPER_RULES:
		_seat_lineup(picked, int(d.get("super_cap", 0)), helper_super_key(key), rng)
	return picked


static func char_weighted() -> bool:
	return CHAR_WEIGHTED_V10 and XTianqiDrop.REDESIGN_V10


static func _weighted_lineup(p: Dictionary, w: Array, max_supers: int, rng: RandomNumberGenerator) -> Array:
	var by := {XTier.WEAK: p[XTier.WEAK].duplicate(), XTier.STRONG: p[XTier.STRONG].duplicate(), XTier.SUPER: p[XTier.SUPER].duplicate()}
	var weights := {XTier.WEAK: int(w[0]), XTier.STRONG: int(w[1]), XTier.SUPER: int(w[2])}
	var out := []
	while out.size() < LINEUP_SIZE:
		if out.filter(func(id): return XTianqiSkills.is_super(id, true)).size() >= max_supers:
			weights[XTier.SUPER] = 0
		var id := _weighted_take(by, weights, rng)
		if id <= 0:
			break
		out.append(id)
	return out


## 先按权重抽一个还有人的档位，再从里面均匀拿走一个；都没人了返回 0
static func _weighted_take(by: Dictionary, weights: Dictionary, rng: RandomNumberGenerator) -> int:
	var have := by.keys().filter(func(t): return int(weights.get(t, 0)) > 0 and not by[t].is_empty())
	if have.is_empty():
		return 0
	var r := rng.randi_range(1, have.reduce(func(sum, t): return sum + int(weights[t]), 0))
	for t in have:
		r -= int(weights[t])
		if r <= 0:
			return int(by[t].pop_at(rng.randi_range(0, by[t].size() - 1)))
	return 0


## 第 n 次（从 0 数）通关抽、档位 tiers 用的混合权重；不是第 20 层的混合抽返回 {}（均匀）
static func mix_weights(n: int, tiers: Array) -> Dictionary:
	if not char_weighted() or n != MIX_DRAW_INDEX or tiers.size() != 2:
		return {}
	var w: Dictionary = MIX_WEIGHTS.get(tiers[0], {})
	return w if w.has(tiers[1]) else {}


## 打乱后再排一次位（D57／D76）：第 5 个（助力位）是超强者而本档不许 → 和前 4 个里随机一个非超强者对调；
## 前 4 个超强者超过上限（证道抽到 3 个）→ 前 4 个里随机一个超强者和第 5 个（非超强者）对调。1 号位是调完后的第一个。
## 不用调时不再取随机数（同种子的老结果不变）。
static func _seat_lineup(a: Array, cap: int, helper_ok: bool, rng: RandomNumberGenerator) -> void:
	if a.size() != LINEUP_SIZE:
		return
	var front := range(FIGHTERS)
	var sup := front.filter(func(i): return XTianqiSkills.is_super(a[i], true))
	var plain := front.filter(func(i): return not XTianqiSkills.is_super(a[i], true))
	var h_super := XTianqiSkills.is_super(a[HELPER_SLOT], true)
	var j := -1
	if h_super and not helper_ok and not plain.is_empty():
		j = plain[rng.randi_range(0, plain.size() - 1)]
	elif not h_super and sup.size() > cap:
		j = sup[rng.randi_range(0, sup.size() - 1)]
	if j >= 0:
		var t = a[j]
		a[j] = a[HELPER_SLOT]
		a[HELPER_SLOT] = t


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## 阵容是否合法（选定时再查一次；D265：不再限制弱者人数）
static func lineup_ok(key: String, lineup: Array) -> bool:
	var d := difficulty(key)
	if d.is_empty() or lineup.size() != LINEUP_SIZE:
		return false
	var p := pool(key)
	_add_local_picks(p, d)
	var all: Array = p[XTier.WEAK] + p[XTier.STRONG] + p[XTier.SUPER]
	var seen := {}
	var supers := 0
	for id in lineup:
		if not all.has(int(id)) or seen.has(int(id)):
			return false
		seen[int(id)] = true
		supers += 1 if XTianqiSkills.is_super(id, true) else 0
	if not HELPER_RULES:
		return supers <= int(d.super_cap)
	# D57／D76：总数 ≤ 上限（证道 ＋1）；前 4 个（上场）≤ super_cap；第 5 个（助力位）是超强者时本档要许可
	var front := lineup.slice(0, FIGHTERS).filter(func(id): return XTianqiSkills.is_super(id, true)).size()
	var helper_bad := XTianqiSkills.is_super(lineup[HELPER_SLOT], true) and not helper_super_key(key)
	return supers <= lineup_super_max(key) and front <= int(d.super_cap) and not helper_bad


## 本机开发自选候选池：闸门关闭时返回空表；开启时严格按当前难度候选池 pool(key)（不放宽难度池与超强者限制），
## 另加本机自选放开的占位角色（T937，跟随本档出不出超强者）。随机阵容、抽角色用的 pool(key) 里没有他们。
static func free_pick_pool(key: String) -> Dictionary:
	if not local_free_pick():
		return {}
	var p := pool(key)
	_add_local_picks(p, difficulty(key))
	return p


## 把本机自选放开的占位角色加进候选池 p（pool() 新建的表，可以直接改）；闸门关着不动
static func _add_local_picks(p: Dictionary, d: Dictionary) -> void:
	if not d.get("pool", []).has(XTier.SUPER) or not local_free_pick():
		return
	for id in XTianqiPlaceholders.LOCAL_PICK:
		if XTianqiPlaceholders.unlocked(id) and not p[XTier.SUPER].has(id):
			p[XTier.SUPER].append(id)


## 读档挪走停用角色后（XImportedBalance.migrate_party）：前排 4 格全空、助力位还有人，就让他顶到前排第一格。
## 助力位也空的不管，走那边原有的兜底。只看出战栏，不看 flags（读档途中 flags 还没读）
static func promote_helper(s: XState) -> void:
	if s.battle_slots.size() <= HELPER_SLOT or s.battle_slots.slice(0, HELPER_SLOT).any(func(id): return int(id) > 0):
		return
	var id := int(s.battle_slots[HELPER_SLOT])
	s.set_battle_slot(HELPER_SLOT, 0)
	if id > 0 and s.party.has(id):
		s.set_battle_slot(0, id)


# ---- 开新档 ----

## 建新局并把开局指令放进待跑：存档位 slot（1～10）、难度 key、阵容 lineup（第一个是 1 号位）。
## 之后切到地图场景，地图场景在大厅里先跑完这份指令再放玩家走。
static func start_new_game(slot: int, key: String, lineup: Array) -> XState:
	var s := XState.new_game_blank(true)
	s.map_id = HALL_MAP
	s.x = HALL_POS.x
	s.y = HALL_POS.y
	s.direction = HALL_POS.z
	s.flags["tianqi"] = {"rules": RULES_VERSION, "difficulty": key, "lineup": lineup.map(func(v): return int(v))}
	XTextFix.sync_mode()  # D126：天启篇档的去西游化文字口径（tianqi_dict），状态已是当前档时重读表
	XTianqiNoDiffPassive.mark_new_game(s)  # 开局不发难度被动：记迁移标记，关开关读档能补回（O-421）
	XTianqiGojoTrial.mark_table(s)  # 五条悟两阶进阶：新档一开始就记进阶表版本，读档不当旧四阶折半
	_pending = opening_commands(slot, key, lineup)
	XTianqiRandom.assign_all(s)  # 装备随机身份（XTianqiRandom.seed_id）
	return s


## 地图场景开图后取一次（没有为空）
static func take_pending() -> Array:
	var out := _pending
	_pending = []
	return out


static func has_pending() -> bool:
	return not _pending.is_empty()


## 原版开局三张图留下的状态，按原版顺序拼成事件指令（对话、选项、场所移动、教派、号角不要）。
static func opening_commands(slot: int, key: String, lineup: Array) -> Array:
	var legacy := legacy_of(key)
	var c := []
	# Map001 EV1：新存档、Hand、存档位、西游模式与其清零的变量
	c.append(_script("$gameParty.DCultyL1 = true;"))
	c.append(_sw(166, true))
	c.append(_sw(18, true))
	c.append(_sw(161 + slot - 1 if slot <= 5 else 276 + slot - 6, true))
	for i in range(1, 9):
		c.append(_script("$gameParty.DCultyL%d = %s;" % [i, "true" if i == 1 else "false"]))
	c.append(_sw(682, true))
	for v in [1496, 1497, 1491, 1547, 1552, 1553, 1554, 1555, 1556]:
		c.append(_var(v, 0))
	# 天道使者的规则（技能等级上限 8、抽奖被动上限 5、禁矿工装备、天道枷锁、高难度）：数值批再定，先照原版
	c.append(_var(8, 8))
	c.append(_var(9, 5))
	c.append(_var(12, 1))
	c.append(_var(13, 1))
	c.append(_var(14, 1))
	c.append_array(_legacy_difficulty(legacy))
	var lottery := int(XTianqiBalance.route(key).get("lottery_cap", 0)) if XTianqiTrim.ROUTE_TABLE else 0
	if lottery > 0:
		c.append(_var(9, lottery))  # 抽奖被动上限按吸收的旧路线（O-412；_legacy_difficulty 之后写，盖过借来的难度加的数）
	# Map002 EV2 第 1 页：预掷池、阎王剧情做完
	c.append_array(_lines([
		"",
		"$gameParty.RomGet = $gameParty.RomGet || [];",
		"$gameParty.RomGetNum = $gameParty.RomGetNum || 0;",
		"if($gameParty.RomGet.length < 35 ){",
		"for(var i = 0;i < 35;i++){",
		"$gameParty.RomGet[i] = Math.floor(Math.random() * 9999) + 1;",
		"};",
		"$gameParty.RomGetNum = 0;",
		"};"]))
	for id in [2, 683, 3, 4, 5, 6]:
		c.append(_sw(id, true))
	# Map002 EV2 第 4 页：入队（随机阵容取代所选英雄与修、罗琳、美娜）、初始化
	c.append(_sw(15, true))
	for id in lineup:
		c.append({"code": 129, "indent": 0, "parameters": [int(id), 0, false]})
	for ce in [50, 407, 408, 409, 812, 822, 1097]:
		c.append({"code": 117, "indent": 0, "parameters": [ce]})
	c.append(_sw(14, true))
	c.append(_sw(2224, false))
	c.append(_var(20, 1))
	for v in [1191, 1192, 1193, 1194, 1195]:
		c.append(_rand(v, -900, 900))
	c.append(_rand(1196, 1, 5))
	for v in [1241, 1242, 1243, 1244, 1245]:
		c.append(_rand(v, -8000, 8000))
	c.append(_rand(1246, 1, 5))
	c.append(_rand(1247, 0, 5))
	# 原版这里进教派选择（Map221），雕像给指路灯与难度修正后进大厅；教派删了，物品照给
	c.append(_item(4, 1))
	c.append(_item(2896, 1))
	c.append_array(_opening_gift(key))
	c.append_array(XTianqiSect.opening_commands())  # 大厅两位使者撤了：他们送的副本协会控制器、牛马关指路灯改开局给（XTianqiSect 包甲）
	for ce in [839, 1319, 1322, 1328]:
		c.append({"code": 117, "indent": 0, "parameters": [ce]})
	# 原版开局英雄在大厅 EV020 学「万众一心」「SupperStar」，天启篇给 1 号位
	if not lineup.is_empty():
		for sid in [2571, 2786]:
			c.append({"code": 318, "indent": 0, "parameters": [0, int(lineup[0]), 0, sid]})
	# 引路人问道号（原版 Map001 的名字，存在 $gamePlayer.SaveActorName，称号牌上显示）
	c.append_array(_say("你终于来了。这里是方桌大厅，往后每一次出发，都从这里开始。"))
	c.append_array(_say("在出发之前……该怎么称呼你？"))
	c.append(_script("$gamePlayer.SaveActorName = prompt(\"请输入你的名字\",\"\");"))
	c.append_array(_say("记住了。去吧，塔就在前面。"))
	c.append({"code": 0, "indent": 0, "parameters": []})
	return c


static func _opening_gift(key: String) -> Array:
	if not (OPENING_GIFT_V10 and UNIFIED_LEGACY and OPENING_GIFTS.has(key)):
		return []
	var c := []
	for id in OPENING_GIFTS[key][0]:
		c.append(_item(int(id), 1))
	c.append(_item(OPENING_TICKET, int(OPENING_GIFTS[key][1])))
	c.append_array(_say(OPENING_GIFT_LINE))
	return c


## Map001 选难度的五个分支（宝宝分支不用），去掉提示文字
static func _legacy_difficulty(legacy: int) -> Array:
	var c := []
	c.append({"code": 356, "indent": 0, "parameters": ["Difficulty SetID %d" % legacy]})
	for i in range(1, 9):
		c.append(_script("$gameParty.DCultyL%d = %s;" % [i, "true" if i == legacy else "false"]))
	match legacy:
		2:
			c.append(_sw(2492, true))
			c.append(_var(1491, 1))
			c.append(_item(1639, 100))
			c.append(_item(2530, 150))
			c.append_array(_learn_all(5980))
		3:
			c.append(_sw(2491, true))
			c.append(_var(1491, 1))
			c.append_array(_learn_all(5980))
		4:
			c.append(_var(1491, 2))
			c.append({"code": 122, "indent": 0, "parameters": [9, 9, 1, 0, 5]})
			c.append(_sw(2500, true))
			c.append(_sw(2490, true))
			c.append(_sw(2497, true))
			c.append(_item(1395, 1))
			c.append(_item(1639, 100))
			c.append(_sw(2485, true))
			c.append_array(_learn_all(5980))
		5:
			c.append(_var(1491, 3))
			c.append({"code": 122, "indent": 0, "parameters": [9, 9, 1, 0, 8]})
			c.append(_sw(2494, true))
			c.append(_sw(2493, true))
			c.append(_item(1395, 1))
			c.append(_item(1396, 1))
			c.append(_item(1639, 100))
			c.append(_sw(2486, true))
		6:
			c.append(_var(1491, 5))
			c.append(_sw(2493, true))
			c.append({"code": 122, "indent": 0, "parameters": [9, 9, 1, 0, 12]})
			c.append(_sw(2489, true))
			c.append(_item(1395, 1))
			c.append(_item(1396, 1))
			c.append(_item(1397, 1))
			c.append(_item(1639, 100))
			c.append(_sw(2486, true))
			c.append(_sw(2461, true))
			c.append({"code": 117, "indent": 0, "parameters": [1443]})
	return c


static func _learn_all(skill: int) -> Array:
	return _lines(["for (var j = 1; j < $dataActors.length; j++) {", "if($dataActors[j].name != ''){",
		"$gameActors.actor(j).learnSkill(%d);" % skill, "}", "}"])


static func _sw(id: int, on: bool) -> Dictionary:
	return {"code": 121, "indent": 0, "parameters": [id, id, 0 if on else 1]}


static func _var(id: int, v: int) -> Dictionary:
	return {"code": 122, "indent": 0, "parameters": [id, id, 0, 0, v]}


static func _rand(id: int, lo: int, hi: int) -> Dictionary:
	return {"code": 122, "indent": 0, "parameters": [id, id, 0, 2, lo, hi]}


static func _item(id: int, n: int) -> Dictionary:
	return {"code": 126, "indent": 0, "parameters": [id, 0, 0, n]}


static func _script(line: String) -> Dictionary:
	return {"code": 355, "indent": 0, "parameters": [line]}


## 多行脚本：第一行 355，其余 655（与原版事件同样的分行）
static func _lines(lines: Array) -> Array:
	var out := []
	for i in lines.size():
		out.append({"code": 355 if i == 0 else 655, "indent": 0, "parameters": [lines[i]]})
	return out


static func _say(text: String) -> Array:
	return [{"code": 101, "indent": 0, "parameters": ["", 0, 0, 2, ""]},
		{"code": 401, "indent": 0, "parameters": ["\\n<%s>%s" % [GUIDE_NAME, text]]}]


## 出战栏里真正上场的格数：天启篇 4，原版档整栏 5
static func fighter_slots(s) -> int:
	return FIGHTERS if active(s) else XState.MAX_BATTLE_MEMBERS


# ---- 通关抽角色（第二批） ----

## 已通关层数：变量 20「神魔之塔层数」是当前所在层（开局 1），减 1
static func cleared_floors(s: XState) -> int:
	return maxi(0, int(s.variable(20)) - 1)


static func draws_earned(s: XState) -> int:
	return mini(DRAW_MAX, cleared_floors(s) / DRAW_EVERY)


static func draws_used(s: XState) -> int:
	return int(s.flags.tianqi.get("draws", 0)) if active(s) else 0


## 第 n 次（0 起）抽的规则 {tiers, count}；count 0＝自选
static func draw_rule(s: XState, n: int) -> Dictionary:
	var rows: Array = DRAW_TABLE.get(str(s.flags.tianqi.get("difficulty", "")), []) if active(s) else []
	if n < 0 or n >= rows.size():
		return {}
	return {"tiers": rows[n][0], "count": int(rows[n][1])}


## 本局还没有的、档位在 tiers 里的角色（停用的导入角色不出）
static func draw_pool(s: XState, tiers: Array) -> Array:
	var out := []
	for tier in tiers:
		for id in XTianqiSkills.ids(tier, true):
			if not _disabled(id) and not s.party.has(id) and not s.saved_actors.has(id):
				out.append(id)
	return out


## 现在能抽：有没用掉的次数，且候选不空
static func draw_ready(s: XState) -> bool:
	if not active(s) or not NO_RECRUIT or draws_used(s) >= draws_earned(s):
		return false
	var r := draw_rule(s, draws_used(s))
	return not r.is_empty() and not draw_pool(s, r.tiers).is_empty()


## 这一次的候选：X 选一掷一次就记进存档（flags.tianqi.offer），没选之前再来也是这几个（不能重抽）；自选给整池
static func draw_offer(s: XState, rng: RandomNumberGenerator = null) -> Array:
	var r := draw_rule(s, draws_used(s))
	if r.is_empty():
		return []
	var pool := draw_pool(s, r.tiers)
	if int(r.count) <= 0:
		return pool
	var saved = s.flags.tianqi.get("offer")
	if saved is Array and not saved.is_empty() and saved.all(func(id): return pool.has(int(id))):
		return saved.map(func(id): return int(id))
	if rng == null:
		rng = RandomNumberGenerator.new()
		if SEED_FROM_SAVE:  # 存档派生：第几次抽（draws 随存档）定种子，没选之前读档也是这几个（O-449）
			rng.seed = XRandomStream.parse64(XRandomStream.derive(XRandomStream.hex64(int(s.orb_seed)), "tianqi|offer|%d" % draws_used(s)))
		else:
			rng.randomize()  # 随机守卫：开关关时的旧路
	var mix := mix_weights(draws_used(s), r.tiers)
	var offer := []
	if mix.is_empty():
		_shuffle(pool, rng)
		offer = pool.slice(0, int(r.count))
	else:
		var by := {}
		for t in r.tiers:
			by[t] = draw_pool(s, [t])
		while offer.size() < mini(int(r.count), pool.size()):
			offer.append(_weighted_take(by, mix, rng))
	s.flags.tianqi["offer"] = offer
	return offer


## 选定：在候选里才收，入队、记一次、清候选
static func take_draw(s: XState, id: int) -> bool:
	if not draw_ready(s) or not draw_offer(s).has(id):
		return false
	var ren_lv := XTianqiSect.ren_target(s) if XTianqiSect.REN else 0  # 包壬：入队前算上场平均等级
	_joining = true
	s.add_actor(id)
	_joining = false
	XTianqiSect.ren_sync(s, id, ren_lv)
	wear_left(s, id)  # T398：等级拉上来后，入队时穿不上的赠品再试一次
	s.flags.tianqi["draws"] = draws_used(s) + 1
	s.flags.tianqi.erase("offer")
	return s.party.has(id)


## NO_RECRUIT 下新角色能不能入队：已在队、开局阵容、正在抽的才行
static func join_allowed(s: XState, id: int) -> bool:
	if not active(s) or not NO_RECRUIT or s.party.has(id) or _joining:
		return true
	return s.flags.tianqi.get("lineup", []).has(id)


## 号角（能招人的物品）：天启篇 NO_RECRUIT 下拿不到、不上架
static func horn_blocked(s: XState, rec: Dictionary) -> bool:
	return active(s) and NO_RECRUIT and XItemMarks.recruit_actor_id(rec) > 0


## 开关（T398，O-638，O-267 连带）：true＝天启篇角色第一次入队（开局阵容、通关抽角色、七印龙线招募，都经 XState._add_actor）照原版号角入队那段
## 给专属法宝／专属武器防具、学号角送的技能，给的装备一律当场穿在本人身上（Kyo 11-22「法宝改成所有人入队都穿在身上」「号角送的技能：给」）；
## false＝照 T398 前，抽角色入队只加人。西游档不走（active 为假）。旧档不补（Kyo 定）。
static var JOIN_GIFTS := true
## 专属角色模块（167～179）：号角公共事件 9002～9043 里调的 recruit()，原样跑（入队、首次给法宝、同步模块状态）；返回值（提示文字）不用
const _MODULE_JOIN := {
	167: "raven", 168: "mira", 169: "yomi", 170: "jingliu", 171: "toji", 172: "sukuna", 173: "garou",
	174: "yunshang", 175: "guyu", 176: "tusu", 177: "xuan", 178: "cat", 179: "liuying"}
## 号角入队给东西的存档记账：flags.tianqi["join_gifts"]＝已跑过的角色号（同一档同一人只跑一次）
const JOIN_GIFTS_KEY := "join_gifts"
static var _gifting := false
static var _horn_gift_cache := {}
## 刚入队时穿不上、留在背包的赠品（角色号 → 装备实例），take_draw 同步完等级（包壬）后再试穿一次；不存档
static var _unworn := {}


## 入队赠品的装备来源键（XState.gain_gear 没传来源时取；模块 recruit() 里的 gain_gear、哈基米练习剑都走这里）：
## 只在 on_join 跑赠品期间给「horn|种类:底本」（同超强者号角脚本），让底子、孔数、词条按存档派生、读档不变，不动 rom／affix_roll_n；
## 别的时候（西游档、天启篇其它入口）返回空，照旧
static func gift_source(kind: String, base_id: int) -> String:
	return "horn|%s:%d" % [kind, base_id] if _gifting else ""


## XState._add_actor 在新角色加进队伍前调：模块角色由这里跑 recruit()（里面会再进 add_actor 完成入队）并返回 true，调用方直接返回；
## 其余角色给号角事件里的装备、技能后返回 false，调用方照常入队。不是天启篇、开关关、已跑过、正在跑的返回 false 且什么都不做。
static func on_join(s: XState, id: int) -> bool:
	if not JOIN_GIFTS or _gifting or not active(s) or s.party.has(id):
		return false
	var done: Array = s.flags.tianqi.get(JOIN_GIFTS_KEY, [])
	if done.has(id):
		return false
	var plan := horn_gifts(id)
	if not _MODULE_JOIN.has(id) and plan.gear.is_empty() and plan.skills.is_empty():
		return false
	done.append(id)
	s.flags.tianqi[JOIN_GIFTS_KEY] = done
	var a := s.actor(id)
	var before := s.gear.duplicate() + a.equips.filter(func(e): return e is Dictionary and not e.is_empty())  # 原来就有的（背包＋身上）不算赠品：模块换装放回背包的旧装备不再穿回去
	var handled := false
	_gifting = true
	if _MODULE_JOIN.has(id):
		_module_recruit(s, id)
		handled = s.party.has(id)  # 模块中途退出（装备栏不可用等）没加上人：交回调用方照常入队
	else:
		for g in plan.gear:
			if not bool(g.only_missing) or not _has_gear(s, a, g.kind, int(g.base)):
				s.gain_gear(g.kind, int(g.base), int(g.amount), gift_source(g.kind, int(g.base)))  # 来源键同号角脚本（mv_script 超强者号角）
		for sid in plan.skills:
			a.learn_skill(int(sid))
	_gifting = false
	var left := _wear_new(s, a, before)
	if left.is_empty():
		_unworn.erase(id)
	else:
		_unworn[id] = left
	XTianqiJinran.bind_later(s)  # 法宝浸染（T598 J2）：模块 recruit() 发完货、换完装，这时才绑本命
	return handled


## 入队时穿不上的赠品再试穿一次（take_draw 包壬拉等级之后：均级 ≥45 抽到李逍遥，戮仙剑这时能穿）
static func wear_left(s: XState, id: int) -> void:
	var left: Array = _unworn.get(id, [])
	_unworn.erase(id)
	if not left.is_empty() and s.party.has(id):
		var items := left.filter(func(e): return s.gear.any(func(g): return is_same(g, e)))
		_wear_items(s, s.actor(id), items)
	XTianqiJinran.retry_wear(s, id)  # 法宝浸染（T598 J2）：入队时穿不上的本命按 bound 实例号再试


static func _module_recruit(s: XState, id: int) -> void:
	match _MODULE_JOIN[id]:
		"raven": XRaven.recruit(s)
		"mira": XMira.recruit(s)
		"yomi", "jingliu": XYomiJingliu.recruit(s, id)
		"toji": XToji.recruit(s)
		"sukuna": XSukuna.recruit(s)
		"garou": XGarou.recruit(s)
		"yunshang": XYunshang.recruit(s)
		"guyu": XGuyu.recruit(s)
		"tusu", "xuan": XTusuXuan.recruit(s, id)
		"cat": XCat.recruit(s)
		"liuying": XLiuying.recruit(s)


## 原版号角公共事件里「入队那段」给的东西（数据里现读）：增减武器／防具 127／128（常量、增加）、超强者号角脚本
## 「if (!$gameParty.hasItem($dataXxx[N], true)) $gameParty.gainItem($dataXxx[N], M, false)」（没持有才给）、学会技能 318。
## 返回 {gear: [{kind, base, amount, only_missing}], skills: [技能号]}
static func horn_gifts(id: int) -> Dictionary:
	if _horn_gift_cache.has(id):
		return _horn_gift_cache[id]
	var out := {"gear": [], "skills": []}
	var list := _horn_event_list(id)
	var js := RegEx.create_from_string("if\\s*\\(\\s*!\\$gameParty\\.hasItem\\(\\$data(Weapons|Armors)\\[(\\d+)\\]\\s*,\\s*true\\)\\s*\\)\\s*\\$gameParty\\.gainItem\\(\\$data\\1\\[\\2\\]\\s*,\\s*(\\d+)\\s*,\\s*false\\)")
	for c in list:
		var p: Array = c.get("parameters", [])
		match int(c.code):
			127, 128:
				if int(p[1]) == 0 and int(p[2]) == 0 and int(p[3]) > 0:
					out.gear.append({"kind": "weapon" if int(c.code) == 127 else "armor", "base": int(p[0]), "amount": int(p[3]), "only_missing": false})
			318:
				if int(p[0]) == 0 and int(p[1]) == id and int(p[2]) == 0:
					out.skills.append(int(p[3]))
			355, 655:
				for m in js.search_all(str(p[0])):
					out.gear.append({"kind": "weapon" if m.get_string(1) == "Weapons" else "armor", "base": int(m.get_string(2)),
						"amount": int(m.get_string(3)), "only_missing": true})
	_horn_gift_cache[id] = out
	return out


## 这个角色的号角公共事件指令表：物品效果 44 调的公共事件里有「加入角色 id」（129，加入）的第一个
static func _horn_event_list(id: int) -> Array:
	for rec in XDB.table("Items"):
		if not (rec is Dictionary):
			continue
		for e in rec.get("effects", []):
			if int(e.get("code", 0)) != 44:
				continue
			var list: Array = XDB.rec("CommonEvents", int(e.get("dataId", 0))).get("list", [])
			for c in list:
				if int(c.code) == 129 and int(c.parameters[0]) == id and int(c.parameters[1]) == 0:
					return list
	return []


## $gameParty.hasItem(x, true)：背包或在队成员（含正要入队的 a）身上有同底本
static func _has_gear(s: XState, a: XActor, kind: String, base_id: int) -> bool:
	if s.gear_count(kind, base_id) > 0:
		return true
	var who := s.members()
	if not who.has(a):
		who.append(a)
	for m in who:
		for e in m.equip_list():
			if e is Dictionary and str(e.get("kind", "")) == kind and int(e.get("base", 0)) == base_id:
				return true
	return false


## 这次新进背包的装备（入队给的；before 是之前背包里和身上的）当场穿上，返回穿不上留在背包的
static func _wear_new(s: XState, a: XActor, before: Array) -> Array:
	var fresh := s.gear.filter(func(e): return not before.any(func(b): return is_same(b, e)))
	return _wear_items(s, a, fresh)


## 逐件穿：第一个类型相符、还没被这批占用的栏；原来穿着的照换装规则回背包（XEquipment.change）。返回没穿上的
static func _wear_items(s: XState, a: XActor, items: Array) -> Array:
	var left := []
	var used := []
	var types := a.equip_slots()
	for item in items:
		var rec := XDB.rec("Weapons" if str(item.kind) == "weapon" else "Armors", int(item.base))
		var etype := int(rec.get("etypeId", 0))
		var worn := false
		for slot in range(types.size()):
			if int(types[slot]) != etype or used.has(slot):
				continue
			if XEquipment.change(s, a, slot, item):
				used.append(slot)
				worn = true
				break
		if not worn:
			left.append(item)
	return left


const JOIN_BLOCKED_NOTICE := "天启篇的伙伴只从方桌大厅的通关招募来。"
const DRAW_SPEAKER := "小小鱼"


static func _actor_label(id: int) -> String:
	return "%s【%s】" % [str(XDB.rec("Actors", id).get("name", "")), XTianqiSkills.tier_of(id, true)]


static func _line(text: String) -> Array:
	return ["\\n<%s>%s" % [DRAW_SPEAKER, text]]


## 大厅抽角色的对话（地图场景在大厅里、没有别的事件时调）：一次把能抽的都走完，玩家可以「稍后再选」留到下次回大厅
static func run_draw(host, s: XState) -> void:
	while draw_ready(s):
		var r := draw_rule(s, draws_used(s))
		var offer := draw_offer(s)
		var head := "你已通关 %d 层，可以招募一名新伙伴（%s）。" % [cleared_floors(s), "／".join(r.tiers)]
		var pick := 0
		if int(r.count) == 1:
			await host.show_text("", 0, _line(head + "来的是……"))
			pick = int(offer[0])
		elif int(r.count) > 1:
			var opts := offer.map(func(id): return _actor_label(int(id)))
			opts.append("稍后再选")
			var i: int = await host.show_text_with_choices("", 0, _line(head + "这几位愿意跟你走，选一位吧。"), opts, opts.size() - 1)
			if i < 0 or i >= offer.size():
				return
			pick = int(offer[i])
		else:
			pick = await _pick_free(host, s, r.tiers, head)
			if pick <= 0:
				return
		if not take_draw(s, pick):
			return
		await host.show_text("", 0, _line("%s加入了队伍。" % _actor_label(pick)))


## 自选：先选档位，再从该档位本局还没有的角色里选；取消回上一步，最外层取消＝稍后再选
static func _pick_free(host, s: XState, tiers: Array, head: String) -> int:
	while true:
		var have := tiers.filter(func(t): return not draw_pool(s, [t]).is_empty())
		var opts := have.duplicate()
		opts.append("稍后再选")
		var t: int = await host.show_text_with_choices("", 0, _line(head + "这一次你可以自己挑。"), opts, opts.size() - 1)
		if t < 0 or t >= have.size():
			return 0
		var pool := draw_pool(s, [have[t]])
		var names := pool.map(func(id): return _actor_label(int(id)))
		names.append("返回")
		var i: int = await host.show_text_with_choices("", 0, _line("想要哪一位？"), names, names.size() - 1)
		if i >= 0 and i < pool.size():
			return int(pool[i])
	return 0


# ---- 选线（Kyo 11-11「选线做成单独的大厅内事件」；四线剧情与关卡设计稿 v0.4 第 2 节，已确认） ----
## 第一次通关第 5 层、回到大厅抽完角色后，小小鱼在方桌主持选线；选了不能换；没选线时 6 层的门不开（XTianqiLine.door_blocked）。
## 四张卡（XTianqiLineCards）：骑士剪影＋一句话＋传闻＋本线特点；选中一张小小鱼补一句，二次确认后写 flags.tianqi.line。
## 只有做好了内容的线能选（line_playable）：XTianqiLine.KEYS 里的线（战争 cc/pro-tianqi-war、饥荒），别的线卡片照列、标「还没修好」。
## 开关（O-280）：LINE_EVENT_OPEN＝false 时大厅不出这个事件、门也不锁（回到第三批之前）。战争线做好后打开（cc/pro-tianqi-war）。
static var LINE_EVENT_OPEN := true
## 选定后能不能再换（Kyo 11-11 09:32 已确认：不能换）
static var LINE_CHANGEABLE := false
## 第一次通关第几层后出选线（已确认：5 层）
const LINE_FLOOR := 5
## 四条线（骑士与原身 Kyo 已定；卡面文字原照设计稿 v0.4 第 2.2 节，Kyo 11-13 改写：本线特点＋传闻（骑士来历，取四线设计稿第 4 节各线一句话）；test 键沿用，内容是传闻）
const LINES := [
	{"key": "war", "name": "战争", "knight": "莉co", "pick": "「烟火大会，开始啦！」",
		"change": "「火花」异化怪每次行动积攒火花，积满时全体再动一轮。", "test": "她把战场当成烟火大会。\n一旦点燃，便不再停歇。",
		"guide": "这个……会让敌人一直动。很吵。"},
	{"key": "death", "name": "死亡", "knight": "勇者", "pick": "「现在一切结束了。」",
		"change": "「死期」每回合宣判一人，回合结束时，此人必死。", "test": "做了十几年替身，仍未转正。\n如今，他来收尾。",
		"guide": "这个……会有人突然死掉。你看得见是谁。"},
	{"key": "plague", "name": "瘟疫", "knight": "混子", "pick": "「不服来打我。」",
		"change": "「病灶」我方不断染上减益，越积越虚弱，积满时爆发。", "test": "他最爱说「不服来打我」。\n后来，这句话成了一种病。",
		"guide": "这个……会让人生病。一直病。"},
	{"key": "famine", "name": "饥荒", "knight": "小镇做题家", "pick": "「噫~我中了！」",
		"change": "「饥饿」技能消耗更高、回复更少，口粮比什么都重要。", "test": "一心刷题、没钱修仙的孩子。\n如今，他怎么也吃不饱。",
		"guide": "这个会让人……很饿。"},
]


static func line_info(key: String) -> Dictionary:
	for l in LINES:
		if l.key == key:
			return l
	return {}


## 这条线的内容做好了、能选
static func line_playable(key: String) -> bool:
	return XTianqiLine.playable(key)


## 本档选的线（没选为空串；不是天启篇存档也为空）
static func line_of(s: XState) -> String:
	return str(s.flags.tianqi.get("line", "")) if active(s) else ""


## 大厅现在该不该出选线事件：开关开着、天启篇存档（发行构建里还要天启篇已开放）、通关过 5 层、还没选（或允许换）、有能选的线
static func line_ready(s: XState) -> bool:
	return LINE_EVENT_OPEN and active(s) and (RELEASE_OPEN or not ReleaseEntry.is_release()) \
		and cleared_floors(s) >= LINE_FLOOR and (line_of(s) == "" or LINE_CHANGEABLE) \
		and LINES.any(func(l): return line_playable(str(l.key)))


## 选定一条线；不认识的线、没做好的线、或已选且不许换时不收
static func choose_line(s: XState, key: String) -> bool:
	if not active(s) or line_info(key).is_empty() or not line_playable(key):
		return false
	if line_of(s) != "" and not LINE_CHANGEABLE:
		return false
	s.flags.tianqi["line"] = key
	return true


static func _card_text(l: Dictionary) -> String:
	return "%s·%s　%s\n传闻：%s\n本线特点：%s" % [l.name, l.knight, l.pick, str(l.test).replace("\n", ""), l.change]  # 传闻在卡上分两行，对话框里接成一句


## 大厅选线对话（地图场景在大厅里、抽完角色后调）：「再想想」留到下次回大厅；选定后接着跑本线开场
static func run_line_choice(host, s: XState) -> void:
	while line_ready(s):
		var i: int
		# 四张竖卡（XTianqiLineCards，地图场景的 pick_line；XTianqiLook.CARDS 关掉或没有画面时回到对话框选项）
		var cards: bool = XTianqiLook.CARDS and host.has_method("pick_line")
		if cards:
			i = await host.pick_line(LINES, LINES.map(func(l): return line_playable(str(l.key))))
		else:
			var opts := LINES.map(func(l): return "%s·%s　%s" % [l.name, l.knight, l.pick])
			opts.append("返回")
			var head := "方桌的裂纹裂成了四块，每一块里都映着一位骑士。你要踏上哪一条路？"
			i = await host.show_text_with_choices("", 0, _line(head), opts, opts.size() - 1)
		if i < 0 or i >= LINES.size():
			return
		var l: Dictionary = LINES[i]
		if not cards:
			await host.show_text("", 0, [_card_text(l)])
		await host.show_text("", 0, _line(str(l.guide)))
		if not line_playable(str(l.key)):
			await host.show_text("", 0, _line("……这条路暂未开放，换一条吧。"))
			continue
		var sure: int = await host.show_text_with_choices("", 0, _line("踏上%s之路？本存档不可更改" % l.name), ["确定", "返回"], 1)
		if sure != 0:
			continue
		if choose_line(s, str(l.key)):
			await XTianqiLine.on_chosen(host, s, str(l.key))
			return
