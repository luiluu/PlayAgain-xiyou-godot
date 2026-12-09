extends Node
## 【小A·T786·未经审查】主菜单兑换码入口＋每周四锻造锤通用码专项（仅使用假码，绝不含真实码原文）：
## 1. 规范化与哈希：小写／空格／横线规范化；与 07_开发环境/洪荒兑换码.py 固定测试向量一致；
##    仓库配置 modes/xiyou/redeem_codes.json 仅存 64 位十六进制哈希，无明文码；
## 2. ISO 周历边界：周一～周日判断、跨年周（2026-12-31 W53 → 2027-01-07 W01）；
## 3. 每周四锻造锤码：
##    - 周四能兑：当前存档背包 Item 2867 锻造锤 +5，提示含「获得锻造锤×5」与「记得存档」；
##    - 非周四（周一／二／三／五／六／日）不能兑，各有清楚提示，不写记录、不发锤子；
##    - 同周第二次不能兑（提示本周已兑），不发锤子；
##    - 换存档、新开档、删档重开（清存档后新建档）同周都不能再兑；
##    - 下周四（ISO 周号+1）又能兑，本机封存文件的周号列表只追加、保留上周记录；
##    - 码错／空码提示码错；满包不吞次数；
## 4. 安全与容错：
##    - 本机文件 redeem_records.ksv 为 XSaveSeal 封存格式（非明文），不进存档、不进 options.json；
##    - 设备 ID 取不到（machine_id_missing）、无封存密钥（simulate_template）、写盘失败（write_fail_for_test）：不发奖、不写盘、提示重试，恢复后可兑；
##    - 文件被篡改（翻字节、替换明文、拷自其他设备）：拒绝兑换、不发奖、原文件原样不动；
## 5. 洪荒称号码迁移：从主菜单通用入口 XRedeemCode.redeem 也能兑洪荒称号码（解锁 52／53），洪荒碑旧入口同样保留；
## 6. 天启篇与回退开关：天启篇（旧／新皮肤）不显示入口、兑不了；XRedeemCode.ENABLED = false 时（旧／新皮肤）不显示入口、兑不了，恢复后正常；
## 7. 主菜单 UI 与弹窗：旧皮肤主菜单＋新皮肤主菜单（含展开不溢出）均有「兑换码」入口，可打开 XRedeemDialog，支持手机键盘属性，输假码兑换并关闭回到菜单。
## --capture-only --out=<目录>：截旧／新皮肤主菜单入口与兑换弹窗（全部假码）。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
## 测试假码（与 Python 工具固定向量对照，非真码；另含 X、K、0 假码测逐键录入）
const FAKE_WEEKLY_CODE := "THU5-HAMM-ER28-67XY"
const FAKE_WEEKLY_HASH := "64ef398f68a4f66a3c4b9f8194a5dced72f9fda2a23fa6acf6f04a17db202211"
const FAKE_XK0_WEEKLY_CODE := "XK05-HAMM-ER28-67K0"
const FAKE_TITLE_CODE := "ABCD-2345-EFGH-6789"
const FAKE_TITLE_HASH := "23938796a9efeedb67a27f17ec2ade9a0f66dccd4d00a5fc3e3fecef1fbfe4a2"
const FAKE_ONCE_CODE := "ONCE-GIFT-2867-TEST"

var results := []
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	if OS.get_cmdline_user_args().has("--capture-only"):
		_capture.call_deferred()
	else:
		_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", detail)
	return ok


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


func _make_save(tianqi := false) -> XState:
	var s := XState.new_game(3, 1, [8, 9, 10])
	if tianqi:
		s.flags["tianqi"] = {"rules": 1}
	return s


func _clear_locals() -> void:
	for p in [XRedeemCode.local_path(), XHonghuangTitles.local_path()]:
		var gp := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(gp):
			DirAccess.remove_absolute(gp)
	XHonghuangTitles.reload_local()


