class_name XMapTransfer
extends RefCounted
## MapTransferPlugin 的数据部分：90 项地图配置、进入地图自动解锁、敌人/掉落预览。界面在 ui/map_transfer.gd。
## 配置取插件参数（db/Plugins.json），预览敌群取转换器导出的 db/MapPreview.json（各配置地图 encounterList 的敌群）。
## - 解锁：Game_Player.performTransfer 之后，配置里有的地图记为已解锁（$gameSystem._unlockedMaps）；
##   hidden 且未解锁的地图在列表显示 ???，预览只写「未解锁该地图」。
## - 敌人：遇敌敌群成员按出现顺序去重，再接额外怪物 extraEnemies。
## - 掉率：min(round(1/分母 × dropItemRate × 100000)/1000, 100)，按品质从高到低排（稳定排序）。
##   dropItemRate 照正式版运行时的实际链：EliteEnemy（双倍掉落 ? 1 : 0.2）× Codex 全队掉率（套装倍率 × 出战成员
##   passiveIRUP 逐个连乘）。O-013：不随机抽神话（原版每次预览新建 Game_Enemy，50% 显示成神话 ×5 的掉率）。

## O-013：预览掉率固定按非神话敌人；设 false 恢复原版的随机神话（几率与倍率同 XEnemy）。
static var PREVIEW_FIXED_NORMAL := true
## O-014：未解锁（???）的地图不能传送；设 false 恢复原版（F 可直接传送到未到过的楼层）。
static var REQUIRE_UNLOCK := true
## Game_Party.ABILITY_DROP_ITEM_DOUBLE（特性 64 队伍能力，dataId 5）
const DROP_ITEM_DOUBLE := 5
const TYPES := {1: "Item", 2: "Weapon", 3: "Armor"}
const TABLES := {1: "Items", 2: "Weapons", 3: "Armors"}

static var _maps: Array = []
static var _by_id := {}
static var _textures := {}


## 配置顺序即列表顺序：{id, tsid, name, x, y, extraEnemies, hidden, canTransfer, transferItem}
static func maps() -> Array:
	if _maps.is_empty():
		_parse()
	return _maps


static func setting(map_id: int) -> Dictionary:
	maps()
	return _by_id.get(map_id, {})


static func _parse() -> void:
	var raw = JSON.parse_string(str(XDB.plugin("MapTransferPlugin").get("Map Settings", "[]")))
	var infos = XDB.table("MapInfos")
	for text in (raw if raw is Array else []):
		var s = JSON.parse_string(str(text))
		if not s is Dictionary:
			continue
		var id := int(str(s.get("id", "0")))
		var name := str(s.get("name", ""))
		if name == "":
			var info = infos[id] if infos is Array and id > 0 and id < infos.size() else null
			name = str(info.name) if info is Dictionary else "地图%d" % id
		var extra: Array = []
		for part in str(s.get("extraEnemies", "")).split(","):
			if part.strip_edges().is_valid_int():
				extra.append(int(part.strip_edges()))
		var m := {"id": id, "tsid": int(str(s.get("transmitid", "0"))) if str(s.get("transmitid", "")).is_valid_int() else 0,
			"name": name, "x": _int(s.get("x")), "y": _int(s.get("y")), "extraEnemies": extra,
			"hidden": str(s.get("hidden", "")) == "true", "canTransfer": str(s.get("canTransfer", "")) != "false",
			"transferItem": _int(s.get("transferItem"))}
		_maps.append(m)
		_by_id[id] = m


static func _int(v) -> int:
	return int(str(v)) if str(v).is_valid_int() else 0


# ---- 解锁 ----
static func is_unlocked(s: XState, map_id: int) -> bool:
	return s != null and bool(s.unlocked_maps.get(map_id, false))


## performTransfer 之后：只解锁配置里有的地图
static func on_arrive(s: XState, map_id: int) -> void:
	if s and not setting(map_id).is_empty():
		s.unlocked_maps[map_id] = true


## 列表与预览：hidden 且未解锁时显示 ???
static func is_locked(s: XState, m: Dictionary) -> bool:
	return bool(m.hidden) and not is_unlocked(s, int(m.id))


