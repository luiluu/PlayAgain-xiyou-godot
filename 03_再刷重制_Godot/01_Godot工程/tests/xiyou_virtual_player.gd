extends Node
## 虚拟玩家专项（原型）：让 tests/virtual_player/virtual_player.gd 只靠按键从标题玩起，
## 看它能不能自己开局、进大厅、调查事件、走到别的地图、打完一场战斗，中途不卡死、不变量不破。
## 运行：godot --path <工程> res://tests/xiyou_virtual_player.tscn [-- --vp-seed=<数> --vp-ticks=<步数> --vp-goals=a,b --vp-out=<目录> --vp-verbose --vp-free]
## --vp-free：不设目标、跑满步数、只要没卡死没破不变量就算过（长跑／换种子找问题用）。
## 存档与设置都写在 user://test_virtual_player/<种子>，跑完删除；不读写真实存档。

const VP := preload("res://tests/virtual_player/virtual_player.gd")
## 机器人的养成助手（virtual_player.gd 里用）。选测按「哪个测试引用了它」找场景，这里引用一次，改它时才会选中本专项
const VP_GROWTH := preload("res://tests/virtual_player/vp_growth.gd")
const WALK := preload("res://tests/virtual_player/vp_line_walk.gd")
const VP_LOGIC := preload("res://tests/virtual_player/vp_battle_logic.gd")
## 默认目标只放每次都走得到的（探索带随机，同一个种子两次跑的路线也不完全一样：开局阵容、游戏自己的随机数没固定）；
## 想看它打没打上战斗：--vp-goals=title,in_game,second_map,battle_finished（走不到就跑满步数判失败）
const DEFAULT_GOALS := ["title", "new_game_pressed", "in_game", "event_tried", "choice_made", "second_map"]

var results: Array = []
var _clock := []


func _ready() -> void:
	if has_meta("runner"):
		if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "xiyou_virtual_player"):  # T689：虚拟玩家长跑也是量数，一律关测试模式
			return
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return a.substr(name.length() + 1)
	return default


## 给人看的小结（云端运行页摘要用）
func _summary(rep: Dictionary) -> String:
	var lines := ["## 虚拟玩家（%s，种子 %d）" % ["爬塔" if rep.mode == "climb" else "逛图", int(rep.seed)], ""]
	if rep.mode == "climb":
		lines.append("- 爬到：**第 %d 层**（已通过 %d 层）" % [int(rep.floor), maxi(0, int(rep.floor) - 1)])
		if int(rep.get("pass_after", 0)) > 0:
			lines.append("- **量数局**：守层者输满 %d 次就放水通过（血压到 1）。放水的层：%s" % [int(rep.pass_after), str(rep.gifted_floors) if not rep.gifted_floors.is_empty() else "无"])
		if int(rep.debug_floor) > 0 or not rep.debug_items.is_empty():
			lines.append("- **调试局**：层数直接改成了 %d、开局给了物品 %s，结果不算正常通关" % [int(rep.debug_floor), str(rep.debug_items)])
		lines.append("- 开局阵容：%s%s" % [str(rep.lineup), "" if rep.fixed_random else "（随机没有固定）"])
		lines.append("- 收工原因：%s" % (str(rep.climb_stop) if rep.climb_stop != "" else "步数用完或达到目标"))
		lines.append("- 全灭 %d 次，挂机练级 %d 场，队伍等级 %s" % [int(rep.defeats), int(rep.grind_battles), str(rep.levels)])
		lines.append("- 去装备页 %d 次，一共换上 %d 件装备" % [int(rep.equip_passes), int(rep.equip_changes)])
		lines.append("- 副本：进了 %d 次，打倒首领 %d 次，在副本里全灭或僵局 %d 次" % [int(rep.dungeon_runs), int(rep.dungeon_kills), int(rep.dungeon_defeats)])
		if int(rep.stalemates) > 0:
			lines.append("- **僵局 %d 场**（打了 40 回合以上还分不出胜负，当成打不过放弃）" % int(rep.stalemates))
		for f in rep.farm_block:
			lines.append("  - 第 %s 层不再刷副本：%s" % [str(f), str(rep.farm_block[f])])
		var g: Dictionary = rep.growth
		if not g.is_empty():
			lines.append("- 养成：真气 %s，境界 %s，抽奖券 %d，肝帝积分 %d" % [str(g.zhenqi), "、".join(g.realms), int(g.tickets), int(g.points)])
			var m: Dictionary = g.get("materials", {})
			if not m.is_empty():
				lines.append("- 宝珠：身上镶了 %d 颗，背包里神秘珠 %d、残片 %d；种族阶位 %s，进阶石 %s；抽奖 %d 次" % [int(m.gems), int(m.pearls), int(m.fragments), str(m.race_ranks), str(m.stones), int(g.get("lottery_draws", 0))])
			var fb: Dictionary = g.get("fabao", {})
			if not fb.is_empty():
				lines.append("- 法宝：当层上限 %s；出战的人身上 %s" % [str(int(fb.cap)) if int(fb.cap) > 0 else "不限", "、".join(fb["items"].map(func(x): return "%s %d 级" % [str(x.name), int(x.level)])) if not fb["items"].is_empty() else "没有法宝"])
			lines.append("- 花钱：买了 %d 件，用掉书和丹药 %d 个，喂法宝 %d 次，收工时金币 %d" % [int(g.get("spend_buys", 0)), int(g.get("spend_uses", 0)), int(g.get("fabao_feeds", 0)), int(g.get("gold", 0))])
			lines.append("- 第六轮养成：用掉捡到的书和盒子 %d 个；角色进阶 %d 次（出战的人各 %s 阶，手里魂灯 %d）；换人道意志碎片 %d 次（剩 %d 个）；整队 %d 次，出战栏 %s；见面礼交了 %s 层、交不起 %s 层" % [int(g.get("bag_uses", 0)), int(g.get("advances", 0)), str(g.get("advance_ranks", [])), int(g.get("lamps", 0)), int(g.get("fragment_buys", 0)), int(g.get("fragments", 0)), int(g.get("formations", 0)), str(g.get("slots", [])), str(g.get("greet_paid", [])), str(g.get("greet_failed", []))])
		if not rep.growth_log.is_empty():
			lines.append("- 养成动作 %d 次：%s" % [rep.growth_log.size(), "；".join(rep.growth_log.slice(0, 12).map(func(x): return "第 %d 层 %s" % [int(x.floor), str(x.what)]))])
	lines.append("- 用了 %d 步、%d 帧、%.1f 分钟，按键 %d 次，战斗 %d 场，对话 %d 条" % [int(rep.ticks), int(rep.frames), float(rep.msec) / 60000.0, int(rep.keys), rep.battles.size(), int(rep.messages)])
	if rep.aborted != "":
		lines.append("- **卡死放弃**：%s" % str(rep.aborted))
	if not rep.stuck.is_empty():
		lines.append("- 卡住过 %d 次（自救后继续）：%s" % [rep.stuck.size(), "、".join(rep.stuck.slice(0, 6).map(func(st): return "第 %d 步 %s" % [int(st.tick), str(st.screen)]))])
	for v in rep.violations:
		lines.append("- %s：%s 角色 %d 数值 %s（第 %d 步，地图 %d）" % ["**出错**" if v.hard else "存疑", str(v.what), int(v.actor), str(v.value), int(v.tick), int(v.map)])
	if rep.mode == "climb" and not rep.floor_log.is_empty():
		lines.append("")
		lines.append("| 层 | 到达（分钟） | 挑战次数 | 全灭 | 练级场数 | 副本首领（倒／进／灭） | 到达时等级 |")
		lines.append("| --- | --- | --- | --- | --- | --- | --- |")
		for r in rep.floor_log:
			lines.append("| %d | %.1f | %d | %d | %d | %d／%d／%d | %s |" % [int(r.floor), float(r.msec) / 60000.0, int(r.get("challenges", 0)), int(r.defeats), int(r.grind_battles),
				int(r.get("dungeon_kills", 0)), int(r.get("dungeon_runs", 0)), int(r.get("dungeon_defeats", 0)), str(r.levels)])
		# 全灭的那几场差多远：敌人开打时的血、收工时剩的血、打到第几回合
		var fights: Array = rep.battles.filter(func(b): return ["全灭", "僵局"].has(b.get("result", "")) and b.has("hp0"))
		if not fights.is_empty():
			lines.append("")
			lines.append("没打赢的战斗（最近 10 场）：")
			for b in fights.slice(-10):
				lines.append("- 第 %d 层 敌群 %d %s：敌人血量 %s → 剩 %s（打掉 %.1f%%），第 %d 回合" % [int(b.get("floor", 0)), int(b.get("troop", 0)), str(b.result), str(int(b.hp0)), str(int(b.get("hp", b.hp0))),
					100.0 * (1.0 - float(b.get("hp", b.hp0)) / maxf(1.0, float(b.hp0))), int(b.get("turn", 0))])
	return "\n".join(lines) + "\n"


