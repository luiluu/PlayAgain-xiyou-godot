class_name XSkinNoticeLane
extends CanvasLayer
## 【cc·天启篇·未经审查】新界面「提示道」（T254 卡 C，R1；设计稿：私密设计仓 重制设定/界面风格提案_v0.7/T254_剩余页细节设计.md 第二节 R1）。
## 成就、自动存档、战力、至臻、技能升级、XToast 的短提示在新皮肤下都不再各画各的，统一进这一条道：
## - 屏幕上沿正中（y 14～58，和页名同一行高度），一次只出一条，其余排队；每条 2 秒，积压超过 2 条时每条缩到 0.7 秒。
## - 同类同名的合并成一条「×N」（战力、技能升级换成最新的那次，不加 ×N）；正在显示的那条也能并进来。
## - 样式：深色胶囊（PANEL_LOW 92%＋1px 线）＋图标＋名字（旧金）＋小字（次要灰）。XToast 的长句最多折两行，超出用省略号。
## - 菜单页开着时照样在上沿，不碰 y 72 的面板顶；地图上 4 秒难度横幅、战斗里首领信息区（血弧＋状态胶囊＋弱抗行）亮着时让到它们下面；菜单页同一行页签右边有空档时挪进空档。
## - 跟真实时间走（不吃战斗变速），菜单暂停时也走；动效「关」时不淡入淡出。
## 地图宝箱拾取浮字（XTreasurePopup）不进这里，留在原地（R4）；4 秒难度横幅也不进（R2）。
## 回退开关（O-622）：NOTICE_V2 = false 时这条道不用，各提示照 4B 的画法各画各的；同一个开关也管卡 C 的 R2、R4、R14 新画法。

static var NOTICE_V2 := true

const LAYER := 100
const Y := 14.0
const H := 44.0
const HOLD := 2.0
const HOLD_FAST := 0.7
const BACKLOG := 2          # 排队超过这么多条就提速
const FADE := 0.12
const MERGE_LEFT := 1.0   # 正在显示的那条并进新内容后至少还剩这么久
const MIN_W := 200.0
const PAD_X := 18.0
const ICON := 24.0
const GAP := 10.0
const MAX_LINES := 2
const LINE_H := 22.0
## 让位：这个组里亮着的东西（4 秒难度横幅）和首领血弧，提示道放到它们下面
const AVOID_GROUP := "skin_notice_avoid"

## T340 D4（界面细节规范 6）：按字数定时、分级积压、菜单态悬停暂停／轻点跳过。回退：XUiSkin.DETAIL_V1 = false 回上面的 HOLD／HOLD_FAST 老算法
const D4_BASE := 1.6
const D4_PER_CHAR := 0.085
const D4_MIN := 1.8
const D4_MAX := 5.5
const D4_WARN_MUL := 1.2
const D4_WARN_MAX := 6.0
const D4_FLOOR := 1.2          # 积压加速后的可读底线
const D4_MERGE_LEFT := 1.2
const D4_BACKLOG_MID := 0.65   # 排队 2～4 条
const D4_BACKLOG_HIGH := 0.50  # 排队 ≥5 条
const D4_HOVER_LEAVE := 0.8    # 鼠标移开后至少再留
const D4_FADE_OUT := 0.16
const D4_PUNCT := "，。！？；：、（）《》【】「」·…—.,!?;:()[]\"'"

## 排队的条（没显示的）；出现过的条（测试核对用）
static var queue: Array = []
static var history: Array = []
## 测试用：false 时不按真实时间走，测试自己调 step(dt)
static var auto_tick := true

var cur := {}
var t := 0.0
## T340 D4：鼠标停在胶囊上（只有菜单态胶囊才收鼠标）；轻点跳过时的淡出长度
var hover := false
var _skip_fade := 0.0
## T821 P2-1：秒杀警告（enrage_warning）遇战斗技能列表占满中区挪不开时暂隐并冻结倒计时，列表关闭后接着走剩余时间
var _menu_paused := false
var chip: Chip
var _last_usec := 0


