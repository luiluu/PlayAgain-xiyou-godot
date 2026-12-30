class_name XOrbShop
extends Control
## 宝珠坊（主菜单「宝珠坊」→ CodexOrbs.open → Scene_CodexBindMenu；正式 installNativeOrbRuntime 的 home／identifyMenu／
## identifyDetail／buyMenu／dismantleMenu／dismantleDetail／guide／setGuide／returnsMenu／resultPage），每页一个 XChoiceWindow。
## 行文逐字照搬（参照 orb_shop_probe.cjs 的 pages，测试 tests/xiyou_orb_shop_ui）；说明按 48 个半角宽换行（全角算 2）。
## 规则在 XOrbs。打开时先领神秘珠暂存箱与暂存宝珠（领到暂存宝珠时提示）。
## T299 卡 K：天启篇新界面（XUiSkin.on() 且 XSkinMenuTreePage.ENABLED）时换成版型四层级菜单页（XSkinMenuTreePage）：不画环，首页即第 0 层菜单，
## 每进一层面包屑多一段；说明几行进右牌、选项进列表、结果页右牌旧金＋「知道了」、三种「确认…／取消」页走统一确认弹窗（分解是橙边、停在「取消」）。
## 每页的 {info, rows}（log）和回调一行不变；关着时 tree 为 null，旧页一行不变。

signal closed

var choice: XChoiceWindow
## T299 新界面（版型四）；关着时为 null
var tree: XSkinMenuTreePage
## 测试用：每次打开的页 {info, rows}
var log: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	choice = XChoiceWindow.new()
	add_child(choice)
	if XUiSkin.on() and XSkinMenuTreePage.ENABLED:
		tree = XSkinMenuTreePage.new("宝珠坊")
		tree.group_key = "workshop"   # 从主菜单「工坊」进：画页签条（T254 3.0，同卡 J；小A核 P2-4）
		add_child(tree)
	home()


func s() -> XState:
	return XState.current


func cfg() -> Dictionary:
	return XOrbs.config()


func notify(text: String) -> void:
	XToast.show_text(text, true)


func count(id: int) -> int:
	return s().item_count(id)


func name_of(id: int) -> String:
	return XOrbs.item_name(id)


static func pct(v: float) -> String:
	return str(roundi(v * 100.0)) + "%"


static func tier_text(to: int) -> String:
	return "顶" if to == 99 else str(to)


## choose：说明按 48 个半角宽换行后交给选择窗。o：新界面的摆法（XSkinMenuTreePage.open：crumb、result、confirm）
func choose(rows: Array, ok: Callable, cancel: Callable, lines := [], o := {}) -> void:
	var wrapped := wrap_info(lines)
	log.append({"info": wrapped, "rows": rows.map(func(r): return {"label": str(r.label), "enabled": r.get("enabled", true) != false})})
	if tree != null:
		_sync_left()
		tree.open(rows, ok, cancel, lines, o)   # 右牌按牌宽自动折行，不用 48 半角宽的折法
		return
	choice.open(rows, ok, cancel, wrapped)


## 新界面面包屑：宝珠坊 › …
static func crumb(parts := []) -> Dictionary:
	return {"crumb": ["宝珠坊"] + parts}


## 新界面左块（宝珠纹章＋首页那行小字）、右上货币（宝珠残片）
func _sync_left() -> void:
	var sealed := 0
	for b in cfg().bands:
		sealed += count(int(b.itemId))
	var bands: Array = cfg().bands
	tree.left_icon = int(XDB.rec("Items", int(bands[0].itemId)).get("iconIndex", 0)) if not bands.is_empty() else 0
	tree.left_lines = ["未鉴定 %d 枚" % sealed, "宝珠残片 %d" % count(int(cfg().fragment))]
	tree.currencies = [[name_of(int(cfg().fragment)), XSkinTemplatePage._group(count(int(cfg().fragment)))]]


