# 交付：luiluu/t986

- 车道／工作者：小A（ag，gemini-4-neon-high）
- 状态：可合并

## 变更记录草稿

## 2026-12-29 【小A·未经审查】T986 启封剩余物理／魔法判定对齐 type_of、狂妄文案与占槽默认隔离 HOME（dev.待定）

- 玩家可见：启封中狂妄与杰作无我穿透说明改为「物理伤害无视目标N%物抗（混合招只算物理部分）」（西游档原文不动）；启封下物理普攻及按 D511 归为物理结算的必中／魔法命中招式可正常触发宝珠无属性兜底、流萤赤染之茧、魔族血契、屠苏剑气，不再误触发神族法术连段标记、屠苏书相减蓝与秘术绸缎减蓝回魔。
- 统一归类与单一回退开关（`modes/xiyou/core/tianqi_resist.gd`）：新增单一开关 `XTianqiResist.KIND_MATCH := true` 与共用助手 `kind_match_on(s)`、`match_phys(item, with_mixed, legacy_mixed, s)`、`match_mag(item, with_mixed, legacy_mixed, s)`，只在启封生效；`KIND_MATCH = false` 整批退回旧判定，西游档恒走旧判定零变化。
- 5 处业务判定逐处对齐 `XTianqiResist.type_of`（含混合招口径与理由）：
  1. 宝珠无属性兜底（`modes/xiyou/core/tianqi_orb_sets.gd:442,712,926`，剑魄／曜岳／秘锋）：改为 `XTianqiResist.match_phys(...)`（`with_mixed=false`）。理由：三处均为无属性时的纯物理兜底（有物理元素 1 的普攻与技能已由前分支命中），混合招不该白吃无属性纯物理兜底。
  2. 流萤赤染之茧（`modes/xiyou/core/liuying.gd:178`）：改为 `XTianqiResist.match_phys(item) and ids.has(1)`（`with_mixed=false`）。理由：被动本意是火属性或纯物理（带元素 1）伤害减伤 20%，不含混合招；对齐后敌人 1 号物理普攻（`hitType=2`）与带物理元素的必中物理招可正常触发减伤。
  3. 种族战斗（`modes/xiyou/core/race_battle.gd:340,400,472,759,811`）：
     - 魔族血契（`340`、`759`）：`XTianqiResist.match_phys(item, true, true)`（`with_mixed=true`）。理由：原版已显式 `or _mixed(item)` 纳入混合招，启封保持物理＋混合可触血契，修复物理普攻与 22 招物理技不触血契的问题。
     - 神族 `godTurn`／`power_commit`（`400`、`811`）：`XTianqiResist.match_mag(item, true, true)`（`with_mixed=true`）。理由：原版已显式 `or _mixed(item)` 纳入混合招，启封保持魔法＋混合可触神族标记，修复物理普攻与物理招误触 `godTurn` 浪费 3.75% 魔抗无视的问题。
     - `_immune`（`472`）：启封按 `type_of` 分流（`physical→pdr`、`magical→mdr`、`mixed→maxf(pdr, mdr)` 即物魔双免才判免疫，其余 `1.0`），西游档照旧按 `hitType`。
  4. 屠苏（`modes/xiyou/core/tusu.gd:371,1160`）：
     - 剑相剑气（`371`）：`XTianqiResist.match_phys(skill, true)`（`with_mixed=true, legacy_mixed=false`）。理由：混合招含物理伤害部分，剑相持武者打出物理或混合对敌伤害即应追发剑气；西游档 `legacy_mixed=false` 保持原版 `hitType==1`。
     - 书相减蓝（`1160`）：伤害技（`damage.type in [1,2,5,6]`）改为 `XTianqiResist.match_mag(skill, true)`（`with_mixed=true`），非伤害技（治疗／增益 `damage.type in [0,3,4]`）保留 `hitType==2`。理由：物理普攻与 `hitType==2` 的物理耗蓝招（如冰锥雨、神圣新星、流沙风暴等）不该白吃书相 30% 减蓝，而必中魔法招（如地爆天星）与混合伤害招应享受书相减蓝。
     - 书相护持（`903`）：经查仅判 `scope in [7..11]` 的友方治疗／护盾技（`damage.type` 为 0 或 3，物理普攻 `scope=1` 不可能进入），故保持不动。
  5. 秘术绸缎（`modes/xiyou/core/tianqi_suits.gd:737`，`_is_element_spell`）：启封改用 `XTianqiResist.match_mag(skill, true)`（`with_mixed=true`），西游／回退保留 `stypeId==2 or XDamage.is_magical(skill)`。理由：秘术绸缎 4 件套写明「耗蓝元素法术」，原 `stypeId==2` 误让冰锥雨、神圣新星、流沙风暴、银铃魔音等物理元素招吃 -15% 蓝耗与 +3% 回魔，又漏掉非 `stypeId==2` 的必中元素魔法招（如 961 地爆天星）；纳入混合招以保留天蓬元帅、拉尔、钢琴卡、一打七等原有混合元素法术行为。
