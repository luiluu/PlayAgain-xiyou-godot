# 交付：luiluu/xa-t776

- 车道／工作者：西游档挂机叠钢模式 v0.2 定稿与实装（小A，luiluu/xa-t776）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T776 西游档挂机叠钢模式 v0.2 定稿与实装（dev.待定）

- 玩家可见：西游档挂机新增「叠钢模式」（默认关闭，仅西游档生效，可在挂机设置中勾选开启）。开启后挂机会优先寻找当前区域叠层收益最高的敌人，屏蔽普通逃跑并自动控制全队稳定施放巨人吞噬直至敌方全部倒下；叠钢模式下不产出常规装备、材料掉落、经验与金币，地图提示条与挂机悬浮胶囊会同步展示本轮已叠层数。如遇无法击杀敌人的僵局，系统会自动退出战斗并停止挂机，避免死循环。（本单目标进 0.05.02，如赶不上则进下一补丁）
- **设计定稿 v0.2**：新增 [西游档_挂机叠钢模式_v0.2.md](../设计草稿/西游档_挂机叠钢模式_v0.2.md)，落地 D341 拍板（原图按当前区域筛最高叠层档敌人、单场不限次数直至敌方全灭、不设每日上限、仅支持心之钢 `A7900` 与杰作·利维坦 `A7901`、全程禁常规掉落且经验与金币归零），并逐条回应小o 逻辑核查报告 [T776_小o核逻辑.md](../核查报告/T776_小o核逻辑.md) 的 3 项 P1、7 项 P2、3 项 P3 问题。
- **卡 A 核心逻辑实装（仅西游档生效，`not XTianqi.active(s)`＋独立回退开关 `XHangUp.HEARTSTEEL_MODE_ENABLED`）**：
  - 新增 `modes/xiyou/core/hang_up_heartsteel.gd`（`XHangUpHeartsteel`）：按当前地图与玩家所在区域筛选最高叠层档遇敌表（`pick_encounter_troop`）与启动前预检（`preflight_start`）；用正式只读管线 `XDamage.preview_hit` 评估单发有效伤害（含固定减伤与全属性吸收判负），选出当前可击杀的最高叠层目标；佩戴者就绪且目标可有效掉血时强制施放巨人吞噬，冷却与队友严格执行安全防御／无害回复／复活（显式排除莲华 `7303` 等附带伤害技能，混乱状态强制防御）；以“敌方存活数减少或单调最低总血量高水位下降”判定进展，连续 6 回合无有效进展或全队无活体佩戴者且无人能复活时自动和平退场并停止挂机。
  - 接入 `battle_logic.gd` 与 `battle_scene.gd`：开战快照 `heartsteel_hangup` 锁死整场规则；拦截普攻反击与 6 条绕过选招的我方独立出伤路径（`xuan_battle.gd`、`tusu.gd`、`yunshang.gd`、`toji.gd`、`garou.gd`、`race_battle.gd`，只拦伤害不破坏冷却／状态／清理）；完整封堵敌人倒下瞬间掉落与战后奖励直发（`drops_of`、`rewards`、`grant`、`end_battle`、`guyu.gd`、`alien_battle.gd`），同时确保 `XHeartsteel.end_battle(result)` 正常结算并累加本轮挂机叠层数；独立实现 `_heartsteel_exit()` 退场收尾，不复用事件 340 的 `_abort_battle()`；原生战败时同步关闭挂机。
  - `hang_up.gd`／`heartsteel.gd`／`xstate.gd`：`heartsteelMode` 懒读写不写进共用 `DEFAULTS` 字典，天启篇与回退态存档零额外键；本轮叠层数仅存运行期字段 `XState.hang_up_heartsteel_stacks`，退出或重开挂机自动清零。
- **卡 B 界面与提示实装**：
  - `modes/xiyou/ui/hang_up_options.gd`：保持 `SYMS` 常量 13 项不变；仅在西游档且总开关开启时通过 `active_syms()` 追加第 14 项「叠钢模式」（位于右下独立栏位 `(426.67, 472, 854, 68)`，原 0～12 项窗口坐标零位移，天启篇仍为原 13 项）。
  - `modes/xiyou/map/hang_up_overlay.gd`：叠钢模式下提示条显示「叠钢模式挂机中 · 本轮已叠 +N 层」，v2 悬浮胶囊显示「叠钢中 时长 +N层」，旧版快捷界面运行中摘要首行同步展示本轮已叠层数（停挂后随状态清除）。
  - `modes/xiyou/map/map_scene.gd`：开启挂机前校验佩戴者与当前区域遇敌收益（无佩戴者阻止开启；低叠层区域放行并弹一次性提醒）；遇敌时切入叠钢筛选与战斗快照。
