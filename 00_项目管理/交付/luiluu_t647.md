# 交付：luiluu/t647

- 车道／工作者：T647 芙空咩咩子 K1 骨架＋芙空基础（1～34 级）／小A（ag，Gemini 4 Neon＋high，P8）
- 状态：可合并

## 验收

1. **两人角色号、基础表、习得等级表（1.3）、技能栏格数**：
   - 沿用 `XTianqiPlaceholders` 预留号位 `181` 芙空、`182` 咩咩子，新增表外职业 `179`（彗星翼）、`180`（灭尽之棘）及表外技能号段 `11501～11550`（含隐藏内部反击 `11559`）、状态号段 `11501～11505`，全部仅在 `XTianqi.active` 为真时由 `XDB.rec` 分派。
   - 基础表通过 `XTianqiBase._actor_row` 接通 `tianqi_data/base_line.json` 的 `placeholders["181"]`（输出／快，敏捷 ×1.2、生命与双防 ×0.9）与 `placeholders["182"]`（输出／中，敏捷 ×1.0、生命与双防 ×0.9），不改动 `base_line.actors` 与 `skill_rework.tiers` 现有 17 超强者校验基线；`XTianqiSkills.tier_of` 在天启篇且已开放时返回 `超强者`，未开放或西游档返回空。
   - 按设定 v2.3 第 1.3 节实装两人的完整习得等级表与 `XTianqiFukong.sync_skills` 同步、形态切换与普攻替换（`XActor.attack_skill_id`）：
     - 芙空基础（1～34 级）：3 主动（1 级 `11501 翼刃横扫` 替代普攻、10 级 `11502 逆喷射突袭`、22 级 `11503 超音速吸气`）、3 被动（1 级 `11504 龙气活性`、8 级 `11505 彗尾喷射`、18 级 `11506 赫耀之翼`），技能栏 **3 格**。
     - 芙空红光路（35 级觉醒骨架）：5 主动（`11507～11511`，`11507 双翼滑翔斩` 替代普攻）、6 被动（`11512～11517`），技能栏 **5 格**（战斗逻辑交 K2）。
     - 芙空异化路（35 级觉醒骨架）：6 主动（`11518～11523`，`11518 翼刃连刺` 替代普攻）、7 被动（`11524～11530`），技能栏 **6 格**（战斗逻辑交 K2；`血色逆喷射` 首行按小A 复核 P3-4 去空格压至 34 字）。
     - 咩咩子 1～49 级骨架：4 主动（1 级 `11531 飞刺重砸` 替代普攻、12 级 `11532 残暴冲撞`、25 级 `11533 噬龙咆哮`、40 级 `11534 破棘灭尽旋·天`）、5 被动（1 级 `11535`、8 级 `11536`、20 级 `11537`、35 级 `11538`、45 级 `11539`），技能栏 **4 格**（战斗逻辑交 K3）。
     - 咩咩子 50 级棘王骨架：50 级进阶替换前 4 招与 4 被动（保留 35 级 `11538 噬龙威压`）并新学 `11544 金刚崩裂·连斩`（**5 格**），55 级新学 `11545 棘钉连射`（**6 格**），60 级新学 `11550 生态霸主`（6 主动 6 被动）。全部形态技能栏均 ≤6 格，全部 50 张角色技能卡 ≤3 行且每行 ≤35 字。
2. **芙空 1～34 级 3 主动 3 被动与龙气 0～3 资源、状态栏**：
   - 龙气 `0～3` 记在战斗内临时表，开战／阵亡／战末清零；状态栏精确同步 `ST_QI_1..3`（`11501～11503` `龙气·一～三`），同层刷新时不删同号避免 MV `removedStates` 拦重加；满 3 层且会 `龙气活性` 自动挂 `ST_QI_ACTIVE`（`11504`：速度 +20%、防御 −20%、全部 13 属性抗性 +30% 即承伤倍率 −0.3），不满 3 层立刻移除并刷新面板。
   - `翼刃横扫`（全体空间，攻击×1.75，龙气+1）；`逆喷射突袭`（需龙气≥1，单体空间，攻击×3.3，耗 1 层龙气并给目标挂 2 回合 `ST_SPACE_VULN` 空间易伤，承伤侧 ×1.15）；`超音速吸气`（自己，冷却 3 回合，龙气补满并预约再动 1 次）。
   - `彗尾喷射`（速度高于目标每高 10% 伤害 +5%、最多 +30%；每次行动后速度 +5%、最多叠 3 次）；`赫耀之翼`（每场 1 次有龙气受致命伤时消耗全部龙气、保留 1 点生命，并经 `take_module_derived` 派生反击攻击者，空间伤害每层龙气攻击×1.1）。
