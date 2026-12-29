class_name XConfig
extends RefCounted
## 西游界面配置（MV ConfigManager），与局内存档分开；默认值照正式引擎内存测量。
## 测试传入自己的 path_override；其余使用 XSave.dir_override 的测试只在内存改配置。
## 截图模式（命令行带 -- --out=<目录>，只有专项取证会传）也只用内存默认值，不读写本机开发档的 options.json，
## 免得「装备战力」等开关随开发者的设置变、不同机器截出来不一样（八戒_64）。

static var path_override := ""
static var _loaded_path := "<unloaded>"
static var _values := {}
static var _map_xy_configured := false
## 核心改动的杂项开关（rpg_windows/rpg_objects）：只遇稀有/罕见/极其稀有、三条宣传行、对话跳过、禁用遇敌、步步遇敌。
## 不存进配置，只在本次运行有效；开局为未设置（null，设置页状态空白），确定后变 true。穿墙 cq 由
## installDisplayPreferencesRuntime 存进配置（DEFAULTS）。
## pingbiDrop 也只在本次运行：设置页左右键会改它（无作用，状态恒为空白）。
const SESSION_FLAGS := ["Boss", "BOSS", "boss", "wxxonoff", "wxlonoff", "wxtonoff", "dhtg", "ydgb", "yd100", "pingbiDrop"]
static var _session := {}
const DEFAULTS := {"MapXy": false, "codexSmartAI": true, "alwaysDash": true, "commandRemember": true, "battleCamera": true,
	"bgmVolume": 40, "bgsVolume": 40, "meVolume": 40, "seVolume": 40,
	"codexQuality": {"integer": false, "fps": 0, "window": "auto", "low": false, "crisp": true, "motion": true},  # 重制新增「画质设置」（XGraphics）
	"CombatDamageShow": true, "CombatSkillAnimation": false, "battleAniSpeed": 4,
	"MOG_TrPopUpBattle_Key": false, "CombatDamageRecordKey": false,
	"codexNotices": {"race": true, "chest": true, "zhenqi": true, "points": true, "drop": true, "learn": true, "dungeon": true, "share": true},
	"codexSkillLevelNotice": true, "cq": false, "codexPowerEnabled": true, "codexBossStatusPanel": true,
	"codexEquipmentSort": {"sort": "quality", "term": ""}, "SAchievementS": {}, "ChangeClothesLite": [], "DesignationN": {},
	"codexWeakFiveClearV2": false, "codexWhisperSeen": [], "codexTianqiBadges": [], "codexTianqiAliens": [], "codexTianqiQiyinParts": [], "codexTianqiArtifacts": [], "codexTianqiGojo": false, "codexTianqiUnlocks": [],
	"codexScreenFx": true,  # 重制新增「画面特效」（大厅初步异化的光尘与小字，XLobbyCorruption）
	"codexScreenSmooth": false,  # 重制新增「画面平滑」（XScreenScale）；没亲手选过时按 XScreenScale.default_on()（默认都关，ensure_loaded）
	"codexBattleAutoDefault": false,  # 重制新增「进战斗默认自动」
	"codexFontSize": {"global": 100, "toast": 100},  # 重制新增「字体大小」「弹窗字号」（XFontScale）
	"codexUiSkin": true,  # 新界面「界面风格：新／原版」（天启篇才出现，XUiSkin.on()）：旧档没有这个键时按默认「新」
	"codexBattleDim": 15,  # 新界面 4A「战斗背景压暗」（C8，XSkin4A.DIM_V2）：0 关、15、30（百分比）
	"codexRingStyle": true,  # 天启篇「装备环纹」（XTianqiRingStyle，D101）：默认开；旧配置没有这个键时按开，只有存成 false 才关
	"codexPartyExpanded": true,  # 新界面战斗队伍栏展开／收起（T196，XPartyFold）：默认展开
	"codexRecordCollapsed": false,  # 新界面伤害统计收成一行（T267 起，T273 并进设置；XDamageRecord）：默认展开
	"codexUiMotion": -1,  # 新界面「界面动效」：-1 没选过（省电模式按简化，否则全部）、0 全部、1 简化、2 关（XUiSkin.motion()）
	"codexEncounterTarget": 0,  # 重制新增「定向遇怪」（O-384，XEncounterTarget）：0 关、1 罕见……5 亘古未有  # 重制新增「进战斗默认自动」（O-383，XBattleScene.AUTO_DEFAULT）：开了每场战斗开局自动按钮就是开
	XXiyouNumber.KEY: true,  # 西游档「大数显示」默认科学计数法
	"codexPartyFormation": 0,  # 重制新增「战斗站位」（O-473，XPartyFormation）：0 两排错开（默认）、1 菱形、2 原版竖排
	"rareDropFxMode": 0}  # 稀有掉落特效（T823，XDropFx）：0 完整（默认）、1 柔和去闪、2 仅横幅、3 关
