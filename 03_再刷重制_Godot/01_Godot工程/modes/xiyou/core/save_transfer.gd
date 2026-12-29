class_name XSaveTransfer
extends RefCounted
## 存档导出／导入（平台三期，cc BP 2026-11-06）。安卓沙盒里玩家拿不到 user:// 的存档，原版二合一包
## （Codex_AndroidTouchSettings.js exportSave／prepareJSONImport）在标题右上放「导入存档」「导出存档」：
## 导出＝选已有存档 → 系统「另存为」写一个 JSON（format kyo-save-json-v1，data 是整份存档）；
## 导入＝先选 JSON 文件、检查格式，再选存档位写入。只在标题页能用（原版：请先保存并返回标题）。
## 这里同样包一层 {format, game, slot, exportedAt, data}，但 data 是重制版自己的存档（XSave），
## 所以 format／game 另取名字；原版 MV 的 JSON 存档认得出来，但照规矩不读（不迁移 MV 旧存档）。
## 文件选择走 DisplayServer.file_dialog_show（安卓是系统 SAF，返回的 content:// 可以直接给 FileAccess）。
## 导入到已有存档的格时，先把那格原样复制成 save_N.json.before_import_<时间>.json 再写（可找回）。
## 原版导入还会带 aux（魔冠、云裳在存档外的成长记录），云裳暂未做；西游档头顶账本自 T745（D326）起随导出附带并在导入时还原（O-208／O-715）。

const FORMAT := "kyo-remake-save-json-v1"
## 封存（XSaveSeal，D28）开着时的导出格式：外层 JSON 照旧，存档本身是封存字节的 base64（sealed），改了就导不进来
const FORMAT_SEALED := "kyo-remake-save-sealed-v2"
## O-497：没签名的导出文件（旧版 v1 明文导出、直接一份明文存档）照收，导入时写成封存格式（Kyo 11-15 D37：老玩家的备份不作废）。
## 代价：改过的明文导出也能这样导进来（封存只管住游戏自己写的文件）。false＝封存开着时不收没签名的导出。
static var ACCEPT_PLAIN_IMPORT := true
const GAME := "org.kyo.xiyou.remake"
## 启封独立包（T989）的导出文件用自己的标识：西游版（含已发出去的老包）本来就只收 GAME，读到启封的会说不是本游戏的存档
const QIFENG_GAME := "org.kyo.tianqi.qifeng"
const NOT_QIFENG_TEXT := "这不是《再刷天启篇：启封》的存档，不能导入"
## 原版二合一包的格式名（认出来给明确提示）
const MV_FORMAT := "kyo-save-json-v1"
const FILTERS := ["*.json;JSON 存档;application/json"]

## O-206：导入覆盖已有存档前先备份那一格（原版直接覆盖）。false＝照原版直接覆盖。
static var BACKUP_BEFORE_IMPORT := true
## 测试用：代替 DisplayServer.file_dialog_show（参数同它的 mode、filename、callback）。
static var dialog_override := Callable()
## 测试用：非负时只写得进前 N 字节（满盘）
static var write_limit_for_tests := -1


static func game_id() -> String:
	return QIFENG_GAME if ReleaseEntry.is_qifeng() else GAME


## 启封独立包只收启封开局的存档（没包外层的裸存档认不出出处，按内容判断）；西游版不拦，照旧。
static func wrong_edition(data) -> bool:
	return ReleaseEntry.is_qifeng() and not is_tianqi_data(data)


static func can_pick_files() -> bool:
	return dialog_override.is_valid() or DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


## 打开系统文件选择；callback(path: String)，取消或失败时 path 为 ""。返回是否打开了。
static func pick(save_mode: bool, filename: String, callback: Callable) -> bool:
	var mode := DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if save_mode else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	var done := func(status: bool, paths: PackedStringArray, _filter: int):
		callback.call(paths[0] if status and not paths.is_empty() else "")
	if dialog_override.is_valid():
		dialog_override.call(mode, filename, done)  # 测试按 file_dialog_show 的三个参数回调
		return true
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		return false
	return DisplayServer.file_dialog_show("导出存档" if save_mode else "导入存档", "", filename, false, mode, FILTERS, done) == OK


