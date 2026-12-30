class_name MVScript
extends RefCounted
## 事件脚本（MV 指令 355/655 的 JavaScript）的翻译：不执行 JS，只认正式版里出现过的写法，按语义改成 Godot 版操作。
## 认不出的语句原样记进解释器的 skipped，便于之后逐条补齐。目前认得：
## - 所有角色学会/忘记技能的循环（$dataActors.length 带或不带名字检查、j < 999、按 ID 列表 forEach、列表外的角色）→ XState.add_actor_op；
##   `$gameActors.length+1` 的循环（length 未定义，原版一次也不执行）→ 无操作。
## - 固定存档位存档：$gamePlayer.SaveGameId = N; DataManager.saveGame(...) 成功/失败分支（音效与提示）。
## - $gamePlayer.SaveActorName = prompt(提示, 默认) → 输入名字窗口。
## - $.toaster({message: '...'}) → 右上角提示；$gameParty.gainItem($dataItems[$gameVariables.value(N)], n) 与对应的提示。
## - $gameParty.DCultyL1～8 等标记、ConfigManager 界面选项（无对应设置，忽略）、$gameSystem.onBeforeSave()（无操作）、
##   $gamePlayer._moveSpeed = N（XState.player_move_speed）、DataManager.cleanupIndependentItems()（无操作）、
##   Star_RomGetItems 的 RomGet 预掷池初始化。
## - v0.27 轮回入口（installReincarnationRandomRuntime）：CodexReincarnationRandom.open(this) → 选「轮回普通／困难」再选阵容规则；
##   条件 entryAccepted()／entryHard() 读选择结果；finishEntry() 无操作。随机角色模式不做（O-035）；阵容规则菜单默认去掉（轮回不选人，REINCARNATION_LINEUP_MENU）。
## - $gameVariables.setValue(N, 数字) → XState.set_variable（跨存档变量 900／899／1476 靠它存进 XGlobalVars）。
## - 副本 Boss 奖励（CE1439）：CodexEconomy.bossReward、CodexOrbs.rollInt、CodexV010Fixes.rewardNotice／awardQuantity、
##   甚尔／宿傩 rollAdvanceStone（见 XDungeon）；洪荒的 grantTicketBonus／rollPower 在非洪荒难度无操作。
## - 修炼：Star.ActorAttributePlusPoints.XiuLian = [...] → XTraining.xiulian；SceneManager.push(Scene_ActorAttributePlusPoints) → 修炼界面（host.open_training）。
## - 成就：Star.AchievementSystem.GetAcReward(N) → XAchievement.reward；SceneManager.push(Scene_AchievementBook) → 成就界面（host.open_achievements）。
## - 装备镶嵌图鉴：SceneManager.push(Scene_EquipInlayBook) → host.open_inlay_book（XInlayBook）。
## - 角色仓库：SceneManager.push(Star_Scene_ActorWarehouse) → host.open_actor_warehouse（XActorWarehouse）。
## - 星级仓库：SceneManager.push(Scene_StarSaveWarehouse／Scene_StarWarehouse) → host.open_star_warehouse(存放?)（XStarWarehouse）。
## - 更衣：if(ConfigManager.ChangeClothesLite.indexOf(N) == -1){ ConfigManager.ChangeClothesLite.push(N); } → XChangeClothes.unlock；
##   SceneManager.push(Scene_ChangeClothes) → host.open_change_clothes（XChangeClothes）。
## - 角色进阶：SceneManager.push(Scene_ActorAdvanced) → host.open_actor_advanced（XAdvance）。
## - 魔兽要诀：Star.PetSystem.ComEveLearnSkill(N) → XPets.learn_book（出战宠物学技能，提示走 host.toast）。
## - 已移除地图提示：CodexMapRemoval.notice(N) → 文字「【区域已移除】…」（Map080 王座宝箱，见 MVInterpreter.removed_gate_fix）。
## - 批量抽奖：if(window.CodexCasino)CodexCasino.open(this[,"twenty"]);else … → XCasinoBatch.open（等这一局结束）。
## - 洪荒诅咒自选（公共事件 1442）：列候选、连问 5 次（不可取消）、写变量 1468～1472 三段 → XHonghuang（选项窗走 host.show_message）；CE1445 洪荒压制同一处。

const _NAMED := "\\$dataActors\\[j\\]\\.name\\s*!==?\\s*['\"]{2}"
## 正式版移除的地图（Codex_StabilityPerformancePatch 1.1）：地图 ID → 名字
const REMOVED_MAPS := {103: "巨人山脉", 108: "深渊:魔神之渊"}
## CodexReincarnationRandom.entry：open 之后的选择结果 {accepted, hard}
static var reincarnation_entry := {}
## 编译好的正则（按模式串缓存）：脚本每条语句都要试一遍全部写法，不再逐条现编译
static var _re_cache := {}


static func _re(pattern: String) -> RegEx:
	var r: RegEx = _re_cache.get(pattern)
	if r == null:
		r = RegEx.create_from_string(pattern)
		_re_cache[pattern] = r
	return r


## installBossDifficultyRuntime 的 D.recruitments（角色, 号角物品, 模块）：这些模块的 recruit() 外面包了一层——角色是超强者且没开
## 挑战（XItemMarks.can_acquire_actor 为假）就提示「超强者仅限地狱及以上难度获取。」并返回 false，模块本身不跑。
## 谷雨／屠苏／璇的号角脚本写 X.ids().horn（模块按物品名现找），这里取同一张表里的号角号。
const _RECRUITMENTS := {"CodexRaven": [167, 2902], "CodexMira": [168, 2904], "CodexYomi": [169, 2931], "CodexJingliu": [170, 2932],
	"CodexToji": [171, 2936], "CodexSukuna": [172, 2938], "CodexGarou": [173, 2940], "CodexYunshang": [174, 2941], "Guyu": [175, 2943],
	"CodexTusu": [176, 2945], "CodexXuan": [177, 2946], "CodexLiuying": [179, 3063]}


## 包装那一层：挡下时提示并返回 true（recruit() 视为返回 false）
static func _recruit_blocked(module: String, interp) -> bool:
	if not _RECRUITMENTS.has(module) or XItemMarks.can_acquire_actor(XState.current, int(_RECRUITMENTS[module][0])):
		return false
	interp.host.toast(XItemMarks.SUPER_NOTICE)
	return true


## 角色在队且达到等级（openCrafting／startTrial 的前置）
static func _actor_ready(s: XState, actor_id: int, level: int) -> bool:
	return s.party.has(actor_id) and s.actor(actor_id).level >= level


## 专属角色模块的 recruit()：返回 func(s, interp) -> bool（入队了为 true）；认不得的模块返回空 Callable
static func _module_recruit(module: String) -> Callable:
	match module:
		"CodexGarou":
			return func(s: XState, interp) -> bool:
				if not XGarou.recruit(s):
					return false
				await interp.host.show_text("", 0, [XGarou.RECRUIT_TEXT % XTextFix.actor_name(XGarou.ACTOR, "饿狼")])  # $gameMessage.add
				return true
		"CodexToji":
			return func(s: XState, interp) -> bool:
				var lines := XToji.recruit(s)
				for line in lines:
					interp.host.toast(line)  # $.toaster
				return not lines.is_empty()
		"Guyu":
			return func(s: XState, interp) -> bool:
				var text := XGuyu.recruit(s)
				if text != "":
					interp.host.toast(text)  # $.toaster
				return text != ""
		"CodexSukuna":
			return func(s: XState, interp) -> bool:
				if not XSukuna.recruit(s):
					return false
				interp.host.toast(XSukuna.recruit_text())  # $.toaster
				return true
		"CodexLiuying":
			return func(s: XState, interp) -> bool:
				var lines := XLiuying.recruit(s)
				for line in lines:
					interp.host.toast(line)
				return not lines.is_empty()
		"CodexTusu", "CodexXuan":
			# 公共事件 9013／9016：T.recruit／X.recruit（installNativeTusuRuntime 614 行、installNativeXuanRuntime 500 行）入队、
			# 首次给并装上专属法宝、璇建星谱；没有提示。已在队返回 false（还号角）。events7 接上（原注释「模块没移植」时号角吞掉、人不入队）
			var actor_id := XTusuXuan.TUSU if module == "CodexTusu" else XTusuXuan.XUAN
			return func(s: XState, _interp) -> bool:
				return XTusuXuan.recruit(s, actor_id)
	return Callable()


## 整段只由「var 名 = $gameActors.actor(数字)」和「名.addState(数字)」组成时返回 [[角色号, 状态号], …]；认不出返回空数组
static func _actors_add_state(js: String) -> Array:
	var vars := {}
	var plan := []
	for st in js.replace("\n", ";").split(";", false):
		var t := st.strip_edges()
		if t == "":
			continue
		var d := _re("^var\\s+(\\w+)\\s*=\\s*\\$gameActors\\.actor\\((\\d+)\\)$").search(t)
		if d:
			vars[d.get_string(1)] = int(d.get_string(2))
			continue
		var m := _re("^(\\w+)\\.addState\\((\\d+)\\)$").search(t)
		if m == null or not vars.has(m.get_string(1)):
			return []
		plan.append([vars[m.get_string(1)], int(m.get_string(2))])
	return plan


## 裸标识符整段当无操作（见 run）；回退开关
static var BARE_IDENTIFIER_NOOP := true


