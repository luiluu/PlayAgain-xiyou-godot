class_name XActorBook
extends Control
## 人物图鉴（Star_ActorsBook 的 Scene_ActorBook＋Codex_ActorBookSkillDetails；主菜单「人物图鉴」＝公共事件 3 SceneManager.push）。
## 版面与逐条绘制按冻结 v0.28 浏览器参照（tests/fixtures/actor_book_oracle.json，新局队伍 1/8/9/10）：
## - 目录窗 (0,0,320,720)：$dataActors 每个槽一行（0 号与空槽「？？？」），行高 36、可见 19 行，文字 (6, 宽 280)。
##   Codex 补丁打开即全解锁（ActorBookLite 收进全部有名角色），所以不需要存档字段。
## - 状态窗 (320,0,960,720)：内容宽 932，column2x = 932/2+7 = 473。SV 侧视图待机（行走动作，0-1-2-1 每 12 帧）以
##   窗口内 (93.2, 71.69) 为中心；名字、职业 1 级八项初值（标签 systemColor，值在「标签＋8 空格」后）、品质七档色、
##   人物属性（18 号，CodexElements.drawAttributes）、最大进阶次数（Star_ActorAdvanced 表里本角色、当前次数 0 的 AdvancedActNumMaX）；
##   y 144 起「主动／被动／其他」三列技能（drawItemName，宽 1280）；y 504 起武器／防具掌握（每项间隔 9 个空格宽）与 <ActorNote> 备注
##   （每 32 字一行，原版循环多画一行空串）。渡鸦 167、173 特殊：技能行高 32、20 号、列宽 298，掌握放到「其他」列、四项一行用「、」连。
## - 目录确定进技能详情（空槽蜂鸣）：抬头窗 (0,0,537,100)「名字 · 技能详情」居中 systemColor＋18 号操作提示；
##   列表窗 (0,100,537,620) 每行「【类型】」(战技等 textColor 3、被动 14、其他 6)＋drawItemName，特殊角色未学会的技能右端灰字「未解锁」；
##   说明卡 Sprite_ItemHelp 宽 1280−537−16 = 727，固定在 (545, 8)，去掉备注里的 <HelpWidth:N>；传的是技能浅拷贝，
##   所以不插「伤害属性」行（XHelpCard.skill_copy）。描述字号沿用说明卡的最小字号优化（O-007）。取消回目录。
## - 技能来源（CodexActorBookSkills）：角色与职业特性 43、职业学习表；排除 stypeId 3、系统技能（5968～5973、5980、6216、6235、
##   公共事件 1442 里 learnSkill 的）、<CodexRetired> 与难度／轮回类名字；详情页另补特殊角色 167～174 的专属技能段。
## 与原版不同（O-084）：原版进过技能详情再返回，说明卡的品质边框（4 层 Window_ItemHelp）留在状态页上；这里返回时整张卡隐藏。
## 切片外角色（108、143～145、157、169～171）没导出 SV 图，状态页不画立绘（补图要扩切片）；
## 167 号以后的立绘照 CodexSV 档缩放，168、173～177 换成逐帧图（sprite_spec）。
## T364 卡 P 新界面（天启篇，XSkinBookPage.wanted()）：同一套状态，左目录＋右大牌（XSkinBookPage）；旧窗口不画，按键先问新页；开关关着一行不变。

signal closed

const INDEX_RECT := Rect2(0, 0, 320, 720)
const STATUS_RECT := Rect2(320, 0, 960, 720)
const LEFT_W := 537.0                      # floor(1280 × 0.42)
const HEADER_RECT := Rect2(0, 0, 537, 100)  # 高 = 行高 × 2 + 内边距 × 2
const LIST_RECT := Rect2(0, 100, 537, 620)
const HELP_POS := Vector2(545, 8)
const HELP_WIDTH := 727.0
const LH := 36.0
const INDEX_ROWS := 19                     # floor((720 − 28) / 36)
const LIST_ROWS := 16                      # floor((620 − 28) / 36)
const BOX_W := 1280.0
const CONTENT_W := 932.0                   # 状态窗内容宽
const SPRITE_CENTER := Vector2(93.2, 932.0 / 13.0)   # 窗口坐标（精灵是窗口子节点，不含内边距）
const PARAM_LABELS := ["生命", "魔法", "物理攻击", "物理防御", "魔法攻击", "魔法防御", "敏捷", "幸运"]
## installUnifiedQualityRuntime actorGrades：已统一收归 XQuality.ACTOR_GRADES（保留同名常量兼容）
const ACTOR_GRADES := XQuality.ACTOR_GRADES
const SYSTEM_BOOK_SKILLS := [5968, 5969, 5970, 5971, 5972, 5973, 5980, 6216, 6235]
const EXTERNAL_NAME := "^(?:轮回模式(?:·|$)|灭世挑战|(?:宝宝|简单|普通|困难|地狱|天灾)难度$|难度适应$|天道诅咒$)"
const RAVEN_SKILLS := [10122, 10123, 10124, 10125, 10126, 10127, 10129, 10130, 10131, 10132, 10133, 10134,
	10136, 10137, 10138, 10139, 10170]
const TOJI_SKILLS := [10203, 10205, 10206, 10207, 10208, 10209, 10210, 10211, 10212, 10213, 10214, 10215, 10216,
	10217, 10218, 10219, 10225, 10226]
const PREVIEW_ACTORS := [167, 168, 169, 170, 172, 173, 174, 179]  # v0.6x 加 179 流萤
## installNativeRavenRuntime 的 [等级, 进阶] 解锁表里要进阶的技能：新建的渡鸦（进阶 0）没有学会
const RAVEN_ADVANCE_GATED := [10123, 10124, 10125, 10126, 10127, 10133, 10136, 10139, 10170]
const ATTR_INK := Color("c1c9d5")
const RADAR_H := 200.0   # T278：雷达在「其他」列上方占的高；半径 RADAR_R，紧凑标签左右各 ~46
const RADAR_R := 66.0
## 优化 O-084：返回目录时整张说明卡隐藏；false 照原版只藏卡本体、把 4 层品质边框留在状态页上（矩形 [535,-2,747,卡高+20]）
static var HIDE_HELP_ON_RETURN := true
## 状态窗立绘平滑：原版 144 名原生侧视图 bitmap.smooth=true、画在半像素 (93.2,71.69) 上，线性取样略糊；167 以后有档的 smooth=false。
## 重制保持清晰（最近邻，同 11-05 胜利背景「不照原版放大模糊」）。O-250：BOOK_NATIVE_SMOOTH = true 回到原版（原生图线性取样）。
static var BOOK_NATIVE_SMOOTH := false

