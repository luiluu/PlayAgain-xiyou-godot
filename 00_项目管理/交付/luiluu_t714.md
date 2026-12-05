# 交付：luiluu/t714

- 车道／工作者：C 规则·机制／小A（Gemini 4 Neon＋high，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-05 【小A·T714·未经审查】西游档智识护符显示统计与神秘的构史诡秘降伤修复（dev.待定）

- 依据：Kyo 12-05 事项 136；排查报告 `协作交接/核查报告/T713_宿傩智识护符与狗屎护符.md`（修法节）。
- 玩家可见：西游档「智识的演算」触发追加段后，主击暴击跳字不再被清空，连击总伤与战斗伤害统计同步计入追加段（数值与宿傩看破／追斩不变）；西游档「神秘的构史」的诡秘负项改为暴击时该次 HP 伤害 ×1/3、终伤结算正 HP 伤害 ×1/3（保留结算 ×0.5），不再出现负伤害或给目标回血，吸收与治疗不受影响，护符说明同步更新（**有玩家可见文字，待小o 文字审**）。天启篇零改动。
- 核心改动（全部加西游档守卫 `XState.current != null and not XTianqi.active(XState.current)` 与可回退开关，不动 `xiyou_export.py` 与 `generated/`，天启篇与无存档静态参照零改动）：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/state_effects.gd`：
    - 新增开关 `FIX_ERUDITION_1450 := true`（守卫 `erudition_1450_active()`）：西游档下状态 1450（智识1）Establish 走 `_erudition_establish_1450`，保留主击结果槽（伤害、命中、暴击、增减状态），每段追加沿用原式 `XPower.js_round(value * (0.8 + roll * 0.4))` 经 `rc.gain(target, "hp", -raw)` 走原有直接扣血链并读取过盾后 `hpDamage`，写入 `r.extra`、`r.record_hp` 与 `r.combo_hp`；合并追加段期间产生的增减状态后还原主击结果槽，不再调 `start_damage_popup`（避免与 `r.extra` 重复弹字）或清空主击结果槽。
    - 新增开关 `FIX_MYSTERY_1446_1448 := true`（守卫 `mystery_1446_1448_active()`）：西游档下状态 1444 保留 ×0.5；确认阶段状态 1446（神秘4）在 `value > 0`、HP 效果且暴击时改为 `floorf(c.value / 3.0)`，状态 1448（神秘6）在 `value > 0`、HP 效果时改为 `floorf(c.value / 3.0)`（预览与实算同口径），不再转负回血，元素吸收、治疗与 MP 技能不受影响。
    - 新增 `mystery_armor_rec` 与 `mystery_armor_view`：西游档下将防具 4977（神秘的构史）备注及 `meta` 中的诡秘说明行由「`爆伤结算*-300% 终伤结算*-300%`」改为「`暴击时伤害*1/3 终伤结算*1/3`」（保持 `结算伤害*50%` 不变）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/damage.gd`：新增开关 `FIX_CONFIRM_NEG_CLAMP := true`，`apply_fixed_mitigation` 在西游档下对原本非负且进入固定减伤的伤害候选（`res.value >= 0` 且 `row.resistance >= 0`）若确认阶段出现负值则先钳到 `0.0`（同原版 `finishSettlement`），保留原本属性吸收与治疗。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/combo_counter.gd`、`03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_scene.gd`：新增 `XComboCounter.hit_value(l)`，优先取 `l.combo_hp`（智识追加段写入主击＋追加合计），否则回退 `l.hp`／`l.mp`；连击次数仍按主技能命中计。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xdb.gd`、`03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/help_card.gd`：`XDB.rec` 与 `_rec_xiyou` 快慢两路同步返回西游档 4977 缓存副本（保证同对象）；`XHelpCard.detail_rows` 与 `_content` 调 `mystery_armor_view`，使老西游档已有 4977 实例也按新说明显示。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/canglong.gd`、`03_再刷重制_Godot/01_Godot工程/tests/xiyou_state_effects.gd`：`XCanglong.original_data()` 与 `xiyou_state_effects._fixes_off()` 一并关闭 T714 三个开关以保持冻结 v0.62.12 原版参照纯粹。
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t714_amulets.gd`／`.tscn`：新增 28 项回归专项，覆盖智识 MP 门槛（149,999／150,000／300,000／10 段上限）、与回退同随机流掉血逐点一致、单段暴击／非暴击、捌两次主击、宿傩看破与追斩、必中排除、击杀停止、护盾过盾数；神秘 1444／1446／1448 单项、三负叠加、三正不变、穿 4977 开战全六项叠加、暴击与非暴击、元素吸收／治疗／MP 伤害不受影响、确认负值保护与回退、说明卡新旧实例；天启篇与无存档零改动及 `XCanglong.original_data()` 回退。
- 验证：
  - `03_再刷重制_Godot/07_开发环境/语法检查.py`：1339 个 `.gd`，0 问题。
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check`：100 个脚本、1015 个函数通过（退出码 0）。
  - `03_再刷重制_Godot/07_开发环境/工具回归.py`：24/24 通过。
  - 本机无声单跑（`--headless --audio-driver Dummy`，干净临时 HOME）：`xiyou_t714_amulets` 28/28、`xiyou_state_effects` 32816/32816、`xiyou_help_card` 1075/1075、`xiyou_sukuna_battle` 700/700、`xiyou_t574_lag` 44/44。
  - 云端选测（提交 `613ac37541`，基准 `d1f0877548`）：743 个场景、16 片全部通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47505190543 。

## 交接板

- 下一步：T714 待甲档跨模型核查及 4977「神秘的构史」新说明文字交小o 审定。
- 用户试玩说明：西游档佩戴「智识的演算」时主击暴击跳字、连击总伤与独立伤害统计恢复完整；佩戴「神秘的构史」触发诡秘负面时不再打出负伤给敌人回血，护符说明已同步更新。
- 需要用户决定：无

## 进度账

- 西游档护符修复（T714）：智识护符显示与统计、神秘的构史诡秘降伤与说明修正完成，28/28 回归专项＋云端选测 743 场景通过（不改主表）。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XStateEffects.run_one` | 123 处（`git grep -nE 'XStateEffects\.run_one' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 123 处逐处结论：仅在西游档且命中状态 1446／1448（`confirm` `value_steps`）或状态 1450（`establish` `effect_program`）时走新分支；其余所有状态、天启篇存档及无存档静态调用全部落入原分支，行为不变。 |
| `XStateEffects.FIX_ERUDITION_1450`／`FIX_MYSTERY_1446_1448` | 新增回退开关（`git grep -nE 'FIX_ERUDITION_1450\|FIX_MYSTERY_1446_1448' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 逐处结论：仅在 `state_effects.gd`、`canglong.gd`（`original_data`）、`xiyou_state_effects.gd`（`_fixes_off`/`_fixes_on`）与 `xiyou_t714_amulets.gd` 中读写；置 `false` 即回退原版。 |
| `XDamage.apply_fixed_mitigation`／`FIX_CONFIRM_NEG_CLAMP` | 2 处（`git grep -nE 'apply_fixed_mitigation' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 2 处逐处结论：仅 `damage.gd:585`（`finish`）调用自身实现；新增钳零仅在西游档、`FIX_CONFIRM_NEG_CLAMP=true`、`row`/`cands` 非空、`resistance >= 0` 且原结算 `res.value >= 0` 但确认后 `< 0` 时生效，吸收、治疗及天启篇不受影响。 |
| `XComboCounter.hit_value` | 3 处（`git grep -nE 'XComboCounter\.hit_value' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 3 处逐处结论：新增静态辅助，供 `battle_scene.gd:2903` 与 `xiyou_t714_amulets.gd` 调用；记录无 `combo_hp` 时严格退回原有 `l.hp if l.hp != 0 else l.mp`，对其他技能零影响。 |
| `XDB.rec`／`_rec_xiyou` | 3485 处（`git grep -nE 'XDB\.rec\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 3485 处逐处结论：快慢两路均仅在 `name == "Armors"`、`id == 4977` 且西游档开关开启时返回缓存副本，其余全部表与记录零开销、原样返回；`xiyou_t574_lag` 44/44 验证快慢两路全表同对象。 |
| `XHelpCard.detail_rows`／`_content` | 149 处（`git grep -nE 'XHelpCard\.(content\|detail_rows)' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 149 处逐处结论：新增 `XStateEffects.mystery_armor_view(obj)` 仅对西游档中 `base/id == 4977` 且备注含旧诡秘文案的防具返回替换说明后的浅拷贝，其余物品原样直通，`xiyou_help_card` 1075/1075 通过。 |
| `XCanglong.original_data` | 30 处（`git grep -nE 'XCanglong\.original_data' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 30 处逐处结论：仅供冻结原版参照测试关闭西游档改写用；新增关闭 T714 三个开关与既有 `XXufeng`/`XXiyouNerf` 口径一致。 |

## 待交叉核查

- 甲档代码核查重点文件：`modes/xiyou/core/state_effects.gd`、`modes/xiyou/core/damage.gd`、`modes/xiyou/battle/combo_counter.gd`、`modes/xiyou/battle/battle_scene.gd`、`modes/xiyou/core/xdb.gd`、`modes/xiyou/ui/help_card.gd`、`modes/xiyou/core/canglong.gd`。
- 玩家可见文字（待小o 审）：防具 4977「神秘的构史」诡秘说明行改为 `特效:诡秘(30%概率为我方全体附加 结算伤害*50% 暴击时伤害*1/3 终伤结算*1/3 可能全都附加，也可能什么都没附加)`。

## 本分支提交

- `613ac3754` T714 西游档智识护符显示统计与神秘的构史诡秘降伤修复（dev.待定）
- 本交付单提交：T714 交付单入仓并补云端选测 run 47505190543 通过结果
