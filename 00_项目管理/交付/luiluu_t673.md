# 交付：luiluu/t673

- 车道／工作者：T673（T013 2I 宝珠掉落：1～30 层守层者首胜必给 1 颗神秘珠＋各层阶接进度标尺，D331）／小A
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【小A·T673·未经审查】天启篇 2I 宝珠掉落（D331）：1～30 层守层者首胜必给 1 颗神秘珠、各层阶接进度标尺与同层含替身防重（dev.待定）

- `modes/xiyou/tianqi_data/drop_table.json`：新增 `orb_drop` 节（`guardian_first=1`、`boss_rate=0.1`、`floors=[1, 30]` 与 `bands` 五段），严格沿用 `CodexOrbs.json` 的 `dropRate` 与 1～30 层段边界（`1～6 尘封 3027 [1,2]`、`7～12 灵蕴 3028 [1,3]`、`13～18 玄藏 3029 [2,4]`、`19～25 天封 3030 [3,5]`、`26～30 太初 3031 [4,5]`），无任何数值改动，落表供 N03 进度标尺与 T450 建档读取。
- `modes/xiyou/core/tianqi_drop.gd`：
  - 新增回退开关 `XTianqiDrop.GUARDIAN_ORB := true`（受 `XTianqi.active(s)` 守卫，西游档零改动；关闭后回到守层者不给神秘珠）。
  - 新增查表与防重接口 `orb_band(floor_no)`、`orb_max_rank(floor_no)`、`orb_tier_table()`、`orb_guardian_floor(troop_id)`、`guardian_orb_claimed(s, floor_no)`、`preview_guardian_orb(s, troop_id)`。
  - 接线进 `battle_drops(logic)` 与 `grant_sold(logic)`（按 D331 2026-12-08 定案）：1～30 层每个守层者（含替身 `XZhenqi.STAND_IN_GUARDIANS`）首胜必给 1 颗本层段未鉴定神秘珠（不走 10% 掷骰、不吃全队掉率与难度倍率、不走挂机屏蔽与折钱、不被 `drop_lock` 拦，背包满 9999 时进宝珠坊暂存箱 `s.orb_state.inbox`）；13～30 层与 T236 原有残片奖励并发（两样都给，不再按 861～878 跳过）；以存档 `flags.tianqi.drop.orb_got`（胜利 `grant_sold` 才提交，兼容 JSON 读回 float）联合 `var 20 > floor_no` 双重防重，同一层（正身与替身共用层号）只给一次，旧档已过层读档与再战均不补发；神秘珠鉴定仍走 `XOrbs.identify` 现有挑法（`orb_seed`＋`orb_state.n` 存档钉住，读档不能刷）；副本首领 10%（`XOrbs.drop_boss_pearl`）不动。
