class_name XTianqiWeakCard
extends RefCounted
## 【cc·T855·未经审查】弱者专属词条的卡面文字（装备卡、图鉴、战斗提示共用；设计稿 v0.6 第十二节，D67）。
## 只读 weak_affix_table.json 的条目，不改结算。每个人只要在自己的条目里填：
##   "name": "土钉"            定名（D110，一字不改）
##   "card": "土锥术威力略减……"  卡面正文，一整段纯文字，不带颜色码、不带人名（人名由这里从 actor 取）、不带 Markdown 转义
##   "tips": ["……"]           可选：只在装备详情里另列的补充句（饰品联动、前置技能），一句一项
## 规矩：条目关着（enabled false）、不在天启篇档、词条键不认识：一行都不出。
## 变灰（D67 只本人生效）：别人装着、或在装备页拿给别人比时，整段变灰；在背包、仓库、商店里没有「给谁用」，照常颜色（标题写着仅谁生效）。

const GREY := Color("8a8a8a")
const GREY_CSS := "#8a8a8a"
const TITLE_CSS := "#ffd65a"
const TEXT_CSS := "#ffffff"  # 皮肤会按亮度归色：白＝正文色，和变灰拉得开
const HEAD := "专属·"

## 装备页正在给谁看（候选还在背包里时要知道拿谁比）：出卡前设、出完就还原，别处恒为 null（XHelpCard.scene_actor 离开场景不清，不能用）
static var viewer = null


## 这一条能不能给玩家看：开着、天启篇档、填了卡面
static func shown(key: String, s = null) -> bool:
	return key != "" and XTianqiWeakAffix.on(s) and XTianqiWeakAffix.enabled(key) and str(XTianqiWeakAffix.entry(key).get("card", "")) != ""


## 说明卡、详情牌靠行首认出这一节（section_tags、help_sections、图鉴标题色）。外面只用这个函数、别直接读 HEAD：
## 发行空壳把字符串常量清成 ""，begins_with("") 恒真，西游档的说明行会全被认成专属
static func is_head(line: String) -> bool:
	return line.begins_with(HEAD)


## 这件装备上的专属卡面：{}＝不显示；否则 {key, name, owner, gray, title, card, tips}。a：给谁看（null＝没有人，不变灰）
static func of_item(item, a = null, s = null) -> Dictionary:
	var k := XTianqiWeakAffix.item_key(item)
	if not shown(k, s):
		return {}
	var e := XTianqiWeakAffix.entry(k)
	var gray := a is XActor and bool(XTianqiWeakAffix.text_state(item, a, s).gray)
	var who := owner_name(k)
	return {"key": k, "name": str(e.get("name", "")), "owner": who, "gray": gray,
		"title": HEAD + "%s（仅%s生效）" % [str(e.get("name", "")), who], "card": str(e.card), "tips": (e.get("tips", []) as Array).duplicate()}


static func owner_name(key: String) -> String:
	return str(XDB.rec("Actors", int(XTianqiWeakAffix.entry(key).get("actor", 0))).get("name", ""))


## 图鉴用：这个角色的专属（条目开着才有）{}／同 of_item（不变灰）
static func of_actor(id: int, s = null) -> Dictionary:
	if not XTianqiWeakAffix.on(s):
		return {}
	var keys: Array = XTianqiWeakAffix.data().get("entries", {}).keys() + XTianqiWeakAffix.test_entries.keys()
	for k in keys:
		var e := XTianqiWeakAffix.entry(k)
		if int(e.get("actor", 0)) == id and shown(k, s):
			return {"key": k, "name": str(e.get("name", "")), "owner": owner_name(k), "gray": false,
				"title": HEAD + str(e.get("name", "")), "card": str(e.card), "tips": (e.get("tips", []) as Array).duplicate()}
	return {}