## 新皮肤开着、开关没关
static func on() -> bool:
	return NOTICE_V2 and XUiSkin.on()


## 等效阅读字数：空白和标点不计；≥0x2E80 的字每个 1.0；其余可见字符（字母、数字、×、± 等）每 2 个计 1.0（向上取整）
static func effective_chars(text: String) -> float:
	var cjk := 0
	var other := 0
	for i in text.length():
		var u := text.unicode_at(i)
		var ch := text.substr(i, 1)
		if ch.strip_edges() == "" or u <= 0x20 or D4_PUNCT.contains(ch):
			continue
		if u >= 0x2E80:
			cjk += 1
		else:
			other += 1
	return float(cjk) + ceilf(other * 0.5)


## 警示：显式 "warn" 键优先；没传按 color 兜底（橙或红）
static func is_warn(it: Dictionary) -> bool:
	if it.has("warn"):
		return bool(it["warn"])
	var c = it.get("color", null)
	if c is Color:
		for w in [XUiSkin.DOWN, XUiSkin.POLISH_DOWN, XUiSkin.SEL_LINE, XUiSkin.SEL_FILL]:
			if (c as Color).is_equal_approx(w):
				return true
	return false


## 一条提示该停多久。backlog＝排在后面的条数：≤1 不变，2～4 ×0.65，≥5 ×0.50，加速后保底 1.2 秒
static func calc_duration(text: String, warn := false, backlog := 0) -> float:
	var d := clampf(D4_BASE + D4_PER_CHAR * effective_chars(text), D4_MIN, D4_MAX)
	if warn:
		d = minf(d * D4_WARN_MUL, D4_WARN_MAX)
	if backlog >= 5:
		d = maxf(d * D4_BACKLOG_HIGH, D4_FLOOR)
	elif backlog >= 2:
		d = maxf(d * D4_BACKLOG_MID, D4_FLOOR)
	return d


## 放一条进提示道。item：kind（ach／save／power／prestige／skill／toast）、title、sub、icon（图标号）、badge（成就徽章图名）
static func push(item: Dictionary) -> void:
	if XMainThread.defer(XSkinNoticeLane.push.bind(item)):
		return
	var it := item.duplicate()
	it["count"] = 1
	if not it.has("key"):
		it["key"] = str(it.get("kind", "")) + "|" + str(it.get("title", ""))
	var lane := lane_node()
	if lane == null:
		return
	if lane._merge_into(lane.cur, it, true):
		return
	for q in queue:
		if lane._merge_into(q, it, false):
			return
	if bool(it.get("urgent", false)):
		var at := queue.size()
		for i in range(queue.size()):
			if not bool(queue[i].get("urgent", false)):
				at = i
				break
		queue.insert(at, it)
	else:
		queue.append(it)
	history.append(it)
	if lane.cur.is_empty():
		lane.step(0.0)


## 同 key 的并进去：换内容的（replace）只换文字，其余 ×N
func _merge_into(dst: Dictionary, it: Dictionary, showing: bool) -> bool:
	if dst.is_empty() or str(dst.get("key", "")) != str(it.key):
		return false
	if showing and t >= _total(dst) - (D4_FADE_OUT if XUiSkin.detail_on() else FADE):
		return false   # 正在淡出的不再并，另起一条
	if bool(it.get("replace", false)):
		for k in ["title", "sub", "icon", "badge"]:
			if it.has(k):
				dst[k] = it[k]
		if it.has("merge_sub"):
			dst["sub"] = (it.merge_sub as Callable).call(dst, it)
	else:
		dst["count"] = int(dst.get("count", 1)) + 1
	if showing and chip != null:
		t = minf(t, maxf(_total(dst) - (D4_MERGE_LEFT if XUiSkin.detail_on() else MERGE_LEFT), 0.0))   # 正在显示的并进新数后至少再亮 MERGE_LEFT 秒（T266 核查 P3-3）
		_relayout()
	return true