- **实跑补验（回应 Kyo 12-09 关于深渊与未知存在图能否挂机的疑问）**：
  - 在西游档真实 `XMapScene` 下逐图进入实测：天之上 5 张未知存在图（猛虎岭 Map094、鹿吴山 Map105、猴山 Map093、洛水河畔 Map092、毒蛇沼泽 Map087）均无 `ProhibitHangUp` 备注且变量 21 为 0，挂机悬浮栏正常显示，G 键与悬浮按钮均可开启挂机与叠钢模式，开启叠钢后每张图 10/10 次遇敌均稳定遇到 `【未知存在】`（叠层档 10）。
  - 混沌避难所 Map114 入口 0 区仅有沉沦魔（叠层档 1，触发低收益提醒），1 区 10/10 次遇敌均稳定遇到 `【首领】`（叠层档 5）。
  - 对照验证两张深渊本体图（Map152 深渊:未知存在、Map038 深渊:无尽虚空）：遇敌表为空，按 G 键无法开启挂机。因此深渊本体确实不可挂机，但天之上 5 张表层未知存在图均可正常挂机叠钢，玩家提示无需删去「未知存在出没的区域」。
- **返修 R1（回应小o 核代码报告 `T776_小o核代码.md` 全部 P1×2、P2×5、P3×2）**：
  - **P1-1 保命技能派生出伤封堵**：收紧 `XHangUpHeartsteel._skill_struct_safe`，排除效果 44 公共事件、非常规效果码、全部行动序列区块（`<Setup/Whole/Target/Follow/Finish Action>`）、`Custom/Eval/Force/PushState` 备注、自定义脚本附加状态与可疑公式，彻底拦住 `5781 蔷薇领域`、`8152 逐浪`、`5567 黄庭甘露`、`1016 我的忏悔` 等附带对敌伤害／状态的保命技，保留原生敌方事件与强制行动；补全表扫描与真实技能整回合反例回归。
  - **P1-2 战中主动停挂确定性收口与防重开串绑**：新增运行期会话令牌 `XState.hang_up_session_id` 与 `XBattleScene._physics_process` 每帧停挂轮询（锁死 `heartsteel_stop_requested`），在全部 `await` 返回后与 `_command()` 入口立即拦截，收口优先级定为「340 中止 ＞ 原生全灭 ＞ 战中主动停挂 ＞ 胜利收口 ＞ 熔断退场」；停挂撞最后一击全歼也确定走 `_heartsteel_exit()` 清空本场心钢账与隔离奖励，战中停后重开绝不重绑或污染新会话。
  - **P2-1 熔断采样时机与新增召唤／变身进度算法**：将 `XHangUpHeartsteel.on_turn_end` 移出 `battle_logic.end_turn()`，改由 `battle_scene.gd` 在正式回合末敌群页 `troop_events(null, true)` 完成后采样；进度模型改用 `best_pool_by_alive` 分桶单调高水位＋`prev_visible` 严格区分既有活敌首次变身与新增召唤／复活，补手算反例 `(1,100)→(2,190)→(2,180)→(2,170)→(2,160)` 及循环召唤／复活正负损耗对照。
  - **P2-2 无可用佩戴者复活判定**：`has_recoverable_wearer` 复用同一套安全复活与目标校验规则，精准区分现在可复活、短暂受限有明确恢复机会（短暂控制／短暂冷却／短暂沉默／有足够自然回蓝回 TP）与无合法复活（仅有缺蓝无回蓝的灰色「气死回生」等当回合末立即退场）。
  - **P2-3 事件战逃跑隔离**：删去 `XHangUp.should_escape` 跨层读取全局叠钢状态，将战内逃跑屏蔽严格限定在本场快照 `logic.heartsteel_hangup`；补真实 `XBattleScene` 事件战自动逃跑对照。
  - **P2-4 云裳符针消费保留**：`XYunshang.burst` 将叠钢抑制守卫移到 `list.pop_front()` 之后，保留单次／全部原消费时点与 `prepare` 的 `pin_until` 清理，补针数与 `pin_until` 断言。
  - **P2-5 & P3**：修复交付单两处触发文档门禁误判 Markdown 链接的正则写法；删去设计稿 §4.2 补丁更新日志标题中的「（西游档）」；将交付单旧版快捷界面摘要描述更正为运行中显示、停挂后随状态清除。
