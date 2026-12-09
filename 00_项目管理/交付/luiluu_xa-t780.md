# 交付：luiluu/xa-t780

- 车道／工作者：T780 西游档利姆露战斗卡顿／小A（Gemini 4 Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T780：西游档利姆露战斗卡顿优化（dev.待定）

起因（Kyo 12-09）：西游档利姆露（166）在战斗中施放技能与自动战斗明显卡顿。

### 一、根因定位（6 招实测）

通过新增基线测量场景 `03_再刷重制_Godot/01_Godot工程/tests/t780_rimuru_lag.tscn`（`--headless --audio-driver Dummy`，8 敌上限敌群 `troop 357` 与单敌 `troop 70`）逐招拆解逻辑耗时、画面耗时与帧间隔，定位出 4 个根因（按耗时占比排序）：

1. **多段演出与全屏动画叠播占总耗时约 95%（主因）**：`XRimuru._make_seq` 将 6 招全部写入 `target` 相位，逐段带 `wait: 4` 与 `XSequencePlayer._push_results` 每段 7 帧日志等待。面对 8 敌时 `target` 循环 8 次：
   - **神之怒（19613，全体 5 段＝40 段）最卡**：8 次叠播 50 帧全屏动画 `Animation 100`（`PreSpecial2`+`Holy5`，双张 `960×1152`、114 cells、5 次音效＋2 次全屏闪光，`anim_peak = 5`），整招 **400 帧 / 6,664.9 ms**（4× 速且关动画仍需 **356 帧 / 5,931.1 ms**）。
   - **黑雷（19611，全体 2 段＝16 段）次之**：8 次重播 `Animation 236`，整招 **184 帧 / 3,066.9 ms**；4× 速关动画时最大帧间隔 **167.95 ms**（4 帧 > 33 ms，1 帧 > 100 ms）。
   - 配合利姆露自带多动（专武 W93 +100% 行动次数、智慧之王拉斐尔 +50%，每回合 2～3 动），单回合自动战斗长达 **552 帧 / 9,204.9 ms**。
2. **智能 AI 同步估伤卡顿**：`smart_ai.gd` 的 `rimuru_preview` 逐技能逐敌调用 `XDamage.preview_detail`（6 招 × 8 敌 = 48 次），单次 `XSmartAI.choose` 耗时 **81.1 ms**（整回合 3 动累计 **217.2～260.0 ms**）。
3. **伤害热路径重复扫描与快照开销**：`XDamage.objects()` 用 `Array.has(dict)` 对约 20 个大字典做 O(N²) 深度值比较；`XDamage._self_rates()` 每段为每个对象重新编译 2 条正则；`XDamage._race_factors()` 在无种族标签时仍遍历；`XModuleRegistry.dispatch("damage.before")` 同次行动每段重复拷贝与派发。
4. **未走整批合算的原因（避开 T766 返修坑）**：吸取 T766 核查退回教训，利姆露最多 40 段（非逍遥千段量级），全部保留真实逐段 `logic._invoke`、`logic.mark_views`、逐段状态预留刷新与公共事件检查点，不合批、不跳狂妄首领分段、不吞反击日志与随机序列。

### 二、修复方案与独立回退开关（仅限西游档，天启篇完全隔离）

- **`XRimuru.COMPACT_SEQ`（默认 `true`，`modes/xiyou/core/rimuru.gd`、`battle/action_sequence.gd`、`battle/sequence_player.gd`）**：
  - 在 `XActionSequence.run()` 的 `target` 相位截获西游档利姆露 6 招，精简演出与等待：`MOTION CHANT` 只播一次；全体动画去重只播一次（全屏 `position == 3` 的 `Animation 100` 仅传首目标 `[anim_targets[0]]`，消除 8× 全屏叠播）；每段仍真实逐次调用 `logic._invoke`、`logic.mark_views`、`_sync_state_reserves()` 与 `_checkpoint()`，每 2 段在流式演出（`XBattleStream`）让步 1 帧。
  - 仅在安全中间段（施法者命中、无反击/反射、无增删状态、目标未死亡且非最后一段）标 `compact_hit = true`，`XSequencePlayer._play_results` 仅据此跳过 7 帧日志等待，完整保留跳字、死亡、反击与异常状态日志。