## 清掉某一类（换局、读档时技能升级清掉）
static func clear_kind(kind: String) -> void:
	queue = queue.filter(func(q): return str(q.get("kind", "")) != kind)
	var l := existing()
	if l != null and str(l.cur.get("kind", "")) == kind:
		l.cur = {}
		l._menu_paused = false
		l.chip.visible = false


## 全清（测试）
static func reset() -> void:
	queue.clear()
	history.clear()
	var l := existing()
	if l != null:
		l.cur = {}
		l.t = 0.0
		l._menu_paused = false
		l.chip.visible = false


static func existing() -> XSkinNoticeLane:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("XSkinNoticeLane") as XSkinNoticeLane if tree and tree.root else null


static func lane_node() -> XSkinNoticeLane:
	var l := existing()
	if l == null:
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null or tree.root == null:
			return null
		l = XSkinNoticeLane.new()
		l.name = "XSkinNoticeLane"
		tree.root.add_child(l)
	return l


## 当前显示的那条（没有为空）
static func showing() -> Dictionary:
	var l := existing()
	return l.cur if l != null else {}


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	chip = Chip.new()
	chip.lane = self
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.mouse_entered.connect(func(): set_hover(true))
	chip.mouse_exited.connect(func(): set_hover(false))
	chip.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			skip())
	chip.visible = false
	add_child(chip)
	_last_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _last_usec) / 1000000.0
	_last_usec = now
	if auto_tick:
		step(minf(dt, 0.25))
	elif not cur.is_empty():
		_place()


## 这一条该停多久：积压超过 BACKLOG 条时提速；折了两行的多给 0.8 秒
func _total(it: Dictionary) -> float:
	if XUiSkin.detail_on():   # T340 D4：按字数
		# calc_duration＝完整可读停留；淡入淡出另加在外面（动效「关」时不加）
		return calc_duration(str(it.get("title", "")) + str(it.get("sub", "")), is_warn(it), queue.size()) + fade_extra()
	if queue.size() > BACKLOG:
		return HOLD_FAST
	return HOLD + (0.8 if int(it.get("_lines", 1)) > 1 else 0.0)


## 淡入＋淡出的时间（Motion.OFF 为 0）
static func fade_extra() -> float:
	return (FADE + D4_FADE_OUT) if XUiSkin.motion() != XUiSkin.Motion.OFF else 0.0


## 菜单态胶囊收鼠标（悬停暂停、轻点跳过）；战斗等其它场合照旧穿透
func _sync_mouse() -> void:
	var want := XUiSkin.detail_on() and not cur.is_empty() and _menu_open(get_tree()) if get_tree() != null else false
	chip.mouse_filter = Control.MOUSE_FILTER_STOP if want else Control.MOUSE_FILTER_IGNORE
	if not want:
		hover = false


## 鼠标进出胶囊（菜单态）：移开后至少再留 0.8 秒
func set_hover(on_: bool) -> void:
	if on_ == hover:
		return
	hover = on_
	if not on_ and not cur.is_empty():
		t = minf(t, maxf(_total(cur) - D4_HOVER_LEAVE, 0.0))


## 轻点胶囊：立即用 0.12 秒淡出
func skip() -> void:
	if cur.is_empty() or not XUiSkin.detail_on():
		return
	hover = false
	_skip_fade = FADE
	t = maxf(t, _total(cur) - FADE)


