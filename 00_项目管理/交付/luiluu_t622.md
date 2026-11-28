# 交付：luiluu/t622

- 车道／工作者：T622 元素之王的赐福扩掉落范围＋888 保底；头顶也加保底（西游档）（cc，Opus＋medium，P8）
- 状态：可合并

## 依据与口径

- D302 Kyo 11-28 事项 111：「扩：所有未知存在图＋深渊连接的下一层都掉」「打满 888 只还没出必出一件（出了重算）」「头顶也加保底」。
- 改前已 `orchestration ask` 报清单，协调 11-28 回：第二层深渊按下面 8 张；174/175/184/211 单层深渊和 107 不算；未知存在图里全部敌群都算；头顶保底 33 场；头顶计数走 A（放进现有账本本档那条），赐福计数放存档 flags。

## 改前现状（查清的）

- 赐福：只认 `XYunshangOrders.UNKNOWN` 九张「深渊:未知存在」图，且只算名带【未知存在】的敌人，每只 1/888（`modes/xiyou/core/elemental_king.gd` 原 `battle_drops`）。
- 头顶 7940：只有 `XDemonCrown` 运行时掉落一个来源——Map162（未知存在·诸神线）、敌群 539～542、且须不朽通关（来源 57/59，`XYunshangOrders.immortal_clear`）；每场开战掷一次，胜利且 <3% 发一件（按场，不按只）。地图事件、公共事件、商店、敌人掉落表里都没有 7940（扫 generated/maps 与 CommonEvents、Enemies 确认）。保底只数＝1/0.03 取整＝**33 场**。
- 第二层深渊怎么找的：深渊图之间没有直接传送。楼层门事件按随机变量＋邀请函二选一进低层或高层（例 Map036：变量 106＝1 且开关 107 → 38，否则 37），两张都再传进同一张未知存在图；MapInfos 里高层正好是低层的子节点。按实际传送＋父子对出 8 对。

## 覆盖清单（验收 1）

专项 `xiyou_t622_pity` 逐图逐敌群开一场、在场敌人全倒，合格只数＝在场敌人数（日志 `COVER` 行原样）：

| 图号 | 图名 | 敌群（合格只数） |
| --- | --- | --- |
| 141 | 深渊:未知存在 | 413 414 415 416 577 578 579 580 581 582 661 767（各 1） |
| 152 | 深渊:未知存在 | 454 455 661 767（各 1） |
| 160 | 深渊:未知存在 | 470～474 661 767（各 1） |
| 161 | 深渊:未知存在 | 544～548 661 767（各 1） |
| 162 | 深渊:未知存在 | 539～542 661 767（各 1） |
| 176 | 深渊:未知存在 | 570～575 661 767（各 1） |
| 177 | 深渊:未知存在 | 584～589 661 767（各 1） |
| 210 | 深渊:未知存在 | 661 724～729 767（各 1） |
| 223 | 深渊:未知存在 | 647～659 661 767（各 1） |
| 38 | 深渊:无尽虚空（低层 37） | 150～153（各 1） |
| 51 | 深渊:星辰大海（低层 50） | 207～209（各 1） |
| 53 | 深渊:生命圣所（低层 52） | 213～215（各 1） |
| 57 | 深渊:悬空圣域（低层 56） | 227～230（各 1） |
| 59 | 深渊:诸神黄昏（低层 58） | 235～238 371（各 1） |
| 113 | 深渊:蚀之魔渊（低层 110） | 383～386 402 404 413～416 418（各 1） |
| 165 | 深渊:魔神之渊（低层 164） | 348 349（2 只） 350 351 |
| 168 | 深渊:蚀之魔渊1（低层 167） | 383～386 402 404 413～416 418（各 1） |

- 敌群来源：各图事件里的「战斗处理」＋它调用的公共事件（地图没有随机遇敌表）。159「深渊:未知存在1」没有地图文件，不算。
- 不合格（专项 `coverage.excluded_*`）：低层 37/50/52/56/58/110/164/167、单层深渊 174/175/184/211、旧魔王之渊 107、普通楼层 87。
- 未知存在图里的非【未知存在】敌群（413～416、661、767）按「全部敌人」一并算（协调定）。

