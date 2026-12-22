# 交付：luiluu/t833

- 车道／工作者：T833（T830-C2 启封掉率稀有件移出普通掉落＋部位均衡＋五档不朽占比＋D482 11 样恢复托底）／小A（gemini-4-neon＋high，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-22 【小A·未经审查】T833 启封掉率重设计 C2 通用池与部位均衡＋D482 11 样材料恢复托底（D464～D467、D482）（dev.待定）

- 只对启封档，基于 `luiluu/t830`（C1 `a14858ab1`）开分支，西游档零改动。新增开关 `XTianqiDrop.POOL_AND_SLOT_V10` 与 `XTianqiDrop.ITEM_FLOOR_KEEP_V10`（均默认开，受总开关 `XTianqiDrop.REDESIGN_V10` 统一控制）：
  - **通用池移出 132 件稀有件**（方案 3.2 节）：保持 `XTianqiDrop.rare_gear()` 原样不动，新增 `best_non_sure_rate()` 与 `is_pool_rare()`（停产专武、低档稀有装备及非必掉最高概率严格低于 `v10.generic.pool_rare_below` 的装备移出，最高几率正好 0.2% 的 299 件留下 298 件，另一件 `A7998` 按低档稀有坐骑移出，仅含必掉行的 `A3612`／`W2011` 与 47 件随机头目不朽一并移出）。`XTianqiDrop.pool()` 与 `XTianqiGear.reroll_pool()` 同步改调 `is_pool_rare()`；缓存键区分开关态，来回切换零残留。
  - **10 栏部位均衡与两步防重复**（方案 3.2 节、定稿复核第 5～7 条）：`drop_table.json` 新增 `v10.generic` 配置段；`XTianqiDrop.slot_candidates()` 与 `pick()` 按 10 个常规装备栏位基准权重先抽部位、再在部位内做能穿偏向；单栏候选不足 `min_slot_cands` 时按等级降序跨窗补足，仍不足按比例降权。守层者固定装备件数与品质不变，部位分布同步受益；10 件普通法宝与 1 匹普通白马不再由通用池抽到。
  - **品质占比与副本四档插值**：1～25 层采用 `v10.generic.f1_25_weights`，副本档位照旧按 `by_tier` 放大高一档／高两档；26～30 层由 `f26_30_probs()` 按五档难度野外／王者线与副本四档系数线性插值。
  - **删栏重抽堵漏**：低于 `v10.generic.reroll_cut_raw` 的删除栏位防具在 `keeps_row()`、`signature_base()` 两处直接过滤不掉（`reroll_drops()` 里那一处走不到，T834 已删）；其余非必掉删栏防具按原表乘基础底率掷，不再套装备托底；原表必掉行照旧。`battle_logic.gd` 与 `map_transfer.gd` 同步把原表概率传给 `keeps_row()`，实战与图鉴预览一致。
  - **D482 11 种无其他来源材料恢复托底**：`drop_table.json` 新增 `v10.item_floor_keep_ids` 白名单（`661, 736, 737, 738, 739, 743, 1766, 1767, 1768, 1769, 1770`，数据驱动不写死代码），在 `low_item()`／`fine_row()`／`signature_base()` 中按物品 ID 恢复托底并继续走 C1 材料旧曲线与旧难度倍率；其余 21 种低概率材料（222 行）维持 C1 取消托底。
  - **顺手闭环 C1 复核小项**：`XTianqiDrop.drop_diff_mult(null)` 补防空判断（T832 P3-1）；`天启篇数据校验.py` 新增 `v10.item_floor_keep_ids`、`v10.generic` 整段规则及 `v10.bonus` 键白名单（T832 P3-4），`测试天启篇数据校验.py` 补齐 13 条反例。
- 玩家可见：启封档刷怪和打副本的通用装备掉落部位更均匀，少数原版特定首领才出的稀有装备不再混进普通掉落，几样没有其他获取途径的稀有道具恢复了原本的保底掉落机制。
- 验证：见下「验证」。

## 本单碰过的函数清单（供与并行 C5 对照合并）