## 走 dt 秒
func step(dt: float) -> void:
	if cur.is_empty():
		if queue.is_empty():
			_menu_paused = false
			chip.visible = false
			return
		cur = queue.pop_front()
		t = 0.0
		hover = false
		_skip_fade = 0.0
		_menu_paused = false
		_relayout()
		chip.visible = not _menu_paused
	else:
		_place()
		if not (hover and XUiSkin.detail_on()) and not _menu_paused:   # T340 D4 悬停暂停；T821 P2-1 遇技能列表暂隐冻结倒计时
			t += dt
	var total := _total(cur)
	if t >= total:
		cur = {}
		t = 0.0
		_menu_paused = false
		step(0.0)
		return
	var fade := FADE if XUiSkin.motion() != XUiSkin.Motion.OFF else 0.0
	var fade_out := fade
	if fade > 0.0 and XUiSkin.detail_on():
		fade_out = _skip_fade if _skip_fade > 0.0 else D4_FADE_OUT
	chip.modulate.a = clampf(minf(t / fade, (total - t) / fade_out), 0.0, 1.0) if fade > 0.0 else 1.0
	_sync_mouse()
	_place()


func _view() -> Vector2:
	return get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280, 720)


func _relayout() -> void:
	chip.layout_for(cur, _view())
	cur["_lines"] = chip.lines.size()
	_place()
	chip.queue_redraw()


## 上沿正中；和让位组、首领血弧相交就挪到它们下面
func _place() -> void:
	var vs := _view()
	var x := roundf((vs.x - chip.size.x) / 2.0)
	var y := Y
	var span := Vector2(x, x + chip.size.x)
	var tree := get_tree()
	if tree != null:
		x = _menu_gap_x(tree, x)
		span = Vector2(x, x + chip.size.x)
		var avoid: Array = tree.get_nodes_in_group(AVOID_GROUP)
		var plate := _map_plate(tree) if not _menu_open(tree) else null
		if plate != null:
			avoid.append(plate)
		for n in avoid:
			if n is Control and (n as Control).is_visible_in_tree() and (n as Control).modulate.a > 0.01:
				var r := (n as Control).get_global_rect()
				if r.position.x < span.y and r.end.x > span.x and r.position.y < y + chip.size.y:
					y = maxf(y, r.end.y + 8.0)
		var boss := _boss_info_bottom(tree, span)
		if boss > 0.0:
			y = maxf(y, boss)
		var placed := _avoid_battle_menu(tree, vs, x, y)
		x = placed.pos.x
		y = placed.pos.y
		var pause_now := bool(placed.paused) and str(cur.get("kind", "")) == "enrage_warning"
		_menu_paused = pause_now
		if not cur.is_empty():
			chip.visible = not _menu_paused
	else:
		_menu_paused = false
	chip.position = Vector2(x, y)