## 说明卡／装备详情的行（XHelpCard 的行格式 [字, 字号, css, false, 0]）：标题一行、正文一行、补充句各一行；没有专属＝[]
static func card_rows(item, size := 18) -> Array:
	var d := of_item(item, wearer(item))
	if d.is_empty():
		return []
	var c := GREY_CSS if d.gray else TEXT_CSS
	var out := [[str(d.title), size, GREY_CSS if d.gray else TITLE_CSS, false, 0], [str(d.card), size, c, false, 0]]
	for t in d.tips:
		out.append([str(t), size, c, false, 0])
	return out


## 图鉴备注的行（纯文字）：没有专属＝[]
static func book_lines(id: int) -> Array:
	var d := of_actor(id)
	return [] if d.is_empty() else [str(d.title), str(d.card)] + (d.tips as Array)


## 单条专属的完整说明（含标题＋正文＋补充句）；不可见返回 ""
static func help_text(key: String, s = null) -> String:
	if not shown(key, s):
		return ""
	var e := XTianqiWeakAffix.entry(key)
	var lines := PackedStringArray([HEAD + "%s（仅%s生效）" % [str(e.get("name", "")), owner_name(key)], str(e.get("card", ""))])
	for t in e.get("tips", []):
		lines.append(str(t))
	return "\n".join(lines)


## 单条专属的正文与补充句（不含标题行，供深渊商人珍藏等标题已写归属的界面用）；不可见返回 ""
static func body_text(key: String, s = null) -> String:
	if not shown(key, s):
		return ""
	var e := XTianqiWeakAffix.entry(key)
	var lines := PackedStringArray([str(e.get("card", ""))])
	for t in e.get("tips", []):
		lines.append(str(t))
	return "\n".join(lines)


## 掉落提示／列表用的简练标签：「专属·词条名（角色名）」；没有或不可见返回 ""
static func short_tag(item, s = null) -> String:
	var d := of_item(item, null, s)
	return "" if d.is_empty() else HEAD + "%s（%s）" % [str(d.name), str(d.owner)]


## 按词条键取简练标签（胜利结算页无实例只有 weak_key 时用）：「专属·词条名（角色名）」
static func short_tag_of_key(key: String, s = null) -> String:
	if not shown(key, s):
		return ""
	var e := XTianqiWeakAffix.entry(key)
	return HEAD + "%s（%s）" % [str(e.get("name", "")), owner_name(key)]


## 换装对比用的专属变化行 [{text, color}]（装备页右牌与装备详情对比页共用）：本人亮、别人灰，写明归谁
static func compare_rows(cur_item, cand_item, actor = null, s = null) -> Array:
	if not XTianqiWeakAffix.on(s):
		return []
	if cur_item is Dictionary and cand_item is Dictionary and is_same(cur_item, cand_item):
		return []
	var cur_d := of_item(cur_item, actor, s) if cur_item is Dictionary else {}
	var cand_d := of_item(cand_item, actor, s) if cand_item is Dictionary else {}
	if cur_d.is_empty() and cand_d.is_empty():
		return []
	if str(cur_d.get("key", "")) == str(cand_d.get("key", "")):
		return []
	var out := []
	if not cand_d.is_empty():
		var col := GREY if bool(cand_d.gray) else XUiSkin.GOLD_LIGHT
		out.append({"text": "+ %s%s（仅%s生效）" % [HEAD, str(cand_d.name), str(cand_d.owner)], "color": col})
	if not cur_d.is_empty():
		var col := GREY if bool(cur_d.gray) else XUiSkin.DOWN
		out.append({"text": "- %s%s（仅%s生效）" % [HEAD, str(cur_d.name), str(cur_d.owner)], "color": col})
	return out


## 这件装备是谁的事：装备页给定的人优先，其次此刻装着它的队员；都没有＝null
static func wearer(item):
	if viewer is XActor:
		return viewer
	var s := XState.current
	if s == null or not (item is Dictionary):
		return null
	var iid := str(item.get("instanceId", ""))
	for m in s.members():
		if m is XActor:
			for e in m.equips:
				if e is Dictionary and not e.is_empty() and (is_same(e, item) or (iid != "" and str(e.get("instanceId", "")) == iid)):
					return m
	return null
