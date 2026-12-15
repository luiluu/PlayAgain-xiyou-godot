# 交付：luiluu/t797

- 车道／工作者：T797 圣诞B 大厅红袜兑换合成／小A（Neon＋high，P8）
- 状态：可合并
- 依据：D353～D374；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md`；接口审 `协作交接/核查报告/圣诞_接口审_小o.md`（P1-1、P1-2、P1-9、P2-1、P2-5、§3.2、§3.5、§3.6、第五节、第六节 B 行）

## 变更记录草稿

## 2026-12-15 【小A·未经审查】T797 圣诞活动 B 卡：大厅叠加层、在线红袜、圣诞商店见面礼与两实例原子合成（dev.待定）

- 玩家可见：西游档在活动期进入方桌大厅（Map004）可见诡异圣诞树（12-20～01-02）／枯萎残树（01-03 起）、树旁预告（12-20～12-23）与圣诞老人（12-24～01-05）；12-24 起可领圣诞老人见面礼、在圣诞商店以热红酒兑换 12 件限购装备（含冬青棘环四选一），并在圣诞老人或残树处用圣冬麋鹿王＋圣诞老人的雪橇合成神话坐骑「圣冬雪夜灵影」；12-24 23:30～12-25 00:30 之间开着游戏（地图／战斗／菜单均计）记下资格并在回到地图空闲时补发「圣诞老人的红袜子」。天启篇零影响。
- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_shop.gd`（`XXmasShop`）：实现圣诞老人见面礼（12-24～01-02，仅西游档每档一次，从商店 50 级清单随机 1 件＋热红酒，写入同一份限购与历史账使该件在商店即算已购，抽到冬青棘环时先锁待领条目再四选一防取消重掷）、12 件圣诞商店限购兑换（成交重验活动阶段与库存，冬青棘环四选一取消零扣酒，先造物成功再扣酒记账）、红袜子发放接口，以及两实例原子合成「圣冬雪夜灵影」（严格按具体实例引用 `is_same` 校验背包内 8213＋8214，绝不按底号随手扣第一件；默认锁定保护；全新掷 3 条不重复随机混沌神话词缀且零继承父坐骑词缀／镶嵌／礼物雨／冬王威压；造物失败、第二件消耗失败或产物入包失败时全量回滚已扣父件，账本与成就仅在成功后提交）。预留 `XXmasGear`、`XXmasAchievements` 动态发现接口，未合入时提供安全兜底实例化与 `PushDct`／卖价 0／默认锁定加固。
- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_clock.gd`（`XXmasClock`）：挂在 `XMapScene` 下且设为 `PROCESS_MODE_ALWAYS`，把在线资格取样与地图空闲落奖严格拆开。在地图、长战斗（`chars` 禁用）、主菜单或子页期间均照常按窗口 `[2026-12-24 23:30, 2026-12-25 00:30)` 对当前活跃西游档取样记账；回到地图空闲后不重判窗口立即补发红袜子（跨过 00:30 不漏领），发放失败保留资格可重试、成功后置已领绝不重送；切档重置会话挂钩防串档，停留在 Map004 期间跨过阶段边界时空闲自动触发 `refresh_xmas_lobby()`。
- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/map/xmas_lobby.gd`（`XXmasLobby`）：通过 `xmas_register_lobby()` 自动注册进 `XXmasRecords`（不改 `xdb.gd`），在 Map004 东侧开阔空地（`TREE_CELL=(21,15)`、`TREE_CELL_R=(22,15)`、`SANTA_CELL=(19,15)`、`NOTICE_CELL=(20,16)`，均远离异化中心 `(14,19)` 6 格圈，不改原图块与原 BGM）注入当期保留事件 `84～87`；提供诡异圣诞树／枯萎残树／树旁预告／圣诞老人四段对话交互与 D 卡 `XXmasTrial` 动态发现；贴图接口统一留至 `res://content/xiyou/img/christmas/`（`lobby_tree_alive.png`、`lobby_tree_stump.png`、`lobby_santa.png`、`lobby_notice.png`、`fx_snowflake.png`），正式美术到位前自动使用清晰的程序占位绘制与细雪氛围。
- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/map/map_scene.gd`：挂载常驻 `xmas_clock`、在 `load_map` 放行 `XXmasRecords.lobby_keep_event` 并初始化 `xmas_fx`、新增 `refresh_xmas_lobby()` 支持在图跨段仅重折圣诞事件与叠加层，并在 `run_event` 拦截 Map004 圣诞事件 `84～89`（先守西游档与大厅可见阶段，无须改动 `mv_script.gd`）。
- 新增 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xmas_lobby.gd`（及 `.tscn`）：60 项断言全面覆盖红袜子 23:29／23:30／00:29／00:30 边界、长战／主菜单跨 00:30 补发、发放失败重试与幂等、跨档与存档往返、大厅五阶段显隐与在图跨段自动刷新、见面礼占限购、冬青棘环四选一取消零扣酒、两实例原子合成与三类失败回滚、残树常驻合成及西游 ↔ 启封同进程零影响切换。

## 交接板

