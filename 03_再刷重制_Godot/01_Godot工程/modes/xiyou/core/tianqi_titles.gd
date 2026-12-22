class_name XTianqiTitles
extends RefCounted
## 【小A·T845·未经审查】启封（天启篇）称号系统（养成线重做方案 v0.3 第 6 节，Kyo 11-14 已定）：
## - 全部纯展示、零数值加成，跨存档共用（全局配置 ConfigManager.DesignationN，即 XConfig.designations()）。
## - 西游档零改动：非天启篇存档（not XTianqi.active）不列、不触发、不改存档页和名牌显示；
##   发行构建里另看 XTianqi.RELEASE_OPEN（关闭时整套隐藏，不露出启封内容）。
## - 编号 71～95（避开原版 1～30、kyo 专属 31、庆典 41～47、洪荒 51～53、圣诞 61～64）：
##   - 71～90：四条线 × 五档难度通关称号（共 20 个，草案叫法「已清除异化·<线名>线〔<档名>〕」）；
##     四条线证道通关（75／80／85／90）带专属「天启证道」圣金炽辉流光与暖金呼吸光晕，最显眼。
##   - 91：全弱者通关（负归无名，Kyo 12-22 定名 D483）——36 层决战全弱者通关解锁（原 XTianqiWeakClear.reward 空位）。
##   - 92：七卷之主——出战的 4 人学齐七卷号卷（开战时的 XTianqiTrumpet.chorus，或地图补发）解锁。
##   - 93：七印集齐（印灵）——七印套装全部七套（42 件，XConfig.tianqi_qiyin_parts）揭齐解锁。
##   - 94：五件七印神器集齐（神兵归）——五件七印神器全部入手（单档或跨存档累计 XConfig.tianqi_artifacts）解锁。
##   - 95：骑士无伤（小小骑士，可笑可笑）——36 层四骑士本体战获胜且全程没被骑士打掉血、无人阵亡解锁
##     （中毒、灼烧这类持续掉血算受伤；自己技能扣的血不算，D484）。
## - 91～95 达成时进 _pending，回到地图空闲时弹对话框（XMapScene._show_pending_titles），只弹一次。
## - 回退开关 ENABLED＝false：启封称号不列、不解锁、不流光，存档列表与选线画面不额外显示佩戴称号（全局已解锁记录留着不删）。

static var ENABLED := true

## 四线与五档顺序（固定编号，勿改顺序）
const LINE_ORDER := ["war", "famine", "plague", "death"]
const DIFF_ORDER := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const LINE_NAMES := {"war": "战争", "famine": "饥荒", "plague": "瘟疫", "death": "死亡"}
const DIFF_NAMES := {"xunchang": "寻常", "jianxian": "艰险", "jiusi": "九死", "lianyu": "炼狱", "zhengdao": "证道"}

const CLEAR_BASE := 71  # 71～90：line_idx * 5 + diff_idx
const TITLE_WEAK_CLEAR := 91
const TITLE_TRUMPET_CHORUS := 92
const TITLE_QIYIN_ALL_SETS := 93
const TITLE_QIYIN_ALL_ARTIFACTS := 94
const TITLE_KNIGHT_NO_DAMAGE := 95

## 证道通关专属流光样式（最显眼：白金→煌金→赤金流动＋扫光＋暖金呼吸光晕）
const FLOW_ZHENGDAO := "tianqi_zhengdao"

## 五档通关称号基色（每档区分清晰，证道用圣金并挂专属流光）
const DIFF_COLORS := {
	"xunchang": "#cfd9e8",
	"jianxian": "#8bd3ff",
	"jiusi": "#c792ff",
	"lianyu": "#ff7a45",
	"zhengdao": "#ffe17d",
}

