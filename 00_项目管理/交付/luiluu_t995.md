# 交付：luiluu/t995

- 车道／工作者：测试与工具＋本体小修／小A（gemini-4-neon high，T995）
- 状态：可合并

## 变更记录草稿

## 2026-12-30 【小A·未经审查】T995 走线机器人真打：十条养成、智能换装、云端 --real 与符文槽初始化/存读修复（dev.待定）

- 做了什么：
  1. **云端 `--real` 与收数防丢字段**：`03_再刷重制_Godot/07_开发环境/走线.py` 的 `cloud` 子命令新增 `--real` 与 `--timeout`；`--real` 默认 `--lose ""`（不故意输）、`--minutes 90`、单任务并发 `--jobs 1`，云端超时按本机实测与两倍冗余自动留 10800 秒（不超 `cloud-bench.yml` 350 分钟上限）。新增 `verify-clean` 子命令直调 `云端量数.py` 的 `collect()`/`clean()` 校验收数无损。`03_再刷重制_Godot/01_Godot工程/tests/virtual_player/vp_line_walk.gd` 与 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_virtual_player.gd` 将全部关键汇总字段输出为纯 ASCII 键与编码（防 T984 P1-6 删中文丢字段），并保证 `rows` 非空（防 T984 P1-7）。
  2. **补齐十条自动养成正式接口与专项断言**：在 `03_再刷重制_Godot/01_Godot工程/tests/virtual_player/vp_growth.gd`、`vp_fastforward.gd`、`vp_shopper.gd`、`virtual_player.gd` 补齐技能升级（真实出手累计 `XSkillMastery.record`+`all_actions_end`+`XTianqiSkillLevel.settle` 与 5★ 精通书 `use_item`）、修炼（`XTraining.confirm`→`XTianqiMoney.train`）、法宝浸染（`XTianqiJinran`+`XTianqiJinranForge.upgrade`）、符文之语（`XGearUpgrade.apply`+`XTianqiRunewords.set_active_slot`）、宝珠（`XOrbs.claim_returns`/高阶替换/`dismantle`）、七印揭印换装（`XTianqiQiyin`+`XTianqiQiyinEquip.exchange`）、号卷（`use_item`）、秘籍格（启封/学书/`XTianqiSecrets.seal` 替旧换新）、道法（`XTianqiBrandRealm.choose`/`daofa_roll`/`choose_daofa`）、深渊（`XAbyssMerchant` 刷深渊首领＋`XTianqiMerchant.draw`）。全部走玩家正式接口、材料真扣、不够不升；在 `xiyou_virtual_player.gd` 新增 12 条专项断言（10 条养成「真升上去＋材料真少」＋智能换装不看品质＋合法阵容不塞超强者）。
  3. **智能换装与合法阵容**：换装改用角色职责＋`XEquipment.preview`＋天启词条/符文/技能等级＋官方 `XPower.equipment` 评分（保护本命法宝不被普通装覆盖），不再按品质换装；`formation()` 与 `draw_choice()` 按难度 `super_cap`/`lineup_super_max` 校验 `XTianqi.lineup_ok`，不塞超强者。
  4. **真打汇总表与卡关机制**：真打强制 `pass_after = 0` 不放水；修复原 `_on_defeat()` 在 `_lost` 非空时跳过练级的旧问题；单层真打设 15 分钟上限（卡关先回头刷级/刷副本/刷深渊，到上限照实记「过不去」）。`走线.py table` 输出每层胜负、回合（胜／末）、重打（刷级／副本）、当时练度、卡住原因、阵容合法性与养成动作计数。
  5. **修复游戏本体 `zhenqi` 初始化与存读漏洞（西游档零差）**：
     - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_runewords.gd`：`set_active_slot` 改走 `XZhenqi.data(actor)[ZHENQI_SLOT_KEY] = slot_idx`，并补齐缺失的 `on(s)` 西游档守卫（清槽 `slot_idx < 0` 仅非空时 `erase`）。
     - 全库核查 `modes/` 下所有 `.zhenqi` 访问（38 处），把 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_brand.gd` 的 `gain`、`carve`、`stand` 统一改为经返回 `XZhenqi.data(a)` 的 `_ensure_keys(a)` 写入，全库再无直接写 `actor.zhenqi[...]`；在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_brand_realm.gd` 的 `choose_daofa` 补齐 `d.daofa` 字典兜底。
     - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/zhenqi.gd`：`from_save` 补齐保留 `XTianqiRunewords.ZHENQI_SLOT_KEY`（只在读入字典本来就有且为数字时原样留，西游档存读逐字节零差）；`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/save_check.gd` 同步加 `opt(z, "runeword_slot", scalar)`。
     - 删除 `vp_growth.gd` 原测试侧规避；在 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_runewords.gd` 新增 `t995_fresh_actor_slot_then_daofa_and_save`（新角色空 `zhenqi` 先切符文槽、再选道法不崩且数据完整、存读一次仍保留）与 `t995_xiyou_zhenqi_slot_zero_change`（西游档拒绝切槽保持空 `zhenqi`、已有 `zhenqi` 存读逐字节零差）。
  6. **云端寻常真打实跑**：用 `走线.py cloud --name t995-famine-xc --real --lines famine --difficulties xunchang --seeds 1 --wait 7200` 在云端跑完 1 趟（Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52689764789 ，总墙钟 58m22s，脚本耗时 3210.4 秒，0 报错）。饥荒·寻常（种子 1）实打通过 **1～16 层**，卡在 **第 17 层**（根因：打不动、压不死守层者每回合 20% 回血，4 轮试打全负后触达单层 15 分钟上限）；收回 `merged.json` 零丢字段；临时远端分支 `ci-bench/t995-famine-xc` 已删除。