- **`XRimuru.DAMAGE_CACHE`（默认 `true`，`modes/xiyou/core/rimuru.gd`、`core/damage.gd`）**：
  - 利姆露只读公式期间保持 `XActor.read_begin()` 窗口打开；同次行动内缓存 `damage.before` 报告与 `self_rates`（支持 `_batch_report`／`_capture_report` 接口），缓存键包含目标 ID、技能 ID、暴击、预览、攻守双方低血（≤30%）状态、种族标记、攻守状态 ID 列表与装备签名；不跳过 `_invoke` 与 `XHubris.after_hp`。
- **`XRimuru.FAST_AI_PREVIEW`（默认 `true`，`modes/xiyou/core/rimuru.gd`、`battle/smart_ai.gd`）**：
  - `XSmartAI._parts` 对利姆露公式直算跳过通用公式树；`XSmartAI._safe_damage` 走 `XRimuru.ai_preview_hit`，在同档 AI 选招中对同配置敌人命中缓存、对异构敌人复用同技能 `before` 报告，与原 `XBattleEval.hit_value` 误差为 0.0。
- **`XDamage.SELF_RATE_FAST`（默认 `true`，`modes/xiyou/core/damage.gd`，仅西游档 `not XTianqi.active(XState.current)` 生效）**：
  - `objects()` 改 `is_same` 引用去重；`_self_rates()` 预编译正则并按 `findn` 短路；`_race_factors()` 空种族表短路并按 `findn` 预筛。

### 三、改前／改后实测耗时对照（8 敌上限 `troop 357`）

#### 1. 实机战斗场景 `XBattleScene`（`XBattleStream` 开启，动画开、4 档速 / 动画关、1 档 4× 速）

| 招式（段数） | 改前帧数／耗时（动画开） | 改后帧数／耗时（动画开） | 倍率 | 动画指令／叠播峰值 | 4× 速关动画改前 → 改后 | 4× 速最大帧间隔改前 → 改后 |
| --- | --- | --- | --- | --- | --- | --- |
| 9952 水刃（2 段） | 58 帧 / 969.7 ms | 48 帧 / 792.1 ms | 1.22× | 1→1 / 1→1 | 58 帧 / 956.4 ms → 48 帧 / 794.8 ms（4 档关动画） | 26.7 → 35.9 ms |
| 19611 黑雷（16 段） | 184 帧 / 3,066.9 ms | 54 帧 / 903.5 ms | **3.39×** | 8→1 / 2→8（同时单次全体） | 164 帧 / 2,731.6 ms → 50 帧 / 824.2 ms（**3.31×**） | **167.95 ms (4 帧>33ms) → 31.44 ms (0 帧>33ms)** |
| 19612 黑炎狱（3 段） | 67 帧 / 1,108.2 ms | 49 帧 / 805.7 ms | 1.38× | 1→1 / 1→1 | 67 帧 / 1,109.9 ms → 49 帧 / 804.6 ms（4 档关动画） | 28.7 → 29.9 ms |
| 19613 神之怒（40 段） | 400 帧 / 6,664.9 ms | 70 帧 / 1,154.7 ms | **5.77×** | **8→1 / 5→1** | 356 帧 / 5,931.1 ms → 66 帧 / 1,104.2 ms（**5.37×**） | 26.35 → 27.13 ms（0 帧>33ms） |
| 19614 暴食之王·别西卜（6 段） | 94 帧 / 1,566.0 ms | 52 帧 / 854.7 ms | **1.83×** | 1→1 / 1→1 | 84 帧 / 1,406.6 ms → 48 帧 / 798.2 ms（**1.76×**） | 33.52 → 37.33 ms |
| 19615 吞噬吧，黑炎！（4 段） | 76 帧 / 1,261.4 ms | 50 帧 / 835.0 ms | 1.51× | 1→1 / 1→1 | 68 帧 / 1,122.8 ms → 46 帧 / 765.3 ms（1.47×） | 26.49 → 24.83 ms |
| 19615 专武普攻 4× 攻击次数（16 段） | 184 帧 / 3,054.1 ms | 54 帧 / 901.7 ms | **3.39×** | **4→1** / 1→1 | 184 帧 / 3,069.3 ms → 54 帧 / 904.7 ms（4 档关动画） | 29.67 → 23.98 ms |