## 改了什么

- `modes/xiyou/core/elemental_king.gd`
  - `SECOND_LAYER` 8 张；`is_drop_map`（未知存在图，或 EXPAND 时第二层深渊）；`is_drop_enemy`（EXPAND 时全部敌人，关掉回到只认【未知存在】）。
  - 保底：`PITY_COUNT = 888`，计数存 `s.flags["_elemKingPity"]`（只加键，旧档没有＝0）。`battle_drops` 只算不写：每只合格敌人先掷 1/888，没中计数＋1，到 888 必出；出了（含自然掉）归 0；结果放 logic 的 meta。`commit(logic, r)` 在胜利发奖时写进存档，一场只写一次；发到手的赐福件数和算出来的对不上（如幻化之战清空掉落）就只累加、不归 0。
  - 开关：`EXPAND`（false＝T472 原范围）、`PITY`（false＝不计不保底，已存的数不动）；原 `ENABLED` 照旧。
- `modes/xiyou/battle/battle_logic.gd` `grant`：发掉落之后加一行 `XElementalKing.commit(self, r)`；两处注释更新。
- `modes/xiyou/core/demon_crown.gd`
  - `PITY`（static var）、`PITY_COUNT = 33`、`PITY_KEY = "pity"`；`pity_on`（西游档且开关开）、`pity_of`。
  - `finish` 的账本 transaction 里：合格（eligible）、胜利、同一敌群地图（same）、这一行第一次结算时，没中 3% 计数＋1，到 33 必出（行上记 `pity: true`）；出了归 0。计数写在账本本档那条 `profiles[编号].pity`，和掷点、发货同一次写盘。
  - 不新开账本、不改旧结构（账本 version 仍 1，旧账本没 `pity` 键从 0 起）。
- 新增专项 `tests/xiyou_t622_pity`（＋.tscn、.gd.uid）。

## SL 口径（验收 4）

- 赐福：计数跟存档走。存 887 → 打出保底 → 读档：计数回到 887、赐福也不在了（赐福本身在存档里）；再打一次只得一件（`bless.sl_*`）。不另开存档外账本。
- 头顶：掉落本来就记在存档外账本（读旧档头顶照样在、同一遭遇序号重打不重掷）。计数如果放存档，读档后计数回退、头顶留着，就能 SL 反复刷保底，所以照协调定的 A 放进账本。专项：存 32 → 第 33 场保底 → 读旧档：头顶仍 1 件、计数仍 0；同一序号重打不计；下一场新战斗计 1（`crown.sl_*`）。
- T616 对上：保底那件存方桌仓库再存读，还在仓库里（`crown.deposit_kept`）；`WAREHOUSE_KEEP` 照开，`xiyou_warehouse_crown` 153/153 照过。

## 验收（卡上 4 条）

1. ✓ 掉落范围：9 张未知存在图全部敌人＋8 张第二层深渊全部敌人，逐图逐敌群清单见上（专项 `coverage.*`）。
2. ✓ 赐福保底：按只计、满 888 必出、出了（含自然掉）重算（`bless.count_add`、`pity_hit`、`pity_mid_troop`、`natural_resets`）；rewards／grant 再调不重计（`no_double_count`）；没发奖不计；存档读档不丢（`save_load_keeps`）；旧档从 0 起（`legacy_zero`）。
3. ✓ 头顶：现状见上（Map162、539～542、不朽通关、每场 3%）；保底 33 场，出了重算（`crown.count_32`、`pity_33`、`natural_resets`）；输了、非不朽来源、别的图不计（`loss_and_ineligible_skip`）；账本重读计数还在（`ledger_reload_keeps`）。
4. ✓ 西游档限定：启封档赐福不掉不计（`bless.tianqi_zero`）、头顶不计（`crown_qifeng.tianqi_no_pity`）；回退开关 `XElementalKing.EXPAND`、`XElementalKing.PITY`、`XDemonCrown.PITY` 都有专项设 false（`coverage.expand_off_*`、`bless.pity_off`、`crown.pity_off`）；SL 见上。

