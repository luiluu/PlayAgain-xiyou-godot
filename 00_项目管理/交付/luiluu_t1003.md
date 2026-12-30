# 交付：luiluu/t1003

- 车道／工作者：T1003 吕布、惠惠自晕补齐与选招提速（小A，gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-30 【小A·T1003·未经审查】并入 T998、补齐吕布／惠惠／南宫恨自晕与耗魔代价、选招追击缓存提速与 P3-2/P3-3（dev.待定）

- 从 `main`（`6f9d4ba9b`）切出 `luiluu/t1003`，完成全部六项工作，严格不碰 48 号、西游档逐字节不变、不改任何技能数值系数：
  1. **摘入 T998（单提交 `a81189766`）**：摘入 `eecb84a10..16931b79c`（镜流 10192 全体追段、杰诺 64:2358 眩晕与自晕估分、182/101/47/92 估伤源头修），按核查报告第七节解两处冲突：`smart_ai.gd` `tq_hits` 结尾保留主线 `return XTianqiAttackLine.effective(a, rec, ...)` 且仅在前加 `if not has_seq: n = XTianqiFukong.repeats(a, rec, n)`（不带回 `seal_hits`）；同步重导 `04_验证/T893_技能类别/全技能面板导出.tsv`。
  2. **吕布（6）`164 鬼神连环击` 自身眩晕生效**（`modes/xiyou/tianqi_data/skill_rework.json`、`modes/xiyou/battle/smart_ai.gd`）：照 `2358`（状态 `234`）改法，将状态 `30`「眩晕（鬼神连环击）」由 `turns: 1` 恢复为原版 `turns: 2`（`autoRemovalTiming=2`，放完当回合末 `2→1`，下回合无法行动并在该回合末 `1→0` 解除）；学了 `512 鬼神`（`<passiveSTREG0030>`）时免疫照旧，AI `_self_stun_turns` 识别免疫状态不摊薄、未免疫时按 `÷2` 摊薄。
  3. **惠惠（153）`10008 终极爆裂·爆裂火球` 补齐耗尽魔法与自身眩晕 1 回合**（`modes/xiyou/tianqi_data/skill_rework.json`、`modes/xiyou/battle/smart_ai.gd`）：已核查 153 全部被动（`9999/10000/10001/10002/10003/10004/10005/10009`）、专武/法宝（`weapon:82`、`armor:115`）、进阶及设计稿，确认均无「免眩晕」「不耗尽」设定。新建启封专用自晕状态 `10896`（`new_states` 复制自 `29`，`auto: 2, turns: 2`，不污染公共状态 `29`），在 `10008` 保留原 `drop_if`（不带回旧 `user.hasSkill(5746)` 条件里的任何旧逻辑）并增加 `"mp_drain": 1.0, "self_states": [10896]`；同时扩展 `smart_ai.gd` `_self_stun_turns` 识别 `self_states` 与 CE 挂自晕，自动选招把自晕代价算入。
  4. **全库 152 名开放角色主动技自损代价普查与同类顺修**（`modes/xiyou/tianqi_data/skill_rework.json`、`03_转换工具/动作脚本挂状态白名单.json`）：扫描 `actor_nature.json` 全部 152 名开放角色（及 `base_line.json` 其余 4 人）共 1,058 条主动技并反向扫描全部 `restriction>=4` 状态与 `seq` 删改项，发现 3 处与第 2、3 项完全同性质、卡面写明但未完整生效的缺陷并顺手修复（详见文末清单）：
     - **153 惠惠 `10006 爆裂火球`**：原 `replace_cmd` 挂公共状态 `29`（`auto=2, turns=1`），放完当回合末即解除、下回合从未趴下；改为 `drop_cmd: Add State 5` + `"self_states": [10896]`（同步移除 `动作脚本挂状态白名单.json` 中过时的 `10006/29` 行），放完耗光魔法且下回合真趴下 1 回合。
     - **153 惠惠 `10007 真·爆裂魔法`**：卡面写「放完耗光魔力，趴下 2 回合」，原状态 `10826` 为 `auto: 1, turns: 2`，因 `fresh_self_state` 仅保护 `maxTurns==1`，放完当行动末即 `2→1`、实测只趴 1 回合；改为 `auto: 2, turns: 3`，放完耗光魔法且连续 2 回合不能动、第 3 回合末解除。
     - **122 南宫恨·狂刀／123 南宫恨·武道 `6039 神魔不许·恨锁天地`**：卡面写「放完自己 1 回合不能动并免死」，原版状态 `1833` 为 `auto=2, turns=2`，`skill_rework.json` 误改 `turns: 1` 导致当回合末解除、下回合从未不能动并免死；恢复为 `turns: 2`，并同步在 `_self_stun_turns` 识别。
  5. **选招提速（`021bc4357`）**（`modes/xiyou/battle/smart_ai.gd`）：`_tq_extra_per_foe` 在一次选招内按「行动者＋招＋主目标＋活敌集合＋视图」缓存（`_tq_extra_cache`），并按招缓存 `follow` 过滤链（`_tq_follow_cache`）；25 号全技能四敌由 `117.65ms` 压至 `84.99ms`（`-27.8%`），8 组角色选招结果与分数 SHA-256 逐位一致（`6c2a0b0979e5e347c6d10b68fb38248acb4a7a3c4fbcce71e6567f1ac48a2070`）。
  6. **核查报告 P3-2、P3-3 修复（`9fe454d17`）**（`modes/xiyou/battle/smart_ai.gd`、`tests/xiyou_t1003_self_stun_and_cache.*`）：P3-2 将 `score_candidate` 全体（含主副分算）、`seq_all` 与随机分支的追击伤害先与主招伤害合成每敌总伤再调 `damage_utility`，避免主招已打死的敌人追击再拿一份击杀分（注：随机招追击因此随主招一并 ×0.9，影响 38:1070、45:1188、68:2342、69:2415、99:8085，分数略降）；P3-3 新增 `_clears_all_foes` 逐个敌人判定能否击杀全部活敌，解决血量悬殊时总伤超总血但未清场却误免自晕摊薄的问题。
  7. **合前复核补修 5 项（P2-1／P2-2／P3-8／P3-4／P3-7，不动 P2-3 镇定与 P2-4 净化）**：
     - **P2-1**（`tests/xiyou_t998_smart_ai_fix.gd:255`）：补打印 `TEST_RESULT=` JSON 行（同 `xiyou_t990_smart_ai_est.gd`），避免合批测试框架误判失败。
     - **P2-2**（`modes/xiyou/tianqi_data/skill_rework.json`）：普查启封全库 `<HP Cost>` 招（`33:5434`、`64:2358`、`109:5763`、`115:5757`、`123:6037`、`129:5633/5635/5637`、`3913/3926-3929`、`834`），规则完全统一为 `XBattleLogic.can_pay_hp`（`hp > cost`，至少留 1 点血；血不够则 `can_use` 禁放、AI `legal()` 不选、`cost_multiplier` 计入低血代价）。将 `<HP Cost: 20%>` 从隐藏子招 `7471`（`note_remove: ["HP Cost"]`）迁至入口 `7481`/`7482`（`note_add: "\n<HP Cost: 20%>"`），血不足 20% 时入口挡住且选招不选，满血只扣一次 20%，不重复扣血。
     - **P3-8**（`modes/xiyou/tianqi_data/skill_rework.json`）：`162:10456 舍身剑` 在 `note_sub` 增加 `扣除自身最大生命的2.5% → 2%`，顶部消耗栏与实扣对齐，并重导面板 TSV。
     - **P3-4**（`modes/xiyou/battle/smart_ai.gd:1176-1186`）：删去 `_stun_state_turns` 中无人走的 `auto == 1` 分支并修正注释，只留 `auto == 2 and turns >= 2`。
     - **P3-7**（`modes/xiyou/tianqi_data/skill_rework.json`）：状态 `10896` 更名为「眩晕（爆裂火球）」（对齐 `30 眩晕（鬼神连环击）`、`234 眩晕（上古攻伐术）`），同步将共用 `10896` 的 `10006` 卡面「趴下1回合」统一为「自身眩晕 1 回合」（与 `10008` 及 T898 断言一致，`10007`／`10826` 保持「趴下」不变）。关于状态剩余回合（放招当回合 `state_turns=2`、卡面写 1）：详见正文第五节，不建议在 UI 硬减 1。
