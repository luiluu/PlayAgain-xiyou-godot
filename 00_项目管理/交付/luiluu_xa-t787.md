# 交付：luiluu/xa-t787

- 车道／工作者：T787（特殊遇敌怪「逃跑之灵」与掉落「一份反馈」，并入 T788 正式战斗图与图标）／小A（Gemini 4 Neon，P8）
- 状态：可合并
- 依据：Kyo 12-09 事项 160（含 12-09 修订：定名「逃跑之灵」、去称号、消息窗删去第二句、掉落「一份反馈」使用与卖出均得 250 金币、接入 T788 正式战斗图与反馈图标）；公共规矩 v1.8。

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T787 特殊遇敌怪「逃跑之灵」与掉落「一份反馈」（并入 T788 正式图）（dev.待定）

- 新增仅原版档生效的特殊遇敌怪「逃跑之灵」（表外号段：敌人 9601、敌群 9601、演出普攻 19651、掉落道具 3511「一份反馈」），并合入 T788 正式美术资源（战斗图 `Codex_FleeSpirit.png` 81×103、图标 `one_feedback.png` 32×32），启封档零改动，原版档其他常规战斗零改动；提供回退开关 `XFleeSpirit.ENABLED`（`false` 关闭遇敌与战斗钩子，已入手的「一份反馈」仍保留可读／可用／可卖以兼容老存档）。
- 查重结果：`git log github/main --oneline | grep -iE '逃跑之灵|T787'`（及旧名查重）均无重复实现。

### 出现区域、玩家走法与遇敌概率（供 cc 复核定案）

- **玩家可见地名（照游戏原样）**：`20层 喜乐天`（对应 `Map116`，地图 `displayName` 与「地图传送」列表名均为 `20层 喜乐天`）。
- **玩家怎么走到那里**：
  1. 击败 19 层「十九层:天空圣殿」守层者后，神魔之塔当前层数到达 20；
  2. 在「方桌大厅」（`Map004`）最上方坐标 `(14, 4)` 的神魔之塔传送门选择「进入该层」，即可进入 `20层 喜乐天`；
  3. 首次进入自动解锁传送点，后续随时可打开「地图传送」直接传到 `20层 喜乐天`；此外从「食人魔的晚宴」「深渊:魔王之渊」「深渊:魔神之渊」「深渊:未知存在」及「神魔战场」退出时也会回到该图。
- **选图理由**：20 层是中后期进入天界层的门户，图内集中了求道者（破枷锁）、五大传承人、强化研究员、剑道争锋及多个副本／神魔战场出入口，属于中后期玩家高频往返、常规刷怪且不卡任何主线节点的开放地图；且不改动原版 `Map116` 的 `encounterList` 与地图怪物预览，只在随机遇敌触发时低概率替换。
- **遇敌概率与唯一性**：当前设为随机遇敌时 `5%` 概率触发（`XFleeSpirit.ENCOUNTER_CHANCE = 0.05`，走独立随机源，不消耗原版 `world_random()` 遇敌序列）；每个存档仅遇一次，**它逃跑那一刻**才记入 `XState.flags["_fleeSpiritSeen"] = true`（cc 核查口径：玩家自己在战斗里逃跑、没等它先跑不算遇过，之后还能再遇到）。老存档缺该键时默认未遇，读档正常。

### 玩家可见文字汇总（全照 Kyo 12-09 最终定稿，一字不改）

| 位置 | 玩家可见文字 |
| --- | --- |
| 怪物名称（无称号） | `逃跑之灵` |
| 开战台词 1（3 选 1，战斗文字栏） | `这模型怎么这么难看？` |
| 开战台词 2（3 选 1，战斗文字栏） | `怎么这么卡啊，能优化了吧？！` |
| 开战台词 3（3 选 1，战斗文字栏） | `我提醒你一下而已，你为啥急了呢？` |
| 半血「手滑炼化」台词（战斗文字栏） | `法宝升级谁知道啊！折磨！不玩了！` |
| 逃跑台词（战斗文字栏） | `我可是第一时间给你提过意见的！` |
| 逃跑后普通消息窗（第 1 行） | `「逃跑之灵」觉得太折磨，已自行退出当前地图。` |
| 逃跑后普通消息窗（第 2 行） | `它走得太急，落下了：一份反馈` |
| 掉落道具名称 | `一份反馈` |
| 掉落道具说明 | `上面只潦草地写了两个字：很卡。——有价值，但不多。` |
| 道具图标内手写字（T788） | `很卡` |

注：上述玩家可见文字不含敏感开发术语；背包使用「一份反馈」的提示改为专句「已生效：一份反馈（获得 250 金币）」；详情窗不显示购买价（买不到），只显示出售价格 250；说明文字在「很卡。」后换行，避免句号落单；更新说明不在本单编写，由总装发补丁时由 cc 统一给出。

### 并入的 T788 正式美术资源与占位回落说明

