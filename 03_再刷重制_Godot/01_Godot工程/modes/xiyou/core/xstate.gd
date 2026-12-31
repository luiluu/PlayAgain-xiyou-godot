class_name XState
extends RefCounted
## 西游模式的一局游戏状态（相当于 MV 的 $gameParty/$gameSwitches/$gameVariables/$gameSelfSwitches/$gamePlayer 位置）。
## 只属于西游模式；存档读写 to_dict()/from_dict()，保存位置由 GameApp.save_directory() 决定。

const SAVE_VERSION := 2
const SEED_PIN := preload("res://modes/xiyou/core/seed_pin.gd")  # T864：只给测试用的固定种子入口
static var current: XState

## Game_Temp's one runtime slot: menu/map producers overwrite each other.
## Ordinary saves omit it; every new/restored XState starts empty.
var _reserved_common_event_id := 0

## 批量服用（XBulkPills）：一颗期间的预约先收集，没审过的按先进先出排在单槽后面，槽被取走（clear）时补上下一条。不存档。
var _reserve_capture = null
var _deferred_common_events: Array = []

## $gameTroop 在地图上的样子（条件分歧 111 类型 5 敌人）：战斗结束不清空敌群，地图上读到的是上一场的敌人（Game_Battler.onBattleEnd 只让隐藏成员出现，
## 死亡与其余状态都留着）；不存档，新局与读档后为空（正式引擎实测，mv_oracle/troop_condition_probe.cjs）。每项 {"dead": bool, "states": [状态]}，序号同 members()。
var last_troop: Array = []

func reserve_common_event(id: int) -> void:
	if _reserve_capture != null:
		if id > 0:
			_reserve_capture.append(id)
		return
	var prev := _reserved_common_event_id
	_reserved_common_event_id = id
	if prev == XRimuru.CE_RECRUIT and id != XRimuru.CE_RECRUIT:
		XRimuru.on_reservation_discarded(self, prev)  # T708（R2 P2-4）：单槽预约被别的事件覆盖时立即退还已扣号角

func peek_common_event() -> int:
	return _reserved_common_event_id

func clear_common_event() -> void:
	var prev := _reserved_common_event_id
	_reserved_common_event_id = 0
	if prev == XRimuru.CE_RECRUIT:
		XRimuru.on_reservation_discarded(self, prev)  # T708（R2 P2-4）：未进入执行就被清空时退还号角（执行中由 begin_ce2526 护持）
	if not _deferred_common_events.is_empty():
		_reserved_common_event_id = int(_deferred_common_events.pop_front())

## 跑 body，期间 reserve_common_event 只记下来不占槽；返回记下的事件（先后顺序）
func capture_common_events(body: Callable) -> Array:
	var saved = _reserve_capture
	var got := []
	_reserve_capture = got
	body.call()
	_reserve_capture = saved
	return got

## deferNativeEvents：槽空就占槽，否则排队
func defer_common_events(ids: Array) -> void:
	for id in ids:
		if _reserved_common_event_id <= 0:
			_reserved_common_event_id = int(id)
		else:
			_deferred_common_events.append(int(id))

var difficulty := 3
var party: Array[int] = []          # 队伍顺序（$gameParty._actors；出战成员在前，见 battle_slots）
## YEP_PartySystem 的 $gameParty._battleMembers：出战栏位（长度＝上限 5，空位为 0）
## 出战栏 5 格（天启篇第 5 格是助力位）。整列赋值走这个 setter，单格写入走 set_battle_slot：
## 天启篇全弱者通关资格（XTianqiWeakClear）在这两处记进栏的角色，不在 36 层决战跟踪时直接返回
var battle_slots: Array = []:
	set(v):
		battle_slots = v
		XTianqiWeakClear.note_slots(self)
var actors := {}                    # actor_id -> XActor
var gold := 0
var items := {}                     # item_id -> 数量
var item_target_actor_id := 0  # 当前物品选定角色（容量判断与 CE1317）；每次菜单使用先设置
var last_item := 0
var next_gear_id := 1
## 保存次数（$gameSystem._saveCount：每次存档写盘前加 1；存读档页显示；旧档缺省 0）
var save_count := 0
## 宝珠孔的存档种子（$gameSystem._codexOrbRng.seed：新游戏随机，之后随存档保存；见 XOrbs）
var orb_seed: int = _new_orb_seed()
## 宝珠坊：随机流序号 n、暂存宝珠 returns、神秘珠暂存箱 inbox、最近鉴定 recent（见 XOrbs）
var orb_state := {"n": {}, "returns": {}, "inbox": {}, "recent": []}
var gear: Array = []                # 背包里的装备实例
var warehouses := {}                # PH_Warehouse 仓库（存档 phwarehouse，见 XWarehouse；旧档没有为空，旧 Godot 档兼容见 from_dict）
var saved_actors: Array[int] = []   # 角色仓库（Star_ActorWarehouse 的 $gameParty._saveactors，存档 saveactors，见 XActorWarehouse；旧档没有为空）
## 更衣的替换形象（Star_ChangeClothes 的 $gamePlayer.Set_OcharacterName／Set_OcharacterIndex，存档 playerCostume，见 XChangeClothes；
## {"characterName", "characterIndex"}，空＝不替换；旧档没有为空）
var player_costume := {}
## 角色换装开关关掉的角色（installCostumePreferencesRuntime 的 Game_Actor._codexCostumeEnabled === false，存档 costumeOff，见 XCostumes；旧档没有为空＝全启用）
var costume_off: Array[int] = []
## 角色进阶次数（Star_ActorAdvanced 的 Game_Actor._AdvancedNum，存档 actorAdvance，见 XAdvance；角色 ID → 次数，旧档没有为空＝全 0）
var actor_advance := {}
## 技能共享／羁绊／领袖技能的上次记录（XPartySkills，O-095 开着时随存档，存档键 partySkills；旧档没有为空）
var party_skills := {}
## 渡鸦灵魂与已铸印的阶（_codexRavenSoul／_codexRavenForgedStage，存档 codexRaven，见 XRaven；旧档没有为空＝0 魂、没铸过）
var raven := {}
## 饿狼累计突破与神之触媒是否已给（_garouBreakthroughs／_garouCatalystGranted，存档 codexGarou，见 XGarou；旧档没有为空＝0、没给过）
var garou := {}
var switches := {}                  # id -> bool
var variables := {}                 # id -> 数值
var self_switches := {}             # "map,event,A" -> bool
var map_id := 0
var x := 0
var y := 0
var direction := 2
var steps := 0
var play_seconds := 0.0
var encounter_count := 0
## Star_RomGetItems 的装备预掷随机池（见 XGear），随存档保存
var rom := {"x": [], "xn": 0, "xs": [], "xsn": 0, "g": [], "gn": 0, "m": []}
## Runtime only: ordinary saves keep original rom/orb/gear data, never these streams.
## Loading/previews do not initialize or advance them.
var random_master := ""
var battle_serial := 0
var _equipment_random: XRandomStream
var _world_random: XRandomStream
## XLotteryRework（O-389）：抽奖随机流 {seed, state, draws}，随存档保存，读档后同一抽结果相同；_lottery_rng 是它的运行时对象
var lottery_random := {}
var _lottery_rng: RandomNumberGenerator = null

func _ensure_random_master() -> void:
	if random_master.is_empty():
		random_master = XRandomStream.fresh_seed()

func reserve_battle_random() -> XBattleRandom:
	_ensure_random_master()
	var out := XBattleRandom.create(XRandomStream.derive(random_master, "battle:" + str(battle_serial)), battle_serial)
	battle_serial += 1
	return out

func equipment_random() -> XRandomStream:
	_ensure_random_master()
	if _equipment_random == null:
		_equipment_random = XRandomStream.create(XRandomStream.derive(random_master, "equipment"), "equipment")
	return _equipment_random

func world_random() -> XRandomStream:
	_ensure_random_master()
	if _world_random == null:
		_world_random = XRandomStream.create(XRandomStream.derive(random_master, "world-events"), "world")
	return _world_random

func runtime_random_snapshot() -> Dictionary:
	return {"version": 1, "engine": XRandomStream.ENGINE, "master": random_master,
		"battleSerial": battle_serial, "world": _world_random.snapshot() if _world_random != null else {}, "equipment": _equipment_random.snapshot() if _equipment_random != null else {}}

static func valid_runtime_random(data) -> bool:
	if not data is Dictionary or data.get("version") != 1 or data.get("engine") != XRandomStream.ENGINE:
		return false
	var serial = data.get("battleSerial")
	if not (serial is int or serial is float) or not is_finite(float(serial)) or float(serial) < 0 or float(serial) != floorf(float(serial)) or float(serial) >= 9007199254740992.0:
		return false
	if not data.get("master") is String or (data.master != "" and not XRandomStream.valid_hex(data.master)):
		return false
	var world = data.get("world", {})
	if not world is Dictionary or (not world.is_empty() and (data.master == "" or not XRandomStream.valid_saved(world) or world.domain != "world" or world.get("scripted", false))):
		return false
	var equipment = data.get("equipment")
	return equipment is Dictionary and (equipment.is_empty() or (data.master != "" and XRandomStream.valid_saved(equipment) and equipment.domain == "equipment" and not equipment.get("scripted", false)))
## Debug replay only. Validate the entire boundary before changing any runtime stream.
func restore_runtime_random(data: Dictionary) -> bool:
	if not valid_runtime_random(data):
		return false
	random_master = data.master
	battle_serial = int(data.battleSerial)
	_equipment_random = XRandomStream.restore(data.equipment) if not data.equipment.is_empty() else null
	_world_random = XRandomStream.restore(data.get("world", {})) if not data.get("world", {}).is_empty() else null
	return true

