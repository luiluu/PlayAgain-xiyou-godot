extends Node
## T691：天启篇丹房（Map181 EV2～EV4）偷仙丹彩蛋换方案 A（小童 2531 宝珠残片 ×33、天尊 3031 神秘珠·太初 ×1），
## 紧跟的 355 吐司同步替换为与实际入包一致的提示（不含模式名与仙丹残留）；
## 独立回退开关 XTianqiOrbs.DANFANG_REWARD，且只在 XTianqi.active 下生效，西游档零改动。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const EC := preload("res://tests/xiyou_event_compare.gd")

const FRAG_ID := 2531
const FRAG_COUNT := 33
const TAICHU_ID := 3031
const TAICHU_COUNT := 1
const OLD_PILLS := [1726, 1727, 1728]
const TOAST_CHILD := "丹炉余烬里摸出了 33 枚宝珠残片！"
const FORBIDDEN_WORDS := ["天启篇", "西游档", "仙丹", "养神丹", "融灵丹", "破厄丹"]

var checks := 0
var failures: Array = []


class DanfangHost:
	extends EC.EventHost
	var pops: Array = []
	var toasts: Array = []
	func treasure_popup(rec = null, n = null, _c = null) -> void:
		pops.append([int(rec.get("id", 0)) if rec is Dictionary else 0, int(n)])
	func toast(text: String) -> void:
		toasts.append(text)
		super(text)


func _check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		print("FAIL ", tag, " ", JSON.stringify(detail).left(400))


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var r := Node.new()
	r.set_script(get_script())
	r.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(r)


## 从 Map181 的指定事件页抽出「126 增减物品＋紧跟的 355 吐司」配对列表：
## [{"ev": int, "page": int, "index": int, "cmd126": Dictionary, "cmd355": Dictionary}]
func _collect_rewards(m: Dictionary) -> Array:
	var out := []
	var events: Array = m.get("events", [])
	for ev_id in [2, 3, 4]:
		if ev_id >= events.size() or not (events[ev_id] is Dictionary):
			continue
		var pages: Array = events[ev_id].get("pages", [])
		for pi in pages.size():
			var list: Array = pages[pi].get("list", [])
			for k in list.size():
				var c = list[k]
				if c is Dictionary and int(c.get("code", 0)) == 126 and int(c.parameters[1]) == 0:
					var next_c: Dictionary = list[k + 1] if k + 1 < list.size() and list[k + 1] is Dictionary else {}
					out.append({"ev": ev_id, "page": pi, "index": k, "cmd126": c, "cmd355": next_c})
	return out


func _run_pair(s: XState, ev_id: int, pair: Dictionary) -> DanfangHost:
	XState.current = s
	var h := DanfangHost.new()
	add_child(h)
	var list := [pair.cmd126, pair.cmd355, {"code": 0, "indent": 0, "parameters": []}]
	var it := MVInterpreter.new(h, 181, ev_id, list)
	await it.run()
	h.queue_free()
	return h


func _has_forbidden(s: String) -> bool:
	for w in FORBIDDEN_WORDS:
		if s.contains(w):
			return true
	return false


