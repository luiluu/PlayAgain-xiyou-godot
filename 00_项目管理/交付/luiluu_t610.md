# 交付：luiluu/t610

- 车道／工作者：T610 敌人统一线 E4 首领机制改写（启封，影子模式）（小A，Gemini 4 Neon High，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-16 【ag·T610·未经审查】敌人统一线 E4 首领机制改写（启封，影子模式，含 R1 返修＋D436～D439 拍板落盘＋R2 P2-5 修正）：逐只清单、覆盖表实扣对齐与待定收口（177→55）、成长分项记账与超预算名单（dev.待定）

- 依据：设计稿 `luiluu/enemy-line` `天启篇_敌人数值统一线_v0.2.2.md` §2.6.5、§2.8、§4.4、§4.5、§4.6、§8 E4；拍板 D297、D298、D299、D337、**D436～D439**；换家复核报告 `T610_复核.md`（R1 `6033d124`、R2 `cd71c710`）。全走影子模式，默认开关关，西游档零改动；按 D337 不估强度，只使用 4.4／3.2 已写定上限，其余留待定（R2 修正后 `6101`/`771`/`2353`/`2654` 保持 `major 250` 并标 `待复量定`）。已合入最新 `main`（`9c6654762`）。
- 逐只机制清单：新增 `03_再刷重制_Godot/00_设计/启封首领机制清单.md` 与机读索引 `启封首领机制清单.json`，覆盖全启封 **510** 只首领级敌人（原 506 只＋R1 补录 `E263 【守层者】驯龙猎手`、`E896 狗逍遥·心魔`、`E927 心魔`、`E2027 【DOTABOSS】ROSHAN`）及 9 战天外首领，共 **2,377** 条机制记录；为全部 `mechanic_hp` 与读自身/玩家公式行补齐「启封现行实扣（真实楼层 `output_scale` 实测）」列。
- 覆盖表改写（`modes/xiyou/tianqi_data/skill_overrides.json`）：全表待判由初版 177 → R0 141 → **R1 收口至 74 条**：
  - **P2-2 现行实扣对齐**：`857`/`4013` 净化之雷（14F 实测直扣 3000 致死/51.9%~100%）→ 30% 当前血不致死确为封顶；`5557` 地狱黑洞（24F 实测扣 13.0%~19.5%，lv60 13.0%~24.3%）→ 由 50% **降为 15%** 对齐现行；`8202`（31F 实扣 0.2%~2.1%）、`8203`（HP≈0，60% 即死）、`8208`（HP≈0，100% 即死＋开场三段提示）→ **撤回 `pending(target_hp_formula)`**，不虚抬；`10527` 圣别（31F lv60 实扣 2.1%~2.3%）→ **撤出 10% 生命% 改直伤**反解 `x`；`10542`/`10543`/`10550`（28/29F 现行 100% 必杀）→ 40%/30% 不致死确为降压；`10503`/`10504`/`8206`/`8207`（现行实扣 0→直伤）显式标 `design_change: true` 与 `live_tianqi_ref`。
  - **P3 待定收口（定掉 67 条）**：敌人恒假条件序列 15 招（含 `default.372` 5 段、`454` 1 段、`903` 1 段等）＋`2430` 破血狂攻定为 `direct`；纯 `actors` 全体常规招 23 招（含 `2662` 归墟 1 段、`771` 爷拳 5 段、`2654` 恶魔之眼 5 段等，保留轮回绝境与守层者集火序列待判）定为 `direct` 全体；33 条 `healing` 清零（29 招敌方回复改 `kind: "mechanic_heal"`，`basis=caster_max_hp, pct=null, tier_cap_ref="3.2"`；`6054`/`10479` 归 `keep(growth_account)`；马老师给我方回血 `4439`/`4440` 归 `scripted_battle`）。
  - **D299 吸血**：全部 93 招（114 行）统一 `basis=caster_max_hp, window=turn, pct=null`（按 D337 不估强度，留待复量）。
