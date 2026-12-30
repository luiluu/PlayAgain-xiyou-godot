# 交付：luiluu/t1005

- 车道／工作者：C 规则·机制／小A（小A，Gemini 4 Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-30 【小A·未经审查】T1005 启封修复升龙之怒龙咬及同类折算伤害二次乘区与战印溢出漏乘交锋（dev.待定）

- 根因：
  1. 启封下「按已经打出的伤害折一个比例，再打一次」的派生扣血，若基数取自已过 `XBattleLogic.execute_hp_damage` 的实际伤害（已含战争线交锋加伤、七印祭坛杀声／献祭／魔塔攻宝石、混子之盾遗物出伤减免、心魔战盗形／同堕减伤），打出时再走 `horseman_strike` 或 `qiling_strike` 进 `execute_hp_damage`，会把上述 4 处后置倍率全部再乘一次（例如升龙之怒「怒龙之咬」在战争线第 8 回合交锋 ×1.6 下由 20% 膨胀至 32%、8 回合合计 26%）。
  2. 七印装备「战印·溢出」（`overkill_carry`）此前按 `r.state_value - cur_hp` 计算溢出（在 `execute_hp_damage` 之前，未含交锋等后置倍率），导致战争线后期溢出明显偏低、靠交锋才打死的目标溢出直接为 0。
