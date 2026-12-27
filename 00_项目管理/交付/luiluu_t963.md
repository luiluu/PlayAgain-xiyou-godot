# 交付：luiluu/t963

- 车道／工作者：T963 回血统一吃不吃受疗（含收 T952 P2-7／P3-3 两条尾巴）／小A（gemini-4-neon＋high）
- 状态：可合并
- 基线：f1d766171（luiluu/t952），已并入 batch/qifeng-1226g（b8cc10f6f，提交 3b88c09aa）

## 先看这几条

- **共用函数与总开关**：`XTianqiCombat.heal_amount(target, amount, kind, s = null)` 统一按类别结算受疗（`HEAL_REC_UNIFY = true` 总开关可一键整体退回，西游档恒原样返回）。同时在 `XTianqiCombat.rec_value`（接在 `XActor._sparam_now(2)` 与 `XEnemy._sparam_now(2)`）补齐重伤 ×0 归零：因为底层 `traits_pi` 为相加计算，穿 `A841 祝福 (+50% 受疗)` 再中重伤 53 时旧版 `rec` 会残留 `0.5`，现统一在启封真归零（关开关退回）。
- **芙空异化更正（协调拍板选 A）**：实查 `modes/xiyou/core/tianqi_fukong_alien.gd` 无给队友回血逻辑；705 行 `_settle_pending_heal` 为异化不死鸟挡致命留 1 血后清敌方侵蚀回血（归 `lethal_save` 不吃受疗，同护佑），776 行为吸血（归 `drain` 不吃受疗）。
- **全库清单外 5 处扫出点（按协调拍板归类）**：
  - `2a` `modes/xiyou/core/ext_dot.gd:128`（`XExtDot` 持续回复状态：治愈之歌 55/57、回春 117、宁静之风 185、桃木宝杖 619、苍穹不灭 837、仁德 902 等）→ **吃受疗（`regen_end`）**。
  - `2b` `modes/xiyou/core/tianqi_skills.gd:2618`（孙权 2584「制衡」`_hp_equalize`）→ **不吃（`other`）**。
  - `2c` `modes/xiyou/core/liuying.gd:631`（流萤天启篇「完全燃烧」）→ **按差值吃受疗（`self_cast`）**。
  - `2d` `modes/xiyou/core/tianqi_horsemen.gd:220`（四骑士证道敌方骑士回合末持续回复 `_zd_regen`）→ **吃受疗（`regen_end`）**，玩家挂重伤可压制骑士回合末回血（**留给调怪参考**）。
  - `2e` `modes/xiyou/core/tianqi_death_alien.gd:363`（收尸人吸收阵亡者回血，`kill`）、`497`（死亡线替身挡致命回血，`lethal_save`）、`modes/xiyou/core/tianqi_skills.gd:2488`（开场 `start_recover`，`other`）、`modes/xiyou/core/tianqi_gojo_trial.gd:687`（怀玉五条悟领悟反转，`lethal_save`）→ **全归不吃**。
- **动作脚本 `HP +N` 逐招清单**（经 `XBattleLogic.sequence_gain` 统一吃受疗，扣血负数不动，敌群事件 `subject=null` 不动）：
  - 启封改写表主动招：`995` 汲血斩（`Hp +7%`）、`2358` 破血狂攻（`Hp +30%: user`）、`3647` 汲血连环斩（`Hp +2%`）、`6271` 潮汐·龙语（`Hp +20%: actors`／`user`）、`8044` 亲母缠绕（`Hp +2%: actors`）；（`2612` 醉拳原脚本 `Hp +300/+10000` 已被 `drop_if` 移除，走 `self_heal`）。
  - 敌方及未改写招：`4029` 风魔炮（风精灵之魂 `Hp +100000: user`）、`4183` 风魔炮（奇拉美／之影 `Hp +100000: user`），以及无来源的 `956`、`965`、`1288`、`6244` 一并覆盖。