## 能否从地图传送页传送（不含道具检查）：切片外地图在 Godot 里没有数据，一律不能去
static func can_transfer(s: XState, m: Dictionary) -> bool:
	if not bool(m.canTransfer) or (REQUIRE_UNLOCK and is_locked(s, m)):
		return false
	var target := target_map(m)
	return target > 0 and XMapScene.slice().get("maps", []).map(func(v): return int(v)).has(target)


static func target_map(m: Dictionary) -> int:
	return int(m.tsid) if int(m.tsid) > 0 else int(m.id)


# ---- 预览 ----
## 敌人记录（Enemies 表），顺序同 populatePreview 的 Set 插入顺序
static func preview_enemies(map_id: int) -> Array:
	var ids: Array = []
	var troops = XDB.table("MapPreview")
	for tid in (troops.get(str(map_id), []) if troops is Dictionary else []):
		var t := XDB.rec("Troops", int(tid))
		for mem in t.get("members", []):
			var eid := int(mem.enemyId)
			if eid > 0 and not ids.has(eid):
				ids.append(eid)
	for eid in setting(map_id).get("extraEnemies", []):
		if int(eid) > 0 and not ids.has(int(eid)):
			ids.append(int(eid))
	var out := []
	for eid in ids:
		var e := XDB.rec("Enemies", eid)
		if not e.is_empty():
			out.append(e)
	return out


## Codex 全队掉率（R.teamDropRateFactor）：套装倍率（全体队员）× 出战成员每个 passiveIRUP 依次 ×(1 + v/100)，
## 出战成员里有渡鸦学会亡魂汲取 10129 时再 +1（加在最后，不乘前面的；参照 raven_artifact_probe drop.*）
static func team_drop_factor(s: XState) -> float:
	if s == null:
		return 1.0
	var f := XEquipSuits.reward(s.members(), 1.0, 2)
	for a in s.battle_members():
		for v in a.passive_values("passiveIRUP"):
			f += XActor._num(v) * 0.01 * f
	if s.battle_members().any(func(a): return XRaven.has(a, XRaven.SOUL_DRAIN)):
		f += 0.2 if XTianqiSkills.cards_on(s) else 1.0  # 天启篇：亡魂汲取掉宝 +20%
	return maxf(0.0, f)


static func has_drop_item_double(s: XState) -> bool:
	if s == null:
		return false
	for a in s.battle_members():
		if not a.traits_with_id(64, DROP_ITEM_DOUBLE).is_empty():
			return true
	return false


## Game_Enemy.dropItemRate（预览用新建的敌人；O-013 固定非神话）
static func drop_item_rate(s: XState, enemy: Dictionary) -> float:
	var elite := 1.0
	if not PREVIEW_FIXED_NORMAL:
		var e := XEnemy.new().setup(int(enemy.id), s.difficulty if s else 2)
		elite = e.drop_rate_bonus()
	return (1.0 if has_drop_item_double(s) else 0.2) * elite * team_drop_factor(s)