## 战斗里出手菜单（指令环 cmd_win、技能／物品列表 list_win）开着且与提示道相交时：
## 先试横向左／右挪开（不越安全边距、不压其他菜单与右上队伍栏），再试上移（不压首领信息区）；
## 若仍挪不开且当前为秒杀警告（enrage_warning），返回 paused=true 暂隐并冻结倒计时，等菜单关闭再续播（T821 P2-1）。
func _avoid_battle_menu(tree: SceneTree, vs: Vector2, x: float, y: float) -> Dictionary:
	var b := _battle_scene(tree)
	if b == null or not b.is_visible_in_tree():
		return {"pos": Vector2(x, y), "paused": false}
	var menus: Array = []
	for w in [b.cmd_win, b.list_win]:
		if not (w is Control) or not is_instance_valid(w):
			continue
		var ctrl := w as Control
		var is_active: bool = (w is XBattleList) and bool((w as XBattleList).active)
		if not ctrl.is_visible_in_tree():
			continue
		if not is_active and ctrl.modulate.a <= 0.05:
			continue
		# 用未受进场缩放动效影响的布局矩形，避免技能列表 pop-in 首帧被算小或漏判
		var parent_ctrl := ctrl.get_parent() as Control
		var origin_p := parent_ctrl.get_global_transform().origin if parent_ctrl != null else Vector2.ZERO
		var mr := Rect2(origin_p + ctrl.position, ctrl.size)
		if mr.has_area():
			menus.append(mr)
	if menus.is_empty():
		return {"pos": Vector2(x, y), "paused": false}
	var margin := XSkinLayout.margin_for(vs.x)
	var cw := chip.size.x
	var ch := chip.size.y
	var r := Rect2(x, y, cw, ch)
	if not menus.any(func(m: Rect2): return r.intersects(m)):
		return {"pos": Vector2(x, y), "paused": false}
	var party: Rect2 = b.party_rect() if b.has_method("party_rect") else Rect2()
	var boss_r: Rect2 = b.boss_info_rect()
	var fits := func(cand: Rect2, check_boss := false) -> bool:
		if cand.position.x < margin or cand.end.x > vs.x - margin or cand.position.y < Y or cand.end.y > vs.y - margin:
			return false
		for m: Rect2 in menus:
			if cand.intersects(m):
				return false
		if party.has_area() and cand.intersects(party):
			return false
		if check_boss and boss_r.has_area() and cand.intersects(boss_r):
			return false
		return true
	# 1. 横向避让：对相交的菜单尝试贴左或贴右让出 12px，优先离原位更近的合法位
	var cands: Array[Vector2] = []
	for mr: Rect2 in menus:
		if r.intersects(mr):
			cands.append(Vector2(roundf(mr.position.x - cw - 12.0), y))
			cands.append(Vector2(roundf(mr.end.x + 12.0), y))
	cands.sort_custom(func(a: Vector2, c: Vector2): return absf(a.x - x) < absf(c.x - x))
	for p in cands:
		if fits.call(Rect2(p.x, p.y, cw, ch), false):
			return {"pos": p, "paused": false}
	# 2. 上移避让：贴相交菜单上方 12px（不压首领信息区）
	var top_min_y := INF
	for mr: Rect2 in menus:
		if r.intersects(mr):
			top_min_y = minf(top_min_y, mr.position.y)
	if is_finite(top_min_y):
		var up_y := roundf(top_min_y - ch - 12.0)
		var up_cands: Array[Vector2] = [Vector2(x, up_y)]
		for mr: Rect2 in menus:
			up_cands.append(Vector2(roundf(mr.position.x - cw - 12.0), up_y))
			up_cands.append(Vector2(roundf(mr.end.x + 12.0), up_y))
		for p in up_cands:
			if fits.call(Rect2(p.x, p.y, cw, ch), true):
				return {"pos": p, "paused": false}
	# 3. 挪不开：仅 enrage_warning 暂隐并冻结倒计时，等待菜单关闭；其余提示行为不变
	return {"pos": Vector2(x, y), "paused": true}


## 全屏菜单页开着（地图名横幅被盖住，不用让）
static func _menu_open(tree: SceneTree) -> bool:
	for n in tree.get_nodes_in_group(XUiSkin.FULLSCREEN_GROUP):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return true
	return false


## 菜单页（模板页）开着、居中会盖住页签时：同一行里页签右缘到右上货币左缘的空档放得下就挪进空档（居中于空档），
## 放不下照旧居中（只盖不可点的页签指示 2 秒）。不往下挪，不碰 y 72 的面板顶（T266 核查 P3-1）。
const MENU_GAP_PAD := 12.0


func _menu_gap_x(tree: SceneTree, x: float) -> float:
	for n in tree.get_nodes_in_group(XUiSkin.FULLSCREEN_GROUP):
		var pg := n as XSkinTemplatePage
		if pg == null or not pg.is_visible_in_tree() or pg.tabs == null or not pg.tabs.is_visible_in_tree():
			continue
		var tr := pg.tabs.get_global_rect()
		if tr.end.x <= x:
			return x   # 居中本来就不碰页签
		var left := tr.end.x + MENU_GAP_PAD
		var right := pg.get_global_rect().position.x + currency_left(pg) - MENU_GAP_PAD
		if right - left >= chip.size.x:
			return roundf(left + (right - left - chip.size.x) / 2.0)
		return x
	return x