- 影子引擎与数据表（`modes/xiyou/tianqi_data/enemy_line.json`、`modes/xiyou/core/tianqi_enemy_line.gd`）：
  - **P2-1 成长招分项记账**：`mechanics.growth_skills` 新增 `affects` 字段——`6104` 仅含 `["mhp"]`（不乘出伤，最大生命层数与回血并进耐久账）；`6106`/`6056` 含 `mhp` 与六项能力（攻魔进出伤倍率，最大生命层数与回血并进耐久账）。（注：上游设计稿 `luiluu/enemy-line` §2.6.7 例 4 `mult` 源头同错，需同步修正。）
  - **D437 撤回 `8111/1460` `cast_target` 提案并透出待复量定提示**：按 D437 完全撤回 `cast_target` 新机制（`enemy_line.json` 与 `tianqi_enemy_line.gd` 恢复按每命中一段触发附伤原样，校验器反例禁写回）；`build_traj` 与 `shadow_mech_compare` 识别覆盖行 `tuning_status`（`待复量定`），在 `flags`/`pending` 与 `mech_compare` 中显式输出待复量提示及 E5 限制说明（单降倍率压不住按段附伤，E5 须连段数或攻击强度一起看；若动段数须先问 Kyo）。
  - 接入 `mechanic_heal`（`pct=null` 输出待定＋3.2 档位回血上限参考）与 `design_change` 提示标注。
- 超预算名单：重写私密仓 `/Users/kyo/Documents/xiyou-design-docs/重制设定/启封_首领机制超预算名单.md`（修正第 2、3、5、10 条事实，第 5 条保留 31 层超级首领特色与开场提示，文末仅留复核合并后的 4 个人话问题）。
- 玩家可见：无（开关 `XTianqiEnemyLine.ENABLED` 默认关，表与模块不进发行包）。

## R1 返修记录（对照 `T610_复核.md` `6033d124` 逐条闭环）

| 复核项 | 改动内容 | 验收依据 |
| --- | --- | --- |
| **P2-1** 6104 只加最大生命＋三招最大生命层进耐久账 | `enemy_line.json` `growth_skills` 增 `affects` 字段（`6104=["mhp"]`，`6106`/`6056` 含 `mhp`+六项）；`tianqi_enemy_line.gd` 仅将含 `atk`/`mat` 的成长招乘进 `growth_mult`，三招含 `mhp` 的最大生命层数（封顶 3 层×12%）与回血一并进 `lin.pool_add`；校验器锁死 `6104.affects == ["mhp"]`；注明上游设计稿 `luiluu/enemy-line` §2.6.7 例 4 `mult` 需同步改。 | `p21.6104_does_not_multiply_offense`、`p21.6056_multiplies_offense_and_adds_mhp_dur`、`f29.p21_dur_842off_with_6104_mhp_and_heal_222`、`f22.p21_853on_dur_with_6104_mhp_382`、`test_enemy_line_mechanics_bad_cases_blocked` |
| **P2-2** `mechanic_hp` 与读自身/玩家公式对照启封现行实扣 | 在真实楼层 `map_id` 单 Godot 实测 18 招启封现行实扣；`5557` 由 50% 降为 15%（现行实扣 13%~19.5%）；`8202`(0.2%~2.1%)、`8203`(HP≈0)、`8208`(HP≈0) 撤回 `pending(target_hp_formula)`；`10527`(lv60 2.1%~2.3%) 改直伤反解 `x`；`10503`/`10504`/`8206`/`8207`(现行实扣 0→直伤) 显式标 `design_change: true`＋`live_tianqi_ref`；清单补「启封现行实扣」列。 | `ovr.mech_hp_*`、`ovr.direct_*`、`mech_hp.p22_troop847_5557_capped_15pct`、`mech_hp.p22_troop830_8202_8203_pending`、`mech_hp.p22_troop831_8208_pending_no_buff`、`mech_hp.p22_troop2022_10503_10504_design_change` |
| **P2-3** 给 Kyo 的超预算名单修正第 2/3/5/10 条并只留四问 | 第 2 条标清越线来自统一线影子参考队且属新机制提案；第 3 条换真实回满例子（24F 鲜血汲取 2653/4070、22F 吞噬灵魂 4229，纠正守层者实测仅 0.14%~2.5%）；第 5 条补齐 31F 缩放现状、怨之脑终视开场三段削蓝提示与金之陨第 20 回合充能定位，改为推荐保留超级首领特色；第 10 条更正地狱黑洞实扣 13%~19.5%（改 15%）及清心咒 14%~17%/净化 2%/妖精公主治愈之歌 75%；文末只留复核给定的 4 个人话问题。 | 私密仓 `重制设定/启封_首领机制超预算名单.md` |
| **P2-4** 8111 `cast_target` 标为「待 Kyo 拍板」新机制提案 | `enemy_line.json` `addon_states.1460` 增 `"status": "待Kyo拍板"`；`tianqi_enemy_line.gd` 在 `flags` 与 `mech_compare` 输出「待Kyo拍板（新机制提案）」；校验器拦 `per="cast_target"` 缺待拍板标记；清单、名单、交付单全部同步撤掉「已改」措辞。 | `f29.p24_cast_target_marked_pending_kyo`、`f29.p24_mech_compare_8111_pending_kyo`、`test_enemy_line_mechanics_bad_cases_blocked` |
| **P3** 误打己方名单、待定收口、10556 待核与补录 4 只首领 | 误打己方名单替换为实测的 **2428、2429、2432（22F 贪婪宫殿）、3967（7F 如来分身）、4332（28F 恶·如来）**（注 10505 打己方 0 伤），**删掉 6142**；全表 `pending` 从 141 收口到 74（15 招敌人恒假条件序列＋2430＋23 招纯 `actors` 全体＋29 招 `mechanic_heal`＋2 招成长 `keep`＋2 招 `scripted_battle`）；撤回 10556 不可达定论改「待核」（附道具 377 路径，同步标 E928/E947 待核与 E2010 M234 去除理由）；清单补录 **ROSHAN(E2027)、心魔试炼(E896/E927)、驯龙猎手(E263)**。 | `p3.default_*`、`p3.troop28_135_mechanic_heal_in_shadow`、`天启篇数据校验.py`、`测试天启篇数据校验.py` 232/232 |