var index := 0
var top := 0
var mode := "index"          # index / skills
var skill_index := -1
var skill_top := 0
var index_pager: XListPager   # T049 翻页件（新界面关着时为 null）
var list_pager: XListPager
var skill_list: Array = []    # 技能详情页的技能记录
var index_win: XMVWindow
var status_win: XMVWindow
var header_win: XMVWindow
var list_win: XMVWindow
var help_card: XHelpCard
var skin: XSkinBookPage   # T364 新界面（关着时为 null）
var _frame := 0
var _sprite_tex: Texture2D
var _sprite_spec := {}
var _status_ops: Array = []
static var _external: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group(XAchievementPopup.MBACK_GROUP)
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	index_win = XMVWindow.make(self, INDEX_RECT, XUI.MENU_WINDOW_OPACITY, _paint_index)
	status_win = XMVWindow.make(self, STATUS_RECT, XUI.MENU_WINDOW_OPACITY, _paint_status)
	header_win = XMVWindow.make(self, HEADER_RECT, XUI.MENU_WINDOW_OPACITY, _paint_header)
	list_win = XMVWindow.make(self, LIST_RECT, XUI.MENU_WINDOW_OPACITY, _paint_list)
	index_win.canvas.blink = true
	list_win.canvas.blink = true
	index_pager = XListPager.attach(index_win, _page)
	list_pager = XListPager.attach(list_win, _page)
	help_card = XHelpCard.new()
	help_card.card_width = HELP_WIDTH
	help_card.skill_copy = true
	add_child(help_card)
	if XSkinBookPage.wanted():
		skin = XSkinBookPage.new(self, "actor")
		add_child(skin)
		var first := index_ids().find_custom(func(i): return int(i) > 0)
		if first > 0:   # 新页进来停在第一位有名角色（0 号槽是空的「？？？」，旧页停在它上面、右边一片空）
			index = first
			top = XMenu._scroll_to(index, top, index_rows())
	_show_skills(false)
	_select_actor()


## 目录当前槽的角色号（空槽 0）
func actor_id() -> int:
	var ids := index_ids()
	return int(ids[index]) if index >= 0 and index < ids.size() else 0


func _process(_delta: float) -> void:
	# Window_ActorBookStatus.update：每 12 帧换一格（0-1-2-1）；逐帧图整张不换格
	_frame += 1
	if _sprite_tex != null and _frame % 12 == 0 and mode == "index":
		status_win.canvas.queue_redraw()


# ---- 数据 ----
## 目录槽数（隐藏角色去掉之后）
static func actor_count() -> int:
	return index_ids().size()


## installIntegratedV029Runtime（v0.30）Window_ActorBookIndex.refresh 包装：目录里去掉 CodexV029.hiddenActors（有名字的才去；
## 「？？？」占位没有 actorId，留着），之后目录位置不再等于角色号，状态页与详情按 Window_ActorBookIndex.actor()（v0.35）取角色。
## 名单与开关在 XImportedBalance（HIDDEN_ACTORS、V029_HIDE_ACTORS，O-299；角色仓库列表同一名单）


## 目录每一槽的角色号（「？？？」槽为 0）
static func index_ids() -> Array:
	var out := []
	for i in (XDB.table("Actors") as Array).size():
		var nm := i > 0 and named(i)
		if nm and (XImportedBalance.is_hidden_actor(i) or XTianqiActorQuality.hide_in_book(i)) and not XTianqiPlaceholders.in_book(i):   # T706：启封占位角色进目录（未开放只露名字＋剪影）；T825：天启篇隐藏不开放／停用角色
			continue
		out.append(i if nm else 0)
	return out


static func named(id: int) -> bool:
	return str(XDB.rec("Actors", id).get("name", "")) != ""


## 图鉴里用的角色：已建出的用存档里的（职业、改名、已学技能），否则按数据库新建时的样子
static func _live(id: int) -> XActor:
	var s := XState.current
	return s.actors.get(id) if s != null and s.actors.has(id) else null


static func actor_name(id: int) -> String:
	var a := _live(id)
	return a.display_name() if a != null else str(XDB.rec("Actors", id).get("name", ""))


## Window_ActorBookIndex.refresh：有名角色写名字，否则「？？？」
static func index_names() -> Array:
	return index_ids().map(func(i): return actor_name(i) if i > 0 else "？？？")


static func class_id(id: int) -> int:
	var a := _live(id)
	return a.class_id if a != null else int(XDB.rec("Actors", id).get("classId", 0))


static func quality_grade(raw: int) -> int:
	return XQuality.actor_legacy_grade_of(raw)


## Star_ActorAdvanced 进阶表：本角色当前进阶次数（XAdvance.rank）那一行的 AdvancedActNumMaX；没有行（已满）显示当前次数
## 启封人物图鉴的本命栏：有绑定显示实际法宝与品阶，否则按本命表提示。
static func jinran_summary(id: int) -> String:
	var s := XState.current
	if not XTianqiJinran.on(s):
		return ""
	var row := XTianqiJinran.benming_row(id)
	if row.is_empty():
		return ""
	var item = XTianqiJinran.bound_item(s, id)
	if item is Dictionary:
		return "%s · %s" % [str(item.get("name", "")), XTianqiJinran.tier_name(int(XTianqiJinran.state_of(item).tier))]
	if row.has("pick"):
		return "在异源池选择"
	return str(XDB.rec("Armors", int(row.get("base", 0))).get("name", ""))


static func advance_max(id: int) -> String:
	# installNativeRavenRuntime 运行时补登渡鸦 0～4 阶五条（AdvancedActNumMaX 5；XAdvance 不含，渡鸦不在切片），满后显示次数
	var n := XAdvance.rank(XState.current, id)
	if id == 167:
		return str(5 if n < 5 else n)
	return str(XAdvance.max_text(XState.current, id))


