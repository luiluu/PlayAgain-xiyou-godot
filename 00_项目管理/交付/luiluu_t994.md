# 交付：luiluu/t994

- 车道／工作者：小A（Antigravity，gemini-4-neon effort=high）
- 状态：可合并

## 变更记录草稿

## 2026-12-30 【小A·T994·未经审查】清零怪物改招表全部 pending、定稿表头规范、雷劫 8079/8080 与软招 15 只选招倾向（dev.待定）

- **全表 `pending` 清零为 0**：清零 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_overrides.json` 全部 59 处 `pending`（`by_enemy` 5 条、`default` 50 条、`review_queue` 11 项归零、`summon_samples.war_reinforcement.action` 归 `keep`、`special_cases` 3 处定性为 `accounted`/`excluded`/`resolved`），每条写明依据与 `resolution_note`，所有副作用（状态、驱散、召唤、台词、动画）原样保留。
- **表头字段规范与最小例子（对齐 T993）**：在 `skill_overrides.json` 顶层新增 `schema_doc`（查找顺序、全部新增可选字段语义与 4 组最小完整例子），已于检查点 `57a4ab1dd` 先行推送供 T993 对接；本单未碰战斗代码，西游档零改动。
- **雷劫 8079／8080／8081（D505 拍板）**：`8079 雷霆万钧`（全体 2 段 `direct/minor`）与 `8080 以炁化实`（随机 2 目标 1 段 `direct/minor`）加 `hp: {basis:"target_max_hp", rate_pct:10, scope:2, once_per_cast:true}`（整招对每人只扣一次 10%）；`8081 神之制裁` 归 `direct/major` 单体 1 段并在 `side_effects` 标 `strip_seq_fixed_hp: true` 清零序列固定扣血 9999。
- **原版 `yepSeq` 误打己方同种子实测与修正**：单 Godot（`seed=994`）实测 12 招，实锤 8 招（`263`/`3967`/`4332`/`2428`/`2429`/`2432`/`10505`/`10015`）在启封现行下确实打到怪物自己，均在 `target` 标 `seq_enemies_as`（`target` 或 `actors`）＋ `design_change: true`＋真实 `live_tianqi_ref`（仅启封生效，修完仍受单次封顶）；同步纠正实测已被 `general_books`/`skill_rework` 清掉自残的 3 招（`6142` 1 段、`10556` 1 段、`10016` 4 段）为真实段数；`2121 飞龙剑诀` 留 `ignore_change_to: true` 双保险。
- **条件段、混杂目标段与 D438 守层者**：`754`/`756`/`758`/`760`（灼伤IV 爆燃 +2 段）与 `2121`（敏高 +1 段）写 `conditional_extra_segments` 且明定 `cap_basis: "max_total_count"`；`874`/`4034`/`4186` 与 `263`/`3967`/`4332` 写 `mixed_tail_scope: 2`；24 层 `527/3562` 与 27 层 `531/3802` 照 D438（`3801` 先例）改全体 `direct`（封顶按全体档）。
- **软招名单 15 只与 `action_overrides`**：补录 E2026 心魔菠萝包三招（`10556`/`10015`/`10016`）进 `default`；新增顶层 `action_overrides`（8 只降空转辅助招评分且留 1 档权重保原作特色、1 只心魔 E927 等重量登记；常规小怪 `max_actions<=1`，精英/首领/深渊 `<=2`，`extra_actions` 均留 `null` 等正式基准线重量）。
- **等重量占位标记与数据校验同步**：为全表所有含占位/待复量数的条目统一标注 `needs_base_line: true` 与 `needs_base_line_ref`（共 176 条：招式 173 条＋选招 3 条）；同步升级 `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`（强制 `pending == 0`、`review_queue == {}`、校验全部新增字段并报告 `needs_base_line` 数量）与 `03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`（新增 `SkillOverridesT994PendingZeroTests`），同步更新 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t610_boss_mechanics.gd` 过时 `pending` 断言。
- **验证**：`天启篇数据校验.py` 全过（`pending=0，needs_base_line=176`）；`测试天启篇数据校验.py` 全套 344/344 及返修专项 9/9 通过；单 Godot 串行实跑 `xiyou_t610_boss_mechanics` 124/124、`xiyou_t607_enemy_line` 189/189；`语法检查.py` 0 问题、`发行空壳.py check` 通过。没跑云端：本单仅改数据表、校验工具及 1 个测试脚本（未改游戏战斗/核心 `.gd`），全部 2 场直接关联 Godot 场景已在本机单 Godot 实跑全绿，整套回归留给合批。
- 玩家可见：无（本单只定数据表口径与校验，战斗读取由 T993 接线且仍处于影子模式）。

