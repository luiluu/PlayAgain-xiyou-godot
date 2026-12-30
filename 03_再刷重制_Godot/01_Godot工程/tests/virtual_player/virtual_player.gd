extends Node
## 虚拟玩家（原型，cc 2026-11-13）：一个只靠「按键」玩游戏的机器人，用来把标题 → 开局 → 大厅 → 地图 → 战斗这条流程自动走一遍。
## 和 xiyou_flow 的区别：xiyou_flow 是写死的剧本，直接调场景的私有函数（entry._new_game、map.run_event、m._ok）；
## 这里对游戏只做两件事：读状态（只读，判断现在是哪种画面）、发按键（Input.parse_input_event，和真按键同一条路）。
## 所以它走到的地方就是玩家按键能走到的地方，卡住、按键没反应、界面关不掉这类问题会被它撞上。
##
## 结构：observe()（认画面）→ 各画面的策略（_act_*）→ _tap()（按键）；看门狗盯「画面签名」长时间不变；
## 每一步查不变量（生命不越界、金币不为负）；跑完 report() 给出时间线、到过的地图、触发过的事件、战斗、卡住记录。
## 用法见 tests/xiyou_virtual_player.gd（专项）与 07_开发环境/虚拟玩家.py（单独长跑）。
## 不写 class_name：只给测试用，不进全局类表。

const ENTRY := "res://modes/xiyou/entry.tscn"
const Growth := preload("res://tests/virtual_player/vp_growth.gd")
const FastForward := preload("res://tests/virtual_player/vp_fastforward.gd")
const Shopper := preload("res://tests/virtual_player/vp_shopper.gd")
const KEYS := {"accept": KEY_ENTER, "cancel": KEY_ESCAPE, "up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT, "f": KEY_F,
	"g": KEY_G, "tilde": KEY_QUOTELEFT, "one": KEY_1, "e": KEY_E}
const DIR_KEY := {2: "down", 4: "left", 6: "right", 8: "up"}
const INTENT_WORDS := {"enter": ["进入该层", "进入"], "challenge": ["挑战"], "heal": ["治愈"],
	"dungeon": ["挑战副本"], "reset": ["重置副本"], "flee": ["逃离"], "boss": ["挑战"], "lottery": ["自定义单抽"]}
const TIER_NAMES := ["普通难度", "冒险难度", "勇士难度", "王者难度"]
const TIER_SWITCHES := [1561, 1676] # 副本各档的开关（26～29 层用 1661～1676，T272 补）：入口门和首领都按它分页（见 XDungeon 文件头）
const LOBBY := 4                   # 方桌大厅
const EXCHANGE := 132               # 兑换大厅（大厅有传送点过去）：节日礼物送法宝积分，铁匠卖法宝
const FABAO_POINTS := 213          # 法宝积分
const GREET_VAR := 842             # 变量 842＝当前层是否缴纳见面礼
const GREET_ITEM := 182            # 不朽残渣（见面礼的一种）
const FRAG_MIN := 4500             # 绪绪最便宜的一档（10 个人道意志碎片）要的肝帝积分
const FRAGMENT := 2530             # 人道意志碎片
const LAMP := 188                  # 魂灯（角色进阶的材料，兑换大厅魂灯兑换商店卖）
const LAMP_CURRENCY := 199         # 买魂灯用的货币（不朽碎片）
const FLOOR_VAR := 20              # 变量 20＝神魔之塔当前层数（守层者打赢后加一，大厅的门按它送人）

## ---- 参数（开跑前设） ----
var rng_seed := 20261113
var max_ticks := 3000              # 一步＝观察一次＋做一个动作
var stuck_ticks := 120             # 画面签名这么多步不变算卡住一次
var stuck_frames := 1800           # 同时还要过这么多帧（战斗里乘 4）
var max_stuck := 3                 # 连续卡住这么多次就放弃（报告里记 aborted）
var battle_manual_actions := 60    # 一场战斗手动按这么多步还没完，就打开自动战斗（报告里记 assist）
var overlay_monkey_max := 10       # 每次进菜单／子页先随手按最多这么多下再退出
var battle_give_up_frames := 90000 # 一场战斗最多这么多帧（按 60 帧一秒是 25 分钟）；血量和回合一直不动另有看门狗管
var settle_ticks := 800            # 目标达到／步数用完后，最多再走这么多步把手头的画面收完
var mode := "explore"              # explore 随便逛（原型）／climb 爬塔：进塔门 → 打守层者 → 回大厅 → 下一层
var max_msec := 0                  # 墙钟上限（毫秒）；0＝不限。云端按时间跑用它
var max_frames := 0                # 画面帧上限；0＝不限。无头模式一帧就是一个游戏逻辑帧，所以它等于「游戏里过了多久」，不受机器快慢影响（做对比用）
var _f0 := 0
var climb_manual_actions := 12     # 爬塔时每场战斗先手动按这么多步，再点战斗里的「自动」按钮
var climb_max_defeats := 5         # 同一层守层者输这么多次就收工，报告写「打不过」
var stalemate_turns := 40          # 爬塔时一场战斗打到这么多回合还没分出胜负算僵局：当成打不过认输（按游戏结束收场，再读档）
var stalemates := 0
var climb_grind_base := 6          # 第一次输了之后挂机练这么多场再来，之后每输一次翻倍
var equip_enabled := true          # 爬塔时在大厅打开菜单 → 装备，把背包里更好的装备穿上
var farm_enabled := true           # 守层者打不过时去刷这一层的副本首领（游戏内向导写的路线）
var farm_base := 2                 # 第一次输给守层者后刷这么多次副本首领，之后每输一次再加这么多
var farm_max_defeats := 2          # 同一层的副本首领输这么多次就不再去刷
var fixed_random := true           # 开局阵容、战斗与掉落的随机都跟着种子走，同一个种子能重现同一局（关掉＝每次都不一样）
var _state_id := 0
var _state_count := 0
var _tq_slot := 0
var _tq_key := ""
var _lineup_fixed := false
var lineup: Array = []
var want_lineup: Array = []        # --vp-lineup=号,号,号,号,号：开局用这五个人（第一个是 1 号位），用来把每个角色都测到
var debug_floor := 0                # 调试：开局第一次到大厅时把层数直接改成这个数（报告里会标出来，不算正常通关）
var _debug_floor_done := false
var debug_items := {}              # 调试：开局第一次到大厅时直接给这些物品 {物品号: 数量}（验证养成的代码路径用；报告里会标出来）
var farm_first := 0                # 每到新的一层，挑战守层者之前先刷这么多次副本首领（0＝输了才去刷）
var zhenqi_enabled := true         # 大厅里有人能突破或有突破奖励没选，就去「真气」（闭关）
var zhenqi_max_trials := 2         # 同一层最多打这么多次瓶颈之战
var orbs_enabled := true           # 大厅里把神秘珠鉴定掉、给装备的空孔镶上宝珠（同菜单「宝珠坊」和装备的镶嵌）
var race_enabled := true           # 大厅里有进阶石就给种族祝福进阶（同菜单「种族祝福」）
var skill_upgrade_enabled := true  # T995：技能升级（结算满次数＋使用精通书）
var training_enabled := true       # T995：修炼（天启篇八项强化，花精魂）
var jinran_enabled := true         # T995：法宝浸染（本命绑定/自选/升阶/铁匠升阶）
var runewords_enabled := true      # T995：符文之语（背包符石凑齐 36 条配方镶嵌）
var qiyin_enabled := true          # T995：七印揭印换装（31+ 层同步/兑换/解封/换装）
var trumpet_enabled := true        # T995：号卷（互斥学号卷）
var secrets_enabled := true        # T995：秘籍格（学秘籍/启封/满格封印换更强）
var daofa_enabled := true          # T995：道法（七境分支＋三槽悟道法）
var abyss_enabled := true          # T995：深渊（13+ 层卡关刷深渊首领＋深渊商人抽装）
var growth_stats := {"skill_ups": 0, "trains": 0, "jinran_ups": 0, "rw_crafts": 0, "orb_ops": 0,
	"qiyin_ops": 0, "trumpets": 0, "secret_ops": 0, "daofa_ops": 0, "abyss_runs": 0, "abyss_ops": 0}
var lottery_enabled := true        # 大厅里有抽奖券就去希禾那里「自定义单抽」全部抽掉
var spend_enabled := true          # 大厅里逛商店：买换上能变强的装备、出战的人能学的书、加属性的丹药，买完用掉（法宝经验丹不买）
var snapshot_dir := ""             # 给了就在每层第一次去挑战守层者之前把存档写成 floor_<层>_<种子>.json（XState.to_dict()；法宝线拿真实队伍量守层者）
var _snap_done := {}
var pass_after := 0                # 量数用（>0 时）：同一层守层者输满这么多次后不收工，下一次挑战把守层者的血压到 1 放水通过（小结里标出来），好把后面各层的队伍快照也拿到
var gifted_floors: Array = []      # 放水通过的层
## T313：放水时跳过守层者的残血页、解掉免死（见 pass_clamp）。--vp-pass-keep-phase 关掉（照旧只压血）
var pass_skip_phase := true
var ff_inline_retry := true        # 快进局守层者样本输了就地加刷、连着量，赢了或到放水才回大厅；--vp-ff-lobby-retry 关
var direct_shop := true            # 快进局逛店改直接买入（不走路、不开商店画面；T272）；--vp-walk-shop 回走路逛店
var shopper = null
var ff_shop_once := true           # 快进局同一层的店只整轮逛一次（钱翻倍再逛）；--vp-ff-shop-every 关
var resumed_from := ""             # --vp-resume 接着爬的那份存档（文件名；meta 的 msec 从接着爬那一刻算起）
var fabao_enabled := true          # 出战的人有谁没戴法宝，就去兑换大厅领礼物（法宝积分）、找铁匠买法宝戴上
var _door_id := 0                  # 大厅塔门的事件号（第一次认出来时记下）
## T313：连着去塔门、层数和战斗场数都没变的次数。36 层打完（35、36 层的线还没做时是占位战）塔门只回一句话，原来会一直兜圈到时间用完
var _door_idle := [[], 0]
const DOOR_IDLE_MAX := 30
var _exchange_floor := -1          # 这一层去过兑换大厅了
var _exchange_ticks := 0
var _gift_tries := {}
var feed_enabled := true           # 大厅里把背包里没人穿的装备喂给没到上限的法宝（XFabaoFeed 合进来以后才生效）
var fabao_feeds := 0               # 喂过几次法宝
var spend_buys := 0                # 一共买了多少件
var spend_uses := 0                # 一共用掉多少本书、多少颗丹药
var _shop_stamp = null             # 这一轮逛店是哪一次回大厅（[层, 打过几场]）
var _shop_event := 0               # 正在逛的那位 NPC
var _shop_done := {}               # 这一轮看完的 NPC
var _shop_visits := {}             # 这一轮找过这位 NPC 几次
var _shop_exh := {}                # 这一轮看完的选项（"选项组#序号"）
var _shop_tries := {}
var _shop_parent := {}             # 子选项组 → 把人带到这里的上一级选项
var _shop_top := {}                # NPC → 第一组选项
var _shop_last := ""               # 刚选的那个选项
var _shop_seen := 0                # 已经逛过的商店页（实例号）
var _shop_bought := {}             # 这一轮在这位 NPC 买了几件
var _shop_memo := {}               # NPC → 上次看完时 {gold, floor, bought}：没买到东西、钱也没翻倍就先不再去
var _use_queue: Array = []         # 买完等着用掉的 [{id, actor, n}]
var bag_enabled := true            # 背包里捡到的书（抽奖、副本首领掉的）给出战的人学掉，装备盒、精魂补给包打开（--vp-no-bag 关）
var _bag_tried := {}               # 用过没成的书（"物品号:角色号"）
var _bag_boxes := {}               # 盒子 → 试过的那一层
var bag_uses := 0                  # 用掉多少本捡到的书、多少个盒子
var advance_enabled := true        # 角色进阶（兑换大厅奉神老妪）：条件够就进阶，只缺魂灯就去兑换大厅买（--vp-no-advance 关）
var advances := 0                  # 进阶了几次
var fragments_enabled := true      # 肝帝积分够了就找绪绪换人道意志碎片，再去人族首领那里买功法、丹药、法宝（--vp-no-fragments 关）
var formation_enabled := true      # 整队：板凳上有明显更强的人就换上场，领袖放 1 号位，助力位放档位高的；通关抽角色挑档位最高的（--vp-no-formation 关）
var guard_shop_enabled := true     # 打赢守层者后回头找它：13 层起它会卖东西（种族祝福石、专属书）、送礼（--vp-no-guard-shop 关）
var _gshop_done := {}              # 地图 → 这位守层者的店逛过了
var guard_shops := 0               # 逛了几位守层者的店
var blood_enabled := true          # 手里的头颅多了就去兑换大厅把店逛一遍（嫦娥用头颅换血脉被动）（--vp-no-blood 关）
var _heads_seen := 0               # 上次去兑换大厅时手里的头颅数
var greet_enabled := true          # 13 层起守层者要见面礼（不朽残渣或肝帝积分）：没交它会开大道领域、给我方挂天道灭绝。挑战前先交（--vp-no-greet 关）
var _greet_sig := {}               # 层 → 上次试着交时手里的 [不朽残渣, 肝帝积分]（没变就不再试）
var _greet_asked := -1             # 刚在这一层点了「给」，等着看交成没有
var greet_paid: Array = []         # 交过见面礼的层
var greet_failed: Array = []       # 想交没交成的层（东西不够）
var lottery_keep := 2000           # 天启篇抽奖期望调成零以下后长期抽一定亏（西游档 T494 已恢复原版正期望，此处留底仅作保守保护）：肝帝积分低于这个数不抽，抽的次数也按每抽最多亏 500 留够这个数（--vp-lottery-keep=N，0＝有券就全抽）
var formations := 0                # 整队改了几次
var fragment_buys := 0             # 换了几次碎片
var _frag_stamp := -1              # 上次去找绪绪时的积分（没变就不再去）
var ff_enabled := false            # 快进（T238，--vp-ff）：挂机练级、刷副本首领不开战斗画面，按游戏的结算函数直接发奖（见 vp_fastforward.gd）；守层者照样实打
var ff: FastForward = null
var ff_grind_max := 200            # 快进基础量：每层挂机练到等级上限，最多这么多场
var ff_farm_kings := 3             # 快进基础量：副本首领刷到王者档后再刷这么多次
var ff_farm_max := 12              # 快进基础量：每层副本首领最多刷这么多次
var _ff_base_done := {}            # 层 → 基础量刷完了
var ff_retry_gate := true          # 快进局：挑战守层者先过无画面样本闸，赢了才开画面打（--vp-ff-live-retry 关＝每次都开画面打）
var autosell_enabled := true       # 快进局：挂机设置里开「战后自动卖出」，卖比身上都差的品质（--vp-no-autosell 关）
var sample_defeats := 0            # 被样本闸判负的次数（没开画面）
var upgrade_enabled := true        # 强化石：逛店时买（最多花手里金币三成）、回大厅用到身上装备的空升级槽（T238，--vp-no-upgrade 关）
var upgrade_uses := 0
var weak_only := false             # 开局阵容只要弱者（--vp-weak，T238「4 弱」）：5 人（4 上场＋助力位）都从本档弱者池按种子抽
var want_difficulty := ""          # 开局难度（--vp-difficulty=jianxian 等）；空＝第一档没锁的
var climb_explore_ticks := 400     # 这一层地图上没看到守层者时，最多逛这么多步找路
var goals: Array = []              # 里程碑名字，全部达到就提前收工；空＝跑满 max_ticks
var out_dir := ""                  # 给了就在画面切换时截图（无头模式不截）
var verbose := false

