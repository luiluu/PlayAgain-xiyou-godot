# 交付：luiluu/t649

- 车道／工作者：T649 芙空咩咩子 K3 芙空异化路（35 级觉醒）／小A（Neon＋high，P8）
- 状态：可合并

## 验收

1. **异化路 6 主动 7 被动按卡落地**（设定 v2.3 3.3；逻辑放新文件 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_fukong_alien.gd`，类 `XTianqiFukongAlien`；`tianqi_fukong.gd` 只加转发行）：
   - 主动（6）：翼刃连刺（11518，替代普攻，物理，攻击×0.65，3 段／脉动中 5 段，首次命中挂 2 层侵蚀已含命中自带 1 层）／血色逆喷射（11519，冷却 2 回合，扣当前生命 10% 至少留 1 点，单体空间攻击×3.3，出招前目标带侵蚀则追加「翼刃回旋斩」11570 物理攻击×1.65 且不连锁不重复挂侵蚀）／脉动爆发·横扫（11520，冷却 2 回合，敌方全体物理攻击×0.65 打 3 段，先首段挂 1 层侵蚀再引爆每目标最多 2 层，合计引爆 ≥2 层且本回合未再动则再动 1 次）／共生吸气（11521，条件全场侵蚀合计 ≥3 层，冷却 5 回合，吸走全场侵蚀最多算 10 层，每层最大生命 3% 护盾、暴伤 +5% 随脉动结束，进入脉动 3 回合并立刻再动 1 次）／残影乱舞·绝（11522，冷却 5 回合，敌方随机 8 段物理攻击×0.55，每段独立随机存活敌人且单独判定暴击，造成伤害 15% 回复生命，击败敌人冷却 −2 回合每次施放 1 次）／奥义·彗星终焉（11523，条件脉动中，冷却 5 回合，敌方全体空间攻击×3.3，全场侵蚀每 2 层追加 1 次全体物理爆炸 11573 攻击×0.9 最多 5 次，放完清除全场侵蚀并结束脉动）。
   - 被动（7）：脉动（11524，速度 +30%，进入时其余主动技剩余冷却各 −1 回合，共生吸气自身不减，持续 3 回合进入那回合算第 1 回合、再动不扣回合，脉动中多段招每段无视 15% 防御）／侵蚀蔓延（11525，侵蚀上限 5 层持续 3 回合刷新，目标行动前每层受芙空攻击 30% 物理伤害，每层受芙空伤害 +3%、芙空对其暴击率 +6%，芙空每招首段命中目标侵蚀 +1，带侵蚀的敌人行动后侵蚀 +1、0 层不涨）／以战养血（11526，每次行动后失去最大生命 3% 至少留 1 点；场上有带侵蚀敌人时造成伤害 15% 回复生命）／超高速引擎（11527，打出 3 段以上招预约下回合最先出手；脉动中每回合首次且本回合未再动过立刻再动 1 次）／异常转化（11528，每回合首次被敌方附加控制、减速或其他负面状态／能力减益时免掉，暴伤 +10% 封顶 +30%，施加者侵蚀 +1）／暴击溢出转化（11529，暴击率超 100% 每 1% 转暴伤 +2%，封顶 +30%）／异化不死鸟（11530，每场 1 次，致命伤留 1 点生命，所有技能冷却清零，清除全场侵蚀不造成伤害并每层回复最大生命 3% 最多 30%，在扣血后当段 `after_apply` 与 `flush` 结算不被满血上限吞掉）。
2. **敌方侵蚀 0～5 成环，4.3 逐回合层数实跑对上**：专项 `tests/xiyou_tianqi_fukong_k3.tscn` `_test_cycle_4_3_exact` 完整实跑 6 回合循环：回合 1 连刺 0→2、敌动后 3；回合 2 逆喷射 3→4（带回旋斩不重复挂）、敌动后 5；回合 3 横扫 5→3（引爆 2 层触发再动）→再动连刺 3→5、敌动后 5；回合 4 共生吸气 5→0（进脉动第 1 回合、再动）→再动残影乱舞·绝 0→1（不二次再动）、敌动后 2；回合 5 脉动第 2 回合连刺 5 段 2→4（引擎再动）→再动逆喷射 4→5、敌动后 5；回合 6 脉动第 3 回合奥义 5 层追加 2 次爆炸，放完侵蚀清 0、脉动结束。
3. **引爆按每层原伤害 30%**：`SK_EROSION_DETONATE`（11572）与 `SK_EROSION_TICK`（11571）共用 `EROSION_COEF = 0.30`、必中（`hitType = 0`）、物理伤害；先结算引爆伤害再移除层数，专项已验证公式与实跑伤害同口径。
4. **只管天启篇，西游档零改动**：所有入口经 `XTianqiFukong._on()`（`ENABLED` 且 `XTianqi.active`）与 `XTianqiFukongAlien.ENABLED` 守卫；西游档下异化路状态与隐藏技能均不出表，181 芙空仍由 `XTianqiPlaceholders` 对西游档隐藏，路线恒 `"base"`。
5. **状态号 11530～11539，逻辑放新文件，`tianqi_fukong.gd` 只加转发行**：状态实际占用 11530～11534（`侵蚀·一`～`侵蚀·五`）与 11535（`脉动`），全进 `XTianqiFukong._state_cache`；战斗对象仅以弱引用 `_logic_ref` + `_cur_logic()` 保存，临时字典按 `instance_id` 建键，无强引用泄漏。
6. **内部技能号 11570～11579**：实际占用 11570（翼刃回旋斩）、11571（侵蚀·掉血）、11572（侵蚀·引爆）、11573（彗星终焉·爆炸），全部标 `<Hide in Battle>`。
7. **Kyo 12-01 不做 35 级自动觉醒**：沿用已有存档字段 `flags.tianqi.fukong.route` 与 `XTianqiFukong.set_fukong_route(a, "alien")` 接口，升到 35 级默认仍保持 `"base"`。
8. **【T650 合并核 P2-1】敌方行动前统一入口顺序（焦土与尖刺领域）**：按设定 v2.3 第 5.3 节挂点 7「同一入口里先加层再掉血」与**协调 12-02 定的掉血内部先后顺序**（稿上只写了先加层再掉血，未定掉血内部先后，经协调确认选方案 A）：在 `battle_logic.gd`（`if not skipped:` 之后）删掉总装合并 T650 时加的「焦土烧死就不结算尖刺领域」拆分判断，全部收口进统一入口 `XTianqiFukong.before_action(self, u)`，按「① 咩咩子尖刺领域 +1 裂伤 → ② 咩咩子裂伤流血 → ③ 芙空红光路龙气焦土 → ④ 芙空异化路侵蚀掉血」依次执行。专项 `tests/xiyou_tianqi_fukong_k3.tscn` `_test_before_action_order_and_co_team` 已覆盖：芙空咩咩子同队、1 血敌人带焦土与尖刺领域时由咩咩子裂伤先致死、击杀归咩咩子且「噬龙狂热·强化」（回 TP、连斩冷却 −1、追击金刚飞刺砸）照常触发；血量充足时验证 `SK_BLEED` 严格先于 `SK_SCORCH_TICK` 与 `SK_EROSION_TICK`。

## 变更记录草稿

## 2026-12-02 【小A·未经审查】T649 芙空 K3 异化路（35 级觉醒）（dev.待定）

- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_fukong_alien.gd`（`XTianqiFukongAlien`）：实装芙空 35 级觉醒异化路 6 主动 7 被动、敌方侵蚀 0～5 成环、引爆每层 30% 原伤害、脉动 3 回合、异常转化、暴击溢出转化、异化不死鸟；使用状态号 11530～11535 与内部隐藏技能号 11570～11573；弱引用 `_logic_ref` 保存战斗对象；数值按稿区间取中值，集中在 `PROVISIONAL_T643` 标「待T643统一」。
- `modes/xiyou/core/tianqi_fukong.gd` 各分发处加转发行，新增 `repeats`、`retarget_segment`、`cri_bonus`、`blocks_state`、`blocks_debuff` 薄转发，并在 `battle_logic.gd`（4 处）与 `actor.gd`（1 处）完成最小接线；`发行空壳特例.json` 补记 3 个西游调用特例；同时收口 `battle_logic.gd` 敌方行动前统一入口（验收 8，按协调 12-02 确认的方案 A：先尖刺领域 +1 裂伤 → 咩咩子裂伤流血 → 芙空焦土／侵蚀掉血，删掉焦土烧死跳过尖刺领域的拆分）。
- 新增专项 `tests/xiyou_tianqi_fukong_k3.tscn`（82/82），回归 K1（62/62）、K2（63/63）、K4（70/70）全过，云端选测两轮（605 场景＋验收 8 补测 393 场景）全过。
- 玩家可见：无（芙空仍隐藏，35 级觉醒入口未接）。