- 修改（仅启封档生效，西游档零改动；不破坏子类覆写签名）：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd`：新增内部标记 `_folded_damage`，在 `horseman_strike`（识别 `skill._folded_damage`）与 `qiling_strike`（先算 `XTianqiQiling.settle` 再按 `opts.overflow` 置标）且 `XTianqi.active(state)` 时置真；`execute_hp_damage` 入口立刻消费为局部 `folded` 并清零（防嵌套重入误透传），心魔／遗物／七印祭坛确认在该路径无副作用直接跳过，战争线改传 `folded` 给 `XTianqiWarAlien.hp_damage` 仅跳过倍率、保留受击记账；护盾、七首之龙段底锁、四骑士生存锁血／混子之盾累计、保命、倒下与弹字照旧。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_war_alien.gd`：`hp_damage` 新增 `folded := false` 参数，当 `folded == true` 时仅跳过 `clash_mult` 与战意终焉 `×2` 倍率，保留战意记被打（`f.hit[t]`）与战狂化形起每次受击攻击 `+5%`。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_abyss_weapons.gd`：`_strike` 传入 `_folded_damage = true`，统一修复升龙之怒（怒龙之咬）及同文件其余 19 式深渊武器追加伤害。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_breaker_weapons.gd`：`_derived_fixed` 传入 `_folded_damage = true`，修复飞蝗暗镖（15%）、轰雷筒溅射（25%）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_weapon_rework.gd`：`splash` 复制 `f.skill` 并置 `_folded_damage = true`，修复紫霞剑气溅射（50%）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_weak_b2a.gd`：`burst_cap` 先按只读路径依次乘心魔、交锋（`clash_mult`）、遗物、七印祭坛倍率并向下取整再与存伤对比；`Cheng.root_end` 复制 `ray` 并置 `_folded_damage = true`，使未触顶与触顶两支均按同一口径精确吃一次交锋。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_qiyin_effects.gd`（独立提交）：`after_apply` 记「战印·溢出」（含立即击倒与序列待定击倒两处）由 `r.state_value` 改为实际伤害 `hp_dmg`（`r.hp`），与目标真正吃到的伤害一致。
- 新增专项：`03_再刷重制_Godot/01_Godot工程/tests/xiyou_t1005_folded_damage.gd`（`.tscn`＋`.gd.uid`），40/40 通过（含初版 12 条去改必红反向验证、P1-1 贯阵战意叠层与先手战狂加攻两次断言、P2-1 橙战争线触顶断言、战印·溢出无交锋／有交锋／靠交锋击杀三条断言）。
- 玩家可见：修复启封战争线、七印祭坛、心魔战与混子之盾遗物下，升龙之怒「怒龙之咬」及其他按已打出伤害折算的深渊武器追加、飞蝗／轰雷筒、紫霞溅射、橙破伤风射线、器灵溢噬重复乘算交锋与场地增减伤的问题，并同步修复「战印·溢出」在战争线漏乘交锋的问题。

## 交接板

- 下一步：cc 复核返修 1 两笔提交（`ab9be8db3`、`fa702b0b1`）与更新后的交付单，合批跑整套回归。
- 用户试玩说明：启封战争线等带场地增减伤的战斗里，升龙之怒龙咬与其他按已打出伤害折算的追加／溅射／引爆效果现在严格按卡面比例结算，战印·溢出也按目标实际吃到的含交锋伤害正确结算。
- 需要用户决定：无（剩余 3 处机制不同／改了会动强度的条目已按协调指令保持不动）。

## 进度账

- 启封战斗机制修复（T1005＋返修 1）：完成。全库同根因折算双乘、战争线受击副作用保留（P1-1）、橙触顶上限口径（P2-1）、战印·溢出含交锋（独立提交）与专项 40/40 全部落地。

## 可优化（流程／工具／效率）

- 无

## 全库普查表：按已打出伤害折比例再打一次的效果

核查维度：交锋加伤（`XTianqiWarAlien.clash_mult`）、难度（`XTianqiCombat.dealt_parts().party`）、楼层（`XTianqiBase.k_for`／`XTianqiResist`／`XTianqiNoX6`）、易伤（`incoming`／`taken_mult`／元素弱点抗性／`React`／七印杀声／心魔减伤）、暴击（`critical_mult`）、最终增伤（`finalAdd`／`normalAdd`／套装／符文／七印献祭与魔塔／混子之盾出伤−%）。基数口径同步注明「扣盾前 / `r.hp`（过护盾）/ `hp_loss`（净掉血）」与精确调用行号。

| 效果与仓内位置（调用行／定义行） | 基数来源与含哪些层 | 打出时又乘哪些层 | 对不对 | 偏多少 | 本单处置 |
| --- | --- | --- | --- | --- | --- |
| 升龙之怒「怒龙之咬」（`modes/xiyou/core/tianqi_abyss_weapons.gd:790` 调 `_strike:1097`） | 扣盾前直接伤害累计（`f.hits[t].dmg`，完整 `XDamage`＋`execute_hp_damage`：难度、楼层、易伤、暴击、终伤、交锋、七印杀声/献祭/魔塔、混子之盾、心魔减伤） | 原来走 `horseman_strike`→`execute_hp_damage`，再乘一次**交锋、七印杀声/献祭/魔塔、混子之盾、心魔减伤** | 错（双乘） | 战争线 T8 单次 20%→32%（+60%），8 回合合计 20%→26%，T12+ 达 40%（+100%）；献祭 20%→22%；混子之盾 20%→约 15.6% | **已改**（`_folded_damage`，保留战意/战狂受击记账） |
| 同文件走 `_strike` 的其余 19 式深渊武器：先手、镜返、潜猎、录罪、错落、落雷、贯阵、连爆、终葬、无返、化蝶、拔枪、蝎螯、圣芒、戾波、余火、焚魂、压浪、候雷（`modes/xiyou/core/tianqi_abyss_weapons.gd:844` 调 `_strike:1097`） | 同上（扣盾前 `f.hits[t].dmg`，完整 `XDamage`＋`execute_hp_damage`；默风/过热已在 `hp_value` 靠 `st.direct` 防重） | 同上（再乘**交锋、七印、混子之盾、心魔减伤**） | 错（双乘） | 同上：战争线 T8 全员偏高 +60%（如先手 15%→24%、贯阵 30%→48%、焚魂 45%→72%），T12+ 翻倍（+100%） | **已改**（同 `_strike` 一次全修；P1-1 保留战意/战狂受击记账） |
| 破印兵器：飞蝗暗镖 15%、轰雷筒溅射 25%（`modes/xiyou/core/tianqi_breaker_weapons.gd:1166,1176` 调 `_derived_fixed:1232`） | 过护盾后 `r.hp` 累计（`f.direct_dmg`，完整 `XDamage`＋`execute_hp_damage`） | 同上（`_derived_fixed`→`horseman_strike`→`execute_hp_damage`，再乘**交锋、七印、混子之盾、心魔减伤**） | 错（双乘） | 战争线 T8 飞蝗 15%→24%、T7 轰雷 25%→37.5%、T12+ 翻倍（+100%） | **已改**（`_folded_damage`） |
| 紫霞剑气溅射 50%（`modes/xiyou/core/tianqi_skills.gd:3109` 调 `tianqi_weapon_rework.gd:168` `splash`→`horseman_strike:181`） | 过护盾后第 3 段 `r.hp`（完整 `XDamage`＋`execute_hp_damage`） | 同上（`splash`→`horseman_strike`→`execute_hp_damage`，再乘**交锋、七印、混子之盾、心魔减伤**） | 错（双乘） | 战争线 T8 50%→80%（+60%），T12+ 50%→100%（+100%） | **已改**（`_folded_damage`） |
| 橙「破伤风射线」存伤爆发 w55（`modes/xiyou/core/tianqi_weak_b2a.gd:375` 存伤，`:396` 取上限 `burst_cap:342`，`:400` 调 `horseman_strike`） | 过护盾后炮火 `h.hp` 存伤（完整 `XDamage`＋`execute_hp_damage`）；上限 `burst_cap` 原由 `preview_hit` 现算（不含交锋等 4 层） | 改前未触顶支再乘一次引爆回合**交锋、七印、混子之盾、心魔减伤**；初版仅跳过后置层导致触顶支在 T8 少 37.5%、T12 少 50% | 错（未触顶双乘；触顶需与存伤同口径） | 未触顶 T8 150%→240%（+60%），T12+ 翻倍；返修前触顶 T8 −37.5%／T12 −50% | **已改**（`burst_cap` 先只读乘心魔/交锋/遗物/祭坛取整，再整体按 `_folded_damage` 打出） |
| 法宝浸染器灵「溢噬」`yishi`（`modes/xiyou/core/tianqi_qiling_words.gd:136`→`tianqi_qiling.gd:434`→`battle_logic.gd:3396`） | 过护盾后击倒溢出 `r.hp + orb_lethal_net - hp_before`（完整 `XDamage`＋`execute_hp_damage`） | ① `qiling_strike`→`execute_hp_damage` 再乘**交锋、七印、混子之盾、心魔减伤**（未撞 `hit_cap` 时）；② `settle` 对新目标再乘武器元素有效率 `el.rate`、骑士减伤与 `React` | ① 错（双乘）；② 跨目标设计口径 | ① 未撞 `hit_cap` 时战争线 T8 偏高 +60%；② 原敌与新敌同为弱点时叠 ×1.5625 | ① **已改**（`qiling_strike` 先算 `settle` 再按 `overflow` 置 `_folded_damage`）；② `settle` 按协调指令不动 |
| 七印装备：战印「溢出」`overkill_carry`（`modes/xiyou/core/tianqi_qiyin_effects.gd:632,641` 记溢出，`:716` 调 `_lose_hp`） | 原取交锋前 `r.state_value - cur_hp`（不含交锋/七印/混子之盾/心魔与护盾吸收） | 走 `_lose_hp`（直接过盾扣血，不进 `execute_hp_damage`） | 错（反方向漏乘交锋等后置层） | 溢出是「实际伤害 − 剩余生命」，战争线 T8 应为 `1.6×伤害 − 生命`：至少偏低 37.5%，当伤害为剩余生命 1.2 倍时偏低约 78%，靠交锋才打死（`state_value < 生命 < 1.6×state_value`）时直接偏成 0 | **已改**（返修 1 独立提交 `fa702b0b1`：改按实际伤害 `hp_dmg` = `r.hp` 算溢出） |
| 状态命中附伤 `hit_extra_pct`：千刃乱雨 1642、太乙 1405、血梅香 2559、徐凤年剑一～剑八 2530～2537、取死之道 1407（`modes/xiyou/core/state_effects.gd:527`） | 过护盾后 `r2.hp`（完整 `XDamage`＋`execute_hp_damage`） | 走 `ctx.resources.gain`（只过护盾，不进 `XDamage`／`execute_hp_damage`） | 对 | 0% | 不改 |
| 宝珠十套共鸣：焚雷（火↔雷 3%～15%）、影猎（黑暗 3%～15%）（`modes/xiyou/core/tianqi_orb_sets.gd:652`） | 过护盾后 `r.hp`（完整 `XDamage`＋`execute_hp_damage`） | 不进 `execute_hp_damage`；直接乘**附伤那一系**元素有效率 `rate` 后扣盾扣血（卡面写明「另一系伤害／黑暗伤害」） | 对（按卡面） | 不双乘交锋/难度/楼层/暴击/终伤；主附双系同弱点时元素有效度各乘一次（1.25×1.25=1.5625） | 不改（表中说明） |
| 2D 招牌套：#164 奥数璀璨余波（`modes/xiyou/core/tianqi_suits.gd:1144`） | 过护盾后 `r.hp`（完整 `XDamage`＋`execute_hp_damage`） | 直接 `absorb_shield`＋扣血，不进 `execute_hp_damage` | 对 | 0% | 不改 |
| 2D 招牌套：#187 不死蚩尤 6 件反伤 30%（`modes/xiyou/core/tianqi_suits.gd:1024`） | 净掉血 `r.hp_loss`（敌人打我方过盾后实扣生命，含敌人出伤+交锋+我方承伤） | 过段底锁与骑士锁血，直接 `absorb_shield`＋扣血，不进 `execute_hp_damage` | 对 | 0% | 不改 |
| 技能重构状态反伤：云霄、张楚岚、南宫恨、马宝国（`modes/xiyou/core/tianqi_skills.gd:2044`） | 过护盾后 `r.hp`（敌人打我方伤害） | 首领减半＋`scale_direct(..., false)`（仅 1/6 血量缩，不乘 K），直接扣血 | 对 | 0% | 不改 |
| 甚尔「术师杀手·反弹」10224（`modes/xiyou/core/toji.gd:699-730`） | 敌人魔法伤害 `XDamage.finish` 后折算 `0.3×value×(0.3/0.7)`（扣盾前、交锋前） | 走 `logic.apply(toji, 10224, enemy)`：重跑全套 `XDamage.calculate`（甚尔终伤、元素增伤、**可暴击**、超强者 ×2.5、我方难度、K、敌抗性）＋`execute_hp_damage`（交锋 1 次） | 原版移植机制（乘甚尔全套乘区） | 较「纯按来伤比例反弹」高数倍（随甚尔超强档/终伤/暴击放大） | **不动**（协调确认） |
| 七印装备：震印「落星」33% 随机/弱点元素伤（`modes/xiyou/core/tianqi_qiyin_effects.gd:579` 调 `_star_fall:661`） | 过护盾后 `r.hp`（完整 `XDamage`＋`execute_hp_damage`） | 走 `_lose_hp`（不进 `execute_hp_damage`），仅再乘目标随机/弱点元素的 `t.element_rate(ee)`（卡面写明随机/弱点元素伤害） | 对（按卡面） | 不双乘交锋/难度/楼层/暴击/终伤（备注：读的是原版 `element_rate` 非牌组） | 不改（表中说明） |
| 战技回响／魔法回响／装备再释放／震印 5 件／弓与冠／补刀／连珠弩／铁壁护腕／钥匙串／雷火弹／穿云弩 | 不从已打出伤害折算（重放招式或按面板／护盾现算） | 各走一次 `XDamage`（或面板公式）＋一次 `execute_hp_damage` | 对 | 0% | 不改 |
| 攻击速度·尾击（`modes/xiyou/core/tianqi_attack_line.gd`） | 比例直接乘在 `XDamage.calculate` 乘区，不从主段 `r.hp` 折算 | 走一次 `XDamage`＋一次 `execute_hp_damage` | 对 | 0% | 不改 |
| 元素效果：灼烧、寄生、燃霜冻伤、虚空空蚀（`tianqi_element_effects.gd:999`、`tianqi_breaker_weapons.gd:1703`、`tianqi_elements.gd:866`） | 净掉血 `hp_loss`（过护盾后，完整 `XDamage`＋`execute_hp_damage`；跳伤另受 5% mhp 封顶） | 直接 `absorb_shield`＋扣血，不进 `execute_hp_damage`（余烬枝 +15% 持续伤按卡面乘一次） | 对 | 0% | 不改 |
| 种族祝福：人族毒鸡汤、鬼族残响（`modes/xiyou/core/race_battle.gd:441,529,538`） | 扣盾前等价 `loss + used`（`execute_hp_damage` 后的实扣＋扣盾） | `settled_damage` 直接过盾扣血，不进 `execute_hp_damage` | 对 | 0% | 不改 |
| 异化怪「镜骸」反噬（`modes/xiyou/core/alien_battle.gd:561`） | 净掉血 `x.loss`（角色打镜骸实扣生命，5%，上限 8% mhp） | `_lose_hp` 直接过盾扣血，不进 `execute_hp_damage` | 对 | 0% | 不改 |
| 渡鸦「冥界收割／影鸦复刻」、米拉「修雷德劫火」、云裳「千军入袖溢出／一身两世复演」（`raven.gd:641`、`mira.gd:334`、`yunshang.gd:863,1039,1332`） | 过护盾后 `r.hp`／`hpDamage`／`h.value`（已过 `execute_hp_damage`） | 走 `logic.gain_hp`（不进 `execute_hp_damage`／`XDamage`） | 对 | 0% | 不改 |
| 云裳「赊月偿星」2 号天衣觉醒（`modes/xiyou/core/yunshang.gd:889,1041`）；山河作骨（T935 已改比例放山河击） | 敌人打云裳扣盾前 50% 存为 `debt`（含敌出伤＋交锋＋我方承伤） | `derived` 以 `raw = debt * STORED.debt` 走 `logic._damage_value`（重跑云裳终伤、暴击、档位/难度/K、敌防御与抗性，不进 `execute_hp_damage`） | 原版移植机制（借债当基伤） | 随云裳自身乘区放大 | **不动**（协调确认） |
| 黄泉溅射、流萤扩散、甚尔万里锁溅射、芙空坠击溅射、咩咩子飞棘溅射、雪痕溅射 w18 | 不从主目标 `r.hp` 折算，各自独立走 `apply`／公式倍率 | 每名旁敌只走一次 `XDamage`＋一次 `execute_hp_damage` | 对 | 0% | 不改 |
| 原版状态脚本：1299／1666 半步真仙、1450 智识1（仅西游档走专用追加段）、1394 蛤蟆神功（`modes/xiyou/core/state_effects.gd`） | `value`（Confirm／React／Establish，扣盾前、交锋前） | 走 `resources.gain`（不进 `execute_hp_damage`） | 不双乘（战争线反而少乘交锋） | 启封战争线 T8 偏低 37.5%（1450 不碰启封交锋） | 不改（非双乘，已报协调） |

## 机制不同／协调确认不动的条目

1. **甚尔「术师杀手·反弹」10224**（`modes/xiyou/core/toji.gd:699-730`）：原版移植机制，保持不动。
2. **云裳「赊月偿星」2 号天衣觉醒**（`modes/xiyou/core/yunshang.gd:889,1041`）：原版移植机制，保持不动。
3. **器灵「溢噬」新目标 `settle` 乘算**（`modes/xiyou/core/tianqi_qiling.gd:391`）：仅修 `qiling_strike` 进 `execute_hp_damage` 的二次乘区，`settle` 保持不动。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic.horseman_strike` | 26 处调用（`git grep -nE '[^[:alnum:]_]horseman_strike[[:space:]]*\(' -- '*.gd'` 共 27 行，含 1 处基类定义、1 处子类覆写 `t536_resist_bench.gd:57`、25 处调用） | 调用方 25 处逐处结论：方法签名未变，`t536_resist_bench.gd:57` 无影响；启封折算伤害 4 处（`tianqi_abyss_weapons.gd:1101`、`tianqi_breaker_weapons.gd:1238`、`tianqi_weapon_rework.gd:181`、`tianqi_weak_b2a.gd:400`）显式置 `skill._folded_damage = true` 跳过二次乘区；其余 21 处（四骑士、连珠弩/护腕/穿云弩、遗物、五条悟试炼及测试）不带标记，行为与原版一致。 |
| `XBattleLogic.qiling_strike` | 3 处（`git grep -nE '[^[:alnum:]_]qiling_strike[[:space:]]*\(' -- '*.gd'` 共 4 行，含 1 处基类定义、1 处子类覆写 `t606_jinran.gd:70`、2 处调用） | 调用方 2 处逐处结论：方法签名未变，`t606_jinran.gd:70` 覆写不受影响；先算 `XTianqiQiling.settle` 再置 `_folded_damage`，仅 `opts.overflow == true`（溢噬）且启封档跳过二次乘区，非溢出型（随击／碎痕／残光）不变。 |
| `XBattleLogic.execute_hp_damage` | 32 处调用（`git grep -nE '[^[:alnum:]_]execute_hp_damage[[:space:]]*\(' -- '*.gd'` 共 34 行，含 1 处定义、1 处子类覆写 `t678_growth_artifact_bench.gd:85`、32 处调用） | 调用方 32 处逐处结论：方法签名未变，`t678_growth_artifact_bench.gd:85` 覆写无影响；入口立即消费 `_folded_damage` 到局部 `folded` 并清零，仅 `horseman_strike`/`qiling_strike` 显式置真时生效，其余 30 处 `folded` 恒假，行为不变。 |
| `XBattleLogic._execute_hp_damage_ledger` | 1 处调用（`git grep -nE '[^[:alnum:]_]_execute_hp_damage_ledger[[:space:]]*\(' -- '*.gd'` 共 2 行，含 1 处定义、1 处调用） | 调用方 1 处逐处结论：仅 `battle_logic.gd:4404` 内部调用，新增带默认值参数 `folded := false`，将 `folded` 传给 `XTianqiWarAlien.hp_damage`，心魔／遗物／祭坛由 `if not folded` 跳过。 |
| `XTianqiWarAlien.hp_damage` | 5 处调用（`git grep -nE 'XTianqiWarAlien\.hp_damage[[:space:]]*\(' -- '*.gd'` 共 5 行，含 `battle_logic.gd:4427` 及测试 `xiyou_t977_tail_guards.gd:144`、`xiyou_tianqi_alien_finale.gd:164,165,168`） | 调用方 5 处逐处结论：新增默认参数 `folded := false` 完全向后兼容；`battle_logic.gd:4427` 传入 `folded`，折算伤仅跳过交锋与战意终焉倍率，保留战意记被打与战狂化形加攻；测试 4 处省略第 5 参数默认 `false` 行为不变。 |
| `XTianqiWeakB2A.burst_cap` | 6 处调用（`git grep -nE 'burst_cap[[:space:]]*\(' -- '*.gd'` 共 7 行，含 1 处定义 `tianqi_weak_b2a.gd:342`、6 处调用：`tianqi_weak_b2a.gd:396`、`t882_weak_bench.gd:98`、`xiyou_tianqi_weak_2a.gd:416,424`、`xiyou_t1005_folded_damage.gd:347,349`） | 调用方 6 处逐处结论：签名不变；新增按只读路径乘心魔／交锋（`clash_mult`）／遗物／祭坛并向下取整，非战争线无场地加成时返回值不变，战争线与实际出伤同口径不再提前截断。 |
| `XTianqiWeaponRework.splash` | 1 处调用（`git grep -nE 'XTianqiWeaponRework\.splash[[:space:]]*\(' -- '*.gd'` 共 1 行） | 调用方 1 处逐处结论：仅 `tianqi_skills.gd:3109` 行动收尾调用，复制 `f.skill` 加 `_folded_damage` 不污染原招式字典。 |