- 玩家可见：修复切换符文之语生效栏位后悟道法可能出错，以及读档后切换的符文之语栏位未保留的问题。
- 验证：
  - 云端选测：没跑云端（选测算出 86 场 > 60 场，按公共规矩 v1.13 留给合批，且派单明确不用再上云端）；云端真打实跑链接见上（Run `52689764789`）。
  - 本机单 Godot 直接相关专项测试全绿（0 `SCRIPT ERROR`）：
    - `tests/xiyou_tianqi_runewords.tscn`：48/48 通过（含新增先切槽再悟道法＋存读＋西游档零差断言）
    - `tests/xiyou_virtual_player.tscn`：28/28 通过（去掉 `vp_growth.gd` 规避后全套 12 条断言通过）
    - `tests/xiyou_tianqi_brand.tscn`：253/253 通过
    - `tests/xiyou_tianqi_brand_realm.tscn`：86/86 通过
    - `tests/xiyou_tianqi_t681_3c.tscn`：86/86 通过
    - `tests/xiyou_zhenqi.tscn`：201/201 通过（西游真气对照零差）
    - `tests/xiyou_save_transfer.tscn`：47/47 通过
    - `tests/xiyou_t538_hp_audit.tscn`：115/115 通过
  - `03_再刷重制_Godot/07_开发环境/语法检查.py`：1809 个 `.gd`，0 个问题
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check`：165 个脚本，1823 个函数全部通过
  - `03_再刷重制_Godot/07_开发环境/工具回归.py`：29/29 项全部通过（182 秒）
  - 本机真打实测：`走线.py run famine --difficulty xunchang --seed 1 --real --minutes 25`（1522.4 秒，0 报错，通过 1～16 层到达第 17 层）
  - `走线.py verify-clean`：本机真打 JSON 与云端收回 `merged.json` 经 `云端量数.clean()` 后 0 字段丢失
- 提交：062d7c4d2、ff6ca3e8d、2c624b912
- 未完成／已知问题：无（原发现的 `set_active_slot` 跳过初始化与漏西游守卫、`from_save` 漏留 `runeword_slot` 均已在本单修复并补测试）。

## 交接板

- 下一步：
  - cc 核查 `luiluu/t995`；
  - 合批时跑整轮选测（86 场）；
  - 待调怪卡完成后，用 `走线.py cloud --real` 跑四条线×五档难度到 36 层。
- 用户试玩说明：修复切换符文之语生效栏位后悟道法可能出错，以及读档后切换的符文之语栏位未保留的问题（西游档无影响）。
- 需要用户决定：无。

## 进度账

- 无主进度表变化（测试量数基础设施增强＋1 处天启篇符文槽初始化/存读缺陷修复）。

## 可优化（流程／工具／效率）

- 已做：`走线.py` 新增 `verify-clean` 子命令，可直接验证任意真打 JSON 经 `云端量数.clean()` 后是否丢字段（删去该子命令即可回退）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiRunewords.set_active_slot` | 7 处（`git grep -nE 'XTianqiRunewords\.set_active_slot[[:space:]]*\(' -- '*.gd'`） | 调用方 7 处逐处结论：1 处为 `vp_growth.gd`、1 处为 `t606_jinran.gd`、5 处为 `xiyou_tianqi_runewords.gd`，均按 2 参数在天启篇档内调用；新增可选参数 `s: XState = null` 与 `on(s)` 西游守卫完全向后兼容，改为经 `XZhenqi.data(actor)` 写入后保证默认 6 键齐全、西游档拒绝写入 |
| `XZhenqi.from_save` | 17 处（`git grep -nE 'XZhenqi\.from_save[[:space:]]*\(' -- '*.gd'`） | 调用方 17 处逐处结论：1 处为 `xstate.gd:1185` 读档主入口，其余 16 处为各测试脚本；仅在输入字典原本含数字类型 `runeword_slot` 时原样保留，不新建键，西游档存读逐字节不变（`xiyou_zhenqi` 201/201、`xiyou_save_transfer` 47/47、`t995_xiyou_zhenqi_slot_zero_change` 全过） |
| `XTianqiBrandRealm.choose_daofa` | 7 处（`git grep -nE 'XTianqiBrandRealm\.choose_daofa[[:space:]]*\(' -- '*.gd'`） | 调用方 7 处逐处结论：1 处为 `vp_growth.gd`、6 处为 `xiyou_tianqi_t681_3c.gd` 与 `xiyou_tianqi_runewords.gd`（另 1 处内部直调在 `tianqi_brand_realm.gd:1312`）；仅在写入 `d.daofa[key]` 前增加 `if not d.get("daofa") is Dictionary: d.daofa = {}` 兜底，正常路径无行为变化 |
| `XTianqiBrand.gain`／`carve`／`stand` | 10 处（`git grep -nE 'XTianqiBrand\.(gain|carve|stand)[[:space:]]*\(' -- '*.gd'`：gain 2、carve 3、stand 5） | 调用方 10 处逐处结论：均经 `_ensure_keys(a)`（内部调 `XZhenqi.data(a)`）返回字典后再写入 `brand`/`brand_carved`/`brand_realm`，等价重构且彻底消除直接写 `a.zhenqi[...]`（`xiyou_tianqi_brand` 253/253 全过） |
| `XSaveCheck.actor` | 1 处内部调用（`git grep -nE '[^[:alnum:]_]actor[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/save_check.gd'`） | 调用方 1 处结论：在 `save_check.gd` 校验单角色 `zhenqi` 字典时增加可选标量校验 `opt(z, "runeword_slot", scalar)`，缺省与数字均放行，仅拦截坏类型 |

