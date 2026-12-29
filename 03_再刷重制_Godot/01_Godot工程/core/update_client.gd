class_name XUpdateClient
extends Node
## 自动更新第①批：读版本清单（联网）。挂在根节点下的单例，换场景不丢。
## - check()：依次读每个清单源的 channel.json 和 channel.sig，交给 XUpdateCheck 验签、判断该提示什么；
##   T153（Kyo 11-17：玩家都在国内）：按 channel_urls 的顺序读，第一份拿到且验签、格式都过的就用，后面的源不再请求；
##   读不到／超时／验签不过才退到下一个（Gitee → gh-proxy 代理的 GitHub raw → jsDelivr → GitHub raw）。国内玩家不用等 GitHub 超时。
##   结果放在 last 里并发 checked 信号。只发普通 GET，不带任何玩家信息；读到的内容只当数据。
## - auto_check()：进标题时调，一天最多静默查一次（记在 user://updates/check.json）；只在发行构建、非无头时真去查。
## - has_update()：给「检查更新」按钮亮红点用（上次查到有新版，且比现在运行的新）。
## 测试里把 fetcher 换成假的（url → 字节），不真联网。

signal checked(result: Dictionary)

const BootPatchScript := preload("res://core/boot_patch.gd")
const NODE_NAME := "UpdateClient"
const BUILD_INFO := "res://content/build_info.json"
const STAMP_FILE := "user://updates/check.json"
const TIMEOUT_SEC := 10.0
const DAY_SEC := 86400

## O-275 开关：false 回退为不联网（auto_check 不查；check 直接返回读不到）。
static var ENABLED := true
## 进标题自动查（每天一次）。false 只在点按钮时查。
static var AUTO := true
## 清单源，按顺序读，第一份验签通过的就用（T153）。Gitee 为主，GitHub 更新仓库经代理／CDN 当镜像，Gitee 不通才用。
## 镜像只管传字节，验签照旧：被篡改的清单验不过，换下一个。
static var channel_urls := default_urls()
const XIYOU_URLS: Array[String] = [
	"https://gitee.com/kyoluu/play-again_-xiyou_-kyo/raw/main/godot2/channel.json",
	XUpdateCheck.GH_PROXY + "https://raw.githubusercontent.com/luiluu/zaishuayiba-updates/main/godot2/channel.json",  # 第三方代理，挂了删这一行即可
	"https://cdn.jsdelivr.net/gh/luiluu/zaishuayiba-updates@main/godot2/channel.json",
	"https://raw.githubusercontent.com/luiluu/zaishuayiba-updates/main/godot2/channel.json",
]
## 启封独立包自己的通道（T989）：占位，还没开，空＝不联网（open() 为 false）。开的时候填启封自己的 channel.json 地址，不许用上面西游版的。
const QIFENG_URLS: Array[String] = []
static var public_key := XUpdateCheck.PUBLIC_KEY
static var stamp_path := STAMP_FILE

## 上一次 check 的结果（XUpdateCheck.evaluate 的返回）；没查过是空字典。
var last: Dictionary = {}
var checking := false
## 换掉联网：Callable(url: String) -> PackedByteArray（可以是协程）。空＝用 HTTPRequest。
var fetcher: Callable


static func default_urls() -> PackedStringArray:
	return PackedStringArray(QIFENG_URLS if ReleaseEntry.is_qifeng() else XIYOU_URLS)


## 能不能联网查：总开关开着，且这一版有通道地址。
static func open() -> bool:
	return ENABLED and not channel_urls.is_empty()


static func instance(tree: SceneTree) -> XUpdateClient:
	init_versions()
	var n := tree.root.get_node_or_null(NODE_NAME) as XUpdateClient
	if n == null:
		n = XUpdateClient.new()
		n.name = NODE_NAME
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child(n)
	return n


## 给 XUpdateCheck.version_of 填发行版本名和起算编号（只填一次）。
## build_info.json 带有效 releaseBase（正整数且 <= current_code）时以它为起算点，否则回落 base_code()。
static func init_versions() -> void:
	if XUpdateCheck.release_base == 0:
		XUpdateCheck.release_name = release_version()
		var rb := release_base_from_build_info()
		XUpdateCheck.release_base = rb if rb > 0 else base_code()


## 校验 build_info.json 的 releaseBase：仅接受正整数且不大于 cur_code；其余（缺失、字符串、布尔、小数、负数、0、大于 cur_code）返回 0（回落 base_code）。
static func parse_release_base(raw: Variant, cur_code: int) -> int:
	if cur_code <= 0:
		return 0
	var n := 0
	if raw is int:
		n = raw
	elif raw is float:
		if is_nan(raw) or is_inf(raw) or raw <= 0.0 or raw != floorf(raw) or raw > 2147483647.0:
			return 0
		n = int(raw)
	else:
		return 0
	return n if n > 0 and n <= cur_code else 0


## 从 build_info.json 读可选的 releaseBase；缺失或非法返回 0（由调用方回落 base_code）。
static func release_base_from_build_info(cur_code: int = -1, path: String = BUILD_INFO) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return 0
	var c := cur_code if cur_code > 0 else current_code()
	return parse_release_base(_edition_info(j.data).get("releaseBase"), c)


## build_info 里这一版自己的发行版本名、起算编号：西游版在最外层；启封在 "qifeng" 一项里（没有＝还没定，显示开发编号）。
static func _edition_info(d: Dictionary) -> Dictionary:
	if ReleaseEntry.edition == "":
		return d
	var own = d.get(ReleaseEntry.edition)
	return own if own is Dictionary else {}


