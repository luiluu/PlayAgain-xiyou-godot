class_name XTianqiZhengdaoWipe
extends RefCounted
## 【cc·天启篇·未经审查】证道全灭即删档（T627，Kyo 11-29 事项 120「要，建卡做（只管天启篇）」；数值重构方案第五节「证道：一命通关」）。
## 只管天启篇证道档：XTianqi.active(s) 且 flags.tianqi.difficulty＝"zhengdao"。西游档、天启篇别的四档一律不进来。
##
## 删什么：只删这一局的两个文件——
##   ① 这一局绑定的存档位 XSave.current_slot（开局选的那格，之后存档都存在这格）；
##   ② 切后台／开战前检查点的自动存档 save_auto（同一局的检查点，不删的话标题「继续」能把这局读回来）。
## 怎么防误删（每个文件删前都从盘上读回来核，三条都对上才删，任何一条不对就不删、记下原因）：
##   - 文件能读、校验没失败（封存校验失败的档不碰，那是 XSaveSeal 的事）；
##   - 文件里的存档是天启篇、难度是证道；
##   - 文件里的存档种子 orbSeed 等于内存里这一局的 orb_seed（开局随机，一局一个）。
##     XSave.current_slot 是「最近一次存／读的格」：新开证道局还没到大厅首存时，它可能还指着上一局读过的别的格（别的局），
##     靠这条认出来不删。
## 不碰：别的存档位（含 11～30 备份格）、跨存档配置（options.json）、成就／兑换码等存档外文件、user:// 下别的任何文件。
## 什么时候删：XMapScene.game_over() 一开头（结束画面之前、任何 await 之前），删完先出说明再出结束画面、回标题。
## 每个文件是一次 DirAccess.remove_absolute（单文件删除，不会写半截）；先删存档位再删自动存档。
## 开关（O-待定）：ENABLED = false＝证道全灭照常回标题、不删任何文件（数值重构方案第五节「做成开关」）。
## 选难度时的二次确认也看这个开关：关着不弹（不删档就不用警告）。

static var ENABLED := true
## 开关（O-待定，Kyo 12-01 事项 120 选 A）：true＝证道局只能存回绑定的那一格（开局选的固定存档位 XState.fixed_save_slot）：
## 存档页别的格「保存」灰掉、按了提示；备份（存到 11～30 空格）不让备份、提示；一键存档、事件 Autosave、挂机定时存、
## 固定存档位存档都经 XSave.save，那里再兜一道（存别的格直接返回 false、不写）。绑定格还不知道（开局指令没跑完，0）时不拦。
## false＝照旧，证道局也能存到任意格。ENABLED 关掉时这条也不生效（不删档就不用限格）。西游档、天启篇别的四档不受影响。
static var ONE_SLOT := true

const KEY := "zhengdao"

## 上一次 on_wipe 的结果（测试、日志看）
static var last: Dictionary = {}


## 这一档全灭要不要删档
static func applies(s: XState) -> bool:
	return ENABLED and XTianqi.active(s) and str(s.flags.tianqi.get("difficulty", "")) == KEY


## 选难度时要不要二次确认（只看开关：删档开着才警告）
static func confirm_needed(key: String) -> bool:
	return ENABLED and key == KEY


## 本局绑定的存档位（开局选的固定格；没定为 0）
static func bound_slot(s: XState) -> int:
	return s.fixed_save_slot() if s != null else 0


## 证道局只许存回绑定格：这一格存不存得了（不是证道局、开关关着、绑定格还没定都返回 false＝不拦）
static func save_blocked(s: XState, slot: int) -> bool:
	if not ONE_SLOT or not applies(s):
		return false
	var b := bound_slot(s)
	return b > 0 and slot != b


## 证道局要不要拦备份（备份总是存到别的格）
static func backup_blocked(s: XState) -> bool:
	return ONE_SLOT and applies(s) and bound_slot(s) > 0


## 拦下时的提示（玩家可见，草稿待小A 审）
static func one_slot_text(s: XState) -> String:
	return "证道只能存在存档 %d。" % bound_slot(s)


## 盘上这份存档是不是内存里这一局：天启篇、证道、存档种子相同
static func same_run(d, s: XState) -> bool:
	if not d is Dictionary or s == null:
		return false
	var flags = d.get("flags")
	var tq = flags.get("tianqi") if flags is Dictionary else null
	if not tq is Dictionary or int(tq.get("rules", 0)) < 1 or str(tq.get("difficulty", "")) != KEY:
		return false
	return d.has("orbSeed") and int(d.orbSeed) == int(s.orb_seed)


## 全灭时调一次（XMapScene.game_over 开头）。不是证道档返回 {"applies": false}，什么都不做。
## 返回 {applies, slot, slot_deleted, slot_why, auto_deleted, auto_why}；why：deleted／missing／no_slot／failed／invalid／other_run／remove_failed
static func on_wipe(s: XState) -> Dictionary:
	var r := {"applies": false, "slot": 0, "slot_deleted": false, "slot_why": "", "auto_deleted": false, "auto_why": ""}
	if not applies(s):
		last = r
		return r
	r.applies = true
	var slot := XSave.current_slot
	r.slot = slot
	if slot < 1 or slot > XSave.SLOTS:
		r.slot_why = "no_slot"
	else:
		r.slot_why = _remove_if_same_run(XSave.path(slot), s)
	r.slot_deleted = r.slot_why == "deleted"
	r.auto_why = _remove_if_same_run(XSave.auto_path(), s)
	r.auto_deleted = r.auto_why == "deleted"
	if r.slot_deleted:
		XSave.current_slot = 0   # 这格已空，别让一键存档再往回写
	if r.slot_why not in ["deleted", "missing", "no_slot"] or r.auto_why not in ["deleted", "missing"]:
		push_warning("XTianqiZhengdaoWipe: 证道全灭删档有文件没删：" + JSON.stringify(r))
	last = r
	return r


static func _remove_if_same_run(p: String, s: XState) -> String:
	if not FileAccess.file_exists(p):
		return "missing"
	var f := XSave.read_file(p)
	if str(f.status) == "failed":
		return "failed"
	var d = XSave._parse(f.text)
	if not d is Dictionary:
		return "invalid"
	if not same_run(d, s):
		return "other_run"
	if DirAccess.remove_absolute(p) != OK:
		return "remove_failed"
	XSaveSlim.forget(p)
	return "deleted"


## 说明画面的话（消息窗两行；玩家可见，草稿待小A 审）
static func notice_lines(r: Dictionary) -> Array:
	var head := "证道失败：队伍全灭。"
	if r.slot_deleted:
		return [head, "存档 %d 已删除，即将返回标题。" % int(r.slot)]
	if r.slot_why in ["missing", "no_slot"]:
		return [head, "这一局还没有存档，即将返回标题。"]
	return [head, "存档 %d 没能删除，即将返回标题。" % int(r.slot)]


## 选证道时二次确认的话（玩家可见，草稿待小A 审）
static func confirm_title() -> String:
	return "选择「证道」？"


static func confirm_body(slot: int) -> String:
	return "证道一命通关：战斗中队伍全灭，存档 %d 会被立即删除，无法恢复。\n其他存档位不受影响。" % slot


const CONFIRM_YES := "确定，选证道"
const CONFIRM_NO := "再想想"
