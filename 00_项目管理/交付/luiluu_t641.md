# 交付：luiluu/t641

- 车道／工作者：T641 T628 K-A 单段上限解耦＋校验接新口径（小A，Gemini 4 Neon＋high，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【小A·T641·未经审查】天启篇单段上限与伤池解耦、超强者含档单段上限改拦与区间表入表（dev.待定）

- 依据：私密设计仓 `重制设定/天启篇_超强者系数口径_T628_v1.1.md`（`f2f03d12`）第六、七节 K-A 行；Kyo 12-01 事项 125「全按推荐」定第六节 9 件（含第 1 件含档、第 2 件单段 ≤11 含档＋解耦改拦）。只管天启篇，西游档零改动（`XTianqi.active` 守卫走 `XTianqiBase.on()` 与 `XTianqiSkills.cards_on()`）。本单不量数，量数留 K-C（T643）。
- **单段有效系数与伤池解耦**（`modes/xiyou/core/tianqi_skills.gd`）：`_formula` 计算 `eff` 时只乘技能行 `damage.conds` 与角色行里带 `skills` 过滤且点到本招的 `conds`（如米拉鳞甲护身、钟离岩者）；不带 `skills` 过滤的角色行 `conds` 为伤池（如渡鸦 ×1.56、流萤 ×1.505、三笠 ×1.43），只乘伤害 `v`、不乘 `eff`。新增回退开关 `XTianqiSkills.CAP_DECOUPLE_POOL := true`（设 `false` 回退旧耦合口径）。
- **超强者含档单段上限与过渡保护**（`modes/xiyou/core/tianqi_base.gd`、`modes/xiyou/tianqi_data/skill_rework.json`）：`rules.single_hit_cap` 保持全整数 `{弱者: 8, 强者: 11, 超强者: 11}`（附则 E），新增 `rules.single_hit_cap_incl_tier: ["超强者"]` 标明超强者 11 为含档口径；`XTianqiBase.single_hit_cap(a, sid := 0)` 对含档档位除以 `XTianqiBalance.tier_damage_mult(tier)`（`balance_table.tiers.超强者.damage_dealt + 1 = 2.5`）得游戏表上限 `4.4`，弱者 `8`／强者 `11` 不变；新增回退开关 `XTianqiBase.CAP_SUPER_INCL_TIER := true`（设 `false` 回退旧上限 `11`）。对仍在 `rules.single_hit_cap_pending`（现表待 K-C/K-E 拆段的 24 条超强者招）的技能，运行时传 `sid` 暂沿用拆段前上限 `11`，避免 K-C 落地前把五条悟 `10639 赫·最大出力` 等未拆招预截 37%（`pending` 清空后该分支自动失效）。
- **超强者含档区间表入表与校验改拦**（`modes/xiyou/tianqi_data/skill_rework.json`、`03_转换工具/天启篇数据校验.py`、`03_转换工具/测试天启篇数据校验.py`）：
  - `skill_rework.json` `rules` 新增全整数 `super_coef_bands`（输出型 常规 `8～11`／副 `≤6`／段 `≥1`、爆发 `16～20`／副 `≤10`／段 `≥2`、大招 `24～30`／副 `≤16`／段 `≥3`；辅助型按第 9 件 A 常规 `5～7`、爆发 `11～13`、大招 `16～20`；`single_hit_max: 11`；`prep_bonus_per_turn: {main: 11, sub: 5}`；`followup_max_per_turn: 3`），并把现表待 K-C/K-E 拆段的 24 条超强者技能登记进 `single_hit_cap_pending`。
  - `天启篇数据校验.py`：`single_hit_effective` 同口径解耦（跳过角色行无 `skills` 过滤的 `conds`）；`single_hit_cap_rules` 核 `single_hit_cap`、`single_hit_cap_incl_tier`、`super_coef_bands` 结构与全整数，对超强者覆盖后实表按含档 11（游戏表 `4.4`）**真拦**（未登 `pending` 或已不超上限仍留 `pending` 均报错退出码 1），弱者 8／强者 11 仍查原卡＋覆盖后全表；`super_coef_bands_report` 照 T628 第五节只打非阻塞报告不拦。`测试天启篇数据校验.py` 新增 `SingleHitCapT641Tests` 5 项单测（184/184 通过）。
