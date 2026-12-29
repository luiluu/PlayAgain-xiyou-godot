class_name XSkinCard
extends Control
## 【cc·天启篇·未经审查】详情牌：黑面板上从上往下排 图标＋名字（思源宋体，品质色）、一行辅助小字、说明（自动换行）、
## 若干分节（旧金小标题＋左名右值的行，或一段文字）、底部一排按钮（主按钮绯红渐变，焦点按钮带红乙选中条）。
## 内容太长时从下往上裁（说明、分节被按钮挡住的部分不画）；按钮总在底部。
## T288 卡 S（长说明卡分节）：分节多两种写法——cells（两列「名 值」格子）、行的 dim（还没到的分支画暗字），节可带 size（字号，行距 1.6 倍）；
## fold 开时放不下不再硬裁：牌底 56 高渐隐＋「Y 看完整说明 ▾」，按 Y 或点这一条，牌向左展开成 2 倍宽、整高（expand_bounds），
## 再按 Y／点一下／取消收回；展开后还放不下就能滚（手指拖、滚轮、上下键）。fold 关（默认）时画法与之前一样。

signal button_pressed(index: int)
signal expanded_changed(on: bool)

var icon: Texture2D
var icon_overlay: Texture2D
var title := ""
## T886：名字前不截的一段（「极限·」，金色）；每次 setup 不给就清掉
var title_prefix := ""
var title_color := XUiSkin.TEXT
var title_size := XUiSkin.FS_CARD
## T893：技能名下一行合成标签（XTianqiSkillCategory.tag_parts 返回值，含 key/name/color/badge/tip/parts/line）；每次 setup 不给就清掉
var category_tag: Dictionary = {}
var subtitle := ""
var subtitle_spans: Array = []
var notice := ""
var desc := ""
## [{title, lines: [{left, right, color, right_color}]}] 或 [{title, text}] 或 [{title, rows: [{text, color, spans, dim}]}]（每行自动换行、各自颜色；title 可空）
## 或 [{title, cells: [[名, 值], …]}]（T288：两列格子，名次要字、值正文；一格放不下半宽就独占一行）；各节可带 size（rows／cells 的字号）
var sections: Array = []
## 底部按钮之上给别的控件（如「给谁用」目标列表）留的高度：说明、分节画到这里为止
var reserve_bottom := 0.0
## [{text, primary, disabled}]（disabled：变暗、不触发）
var buttons: Array = []
var button_index := -1
var pad := XUiSkin.PAD_LG
## T024 选中放大：焦点按钮的字放大（按钮框不变，字放不下就不放大）
var sel_scale: XSkinSelScale
const BUTTON_H := 46.0
## 按钮高（T603：手机上要大一点的页面自己改，默认照旧）
var button_h := BUTTON_H
const LINE_H := 30.0
const SECTION_H := 36.0

## ---- T288 长说明卡 ----
## 牌边描边色（透明＝不画；说明卡按品质上色）
var border_color := Color(0, 0, 0, 0)
## 放不下时渐隐＋「看完整说明」可展开；false＝照旧从下面裁
var fold := false
## 展开后牌的上下沿（画布坐标）
var expand_bounds := Vector2(XUiSkin.TOP, XUiSkin.BOTTOM)
## 展开时向左展开成 2 倍宽；false＝宽度不变、只往上下长（战斗详情卡：不盖住战技列表和角色，小A核 P2-1）
var expand_wide := true
var expanded := false
## T360 F-11：浮层说明卡（XHelpCard 按节画的那张）：XUiSkin.detail_on() 开时底画 S3 暖炭实底＋柔投影，不画烟底亮雾边；常规右牌不设
var floating_s3 := false
var scroll := 0.0
## 仅展开态（Y 详情）才显示的补充规则节，收起时隐藏但会触发「Y 详情 ▾」入口
var detail_sections: Array = []
## T893：当前对象明确挂出的状态 ID 列表（消歧用，不给也能匹配全局状态表）；每次 setup 清空
var state_hints: Array = []
const FADE_H := 56.0
const STRIP_H := 40.0
const SCROLL_STEP := 54.0
const STATE_HIT_MIN_H := 44.0
var _overflow := false
var _max_scroll := 0.0
var _content_key := ""
var _sheet: Control
## 画的时候：_top_cut 以上、_cut_y 以下的行不画；_fade_y 往下的行渐淡（牌底渐隐）
var _top_cut := -INF
var _cut_y := INF
var _fade_y := INF
var _drag := XSkinDrag.new()
var _press := -1   # T339 D3：按着的按钮（按下 0ms 微缩压暗，松手清）
var _cat_tip_open := false
var _cat_tag_rect := Rect2()
var _sheet_cat_tag_rect := Rect2()
## T893：可点击状态名热区、键盘/手柄焦点与状态说明小弹窗（不套娃）
var _state_hits: Array = []
var _sheet_state_hits: Array = []
var _state_focus := -1
## 只借状态名的焦点和弹窗：自己不画牌面，可点的状态名由外面给（XSkinGearDetail）
var tip_only := false
## T959：嵌入外部滚动弹窗时，不画外框／阴影／印章，在独立裁剪层内按 scroll 像素滚动，弹窗本体仍挂在自身不被裁切
var embed := false
var _embed_body: Control
var _open_state_id := 0
var _open_state_target := ""
var _open_state_data: Dictionary = {}
var _open_state_anchor := Rect2()
var _open_state_in_sheet := false
var _state_popup: Control
var _state_backdrop: Control
## P1-2：记录弹窗消费过但尚未松开的确定／取消键与鼠标按下，松手前的连发与松手事件一律拦截，绝不落到战斗列表误放技能
var _popup_hold_actions: Dictionary = {}
var _popup_swallow_mouse_up := false
var _open_state_frame := -1  # 弹窗是哪一帧打开的：触屏点一下同一帧送来两份事件（模拟鼠标、触屏），第二份不能又把它关掉


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	sel_scale = XSkinSelScale.attach(self)
	resized.connect(_on_resized)


func _on_resized() -> void:
	if _embed_body != null:
		_embed_body.position = Vector2.ZERO
		_embed_body.size = size
		_embed_body.queue_redraw()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		if _open_state_id > 0 or _state_focus >= 0:
			close_state_popup()
			_state_focus = -1


func setup(d: Dictionary) -> XSkinCard:
	icon_overlay = d.get("icon_overlay")
	title_prefix = ""
	category_tag = {}
	subtitle_spans = []
	detail_sections = []
	state_hints = []
	for k in d:
		set(k, d[k])
	var cat_key := str([title_prefix + title, category_tag.get("line", ""), subtitle, subtitle_spans, desc, sections, detail_sections])
	if cat_key != _content_key:
		_cat_tip_open = false
		_state_focus = -1
		close_state_popup()
	if not fold:   # fold 由真切假（如技能页切到渡鸦账本说明）：展开的牌收掉，Y／取消回到页面（小A核 P2-2）
		_overflow = false
		_content_key = cat_key
		if expanded:
			set_expanded(false)
	else:
		if cat_key != _content_key:   # 换了一张牌：收起、回到顶
			_content_key = cat_key
			scroll = 0.0
			if expanded:
				set_expanded(false)
	queue_redraw()
	if _embed_body != null:
		_embed_body.queue_redraw()
	if _sheet != null and _sheet.visible:
		_sheet.queue_redraw()
	return self


## T959：嵌入滚动模式下的最大滚动距离与正文重绘
func max_scroll() -> float:
	return _max_scroll


func refresh_embed() -> void:
	if not embed:
		return
	_ensure_embed_body()
	_embed_body.position = Vector2.ZERO
	_embed_body.size = size
	_embed_body.visible = true
	var end := _body(_embed_body, 0.0, 0.0, size.x, INF, true)
	_max_scroll = maxf(0.0, end - size.y)
	scroll = clampf(scroll, 0.0, _max_scroll)
	_embed_body.queue_redraw()


func _ensure_embed_body() -> void:
	if _embed_body == null:
		_embed_body = Control.new()
		_embed_body.name = "EmbedBody"
		_embed_body.clip_contents = true
		_embed_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_embed_body.draw.connect(_draw_embed)
		add_child(_embed_body)
		move_child(_embed_body, 0)


func _draw_embed() -> void:
	if not embed or _embed_body == null:
		return
	# 硬件 clip_contents 负责裁剪，整张牌全部状态热区都收集以便键盘/手柄移焦点时滚进可视区（T959 P2-3）
	_top_cut = -INF
	_cut_y = INF
	_fade_y = INF
	var end := _body(_embed_body, 0.0, -scroll, size.x, INF, false)
	_top_cut = -INF
	_cut_y = INF
	_fade_y = INF
	_max_scroll = maxf(0.0, end + scroll - size.y)
	scroll = clampf(scroll, 0.0, _max_scroll)


## T959 P2-3：嵌入模式下键盘／手柄选状态词时，把选中的词滚进可视区并同步偏移命中框
func _scroll_state_focus_into_view() -> void:
	if not embed or _state_focus < 0 or _state_focus >= _state_hits.size():
		return
	var r: Rect2 = _state_hits[_state_focus].rect
	var pad_y := 16.0
	var dy := 0.0
	if r.position.y < pad_y:
		dy = r.position.y - pad_y
	elif r.end.y > size.y - pad_y:
		dy = r.end.y - (size.y - pad_y)
	if absf(dy) <= 0.5:
		return
	var before := scroll
	scroll_by(dy)
	var moved := scroll - before
	if absf(moved) > 0.01:
		for h in _state_hits:
			var hr: Rect2 = h.rect
			hr.position.y -= moved
			h.rect = hr
			var hhr: Rect2 = h.hit_rect
			hhr.position.y -= moved
			h.hit_rect = hhr
		var p := get_parent()
		if p is Control:
			(p as Control).queue_redraw()