## 模板页右上货币最左的 x（页内坐标；同 XSkinTemplatePage._draw_top 的排法）
static func currency_left(pg: XSkinTemplatePage) -> float:
	var view := pg.layout.view_size() if pg.layout != null else pg.size
	var x := view.x - XSkinLayout.margin_for(view.x)
	var body := XUiSkin.font("body")
	var num := XUiSkin.font("num")
	for pair in pg.currency_pairs():
		x -= num.get_string_size(str(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		x -= body.get_string_size(str(pair[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 6.0
		x -= 18.0
	return x + 18.0


## 地图名横幅（XMapScene 的 MapNamePlate，进图时滑下来停几秒）：按场景缓存，不每帧整树找
var _plate_scene: Node
var _plate: WeakRef
var _plate_miss := 0


func _map_plate(tree: SceneTree) -> Control:
	var cs := tree.current_scene
	_plate_miss += 1
	if cs != _plate_scene or ((_plate == null or _plate.get_ref() == null) and _plate_miss >= 30):
		_plate_scene = cs
		_plate_miss = 0
		var found := cs.find_child("MapNamePlate", true, false) if cs != null else null
		_plate = weakref(found) if found != null else null
	if _plate == null:
		return null
	return _plate.get_ref() as Control


## 战斗场景：实机 XBattleScene 挂在 XMapScene.ui（CanvasLayer）下，是 current_scene 的孙子（map_scene.gd 开战处 ui.add_child），
## 只看直接子节点永远找不到（T266 核查 P1-1）。往下找 BATTLE_DEPTH 层，找到就记弱引用；没找到时隔 BATTLE_RETRY 次再找，不每帧整树找。
const BATTLE_DEPTH := 4
const BATTLE_RETRY := 10
var _battle: WeakRef
var _battle_miss := BATTLE_RETRY


func _battle_scene(tree: SceneTree) -> XBattleScene:
	var b: XBattleScene = _battle.get_ref() as XBattleScene if _battle != null else null
	if b != null and b.is_inside_tree():
		return b
	_battle = null
	_battle_miss += 1
	if _battle_miss < BATTLE_RETRY:
		return null
	_battle_miss = 0
	b = find_battle(tree.current_scene, BATTLE_DEPTH)
	if b != null:
		_battle = weakref(b)
	return b


static func find_battle(n: Node, depth: int) -> XBattleScene:
	if n == null:
		return null
	if n is XBattleScene:
		return n
	if depth <= 0:
		return null
	for c in n.get_children():
		var f := find_battle(c, depth - 1)
		if f != null:
			return f
	return null


## 首领信息区（血弧、名字、血量、状态胶囊、天启篇弱抗行；XBattleScene.boss_info_rect）亮着且和提示道左右相交时，它的下沿＋8。
## 血弧亮着但信息区量不到（旧皮肤状态面板）时保底让到弧下＋48（同 XDifficultyNoticeCanvas）。没有首领信息返回 0。
func _boss_info_bottom(tree: SceneTree, span: Vector2) -> float:
	var b := _battle_scene(tree)
	if b == null or not b.is_visible_in_tree():
		return 0.0
	var r: Rect2 = b.boss_info_rect()
	if r.has_area():
		return r.end.y + 8.0 if r.position.x < span.y and r.end.x > span.x else 0.0
	var arc := b.boss_hp as XSkinBossArc
	if arc != null and arc.is_visible_in_tree() and arc.battler != null and arc.layout_alpha > 0:
		return b._origin.y + XSkinBossArc.arc_bottom() + 48.0
	return 0.0


## 省略号截断（不缩字）
static func ellipsize(s: String, f: Font, fs: int, max_w: float) -> String:
	if max_w <= 0.0:
		return ""
	if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= max_w:
		return s
	var lo := 0
	var hi := s.length()
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if f.get_string_size(s.substr(0, mid) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= max_w:
			lo = mid
		else:
			hi = mid - 1
	return s.substr(0, lo) + "…"


## 按宽度折行（中文逐字、英文按词），最多 max_lines 行，多出的末行加省略号
static func wrap(s: String, f: Font, fs: int, max_w: float, max_lines: int) -> Array:
	var out: Array = []
	for para in XStatText.show(s).split("\n"):
		var p := para.strip_edges()
		if p == "":
			continue
		if XUiSkin.detail_on():   # T338 D2：避头尾＋防孤字
			for r in XSkinText.wrap_ranges(p, f, fs, max_w):
				out.append(p.substr(r.x, r.y - r.x).strip_edges())
			continue
		var tp := TextParagraph.new()
		tp.add_string(p, f, fs)
		tp.width = max_w
		tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND | TextServer.BREAK_ADAPTIVE
		for i in tp.get_line_count():
			var r := tp.get_line_range(i)
			out.append(p.substr(r.x, r.y - r.x).strip_edges())
	if out.size() > max_lines:
		var rest := ""
		for seg in out.slice(max_lines - 1):   # 接回去：两边都是中文就直接接，有一边是西文才补空格（T266 核查 P3-3）
			rest = seg if rest == "" else rest + (" " if _latin_edge(rest, seg) else "") + seg
		out = out.slice(0, max_lines - 1)
		out.append(ellipsize(rest, f, fs, max_w) if f.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w else rest)
	return out


static func _latin_edge(a: String, b: String) -> bool:
	return a.unicode_at(a.length() - 1) < 0x2E80 and b.unicode_at(0) < 0x2E80


## 一条提示的胶囊
class Chip extends Control:
	var lane: XSkinNoticeLane
	var item := {}
	## 排好的文字：[[字, x, 基线 y, 字号, 颜色, 字体]]
	var lines: Array = []
	var runs: Array = []
	var icon_tex: Texture2D
	var badge_tex: Texture2D

	func title_fs() -> int:
		return mini(XUiSkin.fs(18), 23)

	func sub_fs() -> int:
		return mini(XUiSkin.FS_AUX, 19)

	func layout_for(it: Dictionary, vs: Vector2) -> void:
		item = it
		runs.clear()
		lines.clear()
		var bf := XUiSkin.font("body")
		var nf := XUiSkin.font("num")
		var tfs := title_fs()
		var sfs := sub_fs()
		var max_w := minf(float(XUiSkin.CENTER_MAX), vs.x - XSkinLayout.margin_for(vs.x) * 2.0)
		icon_tex = null
		badge_tex = null
		var ic := int(it.get("icon", 0))
		if ic > 0:
			icon_tex = XUI.icon_texture(ic)
		var bd := str(it.get("badge", ""))
		if bd != "":
			var p := XDB.img_path("codex_achievements", bd)
			if p != "":
				badge_tex = load(p)
		var has_pic := icon_tex != null or badge_tex != null
		var x0 := PAD_X + (ICON + GAP if has_pic else 0.0)
		var inner := max_w - x0 - PAD_X
		var title := str(it.get("title", ""))
		var sub := str(it.get("sub", ""))
		var n := int(it.get("count", 1))
		var cnt := ("×%d" % n) if n > 1 else ""
		var cw := nf.get_string_size(cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x + 6.0 if cnt != "" else 0.0
		var tcol: Color = it.get("color", XUiSkin.GOLD)
		var h := H
		var kind_s := str(it.get("kind", ""))
		if kind_s == "toast" or kind_s == "enrage_warning":
			# 提示句／首领秒杀警示：可能长、可能多行，按宽度折行，最多两行
			var wl := XSkinNoticeLane.wrap(title, bf, tfs, inner - cw, MAX_LINES)
			lines = wl
			var w := 0.0
			for l in wl:
				w = maxf(w, bf.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x)
			h = maxf(H, LINE_H * wl.size() + 22.0)
			var top := roundf((h - LINE_H * wl.size()) / 2.0)
			for i in wl.size():
				runs.append([wl[i], x0, top + LINE_H * i + LINE_H / 2.0 + tfs * 0.36, tfs, tcol, bf])
			if cnt != "":
				runs.append([cnt, x0 + w + 6.0, top + LINE_H / 2.0 + tfs * 0.36, tfs, XUiSkin.GOLD_LIGHT, nf])
			size = Vector2(maxf(MIN_W, ceilf(x0 + w + cw + PAD_X)), h)
			return
		lines = [title]
		var base := roundf(h / 2.0 + tfs * 0.36)
		var sbase := roundf(h / 2.0 + sfs * 0.36)
		var tw := bf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
		if tw + cw > inner:
			title = XSkinNoticeLane.ellipsize(title, bf, tfs, inner - cw)
			tw = bf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
		var x := x0
		if title != "":
			runs.append([title, x, base, tfs, tcol, bf])
			x += tw
		if cnt != "":
			runs.append([cnt, x + 6.0, base, tfs, XUiSkin.GOLD_LIGHT, nf])
			x += cw
		if sub != "":
			var room := max_w - PAD_X - x - 12.0
			if room >= 48.0:
				var s := XSkinNoticeLane.ellipsize(sub, bf, sfs, room)
				runs.append([s, x + 12.0, sbase, sfs, it.get("sub_color", XUiSkin.TEXT_2), bf])
				x += 12.0 + bf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		var min_w := MIN_W if title != "" or sub != "" else H + 16.0
		size = Vector2(maxf(min_w, ceilf(x + PAD_X)), h)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var warn := XSkinNoticeLane.is_warn(item)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(XUiSkin.PANEL_LOW, 0.92)
		if XUiSkin.detail_on():   # T340 D4：S3 浮层底（渐变取中）
			var g := XUiSkin.surface_grad(XUiSkin.Surface.S3)
			sb.bg_color = (g[0] as Color).lerp(g[1], 0.5)
		if warn:
			var wc := XUiSkin.down_c().lerp(XUiSkin.SEL_LINE, 0.45)
			sb.bg_color = sb.bg_color.lerp(XUiSkin.SEL_FILL, 0.24)
			sb.bg_color.a = 0.96
			sb.border_color = Color(wc, 0.95)
			sb.set_border_width_all(2)
			sb.shadow_color = Color(XUiSkin.SEL_FILL, 0.45)
			sb.shadow_size = 12
		else:
			sb.border_color = Color(XUiSkin.LINE, 0.45)
			sb.set_border_width_all(1)
			sb.shadow_color = Color(0, 0, 0, 0.4)
			sb.shadow_size = 8
		sb.set_corner_radius_all(int(minf(size.y / 2.0, 22.0)))
		sb.shadow_offset = Vector2(0, 3)
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		if warn:
			var bar_h := size.y * 0.52
			draw_rect(Rect2(8.0, (size.y - bar_h) / 2.0, 3.0, bar_h), XUiSkin.down_c().lerp(XUiSkin.SEL_LINE, 0.35))
		var iy := roundf((size.y - ICON) / 2.0)
		if XUiSkin.detail_on():   # T338 D2：统一图标出口（ICON_DY_K 联动）
			iy = XUiSkin.inline_icon_rect(PAD_X, size.y / 2.0, ICON, title_fs()).position.y
		if badge_tex != null:
			draw_texture_rect(badge_tex, Rect2(PAD_X - 2.0, iy - 4.0, ICON + 8.0, ICON + 8.0), false)
		elif icon_tex != null:
			draw_texture_rect(icon_tex, Rect2(PAD_X, iy, ICON, ICON), false)
		for run in runs:
			XUiSkin.ds(self, run[5], Vector2(run[1], run[2]), str(run[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(run[3]), run[4])
