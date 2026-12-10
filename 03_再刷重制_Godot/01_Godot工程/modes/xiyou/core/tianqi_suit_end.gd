class_name XTianqiSuitEnd
extends RefCounted
## 【cc·T762·未经审查】天启篇（启封）套装例外收尾（设计稿 天启篇_套装例外收尾_v0.1；Kyo 2026-12-10 定）。表 tianqi_data/suit_end.json。
## 1. 火语套装（202）靠刷怪：火语项链／戒指挂在 20 层喜乐天（Map116）火系怪（吉吉法师 543、吉吉祭祀 544，都放多重火球术）的掉落上，
##    不走守层者首胜、不改配方书。drop_rows 给 XBattleLogic.drop_chances／XMapTransfer.drops 追加行（照 <Enemy Drops> 额外行同路径：
##    keeps_row、招牌掉落面板概率、去重和装备上限规则下游照走），不并进 XBattleLogic._extra_drops（那条会进通用池／重抽池扫描）。
## 2. 配方书「配方:火语饰品套装」1856 教的是指路灯／控制器配方（原版错位），天启篇商店下架（shop_goods，西游档照卖）。
## 3. 2 件配方饰品套（火语、落冰、灭风、地鸣、雷扬、星辰、流光、斩沉）取阶时最低按 N 阶（cc 暂定 3 阶＝+4%，Kyo 未点头；
##    改 json 的 min_tier 数字或删条目即可调；装备等级不动，3 件盔甲套不动）。XTianqiSuits.suit_tier 取较大者。
## 只对天启篇存档生效（XTianqi.active）；西游档恒原样。回退开关：DROPS／SHOP／MIN_TIER 各关一项，ENABLED 整个关。

static var ENABLED := true
## 回退开关（O-731）：false＝火语不挂怪掉落
static var DROPS := true
## 回退开关（O-732）：false＝火语配方书照常上架
static var SHOP := true
## 回退开关（O-733）：false＝2 件配方饰品套照装备等级定阶（1 阶 +1%）
static var MIN_TIER := true

const PATH := "res://modes/xiyou/tianqi_data/suit_end.json"
static var _table: Dictionary = {}
static var _failed := false


static func table() -> Dictionary:
	if _table.is_empty() and not _failed:
		if XDataFile.missing(PATH):  # 发行包里没有（没发行的内容）
			_failed = true
			return {}
		var f := FileAccess.open(PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text()) if f != null else null
		if not parsed is Dictionary:
			_failed = true
			push_error("XTianqiSuitEnd: 读不到或解析失败 " + PATH)
			return {}
		_table = parsed
	return _table


## 测试用：换表（传空字典＝下次重新读文件）
static func reload_table(d := {}) -> void:
	_table = d
	_failed = false


static func on(s = null) -> bool:
	if not ENABLED:
		return false
	return XTianqi.active(s if s != null else XState.current)


## 这只敌人在天启篇额外掉的行 [{kind, id, rate}]（rate＝面板概率）；不在天启篇、开关关、没有返回空
static func drop_rows(s, enemy_id: int) -> Array:
	if not DROPS or not on(s):
		return []
	var out := []
	for r in table().get("drops", []):
		if int(r.get("enemy", -1)) == enemy_id:
			out.append({"kind": int(r.kind), "id": int(r.id), "rate": float(r.rate)})
	return out


## 商店商品表去掉下架的物品（XShopStock.prepare_policy 调）。商品 [种类 0 物品／1 武器／2 防具, 编号, 价格类型, 价格]
static func shop_goods(goods: Array) -> Array:
	if not SHOP or not on():
		return goods
	var del := []
	for x in table().get("shop_delist", []):
		del.append(int(x))  # JSON 数字是 float，转 int 再比
	if del.is_empty():
		return goods
	return goods.filter(func(g): return not (int(g[0]) == 0 and del.has(int(g[1]))))


## 这套最低按几阶算；没登记、不在天启篇、开关关返回 0
static func min_tier(suit_id: int) -> int:
	if not MIN_TIER or not on():
		return 0
	return clampi(int(table().get("min_tier", {}).get(str(suit_id), 0)), 0, 4)