func _run() -> void:
	var kit := Kit.new("xiyou_tianqi_t691")
	var orig_danfang := XTianqiOrbs.DANFANG_REWARD
	var orig_table := XTianqiOrbs.TABLE

	# ---- 一、天启篇：Map181 EV2～EV4 全 6 处替换为方案 A，且真执行实际入包＝弹窗＝吐司 ----
	var tq := Kit.new_game("xunchang")
	XTextFix.clear_cache()
	var toast_tianzun := "趁乱从丹炉里摸出一颗%s！" % XOrbs.item_name(TAICHU_ID)
	_check("tq_items_not_blocked", not tq.item_gain_blocked(FRAG_ID) and not tq.item_gain_blocked(TAICHU_ID),
		[tq.item_gain_blocked(FRAG_ID), tq.item_gain_blocked(TAICHU_ID)])
	var m_tq := XDB.map(181)
	var tq_pairs := _collect_rewards(m_tq)
	_check("tq_pair_count", tq_pairs.size() == 6, tq_pairs.size())

	var seen_evs := {}
	for pair in tq_pairs:
		var ev_id: int = pair.ev
		var pi: int = pair.page
		var tag := "tq_ev%d_p%d" % [ev_id, pi]
		seen_evs["%d:%d" % [ev_id, pi]] = true
		var exp_item := FRAG_ID if ev_id in [2, 3] else TAICHU_ID
		var exp_cnt := FRAG_COUNT if ev_id in [2, 3] else TAICHU_COUNT
		var exp_toast := TOAST_CHILD if ev_id in [2, 3] else toast_tianzun

		var p126: Array = pair.cmd126.parameters
		var p355: Array = pair.cmd355.get("parameters", [])
		var raw_toast := str(p355[0]) if not p355.is_empty() else ""
		_check(tag + "_cmd126", int(p126[0]) == exp_item and int(p126[1]) == 0 and int(p126[2]) == 0 and int(p126[3]) == exp_cnt, p126)
		_check(tag + "_cmd355_clean", int(pair.cmd355.get("code", 0)) == 355 and raw_toast.contains(exp_toast) and not _has_forbidden(raw_toast), raw_toast)

		# 实跑 MVInterpreter：验证实际入包数＝弹窗数＝吐司文案，且不进旧仙丹
		var st := Kit.new_game("xunchang")
		var before_bag := st.item_count(exp_item)
		var h: DanfangHost = await _run_pair(st, ev_id, pair)
		var gained := st.item_count(exp_item) - before_bag
		var no_old_pills := OLD_PILLS.all(func(pid): return st.item_count(pid) == 0)
		_check(tag + "_bag_eq_expected", gained == exp_cnt and no_old_pills, [gained, exp_cnt, no_old_pills])
		_check(tag + "_popup_eq_bag", h.pops == [[exp_item, gained]], [h.pops, exp_item, gained])
		_check(tag + "_toast_eq_expected", h.toasts == [exp_toast] and not _has_forbidden(h.toasts[0]), h.toasts)
		var item_name := str(XDB.rec("Items", exp_item).get("name", ""))
		_check(tag + "_toast_mentions_item", item_name != "" and h.toasts.size() == 1 and str(h.toasts[0]).contains(item_name), [item_name, h.toasts])

	_check("tq_covered_all_six_pages",
		seen_evs.has("2:0") and seen_evs.has("3:0") and seen_evs.has("4:0") and seen_evs.has("4:1") and seen_evs.has("4:2") and seen_evs.has("4:3"),
		seen_evs.keys())

	# ---- 二、独立回退开关：DANFANG_REWARD = false 回原版；TABLE = false 不影响丹房 ----
	XTianqiOrbs.DANFANG_REWARD = false
	XTextFix.clear_cache()
	var off_pairs := _collect_rewards(XDB.map(181))
	_check("off_danfang_reverts_items", off_pairs.size() == 6 and off_pairs.all(func(pr): return int(pr.cmd126.parameters[0]) in OLD_PILLS),
		off_pairs.map(func(pr): return int(pr.cmd126.parameters[0])))
	_check("off_danfang_reverts_toasts", off_pairs.all(func(pr): return str(pr.cmd355.parameters[0]).contains("偷取到")),
		off_pairs.map(func(pr): return str(pr.cmd355.parameters[0])))
	XTianqiOrbs.DANFANG_REWARD = true

	XTianqiOrbs.TABLE = false
	XTianqiOrbs.clear_cache()
	XTextFix.clear_cache()
	var table_off_pairs := _collect_rewards(XDB.map(181))
	_check("table_off_danfang_still_works", table_off_pairs.size() == 6
		and table_off_pairs.all(func(pr): return int(pr.cmd126.parameters[0]) in [FRAG_ID, TAICHU_ID]),
		table_off_pairs.map(func(pr): return int(pr.cmd126.parameters[0])))
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.clear_cache()

	# ---- 三、西游档零改动对照：原版 1726～1728 与原吐司不动，真执行照旧入包照旧弹 ----
	var xy := XState.new_game_blank()
	var m_xy := XDB.map(181)
	var xy_pairs := _collect_rewards(m_xy)
	_check("xy_pair_count", xy_pairs.size() == 6, xy_pairs.size())
	var xy_expected := {
		2: [1726, "恭喜，偷取到养神丹 + 1！"],
		3: [1727, "恭喜，偷取到融灵丹 + 1！"],
		4: [1728, "恭喜，偷取到破厄丹 + 1！"],
	}
	for pair in xy_pairs:
		var ev_id: int = pair.ev
		var pi: int = pair.page
		var tag := "xy_ev%d_p%d" % [ev_id, pi]
		var exp: Array = xy_expected[ev_id]
		var exp_pid: int = exp[0]
		var exp_msg: String = exp[1]
		var p126: Array = pair.cmd126.parameters
		_check(tag + "_raw_126", int(p126[0]) == exp_pid and int(p126[3]) == 1, p126)
		var sx := XState.new_game_blank()
		var hx: DanfangHost = await _run_pair(sx, ev_id, pair)
		_check(tag + "_bag_and_popup", sx.item_count(exp_pid) == 1 and sx.item_count(FRAG_ID) == 0 and sx.item_count(TAICHU_ID) == 0 and hx.pops == [[exp_pid, 1]],
			[sx.item_count(exp_pid), hx.pops])
		_check(tag + "_toast_unchanged", hx.toasts == [exp_msg], hx.toasts)

	# 恢复状态
	XTianqiOrbs.DANFANG_REWARD = orig_danfang
	XTianqiOrbs.TABLE = orig_table
	XTianqiOrbs.clear_cache()
	XState.current = null
	XTextFix.sync_mode()
	XTextFix.clear_cache()
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t691", "passed": checks - failures.size(), "total": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)