#### 2. 完整 3 动自动战斗回合（`picks = [19613, 19615, 19615]` 改前改后完全一致）与逻辑微观耗时

| 指标 | 改前 | 改后 | 提升 |
| --- | --- | --- | --- |
| 完整 3 动回合（动画开，4 档速） | 552 帧 / 9,204.9 ms（AI 217.2 ms，最大间隔 36.7 ms） | 170 帧 / 2,823.8 ms（AI 125.5 ms，最大间隔 33.2 ms，0 帧>33ms） | **3.26×** |
| 完整 3 动回合（动画关，4× 速） | 492 帧 / 8,180.3 ms（AI 260.0 ms，最大间隔 86.6 ms） | 158 帧 / 2,630.5 ms（AI 107.6 ms，最大间隔 34.2 ms） | **3.11×** |
| `XSmartAI.choose`（20 次均值，独立逻辑测） | 81.13 ms | 42.65 ms | **1.90×** |
| `XDamage.calculate`（100 次均值，含 `before` 缓存） | 12.70 ms | 2.28 ms | **5.58×** |
| 单段 `_invoke`（100 次均值，独立逻辑测） | 黑雷 4.16 / 黑炎狱 4.60 / 神之怒 3.89 / 别西卜 3.85 / 普攻 4.17 ms | 黑雷 3.89 / 黑炎狱 3.68 / 神之怒 3.65 / 别西卜 3.33 / 普攻 3.37 ms | 1.07×～1.25× |

- 玩家可见：西游档利姆露战斗释放神之怒、黑雷、别西卜等技能和自动战斗选招显著提速，不再出现全屏特效反复叠播和明显卡顿。
- 验证：新增专项 `tests/xiyou_rimuru_perf.tscn`（68/68 通过，含 6 招逐段一致、狂妄首领 7902 全部 9 段与击杀/盛名/扬名账、逐段公共事件检查点、非必中物理反击替换与后置双模式、4 个开关独立回退、AI 估伤 0 误差、实机流式演出与天启篇隔离）；既有 `tests/xiyou_rimuru_rework.tscn -- --no-bench`（124/124 通过）；全量云端选测（`--mode full`，run `48270836151`，920 场景、16 片）全部通过。
- 提交：见文末「本分支提交」。

## 交接板

- 下一步：合并进 `main` 纳入 0.05.02 补丁，并按换家规则安排小o／cc 交叉核查。
- 用户试玩说明：西游档利姆露施放神之怒、黑雷、黑炎狱、别西卜、水刃及专武普攻与自动战斗节奏大幅加快，全屏特效不再叠播，伤害、捕食层数与击杀结算与改前完全一致。
- 需要用户决定：无（性能优化均带默认开启的独立回退开关，按规则默认接受）。

## 进度账

- 西游档战斗性能优化（T780 利姆露 6 招与自动战斗）：完成；不改动原版重制主进度百分比。

## 可优化（流程／工具／效率）

