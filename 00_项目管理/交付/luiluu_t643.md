# 交付：luiluu/t643

- 车道／工作者：T643 T628 K-C 13 名输出型超强者落表＋前置修复（小A，Gemini 4 Neon＋high，职级 P8）
- 状态：可合并
- 依据：私密仓 `重制设定/天启篇_超强者系数口径_T628_v1.1.md`（`f2f03d12`）第七节 K-C；Kyo 12-01 事项 125「全按推荐」定第六节 9 件（第 9 件选 A，钟离 107、屠苏 176 不在此卡，留 K-E）；Kyo 12-02 事项 125 批复（D305「按面板收口，改两个系数」）；公共规矩 v1.8＋附则 A、E。

## 变更记录草稿

### 2026-12-02 【小A·T643·未经审查】天启篇 T628 K-C 13 名输出型超强者系数落表（D305 面板收口）与 T642/T647 前置核查修复（dev.待定）
- 玩家可见：天启篇 13 名输出型超强者（渡鸦、米拉、拳一、饿狼、宿傩、五条悟、徐凤年、奈叶、三笠、甚尔、狂刀、黄泉、流萤）技能系数与全体招主副分算（12 个全体招施放时可选主目标、主副伤害分算与统一卡面）实装，渡鸦／三笠／流萤自带伤池统一收拢至 ≤30%，宿傩伤池 1.3→1.2（诅咒之王 +30%→+20%）；芙空龙气活性双防 −20% 对齐卡面；修复天启篇宿傩多段主招触发终式重复结算与倍率放大问题（仅天启篇生效，西游档零改动）。
- 覆盖层与开关：`03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_rework.json` 新增 `tune.T643`（叠在 `T644` 之后，由 `XTianqiBase.TUNE_T643` 控制，默认开，关掉＋`reload_table()` 完整回退至 T644）。依 D305 批复覆写 `9995 剑九`（0.75→0.40）与 `10218 释魂刀`（物攻 3＋生命 1%→物攻 0.95），不动 T644 机制与徐凤年普攻 `attack1`；底表 `rules.single_hit_cap_pending` 保留全部 23 条供回退，仅在 `tianqi_skills.gd` 与 `天启篇数据校验.py` 叠入 `T643` 时动态擦除 K-C 17 条（实表仅留 K-E 6 条：10312/10314/10315/10317/10318/10337）；13 人所有主动伤害招均严格守住 T628 1.2 档上限（饿狼 10263 25.8≤30、奈叶 5706～5709 25.0≤30、黄泉 10173 满幸运加段等效 3 段 16.875≤20）。
- 全体招主副分算与卡面定稿（验收 6）：12 个全体招（5696/5703/5704/5705/5710/6028/10126/10143/10150/10151/10261/10623）接入 `sub_coef`，按小A 定稿写法统一卡面（单段 `伤害：主目标 …×A，其余每个敌人 …×B`；多段 `伤害：主目标每段 …×A（N段），其余每个敌人每段 …×B`；效果行统一加 `效果：施放时选一名敌人作主目标`）；核查屠苏持武者换人（`_is_sub` 回溯 `XTusu.outer_subject`）与云裳千军入袖（`XYunshang.targets` 收袖后 `set_main`＋`calculate_split` 语义一致）。
- 前置修复（验收 7～10）：
  - T642 核 P2-1：`battle_logic.gd` `_forced_run` 收尾补 `XTianqiSkills.clear_main(u)`；`tianqi_skills.gd` `_cast_run` 经 `_cast_main_restore` 复原本次写入的 `_mains`；`sub_ratio` 与 `main_default` 以 `_ignore_mains` 屏蔽既有 `_mains` 查表。
  - T642 核 P2-2：`tianqi_skills.gd` `splits` 补 `skill.has("stypeId")` 与 `XTianqiSkills.formula(` 前缀守卫；`smart_ai.gd` `score_candidate` 补 `not item`；补 `662 火海`（`foe_skill(actor_only)`）与同号道具回归。
  - T642 P3：`xiyou_tianqi_main_sub.gd` `pick_default_best` 用不同魔防怪真测主伤预演最高并挂 `<boss>` 真测首领优先；`start_turns` 开战清 `_mains`。
  - T647 核 P3⑤：`tianqi_fukong.gd` `ST_QI_ACTIVE` 补魔防 `dataId: 5`（双防 −20%），卡面改「双防−20%」；`damage_ledger.json` 登记 `module.fukong.radiant_counter`（`per_turn: 1, ratio: 1.0, enforced: true, basis: "own_action"`）。
