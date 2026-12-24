class_name XDemonCrown
extends RefCounted
## 【cc·八戒·未经审查】成长装备期二b：魔冠「"头顶"」7940（installNativeDemonCrownRuntime，冻结 v0.28 main.js 第 151 行装载，在心钢、狂妄外层）。
## 参照 demon_crown_probe（tests/fixtures/demon_crown_oracle.json），专项 xiyou_demon_crown。
## - 成长 b（0～1000）存在独立账本 crown_progress_v1.json（存档目录旁，原版 StorageManager.localFileDirectoryPath()），整份写：先写临时文件再改名。
##   {version 1, profiles {编号: {revision, items {uid: {spec, bonus, removed}}, battles {b:序号: …}, worldDeaths {}}}, legacy {旧档身份: 编号}}。
##   存档只记本档编号 flags._codexCrownProfile、遭遇序号 _codexCrownEncounterSeq、战斗外死亡序号 _codexCrownWorldDeathSeq。
##   改账本一律走 transaction（复制、改本档那条、写盘、replay）：账本里每件按 uid 发到存档（已有就只盖成长）、removed 的移除。
##   所以读早先的档，成长、掉落、卖掉都照账本，不能回滚；同一遭遇序号重打不重掷（开战掷点记在账本），换了敌群／地图那一场不算。
## - 实例：名字、底名、说明、图标 290000、品质 12（备注里有 14／15 取大的）、成长行「成长：八项全属性＋N%」、八项 code21 特性 ×(1＋b/100)；
##   账本不可用时特性 1，提示一次（原版 fail）。
## - 胜利：开战时穿着、活着、在出战里，结束时仍活着、仍在出战、穿的还是这件、中途没换过装备的，b ＋ (1 − b/1000)；失败／逃跑不涨。
##   T548（Kyo 11-26 事项 79）：天启篇里只有 当前地图层 ≥ 已通主塔层 − 3 的战斗胜利才涨（XTianqiGrowth.crown_floor_ok，口径同三人的
##   floor_ok_facts、窗口单独配 floor_rule.crown_window）；层数不够时这一场照常结算（settled、掉落照旧），只是不涨、不减。西游档不判。
## - 死亡（addNewState 死亡）：战斗中按「角色:第几次:uid」、战斗外按世界序号各记一次，b 减半。
## - 掉落：Map162、敌群 539～542、不朽的未知战斗（XYunshangOrders.immortal_clear），开战掷一次，胜利且 <3% 发一件，提示「获得了"头顶"！」。
##   T622 西游档加 33 场保底（PITY，计数在账本本档那条 pity，见下）。
## - 得到数据库那件 7940（事件、商店）改由账本发；带 uid 的被直接失去（卖出、存仓库、分解）记 removed（O-696 T616 起存仓库不记，见 WAREHOUSE_KEEP）。按底子扣（事件）不记，原版独立物品留在
##   $dataArmors 里、重放找得到就不重发，重制用 flags._codexCrownKnown 记「本档建过的 uid」顶替。
## 编号：原版 crypto 16 字节，重制 Crypto 16 字节。开战掷点：原版 Math.random，重制取战斗规则流。
## 图标 290000 画整张 Codex_DemonCrown（icon_texture，XUI／大图标接）；说明行小数按 D.display 取整（desc_rows，RJO.HE.getDescParams 包装）；
## replay 后清战力缓存（CodexCombatPower.clearCache）。CodexZones.invalidate：五乘区不移植，不用做。

const ARMOR := 7940
const ICON := 290000
const LIMIT := 1000.0
const DROP_RATE := 0.03
const DROP_MAP := 162
const DROP_TROOPS := [539, 540, 541, 542]
## T622（D302 Kyo 11-28 事项 111「头顶也加保底」）：合格战斗（DROP_MAP、DROP_TROOPS、不朽通关）连续 PITY_COUNT 场胜利没出，这一场必出；
## 出了（含自然 3%）从 0 重算。只数＝1/DROP_RATE 取整＝33。计数放在本档账本那条 profiles[编号].pity（不新开账本、旧账本没这个键从 0 起）：
## 头顶的掉落本身记在账本里（读旧档照样在），计数要和它同一份走，否则读档计数回退、头顶留着就能 SL 反复刷保底；
## 同一遭遇序号重打不重计（只在这一行第一次结算时算，与掷点同口径）。仅西游档；PITY=false 不计不保底（已记的数留着）。
static var PITY := true
const PITY_COUNT := 33
const PITY_KEY := "pity"
const FILE := "crown_progress_v1.json"
const UID := "_codexCrownUid"
const BONUS := "_codexCrownBonus"
const PROFILE_FLAG := "_codexCrownProfile"
const SEQ_FLAG := "_codexCrownEncounterSeq"
const WORLD_FLAG := "_codexCrownWorldDeathSeq"
const KNOWN_FLAG := "_codexCrownKnown"
const NAME := "\"头顶\""
const DESCRIPTION := "神武\n欲加冕成王，必承其重"
const STORAGE_TEXT := "\"头顶\"成长记录暂不可用，请恢复对应成长记录后重开游戏"
const DROP_TEXT := "获得了\"头顶\"！"
const HINT_MARK := "※"  # T548 天启篇提示行的打头字（describe 重写说明时按它去掉旧行）

## O-458：账本压缩（Kyo 2026-11-14，存档与缓存清理 ②）：原版每场战斗在账本里留一行明细、永不删，开战、结算各整份重写一次，
## 长期穿着头顶挂机的档账本只增不减（每场约 157 字节）、每场两次整份读写。true（默认）：
## - 已结算的场次折进水位 battlesDone：序号小于水位、又没有明细行的，一律当「已结算、没人倒下」（读旧档重打同一场照样不涨、不重掷掉落）；
##   有人倒下过的场次留一行最小的 {settled, deaths}（重打时倒下过的那几次不再减半）；没结算的行原样留着。成长在 items[uid].bonus，不动。
## - 开战不写盘：这一场的行先留在内存（battle.row），结算时连同结果一次写进账本；中途有人倒下要记减半时提前写。
##   与原版的差别只有一种情况：开战后没人倒下就被杀进程——原版留下一行未结算（下次同一场沿用当时的掷点和穿戴），现在等于这一场没打过。
## false：不折叠、开战照写（原版写法）。已经折叠过的账本关掉开关后水位照认（不会因此能重刷），只是不再继续折。
## 账本 version 仍是 1：退回旧补丁也读得了（旧代码不认水位，折掉的场次读旧档重打会被当成新的一场）。
static var COMPACT := true
const DONE := "battlesDone"

## O-696（T616，玩家反馈 0.04.08「头顶存进仓库再取出就消失，读档也找不回」）：原版存仓库走 $gameParty.loseItem，被本包装当成「失去」
## 在账本里记 removed（同卖掉）；取出只放回背包、账本不改，下一次重放（存档、读档）按 removed 把它删掉。账本在存档外，读存仓库之前的档
## 同样被删。true（默认）：
## - 存进方桌仓库不算失去（XWarehouse.deposit 不再记账本）；重放也认仓库里的那件（成长照账本盖上，真失去的照样从仓库拿掉）。
## - 修复后真失去（卖出、分解、吞噬…）的 removed 带 lost 标记；修复前写下、没有标记的 removed 分不清是存过仓库还是真卖掉，读档或存档时
##   这件在本档（背包、身上、仓库）里就以存档为准保留并撤销 removed（Kyo／项目经理 11-28 定 A，同 O-472 云裳的先例：卖掉的钱随旧档一起
##   回滚，不算刷）；不在本档的照旧当失去。第一次撤销前把账本原样复制一份 FILE＋BACKUP_SUFFIX（只备一次，不覆盖）。
## false：照原版（存仓库记 removed、不看仓库、不写标记、不撤销）。
static var WAREHOUSE_KEEP := true
const LOST_MARK := "lost"
const BACKUP_SUFFIX := ".t616bak"
## 本进程撤销过 removed 的 uid（给专项和日志看）
static var healed: Array = []