## D436～D439 拍板落盘记录（Kyo 12-16 事项 73）

| 拍板 | 结论与落盘 | 验收依据 |
| --- | --- | --- |
| **D436** 到点秒人留着＋前一回合警告；秃头男当彩蛋不改 | `skill_overrides.json` 将 `983 魔星降世`、`8203 神·金之陨`、`8208 魇眼之魔眼的终视`、`1692 攻击(秃头男)` 均改 `keep(decision_ref="D436")`；`enemy_line.json` 新增 `mechanics.easter_egg_excluded.303`（秃头男排除统一线）与 `mechanics.enrage_warnings`（`983` 第 9 回合警告＋`repeat_every: 10`，`8203` 第 19 回合警告＋`repeat_every: 20`，`8208` 照原版开场提示）；`tianqi_enemy_line.gd` 输出影子排除与警告配置。**战斗界面醒目警告弹窗另记待办**。 | `d436.983_keep_warn_turn9`、`d436.1692_keep_easter_egg`、`d436.8203_keep_warn_turn19`、`d436.8208_keep_opening_hint`、`d436.troop270_bald_easter_egg_excluded`、`d436.troop831_8208_keep_original_hint` |
| **D437** 轮回困难附伤不改，多段招方向已定、数待复量（R2 P2-5 修正） | 撤掉 `8111/1460` 的 `cast_target` 新机制提案，`enemy_line.json` 与 `tianqi_enemy_line.gd` 均恢复按每命中一段触发原样（校验器反例禁止写回 `cast_target`）；`skill_overrides.json` `by_battle_grade.guardian` 下 `6101`(3段)、`771`(5段)、`2353`(3段)、`2654`(5段) **改回 `major 250%`** 并标 `tuning_status: "待复量定"`（依据 D437，具体数等 T687 复量和定 K 后量出来，不自行估数）；7 段集火 `3798` 本次仅挂 D437 标签＋`tuning_status: "待复量定"`，倍率未动（影子仍解 `m=1` 标超额）。**给 E5 限制：只降倍率压不住按段附伤，E5 须连段数或攻击强度一起看；若动段数属设计改动须先问 Kyo**。 | `f29.d437_cast_target_removed`、`f29.d437_no_pending_kyo_proposal`、`f29.d437_restored_segment_addon_on_7hit`、`f29.d437_shadow_reports_pending_recount`、`d437.guardian_*_250_pending_recount` |
| **D438** 轮回绝境照旧打全队，按全体大招调数值 | `skill_overrides.json` 将全系 5 招轮回绝境（`default.3801`/`4082`/`4100`/`4118`/`4357`）与守层者 4 条专属行（`by_enemy.{530,532,535,929}.3801`）撤出 D248 单体集火待判，统一改为全体大招 4 段（`direct/major 250%/scope=2/4段/decision_ref="D438"`）；升级 `天启篇数据校验.py` 与 `SkillOverridesPhase2GuardT646Tests` 的 `by_enemy.929.3801` 守卫。 | `d438.default_*_aoe_major_4seg`、`d438.guardian_E*_3801_aoe_major_4seg`、`d438.troop462_3801_resolved_no_focus_pending`、`test_f31_d438_aoe_major_and_segments_guarded` |
| **D439** 灵狼祭祀等 6 招和净化之雷改扣最大蓝（TP）的 20% | 6 招纯抽蓝（`500`/`550`/`853`/`977`/`4012`/`4152`）改为 `kind: "mechanic_resource"`（扣目标最大 MP 20%，`resource_formula` 队列清零）；`857`/`4013` 净化之雷 `side_effects` 改为 `resource_drain: {mp_max_pct: 20, tp_max_pct: 20, decision_ref: "D439"}`（伤害维持 30% 当前生命不致死）。 | `d439.mp_drain_*_max20pct`、`d439.purify_*_mp_tp_max20pct`、`d439.troop69_500_mp_drain_20pct`、`mech_hp.troop157_857_d439_in_mech` |

