# 交付：luiluu/t887

- 车道／工作者：T887 技能等级的升级次数、存次数、起步等级，加护盾招（方案 v0.3 的 S2 余下部分，cc，claude-opus-5-6＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-24 【cc·未经审查】T887 技能等级：升级次数表、存次数、起步等级、护盾招（默认关）（dev.待定）

- 依据：私密仓 `重制设定/启封_技能等级重做_v0.3.md` 2.2、2.3、5.2、卡 S2；D498、D500；护盾招是总协调 12-24 定的，数随 T890 可调。只管启封，西游档不动。
- **总开关还是 `XTianqiSkillLevel.ENABLED`，默认关**，新增两个分开关 `USES`（次数和存次数）、`START`（起步）。护盾招跟 `XTianqiSkillPeak.ENABLED`。
- 次数：升到 1～4 级每级 6 次，5～10 级每级 12 次。另有公式的招和渡鸦也用这张表。
- 存次数：到上限后接着记，最多存 12 次；层数一抬立刻升一级，次数归 0。
- 起步：第一次入队的人、队里的人新学会的招，从当前上限 −3 起步，开局 1 级。已有记录的招不变。
- 护盾招（10 个技能号）：11 级起每级盾量 +5%。13 级时，计回合的盾多持续 1 回合，不计回合的盾量再 +10%；原来 13 级多省的那档消耗换成这一样。
- T884 复核的两处尾巴一并收了：号卷六号免耗的回合不再误算成「没有消耗」多回 TP；露茜「催花」结清治愈之歌时算上 11～13 级。
- 存档不加新键：等级和次数还是记在 T869 的归并记录里，旧记录一个字不改。
- 玩家可见：无（默认关）

## 交接板

- 下一步：小A Neon high 复核（甲档）。T884、T886 已在 main（dev.1097），本分支含的就是它们核过的头，可以直接合。
- **总开关谁开、什么时候开**：总装开，和 T884 交付单写的同一次。现在一共三个要一起改成 `true`：`XTianqiSkillLevel.ENABLED`、`XTianqiSkillAffix.ENABLED`、`XTianqiSkillPeak.ENABLED`。改完 `xiyou_tianqi_skill_uses` 等几个专项里的 `default_off` 会红，要一起改。
- 用户试玩说明：无
- 需要用户决定：无

### 界面读哪里（T886）

- 已存几次：`XSkillMastery.uses(人, 技能号)`；升一级要几次：`XSkillMastery.usage_max(人, 技能号)`。就是 T886 已经在读的两个，那边不用改。
- 护盾招的「极限效果」一行和盾量数字，我直接接在 `tianqi_skill_text.gd` 上了，所以先合了 T886。

### 用途切到 T897 的接法

用途只在 `XTianqiSkillPeak.role_of` 一处问，现在返回归并表的类别。T897 合进来后把函数体换成：

```gdscript
	return {"heal": HEAL, "revive": REVIVE, "support": FUNCTION}.get(XTianqiSkillCategory.role_of(a, skill_id), XTianqiSkillLevel.type_of(a, skill_id))
```

伤害招还要按档次分余势，所以仍问 `type_of`。T897 新归辅助的 5613、6034、6035 都不给盾，护盾名单不用改。**这一句没跑过**，合的时候要跑 `xiyou_tianqi_skill_peak`、`xiyou_tianqi_skill_uses`。

### 我定的几处（稿里没写或没写细）

- **谁算「新入队」**：还没有等级记录的招才给起步。离队再回来不会再抬。一直没入队的人先不记，入队那一刻才按当时的上限给。
- 旧档里在队、但从没用过的招还是 0 级；这人离队再入队时会拿到起步等级。
- 普攻也有起步等级。甚尔的几把咒具各自起步；宿傩读来源招的几招不单独给。
- 起步不弹升级提示，抬上限时升的那一级照常弹。
- 装备、法宝临时给的招不算「学会」，没有起步，从 0 级练。被动不记。
- 旧档高过上限的招也能存次数，等上限追上再升。
- 旧档按老公式攒的次数比新表多的（渡鸦最多），不削，下次用这招就升一级。
- 存满后再抬几层也只升一级。
- `USES`、`START` 要 `GROUPS` 开着才算数：只写归并记录，关掉总开关才能原样还原。
- 护盾招的加成不看是不是主动放的那一次，额外行动放的也涨。

### 护盾招

名单和找法见 [护盾招名单](../../03_再刷重制_Godot/04_验证/T887_次数起步/护盾招名单.md)。两件事请知道：

- 屠苏「铸环守」、璇「璃壁」冷却 3 回合，13 级护盾也是 3 回合，能一直接上。盾每回合衰减 25%，第 3 回合只剩五成多。
- 云霄「黄庭圣经」归治疗，附带的 20% 护盾不随等级涨。

### 没做

- T881 没合进来，三个总开关加 T881 一起开的组合没测。
- 实机手感没测。

## 进度账

- 无

## 可优化（流程／工具／效率）

- 建议：专项里超强者要用炼狱难度开局。剑仙难度会悄悄把他们挪出出战栏，测试放的其实是别人的招，断言又可能照样绿。我写号卷和护盾的断言时都踩过。

## 优化登记草稿