static func _external_skill(skill: Dictionary) -> bool:
	if _external.is_empty():
		for id in SYSTEM_BOOK_SKILLS:
			_external[id] = true
		var ev := XDB.rec("CommonEvents", 1442)
		var re := RegEx.create_from_string("\\.learnSkill\\((\\d+)\\)")
		for cmd in ev.get("list", []):
			if int(cmd.code) == 355 or int(cmd.code) == 655:
				for m in re.search_all(str(cmd.parameters[0])):
					_external[int(m.get_string(1))] = true
	if _external.has(int(skill.id)) or skill.get("meta", {}).has("CodexRetired"):
		return true
	return RegEx.create_from_string(EXTERNAL_NAME).search(str(skill.get("name", ""))) != null


## CodexActorBookSkills(actor, baseOnly)：主动（stypeId 1～3）、被动（4）、其他（5）依次排
static func book_skills(id: int, base_only: bool) -> Array:
	var active := []
	var passive := []
	var other := []
	var seen := {}
	var add := func(sid: int) -> void:
		var s := XDB.rec("Skills", sid)
		if s.is_empty() or str(s.get("name", "")) == "" or seen.has(sid) or int(s.stypeId) == 3 or _external_skill(s):
			return
		seen[sid] = true
		var t := int(s.stypeId)
		if t >= 1 and t <= 3:
			active.append(s)
		elif t == 4:
			passive.append(s)
		elif t == 5:
			other.append(s)
	var add_traits := func(d: Dictionary) -> void:
		for t in d.get("traits", []):
			if int(t.code) == 43:
				add.call(int(t.dataId))
	var actor_data := XDB.rec("Actors", id)
	var class_data := XDB.rec("Classes", class_id(id))
	var raven := id == 167
	add_traits.call(actor_data)
	if not raven or base_only:
		add_traits.call(class_data)
		for l in class_data.get("learnings", []):
			add.call(int(l.skillId))
	var reid := XTianqiReid.book_learn(id)  # T915：里德的招不在职业表里；完整列表另带第四次进阶的「昂首」
	for l in reid:
		add.call(int(l[1]))
	if not base_only:
		if not reid.is_empty():
			add.call(XTianqiReid.HEAD_HIGH)
		if raven:
			for sid in RAVEN_SKILLS:
				add.call(sid)
		elif id == 168 and str(actor_data.get("name", "")) != "":
			for sid in range(10140, 10168):
				if sid != 10147 and sid != 10153:
					add.call(sid)
		elif id == 169 or id == 170:
			var first := 10171 if id == 169 else 10187
			for sid in range(first, first + 16):
				add.call(sid)
		elif id == 172:
			for sid in range(10229, 10250):
				if not sid in [10236, 10237, 10238]:
					add.call(sid)
			add.call(10225)
		elif id == 173:
			for sid in range(10250, 10270):
				if sid != 10258 and sid != 10264:
					add.call(sid)
		elif id == 171:
			for sid in TOJI_SKILLS:
				add.call(sid)
		if id == 174:
			for sid in range(10270, 10282):
				add.call(sid)
			add.call(10287)
		if id == 179:  # 流萤：10622 天火轰击、10623 完全燃烧、10624～10632 被动，再加备注 <CodexLiuyingPassive:…> 的技能
			for sid in range(10622, 10633):
				add.call(sid)
			var all_skills: Array = XDB.table("Skills")
			for sid in range(1, all_skills.size()):
				if all_skills[sid] is Dictionary and str(all_skills[sid].get("note", "")).contains("<CodexLiuyingPassive:"):
					add.call(sid)
	return active + passive + other


## 已学技能（「未解锁」判断）：已建出的角色用 skills()，否则按 Game_Actor.setup 新建时学会的
static func known_skill_ids(id: int) -> Array:
	var a := _live(id)
	if a != null:
		return a.skills().map(func(s): return int(s.id))
	var d := XDB.rec("Actors", id)
	var out := []
	for l in XDB.rec("Classes", int(d.get("classId", 0))).get("learnings", []):
		if int(l.level) <= int(d.get("initialLevel", 1)):
			out.append(int(l.skillId))
	for l in XTianqiReid.book_learn(id):
		if int(l[0]) <= int(d.get("initialLevel", 1)):
			out.append(int(l[1]))
	if id >= 141 and id <= 172:  # fixStrongClassification
		out.erase(6235)
		out.append(6216)
		if out.has(5970):
			out.erase(5970)
			out.append(5971)
	for src in [d, XDB.rec("Classes", int(d.get("classId", 0)))]:
		for t in src.get("traits", []):
			if int(t.code) == 43:
				out.append(int(t.dataId))
	if id == 167:
		out = out.filter(func(x): return not x in RAVEN_ADVANCE_GATED)
	return out


static func _skill_color(s: Dictionary) -> Color:
	return XQuality.list_color(s)


## 文字操作 ["t", 文字, x, y, 宽, 行高, 对齐, 字号, 颜色]；图标 ["i", 图标号, x, y]（与参照 JSON 同形）
static func _t(text: String, x: float, y: float, w: float, color: Color, size := XUI.FONT_SIZE, align := "left", h := LH) -> Array:
	return ["t", text, x, y, w, h, align, size, color]


## Window_Base.drawItemName：图标 (x+2, y+2)，名字 (x+36, 宽 −36)
static func _item_name(ops: Array, s: Dictionary, x: float, y: float, w: float, size := XUI.FONT_SIZE) -> void:
	if int(s.get("iconIndex", 0)) > 0:
		ops.append(["i", int(s.iconIndex), x + 2, y + 2])
	ops.append(_t(str(s.name), x + 36, y, w - 36, _skill_color(s), size))