- 狂妄／杰作无我文案（`modes/xiyou/core/growth_forge.gd:240`、`modes/xiyou/ui/growth_help.gd:22,81`）：
  - 仅启封分支改为 `物理伤害无视目标%d%%物抗（混合招只算物理部分）`；西游档两处均走原分支（锻造「穿透+%d%%」、卡面「效果：物防穿透%d%%」），原文一字未动。
  - `growth_help.gd:22` 的 `HUBRIS_PATTERNS` 同步加入 `物理伤害无视目标`（并保留旧前缀 `物理命中的伤害招式无视目标` 以兼容旧词条去重）。
  - 全仓 `tests/` 检索旧文案后同步更新 2 个既有测试中的 6 处旧断言（`tests/xiyou_t678_growth_artifacts.gd:481,482,487,622,642`、`tests/xiyou_tianqi_gear2.gd:258`）。
- 占槽默认隔离 HOME（`03_再刷重制_Godot/07_开发环境/占槽.py`、`测试合并工具.py`）：
  - `占槽.py` 跑测试时默认创建临时目录覆盖 `HOME` 并清掉 `XDG_DATA_HOME`/`XDG_CONFIG_HOME`（退出自动清理），避免读到本机 `options.json`（如关闭战力显示）或 `test_mode_state`，绝不碰真实存档目录。
  - 保留 `--real-home` 参数与 `XIYOU_SLOT_REAL_HOME=1` 环境变量供窗口截图、需要真 HOME 的工具使用；检测到子命令含 `--import` 时自动保留真 HOME（保护 `检查.sh:216` 与 `新建工作树.sh:186,196` 等导入缓存调用，全仓 10 个调用方零破坏）。
  - 在 `03_再刷重制_Godot/07_开发环境/测试合并工具.py` 新增 `test_slot_cli_isolates_temp_home_by_default_and_supports_real_home`。
- 前置收尾与基线说明：
  - 先在 `luiluu/t718` 修正 `00_项目管理/交付/luiluu_t718.md` 中两处「主线既有红」为本机环境说明（`120be558c`，已推送 `github/luiluu/t718`）。
  - 本分支 `luiluu/t986` 从 `luiluu/t718`（`120be558c`）切出，并合入本机 `batch/qifeng-1228a`（`cb9ccea9c`，含 T966 宝珠改动）作底（合入提交 `06d554397`）。