## Galv_NewItemIndication 的 $gameSystem._seenItems：看过的物品（物品 ID／装备实例 ID）不再画 NEW
var seen := {}
## 事件脚本里给 $gameParty / $gamePlayer 挂的零散标记（DCultyL1～8 等），按原名保存
var flags := {}
## $gamePlayer.SaveActorName：开局输入的名字（称号、成就里用）
var actor_name := ""
## $gamePlayer.DesignationName／DesignationIcon／DesignationColor：当前称号（见 XDesignation）；没选过为空
var designation := {}
## 事件脚本「所有角色学会/忘记技能」：MV 会当场建出全部角色；这里按顺序记下，角色第一次建出时补上（见 actor()）
## 每条 {"op": "learn"/"forget", "skill": N, "ids": [] 为全体, "exclude": [], "named": 只限有名字的角色}
var actor_ops: Array = []
## MapTransferPlugin 的 $gameSystem._unlockedMaps：进入过的配置地图（map_id -> true；见 XMapTransfer）
var unlocked_maps := {}
## XdRs_HangUp：挂机设置（随存档，见 XHangUp.DEFAULTS）与总挂机帧数；运行状态不进存档（读档即不在挂机）
var hang_up := {}
var hang_up_total := 0
var encounter_enabled := true      # Game_System._encounterEnabled（指令 136）
var allow_autosave := true         # Game_System._allowAutosave（YEP_X_Autosave，Enable／DisableAutosave；新局与旧档缺键都为 true）
## YEP_CoreEngine 的 $gameParty.ActorMaxLevel：全体角色的等级上限（每次换场景写回 $dataActors[i].maxLevel，
## 所以角色数据库与备注里的上限都被它取代）。初值为插件参数 Max Level（西游 10），插件指令 maxlevel add/equal 改它。
var actor_max_level := 0
## $gameScreen 的色调与天气（指令 223／236；换地图不清，读档保留）
var screen := XScreenFx.new()
var battle_bgm: Dictionary = {}     # $gameSystem._battleBgm（指令 132 更改战斗 BGM；空＝用 System 里的）
## $gameMap._vehicles（小船、大船、飞艇，下标同 Game_Map.vehicle(0/1/2)）：图号、坐标、朝向、行走图、BGM（null＝用 System 的）、
## 高度与驾驶中。原版整个 $gameMap 进存档；开局按 System 的起始位置（Game_Vehicle.loadSystemSettings），旧档没有也按它。
## 空数组＝还没初始化，由 vehicle() 补；202／323／140 写、条件 13 读，上下飞艇与飞行见 XMapScene（只有飞艇，小船、大船原版没放出来）。
var vehicles: Array = []
var vehicle_type := "walk"           # Game_Player._vehicleType：walk／boat／ship／airship
var walking_bgm = null               # $gameSystem._walkingBgm：上载具时存的地图 BGM，乘载具换图时记新图的，下载具时放回（null＝没有）
## $gameMap._battleback1Name／_battleback2Name 被指令 283 改过时的 [背景1, 背景2]；空＝用地图指定的（Game_Map.setupBattleback）。
## 原版 $gameMap 整个进存档，读档同版本不重设地图，所以随档保存；换到别的地图时由 XMapScene.load_map 清掉。
var battleback: Array = []
## 当前地图上被指令 214 暂时消除的事件 ID（Game_Event._erased）：同上随 $gameMap 进存档，同图移动也保留；换到别的地图时清掉。
## 副本里只靠 214 消失的明雷怪（冻结数据 131 页）读档后不再出现。
var erased_events: Array[int] = []
## 当前地图事件的运行时状态（位置、朝向、强制路线、路线改过的图像等，MVEvent.save_state）：同上随 $gameMap 进存档。
## 存档时由地图场景现取（map_event_snapshot）；读档后地图场景整图重建时套回一次（XMapScene.load_map）。旧档没有＝事件回初始。
var map_events: Dictionary = {}
var map_event_snapshot: Callable
var player_move_speed := 4         # Game_Player._moveSpeed（大厅 Map004 EV044 调速脚本；下载具时 setMoveSpeed(4)）；走路实际速度再按冲刺加 1
var followers_visible := true      # Game_Followers._visible（初值 System optFollowers；指令 216、设置「队列跟随」）
var pingbi_quality: Array = []      # 屏蔽掉落：旧档 0～7 是否屏蔽（$gameSystem._pingbiQuality）
## 副本上下文（XDungeon：进门时的 pending、进入后的 context）、副本 Boss 熟练度（$gameSystem._codexBossMastery：敌群 → 次数）、
## 种族补给（$gameSystem._codexRaceSupply：counts／first／inbox）
var dungeon := {}
var boss_mastery := {}
var race_supply := {}
## 种族祝福（XRace：开局默认、每名角色的种族与阶位等），随存档
var race := {}
## 异化账本（XAlienation：$gameSystem._alienLedger 的 sequence／pending／recent／metrics），随存档；异化标记在装备实例的 alien 字段
var alien_ledger := {}
## 未知存在（Map152／176）的来源地图（Leviathan 的 $gameMap._codexLeviathanUnknownOrigin，随存档）：异化 Boss 来源按它限定；null 为没有
var unknown_origin = null
var eco_frac := {}
## KMS_ShopInventory 商店库存（见 XShopStock；随存档）与下一次商店用的库存组（$gameTemp.nextInventoryId，不存档）
var shop_stock := {"inv": {}, "schedules": []}
## 真气：降服过的本命兵武器类型 w、灵根元素 e、完成过的神兵试炼 weaponTrials（$gameSystem._codexZhenqiSpec），全队共用、随存档
var zhenqi_spec := {"w": {}, "e": {}, "weaponTrials": {}}
## 修行指引看过的区段里程碑（$gameSystem._codexGuideSeen：{"seg:a": 1}），随存档
var guide_seen := {}
## $gameParty.SAchievementS：本局得过的成就（ID 字符串→true）；全局记录在 XConfig（见 XAchievement）
var achievements := {}
## 怪物图鉴（AB_EnemyBook）：flags 登记、defeat 击败数、maps 出没地图（$gameSystem._enemyBookFlags／_defeatNumbers／_recordEnemyMap），见 XEnemyBook
var mv_param_plus := {}   # 事件指令 317（更改能力值）的永久加成 {"角色ID": [8 项]}（Game_Actor._paramPlus），见 XParamPlus；旧档没有为空
var enemy_book := {"flags": {}, "defeat": {}, "maps": {}}
## 制作（hc.js）：known 已知配方、level／exp 四类别等级与经验（$gameParty._recipesKnown／_craftingLevel／_craftingExp），见 XCrafting
var crafting := {"known": {}, "level": [1, 1, 1, 1], "exp": [0, 0, 0, 0]}
## 宠物（Star_PetSystem）：list 宠物、war 出战序号、team_a 共享角色序号（$gameParty.Pets／GTWar／TeamATo），见 XPets
var pets := {"list": [], "war": -1, "team_a": 0}
## TeamA 上次接收者，仅运行时；存档技能已保存，读档按当前槽位重建。
var pet_team_actor := 0
## 修炼（Star_ActorAttributePlusPoints）：{"角色ID": {"修炼表编号": 等级}}（actor.pushattribute 的等级一栏），见 XTraining
var training := {}
var shop_pending := ""
var hang_up_active := false
var hang_up_origin := Vector2i(-1, -1)
var hang_up_count := 0
var hang_up_save_pending := false
## 西游档挂机叠钢模式本轮已提交层数与活跃会话令牌（仅运行态，不进存档）
var hang_up_heartsteel_stacks := 0
var hang_up_session_id := 0


## 新种子用独立的随机数生成器取，不动全局 randi 序列（战斗等测试按全局种子复现）
## 新状态的存档种子：测试公共启动固定过就用固定序列（SEED_PIN，发行包里不生效），否则现取随机。
static func _new_orb_seed() -> int:
	var pinned := SEED_PIN.next()
	return pinned if pinned >= 0 else _fresh_seed()


static func _fresh_seed() -> int:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r.randi()


## 换成另一份游戏状态（新游戏、读档、回标题置空）：在统一入口清掉依赖上一档的进程内缓存与运行态标记（T948）。
static func _become_current(s: XState) -> void:
	if current != null and current != s:
		XRimuru.flush_unrun_horn(current)  # T708（R2 P2-4）：切档前结算旧档未执行的号角预约退款
	current = s
	XTextFix.end_load()
	XTextFix.sync_mode()  # D126：西游档／天启篇的去西游化文字口径不同，换档重读表
	reset_save_caches()


## 建新档／读档前调用（已设好 XTextFix.begin_load）：先结算旧档并把当前档置空、清全部切档缓存，
## 让建角色／反序列化全程与冷启动一致，不再在旧档 XState.current 下读到另一档的数，同时保留 _loading_tq 避免 XDB 重复清表（T948）。
static func _prepare_load() -> void:
	if current != null:
		XRimuru.flush_unrun_horn(current)
	current = null
	reset_save_caches()


## 统一切档清理入口（T948）：只清按档／按模式缓存的派生表与跨战运行态，不重解析静态 JSON，耗时 < 1ms。
static func reset_save_caches() -> void:
	# 1. 状态与角色派生缓存（含 _state_param_cache、_state_masks、_state_classes、_state_passive_cache、_yinyue_2521）
	XBattler.forget_states()
	XActor.skills_touch()
	XActor.hold_off()
	XActor._skc_store.clear()
	XActor._skill_replace.clear()
	XActor._memo_store.clear()
	XActor._carry.clear()
	XActor._passive_owed.clear()
	XActor._custom_param_cache.clear()
	XActor._magic_growth_cache.clear()
	XActor._absorb_src = null
	XActor._absorb_owners.clear()
	XActor._absorb_ids.clear()
	# 2. 按记录／技能／道具／敌人缓存（跨西游／启封口径会撞键）
	XSkillMastery._cache.clear()
	XZhenqi._views.clear()
	XZhenqi._pojia_views.clear()
	XPower.clear_cache()
	XPower._ref_cache.clear()
	XPowerEnemy.clear_cache()
	XPowerBooks._rates.clear()
	XItemMarks._rewards.clear()
	XItemMarks._proxy.clear()
	XItemMarks._recruit_cache.clear()
	XItemMarks._super_ids.clear()
	XSideStatus._visible_cache.clear()
	XSideStatus._kind_cache.clear()
	XSideStatus._bad_cache.clear()
	XEnemy._names.clear()
	XEncounterTarget._tier_cache.clear()
	XMagicWeapon._trait_cache.clear()
	XMagicWeapon._learn_cache.clear()
	XBattleLogic._after_eval_cache.clear()
	XAffixAbsorb._views.clear()
	_difficulty_managed.clear()
	_native_ids_cache.clear()
	XAdvance._rows.clear()
	XCostumes._registry.clear()
	XCostumes._ready_flag = false
	# 3. 西游档专属改写缓存
	XXufeng.clear_cache()
	XRimuru.clear_cache()
	XQilinxing.clear_cache()
	XXiyouNerf.clear_cache()
	XXiyouForgeBooks.clear_cache()
	XRaven._rec_cache.clear()
	# 4. 选招缓存与跨档运行态／待结上下文
	XSmartAI._revive_plan = {"logic": 0, "turn": -1, "targets": {}}
	XDungeon.battle = {}
	XHonghuang.power_battle = {}
	XXuanBattle.data = {}
	XZhenqi.battle = {}
	XZhenqi.pending_trial = {}
	XZhenqi.trial_done = {}
	XZhenqi.pending_scale = {}
	XSkillNotice.clear()
	XAbyssMerchant.battle = {}
	XAbyssMerchant.active = false
	XFestRoad.in_road_battle = false
	XFestRoad.battle_streak = 0
	XWeakChallenge.final_battle = null
	XPartySkills._session = {}
	XShieldLedger.clear_all()
	XEnemyBook._death_counted = []
	XEnemyBook._battle_state = null
	XEnemyBook._battle_enemies = []
	XStateEffects._stack = []
	XStateEffects._reserves = []
	XStateEffects._reserve_hands.clear()
	XStateEffects._forces = []
	XStateEffects.battle_units = {}
	XStateEffects.battle_turn = 0
	XStateEffects._counter_turn = {}
	XDemonCrown.battle = null
	XYunshangOrders.battle_id = ""
	# 5. 天启篇一侧的派生缓存与运行态（发行空壳自动变 pass）
	XTianqiSave.reset_runtime_caches()