## 云端真打实跑汇总（验收项 5）

- 运行链接：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52689764789
- 样本：饥荒·寻常，种子 1（单种子冒烟验证，全部计入，未剔除）
- 结果：到达第 **17** 层（已通过 **16** 层），走到结局：否，收工：`过不去（单层真打超时）`，脚本耗时 3210.4 秒，云端任务耗时 3223 秒，错误 0，阵容合法性（本档超强上限 0）：全部合法。
- **第 17 层卡住原因（实测数字）**：**打不动（输出压不死守层者每回合回血）**，不是团灭，也不是纯时间不够。第 17 层守层者为敌群 173「【守层者】妖精公主」（enemy 181，自带 `xparam(7) HRG = 0.2`，每回合回血 20%）。机器人共无画面试打 **4 次**全负（`retries=4, sample_losses=4`），每次败后均回头刷级刷本（共刷级 **90 场**、刷副本 **26 次**、深渊 **26 次**），把队伍从过 16 层的 Lv43（均血 156,678、均攻 4,427）拉至 17 层等级上限 Lv45（均血 211,979、均攻 5,556，修炼 30→38，宝珠 12→18，道法 6→8）。最后一次试打中，我方单回合峰值可打掉敌人 **86%** 血量（`peak_pct=86%`），但未能当回合斩杀，回合末被每回合 20% 回血补回至净打掉 **0%**（`dealt_pct=0%`），打满 5 回合仍无法在 40 回合内击杀而提前判负；4 轮「试打失败→刷级刷本养成」累计耗时 **1473.8 秒**，超出单层真打 15 分钟（900 秒）上限后按 `floor_timeout` 收工，照实记「过不去」。
- 养成动作计数：换装 235、强化 1103、技 0（技能熟练度由战斗出手结算，均级从 0.9 升至 3.8）、修 38、浸 6、符 0、珠 115、印 0、卷 0、秘 1、道 20、渊 26、喂 54、进 3、整 1。
- 注：该云端跑数在 `062d7c4d2` 上执行，第 17 层因中途触发同层心魔战（敌群 901），`turns_win`/`last_troop` 显示了心魔战的 `2／2` 与 `敌群901`；随后已在 `ff6ca3e8d` 修正 `vp_line_walk.gd` 让非胜层只取守层者采样战的回合与敌群编号。