- 下一步：合并 T797 后，C 卡（`XXmasGear`）、D 卡（`XXmasTrial`）、I 卡（`XXmasAchievements`）直接按约定静态接口自动联调；待美术正式出图放入 `03_再刷重制_Godot/01_Godot工程/content/xiyou/img/christmas/` 即可自动替换占位图；见面礼热红酒数（暂定 100）与商店 12 件热红酒定价（暂定 100／120／160／300）待数值终表落定后单处替换 `XXmasShop.WELCOME_WINE` 与 `XXmasShop.SHOP_ITEMS`；全部玩家可见对话与提示文案标为草稿，待统一文字审。
- 用户试玩说明：在西游档将系统时间（或测试时钟）调至 12-20～12-23 可在大厅东侧看到诡异圣诞树（占位）与树旁木牌预告；12-24～01-02 圣诞老人到场，可领见面礼、打开圣诞商店与合成坐骑；12-24 23:30～12-25 00:30 之间保持游戏开启（战斗／菜单均算）回到地图即可领红袜子；01-03～01-05 树枯萎留残树、圣诞老人仅开兑换与合成；01-06 起仅留残树常驻合成。
- 需要用户决定：无（热红酒见面礼与 12 件商店定价为暂定默认，待 Kyo 审经济终表时统一落定；本卡玩家可见文字为草稿，待小A 文字审）。

## 进度账

- 圣诞活动（西游档，天启篇零影响）：11% → 25%（B 卡大厅叠加层、在线红袜计时、见面礼与圣诞商店、两实例原子合成及 60 项专项验收全部完成）。

## 可优化（流程／工具／效率）

- 已做：`XXmasLobby` 通过 `XMapScene.run_event` 直接按保留事件号段 `84～89` 拦截并借 `XXmasRecords.AUTO_LOBBY_CLASSES` 自动注册，零改动 `xdb.gd` 与 `mv_script.gd`（回退：将 `XXmasLobby.ENABLED = false` 或 `XXmas.ENABLED = false` 即可彻底无痕关闭大厅与计时）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XMapScene.load_map` | 52 处（`git grep -nE '[^[:alnum:]_]load_map[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/' \| grep '\.gd:'`） | 调用方 52 处逐处结论：仅在 Map004 放行 `XXmasRecords.lobby_keep_event`（非西游档／活动前／关开关恒为 false），并在末尾调用 `_setup_xmas_fx()` 与 `xmas_clock.on_map_loaded(id)`；其余地图、天启篇存档、既有大厅事件与图块／BGM 零改动（`xiyou_map` 425/425、`xiyou_fest_lobby` 155/155、`xiyou_honghuang_monument` 76/76、`xiyou_tianqi_hall` 74/74、`xiyou_lobby_corruption` 358/358 全过）。 |
| `XMapScene.run_event` | 125 处（`git grep -nE '[^[:alnum:]_]run_event[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/' \| grep '\.gd:'`） | 调用方 125 处逐处结论：新增拦截入口 `XXmasLobby.intercepts(XState.current, map_id, e.event_id)` 仅在 `map_id == 4`、事件号 `84～89`、西游档且处于大厅可见阶段时命中；其余所有事件、地图与天启篇存档原样走原逻辑（`xiyou_event_compare` 14/14，7665 用例 0 回归）。 |

## 验证

### 本机验证（前台单跑，全部带 `--audio-driver Dummy`）

- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1459 个 `.gd`，0 个问题
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：116 个脚本，1284 个函数都有（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：119 个天启篇脚本没有未注明的全局随机（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/切场景后调用扫描.py --check`：共 0 处（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：25/25 全部通过
- `xiyou_xmas_lobby`（本卡专项）：60/60 通过
- `xiyou_xmas_core`（A 卡底座回归）：50/50 通过
- `xiyou_fest_lobby`（卡行回归）：155/155 通过
- `xiyou_fest_reward`（卡行回归）：56/56 通过
- `xiyou_shop_stock`（卡行回归）：56/56 通过
- `xiyou_autosave`（卡行回归）：10/10 通过
- `xiyou_honghuang_monument`（大厅叠加层回归）：76/76 通过
- `xiyou_tianqi_hall`（天启篇大厅隔离回归）：74/74 通过
- `xiyou_pause_save`（自动存档与切后台回归）：46/46 通过
- `xiyou_map`（全地图通行对照，独立临时 HOME）：425/425 通过
- `xiyou_lobby_corruption`（大厅异化叠加回归）：358/358 通过
- `xiyou_tianqi_save`（天启篇存档回归）：82/82 通过
- `xiyou_event_compare`（事件对照回归）：14/14 通过（7665 用例 0 回归）

### 云端选测

- 没跑云端（按派单「测试只跑本机：卡行里列的场景＋你写的专项＋--affected，Godot 同时最多 2 个；全量云端由总装合批跑，不用等」；本机 `选测.py luiluu/t796` 命中 183 个地图关联场景，已覆盖全部卡行场景、本卡专项及高相关大厅／地图／事件对照核心场景，全量云端待总装合批统一跑）。

## 截图

以下 3 张大厅实机截图（均使用程序占位图，已提交进本分支 `00_项目管理/交付截图/luiluu_t797/`）：

- `00_项目管理/交付截图/luiluu_t797/xmas_lobby_pre_santa.png`：12-20 预告期（大厅东侧诡异圣诞树＋树旁木牌预告，零遮挡既有 NPC）
- `00_项目管理/交付截图/luiluu_t797/xmas_lobby_santa.png`：12-24 圣诞老人到达期（诡异圣诞树＋圣诞老人，木牌撤除）
- `00_项目管理/交付截图/luiluu_t797/xmas_lobby_ended_stump.png`：01-06 结束后（圣诞老人离场，仅留枯萎残树常驻合成）

## 本分支提交

- `a1addcb9d` T797 圣诞B：大厅叠加层、在线红袜、圣诞商店见面礼与两实例原子合成