static func wrap_info(lines: Array) -> Array:
	var out := []
	for t in lines:
		var line := ""
		var width := 0
		for ch in str(t):
			var units := 2 if ch.unicode_at(0) > 255 else 1
			if width + units > 48:
				out.append(line)
				line = ""
				width = 0
			line += ch
			width += units
		if line != "":
			out.append(line)
	return out


func close() -> void:
	closed.emit()


## amounts：1／5／10／最多，去重、不超过最多
static func amounts(mx: int) -> Array:
	var out := []
	for n in [1, 5, 10, mx]:
		if n > 0 and n <= mx and not out.any(func(r): return r.quantity == n):
			out.append({"quantity": n, "label": str(n)})
	return out


func desc(id: int) -> Array:
	var sp := XOrbs.spec(id)
	if not sp.is_empty():
		var f: Dictionary = cfg().families[int(sp.family)]
		var sets: Array = f.sets.map(func(i): return str(cfg().sets[int(i)].name))
		var out := ["定位：" + str(f.role) + "（镶" + str(f.get("slot", "武器宝珠")) + "孔）"]
		out.append_array(cfg().items[str(id)].effects)  # 天启篇读新表（T518）
		if not sets.is_empty():
			out.append(("所属共鸣：" if XTianqi.active(s()) else "套装组件：") + "、".join(sets))
		out.append("同一件装备同类新宝珠限 1 颗")
		return out
	var out := []
	var note := str(XDB.rec("Items", id).get("note", ""))
	for t in note.split("\n"):
		var m := RegEx.create_from_string("<pos=APs text=(.*?) size=").search(t)
		if m:
			var said := XTianqiTierDvup.line(m.get_string(1), note)  # T939
			if said != "" or m.get_string(1) == "":
				out.append(RegEx.create_from_string("\\\\c\\[\\d+\\]").sub(said, "", true))
	return out.slice(0, 5)


func inventory() -> Array:
	var ids: Array = s().items.keys().map(func(k): return int(k)).filter(func(id): return count(id) > 0 and XOrbs.refund(id) > 0)
	var tq := XTianqi.active(s()) and XTianqiOrbs.on(s())
	ids.sort_custom(func(a, b):
		var sa := int(not XOrbs.spec(a).is_empty())
		var sb := int(not XOrbs.spec(b).is_empty())
		if sa != sb:
			return sa > sb
		if tq:
			return XOrbs.sort_key(a, s()) < XOrbs.sort_key(b, s())
		return a < b)
	return ids


func result_page(result: Dictionary, back: Callable, path := []) -> void:
	if not result.ok:
		var fail_t := "未能完成" if XTianqi.active(s()) else "操作未完成"
		choose([{"label": "返回"}], func(_r): back.call(), func(): back.call(), [fail_t, result.reason], crumb(path + [fail_t]).merged({"result": true}))
		return
	var title := "鉴定完成：%d 枚神秘珠" % int(result.quantity) if result.kind == "identify" else ("兑换完成" if result.kind == "buy" else "分解完成")
	var tq := XTianqi.active(s())
	var outputs: Array = result.outputs.duplicate()
	if tq and XTianqiOrbs.on(s()):
		outputs.sort_custom(func(a, b): return XOrbs.sort_key(int(a.id), s()) < XOrbs.sort_key(int(b.id), s()))
	var rows: Array = outputs.map(func(x):
		var id := int(x.id)
		var row := {"id": id, "label": name_of(id) + " ×" + str(int(x.quantity))}
		var col := XOrbs.orb_name_color(id, s())
		if col.a > 0.0:
			row["color"] = col
		return row)
	rows.append({"label": "返回", "back": true})
	var sets_crumb := "共鸣图谱" if tq else "套装图谱"
	var result_opts := crumb(path + [title.get_slice("：", 0)]).merged({"result": true})
	if result.kind == "identify" and tq:
		result_opts["card_for"] = func(row: Dictionary) -> Dictionary:
			if row.get("back", false) or not row.has("id"):
				return {}
			var rec := XDB.rec("Items", int(row.id))
			if rec.is_empty():
				return {}
			var d := XSkinItemPage.card_data(rec, false)
			d["buttons"] = [{"text": "确定", "primary": true}]
			return d
	choose(rows, func(row):
		if row.get("back", false):
			back.call()
			return
		var disp := XOrbs.plain_name(int(row.id), s()) if tq else name_of(int(row.id))
		var lines := [disp]
		lines.append_array(desc(int(row.id)) if not XOrbs.spec(int(row.id)).is_empty() else ["可在原有核心宝珠商店兑换使用"])
		choose([{"label": "返回结果"}], func(_r): result_page(result, back, path), func(): result_page(result, back, path), lines,
			crumb(path + [title.get_slice("：", 0), disp])),
		back, [title], result_opts)