## 执行一段脚本；返回认不出的语句（空数组表示全部认得）。
static func run(code: String, interp) -> Array:
	var js := _strip_comments(code).strip_edges()
	if js == "":
		return []
	# 冠军庆典大厅（XFestLobby）的使者、报名处、奖杯：事件里一行「CodexFest.xxx();」
	if js.begins_with("CodexFest."):
		await XFestLobby.run_script(js, interp)
		return []
	# T460：西游大厅洪荒碑调查（事件里一行「CodexHonghuang.inspect();」）
	if js.begins_with("CodexHonghuang."):
		await XHonghuangMonument.run_script(js, interp)
		return []
	# 三阶漫画动画（T430，分镜 v0.5）：播放 26 秒漫画过场；中途跳过后按 missed_lines 原参数补播未看全的句
	if _re("^CodexRift3\\.play\\(\\);?$").search(js) != null:
		if interp != null and interp.host != null and is_instance_valid(interp.host) and interp.host.has_method("play_rift3_anim"):
			await interp.host.play_rift3_anim()
		return []
	if _re("^CodexRift3\\.replayMissed\\(\\);?$").search(js) != null:
		await _replay_rift3_missed(interp)
		return []
	# 四阶利姆露现身漫画（T754 卡 5；大厅 v0.5 §4.2）：先 32.5s 漫画 → 跳过精准补播 → 9 秒实机变身演出
	if _re("^CodexRift4\\.play\\(\\);?$").search(js) != null:
		if interp != null and interp.host_alive() and interp.host.has_method("play_rift4_anim"):
			var serial := _host_map_serial(interp.host)
			await interp.host.play_rift4_anim()
			if interp.host_alive() and _host_map_serial(interp.host) != serial:
				XRift4Anim.missed_lines.clear()
				interp.cancel()
		return []
	if _re("^CodexRift4\\.replayMissed\\(\\);?$").search(js) != null:
		if interp != null and interp.host_alive() and interp.host.has_method("show_message"):
			var serial := _host_map_serial(interp.host)
			await _replay_rift4_missed(interp)
			if interp.host_alive() and _host_map_serial(interp.host) != serial:
				interp.cancel()
		else:
			XRift4Anim.missed_lines.clear()
		return []
	# 四阶实机变身演出（T743）：所有路径最后都经这一条；演出期间换了图，原解释器不再往下跑旧图的指令
	if js == "CodexRift4.transformLobby();":
		if interp != null and interp.host_alive() and interp.host.has_method("play_stage4_transform"):
			var serial := _host_map_serial(interp.host)
			await interp.host.play_stage4_transform()
			if interp.host_alive() and _host_map_serial(interp.host) != serial:
				interp.cancel()
		return []
	if js == "CodexRift4.refreshLobby();":
		if interp != null and interp.host_alive() and interp.host.has_method("refresh_stage4_lobby"):
			interp.host.refresh_stage4_lobby(true)
		return []
	if js.contains("CodexTier.nonWeakIds()"):
		js = js.replace("CodexTier.nonWeakIds()", "[%s]" % ",".join(XState.tier_non_weak_ids().map(func(v): return str(v))))
	var s := XState.current
	# 原版本身就是语法错误的整段（YEP_CoreEngine command355 把 eval 包在 try 里，出错只 displayError、整段不执行）：无操作。
	# 大厅难度开关 Map004 EV062、萨麦尔格祝福 Map145 EV005、传承强化 Map195 EV023、中级熟练度 CE859／860 的提示少引号或少 }，CE513 把备注 <passivePBST0:1000> 当脚本（events6）
	if _js_syntax_error(js):
		return []
	# 整段只是一个裸标识符：原版 eval 它没有任何效果（未定义就 ReferenceError 被上面那层 try 吞掉，定义了只取值）。
	# 新源 355 的 parameters 写成了字符串，MV 读 parameters[0] 只拿到第一个字符（深渊商人事件页的 `C`、公共事件 1439 的 `i`），
	# 转换器已把它拆成逐字符数组（mv_string_parameters），这里就是那一个字符（bajie-newsrc1）。BARE_IDENTIFIER_NOOP 设 false 回到交给后面逐句处理
	if BARE_IDENTIFIER_NOOP and _re("^[A-Za-z_$][A-Za-z0-9_$]*;?$").search(js) != null:
		return []
	# 一线生机与天道注视（公共事件 1330，v0.34 起 CodexHeavenGaze.apply，installStrongActorClassificationRuntime）：
	# 有名字的角色逐个（$gameActors.actor 会把角色建出来）：弱者在 apply(true) 时学一线生机 6212；
	# 非弱者先 repair（会 6212 的忘掉、学天道注视 6213），再学 6213。弱者判定用 XWeakChallenge.is_weak（原版 CodexWeakChallenge.isWeak）
	var gaze := _re("^CodexHeavenGaze\\.apply\\((true|false)\\);?$").search(js)
	# 天启篇（XTianqi.NO_HEAVEN_GAZE，Kyo 11-08 数值重构删一线生机与天道注视）：整段不做
	if gaze and XTianqi.active(s) and XTianqi.NO_HEAVEN_GAZE:
		return []
	if gaze:
		var table: Array = XDB.table("Actors")
		for id in range(1, table.size()):
			if not table[id] is Dictionary or str(table[id].get("name", "")) == "" or XGojo.hidden(id) or XTianqiPlaceholders.absent(id, s):  # 五条悟只在天启篇；启封占位角色没开放
				continue
			var who: XActor = s.actor(id)
			if XWeakChallenge.is_weak(who):
				if gaze.get_string(1) == "true":
					who.learn_skill(6212)
			else:
				if who.skill_ids.has(6212):
					who.forget_skill(6212)
					who.learn_skill(6213)
				who.learn_skill(6213)
			who.refresh_passive()
		return []
	# CE1317: selected actor is shared with the item-effect capacity check.
	if js == "var actor = $gameActors.actor($gameParty._targetActorId);\n$.toaster({ message : ''+actor.name()+' 能学习的抽奖被动技能已经达到'+$gameVariables.value(9)+'上限！'});":
		interp.host.toast(XPassiveBooks.limit_message(s))
		return []
	# 三结义「无双」祝福（CE43／92／236／904～906／911）：var actorN = $gameActors.actor(固定号); … actorN.addState(状态号);
	# 刘备／关羽／张飞各自挂上状态 708／709／710。events4 的对照（快照加了角色状态）发现这段重制一直没执行
	var states_plan := _actors_add_state(js)
	if not states_plan.is_empty():
		for pair in states_plan:
			var target := s.actor(int(pair[0]))
			# Game_Battler.addState 先查 isStateAddable＝活着（带死亡状态 1 的不加；审查 42 P2-1，原版实测 setHp(0) 后 addState(708) 得 [1]）；313 走 resources.add_state 同样先查
			if not target.state_ids.has(1):
				target.add_state(int(pair[1]))
		return []
	# ---- 整段写法 ----
	# 批量抽奖（installCasinoBatchRuntime，大厅 Map004 EV60「自定义单抽／自定义20连抽」）：else 支是没装运行时的旧版提示，正式版不走
	var casino := _re("^if\\(window\\.CodexCasino\\)CodexCasino\\.open\\(this(?:,\\s*\"(twenty)\")?\\);else \\$gameMessage\\.add\\(\"[^\"]*\"\\);?$").search(js)
	if casino:
		await XCasinoBatch.open(interp, "twenty" if casino.get_string(1) == "twenty" else "single")
		return []
	# 深渊／不朽商人（installAbyssMerchantRuntime，XAbyssMerchant）：CE1439 末条领战利品点、商人事件第 2 页打开商人。
	# 只在 MVEvent.MERCHANT29_FIX 时能整段走到这里（原版字符串参数只剩第一个字符，见 MVInterpreter 355）
	if js == "if(window.CodexAbyssMerchant)CodexAbyssMerchant.complete(this);":
		await XAbyssMerchant.complete(s, interp, XAbyssMerchant.opens_at_once(s))
		return []
	if js.begins_with(XTianqiDrop.STONE_JS) and XTianqiDrop.stone_on(s):  # T830-C5：命座石保底（XTianqiDrop.boss_event_list 换进来的）
		XTianqiDrop.stone_script(s, js)
		return []
	# T621：五张路线图补的 complete（XAbyssMerchant.patch_map 插的，原版没有这句；'open' 是 175 当场打开）
	if js == XAbyssMerchant.EXTRA_JS or js == XAbyssMerchant.EXTRA_JS_OPEN:
		if XAbyssMerchant.EXTRA_ROUTES and not XTianqi.active(s):
			await XAbyssMerchant.complete(s, interp, js == XAbyssMerchant.EXTRA_JS_OPEN)
		return []
	if js == "CodexAbyssMerchant.openCurrent(this);":
		await XAbyssMerchant.open_current(interp)
		return []
	# 洪荒诅咒自选（公共事件 1442，见 XHonghuang）：开头列候选、连问 5 次、写变量 1468～1472 三段
	if await _honghuang_curse(js, interp):
		return []
	if js == "Star.RunForgetSkill();":  # 遗忘河之水 CE83：选中角色的遗忘界面（Star_Scene_ForgetSkill）
		if interp.host.has_method("open_forget_skill"):
			await interp.host.open_forget_skill(s.item_target_actor_id)
		return []
	# 藏宝图（Star.RomGetItems.RunGetFun，CE117、174～189、1381～1384）：见 XTreasureMap
	var dig := _re("^Star\\.RomGetItems\\.RunGetFun\\((\\d+)\\s*,\\s*(\\d+)\\);?$").search(js)
	if dig:
		var r := XTreasureMap.run(s, int(dig.get_string(1)), int(dig.get_string(2)), int(interp.get("common_id")) if interp.get("common_id") != null else 0)
		for t in r.toasts:
			interp.host.toast(t)
		if int(r.reserve) > 0:
			s.reserve_common_event(int(r.reserve))
		return []
	# 指定一个角色（变量里存角色 ID）学会/忘记技能：var actor = $gameActors.actor($gameVariables.value(N)); [actor.forgetSkill(A);] actor.learnSkill(B);（传承人的学习公共事件 1348～1368）
	var one := _actor_by_variable(js)
	if not one.is_empty():
		var aid := int(s.variable(int(one.variable)))
		if not XDB.rec("Actors", aid).is_empty() and not XTianqiPlaceholders.absent(aid, s):
			var who := s.actor(aid)
			var sec_blocked := false
			for call in one.calls:
				if call[0] == "forgetSkill":
					who.forget_skill(int(call[1]))
				elif call[0] == "removeState":  # 心法 CE1003～1018：学新心法时解除另两种心法状态
					who.remove_state(int(call[1]))
				elif call[0] == "toast":
					if not sec_blocked:
						var text := _toaster_text(call[1])
						if text != "":
							interp.host.toast(text)
				else:
					var sec_reason := XTianqiSecrets.learn_reason(who, int(call[1]), s)
					if not sec_reason.is_empty():
						sec_blocked = true
						XSound.system(3)
						XToast.show_text(sec_reason, true)
					else:
						who.learn_skill(int(call[1]))
			who.refresh_passive()
		return []
	# 大厅老妪／抽奖机头顶倒计时（Map004 EV005／006、CE817；Star_LotteryAnimation 的 setInterval 往事件名字条上画剩余时间）：
	# 名字条只在事件备注以 LotteryAnimation 开头时加进画面，正式版没有一个事件这样写，原版画在看不见的位图上；无操作。
	# 只认整段只读这几样的：计时器、名字条位图、$gameMap._mapId、$gameVariables.value、$gameSystem.playtime()
	if js.contains("StarGetRefLAM") and js.contains("GetLotteryAnimation"):
		var rest := _re("Star\\.GetLotteryAnimation|\\$gameMap\\._mapId|\\$gameVariables\\.value|\\$gameSystem\\.playtime").sub(js, "", true)
		if not rest.contains("$game") and not rest.contains("Star.") and not rest.contains("setValue"):
			return []
	# 失去剩余的伙伴号角（CE1391，用鼬号角 CE1511 时调）：for (var i = A; i < B; i++) { $gameParty.loseItem($dataItems[i], n, true); }
	var lose := _re("^for\\s*\\(\\s*var\\s+i\\s*=\\s*(\\d+)\\s*;\\s*i\\s*<\\s*(\\d+)\\s*;\\s*i\\+\\+\\s*\\)\\s*\\{\\s*\\$gameParty\\.loseItem\\(\\$dataItems\\[i\\]\\s*,\\s*(\\d+)\\s*(?:,\\s*(?:true|false)\\s*)?\\);?\\s*\\}$").search(js)
	if lose:
		for i in range(int(lose.get_string(1)), int(lose.get_string(2))):
			s.gain_item(i, -int(lose.get_string(3)))   # gain_item 负数＝失去，不够时扣到 0（同 loseItem）
		return []
	var loop := _actor_loop(js)
	if not loop.is_empty():
		for op in loop:
			s.add_actor_op(op)
		return []
	# 物品选中的角色（$gameParty._targetActorId）遗忘／学会技能：元素转换、小药丸、滑稽拳、技能书等（见 _target_actor_script）
	if js.contains("$gameParty._targetActorId"):
		var picked = await _target_actor_script(js, interp)
		if picked != null:
			return picked
	# plugins.js 没装载的插件：签到板 Star_SignBoard（CE6 签到、CE330／373 补签卡／补签信）、状态图鉴 Scene_StateBook（CE429）、
	# 地图快捷栏 MKR_MapItemSlot（CE478）、手机端云存档 HWGOE（CE249「存档不提示」，Map072 附魔武器店买完东西调；Mac 版没有 HWGOE）。
	# 原版读到未定义的名字抛错，被 YEP command355 吞掉，无操作；对照 oracle script_gaps unloaded.*（存档内容与场景都不变）。
	if _re("^(SceneManager\\.push\\(Scene_(StarSignBoard|StateBook)\\)|Star\\.SignBoard\\.ConductItemMakeUpSign\\((true|false)\\)|\\$gameParty\\.openItemSlotMenu\\(\\)|HWGOE\\.save\\.cloudSaveGame\\((\\d+|HWGOE\\.save\\.latestSavefileId\\(\\))\\));?$").search(js):
		return []
	if js.contains("$gameActors.length+1") or js.contains("$gameActors.length + 1"):
		return []
	if js.contains("$gameParty.RomGet") and js.contains("Math.random"):
		if s.rom.get("g", []).size() < 35:
			var pool := []
			for i in range(35):
				pool.append(MVInterpreter.random_int(1, 9999, s))
			s.rom.g = pool
			s.rom.gn = 0
		return []
	var roster := _re("^if\\(window\\.CodexBossDifficulty\\)\\{CodexBossDifficulty\\.showRoster\\('(strong|super)'\\);\\}else\\{.*\\}this\\.setWaitMode\\('message'\\);?$").search(js)
	if roster:
		var tq0 := XTianqiTrim.roster(roster.get_string(1), XState.current)
		if not tq0.is_empty():
			await _boss_roster(roster.get_string(1), interp, tq0.ids, tq0.notes)
		else:
			await _boss_roster(roster.get_string(1), interp)
		return []
	# v0.44 起（新源）：裸调用、不再 setWaitMode，名单是 CodexTier 两档（D.superStrongIds／strongIds 由 <KyoTier> 原地重建，不另加小猫）。
	# 原版只 $gameMessage.add 进待显示文字；大厅 EV41 两条各在一个选项分支里、后面没有别的指令，当场显示与原版看到的一样
	roster = _re("^CodexBossDifficulty\\.showRoster\\('(strong|super)'\\);?$").search(js)
	if roster:
		var kind := roster.get_string(1)
		var tq := XTianqiTrim.roster(kind, XState.current)  # 天启篇：读天启篇档位表（O-406）
		if not tq.is_empty():
			await _boss_roster(kind, interp, tq.ids, tq.notes)
		else:
			await _boss_roster(kind, interp, XState.tier_ids(["超强者"] if kind == "super" else ["强者"]))
		return []
	# 更衣解锁（Star_ChangeClothes，见 XChangeClothes）：衣橱管理员 Map4 EV17 与各层宝箱、特殊事件，全游戏只这一种写法（CE367 两号不同）
	var lite := _re("^if\\s*\\(\\s*ConfigManager\\.ChangeClothesLite\\.indexOf\\((-?\\d+)\\)\\s*==\\s*-1\\s*\\)\\s*\\{\\s*ConfigManager\\.ChangeClothesLite\\.push\\((-?\\d+)\\);?\\s*\\}$").search(js)
	if lite:
		# 判断号与写入号一般相同；CE367 牛头人酋长写成 indexOf(-33)==-1 才 push(-12)，照原文：-33 不在表里才加 -12
		if not XChangeClothes.unlocked(int(lite.get_string(1))):
			XChangeClothes.unlock(int(lite.get_string(2)))
		return []
	# 专属角色号角（公共事件 9006～9016）：try { if (!X.recruit()) $gameParty.gainItem($dataItems[号角或 X.ids().horn],1); } catch(error) {…}
	# 招募没成功（已在队、超强者门槛挡下）就还号角；catch 分支是脚本出错时的返还，重制不会走到。
	# 认不得的模块（_module_recruit 空、又不在 _RECRUITMENTS）照旧算没认出
	var horn := _re("^try\\s*\\{\\s*if\\s*\\(\\s*!\\s*(\\w+)\\.recruit\\(\\)\\s*\\)\\s*\\$gameParty\\.gainItem\\(\\$dataItems\\[(\\d+|\\1\\.ids\\(\\)\\.horn)\\]\\s*,\\s*1\\);?\\s*\\}\\s*catch\\s*\\(\\s*error\\s*\\)\\s*\\{.*\\}$").search(js)
	if horn:
		var module := horn.get_string(1)
		var horn_id := int(horn.get_string(2)) if horn.get_string(2).is_valid_int() else int(_RECRUITMENTS.get(module, [0, 0])[1])
		var recruit := _module_recruit(module)
		if horn_id > 0 and (recruit.is_valid() or _RECRUITMENTS.has(module)):
			if _recruit_blocked(module, interp):
				s.gain_item(horn_id, 1)
				return []
			if recruit.is_valid():
				var joined: bool = await recruit.call(s, interp)
				if not joined:
					s.gain_item(horn_id, 1)
				return []
	if await _cut_misc(js, interp):
		return []
	var unknown := []
	# 存档分支：if (DataManager.saveGame($gamePlayer.SaveGameId)) { …成功… } else { …失败… }
	var at := js.find("DataManager.saveGame(")
	if at >= 0:
		var if_at := js.rfind("if", at)
		var ok_block := _block(js, js.find("{", at))
		var end: int = ok_block[1]
		var fail := ""
		var tail := js.substr(end).strip_edges()
		if tail.begins_with("else"):
			var fail_block := _block(js, js.find("{", end))
			fail = fail_block[0]
			end = fail_block[1]
		unknown.append_array(await _statements(js.substr(0, if_at), interp))
		# T055：抽奖「变量 21 减一→存档→加一」包着的存档按加回后的值写，写完还原（XDungeon.save_bias）
		var bias: Dictionary = interp.save_bias
		var keep := {}
		for k in bias:
			keep[k] = s.variables.get(k)
			s.variables[k] = s.variable(k) + int(bias[k])
		var ok: bool = interp.host.save_game(int(s.flags.get("SaveGameId", 0)))
		for k in keep:
			if keep[k] == null:
				s.variables.erase(k)
			else:
				s.variables[k] = keep[k]
		XSound.system(5 if ok else 3)
		var msg := _toaster_text(ok_block[0] if ok else fail)
		if msg != "":
			interp.host.toast(msg)
		unknown.append_array(await _statements(js.substr(end), interp))
		return unknown
	return await _statements(js, interp)