## O-715（T745，D326 Kyo 12-08 拍板，仅西游档）：
## 1. 星级仓库跨档搬运「头顶」（方案 B）：存入记来源档（_codexCrownStarSrc），本档取回保留原 UID 与层数；
##    跨档（新档或别档）取出清掉旧 UID、层数归 0，后续存档／开战自动重签本档 UID；
##    仓库里已存的旧头顶（无来源记录）取出时，若 UID 在本档账本里算本档，否则按跨档归 0。
## 2. 已受影响老档里外档 UID 的孤儿头顶（UID 非空但不在本档账本 items 里）：读档／开战／存档时按实例当前层数
##    收编进本档账本（重签本档 UID，并记 adopted[old_uid]=new_uid 保证未存档反复读档不复制、不洗死亡减半）。
## 3. 跨设备导出／导入存档（XSaveTransfer）：导出西游档时附带本档账本（封存导出用 crownSealed 签名防篡改）；
##    导入时本机无该 profile 则还原；本机已有时只有来档是从本机当前这份接着打的（tip／anc，R1 P1-2）才整份换掉，
##    分叉或证明不了就保留本机账本（防重导旧导出、别的设备分叉包洗掉死亡减半、卖出、保底）；存档与账本同一笔写，失败整体退回（R1 P2-2）；
##    旧格式导出包（无附带账本）导入到缺该 profile 的设备时，由导入入口建空 profile 并交由孤儿收编恢复，不报错卡死。
##    R1：跨档取出收编的那件账本记 star，只认存档里的实物、不补发（P1-1）；取出后没存档又存回仓库按快照放回原件（P2-1）；
##    无来源旧件按显式编号／云裳别名／旧档原文身份认本档（P1-3），账本读不了时先不让取。
## false：回退到 T745 之前（星级仓库原样搬运、来源标记不动、_adopt 只收无 UID 旧件、导出导入不带账本）。天启篇恒不介入。
static var CROSS_SAVE_FIX := true
## O-715（T745，D326 方案 C1，仅西游档）：读档／开战时若本档 _codexCrownEncounterSeq 落后于账本已结算水位
## （且当前序号不是战斗中未结算残留行），自动对齐到已结算水位，解决备份档覆盖主档／读旧备份档后长期空转不涨层。
## 死亡减半、卖出移除、战斗中强退未结算行的防 SL 照旧。false：回到原版逐场追平。天启篇恒不介入。
static var SEQ_CATCHUP := true
const STAR_SRC_KEY := "_codexCrownStarSrc"
const ADOPTED_KEY := "adopted"
## T745 R1（小o 核查 P1-1）：跨档取出、还没收编的那件带这个标记；收编时账本那条记 STAR_ROW＝true。
## 这种条目只跟着存档里那件走：哪份存档里没有它（取出后没存档就读回旧档、存档失败后读档），重放不补发，原件由 O-222 退回仓库。
const STAR_IN_KEY := "_codexCrownStarIn"
const STAR_ROW := "star"
## T745 R1（P1-2）：账本分叉判定。每次改本档账本（transaction）换一个随机 tip；导出时把当时的 tip 记进 anc（祖先表，留最近 ANC_MAX 个）。
## 导入时本机已有同一档案：只有来档的 anc 里有本机当前的 tip（＝来档是从本机现在这份接着打的）才整份换成来档；
## 否则是分叉（本机导出后又打过、死过、卖过），保留本机账本不动，只导存档本身（层数照本机账本，不会借导入回到减半前）。
const TIP_KEY := "tip"
const ANC_KEY := "anc"
const ANC_MAX := 64
const STAR_BLOCK_TEXT := "\"头顶\"成长记录暂不可用，这件\"头顶\"先留在仓库里"

## T901（仅启封／天启篇）：true＝启封档的「头顶」完全不读写外部账本 crown_progress_v1，成长直接记在装备实例上、
## 遭遇序号／合格深渊掉落序号与 33 场保底计数记在本档 flags.tianqi.crown；合格深渊掉落按本档确定性随机流（orb_seed＋掉落序号＋地图＋敌群）掷点，
## 掉落序号只在打赢合格深渊时＋1（逃跑／战败／普通战斗／读档均不变），同档读档重打同一场结果一致、连续合格胜仗独立抽样；
## 星级仓库按西游／启封隔离头顶（先查本档 _codexCrownKnown／账本归属，隔开件留在仓库并提示），启封间跨档取出归 0，同档重复 UID 换新 UID 保留各自层数。
## false＝回退到 T901 之前（启封档照旧走外部账本、星级仓库不隔离）。
## 注意（P3-3）：若启封档在 TIANQI_LOCAL＝true 期间已于本档装备上积累新成长，将本开关关回 false 后，读档／重放会用外部账本的旧层数覆盖装备上的新成长。
static var TIANQI_LOCAL := true
## 测试钩子（仅启封档）：非负时替代合格深渊掉落确定性掷点（<0 为正常确定性随机流）
static var tq_roll_override := -1.0
const TQ_SECTION := "crown"
const TQ_STAR_TQ_KEY := "tq_crown_star_tq"
const TQ_STAR_SRC_KEY := "tq_crown_star_src"
## 玩家可见文字（待小A 文字审）：星级仓库跨模式取出头顶时的提示（P3-1 定稿）
const STAR_MODE_BLOCK_TEXT := "这件\"头顶\"与当前存档不相容，暂留仓库"

## 测试改路径；空则跟 XSave.dir()
static var path_override := ""
static var _loaded_path := "<unloaded>"
static var _ledger = null
static var _state_ref: WeakRef
static var _legacy := ""
static var storage_error := ""
static var error := ""
static var _mutating := false
## 本场：{key, ordinal, wears [{actor, uid, valid}], serial {角色号: 次数}, same, finished, row}；没有为 null。
## row＝开战时建好、还没写进账本的那一行（COMPACT）；已在账本里或是重打旧场次时为 null
static var battle = null


static func path() -> String:
	return XSaveSeal.resolve(path_override if path_override != "" else XSave.dir().path_join(FILE))  # 封存时 .ksv

static func uuid() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func _for(s: XState) -> void:
	if _state_ref == null or _state_ref.get_ref() != s:
		_state_ref = weakref(s)
		_legacy = ""
		storage_error = ""
		battle = null

static func _fail(text: String):
	error = text
	return null


# ---- 实例 ----
static func base_id(item) -> int:
	return int(item.get("base", item.get("id", 0))) if item is Dictionary and not item.is_empty() else 0

static func is_gear(item) -> bool:
	return item is Dictionary and not item.is_empty() and (base_id(item) == ARMOR or str(item.get("note", "")).to_lower().contains("<codexdemoncrown>"))

static func bonus(item) -> float:
	return clampf(float(item.get(BONUS, 0)) if item is Dictionary else 0.0, 0.0, LIMIT)

## D.next：b ＋ (1 − b/1000)
static func next(b: float) -> float:
	b = clampf(b, 0.0, LIMIT)
	return b + (1.0 - b / LIMIT)

## D.display：Math.round
static func display(v: float) -> String:
	return str(floori(v + 0.5))