## 图标（全部复用 XUI.icon_texture 已有的现成图：骑士徽记 310800～310803、七印小图 310602／310302／310300／310200／310701）
const LINE_BADGE_ICONS := {"death": 310800, "war": 310801, "famine": 310802, "plague": 310803}
const ICON_WEAK_CLEAR := 310602
const ICON_TRUMPET_CHORUS := 310302
const ICON_QIYIN_ALL_SETS := 310300
const ICON_QIYIN_ALL_ARTIFACTS := 310200
const ICON_KNIGHT_NO_DAMAGE := 310701

## 玩家可见文字（91～95 名字 Kyo 12-22 定，D483）
const CHALLENGE_DEFS := [
	{"id": TITLE_WEAK_CLEAR, "name": "负归无名", "icon": ICON_WEAK_CLEAR, "color": "#7ae6c4", "cond": "以全弱者阵容通关 36 层骑士决战"},
	{"id": TITLE_TRUMPET_CHORUS, "name": "七卷之主", "icon": ICON_TRUMPET_CHORUS, "color": "#ffd269", "cond": "出战的 4 人学齐全部七卷号卷"},
	{"id": TITLE_QIYIN_ALL_SETS, "name": "印灵", "icon": ICON_QIYIN_ALL_SETS, "color": "#d29aff", "cond": "七印七套套装全部揭齐"},
	{"id": TITLE_QIYIN_ALL_ARTIFACTS, "name": "神兵归", "icon": ICON_QIYIN_ALL_ARTIFACTS, "color": "#ff785a", "cond": "集齐全部五件七印神器"},
	{"id": TITLE_KNIGHT_NO_DAMAGE, "name": "小小骑士，可笑可笑", "icon": ICON_KNIGHT_NO_DAMAGE, "color": "#6ee7ff",
		"cond": "击败 36 层四骑士本体，全程没被骑士打掉血（中毒、灼烧等持续掉血也算；自己技能扣血不算）"},
]
## 95 号名字长，左列表小标放不下（超宽的小标整枚不画），用短写；右牌照旧显示全名
const LIST_TAG_SHORT := {"小小骑士，可笑可笑": "可笑可笑"}

const TOAST_PREFIX := "获得称号："
const SAVE_LABEL := "称号"
const SAVE_TAG_ZHENGDAO := "证道"


## 存档左列表的紧凑称号小标（确保在 392 宽列表中完整显示、不被截断）：
## - 通关称号返回「<线简字>·<档名>」（如「战·证道」「饥·炼狱」）；
## - 挑战称号原样返回；95 号用短写「可笑可笑」；其他长称号取前 4 字＋「…」。
static func list_tag_text(dg: Dictionary) -> String:
	var n := str(dg.get("name", "")).strip_edges()
	if n == "":
		return ""
	for line in LINE_ORDER:
		var lname := str(LINE_NAMES[line])
		var short_l := lname.substr(0, 1)
		for diff in DIFF_ORDER:
			var dname := str(DIFF_NAMES[diff])
			if n == "已清除异化·%s线〔%s〕" % [lname, dname]:
				return "%s·%s" % [short_l, dname]
	if LIST_TAG_SHORT.has(n):
		return str(LIST_TAG_SHORT[n])
	return n if n.length() <= 5 else (n.substr(0, 4) + "…")

static var _cache_all: Array = []
static var _zhengdao_names: Dictionary = {}
## 91～95 刚达成、还没弹提示的称号名（战斗里达成的回地图再弹）
static var _pending: Array = []


## 是否启用：开关开着、是天启篇存档，且开发版或发行已开放（西游档恒 false）
static func on(s = null) -> bool:
	var st = s if s != null else XState.current
	return ENABLED and st != null and XTianqi.active(st) and (XTianqi.RELEASE_OPEN or not ReleaseEntry.is_release())


## 存档字典是不是可用的天启篇存档（存档页读文件字典时用，不依赖 XState.current）
static func save_on(d) -> bool:
	return ENABLED and d is Dictionary and XSave._is_tianqi_data(d) and (XTianqi.RELEASE_OPEN or not ReleaseEntry.is_release())