## 验收与验证

1. **开关关零变化与西游档零改动（R2 P2-5 修正＋合入 `main` `9c6654762` 后全量重跑，单 Godot 经 `占槽.py` 串行）**：
   - `xiyou_t610_boss_mechanics.tscn`：**113/113**（覆盖 R2 P2-5/D436～D439 全部落盘＋P2-1/P2-2/P3＋8 场启封关开逐只相等＋4 场西游档零改动）。
   - `xiyou_t607_enemy_line.tscn`：**115/115**（E1 五手算例＋R1/R2 全部既有断言零回归）。
   - `xiyou_determinism.tscn`：**372/372**（退出 0）。
2. **数据校验、语法与工具回归（R2 修正后重跑）**：
   - `天启篇数据校验.py`：全部通过（含 `tuning_status`、`repeat_every`、`6101/771/2353/2654` 守卫 `major 250 + D437 + 待复量定`、`mechanic_resource`、`resource_drain`、`enrage_warnings`、`easter_egg_excluded`、`D437` 禁 `cast_target`、`D438` 929/3801 全体 4 段守卫）。
   - `测试天启篇数据校验.py`：**232/232**（含 `SkillOverridesPhase2GuardT646Tests` 与 `BossMechanicsT610Tests`）。
   - `语法检查.py`：**1482 个 .gd，0 个问题**。
   - `发行空壳.py check`：**117 个脚本，1285 个函数都有**。
3. **云端选测（`--affected`，11 场景）**：
   - R2（提交 `7e33c23f9`，已合入 `main` `9c6654762`）全绿通过（completed success）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49790703230
   - R1（提交 `d22b13fe2`）全绿通过（completed success）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49755937177
   - R0（提交 `4cb771baa`）全绿通过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49746301626

## 22／29 层影子对照（基准线为 §2.6.7 示意值，不是实量；新值不当通过）

- **22 层三眼娃（T458）**：P2-1 修正后 `6104` 不乘出伤，仅最大生命层数（+6.0%）与回血（+5.0%）并进耐久账：
  - `853=0`：耐久修正由 200 → **222.0**；
  - `853=1`（含血线回满 +80%）：耐久修正 **382.0**（mhp=**2094**）；机制额度 ΣM 仍超 80%（D257/D298 待测）。
- **29 层太白金星（T465）**：`6104` 不乘出伤，耐久修正 `842=0` 为 **222.0**、`842=1` 为 **177.6**；按 D437 恢复 `8111/1460` 每段附伤原样后，7 段集火 `3798` 仍解 `m=1` 标超额，`6101` 保持 `major 250`，两者在影子输出中均显式标 `待复量定(D437)`（具体数等 T687 复量和定 K 后量出来，E5 须连段数或 `x` 一并评估）。

## 交接板

