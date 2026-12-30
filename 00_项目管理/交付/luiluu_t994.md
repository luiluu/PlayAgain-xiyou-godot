# 交付：luiluu/t994

- 车道／工作者：小A（Antigravity，gemini-4-neon effort=high）
- 状态：可合并（含返修1 全部 7 项＋P3 4 项）

## 变更记录草稿

## 2026-12-30 【小A·T994·未经审查】清零怪物改招表全部 pending、返修1 补齐 4332／pending_fields／生成器／8084／六耳猕猴与 16 错全拦（dev.待定）

- **全表 `pending` 清零为 0（含返修1 补录 `8084`）**：清零 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_overrides.json` 全部 59 处 `pending`（`by_enemy` 5 条、`default` 50 条、`review_queue` 11 项归零、`summon_samples.war_reinforcement.action` 归 `keep`、`special_cases` 3 处定性为 `accounted`/`excluded`/`resolved`），并按返修1 P2-3 补录 `default.8084 圣之制裁`（E935 圣劫使，T825 唯一无条件常驻招：单体 1 段 `direct/minor`、`strip_seq_fixed_hp=true` 清 99999 固定扣血、`Hp -20%: actors` 改全队只扣一次 `10%`，与 8079/8080 一致）；全表所有副作用原样保留。（注 P3-4：`pending=0` 指表内已有行无待定；全库仍有 61 个未进表招式，正式铺数前需过一遍名单。）
- **P1-1 恶·如来 4332 定稿**：`default.4332 无量梵音*恶` 改为随机不重复选 2 人（`target.mode="override"`, `random_can_repeat=false`），余波整招只打一次（`mixed_tail_scope=2`, `mixed_tail_once_per_cast=true`），被选中者吃 2 段、未选中者吃 1 段余波，同一人不重复选中；同类 5 招余波（`263`/`874`/`3967`/`4034`/`4186`）同步加 `mixed_tail_once_per_cast=true`，并在 `schema_doc` 与 `4332` 说明写明。
- **P1-2 `needs_base_line` 改为 `pending_fields`**：全表清除 `needs_base_line` 与 `needs_base_line_ref`，改用 `pending_fields: [字段名…]` 只列缺数（值为 `null`）的字段，空的不写；表头 `schema_doc` 与读法同文：`pending_fields 里列的字段沿用原招，其余字段照常生效，并计数`。改后统计：**169 行**（去重，`by_enemy.72.342` 同时缺两项），各字段条数：`power_pct=27`（D248 守层者集火）、`heal.pct=29`（§4.4 回复）、`side_effects.lifesteal_cap.pct=114`（D299/D337 吸血）。（注 P3-2：D437 的 11 条为旧决定带来，其中 7 条 `3798` 集火因 `power_pct=null` 计入 `power_pct`，另 4 条守层者多段大招 `6101`/`771`/`2353`/`2654` 已有 `power_pct=250` 照常生效，保留原有 `tuning_status="待复量定"` 提示倍率与段数后续一并复量，不进 `pending_fields`。）
- **P2-1 条件追加段口径＋生成器同步**：`754`/`756`/`758`/`760`/`2121` 明确 `per_segment_basis="max_total_count"`（每段＝倍率÷总段数，条件不满足少打几段，永不超单次封顶）；同步更新 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_enemy_line.gd` 的 `build_traj`，读取 `conditional_extra_segments.max_total_count` 与 `mixed_tail_scope==2`（含 `mixed_tail_once_per_cast`／`random_can_repeat=false`），反解攻击力按总段数与含余波份额核算，西游档零改动。
- **P2-2 六耳猕猴 E359 喷火不再耗 TP＋80 次实测**：在 `by_enemy.359.1902` 设 `cost_override: {"tp": 0}`（按敌人单列不改公共行 `default.1902`，不波及 E360/E361，西游档不动），保留 `action_overrides.359` 评分 `1→3`；10 种子 × 8 回合 = 80 次实测，模仿占比从原版 `72.50%`（58/80，仅改评分受击 `43.75%` 35/80）压降至 **`11.25%`（9/80，远低于 30% 上限）**，喷火升至 `63.75%`（51/80）。
- **P2-4／P3-1／P3-3 细节收口**：`schema_doc` 与 `10015` 写明 `seq_enemies_as` 同一招内动画对象（如 `Animation 1053: enemies`）跟结算一起改向我方；`8079`/`8080`/`8081`/`8084` 的 `decision_ref` 改为 `00_设计/启封调怪/说明.md:114` 并写明「沿用原序列扣血通道，只减次数」；`action_overrides` 移除无评分改动的空条目 `927`（心魔 E927 仅登记在交付单），`215`/`756` 去掉 `needs_base_line` 改 `extra_actions_note` 写明等「是否补到两动」拍板。
- **P2-5 校验强化＋16 种错全拦**：`03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 补齐顶层／招式行／子对象白名单键检查、条件名白名单、8 自伤招双向白名单、6 余波招＋4332 独占守卫、5 条件段守卫、雷劫 4 招守卫、关键招必存在守卫、`pending_fields` 精确匹配、`Skills.json` 原范围交叉校验、`Enemies.json` 行动技能／原评分／怪物认档交叉校验；`03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py` 重跑核查报告第 6 节全部 16 种故障，**16/16 全拦**。
- **验证**：`天启篇数据校验.py` 全过（`pending=0，pending_fields 行=169：heal.pct=29，power_pct=27，side_effects.lifesteal_cap.pct=114`）；`测试天启篇数据校验.py` 345/345 全过（含 16 种故障全拦）；单 Godot 串行实跑 `xiyou_t610_boss_mechanics` 129/129、`xiyou_t607_enemy_line` 195/195；`语法检查.py` 1809 个脚本 0 问题；`发行空壳.py check` 165 脚本 1823 函数全过。没跑云端：本单仅改数据表、校验工具、影子模式生成器 `tianqi_enemy_line.gd` 及 2 个测试脚本，全部 2 场直接关联 Godot 场景已在本机单 Godot 实跑全绿，整套回归留给合批。
- 玩家可见：无（战斗读取由 T993 并行接线，影子开关默认关，西游档零改动）。

## 交接板

- 下一步：T993 按 `skill_overrides.json#schema_doc`（v1.2-t994-r1，含 `pending_fields` 读法、`cost_override`、`mixed_tail_once_per_cast`、`per_segment_basis`、动画同步改向我方、雷劫沿用原序列扣血通道）完成战斗读取接线；正式基准线定稿后逐批回填 `pending_fields` 169 行、拍板 E215/E756/E927 是否补至两动，并在铺数前过一遍剩余 61 个未进表招式名单。
- 用户试玩说明：无（数据与影子生成器定稿阶段，现行战斗行为不变）。
- 需要用户决定：无（返修1 7 项口径均已由协调拍板）。

