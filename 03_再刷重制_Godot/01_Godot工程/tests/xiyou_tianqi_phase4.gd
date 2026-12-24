extends Node
## 【cc·T081】天启篇期四暗装接线（XTianqiBase.PHASE4，基础数值重构 v0.4 第七节第 2 条、第十节 T012-b）：
## 一、总开关默认关；关着每一行都是「关着」那一套（本体 NAN、K 1、U 100、守层者旧表、治疗照乘、绝对值原数、单段不封、九线爆伤不封、秘籍读旧键、面板没有天启注视）。
## 二、开着、天启篇存档：每一行都和总开关一致（rows_state），本体读标准线×职责×速度档，K＝表里的 base_damage（T082 实机标定 0.2）、进 dealt_parts，面板一行「天启注视　伤害 ×K」。
## 三、开着但是西游档：一律走关着那一套。
## 四、单段有效系数上限：开着时卡面系数×权重×条件超过档位上限压回上限，关着不封；全部卡在上限以内（数据校验同口径）。
## 五、角色卡跟着总开关开（CARDS 本身不动）。
## 六、端到端（核查 R2 P2-1，开、关各跑一遍）：双回复药走 _effect 生命、魔法各认自己那一行；持续伤害走 XExtDot.tick；
##     确认阶段治疗不乘 ×5（confirm_rows 的 skipTypesAny，按真实结算比；T214 回退 HEAL_SKIP_ALLY）；直接扣血 scale_direct 乘 K（反弹不乘）；九线爆伤封顶走 apply_nine_cap；伤害详情 gaze 行；骑士 U 进 stats／shadow_stats；表外角色回落职业曲线。
## 读的表：tianqi_data/base_line.json、abs_rescale.json、balance_table.json（combat_rules）、damage_ledger.json（phase4）、skill_rework.json（rules.single_hit_cap）。

const XIAOYAO := 1  # 狗逍遥：强者、输出、慢
const LVSIJI := 2

var results: Array = []


## T082 实机标定的 K（balance_table combat_rules.base_damage）；改标定只改这两行
const K_TABLE := 0.5
## T501 R2：K＜1 时面板写「伤害压制 N%」
const K_TEXT := "伤害压制 50%"
## 首领生命临时折算 U（整数百分比，先填 100＝不打折，D222 丙）（balance_table combat_rules.boss_hp_temp_unit）；重量只改这两行
const U_CRIT := 100
const U_NO_CRIT := 100

func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	XTianqiJinran.ENABLED = false  # 合批 qifeng-1222a：T839 起浸染默认开，入队自带的本命法宝会加属性、器灵会多打几下；本专项比职业倍率原值
	XTianqi.JOIN_GIFTS = false  # T398：夹具要不带入队赠品的光身角色（赠品装备另有专项 xiyou_tianqi_join_gifts）
	XMessageBox.auto = true
	seed(20261117)
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	XGojo.unlock_override = 0
	_check("default_on", XTianqiBase.PHASE4 and XTianqiSkills.MASTERY and not XTianqiSkills.CARDS and XTianqiSkills.cards_flag(), [XTianqiBase.PHASE4, XTianqiSkills.MASTERY, XTianqiSkills.CARDS])  # T220（T012-c）翻开关：总开关、熟练度默认开；CARDS 只给专项隔离用、照旧关，卡跟总开关走
	_off()
	_on()
	_xiyou()
	_shuxing()
	_hit_cap()
	_class_rate()
	_realm()
	_fabao()
	_tune_d189()
	_e2e(true)
	_e2e(false)
	_joint_smoke()
	XTianqiBase.PHASE4 = false
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## T246：单独挂一个带 dot 的状态跑一次回合末持续伤害（关波动、元素倍率 1），返回弹字的 hp（伤害正、回复负）；没弹字返回 NAN。挂上后持有者回满（回复类扣到 1）
func _dot_tick(lg: XBattleLogic, a: XBattler, sid: int, props := {}) -> float:
	var dot: Dictionary = XDB.rec("States", sid).get("dot", {})
	var keep = dot.get("variance")
	dot["variance"] = 0
	XExtDot.test_hooks = {"element_rate": func(_b, _e): return 1.0}
	if not props.is_empty():  # T246 R1：改公式读到的施加者／持有者属性（没有施加者记录时 a＝b，同一张表）
		XExtDot.test_hooks["context"] = func(ctx: Dictionary, _a, _b, _sid: int) -> void:
			for k in props:
				ctx[k[0]].properties[k.substr(2)] = float(props[k])
	a.add_state(sid)
	a.hp = 1.0 if bool(dot.get("healing", false)) else a.mhp  # 挂上以后再设（开着时挂状态会改生命）
	var logs := []
	XExtDot.tick(lg, a, logs)
	a.remove_state(sid)
	XExtDot.test_hooks = {}
	if keep == null:
		dot.erase("variance")
	else:
		dot["variance"] = keep
	return float(logs[0].hp) if not logs.is_empty() else NAN


## T246 R1：43 猛击之伤「1025 + a.atk*7 - b.def*2」按给定攻防跑一次，对期望 max(0, 底数 + 7×攻 − 2×防)（底数：开着＝⌊持有者生命上限×15%⌋，关着 1025）；
## 期望 0 时不该有弹字（不翻号回血）
func _dot43(lg: XBattleLogic, holder: XBattler, on: bool, atk: float, def: float, name: String) -> void:
	var nb := floorf(float(holder.mhp) * 15.0 / 100.0) if on else 1025.0
	var want := maxf(0.0, nb + 7.0 * atk - 2.0 * def)
	var got := _dot_tick(lg, holder, 43, {"a.atk": atk, "b.def": def})
	_check(name, (is_nan(got) if want == 0.0 else got == want), [got, want, holder.mhp, atk, def])


func _weak_ids() -> Array:
	return XTianqiSkills.ids(XTier.WEAK, true)


func _state(tianqi := true) -> XState:
	var w := _weak_ids().filter(func(id): return id != LVSIJI)
	var lineup := [XIAOYAO, LVSIJI, w[0], w[1], w[2]]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	return s


func _all_rows(want: bool) -> bool:
	var st := XTianqiBase.rows_state()
	for k in st:
		if bool(st[k]) != want:
			return false
	return true


## 关着：天启篇存档也照现在
func _off() -> void:
	XTianqiBase.PHASE4 = false
	var s := _state()
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(81)
	_check("off.on", not XTianqiBase.on())
	_check("off.rows", _all_rows(false), XTianqiBase.rows_state())
	_check("off.base_nan", is_nan(XTianqiBase.param_base(a, 2)))
	var cls: Array = a.class_data().params
	_check("off.base_curve", is_equal_approx(a.param_base_direct(2), float(cls[2][a.level])), [a.param_base_direct(2), cls[2][a.level]])
	_check("off.k", XTianqiBase.k_for(a) == 1.0 and float(XTianqiCombat.dealt_parts(a, s).get("k", 0.0)) == 1.0)
	_check("off.u", XTianqiBase.boss_hp_unit(false) == 100 and XTianqiBase.boss_hp_unit(true) == 100)
	var old := {1: 2.0}
	_check("off.guardian_old", is_same(XTianqiBase.guardian_table("hp_base", old), old))
	_check("off.heal_x5", XTianqiBase.heal_skip_types().is_empty())
	_check("off.nine_crit", XTianqiBase.nine_crit_cap() < 0.0)
	_check("off.secret", XTianqiBase.secret_slot(0.123) == 0.123)
	_check("off.abs", XTianqiBase.abs_value("item_fixed_heal", 1, 500.0, a, "mhp") == 500.0)
	_check("off.hit_cap", XTianqiBase.single_hit_cap(a) == 0.0)
	_check("off.gaze", XTianqiBase.gaze_row().is_empty())
	_check("off.cards", not XTianqiSkills.cards_on() and XDB.rec("Skills", 3632).get("_tianqi_new") == null and not str(XDB.rec("Skills", 3632).get("damage", {}).get("formula", "")).contains("XTianqiSkills"))