- 过程修 bug：修 `sukuna.gd` 终式 `tq_ops` 换算漏除 `XTianqiSkills.hit_weight(sd)`（同步补 `发行空壳特例.json`）及 `apply` 未防 `split_effects` 重复触发终式（加 `cast["term_done"]`）；修 `t445_book_probe.gd` 强制量条件全中未置 `prep.state` 导致漏量米拉 `10151`；顺手修合入 `main`（`31bce74d5` T650）后暴露的 `tianqi_miemiezi.gd` `_logic` 强引用 `XBattleLogic` 泄漏（改 `WeakRef`，同步消除 `xiyou_tianqi_swap_view` `p3_2_hold_released` 失败）。
- 实测与回归：炼狱 80% 三种子实测 13 人全部 ≤3.39× 弱顶（硬线 ≤3.4×）、D209 名次均值严格递减 0 倒挂；新增 `tests/xiyou_tianqi_t643.tscn/.gd`（13/13）覆盖 D305 系数、伤池、12 全体招主副与卡面、宿傩终式防重复、三笠／饿狼成长态与饿狼星空 2 动、回退与西游档零改动；同步受影响旧测试并通过全部单跑与云端选测。

## 交接板

- 下一步：
  - 本单（T643 / K-C 输出型 13 人）已完成；后续 K-E（T645 辅助 4 人：钟离 107、谷雨 175、屠苏 176、璇 177）合入后清空 `single_hit_cap_pending` 余下 6 条（10312/10314/10315/10317/10318/10337）。
  - **与并行车道 T645 合并提示**：T645 同期修改了 `skill_rework.json`、`tianqi_base.gd`、`tianqi_skills.gd`、`天启篇数据校验.py` 与 `tests/xiyou_tianqi_main_sub.gd` 的 `live_table_no_sub` 断言；本分支已将 `T643` 独立分段，并将 `xiyou_tianqi_main_sub.gd` 改为 `live_table_sub_valid`（检验现表所有带 `sub_coef` 的技能行均合法，不限定具体哪几招），若与 T645 同行冲突留总装按两段合并即可。
- 用户试玩说明：
  - 天启篇 13 名输出型超强者的全体招（如米拉黑日焚界、饿狼伽马射线暴、流萤完全燃烧等 12 招）施放时现在可指定一名「主目标」，主目标吃全额系数、其余敌人按副系数结算，技能说明已按统一格式更新。
  - 13 名输出型超强者在炼狱 80% 下的峰值梯队收口为 `#1 渡鸦 962k → #20 流萤 544k`（全种子 ≤3.39× 弱顶，无倒挂），芙空龙气活性双防 −20% 与卡面一致。
- 需要用户决定：无（剑九／释魂刀按面板覆写及收口方案均已获 Kyo 12-02 D305 批复执行）。

## 进度账

- T628 超强者系数重标（K-C 输出型 13 人）：0% → 100%，依据：`tune.T643` 落表、12 全体招主副分算与卡面定稿、炼狱 80% 三种子实测全 ≤3.39× 弱顶且 D209 均值 0 倒挂、三笠／饿狼成长态与星空 2 动回归通过。
- T642 核查 P2-1／P2-2／P3 与 T647 核查 P3⑤：待修 → 100%，依据：`battle_logic.gd`、`tianqi_skills.gd`、`smart_ai.gd`、`tianqi_fukong.gd`、`damage_ledger.json` 修复并补回归（`xiyou_tianqi_main_sub` 51/51、`xiyou_tianqi_fukong_k1` 63/63、`xiyou_tianqi_phase4_modules` 85/85）。

## 可优化（流程／工具／效率）

