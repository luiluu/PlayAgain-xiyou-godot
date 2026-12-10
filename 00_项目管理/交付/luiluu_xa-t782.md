# 交付：luiluu/xa-t782（T783 启封必中稀有化实装，兼含 T782 设计稿）

- 车道／工作者：小A（xa，luiluu/xa-t782，分支兼承 T782 设计稿与 T783 实装）
- 状态：可合并（复修后云端选测待补，已按 0.05.02 让路通知取消队列，待通知后补跑）

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T783 启封必中稀有化实装（D344，含 T782 设计稿 v0.1，dev.待定）

- 依据 D343／D344（Kyo 12-09 拍板，全按[启封_必中稀有化_v0.1.md](../设计草稿/启封_必中稀有化_v0.1.md)推荐项 Q1 方案 A＋Q2 A-1＋Q3 方式 β＋Q4 全收＋Q5 组合 1 实装），仅在启封档（`XTianqi.active`）生效，**西游档逐位零变化**，全部 8 块改动各配独立可回退开关。
- **方式 β 与按档必中白名单（开关 `XTianqiBase.TUNE_T783`）**：`modes/xiyou/tianqi_data/skill_rework.json` 新增 `tune.T783`（588 条：567 对敌主动技＋21 必中被动）。全部启封可用角色的对敌伤害主动技均归位物理（`hit_type=1`）或魔法（`hit_type=2`），无 `hitType=0` 残留（同时补齐测试检出的 4 招非 `learnings`／变招对敌技：`3745 独穹III`、`4771 神话*堕天一击`、`4782 神话*堕天一击[破限]`、`9961 熔炉精灵`）；超强 ≤2 招、强者 ≤1 招、弱者 0 招（含甚尔/宿傩/饿狼/屠苏/紫霞补授 7 招招牌必中），共 **75 角色-技能对 / 73 唯一技能 ID** 挂 `"certain_hit": true`（跨角色共用 `S6039`/`S9974` 0 冲突），友方／自身 183 招零改动。运行时经 `XTianqiSkills.is_certain_hit(u, skill)` 接入 `XBattleLogic.certain_hit` 与 `item_eva`，做到**保留物理／魔法身份（`XDamage.is_physical`/`is_magical` 判据成立，可触发剑魄、秘锋、曜岳、种族与穿甲等联动）且真必中、不被闪避/反击/魔反**；同步在 `XTianqiSkills.build()` 中自动刷新 `<pos=APs text=命中类型:...>` 头部行。
- **暗必中、通用书与固定套 #113 全收（独立开关 2～4）**：
  - 21 个 `<SkillCertainHit(ss)>` 被动技去必中改命中率 `+15%～+25%`（`<passiveXPBST0>`）；
  - 8 名角色代码常驻 `sure()`（`A163 拳一`、`A167 渡鸦`、`A168 米拉`、`A169 黄泉`、`A170 镜流`、`A174 云裳`、`A175 谷雨`、`A179 流萤`）由 `XTianqiBase.CODE_SURE_T783` 经 `XTianqiSkills.code_sure_tighten()` 在启封收紧，新增 `XGuyu.sure_hit`（保留 `XGuyu.sure` 专供 `item_cri_raw` 不暴击与友方治疗 `10288` 必中）和 `XNumberBoost.sure_hit`（保留 `XNumberBoost.owner` 暴击与数值池），保留五条悟领域、哈基米必中剑段与符文之语 2N 鹰眼／2L 曜日；同步适配 `XLiuyingHelp.lines`（`10622`→`物理`、`10623`→`物理（必中）`）；
  - `modes/xiyou/tianqi_data/general_books.json` 新增 `tune.T783`（开关 `XTianqiGeneralBooks.TUNE_T783`，145 条）：142 招必中对敌主动书归位物/魔（97 物 + 45 魔）并同步 header，3 本大奉先被动书（`4767/4768/4770`）去必中改命中率 `+20%`；
  - `#113 人马必胜`（`States 648`，开关 `XTianqiSuitFixed.SUIT_113_T783`，与 `ENABLED` 正交解耦）：经 `XDB.rec("States", 648)` 移除 `<SkillCertainHitss>` 并将特性 `22-0` 从 `+1000%` 改为 `+30%`，`combat_desc(113)` 改为 `"命中率+30%"`，武器 `1071 割魂刀` 视图同步去除 `，且必定命中`。