## 四线 × 五档通关称号的编号（非法返回 0）
static func clear_title_id(line: String, diff: String) -> int:
	var li := LINE_ORDER.find(line)
	var di := DIFF_ORDER.find(diff)
	if li < 0 or di < 0:
		return 0
	return CLEAR_BASE + li * DIFF_ORDER.size() + di


## 全部 25 个启封称号定义 [{id, name, icon, color, flow?, kind, line?, diff?}]
static func all_defs() -> Array:
	if not _cache_all.is_empty():
		return _cache_all
	var out := []
	_zhengdao_names = {}
	for line in LINE_ORDER:
		var lname := str(LINE_NAMES.get(line, line))
		var icon := int(LINE_BADGE_ICONS.get(line, 310801))
		for diff in DIFF_ORDER:
			var dname := str(DIFF_NAMES.get(diff, diff))
			var id := clear_title_id(line, diff)
			var tname := "已清除异化·%s线〔%s〕" % [lname, dname]
			var row := {
				"id": id,
				"name": tname,
				"icon": icon,
				"color": str(DIFF_COLORS.get(diff, "#ffffff")),
				"kind": "clear",
				"line": line,
				"diff": diff,
			}
			if diff == "zhengdao":
				row["flow"] = FLOW_ZHENGDAO
				_zhengdao_names[tname] = true
			out.append(row)
	for c in CHALLENGE_DEFS:
		var row: Dictionary = (c as Dictionary).duplicate()
		row["kind"] = "challenge"
		out.append(row)
	_cache_all = out
	return _cache_all


static func title_def(id: int) -> Dictionary:
	for d in all_defs():
		if int(d.id) == id:
			return d
	return {}


static func is_tianqi_title(id: int) -> bool:
	return id >= CLEAR_BASE and id <= TITLE_KNIGHT_NO_DAMAGE


## 并入 XDesignation.table()：只在天启篇存档（且开着）才列，西游档返回 []（零改动）
static func table_rows(s = null) -> Array:
	if not on(s):
		return []
	var out := []
	for d in all_defs():
		out.append({"id": int(d.id), "name": str(d.name), "icon": int(d.icon), "color": str(d.color)})
	return out


## 幂等解锁一条启封称号（仅当开关与天启档有效、且未解锁过才写入全局配置）。返回是否新解锁。
static func unlock(id: int, s = null) -> bool:
	if not on(s) or not is_tianqi_title(id):
		return false
	if XDesignation.unlocked(id):
		return false
	XDesignation.unlock(id)
	return true


# ---- 达成提示（91～95） ----

static func pending(d_name: String) -> bool:
	return _pending.has(d_name)


static func clear_pending() -> void:
	_pending.clear()


## 取走待弹的称号名（只在天启篇存档给，西游档拿不到、也不清）
static func take_pending(s: XState) -> Array:
	if _pending.is_empty() or not on(s):
		return []
	var out := _pending.duplicate()
	_pending.clear()
	return out


## 解锁一条挑战称号：新解锁才返回称号名并排进待弹提示
static func _grant(id: int, s) -> String:
	if not unlock(id, s):
		return ""
	var n := str(title_def(id).get("name", ""))
	_pending.append(n)
	return n


# ---- 条件触发入口（达成即得、不重复发） ----

## 1. 四线 × 五档通关（XTianqiLine.run_final 赢下 36 层骑士时调用）；返回新解锁称号名（没新解为空串）
static func on_line_clear(s: XState, line := "", diff := "") -> String:
	if not on(s):
		return ""
	var ln := line if line != "" else XTianqi.line_of(s)
	var df := diff if diff != "" else str(s.flags.tianqi.get("difficulty", ""))
	var id := clear_title_id(ln, df)
	if id <= 0 or not unlock(id, s):
		return ""
	return str(title_def(id).get("name", ""))


