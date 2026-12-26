# 交付：luiluu/t948

- 车道／工作者：T948 跨档切档根因排查与统一清理（小A，gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·T948·未经审查】修同进程先启封再开西游头场差异、全类跨档静态缓存未重置与切档缓存防呆（dev.待定）

- 根因定位（不是随机流多取，是真读到上一档启封的数）：
  1. 玩家真实会碰到的风险——跨模式静态缓存未重置（回标题新开、读档、换存档位均可触发）：实扫全库确认以下跨模式静态缓存在启封↔西游切档时真实撞键污染——`XCostumes._registry`／`_ready_flag`（15 张换装卡名被启封去西游化，如亚丝娜、徐凤年、贝吉特、黑崎一护、李逍遥）、`XSkillMastery._cache`（6 招，如 7191 `0.1` vs `0.15`、10437／10438 小猫熟练度公式）、`XBattler._state_masks`／`_state_classes`（33 状态，如 1223 破虚 `0` vs `2097152`、121 `2` vs `1`）、`XActor._state_passive_cache`（90 状态，如 66 `false` vs `true`，`XTextFix` 关时同底表直接串）、`XActor._magic_growth_cache`／`_custom_param_cache`（如 `armor:4544` 物攻成长 `0` vs `10`、`armor:127`/`143`、`weapon:76`/`93`）、`XZhenqi._views`（28 招道法，如 10396）、`XPower._ref_cache`／`_gear_cache`／`_actor_cache`（武器 56 战力 `336` vs `50`）、`XItemMarks._rewards`（57 物品买价，如 `Items:151` `{2845:30}` vs `{2530:18}`）、`XSideStatus._kind_cache`（1223 `常驻` vs `增益`）与 `_visible_cache`（2291／2498）、`XEnemy._names`（19 个首领名去西游化）、`XTianqiDrop._pool`／`_best_rate`／`_best_non_sure_rate` 与 `XTianqiGear._drop_pool`（4 档 `200` vs `215`、5 档 `424` vs `393`）、`XPowerBooks._rates`、`XMagicWeapon._trait_cache`/`_learn_cache`、`XBattleLogic._after_eval_cache`、`XAffixAbsorb._views`、`XSmartAI._revive_plan`、`XTianqiEnemyAI._decided_user`/`_decided_skill_id` 等。
  2. T946 复现的 `1050/450` 切换顺序问题（仅测试路径）：`XState.new_game` 先跑 `s.add_actor(id)`（内部 `XActor.setup` → `recover_all()` → `param(0)`），后跑 `_become_current(s)`；当上一个当前档是启封档时，8 号角色 1 级 HP 按启封 `XTianqiBase` 算成 `1050.0` 而非西游 `450.0`，随后 `change_level(80)` 不回满，导致头一场西游（即使两侧业务开关全关）血量恒为 `1050.0`。正式玩家新开局走 `XState.new_game_blank`（初始队伍为空），不会触发 `1050/450`；但 `new_game_blank`、`from_dict`、三处回标题与 `battle_replay` 同样存在切换前未置空或未走统一清理的同源风险，一并收口。
