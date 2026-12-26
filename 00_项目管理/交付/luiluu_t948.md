# 交付：luiluu/t948

- 车道／工作者：T948 跨档切档根因排查与统一清理（小A，gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·T948·未经审查】修同进程先启封再开西游头场差异及全类跨档静态缓存未重置（dev.待定）

- 根因定位（不是随机流多取，是真读到上一档启封的数）：
  1. 切换顺序问题（T946 `1050/450` 直接根因）：`XState.new_game` 先跑 `s.add_actor(id)`（内部 `XActor.setup` → `recover_all()` → `param(0)`），后跑 `_become_current(s)`；当上一个当前档是启封档时，8 号角色 1 级 HP 按启封 `XTianqiBase` 算成 `1050.0` 而非西游 `450.0`，随后 `change_level(80)` 不回满，导致头一场西游（即使两侧业务开关全关）血量恒为 `1050.0`，第二场才回到 `450.0`。同源问题并存于 `XState.new_game_blank`（建队员在前且 `is_tianqi=true` 时未先写 `flags["tianqi"]`）、`XState.from_dict`（1013～1225 行整段建角色／刷新被动期间 `XState.current` 仍指旧档）、回标题（`XMapScene.return_to_title`／`XMenu._to_title`／`GameApp.return_to_menu` 未置空 `XState.current`）与 `XBattleReplay.replay`（裸赋值恢复 `prior`）。
  2. 玩家真实路径（回标题新开、读档、换存档位）同样带脏数据：实扫全库确认以下跨模式静态缓存在启封↔西游切档时真实撞键污染——`XSkillMastery._cache`（6 招，如 7191 `0.1` vs `0.15`、10437／10438 小猫熟练度公式）、`XBattler._state_masks`／`_state_classes`（33 状态，如 1223 破虚 `0` vs `2097152`、121 `2` vs `1`）、`XActor._state_passive_cache`（90 状态，如 66 `false` vs `true`，`XTextFix` 关时同底表直接串）、`XActor._magic_growth_cache`／`_custom_param_cache`（如 `armor:4544` 物攻成长 `0` vs `10`、`armor:127`/`143`、`weapon:76`/`93`）、`XZhenqi._views`（28 招道法，如 10396）、`XPower._ref_cache`／`_gear_cache`／`_actor_cache`（武器 56 战力 `336` vs `50`）、`XItemMarks._rewards`（57 物品买价，如 `Items:151` `{2845:30}` vs `{2530:18}`）、`XSideStatus._kind_cache`（1223 `常驻` vs `增益`）与 `_visible_cache`（2291／2498）、`XEnemy._names`（19 个首领名去西游化）、`XTianqiDrop._pool`／`_best_rate`／`_best_non_sure_rate` 与 `XTianqiGear._drop_pool`（4 档 `200` vs `215`、5 档 `424` vs `393`）、`XPowerBooks._rates`、`XMagicWeapon._trait_cache`/`_learn_cache`、`XBattleLogic._after_eval_cache`、`XAffixAbsorb._views`、`XSmartAI._revive_plan`、`XTianqiEnemyAI._decided_user`/`_decided_skill_id` 等。