func identify_menu() -> void:
	var rows := []
	for b in cfg().bands:
		if count(int(b.itemId)) > 0:
			rows.append({"id": int(b.itemId), "label": name_of(int(b.itemId)) + " ×" + str(count(int(b.itemId)))})
	if rows.is_empty():
		rows.append({"label": "尚无未鉴定神秘珠", "empty": true})
	choose(rows, func(row):
		if row.get("empty", false):
			home()
		else:
			identify_detail(int(row.id)),
		home, ["鉴定神秘珠", ("副本首领胜利后概率掉落；鉴定必得新宝珠（%d 类等概率，楼层决定品阶）" % cfg().families.size()) if no_legacy()
			else "副本首领每场胜利" + pct(float(cfg().dropRate)) + "掉落；一半鉴定为原作宝珠，一半为新宝珠（楼层决定阶位）"], crumb(["鉴定神秘珠"]))


## 天启篇（T518）：原作宝珠不再产出（legacyShare 0），说明按新宝珠类数写，不提原作宝珠；西游档原样
func no_legacy() -> bool:
	return XOrbs.legacy_share() <= 0.0


func identify_detail(id: int) -> void:
	var q := XOrbs.max_identify(s(), id)
	var rows := amounts(q).map(func(r): r.label = "鉴定 %d 枚" % int(r.quantity); return r)
	if rows.is_empty():
		rows.append({"label": "背包空间不足，请先分解宝珠", "enabled": false})
	rows.append({"label": "返回", "back": true})
	var b := XOrbs.seal(id)
	var info := [name_of(id), "持有 %d 枚" % count(id), "新宝珠%d类等概率，品阶：" % cfg().families.size()] if no_legacy() else [name_of(id), "持有 %d 枚" % count(id),
		"原作宝珠 %s%%（%s档 %d种等概率）" % [_num(XOrbs.legacy_share()), XOrbs.LEGACY_TIER_NAME.get(str(b.get("legacy", "")), ""), XOrbs.legacy_pool(b).size()],
		"新宝珠 %s%%（16类等概率），阶位：" % _num(100.0 - XOrbs.legacy_share())]
	info.append_array(XOrbs.probabilities(id))
	choose(rows, func(row):
		if row.get("back", false):
			identify_menu()
			return
		var check := XOrbs.quote_identify(s(), id, int(row.quantity))
		if not check.ok:
			result_page(check, identify_menu, ["鉴定神秘珠", name_of(id)])
			return
		var lines := [name_of(id), "消耗神秘珠，随机获得等量宝珠" if no_legacy() else "消耗神秘珠，随机获得等量宝珠；不另收鉴定费用"]
		lines.append_array(XOrbs.probabilities(id))
		choose([{"label": "确认鉴定 %d 枚" % int(row.quantity), "confirm": true}, {"label": "取消"}], func(r):
			if r.get("confirm", false):
				result_page(XOrbs.identify(s(), id, int(row.quantity)), identify_menu, ["鉴定神秘珠", name_of(id)])
			else:
				identify_detail(id),
			func(): identify_detail(id), lines, crumb(["鉴定神秘珠", name_of(id)]).merged({"confirm": {}})),
		identify_menu, info, crumb(["鉴定神秘珠", name_of(id)]))