- `modes/xiyou/core/tianqi_drop.gd`：
  - 新增静态开关与缓存：`POOL_AND_SLOT_V10`、`ITEM_FLOOR_KEEP_V10`、`_best_non_sure_rate`、`_pool_v10`、`_slot_cache`、`_floor_keep_set`、`_floor_keep_loaded`、`REG_SLOTS_10`
  - 新增函数：`_pool_slot_v10`、`pool_slot_on`、`_item_floor_kept`、`reroll_cut_raw`、`_dungeon_tier_t`、`f26_30_probs`、`best_non_sure_rate`、`is_pool_rare`、`_slot_of`、`slot_candidates`
  - 修改既有函数：`drop_diff_mult`（防空）、`keeps_row`（增可选参 `raw`）、`signature_base`（删栏堵漏＋D482 透传 `id`）、`low_item`（增可选参 `id`）、`fine_row`（增可选参 `id`）、`roll_grade`（增可选参 `s`）、`pool`（接入 `is_pool_rare` 分桶缓存）、`pick`（增可选参 `r_slot` 实现 10 栏先抽部位再偏向能穿）、`roll`（传 `s` 与 `r_slot`）
  - 未触碰：`fill()`、`roll_signature()`、宝珠与守层神秘珠段、商店标记段（方便与 C4／C5 无冲突合并）
- `modes/xiyou/core/tianqi_gear.gd`：`reroll_pool`、`reroll_drops`
- `modes/xiyou/battle/battle_logic.gd`：`drop_chances`（仅掉落计算尾部 4 处透传 `raw`/`id`，未触碰重放段）
- `modes/xiyou/core/map_transfer.gd`：`drops`（1 处透传 `raw`）
- 未触碰：`tianqi_save.gd` 表头。

## 验证

- **本机专项与直接相关场景**（全经 `占槽.py --label T833`＋`perl -e 'alarm 600; exec @ARGV'`＋`--audio-driver Dummy` 前台顺序跑，合计 **9 场景 623/623 全过**）：
  - `xiyou_t830_c2_pool`（新专项）：**47/47**（覆盖 132 件精确移出、298 件压线保留、47 件随机头目移出、停产专武移出、`rare_gear` 不动、`reroll_pool` 同步移出；删栏防具 209 过滤／125 按底率／6 必掉及实战预览零泄漏；1～30F×0～5 全部非空、30F 史诗/传说/不朽单件占比过线、两步降权分支、先抽部位再 60% 能穿偏向、无普通法宝/白马、守层者件数品质不变；1～25F 权重与副本放大、26～30F 五档野外/王者与四档插值；D482 白名单 11 个物品 ID 逐个断言恢复托底与 C1 曲线、其余 21 种 222 行不变；AC-1 通用部分容斥解析＋3 固定种子真实 `XTianqiDrop` 对照＋400 场端到端 `roll()`；开关全关逐行 2,028 怪回到 C1、来回切缓存零残留、总开关回 v0.8、`drop_diff_mult(null)` 防空；西游档全表零改动）
  - `xiyou_t830_c1_base`：**70/70**（已同步适配 D482 与删栏堵漏）
  - `xiyou_tianqi_drop`：**120/120**（已同步补测 C2 1～25F 权重与开关回退）
  - `xiyou_tianqi_gear2`：**52/52**
  - `xiyou_t762_suit_end`：**34/34**
  - `xiyou_tianqi_medal_sure`：**56/56**
  - `xiyou_tianqi_battle_seed`：**76/76**
  - `xiyou_tianqi_money`：**82/82**
  - `xiyou_xmas_rewards`：**86/86**
- **工具与静态门禁**：
  - `天启篇数据校验.py`：全部通过（含 `drop_table.json` 新增 `v10.item_floor_keep_ids`、`v10.generic` 与 `v10.bonus` 键白名单）
  - `测试天启篇数据校验.py`：**233/233 OK**（含 `test_drop_v10` 22 条反例）
  - `语法检查.py`：1,494 个 `.gd`，**0 个问题**
  - `发行空壳.py check`：**119 个脚本，1,317 个函数全部对齐**（退出码 0）
  - `回退开关覆盖.py`：本卡新增开关 0 缺口
- **云端选测**：**没跑云端**（严格按派单要求「交单前只跑本机专项＋跟改动直接相关的场景，全量云端留给合批」；`云端选测.py estimate` 预估受影响场景达 493 个／约 340 分钟额度，留合批统一跑）。
- **截图**：无（纯掉率后端与数据表卡，不涉及 UI 界面变更）。

## 数值报告：逐种子分布（28F 王者仅通用掉落，典型队 +133%）

口径：来源 D464～D467 与派单 handoff 补充；基准队 方案 v1.0 典型队 `+133%`；场景 28F 西天王者档仅通用掉落凑齐 10 栏不朽（使用真实 `XTianqiDrop.pieces()`／`roll_grade()`／`pick()`，每种子 `N = 1,000` 轮）；固定种子 3 个（`202612221`、`202612222`、`202612223`），**全部计入，无剔除**，与精确容斥解析解对照：