const VOLUMES := ["bgmVolume", "bgsVolume", "meVolume", "seVolume"]
## 消息提醒（installV019UsabilityRuntime NOTICE 顺序＋技能升级通告）：[键, 名字, 说明]
const NOTICES := [["race", "种族消息", "种族祝福、猎物、血契、反攻等"], ["chest", "宝箱消息", "开宝箱后的收获汇总"],
	["zhenqi", "真气消息", "真气精进、大圆满、降服灵根等"], ["points", "积分消息", "肝帝积分、滑稽值、额外抽奖券"],
	["drop", "掉落消息", "副本首领专属掉落、权能、锻造锤"], ["learn", "领悟消息", "角色领悟新技能"],
	["dungeon", "副本消息", "副本完成、逃离、关闭挂机"], ["share", "共享消息", "光环等技能共享、羁绊激活与失效"],
	["skillLevel", "技能升级通告", "技能升级时右上角的通告"]]


static func path() -> String:
	if path_override != "":
		return path_override
	return "" if XSave.dir_override != "" or screenshot_mode() else "user://modes/xiyou/options.json"


static func screenshot_mode() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			return true
	return false


static func ensure_loaded() -> void:
	var p := path()
	if p == _loaded_path:
		return
	_loaded_path = p
	_values = DEFAULTS.duplicate(true)  # 正式版 applyData({}) 的实际默认值（含后续插件覆盖）
	_values[XScreenScale.KEY] = XScreenScale.default_on()
	_map_xy_configured = false
	if p != "" and FileAccess.file_exists(p):
		var data = JSON.parse_string(FileAccess.get_file_as_string(p))
		if data is Dictionary:
			for key in DEFAULTS:
				if key in VOLUMES:
					_values[key] = clampi(int(data.get(key, DEFAULTS[key])), 0, 100)
				elif key == "battleAniSpeed":
					_values[key] = clampi(int(data.get(key, DEFAULTS[key])), 1, 4)
				elif key == "codexBattleDim":
					var saved_dim = data.get(key)
					_values[key] = int(saved_dim) if (saved_dim is float or saved_dim is int) and XSkin4A.DIM_LEVELS.has(int(saved_dim)) else XSkin4A.DIM_DEFAULT
				elif key == "codexUiMotion":
					var saved_motion = data.get(key)
					_values[key] = clampi(int(saved_motion), -1, 2) if (saved_motion is float or saved_motion is int) else -1
				elif key == XEncounterTarget.KEY:
					var saved = data.get(key)
					_values[key] = clampi(int(saved), 0, XEncounterTarget.NAMES.size() - 1) if (saved is float or saved is int) else 0
				elif key == XPartyFormation.KEY:
					_values[key] = XPartyFormation.sanitize(data.get(key))
				elif key == XDropFx.CONFIG_KEY:
					var saved_fx = data.get(key)
					_values[key] = clampi(int(saved_fx), 0, 3) if (saved_fx is float or saved_fx is int) else 0
				elif key == XGraphics.KEY:
					_values[key] = XGraphics.sanitize(data.get(key))
				elif key == XFontScale.KEY:
					_values[key] = XFontScale.sanitize(data.get(key))
				elif key == "codexNotices":
					# 原版 applyData：只有存成 false 的类别才关闭
					var saved = data.get(key)
					for k in _values[key]:
						_values[key][k] = not (saved is Dictionary and saved.get(k) is bool and saved[k] == false)
				elif key == "codexEquipmentSort":
					# installEquipmentStatusRuntime applyData：sortSettings 校正（XGearQuery）
					var saved = data.get(key)
					_values[key] = XGearQuery.sort_settings(saved if saved is Dictionary else {})
				elif key == "SAchievementS":
					# Star_AchievementSystem applyData：config.SAchievementS || {}（成就 ID→true，"<ID>Time"→完成时间）
					var saved = data.get(key)
					_values[key] = saved.duplicate() if saved is Dictionary else {}
				elif key == "DesignationN":
					# Star_Designation applyData：config.DesignationN || {}（称号解锁，编号→true，见 XDesignation）
					var dn = data.get(key)
					_values[key] = dn.duplicate() if dn is Dictionary else {}
				elif key == "ChangeClothesLite":
					# Star_ChangeClothes applyData：config.ChangeClothesLite || []（更衣解锁表，见 XChangeClothes）
					var saved = data.get(key)
					_values[key] = Array(saved).map(func(v): return int(v)) if saved is Array else []
				elif key == "codexWhisperSeen":
					# installRemakeWhisperRuntime applyData：数组才认，每项转字符串（大厅漩涡过场播过的键）
					var saved = data.get(key)
					_values[key] = Array(saved).map(func(v): return str(v)) if saved is Array else []
				elif key == "codexTianqiAliens":
					# 天启篇异化图鉴（重制新加，XTianqiAlienCodex）：数组才认，每项转字符串（"线:种类:级"）
					var saved = data.get(key)
					_values[key] = Array(saved).map(func(v): return str(v)) if saved is Array else []
				elif key == "codexTianqiQiyinParts":
					# 天启篇七印外观（重制新加，XTianqiQiyinLook）：揭到过的套装件「印:部位」，数组才认，每项转字符串
					var saved = data.get(key)
					_values[key] = Array(saved).map(func(v): return str(v)) if saved is Array else []
				elif key == "codexTianqiArtifacts":
					# 天启篇七印神器图鉴（T845，XTianqiTitles）：入手过的神器键，跨存档累计只作外观称号判定
					var saved = data.get(key)
					_values[key] = Array(saved).map(func(v): return str(v)) if saved is Array else []
				elif key == "codexTianqiBadges":
					# 天启篇骑士徽记（重制新加，XTianqiRewards）：数组才认，每项转字符串（线键）
					var saved = data.get(key)
					_values[key] = Array(saved).map(func(v): return str(v)) if saved is Array else []
				elif key == "codexTianqiUnlocks":
					# 天启篇角色解锁（T922，XTianqiUnlock）：数组才认，每项转字符串（角色 key）
					var saved = data.get(key)
					_values[key] = Array(saved).map(func(v): return str(v)) if saved is Array else []
				elif key == "codexWeakFiveClearV2":
					# installWeakChallengeRuntime applyData：!!(d && d.codexWeakFiveClearV2 === true)（XWeakChallenge）
					_values[key] = data.get(key) is bool and data[key] == true
				elif key == XScreenScale.KEY:
					# 画面平滑：玩家在设置页亲手选过才认存的值，没选过照默认（XScreenScale.saved_value）
					_values[key] = XScreenScale.saved_value(data)
					if data.get(XScreenScale.CHOSEN_KEY) == true:
						_values[XScreenScale.CHOSEN_KEY] = true
				elif key == "codexSkillLevelNotice" or key == "codexPowerEnabled" or key == "codexBossStatusPanel" or key == "codexRingStyle" or key == XXiyouNumber.KEY:
					# installCombatPowerRuntime applyData：只有存成 false 才关
					_values[key] = not (data.get(key) is bool and data[key] == false)
				else:
					_values[key] = bool(data.get(key, DEFAULTS[key]))
			_map_xy_configured = data.has("MapXy")
	XAudio.apply_volumes(_values)


