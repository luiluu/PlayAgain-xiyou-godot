# 交付：luiluu/t797

- 车道／工作者：T797 圣诞B 大厅红袜兑换合成／小A（Neon＋high，P8）
- 状态：可合并
- 依据：D353～D374；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md`；接口审 `协作交接/核查报告/圣诞_接口审_小o.md`（P1-1、P1-2、P1-9、P2-1、P2-5、§3.2、§3.5、§3.6、第五节、第六节 B 行）

## 变更记录草稿

## 2026-12-15 【小A·未经审查】T797 圣诞活动 B 卡：大厅叠加层、在线红袜、圣诞商店见面礼与两实例原子合成（dev.待定）

- 玩家可见：西游档在活动期进入方桌大厅（Map004）可见诡异圣诞树（12-20～01-02）／枯萎残树（01-03 起）、树旁预告（12-20～12-23）与圣诞老人（12-24～01-05）；12-24 起可领圣诞老人见面礼、在圣诞商店以热红酒兑换 12 件限购装备（含冬青棘环四选一），并在圣诞老人或残树处用圣冬麋鹿王＋圣诞老人的雪橇合成神话坐骑「圣冬雪夜灵影」；12-24 23:30～12-25 00:30 之间开着游戏（地图／战斗／菜单均计）记下资格并在回到地图空闲时补发「圣诞老人的红袜子」。天启篇零影响。
- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_shop.gd`（`XXmasShop`）：实现圣诞老人见面礼（12-24～01-02，仅西游档每档一次，从商店 50 级清单随机 1 件＋热红酒，写入同一份限购与历史账使该件在商店即算已购，抽到冬青棘环时先锁待领条目再四选一防取消重掷）、12 件圣诞商店限购兑换（成交重验活动阶段与库存，冬青棘环四选一取消零扣酒，先造物成功再扣酒记账）、红袜子发放接口，以及两实例原子合成「圣冬雪夜灵影」（严格按具体实例引用 `is_same` 校验背包内 8213＋8214，绝不按底号随手扣第一件；默认锁定保护；全新掷 3 条不重复随机混沌神话词缀且零继承父坐骑词缀／镶嵌／礼物雨／冬王威压；造物失败、第二件消耗失败或产物入包失败时全量回滚已扣父件，账本与成就仅在成功后提交）。预留 `XXmasGear`、`XXmasAchievements` 动态发现接口，未合入时提供安全兜底实例化与 `PushDct`／卖价 0／默认锁定加固。
- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_clock.gd`（`XXmasClock`）：挂在 `XMapScene` 下且设为 `PROCESS_MODE_ALWAYS`，把在线资格取样与地图空闲落奖严格拆开。在地图、长战斗（`chars` 禁用）、主菜单或子页期间均照常按窗口 `[2026-12-24 23:30, 2026-12-25 00:30)` 对当前活跃西游档取样记账；回到地图空闲后不重判窗口立即补发红袜子（跨过 00:30 不漏领），发放失败保留资格可重试、成功后置已领绝不重送；切档重置会话挂钩防串档，停留在 Map004 期间跨过阶段边界时空闲自动触发 `refresh_xmas_lobby()`。
- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/map/xmas_lobby.gd`（`XXmasLobby`）：通过 `xmas_register_lobby()` 自动注册进 `XXmasRecords`（不改 `xdb.gd`），在 Map004 东侧开阔空地（`TREE_CELL=(21,15)`、`TREE_CELL_R=(22,15)`、`SANTA_CELL=(20,15)`、`NOTICE_CELL=(20,16)`，均落四阶段大厅实心石板且远离异化中心 `(14,19)` 6 格圈，不改原图块与原 BGM）注入当期保留事件 `84～87`；提供诡异圣诞树／枯萎残树／树旁预告／圣诞老人四段对话交互与 D 卡 `XXmasTrial` 动态发现；贴图接口统一留至 `res://content/xiyou/img/christmas/`（`lobby_tree_alive.png`、`lobby_tree_stump.png`、`lobby_santa.png`、`lobby_notice.png`、`fx_snowflake.png`），正式美术到位前自动使用清晰的程序占位绘制与细雪氛围。
- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/map/map_scene.gd`：挂载常驻 `xmas_clock`、在 `load_map` 放行 `XXmasRecords.lobby_keep_event` 并初始化 `xmas_fx`、新增 `refresh_xmas_lobby()` 支持在图跨段仅重折圣诞事件与叠加层，并在 `run_event` 拦截 Map004 圣诞事件 `84～89`（先守西游档与大厅可见阶段，无须改动 `mv_script.gd`）。
- 新增 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xmas_lobby.gd`（及 `.tscn`）：95 项断言全面覆盖红袜子 23:29／23:30／00:29／00:30 边界、长战／主菜单跨 00:30 补发与按档安全持久化退出重进、发放失败重试与幂等、跨档与存档往返、大厅五阶段显隐与在图跨段自动刷新、四阶段大厅七图格罩与热切变身共存、见面礼占限购、冬青棘环四选一取消零扣酒、两实例原子合成与四类失败随机流回滚、收尾期老人仅兑换＋残树合成及西游 ↔ 启封同进程（含忙态切档）零影响切换。