| 难度 | 解析解（场） | 种子 `202612221` | 种子 `202612222` | 种子 `202612223` | 剔除没有、为什么 |
| --- | ---: | ---: | ---: | ---: | --- |
| 寻常 | 113.07 | 109.45（-3.20%） | 114.77（+1.50%） | 115.53（+2.18%） | 没剔除（全部计入） |
| 艰险 | 102.83 | 103.56（+0.71%） | 104.59（+1.72%） | 102.59（-0.23%） | 没剔除（全部计入） |
| 九死 | 102.22 | 101.99（-0.22%） | 103.32（+1.07%） | 100.33（-1.84%） | 没剔除（全部计入） |
| 炼狱 | 100.74 | 103.03（+2.27%） | 100.36（-0.38%） | 97.52（-3.20%） | 没剔除（全部计入） |
| 证道 | 99.24 | 98.96（-0.28%） | 99.16（-0.08%） | 99.11（-0.13%） | 没剔除（全部计入） |

统计量（每难度样本数 `n = 3` 个固定种子，全部计入，无剔除）：
- 寻常：均值 `113.25`（较解析 `+0.16%`）、中位数 `114.77`、最小～最大 `109.45～115.53`、标准差 `3.31`
- 艰险：均值 `103.58`（较解析 `+0.73%`）、中位数 `103.56`、最小～最大 `102.59～104.59`、标准差 `1.00`
- 九死：均值 `101.88`（较解析 `-0.33%`）、中位数 `101.99`、最小～最大 `100.33～103.32`、标准差 `1.50`
- 炼狱：均值 `100.30`（较解析 `-0.43%`）、中位数 `100.36`、最小～最大 `97.52～103.03`、标准差 `2.76`
- 证道：均值 `99.08`（较解析 `-0.16%`）、中位数 `99.11`、最小～最大 `98.96～99.16`、标准差 `0.10`

补充（仅通用掉落解析口径）：五档单调递减无倒挂；寻常／艰险 `+0%` 在 27F／28F／30F 王者与 26～27F 野外均不慢于 v0.8，`+100%` 变慢均 `< 10%`；完整 28F 整趟（含 47 件随机头目招牌与首领 2C 稀有款）90～110 场验证归 C3 合入后闭环。

## 交接板

- 下一步：C1（`luiluu/t830`）＋C2（`luiluu/t833`）合入后，可开 C3（招牌新区间、72 件稀有款＋`A4521`、D466 绝世与 `A4483` 146 敌群名单，并打开 `PRD_FINE_GEAR_V10`）。
- 用户试玩说明：启封档通用装备掉落部位更均衡，原版仅限极少数首领产出的稀有装备不再混入通用池，D482 指定的 11 种无其他来源材料恢复托底。
- 需要用户决定：无（D482 已由 Kyo 12-22 拍板）。

## 进度账

