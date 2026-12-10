class_name XRedeemCode
extends RefCounted
## 【小A·T786·未经审查】通用兑换码系统（Kyo 12-09 事项 159）：主菜单统一入口＋每周四锻造锤通用码；
## 洪荒称号码（T493／T508）一并迁入统一配置表 modes/xiyou/redeem_codes.json，洪荒碑旧入口与原有行为保持不变。
## 只在西游档生效；天启篇存档（XTianqi.active）不显示入口、不能兑换。
##
## 码配置表（res://modes/xiyou/redeem_codes.json）：仓库只放 sha256(salt|规范化码) 的 64 位小写十六进制哈希，
## 码原文不进仓库、日志、交付单、截图。每条可配：
## - hash：64 位十六进制哈希
## - salt：哈希盐（默认 "redeem-v1"；洪荒旧码保留 "honghuang-redeem-v2"）
## - rule：
##   - "once_device"：按设备永久一次性（带 titles 时委托 XHonghuangTitles，行为与 T508 完全一致；带 items 时按本机封存记）
##   - "weekly"：按设备本地日期每周指定星期（weekday：ISO 1=周一…4=周四…7=周日）限兑一次，
##     本周记号为 ISO 年＋周号（"YYYY-Www"），记在本机封存文件 <存档目录>/redeem_records.ksv 里（不进存档），
##     兑过的周号列表只追加；奖励直接发进当前存档背包。
##
## 本机封存文件 <存档目录>/redeem_records.ksv：
## - 用 XSaveSeal（AES＋HMAC）封存，带 machine＝sha256(MACHINE_SALT|OS.get_unique_id())。
## - 与洪荒称号「白名单」不同，本文件是「已兑防重记录」：
##   - 文件不存在：首次兑换，正常放行并新建封存文件；
##   - 文件存在但校验失败（篡改字节、换成明文、JSON 损坏、拷自其他设备）：拒绝兑换，不发奖励、不动原文件；
##   - 设备 ID 取不到、缺少封存密钥或写盘失败：先写盘确认成功再发奖，写不了时不发奖、提示稍后重试。
##
## 已知单机防不住手动改系统时间（Kyo 知情），不做联网校时。
## 回退开关 ENABLED＝false：主菜单（新／旧皮肤）隐藏「兑换码」入口，不能兑换（本机封存文件原样留着）。

static var ENABLED := true

const CODES_PATH := "res://modes/xiyou/redeem_codes.json"
const DEFAULT_SALT := "redeem-v1"
const LOCAL_FILE := "redeem_records.ksv"
const MACHINE_SALT := "redeem-machine-v1"
const HAMMER_ITEM_ID := 2867
const WEEKDAY_NAMES := ["", "周一", "周二", "周三", "周四", "周五", "周六", "周日"]

## 玩家可见文字（待小A 文字审；不写「西游档」）
const ENTRY_NAME := "兑换码"
const ENTRY_DESC := "输入兑换码领取奖励"
const DIALOG_TITLE := "兑换码"
const INPUT_PLACEHOLDER := "请输入兑换码"
const BTN_REDEEM := "兑换"
const BTN_CLOSE := "关闭"
const MSG_INVALID := "兑换码不正确，请核对后重试。"
const MSG_WRONG_DAY := "该兑换码仅限每%s使用。"
const MSG_USED_WEEK := "本机本周已兑换过该兑换码，请下%s再来。"
const MSG_USED_ONCE := "本机已兑换过该兑换码。"
const MSG_OK_ITEMS := "兑换成功！获得%s。\n奖励已放入当前背包，请记得存档。"
const MSG_RETRY := "兑换记录暂时无法保存，请稍后重试。"
const MSG_TAMPERED := "兑换记录校验异常，暂时无法兑换，请稍后重试。"
const MSG_BAG_FULL := "背包中该物品数量已达上限，请清理后再试。"
const MSG_UNAVAILABLE := "当前无法使用兑换码。"

