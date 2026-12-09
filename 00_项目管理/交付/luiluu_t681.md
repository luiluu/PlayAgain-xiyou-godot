# 交付：luiluu/t681

- 车道／工作者：T681（T013 3C 天启篇道法本体＋剩余 10 条境支联动全接线＋D271 五档四线消融与 R1 返修）／小A（Gemini 4 Neon＋high，职级 P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·T681·未经审查】T013 3C 天启篇道法本体、剩余 10 条境支联动全接线（含 2K 劫印补接）与五档四线消融（含 R1 返修 P2-1/2/3 与 P3-2/3/6/7）（dev.待定）

- 依据：Kyo 12-03 事项 73；私密仓 `协作交接/拆卡草稿/T522_后续卡草稿.md` 第二节 3C、`协作交接/派单/T513_二三期拆卡.md` 第 49 行、`重制设定/天启篇_原版养成线重做方案_v0.2.md`／`v0.3.md` 第三节第 5 条、`重制设定/天启篇_全局数值预算_v0.16.md`（附表一 3C）与 `v0.17.md`、D290；协调 12-09 批复（选 A 完整做齐 3C，扩文件授权，`benxian` 维持 `hidden: true`，顺手补接 2K 劫印，三项未定数先标暂定落表待 Kyo 定）；cc Opus 换家核查报告（`协作交接/核查报告/T681_cc核查报告.md`）与返修 R1 派单（`协作交接/派单/T681_返修R1.md`）及协调 12-09 R1 口径答复。只管天启篇，西游档零改动（`XTianqi.active` 守卫）。
- 玩家可见：天启篇闭关页新增「道法」入口（不染／砥柱／迎劫各悟 1 个、每人上限 3 个，三选一／选清心五选一，候选钉住不重选、悟后不可重选），天启篇 9 种道法与全部剩余境支联动实装生效；西游档零改动。
- **数据表与校验（`modes/xiyou/tianqi_data/brand.json`、`03_转换工具/天启篇数据校验.py`）**：
  - 在 `brand.json` 新增 `realm.daofa` 段：全整数参数（附则 E 零小数），`slots: [1, 3, 5]`、`base_choices: 3`、`max_count: 3`、`full_from_realm: 4`、`half_scale_pct: 50`、`full_scale_pct: 100`，列齐 9 种天启篇重做道法（连击／分神／灵台／本命兵／灵根／回春／金身／破甲／护法），三项暂定数标 `provisional: true`（见下文「暂定数，待 Kyo 定」）；第 19 条逆命本线支 `benxian` 维持 `hidden: true` 不动。
  - 同步在 `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 增补 `realm.daofa` 校验规则并跑到 0。
- **3C 天启篇道法本体与独立回退开关（`tianqi_brand_realm.gd`、`zhenqi.gd`、`actor.gd`、`damage.gd`、`battler.gd`、`battle_logic.gd`）**：
  - 新增独立回退开关 `XTianqiBrandRealm.DAOFA_ENABLED := true`（O-待定；`false` 关闭天启篇 9 种新道法与闭关悟道法入口；**R1 P2-3 加固**：`zhenqi.gd` 4 处原版道法入口与 `actor.gd` 2 处原版连击／分神入口全部改为直接以 `XTianqi.active(XState.current)` 隔离，与 `XTianqiBrand.ENABLED`／`XTianqiBrandRealm.ENABLED`／`DAOFA_ENABLED`／`LINKS_ENABLED`／`XTianqiLedger.NINE_OFF` 任意开关组合完全解耦，32 种开关组合均不向天启篇泄漏原版 +333% WPNM／+500% ELUP／+100% 金身／−30% 护法／×0.5 破甲／原版连击／原版分神；西游档零改动）。
  - 悟道法流程：不染(1)／砥柱(3)／迎劫(5) 心魔立境选完境支后自动直跳悟道法页（普通逛境支页仍回一览，不破坏既有流程），闭关角色页新增「道法（已悟 N/3）」入口；候选走世界流 `s.world_random().next_index_mod(..., "tianqi_daofa")` 掷出并钉住在 `zhenqi.brand_daofa_roll`（含本命兵／灵根随机专精项），读档不变（`XZhenqi.from_save` 仅在本来存在时保留，西游档逐字节不变）；已悟满 3 个或已选槽位不可重选。
  - 9 种重做道法全部实装（真形前 50%、真形起 100%，本命兵叠锋骨 +50%，全部三道法叠问天 +30%，整数截断；**R1 P2-1**：`guard_per_battle`、`extra_hits`、`per_battle`、`turns` 全部改真读表，改 `brand.json` 即生效无需改代码）：
    - **本命兵**（`damage.gd`）：装备指定武器时技能伤 +10%（锋骨 +15%、锋骨+问天 +19%）进技能伤池 `frame.normalAdd`。
    - **灵根**（`damage.gd`）：指定元素伤 +10%（问天 +13%）进元素伤池 `frame.elementAdd`。
    - **回春**（`damage.gd`）：施法者给出 HP 治疗 +10%（问天 +13%）。
    - **金身**（`zhenqi.gd`→`battler.gd`）：自身获得护盾 +20%（问天 +26%）。
    - **破甲**（`zhenqi.gd`→`battler.gd`）：攻击附加降防 10%（问天 13%，对首领整数减半 5%／问天 6%），持续回合真读 `pojia.effect.turns`（默认 2 回合，改表 0 则不挂 2705）。
    - **护法**（`tianqi_brand_realm.gd`、`battle_logic.gd`）：常驻承伤 −10%（问天 −13%）进承伤池 `taken_parts.daofa_hufa`（不叠原版 −30%），并每场 `hufa.effect.guard_per_battle` 次（暂定 1）替 HP<`guard_hp_below_pct`%（暂定 30%）队友挡敌方单体伤害［暂定］。
    - **分神**（`battle_logic.gd`）：每场 `fenshen.effect.per_battle` 次（默认 1）替身挡下敌方单体攻击／减益技能。
    - **连击**（`battle_logic.gd`）：普攻 `chance_pct`%（暂定 25%，真形前 12%、问天 32%）追加 `lianji.effect.extra_hits` 击（暂定 1，换目标排除隐身敌），走 `XTianqiLedger.take_extra` 计入每回合最多多动 1 次上限［暂定］。
    - **灵台**（`battle_logic.gd`）：战后保留 30%（真形前 15%、问天 39%）TP、上限 50 存 `zhenqi.brand_daofa_tp`，下场开战自动恢复并清除［暂定］。
- **剩余 10 条境支联动全接线（T676 留 3C 的 9 条＋补接 2K 劫印 1 条）**：
  - **涤尘**（`battle_logic.gd`）：回合末 15% 几率自身清除 1 个可清除有害状态（走战斗随机流 `rule`，不碰不可清状态与死亡）。
  - **清心**（`tianqi_brand_realm.gd`）：悟道法候选由 3 扩至 5。
  - **映元**（`tianqi_elements.gd`）：打中本层弱点系且造成正伤害回复自身最大魔法 3%（受绝粮 `XTianqiHorsemen.starved` 约束）。
  - **锋骨**（`tianqi_brand_realm.gd`）：道法本命兵加成 ×1.5（+10% → +15%）。
  - **回澜**（`damage.gd`、`battler.gd`）：施法者给出的 HP 治疗与护盾 +6%（R1 P3-3 护盾侧限 `self is XActor`，避免我方行动期间敌人反应盾误吃 +6%）。
  - **积沙**（`tianqi_affix_battle.gd`）：技能 MP／TP 消耗 −6%。
  - **照形**（`tianqi_alien_affix.gd`）：非终焉级（侵染／蚀骨／化形 `lv<3`）异化词条收益项 +20%（临终攻、节俭减耗、带毒几率；终焉级 `lv==3` 排除、代价项不放大）。
  - **劫印**（`tianqi_runewords.gd`，补接 2K）：生效符文之语「数」段全部 5 类（攻／治／守／盾／减益命中）经 `_effective_pct` 调 `runeword_num_scaled_pct` 整数 ×1.5（例 +15% → +22%）。
  - **逆鳞**（`tianqi_rewards.gd`）：四件骑士遗物代价项减三成（−30%：战争承伤 +15%→+10.5%、瘟疫出伤 −22%→−15.4%、饥荒受疗 −33%→−23.1%、死亡暴击倍率 0.0→0.30 / 0.5→0.65）。
  - **问天**（`tianqi_brand_realm.gd`）：三个道法效果 +30%。
- **R1 返修验证与重做消融**：专项 `tests/xiyou_tianqi_t681_3c.tscn` 扩至 **74/74**（新增 P2-1 改表生效 8 项、P2-3 全 32 开关组合＋西游对照 2 项、P3 顺手修 4 项）；核心回归专项 `xiyou_tianqi_brand_realm` 86/86、`xiyou_zhenqi_daofa` 70/70、`xiyou_tianqi_brand` 248/248、`xiyou_tianqi_nine_off` 19/19 全过；工具回归 25/25 与四大静态校验全过；P2-2 重做消融按 T675/T695 已定标尺层（32/33 层）分五档覆四线（含 `plague`）＋B 档 33 层 12 场加密＋B 档 s2 单道法逐项消融与 `--hp-audit` 账本全部入仓（0 中止、只报数不调数）；云端全量整轮（`--mode full`）**919/919** 场景、**16/16** 片全部通过（run `48285455331`）。

## R1 返修逐项处置（对应 `T681_cc核查报告.md` 与 `T681_返修R1.md`）

### P2 全部已修

1. **P2-1（4 个表键改代码真读表＋改表生效测试）**：
   - `tianqi_brand_realm.gd`：`hufa_guard_for` 改读 `hufa.effect.guard_per_battle`（每场计次 `c[DAOFA_HUFA][m] < cap`，`cap<=0` 不替挡）；`fenshen_block` 改读 `fenshen.effect.per_battle`（每场计次 `c[DAOFA_FENSHEN][t] < cap`，`cap<=0` 不挡）；`lianji_followup` 改读 `lianji.effect.extra_hits`（循环追加 `hits` 击，`hits<=0` 直接跳过且不耗多动预算）；新增 `daofa_pojia_turns()` 读 `pojia.effect.turns`；`daofa_skill_view` 同步读这 4 个键渲染技能说明。
   - `battler.gd`：`_add_state` 对 `POJIA_STATE(2705)` 在天启篇下按 `daofa_pojia_turns()` 覆写 `state_turns[2705]`（放在 `reset_state_counts` 后、`XTianqiTrumpet.state_added` 前，不破坏号卷延时长；`turns<=0` 或关开关直接不挂状态；西游档零改动）。
   - 测试：`tests/xiyou_tianqi_t681_3c.gd` 新增 `_test_p2_1_table_driven()` 8 条断言，逐项修改内存表值（`guard_per_battle=2/0`、`per_battle=2/0`、`extra_hits=2/0`、`turns=4/0`）验证实战行为与技能视图同步变化，随后 `clear_cache()` 还原。
2. **P2-3（全开关组合隔离干净＋32 组合全覆盖测试）**：
   - `zhenqi.gd`：`shield_effect_bonus`、`hp_damage`、`pojia_rate`、`skill_view` 4 处守卫由 `XTianqiBrand.on()` 改为 `XTianqi.active(XState.current)`；`tianqi_brand_realm.gd` `daofa_skill_view` 同步改为 `XTianqi.active(XState.current)`。无论 `XTianqiBrand.ENABLED`、`XTianqiBrandRealm.ENABLED`、`DAOFA_ENABLED`、`LINKS_ENABLED` 怎么组合，天启篇都不会退回西游原版（+333% WPNM、+500% ELUP、+100% 金身、−30% 护法、×0.5 破甲）。
   - `actor.gd`：`attack_times_add` 与 `action_plus_set` 的原版连击／分神分支补 `and not XTianqi.active(XState.current)`，即使回退 `XTianqiLedger.NINE_OFF=false` 也不泄漏原版连击／分神进天启篇；`_skills_switches()` 同步纳入 `XTianqiBrand.ENABLED` 与 `XTianqiLedger.NINE_OFF` 防缓存陈旧。
   - 测试：`tests/xiyou_tianqi_t681_3c.gd` 新增 `_test_p2_3_switch_matrix()`，穷举 5 开关全部 **2^5 = 32 种组合**逐项断言零泄漏，并补西游档原版连击／分神完好对照；同步更新 `tests/xiyou_tianqi_nine_off.gd:210` `daofa_off` 旧断言（原断言 `NINE_OFF=false` 时天启篇恢复原版连击 +1／分神 +1.0，与 P2-3 要求矛盾，改为断言 `NINE_OFF` 开关两态在天启篇均不泄漏原版连击／分神，而同文件 `aplus_daofa_xiyou_same` 仍断言西游档照旧生效；19/19 全过）。
3. **P2-2（消融重做＋补 plague 线＋B 档 12 场加密＋B 档 s2 单道法逐项消融）**：
   - 详见下方「数值报告（R1 重做）」，全部原始数据入仓 `00_项目管理/交付截图/luiluu_t681/`（5 份 JSON，均在最新代码头＋干净临时 HOME＋`VP_TEST_MODE=false` 下跑出，0 中止、只报数不调数）。

### P3 逐条核查与处置

| 编号 | 问题摘要 | 本单处置 |
| --- | --- | --- |
| P3-1 | 映元每段命中都触发（群攻／多段每次命中回 3% MP），设计稿未写单次行动上限 | **保留现行为，转请 Kyo 拍板**是否限每次行动最多触发 1 次（不擅自改口径）。 |
| P3-2 | 连击换目标未排除隐身敌人（`e.hidden`） | **已修**：`tianqi_brand_realm.gd` `lianji_followup` 选目标／换目标均加 `not e.hidden`，并补专项 `p3_2.lianji_skips_hidden_enemy`、`p3_2.lianji_no_visible_enemy`。 |
| P3-3 | 回澜护盾按 `acting_battler()` 认施法人，我方行动期敌人反应盾可能误吃 +6% | **已修**：`battler.gd` `add_shield` 仅对 `self is XActor` 施加回澜 +6%，并补专项 `p3_3.huilan_not_boost_enemy_shield`。 |
| P3-4 | 破甲状态 2705 降双防，养成线 v0.2 第 279 行写「降物防」、第 388 行写「降防」两处不一致 | **保留现行为（双防），转请 Kyo 拍板**是否改为只降物防。 |
| P3-5 | 护法 −10% 与境底 −10%、3B 条件 −6~8% 同组相加，承伤最深约 −34% | **已知提示**：均符合设计稿单项数，记入后续不死队实跑口径，本单不调数。 |
| P3-6 | `daofa_skill_view` 每次现编译 2~3 个正则 | **已修**：`tianqi_brand_realm.gd` 预编译为 4 个静态缓存正则（`_daofa_strip_re1/2/atkst`、`_daofa_desc_re`）。 |
| P3-7 | 老档若有 4 个道法且第 4 个为破甲，`has_daofa` 与 `active_daofas` 口径差 | **已修**：`daofa_skill_view` 对非生效破甲一并剥离 `passiveATKST2705`，`battle_logic.gd:3510` 天启篇改用 `XTianqiBrandRealm.has_tianqi_daofa`（西游档不变），并补专项 `p3_7.4th_daofa_pojia_stripped`。 |

## 暂定数，待 Kyo 定

以下 3 项道法在《原版养成线重做方案 v0.2／v0.3》中仅定方向未给整数，经协调 12-09 批复先按全整数落入 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/brand.json`（均标 `"provisional": true`）。**R1 P2-1 修复后全部参数（含次数与回合数）均已真读表，改表即可生效，无需改代码**：

