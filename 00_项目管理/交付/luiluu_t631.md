# 交付：luiluu/t631

- 车道／工作者：T631 芙空、咩咩子 K1 骨架（cc，Opus＋medium，P8）
- 状态：进行中

## 变更记录草稿

## 2026-12-01 【cc·T631·未经审查】天启篇芙空、咩咩子 K1 骨架：职业与习得等级表、技能壳、进阶行与歼世资格、超强者名单 17→19（dev.待定）

- 依据：私密设计仓 `重制设定/天启篇_新角色_芙空与咩咩子_设定_v1.8.md`（小A 核过 f8e9a359）1.3 习得等级表、3.8／4.6 进阶、第七节 K1；六维照 v1.1 §8.1。
- 查重：启封占位七人（事项 116，已合）已给 181 芙空、182 咩咩子建了角色号、名字、base_line／six_dim／actor_notes 占位行。本单在它基础上补齐，不另建号；隐藏、不建不存、读档丢弃都照旧走 `XTianqiPlaceholders`。
- 新模块 `modes/xiyou/core/tianqi_duo.gd`（`XTianqiDuo`，开关 `ENABLED`，关掉回到纯占位）：
  - 角色记录：181／182 的占位记录改挂自己的职业 179／180（底子 170 宿傩，主属性物攻）；芙空备注带 `<Replace Attack: 10660>`（银翼突刺替普攻）。
  - 职业 learnings 照 1.3 表里不分方向的部分：芙空 1 级银翼突刺、双翼重击、音速先至、银翼炽息，5 级音速突进，10 级炽息星弹，20 级音爆红光坠星、胸阀蓄压，50 级炽息全开；咩咩子 1 级裂地重掌、猎息追踪、再生棘骨，10 级棘尾横扫，15 级蛮角崩撞，25 级破棘千钧坠，35 级钢棘初生，50 级棘刺硬化。66 级以后为空（测试核了 99 级和 65 级技能相同）。
  - 技能壳 10660～10694（五条悟试炼 10658 之后、技能重构表外新招 10701 之前；号到 10701 以后会把表外新招挤进表内，所以没用更后面的号）：35 个，名字照稿；主动伤害类型 0、没有 effects，被动不带特性。机制归 K2／K3，说明文字归 K7。
  - 芙空 35 级觉醒二选一、65 级终段跟方向走，不进职业 learnings：`BRANCH` 表＋`branch_skills(方向, 等级)` 查表（赤耀 35 级学赤耀过载、音爆环、赤翼光炮，换掉音速突进；暗金刻纹 35 级学暗金刻纹、纹甲、瞬翼连刺、稳压沉息，换掉音速突进、胸阀蓄压；65 级各学燃尽／蚀纹）。方向键、对齐函数、学习入口加门归 K2。
  - 进阶行 Star_ActorAdvanced「Advanced 511～519」：两人都是 30／40／55／60，每次学超越极限 I～IV（1240／1241／1242／1244）＋本阶被动（芙空：翼枪穿甲、顺风入阵、余焰回收、稳压护膛；咩咩子：强敌噬战、碎棘清创、濒死狂棘、破甲重坠）。咩咩子第五次 65 级只学碎棘成钢 10686，不给超越极限；歼世资格字段 `XTianqiDuo.annihilation_ready(s)` 等于进阶 5 次。材料照五条悟四阶那份（第五次同第四次）；天启篇金钱照旧由 `XTianqiMoney.advance_gold` 改写。
- 超强者名单：`skill_rework.json` tiers 超强者加 181、182（17→19；稿里写的 18→20 把另做的轮回者·里德也算进去了）。`XTianqiSkills.tier_of`／`ids` 和 `XTianqi._disabled` 加了两人的分支：没开放（`XTianqiPlaceholders.unlocked`）时档位为空、不进候选池，跟五条悟没解锁「最强之名」时一样；开放后按超强者进炼狱／证道等允许超强者的候选池。解锁条件归 K4，现在只有测试开关能开放。
- 基础表、六维：两人的行仍放在 base_line／six_dim 的 placeholders 段。六维打分.py `--write` 会重写 actors 段，启封数值对账.py 也只读 actors 段，放进去会被冲掉或被算进名额。`XTianqiBase`、`XTianqiSixDim` 对这两人改读 placeholders 段。六维两行跟 v1.1 §8.1 逐格对过：芙空 S／D／SS／A／C／E，咩咩子 S／B／B／B／A／E，总分各 24。base_line 是输出／快、输出／中。
- 西游档零改动：两人照旧 `XTianqiPlaceholders.hidden`；开放了在西游档也是停用、隐藏、XTier 不认、图鉴不列、超强者名单不列，脚本招募取到的是临时对象，不建不存。
- 天启篇数据校验.py：超强者人数 17→19；名单里的 181、182 允许三格写在 base_line.placeholders 段（`DUO_IDS`）。
- 测试：新增 `xiyou_tianqi_duo`（54 项）。`xiyou_tianqi_placeholders` 的记录形状改为认两人的新职业，芙空备注不再要求为空；`xiyou_actor_advanced` 的原版行数排除两人的 9 行，同五条悟。
- 玩家可见：无（两人没开放，天启篇也看不到）。