- 统一修复（耗时 0.035ms，远低于 100ms 预算）：
  - 在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xstate.gd` 新增统一入口 `XState.reset_save_caches()`（委托 `XTianqiSave.reset_runtime_caches()` 清理启封侧缓存与运行态，发行空壳自动变 `pass`）与 `XState._prepare_load()`。
  - `XState.new_game`、`XState.new_game_blank`、`XState.from_dict` 开头先按目标档位 `XTextFix.begin_load(...)` 并调用 `_prepare_load()`（结算旧档、置空 `current`、清全部缓存且保留 `_loading_tq` 避免 `XDB` 重复清表），收尾走 `_become_current(s)`；回标题（`map_scene.gd`、`menu.gd`、`game_app.gd`）和 `battle_replay.gd` 统一走 `XState._become_current(...)`。
  - `XBattler.forget_states()` 补清 `_state_classes`、`_state_masks`、`_state_counter_init_only`、`_yinyue_2521` 与 `XActor._state_passive_cache`。
  - 西游档冷启动直接开行为零变化。
- 验证：
  - 新增专项 `xiyou_t948_save_switch` 113/113（覆盖 T946 开关双侧复现、西游→启封→西游与启封→西游→启封经新局／读档／换存档位／回标题全路径逐项一致、跨模式真撞键缓存实测、全量静态量归净、清理耗时 `0.035ms`）。
  - `反向验证.py` 13/13 全部咬住（逐条撤掉 `_prepare_load`、`XBattler.forget_states`、`XActor._magic_growth_cache`、`XSkillMastery._cache`、`XZhenqi._views`、`XPower._ref_cache`、`XItemMarks._rewards`、`XSideStatus._kind_cache`、`XEnemy._names`、`XSmartAI._revive_plan`、`XTianqiDrop._pool`＋`XTianqiGear._drop_pool`、`XTianqiEnemyAI.note_decision`、`XTianqiSave.reset_runtime_caches` 均变红）。
  - 直接相关专项（`并行测试.py --jobs 1`）：`xiyou_t948_save_switch` 113/113、`xiyou_determinism` 372/372、`xiyou_flow` 50/50、`xiyou_param_states` 792/792、`xiyou_pause_save` 46/46、`xiyou_skill_mastery` 306/306、`xiyou_t711_qilin_anchor` 27/27、`xiyou_tianqi_gear_wire` 99/99、`xiyou_tianqi_ma_spar` 99/99（首跑 `cmp_single_agi` 偶发波动 1770.2/1954.7，复跑 99/99 过）、`xiyou_tianqi_save` 82/82、`xiyou_tianqi_title_flow` 45/45、`xiyou_xmas_trial` 173/173。
  - `语法检查.py`（1743 个 `.gd` 0 问题）、`发行空壳.py check`（159 脚本 1741 函数全过）、`工具回归.py`（26/26 全过）、`交付自检.py` 退出码 0。

## 交接板

- 下一步：由 cc 核查后并入合批。
- 用户试玩说明：无（修复跨档切换时启封与西游互相串缓存的隐患，西游档直接游玩结果零变化）。
- 需要用户决定：无。

## 进度账

- 无变化。

## 可优化（流程／工具／效率）

- 建议：`xiyou_tianqi_ma_spar.gd` 的 `_single` 对比（尤其 `cmp_single_agi`）未传固定 `XBattleRandom`，40 次采样偶发超过 10% 阈值（首跑 1770.2 vs 1954.7，复跑通过），建议后续单独给它固定随机种子，归启封测试维护车道。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattler.forget_states` | 3 处（`git grep -nE '[^[:alnum:]_]forget_states[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：`tianqi_skills.gd:155`、`xstate.gd` 统一清理与 `battler.gd` 定义；补清 `_state_classes`/`_state_masks`/`_state_counter_init_only`/`_yinyue_2521`/`XActor._state_passive_cache`，只让失效缓存立刻清干净，不改变任何计算口径。 |
| `XState._become_current` | 219 处（`git grep -nE '[^[:alnum:]_]_become_current[[:space:]]*\(' -- '*.gd'`） | 调用方 219 处逐处结论：游戏内仅在 `xstate.gd`（新局／读档）、`tianqi_ma_spar.gd`（切磋进出）、`map_scene.gd`/`menu.gd`/`game_app.gd`（回标题／回版本选择）与 `battle_replay.gd`（回放还原）调用，其余为测试；统一走 `reset_save_caches()` 清理跨档缓存与运行态，实测 0.035ms，西游直开无变化。 |
| `XState.new_game` | 1030 处（`git grep -nE '[^[:alnum:]_]new_game[[:space:]]*\(' -- '*.gd'`） | 调用方 1030 处逐处结论：仅在建队员前增加 `XTextFix.begin_load(false)`＋`_prepare_load()`，冷启动与原行为逐位一致，仅消除上一档启封状态泄漏进新西游档。 |
| `XState.new_game_blank` | 493 处（`git grep -nE '[^[:alnum:]_]new_game_blank[[:space:]]*\(' -- '*.gd'`） | 调用方 493 处逐处结论：开头先按 `is_tianqi` 同步口径与清旧档缓存，且 `is_tianqi=true` 时在 `_become_current(s)` 前写好 `flags["tianqi"]`，确保 `XTianqi.start_new_game` 及启封测试一次切到干净启封态；西游 `is_tianqi=false` 零变化。 |
| `XState.from_dict` | 357 处（`git grep -nE '[^[:alnum:]_]from_dict[[:space:]]*\(' -- '*.gd'`） | 调用方 357 处逐处结论：在 `XTextFix.begin_load(is_tq)` 后立即 `_prepare_load()` 置空旧 `current` 并清旧档缓存，使整个反序列化过程与冷启动等价，且保留 `_loading_tq` 避免重复清 `XDB._tables`。 |
| `XMapScene.return_to_title` | 4 处（`git grep -nE '[^[:alnum:]_]return_to_title[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：保留 `return_to_title_hook` 测试早退，真实切回 `entry.tscn` 前调 `XState._become_current(null)` 清空旧档状态与缓存。 |
| `XMenu._to_title` | 1 处（`git grep -nE '[^[:alnum:]_]_to_title[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处逐处结论：系统菜单回标题切 `entry.tscn` 前调 `XState._become_current(null)` 清空旧档状态与缓存。 |
| `GameApp.return_to_menu` | 3 处（`git grep -nE '[^[:alnum:]_]return_to_menu[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：离开西游模式回版本选择时若 `XState.current != null` 则调 `XState._become_current(null)`，不留跨模式脏缓存。 |
| `XBattleReplay.replay` | 38 处（`git grep -nE '[^[:alnum:]_]replay[[:space:]]*\(' -- '*.gd'`） | 调用方 38 处逐处结论：回放结束恢复 `prior` 改经 `XState._become_current(prior)` 再还原保存的上下文，避免回放跨模式录像后留下目标模式缓存。 |

## 云端

没跑云端选测：改到 `xstate.gd`／`battler.gd` 等底层核心，`选测.py main --list` 算出来 1043 场（超过 60 场），按公共规矩 v1.13 留给合批。

## 待交叉核查

- 核查方：cc。
- 重点核：
  1. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xstate.gd`（`_prepare_load`、`_become_current`、`reset_save_caches`、`new_game`、`new_game_blank`、`from_dict`）
  2. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_save.gd`（`reset_runtime_caches`）
  3. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/battler.gd`（`forget_states`）
  4. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/map/map_scene.gd`、`03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/menu.gd`、`03_再刷重制_Godot/01_Godot工程/core/game_app.gd`、`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/battle_replay.gd`
  5. `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t948_save_switch.gd`

## 本分支提交

- `343bacd32` T948 切档统一切换与缓存清理：修先启封后西游头场差异及全类跨档静态缓存
- 本提交：补交付单 `00_项目管理/交付/luiluu_t948.md`