## JS 数字转字符串（整数不带小数点）
static func _num(v: float) -> String:
	return str(int(v)) if floorf(v) == v else str(v)


func buy_menu() -> void:
	var b := XOrbs.progress_band(s())
	var p := XOrbs.pearl_price(b) if not b.is_empty() else 0
	var have := count(int(cfg().fragment))
	var mx := mini(floori(float(have) / p), XOrbs.free_space(s(), int(b.itemId)) if not b.is_empty() else 0) if p > 0 else 0
	var rows := amounts(mx).map(func(r): r.label = "兑换 %d 枚（%d 残片）" % [int(r.quantity), int(r.quantity) * p]; return r)
	if rows.is_empty():
		rows.append({"label": "残片不足（每枚 %d）" % p, "empty": true})
	rows.append({"label": "返回", "back": true})
	var where := ("%d～%s层" % [int(b.from), tier_text(int(b.to))]) if not b.is_empty() else "—"
	choose(rows, func(row):
		if row.get("back", false) or row.get("empty", false):
			home()
			return
		choose([{"label": "确认兑换 %d 枚" % int(row.quantity), "confirm": true}, {"label": "取消"}], func(r):
			if r.get("confirm", false):
				result_page(XOrbs.buy_pearl(s(), int(row.quantity)), buy_menu, ["残片换神秘珠"])
			else:
				buy_menu(),
			buy_menu, [name_of(int(b.itemId)), "消耗 %d 宝珠残片" % (int(row.quantity) * p)], crumb(["残片换神秘珠"]).merged({"confirm": {}})),
		home, ["残片换神秘珠", "按当前进度（" + where + "）：" + (name_of(int(b.itemId)) if not b.is_empty() else "—") + " 每枚 %d 残片" % p,
			"持有 %d 残片；残片来自副本首领奖励与分解宝珠" % have], crumb(["残片换神秘珠"]))


func dismantle_menu() -> void:
	var tq := XTianqi.active(s())
	var rows: Array = inventory().map(func(id):
		var r := {"id": id, "label": name_of(id) + " ×" + str(count(id))}
		var col := XOrbs.orb_name_color(id, s()) if tq else Color(0, 0, 0, 0)
		if col.a > 0.0:
			r["color"] = col
		return r)
	if rows.is_empty():
		rows.append({"label": "无可分解宝珠" if tq else "尚无可分解的背包宝珠", "empty": true})
	choose(rows, func(row):
		if row.get("empty", false):
			home()
		else:
			dismantle_detail(int(row.id)),
		home, ["分解宝珠", "仅限背包宝珠，镶嵌中的须先卸下" if tq else "只处理背包宝珠；镶嵌中的宝珠请先卸下"], crumb(["分解宝珠"]))


func dismantle_detail(id: int) -> void:
	var n := XOrbs.refund(id)
	var mx := mini(count(id), floori(float(XOrbs.free_space(s(), int(cfg().fragment))) / n))
	var rows := amounts(mx).map(func(r): r.label = "分解 %d 颗 → %d 残片" % [int(r.quantity), int(r.quantity) * n]; return r)
	rows.append({"label": "返回", "back": true})
	var tq := XTianqi.active(s())
	var disp := XOrbs.plain_name(id, s()) if tq else name_of(id)
	var info := [disp]
	info.append_array(desc(id))
	info.append("每颗分解得 %d 宝珠残片" % n)
	choose(rows, func(row):
		if row.get("back", false):
			dismantle_menu()
			return
		var q := int(row.quantity)
		choose([{"label": "确认分解 %d 颗" % q, "confirm": true}, {"label": "取消"}], func(r):
			if r.get("confirm", false):
				result_page(XOrbs.dismantle(s(), id, q), dismantle_menu, ["分解宝珠", disp])
			else:
				dismantle_detail(id),
			func(): dismantle_detail(id), [disp, ("分解 %d 颗 → 宝珠残片 +%d，不可恢复" % [q, n * q]) if tq else ("分解后宝珠消失，获得 %d 宝珠残片" % (n * q))],
			crumb(["分解宝珠", disp]).merged({"confirm": {"danger": true}})),
		dismantle_menu, info, crumb(["分解宝珠", disp]))