## CodexQualityIcons demonCrownArt：图标 290000 画整张 img/system/Codex_DemonCrown（1254×1254），按格子大小平滑缩放
static var _icons := {}
static func icon_texture(size := 32) -> AtlasTexture:
	if not _icons.has(size):
		var p := XDB.img_path("system", "Codex_DemonCrown")
		if p == "":
			return null
		var img: Image = (load(p) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(size, size, Image.INTERPOLATE_LANCZOS)
		var a := AtlasTexture.new()  # XUI.icon_texture 要 AtlasTexture（大图标按 region 取）
		a.atlas = ImageTexture.create_from_image(img)
		a.region = Rect2(0, 0, size, size)
		_icons[size] = a
	return _icons[size]

## RJO.HE.getDescParams 包装：先 describe，算出的行里带小数的数字按 D.display 取整（XHelpCard.desc_params 调）
static func desc_rows(item: Dictionary, rows: Array) -> void:
	var dec := RegEx.create_from_string("[-+]?\\d+\\.\\d+")
	for r in rows:
		var t := str(r[0])
		var out := ""
		var at := 0
		for m in dec.search_all(t):
			out += t.substr(at, m.get_start() - at) + display(m.get_string().to_float())
			at = m.get_end()
		r[0] = out + t.substr(at)

static func gear(a) -> Dictionary:
	if a is XActor:
		for e in a.equip_list():
			if is_gear(e):
				return e
	return {}

## owned：背包与各角色身上的 7940 实例（去重）
static func owned(s: XState) -> Array:
	var out := []
	for e in s.gear:
		if is_gear(e) and base_id(e) == ARMOR:
			out.append(e)
	for a in s.actors.values():
		for e in a.raw_equip_list():
			if is_gear(e) and base_id(e) == ARMOR and not out.any(func(x): return is_same(x, e)):
				out.append(e)
	return out

## H.quality：12，备注里有 14／15 取大的
static func _quality(item: Dictionary) -> int:
	var q := 12
	for m in RegEx.create_from_string("(?i)<quality:\\s*(\\d+)>").search_all(str(item.get("note", ""))):
		if int(m.get_string(1)) in [14, 15]:
			q = maxi(q, int(m.get_string(1)))
	return q

## describe：名字、说明、图标、品质、八项倍率特性、成长行
static func describe(item: Dictionary) -> void:
	if not is_gear(item):
		return
	item.name = NAME
	item.baseName = NAME
	item.description = DESCRIPTION
	item.iconIndex = ICON
	var q := _quality(item)
	var note := RegEx.create_from_string("(?i)<(quality|ici):\\s*\\d+>").sub(str(item.get("note", "")), "", true)
	note += "\n<quality:%d>\n<ici:%d>\n" % [q, q]
	if not item.get("meta") is Dictionary:
		item.meta = {}
	item.meta.quality = str(q)
	item.meta.ici = str(q)
	var rate := 1.0 + XTianqiGear.crown_bonus(bonus(item)) / 100.0  # 天启篇八项加成夹上限（账本里的成长不截）
	var traits: Array = (item.get("traits", []) as Array).filter(func(t): return not bool(t.get("_codexCrown", false)))
	var err_zero := storage_error != "" and not _tq_local(XState.current)
	for n in range(8):
		traits.append({"code": 21, "dataId": n, "value": 1.0 if err_zero else rate, "_codexCrown": true})
	item.traits = traits
	note = RegEx.create_from_string("<pos=APs text=成长[：:]八项全属性[^>]*>\\s*").sub(note, "", true)
	note = RegEx.create_from_string("<pos=APs text=%s[^>]*>\\s*" % HINT_MARK).sub(note, "", true)
	var hint := XTianqiGrowth.crown_hint()  # T548：天启篇提示低层不涨（西游档空串，说明照旧）。同位置后插的在前，提示行写在成长行之前＝显示在它下面
	if hint != "":
		note += "\n<pos=APs text=%s%s size=18 color=rgba(200,200,200,1) line=false align=0>" % [HINT_MARK, hint]
	item.note = note + "\n<pos=APs text=成长：八项全属性＋%s%%%s size=18 color=rgba(255,255,255,1) line=false align=0>\n" % [display(XTianqiGear.crown_bonus(bonus(item))), XTianqiGear.cap_note("crown_bonus_pct", bonus(item))]


# ---- 账本文件 ----
static func load_ledger():
	var p := path()
	if p == _loaded_path and _ledger != null:
		return _ledger
	var next_l = {"version": 1, "profiles": {}, "legacy": {}}
	if FileAccess.file_exists(p):
		var r := XSaveSeal.read(p)  # 封存（D28）：校验失败不读、不覆盖（save_ledger 也拒写）
		if str(r.status) == "failed":
			return _fail("\"头顶\"成长记录" + XSaveSeal.FAIL_TEXT)
		var json := JSON.new()
		if json.parse(str(r.text)) != OK or not json.data is Dictionary:
			return _fail("\"头顶\"成长记录损坏或版本不兼容")
		next_l = json.data
		if int(next_l.get("version", 0)) != 1 or not next_l.get("profiles") is Dictionary:
			return _fail("\"头顶\"成长记录损坏或版本不兼容")
	if not next_l.get("legacy") is Dictionary:
		next_l.legacy = {}
	_ledger = next_l
	_loaded_path = path()
	return _ledger

static func save_ledger(n: Dictionary) -> bool:
	# Codex 审查第 2 项：原来 store_string／close 不查写没写完整，截断的文件照样换上去；现在写不完整就不替换、返回 false
	#（调用方的扣材料都在写成之后的重放里，失败就不扣），替换前留一份上一版 .bak（XSave.write_text_safely）
	if not XSave.write_text_safely(path(), JSON.stringify(n)):
		_fail("\"头顶\"成长记录无法写入")
		return false
	_ledger = n
	_loaded_path = path()
	return true

## 注意：别从外面写 XDemonCrown.reload()——那会调到引擎的 Script.reload，把本类所有静态变量（路径覆盖、开关）清回默认。
## 要丢掉内存里的账本、下次重读文件，用 forget_ledger()。
static func reload() -> void:
	forget_ledger()

static func forget_ledger() -> void:
	_ledger = null
	_loaded_path = "<unloaded>"

## profile()：本档那条；没有编号就新建（云裳编号或旧档身份对上已有的）。编号在、账本里没有＝记录缺失
static func profile(s: XState):
	_for(s)
	var l = load_ledger()
	if l == null:
		return null
	var id := str(s.flags.get(PROFILE_FLAG, ""))
	if id != "" and not (l.profiles as Dictionary).has(id):
		return _fail("此存档的\"头顶\"成长记录缺失")
	if id == "":
		var key := ("yun:" + str(s.flags.get(XYunshangOrders.PROFILE_FLAG))) if str(s.flags.get(XYunshangOrders.PROFILE_FLAG, "")) != "" else _legacy
		id = str(l.legacy.get(key, "")) if key != "" else ""
		if id == "" or not (l.profiles as Dictionary).has(id):
			id = uuid()
			var n: Dictionary = l.duplicate(true)
			n.profiles[id] = {"revision": 0, "items": {}, "battles": {}, "worldDeaths": {}}
			if key != "":
				n.legacy[key] = id
			if not save_ledger(n):
				return null
		s.flags[PROFILE_FLAG] = id
	return _ledger.profiles[id]

## D.record：本档那条的副本（null＝不可用；启封本地模式不走外部账本，返回 null）
static func record(s: XState):
	if _tq_local(s):
		return null
	var p = profile(s)
	return p.duplicate(true) if p != null else null


# ---- 重放 ----
static func _find(s: XState, uid: String) -> Dictionary:
	for e in owned(s):
		if str(e.get(UID, "")) == uid:
			return e
	if WAREHOUSE_KEEP:
		for e in stored(s):
			if str(e.get(UID, "")) == uid:
				return e
	return {}

## 方桌仓库（XState.warehouses）里的 7940 实例（O-696 T616）
static func stored(s: XState) -> Array:
	var out := []
	for w in s.warehouses.values():
		if not w is Dictionary or not w.get("items") is Dictionary:
			continue
		for cat in w.items:
			for e in w.items[cat]:
				if is_gear(e) and base_id(e) == ARMOR:
					out.append(e)
	return out

## 修复前写下的 removed（没有 lost 标记）：分不清存过仓库还是真失去（O-696 T616）
static func _legacy_removed(r) -> bool:
	return r is Dictionary and bool(r.get("removed", false)) and not r.has(LOST_MARK)

## 账本原样备份一次（不覆盖已有的备份）；没有账本文件不用备
static func backup_once() -> void:
	var p := path()
	var b := p + BACKUP_SUFFIX
	if FileAccess.file_exists(p) and not FileAccess.file_exists(b):
		var err := DirAccess.copy_absolute(p, b)
		if err != OK:
			push_warning("\"头顶\"成长记录备份失败：%s" % error_string(err))

## 修复前的 removed 指向本档里还在的那件（背包、身上、仓库）：以存档为准撤销 removed（O-696 T616，口径 A）
static func _heal(s: XState) -> bool:
	if not WAREHOUSE_KEEP:
		return true
	var p = profile(s)
	if p == null:
		return false
	var list := []
	for uid in p.items:
		if _legacy_removed(p.items[uid]) and not _find(s, str(uid)).is_empty():
			list.append(str(uid))
	if list.is_empty():
		return true
	backup_once()
	print("\"头顶\"成长记录：修复前存仓库误记的失去 %d 件，这份存档里还在，撤销 removed（%s）" % [list.size(), ", ".join(list)])
	healed.append_array(list)
	return transaction(s, func(n):
		for uid in list:
			n.items[uid].removed = false)

static func _known(s: XState) -> Array:
	if not s.flags.get(KNOWN_FLAG) is Array:
		s.flags[KNOWN_FLAG] = []
	return s.flags[KNOWN_FLAG]

static func _remove(s: XState, item: Dictionary) -> void:
	for a in s.actors.values():
		for slot in range(a.equips.size()):
			if a.equips[slot] is Dictionary and is_same(a.equips[slot], item):
				if not XEquipment.change(s, a, slot, null):
					a.equips[slot] = null
					a.refresh_passive()
	var i := s.gear.find_custom(func(e): return is_same(e, item))
	if i >= 0:
		s.gear.remove_at(i)
	if WAREHOUSE_KEEP:  # O-696 T616：真失去的那件在仓库里（读失去之前的档）也拿掉
		for w in s.warehouses.values():
			if not w is Dictionary or not w.get("items") is Dictionary:
				continue
			for cat in w.items:
				var k: int = (w.items[cat] as Array).find_custom(func(e): return is_same(e, item))
				if k >= 0:
					w.items[cat].remove_at(k)
					w.currentCapacity = maxi(0, int(w.get("currentCapacity", 0)) - 1)

## grantSpec：同一 uid 已有就只盖成长；本档建过（_codexCrownKnown）但已不在队伍里的不重发
static func _grant(s: XState, r: Dictionary, uid: String) -> void:
	var item := _find(s, uid)
	if item.is_empty():
		if _known(s).has(uid):
			return
		if CROSS_SAVE_FIX and bool(r.get(STAR_ROW, false)):
			return  # T745 R1（P1-1）：星级仓库跨档取出收编的那件只认存档里的实物，不补发（没存档就读档时原件由 O-222 退回仓库）
		item = (r.spec as Dictionary).duplicate(true)
		item.erase("instanceId")
		XTianqiSave.strip_on_copy(item)  # 天启篇随机身份、随机计数等不随复制品走（GEAR_KEYS copy=false）
		item[UID] = uid
		s.register_gear(item)
		s.gear.append(item)
		_known(s).append(uid)
	item[BONUS] = float(r.bonus)
	describe(item)

static func replay(s: XState) -> bool:
	var p = profile(s)
	if p == null:
		return false
	_mutating = true
	for uid in p.items:
		var r: Dictionary = p.items[uid]
		if bool(r.get("removed", false)):
			if WAREHOUSE_KEEP and _legacy_removed(r):
				continue  # O-696 T616：修复前的 removed 以存档为准（在本档的由 _heal 撤销，不在的本来就没有可删的）
			var it := _find(s, str(uid))
			if not it.is_empty():
				_remove(s, it)
			continue
		_grant(s, r, str(uid))
	for a in s.actors.values():
		if not gear(a).is_empty():
			a.refresh_passive()
			a.param_mark_dirty()  # CodexZones.invalidate：五乘区不移植（O-044／O-050），没有要清的
	XPower.clear_cache()  # CodexCombatPower.clearCache
	_mutating = false
	return true

static func transaction(s: XState, fn: Callable) -> bool:
	if profile(s) == null:
		return false
	var n: Dictionary = _ledger.duplicate(true)
	var p: Dictionary = n.profiles[str(s.flags[PROFILE_FLAG])]
	if COMPACT:
		for q in n.profiles.values():  # 之前结算好的场次折进水位（这次 fn 刚结算的那行留到下次，finish 还要读它的掉落）
			if q is Dictionary:
				fold(q)
	fn.call(p)
	p.revision = int(p.get("revision", 0)) + 1
	if _xiyou_fix(s):
		p[TIP_KEY] = uuid()  # T745 R1（P1-2）：本档账本变了，之前导出时记下的 tip 不再等于现在
	return save_ledger(n) and replay(s)

## 把一条档案里已结算的场次折进水位。水位＝从 0 起连续有过行的序号个数（碰到没有行的序号停，不把没打过的序号算进去）；
## 水位以下：已结算、没人倒下的行删掉，已结算、有人倒下过的只留 {settled, deaths}，没结算的原样留着（有行的以行为准）。返回折了几行
static func fold(p: Dictionary) -> int:
	if not p.get("battles") is Dictionary:
		return 0
	var battles: Dictionary = p.battles
	var done := int(p.get(DONE, 0))
	while battles.has("b:%d" % done):
		done += 1
	var folded := 0
	for key in battles.keys():
		var r = battles[key]
		if int(str(key).trim_prefix("b:")) >= done or not r is Dictionary or not bool(r.get("settled", false)):
			continue
		var deaths = r.get("deaths", {})
		if not deaths is Dictionary or deaths.is_empty():
			battles.erase(key)
			folded += 1
		elif r.size() > 2:
			battles[key] = {"settled": true, "deaths": deaths}
			folded += 1
	if done > 0:
		p[DONE] = done
	return folded

static func _has_row(p: Dictionary, key: String) -> bool:
	return (p.battles as Dictionary).has(key) or int(key.trim_prefix("b:")) < int(p.get(DONE, 0))

## 账本里这一场的记录；折掉的＝已结算、没人倒下
static func _row(p: Dictionary, key: String) -> Dictionary:
	if (p.battles as Dictionary).has(key):
		return p.battles[key]
	return {"settled": true, "deaths": {}}

## 本场那一行在写进账本的副本 n 里的样子：还没写的（battle.row）这时放进去，折掉的补一行最小的
static func _materialize(n: Dictionary, b: Dictionary) -> Dictionary:
	if not (n.battles as Dictionary).has(b.key):
		n.battles[b.key] = (b.row as Dictionary).duplicate(true) if b.get("row") != null else {"settled": true, "deaths": {}}
	return n.battles[b.key]


## safely／fail：出错记下、提示一次，已有的魔冠倍率退回 1
static func _safely(s: XState, fn: Callable) -> bool:
	_for(s)
	if storage_error != "":
		return false
	error = ""
	var ok := bool(fn.call())
	if not ok and error != "":
		storage_error = error
		XToast.show_text(STORAGE_TEXT)
		for e in owned(s):
			describe(e)
		for a in s.actors.values():
			if not gear(a).is_empty():
				a.refresh_passive()
				a.param_mark_dirty()
	return ok

static func _spec(s: XState) -> Dictionary:
	var it := XGear.create("armor", ARMOR, s)
	it.erase("instanceId")
	it[BONUS] = 0.0
	describe(it)
	return it

static func _xiyou_fix(s: XState) -> bool:
	return CROSS_SAVE_FIX and s != null and not XTianqi.active(s)

static func _tq_local(s: XState) -> bool:
	return TIANQI_LOCAL and s != null and XTianqi.active(s)

## XTianqiSave._fill 回调：补齐 flags.tianqi.crown 分区默认键
static func fill_tq_section(d: Dictionary) -> void:
	if not d.has("seq"):
		d["seq"] = 0
	if not d.has("drop_seq"):
		d["drop_seq"] = 0
	if not d.has("pity"):
		d["pity"] = 0

static func _tq_sec(s: XState) -> Dictionary:
	return XTianqiSave.section(s, TQ_SECTION)

static func _tq_peek_sec(s: XState) -> Dictionary:
	var sec = XTianqiSave.peek(s, TQ_SECTION)
	return sec if sec is Dictionary else {}

static func _tq_seq(s: XState) -> int:
	var sec := _tq_peek_sec(s)
	return maxi(int(sec.get("seq", 0)), int(s.flags.get(SEQ_FLAG, 0)))

static func _tq_set_seq(s: XState, v: int) -> void:
	var val := maxi(0, v)
	_tq_sec(s)["seq"] = val
	s.flags[SEQ_FLAG] = val

static func _tq_drop_seq(s: XState) -> int:
	return maxi(0, int(_tq_peek_sec(s).get("drop_seq", 0)))

static func _tq_set_drop_seq(s: XState, v: int) -> void:
	_tq_sec(s)["drop_seq"] = maxi(0, v)

static func _tq_pity(s: XState) -> int:
	return maxi(0, int(_tq_peek_sec(s).get("pity", 0)))

static func _tq_set_pity(s: XState, v: int) -> void:
	_tq_sec(s)["pity"] = maxi(0, v)

## 只读查 UID 是否在本档 _codexCrownKnown 名单里（不建新数组）
static func _known_in_save(s: XState, uid: String) -> bool:
	if s == null or uid == "":
		return false
	var arr = s.flags.get(KNOWN_FLAG)
	return arr is Array and arr.has(uid)

static func _note_known(s: XState, uid: String) -> void:
	if s == null or uid == "":
		return
	var k := _known(s)
	if not k.has(uid):
		k.append(uid)

## T901 启封档合格深渊掉落确定性掷点：
## 种子只由本档 orb_seed ＋ 合格深渊获胜序号 drop_ordinal（仅打赢合格深渊时＋1）经 SHA-256 派生，不带敌群号（P2-4），
## 同档读档、换到不同敌群（539～542）、逃跑、战败、先打普通仗后再打同一场合格深渊，drop_ordinal 不变，掷点结果完全一致（防 SL）；
## 连续打赢两场合格深渊因 drop_ordinal 递增（k → k+1）经 SHA-256 雪崩效应派生独立种子，不会连出相同结果。
static func tq_drop_roll(s: XState, drop_ordinal: int, _troop := 0) -> float:
	if tq_roll_override >= 0.0:
		return tq_roll_override
	var base_hex := XRandomStream.hex64(int(s.orb_seed))
	var key := "tianqi_demon_crown_drop|%d" % drop_ordinal
	var derived := XRandomStream.derive(base_hex, key)
	return XRandomStream.create(derived, "tianqi_demon_crown").next_float("drop")

static func _tq_all_crowns(s: XState) -> Array:
	var out := owned(s)
	for e in stored(s):
		if not out.any(func(x): return is_same(x, e)):
			out.append(e)
	return out

static func _tq_has_other_uid(s: XState, uid: String, exclude = null) -> bool:
	if uid == "":
		return false
	for e in _tq_all_crowns(s):
		if (exclude == null or not is_same(e, exclude)) and str(e.get(UID, "")) == uid:
			return true
	return false

static func _tq_create_item(s: XState) -> Dictionary:
	var item := _spec(s)
	var uid := uuid()
	item[UID] = uid
	_note_known(s, uid)
	s.register_gear(item)
	s.gear.append(item)
	describe(item)
	return item

static func _tq_sync_all(s: XState) -> void:
	var seen := {}
	for e in _tq_all_crowns(s):
		e.erase(STAR_SRC_KEY)
		e.erase(TQ_STAR_SRC_KEY)
		e.erase(TQ_STAR_TQ_KEY)
		e.erase(STAR_IN_KEY)
		var u := str(e.get(UID, ""))
		if u == "" or seen.has(u):
			u = uuid()
			while seen.has(u):
				u = uuid()
			e[UID] = u
		seen[u] = true
		_note_known(s, u)
		describe(e)
	for a in s.actors.values():
		if not gear(a).is_empty():
			a.refresh_passive()
			a.param_mark_dirty()
	var seq := _tq_seq(s)
	if seq > 0 or not _tq_peek_sec(s).is_empty():
		_tq_set_seq(s, seq)

## 星级仓库里这件头顶是否属于启封（天启篇）模式：
## - 有显式 TQ_STAR_TQ_KEY 时直接认它；
## - 无归属标记的旧件：带西游来源键 STAR_SRC_KEY 算西游件；否则带天启随机／词条／来源键算启封件，其余算西游件。
static func is_tianqi_crown(rec) -> bool:
	if not is_gear(rec):
		return false
	if rec.has(TQ_STAR_TQ_KEY):
		return bool(rec.get(TQ_STAR_TQ_KEY, false))
	if rec.has(STAR_SRC_KEY):
		return false
	return XTianqiRandom.has_seed_id(rec) or rec.has("tq_rng_n") or rec.has("tianqi_affixes") or rec.has(TQ_STAR_SRC_KEY)

static func _all_crowns(s: XState) -> Array:
	var out := owned(s)
	if _xiyou_fix(s) and WAREHOUSE_KEEP:
		for e in stored(s):
			if not out.any(func(x): return is_same(x, e)):
				out.append(e)
	return out

## adopt：没有 uid 的魔冠（旧档、跨档星级仓库取出）收进账本，成长照实例上的；
## T745（D326，仅西游档）：外档 UID 的孤儿件（uid 非空但不在本档账本 items 里）同样按当前层数收编并重签本档 uid，
## 并在账本 profiles[id].adopted 记 old_uid → new_uid，保证未存档重读旧档不重复发件、不洗掉死亡减半。
static func _adopt(s: XState) -> bool:
	if not _xiyou_fix(s):
		var list := owned(s).filter(func(e): return str(e.get(UID, "")) == "")
		if list.is_empty():
			return true
		return transaction(s, func(p):
			for e in list:
				var uid := uuid()
				e[UID] = uid
				_known(s).append(uid)
				var spec: Dictionary = e.duplicate(true)
				spec.erase("instanceId")
				p.items[uid] = {"spec": spec, "bonus": bonus(e), "removed": false})
	var all := _all_crowns(s)
	if all.is_empty():
		return true
	var p = profile(s)
	if p == null:
		return false
	var items: Dictionary = p.items
	var adopted_map: Dictionary = p.get(ADOPTED_KEY, {}) if p.get(ADOPTED_KEY) is Dictionary else {}
	var to_create := []
	var seen_old := {}
	var rebound := false
	for e in all:
		e.erase(STAR_SRC_KEY)
		var u := str(e.get(UID, ""))
		if u != "" and items.has(u):
			e.erase(STAR_IN_KEY)
			continue
		if u == "":
			to_create.append({"item": e, "old_key": "", "old_uid": "", "star": e.has(STAR_IN_KEY)})
			e.erase(STAR_IN_KEY)
			continue
		var cnt := int(seen_old.get(u, 0))
		seen_old[u] = cnt + 1
		var key := u if cnt == 0 else "%s#%d" % [u, cnt + 1]
		var mapped := str(adopted_map.get(key, ""))
		if mapped != "" and items.has(mapped):
			e[UID] = mapped
			var k := _known(s)
			k.erase(u)
			if not k.has(mapped):
				k.append(mapped)
			rebound = true
		else:
			to_create.append({"item": e, "old_key": key, "old_uid": u, "star": e.has(STAR_IN_KEY)})
			e.erase(STAR_IN_KEY)
	if to_create.is_empty():
		return true if not rebound else replay(s)
	return transaction(s, func(n):
		if not n.get(ADOPTED_KEY) is Dictionary:
			n[ADOPTED_KEY] = {}
		var k := _known(s)
		for entry in to_create:
			var e: Dictionary = entry.item
			var old_uid := str(entry.old_uid)
			var old_key := str(entry.old_key)
			var uid := uuid()
			e[UID] = uid
			if old_uid != "":
				k.erase(old_uid)
			if not k.has(uid):
				k.append(uid)
			var b := bonus(e)
			var spec: Dictionary = e.duplicate(true)
			spec.erase("instanceId")
			spec.erase("whToken")
			spec[BONUS] = b
			describe(spec)
			n.items[uid] = {"spec": spec, "bonus": b, "removed": false}
			if bool(entry.get("star", false)):
				n.items[uid][STAR_ROW] = true
			if old_key != "":
				n[ADOPTED_KEY][old_key] = uid)

## 本档还没碰过账本、身上也没有魔冠：不用建（新局不平白写盘；原版 setupNewGame 就建）
static func _idle(s: XState) -> bool:
	if str(s.flags.get(PROFILE_FLAG, "")) != "" or not owned(s).is_empty():
		return false
	return not (_xiyou_fix(s) and WAREHOUSE_KEEP and not stored(s).is_empty())


# ---- 接线 ----
## gainItem 包装：得到数据库那件改由账本发（启封本地模式直接本档造件，不碰外部账本），返回发了几件
static func grant(s: XState, amount: int) -> int:
	if _tq_local(s):
		var local_got := 0
		for i in range(amount):
			_tq_create_item(s)
			local_got += 1
		if local_got > 0:
			XPower.clear_cache()
		return local_got
	var got := 0
	for i in range(amount):
		var uid := uuid()
		if _safely(s, func(): return transaction(s, func(p): p.items[uid] = {"spec": _spec(s), "bonus": 0.0, "removed": false})):
			got += 1
	return got

static func mutating() -> bool:
	return _mutating

## gainItem 包装：带 uid 的被直接失去，记 removed（重放时移除）；成功返回 true（启封本地模式不写外部账本，返回 false 交由 XState.lose_gear 移除）
static func lost(s: XState, item: Dictionary) -> bool:
	if _tq_local(s):
		return false
	var uid := str(item.get(UID, ""))
	if _mutating or uid == "":
		return false
	return _safely(s, func(): return transaction(s, func(p):
		if (p.items as Dictionary).has(uid):
			p.items[uid].removed = true
			if WAREHOUSE_KEEP:
				p.items[uid][LOST_MARK] = true))  # O-696 T616：修复后的真失去，读更早的档照旧移除

## startBattle 包装（原 startBattle 之前）：收编、记穿着的人；掉落战斗或有人穿着才建这一场的账（roll 只在新建且是掉落战斗时调）
static func begin(s: XState, troop: int, roll: Callable, logic = null) -> void:
	_for(s)
	battle = null
	if s == null:
		return
	if _tq_local(s):
		var eligible_local := _drop_battle(s, troop)
		var crowns_local := _tq_all_crowns(s)
		if crowns_local.is_empty() and not eligible_local:
			return
		_tq_sync_all(s)
		var wears_local := []
		for a in s.battle_members():
			var g := gear(a)
			if a.is_alive() and not g.is_empty() and str(g.get(UID, "")) != "":
				wears_local.append({"actor": int(a.actor_id), "uid": str(g[UID]), "valid": true})
		if wears_local.is_empty() and not eligible_local:
			return
		var ordinal_local := _tq_seq(s)
		var drop_ordinal_local := _tq_drop_seq(s)
		var roll_local = tq_drop_roll(s, drop_ordinal_local, troop) if eligible_local else null
		battle = {"local": true, "key": "b:%d" % ordinal_local, "ordinal": ordinal_local, "drop_ordinal": drop_ordinal_local,
			"troop": troop, "map": s.map_id, "eligible": eligible_local, "roll": roll_local, "wears": wears_local,
			"serial": {}, "same": true, "finished": false, "row": null, "floor": XTianqiGrowth.crown_facts(s, logic) if logic != null else null}
		return
	if storage_error != "":
		return
	if _idle(s) and not _drop_battle(s, troop):
		return
	_safely(s, func():
		if not _adopt(s):
			return false
		var wears := []
		for a in s.battle_members():
			var g := gear(a)
			if a.is_alive() and not g.is_empty() and str(g.get(UID, "")) != "":
				wears.append({"actor": int(a.actor_id), "uid": str(g[UID])})
		var eligible := _drop_battle(s, troop)
		if wears.is_empty() and not eligible:
			return true
		_catchup_seq(s)
		var ordinal := int(s.flags.get(SEQ_FLAG, 0))
		var key := "b:%d" % ordinal
		var p = profile(s)
		if p == null:
			return false
		var pending = null
		if not _has_row(p, key):
			var row := {"troop": troop, "map": s.map_id, "eligible": eligible, "roll": float(roll.call()) if eligible else null, "wears": wears, "deaths": {}, "settled": false}
			if COMPACT:
				pending = row  # 先不写盘：结算（或中途有人倒下）时一起写
			elif not transaction(s, func(n): n.battles[key] = row):
				return false
		var r: Dictionary = pending if pending != null else _row(profile(s), key)
		var list := []
		for x in wears:
			list.append({"actor": x.actor, "uid": x.uid, "valid": (r.get("wears", []) as Array).any(func(y): return int(y.actor) == x.actor and str(y.uid) == x.uid)})
		battle = {"key": key, "ordinal": ordinal, "wears": list, "serial": {}, "same": int(r.get("map", -1)) == s.map_id and int(r.get("troop", -1)) == troop, "finished": false, "row": pending, "floor": XTianqiGrowth.crown_facts(s, logic) if logic != null else null}  # T548 返修 P1-1：开战取层数事实（结算时四骑士／七印标记已清）
		return true)

static func pity_on(s: XState) -> bool:
	return PITY and s != null and (not XTianqi.active(s) or TIANQI_LOCAL)

## 本档保底计数（启封本地模式读 flags.tianqi.crown.pity；西游档读账本 pity；不可用或没有＝0）
static func pity_of(s: XState) -> int:
	if _tq_local(s):
		return _tq_pity(s)
	var p = profile(s)
	return int(p.get(PITY_KEY, 0)) if p is Dictionary else 0

static func _drop_battle(s: XState, troop: int) -> bool:
	return s.map_id == DROP_MAP and troop in DROP_TROOPS and XYunshangOrders.immortal_clear(s, troop)

## endBattle 包装（原 endBattle 之后，最外层）：结算这一场
static func finish(s: XState, result: int) -> void:
	var b = battle
	if b == null or b.finished:
		return
	b.finished = true
	if bool(b.get("local", false)):
		if s != null:
			var members := s.battle_members()
			var grow := result == 0 and XTianqiGrowth.crown_floor_ok_snap(s, b.get("floor"), XRaceBattle.active_logic())
			var dirty := false
			if grow:
				for x in (b.wears as Array):
					var a: XActor = s.actors.get(int(x.actor))
					if bool(x.valid) and a != null and a.is_alive() and members.has(a):
						var g := gear(a)
						if not g.is_empty() and str(g.get(UID, "")) == str(x.uid):
							g[BONUS] = next(bonus(g))
							describe(g)
							a.refresh_passive()
							a.param_mark_dirty()
							dirty = true
			if result == 0 and bool(b.get("eligible", false)):
				var hit := float(b.get("roll", 1.0)) < DROP_RATE
				var by_pity := false
				if pity_on(s):
					var c := _tq_pity(s) + (0 if hit else 1)
					if not hit and c >= PITY_COUNT:
						hit = true
						by_pity = true
					_tq_set_pity(s, 0 if hit else c)
					if XTestMode.enabled():
						print("[XTestMode] T901 启封头顶保底：计数 %d%s" % [_tq_pity(s), "（保底发出）" if by_pity else ("（自然掉，重算）" if hit else "")])
				if hit:
					_tq_create_item(s)
					dirty = true
					XToast.show_text(DROP_TEXT)
				_tq_set_drop_seq(s, int(b.get("drop_ordinal", 0)) + 1)  # P2-2：掉落序号仅在打赢合格深渊时＋1
			if dirty:
				XPower.clear_cache()
			_tq_set_seq(s, int(b.ordinal) + 1)
		battle = null
		return
	_safely(s, func():
		var p = profile(s)
		if p == null:
			return false
		if b.get("row") == null and not _has_row(p, b.key):
			return _fail("战斗成长记录缺失") != null
		if b.get("row") != null or not bool(_row(p, b.key).settled):
			var members := s.battle_members()
			var winners := (b.wears as Array).filter(func(x):
				var a: XActor = s.actors.get(int(x.actor))
				return bool(x.valid) and a != null and a.is_alive() and members.has(a) and str(gear(a).get(UID, "")) == str(x.uid))
			var grow := result == 0 and XTianqiGrowth.crown_floor_ok_snap(s, b.get("floor"), XRaceBattle.active_logic())  # T548：天启篇低层不涨（西游档恒 true）；按开战快照判
			var ok := transaction(s, func(n):
				var r: Dictionary = _materialize(n, b)
				r.settled = true
				r.result = result
				if result != 0 or not bool(b.same):
					return
				for x in (winners if grow else []):
					var g = n.items.get(str(x.uid))
					if g != null and not bool(g.get("removed", false)):
						g.bonus = next(float(g.bonus))
				var hit := bool(r.eligible) and float(r.roll) < DROP_RATE
				if bool(r.eligible) and pity_on(s):  # T622：33 场保底（计数在本档账本 pity，与掷点、发货同一次写盘）
					var c := int(n.get(PITY_KEY, 0)) + (0 if hit else 1)
					if not hit and c >= PITY_COUNT:
						hit = true
						r[PITY_KEY] = true
					n[PITY_KEY] = 0 if hit else c
					if XTestMode.enabled():
						print("[XTestMode] T622 头顶保底：计数 %d%s" % [int(n[PITY_KEY]), "（保底发出）" if r.has(PITY_KEY) else ("（自然掉，重算）" if hit else "")])
				if hit:
					r.dropUid = uuid()
					n.items[r.dropUid] = {"spec": _spec(s), "bonus": 0.0, "removed": false})
			if not ok:
				return false
			b["row"] = null
			if result == 0 and str(_row(profile(s), b.key).get("dropUid", "")) != "":
				XToast.show_text(DROP_TEXT)
		s.flags[SEQ_FLAG] = int(b.ordinal) + 1
		return true)
	battle = null

## addNewState 包装：穿着的人新倒下，b 减半（启封本地模式直接改装备实例，不碰外部账本；西游档按人按次／世界序号写账本）
static func on_death(s: XState, a) -> void:
	if _mutating or s == null or not (a is XActor) or not is_same(s.actors.get(a.actor_id), a):
		return
	if _tq_local(s):
		var g_local := gear(a)
		if g_local.is_empty():
			return
		g_local[BONUS] = bonus(g_local) * 0.5
		describe(g_local)
		a.refresh_passive()
		a.param_mark_dirty()
		XPower.clear_cache()
		return
	if storage_error != "":
		return
	var g := gear(a)
	var uid := str(g.get(UID, ""))
	if uid == "":
		return
	_safely(s, func():
		var id := int(a.actor_id)
		if battle != null:
			var serial := int(battle.serial.get(id, 0)) + 1
			battle.serial[id] = serial
			var key := "%d:%d:%s" % [id, serial, uid]
			var p = profile(s)
			if p == null:
				return false
			var now: Dictionary = battle.row if battle.get("row") != null else _row(p, battle.key)
			if (now.get("deaths", {}) as Dictionary).has(key):
				return true
			var b: Dictionary = battle
			var done := transaction(s, func(n):
				_materialize(n, b).deaths[key] = true
				var r = n.items.get(uid)
				if r != null and not bool(r.get("removed", false)):
					r.bonus = float(r.bonus) * 0.5)
			if done:
				b["row"] = null  # 这一行已经在账本里了
			return done
		var serial := int(s.flags.get(WORLD_FLAG, 0))
		var key := "w:%d:%d:%s" % [serial, id, uid]
		s.flags[WORLD_FLAG] = serial + 1
		var p = profile(s)
		if p == null:
			return false
		if (p.worldDeaths as Dictionary).has(key):
			return true
		return transaction(s, func(n):
			n.worldDeaths[key] = true
			var r = n.items.get(uid)
			if r != null and not bool(r.get("removed", false)):
				r.bonus = float(r.bonus) * 0.5))

## changeEquip／forceChangeEquip／discardEquip 包装：战斗中换掉了开战穿的那件，这一场不再算
static func equip_changed(a) -> void:
	if battle == null or not (a is XActor):
		return
	var uid := str(gear(a).get(UID, ""))
	for x in battle.wears:
		if int(x.actor) == int(a.actor_id) and str(x.uid) != uid:
			x.valid = false

## makeSaveContents 包装：收编、重放（启封本地模式只同步本档内存，绝不碰外部账本）
static func before_save(s: XState) -> void:
	if _mutating or s == null:
		return
	if _tq_local(s):
		_for(s)
		_tq_sync_all(s)
		return
	if _idle(s):
		return
	_for(s)
	_safely(s, func(): return _heal(s) and _adopt(s) and replay(s))

## extractSaveContents 包装：记旧档身份，收编、重放（启封本地模式只刷新本档实例，绝不碰外部账本）
static func after_load(s: XState, identity: String) -> void:
	_for(s)
	_legacy = identity
	error = ""
	battle = null
	if _tq_local(s):
		storage_error = ""
		_tq_sync_all(s)
		return
	if _idle(s):
		return
	if WAREHOUSE_KEEP:
		backup_once()  # O-696 T616：修复版第一次碰账本之前留一份原样（只备一次）
	_safely(s, func():
		if profile(s) == null or not _heal(s) or not _adopt(s) or not replay(s):
			return false
		_catchup_seq(s)
		return true)

static func identity(text: String) -> String:
	return "legacy:" + text.sha256_text()


# ---- 备份覆盖／旧备份档序号水位对齐（T745，D326 方案 C1，仅西游档）----
## 账本里已结算场次的最高水位（＝所有已结算序号的最大值＋1；没有已结算场次为 0）。
## 折进 battlesDone 且不在 battles 里的序号一律视为已结算；battles 里显式留着的行只认 settled == true。
static func _settled_watermark(p: Dictionary) -> int:
	var battles: Dictionary = p.get("battles", {}) if p.get("battles") is Dictionary else {}
	var done := int(p.get(DONE, 0))
	var high := 0
	var d := done - 1
	while d >= 0:
		var k := "b:%d" % d
		if not battles.has(k) or (battles[k] is Dictionary and bool(battles[k].get("settled", false))):
			high = d + 1
			break
		d -= 1
	for key in battles:
		var r = battles[key]
		if r is Dictionary and bool(r.get("settled", false)):
			var s_key := str(key)
			if s_key.begins_with("b:") and s_key.trim_prefix("b:").is_valid_int():
				high = maxi(high, int(s_key.trim_prefix("b:")) + 1)
	return high


## 读档／开战对齐落后序号（当前序号是未结算残留行时不跳过）
static func _catchup_seq(s: XState) -> void:
	if not SEQ_CATCHUP or s == null or XTianqi.active(s):
		return
	var p = profile(s)
	if not p is Dictionary:
		return
	var cur := int(s.flags.get(SEQ_FLAG, 0))
	var battles: Dictionary = p.get("battles", {}) if p.get("battles") is Dictionary else {}
	var row = battles.get("b:%d" % cur)
	if row is Dictionary and not bool(row.get("settled", false)):
		return
	var wm := _settled_watermark(p)
	if cur < wm:
		s.flags[SEQ_FLAG] = wm


# ---- 星级仓库跨档（T745，D326 方案 B，仅西游档）----
## 只读查本档的档案编号（不新建、不写盘）：显式编号 → 云裳别名 → 旧档原文身份（after_load 记下的那份，同 profile() 的顺序）。
## T745 R1（P1-3）：原来只查前两种，没编号的旧档读回后从仓库取回自己的头顶会被当成跨档归 0。
static func _peek_profile_id(s: XState, l) -> String:
	var id := str(s.flags.get(PROFILE_FLAG, ""))
	if id != "" or not l is Dictionary:
		return id
	var yun := str(s.flags.get(XYunshangOrders.PROFILE_FLAG, ""))
	var key := ("yun:" + yun) if yun != "" else (_legacy if _state_ref != null and _state_ref.get_ref() == s else "")
	return str((l.get("legacy", {}) as Dictionary).get(key, "")) if key != "" else ""


## 星级仓库取出前：
## 1. T901（TIANQI_LOCAL 开）：先看 UID 在不在本档 _codexCrownKnown（西游再兜底查本档账本 items），在就认本档直接放行，
##    绝不误拦改版前旧库存与西游本档自存件（P1-1／P2-1）；否则再按西游／启封模式归属隔离，不相容的留在仓库并返回简短提示；
##    启封档放行后不依赖外部账本；
## 2. 西游档取西游头顶（T745 R1 P1-3）：带 UID 且来源是本档或不明，但账本读不了／本档记录缺失时先不让取。
## 返回提示文字，可以取为 ""。
static func star_withdraw_blocked(s: XState, rec: Dictionary) -> String:
	if s == null or not is_gear(rec):
		return ""
	if TIANQI_LOCAL:
		var is_tq_save := XTianqi.active(s)
		var uid_chk := str(rec.get(UID, ""))
		var own_known := _known_in_save(s, uid_chk)
		if not own_known:
			var own_xy_ledger := false
			if not is_tq_save and uid_chk != "":
				var l0 = load_ledger()
				var pid0 := _peek_profile_id(s, l0) if l0 is Dictionary else ""
				if pid0 != "" and (l0.profiles as Dictionary).has(pid0):
					own_xy_ledger = ((l0.profiles[pid0] as Dictionary).get("items", {}) as Dictionary).has(uid_chk)
			if not own_xy_ledger and is_tq_save != is_tianqi_crown(rec):
				return STAR_MODE_BLOCK_TEXT
		if is_tq_save:
			return ""
	if not _xiyou_fix(s) or str(rec.get(UID, "")) == "":
		return ""
	var l = load_ledger()
	if l == null:
		return STAR_BLOCK_TEXT
	var pid := _peek_profile_id(s, l)
	var src := str(rec.get(STAR_SRC_KEY, ""))
	if pid != "" and (src == "" or src == pid) and not (l.profiles as Dictionary).has(pid):
		return STAR_BLOCK_TEXT
	return ""


## 头顶上与仓库来源有关的几个键（回滚、取消取出时整组还原）
const _STAR_KEYS := [UID, BONUS, STAR_SRC_KEY, STAR_IN_KEY, TQ_STAR_TQ_KEY, TQ_STAR_SRC_KEY]

static func _star_snap(rec: Dictionary) -> Dictionary:
	var out := {}
	for k in _STAR_KEYS:
		if rec.has(k):
			out[k] = rec[k]
	return out

static func _star_apply(rec: Dictionary, snap: Dictionary) -> void:
	for k in _STAR_KEYS:
		if snap.has(k):
			rec[k] = snap[k]
		else:
			rec.erase(k)
	describe(rec)


## 存入星级仓库前：记下本档来源（写盘失败由 rollback_star_deposit 还原）。
## - 启封本地模式（T901）：打 TQ_STAR_TQ_KEY＝true 与来源档 orb_seed；取消未存档的跨档取出（undo）时按快照原样放回原件；
## - 西游档（T745）：记本档 profile 编号，取消未存档的跨档取出按快照放回原件（R1 P2-1）。
static func before_star_deposit(s: XState, rec: Dictionary, undo: Dictionary = {}) -> Dictionary:
	if s == null or not is_gear(rec):
		return {}
	if _tq_local(s):
		var snap_tq := {"touched": true, "star_keys": _star_snap(rec), "traits": (rec.get("traits", []) as Array).duplicate(true), "note": rec.get("note")}
		var before_tq = undo.get("rec") if undo.get("rec") is Dictionary else null
		if before_tq != null and is_gear(before_tq) and str(before_tq.get(UID, "")) != str(rec.get(UID, "")):
			_star_apply(rec, _star_snap(before_tq))
			return snap_tq
		rec.erase(STAR_IN_KEY)
		rec.erase(STAR_SRC_KEY)
		rec[TQ_STAR_TQ_KEY] = true
		rec[TQ_STAR_SRC_KEY] = str(int(s.orb_seed))
		return snap_tq
	if not _xiyou_fix(s):
		return {}
	var snap := {"touched": true, "star_keys": _star_snap(rec), "traits": (rec.get("traits", []) as Array).duplicate(true), "note": rec.get("note")}
	var before = undo.get("rec") if undo.get("rec") is Dictionary else null
	if before != null and is_gear(before) and str(before.get(UID, "")) != str(rec.get(UID, "")):
		_star_apply(rec, _star_snap(before))
		return snap
	rec.erase(STAR_IN_KEY)
	var pid := str(s.flags.get(PROFILE_FLAG, ""))
	if pid == "" and storage_error == "":
		var p = profile(s)
		if p != null:
			pid = str(s.flags.get(PROFILE_FLAG, ""))
	if pid != "":
		rec[STAR_SRC_KEY] = pid
	else:
		rec.erase(STAR_SRC_KEY)
	return snap


static func rollback_star_deposit(rec: Dictionary, snap: Dictionary) -> void:
	if not bool(snap.get("touched", false)):
		return
	for k in _STAR_KEYS:
		if (snap["star_keys"] as Dictionary).has(k):
			rec[k] = snap["star_keys"][k]
		else:
			rec.erase(k)
	rec["traits"] = snap.traits
	if snap.get("note") != null:
		rec["note"] = snap.note


## 从星级仓库取出后：
## - 启封本地模式（T901）：本档（同 orb_seed）取回保留原 UID 与层数；跨启封档取出层数归 0 并重签本地 UID；
## - 西游档（T745 方案 B）：本档取回保留原 UID 与层数，跨档取出层数归 0 并清旧 UID（下次存档／开战由 _adopt 重签本档 UID）。
## 回退开关关掉：什么都不动，来源标记也留着。
static func after_star_withdraw(s: XState, rec: Dictionary) -> void:
	if s == null or not is_gear(rec):
		return
	if _tq_local(s):
		var tq_src := str(rec.get(TQ_STAR_SRC_KEY, ""))
		var old_uid := str(rec.get(UID, ""))
		rec.erase(TQ_STAR_SRC_KEY)
		rec.erase(TQ_STAR_TQ_KEY)
		rec.erase(STAR_SRC_KEY)
		rec.erase(STAR_IN_KEY)
		# P1-1：先查本档 _codexCrownKnown（兼容改版前无来源标记旧库存），再看来源标记 orb_seed
		var same_tq := _known_in_save(s, old_uid) or (tq_src != "" and tq_src == str(int(s.orb_seed)))
		if same_tq:
			# P2-3：本档已存在同 UID 的另一件时换新 UID、保留各自层数，保证两件互不连累
			if old_uid == "" or _tq_has_other_uid(s, old_uid, rec):
				var fresh_uid := uuid()
				while _tq_has_other_uid(s, fresh_uid, rec):
					fresh_uid = uuid()
				rec[UID] = fresh_uid
				_note_known(s, fresh_uid)
			else:
				_note_known(s, old_uid)
			describe(rec)
			return
		var new_uid := uuid()
		while _tq_has_other_uid(s, new_uid, rec):
			new_uid = uuid()
		rec[UID] = new_uid
		_note_known(s, new_uid)
		rec[BONUS] = 0.0
		describe(rec)
		return
	if not _xiyou_fix(s):
		return
	var src := str(rec.get(STAR_SRC_KEY, ""))
	rec.erase(STAR_SRC_KEY)
	var uid := str(rec.get(UID, ""))
	var l = load_ledger() if uid != "" else null
	var cur_prof := _peek_profile_id(s, l) if l != null else ""
	var same_save := false
	var ledger_row = null
	if cur_prof != "" and uid != "" and l != null and (src == "" or src == cur_prof) and (l.profiles as Dictionary).has(cur_prof):
		var p: Dictionary = l.profiles[cur_prof]
		if (p.items as Dictionary).has(uid):
			same_save = true
			ledger_row = p.items[uid]
			if str(s.flags.get(PROFILE_FLAG, "")) == "":
				s.flags[PROFILE_FLAG] = cur_prof
	if same_save:
		rec.erase(STAR_IN_KEY)
		if ledger_row is Dictionary and not bool(ledger_row.get("removed", false)):
			rec[BONUS] = float(ledger_row.get("bonus", bonus(rec)))
		describe(rec)
		return
	rec.erase(UID)
	rec[BONUS] = 0.0
	rec[STAR_IN_KEY] = true  # P1-1：收编时账本那条记 star，不补发到没有它的存档
	describe(rec)


# ---- 跨设备存档导出／导入（T745，D326 ②，仅西游档）----
static func _lookup_profile_bind(l: Dictionary, d: Dictionary, raw_text := "") -> Dictionary:
	var flags = d.get("flags", {})
	if flags is Dictionary:
		var id := str(flags.get(PROFILE_FLAG, ""))
		if id != "":
			return {"pid": id, "legacyKey": ""}
		var yun := str(flags.get(XYunshangOrders.PROFILE_FLAG, ""))
		if yun != "":
			var key := "yun:" + yun
			var by_yun := str((l.get("legacy", {}) as Dictionary).get(key, ""))
			if by_yun != "":
				return {"pid": by_yun, "legacyKey": key}
	if raw_text != "":
		var key := identity(raw_text)
		var by_hash := str((l.get("legacy", {}) as Dictionary).get(key, ""))
		if by_hash != "":
			return {"pid": by_hash, "legacyKey": key}
	return {}


## 导出西游档时打包本档头顶账本（不含别档数据；无记录返回空字典）。
## T745 R1（P1-2）：把本档当前 tip 记进本机账本的 anc 再导出（来档带着它回来时才认得是从这份接着打的）；记不进去照样导出，只是回来时按分叉处理。
static func export_profile_bundle(d: Dictionary, raw_text := "") -> Dictionary:
	if not CROSS_SAVE_FIX:
		return {}
	var l = load_ledger()
	if l == null:
		return {}
	var bind := _lookup_profile_bind(l, d, raw_text)
	var pid := str(bind.get("pid", ""))
	if pid == "" or not (l.profiles as Dictionary).has(pid):
		return {}
	var n: Dictionary = l.duplicate(true)
	var lp: Dictionary = n.profiles[pid]
	var changed := false
	if str(lp.get(TIP_KEY, "")) == "":
		lp[TIP_KEY] = uuid()
		changed = true
	var anc: Array = (lp.get(ANC_KEY) as Array).duplicate() if lp.get(ANC_KEY) is Array else []
	if not anc.has(str(lp[TIP_KEY])):
		anc.append(str(lp[TIP_KEY]))
		changed = true
	while anc.size() > ANC_MAX:
		anc.pop_front()
	lp[ANC_KEY] = anc
	if changed and not save_ledger(n):
		push_warning("\"头顶\"成长记录：导出时记不下 tip，这份导出带回来会按分叉处理")
	var prof: Dictionary = lp.duplicate(true)
	if COMPACT:
		fold(prof)
	var out := {"version": 1, "profileId": pid, "profile": prof}
	if str(bind.get("legacyKey", "")) != "":
		out["legacyKey"] = str(bind.legacyKey)
	return out


## 校验导入包附带的头顶账本结构及与存档的绑定关系；合法返回 ""，否则返回出错原因
static func validate_import_bundle(bundle, save_data: Dictionary, raw_save_text := "") -> String:
	if not bundle is Dictionary:
		return "\"头顶\"成长记录格式不对，不能导入"
	if int(bundle.get("version", 0)) != 1:
		return "\"头顶\"成长记录版本不兼容，不能导入"
	var pid := str(bundle.get("profileId", ""))
	var prof = bundle.get("profile")
	if pid == "" or not prof is Dictionary:
		return "\"头顶\"成长记录不完整，不能导入"
	for k in ["items", "battles", "worldDeaths"]:
		if not prof.get(k) is Dictionary:
			return "\"头顶\"成长记录不完整，不能导入"
	var rev = prof.get("revision", 0)
	if not (rev is int or rev is float) or float(rev) < 0.0:
		return "\"头顶\"成长记录不完整，不能导入"
	if prof.has(ANC_KEY) and not prof.get(ANC_KEY) is Array:
		return "\"头顶\"成长记录不完整，不能导入"
	for uid in prof.items:
		var r = prof.items[uid]
		if not r is Dictionary or not r.get("spec") is Dictionary:
			return "\"头顶\"成长记录条目损坏，不能导入"
		var b = r.get("bonus", null)
		if not (b is int or b is float) or float(b) < 0.0 or float(b) > LIMIT:
			return "\"头顶\"成长记录数值异常，不能导入"
	var flags = save_data.get("flags", {})
	var save_pid := str(flags.get(PROFILE_FLAG, "")) if flags is Dictionary else ""
	if save_pid != "":
		if save_pid != pid:
			return "\"头顶\"成长记录与存档不匹配，不能导入"
	else:
		var lk := str(bundle.get("legacyKey", ""))
		var yun := str(flags.get(XYunshangOrders.PROFILE_FLAG, "")) if flags is Dictionary else ""
		var match_yun := lk != "" and yun != "" and lk == "yun:" + yun
		var match_hash := lk != "" and raw_save_text != "" and lk == identity(raw_save_text)
		if not match_yun and not match_hash:
			return "\"头顶\"成长记录与存档不匹配，不能导入"
	return ""


## 来档是不是从本机这份接着打的：来档的祖先表里有本机当前的 tip（本机没有 tip＝从没导出过，证明不了）
static func descends_from(incoming: Dictionary, local: Dictionary) -> bool:
	var tip := str(local.get(TIP_KEY, ""))
	return tip != "" and incoming.get(ANC_KEY) is Array and (incoming[ANC_KEY] as Array).has(tip)


## 导入西游档时算好要写的存档与账本（不写盘，T745 R1 P2-2：由 XSaveTransfer.import_to 先写账本、再写存档，存档写失败退回账本）。
## 返回 {"data": 要写的存档, "ledger": 要写的整份账本或 null（不用改）}，出错 {"error": 原因}。
## - 带 crown bundle：本机没有这个档案直接还原；本机有时只有来档是从本机当前这份接着打的（descends_from）才整份换掉，
##   分叉或证明不了时保留本机账本（P1-2：不会借导入回到减半前、也不会丢本机的卖出、保底、遇敌记录），只导存档。
## - 无 crown bundle（旧导出包）：本机已有该 profile 原样保留；本机缺失时为该 pid 建空 profile 并清写入副本 seq/world/known，
##   读档由 _adopt 按孤儿规则以实例当前层数收编（不报错卡死、不白给、同旧包二次重导亦无法洗死亡减半）。
const IMPORT_STORAGE_TEXT := "本机的\"头顶\"成长记录暂不可用，存档没有导入；请恢复成长记录后再导入"
const IMPORT_LEDGER_FAIL_TEXT := "\"头顶\"成长记录写不进去，存档没有导入"

static func plan_import(data: Dictionary, crown: Dictionary) -> Dictionary:
	if not CROSS_SAVE_FIX:
		return {"data": data, "ledger": null}
	var l = load_ledger()
	if l == null:
		if not crown.is_empty():
			return {"error": IMPORT_STORAGE_TEXT}
		return {"data": data, "ledger": null}  # 旧包、本机账本坏：同修复前只导存档（读档照旧提示记录不可用）
	var profiles: Dictionary = l.profiles
	if not crown.is_empty():
		var pid := str(crown.get("profileId", ""))
		if pid == "":
			return {"data": data, "ledger": null}
		var incoming: Dictionary = (crown.get("profile", {}) as Dictionary).duplicate(true)
		var ledger = null
		if not profiles.has(pid) or descends_from(incoming, profiles[pid]):
			var n: Dictionary = l.duplicate(true)
			n.profiles[pid] = incoming
			ledger = n
		else:
			print("\"头顶\"成长记录：导入的记录与本机分叉（本机导出后又有变化），保留本机记录，只导入存档")
		var flags = data.get("flags", {})
		var save_pid := str(flags.get(PROFILE_FLAG, "")) if flags is Dictionary else ""
		if save_pid == "":
			var out := data.duplicate(false)
			var nf: Dictionary = (flags as Dictionary).duplicate(false) if flags is Dictionary else {}
			nf[PROFILE_FLAG] = pid
			out["flags"] = nf
			return {"data": out, "ledger": ledger}
		return {"data": data, "ledger": ledger}
	var flags = data.get("flags", {})
	if not flags is Dictionary:
		return {"data": data, "ledger": null}
	var pid := str(flags.get(PROFILE_FLAG, ""))
	if pid == "" or profiles.has(pid):
		return {"data": data, "ledger": null}
	var n: Dictionary = l.duplicate(true)
	n.profiles[pid] = {"revision": 0, "items": {}, "battles": {}, "worldDeaths": {}}
	var out := data.duplicate(false)
	var nf: Dictionary = (flags as Dictionary).duplicate(false)
	nf.erase(SEQ_FLAG)
	nf.erase(WORLD_FLAG)
	nf.erase(KNOWN_FLAG)
	out["flags"] = nf
	return {"data": out, "ledger": n}


## 导入写账本前记下原样（文件在不在、原来那份），存档写失败时 restore_ledger 退回
static func ledger_undo_point() -> Dictionary:
	var l = load_ledger()
	return {"exists": FileAccess.file_exists(path()), "ledger": (l as Dictionary).duplicate(true) if l is Dictionary else null}


static func restore_ledger(undo: Dictionary) -> bool:
	if bool(undo.get("exists", false)) and undo.get("ledger") is Dictionary:
		return save_ledger(undo.ledger)
	forget_ledger()
	var p := path()
	return not FileAccess.file_exists(p) or DirAccess.remove_absolute(p) == OK
