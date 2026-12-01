# 交付：luiluu/t648

- 车道／工作者：T648 芙空咩咩子 K2 芙空红光路（35 级觉醒）／cc（Opus＋medium，P8）
- 状态：可合并

## 验收

1. **红光路 5 主动 6 被动按卡落地**（设定 v2.3 3.2；逻辑在新文件 `modes/xiyou/core/tianqi_fukong_red.gd`，类 `XTianqiFukongRed`；`tianqi_fukong.gd` 各入口只加一行转发，红光路在前）：
   - 主动：双翼滑翔斩（替代普攻，全体空间，龙气+1、进滞空）／高空俯冲爆破（要滞空；主目标空间、无视 30% 防御；其余敌人火焰波及，走隐藏技能 11552；放完滞空结束）／龙气过载吸气（扣当前生命 15% 至少留 1 点、龙气补满、护盾最大生命 15%、挂「龙气过载」2 回合，下一招主动伤害招 +80%）／龙闪（龙气≥1，全体火焰，每层龙气攻击×1.45，无视护盾〔原生＋账本两套〕、无视 25% 防御，消耗全部龙气）／奥义·赤红彗星（龙气·三，全体火焰，放完进滞空，给敌人挂 2 回合「龙气焦土」，敌方行动前受火焰伤害，走隐藏技能 11553）。
   - 被动：红光活性（龙气满 3 层挂状态 11507：速度+20%、攻击+15%、暴击率+15%、暴伤+30%、免疫属性异常（12 种里排除增益「圣佑」10949，小A 核 P2-1）；红光路不再挂基础期的龙气活性，所以不降防御）／制空权支配（滞空状态 11506：闪避+25%、暴伤+30%、不被原生反击、受全体招伤害 −30%；放俯冲或行动收尾时被控制即结束）／天灾级余震（隐藏技能 11551，全体火焰）／危机暴走／超音速引擎（速度每高 10% 无视 5% 防御、最多 25%；滞空结束预约下回合最先出手，用 K1 的 `mark_next_turn_first`）／不灭红光（每场 1 次，状态 11510「彗星待发」）。
   - 号段照协调 12-01 分配：红光路状态 11506～11510（11511～11515 留空），隐藏技能 11551～11553。
2. **龙气结算顺序、致命一击先不灭红光再危机暴走**：
   - 余震看出招那一刻在不在红光活性（`begin` 记 `ctx.active`），命中过敌人才出，每回合 1 次；先放余震，最后才扣龙气（`finish` 里余震在 `set_qi(0)` 之前）。
   - 过载增伤只给下一招自己主动放的伤害招（`begin` 吃掉状态），派生出手（余震、波及、焦土、危机暴走的龙闪）不吃也不耗。
   - 致命一击：`hp_damage` 里不灭红光先留 1 点（清龙气、进滞空、挂彗星待发、清掉奥义冷却）；危机暴走在本次行动收尾（`flush_counters`）判生命 <50%，所以永远在不灭红光之后。35～54 级没有不灭红光，致命直接倒下，危机暴走不救。危机暴走的龙闪按 3 层结算、不耗龙气、不进冷却（放前记冷却、放后还原）。
3. **只管天启篇，西游档零改动**：全部入口经 `XTianqiFukong._on()`（`ENABLED` 且 `XTianqi.active`）守卫；红光路状态、隐藏技能只在天启篇出表；181 芙空仍由 `XTianqiPlaceholders` 隐藏。专项里西游档与 `ENABLED=false` 各验一遍不出表、路线恒 base。
4. **【T647 核 P3④】路线换成存档字段**：`flags.tianqi.fukong.route`（"base"｜"red"｜"alien"），在 `XTianqiSave.SECTIONS`／`WIRED` 登记新分区 `fukong`（v1），老档缺分区或缺键当 "base"，非法值当 "base"；对象 meta `tq_fukong_route` 不再用。存读档往返保留已测。按 Kyo 12-01：不做 35 级自动觉醒、不做读档补觉醒，只留 `set_fukong_route` 接口。