## ---- 结果 ----
var ticks := 0
var timeline: Array = []           # [{tick, frame, screen, detail}]：只在画面种类变了的时候记
var milestones: Dictionary = {}    # 名字 → 第几步达到
var maps_seen: Dictionary = {}     # 地图号 → 进去的次数
var event_visits: Dictionary = {}  # "地图:事件" → 试着触发的次数
var battles: Array = []            # [{map, start, end, actions, assist, result}]
var stuck_log: Array = []          # [{tick, screen, signature}]
var violations: Array = []         # 不变量不成立的记录
var key_count := 0
var choice_counts: Dictionary = {} # "地图|选项们" → 每个选项选过几次
var messages_seen := 0
var transcript: Array = []         # 最近 300 条对话与选项（截短）
var _msg_hash := 0
var _msg_at = null
var _msg_repeat := {}
var msg_loop_limit := 80           # 同一句对话在同一个位置出现这么多次就算卡在对话圈里
var _violation_seen := {}
var _unreach_logged := {}
var aborted := ""
var floor_log: Array = []          # 爬塔：每到新的一层记一条 {floor, tick, frames, msec, defeats, grind_battles, levels}
var climb_stop := ""               # 爬塔收工的原因（空＝步数或时间用完）
var defeats := 0
var _floor := -1
var _floor_entry: Dictionary = {}
var _need_grind := 0
var _grind_goal := -1
var _grind_total := 0
var _save_stamp = null
var _heal_tries := 0
var _heal_fail := {}               # 治疗 NPC 事件号 → 找过它但没治好的次数
var _heal_last := -1
var _intent := ""
var _explore_here := 0
var _lost_guardian := 0
var _t0 := 0
var equip_changes := 0             # 一共换上了多少件装备
var equip_passes := 0
var _equip_job = null              # 正在进行的换装：{actor, row, started, want, changes, ticks, done, tries}
var _equip_sig = null
var dungeon_runs := 0              # 进副本的次数
var dungeon_kills := 0             # 打倒副本首领的次数
var dungeon_defeats := 0           # 在副本里全灭的次数
var growth_log: Array = []         # 养成动作 [{tick, floor, what, detail}]
var _need_farm := 0
var _farm_block := {}              # 层 → 这一层不再去刷副本的原因
var _dg := {}                      # 正在打的副本 {floor, map, tick, steps, boss_event, boss_troop, won}
var _dg_fail := 0
var _dg_entry_tries := 0
var _entry_cache := {}
var _dg_tier := 0                  # 这次进副本选的档（0 普通 1 冒险 2 勇士 3 王者）
var _tier_cap := {}                # 层 → 最高敢选第几档（在某一档输了就降一档）
var _zq_trials := {}               # 层 → 打过几次瓶颈之战
var _zq_visit := 0                 # 这一次闭关里打了几次瓶颈之战
var _zq_before = null
var _brand_page_carve := true      # 闭关里点开某人的页是为了刻印（_brand_needs 的 carve）
var brand_outputs_only := false   # T121（烙印第十一节第 3 步）：只给职责＝输出的人刻印，坦克、辅助不刻（--vp-carve-outputs）
var brand_enabled := true          # 烙印开着时：出战的人去闭关「进行刻印」，烙印到本段极限就「挑战心魔」立入下一段（T298）
var brand_carves := 0              # 刻印了几个人
var brand_stands := 0              # 立境（加深到下一段）成功了几次
var _brand_visits := {}            # 层 → 去闭关做烙印的次数（保险：防止某一步没生效时来回兜圈）
var _brand_realms_before := []
var _growth_stamp = null
var _lottery_stamp := -1
var _lottery_rounds := [[], 0]     # T432：同一回大厅（[层, _bcount]）已在希禾抽过的轮数，防积分高时连抽 80 轮撞 msg_loop_limit
const LOTTERY_ROUNDS_MAX := 20
var lottery_draws := 0
var _last_over_tick := -1
var settled := false

var _rng := RandomNumberGenerator.new()
var _last_screen := ""
var _sig = null
var _sig_tick := 0
var _sig_frame := 0
var _stuck_streak := 0
var _block_count := 0
var _target := {}                  # {key, event_id, cell, face}
var _battle = null                 # 当前战斗的记录
var _shots := 0
var _busy_ticks := 0
var _overlay_budget := 0


func _log(msg: String) -> void:
	if verbose:
		print("[vp %d] %s" % [ticks, msg])


func _mark(name: String) -> void:
	if not milestones.has(name):
		milestones[name] = ticks
		_log("里程碑 " + name)


# ---------------------------------------------------------------- 按键

func _event(name: String, pressed: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEYS[name]
	e.physical_keycode = KEYS[name]
	e.pressed = pressed
	return e


## 按一下：按下，跨过几个物理帧和画面帧再松开（同一帧按下又松开时轮询 is_action_just_pressed 的地方会漏）
func _tap(name: String, hold := 2) -> void:
	key_count += 1
	Input.parse_input_event(_event(name, true))
	for i in hold:
		await get_tree().physics_frame
		await get_tree().process_frame
	Input.parse_input_event(_event(name, false))
	await get_tree().process_frame


## 鼠标左键点一下（1280×720 画面坐标）。只用在没有键盘入口的地方，比如地图上的传送按钮。
func _click(pos: Vector2) -> void:
	key_count += 1
	pos = get_tree().root.get_final_transform() * pos   # 画面坐标 → 窗口坐标（窗口缩放、无头模式 64×64 窗口都对得上）
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		e.global_position = pos
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# ---------------------------------------------------------------- 观察（只读）

func _scene() -> Node:
	return get_tree().current_scene


func _find_ui(map: Node, cls) -> Node:
	for c in map.ui.get_children():
		if is_instance_of(c, cls) and not c.is_queued_for_deletion():
			return c
	return null


## 现在是哪种画面。返回 {screen, …}；screen 取：
## none 场景切换中／boot 开场还没到标题／title 标题／load_page 标题下的读档页／form 标题下的按钮页（选存档位、难度、阵容）／
## battle 战斗／transfer 地图传送页／game_over 结束画面／choice 选项／number 数字输入／message 对话／overlay 地图上盖着菜单或子页／
## map_busy 地图在跑事件／map 地图空闲／other 别的场景
func observe() -> Dictionary:
	var s := _scene()
	if s == null:
		return {"screen": "none"}
	if s.scene_file_path == ENTRY:
		var lp := s.find_child("LoadPage", true, false)
		if lp != null and not lp.is_queued_for_deletion():
			return {"screen": "load_page", "entry": s, "page": lp}
		if s.has_method("is_title_page") and s.is_title_page():
			return {"screen": "title", "entry": s}
		var f := get_viewport().gui_get_focus_owner()
		if f is Button and s.is_ancestor_of(f):
			return {"screen": "form", "entry": s, "focus": f}
		return {"screen": "boot", "entry": s}
	if s is XMapScene:
		if s.player == null:
			return {"screen": "none"}
		var b := _find_ui(s, XBattleScene)
		if b != null:
			return {"screen": "battle", "map": s, "battle": b}
		var go := _find_ui(s, XGameOverScreen)
		if go != null:
			return {"screen": "game_over", "map": s}
		var m: XMessageBox = s.message
		if m != null and m.is_busy():
			var mode := str(m._input_mode)
			if mode == "choice":
				return {"screen": "choice", "map": s, "message": m, "count": m._choices.size(), "index": int(m._choice_index)}
			return {"screen": "number" if mode == "number" else "message", "map": s, "message": m}
		if s.transfer_page != null and is_instance_valid(s.transfer_page):
			return {"screen": "transfer", "map": s, "page": s.transfer_page}
		if s._menu_open or not s._scene_pages.is_empty() or _find_ui(s, XShop) != null:
			return {"screen": "overlay", "map": s}
		if s.busy:
			return {"screen": "map_busy", "map": s}
		return {"screen": "map", "map": s}
	return {"screen": "other"}


## 画面签名：这一串不变＝游戏没在往前走。看门狗用。
func _signature(obs: Dictionary) -> Array:
	var sig := [obs.screen, messages_seen, XToast.shown.size()]
	if obs.has("message"):
		sig.append(obs.message._page_glyphs.size())
	match obs.screen:
		"load_page":
			sig.append([str(obs.page._phase), int(obs.page.index)])
		"title", "boot", "form":
			var f := get_viewport().gui_get_focus_owner()
			sig.append(str(f.name) if f != null else "")
			sig.append(obs.entry._layer.get_instance_id() if obs.entry.get("_layer") != null else 0)
		"battle":
			var lg = obs.battle.logic
			sig.append(int(lg.turn))
			var hp := 0
			for e in lg.enemies:
				hp += int(e.hp)
			for a in lg.actors:
				hp += int(a.hp)
			sig.append(hp)
		_:
			if obs.has("map"):
				sig.append(obs.map.map_id)
				sig.append(obs.map.player.grid)
				sig.append(obs.map.running_event_id)
				if obs.has("index"):
					sig.append(obs.index)
				if obs.has("page"):
					sig.append([obs.page.mode, obs.page.index])
				if obs.screen == "overlay":
					var menu := _find_ui(obs.map, XMenu)
					if menu != null:
						sig.append([str(menu._mode), int(menu._cmd_index) if menu.skin == null else menu.skin.gi * 100 + menu.skin.ii])
						var eq := _equip_scene(menu)
						if eq != null:
							sig.append([str(eq._mode), int(eq._slot), int(eq._item_index), int(eq.actor_index)])
	return sig


func _check_invariants() -> void:
	var st := XState.current
	if st == null:
		return
	if int(st.gold) < 0:
		_violate("金币为负", 0, st.gold, true)
	for a in st.members():
		var id: int = a.actor_id if a.get("actor_id") != null else 0
		if a.hp < 0:
			_violate("生命为负", id, [a.hp, a.mhp], true)
		elif a.hp > a.mhp:
			_violate("生命高于上限", id, [a.hp, a.mhp], false)   # 存疑：可能是战斗里上限被压低的瞬间，要人看


## 同一种问题、同一个角色只记第一次。hard＝一定是错；否则是「存疑」，报告里列出来给人看
func _violate(what: String, actor: int, value, hard: bool) -> void:
	var key := "%s#%d" % [what, actor]
	if _violation_seen.has(key):
		return
	_violation_seen[key] = true
	violations.append({"tick": ticks, "what": what, "actor": actor, "value": value, "hard": hard, "screen": _last_screen, "map": _last_map})


# ---------------------------------------------------------------- 主循环

func run() -> Dictionary:
	_rng.seed = rng_seed
	_t0 = Time.get_ticks_msec()
	_f0 = Engine.get_process_frames()
	while ticks < max_ticks and aborted == "" and climb_stop == "":
		if (max_msec > 0 and Time.get_ticks_msec() - _t0 > max_msec) or (max_frames > 0 and Engine.get_process_frames() - _f0 > max_frames):
			climb_stop = "时间用完"
			break
		var obs := observe()
		_fix_random()
		_note_screen(obs)
		_check_invariants()
		_note_message(obs)
		if _watchdog(obs):
			await _recover(obs)
		else:
			await _act(obs)
		ticks += 1
		if not goals.is_empty() and goals.all(func(g): return milestones.has(g)):
			break
	await _settle()
	_close_battle(observe(), "未结束")
	return report()


## 游戏自己的随机（战斗、掉落、事件）每开一局、每读一次档都会新取种子：换成由机器人种子推出来的，同一个种子就能重现。
## 只换种子，不改任何规则；存档里本来就不存这几条随机流。
func _fix_random() -> void:
	var st := XState.current
	if not fixed_random or st == null or st.get_instance_id() == _state_id:
		return
	_state_id = st.get_instance_id()
	_state_count += 1
	st.random_master = XRandomStream.derive(XRandomStream.hex64(rng_seed), "vp:%d" % _state_count)
	st._equipment_random = null
	st._world_random = null


## 收工前把手头的画面走完（对话、过场、战斗、子页），停在地图空闲或标题上：
## 事件跑到一半就退出，悬着的协程会让引擎报资源没释放（并行测试把它算失败）
func _settle() -> void:
	var extra := 0
	while extra < settle_ticks and aborted == "":
		var obs := observe()
		_note_screen(obs)
		_note_message(obs)
		if obs.screen == "title" or (obs.screen == "map" and not obs.map.player.is_moving()):
			break
		if obs.screen == "map":
			await _frames(1)
		elif _watchdog(obs):
			await _recover(obs)
		else:
			await _act(obs)
		ticks += 1
		extra += 1
	settled = extra < settle_ticks and aborted == ""


## 机器人自己记对话（XMessageBox.transcript 只在自动应答模式下才记）：消息内容换了就算新的一条
func _note_message(obs: Dictionary) -> void:
	if not obs.has("message"):
		return
	var h := hash(obs.message._msg)
	if h == _msg_hash:
		return
	_msg_hash = h
	messages_seen += 1
	# 同一句话在同一个位置反复出现：对话在兜圈子（看门狗只看画面变没变，这种一直在「变」的圈它看不出来）
	var at = [obs.map.map_id, obs.map.player.grid] if obs.has("map") else null
	if at != _msg_at:
		_msg_at = at
		_msg_repeat = {}
	_msg_repeat[h] = int(_msg_repeat.get(h, 0)) + 1
	if int(_msg_repeat[h]) == msg_loop_limit:
		aborted = "同一句对话在原地重复了 %d 次：%s" % [msg_loop_limit, XMVText.plain(" ".join(obs.message._msg.get("lines", []))).left(60)]
	var lines: Array = obs.message._msg.get("lines", [])
	var text := XMVText.plain(" ".join(lines)).left(80)
	if obs.message._msg.has("choices"):
		text += " 〔选项：%s〕" % " / ".join(obs.message._msg.choices).left(80)
	transcript.append(text)
	if transcript.size() > 300:
		transcript.pop_front()


func _note_screen(obs: Dictionary) -> void:
	var screen: String = obs.screen
	if screen == "battle":
		if _battle == null:
			_battle = {"map": obs.map.map_id, "start": ticks, "actions": 0, "assist": false, "enemies": obs.battle.logic.enemies.size(),
				"troop": int(obs.battle.logic.troop_id), "floor": _floor}
			_mark("battle_started")
	elif screen != "none":
		_close_battle(obs, "结束")
	if obs.has("map"):
		var id: int = obs.map.map_id
		if _last_map != id:
			_last_map = id
			maps_seen[id] = int(maps_seen.get(id, 0)) + 1
			_target = {}
			_mark("map_%d" % id)
			if maps_seen.size() == 1:
				_mark("in_game")
			elif maps_seen.size() == 2:
				_mark("second_map")
	if screen == _last_screen:
		return
	if screen == "overlay" and _last_screen != "message" and _last_screen != "choice":
		_overlay_budget = _rng.randi_range(0, overlay_monkey_max)
	_last_screen = screen
	var row := {"tick": ticks, "frame": Engine.get_process_frames(), "screen": screen}
	if obs.has("map"):
		row["map"] = obs.map.map_id
		row["at"] = [obs.map.player.grid.x, obs.map.player.grid.y]
	timeline.append(row)
	_log("画面 → %s" % JSON.stringify(row))
	if screen == "title":
		_mark("title")
	_shot(screen)

var _last_map := -1


func _close_battle(obs: Dictionary, how: String) -> void:
	if _battle == null:
		return
	_battle["end"] = ticks
	_battle["frames"] = Engine.get_process_frames() - int(_battle.get("frame0", Engine.get_process_frames()))
	var res := how
	if obs.has("map"):
		if obs.screen == "game_over" or obs.map.last_battle_game_over:
			res = "全灭"
		elif obs.map.last_battle_escaped:
			res = "逃跑"
		elif how == "结束":
			res = "胜利"
	if _battle.get("stalemate", false):
		res = "僵局"
	_battle["result"] = res
	if res == "胜利":
		_battle["boss_left"] = 0.0
	_battle["gifted"] = gifted_floors.has(_floor) and _dg.is_empty()
	if mode == "climb" and (res == "全灭" or res == "僵局" or _intent in ["challenge", "enter"]):
		_log("战斗记录 第 %d 层 敌群 %d %s%s 第 %d 回合 敌人剩 %.1f%% 首领剩 %.1f%% 逐回合[回合,敌总血,我血,站着,首领血,敌人数]=%s" % [_floor, int(_battle.get("troop", 0)), res, "（副本）" if not _dg.is_empty() else "",
			int(_battle.get("turn", 0)), 100.0 * float(_battle.get("hp", 0.0)) / maxf(1.0, float(_battle.get("hp0", 1.0))), 100.0 * float(_battle.get("boss_left", 0.0)), str(_battle.get("trace", []))])
	if res == "胜利" and not _dg.is_empty() and int(_battle.get("troop", 0)) == int(_dg.get("boss_troop", -1)):
		_dg["won"] = true
		dungeon_kills += 1
		_mark("dungeon_boss_killed")
	battles.append(_battle)
	_battle = null
	if how == "结束":
		_mark("battle_finished")
		if res == "胜利":
			_mark("battle_won")


func _shot(tag: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless" or _shots >= 200:
		return
	_shots += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("%03d_%s.png" % [_shots, tag]))


func _watchdog(obs: Dictionary) -> bool:
	var sig := _signature(obs)
	var frame := Engine.get_process_frames()
	if sig != _sig:
		_sig = sig
		_sig_tick = ticks
		_sig_frame = frame
		_stuck_streak = 0
		return false
	# 步数和帧数都过了才算卡住：自动战斗、挂机时机器人一步只等几帧，一个回合的演出比 stuck_ticks 步长得多
	var need_frames := stuck_frames * (4 if obs.screen == "battle" else 1)
	if ticks - _sig_tick < stuck_ticks or frame - _sig_frame < need_frames:
		return false
	_sig_tick = ticks
	_sig_frame = frame
	_stuck_streak += 1
	stuck_log.append({"tick": ticks, "screen": obs.screen, "signature": str(sig)})
	_log("卡住 %d：%s" % [_stuck_streak, str(sig)])
	if _stuck_streak >= max_stuck:
		aborted = "卡在 %s：%s" % [obs.screen, str(sig)]
	return true


## 卡住时换个按法：取消、确定、随便一个方向
func _recover(_obs: Dictionary) -> void:
	_target = {}
	await _tap("cancel")
	await _frames(3)
	await _tap(["up", "down", "left", "right"][_rng.randi_range(0, 3)], 6)
	await _tap("accept")


func _act(obs: Dictionary) -> void:
	if _greet_asked >= 0 and obs.screen in ["battle", "map"]:
		_greet_check()
	match obs.screen:
		"none", "other":
			await _frames(2)
		"boot":
			await _tap("accept")      # 开场动画、声明屏：按键跳过
			await _frames(3)
		"title":
			await _act_title(obs)
		"form":
			await _act_form(obs)
		"load_page":
			await _act_load_page(obs)
		"battle":
			await _act_battle(obs)
		"game_over":
			if _last_over_tick < 0 or ticks - _last_over_tick > 50:
				_on_defeat()
			_last_over_tick = ticks
			_mark("game_over")
			await _tap("accept")
			await _frames(5)
		"choice":
			await _act_choice(obs)
		"number", "message":
			await _tap("accept")
		"transfer":
			await _act_transfer(obs)
		"overlay":
			# 菜单、商店、子页（种族祝福、衣橱……）：先随手按几下（确定为主，夹着方向键），再按取消一路退出来
			_mark("overlay_seen")
			if _equip_job != null:
				await _act_equip(obs)
				return
			var shop_page: XShop = _find_ui(obs.map, XShop)
			if shop_page != null and mode == "climb":
				_overlay_budget = 0          # 商店里不乱按（确定键会真的买东西）
				if _intent == "shop" and spend_enabled and shop_page.get_instance_id() != _shop_seen:
					_shop_seen = shop_page.get_instance_id()
					if _shop_last != "":
						_shop_exh[_shop_last] = true
					var res: Dictionary = Growth.shop(shop_page, XState.current, Growth.advance_needs(XState.current) if advance_enabled else {})
					for line in res.lines:
						_note_growth(str(line))
					_use_queue.append_array(res.uses)
					spend_buys += int(res.bought)
					_shop_bought[_shop_event] = int(_shop_bought.get(_shop_event, 0)) + int(res.bought)
					if int(res.bought) > 0:
						_mark("shop_bought")
			if _overlay_budget > 0:
				_overlay_budget -= 1
				var r := _rng.randf()
				await _tap("accept" if r < 0.5 else "down" if r < 0.75 else "right" if r < 0.9 else "up")
			else:
				await _tap("cancel")
			await _frames(3)
		"map_busy":
			# 抽奖的数量框开着：填最多、开始抽（等于在框里把数量拉满再点「开始抽取」）
			if XCasinoBatch.is_open() and str(XCasinoBatch.session.get("state", "")) == "quantity":
				var n := XCasinoBatch.maximum(XState.current, str(XCasinoBatch.session.mode))
				if lottery_keep > 0:
					n = mini(n, maxi(0, (int(XState.current.variable(XCasinoBatch.VAR_POINTS)) - lottery_keep) / 500))
				var p0 := int(XState.current.variable(XCasinoBatch.VAR_POINTS))
				if n > 0 and XCasinoBatch.begin(n):
					lottery_draws += n
					_mark("lottery_drawn")
					_note_growth("抽奖 %d 次" % n, {"points_before": p0})
				else:
					XCasinoBatch.cancel()
				await _frames(2)
				return
			# 事件在跑（过场、移动路线、等待）：等着；等得久了按一下确定（有的演出要按键）
			_busy_ticks += 1
			if _busy_ticks % 20 == 0:
				await _tap("accept")
			else:
				await _frames(4)
		"map":
			_busy_ticks = 0
			if mode == "climb":
				await _act_climb(obs)
			else:
				await _act_map(obs)


# ---------------------------------------------------------------- 标题与开局

func _act_title(obs: Dictionary) -> void:
	var entry = obs.entry
	var want := -1
	var sel := 0
	# 爬塔时有存档就读档接着爬（全灭回标题之后）；没有存档才开新局
	var key := "new_game"
	if mode == "climb":
		for i in range(1, XSave.SLOTS + 1):
			if XSave.exists(i):
				key = "load"
	var tq = entry.get("_tq_title")
	if tq != null and is_instance_valid(tq) and tq.is_title_page():
		if tq.state().entering:
			await _tap("accept")     # 进场动画：任意键跳到最终画面
			return
		sel = tq.selected()
		for i in tq.item_count():
			if str(tq.item(i).key) == key:
				want = i
	else:
		sel = int(entry._sel)
		want = 1 if key == "load" else 0   # 原版标题：新的游戏、旧的回忆
	if want < 0:
		aborted = "标题上找不到「新的游戏」"
		return
	if sel == want:
		_mark("new_game_pressed" if key == "new_game" else "load_pressed")
		await _tap("accept")
		await _frames(4)
	else:
		await _tap("down" if want > sel else "up")


## 读档页：光标挪到第一个有存档的格 → 确定（出操作窗，默认「读取」）→ 确定 → 确认框确定
func _act_load_page(obs: Dictionary) -> void:
	var page = obs.page
	if str(page._phase) == "list":
		var want := -1
		for i in XSave.SLOTS:
			if XSave.exists(i + 1):
				want = i
				break
		if want < 0:
			await _tap("cancel")
			return
		if int(page.index) != want:
			await _tap("down" if want > int(page.index) else "up")
			return
	await _tap("accept")
	await _frames(4)


## 标题下的按钮页：按名字挑要按的按钮（空存档位 → 第一档没锁的难度 → 确认阵容），用方向键把焦点挪过去再按确定。
## 认不出的页面就按当前焦点。
func _act_form(obs: Dictionary) -> void:
	var entry = obs.entry
	var focus: Button = obs.focus
	var buttons: Array = entry.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled and not b.get_meta("locked", false) and b.focus_mode != Control.FOCUS_NONE)   # 证道（新界面不设 disabled，meta locked）不按
	var want: Button = null
	for b in buttons:
		if str(b.name) == "TianqiConfirm":
			want = b
			break
	if want == null:
		for b in buttons:
			if str(b.name).begins_with("TianqiDifficulty_") and (want_difficulty == "" or str(b.name) == "TianqiDifficulty_" + want_difficulty):
				want = b
				break
	if want == null:
		for b in buttons:
			var n := str(b.name)
			if n.begins_with("TianqiSlot") and not XSave.exists(int(n.substr(10))):
				want = b
				break
	# 随机阵容页：用种子重抽一次（等于玩家点「重新随机」点到这一组），同一个种子每次都是这五个人
	if want != null and str(want.name) == "TianqiConfirm" and fixed_random and not _lineup_fixed and _tq_key != "":
		_lineup_fixed = true
		var r := RandomNumberGenerator.new()
		r.seed = rng_seed
		lineup = XTianqi.roll_lineup(_tq_key, r)
		if weak_only:
			# 只要弱者：本档弱者池按种子打乱取前 5 个（第一个是 1 号位，第 5 个是助力位），合本档规矩才用
			var weak: Array = XTianqi.pool(_tq_key)[XTier.WEAK].duplicate()
			XTianqi._shuffle(weak, r)
			if weak.size() >= 5 and XTianqi.lineup_ok(_tq_key, weak.slice(0, 5)):
				lineup = weak.slice(0, 5)
			else:
				_log("弱者池凑不出合规的 5 人阵容，照种子抽")
				_mark("weak_lineup_rejected")
		# 点名的阵容（--vp-lineup，Kyo 11-13「不重抽，未来要测完所有角色」）：合本档规矩才用，不合就照种子抽的
		if not want_lineup.is_empty():
			if XTianqi.lineup_ok(_tq_key, want_lineup):
				lineup = want_lineup.duplicate()
			else:
				_log("点名的阵容 %s 不合本档规矩，照种子抽" % str(want_lineup))
				_mark("lineup_rejected")
		entry._tq_lineup(_tq_slot, _tq_key, lineup)
		await _frames(2)
		return
	if want != null and want == focus:
		var wn := str(want.name)
		if wn.begins_with("TianqiDifficulty_"):
			_tq_key = wn.substr(17)
		elif wn.begins_with("TianqiSlot"):
			_tq_slot = int(wn.substr(10))
	if want == null or want == focus:
		_mark("form_pressed")
		await _tap("accept")
		await _frames(4)
		return
	# 焦点按 Godot 的邻居规则走：目标在下方／右方就按下／右，否则反向；到不了时看门狗接手
	var d: Vector2 = want.global_position - focus.global_position
	var key := ("down" if d.y > 0 else "up") if absf(d.y) > 4.0 else ("right" if d.x > 0 else "left")
	await _tap(key)