## 开着、天启篇存档
func _on() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiBase.clear_cache()
	var s := _state()
	_check("on.survives_new_game", XTianqiBase.PHASE4)
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(81)
	a.param_mark_dirty()
	_check("on.on", XTianqiBase.on(), [XTianqiBase.PHASE4, XTianqi.active(XState.current)])
	_check("on.rows", _all_rows(true), XTianqiBase.rows_state())
	_check("on.cards_follow", XTianqiSkills.cards_on() and not XTianqiSkills.CARDS and str(XDB.rec("Skills", 3632).damage.formula).contains("XTianqiSkills"))
	# 本体：标准线 20＋20×81＝1640；输出 hp/def ×0.9、慢速 ×0.8
	var lv := 81.0
	var atk := floorf(20.0 + 20.0 * lv)
	_check("on.base_atk", a.param_base_direct(2) == atk, [a.param_base_direct(2), atk])
	_check("on.base_mhp", a.param_base_direct(0) == floorf((20.0 + 20.0 * lv) * 25.0 * 0.9), a.param_base_direct(0))
	_check("on.base_def", a.param_base_direct(3) == floorf((20.0 + 20.0 * lv) * 0.9), a.param_base_direct(3))
	_check("on.base_agi", a.param_base_direct(6) == floorf((20.0 + 20.0 * lv) * 0.8), a.param_base_direct(6))
	_check("on.base_not_curve", a.param_base_direct(2) != float(a.class_data().params[2][a.level]))
	# K
	_check("on.k_table", is_equal_approx(XTianqiBase.k_base(), K_TABLE), XTianqiBase.k_base())
	var on_parts := XTianqiCombat.dealt_parts(a, s)
	XTianqiBase.PHASE4 = false
	var off_parts := XTianqiCombat.dealt_parts(a, s)
	XTianqiBase.PHASE4 = true
	_check("on.k_dealt", is_equal_approx(float(on_parts.mult), float(off_parts.mult) * K_TABLE) and is_equal_approx(float(on_parts.k), K_TABLE), [on_parts, off_parts])
	_check("on.gaze_row", XTianqiBase.gaze_row() == ["天启注视", K_TEXT], XTianqiBase.gaze_row())
	var rows := XStatusPage.global_bonuses(a)
	_check("on.gaze_panel", not rows.is_empty() and rows[0] == ["天启注视", K_TEXT], rows.slice(0, 2))
	# U、守层者、治疗、九线、秘籍、绝对值、单段上限
	_check("on.u", XTianqiBase.boss_hp_unit(false) == U_CRIT and XTianqiBase.boss_hp_unit(true) == U_NO_CRIT)  # T162 丙档实机量（表里的数）
	var old := {1: 2.0}
	var bal4: Dictionary = XTianqiBalance.data()
	var phase4 = bal4.get("guardian_phase4")   # T239 第 6 轮写了表：读得到新表；拿掉后退回旧表
	_check("on.guardian_written", phase4 is Dictionary and XTianqiBase.guardian_table("hp_base", old).has(34) and not is_same(XTianqiBase.guardian_table("hp_base", old), old))
	bal4.erase("guardian_phase4")
	_check("on.guardian_fallback", is_same(XTianqiBase.guardian_table("hp_base", old), old))  # 缺就退回旧表
	if phase4 != null:
		bal4["guardian_phase4"] = phase4
	_check("on.heal_x5_off", XTianqiBase.heal_skip_types() == [3, 4])
	_check("on.nine_crit", is_equal_approx(XTianqiBase.nine_crit_cap(), 0.3))
	_check("on.secret", is_equal_approx(XTianqiBase.secret_slot(0.123), 0.15))
	var heal := XTianqiBase.abs_value("item_fixed_heal", 1, 500.0, a, "mhp")
	_check("on.abs_item", heal == floorf(float(a.mhp) * 7.0 / 100.0), [heal, a.mhp])
	_check("on.abs_dot_sign", XTianqiBase.abs_value("state_dot", 33, -300.0, a) == -floorf(float(a.mhp) * 4.0 / 100.0))
	_check("on.abs_unknown", XTianqiBase.abs_value("item_fixed_heal", 999999, 77.0, a, "mhp") == 77.0)
	_check("on.hit_cap_strong", XTianqiBase.single_hit_cap(a) == 11.0)
	_check("on.hit_cap_weak", XTianqiBase.single_hit_cap(s.actor(LVSIJI)) == float(XTianqiSkills.data().rules.single_hit_cap.get(XTianqiSkills.tier_of(s.actor(LVSIJI)), 0)))
	_check("on.hit_cap_enemy", XTianqiBase.single_hit_cap(null) == 0.0)
	XTianqiBase.PHASE4 = false


## 【cc·T082】职业属性倍率（惠惠 153 职业魔攻 ×3）：期四开着不算，CLASS_RATE_OFF 关掉或总开关关着照算
func _class_rate() -> void:
	var s := _state()
	XTianqi._joining = true
	s.add_actor(153)
	XTianqi._joining = false
	var a: XActor = s.actor(153)
	XTianqiBase.PHASE4 = true
	a.param_mark_dirty()
	var on_rate := a.param_rate(4)
	XTianqiBase.CLASS_RATE_OFF = false
	a.param_mark_dirty()
	var kept := a.param_rate(4)
	XTianqiBase.CLASS_RATE_OFF = true
	XTianqiBase.PHASE4 = false
	a.param_mark_dirty()
	var off_rate := a.param_rate(4)
	_check("class_rate.stripped", is_equal_approx(on_rate, kept - 2.0), [on_rate, kept])
	_check("class_rate.switch_back", is_equal_approx(kept, off_rate) and off_rate >= 3.0, [kept, off_rate])
	_check("class_rate.other_param", (func():
		XTianqiBase.PHASE4 = true
		a.param_mark_dirty()
		var r := a.param_rate(2)
		XTianqiBase.PHASE4 = false
		a.param_mark_dirty()
		return is_equal_approx(r, a.param_rate(2))).call())


## 【cc·T082】原版境界被动（9976 圣者境界：终伤、爆伤各 +100%）：期四开着拦掉数值标签，REALM_OFF 关掉或总开关关着照原版
func _realm() -> void:
	_state()
	XTianqiBase.PHASE4 = true
	var on_note := str(XDB.rec("Skills", 9976).get("note", ""))
	XTianqiBase.REALM_OFF = false
	var kept := str(XDB.rec("Skills", 9976).get("note", ""))
	XTianqiBase.REALM_OFF = true
	XTianqiBase.PHASE4 = false
	var off_note := str(XDB.rec("Skills", 9976).get("note", ""))
	_check("realm.stripped", not on_note.contains("passiveHarmRi") and not on_note.contains("passiveCrHarmRi") and not on_note.contains("passivePBST"), on_note.left(200))
	_check("realm.switch_back", kept.contains("passiveHarmRi") and kept == off_note)
	XTianqiBase.PHASE4 = true
	_check("realm.push_state", not str(XDB.rec("Skills", 5777).get("note", "")).contains("StartPushState"))
	_check("realm.card_skill_untouched", XDB.rec("Skills", 9933) == XTianqiSkills.rec(9933, XDB.table("Skills")[9933]))
	XTianqiBase.PHASE4 = false


## 【cc·T163】法宝读表（D187）：期四开着、天启篇存档时 99 级法宝＝半件 80 级装备（攻击、生命 ×0.5×品质），其余六项 0；
## FABAO_TABLE 关掉或总开关关着照原版每级成长；西游档照原版
func _fabao() -> void:
	var s := _state()
	XTianqiGear.clear_effective_cache()
	var e := XGear.template("armor", 4575)  # 阴阳扇·狂龙：原版每级物攻 +45、生命 +15，品质旧档 8（不朽 1.8）
	e.level = 99.0
	var raw := [XActor.magic_param(e, 0), XActor.magic_param(e, 2), XActor.magic_param(e, 4)]
	XTianqiBase.PHASE4 = true
	var conv := 1.0 + 80.0 * 98.0 / 90.0
	var want_atk := floorf(XTianqiBase.line(conv, "atk") * 0.5 * 1.8)
	var want_hp := floorf(XTianqiBase.line(conv, "mhp") * 0.5 * 1.8)
	var on := [XActor.magic_param(e, 0), XActor.magic_param(e, 2), XActor.magic_param(e, 4), XActor.magic_param(e, 3), XActor.magic_param(e, 1)]
	_check("fabao.table", on[0] == want_hp and on[1] == want_atk and on[2] == 0.0 and on[3] == 0.0 and on[4] == 0.0, [on, want_hp, want_atk])
	var g := XGear.template("armor", 4519)  # 戒指朱：物攻魔攻成长一样大 → 两项都给
	g.level = 99.0
	_check("fabao.tie_both", XActor.magic_param(g, 2) > 0.0 and XActor.magic_param(g, 2) == XActor.magic_param(g, 4))
	var half := e.duplicate()
	half.level = 39.0  # FLOOR_CAP 10 层上限 39 级：等级照旧封顶，读表按等级线性
	_check("fabao.by_level", XActor.magic_param(half, 2) < want_atk and XActor.magic_param(half, 2) > 0.0)
	XTianqiGear.FABAO_TABLE = false
	var back := [XActor.magic_param(e, 0), XActor.magic_param(e, 2), XActor.magic_param(e, 4)]
	XTianqiGear.FABAO_TABLE = true
	_check("fabao.switch_back", back == raw and raw[1] > want_atk * 2.0, [back, raw])
	var other := e.duplicate(true)
	other.etypeId = 5  # T175（T163 甲核 P3-1）：只认法宝栏 etypeId 13，别的栏带 Magic Weapon 备注照原版
	_check("fabao.etype_only", int(e.get("etypeId", 0)) == 13 and [XActor.magic_param(other, 0), XActor.magic_param(other, 2), XActor.magic_param(other, 4)] == raw, [e.get("etypeId"), raw])
	XTianqiBase.PHASE4 = false
	_check("fabao.phase4_off", [XActor.magic_param(e, 0), XActor.magic_param(e, 2), XActor.magic_param(e, 4)] == raw)
	XTianqiBase.PHASE4 = true
	_state(false)
	var was_scale := XMagicWeapon.SCALE_99_TO_888
	var xy_on := [XActor.magic_param(e, 0), XActor.magic_param(e, 2), XActor.magic_param(e, 4)]
	XMagicWeapon.SCALE_99_TO_888 = false
	var xy_off := [XActor.magic_param(e, 0), XActor.magic_param(e, 2), XActor.magic_param(e, 4)]
	XMagicWeapon.SCALE_99_TO_888 = was_scale
	_check("fabao.xiyou", not XTianqiGear.fabao_applies(e) and xy_off == raw and xy_on[1] > raw[1], [xy_on, xy_off, raw])
	XTianqiBase.PHASE4 = false
	XState.current = s