## 测试钩子：非 null 时替代配置文件表
static var codes_override = null
static var _codes = null
## 测试钩子：非空字典（{"year": y, "month": m, "day": d}）时替代设备本地日期
static var date_override: Dictionary = {}
## 测试钩子：替代设备 ID／模拟缺失／模拟写盘失败
static var machine_id_override := ""
static var machine_id_missing := false
static var write_fail_for_test := false


static func on(s = null) -> bool:
	var st = s if s != null else XState.current
	return ENABLED and st != null and not XTianqi.active(st)


## 规范化：大写、去掉空格、横线等非字母数字字符（与 XHonghuangTitles.normalize 及生成工具完全一致）
static func normalize(code: String) -> String:
	var out := ""
	for ch in code.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out


static func code_hash(code: String, salt := DEFAULT_SALT) -> String:
	return ("%s|%s" % [salt, normalize(code)]).sha256_text()


static func reload_codes() -> void:
	_codes = null


static func codes() -> Array:
	if codes_override != null:
		return codes_override
	if _codes == null:
		_codes = []
		if FileAccess.file_exists(CODES_PATH):
			var d = JSON.parse_string(FileAccess.get_file_as_string(CODES_PATH))
			if d is Dictionary and d.get("codes") is Array:
				_codes = (d.codes as Array).filter(func(e): return e is Dictionary and str(e.get("hash", "")).length() == 64)
	return _codes


# ---- ISO 8601 本地日期／星期／周号 ----

## 公历 (y, m, d) → 儒略日数（Fliegel & Van Flandern；全正整数运算，无时区／夏令时误差）
static func _jdn(y: int, m: int, d: int) -> int:
	var a := (14 - m) / 12
	var y2 := y + 4800 - a
	var m2 := m + 12 * a - 3
	return d + (153 * m2 + 2) / 5 + 365 * y2 + y2 / 4 - y2 / 100 + y2 / 400 - 32045


## ISO 星期：1=周一 … 4=周四 … 7=周日
static func iso_weekday(y: int, m: int, d: int) -> int:
	return (_jdn(y, m, d) % 7) + 1


## ISO 年＋周号，如 "2026-W50"（跨年周归该周周四所属的公历年）
static func iso_week_key(y: int, m: int, d: int) -> String:
	var j := _jdn(y, m, d)
	var wd := (j % 7) + 1
	var thu := j + (4 - wd)
	var iso_y := y
	if thu < _jdn(y, 1, 1):
		iso_y = y - 1
	elif thu >= _jdn(y + 1, 1, 1):
		iso_y = y + 1
	var j4 := _jdn(iso_y, 1, 4)
	var w1_thu := j4 + (4 - ((j4 % 7) + 1))
	var iso_w := (thu - w1_thu) / 7 + 1
	return "%04d-W%02d" % [iso_y, iso_w]


static func weekday_name(wd: int) -> String:
	return WEEKDAY_NAMES[wd] if wd >= 1 and wd <= 7 else "周四"


## 当前设备本地日期 {"year": int, "month": int, "day": int}
static func today() -> Dictionary:
	if not date_override.is_empty():
		return {
			"year": int(date_override.get("year", 2026)),
			"month": int(date_override.get("month", 1)),
			"day": int(date_override.get("day", 1)),
		}
	var dt := Time.get_datetime_dict_from_system(false)
	return {"year": int(dt.year), "month": int(dt.month), "day": int(dt.day)}


# ---- 本机封存文件 ----

static func local_path() -> String:
	return XSave.dir().path_join(LOCAL_FILE)


static func _raw_id() -> String:
	if machine_id_missing:
		return ""
	if machine_id_override != "":
		return machine_id_override
	return OS.get_unique_id()


static func machine_tag() -> String:
	var id := _raw_id()
	if id.strip_edges() == "":
		return ""
	return ("%s|%s" % [MACHINE_SALT, id]).sha256_text()


static func _can_seal() -> bool:
	return not XSaveSeal.seal("{}").is_empty()