# ---------------------------------------------------------------- 对话选项

## 点了「给」之后：进了战斗或回到地图时看变量 842，记这一层见面礼交成没有（打赢后游戏会把它清零，所以要在战斗里看）
func _greet_check() -> void:
	if _greet_asked >= 0 and XState.current != null:
		if int(XState.current.variable(GREET_VAR)) != 0:
			if not greet_paid.has(_greet_asked):
				greet_paid.append(_greet_asked)
				greet_failed.erase(_greet_asked)
				_mark("greet_paid_%d" % _greet_asked)
				_note_growth("给第 %d 层守层者交了见面礼" % _greet_asked)
				if int(_floor_row().get("defeats", 0)) == 0:
					_snap_done.erase(_greet_asked)   # 快照重拍一份交过见面礼之后的（变量 842＝1）；输过以后只重拍重试档，不盖测量档
				_snap_done.erase("last")
				_snapshot(XState.current, _greet_asked)
		elif not greet_failed.has(_greet_asked) and not greet_paid.has(_greet_asked):
			greet_failed.append(_greet_asked)
			_note_growth("第 %d 层的见面礼交不起（不朽残渣 %d、肝帝积分 %d）" % [_greet_asked, XState.current.item_count(GREET_ITEM), int(XState.current.variable(XCasinoBatch.VAR_POINTS))])
		_greet_asked = -1


## 子类点名要选哪一项（走线 vp_line_walk.gd）；-1＝照下面的规则挑
func _choice_override(_choices: Array) -> int:
	return -1


func _act_choice(obs: Dictionary) -> void:
	var n: int = obs.count
	if n <= 0:
		await _tap("accept")
		return
	# 选项窗还在展开时按键不算数：等它开完再选（不然会把没按上的那一下也记成「选过了」）
	var win = obs.message.get("choice_win")
	if win != null and is_instance_valid(win) and not win.is_open():
		await _frames(1)
		return
	# 同一组选项里优先选没选过的（次数最少的，同次数随机），这样门、向导这类多分支的事件会被逐个试到
	var ckey := "%d|%s" % [obs.map.map_id, "/".join(obs.message._choices.map(func(c): return str(c)))]
	var counts: Array = choice_counts.get(ckey, [])
	while counts.size() < n:
		counts.append(0)
	var want := 0
	var low := INF
	for i in n:
		var sc: float = int(counts[i]) + _rng.randf() * 0.5
		if sc < low:
			low = sc
			want = i
	# 爬塔时带着意图去的事件（进门、挑战守层者、治疗）：选项里有对应的字就选它
	for kw in INTENT_WORDS.get(_intent, []):
		var hit := -1
		for i in n:
			if hit < 0 and str(obs.message._choices[i]).contains(kw):
				hit = i
		if hit >= 0:
			want = hit
			break
	if mode == "climb" and n == 2 and str(obs.message._choices[0]) == "确定" and str(obs.message._choices[1]) in ["再想想", "返回"]:
		want = 0                     # 天启篇选线的确认：要通关就得选一条线（排在逛店、闭关前面：逛店／闭关的意图还留着时会选「再想想」兜圈子；T532 撞上闭关那一路）
	elif _intent == "zhenqi":
		want = _zhenqi_choice(obs.message._choices)
	elif _intent == "fragments":
		want = _fragment_choice(obs.message._choices)
	elif _intent == "shop":
		want = _shop_choice(obs.message._choices)
	elif _intent == "dungeon" and _dungeon_tier_choice(obs.message._choices) >= 0:
		want = _dungeon_tier_choice(obs.message._choices)
		_dg_tier = want
	# 见面礼（13 层起守层者的选项多一项「缴纳见面礼」；变量 842＝这一层交过没有）
	if greet_enabled and mode == "climb":
		var gst := XState.current
		var gnow := [gst.item_count(GREET_ITEM), int(gst.variable(XCasinoBatch.VAR_POINTS))]
		var gi: int = obs.message._choices.find("缴纳见面礼")
		if gi >= 0 and _intent == "challenge" and int(gst.variable(GREET_VAR)) == 0 and _greet_sig.get(_floor) != gnow:
			want = gi
		elif obs.message._choices.size() == 3 and str(obs.message._choices[0]) == "给" and str(obs.message._choices[2]) == "先准备准备":
			want = 0
			_greet_sig[_floor] = gnow
			_greet_asked = _floor
	if formation_enabled and mode == "climb":
		var dp: int = Growth.draw_choice(obs.message._choices)
		if dp >= 0:
			want = dp                # 通关抽角色：挑档位最高的
			_mark("draw_picked")
	var forced := _choice_override(obs.message._choices)
	if forced >= 0:
		want = forced
	counts[want] = int(counts[want]) + 1
	choice_counts[ckey] = counts
	var cur: int = obs.index
	_log("选项 %s：光标在 %d，要选 %d（意图 %s）" % [str(obs.message._choices).left(80), cur, want, _intent])
	var guard := 0
	while cur != want and guard < n + 2:
		await _tap("down" if want > cur else "up")
		await _frames(1)
		var again := observe()
		if again.screen != "choice":
			return
		cur = again.index
		guard += 1
	_mark("choice_made")
	await _tap("accept")


# ---------------------------------------------------------------- 地图传送页

## 传送页：在列表里找一张能传、去得最少的地图，方向键挪过去 → 确定（进掉落选择）→ F（传送）→ 确定。
func _act_transfer(obs: Dictionary) -> void:
	var page = obs.page
	match str(page.mode):
		"list":
			var list: Array = XMapTransfer.maps()
			var want := -1
			var best := INF
			for i in list.size():
				var m: Dictionary = list[i]
				if not XMapTransfer.can_transfer(XState.current, m):
					continue
				var target: int = XMapTransfer.target_map(m)
				if target == obs.map.map_id:
					continue
				var score := int(maps_seen.get(target, 0)) * 100.0 + i
				if score < best:
					best = score
					want = i
			if verbose:
				_log("传送列表：" + str(list.slice(0, 14).map(func(m): return [int(m.id), str(m.get("name", "")), XMapTransfer.can_transfer(XState.current, m), XMapTransfer.is_locked(XState.current, m), bool(m.canTransfer)])))
			if want < 0:
				_mark("transfer_nothing")
				await _tap("cancel")
			elif int(page.index) == want:
				await _tap("accept")
			else:
				await _tap("down" if want > int(page.index) else "up")
		"drops":
			_mark("transfer_used")
			await _tap("f")
			await _frames(2)
			if is_instance_valid(page) and str(page.mode) == "drops":
				await _tap("cancel")     # 这张图传不了：回列表（看门狗兜底）
		"confirm":
			await _tap("accept")
			await _frames(4)
		_:
			await _tap("accept")


# ---------------------------------------------------------------- 战斗

## 放水的一步（T313 抽出来，虚拟玩家和 vp_ff_probe --hp1-hold 共用）：活着的敌人血压到 1。
## skip_phase 时另做两件（31～33 层守层者要这样才过得去）：
## - 敌群里带「敌人血量」条件的页记成本场已跑过：≤30% 回满、≤10% 变身天道·魔神并回满（魔神沿用女娲的重锚倍率，物攻魔攻 56 万，一招全体团灭），血一压到 1 就会触发；
## - 解掉敌人身上的状态：第 1 回合页给的「破阵——一阶段免死」要到 ≤30% 那页才解，跳过那页就永远打不死。
## 返回这次新记成已跑过的页号
static func pass_clamp(logic, skip_phase: bool) -> Array:
	var out := []
	if skip_phase:
		var pages: Array = XDB.rec("Troops", int(logic.troop_id)).get("pages", [])
		for i in pages.size():
			if bool(pages[i].get("conditions", {}).get("enemyValid", false)) and not logic._event_flags.has(i):
				logic._event_flags[i] = true
				out.append(i)
	for e in logic.enemies:
		if e.is_alive():
			if skip_phase and not e.state_ids.is_empty():
				e.clear_states()
			if float(e.hp) > 1.0:
				e.hp = 1.0
	return out