- 与 `luiluu/t977`（`fd6cc4888`）试合结果：执行 `git merge --no-commit --no-ff luiluu/t977` 零冲突（`tianqi_orb_sets.gd`、`tianqi_suits.gd`、`tests/xiyou_t960_gear_book_fx.gd` 均自动合并干净，与 T977 的 `not tail` 修改完全正交），已 `git merge --abort` 未提交。
- 验证记录：
  - 旧代码红基线：`tests/xiyou_t986_kind_match.tscn` 在改代码前先跑，**3/15 失败（红）**（宝珠 3 项、流萤、种族 3 项、屠苏、秘术绸缎、狂妄文案全部按预期标红）。
  - 改动后专项与直接相关场景（本机最多 1 个 Godot、串行通过 `占槽.py` 跑，含临时 HOME 隔离实证）：
    - `tests/xiyou_t986_kind_match.tscn`：16/16
    - `tests/xiyou_t678_growth_artifacts.tscn`：25/25
    - `tests/xiyou_tianqi_gear2.tscn`：52/52
    - `tests/xiyou_t718_hubris_physical.tscn`：25/25
    - `tests/xiyou_tianqi_t674_orb_sets.tscn`：24/24
    - `tests/xiyou_tianqi_t764_orb_sets.tscn`：29/29
    - `tests/xiyou_liuying.tscn`：144/144
    - `tests/xiyou_t677_race_3d.tscn`：22/22
    - `tests/xiyou_race_battle.tscn`：653/653
    - `tests/xiyou_tusu_battle.tscn`：4977/4977
    - `tests/xiyou_tianqi_t778_suit_signatures.tscn`：31/31
    - `tests/xiyou_t889_resist.tscn`：72/72
    - `tests/xiyou_growth_forge.tscn`：544/544
    - `tests/xiyou_heartsteel.tscn`：676/676（默认临时 HOME 下零环境干扰全绿）
    - `tests/xiyou_growth_help.tscn`：101/101（同上）
  - 静态与工具检查：`语法检查.py`（1803 个 `.gd` 零问题）、`发行空壳.py check`（164 个脚本、1821 个函数齐全）、`工具回归.py`（29 项全过，含新增 `占槽.py` 单测）。
  - 云端选测：没跑云端——派单明确要求「只跑专项和直接相关的场，本机最多 1 个 Godot，不推云端」。

## 每处改动让谁变强多少（供 T890 全员重量对照）

