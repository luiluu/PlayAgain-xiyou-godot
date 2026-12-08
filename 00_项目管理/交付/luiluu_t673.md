# 交付：luiluu/t673

- 车道／工作者：T673（T013 2I 宝珠掉落：各层阶接进度标尺＋防重）／小A
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【小A·T673·未经审查】天启篇 2I 宝珠掉落：1～30 层守层者神秘珠来源、各层阶接进度标尺与 T236 防重（dev.待定）

- `modes/xiyou/tianqi_data/drop_table.json`：新增 `orb_drop` 节（`rate=0.1`、`floors=[1, 30]`、`t236_floors=[13, 30]`、`t236_flag_first=861` 与 `bands` 五段），严格沿用 `CodexOrbs.json` 的 `dropRate` 与 1～30 层段边界（`1～6 尘封 3027 [1,2]`、`7～12 灵蕴 3028 [1,3]`、`13～18 玄藏 3029 [2,4]`、`19～25 天封 3030 [3,5]`、`26～30 太初 3031 [4,5]`），无任何数值改动，落表供 N03 进度标尺与 T450 建档读取。
- `modes/xiyou/core/tianqi_drop.gd`：
  - 新增回退开关 `XTianqiDrop.GUARDIAN_ORB := true`（受 `XTianqi.active(s)` 守卫，西游档零改动；关闭后回到守层者不掉神秘珠）。
  - 新增查表接口 `orb_band(floor_no)`、`orb_max_rank(floor_no)`、`orb_tier_table()`、`orb_guardian_floor(troop_id)`、`t236_flag_var(floor_no)`、`guardian_orb_skip_t236(s, floor_no)`、`guardian_orb_rate()`、`preview_guardian_orb(s, troop_id)`。
  - 接线进 `battle_drops(logic)` 与 `grant_sold(logic)`：1～30 层守层者（含替身守层者 `XZhenqi.STAND_IN_GUARDIANS`）照副本首领同口径每场独立 10% 掉 1 枚本层段神秘珠（不吃全队掉率与难度倍率、不走挂机屏蔽与折钱，走存档 `flags.tianqi.drop.seed`＋`orb_n` 钉住随机流，背包满 9999 时进宝珠坊暂存箱 `s.orb_state.inbox`）；13～30 层对 T236 首胜标记 `861～878`（及首胜战斗结算当下 `var 20 <= floor_no`）防重跳过不重发。