## 新源（v0.4x～v0.62）几样整段写法（bajie-newsrc2，script_census 销号）：认得返回 true。
## - 剑心图鉴开关 $gameSystem._kyoJianxinBookUnlocked（天剑·非天 147 的招募 CE2507 打开；大厅 Map4 EV61、Map225 EV10「专精书兑换」
##   先补开：147 在队或在角色仓库就开），存进 s.flags 同名键；条件 `!!$gameSystem._kyoJianxinBookUnlocked` 见 eval_expr 的 jianxin()。
## - 等级上限道具（YEP_CoreEngine maxlevel，走 _plugin_command 同一条路）：破限之志 CE1385（上限不到 N 就设成 N，否则还道具）；
##   卡尔突破 CE1685、破限之志【剑道】CE9041 先把上限临时抬到 81、升一级、再放回（this._kyoMaxLevel 记在本层解释器上，原版同是解释器属性）。
## - 改版向导「更新日志」CodexGuide.injectChangelog（Map4 EV71）：见 _inject_changelog。
const _JIANXIN := "$gameSystem._kyoJianxinBookUnlocked"


static func _cut_misc(js: String, interp) -> bool:
	var s := XState.current
	if _re("^\\$gameSystem\\._kyoJianxinBookUnlocked\\s*=\\s*true;?$").search(js):
		s.flags[_JIANXIN.trim_prefix("$gameSystem.")] = true
		return true
	var jx := _re("^if\\s*\\(\\s*!\\$gameSystem\\._kyoJianxinBookUnlocked\\s*&&\\s*\\(\\s*\\(\\$gameParty\\._actors\\s*\\|\\|\\s*\\[\\]\\)\\.indexOf\\((\\d+)\\)\\s*>=\\s*0\\s*\\|\\|\\s*\\(\\$gameParty\\._saveactors\\s*\\|\\|\\s*\\[\\]\\)\\.indexOf\\(\\1\\)\\s*>=\\s*0\\s*\\)\\s*\\)\\s*\\$gameSystem\\._kyoJianxinBookUnlocked\\s*=\\s*true;?$").search(js)
	if jx:
		var aid := int(jx.get_string(1))
		if s.party.has(aid) or s.saved_actors.has(aid):
			s.flags[_JIANXIN.trim_prefix("$gameSystem.")] = true
		return true
	const CAP := "var c=\\$gameParty\\.ActorMaxLevel\\|\\|Yanfly\\.Param\\.MaxLevel;"
	var cap := _re("^" + CAP + "if\\(c<(\\d+)\\)\\{this\\.pluginCommand\\('maxlevel',\\['equal','\\1'\\]\\);\\$\\.toaster\\(\\{message:'([^']*)'\\}\\);\\}else\\{\\$gameParty\\.gainItem\\(\\$dataItems\\[(\\d+)\\],1\\);\\$\\.toaster\\(\\{message:'([^']*)'\\+c\\+'([^']*)'\\}\\);\\}$").search(js)
	if cap:
		var c := s.max_level()
		if c < int(cap.get_string(1)):
			interp._plugin_command("maxlevel equal " + cap.get_string(1))
			interp.host.toast(cap.get_string(2))
		else:
			s.gain_item(int(cap.get_string(3)), 1)
			interp.host.toast(cap.get_string(4) + str(c) + cap.get_string(5))
		return true
	var lift := _re("^" + CAP + "this\\._kyoMaxLevel=c;if\\(c<(\\d+)\\)this\\.pluginCommand\\('maxlevel',\\['equal','\\1'\\]\\);?$").search(js)
	if lift:
		var c := s.max_level()
		interp.set_meta("_kyoMaxLevel", c)
		if c < int(lift.get_string(1)):
			interp._plugin_command("maxlevel equal " + lift.get_string(1))
		return true
	var back := _re("^if\\(this\\._kyoMaxLevel<(\\d+)\\)this\\.pluginCommand\\('maxlevel',\\['equal',String\\(this\\._kyoMaxLevel\\)\\]\\);?$").search(js)
	if back:
		# 没先跑过抬上限那句时 this._kyoMaxLevel 是 undefined，undefined<81 为假，不动
		if interp.has_meta("_kyoMaxLevel") and int(interp.get_meta("_kyoMaxLevel")) < int(back.get_string(1)):
			interp._plugin_command("maxlevel equal " + str(int(interp.get_meta("_kyoMaxLevel"))))
		return true
	if _data_patch(js):
		return true
	var whisper := _re("^CodexWhisper\\.mark\\('([^'\\\\]*)'\\);?$").search(js)
	if whisper:
		var wk := whisper.get_string(1)
		if wk == "rift4" and XState.current != null and XTianqi.active(XState.current):
			return true
		XConfig.whisper_mark(wk)
		return true
	if _re("^XRimuru\\.recruit_via_ce2526\\(\\);?$").search(js):
		XRimuru.recruit_via_ce2526(s)
		return true
	if _re("^if\\(window\\.CodexGuide&&CodexGuide\\.injectChangelog\\)CodexGuide\\.injectChangelog\\(this\\);?$").search(js):
		_inject_changelog(interp)
		return true
	return false


## 改数据库里的敌人能力值、状态特性值（肉山 Map186 EV34：按变量 1349 打过的次数给敌人 2027 加血加攻、给状态 2781 第 12 条特性加值）：
## 每行 `$dataEnemies[N].params[K] *=|+= 式子;` 或 `$dataStates[N].traits[K].value +=|*= 式子;`，式子交 eval_expr。
## 原版改的是内存里的 $dataEnemies／$dataStates：不进存档、重开游戏才回到数据库原值，同一次运行里一直累加（倍乘那条也叠乘）；
## 重制同样改 XDB 缓存里的那份记录（同一进程内一直有效、不写盘），照原版。有一行认不出就整段不认
static func _data_patch(js: String) -> bool:
	var ops := []
	for raw in js.split("\n"):
		var line := raw.strip_edges()
		if line == "":
			continue
		var m := _re("^\\$data(Enemies|States)\\[(\\d+)\\]\\.(?:params\\[(\\d+)\\]|traits\\[(\\d+)\\]\\.value)\\s*([*+])=\\s*(.+?);?$").search(line)
		if m == null:
			return false
		var table := m.get_string(1)
		if (table == "Enemies") == (m.get_string(3) == ""):   # 敌人只认 params、状态只认 traits
			return false
		var v = eval_expr(m.get_string(6))
		if not (v is float or v is int):
			return false
		var rec := XDB.rec(table, int(m.get_string(2)))
		var key := "params" if table == "Enemies" else "traits"
		var k := int(m.get_string(3) if table == "Enemies" else m.get_string(4))
		if rec.is_empty() or k >= (rec.get(key, []) as Array).size():
			return false
		ops.append([rec, key, k, m.get_string(5), float(v)])
	if ops.is_empty():
		return false
	for op in ops:
		var arr: Array = op[0][op[1]]
		if op[1] == "params":
			arr[op[2]] = float(arr[op[2]]) * op[4] if op[3] == "*" else float(arr[op[2]]) + op[4]
		else:
			var t: Dictionary = arr[op[2]]
			t.value = float(t.value) * op[4] if op[3] == "*" else float(t.value) + op[4]
	return true


