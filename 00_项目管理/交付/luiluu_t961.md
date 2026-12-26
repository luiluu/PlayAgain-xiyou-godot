# 交付：luiluu/t961

- 车道／工作者：T961 虚空、混沌、空间转换书掉得太勤／小A（gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·T961·未经审查】启封：虚空、混沌、空间高阶元素转换书改为炼狱／证道 10 层起首次击败守层者掉落（dev.待定）

- **玩家可见**：无（正式发行版不含启封，西游档零变动；启封档炼狱、证道难度下，虚空、混沌、空间元素转换书改为 10 层起首次击败守层者时每层判定一次、每次最多出一本、每本每档仍限一次，不再由 1～9 层守层者、重打、普通首领或深渊首领掉落；大厅改版向导与转换书物品说明同步更新，不写几率）。
- **核心改动**：
  - 全库来源排查（原版数据库 `Items/Skills/CommonEvents/Enemies/Troops/Map*.json` 与全部 `tianqi_data/*.json`、脚本）：确认 3103～3105 无怪物掉落、宝箱、商店、事件、兑换等任何其他产出途径，唯一产出入口为 `XTianqiElements.grant_higher_books`（`secret_books.json` 仅占格登记、`drop_fx.json` 仅稀有掉落特效分档、8 号当铺 `shop_goods` 仅上架 3101 水／3102 风）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/elements_table.json`：`conversion_books` 新增 `higher_drop` 配置段（`min_floor` 与按难度分列的 `chances`），代码全部读表不写死；`03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 与 `测试天启篇数据校验.py` 同步补齐规则校验与单测。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_elements.gd`：
    - 新增读表函数 `higher_drop_min_floor`、`higher_drop_chance` 与守层者判定 `higher_book_guardian_floor`（认 `XZhenqi.GUARDIANS` 与 `XZhenqi.STAND_IN_GUARDIANS`，正身与替身共用层号；排除大厅 Map 4 牢妲再挑战、34 层鸿钧、35/36 层影子与四骑士、`horseman` 敌群、真气/五条悟试炼、马老师切磋、普通首领与深渊首领）。
    - `grant_higher_books`／`roll_higher_books` 改为 10 层起首通守层者每层判一次，一次最多出一本、在尚未获得的书中均匀随机，去掉「空一次加 5%」且不乘全队掉率；随机沿用现有战斗钉住奖励子流 `logic.random.reward_for("elem_book")`，不串扰其他掉落且读档重打不能刷。
    - 存档分区 `flags.tianqi.elements` 改记 `book_floors`（替换不再使用的 `book_fails`），JSON 存读档后计数不丢不重；物品说明 `new_rec` 从表读起始层数改为「来源：炼狱／证道 10 层起首次击败守层者掉落（单档限 1 本）」。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_hall_text.gd`：更新改版向导对应条文，与新规则一致且不写几率；核查图鉴相关脚本（`enemy_book.gd`、`skin_book_page.gd`、`gear_search.gd`、`map_transfer.gd`、`guide.gd`、`guide_atlas.json`），图鉴无相关条文。
  - 更新旧断言（`tests/xiyou_tianqi_elements.gd`、`tests/xiyou_tianqi_save.gd`、`tests/xiyou_tianqi_hall.gd`），新增专项验收与千趟量数场景 `tests/xiyou_t961_higher_books.tscn`／`.gd`。
- **验证**：专项 `xiyou_t961_higher_books` 24/24；直接相关 5 场全过（`xiyou_tianqi_elements` 60/60、`xiyou_tianqi_save` 82/82、`xiyou_tianqi_hall` 74/74、`xiyou_tianqi_random` 80/80、`xiyou_determinism` 310/310）；`天启篇数据校验.py` 全过、`测试天启篇数据校验.py ElementEffectsRules` 4/4、`发行空壳.py check` 0、`测试随机守卫.py` 9/9、`语法检查.py` 0 问题、`工具回归.py` 27/27；没跑云端（派单明确不推云端、本机最多 1 个 Godot，选测 43 场留给合批）。
- 不出补丁。

## 交接板

- 下一步：T961 已交，待核查；分支从总装 1226f 的 `8e5c78258` 切出。
- 用户试玩说明：启封档炼狱／证道难度下，虚空、混沌、空间元素转换书改为 10 层起首次击败守层者时有概率掉落（每层判一次、一次最多一本、每本每档限一次），不再前几层三本出齐。
- 需要用户决定：无。

## 进度账