- 已做：`XRimuru.COMPACT_SEQ`、`XRimuru.DAMAGE_CACHE`、`XRimuru.FAST_AI_PREVIEW` 与 `XDamage.SELF_RATE_FAST` 均独立可回退（将对应静态常量设为 `false` 即可逐项退回改前行为，且测试已逐项验证全关完全还原改前日志）。
- 建议（与 T766 `XXiaoyao` 可共用机制，本单未改 `luiluu/t766` 分支）：
  1. `modes/xiyou/core/damage.gd` 的 `_batch_report`／`_capture_report` 复用接口已按与 T766 兼容的键名设计，待两条分支汇合时 `XXiaoyao` 与 `XRimuru` 可共用同一缓存槽，避免双份分支合并冲突；
  2. `modes/xiyou/battle/sequence_player.gd` 的 `compact_hit` 标志及 `XRimuru` 侧的「反击／反射／状态增删／死亡／末段禁止标 `compact_hit`」守卫，建议 T766 返修时直接复用，可彻底避免吞反击日志与异常状态提示；
  3. `modes/xiyou/core/rimuru.gd` 的 `run_compact_target` 中每段后坚持 `_sync_state_reserves()`＋`_checkpoint()` 的写法，可作为 `XActionSequence` 精简序列的共用范式，防止吞掉公共事件检查点。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XActionSequence.run` | 15 处（`git grep -nE 'ActionSequence.*\.run\(|seq\.run\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`；按同名 `run(` 粗数 318 处） | 调用方 15 处逐处结论：主战斗 `battle_logic.gd:2883`、天启技能 `tianqi_skills.gd:2385` 及 13 处测试调用均只在 `XRimuru.compact_seq_active(logic, user, skill)` 为真（西游档、非天启、开关开、角色 166 且为 6 招之一）时进入精简 `target` 相位；其余所有角色与天启档路径零改动。 |
