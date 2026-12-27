class_name XDropFx
extends CanvasLayer
## 稀有掉落像素特效统一引擎（T823；D450／D451／D453；设计稿 v0.2）。
## - 四档阶梯：1 珍稀（小而干脆）、2 秘宝（A 黑金印章重砸）、3 神话（A→B 双印破晶）、4 绝世（B 流星碎晶＋1/3屏巨图标＋停住待按）。
## - 全游戏统一入口：战斗倒下／胜利汇总、藏宝图与赌场批量收官、地图拾取／事件、里程碑合成；普通商店买入静默防误触。
## - 挂机／自动战斗／快进模式永不暂停、不压暗、不等按键，收为顶部紧凑小条；多件同出合并为单次主演出＋紧凑附列。
## - 全程 2px 像素网格＋整数倍率锐利图标；独立视觉 RNG（零触碰逻辑随机流）；真实时间 real_dt 驱动；WCAG 350ms 闪光冷却。

## ---- 总开关与分轨回退开关（一键无损回退） ----
static var ENABLED := true
static var REPLACE_LEGACY := true
static var CLASSIC_ENABLED := true
static var TIANQI_ENABLED := true
## T830-C5（D462）：启封档只看 tianqi_data/drop_fx.json 的 v10 段，不和西游表合并取高；false（或掉率重设计总开关关）＝回到两表取高
static var TIANQI_SEPARATE_RULES := true

const CONFIG_KEY := "rareDropFxMode"
const MODE_NAMES := ["完整", "柔和去闪", "仅横幅", "关"]
const TIER_NAMES := ["", "珍稀", "秘宝", "神话", "绝世"]
const TIER_STAMPS := ["", "珍", "秘", "神", "绝"]

const RULES_PATH := "res://modes/xiyou/drop_fx_rules.json"
const TIANQI_RULES_PATH := "res://modes/xiyou/tianqi_data/drop_fx.json"
const LAYER := 95
const FLASH_COOLDOWN_MS := 350
const MERGE_WINDOW_SEC := 0.15
const MAX_EXTRAS_SHOWN := 4

## 测试与诊断钩子
static var history: Array = []          # 每次实际触发记录（最多 128 条）
static var hangup_report: Array = []    # 挂机出货诊断计数（最多 64 条，非玩家界面战报）
static var audio_log: Array = []        # SE 触发记录（最多 128 条）
static var force_mobile_particles := false
static var test_hold_enabled := false   # 默认 headless 不阻塞 await；专项测试可置 true 测停住待按状态机
static var test_fast_forward := false   # 专项测试用：模拟快进态
static var _rules_classic: Dictionary = {}
static var _rules_tianqi: Dictionary = {}
static var _rules_loaded := false
static var _icon_img_cache: Dictionary = {}
static var _atlas_img_cache: Dictionary = {}
static var _pending_mount: XDropFx = null

## 状态跟踪（抑制范围、批量缓冲、战斗缓冲、直接入包微合并）
static var _suppress_depth := 0
static var _batch_depth := 0
static var _batch_tag := ""
static var _batch_items: Array = []
static var _in_battle := false
static var _battle_items: Array = []
static var _battle_collapse_snaps: Array = []
static var _direct_items: Array = []
static var _direct_timer := 0.0
static var _last_flash_ms := -10000
static var _hit_stop_id := 0
static var _bgm_duck_active := false
static var _bgm_restoring := false
static var _bgm_restore_from_db := 0.0
static var _bgm_restore_elapsed := 0.0
static var _bgm_last_usec := 0
const BGM_RESTORE_SEC := 0.60

## 节点实例状态
var stage: FxCanvas
var _active := false
var _tier := 0
var _mode := 0
var _is_hangup := false
var _item: Dictionary = {}
var _extras: Array = []
var _source := ""
var _t := 0.0
var _dur := 0.0
var _waiting_input := false
var _can_skip_at := 0.0
var _dismissed := false
var _cues_fired := {}
var _last_usec := 0
var _debug_frozen := false
var _pending_t4_queue: Array = []       # 第 4 档停住期间新来的第 4 档排队，按掉后顺播
var _pending_low_entries: Array = []    # 演出期间新来的低档合并排队，按掉后转顶部小条
var _dismiss_swallow_until_ms := 0      # 点掉第 4 档后短时吞掉残余触摸抬起／模拟鼠标事件
var _swallow_t23_touch_index := -1      # 第 2/3 档被触屏模拟鼠标收掉后，等待吃掉同一次按压的配对触屏按下（index 0）
var _swallow_t23_emu_mouse := false     # 防御：若触屏按下先于模拟鼠标左键到达，吃掉同帧配对模拟鼠标左键按下
var _swallow_t23_frame := -1            # 配对吞吐发起帧号，跨帧未等到自动清零，绝不残留
var _last_scene_id := 0                 # 记录当前场景实例 ID，切场景时兜底立刻恢复 BGM

## 顶部挂机/仅横幅小条独立队列（绝不阻塞主流程，逐条顺滑展示，积压自动合并）
var _ticker_active := false
var _ticker_tier := 0
var _ticker_item: Dictionary = {}
var _ticker_extras_count := 0
var _ticker_t := 0.0
var _ticker_dur := 1.5
var _ticker_queue: Array = []

signal presentation_finished


# =========================================================================
# 一、规则加载、开关判定与档位分类
# =========================================================================

static func reset_runtime() -> void:
	history.clear()
	hangup_report.clear()
	audio_log.clear()
	test_fast_forward = false
	_suppress_depth = 0
	_batch_depth = 0
	_batch_tag = ""
	_batch_items.clear()
	_in_battle = false
	_battle_items.clear()
	_battle_collapse_snaps.clear()
	_direct_items.clear()
	_direct_timer = 0.0
	_last_flash_ms = -10000
	_restore_bgm_immediate()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var node := tree.root.get_node_or_null("XDropFx") as XDropFx
		if node != null:
			node._pending_t4_queue.clear()
			node._pending_low_entries.clear()
			node._dismiss_swallow_until_ms = 0
			node._clear_t23_pair_swallow()
			node.debug_clear()


static func reload_rules() -> void:
	_rules_loaded = false
	_rules_classic = {}
	_rules_tianqi = {}


static func _ensure_rules() -> void:
	if _rules_loaded:
		return
	_rules_loaded = true
	_rules_classic = _read_json(RULES_PATH)
	if not XDataFile.missing(TIANQI_RULES_PATH):
		_rules_tianqi = _read_json(TIANQI_RULES_PATH)
	else:
		_rules_tianqi = {}


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


static func enabled_for(s) -> bool:
	if not ENABLED:
		return false
	if s != null and XTianqi.active(s):
		return TIANQI_ENABLED
	return CLASSIC_ENABLED


static func effective_mode(s = null) -> int:
	if not enabled_for(s):
		return 3
	var m := XConfig.rare_drop_fx_mode()
	if m >= 3:
		return 3
	if XUiSkin.on():
		var mot := XUiSkin.motion()
		if mot == XUiSkin.Motion.OFF:
			return maxi(m, 2)
		if mot == XUiSkin.Motion.SIMPLE:
			return maxi(m, 1)
	return clampi(m, 0, 3)


static func mode_text(v := -1) -> String:
	var idx := XConfig.rare_drop_fx_mode() if v < 0 else clampi(v, 0, MODE_NAMES.size() - 1)
	return MODE_NAMES[idx]


static func replaces_legacy_dh(s = null) -> bool:
	return REPLACE_LEGACY and enabled_for(s)


static func replaces_prestige(s = null) -> bool:
	return REPLACE_LEGACY and enabled_for(s)


static func reduced_particles() -> bool:
	if force_mobile_particles:
		return true
	if XConfig.low_quality():
		return true
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


static func tier_name(tier: int) -> String:
	return TIER_NAMES[clampi(tier, 0, 4)]


static func tier_stamp(tier: int) -> String:
	return TIER_STAMPS[clampi(tier, 0, 4)]


## 物品纯净类别名（严禁拼品质词如「神话坐骑」，避免与档名打架）
static func item_category(item: Dictionary) -> String:
	if item.is_empty():
		return "物品"
	var etype := int(item.get("etypeId", 0))
	match etype:
		16: return "坐骑"
		17: return "神武"
		18: return "灵兽"
		19: return "形态"
		9, 10, 11: return "饰品"
		8: return "法宝"
	var kind := str(item.get("kind", ""))
	if kind == "weapon" or int(item.get("wtypeId", 0)) > 0:
		return "武器"
	if kind == "armor" or int(item.get("atypeId", 0)) > 0:
		return "防具"
	return "道具"


## 玩家可见副标题（零概率数字、零版本代称；第 4 档只写物品类别；带弱者专属时附专属归属）
static func item_subtitle(tier: int, item: Dictionary) -> String:
	var cat := item_category(item)
	var wtag := XTianqiWeakCard.short_tag(item)
	if wtag != "":
		return "%s · %s" % [cat, wtag]
	match tier:
		1: return "珍稀 · " + cat
		2: return "秘宝现世 · " + cat
		3: return "破印现世 · " + cat
		4: return cat
	return cat


static var _mv_code_re := RegEx.create_from_string("(?i)(?:\\\\|\\x1b)[a-z]+\\[[^\\]]*\\]|\\\\[{}.!|><^]|<[^>]*>")
static var _status_mark_re := RegEx.create_from_string("(?:\\[锁定\\]|【锁定】|\\[置顶\\]|【置顶】|\\[已装备\\]|【已装备】|\\[装备中\\]|【装备中】|\\[绑定\\]|【绑定】|\\[已配\\]|【已配】|\\[已封\\]|【已封】)")
static var _lead_star_re := RegEx.create_from_string("^[\\s　]*★+[\\s　]*")
static var _trim_edge_re := RegEx.create_from_string("^[\\s　]+|[\\s　]+$")


static func _strip_display_name(raw: String) -> String:
	var cleaned := _mv_code_re.sub(raw, "", true)
	cleaned = cleaned.replace(XItemMarks.LOCK, "").replace(XItemMarks.TOP, "")
	cleaned = _status_mark_re.sub(cleaned, "", true)
	cleaned = _lead_star_re.sub(cleaned, "", false)
	return _trim_edge_re.sub(cleaned, "", true)


static func item_display_name(item: Dictionary) -> String:
	var raw := str(item.get("name", ""))
	if raw == "":
		raw = str(item.get("baseName", ""))
	if raw == "":
		return "稀有物品"
	var cleaned := _strip_display_name(raw)
	if cleaned == "":
		cleaned = _strip_display_name(str(item.get("baseName", "")))
	return cleaned if cleaned != "" else "稀有物品"


static func _item_key(item: Dictionary) -> String:
	var kind := str(item.get("kind", ""))
	if kind == "weapon" or (kind == "" and int(item.get("wtypeId", 0)) > 0):
		return "weapon:%d" % int(item.get("base", item.get("id", 0)))
	if kind == "armor" or (kind == "" and int(item.get("atypeId", 0)) > 0):
		return "armor:%d" % int(item.get("base", item.get("id", 0)))
	return "item:%d" % int(item.get("id", 0))


static func _is_gear_like(item: Dictionary) -> bool:
	var k := str(item.get("kind", ""))
	return k == "weapon" or k == "armor" or int(item.get("wtypeId", 0)) > 0 or int(item.get("atypeId", 0)) > 0


## 四档统一判定：
## - 道具（非装备）：只按明确名单进档，没在名单里一律 0 档（绝不走品质兜底或 dh 抬档，绝不误触货币／普通材料／药水）。
## - 装备：显式名单优先锁档（可由更高阶异化／破印／至臻上浮）；未入显式表则按异化／破印／至臻／原版 dh／装备品质（传说1／不朽2／神话3）落档。
## - 一键回退（REPLACE_LEGACY=false）：旧至臻与旧 dh 装备直接早退 0 档，确保绝不与原版特效双闪。
static func classify(item: Dictionary, s = null, ctx := {}) -> int:
	if item.is_empty():
		return 0
	if not enabled_for(s):
		return 0
	# 专属祭坛装备交由其独立演出，绝不叠加双闪
	if XTianqiQiyinEquip.is_qiyin(item) and XTianqiQiyinShow.ENABLED:
		return 0
	_ensure_rules()

	var key := _item_key(item)
	var is_tq := s != null and XTianqi.active(s)
	# 启封独立分档：base 换成启封自己那一段，西游表一个字都不看
	var separate := is_tq and TIANQI_SEPARATE_RULES and XTianqiDrop.REDESIGN_V10 and _rules_tianqi.get("v10") is Dictionary
	var base: Dictionary = _rules_tianqi.v10 if separate else _rules_classic
	var classic_tiers: Dictionary = base.get("tiers", {})
	var tq_tiers: Dictionary = _rules_tianqi.get("tiers", {}) if (is_tq and not separate and not _rules_tianqi.is_empty()) else {}

	var explicit_tier := -1
	if classic_tiers.has(key):
		explicit_tier = maxi(explicit_tier, int(classic_tiers[key]))
	if tq_tiers.has(key):
		explicit_tier = maxi(explicit_tier, int(tq_tiers[key]))

	# 1. 道具（非装备）：严格只认明确名单，没在名单里的一律不触发
	if not _is_gear_like(item):
		return clampi(explicit_tier, 0, 4) if explicit_tier > 0 else 0

	# 2. 装备一键回退防双闪：关掉 REPLACE_LEGACY 时，旧至臻／旧 dh 装备让回原版特效独演
	var meta = item.get("meta", {})
	var has_dh: bool = meta is Dictionary and meta.has("dh") and str(meta["dh"]).strip_edges() != ""
	var is_prestige := XTreasureBatch.is_prestige(item)
	if not REPLACE_LEGACY and (is_prestige or has_dh):
		return 0

	# 3. 装备特殊稀有度：天启异化（alien.tq.level）／漩涡异化（alien.rift）／原版异化（alien.origin）／破印兵器（breaker.stage）／至臻
	var special_tier := 0
	var al = item.get("alien", null)
	if al is Dictionary and not al.is_empty():
		var tq_al = al.get("tq", null)
		var rift_lvl := str(al.get("rift", "")).strip_edges()
		if is_tq and tq_al is Dictionary and str(tq_al.get("level", "")).strip_edges() != "":
			var tq_lvl := str(tq_al.get("level", "")).strip_edges()
			var amap: Dictionary = _rules_tianqi.get("alien_tiers", {})
			special_tier = maxi(special_tier, int(amap.get(tq_lvl, 1)))
		elif rift_lvl != "":
			var rmap: Dictionary = base.get("rift_alien_tiers", {})
			special_tier = maxi(special_tier, int(rmap.get(rift_lvl, 1)))
		else:
			var orig := str(al.get("origin", "mob")).strip_edges()
			var cmap: Dictionary = base.get("classic_alien_tiers", {})
			special_tier = maxi(special_tier, int(cmap.get(orig, 1)))

	var brk = item.get("breaker", null)
	if is_tq and brk is Dictionary and str(brk.get("stage", "")).strip_edges() != "":
		var stg := str(brk.get("stage", "")).strip_edges()
		var bmap: Dictionary = _rules_tianqi.get("breaker_tiers", {})
		special_tier = maxi(special_tier, int(bmap.get(stg, 1)))

	if is_tq and XTianqiWeakCard.shown(XTianqiWeakAffix.item_key(item), s):
		special_tier = maxi(special_tier, 2)  # T958：带弱者专属的武器至少第 2 档掉落提示

	if REPLACE_LEGACY and is_prestige:
		special_tier = maxi(special_tier, int(base.get("prestige_tier", 3)))

	# 4. 显式名单里已标明的装备以表为准（允许更高档异化／破印／至臻上浮，绝不被品质兜底误抬）
	if explicit_tier >= 0:
		return clampi(maxi(explicit_tier, special_tier), 0, 4)

	var tier := special_tier

	# 5. 原版 <dh:N> 装备替换（仅装备且 REPLACE_LEGACY 开启）
	if REPLACE_LEGACY and has_dh:
		var dh_str := str(meta["dh"]).strip_edges()
		var dh_map: Dictionary = base.get("dh_tiers", {})
		if dh_map.has(dh_str):
			tier = maxi(tier, int(dh_map[dh_str]))
		elif dh_str.is_valid_int() and int(dh_str) > 0:
			tier = maxi(tier, 1)

	# 6. 装备品质兜底（仅对装备生效：神话3／不朽2／传说1）
	if REPLACE_LEGACY or tier > 0 or bool(ctx.get("craft", false)):
		var grade := XQuality.show_grade(item) if XQuality.has_quality(item) else -1
		if grade >= 6:
			tier = maxi(tier, 3)
		elif grade == 5:
			tier = maxi(tier, int(base.get("immortal_tier", 2)))  # 启封：普通不朽招牌归第 1 档
		elif grade == 4:
			tier = maxi(tier, 1)

	return clampi(tier, 0, 4)


# =========================================================================
# 二、六处统一接入 API（战斗／批量／地图／合成／商店抑制）
# =========================================================================

static func suppress_push() -> void:
	_suppress_depth += 1


static func suppress_pop() -> void:
	_suppress_depth = maxi(0, _suppress_depth - 1)


static func is_suppressed() -> bool:
	return _suppress_depth > 0


static func _is_fast_forward(s = null) -> bool:
	if test_fast_forward:
		return true
	if s != null and XHangUp.fast_fighting(s):
		return true
	if Input.is_action_pressed("ui_page_down") or Input.is_key_pressed(KEY_PAGEDOWN):
		return true
	return false