已将分支 `luiluu/gpt-t788`（`f9672f4de`、`bdbe4353f`、`252907e84`）合入本分支，删除其重复交付单并统一由本交付单归档，美术路径集中定义于 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/flee_spirit.gd` 第 41～49 行：

| 素材 | 工程资源路径 | 规格 | 占位回落（正式图缺失时） |
| --- | --- | --- | --- |
| 逃跑之灵战斗图（B 结发书生） | `03_再刷重制_Godot/01_Godot工程/content/xiyou/battlers/Codex_FleeSpirit.png` | 81×103 RGBA，右向正常站姿 | `sv_enemies/OT03_01_Ghost_c` |
| 一份反馈道具图标 | `03_再刷重制_Godot/01_Godot工程/content/xiyou/icons/one_feedback.png` | 32×32 RGBA，手写「很卡」 | `IconSet` 格号 `2248` |

### 实机截图（全部 6 张已入仓，均已接入 T788 正式图）

- 开战登场与开战台词：`00_项目管理/交付截图/luiluu_xa-t787/01_battle_opening.png`
- 半血触发「手滑炼化」与台词：`00_项目管理/交付截图/luiluu_xa-t787/02_battle_refine.png`
- 致命伤血量留 1 与逃跑台词：`00_项目管理/交付截图/luiluu_xa-t787/03_battle_flee_text.png`
- 逃跑后普通消息窗（两行原文）：`00_项目管理/交付截图/luiluu_xa-t787/04_battle_escape_msg.png`
- 背包物品页「一份反馈」（正式图标、说明、出售价格 250）：`00_项目管理/交付截图/luiluu_xa-t787/05_bag_feedback_item.png`
- 商店出售页「一份反馈」（出售价格 250）：`00_项目管理/交付截图/luiluu_xa-t787/06_shop_sell_feedback.png`

### 测试与验证

- **语法检查**：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` → 1392 个 `.gd`，0 个问题（退出码 0）。
- **发行空壳检查**：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → 102 个脚本，1087 个函数都有（退出码 0）。
- **工具快速回归**：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → 25/25 全部通过（退出码 0）。
- **本机核心专项**（`--audio-driver Dummy`，单实例串行）：
  - `tests/xiyou_t787_flee_spirit.tscn`（窗口截屏版含 T788 正式图）：134/134 通过（headless 版 126/126 通过）；覆盖：定义／无称号／正式图尺寸 81×103 与 32×32／NoElite／不进图鉴／挂机不误逃／演出普攻伤害接近 0／20层 喜乐天低概率遇敌／每存档一次／它跑掉后不再来／玩家自己逃跑不算遇过／读老存档正常／开战 3 选 1 台词／半血炼化攻防降为 1 且不重复触发／单下超高伤、普通多段、行动序列多段+HP -100%+ADD STATE 1、反击、持续伤害 DoT、即死状态 1、直接 `_die`/`add_state(1)`/`hp=0` 全路径打不死留 1 血必定逃跑／第 3 回合开始自动逃跑／实机 `XBattleScene` 弹两行普通消息窗并按结果 1 收尾、无击杀无经验／背包使用 +250 金币、商店卖出 +250 金币／启封档隔离／常规战斗零改动／`XFleeSpirit.ENABLED = false` 回退支。
  - `tests/xiyou_determinism.tscn`：本机跑 372/372 通过（修正：该测试比的是「同种子、画面设置不同结果一致」，**不覆盖遇敌与逃跑之灵**；随机数不受影响由代码阅读和开关对比确认，非该测试覆盖）。
  - `tests/xiyou_item_list.tscn`：38/38 通过。
- **云端选测**（提交 `c0ae94ad68`，分支 `ci/luiluu/xa-t787`，基准 `6d9136683c`）：整轮 922 个场景、16 片全部通过（最长一片 26.3 分钟；偶发重跑通过 2 项：`xiyou_floor_reach080.tscn`、`xiyou_tianqi_enemy_ai_scene.tscn`），运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48292415520

## 交接板

- 下一步：合并 `luiluu/xa-t787` 后可一并关闭 T787 与 T788（T788 不再单独合并）；发补丁时由 cc 补写更新公告（区域地名照写 `20层 喜乐天`）。
- 用户试玩说明：在 `20层 喜乐天` 随机遇敌时有低概率遇到「逃跑之灵」（每个存档仅遇一次），不会倒下、必定逃跑并弹消息窗留下「一份反馈」（使用或商店卖出均得 250 金币）。
- 需要用户决定：无（选图 `20层 喜乐天` 与遇敌概率由 cc 复核定案）。

## 进度账