- 已做：`tests/virtual_player/t445_book_probe.gd` 强制量条件全中分支支持为带 `prep` 字段的技能预挂 `prep.state` 与 `xtq_prep_turn_<sid>`，避免带准备回合的新招（如米拉 `10151`）在探针里只量出 0 伤准备招（回退：去掉该 7 行预挂判断即可）。
- 建议：`xiyou_tianqi_phase4_modules.gd`、`xiyou_garou_battle.gd`、`xiyou_sukuna_battle.gd` 在本机直接跑时若未隔离 `HOME` 会读到本机 `user://` 全局配置（类似 T661 修 `xiyou_tianqi_swap_view`）；建议后续工具车道在 `测试夹具` 统一隔离 `XConfig` 路径，减少本机单跑误报（预计省每次排查 10～15 分钟）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiBase.TUNE_T643` | 34 处（`git grep -nE 'TUNE_T643' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 34 处逐处结论：1 处定义（`tianqi_base.gd:60` 默认 `true`）、1 处运行时读（`tianqi_skills.gd:86` 控制 `tune.T643` 覆盖层）、1 处探针开关（`t445_book_probe.gd:160` `--no-t643`）、31 处测试隔离与分态（`xiyou_tianqi_t643/t644/main_sub/phase4/skills/t528`、`xiyou_gojo`），关掉即完整回退至 T644，西游档恒不生效。 |
| `XTianqiSkills.data` | 82 处（`git grep -nE 'XTianqiSkills\.data\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 82 处逐处结论：仅在 `tune` 叠层末尾新增 `"T643"`（受 `TUNE_T643` 开关控制，叠入时擦除 K-C 17 条 pending、关掉保留底表 23 条），返回结构与既有字段完全一致；全部 82 处（`guyu/tianqi_base/tianqi_drop/tianqi_element_effects/tianqi_weak_clear/k_calibrate` 及各专项测试）均透明读取合并后表，且已由 `天启篇数据校验.py` 与 `测试天启篇数据校验.py`（200/200）及核心专项全绿验证无破坏。 |
| `XTianqiSkills.splits` | 18 处（`git grep -nE '[^[:alnum:]_]splits[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 18 处逐处结论：1 处定义（`tianqi_skills.gd:1167`）、3 处内部调用（`set_main`/`_cast_main`/`sub_ratio`）、2 处战斗调用（`battle_scene.gd:2250`、`smart_ai.gd:1063`）、12 处测试（`xiyou_tianqi_main_sub`/`t643`）；新增 `skill.has("stypeId")` 与 `XTianqiSkills.formula(` 前缀守卫仅拦截同号道具与非改写敌招（如 `662 火海`），合法全体改写招行为不变，51/51＋13/13 全过。 |
| `XTianqiSkills.main_target` | 12 处（`git grep -nE '[^[:alnum:]_]main_target[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 12 处逐处结论：2 处为 `XTianqiWeakAffix.main_target` 同名无关函数（`tianqi_weak_affix.gd:247`/`tianqi_weak_b2.gd:189`）；1 处定义（`tianqi_skills.gd:1245`）与 9 处测试调用（`xiyou_tianqi_main_sub`）；函数签名与返回值不变，仅底层 `_is_sub` 增加 `_ignore_mains` 与屠苏宿主回溯支持。 |
| `XTianqiSkills.main_default` | 2 处（`git grep -nE 'main_default[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 2 处逐处结论：1 处定义（`tianqi_skills.gd:1224`）、1 处调用（`main_of` 第 1220 行）；仅在预演循环前后加 `_ignore_mains = true / _force_sub = false` 并精确复原旧值，消除既有 `_mains` 对默认主目标比较的污染，不改变返回类型。 |
| `XTianqiSkills.sub_ratio` | 7 处（`git grep -nE 'sub_ratio[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 7 处逐处结论：2 处为 `XTianqiGear.sub_ratio` 同名无关函数（`tianqi_gear.gd:646/668`）；1 处定义（`tianqi_skills.gd:1293`）、1 处 AI 调用（`smart_ai.gd:1068`）、3 处测试（`xiyou_tianqi_main_sub`）；补 `_ignore_mains = true` 与旧值复原，修复已有 `_mains` 时对副目标算出 1.0 的问题，`sub_ratio_ignores_mains` 回归通过。 |
| `XTianqiSkills._cast_main` | 4 处（`git grep -nE '_cast_main[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 4 处逐处结论：1 处定义（`tianqi_skills.gd:1253`）、1 处生产调用（`_cast_run` 第 2348 行）、2 处专项测试（`xiyou_tianqi_main_sub:222/227`）；返回值由 `void` 改为快照 `Dictionary` 供 `_cast_main_restore` 复原，唯一生产调用处已配对接收并复原。 |
| `XTianqiSkills._cast_run` | 4 处（`git grep -nE '_cast_run[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 4 处逐处结论：1 处定义（`tianqi_skills.gd:2347`）、1 处内部调用（`_cast` 第 2342 行）、2 处专项测试（`xiyou_tianqi_main_sub:214/217`）；将原三处 `return logs` 合并到统一出口前执行 `_cast_main_restore(main_snap)`，日志与伤害语义完全不变。 |
| `XTianqiSkills.start_turns` | 7 处（`git grep -nE 'XTianqiSkills\.start_turns[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 7 处逐处结论：1 处生产调用（`battle_logic.gd:457` 开战初始化）、6 处专项测试（`xiyou_tianqi_main_sub` 1 处、`xiyou_tianqi_skills` 5 处）；仅在 `clear_marks` 后补 `_mains.clear()` 清理跨战残留，对已有开局逻辑零副作用。 |
| `XTianqiSkills.clear_main` | 10 处（`git grep -nE 'clear_main[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 10 处逐处结论：1 处定义（`tianqi_skills.gd:1288`）、2 处生产调用（`battle_logic.gd:1545` `act` 收尾与 `2196` `_forced_run` 收尾）、7 处专项测试；仅新增 `_forced_run` 收尾调用，实现无改动。 |
| `XBattleLogic._forced_run` | 9 处（`git grep -nE '_forced_run[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 9 处逐处结论：1 处定义（`battle_logic.gd:2147`）、2 处生产调用（`battle_logic.gd:2128/2143`）、1 处测试覆写（`xiyou_smart_ai_revive:26`）、5 处测试调用（`xiyou_state_effects`/`xiyou_tianqi_enemy_ai`/`xiyou_tianqi_main_sub`）；仅在收尾补 `XTianqiSkills.clear_main(u)`，对西游档和无主副技能为空操作。 |
| `XSmartAI.score_candidate` | 18 处（`git grep -nE 'score_candidate[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 18 处逐处结论：1 处定义（`smart_ai.gd:1008`）、5 处内部调用（`smart_ai.gd:371/1130/1134/1179/1199`）、12 处测试调用；第 1063 行补 `not item` 守卫仅阻止道具被误判为全体主副分算技能，所有技能评分分支零改动。 |
| `XSukuna.tq_ops` | 3 处（`git grep -nE 'XSukuna\.tq_ops[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 3 处逐处结论：1 处生产调用（`tianqi_modules.gd:25`）、2 处测试（`xiyou_tianqi_skills:1168`、`xiyou_tianqi_t643:176`）；终式换算分母由 `coef` 改为 `coef * XTianqiSkills.hit_weight(sd)`，对原 `atk:1` 技能（`hit_weight=1.0`）完全等价，对 `stats` 权重非 1 技能（如 T643 `10230`）消除终式倍率放大 bug；同步在 `发行空壳特例.json` 补 `XTianqiSkills.hit_weight`。 |
| `XSukuna.apply` | 5 处（`git grep -nE 'XSukuna\.apply[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 5 处逐处结论：2 处生产调用（`battle_logic.gd:2930/3010`）、3 处测试（`xiyou_tianqi_skills:1172`、`xiyou_tianqi_t643:182/183`）；仅在天启篇触发终式时设 `cast["term_done"] = true` 防止 `split_effects` 重复打终式，西游档（`not _tq()`）与普通斩击路径零改动，`xiyou_sukuna_battle` 700/700 全绿。 |
| `XTianqiFukong.state_rec` | 1 处（`git grep -nE 'XTianqiFukong\.state_rec[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 1 处逐处结论：仅 `xdb.gd:193` 查表外芙空状态 `11501～11505`；仅给 `ST_QI_ACTIVE`（11504）traits 补魔防 `dataId: 5`（0.8）与卡面改「双防−20%」，对其余状态零影响，`xiyou_tianqi_fukong_k1` 63/63 全绿。 |
| `XTianqiMiemiezi.start_battle` / `end_battle` / `damage_ops` / `_note_kill` | 1 / 1 / 8 / 3 处（`git grep -nE 'XTianqiMiemiezi\.(start_battle\|end_battle\|damage_ops)\(\|_note_kill\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 13 处逐处结论：`start_battle`/`end_battle` 仅由 `tianqi_fukong.gd:846/856` 转发、`damage_ops` 1 处生产调用（`tianqi_fukong.gd:1066`）＋7 处测试（`xiyou_tianqi_miemiezi_k4`）、`_note_kill` 2 处内部调用（`tianqi_miemiezi.gd:747/751`）＋1 处定义；仅将静态强引用 `_logic` 改为 `WeakRef`（`_logic_ref`＋`_live_logic()`），战斗存续期间等价、出作用域后自动释放，`xiyou_tianqi_miemiezi_k4` 70/70 与 `xiyou_tianqi_swap_view` 62/62 全绿。 |

## 数值报告：逐种子分布

量数口径：`tests/virtual_player/t445_book_probe.tscn -- --tier=all --book-build=lianyu --noisy --seed=<1|2|3>`（D271 C 模板、Lv81、80% 熟练度、75% 烙印、D282 8/6/5 秘籍格；13 名输出型超强者＋强顶代表 1 狗逍遥／22 维利／2 绿司机＋弱顶代表 3 艾坤／18 雪清寒／12 斯盖；流萤沿用 T496 口径取不含 10% 随机再放的 `peak_base`，其余 12 人与强弱代表取 `peak`；剔除无，全部计入）。

### 一、三轮调优汇总对照

- **第 1 轮（纯按 T628 纸面目标 ÷2.5，seed 1，含宿傩/米拉 bug 修复后）**：弱顶 333,480（艾坤）、强顶 567,054（狗逍遥）、超顶 2,335,847（甚尔）→ 超÷弱 = **7.00×**。
- **第 2 轮（面板标定，未去米拉/饿狼/三笠/流萤高 `mhp`，未覆写剑九/释魂刀）**：三种子超÷弱 = 3.92× / 4.62× / 5.41×（触发两轮封顶停手报 Kyo，获 12-02 **D305** 批复放行覆写剑九/释魂刀与去高 `mhp` 定向收口）。
- **第 3 轮（D305 最终定稿，已落 `tune.T643`）**：

| 种子 | 超顶 | 强顶 | 弱顶 | 超÷弱 | 强÷弱 | 剔除没有、为什么 |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | 990,029（渡鸦） | 567,054（狗逍遥） | 333,480（艾坤） | 2.97× | 1.70× | 没剔除（全部计入） |
| 2 | 954,320（五条悟） | 567,054（狗逍遥） | 312,879（艾坤） | 3.05× | 1.81× | 没剔除（全部计入） |
| 3 | 957,058（渡鸦） | 635,100（狗逍遥） | 282,600（艾坤） | 3.39× | 2.25× | 没剔除（全部计入） |

统计量（样本数 n=3，全部计入）：
- 超÷弱：均值 **3.14×**，中位数 **3.05×**，最小～最大 **2.97×～3.39×**（全部 ≤3.40× 硬线），标准差 **0.222**。
- 强÷弱：均值 **1.92×**，中位数 **1.81×**，最小～最大 **1.70×～2.25×**，标准差 **0.289**。

### 二、D305＋R1 最终逐人三种子分布（D209 名次均值严格递减，0 倒挂）

| D209 名次 | 角色 | 峰值招 | 种子 1（÷弱顶） | 种子 2（÷弱顶） | 种子 3（÷弱顶） | 均值 | 中位数 | 标准差 |
| ---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 167 渡鸦 | 10125 黑翼裁决 | 990,029 (2.97×) | 938,721 (3.00×) | 957,058 (3.39×) | 961,936 | 957,058 | 25,999 |
| 2 | 168 米拉 | 10151 黑日焚界（裸木桩） | 803,992 (2.41×) | 889,572 (2.84×) | 915,432 (3.24×) | 869,665 | 889,572 | 58,326 |
| 3 | 163 拳一 | 9938 认真一拳 | 869,029 (2.61×) | 883,082 (2.82×) | 846,629 (3.00×) | 866,247 | 869,029 | 18,385 |
| 4 | 173 饿狼 | 10263 认真一拳 | 870,192 (2.61×) | 834,460 (2.67×) | 880,936 (3.12×) | 861,863 | 870,192 | 24,332 |
| 5 | 172 宿傩 | 10231 伏魔御厨子 | 839,850 (2.52×) | 855,486 (2.73×) | 883,678 (3.13×) | 859,671 | 855,486 | 22,212 |
| 7 | 180 五条悟 | 10641 虚式「茈」·放 | 804,540 (2.41×) | 954,320 (3.05×) | 804,540 (2.85×) | 854,467 | 804,540 | 86,476 |
| 8 | 152 徐凤年 | 9995 剑九 | 841,960 (2.52×) | 841,960 (2.69×) | 841,960 (2.98×) | 841,960 | 841,960 | 0 |
| 10 | 108 奈叶 | 5706 厄临星爆 30% | 812,446 (2.44×) | 776,925 (2.48×) | 746,532 (2.64×) | 778,634 | 776,925 | 32,990 |
| 13 | 95 三笠 | 10731 后颈斩 | 689,763 (2.07×) | 789,351 (2.52×) | 739,283 (2.62×) | 739,466 | 739,283 | 49,794 |
| 14 | 171 甚尔 | 10218 释魂刀 | 714,948 (2.14×) | 672,778 (2.15×) | 759,199 (2.69×) | 715,642 | 714,948 | 43,215 |
| 17 | 122 狂刀 | 6026 雨龙泣 | 669,890 (2.01×) | 750,276 (2.40×) | 669,890 (2.37×) | 696,685 | 669,890 | 46,411 |
| 18 | 169 黄泉 | 10173 八雷飞渡 | 607,124 (1.82×) | 761,715 (2.43×) | 607,566 (2.15×) | 658,802 | 607,566 | 89,126 |
| 20 | 179 流萤 | 10623 完全燃烧(base) | 581,863 (1.74×) | 537,498 (1.72×) | 513,314 (1.82×) | 544,225 | 537,498 | 34,766 |
| 强顶 | 1 狗逍遥 | 3632 万剑归一 | 567,054 (1.70×) | 567,054 (1.81×) | 635,100 (2.25×) | 589,736 | 567,054 | 39,286 |
| 弱顶 | 3 艾坤 | 506 大灌篮！ | 333,480 (1.00×) | 312,879 (1.00×) | 282,600 (1.00×) | 309,653 | 312,879 | 25,595 |

注：渡鸦伤池 `1.10×1.05 = 1.155`、三笠 `1.25×1.04 = 1.300`、流萤 `1.10×1.05³ = 1.273`（全部 ≤×1.30），宿傩伤池 `1.30 → 1.20`；依 D305 批复接受 `#20 流萤`（544k）低于种子 3 强顶狗逍遥（635k，同 T496）。

