class_name XTianqiZhengdaoWipe
extends RefCounted
## 【cc·天启篇·未经审查】证道全灭即删档（T627，Kyo 11-29 事项 120「要，建卡做（只管天启篇）」；数值重构方案第五节「证道：一命通关」）。
## 只管天启篇证道档：XTianqi.active(s) 且 flags.tianqi.difficulty＝"zhengdao"。西游档、天启篇别的四档一律不进来。
##
## 删什么：只删这一局的两份——
##   ① 这一局绑定的存档位：开局选的固定格 XState.fixed_save_slot()（开局指令开的 161～165／276～280 开关，随存档，只会是 1～10）。
##      不看 XSave.current_slot（最近存／读的格）：存档备份、另存都会改它（小o 核 T627 P1-1）；
##   ② 同一局的自动存档 save_auto（切后台／开战前检查点；不删的话标题「继续」能把这局读回来）。
##   每一份都看 <名>.ksv（封存）和 <名>.json（明文；封存迁移后原 .json 留在原处当备份，关掉封存开关时又读得到，P2-2）两个文件，
##   各自核过才删。
## 怎么防误删（每个文件删前从盘上读回来核，全对上才删，任何一条不对就不删、记下原因）：
##   - 只读、无副作用地读：不经 XSave.path／XSave.read_file（它们会触发整目录封存迁移、改写别的档，P1-3），
##     直接读字节，.ksv 验签解开、.json 当明文；
##   - 内容过读档校验 XSave.valid_data（结构不全、读不进的不删，P2-1）；
##   - 是天启篇、难度是证道；存档种子 orbSeed 是整数、等于内存里这一局的 orb_seed（开局随机，一局一个）。
## 不碰：别的存档位（含 11～30 备份格）、跨存档配置（options.json）、成就／兑换码等存档外文件、user:// 下别的任何文件。
## 什么时候删：
##   - 不可败战斗（随机遇敌、301 不可败）判输的那一刻，战败演出（「被击败了」消息、淡出）之前（XBattleScene 调 on_defeat，P1-2）；
##   - 兜底：XMapScene.game_over() 一开头（可败战斗里 353 游戏结束这类没在战斗里删的），任何 await 之前。
##   删完由 game_over 先出说明再出结束画面、回标题（take_result 取战斗里那次的结果，不重删）。
## 每个文件是一次 DirAccess.remove_absolute（单文件删除，不会写半截）；先存档位后自动存档。两次删除之间断电，可能留下同局自动存档（没做落败记录）。
## 可败战斗输了照原版回 1 血往下走，不算全灭、不删（Kyo 12-01 定稿，小o R1 复核 P2-3 销账）。
## 开关（O-703）：ENABLED = false＝证道全灭照常回标题、不删任何文件（数值重构方案第五节「做成开关」）。
## 选难度时的二次确认也看这个开关：关着不弹（不删档就不用警告）。

static var ENABLED := true
## 开关（O-704，Kyo 12-01 事项 120 选 A）：true＝证道局只能存回绑定的那一格（开局选的固定存档位 XState.fixed_save_slot）：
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


## 拦下时的提示（玩家可见，文字照小A 文字审 T627 定稿）
static func one_slot_text(s: XState) -> String:
	return "证道仅限存回存档 %d，不可另存或备份。" % bound_slot(s)


## 存档导入（XSaveTransfer）：证道档一律不收（小o 核 T627 P1-4）。导入能把同一局写到别的格、或拿旧导出把已落败的局写回绑定格，
## 两条都等于复制存档位回滚；只许导回绑定格堵不住后一条（要另做落败记录），所以整份拒收。导出照旧（反馈问卷要用）。
## 跟限格同一个开关 ONE_SLOT（ENABLED 关掉也不拦）。d 是导入文件里解出来、过了读档校验的存档字典
static func import_blocked(d) -> bool:
	if not ONE_SLOT or not ENABLED or not d is Dictionary:
		return false
	var flags = d.get("flags")
	var tq = flags.get("tianqi") if flags is Dictionary else null
	return tq is Dictionary and int(tq.get("rules", 0)) >= 1 and str(tq.get("difficulty", "")) == KEY


## 拒收时的提示（玩家可见，小A 审定）
const IMPORT_BLOCKED_TEXT := "证道仅此一命，存档不可导入。"


## 盘上这份存档是不是内存里这一局：过读档校验、天启篇、证道、存档种子是整数且相同
static func same_run(d, s: XState) -> bool:
	if not d is Dictionary or s == null or not XSave.valid_data(d):
		return false
	var flags = d.get("flags")
	var tq = flags.get("tianqi") if flags is Dictionary else null
	if not tq is Dictionary or int(tq.get("rules", 0)) < 1 or str(tq.get("difficulty", "")) != KEY:
		return false
	var seed = d.get("orbSeed")
	if not (seed is int or (seed is float and is_finite(seed) and seed == floorf(seed))):
		return false
	return int(seed) == int(s.orb_seed)


## 战斗里判输时已经删过的那次结果（game_over 用 take_result 取走，不重删）
static var _pending: Dictionary = {}