static func new_game(difficulty_id: int, starter_id: int, companions: Array) -> XState:
	XTextFix.begin_load(false)
	_prepare_load()
	var s := XState.new()
	s.difficulty = difficulty_id
	XWeakChallenge.new_game(s)  # 弱者挑战 setupNewGame 包装：本局标记取全局（建队前，建出的弱者按它学 10357）
	for id in [starter_id] + companions:
		s.add_actor(int(id))
	s.followers_visible = bool(XDB.system().get("optFollowers", false))
	XGlobalVars.apply(s)  # Game_Map.initialize：跨存档变量盖到新局
	_become_current(s)
	XQilinxing.on_new_game(s)  # A2：原版 installTransplantGapBackfillRuntime 新开档置 revision=1，不再补发
	XXiyouForgeBooks.on_new_game(s)  # T757：新开西游档置迁移版本，不误走老档 463/464 迁移
	XWeakChallenge.sync_actors(s)
	return s


## MV setupNewGame：System 的初始队伍（西游为空）与起点（Map001 (7,10)），难度取 Vitsuno_Difficulty 的 Init Difficulty ID。
## 之后由 Map001/Map002/Map221 的原版事件选存档位、难度、英雄与教派。
static func new_game_blank(is_tianqi := false) -> XState:
	XTextFix.begin_load(is_tianqi)
	_prepare_load()
	var s := XState.new()
	if is_tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION}
	var sys := XDB.system()
	s.followers_visible = bool(sys.get("optFollowers", false))
	s.difficulty = int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2))
	XWeakChallenge.new_game(s)  # 弱者挑战 setupNewGame 包装：本局标记取全局
	for id in sys.get("partyMembers", []):
		s.add_actor(int(id))
	s.map_id = int(sys.get("startMapId", 1))
	s.x = int(sys.get("startX", 0))
	s.y = int(sys.get("startY", 0))
	s.direction = 2
	XSave.current_slot = 0
	XGlobalVars.apply(s, is_tianqi)  # Game_Map.initialize：跨存档变量盖到新局（启封与西游各记一份，T903）
	_become_current(s)
	if not is_tianqi:
		XQilinxing.on_new_game(s)  # A2：原版 installTransplantGapBackfillRuntime 新开档置 revision=1，不再补发（天启篇开局不写）
		XXiyouForgeBooks.on_new_game(s)  # T757：新开西游档置迁移版本（天启篇开局不写）
	XWeakChallenge.sync_actors(s)
	return s


const VEHICLE_TYPES := ["boat", "ship", "airship"]


## Game_Vehicle.initialize：朝向 4（resetDirection），位置与图像取 System 的 boat／ship／airship
static func default_vehicle(index: int) -> Dictionary:
	var sys: Dictionary = XDB.system().get(VEHICLE_TYPES[index], {})
	return {"mapId": int(sys.get("startMapId", 0)), "x": int(sys.get("startX", 0)), "y": int(sys.get("startY", 0)), "direction": 4,
		"characterName": str(sys.get("characterName", "")), "characterIndex": int(sys.get("characterIndex", 0)),
		"bgm": null, "altitude": 0, "driving": false}


## Game_Map.vehicle(type)：0／1／2 或 "boat"／"ship"／"airship"，别的（含 "walk"）为空字典
func vehicle(type) -> Dictionary:
	var i: int = VEHICLE_TYPES.find(type) if type is String else int(type)
	if i < 0 or i >= VEHICLE_TYPES.size():
		return {}
	while vehicles.size() < VEHICLE_TYPES.size():
		vehicles.append(default_vehicle(vehicles.size()))
	return vehicles[i]


static func default_max_level() -> int:
	var v := str(XDB.plugin("YEP_CoreEngine").get("Max Level", "99"))
	return int(v) if v.is_valid_int() else 99


## 当前等级上限（未设置时为插件参数）
func max_level() -> int:
	return actor_max_level if actor_max_level > 0 else default_max_level()


func actor(id: int) -> XActor:
	if not actors.has(id) and XTianqiPlaceholders.hidden(id, self):
		# 核查 P1-1：没开放的启封占位角色当作不存在——给个临时对象免得调用方拿到 null 崩，不记进 actors、不套全员学技、不登记装备，存档里就不会有他
		return XActor.new().setup(id)
	if not actors.has(id):
		actors[id] = XActor.new().setup(id)
		for op in actor_ops:
			_apply_actor_op(actors[id], op)
		actors[id].refresh_passive()
		XWeakChallenge.on_setup(self, actors[id])  # 弱者挑战 Game_Actor.setup 包装：同步 10357，新学到就回满
		for e in actors[id].raw_equip_list():register_gear(e)
		XRace.on_actor_created(self, actors[id])  # installNativeRaceRuntime：Game_Actor.setup 包装建种族数据
	return actors[id]


## 记下一条「所有角色学会/忘记技能」，并对已经建出的角色立刻生效
func add_actor_op(op: Dictionary) -> void:
	actor_ops.append(op)
	for a in actors.values():
		if XTianqiPlaceholders.absent(a.actor_id, self):
			continue  # 核查 P1-1：延期全员操作不对隐藏占位角色生效；档里真有、没解锁的照学（T922 二期）
		_apply_actor_op(a, op)
		a.refresh_passive()


static func _apply_actor_op(a: XActor, op: Dictionary) -> void:
	var ids: Array = op.get("ids", [])
	if not ids.is_empty() and not ids.has(a.actor_id):
		return
	if op.get("exclude", []).has(a.actor_id):
		return
	if bool(op.get("named", false)) and str(a.data().get("name", "")) == "":
		return
	if str(op.op) == "replace":   # 会 from 的换成 skill（极尽升华：hasSkill 才忘旧学新）
		if a.skill_ids.has(int(op.get("from", 0))):
			a.forget_skill(int(op.from))
			a.learn_skill(int(op.skill))
	elif str(op.op) == "forget":
		a.forget_skill(int(op.skill))
	else:
		a.learn_skill(int(op.skill))


## 开局选的固定存档位：开关 161～165 → 1～5，276～280 → 6～10（公共事件 1「存档」等按它保存）；未选为 0
func fixed_save_slot() -> int:
	for i in range(5):
		if switch(161 + i):
			return i + 1
	for i in range(5):
		if switch(276 + i):
			return i + 6
	return 0

## Game_Party.addActor（YEP_PartySystem）：加入队尾；出战栏位有空位时填入第一个空位并重排
## installBossDifficultyRuntime 在外层前后各清一次出战栏里的超强者（XItemMarks.enforce_party）
## notice：不能入队时的提示去处（事件解释器传自己的，默认右上角提示）
func add_actor(id: int, notice := Callable()) -> void:
	var joining := not party.has(id)
	XItemMarks.enforce_party(self)
	_add_actor(id, notice)
	XItemMarks.enforce_party(self)
	XWeakChallenge.check(self)  # 弱者挑战 addActor 包装：最终战阵容重判
	if joining and party.has(id):
		XTianqiSkillLevel.joined(self, id)  # 天启篇：新入队的招从当前上限 −3 起步（T887）
		if not XTianqi.active(self):
			XAffixAbsorb.sync_actor(actor(id), self)  # T779：西游档老档未重载直接招募已建档开放专武角色时补学 10455（天启篇不动）
		if id == XRimuru.ACTOR and XRimuru.xiyou_save_on(self):
			XRimuru.on_join(self, notice)  # T708：西游档利姆露首次入队自动穿戴法宝 127（与 CE 2526 幂等）
		XTianqiJinran.after_join(self, id)  # 天启篇法宝浸染（T598 J2）：发货换装都完了才绑本命；模块内层入队只记稍后绑


func _add_actor(id: int, notice := Callable()) -> void:
	if XDB.rec("Actors", id).is_empty():
		return
	# 天启篇（XTianqi.NO_RECRUIT）：新角色只从开局阵容和大厅通关招募来，别的入队（事件、号角、角色专属招募）不加
	if not XTianqi.join_allowed(self, id):
		if notice.is_valid():
			notice.call(XTianqi.JOIN_BLOCKED_NOTICE)
		else:
			XToast.show_text(XTianqi.JOIN_BLOCKED_NOTICE)
		return
	# installBossDifficultyRuntime：未持有的超强者在地狱以下不能入队（提示后不加）
	if not party.has(id) and not XItemMarks.can_acquire_actor(self, id):
		actor(id)  # 原版 addActor 链先 $gameActors.actor(id) 建出对象（读档时同步到它），再被超强者拦截
		if notice.is_valid():
			notice.call(XItemMarks.SUPER_NOTICE)
		else:
			XItemMarks.acquisition_notice()
		return
	# T708 小o P3-1：西游档利姆露四阶前、无老档资格时通用入队口也拦住（不走法宝赠送）
	var rm_block := XRimuru.join_block_reason(self, id)
	if rm_block != "":
		if notice.is_valid():
			notice.call(rm_block)
		else:
			XToast.show_text(rm_block)
		return
	# installImportedBalanceRuntime：停用的导入角色（143～145、157、160）不入队（超强者检查在外层，先提示）
	if XImportedBalance.is_disabled_actor(id, self):
		return
	if not party.has(id):
		if XTianqi.on_join(self, id):  # 天启篇第一次入队：照原版号角入队给专属装备（穿上）、技能；模块角色在里面跑完入队（T398）
			return
		inherit_difficulty(actor(id))
		party.append(id)
		XTianqiReid.on_join(self, id)  # 天启篇轮回者·里德入队：装上六道木剑
		XGojo.on_join(self, id)  # 天启篇五条悟入队：装上专属法宝「眼罩」
	_ensure_slots()
	if battle_slots.has(id) or not battle_slots.has(0):
		return
	set_battle_slot(battle_slots.find(0), id)
	rearrange_actors()