static func flag(key: String) -> bool:
	if key in SESSION_FLAGS:
		return _session.get(key) == true
	ensure_loaded()
	return bool(_values.get(key, false))


## 本次运行的杂项开关原值：null（未设置）或 bool
static func session_value(key: String) -> Variant:
	return _session.get(key)


static func set_session(key: String, value: Variant) -> void:
	if key in SESSION_FLAGS:
		if value == null:
			_session.erase(key)
		else:
			_session[key] = bool(value)


static func set_flag(key: String, value: bool) -> bool:
	if key not in DEFAULTS or key in VOLUMES or key in [XEncounterTarget.KEY, XPartyFormation.KEY, "battleAniSpeed", "codexNotices", "codexEquipmentSort", "SAchievementS", "codexQuality", "codexFontSize", "codexUiMotion", "codexBattleDim"]:
		return false
	ensure_loaded()
	_values[key] = value
	if key == "MapXy":
		_map_xy_configured = true
	if key == XScreenScale.KEY:
		_values[XScreenScale.CHOSEN_KEY] = true  # 亲手选过的记号，下次读配置才认这个值
		XScreenScale.apply(value)
	return _write()


static func volume(key: String) -> int:
	ensure_loaded()
	return int(_values.get(key, 40))


static func set_volume(key: String, value: int) -> bool:
	if key not in VOLUMES:
		return false
	ensure_loaded()
	_values[key] = clampi(value, 0, 100)
	XAudio.apply_volumes(_values)
	return _write()