func guide() -> void:
	var rows: Array = cfg().bands.map(func(b): return {"id": int(b.itemId), "label": "%d～%s层：%s" % [int(b.from), tier_text(int(b.to)), name_of(int(b.itemId))]})
	choose(rows, func(row):
		var b := XOrbs.seal(int(row.id))
		var lines := [name_of(int(row.id)), "新宝珠品阶：" if no_legacy() else "新宝珠阶位："]
		lines.append_array(XOrbs.probabilities(int(row.id)))
		if no_legacy():
			lines.append("新宝珠%d类等概率（本模式不产出原作宝珠）" % cfg().families.size())
		else:
			lines.append_array(["新宝珠16类等概率；另有%s%%鉴定为原作宝珠（%s档 %d种）" % [_num(XOrbs.legacy_share()), XOrbs.LEGACY_TIER_NAME.get(str(b.get("legacy", "")), ""), XOrbs.legacy_pool(b).size()],
				"原作宝珠：1～12层弱档，13～18层中档，19层起强档"])
		choose([{"label": "返回分布表"}], func(_r): guide(), guide, lines, crumb(["楼层与品质分布", name_of(int(row.id))])),
		home, ["神秘珠掉落与鉴定", "副本首领胜利后概率掉落（每场限 1 枚）" if no_legacy() else "副本首领胜利后每场独立" + pct(float(cfg().dropRate)) + "，最多1枚", "不受掉宝率、熟练度或洪荒诅咒影响" if no_legacy() else "不受掉率、熟练度或洪荒诅咒倍率影响", "高层封印保留到鉴定时；未鉴定不能镶嵌"],
		crumb(["楼层与品质分布"]))