## Window_ActorBookStatus.drawAllContents 的全部绘制（measure：字宽函数 (文字, 字号) → 宽）
static func status_ops(id: int, measure: Callable) -> Array:
	var ops := []
	if id <= 0 or not named(id):
		return ops
	if XTianqiPlaceholders.book_silhouette(id):   # T706：只露名字＋剪影，不露数值、技能
		var cs := CONTENT_W / 2.0 + XMVWindow.PADDING / 2.0
		ops.append(_t(actor_name(id), cs / 3.0, 0.0, cs, XUI.TEXT))
		var sy := LH
		for line in XTianqiPlaceholders.silhouette_lines(id):  # T922：尚未解锁＋解锁条件，放不下折行
			for part in XSkinText.wrap_lines(line, XUI.font(), XUI.FONT_SIZE, CONTENT_W - cs / 3.0):
				ops.append(_t(part, cs / 3.0, sy, CONTENT_W - cs / 3.0, XUI.SYSTEM))
				sy += LH
		return ops
	var d := XDB.rec("Actors", id)
	var params: Array = XDB.rec("Classes", class_id(id)).get("params", [])
	var pv := func(k: int) -> String:
		return str(int(params[k][1])) if k < params.size() and params[k].size() > 1 else "0"
	var tw := func(s: String, size := XUI.FONT_SIZE) -> float:
		return measure.call(s, size)
	var c2 := CONTENT_W / 2.0 + XMVWindow.PADDING / 2.0
	var cw := CONTENT_W / 2.0 - XMVWindow.PADDING
	var sp7: float = tw.call("       ")
	var cols := [c2 / 3.0 * 2.0, c2 / 10.0 * 11.0, c2 / 10.0 * 15.0]
	var y := 0.0
	ops.append(_t(actor_name(id), c2 / 3.0, y, cw, XUI.TEXT))
	# 标签：[参数, 列, 行]
	var grid := [[0, 0, 0], [1, 1, 0], [2, 0, 1], [3, 1, 1], [6, 2, 1], [4, 0, 2], [5, 1, 2], [7, 2, 2]]
	for g in grid:
		ops.append(_t(PARAM_LABELS[g[0]], cols[g[1]] + sp7, y + LH * g[2], cw, XUI.SYSTEM))
	for g in grid:
		ops.append(_t(pv.call(g[0]), cols[g[1]] + tw.call(PARAM_LABELS[g[0]] + "        "), y + LH * g[2], cw, XUI.TEXT))
		if g[0] == 1:
			ops.append(_t("初始值", cols[2] + sp7, y, cw, XUI.TEXT))
	y += LH
	ops.append(_t("品质 ", c2 / 3.0, y, cw, XUI.SYSTEM))
	var g := XQuality.actor_grade(id)
	var label := str(XQuality.config().names[g]) if g >= 0 else "无"
	ops.append(_t(label, c2 / 3.0 + tw.call("品质:"), y, cw, XQuality.parse_rgba(str(XQuality.config().colors[maxi(0, g)]))))
	y += LH
	# CodexElements.drawAttributes：各段宽 = 字宽 + 1，接着画；总宽超过列宽时字号按比例缩
	var probe := XActor.new()  # XDamage.affinity 只看角色 ID
	probe.actor_id = id
	var parts := XPowerStrip.attribute_parts(probe)
	parts[0][1] = XUI.TEXT
	for i in range(1, parts.size()):
		if parts[i][0] == "／":
			parts[i][1] = XUI.TEXT
	var total := 0.0
	for p in parts:
		total += tw.call(p[0], 18)
	var fs := 18 if total <= cw else int(roundf(18.0 * cw / total))
	var ax := c2 / 3.0
	for p in parts:
		var w: float = tw.call(p[0], fs)
		ops.append(_t(p[0], ax, y, w + 1, p[1], fs))
		ax += w
	y += LH
	ops.append(_t("最大进阶次数 ", c2 / 3.0, y, cw, XUI.SYSTEM))
	ops.append(_t(advance_max(id), c2 / 3.0 + tw.call("最大进阶次数:"), y, cw, XUI.TEXT))
	var nat := XTianqiNature.line_of_actor_id(id)   # T482 返修 R2（小o P1-3）：原版界面也补「角色属性」，与「最大进阶次数」同一行靠右（西游档为空，不占位）
	if nat != "":
		var np := XTianqiNature.split_line(nat)
		ops.append(_t(str(np[0]), cols[0] + sp7, y, cw, XUI.SYSTEM))
		ops.append(_t(str(np[1]), cols[0] + tw.call(str(np[0]) + "        "), y, cw, XUI.TEXT))
	y += LH
	var fabao := jinran_summary(id)
	if fabao != "":
		ops.append(_t("本命法宝  " + fabao, 0.0, y, CONTENT_W, XUI.TEXT))
		y += LH
	var raven := id == 167 or id == 173
	var skill_lh := 32.0 if raven else LH
	var note_y := y + LH * 10
	var initial_y := y + LH
	var raven_w := floorf(CONTENT_W / 3.0) - 12
	var skills := book_skills(id, true)
	var aura_book := skills.any(is_aura_note)
	if aura_book:
		note_y = _aura_columns(ops, skills, y, initial_y)
	else:
		ops.append(_t("主动", 0, y, BOX_W, XUI.SYSTEM))
		ops.append(_t("被动", c2 * 2.0 / 3.0, y, BOX_W, XUI.SYSTEM))
		ops.append(_t("其他", c2 * 4.0 / 3.0, y, BOX_W, XUI.SYSTEM))
	var offsets := [0.0, c2 * 2.0 / 3.0, c2 * 4.0 / 3.0 - tw.call(" ")]
	# T278 六维：天启篇才有。普通排版画雷达在「其他」列上方（168／174 个角色没有其他技能，有的往下让开）；
	# 渡鸦（167、173）与光环独立栏四列占满，放不下雷达，改成抬头行右侧一行字
	var six_on := XTianqiSixDim.active()
	var radar_on := six_on and not raven and not aura_book
	if six_on:
		var six := XTianqiSixDim.of_actor(id)
		if radar_on:
			var rx: float = offsets[2]
			ops.append(["radar", six, rx + (CONTENT_W - rx) / 2.0, initial_y + RADAR_H / 2.0, RADAR_R])
		else:
			ops.append(_t(six_line(six), 400.0, LH * 3, CONTENT_W - 400.0, XUI.TEXT, 18))   # 进阶次数一行到 x≈340 止，从 400 起 18 号放得下不压字
	for col in (0 if aura_book else 3):
		var ry := initial_y + (RADAR_H if radar_on and col == 2 else 0.0)
		for s in skills:
			var t := int(s.stypeId)
			if (col == 0 and t >= 1 and t <= 3) or (col == 1 and t == 4) or (col == 2 and t == 5):
				if raven:
					_item_name(ops, s, offsets[col], ry, raven_w, 20)
				else:
					_item_name(ops, s, offsets[col], ry, BOX_W)
				ry += skill_lh
	y = initial_y if raven and not aura_book else note_y
	var mx: float = offsets[2] if raven and not aura_book else 0.0
	var mw: float = CONTENT_W - mx - 4 if raven else BOX_W
	var sys: Dictionary = XDB.system()
	var traits: Array = XTianqiSkills.book_mastery_traits(id, class_id(id), XDB.rec("Classes", class_id(id)).get("traits", []))
	for kind in [[51, "武器掌握", "weaponTypes"], [52, "防具掌握", "armorTypes"]]:
		ops.append(_t(kind[1], mx, y, mw, XUI.SYSTEM))
		y += LH
		var ids := []
		for t in traits:
			if int(t.code) == kind[0] and not (kind[0] == 52 and XSkinBookPage.armor_hidden(int(t.dataId))):   # T571：天启篇不列「矢」
				ids.append(int(t.dataId))
		ids.sort()
		# 类型表里没有的 ID（174 的武器类型 13 起）原版 drawText(undefined) 不画，但仍占位
		var names: Array = ids.map(func(i): return str(sys[kind[2]][i]) if i < sys[kind[2]].size() else "")
		if raven:
			var r := 0
			while r < names.size():
				ops.append(_t("、".join(names.slice(r, r + 4).filter(func(n): return n != "")), mx, y, mw, XUI.TEXT, 18))
				if r + 4 < names.size():
					y += skill_lh
				r += 4
		else:
			var gap: float = tw.call("         ")
			for i in names.size():
				if names[i] != "":
					ops.append(_t(names[i], gap * i, y, BOX_W, XUI.TEXT))
		y += LH
	for line in XTianqiWeakCard.book_lines(id):  # T855：弱者专属词条（西游档／条目关着为空）
		var wline := str(line)
		for a in range(ceili(wline.length() / 32.0)):
			ops.append(_t(wline.substr(a * 32, 32), 0, y, BOX_W, XUI.SYSTEM if a == 0 and XTianqiWeakCard.is_head(wline) else XUI.TEXT))
			y += LH
	# <ActorNote>…</ActorNote>：每 32 字一行，0..ceil(长/32) 共多画一行；T556 天启篇优先读统一备注（西游档返回空，零改动）
	var tq_note := XTianqiActorNotes.lines_of(id)
	if not tq_note.is_empty():
		for line in tq_note:
			var sline := str(line)
			for a in range(int(ceilf(sline.length() / 32.0)) + 1):
				ops.append(_t(sline.substr(a * 32, 32), 0, y, BOX_W, XUI.TEXT))
				y += LH
	else:
		var showing := false
		for line in RegEx.create_from_string("[\\r\\n]+").sub(str(d.get("note", "")), "\n", true).split("\n"):
			if line == "<ActorNote>" or showing:
				showing = true
				if line == "</ActorNote>":
					showing = false
				elif line != "<ActorNote>":
					for a in range(int(ceilf(line.length() / 32.0)) + 1):
						ops.append(_t(line.substr(a * 32, 32), 0, y, BOX_W, XUI.TEXT))
						y += LH
	return ops