## installNativeDifficultyInheritanceRuntime（冻结 v0.28）：CodexDifficulty.syncActor 在入队（Game_Party.addActor 前）、读档（extractSaveContents，角色号 ≥167）、
## 开战（BattleManager.startBattle，仅 ≥167 的队员）把队员的难度类技能同步成主角（角色 1）的；读档时 <167 的队员只补补强档（syncNativeTier）。
## 档位（profile）：主角已学的难度技能（名单 difficulty_managed_skills），一个也没有按全局难度开关取基础被动（开关 2496／2492／2491／2500／2494／2489／2487／2483 →
## 5561／5547／5548／5549／5562／5564×3，第 2～4 档再带「难度适应」5980）；强弱者分档＝主角带 6216／6235；补强档＝主角带 5968～5973 任一对或开关 2461～2463 开着。
## 都没有就不动。队员按档位算 desired：分档时强者 6216 否则弱者 6235（强者＝公共事件 1345 名单、新增超强者 167～173／175、或 ≥167 且已带 6216）；
## 补强档按公共事件 1443～1445 的 skillNNNNIds 名单取强（5969／5971／5973）或弱（5968／5970／5972）。不在 desired 里的名单内技能忘掉，没被保留的开局状态去掉。
const DIFFICULTY_SWITCHES := [2496, 2492, 2491, 2500, 2494, 2489, 2487, 2483]
const DIFFICULTY_BASE_SKILLS := [5561, 5547, 5548, 5549, 5562, 5564, 5564, 5564]
const DIFFICULTY_ROLE_SKILLS := [6216, 6235, 5968, 5969, 5970, 5971, 5972, 5973]
const DIFFICULTY_NEW_STRONG := [167, 168, 169, 170, 171, 172, 173, 175]
const DIFFICULTY_TIER_PAIRS := [[5968, 5969], [5970, 5971], [5972, 5973]]
const DIFFICULTY_TIER_EVENTS := [1443, 1444, 1445]
const DIFFICULTY_TIER_SWITCHES := [2461, 2462, 2463]
static var _difficulty_managed: Array = []
static var _native_ids_cache := {}

static func difficulty_managed_skills() -> Array:
	if _difficulty_managed.is_empty():
		var re := RegEx.create_from_string("^(?:轮回模式·|灭世挑战|(?:宝宝|简单|普通|困难|地狱|天灾)难度$|难度适应$|天道诅咒$)")
		for rec in XDB.table("Skills"):
			if rec != null and re.search(str(rec.get("name", ""))) != null:
				_difficulty_managed.append(int(rec.id))
		# 洪荒五个选定诅咒由公共事件 1442 教：脚本里的 learnSkill(N)
		var ce := XDB.rec("CommonEvents", 1442)
		var lre := RegEx.create_from_string("\\.learnSkill\\((\\d+)\\)")
		for c in ce.get("list", []):
			if int(c.code) in [355, 655]:
				for m in lre.search_all(str(c.parameters[0])):
					var sid := int(m.get_string(1))
					if not XDB.rec("Skills", sid).is_empty() and not _difficulty_managed.has(sid):
						_difficulty_managed.append(sid)
		_difficulty_managed.sort()
	return _difficulty_managed

## nativeIds：公共事件脚本里「var NAME = [..]」的数组
## CodexTier.nonWeakIds（installTierTagsV044Runtime，v0.44 起公共事件 1345、1443～1445 的名单）：
## 角色备注 <KyoTier:超强者>／<KyoTier:强者> 的有名字角色，按编号升序（原版超强者、强者两份拼起来再排序）。MVScript.run 里把调用换成字面数组；difficulty_native_ids 认 `var 名单 = CodexTier.nonWeakIds()`，
## 后面照旧按「var ids = [..]; ids.forEach(...)」的写法认（v0.28 这几段就是写死的数组）
static func tier_non_weak_ids() -> Array:
	return XTier.non_weak_ids()


## CodexTier.ids：备注里第一个 <KyoTier:…> 是 tiers 之一的有名字角色，编号升序（原版 TAG.exec 只取第一处）；分类本身在 XTier（悟空 wukong-newsrc5）
static func tier_ids(tiers: Array) -> Array:
	var ids := []
	for t in tiers:
		ids.append_array(XTier.ids(str(t)))
	ids.sort()
	return ids


static func difficulty_native_ids(event_id: int, list_name: String) -> Array:
	var key := "%d.%s" % [event_id, list_name]
	if not _native_ids_cache.has(key):
		var text := ""
		for c in XDB.rec("CommonEvents", event_id).get("list", []):
			if int(c.code) in [355, 655]:
				text += str(c.parameters[0]) + "\n"
		var m := RegEx.create_from_string("var\\s+" + list_name + "\\s*=\\s*(\\[[\\d,\\s]*\\])").search(text)
		_native_ids_cache[key] = (JSON.parse_string(m.get_string(1)) if m != null else []).map(func(v): return int(v))
		if m == null and RegEx.create_from_string("var\\s+" + list_name + "\\s*=\\s*CodexTier\\.nonWeakIds\\(\\)").search(text) != null:
			_native_ids_cache[key] = tier_non_weak_ids()  # v0.44 起名单读角色备注 <KyoTier>（新源）
	return _native_ids_cache[key]

func _difficulty_strong(a: XActor, event_id: int, list_name: String) -> bool:
	if XTier.tagged():
		return XTier.is_non_weak(a)  # v0.44：strong(actor) = CodexTier.isNonWeak，不再读公共事件名单
	var id := a.actor_id
	if DIFFICULTY_NEW_STRONG.has(id):
		return true
	if id >= 167 and a.skill_ids.has(6216):
		return true
	return difficulty_native_ids(event_id, list_name).has(id)

## lateActor（v0.44）：167 号以后、有分类的角色入队时直接按分类给强者／弱者压制；旧源是写死的新增超强者 167～173／175
func _difficulty_late(a: XActor) -> bool:
	if XTier.tagged():
		return a.actor_id >= 167 and XTier.tier_of(a) != ""
	return DIFFICULTY_NEW_STRONG.has(a.actor_id)

## profile()：主角（没有就找一名 <167 带难度技能的队员）的档位；没有任何档位返回空字典
func _difficulty_profile() -> Dictionary:
	var managed := difficulty_managed_skills()
	var source: XActor = actors.get(1)
	if source == null:
		# 原版 $gameActors._data 按角色号从小到大遍历；字典按建对象先后遍历，先排序（审查第 4 期 P3）
		var ids := actors.keys()
		ids.sort()
		for aid in ids:
			if int(aid) < 167 and managed.any(func(sid): return actors[aid].skill_ids.has(sid)):
				source = actors[aid]
				break
	var skills: Array = managed.filter(func(sid): return source != null and source.skill_ids.has(sid))
	var tiers := DIFFICULTY_TIER_PAIRS.map(func(pair): return source != null and pair.any(func(sid): return source.skill_ids.has(sid)))
	var classification: bool = source != null and (source.skill_ids.has(6216) or source.skill_ids.has(6235))
	if skills.is_empty():
		for i in range(DIFFICULTY_SWITCHES.size() - 1, -1, -1):
			if not switch(DIFFICULTY_SWITCHES[i]):
				continue
			skills.append(DIFFICULTY_BASE_SKILLS[i])
			if i >= 1 and i <= 3:
				skills.append(5980)
			break
	skills = XTianqiNoDiffPassive.filter_profile_skills(self, skills)  # 天启篇不再按难度开关补这三个被动（O-421）
	for i in 3:
		if switch(DIFFICULTY_TIER_SWITCHES[i]):
			tiers[i] = true
	if skills.is_empty() and not classification and not tiers.any(func(t): return t):
		return {}
	return {"skills": skills, "tiers": tiers, "classification": classification}

func inherit_difficulty(a: XActor) -> void:
	var id := a.actor_id
	if id == 1 or str(a.data().get("name", "")) == "":
		return
	var current := _difficulty_profile()
	if current.is_empty():
		return
	var managed := difficulty_managed_skills()
	var desired: Array = current.skills.duplicate()
	if current.classification or _difficulty_late(a):
		desired.append(6216 if _difficulty_strong(a, 1345, "actorIds") else 6235)
	for i in 3:
		var pair: Array = DIFFICULTY_TIER_PAIRS[i]
		if not current.tiers[i] or difficulty_native_ids(DIFFICULTY_TIER_EVENTS[i], "noSkillIds").has(id):
			continue
		desired.append(pair[1] if _difficulty_strong(a, DIFFICULTY_TIER_EVENTS[i], "skill%dIds" % pair[1]) else pair[0])
	var start_re := RegEx.create_from_string("<Start(?:WT)?PushState(\\d+):\\s*100%>")
	var tracked: Array = managed + DIFFICULTY_ROLE_SKILLS
	var system_states := {}
	for sid in tracked:
		for m in start_re.search_all(str(XDB.rec("Skills", int(sid)).get("note", ""))):
			system_states[int(m.get_string(1))] = true
	for sid in tracked:
		# 分档技能：没有分档档位、也不是新增超强者时不碰（未跑强弱者事件前不给无关角色加）
		if (sid == 6216 or sid == 6235) and not current.classification and not _difficulty_late(a):
			continue
		if desired.has(sid):
			a.learn_skill(int(sid))
		elif a.skill_ids.has(sid):
			a.forget_skill(int(sid))
	var kept := {}
	for sid in tracked:
		if a.skill_ids.has(sid):
			for m in start_re.search_all(str(XDB.rec("Skills", int(sid)).get("note", ""))):
				kept[int(m.get_string(1))] = true
	for st in system_states:
		if not kept.has(st) and a.is_state_affected(int(st)):
			a.remove_state(int(st))
	a.refresh_passive()

## syncNativeTier（读档时 <167 的队员）：洪荒档补洪荒压制被动；补强档开着时按 1443～1445 的强者名单换成强／弱一档
func sync_native_tier(a: XActor) -> void:
	var id := a.actor_id
	if id >= 167 or str(a.data().get("name", "")) == "":
		return
	if switch(2463) and XHonghuang.suppress_skill() > 0:
		a.learn_skill(XHonghuang.suppress_skill())
	for i in 3:
		if not switch(DIFFICULTY_TIER_SWITCHES[i]) or difficulty_native_ids(DIFFICULTY_TIER_EVENTS[i], "noSkillIds").has(id):
			continue
		var pair: Array = DIFFICULTY_TIER_PAIRS[i]
		var strong: bool = XTier.is_non_weak(a) if XTier.tagged() else difficulty_native_ids(DIFFICULTY_TIER_EVENTS[i], "skill%dIds" % pair[1]).has(id)
		var want: int = pair[1] if strong else pair[0]
		var other: int = pair[0] if want == pair[1] else pair[1]
		if a.skill_ids.has(other):
			a.forget_skill(other)
		a.learn_skill(want)
	a.refresh_passive()

