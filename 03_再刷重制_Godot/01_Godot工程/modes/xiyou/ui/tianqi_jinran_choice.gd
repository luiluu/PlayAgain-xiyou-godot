class_name XTianqiJinranChoice
extends Control
## 【cc·天启篇·未经审查】浸染的挑词条（T603 J5；设计稿 v0.5 9.2）：二选一（左旧右新）、洗一条（旧的＋几个新的）共用一层。
## 每条一张详情牌（XSkinCard），牌底「留下这条」；左右换牌、确定选中、取消＝稍后。挑定前弹一次确认，免得演出刚完连按误选。
## 这里只管挑：候选是存档里的待选（XTianqiJinran.pending），不掷、不改；挑了第几个由 picked 交给窗口去结算。

## 0＝旧的，1…＝第几个新的
signal picked(index: int)
signal later

const GAP := 20.0
const CARD_H := 380.0
const BTN_H := 64.0

var opts: Array = []
var tier := 1
var kind := "pick"
var index := 0
var cards: Array = []
var later_button: Button
var dlg: XSkinConfirm
var _subtitle := ""


func _init() -> void:
	name = "JinranChoice"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## p：待选 {kind, slot, old, cands}；tier：当前词条品阶
func setup(p: Dictionary, at_tier: int) -> void:
	kind = str(p.get("kind", "pick"))
	tier = at_tier
	opts = [p.get("old")] + (p.get("cands", []) as Array)
	_subtitle = "第%s词条" % ["一", "二", "三"][clampi(int(p.get("slot", 1)) - 1, 0, 2)]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = XUiSkin.theme()
	for i in opts.size():
		var card := XSkinCard.new()
		card.button_h = BTN_H
		card.fold = true
		card.expand_wide = false
		add_child(card)
		cards.append(card)
		card.button_pressed.connect(func(_b):
			select(i)
			ask())
		card.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				select(i))
	later_button = XSkinButton.apply(Button.new(), "", XUiSkin.FS_LIST)
	later_button.text = "稍后"
	later_button.focus_mode = Control.FOCUS_NONE
	later_button.pressed.connect(func(): later.emit())
	add_child(later_button)
	resized.connect(relayout)
	relayout()
	select(0)


func old_tag() -> String:
	return "原词条 · 沉睡" if kind == "pick" else "当前词条"


func relayout() -> void:
	var n := maxi(opts.size(), 1)
	var m := XSkinLayout.margin_for(size.x)
	var w := minf((size.x - m * 2.0 - GAP * (n - 1)) / n, 360.0)
	var x0 := (size.x - w * n - GAP * (n - 1)) / 2.0
	var y0 := 130.0
	for i in cards.size():
		cards[i].position = Vector2(x0 + i * (w + GAP), y0)
		cards[i].size = Vector2(w, CARD_H)
		cards[i].expand_bounds = Vector2(y0 - 60.0, size.y - 20.0)
	later_button.size = Vector2(240, 60)
	later_button.position = Vector2((size.x - 240.0) / 2.0, y0 + CARD_H + 36.0)
	queue_redraw()


func select(i: int) -> void:
	index = clampi(i, 0, maxi(opts.size() - 1, 0))
	for k in cards.size():
		var e = opts[k]
		cards[k].setup({"title": XTianqiJinranText.entry_name(e), "title_color": XUiSkin.TEXT,
			"subtitle": old_tag() if k == 0 else "新词条", "sections": [{"title": "", "size": XUiSkin.FS_AUX_MAX, "rows": [{"text": XTianqiJinranText.entry_desc(e, tier), "color": XUiSkin.TEXT}]}],
			"border_color": XUiSkin.GOLD if k == index else Color(XUiSkin.line_c(), 0.42),
			"buttons": [{"text": ("保留" if k == 0 else ("替换" if kind == "pick" else "选择")), "primary": k == index}], "button_index": 0 if k == index else -1})


## 挑定前问一次
func ask() -> void:
	if dlg != null:
		return
	XSound.system(1)
	dlg = XSkinConfirm.open(self, {"title": "留下「%s」？" % XTianqiJinranText.entry_name(opts[index]), "btn_h": BTN_H,
		"body": "", "buttons": ["确定", "取消"]})
	dlg.chosen.connect(func(i):
		_close_dlg()
		if i == 0:
			picked.emit(index)
		else:
			XSound.system(2))
	dlg.cancelled.connect(func():
		XSound.system(2)
		_close_dlg())


func _close_dlg() -> void:
	if dlg != null:
		dlg.close()
		dlg = null


func handle_input(event: InputEvent) -> bool:
	if dlg != null:
		return dlg.handle_input(event)
	if cards[index].expanded and event.is_action_pressed("ui_cancel"):
		cards[index].set_expanded(false)
		return true
	if event.is_action_pressed("ui_cancel"):
		XSound.system(2)
		later.emit()
		return true
	if event.is_action_pressed("ui_accept"):
		ask()
		return true
	var d := 0
	if event.is_action_pressed("ui_left", true):
		d = -1
	elif event.is_action_pressed("ui_right", true):
		d = 1
	if d != 0:
		XSound.system(0)
		select(posmod(index + d, opts.size()))
		return true
	return false


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.94))
	var f := XUiSkin.font("title")
	var title := "择一保留"
	var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_PAGE).x
	XUiSkin.ds(self, f, Vector2((size.x - w) / 2.0, 78), title, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_PAGE, XUiSkin.GOLD)
	var body := XUiSkin.font("body")
	var sw := body.get_string_size(_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX_MAX).x
	XUiSkin.ds(self, body, Vector2((size.x - sw) / 2.0, 112), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX_MAX, XUiSkin.TEXT_2)
