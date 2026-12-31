class_name XDB
extends RefCounted
## 西游模式数据库：读取转换器生成的 generated/db/*.json（原 MV 数据，ID 不变）。
## 表按需加载并缓存；JSON 数字一律是 float，取 ID 时用 int()。

const BASE := "res://modes/xiyou/generated/"
static var _tables := {}
## O-653：西游档两张乌鸦图纸和学会提示跟配方产物对齐。false 恢复原文。
static var CROW_BLUEPRINT_NAMES := true
const CROW_BLUEPRINT_ITEMS := {1761: "五眼乌鸦", 1762: "七眼乌鸦"}
const CROW_BLUEPRINT_EVENTS := {710: "五眼乌鸦", 711: "七眼乌鸦"}
## 解析结果的只读缓存（木吒 2026-10-25）：大 JSON 每个测试场景、每次启动都要重新解析（Skills 23 MB 约 1.2 秒，
## slice_d* 150 MB 约 5 秒）。按文件内容 SHA-256 与引擎版本作键，把 JSON.parse_string 的结果 var_to_bytes 后 zstd 压缩存起来，
## 命中时 bytes_to_var 还原（同一份 Variant，回归 xiyou_json_cache 逐字节比对）。键只看内容，不看修改时间；缓存坏了就照常解析再重写。
## 回退：环境变量 XIYOU_JSON_CACHE=0，或把 json_cache 设为 false，即与原来一样每次直接解析。
const CACHE_FORMAT := 1
const CACHE_MAGIC := "XJC1"
static var json_cache := OS.get_environment("XIYOU_JSON_CACHE") != "0"
static var cache_dir_override := ""  # 测试用；空＝默认目录


static func available() -> bool:
	return FileAccess.file_exists(BASE + "db/System.json")


static func load_json(rel: String) -> Variant:
	return parse_file(BASE + rel)


## 读一份 JSON；与 JSON.parse_string(FileAccess.get_file_as_string(path)) 相同，读不到返回 null 并报错。
static func parse_file(path: String) -> Variant:
	if json_cache:
		var bytes := FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty():
			var file := _cache_file(path, bytes)
			var hit = _cache_read(file)
			if hit[0]:
				return hit[1]
			var value = _parse(path)
			if value != null:
				_cache_write(path, file, value)
			return value
	return _parse(path)