## 交接板

- 下一步：合并 T797 后，C 卡（`XXmasGear`）、D 卡（`XXmasTrial`）、I 卡（`XXmasAchievements`）直接按约定静态接口自动联调；待美术正式出图放入 `03_再刷重制_Godot/01_Godot工程/content/xiyou/img/christmas/` 即可自动替换占位图；见面礼热红酒数（暂定 100）与商店 12 件热红酒定价（暂定 100／120／160／300）待数值终表落定后单处替换 `XXmasShop.WELCOME_WINE` 与 `XXmasShop.SHOP_ITEMS`；全部玩家可见对话与提示文案标为草稿，待统一文字审。
- 用户试玩说明：在西游档将系统时间（或测试时钟）调至 12-20～12-23 可在大厅东侧看到诡异圣诞树（占位）与树旁木牌预告；12-24～01-02 圣诞老人到场，可领见面礼、打开圣诞商店与合成坐骑；12-24 23:30～12-25 00:30 之间保持游戏开启（战斗／菜单均算）即按本档身份持久化资格，即使退出在窗口后重进本档回到地图也能领红袜子；01-03～01-05 树枯萎留残树（合成留在残树）、圣诞老人只留商店兑换和离开；01-06 起仅留残树常驻合成。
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
| `XSave.save`／`XSave.save_auto`／`XSave._load_data` | 405 处（`git grep -nE 'XSave\.(save\|save_auto\|load_slot\|load_auto)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/' \| grep '\.gd:'`） | 调用方 405 处逐处结论：仅在存盘成功后追加 `XXmasClock.after_save(XState.current)`（仅同步红袜标量到账本，不再存整份快照且绝不因存盘确认清除记录）、在 `_load_data` 末尾追加 `XXmasClock.after_load(XState.current)`（仅读取并严格校验档身份、布尔态、`qualified_at` 与安全范围正整数实例号 `1..2147483646` 标量，账本里其他字段一概不读；坏标量整行忽略并记 `WARNING`；合格且账本记已发、本档背包／穿戴／仓库无该实例号时走正常发袜子同一造物入口重新生成全新红袜并保留原实例号，补发抬分配器绝不越过 `2147483647`，已有同实例号不动）；非西游档／空档／无账本记录的档立即返回，零读写、零建 flags（`xiyou_save_cold_load` 27/27、`xiyou_tianqi_save` 82/82、`xiyou_xmas_lobby` 144/144、`xiyou_xmas_core` 56/56 全过）。 |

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

## R1 返修

依据小o 复核报告 `协作交接/核查报告/T797_复核.md`（P2 2 条、P3 2 条）、T796 R1（`luiluu/t796` `ed7797adc`）合并联调与 Kyo 四阶段大厅提醒，逐条返修并验完：

### 逐条对应