## 发行版本名（build_info 的 releaseVersion，如 "0.01"）；开发版是 null／空。
static func release_version() -> String:
	if not FileAccess.file_exists(BUILD_INFO):
		return ""
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(BUILD_INFO)) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return ""
	var v = _edition_info(j.data).get("releaseVersion")
	return str(v).trim_prefix("v") if v is String else ""


## 安装包自带的开发编号（补丁载入前读到的）。
static func base_code() -> int:
	var b := int(BootPatchScript.result.get("base", 0))
	return b if b > 0 else BootPatchScript.base_code()


## 现在实际运行的开发编号：装了补丁就是补丁带来的 build_info 的号。
static func current_code() -> int:
	return BootPatchScript.base_code()


func _fetch(url: String) -> PackedByteArray:
	if fetcher.is_valid():
		return await fetcher.call(url)
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SEC
	http.max_redirects = 4
	add_child(http)
	var body := PackedByteArray()
	if http.request(url, PackedStringArray(["Accept: */*"])) == OK:
		var r: Array = await http.request_completed
		if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
			body = r[3]
	http.queue_free()
	return body


## 读清单并判断。同一时间只跑一轮；正在查时再调，等那一轮的结果。
func check() -> Dictionary:
	if checking:
		return await checked
	checking = true
	var manifest := {}
	if open():
		for url in channel_urls:
			var raw := await _fetch(url)
			if raw.is_empty():
				continue
			var sig := await _fetch(url.trim_suffix(".json") + ".sig")
			manifest = XUpdateCheck.pick_best([{"json": raw, "sig": sig}], public_key)  # 只这一份：验签、格式过了才算
			if not manifest.is_empty():
				break  # 前面的源能用就不再问后面的（T153）
	last = XUpdateCheck.evaluate(manifest, base_code(), current_code())
	# 已经登记了别的补丁、只差重启（pending_code()>0）时不退：那多半就是修正版，退了会把新登记抹掉（审查 78 P3-4）
	if last["revoked"] and XUpdateInstall.pending_code() == 0 and get_tree().root.find_child("UpdatePage", true, false) == null:
		XUpdateInstall.rollback(false, "已撤回")  # 静默检查时发现现在这版被撤回：直接退回上一份，下次启动生效（页面开着时由页面处理并说明）
	if last["state"] != XUpdateCheck.BAD:
		_save_stamp()
		XWhatsNew.note_check(last, current_code())  # 已是最新且就是现在这版：补记「本次更新内容」（整包首次启动、旧客户端装的补丁）
	checking = false
	checked.emit(last)
	return last


## 进标题时调：一天最多查一次；不满足条件什么都不做。返回这次有没有真去查。
func auto_check() -> bool:
	_load_stamp()
	if not open() or not AUTO or checking:
		return false
	if not ReleaseEntry.is_release() or DisplayServer.get_name() == "headless":
		return false
	if not due(_stamp_time(), int(Time.get_unix_time_from_system())):
		return false
	check()
	return true


## 离上次查到结果是否满一天（时钟被调回去也算到期）。
static func due(last_time: int, now: int) -> bool:
	return last_time <= 0 or now < last_time or now - last_time >= DAY_SEC


## 红点：上次查到的最新版比现在运行的新。
func has_update() -> bool:
	if last.is_empty():
		_load_stamp()
	if last.is_empty() or last.get("state") == XUpdateCheck.BAD:
		return false
	return int(last.get("code", 0)) > current_code()  # 比开发编号，不比版本号文字


func _stamp_time() -> int:
	var d = _read_stamp()
	return int(d.get("time", 0)) if typeof(d) == TYPE_DICTIONARY else 0


func _read_stamp() -> Variant:
	if not FileAccess.file_exists(stamp_path):
		return null
	var j := JSON.new()
	return j.data if j.parse(FileAccess.get_file_as_string(stamp_path)) == OK else null


## 启动后还没查过时，用上次记下的结果给红点（只留版本号、状态和更新说明，补丁地址每次现查，不信旧记录）。
## 说明也存（update-whatsnew）：免得旧记录恢复出「有新版本」却没有「更新内容」；更早写的记录没有 notes，照旧是空（更新框不列那一节）。
func _load_stamp() -> void:
	if not last.is_empty():
		return
	var d = _read_stamp()
	if typeof(d) == TYPE_DICTIONARY and d.get("version") is String and d.get("state") is String:
		last = {"state": XUpdateCheck.FULL if d["state"] != XUpdateCheck.LATEST else XUpdateCheck.LATEST,
			"current": XUpdateCheck.version_of(current_code()), "version": d["version"], "code": int(d.get("code", 0)),
			"date": str(d.get("date", "")), "notes": XWhatsNew.clean_notes(d.get("notes")), "patch": {}, "revoked": false, "stale": true}


func _save_stamp() -> void:
	var dir_err := DirAccess.make_dir_recursive_absolute(stamp_path.get_base_dir())
	if dir_err != OK:
		push_warning("XUpdateClient: 创建更新记录目录失败：%s（err=%d）" % [stamp_path.get_base_dir(), dir_err])
		return
	var bytes := JSON.stringify({"time": int(Time.get_unix_time_from_system()), "state": last["state"],
		"version": last["version"], "code": last["code"], "date": last["date"], "notes": Array(last.get("notes", PackedStringArray()))}).to_utf8_buffer()
	var tmp := stamp_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("XUpdateClient: 写入更新记录失败（无法打开）：%s（err=%d）" % [tmp, FileAccess.get_open_error()])
		return
	f.store_buffer(bytes)
	f.close()
	if FileAccess.get_file_as_bytes(tmp) != bytes or DirAccess.rename_absolute(tmp, stamp_path) != OK:
		DirAccess.remove_absolute(tmp)
		push_warning("XUpdateClient: 写入更新记录校验或替换失败：%s" % stamp_path)
