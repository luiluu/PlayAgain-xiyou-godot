class_name XTianqiPlaceholders
extends RefCounted
## 【cc·未经审查】天启篇启封占位角色（Kyo 11-29「你把这几个角色先接进启封占位吧，还有超里德以及四骑士」，事项 116）。
## 只在天启篇：七个新角色号先占住，数据表认得出（名字、档位、base_line／six_dim 占位行），玩家看不到、拿不到；
## 技能、美术、解锁机制都不在这一步做（芙空、咩咩子见设定 v0.7 第十一节 K1～K7；轮回者·里德见技能重构 v0.2 第 11 节；
## 四骑士入队版见主线大纲 v0.2 Q4「以后再开放入队」，跟 36 层首领那份（horsemen.json、XTianqiHorsemen）分开，不动首领）。
##
## - 角色记录：XDB 打开 Actors 表时照五条悟（XGojo.patch_actors）补进去，底子抄 11 里德（职业、图、特性都是里德的，占位用），
##   名字读 tianqi_data/actor_names.json 的 placeholders 段；备注清空（不带 <KyoTier> 等标签，XTier、超强者缓存都认不到）。
##   编号被正式源占用时不覆盖、报错。
## - 隐藏：hidden(id) 为真时 XImportedBalance 当停用（不能入队）、图鉴与仓库不列，全角色学技能的循环跳过（跟 XGojo.hidden 同一批地方）。
##   没开放的一律 hidden（西游档、天启篇都一样）；开放接口 formally_unlocked(id)（测试用 unlock_override）：
##   芙空、咩咩子的条件在 XTianqiUnlock（T922）；以后的解锁卡（轮回者·里德「用里德通关炼狱并进入轮回」；四骑士进「审判」）把各自的条件接到这里。
##   开放了也只在天启篇存档里不隐藏（XTianqi.active）。
## - 本机自选（T937）：本机开发自选闸门 XTianqi.local_free_pick() 为真时，LOCAL_PICK（181／182／183）能在开局自选弹窗里选，
##   只在选了他们的那份天启篇存档里不隐藏（看 flags.tianqi.lineup）。随机阵容、通关抽角色、超强者名单、图鉴全貌都只认正式开放。
## - 有人、没解锁（T922 二期，协调定：照五条悟）：天启篇存档里已经有的 KEPT（181／182／183），记录没解锁、闸门关着时读档不丢，
##   队里编号挪进角色仓库（XImportedBalance.migrate_party；仓库里列着、灰的、取不出），等级、装备、进阶、技能都留着，再存也在；解锁回来就能取出。
##   没解锁期间照旧 hidden；只是「当不存在」的地方改问 absent(id)，全员学技这类不漏掉他。四骑士照旧丢弃。
## - 候选池：芙空、咩咩子写在 skill_rework.json 超强者名单里，正式开放了才进（XTianqiSkills.ids、XTianqi._disabled）；其余的不在名单里。
## 开关：ENABLED＝false 不补记录、不隐藏（回到没有这七个号）。

static var ENABLED := true

const TEMPLATE_ACTOR := 11  # 里德：占位记录的底子

const FUKONG := 181
const MIEMIEZI := 182
const REINCARNATED_REID := 183
const KNIGHT_DEATH := 184
const KNIGHT_WAR := 185
const KNIGHT_FAMINE := 186
const KNIGHT_PLAGUE := 187

## 角色号 → 档位、来历（名字在 actor_names.json placeholders；档位「待定」＝设计稿没定）
const ROSTER := {
	FUKONG: {"key": "fukong", "tier": "超强者", "source": "新角色设定 v0.7"},
	MIEMIEZI: {"key": "miemiezi", "tier": "超强者", "source": "新角色设定 v0.7"},
	REINCARNATED_REID: {"key": "reincarnated_reid", "tier": "超强者", "source": "技能重构 v0.2 第 11 节"},
	KNIGHT_DEATH: {"key": "knight_death", "tier": "待定", "knight": "death", "source": "主线大纲 v0.2 Q4"},
	KNIGHT_WAR: {"key": "knight_war", "tier": "待定", "knight": "war", "source": "主线大纲 v0.2 Q4"},
	KNIGHT_FAMINE: {"key": "knight_famine", "tier": "待定", "knight": "famine", "source": "主线大纲 v0.2 Q4"},
	KNIGHT_PLAGUE: {"key": "knight_plague", "tier": "待定", "knight": "plague", "source": "主线大纲 v0.2 Q4"},
}

## 测试用：{角色号: true／false} 强制开放与否；没写的按真条件
static var unlock_override := {}

## T937：本机自选能选的占位角色（四骑士没做完，不放）
const LOCAL_PICK := [FUKONG, MIEMIEZI, REINCARNATED_REID]

## 存档里已经有就留着的（T922 二期）：没解锁也不丢；四骑士不在里面
const KEPT := [FUKONG, MIEMIEZI, REINCARNATED_REID]

## T706 玩家可见文字（待小A 审）：图鉴剪影态的占位说明
const BOOK_SILHOUETTE_HINT := "尚未解锁"


static func is_placeholder(id: int) -> bool:
	return ENABLED and ROSTER.has(id)


static func ids() -> Array:
	return ROSTER.keys() if ENABLED else []


