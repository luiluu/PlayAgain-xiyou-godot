# 交付：luiluu/t815

- 车道／工作者：T815 苍龙破晓（146）暂移出启封抽取池（D428）／小A（`gemini-4-hydrogen` P7）
- 状态：可合并（注：按派单约定「圣诞补丁推出前不合并」，本单只推 `luiluu/t815` 备查）

## 变更记录草稿

## 2026-12-16 【小A·未经审查】T815：苍龙破晓（146）暂移出启封抽取池与随机阵容（D428）（dev.待定）

- 仅作用于《再刷一把：天启篇》（启封档），西游档零改动；已有天启篇存档里已在队伍、出战栏、助力位或角色仓库中的 146 照常读入、出战与存取。
- **一处开关＋一处封口**（以后招式改好后放回只需将开关改回 `true`）：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/imported_balance.gd`：新增开关 `static var CANGLONG_TIANQI := false`（保留 `RELEASE_CANGLONG := true` 与西游档逻辑不动）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi.gd`：`XTianqi._disabled(id)` 在 `id == XImportedBalance.CANGLONG and not XImportedBalance.CANGLONG_TIANQI` 时返回 `true`，集中排除 146。
- **启封 6 条获取途径全数封堵与均匀再分配验证**：
  - **强者抽取池／通关抽角色／七首之龙首杀招募**：`XTianqi.draw_pool` 与 `XTianqiQiyinDragonRun.recruit_offer` 均经 `_disabled`，强者池由 54 人均匀重算为 53 人；若旧存档未领候选 `offer` 里残留 146，`draw_offer`／`recruit_offer` 均会自动重抽有效候选，不抽空也不卡保底。
  - **保底**：`XTianqi.DRAW_TABLE` 的强者／全池／自选保底均从 `draw_pool` 取池并等概率洗牌，排除 146 后按剩余人数均匀抽取；只剩最后少量可选强者时仍可正常触发并发放。
  - **随机阵容与本机自选**：`XTianqi.pool`、`XTianqi.roll_lineup`、`XTianqi.lineup_ok`、`XTianqi.free_pick_pool` 均走 `_disabled`，开局五难度随机阵容与本机自选均不再出 146，选定校验也拒收 146。
  - **事件入队**：`XState._add_actor` 经 `XTianqi.join_allowed`，在 `NO_RECRUIT = true` 下除已入队、开局阵容和当前抽取目标外一律拦下（包括 `CE 2506` 等直接入队指令）；裂隙 `EV203/204` 为纯剧情演出不加人。
  - **商店与兑换**：伙伴号角 274（`伙伴号角：苍龙破晓`）在启封下已被 `XTianqi.horn_blocked` 拦于 `MVInterpreter` 商店、`XTianqiSect` 商店、`XItemMarks.can_acquire_item`/`can_buy`、`XState.item_gain_blocked` 与 `XAdvance._tianqi_items`，大厅兑换传送 `EV066` 由 `XTianqiTrim.hides(4, 66)` 隐藏。