## T959：嵌入模式下处理一次非拖动点击（点技能类别标签或状态名弹窗）
func try_tap_at(pt: Vector2) -> bool:
	if not category_tag.is_empty() and _cat_tag_rect.has_point(pt):
		close_state_popup()
		toggle_category_tip()
		XSound.system(0)
		return true
	var st_hit := _pick_state_hit(_state_hits, pt)
	if not st_hit.is_empty():
		open_state_popup(int(st_hit.state_id), st_hit.rect, false, str(st_hit.get("turns_override", "")), str(st_hit.get("target", "")))
		XSound.system(0)
		return true
	if _open_state_id > 0:
		close_state_popup()
		XSound.system(0)
		return true
	return false


func _is_main_canvas(t: Control) -> bool:
	return t == self or (t != null and t == _embed_body)


## T893：点击类别合成标签，切换显示／收起一句短解释（从唯一数据源 XTianqiSkillCategory.tip 读）
func toggle_category_tip() -> void:
	if category_tag.is_empty():
		return
	_cat_tip_open = not _cat_tip_open
	queue_redraw()
	if _embed_body != null and _embed_body.visible:
		refresh_embed()
	if _sheet != null and _sheet.visible:
		_sheet.queue_redraw()


func is_category_tip_open() -> bool:
	return _cat_tip_open and not category_tag.is_empty()


## 说明、分节能画到的最低处（按钮和 reserve_bottom 之上）
func content_bottom() -> float:
	return size.y - pad - (button_h + XUiSkin.GRID if not buttons.is_empty() else 0.0) - reserve_bottom


func button_rect(i: int) -> Rect2:
	var n := buttons.size()
	if n == 0:
		return Rect2()
	var gap := XSkinConfirm.btn_gap()   # T349 D1b：钮距 12px
	var w := (size.x - pad * 2 - gap * (n - 1)) / n
	return Rect2(pad + i * (w + gap), size.y - pad - button_h, w, button_h)


## 牌宽 width 时内容（不裁）要多高：牌头＋各节＋上下内边距＋按钮
func natural_height(width: float) -> float:
	var y := _body(self, pad, pad, width - pad * 2, INF, true)
	return y + pad + (button_h + XUiSkin.GRID if not buttons.is_empty() else 0.0) + reserve_bottom


## 收起时牌底「看完整说明」这一条（整条可点）
func strip_rect() -> Rect2:
	var cb := content_bottom()
	return Rect2(0, cb - FADE_H + 8.0, size.x, FADE_H + pad - 8.0)


func can_expand() -> bool:
	return fold and _overflow


func set_expanded(on: bool) -> void:
	if on == expanded:
		return
	close_state_popup()
	_state_focus = -1
	expanded = on
	scroll = 0.0
	if on:
		if _sheet == null:
			_sheet = Control.new()
			_sheet.clip_contents = true
			_sheet.z_index = 20
			_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
			_sheet.draw.connect(_draw_sheet)
			_sheet.gui_input.connect(_sheet_input)
			add_child(_sheet)
		var r := expanded_rect()
		_sheet.position = r.position
		_sheet.size = r.size
		_sheet.visible = true
		_sheet.queue_redraw()
	elif _sheet != null:
		_sheet.visible = false
	_drag.release()
	queue_redraw()
	expanded_changed.emit(on)


## 展开后的牌（本牌坐标）：右沿不动向左展开成 2 倍宽（画面放不下就贴左边 16），上下取 expand_bounds
func expanded_rect() -> Rect2:
	var g := get_global_rect().position if is_inside_tree() else position
	var vw := get_viewport_rect().size.x if is_inside_tree() else 1280.0
	var w2 := minf(size.x * (2.0 if expand_wide else 1.0), vw - 32.0)
	var x := clampf(g.x + size.x - w2, 16.0, maxf(16.0, vw - 16.0 - w2))
	return Rect2(Vector2(x, expand_bounds.x) - g, Vector2(w2, maxf(0.0, expand_bounds.y - expand_bounds.x)))


func scroll_by(dy: float) -> void:
	scroll = clampf(scroll + dy, 0.0, _max_scroll)
	if _sheet != null:
		_sheet.queue_redraw()
	if _embed_body != null and _embed_body.visible:
		_embed_body.queue_redraw()