- `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`、`测试天启篇数据校验.py`：补齐 `drop_table.json` 的 `orb_drop` 结构、连续性、`ranks` 对 `weights`、`Items.json` 引用及与 `CodexOrbs.json` 同值校验（无转换产物时自动跳过跨表检查）。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_drop.gd`：新增 `_guardian_orb()` 回归段（覆盖无数值改动对照、1～30 逐层阶表、守层者与替身识别、10% 独立掉率与存档钉住、挂机屏蔽／`drop_lock`／背包满暂存箱、T236 `861～878` 与首胜防重、西游档零改动、`GUARDIAN_ORB = false` 回退与 `GENERIC = false` 解耦）。
- 玩家可见：天启篇 1～30 层守层者（非 T236 首胜已发奖场次）胜利后，按所在楼层段独立有 10% 机会掉落 1 枚未鉴定神秘珠（与副本首领口径一致）。

## 交接板

- 下一步：cc 复核本单（`luiluu/t673`）后由总装合入 `main`；待议项（6 层、12 层神秘珠层段边界与 N03 五段差一档）留后续决定。
- 用户试玩说明：天启篇挑战 1～12 层守层者（及未领过 T236 首胜礼的 13～30 层守层者）获胜后，有 10% 机会额外掉落 1 枚对应层段的未鉴定神秘珠；13～30 层首胜照旧由 T236 发奖，不重复发。西游档零改动。
- 需要用户决定：无（6 层、12 层层段边界与 N03 五段差一档记为待议，本单按协调定案沿用 `CodexOrbs.bands` 不改数）。

## 各层宝珠可达阶位表（接 N03 进度标尺）

> 读取入口：`XTianqiDrop.orb_tier_table()` / `XTianqiDrop.orb_band(floor_no)` / `XTianqiDrop.orb_max_rank(floor_no)`，数据源 `modes/xiyou/tianqi_data/drop_table.json` 的 `orb_drop.bands`（与 `CodexOrbs.json` 逐层一致，无数值改动）。

| 楼层段 | 神秘珠物品号／名 | 鉴定阶位权重（1～5 阶） | 可达最低阶 | 可达最高阶（N03 读数） | T236 防重（861～878） |
| --- | --- | --- | --- | --- | --- |
| 1～6 层 | 3027 神秘珠·尘封 | `[85, 15, 0, 0, 0]` | 1 阶（凝砂） | 2 阶（蕴灵） | 不涉及 |
| 7～12 层 | 3028 神秘珠·灵蕴 | `[25, 60, 15, 0, 0]` | 1 阶（凝砂） | 3 阶（通玄） | 不涉及 |
| 13～18 层 | 3029 神秘珠·玄藏 | `[0, 25, 60, 15, 0]` | 2 阶（蕴灵） | 4 阶（化境） | 变量 861～866 防重跳过 |
| 19～25 层 | 3030 神秘珠·天封 | `[0, 0, 25, 60, 15]` | 3 阶（通玄） | 5 阶（归真） | 变量 867～873 防重跳过 |
| 26～30 层 | 3031 神秘珠·太初 | `[0, 0, 0, 35, 65]` | 4 阶（化境） | 5 阶（归真） | 变量 874～878 防重跳过 |

- **待议（留档，本单未改）**：`CodexOrbs.bands` 的前两段切在 **6／7 层** 与 **12／13 层**，而 N03《1～30 层进度标尺 v0.2》与 `XTianqiDrop.gate_grade` 的五段切在 **5／6 层**（段二 6～11）与 **11／12 层**（段三 12～18）。本单按协调决定沿用 `CodexOrbs.bands` 且不碰 `orbs.gd`／`tianqi_orbs.gd`，**第 6 层与第 12 层** 差一档记作待议，若后续要统一五段需同步改天启篇 `XOrbs.config().bands`（副本首领＋宝珠坊残片换珠）与 `drop_table.json`。

## 进度账

- 部件 9（数值总账与养成 · T013 2I 宝珠掉落）：补齐 1～30 层守层者神秘珠来源接线、T236 861～878 防重与 N03 进度标尺各层阶位表，无数值改动。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiDrop.battle_drops` | 1 处（`git grep -nE 'XTianqiDrop\.battle_drops[[:space:]]*\(' -- '*.gd'`；全局同名 `battle_drops(` 16 处含 `XElementalKing`／`XTianqiJinran`） | 调用方 1 处逐处结论：`modes/xiyou/battle/battle_logic.gd:4334` 调 `_tag_src(XTianqiDrop.battle_drops(self), "generic")`；`_tag_src` 只给 `kind in [2, 3]` 装备打来源键，新增的 `kind=1` 神秘珠（带 `"generic": true, "guardian_orb": true`）原样通过，在 `drop_lock=true` 结算时也被 `battle_logic.gd:4515` 正常发放；西游档和普通小怪／31+ 层／T236 防重场次返回结果与改前一致。 |
| `XTianqiDrop.grant_sold` | 2 处（`git grep -nE '[^[:alnum:]_]grant_sold[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：① `modes/xiyou/battle/battle_logic.gd:4523` 胜利结算调一次，顺带提交 `orb_n` 与背包满 `inbox` 暂存并清除 meta，返回值仍为自动折钱金币；② `tests/xiyou_tianqi_drop.gd:580` 测挂机折钱（普通小怪，无 `tianqi_guardian_orb_rolled` meta），行为不变。 |
| `XTianqiDrop.GUARDIAN_ORB` | 新增回退开关（默认 `true`），已在 `tests/xiyou_tianqi_drop.gd` 覆盖 `false` 回退路径 | `false` 时 `guardian_orb_on` 为 `false`，守层者不掷神秘珠，回到改前行为；西游档受 `XTianqi.active(s)` 守卫始终为 `false`。 |

## 验证

- **本机检查与专项（`--audio-driver Dummy`、临时 `HOME`、单实例前台）**：
  - `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`：216/216 通过（退出码 0）
  - `03_再刷重制_Godot/07_开发环境/语法检查.py`：1377 个 `.gd`，0 个问题（退出码 0）
  - `03_再刷重制_Godot/07_开发环境/随机守卫.py`：105 个天启篇脚本通过（退出码 0）
  - `03_再刷重制_Godot/07_开发环境/回退开关覆盖.py`：退出码 0（0 新增缺口）
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check`：102 个脚本，1087 个函数全部通过（退出码 0）
  - `tests/xiyou_tianqi_drop.tscn`：**119/119** 通过
  - `tests/xiyou_tianqi_guardian_gift.tscn`：**180/180** 通过
  - `tests/xiyou_tianqi_orbs.tscn`：**56/56** 通过
  - `tests/xiyou_tianqi_save.tscn`：**82/82** 通过
  - `tests/xiyou_orbs.tscn`：**63/63** 通过
  - `tests/xiyou_dungeon.tscn`：**6954/6954** 通过
- **云端选测（`--mode full` 整轮）**：
  - 提交 `30f003c969`（`ci-full/luiluu/t673`），整轮 **913/913** 个场景全部通过（16 片，最长一片 22.8 分钟；`xiyou_ui_detail_d3.tscn` 并行偶发、单跑通过算通过）。
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48155776598

## 本分支提交

- `30f003c96` T673（T013 2I）：天启篇 1～30 层守层者神秘珠掉落、各层阶接进度标尺与 T236 防重