- **测试与验证（返修 R1）**：
  - 专项单测 `tests/xiyou_hangup_heartsteel.tscn`：**100/100 通过**（在原 70 项基础上补齐 P1/P2 全部反例断言与真实 `XBattleScene` 场景回归）。
  - 本机相关回归 8 场景（`xiyou_hangup`、`xiyou_hangup_options`、`xiyou_hangup_stop`、`xiyou_heartsteel`、`xiyou_battle_drop`、`xiyou_yunshang`、`xiyou_yunxiao_heal`、`xiyou_determinism`）：**8/8 通过（3,051 项断言）**。
  - `语法检查.py`：1,388 个 `.gd` 零错误；`发行空壳.py check`：0 错误；`工具回归.py`：25/25 通过；`检查.sh --affected main --cloud` 本机非 Godot 阶段（文档与链接门禁、MV／界面守卫、内容覆盖、事件空绿、随机守卫）全部通过。
  - 云端 `--affected` 选测（提交 `7cabfc431e`，基准 `c005c45aec`，587 场景 / 16 分片）：**全部通过**，链接：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48289567771（R0 全量 919 场景曾通过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48254861956；按 Kyo 12-09 新规，0.05.02 全量云端测试改由总装合批统一跑）。

## 交接板

- 下一步：交小o 复核返修 R1 代码与反例测试；核过即可按快车道交由总装合批进 0.05.02。
- 用户试玩说明：在西游档打开「挂机设置」勾选「叠钢模式」（默认关闭，仅西游档可见），给队内任意角色装备心之钢或杰作·利维坦，前往天之上五张未知存在出没图（猛虎岭、鹿吴山、猴山、洛水河畔、毒蛇沼泽）或混沌避难所 1 区开启挂机，即可优先遭遇当前区域高叠层目标并自动全队协作持续施放巨人吞噬叠层，地图提示条与挂机悬浮胶囊实时展示本轮已叠层数；叠钢模式下不产出常规装备、道具、经验与金币，遇到无法击杀的敌人会自动退出战斗并停止挂机。
- 需要用户决定：无（v0.1 四项待定已由 D341 拍板定案，未知存在图可挂机亦已实跑确认）。

## 进度账

- 设计与实装：T776 西游档挂机叠钢模式（设计稿 v0.2＋卡 A 核心逻辑＋卡 B 界面提示＋返修 R1 全修 P1/P2/P3＋100 项专项单测＋587 场景云端 `--affected` 全通过） 0% → 100%，待小o 复核后合批进 0.05.02。

## 可优化（流程／工具／效率）