## DataManager.extractSaveContents 钩子：读档后 ≥167 的角色走完整同步，其余补补强档
func sync_difficulty_after_load() -> void:
	XTianqiNoDiffPassive.sync_after_load(self)  # 天启篇存档：开关开剥掉三个难度被动，关了补回（O-421）
	for aid in actors.keys():
		actors[aid].repair_strong_classified()
	for aid in actors.keys():
		if int(aid) >= 167:
			inherit_difficulty(actors[aid])
		else:
			sync_native_tier(actors[aid])

## BattleManager.startBattle 钩子：队伍里 ≥167 的队员重新同步（入队后难度档位可能变了）
func sync_difficulty_on_battle() -> void:
	for aid in party:
		if int(aid) >= 167 and actors.has(int(aid)):
			inherit_difficulty(actors[int(aid)])

## 出战栏单格写入（游戏代码里给某一格写角色号都走这里；全弱者通关资格在写入那一刻记，同一事件里写进又改回也接得住）
func set_battle_slot(i: int, id: int) -> void:
	battle_slots[i] = id
	XTianqiWeakClear.note_slot_id(self, id)


## Game_Party.removeActor：出战栏位里的变成空位并重排
func remove_actor(id: int) -> void:
	party.erase(id)
	_ensure_slots()
	if not battle_slots.has(id):
		return
	set_battle_slot(battle_slots.find(id), 0)
	rearrange_actors()
	XWeakChallenge.check(self)  # 弱者挑战 removeActor 包装


## initializeBattleMembers：按队伍前 5 人建立出战栏位（不足补 0）
## （前后各清一次超强者，同 add_actor）
func init_battle_slots() -> void:
	XItemMarks.enforce_party(self)
	var slots := []
	for i in MAX_BATTLE_MEMBERS:
		slots.append(party[i] if i < party.size() else 0)
	battle_slots = slots
	XItemMarks.enforce_party(self)
	XPets.sync_team_a(self)


func _ensure_slots() -> void:
	if battle_slots.size() != MAX_BATTLE_MEMBERS:
		init_battle_slots()


## rearrangeActors：出战栏位（按栏位顺序）在前，其余按角色编号升序（前后各清一次超强者，同 add_actor）
func rearrange_actors() -> void:
	_ensure_slots()
	XItemMarks.enforce_party(self)
	_rearrange_actors()
	XItemMarks.enforce_party(self)
	XPets.sync_team_a(self)
	XWeakChallenge.check(self)  # 弱者挑战 rearrangeActors 包装


func _rearrange_actors() -> void:
	var battle: Array[int] = []
	for id in battle_slots:
		if int(id) > 0 and party.has(int(id)):
			battle.append(int(id))
	var reserve: Array[int] = []
	for id in party:
		if not battle.has(id):
			reserve.append(id)
	reserve.sort()
	party = battle + reserve

func members() -> Array:
	return party.map(func(id): return actor(id))

## 出战上限 5：YEP_PartySystem 参数写 4，但后加载的 MrTS_BattleCharacterLimit 把 maxBattleMembers 改为 5（参数为空取默认）。
## 出战成员由 battle_slots 决定（整队页 XPartyScene）。
const MAX_BATTLE_MEMBERS := 5

## Game_Party.partyAbility：出战成员任一有该队伍能力（特性 64；0 遇敌减半 1 无遇敌 2 防偷袭 3 先发制人率上升 4 金钱双倍 5 物品掉落双倍）
func party_ability(id: int) -> bool:
	var list := battle_members()
	if helper() != null:
		list.append(helper())  # 天启篇：助力位的装备效果也算
	return list.any(func(a): return not a.traits_with_id(64, id).is_empty())


## YEP Game_Party.battleMembers：出战栏位里的非空角色（栏位顺序）；先清掉出战栏里的超强者（XItemMarks.enforce_party）
## 天启篇（XTianqi.active）：只取前 4 格（上场），第 5 格是助力位，见 helper()
func battle_members() -> Array:
	_ensure_slots()
	XItemMarks.enforce_party(self)
	var out := []
	var n := XTianqi.fighter_slots(self)
	for i in n:
		var id = battle_slots[i]
		if int(id) > 0 and party.has(int(id)) and not XAlienBattle.possessed(actor(int(id))):  # 异化夺舍 battleMembers 包装（Adv:80）：战斗中被夺舍的队友不算
			out.append(actor(int(id)))
	return out


## 天启篇助力位（出战栏第 5 格）：不上场，拿满经验，光环与装备效果照常对全队生效；原版档和空位返回 null
func helper() -> XActor:
	if not XTianqi.active(self):
		return null
	_ensure_slots()
	var id := int(battle_slots[XTianqi.HELPER_SLOT])
	return actor(id) if id > 0 and party.has(id) else null


## Game_Party.leader：第一个实际出战成员；出战栏全空时没有队首。
func leader() -> XActor:
	var battle := battle_members()
	return battle[0] if not battle.is_empty() else null


func switch(id: int) -> bool:
	return switches.get(id, false)

func set_switch(id: int, on: bool) -> void:
	switches[id] = on
	XGlobalVars.on_switch(id, on, self)  # 跨存档开关（Drill_VariablesAcrossArchive）

func variable(id: int) -> float:
	return variables.get(id, 0)

func set_variable(id: int, value: float) -> void:
	var floor_before := variable(id) if id == XTianqiSkillLevel.FLOOR_VAR else 0.0
	variables[id] = floorf(value)  # Game_Variables.setValue：数值一律 Math.floor。
	XGlobalVars.on_variable(id, value, self)  # 跨存档变量存取整前的原值（同 Drill_VariablesAcrossArchive）
	if id == XTianqiSkillLevel.FLOOR_VAR:
		XTianqiSkillText.note_floor(self, floor_before)  # 天启篇：技能等级上限跟层数走，回大厅提示一次（T886）
		XTianqiSkillLevel.settle(self)  # 天启篇：上限抬了，存满次数的招立刻升（T887）
	if id == 20 and XMagicWeapon.scale_active(null, self):
		XActor.read_touch()
		for a in actors.values():
			if a.param_cache_on:
				a.param_dirty = true

## 公式用的变量表 v[...]：未定义的按 0。
func variable_array(size := 5000) -> Array:
	var out := []
	out.resize(size)
	out.fill(0)
	for k in variables:
		if int(k) < size:
			out[int(k)] = variables[k]
	return out

func self_switch(map: int, event: int, letter: String) -> bool:
	return self_switches.get("%d,%d,%s" % [map, event, letter], false)

func set_self_switch(map: int, event: int, letter: String, on: bool) -> void:
	self_switches["%d,%d,%s" % [map, event, letter]] = on


func item_count(id: int) -> int:
	return items.get(id, 0)

## installNativeEconomyRuntime（CodexEconomy.redirect）：得到这些物品时改记肝帝积分（变量 206，每件 30）或换成合并后的货币；
## 小数倍率的零头累计在 eco_frac（$gameSystem._codexEcoFrac），凑满一件再给
const ECO_SCORE_VAR := 206
const ECO_TO_SCORE := {2451: 30, 1919: 30, 1350: 30}
const ECO_TO_ITEM := {184: [188, 1.0], 185: [188, 1.0], 186: [188, 1.0], 187: [188, 1.0], 2251: [2201, 1.0], 2301: [2201, 1.5], 2351: [2201, 1.5],
	1234: [1233, 3.0], 1991: [1981, 1.0], 2495: [2475, 1.0], 2496: [2476, 1.0], 2497: [2477, 1.0], 2498: [2478, 1.0], 2499: [2479, 1.0],
	2500: [2480, 1.0], 2501: [2481, 1.0], 2502: [2482, 1.0], 2503: [2483, 1.0], 2504: [2484, 1.0], 2505: [2485, 1.0], 2506: [2486, 1.0],
	2508: [2509, 1.0], 2510: [2511, 1.0], 2512: [2513, 1.0], 2514: [2515, 1.0], 2516: [2517, 1.0], 2518: [2519, 1.0], 2520: [2521, 1.0]}

## 这件物品现在 gain_item(id, 正数) 会不会整件挡下（不入包、不改记、不提示）。显示端在天启篇拿它先滤掉（T688）
func item_gain_blocked(id: int) -> bool:
	# installBossDifficultyRuntime 包在 Game_Party.gainItem 外：超强者伙伴号角在地狱以下得不到（不弹提示）；天启篇号角、下架丹药同（can_acquire_item）
	if not XItemMarks.can_acquire_item(self, XDB.rec("Items", id)):
		return true
	# installAlienationHide 包 Game_Party.gainItem：隐藏生效时异化能量、异化石得不到（O-283，见 XAlienHide）
	if XAlienHide.blocks_item(id):
		return true
	if XTianqiWeaponRework.blocks_item(self, id):  # T771 启封撤专武：专武图纸、碎片得不到
		return true
	if XTianqiSlotSwap.dead_book(self, id):  # T868：只教被藏配方的灵兽图纸得不到
		return true
	return XTianqiPetHide.blocks_item(id)  # 天启篇隐藏宠物：捕获道具、魔兽要诀、宠物口粮得不到


## 返回这次实际进包（或改记）的件数（T688）：被挡下＝0；到上限截掉的不算；改记成积分／合并货币的按原数算（结算照原名显示，原版设计）。
## 返回值只给显示端用，入包行为不变
func gain_item(id: int, amount: int) -> int:
	var before := id
	if amount > 0 and item_gain_blocked(id):
		return 0
	if amount > 0:
		# installNativeRaceRuntime：得到旧版祝福进阶石时换成正规 ID（CodexRaces.legacyItems）
		var races = XDB.table("CodexRaces")
		if races is Dictionary and int(races.get("legacyItems", {}).get(str(id), id)) != id:
			id = int(races.legacyItems[str(id)])
		if ECO_TO_SCORE.has(id):
			set_variable(ECO_SCORE_VAR, variable(ECO_SCORE_VAR) + amount * ECO_TO_SCORE[id])
			return amount
		if ECO_TO_ITEM.has(id):
			var t: Array = ECO_TO_ITEM[id]
			var total := float(eco_frac.get(str(t[0]), 0.0)) + amount * float(t[1])
			var n := floori(total + 1e-9)
			eco_frac[str(t[0])] = total - n
			if n > 0:
				_gain_raw(int(t[0]), n)
				XAchievement.on_item_gain(self, int(t[0]), n, before)
			return amount
	var had := item_count(id)
	_gain_raw(id, amount)
	# Star_AchievementSystem 包在 Game_Party.gainItem 里层：判定的是改记之后的物品（O-076 另看改记前的）
	XAchievement.on_item_gain(self, id, amount, before)
	var gained := item_count(id) - had
	if gained > 0:
		XDropFx.on_state_item_gain(self, id, gained)
	return gained