## 手动打：指令窗第一项（攻击）→ 目标确定，一路按确定。
## 逛图模式：手动步数用完时看敌人血量，掉了一半以上就开自动战斗打完（报告记 assist）；几乎没掉（打不动的对手）就像玩家一样去选「逃跑」。
## 爬塔模式：先手动按 climb_manual_actions 步，再用鼠标点战斗左上的「自动」按钮（玩家也能点），交给游戏自己的自动战斗。
## 逃不掉也打不完，超过 battle_give_up_frames 帧就收工（报告记 aborted）。挂机中的战斗本来就是自动，只等着。
func _act_battle(obs: Dictionary) -> void:
	var b = obs.battle
	var hp := 0.0
	for e in b.logic.enemies:
		hp += float(e.hp)
	# 放水（只在量数时开）：这一层已经输满 pass_after 次，这次挑战把守层者的血压到 1
	# 进门就自动开打的战斗（天启篇选线后的关卡、第 20 层这类）输了不一定是全灭回标题：按「进门开打了几次」另数
	if pass_after > 0 and _battle != null and not _battle.has("hp0") and _dg.is_empty() and _intent == "enter":
		_floor_row()["enter_fights"] = int(_floor_row().get("enter_fights", 0)) + 1
	if pass_after > 0 and _battle != null and _dg.is_empty() and _intent in ["challenge", "enter"] \
			and (int(_floor_row().get("defeats", 0)) >= pass_after or int(_floor_row().get("enter_fights", 0)) > pass_after + 1):
		pass_clamp(b.logic, pass_skip_phase)
		if not gifted_floors.has(_floor):
			gifted_floors.append(_floor)
			_mark("gifted_%d" % _floor)
			_log("放水：第 %d 层守层者输了 %d 次，这次把它的血压到 1" % [_floor, int(_floor_row().get("defeats", 0))])
	if _battle != null:
		_battle.actions += 1
		if not _battle.has("hp0"):
			_battle["hp0"] = hp
		# 每回合记一笔：敌人剩几成血、我方剩几成血、还站着几个（看是一回合被秒还是慢慢磨死）
		var tr: Array = _battle.get("trace", [])
		if (tr.is_empty() or int(tr[-1][0]) != int(b.logic.turn)) and tr.size() < 60:
			var ph := 0.0
			var pm := 0.0
			var alive := 0
			for a in b.logic.actors:
				ph += maxf(0.0, float(a.hp))
				pm += float(a.mhp)
				alive += 1 if float(a.hp) > 0.0 else 0
			# 首领＝开战时生命上限最高的那只（守层者带小怪、会叫帮手时敌人总血会涨，单看它才知道守层者掉了多少）
			if not _battle.has("boss"):
				var top := 0
				for i in b.logic.enemies.size():
					if float(b.logic.enemies[i].mhp) > float(b.logic.enemies[top].mhp):
						top = i
				_battle["boss"] = top
			var boss_left := 0.0
			var foes := 0
			for i in b.logic.enemies.size():
				foes += 1 if float(b.logic.enemies[i].hp) > 0.0 else 0
				if i == int(_battle.boss):
					boss_left = float(b.logic.enemies[i].hp) / maxf(1.0, float(b.logic.enemies[i].mhp))
			_battle["boss_left"] = boss_left
			tr.append([int(b.logic.turn), snappedf(hp / maxf(1.0, float(_battle.get("hp0", hp))), 0.001), snappedf(ph / maxf(1.0, pm), 0.01), alive, snappedf(boss_left, 0.001), foes])
			_battle["trace"] = tr
		if not _battle.get("stalemate", false):
			_battle["hp"] = hp           # 收工时还剩多少血、打到第几回合（报告里看差多远）
			_battle["turn"] = int(b.logic.turn)
		if not _battle.has("frame0"):
			_battle["frame0"] = Engine.get_process_frames()
		if Engine.get_process_frames() - int(_battle.frame0) > battle_give_up_frames:
			aborted = "一场战斗 %d 帧还没打完也逃不掉（地图 %d）" % [battle_give_up_frames, _battle.map]
			return
	if mode == "climb" and _battle != null and int(b.logic.turn) >= stalemate_turns and not _battle.get("stalemate", false):
		# 认输：按「游戏结束」收场（同敌群事件里的游戏结束指令），之后照全灭的流程回标题读档。
		# 不直接切场景：战斗的协程还悬着，退出时引擎会报资源没释放。
		stalemates += 1
		_mark("stalemate")
		_battle["stalemate"] = true
		_battle["hp"] = hp
		_battle["turn"] = int(b.logic.turn)
		_log("僵局：打到第 %d 回合敌人还剩 %d 血，放弃这一场" % [int(b.logic.turn), int(hp)])
		b.logic.game_over = true
		await _frames(6)
		return
	if b.logic.auto:
		# 自动战斗里也有要按键才走的消息（「被击败了」、逃跑、战斗事件的对话）
		var bm = b.get("message")
		if bm != null and is_instance_valid(bm) and bm.is_busy():
			await _tap("accept")
		else:
			await _frames(6)
		return
	if mode == "climb" and _battle != null and _battle.actions > climb_manual_actions:
		var btn = b.get("auto_btn")
		var clicks := int(_battle.get("auto_clicks", 0))
		if btn != null and is_instance_valid(btn) and btn.is_visible_in_tree() and clicks < 3:
			_battle["auto_clicks"] = clicks + 1
			await _click(btn.get_global_rect().get_center())
			await _frames(3)
			return
		_battle.assist = true            # 按钮点不到：直接开自动（报告里看得出来）
		b.logic.auto = true
		return
	if mode != "climb" and _battle != null and _battle.actions == battle_manual_actions + 1:
		if hp <= float(_battle.hp0) * 0.5:
			_battle.assist = true
			b.logic.auto = true
			_log("战斗超过手动步数，敌人血量过半已掉，打开自动")
			return
		_battle["escaping"] = true
		_mark("escape_tried")
		_log("战斗超过手动步数，敌人血量几乎没掉，改选逃跑")
	var cmd = b.cmd_win
	if _battle != null and _battle.get("escaping", false) and cmd != null and is_instance_valid(cmd) and cmd.active and cmd.is_visible_in_tree() and str(b._target_mode) == "":
		var list = b.list_win
		if list != null and is_instance_valid(list) and list.active and list.is_visible_in_tree():
			await _tap("cancel")
			return
		var want := -1
		for i in cmd.entries.size():
			if str(cmd.entries[i].get("text", "")).contains("逃跑") and bool(cmd.entries[i].get("enabled", true)):
				want = i
		if want < 0:
			_battle.escaping = false     # 这场不能逃：只好自动打
			_battle.assist = true
			b.logic.auto = true
			return
		if int(cmd.index) != want:
			await _tap("down" if want > int(cmd.index) else "up")
			return
	await _tap("accept")
	await _frames(3)


# ---------------------------------------------------------------- 爬塔

## 全灭（出了结束画面）：这一层记一次失败，下次先挂机练级；输太多次就收工
func _on_defeat() -> void:
	var row := _floor_row()
	if not _dg.is_empty():
		# 输给副本首领（或副本里的小怪）：不算守层者的失败；输多了这一层就不再去刷
		dungeon_defeats += 1
		row["dungeon_defeats"] = int(row.get("dungeon_defeats", 0)) + 1
		var tier := int(_dg.get("tier", 0))
		_log("副本里没打赢：第 %d 层第 %d 次（%s）" % [_floor, row.dungeon_defeats, TIER_NAMES[clampi(tier, 0, 3)]])
		if tier > 0:
			_tier_cap[_floor] = tier - 1           # 这一档打不过：下次降一档
		else:
			row["dungeon_base_defeats"] = int(row.get("dungeon_base_defeats", 0)) + 1
			if int(row.dungeon_base_defeats) >= farm_max_defeats:
				_farm_block[_floor] = "副本首领普通难度也打不过（输了 %d 次，队伍等级 %s）" % [int(row.dungeon_base_defeats), str(_levels())]
				_need_farm = 0
		_dg = {}
		return
	defeats += 1
	row["defeats"] = int(row.get("defeats", 0)) + 1
	_need_grind = climb_grind_base * int(pow(2, mini(int(row.defeats) - 1, 6)))   # 最多翻到 384 场
	if farm_enabled and not _farm_block.has(_floor):
		_need_farm = farm_base * int(row.defeats)
	_log("全灭：第 %d 层第 %d 次，下次先练 %d 场、刷 %d 次副本首领" % [_floor, row.defeats, _need_grind, _need_farm])
	if int(row.defeats) >= climb_max_defeats and pass_after <= 0:
		climb_stop = "第 %d 层守层者打不过：输了 %d 次，中间挂机练了 %d 场、打倒副本首领 %d 次%s，队伍等级 %s" % [_floor, row.defeats,
			int(row.get("grind_battles", 0)), int(row.get("dungeon_kills", 0)), ("（%s）" % str(_farm_block[_floor])) if _farm_block.has(_floor) else "", str(_levels())]


## 记录一次守层者试打是真打还是读缓存（T995 P1-2：每层与顶层分开计数）
func _note_guardian_sample() -> void:
	if ff == null:
		return
	var row0 := _floor_row()
	var is_cached := bool(ff.last_sample.get("cached", false))
	var k := "sample_cached" if is_cached else "sample_real"
	row0[k] = int(row0.get(k, 0)) + 1


## 守层者样本没打赢：记一次失败（报告每层一行的 sample_fights），照翻倍规则定下一轮加刷
func _sample_loss(gt: int) -> void:
	var row0 := _floor_row()
	row0["sample_defeats"] = int(row0.get("sample_defeats", 0)) + 1
	var fights: Array = row0.get("sample_fights", [])
	fights.append(ff.last_sample.duplicate(true))
	row0["sample_fights"] = fights
	sample_defeats += 1
	var tag := "读缓存" if bool(ff.last_sample.get("cached", false)) else "真打"
	_log("快进：守层者（敌群 %d）无画面样本(%s)没打赢（%d 回合，回合末净打掉 %d%%，累计最多 %d%%，单回合最多 %d%%），记一次失败、再加刷" % [
		gt, tag, int(ff.last_sample.get("turns", 0)), int(ff.last_sample.get("dealt_pct", 0)),
		int(ff.last_sample.get("peak_pct", 0)), int(ff.last_sample.get("turn_peak_pct", 0))])
	_mark("guardian_sample_loss")
	_on_defeat()


## 检查就地加刷循环是否已超总时限（子类可覆写同时检查单层时限）
func _retry_timed_out() -> bool:
	return max_msec > 0 and Time.get_ticks_msec() - _t0 >= max_msec
func _inline_growth(st: XState) -> void:
	var did := []
	if skill_upgrade_enabled:
		var su: Array = await Growth.upgrade_skills(st, null)
		growth_stats["skill_ups"] = int(growth_stats.skill_ups) + su.size()
		did.append_array(su)
	if training_enabled:
		var tr: Array = Growth.train(st)
		growth_stats["trains"] = int(growth_stats.trains) + tr.size()
		did.append_array(tr)
	if jinran_enabled:
		var jr: Array = Growth.jinran(st)
		growth_stats["jinran_ups"] = int(growth_stats.jinran_ups) + jr.size()
		did.append_array(jr)
	if qiyin_enabled:
		var qy: Array = Growth.qiyin(st)
		growth_stats["qiyin_ops"] = int(growth_stats.qiyin_ops) + qy.size()
		did.append_array(qy)
	if equip_enabled:
		var ch: Array = Growth.equip_direct(st)
		equip_passes += 1
		equip_changes += ch.size()
		did.append_array(ch)
	if runewords_enabled:
		var rw: Array = Growth.runewords(st)
		growth_stats["rw_crafts"] = int(growth_stats.rw_crafts) + rw.size()
		did.append_array(rw)
	if upgrade_enabled:
		var up: Array = Growth.upgrade_gear(st)
		upgrade_uses += up.size()
		did.append_array(up)
	if orbs_enabled:
		var ob: Array = Growth.orbs(st)
		growth_stats["orb_ops"] = int(growth_stats.orb_ops) + ob.size()
		did.append_array(ob)
	if race_enabled:
		did.append_array(Growth.race(st))
	if daofa_enabled:
		var df: Array = Growth.daofa(st)
		growth_stats["daofa_ops"] = int(growth_stats.daofa_ops) + df.size()
		did.append_array(df)
	if feed_enabled:
		var fed: Array = Growth.feed_fabao(st)
		fabao_feeds += fed.size()
		did.append_array(fed)
	for line in did:
		_note_growth(str(line))


## 打过几场（实打＋快进）：大厅里「打过仗回来再做一遍」的那些戳用它
func _bcount() -> int:
	return battles.size() + (ff.settled if ff != null else 0)


## 快进（T238）：到了守层者那张图，先刷这一层的基础量（挂机练到等级上限、副本首领刷到王者档后再刷几次）；
## 输给守层者之后照原来的翻倍规则加刷（练级场数、副本首领次数）。做了返回 true（之后回大厅养成、存档，再来挑战）
func _ff_run(map: XMapScene, st: XState, floor: int) -> bool:
	if ff == null:
		ff = FastForward.new(self, _rng)
	var row := _floor_row()
	var grind_n := 0
	var until_cap := false
	var farm_n := 0
	var base := not _ff_base_done.has(floor)
	if base:
		_ff_base_done[floor] = true
		grind_n = ff_grind_max
		until_cap = true
		farm_n = ff_farm_max if farm_enabled else 0
	elif _need_grind > 0 or _need_farm > 0:
		grind_n = _need_grind
		farm_n = _need_farm if farm_enabled and not _farm_block.has(floor) else 0
	else:
		return false
	_need_grind = 0
	_need_farm = 0
	var key := "ff_base" if base else "ff_retry"
	if autosell_enabled:
		FastForward.autosell_setup(st)   # 挂机设置：比身上都差的品质战后自动卖（真人挂机的做法，不然背包几千件装备、每一步都变慢）
	var g: Dictionary = ff.grind(st, map.map_id, grind_n, until_cap) if grind_n > 0 else {"battles": 0, "stop": ""}
	row[key + "_grind"] = int(row.get(key + "_grind", 0)) + int(g.battles)
	_grind_total += int(g.battles)
	row["grind_battles"] = int(row.get("grind_battles", 0)) + int(g.battles)
	var kings := 0
	var runs := 0
	if int(g.get("drops", 0)) > 0 and equip_enabled:
		# 练级掉的装备先穿上再去量副本首领（不然量的是没换装的队伍）
		for line in Growth.equip_direct(st):
			_note_growth(str(line))
	for i in farm_n:
		if _retry_timed_out():
			break
		var d: Dictionary = await ff.dungeon_once(st, map.map_id, _buy_item)
		if not bool(d.ok):
			# 样本没打赢只是这一轮刷不动（变强后再试）；找不到入口、首领这种才算这一层不再刷
			if not str(d.why).contains("样本没打赢"):
				_farm_block[floor] = str(d.why)
			row["ff_dungeon_stop"] = str(d.why)
			break
		runs += 1
		dungeon_runs += 1
		dungeon_kills += 1
		row["dungeon_kills"] = int(row.get("dungeon_kills", 0)) + 1
		row["dungeon_top_tier"] = maxi(int(row.get("dungeon_top_tier", 0)), int(d.tier))
		if int(d.tier) == 3:
			kings += 1
		if base and kings >= ff_farm_kings:
			break
	row[key + "_dungeon"] = int(row.get(key + "_dungeon", 0)) + runs
	# T995：13 层起卡关加刷时，门已开则尝试刷一次本层深渊首领领战利品点，商人现身立刻抽装并还原地图（刷深渊与抽装分开记，P3-3）
	if abyss_enabled and not base and floor >= 13:
		var keep_map := int(st.map_id)
		var keep_run = st.flags.get(XAbyssMerchant.RUN_FLAG)
		var ab_res: Dictionary = await ff.abyss_once(st, floor)
		if bool(ab_res.get("ok", false)):
			growth_stats["abyss_runs"] = int(growth_stats.abyss_runs) + 1
			if bool(ab_res.get("merchant", false)):
				var drew: Array = Growth.abyss(st)
				growth_stats["abyss_ops"] = int(growth_stats.abyss_ops) + drew.size()
				for line in drew:
					_note_growth(str(line))
				st.map_id = keep_map
				if keep_run != null:
					st.flags[XAbyssMerchant.RUN_FLAG] = keep_run
				else:
					st.flags.erase(XAbyssMerchant.RUN_FLAG)
	if autosell_enabled:
		ff.sell_now(st)
	_mark("ff_done")
	_note_growth("快进%s：练级 %d 场（%s），副本首领 %d 次（王者 %d 次）%s" % ["基础量" if base else "加刷", int(g.battles), str(g.stop), runs, kings,
		("，副本停：" + str(row.get("ff_dungeon_stop", ""))) if row.has("ff_dungeon_stop") and runs < farm_n else ""])
	_equip_sig = null                  # 打到了新东西：回大厅把装备重新比一遍
	return true