## 【cc·T163】D189 逐个调角色的覆盖层（skill_rework.json tune.D189）：开着读覆盖后的系数和卡面，TUNE_D189 关掉 reload 后照原卡
func _tune_d189() -> void:
	var d287_was := XTianqiBase.TUNE_D287
	XTianqiBase.TUNE_D287 = false  # T496/T502/T528：D287 叠在 D189/D200/D198 之上，本段只看 D189/D200/D198 各自层，D287 层由 xiyou_tianqi_skills p7_d287_table 管
	var fold_was := XTianqiBase.STAT_FOLD
	XTianqiBase.STAT_FOLD = false  # T870 叠在最上面，又调了流萤 10623；这几段只看各自的层，T870 由 xiyou_t870_stat_fold 管
	var t644_was := XTianqiBase.TUNE_T644
	XTianqiBase.TUNE_T644 = false  # T644：K-D 改型层叠在 D287 之后（9934、10151、10218、9995），本段同样只看下面几层，T644 层由 xiyou_tianqi_t644 管
	var t643_was := XTianqiBase.TUNE_T643
	XTianqiBase.TUNE_T643 = false  # T643：K-C 13 人落表层叠在 T644 之后，本段只看下面几层，T643 层由 xiyou_tianqi_t643 管
	var t645_was := XTianqiBase.TUNE_T645
	XTianqiBase.TUNE_T645 = false  # T645：贯日和棱光的历史覆盖值仍按原测试验证
	XTianqiSkills.reload_table()
	var on_coef := float(XTianqiSkills.spec(10727).damage.coef)
	var on_hp := float(XTianqiSkills.spec(7057).damage.stats.mhp)
	var on_atk := float(XTianqiSkills.spec(7057).damage.stats.atk)
	var on_7057 := float(XTianqiSkills.spec(7057).damage.coef)
	var on_rem := [float(XTianqiSkills.spec(5757).damage.coef), float(XTianqiSkills.spec(5757).damage.stats.mhp), float(XTianqiSkills.spec(5759).damage.coef), float(XTianqiSkills.spec(5758).damage.coef), float(XTianqiSkills.spec(508).damage.coef)]
	var on_desc := str(XTianqiSkills.spec(10727).desc)
	XTianqiBase.TUNE_D189 = false
	XTianqiSkills.reload_table()
	var off_coef := float(XTianqiSkills.spec(10727).damage.coef)
	var off_hp := float(XTianqiSkills.spec(7057).damage.stats.mhp)
	var off_desc := str(XTianqiSkills.spec(10727).desc)
	var off_rem := [float(XTianqiSkills.spec(5757).damage.coef), float(XTianqiSkills.spec(5757).damage.stats.mhp), float(XTianqiSkills.spec(5759).damage.coef), float(XTianqiSkills.spec(5758).damage.coef), float(XTianqiSkills.spec(508).damage.coef)]
	XTianqiBase.TUNE_D189 = true
	XTianqiSkills.reload_table()
	# T175（附则 E 系数整数、D194 艾琳 4／508 5、D193 115 三招降）：7057 改成 物攻×2＋生命上限×1%（系数 1）
	# T191（D199 Kyo 11-18）：10727 4→5
	_check("tune_d189.on", on_coef == 5.0 and on_hp == 0.01 and on_atk == 2.0 and on_7057 == 1.0 and on_desc.contains("×5"), [on_coef, on_hp, on_atk, on_7057, on_desc])
	_check("tune_d189.d193_d194", on_rem == [18.0, 0.01, 3.0, 5.0, 5.0] and off_rem == [8.0, 0.03, 1.6, 7.2, 6.0], [on_rem, off_rem])
	_check("tune_d189.switch_back", off_coef == 6.0 and off_hp == 0.0133 and off_desc.contains("×6.0"), [off_coef, off_hp])
	_check("tune_d189.no_note_keys", not XTianqiSkills.spec(10727).has("_note"))
	# 【cc·T191】D200 A：原卡小数系数全表取整（tune.D200，叠在 D189 之后）；TUNE_D200 关掉 reload 后照取整前
	var d200_on := [float(XTianqiSkills.spec(101).damage.coef), float(XTianqiSkills.spec(160).damage.coef), (XTianqiSkills.spec(160).damage.conds as Array).size(), str(XTianqiSkills.spec(101).desc)]
	XTianqiBase.TUNE_D200 = false
	XTianqiSkills.reload_table()
	var d200_off := [float(XTianqiSkills.spec(101).damage.coef), float(XTianqiSkills.spec(160).damage.coef), (XTianqiSkills.spec(160).damage.conds as Array).size(), str(XTianqiSkills.spec(101).desc)]
	var d200_off_10727 := float(XTianqiSkills.spec(10727).damage.coef)
	XTianqiBase.TUNE_D200 = true
	XTianqiSkills.reload_table()
	_check("tune_d200.switch", d200_on.slice(0, 3) == [4.0, 0.45, 0] and str(d200_on[3]).contains("物理攻击×4") and d200_off.slice(0, 3) == [3.6, 0.5, 1] and str(d200_off[3]).contains("×3.6") and d200_off_10727 == 5.0, [d200_on, d200_off, d200_off_10727])
	# 第二批（偏弱超强者调高）：176 贯日 6.0→10、177 棱光 2.5→6（T175 取整；T163 的本体成长 ×1.2 撤掉，开着也是 1）；关掉照原卡
	var d209_was := XTianqiBase.TUNE_D209
	XTianqiBase.TUNE_D209 = false  # T209 R1：D209（超强者按名次重排）又调了 10337／5706 等，D189、D198 两段只看各自的层，D209 层由 xiyou_tianqi_skills p7_d209_table 管
	XTianqiBase.TUNE_D198 = false  # T192：D198 又调了 177 棱光，这段只看 D189 层
	XTianqiSkills.reload_table()
	var on_gr := [float(XTianqiSkills.spec(10315).damage.coef), float(XTianqiSkills.spec(10337).damage.coef), XTianqiBase.actor_mult(177, "mat"), XTianqiBase.actor_mult(176, "atk"), XTianqiBase.actor_mult(108, "mmp")]
	XTianqiBase.TUNE_D189 = false
	XTianqiSkills.reload_table()
	var off_gr := [float(XTianqiSkills.spec(10315).damage.coef), float(XTianqiSkills.spec(10337).damage.coef), XTianqiBase.actor_mult(177, "mat"), XTianqiBase.actor_mult(176, "atk"), XTianqiBase.actor_mult(108, "mmp")]
	XTianqiBase.TUNE_D189 = true
	XTianqiSkills.reload_table()
	_check("tune_d189.raise_on", on_gr == [10.0, 6.0, 1.0, 1.0, 1.0] and str(XTianqiSkills.spec(10337).desc).contains("×6；"), on_gr)  # T175：成长 ×1.2 撤掉、系数取整
	var frac := []
	for sid in (XTianqiSkills.data().get("tune", {}).get("D189", {}).get("skills", {}) as Dictionary).keys():
		var c = XTianqiSkills.spec(int(sid)).get("damage", {}).get("coef", 1)
		if float(c) != floorf(float(c)):
			frac.append([sid, c])
	_check("tune_d189.integer", frac.is_empty(), frac)
	_check("tune_d189.raise_switch_back", off_gr == [6.0, 2.5, 1.0, 1.0, 1.0], off_gr)
	XTianqiBase.TUNE_D198 = true
	XTianqiSkills.reload_table()
	# 【cc·T192】D198 A：偏弱超强者调高（tune.D198，叠在 D200 之后）；超上限的拆段、流萤两招 cap_hits；TUNE_D198 关掉 reload 后照调前
	var ids198 := [10731, 5706, 9938, 10151, 10218, 10263, 10337, 10623, 10622]
	var pick := func() -> Array:
		return ids198.map(func(i): return [float(XTianqiSkills.spec(i).damage.get("coef", 0)), (XTianqiSkills.spec(i).get("seq", []) as Array).filter(func(o): return str(o.get("op", "")) == "split_effects").map(func(o): return int(o.n)), XTianqiSkills.cap_hits(XTianqiSkills.spec(i).damage)])
	var d198_on: Array = pick.call()
	XTianqiBase.TUNE_D198 = false
	XTianqiSkills.reload_table()
	var d198_off: Array = pick.call()
	XTianqiBase.TUNE_D198 = true
	XTianqiSkills.reload_table()
	_check("tune_d198.on", d198_on == [[7.0, [], 1.0], [12.0, [2], 1.0], [1.0, [2], 1.0], [1.0, [3], 1.0], [6.0, [], 1.0], [9.0, [2], 1.0], [8.0, [2], 1.0], [12.0, [], 9.0], [6.0, [], 5.0]], d198_on)
	_check("tune_d198.switch_back", d198_off == [[4.0, [], 1.0], [12.0, [], 1.0], [1.0, [], 1.0], [1.0, [], 1.0], [2.0, [], 1.0], [11.0, [], 1.0], [6.0, [], 1.0], [6.0, [], 1.0], [4.0, [], 1.0]], d198_off)
	var frac198 := []
	for sid in (XTianqiSkills.data().get("tune", {}).get("D198", {}).get("skills", {}) as Dictionary).keys():
		var dm: Dictionary = XTianqiSkills.spec(int(sid)).get("damage", {})
		for v in [dm.get("coef", 1)] + (dm.get("stats", {}) as Dictionary).values():
			if float(v) >= 1.0 and float(v) != floorf(float(v)):
				frac198.append([sid, v])
	_check("tune_d198.integer", frac198.is_empty(), frac198)
	# T192 R1（小A P1-1）：小魔炮六档同组，60%／90% 档跟 30% 档一起调
	var tiers198 := [5703, 5704, 5705].map(func(i): return float(XTianqiSkills.spec(i).damage.coef)) + [5706, 5708, 5709].map(func(i): return (XTianqiSkills.spec(i).get("seq", []) as Array).size())
	_check("tune_d198.cannon_tiers", tiers198 == [2.0, 2.0, 2.0, 1, 1, 1] and str(XTianqiSkills.spec(5692).desc).contains("×4＋魔法上限×14%"), tiers198)
	# cap_hits：卡上 12（九段合计）×流萤角色条件，按每段封不压；没写 cap_hits 的照整招封
	_check("tune_d198.cap_hits", XTianqiSkills.cap_hits({"coef": 12, "cap_hits": 9}) == 9.0 and XTianqiSkills.cap_hits({"coef": 12}) == 1.0)
	XTianqiBase.TUNE_D209 = d209_was
	XTianqiBase.TUNE_D287 = d287_was
	XTianqiBase.STAT_FOLD = fold_was
	XTianqiBase.TUNE_T644 = t644_was
	XTianqiBase.TUNE_T643 = t643_was
	XTianqiBase.TUNE_T645 = t645_was
	XTianqiSkills.reload_table()