- 统一修复与防呆（耗时 0.036ms，远低于 100ms 预算）：
  - 在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xstate.gd` 新增统一入口 `XState.reset_save_caches()`（含补清 `XCostumes._registry`／`_ready_flag` 并委托 `XTianqiSave.reset_runtime_caches()` 清理启封侧缓存与运行态，发行空壳自动变 `pass`）与 `XState._prepare_load()`。
  - `XState.new_game`、`XState.new_game_blank`、`XState.from_dict` 开头先按目标档位 `XTextFix.begin_load(...)` 并调用 `_prepare_load()`（结算旧档、置空 `current`、清全部缓存且保留 `_loading_tq` 避免 `XDB` 重复清表），收尾走 `_become_current(s)`；回标题（`map_scene.gd`、`menu.gd`、`game_app.gd`）和 `battle_replay.gd` 统一走 `XState._become_current(...)`。
  - 坏档读失败还原（P3-3）：`XState.from_dict` 在开头保存 `prior := current`，读档过程遇到结构损坏（含已过 `_prepare_load()` 建完部分角色后中途损坏）经 `_abort_load(prior)` 调用 `_become_current(prior)` 还原原当前档与模式口径并返回 `null`；`XSave._load_data` 判 `null` 返回 `false`。
  - 回放保护外层战斗上下文（P3-2）：`XBattleReplay.replay` 前后经 `_snapshot_outer_battle()`／`_restore_outer_battle()`（含委托 `XTianqiSave.snapshot_battle_context()`／`restore_battle_context()`）保住外层活跃战斗的连战数、`XStateEffects.battle_units`、图鉴本场记录、云裳战斗号、护盾账本、魔冠、深渊商人、启封战斗态等，避免跨模式回放清掉外层战斗现场；同时 `modes/xiyou/ui/menu.gd` 的 `_members()` 补 `XState.current != null` 守卫，防新皮肤菜单回标题同帧重绘空指针。
  - 缓存登记防呆（P3-1）：新增 `03_再刷重制_Godot/07_开发环境/切档缓存登记.py`、`切档缓存豁免.json`、`测试切档缓存登记.py`，并接入 `检查.sh`（`guards`／`tools`）与 `工具回归.py`；只扫 `modes/xiyou` 下运行时可写的 `static var` 字典／数组与延迟初始化容器（不误伤只读常量表、RegEx、开关），递归追踪 `XState.reset_save_caches()` 清理链，新加缓存未进清理链或未在豁免表写明理由即退 1。
  - `XBattler.forget_states()` 补清 `_state_classes`、`_state_masks`、`_state_counter_init_only`、`_yinyue_2521` 与 `XActor._state_passive_cache`。西游档冷启动直接开行为零变化。
- 验证：
  - 新增专项 `xiyou_t948_save_switch` 130/130（覆盖 T946 开关双侧复现、西游→启封→西游与启封→西游→启封全路径逐项一致、跨模式真撞键缓存含 `XCostumes` 换装卡名实测、P2-2 四路真实接线含 `from_dict`/`new_game_blank`/三处真回标题按钮/`XBattleReplay.replay`、P3-2 回放外层战斗上下文保留、P3-3 坏档中途失败还原原 `current`、全量静态量归净、清理耗时 `0.036ms`）。
  - `反向验证.py` 一轮 13/13＋二轮 9/9 全部咬住（二轮撤掉 `XCostumes` 清理、`from_dict` 先清、`new_game_blank` 先清、`XMapScene.return_to_title`／`XMenu._to_title`／`GameApp.return_to_menu` 置空、`XBattleReplay.replay` 改回裸赋值、`XBattleReplay.replay` 外层上下文还原、`XState._abort_load` 还原原 `current` 均变红）。
  - 直接相关专项（`并行测试.py --jobs 1 --full`）：`xiyou_t948_save_switch` 130/130、`xiyou_costumes` 27/27、`xiyou_determinism` 372/372、`xiyou_flow` 50/50、`xiyou_pause_save` 46/46、`xiyou_tianqi_save` 82/82、`xiyou_tianqi_title_flow` 45/45。
  - `语法检查.py`（1755 个 `.gd` 0 问题）、`发行空壳.py check`（160 脚本 1754 函数全过）、`切档缓存登记.py`（通过：清理链 137 项，豁免 579 项）、`测试切档缓存登记.py`（7/7）、`工具回归.py`（27/27 全过）、`交付自检.py` 退出码 0。

## 交接板

- 下一步：由 cc 复核二轮补强单笔提交后并入合批。
- 用户试玩说明：无（修复跨档切换时启封与西游互相串缓存与串名的隐患，西游档直接游玩结果零变化）。
- 需要用户决定：无。

## 进度账

- 无变化。

## 可优化（流程／工具／效率）

- 建议：`xiyou_tianqi_ma_spar.gd` 的 `_single` 对比（尤其 `cmp_single_agi`）未传固定 `XBattleRandom`，40 次采样偶发超过 10% 阈值，建议后续单独给它固定随机种子，归启封测试维护车道。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattler.forget_states` | 3 处（`git grep -nE '[^[:alnum:]_]forget_states[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：`tianqi_skills.gd:155`、`xstate.gd` 统一清理与 `battler.gd` 定义；补清 `_state_classes`/`_state_masks`/`_state_counter_init_only`/`_yinyue_2521`/`XActor._state_passive_cache`，只让失效缓存立刻清干净，不改变任何计算口径。 |
| `XState._become_current` | 219 处（`git grep -nE '[^[:alnum:]_]_become_current[[:space:]]*\(' -- '*.gd'`） | 调用方 219 处逐处结论：游戏内仅在 `xstate.gd`（新局／读档／坏档回滚）、`tianqi_ma_spar.gd`（切磋进出）、`map_scene.gd`/`menu.gd`/`game_app.gd`（回标题／回版本选择）与 `battle_replay.gd`（回放还原）调用，其余为测试；统一走 `reset_save_caches()` 清理跨档缓存与运行态，实测 0.036ms，西游直开无变化。 |
| `XState.new_game` | 1030 处（`git grep -nE '[^[:alnum:]_]new_game[[:space:]]*\(' -- '*.gd'`） | 调用方 1030 处逐处结论：仅在建队员前增加 `XTextFix.begin_load(false)`＋`_prepare_load()`，冷启动与原行为逐位一致，仅消除上一档启封状态泄漏进新西游档。 |
| `XState.new_game_blank` | 493 处（`git grep -nE '[^[:alnum:]_]new_game_blank[[:space:]]*\(' -- '*.gd'`） | 调用方 493 处逐处结论：开头先按 `is_tianqi` 同步口径与清旧档缓存，且 `is_tianqi=true` 时在 `_become_current(s)` 前写好 `flags["tianqi"]`，确保 `XTianqi.start_new_game` 及启封测试一次切到干净启封态；西游 `is_tianqi=false` 零变化。 |
| `XState.from_dict` | 357 处（`git grep -nE '[^[:alnum:]_]from_dict[[:space:]]*\(' -- '*.gd'`） | 调用方 357 处逐处结论：开头保存 `prior` 并在 `XTextFix.begin_load(is_tq)` 后立即 `_prepare_load()` 使反序列化与冷启动等价；若中途遇到坏档结构则经 `_abort_load(prior)` 还原原 `current` 与模式口径并返回 `null`，合法存档零行为变化。 |
| `XSave._load_data` | 14 处（`git grep -nE '[^[:alnum:]_]_load_data[[:space:]]*\(' -- '*.gd'`） | 调用方 14 处逐处结论：仅 `xsave.gd` 内的 `load_slot`/`load_auto` 及少量测试调用；增加 `if XState.from_dict(d) == null: return false` 守卫，坏档时不继续跑读档后钩子。 |
| `XMapScene.return_to_title` | 4 处（`git grep -nE '[^[:alnum:]_]return_to_title[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：保留 `return_to_title_hook` 测试早退，真实切回 `entry.tscn` 前调 `XState._become_current(null)` 清空旧档状态与缓存。 |
| `XMenu._to_title` | 1 处（`git grep -nE '[^[:alnum:]_]_to_title[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处逐处结论：系统菜单回标题切 `entry.tscn` 前调 `XState._become_current(null)` 清空旧档状态与缓存。 |
| `XMenu._members` | 61 处（`git grep -nE '[^[:alnum:]_]_members[[:space:]]*\(' -- '*.gd'`） | 调用方 61 处逐处结论：补 `XState.current != null` 判空返回 `[]`，防止新皮肤菜单回标题置空 `current` 后同帧重绘报空指针；有档时行为不变。 |
| `GameApp.return_to_menu` | 3 处（`git grep -nE '[^[:alnum:]_]return_to_menu[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：离开西游模式回版本选择时若 `XState.current != null` 则调 `XState._become_current(null)`，不留跨模式脏缓存。 |
| `XBattleReplay.replay` | 38 处（`git grep -nE '[^[:alnum:]_]replay[[:space:]]*\(' -- '*.gd'`） | 调用方 38 处逐处结论：回放结束恢复 `prior` 经 `XState._become_current(prior)` 清跨模式缓存后再经 `_restore_outer_battle(outer)` 还原外层活跃战斗上下文（含天启篇侧），既不串模式缓存也不破坏外层战斗现场。 |
| `XTianqiSave.snapshot_battle_context` / `restore_battle_context` | 2 处（`git grep -nE '[^[:alnum:]_](snapshot|restore)_battle_context[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：仅供 `battle_replay.gd` 保护外层天启篇战斗上下文，已在 `发行空壳特例.json` 登记空值安全。 |

## 云端

没跑云端选测：改到 `xstate.gd`／`battler.gd` 等底层核心，`选测.py main --list` 算出来超 1000 场（超过 60 场），按公共规矩 v1.13 留给合批。

## 待交叉核查

- 核查方：cc（二轮仅核合并 `github/main` 后的本笔提交）。
- 重点核：
  1. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xstate.gd`（P2-1 `XCostumes` 清理、P3-3 `from_dict` 坏档失败还原 `prior`）
  2. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xsave.gd`（`_load_data` 判 `null`）与 `modes/xiyou/ui/menu.gd`（`_members()` 判空）
  3. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/battle_replay.gd`、`modes/xiyou/core/tianqi_save.gd`、`07_开发环境/发行空壳特例.json`（P3-2 外层战斗上下文快照与还原）
  4. `03_再刷重制_Godot/07_开发环境/切档缓存登记.py`、`切档缓存豁免.json`、`测试切档缓存登记.py`、`检查.sh`、`工具回归.py`（P3-1 缓存登记防呆）
  5. `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t948_save_switch.gd`（P2-1／P2-2 四路接线／P3-2／P3-3 专项与 9/9 反向验证）

## 本分支提交

- `343bacd32` T948 切档统一切换与缓存清理：修先启封后西游头场差异及全类跨档静态缓存
- `d9afee14c` T948 交付单：跨档切换根因排查、统一清理、专项与反向验证
- `5d860f4d9` T948 补提交专项测试 .gd.uid
- 并 `github/main`（`992df85c9`）后本笔单提交：P2-1／P2-2／P3-1／P3-2／P3-3／P3-4 补强与防呆检查