## 花钱的规矩（法宝与积分重构后）：法宝经验丹认得出来，摆在店里也不买；有人用得上的装备会买。
## 用一家临时的店（法宝经验丹·究极＋新手戒指），钱和积分给足，买完看背包。
func _check_spend_rules(climb: bool) -> void:
	var st := XState.current
	var map := get_tree().current_scene
	if st == null or not map is XMapScene:
		return
	const PILL := 1987
	_check("spend_knows_fabao_exp_pill", VP_GROWTH.is_fabao_exp_pill(XDB.rec("Items", PILL)) and not VP_GROWTH.is_fabao_exp_pill(XDB.rec("Items", 1685)))
	st.gain_gold(100000)
	st.set_variable(XCasinoBatch.VAR_POINTS, 99999)
	var pills0 := st.item_count(PILL)
	var shop := XShop.new()
	shop.setup([[0, PILL, 0, 0], [2, 3793, 0, 0]], true)
	map.ui.add_child(shop)
	await get_tree().process_frame
	var listed: bool = shop._buy_data().any(func(e): return int(e.kind) == 0 and int(e.gid) == PILL)
	var res: Dictionary = VP_GROWTH.shop(shop, st)
	# 经验丹下架（XFabaoFeed.NO_PILLS）以后店里可能根本不列它：列不列都不能买到
	_check("spend_skips_fabao_exp_pill", st.item_count(PILL) == pills0, [listed, st.item_count(PILL), res.lines])
	if not climb:                        # 爬塔局收工时可能早就戴上了，只在逛图局（新开局的队伍）查
		_check("spend_buys_useful_gear", int(res.bought) >= 1, res.lines)
	# 喂法宝：给第一位出战的人一件 1 级法宝、背包里放几件普通装备，喂完法宝要升级、装备要少（XFabaoFeed 还没合进来时跳过）
	if VP_GROWTH.feed_script() != null:
		var fabao := {}
		var owner: XActor = null
		st.gain_gear("armor", 13, 1)   # 大罗剑胎（法宝）
		var bag: Array = st.gear.filter(func(g): return XMagicWeapon.is_magic(g))
		owner = st.battle_members()[0]
		var slot: int = owner.equip_slots().find(int(bag[0].get("etypeId", 0))) if not bag.is_empty() else -1
		if slot >= 0:                    # 测试摆放：直接放进法宝格（这位角色平时能不能戴不在这里查）
			fabao = bag[0]
			st.lose_gear(fabao, false)
			owner.equips[slot] = fabao
		if not fabao.is_empty() and XMagicWeapon.level_of(fabao) < XMagicWeapon.max_level(fabao):
			st.gain_gear("armor", 3793, 6)
			var lv0 := XMagicWeapon.level_of(fabao)
			var bag0 := st.gear.size()
			var fed: Array = VP_GROWTH.feed_fabao(st)
			_check("feed_fabao_levels_up", not fed.is_empty() and st.gear.size() < bag0 and XMagicWeapon.level_of(fabao) > lv0, [fed, lv0, owner.actor_id])
	shop.queue_free()
	await get_tree().process_frame


## T432 回归断言：① 走去塔门途中（未到门前）不触发 _door_idle，真到门前连点超过 DOOR_IDLE_MAX 才触发；
## ② 同一回大厅希禾抽奖达 LOTTERY_ROUNDS_MAX 轮后停止继续抽，换战斗计数后恢复（防撞 msg_loop_limit=80）。
func _check_guard_regressions() -> void:
	var b := VP.new()
	var walked_hit := false
	for i in 50:
		if b._bump_door_idle([28, 100], false):
			walked_hit = true
	var arrive_before := false
	for i in VP.DOOR_IDLE_MAX:
		if b._bump_door_idle([28, 100], true):
			arrive_before = true
	var arrive_over: bool = b._bump_door_idle([28, 100], true)
	_check("door_idle_counts_arrived_only", not walked_hit and not arrive_before and arrive_over,
		[walked_hit, arrive_before, arrive_over, b._door_idle])
	var can_before := true
	for i in VP.LOTTERY_ROUNDS_MAX:
		if not b._lottery_can_round([22, 50]):
			can_before = false
		b._lottery_mark_round([22, 50])
	var blocked_at_cap: bool = not b._lottery_can_round([22, 50])
	var reset_next_sig: bool = b._lottery_can_round([22, 51])
	_check("lottery_round_cap_prevents_msg_loop", can_before and blocked_at_cap and reset_next_sig and VP.LOTTERY_ROUNDS_MAX < b.msg_loop_limit,
		[can_before, blocked_at_cap, reset_next_sig, b._lottery_rounds])
	b.free()