## 变更记录草稿

## 2026-12-01 【cc·未经交叉核查】T648 芙空 K2 红光路（35 级觉醒）（dev.待定）

- 新增 `modes/xiyou/core/tianqi_fukong_red.gd`（`XTianqiFukongRed`）：芙空红光路 5 主动 6 被动的战斗逻辑（滞空、红光活性、余震、过载增伤、龙闪无视护盾、奥义焦土、危机暴走、不灭红光、超音速引擎无视防御封顶 50%）；数值取稿区间中值，集中在 `PROVISIONAL_T643` 标「待T643统一」。
- `XTianqiFukong` 各入口加一行转发；新增公共入口 `before_action`（5.3 挂点 7「敌方行动前」）、`uncounterable`（挂点 6）、`strip_shield`／`restore_shield`（挂点 5），`battle_logic.gd` 三处接线。
- 芙空觉醒路线从对象 meta 改成天启篇存档字段 `flags.tianqi.fukong.route`（T647 核 P3④），老档缺字段当 base。
- 新增专项 `tests/xiyou_tianqi_fukong_k2.tscn`（58/58）。
- 玩家可见：无（芙空仍隐藏，觉醒入口未接）。

## 交接板

- 下一步：T648 换家核查（甲档）；觉醒入口（进阶条件）待设计后另卡；大招演出留 T656；数值收口 T643。
- 用户试玩说明：玩家现阶段看不到变化（芙空仍隐藏，觉醒入口没接）。
- 需要用户决定：无。

## 进度账

- 天启篇新角色（芙空／咩咩子）：K2 芙空红光路战斗逻辑完成，专项 58/58；异化路 K3、咩咩子 K4、开放入池、T643 收口待做。

## 可优化（流程／工具／效率）

- 无。

## 给并行车道（K3 异化路、K4 咩咩子）的话