## 开着但是西游档：全走关着
func _xiyou() -> void:
	XTianqiBase.PHASE4 = true
	var s := _state(false)
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(81)
	_check("xiyou.off", not XTianqiBase.on())
	_check("xiyou.base_curve", is_nan(XTianqiBase.param_base(a, 2)) and is_equal_approx(a.param_base_direct(2), float(a.class_data().params[2][a.level])))
	_check("xiyou.k", XTianqiBase.k_for(a) == 1.0 and XTianqiBase.gaze_row().is_empty())
	_check("xiyou.abs", XTianqiBase.abs_value("item_fixed_heal", 1, 500.0, a, "mhp") == 500.0)
	_check("xiyou.cards", not XTianqiSkills.cards_on())
	_check("xiyou.hit_cap_super", XTianqiBase.single_hit_cap(s.actor(167)) == 0.0 and XTianqiBase.single_hit_cap(a) == 0.0)
	XTianqiBase.PHASE4 = false


## T228：状态备注 <G_ShuXing> 固定加减换成持有者自身该项的整数百分比（abs_rescale.json state_shuxing；ABS_SHUXING 可单独关）
func _shuxing() -> void:
	XTianqiBase.clear_cache()
	var d := XTianqiBase.abs_data()
	var rows: Array = d.get("entries", []).filter(func(e): return e is Dictionary and e.get("kind") == "state_shuxing")
	_check("shuxing.rows", rows.size() == 452, rows.size())
	# R1 P1-1：计数器状态（<G_ShuXing> 写 ±1 当单位，真加值在 _stateCounter 层数里）标 mode＝raw，不换算
	var raw_ids: Array = rows.filter(func(e): return str(e.new.get("mode", "")) == "raw").map(func(e): return int(e.id))
	raw_ids.sort()
	var want_raw := [1763, 1769, 1772, 1775, 1776] + range(1781, 1787) + range(1792, 1808)
	_check("shuxing.counter_raw", raw_ids == want_raw, raw_ids)
	rows = rows.filter(func(e): return str(e.new.get("mode", "")) != "raw")
	var ints := rows.all(func(e): return (e.new.pct as Array).size() == 8 and (e.new.pct as Array).all(func(x): return float(x) == floorf(float(x))))
	_check("shuxing.int_pct", ints)  # 附则 E：整数
	var min1_ok := rows.all(func(e):
		for k in e.get("min1", []):
			var i := XTianqiBase.STATS.find(k)
			if absf(float(e.new.pct[i])) != 1.0 or float(e.orig[i]) == 0.0:
				return false
		return true)
	_check("shuxing.min1", min1_ok)
	var nz := rows.all(func(e):  # 原数不为 0 的格 pct 也不为 0，同号
		for i in 8:
			if (float(e.orig[i]) == 0.0) != (float(e.new.pct[i]) == 0.0) or float(e.orig[i]) * float(e.new.pct[i]) < 0.0:
				return false
		return true)
	_check("shuxing.sign", nz)
	var ref := XTianqiBase.shuxing_ref()
	_check("shuxing.ref", ref == [10778.0, 4366.0, 1854.0, 550.0, 1854.0, 533.0, 824.0, 282.0], ref)
	# 终焉 698：攻击 −1000 → −54%
	XTianqiBase.PHASE4 = true
	var s := _state()
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(81)
	a.add_state(698)
	a.param_mark_dirty()
	_check("shuxing.on", XTianqiBase.shuxing_on())
	_check("shuxing.pct", a.param_state(2, 1000.0) == -540.0, a.param_state(2, 1000.0))
	_check("shuxing.zero_cell", a.param_state(3, 1000.0) == 0.0)
	_check("shuxing.pre_zero", XTianqiBase.shuxing_value(698, 2, -1000.0, 0.0) == 0.0)
	_check("shuxing.mismatch", XTianqiBase.shuxing_value(698, 2, -500.0, 1000.0) == -270.0)  # 原数对不上按参考值现算：500÷1854＝27%
	# R1 P2-1：层数先乘再取整：155×54%×3＝251.1→251（先取单层 83 再乘 3 是 249）
	_check("shuxing.ceng_then_round", XTianqiBase.shuxing_value(698, 2, -1000.0, 155.0, 3.0) == -251.0, XTianqiBase.shuxing_value(698, 2, -1000.0, 155.0, 3.0))
	a.state_data["_stateCounter"] = {"698": 3}
	_check("shuxing.ceng_param_state", a.param_state(2, 155.0) == -251.0, a.param_state(2, 155.0))
	a.state_data["_stateCounter"] = {}
	# R1 P1-1：计数器状态照 原数×层数（星煌 1776 物防魔防 +1×5000；穷极 1800 生命 +1×5000），不走兜底、不按 1% 放大
	a.add_state(1776)
	a.add_state(1800)
	a.state_data["_stateCounter"] = {"698": 1, "1776": 5000, "1800": 5000}
	a.param_mark_dirty()
	_check("shuxing.counter_1776", a.param_state(3, 1200.0) == 5000.0 and a.param_state(5, 1200.0) == 5000.0, [a.param_state(3, 1200.0), a.param_state(5, 1200.0)])
	_check("shuxing.counter_1800", a.param_state(0, 40000.0) == 5000.0, a.param_state(0, 40000.0))
	_check("shuxing.counter_no_warn", not XTianqiBase._warned.has("shuxing:1776") and not XTianqiBase._warned.has("shuxing:1800"))
	a.remove_state(1776)
	a.remove_state(1800)
	a.state_data["_stateCounter"] = {}
	a.param_mark_dirty()
	_check("shuxing.unknown_id", XTianqiBase.shuxing_value(999999, 2, -500.0, 1000.0) == -270.0)
	var p_on := a.param(2)
	XTianqiBase.ABS_SHUXING = false
	a.param_mark_dirty()
	_check("shuxing.switch_off", not XTianqiBase.shuxing_on() and a.param_state(2, 1000.0) == -1000.0)
	var p_off := a.param(2)
	_check("shuxing.param_changes", p_on != p_off, [p_on, p_off])
	XTianqiBase.ABS_SHUXING = true
	XTianqiBase.PHASE4 = false
	a.param_mark_dirty()
	_check("shuxing.phase4_off", not XTianqiBase.shuxing_on() and a.param_state(2, 1000.0) == -1000.0)
	XTianqiBase.PHASE4 = true
	var x := _state(false)
	var b: XActor = x.actor(XIAOYAO)
	b.add_state(698)
	b.param_mark_dirty()
	_check("shuxing.xiyou", not XTianqiBase.shuxing_on() and b.param_state(2, 1000.0) == -1000.0)
	XTianqiBase.PHASE4 = false
	_shuxing_note()
	_shuxing_nanoha()