| 改动处 | 受影响角色／技能范围 | 变强／变化幅度（理论与实战口径） |
| --- | --- | --- |
| 1. 宝珠兜底（`tianqi_orb_sets.gd` 剑魄／曜岳／秘锋） | 徐凤年（剑一～剑八 `9987～9994`）、嫦娥（千倍反伤 `10034`），共 9 招无属性必中物理招（物理普攻本就带元素 1 原来已能触发） | 穿剑魄 3 件时这 9 招补拿暴击率／暴伤（每档 +15% 级）；穿曜岳 3 件时补拿 +防／异常抗；穿秘锋 3 件时补拿物理无视抗性（10%/15%）。其余角色 0 变化。 |
| 2. 流萤赤染之茧（`liuying.gd:178`） | 流萤（#179）本人面对敌人 1 号物理普攻（`hitType=2`）及 174 招非 `hitType=1` 但带物理元素的敌方物理招 | 此前漏吃 20% 承伤减免（实伤 1.00→0.80），修复后承伤降 20%（等效受击生存提升 +25%），不影响流萤自身输出。 |
| 3a. 魔族血契（`race_battle.gd:340,759`） | 选魔族且开血契的物理角色：全员物理普攻（SK 1）＋22 招 `hitType!=1` 物理技（如马宝国弹抖劲/闪电鞭、北凉柿子剑一～剑八、雪清寒冰锥雨、摇光神圣新星、沙和尚流沙风暴、科妮莉亚震气、紫霞银铃魔音等） | 血契伤害倍率从无加成 1.10 补齐至满档 1.15（单次物理输出约 +4.5%，同时正常触发首击 3% 最大生命消耗）。纯法师与未开血契角色 0 变化。 |
| 3b. 神族 `godTurn`（`race_battle.gd:400,811`） | 选神族的物法混打或带物理普攻的角色（全员物理普攻＋12 招原 `hitType=2` 物理技） | 此前打物理普攻会误占本回合神族首段标记，导致同回合再放魔法招丢失 3.75% 魔抗无视；修复后纯法连段多拿回 3.75% 魔抗无视（对单动纯法师无变化，对双动先普攻后放法的神族角色小幅回正约 +1%～+2%）。 |
| 3c. 种族 `_immune`（`race_battle.gd:472`） | 面对物免（`pdr=0`）或魔免（`mdr=0`）目标时的神／魔／仙 AI 或追踪判定 | 物理普攻对物免怪正确判免疫、混合招需物魔双免才判免疫；常规非免疫首领重量 0 变化。 |
| 4a. 屠苏剑相剑气（`tusu.gd:371`） | 与屠苏（#176）剑相绑定的物理宿主：物理普攻＋22 招 `hitType!=1` 物理技（如北凉柿子、马宝国、物理普攻流宿主） | 此前这些招不触发行动后立即追发的随主伤害 3 段剑气（退化为回合末低倍率兜底），修复后首动即吃宿主实伤倍率立即触发剑气（绑定队总伤显著回正，增幅取决于宿主物理普攻／必中物理占比，纯普攻宿主约 +15%～+30% 剑气贡献）。 |
| 4b. 屠苏书相减蓝（`tusu.gd:1160`） | 与屠苏书相绑定的宿主：雪清寒（689 冰锥雨 355MP）、摇光（1055 神圣新星 300MP）、沙和尚（1109 流沙风暴 200MP）、马宝国（2224 弹抖劲 50MP）、科妮莉亚（2375 震气 50MP）、紫霞（2395 银铃魔音 255MP）等 `hitType=2` 耗蓝物理技不再误享 -30% 蓝耗；55 招 `hitType=0` 必中魔法招（如 961 地爆天星、970 恶魔之眼、1032 束缚术等）补拿 -30% 蓝耗 | 不直接改单次伤害倍率，仅影响续航蓝耗：上述 `hitType=2` 物理耗蓝招蓝耗回正（0.7×→1.0×），必中耗蓝魔法招省蓝 30%。 |
| 5. 秘术绸缎（`tianqi_suits.gd:737`） | 穿秘术绸缎 4 件套时：不再对 `stypeId=2` 的物理元素招（689 冰锥雨、1055 神圣新星、1109 流沙风暴、2395 银铃魔音等）误给 -15% 蓝耗与 +3% 最大魔法回复；补齐非 `stypeId=2` 必中耗蓝元素魔法招的减蓝与回魔 | 常规物理输出一般不穿秘术绸缎，全员重量基准基本 0 变化；极少数穿法套混用的物理元素招续航回调（去误利）。 |

## 交接板

- 下一步：由 cc 核查 `luiluu/t986`（建议与 `luiluu/t718` 同批或接在 `luiluu/t718` 与 `batch/qifeng-1228a` 后合入）；合入后供 T890 全员重量使用。
- 用户试玩说明：启封狂妄／杰作无我说明更新为「物理伤害无视目标N%物抗（混合招只算物理部分）」（西游档不动）；启封下物理普攻及物理必中／法系命中招式在宝珠、流萤、种族、屠苏、秘术绸缎中的判定全部对齐抗性归类。
- 需要用户决定：无（文案已按派单原文由小A直接落地）。

## 进度账

- 启封战斗归类清账（T718→T986）：剩余 5 处 `hitType` 误判＋文案＋占槽 HOME 隔离全部收齐。

## 可优化（流程／工具／效率）

