# 交付：luiluu/t642

- 车道／工作者：T642 T628 K-B 全体招主副分算（cc，Opus＋medium，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【cc·T642·未经审查】天启篇全体招主副分算（玩家选主目标）（dev.待定）

依据：设计仓 `重制设定/天启篇_超强者系数口径_T628_v1.1.md` 第一节 1.2「全体招两种写法」、第六节第 8 件选 (a)、第七节 K-B 行（Kyo 12-01 事项 125「全按推荐」）。只做机制，数值留给 K-C（T643，协调 12-01 定 A）。

- **数据**：`skill_rework.json` 技能行 `damage.sub_coef`（副目标系数，数字，写法同 `coef`：整数或小于 1 的整数百分比，0＜sub_coef≤coef）。对敌方全体（scope 2）的招，`coef` 只给主目标，其余每个敌人按 `sub_coef` 算；属性、条件、等级缩放、专属倍率、单段上限同一口径，只换系数（单段上限对副目标按副系数判）。tune 覆盖层里写也认（`spec()` 读合并后的）。
- **没写 sub_coef 时**：照旧每个敌人同一系数（coef）、不弹选主目标、AI 照旧不给目标；现表没有任何一招写了它，所以本单合进去游戏里看不出变化，K-C 填了数才生效。
- **主目标怎么定**（`XTianqiSkills.main_of`）：
  - 玩家手动：`BattleScene._pick_target` 对写了副系数的全体招进选敌（攻击指令不强制确认时也进），全体高亮、指着的那个闪红（借妖族猎物的画法），点的那位作为行动目标传给 `execute`；
  - 我方智能 AI：`XSmartAI.score_candidate` 先按每位吃副伤算分，再挑「吃主伤比吃副伤多出来的收益」最大的那位当主目标（副伤已经打得死的残血不挑），作为行动目标返回；
  - 敌人：照单体招点名（`XBattleLogic._random_target`：嘲讽率、烙印仇恨、战商权重都算），取一次 `target` 随机数；
  - 我方没指定的（挂机预定招、强制行动等）：首领优先，再按主目标系数预演伤害取最高、并列取靠前（同妖族猎物，不取随机数）；
  - 只剩一个目标就是它。
- **生命周期**：`execute`（序列路、普通路）选完目标后 `set_main` 记下；追加释放（`_cast_run`）的全体招沿用同一次行动的主目标（还活着、在目标里），否则重定；`act` 收尾 `clear_main` 清掉，战斗结束 `finish` 全清。没记的（AI 预演、伤害预览）一律按主目标系数。
- **校验**：`天启篇数据校验.py` 加 `sub_coef_rules`（接进 skill_rework 规则自检）：大于 0、不超过 coef、整数或整数百分比、副系数×权重同查、不能和 flat 同写、范围要是 scope 2（行上没写看原表）。
- **只在天启篇**：`splits()` 要 `cards_on()`（`XTianqi.active`），西游档同一份表也不分主副；`battle_scene.gd`／`smart_ai.gd`／`battle_logic.gd` 新加的分支都先过 `XTianqiSkills.splits()`，西游档恒假，零改动。
- **开关**：`XTianqiSkills.MAIN_SUB`（默认 true；false 回到旧样：全体同系数＝coef、不选主目标、AI 不给目标）。这是新机制的开关不是优化，没登记 O 号。
- 专项 `xiyou_tianqi_main_sub`（新，41 条）；`测试天启篇数据校验.py` 加 `SubCoef` 5 条。
- 玩家可见：暂无（现表没有招写副系数；K-C 落表后，写了副系数的全体招施放时要先点一名敌人当主目标）。

## 卡面写法（待小A 文字审）

本单没改任何卡面（表里没有招写副系数）。给 K-C 落表用的写法草稿，**请小A 定稿**：

1. 伤害行（现有全体招写「伤害：每个敌人 魔法攻击×1.8」）改成：
   `伤害：主目标 魔法攻击×A，其余每个敌人 魔法攻击×B`
   多段的照现有写法带段数：`伤害：主目标每段 物理攻击×A（三段），其余每个敌人每段 物理攻击×B`
2. 要不要再加一行效果说明（二选一，倾向 b）：
   a. 不加，靠「主目标」三个字；
   b. `效果：施放时选一名敌人作主目标`
3. 「主目标」这个词：另一个候选是「首要目标」，倾向「主目标」（和设计稿、代码同名；现表卡面已有一处「主目标以外的敌人吃20%」的用法）。