## 导出文件的默认名：天启篇开局建的档叫「再刷一把天启篇存档」，其余照旧「再刷重制存档」（文字审 18-005）。
## 只是系统「另存为」框里的建议名：导入只看 JSON 里的 format／game，不看文件名，旧名字导出的文件照样导得进。
static func file_name(slot: int, tianqi := false) -> String:
	return "%s%02d_%s.json" % [ReleaseEntry.file_name() + "_存档" if ReleaseEntry.is_qifeng() else "再刷一把天启篇存档" if tianqi else "再刷重制存档", slot,
		Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")]


## 存档原文（XSave 写盘的字典）是不是天启篇开局建的档：与 XTianqi.active 同口径（flags.tianqi.rules ≥ 1）
static func is_tianqi_data(d) -> bool:
	if not (d is Dictionary) or not (d.get("flags") is Dictionary):
		return false
	var tq = d.flags.get("tianqi")
	return tq is Dictionary and int(tq.get("rules", 0)) >= 1


## 某格存档包成导出 JSON：{"text", "tianqi" 是不是天启篇档}；格空或存档坏了返回 {"error": 原因}。
static func export_text(slot: int) -> Dictionary:
	if not XSave.exists(slot):
		return {"error": "这一格没有存档"}
	var r := XSave.read_file(XSave.path(slot))
	if str(r.status) == "failed":
		return {"error": XSaveSeal.FAIL_TEXT}
	var d = XSave._parse(r.text)
	if not XSave.valid_data(d):
		return {"error": "存档为空或损坏"}
	var is_tq := is_tianqi_data(d)
	var crown := {} if is_tq else XDemonCrown.export_profile_bundle(d, str(r.text))
	if XSaveSeal.active_now():
		# valid_data 会就地还原同档去重，导出原文（读出来的那份字）再封一次，内容与存档一字不差
		var wrap := {"format": FORMAT_SEALED, "game": game_id(), "slot": slot,
			"exportedAt": Time.get_datetime_string_from_system(), "sealed": Marshalls.raw_to_base64(XSaveSeal.seal(str(r.text)))}
		if not crown.is_empty():
			wrap["crownSealed"] = Marshalls.raw_to_base64(XSaveSeal.seal(JSON.stringify(crown)))
		return {"text": JSON.stringify(wrap), "tianqi": is_tq}
	if not crown.is_empty() and d.get("flags") is Dictionary and str(d.flags.get(XDemonCrown.PROFILE_FLAG, "")) == "":
		# T745 R1（P2-3）：明文导出的 data 是解析后的字典，导入端算不出原文身份；把档案编号写进导出那份（游戏下次存档本来也会写上），两端按编号对得上
		d = d.duplicate(false)
		d["flags"] = (d.flags as Dictionary).duplicate(false)
		d.flags[XDemonCrown.PROFILE_FLAG] = str(crown.profileId)
	var plain_wrap := {"format": FORMAT, "game": game_id(), "slot": slot,
		"exportedAt": Time.get_datetime_string_from_system(), "data": d}
	if not crown.is_empty():
		plain_wrap["crown"] = crown
	return {"text": JSON.stringify(plain_wrap), "tianqi": is_tq}


## 把导出 JSON 写到选好的位置。返回出错原因，成功为 ""。写完读回逐字节核对；普通路径先写旁边再替换，写不进时那里原有的文件不动。
## 安卓是 content:// 地址：不能改名（引擎 SAFData.rename 恒为 false），只能直接写进去，核对不上就删。
static func write_file(path: String, text: String) -> String:
	var bytes := text.to_utf8_buffer()
	if not path.begins_with("content://"):
		return "" if XSafeFile.write(path, bytes, XSafeFile.json_state, write_limit_for_tests) else "无法写入所选路径，请检查磁盘剩余空间，或更换保存位置后重试。"
	return _write_direct(path, bytes)


static func _write_direct(path: String, bytes: PackedByteArray) -> String:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "写不进这个位置（%s）" % error_string(FileAccess.get_open_error())
	f.store_buffer(bytes if write_limit_for_tests < 0 else bytes.slice(0, write_limit_for_tests))
	f.close()
	# 小文件写不进时 store、flush、get_error 都不报，只有关掉再读回来才知道
	if FileAccess.get_file_as_bytes(path) == bytes:
		return ""
	if DirAccess.remove_absolute(path) == OK:
		return "写入内容校验不一致，请检查剩余空间，或更换保存位置后重试。"
	return "写入内容校验不一致，目标位置可能残留不完整的文件，请手动删除后，检查剩余空间或更换保存位置重试。"


## 读选好的文件并检查：{"data": 存档} 或 {"error": 原因}。也接受直接是一份重制版存档（没包外层）。
static func read_import(path: String) -> Dictionary:
	if path == "":
		return {"error": "没有选文件"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"error": "打不开这个文件（%s）" % error_string(FileAccess.get_open_error())}
	if f.get_length() > XSaveSeal.MAX_FILE:  # 导入文件大小上限（co 甲档核查 P2②）
		f.close()
		return {"error": "文件太大，不是本游戏的存档"}
	var bytes := f.get_buffer(f.get_length())
	f.close()
	var got := _parse_sealed(bytes) if XSaveSeal.is_sealed(bytes) else parse_import(bytes.get_string_from_utf8())  # 封存格式的存档文件／JSON
	if got.has("data") and wrong_edition(got.data):
		return {"error": NOT_QIFENG_TEXT}
	if got.has("data") and XTianqiZhengdaoWipe.import_blocked(got.data):  # T627：证道档不收（选格页之前就拦）
		return {"error": XTianqiZhengdaoWipe.IMPORT_BLOCKED_TEXT}
	return got


static func _parse_sealed(bytes: PackedByteArray, raw_out: Array = []) -> Dictionary:
	var r := XSaveSeal.unseal(bytes)
	if not r.ok:
		return {"error": XSaveSeal.FAIL_TEXT + "：这个存档文件被改动过或已损坏，不能导入"}
	var data = XSave._parse(r.text)
	if not XSave.valid_data(data):
		return {"error": "JSON 缺少完整的游戏存档数据，或是更新版本的存档"}
	raw_out.append(str(r.text))
	return {"data": data}


static func _parse_crown_sealed(value: Dictionary, data: Dictionary, raw_save_text: String) -> Dictionary:
	if not value.has("crownSealed") or not XDemonCrown.CROSS_SAVE_FIX or is_tianqi_data(data):
		return {}
	if not value.get("crownSealed") is String:
		return {"error": XSaveSeal.FAIL_TEXT + "：\"头顶\"成长记录格式不对，不能导入"}
	var raw := Marshalls.base64_to_raw(str(value.get("crownSealed", "")))
	var ur := XSaveSeal.unseal(raw)
	if not ur.ok:
		return {"error": XSaveSeal.FAIL_TEXT + "：\"头顶\"成长记录被改动过或已损坏，不能导入"}
	var parsed = XSave._parse(str(ur.text))
	var why := XDemonCrown.validate_import_bundle(parsed, data, raw_save_text)
	if why != "":
		return {"error": why}
	return {"crown": parsed}


static func parse_import(text: String) -> Dictionary:
	var json := JSON.new()  # 不用 JSON.parse_string：坏文件会往日志打 ERROR
	var value = json.data if json.parse(text) == OK else null
	if not (value is Dictionary):
		return {"error": "这不是 JSON 存档"}
	var data = value
	var crown := {}
	if value.has("format"):
		if str(value.format) == MV_FORMAT:
			return {"error": "这是原版（西游 MOD）的存档，重制版读不了原版存档"}
		if ReleaseEntry.is_qifeng() and str(value.get("game", "")) == GAME:
			return {"error": NOT_QIFENG_TEXT}
		if str(value.get("game", "")) != game_id() or not str(value.format) in [FORMAT, FORMAT_SEALED]:
			return {"error": "这不是本游戏的 JSON 存档"}
		if str(value.format) == FORMAT_SEALED:
			var raw := Marshalls.base64_to_raw(str(value.get("sealed", ""))) if value.get("sealed") is String else PackedByteArray()
			var raw_save := []
			var got := _parse_sealed(raw, raw_save)
			if got.has("error"):
				return got
			var cr := _parse_crown_sealed(value, got.data, str(raw_save[0]) if not raw_save.is_empty() else "")
			if cr.has("error"):
				return cr
			if cr.has("crown"):
				got["crown"] = cr.crown
			return got
		data = value.get("data")
	if XSaveSeal.active_now() and not ACCEPT_PLAIN_IMPORT:
		return {"error": "这是旧版本导出的存档（没有签名），不能导入；请用当前版本重新导出"}
	if not XSave.valid_data(data):
		return {"error": "JSON 缺少完整的游戏存档数据，或是更新版本的存档"}
	if XSaveSeal.active_now():
		XHonghuangTitles.strip_unsealed(data)  # T493 返修 P1-1：没签名的明文导入不带洪荒首证／洪荒·阿夜（只能兑换码给）
	elif XDemonCrown.CROSS_SAVE_FIX and not is_tianqi_data(data) and value.has("format") and value.has("crown"):
		var why := XDemonCrown.validate_import_bundle(value.get("crown"), data, "")
		if why != "":
			return {"error": why}
		crown = value.get("crown")
	var out := {"data": data}
	if not crown.is_empty():
		out["crown"] = crown
	return out


## 写进第 slot 格。那格有档时先原样复制一份 .before_import_<时间>.json。返回出错原因，成功为 ""。
static func import_to(slot: int, data: Dictionary, crown: Dictionary = {}) -> String:
	if slot < 1 or slot > XSave.SLOTS:
		return "存档位不对"
	if wrong_edition(data):
		return NOT_QIFENG_TEXT
	if XTianqiZhengdaoWipe.import_blocked(data):  # T627：写入入口再拦一道（不经 read_import 直接调的也不写）
		return XTianqiZhengdaoWipe.IMPORT_BLOCKED_TEXT
	# T745 R1（P2-2）：存档与头顶账本按一笔走——先算好两份（不写盘），写盘时先账本后存档，存档写失败把账本退回原样
	var plan := XDemonCrown.plan_import(data, crown) if XDemonCrown.CROSS_SAVE_FIX and not is_tianqi_data(data) else {"data": data, "ledger": null}
	if plan.has("error"):
		return str(plan.error)
	if DirAccess.make_dir_recursive_absolute(XSave.dir()) != OK:
		return "建不了存档目录"
	var target := XSave.path(slot)
	# 校验失败的旧档（D28）：不管备不备份，先改名成唯一的 .failed_<时间>，不进导入备份的自动清理（co 甲档核查 P2①）
	if not XSaveSeal.quarantine_if_failed(target):
		return "原来那格存档校验失败、留不下来，没有导入"
	if BACKUP_BEFORE_IMPORT and FileAccess.file_exists(target):
		# 同一秒导入两次不再盖掉上一份备份：重名加 _2、_3……（仍以 .json 结尾，清理照旧按时间留最近几份）
		var keep := XSaveSeal.unique_name("%s.before_import_%s" % [target, Time.get_datetime_string_from_system().replace(":", "")], ".json")
		if DirAccess.copy_absolute(target, keep) != OK or FileAccess.get_file_as_bytes(keep) != FileAccess.get_file_as_bytes(target):
			return "原来那格存档备份不了，没有导入"
	var undo := {}
	if plan.get("ledger") is Dictionary:
		undo = XDemonCrown.ledger_undo_point()
		if not XDemonCrown.save_ledger(plan.ledger):
			XDemonCrown.forget_ledger()
			return XDemonCrown.IMPORT_LEDGER_FAIL_TEXT
	if not XSaveSeal.write_file(target, JSON.stringify(plan.data)):  # .ksv 封存、.json 明文；读回核对后才替换
		if not undo.is_empty() and not XDemonCrown.restore_ledger(undo):
			return "替换存档失败，\"头顶\"成长记录也没能退回原样"
		return "替换存档失败"
	XSaveSlim.forget(target)  # 这格换成了导入的内容：瘦没瘦过下次存档重新看
	XSaveSlim.prune_import_backups(target)  # 导入前的备份每格只留最近几份（XSaveSlim.IMPORT_BACKUPS）
	return ""