## YEP_BattleAniSpeedOpt：1 四倍、2 三倍、3 二倍、4 OFF。
static func battle_speed() -> int:
	ensure_loaded()
	return int(_values.battleAniSpeed)


static func set_battle_speed(value: int) -> bool:
	ensure_loaded()
	_values.battleAniSpeed = clampi(value, 1, 4)
	return _write()


## 战斗站位（XPartyFormation）：0 两排错开、1 菱形、2 原版竖排
static func party_formation() -> int:
	ensure_loaded()
	return XPartyFormation.sanitize(_values.get(XPartyFormation.KEY, XPartyFormation.DEFAULT))


static func set_party_formation(value: int) -> bool:
	ensure_loaded()
	_values[XPartyFormation.KEY] = clampi(value, 0, XPartyFormation.NAMES.size() - 1)
	return _write()


## 稀有掉落特效（T823，XDropFx）：0 完整（默认）、1 柔和去闪、2 仅横幅、3 关
static func rare_drop_fx_mode() -> int:
	ensure_loaded()
	return clampi(int(_values.get(XDropFx.CONFIG_KEY, 0)), 0, 3)


static func set_rare_drop_fx_mode(value: int) -> bool:
	ensure_loaded()
	_values[XDropFx.CONFIG_KEY] = clampi(value, 0, 3)
	return _write()


static func low_quality() -> bool:
	return bool(quality().get("low", false))


## 定向遇怪档位（XEncounterTarget）：0 关、1 罕见、2 十分罕见、3 稀有、4 前所未见、5 亘古未有
static func encounter_target() -> int:
	ensure_loaded()
	return int(_values.get(XEncounterTarget.KEY, 0))


static func set_encounter_target(value: int) -> bool:
	ensure_loaded()
	_values[XEncounterTarget.KEY] = clampi(value, 0, XEncounterTarget.NAMES.size() - 1)
	return _write()


## 新界面动效档（XUiSkin.Motion）：-1 没选过（XUiSkin.motion() 自己按省电模式定）、0 全部、1 简化、2 关
static func ui_motion() -> int:
	ensure_loaded()
	return clampi(int(_values.get("codexUiMotion", -1)), -1, 2)


static func set_ui_motion(value: int) -> bool:
	ensure_loaded()
	_values["codexUiMotion"] = clampi(value, -1, 2)
	return _write()


## 新界面 4A「战斗背景压暗」（C8）：0 关、15、30（百分比）；跟存档无关，存在设置里
static func battle_dim() -> int:
	ensure_loaded()
	var v := int(_values.get("codexBattleDim", XSkin4A.DIM_DEFAULT))
	return v if XSkin4A.DIM_LEVELS.has(v) else XSkin4A.DIM_DEFAULT


static func set_battle_dim(value: int) -> bool:
	ensure_loaded()
	_values["codexBattleDim"] = value if XSkin4A.DIM_LEVELS.has(value) else XSkin4A.DIM_DEFAULT
	return _write()


## 新界面「界面风格」：true＝新（默认）、false＝原版；只在天启篇存档里才有效（XUiSkin.on()）
static func ui_skin_new() -> bool:
	return flag("codexUiSkin")


static func battle_speed_text() -> String:
	return ["四倍", "三倍", "二倍", "OFF"][battle_speed() - 1]


## 消息提醒某一类是否显示（skillLevel 为技能升级通告）
static func notice_on(key: String) -> bool:
	ensure_loaded()
	if key == "skillLevel":
		return bool(_values.codexSkillLevelNotice)
	return bool(_values.codexNotices.get(key, true))


static func set_notice(key: String, on: bool) -> bool:
	ensure_loaded()
	if key == "skillLevel":
		_values.codexSkillLevelNotice = on
	elif _values.codexNotices.has(key):
		_values.codexNotices[key] = on
	else:
		return false
	return _write()


## 设置页「消息提醒」的状态文字
static func notices_text() -> String:
	var off := NOTICES.filter(func(n): return not notice_on(n[0])).size()
	return "%d项关闭" % off if off > 0 else "全部显示"