1. **P2-1（红袜资格按档安全持久化，不写战斗／菜单中间态）**：
   - `modes/xiyou/core/xmas_clock.gd`：新增按西游档不可变身份 `save_identity(s) = "xiyou:%d:%d" % [s.orb_seed, s.fixed_save_slot()]` 绑定的轻量账本 `xmas_stocking_v1.json`（存放于 `XSave.dir()`，走 `XSave.write_text_safely` 临时文件＋长度核对＋`.bak` 原子写盘与 `XSaveSeal.resolve/read`，绝不写 `save_<N>`／`save_auto`、绝不落战斗或菜单中间态，非西游档零读写）。
   - `sample()` 在窗口内（含桌面端、战斗中、菜单中、事件中）记下内存资格后立即写账本；`try_deliver()` 发奖成功后把 `delivered=true` 与 `instance_id` 同步落盘；若某次写盘瞬时失败，`sync_persistence(s)` 在后续心跳（即使已跨 00:30）自动补存重试。`stocking_eligible/delivered/pending` 只读合并内存 flags 与账本，读档当下即可见待领状态，绝不建空 flags。
   - 专项 `tests/xiyou_xmas_lobby.gd` 新增 `_test_stocking_reload_persistence_and_isolation()`：实测 23:29 存两独立西游档（slot 1／slot 2），slot 1 在菜单与战斗态下跨 23:30:01（并修改未保存金币／HP 模拟中间态、首次注入写盘失败验补存重试）后不存盘退出，清缓存于 00:31 窗外读回：另一档 slot 2 不发不建键；本档 slot 1 读档即待领、未写战斗／菜单中间态、进地图补发 1 件；不存盘再重进与存盘后再重进均只发一次、`vigil` 只触发一次。
2. **P2-2（灵影合成失败回滚随机流与掷词条状态）**：
   - `modes/xiyou/core/xmas_shop.gd`：新增 `_capture_roll_txn`／`_rollback_roll_txn`，把 `craft_spirit_mount`（以及 `buy`／`claim_welcome_gift`／`grant_stocking`）的造物掷词条、扣父件与入包收进同一事务边界；任一步失败完整恢复 `s.runtime_random_snapshot()`（含 scripted 流兜底、journal、error）、`s.rom`（Star_RomGetItems 预掷词缀池）、`s.next_gear_id`、`s.orb_state` 与 `XGear.roll_count`。
   - 专项 `tests/xiyou_xmas_lobby.gd` 补全四类失败（造物失败含内部推进随机流、第一件消耗失败、第二件消耗失败、入包失败）前后的 `equipment_random().snapshot()`、`s.rom`、`next_gear_id` 逐字节相等断言，并与零失败对照档比对重试合成的 `chaos_ids`、`params` 及合成后随机快照完全一致。
3. **P3-1（忙态保留同大厅换档滞留旧圣诞事件）**：
   - `modes/xiyou/core/xmas_clock.gd`：新增 `_pending_lobby_refresh` 与 `_flush_lobby_refresh()`，`_bind_state` 在忙态下只打待刷新标记、不再提前覆盖 `_last_lobby_phase`；回到空闲时刷新大厅并更新已显示阶段。`map_scene.gd` 与 `xmas_lobby.gd` 在移除旧圣诞事件与叠加层时同步 `remove_child` 再 `queue_free`，避免同帧残留。
   - 专项新增同场景忙态（`_menu_open=true`）下西游 → 启封 → 西游切换断言，确认解忙后旧圣诞事件与装饰立即清干净、换回西游立即恢复。
4. **P3-2（收尾期圣诞老人只留兑换和离开，合成留在残树）**：
   - `modes/xiyou/map/xmas_lobby.gd`：`_santa_menu` 改为 `if XXmasShop.craft_open(s) and not XXmas.in_grace(s):` 才挂合成项，收尾期（01-03～01-05）老人菜单只留「圣诞商店」和「离开」，对话提示合成请去旁边的枯萎残树。
   - 专项在 2027-01-03 实测老人对话菜单仅含兑换与离开（不含合成与提醒），并在同日残树对话完成灵影合成。
5. **合并 T796 R1（`luiluu/t796` `ed7797adc`）联调**：
   - 已 `git merge luiluu/t796`（合并提交 `73e3ea6d2`，零冲突），专项补测省略 `s` 调 `XXmasRecords.lobby_keep_event` 及 `clear_cache()` 退回活动前旧覆盖失效，`xiyou_xmas_core` 56/56 通过。