static func _is_non_manual(s = null, is_hangup := false, is_auto := false) -> bool:
	return is_hangup or is_auto or (s != null and XHangUp.is_active(s)) or _is_fast_forward(s)


static func begin_batch(tag := "batch") -> void:
	_batch_depth += 1
	if _batch_depth == 1:
		_batch_tag = tag
		_batch_items.clear()


## 页面中途释放兜底清理未配对的批量态，防止后续直得被静默攒住（P3-3）
static func abort_batch(tag := "") -> void:
	if _batch_depth <= 0:
		return
	if tag != "" and _batch_tag != tag:
		return
	_batch_depth = 0
	_batch_tag = ""
	_batch_items.clear()


static func end_batch(s = null) -> void:
	if _batch_depth <= 0:
		return
	_batch_depth -= 1
	if _batch_depth > 0:
		return
	var items := _batch_items.duplicate()
	var tag := _batch_tag
	_batch_items.clear()
	_batch_tag = ""
	if items.is_empty():
		return
	var state = s if s != null else XState.current
	var is_hangup := state != null and XHangUp.is_active(state)
	var non_manual := _is_non_manual(state, is_hangup, false)
	# 批量开完后合并全部出货：只展示最好的那一件，最多停一次（快进／挂机走顶部小条）
	_play_merged(state, items, tag, is_hangup, null, non_manual)


static func battle_begin() -> void:
	_in_battle = true
	_battle_items.clear()
	_battle_collapse_snaps.clear()


static func battle_end_cleanup() -> void:
	_in_battle = false
	_battle_items.clear()
	_battle_collapse_snaps.clear()
	_restore_bgm_immediate()


## 入口 1：战斗内敌人倒下即得（不绑定 MOG_TrPopUpBattle_Key，关闭旧开关照常生效）
static func on_battle_collapse_drops(s, drops: Array, is_auto := false) -> void:
	if not enabled_for(s) or drops.is_empty():
		return
	var hangup := s != null and XHangUp.is_active(s)
	var non_manual := _is_non_manual(s, hangup, is_auto)
	var t1_best: Dictionary = {}
	for d in drops:
		if not (d is Dictionary):
			continue
		var rec := _resolve_drop_record(d)
		if rec.is_empty():
			continue
		var tier := classify(rec, s, {"source": "battle_collapse"})
		if tier <= 0:
			continue
		if tier == 1:
			if t1_best.is_empty():
				t1_best = rec
		else:
			# 倒下快照另存，不混入真实入包实例列表，结算时优先以真实入包实例为准（防同一把装备算两件）
			_battle_collapse_snaps.append({"item": rec, "tier": tier})
	if not t1_best.is_empty() and not non_manual:
		var m := effective_mode(s)
		if m < 3:
			_play_merged(s, [{"item": t1_best, "tier": 1}], "battle_collapse", false, null, false)


## 入口 2：战斗胜利总发奖（收口 r.drops + 所有 grant() 附加掉落 + XXmasRewards + 异化 + 破印兵器）
static func on_battle_victory(host: Node, logic, r: Dictionary, is_hangup: bool) -> void:
	var s = logic.state if logic != null else XState.current
	var raw_battle_items: Array = _battle_items.duplicate()
	var collapse_snaps: Array = _battle_collapse_snaps.duplicate()
	_battle_items.clear()
	_battle_collapse_snaps.clear()
	_in_battle = false
	if not enabled_for(s):
		return

	# P2-4 精确去重：装备以真实入包实例（带 instanceId）为准，同一件只算一次，真掉两把不同 instanceId 算两件；
	# 只有未进入真实入包记录的（如纯逻辑构造的 r.drops）才用快照兜底。
	var gear_instances: Array = []
	var seen_iids := {}
	var inst_gear_keys := {}
	var item_entries: Array = []
	var seen_item_keys := {}

	# 1) 真实入包钩子（含 drop_lock 提前倒下入包的装备、gain_item 入包的道具）
	for e in raw_battle_items:
		var it: Dictionary = e.item
		var t := int(e.tier)
		if _is_gear_like(it):
			var iid := str(it.get("instanceId", ""))
			if iid != "":
				if seen_iids.has(iid):
					var idx := int(seen_iids[iid])
					if t > int(gear_instances[idx].tier):
						gear_instances[idx].tier = t
				else:
					seen_iids[iid] = gear_instances.size()
					gear_instances.append({"item": it, "tier": t})
					inst_gear_keys[_item_key(it)] = true
		else:
			var ik := _item_key(it)
			if not seen_item_keys.has(ik):
				seen_item_keys[ik] = item_entries.size()
				item_entries.append({"item": it, "tier": t})
			elif t > int(item_entries[int(seen_item_keys[ik])].tier):
				item_entries[int(seen_item_keys[ik])].tier = t

	# 2) logic.rare_fx_drops（grant 阶段实际入包的全部常规／圣诞／异化／破印装备实例）
	if logic != null and logic.get("rare_fx_drops") is Array:
		for raw in logic.rare_fx_drops:
			if not (raw is Dictionary) or raw.is_empty():
				continue
			var tier := classify(raw, s, {"source": "battle_victory"})
			if tier <= 0:
				continue
			var iid := str(raw.get("instanceId", ""))
			if iid != "":
				if seen_iids.has(iid):
					var idx := int(seen_iids[iid])
					if tier > int(gear_instances[idx].tier):
						gear_instances[idx].tier = tier
				else:
					seen_iids[iid] = gear_instances.size()
					gear_instances.append({"item": raw, "tier": tier})
					inst_gear_keys[_item_key(raw)] = true
			else:
				gear_instances.append({"item": raw, "tier": tier})
				inst_gear_keys[_item_key(raw)] = true
		logic.rare_fx_drops.clear()

	# 3) r.drops 兜底（道具若未走 on_state_item_gain 则补充；装备仅在没有任何真实入包实例记录时才用快照）
	var fallback_gear_snaps: Array = []
	var r_drop_gear_keys := {}
	for d in r.get("drops", []):
		if not (d is Dictionary):
			continue
		var rec := _resolve_drop_record(d)
		if rec.is_empty():
			continue
		var tier := classify(rec, s, {"source": "battle_victory"})
		if tier <= 0:
			continue
		var rk := _item_key(rec)
		if _is_gear_like(rec):
			r_drop_gear_keys[rk] = true
			if not inst_gear_keys.has(rk):
				fallback_gear_snaps.append({"item": rec, "tier": tier})
		else:
			if not seen_item_keys.has(rk):
				seen_item_keys[rk] = item_entries.size()
				item_entries.append({"item": rec, "tier": tier})
			elif tier > int(item_entries[int(seen_item_keys[rk])].tier):
				item_entries[int(seen_item_keys[rk])].tier = tier

	# 4) 倒下快照兜底（仅当既无真实入包实例、又未出现在 r.drops 里时才补）
	for e in collapse_snaps:
		var rec: Dictionary = e.item
		var tier := int(e.tier)
		var ck := _item_key(rec)
		if _is_gear_like(rec):
			if not inst_gear_keys.has(ck) and not r_drop_gear_keys.has(ck):
				fallback_gear_snaps.append({"item": rec, "tier": tier})
		else:
			if not seen_item_keys.has(ck):
				seen_item_keys[ck] = item_entries.size()
				item_entries.append({"item": rec, "tier": tier})

	var collected: Array = []
	collected.append_array(gear_instances)
	collected.append_array(item_entries)
	collected.append_array(fallback_gear_snaps)
	if collected.is_empty():
		return

	# P2-1：挂机、自动战斗、快进全部绝不停顿、绝不阻塞，改走顶部小条
	var is_auto := (logic != null and bool(logic.auto)) or XBattleScene.force_auto
	var non_manual := _is_non_manual(s, is_hangup, is_auto)
	if non_manual:
		var src := "battle_hangup" if is_hangup else ("battle_auto" if is_auto else "battle_fast")
		_play_merged(s, collected, src, is_hangup, host, true)
		return
	var node := _play_merged(s, collected, "battle_victory", false, host, false)
	if node != null and node._active and not _is_headless_skip():
		await node.presentation_finished


## 入口 3/4：状态层物品与装备入包钩子（地图宝箱、事件、藏宝图/赌场批量、至臻退场分流）
static func on_state_item_gain(s, item_id: int, amount: int) -> void:
	if amount <= 0 or s != XState.current or is_suppressed() or not enabled_for(s):
		return
	var rec := XDB.rec("Items", item_id)
	if rec.is_empty():
		return
	var tier := classify(rec, s, {"source": "gain_item"})
	if tier <= 0:
		return
	if _in_battle:
		_append_unique_entry(_battle_items, rec, tier)
		return
	if _batch_depth > 0:
		_append_unique_entry(_batch_items, rec, tier)
		return
	# 地图/事件直得：仅 2～4 档自动弹窗，避免高频普通道具打扰
	if tier >= 2:
		_queue_direct(s, rec, tier, "gain_item")


static func on_state_gear_gain(s, inst: Dictionary) -> void:
	if inst.is_empty() or s != XState.current or is_suppressed() or not enabled_for(s):
		return
	var tier := classify(inst, s, {"source": "gain_gear"})
	if tier <= 0:
		return
	if _in_battle:
		_append_unique_entry(_battle_items, inst, tier)
		return
	if _batch_depth > 0:
		_append_unique_entry(_batch_items, inst, tier)
		return
	if tier >= 2:
		_queue_direct(s, inst, tier, "gain_gear")


## 至臻退场转交口（XTreasureBatch.note_gain 保留 serial 计数后调用）
static func note_prestige_gain(s, inst: Dictionary, kind: String, base_id: int, name_s: String, icon_i: int) -> void:
	if s != XState.current or is_suppressed() or not enabled_for(s):
		return
	var item := inst if not inst.is_empty() else {"kind": kind, "base": base_id, "id": base_id, "name": name_s, "iconIndex": icon_i}
	if XTianqiQiyinEquip.is_qiyin(item):
		return
	var tier := maxi(3, classify(item, s, {"source": "prestige"}))
	if _in_battle:
		_append_unique_entry(_battle_items, item, tier)
		return
	if _batch_depth > 0:
		_append_unique_entry(_batch_items, item, tier)
		return
	_queue_direct(s, item, tier, "prestige")


## 入口 5：里程碑合成／打造／显式发射（如合成圣冬雪夜灵影）
static func emit_drop(s, item: Dictionary, ctx := {}) -> void:
	if item.is_empty() or not enabled_for(s):
		return
	var tier := classify(item, s, ctx)
	if tier <= 0:
		return
	if XMainThread.defer(XDropFx.emit_drop.bind(s, item, ctx)):
		return
	var hangup := s != null and XHangUp.is_active(s)
	var non_manual := _is_non_manual(s, hangup, false)
	_play_merged(s, [{"item": item, "tier": tier}], str(ctx.get("source", "direct")), hangup, null, non_manual)


static func _queue_direct(s, item: Dictionary, tier: int, source: String) -> void:
	if XMainThread.defer(XDropFx._queue_direct.bind(s, item, tier, source)):
		return
	_append_unique_entry(_direct_items, item, tier)
	var node := ensure()
	if node == null:
		# 无场景树（纯逻辑单元测试）：立即落盘记录
		var items := _direct_items.duplicate()
		_direct_items.clear()
		var hangup := s != null and XHangUp.is_active(s)
		_play_merged(s, items, source, hangup, null, _is_non_manual(s, hangup, false))
		return
	_direct_timer = MERGE_WINDOW_SEC
	node.set_process(true)


static func _resolve_drop_record(d: Dictionary) -> Dictionary:
	if d.has("name") and (d.has("iconIndex") or d.has("id")):
		return d
	var k := int(d.get("kind", 0))
	var id := int(d.get("id", 0))
	if id <= 0:
		return {}
	match k:
		1: return XDB.rec("Items", id)
		2:
			var w := XDB.rec("Weapons", id)
			if not w.is_empty():
				var out := w.duplicate()
				out["kind"] = "weapon"
				out["base"] = id
				return out
		3:
			var a := XDB.rec("Armors", id)
			if not a.is_empty():
				var out := a.duplicate()
				out["kind"] = "armor"
				out["base"] = id
				return out
	return {}


static func _append_unique_entry(list: Array, item: Dictionary, tier: int) -> void:
	var iid := str(item.get("instanceId", ""))
	if iid != "":
		for e in list:
			if str((e.item as Dictionary).get("instanceId", "")) == iid:
				if tier > int(e.tier):
					e.tier = tier
				return
	else:
		var k := _item_key(item)
		for e in list:
			if str((e.item as Dictionary).get("instanceId", "")) == "" and _item_key(e.item) == k:
				if tier > int(e.tier):
					e.tier = tier
				return
	list.append({"item": item, "tier": tier})


static func _is_headless_skip() -> bool:
	return not test_hold_enabled and DisplayServer.get_name() == "headless"


# =========================================================================
# 三、核心合并调度、挂机战报与单例管理
# =========================================================================

static func ensure(host: Node = null) -> XDropFx:
	if XMainThread.defer(XDropFx.ensure.bind(host)):
		return null
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var node := tree.root.get_node_or_null("XDropFx") as XDropFx
	if node != null:
		_pending_mount = null
		return node
	if _pending_mount != null and is_instance_valid(_pending_mount):
		if not _pending_mount.is_inside_tree() and tree.root.is_node_ready():
			tree.root.add_child(_pending_mount)
			_pending_mount = null
		return tree.root.get_node_or_null("XDropFx") as XDropFx if _pending_mount == null else _pending_mount
	node = XDropFx.new()
	node.name = "XDropFx"
	if tree.root.is_node_ready():
		tree.root.add_child(node)
	else:
		# _ready 建树期延迟挂载，避免 Parent node is busy setting up children 报错与孤儿节点
		_pending_mount = node
		tree.root.add_child.call_deferred(node)
	return node


static func _play_merged(s, entries: Array, source: String, is_hangup: bool, host: Node = null, force_ticker := false) -> XDropFx:
	if entries.is_empty():
		return null
	var mode := effective_mode(s)
	if mode >= 3:
		return null

	# 按档位从高到低排序，取最高档为主演出，其余并入紧凑附列（绝不连闪堆屏）
	var sorted := entries.duplicate()
	sorted.sort_custom(func(a, b): return int(a.tier) > int(b.tier))
	var best_tier := int(sorted[0].tier)
	var primary: Dictionary = sorted[0].item
	var extras: Array = []
	for i in range(1, sorted.size()):
		extras.append(sorted[i].item)

	# 挂机／自动战斗／快进：1 档静默跳过；2～4 档只出顶部小条，绝不暂停、绝不等按键
	var non_manual := is_hangup or force_ticker
	var ticker_only := non_manual or mode == 2
	if non_manual and best_tier <= 1:
		return null
	if is_hangup:
		_record_hangup_report(best_tier, primary, extras.size())

	var rec := {
		"tier": best_tier,
		"tier_name": tier_name(best_tier),
		"name": item_display_name(primary),
		"category": item_category(primary),
		"subtitle": item_subtitle(best_tier, primary),
		"count": sorted.size(),
		"mode": mode,
		"hangup": is_hangup,
		"non_manual": non_manual,
		"ticker_only": ticker_only,
		"held": (best_tier == 4 and not ticker_only),
		"source": source,
		"mobile_half": reduced_particles(),
	}
	history.append(rec)
	if history.size() > 128:
		history.pop_front()

	var node := ensure(host)
	if node == null:
		return null
	if ticker_only:
		# 新皮肤且非强制自绘条时，2～3 档可同步进提示道；4 档或旧界面走专属像素顶部小条
		if XSkinNoticeLane.on() and not non_manual and best_tier < 4:
			XSkinNoticeLane.push({
				"kind": "drop_fx",
				"title": "%s · %s" % [tier_name(best_tier), item_display_name(primary)],
				"sub": item_subtitle(best_tier, primary) + ("（共 %d 件）" % sorted.size() if sorted.size() > 1 else ""),
				"icon": int(primary.get("iconIndex", 0)),
				"sub_color": XUiSkin.GOLD_LIGHT,
			})
			node._play_ticker_audio(best_tier)
		else:
			node._enqueue_ticker(best_tier, primary, extras.size())
		return node

	node._start_presentation(best_tier, primary, extras, mode, source)
	return node


static func _record_hangup_report(tier: int, item: Dictionary, extra_count: int) -> void:
	hangup_report.append({
		"tier": tier,
		"tier_name": tier_name(tier),
		"name": item_display_name(item),
		"category": item_category(item),
		"extra_count": extra_count,
		"ticks_ms": Time.get_ticks_msec(),
	})
	if hangup_report.size() > 64:
		hangup_report.pop_front()


static func _can_flash_now(mode: int) -> bool:
	if mode >= 1:
		return false
	var now := Time.get_ticks_msec()
	if now - _last_flash_ms < FLASH_COOLDOWN_MS:
		return false
	_last_flash_ms = now
	return true


# =========================================================================
# 四、音效与 BGM 压低／恢复
# =========================================================================

static func _play_se(se_name: String, vol: int, pitch: int) -> void:
	if se_name == "":
		return
	audio_log.append({"se": se_name, "volume": vol, "pitch": pitch})
	if audio_log.size() > 128:
		audio_log.pop_front()
	XSound.play(se_name, vol, pitch)