## Game_Party.maxItems：正式版运行时默认 9999；物品备注 <Max Item: x> 改成 max(1, x)（YEP_CoreEngine；练型者雷枝 2933、苦寒晶壳 2934 封顶 130，scan2_probe max_item）
static func item_max(id: int) -> int:
	var m: Dictionary = XDB.rec("Items", id).get("meta", {})
	if m.has("Max Item") and str(m["Max Item"]).strip_edges().is_valid_int():
		return maxi(1, int(str(m["Max Item"]).strip_edges()))
	return 9999

func _gain_raw(id: int, amount: int) -> void:
	items[id] = clampi(item_count(id) + amount, 0, item_max(id))
	if items[id] == 0:
		items.erase(id)

## source：天启篇装备随机身份的来源键（XTianqiRandom.on_register）；来源读档稳定的入口才传，空＝照 instanceId
func gain_gear(kind: String, base_id: int, amount: int, source := "") -> void:
	if source == "":
		source = XTianqi.gift_source(kind, base_id)  # 天启篇入队赠品期间（T398）：模块 recruit() 发的专属装备也按来源键；别处为空
	if amount > 0 and XAlienHide.blocks_base(kind, base_id):
		return  # installAlienationHide：隐藏生效时深渊残刃／残杖／残甲／残环得不到（O-283）
	if amount > 0 and XTianqiWeaponRework.blocks_gear(self, kind, base_id):
		return  # T771 启封撤专武：角色专武停产（招募、掉落、打造、商店、事件都走这里）
	if amount > 0 and XXmasGear.blocks_gain(self, kind, base_id):
		return  # 圣诞活动件（T798）：只发给西游档（启封、空档的通用发放一律拒收）
	if amount > 0:
		if kind == "armor" and base_id == XDemonCrown.ARMOR and not XDemonCrown.mutating():
			XDemonCrown.grant(self, amount)  # 魔冠 gainItem 包装：得到数据库那件改由成长账本发
			return
		var tianqi := XTianqi.active(self)
		for i in range(amount):
			# 西游档统一补至臻空候选，含战斗、挖宝和事件发奖。天启篇按来源键生成（R3）。
			var inst := XTianqiRandom.create_gear(self, kind, base_id, source) if tianqi \
				else (XXmasGear.create(self, kind, base_id) if XXmas.is_xmas_gear_base(kind, base_id) \
				else XGear.create_prestige_drop(kind, base_id, self))  # 圣诞活动件（T798）：绑定、全职业、灵影三条混沌在 XXmasGear.create
			if not inst.is_empty():
				register_gear(inst, source)
				if tianqi:
					XTianqiWeakAffix.try_drop(inst, self)  # T958：弱者专属词条掉落（需在 register_gear 分好 tq_seed_id 后、XDropFx 前）
				gear.append(inst)
				# 至臻装备入包闪光（installTreasureBatchRuntime 包 gainIndependentItem，XTreasureBatch／XPrestigeNotice）
				XTreasureBatch.note_gain(self, kind, base_id, str(inst.get("name", "")), int(inst.get("iconIndex", 0)), 1, inst)
				XDropFx.on_state_gear_gain(self, inst)
		XGrowthForge.on_gain(self, kind, base_id)  # 利维坦锻造／狂妄 gainItem 包装：第一次拥有心钢／狂妄一族时解锁锻造配方
	elif XGearSpend.on(self):  # T854／T958 启封：先扣普通件，带弱者专属未经确认绝不默默扣掉
		var allow_exc := XGearSpend._exclusive_confirmed
		var line := XGearSpend.hint(self, kind, base_id, -amount, allow_exc)
		XGearSpend.take(self, XGearSpend.usable(self, kind, base_id, allow_exc).slice(0, -amount), false)
		if line != "":
			XToast.show_text(line)
	else:
		for i in range(-amount):
			var idx := gear.find_custom(func(e): return e.kind == kind and int(e.base) == base_id)
			if idx >= 0:
				lose_gear(gear[idx], false)  # 按底子扣（getMatchingBaseItem→removeIndependentItem），不经这一件的 gainItem，不记云裳账本

## 装备离开背包、不再属于队伍（卖出、存进仓库、分解、按底子扣）的统一出口：从背包拿掉这件实例，返回有没有拿到。
## record：这一件是直接被失去的（原版 $gameParty.loseItem(这件)），带 _yunUid 的云裳天衣就照 installNativeYunshangRuntime 第 200～204 行的
## gainItem 包装记进订单账本（重放时由账本移除，读更早的档也移除）；账本不可用时照常拿掉（原版这里会抛错、卖不掉）。
## 穿上／卸下（XEquipment.change、专属角色招募时装上法宝）是交换，不走这里。
func lose_gear(item: Dictionary, record := true) -> bool:
	item = XAffixAbsorb.real(item)  # 吸取视图规范回原始实体（原版 installAbyssMerchantRuntime.loseItem 先 real）；传进来的本来就是实体时原样返回（核查 P3，11-15）
	var i := gear.find_custom(func(e): return is_same(e, item))
	if i < 0:
		return false
	if record and str(item.get(XDemonCrown.UID, "")) != "" and XDemonCrown.lost(self, item):
		return true  # 魔冠 gainItem 包装：记 removed，重放已把这件拿掉
	if record and str(item.get("_yunUid", "")) != "":
		XYunshangOrders.lost(self, item)
		i = gear.find_custom(func(e): return is_same(e, item))
	if i >= 0:
		gear.remove_at(i)
	return true

func register_gear(item: Dictionary, source := "") -> void:
	var defaults := XGear.template(str(item.kind),int(item.base))
	for key in ["equipment","upgradeSlots","originalUpgradeSlots","boostCount","upgrades","affixIds","baseName"]:
		if not item.has(key):item[key]=defaults.get(key)
	if not item.has("instanceId"):
		item.instanceId = "xg:%d" % next_gear_id
		next_gear_id += 1
	else:
		next_gear_id = maxi(next_gear_id,int(str(item.instanceId).get_slice(":",1))+1)
	XOrbs.layout(item, orb_seed)
	XTianqiRandom.on_register(self, item, source)  # 天启篇装备随机身份 tq_seed_id：入包即分配（读档时 flags 还没读进来，由 XTianqiSave.after_load 末尾补号）

func owns_gear(item: Dictionary) -> bool:
	for e in gear:
		if is_same(e,item):return true
	for a in actors.values():
		for e in a.raw_equip_list():
			if is_same(e,item):return true
	return false

func gear_count(kind: String, base_id: int) -> int:
	return gear.filter(func(e): return e.kind == kind and int(e.base) == base_id).size()

## 物品记 "i:<ID>"，装备记实例 ID（原版独立装备各有自己的 ID）
static func seen_key(rec: Dictionary) -> String:
	return str(rec.instanceId) if rec.has("instanceId") else "i:%d" % int(rec.get("id", 0))

func is_new(rec: Dictionary) -> bool:
	return not rec.is_empty() and not seen.has(seen_key(rec))

func mark_seen(rec: Dictionary) -> void:
	if not rec.is_empty():
		seen[seen_key(rec)] = true

## Game_Party.gainGold：clamp(GOLD_MIN, maxGold)。上限是 YEP_CoreEngine「Gold Max」999999999999（9999 亿）；
## 正式版 rpg_objects 把下限改成 -99999999，精魂可以扣成负数（O-085：重制下限为 0）
const GOLD_MAX := 999999999999
const GOLD_MIN_ORIGINAL := -99999999
## O-085：精魂不扣成负数；设 false 恢复原版下限 -99999999
static var GOLD_FLOOR_ZERO := true

func gain_gold(amount: int) -> void:
	gold = clampi(gold + amount, 0 if GOLD_FLOOR_ZERO else GOLD_MIN_ORIGINAL, GOLD_MAX)


# ---- 存档 ----
func to_dict() -> Dictionary:
	_ensure_slots()
	var is_tq := XTianqi.active(self)
	var a := {}
	for id in actors:
		if XTianqiPlaceholders.drop_from_save(int(id), is_tq):
			continue  # 核查 P1-1：没开放或已关模块的启封占位角色不落盘（以前漏进来的，下次存档就清掉）
		var x2: XActor = actors[id]
		a[str(id)] = {"level": x2.level, "exp": x2.exp_total, "skills": x2.skill_ids, "equips": x2.equips,
			"hp": x2.hp, "mp": x2.mp, "tp": x2.tp, "states": x2.state_ids, "stateTurns": x2.state_turns,
			"buffs": x2.buffs, "buffTurns": x2.buff_turns, "cooldowns": x2.cooldowns,
			"lastCommand": x2.last_command, "lastBattleSkill": x2.last_battle_skill, "zhenqi": x2.zhenqi}
		# 技能熟练度（_skillMasteryLevels／_skillMasteryUses）：没有就不写，旧档读回是 0 级
		if not x2.mastery_levels.is_empty() or not x2.mastery_uses.is_empty():
			var m := XSkillMastery.to_save(x2)
			a[str(id)]["masteryLevels"] = m[0]
			a[str(id)]["masteryUses"] = m[1]
		if not x2.mastery_group.is_empty():  # 天启篇招式归并（T869）；没用过就不写
			a[str(id)]["masteryGroups"] = XTianqiSkillLevel.to_save(x2)
		# A removed-death result can leave a native battler alive at zero HP.
		# Persist only this exceptional state; legacy saves retain their HP fallback.
		if x2.resource_death_blocked:
			a[str(id)]["resourceDeathBlocked"] = true
		# 事件改过的职业、称号、名字与图像（321／324／320／322）；没改过的不写，旧档读回照数据库
		if x2.class_id != int(x2.data().get("classId", 0)) or not x2.class_exp.is_empty():
			a[str(id)]["classId"] = x2.class_id
			a[str(id)]["classExp"] = x2.class_exp
		if x2.nickname_saved or x2.nickname != str(x2.data().get("nickname", "")):
			a[str(id)]["nickname"] = x2.nickname
		if not x2.looks.is_empty():
			a[str(id)]["looks"] = x2.looks
		# 状态脚本的私有字段（Game_Actor 上的 _stackingPoison 等随局内存档）；没有就不写
		var sd := x2.state_data.duplicate(true) if not x2.state_data.is_empty() else {}
		var wound_pack := XTianqiSkills.heal_cut_pack(x2)
		if not wound_pack.is_empty():
			sd["_xtqWound"] = wound_pack
		if not sd.is_empty():
			a[str(id)]["stateData"] = sd
	var race_out := race
	if race.get("actors") is Dictionary:
		var rclean := {}
		var dropped_race := false
		for rk in race.actors:
			if XTianqiPlaceholders.drop_from_save(int(rk), is_tq):
				dropped_race = true
				continue
			rclean[rk] = race.actors[rk]
		if dropped_race:
			race_out = race.duplicate()
			race_out["actors"] = rclean
	var items_out := items
	var pend_horn := XRimuru.pending_horn_count(self)
	if pend_horn > 0:
		items_out = items.duplicate()
		items_out[XRimuru.HORN] = int(items_out.get(XRimuru.HORN, 0)) + pend_horn  # T708（R2 P2-4）：预约未执行时存档不丢号角
	return {"version": SAVE_VERSION, "mode": "xiyou", "difficulty": difficulty, "party": party, "battleSlots": battle_slots, "actors": a, "gold": gold,
		"items": items_out, "lastItem": last_item, "gear": gear, "nextGearId":next_gear_id, "orbSeed": orb_seed, "saveCount": save_count, "orbState": orb_state, "switches": switches, "variables": variables, "selfSwitches": self_switches,
		"mapId": map_id, "x": x, "y": y, "direction": direction, "steps": steps, "playSeconds": play_seconds, "rom": rom,
		"seen": seen.keys(), "flags": flags, "actorName": actor_name, "designation": designation, "actorOps": actor_ops,
		"unlockedMaps": unlocked_maps.keys(), "hangUp": hang_up, "hangUpTotal": hang_up_total, "lotteryRandom": lottery_random, "pingbiQuality": pingbi_quality, "followersVisible": followers_visible, "playerMoveSpeed": player_move_speed, "battleBgm": battle_bgm, "vehicles": [vehicle(0), vehicle(1), vehicle(2)], "vehicleType": vehicle_type, "walkingBgm": walking_bgm, "battleback": battleback, "erasedEvents": erased_events, "mapEvents": map_event_snapshot.call() if map_event_snapshot.is_valid() else map_events, "encounterEnabled": encounter_enabled, "allowAutosave": allow_autosave, "screen": screen.to_dict(), "actorMaxLevel": actor_max_level,
		"dungeon": dungeon, "bossMastery": boss_mastery, "raceSupply": race_supply, "race": race_out, "alienLedger": alien_ledger, "unknownOrigin": unknown_origin, "ecoFrac": eco_frac,
		"shopStock": shop_stock, "zhenqiSpec": zhenqi_spec, "guideSeen": guide_seen, "achievements": achievements, "enemyBook": enemy_book, "crafting": crafting, "pets": pets, "training": training, "mvParamPlus": mv_param_plus, "phwarehouse": warehouses, "saveactors": saved_actors, "playerCostume": player_costume, "costumeOff": costume_off, "actorAdvance": XAdvance.to_save(actor_advance), "partySkills": XPartySkills.to_save(party_skills), "codexRaven": XRaven.to_save(raven), "codexGarou": XGarou.to_save(garou)}