- T787（含 T788 正式美术接线）：0% → 100%，核心逻辑、正式战斗图与图标接线、6 张实机截图、本机专项与云端 922 场景整轮选测全部通过。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XFleeSpirit.ENABLED` | 4 处（`git grep -nE 'XFleeSpirit\.ENABLED' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 新增回退开关，默认 `true`；设为 `false` 时 `can_encounter`/`has_out_rec`(敌/群/技)/`arm_enemy`/`enemy_param` 全部短路不生效，已持有物品仍可读可用以兼容老存档，专项已覆盖回退支 |
| `XDB.rec` | 652 处（`git grep -nE '[^[:alnum:]_]rec[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/*.gd'`） | 仅在原有表外分派链追加 `XFleeSpirit.has_out_rec`（命中条件为表外专有号 9601/3511/19651 且非启封档）；全部 652 处原表内与其它表外号调用零改动 |
| `XDB.img_path` | 67 处（`git grep -nE '[^[:alnum:]_]img_path[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/*.gd'`） | 仅在 `sv_enemies` 分支匹配 `name == "Codex_FleeSpirit"` 时返回正式战斗图或占位图，其余 67 处图片加载不受影响 |
| `XUI.icon_texture` | 37 处（`git grep -nE '[^[:alnum:]_]icon_texture[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/*.gd'`） | 仅在 `index == 340001` 时返回「一份反馈」图标，其余 37 处图标绘制零改动 |
| `XBattler.hp` setter / `_add_state` / `add_new_state` | 15 处（`git grep -nE '[^[:alnum:]_](add_new_state\|_add_state)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/*.gd'`） | 仅在 `XFleeSpirit.is_protected_spirit(self)`（敌号 9601 且已武装）时拦截 `< 1.0` 与状态 1；其余所有角色与敌人零开销直通 |
| `XEnemy.add_state` / `setup` / `_param_raw` | 42 处（`git grep -nE '[^[:alnum:]_](add_state\|_param_raw)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/*.gd'`） | 均以 `XFleeSpirit.is_spirit(self)`（敌号 9601）为首检条件，其余所有敌人全部直通原路径，云端 922 场景全过 |
| `XResourceContext._set_resource` | 3 处（`git grep -nE '[^[:alnum:]_]_set_resource[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/*.gd'`） | 3 处调用均在 `resource_context.gd` 内部；新增 `XFleeSpirit.final_loss` 对非 9601 目标原样返回 `loss`，不影响原版与启封档结算 |
| `XBattleLogic.is_won` / `is_over` / `_die` / `setup` / `_start_turn_body` / `_act_body` / `end_turn` / `_execute` | 39 处（`git grep -nE '[^[:alnum:]_](is_won\|is_over\|_die)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/*.gd'`） | 全部钩子以 `XFleeSpirit.has_fled(self)` / `is_spirit` 为快返守卫，非逃跑之灵战斗零分支改动；随机数不受影响由代码阅读和开关对比确认（`xiyou_determinism` 不覆盖遇敌）；云端 922 场景全过 |
| `XActionSequence.run` / `_run_list` | 2 处（`git grep -nE '[^[:alnum:]_]_run_list[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/*.gd'`） | 仅在逃跑之灵触发逃跑后置 `_break = true` 提前结束后续段，其它所有技能序列逻辑零改动 |
| `XBattleScene._main` / `_play` | 2 处（内部驱动） | 仅处理 `XFleeSpirit.has_fled(logic)` 的普通消息窗收尾（结果 1）与带 `flee_spirit` 标记的 `battle_text` 横幅，其余战斗流程零改动 |
| `XMapScene._encounter` | 1 处（地图步数遇敌） | 仅在 `Map116` 原版档未遇过且 `roll_encounter` 命中时将 `troop` 替换为 9601，不消耗原版随机流、不改 `encounterList` |
| `XItemScene._use_direct` | 1 处（背包无目标物品使用） | 仅对物品 3511 扣件后调用 `XFleeSpirit.apply_feedback_use(s)` 加 250 金币，其余道具使用零改动 |

## 本分支提交

- `72d907bad` T787：西游档特殊遇敌怪「逃跑之灵」与掉落「一份反馈」（含专项与 6 张实机截图）
- `1a54806b7` Merge branch 'main' into luiluu/xa-t787
- `5150837c8` T787：补提交 xiyou_t787_flee_spirit.gd.uid
- `360e8a4a7` Merge branch 'luiluu/gpt-t788' into luiluu/xa-t787（含 T788 提交 `f9672f4de`、`bdbe4353f`、`252907e84`）
- `c0ae94ad6` T787：接入 T788 正式战斗图与反馈图标并更新 6 张实机截图（并入 T788 交付）


## cc 核查后小修（P3）

- 说明换行（P3-2）、使用提示写明 250 金币（P3-3）、详情窗不显示购买价（P3-4，只对该物品，其他物品不变）、已遇标记改为它逃跑时才记（P3-5，cc 定口径）、`has_out_rec` 先比号码再判存档模式（P3-8）、专项战斗场景改为让 `XBattleScene._main` 自己跑到逃跑（P3-8）、determinism 说法改准（P3-6）。
- 不改：图标「很卡」字形（交文字审）、开战台词随机数不进录像（P3-7，记录即可）。
- 专项 `xiyou_t787_flee_spirit` 已补上述断言；`选测.py bd9517497` 选出 109 个场景本机 `--jobs 2` 跑，本机 --jobs 2 全部通过（109 场景，4643 秒）。