## T242（D226 甲）：1079、1080、1086、1664、2719 备注写的是百分比，按持有者自身该项的百分比生效（new.note_pct）；SHUXING_NOTE_PCT 关＝照原数当固定数
func _shuxing_note() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiBase.ABS_SHUXING = true
	XTianqiBase.SHUXING_NOTE_PCT = true
	XTianqiBase.clear_cache()
	_state()  # 天启篇存档，on() 才为真
	_check("note.on_switch", XTianqiBase.shuxing_on())
	var want := {
		1079: [0, 0, 0, 0, 0, 0, -25, 0], 1080: [0, 0, 0, 0, 0, 0, -35, 0], 1086: [-30, 0, 0, 0, 0, 0, 0, 0],
		1664: [0, 0, -30, -30, -30, -30, -30, -30], 2719: [30, 30, 200, 30, 30, 30, 30, 30]}
	var table_ok := true
	for id in want:
		var e := XTianqiBase.abs_entry("state_shuxing", int(id))
		if e.is_empty() or not e.new.get("note_pct", false) or (e.new.pct as Array).map(func(x): return int(x)) != want[id] or (e.orig as Array).map(func(x): return int(x)) != want[id] or e.has("min1"):
			table_ok = false
	_check("note.table", table_ok)
	# 持有者该项 1000：−25% → −250、−35% → −350、生命 −30% → −300、攻击 +200% → +2000、其余 +30% → +300
	var on_ok := true
	var got_on := []
	for id in want:
		for i in 8:
			var raw := float(want[id][i])
			if raw == 0.0:
				continue
			var g := XTianqiBase.shuxing_value(int(id), i, raw, 1000.0)
			got_on.append([id, i, g])
			if g != raw * 10.0:
				on_ok = false
	_check("note.on", on_ok, got_on)
	_check("note.layers", XTianqiBase.shuxing_value(2719, 2, 200.0, 1000.0, 2.0) == 4000.0)
	_check("note.pre_zero", XTianqiBase.shuxing_value(1086, 0, -30.0, 0.0) == 0.0)
	# 回退：只这五个当固定数，别的状态照旧按表
	XTianqiBase.SHUXING_NOTE_PCT = false
	var off_ok := true
	for id in want:
		for i in 8:
			var raw := float(want[id][i])
			if raw != 0.0 and XTianqiBase.shuxing_value(int(id), i, raw, 1000.0, 2.0) != raw * 2.0:
				off_ok = false
	_check("note.off_raw", off_ok)
	_check("note.off_others_unchanged", XTianqiBase.shuxing_value(698, 2, -1000.0, 1000.0) == -540.0, XTianqiBase.shuxing_value(698, 2, -1000.0, 1000.0))
	XTianqiBase.SHUXING_NOTE_PCT = true
	# T228 复核 P3-3：先乘后除。表里找一个 pct＝1 的格，29 × 1% × 100 层 ＝ 29（旧写法 0.29×100 差一点取成 28）
	var one: Array = []
	for e in XTianqiBase.abs_data().get("entries", []):
		if e is Dictionary and e.get("kind") == "state_shuxing" and str(e.new.get("mode", "")) != "raw" and not e.new.get("note_pct", false):
			for i in 8:
				if int(e.new.pct[i]) == 1 and float(e.orig[i]) > 0.0:
					one = [int(e.id), i, float(e.orig[i])]
					break
		if not one.is_empty():
			break
	_check("note.p3_3_mul_then_div", not one.is_empty() and XTianqiBase.shuxing_value(one[0], one[1], one[2], 29.0, 100.0) == 29.0, [one, XTianqiBase.shuxing_value(one[0], one[1], one[2], 29.0, 100.0) if not one.is_empty() else null])
	XTianqiBase.PHASE4 = false


## T228 R1 P1-1：天启篇存档、期四开，奈叶真放 5694 星煌（挂 1776／1775）和 5691 穹极（预约公共事件挂 1792～1807），
## 挂上的计数器状态层数是脚本按属性算好的真加值，加的必须是 原数×层数（跟 ABS_SHUXING 关着一样），不能按 1% 放大
func _shuxing_nanoha() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiBase.clear_cache()
	var s := XTianqi.start_new_game(3, "jiusi", [108])  # 九死起超强者能上场
	XTianqi.take_pending()
	s.party.clear()
	s.battle_slots.clear()
	XTianqi._joining = true
	s.add_actor(108)
	XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	var n := s.actor(108)
	n.change_level_mv(81)
	for sk in [5691, 5694]:
		if not n.skill_ids.has(sk):
			n.learn_skill(sk)
	var logic := XBattleLogic.new()
	var rand := XBattleRandom.create("0000000000000108")
	rand.rule = FixedMidStream.new()
	rand.rule.domain = "rule"
	logic.setup(2, s, rand)
	XBattleCommonEvent.take(logic)
	n.param_mark_dirty()
	n.param_refresh()
	n.recover_all()
	logic.turn = 1
	var counter_ids := [1763, 1769, 1772, 1775, 1776] + range(1781, 1787) + range(1792, 1808)
	for sk in [5694, 5691]:
		n.clear_states()  # T228 复核 P3-4：两招之间清状态，后一招不吃前一招留下的状态
		n.param_mark_dirty()
		n.mp = n.mmp
		logic.act(n, XDB.rec("Skills", sk), logic.enemies[0])
		logic.run_events()
		n.param_mark_dirty()
		var counters: Dictionary = n.state_data.get("_stateCounter", {})
		var held: Array = n.state_ids.filter(func(id): return counter_ids.has(int(id)) and float(counters.get(str(id), 0)) > 1.0)
		var ok := not held.is_empty()
		var detail := []
		for id in held:
			var raw: Array = XPower.state_params(XDB.rec("States", int(id)))
			var ceng := float(counters.get(str(id)))
			for i in 8:
				if float(raw[i]) != 0.0:
					var got := XTianqiBase.shuxing_value(int(id), i, float(raw[i]), 1000.0, ceng)
					if got != float(raw[i]) * ceng:
						ok = false
						detail.append([id, i, raw[i], ceng, got])
		_check("shuxing.nanoha_%d" % sk, ok and XTianqiBase.shuxing_on(), [held, detail])
		var p_on := range(8).map(func(i): return n.param(i))
		XTianqiBase.ABS_SHUXING = false
		n.param_mark_dirty()
		var p_off := range(8).map(func(i): return n.param(i))
		XTianqiBase.ABS_SHUXING = true
		n.param_mark_dirty()
		# 身上带 <G_ShuXing> 的只有计数器状态时，开关前后八项完全一样
		var others: Array = n.state_ids.filter(func(id): return not counter_ids.has(int(id)) and (XPower.state_params(XDB.rec("States", int(id))) as Array).any(func(v): return float(v) != 0.0))
		if others.is_empty():
			_check("shuxing.nanoha_%d_params" % sk, p_on == p_off, [p_on, p_off])
	XTianqiBase.PHASE4 = false


## 单段上限：开着压回上限、关着不封
func _hit_cap() -> void:
	XTianqiBase.PHASE4 = true
	var s := _state()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(99)
	a.param_mark_dirty()
	var b: XBattler = lg.enemies[0]
	var sk := XDB.rec("Skills", 3632)
	var slow := 1.3 if a.agi < b.agi else 1.0
	_check("cap.within", is_equal_approx(XTianqiSkills.formula(a, b, sk), a.atk * 4.0 * slow), [  # T191（D200）3.6 取整成 4
		XTianqiSkills.formula(a, b, sk), a.atk])
	var row: Dictionary = XTianqiSkills.data().skills["3632"].damage
	var keep := float(row.coef)
	row.coef = 30.0
	_check("cap.clamped", is_equal_approx(XTianqiSkills.formula(a, b, sk), a.atk * 11.0), [XTianqiSkills.formula(a, b, sk), a.atk * 11.0])
	XTianqiBase.PHASE4 = false
	XTianqiSkills.CARDS = true  # 只开卡、总开关关：不封（本体回到职业曲线，敏捷变了，条件重判）
	a.param_mark_dirty()
	var slow2 := 1.3 if a.agi < b.agi else 1.0
	_check("cap.off_unclamped", is_equal_approx(XTianqiSkills.formula(a, b, sk), a.atk * 30.0 * slow2), [XTianqiSkills.formula(a, b, sk), a.atk, slow2])
	XTianqiSkills.CARDS = false
	row.coef = keep
	# 权重口径：寒锋（物攻 1.8＋敏捷 1.8，T191 取整成 2＋2）权重 4，和数据校验同口径
	_check("cap.weight", is_equal_approx(XTianqiSkills.hit_weight(XTianqiSkills.data().skills["3645"].damage), 4.0) and is_equal_approx(XTianqiSkills.hit_weight({"stats": {"atk": 1, "mhp": 0.007}}), 1.175))
	_hit_cap_t641()