## 读本机记录：返回 {status: "missing"|"ok"|"invalid", weekly: Dictionary, once: Array}
## 文件不存在 → missing；文件存在但签名错／明文／损坏／非本机 → invalid（调用方拒绝兑换、不动原文件）
static func read_local() -> Dictionary:
	var p := local_path()
	if not FileAccess.file_exists(p):
		return {"status": "missing", "weekly": {}, "once": []}
	var tag := machine_tag()
	if tag == "":
		return {"status": "invalid", "weekly": {}, "once": []}
	var r := XSaveSeal.read(p)
	if str(r.get("status", "")) != "sealed":
		return {"status": "invalid", "weekly": {}, "once": []}
	var d = JSON.parse_string(str(r.text))
	if not d is Dictionary or str(d.get("machine", "")) != tag:
		return {"status": "invalid", "weekly": {}, "once": []}
	var weekly := {}
	if d.get("weekly") is Dictionary:
		for k in d.weekly:
			if k is String and d.weekly[k] is Array:
				weekly[k] = (d.weekly[k] as Array).filter(func(w): return w is String)
	var once := []
	if d.get("once") is Array:
		once = (d.once as Array).filter(func(h): return h is String)
	return {"status": "ok", "weekly": weekly, "once": once}


static func _write_local(weekly: Dictionary, once: Array) -> bool:
	var tag := machine_tag()
	if tag == "" or write_fail_for_test:
		return false
	var text := JSON.stringify({"weekly": weekly, "once": once, "machine": tag})
	return XSaveSeal.write_file(local_path(), text)


# ---- 查表与兑换 ----

static func _entry_salt(entry: Dictionary) -> String:
	var s := str(entry.get("salt", ""))
	if s != "":
		return s
	if entry.get("titles") is Array:
		return XHonghuangTitles.SALT
	return DEFAULT_SALT


static func _find_entry(norm_code: String) -> Dictionary:
	var hashes := {}
	for e in codes():
		if not e is Dictionary:
			continue
		var salt := _entry_salt(e)
		if not hashes.has(salt):
			hashes[salt] = ("%s|%s" % [salt, norm_code]).sha256_text()
		if str(e.get("hash", "")) == hashes[salt]:
			return e
	# 测试兼容：只设置了 XHonghuangTitles.codes_override 时也能从主菜单找到
	if codes_override == null and XHonghuangTitles.codes_override != null:
		var hh := ("%s|%s" % [XHonghuangTitles.SALT, norm_code]).sha256_text()
		for e in XHonghuangTitles.codes_override:
			if e is Dictionary and str(e.get("hash", "")) == hh:
				return e
	return {}


static func _item_name(id: int) -> String:
	var rec := XDB.rec("Items", id)
	var nm := str(rec.get("name", ""))
	return nm if nm != "" else ("物品#%d" % id)


static func _parse_items(entry: Dictionary) -> Array:
	var out := []
	var raw = entry.get("items", [])
	if not raw is Array:
		return out
	for it in raw:
		if it is Dictionary:
			var id := int(it.get("id", 0))
			var cnt := int(it.get("count", 0))
			if id > 0 and cnt > 0:
				out.append({"id": id, "count": cnt})
	return out


static func _bag_can_hold(s, items: Array) -> bool:
	var totals := {}
	for it in items:
		totals[it.id] = int(totals.get(it.id, 0)) + int(it.count)
	for id in totals:
		if s.item_count(id) + int(totals[id]) > XState.item_max(id):
			return false
	return true


static func _grant_items(s, items: Array) -> Array:
	var parts := []
	for it in items:
		s.gain_item(int(it.id), int(it.count))
		parts.append("%s×%d" % [_item_name(int(it.id)), int(it.count)])
	return parts