（无）

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XState.set_variable` | 游戏 49、测试 1041（`git grep -nE '\.set_variable\(' -- '*.gd'`） | 只在写变量 20（层数）时多调一次 `settle`；它先判是不是当前存档、开关开没开，西游档立刻返回 |
| `XState.add_actor` | 游戏 17、测试 783、验证和工具脚本 11（`git grep -nE '\.add_actor\(' -- '*.gd'`） | 真入了队才多调一次 `joined`，开关关着立刻返回 |
| `XActor.learn_skill` | 游戏 60、测试 643、验证和工具脚本 7（`git grep -nE '\.learn_skill\(' -- '*.gd'`） | 末尾多调一次 `learned`；只认当前存档里在队的那个人，预览副本、读档中的角色不算 |
| `XSkillMastery.set_uses`、`usage_max`、`all_actions_end` | 游戏 1＋2＋1、测试 2＋10＋8（`git grep -nE 'XSkillMastery\.(set_uses\|usage_max\|all_actions_end)\(' -- '*.gd'`） | 签名没改。敌人、西游档、内部追加招走原来的路 |
| `XTianqiSave.after_load` | 游戏 1、测试 5（`git grep -nE 'XTianqiSave\.after_load\(' -- '*.gd'`） | 末尾多调一次 `settle`，幂等 |
| `XTianqiSkills.after_formula`、`XSmartAI.tq_shield` | 游戏 1＋2、测试 4＋3（`git grep -nE '(XTianqiSkills\.after_formula\|tq_shield)\(' -- '*.gd'`） | 盾量乘 `shield_mult`，关着乘 1；实打和自动战斗估的是同一个数 |
| `XGuyu._special`、`_grant_shield` | 游戏 1＋1、测试 0（`git grep -nE '(_special\(logic\|_grant_shield\()' -- '*.gd'`） | 各加一个有默认值的参数 |
| `XTusu.user_effect`、`XXuanBattle.user_effect` | 只改铸环守、璃壁那一行 | 关着乘 1、加 0 回合；西游分支的量没动 |
| `XTianqiSkillPeak.cost_rate`、`top_saving`、`effect_kind` | 游戏 3＋1＋1、测试 10＋0＋0（`git grep -nE '(cost_rate\|top_saving\|effect_kind)\(' -- '*.gd'`） | 只有护盾名单里的招 13 级少省一档 |
| `XTianqiWeakB2.settle` | 游戏 1、测试 2（`git grep -nE 'XTianqiWeakB2\.settle\(' -- '*.gd'`） | 乘 `dot_mult`，没有几级挂的记录就是 1 |

## 验证

逐场跑的，每次一个 Godot，都带 `--audio-driver Dummy`。24 场全过，没有脚本报错。

| 场景 | 通过 |
| --- | --- |
| `xiyou_tianqi_skill_uses`（本单新专项） | 73/73 |
| `xiyou_tianqi_skill_level` | 57/57 |
| `xiyou_tianqi_skill_peak` | 98/98 |
| `xiyou_tianqi_skill_text` | 85/85 |
| `xiyou_tianqi_skill_affix` | 98/98 |
| `xiyou_tianqi_weak_b2` | 61/61 |
| `xiyou_tianqi_weak_f3` | 31/31 |
| `xiyou_tianqi_trumpet` | 161/161 |
| `xiyou_tianqi_fukong_k2`、`k3` | 63/63、83/83 |
| `xiyou_tianqi_t850_old_skills` | 55/55 |
| `xiyou_tianqi_ma_spar` | 99/99 |
| `xiyou_tianqi_save` | 82/82 |
| `xiyou_tianqi_skills` | 257/257 |
| `xiyou_tianqi_smart_ai` | 95/95 |
| `xiyou_smart_ai` | 5355/5355 |
| `xiyou_skill_mastery` | 306/306 |
| `xiyou_guyu_battle` | 1638/1638 |
| `xiyou_tusu_battle` | 4977/4977 |
| `xiyou_xuan_battle` | 272/272 |
| `xiyou_raven_battle` | 368/368 |
| `xiyou_toji` | 75/75 |
| `xiyou_determinism` | 372/372 |
| `xiyou_test_mode` | 88/88 |

- 语法检查 1603 个脚本 0 问题；发行空壳核对通过；天启篇数据校验和它自己的测试通过。
- 工具快速回归全过，那次跑在最后两次小改之前，之后没再动工具。
- 中途红过 3 处，都已修：谷雨那条夹具的储备给多了，顶到盾量上限；`skill_affix` 有 2 条因为起步等级变了，那一段改成关着起步跑。

**没跑的**：没跑云端，总协调定了近千场整套回归留给合批；没和 dev.1097 合起来跑过（自检确认没有冲突）；`--oracle`；关掉总开关后和 main 的逐点数值对照没有单独量，靠的是 `skill_uses` 里关着的断言和上面这些场景在默认关下全过。

「挂机、打野、首领都记」没有分场测：记次数只有 `battle_logic.gd` 收行动时调 `all_actions_end` 这一处，不分是哪种战斗，专项只在一场普通战斗里实打过（`battle_counts_and_banks`），切磋不记有单独断言（`spar_not_counted`）。

## 数值报告：逐种子分布（跑了多种子测量才写）

没做多种子测量。护盾量是定值，逐招实打的数在专项 `shield_*` 里。

## 本分支提交

- 见 `git log 6bc652803..luiluu/t887`