## 备注带 <CodexAura> 的技能（光环）
static func is_aura_note(s: Dictionary) -> bool:
	return str(s.get("note", "")).contains("<CodexAura>")


## Star_ActorsBook v0.29 光环独立栏（本角色基础技能里有光环时）：主动／被动／光环／其他四列，列宽 floor(932/4)，文字宽列宽−8；
## 技能 22 号、行距 30，每列最多 maxRows＝floor((内容高 684 − 首行 y − 行高×6) / 30) 行，多出的写「确认查看全部」；返回掌握段的 y
static func _aura_columns(ops: Array, skills: Array, y: float, initial_y: float) -> float:
	var cw := floorf(CONTENT_W / 4.0)
	var labels := ["主动", "被动", "光环", "其他"]
	for k in 4:
		ops.append(_t(labels[k], k * cw, y, cw - 8, XUI.SYSTEM))
	var content_h := STATUS_RECT.size.y - XMVWindow.PADDING * 2
	var row_h := minf(30.0, LH)
	var max_rows := maxi(1, floori((content_h - initial_y - LH * 6) / row_h))
	var groups := [[], [], [], []]
	for sk in skills:
		var t := int(sk.stypeId)
		groups[2 if is_aura_note(sk) else 1 if t == 4 else 3 if t == 5 else 0].append(sk)
	var longest := 0
	for k in 4:
		var list: Array = groups[k]
		longest = maxi(longest, list.size())
		for row in mini(max_rows, list.size()):
			_item_name(ops, list[row], k * cw, initial_y + row * row_h, cw - 8, 22)
		if list.size() > max_rows:  # drawItemName 画完已 resetTextColor，白字
			ops.append(_t("确认查看全部", k * cw, initial_y + max_rows * row_h, cw - 8, XUI.TEXT, 22))
	return initial_y + (mini(max_rows, longest) + 1) * row_h


## 六维一行字（渡鸦、光环栏没有地方放雷达时用）：「六维：输出 S·生存 A·…」
static func six_line(six: Dictionary) -> String:
	var parts := []
	for d in XSkinSixDimRadar.DIMS:
		parts.append("%s %s" % [XSkinSixDimRadar.DIM_NAMES[d], XTianqiSixDim.letter(six, d)])
	return "六维：" + "·".join(parts)


## 技能详情抬头（Window_ActorBookSkillHeader.refresh，内容宽 509）
static func header_ops(id: int) -> Array:
	var w := HEADER_RECT.size.x - XMVWindow.PADDING * 2
	return [_t(actor_name(id) + " · 技能详情", 0, 0, w, XUI.SYSTEM, XUI.FONT_SIZE, "center"),
		_t("上下选择技能，取消返回人物图鉴", 0, LH, w, XUI.TEXT, 18, "center")]


