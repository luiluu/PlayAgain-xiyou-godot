# 交付：luiluu/t1001

- 车道／工作者：T1001 口语文字落地／cc（claude-sonnet-5-6，medium）
- 状态：进行中

WIP：文字已按定稿落地，场景测试还有红的（见下），未到可合并。到上下文停手线收尾。

## 变更记录草稿

## 2026-12-30 【cc·T1001·未经审查】启封口语文字按定稿改写（dev.待定）

- 玩家可见：装备、技能、状态、首领、工坊的口语说法改成短句书面写法；「普攻 N 套」改为「普攻 N 次，末次伤害 X%」；「给技能」改「捆仙」。（文字待小A 审）
- 删掉旧存档补偿的免费刷新封印及入口（连带：降难度时的免费重封一起没了）。
- 穿云弩「稳定伤害」的「稳定」是规则（固定值、不浮动、不暴击），已补回。
- 天衣、圣诞装直接改原文。
- T979 核查 P2-2 的 11 处技能说明补齐；已合 T979 定稿 f183ddb3e。
- 旧词检查加了本次停用的口语词；认字代码补认「行动速度」「限 1 次」。
- 另改了三个转换工具（通用书生成、数据校验、动作脚本白名单），跟着新措辞走。

## 交接板

- 下一步：接手收红测试；之后重导「全技能面板导出.tsv」、跑校验与交付自检、补云端选测。
- 用户试玩说明：文字变化，玩法不变（旧存档补偿入口除外）。
- 需要用户决定：无。

## 进度账

- 无变化（只改字）。

## 验证

- 语法检查：1823 个 .gd，0 个问题。
- 启封用词扫描：未豁免 0 处、问题 0 个。
- 工具回归：全部通过。
- 天启篇数据校验：退出 1。剩 F_STALE（导出表没重导成功：导出依赖的 skill_category 场景还红）。
- 场景：首轮 71 个红 60；改断言后重跑这 60 个，10 个转绿、50 个红；再跑其中 4 个，t771 绿，t549、card_cast、t848 仍红。之后又改了「每场限 1 次」一处，没重跑场景。没跑基线，所以哪些是本分支带来的、哪些原来就红，没分清。
- 红名单（第二轮，含上面 3 个）：fabao_card_t588、fabao_rework、orb_shop_ui、t549_gear_skills、t564_gear_passives、t678_growth_artifacts、t781_alien_bar、t955_debuff_terms、t957_state_tip_target、t986_kind_match、tianqi_affix_text、alien_gear、battle_rules、brand、burn_sword、card_cast、card_variance、element_fabaos、gear_card、gongfa_shop、heal_rec、old_state_resist、opening、pool_text、qiyin_equip、skill_category、skill_text、skill_uses、skills、state_live、state_text、suit_fixed、t566、t644、t655、t662、t663、t681_3c、t760_tanjiro、t764_orb_sets、t778_suit_signatures、t838_retune、t848、xinmo_traits、ui_skin_3a、ui_skin_card_k、ui_skin_card_o、xmas_t844、yunshang_shop。
- 要优先看：card_cast 报一批「倍率和实际差 ×1.11」；t549 卡面 ×127.5% 对期望 75%；r4_once_written_once、panel_cooldown_same_as_battle（限次写法一处已改，未复跑）。
- 没跑云端：应选场景超过 60，且本地还红。
- 截图：五类界面各 1280×720 与宽屏，放在工作树外的会话草稿目录 t1001/，未入库；拍在最后几处小改之前。装备卡单卡页的「宽屏」实际仍是 1280×720。

## 没做／偏离

- 定稿外仍有少量口语（如「最多 N 名／种／滴」、部分技能的「每回合 1 次」、隐藏说明里的「放完／耗光／半伤」）。
- 共用代码里的「敏捷／物防」字面量不改，靠显示层换词。
- 以身饲虎的「生命高于 50%」条件照定稿补，没自己核代码。
- 设计仓只本地提交了用词表一行（b5f293ab），没推。

## 可优化（流程／工具／效率）

- 建议：改措辞的单先跑一遍基线场景记下原有红项，省得分不清（归总装派单模板）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 | 逐处结论 |
| --- | --- | --- |
| `tianqi_attack_line.gd` `card_rows` | 只改返回文字 | 签名未变 |
| `tianqi_skill_category.gd` 认字正则与 `has_once` | 本文件内 | 放宽匹配，旧写法照认 |
| 删除 `has_free_pick`／`finish_free_pick`／`on_battle_start` | 调用处同批删掉 | 语法检查 0 问题 |

## 本分支提交

- fe157979b、8b16f673e、98ca624d0、b278360ac、2ffdd4f9e、f437595bf 及其后两个 WIP／交付单提交