| `XSequencePlayer._play_results` | 5 处（`git grep -nE '[^[:alnum:]_]_play_results[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 5 处逐处结论：均在 `sequence_player.gd` 内部（321/354/366/375/411 行）；新增分支仅在日志项显式含 `compact_hit == true` 时跳过 `_push_results`，其余所有日志项（含反击、反射、状态变化、死亡与末段）原样推送，不影响任何非利姆露行动。 |
| `XSmartAI._parts` | 5 处（`git grep -nE '[^[:alnum:]_]_parts[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`；含测试同名辅助函数粗数 21 处） | 调用方 5 处逐处结论：`smart_ai.gd:737,856` 与 3 处测试 `xiyou_tianqi_smart_ai_eval.gd:122,210`、`xiyou_tianqi_t644.gd:135,137`；仅当 `XRimuru.FAST_AI_PREVIEW` 开且西游档利姆露 6 招时直接调用 `XRimuru.formula` 返回原始伤害，与通用公式求值逐比特等价；非利姆露及天启档不触发。 |
| `XSmartAI._safe_damage` | 15 处（`git grep -nE '[^[:alnum:]_]_safe_damage[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 15 处逐处结论：`smart_ai.gd:635,641` 及 `xiyou_smart_ai_profile.gd`（5 处）、`xiyou_t702_qilinxing.gd`（8 处）；仅在 `parts.rimuru_preview` 且 `XRimuru.FAST_AI_PREVIEW` 开时改调 `XRimuru.ai_preview_hit`，结果与原 `ev.hit_value` 经断言核对误差 0.0，其它角色无变化。 |
| `XDamage.calculate` / `_calculate` | 242 处（`git grep -nE '[^[:alnum:]_]calculate[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 242 处逐处结论：主战斗、`power.gd`、`power_enemy.gd`、`battle_eval.gd`、`race_battle.gd`、`tusu.gd`、`yunshang.gd`、`tianqi_skills.gd` 及全部测试；新增 `_batch_report`／`_capture_report` 均为可选键，缺省不触发；`XRimuru.use_read_window`／`cached_before`／`store_before` 仅对西游档利姆露 6 招且 `DAMAGE_CACHE` 开启时生效，其余调用行为不变。 |
| `XDamage.preview_detail` | 7 处（`git grep -nE '[^[:alnum:]_]preview_detail[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 7 处逐处结论：`damage.gd:602`、`battle_eval.gd:217`、`rimuru.gd:611,614`、`t780_rimuru_lag.gd:492`、`t711_qilin_diag.gd:24,25`；同 `calculate` 一样透传可选 `_batch_report`／`_capture_report` 并遵循 `XRimuru.DAMAGE_CACHE`，原有调用不传新键时结果完全不变。 |
| `XDamage.objects` / `_race_factors` / `_self_rates` / `_independent` | 5 / 1 / 5 / 1 处（`git grep -nE '[^[:alnum:]_](objects|_race_factors|_self_rates|_independent)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 12 处逐处结论：除 `xiyou_tianqi_ledger.gd:672,674` 外均在 `damage.gd` 内部；快速路径由独立开关 `XDamage.SELF_RATE_FAST` 且 `not XTianqi.active(XState.current)` 门控（天启篇严格走旧路径），西游档下引用去重、`findn` 预筛与预编译正则为纯等价加速；`_independent` 的 `pre_rates` 为可选默认参数，旧调用不传时行为不变。 |
| `XRimuru.start_battle` / `begin_action` / `end_battle` / `clear_cache` | 1 / 3 / 1 / 9 处（`git grep -nE 'XRimuru\.(start_battle|begin_action|end_battle|clear_cache)' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 14 处逐处结论：`battle_logic.gd:260,2875,2899,4595` 及相关测试；仅补充清空本单新增的 `_before_cache` 与 `_ai_cache` 缓存表，保证跨回合／跨行动／跨战斗不串脏数据，原有捕食快照逻辑不变。 |
| 开关：`XRimuru.COMPACT_SEQ`、`XRimuru.DAMAGE_CACHE`、`XRimuru.FAST_AI_PREVIEW`、`XDamage.SELF_RATE_FAST` | 本单新增 4 个独立回退开关（默认 `true`） | 仅作用于西游档（前 3 个限定角色 166 利姆露 6 招，第 4 个限定非天启档）；全部关闭时逐段日志、伤害与随机序列 100% 回到改前，已在 `xiyou_rimuru_perf.gd` 逐个开关断言验证。 |

## 验证

- **新增性能与逐段一致专项** `03_再刷重制_Godot/01_Godot工程/tests/xiyou_rimuru_perf.tscn`（`--headless --audio-driver Dummy`）：**68 / 68 通过**（0 报错），覆盖：
  - 6 招逐段伤害、捕食层数、死亡时机、每段 `views` 存在、无乌列尔归零、4× 攻击次数 16 段与随机数流完全一致；
  - 狂妄首领 7902 分段（3 敌 × 5 段、16 段跨越全部 9 个首领分段）逐段一致、击杀账／盛名／扬名／Buff／TP／随机数流逐项一致；
  - 逐段注入公共事件检查点（神之怒 40 == 40、4× 普攻 16 == 16）；
  - 非必中物理反击探针（替换反击与 `COUNTER_AFTER_HIT` 后置反击双模式：反击次数、反击日志、状态、随机数流全对上，且 `counter_hit_compact == 0`、`adjacent_hit_compact == 0`）；
  - 4 个独立开关单独切换与全关完整回退；
  - 智能 AI 估伤 0.0 误差与 `XSmartAI.choose` 结果完全一致；
  - 实机 `XBattleScene` + `XBattleStream` 零差异与动画叠播峰值 ≤ 1；
  - 天启篇严格隔离。
- **利姆露既有重做回归** `03_再刷重制_Godot/01_Godot工程/tests/xiyou_rimuru_rework.tscn -- --no-bench`：**124 / 124 通过**。
- **静态与工具检查**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1388 个 `.gd`，0 问题。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（102 个脚本、1087 个函数全部对齐）。
  - `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：105 个天启脚本通过。
  - `python3 03_再刷重制_Godot/07_开发环境/回退开关覆盖.py`：退出码 0，无新增缺口。
  - `python3 03_再刷重制_Godot/07_开发环境/测试量数公共.py`：20 / 20 通过。
- **全量云端选测（`--mode full`）**：
  - 提交 `6d9136683c`（分支 `ci-full/luiluu/xa-t780`），整轮 **920 个场景、16 片全部通过**，最长一片 20.4 分钟（偶发重试通过 2 个：`xiyou_floor_reach075.tscn`、`xiyou_tianqi_rewards.tscn`，均为非利姆露并行抖动、单跑通过）。
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48270836151
- **截图**：本单为西游档战斗逻辑与序列性能优化，不涉及界面视觉改版，无新增截图。

## 本分支提交

- `6d9136683` T780：西游档利姆露战斗卡顿优化（精简序列去重叠播／预备帧缓存／AI估伤复用／逐段一致）
- （交付单提交附后）