- 玩家可见：启封中吕布鬼神连环击（未学鬼神免疫时）、惠惠三招爆裂魔法与南宫恨恨锁天地的施放后自身眩晕／趴下及耗尽魔法代价均按卡面准确生效；鼬「万花筒血轮眼」生命不足 20% 时不可施放也不会把自己扣死；诛仙「舍身剑」消耗栏改回 2%；惠惠 `10006`/`10008` 与状态 `10896` 统一称「眩晕」；自动战斗选招会把自晕与扣血代价计入且大幅加快追击型角色选招速度；西游档不变。
- 验证：专项 `xiyou_t1003_self_stun_and_cache.tscn` `17/17`（补齐 P2-2／P3-8／P3-7 断言，原有 8 项核心修复单槽反向验证 `8/8` 全部变红咬住）；直接相关专项全绿（`xiyou_t998_smart_ai_fix` `33/33` 含 `TEST_RESULT=`、`xiyou_tianqi_t850_old_skills` `56/56`、`xiyou_tianqi_t826_r2` `92/92`、`xiyou_tianqi_smart_ai` `95/95`、`xiyou_tianqi_skills` `258/258`、`xiyou_tianqi_t838_retune` `55/55`、`xiyou_tianqi_skill_category` 随面板导出全过）；`语法检查.py`（1821 个 `.gd`，0 问题）、`发行空壳.py check`（166 脚本 1835 函数全齐）、`天启篇数据校验.py`（全部通过）、`导出技能面板.py --check`（0 违规）。