## G.injectChangelog（installNativeGuidanceRuntime）：把玩家更新日志（转换器 db/PlayerChangelog.json，新版在前、空页跳号已去掉）
## 每页拼成「文字＋选项（更早的更新／返回→跳主菜单）」插在本句之后，头像取本句之后第一条 101（没有用 People5_mvt 7）；
## 原版换成新数组（list.slice＋concat），这里同样换新数组，不改地图数据里的原列表
static func _inject_changelog(interp) -> void:
	if XTianqiHallText.on(XState.current):
		return
	var data = XDB.load_json("db/PlayerChangelog.json") if FileAccess.file_exists(XDB.BASE + "db/PlayerChangelog.json") else null
	if not data is Dictionary:
		return
	var list: Array = interp.list
	var at: int = interp.index
	var ind := int(list[at].get("indent", 0)) if at < list.size() else 0
	var face := ["People5_mvt", 7, 0, 2]
	for i in range(at + 1, list.size()):
		if int(list[i].code) == 101:
			face = (list[i].parameters as Array).duplicate()
			break
	var cmds := []
	for d in data.get("entries", []):
		for page in d.get("pages", []):
			cmds.append({"code": 101, "indent": ind, "parameters": face.duplicate()})
			for line in str(page).split("\n"):
				cmds.append({"code": 401, "indent": ind, "parameters": [line]})
			cmds.append_array([{"code": 102, "indent": ind, "parameters": [["更早的更新", "返回"], 1, 0, 2, 0]},
				{"code": 402, "indent": ind, "parameters": [0, "更早的更新"]}, {"code": 0, "indent": ind + 1, "parameters": []},
				{"code": 402, "indent": ind, "parameters": [1, "返回"]}, {"code": 119, "indent": ind + 1, "parameters": ["主菜单"]},
				{"code": 0, "indent": ind + 1, "parameters": []}, {"code": 404, "indent": ind, "parameters": []}])
	if not cmds.is_empty():
		interp.list = list.slice(0, at + 1) + cmds + list.slice(at + 1)


## O-147（悟空 events3，审查 21 期 P3①）：猫哥清理存档时仓库里的武器防具。true＝留着（重制存的是实例，不会失效）；
## false＝照原版：zchuli.js 只给身上与背包的独立装备重编号，仓库里记的旧编号失效，这里按全部丢掉
static var o_cleanup_keep_warehouse := true


static func _cleanup_independent(s: XState) -> void:
	if not o_cleanup_keep_warehouse:
		for w in s.warehouses.values():
			for cat in ["weapon", "armor"]:
				var n: int = w.items[cat].size()
				w.items[cat] = []
				w.qtty[cat] = {}
				w.currentCapacity = maxi(0, int(w.get("currentCapacity", 0)) - n)
	for a in s.members():   # updateActorEquips 末尾：gainHp(mhp)、gainMp(mmp)、refresh（HP 不为 0 就解除死亡）
		a.hp = a.mhp
		a.mp = a.mmp
		a.remove_state(1)
		a.refresh_resources()