## 通用兑换入口：返回 {ok: bool, reason: String, text: String, items?: Array, titles?: Array, week?: String}
static func redeem(s, code: String) -> Dictionary:
	if not on(s):
		return {"ok": false, "reason": "unavailable", "text": MSG_UNAVAILABLE}
	var norm := normalize(code)
	if norm == "":
		return {"ok": false, "reason": "invalid", "text": MSG_INVALID}
	var entry := _find_entry(norm)
	if entry.is_empty():
		return {"ok": false, "reason": "invalid", "text": MSG_INVALID}
	# 洪荒称号码：委托 XHonghuangTitles（行为与洪荒碑完全一致）
	if entry.get("titles") is Array and not (entry.get("titles") as Array).is_empty():
		var r := XHonghuangTitles.redeem_entry(s, entry)
		r["reason"] = "ok" if r.get("ok", false) else "title_error"
		return r
	var rule := str(entry.get("rule", "once_device"))
	match rule:
		"weekly":
			return _redeem_weekly(s, entry)
		"once_device":
			return _redeem_once_items(s, entry)
	return {"ok": false, "reason": "invalid", "text": MSG_INVALID}


static func _redeem_weekly(s, entry: Dictionary) -> Dictionary:
	var items := _parse_items(entry)
	if items.is_empty():
		return {"ok": false, "reason": "invalid", "text": MSG_INVALID}
	var want_wd := int(entry.get("weekday", 4))
	var dt := today()
	var wd := iso_weekday(int(dt.year), int(dt.month), int(dt.day))
	if wd != want_wd:
		return {"ok": false, "reason": "wrong_day", "text": MSG_WRONG_DAY % weekday_name(want_wd)}
	if not _can_seal() or machine_tag() == "":
		return {"ok": false, "reason": "retry", "text": MSG_RETRY}
	var loc := read_local()
	if loc.status == "invalid":
		return {"ok": false, "reason": "tampered", "text": MSG_TAMPERED}
	var h := str(entry.hash)
	var week := iso_week_key(int(dt.year), int(dt.month), int(dt.day))
	var weekly: Dictionary = (loc.weekly as Dictionary).duplicate(true)
	var weeks: Array = (weekly.get(h, []) as Array).duplicate()
	if weeks.has(week):
		return {"ok": false, "reason": "used_week", "text": MSG_USED_WEEK % weekday_name(want_wd)}
	if not _bag_can_hold(s, items):
		return {"ok": false, "reason": "bag_full", "text": MSG_BAG_FULL}
	# 先只追加本周记号并写入本机封存文件，确认写盘成功后再发道具
	weeks.append(week)
	weekly[h] = weeks
	if not _write_local(weekly, loc.once as Array):
		return {"ok": false, "reason": "retry", "text": MSG_RETRY}
	var parts := _grant_items(s, items)
	return {
		"ok": true,
		"reason": "ok",
		"text": MSG_OK_ITEMS % "、".join(parts),
		"items": items.duplicate(true),
		"week": week,
	}


static func _redeem_once_items(s, entry: Dictionary) -> Dictionary:
	var items := _parse_items(entry)
	if items.is_empty():
		return {"ok": false, "reason": "invalid", "text": MSG_INVALID}
	if not _can_seal() or machine_tag() == "":
		return {"ok": false, "reason": "retry", "text": MSG_RETRY}
	var loc := read_local()
	if loc.status == "invalid":
		return {"ok": false, "reason": "tampered", "text": MSG_TAMPERED}
	var h := str(entry.hash)
	var once: Array = (loc.once as Array).duplicate()
	if once.has(h):
		return {"ok": false, "reason": "used_once", "text": MSG_USED_ONCE}
	if not _bag_can_hold(s, items):
		return {"ok": false, "reason": "bag_full", "text": MSG_BAG_FULL}
	once.append(h)
	if not _write_local(loc.weekly as Dictionary, once):
		return {"ok": false, "reason": "retry", "text": MSG_RETRY}
	var parts := _grant_items(s, items)
	return {
		"ok": true,
		"reason": "ok",
		"text": MSG_OK_ITEMS % "、".join(parts),
		"items": items.duplicate(true),
	}