## 验证

- 本机专项（无头，`--audio-driver Dummy`；`XTestMode unlocked=false enabled=false` 见日志）：`xiyou_t622_pity` 192/192（新）、`xiyou_elemental_king` 1107/1107、`xiyou_demon_crown` 106/106、`xiyou_demon_crown_compact` 48/48、`xiyou_demon_crown_floor` 116/116、`xiyou_warehouse_crown` 153/153。
- `语法检查.py`：1290 个 .gd 0 问题；`发行空壳.py check` 退出码 0（89 个脚本 880 个函数，本单没动天启篇脚本）。
- 云端选测：通过，390 个场景 16 片（最长一片 13.9 分钟），基准 d4df54736e，提交 14d51418a7（之后只加交付单与 .gd.uid），https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46155100260（`gh run watch` 前台等完，conclusion success）。推产物时提示「上次 --补齐 时总装正在合并，没刷新参照」：本单没动转换产物和参照，不影响。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XElementalKing.battle_drops` | 1 处游戏代码＋测试（`git grep -n 'XElementalKing.battle_drops' -- '*.gd'`） | `battle_logic._elemental_king_drops` 一处，结果照旧缓存在 meta，只多写一个 `elem_king_pity` meta、不改存档；`xiyou_elemental_king` 里 8880 次统计直接调它、不经 grant，计数不写进存档，统计口径不变（1107/1107 照过）。 |
| `XElementalKing.is_unknown_abyss_map` | 游戏代码只有新的 `is_drop_map` 调它（`git grep -n 'is_unknown_abyss_map' -- '*.gd'`） | 函数本身没动，范围扩在 `is_drop_map` 里；`xiyou_elemental_king` 的识别断言照过。 |
| `XBattleLogic.grant` | 加一行 `XElementalKing.commit` | 只在有 `elem_king_pity` meta（西游档合格地图、开关开）时写一个 flags 键；其余战斗直接返回。 |
| `XDemonCrown.finish` | 1 处（battle_logic 结束战斗）＋测试 | 只在 eligible＋胜利＋same＋新行结算时多写账本 `pity`；原 3% 判定与成长不变（`xiyou_demon_crown*` 三个专项照过）。 |

## 变更记录草稿

## 2026-11-28 【cc·T622·未经审查】元素之王的赐福扩掉落范围＋888 只保底；头顶加 33 场保底（dev.待定）

- D302 Kyo 11-28 事项 111。西游档「元素之王的赐福」改成九张「深渊:未知存在」图的全部敌人＋八张第二层深渊（38、51、53、57、59、113、165、168）的全部敌人都按 1/888 掉；连续 888 只合格敌人没出必出一件，出了（含自然掉）重算，计数存在存档里（旧档从 0 起）。
- 头顶 7940（Map162 不朽未知战斗、每场 3%）加 33 场保底，出了重算；计数放在头顶现有的成长账本里（头顶本身也在账本里，防 SL 刷保底）。
- 启封档零改动；回退开关 `XElementalKing.EXPAND`、`XElementalKing.PITY`、`XDemonCrown.PITY`。专项 `xiyou_t622_pity`。
- 玩家可见：未知存在图里所有怪和第二层深渊的怪都会掉元素之王的赐福，打满 888 只必出；头顶打满 33 场必出。

## 交接板

- 下一步：无新增
- 用户试玩说明：西游档进未知存在或第二层深渊打怪，元素之王的赐福满 888 只必出；Map162 不朽未知战斗头顶满 33 场必出。
- 需要用户决定：无

## 进度账

- 无变化（玩家定制装备补充）

## 可优化（流程／工具／效率）

- 无

## 本分支提交

- 14d51418a T622 赐福扩范围＋888 保底、头顶 33 场保底、专项
- （本提交）T622 交付单＋专项 .gd.uid