| 道法 | `brand.json` 键 | 本单暂定整数（真形起全额） | 真形前（50%）／叠问天（+30%） | 说明 |
| --- | --- | --- | --- | --- |
| 连击 `lianji` | `effect.chance_pct` / `extra_hits` | 普攻 **25%** 几率追加 **1** 击 | 12% ／ 32%（击数读 `extra_hits`） | 走 `XTianqiLedger.take_extra`，计入每回合最多多动 1 次预算 |
| 灵台 `lingtai` | `effect.keep_tp_pct` / `tp_cap` | 战后保留 **30%** 当前 TP，上限 **50** | 15% ／ 39%（上限固定 50） | 存 `zhenqi.brand_daofa_tp`，下场开战自动带入并清除 |
| 护法 `hufa`（替挡部分） | `effect.guard_hp_below_pct` / `guard_per_battle` | 每场 **1** 次，替生命低于 **30%** 队友挡 1 次敌方单体伤 | 次数读 `guard_per_battle`、血线读 `guard_hp_below_pct` | 常驻承伤 −10% 为稿定数，仅替挡血线与次数为暂定 |

另请 Kyo 顺带拍板 2 项设计稿细节（来自核查报告 P3-1／P3-4）：
1. **映元（P3-1）**：群攻／多段命中弱点时，是维持「每次命中各回 3% MP」，还是改为「每次行动最多触发 1 次」？
2. **破甲（P3-4）**：是维持「降双防」（对齐状态 2705 与 v0.2 第 388 行「降防」），还是改为「只降物防」（对齐 v0.2 第 279 行）？