### 三、三笠／饿狼成长态与饿狼星空 2 动实测（验收 4，`tests/xiyou_tianqi_t643.tscn`）
- **三笠（95）成长态（Lv81 `10731 后颈斩` 实战结算）**：锻炼 0 次／0 阶（弱者 `1.0×`）实打 `7,084` → 锻炼 10 次／3 阶（强者 `1.5×`＋锻炼 `+25%`）实打 `13,284`（1.875×）→ 锻炼 10 次／4 阶（超强者 `2.5×`＋锻炼 `+25%`）实打 `22,140`（3.125×），档位梯级严格递增且单段不超 4.4。
- **饿狼（173）成长态与星空每回合 2 动**：7 形态 `battle_tier` 严格对齐 `[弱, 弱, 强, 强, 超, 超, 超]`；过渡招 `10256 大发劲`／`10257 极发劲` 拆 2 段且单段 ≤4.4；西游档四臂／星空照旧固定 2 动，天启篇四臂／星空经 `XGarou.action_plus_set` 挂 10% 再动并受 `ACTION_CAP` 封顶 2 动；真走回合 2 动连招实测：`10261 伽马射线暴 (27,009) ＋ 10260 核分裂重力拳 (18,550) = 45,559`（约为单招 `10263 认真一拳 (37,616)` 的 1.21×，不过线），且同回合第 1 动 `10262 模式：琦玉`→第 2 动 `10263 认真一拳` 完整触发并清 `saitama`。

