# 交付：luiluu/t830

- 车道／工作者：T830-C1 启封掉率概率底座／cc（Opus 5.5＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-17 【cc·未经审查】T830-C1 启封掉率概率底座（掉率重设计 v1.0 卡 1，D464～D467）（dev.待定）

- 只对启封档。新增 `drop_table.json` 的 `v10` 段与总开关 `XTianqiDrop.REDESIGN_V10`、分项开关 `BASE_CURVE_V10`（默认开）：
  - 装备的全队加成改新曲线（k＝155、有效加成封顶 95%，最高 1.95 倍）；材料和道具照旧走旧曲线（k＝200）。
  - 难度掉落倍率 `v10.diff_mult`（1／1.1／1.18／1.26／1.35）和金钱的 `scaling.reward` 脱钩，金钱照旧。
  - `XBattleLogic.drop_chances` 改按行取倍率（`XTianqiDrop.row_mults／row_mult`）：材料、道具行用旧倍率，装备行用新倍率；荒年减掉率照旧乘在外面，再夹 1。招牌关着的老路（`table_rate`）也按行分。
  - 原表概率 ≤0.05% 的 249 行材料不再垫到 0.5%，按原表 × 0.2 掷。
  - `prd_step` 加精细取整（`fine`，0.001% 步子；再低一百倍的直接不取整，免得取整误差超过 1%）。目前只给上面 249 行用；装备行的精细取整由 `PRD_FINE_GEAR_V10` 管，**先关着**（见下）。
  - 通用掉落件数改乘新的装备倍率；`XMapTransfer.drops`（图鉴、传送预览）同步按行取倍率。
  - 七印（O-423 不动）、号卷、高阶元素转换书仍调 `party_mult`，跟着用新曲线；破印兵器（C4 的范围）没动，仍乘旧难度倍率，只是全队加成变低。
- `天启篇数据校验.py` 认 `v10` 段（键白名单、k 与封顶、五档难度不倒挂、托底分界、步子），带 8 条反例。
- 西游档零改动：所有新逻辑都在 `XTianqi.active` 守卫后面。
- 玩家可见：启封档后期刷装备时，掉率加成堆得很高或难度很高带来的额外掉率收窄了；几种极稀有的材料更难掉了。
- 验证：见下「验证」。
- 未完成／已知问题：见下「中间状态」「没核」。

## 中间状态（只合 C1、C2～C5 还没合时）

- **装备没有一行比现在容易**：全部 2,028 只敌人的装备行 × 五档 × 六种加成（0／75／100／133／206／300%）逐行比，没有一行变高；寻常、艰险零加成逐行持平；五档不倒挂。
- **装备会比现在难**：加成和难度的放大都收窄了，而让节奏回到约 100 场的部分（C2 通用池与不朽占比、C3 招牌新区间）还没上。只合 C1 时九死以上、或有加成时，刷装备会明显变慢（例：证道典型队全队件数 2.91→2.08 件／场）。这是方案的中间态，不是矛盾；若担心空窗期，可以先把 `BASE_CURVE_V10` 关掉，等 C2/C3 一起开。
- **`PRD_FINE_GEAR_V10` 先关着**，理由：现在装备招牌行按 0.1% 取整，不少行的零头被舍掉了；改精细取整后实际掉率回到面板值，就会比现在略容易（专项实算：打开时有变容易的行，最多高几个百分点）。这违反「只开 C1 不能让装备更容易」，所以留给 C3 和招牌新区间、硬顶一起开（C3 改成 `true` 即可，专项 `gear_fine_would_ease` 会提醒去改断言）。
- 249 行材料：概率比现在低 0.2÷0.5% 到上千倍不等（原表 1e-9～0.05%），这是方案定的（取消托底）。其中几样**只**靠这些行来（神秘小册子 1766～1770、几张形象卡片 736～743／747、飞艇改造包 661、无名道具 2854／2878），取消托底后基本拿不到了；肝帝积分券、人道意志碎片、神文、舍利在别处另有高概率来源。请设计方确认这几样是不是要另给来源。
- 图鉴、传送预览按 0.001% 显示，原表 1e-9 这类行显示 0%（西游档本来也是这样）。

