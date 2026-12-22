class_name XTianqiWeakCard
extends RefCounted
## 【cc·T855·未经审查】弱者专属词条的卡面文字（装备卡、图鉴、战斗提示共用；设计稿 v0.6 第十二节，D67）。
## 只读 weak_affix_table.json 的条目，不改结算。每个人只要在自己的条目里填：
##   "name": "土钉"            定名（D110，一字不改）
##   "card": "土锥术威力略减……"  卡面正文，一整段纯文字，不带颜色码、不带人名（人名由这里从 actor 取）、不带 Markdown 转义
##   "tips": ["……"]           可选：只在装备详情里另列的补充句（饰品联动、前置技能），一句一项
## 规矩：条目关着（enabled false）、不在天启篇档、词条键不认识：一行都不出；别人装着或没人装着看：照出，文字变灰（D67 只本人生效）。

const GREY := Color("8a8a8a")
const GREY_CSS := "#8a8a8a"
const TITLE_CSS := "#ffd65a"
const TEXT_CSS := "#ffe9b0"


## 这一条能不能给玩家看：开着、天启篇档、填了卡面
static func shown(key: String, s = null) -> bool:
	return key != "" and XTianqiWeakAffix.on(s) and XTianqiWeakAffix.enabled(key) and str(XTianqiWeakAffix.entry(key).get("card", "")) != ""


## 这件装备上的专属卡面：{}＝不显示；否则 {key, name, owner, gray, title, card, tips}。a：看的是谁身上（null＝没有人，按不生效变灰）
static func of_item(item, a = null, s = null) -> Dictionary:
	var k := XTianqiWeakAffix.item_key(item)
	if not shown(k, s):
		return {}
	var e := XTianqiWeakAffix.entry(k)
	var gray := bool(XTianqiWeakAffix.text_state(item, a, s).gray)
	var who := owner_name(k)
	return {"key": k, "name": str(e.get("name", "")), "owner": who, "gray": gray,
		"title": "专属·%s（仅%s生效）" % [str(e.get("name", "")), who], "card": str(e.card), "tips": (e.get("tips", []) as Array).duplicate()}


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
				"title": "专属·%s" % str(e.get("name", "")), "card": str(e.card), "tips": (e.get("tips", []) as Array).duplicate()}
	return {}