## 验证

- 云端选测：没跑云端（留给合批；`选测.py main --list` 命中超过 60 场，按公共规矩 v1.13 整套回归留给合批）。
- 查重与主线同步：已合并最新 `github/main`（`7623c4e32` 合批 1230b）至 `luiluu/t1005`（`6e8a3f0e2`），无冲突。
- 静态与门禁（返修 1 最终状态实跑）：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1826 个 `.gd`，0 个问题（退出码 0）。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：166 个脚本，1836 个函数都有（退出码 0）。
  - `python3 03_再刷重制_Godot/07_开发环境/测试天启篇存档登记.py`：10/10 OK（退出码 0）。
- 本机专项与直接相关回归（返修 1 最终状态实跑 10 场全绿，共 1241/1241）：
  - `res://tests/xiyou_t1005_folded_damage.tscn`：40/40（战争线／非战争线龙咬 20%、其余折算同类断言、P1-1 贯阵战意叠层与先手战狂加攻两次、P2-1 橙战争线触顶精确含交锋上限、战印·溢出无交锋／有交锋／靠交锋击杀三条断言）
  - `res://tests/xiyou_tianqi_war.tscn`：97/97
  - `res://tests/xiyou_tianqi_alien_finale.tscn`：35/35
  - `res://tests/xiyou_t931_fx.tscn`：197/197
  - `res://tests/xiyou_t932_fx.tscn`：240/240
  - `res://tests/xiyou_tianqi_weak_2a.tscn`：241/241
  - `res://tests/xiyou_tianqi_qiyin_effects.tscn`：71/71
  - `res://tests/xiyou_tianqi_qiyin_seq_kill.tscn`：71/71
  - `res://tests/xiyou_tianqi_qiyin_altar.tscn`：172/172
  - `res://tests/tianqi_qiling_words.tscn`：77/77
- 初版已通过的相关回归（返修 1 未改动这些模块）：`xiyou_t977_attack_speed.tscn` 107/107、`xiyou_t978_echo_steal.tscn` 78/78、`xiyou_tianqi_breaker.tscn` 427/427、`xiyou_t771_weapon_rework.tscn` 139/139，以及去掉 `_folded_damage` 的 12/12 核心断言必红反向验证。

## 本分支提交

- c78bd22db T1005 修复升龙之怒龙咬及同类折算伤害二次乘区问题，补专项（29/29）
- 5e2425ad5 T1005 补齐交付单与全库普查表
- 6e8a3f0e2 Merge remote-tracking branch 'github/main' into luiluu/t1005
- ab9be8db3 T1005 返修 1：保留战争线受击副作用、橙触顶上限同口径乘区与器灵置标顺序
- fa702b0b1 T1005 战印·溢出按目标实际伤害结算（含交锋）