- 已做：`03_再刷重制_Godot/07_开发环境/占槽.py` 默认使用临时目录作 `HOME` 隔离本机 `options.json` 与 `test_mode_state`（留 `--real-home` 与 `XIYOU_SLOT_REAL_HOME=1` 及 `--import` 自动保留真 HOME，单行可回退），彻底消除「空 HOME 绿、本机脏 HOME 红」的假红干扰。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiResist.KIND_MATCH` | 1 处实现定义＋1 处 `kind_match_on` 读取（`git grep -n 'KIND_MATCH' 03_再刷重制_Godot/01_Godot工程/modes/xiyou/`） | 新增单一回退开关，默认 `true`，置 `false` 时 5 处业务判定整批退回旧实现；已通过 `工具回归.py` 的「回退开关覆盖」检查。 |
| `XTianqiResist.kind_match_on` | 4 处（`tianqi_resist.gd:121,128`、`race_battle.gd:472`、`tianqi_suits.gd:737`；`git grep -n 'kind_match_on' 03_再刷重制_Godot/01_Godot工程/modes/xiyou/`） | 统一入口：要求 `KIND_MATCH && kinds_on(s)`，西游档恒返回 `false`，保证西游零变化。 |
| `XTianqiResist.match_phys` | 7 处（`tianqi_orb_sets.gd:442,712,926`、`liuying.gd:178`、`race_battle.gd:340,759`、`tusu.gd:371`；`git grep -n 'match_phys' 03_再刷重制_Godot/01_Godot工程/modes/xiyou/`） | 7 处全部按设计表传参（宝珠 3 处与流萤 `with_mixed=false`；魔族血契 2 处 `with_mixed=true, legacy_mixed=true`；屠苏剑气 `with_mixed=true, legacy_mixed=false`），西游档均退回原判定。 |
| `XTianqiResist.match_mag` | 4 处（`race_battle.gd:400,811`、`tusu.gd:1160`、`tianqi_suits.gd:737`；`git grep -n 'match_mag' 03_再刷重制_Godot/01_Godot工程/modes/xiyou/`） | 4 处均 `with_mixed=true`；神族 2 处 `legacy_mixed=true` 保西游原样，屠苏书相与秘术绸缎西游／回退走原判，已由 `xiyou_t986_kind_match` 逐条验证。 |
| `XLiuying._fire_or_physical` | 1 处业务调用（`liuying.gd:212`；`git grep -n '_fire_or_physical' 03_再刷重制_Godot/01_Godot工程/modes/xiyou/`） | 仅 `damage_ops` 调用，启封补全敌方非 `hitType=1` 物理招，西游档 `xiyou_liuying` 144/144 零回归。 |
| `XTianqiSuits._is_element_spell` | 2 处业务调用（`tianqi_suits.gd:748` 减耗判定、`1301` 实付回魔；`git grep -n '_is_element_spell' 03_再刷重制_Godot/01_Godot工程/modes/xiyou/`） | 减耗与回魔共用同一函数，两处同步修正不再对物理 `stypeId=2` 招生效；`xiyou_tianqi_t778_suit_signatures` 31/31 通过。 |
| `XGrowthForge.detail_lines` | 2 处 UI 调用（`crafting.gd:282`、`skin_crafting_page.gd:280`）＋3 处测试（`git grep -n 'XGrowthForge\.detail_lines' 03_再刷重制_Godot/01_Godot工程/`） | 仅改 `XTianqiGear.cap_on()` 启封分支 240 行文案，西游分支未动；`xiyou_growth_forge` 544/544、`xiyou_t678_growth_artifacts` 25/25、`xiyou_tianqi_gear2` 52/52 全过。 |
| `XGrowthHelp.pierce_text` | 1 处业务调用（`growth_help.gd:113`；`git grep -n 'pierce_text' 03_再刷重制_Godot/01_Godot工程/modes/xiyou/`） | 仅改启封分支 81 行文案并同步更新 22 行 `HUBRIS_PATTERNS`，西游档 `xiyou_growth_help` 101/101 与 `xiyou_t678_growth_artifacts` 25/25 全过。 |

## 本分支提交

- `b8ebcbcc5` T986 启封剩余物理／魔法判定统一对齐 type_of、狂妄文案与占槽默认隔离 HOME
- `06d554397` Merge branch 'batch/qifeng-1228a' into luiluu/t986（派单要求的基线底）
- （前置收尾，在 `luiluu/t718` 分支）`120be558c` T718 更正交付单本机环境影响说明（P2-1）
