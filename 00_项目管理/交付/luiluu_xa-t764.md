# 交付：luiluu/xa-t764

- 车道／工作者：C 规则·机制／小A（Neon＋high，职级 P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·T764·未经审查】宝珠十套共鸣小功能实装（v0.3）、UI 显示与 D271 五档三种子实测（dev.待定）

- 玩家可见：启封模式宝珠坊「套装图谱」展示十套共鸣（焚雷、秘锋、寒渊、坤岳、春生、剑魄、影猎、雷鸣、曜岳、夜行）2/3 件与一至五阶效果；说明卡与装备页显示当前生效的共鸣套装及效果（西游档不变）。
- 依据：D336（Kyo 12-09 拍板照《宝珠十套共鸣_v0.3.md》实装）、D335（每人同时最多生效 1 套，水风不入套）、D334（宝珠线按 +50% 记账、鹰眼保留 15%）、协调员 12-09 `ask` 拍板（多套优先级：件数多 > 阶位高 > 图谱顺序；焚雷／影猎独立结算扣血并登记进 `damage_ledger.json` 的 `derived` 附伤清单，不新开主伤害乘区）。
- 核心机制与战斗钩子（只改启封 `XTianqi.active`，西游档零改动；独立回退开关 `XTianqiOrbSets.ENABLED := true`）：
  - 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_orb_sets.gd`（`XTianqiOrbSets`）：实装 v0.3 全整数 2/3 件 × 1～5 阶十套数值与防嵌套细则：
    - 焚雷（火/雷附另一系伤害 3～15%）、影猎（打本回合未出手敌附暗伤 3～15%）：按目标对附带元素的承伤率单独结算扣血，计入战斗伤害统计 `r.record_hp`，不暴击、不触发元素效果、不二次附伤；且 `XTianqiOrbSets.after_apply` 先于天启篇击杀类钩子结算，附伤打死目标时同一次 `apply` 内的击杀类钩子（七印、词条、#24 饮魔、技能、2O 入殓师等）均可见；
    - 秘锋（物理/奥术无视物防和魔防 3～15%）：接入 `XTianqiLedger.def_ignore_summary`，计入 40%（杰作无我 45%）无视防御总上限，`orb_capped` 按本次攻击那一侧的防御（物防/魔防/混合权重侧）单独判定；
    - 剑魄（受敌攻击后下次物理攻击暴击率与暴击伤害各 +3～15%）：按元素口径判定「物理攻击」（物理元素或 `deck_physical`，与曜岳、秘锋一致；含必中 `hitType=0` 物理元素招，排除火元素 `hitType=1`），暴击率接入 `XBattleLogic.item_cri_raw`，暴击伤害进④池 `frame.criticalAdd`；按行动者独立出手帧 `begin_exec`/`end_exec` 管消耗（覆盖主行动 `execute`、追加释放 `XTianqiSkills._cast`、反击 `_counter_attack`、嵌套 `execute` 及裸 `apply` 兜底），preview 不消耗，实际用到即消耗不白吃；
    - 寒渊（寒冰伤害或受击降目标物攻/魔攻/敏捷 2～12%，2 回合刷新不叠，首领减半，持续伤害不触发受击）、坤岳（第 1、3、5…回合开始获最大生命 3～12% 护盾，已有护盾不累加取较高值）、春生（使用自然或治疗技能为生命比例最低队友回已损生命 2～10%，每回合限 1 次，满血不溢出）、雷鸣（雷电伤害或暴击震慑敌方全体降命中 2～12%，2 回合刷新不叠，首领减半）、曜岳（物理/大地/神圣伤害提自身物防/魔防/异常抗性 3～15%，2 回合刷新不叠）、夜行（行动后双闪 +2～12% 至下次行动前，被控跳过不刷新）。
  - 接线文件：`tianqi_ledger.gd`、`damage.gd`、`battler.gd`、`actor.gd`、`tianqi_element_effects.gd`、`tianqi_skills.gd`、`battle_logic.gd`；并在 `tianqi_data/damage_ledger.json` 的 `derived` 中登记 `orb.fenlei_extra` 与 `orb.yinglie_extra`（`orb_resonance` 行同步补注）。
- UI 显示（仅启封且开关开启时生效，西游档与回退态零改动）：
  - `modes/xiyou/ui/orb_shop.gd`：宝珠坊套装图谱（列表、十套详情、当前队伍配装）展示十套 v0.3 效果与多套顶替提示；
  - `modes/xiyou/ui/help_card.gd`、`gear_detail.gd`、`skin/skin_equip_page.gd`、`skin/skin_gear_detail.gd`：说明卡、插槽页、装备页右侧卡片及换装预览显示当前生效宝珠共鸣套名与效果。
- 测试与量数：
  - 新增单测 `tests/xiyou_tianqi_t764_orb_sets.{gd,tscn}`（R1 扩至 29/29 全过，含 P2 必中物理元素技吃剑魄与火元素 `hitType=1` 排除、P3-1 追加释放／反击／跨与同行动者嵌套 `execute`／裸 `apply` 消耗与 `preview` 不消耗、P3-2 附伤计入 `record_hp` 且击杀钩子可见、P3-3 `orb_capped` 按本次攻击侧防算），同步 `tests/xiyou_tianqi_t674_orb_sets.gd`（24/24 全过）；
  - 本机专项与静态检查全过：`xiyou_tianqi_t764_orb_sets` 29/29、`xiyou_tianqi_t674_orb_sets` 24/24、`xiyou_tianqi_ledger` 85/85、`xiyou_tianqi_ledger_p3` 44/44、`xiyou_orbs` 63/63、`xiyou_determinism` 310/310（首轮 UI 专项 `xiyou_orb_shop_ui` 27/27、`xiyou_tianqi_orbs` 60/60、`xiyou_help_card` 1075/1075、`xiyou_gear_detail` 56/56）；`语法检查.py`（1387 个 `.gd` 0 问题）、`天启篇数据校验.py` 全部通过、`发行空壳.py check` 0（103 脚本 1111 函数）、`工具回归.py` 25/25 通过；
  - 云端选测：首轮 `--mode full`（917 场景、16 片，提交 `87b5f9b5cd`）全绿 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48247720865 ；R1 按 12-09 新规矩跑云端 `--affected`（473 场景、16 片，基准 `87b5f9b5cd`，提交 `e0b12a1e78`）全绿通过 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48267639339 （最长一片 17.6 分钟）；
  - 新增 D271 五档×3 种子实测脚本 `tests/virtual_player/t764_orb_sets_bench.{gd,tscn}`，首轮跑完 5 组 150 场，R1 返修后重跑剑魄组 30 场（`jianpo_off`/`jianpo_on`，0 中止），原始 JSON 与对比报告入仓 `00_项目管理/归档/交付截图/xa_t764/`。

## 交接板

- 下一步：T764 返修 R1 已全部完成（P2 剑魄物理元素统一口径并重测、P3-1 剑魄各路径消耗与反例、P3-2 附伤计入 `record_hp` 与击杀钩子顺序、P3-3 `orb_capped` 单侧判定、P3-4 交付单补注），交 cc 复核后合并前再跑云端全量。
- 用户试玩说明：启封模式宝珠坊套装图谱已上线十套共鸣说明与队伍当前配装状态，装备页与说明卡同步显示当前生效的宝珠共鸣；西游档无变化。
- 需要用户决定：无（按 D336 与协调 R1 拍板口径实装并只报数不调数）。

## 进度账

- 天启篇宝珠系统（十套共鸣小功能）：T674 停用旧终伤 → T764 十套 v0.3 实装、UI 显示、五档三种子实测与 cc 核查 R1 返修完成。

## 可优化（流程／工具／效率）

- 无新增（首轮关于剑魄 `hitType==0` 物理元素招口径的观察项已在 R1 按协调拍板与曜岳／秘锋统一为按物理元素判定并完成重测）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiLedger.def_ignore_summary` | 4 处（`git grep -nE '[^[:alnum:]_]def_ignore_summary[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 4 处调用方均为 `damage.gd` 及单测；新增末尾可选参数 `item := {}`、`options := {}` 完全向后兼容，仅天启篇且 `XTianqiOrbSets.on()` 为真且穿秘锋时把 `orb_p/orb_m` 并入 40%/45% 总上限，西游档与关开关零变化。 |
| `XBattler.param_rate` / `XActor.param_rate` | 89 处（`git grep -nE '[^[:alnum:]_]param_rate[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 89 处读能力值均沿用 `param_rate(i)` 签名不变；敌人侧在 `battler.gd`、角色侧在 `actor.gd` 各乘一次 `XTianqiOrbSets.param_rate(self, i)`（防 `super` 双乘），非天启篇或未中寒渊/曜岳恒返回 `1.0`。 |
| `XActor.xparam`（`_xparam_now`） | 130 处（`git grep -nE '[^[:alnum:]_]xparam[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 130 处读取不改签名；仅对 `i in [1, 4]`（物闪/魔闪）加上 `XTianqiOrbSets.xparam_add(self, i)`，非天启篇或未开夜行恒加 `0.0`，每次开关夜行已调 `param_mark_dirty()` 刷新只读窗口缓存。 |
| `XBattleLogic.state_rate` | 38 处（`git grep -nE '[^[:alnum:]_]state_rate[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 38 处调用不改签名；末尾乘 `XTianqiOrbSets.state_rate(b, id)`（仅有害状态且非死亡 1），并同步接入 `add_debuff_effect` 与 `XTianqiElementEffects._actor_state_rate`，西游档与无曜岳恒返回 `1.0`。 |
| `XBattleLogic.item_hit` | 33 处（`git grep -nE '[^[:alnum:]_]item_hit[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 33 处调用不改签名；在 `XTianqiRunewordSigs.item_hit` 后串接 `XTianqiOrbSets.item_hit`（仅敌方非必中招中雷鸣时减命中、首领减半），其余恒原值。 |
| `XBattleLogic.item_cri_raw` | 9 处（`git grep -nE '[^[:alnum:]_]item_cri_raw[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 9 处调用不改签名；仅对剑魄蓄势态的物理攻击叠加 `XTianqiOrbSets.cri_bonus`，其余恒加 `0.0`。 |
| `XGearDetail.socket_rows` | 10 处（`git grep -nE '[^[:alnum:]_]socket_rows[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 10 处调用方末尾新增可选参数 `actor = null` 向后兼容；仅天启篇且 `XTianqiOrbSets.on()` 为真且所属角色有生效共鸣时追加 2 行，西游档（`xiyou_gear_detail` 56/56）零变化。 |
| `XOrbShop.set_guide` | 4 处（`git grep -nE '[^[:alnum:]_]set_guide[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 4 处逐处结论：均为内部菜单跳转，不改签名；天启篇且 `ENABLED=true` 显示十套新文案，`ENABLED=false` 回 T674 占位文案，西游档（`xiyou_orb_shop_ui` 27/27）零变化。 |
| `XBattleLogic` 生命周期与调度（`setup`／`end_battle`／`execute`／`_counter_attack`／`apply`／`end_turn`／`tianqi_swap`） | 粗数 `setup` 1482、`end_battle` 1003、`execute` 107、`_counter_attack` 8、`apply` 338、`end_turn` 244、`tianqi_swap` 33（含同名他类） | 全部签名不变；`execute` 与 `_counter_attack` 仅包一层 `XTianqiOrbSets.begin_exec`/`end_exec`（按行动者分桶栈帧），`apply` 中 `XTianqiOrbSets.after_apply` 移至天启篇击杀钩子之前，西游档或 `ENABLED=false` 入口短路无动作，`xiyou_determinism` 310/310。 |
| `XTianqiSkills._cast` | 125 处（粗数含同名他类；`git grep -nE '[^[:alnum:]_]_cast[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 签名不变；仅在 `_cast_run` 前后成对调用 `XTianqiOrbSets.begin_exec`/`end_exec`，确保追加物理释放吃到剑魄后当场消耗，西游档与关开关入口短路无动作。 |
| `XSkinEquipPage._sync_card`／`XSkinGearDetail._build` | 粗数 `_sync_card` 15、`_build` 14 | 仅 UI 内部刷新，不改签名；受 `XTianqiOrbSets.on()` 守卫，仅启封开启时附加宝珠共鸣信息，西游档与关开关零变化。 |
| 新增开关 `XTianqiOrbSets.ENABLED` | 默认 `true`（`modes/xiyou/core/tianqi_orb_sets.gd`） | `xiyou_tianqi_t764_orb_sets.gd` 与 `xiyou_tianqi_t674_orb_sets.gd` 均已覆盖 `= false` 回退支；仅在 `XTianqi.active` 下生效，与 `XOrbs.TIANQI_NO_SET_DMG` 独立。 |

## 数值报告：逐种子分布（D271 五档基准队 × 33 层 × 3 种子，共 150 场）

口径：来源 D336 / D334 / D271；五档（X 寻常／A 艰险／B 九死／C 炼狱／D 证道）× 33 层 × 1 队 × 3 种子（`seed=1,2,3`，`base_seed=20261123`，`max_turns=25`），同队同装同单颗 2G 宝珠同种子对比 `XTianqiOrbSets.ENABLED=false`（关共鸣）vs `true`（开共鸣），三态判 0 场中止，**全部计入**。完整原始数据与分表见归档 `00_项目管理/归档/交付截图/xa_t764/bench_compare.md` 及 10 份 `bench_*.json`。

### 1. 加伤四套与混配汇总（对账 D334 宝珠账 +50%）

| 配置（3 件五阶） | 有效场 | 胜率(关→开) | 回合中位(关→开) | DPT 增量均值 | DPT 增量中位 | 范围 | 标准差 | 附伤占总伤均值 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 焚雷（火/雷互附） | 15 | 12/15→12/15 | 8.0→8.0 | +0.60% | +0.00% | -1.74%～+11.72% | 3.04% | 2.03%（X 档 9.16%～10.57%） |
| 秘锋（物理/奥术无视双防 15%） | 15 | 9/15→8/15 | 11.0→13.0 | +2.66% | +1.24% | -39.15%～+49.11% | 17.02% | 0.00% |
| 剑魄（受击下次物理双暴 +15%，R1 重测） | 15 | 11/15→12/15 | 8.0→7.0 | +0.76% | +0.95% | -29.19%～+10.90% | 8.72% | 0.00%（五档均触发，共消耗 111 次） |
| 影猎（未出手敌附暗伤 15%） | 15 | 11/15→12/15 | 9.0→10.0 | +6.34% | +1.34% | -4.69%～+37.12% | 11.02% | 2.45% |
| 按职责混配（坦坤岳/奶春生/物剑魄/法焚雷） | 15 | 12/15→12/15 | 8.0→7.0 | -3.43% | +1.21% | -89.36%～+24.47% | 25.90% | 1.37% |

- **对账 D334 宝珠账（+50%）**：2G 单颗宝珠本系上限 +30%，本次加伤四套共鸣实战全五档 DPT 增量均值在 +0.60%～+6.34%（R1 剑魄统一按物理元素口径重测后全五档均触发，DPT 均值 +0.76%、中位 +0.95%、A 档三场均 +7.97%）；**整场 DPT 受战斗分叉影响，每击增量见附伤/主伤比**（如焚雷 X 档三场附伤/主伤为 11.8%、10.1%、11.1%，纸面上限单颗 +30% 与共鸣 +15% 相加 45%、相乘 1.495），叠加单颗宝珠仍在 D334 +50% 宝珠账内，不超账；鹰眼单颗五阶保留 15%（`XTianqiOrbs.SMALL` 未改）。
- **对账 D334 无视防额度（40%/45% 总上限）**：秘锋 15 场共触发物理/奥术命中 696 次，加权原始无视防 15.00%，加权实得无视防 **15.00%**，触及 40%/45% 总上限 **0/696 次**（占常规 40% 总上限 37.5%、占杰作无我 45% 总上限 33.3%）。

### 2. 加伤四套与秘锋无视防逐种子明细（全 15 场无剔除；剑魄列为 R1 重测值）

| 档 | 种子 | 线 | 焚雷 DPT 增量 (附伤占比) | 秘锋 DPT 增量 (命中/实得无视防/触顶) | 剑魄 DPT 增量 (蓄势/消耗) | 影猎 DPT 增量 (附伤占比) | 剔除 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| X(寻常) | 1 | war | -1.67% (10.57%) | +1.37% (11 / 15.00% / 0) | +6.47% (13 / 9) | +15.86% (4.77%) | 没剔除 |
| X(寻常) | 2 | famine | +11.72% (9.16%) | -4.86% (32 / 15.00% / 0) | +0.95% (10 / 7) | +2.16% (2.11%) | 没剔除 |
| X(寻常) | 3 | death | -1.74% (9.97%) | +1.24% (53 / 15.00% / 0) | +0.95% (17 / 14) | +2.37% (2.49%) | 没剔除 |
| A(艰险) | 1 | war | +0.00% (0.00%) | +5.63% (18 / 15.00% / 0) | +4.99% (9 / 5) | +20.64% (7.92%) | 没剔除 |
| A(艰险) | 2 | famine | +0.00% (0.00%) | -10.70% (50 / 15.00% / 0) | +8.01% (16 / 13) | -4.69% (1.83%) | 没剔除 |
| A(艰险) | 3 | death | +0.00% (0.00%) | -0.38% (37 / 15.00% / 0) | +10.90% (17 / 14) | -2.22% (2.07%) | 没剔除 |
| B(九死) | 1 | war | +0.68% (0.68%) | +10.41% (27 / 15.00% / 0) | +1.13% (9 / 7) | +1.34% (2.50%) | 没剔除 |
| B(九死) | 2 | famine | +0.00% (0.00%) | +8.20% (12 / 15.00% / 0) | +6.56% (23 / 20) | +17.45% (5.71%) | 没剔除 |
| B(九死) | 3 | death | +0.00% (0.00%) | +7.14% (8 / 15.00% / 0) | +0.55% (5 / 1) | +0.00% (0.00%) | 没剔除 |
| C(炼狱) | 1 | war | +0.00% (0.00%) | +10.33% (108 / 15.00% / 0) | -0.63% (9 / 5) | +37.12% (2.42%) | 没剔除 |
| C(炼狱) | 2 | famine | +0.00% (0.00%) | -39.15% (127 / 15.00% / 0) | +0.58% (6 / 4) | +0.00% (0.00%) | 没剔除 |
| C(炼狱) | 3 | death | +0.00% (0.00%) | +49.11% (100 / 15.00% / 0) | -29.19% (9 / 7) | +0.00% (0.00%) | 没剔除 |
| D(证道) | 1 | war | +0.00% (0.00%) | +0.64% (47 / 15.00% / 0) | +0.00% (4 / 0) | +0.00% (0.00%) | 没剔除 |
| D(证道) | 2 | famine | +0.00% (0.00%) | +0.09% (12 / 15.00% / 0) | +0.06% (7 / 4) | +5.13% (4.88%) | 没剔除 |
| D(证道) | 3 | death | +0.00% (0.00%) | +0.89% (54 / 15.00% / 0) | +0.00% (4 / 1) | +0.00% (0.00%) | 没剔除 |

## 本分支提交

- `87b5f9b5c` T764：实装天启篇宝珠十套共鸣小功能（v0.3）、UI 显示、总账附伤登记与专项测试
- `33fe2e18b` T764：提交 D271 五档三种子实测归档（150 场）与交付单 luiluu_xa-t764.md
- `8a3d06994` T764：补齐两个新增测试脚本 .gd.uid 与交付单共用函数逐处结论
- `e0b12a1e7` T764 R1：统一剑魄物理元素口径并重测、修齐剑魄消耗与附伤统计/击杀顺序及单侧触顶统计
- （本提交）T764 R1：补写云端选测 run 48267639339 与工具回归结果入交付单