func _put_file(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _fake_table() -> Array:
	return [
		{
			"hash": FAKE_TITLE_HASH,
			"salt": XHonghuangTitles.SALT,
			"rule": "once_device",
			"titles": [52, 53],
		},
		{
			"hash": FAKE_WEEKLY_HASH,
			"salt": XRedeemCode.DEFAULT_SALT,
			"rule": "weekly",
			"weekday": 4,
			"items": [{"id": 2867, "count": 5}],
		},
		{
			"hash": XRedeemCode.code_hash(FAKE_XK0_WEEKLY_CODE),
			"salt": XRedeemCode.DEFAULT_SALT,
			"rule": "weekly",
			"weekday": 4,
			"items": [{"id": 2867, "count": 5}],
		},
		{
			"hash": XRedeemCode.code_hash(FAKE_ONCE_CODE),
			"salt": XRedeemCode.DEFAULT_SALT,
			"rule": "once_device",
			"items": [{"id": 2867, "count": 2}],
		},
	]


func _run() -> void:
	TestEnv.isolate("xiyou_t786_redeem_code")
	_clear_locals()
	XKeyMap.apply()
	XRedeemDialog.virtual_keyboard_height_override = -1
	XRedeemCode.ENABLED = true
	XRedeemCode.machine_id_override = ""
	XRedeemCode.machine_id_missing = false
	XRedeemCode.write_fail_for_test = false
	XRedeemCode.date_override = {}
	XRedeemCode.codes_override = null
	XRedeemCode.reload_codes()
	XHonghuangTitles.ENABLED = true
	XHonghuangTitles.codes_override = null
	XHonghuangTitles.machine_id_override = ""
	XHonghuangTitles.machine_id_missing = false
	XHonghuangTitles.write_fail_for_test = false

	# ==== 1. 规范化、哈希向量与仓库配置文件 ====
	check("norm.basic", XRedeemCode.normalize(" thu5-hamm er28_67xy ") == "THU5HAMMER2867XY")
	check("hash.matches_python", XRedeemCode.code_hash(FAKE_WEEKLY_CODE) == FAKE_WEEKLY_HASH, XRedeemCode.code_hash(FAKE_WEEKLY_CODE))
	var cfg_codes := XRedeemCode.codes()
	check("config.loaded_two_entries", cfg_codes.size() >= 2
		and cfg_codes.any(func(e): return e.get("titles") is Array)
		and cfg_codes.any(func(e): return str(e.get("rule", "")) == "weekly" and int(e.get("weekday", 0)) == 4), cfg_codes.size())
	check("config.all_hashes_64_no_plain", cfg_codes.all(func(e): return str(e.get("hash", "")).length() == 64 and not e.has("code")))
	var raw_cfg := FileAccess.get_file_as_string(XRedeemCode.CODES_PATH)
	check("config.no_plain_pattern", not RegEx.create_from_string("[2-9A-HJ-NP-Z]{4}-[2-9A-HJ-NP-Z]{4}-[2-9A-HJ-NP-Z]{4}-[2-9A-HJ-NP-Z]{4}").search(raw_cfg))
	var hh_codes := XHonghuangTitles.codes()
	check("config.honghuang_migrated", hh_codes.size() >= 1 and hh_codes.all(func(e): return e.get("titles") is Array))

	# ==== 2. ISO 星期与周号边界 ====
	check("iso.weekdays",
		XRedeemCode.iso_weekday(2026, 12, 7) == 1
		and XRedeemCode.iso_weekday(2026, 12, 8) == 2
		and XRedeemCode.iso_weekday(2026, 12, 9) == 3
		and XRedeemCode.iso_weekday(2026, 12, 10) == 4
		and XRedeemCode.iso_weekday(2026, 12, 11) == 5
		and XRedeemCode.iso_weekday(2026, 12, 12) == 6
		and XRedeemCode.iso_weekday(2026, 12, 13) == 7)
	check("iso.year_boundary",
		XRedeemCode.iso_week_key(2026, 12, 10) == "2026-W50"
		and XRedeemCode.iso_week_key(2026, 12, 31) == "2026-W53"
		and XRedeemCode.iso_week_key(2027, 1, 1) == "2026-W53"
		and XRedeemCode.iso_week_key(2027, 1, 7) == "2027-W01",
		[XRedeemCode.iso_week_key(2026, 12, 31), XRedeemCode.iso_week_key(2027, 1, 7)])

	# ==== 3. 每周四锻造锤码核心流程 ====
	XRedeemCode.codes_override = _fake_table()
	var s1 := _make_save(false)
	XState.current = s1
	var h0 := s1.item_count(2867)

	# 3a. 错码与空码（周四当天测）
	XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 10}  # 周四
	var r_empty := XRedeemCode.redeem(s1, "   ")
	check("weekly.empty_code", not r_empty.ok and r_empty.text == XRedeemCode.MSG_INVALID and s1.item_count(2867) == h0, r_empty)
	var r_wrong := XRedeemCode.redeem(s1, "XXXX-YYYY-ZZZZ-0000")
	check("weekly.wrong_code", not r_wrong.ok and r_wrong.text == XRedeemCode.MSG_INVALID and s1.item_count(2867) == h0, r_wrong)

	# 3b. 非周四（周一、二、三、五、六、日全部拦截）
	var non_thu_ok := true
	for day in [7, 8, 9, 11, 12, 13]:
		XRedeemCode.date_override = {"year": 2026, "month": 12, "day": day}
		var rn := XRedeemCode.redeem(s1, FAKE_WEEKLY_CODE)
		if rn.ok or rn.reason != "wrong_day" or not str(rn.text).contains("周四") or s1.item_count(2867) != h0:
			non_thu_ok = false
			break
	check("weekly.non_thursday_blocked", non_thu_ok and not FileAccess.file_exists(XRedeemCode.local_path()))

	# 3c. 周四正常兑换（含小写、空格、横线规范化）
	XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 10}  # 2026-W50 周四
	var r_ok := XRedeemCode.redeem(s1, " thu5 hamm-er28 67xy ")
	check("weekly.thursday_ok", r_ok.ok and s1.item_count(2867) == h0 + 5
		and str(r_ok.text).contains("获得锻造锤×5") and str(r_ok.text).contains("记得存档")
		and str(r_ok.get("week", "")) == "2026-W50", r_ok)
	var lp := XRedeemCode.local_path()
	var lbytes := FileAccess.get_file_as_bytes(lp)
	check("weekly.file_sealed_not_plain", FileAccess.file_exists(lp) and XSaveSeal.is_sealed(lbytes)
		and not lbytes.get_string_from_utf8().contains("2026-W50"), lbytes.size())
	check("weekly.not_stored_in_save", not s1.flags.has("redeem_records") and not s1.flags.has("weekly_redeem"))

	# 3d. 同周第二次不能兑
	var r_dup := XRedeemCode.redeem(s1, FAKE_WEEKLY_CODE)
	check("weekly.same_week_second_blocked", not r_dup.ok and r_dup.reason == "used_week"
		and str(r_dup.text).contains("本机本周已兑换") and s1.item_count(2867) == h0 + 5, r_dup)

	# 3e. 换存档、新开档、删档重开同周都不能再兑
	var s2 := _make_save(false)
	XState.current = s2
	var r_other := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("weekly.other_save_blocked", not r_other.ok and r_other.reason == "used_week" and s2.item_count(2867) == 0, r_other)
	XSave.save(1)
	XSave.remove(1)
	var s_reborn := _make_save(false)
	XState.current = s_reborn
	var r_reborn := XRedeemCode.redeem(s_reborn, FAKE_WEEKLY_CODE)
	check("weekly.delete_and_newgame_blocked", not r_reborn.ok and r_reborn.reason == "used_week" and s_reborn.item_count(2867) == 0, r_reborn)

	# 3f. 下周四又能兑，且周号列表只追加（保留上周 W50）
	XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 17}  # 2026-W51 周四
	var r_next := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	var loc_after := XRedeemCode.read_local()
	var wks: Array = loc_after.weekly.get(FAKE_WEEKLY_HASH, [])
	check("weekly.next_thursday_ok_append_only", r_next.ok and s2.item_count(2867) == 5
		and wks == ["2026-W50", "2026-W51"], [r_next, wks])

	# 3g. 跨年周四（2026-W53 → 2027-W01）
	XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 31}  # 2026-W53 周四
	var r_w53 := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	XRedeemCode.date_override = {"year": 2027, "month": 1, "day": 7}   # 2027-W01 周四
	var r_w01 := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	var wks2: Array = XRedeemCode.read_local().weekly.get(FAKE_WEEKLY_HASH, [])
	check("weekly.cross_year_ok", r_w53.ok and r_w01.ok and s2.item_count(2867) == 15
		and wks2 == ["2026-W50", "2026-W51", "2026-W53", "2027-W01"], wks2)

	# 3h. 背包满时不扣本周次数、不发超限
	XRedeemCode.date_override = {"year": 2027, "month": 1, "day": 14}  # 2027-W02 周四
	s2.items[2867] = XState.item_max(2867) - 2
	var r_full := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("weekly.bag_full_preserves_chance", not r_full.ok and r_full.reason == "bag_full"
		and not (XRedeemCode.read_local().weekly.get(FAKE_WEEKLY_HASH, []) as Array).has("2027-W02"), r_full)
	s2.items[2867] = 0
	var r_after_clear := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("weekly.bag_cleared_can_redeem", r_after_clear.ok and s2.item_count(2867) == 5, r_after_clear)

	# ==== 4. 设备 ID 缺失、写失败、无封存密钥、文件被改 ====
	var good_bytes := FileAccess.get_file_as_bytes(lp)
	XRedeemCode.date_override = {"year": 2027, "month": 1, "day": 21}  # 2027-W03 周四

	# 4a. 设备 ID 取不到
	XRedeemCode.machine_id_missing = true
	var r_noid := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("sec.no_machine_id", not r_noid.ok and r_noid.reason == "retry"
		and r_noid.text == XRedeemCode.MSG_RETRY and s2.item_count(2867) == 5
		and FileAccess.get_file_as_bytes(lp) == good_bytes, r_noid)
	XRedeemCode.machine_id_missing = false

	# 4b. 写文件失败
	XRedeemCode.write_fail_for_test = true
	var r_wfail := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("sec.write_fail", not r_wfail.ok and r_wfail.reason == "retry"
		and r_wfail.text == XRedeemCode.MSG_RETRY and s2.item_count(2867) == 5
		and FileAccess.get_file_as_bytes(lp) == good_bytes, r_wfail)
	XRedeemCode.write_fail_for_test = false

	# 4c. 无封存密钥（simulate_template）
	XSaveSeal.simulate_template = true
	XSaveSeal.reload_keys()
	var r_nokey := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("sec.no_seal_key", not r_nokey.ok and r_nokey.reason == "retry" and s2.item_count(2867) == 5, r_nokey)
	XSaveSeal.simulate_template = false
	XSaveSeal.reload_keys()

	# 4d. 文件被改：翻字节
	var flipped := good_bytes.duplicate()
	flipped[flipped.size() / 2] = (int(flipped[flipped.size() / 2]) + 1) % 256
	_put_file(lp, flipped)
	var r_flip := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("sec.tamper_byte_flip_rejected", not r_flip.ok and r_flip.reason == "tampered"
		and r_flip.text == XRedeemCode.MSG_TAMPERED and str(r_flip.text).contains("请稍后重试")
		and s2.item_count(2867) == 5
		and FileAccess.get_file_as_bytes(lp) == flipped, r_flip)

	# 4e. 文件被改：替换成明文 JSON（企图清空已领周号）
	var plain := JSON.stringify({"weekly": {}, "once": [], "machine": XRedeemCode.machine_tag()}).to_utf8_buffer()
	_put_file(lp, plain)
	var r_plain := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("sec.tamper_plain_rejected", not r_plain.ok and r_plain.reason == "tampered"
		and s2.item_count(2867) == 5 and FileAccess.get_file_as_bytes(lp) == plain, r_plain)

	# 4f. 拷自其他设备的封存文件（machine 不匹配 → 拒绝，不覆盖）
	_put_file(lp, good_bytes)
	XRedeemCode.machine_id_override = "other-device-t786"
	var r_other_dev := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("sec.other_device_file_rejected", not r_other_dev.ok and r_other_dev.reason == "tampered"
		and s2.item_count(2867) == 5 and FileAccess.get_file_as_bytes(lp) == good_bytes, r_other_dev)
	XRedeemCode.machine_id_override = ""

	# 恢复原文件与设备后，2027-W03 正常可兑
	var r_recover := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("sec.recover_ok", r_recover.ok and s2.item_count(2867) == 10, r_recover)

	# 4g. 通用一次性道具码也工作正常
	var r_once1 := XRedeemCode.redeem(s2, FAKE_ONCE_CODE)
	var r_once2 := XRedeemCode.redeem(s2, FAKE_ONCE_CODE)
	check("once.items_once_only", r_once1.ok and s2.item_count(2867) == 12
		and not r_once2.ok and r_once2.reason == "used_once", [r_once1, r_once2])

	# ==== 5. 洪荒称号码从主菜单通用入口也能兑（且旧文案不再含「西游」） ====
	check("honghuang.msg_ok_no_xiyou", not XHonghuangTitles.MSG_OK.contains("西游")
		and XHonghuangTitles.MSG_OK.contains("本机的存档都可佩戴"), XHonghuangTitles.MSG_OK)
	var r_hh := XRedeemCode.redeem(s2, FAKE_TITLE_CODE)
	var r_hh2 := XRedeemCode.redeem(s2, FAKE_TITLE_CODE)
	check("honghuang.from_general_entry", r_hh.ok and XDesignation.unlocked(52) and XDesignation.unlocked(53)
		and not str(r_hh.text).contains("西游")
		and not r_hh2.ok and str(r_hh2.text) == XHonghuangTitles.MSG_USED, [r_hh, r_hh2])

	# ==== 6. 天启篇与回退开关 ====
	var stq := _make_save(true)
	XState.current = stq
	XRedeemCode.date_override = {"year": 2027, "month": 1, "day": 28}  # 周四
	var r_tq := XRedeemCode.redeem(stq, FAKE_WEEKLY_CODE)
	check("tianqi.redeem_blocked", not r_tq.ok and r_tq.reason == "unavailable" and stq.item_count(2867) == 0, r_tq)
	check("tianqi.old_menu_hidden", not XMenu.commands().any(func(c): return c[1] == "redeem"))
	var tq_sys: Dictionary = XUiSkin.visible_groups(XUiSkin.GROUPS, stq).filter(func(g): return g.key == "system")[0]
	check("tianqi.new_menu_hidden", not (tq_sys.items as Array).any(func(it): return it.cmd == "redeem"), tq_sys.items)

	XState.current = s2
	XRedeemCode.ENABLED = false
	var r_off := XRedeemCode.redeem(s2, FAKE_WEEKLY_CODE)
	check("rollback.redeem_blocked", not r_off.ok and r_off.reason == "unavailable" and s2.item_count(2867) == 12, r_off)
	check("rollback.old_menu_hidden", not XMenu.commands().any(func(c): return c[1] == "redeem"))
	var off_sys: Dictionary = XUiSkin.visible_groups(XUiSkin.GROUPS, s2).filter(func(g): return g.key == "system")[0]
	check("rollback.new_menu_hidden", not (off_sys.items as Array).any(func(it): return it.cmd == "redeem"), off_sys.items)
	XRedeemCode.ENABLED = true
	check("rollback.restored", XMenu.commands().any(func(c): return c[1] == "redeem"))

	# ==== 7. 主菜单 UI（旧皮肤 & 新皮肤）与真实键盘逐键输入／虚拟键盘模拟 ====
	_clear_locals()
	var ui_cancel_phys := InputMap.action_get_events("ui_cancel").filter(func(e): return e is InputEventKey).map(func(e): return (e as InputEventKey).physical_keycode)
	check("keymap.ui_cancel_has_xk0", ui_cancel_phys.has(KEY_X) and ui_cancel_phys.has(KEY_K) and ui_cancel_phys.has(KEY_KP_0), ui_cancel_phys)
	var su := _make_save(false)
	XState.current = su
	XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 10}  # 2026-W50 周四

	# 7a. 旧皮肤主菜单打开弹窗：逐键测 A～Z、0～9、小键盘 0～9，再逐键输含 X/K/0 假码并回车提交、Esc 一次关闭
	XUiSkin.FORCE = false
	var m_old := XMenu.new()
	add_child(m_old)
	await frames(3)
	var old_names := m_old.command_names()
	var idx_redeem := old_names.find(XRedeemCode.ENTRY_NAME)
	check("ui.old_menu_has_entry", idx_redeem >= 0 and m_old.command_enabled(idx_redeem), old_names)
	m_old._cmd_index = idx_redeem
	m_old._ok()
	await frames(3)
	var dlg_old := m_old.get_node_or_null("RedeemDialog") as XRedeemDialog
	check("ui.old_dialog_opened", m_old._mode == "page" and dlg_old != null and dlg_old.edit != null
		and dlg_old.edit.virtual_keyboard_enabled and dlg_old.edit.has_focus() and dlg_old.edit.is_editing())
	if dlg_old != null:
		await _verify_all_keys("ui.old", m_old, dlg_old)
		# 用真实键盘事件输入含 X、K、小键盘 0、主键盘 0 的假码，按主键盘回车提交
		dlg_old.edit.text = ""
		await _type_fake_code(FAKE_XK0_WEEKLY_CODE, true)
		check("ui.old_typed_xk0_code", dlg_old.edit.text == FAKE_XK0_WEEKLY_CODE and dlg_old.edit.is_editing(), dlg_old.edit.text)
		await _push_key(KEY_ENTER, KEY_ENTER, 0)
		await frames(2)
		check("ui.old_dialog_redeem_ok", su.item_count(2867) == 5
			and dlg_old.status_label.text.contains("获得锻造锤×5")
			and dlg_old.edit.text == "" and dlg_old.edit.is_editing(), [su.item_count(2867), dlg_old.status_label.text])
		# 同周再逐键输入并按回车：提示含「本机本周已兑换」
		await _type_fake_code(FAKE_XK0_WEEKLY_CODE, true)
		await _push_key(KEY_ENTER, KEY_ENTER, 0)
		await frames(2)
		check("ui.old_dialog_used_msg", dlg_old.status_label.text.contains("本机本周已兑换") and su.item_count(2867) == 5, dlg_old.status_label.text)
		# 输入框正在编辑时按一次 Esc 立刻关闭（不需按两次）
		check("ui.old_editing_before_esc", dlg_old.edit.has_focus() and dlg_old.edit.is_editing())
		await _push_key(KEY_ESCAPE, KEY_ESCAPE, 0)
		await frames(3)
		check("ui.old_esc_closes_once", m_old._mode == "command" and m_old.get_node_or_null("RedeemDialog") == null)

	# 7b. 手机软键盘模拟（安卓纯 unicode 事件流＋虚拟键盘弹出避让＋虚拟取消键关闭）
	XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 17}  # 2026-W51 下周四
	m_old._cmd_index = idx_redeem
	m_old._ok()
	await frames(3)
	var dlg_vk := m_old.get_node_or_null("RedeemDialog") as XRedeemDialog
	if dlg_vk != null:
		var y_center := dlg_vk.panel.position.y
		XRedeemDialog.virtual_keyboard_height_override = 320
		await frames(3)
		var y_raised := dlg_vk.panel.position.y
		XRedeemDialog.virtual_keyboard_height_override = 0
		await frames(3)
		var y_restored := dlg_vk.panel.position.y
		XRedeemDialog.virtual_keyboard_height_override = -1
		check("ui.vkb_layout_avoidance", y_raised < y_center - 10.0 and absf(y_restored - y_center) <= 1.5, [y_center, y_raised, y_restored])
		# 模拟安卓软键盘纯 unicode 录入（keycode=0, physical_keycode=0, unicode=ch），含小写 x/k 和 0
		var soft_code := FAKE_XK0_WEEKLY_CODE.to_lower()
		for i in soft_code.length():
			await _push_key(KEY_NONE, KEY_NONE, soft_code.unicode_at(i))
		check("ui.vkb_unicode_input", dlg_vk.edit.text == soft_code and dlg_vk.edit.is_editing(), dlg_vk.edit.text)
		await _push_key(KEY_ENTER, KEY_ENTER, 0)
		await frames(2)
		check("ui.vkb_submit_ok", su.item_count(2867) == 10 and dlg_vk.status_label.text.contains("获得锻造锤×5"), [su.item_count(2867), dlg_vk.status_label.text])
		# 模拟安卓返回键／虚拟取消键（ui_cancel 动作）在输入框聚焦时照常关闭
		var act := InputEventAction.new()
		act.action = "ui_cancel"
		act.pressed = true
		get_viewport().push_input(act)
		await frames(3)
		check("ui.vkb_back_action_closes", m_old._mode == "command" and m_old.get_node_or_null("RedeemDialog") == null)
	m_old.queue_free()
	await frames(2)

	# 7c. 新皮肤主菜单（西游档 FORCE 开新皮，默认两级模式）：展开不溢出、逐键测 A～Z/0～9/小键盘 0～9、逐键输假码小键盘回车提交、Esc 一次关闭
	XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 24}  # 2026-W52 再下周四
	XUiSkin.FORCE = true
	XSkinMainMenu.TWO_LEVEL = true
	var m_new := XMenu.new()
	add_child(m_new)
	await frames(3)
	var sk := m_new.skin
	check("ui.new_skin_built", sk != null)
	if sk != null:
		var sys_gi := -1
		var red_ii := -1
		for gi in sk.groups.size():
			if sk.groups[gi].key == "system":
				sys_gi = gi
				for ii in (sk.groups[gi].items as Array).size():
					if sk.groups[gi].items[ii].cmd == "redeem":
						red_ii = ii
		check("ui.new_menu_has_entry", sys_gi >= 0 and red_ii >= 0, [sys_gi, red_ii])
		if sys_gi >= 0 and red_ii >= 0:
			sk.level = 1
			sk._set_group(sys_gi, red_ii)
			await frames(2)
			var last_rect: Rect2 = sk.rows()[-1].rect
			check("ui.new_menu_system_fits", last_rect.end.y <= sk.pane.size.y - XUiSkin.PAD + 0.5, [last_rect.end.y, sk.pane.size.y])
			sk.activate()
			await frames(3)
			var dlg_new := m_new.get_node_or_null("RedeemDialog") as XRedeemDialog
			check("ui.new_dialog_opened", m_new._mode == "page" and dlg_new != null
				and dlg_new.edit.virtual_keyboard_enabled and dlg_new.edit.has_focus() and dlg_new.edit.is_editing())
			if dlg_new != null:
				await _verify_all_keys("ui.new", m_new, dlg_new)
				# 逐键输入含 X、K、0 的假码，按小键盘回车提交并拿奖
				dlg_new.edit.text = ""
				await _type_fake_code(FAKE_XK0_WEEKLY_CODE, true)
				check("ui.new_typed_xk0_code", dlg_new.edit.text == FAKE_XK0_WEEKLY_CODE and dlg_new.edit.is_editing(), dlg_new.edit.text)
				await _push_key(KEY_KP_ENTER, KEY_KP_ENTER, 0)
				await frames(2)
				check("ui.new_dialog_redeem_ok", su.item_count(2867) == 15
					and dlg_new.status_label.text.contains("获得锻造锤×5")
					and dlg_new.edit.text == "" and dlg_new.edit.is_editing(), [su.item_count(2867), dlg_new.status_label.text])
				# 本周已兑过，再逐键输入回车应提示「本机本周已兑换」
				await _type_fake_code(FAKE_XK0_WEEKLY_CODE, true)
				await _push_key(KEY_ENTER, KEY_ENTER, 0)
				await frames(2)
				check("ui.new_dialog_used_msg", dlg_new.status_label.text.contains("本机本周已兑换") and su.item_count(2867) == 15, dlg_new.status_label.text)
				# 一次 Esc 立刻关闭
				await _push_key(KEY_ESCAPE, KEY_ESCAPE, 0)
				await frames(3)
				check("ui.new_esc_closes_once", m_new._mode == "command" and m_new.get_node_or_null("RedeemDialog") == null)
	m_new.queue_free()
	XUiSkin.FORCE = false
	XSkinMainMenu.TWO_LEVEL = true
	XRedeemDialog.virtual_keyboard_height_override = -1
	XRedeemCode.codes_override = null
	XRedeemCode.date_override = {}
	await frames(2)

	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _push_key(keycode: Key, phys: Key, unicode_cp: int, shift := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = phys
	ev.unicode = unicode_cp
	ev.shift_pressed = shift
	ev.pressed = true
	get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	up.unicode = 0
	get_viewport().push_input(up)
	await get_tree().process_frame


func _type_fake_code(code: String, kp_first_zero := false) -> void:
	var used_kp0 := false
	for i in code.length():
		var ch := code.substr(i, 1)
		var u := code.unicode_at(i)
		if ch >= "A" and ch <= "Z":
			var k: Key = (int(KEY_A) + (u - 65)) as Key
			await _push_key(k, k, u, true)
		elif ch >= "a" and ch <= "z":
			var k: Key = (int(KEY_A) + (u - 97)) as Key
			await _push_key(k, k, u, false)
		elif ch >= "0" and ch <= "9":
			if ch == "0" and kp_first_zero and not used_kp0:
				used_kp0 = true
				await _push_key(KEY_KP_0, KEY_KP_0, u, false)
			else:
				var k: Key = (int(KEY_0) + (u - 48)) as Key
				await _push_key(k, k, u, false)
		elif ch == "-":
			await _push_key(KEY_MINUS, KEY_MINUS, u, false)
		elif ch == " ":
			await _push_key(KEY_SPACE, KEY_SPACE, u, false)


func _verify_all_keys(prefix: String, m: XMenu, dlg: XRedeemDialog) -> void:
	dlg.edit.text = ""
	var still_ok := true
	# 1) A～Z 大写逐键
	for i in 26:
		var k: Key = (int(KEY_A) + i) as Key
		await _push_key(k, k, 65 + i, true)
		if not is_instance_valid(dlg) or m._mode != "page" or not dlg.edit.has_focus() or not dlg.edit.is_editing():
			still_ok = false
			break
	check(prefix + ".keys_A_to_Z", still_ok and dlg.edit.text == "ABCDEFGHIJKLMNOPQRSTUVWXYZ", [still_ok, dlg.edit.text])
	# 2) 主键盘 0～9 逐键
	for i in 10:
		var k: Key = (int(KEY_0) + i) as Key
		await _push_key(k, k, 48 + i, false)
		if not is_instance_valid(dlg) or m._mode != "page" or not dlg.edit.has_focus() or not dlg.edit.is_editing():
			still_ok = false
			break
	check(prefix + ".keys_0_to_9", still_ok and dlg.edit.text == "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", [still_ok, dlg.edit.text])
	# 3) 小键盘 0～9 逐键（带 unicode，含 KEY_KP_0）
	for i in 10:
		var k: Key = (int(KEY_KP_0) + i) as Key
		await _push_key(k, k, 48 + i, false)
		if not is_instance_valid(dlg) or m._mode != "page" or not dlg.edit.has_focus() or not dlg.edit.is_editing():
			still_ok = false
			break
	check(prefix + ".keys_kp0_to_kp9", still_ok and dlg.edit.text == "ABCDEFGHIJKLMNOPQRSTUVWXYZ01234567890123456789"
		and dlg.edit.has_focus() and dlg.edit.is_editing(), [still_ok, dlg.edit.text, dlg.edit.is_editing()])
	# 4) 小写 a～z（含 x、k）＋无 unicode 的小键盘 0～9
	dlg.edit.text = ""
	var lower_ok := true
	for i in 26:
		var k: Key = (int(KEY_A) + i) as Key
		await _push_key(k, k, 97 + i, false)
		if not is_instance_valid(dlg) or not dlg.edit.is_editing():
			lower_ok = false
			break
	for i in 10:
		var k: Key = (int(KEY_KP_0) + i) as Key
		await _push_key(k, k, 0, false)
		if not is_instance_valid(dlg) or not dlg.edit.is_editing():
			lower_ok = false
			break
	check(prefix + ".keys_lower_and_kp_no_unicode", lower_ok and dlg.edit.text == "abcdefghijklmnopqrstuvwxyz0123456789"
		and dlg.edit.is_editing(), [lower_ok, dlg.edit.text])
	# 5) Backspace 正常删字 + 选区按 X/K/KP_0 替换选区且保持编辑
	await _push_key(KEY_BACKSPACE, KEY_BACKSPACE, 0, false)
	var after_bs := dlg.edit.text
	dlg.edit.select_all()
	await _push_key(KEY_X, KEY_X, "x".unicode_at(0), false)
	await _push_key(KEY_K, KEY_K, "k".unicode_at(0), false)
	await _push_key(KEY_KP_0, KEY_KP_0, "0".unicode_at(0), false)
	check(prefix + ".keys_bs_and_selection_replace", after_bs == "abcdefghijklmnopqrstuvwxyz012345678"
		and dlg.edit.text == "xk0" and dlg.edit.is_editing(), [after_bs, dlg.edit.text, dlg.edit.is_editing()])


# ---- 交付截图（全用假码，绝不含真实码原文）----
func _shot(filename: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(filename))


func _capture() -> void:
	TestEnv.isolate("xiyou_t786_shots")
	_clear_locals()
	XRedeemCode.ENABLED = true
	XRedeemCode.codes_override = _fake_table()
	XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 10}  # 周四
	var s := _make_save(false)
	XState.current = s

	# 1. 旧皮肤主菜单（光标停在「兑换码」）
	XUiSkin.FORCE = false
	var m_old := XMenu.new()
	add_child(m_old)
	await frames(6)
	var idx := m_old.command_names().find(XRedeemCode.ENTRY_NAME)
	m_old._cmd_index = idx
	m_old._cmd_top = maxi(0, m_old.command_names().size() - XMenu.CMD_VISIBLE)
	m_old._refresh()
	await frames(4)
	await _shot("01_old_menu_entry.png")

	# 2. 旧皮肤兑换弹窗：输含 X/K/0 假码并兑换成功
	m_old._ok()
	await frames(5)
	var dlg_old := m_old.get_node_or_null("RedeemDialog") as XRedeemDialog
	if dlg_old != null:
		dlg_old.edit.text = FAKE_XK0_WEEKLY_CODE
		dlg_old.submit()
		await frames(5)
		await _shot("02_old_dialog_ok.png")
		# 3. 再次输入同周假码：显示「本机本周已兑换」
		dlg_old.edit.text = FAKE_XK0_WEEKLY_CODE
		dlg_old.submit()
		await frames(5)
		await _shot("03_old_dialog_used.png")
		dlg_old.close_dialog()
	m_old.queue_free()
	await frames(4)

	# 4. 新皮肤主菜单（系统组展开，选中「兑换码」）
	XUiSkin.FORCE = true
	XSkinMainMenu.TWO_LEVEL = true
	var m_new := XMenu.new()
	add_child(m_new)
	await frames(6)
	var sk := m_new.skin
	if sk != null:
		var sys_gi := -1
		var red_ii := -1
		for gi in sk.groups.size():
			if sk.groups[gi].key == "system":
				sys_gi = gi
				for ii in (sk.groups[gi].items as Array).size():
					if sk.groups[gi].items[ii].cmd == "redeem":
						red_ii = ii
		if sys_gi >= 0 and red_ii >= 0:
			sk.level = 1
			sk._set_group(sys_gi, red_ii)
			sk.refresh()
			await frames(6)
			await _shot("04_new_menu_entry.png")
			# 5. 新皮肤兑换弹窗：非周四提示（含 X/K/0 假码）
			XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 9}  # 周三
			sk.activate()
			await frames(5)
			var dlg_new := m_new.get_node_or_null("RedeemDialog") as XRedeemDialog
			if dlg_new != null:
				dlg_new.edit.text = FAKE_XK0_WEEKLY_CODE
				dlg_new.submit()
				await frames(5)
				await _shot("05_new_dialog_wrong_day.png")
				dlg_new.close_dialog()
	m_new.queue_free()
	XUiSkin.FORCE = false
	XRedeemCode.codes_override = null
	XRedeemCode.date_override = {}
	await frames(2)
	get_tree().quit(0)