3. **再动每人每回合 ≤1、下回合最先出手挂点照 5.3（含小A 复核 P2-6 三处引擎细节）**：
   - **5.3 #1 再动**：`XTianqiFukong.queue_extra`／`queue_again` 统一走 `XTianqiLedger.take_extra`（`max_extra_actions = 1`），无豁免，再动当回合内记 `extra_turn` 拦截二次再动。
   - **5.3 #2 ＋ P2-6 细节 1 下回合最先出手**：`mark_next_turn_first` 在触发当下即调用 `logic._shift(..., false)` 按速度降序同步前移 `next_order` 保证 OTB 下回合行动条预告准确；下回合 `start_turn` 交接后再按当前速度降序置顶 `current_order` 并清标记，严格只管下一回合。
   - **5.3 #3 ＋ P2-6 细节 2 被控自动咆哮三步闭环**：① `_clear_unable` 对存活且咆哮未冷却的咩咩子保留行动位（`keep_controlled_order`）；② `battle_scene._command` 与 `battle_logic.run_turn`/`decide` 在 `pending_skip`/`can_move`/`XConfusion.confused` 前截获受控且咆哮可用的咩咩子返回 `[咆哮, u]`；③ `act()` 对该次自动咆哮放行一次，`begin()` 清负面与控制状态（含元素停手 `ST_FREEZE`/`ST_PARALYZE`），`finish()` 进冷却并预约再动交还玩家操作。
   - **5.3 #9 空间易伤**：`ST_SPACE_VULN` 在 `XTianqiFukong.damage_ops`（挂在 `XTianqiModules.damage_ops` 预算内允许池）走 `incomingMultiplier ×1.15`，不依赖目标抗性，且不加成非空间技能。
   - **5.3 #10 ＋ P2-6 细节 3 派生不占再动预算**：`赫耀之翼` 反击走 `XTianqiLedger.take_module_derived(logic, fukong, "module.fukong.radiant_counter")` ＋ `logic.execute(..., true)`，验证不占 `take_extra` 再动预算（保留原 `damage_ledger.json` `phase4.derived_module` 7 行基线不变，新派生行随 T643／K2～K3 统一登记）。
4. **数值按稿区间先填、标待 T643 统一**：
   - `PROVISIONAL_T643` 集中登记全部暂填中值与设定稿区间（`翼刃横扫 1.75 [1.6, 1.9]`、`逆喷射突袭 3.3 [3.0, 3.6]`、`赫耀之翼反击每层 1.1 [1.0, 1.2]`、MP 消耗暂填 `0`），全部标 `status: "待T643统一"`。
5. **只管天启篇，西游档零改动**：
   - 全部入口受 `XTianqiFukong.ENABLED` 与 `XTianqi.active` 双重守卫；`181`/`182` 继续沿用 `XTianqiPlaceholders.hidden` 对西游档及未开放态隐藏；`XDB._rec_xiyou` 快路未动；补齐 `发行空壳特例.json` 并通过 `发行空壳.py check`。

## 变更记录草稿

## 2026-12-01 【小A·未经交叉核查】T647 芙空咩咩子 K1 骨架＋芙空基础（1～34 级）（dev.待定）