## T641（T628 K-A，Kyo 12-01 事项 125 第 1、2 件）：
## 1) 超强者 single_hit_cap 含档 11（游戏表 11÷2.5＝4.4），弱者 8／强者 11 不变，关 CAP_SUPER_INCL_TIER 回 11；
## 2) 伤池（角色行无 skills 过滤的 conds）只乘伤害 v、不乘单段 eff：渡鸦／流萤／三笠单段不再被伤池截断；
## 3) 带 skills 过滤的角色行 conds（米拉鳞甲护身、钟离岩者）仍计入单段 eff 并受上限约束；
## 4) 弱者、强者全部伤害招逐位不变（精确 ==）。
func _hit_cap_t641() -> void:
	var t643_was := XTianqiBase.TUNE_T643
	XTianqiBase.TUNE_T643 = false  # T643 已把渡鸦／流萤／三笠伤池压到 ≤1.3 且调低 10122／10140；本段隔离 T643 验 T641 解耦回归
	XTianqiBase.PHASE4 = true
	XTianqiBase.CAP_SUPER_INCL_TIER = true
	XTianqiSkills.CAP_DECOUPLE_POOL = true
	XTianqiSkills.reload_table()
	var s := XTianqi.start_new_game(3, "jiusi", [167, 179, 95, 168])
	XTianqi.take_pending()
	for id in [167, 179, 95, 168, 107, 1, 2, 39, 102, 151, 162]:
		XTianqi._joining = true
		if not s.party.has(id):
			s.add_actor(id)
		XTianqi._joining = false
		var act: XActor = s.actor(id)
		act.change_level(99)
		act.param_mark_dirty()
		act.recover_all()
	s.map_id = 4
	XState.current = s
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var foe: XBattler = lg.enemies[0]
	var rules: Dictionary = XTianqiSkills.data().get("rules", {})
	var cap44 := 11.0 / 2.5
	# (1) 含档单段上限与回退
	var raven: XActor = s.actor(167)
	var cap_on := XTianqiBase.single_hit_cap(raven)
	XTianqiBase.CAP_SUPER_INCL_TIER = false
	var cap_off := XTianqiBase.single_hit_cap(raven)
	XTianqiBase.CAP_SUPER_INCL_TIER = true
	_check("t641.super_cap_incl",
		is_equal_approx(cap_on, cap44) and is_equal_approx(cap_off, 11.0)
		and is_equal_approx(XTianqiBase.single_hit_cap(s.actor(1)), 11.0)
		and is_equal_approx(XTianqiBase.single_hit_cap(s.actor(39)), 8.0)
		and rules.get("single_hit_cap_incl_tier") == ["超强者"]
		and int(rules.get("super_coef_bands", {}).get("single_hit_max", 0)) == 11,
		[cap_on, cap_off, rules.get("single_hit_cap_incl_tier")])
	# (2a) 渡鸦 10122 渡魂鸦啄（coef=4，伤池 神话×1.2 × 灵魂满×1.3 = ×1.56）：解耦后 eff=4.0≤4.4 不被截，旧耦合 eff=6.24 被截成 4.4
	raven.learn_skill(10131)
	s.raven["soul"] = XRaven.REQUIRE[5]
	s.raven["myth"] = 3
	var sk_rv := XDB.rec("Skills", 10122)
	var rv_new := XTianqiSkills.formula(raven, foe, sk_rv)
	var rv_want := raven.mat * 4.0 * 1.2 * 1.3
	XTianqiSkills.CAP_DECOUPLE_POOL = false
	var rv_old := XTianqiSkills.formula(raven, foe, sk_rv)
	XTianqiSkills.CAP_DECOUPLE_POOL = true
	_check("t641.raven_unclamped",
		is_equal_approx(rv_new, rv_want) and is_equal_approx(rv_old, raven.mat * cap44) and rv_new > rv_old * 1.4,
		[rv_new, rv_want, rv_old, raven.mat * cap44])
	# (2b) 流萤 10622 天火轰击（伤池 ×1.3×1.05^3 = ×1.5049125）：实表不被截；按单段纸面 10（coef=4, cap_hits=1）验证解耦后不被截、旧耦合被截
	var ly: XActor = s.actor(179)
	for sid in [10626, 10628, 10629, 10631]:
		ly.learn_skill(sid)
	var ly_pool := 1.3 * 1.05 * 1.05 * 1.05
	var sk_ly := XDB.rec("Skills", 10622)
	var d_ly: Dictionary = XTianqiSkills.data().skills["10622"].damage
	var keep_ly_c = d_ly.get("coef")
	var keep_ly_ch = d_ly.get("cap_hits")
	var ly_real := XTianqiSkills.formula(ly, foe, sk_ly)
	d_ly["coef"] = 4.0
	d_ly["cap_hits"] = 1
	var ly_new := XTianqiSkills.formula(ly, foe, sk_ly)
	var ly_want := ly.atk * 4.0 * ly_pool
	XTianqiSkills.CAP_DECOUPLE_POOL = false
	var ly_old := XTianqiSkills.formula(ly, foe, sk_ly)
	XTianqiSkills.CAP_DECOUPLE_POOL = true
	d_ly["coef"] = keep_ly_c
	d_ly["cap_hits"] = keep_ly_ch
	_check("t641.liuying_unclamped",
		is_equal_approx(ly_real, ly.atk * float(keep_ly_c) * ly_pool)
		and is_equal_approx(ly_new, ly_want) and is_equal_approx(ly_old, ly.atk * cap44) and ly_new > ly_old * 1.3,
		[ly_real, ly_new, ly_want, ly_old, ly.atk * cap44])
	# (2c) 三笠 10730 雷枪（伤池 锻炼满×1.3 × 残血觉醒×1.1 = ×1.43）：实表 coef=3 不被截；按单段纸面 10（coef=4）验证解耦后不被截、旧耦合被截
	var mk: XActor = s.actor(95)
	mk.learn_skill(8115)
	s.set_variable(1490, 10)
	mk.hp = 1.0
	var mk_pool := 1.3 * 1.1
	var sk_mk := XDB.rec("Skills", 10730)
	var d_mk: Dictionary = XTianqiSkills.data().skills["10730"].damage
	var keep_mk_c = d_mk.get("coef")
	var mk_real := XTianqiSkills.formula(mk, foe, sk_mk)
	d_mk["coef"] = 4.0
	var mk_new := XTianqiSkills.formula(mk, foe, sk_mk)
	var mk_want := mk.atk * 4.0 * mk_pool
	XTianqiSkills.CAP_DECOUPLE_POOL = false
	var mk_old := XTianqiSkills.formula(mk, foe, sk_mk)
	XTianqiSkills.CAP_DECOUPLE_POOL = true
	d_mk["coef"] = keep_mk_c
	_check("t641.mikasa_unclamped",
		is_equal_approx(mk_real, mk.atk * float(keep_mk_c) * mk_pool)
		and is_equal_approx(mk_new, mk_want) and is_equal_approx(mk_old, mk.atk * cap44) and mk_new > mk_old * 1.25,
		[mk_real, mk_new, mk_want, mk_old, mk.atk * cap44])
	# (3) 带 skills 过滤的角色行 conds 仍进单段 eff（米拉 10140 鳞甲护身 ×1.3 → 4.68 压到 4.4，且测待拆过渡：10140 在 pending 时按 11、清 pending 后压到 4.4；钟离 5670 岩者 ×1.2 → 4.8 压到 4.4）
	var mira: XActor = s.actor(168)
	mira.learn_skill(10144)
	var sk_mira := XDB.rec("Skills", 10140)
	var d_mira: Dictionary = XTianqiSkills.data().skills["10140"].damage
	var mira_base := 0.0
	for k in d_mira.get("stats", {"atk": 1}):
		mira_base += float(d_mira.stats[k]) * float(mira.param(XTianqiSkills.STATS.find(str(k))))
	var mira_pend_cap := XTianqiBase.single_hit_cap(mira, 10140)
	var pend_dict: Dictionary = rules.get("single_hit_cap_pending", {})
	var keep_10140 = pend_dict.get("10140")
	pend_dict.erase("10140")
	var mira_got := XTianqiSkills.formula(mira, foe, sk_mira)
	if keep_10140 != null:
		pend_dict["10140"] = keep_10140
	var mira_cap := mira_base * cap44 / XTianqiSkills.hit_weight(d_mira)
	var t645_was := XTianqiBase.TUNE_T645
	var t838_was := XTianqiBase.TUNE_T838B
	XTianqiBase.TUNE_T645 = false  # 钟离用 T641 当时的权重，验证原有条件确实会触发上限
	XTianqiBase.TUNE_T838B = false  # T838 又收了岩脊的生命项，不关权重偏低、压不到上限
	XTianqiSkills.reload_table()
	var zl: XActor = s.actor(107)
	zl.learn_skill(5675)
	var sk_zl := XDB.rec("Skills", 5670)
	var d_zl: Dictionary = XTianqiSkills.data().skills["5670"].damage
	var keep_zl_c = d_zl.get("coef")
	var keep_zl_conds = d_zl.get("conds")
	d_zl["coef"] = 4.0
	d_zl["conds"] = []
	var zl_base := 0.0
	for k in d_zl.get("stats", {"atk": 1}):
		zl_base += float(d_zl.stats[k]) * float(zl.param(XTianqiSkills.STATS.find(str(k))))
	var zl_got := XTianqiSkills.formula(zl, foe, sk_zl)
	var zl_cap := zl_base * cap44 / XTianqiSkills.hit_weight(d_zl)
	d_zl["coef"] = keep_zl_c
	if keep_zl_conds != null:
		d_zl["conds"] = keep_zl_conds
	else:
		d_zl.erase("conds")
	XTianqiBase.TUNE_T645 = t645_was
	XTianqiBase.TUNE_T838B = t838_was
	XTianqiSkills.reload_table()
	_check("t641.skills_filtered_still_capped",
		is_equal_approx(mira_pend_cap, 11.0) and is_equal_approx(mira_got, mira_cap) and is_equal_approx(zl_got, zl_cap),
		[mira_pend_cap, mira_got, mira_cap, zl_got, zl_cap])
	# (4) 弱者、强者逐位不变（带无 skills 过滤角色 conds 的全员在条件激活状态下逐招比对精确 ==）
	s.actor(2).learn_skill(3792)
	foe.add_state(7)
	s.actor(39).learn_skill(4912)
	s.actor(151).learn_skill(9979)
	s.actor(162).learn_skill(10457)
	s.actor(162).hp = 1.0
	var ws_ids := [1, 2, 39, 102, 151, 162]
	var ws_checked := 0
	var ws_diff := []
	for sid_s in XTianqiSkills.data().get("skills", {}):
		if not str(sid_s).is_valid_int():
			continue
		var sp: Dictionary = XTianqiSkills.data().skills[sid_s]
		if not sp.has("damage") or sp.damage.has("flat"):
			continue
		var aid := int(sp.get("actor", -1))
		if not ws_ids.has(aid):
			continue
		var sk_w := XDB.rec("Skills", int(sid_s))
		if sk_w.is_empty():
			continue
		var act_w: XActor = s.actor(aid)
		var v_new := XTianqiSkills.formula(act_w, foe, sk_w)
		XTianqiSkills.CAP_DECOUPLE_POOL = false
		XTianqiBase.CAP_SUPER_INCL_TIER = false
		var v_old := XTianqiSkills.formula(act_w, foe, sk_w)
		XTianqiSkills.CAP_DECOUPLE_POOL = true
		XTianqiBase.CAP_SUPER_INCL_TIER = true
		ws_checked += 1
		if v_new != v_old:
			ws_diff.append([aid, int(sid_s), v_new, v_old])
	_check("t641.weak_strong_bitwise_same", ws_checked >= 20 and ws_diff.is_empty(), [ws_checked, ws_diff])
	XTianqiBase.TUNE_T643 = t643_was
	XTianqiSkills.reload_table()
	XTianqiBase.PHASE4 = false