## 进度账

- 敌人数值统一线 E3/E4 招式覆盖表待定清零＋返修1：55 条招式 pending＋4 处非招式 pending → **0 条 pending**，补录 `8084` 与 `by_enemy.359.1902`，核查报告 P1×2＋P2×5＋P3×4 全部收口。

## 可优化（流程／工具／效率）

- 在 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t607_enemy_line.gd` `_floor_by()` 的骑士线预设 5 条用例中临时关闭 `XTianqiSegAlien.ENABLED` 并在循环后还原，根除了此前因 `orb_seed` 随机触发按段异化导致 `t879.floor.line_death_` 偶发红的问题。

## 动了的共用函数和开关

| 函数／开关 | 仓内位置 | 改动说明 | `git grep` 调用点统计 | 结论 |
|---|---|---|---|---|
| `XTianqiEnemyLine.build_traj` | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_enemy_line.gd:1534` | 新增读取 `segments.conditional_extra_segments.max_total_count`（按总段数计入 `segments` 反解攻击力）及 `target.mixed_tail_scope==2`（含 `mixed_tail_once_per_cast` 与 `random_can_repeat=false`，将全体余波份额并入 `sel` 并令 `conc=1`）；函数签名不变，仅影子模式 `ENABLED` 开关开时被调用，西游档不进入 | 游戏代码 1 处（同文件 `_solve_group:1138`）；测试 13 处（`xiyou_t607_enemy_line.gd` 11 处、`xiyou_t610_boss_mechanics.gd` 2 处） | 全部 2 场关联测试实跑全绿（195/195、129/129），`发行空壳.py check` 通过 |
| `XTianqiEnemyLine.shadow_mech_compare` | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_enemy_line.gd:2116` | 只读结果字典补充透出 `conditional_extra_segments`、`hp`、`pending_fields`、`cost_override`、`mixed_tail_scope`、`mixed_tail_once_per_cast`、`random_can_repeat`、`seq_enemies_as`（仅原行存在该键时透出），不改已有键与函数签名 | 游戏代码 0 处；测试 27 处（均在 `xiyou_t610_boss_mechanics.gd`） | `xiyou_t610_boss_mechanics` 129/129 全过，`发行空壳.py check` 通过 |

## 关联测试旧断言清理清单（公共规矩 v1.14）

- `03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`：更新 `BossMechanicsT610Tests` 原 `8202 pending` 断言；更新 `SkillOverridesT994PendingZeroTests` 同步 `needs_base_line` → `pending_fields`（校验精确行/字段数）、补 `8084`/`4332`/`359.1902` 守卫，并新增 `test_review_report_16_faults_all_blocked` 覆盖核查报告全部 16 种故障（345/345 通过）。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t610_boss_mechanics.gd`：更新原 pending 断言，新增 `8084`、`4332` 不重复+余波一次、`359.1902` 不耗 TP、`pending_fields` 替换 `needs_base_line`、`754` `per_segment_basis` 断言（129/129 通过）。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t607_enemy_line.gd`：新增 `T825/8084`（固定 2 动 × 10%）、`T695/4332`（`sel=0.75, conc=1`）、`T447/263`（`sel=0.625, conc=1` 及反解 `x` 对比）、`T840/2121` 与 `T112/754`（`segments=3`）共 6 条生成器断言，并在 `_floor_by` 隔离按段异化 `orb_seed` 抖动（195/195 通过）。

---

## 附表一：原 55 条招式 pending 清零＋4 条补录对照表（原招 → 新写法）

| # | 原待判类 | 覆盖键 | 招式名 | 原招（目标／原式／附带） | 新写法（副作用全保留） |
|---:|---|---|---|---|---|
| 1 | `conditional_sequence` | `default.754` | 癫舞召火术 | 单体，式 `500 + a.mat * 5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；基础1段+条件2段(总3段,每段=倍率÷3,target_has_state ST20) |
| 2 | `conditional_sequence` | `default.756` | 神火火舞 | 随机2，式 `500 + a.mat * 5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；随机2(scope=4,g=60%)；基础1段+条件2段(总3段,每段=倍率÷3,target_has_state ST20) |
| 3 | `conditional_sequence` | `default.758` | 癫舞召火术 | 随机2，式 `500 + a.mat * 5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；随机2(scope=4,g=60%)；基础1段+条件2段(总3段,每段=倍率÷3,target_has_state ST20) |
| 4 | `conditional_sequence` | `default.760` | 癫舞召火术 | 随机3，式 `500 + a.mat * 5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；随机3(scope=5,g=60%)；基础1段+条件2段(总3段,每段=倍率÷3,target_has_state ST20) |
| 5 | `conditional_sequence` | `default.2121` | 飞龙剑诀 | 单体，式 `575 + a.atk * 8 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；基础2段+条件1段(总3段,每段=倍率÷3,target_agi_lt_user)；ignore_change_to=true |
| 6 | `conditional_sequence` | `default.8080` | 以炁化实 | 随机2，式 `5000 + a.atk * 4`，附带：序列重复 `Hp -10%: actors` | `direct/minor` 150% atk；随机2(scope=4,g=60%)；1段；`hp=10%×once_per_cast`(scope=2，沿用原序列扣血通道，说明.md:114) |
| 7 | `conditional_sequence` | `default.8081` | 神之制裁 | 单体，式 `9999`，附带：序列 `Hp -9999: target` | `direct/major` 250% mat；单体(scope=1,g=100%)；1段；`strip_seq_fixed_hp=true`（说明.md:114） |
| 8 | `focus_sequence` | `by_enemy.527.3562`（【守层者】黑熊精） | 雄霸天下 | 单体，式 `2500+a.atk * 25 - (0 * 2)`，序列打 actors | `direct/major` 250% atk；全体(scope=2,mode=override,g=60%)；1段（D438） |
| 9 | `focus_sequence` | `by_enemy.531.3802`（【守层者】多宝） | 时空断裂 | 单体，式 `4000+a.atk * 26 - (0 * 1.8)`，序列打 actors | `direct/minor` 150% atk；全体(scope=2,mode=override,g=60%)；1段（D438） |
| 10 | `missing_telegraph` | `default.5746` | 极致·灭魂雷 | 全体，式 `(750000+a.mat*6000+a.mmp*800)*...`，附带：ST248(100%) | `direct/major` 250% mat；全体(scope=2,g=60%)；3段 |
| 11 | `mixed_role` | `default.367` | 兽人散打·冲拳 | 随机3，式 `355+a.atk * 6 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段 |
| 12 | `mixed_role` | `default.368` | 兽人散打·乱冲 | 单体，式 `750`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；6段 |
| 13 | `mixed_role` | `default.571` | 勇气连环击 | 单体，式 `500+a.atk * 4.5 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；3段 |
| 14 | `mixed_role` | `default.850` | 重力投杀 | 单体，式 `2000 + a.atk * 15 - (0 * 3)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；1段 |
| 15 | `mixed_role` | `default.915` | 吞魂术 | 全体，式 `5000`，附带：吸血 | `direct/minor` 150% mat；全体(scope=2,g=60%)；1段；`pending_fields=["side_effects.lifesteal_cap.pct"]` |
| 16 | `mixed_role` | `default.1308` | 吞噬灵魂 | 随机1，式 `8000`，附带：吸血 | `direct/minor` 150% mat；随机1(scope=3,g=100%)；1段；`pending_fields=["side_effects.lifesteal_cap.pct"]` |
| 17 | `mixed_role` | `default.1896` | 吞噬灵魂 | 随机1，式 `10000`，附带：吸血 | `direct/minor` 150% mat；随机1(scope=3,g=100%)；1段；`pending_fields=["side_effects.lifesteal_cap.pct"]` |
| 18 | `mixed_role` | `default.3558` | 荒芜剑诀 | 单体，式 `3000+a.atk * 15 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；6段 |
| 19 | `mixed_role` | `default.3559` | 斩天拔剑术 | 单体，式 `4444+a.atk * 44 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% atk；单体(scope=1,g=100%)；6段 |
| 20 | `mixed_role` | `default.3560` | 三眼神光 | 单体，式 `1375 + a.mat * 20 - (0 * 2)`，附带：无/见序列 | `direct/minor` 150% mat；单体(scope=1,g=100%)；3段 |
| 21 | `mixed_role` | `default.10514` | 月牙天冲【boss】 | 随机2，式 `(1000+a.atk*1.25+a.mat*1.25)*10-...`，附带：无/见序列 | `direct/minor` 150% atk_mat；随机2(scope=4,g=60%)；1段 |
| 22 | `role_condition` | `default.762` | 癫舞吸魂术 | 单体，式 `700 + a.mat * 6 - (0 * 2)`，附带：吸血 | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段；`pending_fields=["side_effects.lifesteal_cap.pct"]` |
| 23 | `role_condition` | `default.763` | 癫舞吸魂术 | 单体，式 `750 + a.mat * 9 - (0 * 2)`，附带：吸血 | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段；`pending_fields=["side_effects.lifesteal_cap.pct"]` |
| 24 | `role_condition` | `default.765` | 吸魂术 | 全体，式 `750 + a.mat * 9 - (0 * 2)`，附带：吸血 | `direct/minor` 150% mat；全体(scope=2,g=60%)；1段；`pending_fields=["side_effects.lifesteal_cap.pct"]` |
| 25 | `role_condition` | `default.4006` | 吸魂术 | 全体，式 `v[364] +750 + a.mat * 9 - (0 * 2)`，附带：吸血 | `direct/minor` 150% mat；全体(scope=2,g=60%)；1段；`pending_fields=["side_effects.lifesteal_cap.pct"]` |
| 26 | `role_condition` | `default.4011` | 吸魂术 | 全体，式 `v[364] +750 + a.mat * 9 - (0 * 2)`，附带：吸血 | `direct/minor` 150% mat；全体(scope=2,g=60%)；1段；`pending_fields=["side_effects.lifesteal_cap.pct"]` |
| 27 | `role_condition` | `default.4150` | 吞噬灵魂 | 随机1，式 `v[364] +5000`，附带：吸血 | `direct/minor` 150% mat；随机1(scope=3,g=100%)；1段；`pending_fields=["side_effects.lifesteal_cap.pct"]` |
| 28 | `role_condition` | `default.4175` | 束缚术 | 单体，式 `v[364] +3000`，附带：ST103(100%) | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段 |
| 29 | `sample_caster` | `default.75` | 斩杀 | 单体，式 `b.hp <= b.mhp*0.2 ? 1800+a.atk*14...` | `direct/minor` 150% atk；单体(scope=1,g=100%)；1段；血≤20%→300% |
| 30 | `sample_caster` | `default.8202` | 崩解 | 随机4，式 `b.mhp * 0.5 + a.def * 50 - (0)` | `direct/minor` 150% atk；随机4(scope=6,g=60%)；1段；`design_change=true` |
| 31 | `sample_caster` | `default.8206` | 怨魇 | 随机2，式 `a.mhp - a.mp - (0)` | `direct/major` 250% mat；随机2(scope=4,g=60%)；1段；`design_change=true` |
| 32 | `sample_role_mismatch` | `by_enemy.52.365`（【前所未见】"剑圣"穆萨罗） | 杀意剑 | 单体，式 `1255 + a.atk * 8.4 - (0 * 2)` | `direct/minor` 150% atk；单体(scope=1,g=100%)；1段 |
| 33 | `sample_target_mismatch` | `by_enemy.70.480`（【前所未见】"酋长"卡恩·血蹄） | 战争践踏 | 单体，式 `1500`，附带：ST29(100%) | `direct/major` 250% atk；单体(scope=1,g=100%)；1段 |
| 34 | `scripted_battle` | `default.4439` | 用力点啊~！ | 全体，式 `5000`，附带：回资源c13/c12/c11 | `keep`（scripted_non_damage，D506） |
| 35 | `scripted_battle` | `default.4440` | 没吃饭吗~？ | 全体，式 `5000`，附带：回资源c13/c12/c11 | `keep`（scripted_non_damage，D506） |
| 36 | `scripted_battle` | `default.10613` | 肉山乱拍 | 随机3，式 `199999+a.atk*10-(0*0.5)`，附带：ST126(30%)、CE9042 | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段 |
| 37 | `scripted_battle` | `default.10614` | 肉山踩地板 | 全体，式 `199999+a.atk*10-(0*0.5)` | `direct/major` 250% atk；全体(scope=2,g=60%)；1段 |
| 38 | `sequence_targets` | `default.263` | 无量梵音 | 单体，式 `350+a.mat * 3.5 - (0 * 2)`，尾段误写 enemies | `direct/minor` 150% mat；单体+全体余波只打一次(scope=1,mixed_tail_scope=2,once=true,2段)；`seq_enemies_as=actors`；`design_change=true` |
| 39 | `sequence_targets` | `default.874` | 深海音波 | 单体，式 `1550+a.mat * 11.5 - (0 * 2)`，尾段 actors | `direct/minor` 150% mat；单体+全体余波只打一次(scope=1,mixed_tail_scope=2,once=true,2段) |
| 40 | `sequence_targets` | `default.2428` | 快剑斩 | 随机3，式 `1000+a.atk * 9 - (0 * 2)`，序列误写 enemies | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段；`seq_enemies_as=target`；`design_change=true` |
| 41 | `sequence_targets` | `default.2429` | 慢剑斩 | 单体，式 `4000+a.atk * 15 - (0 * 2)`，序列误写 enemies | `direct/minor` 150% atk；单体(scope=1,g=100%)；1段；`seq_enemies_as=target`；`design_change=true` |
| 42 | `sequence_targets` | `default.2432` | 凛冬剑斩 | 随机3，式 `1000+a.atk * 8 - (0 * 2)`，附带：ST241(100%)，误写 enemies | `direct/minor` 150% atk；随机3(scope=5,g=60%)；1段；`seq_enemies_as=target`；`design_change=true` |
| 43 | `sequence_targets` | `default.2489` | 群星碎 | 全体，式 `20000`，附带：ST21(100%) | `direct/minor` 150% mat；全体(scope=2,g=60%)；2段 |
| 44 | `sequence_targets` | `default.3562` | 雄霸天下 | 单体，式 `2500+a.atk * 25 - (0 * 2)`，序列打 actors | `direct/major` 250% atk；全体(scope=2,mode=override,g=60%)；1段（D438） |
| 45 | `sequence_targets` | `default.3802` | 时空断裂 | 单体，式 `4000+a.atk * 26 - (0 * 1.8)`，序列打 actors | `direct/minor` 150% atk；全体(scope=2,mode=override,g=60%)；1段（D438） |
| 46 | `sequence_targets` | `default.3967` | 无量梵音 | 单体，式 `v[364] + 1350+a.mat * 5.5 - (0 * 2)`，尾段误写 enemies | `direct/minor` 150% mat；单体+全体余波只打一次(scope=1,mixed_tail_scope=2,once=true,2段)；`seq_enemies_as=actors`；`design_change=true` |
| 47 | `sequence_targets` | `default.4034` | 怨魂之声 | 单体，式 `v[364] +1550+a.mat * 11.5 - (0 * 2)`，尾段 actors | `direct/minor` 150% mat；单体+全体余波只打一次(scope=1,mixed_tail_scope=2,once=true,2段) |
| 48 | `sequence_targets` | `default.4179` | 美杜莎之瞳 | 全体，式 `v[364] +2000`，附带：ST126 石化 | `direct/minor` 150% mat；全体(scope=2,g=60%)；5段 |
| 49 | `sequence_targets` | `default.4186` | 天堂之拳 | 单体，式 `v[364] +a.mat * 5.5+ a.atk * 5.5...`，尾段 actors | `direct/minor` 150% atk_mat；单体+全体余波只打一次(scope=1,mixed_tail_scope=2,once=true,2段) |
| 50 | `sequence_targets` | `default.4332` | 无量梵音*恶 | 随机2，式 `v[364] + 2350+a.mat * 35 - (0 * 2)`，尾段误写 enemies | `direct/minor` 150% mat；随机2不重复(`mode=override,random_can_repeat=false`)+余波整招只打一次(`mixed_tail_scope=2,once=true`)；被选中2段/未选中1段；`seq_enemies_as=actors`；`design_change=true` |
| 51 | `sequence_targets` | `default.6142` | 冰霜黑洞 | 单体，式 `(9999+a.mat*99-(0*2))*(3+v[376]/2)` | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段（启封 `general_books` 已清自残并缩为 1 段） |
| 52 | `sequence_targets` | `default.8079` | 雷霆万钧 | 全体，式 `8000`，序列重复 `Hp -10%: actors` | `direct/minor` 150% mat；全体(scope=2,g=60%)；2段；`hp=10%×once_per_cast`(scope=2，沿用原序列扣血通道，说明.md:114) |
| 53 | `sequence_targets` | `default.10505` | 红尘一步·回旋天地 | 单体，原式读装备且序列误写 enemies | `direct/major` 250% atk；单体(scope=1,g=100%)；1段；`seq_enemies_as=target`；`design_change=true` |
| 54 | `sequence_targets` | `default.10541` | 镜花水月 | 全体，式 `v[364] +90000`，附带：ST9(100%)、ST126 | `direct/major` 250% mat；全体(scope=2,g=60%)；3段 |
| 55 | `target_hp_formula` | `by_enemy.960.8202`（【超级Boos】神·金之巨人） | 崩解 | 随机4，式 `b.mhp * 0.5 + a.def * 50 - (0)` | `direct/minor` 150% atk；随机4(scope=6,g=60%)；1段；`design_change=true` |
| 56 | 补录（软招 E2026） | `default.10556` | 天破壤碎 | 单体，式 `(1500000+a.atk*160)*...`，附带：ST2763(2%) | `direct/major` 250% atk；单体(scope=1,g=100%)；1段（启封 `skill_rework` 已缩为 1 段不自残） |
| 57 | 补录（软招 E2026） | `default.10015` | 零时迷子 | 单体，式 `(45000+a.atk*60)*...`，附带：ST2513(5%)，序列与 Animation 1053 均误写 enemies | `direct/major` 250% atk；单体(scope=1,g=100%)；10段；`seq_enemies_as=target`（动画对象同步改向我方）；`design_change=true` |
| 58 | 补录（软招 E2026） | `default.10016` | 炎·乱 | 单体，式 `(10000+a.atk*35)*...` | `direct/minor` 150% atk；单体(scope=1,g=100%)；4段（启封 `skill_rework` 已缩为 4 段不自残） |
| 59 | 补录（返修1 P2-3） | `default.8084` | 圣之制裁 | 单体，式 `99999`，序列 `Hp -99999: target`＋`Hp -20%: actors`（E935 圣劫使 T825 唯一无条件常驻招） | `direct/minor` 150% mat；单体(scope=1,g=100%)；1段；`strip_seq_fixed_hp=true`；`hp=10%×once_per_cast`(scope=2，沿用原序列扣血通道，说明.md:114) |

### 附表一（续）：其余 4 处非招式 `pending` 清零对照

| 位置 | 原状态 | 新状态 | 依据与处理结果 |
|---|---|---|---|
| `summon_samples.war_reinforcement.action.kind` | `pending` | `keep`（`horseman_excluded`，`§3.2`） | 36 层战争线骑士援军无号普攻归第 10 档 `XTianqiHorsemen`/`horsemen.json`，第一轮不进敌人统一线，同 `gojo_trials` 标 `keep` |
| `special_cases.event_hp_and_failure.status` | `pending` | `accounted` | T879 `timeline_of` 已覆盖变身/按回合回满/血线回满账本，T821（D436）已接管到点秒杀警告与彩蛋排除 |
| `special_cases.knight_scripted.status` | `pending` | `excluded` | 35/36 层骑士本体、影子与无号招按 §3.2 归第 10 档独立表管理，第一轮不进统一线 |
| `special_cases.reachability.status` | `pending` | `resolved` | T879 已将全部可达战斗层数落成 `enemy_line.json#floor_by`（D505/D506/D509）并接入 `战斗入口.py --check` |