## 逐条处理简单语句（分号或换行分隔）
static func _statements(js: String, interp) -> Array:
	var s := XState.current
	var unknown := []
	for raw in js.replace("\n", ";").split(";"):
		var st := raw.strip_edges()
		if st == "" or st == "}" or st == "{":
			continue
		var m := _re("^\\$gameParty\\.(DCultyL\\d+)\\s*=\\s*(true|false)$").search(st)
		if m:
			s.flags[m.get_string(1)] = m.get_string(2) == "true"
			continue
		m = _re("^\\$gamePlayer\\.SaveGameId\\s*=\\s*(\\d+)$").search(st)
		if m:
			s.flags["SaveGameId"] = int(m.get_string(1))
			continue
		m = _re("^ConfigManager\\.MapXy\\s*=\\s*(true|false)$").search(st)
		if m:
			XConfig.set_map_xy(m.get_string(1) == "true")
			continue
		if _re("^ConfigManager\\.\\w+\\s*=\\s*\\w+$").search(st) or st == "$gameSystem.onBeforeSave()":
			continue
		# 大厅小盖盖调移动速度（Map004 EV044）：Game_Player._moveSpeed，随存档；走路时再按冲刺加 1（realMoveSpeed）
		m = _re("^\\$gamePlayer\\._moveSpeed\\s*=\\s*(\\d+)$").search(st)
		if m:
			s.player_move_speed = clampi(int(m.get_string(1)), 1, 6)
			continue
		# 大厅猫哥「清理存档」（Map004 EV024，zchuli.js DataManager.cleanupIndependentItems）：原版把在队成员身上与背包里的独立装备
		# 重新编号、其余独立装备条目丢掉（仓库里存的会失效），最后给在队成员回满 HP／MP 并 refresh（倒下的也救起，参照 script_gaps cleanupHeal）。
		# 重制只存持有的装备实例，重编号没有可做的；回满照做。仓库：O-147 o_cleanup_keep_warehouse（默认留着，false＝照原版丢掉仓库里的武器防具）
		if st == "DataManager.cleanupIndependentItems()":
			_cleanup_independent(s)
			continue
		m = _re("^\\$gamePlayer\\.SaveActorName\\s*=\\s*prompt\\(\\s*\"([^\"]*)\"\\s*,\\s*\"([^\"]*)\"\\s*\\)$").search(st)
		if m:
			s.actor_name = await interp.host.input_text(m.get_string(1), m.get_string(2))
			continue
		# 超强者号角（公共事件 2501～2526）：没持有（含身上装备）才给专属装备
		m = _re("^if\\s*\\(\\s*!\\$gameParty\\.hasItem\\(\\$data(Weapons|Armors)\\[(\\d+)\\]\\s*,\\s*true\\)\\s*\\)\\s*\\$gameParty\\.gainItem\\(\\$data\\1\\[\\2\\]\\s*,\\s*(\\d+)\\s*,\\s*false\\)$").search(st)
		if m:
			var kind := "weapon" if m.get_string(1) == "Weapons" else "armor"
			if not _has_gear(s, kind, int(m.get_string(2))):
				s.gain_gear(kind, int(m.get_string(2)), int(m.get_string(3)), "horn|%s:%s" % [kind, m.get_string(2)])  # 来源键：号角专属装备（XTianqiRandom.on_register）
			continue
		m = _re("^\\$gameParty\\.gainItem\\(\\$dataItems\\[\\$gameVariables\\.value\\((\\d+)\\)\\]\\s*,\\s*(\\d+)").search(st)
		if m:
			s.gain_item(int(s.variable(int(m.get_string(1)))), int(m.get_string(2)))
			continue
		# ---- 副本 Boss 胜利奖励（CE1439 肝帝积分券里的 Codex 脚本，见 XDungeon） ----
		if st == "if(window.CodexEconomy)CodexEconomy.bossReward()":
			for t in XDungeon.boss_reward(s):
				interp.host.toast(t)
			continue
		# 洪荒路线（开关 2483／2463，不看难度）的诅咒加成券与不朽存在权能掉落，见 XHonghuang
		if st == "if(window.CodexHonghuang)CodexHonghuang.grantTicketBonus()":
			for t in XHonghuang.grant_ticket_bonus(s):
				interp.host.toast(t)
			continue
		if st == "if(window.CodexHonghuang)CodexHonghuang.rollPower()":
			for t in XHonghuang.roll_power(s, func(): return MVInterpreter.random_float(s)).toasts:
				interp.host.toast(t)
			continue
		m = _re("^\\$gameVariables\\.setValue\\((\\d+),window\\.CodexOrbs&&CodexOrbs\\.rollInt\\?CodexOrbs\\.rollInt\\('(\\w+)',(\\d+),(\\d+)\\):1\\+Math\\.randomInt\\(\\d+\\)\\)$").search(st)
		if m:
			s.set_variable(int(m.get_string(1)), XOrbs.roll_int(s, m.get_string(2), int(m.get_string(3)), int(m.get_string(4))))
			continue
		# CodexV010Fixes.rewardNotice(this, '前'+CodexV010Fixes.awardQuantity(this,'种类',ID,默认)+'后')：宝箱里不提示；数量取本解释器最近一次实际所得
		m = _re("^CodexV010Fixes\\.rewardNotice\\(this,\\s*'([^']*)'\\s*\\+\\s*CodexV010Fixes\\.awardQuantity\\(this,'(\\w+)',(\\d+),(\\d+)\\)\\s*\\+\\s*'([^']*)'\\)$").search(st)
		if m:
			if interp.receipt == null:
				var g: Dictionary = interp.last_gain
				var qty := int(g.amount) if str(g.get("kind", "")) == m.get_string(2) and int(g.get("id", -1)) == int(m.get_string(3)) else int(m.get_string(4))
				interp.host.toast(m.get_string(1) + str(qty) + m.get_string(5))
			continue
		m = _re("^\\$gameVariables\\.setValue\\((\\d+),window\\.CodexMijing\\?CodexMijing\\.pick(Here\\(\\)|\\((\\d+)\\)):(\\d+)\\)$").search(st)
		if m:
			# pickHere() 按所在塔层，pick(档位) 按给定档位（深渊主席抽奖公共事件 1421～1424）
			var tier := m.get_string(3)
			s.set_variable(int(m.get_string(1)), XDungeon.mijing_pick_here(s) if tier == "" else XDungeon.mijing_pick(s, int(tier)))
			continue
		# $gameVariables.setValue(N, 数字)：玉皇大帝礼物 900、奇异石碑 899、Map158 古龙祭坛 1476 等。经 set_variable 才会记进跨存档（XGlobalVars）
		m = _re("^\\$gameVariables\\.setValue\\((\\d+)\\s*,\\s*(-?\\d+(?:\\.\\d+)?)\\)$").search(st)
		if m:
			s.set_variable(int(m.get_string(1)), float(m.get_string(2)))
			continue
		# Codex_StabilityPerformancePatch 已移除地图（Map103、108）的提示：$gameMessage.add，下一条要等待的指令前显示（Map080 王座宝箱的深渊之门）
		m = _re("^CodexMapRemoval\\.notice\\((\\d+)\\)$").search(st)
		if m and REMOVED_MAPS.has(int(m.get_string(1))):
			interp.pending_lines.append("（%s 区域暂未开放。）" % REMOVED_MAPS[int(m.get_string(1))])
			continue
		if st == "CodexToji.rollAdvanceStone()" or st == "CodexSukuna.rollAdvanceStone()":
			var got := XDungeon.roll_advance_stone(s, XDungeon.TOJI if st.begins_with("CodexToji") else XDungeon.SUKUNA)
			if got != "":
				interp.host.toast(got)
			continue
		# 公共事件 9011 天衣铺、9018 小猫试炼：条件不够时的提示（installNativeYunshangRuntime openCrafting：174 云裳在队且
		# 20 级；installImportedBalanceRuntime startTrial：178 在队、35 级且武器槽是剑）。条件够时天衣铺打开 XYunshangShop（host.open_yunshang_shop），
		# 条件够时小猫试炼换队开战（XCat.start_trial），打完还原队伍（Scene_Battle.terminate 包装的 restoreTrial）。两处原版还判 $gameParty.inBattle()，重制的脚本翻译只在地图上跑，不用判
		if st == "CodexYunshang.openCrafting()" and not _actor_ready(s, 174, 20):
			interp.host.toast("云裳达到20级后，可在战斗外使用天衣铺")
			continue
		# 公共事件 9014 屠苏器谱（技能「器谱」，战斗外）：CodexTusu.openForge() 屠苏在队才开（B.openMenu → XTusuForge），不在队什么都不做
		if st == "CodexTusu.openForge()":
			if s.party.has(XTusu.ACTOR) and interp.host.has_method("open_tusu_forge"):
				await interp.host.open_tusu_forge()
			continue
		# 公共事件 9015 璇的星谱（技能「星谱」，战斗外）：CodexXuan.openStarchart() 璇在队才开（B.openMenu → starMenu），不在队什么都不做
		if st == "CodexXuan.openStarchart()":
			if s.party.has(XTusuXuan.XUAN) and interp.host.has_method("open_xuan_chart"):
				await interp.host.open_xuan_chart()
			continue
		if st == "CodexYunshang.openCrafting()" and interp.host.has_method("open_yunshang_shop"):
			await interp.host.open_yunshang_shop()
			continue
		if st == "CodexCat.startTrial(this)" and not (_actor_ready(s, XCat.ACTOR, 35) and XCat.has_sword(s.actor(XCat.ACTOR))):
			interp.host.toast(XCat.TRIAL_NOT_READY)
			continue
		if st == "CodexCat.startTrial(this)" and interp.host is XMapScene:
			XAutoSave.battle_checkpoint(interp.host, true)  # 开战前检查点（O-221），要在 start_trial 换成单人队伍之前
		if st == "CodexCat.startTrial(this)" and interp.host.has_method("start_battle") and XCat.start_trial(s):
			interp.host.refresh_party_sprites()  # $gamePlayer.refresh：跟随者换成只有 178
			var result: int = await interp.host.start_battle(XCat.TROOP, false, true)
			var note := XCat.restore_trial(s, result)
			interp.host.refresh_party_sprites()
			if interp.host.has_method("refresh_events"):
				interp.host.refresh_events()  # 审查第 21 期 P3③：start_battle 结束时刷新过事件，但那时还是试炼的单人队伍；还原后再刷，「角色在队」条件的事件页按原队伍
			if note != "":
				interp.host.toast(note)
			continue
		if st == "CodexCat.recruit()":  # 公共事件 9017：178 哈基米入队（见 XCat.recruit）
			XCat.recruit(s)
			continue
		if st in ["CodexMira.recruit()", "CodexYomi.recruit()", "CodexJingliu.recruit()", "CodexRaven.recruit()", "CodexYunshang.recruit()", "CodexLiuying.recruit()"] \
				and _recruit_blocked(st.get_slice(".", 0), interp):
			continue  # 超强者门槛（见 _RECRUITMENTS）
		if st == "CodexMira.recruit()":  # 公共事件 9003：168 米拉入队（见 XMira.recruit）
			XMira.recruit(s)
			continue
		if st == "CodexYomi.recruit()" or st == "CodexJingliu.recruit()":  # 公共事件 9004／9005：169 黄泉、170 镜流入队并装上专属法宝（见 XYomiJingliu.recruit；两条 $.toaster 提示）
			for line in XYomiJingliu.recruit(s, XYomiJingliu.YOMI if st.begins_with("CodexYomi") else XYomiJingliu.JINGLIU):
				interp.host.toast(line)
			continue
		if st == "CodexLiuying.recruit()":  # 公共事件 9043（号角 3063）：179 流萤入队，装上专武与法宝（见 XLiuying.recruit；三条 $.toaster 提示）
			for line in XLiuying.recruit(s):
				interp.host.toast(line)
			continue
		if st == "CodexYunshang.recruit()":  # 公共事件 9010：174 云裳入队（见 XYunshang.recruit；$.toaster 提示）
			XYunshang.recruit(s)
			interp.host.toast(XYunshang.RECRUIT_TEXT)
			continue
		if st == "CodexRaven.recruit()":  # 公共事件 9002：167 渡鸦入队（见 XRaven.recruit；$.toaster 提示）
			if XRaven.recruit(s):
				interp.host.toast(XRaven.RECRUIT_TEXT)
			continue
		if st == "CodexGuide.advise(this)":
			await _guide_advise(interp)  # 方桌大厅「商店向导」→「下一步建议」
			continue
		if st == "CodexZhenqi.retreat(this)":
			await XZhenqiRetreat.run(interp.host)  # 方桌大厅「闭关」NPC
			continue
		if st == "CodexReincarnationRandom.open(this)":
			await _reincarnation_open(interp)
			continue
		if st == "CodexReincarnationRandom.finishEntry()":
			continue
		# 魔兽要诀（Star_PetSystem，公共事件 190～292）：出战宠物学技能，见 XPets.learn_book
		m = _re("^Star\\.PetSystem\\.ComEveLearnSkill\\((\\d+)\\)$").search(st)
		if m:
			interp.host.toast(XPets.learn_book(s, int(m.get_string(1))))
			continue
		# 成就（Star_AchievementSystem，见 XAchievement）：宝箱、守层者、传送等事件里的 GetAcReward(N)；公共事件 431 打开成就界面
		m = _re("^Star\\.AchievementSystem\\.GetAcReward\\((\\d+)\\)$").search(st)
		if m:
			XAchievement.reward(XAchievement.event_id_fix(int(m.get_string(1)), interp.map_id, interp.event_id), s)
			continue
		if st == "SceneManager.push(Scene_AchievementBook)" and interp.host.has_method("open_achievements"):
			await interp.host.open_achievements()
			continue
		# 人物图鉴（Star_ActorsBook）：公共事件 3
		if st == "SceneManager.push(Scene_ActorBook)" and interp.host.has_method("open_actor_book"):
			await interp.host.open_actor_book()
			continue
		# 装备镶嵌图鉴（Star_EquipInlayBook）：方桌大厅魂灯商人 Map4 EV40 p1／p3 等
		if st == "SceneManager.push(Scene_EquipInlayBook)" and interp.host.has_method("open_inlay_book"):
			await interp.host.open_inlay_book()
			continue
		# 宝珠坊（T1011）：世界之眼 Map095 EV2／21 层 Map117 EV4 神秘使者直开现成宝珠坊
		if st == "CodexOrbs.open()" and interp.host.has_method("open_orb_shop"):
			await interp.host.open_orb_shop()
			continue
		# 角色仓库（Star_ActorWarehouse，见 XActorWarehouse）：方桌大厅仓库管理员 Map4 EV8「角色仓库」
		if st == "SceneManager.push(Star_Scene_ActorWarehouse)" and interp.host.has_method("open_actor_warehouse"):
			await interp.host.open_actor_warehouse()
			continue
		# 星级仓库（Star_Warehouse 通用仓库，见 XStarWarehouse）：黄金大厅通用仓库管理员 Map041 EV1「存放」「取出」
		if (st == "SceneManager.push(Scene_StarSaveWarehouse)" or st == "SceneManager.push(Scene_StarWarehouse)") and interp.host.has_method("open_star_warehouse"):
			await interp.host.open_star_warehouse(st.contains("Save"))
			continue
		# 称号（Star_Designation，见 XDesignation）：方桌大厅 Map4 EV1「更换称号」；原版预约公共事件、本事件结束后弹，那一支后面没有别的指令，这里当场弹
		if st == "Star.Designation.ChooseTitle()":
			await XDesignation.choose(interp)
			continue
		if st == "$gamePlayer.DesignationN = $gamePlayer.DesignationN || []":
			continue  # 原版给 $gamePlayer 挂的空数组，没人读
		var title := _re("^ConfigManager\\.DesignationN\\[(\\d+)\\]\\s*=\\s*true$").search(st)
		if title:
			XDesignation.unlock(int(title.get_string(1)))  # 各处称号奖励：Map4 EV55、CE367／434 等 59 处
			continue
		# 更衣（Star_ChangeClothes，见 XChangeClothes）：方桌大厅衣橱管理员 Map4 EV17「查看衣橱」
		if st == "SceneManager.push(Scene_ChangeClothes)" and interp.host.has_method("open_change_clothes"):
			await interp.host.open_change_clothes()
			continue
		# 角色进阶（Star_ActorAdvanced，见 XAdvance）：兑换大厅奉神老妪 Map132 EV6「进阶」
		if st == "SceneManager.push(Scene_ActorAdvanced)" and interp.host.has_method("open_actor_advanced"):
			await interp.host.open_actor_advanced()
			if XTianqiGojoTrial.has_request():  # 天启篇五条悟：进阶界面选了挑战试炼，关页后在这里开战（XTianqiGojoTrial.run_request）
				await XTianqiGojoTrial.run_request(interp.host)
			continue
		# 宠物（Star_PetSystem）：公共事件 169
		if st == "SceneManager.push(Scene_PetSystem)" and interp.host.has_method("open_pets"):
			if not XTianqiPetHide.active():  # 天启篇隐藏宠物：不开宠物页
				await interp.host.open_pets()
			continue
		# 修炼（Star_ActorAttributePlusPoints，见 XTraining）：魔塔教师、二十六层小萝莉等先设列出的表项再打开
		m = _re("^Star\\.ActorAttributePlusPoints\\.XiuLian\\s*=\\s*\\[([\\d,\\s]*)\\]$").search(st)
		if m:
			XTraining.xiulian = Array(m.get_string(1).split(",", false)).map(func(v): return int(v))
			continue
		if st == "SceneManager.push(Scene_ActorAttributePlusPoints)" and interp.host.has_method("open_training"):
			await interp.host.open_training()
			continue
		# 种族祝福（installNativeRaceRuntime）：种族向导 Map4 EV22、进阶石公共事件 openMenu({rank:N})、开局默认公共事件 841～847
		m = _re("^CodexRaces\\.openMenu\\((?:\\{rank:(\\d)\\})?\\)$").search(st)
		if m and interp.host.has_method("open_race_menu"):
			await interp.host.open_race_menu(int(m.get_string(1)) if m.get_string(1) != "" else 0)
			continue
		m = _re("^CodexRaces\\.setDefault\\((\\d)\\)$").search(st)
		if m:
			XRace.set_default(s, int(m.get_string(1)))
			continue
		if st.begins_with("$.toaster"):
			var text := _toaster_text(st)
			if XTianqiSkillLevel.skips_toast(text):
				continue  # 天启篇技能上限按层数算，不弹旧的「技能等级上限＝11」
			if text != "":
				interp.host.toast(text)
			elif toaster_threw:
				break  # 原版这句读 null 出错（YEP try 接住），整段 eval 到此为止，后面的语句也不执行（events6）
			else:
				unknown.append(st)
			continue
		unknown.append(st)
	return unknown


## 原版语法错误的整段脚本（见 run 开头）：$.toaster 的文字少收尾引号、少 }，或整段是一条 <标签:值> 备注
static func _js_syntax_error(js: String) -> bool:
	return _re("^\\$\\.toaster\\(\\{\\s*message\\s*:\\s*'[^']*\\}\\);?$").search(js) != null \
		or _re("^\\$\\.toaster\\(\\{\\s*message\\s*:\\s*'[^']*'\\);?$").search(js) != null \
		or _re("^<[^<>\\n]+>$").search(js) != null


## CodexGuide.advise：interp.setupChild 插入建议文字（每段一页），显示完回到原事件
static func _guide_advise(interp) -> void:
	var sub := MVInterpreter.new(interp.host, interp.map_id, interp.event_id, XGuide.page_list(XGuide.advice_texts(XState.current)), interp._depth + 1)
	sub.pending_lines = interp.pending_lines
	await sub.run()
	interp.skipped.append_array(sub.skipped)


## CodexBossDifficulty.showRoster（破阵·投影的强者／超强者名单）：名单 ＋ 导入角色哈基米（强者）＋ 备注带 <CodexSuperStrong> 的角色（超强者），
## 停用角色（XImportedBalance.DISABLED_ACTORS）名字后加「（停用）」，每行不超过 24 字，之后接固定说明
const _STRONG_IDS := [1, 8, 9, 10, 11, 13, 17, 38, 45, 47, 50, 59, 70, 71, 82, 84, 85, 92, 93, 95, 99, 109, 110, 111, 112, 113, 114, 115, 117, 118, 119, 128, 129, 130, 131, 170]


