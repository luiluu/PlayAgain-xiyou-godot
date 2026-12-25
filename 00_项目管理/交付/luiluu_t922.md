# 交付：luiluu/t922

- 车道／工作者：T922 芙空、咩咩子解锁接线（cc，claude-opus-5-6＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-25 【cc·T922·未经审查】启封：芙空、咩咩子能正式解锁，解锁后进抽人的池子（dev.待定）

- 芙空：炼狱或证道，3 回合内打赢 36 层骑士战。咩咩子：芙空已解锁后，带芙空上场，在炼狱或证道再赢一次 36 层，不限回合。首次决战和大厅里的再挑战都算。
- 「3 回合」是暂定数，写在 `tianqi_data/rewards.json` 的 `unlocks.fukong.max_rounds`，图鉴文字跟着它变。最后的数等 T890 全员重新量后由协调定，只改这一处。
- 记录在全局配置 `codexTianqiUnlocks`，跨存档。两人的规则写在同一张表，结算只有一份代码（新文件 `core/tianqi_unlock.gd`），五条悟的出战名单也改成读它。
- 中途倒下、换下、证道助力位换上来的都算上过场；助力位一直没换上来的不算。解锁芙空的那一场不会同时解锁咩咩子。
- 解锁后只进池子，不直接入队：九死起的随机阵容和通关抽角色能抽到，权重照现有超强者。没解锁时哪里都看不到，同种子的随机结果和原来一样。
- 图鉴剪影下加一行解锁条件；解锁时弹一句提示。
- 数据校验里写死的「超强者 17 人」改成跟六维表逐个对名单，多一个、少一个、重复都报错；另加两人解锁规则的检查。
- 验证：专项 `xiyou_tianqi_t922_unlock`、`xiyou_tianqi_t922_unlock_pool`；截图在 `00_项目管理/交付截图/luiluu_t922/`。

## 交接板

- 下一步：T890 量完后定芙空的回合数。
- 用户试玩说明：炼狱 36 层 3 回合内打赢，会提示「芙空已解锁」，之后开新局、通关抽角色能抽到。图鉴里能看到两人的解锁条件。
- 需要用户决定：只搬存档、不搬设置文件（`options.json`）换机器时，芙空、咩咩子会当成没解锁，存盘后两人的等级和装备就没了。五条悟同样情况只是挪进角色仓库，等级还在。这是占位角色原有的读档规则（T706、T937），这次没动，因为要改存档规则。建议：改成跟五条悟一样，留着等级，等重新解锁再取出。

## 进度账

- 无变化

## 可优化（流程／工具／效率）

- 建议：同一个进程里把 `XTianqiPlaceholders.ENABLED` 从开改成关，已经补进表的占位记录会混进弱者池（181、182、184～187）。游戏里开关开机就定，碰不到；写专项时别拿它当基线。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiPlaceholders.formally_unlocked` 改成真看记录 | 调用方 4 处逐处结论（`git grep -n 'XTianqiPlaceholders.formally_unlocked(' -- '*/modes/*.gd'`，另有本文件内 3 处） | `tianqi_reid.gd`：183 没有规则，恒为否，里德不放开；`tianqi.gd`、`tianqi_skills.gd`、`tianqi_unlock.gd`：本单新加 |
| `XTianqiSkills.ids` 加芙空、咩咩子 | 调用方 3 处逐处结论（`git grep -n 'XTianqiSkills.ids(' -- '*/modes/*.gd'`） | `tianqi.gd` 候选池、抽取池各 1 处，再过一遍 `_disabled`；`tianqi_trim.gd` 投影名单，解锁后多列两人。没解锁时结果不变 |
| `XTianqi._disabled` | 调用方 2 处逐处结论（`git grep -n '_disabled(id)' -- '*/core/tianqi.gd'`） | 两处都是抽人用；两人只看正式解锁，本机自选照旧另加 |
| `XBattleLogic` 的开战、换人、`end_battle` 各加一行 | 全工程共用 | 西游档开战时清空记录就返回，收场和换人都不记；不取随机数 |
| `XGojo._fighters` 搬到 `XTianqiUnlock.starters` | 调用方 1 处逐处结论（`git grep -n 'XTianqiUnlock.starters' -- '*/core/gojo.gd'`） | `strongest_check`；仍只看开战时在场的人，五条悟的条件没变 |
| 新开关 `XTianqiUnlock.ENABLED` | 本文件内 3 处 | 关掉＝没人能解锁，也当作都没解锁；配置里的记录不动 |

## 验证

- 本机专项 15 场全过：`xiyou_tianqi_t922_unlock` 37/37、`xiyou_tianqi_t922_unlock_pool` 46/46、`xiyou_gojo` 112/112、`xiyou_tianqi_placeholders` 55/55、`xiyou_book_placeholder_t706` 76/76、`xiyou_tianqi_t937_local_pick` 98/98、`xiyou_tianqi_rewards` 81/81、`xiyou_tianqi_skills` 257/257、`xiyou_config_transfer` 67/67、`xiyou_tianqi_weak_clear` 46/46、`xiyou_tianqi_summit` 78/78、`xiyou_tianqi_actor_quality` 39/39、`xiyou_tianqi_opening` 94/94、`xiyou_determinism` 372/372、`tianqi_jinran_material` 21/21
- 反证：`反向验证清单/luiluu_t922.json` 18 条、`luiluu_t922_pool.json` 13 条，撤掉都会红。「不写盘」第一次没红，补了 `persist.mark_writes` 后单独重跑红了
- 没解锁时与原提交 60f08b574 对照：随机阵容、抽取、候选池、更衣、超强者名单五项哈希全同
- 天启篇数据校验、它的 301 个测试、语法检查、工具回归、回退开关覆盖、发行空壳 check：全部通过
- 云端选测：没跑云端：改了战斗核心，选测判定远超 60 场，留给合批
- 截图：解锁提示、图鉴条件（新旧界面）、随机阵容抽到两人（炼狱，种子 272），各电脑 1280×720 和手机 2340×1080 一张，都放大看过；旧界面图鉴的手机图存出来是 1920×1080（那一页不铺满横屏）

## 待交叉核查

- 重点：`core/tianqi_unlock.gd` 的结算、`battle_logic.gd` 三处接线、`tianqi_skills.gd` 的 `ids`、`tianqi.gd` 的 `_disabled`。
- 文字（待小A 审，T930 里没有这几句）：
  - 提示：「芙空已解锁：之后天启篇的候选池里会出现芙空。」咩咩子同句换名。五条悟那句前面还有一句他本人的台词，这两人没有定稿台词，没写。
  - 图鉴：「解锁条件：于炼狱或证道难度 3 回合内击败 36 层骑士」「解锁条件：解锁芙空后，携芙空上场，于炼狱或证道难度击败 36 层骑士」
- 称号：两人都没有定稿，选人页留空。

## 本分支提交

- 7f8014510 解锁规则、进池、图鉴条件、校验、专项（WIP）
- 35ec006c4 专项拆两个场景、反证清单、截图（WIP）
- 其后一条：补落盘断言、重截图、交付单