## Window_ActorBookSkillList.drawItem（rect：x 6、宽 内容宽 − 12）
static func list_row_ops(id: int, s: Dictionary, y: float, measure: Callable) -> Array:
	var ops := []
	var w := LIST_RECT.size.x - XMVWindow.PADDING * 2 - 12
	var mira := id == 168
	var sid := int(s.id)
	var dragon := mira and ((sid >= 10148 and sid <= 10154) or (sid >= 10161 and sid <= 10164) or sid == 10167)
	var t := int(s.stypeId)
	var type_name := "光环" if is_aura_note(s) else "被动" if t == 4 else str(XDB.system().skillTypes[t]) if t < XDB.system().skillTypes.size() and str(XDB.system().skillTypes[t]) != "" else "其他"
	var label := "【" + ("黑龙·" if dragon else "") + type_name + "】"
	var color := XUI.text_color(14) if t == 4 else XUI.text_color(3) if t >= 1 and t <= 3 else XUI.text_color(6)
	var lw: float = measure.call(label, XUI.FONT_SIZE)
	ops.append(_t(label, 6, y, lw + 8, color))
	var preview := id in PREVIEW_ACTORS and not XTestMode.book_all() and not known_skill_ids(id).has(sid)
	var pw: float = measure.call("未解锁", XUI.FONT_SIZE) + 8 if preview else 0.0
	_item_name(ops, s, 6 + lw + 4, y, w - lw - 4 - pw)
	if preview:
		ops.append(_t("未解锁", 6 + w - pw, y, pw, XUI.text_color(7)))
	return ops


# ---- 绘制 ----
static func paint_ops(c: XMVCanvas, ops: Array) -> void:
	for o in ops:
		if o[0] == "i":
			c.icon(int(o[1]), o[2], o[3])
		elif o[0] == "radar":  # ["radar", 六维, 中心 x, 中心 y, 半径]：T278，天启篇人物图鉴六维雷达（旧窗口字与色）
			XSkinSixDimRadar.paint(c, Vector2(o[2], o[3]), float(o[4]), o[1], {"compact": true, "font": XUI.font(), "text": XUI.TEXT,
				"dim": XUI.SYSTEM, "fs": o[5] if o.size() > 5 else 18})
		else:
			c.text(o[1], o[2], o[3], o[4], o[6], o[8], o[7], o[5])


func _measure(s: String, size: int) -> float:
	return js_width(s, size)


## 浏览器 measureText 的小数字宽：GameFont 关了子像素、按整数字宽排，空格 7 而原版 7.21，九个空格一格的掌握行累计会差十几像素；
## 按 100 倍字号量再除回去（与参照读数一致到 0.01）
static func js_width(s: String, size: int) -> float:
	return XUI.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size * 100).x / 100.0


func _paint_index(c: XMVCanvas) -> void:
	var names := index_names()
	if index >= top and index < top + index_rows():
		c.cursor(Rect2(0, (index - top) * LH, c.size.x, LH), mode == "index")
	for i in range(top, mini(top + index_rows(), names.size())):
		c.text(names[i], 6, (i - top) * LH, c.size.x - 12)


func _paint_status(c: XMVCanvas) -> void:
	if _sprite_tex != null:
		var pattern: int = [0, 1, 2, 1][floori(_frame / 12.0) % 4]
		var r := sprite_rect(actor_id(), _sprite_spec, Vector2(_sprite_tex.get_size()), pattern)
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if _sprite_spec.get("key", "") in ["Yunshang_u2", "Guyu_v2"] else (CanvasItem.TEXTURE_FILTER_LINEAR if native_smooth(actor_id(), _sprite_spec) else CanvasItem.TEXTURE_FILTER_PARENT_NODE)
		if XTianqiPlaceholders.book_silhouette(actor_id()):   # T706：剪影
			draw_silhouette(c, _sprite_tex, r[0], r[1])
		else:
			c.draw_texture_rect_region(_sprite_tex, r[0], r[1], Color.WHITE)
	paint_ops(c, _status_ops)


func _paint_header(c: XMVCanvas) -> void:
	paint_ops(c, header_ops(actor_id()))


func _paint_list(c: XMVCanvas) -> void:
	if skill_index >= skill_top and skill_index < skill_top + list_rows():
		c.cursor(Rect2(0, (skill_index - skill_top) * LH, c.size.x, LH), mode == "skills")
	for i in range(skill_top, mini(skill_top + list_rows(), skill_list.size())):
		paint_ops(c, list_row_ops(actor_id(), skill_list[i], (i - skill_top) * LH, _measure))


# ---- 操作 ----
## Scene_ActorBook.update：目录选中项变了就刷新状态窗（空槽清空）
func _select_actor() -> void:
	_status_ops = status_ops(actor_id(), _measure)
	_sprite_tex = null
	_sprite_spec = sprite_spec(actor_id())
	var p := str(_sprite_spec.get("path", ""))
	_sprite_tex = load(p) if p != "" else null
	_refresh()


## 状态页立绘：数据库 battlerName 的 9×6 侧视图（原版 Window_ActorBookStatus 画第 1 行第 0-1-2-1 格）；没导出、没登记的不画。
## 167 号以后照 Codex_MiraRavenMultiFrame 的图鉴包装（drawAllContents／updateBookVisual）：有 CodexSV 档的图按档缩到可见高 72（宽 129），
## 脚底锚在可见范围底边中点；168 米拉、174 云裳、175 谷雨、176 屠苏、177 璇（数据库 battlerName 没被改过时）换成逐帧图第 1 个动作第 0 帧整张；
## 173 饿狼：进阶 6＝Codex_Garou_QCosmic，否则 Codex_Garou_QHuman，整张；位置、缩放同上面那段，不呼吸。installNativeGarouRuntime 的
## garouBookPreview（竖向呼吸、脚底低半个身高）实机被盖掉：多帧插件的图鉴 update 包装在开机画面才装、包在最外层，每帧最后再按通用
## 公式摆一次（raven6：无头 Chrome 量具 real/actor_book.result.json 实测 173 锚点 (0.5,1)、缩放不带呼吸、脚底 y＝宽/13＋可见高/2）。渡鸦地图上的 battlerName 恒为 Raven_Normal_SV（XRaven 包装）。
const BOOK_MULTI := {168: ["", "UserSV_MiraHuman"], 174: ["", "yunshang"], 175: ["Guyu", "Codex_Guyu"],
	176: ["Codex_Tusu_SV_v1", "Codex_Tusu_v1"], 177: ["Codex_Xuan_SV_v1", "Codex_Xuan_v1"]}


## 此刻的 battlerName（建出来的角色带 322 改图等 looks；图鉴不在战斗里）
static func _book_battler(id: int) -> String:
	var a := _live(id)
	var n := str(a.data().get("battlerName", "")) if a != null else str(XDB.rec("Actors", id).get("battlerName", ""))
	return "Raven_Normal_SV" if id == 167 else n