func _levels() -> Array:
	var st := XState.current
	return st.members().map(func(a): return int(a.level)) if st != null else []


func _floor_row() -> Dictionary:
	if floor_log.is_empty() or int(floor_log[-1].floor) != _floor:
		floor_log.append({"floor": _floor, "tick": ticks, "frames": Engine.get_process_frames(),
			"msec": Time.get_ticks_msec() - _t0, "defeats": 0, "grind_battles": 0, "levels": _levels(), "brand": _brand_row()})
	return floor_log[-1]


## 到新一层时每个人的烙印（T121 第十一节第 3 步「记每段末每个人的烙印和段」）：[id, 职责, 刻没刻, 第几段, 烙印%]；烙印关着为空
func _brand_row() -> Array:
	var st := XState.current
	if st == null or not XTianqiBrand.on(st):
		return []
	return st.members().map(func(a): return [int(a.actor_id), str(XTianqiBase.line_data().get("actors", {}).get(str(a.actor_id), {}).get("role", "")),
		XTianqiBrand.carved(a), XTianqiBrand.realm(a), snappedf(XTianqiBrand.pct(a), 0.01)])


## 事件当前页的指令里有没有某个选项字样（102 的选项文字）
func _has_choice(e: MVEvent, word: String) -> bool:
	for c in e.command_list():
		if int(c.get("code", 0)) == 102:
			for t in c.parameters[0]:
				if str(t).contains(word):
					return true
	return false


## 守层者：当前页会给「当前层数」加一的事件（打赢才走到那一句）
## 守层者事件当前页开战的敌群号（没有返回 0）
func _guardian_troop(map: XMapScene) -> int:
	var e := _find_event(map, _is_guardian)
	if e == null:
		return 0
	for c in e.command_list():
		if int(c.get("code", 0)) == 301 and int(c.parameters[0]) == 0:
			return int(c.parameters[1])
	return 0


func _is_guardian(e: MVEvent) -> bool:
	if e.erased or e.page.is_empty() or e.trigger() != 0:
		return false
	var fight := false
	var advance := false
	for c in e.command_list():
		var code := int(c.get("code", 0))
		if code == 301:
			fight = true
		elif code == 122 and int(c.parameters[0]) == FLOOR_VAR and int(c.parameters[1]) == FLOOR_VAR and int(c.parameters[2]) == 1:
			advance = true
	return fight and advance


func _find_event(map: XMapScene, test: Callable) -> MVEvent:
	for e in map.events:
		if not e.erased and not e.page.is_empty() and test.call(e):
			return e
	return null


## 把某个事件设成目标（站哪一格、朝哪边）；走不到返回 false
func _aim(map: XMapScene, e: MVEvent, intent: String) -> bool:
	var p: MVPlayer = map.player
	var tm = p.tilemap
	var dist: Dictionary = _bfs(p).dist
	var stand := Vector2i(-1, -1)
	var face := 0
	var steps := INF
	if e.is_normal_priority():
		for d in [2, 4, 6, 8]:
			var c: Vector2i = tm.round_cell(e.grid - MVCharacter.dir_offset(d))
			if dist.has(c) and dist[c] < steps:
				steps = dist[c]
				stand = c
				face = d
	elif dist.has(e.grid):
		stand = e.grid
	if stand.x < 0:
		return false
	var key := "%d:%d" % [map.map_id, e.event_id]
	if _target.get("key") != key:
		_visit(key)
		_log("爬塔目标 %s（%s）站 %s 朝 %d" % [key, intent, str(stand), face])
	_target = {"key": key, "event_id": e.event_id, "cell": stand, "face": face, "map": map.map_id}
	_intent = intent
	return true


## 爬塔时地图空闲这一步做什么。大厅：选族 → 治疗 → 存档 → 进塔门；塔里：要练级就挂机，否则去挑战守层者；
## 打完（层数变了）或这张图上没有守层者就按 1 回大厅。认不出局面时退回随便逛，靠看门狗兜底。
func _act_climb(obs: Dictionary) -> void:
	var map: XMapScene = obs.map
	var st := XState.current
	var floor := int(st.variable(FLOOR_VAR))
	if floor != _floor:
		if _floor >= 0 and floor > _floor:
			_mark("floor_%d_cleared" % _floor)
			_log("通过第 %d 层" % _floor)
			if fixed_random and XTianqi.draw_ready(st):
				XTianqi.draw_offer(st, _rng)     # 通关抽角色的候选也跟着种子走（游戏回大厅时沿用已掷出的这一组）
		_floor = floor
		_need_grind = 0
		_need_farm = farm_first if farm_enabled else 0
		_dg_fail = 0
		_dg_entry_tries = 0
		_lost_guardian = 0
		_floor_row()
	if not _floor_entry.has(map.map_id):
		_floor_entry[map.map_id] = floor
		_explore_here = 0
	# 挂机练级中：练够了、或有人倒下（游戏自己会停）就按 G 停
	if XHangUp.is_active(st):
		if battles.size() >= _grind_goal or st.members().any(func(a): return a.hp <= 0):
			await _tap("g", 3)
			await _frames(4)
		else:
			await _frames(8)
		return
	if _grind_goal >= 0:
		var row := _floor_row()
		row["grind_battles"] = int(row.get("grind_battles", 0)) + maxi(0, battles.size() - _grind_start)
		_grind_total += maxi(0, battles.size() - _grind_start)
		_grind_goal = -1
		_need_grind = 0
		_log("挂机练级结束，回大厅存档")
		await _hotkey_lobby(map)
		return
	if map.player.is_moving():
		await _frames(1)
		return
	if _equip_job != null:
		# 回到地图了：换装做完就收尾；菜单没开起来就再按几次，还不行就算了
		_equip_job.tries += 1
		if _equip_job.done or _equip_job.tries > 5:
			equip_passes += 1
			equip_changes += int(_equip_job.changes)
			_log("换装结束：换上 %d 件" % int(_equip_job.changes))
			if int(_equip_job.changes) > 0:
				_mark("equipped")
			_equip_job = null
			_equip_sig = _gear_sig(st)
		else:
			await _tap("cancel", 3)
			await _frames(6)
		return
	if map.map_id == LOBBY:
		_floor_entry = {LOBBY: floor}
		_exchange_ticks = 0
		await _climb_lobby(map, st)
	elif map.map_id == EXCHANGE:
		await _climb_exchange(map, st)
	else:
		await _climb_floor(map, st, floor)


func _hotkey_lobby(map: XMapScene) -> void:
	_target = {}
	_floor_entry.erase(map.map_id)
	await _tap("one", 3)
	await _frames(6)


func _climb_lobby(map: XMapScene, st: XState) -> void:
	var e: MVEvent = null
	if not debug_items.is_empty() and not milestones.has("debug_items"):
		_mark("debug_items")
		for id in debug_items:
			st.gain_item(int(id), int(debug_items[id]))
	if debug_floor > 0 and not _debug_floor_done and XRace.guide_chosen(st):
		_debug_floor_done = true
		st.set_variable(FLOOR_VAR, debug_floor)
		_mark("debug_floor_%d" % debug_floor)
		await _hotkey_lobby(map)
		return
	if not XRace.guide_chosen(st):
		e = _find_event(map, func(x): return str(x.data.get("note", "")) == "<CodexRaceGuide>")
		if e != null and _aim(map, e, "race"):
			await _goto_target(map)
			return
	var hurt: bool = st.members().any(func(a): return a.hp < a.mhp * 0.95)
	if not hurt:
		if _heal_last >= 0:
			_heal_fail.erase(_heal_last)     # 上一位治好了
			_heal_last = -1
	elif _heal_tries < 6:
		# 会治疗的 NPC 有好几位（有的十分钟才治一次、有的限次数、有的收钱）：挑没治好次数最少的那位，这位不行下次换一位
		var low := INF
		e = null
		for x in map.events:
			if not x.erased and not x.page.is_empty() and _has_choice(x, "治愈") and float(_heal_fail.get(x.event_id, 0)) < low:
				low = float(_heal_fail.get(x.event_id, 0))
				e = x
		if e != null and _aim(map, e, "heal"):
			if _arrived(map.player):
				_heal_tries += 1
				_heal_last = e.event_id
				_heal_fail[e.event_id] = int(_heal_fail.get(e.event_id, 0)) + 1
			await _goto_target(map)
			return
	if hurt and not milestones.has("saved_hurt_%d" % _floor):
		_mark("saved_hurt_%d" % _floor)      # 几位都没治好：只好带伤存档、带伤上（小结里看得到）
		_log("大厅里没治好：%s" % str(st.members().map(func(a): return [int(a.hp), int(a.mhp)])))
	# 闭关回来：记下谁突破了
	if _zq_before != null:
		var now := _realms(st)
		if XTianqiBrand.on(st):
			var after_realms: Array = st.members().map(func(a): return XTianqiBrand.realm(a))
			for i in mini(after_realms.size(), _brand_realms_before.size()):
				if int(after_realms[i]) > int(_brand_realms_before[i]):
					brand_stands += 1
					_mark("brand_stand")
			if after_realms != _brand_realms_before:
				_note_growth("烙印立境", {"before": _brand_realms_before, "after": after_realms})
		if now != _zq_before:
			_mark("zhenqi_breakthrough")
			_note_growth("真气突破", {"before": _zq_before, "after": now})
		_zq_before = null
	# 真气：有人能突破或有奖励没选，就去闭关（同菜单「真气」；对话和选项照常按键）
	if zhenqi_enabled and _zhenqi_wanted(st):
		if XTianqiBrand.on(st):
			_brand_visits[_floor] = int(_brand_visits.get(_floor, 0)) + 1
			_brand_realms_before = st.members().map(func(a): return XTianqiBrand.realm(a))
		_zq_before = _realms(st)
		_zq_visit = 0
		_target = {}
		_intent = "zhenqi"
		_log("去闭关")
		map.run_zhenqi_retreat()
		await _frames(4)
		return
	# 背包里的装备变了（打到新的）：打开菜单去装备页，把更好的穿上
	if equip_enabled:
		var gsig := _gear_sig(st)
		if gsig != _equip_sig and ff_enabled:
			# 快进局：直接调装备页背后的换装（XEquipment.change），不逐键点（一次按键换装要几千步）
			_equip_sig = gsig
			var ch: Array = Growth.equip_direct(st)
			equip_passes += 1
			equip_changes += ch.size()
			for line in ch:
				_note_growth(str(line))
			if not ch.is_empty():
				_mark("equipped")
			_equip_sig = _gear_sig(st)
			gsig = _equip_sig
		if gsig != _equip_sig:
			_equip_sig = gsig
			_equip_job = {"actor": 0, "row": 0, "started": false, "want": -1, "changes": 0, "ticks": 0, "done": false, "tries": 0}
			_log("去装备页看看有没有更好的装备")
			await _tap("cancel", 3)
			await _frames(6)
			return
	# 宝珠、种族进阶、以及 T995 十条自动养成：每次回大厅（打过仗之后）看一遍，有材料就用掉
	# T995 P2-3：先做符文之语（且 upgrade_gear 内部跳过符石并为符文之语留孔），再填普通强化石
	var gstamp := [int(st.variable(FLOOR_VAR)), _bcount()]
	if gstamp != _growth_stamp:
		_growth_stamp = gstamp
		var did := []
		if skill_upgrade_enabled:
			var su: Array = await Growth.upgrade_skills(st, map.ui)
			growth_stats["skill_ups"] = int(growth_stats.skill_ups) + su.size()
			did.append_array(su)
		if training_enabled:
			var tr: Array = Growth.train(st)
			growth_stats["trains"] = int(growth_stats.trains) + tr.size()
			did.append_array(tr)
		if jinran_enabled:
			var jr: Array = Growth.jinran(st)
			growth_stats["jinran_ups"] = int(growth_stats.jinran_ups) + jr.size()
			did.append_array(jr)
		if qiyin_enabled:
			var qy: Array = Growth.qiyin(st)
			growth_stats["qiyin_ops"] = int(growth_stats.qiyin_ops) + qy.size()
			did.append_array(qy)
		if runewords_enabled:
			var rw: Array = Growth.runewords(st)
			growth_stats["rw_crafts"] = int(growth_stats.rw_crafts) + rw.size()
			did.append_array(rw)
		if orbs_enabled:
			var ob: Array = Growth.orbs(st)
			growth_stats["orb_ops"] = int(growth_stats.orb_ops) + ob.size()
			did.append_array(ob)
		if race_enabled:
			did.append_array(Growth.race(st))
		if daofa_enabled:
			var df: Array = Growth.daofa(st)
			growth_stats["daofa_ops"] = int(growth_stats.daofa_ops) + df.size()
			did.append_array(df)
		if trumpet_enabled:
			var tp: Array = await Growth.trumpet(st, map.ui)
			growth_stats["trumpets"] = int(growth_stats.trumpets) + tp.size()
			did.append_array(tp)
		if secrets_enabled:
			var sc: Array = await Growth.secrets(st, map.ui)
			growth_stats["secret_ops"] = int(growth_stats.secret_ops) + sc.size()
			did.append_array(sc)
		if feed_enabled:
			var fed: Array = Growth.feed_fabao(st)
			fabao_feeds += fed.size()
			did.append_array(fed)
		if formation_enabled:
			var fm: Array = Growth.formation(st)
			if not fm.is_empty():
				formations += 1
				Growth.clear_equip_cache()
				_equip_sig = null          # 换了人：装备重新分一遍
				_mark("formation_changed")
			did.append_array(fm)
		if advance_enabled:
			var adv: Array = Growth.advance(st)
			advances += adv.size()
			did.append_array(adv)
		if bag_enabled:
			_use_queue.append_array(Growth.bag_uses(st, _bag_tried, _bag_boxes))
		for line in did:
			_note_growth(str(line))
		if not did.is_empty():
			_mark("growth_done")
	# 强化石（T238；T995 P2-3 放到符文之语之后，且跳过符石、为符文之语留孔）
	if upgrade_enabled:
		for line in Growth.upgrade_gear(st):
			upgrade_uses += 1
			_note_growth(str(line))
	# 抽奖：有券就去希禾那里选「自定义单抽」，数量填最多（数量框由 _act 里代填）
	var tickets := XCasinoBatch.stock(st)
	var lot_sig := [int(st.variable(FLOOR_VAR)), _bcount()]
	if lottery_enabled and tickets > 0 and tickets != _lottery_stamp and _lottery_can_round(lot_sig) \
			and (lottery_keep <= 0 or int(st.variable(XCasinoBatch.VAR_POINTS)) >= lottery_keep + 500):
		e = _find_event(map, func(x): return _has_choice(x, "自定义单抽"))
		if e != null and _aim(map, e, "lottery"):
			if _arrived(map.player):
				_lottery_stamp = tickets
				_lottery_mark_round(lot_sig)
			await _goto_target(map)
			return
		_lottery_stamp = tickets         # 找不到或走不到希禾：这批券先不管
	# 买来的、捡到的书、丹药、盒子先用掉
	if not _use_queue.is_empty():
		if st.peek_common_event() > 0:
			await _frames(4)             # 上一样东西带出来的事件还没跑：等它
			return
		var u: Dictionary = _use_queue.pop_front()
		var who: XActor = st.actor(int(u.actor))
		var used: int = await Growth.use_item(map.ui, st, int(u.id), who, int(u.n))
		var kind := str(u.get("kind", ""))
		if kind == "":
			spend_uses += used
		else:
			bag_uses += used
			if kind == "box":
				_bag_boxes[int(u.id)] = int(st.variable(FLOOR_VAR))
			elif used <= 0:
				_bag_tried["%d:%d" % [int(u.id), int(u.actor)]] = true
		if used > 0 or kind == "":
			_note_growth("%s 用 %s×%d" % [who.display_name(), str(XDB.rec("Items", int(u.id)).get("name", u.id)), used])
		if used > 0:
			_mark("item_used" if kind == "" else "bag_used")
		await _frames(2)
		return
	# 肝帝积分换人道意志碎片（绪绪）：积分够最便宜的一档就去；换到了把店重新逛一遍（人族首领的功法、丹药、法宝用碎片买）
	var points := int(st.variable(XCasinoBatch.VAR_POINTS))
	if fragments_enabled and spend_enabled and points >= FRAG_MIN and points != _frag_stamp:
		e = _find_event(map, func(x): return _has_choice(x, "人道意志碎片"))
		if e != null and _aim(map, e, "fragments"):
			if _arrived(map.player):
				_frag_stamp = points
			await _goto_target(map)
			return
		_frag_stamp = points
	# 花钱：每次打过仗回大厅逛一轮店
	if spend_enabled:
		var sstamp := [int(st.variable(FLOOR_VAR)), _bcount()]
		if sstamp != _shop_stamp:
			_shop_stamp = sstamp
			_shop_done = {}
			_shop_visits = {}
			_shop_exh = {}
			_shop_tries = {}
			_shop_bought = {}
		if ff_enabled and direct_shop and not _shop_done.has(-1):
			# 直接买入（T272）：整轮店在一帧里办完，不走 800 来步
			_shop_done[-1] = true
			if shopper == null:
				shopper = Shopper.new()
			var sres: Dictionary = await shopper.run(map, st, advance_enabled, Callable())
			for line in sres.lines:
				_note_growth(str(line))
			_use_queue.append_array(sres.uses)
			spend_buys += int(sres.bought)
			if int(sres.bought) > 0:
				_mark("shop_bought")
			return
		e = null if (ff_enabled and direct_shop) else _next_shop(map, st)
		if e != null:
			_shop_event = e.event_id
			if _arrived(map.player):
				_shop_visits[e.event_id] = int(_shop_visits.get(e.event_id, 0)) + 1
				_shop_last = ""
			await _goto_target(map)
			return
		# 法宝：出战的人有谁没戴，每层去一趟兑换大厅（快进局直接买：不传送、不走路，T272）
		if ff_enabled and direct_shop and _exchange_floor != int(st.variable(FLOOR_VAR)) and ((fabao_enabled and Growth.lacks_fabao(st)) or _want_lamps(st) or _want_blood(st)):
			_exchange_floor = int(st.variable(FLOOR_VAR))
			if shopper == null:
				shopper = Shopper.new()
			var xres: Dictionary = await shopper.run_map(EXCHANGE, st, advance_enabled)
			for line in xres.lines:
				_note_growth(str(line))
			_use_queue.append_array(xres.uses)
			spend_buys += int(xres.bought)
			_heads_seen = Growth.heads(st)
			_growth_stamp = null
			_equip_sig = null
			_mark("exchange_direct")
			return
		if not (ff_enabled and direct_shop) and _exchange_floor != int(st.variable(FLOOR_VAR)) and ((fabao_enabled and Growth.lacks_fabao(st)) or _want_lamps(st) or _want_blood(st)):
			e = _transfer_event(map, EXCHANGE)
			if e != null and _aim(map, e, "exchange"):
				await _goto_target(map)
				return
			_exchange_floor = int(st.variable(FLOOR_VAR))   # 走不到传送点：这一层不去了
	# 进门前存档（快捷键 ~）：全灭回标题后从这里接着来
	var stamp := [int(st.variable(FLOOR_VAR)), _bcount()]
	if stamp != _save_stamp:
		_save_stamp = stamp
		_heal_tries = 0
		var before := map.toasts.size()
		await _tap("tilde", 3)
		await _frames(10)
		if is_instance_valid(map) and map.toasts.size() > before:
			_mark("saved")
			# 接着玩用：把刚存的档另抄一份到快照目录 saves/（每层留最近一次进门前的），下次用 --vp-resume 从这一层接着爬
			if snapshot_dir != "" and XSave.current_slot >= 1 and FileAccess.file_exists(XSave.path(XSave.current_slot)):
				DirAccess.make_dir_recursive_absolute(snapshot_dir.path_join("saves"))
				DirAccess.copy_absolute(ProjectSettings.globalize_path(XSave.path(XSave.current_slot)), snapshot_dir.path_join("saves").path_join("floor_%d_%d.json" % [int(st.variable(FLOOR_VAR)), rng_seed]))
		return
	e = _find_event(map, func(x): return _has_choice(x, "进入该层"))
	if e != null:
		_door_id = e.event_id
	elif _door_id > 0:
		# 过了 20 层塔门换了一页：不再问「进入该层」，调查就直接送进去。认之前记下的那扇门
		e = _find_event(map, func(x): return x.event_id == _door_id)
	if e != null and _aim(map, e, "enter"):
		var sig := [int(st.variable(FLOOR_VAR)), _bcount()]
		if _bump_door_idle(sig, _arrived(map.player)):
			climb_stop = "塔门连着 %d 次只回对话、不开打（层数变量 %d；塔顶或下一层还没做）" % [DOOR_IDLE_MAX, int(sig[0])]
			_log(climb_stop)
			return
		await _goto_target(map)
		return
	# 门走不到或认不出：退回随便逛
	_intent = ""
	await _act_map({"map": map})