- **战报与飘字**：被重伤挡掉（受疗归零）时，春生、无字、三祷、无声录、里德全队回复、心之钢、米拉不灭龙血、月魄剑匣、杰诺「领袖精神」、`XExtDot` 持续回复、四骑士证道回合末回复、`self_heal`、咩咩子、动作脚本 `HP +N`（`action_sequence.gd` 不向 `_gains` 写入 0 值）、铁壁护腕、流萤完全燃烧均不写 0 回复日志、不冒「+0」或「回复 0 点生命」。
- **T952 两条尾巴已收**：
  - `P2-7`：`XTianqiSkills.next_mute` 仅记录被拿开的 `[id, idx]`，`next_unmute` 仅插回被拿开的状态（且目标阵亡时不插回），不再 `assign(old)` 整份覆写 `u.state_ids`。
  - `P3-3`：`03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 的 `REWORK_FIELDS` 补上 `actors` 段（22 个已核有代码读的字段，含 `tune/*/actors`），`测试天启篇数据校验.py` 补单元断言通过。
- **云端选测**：没跑云端（留给合批）。改动触及 `battle_logic.gd` 与 `tianqi_combat.gd`，`选测.py` 算得超过 60 场，按公共规矩 v1.13 及派单要求，本车道只跑专项和直接相关 11 场，整套回归留给合批跑。

## 变更记录草稿

## 2026-12-27 【小A·T963·未经审查】启封：回血统一吃不吃受疗与收 T952 两条尾巴（dev.待定）

- 玩家可见：启封中治疗与持续回复统一按目标受疗结算（含春生、无字、圣咏木槌「三祷」、无声录、里德全队回复、心之钢、米拉不灭龙血、月魄剑匣、杰诺「领袖精神」、持续回复状态、四骑士证道回合末回复、`self_heal` 五招、咩咩子「破棘灭尽旋·极」、动作脚本 `HP +N`、铁壁护腕、流萤完全燃烧）；吸血、吸取、寄生、斩获、护佑、逆命、复活、五条悟反转、芙空异化不死鸟、孙权制衡等不吃受疗；重伤状态说明更新为「受疗 ×0，治疗与持续回复归零，吸血不受影响；期间不刷新，解除后 2 回合内免疫」，被重伤挡掉的回血不再冒「+0」飘字或 0 回复战报。
- 新增总开关 `XTianqiCombat.HEAL_REC_UNIFY`（默认开，关掉整体退回改前）及共用结算函数 `XTianqiCombat.heal_amount`、`XTianqiCombat.rec_value`（修正穿受疗装再中重伤时受疗未真归零的问题）。
- 顺带收尾 T952 复核两条尾巴：P2-7 `XTianqiSkills.next_unmute` 仅插回被拿开状态不整份覆写；P3-3 `天启篇数据校验.py` `REWORK_FIELDS` 补全 `actors` 段（含 `tune`）。
- 同步重导 `全技能面板导出.tsv` 并通过硬校验；西游档同种子零差异。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定-1 | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_combat.gd` `XTianqiCombat.HEAL_REC_UNIFY` | 启封多处直接回血不读受疗，重伤 ×0 拦不住心之钢／春生／米拉／月魄等，且穿受疗装再中重伤受疗未归零 | 共用函数 `heal_amount` 按类别统一结算受疗，`rec_value` 保证受疗 ×0 真归零，重伤挡掉不冒 +0 | 说明与实战一致，重伤语义清晰（派单 T963） | `XTianqiCombat.HEAL_REC_UNIFY = false` | 小A（T963） | 保留 |

## 交接板

- 下一步：换家核查；量数结果（含带谷雨正反馈与四骑士证道受重伤压制）转数值全员重新量；与 T952 下一批一起合批。
- 用户试玩说明：启封中重伤会真正拦截治疗、持续回复、心之钢、春生、米拉不灭龙血、月魄剑匣、无声录、铁壁护腕等回血且不再冒「+0」；吸血、吸取、复活、护佑、逆命、五条悟反转等照常生效；重伤弹窗说明已同步写明。
- 需要用户决定：无。

## 进度账

- 无。

## 可优化（流程／工具／效率）

- 无。

## 玩家可见文字（小A 拟定，同步已审）

- 重伤 53 弹窗说明（`modes/xiyou/tianqi_data/skill_rework.json` `tune.T952.states.53.state_note`、`modes/xiyou/core/tianqi_gear_card.gd:1219` `STATE_NOTE_KEEP[53]`）：
  - `受疗 ×0，治疗与持续回复归零，吸血不受影响；期间不刷新，解除后 2 回合内免疫`
  - 同步更新 `tests/xiyou_tianqi_skill_category.gd:1495`、`tests/xiyou_tianqi_state_live.gd:218` 旧断言，并重导 `全技能面板导出.tsv`。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiCombat.heal_amount`／`HEAL_REC_UNIFY` | 35 处（`git grep -nE '[^[:alnum:]_]heal_amount[[:space:]]*\(' -- '*.gd'`） | 本单新增共用函数与总开关；西游档或关开关原样返回 `amount`，仅对启封吃受疗 3 类乘 `maxf(0.0, target.rec)` 后 `floorf`，不吃 4 类与负值原样返回；发行空壳已登记原样返回 `amount` |
| `XTianqiCombat.rec_value` | 3 处（`git grep -nE '[^[:alnum:]_]rec_value[[:space:]]*\(' -- '*.gd'`） | 本单新增；由 `XActor._sparam_now(2)` 与 `XEnemy._sparam_now(2)` 调用；仅启封且开关开着且身上有 `sparam(2) <= 0` 特性时返回 `0.0`，其余原样返回 `v`；发行空壳已登记原样返回 `v` |
| `XActor._sparam_now`／`XEnemy._sparam_now` | 9 处（`git grep -nE '[^[:alnum:]_]_sparam_now[[:space:]]*\(' -- '*.gd'`） | 均经 `sparam(i)` 进入；只在 `i == 2` 时包一层 `rec_value`，西游档和关开关恒原样返回 |
| `XBattleLogic.sequence_gain` | 26 处（`git grep -nE '[^[:alnum:]_]sequence_gain[[:space:]]*\(' -- '*.gd'`） | 仅 `kind == "HP"` 且 `value > 0.0` 且 `subject != null`（招式动作脚本）经 `heal_amount`；扣血、MP/TP、敌群事件（`subject == null`）和西游档均不受影响 |
| `XBattleLogic._life_steal`／`_execute_hp_damage` | `_life_steal` 3 处、`_execute_hp_damage` 18 处（`git grep -nE '[^[:alnum:]_](_life_steal|_execute_hp_damage)[[:space:]]*\(' -- '*.gd'`） | 吸血与吸取均显式传 `"drain"` 归不吃受疗，实测数值不变 |
| `XActionSequence._modify` | 4 处（`git grep -nE '[^[:alnum:]_]_modify[[:space:]]*\(' -- '*.gd'`） | 仅当启封开启 `HEAL_REC_UNIFY` 且正值 `HP` 回血被挡成 `0.0` 时不压入 `_gains`，避免 `XSequencePlayer` 弹 `+0`；其余路径与西游档不变 |
| `XExtDot._one` | 2 处（`git grep -nE '[^[:alnum:]_]_one[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/ext_dot.gd'`） | 仅 `healing == true` 且 `value > 0.0` 时走 `heal_amount(..., "regen_end")`；持续伤害（`healing == false`）与西游档不变 |
| `XTianqiSkills.next_mute`／`next_unmute` | 各 3 处（`git grep -nE '[^[:alnum:]_]next_(un)?mute[[:space:]]*\(' -- '*.gd'`） | T952 P2-7 修复：返回被拿开的 `[id, idx]` 并仅插回被拿开的状态（阵亡不插回），不覆盖算伤期间无关状态增删；调用方接口仍为 `Array` 不变 |
| `XTianqiSkills._self_heal`／`_hp_equalize`／`start_turns` | 各 1～2 处（均在 `tianqi_skills.gd` 内） | `_self_heal` 走 `"self_cast"`，`_hp_equalize` 与 `start_recover` 走 `"other"`（不吃） |
| `XHeartsteel.end_turn`／`XMira.turn_end`／`XYomiJingliu.tq_end_turn`／`XLiuying.apply`／`XGojo.after_hit` | 各 1 处（战斗阶段主钩子） | 心之钢、米拉、月魄走 `"regen_end"`，流萤完全燃烧按差值走 `"self_cast"`，五条悟自动反转走 `"lethal_save"`；西游档和关开关均恒原样 |
| `XTianqiOrbSets.end_action`／`XTianqiQiyinEffects.after_apply`／`XTianqiAbyssWeapons._prayer`／`aegis_heal`／`XTianqiBreaker`／`XTianqiReid._heal`／`XTianqiWeakB3A.rise`／`XTianqiMiemiezi`／`XTianqiFukongAlien`／`XTianqiAffixBattle`／`XTianqiBrandRealm.after_hit`／`XTianqiElementEffects._parasite_heal`／`XTianqiHorsemen._zd_regen`／`XTianqiDeathAlien`／`XTianqiGojoTrial.check_awaken` | 均为各自模块内部结算点 | 逐处按定稿口径传对应 `kind`，重伤归零时不写 0 回复战报或飘字 |

## 数值报告：逐种子分布（受疗加成最高治疗队，改前 vs 改后，只报数留给全员重新量）

口径：81 级 4 人治疗队，每人装备最高受疗套装（`A477 繁茂生长之帽 +35%` + `A171 歌者短靴 +15%` + `A841 祝福 +50%`，`traits_pi` 相加为 `×2.0`，再乘 `W1408 穿云弩 ×1.10` ⇒ 单人 `rec = 2.20`；清空随机词条保证改前改后起始血量完全一致，`mhp0 = 106,150`）。每场 10 回合，每回合按种子压血至 25%～45% 最大生命（不溢出），逐回合统计米拉心之钢、米拉不灭龙血、全队月魄剑匣返还、春生 3 珠（五阶青木/春泽/长生）合计回血量。

命令：`03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 res://tests/xiyou_tianqi_heal_rec.tscn -- --bench`

### A 组：带谷雨治疗队（谷雨 175 + 米拉 168 + 镜流 170 + 拉尔 63，含谷雨生命储备→最大生命正反馈）

起始 `mhp0 = 106,150`，第 10 回合末米拉 `mhp`：改前 `172,895` → 改后 `301,350`（因心之钢／月魄回血 ×2.20 同步放大谷雨生命储备，抬高全队血上限）。

| 种子 | 心之钢（改前 → 改后） | 米拉不灭龙血（改前 → 改后） | 月魄剑匣（改前 → 改后） | 春生（改前 → 改后） | 剔除没有、为什么 |
| --- | --- | --- | --- | --- | --- |
| 96301 | 40,047 → 117,121（×2.92） | 68,752 → 208,101（×3.03） | 64,807 → 171,724（×2.65） | 91,182 → 259,396（×2.84） | 没剔除 |
| 96302 | 40,047 → 117,121（×2.92） | 68,752 → 208,101（×3.03） | 64,807 → 171,724（×2.65） | 83,679 → 216,745（×2.59） | 没剔除 |
| 96303 | 40,047 → 117,121（×2.92） | 68,752 → 208,101（×3.03） | 64,807 → 171,724（×2.65） | 87,536 → 219,239（×2.50） | 没剔除 |

统计量（样本数 n=3，全部计入）：
- 心之钢：均值 40,047 → 117,121，中位数 40,047 → 117,121，范围 40,047～40,047 → 117,121～117,121，标准差 0 → 0（×2.92）
- 米拉不灭龙血：均值 68,752 → 208,101，中位数 68,752 → 208,101，范围 68,752～68,752 → 208,101～208,101，标准差 0 → 0（×3.03）
- 月魄剑匣：均值 64,807 → 171,724，中位数 64,807 → 171,724，范围 64,807～64,807 → 171,724～171,724，标准差 0 → 0（×2.65）
- 春生：改前均值 87,466／中位数 87,536／范围 83,679～91,182／标准差 3,063；改后均值 231,793／中位数 219,239／范围 216,745～259,396／标准差 19,545（×2.50～×2.84）

### B 组：不带谷雨治疗队对照（小白龙 40 + 米拉 168 + 镜流 170 + 拉尔 63，无储备抬上限）

`mhp` 全程恒定 `106,150 → 106,150`。

| 种子 | 心之钢（改前 → 改后） | 米拉不灭龙血（改前 → 改后） | 月魄剑匣（改前 → 改后） | 春生（改前 → 改后） | 剔除没有、为什么 |
| --- | --- | --- | --- | --- | --- |
| 96301 | 31,840 → 70,040（×2.20） | 53,070 → 116,750（×2.20） | 56,030 → 123,250（×2.20） | 74,893 → 164,762（×2.20） | 没剔除 |
| 96302 | 31,840 → 70,040（×2.20） | 53,070 → 116,750（×2.20） | 56,030 → 123,250（×2.20） | 74,152 → 163,129（×2.20） | 没剔除 |
| 96303 | 31,840 → 70,040（×2.20） | 53,070 → 116,750（×2.20） | 56,030 → 123,250（×2.20） | 79,234 → 174,311（×2.20） | 没剔除 |

统计量（样本数 n=3，全部计入）：
- 心之钢：均值／中位数 31,840 → 70,040，标准差 0（×2.20）
- 米拉不灭龙血：均值／中位数 53,070 → 116,750，标准差 0（×2.20）
- 月魄剑匣：均值／中位数 56,030 → 123,250，标准差 0（×2.20）
- 春生：改前均值 76,093／中位数 74,893／范围 74,152～79,234／标准差 2,242；改后均值 167,401／中位数 164,762／范围 163,129～174,311／标准差 4,931（×2.20）

## 验证

只跑专项和直接相关场次，未推云端（留给合批）。全部 Godot 命令均加 `--audio-driver Dummy`、单进程执行。

- 新专项 `xiyou_tianqi_heal_rec`：133/133 通过（清单全项＋2a～2e 没重伤与重伤双态断言、防重复乘、无 +0 战报飘字、T952 P2-7 `next_unmute`、重伤 53 文案、关开关逐条退回、西游档同种子零差异）。
- 量数 `xiyou_tianqi_heal_rec -- --bench`：1/1 通过（A／B 两组 × 3 种子）。
- 直接相关现有场景（全部通过）：
  - `xiyou_tianqi_state_live`：165/165
  - `xiyou_tianqi_skill_category`：77/77
  - `xiyou_tianqi_t764_orb_sets`：29/29
  - `xiyou_tianqi_breaker_c2`：117/117
  - `xiyou_tianqi_reid`：205/205
  - `xiyou_tianqi_weak_b3a`：236/236
  - `xiyou_tianqi_miemiezi_k4`：70/70
  - `xiyou_tianqi_fukong_k3`：83/83（首次跑 `convert_second_same_turn_lands` 未定种偶发闪避红 1 条，重跑 83/83 全绿）
  - `xiyou_tianqi_qiyin_effects`：71/71
  - `xiyou_determinism`：310/310
  - `xiyou_heartsteel`（隔离 `HOME` 避开本机测试模式）：676/676
- 静态与工具检查：
  - `语法检查.py`：1793 个 `.gd`，0 问题
  - `天启篇数据校验.py`：全部通过（含直接扣血登记 159 个函数通过、全技能面板导出 0 违规）
  - `测试天启篇数据校验.py UnreadFieldT952`：2/2 通过（含 `actors` 与 `tune/T899/actors` 坏字段拦截）
  - `备注标签检查.py`：PASSED
  - `切档缓存登记.py`：通过（清理链 144 项，豁免 580 项）
  - `发行空壳.py check`：163 个脚本，1799 个函数都有（退出码 0）
  - `导出技能面板.py --check`：PANEL CHECK PASSED（0 处违规）
  - `工具回归.py`：28/29 项提交前通过，提交后补跑 `测试量数公共.py` 全绿
- 搜索 `tests/` 旧断言更新清单：
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_skill_category.gd:1495`（重伤 53 旧文案 → 新文案）
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_state_live.gd:218`（重伤 53 旧文案 → 新文案）

## 本分支提交

- 3b88c09aa 合并 batch/qifeng-1226g (b8cc10f6f) 进 luiluu/t963
- （本单交付提交见最新 HEAD）