## 立绘的图：{path, key（档名＝图名或逐帧文件夹名）, multi（整张）}；不画为空
static func sprite_spec(id: int) -> Dictionary:
	if id <= 0 or not named(id):
		return {}
	var name := _book_battler(id)
	var multi := ""
	if id == 173:
		multi = "Codex_Garou_QCosmic" if XGarou.stage() >= 6 else "Codex_Garou_QHuman"
	elif id == XMira.ACTOR and XMira.ART and name == "BlackDragon_Mira_SV":
		var mp_u2 := XDB.img_path("sv_actors", "Codex_Mira_SV_u2")
		return {"path": mp_u2, "key": "Codex_Mira_SV_u2", "multi": false, "name": "Codex_Mira_SV_u2"} if mp_u2 != "" else {}
	elif id == XGuyu.ACTOR and name == "Guyu" and XGuyu.art_path("sv_actors", "Guyu") != "":
		return {"path": XGuyu.art_path("sv_actors", "Guyu"), "key": "Guyu_v2", "multi": false, "name": "Guyu_v2"}
	elif id == 174 and name == "Yunshang" and XYunshang.art_path("sv_actors", "Yunshang") != "":
		return {"path": XYunshang.art_path("sv_actors", "Yunshang"), "key": "Yunshang_u2", "multi": false, "name": "Yunshang_u2"}
	elif BOOK_MULTI.has(id) and (BOOK_MULTI[id][0] == "" or name == BOOK_MULTI[id][0]):
		multi = BOOK_MULTI[id][1]
	if multi != "":
		var mp := XDB.img_path("sv_actors", "sv/%s/%s1_0" % [multi, multi])
		return {"path": mp, "key": multi, "multi": true, "name": multi + "1_0"} if mp != "" else {}
	# T706 R1：181 芙空／182 咩咩子接专属图集（同 XAppearance.for_actor；发行空壳里 active 恒假、不走这支）
	if name == XAppearance.PLACEHOLDER_SHEET and XAppearance.TIANQI_ACTOR_SHEETS.has(id) and XTianqi.active(XState.current):
		var sheet := str(XAppearance.TIANQI_ACTOR_SHEETS[id])
		var tp: String = XAppearance.TIANQI_ACTOR_ART + sheet + ".png"
		if ResourceLoader.exists(tp):
			return {"path": tp, "key": sheet, "multi": false, "name": sheet}
	var p := XDB.img_path("sv_actors", name)
	return {"path": p, "key": name, "multi": false, "name": name} if p != "" else {}


## T706 R2：剪影＝按原图透明通道生成的纯白遮罩（按贴图 rid 缓存），再用均匀暗炭色填充＋浅金描边；完全不露原图颜色与细节
const SIL_FILL := Color(0.13, 0.12, 0.14)
const SIL_EDGE := Color(0.86, 0.76, 0.5, 0.8)
static var _sil_masks: Dictionary = {}


static func silhouette_mask(tex: Texture2D) -> Texture2D:
	var key := tex.get_rid()
	if _sil_masks.has(key):
		return _sil_masks[key]
	var src := tex.get_image()
	if src == null:
		return tex
	src.convert(Image.FORMAT_RGBA8)
	var white := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	var out := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	var full := Rect2i(0, 0, src.get_width(), src.get_height())
	out.blend_rect_mask(white, src, full, Vector2i.ZERO)   # 目标透明，白色按原图 alpha 混入＝纯白＋原透明通道
	var m := ImageTexture.create_from_image(out)
	_sil_masks[key] = m
	return m


static func draw_silhouette(ci: CanvasItem, tex: Texture2D, dst: Rect2, src: Rect2) -> void:
	var mask := silhouette_mask(tex)
	for off in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(-2, -2), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2)]:
		ci.draw_texture_rect_region(mask, Rect2(dst.position + off, dst.size), src, SIL_EDGE)
	ci.draw_texture_rect_region(mask, dst, src, SIL_FILL)


static func sprite_path(id: int) -> String:
	return str(sprite_spec(id).get("path", ""))


## Codex_MiraRavenMultiFrame v1.07 profile.bookScale：只在人物图鉴里再乘的倍率（战斗大小不变；Kyo 2026-10-31「图鉴里的精灵有点大」）；
## 表在 XAppearance.BOOK_SCALE（进阶界面大图 XActorAdvancedScene._v108 也用）
static func book_scale(key: String) -> float:
	return float(XAppearance.BOOK_SCALE.get(key, 1.0))


## 状态窗立绘要不要线性取样：只在 BOOK_NATIVE_SMOOTH 打开、且是原版无档的原生侧视图时（同 sprite_rect 的「原生」支）
static func native_smooth(id: int, spec: Dictionary) -> bool:
	return str(spec.get("key", "")) not in ["Yunshang_u2", "Guyu_v2"] and BOOK_NATIVE_SMOOTH and (id < 167 or not XAppearance.PROFILES.has(str(spec.get("key", ""))))


## 画在状态窗内容层上的目标矩形与取图范围。tex 为整张图，pattern 为侧视图第几格
static func sprite_rect(id: int, spec: Dictionary, tex_size: Vector2, pattern: int) -> Array:
	var center := SPRITE_CENTER - Vector2(XMVWindow.PADDING, XMVWindow.PADDING)
	var src := Rect2(Vector2.ZERO, tex_size) if spec.get("multi", false) else Rect2(pattern * tex_size.x / 9.0, 0, tex_size.x / 9.0, tex_size.y / 6.0)
	if spec.get("key", "") in ["Yunshang_u2", "Guyu_v2"]:
		return [Rect2((center - src.size / 2.0).round(), src.size), src]
	var prof: Array = XAppearance.profile_of(str(spec.get("key", ""))) if id >= 167 else []
	if prof.is_empty():
		return [Rect2(center - src.size / 2.0, src.size), src]  # 原生：锚点居中、原尺寸
	var w := float(prof[0])
	var h := float(prof[1])
	var b := Rect2(prof[2], prof[3], prof[4] - prof[2], prof[5] - prof[3])
	var sc := minf((prof[6] if prof.size() > 6 else XAppearance.PROFILE_H) / b.size.y, (prof[7] if prof.size() > 7 else XAppearance.PROFILE_W) / b.size.x) * book_scale(str(spec.get("key", "")))
	if spec.get("multi", false):
		src = Rect2(0, 0, w, h)  # setFrame(0, 0, 档宽, 档高)
	var foot_x := center.x + (w / 2.0 - (b.position.x + b.end.x) / 2.0) * sc
	var foot_y := center.y + b.size.y * sc / 2.0 + (h - b.end.y) * sc
	var size := src.size * sc
	return [Rect2(Vector2(foot_x - size.x / 2.0, foot_y - size.y), size), src]