注：第 19 条逆命本线支 `benxian` 照 T676 与协调 12-09 拍板继续维持 `hidden: true` 不动。

## 交接板

- 下一步：交复核与合并；将「暂定数，待 Kyo 定」3 项及 P3-1／P3-4 转 Kyo 拍板；T013 三期 3A／3B／3C／3D 现已齐备。
- 用户试玩说明：天启篇闭关角色页新增「道法」入口与破境悟道法流程，9 种天启篇道法与全部 18 条通用境支联动均已实装生效；天启篇未开放，闭关临时道法界面文字待小A 文字审；西游档零改动。
- 需要用户决定：上述 3 项道法暂定整数（连击 25%/1 击、灵台 30%/上限 50、护法替挡 HP<30% 每场 1 次）以及映元单次行动上限（P3-1）、破甲降双防或仅降物防（P3-4）请 Kyo 拍板。

## 进度账

- 部件 9（数值总账与养成，T013 3C 道法本体＋剩余 10 条境支联动全接线＋R1 返修）：完成 +0.06（天启篇 9 道法、世界流钉住 3/5 选 1、剩余 10 条境支联动含 2K 劫印全部实装，R1 补齐 4 键真读表、全 32 开关组合隔离、五档四线重做消融与 B 档 s2 临界点实证定位）。