- 建议：西游档现网 `XEncounterTarget` 定向遇怪将 `【未知存在】` 归为 0 档，普通挂机（非叠钢模式）开启定向遇怪时会避开未知存在；如 Kyo 认可，可在后续西游档体验优化单中评估补充说明或调整（归西游档体验优化车道）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XHangUp.HEARTSTEEL_MODE_ENABLED`（新增回退开关） | 2 处（`git grep -nE 'HEARTSTEEL_MODE_ENABLED' -- '*.gd'`） | 调用方 2 处逐处结论：仅在 `hang_up.gd:heartsteel_mode_available` 与基线测试 `xiyou_window_rects.gd` 使用；置 `false` 时完全回退原版 13 项挂机行为且存档零残留。 |
| `XHangUp.ready_start` / `XHangUp.clear` | `ready_start` 16 处、`clear` 15 处（全库同名 `clear` 1386 处，`git grep -nE 'XHangUp\.(ready_start\|clear)\s*\(' -- '*.gd'`） | 调用方 31 处逐处结论：仅在开挂／停挂清理阶段顺带重置运行期计数器 `hang_up_heartsteel_stacks` 与单调会话令牌 `hang_up_session_id`，不改函数签名、返回值或持久化字段，其余 1371 处同名 `clear` 属其他类未改动。 |
| `XHeartsteel.name_weight` / `XHeartsteel.end_battle` | `name_weight` 2 处、`end_battle` 6 处（全库同名 `end_battle` 1020 处，`git grep -nE 'XHeartsteel\.(name_weight\|end_battle)\s*\(' -- '*.gd'`） | 调用方 8 处逐处结论：`name_weight` 拆出纯字符串版本 `name_weight_text` 供遇敌表筛选复用，原方法行为不变；`end_battle` 仅记录静态字段 `last_committed_gain` 供本次战斗上报增量，不改叠层计算与存档写入。 |
| `XBattleLogic.setup` / `XBattleScene.setup` | `XBattleScene.setup` 177 处（全库同名 `setup` 1484 处，`git grep -nE '\.setup\(.*troop' -- '*.gd'`） | 调用方 177 处逐处结论：新增尾参 `heartsteel_hangup: bool = false` 带默认值，旧调用方无需改参、行为完全不变；仅 `map_scene.gd` 挂机遇敌处显式传入快照值，其余同名 `setup` 属其他类未改动。 |
| `XBattleLogic.is_over` / `auto_battle_action` / `end_turn` / `_invoke` | `is_over` 145 处、`auto_battle_action` 49 处、`end_turn` 241 处、`_invoke` 24 处（`git grep -nE '\b(is_over\|auto_battle_action\|end_turn\|_invoke)\s*\(' -- '*.gd'`） | 调用方 459 处逐处结论：全部新增分支均由 `bool(heartsteel_hangup)` 门控（默认 `false`）；非叠钢战斗零执行开销、零随机数消耗变化，且 `end_turn` 不再提前调用熔断采样（改由 `battle_scene.gd` 在回合末敌群事件后采样）。 |
| `XBattleLogic.drops_of` / `rewards` / `grant` / `end_battle` | `drops_of` 9 处、`rewards` 103 处、`grant` 120 处、`logic.end_battle` 246 处（全库同名 `end_battle` 1020 处，`git grep -nE '\b(drops_of\|rewards\|grant)\s*\(' -- '*.gd'`） | 调用方 478 处逐处结论：均由 `bool(heartsteel_hangup)` 门控；开启时隔离常规掉落／经验／金币及直发奖励，同时照常执行状态清理与 `XHeartsteel.end_battle(result)`（仅按原会话令牌累计会话统计）；非叠钢战斗原样执行。 |
| `XXuanBattle` / `XTusu` / `XYunshang` / `XToji` / `XGarou` / `XRaceBattle` 派生攻击钩子 | `XXuanBattle` 3 处、`XTusu.end_action` 等 4 处（全库同名 `end_action` 107 处）、`XYunshang.burst` 3 处、`XToji.reflect` 4 处、`XGarou.finish` 3 处（全库同名 `finish` 332 处）、`XRaceBattle.finish` 10 处（`git grep -nE '(XXuanBattle\|XTusu\|XYunshang\|XToji\|XGarou\|XRaceBattle)\.' -- '*.gd'`） | 调用方 27 处逐处结论：全部仅加 1 行 `XHangUpHeartsteel.suppress_party_offense(logic)` 守卫，仅在西游档叠钢战斗中跳过派生攻击与附带毒／回响伤害；`XYunshang.burst` 保留 `list.pop_front()` 原消费与 `pin_until` 清理，其余状态计数、回合清理与非叠钢行为（含 `xiyou_yunshang` 1675 项、`xiyou_xuan_auto` 4559 项与 `xiyou_tusu_battle` 4977 项回归）完全不变。 |
| `XGuyu.end_battle` / `XAlienBattle.end` | `XGuyu.end_battle` 1 处、`XAlienBattle.end` 6 处（`git grep -nE '(XGuyu\.end_battle\|XAlienBattle\.end)\s*\(' -- '*.gd'`） | 调用方 7 处逐处结论：仅对 `roll_stone` 与胜利 `grant` 补加 `and not bool(logic.heartsteel_hangup)`，保留全部解夺舍、回血上限与标记清理，非叠钢战斗零变化。 |

## 本分支提交

- `dcd7fd488` T776：补西游档挂机叠钢模式设计稿 v0.1
- `6402a64f8` T776：补交付单 luiluu_xa-t776.md
- `ea6c193f4` T776：核查西游档挂机叠钢逻辑（小o）
- `d6d278527` T776：按 D341 与小o 核查修订西游档挂机叠钢模式设计稿 v0.2
- `1c8dbbd4a` T776：实装西游档挂机叠钢模式（卡 A＋卡 B）与全量专项单测
- `970d1e350` Merge branch 'main' into luiluu/xa-t776
- `c005c45ae` T776：更新交付单 luiluu_xa-t776.md（实装、6 图实跑补验与云端全量 run 48254861956）
- `7cabfc431` T776：挂机叠钢模式返修 R1（全修小o 核代码 P1×2、P2×5、P3×2 与反例单测）
- （本次提交）T776：更新交付单 luiluu_xa-t776.md（补齐返修 R1 说明与云端 `--affected` run 48289567771）