## T995 验收断言：10 条自动养成线（真升上去了、材料真少了、材料不够不升）＋智能换装不看品质＋阵容按难度合法不塞超强者
func _check_t995_growth_and_rules() -> void:
	var prev_state := XState.current
	var host := Control.new()
	get_tree().root.add_child(host)
	var lineup := [1, 2, 4, 5, 3]  # 狗逍遥/绿司机/窃格瓦拉·周/小痔/艾坤（寻常合法：无超强者）
	var s := XTianqi.start_new_game(3, "xunchang", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = XTianqi.HALL_MAP
	s.flags.tianqi["line"] = "famine"
	XState._become_current(s)
	var a1: XActor = s.actor(1)
	a1.change_level(80)
	for m in s.battle_members():
		m.change_level(80)
	VP_GROWTH.clear_equip_cache()

	# 1. 技能升级：真实释放满次升级 + 5★ 精通书消耗升级（无书不升）
	s.set_variable(20, 6)  # 6 层上限 5 级
	var sk_id := 101  # 狗逍遥御剑术
	if not a1.skill_ids.has(sk_id):
		a1.learn_skill(sk_id)
	var lv0 := XSkillMastery.level(a1, sk_id)
	var need := XTianqiSkillLevel.need(lv0 + 1)
	var sk_rec := XDB.rec("Skills", sk_id)
	for _i in maxi(0, need - 1):
		XSkillMastery.record(a1, sk_rec)
		XSkillMastery.all_actions_end(a1)
	var lv_before_full := XSkillMastery.level(a1, sk_id)
	XSkillMastery.record(a1, sk_rec)
	XSkillMastery.all_actions_end(a1)
	var lv_after_full := XSkillMastery.level(a1, sk_id)
	# 精通书（1876 弹幕射击精通）：无书不升，有 1 本时消耗 1 本
	var mbook := 1876
	s.gain_item(mbook, -s.item_count(mbook))
	var su_empty: Array = await VP_GROWTH.upgrade_skills(s, host)
	s.gain_item(mbook, 1)
	var mb0 := s.item_count(mbook)
	var su_used: Array = await VP_GROWTH.upgrade_skills(s, host)
	_check("t995_skill_upgrade",
		lv_before_full == lv0 and lv_after_full == lv0 + 1 and su_empty.is_empty() and s.item_count(mbook) == mb0 - 1 and not su_used.is_empty(),
		[lv0, lv_before_full, lv_after_full, mb0, s.item_count(mbook), su_used])

	# 2. 修炼：精魂不够不升，给足精魂后真升上去且精魂真扣
	s.set_variable(20, 6)  # 每 3 层开 1 级 → 开到 2 级
	s.gold = 0
	var tr_poor: Array = VP_GROWTH.train(s, 0.0)
	var tlv_poor := XTianqiMoney.training_level(s, 2)
	var tcost := XTianqiMoney.training_price(s, 1)
	s.gold = tcost + 50
	var g0_tr := int(s.gold)
	var tr_ok: Array = VP_GROWTH.train(s, 0.0)
	_check("t995_training",
		tr_poor.is_empty() and tlv_poor == 0 and XTianqiMoney.training_level(s, 2) >= 1 and int(s.gold) == g0_tr - tcost and not tr_ok.is_empty(),
		[tlv_poor, XTianqiMoney.training_level(s, 2), g0_tr, int(s.gold), tcost, tr_ok])

	# 3. 法宝浸染：异源不够不升，给足异源后出战主力本命品阶真升且异源真扣
	var lead: XActor = VP_GROWTH.fighters_by_offense(s)[0]
	var lid := int(lead.actor_id)
	XTianqiJinran.ensure_bound(s, lid, true)
	var jitem = XTianqiJinran.bound_item(s, lid)
	var jmat := XTianqiJinran.material_id()
	s.gain_item(jmat, -s.item_count(jmat))
	var jtier0 := int(XTianqiJinran.state_of(jitem).get("tier", 1))
	var jr_poor: Array = VP_GROWTH.jinran(s)
	var jtier_poor := int(XTianqiJinran.state_of(jitem).get("tier", 1))
	var jcost := XTianqiJinran.step_cost(2)
	s.gain_item(jmat, jcost)
	var jmat0 := s.item_count(jmat)
	XTianqiJinran.ok_tape = [0]
	var jr_ok: Array = VP_GROWTH.jinran(s)
	XTianqiJinran.ok_tape = []
	var jtier_after := int(XTianqiJinran.state_of(jitem).get("tier", 1))
	_check("t995_jinran",
		jitem != null and jmat > 0 and jtier_poor == jtier0 and jtier_after == jtier0 + 1 and s.item_count(jmat) == jmat0 - jcost and not jr_ok.is_empty(),
		[lid, jtier0, jtier_poor, jtier_after, jmat0, s.item_count(jmat), jcost, jr_poor, jr_ok])

	# 4. 符文之语：缺符石不动，凑齐 3 颗 300 号符石（曜日）真做成且符石真少 3 颗
	s.set_variable(20, 6)
	var rw_wpn := XGear.create("weapon", 1, s)
	rw_wpn["upgradeSlots"] = 3
	rw_wpn["originalUpgradeSlots"] = 3
	s.gear.append(rw_wpn)
	XEquipment.change(s, a1, 0, rw_wpn)
	s.gain_item(300, -s.item_count(300))
	s.gain_item(300, 2)
	var rw_short: Array = VP_GROWTH.runewords(s)
	var st_short := s.item_count(300)
	s.gain_item(300, 1)  # 补齐第 3 颗
	var rw_ok: Array = VP_GROWTH.runewords(s)
	_check("t995_runewords",
		rw_short.is_empty() and st_short == 2 and not XTianqiRunewords.active_of(a1, s).is_empty() and s.item_count(300) == 0 and not rw_ok.is_empty(),
		[st_short, s.item_count(300), XTianqiRunewords.active_of(a1, s).get("name", ""), rw_ok])

	# 5. 宝珠：无材料不镶；给神秘珠＋高阶珠后真升阶替换、神秘珠与背包宝珠真少
	var orb_eq: Dictionary = a1.equips[0]
	orb_eq["augmentSlots"] = [XOrbs.WEAPON_TYPE]
	orb_eq["augmentSlotEnable"] = [true]
	orb_eq["augmentSlotItems"] = [XOrbs.NONE]
	var fam0_ids: Array = XOrbs.config().families[0].ids
	var gem_r1 := int(fam0_ids[0])
	var gem_r3 := int(fam0_ids[2])
	var pearl_id := int(XOrbs.config().bands[0].itemId)
	for gid in [gem_r1, gem_r3, pearl_id]:
		s.gain_item(gid, -s.item_count(gid))
	var ob_empty: Array = VP_GROWTH.orbs(s)
	var slot_empty := XOrbs.gem_in_slot(orb_eq, 0).is_empty()
	s.gain_item(gem_r1, 1)
	VP_GROWTH.orbs(s)
	var rank_after_r1 := int(XOrbs.spec_of(XOrbs.gem_in_slot(orb_eq, 0)).get("rank", 0))
	s.gain_item(gem_r3, 1)
	s.gain_item(pearl_id, 1)
	var p0 := s.item_count(pearl_id)
	var g3_0 := s.item_count(gem_r3)
	var ob_up: Array = VP_GROWTH.orbs(s)
	var rank_after_r3 := int(XOrbs.spec_of(XOrbs.gem_in_slot(orb_eq, 0)).get("rank", 0))
	_check("t995_orbs",
		ob_empty.is_empty() and slot_empty and rank_after_r1 == 1 and rank_after_r3 == 3 and s.item_count(pearl_id) < p0 and s.item_count(gem_r3) < g3_0 and not ob_up.is_empty(),
		[slot_empty, rank_after_r1, rank_after_r3, p0, s.item_count(pearl_id), g3_0, s.item_count(gem_r3)])

	# 6. 七印揭印换装：32 层无印屑无封件不动；给足印屑后真扣印屑、真解封并经智能换装穿上
	s.set_variable(20, 32)
	XTianqiQiyin.sync(s)
	XTianqiQiyin.progress(s).bag.clear()
	XTianqiQiyin.progress(s).shards = 0
	var qy_empty: Array = VP_GROWTH.qiyin(s)
	var worn_before := XTianqiQiyinEquip.worn(s).size()
	var set_cost := int(XTianqiQiyinDrop.data().get("exchange", {}).get("set", 10))
	XTianqiQiyin.progress(s).shards = set_cost
	var qy_ok: Array = VP_GROWTH.qiyin(s)
	var worn_after := XTianqiQiyinEquip.worn(s).size()
	_check("t995_qiyin",
		qy_empty.is_empty() and XTianqiQiyin.shards(s) == 0 and worn_after > worn_before and not qy_ok.is_empty(),
		[set_cost, XTianqiQiyin.shards(s), worn_before, worn_after, qy_ok])

	# 7. 号卷：无卷不学；有初号卷（1654）时真学会且物品真减 1，第 2 张不重复学
	var t_item := 1654
	s.gain_item(t_item, -s.item_count(t_item))
	var tp_empty: Array = await VP_GROWTH.trumpet(s, host)
	s.gain_item(t_item, 2)
	var tp_ok: Array = await VP_GROWTH.trumpet(s, host)
	var learned_t1 := s.battle_members().filter(func(m): return XTianqiTrumpet.has(m, 1)).size()
	_check("t995_trumpet",
		tp_empty.is_empty() and learned_t1 == 1 and s.item_count(t_item) == 1 and not tp_ok.is_empty(),
		[learned_t1, s.item_count(t_item), tp_ok])

	# 8. 秘籍格：有空位真学入并扣书；满格钱不够不封不学，给足精魂先封印（精魂真少）再学更强新书
	var s_low_item := 2231  # 《玄天功》入门 (tier 1, skill 7136)
	var s_high_item := 0
	var s_high_sid := 0
	XTianqiSecrets._ensure_index()
	for sid in XTianqiSecrets._gongfa_by_skill:
		var sp: Dictionary = XTianqiSecrets._gongfa_by_skill[sid]
		if not bool(sp.get("banned", false)) and int(sp.get("only_actor", 0)) == 0 and int(sp.get("tier", 0)) >= 3 and str(sp.get("school", "")) != "xuantian" and int(sp.get("item", 0)) > 0:
			s_high_item = int(sp.item)
			s_high_sid = int(sid)
			break
	var used0 := 0
	for m in s.battle_members():
		used0 += XTianqiSecrets.used_slots(m, s)
	s.gain_item(s_low_item, 1)
	var sc_ok1: Array = await VP_GROWTH.secrets(s, host)
	var used1 := 0
	for m in s.battle_members():
		used1 += XTianqiSecrets.used_slots(m, s)
	# 填满所有出战角色的剩余秘籍格，验证满格封印换书
	for m in s.battle_members():
		var cap_m := XTianqiSecrets.limit(m, s)
		for sid in XTianqiSecrets._gongfa_by_skill:
			var sp: Dictionary = XTianqiSecrets._gongfa_by_skill[sid]
			if XTianqiSecrets.used_slots(m, s) >= cap_m:
				break
			if not bool(sp.get("banned", false)) and int(sp.get("only_actor", 0)) == 0 and int(sp.get("tier", 0)) == 1 and str(sp.get("school", "")) != "xuantian" and int(sid) != s_high_sid and not m.skill_ids.has(int(sid)):
				m.learn_skill(int(sid))
	s.gold = 0
	s.gain_item(s_high_item, 1)
	var sc_poor: Array = await VP_GROWTH.secrets(s, host)
	var sealed_poor := 0
	for m in s.battle_members():
		sealed_poor += XTianqiSecrets.sealed_ids(m, s).size()
	var scost := XTianqiSecrets.seal_cost(s, lead)
	s.gold = scost + 100
	var g0_sc := int(s.gold)
	var sc_swap: Array = await VP_GROWTH.secrets(s, host)
	var sealed_after := 0
	var has_high := false
	for m in s.battle_members():
		sealed_after += XTianqiSecrets.sealed_ids(m, s).size()
		if m.skill_ids.has(s_high_sid):
			has_high = true
	_check("t995_secrets",
		used1 == used0 + 1 and s.item_count(s_low_item) == 0 and s_high_item > 0
		and sealed_poor == 0 and sealed_after >= 1
		and has_high and s.item_count(s_high_item) == 0 and int(s.gold) == g0_sc - scost,
		[used0, used1, sealed_poor, sealed_after, has_high, s.item_count(s_high_item), g0_sc, int(s.gold), scost, sc_ok1, sc_poor, sc_swap])

	# 9. 道法：未立境不悟；立境到不染(1)后领悟道法（待悟槽 1→0、道法 0→1），且大厅改选境支真扣精魂（钱不够不改）
	var df_none: Array = VP_GROWTH.daofa(s)
	var df_cnt0 := XTianqiBrandRealm.daofa_learned_count(a1, s)
	XTianqiBrand.carve(a1)
	XZhenqi.data(a1)["brand_realm"] = 1
	var pend0 := XTianqiBrandRealm.pending_daofa_slots(a1, s).size()
	var df_ok: Array = VP_GROWTH.daofa(s)
	var df_cnt1 := XTianqiBrandRealm.daofa_learned_count(a1, s)
	var pend1 := XTianqiBrandRealm.pending_daofa_slots(a1, s).size()
	# 改选境支扣精魂
	var cur_bkey := str(XTianqiBrandRealm.branch_of(a1, 1).get("key", ""))
	var alt_bkey := ""
	for b in XTianqiBrandRealm.branches(1):
		if str(b.get("key", "")) != cur_bkey:
			alt_bkey = str(b.get("key", ""))
			break
	var bprice := XTianqiBrandRealm.price(s, a1, 1)
	s.gold = 0
	var sw_poor := XTianqiBrandRealm.choose(s, a1, 1, alt_bkey)
	s.gold = bprice + 10
	var sw_ok := XTianqiBrandRealm.choose(s, a1, 1, alt_bkey)
	_check("t995_daofa",
		df_none.is_empty() and df_cnt0 == 0 and pend0 == 1 and df_cnt1 == 1 and pend1 == 0
		and not df_ok.is_empty() and sw_poor != "" and sw_ok == "" and int(s.gold) == 10 and str(XTianqiBrandRealm.branch_of(a1, 1).get("key", "")) == alt_bkey,
		[df_cnt0, pend0, df_cnt1, pend1, bprice, sw_poor, sw_ok, int(s.gold)])

	# 10. 深渊：深渊商人现身时战利品点不够不抽；给足 20 点真抽出装备且战利品点真扣 10 点
	var ab_map := 37  # 13 层深渊图
	s.map_id = ab_map
	XAbyssMerchant.on_map_setup(s, XTianqi.HALL_MAP, ab_map)
	var ab_run: Dictionary = XAbyssMerchant.run(s)
	var ab_key := XAbyssMerchant.layer_key(ab_map)
	ab_run["claimed"] = true
	ab_run["appeared"] = true
	ab_run["identity"] = {"key": ab_key, "kind": "深渊商人", "map": ab_map, "high": false}
	ab_run["pool"] = (XAbyssMerchant.route(ab_map).get("pool", []) as Array).duplicate(true)
	XAbyssMerchant.ledger(s).balances[ab_key] = 0
	var gear0_ab := XTianqi.all_gear(s).size()
	var ab_poor: Array = VP_GROWTH.abyss(s)
	XAbyssMerchant.ledger(s).balances[ab_key] = 10  # 寻宝 10 点
	var ab_ok: Array = VP_GROWTH.abyss(s)
	var gear1_ab := XTianqi.all_gear(s).size()
	var bal_after := XAbyssMerchant.balance(s, ab_key)
	_check("t995_abyss",
		ab_poor.is_empty() and gear1_ab == gear0_ab + 1 and bal_after == 0 and not ab_ok.is_empty(),
		[gear0_ab, gear1_ab, bal_after, ab_ok])

	# 11. 换装按智能评分，不盲目看品质：高品质低属性白板 vs 低品质高属性高评分，必选低品质高评分那件
	s.map_id = XTianqi.HALL_MAP
	var fit_wid := 1
	for wr in XDB.table("Weapons"):
		if wr is Dictionary and int(wr.get("id", 0)) > 0:
			var cand := XGear.template("weapon", int(wr.id))
			if XEquipment.fits(a1, 0, cand) and not XEquipment.is_exclusive(cand):
				fit_wid = int(wr.id)
				break
	var hi_q := XGear.template("weapon", fit_wid)
	hi_q["instanceId"] = "xg:t995_hiq"
	hi_q["name"] = "神话低攻测试剑"
	hi_q["params"] = [0, 0, 10, 0, 0, 0, 0, 0]
	hi_q["traits"] = []
	hi_q["meta"] = {"quality": "12"}
	var lo_q := XGear.template("weapon", fit_wid)
	lo_q["instanceId"] = "xg:t995_loq"
	lo_q["name"] = "普通高攻测试剑"
	lo_q["params"] = [0, 0, 900, 0, 0, 0, 0, 0]
	lo_q["traits"] = [{"code": 22.0, "dataId": 2.0, "value": 0.25}]
	lo_q["meta"] = {"quality": "0"}
	XEquipment.change(s, a1, 0, null)
	s.gear = [hi_q, lo_q]
	VP_GROWTH.clear_equip_cache()
	VP_GROWTH.equip_direct(s)
	var worn_id := str(a1.equips[0].get("instanceId", "")) if a1.equips[0] is Dictionary else ""
	_check("t995_smart_equip_not_quality", worn_id == "xg:t995_loq", [fit_wid, worn_id, XQuality.grade(hi_q), XQuality.grade(lo_q)])

	# 12. 阵容按难度合法，不塞超强者（寻常 super_cap=0：即使强塞超强者入队/上场位，整队必踢出并合法；抽角色不选超强者）
	var super_id := 0
	for sid_sup in XTianqi.pool("zhengdao")[XTier.SUPER]:
		if not s.party.has(int(sid_sup)):
			super_id = int(sid_sup)
			break
	if super_id > 0:
		XTianqi._joining = true
		s.add_actor(super_id)
		XTianqi._joining = false
		s.actor(super_id).change_level(99)
		s.battle_slots[0] = super_id  # 强行塞进上场位，测整队能否合法剔出
	VP_GROWTH.formation(s)
	var front_supers := s.battle_members().filter(func(m): return VP_GROWTH.tier_rank(m.actor_id) == 2).size()
	var helper_is_super := s.helper() != null and VP_GROWTH.tier_rank(s.helper().actor_id) == 2
	var ok_lineup := XTianqi.lineup_ok("xunchang", s.battle_slots.slice(0, 5))
	var draw_pick := VP_GROWTH.draw_choice(["某超强【超强者】", "某强者【强者】", "稍后再选"])
	_check("t995_legal_lineup_no_super",
		super_id > 0 and front_supers == 0 and not helper_is_super and ok_lineup and draw_pick == 1,
		[super_id, s.battle_slots.slice(0, 5), front_supers, helper_is_super, ok_lineup, draw_pick])

	# 13. T995 P1-2：试打缓存反映真实强弱——输后未变强命中缓存，不改等级和装备件数仅修炼/强化变强后必重新真打
	var s_p12 := XTianqi.start_new_game(3, "xunchang", lineup)
	XTianqi.take_pending()
	for id_p12 in lineup:
		XTianqi._joining = true
		s_p12.add_actor(int(id_p12))
		XTianqi._joining = false
	s_p12.map_id = XTianqi.HALL_MAP
	s_p12.flags.tianqi["line"] = "famine"
	XState._become_current(s_p12)
	s_p12.set_variable(20, 17)
	for m_p12 in s_p12.battle_members():
		m_p12.change_level(10)
		m_p12.param_refresh()
	var ff_p12 := preload("res://tests/virtual_player/vp_fastforward.gd").new(null, RandomNumberGenerator.new())
	var p12_w1 := ff_p12.sample(s_p12, 173)
	var p12_r1 := ff_p12.sample_real_runs
	var p12_c1 := ff_p12.sample_cache_hits
	var p12_cached1 := bool(ff_p12.last_sample.get("cached", true))
	var p12_has_turn_peak := ff_p12.last_sample.has("turn_peak_pct") and ff_p12.last_sample.has("peak_pct")
	# 未变强再问：应命中缓存
	ff_p12.sample(s_p12, 173)
	var p12_r2 := ff_p12.sample_real_runs
	var p12_c2 := ff_p12.sample_cache_hits
	var p12_cached2 := bool(ff_p12.last_sample.get("cached", false))
	# 不改等级与装备件数，仅给修炼升级：必须重打，real_runs + 1、cached == false
	s_p12.gold = 999999
	var tr_p12: Array = VP_GROWTH.train(s_p12)
	ff_p12.sample(s_p12, 173)
	var p12_r3 := ff_p12.sample_real_runs
	var p12_c3 := ff_p12.sample_cache_hits
	var p12_cached3 := bool(ff_p12.last_sample.get("cached", true))
	XState._become_current(s)
	_check("t995_sample_cache_invalidates_on_growth",
		not p12_w1 and p12_r1 == 1 and p12_c1 == 0 and not p12_cached1 and p12_has_turn_peak
		and p12_r2 == 1 and p12_c2 == 1 and p12_cached2
		and not tr_p12.is_empty() and p12_r3 == 2 and p12_c3 == 1 and not p12_cached3,
		[p12_w1, p12_r1, p12_c1, p12_cached1, p12_r2, p12_c2, p12_cached2, tr_p12.size(), p12_r3, p12_c3, p12_cached3])

	# 13b. T995 返修2 P3-5：试打缓存键认出「同门数换一门道法」和「镶入藏气宝珠」
	var a_p35: XActor = s_p12.battle_members()[0]
	var z_p35 := XZhenqi.data(a_p35)
	z_p35["daofa"] = {"lianji": 1}
	var k_df1: String = ff_p12._sample_key(s_p12, 173)
	z_p35["daofa"] = {"hufa": 1}
	var k_df2: String = ff_p12._sample_key(s_p12, 173)
	var cangqi_id := 3007  # 藏气 1 阶宝珠（静态攻防不变，专测缓存键经 XOrbs.gem_in_slot 识别）
	var cangqi_ok := not XOrbs.spec(cangqi_id).is_empty()
	var orb_p35: Dictionary = {}
	for eq_c in a_p35.equips:
		if eq_c is Dictionary and not eq_c.is_empty() and str(eq_c.get("kind", "")) in ["weapon", "armor"]:
			orb_p35 = eq_c
			break
	if orb_p35.is_empty():
		orb_p35 = XGear.template("weapon", fit_wid)
		orb_p35["instanceId"] = "xg:t995_p35_orb"
		s_p12.gear.append(orb_p35)
		XEquipment.change(s_p12, a_p35, 0, orb_p35)
	orb_p35["augmentSlots"] = [XOrbs.slot_of(cangqi_id) if cangqi_id > 0 else XOrbs.WEAPON_TYPE]
	orb_p35["augmentSlotEnable"] = [true]
	orb_p35["augmentSlotItems"] = [XOrbs.NONE]
	var k_orb0: String = ff_p12._sample_key(s_p12, 173)
	if cangqi_id > 0:
		XOrbs.install_to_slot(orb_p35, XDB.rec("Items", cangqi_id), 0)
	var k_orb1: String = ff_p12._sample_key(s_p12, 173)
	_check("t995_sample_key_daofa_swap_and_cangqi_orb",
		k_df1 != k_df2 and cangqi_ok and k_orb0 != k_orb1,
		[k_df1 != k_df2, cangqi_id, cangqi_ok, k_orb0 != k_orb1])

	# 14. T995 P2-3：强化石跳过符石并为符文之语留孔——满包普通强化石＋符石先跑 upgrade_gear，再跑 runewords 必真做成一条
	s.set_variable(20, 10)
	var a_p23: XActor = s.battle_members()[0]
	var fit_wid_p23 := 1
	for wr in XDB.table("Weapons"):
		if wr is Dictionary and int(wr.get("id", 0)) > 0:
			var cand := XGear.template("weapon", int(wr.id))
			if XEquipment.fits(a_p23, 0, cand) and not XEquipment.is_exclusive(cand):
				fit_wid_p23 = int(wr.id)
				break
	var rw_eq_p23 := XGear.template("weapon", fit_wid_p23)
	rw_eq_p23["instanceId"] = "xg:t995_p23_rw"
	rw_eq_p23["upgradeSlots"] = 6
	rw_eq_p23["originalUpgradeSlots"] = 6
	rw_eq_p23["upgrades"] = []
	rw_eq_p23["runewords"] = []
	for m_clr in s.battle_members():
		for sl_clr in m_clr.equips.size():
			if m_clr.equips[sl_clr] is Dictionary:
				m_clr.equips[sl_clr] = null
	s.gear.append(rw_eq_p23)
	XEquipment.change(s, a_p23, 0, rw_eq_p23)
	var rec_p23: Dictionary = XTianqiRunewords.recipe_by_id(3)  # 3 致密（tier 1，3 颗符石，6 层起）
	var mats_p23: Array = rec_p23.get("materials", [])
	for mid in mats_p23:
		s.gain_item(int(mid), 1)
	var plain_stone := 258  # 劣质磨刀石（非符石强化石）
	s.gain_item(plain_stone, 10)
	VP_GROWTH.upgrade_gear(s)
	var slots_after_up := int(rw_eq_p23.get("upgradeSlots", 0))
	var stones_kept := true
	for mid in mats_p23:
		if s.item_count(int(mid)) < 1:
			stones_kept = false
	var rw_p23_log: Array = VP_GROWTH.runewords(s)
	var rw_p23_active := int(XTianqiRunewords.active_of(a_p23, s).get("id", 0))
	_check("t995_upgrade_reserves_runeword_slots_and_stones",
		slots_after_up == 3 and stones_kept and not rw_p23_log.is_empty() and rw_p23_active == 3,
		[slots_after_up, stones_kept, rw_p23_log, rw_p23_active])

	# 14b. T995 返修2 P2-3：两种普通强化石（258+259）与三种普通强化石（258+259+260）连续强化时，预留孔绝不失效填满（去掉实例号键修复必红）
	for st_id in [258, 259, 260]:
		s.gain_item(st_id, -s.item_count(st_id))
	# 两种石头（10 层 6 孔武器，应留 3 孔）
	s.set_variable(20, 10)
	var eq_2st := XGear.template("weapon", fit_wid_p23)
	eq_2st["instanceId"] = "xg:t995_p23_2stones"
	eq_2st["upgradeSlots"] = 6
	eq_2st["originalUpgradeSlots"] = 6
	eq_2st["upgrades"] = []
	eq_2st["runewords"] = []
	s.gear.append(eq_2st)
	XEquipment.change(s, a_p23, 0, eq_2st)
	s.gain_item(258, 6)
	s.gain_item(259, 6)
	VP_GROWTH.upgrade_gear(s)
	var slots_2st := int(eq_2st.get("upgradeSlots", -1))
	_check("t995_upgrade_reserves_two_stones", slots_2st == 3, [slots_2st])

	# 三种石头（16 层 6 孔武器，原 ≥5 孔应留 5 孔）
	for st_id in [258, 259, 260]:
		s.gain_item(st_id, -s.item_count(st_id))
	s.set_variable(20, 16)
	var eq_3st := XGear.template("weapon", fit_wid_p23)
	eq_3st["instanceId"] = "xg:t995_p23_3stones"
	eq_3st["upgradeSlots"] = 6
	eq_3st["originalUpgradeSlots"] = 6
	eq_3st["upgrades"] = []
	eq_3st["runewords"] = []
	s.gear.append(eq_3st)
	XEquipment.change(s, a_p23, 0, eq_3st)
	s.gain_item(258, 6)
	s.gain_item(259, 6)
	s.gain_item(260, 6)
	VP_GROWTH.upgrade_gear(s)
	var slots_3st := int(eq_3st.get("upgradeSlots", -1))
	_check("t995_upgrade_reserves_three_stones", slots_3st == 5, [slots_3st])

	# 15. T995 P3-2：深渊门入口条件检查——未开 13 层副本首领开关（64/65）时不进深渊，开后才开放
	var FF_CLS := preload("res://tests/virtual_player/vp_fastforward.gd")
	s.set_switch(64, false)
	s.set_switch(65, false)
	var door_closed := not FF_CLS.abyss_door_open(s, 37)
	s.set_switch(64, true)
	var door_opened := FF_CLS.abyss_door_open(s, 37)
	_check("t995_abyss_door_check", door_closed and door_opened, [door_closed, door_opened])

	host.queue_free()
	XState._become_current(prev_state)
	VP_GROWTH.clear_equip_cache()


## 走线自己的判法（T988 返修）：停机的那层要有断点；福利漏发、只重复给精魂或积分都要报
func _check_walk_rules() -> void:
	for stop in ["第 1 层找不到守层者（地图 5 一带逛了三轮）", "时间用完", "通关"]:
		var w = WALK.new()
		w.line = "famine"
		w._floor = 1
		w._open_row(XState.current)
		w.climb_stop = stop
		if stop == "通关":
			w.milestones["line_cleared"] = 1
		var rep: Dictionary = w.report()
		var row: Dictionary = rep.walk.rows[0]
		var want := 0 if stop == "通关" else 1
		_check("walk_stop_logged_" + stop.left(4), rep.walk.issues.size() == want and int(row.issues) == want and row.get("passed") == (want == 0), [rep.walk.issues, row])
		w.free()
	var full := {"gold": 5000000, "points": 4500, "2530": 20, "2201": 26}
	for c in [["ok", full, {}, []], ["none", {}, {}, ["没给"]], ["no_points", {"gold": 5000000, "2530": 20, "2201": 26}, {}, ["没给"]],
			["gold_twice", full, {"gold": 5000000}, ["重复给"]], ["points_twice", full, {"points": 4500}, ["重复给"]]]:
		var w = WALK.new()
		if not w.has_method("_judge_welfare"):
			_check("walk_welfare_" + c[0], false, "没有这个判法")
		else:
			w._judge_welfare([101, "开局补给"], c[1])
			w._judge_welfare([101, "开局补给"], c[2])
			_check("walk_welfare_" + c[0], w.issues.map(func(x): return x.kind) == c[3], w.issues)
		w.free()


## 合批 1230a 交叉断言 ②（T976 × T988）：拆门后走线机器人从大厅真走塔门进 20 层，直传地图 116（不遇 453 门卫）打赢守层者 456 过层，钱包首胜到手且自动上锁
func _check_walk_f20_cross() -> void:
	const Kit := preload("res://tests/lib/tq_save_kit.gd")
	var prev_dir := XSave.dir_override
	var prev_cfg := XConfig.path_override
	var sub_dir := "user://test_virtual_player_f20_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sub_dir))
	XSave.dir_override = sub_dir
	XConfig.path_override = sub_dir.path_join("options.json")
	XConfig._loaded_path = ""
	XConfig.whisper_mark("rift1")
	XConfig.whisper_mark("rift2")
	XConfig.whisper_mark("rift3")
	XConfig.whisper_mark("rift4")
	for i in range(1, XSave.SLOTS + 1):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(XSave.path(i)))
	var s: XState = Kit.new_game("xunchang", "war")
	s.map_id = 4
	s.x = 14
	s.y = 25
	s.set_variable(20, 20)
	s.self_switches["4,22,A"] = true
	s.flags.tianqi["draws"] = 6
	XTianqiRewards.grant_seal(s, "war", "opening")
	XTianqiRewards.grant_seal(s, "war", "apostle10")
	XSave.save(1)

	var w: VP = WALK.new()
	w.setup_walk("war", true, [])
	w.rng_seed = 20261230
	w.max_ticks = 8000
	w.settle_ticks = 2000
	w.goals = ["floor_20_cleared"]
	w.resumed_from = "floor_20_cross.json"
	w._story_seen.append("opening")
	get_tree().root.add_child(w)
	var entered := GameApp.enter_mode("xiyou")
	var rep: Dictionary = await w.run()
	var st := XState.current
	var rows20: Array = rep.walk.rows.filter(func(r): return int(r.floor) == 20)
	var row20: Dictionary = rows20[0] if not rows20.is_empty() else {}
	var f20_issues: Array = rep.walk.issues.filter(func(x): return int(x.floor) == 20)
	var wallets: Array = XTianqi.all_gear(st).filter(func(g): return g is Dictionary and str(g.get("kind", "")) == "armor" and int(g.get("base", 0)) == XTianqiDrop.WALLET) if st != null else []
	var f20_maps: Array = row20.get("maps", [])
	var f20_troops: Array = (row20.get("battles", []) as Array).map(func(b): return int(b.troop))
	_check("walk_f20_cleared_no_gate",
		entered and rep.aborted == "" and rep.milestones.has("floor_20_cleared")
		and f20_issues.is_empty() and bool(row20.get("passed", false)) and int(row20.get("errors", 0)) == 0
		and st != null and int(st.variable(20)) == 21
		and f20_maps.has(WALK.FLOOR20_MAP) and not f20_troops.has(WALK.GATE_TROOP) and f20_troops.has(456),
		[rep.aborted, rep.climb_stop, f20_issues, row20, int(st.variable(20)) if st != null else -1])
	_check("walk_f20_wallet_first_and_locked",
		st != null and XTianqiDrop.wallet_claimed(st) and wallets.size() == 1 and XItemMarks.is_locked(st, wallets[0]),
		[XTianqiDrop.wallet_claimed(st) if st != null else false, wallets.size(), wallets[0].get("name", "") if not wallets.is_empty() else ""])
	w.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	for i in range(1, XSave.SLOTS + 1):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(XSave.path(i)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(XConfig.path_override))
	XSave.dir_override = prev_dir
	XConfig.path_override = prev_cfg
	XConfig._loaded_path = ""


