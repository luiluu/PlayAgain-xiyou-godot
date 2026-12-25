class_name XTianqiSoulWisp
extends CanvasLayer
## 【cc·天启篇·T921·未经审查】掉「灭龙之荒魂」：一团黑紫雾火从画面正中挤出来，绕一圈落进右下角，然后接稀有掉落特效。
## 只是画面：东西在播之前已进背包；不拦按键、不暂停。界面动效不是「全部」、稀有掉落特效关掉、挂机中、没有画面（测试）时不播。

const LIFE := 1.3
var t := 0.0
var done := Callable()
var view: Control


static func can_play() -> bool:
	return DisplayServer.get_name() != "headless" and XUiSkin.motion() == XUiSkin.Motion.FULL and Engine.get_main_loop() is SceneTree \
		and XDropFx.enabled_for(XState.current) and not XHangUp.is_active(XState.current)


static func play(after: Callable) -> void:
	var w := XTianqiSoulWisp.new()
	w.done = after
	(Engine.get_main_loop() as SceneTree).root.add_child(w)


func _ready() -> void:
	layer = XDropFx.LAYER - 1
	view = Control.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.draw.connect(_paint)
	add_child(view)


func _process(delta: float) -> void:
	t += delta
	view.queue_redraw()
	if t >= LIFE:
		set_process(false)
		if done.is_valid():
			done.call()
		queue_free()


## 前三成从尸身里挤出来，中间绕一圈，最后落向背包
func _at(k: float) -> Vector2:
	var c := view.size * Vector2(0.5, 0.52)
	if k < 0.3:
		return c + Vector2(0, -90.0 * k / 0.3)
	if k < 0.75:
		var a := -PI / 2.0 + TAU * (k - 0.3) / 0.45
		return c + Vector2.from_angle(a) * Vector2(190.0, 90.0)
	var f := (k - 0.75) / 0.25
	return (c + Vector2(0, -90.0)).lerp(view.size * Vector2(0.95, 0.94), f * f)


func _paint() -> void:
	var k := clampf(t / LIFE, 0.0, 1.0)
	paint_soul(view, func(back: float): return _at(maxf(k - back, 0.0)), t, 1.0)


## 雾火本体：头大尾小的一串（at(0) 是头，越大越靠尾）。进阶演出也用
static func paint_soul(ci: CanvasItem, at: Callable, time: float, alpha: float) -> void:
	for i in range(17, -1, -1):
		var f := i / 18.0
		var p: Vector2 = at.call(f * 0.13) + Vector2(sin(time * 17.0 + i * 1.3), cos(time * 13.0 + i * 1.7)) * 7.0 * (0.4 + f)
		var r := lerpf(44.0, 8.0, f)
		ci.draw_circle(p, r * 1.35, Color(0.42, 0.1, 0.62, 0.16 * (1.0 - f) * alpha))
		ci.draw_circle(p, r, Color(0.1, 0.03, 0.15, 0.5 * (1.0 - f) * alpha))
	var head: Vector2 = at.call(0.0)
	ci.draw_circle(head, 15.0 + 3.0 * sin(time * 21.0), Color(0.72, 0.32, 0.95, 0.75 * alpha))
	ci.draw_circle(head, 7.0, Color(0.95, 0.8, 1.0, 0.9 * alpha))