## who：[脸图, 脸号, 名字框]（T079：天启篇名单挪到改版向导 EV071 说，名字框跟着换）
static func _boss_roster(kind: String, interp, tier_ids = null, notes = null, who: Array = ["SF_People2", 5, "破阵·投影"]) -> void:
	var is_super := kind == "super"
	var ids: Array
	if tier_ids is Array:
		ids = tier_ids
	else:
		ids = (XItemMarks.super_strong_ids() if is_super else _STRONG_IDS).duplicate()
		if not is_super:
			ids.append(XCat.ACTOR)
	var lines := ["\\n<%s>%s（%d人）" % [str(who[2]), "超强者名单" if is_super else "强者名单", ids.size()]]
	var line := ""
	for id in ids:
		var nm := str(XDB.rec("Actors", int(id)).get("name", ""))
		if XImportedBalance.DISABLED_ACTORS.has(int(id)) and not XImportedBalance.released_actor(int(id)):
			nm += "（停用）"
		if line != "" and line.length() + nm.length() + 1 > 24:
			lines.append(line)
			line = ""
		line += ("、" if line != "" else "") + nm
	if line != "":
		lines.append(line)
	if notes is Array:
		lines.append_array(notes)
	elif is_super:
		lines.append_array(["超强者仅限地狱及以上难度出战。", "每名出战超强者：首领八项属性+20%。", "第2、4、6…回合霸体，持续一整回合。",
			"霸体回合每名超强者再令首领输出+20%。", "洪荒以下路线压制：灭世微幅、天灾小幅、地狱大幅。", "天灾、地狱：受到伤害×1.2、×1.5，", "给队友的治疗、护盾、增益×0.8、×0.5。"])
	else:
		lines.append_array([XTextFix.actor_name(XYomiJingliu.JINGLIU, "镜流") + "属于强者，不计入超强者难度加成。", "强者在普通、困难、地狱路线有小幅压制。"])
	var list := [{"code": 101, "indent": 0, "parameters": [str(who[0]), int(who[1]), 0, 2]}]
	for l in lines:
		list.append({"code": 401, "indent": 0, "parameters": [l]})
	list.append({"code": 0, "indent": 0, "parameters": []})
	var sub := MVInterpreter.new(interp.host, interp.map_id, interp.event_id, list, interp._depth + 1)
	sub.pending_lines = interp.pending_lines
	await sub.run()
	interp.skipped.append_array(sub.skipped)


## 轮回不选人（O-270，Kyo 2026-11-11 定：天启篇新方案轮回不选人）：阵容规则这一层（原版选人的入口，重制只剩「常规阵容」）
## 去掉，选完难度直接按常规阵容开启。开关：false＝去掉（默认）；true＝照原版再问阵容规则。
static var REINCARNATION_LINEUP_MENU := false

## CodexReincarnationRandom.open（Scene_ReincarnationDraft）：本局已开启轮回（开关 2307／2303）时提示后关闭；
## 否则先选难度（轮回普通／轮回困难／返回），再选阵容规则（常规阵容／返回：回到难度）。随机角色（9 选 5）不做（O-035）。
static func _reincarnation_open(interp) -> void:
	var s := XState.current
	reincarnation_entry = {"accepted": false, "hard": false}
	if s.switch(2307) or s.switch(2303):
		interp.host.toast("本局轮回已经开启，阵容规则不能中途更换。")
		return
	while true:
		var d: int = await interp.host.show_text_with_choices("", 0, ["选择轮回难度，再选择阵容规则。" if REINCARNATION_LINEUP_MENU else "选择轮回难度。"], ["轮回普通", "轮回困难", "返回"], 2)
		if d < 0 or d == 2:
			return
		if not REINCARNATION_LINEUP_MENU:
			reincarnation_entry = {"accepted": true, "hard": d == 1}
			return
		var m: int = await interp.host.show_text_with_choices("", 0, ["请选择本局阵容规则。"], ["常规阵容", "返回"], 1)
		if m == 0:
			reincarnation_entry = {"accepted": true, "hard": d == 1}
			return


## $.toaster({ message : '…' })：字面文字与下列部分用 + 拼接（引号里的 + 不算）：
## $dataItems[$gameVariables.value(N)].name、$gameVariables.value(N)（JS 数字写法）
## 上一次 _toaster_text 返回空，是因为原版这句会抛错（角色不存在时读 null 的 name()），不是认不出
static var toaster_threw := false

## T177（Kyo 11-18 D197）：天启篇里 $.toaster 的「天道眷顾者」显示为「启示眷属」（XTextFix 不扫 code=355）。
## 只在天启篇存档换，西游档原样；false＝回原版文字。
static var QISHI_RENAME := true


static func _qishi_text(text: String) -> String:
	if XState.current == null or not XTianqi.active(XState.current):
		return text
	if QISHI_RENAME and text.contains("天道眷顾者"):
		text = text.replace("天道眷顾者", "启示眷属")
	if text.contains("辉煌恩光"):
		text = text.replace("辉煌恩光", "辉辉恩光")
	if text.contains("扭转旋涡"):
		text = text.replace("扭转旋涡", "扭转漩涡")
	if text.contains("日晕之舞 头舞"):
		text = text.replace("日晕之舞 头舞", "日晕之龙·头舞")
	if text.contains("之形 ") and (text.contains("水面斩击") or text.contains("水车") or text.contains("流流舞动") or text.contains("击打潮") or text.contains("乾天的慈雨") or text.contains("扭转漩涡") or text.contains("雫波纹击刺") or text.contains("泷壶") or text.contains("水流飞沫") or text.contains("生生流转")):
		text = text.replace("之形 ", "之型 ")
	return text


static func _toaster_text(js: String) -> String:
	return _qishi_text(_toaster_text_raw(js))


static func _toaster_text_raw(js: String) -> String:
	toaster_threw = false
	var m := _re("\\$\\.toaster\\(\\s*\\{\\s*message\\s*:\\s*(.*?)\\s*\\}\\s*\\)").search(js)
	if m == null:
		return ""
	var out := ""
	for part in _concat_parts(_before_option(m.get_string(1))):
		var p := str(part).strip_edges()
		var lit := _re("^['\"](.*)['\"]$").search(p)
		if lit:
			out += lit.get_string(1)
			continue
		var item := _re("^\\$dataItems\\[\\$gameVariables\\.value\\((\\d+)\\)\\]\\.name$").search(p)
		if item:
			out += str(XDB.rec("Items", int(XState.current.variable(int(item.get_string(1))))).get("name", ""))
			continue
		# $gameActors.actor($gameVariables.value(N)).name()：角色不存在时原版读 null 出错，整句不提示
		var who := _re("^\\$gameActors\\.actor\\(\\$gameVariables\\.value\\((\\d+)\\)\\)\\.name\\(\\)$").search(p)
		if who:
			var aid := int(XState.current.variable(int(who.get_string(1))))
			if aid <= 0 or XDB.rec("Actors", aid).is_empty():
				toaster_threw = true
				return ""
			out += XState.current.actor(aid).display_name()
			continue
		var skill := _re("^\\$dataSkills\\[(\\d+)\\]\\.name$").search(p)
		if skill:
			out += str(XDB.rec("Skills", int(skill.get_string(1))).get("name", ""))
			continue
		var v := _re("^\\$gameVariables\\.value\\((\\d+)\\)$").search(p)
		if v:
			out += js_number(XState.current.variable(int(v.get_string(1))))
			continue
		# (变量 N * 常数)：封刀奖励 CE999～1001 的「肝帝积分」提示
		var mul := _re("^\\(\\s*\\$gameVariables\\.value\\((\\d+)\\)\\s*\\*\\s*(\\d+)\\s*\\)$").search(p)
		if mul:
			out += js_number(XState.current.variable(int(mul.get_string(1))) * float(mul.get_string(2)))
			continue
		return ""
	return out


## message 后面跟的 ,color:'yellow' 之类选项不是文字：在引号和括号外的第一个逗号处截断
static func _before_option(expr: String) -> String:
	var quote := ""
	var depth := 0
	for i in range(expr.length()):
		var ch := expr[i]
		if quote != "":
			if ch == quote:
				quote = ""
		elif ch == "'" or ch == "\"":
			quote = ch
		elif ch == "(":
			depth += 1
		elif ch == ")":
			depth -= 1
		elif ch == "," and depth <= 0:
			return expr.left(i)
	return expr


## 按引号外的 + 切开字符串拼接表达式
static func _concat_parts(expr: String) -> Array:
	var parts := []
	var cur := ""
	var quote := ""
	for ch in expr:
		if quote != "":
			cur += ch
			if ch == quote:
				quote = ""
		elif ch == "'" or ch == "\"":
			quote = ch
			cur += ch
		elif ch == "+":
			parts.append(cur)
			cur = ""
		else:
			cur += ch
	parts.append(cur)
	return parts


## JS 数字转字符串（整数不带小数点）
static func js_number(v: float) -> String:
	return "%d" % int(v) if v == floorf(v) and absf(v) < 9.0e18 else str(v)


## 只认白名单的简单 JS 表达式（事件条件 111 脚本、变量操作数 122 脚本）：数字、+ - * / ( )、比较、&& || !，
## 以及 $gameVariables.value(N)、$gameSwitches.value(N)、$gameSystem.playtime()、$gameParty.gold()/steps()/size()、
## $gameMap.mapId()、$gameParty.numItems($dataItems[N])、Math.floor/ceil/max/min/abs。认不出返回 null（调用方记进 skipped）。
static func eval_expr(js: String) -> Variant:
	var e := js.strip_edges()
	# 大厅漩涡过场（CodexWhisper，见 XConfig.whisper_seen）：模块总在，window.CodexWhisper 为真；seen('键') 当场取值
	e = e.replace("window.CodexWhisper", "true")
	e = e.replace("CodexWhisper.xiyouOnly()", "true" if (XState.current != null and not XTianqi.active(XState.current)) else "false")
	for m in _re("CodexWhisper\\.seen\\('([^'\\\\]*)'\\)").search_all(e):
		e = e.replace(m.get_string(), "true" if XConfig.whisper_seen(m.get_string(1)) else "false")
	# 三阶漫画动画（T430，分镜 v0.5）：条件分支 111 校验开关与必需资源是否就绪
	e = e.replace("CodexRift3.available()", "true" if XRift3Anim.available() else "false")
	# 四阶漫画动画（T754 卡 5）：条件分支 111 校验开关、西游档隔离与 19 项视觉资源是否就绪
	e = e.replace("CodexRift4.available()", "true" if XRift4Anim.available() else "false")
	while e.ends_with(";"):
		e = e.left(-1).strip_edges()
	if e == "" or e.contains("%") or e.contains("=>") or e.contains("\"") or e.contains("'"):
		return null
	var subs := [["$gameVariables.value(", "v("], ["$gameSwitches.value(", "sw("], ["$gameSystem.playtime()", "playtime()"],
		["$gameParty.gold()", "gold()"], ["$gameParty.steps()", "steps()"], ["$gameParty.size()", "party_size()"],
		["$gameMap.mapId()", "map_id()"], ["$gameMap._mapId", "map_id()"], ["Math.floor(", "floor("], ["Math.ceil(", "ceil("],
		["Math.max(", "max("], ["Math.min(", "min("], ["Math.abs(", "abs("], ["===", "=="], ["!==", "!="], ["&&", " and "], ["||", " or "],
		["CodexReincarnationRandom.entryAccepted()", "entry_accepted()"], ["CodexReincarnationRandom.entryHard()", "entry_hard()"],
		["$gameSystem.defeatNumber(", "defeats("], [_JIANXIN, "jianxin()"],
		["XdRsData.hangUp.GuaJiStartBettleOk", "hang_up_gate()"]]
	for s in subs:
		e = e.replace(s[0], s[1])
	e = _re("\\$gameParty\\.numItems\\(\\$dataItems\\[(\\d+)\\]\\)").sub(e, "items($1)", true)
	e = _re("ConfigManager\\.DesignationN\\[(\\d+)\\]").sub(e, "designation($1)", true)  # 称号解锁（Map2 EV2 条件）
	e = _re("!(?!=)").sub(e, " not ", true)
	var allowed := ["v", "sw", "defeats", "jianxin", "hang_up_gate", "designation", "playtime", "gold", "steps", "party_size", "map_id", "items", "entry_accepted", "entry_hard", "floor", "ceil", "max", "min", "abs", "true", "false", "and", "or", "not"]
	for w in _re("[A-Za-z_$][A-Za-z_0-9$.]*").search_all(e):
		if not allowed.has(w.get_string()):
			return null
	# JS 除法是浮点：整数字面量一律写成浮点
	e = _re("(?<![\\d.])(\\d+)(?![\\d.])").sub(e, "$1.0", true)
	var ex := Expression.new()
	if ex.parse(e) != OK:
		return null
	var r = ex.execute([], ExprEnv.new(), false)
	return null if ex.has_execute_failed() else r