---

## 附表二：原版 `action effect: enemies` 与 `2121` 同种子（`seed=994`）启封现行实测前后对照

> 实测条件：单 Godot（`--headless --audio-driver Dummy`）、启封艰险档、`seed=994`、60 级 4 人队、按各敌群真实地图 `map_id` 进战并强制施放目标招式一次。`seq_enemies_as` 同一招内动画对象跟结算一起改向我方（尤其是 `10015` 的 `Animation 1053: enemies`）。另测 `T823/E933` `S8080 以炁化实`（`seed=994`）：`actor_hits=2`，序列 `Hp -10%: actors` 对 4 人共触发 2 轮（8 次扣血，样本 `-185/-195×2`），印证须收口为每人只扣一次 10%。

| 招式 | 实测敌人／敌群／地图 | 启封现行实测（`seed=994`） | 判定 | 新写法（仅启封生效，西游档不动） |
|---|---|---|---|---|
| S263 无量梵音 | E517 佛门大修（T447／M140） | 我方受击 1 次(-103血)／敌方受击 1 次(-62血) | 实锤自残→修为打我方 | `direct/minor` 150% mat；单体+全体余波只打一次(2段)；`seq_enemies_as=actors`；`design_change=true` |
| S3967 无量梵音 | E502 【首领】如来分身（T442／M129） | 我方受击 1 次(-1851血)／敌方受击 1 次(-1847血) | 实锤自残→修为打我方 | `direct/minor` 150% mat；单体+全体余波只打一次(2段)；`seq_enemies_as=actors`；`design_change=true` |
| S4332 无量梵音*恶 | E814 【首领】恶·如来（T695／M208） | 我方受击 2 次(-3912血)／敌方受击 2 次(-0血)（神圣吸收/抵抗吃掉扣0） | 实锤自残→修为打我方 | `direct/minor` 150% mat；随机2不重复+全体余波只打一次(2段)；`seq_enemies_as=actors`；`design_change=true` |
| S2428 快剑斩 | E419 【首领】"剑狼"亚特（T373／M109） | 我方受击 0 次(-0血)／敌方受击 3 次(-4605血) | 实锤自残→修为打我方 | `direct/minor` 150% atk；随机3(1段)；`seq_enemies_as=target`；`design_change=true` |
| S2429 慢剑斩 | E420 【首领】"剑狼"留斯（T374／M109） | 我方受击 0 次(-0血)／敌方受击 1 次(-2805血) | 实锤自残→修为打我方 | `direct/minor` 150% atk；单体(1段)；`seq_enemies_as=target`；`design_change=true` |
| S2432 凛冬剑斩 | E422 【首领】"狼王"艾德（T376／M109） | 我方受击 0 次(-0血)／敌方受击 3 次(-2595血，自挂状态 [241, 241, 241]) | 实锤自残→修为打我方 | `direct/minor` 150% atk；随机3(1段)；`seq_enemies_as=target`；`design_change=true` |
| S10505 红尘一步·回旋天地 | E2020 【剑道争锋】虎面剑客（T2022／M119） | 我方受击 0 次(-0血)／敌方受击 1 次(-0血)；报 equipment_query_requires_actor | 实锤自残→修为打我方 | `direct/major` 250% atk；单体(1段)；`seq_enemies_as=target`；`design_change=true` |
| S10015 零时迷子 | E2026 【心魔】菠萝包（T2028／M4） | 我方受击 0 次(-0血)／敌方受击 11 次(-5288血，自挂状态 [2513]) | 实锤自残→修为打我方 | `direct/major` 250% atk；单体(10段)；`seq_enemies_as=target`（动画 1053 同步改向我方）；`design_change=true` |
| S6142 冰霜黑洞 | E980 【外界罪孽·灾厄】呕心肉之影（T846／M185） | 我方受击 1 次(-1851血)／敌方受击 0 次(-0血) | 实测已被改写不自残 | `direct/minor` 150% mat；单体(1段) |
| S10556 天破壤碎 | E2026 【心魔】菠萝包（T2028／M4） | 我方受击 1 次(-1851血)／敌方受击 0 次(-0血) | 实测已被改写不自残 | `direct/major` 250% atk；单体(1段) |
| S10016 炎·乱 | E2026 【心魔】菠萝包（T2028／M4） | 我方受击 4 次(-1851血)／敌方受击 0 次(-0血) | 实测已被改写不自残 | `direct/minor` 150% atk；单体(4段) |
| S2121 飞龙剑诀 | E974 【外界鬼仙·屠尸者】酒吞童子之影（T840／M185） | 我方受击 1 次(-1851血)／敌方受击 0 次(-0血)；实际执行 S2121 | 实测已不自残（仍留双保险） | `direct/minor` 150% atk；基础2段+条件1段(总3段,每段=倍率÷3)；`ignore_change_to=true` |