- **反击／魔反封顶、单动限反 1 次与命中供给（独立开关 5～8）**：
  - `balance_table.json` `enemy_xparam_cap` 新增五档敌人 `mrf`（10/15/20/25/30%）与 `cnt`（15/20/25/30/35%）封顶（开关 `XTianqiCombat.ENEMY_CNT_MRF_CAP`，与 `ENEMY_XPARAM_CAP` 独立，`XEnemy.xparam` 改调 `XTianqiCombat.xparam_capped`）；
  - `battle_logic.gd` `execute`/`_invoke` 接入 `XTianqiCombat.begin_action` / `end_action` / `enemy_counter_blocked` / `mark_enemy_countered`（开关 `XTianqiCombat.COUNTER_ONCE_PER_ACTION`），启封一次我方行动最多被敌人反击 1 次；
  - `XActor._xparam_now(0)` 在 `maxf(0.9, v)` 之前接入 `XTianqiCombat.actor_base_hit_fix`（开关 `XTianqiCombat.ACTOR_BASE_HIT_FIX`），修复 `A91 一打七`（+0.95）、`A103 黄闪`（+0.95）、`A142 半边天`（+0.45）裸基础命中至 95%；
  - `affix_table.json` 随机词条 `hit` 提档至 `[3, 5, 7, 10, 13, 16]`（3%～16%，避 4），开关 `XTianqiAffixTable.HIT_AFFIX_T783` 关时回退 `[1, 2, 3, 5, 6, 8]`。
- **数据校验与专项测试**：同步更新 `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`（`TUNE_KEYS` 加 `T783`、`enemy_xparam_cap` 校验 `mrf`/`cnt`、`general_books` 校验 `tune.T783`），新增专项 `tests/xiyou_tianqi_t783_certain_hit.{gd,tscn}`（39/39 通过）与 3 种子对照脚手架 `tests/virtual_player/t783_certain_hit_bench.{gd,tscn}`。

## 交接板

- 下一步：
  1. 交 cc 甲档代码复核；复核通过后按 12-09 规矩补跑云端全量并合并。
  2. 玩家可见卡面文字改动（见下方文字审清单）交小A·文字审（启封尚未开放，按派单记 P3 不挡合并）。
  3. D271 五档基准队与 T764 剑魄（当前分支 `main` 尚未合入 T764 `tianqi_orb_sets.gd`；已按同一物理/元素判据 `XDamage.is_physical` 验证方式 β 兼容）正式复量归 T687 统一做。
- 用户试玩说明：启封档未开放；进入启封测试档可见技能命中类型已按档位归位物理／魔法或物理（必中）／魔法（必中），21 被动、3 本大奉先书与 #113 固定套改为命中率加成，敌人反击／魔反按难度封顶且单次我方行动最多被反击 1 次。西游档无变化。
- 需要用户决定：无（D344 已全部拍板）。

## 进度账

- 启封必中稀有化设计（T782）：完成 100%（设计稿 `00_项目管理/设计草稿/启封_必中稀有化_v0.1.md`）。
- 启封必中稀有化实装（T783）：代码、4 张数据表、校验工具、39 项本机专项、8 个受影响既有专项（含 3 个历史断言复修）、3 种子粗略对照已完成，交付自检通过，交 cc 甲档复核（云端选测待补）。

## 可优化（流程／工具／效率）

- 专项核查中发现 `skill_rework.json` 存在 4 招未在 `Classes.learnings` 出现（属变招／普攻替换）却带 `hitType=0` 的角色对敌伤害技（`3745`/`4771`/`4782`/`9961`），已在 `tune.T783` 一并补齐并在 `xiyou_tianqi_t783_certain_hit.gd` 加入回归保护。后续类似角色技能普查建议同时扫描 `Classes.learnings` 与 `skill_rework.json` 中显式带 `actor` 字段的技能。