## 2. 全弱者通关（XTianqiWeakClear.reward 调用）；返回新解锁称号名
static func on_weak_clear(s: XState) -> String:
	if not on(s):
		return ""
	return _grant(TITLE_WEAK_CLEAR, s)


## 3. 七号齐鸣（XTianqiTrumpet.start 触发 chorus 时调用）；返回新解锁称号名
static func on_trumpet_chorus(s: XState) -> String:
	if not on(s):
		return ""
	return _grant(TITLE_TRUMPET_CHORUS, s)


## 4. 七印集齐（七印七套全部揭齐，XTianqiQiyinLook.note 调用）；返回新解锁称号名
static func on_qiyin_look_updated(s = null) -> String:
	var st = s if s != null else XState.current
	if not on(st):
		return ""
	if XTianqiQiyinLook.unlocked_list().size() < XTianqiQiyinArt.SEALS.size():
		return ""
	return _grant(TITLE_QIYIN_ALL_SETS, st)


## 5. 五件七印神器集齐（记入全局神器图鉴，单档或跨档累计满五件即得）；返回新解锁称号名
static func on_artifact_gained(s: XState, key := "") -> String:
	if not on(s):
		return ""
	var valid_keys := XTianqiQiyinDrop.artifact_keys()
	if valid_keys.is_empty():
		return ""
	if key != "" and valid_keys.has(key):
		XConfig.tianqi_artifact_mark(key)
	for k in XTianqiQiyin.owned_artifacts(s):
		if valid_keys.has(str(k)):
			XConfig.tianqi_artifact_mark(str(k))
	var global_owned := XConfig.tianqi_artifacts()
	for req in valid_keys:
		if not global_owned.has(str(req)):
			return ""
	return _grant(TITLE_QIYIN_ALL_ARTIFACTS, s)


## 6. 骑士无伤（36 层四骑士本体战胜利且全程无实际生命损失／阵亡）；返回新解锁称号名
static func on_knight_no_damage(s: XState) -> String:
	if not on(s):
		return ""
	return _grant(TITLE_KNIGHT_NO_DAMAGE, s)


## 地图空闲补发（XMapScene 每 30 帧一次，兼容已通关／已凑齐的老天启档）：返回本次新解锁的称号名数组
static func check_idle(s: XState) -> Array:
	if not on(s):
		return []
	var gained := []
	# 1) 本档通关标记（flags.tianqi.reincarnate / summit.cleared / <line>.cleared）
	var line := XTianqi.line_of(s)
	if line != "":
		var cleared := bool(s.flags.tianqi.get("reincarnate", false))
		var lp = XTianqiSave.peek(s, line)
		if lp is Dictionary and bool(lp.get("cleared", false)):
			cleared = true
		var sm = XTianqiSave.peek(s, "summit")
		if sm is Dictionary and bool(sm.get("cleared", false)):
			cleared = true
		if cleared:
			var n := on_line_clear(s, line)
			if n != "":
				gained.append(n)
	# 2) 全弱者通关资格
	var wc = XTianqiSave.peek(s, XTianqiWeakClear.FLAG)
	if wc is Dictionary and not wc.is_empty():
		var n2 := on_weak_clear(s)
		if n2 != "":
			gained.append(n2)
	# 3) 七号齐鸣：当前出战前 4 人已学齐全部 7 卷号卷
	if XTianqiTrumpet.on(s) and not XDesignation.unlocked(TITLE_TRUMPET_CHORUS):
		var scrolls := XTianqiTrumpet.scrolls()
		if not scrolls.is_empty():
			var got_scrolls := {}
			var members := s.battle_members()
			for i in mini(XTianqi.FIGHTERS, members.size()):
				for num in XTianqiTrumpet.learned(members[i]):
					got_scrolls[num] = true
			if got_scrolls.size() >= scrolls.size():
				var n3 := on_trumpet_chorus(s)
				if n3 != "":
					gained.append(n3)
	# 4) 七印集齐
	if not XDesignation.unlocked(TITLE_QIYIN_ALL_SETS):
		var n4 := on_qiyin_look_updated(s)
		if n4 != "":
			gained.append(n4)
	# 5) 五件七印神器集齐
	if not XDesignation.unlocked(TITLE_QIYIN_ALL_ARTIFACTS):
		var qy = XTianqiSave.peek(s, "qiyin")
		if (qy is Dictionary and not qy.is_empty()) or not XConfig.tianqi_artifacts().is_empty():
			var n5 := on_artifact_gained(s)
			if n5 != "":
				gained.append(n5)
	return gained