class ExprEnv:
	extends RefCounted
	func v(id: float) -> float: return XState.current.variable(int(id))
	func designation(id: float) -> bool: return XDesignation.unlocked(int(id))
	## AB_EnemyBook Game_System.defeatNumber：该敌人被打倒的次数（Map017 EV004 牛头人／纯爱战士认证）
	func defeats(id: float) -> float: return float(XEnemyBook.defeat_number(XState.current, int(id)))
	func sw(id: float) -> bool: return XState.current.switch(int(id))
	## 剑心图鉴开关（$gameSystem._kyoJianxinBookUnlocked，见 _cut_misc）：没设过是 undefined，!! 后为 false
	func jianxin() -> bool: return bool(XState.current.flags.get("_kyoJianxinBookUnlocked", false))
	## 挂机门（守层者「你正在挂机，无法挑战」，XHangUp.gate；O-273）
	func hang_up_gate() -> bool: return XHangUp.gate(XState.current)
	func playtime() -> float: return floorf(XState.current.play_seconds)
	func gold() -> float: return float(XState.current.gold)
	func steps() -> float: return float(XState.current.steps)
	func party_size() -> float: return float(XState.current.members().size())
	func map_id() -> float: return float(XState.current.map_id)
	func items(id: float) -> float: return float(XState.current.item_count(int(id)))
	func entry_accepted() -> bool: return bool(MVScript.reincarnation_entry.get("accepted", false))
	func entry_hard() -> bool: return bool(MVScript.reincarnation_entry.get("hard", false))


## var actor = $gameActors.actor($gameVariables.value(N)); 后跟若干（可以没有）actor.learnSkill(X)/forgetSkill(X)/removeState(X)、
## 读同一变量角色名的 $.toaster；认不出返回空
static func _actor_by_variable(js: String) -> Dictionary:
	var flat := js.replace("\n", ";")
	var head := _re("^var\\s+actor\\s*=\\s*\\$gameActors\\.actor\\(\\$gameVariables\\.value\\((\\d+)\\)\\)\\s*;(.*)$").search(flat.strip_edges())
	if head == null:
		return {}
	var calls := []
	for st in head.get_string(2).split(";", false):
		if st.strip_edges() == "":
			continue
		# 学完的提示（CE1313 六灭秘本「已领悟：…」）：toaster 里读同一个变量的角色名
		if _re("^\\$\\.toaster\\(\\s*\\{.*\\}\\s*\\)$").search(st.strip_edges()):
			calls.append(["toast", st.strip_edges()])
			continue
		var m := _re("^\\s*actor\\.(learnSkill|forgetSkill|removeState)\\((\\d+)\\)\\s*$").search(st)
		if m == null:
			return {}
		calls.append([m.get_string(1), m.get_string(2)])
	# 只有一句声明（鲲拳 CE1160～1185 每支开头单独一段 var actor = …;，后面另起一段 toaster）：无操作
	return {"variable": int(head.get_string(1)), "calls": calls}


## 物品选中角色（$gameParty._targetActorId，重制为 XState.item_target_actor_id）的技能脚本（CE623、637～648、941～947、1003～1018、
## 1160～1185、1343、1378～1380 等）：先整段检查只用到下列写法，认得才执行（认不得返回 null 交给通用翻译，不会执行一半）。
## 没有选中角色时 $gameActors.actor 得 null，原版读 actor 抛错、YEP command355 吞掉，本段其余语句不再执行（这里同样就此结束）。
## 语句：var x = $gameParty._targetActorId／数字／$gameVariables.value(N)；var actor = $gameActors.actor(x 或 $gameParty._targetActorId)；
## var m = $dataSkills[x].description（无操作）；$gameVariables.setValue(N, 值)；for (var i = A; i < B; i++) {…}；break；
## if (条件) {…} [else {…}]，条件为 & 或 && 连起来的 actor.hasSkill(x)、值 == 值、值 != 值；actor.forgetSkill(x)／learnSkill(x)；
## if(actor)actor.learnSkill(x)；$gameParty.gainItem($dataItems[N], n[, true])；$.toaster。值：数字、变量名、$gameVariables.value(N)、
## $gameParty._targetActorId、x+数字。
static func _target_actor_script(js: String, interp) -> Variant:
	if await _target_block(js, {}, interp, false) == null:
		return null
	var env := {}
	await _target_block(js, env, interp, true)
	if env.get("actor") is XActor:
		env.actor.refresh_passive()
	return []


## run＝false 只检查写法（两个分支、循环体都走一遍，不改状态）；返回 null＝有认不出的写法，"throw"＝读了 null 的 actor（停），
## "break"＝循环里 break，"ok"
static func _target_block(js: String, env: Dictionary, interp, run: bool) -> Variant:
	var s := XState.current
	var pos := 0
	var flat := js  # 换行也是语句结尾（原文 var m = $dataSkills[i].description 不带分号）
	while pos < flat.length():
		var rest := flat.substr(pos).strip_edges(true, false)
		if rest.strip_edges() == "":
			break
		pos = flat.length() - rest.length()
		var head := _re("^(for|if)\\s*\\((.*?)\\)\\s*\\{").search(rest)
		if head:
			var body: Array = _block(flat, pos + head.get_end() - 1)
			pos = body[1]
			if head.get_string(1) == "for":
				var loop := _re("^var\\s+(\\w+)\\s*=\\s*(\\d+)\\s*;\\s*\\1\\s*<\\s*(\\d+)\\s*;\\s*\\1\\+\\+\\s*$").search(head.get_string(2).strip_edges())
				if loop == null:
					return null
				if not run:
					if await _target_block(body[0], env, interp, false) == null:
						return null
					continue
				for i in range(int(loop.get_string(2)), int(loop.get_string(3))):
					env[loop.get_string(1)] = i
					var r = await _target_block(body[0], env, interp, true)
					if r == "break":
						break
					if r != "ok":
						return r
				continue
			var else_body := ""
			if flat.substr(pos).strip_edges().begins_with("else"):
				var after := _block(flat, flat.find("{", pos))
				else_body = after[0]
				pos = after[1]
			var cond = _target_cond(head.get_string(2).strip_edges(), env, run)
			if cond == null:
				return null
			if not run:
				if await _target_block(body[0], env, interp, false) == null or await _target_block(else_body, env, interp, false) == null:
					return null
				continue
			if cond is String:  # "throw"
				return "throw"
			var r = await _target_block(body[0] if cond else else_body, env, interp, true)
			if r != "ok":
				return r
			continue
		if rest.begins_with("$.toaster"):
			# 提示文字里可能有分号：取到配对的右括号为止整句拼
			var call_end := _paren_end(flat, pos + rest.find("("))
			var call := flat.substr(pos, call_end - pos)
			pos = call_end
			if not run:
				if _re("^\\$\\.toaster\\(\\s*\\{\\s*message\\s*:").search(call) == null:
					return null
				continue
			var text := _toaster_text(call)
			if text == "":
				return "throw"  # 读 null 的角色名等：原版抛错
			if XTianqiSkillLevel.skips_toast(text):
				continue
			interp.host.toast(text)
			continue
		var end := _statement_end(rest)
		var st := (rest if end < 0 else rest.left(end)).strip_edges()
		pos += rest.length() if end < 0 else end + 1
		if st == "" or st == "}" or st.begins_with("//"):
			continue
		if st == "break":
			if run:
				return "break"
			continue
		var m := _re("^var\\s+(\\w+)\\s*=\\s*(.+)$").search(st)
		if m and m.get_string(1) != "actor":
			if _re("^\\$dataSkills\\[\\w+\\]\\.description$").search(m.get_string(2)):
				continue
			var v = _target_value(m.get_string(2), env, run)
			if v == null:
				return null
			env[m.get_string(1)] = v
			continue
		m = _re("^var\\s+actor\\s*=\\s*\\$gameActors\\.actor\\((.+)\\)$").search(st)
		if m:
			var aid = _target_value(m.get_string(1), env, run)
			if aid == null:
				return null
			env.actor = s.actor(aid) if run and aid > 0 and not XDB.rec("Actors", aid).is_empty() else null
			continue
		m = _re("^\\$gameVariables\\.setValue\\((\\d+)\\s*,\\s*(.+)\\)$").search(st)
		if m:
			var v = _target_value(m.get_string(2), env, run)
			if v == null:
				return null
			if run:
				s.set_variable(int(m.get_string(1)), float(v))
			continue
		m = _re("^(if\\s*\\(\\s*actor\\s*\\)\\s*)?actor\\.(forgetSkill|learnSkill)\\((\\w+)\\)$").search(st)
		if m:
			if not run:
				continue
			if not env.get("actor") is XActor:
				if m.get_string(1) != "":
					continue
				return "throw"
			var sid: int = _target_value(m.get_string(3), env, true)
			if m.get_string(2) == "forgetSkill":
				env.actor.forget_skill(sid)
			else:
				var sec_reason := XTianqiSecrets.learn_reason(env.actor, sid, s)
				if not sec_reason.is_empty():
					XSound.system(3)
					XToast.show_text(sec_reason, true)
				else:
					env.actor.learn_skill(sid)
			continue
		m = _re("^\\$gameParty\\.gainItem\\(\\$dataItems\\[(\\d+)\\]\\s*,\\s*(\\d+)(?:\\s*,\\s*(?:true|false))?\\)$").search(st)
		if m:
			if run:
				s.gain_item(int(m.get_string(1)), int(m.get_string(2)))
			continue
		return null
	return "ok"


## if 条件：& 或 && 连起来的 actor.hasSkill(x)、值 == 值、值 != 值。返回 null＝认不得；"throw"＝读了 null 的 actor；否则 bool
static func _target_cond(text: String, env: Dictionary, run: bool) -> Variant:
	var all := true
	for term in _re("\\s*&&?\\s*").sub(text, "\u0001", true).split("\u0001"):
		term = term.strip_edges()
		var has := _re("^actor\\.hasSkill\\((\\w+)\\)$").search(term)
		if has:
			if not run:
				continue
			if not env.get("actor") is XActor:
				return "throw"
			var sid: int = _target_value(has.get_string(1), env, true)
			all = all and env.actor.skills().any(func(sk): return int(sk.id) == sid)
			continue
		var cmp := _re("^(.+?)\\s*(==|!=)\\s*(.+)$").search(term)
		if cmp == null:
			return null
		var a = _target_value(cmp.get_string(1), env, run)
		var b = _target_value(cmp.get_string(3), env, run)
		if a == null or b == null:
			return null
		if run:
			all = all and ((a == b) == (cmp.get_string(2) == "=="))
	return all


## 值：数字、env 里的变量（没有的是 JS undefined，按 0）、$gameVariables.value(N)、$gameParty._targetActorId、x+数字；认不得返回 null。
## run＝false 只看写法（认得的返回 0）
static func _target_value(token: String, env: Dictionary, run: bool) -> Variant:
	var t := token.strip_edges()
	if t.is_valid_int():
		return int(t)
	if t == "$gameParty._targetActorId":
		return XState.current.item_target_actor_id if run else 0
	var v := _re("^\\$gameVariables\\.value\\((\\d+)\\)$").search(t)
	if v:
		return int(XState.current.variable(int(v.get_string(1)))) if run else 0
	var plus := _re("^(\\w+)\\s*\\+\\s*(\\d+)$").search(t)
	if plus:
		var base = _target_value(plus.get_string(1), env, run)
		return null if base == null else int(base) + int(plus.get_string(2))
	if _re("^[A-Za-z_]\\w*$").search(t):
		return int(env.get(t, 0)) if run else 0
	return null


## 语句结尾：第一个分号或换行；都没有为 -1
static func _statement_end(text: String) -> int:
	var a := text.find(";")
	var b := text.find("\n")
	return b if a < 0 else (a if b < 0 else mini(a, b))


## from 处是「(」：返回配对右括号之后的位置（跳过引号里的括号）
static func _paren_end(js: String, from: int) -> int:
	var depth := 0
	var quote := ""
	for i in range(from, js.length()):
		var ch := js[i]
		if quote != "":
			if ch == quote:
				quote = ""
		elif ch == "'" or ch == "\"":
			quote = ch
		elif ch == "(":
			depth += 1
		elif ch == ")":
			depth -= 1
			if depth == 0:
				return i + 1
	return js.length()