### 四、验收 12：米拉终焉王权（10164）口径单列对照
- 常规 `t445_book_probe` 统一横评口径为单人裸木桩（未预挂 `2593` 物防崩解、`2594` 魔防崩解与敏捷降低，`XMira.tq_sovereignty_kinds = 0`），因此主表米拉 `10151 黑日焚界` 为未带终焉王权减益的口径。
- 另在 `t445_book_probe.gd` 新增可选开关 `--mira-sovereignty`（默认关）补跑满终焉王权三减益（`2593`＋`2594`＋`buffs[6]=-1` 敏捷降低，含终焉王权 `+15%` 与双防崩解减防净增幅 `×1.218`）三种子对照：

| 口径（168 米拉 `10151 黑日焚界`） | 种子 1（÷弱顶） | 种子 2（÷弱顶） | 种子 3（÷弱顶） | 均值 | 相对裸木桩 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 常规裸木桩（0 减益，主表口径） | 803,992 (2.41×) | 889,572 (2.84×) | 915,432 (3.24×) | 869,665 | 1.000× |
| 满终焉王权（`2593`/`2594`/敏捷降低，3 减益） | 979,372 (2.94×) | 1,083,620 (3.46×) | 1,114,816 (3.94×) | 1,059,269 | 1.218× |