## 交接板

- 下一步：T649 甲档换家核查（小o 核）；35 级觉醒入口（进阶条件）待设计后另卡；大招演出留 T656；数值与消耗收口 T643。
- 用户试玩说明：无（芙空仍在占位隐藏，觉醒入口未接）。
- 需要用户决定：无。

## 进度账

- 芙空咩咩子机制（K1～K4）：K3 芙空异化路 0% → 100%，6 主动 7 被动、4.3 六回合侵蚀成环、引爆 30%、西游档隔离与云端选测 605 场景全部通过。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic._execute_body`（`repeats` 链与多段目标循环） | 1 处（`git grep -nE 'XTianqiFukong\.(repeats\|retarget_segment)[[:space:]]*\(' -- '*.gd'`） | 调用方各 1 处：西游档或非异化路芙空时 `repeats` 原样返回 `n`、`retarget_segment` 原样返回 `seg`，不改任何已有角色多段与目标选择逻辑；仅天启篇异化路芙空脉动中翼刃连刺 +2 段、残影乱舞·绝每段独立随机选存活敌人（尊重嘲讽过滤）。 |
| `XBattleLogic.item_cri` | 1 处（`git grep -nE 'XTianqiFukong\.cri_bonus[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处：只在 `rate` 上加 `XTianqiFukong.cri_bonus(u, dt)`；非天启篇或非异化路芙空恒返 `0.0`，不改原有暴击率与暴击闪避公式。 |
| `XBattleLogic.add_debuff_effect` | 1 处（`git grep -nE 'XTianqiFukong\.blocks_debuff[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处：在掷骰通过之后、加能力减益之前拦一次；非天启篇或非异化路芙空恒返 `false`，不影响原有减益结算。 |
| `XActor.add_state` | 1 处（`git grep -nE 'XTianqiFukong\.blocks_state[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处（紧跟 `XTianqiMiemiezi.blocks_state` 之后）：非天启篇或非异化路芙空（或未学异常转化、死亡状态、永久状态、己方状态）恒返 `false`，不影响任何其他角色状态附加。 |
| `XBattleLogic.act`（`before_action` 统一入口） | 1 处（`git grep -nE 'XTianqiFukong\.before_action[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处（紧跟 `if not skipped:` 之后）：删掉原先单独的 `XTianqiMiemiezi.before_action` 拆分判断，由 `XTianqiFukong.before_action` 统一按「尖刺领域 +1 裂伤 → 裂伤流血 → 芙空焦土 → 芙空侵蚀」执行（协调 12-02 选 A 定序），行动前致死置 `skill = null` 照常走完收尾；K2（63/63）、K3（82/82）、K4（70/70）全过。 |
| `XTianqiFukong` 各转发入口（`has_skill`、`_all_specs`、`skill_rec`、`has_state`、`state_rec`、`formula`、`meets`、`damage_ops`、`begin`、`after_apply`、`hp_damage`、`flush_counters`、`finish`、`before_action`、`start_battle`、`end_battle`、`on_death`、`start_turn`、`_sync_qi_states`、`_clear_unit`） | 各 1～2 处（`git grep -nE 'XTianqiFukong\.(before_action\|formula\|damage_ops\|hp_damage\|finish)[[:space:]]*\(' -- '*.gd'`） | 全部只加转发行；异化路按 `is_alien` 与独占号段（11530～11535／11570～11573）隔离，`before_action` 统一入口按设定 5.3 挂点 7 与协调定序执行；K1（62/62）、K2（63/63）、K4（70/70）回归全过。 |
| `XTianqiFukongAlien.ENABLED` | 新增开关（默认 `true`） | 关掉后异化路状态、隐藏技能与专属战斗逻辑停用，异化主动技伤害公式回退到 K1 占位系数（>0 不归零），K3 专项已验。 |

## 没做／偏离

- 35 级觉醒入口未接：按 Kyo 12-01 决定不做自动觉醒，只留路线接口 `XTianqiFukong.set_fukong_route`。
- 数值与 MP 消耗按稿区间取中值／0 暂填，全部登记在 `XTianqiFukongAlien.PROVISIONAL_T643`，留 T643 全局重排统一。
- 隐藏技能动画号、状态图标号暂借现有号；技能卡与状态说明为草稿，待小A 文字审（大招演出留 T656）。

## 验证

- 本地专项（`--headless --audio-driver Dummy`）：
  - `res://tests/xiyou_tianqi_fukong_k3.tscn`：**83/83**（含验收 8 同队残血与顺序 6 条断言，及 cc 核 P3-1 关开关公式回退断言；初版 76/76）
  - `res://tests/xiyou_tianqi_fukong_k1.tscn`：**62/62**（合入最新 `github/main` `210b9a7cb` 后回归）
  - `res://tests/xiyou_tianqi_fukong_k2.tscn`：**63/63**（合入最新 `github/main` `210b9a7cb` 后回归）
  - `res://tests/xiyou_tianqi_miemiezi_k4.tscn`：**70/70**（合入最新 `github/main` `210b9a7cb` 后回归）
- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1319 个 .gd，0 个问题（26 秒）。
- `python3 03_再刷重制_Godot/07_开发环境/天启篇存档登记.py`：通过。
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：98 个脚本，969 个函数都有（退出码 0）。
- 云端选测：
  - 首轮（提交 `3d6660dae6`，基准 `56687af078013d5b8080d55e7d01dcca1ea116b8`）：605 个场景、16 片**全部通过**（最长一片 19.3 分钟），run `46793833776`（https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46793833776）。
  - 验收 8 补测（提交 `31a32acd89`，基准 `9c8af0534e2a5426ee4fa81bfc8b2491bafebb23`）：393 个场景、16 片**全部通过**（最长一片 14.9 分钟），run `46797724555`（https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46797724555）。注：推送时主工作区正合并并行车道，产物参照未刷新，属既有提示。
- 截图：无（逻辑接线，芙空仍隐藏，没有新画面）。

## 核查返修（cc 核过，无 P1／P2；合前顺手三处）

- 状态说明文字：更新侵蚀状态词条（补明「芙空」「可暴击」「芙空对其暴击率+6%」）与脉动状态词条（补明共生吸气暴伤加成随脉动结束）。
- P3-1 回退：`tianqi_fukong.gd` `formula` 放回 K1 异化占位五行系数，使 `XTianqiFukongAlien.ENABLED=false` 时异化主动技伤害回到 K1 占位而非 0；K3 专项 `switch_off` 补断言 `switch_off_active_formula_fallback_gt0`。
- 交付单更新回退说明为实情；合并最新 `github/main`（`210b9a7cb`）后重跑 K1／K2／K3／K4 全部通过。

## 本分支提交

- `3d6660dae` T649 芙空 K3 异化路（35 级觉醒）战斗逻辑与专项
- `9c8af0534` T649 交付单入仓（含云端选测 run `46793833776`）
- `31a32acd8` T649 验收 8：统一敌方行动前入口顺序（尖刺领域+1→裂伤流血→焦土／侵蚀）并补同队测试
- `390b34b27` T649 交付单补充验收 8 协调定序说明与云端选测 run `46797724555`
- 本提交：合并最新 `github/main`（`210b9a7cb`）＋ cc 核合前顺手三处（状态词条两处、P3-1 异化公式回退、交付单与 K3 断言）