static func _bgm_config_db() -> float:
	XConfig.ensure_loaded()
	var percent := clampi(XConfig.volume("bgmVolume"), 0, 100)
	return linear_to_db(maxi(percent, 1) / 100.0)


static func _duck_bgm() -> void:
	XAudio.ensure_buses()
	var idx := AudioServer.get_bus_index(XAudio.bus("BGM"))
	if idx < 0:
		return
	_bgm_duck_active = true
	_bgm_restoring = false
	_bgm_restore_elapsed = 0.0
	_bgm_last_usec = 0
	# P2-3：永远按当前音量设置算目标基准，绝不把半路回升中的小音量当原音量
	AudioServer.set_bus_volume_db(idx, _bgm_config_db() - 12.0)


static func _restore_bgm_immediate() -> void:
	if not _bgm_duck_active and not _bgm_restoring:
		return
	_bgm_duck_active = false
	_bgm_restoring = false
	_bgm_restore_elapsed = 0.0
	_bgm_last_usec = 0
	var idx := AudioServer.get_bus_index(XAudio.bus("BGM"))
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, _bgm_config_db())


func _restore_bgm_smooth() -> void:
	if not _bgm_duck_active and not _bgm_restoring:
		return
	_bgm_duck_active = false
	var idx := AudioServer.get_bus_index(XAudio.bus("BGM"))
	if idx < 0:
		_bgm_restoring = false
		return
	var to_db := _bgm_config_db()
	if not is_inside_tree():
		_bgm_restoring = false
		AudioServer.set_bus_volume_db(idx, to_db)
		return
	_bgm_restore_from_db = AudioServer.get_bus_volume_db(idx)
	_bgm_restore_elapsed = 0.0
	_bgm_last_usec = Time.get_ticks_usec()
	_bgm_restoring = true
	_last_usec = _bgm_last_usec
	set_process(true)


func _play_ticker_audio(tier: int) -> void:
	if tier >= 4:
		_play_se("Bell2", 72, 118)
		_play_se("Starlight", 55, 110)
	elif tier >= 2:
		_play_se("PICKUP01", 55, 110)


func _step_audio_cues() -> void:
	var cues: Array = []
	match _tier:
		1:
			cues = [[0.02, "PICKUP04", 70, 112], [0.06, "Coin", 38, 125]]
		2:
			cues = [
				[0.18, "Wind7", 45, 118],
				[0.30, "Earth3", 80, 92],
				[0.30, "Blow3", 55, 85],
				[0.38, "Starlight", 82, 105],
				[0.58, "Switch2", 65, 88],
			]
		3:
			cues = [
				[0.06, "Absorb2", 62, 105],
				[0.50, "Earth4", 85, 88],
				[0.50, "Break", 75, 105],
				[0.52, "Flash2", 58, 110],
				[0.62, "Saint3", 88, 102],
				[0.66, "Bell2", 62, 115],
				[0.86, "Equip1", 65, 90],
			]
		4:
			cues = [
				[0.00, "Silence", 28, 95],
				[0.54, "Wind8", 68, 122],
				[0.58, "Magic4", 50, 118],
				[1.02, "Explosion2", 72, 90],
				[1.02, "Ice4", 82, 112],
				[1.04, "Flash2", 65, 105],
				[1.18, "Saint5", 92, 100],
				[1.22, "Starlight", 76, 96],
				[1.28, "Bell2", 58, 122],
			]
	for i in range(cues.size()):
		if _cues_fired.has(i):
			continue
		if _t >= float(cues[i][0]):
			_cues_fired[i] = true
			_play_se(str(cues[i][1]), int(cues[i][2]), int(cues[i][3]))


# =========================================================================
# 五、生命周期、实时驱动、顿挫与按键交互
# =========================================================================

func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	stage = FxCanvas.new()
	stage.fx = self
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	visible = false
	set_process(false)
	set_process_input(false)


func _enter_tree() -> void:
	if _pending_mount == self:
		_pending_mount = null


func _exit_tree() -> void:
	if _pending_mount == self:
		_pending_mount = null
	_restore_bgm_immediate()


func _start_presentation(tier: int, item: Dictionary, extras: Array, mode: int, source: String) -> void:
	# P2-2：第 4 档停住／播放期间绝不能被新来的低档或新演出顶掉！
	if _active and _tier == 4:
		if tier >= 4:
			_pending_t4_queue.append({"tier": 4, "item": item, "extras": extras, "mode": mode, "source": source})
		else:
			_append_unique_entry(_pending_low_entries, item, tier)
			for ex in extras:
				if ex is Dictionary and not ex.is_empty():
					_append_unique_entry(_pending_low_entries, ex, mini(tier, 2))
		return
	# 正在播较低档（1～3 档）时，若新来的更低，也排到低档小条不打断高档
	if _active and tier < _tier:
		_append_unique_entry(_pending_low_entries, item, tier)
		for ex in extras:
			if ex is Dictionary and not ex.is_empty():
				_append_unique_entry(_pending_low_entries, ex, mini(tier, 2))
		return
	# 同档或更高档顶入（且当前不是 4 档）：先收掉旧的非 4 档演出
	if _active:
		_finish_presentation(true)
	_active = true
	_debug_frozen = false
	_dismiss_swallow_until_ms = 0
	_clear_t23_pair_swallow()
	_tier = tier
	_mode = mode
	_is_hangup = false
	_item = item
	_extras = extras
	_source = source
	_t = 0.0
	_dismissed = false
	_waiting_input = false
	_cues_fired.clear()
	_last_usec = Time.get_ticks_usec()
	_hit_stop_id += 1
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		_last_scene_id = tree.current_scene.get_instance_id()

	match tier:
		1:
			_dur = 1.15
			_can_skip_at = 0.20
		2:
			_dur = 2.10
			_can_skip_at = 0.25
		3:
			_dur = 2.65
			_can_skip_at = 0.40
		4:
			_dur = 99999.0  # 停住等玩家按键／点击（D451）
			_can_skip_at = 0.65
			_duck_bgm()

	stage.prepare_item(item, extras, _can_flash_now(mode))
	visible = true
	stage.mouse_filter = Control.MOUSE_FILTER_STOP if tier == 4 else Control.MOUSE_FILTER_IGNORE
	# R3（P2-R2-1）：第 2、3 档只在手动战斗胜利结算（battle_victory）才拦输入支持跳过；
	# 地图、菜单、仓库、开箱、合成等其它来源一律不拦任何输入，让它自己播完；第 4 档行为不变。
	var needs_input := (tier == 4) or ((tier == 2 or tier == 3) and source == "battle_victory")
	if needs_input:
		var parent := get_parent()
		if parent != null and parent.is_node_ready() and get_index() != parent.get_child_count() - 1:
			parent.move_child(self, -1)
	set_process(true)
	set_process_input(needs_input)
	_step_audio_cues()
	stage.queue_redraw()


func _enqueue_ticker(tier: int, item: Dictionary, extras_count: int) -> void:
	# 同屏防堆叠：队列最多留 2 条，超出合并进末条计数
	if _ticker_queue.size() >= 2:
		var last: Dictionary = _ticker_queue[_ticker_queue.size() - 1]
		if tier > int(last.tier):
			last.tier = tier
			last.item = item
		last.extras = int(last.extras) + 1 + extras_count
	else:
		_ticker_queue.append({"tier": tier, "item": item, "extras": extras_count})
	if not _ticker_active:
		_pop_next_ticker()
	visible = true
	set_process(true)


func _pop_next_ticker() -> void:
	if _ticker_queue.is_empty():
		_ticker_active = false
		return
	var row: Dictionary = _ticker_queue.pop_front()
	_ticker_active = true
	_ticker_tier = int(row.tier)
	_ticker_item = row.item
	_ticker_extras_count = int(row.extras)
	_ticker_t = 0.0
	_ticker_dur = 4.0 if _ticker_tier >= 4 else 1.45
	_last_usec = Time.get_ticks_usec()
	stage.prepare_ticker_icon(_ticker_item)
	_play_ticker_audio(_ticker_tier)


func _can_t23_skip_source() -> bool:
	return (_tier == 2 or _tier == 3) and _source == "battle_victory"


func _has_t23_pair_swallow() -> bool:
	return _swallow_t23_touch_index >= 0 or _swallow_t23_emu_mouse


func _clear_t23_pair_swallow() -> void:
	_swallow_t23_touch_index = -1
	_swallow_t23_emu_mouse = false
	_swallow_t23_frame = -1


func _is_skip_input_t23(event: InputEvent) -> bool:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return false
		# R3：ESC 永远归下层，即使 InputMap 把 ESC 绑在 ui_cancel 上也绝不拦截
		if ke.keycode == KEY_ESCAPE or ke.physical_keycode == KEY_ESCAPE:
			return false
		# 编辑框有输入焦点时，不把普通打字键（如 X／K／Z／J／空格）当跳过键吃掉
		if ke.unicode != 0 and ke.keycode != KEY_ENTER and ke.keycode != KEY_KP_ENTER:
			var vp := get_viewport()
			var focus := vp.gui_get_focus_owner() if vp != null else null
			if (focus is LineEdit and (focus as LineEdit).editable) or (focus is TextEdit and (focus as TextEdit).editable):
				return false
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_page_down"):
			return true
		return ke.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z, KEY_J, KEY_X, KEY_K, KEY_INSERT, KEY_KP_0, KEY_PAGEDOWN]
	if event is InputEventAction:
		var act := event as InputEventAction
		if not act.pressed:
			return false
		return act.action == "ui_accept" or act.action == "ui_cancel" or act.action == "ui_page_down"
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT)
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return false
		return event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_page_down") or jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER]
	return false


func _input(event: InputEvent) -> void:
	if _debug_frozen:
		return
	if not _active:
		# R3（P2-R2-2）：第 2/3 档跳过若由触屏模拟鼠标触发，把同一次按压的配对事件吃干净，不能漏给下层虚拟按键；不开 180ms 窗口
		if _has_t23_pair_swallow():
			var cur_frame := Engine.get_process_frames()
			if cur_frame > _swallow_t23_frame:
				_clear_t23_pair_swallow()
				if _dismiss_swallow_until_ms == 0:
					set_process_input(false)
			elif _swallow_t23_touch_index >= 0 and event is InputEventScreenTouch:
				var st := event as InputEventScreenTouch
				if st.pressed and st.index == _swallow_t23_touch_index:
					XKeyMap.handled(self)
					_clear_t23_pair_swallow()
					if _dismiss_swallow_until_ms == 0:
						set_process_input(false)
						if not _ticker_active and _direct_items.is_empty():
							visible = false
							if not _bgm_restoring:
								set_process(false)
					return
			elif _swallow_t23_emu_mouse and event is InputEventMouseButton:
				var mb := event as InputEventMouseButton
				if mb.pressed and mb.device == InputEvent.DEVICE_ID_EMULATION and mb.button_index == MOUSE_BUTTON_LEFT:
					XKeyMap.handled(self)
					_clear_t23_pair_swallow()
					if _dismiss_swallow_until_ms == 0:
						set_process_input(false)
						if not _ticker_active and _direct_items.is_empty():
							visible = false
							if not _bgm_restoring:
								set_process(false)
					return
			elif (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).device != InputEvent.DEVICE_ID_EMULATION) \
				or (event is InputEventKey and (event as InputEventKey).pressed):
				_clear_t23_pair_swallow()
				if _dismiss_swallow_until_ms == 0:
					set_process_input(false)
		# P3-1：点掉第 4 档后短时吞掉同一次点按的释放与模拟鼠标事件，避免漏给下层 _unhandled_input（仅第 4 档生效）
		if _dismiss_swallow_until_ms > 0 and Time.get_ticks_msec() <= _dismiss_swallow_until_ms:
			if event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton:
				XKeyMap.handled(self)
		return
	if _tier == 4:
		var is_pointer_or_btn := (event is InputEventKey) or (event is InputEventMouseButton) or (event is InputEventScreenTouch) or (event is InputEventJoypadButton)
		if not is_pointer_or_btn:
			return
		# 第 4 档停住期间：无论按下还是抬起都整次吃掉，不漏出到下层界面（走 XKeyMap.handled 防空视口）
		XKeyMap.handled(self)
		var pressed := false
		if event is InputEventKey and event.pressed and not event.echo:
			pressed = true
		elif event is InputEventMouseButton and event.pressed:
			pressed = true
		elif event is InputEventScreenTouch and event.pressed:
			pressed = true
		elif event is InputEventJoypadButton and event.pressed:
			pressed = true
		if not pressed:
			return
		var fast_key: bool = (event is InputEventKey and (event as InputEventKey).keycode == KEY_PAGEDOWN) or event.is_action_pressed("ui_page_down")
		if _t >= _can_skip_at or fast_key:
			confirm_dismiss()
		return
	if _can_t23_skip_source():
		# R3（P2-R2-1／P2-R2-2）：第 2、3 档只在手动战斗胜利结算且到可跳时刻后跳过；
		# ESC 永远归下层；触屏模拟鼠标产生的那一对按下事件都吃干净，不开 180ms 尾事件吞吐。
		if _t < _can_skip_at:
			return
		if not _is_skip_input_t23(event):
			return
		XKeyMap.handled(self)
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.device == InputEvent.DEVICE_ID_EMULATION and mb.button_index == MOUSE_BUTTON_LEFT:
				_swallow_t23_touch_index = 0
				_swallow_t23_frame = Engine.get_process_frames()
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.index == 0 and bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true)):
				_swallow_t23_emu_mouse = true
				_swallow_t23_frame = Engine.get_process_frames()
		confirm_dismiss()


func confirm_dismiss() -> void:
	if not _active:
		return
	if _tier == 4:
		_dismiss_swallow_until_ms = Time.get_ticks_msec() + 180
	_dismissed = true
	_finish_presentation()


func _finish_presentation(suppress_queue := false) -> void:
	if not _active:
		return
	var was_t4 := (_tier == 4)
	_active = false
	_waiting_input = false
	_restore_bgm_smooth()
	presentation_finished.emit()
	if not suppress_queue:
		# 先顺播排队中的第 4 档（如有）
		if not _pending_t4_queue.is_empty():
			var nxt: Dictionary = _pending_t4_queue.pop_front()
			_start_presentation(4, nxt.item, nxt.extras, int(nxt.mode), str(nxt.source))
			return
		# 再将停住期间积压的低档合并转为一条顶部小条（绝不连闪堆屏）
		if not _pending_low_entries.is_empty():
			var lows := _pending_low_entries.duplicate()
			_pending_low_entries.clear()
			lows.sort_custom(func(a, b): return int(a.tier) > int(b.tier))
			_enqueue_ticker(int(lows[0].tier), lows[0].item, maxi(0, lows.size() - 1))
	var swallowing_t4 := was_t4 and _dismiss_swallow_until_ms > Time.get_ticks_msec()
	var swallowing_t23_pair := (not was_t4) and _has_t23_pair_swallow()
	if swallowing_t4:
		stage.mouse_filter = Control.MOUSE_FILTER_STOP
		set_process_input(true)
		set_process(true)
		stage.queue_redraw()
	elif swallowing_t23_pair:
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process_input(true)
		set_process(true)
		stage.queue_redraw()
	else:
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process_input(false)
		if not _ticker_active and _direct_items.is_empty():
			visible = false
			if not _bgm_restoring:
				set_process(false)
		else:
			stage.queue_redraw()


func _process(_delta: float) -> void:
	if _debug_frozen:
		return
	# P2-3：检测切场景时兜底立刻恢复 BGM，并清掉上一个场景残留的演出避免带进新场景／标题页
	var tree := get_tree()
	if tree != null:
		var cur_sid := tree.current_scene.get_instance_id() if tree.current_scene != null else 0
		if _last_scene_id != 0 and cur_sid != _last_scene_id:
			_last_scene_id = cur_sid
			if _bgm_duck_active or _bgm_restoring:
				_restore_bgm_immediate()
			if _active:
				_pending_t4_queue.clear()
				_pending_low_entries.clear()
				_clear_t23_pair_swallow()
				_finish_presentation(true)
		elif _last_scene_id == 0 and cur_sid != 0:
			_last_scene_id = cur_sid

	# R3：第 2/3 档触屏模拟鼠标配对事件跨帧兜底清理，绝不残留拦截
	if _has_t23_pair_swallow() and not _active and Engine.get_process_frames() > _swallow_t23_frame:
		_clear_t23_pair_swallow()
		if _dismiss_swallow_until_ms == 0:
			set_process_input(false)

	# P3-1：吞触摸窗口到期后还原输入透传
	if _dismiss_swallow_until_ms > 0 and not _active and Time.get_ticks_msec() > _dismiss_swallow_until_ms:
		_dismiss_swallow_until_ms = 0
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process_input(false)

	var now := Time.get_ticks_usec()
	var real_dt := clampf(float(now - _last_usec) / 1000000.0, 0.0, 0.08) if _last_usec > 0 else 0.016
	_last_usec = now

	# 地图/事件直得微合并窗口
	if not _direct_items.is_empty():
		_direct_timer -= real_dt
		if _direct_timer <= 0.0:
			var items := _direct_items.duplicate()
			_direct_items.clear()
			var s := XState.current
			var hangup := s != null and XHangUp.is_active(s)
			_play_merged(s, items, "direct", hangup, null, _is_non_manual(s, hangup, false))

	if _active:
		_t += real_dt
		_step_audio_cues()
		if _tier == 4 and _is_fast_forward(XState.current):
			confirm_dismiss()
		elif _can_t23_skip_source() and _t >= _can_skip_at and _is_fast_forward(XState.current):
			confirm_dismiss()
		elif _tier == 4 and _t >= 1.72:
			_waiting_input = true
		if _active and _tier < 4 and _t >= _dur:
			_finish_presentation()

	if _ticker_active:
		_ticker_t += real_dt
		if _ticker_t >= _ticker_dur:
			_pop_next_ticker()

	# P2-3：按未截断真实秒平滑回升 BGM（切后台／掉帧／headless 睡眠均不卡半路，单状态机零残留补间）
	if _bgm_restoring:
		var idx := AudioServer.get_bus_index(XAudio.bus("BGM"))
		var to_db := _bgm_config_db()
		var wall_dt := float(now - _bgm_last_usec) / 1000000.0 if _bgm_last_usec > 0 else 0.0
		_bgm_last_usec = now
		var unscaled_dt := _delta / maxf(Engine.time_scale, 0.001)
		_bgm_restore_elapsed += maxf(maxf(wall_dt, unscaled_dt), 0.0)
		if idx < 0:
			_bgm_restoring = false
		elif _bgm_restore_elapsed >= BGM_RESTORE_SEC:
			_bgm_restoring = false
			AudioServer.set_bus_volume_db(idx, to_db)
		else:
			var u := clampf(_bgm_restore_elapsed / BGM_RESTORE_SEC, 0.0, 1.0)
			AudioServer.set_bus_volume_db(idx, lerpf(_bgm_restore_from_db, to_db, u))

	if _active or _ticker_active:
		stage.queue_redraw()
	elif _direct_items.is_empty() and _dismiss_swallow_until_ms == 0 and not _has_t23_pair_swallow():
		visible = false
		if not _bgm_restoring:
			set_process(false)