### 五、验收 11：超强者施放别档技能全扫描与 `k_calibrate` 运行时封顶
- **`k_calibrate.gd:186`**：已改经 `_runtime_caps()` 按三档代表角色实时调 `XTianqiBase.single_hit_cap(a)`，实测输出 `{"弱者": 8.0, "强者": 11.0, "超强者": 4.4}`。
- **超强者施放别档技能四路全扫描（基于 `skill_rework.json` 合并后实表＋`generated/db/`）**：
  1. 职业表学习非超强者技能：共 2 条——`152 徐凤年 → 10085 剑道唯吾`（归属强者 147，纯被动无伤害）；`122 南宫恨·狂刀 → 6039 神魔不许·恨锁天地`（归属强者 123，终式全体，单段 `eff = 4.0 ≤ 4.4`，不越超强者单段上限）。
  2. 无 `actor` 通用／装备伤害招：共 168 条，最高单段 `eff = 3.0`（`670 束缚之术`），**0 条超 4.4**。
  3. 通用秘籍／心法（`general_books.json`、`secret_books.json`）伤害招：0 条，**0 条超 4.4**。
  4. 超强者可穿戴装备 `traits(code=43)` 非超强者伤害招：共 18 条，最高 `eff = 3.0`（`670 束缚之术`、`3648 盗梦`），**0 条超 4.4**。