6. **四阶段大厅（T729／T743）适配与验证**：
   - 核查正式四阶七图格罩（`content/lobby/hall_stage4_backdrop.png` 等）：原 `SANTA_CELL=(19,15)` 在四阶底图仅 53.6% 实心（半悬深渊边），调整至 `SANTA_CELL=(20,15)` 后四格实心支撑率分别为 `TREE(21,15)=100%`、`TREE_R(22,15)=100%`、`SANTA(20,15)=99.5%`、`NOTICE(20,16)=95.3%`，前景层 `hall_stage4_foreground.png` 四格均为 0% 遮挡，均远离 `(14,19)` 6 格圈与 `VORTEX_CELLS`、留出 `x=23` 东侧通道，与四阶事件 208～210 零冲突。
   - `XXmasClock.is_idle_for_delivery` 增加 `map_host._s4_transform_running` 守卫，避免 9 秒四阶变身演出中途弹窗或重折叠加层。
   - 验证方式：`tests/xiyou_xmas_lobby.gd` 新增 `_test_stage4_lobby_coexistence()`，开启 `XRift.STAGE2/3/4`＋`rift4` 实测加载正式四阶七图格罩后的圣诞树／圣诞老人共存、逐像素检验四格实心支撑率 ≥ 90% 与零事件重格、实测四阶下与圣诞老人交互，并驱动 `play_stage4_transform()` 完成三阶→四阶热切变身确认变身后圣诞叠加层与事件完好；同时整套实跑 `xiyou_lobby_stage4_transform` 95/95 通过。

### R1 本机验证（合并 `luiluu/t796` 与四阶段适配后实跑，全带 `--audio-driver Dummy`、独立临时 HOME、单进程串行）

- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1459 个 `.gd`，0 个问题
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：116 个脚本，1284 个函数都有（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：119 个天启篇脚本没有未注明的全局随机（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/切场景后调用扫描.py --check`：共 0 处（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：25/25 全部通过
- `xiyou_xmas_lobby`：95/95 通过
- `xiyou_lobby_stage4_transform`：95/95 通过
- `xiyou_xmas_core`：56/56 通过
- `xiyou_fest_lobby`：155/155 通过
- `xiyou_fest_reward`：56/56 通过
- `xiyou_shop_stock`：56/56 通过
- `xiyou_autosave`：10/10 通过
- `xiyou_honghuang_monument`：76/76 通过
- `xiyou_tianqi_hall`：74/74 通过
- `xiyou_pause_save`：46/46 通过
- `xiyou_map`：425/425 通过
- `xiyou_lobby_corruption`：358/358 通过
- `xiyou_tianqi_save`：82/82 通过
- `xiyou_save_cold_load`：27/27 通过
- `xiyou_event_compare`／`b`／`c`／`d`：14/14、6/6、6/6、6/6 全部通过
- **`--affected` 说明**：`CHECK_JOBS=2 03_再刷重制_Godot/07_开发环境/检查.sh --affected ed7797adc` 命中 183 个地图关联场景与 `guards`，其中非 Godot 守卫（JSON／链接／开发编号、探针登记、天启篇存档登记、随机守卫、1459 脚本语法检查）全部通过；Godot 场景批次因本机跨工作树 4 槽争抢跑至 8/183 时耗时已近 30 分钟，按协调批复停掉本轮 183 场景 `--affected`（**`--affected` 183 场景本机未跑完**），改为本机串行跑完上述 18 个核心场景，全量选测留给总装合批云端。

## R2 返修

依据小o R1 复核报告 `协作交接/核查报告/T797_复核.md`（`fa5d5a5b`，退回 P2 1 条、P3 1 条），窄修红袜未存档冷读丢件与老人跨零点入收尾期合成重验，公共签名不变、天启篇零改动：

### 逐条对应

1. **P2-1（红袜发奖后未存档退出冷读恢复，物品与领讫一致、任何时点最多一件、不写战斗／菜单中间态）**：
   - `modes/xiyou/core/xmas_clock.gd`：按档账本 `xmas_stocking_v1.json` 增加 `saved` 标记与未落盘红袜快照 `item`；发奖成功后账本记为「已发待落盘」（`delivered=true, saved=false, item=<snapshot>`），不整档落盘战斗／菜单中间态。
   - 新增 `has_stocking(s)`（只读查背包 `s.gear`、角色已穿戴 `raw_equip_list()` 与大厅仓库 `s.warehouses`，绝不建 flags）、`after_load(s)` 与 `after_save(s)`，并在 `modes/xiyou/core/xsave.gd` 的 `save`、`save_auto` 与 `_load_data` 末尾分别挂接（非西游档／空档立即旁路）。
   - 冷读发奖前旧档时，`after_load(s)` 检测到账本为「已发待落盘」且本档尚无红袜即同步恢复这同一件红袜子与领讫／历史状态（维持 `saved=false` 至真正存档）；若未经 `XSave` 直接 `from_dict` 进图，`stocking_delivered(s)` 同样不把未落盘旧档误报为已领，`try_deliver` 兜底恢复同一件；任一位置已持有红袜子时直接判已领绝不补发第二件；手动或自动存档成功后 `after_save(s)` 将账本置 `saved=true` 并清快照。
   - `tests/xiyou_xmas_lobby.gd`：改掉原 420–425 行把丢件当通过的断言，补全「发奖→不存档退出→清缓存冷读旧档（未写菜单中间态、读档当下即恢复同一件红袜与领讫状态）→进大厅不重复发→再次不存档重进仍有且仅有一件→存盘与穿戴／自动存档再重进均不重发」全链路断言。
2. **P3-2（老人处合成在选中旧菜单项与最终成交两处重验当天可合成，残树收尾期照常可成交）**：
   - `modes/xiyou/map/xmas_lobby.gd`：新增 `_craft_open_for_source(s, is_santa)`（圣诞老人入口仅允许 `PHASE_SANTA` 12-24～01-02，跨入 01-03 收尾期或 01-06 即拒；枯萎残树入口在 `PHASE_GRACE` 与 `PHASE_ENDED` 照常放行）；在 `_santa_menu` 挂项与选中旧菜单 `"craft"` 项时、以及 `_craft_flow` 入口、选件后与点击「确认合成」最终成交前均按来源重验。
   - `tests/xiyou_xmas_lobby.gd`：新增 `_test_santa_craft_midnight_rollover()` 交互式跨零点回归（`XMessageBox.auto = false` 真实挂停对话框）：① 01-02 23:59:59 开老人主菜单→跨 01-03 00:00:01 点旧菜单「合成」即拒并刷新为收尾期菜单；② 01-02 23:59:59 停在老人「确认合成」弹窗→跨 01-03 00:00:01 点击确认即拒，两父件与装备随机流完好无损；③ 同档在 01-03 00:00:01 前往枯萎残树照常成交。

### R2 本机验证（并发上限 2，未跑 183 场景 `--affected`，留总装合批云端）

- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1459 个 `.gd`，0 个问题（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：116 个脚本，1284 个函数都有（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：119 个天启篇脚本没有未注明的全局随机（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/切场景后调用扫描.py --check`：共 0 处（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/并行测试.py --jobs 2 --full 03_再刷重制_Godot/07_开发环境/godot 03_再刷重制_Godot/01_Godot工程 xiyou_xmas_lobby xiyou_xmas_core xiyou_save_cold_load`：
  - `xiyou_xmas_lobby`：111/111 通过
  - `xiyou_xmas_core`：56/56 通过
  - `xiyou_save_cold_load`：27/27 通过
  - 日志：`03_再刷重制_Godot/04_验证/本地结果/并行测试/20261215_123833_eu4g8gip`

## R3 返修

依据小o R2 复核报告 `协作交接/核查报告/T797_复核.md`「R2 复核」节（`1b0d35f5`，P3-2 已通过，仅余 P2-1 两条）与 `T797_R2_probe` 夹具，窄修红袜账本（仅改动 `modes/xiyou/core/xmas_clock.gd` 与 `tests/xiyou_xmas_lobby.gd`，公共签名不变、天启篇零改动、不整档落盘战斗／菜单中间态）：

### 逐条对应

1. **P2-1①（去掉 `saved` 标记依赖，账本快照不因存盘确认清除，冷读按实例号幂等补回）**：
   - `modes/xiyou/core/xmas_clock.gd`：取消 `saved` 状态位与存盘清快照逻辑；`_persist_state` 与 `after_save` 写入／同步红袜记录时始终保留已校验通过的 `item` 快照，不再因手动存盘或自动存档确认而清除。
   - 新增 `_find_stocking_by_id(s, iid)`；`after_load(s)` 在任何西游档冷读时，若账本行校验合格且记为已发，而该档背包、穿戴与仓库均没有该实例号（或任意红袜）即按快照补回这同一件红袜与领讫状态；已有同实例号（或已持有红袜）则不动装备列表（按实例号幂等，一份档最多一件）。若账本先前写盘瞬时失败、随后冷读带袜自动档且账本完好，自动补写带快照记录以供旧固定手动档恢复。
   - 无论「只写自动档再冷读旧固定手动档」还是「另一档手动存盘删自动档后再冷读原固定手动档」，旧固定档均恢复同一实例号红袜且未写入战斗／菜单中间态。
2. **P2-1②（坏账本整行严格校验与安全降级，绝不污染读档或报脚本错误）**：
   - `modes/xiyou/core/xmas_clock.gd`：新增 `_is_int_value`、`_is_num_value`、`_valid_instance_id`、`_validate_stocking_snapshot` 与 `_validate_ledger_row`，在补发、改旗标或改装备列表之前先校验顶层 `version`/`entries`、整行字段（`eligible`/`delivered` 为布尔、`qualified_at` 为非负整数、`instance_id` 为合法实例号字符串、已发必带且匹配快照 `item`）以及快照装备逐项字段（`kind`/`base`/`id`/`etypeId`/`atypeId`/`instanceId`/`name`/`price`/`params` 8 项有限数字、`traits` 每项 `code`/`dataId`/`value`、`meta` 键值与 `PushDct`/`quality`/`ici`、`yep`/`affixIds`/`upgrades`/`equipment`、`augmentSlots`/`augmentSlotEnable`/`augmentSlotItems` 三件套逐项及长度一致、`XSave._valid_gear`）。
   - 任一字段不合格即在 `_ledger_entry` 整行忽略，通过 `_log_bad_row` 记一条 `push_warning` 日志（同键去重防刷屏），读档照常成功，不补发、不改旗标、不污染主存档、不改写原存档或坏账本文件、零 `SCRIPT ERROR`。
3. **并入 `T797_R2_probe` 24 条断言及额外加固断言**：
   - `tests/xiyou_xmas_lobby.gd`：新增 `_test_stocking_ledger_auto_order_and_corruption()`（26 条断言，完整覆盖原 `T797_R2_probe` 24 条断言及额外单项坏字段／写失败自愈场景），含「只写自动档再读旧固定档」「另一档手动存删自动档后再读旧固定档」两个次序、截断 JSON 与坏字段三种（`augmentSlots={}`、`params[0]={}`、`qualified_at={}` 及逐项单项破坏验证），总断言由 111 增至 137。

### R3 本机验证（Godot 并发上限 2）

- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1459 个 `.gd`，0 个问题（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：116 个脚本，1284 个函数都有（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：119 个天启篇脚本没有未注明的全局随机（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/切场景后调用扫描.py --check`：共 0 处（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/并行测试.py --jobs 2 --full 03_再刷重制_Godot/07_开发环境/godot 03_再刷重制_Godot/01_Godot工程 xiyou_xmas_lobby xiyou_xmas_core xiyou_save_cold_load xiyou_tianqi_save`：
  - `xiyou_xmas_lobby`：137/137 通过（坏账本用例确认记录 `WARNING` 日志、零 `SCRIPT ERROR`）
  - `xiyou_xmas_core`：56/56 通过
  - `xiyou_save_cold_load`：27/27 通过
  - `xiyou_tianqi_save`：82/82 通过
  - 日志：`03_再刷重制_Godot/04_验证/本地结果/并行测试/20261215_161110_v5vu_30_`

## R4 返修

依据小o R3 复核报告 `协作交接/核查报告/T797_复核.md`「R3 复核」节（`7c4e5ea9`，P2-1① 已通过，仅余 P2-1②）与 `04_验证/本地结果/T797_R3_复核/` 补充夹具，改为「不存也不读快照、走正常造物入口重新生成全新红袜＋仅严格校验少数标量」，仅改动 `modes/xiyou/core/xmas_shop.gd`、`modes/xiyou/core/xmas_clock.gd` 与 `tests/xiyou_xmas_lobby.gd`，公共签名不变、天启篇零改动：

### 逐条对应

1. **P2-1②（彻底取消装备快照复制与逐字段白名单校验，改为走正常造物入口重新生成）**：
   - `modes/xiyou/core/xmas_shop.gd`：抽出内部共用造物入包内核 `_create_and_add_stocking(s, forced_instance_id := "")`，`grant_stocking(s)`（公共签名不变）与冷读补发走同一条 `_build_gear_instance(s, "armor", XXmas.ARMOR_STOCKING, {"source": "xmas_stocking"})`（即 C 卡 `XXmasGear.create_gear`／模板定义）＋ `s.register_gear` 路径；指定已校验实例号后 `register_gear` 与 `XOrbs.layout` 会以相同 `orb_seed` 与实例号生成与原件逐字段完全一致的全新空白红袜。
   - `modes/xiyou/core/xmas_clock.gd`：删除整段 `_validate_stocking_snapshot`／`_valid_stocking_snapshot`，账本不再保存整份 `item` 快照（存了也不读），仅写入并只通过 `_extract_ledger_scalars` 提取 5 个标量（`save_id`、`eligible`、`delivered`、`qualified_at`、`instance_id`），账本内其他字段一概不读。
   - 新增严格标量校验：`_valid_save_identity` 校验档身份（`xiyou:<整数>:<非负整数>`，且行内 `save_id` 若存在须与目标档一致）、`_parse_instance_num` 严格要求已发 `instance_id` 为 `"xg:<正整数>"`（拒绝 0、负数、前导零、正号、非字符串与任意串）、`_is_int_value` 校验 `qualified_at` 为非负有限整数、`eligible`/`delivered` 为布尔且状态一致。任一标量或顶层结构不合格即整行忽略、经 `_warn_once` 记 `WARNING`、不补发、不写旗标、不改原槽与账本文件、零脚本错误。
   - 保持 R3 已通过的「按实例号幂等、旧固定档在自动档写入或被他档删除后均能补回、一份档任何时点最多一件、账本写失败后冷读自动档自愈补写标量」。
2. **并入 R3 补充夹具三种坏快照并强化回归断言**：
   - `tests/xiyou_xmas_lobby.gd`：并入 `requirements.actors={}`、`yep.elementAmplify=[]`、删 `atypeId`（以及 R2 的 `augmentSlots={}`＋`params[0]={}`）四组坏快照用例与造物入口共用校验；逐项断言冷读补发出的红袜与正常发放逐字段一致，另存主档 slot 5 并删除账本后冷读与正常存读档基线完全一致、无任何坏字段污染，`XDamage._sum_yep(null, "elementAmplify", 1, slot5_socks)` 返回 `0.0` 且 `actor(8).can_equip(...)` 为 `true`、全程零 `SCRIPT ERROR`；另覆盖 19 种坏标量与坏顶层结构（含 `qualified_at` 非整数／负值、`instance_id` 为 `0`/负数/前导零/整数/非法前缀、`save_id` 错型／错档等）全部忽略并记 `WARNING`，总断言由 137 增至 139。

### R4 本机验证（Godot 并发上限 2）

- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1459 个 `.gd`，0 个问题（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：116 个脚本，1284 个函数都有（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：119 个天启篇脚本没有未注明的全局随机（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/切场景后调用扫描.py --check`：共 0 处（退出码 0）
- `CHECK_GLOBAL_JOBS=2 python3 03_再刷重制_Godot/07_开发环境/并行测试.py --jobs 2 --full 03_再刷重制_Godot/07_开发环境/godot 03_再刷重制_Godot/01_Godot工程 xiyou_xmas_lobby xiyou_xmas_core xiyou_save_cold_load xiyou_tianqi_save`：
  - `xiyou_xmas_lobby`：139/139 通过（零 `ERROR`/`SCRIPT ERROR`，坏 JSON 与 19 项坏标量均记录 `WARNING: XXmasClock:`）
  - `xiyou_xmas_core`：56/56 通过
  - `xiyou_save_cold_load`：27/27 通过
  - `xiyou_tianqi_save`：82/82 通过
  - 日志：`03_再刷重制_Godot/04_验证/本地结果/并行测试/20261215_165755_06np597c`