选目标时画面上没有新文字（只有闪红标记），不涉及别的玩家可见字。

## 交接板

- 下一步：K-C（T643）按第二节纸面目标给米拉、渡鸦、饿狼、奈叶、钟离、狂刀、里德的全体招填 `damage.sub_coef`（÷2.5 落表），同时按小A 定稿改卡面伤害行。
- 用户试玩说明：本单合进去看不出变化（没有招写副系数）。
- 需要用户决定：无

## 进度账

- 无（机制卡，K-C 落表后才计）

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSkills._formula`（加副系数分支） | 8 处（`git grep -nE '[^_[:alnum:]]_formula\(' -- 'modes/*.gd'`），经 `formula`／`attack1_formula` 等 63 处外部调用 | 调用方 8 处逐处结论：只有 `d.has("sub_coef")` 且招 scope 2 且这一位不是已记的主目标才换系数；现表没有 sub_coef，全部调用结果逐位不变；`attack1` 的 ATTACK1_SPEC 没有 sub_coef 不受影响 |
| `XTianqiSkills._cast_run`（开头加 `_cast_main`） | 经 `_cast` 16 处（`git grep -nE '[^_[:alnum:]]_cast\(' -- 'modes/*.gd'`） | 调用方 16 处逐处结论：`_cast_main` 先问 `splits(cast)`，没写副系数的招直接返回，不取随机数、不改目标 |
| `XTianqiSkills.finish`（加 `_mains.clear()`） | 1 处（`battle_logic.gd` 战斗结束） | 调用方 1 处逐处结论：只多清本单的表 |
| `XBattleLogic._execute_body`（两条路各加 `set_main`） | `execute` 8 处（`git grep -nE '\.execute\(\|[^_.[:alnum:]]execute\(' -- 'modes/*.gd'`） | 调用方 8 处逐处结论：`set_main` 先问 `splits`，不分主副的招返回 null、不取随机数；序列路把 `_guided_targets` 结果先存局部再遍历，次数和顺序不变 |
| `XBattleLogic.act`（追加释放之后加 `clear_main`） | — | 只删本单的表项 |
| `XBattleScene._pick_target`（加 `main_pick`） | 23 处（`git grep -nE '_pick_target\(' -- '*.gd'`，含测试和四骑士同名静态函数） | 调用方 23 处逐处结论：`main_pick` 为假时各分支与原来逐字等价（`prey_pick or main_pick` 退化成 `prey_pick`）；为真时返回点的敌人，上层 `[entry, target]` 照常传 `act` |
| `XSmartAI.score_candidate`（全体招主副估分） | 14 处（`git grep -nE 'score_candidate\(' -- '*.gd'`） | 调用方 14 处逐处结论：新分支要 `for_all` 且对敌且伤害类型 1／5 且 `splits(rec)`；不满足时分数、目标与原来一样 |
| 新开关 `XTianqiSkills.MAIN_SUB` | 专项 `_edges`／`_smart_ai` 设 false 测过 | 默认 true |

注意（给核查）：主目标作为 `chosen` 传进 `execute` 后，屠苏、云裳、璇的几个包装（`XTusu.targets`、`XYunshang.targets`、`XXuanBattle.start_action`）会看到一个敌人当 chosen；它们只认自己的专属招，现在不会碰到。K-C 若给这几人的全体招写副系数要回头看。镜像反射回自己的那一下按副系数算（自己不是主目标）。

## 验证

- 新专项 `xiyou_tianqi_main_sub` 41/41（本地 `--headless --audio-driver Dummy`）。
- 本地选测 9 个场景全过：`xiyou_tianqi_main_sub xiyou_tianqi_skills xiyou_tianqi_smart_ai xiyou_tianqi_smart_ai_eval xiyou_battle_ui xiyou_determinism xiyou_race_battle xiyou_tianqi_weak_b1 xiyou_tianqi_enemy_ai`（228 秒）。
- `天启篇数据校验.py` 全部通过；`测试天启篇数据校验.py` 184 条 OK；`工具回归.py` 全部通过（190 秒）；`语法检查.py` 0 问题。
- 云端选测：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46671922954 （提交 2bc92e2ce4，基准 0ae4dc7a03，557 个场景 16 片全过，`gh run watch` 前台等完）。
- 截图：无（选目标画面的检查在专项里断言状态；按派单一律 headless，不出图）。

## 本分支提交

- 6a44754a7 主体：damage.sub_coef、主目标选取、校验、专项
- 2bc92e2ce 专项 uid