func set_guide() -> void:
	var tq := XTianqi.active(s())
	var sets_crumb := "共鸣图谱" if tq else "套装图谱"
	var party_label := "查看当前队伍此共鸣" if tq else "查看当前队伍此套装"
	var back_label := "返回共鸣列表" if tq else "返回套装列表"
	var fams: Array = cfg().families
	var tq_sets := XTianqiOrbSets.on(s())
	var no_dmg := XOrbs.tianqi_set_dmg_disabled(s())
	var rows := []
	for i in range(cfg().sets.size()):
		var st: Dictionary = cfg().sets[i]
		rows.append({"index": i, "label": str(st.name) + "：" + "／".join(st.families.map(func(f): return str(fams[int(f)].name)))})
	var list_opts := crumb([sets_crumb])
	if tq_sets:
		list_opts["card_for"] = func(_row: Dictionary) -> Dictionary:
			return {"title": "共鸣图谱", "sections": [{"title": "说明", "kv_rows": [
				{"label": "生效", "text": "每人限生效 1 组共鸣（件数＞品阶＞图谱顺序）"},
				{"label": "其他", "text": "水、风两族暂不归属共鸣"},
			]}]}
	choose(rows, func(row):
		var st: Dictionary = cfg().sets[int(row.index)]
		var g: Dictionary = cfg().general
		var fam_names: Array = st.families.map(func(f): return str(fams[int(f)].name))
		var detail_lines: Array = []
		var detail_opts := crumb([sets_crumb, str(st.name)])
		if tq_sets:
			detail_lines = XTianqiOrbSets.shop_detail_lines(int(row.index), fam_names)
			var kv := XTianqiOrbSets.shop_detail_kv(int(row.index), fam_names)
			detail_opts["card_for"] = func(_r: Dictionary) -> Dictionary:
				return {"title": "宝珠共鸣：" + str(st.name), "sections": [{"title": "说明", "kv_rows": kv}]}
		elif no_dmg:
			detail_lines = [("宝珠共鸣：" if tq else "宝珠套装：") + str(st.name), "组件：" + "／".join(fam_names),
				"全身镶嵌其中 2 种或 3 种，激活共鸣" if tq else "全身镶嵌其中 2 种或 3 种，激活套装",
				"共鸣暂未生效",
				"单颗宝珠加成照常生效"]
		else:
			detail_lines = [("宝珠共鸣：" if tq else "宝珠套装：") + str(st.name), "组件：" + "／".join(fam_names),
				"全身装备（武器＋防具）集齐任意2种／全部3种组件触发，按最低阶位", "数值依次对应" + "／".join(cfg().tiers),
				"2件：全部伤害 ×(1＋" + "／".join(g.two.map(func(v): return _num(float(v)))) + "%)",
				"3件：全部伤害 ×(1＋" + "／".join(g.three.map(func(v): return _num(float(v)))) + "%)", "多个共鸣只取最高一组" if tq else "多个套装只取最高一套", "普通加成照常生效"]
		choose([{"label": party_label, "key": "party"}, {"label": back_label, "key": "back"}], func(r):
			if r.key == "back":
				set_guide()
				return
			var lines := [str(st.name) + " · 当前配装"]
			var members := s().members()
			for m in members.slice(0, 10):
				var hit := {}
				for x in XOrbs.active_sets(m.equips):
					if int(x.index) == int(row.index):
						hit = x
						break
				var status := "未生效"
				if not hit.is_empty():
					if tq_sets:
						var chosen := XTianqiOrbSets.active_of(m, s())
						if not chosen.is_empty() and int(chosen.index) == int(row.index):
							status = "%d 件 %s（当前生效：%s）" % [int(chosen.pieces), str(chosen.tier), str(chosen.effect)]
						elif not chosen.is_empty():
							status = "%d 件 %s（未生效，当前生效：%s %d 件 %s）" % [int(hit.pieces), cfg().tiers[int(hit.rank) - 1], str(chosen.name), int(chosen.pieces), str(chosen.tier)]
						else:
							status = "%d 件 %s" % [int(hit.pieces), cfg().tiers[int(hit.rank) - 1]]
					elif no_dmg:
						status = "%d 件 %s（共鸣效果重做中）" % [int(hit.pieces), cfg().tiers[int(hit.rank) - 1]]
					else:
						status = "%d 件 %s，全部伤害×%.2f" % [int(hit.pieces), cfg().tiers[int(hit.rank) - 1], 1.0 + float(hit.general) / 100.0]
				lines.append(m.display_name() + "：" + status)
			choose([{"label": back_label}], func(_r): set_guide(), set_guide, lines, crumb([sets_crumb, str(st.name), "当前配装"])),
			set_guide, detail_lines,
			detail_opts),
		home, (["共鸣图谱", "每人限生效 1 组共鸣（件数＞品阶＞图谱顺序）", "水、风两族暂不归属共鸣"] if tq_sets
			else (["共鸣图谱" if tq else "套装图谱", "共鸣暂未生效；单颗宝珠加成照常生效"] if no_dmg
			else ["共鸣图谱" if tq else "套装图谱", "全部伤害加成，镶嵌后实时生效"])), list_opts)