## 验证

- **改动前后整表逐字节比对**（临时导出脚本，用完已删）：同一导出分别在 main（aa4bc9a87）旧代码、新代码关掉 `REDESIGN_V10`、新代码默认开三种情况下跑，导出全部敌人掉落行（启封五档 × 六种加成、招牌关着的老路、图鉴预览、件数／七印／号卷／金钱）和西游档三难度 × 有无寻宝猎人：
  - 关掉开关后 92 份导出和旧代码**逐字节相同**；
  - 西游档开着也和旧代码逐字节相同（49,488 行掉落＋图鉴）；
  - 开着时材料只有那 249 行变，其余 2,110 行（加上同一敌人重复行共 2,330 行／份）逐字节相同；装备行没有一行变高；金钱一个数没变。
- 新专项 `xiyou_t830_c1_base`（71 条）：新曲线、五档倍率、金钱不跟着变；全部掉落行 × 五档 × 六种加成对照另写一遍的旧式子（2,110 行误差 <1e-9、249 行只少托底、装备不变容易、零加成低难持平、不倒挂）；真实入口 `drop_chances` 开／关／荒年／招牌关着；图鉴与实战同数；精细取整三档场数（666／500／400，误差 <1%）与加成递减；七印、号卷、件数只降不升；两个开关各自回退全表、来回切无残留；西游档开关怎么拨都不变且合原版式子。
- 旧专项分开关两套数：`xiyou_tianqi_drop`（曲线、件数难度）、`xiyou_tianqi_qiyin_endgame`（七印递减）。
- 本机（占槽，最多 2 个 Godot）：`xiyou_t830_c1_base`、`xiyou_tianqi_drop`、`xiyou_tianqi_medal_sure`、`xiyou_tianqi_qiyin_endgame`、`xiyou_tianqi_trumpet`、`xiyou_t762_suit_end`、`xiyou_tianqi_no_diff_passive`、`xiyou_tianqi_suit_fixed`、`xiyou_tianqi_battle_seed`、`xiyou_tianqi_money`、`xiyou_xmas_rewards`、`xiyou_tianqi_save`、`xiyou_tianqi_random`、`xiyou_determinism` 全过。
- 云端选测（`选测.py main` 的 471 个场景，16 片）全过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49980100449 （提交 4b9ccea60）。没跑全量。
- `天启篇数据校验.py` 通过；`测试天启篇数据校验.py` 233 条过；`语法检查.py` 0 问题；`发行空壳.py check` 通过（登记 `row_mult`、`row_mults`）；`工具回归.py` 全过；`交付自检.py` 退出 0。交付单按合并工具要求叫 `luiluu_t830.md`（派单写的 `luiluu_t830_c1.md` 合并工具不认）。

## 没核

- 典型队 28 层整趟场数、五档 90～110 场：要 C2、C3 合入后才成立，C1 单独不测。
- 精细取整只核了平均场数，没实掷大样本。
- 那几样只靠 ≤0.05% 行来的道具在启封里还有没有别的入口（商店、事件）没逐个查。

## 交接板

- 下一步：T830-C2（通用池与不朽占比）、C3（招牌新区间，打开 `PRD_FINE_GEAR_V10`）、C4（破印改用 `drop_diff_mult` 前要先脱钩）可以接着开。
- 用户试玩说明：启封档掉率加成和高难度带来的额外装备掉率收窄（C2/C3 合入前刷装备会变慢）。
- 需要用户决定：只靠极低概率行来的几样道具（神秘小册子、几张形象卡片、飞艇改造包）取消托底后基本拿不到，要不要另给来源（设计方定，按默认先照方案取消）。

## 进度账