## 交接板

- 下一步：合前 5 项补修（P2-1／P2-2／P3-8／P3-4／P3-7）已补齐并推送 `luiluu/t1003`，可由总装合批（P2-3 镇定、P2-4 净化未动，待 Kyo 拍板）。
- 用户试玩说明：启封中吕布（未学鬼神时）放鬼神连环击、惠惠放三招爆裂魔法、南宫恨放恨锁天地后，下一回合会照卡面真的无法行动（惠惠魔法同时归零）；鼬生命不足 20% 时万花筒血轮眼不可放、不再扣死自己；诛仙舍身剑消耗栏显示 2%；自动战斗估算计入自晕与扣血代价、追击多角色选招更流畅；西游档行为不变。
- 需要用户决定：无（48 号与 P2-3 镇定／P2-4 净化均未动；文字涉及 `10006`「自身眩晕 1 回合」、状态 `10896`「眩晕（爆裂火球）」与 `10456` 消耗栏「2%」均由小A 直接对齐）。

## 进度账

- 无变化（T998 合入＋自晕代价补齐＋选招缓存提速与 P3-2/P3-3 尾项收口）。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSmartAI.expected_damage` | 71 处（`git grep -nE '[^[:alnum:]_]expected_damage[[:space:]]*\(' -- '*.gd'`） | 全在 `smart_ai.gd`、`battle_eval.gd` 及测试中；仅从 T998 摘入启封 `tq_on()` 预览路径的 `_establish_extra_mult` 与 `_self_cond_rate`，西游档逐字节不变（`0a_xiyou_byte_identical` 验证）。 |
| `XSmartAI.total_damage` | 17 处（`git grep -nE '[^[:alnum:]_]total_damage[[:space:]]*\(' -- '*.gd'`） | 全在 `smart_ai.gd` 内部及测试中；从 T998 摘入 `_jingliu_all_ratio` 与 `_tq_extra_per_foe`，并自动受益于 `_tq_extra_cache`，返回值逐位不变，西游档零变化。 |
| `XSmartAI.score_candidate` | 38 处（`git grep -nE '[^[:alnum:]_]score_candidate[[:space:]]*\(' -- '*.gd'`） | 全在 `smart_ai.gd` 内部及测试中；P3-2 在全体／随机／`seq_all` 分支将追击与主招先合伤再折分（追击为空时逐位不变），P3-3 用 `_clears_all_foes` 逐敌判定清场；仅 `tq_on()` 路径生效，西游档零变化，`xiyou_smart_ai_profile` 882/882 全过。 |
| `XSmartAI.tq_hits` | 9 处（`git grep -nE '[^[:alnum:]_]tq_hits[[:space:]]*\(' -- '*.gd'`） | 全在 `smart_ai.gd` 内部；按 T998 核查报告第七节仅在 `not has_seq` 时补读 `rec.repeats` 与 `XTianqiFukong.repeats`，结尾保留主线 `XTianqiAttackLine.effective(a, rec, ...)`，不带回 `seal_hits`。 |
| `XSmartAI._self_cond_rate` | 2 处（`git grep -nE '[^[:alnum:]_]_self_cond_rate[[:space:]]*\(' -- '*.gd'`） | 仅 `smart_ai.gd` 内部 `expected_damage` 调用；摘自 T998，受 `tq_on()` 守卫，西游档走不到。 |
| `XSmartAI._jingliu_gap_splash` | 4 处（`git grep -nE '[^[:alnum:]_]_jingliu_gap_splash[[:space:]]*\(' -- '*.gd'`） | 仅 `smart_ai.gd` 内部（`total_damage`、`score_candidate`、`_clears_all_foes`）调用；只读且受 `tq_on()` 守卫，保持原逻辑。 |
| `XSmartAI._self_stun_turns` | 8 处（`git grep -nE '[^[:alnum:]_]_self_stun_turns[[:space:]]*\(' -- '*.gd'`） | 仅 `smart_ai.gd` 内部及 T1003 专项调用；扩展识别 `self_states`（`10006/10007/10008`）、CE `6039→1833` 与 `autoRemovalTiming==2` 丢动数（P3-4 已删无人走的 `auto==1` 分支），照旧受 `tq_on()` 与免疫抗性检查守卫。 |
| `XSmartAI._tq_extra_per_foe` | 11 处（`git grep -nE '[^[:alnum:]_]_tq_extra_per_foe[[:space:]]*\(' -- '*.gd'`） | 仅 `smart_ai.gd` 内部及 T1003 专项调用；新增 `_tq_extra_cache`（按行动者＋招＋主目标＋活敌集合＋视图）与 `_tq_follow_cache`，所有调用方均为只读遍历，返回值与原实现逐位一致。 |
| `XSmartAI.seq_all_ratio` | 3 处（`git grep -nE '[^[:alnum:]_]seq_all_ratio[[:space:]]*\(' -- '*.gd'`） | 仅 `smart_ai.gd` 内部 `total_damage`/`score_candidate` 调用；未改自身行为（仅 T998 在同文件上下文紧邻改动），受 `tq_on()` 守卫。 |
| `XTianqiMiemiezi.keeps_own_target` | 3 处（`git grep -nE '[^[:alnum:]_]keeps_own_target[[:space:]]*\(' -- '*.gd'`） | 全在 `tianqi_miemiezi.gd` 与 `battle_logic.gd`；未改自身实现（仅 T998 在同文件新增只读 `ai_derived`），`xiyou_t998_smart_ai_fix` 33/33 全过。 |

---

## 一、153 惠惠设定核查（任务 3）

核查范围：`Actors.json`、`Classes.json`、`Skills.json`、`Weapons.json`、`Armors.json`、`States.json`、`skill_rework.json`（含 `gear`/`tune`）、`weak_affix_table.json`、`jinran.json`、`abyss_gear.json` 及设计稿 `重制设定/天启篇_全角色技能重构_v0.3.md`（§153）。

- **全部被动**：`9999 贫穷`（全属性 +15%）、`10000 天生魔力`（最大魔法 +20%）、`10001 爆裂魔法`（习得爆裂火球；每多学一招爆裂 +5% 最多 +10%）、`10002 爆裂の真意`（吃最高元素加成＋爆裂必暴）、`10003 红魔一族`（全属性 +15%）、`10004 真·中二的易怒症`（`_hidden_desc`：倒下时 10% 立刻起身，暂未实装，无免眩晕）、`10005 魔导师`（每回合回 30% 魔法）、`10009 无尽魔力`（已并入魔导师）。
- **专武／法宝**：`weapon:82 天外天·爆裂魔杖`（`_hidden_desc`：溅射 20% 暂未实装）、`armor:115 爆裂魔杖`（满魔法加成 +50% → +70%）。
- **进阶／弱者词条**：153 为强者档，无弱者词条，无进阶免眩晕或不耗尽设定。
- **结论**：无任何「免眩晕」「不耗尽」说法；设计稿明写「三招全给爆发和大招档，趴下的代价要真的在」。

---

## 二、全库 152 名开放角色主动技自损代价扫描清单（任务 4）

扫描范围：`actor_nature.json` 全部 152 名开放角色（另并核 `base_line.json` 多出的 141/161/172/180 共 156 人、1,058 条主动技），正向扫卡面文案＋反向扫 `skill_rework.json` 全部 `restriction>=4` 状态与 `seq` 删改指令。

### 2.1 发现未生效／少生效且直接修复（共 5 处，含派单点名 2 处＋扫出同性质 3 处）

| 角色 | 技能 | 卡面代价 | 改前实际 | 修法 |
|---|---|---|---|---|
| 6 吕布 | `164 鬼神连环击` | 使用后眩晕 1 回合（学 512 免疫） | 状态 `30` 被改为 `turns: 1`（`auto=2`），当回合末即解除，从未晕过 | `states["30"].turns = 2`（照 2358，512 免疫照旧） |
| 153 惠惠 | `10008 终极爆裂·爆裂火球` | 放完耗尽魔法，自身眩晕 1 回合 | `drop_if(user.hasSkill(5746))` 连同 `Mp -100%` 与 `Add State 29` 全删；且状态 29 仅 1 回合 | 保留 `drop_if`，新增 `mp_drain: 1.0`、`self_states: [10896]`（新建 `from: 29, auto: 2, turns: 2`，不改状态 29） |
| 153 惠惠 | `10006 爆裂火球` | 放完耗光魔力，趴下 1 回合 | `Mp -100%` 生效，但 `replace_cmd` 挂公共状态 `29`（`auto=2, turns=1`），当回合末解除、下回合从未趴下 | 改 `drop_cmd: Add State 5` + `self_states: [10896]`，并清理白名单 `10006/29` |
| 153 惠惠 | `10007 真·爆裂魔法` | 放完耗光魔力，趴下 2 回合 | `mp_drain: 1.0` 生效，但 `10826` 为 `auto: 1, turns: 2`，`fresh_self_state` 只保护 `maxTurns==1`，放完当行动末即 `2→1`，实测只趴 1 回合 | `states["10826"]` 改为 `auto: 2, turns: 3`（实测 T2、T3 均跳过、T4 恢复） |
| 122/123 南宫恨 | `6039 神魔不许·恨锁天地` | 施放后自己 1 回合不能动并免死 | CE 2471 挂状态 `1833`，原版 `turns=2` 被误改 `turns: 1`（`auto=2`），当回合末即解除，从未不能动并免死 | `states["1833"].turns = 2`（实测 T2 不能动带免死、T3 恢复） |

### 2.2 已核实正常生效的其他自损代价主动技

- **自晕／不能动**：64 杰诺 `2358 破血狂攻`（T998 已修 `234` 为 `turns: 2`，正常晕 1 回合）。注：152 徐凤年 `9995 剑九` 已在 `tune[T644]` 刻意取消 `self_states` 并删去卡面不能动文案，一致。
- **耗尽／失去魔法**：48 莉娜 `1212 炎帝`（`mp_drain: 0.5`，不动）、108 奈叶 `5706/5708/5709 厄临星爆`（`mp_drain: 1.0`）。
- **耗尽 TP**：37 天蓬元帅 `1098 神霄净世诀`、85 爱莉 `7320 妖精的魔法`、129 要乐奈 `5635 独奏风暴`、165 李逍遥 `10752 酒神咒`（均 `tp_drain: true`，`tianqi_skills.gd:3114` 归零）。
- **损失／消耗自身生命**：33 晴明 `5434 尸鬼尽封`（`<HP Cost: 50%>`，学 6919 免）、64 杰诺 `2358 破血狂攻`（`<HP Cost: 35%>`）、91 宇智波·鼬 `7471 天照` / `7481/7482 万花筒血轮眼`（CE 1516/1517 放 7471，实测 `hp 37270→29816` 扣 20.0%）、109 牢大 `5763 坠机`（实测 `37270→29816` 扣 20.0%）、129 要乐奈 `5633 即兴碎拨`（实测 `37270→33543` 扣 10.0%）/`5635 独奏风暴`（`<HP Cost: 10%>`）/`5637 随性伴音`（`<HP Cost: 30%>`）、162 诛仙 `10456 舍身剑`（9 段每段 `Hp -2%`，实测 `51634→42346` 扣 18.0%）/`10458 舍身剑·燃血`（`self_hp_to: 1`，实测降到 `1` HP，状态 `2720` `taken_pct: 50` 生效）、164 贝吉特 `9943 界王拳` / `10562 五十倍界王拳`（状态 `2567/2770` `hrg -5%`）、179 流萤 `10622 天火轰击`（扣 5% 当前生命转护盾）/`10623 完全燃烧`（耗全部护盾）、175 谷雨 `10292 一念花开，万象归春`（耗全部生命储备）、81 申公豹 `4830 神来之笔`（CE 1084 献祭队友）。

### 2.3 复核合前补修（原只列不改 2 项已按派单收口）

1. **162 诛仙 `10456 舍身剑`（P3-8，已修）**：`note_sub` 增加 `["扣除自身最大生命的2\\.5%", "扣除自身最大生命的2%"]`，顶部消耗栏与实扣每段 2% 对齐。
2. **91 宇智波·鼬 `7481/7482 万花筒血轮眼`（P2-2，已修）**：启封全部 `<HP Cost>` 招统一遵循 `XBattleLogic.can_pay_hp`（`hp > cost`，至少留 1 点血，不够禁放且 AI 不选）；已将 `<HP Cost: 20%>` 从隐藏子招 `7471` 迁至入口 `7481/7482`，满血施放仍只扣一次 20%，低血（≤20%）入口拦截且选招不选。

---

## 三、选招提速实测与逐位不变校验（任务 5）

同机同配置（75 级全技能含进阶 `5134/5139`、单槽 Godot、各预热 2 次后取 20 次／8 次均值）对比关缓存 vs 开 `_tq_extra_cache + _tq_follow_cache`：

| 场景 | 关缓存（ms） | 开缓存（ms） | 降幅 | 选招与分数 |
|---|---:|---:|---:|---|
| **25 雷加尔 4 敌** | `117.65` | **`84.99`** | **`-27.8%`** | `pick=329 sc=10094.161885353` 逐位一致 |
| 25 雷加尔 1 敌 | `39.26` | `30.75` | `-21.7%` | `pick=329 sc=10100.867508136` 逐位一致 |
| 47 酒剑仙 4 敌 | `78.07` | `62.43` | `-20.0%` | `pick=1200 sc=18064.781497266` 逐位一致 |
| 77 4 敌 | `56.94` | `40.41` | `-29.0%` | `pick=3758 sc=6984.628660135` 逐位一致 |
| 6 吕布 3 敌 | `59.07` | `42.22` | `-28.5%` | `pick=164 sc=5520.107779413` 逐位一致 |
| 153 惠惠 3 敌 | `72.88` | `49.42` | `-32.2%` | `pick=10007 sc=4340.890524114` 逐位一致 |
| 64 杰诺 3 敌 | `33.85` | `29.71` | `-12.2%` | `pick=2357 sc=4600.063026112` 逐位一致 |
| 170 镜流 3 敌 | `70.37` | `74.42` | 持平（无 follow 链） | `pick=10193 sc=9915.209628277` 逐位一致 |

- **8 组选招与全部候选分数 SHA-256**：关缓存 `6c2a0b0979e5e347c6d10b68fb38248acb4a7a3c4fbcce71e6567f1ac48a2070` ＝ 开缓存 `6c2a0b0979e5e347c6d10b68fb38248acb4a7a3c4fbcce71e6567f1ac48a2070`（逐位完全不变）。

---

## 四、反向验证（8/8 全部去掉修复即变红）

单槽逐项临时反改→跑 `xiyou_t1003_self_stun_and_cache.tscn`→按原始字节还原：

| 反向改动 | 结果 | 变红断言 |
|---|---|---|
| 吕布状态 `30` 改回 `turns: 1` | CAUGHT (`12/14`) | `2a_lubu_164_no512_stuns_next_turn`, `2c_lubu_164_ai_self_stun_cost` |
| 惠惠 `10008` 去掉 `mp_drain` 与 `self_states` | CAUGHT (`11/14`) | `3a_megumin_10008_mp_zero_and_stun_1turn`, `3b_megumin_10008_ai_cost`, `6b_p3_3_uneven_foes_not_treated_as_clear` |
| 惠惠 `10006` 改回 `Add State 29` | CAUGHT (`13/14`) | `4a_megumin_10006_mp_zero_and_stun_1turn` |
| 惠惠 `10007` 状态 `10826` 改回 `turns: 2, auto: 1` | CAUGHT (`13/14`) | `4b_megumin_10007_mp_zero_and_stun_2turns` |
| 南宫恨状态 `1833` 改回 `turns: 1` | CAUGHT (`13/14`) | `4c_nangong_6039_stun_1turn` |
| 停用 `_tq_extra_cache` 写入 | CAUGHT (`13/14`) | `5_follow_cache_hit_and_exact` |
| P3-2 退回全体追击分开 `damage_utility` | CAUGHT (`13/14`) | `6a1_p3_2_aoe_follow_no_double_kill_score` |
| P3-3 退回 `total_damage < foe_hp` | CAUGHT (`13/14`) | `6b_p3_3_uneven_foes_not_treated_as_clear` |

---

## 五、P3-7 说明：状态 10896 命名统一与剩余回合显示为何不改 UI

1. **称呼统一**：状态 `10896` 已由「趴下」改为「眩晕（爆裂火球）」（与 `30 眩晕（鬼神连环击）`、`234 眩晕（上古攻伐术）` 命名规则一致）；同时将共用 `10896` 的 `10006 爆裂火球` 卡面「趴下1回合」统一为「自身眩晕 1 回合」，与 `10008`（T898 断言锁定不得含「趴下」）完全对齐。`10007 真·爆裂魔法` 与其专属状态 `10826` 保持「趴下」不变（`xiyou_tianqi_skills.gd:887` 锁名 `"趴下"`，二者自身已一致）。
2. **剩余回合为何保持引擎真值 `state_turns` 不在 UI 硬减 1**：
   - 本引擎所有回合末扣减（`autoRemovalTiming=2`）的自身状态——包括吕布 `30`、杰诺 `234`/`235`、南宫恨 `1833`、惠惠 `10896`/`10826` 及大量自挂增减益——在放招当回合 `state_turns` 为 `N+1`（如 `2`），当回合行动结束后 `end_turn` 立刻扣 1 变为 `N`（`1`）。**进入下一回合（玩家真正打开指令／队伍状态面板查看角色为何不能动时），UI 已经显示为「1回合」（`10826` 显示「2回合」），与卡面完全一致。**
   - 若在 `party_status_panel.gd` / `enemy_state_icon.gd` 对自晕状态无条件减 1，实际不能动的下一回合会变成 `0回合`/`本回合`（反而错）；若只在「施放当回合」减 1 或隐藏，引擎不为普通状态保存「是否本回合刚施加」标记（`fresh_self_state` 在行动结束即清），且若当回合换下场（P3-1），状态在场下不走回合，换回来确实还剩 2 回合，UI 硬减 1 会与真实剩余回合不符。因此保持真值显示、不加特判是最稳妥做法。

---

## 云端与验证

- **云端选测**：没跑云端 — `选测.py main --list` 命中 100 个场景（>60 场），按公共规矩 v1.13 留给合批。
- **本机验证（全部单槽 Godot、`--audio-driver Dummy`，退出码全部 0）**：
  - `xiyou_t1003_self_stun_and_cache.tscn`：`17/17`（含 P2-2／P3-8／P3-7 断言，及 8/8 核心修复反向验证全部变红咬住）
  - `xiyou_t998_smart_ai_fix.tscn`：`33/33`（已输出 `TEST_RESULT={"passed":33,"total":33}`）
  - `xiyou_tianqi_t850_old_skills.tscn`：`56/56`
  - `xiyou_tianqi_t826_r2.tscn`：`92/92`
  - `xiyou_tianqi_smart_ai.tscn`：`95/95`
  - `xiyou_tianqi_skills.tscn`：`258/258`
  - `xiyou_tianqi_t838_retune.tscn`：`55/55`
  - `xiyou_tianqi_skill_category.tscn`（随 `导出技能面板.py --check` 实跑全过）
  - 首轮另已跑通：`xiyou_t990_smart_ai_est` `25/25`、`xiyou_smart_ai_profile` `882/882`、`xiyou_tianqi_weak_b3a` `237/237`、`xiyou_tianqi_weak_b3_mix` `26/26`
- **静态与门禁**：
  - `语法检查.py`：1821 个 `.gd`，0 个问题
  - `发行空壳.py check`：166 个脚本，1835 个函数都有
  - `导出技能面板.py --check`：0 处违规
  - `天启篇数据校验.py`：全部通过

## 待交叉核查

- 核查：cc。重点看：
  1. `a81189766` 摘入 T998 的 `tq_hits` 冲突解法是否严格按报告第七节保留主线 `return` 且未带回 `seal_hits`；
  2. `skill_rework.json` 的状态 `30`、`1833`、`10826`、新建状态 `10896` 与 `10006/10008` 的 `mp_drain`/`self_states` 配置是否准确、不改公共状态 `29`、不带回 `10008` 旧条件分支；
  3. `smart_ai.gd` 的 `_self_stun_turns`、`_tq_extra_cache`/`_tq_follow_cache`、P3-2 合并总伤折分与 P3-3 `_clears_all_foes` 逐敌清场判断是否只读、不影响西游档、未动 48 号。

## 本分支提交

- `a81189766` T1003(1): 摘入 T998（eecb84a10..16931b79c）按核查第七节解冲突并重导技能面板 TSV
- `cc2815974` T1003(2-4): 补齐吕布164/惠惠10008与10006/南宫恨6039自晕与耗魔代价及AI识别
- `021bc4357` T1003(4-5): 修正惠惠10007趴下2回合状态10826并缓存选招追击估算提速
- `9fe454d17` T1003(6): 修报告P3-2全体随机追击合伤折分与P3-3逐敌清场判断，补T1003专项测试
- `75430c173` T1003: 补充交付单 luiluu_t1003.md
- `58119e979` T1003: 补齐新建测试脚本 .gd.uid
- （本复核补修提交：P2-1／P2-2／P3-8／P3-4／P3-7 与交付单更新）