## T432：塔门空转计数只在到达门前互动时递增（避免 28 层等 0 场快进后走两趟去塔门的脚步超过 DOOR_IDLE_MAX 被误杀）
func _bump_door_idle(sig: Array, arrived: bool) -> bool:
	if not arrived:
		return false
	_door_idle = [sig, int(_door_idle[1]) + 1] if sig == _door_idle[0] else [sig, 1]
	return int(_door_idle[1]) > DOOR_IDLE_MAX


## T432：同一回大厅希禾抽奖轮数上限（低于 msg_loop_limit，防积分高时原地连抽 80 轮被对话循环保护中止）
func _lottery_can_round(sig: Array) -> bool:
	return sig != _lottery_rounds[0] or int(_lottery_rounds[1]) < LOTTERY_ROUNDS_MAX


func _lottery_mark_round(sig: Array) -> void:
	_lottery_rounds = [sig, int(_lottery_rounds[1]) + 1] if sig == _lottery_rounds[0] else [sig, 1]


func _gear_sig(st: XState) -> Array:
	return [XItemScene.bag_gear("weapon").size(), XItemScene.bag_gear("armor").size(), st.party.duplicate()]


func _equip_scene(menu: Node) -> XEquipScene:
	for c in menu.get_children():
		if c is XEquipScene and not c.is_queued_for_deletion():
			return c
	return null


## 候选里哪一件最值得换上：按智能换装综合评分（角色定位＋预览属性＋官方 XPower.equipment），不按品质硬选。
## 返回候选序号；都不比身上的好返回 -1。
func _best_candidate(eq: XEquipScene) -> int:
	var a := eq.actor()
	var cands: Array = eq.candidates()
	var best := -1
	var best_score := 0.02
	for i in cands.size():
		var rec: Dictionary = cands[i].rec
		if rec.is_empty() or XEquipment.dual_blocked(a, eq._slot, rec):
			continue
		var score: float = Growth.smart_equip_score(XState.current, a, eq._slot, rec)
		if score > best_score:
			best_score = score
			best = i
	return best


## 换装（菜单已经开着）：主菜单选「装备」→ 选人 → 装备页里逐个槽位看候选，有更好的就换上 → E 换下一个人 → 全队看完退出来。
## 全程只按键：上下挪光标、确定、取消、E。
func _act_equip(obs: Dictionary) -> void:
	var job: Dictionary = _equip_job
	job.ticks += 1
	var menu := _find_ui(obs.map, XMenu)
	if menu == null or job.ticks > 4000:
		job.done = true
		await _tap("cancel")
		await _frames(3)
		return
	var eq := _equip_scene(menu)
	if eq == null:
		if job.done:
			await _tap("cancel")
			await _frames(3)
			return
		match str(menu._mode):
			"command":
				if menu.skin != null:  # 天启篇新界面主菜单（XSkinMainMenu，第 1A 批）：左右换组到「装备」组，确定直接进
					var sk: XSkinMainMenu = menu.skin
					var gw := -1
					for g in sk.groups.size():
						if (sk.groups[g].items as Array).any(func(it): return str(it.get("cmd", "")) == "equip"):
							gw = g
					if gw < 0:
						job.done = true
					elif str(sk.current_item().get("cmd", "")) != "equip":
						await _tap("right" if gw > sk.gi else "left")
					else:
						await _tap("accept")
						await _frames(3)
					return
				var want: int = menu.command_names().find("装备")
				if want < 0:
					job.done = true
				elif int(menu._cmd_index) != want:
					await _tap("down" if want > int(menu._cmd_index) else "up")
				else:
					await _tap("accept")
					await _frames(3)
			"actor":
				await _tap("accept")
				await _frames(4)
			_:
				await _tap("cancel")
		return
	var party_n: int = XState.current.party.size()
	match str(eq._mode):
		"command":
			if job.started:
				job.started = false
				job.actor += 1
				job.row = 0
			if job.done or int(job.actor) >= party_n:
				job.done = true
				await _tap("cancel")
				await _frames(3)
			elif int(job.actor) > 0 and int(job.get("switched", 0)) < int(job.actor):
				job["switched"] = int(job.actor)
				await _tap("e")                 # 下一个人
				await _frames(2)
			elif int(eq._cmd) != 0:
				await _tap("up")
			else:
				job.started = true
				await _tap("accept")
		"slot":
			var view: Array = eq.slot_view()
			if int(job.row) >= view.size():
				# 天启篇新界面（XSkinEquipPage，第 1C 批）没有指令窗、开页就在栏位上：
				if eq.skin != null and int(job.actor) + 1 < party_n:
					job.actor += 1                   # 这个人换完了，E 换下一个人（回到栏位第一栏）
					job.row = 0
					await _tap("e")
					await _frames(2)
					return
				if eq.skin != null:
					job.done = true
				await _tap("cancel")
				return
			var row: int = eq._slot_row()
			if row != int(job.row):
				await _tap("down" if int(job.row) > row else "up")
				return
			var best := _best_candidate(eq) if XEquipment.can_change(eq.actor(), eq._slot) else -1
			if best < 0:
				job.row += 1
				return
			job.want = best
			await _tap("accept")
		"item":
			var n: int = eq.candidates().size()
			var cur := int(eq._item_index)
			var want := int(job.want)
			if want < 0 or want >= n:
				await _tap("cancel")
				job.row += 1
			elif cur != want:
				# 列表首尾相接：走近的那一边
				var down := posmod(want - cur, n)
				await _tap("down" if down <= n - down else "up")
			else:
				await _tap("accept")
				await _frames(2)
				job.changes += 1
				job.row += 1
				job.want = -1


var _grind_start := 0

func _climb_floor(map: XMapScene, st: XState, floor: int) -> void:
	if XDungeon.inside(st):
		await _climb_dungeon(map, st, floor)
		return
	if not _dg.is_empty():
		# 从副本出来了（领完奖被送回来，或逃离）：记一笔，回大厅治疗、存档、换装
		_finish_dungeon()
		await _hotkey_lobby(map)
		return
	# 进来之后层数变了＝这层打完了：回大厅去下一层
	if int(_floor_entry.get(map.map_id, floor)) != floor:
		# 先回头找守层者：打赢后它那一页有「购买物品」「向守层者索要礼物」（13 层起）
		if guard_shop_enabled and spend_enabled and not _gshop_done.has(map.map_id):
			var gs := _find_event(map, func(x): return _has_choice(x, "向守层者索要礼物"))
			var gkey: int = map.map_id * 1000 + (gs.event_id if gs != null else 0)
			if gs != null and ff_enabled and direct_shop:
				# 快进局直接买（T272）：不回头走到守层者跟前
				if shopper == null:
					shopper = Shopper.new()
				var gres: Dictionary = await shopper.run(map, st, advance_enabled, func(x): return x != gs)
				for line in gres.lines:
					_note_growth(str(line))
				_use_queue.append_array(gres.uses)
				spend_buys += int(gres.bought)
				_gshop_done[map.map_id] = true
				guard_shops += 1
				_growth_stamp = null
			elif gs == null or _shop_done.has(gkey) or int(_shop_visits.get(gkey, 0)) >= 8 or not _aim(map, gs, "shop"):
				_gshop_done[map.map_id] = true
				if gs != null:
					guard_shops += 1
					_growth_stamp = null      # 买了祝福石：回大厅把种族进阶再过一遍
			else:
				_shop_event = gkey
				if _arrived(map.player):
					_shop_visits[gkey] = int(_shop_visits.get(gkey, 0)) + 1
					_shop_last = ""
				await _goto_target(map)
				return
		await _hotkey_lobby(map)
		return
	if ff_enabled and _dg.is_empty() and _find_event(map, _is_guardian) != null and await _ff_run(map, st, floor):
		await _hotkey_lobby(map)          # 快进完回大厅：治疗、换装、养成、逛店、存档，再来挑战
		return
	# 快进局的守层者闸（T238）：挑战之前先在无画面战斗逻辑里把守层者打一场（同副本首领的样本闸，40 回合）；
	# 没打赢就记一次失败、按翻倍规则再快进加刷，不开画面打。打赢了、或已经输到放水那一次，才开画面实打。
	# 开画面打满 40 回合的僵局一场要一两万帧，是快进局最大的耗时（11-19 实测）。测量档照样在第一次挑战前写（闸之前）
	if ff_enabled and ff_retry_gate and _dg.is_empty() and _need_grind <= 0 and _need_farm <= 0:
		var gt := _guardian_troop(map)
		var cap := pass_after if pass_after > 0 else climb_max_defeats
		if gt > 0:
			_snapshot(st, floor)
		if gt > 0 and int(_floor_row().get("defeats", 0)) < cap - (1 if pass_after <= 0 else 0):
			var won_sample := ff.sample(st, gt)
			_note_guardian_sample()
			if not won_sample:
				_sample_loss(gt)
				if ff_inline_retry:
					# 就地连着加刷（T238 第三棒）：样本没打赢就在这里快进加刷、直接调换装／强化石／宝珠／种族／喂法宝，再量样本，
					# 赢了或输到放水那一次才回大厅一趟（逛店、进阶、抽奖、存档）再开画面打。原来每输一次都回大厅走一整轮，一层五六趟
					while true:
						if _retry_timed_out():
							break
						await _ff_run(map, st, floor)
						await _inline_growth(st)
						if _retry_timed_out() or climb_stop != "" or int(_floor_row().get("defeats", 0)) >= cap - (1 if pass_after <= 0 else 0):
							break
						var retry_won := ff.sample(st, gt)
						_note_guardian_sample()
						if retry_won:
							break
						_sample_loss(gt)
					await _hotkey_lobby(map)
				return
	if _need_farm > 0 and _need_grind <= 0 and await _go_dungeon(map, st, floor):
		return
	var g := _find_event(map, _is_guardian)
	if g == null:
		# 这张图上没有守层者（支线地图、城镇，或守层者在别的图）：逛一阵找路，找不到就回大厅
		_explore_here += 1
		if _explore_here > climb_explore_ticks:
			_lost_guardian += 1
			_mark("guardian_not_found_floor_%d" % floor)
			if _lost_guardian >= 3:
				climb_stop = "第 %d 层找不到守层者（地图 %d 一带逛了三轮）" % [floor, map.map_id]
				return
			await _hotkey_lobby(map)
			return
		_intent = ""
		await _act_map({"map": map})
		return
	if _need_grind > 0:
		if map.map_data.get("encounterList", []).is_empty():
			_need_grind = 0          # 这张图没有遇敌，练不了：直接再挑战
			return
		_grind_start = battles.size()
		_grind_goal = battles.size() + _need_grind
		_mark("grind_started")
		_log("挂机练级 %d 场" % _need_grind)
		await _tap("g", 3)
		await _frames(6)
		if not XHangUp.is_active(st):
			_grind_goal = -1         # 没开起来（弹了提示）：下一步对话会被按掉，再挑战
			_need_grind = 0
		return
	if _aim(map, g, "challenge"):
		_snapshot(st, floor)
		if _arrived(map.player):
			_floor_row()["challenges"] = int(_floor_row().get("challenges", 0)) + 1
			_mark("guardian_challenged")
		await _goto_target(map)
		return
	_intent = ""
	await _act_map({"map": map})


# ---------------------------------------------------------------- 副本首领（养成：真气、抽奖券、神秘珠、进阶石的来源）

func _note_growth(what: String, detail = null) -> void:
	growth_log.append({"tick": ticks, "floor": _floor, "what": what, "detail": detail})
	_log("养成：%s %s" % [what, str(detail) if detail != null else ""])


## 副本选档：选已开放的最高一档（打赢最高档才开下一档，开到「王者」那一页首领才给抽奖券、神秘珠和进阶石）；
## 在某一档输过就降一档。不是选档的选项返回 -1。
func _dungeon_tier_choice(choices: Array) -> int:
	var top := -1
	for i in choices.size():
		if str(choices[i]).ends_with("难度"):
			top = i
	return mini(top, int(_tier_cap.get(_floor, 3))) if top >= 0 else -1


## 副本入口：有「挑战副本」并且会扣符文、关挂机的事件（XDungeon.entry_spec 认的那种）
func _is_dungeon_entry(e: MVEvent) -> bool:
	return not XDungeon.entry_spec(e.command_list()).is_empty()