# ---- 流光与最显眼证道视觉（头顶名牌、存档列表、选线画面共用） ----

static func is_zhengdao_name(d_name: String) -> bool:
	if d_name == "":
		return false
	all_defs()
	return _zhengdao_names.has(d_name)


static func flow_style(d_name: String, s = null) -> String:
	if not ENABLED or d_name == "":
		return ""
	if s != null and not on(s):
		return ""
	return FLOW_ZHENGDAO if is_zhengdao_name(d_name) else ""


## 证道专属流光颜色：白金→煌金→炽琥珀金三段流动＋高亮圣辉扫光，比常规静态称号最显眼
static func flow_color(style: String, i: int, n: int, t: float) -> Color:
	if style != FLOW_ZHENGDAO:
		return Color.WHITE
	var u := (float(i) + 0.5) / maxf(1.0, float(n))
	var stops := [Color("#fff7d1"), Color("#ffd447"), Color("#ff9c38")]
	var p := fposmod(u * 1.15 - t * 0.42, 1.0) * 3.0
	var k := int(floor(p))
	var c: Color = (stops[k % 3] as Color).lerp(stops[(k + 1) % 3], p - float(k))
	var band := fposmod(t / 2.0, 1.0) * 1.6 - 0.3
	var glow := clampf(1.0 - absf(u - band) / 0.16, 0.0, 1.0)
	return c.lerp(Color.WHITE, glow * 0.92)


## 证道专属流光描边：暖金呼吸光晕
static func flow_outline(style: String, t: float):
	if style == FLOW_ZHENGDAO:
		return Color(0.68, 0.36, 0.04, 0.80 + 0.20 * sin(t * 3.6))
	return null


# ---- 存档列表／选线画面读取佩戴称号 ----

## 读取天启存档字典里佩戴的称号（西游档、关开关、未佩戴一律返回空字典）
static func save_designation(d) -> Dictionary:
	if not save_on(d):
		return {}
	var dg = d.get("designation")
	if not dg is Dictionary:
		return {}
	var n := str(dg.get("name", "")).strip_edges()
	if n == "":
		return {}
	var col := Color.from_string(str(dg.get("color", "#ffffff")), Color.WHITE)
	return {
		"name": n,
		"icon": int(dg.get("icon", 0)),
		"color": col,
		"color_hex": str(dg.get("color", "#ffffff")),
		"zhengdao": is_zhengdao_name(n),
		"flow": FLOW_ZHENGDAO if is_zhengdao_name(n) else "",
	}


## 读取当前运行中天启档佩戴的称号（选线画面用；西游档、关开关、未佩戴返回空字典）
static func worn_designation(s = null) -> Dictionary:
	var st = s if s != null else XState.current
	if not on(st) or not st.designation is Dictionary:
		return {}
	var n := str(st.designation.get("name", "")).strip_edges()
	if n == "":
		return {}
	var col := Color.from_string(str(st.designation.get("color", "#ffffff")), Color.WHITE)
	return {
		"name": n,
		"icon": int(st.designation.get("icon", 0)),
		"color": col,
		"color_hex": str(st.designation.get("color", "#ffffff")),
		"zhengdao": is_zhengdao_name(n),
		"flow": FLOW_ZHENGDAO if is_zhengdao_name(n) else "",
	}