static func _parse(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		push_error("XDB: 读取失败 " + path.trim_prefix(BASE))
		return null
	return JSON.parse_string(text)


static func cache_dir() -> String:
	if cache_dir_override != "":
		return cache_dir_override
	# 导出版 res:// 只读，放用户目录；开发与测试放工程的 .godot（不入 Git，各工作树各一份，测试的临时 HOME 不影响）
	return "user://xiyou_json_cache" if OS.has_feature("template") else ProjectSettings.globalize_path("res://.godot/xiyou_json_cache")


static func _cache_file(path: String, bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(("%d|%s|%s|" % [CACHE_FORMAT, Engine.get_version_info().hash, path]).to_utf8_buffer())
	h.update(bytes)
	return cache_dir().path_join(path.trim_prefix("res://").replace("/", "__") + "." + h.finish().hex_encode() + ".bin")


## 返回 [是否命中, 值]；文件不在、头不对、解压或还原失败都算未命中。
static func _cache_read(file: String) -> Array:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() <= 12:
		return [false, null]
	var head := f.get_buffer(4).get_string_from_ascii()
	var size := f.get_64()
	var packed := f.get_buffer(f.get_length() - 12)
	f.close()
	if head != CACHE_MAGIC or size <= 0 or packed.is_empty():
		return [false, null]
	var raw := packed.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size:
		return [false, null]
	return [true, bytes_to_var(raw)]


static func _cache_write(path: String, file: String, value: Variant) -> void:
	var dir := file.get_base_dir()
	var dir_err := DirAccess.make_dir_recursive_absolute(dir)
	if dir_err != OK:
		push_warning("XDB: 创建缓存目录失败：%s（err=%d）" % [dir, dir_err])
		return
	var raw := var_to_bytes(value)
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	# 先写临时文件再改名：几个测试同时写同一份时，读者只会看到完整文件或没有文件
	var temp := "%s.%d.%d.tmp" % [file, OS.get_process_id(), Time.get_ticks_usec()]
	var head := PackedByteArray()
	head.resize(12)
	var magic := CACHE_MAGIC.to_ascii_buffer()
	for i in range(4):
		head[i] = magic[i]
	head.encode_u64(4, raw.size())
	head.append_array(packed)
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		push_warning("XDB: 写入缓存临时文件失败（无法打开）：%s（err=%d）" % [temp, FileAccess.get_open_error()])
		return
	f.store_buffer(head)
	f.close()
	if FileAccess.get_file_as_bytes(temp) != head:
		DirAccess.remove_absolute(temp)
		push_warning("XDB: 写入缓存临时文件校验失败（内容不完整）：%s" % temp)
		return
	if DirAccess.rename_absolute(temp, file) != OK:
		DirAccess.remove_absolute(temp)
		return
	# 同一源文件的旧版本缓存删掉，免得目录越积越大
	var prefix := path.trim_prefix("res://").replace("/", "__") + "."
	for name in DirAccess.get_files_at(dir):
		if name.begins_with(prefix) and name.ends_with(".bin") and dir.path_join(name) != file and name.count(".") == prefix.count(".") + 1:
			DirAccess.remove_absolute(dir.path_join(name))


static func table(name: String) -> Variant:
	if not _tables.has(name):
		# 原版文字错的统一规则与逐条覆盖（乙类文字审，开关见 XTextFix）；修正后的结果也走解析缓存
		_tables[name] = XTextFix.load_table(name) if XTextFix.TABLES.has(name) else load_json("db/%s.json" % name)
		if name == "System":
			XTextFix.patch_actor_names(name, _tables[name])  # 技能栏类型按原下标取天启篇名
		if name == "Skills" and _tables[name] is Array:
			XZhenqi.patch_rewards(_tables[name])  # 真气突破奖励的数值（CodexZhenqi.patchRewards）
			XCanglong.patch_skills(_tables[name])  # 苍龙破晓重做（O-314，开关 XCanglong.REWORK）
		if name == "Classes":
			XCanglong.patch_classes(_tables[name])
		if _tables[name] is Array:  # 天启篇五条悟 180（重制新角色，XGojo）
			match name:
				"Actors":
					XGojo.patch_actors(_tables[name])
					XTianqiPlaceholders.patch_actors(_tables[name])  # 天启篇启封占位角色 181～187（没开放、看不到）
				"Classes": XGojo.patch_classes(_tables[name])
				"Skills": XGojo.patch_skills(_tables[name])
				"States": XGojo.patch_states(_tables[name])
		if name == "States" and _tables[name] is Array:
			XSukunaFx.patch_states(_tables[name])  # 宿傩新状态图标（content/sukuna/art_optional，开关 XSukunaFx.FX）
			XStateEffects.patch_states(_tables[name])  # 半步真仙效果 1666 从持有者自删（FIX_HALFSTEP_1666，T205 R1）
		if name == "Plugins" and _tables[name] is Dictionary:
			XGojo.patch_plugins(_tables[name])  # 五条悟的进阶行
			XTianqiReid.patch_plugins(_tables[name])  # 轮回者·里德的进阶行（T915）
			XTextFix.patch_actor_advance(_tables[name])
		if name == "Armors" and _tables[name] is Array:
			# H／U.describe 在 isDatabaseLoaded 里就地改四件成长装备原件的说明与成长行（installNativeHeartsteel／HubrisRuntime；
			# v0.62.12 数据库里狂妄原件写「物理伤害忽略18%目标物防」，开机后才改成「效果：物防穿透18%」，锻造出的实例照抄改过的）
			for id in [XHeartsteel.ARMOR, XHeartsteel.LEVIATHAN, XHubris.ARMOR, XHubris.ATARAXIA]:
				if id < _tables[name].size() and _tables[name][id] is Dictionary:
					XGrowthHelp.describe(_tables[name][id])
			XCanglong.patch_armors(_tables[name])  # 【上邪】专属名
			XGojo.patch_armors(_tables[name])  # 天启篇五条悟专属法宝「眼罩」
			XFestRing.patch_armors(_tables[name])  # 冠军庆典三枚冠军戒指 8010～8012（常驻，不看活动开关）
			XElementalKing.patch_armors(_tables[name])  # 西游档阿夜专属形态「元素之王的赐福」8013（常驻，战斗与掉落仅西游档生效）
		if name == "CommonEvents":
			XDeadContent.patch_common_events(_tables[name])  # 死内容做活（一护招募置 1309、领域魔攻全队；O-184／O-185）
			XCasinoBatch.fix_abyss_stage2(_tables[name])  # 深渊赌场二阶段先抽再读（新源 v0.62.10 fixAbyssStage2）
		if _tables[name] is Array:  # 贝吉特优化调整（XVegetaTune，v0.01.08）
			match name:
				"Skills": XVegetaTune.patch_skills(_tables[name])
				"States": XVegetaTune.patch_states(_tables[name])
				"CommonEvents": XVegetaTune.patch_common_events(_tables[name])
	return _tables[name]


## 数据文件里的条数（不含重制运行时补的号段：冠军戒指等会把防具表补长）；大厅猫哥的「独立装备数组长度」按它算。
## 单独读一次数据文件（走解析缓存）、记下条数，不碰 table() 里补过号的表
static var _source_sizes := {}
static func source_size(name: String) -> int:
	if not _source_sizes.has(name):
		var raw = load_json("db/%s.json" % name)
		_source_sizes[name] = (raw as Array).size() if raw is Array else 0
	return int(_source_sizes[name])


## 敌方视角取技能（T549 R1 P1-1）：天启篇装备招改写（XTianqiSkills actor_only 行）不套，敌人共用的同号技能照原记录；其余改写照常
static func foe_skill(id: int) -> Dictionary:
	var was := XTianqiSkills.foe_view
	XTianqiSkills.foe_view = true
	var out := rec("Skills", id)
	XTianqiSkills.foe_view = was
	return out


## 按施放者取技能：敌人走 foe_skill，其余照 rec
static func skill_for(u, id: int) -> Dictionary:
	return foe_skill(id) if u is XEnemy else rec("Skills", id)


## 取一条记录；不存在或为空时返回 {}。
static func rec(name: String, id: int) -> Dictionary:
	var t: Array = table(name)
	if XIYOU_REC_FAST and id > 0 and id < t.size() and name != "Items" and name != "CommonEvents" and not XTianqi.active(XState.current) \
			and not (XTextFix._loading_tq == true and (name == "Actors" or name == "Classes")):  # 冷读天启篇档：当前档还是空的，表外角色的记录、职业要按目标档给（T937）
		return _rec_xiyou(name, id, t)
	if name == "Skills" and id >= t.size() and XTianqiSkills.has_new(id):
		return XTianqiSkills.new_rec(id, t)  # 天启篇技能重构补的招（表外号段，按底号复制）
	if name == "Classes" and id >= t.size() and XTianqiFukong.has_class(id):
		return XTianqiFukong.class_rec(id, t)  # 天启篇芙空／咩咩子职业（T647，表外 179／180，仅天启篇）
	if name == "Classes" and XTianqiReid.has_class(id):
		return XTianqiReid.class_rec(id, t)  # 天启篇轮回者·里德职业（T915，表外 181，仅天启篇）
	if name == "Armors" and XTianqiReid.has_armor(id):
		return XTianqiReid.armor_rec(t)  # 天启篇六道木剑（T915，8002，仅天启篇）
	if name == "Skills" and id >= t.size() and XTianqiFukong.has_skill(id):
		return XTianqiFukong.skill_rec(id, t)  # 天启篇芙空／咩咩子技能（T647，表外 11501～11559，仅天启篇）
	if name == "States" and id >= t.size() and XTianqiFukong.has_state(id):
		return XTianqiFukong.state_rec(id, t)  # 天启篇芙空／咩咩子状态（T647，表外 11501～11505，仅天启篇）
	if name == "States" and id >= t.size() and XTianqiSkills.has_new_state(id):
		return XTianqiSkills.new_state_rec(id, t)  # 天启篇技能重构新加的状态（表外号段 10801 起）
	if name == "States" and id >= t.size() and XTianqiElementEffects.has_state(id):
		return XTianqiElementEffects.state_rec(id)  # 天启篇元素独特效果（T480）的新状态（表外号段 10940～10951）
	if name == "States" and XXufeng.has_out_state(id) and XXufeng.xiyou_save_on():
		return XXufeng.out_state_rec(id, t)  # 西游档徐凤年表外状态：9997 神秘成圣副本 19501（T440）、剑九收剑 19502／力竭 19503（T586），仅西游档可读
	if XQilinxing.has_out_rec(name, id) and XQilinxing.xiyou_save_on():
		return XQilinxing.out_rec(name, id, t)  # 西游档 142 天海麒麟星表外记录：领袖技/状态 19601、专武升级图纸 3501/3502（T702，仅西游档可读）
	if XRimuru.has_out(name, id) and XRimuru.xiyou_save_on():
		return XRimuru.out_rec(name, id, t)  # 西游档利姆露表外状态 19631～19635 与技能 19611～19615／19621～19625（T708，避让 T702 19601），仅西游档可读
	if XFleeSpirit.has_out_rec(name, id):
		return XFleeSpirit.out_rec(name, id, t)  # 西游档逃跑之灵表外记录：敌人 9601、敌群 9601、道具 3511、技能 19651（T787，仅西游档可读）
	if id >= t.size() and XTianqiElements.has_new(name, id):
		return XTianqiElements.new_rec(name, id, t)  # 天启篇元素重做：新转换书道具/技能/公共事件
	if id >= t.size() and XTianqiSecrets.has_new(name, id):
		return XTianqiSecrets.new_rec(name, id, t)  # 天启篇功法重标（T443）：表外水/风与大成篇道具/技能（3201～3219 / 11301～11319）
	if id >= t.size() and (name == "Enemies" or name == "Troops" or name == "Skills") and XFestRoad.has(name, id):
		return XFestRoad.rec(name, id, t)  # 冠军庆典·冠军之路：四支五人队、四个敌群、辅助的「应援」（表外号段 9300／19300）
	if name == "Enemies" and XTianqiSect.has_enemy(XState.current, id):
		return XTianqiSect.enemy_rec(id, t)  # 天启篇教派连带内容（包丙）：老钱／小钱及打手
	if name == "Armors" and XTianqiGear.touches_element_fabao(id):
		return XTianqiGear.element_fabao_rec(id, t)  # 天启篇系别法宝（T442/T790）：4543～4552 改写＋表外水/风 8101/8102
	if name == "Armors" and XTianqiGear.touches_xiandao_armor(id):
		return XTianqiGear.xiandao_armor_rec(id, t)  # 天启篇仙道模式 5198 破虚（T790）
	if name == "States" and XTianqiGear.touches_xiandao_state(id):
		return XTianqiGear.xiandao_state_rec(id, t)  # 天启篇仙道模式 State 1223 破虚（T790）
	if name == "Armors" and id >= t.size() and XTianqiFukongRelic.has_armor(id):
		return XTianqiFukongRelic.armor_rec(id, t)  # 天启篇芙空／咩咩子专属法宝（T918，表外 8121～8124，仅启封档）
	if id >= t.size() and XTianqiFukongParts.has_item(name, id):
		return XTianqiFukongParts.item_rec(id, t)  # 天启篇芙空进阶用的料和零件（T919，表外 3421～3425，仅启封档）
	if id >= t.size() and XTianqiOrbs.has_new(name, id):
		return XTianqiOrbs.new_rec(id, t)  # 天启篇宝珠水、风两族（T518，表外号段 3301～3310）
	if id >= t.size() and XTianqiJinran.has_new(name, id):
		return XTianqiJinran.new_rec(id, t)  # 天启篇法宝浸染（T602 J4）：表外材料物品「异源」（3401，仅启封档）
	if id >= t.size() and XTianqiBreaker.has_new(name, id):
		return XTianqiBreaker.new_rec(name, id, t)  # 天启篇破印兵器（T773 C2）：表外材料「破印铁」（3411）与状态「冻伤」（10961），仅启封档
	if name == "Weapons" and id >= t.size() and XTianqiAbyssWeapons.has_new(name, id):
		return XTianqiAbyssWeapons.new_rec(id, t)  # T931：启封深渊新武器（表外 8301 起，仅启封档）
	if id >= t.size() and XXmasRecords.has_out_rec(name, id, t):
		return XXmasRecords.out_rec(name, id, t)  # 西游档圣诞活动表外记录（T796）：仅西游档可读，不动共享原表
	if id <= 0 or id >= t.size() or t[id] == null:
		return {}
	var out: Dictionary = t[id]
	if name == "Armors" and XTianqiGear.touches_accessory_atype(id):
		out = XTianqiGear.accessory_atype_rec(id, out)  # T1011 返修 1：3696/3751/3770 原为宝物类(6)，启封改为饰品类(5)
	if name == "Actors" and XTianqiFukong.touches_actor(id):
		out = XTianqiFukong.actor_rec(id, out)  # 天启篇芙空／咩咩子角色记录（T647，仅天启篇）
	if name == "Actors" and XTianqiReid.touches_actor(id):
		out = XTianqiReid.actor_rec(out)  # 天启篇轮回者·里德角色记录（T915，仅天启篇）
	if name == "Items" and XTianqiOrbs.touches_item(id):
		out = XTianqiOrbs.item_view(id, out)  # 天启篇宝珠新表：说明文字换新表数（T518）
	if name == "Items" and XTianqiGear.touches_upgrade_item(id):
		out = XTianqiGear.upgrade_item_rec(id, out)  # T1013：启封修 269/275/276/773 护甲片与 307 神文:焱的强化数据
	if name == "Items" and XTianqiSlotSwap.touches_item(id):
		out = XTianqiSlotSwap.item_rec(out)  # T868：装备盒:女娲石开出的换成奥法之链，盒名跟着改
	if name == "Items" and XTianqiSect.has_item(XState.current, id):
		out = XTianqiSect.item_rec(id, out)  # 天启篇教派连带内容（包丙）：老钱／小钱的账本
	if CROW_BLUEPRINT_NAMES:
		if name == "Items" and CROW_BLUEPRINT_ITEMS.has(id) and not XTianqi.active(XState.current):
			out = out.duplicate()
			out.name = "配方:" + CROW_BLUEPRINT_ITEMS[id]
		elif name == "CommonEvents" and CROW_BLUEPRINT_EVENTS.has(id) and not XTianqi.active(XState.current):
			var original_name := str(out.name)
			out = out.duplicate(true)
			out.name = CROW_BLUEPRINT_EVENTS[id]
			for command in out.list:
				if int(command.code) == 355 and str(command.parameters[0]).begins_with("$.toaster("):
					command.parameters[0] = str(command.parameters[0]).replace(original_name, out.name)
	if (name == "Enemies" or name == "Armors" or name == "Weapons" or name == "MapInfos") and XTianqiAbyss.touches(name, id):
		out = XTianqiAbyss.rec(name, id, out)  # T928：启封深渊掉落行换掉没人能穿的和停产的；三张图名去掉多余的数字；武器防具按表改品质、标签、说明
	if name == "Weapons" and XTianqiAbyssWeapons.touches(name, id):
		out = XTianqiAbyssWeapons.rework_rec(id, out)  # T932：启封 28 层深渊 12 把旧武器换普通数、特效、卡面
	if name == "Troops" and XTianqiSect.has_troop(XState.current, id):
		out = XTianqiSect.troop_rec(id, out)  # 天启篇教派连带内容（包丙）：讨债战敌群 747／766
	if name == "Enemies" and XGuardianRework.strip_touches(id):
		out = XGuardianRework.strip_rec(id, out)  # 天启篇守层者（含变身二阶段）清正值双闪、暴闪、每回合回血（T348）
	if name == "Troops" and XGuardianRework.XINMO_TROOPS.has(id):
		out = XGuardianRework.xinmo_troop(id, out)  # 天启篇心魔对齐守层者（T315）：去掉心魔敌群的原版事件页
	if (name == "Skills" or name == "Items") and XTianqiTrumpet.touches(name, id):
		out = XTianqiTrumpet.rec(name, id, out)  # 天启篇号卷：七卷与封卷换成改写后的记录（原版档原样返回）
	if name == "Skills" and XTianqiSect.touches_skill(id):
		out = XTianqiSect.skill_rec(id, out)  # 天启篇教派连带内容包乙：挣脱枷锁三个被动只留抽奖被动上限 +1
	if name == "Skills" and XTianqiBase.realm_touches(id):
		out = XTianqiBase.realm_rec(id, out)  # 天启篇期四：原版通用境界被动数值全拦（REALM_OFF）
	if name == "Skills" and XTianqiSkills.has(id):
		out = XTianqiSkills.rec(id, out)  # 天启篇全角色技能重构：天启篇存档换成改写后的记录
	if name == "Skills" and XTianqiGeneralBooks.has(id):
		out = XTianqiGeneralBooks.rec(id, out)  # 天启篇通用书第一批（T444）：教派丁二、EV054 主动书、147 抽奖被动
	if name == "Skills" and XGuardianRework.GROWTH_SKILLS.has(id):
		out = XGuardianRework.growth_rec(id, out)  # 守层者成长招削弱＋改名（T302，天启篇存档）
	if name == "States" and XTianqiSkills.has_state(id):
		out = XTianqiSkills.rec_state(id, out)
	if name == "States" and XTianqiGeneralBooks.has_state(id):
		out = XTianqiGeneralBooks.rec_state(id, out)  # 天启篇通用书第一批配套状态（止戈、重岩壁垒、黯灭幻影、抽奖状态等）
	if name == "States" and XTianqiSuitFixed.touches_state(id):
		out = XTianqiSuitFixed.state_rec(id, out)  # T783（D344）：启封 #113 人马必胜状态 648 去必中改命中率 +30%
	if XXufeng.xiyou_save_on() and XXufeng.touches(name, id):
		out = XXufeng.rec(name, id, out)  # 西游档徐凤年重做副本（仅西游档分派，不动共享原表、不串天启篇，T440）
	if XXiyouNerf.xiyou_save_on() and XXiyouNerf.touches(name, id):
		out = XXiyouNerf.rec(name, id, out)  # 西游档离群削弱副本：琴里／非天（仅西游档分派，天启篇零改动，T465）
	# T785：下面三家先判只看常量的 touches() 再判档（0.05.01 是先判档；两边都只读，结果相同）
	if XQilinxing.touches(name, id) and XQilinxing.xiyou_save_on():
		out = XQilinxing.rec(name, id, out)  # 西游档 142 天海麒麟星移植漏项与坏点修复副本（仅西游档分派，天启篇零改动，T702）
	if XXiyouForgeBooks.touches(name, id) and XXiyouForgeBooks.xiyou_save_on():
		out = XXiyouForgeBooks.rec(name, id, out)  # 西游档锻造书修复副本（仅西游档分派，天启篇零改动，T757）
	if XRimuru.touches(name, id) and XRimuru.xiyou_save_on():
		out = XRimuru.rec(name, id, out)  # 西游档利姆露重做副本（仅西游档分派，不动共享原表、不串天启篇，T708）
	if XRaven.xiyou_mp_tune() and XRaven.touches(name, id):
		out = XRaven.rec(name, id, out)  # 西游档渡鸦 10122／10137 蓝耗与说明副本（仅西游档分派，天启篇零改动，T775）
	if XTianqiElements.touches(name, id):
		out = XTianqiElements.rec(name, id, out)  # 天启篇元素重做：技能转属、被动转属、自然书改名
	if XTianqiSecrets.touches_rec(name, id):
		out = XTianqiSecrets.rec_view(name, id, out)  # 天启篇功法重标（T443）：50 本原版功法物品/技能与状态 1656 重标视图
	return out


## T574（O-683）：西游档（含没有存档）取表内记录的快路。下面 rec 的二十几层改写里，西游档会改的只有三层：
## 五条悟这类 _tq_always 的天启篇专属招（XTianqiSkills.rec）、西游档徐凤年重做（XXufeng）、西游档离群削弱（XXiyouNerf）；
## 其余各层的判断都含天启篇档（XTianqi.active）、西游档一律原样返回。表内号段（0 < id < 表长）的表外分派也都不走。
## 道具、公共事件另有西游档才改名的乌鸦配方（CROW_BLUEPRINT_*），不走快路。一次行动几千次取记录，每次省掉约 8 µs 的层层判档。
## 回退：XIYOU_REC_FAST = false（全走下面的整条链）；专项 xiyou_t574_lag 逐表逐号比对两条路返回同一个对象。
static var XIYOU_REC_FAST := true
## T785：0.05.01 在快路末尾加了麒麟星（T702）、利姆露（T708）两层，每次取记录各多调一次 touches()（静态调用＋按表名匹配，
## 一次约 0.3～0.5 µs），开战加状态、出招时取记录几千次，两层合计让 rec 慢了约一半。这两家快路会走到的表（道具、公共事件不走快路）
## 里 touches() 只看常量，所以按「表名→每号一字节」记下来（4＝已算过、1＝麒麟星、2＝利姆露、8＝渡鸦），同一号只算一次；改不改仍按原顺序、原门判断，结果相同。
## 回退：XActor.GATE_HOIST = false（每次照 0.05.01 现算）。专项 xiyou_t785_hot_gate 逐表逐号比对记下的位与现算的 touches()。
static var _new_touch := {}
static var _NO_BITS := PackedByteArray()
static func _rec_xiyou(name: String, id: int, t: Array) -> Dictionary:
	if t[id] == null:
		return {}
	var out: Dictionary = t[id]
	if name == "Skills" and XTianqiSkills.has(id):
		out = XTianqiSkills.rec(id, out)
	if XXufeng.touches(name, id) and XXufeng.xiyou_save_on():
		out = XXufeng.rec(name, id, out)
	if XXiyouNerf.touches(name, id) and XXiyouNerf.xiyou_save_on():
		out = XXiyouNerf.rec(name, id, out)
	if XActor.GATE_HOIST:
		var pb: PackedByteArray = _new_touch.get(name, _NO_BITS)
		if pb.size() != t.size():
			pb = PackedByteArray()
			pb.resize(t.size())
			_new_touch[name] = pb
		var bits := pb[id]
		if bits == 0:
			bits = 4 | (1 if XQilinxing.touches(name, id) else 0) | (2 if XRimuru.touches(name, id) else 0) | (8 if XRaven.touches(name, id) else 0)
			_new_touch[name][id] = bits
		if bits != 4:
			if bits & 1 and XQilinxing.xiyou_save_on():
				out = XQilinxing.rec(name, id, out)
			if bits & 2 and XRimuru.xiyou_save_on():
				out = XRimuru.rec(name, id, out)
			if bits & 8 and XRaven.xiyou_mp_tune():
				out = XRaven.rec(name, id, out)
		return out
	if XQilinxing.touches(name, id) and XQilinxing.xiyou_save_on():
		out = XQilinxing.rec(name, id, out)
	if XRimuru.touches(name, id) and XRimuru.xiyou_save_on():
		out = XRimuru.rec(name, id, out)
	if XRaven.touches(name, id) and XRaven.xiyou_mp_tune():
		out = XRaven.rec(name, id, out)
	return out


static func system() -> Dictionary:
	return table("System")


static func plugin(name: String) -> Dictionary:
	return table("Plugins").get(name, {})


static func map(map_id: int) -> Dictionary:
	var key := "map:%d" % map_id
	if map_id == XRift.MAP and XRift.cache_stale():
		_tables.erase(key)  # 时空漩涡四阶与改版向导：模式或开关切换时大厅补丁要重做
	if map_id == XFestLobby.MAP_ID and XFestLobby.cache_stale():
		_tables.erase(key)  # 冠军庆典：活动状态变了（跨日期、开关）大厅补丁要重做
	if map_id == XHonghuangMonument.MAP_ID and XHonghuangMonument.cache_stale():
		_tables.erase(key)  # 洪荒碑：回退开关切换时大厅补丁要重做
	if map_id == XTianqiJinranPool.MAP and XTianqiJinranPool.cache_stale():
		_tables.erase(key)  # 法宝浸染黑池：存档或开关变了大厅补丁要重做（T603）
	if map_id == XTianqiWelfare.MAP and _tables.get(key) is Dictionary and XTianqiWelfare.cache_stale(_tables[key]):
		_tables.erase(key)
	if XTianqiWorkshop.is_workshop_map(map_id) and _tables.get(key) is Dictionary and XTianqiWorkshop.cache_stale(map_id, _tables[key]):
		_tables.erase(key)
	if map_id == XXmas.LOBBY_MAP_ID and XXmasRecords.lobby_cache_stale():
		_tables.erase(key)  # 圣诞活动大厅覆盖层：档模式、开关或活动阶段变了重做补丁（T796）
	if not _tables.has(key):
		_tables[key] = load_json("maps/Map%03d.json" % map_id)
		XTextFix.patch_map(map_id, _tables[key])  # 原版文字错（名字框、挑战符文等；开关见 XTextFix）
		XDeadContent.patch_map(map_id, _tables[key])  # 死内容做活（一护卍解 Map213；O-184）
		XRift.patch_map(map_id, _tables[key])  # 时空漩涡二阶段（Map004；O-312，开关 XRift.STAGE2）
		XImportedBalance.patch_map(map_id, _tables[key])  # 改版向导停用名单删掉已解放的苍龙、徐凤年（T411）
		XLobbyDebugNpc.patch_map(map_id, _tables[key])  # 大厅全图鉴 NPC 只留怪物图鉴（Kyo 11-12）
		XFestLobby.patch_map(map_id, _tables[key])  # 冠军庆典：大厅使者、报名处、奖杯、BGM（只在活动期间，O-466）
		XHonghuangMonument.patch_map(map_id, _tables[key])  # T460：西游大厅洪荒碑（EV82，开关 XHonghuangMonument.ENABLED）
		XTianqiGuardianGift.patch_map(map_id, _tables[key])  # 天启篇守层者去见面礼、首胜必给宝珠必开压箱底店（T236）
		XAbyssMerchant.patch_map(map_id, _tables[key])  # T621：53/107/110/113/175 首领事件补深渊商人 complete（开关 XAbyssMerchant.EXTRA_ROUTES）
		XTianqiAbyss.patch_map(map_id, _tables[key])  # T928：启封三张深渊图的显示名去掉多余的数字
		XTianqiOrbs.patch_map(map_id, _tables[key])  # 天启篇原作旧宝珠不再给：事件里给的换成同值宝珠残片（T518）
		XTianqiJinranPool.patch_map(map_id, _tables[key])  # 启封大厅黑池 EV83（T603，开关 XTianqiJinran.ENABLED）
		XTianqiWelfare.patch_map(map_id, _tables[key])
		XTianqiHall.patch_map(map_id, _tables[key])  # 启封塔门进 20 层不再拦路（T988，开关 XTianqiHall.FLOOR20_FREE）
		XTianqiWorkshop.patch_map(map_id, _tables[key])
		XXmasRecords.patch_lobby_map(map_id, _tables[key])  # 圣诞活动大厅覆盖层路由（T796，仅西游档且在活动可见阶段）
	return _tables[key] if _tables[key] != null else {}


static func img_path(folder: String, name: String) -> String:
	if folder == "characters":
		var pool_char := XTianqiJinranPool.sprite_path(name)
		if pool_char != "":
			return pool_char
		var xm_char := XXmasLobby.character_path(name)
		if xm_char != "":
			return xm_char
		var fk_char := XTianqiFukong.walk_path(name)  # T914 芙空／咩咩子行走图（仅启封角色记录用这两个名字）
		if fk_char != "":
			return fk_char
		var knight_char := XTianqiHorsemenArt.walk_path(name)  # T1015 四骑士行走图（仅启封 content/tianqi）
		if knight_char != "":
			return knight_char
	if folder == "faces":
		var fk_face := XTianqiFukong.face_path(name)  # T934 芙空／咩咩子专属头像（仅启封用这两个名字）
		if fk_face != "":
			return fk_face
	if folder == "sv_actors":
		var fk_sv := XTianqiFukong.battler_path(name)  # T934 芙空／咩咩子专属战斗图（进阶／修炼／开局／过场等按 battlerName 取图）
		if fk_sv != "":
			return fk_sv
	var guyu_art := XGuyu.art_path(folder, name)
	if guyu_art != "":
		return guyu_art
	var yunshang_art := XYunshang.art_path(folder, name)
	if yunshang_art != "":
		return yunshang_art
	# 宿傩新美术（XSukuna.ART）：行走、常态战斗、完全体逐帧在 content/sukuna/img/，优先于同步出的原版图
	if XSukuna.ART and name.trim_prefix("$").begins_with("Codex_Sukuna_"):
		var own_s := "res://content/sukuna/img/%s/%s.png" % [folder, name]
		if ResourceLoader.exists(own_s):
			return own_s
	# 米拉人形新美术（XMira.ART）：行走 $Codex_Mira_Walk_Final、战斗 Codex_Mira_SV_u2 在 content/mira/img/，优先于同步出的原版图
	if XMira.ART:
		if folder == "characters" and name in ["$BlackDragon_Mira", "$Codex_Mira_Walk_Final"]:
			var own_mw := "res://content/mira/img/characters/$Codex_Mira_Walk_Final.png"
			if ResourceLoader.exists(own_mw):
				return own_mw
		if folder == "sv_actors" and name in ["BlackDragon_Mira_SV", "Codex_Mira_SV_u2"]:
			var own_ms := "res://content/mira/img/sv_actors/Codex_Mira_SV_u2.png"
			if ResourceLoader.exists(own_ms):
				return own_ms
	# 米拉黑龙无剑 21 张（XMira.DRAGON_ART）：sv_actors/sv/UserSV_MiraDragon/UserSV_MiraDragon<动作>_<帧>（外观按「文件夹／名」两种切法取），content/mira/ 优先于同步出的带剑图
	if XMira.DRAGON_ART and (folder + "/" + name).begins_with("sv_actors/sv/UserSV_MiraDragon/UserSV_MiraDragon"):
		var own_d := "res://content/mira/img/%s/%s.png" % [folder, name]
		if ResourceLoader.exists(own_d):
			return own_d
	for ext in [".png", ".jpg"]:
		var p := "%simg/%s/%s%s" % [BASE, folder, name, ext]
		if ResourceLoader.exists(p):
			return p
	# 重制自带的新美术（不在原版里）：时空漩涡二阶段图在 content/rift/（XRift，见该目录 README）
	if folder == "characters" and name.begins_with("!Codex_Rift_"):
		var own := "res://content/rift/%s.png" % name
		if ResourceLoader.exists(own):
			return own
	# 天启篇五条悟（XGojo）：行走图、战斗图、头像在 content/gojo/
	if name.trim_prefix("$").begins_with("Codex_Gojo_"):
		var gojo := "res://content/gojo/%s.png" % name
		if ResourceLoader.exists(gojo):
			return gojo
	# 天启篇七印祭坛的首领新画（XTianqiQiyinArt）：content/tianqi/qiyin/battlers/Tianqi_Qiyin_*
	if folder == "sv_enemies":
		var fs := XFleeSpirit.battler_path(name)
		if fs != "":
			return fs
		var xm := XXmasTrial.battler_path(name)
		if xm != "":
			return xm
		var hm := XTianqiHorsemenArt.battler_path(name)
		if hm != "":
			return hm
		return XTianqiQiyinArt.battler_path(name)
	return ""


## 原版有几首 .ogg 其实是 MP3（如 bgm「fade to black」「Number One」，浏览器按内容播），转换器按内容存成 .mp3
static func audio_path(folder: String, name: String) -> String:
	for ext in [".ogg", ".mp3"]:
		var p := "%saudio/%s/%s%s" % [BASE, folder, name, ext]
		if ResourceLoader.exists(p):
			return p
	return ""