func _run() -> void:
	var free: bool = OS.get_cmdline_user_args().has("--vp-free")
	var walk_line := _arg("--vp-line")   # T976 走线：--vp-line=war|death|plague|famine，--vp-real 真打，--vp-lose=opening,10,35
	var bot: VP = WALK.new() if walk_line != "" else VP.new()
	bot.rng_seed = int(_arg("--vp-seed", "20261113"))
	bot.max_ticks = int(_arg("--vp-ticks", "6000"))
	bot.out_dir = _arg("--vp-out")
	bot.snapshot_dir = _arg("--vp-snapshot-dir")
	bot.pass_after = int(_arg("--vp-pass-after", "0"))
	bot.pass_skip_phase = not OS.get_cmdline_user_args().has("--vp-pass-keep-phase")
	if bot.out_dir != "":
		DirAccess.make_dir_recursive_absolute(bot.out_dir)
	bot.verbose = OS.get_cmdline_user_args().has("--vp-verbose")
	bot.equip_enabled = not OS.get_cmdline_user_args().has("--vp-no-equip")
	bot.upgrade_enabled = not OS.get_cmdline_user_args().has("--vp-no-upgrade")
	bot.ff_retry_gate = not OS.get_cmdline_user_args().has("--vp-ff-live-retry")
	bot.autosell_enabled = not OS.get_cmdline_user_args().has("--vp-no-autosell")
	VP_LOGIC.REVIVE = not OS.get_cmdline_user_args().has("--vp-no-revive")   # T328：无画面战斗有人倒下先复活（关＝原自动战斗）
	bot.farm_enabled = not OS.get_cmdline_user_args().has("--vp-no-farm")
	bot.farm_first = int(_arg("--vp-farm-first", "0"))
	bot.fixed_random = not OS.get_cmdline_user_args().has("--vp-loose-random")
	bot.debug_floor = int(_arg("--vp-debug-floor", "0"))
	if OS.get_cmdline_user_args().has("--vp-brand"):
		XTianqiBrand.ENABLED = true  # 天启篇烙印开着跑（T117 数值卡 DoD；T220 起默认就开）
	elif OS.get_cmdline_user_args().has("--vp-no-brand"):
		XTianqiBrand.ENABLED = false  # T220：翻开关前的对照
	for pair in _arg("--vp-debug-items").split(",", false):
		bot.debug_items[int(pair.get_slice(":", 0))] = int(pair.get_slice(":", 1))
	bot.zhenqi_enabled = not OS.get_cmdline_user_args().has("--vp-no-zhenqi")
	bot.brand_enabled = not OS.get_cmdline_user_args().has("--vp-no-carve")
	bot.brand_outputs_only = OS.get_cmdline_user_args().has("--vp-carve-outputs")  # T121：只刻输出
	bot.orbs_enabled = not OS.get_cmdline_user_args().has("--vp-no-orbs")
	bot.race_enabled = not OS.get_cmdline_user_args().has("--vp-no-race")
	bot.lottery_enabled = not OS.get_cmdline_user_args().has("--vp-no-lottery")
	bot.spend_enabled = not OS.get_cmdline_user_args().has("--vp-no-spend")
	bot.feed_enabled = not OS.get_cmdline_user_args().has("--vp-no-feed")
	bot.fabao_enabled = not OS.get_cmdline_user_args().has("--vp-no-fabao")
	bot.bag_enabled = not OS.get_cmdline_user_args().has("--vp-no-bag")
	for id in _arg("--vp-lineup").split(",", false):
		bot.want_lineup.append(int(id))
	bot.lottery_keep = int(_arg("--vp-lottery-keep", "2000"))
	bot.greet_enabled = not OS.get_cmdline_user_args().has("--vp-no-greet")
	bot.blood_enabled = not OS.get_cmdline_user_args().has("--vp-no-blood")
	bot.guard_shop_enabled = not OS.get_cmdline_user_args().has("--vp-no-guard-shop")
	bot.formation_enabled = not OS.get_cmdline_user_args().has("--vp-no-formation")
	bot.advance_enabled = not OS.get_cmdline_user_args().has("--vp-no-advance")
	bot.fragments_enabled = not OS.get_cmdline_user_args().has("--vp-no-fragments")
	# T238 快进：挂机练级、刷副本首领按游戏的结算函数直接发奖（守层者照样实打）；--vp-weak 开局只要弱者；--vp-difficulty=jianxian 选难度
	bot.ff_enabled = OS.get_cmdline_user_args().has("--vp-ff")
	bot.ff_grind_max = int(_arg("--vp-ff-grind", "200"))
	bot.ff_farm_kings = int(_arg("--vp-ff-kings", "3"))
	bot.ff_farm_max = int(_arg("--vp-ff-farm", "12"))
	bot.weak_only = OS.get_cmdline_user_args().has("--vp-weak")
	bot.want_difficulty = _arg("--vp-difficulty")
	bot.climb_max_defeats = int(_arg("--vp-max-defeats", "5"))
	VP_GROWTH.full_score = not OS.get_cmdline_user_args().has("--vp-plain-score")
	bot.ff_inline_retry = not OS.get_cmdline_user_args().has("--vp-ff-lobby-retry")   # T238 第三棒
	bot.direct_shop = not OS.get_cmdline_user_args().has("--vp-walk-shop")   # T272：快进局逛店直接买入
	bot.ff_shop_once = not OS.get_cmdline_user_args().has("--vp-ff-shop-every")   # T238 第三棒
	VP_GROWTH.equip_cache = not OS.get_cmdline_user_args().has("--vp-no-equip-cache")   # T238 第三棒：换装比过的不再比
	# 期四总开关（T130 起 --vp-phase4 对照用）。T220 翻开关后不带参数＝照默认（开）；--vp-no-phase4 拨回关（连熟练度），对照翻开关前
	if OS.get_cmdline_user_args().has("--vp-no-phase4"):
		XTianqiBase.PHASE4 = false
		XTianqiSkills.MASTERY = false
	elif OS.get_cmdline_user_args().has("--vp-phase4"):
		XTianqiBase.PHASE4 = true
	var goals_arg := _arg("--vp-goals")
	bot.mode = _arg("--vp-mode", "explore")
	if walk_line != "":
		bot.setup_walk(walk_line, not OS.get_cmdline_user_args().has("--vp-real"), Array(_arg("--vp-lose").split(",", false)))
	var climb := bot.mode == "climb"
	var floors := int(_arg("--vp-floors", "0"))      # 爬塔：通过这么多层就收工（0＝爬到步数或时间用完）
	if climb:
		free = true
		bot.max_ticks = int(_arg("--vp-ticks", "400000"))
		bot.max_msec = int(float(_arg("--vp-minutes", "0")) * 60000.0)
		bot.max_frames = int(_arg("--vp-frames", "0"))
		bot.settle_ticks = 6000          # 收工时多半在自动战斗里，一场打完要几千步
		bot.goals = ["floor_%d_cleared" % floors] if floors > 0 else []
	else:
		bot.goals = [] if free else (Array(goals_arg.split(",", false)) if goals_arg != "" else DEFAULT_GOALS.duplicate())
	# 独立的存档与设置目录；漩涡过场（约 5000 帧）另有专项，这里标成看过
	# --vp-tag：同一个种子同时跑两局（对比用）时给存档目录加个后缀，免得两局互相读到对方的存档
	XSave.dir_override = "user://test_virtual_player/%d%s" % [bot.rng_seed, _arg("--vp-tag")]
	XConfig.path_override = XSave.dir().path_join("options.json")
	# 上一局被中途杀掉时存档会留在测试目录里，机器人在标题看到存档会去读它：开局前先清掉（只清这个测试目录）
	for i in range(1, XSave.SLOTS + 1):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(XSave.path(i)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(XConfig.path_override))
	# --vp-resume=<存档文件>：从一份存档接着玩（虚拟玩家每层进门前另抄的那份，见 --vp-snapshot-dir 的 saves/）。放进 1 号格，机器人在标题看到有档会读它
	if _arg("--vp-resume") != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(XSave.dir()))
		var err := DirAccess.copy_absolute(_arg("--vp-resume"), ProjectSettings.globalize_path(XSave.path(1)))
		_check("resume_save_copied", err == OK, [_arg("--vp-resume"), err])
		# T238 第三棒：接着爬时把之前放水的层从快照目录的总表 meta/floors_<种子>.json 接过来，测量档的来路才不断
		var rows_path := bot.snapshot_dir.path_join("meta").path_join("floors_%d.json" % bot.rng_seed)
		if bot.snapshot_dir != "" and FileAccess.file_exists(rows_path):
			var rows = JSON.parse_string(FileAccess.get_file_as_string(rows_path))
			if rows is Array:
				for row in rows:
					for x in (row.get("gifted_floors", []) if row is Dictionary else []):
						if not bot.gifted_floors.has(int(x)):
							bot.gifted_floors.append(int(x))
		bot.resumed_from = _arg("--vp-resume").get_file()
	if walk_line != "" and bot.want_difficulty == "zhengdao":   # 证道平时锁着：照本机开证道的测试口子放开，只在这一局
		XTianqi.local_zhengdao_override = XSave.dir().path_join("zhengdao_unlock")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(XSave.dir()))
		FileAccess.open(XTianqi.local_zhengdao_override, FileAccess.WRITE).store_string("1")
	XConfig._loaded_path = ""
	XConfig.whisper_mark("rift1")
	XConfig.whisper_mark("rift2")
	XConfig.whisper_mark("rift3")   # 漩涡三阶段过场（XRift，Map4 EV205：rift2 看过后下一次进大厅就播）同样占住大厅，一并记成看过
	XConfig.whisper_mark("rift4")   # 漩涡四阶段过场（XRift，Map4 EV208：rift3 看过后下一次进大厅就播，T708）同样占住大厅，一并记成看过
	XEnemy.force_roll = 100.0
	_clock = [OS.low_processor_usage_mode_sleep_usec, Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame, Engine.time_scale]
	if DisplayServer.get_name() == "headless":
		OS.low_processor_usage_mode_sleep_usec = 0
		Engine.physics_ticks_per_second = 600
		Engine.max_physics_steps_per_frame = 1   # 一画面帧只走一个逻辑帧：按键按画面帧送达，一帧里跑很多逻辑帧的话按一下方向会走出好几格
		Engine.time_scale = 30.0
	else:
		Engine.time_scale = float(_arg("--vp-speed", "4"))
	seed(bot.rng_seed)
	get_tree().root.add_child(bot)
	_check("enter_xiyou", GameApp.enter_mode("xiyou"))
	var rep: Dictionary = await bot.run()
	_check("not_aborted", rep.aborted == "", rep.aborted)
	_check("settled", rep.settled, rep.final)
	# 硬性不变量（金币、生命为负）算失败；「存疑」的只打印出来给人看
	var hard: Array = rep.violations.filter(func(v): return v.hard)
	_check("no_hard_violations", hard.is_empty(), hard.slice(0, 5))
	for v in rep.violations:
		if not v.hard:
			print("VP_SUSPECT=" + JSON.stringify(v))
	for g in bot.goals:
		_check("goal_" + str(g), rep.milestones.has(g), rep.milestones)
	if free:
		_check("ran_all_ticks_or_done", rep.ticks > 0)
	if climb:
		# 爬不动（打不过、找不到守层者）算失败，让人来看；只是步数或时间用完不算
		_check("climb_not_blocked", rep.climb_stop in ["", "通关"] or rep.climb_stop == "时间用完", rep.climb_stop)
		if floors > 0:
			_check("climb_floors_cleared", rep.milestones.has("floor_%d_cleared" % floors), [rep.floor, rep.climb_stop])
		print("VP_CLIMB=" + JSON.stringify({"floor": rep.floor, "stop": rep.climb_stop, "defeats": rep.defeats, "grind_battles": rep.grind_battles, "levels": rep.levels, "floor_log": rep.floor_log,
			"dungeon": [rep.dungeon_runs, rep.dungeon_kills, rep.dungeon_defeats], "farm_block": rep.farm_block, "growth": rep.growth, "frames": rep.frames}))
	print("VP_CONFIRM_SEEN=" + JSON.stringify(XTianqiLedger.confirm_seen))  # T185：总账守卫确认阶段实际碰到的状态号（只记不报）
	var walk_json := _arg("--vp-walk-json")
	if walk_json != "":
		var wf := FileAccess.open(walk_json, FileAccess.WRITE)
		var wk: Dictionary = rep.walk
		wf.store_string(JSON.stringify({
			"line": walk_line,
			"difficulty": rep.difficulty_key if rep.difficulty_key != "" else bot.want_difficulty,
			"seed": bot.rng_seed,
			"real": bool(wk.get("real", false)),
			"floor": rep.floor,
			"cleared_floor": int(wk.get("cleared_floor", 0)),
			"stop_code": str(wk.get("stop_code", "")),
			"block_code": str(wk.get("block_code", "")),
			"sec": float(wk.get("sec", 0.0)),
			"sample_real_runs": int(wk.get("sample_real_runs", 0)),
			"sample_cache_hits": int(wk.get("sample_cache_hits", 0)),
			"growth_stats": wk.get("growth_stats", {}),
			"rows": wk.rows,
			"issues": wk.issues,
			"saves": wk.saves,
			"lost": wk.lost,
			"cleared": wk.cleared,
			"stop": rep.climb_stop + rep.aborted,
		}))
		wf.close()
	if walk_line != "":
		_check("walk_line_cleared", rep.walk.cleared, rep.climb_stop)
		_check("walk_no_issue", rep.walk.issues.is_empty(), rep.walk.issues.slice(0, 20))
	else:
		await _check_spend_rules(climb)
		_check_guard_regressions()
		_check_walk_rules()
		if not climb:
			await _check_walk_f20_cross()
		await _check_t995_growth_and_rules()
	# 报告：给了 --vp-out 就写文件；摘要总是打印
	if bot.out_dir != "":
		var f := FileAccess.open(bot.out_dir.path_join("report.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(rep, "\t"))
			f.close()
		var md := FileAccess.open(bot.out_dir.path_join("summary.md"), FileAccess.WRITE)
		if md != null:
			md.store_string(_summary(rep))
			md.close()
	var brief := rep.duplicate()
	brief.erase("timeline")
	brief.erase("event_visits")
	brief.erase("transcript")
	print("VP_REPORT=" + JSON.stringify(brief))
	bot.queue_free()
	await get_tree().process_frame
	for i in range(1, XSave.SLOTS + 1):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(XSave.path(i)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(XConfig.path_override))
	OS.low_processor_usage_mode_sleep_usec = _clock[0]
	Engine.physics_ticks_per_second = _clock[1]
	Engine.max_physics_steps_per_frame = _clock[2]
	Engine.time_scale = _clock[3]
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	# 走线给了 --vp-walk-json：走完一趟、写出结果就算这次跑成了，断点在结果里看（云端量数按退出码判有没有跑成）
	get_tree().quit.call_deferred(0 if passed == results.size() or walk_json != "" else 1)
