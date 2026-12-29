class_name XTianqiWelfare
extends RefCounted
## T968 / D554：启封方桌执事的赠礼、兑换与身份登记。

const MAP := 4
const EVENT_ID := 101
const CELL := Vector2i(17, 9)
const NAME := "方桌执事 卡勒斯"
const FACE := "SF_People2"
const FACE_INDEX := 1
const SPEAKER := "\\n<方桌执事 卡勒斯>"
const SECTION := "welfare"
const LEAVE := "离开"
const BACK := "返回"
const GREETING := "方桌的赠礼与名号，都记在这本名册上。请说来意。"
const GIFT_PROMPT := "请核对名册。已交付的赠礼，仍会留在册中。"
const RECEIVED := "赠礼已交付。名册上记下了这一笔。"
const ALREADY_RECEIVED := "这份赠礼已经交付，名册上有记录。"
const BAG_FULL := "行囊或精魂已近上限，留出空余后再来领取。"
const REDEEM_UNAVAILABLE := "兑换功能尚未开放。"
const NO_ACTORS := "名册上暂无可补领的角色。"
const ACTOR_PROMPT := "请核对已登记的角色。"
const ACTOR_UNAVAILABLE := "此人暂不能入队。"
const ACTOR_HELD := "此人已在你的队伍中。"
const ACTOR_LOW := "此人须在九死及以上难度方能入队。"
const NAME_PROMPT := "请写下要登记的名字。"
const NAME_SAVED := "名册已记下你的新名字。"

## 赠礼配置表。另发补偿时追加固定 key，已发放的 key 不重用。
const GIFTS := {
	"opening_pack": {"label": "开局补给", "gold": 5000000, "points": 4500, "items": {2530: 20, 2201: 26}},
	"xunbao_2": {"label": "寻宝诀下篇", "items": {2294: 1}},
}


static func intercepts(s, map_id: int, event_id: int) -> bool:
	return map_id == MAP and event_id == EVENT_ID and XTianqiHall.on(s)


static func cache_stale(data: Dictionary) -> bool:
	var events: Array = data.get("events", [])
	var has_welfare := events.size() > EVENT_ID and events[EVENT_ID] != null
	return has_welfare != intercepts(XState.current, MAP, EVENT_ID)


static func patch_map(map_id: int, data) -> void:
	if not intercepts(XState.current, map_id, EVENT_ID) or not data is Dictionary:
		return
	var events: Array = data.get("events", [])
	var guide: Dictionary = events[1]
	var pages: Array = guide.pages
	# 两页赠礼撤掉，原来的徽章问询页直接作为默认页。保留故事命令与此后的普通指引页。
	guide.pages = [pages[2], pages[3]]
	guide.pages[0].conditions.selfSwitchValid = false
	for page in guide.pages:
		page.list = _guide_commands(page.list)
	var page: Dictionary = guide.pages[0].duplicate(true)
	page.image = {"tileId": 0, "characterName": FACE, "characterIndex": FACE_INDEX, "direction": 2, "pattern": 1}
	page.directionFix = true
	page.list = [{"code": 0, "indent": 0, "parameters": []}]
	if events.size() <= EVENT_ID:
		events.resize(EVENT_ID + 1)
	events[EVENT_ID] = {"id": EVENT_ID, "name": NAME, "note": "", "pages": [page], "x": CELL.x, "y": CELL.y}


static func _guide_commands(commands: Array) -> Array:
	var result := []
	var excluded := ["更换称号", "我想改名字", "关于捕诱器"]
	var reindex := {}
	var skip_indent := -1
	for cmd in commands:
		var indent := int(cmd.indent)
		if skip_indent >= 0 and indent > skip_indent:
			continue
		skip_indent = -1
		match int(cmd.code):
			102:
				var labels := []
				for i in cmd.parameters[0].size():
					var label: String = cmd.parameters[0][i]
					if not excluded.has(label):
						reindex[i] = labels.size()
						labels.append(label)
				cmd.parameters[0] = labels
				cmd.parameters[1] = labels.size() - 1
			402:
				var original := int(cmd.parameters[0])
				if not reindex.has(original):
					skip_indent = indent
					continue
				cmd.parameters[0] = reindex[original]
		result.append(cmd)
	return result


static func fill(data: Dictionary) -> void:
	if not data.get("claimed") is Dictionary:
		data.claimed = {}