func returns_menu() -> void:
	var gained := XOrbs.claim_returns(s())
	var box: Dictionary = s().orb_state.returns
	var rows := [{"label": "再次领取", "key": "claim"}]
	var tq := XTianqi.active(s())
	var keys := box.keys()
	if XTianqiOrbs.on(s()):
		keys.sort_custom(func(a, b): return XOrbs.sort_key(XOrbs._return_id(str(a)), s()) < XOrbs.sort_key(XOrbs._return_id(str(b)), s()))
	for k in keys:
		var id := XOrbs._return_id(str(k))
		var row := {"label": (name_of(id) if id > 0 else "待领取宝珠") + " ×" + str(int(box[k])), "key": "gem", "token": str(k)}
		if tq and id > 0:
			var col := XOrbs.orb_name_color(id, s())
			if col.a > 0.0:
				row["color"] = col
		rows.append(row)
	rows.append({"label": "返回宝珠坊", "key": "back"})
	var status := "已领取 %d 颗" % gained if gained else ("背包仍满时，宝珠继续保留" if XOrbs.pending_returns(s()) else "已全部领取")
	choose(rows, func(row):
		if row.key == "back":
			home()
			return
		if row.key == "claim":
			returns_menu()
			return
		var id := XOrbs._return_id(str(row.token))
		var disp := (XOrbs.plain_name(id, s()) if tq else name_of(id)) if id > 0 else "待领取宝珠"
		var room := XOrbs.free_space(s(), id) if id > 0 else 0
		choose([{"label": "领取此种", "claim": true}, {"label": "返回暂存列表"}], func(r):
			if r.get("claim", false):
				var n := XOrbs.claim_return(s(), str(row.token))
				notify("已领取 %d 颗" % n if n else "背包仍满，宝珠继续保留")
			returns_menu(),
			returns_menu, [disp, "暂存 %d 颗；可入背包 %d 颗" % [int(box.get(row.token, 0)), room]],
			crumb(["暂存宝珠", disp])),
		home, ["暂存宝珠", status, "清出背包空间后领取，暂存随存档保留" if XTianqi.active(s()) else "腾出对应宝珠的背包空间后，再次领取；暂存记录随存档保存"], crumb(["暂存宝珠"]))


func home() -> void:
	XOrbs.claim_drops(s())
	var gained := XOrbs.claim_returns(s())
	var pending := XOrbs.pending_returns(s())
	if gained:
		notify("暂存宝珠已领取 %d 颗" % gained)
	var rows := [{"label": "鉴定神秘珠", "key": "identify"}, {"label": "残片换神秘珠", "key": "buy"}, {"label": "分解宝珠", "key": "dismantle"}]
	if pending:
		rows.append({"label": "领取暂存宝珠（%d 颗）" % pending, "key": "returns"})
	var tq := XTianqi.active(s())
	rows.append_array([{"label": "楼层与品质分布", "key": "guide"}, {"label": "共鸣图谱与当前配装" if tq else "套装图谱与当前配装", "key": "sets"}, {"label": "返回", "key": "back"}])
	var sealed := 0
	for b in cfg().bands:
		sealed += count(int(b.itemId))
	var armor_names := "、".join(XOrbs.armor_family_names(cfg()))
	var cap_line := "%s镶防具孔；全身同类、同项属性各仅计最高 3 颗" % armor_names if no_legacy() and XTianqiOrbs.ATTR_CAP \
		else "%s镶防具孔；全身同类只算最高3颗" % armor_names
	var home_opts := crumb()
	if tq:
		var cap_kv := "单件同族限 1 颗；全身同族、同项属性各只算最高 3 颗" if no_legacy() and XTianqiOrbs.ATTR_CAP \
			else "单件同族限 1 颗；全身同族只算最高 3 颗"
		var home_kv := [
			{"label": "库存", "text": "未鉴定 %d 枚，宝珠残片 %d" % [sealed, count(int(cfg().fragment))]},
			{"label": "武器", "text": "武器、副手、神武为武器孔（0～3）"},
			{"label": "防具", "text": "其余防具为防具孔（0～2），仅镶%s" % armor_names},
			{"label": "上限", "text": cap_kv},
		]
		home_opts["card_for"] = func(_r: Dictionary) -> Dictionary:
			return {"title": "宝珠坊", "sections": [{"title": "说明", "kv_rows": home_kv}]}
	choose(rows, _home_pick, close, ["宝珠坊", "未鉴定 %d 枚　宝珠残片 %d" % [sealed, count(int(cfg().fragment))],
			"武器、副手、神武为武器孔（0～3），其余防具孔（0～2）", cap_line], home_opts)


func _home_pick(row: Dictionary) -> void:
	match str(row.key):
		"identify": identify_menu()
		"buy": buy_menu()
		"dismantle": dismantle_menu()
		"guide": guide()
		"sets": set_guide()
		"returns": returns_menu()
		_: close()