## T049：天启篇新界面开着且列表超一页时少放一行，给翻页件腾地方（见 XListPager.rows_for）
func index_rows() -> int:
	if skin != null:
		return skin.list_rows()   # T364：新目录一屏 11 行
	return XListPager.rows_for(INDEX_ROWS, actor_count())


func list_rows() -> int:
	return XListPager.rows_for(LIST_ROWS, skill_list.size())


func _refresh() -> void:
	index_win.up_arrow = top > 0
	index_win.down_arrow = top + index_rows() < actor_count()
	list_win.up_arrow = skill_top > 0
	list_win.down_arrow = skill_top + list_rows() < skill_list.size()
	if index_pager != null:   # 有翻页件时它自己画页码，底边的下箭头不要
		index_pager.set_state(top, index_rows(), actor_count())
		index_win.down_arrow = index_win.down_arrow and not index_pager.visible
	if list_pager != null:
		list_pager.set_state(skill_top, list_rows(), skill_list.size())
		list_win.down_arrow = list_win.down_arrow and not list_pager.visible
	for w in [index_win, status_win, header_win, list_win]:
		w.refresh()
	if skin != null:
		skin.sync()


func _show_skills(on: bool) -> void:
	index_win.visible = not on
	status_win.visible = not on
	header_win.visible = on
	list_win.visible = on
	if not on:
		if HIDE_HELP_ON_RETURN or not help_card.visible:
			help_card.show_for({})
		else:
			help_card.canvas.visible = false


func select(i: int) -> void:
	if i == index:
		return
	index = i
	XSound.system(0)
	top = XMenu._scroll_to(index, top, index_rows())
	_select_actor()


func select_skill(i: int) -> void:
	if i == skill_index:
		return
	skill_index = i
	XSound.system(0)
	skill_top = XMenu._scroll_to(skill_index, skill_top, list_rows())
	_update_help()
	_refresh()


## Window_ActorBookSkillList.updateHelp：说明卡固定在 (545, 8)
func _update_help() -> void:
	if skin != null:   # T364：说明进右大牌的长说明卡（XSkinBookPage.sync）
		help_card.show_for({})
		return
	if skill_index < 0 or skill_index >= skill_list.size():
		help_card.show_for({})
		return
	var s: Dictionary = skill_list[skill_index].duplicate()
	s.note = RegEx.create_from_string("(?i)<HelpWidth:\\s*\\d+>").sub(str(s.get("note", "")), "", true)
	help_card.show_for(s, "skill", false)
	help_card.position = HELP_POS


## openActorSkillDetails：空槽蜂鸣；否则进详情（选第 0 项）
func ok() -> void:
	if mode != "index":
		return
	if actor_id() <= 0:
		XSound.system(3)
		return
	if XTianqiPlaceholders.book_silhouette(actor_id()):   # T706：剪影态不进技能详情
		XSound.system(3)
		return
	XSound.system(1)
	mode = "skills"
	skill_list = book_skills(actor_id(), false)
	skill_top = 0
	skill_index = 0 if not skill_list.is_empty() else -1
	_show_skills(true)
	_update_help()
	_refresh()


func cancel() -> void:
	XSound.system(2)
	if mode == "skills":
		mode = "index"
		_show_skills(false)
		_refresh()
	else:
		closed.emit()


func _move(d: int, wrap: bool) -> void:
	if mode == "index":
		select(XMenu._move(index, d, actor_count(), wrap))
	elif not skill_list.is_empty():
		select_skill(XMenu._move(skill_index, d, skill_list.size(), wrap))


## Window_Selectable.cursorPagedown/up
func _page(d: int) -> void:
	var n := actor_count() if mode == "index" else skill_list.size()
	var rows := index_rows() if mode == "index" else list_rows()
	var cur := index if mode == "index" else skill_index
	var t := top if mode == "index" else skill_top
	var max_top := maxi(0, n - rows)
	if d > 0 and t + rows < n:
		t = mini(t + rows, max_top)
		cur = mini(cur + rows, n - 1)
	elif d < 0 and t > 0:
		t = maxi(t - rows, 0)
		cur = maxi(cur - rows, 0)
	else:
		return
	if mode == "index":
		top = t
		select(cur)
	else:
		skill_top = t
		select_skill(cur)
	_refresh()


func _gui_input(event: InputEvent) -> void:
	if skin != null:
		return   # 新布局的点击由各组件自己接（XSkinBookPage）
	if not (event is InputEventMouseButton and event.pressed):
		return
	var p: Vector2 = event.position
	var rect := INDEX_RECT if mode == "index" else LIST_RECT
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			cancel()
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP:
			if rect.has_point(p):
				var d := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
				if mode == "index":
					top = clampi(top + d, 0, maxi(0, actor_count() - index_rows()))
				else:
					skill_top = clampi(skill_top + d, 0, maxi(0, skill_list.size() - list_rows()))
				_refresh()
		MOUSE_BUTTON_LEFT:
			if not rect.has_point(p):
				return
			var row := floori((p.y - rect.position.y - XMVWindow.PADDING) / LH)
			if mode == "index":
				var i := top + row
				if row >= 0 and row < index_rows() and i < actor_count():
					if i == index:
						ok()
					else:
						select(i)
			else:
				var i := skill_top + row
				if row >= 0 and row < list_rows() and i < skill_list.size():
					select_skill(i)


func _unhandled_input(event: InputEvent) -> void:
	if skin != null and skin.input(event):
		XKeyMap.handled(self)
		return
	if event.is_action_pressed("ui_cancel"):
		XKeyMap.handled(self)
		cancel()
	elif event.is_action_pressed("ui_accept"):
		XKeyMap.handled(self)
		ok()
	elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true):
		XKeyMap.handled(self)
		_move(1 if event.is_action_pressed("ui_down", true) else -1, not event.is_echo())
	elif event.is_action_pressed("ui_page_down") or event.is_action_pressed("ui_page_up"):
		XKeyMap.handled(self)
		_page(1 if event.is_action_pressed("ui_page_down") else -1)