static func map_xy() -> bool:
	ensure_loaded()
	return bool(_values.MapXy)


static func has_map_xy() -> bool:
	ensure_loaded()
	return _map_xy_configured


static func set_map_xy(value: bool) -> bool:
	return set_flag("MapXy", value)


## 装备检索的排序选择（installEquipmentStatusRuntime：ConfigManager.codexEquipmentSort = {sort, term}）
## 画质设置（XGraphics）：返回副本，改了用 set_quality 存
static func quality() -> Dictionary:
	ensure_loaded()
	return XGraphics.sanitize(_values.get(XGraphics.KEY))


static func set_quality(value: Dictionary) -> bool:
	ensure_loaded()
	_values[XGraphics.KEY] = XGraphics.sanitize(value)
	return _write()


## 字体大小（XFontScale）：global／toast 的百分比；不复制字典，MV 画布每次画字都会读
static func font_size_percent(kind: String) -> int:
	ensure_loaded()
	var d = _values.get(XFontScale.KEY)
	return int(d.get(kind, 100)) if d is Dictionary else 100


static func set_font_size_percent(kind: String, pct: int) -> bool:
	ensure_loaded()
	var d := XFontScale.sanitize(_values.get(XFontScale.KEY))
	d[kind] = pct
	_values[XFontScale.KEY] = XFontScale.sanitize(d)
	return _write()


static func equipment_sort() -> Dictionary:
	ensure_loaded()
	return (_values.codexEquipmentSort as Dictionary).duplicate()


static func set_equipment_sort(value: Dictionary) -> bool:
	ensure_loaded()
	_values.codexEquipmentSort = XGearQuery.sort_settings(value)
	return _write()


## Codex_SmartBattleAI 的 ConfigManager.codexSmartAI（设置「智能战斗AI（自动战斗）」）
static func smart_ai() -> bool:
	ensure_loaded()
	return bool(_values.codexSmartAI)


static func set_smart_ai(value: bool) -> bool:
	return set_flag("codexSmartAI", value)


## 成就的全局记录（ConfigManager.SAchievementS，所有存档共用；见 XAchievement）。返回的字典可直接改，改完 save_achievements。
static func achievements() -> Dictionary:
	ensure_loaded()
	return _values.SAchievementS


static func save_achievements() -> bool:
	ensure_loaded()
	return _write()


## 称号解锁（ConfigManager.DesignationN，所有存档共用；见 XDesignation）。返回的字典可直接改，改完 save_designations。
static func designations() -> Dictionary:
	ensure_loaded()
	return _values.DesignationN


static func save_designations() -> bool:
	ensure_loaded()
	return _write()


## 更衣解锁表（ConfigManager.ChangeClothesLite，所有存档共用；见 XChangeClothes）。返回的数组可直接改，改完 save_clothes。
static func clothes_unlocked() -> Array:
	ensure_loaded()
	return _values.ChangeClothesLite


## 大厅漩涡过场（installRemakeWhisperRuntime 的 CodexWhisper）：播过的键记在配置 codexWhisperSeen（不跟存档），mark 立即写盘
static func whisper_seen(key: String) -> bool:
	if XRift.is_visit_key(key):
		return XRift.this_visit_seen(key)  # 二、三阶段：rift1／rift2 是不是这一次进大厅才播的（不写盘的虚拟键）
	ensure_loaded()
	return (_values.codexWhisperSeen as Array).has(key)


static func whisper_mark(key: String) -> bool:
	if key == "rift4" and XState.current != null and XTianqi.active(XState.current):
		return false  # T708（R2 P1-2）：天启篇绝不写全局 rift4 键
	XRift.on_mark(key)
	ensure_loaded()
	if not (_values.codexWhisperSeen as Array).has(key):
		_values.codexWhisperSeen.append(key)
	return _write()


## 天启篇骑士徽记（XTianqiRewards）：36 层首次击败本线骑士点亮的线键，记在配置 codexTianqiBadges（跨存档只带外观，不带数值）
static func tianqi_badges() -> Array:
	ensure_loaded()
	return (_values.codexTianqiBadges as Array).duplicate()


## 点亮一枚；返回这次是不是新点亮的（写盘失败也算点亮，下次写配置时一起存）
static func tianqi_badge_mark(line: String) -> bool:
	ensure_loaded()
	if (_values.codexTianqiBadges as Array).has(line):
		return false
	_values.codexTianqiBadges.append(line)
	_write()
	return true