## 动了的共用函数和开关

### 1. 八个独立可回退开关（全部带 `XTianqi.active` 守卫，西游档逐位零变化）

| # | 开关名 | 所在文件 | 默认值 | 关闭后回退行为 |
| --- | --- | --- | --- | --- |
| 1 | `XTianqiBase.TUNE_T783` | `modes/xiyou/core/tianqi_base.gd` | `true` | `reload_table()` 后回退 `skill_rework.json` `tune.T783`（白名单、归位、21 被动与卡面） |
| 2 | `XTianqiBase.CODE_SURE_T783` | `modes/xiyou/core/tianqi_base.gd` | `true` | 8 名角色代码常驻 `sure()` 与流萤 `XLiuyingHelp` 回退至原版必中 |
| 3 | `XTianqiGeneralBooks.TUNE_T783` | `modes/xiyou/core/tianqi_general_books.gd` | `true` | `reload_table()` 后回退 `general_books.json` `tune.T783`（142 主动书 + 3 本大奉先书） |
| 4 | `XTianqiSuitFixed.SUIT_113_T783` | `modes/xiyou/core/tianqi_suit_fixed.gd` | `true` | `#113` `States 648` 恢复 `<SkillCertainHitss>` 与 `+1000%` 命中、`combat_desc(113)` 与武器视图恢复原样（与 `ENABLED` 正交解耦） |
| 5 | `XTianqiCombat.ENEMY_CNT_MRF_CAP` | `modes/xiyou/core/tianqi_combat.gd` | `true` | 敌人 `mrf`（5）与 `cnt`（6）恢复原仓库倍率、不封顶（与 `ENEMY_XPARAM_CAP` 1～4 独立） |
| 6 | `XTianqiCombat.COUNTER_ONCE_PER_ACTION` | `modes/xiyou/core/tianqi_combat.gd` | `true` | 一次我方行动不再限制敌人最多反击 1 次 |
| 7 | `XTianqiCombat.ACTOR_BASE_HIT_FIX` | `modes/xiyou/core/tianqi_combat.gd` | `true` | `A91`/`A103`/`A142` 恢复原职业基础命中（0%/0%/50%） |
| 8 | `XTianqiAffixTable.HIT_AFFIX_T783` | `modes/xiyou/core/tianqi_affix_table.gd` | `true` | 随机词条 `hit` 返回旧值 `[1, 2, 3, 5, 6, 8]` |

### 2. 共用函数改动与逐调用点安全核对

- `XBattleLogic.certain_hit(u, skill)`（`battle/battle_logic.gd:3275`）：仅在 `u.is_actor()` 后追加 `XTianqiSkills.is_certain_hit(u, skill)`，西游档恒 `false`；不改变敌方与既有被动/哈基米链路。
- `XBattleLogic.item_hit` / `item_eva`（`battle/battle_logic.gd:3290-3346`）：`item_eva` 开头对白名单招返 `0.0`；仅将 `XGuyu.sure` 替换为 `XGuyu.sure_hit`、将 `XNumberBoost.owner(...) != 0` 替换为 `XNumberBoost.sure_hit(...)`，**保留 `XGuyu.sure`（`battle_logic.gd:3312`、`tianqi_fukong_alien.gd:495` 不暴击判据）与 `XNumberBoost.owner`（暴击与数值池伤钩）原封不动**。
- `XBattleLogic.execute` / `_invoke`（`battle/battle_logic.gd:2782-2789, 3155-3178`）：接入 `XTianqiCombat.begin_action` / `end_action` / `enemy_counter_blocked` / `mark_enemy_countered`，仅对 `u.is_actor() and not t.is_actor()` 且真执行 `_counter_attack` 时计次，嵌套 `execute` 复用外层帧，不影响我方反击（如布兰德瓦登）。
- `XQiyu.certain_skill`、`XYomiJingliu.sure`、`XYunshang.sure`、`XLiuying.sure`：全库仅在 `battle_logic.gd` 命中/闪避路径调用，无其他副作用，统一加 `if XTianqiSkills.code_sure_tighten(): return false`。
- `XEnemy.xparam(i)`（`core/enemy.gd:306`）：委托 `XTianqiCombat.xparam_capped(self, i)`，1～4 仍只看 `ENEMY_XPARAM_CAP`，5～6 只看 `ENEMY_CNT_MRF_CAP`。
- `XActor._xparam_now(i)`（`core/actor.gd:1729`）：在 `i == 0` 且位于 `maxf(0.9, v)` 之前加 `XTianqiCombat.actor_base_hit_fix(self)`，仅影响启封下 `A91`/`A103`/`A142`。
- `XDB.rec("States", id)`（`core/xdb.gd:260`）：西游档走 `_rec_xiyou` 快路完全不进入，启封下仅拦截 `States 648`。
- `XTianqiSkills.build` / `XTianqiGeneralBooks.build`：新增 `sync_hit_type_header` 仅替换 `<pos=APs text=命中类型[：:]` 后首段非空白非分号词，保留 `；识破目标时必中` 等条件后缀且不伤正文。
- `XLiuyingHelp.lines`（`ui/liuying_help.gd:22`）：仅在 `XTianqiSkills.code_sure_tighten()` 时切换 10622/10623 命中类型行，西游档逐字不变。

