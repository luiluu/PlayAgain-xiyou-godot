# 交付：luiluu/t1015

- 车道／工作者：B 界面／cc（Sonnet 5.6＋medium，资源接线）
- 状态：可合并
- 核查：小A
- 云端：没跑云端。选测对 github/main 列出的场景远超 60 场（改了 `map_scene.gd`、`xdb.gd`），按公共规矩「超过 60 场留给合批」。

## 变更记录草稿

## 2026-12-31 【cc·天启篇·未经审查】四骑士行走图接进游戏，第 36 层决战路上站本线骑士（dev.待定）

- 四张原生换皮行走图（私密仓 04e3857c，逐字节一致）放 `content/tianqi/horsemen_walk/`，取图入口 `XTianqiHorsemenArt.walk_name(线)`；发行空壳返回空串，图随 `content/tianqi/*` 排除。
- 第 36 层：天外天平台中心站本线骑士，面朝楼梯、不走动；打赢撤掉、再进不出现，输了还在。大厅、35 层、开场天外天生存战都不放（Kyo 12-31）。台词、开战流程不变。
- 玩家可见：启封第 36 层能看到本线骑士站在路上。

## 盘点清单（基底 948f8a6a2，启封里四骑士作为地图小人出现的地方）

| 位置 | 改前 | 处理 |
| --- | --- | --- |
| 四条线大厅、跟随、关联房间 | 没有骑士小人 | 不加（Kyo：只放 36 层） |
| 开场三节（异兆、蔓延、天外裂生存战） | 只有文字和战斗图集。死亡线王座背影是台词里「看不清脸」，饥荒线吕茂只有台词，有意不露面 | 不加 |
| 35 层天启的影子 | 对话＋战斗 | 不加 |
| 36 层决战 | 对话＋战斗 | **本单新增小人** |
| 选线竖卡 | 立绘剪影（有意） | 不换 |
| 读档、队伍小图 | 只画我方队员，骑士不可入队 | 不涉及 |

所以没有「旧图换新图」的地方，也没有覆盖任何共用原图。

## 36 层位置与触发

- 地图：Map158（36 层「天外天」借图；34 层和开场生存战也借它）。**没有地图事件**，是按存档状态现摆的小人。
- 玩家传送落点 (7,33) 面朝上（`summit.json` floors.36.pos）；(7,31～34) 是楼梯，(5～9,26～30) 是平台；骑士在 (7,28) 面朝下（`floors.36.knight`）。
- 出现条件（`XTianqiSummit.knight_spot`）：启封档、选了线、在 Map158、变量 20 ≥ 36、本线骑士还没倒。
- 对话触发：大厅门 Map004 EV036 → `run_door` → `run_floor(36)`：换图 → arrive36 → 「要上吗」→ `run_final`（final_before → 开战 → final_win／final_lost）→ 回大厅。
- 首领就是本线骑士（`XTianqiHorsemen.prepare(线,"body")`），单独一位，不是四人同场。
- 不是事件：不参与碰撞和寻路。虚拟玩家与专项替身走 `run_floor` 不看地图节点。逃跑在这一战是禁止的（`start_battle` 第二个参数 false），只有赢和输。

## 实机截图

- `00_项目管理/交付截图/luiluu_t1015/36层_{war,death,famine,plague}.png`
- `00_项目管理/交付截图/luiluu_t1015/总览_四人四向_左停步_右迈步.png`（测试场景摆放，只看朝向和大小，游戏里大厅没有骑士）
- 私密仓分支 `luiluu/t1015-shots`：`协作交接/核查报告/T1015_实机/`

## 验证

- `xiyou_tianqi_horsemen_walk` 97/97（新增）
- `xiyou_tianqi_summit` 78/78、`xiyou_tianqi_horsemen_art` 202/202、`xiyou_tianqi_horsemen_battle` 155/155、`xiyou_t997_horsemen_layout` 119/119、`xiyou_tianqi_placeholder_battle_art` 67/67
- `xiyou_tianqi_war` 97/97、`death` 93/93、`famine` 96/96、`plague` 98/98、`xiyou_map` 425/425
- `语法检查.py` 0 问题；`发行空壳.py check` 167 脚本成员齐；`天启篇数据校验.py` summit 自检通过
- 没做：没出实际发行包验证（靠空壳和导出排除名单）；没在带窗口下走完整场 36 层战斗。
- 说明：开头几次直接起 Godot 没隔离 HOME，事后查开发存档目录当时没有文件被改动；之后改用临时 HOME。

## 交接板

- 下一步：合入后请 Kyo 看 36 层截图。
- 用户试玩说明：第 36 层能看到本线骑士。
- 需要用户决定：无

## 进度账

- 部分：美术资产——四骑士行走图接入。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDB.img_path` | 167 处（`git grep -n 'img_path(' -- '*.gd'`） | 只在 characters 分支里多问一次 `walk_path`，名字不以 `$Tianqi_Horsemen_` 开头立即返回空串，167 处行为不变 |
| `XMapScene.load_map` | 73 处（`git grep -n 'load_map(' -- '*.gd'`） | 末尾多调一次 `sync_tianqi_knight`，非启封 36 层直接返回，73 处不受影响 |
| `XTianqiSummit.run_floor` | 10 处（`git grep -n 'run_floor(' -- '*.gd'`） | 赢了之后多一次 `has_method` 判断再调用，替身没有该方法时不变，10 处不受影响 |

## 本分支提交

- 见分支头