## parseEnemyDrops：[{type, kind, id, rate, item}]，按品质降序（同品质保持原顺序）。
## rate_base ≥ 0 时用它作 dropItemRate（怪物图鉴按图鉴里那只敌人算，可能是神话）
static func drops(s: XState, enemy: Dictionary, rate_base := -1.0) -> Array:
	var base := drop_item_rate(s, enemy) if rate_base < 0.0 else rate_base
	var tq_sig := XTianqiDrop.signature_on(s) and XTianqiDrop.bonus_on(s)
	var tq_mults: Array = XTianqiDrop.row_mults(s) if tq_sig else []  # T830-C1：按行取倍率，同实战 drop_chances
	var tq_half := XTianqiDrop.half_mult(s) if tq_sig else 1.0
	var xm := XXmasRewards.preview_mult(s) if not tq_sig else 1.0  # T800 圣诞老人套装 2／4 件（只算出战成员、只放大分母 > 1 的行），同实战 drop_chances
	var out := []
	# YEP_ExtraEnemyDrops 在读数据库时把 <Enemy Drops> 的「Armor N: x%」追加进 dropItems（分母 = 1/几率）
	var list: Array = enemy.get("dropItems", []).duplicate()
	for x in XBattleLogic._extra_drops(enemy):
		list.append({"kind": x.kind, "dataId": x.id, "denominator": 1.0 / x.rate if x.rate > 0 else 0.0})
	for x in XTianqiSuitEnd.drop_rows(s, int(enemy.get("id", -1))):  # T762：火语套装挂 20 层火系怪（天启篇）
		list.append({"kind": x.kind, "dataId": x.id, "denominator": 1.0 / x.rate if x.rate > 0 else 0.0})
	for d in list:
		var kind := int(d.kind)
		if not TYPES.has(kind) or float(d.denominator) <= 0:
			continue
		var show_id := XTianqiSlotSwap.drop_item(s, int(enemy.get("id", -1)), int(d.dataId)) if kind == 1 else int(d.dataId)
		if kind == 1 and s != null and (XTianqiSlotSwap.dead_book(s, show_id) or XTianqiWeaponRework.blocks_item(s, show_id)):
			continue  # T868：天启篇不掉的灵兽、专武图纸，预览和图鉴也不列（同实战 drop_chances）
		var item := XDB.rec(TABLES[kind], show_id)
		if XTianqi.active(s) and str(item.get("name", "")).strip_edges() == "":
			continue  # T959：启封过滤无名空白记录，传送掉落面板不显示；西游档不动
		var raw_pct := (1.0 / float(d.denominator)) * base * (xm if XXmasRewards.row_rolls(float(d.denominator)) else 1.0) * 100.0
		var rate := minf(XPower.js_round(raw_pct * 1000.0) / 1000.0, 100.0)
		var fails := 0
		if tq_sig:  # 天启篇招牌掉落：面板概率（递增概率的长期平均）、连着没出几次；交给通用掉落的行不列
			if not XTianqiDrop.row_open(s, kind, int(d.dataId), 1.0 / float(d.denominator), false, int(enemy.get("id", -1))):
				continue
			var ch := XTianqiDrop.row_chance(s, kind, int(d.dataId), 1.0 / float(d.denominator), int(enemy.get("id", -1)), tq_mults, tq_half)
			raw_pct = minf(ch * 100.0, 100.0)
			rate = minf(XPower.js_round(ch * 100000.0) / 1000.0, 100.0)
			if float(d.denominator) <= 1.0 and XTianqiDrop.sure_medal(kind, int(d.dataId), int(enemy.get("id", -1))):
				raw_pct = 100.0
				rate = 100.0  # T395：必掉的奖碑等，掉率加成为负时也显示 100%（实战 roll_signature 照给）
			fails = XTianqiDrop.signature_fails(s, "%d:%d:%d" % [int(enemy.get("id", 0)), kind, int(d.dataId)])
		out.append({"type": TYPES[kind], "kind": kind, "id": show_id, "rate": rate, "raw_rate": minf(raw_pct, 100.0), "item": item, "order": out.size(), "fails": fails})
	for r in XTianqiDrop.troop_rows(s, int(enemy.get("id", -1))):  # T834：按敌群每场掷一次的绝世、神话收藏、极光剑一
		out.append({"type": TYPES[r.kind], "kind": r.kind, "id": r.id, "rate": XPower.js_round(float(r.chance) * 100000.0) / 1000.0, "raw_rate": minf(float(r.chance) * 100.0, 100.0), "item": XDB.rec(TABLES[r.kind], r.id), "order": out.size(), "fails": r.fails, "once": r.get("once", false)})
	out.sort_custom(func(a, b):
		var qa := quality(a.item)
		var qb := quality(b.item)
		return qa > qb or (qa == qb and int(a.order) < int(b.order)))
	return out


## T959 P2-2：启封传送列表与详情面板共用掉率格式化（大于 0 但两位小数舍成 0.00% 时写「<0.01%」）
static func format_drop_rate(d: Dictionary) -> String:
	var rate := float(d.get("rate", 0.0))
	if d.get("once", false):
		return "首胜必得" if rate > 0.0 else "已领取"  # D568：每档只给一次的
	var raw := float(d.get("raw_rate", rate))
	if raw > 0.0 and rate < 0.005:
		return "<0.01%"
	return "%.2f%%" % rate