- 新增 `modes/xiyou/core/tianqi_fukong.gd`（`XTianqiFukong`，开关 `ENABLED`）：落地天启篇新角色 `181` 芙空／`182` 咩咩子 K1 骨架（表外职业 `179`/`180`、`base_line.json` placeholders 基础属性接通、设定 v2.3 1.3 完整习得等级表与技能栏格数 ≤6、全 50 张角色技能卡骨架，含 P3-4 `血色逆喷射` 34 字修正）。
- 实装芙空 1～34 级 3 主动（翼刃横扫、逆喷射突袭、超音速吸气）与 3 被动（龙气活性、彗尾喷射、赫耀之翼）及龙气 `0～3` 资源／状态栏（`龙气·一～三`、`龙气活性`、`空间易伤`）；暂填稿区间中值并集中登记 `PROVISIONAL_T643` 待 T643 全局重排统一。
- 落地设定 5.3 与复核 P2-6 引擎挂点：再动统一走 `XTianqiLedger.take_extra`（≤1 且再动中不触发）、下回合最先出手（触发当下 `_shift` 同步 `next_order`＋交接按速排置顶＋单回合生效）、被控自动咆哮三步闭环（硬控／元素停手／混乱）、空间承伤易伤、派生反击不占再动预算；全程 `XTianqi.active` 守卫，西游档零改动且角色继续隐藏；新增专项 `tests/xiyou_tianqi_fukong_k1.tscn`（62/62）。

## 交接板

- 下一步：T647 换家核查；后续 K2（芙空 35 级红光路／异化路战斗逻辑）、K3（咩咩子 1～49 级与 50 级棘王战斗逻辑）、K4（解锁开放入池）、T643（全局数值与消耗重排收口）。
- 用户试玩说明：当前 `181` 芙空与 `182` 咩咩子仍由启封占位门控隐藏（待 K4 开放），玩家现阶段无可见变化；西游档零改动。
- 需要用户决定：无（本单全部按 Kyo 已定 7 件与 v2.3 设定落地；玩家可见技能卡文字标记为草稿，待小A 文字终审）。

## 进度账

- 天启篇新角色（芙空／咩咩子）：K1 骨架＋芙空基础（1～34 级）＋5.3 通用挂点完成，专项 62/62 与回归全过；待 K2／K3／K4 与 T643 收口。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDB.rec` | 3199 处（`git grep -nE '[^[:alnum:]_]rec[[:space:]]*\(' -- '*.gd'`） | 调用方 3199 处逐处结论：西游档先走 `_rec_xiyou` 快路零触及；天启篇仅新增表外 `Classes 179/180`、`Skills 11501..11559`、`States 11501..11505` 与 `Actors 181/182` 视图，其余全表号段原样返回。 |
| `XTianqiBase.has_actor` / `actor_mult` | 5 处／4 处（`git grep -nE '[^[:alnum:]_](has_actor\|actor_mult)[[:space:]]*\(' -- '*.gd'`） | 调用方 9 处逐处结论：优先查 `base_line.actors` 与原行为一致，仅对 `181`/`182` 且 `XTianqiBase.on()` 时回落读 `placeholders` 段，不影响原有 17 超强者与表外角色检查。 |
| `XTianqiSkills.tier_of` | 93 处（`git grep -nE '[^[:alnum:]_]tier_of[[:space:]]*\(' -- '*.gd'`） | 调用方 93 处逐处结论：仅新增 `181`/`182` 分支，未开放或西游档继续返回 `""`（兼容占位测试），开放且天启篇返回 `超强者`，其余角色原样返回。 |
| `XTianqiModules.damage_ops` | 2 处（`git grep -nE 'XTianqiModules\.damage_ops[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：仅追加 `XTianqiFukong.damage_ops`，在非天启篇、非芙空且目标无 `ST_SPACE_VULN` 时恒返回 `[]`，归入 `module.tianqi_modules` 允许池不触警。 |
| `XFormulaExecution._run_item` | 2 处（`git grep -nE '[^[:alnum:]_]_run_item[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：仅当技能 `formulaProgram.module == "tianqi_fukong"`（发行空壳为 `""` 且判非空）时分派到 `XTianqiFukong.formula`，其余技能路径零影响。 |
| `XActor.setup` / `_level_up` / `change_level_mv` / `change_level` / `param_rate` / `attack_skill_id` | 1388 处／70 处／65 处（`git grep -nE '[^[:alnum:]_](setup\|param_rate\|attack_skill_id)[[:space:]]*\(' -- '*.gd'`） | 调用方 1523 处逐处结论：`XTianqiFukong.sync_skills`／`param_rate`／`attack_id` 首行即判 `XTianqi.active` 与 `own(a)`（仅 `181`/`182`），对其余角色与西游档恒无操作／返回 `1.0`／返回 `fallback`。 |
| `XBattler.add_state_with_context`（`on_death` 处） | 1 处（`modes/xiyou/core/battler.gd:576`） | 调用方 1 处逐处结论：紧接 `XGojo.on_death(self)` 调用 `XTianqiFukong.on_death(self)`，仅对 `181`/`182` 清零龙气与彗尾层数并标面板脏，保留 `radiant_used`（每场 1 次）与 `extra_turn`（每回合 1 次）。 |
| `XBattleLogic.start_battle` / `meets_skill_conditions` / `start_turn` / `decide` / `act` / `run_turn` / `_clear_unable` / `_execute_body` / `apply` / `execute_hp_damage` / `end_battle` | 1050 处（`git grep -nE '[^[:alnum:]_](act\|start_turn\|_clear_unable\|execute_hp_damage)[[:space:]]*\(' -- '*.gd'`） | 调用方 1050 处逐处结论：全部新增调用均经 `XTianqiFukong._on()`（`ENABLED` 且 `XTianqi.active`）守卫；非 `181`/`182` 且无标记时直接返回空／原值／放行，西游档与现有天启篇角色零改动。 |
| `XBattleScene._command` | 17 处（`git grep -nE '[^[:alnum:]_]_command[[:space:]]*\(' -- '*.gd'`） | 调用方 17 处逐处结论：紧接 `brand_forced` 查 `XTianqiFukong.auto_roar_command`，仅对天启篇受控且咆哮未冷却的咩咩子返回自动咆哮指令，其余情况返回 `[]` 走原流程。 |
| `XBattleEval.tq_module` | 4 处（`git grep -nE '[^[:alnum:]_]tq_module[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：白名单追加 `XTianqiFukong.MODULE`（已判 `not mod.is_empty()` 防发行空壳空串误匹配），供智能 AI 与公式预览识别。 |
| 新开关 `XTianqiFukong.ENABLED` | 仅 `tianqi_fukong.gd` 内部守卫 | 默认 `true`；设为 `false` 立即回退到接线前占位状态，不留残余状态。 |

