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
## 测试假码（与 Python 工具固定向量对照，非真码）
const FAKE_WEEKLY_CODE := "THU5-HAMM-ER28-67XY"
const FAKE_WEEKLY_HASH := "64ef398f68a4f66a3c4b9f8194a5dced72f9fda2a23fa6acf6f04a17db202211"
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
			"hash": XRedeemCode.code_hash(FAKE_ONCE_CODE),
			"salt": XRedeemCode.DEFAULT_SALT,
			"rule": "once_device",
			"items": [{"id": 2867, "count": 2}],
		},
	]


func _run() -> void:
	TestEnv.isolate("xiyou_t786_redeem_code")
	_clear_locals()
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
		and str(r_dup.text).contains("本周已兑换") and s1.item_count(2867) == h0 + 5, r_dup)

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
		and r_flip.text == XRedeemCode.MSG_TAMPERED and s2.item_count(2867) == 5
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

	# ==== 5. 洪荒称号码从主菜单通用入口也能兑 ====
	var r_hh := XRedeemCode.redeem(s2, FAKE_TITLE_CODE)
	var r_hh2 := XRedeemCode.redeem(s2, FAKE_TITLE_CODE)
	check("honghuang.from_general_entry", r_hh.ok and XDesignation.unlocked(52) and XDesignation.unlocked(53)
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

	# ==== 7. 主菜单 UI（旧皮肤 & 新皮肤）与弹窗交互 ====
	_clear_locals()
	var su := _make_save(false)
	XState.current = su
	XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 10}  # 周四

	# 7a. 旧皮肤主菜单打开弹窗并输假码兑换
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
	check("ui.old_dialog_opened", m_old._mode == "page" and dlg_old != null and dlg_old.edit != null and dlg_old.edit.virtual_keyboard_enabled)
	if dlg_old != null:
		dlg_old.edit.text = FAKE_WEEKLY_CODE
		var dr := dlg_old.submit()
		await frames(2)
		check("ui.old_dialog_redeem_ok", dr.ok and su.item_count(2867) == 5
			and dlg_old.status_label.text.contains("获得锻造锤×5") and dlg_old.edit.text == "", [dr, dlg_old.status_label.text])
		# 输入框聚焦时按字母 X 不误关弹窗（XKeyMap.popup_cancel）
		dlg_old.edit.grab_focus()
		var kx := InputEventKey.new()
		kx.keycode = KEY_X
		kx.unicode = "x".unicode_at(0)
		kx.pressed = true
		check("ui.typing_x_not_cancel", not XKeyMap.popup_cancel(kx, dlg_old))
		var ke := InputEventKey.new()
		ke.keycode = KEY_ESCAPE
		ke.pressed = true
		check("ui.esc_cancels", XKeyMap.popup_cancel(ke, dlg_old))
		dlg_old.close_dialog()
		await frames(3)
		check("ui.old_dialog_closed_back_to_menu", m_old._mode == "command" and m_old.get_node_or_null("RedeemDialog") == null)
	m_old.queue_free()
	await frames(2)

	# 7b. 新皮肤主菜单（西游档 FORCE 开新皮，默认两级模式）有「兑换码」入口、展开不溢出、可弹窗兑换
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
			check("ui.new_dialog_opened", m_new._mode == "page" and dlg_new != null and dlg_new.edit.virtual_keyboard_enabled)
			if dlg_new != null:
				# 本周已兑过，再输应显示本周已兑提示
				dlg_new.edit.text = FAKE_WEEKLY_CODE
				var dr2 := dlg_new.submit()
				await frames(2)
				check("ui.new_dialog_used_msg", not dr2.ok and dlg_new.status_label.text.contains("本周已兑换"), dlg_new.status_label.text)
				dlg_new.close_dialog()
				await frames(3)
				check("ui.new_dialog_closed", m_new._mode == "command" and m_new.get_node_or_null("RedeemDialog") == null)
	m_new.queue_free()
	XUiSkin.FORCE = false
	XSkinMainMenu.TWO_LEVEL = true
	XRedeemCode.codes_override = null
	XRedeemCode.date_override = {}
	await frames(2)

	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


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

	# 2. 旧皮肤兑换弹窗：输假码并兑换成功
	m_old._ok()
	await frames(5)
	var dlg_old := m_old.get_node_or_null("RedeemDialog") as XRedeemDialog
	if dlg_old != null:
		dlg_old.edit.text = FAKE_WEEKLY_CODE
		dlg_old.submit()
		await frames(5)
		await _shot("02_old_dialog_ok.png")
		# 3. 再次输入同周假码：显示「本周已兑换」
		dlg_old.edit.text = FAKE_WEEKLY_CODE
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
			# 5. 新皮肤兑换弹窗：非周四提示（假码）
			XRedeemCode.date_override = {"year": 2026, "month": 12, "day": 9}  # 周三
			sk.activate()
			await frames(5)
			var dlg_new := m_new.get_node_or_null("RedeemDialog") as XRedeemDialog
			if dlg_new != null:
				dlg_new.edit.text = FAKE_WEEKLY_CODE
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