## 端到端：每一处结算点开、关各断一次（只改测试里的临时数据，结束复原）
func _e2e(on: bool) -> void:
	var tag := "e2e_on." if on else "e2e_off."
	XTianqiBase.PHASE4 = on
	XTianqiBase.clear_cache()
	var s := _state()
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(81)
	a.param_mark_dirty()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	# （1）双回复药 28：11 回生命认 mhp 那一行、12 回魔法认 mmp 那一行（原来按 id 建索引，mmp 覆盖 mhp）
	var item := XDB.rec("Items", 28)
	var e_hp := XTianqiBase.abs_entry("item_fixed_heal", 28, "mhp")
	var e_mp := XTianqiBase.abs_entry("item_fixed_heal", 28, "mmp")
	_check(tag + "abs_two_rows", not e_hp.is_empty() and not e_mp.is_empty() and float(e_hp.new.pct) != float(e_mp.new.pct), [e_hp, e_mp])
	var seen := {}
	for eff in item.get("effects", []):
		var code := int(eff.code)
		if not code in [11, 12] or float(eff.value2) == 0.0:
			continue
		a.hp = 1.0
		a.mp = 0.0
		var r := {"skill": item}
		lg._effect(a, a, eff, r)
		var got := -float(r.get("hp" if code == 11 else "mp", 0.0))
		var cap := float(a.mhp if code == 11 else a.mmp)
		var v2 := float(eff.value2)
		if on:
			v2 = floorf(cap * float((e_hp if code == 11 else e_mp).new.pct) / 100.0)
		var want := floorf((cap * float(eff.value1) + v2) * a.rec * a.pha)
		seen[code] = true
		_check(tag + "item28_code%d" % code, got == want, [got, want, cap, eff])
	_check(tag + "item28_both", seen.has(11) and seen.has(12), seen)
	# （2）持续伤害 33（常数 300）：开着扣持有者生命上限 4%（T246 取整）（关波动、元素倍率 1）
	var st := XDB.rec("States", 33)
	var dot: Dictionary = st.get("dot", {})
	var keep_var = dot.get("variance")
	dot["variance"] = 0
	XExtDot.test_hooks = {"element_rate": func(_b, _e): return 1.0}
	a.hp = a.mhp
	a.add_state(33)
	var logs := []
	XExtDot.tick(lg, a, logs)
	var dmg := float(logs[0].hp) if not logs.is_empty() else -1.0
	var want_dot := floorf(float(a.mhp) * 4.0 / 100.0) if on else 300.0
	_check(tag + "ext_dot", dmg == want_dot, [dmg, want_dot, a.mhp, logs.size()])
	a.remove_state(33)
	XExtDot.test_hooks = {}
	if keep_var == null:
		dot.erase("variance")
	else:
		dot["variance"] = keep_var
	# （2b）T246 公式型持续伤害：643「1025 + a.mat*2」开着底数 1025 换成持有者生命上限 15%，a.mat×2 照旧；ABS_DOT_FORMULA 关着照原式；
	# 表里 mode＝raw 的 55（a.mat*5 回复）、95（b.mhp*0.03）开关都照原式（T246 起 raw 行也是字典，abs_value 不能把它当 pct 0 清零）
	XTianqiResist.KINDS = false  # 这几条只核底数怎么换；643 过抗性由 xiyou_t889_resist 核
	var mat := float(a.mat)
	var e643 := XTianqiBase.abs_entry("state_dot", 643)
	_check(tag + "dot643_row", not e643.is_empty() and int(e643.new.pct) == 15 and int(e643.new.base) == 1025, e643)
	var d643 := _dot_tick(lg, a, 643)
	var w643 := (floorf(float(a.mhp) * 15.0 / 100.0) if on else 1025.0) + mat * 2.0
	_check(tag + "dot643", d643 == w643, [d643, w643, a.mhp, mat])
	XTianqiBase.ABS_DOT_FORMULA = false
	var d643_off := _dot_tick(lg, a, 643)
	XTianqiBase.ABS_DOT_FORMULA = true
	_check(tag + "dot643_switch_off", d643_off == 1025.0 + mat * 2.0, [d643_off, mat])
	XTianqiResist.KINDS = true
	var v55 := XTianqiBase.dot_value(55, 1234.0, a, {})  # 55 开着时被天启篇改写（没有 dot），直接问换算函数
	_check(tag + "dot55_raw", v55 == 1234.0, v55)
	var d95 := _dot_tick(lg, a, 95)
	_check(tag + "dot95_raw", d95 == floorf(float(a.mhp) * 0.03 + 0.5), [d95, a.mhp])
	# （2c）T246 R1 P1-1：43 带减法，底数先换再算、max 0 照旧。低血持有者（新底数 < 1025）中防：原式为正、新式为负→不扣也不回；
	# 高血持有者中防：原式为负（原来截成 0 再换底数会凭空扣 新底数−1025）、新式为正→照新式；高血高防：新式也为负→不扣
	var foe43 := XEnemy.new().setup(1, 3, 100.0)
	var nb_foe := floorf(float(foe43.mhp) * 15.0 / 100.0)
	_check(tag + "dot43_low_pre", nb_foe < 1025.0, foe43.mhp)
	var nb_a := floorf(float(a.mhp) * 15.0 / 100.0)
	_dot43(lg, foe43, on, 0.0, floorf((nb_foe + 1025.0) / 4.0), tag + "dot43_low_hp_mid_def")
	_dot43(lg, foe43, on, 10.0, 100000.0, tag + "dot43_low_hp_high_def")
	if on:
		_check(tag + "dot43_high_pre", nb_a > 1025.0, a.mhp)
	_dot43(lg, a, on, 0.0, floorf((nb_a + 1025.0) / 4.0), tag + "dot43_high_hp_mid_def")
	_dot43(lg, a, on, 10.0, 100000.0, tag + "dot43_high_hp_high_def")
	_dot43(lg, a, on, 100.0, 50.0, tag + "dot43_high_hp_low_def")
	# P3-2：程序指纹对不上（天启篇改写过）→ 照原程序、警告一次
	var p43: Dictionary = XDB.rec("States", 43).get("dot", {}).get("program", {}).duplicate(true)
	p43.source.sha256 = "bad"
	XTianqiBase._warned.erase("dot:43")
	var r43 := XTianqiBase.dot_program(43, p43, a)
	_check(tag + "dot43_sha_mismatch", is_same(r43, p43) and XTianqiBase._warned.has("dot:43") == on, [is_same(r43, p43), XTianqiBase._warned.has("dot:43")])
	var good43: Dictionary = XDB.rec("States", 43).get("dot", {}).get("program", {})
	_check(tag + "dot43_program_copy", is_same(XTianqiBase.dot_program(43, good43, a), good43) != on)
	# （3）确认阶段：开着回复（3、4）也跳过 ×5——按真实结算比（T214：原来只看表里有没有 3、4，没看出 _active 只对敌人目标跳过）
	var rows := XTianqiNoDiffPassive.confirm_rows(a, [])
	var skip_ok := not rows.is_empty()
	for row in rows:
		var sk: Array = row.effects[0].skipTypes + row.effects[0].get("skipTypesAny", [])
		skip_ok = skip_ok and (sk.has(3) and sk.has(4)) == on
	_check(tag + "confirm_heal_x5", skip_ok, rows)
	var ally: XActor = s.actor(LVSIJI)
	var foe := XEnemy.new().setup(1, 3, 100.0)
	var heal := XDB.rec("Skills", 8)  # HP 回复（type 3）
	var mp_heal := heal.duplicate(true)
	mp_heal.damage.type = 4
	var confused := XDB.rec("Skills", 1)  # HP 伤害（type 1）打自己人
	var ratios := {}
	for pair in [["heal", heal, ally], ["mp_heal", mp_heal, ally], ["heal_self", heal, a], ["heal_foe", heal, foe], ["hit_ally", confused, ally], ["hit_foe", confused, foe]]:
		var r0 := XDamage.calculate(pair[1], a, pair[2], {"critical": false, "variance": false})
		var v0 := float(r0.value)
		var fin := XDamage.apply_state_effects(v0, pair[1], a, pair[2], [], "confirm")
		ratios[pair[0]] = fin / v0 if v0 != 0.0 else NAN
	var x5 := func(r) -> bool: return r > 4.99 and r < 5.01
	var x1 := func(r) -> bool: return r > 0.999 and r < 1.001
	var x6 := func(r) -> bool: return r > 5.9 and r < 6.1
	# 开着：我方回复（打自己人、自己、敌人）都不乘；关着：照乘 ×5（原版难度适应连治疗一起乘）
	for k in ["heal", "mp_heal", "heal_self", "heal_foe"]:
		_check(tag + "confirm_value." + k, x1.call(ratios[k]) if on else x5.call(ratios[k]), ratios)
	# 伤害：打敌人跟去全队 ×6（XTianqiNoX6，O-470，不随期四总开关）走；打自己人（混乱）都 ×6——T214 没动伤害这一支
	_check(tag + "confirm_value.hit_foe", x1.call(ratios.hit_foe) if not XTianqiNoX6.skip_types().is_empty() else x6.call(ratios.hit_foe), ratios)
	_check(tag + "confirm_value.hit_ally", x6.call(ratios.hit_ally), ratios)
	if on:  # 回退：HEAL_SKIP_ALLY = false 照原来——回复并进只对敌人生效的 skipTypes，打自己人照乘 ×5、打敌人不乘
		XTianqiBase.HEAL_SKIP_ALLY = false
		var back := {}
		for pair in [["heal", ally], ["heal_foe", foe]]:
			var v0 := float(XDamage.calculate(heal, a, pair[1], {"critical": false, "variance": false}).value)
			back[pair[0]] = XDamage.apply_state_effects(v0, heal, a, pair[1], [], "confirm") / v0
		XTianqiBase.HEAL_SKIP_ALLY = true
		_check(tag + "confirm_value.rollback", x5.call(back.heal) and x1.call(back.heal_foe), back)
	# （4）九线爆伤合计封顶：装备 0.5＋宝珠 0.2＝0.7，开着封到 0.3（扣 0.4），关着不封
	var by := {"SkETypeHarmRi": {}, "skillTypeDvup": {}, "skillPass": {}, "elementAmplify": {}, "passiveELUP": {}, "globalHarmRi": {},
		"critHarmRi": {"equip": 0.5, "orb": 0.2}, "books": {"globalHarmRi": {}, "critHarmRi": {}, "skillTypeDvup": {}, "SkETypeHarmRi": {}, "skillPass": {}, "elementAmplify": {}, "passiveELUP": {}}}
	var frame := {"normalAdd": 0.0, "finalAdd": 0.0, "criticalAdd": 0.7, "elementAdd": {}}
	XTianqiLedger.CAP_NINE = true  # T687 起合用顶（含九线爆伤）默认关，这里守回退路径
	var cut := XTianqiLedger.apply_nine_cap(XDB.rec("Skills", 1), a, frame, {"bySource": by}, {})
	XTianqiLedger.CAP_NINE = false
	var crit_cut := float(cut.get("crit", 0.0))
	_check(tag + "nine_crit_cap", is_equal_approx(crit_cut, 0.4) if on else crit_cut == 0.0, [cut, frame])
	_check(tag + "nine_crit_frame", is_equal_approx(float(frame.criticalAdd), 0.3 if on else 0.7), frame)
	# （5）伤害详情：开着带 gaze（K 本身），关着没有
	var res := XDamage.calculate(XDB.rec("Skills", 1), a, XEnemy.new().setup(1, 3, 100.0), {"critical": false, "variance": false})
	var g = res.breakdown.row.get("gaze")
	_check(tag + "damage_gaze", (g is Dictionary and is_equal_approx(float(g.k), K_TABLE) and str(g.name) == "天启注视") if on else g == null, g)
	# （6）骑士 U（整数百分比）：表里先填 100＝等于原稿；临时改成 crit 6／no_crit 6 看本体、影子血量是 6%（向零取整）
	var cr: Dictionary = XTianqiBalance.data().combat_rules
	var keep_u = cr.get("boss_hp_temp_unit")
	var line := "plague"
	var key := "zhengdao"
	XTianqiBase.PHASE4 = false
	var hp0 := float(XTianqiHorsemen.stats(line, key).hp)
	var sh0 := float(XTianqiHorsemen.shadow_stats(line, key).hp)
	XTianqiBase.PHASE4 = on
	var hp100 := float(XTianqiHorsemen.stats(line, key).hp)  # U＝100（表里默认）：血量等于原稿
	_check(tag + "knight_u100", hp100 == hp0, [hp100, hp0])
	cr["boss_hp_temp_unit"] = {"crit": 6, "no_crit": 6}
	var u := 6
	var hp1 := float(XTianqiHorsemen.stats(line, key).hp)
	var sh1 := float(XTianqiHorsemen.shadow_stats(line, key).hp)
	_check(tag + "knight_u", hp1 == (float(int(hp0) * u / 100) if on else hp0) and sh1 == (float(int(sh0) * u / 100) if on else sh0), [hp0, hp1, sh0, sh1, u])
	if keep_u == null:
		cr.erase("boss_hp_temp_unit")
	else:
		cr["boss_hp_temp_unit"] = keep_u
	# （8）绕过结算直接扣敌人血（scale_direct）：开着再乘 K；反弹（gaze＝false）不乘
	var en: XBattler = lg.enemies[0]
	var base6 := maxf(1.0, floorf(600.0 * XTianqiNoX6.hp_unit())) if XTianqiNoX6.on() else 600.0
	var want_k := maxf(1.0, floorf(base6 * K_TABLE)) if on else base6
	# T501 R2：敌人最大生命统一 ×enemy_hp_pct%（开着 40，关着／西游档 100 原样）；开关 ENEMY_HP_SCALE 关掉回原值
	var raw0: float = (en as XEnemy)._param_raw(0)
	var want_mhp := maxf(1.0, floorf(raw0 * 40.0 / 100.0)) if on else raw0
	var mhp_on := float(en.mhp)
	XTianqiBase.ENEMY_HP_SCALE = false
	en.param_mark_dirty()
	var mhp_off := float(en.mhp)
	XTianqiBase.ENEMY_HP_SCALE = true
	en.param_mark_dirty()
	_check(tag + "enemy_hp_pct", XTianqiBase.enemy_hp_pct() == (40 if on else 100) and mhp_on == want_mhp and mhp_off == raw0, [raw0, mhp_on, want_mhp, mhp_off])
	# T501 R2：反弹（不乘 K）跟敌人生命同缩 enemy_unit（1/6 × 敌人生命折算 40%）；乘 K 的那路只缩 1/6
	var eu := XTianqiNoX6.enemy_unit()
	var want_ref := maxf(1.0, floorf(600.0 * eu)) if eu != 1.0 else 600.0
	_check(tag + "scale_direct_k", XTianqiNoX6.scale_direct(a, en, 600.0) == want_k and XTianqiNoX6.scale_direct(a, en, 600.0, false) == want_ref \
		and XTianqiNoX6.scale_direct(en, a, 600.0) == 600.0, [XTianqiNoX6.scale_direct(a, en, 600.0), want_k, XTianqiNoX6.scale_direct(a, en, 600.0, false), want_ref])
	# （7）表外角色：开着也回落职业曲线
	var out_id := 0
	for id in range(1, 400):
		if not XDB.rec("Actors", id).is_empty() and str(XDB.rec("Actors", id).get("name", "")) != "" and not XTianqiBase.has_actor(id):
			out_id = id
			break
	if out_id > 0:
		XTianqi._joining = true
		s.add_actor(out_id)
		XTianqi._joining = false
		var o: XActor = s.actor(out_id)
		o.change_level(50)
		_check(tag + "out_of_table", is_nan(XTianqiBase.param_base(o, 2)) and is_equal_approx(o.param_base_direct(2), float(o.class_data().params[2][o.level])), [out_id, o.param_base_direct(2)])
	else:
		_check(tag + "out_of_table_found", false, "表外角色没找到")
	XTianqiBase.PHASE4 = false