## 副本首领：当前页按副本档位开关分页、并且会开战的事件；返回它的敌群号，不是首领返回 0
func _dungeon_boss_troop(e: MVEvent) -> int:
	var cond: Dictionary = e.page.get("conditions", {})
	var tiered := false
	for k in ["switch1", "switch2"]:
		if bool(cond.get(k + "Valid", false)) and int(cond.get(k + "Id", 0)) >= TIER_SWITCHES[0] and int(cond.get(k + "Id", 0)) <= TIER_SWITCHES[1]:
			tiered = true
	if not tiered:
		return 0
	for c in e.command_list():
		if int(c.get("code", 0)) == 301 and int(c.parameters[0]) == 0:
			return int(c.parameters[1])
	return 0


## 副本里往深处走的门：会换地图、不开战、也不是「逃离」的事件里，去得最少、走得到的那个
func _dungeon_door(map: XMapScene) -> MVEvent:
	var best: MVEvent = null
	var low := INF
	for x in map.events:
		if x.erased or x.page.is_empty() or _has_choice(x, "逃离"):
			continue
		var codes: Array = x.command_list().map(func(c): return int(c.get("code", 0)))
		if not codes.has(201) or codes.has(301):
			continue
		var n := float(event_visits.get("%d:%d" % [map.map_id, x.event_id], 0))
		if n < low:
			low = n
			best = x
	return best


## 按商店标价买东西（副本符文在大厅阿卡拉的店里卖；这里不走到店里去，直接按价扣钱）
func _buy_item(st: XState, id: int, n: int) -> bool:
	var price := int(XDB.rec("Items", id).get("price", 0)) * n
	if int(st.gold) < price:
		return false
	st.gain_gold(-price)
	st.gain_item(id, n)
	_note_growth("买 %s×%d" % [str(XDB.rec("Items", id).get("name", id)), n], {"gold": price})
	return true


## 某张地图上有没有副本入口（读地图数据，等于看向导里写的「副本在哪张图」）
func _map_has_entry(map_id: int) -> bool:
	if not _entry_cache.has(map_id):
		var found := false
		if FileAccess.file_exists(XDB.BASE + "maps/Map%03d.json" % map_id):
			for ev in XDB.map(map_id).get("events", []):
				if ev is Dictionary:
					for pg in ev.get("pages", []):
						if not XDungeon.entry_spec(pg.get("list", [])).is_empty():
							found = true
		_entry_cache[map_id] = found
	return _entry_cache[map_id]


## 在楼层地图上去副本入口：要重置先选「重置副本」，再选「挑战副本」。去不了返回 false（并记下这一层不再刷的原因）
func _go_dungeon(map: XMapScene, st: XState, floor: int) -> bool:
	var ent := _find_event(map, _is_dungeon_entry)
	var why := ""
	if ent == null:
		# 入口不在这张图上：看有没有通到「有副本入口的地图」的门（向导里写的「训练场→伐木者小屋」这种）
		var door := _find_event(map, func(x): return x.command_list().any(func(c):
			return int(c.get("code", 0)) == 201 and int(c.parameters[0]) == 0 and int(c.parameters[1]) != map.map_id and _map_has_entry(int(c.parameters[1]))))
		if door != null and _dg_entry_tries <= 12 and _aim(map, door, "door"):
			if _arrived(map.player):
				_dg_entry_tries += 1
			await _goto_target(map)
			return true
		why = "地图 %d 上没有副本入口，也没有通到副本入口的门" % map.map_id
	elif _dg_entry_tries > 12:
		why = "副本入口试了 %d 次进不去" % _dg_entry_tries
	else:
		var rune := int(XDungeon.entry_spec(ent.command_list()).rune)
		if st.item_count(rune) <= 0 and not _buy_item(st, rune, 5):
			why = "买不起副本符文"
	var sealed := int(st.variable(XDungeon.VAR_SEALED)) != 0
	if why == "" and not _aim(map, ent, "reset" if sealed else "dungeon"):
		why = "走不到副本入口"
	if why != "":
		_farm_block[floor] = why
		_need_farm = 0
		_log("这一层不刷副本：" + why)
		return false
	if _arrived(map.player):
		_dg_entry_tries += 1
		_dg_tier = 0                     # 入口只有普通一档时不出选档的选项
	await _goto_target(map)
	return true


## 副本里：去打首领；首领走不到就先清挡路的小怪；打倒后再调查它领奖（会被送回楼层）；迷路了走「逃离」
func _climb_dungeon(map: XMapScene, _st: XState, floor: int) -> void:
	if _dg.is_empty():
		_dg = {"floor": floor, "map": map.map_id, "tick": ticks, "steps": 0, "won": false, "tier": _dg_tier}
		_dg_entry_tries = 0
		dungeon_runs += 1
		_floor_row()["dungeon_runs"] = int(_floor_row().get("dungeon_runs", 0)) + 1
		_mark("dungeon_entered")
		_log("进了副本（地图 %d，%s）" % [map.map_id, TIER_NAMES[clampi(_dg_tier, 0, 3)]])
	_dg.steps += 1
	var e: MVEvent = null
	if int(_dg.steps) <= 1500:
		if not bool(_dg.won):
			e = _find_event(map, func(x): return _dungeon_boss_troop(x) > 0)
			if e != null and _aim(map, e, "boss"):
				_dg["boss_event"] = e.event_id
				_dg["boss_troop"] = _dungeon_boss_troop(e)
				await _goto_target(map)
				return
			# 首领不在这张图或走不到：打一只走得到的小怪开路
			for x in map.events:
				# 小怪＝调查就开打、没有选项的事件；带选项的（首领打倒后才出现的隐藏对手那种）不去惹
				var codes: Array = x.command_list().map(func(c): return int(c.get("code", 0))) if not x.page.is_empty() else []
				if not x.erased and x.trigger() == 0 and _dungeon_boss_troop(x) == 0 \
						and codes.has(301) and not codes.has(102) and _aim(map, x, "minion"):
					await _goto_target(map)
					return
			# 这张图清完了还没见到首领：往里走
			e = _dungeon_door(map)
			if e != null and _aim(map, e, "door"):
				await _goto_target(map)
				return
		elif _dg.has("boss_event"):
			e = _find_event(map, func(x): return x.event_id == int(_dg.boss_event))
			if e != null and _aim(map, e, "loot"):
				await _goto_target(map)
				return
	e = _find_event(map, func(x): return _has_choice(x, "逃离"))
	if e != null and _aim(map, e, "flee"):
		await _goto_target(map)
		return
	_intent = ""
	await _act_map({"map": map})


func _finish_dungeon() -> void:
	var row := _floor_row()
	if bool(_dg.get("won", false)):
		row["dungeon_kills"] = int(row.get("dungeon_kills", 0)) + 1
		row["dungeon_top_tier"] = maxi(int(row.get("dungeon_top_tier", 0)), int(_dg.get("tier", 0)))
		_need_farm = maxi(0, _need_farm - 1)
		_dg_fail = 0
		_log("副本首领打倒，还要刷 %d 次" % _need_farm)
	else:
		_dg_fail += 1
		_log("副本没打到首领就出来了（第 %d 次）" % _dg_fail)
		if _dg_fail >= 2:
			_farm_block[_floor] = "进了副本两次都没打到首领（地图 %d）" % int(_dg.map)
			_need_farm = 0
	_dg = {}


# ---------------------------------------------------------------- 真气（闭关）

## 出战的人里有没有该去闭关的：有突破奖励没选，或真气够、楼层门槛过了可以打瓶颈之战
func _zhenqi_wanted(st: XState) -> bool:
	if XTianqiBrand.on(st):
		return brand_enabled and not _brand_needs(st).is_empty() and int(_brand_visits.get(_floor, 0)) < 8
	for a in st.battle_members():
		var z := XZhenqi.state_of(st, a)
		if int(z.pending) > 0:
			return true
		if bool(z.canBreak) and int(_zq_trials.get(_floor, 0)) < zhenqi_max_trials:
			return true
	return false


## 闭关的选项怎么选：先领奖励（属性奖励选攻击／全属性）→ 能突破就打瓶颈之战（每次闭关一场）→ 离开
func _zhenqi_choice(choices: Array) -> int:
	var find := func(word: String) -> int:
		for i in choices.size():
			if str(choices[i]).contains(word):
				return i
		return -1
	if XTianqiBrand.on(XState.current):
		return _brand_choice(choices, find)
	for w in ["选择突破奖励", "攻击属性", "全属性", "［待选奖励］"]:
		if find.call(w) >= 0:
			return find.call(w)
	if _zq_visit < 1 and int(_zq_trials.get(_floor, 0)) < zhenqi_max_trials:
		for w in ["挑战瓶颈之战", "［可突破］"]:
			var i: int = find.call(w)
			if i >= 0:
				if w == "挑战瓶颈之战":
					_zq_visit += 1
					_zq_trials[_floor] = int(_zq_trials.get(_floor, 0)) + 1
					_mark("zhenqi_trial")
				return i
	var leave: int = find.call("离开")
	return leave if leave >= 0 else choices.size() - 1


## 烙印开着时闭关里要做的事（T298，Kyo 11-19 T272 报告：「烙印的刻印／立境虚拟玩家没做」）：
## 出战的人里没刻印的先刻印（不刻印烙印封顶 40%）；烙印涨到本段节点、能打心魔的，这一层还没打满 zhenqi_max_trials 次就挑战心魔。
## 返回 [{name, carve, stand}]
func _brand_needs(st: XState) -> Array:
	var out := []
	var trials_ok := int(_zq_trials.get(_floor, 0)) < zhenqi_max_trials
	for a in st.battle_members():
		var carve := not XTianqiBrand.carved(a)
		if carve and brand_outputs_only and str(XTianqiBase.line_data().get("actors", {}).get(str(a.actor_id), {}).get("role", "")) != "输出":
			carve = false
		var stand := trials_ok and XTianqiBrand.can_stand(a)
		if carve or stand:
			out.append({"name": a.display_name(), "carve": carve, "stand": stand})
	return out


func _brand_choice(choices: Array, find: Callable) -> int:
	var leave: int = find.call("离开")
	if leave < 0:
		leave = choices.size() - 1
	if choices.size() == 2 and str(choices[0]) == "刻印":
		brand_carves += 1
		_mark("brand_carve")
		return 0                      # 刻印确认框：「刻印」「再想想」
	var needs := _brand_needs(XState.current)
	if find.call("神兵试炼") >= 0:       # 闭关之所：按出战的人逐个点开（选项以名字开头）
		for n in needs:
			for i in choices.size():
				if str(choices[i]).begins_with(str(n.name) + " "):
					_brand_page_carve = bool(n.carve)
					return i
		return leave
	var i: int = find.call("进行刻印")     # 某人的页（T121：只刻输出时，点开这一页是为了打心魔的不刻）
	if i >= 0 and (_brand_page_carve or not brand_outputs_only):
		return i
	if _zq_visit < 1 and int(_zq_trials.get(_floor, 0)) < zhenqi_max_trials:
		i = find.call("挑战心魔")
		if i >= 0:
			_zq_visit += 1
			_zq_trials[_floor] = int(_zq_trials.get(_floor, 0)) + 1
			_mark("brand_trial")
			return i
	return leave


func _realms(st: XState) -> Array:
	return st.members().map(func(a): return int(XZhenqi.data(a).realm))


# ---------------------------------------------------------------- 地图探索

## 地图空闲：挑一个最少去过、走得到的事件，走过去按确定（接触类事件走上去）。没有目标就随便走一步。
func _act_map(obs: Dictionary) -> void:
	var map: XMapScene = obs.map
	var p: MVPlayer = map.player
	if p.is_moving():
		await _frames(1)
		return
	if _target.is_empty() or _target.get("map") != map.map_id:
		_plan(map)
		if _target.is_empty():
			await _tap(DIR_KEY[[2, 4, 6, 8][_rng.randi_range(0, 3)]], 6)
			return
	await _goto_target(map)


## 朝 _target 走一步；到了就互动
func _goto_target(map: XMapScene) -> void:
	var p: MVPlayer = map.player
	if _arrived(p):
		await _interact(map)
		return
	# 每一步都从现在的位置重新找路（按住方向键可能多走一格、路上的人会动），不照着一条算好的路硬走
	var d := _dir_toward(p, _target.cell)
	if d == 0:
		_target = {}
		return
	var from := p.grid
	Input.parse_input_event(_event(DIR_KEY[d], true))
	key_count += 1
	for i in 40:
		await get_tree().process_frame   # 按键要到画面帧才送达
		if p.grid != from or not is_instance_valid(map) or map.busy:
			break
	Input.parse_input_event(_event(DIR_KEY[d], false))
	await get_tree().process_frame
	if is_instance_valid(p) and p.grid == from:
		_block_count += 1
		if _block_count >= 3:        # 连着三次没走动（被挡）：换目标
			_block_count = 0
			_target = {}
	else:
		_block_count = 0


## 从玩家脚下广搜（和玩家同一套通行判定）。返回 {dist: 格 → 步数, prev: 格 → [上一格, 方向]}
func _bfs(p: MVPlayer) -> Dictionary:
	var tm = p.tilemap
	var dist := {p.grid: 0}
	var prev := {}
	var queue := [p.grid]
	var head := 0
	while head < queue.size() and queue.size() < 20000:
		var c: Vector2i = queue[head]
		head += 1
		for d in [2, 4, 6, 8]:
			if not p.can_pass_at(c, d):
				continue
			var to: Vector2i = tm.round_cell(c + MVCharacter.dir_offset(d))
			if dist.has(to):
				continue
			dist[to] = dist[c] + 1
			prev[to] = [c, d]
			queue.append(to)
	return {"dist": dist, "prev": prev}


## 去 cell 的第一步方向；走不到返回 0
func _dir_toward(p: MVPlayer, cell: Vector2i) -> int:
	var prev: Dictionary = _bfs(p).prev
	if not prev.has(cell):
		return 0
	var c := cell
	var d := 0
	while prev.has(c):
		d = prev[c][1]
		c = prev[c][0]
	return d


func _arrived(p: MVPlayer) -> bool:
	return p.grid == _target.cell


func _visit(key: String) -> void:
	event_visits[key] = int(event_visits.get(key, 0)) + 1


func _interact(map: XMapScene) -> void:
	var p: MVPlayer = map.player
	var face: int = _target.get("face", 0)
	if _target.has("click"):
		var pos: Vector2 = _target.click
		_target = {}
		await _click(pos)
		await _frames(4)
		return
	_mark("event_tried")
	if face != 0 and p.direction != face:
		await _tap(DIR_KEY[face], 3)   # 朝向事件（被挡着走不动，只转身；接触类事件这一下就触发）
		if observe().screen != "map":
			_target = {}
			return
	await _tap("accept", 3)
	await _frames(2)
	if verbose and is_instance_valid(map):
		_log("互动 %s 后：画面 %s 朝向 %d 位置 %s" % [str(_target.get("key")), observe().screen, map.player.direction, str(map.player.grid)])
	_target = {}


## 从玩家脚下广搜（和玩家同一套通行判定），给每个可触发事件算「站哪一格、朝哪边」，按去过的次数和距离挑一个
func _plan(map: XMapScene) -> void:
	var p: MVPlayer = map.player
	var tm = p.tilemap
	var dist: Dictionary = _bfs(p).dist
	if verbose and not _unreach_logged.has("grid%d" % map.map_id):
		_unreach_logged["grid%d" % map.map_id] = true
		for y in tm.height:
			var row := ""
			for x in tm.width:
				var ch := "#" if dist.has(Vector2i(x, y)) else "."
				for e in map.events:
					if e.grid == Vector2i(x, y) and not e.page.is_empty():
						ch = "E" if e.is_normal_priority() else "e"
				if p.grid == Vector2i(x, y):
					ch = "@"
				row += ch
			print(row)
	var best := {}
	var best_score := INF
	for e in map.events:
		if e.erased or e.page.is_empty() or not [0, 1, 2].has(e.trigger()) or e.command_list().size() <= 1:
			continue
		var key := "%d:%d" % [map.map_id, e.event_id]
		var stand := Vector2i(-1, -1)
		var face := 0
		var steps := INF
		if e.is_normal_priority():
			for d in [2, 4, 6, 8]:
				var c: Vector2i = tm.round_cell(e.grid - MVCharacter.dir_offset(d))
				if dist.has(c) and dist[c] < steps:
					steps = dist[c]
					stand = c
					face = d
		elif dist.has(e.grid):
			steps = dist[e.grid]
			stand = e.grid
		if stand.x < 0:
			if verbose and not _unreach_logged.has(key):
				_unreach_logged[key] = true
				_log("走不到 事件 %s 在 %s 优先级 %d 触发 %d（广搜到 %d 格）" % [key, str(e.grid), e.priority_type, e.trigger(), dist.size()])
			continue
		# 会换地图（201）或开战（301）的事件更值得再去：重访的代价减半
		var weight := 30.0 if e.command_list().any(func(c): return int(c.get("code", 0)) in [201, 301]) else 60.0
		var score: float = int(event_visits.get(key, 0)) * weight + steps + _rng.randf() * 3.0
		if score < best_score:
			best_score = score
			best = {"key": key, "event_id": e.event_id, "cell": stand, "face": face, "map": map.map_id}
	# 地图传送按钮（只能鼠标点）：和事件一样按去过的次数排队
	var hud = map.map_hud
	if hud != null and hud.transfer_button.is_visible_in_tree():
		var tkey := "%d:传送按钮" % map.map_id
		var tscore: float = int(event_visits.get(tkey, 0)) * 60.0 + 8.0 + _rng.randf() * 3.0
		if tscore < best_score:
			best = {"key": tkey, "event_id": 0, "cell": p.grid, "face": 0, "map": map.map_id, "click": hud.transfer_button.get_global_rect().get_center()}
	_target = best
	if best.is_empty():
		return
	_visit(best.key)                 # 选中就记一次（接触类事件、传送门走上去就触发，等不到按确定那一步）
	_log("目标 %s 站 %s 朝 %d，%d 步" % [best.key, str(best.cell), best.face, int(dist.get(best.cell, 0))])