static func quality(item: Dictionary) -> int:
	var q := str(item.get("meta", {}).get("quality", "1"))
	return int(q) if q.is_valid_int() else 1


## formatHp：万/亿/兆/京，保留两位小数后去掉多余的 0
static func format_hp(hp: float) -> String:
	var large := XXiyouNumber.scientific_override(hp)
	if large != "":
		return large
	var units := ["", "万", "亿", "兆", "京"]
	var i := 0
	while hp >= 10000 and i < units.size() - 1:
		hp /= 10000.0
		i += 1
	var s := "%.2f" % hp
	if s.ends_with(".00"):
		s = "%.0f" % hp
	elif s.ends_with("0"):
		s = "%.1f" % hp
	return s + units[i]


## 预览图：<Sideview Battler> 取角色侧视图第一格（宽/9、高/6），否则 sv_enemies 按 battlerHue 转色相（MV Bitmap.rotateHue）
static func enemy_texture(enemy: Dictionary) -> Texture2D:
	var key := int(enemy.get("id", 0))
	if _textures.has(key):
		return _textures[key]
	var tex: Texture2D = null
	var side = enemy.get("meta", {}).get("Sideview Battler")
	if side != null and str(side).strip_edges() != "":
		var p := XDB.img_path("sv_actors", str(side).strip_edges())
		if p != "":
			var src: Texture2D = load(p)
			var a := AtlasTexture.new()
			a.atlas = src
			a.region = Rect2(0, 0, src.get_width() / 9.0, src.get_height() / 6.0)
			tex = a
	else:
		var p := XDB.img_path("sv_enemies", str(enemy.get("battlerName", "")))
		if p != "":
			tex = load(p)
			var hue := int(enemy.get("battlerHue", 0))
			if hue != 0:
				tex = ImageTexture.create_from_image(rotate_hue(tex.get_image(), hue))
	_textures[key] = tex
	return tex


## MV Bitmap.rotateHue：逐像素 RGB→HSL、色相加 offset、再转回（Uint8ClampedArray 四舍五入）
static func rotate_hue(src: Image, offset: int) -> Image:
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	offset = ((offset % 360) + 360) % 360
	var data := img.get_data()
	for i in range(0, data.size(), 4):
		var r := float(data[i])
		var g := float(data[i + 1])
		var b := float(data[i + 2])
		var cmin := minf(r, minf(g, b))
		var cmax := maxf(r, maxf(g, b))
		var h := 0.0
		var s := 0.0
		var l := (cmin + cmax) / 2.0
		var delta := cmax - cmin
		if delta > 0:
			if r == cmax:
				h = 60.0 * fmod((g - b) / delta + 6.0, 6.0)
			elif g == cmax:
				h = 60.0 * ((b - r) / delta + 2.0)
			else:
				h = 60.0 * ((r - g) / delta + 4.0)
			s = delta / (255.0 - absf(2.0 * l - 255.0))
		h = fmod(h + offset, 360.0)
		var c := (255.0 - absf(2.0 * l - 255.0)) * s
		var x := c * (1.0 - absf(fmod(h / 60.0, 2.0) - 1.0))
		var m := l - c / 2.0
		var cm := c + m
		var xm := x + m
		var rgb: Array
		if h < 60:
			rgb = [cm, xm, m]
		elif h < 120:
			rgb = [xm, cm, m]
		elif h < 180:
			rgb = [m, cm, xm]
		elif h < 240:
			rgb = [m, xm, cm]
		elif h < 300:
			rgb = [xm, m, cm]
		else:
			rgb = [cm, m, xm]
		for k in 3:
			data[i + k] = _clamp8(rgb[k])
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data)


## ToUint8Clamp：小数恰为 .5 时取偶数
static func _clamp8(v: float) -> int:
	if v <= 0.0:
		return 0
	if v >= 255.0:
		return 255
	var f := floorf(v)
	var d := v - f
	if d < 0.5:
		return int(f)
	if d > 0.5:
		return int(f) + 1
	return int(f) if int(f) % 2 == 0 else int(f) + 1