- 无（启封掉落数值与规则调整，不动西游重制进度账）。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiElements.grant_higher_books` | 1 处（`git grep -nE '[^[:alnum:]_]grant_higher_books[[:space:]]*\(' -- '*.gd'`，去掉定义） | 仅 `modes/xiyou/battle/battle_logic.gd:5213` 胜利结算调用，入参与返回类型 `Array` 不变；西游档第一行返回 `[]`，零影响 |
| `XTianqiElements.roll_higher_books` | 8 处（`git grep -nE '[^[:alnum:]_]roll_higher_books[[:space:]]*\(' -- '*.gd'`，去掉定义） | 生产仅 `tianqi_elements.gd:1178` 内部调用；其余 7 处均在 `tests/xiyou_tianqi_elements.gd` 且已同步适配新规则；新增第 4 参 `floor_no := 0` 带默认值 |
| `XTianqiElements.new_rec` | 1 处（`git grep -nE 'XTianqiElements\.new_rec[[:space:]]*\(' -- '*.gd'`） | 仅 `modes/xiyou/core/xdb.gd:213` 表外记录合成调用；仅更新 3103～3105 物品 note 中的来源说明行，结构与字段不变 |
| `XTianqiElements.fill` | 1 处（`git grep -nE 'XTianqiElements\.fill[[:space:]]*\(' -- '*.gd'`） | 仅 `modes/xiyou/core/tianqi_save.gd:266` 存档门面调用；将废弃的 `book_fails` 替换为 `book_floors`，`tests/xiyou_tianqi_save.gd` 已同步更新并通过 82/82 |

## 全队掉率取舍与 1000 趟量数对照（10～30 层共 21 位守层者）

### 不乘全队掉率的理由

1. **守住目标**：现行掉率体系（`BASE_CURVE_V10`）满掉率队 `XTianqiDrop.party_mult(s) = 1.95`（+95% 封顶）。若乘全队掉率，炼狱满掉率队平均会飙至约 1.84 本（三本齐 33.7%），直接超出证道 1.5 本目标；证道满掉率队会飙至约 2.43 本（三本齐 61.9%），均无法守住目标。若改按满掉率队反压基础率，则常规队炼狱仅约 0.55 本、证道仅约 0.83 本，同样偏离目标。
2. **口径一致**：启封内所有「守层者每层限一次」奖励（通用固定档、首胜神秘珠、首胜异源、进阶石）均不吃全队掉率，可避免玩家每打一位守层者前临时切掉率装。

### 1000 趟到 30 层实测结果（`tests/xiyou_t961_higher_books.tscn`，种子 `100000..100999`，全部计入无剔除）

| 组别 | 全队掉率倍率 | 趟数 | 平均本数 | 第一本中位层数（有出书趟次） | 三本齐比例 | 0/1/2/3 本分布 |
| --- | --- | --- | --- | --- | --- | --- |
| 改后 · 炼狱常规队 | 1.00× | 1000 | 1.060 | 17 层（680/1000 趟出书） | 9.3% | 320 / 393 / 194 / 93 |
| 改后 · 炼狱满掉率队 | 1.95× | 1000 | 1.060 | 17 层（680/1000 趟出书） | 9.3% | 320 / 393 / 194 / 93 |
| 改后 · 证道常规队 | 1.00× | 1000 | 1.502 | 16 层（817/1000 趟出书） | 21.2% | 183 / 344 / 261 / 212 |
| 改后 · 证道满掉率队 | 1.95× | 1000 | 1.502 | 16 层（817/1000 趟出书） | 21.2% | 183 / 344 / 261 / 212 |
| 改前对照 · 1～30 层守层者常规队 | 1.00× | 1000 | 3.000 | 3 层（三本齐中位 **7 层**） | 100.0% | 0 / 0 / 0 / 1000 |
| 改前对照 · 1～30 层守层者满掉率队 | 1.95× | 1000 | 3.000 | 2 层（三本齐中位 **5 层**） | 100.0% | 0 / 0 / 0 / 1000 |

## 玩家可见文字自审（小A 撰拟并自审）

| 位置 | 改前 | 改后 |
| --- | --- | --- |
| `modes/xiyou/core/tianqi_hall_text.gd:183` | `虚空、混沌、空间转换书只在\c[4]炼狱、证道\c[0]难度掉落。` | `虚空、混沌、空间转换书只在\c[4]炼狱、证道\c[0]难度10层起首次击败守层者时掉落（每本每个存档只掉一次）。` |
| `modes/xiyou/core/tianqi_elements.gd:973` | `来源：炼狱／证道难度掉落（单档限 1 本）` | `来源：炼狱／证道 10 层起首次击败守层者掉落（单档限 1 本）`（10 由表读取） |

## 验证

- 专项测试（本机单 Godot，带 `--audio-driver Dummy` 与 `占槽.py`）：
  - `xiyou_t961_higher_books`：24/24（0 SCRIPT ERROR）
- 直接相关场景（串行单 Godot，全部 0 SCRIPT ERROR）：
  - `xiyou_tianqi_elements`：60/60
  - `xiyou_tianqi_save`：82/82
  - `xiyou_tianqi_hall`：74/74
  - `xiyou_tianqi_random`：80/80
  - `xiyou_determinism`：310/310
- 静态与工具检查：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py ElementEffectsRules`：4/4 OK
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：161 个脚本，1763 个函数都有（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/测试随机守卫.py`：9/9 OK
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1774 个 `.gd`，0 个问题
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：27/27 全部通过
- 云端选测：没跑云端（派单要求只跑专项和直接相关几场、不推云端；相对 `8e5c78258` 选测 43 场，留给合批）。

## 本分支提交

- 6980e455a T961 启封高阶元素转换书（虚空／混沌／空间）改为炼狱／证道 10 层起首次击败守层者掉落
