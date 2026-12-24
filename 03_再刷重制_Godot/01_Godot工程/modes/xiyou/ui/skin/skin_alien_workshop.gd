class_name XSkinAlienWorkshop
extends RefCounted
## 【cc·天启篇·未经审查】T367（T254 R8、卡 F）异化工坊套模板页：XAlienWorkshop 新界面在 T361（LAYOUT_V2）之上再补的几件，
## 开关 XAlienWorkshop.LAYOUT_V3（关＝回到 T361 的排法；新皮肤关、西游存档照旧走原版排法）。节点树（build／flatten／click）一行不改。
## - 页名白字（TEXT_HI，同别的模板页），不再旧金；
## - 会毁东西的操作走统一确认弹窗 XSkinConfirm（橙边、光标默认停在「取消」）：分解、取核（原来详情里嵌的确认框改成弹窗，
##   确认状态 confirming／confirming_core 照旧）、重抽（用掉异化石）、净化（词条找不回来）、刻到已有词条的装备上（旧词条被替换）；
## - 空列表：列表区正中一句 TEXT_3 的人话（19 号），右牌照旧放「如何获得」说明（旧页这几句玩家要看，不丢）；
## - 「异化核」「装备重铸」两页：原来的网页下拉框（刻到哪件／重铸哪件）换成左边一列可点的装备，右边牌子放这一节的其余内容；
##   没有可选装备时整页一句空状态。本页只用通用件（XSkinConfirm、XSkinButton、XUiSkin），不改它们。

const EMPTY_FS := 19
const LIST_W := 360.0


## 按钮要不要先弹确认（重抽、净化、刻到有词条的装备）；返回 XSkinConfirm.setup 的字典，空＝不用确认
static func ask_spec(text: String, item_name: String, engrave_replaces := false, target_name := "") -> Dictionary:
	if text.begins_with("使用1颗异化石重抽") or text.begins_with("重抽（"):
		return {"title": "重抽异化词条？", "body": "%s：耗异化石 1，新旧择一保留" % item_name,
			"buttons": ["重抽", "取消"], "danger": true}
	if text.begins_with("使用1颗异化石净化") or text.begins_with("净化"):
		return {"title": "净化「%s」？" % item_name, "body": "耗异化石 1，移除异化词条（不可恢复），返还部分能量、保留装备",
			"buttons": ["净化", "取消"], "danger": true}
	if (text.begins_with("刻上") or text.begins_with("刻印")) and engrave_replaces:
		return {"title": "刻印至「%s」？" % target_name, "body": "耗异化石 1，原异化词条不可恢复",
			"buttons": ["刻印", "取消"], "danger": true}
	return {}


## 详情里的确认框节点（alien-confirm：h3「确认分解 X」、p 后果、确认钮、取消钮）→ 弹窗字典；确认钮的回调另取
static func section_dialog(sec: Dictionary) -> Dictionary:
	var title := ""
	var body := ""
	var yes := ""
	for k in sec.get("children", []):
		match str(k.get("tag", "")):
			"h3":
				title = str(k.get("text", ""))
			"p":
				body = str(k.get("text", ""))
			"button":
				if yes == "" and str(k.get("text", "")) != "取消":
					yes = str(k.get("text", ""))
	if title.begins_with("确认"):
		title = title.substr(2) + "？"
	return {"title": title, "body": body, "buttons": [yes.trim_prefix("确认"), "取消"], "danger": true}


## 确认框节点里「确认…」那枚的回调
static func section_yes(sec: Dictionary) -> Callable:
	for k in sec.get("children", []):
		if str(k.get("tag", "")) == "button" and str(k.get("text", "")) != "取消" and k.has("on"):
			return k.on
	return Callable()


## 空状态：一句人话，19 号 TEXT_3，在给定区域里水平垂直居中
static func empty_label(text: String) -> Label:
	var l := Label.new()
	l.name = "SkinEmpty"
	l.text = text
	var ls := LabelSettings.new()
	ls.font = XUiSkin.font("body")
	ls.font_size = XUiSkin.fs(EMPTY_FS)
	ls.font_color = XUiSkin.TEXT_3
	ls.outline_size = XUiSkin.outline_size()
	ls.outline_color = XUiSkin.outline_color()
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 一节里的下拉框（label＋select）：返回 [label 节点, select 节点]，没有＝[]
static func find_select(sec: Dictionary) -> Array:
	for k in sec.get("children", []):
		if str(k.get("tag", "")) == "label":
			for c in k.get("children", []):
				if str(c.get("tag", "")) == "select":
					return [k, c]
	return []


## 左列表小标题（旧金 17 号，同模板页 list_title）
static func list_title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = XUiSkin.font("body")
	ls.font_size = XUiSkin.fs(XUiSkin.FS_AUX_MAX)
	ls.font_color = XUiSkin.GOLD
	ls.outline_size = XUiSkin.outline_size()
	ls.outline_color = XUiSkin.outline_color()
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 下拉框的选项换成一列按钮：当前值画红乙选中条，点一下＝pick.call(value)；名字超宽省略号
static func option_buttons(sel: Dictionary, pick: Callable) -> Array:
	var out := []
	for o in sel.get("options", []):
		var b := Button.new()
		b.text = XStatText.show(str(o.label))
		XSkinButton.apply(b, "", XUiSkin.FS_AUX_MAX)
		b.custom_minimum_size.y = 40
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if sel.get("value") != null and str(o.value) == str(sel.value):
			b.add_theme_stylebox_override("normal", XSkinButton.select())
			b.set_meta("current", true)
		var v = o.value
		b.pressed.connect(func(): pick.call(v))
		out.append(b)
	return out


## D515 风格的一行：左边两字名目（次要灰，固定宽），右边值（无冒号，调 T888 XStatText 上色）
static func kv_row(label: String, value: String, color: Color, label_w := 0.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var k := Label.new()
	k.text = label
	var kls := LabelSettings.new()
	kls.font = XUiSkin.font("body")
	kls.font_size = XUiSkin.fs(XUiSkin.FS_AUX_MAX)
	kls.font_color = XUiSkin.TEXT_3
	kls.outline_size = XUiSkin.outline_size()
	kls.outline_color = XUiSkin.outline_color()
	k.label_settings = kls
	k.autowrap_mode = TextServer.AUTOWRAP_OFF
	k.custom_minimum_size.x = label_w if label_w > 0.0 else float(XUiSkin.fs(44))
	k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	k.mouse_filter = Control.MOUSE_FILTER_PASS
	var v := XStatLabel.new()
	v.text = XStatText.show(value)
	var vls := LabelSettings.new()
	vls.font = XUiSkin.font("body")
	vls.font_size = XUiSkin.fs(XUiSkin.FS_AUX_MAX)
	vls.font_color = v.setup(XStatText.tint(label, color))
	vls.outline_size = XUiSkin.outline_size()
	vls.outline_color = XUiSkin.outline_color()
	vls.line_spacing = 4
	v.label_settings = vls
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(k)
	h.add_child(v)
	return h


## 面板内细分隔线
static func divider() -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 2)
	m.add_theme_constant_override("margin_bottom", 2)
	var line := ColorRect.new()
	line.color = Color(XUiSkin.LINE, 0.22)
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(line)
	return m