static func _is_y(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k := event as InputEventKey
		return k.pressed and not k.echo and k.keycode == KEY_Y
	if event is InputEventJoypadButton:
		var j := event as InputEventJoypadButton
		return j.pressed and j.button_index == JOY_BUTTON_Y
	return false


static func _is_state_focus_key(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k := event as InputEventKey
		return k.pressed and not k.echo and k.keycode == KEY_I
	if event is InputEventJoypadButton:
		var j := event as InputEventJoypadButton
		return j.pressed and j.button_index == JOY_BUTTON_RIGHT_STICK
	return false


## 当前可见面（收起牌或展开浮层）里的可点状态热区列表
func state_hits() -> Array:
	return _sheet_state_hits if expanded else _state_hits


func set_tip_hits(hits: Array) -> void:
	_state_hits = hits
	if _state_focus >= hits.size():
		_state_focus = hits.size() - 1


func state_focus() -> int:
	return _state_focus


func open_state_id() -> int:
	return _open_state_id


func open_state_target() -> String:
	return _open_state_target


func state_popup_data() -> Dictionary:
	return _open_state_data


func state_popup_rect() -> Rect2:
	if _state_popup == null or not _state_popup.visible:
		return Rect2()
	return Rect2(_state_popup.get_global_rect().position if _state_popup.is_inside_tree() else _state_popup.position, _state_popup.size)


func focus_state(idx: int) -> void:
	var hits := state_hits()
	if hits.is_empty() or idx < 0:
		_state_focus = -1
	else:
		_state_focus = posmod(idx, hits.size())
		_scroll_state_focus_into_view()
	queue_redraw()
	if _embed_body != null and _embed_body.visible:
		_embed_body.queue_redraw()
	if _sheet != null and _sheet.visible:
		_sheet.queue_redraw()


func step_state_focus(dir: int) -> void:
	var hits := state_hits()
	if hits.is_empty():
		_state_focus = -1
		return
	_state_focus = 0 if _state_focus < 0 else posmod(_state_focus + dir, hits.size())
	_scroll_state_focus_into_view()
	queue_redraw()
	if _embed_body != null and _embed_body.visible:
		_embed_body.queue_redraw()
	if _sheet != null and _sheet.visible:
		_sheet.queue_redraw()


## 打开状态说明小弹窗（复用队伍状态页数据源，定位不盖住点击行、不出视口安全区，不做套娃；P2-2 透传本招回合；T957 按行对象写封顶后的数）
func open_state_popup(state_id: int, anchor: Rect2 = Rect2(), in_sheet := false, turns_override := "", target := "") -> bool:
	if state_id <= 0 or not XTianqiStateTip.on():
		return false
	if _open_state_id == state_id and _open_state_target == target and (_open_state_anchor == anchor or anchor == Rect2()) and _state_popup != null and _state_popup.visible:
		if Engine.get_process_frames() == _open_state_frame:
			return true
		close_state_popup()
		return false
	var data: Dictionary = tips.get(state_id, {}) if state_id >= TIP_BASE else XTianqiStateTip.popup_data(state_id, turns_override, target)
	if data.is_empty():
		return false
	_open_state_id = state_id
	_open_state_target = target
	_open_state_frame = Engine.get_process_frames()
	_open_state_data = data
	_open_state_anchor = anchor
	_open_state_in_sheet = in_sheet
	if _state_backdrop == null:
		_state_backdrop = Control.new()
		_state_backdrop.z_index = 39
		_state_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		_state_backdrop.gui_input.connect(_state_backdrop_input)
		add_child(_state_backdrop)
	if _state_popup == null:
		_state_popup = Control.new()
		_state_popup.z_index = 40
		_state_popup.mouse_filter = Control.MOUSE_FILTER_STOP
		_state_popup.draw.connect(_draw_state_popup)
		_state_popup.gui_input.connect(_state_popup_input)
		add_child(_state_popup)
	_place_state_popup()
	_state_backdrop.visible = true
	_state_popup.visible = true
	_state_popup.queue_redraw()
	queue_redraw()
	if _embed_body != null and _embed_body.visible:
		_embed_body.queue_redraw()
	if _sheet != null and _sheet.visible:
		_sheet.queue_redraw()
	return true


func close_state_popup() -> void:
	if _open_state_id == 0 and (_state_popup == null or not _state_popup.visible):
		return
	_open_state_id = 0
	_open_state_target = ""
	_open_state_data = {}
	_open_state_anchor = Rect2()
	if _state_backdrop != null:
		_state_backdrop.visible = false
	if _state_popup != null:
		_state_popup.visible = false
	queue_redraw()
	if _embed_body != null and _embed_body.visible:
		_embed_body.queue_redraw()
	if _sheet != null and _sheet.visible:
		_sheet.queue_redraw()


func _state_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				var gp: Vector2 = _state_backdrop.get_global_transform() * mb.position
				# 若点到另一个状态名直接切换，否则关闭弹窗（不穿透到底层防战斗误放）
				var host: Control = _sheet if (expanded and _sheet != null) else self
				var lp: Vector2 = host.get_global_transform().affine_inverse() * gp
				var hit := _pick_state_hit(state_hits(), lp)
				if not hit.is_empty():
					open_state_popup(int(hit.state_id), hit.rect, expanded, str(hit.get("turns_override", "")), str(hit.get("target", "")))
				else:
					close_state_popup()
					_popup_swallow_mouse_up = true
				XSound.system(0)
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				close_state_popup()
				_popup_swallow_mouse_up = true
				XSound.system(0)
		_state_backdrop.accept_event()
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var gp2: Vector2 = _state_backdrop.get_global_transform() * st.position
			var host2: Control = _sheet if (expanded and _sheet != null) else self
			var lp2: Vector2 = host2.get_global_transform().affine_inverse() * gp2
			var hit2 := _pick_state_hit(state_hits(), lp2)
			if not hit2.is_empty():
				open_state_popup(int(hit2.state_id), hit2.rect, expanded, str(hit2.get("turns_override", "")), str(hit2.get("target", "")))
			else:
				close_state_popup()
				_popup_swallow_mouse_up = true
			XSound.system(0)
		_state_backdrop.accept_event()


func _state_popup_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			close_state_popup()
			_popup_swallow_mouse_up = true
			XSound.system(0)
		_state_popup.accept_event()
		return
	if event is InputEventScreenTouch:
		if (event as InputEventScreenTouch).pressed:
			close_state_popup()
			_popup_swallow_mouse_up = true
			XSound.system(0)
		_state_popup.accept_event()


func _pick_state_hit(hits: Array, pt: Vector2) -> Dictionary:
	var clip := Rect2(Vector2.ZERO, size)
	if embed and not clip.has_point(pt):
		return {}
	var best := {}
	var best_d := INF
	for h in hits:
		if embed and not clip.intersects(h.rect as Rect2):
			continue
		var hr: Rect2 = h.hit_rect
		if hr.has_point(pt):
			var c: Vector2 = (h.rect as Rect2).get_center()
			var d := pt.distance_squared_to(c)
			if d < best_d:
				best_d = d
				best = h
	return best


func _measure_state_popup(w: float) -> float:
	if _open_state_data.is_empty():
		return 84.0
	var p := 14.0
	var inner_w := maxf(80.0, w - p * 2.0)
	var body := XUiSkin.font("body")
	var fs := XUiSkin.FS_AUX
	var y := p + 28.0 + 10.0   # 标题行 + 分割线
	var eff := str(_open_state_data.get("effect", ""))
	if eff != "":
		var lh := roundf(float(fs) * 1.52)
		y += float(maxi(1, XSkinText.wrap_ranges(eff, body, fs, inner_w).size())) * lh + 6.0
	var kvs: Array = _open_state_data.get("kv_rows", [])
	if not kvs.is_empty():
		var klh := roundf(float(fs) * 1.52)
		var lw := ceilf(body.get_string_size("消耗", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + float(fs) * 0.8)
		var vw := maxf(40.0, inner_w - lw)
		for kv in kvs:
			y += float(maxi(1, XSkinText.wrap_ranges(str(kv.get("text", "")), body, fs, vw).size())) * klh
	return maxf(84.0, y + p)


func _place_state_popup() -> void:
	if _state_popup == null or _state_backdrop == null:
		return
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(1280.0, 720.0)
	var my_g := get_global_rect().position if is_inside_tree() else position
	_state_backdrop.position = -my_g
	_state_backdrop.size = vp
	var safe := 16.0
	var pw := clampf(maxf(size.x, 300.0), 260.0, maxf(260.0, vp.x - safe * 2.0))
	var ph := minf(_measure_state_popup(pw), maxf(84.0, vp.y - safe * 2.0))
	var host: Control = _sheet if (_open_state_in_sheet and _sheet != null) else self
	var host_g := host.get_global_rect().position if host.is_inside_tree() else host.position
	var anchor_g := Rect2(host_g + _open_state_anchor.position, _open_state_anchor.size) if _open_state_anchor.size.x > 0.0 else Rect2(host_g, Vector2(host.size.x, 32.0))
	var gx := clampf(host_g.x, safe, maxf(safe, vp.x - safe - pw))
	var gap := 10.0
	var gy := 0.0
	if anchor_g.end.y + gap + ph <= vp.y - safe:
		gy = anchor_g.end.y + gap
	elif anchor_g.position.y - gap - ph >= safe:
		gy = anchor_g.position.y - gap - ph
	else:
		# 两侧都略紧时，优先放空余更大的一侧，绝不盖住点击行且不出安全区
		var below := (vp.y - safe) - (anchor_g.end.y + gap)
		var above := (anchor_g.position.y - gap) - safe
		if below >= above:
			gy = clampf(anchor_g.end.y + gap, safe, maxf(safe, vp.y - safe - ph))
		else:
			gy = clampf(anchor_g.position.y - gap - ph, safe, maxf(safe, vp.y - safe - ph))
	_state_popup.position = Vector2(gx, gy) - my_g
	_state_popup.size = Vector2(pw, ph)


func _draw_state_popup() -> void:
	if _state_popup == null or _open_state_data.is_empty():
		return
	var s := _state_popup
	var r := Rect2(Vector2.ZERO, s.size)
	var ci := s.get_canvas_item()
	var col: Color = _open_state_data.get("color", XUiSkin.GOLD_LIGHT)
	draw_float_s3(ci, r)
	if XTianqi.active(XState.current):  # T959：启封状态弹窗底改成完全不透实底，底下的字不再透上来；西游档原样
		var solid := StyleBoxFlat.new()
		solid.bg_color = Color(0.098, 0.090, 0.088, 1.0)
		solid.set_corner_radius_all(XUiSkin.RADIUS)
		solid.draw(ci, r)
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(col.r, col.g, col.b, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(XUiSkin.RADIUS)
	sb.draw(ci, r)
	var p := 14.0
	var x0 := p
	var w := s.size.x - p * 2.0
	var y := p
	var body := XUiSkin.font("body")
	var head := XUiSkin.font("title")
	var ic: Texture2D = _open_state_data.get("icon")
	var tx := x0
	if ic != null:
		s.draw_texture_rect(ic, Rect2(tx, y + 2.0, 24.0, 24.0), false)
		tx += 30.0
	var nm := str(_open_state_data.get("name", ""))
	var kind := str(_open_state_data.get("kind", ""))
	var kw := body.get_string_size(kind, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX).x if kind != "" else 0.0
	var hfit := XSkinList.fit_text(head, nm, maxf(40.0, x0 + w - tx - kw - 8.0), 19, 15)
	XUiSkin.ds(s, head, Vector2(tx, y + 20.0), str(hfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(hfit[1]), col)
	if kind != "":
		XUiSkin.ds(s, body, Vector2(x0 + w - kw, y + 19.0), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX, Color(col.r, col.g, col.b, 0.85))
	y += 30.0
	XUiSkin.draw_divider(s, x0, x0 + w, y, false, 1.0)
	y += 8.0
	var fs := XUiSkin.FS_AUX
	var lh := roundf(float(fs) * 1.52)
	var eff := str(_open_state_data.get("effect", ""))
	if eff != "":
		var saved_top := _top_cut
		var saved_cut := _cut_y
		var saved_fade := _fade_y
		_top_cut = -INF
		_cut_y = INF
		_fade_y = INF
		y = _paragraph(s, body, eff, y, x0, w, fs, XUiSkin.TEXT, s.size.y - p, [], false, lh, false)
		y += 6.0
		var kvs: Array = _open_state_data.get("kv_rows", [])
		if not kvs.is_empty():
			y = _kv_rows(s, body, kvs, y, x0, w, fs, lh, s.size.y - p, false, false)
		_top_cut = saved_top
		_cut_y = saved_cut
		_fade_y = saved_fade
	else:
		var kvs2: Array = _open_state_data.get("kv_rows", [])
		if not kvs2.is_empty():
			var saved_top2 := _top_cut
			var saved_cut2 := _cut_y
			var saved_fade2 := _fade_y
			_top_cut = -INF
			_cut_y = INF
			_fade_y = INF
			y = _kv_rows(s, body, kvs2, y, x0, w, fs, lh, s.size.y - p, false, false)
			_top_cut = saved_top2
			_cut_y = saved_cut2
			_fade_y = saved_fade2


## Y 展开／收起、状态焦点与弹窗键盘/手柄拦截、展开时上下键滚动、取消收回：在页面收键之前先看
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	# 0. P1-2：刚刚用于打开／关闭状态弹窗的鼠标松手或确定／取消键松开前，所有连发和松手一律拦截，绝不落到战斗列表误放或误退
	if _popup_swallow_mouse_up:
		# 两指点一下：第一指已把弹窗关掉，第二指转出来的右键不能再把下面的列表也退掉
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			XKeyMap.handled(self)
			return
		if event is InputEventMouseButton and not (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_popup_swallow_mouse_up = false
			XKeyMap.handled(self)
			return
		if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
			_popup_swallow_mouse_up = false
			XKeyMap.handled(self)
			return
	if not _popup_hold_actions.is_empty():
		for act in _popup_hold_actions.keys():
			if event.is_action_released(act):
				_popup_hold_actions.erase(act)
				XKeyMap.handled(self)
				return
			if event.is_action_pressed(act, true):
				XKeyMap.handled(self)
				return
	# 1. 状态说明弹窗开着时（P1-2 / P3-3）：
	#    - 鼠标左／右键与触屏直接在 _input 拦截（不依赖 Control 树序，战斗列表盖在上层也不会穿透或误放）；
	#    - 确定／取消／信息键的新按下关闭弹窗并锁住该键直到松手（连发 echo 只拦截不重复触发）；
	#    - 其余所有键盘与手柄按键（上下方向、Shift、Y 等）一律拦截不放行，防止改选技能或弹怪物图鉴。
	if _open_state_id > 0:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				if mb.button_index == MOUSE_BUTTON_LEFT:
					var gp: Vector2 = mb.position
					var in_pop := _state_popup != null and _state_popup.visible and _state_popup.get_global_rect().has_point(gp)
					if in_pop:
						close_state_popup()
						_popup_swallow_mouse_up = true
					else:
						var host: Control = _sheet if (expanded and _sheet != null) else self
						var lp: Vector2 = host.get_global_transform().affine_inverse() * gp
						var hit := _pick_state_hit(state_hits(), lp)
						if not hit.is_empty():
							open_state_popup(int(hit.state_id), hit.rect, expanded, str(hit.get("turns_override", "")), str(hit.get("target", "")))
						else:
							close_state_popup()
						_popup_swallow_mouse_up = true
					XSound.system(0)
				elif mb.button_index == MOUSE_BUTTON_RIGHT:
					close_state_popup()
					_popup_swallow_mouse_up = true
					XSound.system(0)
			XKeyMap.handled(self)
			return
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed and Engine.get_process_frames() != _open_state_frame:  # 同帧那份模拟鼠标刚打开它，这份只吞掉
				var gp2: Vector2 = st.position
				var in_pop2 := _state_popup != null and _state_popup.visible and _state_popup.get_global_rect().has_point(gp2)
				if in_pop2:
					close_state_popup()
					_popup_swallow_mouse_up = true
				else:
					var host2: Control = _sheet if (expanded and _sheet != null) else self
					var lp2: Vector2 = host2.get_global_transform().affine_inverse() * gp2
					var hit2 := _pick_state_hit(state_hits(), lp2)
					if not hit2.is_empty():
						open_state_popup(int(hit2.state_id), hit2.rect, expanded, str(hit2.get("turns_override", "")), str(hit2.get("target", "")))
					else:
						close_state_popup()
					_popup_swallow_mouse_up = true
				XSound.system(0)
			XKeyMap.handled(self)
			return
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
			var is_close_act := false
			for act in ["ui_cancel", "ui_accept"]:
				if event.is_action_pressed(act, true):
					is_close_act = true
					if not event.is_echo():
						close_state_popup()
						_popup_hold_actions[act] = true
						XSound.system(0)
					break
			if not is_close_act and _is_state_focus_key(event):
				close_state_popup()
				XSound.system(0)
			XKeyMap.handled(self)
		return
	# 2. 键盘／手柄进入状态焦点（I 键或手柄 R3；不占用手柄 Back，留给队伍栏收放）
	var hits := state_hits()
	if not hits.is_empty() and _is_state_focus_key(event):
		if _state_focus >= 0:
			focus_state(-1)
		else:
			focus_state(0)
		XSound.system(0)
		XKeyMap.handled(self)
		return
	# 3. 焦点停在状态名上：方向键移动、确定键打开弹窗（不穿透、连发不落到列表）、取消键退出焦点
	if _state_focus >= 0 and not hits.is_empty():
		if event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_left", true):
			step_state_focus(-1)
			XSound.system(0)
			XKeyMap.handled(self)
			return
		if event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_right", true):
			step_state_focus(1)
			XSound.system(0)
			XKeyMap.handled(self)
			return
		if event.is_action_pressed("ui_accept", true):
			if not event.is_echo():
				var h: Dictionary = hits[clampi(_state_focus, 0, hits.size() - 1)]
				open_state_popup(int(h.state_id), h.rect, expanded, str(h.get("turns_override", "")), str(h.get("target", "")))
				_popup_hold_actions["ui_accept"] = true
				XSound.system(0)
			XKeyMap.handled(self)
			return
		if event.is_action_pressed("ui_cancel", true):
			if not event.is_echo():
				_popup_hold_actions["ui_cancel"] = true
				focus_state(-1)
				XSound.system(0)
			XKeyMap.handled(self)
			return
	if not fold or not (expanded or _overflow):
		return
	if _is_y(event):   # Y 只管展开／收回这张牌，不放行给页面（战斗里不再顺带关详情，小A核 P2-1）
		set_expanded(not expanded)
		XSound.system(0)
		XKeyMap.handled(self)
		return
	if not expanded:
		return
	if event.is_action_pressed("ui_accept"):   # 展开时确定键不落到下面的列表（防误放技能、误用物品）
		XKeyMap.handled(self)
	elif event.is_action_pressed("ui_cancel"):
		set_expanded(false)
		XKeyMap.handled(self)
	elif event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		scroll_by(-SCROLL_STEP if event.is_action("ui_up") else SCROLL_STEP)
		XKeyMap.handled(self)


## 处理按钮的方向键／确定（页面焦点在牌上时转进来）
func handle_input(event: InputEvent) -> bool:
	if buttons.is_empty():
		return false
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		var d := -1 if event.is_action("ui_left") else 1
		button_index = 0 if button_index < 0 else posmod(button_index + d, buttons.size())   # 第一次按左右先落到第一个按钮
		queue_redraw()
		return true
	if event.is_action_pressed("ui_accept") and button_index >= 0:
		if not bool(buttons[button_index].get("disabled", false)):
			button_pressed.emit(button_index)
		return true
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _press >= 0:
		_press = -1
		queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in buttons.size():
			if button_rect(i).has_point(event.position):
				button_index = i
				_press = i if not bool(buttons[i].get("disabled", false)) else -1
				queue_redraw()
				if not bool(buttons[i].get("disabled", false)):
					button_pressed.emit(i)
				accept_event()
				return
		if not category_tag.is_empty() and _cat_tag_rect.has_point(event.position):
			close_state_popup()
			toggle_category_tip()
			XSound.system(0)
			accept_event()
			return
		var st_hit := _pick_state_hit(_state_hits, event.position)
		if not st_hit.is_empty():
			open_state_popup(int(st_hit.state_id), st_hit.rect, false, str(st_hit.get("turns_override", "")), str(st_hit.get("target", "")))
			XSound.system(0)
			accept_event()
			return
		if _open_state_id > 0:
			close_state_popup()
			XSound.system(0)
			accept_event()
			return
		if can_expand() and not expanded and strip_rect().has_point(event.position):
			set_expanded(true)
			XSound.system(0)
			accept_event()


## 展开的牌：滚轮、手指拖滚动；点一下（没拖）收回
func _sheet_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			scroll_by(-SCROLL_STEP if mb.button_index == MOUSE_BUTTON_WHEEL_UP else SCROLL_STEP)
			_sheet.accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag.press(mb.position, scroll)
			elif _drag.release():
				if not category_tag.is_empty() and _sheet_cat_tag_rect.has_point(mb.position):
					close_state_popup()
					toggle_category_tip()
					XSound.system(0)
				else:
					var sh_hit := _pick_state_hit(_sheet_state_hits, mb.position)
					if not sh_hit.is_empty():
						open_state_popup(int(sh_hit.state_id), sh_hit.rect, true, str(sh_hit.get("turns_override", "")), str(sh_hit.get("target", "")))
						XSound.system(0)
					elif _open_state_id > 0:
						close_state_popup()
						XSound.system(0)
					else:
						set_expanded(false)
						XSound.system(0)
			_sheet.accept_event()
	elif event is InputEventMouseMotion and _drag.active():
		var to := _drag.motion((event as InputEventMouseMotion).position, XSkinDrag.is_touch_event(event))
		if not is_nan(to):
			scroll_by(to - scroll)
		_sheet.accept_event()


func _draw() -> void:
	if tip_only:
		return
	if embed:
		_ensure_embed_body()
		_embed_body.position = Vector2.ZERO
		_embed_body.size = size
		_embed_body.visible = true
		_embed_body.queue_redraw()
		return
	if _embed_body != null:
		_embed_body.visible = false
	if expanded:
		return   # 展开时由 _sheet 画整张
	var ci := get_canvas_item()
	var pol := XUiSkin.polish_on()
	if floating_s3 and XUiSkin.detail_on():
		draw_float_s3(ci, Rect2(Vector2.ZERO, size))
	else:
		XUiSkin.shadow_style().draw(ci, Rect2(Vector2.ZERO, size))
		XUiSkin.panel_style().draw(ci, Rect2(Vector2.ZERO, size))
	_draw_border(ci, Rect2(Vector2.ZERO, size))
	if pol and size.x >= 260.0 and size.y >= 240.0:
		var seal := XSkinArt.part("seven_seal_128x128")
		if seal != null:
			var bottom_y := content_bottom()
			var sr := Rect2(Vector2(size.x - 108.0 - pad * 0.5, maxf(pad, bottom_y - 104.0)).round(), Vector2(108.0, 108.0))
			draw_texture_rect(seal, sr, false, Color(0.95, 0.84, 0.62, 0.055))
	var bottom := content_bottom()
	_overflow = false
	if fold:
		_overflow = not detail_sections.is_empty() or natural_height(size.x) > size.y + 0.5
	if _overflow:
		_fade_y = bottom - FADE_H
		_body(self, pad, pad, size.x - pad * 2, bottom - 20.0, false)
		_fade_y = INF
		_draw_strip(self, Rect2(0, bottom - 24.0, size.x, 24.0), _strip_text(false))
	else:
		_body(self, pad, pad, size.x - pad * 2, bottom, false)
	sel_scale.sel(button_index if button_index >= 0 and button_index < buttons.size() else null)
	var body := XUiSkin.font("body")
	for i in buttons.size():
		var r := button_rect(i)
		var b: Dictionary = buttons[i]
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(XUiSkin.btn_radius(button_h))
		if bool(b.get("primary", false)) and not bool(b.get("disabled", false)):
			XUiSkin.primary_button_style(sb, i == button_index)
		else:
			sb.bg_color = Color(0.06, 0.05, 0.048, 0.38) if pol else Color(0, 0, 0, 0)
			sb.border_color = Color(XUiSkin.line_c(), 0.52) if pol else Color(XUiSkin.LINE, 0.55)
			sb.set_border_width_all(1)
		sb.bg_color = XSkinButton.press_color(sb.bg_color, _press == i)
		r = XSkinButton.press_rect(r, _press == i)
		if i == button_index and XUiSkin.detail_on():
			sb.shadow_size = 0   # T349 D1b：焦点由双环表达，不再垫红晕
		sb.draw(ci, r)
		if i == button_index:
			if not XUiSkin.detail_on():
				XUiSkin.draw_select(ci, r.grow(3), XUiSkin.breath_alpha())
			elif XUiSkin.show_focus_ring():
				XUiSkin.draw_focus_ring(ci, r, XUiSkin.btn_radius(button_h))   # T349 D1b
		var t := str(b.get("text", ""))
		var bfs := XSkinSelScale.fs(XUiSkin.FS_LIST, sel_scale.k(i), floori(r.size.y * 0.66))
		var tw := body.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
		if bfs != XUiSkin.FS_LIST and tw > r.size.x - 12.0:
			bfs = XUiSkin.FS_LIST
			tw = body.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
		XUiSkin.ds(self, body, Vector2(r.position.x + (r.size.x - tw) / 2.0, r.position.y + r.size.y / 2.0 + bfs * 0.36), t,
			HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, XUiSkin.TEXT_3 if bool(b.get("disabled", false)) else XUiSkin.TEXT)


## 浮层实底（T360 F-11）：柔投影＋S3 暖炭九宫（94% 不透明），没有亮雾边
static func draw_float_s3(ci: RID, r: Rect2) -> void:
	var sh := StyleBoxFlat.new()
	sh.draw_center = false
	sh.shadow_color = Color(0, 0, 0, 0.55)
	sh.shadow_size = 12
	sh.shadow_offset = Vector2(0, 8)
	sh.set_corner_radius_all(XUiSkin.RADIUS)
	sh.draw(ci, r)
	RenderingServer.canvas_item_add_nine_patch(ci, r, Rect2(0, 0, 96, 96), XSkinConfirm.s3_panel_tex().get_rid(), Vector2(24, 24), Vector2(24, 24),
		RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, Color.WHITE)


func _draw_border(ci: RID, r: Rect2) -> void:
	if border_color.a <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(XUiSkin.RADIUS)
	sb.draw(ci, r)


## 展开的牌：整张面板＋内容（往上滚 scroll）＋牌底「收起」一条；_sheet 自己裁掉出界的部分
func _draw_sheet() -> void:
	var s := _sheet
	var r := Rect2(Vector2.ZERO, s.size)
	var ci := s.get_canvas_item()
	var pol := XUiSkin.polish_on()
	XUiSkin.panel_style().draw(ci, r)
	if XUiSkin.detail_on():   # T349 D1b：展开面是浮层，底用 S3
		RenderingServer.canvas_item_add_nine_patch(ci, r, Rect2(0, 0, 96, 96), XSkinConfirm.s3_panel_tex().get_rid(), Vector2(24, 24), Vector2(24, 24),
			RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, Color.WHITE)
	else:
		s.draw_rect(r, Color(XUiSkin.panel_low_c(), 0.62 if pol else 0.55))   # 压在下面的列表上，面板要不透明些
	_draw_border(ci, r)
	var bottom := s.size.y - pad - STRIP_H
	_top_cut = pad
	_cut_y = bottom
	_fade_y = bottom - 28.0 if scroll < _max_scroll - 0.5 else INF
	var end := 0.0
	if detail_sections.is_empty():
		end = _body(s, pad, pad - scroll, s.size.x - pad * 2, INF, false)
	else:
		var saved_secs := sections
		sections = saved_secs + detail_sections
		end = _body(s, pad, pad - scroll, s.size.x - pad * 2, INF, false)
		sections = saved_secs
	_top_cut = -INF
	_cut_y = INF
	_fade_y = INF
	_max_scroll = maxf(0.0, end + scroll - bottom)
	scroll = clampf(scroll, 0.0, _max_scroll)
	if _max_scroll > 0.0:   # 右边一条细滚动条（美化态拓宽至 6px 圆角暖金）
		var track := bottom - pad
		var th := maxf(24.0, track * track / (track + _max_scroll))
		var ty := pad + (track - th) * (scroll / _max_scroll)
		if pol:
			XUiSkin.draw_scrollbar(s, Rect2(s.size.x - 10.0, pad, 6.0, track), ty, th)
		else:
			s.draw_rect(Rect2(s.size.x - 6.0, ty, 3.0, th), Color(XUiSkin.LINE, 0.45))
	XUiSkin.draw_divider(s, pad, s.size.x - pad, bottom + 6.0, false, 1.0)
	_draw_strip(s, Rect2(0, bottom + 6.0, s.size.x, s.size.y - pad * 0.5 - bottom - 6.0), _strip_text(true))


func _strip_text(open: bool) -> String:
	var touch := XSkinKeyHints.touch_mode()
	if open:
		return "收起 ▴" if touch else "Y 收起 ▴"
	return "详情 ▾" if touch else "Y 详情 ▾"


## 牌底居中一行提示（「看完整说明 ▾」「收起 ▴」），r 是这一条
func _draw_strip(t: Control, r: Rect2, text: String) -> void:
	var body := XUiSkin.font("body")
	var fs := XUiSkin.FS_AUX
	var tw := body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	XUiSkin.ds(t, body, Vector2(r.position.x + (r.size.x - tw) / 2.0, r.position.y + r.size.y / 2.0 + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, XUiSkin.TEXT_2)


## 这一行（y 起、高 lh）画多亮：0＝不画（在 _top_cut 之上或 _cut_y 之下）；_fade_y 往下渐淡
func _vis(y: float, lh: float) -> float:
	if y < _top_cut - 2.0 or y + lh > _cut_y + 0.5:
		return 0.0
	if y + lh > _fade_y:
		return clampf(1.0 - (y + lh - _fade_y) / FADE_H, 0.12, 1.0)
	return 1.0


func _fa(c: Color, a: float) -> Color:
	return Color(c, c.a * a) if a < 1.0 else c


## 牌头＋各节，从 (x0, y) 往下排，宽 w；画在 t 上（dry：只量不画）。bottom 以下的不画（行、节放不下就停）；
## 展开滚动、渐隐时按 _vis 定每行画不画、多亮。返回排完的 y。
func _body(t: Control, x0: float, y: float, w: float, bottom: float, dry: bool) -> float:
	var start_y := y
	var body := XUiSkin.font("body")
	var head := XUiSkin.font("title")
	var num := XUiSkin.font("num")
	var pol := XUiSkin.polish_on()
	var x := x0
	if icon != null:
		if not dry and _vis(y, 48.0) > 0.0:
			var ir := XUiSkin.inline_icon_rect(x, y + 24.0, 48.0, title_size) if XUiSkin.detail_on() else Rect2(x, y, 48, 48)
			t.draw_texture_rect(icon, ir, false)
			if icon_overlay != null:
				t.draw_texture_rect(icon_overlay, ir, false)
		x += 48 + 12
	if title != "":
		if not dry and _vis(y, 48.0) > 0.0:
			var ty := y + (48 - title_size) / 2.0 + title_size * 0.86 if icon != null else y + title_size * 0.86
			var fit := XSkinList.fit_prefixed(head, title_prefix, title, x0 + w - x, title_size, 20)   # 长名字先缩到 20 号，再放不下加省略号
			if title_prefix != "":
				XUiSkin.ds(t, head, Vector2(x, ty), title_prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, fit[1], XUiSkin.GOLD)
				x += fit[2]
			XUiSkin.ds(t, head, Vector2(x, ty), fit[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fit[1], title_color)
		y += maxf(48.0 if icon != null else 0.0, title_size * 1.25)
	if not dry:
		if _is_main_canvas(t):
			_cat_tag_rect = Rect2()
			_state_hits = []
		else:
			_sheet_cat_tag_rect = Rect2()
			_sheet_state_hits = []
	if not category_tag.is_empty():
		y = _draw_category_tag(t, body, x0, y, w, bottom, dry)
	if subtitle != "":
		y += 4
		if not dry and _vis(y, XUiSkin.FS_AUX_MAX) > 0.0:
			if XUiSkin.detail_on():
				var smin := maxi(12, XUiSkin.FS_AUX - 3) if XTianqiGearCard.on() else XUiSkin.FS_AUX
				var sfit := XSkinList.fit_text(body, subtitle, w, XUiSkin.FS_AUX, smin)   # T360 F-10：超长加省略号，不被右缘硬截断；T938：启封窄牌微缩保等级
				if not subtitle_spans.is_empty() and str(sfit[0]) == subtitle:
					_span_line(t, body, subtitle_spans, 0, subtitle.length(), Vector2(x0, y + XUiSkin.FS_AUX_MAX * 0.86), int(sfit[1]))
				else:
					XUiSkin.ds(t, body, Vector2(x0, y + XUiSkin.FS_AUX_MAX * 0.86), str(sfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(sfit[1]), XUiSkin.TEXT_2)
			else:
				if not subtitle_spans.is_empty():
					_span_line(t, body, subtitle_spans, 0, subtitle.length(), Vector2(x0, y + XUiSkin.FS_AUX_MAX * 0.86), XUiSkin.FS_AUX)
				else:
					XUiSkin.ds(t, body, Vector2(x0, y + XUiSkin.FS_AUX_MAX * 0.86), subtitle, HORIZONTAL_ALIGNMENT_LEFT, w, XUiSkin.FS_AUX, XUiSkin.TEXT_2)
		y += XUiSkin.FS_AUX_MAX + 6
	if notice != "":
		y += 6
		notice = XStatText.show(notice)
		var nranges := XSkinText.wrap_ranges(notice, body, XUiSkin.FS_AUX, w - 20.0)   # T338 D2：避头尾＋防孤字
		var nlh := roundf(XUiSkin.FS_AUX * 1.45)
		var ncnt := maxi(1, nranges.size())
		var nh := float(ncnt) * nlh + 10.0
		if y + nh <= bottom:
			if not dry and _vis(y, nh) > 0.0:
				var nsb := StyleBoxFlat.new()
				nsb.bg_color = Color(0.14, 0.105, 0.068, 0.72) if pol else Color(XUiSkin.GOLD, 0.14)
				nsb.border_color = Color(XUiSkin.GOLD, 0.55)
				nsb.set_border_width_all(1)
				nsb.set_corner_radius_all(XUiSkin.ROW_RADIUS)
				nsb.draw(t.get_canvas_item(), Rect2(x0, y, w, nh))
				if pol:
					t.draw_rect(Rect2(x0 + 1.0, y + 4.0, 2.5, maxf(4.0, nh - 8.0)), Color(XUiSkin.GOLD, 0.85))
				for li in nranges.size():
					var r := nranges[li]
					XUiSkin.ds(t, body, Vector2(x0 + 10.0, y + 5.0 + float(li) * nlh + XUiSkin.FS_AUX * 0.96), notice.substr(r.x, r.y - r.x), HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX, XUiSkin.GOLD_LIGHT)   # -1：XSkinText 允许行尾挂出标点，不能按 w 裁
			y += nh + 4
	if desc != "":
		y += 8
		var desc_scan := XTianqiStateTip.on() and XTianqiStateTip.has_term_hint(state_hints)
		for part in (desc.split("\n", false) if fold else PackedStringArray([desc])):
			y = _paragraph(t, body, part, y, x0, w, XUiSkin.FS_AUX_MAX, XUiSkin.TEXT_2 if fold else XUiSkin.TEXT, bottom, [], dry, -1.0, desc_scan)
	for sec in sections:
		var has_title := str(sec.get("title", "")) != ""
		var min_sec_h := (SECTION_H if has_title else 14.0) + (roundf(float(int(sec.get("size", XUiSkin.FS_AUX))) * 1.5) if (not dry and has_title) else 0.0)
		if not dry and not has_title and (sec.has("nums") or sec.has("cells") or sec.has("kv_rows") or str(sec.get("tag", "")) == "flavor"):
			min_sec_h += roundf(float(int(sec.get("size", XUiSkin.FS_AUX))) * 1.6)   # T907：一行都放不下就不画，免得牌底只剩几条空分隔线
		if y + min_sec_h > bottom:
			break
		var big: bool = sec.has("size")
		var fs := int(sec.get("size", XUiSkin.FS_AUX))
		var lh := roundf(fs * 1.6) if big else -1.0
		var skip_top_div := embed and y <= start_y + 1.0
		var va := 1.0
		if not skip_top_div:
			y += 6
			va = _vis(y, SECTION_H if has_title else 12.0)
			if not dry and va > 0.0:
				XUiSkin.draw_divider(t, x0, x0 + w, y, false, va)
			y += 6 if not has_title else 4
		else:
			y += 2
			va = _vis(y, SECTION_H if has_title else 12.0)
		if has_title:
			if not dry and va > 0.0:
				var sx := x0
				if pol:
					t.draw_rect(Rect2(x0, y + XUiSkin.FS_AUX_MAX * 1.1 - 12.0, 2.0, 12.0), _fa(Color(XUiSkin.GOLD, 0.88), va))
					sx += 7.0
				XUiSkin.ds(t, body, Vector2(sx, y + XUiSkin.FS_AUX_MAX * 1.1), str(sec.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, w - (sx - x0), XUiSkin.FS_AUX_MAX, _fa(XUiSkin.GOLD, va))
			y += SECTION_H - 10
		if sec.has("kv_rows"):
			y = _kv_rows(t, body, sec.kv_rows, y, x0, w, fs, lh, bottom, dry, true)
		if sec.has("nums"):
			y = _nums(t, body, sec, y, x0, w, fs, roundf(fs * 1.6), bottom, dry)
		var sec_rows: Array = sec.get("rows", [])
		var ov_fmt := str(sec.get("overflow_hint", ""))
		var sec_scan_states := not (str(sec.get("tag", "")) in ["detail", "flavor", "desc_only"]) and XTianqiStateTip.on()
		for ri in sec_rows.size():
			var row: Dictionary = sec_rows[ri]
			var col: Color = XUiSkin.TEXT_3 if bool(row.get("dim", false)) else row.get("color", XUiSkin.TEXT_2)
			var line := str(row.get("text", ""))
			var row_fs := fs
			if bool(row.get("fit_width", false)):
				while row_fs > 1 and body.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, row_fs).x > w:
					row_fs -= 1
			if not dry and ov_fmt != "":
				var row_lh := lh if lh >= 0.0 else roundf(float(row_fs) * (1.56 if XUiSkin.polish_on() and XUiSkin.font_mult() <= 1.05 else 1.5))
				var row_h := float(XSkinText.wrap_ranges(XStatText.show(line), body, row_fs, w).size()) * row_lh
				var rem := sec_rows.size() - ri
				if (rem > 1 and y + row_h + row_lh > bottom) or (rem == 1 and y + row_h > bottom):
					if y + row_lh <= bottom:
						y = _paragraph(t, body, ov_fmt % rem, y, x0, w, row_fs, XUiSkin.TEXT_3, bottom, [], false, lh, false)
					break
			var r_hints: Array = ([int(row.sid)] + state_hints) if int(row.get("sid", 0)) > 0 else state_hints
			y = _paragraph(t, body, line, y, x0, w, row_fs, col, bottom, row.get("spans", []), dry, lh, sec_scan_states, r_hints, str(row.get("state_target", "")))
		if sec.has("cmp"):
			y = _cmp(t, body, sec.cmp, y, x0, w, fs, roundf(fs * 1.6), bottom, dry)
		if sec.has("cells"):
			y = _cells(t, body, sec.cells, y, x0, w, fs, roundf(fs * 1.6), bottom, dry)
		if sec.has("text"):
			y = _paragraph(t, body, str(sec.text), y, x0, w, XUiSkin.FS_AUX, XUiSkin.TEXT_2, bottom, [], dry)
		var lfs := XUiSkin.FS_AUX if LINES_V2 else 15
		var nfs := XUiSkin.fs(21) if LINES_V2 else 21
		var llh := line_h()
		for ln in sec.get("lines", []):
			if y + llh > bottom:
				break
			if not dry and _vis(y, llh) > 0.0:
				var base := y + llh / 2.0
				XUiSkin.ds(t, body, Vector2(x0, base + lfs * 0.36), XStatText.label(str(ln.get("left", ""))), HORIZONTAL_ALIGNMENT_LEFT, w * 0.6, lfs, XStatText.tint(str(ln.get("left", "")), ln.get("color", XUiSkin.TEXT_2)))
				var rt := str(ln.get("right", ""))
				if rt != "":
					# 右标签：带汉字（「现在」「默认」）走正文字、同左边字号（T300 小A核 P2-4）；数字和符号（→▲▼✓✗）照旧窄体数字字（T304 小A核 P2-1）
					var rf: Font = body if LINES_V2 and _has_cjk(rt) else num
					var rfs := lfs if rf == body and LINES_V2 else nfs
					var rw := rf.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x
					XUiSkin.ds(t, rf, Vector2(x0 + w - rw, base + rfs * 0.36), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, ln.get("right_color", XUiSkin.TEXT))
			y += llh
	return y


## T300 小A核 P2-4：「可选」这类 lines 节的字号跟字体大小设置（左 FS_AUX、右数字 fs(21)），行高随字号撑开（130% 时 30→34）。
## false＝写死 15／21、行高 30（旧）
static var LINES_V2 := true


## lines 节的行高：不小于 LINE_H，字号放大时按数字字号×1.25 撑开
static func line_h() -> float:
	return maxf(LINE_H, roundf(XUiSkin.fs(21) * 1.25)) if LINES_V2 else LINE_H


static func _has_cjk(t: String) -> bool:
	for k in t.length():
		var c := t.unicode_at(k)
		if (c >= 0x4e00 and c <= 0x9fff) or (c >= 0x3400 and c <= 0x4dbf) or (c >= 0xf900 and c <= 0xfaff):
			return true
	return false


## T893 第四步：一项一行两字名目键值清单（左列固定对齐两字名目，右列正文/spans 自动避头尾换行）
func _kv_rows(t: Control, f: Font, rows: Array, y: float, x0: float, w: float, fs: int, lh: float, bottom: float, dry: bool, scan_states := false) -> float:
	var row_lh := lh if lh >= 0.0 else roundf(float(fs) * (1.56 if XUiSkin.polish_on() and XUiSkin.font_mult() <= 1.05 else 1.5))
	var label_w := ceilf(f.get_string_size("消耗", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + float(fs) * 0.8)
	for kv in rows:
		if kv.has("head"):  # T907 装备卡：名目有三个字的（暴击率），整列跟着让
			label_w = maxf(label_w, ceilf(f.get_string_size(str(kv.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + float(fs) * 0.8))
	var val_w := maxf(40.0, w - label_w)
	var off := (row_lh - roundf(float(fs) * 1.5)) / 2.0
	var under := ""  # 左边留空的行归上面那个名目
	for kv in rows:
		if y + row_lh > bottom:
			break
		var lbl := str(kv.get("label", ""))
		under = lbl if lbl != "" else under
		var txt := str(kv.get("text", ""))
		var is_dim := bool(kv.get("dim", false))
		var lcol: Color = XUiSkin.TEXT_3 if is_dim else kv.get("label_color", XUiSkin.TEXT_2)
		var vcol: Color = XUiSkin.TEXT_3 if is_dim else kv.get("color", XUiSkin.TEXT)
		if lbl != "" and not dry:
			var a := _vis(y, row_lh)
			if a > 0.0:
				XUiSkin.ds(t, f, Vector2(x0, y + off + float(fs) * 1.1), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(lcol, a))
		var spans: Array = kv.get("spans", [])
		var row_scan := scan_states and not is_dim and str(kv.get("group", "")) != "套装" and under not in ["消耗", "冷却", "等级", "熟练", "上限", "极限", "伤害", "武器"]
		var val_fs := fs
		if lbl in ["消耗", "冷却", "等级", "极限"] and txt != "":
			var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, val_fs).x
			if tw > val_w and tw <= val_w * 1.42:
				while val_fs > 13 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, val_fs).x > val_w:
					val_fs -= 1
		var kv_hints: Array = ([int(kv.sid)] + state_hints) if int(kv.get("sid", 0)) > 0 else state_hints
		var kv_target := str(kv.get("state_target", ""))
		if kv.get("wide", false):  # 没有名目、顶格写的一行（套装名）
			y = _paragraph(t, f, txt, y, x0, w, val_fs, vcol, bottom, spans, dry, row_lh, false)
		elif txt == "" and spans.is_empty():
			y += row_lh
		else:
			y = _paragraph(t, f, txt, y, x0 + label_w, val_w, val_fs, vcol, bottom, spans, dry, row_lh, row_scan, kv_hints, kv_target)
	return y


## 点得开的小弹窗内容（词条看成色和三档的数）：号 → {name, kind, color, effect, kv_rows}。号从 TIP_BASE 起，不和状态号撞
const TIP_BASE := 9000000
static var tips := {}
const TIP_CAP := 256   # 最多记这么多，满了先丢最早记的一批；屏上那几条都是刚记的，丢不到
static func tip_id(d: Dictionary) -> int:
	if d.has("_id") and tips.has(d._id):
		return d._id
	if tips.size() >= TIP_CAP:
		for old in tips.keys().slice(0, TIP_CAP / 4):
			tips.erase(old)
	var id := TIP_BASE + absi(hash([d.get("name", ""), d.get("kind", ""), d.get("effect", ""), str(d.get("kv_rows", []))])) % 900000
	d["_id"] = id
	tips[id] = d
	return id


## 数字在前的行（T907，XSkinNumRows）；带 tip 的整行可点
func _nums(t: Control, f: Font, sec: Dictionary, y: float, x0: float, w: float, fs: int, lh: float, bottom: float, dry: bool) -> float:
	var lines := XSkinNumRows.layout(sec.nums, int(sec.get("cols", 1)), w, fs, f)
	for i in lines.size():
		var line: Array = lines[i]
		if y + lh > bottom:
			break
		var q: Dictionary = line[0].item
		if not dry and q.has("tip") and line[0].first:  # 折行的整条都能点；开头一行滚出去了，剩下的照样能点
			var n := mini(XSkinNumRows.span(lines, i), maxi(1, floori((bottom - y) / lh)))
			var seen := 0.0
			for j in n:
				seen = maxf(seen, _vis(y + j * lh, lh))
			if seen > 0.0:
				var bucket: Array = _state_hits if _is_main_canvas(t) else _sheet_state_hits
				var id := tip_id(q.tip)
				var foc := ((_is_main_canvas(t) and not expanded) or (t == _sheet and expanded)) and _state_focus == bucket.size()
				if foc or _open_state_id == id:
					XSkinNumRows.draw_focus(t, Rect2(x0 - 4.0, y + 1.0, w + 8.0, lh * n - 2.0), seen)
				bucket.append({"rect": Rect2(x0, y, w, lh * n), "hit_rect": Rect2(x0 - 4.0, y, w + 8.0, lh * n), "state_id": id, "name": str(q.tip.name), "turns_override": ""})
		var a := _vis(y, lh)
		if not dry and a > 0.0:
			XSkinNumRows.draw_line(t, line, x0, y + fs * 1.1 + (lh - roundf(fs * 1.5)) / 2.0, w, fs, f, a)
		y += lh
	return y


## 比较表（T907）：名目｜这件给的数｜▲▼变化，三列都靠左排。rows＝[[名目, 数或空, 差值]…]，差值 0 不写
func _cmp(t: Control, f: Font, rows: Array, y: float, x0: float, w: float, fs: int, lh: float, bottom: float, dry: bool) -> float:
	var c1 := 0.0
	var c2 := 0.0
	for r in rows:
		c1 = maxf(c1, f.get_string_size(str(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		c2 = maxf(c2, f.get_string_size(str(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	c1 += float(fs) * 0.8
	c2 += float(fs) * 1.6 if c2 > 0.0 else 0.0
	for r in rows:
		if y + lh > bottom:
			break
		var a := _vis(y, lh)
		if not dry and a > 0.0:
			var by := y + fs * 1.1 + (lh - roundf(fs * 1.5)) / 2.0
			XUiSkin.ds(t, f, Vector2(x0, by), str(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(XStatText.tint(str(r[0]), XUiSkin.TEXT_2), a))
			if str(r[1]) != "":
				XUiSkin.ds(t, f, Vector2(x0 + c1, by), str(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(XStatText.tint(str(r[0]), XUiSkin.TEXT), a))
			var d := int(r[2])
			if d != 0:
				XUiSkin.ds(t, f, Vector2(x0 + c1 + c2, by), ("▲" if d > 0 else "▼") + XMenu._group(absi(d)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(XUiSkin.UP if d > 0 else XUiSkin.DOWN, a))
		y += lh
	return y


## 两列「名 值」格子：名次要字、值正文，两格一行；一格比半宽还宽就独占一行（再长自动换行）
func _cells(t: Control, f: Font, cells: Array, y: float, x0: float, w: float, fs: int, lh: float, bottom: float, dry: bool) -> float:
	var half := w / 2.0
	var col := 0
	for c in cells:
		var nm := XStatText.label(str(c[0]))
		var val := str(c[1]) if c.size() > 1 else ""
		var nm_col := XStatText.tint(nm, XUiSkin.TEXT_2)   # T888：属性名和数同色
		var val_col := XStatText.tint(nm, XUiSkin.TEXT)
		var nw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cw := nw + (8.0 + f.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if val != "" else 0.0)
		if cw > half - 8.0:
			if col == 1:
				y += lh
				col = 0
			var spans := [[nm + ("　" if val != "" else ""), nm_col], [val, val_col]]
			y = _paragraph(t, f, nm + ("　" if val != "" else "") + val, y, x0, w, fs, XUiSkin.TEXT, bottom, spans, dry, lh)
			continue
		if col == 0 and y + lh > bottom:
			return y
		var a := _vis(y, lh)
		if not dry and a > 0.0:
			var cx := x0 + half * col
			var by := y + fs * 1.1 + (lh - roundf(fs * 1.5)) / 2.0
			XUiSkin.ds(t, f, Vector2(cx, by), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(nm_col, a))
			if val != "":
				XUiSkin.ds(t, f, Vector2(cx + nw + 8.0, by), val, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(val_col, a))
		col += 1
		if col == 2:
			col = 0
			y += lh
	if col == 1:
		y += lh
	return y


## spans（可选）：[[字, 颜色], …] 拼起来＝text，逐段上色（装备「自带」属性分色，T095）
## lh：行距（<0＝字号×1.5，同旧；美化态 100% 字号下略舒展至 1.56，130% 保持 1.5 防溢出）；展开滚动、渐隐按 _vis
## scan_states：启封模式下识别状态名、画细虚线并记录 ≥44px 点击热区（弹窗自身恒为 false 不套娃）
func _paragraph(t: Control, f: Font, text: String, y: float, x0: float, w: float, fs: int, col: Color, bottom: float, spans := [], dry := false, lh := -1.0, scan_states := false, row_hints: Array = [], state_target := "") -> float:
	if lh < 0.0:
		var mult := 1.56 if XUiSkin.polish_on() and XUiSkin.font_mult() <= 1.05 else 1.5
		lh = roundf(fs * mult)
	if XStatText.on():   # T888：整段先改名、找出属性词再折行，词折到两行也认得
		text = XStatText.show(text)
		spans = XStatText.refine(spans)
	var ranges := XSkinText.wrap_ranges(text, f, fs, w)   # T338 D2：避头尾＋防孤字（返回字符区间，spans 分色照用）
	var off := (lh - roundf(fs * 1.5)) / 2.0
	var st_spans: Array = []
	if scan_states and not dry and XTianqiStateTip.on():
		st_spans = XTianqiStateTip.find_spans(text, state_hints if row_hints.is_empty() else row_hints)
	var eff_spans := spans
	if eff_spans.is_empty() and not st_spans.is_empty():
		eff_spans = _build_state_color_spans(text, col, st_spans)
	var hit_bucket: Array = _state_hits if _is_main_canvas(t) else _sheet_state_hits
	for li in ranges.size():
		if y + lh > bottom:
			break
		var a := _vis(y, lh)
		if not dry and a > 0.0:
			var line_text_range := ranges[li]
			var base_y := y + off + fs * 1.1
			if not st_spans.is_empty():
				_draw_state_decor(t, f, text, line_text_range.x, line_text_range.y, x0, y, base_y, lh, fs, a, st_spans, hit_bucket, state_target)
			if eff_spans.is_empty():
				if not XStatText.paint(t, f, Vector2(x0, base_y), text, line_text_range.x, line_text_range.y, fs, _fa(XUiSkin.paint_color(col), a), XUiSkin.outline_size(), XUiSkin.outline_color(a)):
					XUiSkin.ds(t, f, Vector2(x0, base_y), text.substr(line_text_range.x, line_text_range.y - line_text_range.x), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(col, a))
			else:
				_span_line(t, f, eff_spans, line_text_range.x, line_text_range.y, Vector2(x0, base_y), fs, a)
		y += lh
	return y


## 按状态词位置切分整行着色 spans（状态名用状态色，其余正文在折行前先按 XStatText 上色，避免「最大生命／29%」拆行后掉色）
static func _build_state_color_spans(text: String, base_col: Color, st_spans: Array) -> Array:
	var out := []
	var pos := 0
	var stat_on := XStatText.on()
	for sp in st_spans:
		var s := int(sp.start)
		var e := int(sp.end)
		if s > pos:
			var seg := text.substr(pos, s - pos)
			if stat_on:
				out.append_array(XStatText.spans(seg, base_col))
			else:
				out.append([seg, base_col])
		out.append([text.substr(s, e - s), sp.color])
		pos = e
	if pos < text.length():
		var tail := text.substr(pos)
		if stat_on:
			out.append_array(XStatText.spans(tail, base_col))
		else:
			out.append([tail, base_col])
	return out


## 画可点击状态名下的细虚线、聚焦/打开高亮底框，并记录 ≥44px 高的触屏热区
func _draw_state_decor(t: Control, f: Font, text: String, from: int, to: int, x0: float, row_y: float, base_y: float, lh: float, fs: int, alpha: float, st_spans: Array, bucket: Array, state_target := "") -> void:
	for sp in st_spans:
		var s := maxi(from, int(sp.start))
		var e := mini(to, int(sp.end))
		if e <= s:
			continue
		var pre_w := f.get_string_size(text.substr(from, s - from), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if s > from else 0.0
		var seg_w := f.get_string_size(text.substr(s, e - s), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var sx := x0 + pre_w
		var rect := Rect2(sx, row_y, seg_w, lh)
		var hit_h := maxf(lh + 8.0, STATE_HIT_MIN_H)
		var hit_rect := Rect2(sx - 6.0, row_y + (lh - hit_h) / 2.0, seg_w + 12.0, hit_h)
		var hit_idx := bucket.size()
		bucket.append({"rect": rect, "hit_rect": hit_rect, "state_id": int(sp.state_id), "name": str(sp.name), "turns_override": str(sp.get("turns_override", "")), "target": state_target})
		var col: Color = sp.color
		var is_open := _open_state_id == int(sp.state_id) and _open_state_target == state_target
		var is_foc := ((_is_main_canvas(t) and not expanded) or (t == _sheet and expanded)) and _state_focus == hit_idx
		if is_open or is_foc:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col.r, col.g, col.b, (0.22 if is_open else 0.16) * alpha)
			sb.border_color = Color(col.r, col.g, col.b, (0.78 if is_foc else 0.55) * alpha)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(4)
			sb.draw(t.get_canvas_item(), Rect2(sx - 3.0, row_y + 1.0, seg_w + 6.0, lh - 2.0))
		# 细虚线（打开或聚焦时实线，常态细虚线：看得出可点又不吵）
		var uy := base_y + 3.0
		var line_col := _fa(Color(col.r, col.g, col.b, 0.82 if (is_open or is_foc) else 0.68), alpha)
		if is_open or is_foc:
			t.draw_line(Vector2(sx, uy), Vector2(sx + seg_w, uy), line_col, 1.3, true)
		else:
			var dx := sx
			while dx < sx + seg_w - 0.5:
				var dx2 := minf(dx + 3.0, sx + seg_w)
				t.draw_line(Vector2(dx, uy), Vector2(dx2, uy), line_col, 1.2, true)
				dx += 5.5


## T893：技能名下一行合成标签「[角标] 档次 · [用途] · 范围 · [伤害 · 元素]」；点击可展开／收起短解释
## P3-5：手机横屏最长标签行不缩字（保持 15px 清晰可读），单行放不下时按「 · 」自然折成两行
func _draw_category_tag(t: Control, f: Font, x0: float, y: float, w: float, bottom: float, dry: bool) -> float:
	var key := str(category_tag.get("key", ""))
	var cname := str(category_tag.get("name", ""))
	if key == "" or cname == "":
		return y
	var col: Color = category_tag.get("color", XUiSkin.TEXT_2)
	var parts: Array = category_tag.get("parts", [cname])
	var fs := mini(XUiSkin.FS_AUX, 15)
	var pad_x := 8.0
	var badge_r := 6.5
	var badge_w := badge_r * 2.0 + 6.0
	var hint_w := 18.0
	var line1_budget := maxf(40.0, w - pad_x * 2.0 - badge_w - hint_w)
	var line1_parts: Array[String] = [str(parts[0])]
	var line2_parts: Array[String] = []
	for pi in range(1, parts.size()):
		var seg := str(parts[pi])
		var cand := " · ".join(PackedStringArray(line1_parts + [seg]))
		if line2_parts.is_empty() and f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= line1_budget:
			line1_parts.append(seg)
		else:
			line2_parts.append(seg)
	var line1_txt := " · ".join(PackedStringArray(line1_parts))
	var line2_txt := " · ".join(PackedStringArray(line2_parts))
	var row_h := maxf(22.0, float(fs) + 6.0)
	var pill_h := maxf(26.0, float(fs) + 10.0) if line2_parts.is_empty() else (row_h * 2.0 + 8.0)
	y += 4.0
	if y + pill_h > bottom:
		return y
	var w1 := f.get_string_size(line1_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w2 := f.get_string_size(line2_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if not line2_parts.is_empty() else 0.0
	var pill_w := minf(w, pad_x * 2.0 + badge_w + maxf(w1 + hint_w, w2 + 4.0))
	var pill_rect := Rect2(x0, y, pill_w, pill_h)
	var hit_rect := Rect2(x0, y - 3.0, w, pill_h + 6.0)
	if not dry:
		if _is_main_canvas(t):
			_cat_tag_rect = hit_rect
		else:
			_sheet_cat_tag_rect = hit_rect
		var va := _vis(y, pill_h)
		if va > 0.0:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col.r, col.g, col.b, (0.16 if _cat_tip_open else 0.08) * va)
			sb.border_color = Color(col.r, col.g, col.b, (0.65 if _cat_tip_open else 0.32) * va)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(6)
			sb.draw(t.get_canvas_item(), pill_rect)
			var cy1 := y + (pill_h / 2.0 if line2_parts.is_empty() else (4.0 + row_h / 2.0))
			var bx := x0 + pad_x + badge_r
			XTianqiSkillCategory.draw_badge(t, key, Vector2(bx, cy1), badge_r, va, col)
			var tx := x0 + pad_x + badge_w
			var ty1 := cy1 + fs * 0.36
			var role_name := str(category_tag.get("role_name", ""))
			var role_key := str(category_tag.get("role", ""))
			var show_role_col := role_name != "" and role_key != "" and role_key != "damage"
			var rcol: Color = category_tag.get("role_color", XUiSkin.TEXT_2)
			var dot_w := f.get_string_size(" · ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			# 第 1 行分段上色：第 0 项用档次色，非伤害用途项用用途原色，其余用次要色
			var cx := tx
			for pi in line1_parts.size():
				if pi > 0:
					XUiSkin.ds(t, f, Vector2(cx, ty1), " · ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(XUiSkin.TEXT_2, va))
					cx += dot_w
				var seg := line1_parts[pi]
				var scol := col if pi == 0 else (rcol if (pi == 1 and show_role_col and seg == role_name) else XUiSkin.TEXT_2)
				XUiSkin.ds(t, f, Vector2(cx, ty1), seg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(scol, va))
				cx += f.get_string_size(seg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			# 第 2 行（超长标签如手机横屏超震声波，保持 15px 清晰不缩字）
			if not line2_parts.is_empty():
				var cy2 := y + 4.0 + row_h + row_h / 2.0
				var ty2 := cy2 + fs * 0.36
				var max_w2 := maxf(24.0, pill_w - pad_x * 2.0 - badge_w)
				var fit2 := XSkinList.fit_text(f, line2_txt, max_w2, fs, fs)
				XUiSkin.ds(t, f, Vector2(tx, ty2), str(fit2[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(XUiSkin.TEXT_2, va))
			var hx := pill_rect.end.x - pad_x - 5.0
			var hfs := maxi(11, fs - 2)
			if _cat_tip_open:
				var tri := PackedVector2Array([Vector2(hx, cy1 - 2.5), Vector2(hx + 3.8, cy1 + 2.3), Vector2(hx - 3.8, cy1 + 2.3)])
				t.draw_colored_polygon(tri, _fa(Color(col, 0.85), va))
			else:
				XUiSkin.ds(t, f, Vector2(hx - 4.0, cy1 + hfs * 0.35), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, _fa(Color(col, 0.78), va))
	y += pill_h + 2.0
	if _cat_tip_open:
		var tip_txt := str(category_tag.get("tip", ""))
		if tip_txt != "":
			y += 4.0
			var tfs := mini(XUiSkin.FS_AUX, 15)
			var tlh := roundf(tfs * 1.45)
			var tlines: Array[String] = []
			for para in tip_txt.split("\n", false):
				for rg in XSkinText.wrap_ranges(para, f, tfs, w - 22.0):
					tlines.append(para.substr(rg.x, rg.y - rg.x))
			var th := float(maxi(1, tlines.size())) * tlh + 10.0
			if y + th <= bottom:
				var va2 := _vis(y, th)
				if not dry and va2 > 0.0:
					var tsb := StyleBoxFlat.new()
					tsb.bg_color = Color(0.11, 0.10, 0.095, 0.92 * va2)
					tsb.border_color = Color(col.r, col.g, col.b, 0.50 * va2)
					tsb.set_border_width_all(1)
					tsb.set_corner_radius_all(6)
					tsb.draw(t.get_canvas_item(), Rect2(x0, y, w, th))
					t.draw_rect(Rect2(x0 + 1.0, y + 4.0, 2.5, maxf(4.0, th - 8.0)), Color(col.r, col.g, col.b, 0.85 * va2))
					for li in tlines.size():
						XUiSkin.ds(t, f, Vector2(x0 + 11.0, y + 5.0 + float(li) * tlh + tfs * 0.94), tlines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, _fa(XUiSkin.TEXT, va2))
				y += th + 2.0
	return y


## 画一行里 [from, to) 这段字，按 spans 换色（spans 已在折行前完成整段属性与状态上色，此处按片直画、不再逐片二次上色）
func _span_line(t: Control, f: Font, spans: Array, from: int, to: int, at: Vector2, fs: int, alpha := 1.0) -> void:
	var off := 0
	var x := at.x
	var prev_plain := XStatText.plain
	XStatText.plain = true
	for sp in spans:
		var s := str(sp[0])
		var a := maxi(from, off)
		var b := mini(to, off + s.length())
		if b > a:
			var piece := s.substr(a - off, b - a)
			XUiSkin.ds(t, f, Vector2(x, at.y), piece, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(sp[1], alpha))
			x += f.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		off += s.length()
	XStatText.plain = prev_plain