- `tianqi_fukong.gd` 新增了三个公共入口：`before_action(logic, u)`、`uncounterable(u)`、`strip_shield(u, t, item)`／`restore_shield(t, saved)`，battle_logic 已接好；异化路的侵蚀、咩咩子的裂伤／尖刺领域（5.3 挂点 7 同一入口）、噬龙狂热的打破护盾（挂点 5）可以直接往里追加一行转发，不用再碰 battle_logic。
- `has_skill`／`has_state`／`skill_rec`／`state_rec`／`formula`／`meets`／`damage_ops` 的转发写法是「红光路模块先认自己的号，认不得再走原逻辑」，别的路线照这个样子加在红光路之后即可。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic.act` | 被控／停手判定之后新增 `XTianqiFukong.before_action`（小A 核 P2-2：被控跳过的敌人不吃焦土；焦土烧死时把 skill 置空、不提前返回，照常走完 `_sync_orders`／`resolve_collapses`／`XTianqiDeathAlien.after_action` 收尾）（`git grep -nE 'XTianqiFukong\.before_action[[:space:]]*\(' -- '*.gd'`，1 处） | 调用方 1 处逐处结论：非天启篇或 `ENABLED=false` 直接返回 `[]`；天启篇只在敌人身上有龙气焦土（11508）且放焦土的芙空还活着时掉血；烧死后 started 为假、ended 为假（敌人），只跑行动收尾，不出手。T650 的 `XTianqiMiemiezi.before_action` 也放在同一处，两边挨着，冲突由总装合。 |
| `XBattleLogic._invoke`（原生反击 cnt） | 1 处（`git grep -nE 'XTianqiFukong\.uncounterable[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处逐处结论：只多一个 `and not uncounterable(u)`；只有天启篇红光路芙空滞空且会制空权支配时为真，别的出手者恒假，反击几率原样。 |
| `XBattleLogic.execute_hp_damage` | 1 处（`git grep -nE 'XTianqiFukong\.strip_shield[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处逐处结论：只在红光路芙空放龙闪（11510）打敌人时摘原生护盾与账本护盾、结算后放回；别的情况返回空表、`restore_shield` 空表不动。 |
| `XTianqiFukong.form_of`／`set_fukong_route` | `form_of` 1 处（tianqi_fukong.gd 内部若干处），`set_fukong_route` 只有测试调 | 逐处结论：路线读存档字段，读不到当 base，行为与 T647 用 meta 时一致（K1 专项 62/62 照过）。 |
| `XTianqiFukong` 各转发入口（has_skill、has_state、state_rec、skill_rec、formula、meets、damage_ops、begin、after_apply、hp_damage、flush_counters、finish、start_battle、end_battle、on_death、_sync_qi_states、_clear_unit） | 各 1～2 处（`git grep -nE 'XTianqiFukong\.(has_skill\|formula\|damage_ops\|hp_damage\|finish)[[:space:]]*\(' -- '*.gd'`） | 逐处结论：红光路转发全部先判 `is_red`（芙空且 35 级以上且路线 red）或红光路自己的号段，不是就原样返回；K1 基础期逻辑不变。`flush_counters` 去掉了「没有待反击就提前返回」，改成先跑红光路收尾再判，赫耀之翼反击队列照旧。 |
| `XTianqiSave.SECTIONS`／`WIRED` | 新增分区 `fukong`（`python3 03_再刷重制_Godot/07_开发环境/天启篇存档登记.py` 通过） | 只加新分区，老档缺分区按 `fill` 补 "base"；西游档读不到天启篇区，不落盘。 |
| 新开关 | 无（沿用 `XTianqiFukong.ENABLED`） | 关掉后红光路状态、隐藏技能都不出表（专项验过）。 |

## 没做／偏离

- 觉醒入口（35 级怎么进红光路）没接：Kyo 12-01 定进阶条件还没设计，只留 `set_fukong_route` 接口。
- 大招演出不归本单（T656）。
- 红光路主动技 MP 消耗暂填 0，等 T643。
- 隐藏内部技能的动画号、状态图标号是借现有号（未经美术定），玩家可见技能卡文字为草稿，待小A 审。
- 余震打的是 `foes[0]` 作为 execute 的选定目标，技能本身 scope=2（敌方全体），实际打全体（专项 glide_hits_all 同口径）。

## 核查返修（小A Neon 核，P1 0）

- P2-1 红光活性抗性排除圣佑；P2-2 焦土入口挪到被控判定之后、烧死走完收尾。
- P3：红光路状态进 `_state_cache`；焦土灼烧 hitType 改 0（必中）；`restore_shield` 目标已倒下不放回。
- 补回归：圣佑不免疫、状态进缓存、焦土必中、被控敌人不吃焦土、焦土烧死走完收尾（`_acted` 照记、没出手）、倒下不放回护盾。

## 验证

- 本地专项（`--headless --audio-driver Dummy`）：
  - `res://tests/xiyou_tianqi_fukong_k2.tscn`：**63/63**（返修后；返修前 58/58）。
  - `res://tests/xiyou_tianqi_fukong_k1.tscn`：**62/62**（路线改存档字段后回归）。
- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1310 个 .gd，0 个问题。
- `python3 03_再刷重制_Godot/07_开发环境/天启篇存档登记.py`：通过。
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：95 个脚本，946 个函数都有（退出码 0）。
- 云端选测：提交 `46fb4eec9`（基准 `4e371fb95`，改了 battle_logic 所以选了 395 个场景、16 片）**全部通过**，run `46755195519`（https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46755195519）。云端提示：选测时总装正在合并 luiluu/t646，产物参照没刷新。
- 云端选测（返修）：提交 `d4017df4f`（基准 `843d6add9`）389 个场景、16 片**全部通过**，run `46763086439`（https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46763086439）。
- 截图：无（逻辑接线，芙空仍隐藏，没有新画面）。

## 本分支提交

- `07d3f24ee` WIP：红光路模块与路线存档字段（上一会话现场）
- `46fb4eec9` 红光路接进战斗流程＋K2 专项
- `843d6add9` 交付单补云端结果
- `d4017df4f` 修小A 核 P2-1／P2-2 与三处 P3＋回归断言
- 本提交：交付单补返修云端结果