## 不可败战斗判输的那一刻调（XBattleScene，战败演出之前）。不是证道档什么都不做。
static func on_defeat(s: XState) -> void:
	if applies(s):
		_pending = on_wipe(s)


## game_over 用：本局在战斗里删过就取那次的结果，没有就现在删
static func take_result(s: XState) -> Dictionary:
	var r := _pending
	_pending = {}
	if bool(r.get("applies", false)) and s != null and int(r.get("seed", -1)) == int(s.orb_seed):
		return r
	return on_wipe(s)


## 删档。不是证道档返回 {"applies": false}，什么都不做。
## 返回 {applies, seed, slot, slot_deleted, slot_why, auto_deleted, auto_why, files: [[文件名, why]]}；
## why：deleted／missing／no_slot／failed／invalid／other_run／remove_failed
static func on_wipe(s: XState) -> Dictionary:
	var r := {"applies": false, "seed": -1, "slot": 0, "slot_deleted": false, "slot_why": "", "auto_deleted": false, "auto_why": "", "files": []}
	if not applies(s):
		last = r
		return r
	r.applies = true
	r.seed = int(s.orb_seed)
	var slot := bound_slot(s)
	r.slot = slot
	var d := XSave.dir()
	if slot < 1 or slot > 10:
		r.slot_why = "no_slot"
	else:
		r.slot_why = _remove_stem(d.path_join("save_%d" % slot), s, r.files)
	r.slot_deleted = r.slot_why == "deleted"
	r.auto_why = _remove_stem(d.path_join("save_auto"), s, r.files)
	r.auto_deleted = r.auto_why == "deleted"
	if r.slot_deleted and XSave.current_slot == slot:
		XSave.current_slot = 0   # 这格已空，别让一键存档再往回写
	if not ok(r):
		push_warning("XTianqiZhengdaoWipe: 证道全灭删档有文件没删：" + JSON.stringify(r))
	last = r
	return r


## 该删的都删了（或本来就没有）
static func ok(r: Dictionary) -> bool:
	return str(r.slot_why) in ["deleted", "missing", "no_slot"] and str(r.auto_why) in ["deleted", "missing"]


## 一份（存档位或自动存档）的 .ksv 和 .json 各核各删；汇总：都没有＝missing，有删不掉的＝remove_failed，删了＝deleted，否则第一个不删的原因
static func _remove_stem(stem: String, s: XState, out_files: Array) -> String:
	var whys: Array = []
	for p in [stem + XSaveSeal.EXT, stem + ".json"]:
		var why := _remove_if_same_run(p, s)
		whys.append(why)
		if why != "missing":
			out_files.append([p.get_file(), why])
	if whys.has("remove_failed"):
		return "remove_failed"
	if whys.has("deleted"):
		return "deleted"
	for w in whys:
		if w != "missing":
			return w
	return "missing"


static func _remove_if_same_run(p: String, s: XState) -> String:
	var settled := XSaveSeal.settle(p)  # 上次没写完留在旁边的先归位，再判是不是本局、一起删（不然删了又被找回来）
	if not FileAccess.file_exists(p):
		return "missing" if settled else "failed"
	var f := _peek(p)
	if str(f.status) == "failed":
		return "failed"
	var d = XSave._parse(f.text)
	if not d is Dictionary:
		return "invalid"
	if not same_run(d, s):
		return "other_run"
	if not XSafeFile.remove(p):
		return "remove_failed"
	XSaveSlim.forget(p)
	return "deleted"


## 只读一个文件，不触发目录迁移、不改名隔离（XSaveSeal.read 会 ensure_dir）：.ksv 验签解开；.json 是封存格式也解开，否则当明文
static func _peek(p: String) -> Dictionary:
	var raw = XSaveSeal._read_bytes(p)
	if raw == null:
		return {"status": "failed", "text": ""}
	var bytes: PackedByteArray = raw
	if XSaveSeal.is_sealed(bytes):
		var u := XSaveSeal.unseal(bytes)
		return {"status": "sealed", "text": u.text} if u.ok else {"status": "failed", "text": ""}
	if p.ends_with(XSaveSeal.EXT):
		return {"status": "failed", "text": ""}
	return {"status": "plain", "text": bytes.get_string_from_utf8()}


## 说明画面的话（消息窗两行；玩家可见，文字照小A 文字审 T627 定稿）。存档位、自动存档两份结果分开说（小o P3-1）
static func notice_lines(r: Dictionary) -> Array:
	var head := "队伍全灭，证道已终。"
	if not ok(r):
		return [head, "本局有存档未能抹除，即将返回标题。"]
	if r.slot_deleted:
		return [head, "存档 %d 已抹除，即将返回标题。" % int(r.slot)]
	if r.auto_deleted:
		return [head, "本局自动存档已抹除，即将返回标题。"]
	return [head, "本局尚未存档，即将返回标题。"]


## 选证道时二次确认的话（玩家可见，文字照小A 文字审 T627 定稿）
static func confirm_title() -> String:
	return "踏入「证道」？"


static func confirm_body(slot: int) -> String:
	return "证道仅此一命：战斗中队伍全灭，存档 %d 将立即抹除，无法恢复。\n其他存档位不受影响。" % slot


const CONFIRM_YES := "踏入证道"
const CONFIRM_NO := "取消"