## 可优化（流程／工具／效率）

- 已做：`03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t681_3c_ablation.gd` 支持 `--floor-map`、`--all-lines`、`--seed-only`、`--trace-turns` 及单道法／单境支过滤模式（`only_daofa:<k>`／`skip_daofa:<k>`／`skip_branch:<k>`／`daofa_only`），便于定位任意机制的边际贡献（删参数即可回退）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiBrandRealm.DAOFA_ENABLED`（新增独立开关，O-待定） | 5 处生产读写／声明（`git grep -n 'DAOFA_ENABLED' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`tianqi_brand_realm.gd:39,76`、`actor.gd:755`）及测试／消融脚本 | 默认 `true`；关为 `false` 立即关闭天启篇 9 种新道法与闭关悟道法入口，且全 32 种开关组合均不向天启篇泄漏原版道法；西游档零改动。 |
| `XTianqiBrandRealm.page` / `pick_page` / `set_page` | 4 处生产调用（`git grep -nE 'XTianqiBrandRealm\.(page\|pick_page\|set_page)\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`zhenqi.gd:1003,1004,1005,1006`） | 新增可选参数 `node = {}` 与 `from_trial = false`；旧调用签名完全兼容，仅破境心魔后带 `from_trial=true` 在不染／砥柱／迎劫选完境支后直跳悟道法（`xiyou_tianqi_brand_realm` 86/86 全过）。 |
| `XZhenqi.shield_effect_bonus` | 1 处生产调用（`battler.gd:330`） | R1 改为 `XTianqi.active(XState.current)` 分流至 `XTianqiBrandRealm.daofa_shield_in_bonus(b)`，关任意上级开关均返回 0；西游档零改动（`xiyou_zhenqi_daofa` 70/70 全过）。 |
| `XZhenqi.hp_damage` | 1 处生产调用（`battle_logic.gd:3803`） | R1 改为 `not XTianqi.active(XState.current)` 才走原版护法 −30%；天启篇任何开关组合均不泄漏原版 −30%；西游档零改动。 |
| `XZhenqi.pojia_rate` | 1 处生产调用（`battler.gd:624`） | 新增可选参数 `target = null`；R1 改为 `XTianqi.active(XState.current)` 分流至 `XTianqiBrandRealm.daofa_pojia_rate`，关任意上级开关均返回 1.0；西游档零改动。 |
| `XZhenqi.skill_view` | 1 处生产调用（`actor.gd:787`） | R1 改为 `XTianqi.active(XState.current)` 分流至 `XTianqiBrandRealm.daofa_skill_view`（预编译静态正则、剥离原版大额标签、非生效第 4 道法破甲一并剥离）；`actor.gd:755` 同步纳入 `XTianqiBrand.ENABLED` 与 `XTianqiLedger.NINE_OFF` 防缓存陈旧；西游档零改动。 |
| `XActor.attack_times_add` / `action_plus_set` | 战斗行动次数与追加行动入口（`actor.gd:1406,1411`） | R1 对原版道法连击／分神补 `and not XTianqi.active(XState.current)`，即使 `XTianqiLedger.NINE_OFF=false` 也不向天启篇泄漏原版连击／分神；西游档零改动。 |
| `XBattler.add_shield` / `_add_state` | 13 处护盾调用与状态附加入口（`battler.gd:333,612`） | `add_shield` 仅当 `self is XActor` 且施法者激活回澜时乘 `1.06`（R1 P3-3 排除敌人反应盾）；`_add_state` 对天启篇 `POJIA_STATE(2705)` 真读 `brand.json pojia.effect.turns`（`turns<=0` 或关开关不挂状态）；西游档零改动。 |
| `XTianqiRunewords`（`attack_mult`／`heal_mult`／`guard_mult`／`shield_mult`／`debuff_rate_add`） | 5 处生产调用（`damage.gd:530,531,664`、`tianqi_skills.gd:1881`、`battle_logic.gd:3941`） | 统一经 `_effective_pct(a, rec)` 调 `XTianqiBrandRealm.runeword_num_scaled_pct` 接入迎劫境支劫印（×1.5 整数截断）；未选劫印或西游档恒原值。 |
| `XTianqiRewards.hp_damage` / `cri_mult` | 2 处生产调用（`battle_logic.gd:3739`、`battle_logic.gd:3360`） | 仅在佩戴四骑士遗物且激活天启篇境支逆鳞时将代价项缩 30%；未选逆鳞或西游档原样。 |
| `XTianqiAlienAffix`（`param_rate`／`cost`／`after_apply`） | 3 处生产调用（`tianqi_affix_battle.gd`） | 仅在装备非终焉级（`lv<3`）天启异化词条且激活境支照形时将收益项整数放大 +20%，终焉级与代价项不动。 |
| `XBattleLogic`（`setup`／`end_battle`／`apply`／`end_turn`）、`XTianqiElements.after_apply`、`XZhenqi.menu` | 战斗主链与闭关入口（均守卫在 `XTianqi.active`／`XTianqiBrand.on`／`XTianqiBrandRealm.daofa_on` 下） | R1 同步将 `battle_logic.gd:3510` 的 `pojia_actor` 天启篇改为 `has_tianqi_daofa`（P3-7）；西游档零走入。 |

## 数值报告（R1 重做：五档分开、补全 plague 线、B 档 12 场加密与 s2 单道法逐项消融）

### 标尺层来源与口径（严格只报数、不调数）

- **标尺层依据**：沿用 **T675 基准队对照（T695 干净重跑）**（`00_项目管理/归档/交付截图/luiluu_t675/T675_符文之语全角色矩阵报告.md` 第五节，亦为 T680 R1／T720 五档消融口径）与 **T539 标尺 v0.2**（`重制设定/天启篇_1至30层进度标尺_v0.2.md` 第五节：32～36 层为 D271 毕业标尺）：
  - **寻常（X）／艰险（A）／九死（B）**：测 **33 层（鸿蒙老祖）**（T695 已实测 A／B 在 32 层伏羲均为 0/3 全负或超时，33 层可出有效胜场对照）；
  - **炼狱（C）／证道（D）**：同时测 **32 层（伏羲）与 33 层（鸿蒙老祖）**两层（C 档两层均 4/4 稳胜；D 档 33 层恒 1～2 回合秒杀，故以 **32 层伏羲**为 D 档主观测层，33 层一并附报对照）。
- **四线覆盖与样本量**：
  1. **五档主消融**：每档每层 **4 个种子（`1,2,3,4`）依次覆盖 `war`、`famine`、`death`、`plague` 四条线**（每档每层 4 场 × 3 模式，全 7 格 × 4 场 × 3 模式 = **84 场**），**绝不跨档混算中位数**，且「胜场回合中位」与「全有效场回合中位」分列；
  2. **B 档加密消融**：按协调 R1 要求，B 档 33 层加做 **3 种子（`1,2,3`）× 4 线（`war`/`famine`/`death`/`plague`）= 12 场/模式**（3 模式共 **36 场**）；
  3. **B 档 s2 单道法逐项消融**：针对 B 档 33 层 s2（`famine`）15→5 异常，做 **16 组模式**（一次只开一种道法、一次只关一种道法、境支开关对照）并附加 `--hp-audit` 完整伤害／回血账本。
- **模式与干净环境**：三模式共用同队、同配装、同种子，纯切开关对照（`all_off`：`DAOFA=false, LINKS=false`；`daofa_off`：`DAOFA=false, LINKS=true`；`all_on`：`DAOFA=true, LINKS=true`）；全部在干净临时 `HOME`、`VP_TEST_MODE|real=false|isolated=false` 下跑出，**事件中止 0 场**，全部计入。
- **入仓原始数据（5 份 JSON，均可独立重算）**：
  - `00_项目管理/交付截图/luiluu_t681/ablation_all_off.json`
  - `00_项目管理/交付截图/luiluu_t681/ablation_daofa_off.json`
  - `00_项目管理/交付截图/luiluu_t681/ablation_all_on.json`
  - `00_项目管理/交付截图/luiluu_t681/ablation_B_f33_12cases.json`
  - `00_项目管理/交付截图/luiluu_t681/ablation_B_s2_per_daofa.json`

### 一、五档分开汇总（4 种子覆全四线，不跨档混算；0 场中止）

| 档位 | 标尺层 | 模式 | 胜/有效（胜/负/超时） | 胜场回合中位 | 全有效回合中位 | 胜场提速（`all_off→on` / `daofa_off→on`） | 本档主因说明 |
| --- | --- | --- | --- | ---: | ---: | --- | --- |
| **寻常（X）** | 33 层（鸿蒙） | `all_off` / `daofa_off` / `all_on` | 1/4(1/1/2) → 2/4(2/1/1) → 1/4(1/1/2) | **21.0 → 18.0 → 14.0** | 23.0 → 18.0 → 19.5 | **1.50× / 1.29×**（仅 1 胜场 s2） | 仅 2 境半额（本命兵 +7%），s2 胜场提速来自本命兵+锋骨+映元；s3 death 在 `daofa_off` 18t 险胜而 `all_on` 随机流偏移超时（残 25.2%），小样本波动大 |
| **艰险（A）** | 33 层（鸿蒙） | `all_off` / `daofa_off` / `all_on` | 1/4(1/3/0) → 1/4(1/3/0) → 1/4(1/3/0) | **20.0 → 22.0 → 19.0** | 13.5 → 11.0 → 11.0 | **1.05× / 1.16×**（仅 1 胜场 s2） | 同样仅立 2 境半额，s2 胜场道法仅提速 1.16×（22→19t）；其余 3 线均团灭（负场 6～14t 为团灭时长） |
| **九死（B）**（4 场表） | 33 层（鸿蒙） | `all_off` / `daofa_off` / `all_on` | 2/4(2/2/0) → 2/4(2/2/0) → 2/4(2/2/0) | **14.0 → 11.5 → 5.0** | 10.0 → 8.0 → 5.0 | **2.80× / 2.30×**（临界点跳变，见下表 12 场） | 2 胜场（s1/war、s2/famine）均落到鸿蒙老祖第 2 次满血事件临界点，导致 4 场表胜场中位放大到 2.30×；扩至 12 场回落至 1.72×／全有效 1.30× |
| **九死（B）**（**12 场加密**） | 33 层（鸿蒙） | `all_off` / `daofa_off` / `all_on` | 8/12(8/3/1) → 6/12(6/3/3) → 7/12(7/3/2) | **15.5 → 15.5 → 9.0** | **15.0 → 15.5 → 11.5** | **1.72× / 1.72×**（全有效 **1.30× / 1.35×**） | 12 场里仅 s2/famine、s2/death 跨过第 2 次满血事件跳变（15→5t）；未卡临界点的胜场（s2/plague 20→14t、s1/death 25→19t、s1/plague 8→9t）为正常 1.0～1.43× |
| **炼狱（C）**（主层） | **32 层（伏羲）** | `all_off` / `daofa_off` / `all_on` | 4/4 → 4/4 → 4/4 | **7.5 → 6.5 → 5.5** | 7.5 → 6.5 → 5.5 | **1.36× / 1.18×** | 全胜且无满血事件悬崖，境支贡献约 1.15×（7.5→6.5t），道法本体贡献约 **1.18×**（6.5→5.5t），接近预算预期 |
| **炼狱（C）**（对照） | 33 层（鸿蒙） | `all_off` / `daofa_off` / `all_on` | 4/4 → 4/4 → 4/4 | **8.0 → 7.5 → 5.5** | 8.0 → 7.5 → 5.5 | **1.45× / 1.36×** | 全胜，33 层同样受鸿蒙回血放大（s2 4→2t、s3 9→6t），s4 plague 19→19t 持平 |
| **证道（D）**（主层） | **32 层（伏羲）** | `all_off` / `daofa_off` / `all_on` | 4/4 → 4/4 → 4/4 | **3.5 → 4.0 → 3.5** | 3.5 → 4.0 → 3.5 | **1.00× / 1.14×** | 4/4 全胜（2～5t），道法仅在 death(5→4t)、plague(3→2t) 各省 1 回合，整体提速 **1.00×～1.14×**，无失控 |
| **证道（D）**（对照） | 33 层（鸿蒙） | `all_off` / `daofa_off` / `all_on` | 4/4 → 4/4 → 4/4 | **2.0 → 2.0 → 2.0** | 2.0 → 2.0 → 2.0 | **1.00× / 1.00×** | 33 层 1～2t 秒杀，无区分度（附作对照） |

### 二、五档主消融逐种子明细（84 场，全部四线含 `plague`，0 剔除）

| 档位 | 层 | 种子 | 线 | `all_off`（3A 基线） | `daofa_off`（开境支、关道法） | `all_on`（完整 3C） |
| --- | ---: | ---: | --- | --- | --- | --- |
| X 寻常 | 33 | 1 | war | 负/16t/残90.6% | 负/12t/残50.5% | 负/12t/残65.8% |
| X 寻常 | 33 | 2 | famine | 胜/21t | 胜/18t | 胜/14t |
| X 寻常 | 33 | 3 | death | 超时/25t/残7.7% | 胜/18t | 超时/25t/残25.2% |
| X 寻常 | 33 | 4 | **plague** | 超时/25t/残62.2% | 超时/25t/残41.4% | 超时/25t/残47.3% |
| A 艰险 | 33 | 1 | war | 负/13t/残82.7% | 负/8t/残69.6% | 负/8t/残67.5% |
| A 艰险 | 33 | 2 | famine | 胜/20t | 胜/22t | 胜/19t |
| A 艰险 | 33 | 3 | death | 负/14t/残48.7% | 负/14t/残102.6% | 负/14t/残42.3% |
| A 艰险 | 33 | 4 | **plague** | 负/6t/残111.8% | 负/6t/残119.7% | 负/6t/残118.8% |
| B 九死 | 33 | 1 | war | 胜/13t | 胜/8t | 胜/5t |
| B 九死 | 33 | 2 | famine | 胜/15t | 胜/15t | 胜/5t |
| B 九死 | 33 | 3 | death | 负/5t/残41.9% | 负/5t/残45.3% | 负/5t/残37.7% |
| B 九死 | 33 | 4 | **plague** | 负/7t/残100.0% | 负/8t/残87.5% | 负/6t/残72.6% |
| C 炼狱 | 32 | 1 | war | 胜/8t | 胜/9t | 胜/8t |
| C 炼狱 | 32 | 2 | famine | 胜/7t | 胜/6t | 胜/5t |
| C 炼狱 | 32 | 3 | death | 胜/4t | 胜/4t | 胜/5t |
| C 炼狱 | 32 | 4 | **plague** | 胜/8t | 胜/7t | 胜/6t |
| C 炼狱 | 33 | 1 | war | 胜/8t | 胜/6t | 胜/5t |
| C 炼狱 | 33 | 2 | famine | 胜/4t | 胜/4t | 胜/2t |
| C 炼狱 | 33 | 3 | death | 胜/8t | 胜/9t | 胜/6t |
| C 炼狱 | 33 | 4 | **plague** | 胜/24t | 胜/19t | 胜/19t |
| D 证道 | 32 | 1 | war | 胜/4t | 胜/5t | 胜/5t |
| D 证道 | 32 | 2 | famine | 胜/3t | 胜/3t | 胜/3t |
| D 证道 | 32 | 3 | death | 胜/5t | 胜/5t | 胜/4t |
| D 证道 | 32 | 4 | **plague** | 胜/3t | 胜/3t | 胜/2t |
| D 证道 | 33 | 1 | war | 胜/2t | 胜/2t | 胜/2t |
| D 证道 | 33 | 2 | famine | 胜/2t | 胜/2t | 胜/2t |
| D 证道 | 33 | 3 | death | 胜/1t | 胜/1t | 胜/1t |
| D 证道 | 33 | 4 | **plague** | 胜/2t | 胜/2t | 胜/2t |

### 三、B 档 33 层加密消融明细（3 种子 × 4 线 = 12 场/模式，共 36 场，0 剔除）

| 种子 | 线 | `all_off`（3A 基线） | `daofa_off`（开境支、关道法） | `all_on`（完整 3C） |
| --- | --- | --- | --- | --- |
| s1 | war | 胜/13t | 胜/8t | 胜/5t |
| s1 | famine | 胜/16t | 超时/25t/残44.8% | 超时/25t/残8.1% |
| s1 | death | 胜/25t | 胜/25t | 胜/19t |
| s1 | plague | 胜/8t | 胜/8t | 胜/9t |
| s2 | war | 负/12t/残136.0% | 负/13t/残77.6% | 负/20t/残24.7% |
| s2 | famine | 胜/15t | 胜/15t | 胜/5t |
| s2 | death | 胜/15t | 胜/16t | 胜/5t |
| s2 | plague | 胜/20t | 胜/17t | 胜/14t |
| s3 | war | 超时/25t/残127.5% | 超时/25t/残130.8% | 超时/25t/残110.2% |
| s3 | famine | 胜/22t | 超时/25t/残8.9% | 胜/23t |
| s3 | death | 负/5t/残41.9% | 负/5t/残45.3% | 负/5t/残37.7% |
| s3 | plague | 负/3t/残79.1% | 负/3t/残79.1% | 负/5t/残120.6% |

### 四、B 档 33 层种子 2（`famine`）单道法逐项消融与 15→5 根因实证

队内配置：118 咕咕嘎嘎（输出 r=6，`benming:6`/`pojia`/`fenshen`，境支 `yingyuan`/`fenggu`/`jisha`/`huaren`/`jieyin`/`wentian`）、99 小明（均衡 r=6，`huichun`/`jinshen`/`hufa`，境支 `dichen`/`jingu`/`huilan`/`dingxing`/`yingfeng`/`wentian`）、102 碧霄（坦 r=2，`hufa`）、130 重力贝斯（辅 r=2，`huichun`）。对手：33 层终焉·鸿蒙老祖（初始 HP 322,000）。

| 对照模式 | `DAOFA` / `LINKS` | 实际启用的道法／境支变化 | 胜负 / 回合 | 相对 `daofa_off`（15t）变化 |
| --- | --- | --- | --- | --- |
| `all_off` | `false / false` | 全关（3A 基线） | 胜 / **15t** | 基线 |
| `daofa_off` | `false / true` | 关全部道法、开全部境支 | 胜 / **15t** | 0t（1.00×） |
| **`only_daofa:benming`** | `true / true` | **仅开「本命兵」**（+10% 叠锋骨×1.5＋问天+30% = **+19%**） | 胜 / **5t** | **−10t（3.00×，完全复现！）** |
| `only_daofa:pojia` | `true / true` | 仅开「破甲」 | 胜 / **15t** | 0t（1.00×） |
| `only_daofa:fenshen` | `true / true` | 仅开「分神」 | 胜 / **13t** | −2t（1.15×） |
| `only_daofa:huichun` | `true / true` | 仅开「回春」 | 胜 / **15t** | 0t（1.00×） |
| `only_daofa:jinshen` | `true / true` | 仅开「金身」 | 胜 / **15t** | 0t（1.00×） |
| `only_daofa:hufa` | `true / true` | 仅开「护法」 | 胜 / **15t** | 0t（1.00×） |
| `skip_daofa:benming` | `true / true` | 仅关「本命兵」、其余全开 | 胜 / **13t** | 立即回升至 13t |
| `skip_daofa:pojia` / `fenshen` / `hufa` | `true / true` | 分别仅关破甲／分神／护法 | 均 胜 / **5t** | 无影响 |
| `daofa_only` | `true / false` | 开全部道法、**关全部境支**（本命兵仅 **+10%**） | 胜 / **14t** | 仅 −1t（1.07×） |
| `skip_branch:fenggu` | `true / true` | 关「锋骨」（本命兵+问天 = **+13%**） | 胜 / **11t** | −4t（1.36×） |
| `skip_branch:wentian` | `true / true` | 关「问天」（本命兵+锋骨 = **+15%**） | 胜 / **8t** | −7t（1.88×） |
| `all_on` | `true / true` | 全开（本命兵+锋骨+问天 = **+19%**） | 胜 / **5t** | −10t（3.00×） |

**`--hp-audit` 伤害／回血账本实证（`daofa_off` 15t vs `only_daofa:benming` 5t）**：
- **`daofa_off`（15 回合）**：我方累计总伤 `1,283,271`（均 `85,551`/回合），Boss 累计回血 **`−961,271`**（其中敌群事件 `boss_heal:event` 触发 **2 次**共回 **−657,940**，`skill:6056 霸者*茁壮` 触发 **7 次**共回 **−276,921** 并把 `mhp_peak` 抬至 `399,280`，余 `3803`/`3805` 回 `−26,410`），净扣血仅 `21,467`/回合 → 15 回合。
- **`only_daofa:benming`（5 回合）**：我方累计总伤 `590,708`（均 `118,142`/回合），Boss 累计回血骤降至 **`−268,708`**（敌群事件 `boss_heal:event` 仅触发 **1 次**回 **−228,974**，`6056` 仅触发 **1 次**回 **−38,640**，直接省掉 **692,563 HP** Boss 回血），净扣血 `64,400`/回合 → 5 回合。
- **结论（只报数、不调数）**：15→5 回合**并非代码 bug**，也不是单次伤害翻了 3 倍。主因是**道法「本命兵」(+10%) 叠加境支「锋骨」(×1.5) 与「问天」(+30%) 合计 +19% 技能伤**，恰好跨过了 **33 层鸿蒙老祖第 2 次满血事件和 `6056` 叠血回血的临界点**（从 +10% 14t → +13% 11t → +15% 8t → +19% 5t 呈典型阈值台阶）。这说明当前 33 层鸿蒙老祖血量／回血临界点卡得非常紧，±15～19% 输出波动就会让回合数大起大落；本单只报数、不调数，供后续平衡调数参考。

## 验证与云端整轮

- **本机静态与工具检查（R1 改后重跑）**：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：102 个脚本，1107 个函数都有（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py --base github/main`：1382 个 `.gd`，0 个问题（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：105 个天启篇脚本通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/回退开关覆盖.py`：退出码 0（0 新增缺口）
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：25/25 全部通过（230 秒）
- **本机专项（单进程前台，`--headless --audio-driver Dummy`，临时 HOME）**：
  - `res://tests/xiyou_tianqi_t681_3c.tscn`：**74/74**（原 60＋R1 新增 14 项全过）
  - `res://tests/xiyou_tianqi_brand_realm.tscn`：**86/86**
  - `res://tests/xiyou_zhenqi_daofa.tscn`：**70/70**（西游档原版道法零改动）
  - `res://tests/xiyou_tianqi_brand.tscn`：**248/248**
  - `res://tests/xiyou_tianqi_nine_off.tscn`：**19/19**（更新 `daofa_off` 断言对齐 P2-3）