## 天启篇角色解锁（XTianqiUnlock）：解锁过的角色 key，记在配置 codexTianqiUnlocks（跨存档）
static func tianqi_unlocked(key: String) -> bool:
	ensure_loaded()
	return (_values.codexTianqiUnlocks as Array).has(key)


static func tianqi_unlock_mark(key: String) -> void:
	ensure_loaded()
	if not (_values.codexTianqiUnlocks as Array).has(key):
		_values.codexTianqiUnlocks.append(key)
		_write()


## 天启篇七印外观（XTianqiQiyinLook）：揭到过的套装件「印:部位」，记在配置 codexTianqiQiyinParts（跨存档，只带外观）
static func tianqi_qiyin_parts() -> Array:
	ensure_loaded()
	return (_values.codexTianqiQiyinParts as Array).duplicate()


## 记一件；返回这次是不是新记的
static func tianqi_qiyin_part_mark(key: String) -> bool:
	ensure_loaded()
	if (_values.codexTianqiQiyinParts as Array).has(key):
		return false
	_values.codexTianqiQiyinParts.append(key)
	_write()
	return true


## 天启篇七印神器图鉴（T845，XTianqiTitles）：入手过的神器键，跨存档只作称号外观判定
static func tianqi_artifacts() -> Array:
	ensure_loaded()
	return (_values.codexTianqiArtifacts as Array).duplicate()


## 记一件神器；返回这次是不是新记的
static func tianqi_artifact_mark(key: String) -> bool:
	ensure_loaded()
	if (_values.codexTianqiArtifacts as Array).has(key):
		return false
	_values.codexTianqiArtifacts.append(key)
	_write()
	return true


## 天启篇异化图鉴（XTianqiAlienCodex）：打倒过的「线:种类:级」，记在配置 codexTianqiAliens（跨存档，只是图鉴）
static func tianqi_aliens() -> Array:
	ensure_loaded()
	return (_values.codexTianqiAliens as Array).duplicate()


## 点亮一格；返回这次是不是新点亮的
static func tianqi_alien_mark(key: String) -> bool:
	ensure_loaded()
	if (_values.codexTianqiAliens as Array).has(key):
		return false
	_values.codexTianqiAliens.append(key)
	_write()
	return true


static func save_clothes() -> bool:
	ensure_loaded()
	return _write()


## T154 导入配置：values 是 XConfigTransfer 筛过、类型对过的设置项；合进当前配置（嵌套的消息提醒、画质等按子项合并，
## 没给的子项保持本机现值），写盘后重读一遍，范围、取值照读档的规矩校正（坏值回默认）。只在内存的配置（截图模式等）直接放进去。
static func import_values(values: Dictionary) -> bool:
	ensure_loaded()
	var data := _values.duplicate(true)
	for k in values:
		if data.get(k) is Dictionary and values[k] is Dictionary:
			data[k].merge(values[k], true)
		else:
			data[k] = values[k]
	var old := _values
	_values = data
	if not _write():
		_values = old  # 写盘失败：内存也回到导入前
		return false
	if path() != "":
		_loaded_path = "<unloaded>"
		ensure_loaded()
	return true


## 测试用：非负时只写入前 N 字节，模拟打得开但满盘写不进（0 字节或半截）
static var write_limit_for_tests := -1


static func _write() -> bool:
	XStarWarehouse.flush_pending()  # 星级仓库照原版落盘时机时（o_save_now 关）随配置一起写
	var p := path()
	if p == "":
		return true
	if DirAccess.make_dir_recursive_absolute(p.get_base_dir()) != OK:
		return false
	var bytes := JSON.stringify(_values).to_utf8_buffer()
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("XConfig: 写入设置失败（无法打开）：%s（err=%d）" % [tmp, FileAccess.get_open_error()])
		return false
	var slice := bytes if write_limit_for_tests < 0 else bytes.slice(0, mini(write_limit_for_tests, bytes.size()))
	f.store_buffer(slice)
	f.close()
	if FileAccess.get_file_as_bytes(tmp) != bytes:
		DirAccess.remove_absolute(tmp)
		push_warning("XConfig: 写入设置校验失败（内容不完整）：%s" % p)
		return false
	if DirAccess.rename_absolute(tmp, p) != OK:
		DirAccess.remove_absolute(tmp)
		push_warning("XConfig: 写入设置替换失败：%s" % p)
		return false
	return true