## 验证

- 本地前台专项与回归（均带 `--headless --audio-driver Dummy`）：
  - `res://tests/xiyou_tianqi_fukong_k1.tscn`：**62/62** 通过（覆盖骨架、1.3 习得表与格数、卡面 ≤3 行 ≤35 字、龙气 0～3 与龙气活性、空间易伤、彗尾喷射、赫耀之翼免死反击及阵亡复活保留限次、再动 ≤1、下回合最先出手 `_shift` 预告＋交接＋单回合、被控自动咆哮三步闭环、暂填标待 T643、西游档隐藏零改动与 `ENABLED` 回退）。
  - `res://tests/xiyou_tianqi_placeholders.tscn`：**55/55** 通过。
  - `res://tests/xiyou_gojo.tscn`：**96/96** 通过。
  - `res://tests/xiyou_tianqi_ledger_p3.tscn`：**44/44** 通过。
- 静态与数据校验：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）；`测试天启篇数据校验.py`：179/179 OK。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：93 个脚本，932 个函数都有（退出码 0）；`测试发行空壳.py`：29/29 OK。
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：24/24 全部通过；`随机守卫.py`：96 个天启篇脚本 0 未注明全局随机。
- 云端选测：
  - 全量基线选测（提交 `8e1702b0c`，基准 `93d8380b5`）：**758 场景、16 片全部通过**（`xiyou_floor_reach080.tscn` 并行偶发、单跑重测通过），run `46678645022`（https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46678645022）。
  - 增量选测（提交 `6d697d7c3`，基准 `8e1702b0c`）：**5 场景、1 片全部通过**（`xiyou_tianqi_fukong_k1.tscn` 及 4 份 `xiyou_event_compare`），run `46684392883`（https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46684392883）。
- 截图：无（本单为逻辑骨架与战斗机制接线，角色仍处隐藏占位期，无新增 UI 画面）。

## 本分支提交

- `8e1702b0c` T647 芙空咩咩子 K1 骨架＋芙空基础（1～34 级）＋5.3 通用引擎挂点（小A）。
- `6d697d7c3` T647 修正阵亡复活保留赫耀每场限次与物品不误触技能结算（小A）。