- **云端整轮（`--mode full`）**：
  - 初版提交 `88aa81f885`：916/916、16/16 片全过（[run 48242825530](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48242825530)）
  - R1 返修提交 `2c871d8899`（分支 `ci-full/luiluu/t681`，基准 `github/main`）：**919/919** 个场景、**16/16** 片全部通过（最长一片 20.2 分钟；偶发重跑通过 `xiyou_tianqi_gongfa_shop.tscn`）。[云端整轮 run 48285455331](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48285455331)（后续提交仅补填本链接，代码零改动）

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | 天启篇道法本体与回退隔离（`XTianqiBrandRealm.DAOFA_ENABLED`） | 原版无天启篇重做道法体系，闭关页直接挂载西游 9 种原版大额道法（+333% WPNM、−30% 护法等） | 天启篇新增 9 种重做道法本体与独立回退开关 `XTianqiBrandRealm.DAOFA_ENABLED`（默认 `true`），且所有原版道法入口在天启篇下直接以 `XTianqi.active` 隔离（全 32 种开关组合零泄漏），4 个次数／回合参数全读 `brand.json`；西游档零改动 | 满足 3C 天启篇独立道法养成与可回退验收，确保改表生效与回退消融口径干净 | 将 `XTianqiBrandRealm.DAOFA_ENABLED` 改为 `false` 关闭天启篇道法本体（西游档不受影响） | 小A | 保留 |

## 本分支提交

- `88aa81f88` T681（T013 3C）：天启篇道法本体＋剩余 10 条境支联动全接线（含 2K 劫印补接）与专项 60/60
- `75dfaefb5` / `bbaf7a479` 初版交付单与消融 JSON
- `36a83486c` T681 R1：修 P2-1 四键真读表、P2-3 全 32 开关组合隔离、P3-2/3/6/7 与 P2-2 五档四线重做消融
- `0129ae528` Merge branch 'main' into luiluu/t681
- `2c871d889` T681 R1：同步 xiyou_tianqi_nine_off 旧断言对齐 P2-3（天启篇不泄漏原版连击／分神）（云端整轮 919/919 通过，run `48285455331`）
- 后续提交：交付单补填云端整轮 run `48285455331` 链接