# ---------------------------------------------------------------- 报告

## 养成现状（给报告用）：每人的真气和境界、抽奖券、肝帝积分、副本首领熟练度
## 每层第一次去挑战守层者之前留一份队伍快照（基准伤害工具 baseline_dps --snapshots 读）
func _snapshot(st: XState, floor: int) -> void:
	if snapshot_dir == "":
		return
	var stamp := [floor, _bcount()]
	if _snap_done.get("last") == stamp:
		return
	_snap_done["last"] = stamp
	var text := JSON.stringify(st.to_dict())
	# T238：测量档（第一次挑战前）写在目录里；之后（输了加刷再来）的写到 retry/，文件名带 _retry，不盖测量档、--snapshots 也不会读到
	for dir in ([snapshot_dir] if not _snap_done.has(floor) else [snapshot_dir.path_join("retry")]):
		DirAccess.make_dir_recursive_absolute(dir)
		var f := FileAccess.open(dir.path_join(("floor_%d_%d.json" if dir == snapshot_dir else "floor_%d_%d_retry.json") % [floor, rng_seed]), FileAccess.WRITE)
		if f != null:
			f.store_string(text)
			f.close()
	if not _snap_done.has(floor):
		_snap_done[floor] = true
		_mark("snapshot_%d" % floor)
		_snapshot_meta(st, floor)


## T238：测量档的来路另写到 meta/floor_<层>_<种子>.json（不放进存档本身、也不在 --snapshots 读的目录层级里）：
## 之前哪些层是放水送上来的（carried＝有放水）、快进刷了多少、出战的人和等级。量守层者三表时用它挑「实打上来的队伍」
func _snapshot_meta(st: XState, floor: int) -> void:
	var dir := snapshot_dir.path_join("meta")
	DirAccess.make_dir_recursive_absolute(dir)
	var gifted := gifted_floors.filter(func(x): return int(x) < floor)
	var meta := {"floor": floor, "seed": rng_seed, "difficulty_key": _tq_key, "lineup": lineup,
		"lineup_weak": lineup.map(func(id): return XTianqiSkills.is_weak(id, true)),
		"gifted_floors": gifted, "carried": not gifted.is_empty(),
		"real_floors": range(1, floor).filter(func(x): return not gifted.has(x)),
		"members": st.battle_members().map(func(a): return {"id": a.actor_id, "level": a.level, "max_level": a.max_level()}),
		"ff": {"settled": ff.settled, "grind": ff.grind_battles, "dungeon": ff.dungeon_runs, "kings": ff.dungeon_kings} if ff != null else {},
		"msec": Time.get_ticks_msec() - _t0, "frames": Engine.get_process_frames(), "resumed_from": resumed_from}
	var f := FileAccess.open(dir.path_join("floor_%d_%d.json" % [floor, rng_seed]), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(meta, " "))
		f.close()
	# 总表 meta/floors_<种子>.json：每层一行（层、是否被放水送上来、之前实打过的层、等级），跑一层补一行
	var all_path := dir.path_join("floors_%d.json" % rng_seed)
	var rows = JSON.parse_string(FileAccess.get_file_as_string(all_path)) if FileAccess.file_exists(all_path) else []
	if not rows is Array:
		rows = []
	rows = rows.filter(func(x): return x is Dictionary and int(x.get("floor", 0)) != floor)
	rows.append({"floor": floor, "carried": meta.carried, "gifted_floors": gifted, "levels": meta.members.map(func(m): return int(m.level)), "msec": meta.msec, "resumed_from": resumed_from})
	var g := FileAccess.open(all_path, FileAccess.WRITE)
	if g != null:
		g.store_string(JSON.stringify(rows, " "))
		g.close()


## 这张图上把人送到 dest 的传送点（事件当前页里有「场所移动」到那张图）
func _transfer_event(map: XMapScene, dest: int) -> MVEvent:
	return _find_event(map, func(x): return x.page.get("list", []).any(func(c): return int(c.code) == 201 and int(c.parameters[0]) == 0 and int(c.parameters[1]) == dest))


## 兑换大厅：先领节日礼物（送法宝积分的那位，一次性），再找卖法宝的铁匠逛一遍，然后回大厅
func _climb_exchange(map: XMapScene, st: XState) -> void:
	_exchange_floor = int(st.variable(FLOOR_VAR))
	_exchange_ticks += 1
	if _exchange_ticks < 600:
		var gift := _find_event(map, func(x): return int(_gift_tries.get(x.event_id, 0)) < 2 \
			and x.page.get("list", []).any(func(c): return int(c.code) == 122 and int(c.parameters[0]) == FABAO_POINTS and int(c.parameters[2]) == 1))
		if gift != null and _aim(map, gift, "gift"):
			if _arrived(map.player):
				_gift_tries[gift.event_id] = int(_gift_tries.get(gift.event_id, 0)) + 1
				_mark("exchange_gift")
			await _goto_target(map)
			return
		if Growth.lacks_fabao(st) and int(st.variable(FABAO_POINTS)) > 0:
			for x in map.events:
				var key: int = EXCHANGE * 1000 + x.event_id
				if x.erased or x.page.is_empty() or not _is_shop(x) or not _has_choice(x, "法宝") or _shop_done.has(key) or int(_shop_visits.get(key, 0)) >= 12:
					continue
				if not _aim(map, x, "shop"):
					_shop_done[key] = true
					continue
				_shop_event = key
				if _arrived(map.player):
					_shop_visits[key] = int(_shop_visits.get(key, 0)) + 1
					_shop_last = ""
				await _goto_target(map)
				return
		if _want_blood(st):
			# 头颅多了：把兑换大厅带「购买物品」的店都看一遍（嫦娥的血脉用头颅换；别的店没有用得上的就不会买）
			var any := false
			for x in map.events:
				var key3: int = EXCHANGE * 1000 + x.event_id
				if x.erased or x.page.is_empty() or not _is_shop(x) or not _has_choice(x, "购买物品") or _shop_done.has(key3) or int(_shop_visits.get(key3, 0)) >= 6:
					continue
				if not _aim(map, x, "shop"):
					_shop_done[key3] = true
					continue
				_shop_event = key3
				if _arrived(map.player):
					_shop_visits[key3] = int(_shop_visits.get(key3, 0)) + 1
					_shop_last = ""
				any = true
				await _goto_target(map)
				return
			if not any:
				_heads_seen = Growth.heads(st)
		if _want_lamps(st):
			for x in map.events:
				var key2: int = EXCHANGE * 1000 + x.event_id
				if x.erased or x.page.is_empty() or not _is_shop(x) or not _has_choice(x, "魂灯兑换商店") or _shop_done.has(key2) or int(_shop_visits.get(key2, 0)) >= 6:
					continue
				if not _aim(map, x, "shop"):
					_shop_done[key2] = true
					continue
				_shop_event = key2
				if _arrived(map.player):
					_shop_visits[key2] = int(_shop_visits.get(key2, 0)) + 1
					_shop_last = ""
				await _goto_target(map)
				return
	# 办完了（或逛太久）：回大厅；回去以后把换装、喂法宝、进阶再过一遍
	_growth_stamp = null
	_equip_sig = null
	var back := _transfer_event(map, LOBBY)
	if _exchange_ticks % 3 != 0 and back != null and _aim(map, back, "back"):
		await _goto_target(map)
		return
	await _hotkey_lobby(map)


## 手里的头颅比上次去兑换大厅时多了 4 个以上：值得去看看嫦娥的血脉
func _want_blood(st: XState) -> bool:
	return blood_enabled and spend_enabled and Growth.heads(st) >= _heads_seen + 4


## 进阶只差魂灯、手里又有能买魂灯的不朽碎片：值得去一趟兑换大厅
func _want_lamps(st: XState) -> bool:
	if not advance_enabled:
		return false
	var need: Dictionary = Growth.advance_needs(st)
	return need.has(LAMP) and int(st.variable(LAMP_CURRENCY)) >= 1


## 找绪绪换碎片的选项：先点「人道意志碎片」，再挑买得起的最大一档；买不起就走
func _fragment_choice(choices: Array) -> int:
	var points := int(XState.current.variable(XCasinoBatch.VAR_POINTS))
	var re := RegEx.create_from_string("（(\\d+)积分）")
	var best := -1
	var best_cost := 0
	var leave := choices.size() - 1
	for i in choices.size():
		var t := str(choices[i])
		var m := re.search(t)
		if m != null:
			var cost := int(m.get_string(1))
			if cost <= points and cost > best_cost:
				best_cost = cost
				best = i
		elif t.contains("离开") or t.contains("就看看"):
			leave = i
	if best >= 0:
		fragment_buys += 1
		_mark("fragments_bought")
		_note_growth("找绪绪换人道意志碎片：花 %d 积分" % best_cost)
		_shop_done = {}                  # 有碎片了：这一轮的店重新逛
		_shop_memo = {}
		_shop_visits = {}
		return best
	for i in choices.size():
		if str(choices[i]) == "人道意志碎片" and points >= FRAG_MIN:
			return i
	return leave


## 这位 NPC 现在这一页开不开店（事件指令里有「商店处理」）
func _is_shop(e: MVEvent) -> bool:
	return e.page.get("list", []).any(func(c): return int(c.code) == 302)


## 这一轮下一家要去的店；都看完了返回 null。上次没买到东西、钱没翻倍、层数也没变的先不去
func _next_shop(map: XMapScene, st: XState) -> MVEvent:
	for x in map.events:
		if x.erased or x.page.is_empty() or _shop_done.has(x.event_id) or not _is_shop(x):
			continue
		var memo: Dictionary = _shop_memo.get(x.event_id, {})
		# 快进局（T238 第三棒）：同一层逛过的店，买到东西也先不去，钱翻倍再去（快进局一层要回大厅五六趟，每趟整轮逛店三十来家、一千多步）
		if not memo.is_empty() and (int(memo.bought) == 0 or (ff_enabled and ff_shop_once)) and int(memo.floor) == int(st.variable(FLOOR_VAR)) and int(st.gold) < int(memo.gold) * 2:
			_shop_done[x.event_id] = true
			continue
		if int(_shop_visits.get(x.event_id, 0)) >= 12 or not _aim(map, x, "shop"):
			_shop_close(x.event_id, st)
			continue
		return x
	return null


func _shop_close(event_id: int, st: XState) -> void:
	_shop_done[event_id] = true
	_shop_memo[event_id] = {"gold": int(st.gold), "floor": int(st.variable(FLOOR_VAR)), "bought": int(_shop_bought.get(event_id, 0))}


## 逛店时的选项：带「购买／兑换／功法／神武」的逐个点开（抽奖不算），都看过了就选离开。
## 一个选项点开的是下一级选项时，下一级都看完才算它看完；点了四次都没开出店来的不再点。
func _shop_choice(choices: Array) -> int:
	var k := "%d|%s" % [_shop_event, "/".join(choices.map(func(c): return str(c)))]
	if not _shop_top.has(_shop_event):
		_shop_top[_shop_event] = k
	if _shop_last != "" and not _shop_last.begins_with(k + "#") and k != _shop_top[_shop_event] and not _shop_parent.has(k):
		_shop_parent[k] = _shop_last
	for i in choices.size():
		var t := str(choices[i])
		var key := "%s#%d" % [k, i]
		if _shop_exh.has(key) or t.contains("抽奖") or not (t.contains("购买") or t.contains("兑换") or t.contains("功法") or t.contains("神武") or t.contains("法宝") or t.contains("索要礼物")):
			continue
		_shop_tries[key] = int(_shop_tries.get(key, 0)) + 1
		if int(_shop_tries[key]) >= 4:
			_shop_exh[key] = true
		_shop_last = key
		return i
	if _shop_parent.has(k):
		_shop_exh[_shop_parent[k]] = true
	if k == _shop_top[_shop_event]:
		_shop_close(_shop_event, XState.current)
	_shop_last = ""
	for i in choices.size():
		for w in ["离开", "返回", "取消", "算了", "否"]:
			if str(choices[i]).contains(w):
				return i
	return choices.size() - 1


func _growth_state(st: XState) -> Dictionary:
	if st == null:
		return {}
	return {
		"zhenqi": st.members().map(func(a): return int(XZhenqi.data(a).qi)),
		"realms": st.members().map(func(a): return str(XZhenqi.state_of(st, a).name)),
		"brand_on": XTianqiBrand.on(st),   # 天启篇烙印开着：真气不再涨（XZhenqi.on_victory），改涨烙印（T272 查清「真气没走起来」）
		"brand_realms": st.members().map(func(a): return XTianqiBrand.realm(a)) if XTianqiBrand.on(st) else [],
		"brand_carved": st.members().map(func(a): return XTianqiBrand.carved(a)) if XTianqiBrand.on(st) else [],
		"brand_carves": brand_carves, "brand_stands": brand_stands,
		"brand_pct": st.members().map(func(a): return snappedf(XTianqiBrand.pct(a), 0.01)) if XTianqiBrand.on(st) else [],
		"tickets": st.item_count(XDungeon.TICKET), "points": int(st.variable(XCasinoBatch.VAR_POINTS)),
		"boss_mastery": st.boss_mastery.duplicate(), "gold": int(st.gold),
		"lottery_draws": lottery_draws, "materials": Growth.materials(st),
		"fabao": Growth.fabao(st), "spend_buys": spend_buys, "spend_uses": spend_uses, "fabao_feeds": fabao_feeds,
		"greet_paid": greet_paid, "greet_failed": greet_failed, "guard_shops": guard_shops, "formations": formations, "slots": st.battle_slots.duplicate(), "bag_uses": bag_uses, "advances": advances, "advance_ranks": Growth.advance_ranks(st), "fragment_buys": fragment_buys,
		"fragments": st.item_count(FRAGMENT), "lamps": st.item_count(LAMP),
	}


func report() -> Dictionary:
	var st := XState.current
	return {
		"seed": rng_seed, "fixed_random": fixed_random, "lineup": lineup, "lineup_weak": lineup.map(func(id): return XTianqiSkills.is_weak(id, true)), "difficulty_key": _tq_key, "debug_floor": debug_floor, "debug_items": debug_items, "ticks": ticks, "frames": Engine.get_process_frames(), "keys": key_count,
		"aborted": aborted, "settled": settled, "pass_after": pass_after, "gifted_floors": gifted_floors, "mode": mode, "floor": _floor, "floor_log": floor_log, "climb_stop": climb_stop,
		"defeats": defeats, "grind_battles": _grind_total, "equip_changes": equip_changes, "equip_passes": equip_passes, "upgrade_uses": upgrade_uses, "sample_defeats": sample_defeats, "autosold": ff.sold if ff != null else 0, "levels": _levels(), "msec": Time.get_ticks_msec() - _t0,
		"dungeon_runs": dungeon_runs, "dungeon_kills": dungeon_kills, "dungeon_defeats": dungeon_defeats, "farm_block": _farm_block, "stalemates": stalemates,
		"growth": _growth_state(st), "growth_log": growth_log,
		"ff": {"on": ff_enabled, "settled": ff.settled, "grind": ff.grind_battles, "dungeon": ff.dungeon_runs, "kings": ff.dungeon_kings, "mobs": ff.mobs, "early_outs": ff.early_outs, "forced_resets": ff.forced_resets,
			"samples": ff.samples, "sample_losses": ff.sample_losses, "msec": ff.msec, "prof": ff.prof_lines()} if ff != null else {"on": false},
		"milestones": milestones, "maps": maps_seen, "event_visits": event_visits,
		"events_tried": event_visits.size(), "battles": battles, "stuck": stuck_log, "violations": violations,
		"timeline": timeline, "messages": messages_seen, "transcript": transcript,
		"final": {"screen": _last_screen, "map": _last_map, "gold": int(st.gold) if st != null else 0,
			"party": st.party.duplicate() if st != null else [], "steps": int(st.steps) if st != null else 0},
	}