## 正式开放了没有：芙空、咩咩子看 XTianqiUnlock（T922），其余的还没有开放条件。随机阵容、抽角色、图鉴全貌认这个
static func formally_unlocked(id: int) -> bool:
	return bool(unlock_override[id]) if unlock_override.has(id) else XTianqiUnlock.unlocked(id)


## 本机自选闸门放开的（T937）：发行构建、模拟发行、专项、截图里 local_free_pick 恒为假
static func locally_unlocked(id: int) -> bool:
	return ENABLED and LOCAL_PICK.has(id) and XTianqi.local_free_pick()


## 能不能用：正式开放，或本机自选放开
static func unlocked(id: int) -> bool:
	return formally_unlocked(id) or locally_unlocked(id)


## 玩家看不到：没开放，或者不是天启篇存档（st 不给时看 XState.current）。本机自选放开的，只在开局阵容选了他的那份档里看得到。
## tq_override（bool）＝读档途中显式给目标档是不是天启篇：那时当前档还是上一份（冷启动为空），目标档的 flags 也没读，只看开放了没有
static func hidden(id: int, st: XState = null, tq_override = null) -> bool:
	if not is_placeholder(id):
		return false
	if not unlocked(id):
		return true
	if tq_override is bool:
		return not tq_override
	var s := st if st != null else XState.current
	if s == null or not XTianqi.active(s):
		return true
	return not formally_unlocked(id) and not picked(s, id)


## 当他不存在：hidden，而且这份档里没有他。档里已经有、只是没解锁的，事件照常读写他（同五条悟没解锁时），不会新建
static func absent(id: int, st: XState = null) -> bool:
	if not is_placeholder(id):
		return false
	return hidden(id, st) and not owned(id, st)


## 这份天启篇存档里已经有他（KEPT）：没解锁时 XState.actor 不会把他建进 actors，所以在里面就是真有
static func owned(id: int, st: XState = null) -> bool:
	if not is_placeholder(id):
		return false
	var s := st if st != null else XState.current
	return s != null and KEPT.has(id) and s.actors.has(id) and XTianqi.active(s)


## 这份天启篇存档的开局阵容里有没有他，或者已经有他
static func picked(s: XState, id: int) -> bool:
	if owned(id, s):
		return true
	var l = s.flags.tianqi.get("lineup", [])
	return l is Array and l.any(func(v): return int(v) == id)


## T706：占位角色进图鉴目录（只天启篇存档；西游档不进）。没开放的只露名字＋剪影（book_silhouette），开放了或本机测试模式开着显示全貌
static func in_book(id: int, st: XState = null) -> bool:
	if not is_placeholder(id):
		return false
	var s := st if st != null else XState.current
	return s != null and XTianqi.active(s)


## 剪影态名字下面的说明，一项一行：尚未解锁、解锁条件（T922，有条件的角色才有）
static func silhouette_lines(id: int) -> Array:
	var cond := XTianqiUnlock.condition_text(id)
	return [BOOK_SILHOUETTE_HINT] if cond == "" else [BOOK_SILHOUETTE_HINT, cond]


## T706：图鉴里只露名字＋剪影（不露立绘、技能、数值）：在目录里、没开放、本机测试模式没开
static func book_silhouette(id: int, st: XState = null) -> bool:
	return in_book(id, st) and not formally_unlocked(id) and not XTestMode.book_all()


## 核查 P1-1：这个号是不是占位预留号（不看 ENABLED；关了占位再读旧档时用来放过存档里留下的占位行）
static func reserved(id: int) -> bool:
	return ROSTER.has(id)


## 核查 P1-1（R2）：这个号在存档里该不该丢弃——
## ① 占位关着（预留号 181～187 在 Actors 表里没有记录）；
## ② 不是天启篇档；③ 没开放的四骑士。天启篇档里的 KEPT 一律留着（同五条悟，T922 二期）。
static func drop_from_save(id: int, is_tianqi: bool) -> bool:
	if not reserved(id):
		return false
	if XDB.rec("Actors", id).is_empty():
		return true
	if not is_placeholder(id):
		return false
	return not is_tianqi or not (KEPT.has(id) or unlocked(id))


## 档位（超强者／待定）；不是占位角色返回空
static func tier_of(id: int) -> String:
	return str(ROSTER[id].tier) if is_placeholder(id) else ""


static func name_of(id: int) -> String:
	if not is_placeholder(id):
		return ""
	var d = XTextFix.actor_names().get("placeholders", {})
	return str(d.get(str(id), "")) if d is Dictionary else ""


# ---- 数据（XDB.table 打开 Actors 表时补） ----

static func patch_actors(t: Array) -> void:
	if not ENABLED or t.size() <= TEMPLATE_ACTOR or not t[TEMPLATE_ACTOR] is Dictionary:
		return
	for id in ROSTER:
		while t.size() <= id:
			t.append(null)
		if t[id] is Dictionary and str(t[id].get("name", "")) != "" and not bool(t[id].get("_tq_placeholder", false)):
			push_error("XTianqiPlaceholders: 角色 %d 已被占用，占位角色没有补进去（要整体挪号）" % id)
			continue
		var nm := name_of(id)
		if nm == "":
			continue  # 名字表读不到（发行包没有天启篇数据）：不补
		var r: Dictionary = (t[TEMPLATE_ACTOR] as Dictionary).duplicate(true)
		r.id = id
		r._tq_placeholder = true
		r.name = nm
		r.nickname = ""
		r.profile = ""
		r.note = ""
		r.meta = {}
		t[id] = r