static func gift_rows(s: XState) -> Array:
	var out := []
	if not XTianqiHall.on(s):
		return out
	var data = XTianqiSave.peek(s, SECTION)
	var claimed: Dictionary = data.get("claimed", {}) if data is Dictionary else {}
	for already in [false, true]:
		for key in GIFTS:
			if bool(claimed.get(key, false)) == already:
				out.append([key, GIFTS[key].label + ("〔已领〕" if already else ""), already])
	return out


static func claim(s: XState, key: String) -> String:
	if not XTianqiHall.on(s) or not GIFTS.has(key):
		return ""
	var claimed: Dictionary = XTianqiSave.section(s, SECTION).claimed
	if claimed.get(key, false):
		return ALREADY_RECEIVED
	var gift: Dictionary = GIFTS[key]
	var gold := int(gift.get("gold", 0))
	var items: Dictionary = gift.get("items", {})
	if s.gold + gold > XState.GOLD_MAX:
		return BAG_FULL
	for id in items:
		if s.item_gain_blocked(id) or s.item_count(id) + int(items[id]) > XState.item_max(id):
			return BAG_FULL
	# 从简：整份赠礼只含精魂、积分和普通道具，预检后同步入账。引入异步奖励时再拆事务。
	claimed[key] = true
	if gold > 0:
		s.gain_gold(gold)
	var points := int(gift.get("points", 0))
	if points > 0:
		s.set_variable(XState.ECO_SCORE_VAR, s.variable(XState.ECO_SCORE_VAR) + points)
	for id in items:
		s.gain_item(id, int(items[id]))
	return RECEIVED


static func run(host, s: XState) -> void:
	var pending := gift_rows(s).filter(func(row): return not row[2]).size()
	var gifts_label := "待领取的赠礼（%d）" % pending if pending > 0 else "\\c[8]方桌赠礼（已领齐）\\c[0]"
	var labels := [gifts_label, "输入兑换码", "补领已解锁角色", "更换称号", "改名字", LEAVE]
	match await host.show_text_with_choices(FACE, FACE_INDEX, [SPEAKER + GREETING], labels, labels.size() - 1):
		0:
			await _gifts_menu(host, s)
		1:
			var dialog := XRedeemDialog.new()
			dialog.redeem_action = _redeem
			host._add_scene_page(dialog)
			await dialog.closed
			dialog.queue_free()
		2:
			await _actors_menu(host, s)
		3:
			await XDesignation.choose(MVInterpreter.new(host, MAP, EVENT_ID, []))
		4:
			var new_name: String = await host.input_text(NAME_PROMPT, s.actor_name)
			var trimmed := new_name.strip_edges()
			if not trimmed.is_empty() and trimmed != s.actor_name:
				s.actor_name = trimmed
				await _say(host, NAME_SAVED)


static func _gifts_menu(host, s: XState) -> void:
	var rows := gift_rows(s)
	var labels := rows.map(func(row): return row[1])
	labels.append(BACK)
	var chosen: int = await host.show_text_with_choices(FACE, FACE_INDEX, [SPEAKER + GIFT_PROMPT], labels, labels.size() - 1)
	if chosen >= 0 and chosen < rows.size():
		await _say(host, claim(s, rows[chosen][0]))


static func _redeem(_code: String) -> Dictionary:
	# 从简：接通输入弹窗，正式码表与本机封存接入后才受理，不登记临时资格。
	return {"ok": false, "text": REDEEM_UNAVAILABLE}


static func _actors_menu(host, s: XState) -> void:
	var id := XTianqiReid.ACTOR
	# 开发自选不算正式资格。里德的正式解锁来源接 v0.3 本机封存后，才开放入队。
	if not XTianqiPlaceholders.formally_unlocked(id):
		await _say(host, NO_ACTORS)
		return
	var difficulty := str(s.flags.tianqi.get("difficulty", ""))
	var eligible := difficulty in ["jiusi", "lianyu", "zhengdao"]
	var held := s.party.has(id) or s.saved_actors.has(id)
	var label := XTianqiPlaceholders.name_of(id)
	if held:
		label += "〔本档已入队〕"
	elif not eligible:
		label += "〔需九死及以上〕"
	var chosen: int = await host.show_text_with_choices(FACE, FACE_INDEX, [SPEAKER + ACTOR_PROMPT], [label, BACK], 1)
	if chosen == 0:
		await _say(host, ACTOR_HELD if held else ACTOR_UNAVAILABLE if eligible else ACTOR_LOW)


static func _say(host, line: String) -> void:
	await host.show_text(FACE, FACE_INDEX, [SPEAKER + line])