| 层 | 胜负 | 回合（胜／末） | 重打（刷级／副本） | 当时练度 | 卡住／未过原因 |
| --- | --- | --- | --- | --- | --- |
| 1 | 胜 | 1／1 | 0 次（刷4／副6） | Lv10.0 血14691 攻490｜技0.9 修0 浸1 符0 珠0 印0 卷0 秘4 道0 渊0 | — |
| 2 | 胜 | 2／2 | 0 次（刷0／副6） | Lv10.0 血17082 攻503｜技1.1 修0 浸1 符0 珠1 印0 卷0 秘4 道0 渊0 | — |
| 3 | 胜 | 4／4 | 0 次（刷0／副6） | Lv10.0 血22509 攻580｜技1.4 修8 浸1 符0 珠2 印0 卷0 秘4 道0 渊0 | — |
| 4 | 胜 | 3／3 | 0 次（刷0／副6） | Lv10.0 血23850 攻631｜技1.6 修8 浸1 符0 珠3 印0 卷0 秘4 道0 渊0 | — |
| 5 | 胜 | 5／5 | 0 次（刷3／副6） | Lv15.0 血32712 攻922｜技1.6 修8 浸1 符0 珠1 印0 卷0 秘4 道0 渊0 | — |
| 6 | 胜 | 2／2 | 0 次（刷0／副6） | Lv20.0 血59544 攻1930｜技1.8 修16 浸2 符0 珠1 印0 卷0 秘4 道2 渊0 | — |
| 7 | 胜 | 1／1 | 0 次（刷0／副6） | Lv20.0 血66467 攻1957｜技2.0 修16 浸2 符0 珠5 印0 卷0 秘5 道4 渊0 | — |
| 8 | 胜 | 8／8 | 0 次（刷3／副6） | Lv25.0 血77203 攻2113｜技2.1 修16 浸2 符0 珠6 印0 卷0 秘5 道4 渊0 | — |
| 9 | 胜 | 9／9 | 0 次（刷0／副6） | Lv25.0 血83938 攻2375｜技2.3 修24 浸2 符0 珠6 印0 卷0 秘6 道4 渊0 | — |
| 10 | 胜 | 2／2 | 0 次（刷3／副6） | Lv30.0 血93125 攻2651｜技2.5 修24 浸2 符0 珠5 印0 卷0 秘6 道4 渊0 | — |
| 11 | 胜 | 6／6 | 0 次（刷0／副6） | Lv30.0 血102286 攻2767｜技2.5 修24 浸2 符0 珠11 印0 卷0 秘6 道4 渊0 | — |
| 12 | 胜 | 2／2 | 0 次（刷0／副6） | Lv33.0 血110446 攻2872｜技2.7 修28 浸2 符0 珠12 印0 卷0 秘6 道4 渊0 | — |
| 13 | 胜 | 2／2 | 0 次（刷1／副6） | Lv35.0 血113972 攻3059｜技2.7 修28 浸2 符0 珠10 印0 卷0 秘6 道4 渊0 | — |
| 14 | 胜 | 4／4 | 0 次（刷1／副6） | Lv38.0 血116562 攻3254｜技2.9 修28 浸2 符0 珠8 印0 卷0 秘6 道4 渊0 | — |
| 15 | 胜 | 2／2 | 0 次（刷1／副6） | Lv40.0 血121775 攻3412｜技3.0 修28 浸2 符0 珠13 印0 卷0 秘6 道4 渊0 | — |
| 16 | 胜 | 2／2 | 0 次（刷0／副6） | Lv43.0 血156678 攻4427｜技3.2 修30 浸2 符0 珠12 印0 卷0 秘7 道6 渊0 | — |
| 17 | 过不去 | 2／2 | 4 次（刷90／副26） | Lv45.0 血211979 攻5556｜技3.8 修38 浸2 符0 珠18 印0 卷0 秘7 道8 渊0 | 打不动（压不死每回合 20% 回血：单回合峰值 86%，回合末回满净伤 0%，4 轮刷级共 1473.8s 超单层 900s 上限） |

## 本分支提交

- `062d7c4d2` T995 走线机器人真打：补十条养成、智能换装、合法阵容、真打汇总表与云端 --real
- `ff6ca3e8d` T995 修正非胜层采样回合与敌群编号不被同层心魔战覆盖
- `b085fc1cd` T995 补充交付单
- `2c624b912` T995 修复 set_active_slot 跳过 XZhenqi.data 初始化、补西游守卫与存读保留 runeword_slot