- 下一步：待圣诞补丁推出后再安排合并；**另记界面待办：D436 恶魔城主 983（第 9 回合）与神·金之巨人 8203（第 19 回合）战斗内醒目警告界面提示**；同步上游设计稿 `luiluu/enemy-line` §2.6.7 例 4（`6104` 只加 `mhp` 不乘 `mult`）；E2 填实量基准后，E5 试点 22/29 层复验。
- 用户试玩说明：无（影子模式默认关，圣诞补丁推出前不合并）。
- 需要用户决定：无（私密仓 `重制设定/启封_首领机制超预算名单.md` 文末 4 问已全部拍板定案：D436～D439）。

## 进度账

- 天启篇敌人统一线：E4 首领机制改写（影子模式）R2 复验返修完成、已合入最新 `main`（`9c6654762`）并通过本机三核心场景与云端 `--affected` 选测，待安排合并。

## 可优化（流程／工具／效率）

- 建议交首领修缮车道：原版既有「误打敌方自身」5 招——`2428 快剑斩`、`2429 慢剑斩`、`2432 凛冬剑斩`（22F 贪婪宫殿 高德士/艾德/亚特/留斯）、`3967 无量梵音`（7F 如来分身，打自己 25% 血）、`4332 无量梵音·恶`（28F 恶·如来）；另 `10505 红尘一步·回旋天地` 打己方但伤害为 0（已从本清单删去实测仅打我方的 `6142`）。
- 建议同步上游设计稿 `luiluu/enemy-line` §2.6.7 例 4：`6104` 只加 `mhp` 不加攻魔，例 4 的 `mult` 应改全 100 并将 `mhp` 层数计入耐久。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiEnemyLine.hit_damage` | 11 处（含定义 1 处，`git grep -nE '[^[:alnum:]_]hit_damage[[:space:]]*\(' -- '*.gd'`） | 调用方 10 处（本模块内 8 处＋`xiyou_t607_enemy_line.gd` 2 处）逐处结论：D437 已撤回 `cast_target` 分支、恢复按每段计附伤；新增 `stat == "atk_mat"` 双攻拆分，不改函数签名，T607 115/115 全过。 |
| `XTianqiEnemyLine.build_traj` | 8 处（含定义 1 处，`git grep -nE '[^[:alnum:]_]build_traj[[:space:]]*\(' -- '*.gd'`） | 调用方 7 处（本模块内 1 处＋`xiyou_t607_enemy_line.gd` 4 处＋`xiyou_t610_boss_mechanics.gd` 2 处）逐处结论：签名不变，返回值仅增 `mech_compare` 键；按 `affects` 拆分成长招出伤与耐久、接入 `mechanic_heal`/`mechanic_resource`/`enrage_warnings`/`design_change` 与 `tuning_status`（待复量定）标记，T607 115/115 与 T610 113/113 全过。 |
| `XTianqiEnemyLine.report_markdown` | 4 处（含定义 1 处，`git grep -nE '[^[:alnum:]_]report_markdown[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处（`xiyou_t607_enemy_line.gd` 2 处＋`xiyou_t610_boss_mechanics.gd` 1 处）逐处结论：签名与原表头不变，仅在有 `mech_compare` 时追加机制覆写新旧对照小节，原 `r1.p31.columns` 断言通过。 |

## 本分支提交

- `4cb771baa` T610（E4）首领机制改写（启封，影子模式）：逐只清单、4.4 覆盖表改写 36 招、8111 每招单目标附伤与 D299 吸血口径
- `d848cd617` T610（E4）交付单
- `d22b13fe2` T610（E4）R1 复核返修：6104 成长分项记账、mechanic_hp 启封现行实扣对齐、8111 标待 Kyo 拍板、待定项收口与清单名单修订
- `cce4162e5` T610（E4）R1 交付单补齐云端运行页链接与可合并标记
- `8dd279d23` T610（E4）落实 Kyo 拍板 D436～D439（影子模式）
- `d4d6de8fc` 合入最新 `main`（`9c6654762`）以对齐基线
- `7e33c23f9` T610（E4）R2 复验 P2-5 修正：6101/771/2353/2654 改回 250 标「待复量定」（D437），983/8203 补 `repeat_every`
- （本提交）T610（E4）R2 交付单回填本机三核心场景与云端 `--affected` 运行页链接