- **量数探针同步口径**（`tests/virtual_player/k_calibrate.gd`、`tests/virtual_player/t445_book_probe.gd`）：`_coef_now` 与新增 `eff_full_capped`／`eff_full_skill` 同步伤池解耦与 `XTianqiBase.single_hit_cap(a, sid)`，为 K-C（T643）探针量数铺平。
- **回归测试**（`tests/xiyou_tianqi_phase4.gd`、`tests/xiyou_tianqi_skills.gd`）：新增 `xiyou.hit_cap_super` 与 `_hit_cap_t641`（6 项：超强者含档上限及回退、渡鸦／流萤／三笠单段不被伤池截断、米拉与钟离带 `skills` 过滤角色条件仍受 4.4 封顶、弱者／强者全部伤害招逐位精确 `==` 不变）。

## 交接板

- 下一步：合并后可继续 T642（K-B 全体招主副分算）、T643（K-C 14 人落表并清空 `single_hit_cap_pending`）与 K-E（辅助四人）。
- 用户试玩说明：底层数值口径接线与校验更新，不改变西游档，当前现表待拆 24 条超强者招保留过渡上限，玩家体验无破坏性变化。
- 需要用户决定：无（第六节 9 件已由 Kyo 12-01 事项 125 拍板「全按推荐」）。

## 进度账

- 天启篇数值口径重构（T628）：K-A 单段上限解耦＋校验接新口径完成，等待 K-B／K-C／K-D／K-E 续接。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiBase.single_hit_cap`（新增可选参数 `sid := 0` 与回退开关 `CAP_SUPER_INCL_TIER`） | 调用方 17 处（`git grep -nE '[^[:alnum:]_]single_hit_cap[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`，除定义行外 17 行调用） | 调用方 17 处逐处结论：① `modes/xiyou/core/tianqi_skills.gd:1110` 改为传 `_cur_skill`，非待拆超强者招按含档 4.4 封顶、待拆 24 招暂沿用 11、弱者 8／强者 11 不变；② `modes/xiyou/core/tianqi_general_books.gd:241` 通用书不在待拆表，超强者直接走含档 4.4、弱强不变；③ `tests/virtual_player/k_calibrate.gd:1036,1239,1474` 与 `tests/virtual_player/t445_book_probe.gd:363` 已同步改传 `sid` 及解耦伤池，探针口径与正式结算一致；④ `tests/xiyou_tianqi_phase4.gd:144,196,197,198,384,649,651,655,656,725`（10 处）覆盖开关关、弱强超三档、敌人、西游档、回退及待拆过渡，185/185 全过；⑤ `tests/xiyou_tianqi_skills.gd:1314`（2 次调用占 1 行）核无 sid 4.4 与待拆 10315 暂用 11，252/252 全过。 |
| `XTianqiSkills._formula`（新增回退开关 `CAP_DECOUPLE_POOL`） | 调用方 10 处（`git grep -nE '[^[:alnum:]_]_formula[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`，含同名局部函数共 10 处，本类真调用 2 处） | 调用方 10 处逐处结论：① 本类真调用 2 处（`modes/xiyou/core/tianqi_skills.gd:1059` `formula` 与 `1079` `attack1_formula`）：只对角色行无 `skills` 过滤的 `conds` 解耦 `eff`，`v` 乘法顺序与弱者／强者结果逐位不变，超强者渡鸦／流萤／三笠单段不再被伤池截断，带 `skills` 过滤条件仍计入 `eff`；西游档不进 `cards_on()` 零改动；② 其余 8 处为 `ui/liuying_help.gd:25,37` 及 `tests/xiyou_{battle_transition,cat,jingliu,liuying,magic_weapon_level,yunshang}.gd` 各自局部函数，与本函数无关。 |

## 验收逐条对照