---

## 附表三：软招名单 15 只逐只处置与六耳猕猴 80 次实测（P2-2／P3-1）

> 原则：优先调选招倾向（降空转辅助招评分并留 1 档权重保原作特色），不硬加出手；常规小怪最多一动，精英、首领、深渊最多两动；`extra_actions` 均留 `null`。无评分改动的 E927 心魔按 P3-1 移出 `action_overrides`（不在表内留空条目）。

| 怪（敌人号） | 档位（行动上限） | 处置结果 |
|---|---|---|
| E307 【稀有】食人魔法师 | 稀有（≤1动） | `action_overrides.307`：S1715 嗜血 5→3（权重 3→1，保留约 25% 辅助特色）；不加再动 |
| E544 【稀有】吉吉祭祀 | 稀有（≤1动） | `action_overrides.544`：S1715 嗜血 5→3；不加再动 |
| E549 【稀有】龟儿 | 稀有（≤1动） | `action_overrides.549`：S1715 嗜血 5→3；不加再动 |
| E311 【稀有】食人魔高阶法师 | 稀有（≤1动） | `action_overrides.311`：S1715 嗜血 5→3（腾回合放 S1714／S1721）；不加再动 |
| E756 【首领】"技术部"领导 | 首领（≤2动） | `action_overrides.756`：S1715 嗜血 5→3；`extra_actions: null`，`extra_actions_note` 记待正式基准线后拍板是否补至 2 动 |
| E359 六耳猕猴 | 杂兵（≤1动） | `by_enemy.359.1902` 设 `cost_override: {tp: 0}`（不改 `default.1902`）＋`action_overrides.359` S1902 喷火 1→3；80 次实测模仿占比 **11.25%**（9/80，压到三成以下） |
| E215 【首领】苍白魔子 | 首领（≤2动） | `action_overrides.215`：S977 抽干 9→7（权重 3→1，保留约 25% 抽蓝特色）；`extra_actions: null`，`extra_actions_note` 记待正式基准线后拍板是否补至 2 动 |
| E118 【稀有】癫舞狂信者 | 稀有（≤1动） | 清零 `default.758` 与 `default.762` 后自动每回合出手；不调倾向、不加再动 |
| E52 【前所未见】"剑圣"穆萨罗 | 前所未见（≤2动） | 清零 `by_enemy.52.365` 后自动每回合出手；不调倾向、不硬加再动 |
| E419 【首领】"剑狼"亚特 | 首领（≤2动） | 清零并修 `default.2428`（`seq_enemies_as=target`）后每回合打我方；不硬加再动 |
| E420 【首领】"剑狼"留斯 | 首领（≤2动） | 清零并修 `default.2429`（`seq_enemies_as=target`）后每回合打我方；不硬加再动 |
| E421 【首领】"双剑"高德士 | 首领（≤2动） | 清零并修 `default.2428`／`default.2429` 后每回合打我方；不硬加再动 |
| E2026 【心魔】菠萝包 | 首领（≤2动） | 补录 `10556`/`10015`/`10016`（10015 修 `seq_enemies_as=target`）进覆盖表后做满；不加再动 |
| E11 【十分罕见】哥布林巫师 | 罕见（≤1动） | `action_overrides.11`：S135 次级治疗术 5→3（权重 3→1，保留约 14% 队友治疗特色）；不加再动 |
| E927 心魔 | 首领（≤2动） | 无空转辅助招且高层已做到 94%；不进 `action_overrides`（不留空条目），低层是否补至 2 动待正式基准线后拍板 |