## 交接板

- 下一步：K2 芙空机制（方向键、对齐函数接 `XTianqiDuo.branch_skills`）、K3 咩咩子机制（歼世触发读 `annihilation_ready`）、K4 解锁（把条件接进 `XTianqiPlaceholders.unlocked`，开放时再把 base_line／six_dim 两行挪进 actors 并跑六维打分）。
- 用户试玩说明：无（没开放）。
- 需要用户决定：无。

## 进度账

- 天启篇新角色芙空、咩咩子：K1 骨架完成（K2～K7 未做）。

## 可优化（流程／工具／效率）

- 建议：技能表外新招从 10701 起，靠 `id >= 表长` 来判断。以后谁往 Skills 表里补号超过 10700，这批新招就会悄悄失效。可以在天启篇数据校验或 XDB 里加一条断言：表长 ≤ 最小表外新招号。本单的专项里已经加了这一条检查（`skill_range_before_new`）。归总装派。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSkills.tier_of` | 10 处（`git grep -nF 'XTianqiSkills.tier_of(' -- '*.gd' \| grep -v ^tests/`）＋文件内 13 处 | 调用方 10 处逐处结论：只对 181／182 加了分支。没开放时返回空，跟改前一样（改前 XTier 不认占位号，也返回空）。开放只有测试开关，所以现有调用方行为不变 |
| `XTianqiSkills.ids` | 3 处（`git grep -nF 'XTianqiSkills.ids(' -- '*.gd' \| grep -v ^tests/`） | 调用方 3 处逐处结论：只在 181／182 的 tier_of 等于这一档时追加，没开放时不追加，结果跟改前一样 |
| `XTianqi._disabled` | 文件内 3 处（`git grep -nE '[^[:alnum:]_.]_disabled\(' -- modes/xiyou/core/tianqi.gd`） | 调用方 3 处逐处结论：181／182 改为只看是否开放（开新局时当前存档还不是天启篇，hidden 不作数，同五条悟）；没开放时停用，跟改前一样 |
| `XTianqiBase.has_actor`／`actor_mult` | 外部 0 处，文件内调用（`git grep -nE '[^[:alnum:]_.](actor_mult\|has_actor)\(' -- modes/xiyou/core/tianqi_base.gd`） | 只对 181／182 多读 placeholders 段；两人没开放时不建角色，临时对象读到也不进战斗 |
| `XTianqiSixDim.of_actor` | 3 处（`git grep -nF 'XTianqiSixDim.of_actor(' -- '*.gd' \| grep -v ^tests/`） | 调用方 3 处逐处结论：只对 181／182 回落到 placeholders 段，其他角色不变；西游档 `active()` 为否，照旧中性 |
| `XDB.table` | 打开 Actors／Classes／Skills／Plugins 表时多调一次 XTianqiDuo 补丁 | 号段都核过没被占：职业 179／180、技能 10660～10694、进阶行 511～519；被占就 push_error 并跳过，不覆盖 |
| `XTianqiDuo.ENABLED` | 新开关 | 专项 `_switch` 关掉后回到占位（职业 11、没有技能壳和进阶行、开放了也不进名单），再开恢复 |

## 验证

- 专项：`xiyou_tianqi_duo` 54/54、`xiyou_tianqi_placeholders` 55/55。
- 邻近选测（本机，并行测试.py）：xiyou_actor_advanced 35/35、xiyou_actor_book 28/28、xiyou_advance_reads 8/8、xiyou_advance_v108 9/9、xiyou_gojo 96/96、xiyou_gojo_trials 163/163、xiyou_hidden_actors 28/28、xiyou_tianqi_actor_book_head 50/50、xiyou_tianqi_advance_horn 9/9、xiyou_tianqi_c_tier 40/40、xiyou_tianqi_pool_text 28/28、xiyou_tianqi_six_dim 69/69、xiyou_tianqi_skill_debt 31/31、xiyou_tianqi_skills 252/252、xiyou_xufeng_rework 65/65。
- `天启篇数据校验.py` 通过；`测试天启篇数据校验.py` 179 项 OK。
- `发行空壳.py check` 退出码 0（XTianqiDuo 在发行包里换成空壳，四个 patch 函数都是空函数）。
- 云端选测：待跑
- 截图：无（没有画面改动）。

## 本分支提交

- b2f588be0 WIP：XTianqiDuo、名单、专项