## $gameParty.hasItem($dataXxx[id], true)：背包里或队伍成员身上有这件（独立装备按原装备编号）
static func _has_gear(s: XState, kind: String, base_id: int) -> bool:
	if s.gear_count(kind, base_id) > 0:
		return true
	for a in s.members():
		for e in a.equip_list():
			if e is Dictionary and str(e.get("kind", "")) == kind and int(e.get("base", 0)) == base_id:
				return true
	return false


## 公共事件 1442 的三段脚本（原文整段比对，去掉空白）：认得返回 true
const _HH_OFFER := "vararr=[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15];$gameTemp._hhCurseOffer=arr;$gameTemp._hhCursePicked=[];"
const _HH_ASK := "vart=$gameTemp,p=t._hhCursePicked,left=t._hhCurseOffer.filter(function(i){returnp.indexOf(i)<0;});vartext=function(i){returnCodexHonghuang.curseLabel(i);};$gameMessage.setFaceImage('SF_People2',5);$gameMessage.setBackground(0);$gameMessage.setPositionType(2);$gameMessage.add('\\\\n<破阵·投影>选择要承受的第'+(p.length+1)+'个诅咒（共选5个）');$gameMessage.setChoices(left.map(text),0,-1);$gameMessage.setChoiceBackground(0);$gameMessage.setChoicePositionType(2);$gameMessage.setChoiceCallback(function(n){p.push(left[n]);});this.setWaitMode('message');"
const _HH_SUPPRESS := "varhh=$dataSkills.filter(function(s){returns&&/<CodexHonghuangSuppress>/.test(s.note);})[0];for(varj=1;j<$dataActors.length;j++){if(hh&&$dataActors[j].name!==\"\")$gameActors.actor(j).learnSkill(hh.id);}"
const _HH_SAVE := "varp=$gameTemp._hhCursePicked;for(vark=0;k<5;k++)$gameVariables.setValue(1468+k,p[k]);delete$gameTemp._hhCurseOffer;delete$gameTemp._hhCursePicked;"


static func _honghuang_curse(js: String, interp) -> bool:
	var flat := _re("\\s+").sub(js, "", true)
	if flat == _HH_OFFER:
		XHonghuang.offer = range(1, 16)
		XHonghuang.picked = []
		return true
	# 没先列候选就问／就写（原版这里读 undefined 抛错）：正式流程走不到，认得但不做事
	if flat == _HH_ASK:
		if XHonghuang.offer == null or XHonghuang.picked == null:
			return true
		var left := XHonghuang.left()
		await interp.flush_message()
		var n: int = await interp.host.show_message({"face": "SF_People2", "index": 5, "background": 0, "position": 2,
			"lines": ["\\n<破阵·投影>选择要承受的第%d个诅咒（共选5个）" % (XHonghuang.picked.size() + 1)],
			"choices": left.map(func(i): return XHonghuang.curse_label(int(i))), "cancel": -1, "default": 0, "choice_position": 2, "choice_background": 0})
		if n >= 0 and n < left.size():
			XHonghuang.picked.append(left[n])
		return true
	# CE1445 洪荒压制：全员有名字的角色学带 <CodexHonghuangSuppress> 的被动
	if flat == _HH_SUPPRESS:
		if XHonghuang.suppress_skill() > 0:
			XState.current.add_actor_op({"op": "learn", "skill": XHonghuang.suppress_skill(), "ids": [], "exclude": [], "named": true})
		return true
	if flat == _HH_SAVE:
		if XHonghuang.picked == null:
			return true
		var s := XState.current
		for k in XHonghuang.PICKS:
			# p[k] 没选满时是 undefined，变量读回 0
			s.set_variable(XHonghuang.FIRST_VARIABLE + k, int(XHonghuang.picked[k]) if k < XHonghuang.picked.size() else 0)
		XHonghuang.offer = null
		XHonghuang.picked = null
		return true
	return false


## 「所有角色学会/忘记技能」的几种循环写法 → actor_op 列表；认不出返回空
static func _actor_loop(js: String) -> Array:
	var flat := js.replace("\n", " ")
	# 按 ID 列表：var ids = [..]; ids.forEach(function(actorId){ …forgetSkill(A); learnSkill(B); }); 以及列表外有名字的角色 learnSkill(C)
	var list := _re("var\\s+(\\w+)\\s*=\\s*\\[([\\d,\\s]*)\\]").search(flat)
	if list and flat.contains(list.get_string(1) + ".forEach"):
		var name := list.get_string(1)
		var ids := Array(list.get_string(2).split(",", false)).map(func(v): return int(v.strip_edges()))
		var ops := []
		var each := _re(name + "\\.forEach\\(function\\s*\\(\\w+\\)\\s*\\{(.*?)\\}\\s*\\)").search(flat)
		if each == null:
			return []
		for call in _re("(forgetSkill|learnSkill)\\((\\d+)\\)").search_all(each.get_string(1)):
			ops.append({"op": "forget" if call.get_string(1) == "forgetSkill" else "learn", "skill": int(call.get_string(2)), "ids": ids, "exclude": [], "named": false})
		var rest := flat.substr(each.get_end())
		if rest.contains("!" + name + ".includes"):
			var others := _re("learnSkill\\((\\d+)\\)").search(rest)
			if others:
				ops.append({"op": "learn", "skill": int(others.get_string(1)), "ids": [], "exclude": ids, "named": _re(_NAMED).search(rest) != null})
		return ops
	# for (var j = 1; j < $dataActors.length 或 999; j++) { [if (名字非空)] …actor(j)…learnSkill(N) / forgetSkill(N) }
	var head := _re("^for\\s*\\(\\s*(?:var|let)\\s+j\\s*=\\s*1\\s*;\\s*j\\s*<\\s*(\\$dataActors\\.length|\\d+)\\s*;\\s*j\\+\\+\\s*\\)\\s*\\{(.*)\\}$").search(flat.strip_edges().trim_prefix("var j = $gameParty._targetActorId;").strip_edges())
	if head == null:
		return []
	var body := head.get_string(2)
	# 极尽升华（CE1388～1390）：if (actor.hasSkill(A)) { actor.forgetSkill(A); actor.learnSkill(B); }——会 A 的所有角色（在队不在队都算）换成 B
	var upgrade := _re("^\\s*var\\s+actor\\s*=\\s*\\$gameActors\\.actor\\(j\\);\\s*if\\s*\\(\\s*actor\\.hasSkill\\((\\d+)\\)\\s*\\)\\s*\\{\\s*actor\\.forgetSkill\\(\\1\\);\\s*actor\\.learnSkill\\((\\d+)\\);\\s*\\}\\s*$").search(body)
	if upgrade:
		return [{"op": "replace", "from": int(upgrade.get_string(1)), "skill": int(upgrade.get_string(2)), "ids": [], "exclude": [], "named": false}]
	var calls := _re("(forgetSkill|learnSkill)\\((\\d+)\\)").search_all(body)
	# CE1431／1432 的 if(actor)：actor(j) 为空只在没有该角色数据时，角色操作本来就只落到有数据的角色（沙僧二审 S2-1-02）
	# 名字检查有带空格与不带空格两种（CE1442 洪荒诅咒写 if($dataActors[j].name!='')）
	var plain := _re("if\\s*\\(\\s*" + _NAMED + "\\s*\\)").sub(body, "", true).replace("if(actor)", "").replace("if (actor)", "")
	if calls.is_empty() or _re("\\b(if|else)\\b").search(plain):
		return []
	var named := _re(_NAMED).search(body) != null
	var out := []
	for call in calls:
		out.append({"op": "forget" if call.get_string(1) == "forgetSkill" else "learn", "skill": int(call.get_string(2)), "ids": [], "exclude": [], "named": named})
	return out


## from 处是「{」：返回 [括号里的内容, 右括号之后的位置]
static func _block(js: String, from: int) -> Array:
	var depth := 0
	for i in range(from, js.length()):
		if js[i] == "{":
			depth += 1
		elif js[i] == "}":
			depth -= 1
			if depth == 0:
				return [js.substr(from + 1, i - from - 1), i + 1]
	return [js.substr(from + 1), js.length()]


## 去掉 // 行注释（引号里的 // 不算，如提示文字里的网址）
static func _strip_comments(code: String) -> String:
	var out := []
	for line in code.split("\n"):
		var quote := ""
		var cut := line.length()
		var i := 0
		while i < line.length():
			var ch := line[i]
			if quote != "":
				if ch == "\\":
					i += 1
				elif ch == quote:
					quote = ""
			elif ch == "'" or ch == "\"":
				quote = ch
			elif ch == "/" and i + 1 < line.length() and line[i + 1] == "/":
				cut = i
				break
			i += 1
		out.append(line.substr(0, cut))
	return "\n".join(out)


## 三阶漫画动画中途跳过后的精准补播（T430，分镜 v0.5 第 4.2 节）：
## 按 XRift3Anim.missed_lines 顺序逐句调用 host.show_message，头像／背景／位置与原版 rift.gd:306-341 逐项对齐；播完清空。
static func _replay_rift3_missed(interp) -> void:
	if XRift3Anim.missed_lines.is_empty():
		return
	var keys: Array[String] = XRift3Anim.missed_lines.duplicate()
	if interp == null or interp.host == null or not is_instance_valid(interp.host) or not interp.host.has_method("show_message"):
		XRift3Anim.missed_lines.clear()
		return
	var actor := XDB.rec("Actors", XRift.XUFENG_ACTOR)
	var fn := str(actor.get("faceName", ""))
	var fi := int(actor.get("faceIndex", 0))
	for k in keys:
		if (interp.has_method("is_cancelled") and interp.is_cancelled()) or not is_instance_valid(interp.host):
			break
		if not XRift.RIFT3_LINES.has(k):
			continue
		var line := XRift.rift3_line(k)
		var msg: Dictionary
		if k == "whisper":
			msg = {"face": "", "index": 0, "background": 1, "position": 1, "lines": [line]}
		elif k == "after":
			msg = {"face": "", "index": 0, "background": 2, "position": 1, "lines": [line]}
		else:
			msg = {"face": fn, "index": fi, "background": 0, "position": 2, "lines": [line]}
		await interp.host.show_message(msg)
	XRift3Anim.missed_lines.clear()


## 安全取宿主换图序号：CensusHost 等替身宿主无 map_serial，Object.get 返回 null，严禁直接 int(null)
static func _host_map_serial(host) -> int:
	if host == null or not is_instance_valid(host):
		return -1
	var raw = host.get("map_serial")
	return int(raw) if raw is int or raw is float else -1


## 四阶利姆露现身漫画中途跳过后的精准补播（T754 卡 5；分镜 v0.3 §4.1、大厅 v0.5 §4.2）：
## 按 XRift4Anim.missed_lines 顺序逐句调用 host.show_message，头像／背景／位置与 rift.gd:540-585 逐项对齐；
## 严守天启篇隔离；补播仍在三阶大厅上进行（紧接其后才是 transformLobby 9 秒实机变身）；播完清空 missed_lines。
static func _replay_rift4_missed(interp) -> void:
	if XState.current == null or XTianqi.active(XState.current):
		XRift4Anim.missed_lines.clear()
		return
	if XRift4Anim.missed_lines.is_empty():
		return
	var keys: Array[String] = XRift4Anim.missed_lines.duplicate()
	if interp == null or interp.host == null or not is_instance_valid(interp.host) or not interp.host.has_method("show_message"):
		XRift4Anim.missed_lines.clear()
		return
	var actor := XDB.rec("Actors", XRift.RIMURU_ACTOR)
	var fn := str(actor.get("faceName", "利姆鲁"))
	var fi := int(actor.get("faceIndex", 0))
	for k in keys:
		if (interp.has_method("is_cancelled") and interp.is_cancelled()) or not is_instance_valid(interp.host):
			break
		if not XRift.RIFT4_LINES.has(k):
			continue
		var line := XRift.rift4_line(k)
		var msg: Dictionary
		if k == "whisper":
			msg = {"face": "", "index": 0, "background": 1, "position": 1, "lines": [line]}
		elif k == "after":
			msg = {"face": "", "index": 0, "background": 2, "position": 1, "lines": [line]}
		else:
			msg = {"face": fn, "index": fi, "background": 0, "position": 2, "lines": [line]}
		await interp.host.show_message(msg)
	XRift4Anim.missed_lines.clear()