### 六耳猕猴（E359／T321）80 次选招实测结果（10 种子 × 8 回合，启封艰险档）

| 对照组 | 喷火(1902) | 模仿(856) | 屏障术(1040) | 模仿占比 | 结论 |
|---|---:|---:|---:|---:|---|
| 原版基线（`tp=20, r=1, 不受击`） | 2/80 (2.50%) | 58/80 | 20/80 | 72.50% | 开局无 TP 持续模仿空转 |
| 仅改评分（`tp=20, r=3, 不受击`） | 2/80 (2.50%) | 58/80 | 20/80 | 72.50% | TP 门槛挡住评分无效 |
| 仅改评分（`tp=20, r=3, 每回合受击 1/8 血`） | 25/80 (31.25%) | 35/80 | 20/80 | 43.75% | 仍超三成 |
| **启封改后（`tp=0, r=3, 不受击`）** | **51/80 (63.75%)** | **9/80** | **20/80** | **11.25%** | **过线（≤30%）** |
| **启封改后（`tp=0, r=3, 每回合受击 1/8 血`）** | **51/80 (63.75%)** | **9/80** | **20/80** | **11.25%** | **过线（≤30%）** |

逐种子结果（`patched_tp0_r3`，种子 `9940000000000001`～`0010`，每种子 8 回合，屏障术均 2 次）：