static func _is_num(v) -> bool:
	return v is int or v is float


static func _abort_load(prior: XState, at: int) -> XState:
	_become_current(prior)
	XTianqiSummit.enter(at)  # 退回原来那份，正在跑的 34～36 层也退回（T1016）
	return null


static func from_dict(d: Dictionary) -> XState:
	# dev.099 once persisted strict engine-specific RNG state. Ignore that obsolete
	# field even across engine upgrades; fresh runtime streams start lazily.
	var prior := current
	var at := XTianqiSummit._at
	if not _is_num(d.get("difficulty")) or not (d.get("actors") is Dictionary):
		return null
	var s := XState.new()
	# T562 P1-1／T948：按目标存档的档位读表并先清旧档状态与缓存，让读档过程与冷启动一致，_become_current 里收回；
	# 若中途遇到损坏结构，由 _abort_load(prior) 还原原来的 current 与模式口径（P3-3），不把当前档留空。
	var tq_flags = d.get("flags", {}).get("tianqi") if d.get("flags") is Dictionary else null
	var is_tq := tq_flags is Dictionary and int(tq_flags.get("rules", 0)) >= 1
	XTextFix.begin_load(is_tq)
	_prepare_load()
	s.difficulty = int(d.difficulty)
	for id_s in d.actors:
		if XTianqiPlaceholders.drop_from_save(int(id_s), is_tq):
			continue  # 核查 P1-1（R2）：角色恢复、装备登记前就排除应丢弃的占位行（开着且隐藏／关了占位）
		var raw_row = d.actors[id_s]
		if not (raw_row is Dictionary):
			return _abort_load(prior, at)
		var row: Dictionary = raw_row
		if not (_is_num(row.get("level")) and _is_num(row.get("exp")) and _is_num(row.get("hp")) and _is_num(row.get("mp"))
				and row.get("skills") is Array and row.get("equips") is Array and row.get("states") is Array):
			return _abort_load(prior, at)
		var x2 := XActor.new().setup(int(id_s))
		if row.has("classId") and not XDB.rec("Classes", int(row.classId)).is_empty():
			x2.class_id = int(row.classId)
		for k in row.get("classExp", {}):
			x2.class_exp[int(k)] = int(row.classExp[k])
		if row.has("nickname"):
			# T562 R3：存什么读什么，不按档位改存值（换名只在显示层 display_nickname）；再存时原样写回
			x2.nickname = str(row.nickname)
			x2.nickname_saved = true
		if row.get("looks") is Dictionary:
			x2.set_looks(row.looks)
		x2.change_level(int(row.level))
		x2.exp_total = int(row.exp)
		x2.skill_ids.assign(row.skills.map(func(v): return int(v)))
		x2.equips = row.equips
		x2.state_ids.assign(row.states.map(func(v): return int(v)))
		for k in row.get("stateTurns", {}):
			x2.state_turns[int(k)] = int(row.stateTurns[k])
		x2.buffs.assign(row.get("buffs", [0, 0, 0, 0, 0, 0, 0, 0]).map(func(v): return int(v)))
		x2.buff_turns.assign(row.get("buffTurns", [0, 0, 0, 0, 0, 0, 0, 0]).map(func(v): return int(v)))
		x2.refresh_passive()
		x2.hp = float(row.hp)
		x2.mp = float(row.mp)
		x2.tp = float(row.get("tp", 0.0))
		x2.resource_death_blocked = bool(row.get("resourceDeathBlocked", false))
		x2.state_data = row.get("stateData", {}).duplicate(true) if row.get("stateData") is Dictionary else {}
		if x2.state_data.has("_xtqWound"):
			XTianqiSkills.heal_cut_unpack(x2, x2.state_data["_xtqWound"])
			x2.state_data.erase("_xtqWound")
		x2.last_command = str(row.get("lastCommand", ""))
		x2.last_battle_skill = int(row.get("lastBattleSkill", 0))
		# 真气：旧档没有这一项时为空，第一次用到时给初值（XZhenqi.data）
		x2.zhenqi = XZhenqi.from_save(row.zhenqi) if row.has("zhenqi") and row.zhenqi is Dictionary and not row.zhenqi.is_empty() else {}
		for k in row.get("cooldowns", {}):
			x2.cooldowns[int(k)] = float(row.cooldowns[k])
		XSkillMastery.from_save(x2, row.get("masteryLevels", {}), row.get("masteryUses", {}))
		if row.has("masteryGroups"):
			XTianqiSkillLevel.from_save(x2, row.masteryGroups)
		s.actors[int(id_s)] = x2
	if not (d.get("party") is Array and _is_num(d.get("gold")) and d.get("items") is Dictionary and d.get("gear") is Array):
		return _abort_load(prior, at)
	s.party.assign(d.party.map(func(v): return int(v)))
	# 旧档没有出战栏位：按队伍前 5 人（toInitializeBattleMembers）
	s.battle_slots = Array(d.get("battleSlots", [])).map(func(v): return int(v))
	s._ensure_slots()
	s.gold = int(d.gold)
	for k in d.items:
		s.items[int(k)] = int(d.items[k])
	s.last_item = int(d.get("lastItem", 0))
	s.gear = d.gear
	s.next_gear_id = int(d.get("nextGearId",1))
	s.save_count = int(d.get("saveCount", 0))
	# 没有宝珠种子的旧档：照正式 seedFromSave 由存档内容算出（同一存档每次读都一样）
	var os: Dictionary = d.get("orbState", {})
	s.orb_state = {"n": {}, "returns": {}, "inbox": {}, "recent": os.get("recent", [])}
	for key in ["n", "returns", "inbox"]:
		for k in os.get(key, {}):
			s.orb_state[key][str(k)] = int(os[key][k])
	s.orb_seed = int(d.orbSeed) if d.has("orbSeed") else XOrbs.hash32(JSON.stringify([float(d.get("playSeconds", 0)), s.gold, d.party]))
	for a in s.actors.values():
		for e in a.raw_equip_list():
			if not (e is Dictionary and e.has("kind") and e.has("base")):
				return _abort_load(prior, at)
			s.register_gear(e)
	for e in s.gear:
		if not (e is Dictionary and e.has("kind") and e.has("base")):
			return _abort_load(prior, at)
		s.register_gear(e)
	s.warehouses = XWarehouse.from_save(s, d.get("phwarehouse", {}))
	s.saved_actors = XActorWarehouse.from_save(d.get("saveactors", []))
	s.player_costume = XChangeClothes.from_save(d.get("playerCostume"))
	s.costume_off = XCostumes.from_save(d.get("costumeOff"))
	s.actor_advance = XAdvance.from_save(d.get("actorAdvance"))
	s.party_skills = XPartySkills.from_save(d.get("partySkills"))
	s.raven = XRaven.from_save(d.get("codexRaven"))
	s.garou = XGarou.from_save(d.get("codexGarou"))
	XImportedBalance.migrate_party(s, is_tq)  # installImportedBalanceRuntime extractSaveContents 包装：停用角色挪出队伍与出战栏（T708 R2 P2-3：显式传目标档模式 is_tq）
	XGear.revert_exclusive_affixes(s)  # v0.57 extractSaveContents 包装：旧专武前缀武器转回普通装备（开关 XGear.EXCLUSIVE_V056）
	XGear.migrate_top_quality(s, is_tq)  # T784：西游档已有装备品质按底子与全部词条取最高档，只升不降（开关 XGear.QUALITY_TOP_V784）
	XYomiJingliu.after_load(s)  # 镜流 extractSaveContents 包装：整理技能、清放血累计
	XLiuying.after_load(s)  # 流萤 extractSaveContents 包装：按等级、进阶学忘
	XShieldLedger.clear_all()  # 护盾账本 extractSaveContents 包装：清空
	XBinding.clear_all(s)  # 绑定 extractSaveContents 包装：清数据与形态状态
	XTusu.clear(s)  # 屠苏 extractSaveContents 包装：清全队持武状态与本场数据
	for a in s.actors.values():a.refresh_passive()
	if not (d.get("switches") is Dictionary and d.get("variables") is Dictionary and d.get("selfSwitches") is Dictionary):
		return _abort_load(prior, at)
	if not (_is_num(d.get("mapId")) and _is_num(d.get("x")) and _is_num(d.get("y")) and _is_num(d.get("direction")) and _is_num(d.get("steps")) and _is_num(d.get("playSeconds"))):
		return _abort_load(prior, at)
	for k in d.switches:
		s.switches[int(k)] = bool(d.switches[k])
	for k in d.variables:
		s.variables[int(k)] = d.variables[k]
	s.self_switches = d.selfSwitches
	# dev.165 前的 Godot 档可能跳过未知 PHWarehouse create，却已开启管理员第二页；
	# 第二页只有 show。只补这种缺新字段且已解锁的旧档，不改变普通 show 或已有仓库。
	if not d.has("phwarehouse") and s.self_switch(4, 8, "A"):
		XWarehouse.create(s, "<仓库:999>")
	s.map_id = int(d.mapId)
	s.x = int(d.x)
	s.y = int(d.y)
	s.direction = int(d.direction)
	s.steps = int(d.steps)
	s.play_seconds = float(d.playSeconds)
	var rom: Dictionary = d.get("rom", {}) if d.get("rom", {}) is Dictionary else {}
	s.rom = {"x": rom.get("x", []).map(func(v): return float(v)), "xn": int(rom.get("xn", 0)),
		"xs": rom.get("xs", []).map(func(v): return int(v)), "xsn": int(rom.get("xsn", 0)),
		"g": rom.get("g", []).map(func(v): return int(v)), "gn": int(rom.get("gn", 0)),
		"m": rom.get("m", []).map(func(v): return int(v))}  # 藏宝图本轮挖过的宝点（$gameParty.GameMapxy，见 XTreasureMap）
	s.flags = d.get("flags", {}) if d.get("flags", {}) is Dictionary else {}
	XTusu.sync_kairen_skills(s)  # 屠苏 extractSaveContents 包装：按进阶阶数同步开刃被动（开刃记在 flags，读完才同步）
	s.actor_name = str(d.get("actorName", ""))
	var dg = d.get("designation", {})
	s.designation = {"name": str(dg.name), "icon": int(dg.icon), "color": str(dg.color)} if dg is Dictionary and dg.has("name") else {}
	var raw_ops = d.get("actorOps", [])
	if not (raw_ops is Array):
		return _abort_load(prior, at)
	for op in raw_ops:
		if not (op is Dictionary and op.has("op") and op.has("skill")):
			return _abort_load(prior, at)
		var one := {"op": str(op.op), "skill": int(op.skill), "ids": op.get("ids", []).map(func(v): return int(v)),
			"exclude": op.get("exclude", []).map(func(v): return int(v)), "named": bool(op.get("named", false))}
		if op.has("from"):   # 只有 replace 带 from；别的操作不加键，存读档往返保持逐字相同
			one["from"] = int(op.from)
		s.actor_ops.append(one)
	for k in d.get("seen", []):
		s.seen[str(k)] = true
	s.hang_up = d.get("hangUp", {})
	s.dungeon = d.get("dungeon", {})
	s.boss_mastery = d.get("bossMastery", {})
	s.race_supply = d.get("raceSupply", {})
	var rc = d.get("race", {})
	s.race = rc.duplicate(true) if rc is Dictionary else {}
	if s.race.get("actors") is Dictionary:
		for rk in (s.race.actors as Dictionary).keys():  # 核查 P1-1（R2）：清掉旧档里残留的占位种族记录
			if XTianqiPlaceholders.drop_from_save(int(rk), is_tq):
				s.race.actors.erase(rk)
	var al = d.get("alienLedger", {})
	s.alien_ledger = al.duplicate(true) if al is Dictionary else {}
	XAlienHide.migrate(s)  # installAlienationHide extractSaveContents 包装：隐藏生效时异化实例还原、六件物品归档（只跑一次，O-283）
	var uo = d.get("unknownOrigin")
	s.unknown_origin = int(uo) if uo != null else null
	var gs = d.get("guideSeen", {})
	s.guide_seen = gs.duplicate() if gs is Dictionary else {}
	s.eco_frac = d.get("ecoFrac", {})
	var ac = d.get("achievements", {})
	s.achievements = ac.duplicate() if ac is Dictionary else {}
	var eb = d.get("enemyBook", {})
	s.enemy_book = eb.duplicate(true) if eb is Dictionary else {}
	var cr = d.get("crafting", {})
	s.crafting = cr.duplicate(true) if cr is Dictionary else {}
	var pt = d.get("pets", {})
	s.pets = pt.duplicate(true) if pt is Dictionary else {}
	var pet_target := XPets.team_a_actor(s) if not XPets.war_pet(s).is_empty() else null
	s.pet_team_actor = pet_target.actor_id if pet_target != null else 0
	var pp = d.get("mvParamPlus", {})
	s.mv_param_plus = pp.duplicate(true) if pp is Dictionary else {}
	var tr = d.get("training", {})
	s.training = tr.duplicate(true) if tr is Dictionary else {}
	s.shop_stock = XShopStock.from_save(d.get("shopStock", {}))
	var zs = d.get("zhenqiSpec", {})
	for part in ["w", "e", "weaponTrials"]:
		for k in (zs.get(part, {}) if zs is Dictionary and zs.get(part, {}) is Dictionary else {}):
			s.zhenqi_spec[part][str(k)] = 1
	s.hang_up_total = int(d.get("hangUpTotal", 0))
	s.lottery_random = (d.get("lotteryRandom", {}) as Dictionary).duplicate() if d.get("lotteryRandom", {}) is Dictionary else {}
	s.pingbi_quality = Array(d.get("pingbiQuality", [])).map(func(v): return bool(v))
	s.followers_visible = bool(d.get("followersVisible", XDB.system().get("optFollowers", false)))
	s.player_move_speed = clampi(int(d.get("playerMoveSpeed", 4)), 1, 6)
	s.battle_bgm = d.get("battleBgm", {}) if d.get("battleBgm", {}) is Dictionary else {}
	# 载具：旧档没有＝System 起始位置、走路；缺的键按缺省补
	var vs = d.get("vehicles", [])
	for i in VEHICLE_TYPES.size():
		var v := default_vehicle(i)
		if vs is Array and i < vs.size() and vs[i] is Dictionary:
			for k in v:
				if vs[i].has(k):
					v[k] = vs[i][k]
			for k in ["mapId", "x", "y", "direction", "characterIndex", "altitude"]:
				v[k] = int(v[k])
			v.driving = bool(v.driving)
			if not (v.bgm is Dictionary):
				v.bgm = null
		s.vehicles.append(v)
	s.vehicle_type = str(d.get("vehicleType", "walk"))
	s.walking_bgm = (d.walkingBgm as Dictionary).duplicate() if d.get("walkingBgm") is Dictionary else null
	if s.vehicle_type != "walk" and not VEHICLE_TYPES.has(s.vehicle_type):
		s.vehicle_type = "walk"
	var bb = d.get("battleback", [])
	s.battleback = [str(bb[0]), str(bb[1])] if bb is Array and bb.size() == 2 else []
	s.erased_events.assign(Array(d.get("erasedEvents", [])).map(func(v): return int(v)))
	s.map_events = d.get("mapEvents", {}) if d.get("mapEvents", {}) is Dictionary else {}
	s.encounter_enabled = bool(d.get("encounterEnabled", true))
	s.allow_autosave = bool(d.get("allowAutosave", true))  # 原版 canAutosave：_allowAutosave 未定义时 initAutosave 为 true
	s.screen = XScreenFx.from_dict(d.get("screen"))
	# dev.032 以前的存档没有这一项：按初值（原版开局就是插件参数）
	s.actor_max_level = int(d.get("actorMaxLevel", default_max_level()))
	if d.has("unlockedMaps"):
		for k in d.unlockedMaps:
			s.unlocked_maps[int(k)] = true
	elif s.self_switch(4, 20, "A"):
		# dev.016 及以前的 Godot 档没有解锁记录：已到过大厅的补大厅（所在地图由 load_map 照常解锁）
		s.unlocked_maps[4] = true
	XGlobalVars.apply(s)  # extractSaveContents 之后：跨存档变量盖掉档里的值
	for aid in s.actors.keys():  # 核查 P1-1：兜底清理未开放／已关模块的启封占位角色
		if XTianqiPlaceholders.drop_from_save(int(aid), XTianqi.active(s)):
			s.actors.erase(aid)
	s.sync_difficulty_after_load()
	_become_current(s)
	XXmasGear.after_load(s)  # 圣诞活动件（T798 R1）：西游档两把活动武器只留前一把、启封／空档穿戴栏的活动件退回背包；只动活动件
	# 谷雨 extractSaveContents 包装：syncAll。原版包装在原函数之后，读的是新档的进阶次数；
	# XGuyu.stage 查 XState.current，所以要等换成新档后再同步（沙僧二审 S2-2-01）
	XGuyu.after_load(s)
	XGarou.after_load(s)  # 饿狼 extractSaveContents 包装：clearBattle＋sync
	XPets.loaded(s)
	XTianqiSave.after_load(s)  # 天启篇存档门面：唯一的读档后入口（分区迁移、五条悟进阶表版本、装备随机身份补号），幂等
	XXufeng.after_load(s)  # 西游档徐凤年重做（T440）：按当前开关双向同步既有 76/129/143 装备实例，保留随机属性、强化与词缀
	XRimuru.after_load(s)  # 西游档利姆露重做（T708）：双向同步 93/127、老档 166 技能迁移、低级 W93 合法卸下与待穿 127 重试
	XAffixAbsorb.after_load(s)  # T779：补齐原版 installIntegratedV029Runtime U.sync，仅西游档给缺 10455 的开放专武角色补学（天启篇不动）
	XXiyouNerf.after_load(s)  # 西游档离群削弱（T465）：按当前开关双向同步既有 Weapon 87 实例，保留宝珠、强化与词缀
	XQilinxing.after_load(s)  # 西游档 142 天海麒麟星（T702）：A2 旧档补发、CE 2500 老档自愈、既有专武/战甲实例双向同步
	XXiyouForgeBooks.after_load(s)  # 西游档锻造书修复（T757）：一次性幂等迁移老档 known["463"/"464"] → 466/467（宁多给、不收回）
	XMagicWeapon.after_load(s)  # T476：西游档老存档 >99 级法宝按 888→99 等比例折算写回（加迁移标记只折一次）
	XWeakChallenge.after_load(s)  # 弱者挑战 extractSaveContents 包装：按本局标记学／忘 10357（不回满）
	# setup时曾缓存空状态；恢复完当前存档后重建效果快照，不额外夹HP／MP。
	for a in s.actors.values():
		a.param_mark_dirty()
		a.param_refresh()
	return s
