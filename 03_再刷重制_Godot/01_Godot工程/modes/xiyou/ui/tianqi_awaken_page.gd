class_name XTianqiAwakenPage
extends Control
## 【cc·天启篇·T920·未经审查】铁匠升阶的确认框＋演出，盖在地图上。规则全在 XTianqiFukongForge。
## 次序：确认 → 结算 → 手机当场写一次自动存档（同异源池）→ 演出。取消、返回键不扣东西；点框外没反应。

signal closed

const BTN_H := 64.0

var host
var s: XState
var route := ""
var dlg: XSkinConfirm
var show_layer: XTianqiAwakenShow
var result := {}
var _done := false


static func run(h, state: XState, r: String) -> void:
	var page := XTianqiAwakenPage.new()
	page.host = h
	page.s = state
	page.route = r
	if h.has_method("_add_scene_page"):
		h._add_scene_page(page)
	else:
		(h as Node).add_child(page)
	await page.closed
	if is_instance_valid(page):
		page.queue_free()


func _ready() -> void:
	name = "AwakenPage"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = XUiSkin.theme()
	var d := XTianqiFukongForge.confirm(route)
	d.merge({"btn_h": BTN_H, "width": 600.0})
	dlg = XSkinConfirm.open(self, d)
	dlg.chosen.connect(_chosen)
	dlg.cancelled.connect(_chosen.bind(1))
	dlg.index_changed.connect(func(_i): XSound.system(0))


func _chosen(i: int) -> void:
	if dlg == null:
		return
	dlg.close()
	dlg = null
	if i != 0:
		XSound.system(2)
		close()
		return
	var core = XTianqiFukongForge._core(s)
	var was := int(core.get("iconIndex", 0)) if core is Dictionary else 0
	result = XTianqiFukongForge.upgrade(s, route)
	if result.has("error"):
		XSound.system(3)
		XToast.show_text(str(result.error), true)
		close()
		return
	XSound.system(1)
	if host is XMapScene:
		XAutoSave.checkpoint(host, "awaken", true)
	show_layer = XTianqiAwakenShow.new()
	add_child(show_layer)
	show_layer.done.connect(close)
	show_layer.setup({"kind": route, "from": was, "to": int(result.ok.iconIndex), "title": str(result.ok.name),
		"sub": "芙空已切换为%s路线，习得以下技能" % XTianqiFukongForge.ROUTE_NAME[route], "skills": result.learned})


func close() -> void:
	if _done:
		return
	_done = true
	closed.emit()


## 用掉了返回 true（测试直接调）
func handle_input(event: InputEvent) -> bool:
	if _done:
		return false
	if dlg != null:
		return dlg.handle_input(event)
	return show_layer != null and show_layer.handle_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if handle_input(event):
		XKeyMap.handled(self)