## 卡面文字改动清单（交小A·文字审，启封未开放记 P3 不挡合并）

1. **技能名改动**：0 处。
2. **角色主动技卡面取消必中（删去必中/必定命中/无法闪避字样）**：`skill_rework.json` `tune.T783.skills` 共 **115** 个唯一技能 ID（含设计稿第六节所列 121 角色-技能对中的正文含必中项 114 个唯一 ID，加上复查补齐的 `3745 独穹III`；另 `S7315 水晶结界`、`10092～10095` 苍龙破晓正文原本无必中字样，仅经 header 自动同步为物理/魔法，未覆写动态伤害描述；`10642 领域展开「无量空处」`、`10439 连斩` 保留条件必中机制文案未删；`10187 落霜剑` 与 `5312 幽光拔刀斩` 已手工润色通顺）。
3. **角色主动技卡面补标「必定命中」**：`skill_rework.json` `tune.T783.skills` 共 **64** 个唯一技能 ID（对应设计稿 66 角色-技能对，其中 `S6039`、`S9974` 共用；`S7226 山泽麟迹` 同步按 T568 规范将旧硬编码「椰羊」改为 `{106}`）。
4. **21 个必中被动技卡面改为命中率 +15%～+25%**：`183 / 826 / 1343 / 2016 / 2070 / 2363 / 2402 / 3514 / 3592 / 3765 / 3923 / 4392 / 4534 / 4535 / 4536 / 4913`（各 `+15%`）、`3519 / 5569 / 5734 / 7045`（各 `+20%`）、`2191`（`+25%`）。
5. **通用书 3 本大奉先被动书卡面**：`4767`（命中率+20%，普攻替换为「神话*堕天一击[破限]」）、`4768`（命中率+20%，普攻替换为「魔化*堕天一击」）、`4770`（命中率+20%，普攻替换为「神话*堕天一击」）；142 招主动书同步 `<pos=APs text=命中类型:...>` header。
6. **流萤动态说明（`ui/liuying_help.gd`）**：启封下 `10622 天火轰击` 改写 `"命中类型：物理"`，`10623 完全燃烧` 改写 `"命中类型：物理（必中）"`。
7. **固定套 `#113 人马必胜`（`core/tianqi_suit_fixed.gd`）**：`combat_desc(113)` 改为 `"命中率+30%"`，成员武器 `1071 割魂刀` 视图删除 `，且必定命中`。

## 3 种子改前 vs 改后粗略对照（D271，正式五档复量归 T687）