## 供截图与专项测试确定性定位到任意时刻与模式
func debug_seek(tier: int, item: Dictionary, t_sec: float, extras := [], is_hangup := false, forced_mode := 0) -> void:
	_debug_frozen = true
	_clear_t23_pair_swallow()
	visible = true
	set_process(false)
	set_process_input(false)
	if is_hangup:
		_active = false
		_ticker_active = true
		_ticker_tier = tier
		_ticker_item = item
		_ticker_extras_count = extras.size()
		_ticker_t = t_sec
		_ticker_dur = 4.0 if tier >= 4 else 1.45
		stage.prepare_ticker_icon(item)
	else:
		_ticker_active = false
		_active = true
		_tier = tier
		_mode = forced_mode
		_item = item
		_extras = extras
		_t = t_sec
		_waiting_input = (tier == 4 and t_sec >= 1.72)
		stage.prepare_item(item, extras, forced_mode == 0)
	stage.queue_redraw()


func debug_clear() -> void:
	_debug_frozen = false
	_active = false
	_ticker_active = false
	_ticker_queue.clear()
	_pending_t4_queue.clear()
	_pending_low_entries.clear()
	_dismiss_swallow_until_ms = 0
	_clear_t23_pair_swallow()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)
	set_process_input(false)
	_restore_bgm_immediate()
	stage.queue_redraw()


# =========================================================================
# 六、像素网格自绘渲染层（完整还原第二轮四档＋挂机条＋自适应 16:9 / 20:9 / 手机竖屏）
# =========================================================================