- 启封掉率重设计 v1.0：卡 2／5 完成（叠加 D482 11 样恢复托底）。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/tianqi_drop.gd` `XTianqiDrop.POOL_AND_SLOT_V10`、`XTianqiDrop.ITEM_FLOOR_KEEP_V10`（含 `tianqi_gear.gd` 删栏重抽与 `drop_table.json` `v10.generic`／`item_floor_keep_ids`） | 通用池仅排除低档稀有坐骑、按件数均匀抽取（武器过多/部分栏位偏少）、五档同不朽占比、删栏防具走招牌托底后重抽；C1 将 32 种极低概率材料全部取消托底 | 通用池按非必掉概率精准移出 132 件稀有件，改为 10 栏部位均衡＋两步防重复，26～30F 按五档与副本四档插值不朽占比，删栏防具按阈值截断堵漏；D482 11 种无其他来源材料白名单恢复托底 | 掉率重设计 v1.0（D464～D467）卡 2 与 D482 | `XTianqiDrop.POOL_AND_SLOT_V10 = false`＋`XTianqiDrop.ITEM_FLOOR_KEEP_V10 = false` 逐行回到 C1；`XTianqiDrop.REDESIGN_V10 = false` 整体回退 v0.8 | 小A（T833） | 保留 |

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiDrop.keeps_row` | 13 处（`git grep -nE 'XTianqiDrop\.keeps_row[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 13 处逐处结论：生产调用 3 处（`battle_logic.gd` 2 处、`map_transfer.gd` 1 处）已同步传入 `raw` 过滤删栏低率防具；其余 10 处为测试调用，新增可选参 `raw := -1.0` 默认值兼容旧调用，不改坏。 |
| `XTianqiDrop.fine_row` | 7 处（`git grep -nE 'XTianqiDrop\.fine_row[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 7 处逐处结论：生产调用 2 处（`battle_logic.gd`）已传入物品 `id` 使 D482 白名单跳过精细取整；测试 5 处均正常（可选参 `id := -1` 兼容不传调用）。 |
| `XTianqiDrop.low_item` | 2 处外部调用＋内部 2 处（`git grep -nE 'XTianqiDrop\.low_item[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 2 处逐处结论：仅 `xiyou_t830_c2_pool.gd` 与 `tianqi_drop.gd` 内部 `signature_base`/`fine_row` 调用，新增可选参 `id := -1` 兼容旧签名，已由专项核验。 |
| `XTianqiDrop.signature_base` | 26 处（`git grep -nE 'XTianqiDrop\.signature_base[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 26 处逐处结论：生产 2 处（`battle_logic.gd`、`map_transfer.gd`）均受启封招牌守卫保护，新增删栏堵漏与 D482 白名单透传；测试 24 处全部通过（`xiyou_t830_c1_base`/`c2_pool`/`tianqi_drop`）。 |
| `XTianqiDrop.roll_grade` | 19 处（`git grep -nE '[^[:alnum:]_]roll_grade[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 19 处逐处结论：生产 1 处（`tianqi_drop.gd` `roll()`）已传 `s`；其余 18 处测试不传 `s` 时回退 `XState.current`，开关关着回旧权重，全部通过。 |
| `XTianqiDrop.pick` | 2 处生产调用（`tianqi_drop.gd` `roll()` 守层与普通）＋测试（`git grep -nE 'XTianqiDrop\.pick[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 2 处逐处结论：`roll()` 在 C2 开时传独立随机数 `r_slot`；旧测试不传 `r_slot` 时默认 `-1.0` 走确定性子区间拆分，兼容既有 6 参调用，全部通过。 |
| `XTianqiDrop.pool` | 14 处（`git grep -nE 'XTianqiDrop\.pool[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 14 处逐处结论：内部 `slot_candidates`/`pick` 与测试调用，C2 开时走 `_pool_v10` 按 `RARE_KEEP` 分桶缓存、关时回 `_pool`/`_pool_common`，切换零残留。 |
| `XTianqiDrop.drop_diff_mult` | 9 处（`git grep -nE 'XTianqiDrop\.drop_diff_mult[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 9 处逐处结论：生产调用（`tianqi_drop.gd` 内部 `row_mults`/`table_rate`/`pieces`）与测试 9 处不变，补上 `s == null` 防空后对空入参安全返回 `1.0`。 |
| `XTianqiGear.reroll_pool`／`reroll_drops` | 5 处＋6 处（`git grep -nE 'XTianqiGear\.reroll_(pool|drops)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 11 处逐处结论：生产 1 处（`battle_logic.gd:4705`）＋测试 10 处；`reroll_pool` 改调 `is_pool_rare()` 与通用池一致，`reroll_drops` 仅在 `d.has("raw")` 且 `< reroll_cut_raw()` 时过滤，不传 `raw` 与旧测试 100% 兼容，西游档受 `on()` 守卫零改动。 |
| `XBattleLogic.drop_chances`／`XMapTransfer.drops` | 战斗与图鉴预览入口（`battle_logic.gd`、`map_transfer.gd`） | 调用方 2 处逐处结论：仅在启封守卫内向 `keeps_row`/`fine_row` 追加 `raw`/`id` 参数，返回值结构不变，西游档逐行零差异。 |

## 待交叉核查

- 改动核心文件：`modes/xiyou/core/tianqi_drop.gd`、`modes/xiyou/core/tianqi_gear.gd`、`modes/xiyou/battle/battle_logic.gd`、`modes/xiyou/core/map_transfer.gd`、`modes/xiyou/tianqi_data/drop_table.json`；工具：`03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`、`测试天启篇数据校验.py`；测试：`tests/xiyou_t830_c2_pool.gd`（新）、`tests/xiyou_t830_c1_base.gd`、`tests/xiyou_tianqi_drop.gd`。
- 请核查方重点看：`is_pool_rare` 严守 `< 0.002` 与 `best_non_sure_rate` 口径、`slot_candidates` 两步降权与先抽部位再 60% 能穿偏向顺序、删栏重抽两处防线、D482 11 种白名单走 C1 曲线且不伤其余 21 种、开关全关逐行回 C1 及西游档零改动。

## 本分支提交

- faf9ddd12 WIP: T833（T830-C2 通用池移出、10栏均衡、五档不朽占比、删栏堵漏 + D482 11样恢复0.5%托底）实现与专项检查点
- 本提交：T833 交付单 `luiluu_t833.md`