- 启封掉率重设计 v1.0：卡 1／5 完成。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/tianqi_drop.gd` `XTianqiDrop.REDESIGN_V10`／`BASE_CURVE_V10`（`battle_logic.drop_chances`、`map_transfer.drops` 按行取倍率） | 启封掉落 v0.8：全队加成 k＝200 不封顶、难度倍率与金钱共用、整只怪一个倍率、极低概率材料垫到 0.5%、递增概率按 0.1% 取整 | 装备走 k＝155 封顶 95% 与独立难度掉落倍率，材料照旧；≤0.05% 材料不托底；精细取整 | 掉率重设计 v1.0（D464～D467）卡 1 | `XTianqiDrop.REDESIGN_V10 = false`（五张卡一起回退）或 `BASE_CURVE_V10 = false`（只回退卡 1） | cc（T830-C1） | 保留 |

## 可优化（流程／工具／效率）

- 建议：`并行测试.py` 没有 `--affected`，派单写的「并行测试.py --affected」实际只能走 `选测.py main --list`（本单 471 个场景），本机 2 个 Godot 跑不完，只能上云。派单模板可改成「本机专项＋云端选测」。
- 踩到的坑（已解决、没进提交）：中途停掉一个会临时换回旧文件的比对脚本时，旧文件留在了暂存区，下一个检查点 `git commit` 把它们一起提交了；已从前一提交取回并 amend（分支没推过）。临时换文件的脚本应只碰工作区、用 `git restore --source=<固定提交>` 还原，不要 `git checkout HEAD`。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiDrop.effective` | 2 处（`git grep -nE '[^[:alnum:]_]effective[[:space:]]*\(' -- 'modes/xiyou/core/tianqi_drop.gd'`；`XTianqiMoney.effective` 是同名自有函数，不受影响） | 调用方 2 处逐处结论：`party_mult`／`row_mults` 内部，开关关着回旧式子（逐字节比对证实）。 |
| `XTianqiDrop.party_mult` | 9 处（`git grep -nE 'XTianqiDrop\.party_mult[[:space:]]*\(' -- '*.gd'`，含测试） | 调用方 9 处逐处结论：七印、号卷、转换书、破印、测试拿到新曲线，都只降不升（专项 `others_not_easier_*`）；西游档不调（`on()` 守卫）。`battle_logic`、`map_transfer` 改用 `row_mults`。 |
| `XTianqiDrop.table_rate` | 2 处（`git grep -nE 'table_rate[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：加了 `kind` 可选参（默认装备），`battle_logic` 招牌关着时按种类调；旧测试 `battle_table_rate` 仍过。 |
| `XTianqiDrop.prd_step`／`signature_chance`／`roll_signature` | `roll_signature` 约 30 处（多在测试）（`git grep -nE 'roll_signature[[:space:]]*\(' -- '*.gd'`） | 调用方约 30 处逐处结论：只加了默认 `false` 的 `fine` 参数，不传的行为不变；只有 `battle_logic._roll_drops` 按行传。 |
| `XTianqiDrop.signature_base` | 2 处生产调用（`battle_logic`、`map_transfer`）＋测试 | 调用方逐处结论：只有 kind 1 且原表 ≤0.05% 的行变（开关开着时），其余逐字节不变。 |
| `XTianqiDrop.difficulty_mult` | 不改，仍＝`scaling.reward`；件数改调新的 `drop_diff_mult`，破印仍调它 | 金钱、材料、破印照旧。 |

## 待交叉核查

- 改动核心文件：`battle/battle_logic.gd`（`drop_chances`、`_roll_drops`）、`core/tianqi_drop.gd`、`core/map_transfer.gd`、`tianqi_data/drop_table.json`；工具：`天启篇数据校验.py`、`发行空壳特例.json`；测试：`xiyou_t830_c1_base`（新）、`xiyou_tianqi_drop`、`xiyou_tianqi_qiyin_endgame`。
- 请核查方重点看：按行倍率在 `famine` 之后夹 1 的顺序、`PRD_FINE_GEAR_V10` 先关的取舍、249 行里只靠这些行来的道具。

## 本分支提交

- b34a630d2 WIP: 概率底座与专项初稿
- 3b1ff980d WIP: 数据校验认 v10 段、发行空壳登记
- 15a3255c8 WIP: 专项加成旋钮改用落档表
- 2b32563e5 专项：西游档原版式子只核 Enemies 表里的行
- 4b9ccea60 七印旧专项分开关两套数