- **专项回归**：新增 [xiyou_tianqi_t815_canglong_pool.gd](file:///Users/kyo/orca/workspaces/再刷项目资料库/t815/03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_t815_canglong_pool.gd)，验证五难度大量抽取不中 146、强者保底按剩余 53 人均匀分布、极端余量不抽空不卡保底、七首之龙招募／事件／商店／兑换全拦截、含 146 旧启封档读入／参战／仓库存取与残余 `offer` 重抽、西游档零改动以及 `CANGLONG_TIANQI = true` 一处放回。
- **玩家可见**：天启篇新局随机阵容、自选池与通关抽取／保底／七首之龙招募暂不会再抽到「苍龙破晓」；此前已在启封存档中拥有苍龙破晓的玩家仍可正常读档与使用；西游篇无任何变化。

## 交接板

- 下一步：按任务要求 **圣诞补丁推出前不合并**，仅推送 `luiluu/t815`（基准分叉点 `ded169432d`）。后续苍龙破晓招式按天启篇改写完成后，只需将 `modes/xiyou/core/imported_balance.gd` 中的 `XImportedBalance.CANGLONG_TIANQI` 改为 `true` 即可一键放回池中。
- 需要用户决定：无（D428 已拍板）。

## 进度账

- 苍龙破晓（146）暂移出启封抽取池与获取途径全查封堵（T815）：0% → 100%，排查、一处开关改造、专项断言、全池未改写角色盘点与云端／本机验证全部完成。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XImportedBalance.CANGLONG_TIANQI`（新增开关，默认 `false`） | 非测试 1 处（`git grep -nE 'CANGLONG_TIANQI' -- '03_再刷重制_Godot/01_Godot工程/' ':!*/tests/*'`: `modes/xiyou/core/tianqi.gd:307`） | 调用方 1 处逐处结论：仅由 `XTianqi._disabled(id)` 读取；置 `false` 时将 146 排除出启封池，置 `true` 一键放回；西游档逻辑与已入队旧档 146 不读此开关，零影响 |
| `XTianqi._disabled(id)` | 非测试 2 处（`git grep -nE '[^[:alnum:]_]_disabled[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`: `tianqi.gd:300` `pool`、`tianqi.gd:621` `draw_pool`） | 调用方 2 处逐处结论：`pool` 供随机阵容／`lineup_ok`／本机自选使用，`draw_pool` 供通关抽取／保底／自选与七首之龙首杀招募使用；两处仅把 146 从可抽候选列表排除，不影响已在队／仓库／出战栏的旧档读入与战斗 |
| 已有封堵机制核对（未改码）：`XTianqi.join_allowed`、`XTianqi.horn_blocked`、`XTianqiTrim.hides(4, 66)` | 非测试 8 处（`git grep -nE 'XTianqi\.(join_allowed\|horn_blocked)' -- '03_再刷重制_Godot/01_Godot工程/' ':!*/tests/*'`） | `xstate.gd:421` 拦事件入队（放行已在队与开局阵容）；`advance.gd:100`、`item_marks.gd:527`、`tianqi_sect.gd:254`、`mv_interpreter.gd:381` 与 `xstate.gd` 拦号角 274 商店／获得／进阶耗材；`tianqi_trim.gd` 隐藏兑换大厅传送 EV066 |

## 启封候选池其余「招式未按天启篇改写」角色清单（仅列名单，本单未动）

> 以下依据 `skill_rework.json`（`skills`／`actors`／`tiers`）、`Actors.json`／`Classes.json`／`Skills.json` 及 `天启篇漏项扫描.py --json` 核查开放候选池角色，剔除已按天启机制重写模块的角色（`167 渡鸦`、`171 伏黑甚尔`、`172 宿傩`、`173 饿狼`、`174 云裳`、`175 谷雨`、`176 屠苏`、`177 璇`、`178 哈基米`、`179 流萤`、`180 五条悟`）与本就停用未进池的角色（`141 女儿国王`、`161 胡桃`、`166 利姆露` 等）：

1. **核心／主动招式几乎全未进 `skill_rework.json`（整套未改写）**：
   - `146 苍龙破晓`（强者，本单已暂移出）：`skill_rework.json` 0 条（走 `XCanglong` 原版公式，仅 `T783` 补过命中标签）。
   - `93 炭治郎`（强者）：`skill_rework.json` 仅 6 条被动（`7094, 7095, 7096, 7109, 7133, 7134`），实战日之呼吸／水之呼吸全部 30+ 招（`7097..7130`）与 `CE 9022` 学得招式（`7495..7520, 10506..10507`）均未改写。
   - `99 小明`（强者）：`Classes.json` 7 招（`8082` 前世今生·记忆、`8061..8066` 基因锁）0 条进 `skill_rework.json`，经 `CE 1551..1559` 等前世今生／基因锁切换学到的 60+ 招（`8001..8059, 8067..8088` 等）仅 `8087 奥术波动·玄心` 1 招入表，其余均未改写。
2. **职业习得表仍有少量主动／效果技能未进 `skill_rework.json`**：
   - `71 诸葛孔明`（强者）：主招已改写 6 招，尚余 `2525 五行之术-中篇`、`2526 五行之术-终篇`、`2527 武侯奇门` 及 `CE 351..360` 学得的 `2504 五行移位`、`2535..2539 武侯奇门·五阵` 未入表。
   - `85 爱莉`（强者）：主招已改写 7 招，尚余 `7306 魔法的时间到了`、`7307 物理的时间到了`、`7312 完美无瑕` 及 `CE 1507` 学得的 `7326 崩坏能` 未入表。
   - `123 南宫恨·武道`（强者）：主招已改写 14 招，尚余 `6044 一气化九百`、`6045 昊阳震宇` 未入表。
3. **`天启篇漏项扫描.py` B 类点名经公共事件／形态切换学到未改写技能（含高危／低危）**：
   - 高危（12 名，不含上列 93/99）：`2 绿司机`（强者）、`3 艾坤`（弱者）、`17 克洛什`（弱者）、`52 孙悟空`（弱者）、`56 瑞普`（弱者）、`72 阿语`（弱者）、`79 裴钱`（弱者，含 4 组 `no_caller_found`）、`87 张无忌`（弱者）、`88 西西卡`（弱者）、`91 宇智波·鼬`（弱者）、`147 天剑 非天`（强者）、`148 黑崎一护`（强者）。
   - 低危（5 名，不含上列 71/85）：`6 吕布`（弱者）、`13 刘备`（强者）、`86 张三丰`（弱者）、`104 天虎令`（强者）、`142 天海麒麟星`（强者）。

## 玩家可见新文字清单

- 无（未新增或修改任何玩家可见界面文字与对话）。

## 验证

- 全部测试均使用 `并行测试.py` 临时独立 `HOME`（隔离 `user://` 存档），未读写本机真实玩家存档。
- **云端 `--affected` 选测通过**（提交 `1ad7890456`，基准分叉点 `ded169432d`）：
  - 306 个受波及场景、7 片，最长一片 19.7 分钟，全数通过；偶发（并行失败、单跑通过，算通过）：`xiyou_tianqi_gongfa_shop.tscn`。
  - 运行页：<https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49758066389>
- **本机专项最新通过结果**（`--jobs 1`，不逾越单机单 Godot 限制；`f48383de7` 至 `HEAD` 仅改动单测 `xiyou_tianqi_t815_canglong_pool.gd`，产品代码 `imported_balance.gd`／`tianqi.gd` 无改动）：
  - `xiyou_tianqi_t815_canglong_pool.tscn`（`1ad789045` `HEAD`）：**33/33**（47 秒）
  - `xiyou_determinism.tscn`（`1ad789045` `HEAD`）：**372/372**（62 秒）
  - 抽卡／苍龙／技能表相关本机专项合跑（`f48383de7`）：`xiyou_tianqi_opening` **94/94**、`xiyou_tianqi_party` **33/33**、`xiyou_tianqi_seed_fix` **77/77**、`xiyou_tianqi_zhengdao_party` **94/94**、`xiyou_tianqi_qiyin_dragon_run` **89/89**、`xiyou_hidden_actors` **32/32**、`xiyou_rift2_canglong` **85/85**、`xiyou_xufeng_release` **28/28**、`xiyou_tianqi_skills` **257/257**、`xiyou_tianqi_trim` **44/44**（同步已包含于 `1ad789045` 云端选测）。
- **非 Godot 静态与工具校验**：
  - `天启篇数据校验.py`：全部通过（退出 0）；`天启篇存档登记.py`：全部通过；`随机守卫.py`：120 脚本无未注明全局随机；`发行空壳.py check`：117 脚本 1285 函数全有；`语法检查.py`：1480 个 `.gd`，0 个问题。
  - 说明：`检查.sh --affected batch/xmas-1216a --cloud` 在「文档与登记」阶段因基线合批已有的 `00_项目管理/交付/luiluu_t808.md` 3 条既有失效链接拦截退出 1，非本分支引入；以上全部校验与 306 个受波及场景均已独立跑过且通过。

## 本分支提交

- `d760c713b` T815：苍龙破晓（146）暂移出启封抽取池（D428）
- `f48383de7` T815：优化抽卡专项测试建档复用，避免重复初始化触发超时
- `2ccea8ca9` T815：修正测试脚本 battle_slots 重置写法（去掉不存在的 helper_slot 属性）
- `fb3699bf4` T815：修正商店过滤与西游购买前断言顺序
- `1ad789045` T815：西游买前断言补足号角 274 所需金币与材料
- （本交付单提交）