| 条 | 验收项 | 结论 | 依据 |
|---:|---|---|---|
| 1 | `tianqi_skills.gd` 单段 `eff` 只乘技能条件与带 `skills` 过滤的角色条件，伤池只乘伤害 | ✓ | `modes/xiyou/core/tianqi_skills.gd:55,1120-1121`；`xiyou_tianqi_phase4.gd` `t641.raven_unclamped`／`liuying_unclamped`／`mikasa_unclamped`／`skills_filtered_still_capped` |
| 2 | `天启篇数据校验.py` `single_hit_effective` 同口径 | ✓ | `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py:2651-2664`；`测试天启篇数据校验.py` `test_decouple_pool_vs_skills_filter` |
| 3 | `single_hit_cap` 超强者改含档口径＋区间表，按 Kyo 定第 2 件改为拦 | ✓ | `skill_rework.json:7`（全整数 `single_hit_cap`、`single_hit_cap_incl_tier`、`super_coef_bands`、待拆 24 条 `single_hit_cap_pending`）；`tianqi_base.gd:328-346`；`天启篇数据校验.py:2671-2785` 改拦并通过 `test_super_cap_blocks_unregistered_and_stale_pending`／`test_super_coef_bands_validation` |
| 4 | 回归：渡鸦、流萤、三笠单段不再被截，弱者强者逐位不变 | ✓ | `xiyou_tianqi_phase4.gd` `t641.raven_unclamped`／`liuying_unclamped`／`mikasa_unclamped`／`weak_strong_bitwise_same`（全招精确 `==`）；`xiyou_gojo_trials` 163/163、`xiyou_tianqi_skills` 252/252 |
| 5 | 只管天启篇，西游档零改动 | ✓ | `XTianqiBase.on()` 与 `XTianqiSkills.cards_on()` 均守 `XTianqi.active`；`xiyou_tianqi_phase4.gd` `xiyou.hit_cap_super` 及西游档全套测试通过 |

## 验证

- 本机前台单跑（`--headless --audio-driver Dummy`，隔离 `HOME`）：
  - `tests/xiyou_tianqi_phase4.tscn`：185/185 通过（含 T641 新增 7 项回归）
  - `tests/xiyou_tianqi_skills.tscn`：252/252 通过
  - `tests/xiyou_gojo_trials.tscn`：163/163 通过
  - `tests/xiyou_gojo.tscn`：96/96 通过
  - `tests/xiyou_tianqi_general_books_b2.tscn`：46/46 通过
  - 关联回归复跑：`xiyou_tianqi_phase4_modules` 85/85、`xiyou_tianqi_attack1` 15/15、`xiyou_nanoha` 311/311、`xiyou_tusu` 327/327、`xiyou_tusu_battle` 4977/4977、`xiyou_tusu_ui` 28/28、`xiyou_xuan_tusu_art` 74/74、`xiyou_tianqi_smart_ai` 95/95、`xiyou_xufeng_rework` 65/65、`xiyou_liuying` 144/144、`xiyou_liuying2` 188/188、`xiyou_liuying3` 50/50、`xiyou_liuying_help` 44/44、`xiyou_raven_battle` 368/368、`xiyou_raven_reflect` 609/609、`xiyou_raven_artifact` 50/50、`xiyou_raven_soul` 97/97、`xiyou_raven_fx` 66/66、`xiyou_raven_visual` 55/55、`xiyou_mira_battle` 292/292、`xiyou_mira_raven_hit` 212/212、`xiyou_mira_abyss` 41/41、`xiyou_mira_fill` 50/50、`xiyou_mira_lift` 57/57、`xiyou_mira_art` 30/30、`xiyou_mira_dragon_art` 31/31、`xiyou_mira_dragon_idle` 42/42、`xiyou_sukuna_battle` 700/700、`xiyou_sukuna_fx` 24/24、`xiyou_sukuna_art` 24/24、`xiyou_tianqi_e2e` 60/60、`xiyou_tianqi_weak_b1` 31/31、`xiyou_tianqi_weak_b2` 60/60、`xiyou_tianqi_weak_b2b` 70/70、`xiyou_tianqi_skill_debt` 31/31、`xiyou_tianqi_fate_copy` 58/58、`xiyou_tianqi_twin_fox` 34/34、`xiyou_tianqi_t528` 19/19、`xiyou_tianqi_card_variance` 13/13、`xiyou_tianqi_followup_kill` 30/30、`xiyou_tianqi_numbers` 67/67、`xiyou_tianqi_growth_count` 66/66、`xiyou_tianqi_weak_clear` 46/46、`xiyou_tianqi_xufeng` 33/33、`xiyou_tianqi_brand` 248/248、`xiyou_tianqi_ledger` 83/83、`xiyou_tianqi_ledger_p3` 44/44、`xiyou_tianqi_elements` 60/60、`xiyou_tianqi_qiyin_effects` 71/71、`xiyou_tianqi_qiyin_dragon` 91/91、`xiyou_tianqi_save` 82/82、`xiyou_tianqi_opening` 70/70、`xiyou_tianqi_party` 33/33、`xiyou_tianqi_c_tier` 40/40、`xiyou_tianqi_brand_realm` 59/59、`xiyou_tianqi_no_diff_passive` 176/176、`xiyou_tianqi_no_x6` 39/39、`xiyou_tianqi_abs_skill` 43/43、`xiyou_tianqi_affix_battle` 89/89、`xiyou_tianqi_again_use` 14/14、`xiyou_tianqi_t524_leaks` 22/22、`xiyou_tianqi_zhengdao_party` 94/94、`xiyou_tianqi_xinmo_align` 54/54、`xiyou_tianqi_secrets` 102/102、`xiyou_tianqi_qiyin_seq_kill` 71/71、`xiyou_tianqi_random` 75/75、`xiyou_tianqi_seed_fix` 77/77、`tianqi_jinran` 51/51、`tianqi_jinran_bind` 63/63、`xiyou_t523_lindong_qishang` 54/54、`xiyou_t530_ledger_core` 59/59、`xiyou_t533_main_stat_pass` 19/19、`xiyou_t549_gear_skills` 1978/1978、`xiyou_tianqi_t566` 20/20、`xiyou_tianqi_t568` 19/19、`xiyou_tianqi_t570` 39/39、`xiyou_battle` 9/9、`xiyou_battle_events` 108/108、`xiyou_battle_common_events` 95/95、`xiyou_battle_common_event_child` 13/13、`xiyou_battle_drop` 19/19、`xiyou_battle_end_ce` 46/46、`xiyou_battle_bgm` 7/7、`xiyou_battle_enter_exit_lag` 30/30、`xiyou_battle_forced_fast` 16/16、`xiyou_battle_actor_size` 160/160、`xiyou_skill_help_fix` 43/43、`xiyou_skill_page` 39/39、`xiyou_alien_hide` 77/77、`xiyou_warehouse` 32/32、`xiyou_virtual_player` 16/16（全部通过）；`tests/virtual_player/k_calibrate.tscn --actors=167 --hits=1 --single` 冒烟通过（不量数，仅验脚本运行零报错）