class FxCanvas extends Control:
	var fx: XDropFx
	var _font: Font
	var _icon_tex: Texture2D
	var _icon_img: Image
	var _extra_texs: Array = []
	var _ticker_tex: Texture2D
	var _flash_allowed := true
	var _rng := RandomNumberGenerator.new()

	var t1_sparks := []
	var t2_debris := []
	var t2_risers := []
	var t3_shards := []
	var t3_risers := []
	var t4_stars := []
	var t4_trail_sparks := []
	var t4_shards := []

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_build_particles()

	func _build_particles() -> void:
		_rng.seed = 20261216
		for i in range(8):
			var ang := -PI * 0.14 - PI * 0.72 * (float(i) / 7.0) + _rng.randf_range(-0.07, 0.07)
			t1_sparks.append({
				"ang": ang, "spd": _rng.randf_range(95.0, 170.0),
				"sz": 6.0 if i % 2 == 0 else 4.0,
				"col": Color("#ffe27a") if i % 2 == 0 else Color("#d9a8ff"),
				"delay": _rng.randf_range(0.0, 0.06),
			})
		for i in range(16):
			var side := -1.0 if i % 2 == 0 else 1.0
			var kind := i % 3
			t2_debris.append({
				"x0": _rng.randf_range(-62.0, 62.0),
				"vx": side * _rng.randf_range(105.0, 360.0),
				"vy": -_rng.randf_range(210.0, 460.0),
				"w": 12.0 if kind == 0 else (8.0 if kind == 1 else 6.0),
				"h": 8.0 if kind == 0 else (8.0 if kind == 1 else 6.0),
				"kind": kind, "bounce_y": _rng.randf_range(-10.0, 26.0),
			})
		for i in range(12):
			t2_risers.append({
				"x": _rng.randf_range(-60.0, 60.0), "spd": _rng.randf_range(270.0, 490.0),
				"len": _rng.randf_range(18.0, 44.0), "w": 4.0 if i % 2 == 0 else 6.0,
				"phase": _rng.randf_range(0.0, 1.0),
			})
		# 相对画布比例的归一化锚点，保证 16:9 / 20:9 / 竖屏全铺满
		var t3_norm := [
			Vector2(0.12, 0.23), Vector2(0.22, 0.31), Vector2(0.14, 0.48), Vector2(0.23, 0.57), Vector2(0.11, 0.69), Vector2(0.20, 0.83),
			Vector2(0.88, 0.23), Vector2(0.78, 0.31), Vector2(0.86, 0.48), Vector2(0.77, 0.57), Vector2(0.89, 0.69), Vector2(0.80, 0.83),
			Vector2(0.30, 0.19), Vector2(0.70, 0.19), Vector2(0.32, 0.40), Vector2(0.68, 0.40),
			Vector2(0.17, 0.15), Vector2(0.83, 0.15), Vector2(0.08, 0.38), Vector2(0.92, 0.38), Vector2(0.32, 0.88), Vector2(0.68, 0.88),
		]
		for i in range(t3_norm.size()):
			var a: Vector2 = t3_norm[i]
			t3_shards.append({
				"nx": a.x, "ny": a.y,
				"sz": 20.0 if i < 11 else 12.0,
				"pal": i % 3,
				"rot": atan2(a.y - 0.40, a.x - 0.50) + _rng.randf_range(-0.3, 0.3),
				"phase": _rng.randf_range(0.0, TAU),
				"twinkle": _rng.randf_range(2.2, 4.4),
			})
		for i in range(16):
			t3_risers.append({
				"x": _rng.randf_range(-96.0, 96.0), "spd": _rng.randf_range(300.0, 560.0),
				"len": _rng.randf_range(22.0, 56.0), "w": 6.0 if i % 3 == 0 else 4.0,
				"phase": _rng.randf_range(0.0, 1.0), "red": i % 2 == 0,
			})
		for i in range(40):
			t4_stars.append({
				"nx": _rng.randf_range(0.02, 0.98), "ny": _rng.randf_range(0.03, 0.97),
				"sz": 4.0 if i % 6 == 0 else 2.0, "phase": _rng.randf_range(0.0, TAU), "cyan": i % 3 == 0,
			})
		for i in range(28):
			t4_trail_sparks.append({
				"u": float(i) / 27.0,
				"off_x": _rng.randf_range(-26.0, 26.0), "off_y": _rng.randf_range(-26.0, 26.0),
				"drift_x": _rng.randf_range(-46.0, 46.0), "drift_y": _rng.randf_range(-30.0, 56.0),
				"sz": 6.0 if i % 3 == 0 else 4.0, "cyan": i % 2 == 0,
			})
		# 前 18 颗为四角与两侧主构图大中碎晶（手机减半仍铺满全屏），后 18 颗补密
		var t4_norm := [
			Vector2(0.09, 0.16), Vector2(0.19, 0.24), Vector2(0.11, 0.41), Vector2(0.21, 0.49), Vector2(0.08, 0.66), Vector2(0.18, 0.80),
			Vector2(0.91, 0.16), Vector2(0.81, 0.24), Vector2(0.89, 0.41), Vector2(0.79, 0.49), Vector2(0.92, 0.66), Vector2(0.82, 0.80),
			Vector2(0.29, 0.14), Vector2(0.71, 0.14), Vector2(0.27, 0.33), Vector2(0.73, 0.33), Vector2(0.25, 0.88), Vector2(0.75, 0.88),
			Vector2(0.05, 0.28), Vector2(0.16, 0.11), Vector2(0.06, 0.54), Vector2(0.14, 0.61), Vector2(0.06, 0.84), Vector2(0.24, 0.69),
			Vector2(0.95, 0.28), Vector2(0.84, 0.11), Vector2(0.94, 0.54), Vector2(0.86, 0.61), Vector2(0.94, 0.84), Vector2(0.76, 0.69),
			Vector2(0.36, 0.16), Vector2(0.64, 0.16), Vector2(0.31, 0.51), Vector2(0.69, 0.51), Vector2(0.13, 0.91), Vector2(0.87, 0.91),
		]
		for i in range(t4_norm.size()):
			var a: Vector2 = t4_norm[i]
			var sz := _rng.randf_range(24.0, 34.0) if i < 12 else (_rng.randf_range(14.0, 20.0) if i < 24 else _rng.randf_range(8.0, 13.0))
			t4_shards.append({
				"nx": a.x, "ny": a.y, "sz": snappedf(sz, 2.0),
				"aspect": _rng.randf_range(1.50, 2.20), "pal": i % 4,
				"angle": atan2(a.y - 0.37, a.x - 0.50) + _rng.randf_range(-0.32, 0.32),
				"phase": _rng.randf_range(0.0, TAU),
				"bob_amp": _rng.randf_range(4.0, 8.0), "bob_spd": _rng.randf_range(1.6, 2.6),
				"glint_spd": _rng.randf_range(2.2, 4.2),
			})

	func _ensure_font() -> Font:
		if _font == null:
			_font = XUI.font()
		return _font

	func _tex_for(item: Dictionary) -> Texture2D:
		return XUI.icon_texture(int(item.get("iconIndex", 0)))

	func _extract_32_image(tex: Texture2D, icon_idx := -1) -> Image:
		if tex == null:
			return null
		if icon_idx >= 0 and XDropFx._icon_img_cache.has(icon_idx):
			return XDropFx._icon_img_cache[icon_idx]
		var out: Image = null
		if tex is AtlasTexture:
			var at := tex as AtlasTexture
			if at.atlas == null:
				return null
			var aid := at.atlas.get_instance_id()
			var full: Image = XDropFx._atlas_img_cache.get(aid, null)
			if full == null:
				full = at.atlas.get_image()
				if full != null:
					if XDropFx._atlas_img_cache.size() >= 8:
						XDropFx._atlas_img_cache.clear()
					XDropFx._atlas_img_cache[aid] = full
			if full == null:
				return null
			var reg := Rect2i(int(at.region.position.x), int(at.region.position.y), int(at.region.size.x), int(at.region.size.y))
			if reg.size.x <= 0 or reg.size.y <= 0:
				return null
			out = full.get_region(reg)
		else:
			out = tex.get_image()
		if out != null and icon_idx >= 0:
			if XDropFx._icon_img_cache.size() >= 256:
				XDropFx._icon_img_cache.clear()
			XDropFx._icon_img_cache[icon_idx] = out
		return out

	func prepare_item(item: Dictionary, extras: Array, flash_allowed: bool) -> void:
		var idx := int(item.get("iconIndex", -1))
		_icon_tex = _tex_for(item)
		_icon_img = _extract_32_image(_icon_tex, idx)
		_extra_texs.clear()
		for i in range(mini(MAX_EXTRAS_SHOWN, extras.size())):
			_extra_texs.append(_tex_for(extras[i]))
		_flash_allowed = flash_allowed

	func prepare_ticker_icon(item: Dictionary) -> void:
		_ticker_tex = _tex_for(item)

	func px(v: float) -> float:
		return floorf(v * 0.5) * 2.0

	func pxv(v: Vector2) -> Vector2:
		return Vector2(floorf(v.x * 0.5) * 2.0, floorf(v.y * 0.5) * 2.0)

	func ease_out_cubic(u: float) -> float:
		var c := clampf(u, 0.0, 1.0)
		return 1.0 - pow(1.0 - c, 3.0)

	func ease_in_cubic(u: float) -> float:
		var c := clampf(u, 0.0, 1.0)
		return c * c * c

	func ease_out_back(u: float, overshoot := 1.70158) -> float:
		var c := clampf(u, 0.0, 1.0)
		var c3 := overshoot + 1.0
		return 1.0 + c3 * pow(c - 1.0, 3.0) + overshoot * pow(c - 1.0, 2.0)

	func _trauma_offset(trauma: float, time_s: float, max_px: float) -> Vector2:
		if fx._mode >= 1 or trauma <= 0.001:
			return Vector2.ZERO
		var tr2 := trauma * trauma
		var ox := (sin(time_s * 57.0) * 0.6 + sin(time_s * 91.0) * 0.4) * max_px * tr2
		var oy := (cos(time_s * 63.0) * 0.65 + sin(time_s * 107.0) * 0.35) * max_px * tr2
		return Vector2(px(ox), px(oy))

	func _draw_text_outlined(pos: Vector2, txt: String, fs: int, col: Color, outline_col := Color("#080608"), thick := 2.0, align_center := false) -> void:
		var f := _ensure_font()
		if f == null or txt == "" or col.a <= 0.01:
			return
		var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var p := Vector2(px(pos.x - (sz.x * 0.5 if align_center else 0.0)), px(pos.y))
		var oc := Color(outline_col.r, outline_col.g, outline_col.b, col.a * outline_col.a)
		for o: Vector2 in [Vector2(-thick, 0), Vector2(thick, 0), Vector2(0, -thick), Vector2(0, thick),
				Vector2(-thick, -thick), Vector2(thick, -thick), Vector2(-thick, thick), Vector2(thick, thick), Vector2(0, thick + 2.0)]:
			XUiSkin.ds(self, f, p + o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, oc)
		XUiSkin.ds(self, f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

	func _draw_pixel_rect_border(rect: Rect2, fill: Color, border: Color, bw := 2.0) -> void:
		var r := Rect2(px(rect.position.x), px(rect.position.y), px(rect.size.x), px(rect.size.y))
		if fill.a > 0.001:
			draw_rect(r, fill, true)
		if border.a > 0.001 and bw > 0.0:
			draw_rect(Rect2(r.position.x, r.position.y, r.size.x, bw), border, true)
			draw_rect(Rect2(r.position.x, r.position.y + r.size.y - bw, r.size.x, bw), border, true)
			draw_rect(Rect2(r.position.x, r.position.y, bw, r.size.y), border, true)
			draw_rect(Rect2(r.position.x + r.size.x - bw, r.position.y, bw, r.size.y), border, true)

	func _draw_tapered_slash(center: Vector2, half_len: float, half_thick: float, horizontal: bool, col: Color) -> void:
		if half_len < 4.0 or half_thick < 1.0 or col.a <= 0.01:
			return
		var c := pxv(center)
		var l := px(half_len)
		var th := maxf(2.0, px(half_thick))
		var pts: PackedVector2Array
		if horizontal:
			pts = PackedVector2Array([
				Vector2(c.x - l, c.y), Vector2(c.x - l * 0.45, c.y - th * 0.65), Vector2(c.x, c.y - th),
				Vector2(c.x + l * 0.45, c.y - th * 0.65), Vector2(c.x + l, c.y), Vector2(c.x + l * 0.45, c.y + th * 0.65),
				Vector2(c.x, c.y + th), Vector2(c.x - l * 0.45, c.y + th * 0.65),
			])
		else:
			pts = PackedVector2Array([
				Vector2(c.x, c.y - l), Vector2(c.x + th * 0.65, c.y - l * 0.45), Vector2(c.x + th, c.y),
				Vector2(c.x + th * 0.65, c.y + l * 0.45), Vector2(c.x, c.y + l), Vector2(c.x - th * 0.65, c.y + l * 0.45),
				Vector2(c.x - th, c.y), Vector2(c.x - th * 0.65, c.y - l * 0.45),
			])
		draw_colored_polygon(pts, col)

	func _draw_cross_star(center: Vector2, rx: float, ry: float, thick: float, col: Color, core_col := Color("#fffef4")) -> void:
		if rx < 2.0 or ry < 2.0 or col.a <= 0.01:
			return
		var c := pxv(center)
		var th := maxf(2.0, px(thick))
		_draw_tapered_slash(c, px(rx), th, true, col)
		_draw_tapered_slash(c, px(ry), th, false, col)
		draw_rect(Rect2(c.x - th, c.y - th, th * 2.0, th * 2.0), Color(core_col.r, core_col.g, core_col.b, col.a), true)

	func _octagon_pts(center: Vector2, rx: float, ry: float, rot := 0.0) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(8):
			var a := rot + PI / 8.0 + TAU * float(i) / 8.0
			pts.append(pxv(center + Vector2(cos(a) * rx, sin(a) * ry)))
		return pts

	func _draw_poly_outline(pts: PackedVector2Array, col: Color, width := 2.0) -> void:
		if pts.size() < 2 or col.a <= 0.01:
			return
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, col, width, false)

	func _draw_pixel_ellipse_ring(center: Vector2, rx: float, ry: float, col: Color, width := 4.0, segs := 24) -> void:
		if rx <= 2.0 or ry <= 2.0 or col.a <= 0.01:
			return
		var pts := PackedVector2Array()
		for i in range(segs + 1):
			var a := TAU * float(i) / float(segs)
			pts.append(pxv(center + Vector2(cos(a) * rx, sin(a) * ry)))
		draw_polyline(pts, col, width, false)

	func _draw_faceted_crystal(center: Vector2, sz: float, aspect: float, angle: float, pal: int, alpha: float, glint := 0.0) -> void:
		if alpha <= 0.01 or sz < 2.0:
			return
		var c := pxv(center)
		var hl := sz * aspect * 0.55
		var hw := sz * 0.45
		var dir := Vector2(cos(angle), sin(angle))
		var perp := Vector2(-dir.y, dir.x)
		var p_top := pxv(c + dir * hl)
		var p_bot := pxv(c - dir * hl)
		var p_left := pxv(c + perp * hw - dir * (hl * 0.12))
		var p_right := pxv(c - perp * hw + dir * (hl * 0.12))
		var col_dark: Color
		var col_mid: Color
		var col_hi: Color
		match pal:
			0:
				col_dark = Color("#b5731a", alpha); col_mid = Color("#ffd65a", alpha); col_hi = Color("#fff8d6", alpha)
			1:
				col_dark = Color("#1f6fa8", alpha); col_mid = Color("#6ce8ff", alpha); col_hi = Color("#ecfbff", alpha)
			2:
				col_dark = Color("#7a8eb8", alpha); col_mid = Color("#d8ebff", alpha); col_hi = Color("#ffffff", alpha)
			_:
				col_dark = Color("#8f1d45", alpha); col_mid = Color("#ff5c8a", alpha); col_hi = Color("#ffe0ec", alpha)
		var rim := PackedVector2Array([
			pxv(c + dir * (hl + 2.0)), pxv(c + perp * (hw + 2.0) - dir * (hl * 0.12)),
			pxv(c - dir * (hl + 2.0)), pxv(c - perp * (hw + 2.0) + dir * (hl * 0.12)),
		])
		draw_colored_polygon(rim, Color(0.04, 0.04, 0.09, alpha * 0.92))
		draw_colored_polygon(PackedVector2Array([p_top, p_left, p_bot, c]), col_dark)
		draw_colored_polygon(PackedVector2Array([p_top, c, p_bot, p_right]), col_mid)
		draw_colored_polygon(PackedVector2Array([p_top, c, pxv(c.lerp(p_right, 0.55))]), col_hi)
		draw_line(p_top, p_bot, Color(1, 1, 1, alpha * 0.55), 2.0, false)
		if glint > 0.35 and fx._mode == 0:
			var ga := (glint - 0.35) / 0.65 * alpha
			_draw_cross_star(p_top, sz * 0.55, sz * 0.55, 2.0, Color(col_hi.r, col_hi.g, col_hi.b, ga), Color(1, 1, 1, ga))

	func _draw_icon_crisp(tex: Texture2D, img: Image, center: Vector2, scale_x: float, scale_y: float, alpha := 1.0, rim_col := Color(0, 0, 0, 0), rim_px := 2.0, sweep_u := -1.0) -> void:
		if tex == null or alpha <= 0.01:
			return
		var w := px(32.0 * scale_x)
		var h := px(32.0 * scale_y)
		if w < 2.0 or h < 2.0:
			return
		var pos := Vector2(px(center.x - w * 0.5), px(center.y - h * 0.5))
		if rim_col.a > 0.01:
			var rc := Color(rim_col.r, rim_col.g, rim_col.b, rim_col.a * alpha)
			for o: Vector2 in [Vector2(-rim_px, 0), Vector2(rim_px, 0), Vector2(0, -rim_px), Vector2(0, rim_px),
					Vector2(-rim_px, -rim_px), Vector2(rim_px, -rim_px), Vector2(-rim_px, rim_px), Vector2(rim_px, rim_px)]:
				draw_texture_rect(tex, Rect2(pos + o, Vector2(w, h)), false, rc)
		draw_texture_rect(tex, Rect2(pos, Vector2(w, h)), false, Color(1, 1, 1, alpha))
		if sweep_u >= 0.0 and sweep_u <= 1.0 and img != null and fx._mode == 0:
			var iw := img.get_width()
			var ih := img.get_height()
			if iw > 0 and ih > 0:
				var cell_w := w / float(iw)
				var cell_h := h / float(ih)
				var band_pos := lerpf(-10.0, float(iw) + float(ih) * 0.72 + 4.0, sweep_u)
				for iy in range(ih):
					for ix in range(iw):
						if img.get_pixel(ix, iy).a > 0.25:
							var d := (float(ix) + float(iy) * 0.72) - band_pos
							if d >= 0.0 and d <= 5.5:
								var sa := (1.0 - absf(d - 2.75) / 2.75) * 0.62 * alpha
								draw_rect(Rect2(pos.x + float(ix) * cell_w, pos.y + float(iy) * cell_h, ceilf(cell_w), ceilf(cell_h)), Color(1.0, 0.99, 0.90, sa), true)

	func _draw_falling_seal(cx: float, cy: float, bw: float, bh: float, sx: float, sy: float, glyph: String, is_myth: bool, alpha: float, impact_flash := 0.0) -> void:
		if alpha <= 0.01:
			return
		var w := px(bw * sx)
		var h := px(bh * sy)
		var x0 := px(cx - w * 0.5)
		var y0 := px(cy - h)
		var gold := Color("#ffd65a", alpha)
		var gold_dark := Color("#9e6b22", alpha)
		var body_col := Color("#160e14" if is_myth else "#121010", alpha)
		var accent := Color("#e62e45" if is_myth else "#d93829", alpha)
		var kw := px(w * 0.36)
		var kh := px(h * 0.24)
		_draw_pixel_rect_border(Rect2(px(cx - kw * 0.5), y0 - kh + 2.0, kw, kh), body_col, gold, 4.0)
		draw_rect(Rect2(px(cx - kw * 0.5) + 6.0, y0 - kh + 6.0, kw - 12.0, 4.0), Color("#fff5cf", alpha * 0.85), true)
		_draw_pixel_rect_border(Rect2(x0, y0, w, h), body_col, gold, 4.0)
		_draw_pixel_rect_border(Rect2(x0 + 10.0, y0 + 10.0, w - 20.0, h - 24.0), Color(0.05, 0.03, 0.05, alpha), accent if is_myth else gold_dark, 2.0)
		var foot_h := maxf(12.0, px(h * 0.19))
		_draw_pixel_rect_border(Rect2(x0 - 8.0, y0 + h - foot_h, w + 16.0, foot_h), gold_dark, gold, 2.0)
		draw_rect(Rect2(x0 - 6.0, y0 + h - foot_h + 2.0, w + 12.0, 4.0), Color("#fff8dd", alpha * 0.92), true)
		for rx_o in [x0 + 4.0, x0 + w - 10.0]:
			for ry_o in [y0 + 4.0, y0 + h - foot_h - 10.0]:
				draw_rect(Rect2(rx_o, ry_o, 6.0, 6.0), gold, true)
		var gcol := Color("#ff6b7a" if is_myth else "#ffd65a", alpha)
		_draw_text_outlined(Vector2(cx, y0 + h * 0.56), glyph, int(clampf(h * 0.48, 22.0, 46.0)), gcol, Color("#050304", alpha), 2.0, true)
		if impact_flash > 0.01 and _flash_allowed and fx._mode == 0:
			draw_rect(Rect2(x0 - 12.0, y0 + h - 6.0, w + 24.0, 8.0), Color(1.0, 0.98, 0.86, impact_flash * alpha), true)

	func _draw_crimson_stamp(center: Vector2, sz: float, glyph: String, sc: float, alpha: float) -> void:
		if alpha <= 0.01:
			return
		var s := px(sz * sc)
		var r := Rect2(px(center.x - s * 0.5), px(center.y - s * 0.5), s, s)
		_draw_pixel_rect_border(r, Color("#b81d18", alpha), Color("#ff594d", alpha), 2.0)
		_draw_pixel_rect_border(Rect2(r.position.x + 4.0, r.position.y + 4.0, r.size.x - 8.0, r.size.y - 8.0), Color(0, 0, 0, 0), Color("#ffd8a8", alpha * 0.85), 2.0)
		var fs := int(clampf(s * 0.58, 14.0, 42.0))
		_draw_text_outlined(Vector2(center.x, center.y + fs * 0.36), glyph, fs, Color("#fff3db", alpha), Color("#590b08", alpha), 2.0, true)

	func _draw_ground_seal_A(center: Vector2, rx: float, ry: float, alpha: float, rot: float, myth_mode := false) -> void:
		if alpha <= 0.01:
			return
		var c := pxv(center)
		var outer_pts := _octagon_pts(c, rx, ry, rot)
		draw_colored_polygon(outer_pts, Color(0.05, 0.04, 0.05, alpha * 0.88))
		var gold := Color("#ffd65a", alpha)
		var gold_hi := Color("#fff5cf", alpha * 0.92)
		var crim := Color("#e62e45", alpha * 0.94)
		_draw_poly_outline(outer_pts, gold, 6.0)
		_draw_poly_outline(_octagon_pts(c, rx - 8.0, ry - 3.0, rot), Color("#9e6b22", alpha), 2.0)
		_draw_poly_outline(_octagon_pts(c, rx * 0.72, ry * 0.72, -rot * 1.4), crim if myth_mode else gold_hi, 4.0)
		_draw_pixel_ellipse_ring(c, rx * 0.42, ry * 0.42, gold, 4.0, 20)
		draw_colored_polygon(_octagon_pts(c, rx * 0.34, ry * 0.34, 0.0), Color(1.0, 0.82, 0.32, alpha * 0.36))
		for p in outer_pts:
			draw_rect(Rect2(p.x - 4.0, p.y - 4.0, 8.0, 8.0), gold_hi, true)
			draw_rect(Rect2(p.x - 2.0, p.y - 2.0, 4.0, 4.0), crim if myth_mode else Color("#140d0a", alpha), true)
		for i in range(4):
			var a := rot + float(i) * PI * 0.5
			draw_line(pxv(c + Vector2(cos(a) * rx * 0.44, sin(a) * ry * 0.44)), pxv(c + Vector2(cos(a) * rx * 0.94, sin(a) * ry * 0.94)), gold, 4.0, false)

	## 多件同出时的紧凑小图标附列（绝不排队连闪堆屏）
	func _draw_extras_strip(cx: float, y: float, alpha: float, max_w: float) -> void:
		if _extra_texs.is_empty() or alpha <= 0.01:
			return
		var n := _extra_texs.size()
		var more := maxi(0, fx._extras.size() - n)
		var more_txt := "另有 %d 件" % more if more > 0 else ""
		var item_w := 38.0
		var more_w := 88.0 if more > 0 else 0.0
		var total_w := minf(max_w, px(float(n) * item_w + more_w + 26.0))
		var x0 := px(cx - total_w * 0.5)
		_draw_pixel_rect_border(Rect2(x0, px(y), total_w, 42.0), Color(0.05, 0.05, 0.09, 0.88 * alpha), Color("#ffd65a", 0.72 * alpha), 2.0)
		var cur_x := x0 + 12.0
		for i in range(n):
			var et: Texture2D = _extra_texs[i]
			if et != null:
				draw_texture_rect(et, Rect2(px(cur_x), px(y + 5.0), 32.0, 32.0), false, Color(1, 1, 1, alpha))
			cur_x += item_w
		if more > 0:
			_draw_text_outlined(Vector2(cur_x + 4.0, y + 27.0), more_txt, 16, Color("#ffe89e", alpha), Color("#08060c", alpha), 2.0, false)

	func _draw() -> void:
		var vs := get_viewport_rect().size
		if vs.x < 100.0 or vs.y < 100.0:
			vs = Vector2(1280.0, 720.0)
		if fx._active:
			match fx._tier:
				1: _draw_t1(vs)
				2: _draw_t2(vs)
				3: _draw_t3(vs)
				4: _draw_t4(vs)
		if fx._ticker_active:
			_draw_ticker(vs)

	# ---- 第 1 档：珍稀（小而干脆，不挡画面） ----
	func _draw_t1(vs: Vector2) -> void:
		var t := fx._t
		var cx := vs.x * 0.5
		var portrait := vs.y > vs.x
		var gy := vs.y * (0.62 if portrait else 0.66)
		var u_s := clampf(minf(vs.x / 1280.0, vs.y / 720.0), 0.72, 1.15)
		var fade_out := 1.0 - clampf((t - 0.82) / 0.30, 0.0, 1.0)
		var half_p := XDropFx.reduced_particles()

		var ring_u := ease_out_cubic(t / 0.14)
		var rx := 58.0 * u_s * ring_u
		var ry := 20.0 * u_s * ring_u
		if fade_out > 0.01:
			draw_colored_polygon(_octagon_pts(Vector2(cx, gy), rx, ry, 0.0), Color(0.12, 0.08, 0.18, 0.55 * fade_out))
			_draw_poly_outline(_octagon_pts(Vector2(cx, gy), rx, ry, 0.0), Color("#d9a8ff", fade_out), 4.0)
			_draw_poly_outline(_octagon_pts(Vector2(cx, gy), rx * 0.62, ry * 0.62, 0.2), Color("#ffe27a", fade_out * 0.9), 2.0)

		if fx._mode == 0 and _flash_allowed and t >= 0.02 and t <= 0.22:
			var su := 1.0 - absf(t - 0.08) / 0.14
			_draw_cross_star(Vector2(cx, gy - 8.0), 42.0 * su * u_s, 18.0 * su * u_s, 2.0, Color("#ffe89e", clampf(su, 0.0, 1.0)))

		var beam_in := ease_out_cubic(t / 0.12)
		var beam_fade := (1.0 - clampf((t - 0.38) / 0.36, 0.0, 1.0)) * fade_out
		if beam_fade > 0.01 and fx._mode == 0:
			var bh := px(156.0 * u_s * beam_in)
			var bw_scale := 0.5 + 0.5 * beam_fade
			draw_rect(Rect2(px(cx - 14.0 * bw_scale * u_s), px(gy - bh), px(28.0 * bw_scale * u_s), bh), Color("#b88cff", 0.30 * beam_fade), true)
			draw_rect(Rect2(px(cx - 8.0 * bw_scale * u_s), px(gy - bh), px(16.0 * bw_scale * u_s), bh), Color("#ffd86b", 0.68 * beam_fade), true)
			draw_rect(Rect2(px(cx - 2.0), px(gy - bh), 4.0, bh), Color("#fffbe8", 0.92 * beam_fade), true)

		var sp_cnt := 4 if half_p else t1_sparks.size()
		for i in range(sp_cnt):
			var sp: Dictionary = t1_sparks[i]
			var lt := t - float(sp.delay)
			if lt > 0.0 and lt < 0.65:
				var u := lt / 0.65
				var pos := Vector2(cx, gy - 12.0) + Vector2(cos(sp.ang), sin(sp.ang)) * float(sp.spd) * u_s * ease_out_cubic(u) + Vector2(0, 70.0 * u * u)
				var sa := (1.0 - u) * fade_out
				draw_rect(Rect2(px(pos.x - sp.sz * 0.5), px(pos.y - sp.sz * 0.5), sp.sz, sp.sz), Color(sp.col.r, sp.col.g, sp.col.b, sa), true)

		var icon_y := gy - 64.0 * u_s
		if t >= 0.04 and fade_out > 0.01:
			var bu := clampf((t - 0.04) / 0.26, 0.0, 1.0)
			var iy := lerpf(gy - 12.0, icon_y, ease_out_back(bu, 1.3))
			var sx := 2.0
			var sy := 2.0
			if bu < 0.35 and fx._mode == 0:
				var sq := bu / 0.35
				sx = lerpf(1.3, 2.35, sq); sy = lerpf(2.5, 1.80, sq)
			elif bu < 0.75 and fx._mode == 0:
				var sq2 := (bu - 0.35) / 0.40
				sx = lerpf(2.35, 2.0, ease_out_cubic(sq2)); sy = lerpf(1.80, 2.0, ease_out_cubic(sq2))
			var rim := Color("#fff3c4", 0.95) if (t < 0.22 and fx._mode == 0) else Color("#d9a8ff", 0.65)
			var sweep := (t - 0.24) / 0.24 if (t >= 0.24 and t <= 0.48) else -1.0
			_draw_icon_crisp(_icon_tex, _icon_img, Vector2(cx, iy), sx, sy, fade_out, rim, 2.0, sweep)

		if t >= 0.14 and fade_out > 0.01:
			var label := "珍稀 · " + XDropFx.item_display_name(fx._item)
			var f := _ensure_font()
			var fs := int(roundf(22.0 * clampf(u_s, 0.85, 1.0)))
			var need_w := (f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 48.0) if f != null else 260.0
			var pu := ease_out_back(clampf((t - 0.14) / 0.20, 0.0, 1.0), 1.2)
			var pw := px(minf(vs.x - 40.0, maxf(240.0, need_w)) * clampf(pu, 0.2, 1.0))
			var ph := 44.0
			var py := px(icon_y - 100.0 * u_s)
			_draw_pixel_rect_border(Rect2(px(cx - pw * 0.5), py, pw, ph), Color(0.08, 0.06, 0.12, 0.92 * fade_out), Color("#d9a8ff", fade_out), 2.0)
			draw_rect(Rect2(cx - 4.0, py + ph, 8.0, 4.0), Color("#d9a8ff", fade_out), true)
			if pu > 0.65:
				draw_rect(Rect2(px(cx - pw * 0.5) + 12.0, py + 17.0, 10.0, 10.0), Color("#ffe27a", fade_out), true)
				_draw_text_outlined(Vector2(cx + 8.0, py + 30.0), label, fs, Color("#fff5dc", fade_out), Color("#08060c", fade_out), 2.0, true)

	# ---- 第 2 档：秘宝（A · 黑金印章重砸） ----
	func _draw_t2(vs: Vector2) -> void:
		var t := fx._t
		var cx := vs.x * 0.5
		var portrait := vs.y > vs.x
		var u_s := clampf(minf(vs.x / 1280.0, vs.y / 720.0), 0.70, 1.15)
		var gy := vs.y * (0.64 if portrait else 0.71)
		var half_p := XDropFx.reduced_particles()
		var trauma := 0.0
		if t >= 0.30:
			trauma = clampf(0.48 * exp(-(t - 0.30) * 5.0), 0.0, 0.52)
		if t >= 0.60 and t < 0.78:
			trauma = maxf(trauma, 0.22 * exp(-(t - 0.60) * 14.0))
		var shake := _trauma_offset(trauma, t, 14.0 * u_s)

		var fade_out := 1.0 - clampf((t - 1.82) / 0.28, 0.0, 1.0)
		var dim_in := ease_out_cubic(t / 0.16)
		var dim_a := 0.28 * dim_in * fade_out
		draw_rect(Rect2(0, 0, vs.x, vs.y), Color(0.04, 0.03, 0.03, dim_a), true)
		draw_rect(Rect2(0, 0, vs.x, 36.0), Color(0.02, 0.01, 0.02, dim_a * 0.8), true)
		draw_rect(Rect2(0, vs.y - 36.0, vs.x, 36.0), Color(0.02, 0.01, 0.02, dim_a * 0.8), true)

		if t < 0.32:
			var lu := ease_out_cubic(t / 0.16)
			var drop_p := clampf((t - 0.16) / 0.14, 0.0, 1.0)
			draw_colored_polygon(_octagon_pts(Vector2(cx, gy) + shake, lerpf(62.0, 118.0, drop_p) * u_s, lerpf(18.0, 36.0, drop_p) * u_s, 0.0), Color(0.02, 0.01, 0.01, lerpf(0.32, 0.78, drop_p) * lu))
			_draw_pixel_ellipse_ring(Vector2(cx, gy) + shake, 122.0 * u_s * (1.25 - 0.25 * lu), 38.0 * u_s * (1.25 - 0.25 * lu), Color("#ffd65a", 0.62 * lu), 2.0, 20)

		if t >= 0.30 and fade_out > 0.01:
			var su := ease_out_back(clampf((t - 0.30) / 0.16, 0.0, 1.0), 0.9)
			_draw_ground_seal_A(Vector2(cx, gy) + shake, 168.0 * u_s * su, 56.0 * u_s * su, fade_out, (t - 0.30) * 0.22, false)

		if t >= 0.30 and t <= 0.78 and fx._mode == 0:
			var wu := (t - 0.30) / 0.48
			var ew := ease_out_cubic(wu)
			var wa := (1.0 - wu) * fade_out
			_draw_pixel_ellipse_ring(Vector2(cx, gy) + shake, lerpf(96.0, 310.0, ew) * u_s, lerpf(32.0, 102.0, ew) * u_s, Color("#fff6d1", wa * 0.95), maxf(2.0, px(8.0 * (1.0 - wu))), 28)
			_draw_pixel_ellipse_ring(Vector2(cx, gy) + shake, lerpf(74.0, 250.0, ew) * u_s, lerpf(24.0, 82.0, ew) * u_s, Color("#ffd65a", wa * 0.88), maxf(2.0, px(6.0 * (1.0 - wu))), 24)
			for side in [-1.0, 1.0]:
				var dsz := px(lerpf(18.0, 6.0, wu))
				draw_rect(Rect2(px(cx + side * lerpf(64.0, 186.0, ew) * u_s) - dsz * 0.5, px(gy - lerpf(4.0, 26.0, ew)) - dsz * 0.5, dsz, dsz), Color("#d4b483", wa * 0.65), true)

		if t >= 0.36 and fade_out > 0.01:
			var pu := ease_out_cubic(clampf((t - 0.36) / 0.18, 0.0, 1.0))
			var p_hold := clampf(1.0 - maxf(0.0, t - 1.55) / 0.35, 0.0, 1.0)
			var p_w := (0.65 + 0.35 * sin(minf(pu, 1.0) * PI * 0.5)) * (0.35 + 0.65 * p_hold) * u_s
			var beam_top := px(gy - (gy + 16.0) * pu)
			var beam_h := px(gy - beam_top)
			var bx := cx + shake.x
			var alpha_m := 0.7 if fx._mode == 1 else 1.0
			draw_rect(Rect2(px(bx - 74.0 * p_w), beam_top, px(148.0 * p_w), beam_h), Color("#d98b24", 0.25 * p_hold * fade_out * alpha_m), true)
			draw_rect(Rect2(px(bx - 48.0 * p_w), beam_top, px(96.0 * p_w), beam_h), Color("#ffd04d", 0.45 * p_hold * fade_out * alpha_m), true)
			draw_rect(Rect2(px(bx - 26.0 * p_w), beam_top, px(52.0 * p_w), beam_h), Color("#ffe98c", 0.72 * p_hold * fade_out * alpha_m), true)
			draw_rect(Rect2(px(bx - 9.0 * p_w), beam_top, px(18.0 * p_w), beam_h), Color("#fffdf0", 0.94 * p_hold * fade_out * alpha_m), true)
			for s_i in range(4):
				var fw := px((116.0 + s_i * 28.0) * p_w)
				draw_rect(Rect2(px(bx - fw * 0.5), px(gy - 44.0 + s_i * 10.0), fw, 12.0), Color("#ffe57d", (0.55 - s_i * 0.10) * p_hold * fade_out * alpha_m), true)
			if fx._mode == 0:
				var r_cnt := 6 if half_p else t2_risers.size()
				for i in range(r_cnt):
					var rs: Dictionary = t2_risers[i]
					var prog := fposmod((t - 0.36) * float(rs.spd) / 520.0 + float(rs.phase), 1.0)
					var ry_pos := px(gy - prog * gy)
					draw_rect(Rect2(px(bx + float(rs.x) * p_w), ry_pos, rs.w, rs.len), Color("#fff5cc", sin(prog * PI) * 0.85 * p_hold * fade_out), true)

		if t < 0.48 and fx._mode == 0:
			var seal_y := gy - 260.0 * u_s
			var sx := 1.0; var sy := 1.0; var seal_a := 1.0; var iflash := 0.0
			if t < 0.16:
				seal_y = lerpf(gy - 250.0 * u_s, gy - 290.0 * u_s, ease_out_cubic(t / 0.16))
				seal_a = clampf(t / 0.07, 0.0, 1.0)
			elif t < 0.30:
				var du := ease_in_cubic((t - 0.16) / 0.14)
				seal_y = lerpf(gy - 290.0 * u_s, gy, du)
				sx = lerpf(1.0, 0.92, du); sy = lerpf(1.0, 1.15, du)
				for vi in range(-3, 4):
					draw_rect(Rect2(px(cx + vi * 24.0 * u_s), px(seal_y - 210.0 * u_s), 4.0, 130.0 * u_s), Color("#ffe694", 0.58 * du), true)
			elif t < 0.38:
				seal_y = gy; sx = 1.28; sy = 0.70; iflash = 1.0 - (t - 0.30) / 0.08
			else:
				var fu := (t - 0.38) / 0.10
				seal_y = gy; sx = lerpf(1.28, 1.40, fu); sy = lerpf(0.70, 0.40, fu); seal_a = 1.0 - fu
			_draw_falling_seal(cx + shake.x, seal_y + shake.y, 136.0 * u_s, 100.0 * u_s, sx, sy, "秘", false, seal_a, iflash)

		if t >= 0.30 and fx._mode == 0:
			var dt := t - 0.30
			var d_cnt := 8 if half_p else t2_debris.size()
			for i in range(d_cnt):
				var d: Dictionary = t2_debris[i]
				if dt < 0.90:
					var dx := cx + float(d.x0) * u_s + float(d.vx) * u_s * dt
					var dy := (gy - 8.0) + float(d.vy) * u_s * dt + 0.5 * 1020.0 * u_s * dt * dt
					var floor_y := gy + float(d.bounce_y)
					if dy > floor_y:
						dy = floor_y - absf(dy - floor_y) * 0.42
					var da := (1.0 - clampf((dt - 0.46) / 0.44, 0.0, 1.0)) * fade_out
					if da > 0.02:
						var rx_d := px(dx - d.w * 0.5); var ry_d := px(dy - d.h * 0.5)
						draw_rect(Rect2(rx_d - 2.0, ry_d - 2.0, d.w + 4.0, d.h + 4.0), Color(0.04, 0.03, 0.03, da * 0.85), true)
						var dc := Color("#211b19", da) if d.kind == 0 else (Color("#ffd65a", da) if d.kind == 1 else Color("#fff8d6", da))
						draw_rect(Rect2(rx_d, ry_d, d.w, d.h), dc, true)
						if d.kind == 0:
							draw_rect(Rect2(rx_d, ry_d, d.w, 2.0), Color("#ffd65a", da), true)

		var icon_y := gy - 142.0 * u_s
		var icon_int := 3.0 if u_s >= 0.85 else 2.0
		if t >= 0.38 and fade_out > 0.01:
			var iu := clampf((t - 0.38) / 0.30, 0.0, 1.0)
			var iy := lerpf(gy - 16.0, icon_y, ease_out_back(iu, 1.45)) + sin((t - 0.68) * 3.2) * (3.0 if t > 0.68 else 0.0)
			var sc := icon_int if iu >= 1.0 else lerpf(0.6, icon_int, ease_out_back(iu, 1.55))
			var halo_a := clampf((t - 0.42) / 0.18, 0.0, 1.0) * fade_out
			var ic_c := Vector2(cx, iy) + shake
			if halo_a > 0.01:
				var hpts := _octagon_pts(ic_c, 70.0 * u_s, 70.0 * u_s, (t - 0.42) * 0.55)
				draw_colored_polygon(hpts, Color(0.08, 0.06, 0.06, 0.80 * halo_a))
				_draw_poly_outline(hpts, Color("#ffd65a", 0.94 * halo_a), 4.0)
				_draw_cross_star(ic_c, 102.0 * u_s, 102.0 * u_s, 4.0, Color("#ffe06e", 0.46 * halo_a))
			var sweep := (t - 0.66) / 0.34 if (t >= 0.66 and t <= 1.00) else -1.0
			_draw_icon_crisp(_icon_tex, _icon_img, ic_c, sc, sc, fade_out, Color("#ffe89e", 0.90), 2.0, sweep)

		if t >= 0.46 and fade_out > 0.01:
			var bu := ease_out_back(clampf((t - 0.46) / 0.20, 0.0, 1.0), 1.1)
			var max_bw := minf(vs.x - 40.0, 524.0 * clampf(u_s, 0.85, 1.1))
			var bw := px(max_bw * clampf(bu, 0.12, 1.0))
			var bh := px(94.0 * clampf(u_s, 0.85, 1.05))
			var by := px(maxf(44.0, icon_y - 224.0 * u_s))
			var bx0 := px(cx - bw * 0.5)
			var b_shake := shake * 0.45

			_draw_pixel_rect_border(Rect2(bx0 + b_shake.x, by + b_shake.y, bw, bh), Color(0.06, 0.05, 0.05, 0.95 * fade_out), Color("#ffd65a", fade_out), 4.0)
			_draw_pixel_rect_border(Rect2(bx0 + 6.0 + b_shake.x, by + 6.0 + b_shake.y, bw - 12.0, bh - 12.0), Color(0, 0, 0, 0), Color("#a87424", 0.85 * fade_out), 2.0)
			if bw > 200.0:
				for rx_c in [bx0 + 8.0, bx0 + bw - 16.0]:
					for ry_c in [by + 8.0, by + bh - 16.0]:
						draw_rect(Rect2(rx_c + b_shake.x, ry_c + b_shake.y, 8.0, 8.0), Color("#ffd65a", fade_out), true)
				draw_rect(Rect2(cx - 14.0 + b_shake.x, by + bh + b_shake.y, 28.0, 6.0), Color("#ffd65a", fade_out), true)
				draw_rect(Rect2(cx - 6.0 + b_shake.x, by + bh + 6.0 + b_shake.y, 12.0, 6.0), Color("#fff5cf", fade_out), true)
			if bu > 0.62:
				var ta := clampf((bu - 0.62) / 0.38, 0.0, 1.0) * fade_out
				var title_fs := int(clampf(34.0 * u_s, 22.0, 34.0))
				var sub_fs := int(clampf(18.0 * u_s, 14.0, 18.0))
				_draw_text_outlined(Vector2(cx - 26.0 * u_s + b_shake.x, by + bh * 0.51 + b_shake.y), XDropFx.item_display_name(fx._item), title_fs, Color("#fff5d1", ta), Color("#080504", ta), 2.0, true)
				_draw_text_outlined(Vector2(cx - 26.0 * u_s + b_shake.x, by + bh * 0.81 + b_shake.y), XDropFx.item_subtitle(2, fx._item), sub_fs, Color("#e8be6b", ta), Color("#080504", ta), 2.0, true)
			if t >= 0.56:
				var stu := clampf((t - 0.56) / 0.08, 0.0, 1.0)
				var st_sc := 1.0 if fx._mode >= 1 else lerpf(2.1, 1.0, ease_out_cubic(stu))
				if fx._mode == 0 and t >= 0.64 and t < 0.72:
					st_sc = 1.0 + 0.12 * sin((t - 0.64) / 0.08 * PI)
				_draw_crimson_stamp(Vector2(bx0 + bw - 48.0 * u_s + b_shake.x, by + bh * 0.5 + b_shake.y), 56.0 * u_s, "秘", st_sc, clampf(stu * 2.0, 0.0, 1.0) * fade_out)
			if not _extra_texs.is_empty():
				_draw_extras_strip(cx, gy + 72.0 * u_s, fade_out, vs.x - 40.0)

	# ---- 第 3 档：神话（A→B · 双印破晶） ----
	func _draw_t3(vs: Vector2) -> void:
		var t := fx._t
		var cx := vs.x * 0.5
		var portrait := vs.y > vs.x
		var u_s := clampf(minf(vs.x / 1280.0, vs.y / 720.0), 0.70, 1.15)
		var gy := vs.y * (0.58 if portrait else 0.62)
		var half_p := XDropFx.reduced_particles()
		var trauma := clampf(0.64 * exp(-(t - 0.50) * 4.2), 0.0, 0.7) if t >= 0.50 else 0.0
		var shake := _trauma_offset(trauma, t, 18.0 * u_s)

		var fade_out := 1.0 - clampf((t - 2.34) / 0.30, 0.0, 1.0)
		var dim_in := ease_out_cubic(t / 0.22)
		draw_rect(Rect2(0, 0, vs.x, vs.y), Color(0.05, 0.02, 0.04, 0.54 * dim_in * fade_out), true)

		var g_in := ease_out_cubic(t / 0.24)
		if fade_out > 0.01:
			var sc_g := g_in if t < 0.50 else (1.0 + 0.08 * exp(-(t - 0.50) * 8.0))
			var outer_rx := minf(vs.x * 0.44, 222.0 * u_s) * sc_g
			var outer_ry := 66.0 * u_s * sc_g
			_draw_pixel_ellipse_ring(Vector2(cx, gy) + shake, outer_rx, outer_ry, Color("#e62e45", 0.85 * fade_out), 4.0, 32)
			for ri in range(12):
				var ra := t * 0.55 + TAU * float(ri) / 12.0
				var rp := pxv(Vector2(cx, gy) + shake + Vector2(cos(ra) * outer_rx, sin(ra) * outer_ry))
				draw_rect(Rect2(rp.x - 5.0, rp.y - 5.0, 10.0, 10.0), Color("#ffd65a", 0.92 * fade_out), true)
				draw_rect(Rect2(rp.x - 2.0, rp.y - 2.0, 4.0, 4.0), Color("#e62e45", 0.95 * fade_out), true)
			_draw_ground_seal_A(Vector2(cx, gy) + shake, outer_rx * 0.75, outer_ry * 0.76, fade_out, -t * 0.28, true)

		if t >= 0.04 and t < 0.42 and fx._mode == 0:
			var tu := clampf((t - 0.04) / 0.34, 0.0, 1.0)
			var ta := sin(tu * PI) * 0.90
			var target := Vector2(cx, gy - 260.0 * u_s)
			var corners: Array[Vector2] = [Vector2(vs.x * 0.06, vs.y * 0.12), Vector2(vs.x * 0.94, vs.y * 0.12), Vector2(vs.x * 0.09, vs.y * 0.75), Vector2(vs.x * 0.91, vs.y * 0.75)]
			for corner: Vector2 in corners:
				var cur: Vector2 = corner.lerp(target, ease_out_cubic(tu))
				draw_line(pxv(corner), pxv(cur), Color("#e62e45", ta * 0.65), 6.0, false)
				draw_line(pxv(corner), pxv(cur), Color("#ffe488", ta), 2.0, false)
				_draw_cross_star(cur, 16.0, 16.0, 2.0, Color("#fff5cc", ta))

		if t >= 0.50 and t <= 1.06 and fx._mode == 0:
			var wu := (t - 0.50) / 0.56
			var ew := ease_out_cubic(wu)
			var wa := (1.0 - wu) * fade_out
			_draw_pixel_ellipse_ring(Vector2(cx, gy) + shake, lerpf(110.0, 420.0, ew) * u_s, lerpf(34.0, 126.0, ew) * u_s, Color("#ff5c7c", wa * 0.92), maxf(2.0, px(10.0 * (1.0 - wu))), 32)
			_draw_pixel_ellipse_ring(Vector2(cx, gy) + shake, lerpf(80.0, 340.0, ew) * u_s, lerpf(24.0, 102.0, ew) * u_s, Color("#ffe894", wa * 0.95), maxf(2.0, px(6.0 * (1.0 - wu))), 28)

		if t >= 0.56 and fade_out > 0.01:
			var pu := ease_out_cubic(clampf((t - 0.56) / 0.20, 0.0, 1.0))
			var p_hold := clampf(1.0 - maxf(0.0, t - 2.08) / 0.34, 0.0, 1.0)
			var pw := (0.6 + 0.4 * pu) * (0.35 + 0.65 * p_hold) * u_s
			var top_y := px(gy - (gy + 20.0) * pu)
			var bh := px(gy - top_y)
			var bx := cx + shake.x
			var am := 0.72 if fx._mode == 1 else 1.0
			draw_rect(Rect2(px(bx - 114.0 * pw), top_y, px(228.0 * pw), bh), Color("#b81838", 0.24 * p_hold * fade_out * am), true)
			draw_rect(Rect2(px(bx - 82.0 * pw), top_y, px(164.0 * pw), bh), Color("#e63850", 0.34 * p_hold * fade_out * am), true)
			draw_rect(Rect2(px(bx - 54.0 * pw), top_y, px(108.0 * pw), bh), Color("#ffd24d", 0.52 * p_hold * fade_out * am), true)
			draw_rect(Rect2(px(bx - 26.0 * pw), top_y, px(52.0 * pw), bh), Color("#ffef9e", 0.78 * p_hold * fade_out * am), true)
			draw_rect(Rect2(px(bx - 10.0 * pw), top_y, px(20.0 * pw), bh), Color("#fffef4", 0.94 * p_hold * fade_out * am), true)
			for side in [-1.0, 1.0]:
				var rx_rail := px(bx + side * 124.0 * pw)
				draw_rect(Rect2(rx_rail - 2.0, top_y, 4.0, bh), Color("#ffd65a", 0.55 * p_hold * fade_out * am), true)
			if fx._mode == 0:
				var r_cnt := 8 if half_p else t3_risers.size()
				for i in range(r_cnt):
					var rs: Dictionary = t3_risers[i]
					var prog := fposmod((t - 0.56) * float(rs.spd) / 500.0 + float(rs.phase), 1.0)
					var rcol := Color("#ff6e88", sin(prog * PI) * 0.9 * p_hold * fade_out) if rs.red else Color("#fff4c4", sin(prog * PI) * 0.9 * p_hold * fade_out)
					draw_rect(Rect2(px(bx + float(rs.x) * pw), px(gy - prog * gy), rs.w, rs.len), rcol, true)

		if t >= 0.14 and t < 0.66 and fx._mode == 0:
			var seal_y := gy - 260.0 * u_s
			var sx := 1.0; var sy := 1.0; var sa := 1.0; var iflash := 0.0
			if t < 0.36:
				seal_y = lerpf(gy - 250.0 * u_s, gy - 290.0 * u_s, ease_out_cubic((t - 0.14) / 0.22))
				sa = clampf((t - 0.14) / 0.10, 0.0, 1.0)
			elif t < 0.50:
				var du := ease_in_cubic((t - 0.36) / 0.14)
				seal_y = lerpf(gy - 290.0 * u_s, gy, du); sx = lerpf(1.0, 0.90, du); sy = lerpf(1.0, 1.18, du)
				for vi in range(-4, 5):
					draw_rect(Rect2(px(cx + vi * 24.0 * u_s), px(seal_y - 230.0 * u_s), 4.0, 150.0 * u_s), Color("#ff6884" if vi % 2 == 0 else "#ffe694", 0.65 * du), true)
			elif t < 0.58:
				seal_y = gy; sx = 1.32; sy = 0.68; iflash = 1.0 - (t - 0.50) / 0.08
			else:
				var fu := (t - 0.58) / 0.08
				seal_y = gy; sx = lerpf(1.32, 1.48, fu); sy = lerpf(0.68, 0.34, fu); sa = 1.0 - fu
			_draw_falling_seal(cx + shake.x, seal_y + shake.y, 164.0 * u_s, 112.0 * u_s, sx, sy, "神", true, sa, iflash)

		var icon_y := gy - 178.0 * u_s
		if t >= 0.52 and t <= 0.96 and fx._mode == 0 and _flash_allowed:
			var su := (t - 0.52) / 0.44
			var half_w := px(lerpf(80.0, vs.x * 0.46, ease_out_cubic(minf(su * 2.4, 1.0))))
			var sl_h := maxf(2.0, px(22.0 * (1.0 - su)))
			var sl_a := (1.0 - su) * fade_out
			_draw_tapered_slash(Vector2(cx, icon_y + shake.y), half_w, sl_h, true, Color("#ff4d73", 0.55 * sl_a))
			_draw_tapered_slash(Vector2(cx, icon_y + shake.y), half_w * 0.88, sl_h * 0.55, true, Color("#ffe47a", 0.90 * sl_a))
			_draw_tapered_slash(Vector2(cx, icon_y + shake.y), half_w * 0.72, maxf(2.0, sl_h * 0.22), true, Color("#ffffff", sl_a))

		if t >= 0.54 and fade_out > 0.01:
			var dt := t - 0.54
			var fly := 1.0 - exp(-5.6 * dt)
			var sh_cnt := 11 if half_p else t3_shards.size()
			for i in range(sh_cnt):
				var sh: Dictionary = t3_shards[i]
				var target_p := Vector2(vs.x * float(sh.nx), vs.y * float(sh.ny))
				var sp := Vector2(cx, icon_y).lerp(target_p, fly)
				sp.y += sin(dt * 2.3 + float(sh.phase)) * 5.0 * fly
				var glint := 0.5 + 0.5 * sin(dt * float(sh.twinkle) + float(sh.phase))
				var pal_map := 0 if sh.pal == 0 else (3 if sh.pal == 1 else 2)
				_draw_faceted_crystal(sp + shake * 0.4, sh.sz * u_s, 1.65, sh.rot + dt * 0.15, pal_map, fade_out * 0.96, glint)

		var icon_int := 4.0 if u_s >= 0.85 else 3.0
		if t >= 0.58 and fade_out > 0.01:
			var iu := clampf((t - 0.58) / 0.30, 0.0, 1.0)
			var iy := lerpf(gy - 28.0, icon_y, ease_out_back(iu, 1.4)) + sin((t - 0.88) * 2.8) * (4.0 if t > 0.88 else 0.0)
			var sc := icon_int if iu >= 1.0 else lerpf(0.7, icon_int, ease_out_back(iu, 1.55))
			var center_ic := Vector2(cx, iy) + shake * 0.5
			var wa := clampf((t - 0.62) / 0.18, 0.0, 1.0) * fade_out
			if wa > 0.01:
				var r_out := 116.0 * u_s * ease_out_cubic(wa)
				var pts1 := _octagon_pts(center_ic, r_out, r_out, (t - 0.62) * 0.45)
				draw_colored_polygon(pts1, Color(0.08, 0.03, 0.06, 0.82 * wa))
				_draw_poly_outline(pts1, Color("#ffd65a", wa), 4.0)
				_draw_poly_outline(_octagon_pts(center_ic, r_out * 0.84, r_out * 0.84, -(t - 0.62) * 0.65), Color("#ff4d73", 0.92 * wa), 4.0)
				_draw_cross_star(center_ic, 180.0 * u_s * wa, 156.0 * u_s * wa, 5.0, Color("#ffd86b", 0.55 * wa))
			var sweep := (t - 0.96) / 0.38 if (t >= 0.96 and t <= 1.34) else -1.0
			_draw_icon_crisp(_icon_tex, _icon_img, center_ic, sc, sc, fade_out, Color("#ffdf82", 0.92), 4.0, sweep)

		if t >= 0.72 and fade_out > 0.01:
			var bu := ease_out_back(clampf((t - 0.72) / 0.22, 0.0, 1.0), 1.05)
			var ba := clampf((t - 0.72) / 0.16, 0.0, 1.0) * fade_out
			var eye_y := maxf(54.0, icon_y - 186.0 * u_s)
			var ew := px(minf(vs.x - 60.0, 380.0 * u_s) * clampf(bu, 0.2, 1.0))
			draw_rect(Rect2(cx - ew * 0.5, eye_y + 8.0, ew, 2.0), Color("#ffd65a", ba * 0.88), true)
			draw_rect(Rect2(cx - ew * 0.42, eye_y + 14.0, ew * 0.84, 2.0), Color("#e62e45", ba * 0.78), true)
			_draw_text_outlined(Vector2(cx, eye_y), "✦   神 话 降 临   ✦", int(clampf(26.0 * u_s, 20.0, 26.0)), Color("#ffe894", ba), Color("#140408", ba), 2.0, true)

			var pw := px(minf(vs.x - 36.0, 592.0 * clampf(u_s, 0.82, 1.1)) * clampf(bu, 0.15, 1.0))
			var ph := px(104.0 * clampf(u_s, 0.85, 1.05))
			var py := px(minf(vs.y - ph - (68.0 if not _extra_texs.is_empty() else 28.0), gy + 72.0 * u_s))
			var px0 := px(cx - pw * 0.5)
			_draw_pixel_rect_border(Rect2(px0, py, pw, ph), Color(0.06, 0.02, 0.04, 0.95 * ba), Color("#ffd65a", ba), 4.0)
			_draw_pixel_rect_border(Rect2(px0 + 6.0, py + 6.0, pw - 12.0, ph - 12.0), Color(0, 0, 0, 0), Color("#e62e45", 0.9 * ba), 2.0)
			if bu > 0.65:
				var ta := clampf((bu - 0.65) / 0.35, 0.0, 1.0) * fade_out
				_draw_text_outlined(Vector2(cx, py + ph * 0.50), XDropFx.item_display_name(fx._item), int(clampf(40.0 * u_s, 24.0, 40.0)), Color("#fff6d6", ta), Color("#140408", ta), 3.0, true)
				_draw_text_outlined(Vector2(cx, py + ph * 0.83), XDropFx.item_subtitle(3, fx._item), int(clampf(20.0 * u_s, 14.0, 20.0)), Color("#ff8da6", ta), Color("#140408", ta), 2.0, true)
			if t >= 0.86:
				var stu := clampf((t - 0.86) / 0.08, 0.0, 1.0)
				var st_sc := 1.0 if fx._mode >= 1 else lerpf(2.0, 1.0, ease_out_cubic(stu))
				var st_off := minf(48.0 * u_s, pw * 0.12)
				_draw_crimson_stamp(Vector2(px0 + st_off, py + ph * 0.5), 50.0 * u_s, "神", st_sc, clampf(stu * 2.0, 0.0, 1.0) * fade_out)
				_draw_crimson_stamp(Vector2(px0 + pw - st_off, py + ph * 0.5), 50.0 * u_s, "神", st_sc, clampf(stu * 2.0, 0.0, 1.0) * fade_out)
			if not _extra_texs.is_empty():
				_draw_extras_strip(cx, py + ph + 10.0, fade_out, vs.x - 40.0)

	# ---- 第 4 档：绝世（B · 流星碎晶＋1/3 屏高巨图标＋纯净类别副标题＋停住待按） ----
	func _draw_t4(vs: Vector2) -> void:
		var t := fx._t
		var cx := vs.x * 0.5
		var portrait := vs.y > vs.x
		var u_s := clampf(minf(vs.x / 1280.0, vs.y / 720.0), 0.72, 1.25)
		var impact_y := vs.y * (0.37 if portrait else 0.365)
		var half_p := XDropFx.reduced_particles()

		# 主图标目标约占画面高度 1/3（横屏 720p→7x=224px=31.1%；竖屏受宽度约束取 7x～8x 保持不裁边）
		var target_h := minf(vs.y * 0.315, vs.x * 0.42)
		var icon_int := float(clampi(int(floorf(target_h / 32.0)), 5, 9))

		var trauma := clampf(0.84 * exp(-(t - 1.02) * 3.8), 0.0, 0.88) if t >= 1.02 else 0.0
		var shake := _trauma_offset(trauma, t, 20.0 * u_s)

		var dim_in := ease_out_cubic(t / 0.16)
		draw_rect(Rect2(0, 0, vs.x, vs.y), Color(0.022, 0.032, 0.082, 0.85 * dim_in), true)
		draw_rect(Rect2(0, 0, vs.x, 26.0), Color(0.01, 0.015, 0.04, 0.72 * dim_in), true)
		draw_rect(Rect2(0, vs.y - 26.0, vs.x, 26.0), Color(0.01, 0.015, 0.04, 0.72 * dim_in), true)

		var st_cnt := 20 if half_p else t4_stars.size()
		for i in range(st_cnt):
			var st: Dictionary = t4_stars[i]
			var tw := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 2.6 + float(st.phase)))
			var sa := dim_in * tw * (0.45 if t < 0.54 else 0.82)
			draw_rect(Rect2(px(vs.x * float(st.nx)), px(vs.y * float(st.ny)), st.sz, st.sz), Color("#88ebff", sa) if st.cyan else Color("#ffe8a3", sa), true)

		if t >= 0.24 and t < 0.58 and fx._mode == 0:
			var au := clampf((t - 0.24) / 0.30, 0.0, 1.0)
			var rad := lerpf(168.0, 22.0, ease_in_cubic(au)) * u_s
			_draw_pixel_ellipse_ring(Vector2(cx, impact_y), rad, rad, Color("#7ceeff", 0.38 * sin(au * PI)), 2.0, 24)

		# 阶段 2：长尾流星从右上角划向正中 (0.54..1.02s)
		var m_start := Vector2(vs.x * 0.96, vs.y * 0.05)
		var m_end := Vector2(cx, impact_y)
		var meteor_pos_at := func(u: float) -> Vector2:
			var cu := clampf(u, 0.0, 1.0)
			var p := 0.28 * cu + 0.72 * cu * cu
			var base := m_start.lerp(m_end, p)
			base.y -= sin(p * PI) * (44.0 * u_s)
			return base

		if t >= 0.54 and t <= 1.24 and fx._mode == 0:
			var mu := (t - 0.54) / 0.48
			var head_u := clampf(mu, 0.0, 1.0)
			var tail_u := clampf(mu - 0.62, 0.0, 1.0)
			var tail_fade := 1.0 if t <= 1.02 else clampf(1.0 - (t - 1.02) / 0.22, 0.0, 1.0)
			for si in range(32):
				var frac := float(si) / 31.0
				var sp: Vector2 = meteor_pos_at.call(lerpf(tail_u, head_u, frac))
				var w_o := px(lerpf(6.0, 44.0, frac) * u_s)
				var w_m := px(lerpf(4.0, 26.0, frac) * u_s)
				var w_c := px(lerpf(2.0, 14.0, frac) * u_s)
				var a_s := frac * tail_fade
				draw_rect(Rect2(px(sp.x - w_o * 0.5), px(sp.y - w_o * 0.5), w_o, w_o), Color("#38c8ff", 0.38 * a_s), true)
				draw_rect(Rect2(px(sp.x - w_m * 0.5), px(sp.y - w_m * 0.5), w_m, w_m), Color("#ffd64d", 0.74 * a_s), true)
				draw_rect(Rect2(px(sp.x - w_c * 0.5), px(sp.y - w_c * 0.5), w_c, w_c), Color("#fffef4", 0.96 * a_s), true)
			var tsp_cnt := 14 if half_p else t4_trail_sparks.size()
			for i in range(tsp_cnt):
				var spk: Dictionary = t4_trail_sparks[i]
				if float(spk.u) <= head_u:
					var age := (mu - float(spk.u)) * 0.48
					if age >= 0.0 and age < 0.55:
						var base_p: Vector2 = meteor_pos_at.call(float(spk.u))
						var pos := base_p + Vector2(spk.off_x, spk.off_y) * u_s + Vector2(spk.drift_x, spk.drift_y) * age * u_s
						var ea := (1.0 - age / 0.55) * 0.94
						draw_rect(Rect2(px(pos.x), px(pos.y), spk.sz, spk.sz), Color("#7ceeff", ea) if spk.cyan else Color("#ffe066", ea), true)
			if t <= 1.05:
				var hp: Vector2 = meteor_pos_at.call(head_u)
				_draw_cross_star(hp, 92.0 * u_s, 62.0 * u_s, 6.0, Color("#7ceeff", 0.80))
				_draw_cross_star(hp, 64.0 * u_s, 44.0 * u_s, 4.0, Color("#ffe066", 0.96))
				draw_colored_polygon(_octagon_pts(hp, 18.0 * u_s, 18.0 * u_s, mu * 3.0), Color("#ffffff", 1.0))

		# 阶段 3：撞击中央菱锥星刃炸裂（零全屏纯白）
		if t >= 1.02 and t < 1.12 and fx._mode == 0 and _flash_allowed:
			var hu := (t - 1.02) / 0.10
			_draw_cross_star(Vector2(cx, impact_y) + shake, 340.0 * u_s, 200.0 * u_s, 12.0, Color("#7ceeff", 0.88))
			_draw_cross_star(Vector2(cx, impact_y) + shake, 230.0 * u_s, 130.0 * u_s, 7.0, Color("#ffe47a", 0.96))
			_draw_pixel_ellipse_ring(Vector2(cx, impact_y) + shake, lerpf(64.0, 134.0, hu) * u_s, lerpf(64.0, 134.0, hu) * u_s, Color("#ffffff", 0.96), 6.0, 28)

		if t >= 1.10 and t <= 1.78 and fx._mode == 0:
			var bu := (t - 1.10) / 0.68
			var eb := ease_out_cubic(bu)
			var ba := 1.0 - bu
			if bu < 0.68 and _flash_allowed:
				var sl_u := bu / 0.68
				var sl_w := px(lerpf(vs.x * 0.18, vs.x * 0.50, ease_out_cubic(minf(sl_u * 2.5, 1.0))))
				var sl_h := maxf(2.0, px(28.0 * (1.0 - sl_u)))
				var sl_a := 1.0 - sl_u
				var ic_p := Vector2(cx, impact_y) + shake
				_draw_tapered_slash(ic_p, sl_w, sl_h, true, Color("#48d4ff", 0.48 * sl_a))
				_draw_tapered_slash(ic_p, sl_w * 0.92, sl_h * 0.58, true, Color("#ffe26a", 0.90 * sl_a))
				_draw_tapered_slash(ic_p, sl_w * 0.80, maxf(2.0, sl_h * 0.22), true, Color("#ffffff", sl_a))
				var vh := px(lerpf(vs.y * 0.16, vs.y * 0.48, ease_out_cubic(minf(sl_u * 2.2, 1.0))))
				var vw := maxf(2.0, px(18.0 * (1.0 - sl_u)))
				_draw_tapered_slash(ic_p, vh, vw, false, Color("#48d4ff", 0.36 * sl_a))
				_draw_tapered_slash(ic_p, vh * 0.90, vw * 0.58, false, Color("#ffe26a", 0.72 * sl_a))
			_draw_pixel_ellipse_ring(Vector2(cx, impact_y) + shake, lerpf(60.0, vs.x * 0.44, eb), lerpf(60.0, vs.y * 0.48, eb), Color("#5ee3ff", ba * 0.88), maxf(2.0, px(8.0 * ba)), 36)
			_draw_pixel_ellipse_ring(Vector2(cx, impact_y) + shake, lerpf(40.0, vs.x * 0.35, eb), lerpf(40.0, vs.y * 0.39, eb), Color("#ffe066", ba * 0.94), maxf(2.0, px(6.0 * ba)), 32)

		# 阶段 4a：36 颗（手机减半 18 颗主构图）棱面碎晶铺满画面并减速浮住
		if t >= 1.10 or fx._mode >= 1:
			var dt := maxf(0.0, t - (0.20 if fx._mode >= 1 else 1.10))
			var fly := 1.0 - exp(-5.2 * dt)
			var sh_cnt := 18 if half_p else t4_shards.size()
			for i in range(sh_cnt):
				var sh: Dictionary = t4_shards[i]
				var target_p := Vector2(vs.x * float(sh.nx), vs.y * float(sh.ny))
				var p := Vector2(cx, impact_y).lerp(target_p, fly)
				var bob_fade := clampf((dt - 0.30) / 0.40, 0.0, 1.0)
				p.y += sin(dt * float(sh.bob_spd) + float(sh.phase)) * float(sh.bob_amp) * bob_fade
				p.x += cos(dt * float(sh.bob_spd) * 0.7 + float(sh.phase)) * 2.0 * bob_fade
				var glint := 0.5 + 0.5 * sin(dt * float(sh.glint_spd) + float(sh.phase))
				_draw_faceted_crystal(p + shake * 0.35, sh.sz * u_s, sh.aspect, float(sh.angle), sh.pal, 0.96, glint)

		# 阶段 4b：双层星轨圣环 ＋ 1/3 屏高巨型主图标
		var icon_px := icon_int * 32.0
		var halo_r_in := maxf(icon_px * 0.65, 118.0 * u_s)
		var halo_r_out := halo_r_in * 1.22
		if t >= (0.18 if fx._mode >= 1 else 1.16):
			var start_i := 0.18 if fx._mode >= 1 else 1.16
			var iu := clampf((t - start_i) / 0.38, 0.0, 1.0)
			var hold_t := maxf(0.0, t - (start_i + 0.38))
			var float_y := sin(hold_t * 2.2) * 4.0
			var icon_c := Vector2(cx, impact_y - 8.0 * u_s + float_y) + shake * 0.35
			var hu := ease_out_cubic(clampf((t - start_i) / 0.32, 0.0, 1.0))

			draw_colored_polygon(_octagon_pts(icon_c, halo_r_out * 1.16 * hu, halo_r_out * 1.16 * hu, 0.0), Color("#1b4f8c", 0.16 * hu))
			draw_colored_polygon(_octagon_pts(icon_c, halo_r_in * 1.14 * hu, halo_r_in * 1.14 * hu, 0.2), Color("#38a8e8", 0.16 * hu))
			draw_colored_polygon(_octagon_pts(icon_c, halo_r_in * 0.90 * hu, halo_r_in * 0.90 * hu, 0.0), Color("#ffd65a", 0.14 * hu))

			_draw_cross_star(icon_c, halo_r_out * 1.72 * hu, halo_r_out * 1.32 * hu, 8.0, Color("#4ad4ff", 0.42 * hu))
			_draw_cross_star(icon_c, halo_r_out * 1.40 * hu, halo_r_out * 1.10 * hu, 4.0, Color("#ffe066", 0.62 * hu))
			for di in range(4):
				var da := PI * 0.25 + float(di) * PI * 0.5
				var p_tip := pxv(icon_c + Vector2(cos(da), sin(da)) * (halo_r_out * 1.18 * hu))
				draw_line(pxv(icon_c), p_tip, Color("#7ceeff", 0.46 * hu), 6.0, false)
				draw_line(pxv(icon_c), p_tip, Color("#fff7d6", 0.78 * hu), 2.0, false)

			draw_colored_polygon(_octagon_pts(icon_c, halo_r_in * 0.98 * hu, halo_r_in * 0.98 * hu, -hold_t * 0.32), Color(0.02, 0.04, 0.10, 0.78 * hu))
			var outer_oct := _octagon_pts(icon_c, halo_r_out * hu, halo_r_out * hu, hold_t * 0.22)
			_draw_poly_outline(outer_oct, Color("#ffd95a", 0.92 * hu), 4.0)
			for op in outer_oct:
				draw_rect(Rect2(op.x - 4.0, op.y - 4.0, 8.0, 8.0), Color("#fff8d6", hu), true)
			_draw_poly_outline(_octagon_pts(icon_c, halo_r_in * hu, halo_r_in * hu, -hold_t * 0.32), Color("#6be8ff", 0.94 * hu), 4.0)

			var sc := icon_int if iu >= 1.0 else lerpf(0.5, icon_int, ease_out_back(iu, 1.35))
			var sweep_cycle := fposmod(hold_t, 1.50)
			var sweep := (sweep_cycle - 0.18) / 0.44 if (hold_t > 0.05 and sweep_cycle >= 0.18 and sweep_cycle <= 0.62) else -1.0
			_draw_icon_crisp(_icon_tex, _icon_img, icon_c, sc, sc, 1.0, Color("#ffe88c", 0.95), 4.0, sweep)

		# 阶段 4c：星冠铭文 ＋ 大号清楚名字 ＋ 纯类别副标题 ＋ 停住待按提示
		var txt_start := 0.28 if fx._mode >= 1 else 1.32
		if t >= txt_start:
			var tu := ease_out_cubic(clampf((t - txt_start) / 0.28, 0.0, 1.0))
			var crown_y := px(maxf(52.0, impact_y - halo_r_out - 36.0))
			var cw := px(minf(vs.x - 64.0, 540.0 * clampf(u_s, 0.85, 1.15)) * tu)
			draw_rect(Rect2(cx - cw * 0.5, crown_y + 10.0, cw, 2.0), Color("#ffe066", 0.88 * tu), true)
			draw_rect(Rect2(cx - cw * 0.36, crown_y + 16.0, cw * 0.72, 2.0), Color("#6be8ff", 0.78 * tu), true)
			_draw_cross_star(Vector2(cx - cw * 0.5, crown_y + 10.0), 10.0, 10.0, 2.0, Color("#fff8d6", tu))
			_draw_cross_star(Vector2(cx + cw * 0.5, crown_y + 10.0), 10.0, 10.0, 2.0, Color("#fff8d6", tu))
			_draw_text_outlined(Vector2(cx, crown_y), "✦   绝 世 现 世   ✦", int(clampf(28.0 * u_s, 22.0, 32.0)), Color("#ffe88c", tu), Color("#050814", tu), 3.0, true)

			var band_w := px(minf(vs.x - 36.0, 660.0 * clampf(u_s, 0.85, 1.15)) * tu)
			var band_h := px(152.0 * clampf(u_s, 0.85, 1.1))
			var band_y := px(minf(vs.y - band_h - 104.0, impact_y + halo_r_out + 16.0))
			draw_rect(Rect2(cx - band_w * 0.5, band_y, band_w, band_h), Color(0.03, 0.05, 0.12, 0.84 * tu), true)
			draw_rect(Rect2(cx - band_w * 0.5, band_y, band_w, 4.0), Color("#ffd95a", tu), true)
			draw_rect(Rect2(cx - band_w * 0.42, band_y + 6.0, band_w * 0.84, 2.0), Color("#6be8ff", 0.85 * tu), true)
			draw_rect(Rect2(cx - band_w * 0.5, band_y + band_h - 4.0, band_w, 4.0), Color("#ffd95a", tu), true)
			draw_rect(Rect2(cx - band_w * 0.42, band_y + band_h - 8.0, band_w * 0.84, 2.0), Color("#6be8ff", 0.85 * tu), true)
			_draw_cross_star(Vector2(cx - band_w * 0.5, band_y + 2.0), 14.0, 14.0, 2.0, Color("#fff8d6", tu))
			_draw_cross_star(Vector2(cx + band_w * 0.5, band_y + 2.0), 14.0, 14.0, 2.0, Color("#fff8d6", tu))
			for si in [-1, 0, 1]:
				var sz_s := 14.0 if si == 0 else 10.0
				_draw_cross_star(Vector2(cx + float(si) * 44.0, band_y + band_h * 0.18), sz_s, sz_s, 2.0, Color("#ffe26a", tu))
			var title_fs := int(clampf(52.0 * u_s, 32.0, 56.0))
			var sub_fs := int(clampf(22.0 * u_s, 16.0, 26.0))
			_draw_text_outlined(Vector2(cx, band_y + band_h * 0.63), XDropFx.item_display_name(fx._item), title_fs, Color("#fffdf0", tu), Color("#050814", tu), 4.0, true)
			# 严守要求：第 4 档副标题只写物品类别（如「坐骑」），不写「神话坐骑」
			_draw_text_outlined(Vector2(cx, band_y + band_h * 0.89), XDropFx.item_subtitle(4, fx._item), sub_fs, Color("#8ceeff", tu), Color("#050814", tu), 2.0, true)

			if not _extra_texs.is_empty():
				_draw_extras_strip(cx, band_y + band_h + 8.0, tu, vs.x - 40.0)

		var prompt_start := 0.50 if fx._mode >= 1 else 1.72
		if t >= prompt_start:
			var pu := clampf((t - prompt_start) / 0.25, 0.0, 1.0)
			var pulse := 0.62 + 0.38 * (0.5 + 0.5 * sin((t - prompt_start) * 4.0))
			var pa := pu * pulse
			var prompt_w := minf(vs.x - 48.0, 360.0)
			var py := px(vs.y - 68.0)
			_draw_pixel_rect_border(Rect2(cx - prompt_w * 0.5, py, prompt_w, 40.0), Color(0.04, 0.06, 0.14, 0.88 * pu), Color("#ffe066", 0.76 * pa), 2.0)
			_draw_text_outlined(Vector2(cx, py + 28.0), "✦  按任意键 / 点击画面继续  ✦", 20, Color("#fff3c4", pa), Color("#050814", pa), 2.0, true)

	# ---- 挂机／仅横幅顶部紧凑出货小条（零压暗、零暂停、适配 16:9 / 20:9 / 竖屏） ----
	func _draw_ticker(vs: Vector2) -> void:
		var t := fx._ticker_t
		var dur := fx._ticker_dur
		var slide := 1.0
		if t < 0.18:
			slide = ease_out_back(t / 0.18, 0.85)
		elif t > dur - 0.20:
			slide = 1.0 - ease_in_cubic((t - (dur - 0.20)) / 0.20)
		var a := clampf(slide * 1.4, 0.0, 1.0)
		var cx := vs.x * 0.5
		var tier := fx._ticker_tier
		var name_s := XDropFx.item_display_name(fx._ticker_item)
		var extra_s := (" 等 %d 件" % (fx._ticker_extras_count + 1)) if fx._ticker_extras_count > 0 else ""

		if tier >= 4:
			var tw := px(minf(vs.x - 28.0, 604.0))
			var th := 60.0
			var y := px(lerpf(-68.0, 14.0, slide))
			var x0 := px(cx - tw * 0.5)
			_draw_pixel_rect_border(Rect2(x0, y, tw, th), Color(0.04, 0.06, 0.14, 0.95 * a), Color("#ffe066", a), 4.0)
			_draw_pixel_rect_border(Rect2(x0 + 4.0, y + 4.0, tw - 8.0, th - 8.0), Color(0, 0, 0, 0), Color("#6be8ff", 0.85 * a), 2.0)
			_draw_cross_star(Vector2(x0, y + th * 0.5), 12.0, 12.0, 2.0, Color("#fff6cc", a))
			_draw_cross_star(Vector2(x0 + tw, y + th * 0.5), 12.0, 12.0, 2.0, Color("#fff6cc", a))
			if t >= 0.24 and t <= 0.76 and fx._mode == 0:
				var sw_u := (t - 0.24) / 0.52
				var base_sx := lerpf(-40.0, tw + 40.0, sw_u)
				var yy := 8.0
				while yy < th - 8.0:
					var lx := clampf(base_sx - yy * 0.7, 8.0, tw - 8.0)
					var rx_s := clampf(base_sx - yy * 0.7 + 34.0, 8.0, tw - 8.0)
					if rx_s > lx + 2.0:
						draw_rect(Rect2(x0 + px(lx), y + yy, px(rx_s - lx), 4.0), Color("#fffbe6", 0.24 * sin(sw_u * PI) * a), true)
					yy += 4.0
			_draw_icon_crisp(_ticker_tex, null, Vector2(x0 + 32.0, y + th * 0.5), 1.0, 1.0, a, Color("#ffe88c", 0.9), 2.0, -1.0)
			var main_txt := "✦ 绝世 · %s%s" % [name_s, extra_s]
			var fs := 22 if tw >= 480.0 else 18
			_draw_text_outlined(Vector2(x0 + 58.0, y + 37.0), main_txt, fs, Color("#fffdf0", a), Color("#050814", a), 2.0, false)
			_draw_crimson_stamp(Vector2(x0 + tw - 32.0, y + th * 0.5), 36.0, "绝", 1.0, a)
		else:
			var tw := px(minf(vs.x - 28.0, 448.0))
			var th := 52.0
			var y := px(lerpf(-60.0, 16.0, slide))
			var x0 := px(cx - tw * 0.5)
			var border_c := Color("#ff6884", a) if tier == 3 else Color("#ffd65a", a)
			_draw_pixel_rect_border(Rect2(x0, y, tw, th), Color(0.06, 0.05, 0.05, 0.94 * a), border_c, 2.0)
			draw_rect(Rect2(x0 + 4.0, y + 4.0, tw - 8.0, 2.0), Color("#a87424", 0.7 * a), true)
			_draw_icon_crisp(_ticker_tex, null, Vector2(x0 + 30.0, y + th * 0.5), 1.0, 1.0, a, Color("#ffd65a", 0.7), 2.0, -1.0)
			var main_txt := "%s · %s%s" % [XDropFx.tier_name(tier), name_s, extra_s]
			_draw_text_outlined(Vector2(x0 + 56.0, y + 34.0), main_txt, 20 if tw >= 380.0 else 17, Color("#fff5d1", a), Color("#080504", a), 2.0, false)
			_draw_crimson_stamp(Vector2(x0 + tw - 28.0, y + th * 0.5), 32.0, XDropFx.tier_stamp(tier), 1.0, a)