## R1 核查逐条回执（回应私密仓 `协作交接/核查/核查_T643_cc.md`）

- **P2-1（回退开关不完整）**：已修（提交 `0357c68cc`）。`skill_rework.json` 底表 `rules.single_hit_cap_pending` 恢复全部 23 条；`tianqi_skills.gd` 与 `天启篇数据校验.py` 叠 `tune` 时仅当 `key == "T643"` 才擦除 K-C 17 条；`xiyou_tianqi_t643.gd` `rollback_to_t644` 补断言验开开关 17 招为 `4.4`、关开关 17 招全部回 `11.0`（13/13 通过）；`xiyou_tianqi_phase4.gd` 同步撤掉 `10140` 临时补丁（185/185 通过）。
- **P2-2（三招满条件超 T628 1.2 档上限）**：已修（提交 `0357c68cc`），三招全部压回档内且不破任何名次：
  - 饿狼 `10263`：改 4 段×`物攻2＋魔攻8%＋生命上限2%`（单段含档 `6.45 ≤ 11`，4 段满条件含档 **`25.8 ≤ 30`**），三种子均值 `861,863`（稳居 `#3 拳一 866,247` 与 `#5 宿傩 859,671` 之间）；
  - 奈叶 `5706/5708/5709`：改 5 段×`魔攻2×耗魔比例`（上限 100%，单段含档 `5.0 ≤ 11`，5 段满条件含档 **`25.0 ≤ 30`**），三种子均值 `778,634`（稳居 `#8 徐凤年 841,960` 与 `#13 三笠 739,466` 之间）；
  - 黄泉 `10173`：改基础 2 段×`物攻1＋生命上限5%`（单段含档 `5.625 ≤ 11`，基础 `11.25 ≤ 20`，满幸运加段等效 3 段含档 **`16.875 ≤ 20`**），三种子均值 `658,802`（稳居 `#17 狂刀 696,685` 与 `#20 流萤 544,225` 之间）。
  - 复跑全 13 人炼狱 80% 三种子：超÷弱 `2.97× / 3.05× / 3.39×`（全 ≤3.40×）、D209 名次均值 0 倒挂。