## 【cc·T220 R1】小A P2-3：三开关（期四、熟练度、烙印）全开＋七印＋词条，真跑两回合（start_turn → 逐个 decide/act → end_turn）。
## 只查跑得通：没有脚本卡死、我方 K 那一项＝表里的 K×烙印、敌人掉血、没有负生命
func _joint_smoke() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiSkills.MASTERY = true
	XTianqiBrand.ENABLED = true
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	var s := _state()
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(81)
	XZhenqi.data(a)
	a.zhenqi["brand_carved"] = 1
	a.zhenqi["brand_realm"] = XTianqiBrand.last_realm()
	a.zhenqi["brand"] = 100 * XTianqiBrand.scale()
	a.keep_unequippable = true
	var w := XGear.create("weapon", 1, s)
	if w.is_empty():
		w = {"kind": "weapon", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1}
	XTianqiQiyinEffects.mark(w, {"kind": "weapon", "seal": "bai", "wtype": "hidden"})
	a.equips[0] = w
	a.equips[1] = {"kind": "armor", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3,
		"tianqi_affixes": [{"key": "lifesteal", "tier": 4, "grade": "perfect", "extra": {}}, {"key": "expose", "tier": 4, "grade": "normal", "extra": {}}]}
	for id in s.party:
		s.actor(id).param_mark_dirty()
		s.actor(id).recover_all()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var k_ok := is_equal_approx(float(XTianqiCombat.dealt_parts(a, s).k), XTianqiBase.k_base(s) * 1.5)
	var hp0: float = lg.enemies.reduce(func(acc, e): return acc + e.hp, 0.0)
	var acted := 0
	for round_i in 2:
		if lg.is_over():
			break
		lg.start_turn()
		var guard := 0
		while not lg.is_over() and guard < 40:
			guard += 1
			var u = lg.next_subject()
			if u == null:
				break
			var cmd: Array = lg.decide(u)
			lg.act(u, cmd[0], cmd[1])
			acted += 1
		if not lg.is_over():
			lg.end_turn()
	var hp1: float = lg.enemies.reduce(func(acc, e): return acc + e.hp, 0.0)
	var neg := (lg.actors + lg.enemies).filter(func(b): return float(b.hp) < 0.0)
	_check("joint_smoke", XTianqiSkills.cards_on(s) and XTianqiSkills.mastery_on() and XTianqiBrand.on(s) and k_ok and acted >= 4 and hp1 < hp0 and neg.is_empty(),
		[XTianqiSkills.cards_on(s), XTianqiSkills.mastery_on(), XTianqiBrand.on(s), k_ok, acted, hp0, hp1, neg.size()])
	lg.end_battle(0)