| 种子 | 喷火(1902) | 模仿(856) | 屏障术(1040) | 模仿占比 |
|---|---:|---:|---:|---:|
| `9940000000000001` | 6 | 0 | 2 | 0.0% |
| `9940000000000002` | 5 | 1 | 2 | 12.5% |
| `9940000000000003` | 6 | 0 | 2 | 0.0% |
| `9940000000000004` | 5 | 1 | 2 | 12.5% |
| `9940000000000005` | 6 | 0 | 2 | 0.0% |
| `9940000000000006` | 3 | 3 | 2 | 37.5% |
| `9940000000000007` | 6 | 0 | 2 | 0.0% |
| `9940000000000008` | 4 | 2 | 2 | 25.0% |
| `9940000000000009` | 4 | 2 | 2 | 25.0% |
| `9940000000000010` | 6 | 0 | 2 | 0.0% |
| **合计（80 次）** | **51** | **9** | **20** | **11.25%** |

---

## 附表四：`pending_fields` 各字段条数与 D437／未进表招式边界说明（P1-2／P3-2／P3-4）

- **统一读法**（与 T993 同文）：`pending_fields 里列的字段沿用原招，其余字段照常生效，并计数`。
- **各字段条数**（共 **169 行**带 `pending_fields`，其中 `by_enemy.72.342` 同时缺 `power_pct` 与 `side_effects.lifesteal_cap.pct`，合计 170 项字段）：
  - `power_pct`：**27 条**（D248 守层者集火行，`power_pct=null`）
  - `heal.pct`：**29 条**（§4.4 回复行，`heal.pct=null`）
  - `side_effects.lifesteal_cap.pct`：**114 条**（D299/D337 吸血行，`lifesteal_cap.pct=null`）