- 静态与工具检查：
  - `语法检查.py`：1302 个 `.gd`，0 个问题
  - `随机守卫.py`：95 个天启篇脚本没有未注明的全局随机
  - `天启篇数据校验.py`：全部通过（退出码 0；T628 区间报告：超强者主动伤害招 82 条，单段含档 >11 共 24 条、待拆登记 24 条）
  - `测试天启篇数据校验.py`：184/184 通过（含新增 `SingleHitCapT641Tests` 5 项）
  - `天启篇存档登记.py`：全部已登记；`测试天启篇存档登记.py`：10/10 通过
  - `发行空壳.py check`：退出码 0（92 个脚本，906 个函数都有）
  - `工具回归.py`：24/24 全部通过
- 云端选测：
  - 首轮 **46674981002**（提交 `3e4ead7b0`，869 场景 16 片）：15 片全过、仅片 1 `xiyou_gojo_trials.tscn` 162/163 失败（`xinsu_smart_wins_0`，因未到 K-C 拆段的 `10639 赫·最大出力` 被预截 37%）；补提交 `b19755157` 解决。
  - 二轮 **46680812455**（提交 `b197551573`，分支 `ci/luiluu/t641`，https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46680812455 ）：**通过**（整轮 869/869 场景、16/16 片、最长一片 18.5 分钟、0 失败；偶发并行失败、单跑通过：`xiyou_tianqi_brand.tscn`，本机单跑亦 248/248 通过）。

## 没做／偏离

- **待拆 24 条过渡保护**：现表尚有 24 条超强者技能待 K-C（T643）／K-E 拆段，已登记进 `rules.single_hit_cap_pending` 使校验真拦（任何未登记超 4.4 立即报错退出码 1）；同时运行时 `XTianqiBase.single_hit_cap(a, sid)` 对仍在 `pending` 内的技能暂沿用 11，避免 K-C 落地前预截五条悟 `10639` 导致 `xiyou_gojo_trials` 失败。待 K-C／K-E 拆段并清空 `pending` 后自动失效，无需再改代码。
- **同步改探针**：超出原卡点名文件范围，同步改了 `tests/virtual_player/k_calibrate.gd` 与 `tests/virtual_player/t445_book_probe.gd`，使 K-C（T643）实测探针与正式结算的伤池解耦、单段上限口径一致（不影响游戏运行时）。
- 不涉及玩家可见文字（仅改数据表规则注释与校验提示）。

## 优化登记草稿

无

## 本分支提交

- `3e4ead7b0` T641（T628 K-A）：单段上限与伤池解耦、超强者含档单段上限改拦与区间表入表
- `b19755157` T641：修云端选测 46674981002 唯一失败（xiyou_gojo_trials 赫·最大出力待拆被预截）