- `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`、`测试天启篇数据校验.py`：补齐 `drop_table.json` 的 `orb_drop`（`guardian_first`、`boss_rate`、`floors`、`bands` 连续性／覆盖性／`ranks` 对 `weights`、`Items.json` 引用及与 `CodexOrbs.json` 同值校验；无转换产物时自动跳过跨表检查）。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_drop.gd`：新增 `_guardian_orb()` 回归段（覆盖无数值改动对照与副本首领 10% 不动、1～30 逐层阶表、守层者与替身识别、五段抽层 1/12/13/20/30 首胜必得 1 颗且阶对及 13～30 层与 T236 并发、挂机屏蔽／`drop_lock`／背包满暂存箱、败逃不记已领与 `XOrbs.identify` 存读档钉住、正身与替身双向防重含 JSON 存读档往返、旧档已过层读档不补与未过层照给、西游档零改动、`GUARDIAN_ORB = false` 回退与 `GENERIC = false` 解耦）。
- 玩家可见：天启篇首次击败 1～30 层任一守层者（含替身）后，必得 1 颗对应层段的未鉴定神秘珠（13～30 层与 T236 原有残片奖励并发）；每层只给一次，旧档已过层不补发；副本首领仍保持每场 10%。

## 交接板

- 下一步：cc 复核本单（`luiluu/t673` R1，D331 新口径）后由总装合入 `main`；待议项（6 层、12 层神秘珠层段边界与 N03 五段差一档）留后续决定。
- 用户试玩说明：天启篇首次击败 1～30 层守层者（含替身）必得 1 颗本层段未鉴定神秘珠，13～30 层与原有的 T236 残片奖励同时发放；每层只给一次，旧档已过的层不补发；副本首领 10% 与宝珠坊鉴定（存档钉住不可读档刷）不变；西游档零改动。
- 需要用户决定：无（6 层、12 层层段边界与 N03 五段差一档记为待议，本单按定案沿用 `CodexOrbs.bands` 不改数）。

## 各层宝珠可达阶位表（接 N03 进度标尺）

> 读取入口：`XTianqiDrop.orb_tier_table()` / `XTianqiDrop.orb_band(floor_no)` / `XTianqiDrop.orb_max_rank(floor_no)`，数据源 `modes/xiyou/tianqi_data/drop_table.json` 的 `orb_drop.bands`（与 `CodexOrbs.json` 逐层一致，无数值改动）。

| 楼层段 | 神秘珠物品号／名 | 鉴定阶位权重（1～5 阶） | 可达最低阶 | 可达最高阶（N03 读数） | 守层者首胜（D331） |
| --- | --- | --- | --- | --- | --- |
| 1～6 层 | 3027 神秘珠·尘封 | `[85, 15, 0, 0, 0]` | 1 阶（凝砂） | 2 阶（蕴灵） | 首胜必给 1 颗（同层限一次） |
| 7～12 层 | 3028 神秘珠·灵蕴 | `[25, 60, 15, 0, 0]` | 1 阶（凝砂） | 3 阶（通玄） | 首胜必给 1 颗（同层限一次） |
| 13～18 层 | 3029 神秘珠·玄藏 | `[0, 25, 60, 15, 0]` | 2 阶（蕴灵） | 4 阶（化境） | 首胜必给 1 颗，与 T236 残片并发（含替身同层限一次） |
| 19～25 层 | 3030 神秘珠·天封 | `[0, 0, 25, 60, 15]` | 3 阶（通玄） | 5 阶（归真） | 首胜必给 1 颗，与 T236 残片并发（含替身同层限一次） |
| 26～30 层 | 3031 神秘珠·太初 | `[0, 0, 0, 35, 65]` | 4 阶（化境） | 5 阶（归真） | 首胜必给 1 颗，与 T236 残片并发（含替身同层限一次） |

- **待议（留档，本单未改）**：`CodexOrbs.bands` 的前两段切在 **6／7 层** 与 **12／13 层**，而 N03《1～30 层进度标尺 v0.2》与 `XTianqiDrop.gate_grade` 的五段切在 **5／6 层**（段二 6～11）与 **11／12 层**（段三 12～18）。本单按协调决定沿用 `CodexOrbs.bands` 且不碰 `orbs.gd`／`tianqi_orbs.gd`，**第 6 层与第 12 层** 差一档记作待议，若后续要统一五段需同步改天启篇 `XOrbs.config().bands`（副本首领＋宝珠坊残片换珠）与 `drop_table.json`。

## 进度账

- 部件 9（数值总账与养成 · T013 2I 宝珠掉落 · D331）：完成 1～30 层守层者首胜必给 1 颗神秘珠（与 T236 并发、同层含替身防重、旧档已过层不补、副本首领 10% 不动）及 N03 进度标尺各层阶位表，无数值改动。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiDrop.battle_drops` | 1 处（`git grep -nE 'XTianqiDrop\.battle_drops[[:space:]]*\(' -- '*.gd'`；全局同名 `battle_drops(` 16 处含 `XElementalKing`／`XTianqiJinran`） | 调用方 1 处逐处结论：`modes/xiyou/battle/battle_logic.gd:4334` 调 `_tag_src(XTianqiDrop.battle_drops(self), "generic")`；`_tag_src` 只给 `kind in [2, 3]` 装备打来源键，新增的 `kind=1` 神秘珠（带 `"generic": true, "guardian_orb": true`）原样通过，在 `drop_lock=true` 结算时也被 `battle_logic.gd:4515` 正常发放；西游档和普通小怪／31+ 层／已过层返回结果与改前一致。 |
| `XTianqiDrop.grant_sold` | 2 处（`git grep -nE '[^[:alnum:]_]grant_sold[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：① `modes/xiyou/battle/battle_logic.gd:4523` 胜利结算调一次，顺带提交 `orb_got` 与背包满 `inbox` 暂存（用 `has_meta`＋`remove_meta` 避免无 meta 时报错），返回值仍为自动折钱金币；② `tests/xiyou_tianqi_drop.gd:668` 测挂机折钱（普通小怪，无 `tianqi_guardian_orb_floor`／`tianqi_guardian_orb_inbox` meta），行为不变。 |
| `XTianqiDrop.GUARDIAN_ORB` | 新增回退开关（默认 `true`），已在 `tests/xiyou_tianqi_drop.gd` 覆盖 `false` 回退路径 | `false` 时 `guardian_orb_on` 为 `false`，守层者不给神秘珠且不写 `orb_got`，回到改前行为；西游档受 `XTianqi.active(s)` 守卫始终为 `false`。 |

## 验证

- **本机检查与专项（`--audio-driver Dummy`、临时 `HOME`、并发 ≤ 4、每场 timeout 300、零 `ERROR:`）**：
  - `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`：216/216 通过（退出码 0）
  - `03_再刷重制_Godot/07_开发环境/语法检查.py`：1377 个 `.gd`，0 个问题（退出码 0）
  - `03_再刷重制_Godot/07_开发环境/随机守卫.py`：105 个天启篇脚本通过（退出码 0）
  - `03_再刷重制_Godot/07_开发环境/回退开关覆盖.py`：退出码 0（0 新增缺口）
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check`：102 个脚本，1087 个函数全部通过（退出码 0）
  - `tests/xiyou_tianqi_drop.tscn`：**116/116** 通过（`errs=0`）
  - `tests/xiyou_tianqi_guardian_gift.tscn`：**180/180** 通过（`errs=0`）
  - `tests/xiyou_tianqi_orbs.tscn`：**56/56** 通过（`errs=0`）
  - `tests/xiyou_tianqi_save.tscn`：**82/82** 通过（`errs=0`）
  - `tests/xiyou_orbs.tscn`：**63/63** 通过（`errs=0`）
  - 加测回归：`tests/xiyou_battle.tscn` **9/9**、`tests/tianqi_jinran_material.tscn` **21/21**、`tests/xiyou_tianqi_battle_seed.tscn` **76/76**（均 `errs=0`）
- **云端选测（`--mode full` 整轮）**：
  - 提交 `3e42a5b05d`（`ci-full/luiluu/t673`），整轮 **913/913** 个场景全部通过（16 片，最长一片 19.7 分钟，0 失败、0 偶发）。
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48171935338

## 本分支提交

- `30f003c96` T673（T013 2I）：天启篇 1～30 层守层者神秘珠掉落、各层阶接进度标尺与 T236 防重
- `c38d1dfc9` T673 交付单：2I 宝珠掉落、各层阶接 N03 标尺、T236 防重与云端整轮 913 全过
- `7031dd006` T673 R1（D331）：1～30 层守层者首胜必给 1 颗神秘珠（与 T236 并发、同层含替身防重、旧档已过层不补）
- `3e42a5b05` T673 R1 修复：grant_sold 改用 has_meta/remove_meta 避免 Godot get_meta(null) 报错