- **验收 11**：已修（提交 `0357c68cc`）。`k_calibrate.gd:186` 改用 `_runtime_caps()` 读运行时 `XTianqiBase.single_hit_cap(a)`；交付单「五、验收 11」补齐超强者施放别档技能四路全扫描明细。
- **验收 12**：已补（提交 `0357c68cc`）。交付单「四、验收 12」单列米拉终焉王权裸木桩 vs 满三减益（`--mira-sovereignty`，含 `2593`/`2594`/敏捷降低）三种子实测对照。
- **P3-2**：已顺手修正。交付单流萤伤池更正为实际值 `1.273`；变更记录草稿补写「宿傩伤池 1.3→1.2（诅咒之王 +30%→+20%）」。
- **P3-1 / P3-3**：遵嘱暂不动芙空／咩咩子防御口径；与 `luiluu/t645` 潜在冲突留总装按 `T644→T643→T645` 合并。

## 测试与核验

- 本机单跑（隔离 `HOME`，全部通过）：
  - `tests/xiyou_tianqi_t643.tscn`：13/13
  - `tests/xiyou_tianqi_main_sub.tscn`：51/51
  - `tests/xiyou_tianqi_t644.tscn`：44/44
  - `tests/xiyou_tianqi_fukong_k1.tscn`：63/63
  - `tests/xiyou_tianqi_t528.tscn`：19/19
  - `tests/xiyou_gojo.tscn`：96/96
  - `tests/xiyou_tianqi_phase4.tscn`：185/185
  - `tests/xiyou_tianqi_phase4_modules.tscn`：85/85
  - `tests/xiyou_tianqi_skills.tscn`：252/252
  - `tests/xiyou_tianqi_pool_text.tscn`：28/28
  - `tests/xiyou_tianqi_swap_view.tscn`：62/62
  - `tests/xiyou_tianqi_miemiezi_k4.tscn`：70/70
  - `tests/xiyou_mira_battle.tscn`：292/292
  - `tests/xiyou_garou_battle.tscn`：255/255
  - `tests/xiyou_sukuna_battle.tscn`：700/700
- 静态与工具检查（全部退出码 0）：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过
  - `python3 03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`：200/200 OK
  - `python3 03_再刷重制_Godot/03_转换工具/测试天启篇漏项扫描.py`：17/17 OK
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：97 个脚本，966 个函数都有
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1317 个 `.gd`，0 个问题
- 云端选测：
  - 首轮（`aebf98492`）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46778558095 （650/652 通过，定位出 `xiyou_tianqi_pool_text` 10223 断言与合入 `main` T650 咩咩子 `_logic` 强引用导致 `xiyou_tianqi_swap_view` 失败，已于 `a1da18a77` 全修）。
  - 复跑（`a1da18a77`）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46782312721 （**通过**，652/652 个场景、16 片全绿，最长一片 16.2 分钟）。
  - R1 增量选测（`0357c68cc`）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46790638020 （**通过**，111/111 个场景、4 片全绿，最长一片 12.0 分钟）。

## 本分支提交

- `2f86cce65` T643 前置修复：T642 核 P2-1/P2-2/P3 与 T647 核 P3⑤
- `2a1d6c34b` WIP: T643 tune.T643 两轮炼狱 80% 实测与宿傩/探针修 bug（量数两轮封顶待 Kyo 拍板）
- `580f31daf` T643 D305 13 人落表收口、xiyou_tianqi_t643 专项与受影响测试同步
- `aebf98492` 合并 main（31bce74d5）解 skill_rework.json single_hit_cap_pending 冲突
- `a1da18a77` T643 云端选测收尾：同步 pool_text 10223 分态＋修合入 main T650 咩咩子 _logic 弱引用防 swap_view 泄漏
- `d253fe1fc` T643 交付单定稿：补云端选测 46782312721（652/652 通过），状态可合并
- `0357c68cc` T643 R1 返修：P2-1 回退保留底表 pending、P2-2 三招压回档内、验收 11/12 收口