- **D437 11 条说明（P3-2）**：旧决定 D437 标记 `tuning_status="待复量定"` 的 11 条中，7 条 `3798` 集火因 `power_pct=null` 已计入 `pending_fields=["power_pct"]`；另 4 条守层者多段大招（`by_battle_grade.guardian.{6101,771,2353,2654}`）已有实数 `power_pct=250` 照常生效，连段数也可能在基准线后复量，仍以原有 `tuning_status` 标记、不进 `pending_fields`。
- **全库覆盖范围说明（P3-4）**：`pending=0` 指 `skill_overrides.json` 表内已有行无待定；本次补录 `8084` 后，全库仍有 61 个未进表招式，正式铺数前须过一遍名单。

---

## 附表五：核查报告 16 种故障注入重跑结果（16/16 全拦，P2-5）

对应 `03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py::SkillOverridesT994PendingZeroTests.test_review_report_16_faults_all_blocked`：

| # | 注入故障 | 结果 | 拦截规则 |
|---:|---|---|---|
| 1 | 塞回待定（`kind='pending'`） | 拦下 | `pending_zero` |
| 2 | 条件总段数写错（`max_total_count=5`） | 拦下 | `default.754.segments.conditional_extra_segments` |
| 3 | 雷劫改成每次都扣（`once_per_cast=False`） | 拦下 | `default.8079.hp`／`hp_once` |
| 4 | 2428 去掉改打我方（删 `seq_enemies_as`） | 拦下 | `default.2428.seq_enemies_as_guard` |
| 5 | 4332 段数改成 9 | 拦下 | `default.4332.tail_guard`／`no_repeat_tail_once` |
| 6 | 删掉 754 条件段 | 拦下 | `default.754.conditional_guard` |
| 7 | 条件名乱写（`condition='bogus_cond'`） | 拦下 | `default.754.segments.conditional_extra_segments`（条件白名单） |
| 8 | 给普通招乱标改打我方（`default.1` 标 `seq_enemies_as`） | 拦下 | `default.1.target.seq_enemies_as_allowlist` |
| 9 | 给已定招乱标缺字段（`default.1` 标 `pending_fields`） | 拦下 | `default.1.pending_fields` |
| 10 | 评分写不存在的招（`action_overrides.307` 写 `9999`） | 拦下 | `action_overrides.307.ratings.9999.db_action` |
| 11 | 原评分写错（`orig_rating=8`） | 拦下 | `action_overrides.307.ratings.1715.db_orig_rating` |
| 12 | 把稀有怪改成首领两动（`307` 改 `tier='boss', max_actions=2`） | 拦下 | `action_overrides.307.db_tier` |
| 13 | 字段名拼错（`power_ptc=100`） | 拦下 | `default.1.keys`（全层级字段白名单） |
| 14 | 删掉余波（删 `874` `mixed_tail_scope`） | 拦下 | `default.874.tail_guard` |
| 15 | 目标范围改错（`default.1` `mode='original'` 改 `scope=2`） | 拦下 | `default.1.target.db_scope`（交叉 `Skills.json`） |
| 16 | 整行删掉 2428 | 拦下 | `default.2428.required` |

## 本分支提交

- `57a4ab1dd` T994 检查点 1：skill_overrides.json 表头 schema_doc 与最小例子、全表 59 处 pending 清零、雷劫 8079/8080/8081、菠萝包三招、action_overrides 与数据校验
- `ae3f6287e` T994 检查点 2：按 seed=994 实测回填 8 招自残与 3 招非自残段数、更新 xiyou_t610_boss_mechanics 断言全绿
- `068b6fb27` T994 交付单：附 55+3 原招新写法对照、同种子实测与软招 15 只处置表
- （返修1 提交号见 git log）