## R5 返修

依据小o R4 复核报告 `协作交接/核查报告/T797_复核.md`「R4 复核」节（`3f43dc8f`），窄修红袜账本实例号安全范围与补发抬分配器上限保护，仅改动 `modes/xiyou/core/xmas_shop.gd`、`modes/xiyou/core/xmas_clock.gd` 与 `tests/xiyou_xmas_lobby.gd`，公共签名不变、天启篇零改动：

### 逐条对应

1. **账本实例号安全范围校验与补发抬分配器上限保护**：
   - `modes/xiyou/core/xmas_shop.gd`：新增 `MAX_NEXT_GEAR_ID := 2147483647`（`2^31 - 1`，远低于 64 位整数上限与 JSON 精确整数上限 `2^53 - 1`）与 `MAX_STOCKING_INSTANCE_NUM := MAX_NEXT_GEAR_ID - 1`（`2147483646`，为 `register_gear` 的 `next_gear_id = n + 1` 预留后继号）及内部校验 `_parse_safe_instance_num`（先限位数防 `int()` 溢出，再严格要求 `1 <= N <= MAX_STOCKING_INSTANCE_NUM` 且无前导零／正负号／空白）。
   - `modes/xiyou/core/xmas_clock.gd`：复用同源常量 `MAX_NEXT_GEAR_ID`／`MAX_INSTANCE_NUM`，`_parse_instance_num` 委派至 `XXmasShop._parse_safe_instance_num`；任何超出安全范围（上限+1、超大值如 `9223372036854775806`／`9223372036854775807`／超长数字串、0 与负数）的账本实例号均在补发与写旗标前按坏标量（`bad_row:delivered_bad_instance_id`）整行忽略并记 `WARNING`，不补发、不改旗标、不抬分配器、不改原槽与账本文件。
   - `modes/xiyou/core/xmas_shop.gd`：`_create_and_add_stocking(s, forced_instance_id)` 入口增加同源安全范围与上限保护——传入越界或负数 `forced_instance_id` 时直接拒绝返回 `{}`、零推进分配器；登记后同样校验 `s.next_gear_id` 绝不被补发抬过 `MAX_NEXT_GEAR_ID`。