## 交接板

- 下一步：T993 按 `skill_overrides.json#schema_doc` 完成启封战斗读取接线；E2／E5 定出正式基准线后，逐批消除 `needs_base_line=true`（173 条招式占位＋3 条首领再动待定）。
- 用户试玩说明：无（数据定稿阶段，游戏现行行为不变）。
- 需要用户决定：无（6 项表格式与口径均已由协调确认）。

## 进度账

- 敌人数值统一线 E3/E4 招式覆盖表待定清零：55 条招式 pending＋4 处非招式 pending → **0 条 pending**（完成度 100%）。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

- 无（未修改 `core/`、`battle/`、`skin/` 下任何游戏代码）。

## 关联测试旧断言清理清单（公共规矩 v1.14）

- `03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`：`BossMechanicsT610Tests.test_real_tables_pass_and_e4_entries_present` 原断言 `by_enemy.960.8202.kind == 'pending'` 已更新为 `direct/minor`＋`design_change=True`，并新增 `SkillOverridesT994PendingZeroTests`。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t610_boss_mechanics.gd`：原第 5 组 `pending_cases` 断言及 `mech_hp.p22_troop830_8202_pending` 断言已更新为验证 T994 全清零、`review_queue == {}`、雷劫 8079/8080/8081、2121 与菠萝包 3 招新写法（不放宽新旧兼容），实跑 124/124 通过。

---

## 附表一：原 55 条招式 pending 清零逐条对照表（原招 → 新写法）

| # | 原待判类 | 覆盖键 | 招式名 | 原招（目标／原式／附带） | 新写法（副作用全保留） |
|---:|---|---|---|---|---|
| 1 | `conditional_sequence` | `default.754` | 癫舞召火术 | 单体，式 `500 + a.mat * 5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；基础1段+条件2段(封顶按3段,target_has_state) |
| 2 | `conditional_sequence` | `default.756` | 神火火舞 | 随机2，式 `500 + a.mat * 5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；随机2(scope=4,g=60%)；基础1段+条件2段(封顶按3段,target_has_state) |
| 3 | `conditional_sequence` | `default.758` | 癫舞召火术 | 随机2，式 `500 + a.mat * 5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；随机2(scope=4,g=60%)；基础1段+条件2段(封顶按3段,target_has_state) |
| 4 | `conditional_sequence` | `default.760` | 癫舞召火术 | 随机3，式 `500 + a.mat * 5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；随机3(scope=5,g=60%)；基础1段+条件2段(封顶按3段,target_has_state) |
| 5 | `conditional_sequence` | `default.2121` | 飞龙剑诀 | 单体，式 `575 + a.atk * 8 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；基础2段+条件1段(封顶按3段,target_agi_lt_user)；ignore_change_to=true |
| 6 | `conditional_sequence` | `default.8080` | 以炁化实 | 随机2，式 `5000 + a.atk * 4`，附带：无/见序列 | `direct/minor` 150% atk；随机2(scope=4,g=60%)；1段；附加hp=10%×once_per_cast(scope=2) |
| 7 | `conditional_sequence` | `default.8081` | 神之制裁 | 单体，式 `9999`，附带：无/见序列 | `direct/major` 250% mat；单体(scope=1,g=100%)；1段；strip_seq_fixed_hp=true |
| 8 | `focus_sequence` | `by_enemy.527.3562`（【守层者】黑熊精） | 雄霸天下 | 单体，式 `2500+a.atk * 25 - (0 * 2)`，附带：无/见序列 | `direct/major` 250% atk；全体(scope=2,g=60%)；1段 |
| 9 | `focus_sequence` | `by_enemy.531.3802`（【守层者】多宝） | 时空断裂 | 单体，式 `4000+a.atk * 26 - (0 * 1.8) `，附带：无/见序列 | `direct/minor` 150% atk；全体(scope=2,g=60%)；1段 |
| 10 | `missing_telegraph` | `default.5746` | 极致·灭魂雷 | 全体，式 `(750000+a.mat*6000+a.mmp*800)*(1+a.hit*0.1)*(1+user....`，附带：ST248(100%) | `direct/major` 250% mat；全体(scope=2,g=60%)；3段 |
| 11 | `mixed_role` | `default.367` | 兽人散打·冲拳 | 随机3，式 `355+a.atk * 6 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段 |
| 12 | `mixed_role` | `default.368` | 兽人散打·乱冲 | 单体，式 `750`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；6段 |
| 13 | `mixed_role` | `default.571` | 勇气连环击 | 单体，式 `500+a.atk * 4.5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；3段 |
| 14 | `mixed_role` | `default.850` | 重力投杀 | 单体，式 `2000 + a.atk * 15 - (0 * 3)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；1段 |
| 15 | `mixed_role` | `default.915` | 吞魂术 | 全体，式 `5000`，附带：无/见序列 | `direct/minor` 150% mat；全体(scope=2,g=60%)；1段；D299吸血占位；needs_base_line=true |
| 16 | `mixed_role` | `default.1308` | 吞噬灵魂 | 随机1，式 `8000`，附带：无/见序列 | `direct/minor` 150% mat；随机1(scope=3,g=100%)；1段；D299吸血占位；needs_base_line=true |
| 17 | `mixed_role` | `default.1896` | 吞噬灵魂 | 随机1，式 `10000`，附带：无/见序列 | `direct/minor` 150% mat；随机1(scope=3,g=100%)；1段；D299吸血占位；needs_base_line=true |
| 18 | `mixed_role` | `default.3558` | 荒芜剑诀 | 单体，式 `3000+a.atk * 15 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；6段 |
| 19 | `mixed_role` | `default.3559` | 斩天拔剑术 | 单体，式 `4444+a.atk * 44 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；6段 |
| 20 | `mixed_role` | `default.3560` | 三眼神光 | 单体，式 `1375 + a.mat * 20 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；3段 |
| 21 | `mixed_role` | `default.10514` | 月牙天冲【boss】 | 随机2，式 `(1000+a.atk*1.25+a.mat*1.25)*10-(0*2)-(0*2)`，附带：无/见序列 | `direct/minor` 150% atk_mat；随机2(scope=4,g=60%)；1段 |
| 22 | `role_condition` | `default.762` | 癫舞吸魂术 | 单体，式 `700 + a.mat * 6 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段；D299吸血占位；needs_base_line=true |
| 23 | `role_condition` | `default.763` | 癫舞吸魂术 | 单体，式 `750 + a.mat * 9 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段；D299吸血占位；needs_base_line=true |
| 24 | `role_condition` | `default.765` | 吸魂术 | 全体，式 `750 + a.mat * 9 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；全体(scope=2,g=60%)；1段；D299吸血占位；needs_base_line=true |
| 25 | `role_condition` | `default.4006` | 吸魂术 | 全体，式 `v[364] +750 + a.mat * 9 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；全体(scope=2,g=60%)；1段；D299吸血占位；needs_base_line=true |
| 26 | `role_condition` | `default.4011` | 吸魂术 | 全体，式 `v[364] +750 + a.mat * 9 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；全体(scope=2,g=60%)；1段；D299吸血占位；needs_base_line=true |
| 27 | `role_condition` | `default.4150` | 吞噬灵魂 | 随机1，式 `v[364] +5000`，附带：无/见序列 | `direct/minor` 150% mat；随机1(scope=3,g=100%)；1段；D299吸血占位；needs_base_line=true |
| 28 | `role_condition` | `default.4175` | 束缚术 | 单体，式 `v[364] +3000`，附带：ST103(100%) | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段 |
| 29 | `sample_caster` | `default.75` | 斩杀 | 单体，式 `b.hp <= b.mhp*0.2 ? 1800+a.atk*14-(0*4) : 900+a.atk ...`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；1段；血≤20%→300% |
| 30 | `sample_caster` | `default.8202` | 崩解 | 随机4，式 `b.mhp * 0.5 + a.def * 50 - (0)`，附带：无/见序列 | `direct/minor` 150% atk；随机4(scope=6,g=60%)；1段；design_change=true |
| 31 | `sample_caster` | `default.8206` | 怨魇 | 随机2，式 `a.mhp - a.mp - (0)`，附带：无/见序列 | `direct/major` 250% mat；随机2(scope=4,g=60%)；1段；design_change=true |
| 32 | `sample_role_mismatch` | `by_enemy.52.365`（【前所未见】"剑圣"穆萨罗） | 杀意剑 | 单体，式 `1255 + a.atk * 8.4 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；1段 |
| 33 | `sample_target_mismatch` | `by_enemy.70.480`（【前所未见】"酋长"卡恩·血蹄） | 战争践踏 | 单体，式 `1500`，附带：ST29(100%) | `direct/major` 250% atk；单体(scope=1,g=100%)；1段 |
| 34 | `scripted_battle` | `default.4439` | 用力点啊~！ | 全体，式 `5000`，附带：回资源c13、回资源c12、回资源c11 | `keep`（scripted_non_damage，D506） |
| 35 | `scripted_battle` | `default.4440` | 没吃饭吗~？ | 全体，式 `5000`，附带：回资源c13、回资源c12、回资源c11 | `keep`（scripted_non_damage，D506） |
| 36 | `scripted_battle` | `default.10613` | 肉山乱拍 | 随机3，式 `199999+a.atk*10-(0*0.5)`，附带：ST126(30%)、CE9042 | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段 |
| 37 | `scripted_battle` | `default.10614` | 肉山踩地板 | 全体，式 `199999+a.atk*10-(0*0.5)`，附带：无/见序列 | `direct/major` 250% atk；全体(scope=2,g=60%)；1段 |
| 38 | `sequence_targets` | `default.263` | 无量梵音 | 单体，式 `350+a.mat * 3.5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；2段；seq_enemies_as=actors；mixed_tail_scope=2；design_change=true |
| 39 | `sequence_targets` | `default.874` | 深海音波 | 单体，式 `1550+a.mat * 11.5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；2段；mixed_tail_scope=2 |
| 40 | `sequence_targets` | `default.2428` | 快剑斩 | 随机3，式 `1000+a.atk * 9 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段；seq_enemies_as=target；design_change=true |
| 41 | `sequence_targets` | `default.2429` | 慢剑斩 | 单体，式 `4000+a.atk * 15 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；1段；seq_enemies_as=target；design_change=true |
| 42 | `sequence_targets` | `default.2432` | 凛冬剑斩 | 随机3，式 `1000+a.atk * 8 - (0 * 2)`，附带：ST241(100%) | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段；seq_enemies_as=target；design_change=true |
| 43 | `sequence_targets` | `default.2489` | 群星碎 | 全体，式 `20000`，附带：ST21(100%) | `direct/minor` 150% mat；全体(scope=2,g=60%)；2段 |
| 44 | `sequence_targets` | `default.3562` | 雄霸天下 | 单体，式 `2500+a.atk * 25 - (0 * 2)`，附带：无/见序列 | `direct/major` 250% atk；全体(scope=2,g=60%)；1段 |
| 45 | `sequence_targets` | `default.3802` | 时空断裂 | 单体，式 `4000+a.atk * 26 - (0 * 1.8) `，附带：无/见序列 | `direct/minor` 150% atk；全体(scope=2,g=60%)；1段 |
| 46 | `sequence_targets` | `default.3967` | 无量梵音 | 单体，式 `v[364] + 1350+a.mat * 5.5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；2段；seq_enemies_as=actors；mixed_tail_scope=2；design_change=true |
| 47 | `sequence_targets` | `default.4034` | 怨魂之声 | 单体，式 `v[364] +1550+a.mat * 11.5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；2段；mixed_tail_scope=2 |
| 48 | `sequence_targets` | `default.4179` | 美杜莎之瞳 | 全体，式 `v[364] +2000`，附带：无/见序列 | `direct/minor` 150% mat；全体(scope=2,g=60%)；5段 |
| 49 | `sequence_targets` | `default.4186` | 天堂之拳 | 单体，式 `v[364] +a.mat * 5.5+ a.atk * 5.5 - (0 * 1.5)- (0 * 1.5)`，附带：无/见序列 | `direct/minor` 150% atk_mat；单体(scope=1,g=100%)；2段；mixed_tail_scope=2 |
| 50 | `sequence_targets` | `default.4332` | 无量梵音*恶 | 随机2，式 `v[364] + 2350+a.mat * 35 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；随机2(scope=4,g=60%)；2段；seq_enemies_as=actors；mixed_tail_scope=2；design_change=true |
| 51 | `sequence_targets` | `default.6142` | 冰霜黑洞 | 单体，式 `(9999+a.mat*99-(0*2))*(3+v[376]/2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段 |
| 52 | `sequence_targets` | `default.8079` | 雷霆万钧 | 全体，式 `8000`，附带：无/见序列 | `direct/minor` 150% mat；全体(scope=2,g=60%)；2段；附加hp=10%×once_per_cast(scope=2) |
| 53 | `sequence_targets` | `default.10505` | 红尘一步·回旋天地 | 单体，式 `var baseEquipId = 3550; let currentEquip = null; var...`，附带：无/见序列 | `direct/major` 250% atk；单体(scope=1,g=100%)；1段；seq_enemies_as=target；design_change=true |
| 54 | `sequence_targets` | `default.10541` | 镜花水月 | 全体，式 `v[364] +90000`，附带：ST9(100%) | `direct/major` 250% mat；全体(scope=2,g=60%)；3段 |
| 55 | `target_hp_formula` | `by_enemy.960.8202`（【超级Boos】神·金之巨人） | 崩解 | 随机4，式 `b.mhp * 0.5 + a.def * 50 - (0)`，附带：无/见序列 | `direct/minor` 150% atk；随机4(scope=6,g=60%)；1段；design_change=true |

### 附表一（续）：软招名单 E2026 心魔菠萝包补录 3 招

| 覆盖键 | 招式名 | 原招（目标／原式／附带） | 新写法（副作用全保留） |
|---|---|---|---|
| `default.10556` | 天破壤碎 | 单体，式 `(1500000+a.atk*160)*(1+user.skillMasteryLevel(item.i...`，附带：ST2763(2%) | `direct/major` 250% atk；单体(scope=1,g=100%)；1段 |
| `default.10015` | 零时迷子 | 单体，式 `(45000+a.atk*60)*(1+user.skillMasteryLevel(item.id))...`，附带：ST2513(5%) | `direct/major` 250% atk；单体(scope=1,g=100%)；10段；seq_enemies_as=target；design_change=true |
| `default.10016` | 炎·乱 | 单体，式 `(10000+a.atk*35)*(1+user.skillMasteryLevel(item.id))...`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；4段 |

### 附表一（续）：其余 4 处非招式 `pending` 清零对照

| 位置 | 原状态 | 新状态 | 依据与处理结果 |
|---|---|---|---|
| `summon_samples.war_reinforcement.action.kind` | `pending` | `keep`（`horseman_excluded`，`§3.2`） | 36 层战争线骑士援军无号普攻归第 10 档 `XTianqiHorsemen`/`horsemen.json`，第一轮不进敌人统一线，同 `gojo_trials` 标 `keep` |
| `special_cases.event_hp_and_failure.status` | `pending` | `accounted` | T879 `timeline_of` 已覆盖变身/按回合回满/血线回满账本，T821（D436）已接管到点秒杀警告与彩蛋排除 |
| `special_cases.knight_scripted.status` | `pending` | `excluded` | 35/36 层骑士本体、影子与无号招按 §3.2 归第 10 档独立表管理，第一轮不进统一线 |
| `special_cases.reachability.status` | `pending` | `resolved` | T879 已将全部可达战斗层数落成 `enemy_line.json#floor_by`（D505/D506/D509）并接入 `战斗入口.py --check` |

---

## 附表二：原版 `action effect: enemies` 与 `2121` 同种子（`seed=994`）启封现行实测前后对照

> 实测条件：单 Godot（`--headless --audio-driver Dummy`）、启封艰险档、`seed=994`、60 级 4 人队、按各敌群真实地图 `map_id` 进战并强制施放目标招式一次。另测 `T823/E933` `S8080 以炁化实`（`seed=994`）：`actor_hits=2`，序列 `Hp -10%: actors` 对 4 人共触发 2 轮（8 次扣血，样本 `-185/-195×2`），印证落地须收口为每人只扣一次 10%。

| 招式 | 实测敌人／敌群／地图 | 启封现行实测（`seed=994`） | 判定 | 新写法（仅启封生效，西游档不动） |
|---|---|---|---|---|
| S263 无量梵音 | E517 佛门大修（T447／M140） | 我方受击 1 次(-103血)／敌方受击 1 次(-62血) | 实锤自残→修为打我方 | `direct/minor` 150% mat；单体(scope=1,g=100%)；2段；seq_enemies_as=actors；mixed_tail_scope=2；design_change=true |
| S3967 无量梵音 | E502 【首领】如来分身（T442／M129） | 我方受击 1 次(-1851血)／敌方受击 1 次(-1847血) | 实锤自残→修为打我方 | `direct/minor` 150% mat；单体(scope=1,g=100%)；2段；seq_enemies_as=actors；mixed_tail_scope=2；design_change=true |
| S4332 无量梵音*恶 | E814 【首领】恶·如来（T695／M208） | 我方受击 2 次(-3912血)／敌方受击 2 次(-0血)（神圣吸收/抵抗吃掉扣0） | 实锤自残→修为打我方 | `direct/minor` 150% mat；随机2(scope=4,g=60%)；2段；seq_enemies_as=actors；mixed_tail_scope=2；design_change=true |
| S2428 快剑斩 | E419 【首领】"剑狼"亚特（T373／M109） | 我方受击 0 次(-0血)／敌方受击 3 次(-4605血) | 实锤自残→修为打我方 | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段；seq_enemies_as=target；design_change=true |
| S2429 慢剑斩 | E420 【首领】"剑狼"留斯（T374／M109） | 我方受击 0 次(-0血)／敌方受击 1 次(-2805血) | 实锤自残→修为打我方 | `direct/minor` 150% atk；单体(scope=1,g=100%)；1段；seq_enemies_as=target；design_change=true |
| S2432 凛冬剑斩 | E422 【首领】"狼王"艾德（T376／M109） | 我方受击 0 次(-0血)／敌方受击 3 次(-2595血，自挂状态 [241, 241, 241]) | 实锤自残→修为打我方 | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段；seq_enemies_as=target；design_change=true |
| S10505 红尘一步·回旋天地 | E2020 【剑道争锋】虎面剑客（T2022／M119） | 我方受击 0 次(-0血)／敌方受击 1 次(-0血)；报 equipment_query_requires_actor | 实锤自残→修为打我方 | `direct/major` 250% atk；单体(scope=1,g=100%)；1段；seq_enemies_as=target；design_change=true |
| S10015 零时迷子 | E2026 【心魔】菠萝包（T2028／M4） | 我方受击 0 次(-0血)／敌方受击 11 次(-5288血，自挂状态 [2513]) | 实锤自残→修为打我方 | `direct/major` 250% atk；单体(scope=1,g=100%)；10段；seq_enemies_as=target；design_change=true |
| S6142 冰霜黑洞 | E980 【外界罪孽·灾厄】呕心肉之影（T846／M185） | 我方受击 1 次(-1851血)／敌方受击 0 次(-0血) | 实测已被改写不自残 | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段 |
| S10556 天破壤碎 | E2026 【心魔】菠萝包（T2028／M4） | 我方受击 1 次(-1851血)／敌方受击 0 次(-0血) | 实测已被改写不自残 | `direct/major` 250% atk；单体(scope=1,g=100%)；1段 |
| S10016 炎·乱 | E2026 【心魔】菠萝包（T2028／M4） | 我方受击 4 次(-1851血)／敌方受击 0 次(-0血) | 实测已被改写不自残 | `direct/minor` 150% atk；单体(scope=1,g=100%)；4段 |
| S2121 飞龙剑诀 | E974 【外界鬼仙·屠尸者】酒吞童子之影（T840／M185） | 我方受击 1 次(-1851血)／敌方受击 0 次(-0血)；实际执行 S2121 | 实测已不自残（仍留双保险） | `direct/minor` 150% atk；单体(scope=1,g=100%)；基础2段+条件1段(封顶按3段,target_agi_lt_user)；ignore_change_to=true |

---

## 附表三：软招名单 15 只逐只处置表（`action_overrides` 与再动上限）

> 原则：优先调选招倾向（降空转辅助招评分并留 1 档权重保原作特色），不硬加出手；常规小怪最多一动，精英、首领、深渊最多两动；`extra_actions` 均留 `null` 等正式基准线重量。

| 怪（敌人号） | 档位（行动上限） | 处置结果 |
|---|---|---|
| E307 【稀有】食人魔法师 | 稀有（≤1动） | `action_overrides.307`：S1715 嗜血 5→3（权重 3→1，保留约 25% 辅助特色，腾回合放 S1714 多重火球术）；不加再动 |
| E544 【稀有】吉吉祭祀 | 稀有（≤1动） | `action_overrides.544`：S1715 嗜血 5→3；不加再动 |
| E549 【稀有】龟儿 | 稀有（≤1动） | `action_overrides.549`：S1715 嗜血 5→3；不加再动 |
| E311 【稀有】食人魔高阶法师 | 稀有（≤1动） | `action_overrides.311`：S1715 嗜血 5→3（腾回合放 S1714／S1721）；不加再动 |
| E756 【首领】"技术部"领导 | 首领（≤2动） | `action_overrides.756`：S1715 嗜血 5→3；`extra_actions: null`，标 `needs_base_line=true` 等正式基准线重量后再决定是否补至 2 动 |
| E359 六耳猕猴 | 杂兵（≤1动） | `action_overrides.359`：S1902 喷火 1→3（权重 3 vs 模仿 S856 权重 1，保留约 25% 模仿特色并降空转）；不加再动 |
| E215 【首领】苍白魔子 | 首领（≤2动） | `action_overrides.215`：S977 抽干 9→7（权重 3→1，保留约 25% 抽蓝特色，腾回合放 S985 恶魔印记）；`extra_actions: null`，标 `needs_base_line=true` |
| E118 【稀有】癫舞狂信者 | 稀有（≤1动） | 清零 `default.758`（癫舞召火术）与 `default.762`（癫舞吸魂术）后自动每回合出手；不调倾向、不加再动 |
| E52 【前所未见】"剑圣"穆萨罗 | 前所未见（≤2动） | 清零 `by_enemy.52.365`（杀意剑）后自动每回合出手；不调倾向、不硬加再动 |
| E419 【首领】"剑狼"亚特 | 首领（≤2动） | 清零并修 `default.2428`（快剑斩 `seq_enemies_as=target`）后平时每回合打我方；不硬加再动 |
| E420 【首领】"剑狼"留斯 | 首领（≤2动） | 清零并修 `default.2429`（慢剑斩 `seq_enemies_as=target`）后平时每回合打我方；不硬加再动 |
| E421 【首领】"双剑"高德士 | 首领（≤2动） | 清零并修 `default.2428`／`default.2429` 后每回合打我方；不硬加再动 |
| E2026 【心魔】菠萝包 | 首领（≤2动） | 补录三招 `10556`（1段）／`10015`（10段+修 `seq_enemies_as=target`）／`10016`（4段）进覆盖表后做满；不加再动 |
| E11 【十分罕见】哥布林巫师 | 罕见（≤1动） | `action_overrides.11`：S135 次级治疗术 5→3（权重 3→1，保留约 14% 队友治疗特色，腾回合攻/放 S113）；不加再动 |
| E927 心魔 | 首领（≤2动） | 无空转辅助招且高层已做到 94%；`action_overrides.927` 记 `ratings: {}`、`extra_actions: null`、`needs_base_line=true`，等正式基准线重量 |

---

## 附表四：`needs_base_line=true` 占位统计（共 176 条）

- 招式覆盖行：**173 条**（守层者 D248 集火 `power_pct=null` 27 条、§4.4 回复 `heal.pct=null` 29 条、D299/D337 吸血 `lifesteal_cap.pct=null` 114 条、D437 多段大招 `tuning_status=待复量定` 11 条，去重重叠后合计 173 条），每条均带 `needs_base_line_ref` 写清所等数值。
- 选招倾向行：**3 条**（`action_overrides` 中首领 E215 苍白魔子、E756 技术部领导、E927 心魔，等正式基准线重量后再决定是否补至 2 动）。

## 本分支提交

- `57a4ab1dd` T994 检查点 1：skill_overrides.json 表头 schema_doc 与最小例子、全表 59 处 pending 清零、雷劫 8079/8080/8081、菠萝包三招、action_overrides 与数据校验
- `ae3f6287e` T994 检查点 2：按 seed=994 实测回填 8 招自残与 3 招非自残段数、更新 xiyou_t610_boss_mechanics 断言全绿
- （本交付单提交号见 git log）