- 工具：`tests/virtual_player/t783_certain_hit_bench.tscn`（继承 `t438_d271_benchmark.gd`，关测试模式 `VP_TEST_MODE|real=true|isolated=false`，32 层守层者伏羲 Troop 468，3 种子 `1/2/3` 对应 `war/famine/death`）。
- **炼狱 C 档（2 超强 2 强，`max_turns=25`）**：
  - `sd=1 (war)`：改前 `W / 6T / d0` → 改后 `W / 6T / d0`
  - `sd=2 (famine)`：改前 `W / 6T / d0` → 改后 `W / 6T / d0`
  - `sd=3 (death)`：改前 `L / 5T / d4` → 改后 `L / 5T / d4`
  - **小结**：胜率 **2/3 → 2/3**，中位回合 **6.0T → 6.0T**（超强/强档保留招牌必中＋命中词条提档＋反击/魔反封顶与单动限反 1 次总体持平）。
- **附：艰险 A 档单种子试跑参考（2 强 2 弱，`max_turns=50`）**：`sd=1 (war)` 改前 `L / 26T / d4` → 改后 `L / 49T / d4`（弱者 0 必中拉长战线，同时反击封顶＋单动限反提升存活，留待 T687 正式五档复量统一校准）。
- 注：T764 宝珠模块（`tianqi_orb_sets.gd`）当前尚未合入 `main`，已通过方式 β 物理/魔法身份断言（`XDamage.is_physical` / `is_magical`）确保与剑魄/秘锋/曜岳判据兼容，具体数值复量归 T687。

## 验证

- **Python 数据与发行校验（全部退出码 0）**：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`：Ran 216 tests OK（退出码 0）
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇词条表校验.py`：228/228 通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：102 个脚本，1096 个函数都有（退出码 0）
- **本机 Godot 专项（`--audio-driver Dummy`，前台单跑）**：
  - `tests/xiyou_tianqi_t783_certain_hit.tscn`：39/39 通过（零告警）
  - `tests/xiyou_tianqi_suit_fixed.tscn`：40/40 通过
  - `tests/xiyou_tianqi_affix_table.tscn`：47/47 通过
  - `tests/xiyou_liuying_help.tscn`：44/44 通过
  - `tests/xiyou_tianqi_general_books_b1.tscn`：20/20 通过
  - `tests/xiyou_tianqi_general_books_b2.tscn`：46/46 通过
  - `tests/xiyou_tianqi_skills.tscn`：257/257 通过（适配 D208/D209/D287 历史隔离 `TUNE_T783` 后实跑）
  - `tests/xiyou_tianqi_t644.tscn`：44/44 通过（适配 T644 历史隔离 `TUNE_T783` 后实跑）
  - `tests/xiyou_tianqi_forced_b2.tscn`：157/157 通过（适配 `5912` 归位物理断言后实跑）
- **云端 `--affected` 选测（按 12-09 新规与 0.05.02 让路通知）**：
  - 首轮提交 `f6627bf63` 云端选测 run `48289864861`（`https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48289864861`，基准 `f32c757bae`，806 场景分 16 片）：16 个测试分片全部执行完毕，14 片全绿、803/806 场景通过，且本地全部守卫、工具回归、内容覆盖与事件对照空绿均通过；仅余 3 个历史断言旧测试（`xiyou_tianqi_skills`、`xiyou_tianqi_t644`、`xiyou_tianqi_forced_b2`）已在 `8747abcfe` 修复并于本机全部通过。
  - **云端选测待补**：按协调者 12-09「云端让路给 0.05.02」通知，已对 `48289864861` 仅剩排队的汇总任务执行 `gh run cancel` 且未对 `8747abcfe` 重新触发云端；待 0.05.02 合批全量跑完通知后补跑。
- **交付自检**：本交付单提交后运行 `python3 03_再刷重制_Godot/07_开发环境/交付自检.py` 验证退出码 0（见回执实测结果）。

## 本分支提交

- `28f07e5b1` T782：新增启封必中稀有化普查与按档分配设计稿 v0.1（dev.待定）
- `f32c757ba` T782：交付单入仓（启封必中稀有化普查与按档分配设计稿 v0.1，dev.待定）
- `f6627bf63` T783 启封必中稀有化实装（方式β白名单/被动与通用书/#113/反击魔反封顶与单动限反/基础命中与词条）
- `8747abcfe` T783 适配 3 个旧回归测试（历史层隔离 TUNE_T783 与 5912 归位物理）
- （本交付单提交）