2. **补齐边界回归用例**：
   - `tests/xiyou_xmas_lobby.gd`：在 `_test_stocking_ledger_auto_order_and_corruption()` 新增 5 项 `r5_instance_range.*` 断言，覆盖上限（`2147483646`）、上限+1（`2147483647`／`2147483648`）、超大值（`9223372036854775806`／`9223372036854775807`／`99999999999999999999`）、负数（`-1`／`-5`／`-9223372036854775808`）以及直调 `XXmasShop._create_and_add_stocking` 入口守卫；每类均断言另存 slot 5、删除账本、冷读后继续登记两件正常装备时实例号仍为正且严格递增（无负号溢出、无编号碰撞），总断言由 139 增至 144。

### R5 本机验证（Godot 并发上限 2）

- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1459 个 `.gd`，0 个问题（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：116 个脚本，1284 个函数都有（退出码 0）
- `CHECK_GLOBAL_JOBS=2 python3 03_再刷重制_Godot/07_开发环境/并行测试.py --jobs 2 --full 03_再刷重制_Godot/07_开发环境/godot 03_再刷重制_Godot/01_Godot工程 xiyou_xmas_lobby xiyou_save_cold_load`：
  - `xiyou_xmas_lobby`：144/144 通过（零 `ERROR`/`SCRIPT ERROR`，全部越界／超大值／负数用例均记录 `WARNING: XXmasClock:`）
  - `xiyou_save_cold_load`：27/27 通过
  - 日志：`03_再刷重制_Godot/04_验证/本地结果/并行测试/20261215_171440_63drg57f`

## 本分支提交

- `a1addcb9d` T797 圣诞B：大厅叠加层、在线红袜、圣诞商店见面礼与两实例原子合成
- `9665590f1` T797 交付单：圣诞B 大厅红袜兑换合成
- `73e3ea6d2` Merge branch 'luiluu/t796' into luiluu/t797
- `8728d6f6a` T797 R1 返修：红袜按档轻量账本持久化、灵影合成随机流事务回滚、忙态切档待刷新、收尾期老人菜单收口与四阶段大厅适配
- `b6d645323` T797 交付单：追加 R1 返修、T796 联调、四阶段大厅适配与本机验证
- `65b52b0bd` T797 R2 返修：红袜已发待落盘冷读恢复与老人合成跨零点收尾期重验
- `61cd5f594` T797 交付单：追加 R2 返修与本机验证
- `0325459cb` T797 R3 返修：红袜账本保留快照按实例号幂等冷读补回与坏账本整行严格校验
- `4c7d9b79e` T797 交付单：追加 R3 返修与本机验证
- `712f59b0a` T797 R4 返修：红袜补发改为走正常造物入口重新生成与账本纯标量严格校验
- `fd469bdca` T797 交付单：追加 R4 返修与本机验证
- `c0f7efd10` T797 R5 返修：红袜账本实例号安全范围校验与补发分配器上限保护
