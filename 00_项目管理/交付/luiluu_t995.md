# 交付：luiluu/t995

- 车道／工作者：测试与工具／小A（gemini-4-neon high，T995）
- 状态：可合并

## 变更记录草稿

## 2026-12-30 【小A·未经审查】T995 走线机器人真打：补十条养成、智能换装、合法阵容与云端 --real（dev.待定）

- 做了什么（未改动游戏本体 `modes/` 代码，全部改动位于 `03_再刷重制_Godot/01_Godot工程/tests/` 与 `03_再刷重制_Godot/07_开发环境/走线.py`）：
  1. **云端 `--real` 与收数防丢字段**：`03_再刷重制_Godot/07_开发环境/走线.py` 的 `cloud` 子命令新增 `--real` 与 `--timeout`；`--real` 默认 `--lose ""`（不故意输）、`--minutes 90`、单任务并发 `--jobs 1`，云端超时按本机实测与两倍冗余自动留 10800 秒（不超 `cloud-bench.yml` 350 分钟上限）。新增 `verify-clean` 子命令直调 `云端量数.py` 的 `collect()`/`clean()` 校验收数无损。`03_再刷重制_Godot/01_Godot工程/tests/virtual_player/vp_line_walk.gd` 与 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_virtual_player.gd` 将全部关键汇总字段输出为纯 ASCII 键与编码（防 T984 P1-6 删中文丢字段），并保证 `rows` 非空（防 T984 P1-7）。
  2. **补齐十条自动养成正式接口与专项断言**：在 `03_再刷重制_Godot/01_Godot工程/tests/virtual_player/vp_growth.gd`、`vp_fastforward.gd`、`vp_shopper.gd`、`virtual_player.gd` 补齐技能升级（真实出手累计 `XSkillMastery.record`+`all_actions_end`+`XTianqiSkillLevel.settle` 与 5★ 精通书 `use_item`）、修炼（`XTraining.confirm`→`XTianqiMoney.train`）、法宝浸染（`XTianqiJinran`+`XTianqiJinranForge.upgrade`）、符文之语（`XGearUpgrade.apply`+`XTianqiRunewords.set_active_slot`）、宝珠（`XOrbs.claim_returns`/高阶替换/`dismantle`）、七印揭印换装（`XTianqiQiyin`+`XTianqiQiyinEquip.exchange`）、号卷（`use_item`）、秘籍格（启封/学书/`XTianqiSecrets.seal` 替旧换新）、道法（`XTianqiBrandRealm.choose`/`daofa_roll`/`choose_daofa`）、深渊（`XAbyssMerchant` 刷深渊首领＋`XTianqiMerchant.draw`）。全部走玩家正式接口、材料真扣、不够不升；在 `xiyou_virtual_player.gd` 新增 12 条专项断言（10 条养成「真升上去＋材料真少」＋智能换装不看品质＋合法阵容不塞超强者）。
  3. **智能换装与合法阵容**：换装改用角色职责＋`XEquipment.preview`＋天启词条/符文/技能等级＋官方 `XPower.equipment` 评分（保护本命法宝不被普通装覆盖），不再按品质换装；`formation()` 与 `draw_choice()` 按难度 `super_cap`/`lineup_super_max` 校验 `XTianqi.lineup_ok`，不塞超强者。
  4. **真打汇总表与卡关机制**：真打强制 `pass_after = 0` 不放水；修复原 `_on_defeat()` 在 `_lost` 非空时跳过练级的旧问题；单层真打设 15 分钟上限（卡关先回头刷级/刷副本/刷深渊，到上限照实记「过不去」）。`走线.py table` 输出每层胜负、回合（胜／末）、重打（刷级／副本）、当时练度、卡住原因、阵容合法性与养成动作计数。
  5. **云端寻常真打实跑**：用 `走线.py cloud --name t995-famine-xc --real --lines famine --difficulties xunchang --seeds 1 --wait 7200` 在云端完整跑完 1 趟（Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52689764789 ，总墙钟 58m22s，脚本耗时 3210.4 秒，0 报错）。饥荒·寻常（种子 1）实打通过 **1～16 层**，卡在 **第 17 层**（满单层 15 分钟上限记「过不去」）；收回的 `merged.json` 顶层 15 键、每层 25 键（含 `build` 20 项）零丢失；临时远端分支 `ci-bench/t995-famine-xc` 已确认删除。
- 验证：
  - 选测列出 2 场 Godot 场景（`<10` 场，按规矩本机单 Godot 全跑，未另推 `ci/` 云端选测）：
    - `tests/xiyou_virtual_player.tscn`：28/28 通过，0 `SCRIPT ERROR`
    - `tests/xiyou_t538_hp_audit.tscn`：115/115 通过，0 `SCRIPT ERROR`
  - `03_再刷重制_Godot/07_开发环境/语法检查.py`：1809 个 `.gd`，0 个问题
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check`：165 个脚本，1823 个函数全部通过
  - `03_再刷重制_Godot/07_开发环境/工具回归.py`：29/29 项全部通过（182 秒）
  - 本机真打实测：`走线.py run famine --difficulty xunchang --seed 1 --real --minutes 25`（1522.4 秒，0 报错，通过 1～16 层到达第 17 层）
  - `走线.py verify-clean`：本机真打 JSON 与云端收回 `merged.json` 经 `云端量数.clean()` 后 0 字段丢失
  - 云端真打：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52689764789 （`job ok: True, rc: 0, seconds: 3223, errors: 0, issues: []`）
- 提交：062d7c4d2、ff6ca3e8d
- 未完成／已知问题：
  - **发现游戏本体正式接口 Bug（本单按要求未改游戏代码，报协调另派修复）**：
    - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_runewords.gd:316` 的 `set_active_slot()` 直接写 `actor.zhenqi[ZHENQI_SLOT_KEY] = slot_idx`，跳过了 `XZhenqi.data(actor)` 初始化；若角色尚未打开闭关页，`actor.zhenqi` 会变为非空但缺少 `"daofa"` 等默认键。随后调用 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_brand_realm.gd:1216` 的 `choose_daofa()` 时，`XZhenqi.data(a)` 见 `a.zhenqi` 非空直接返回，`d.daofa[key] = 1` 直接报 `SCRIPT ERROR: Invalid access to property or key 'daofa' on a base object of type 'Dictionary'`（第 1217/1220 行判了 `daofaStages`/`spec`，漏判 `daofa`）。
    - 测试侧已在 `03_再刷重制_Godot/01_Godot工程/tests/virtual_player/vp_growth.gd:1188` 调用 `set_active_slot` 前先调用 `XZhenqi.data(a)` 规避（留有 `# 从简：` 注释）。

## 交接板

- 下一步：
  - cc 核查 `luiluu/t995`；
  - 另派小单修复游戏本体 `tianqi_runewords.gd:316`（改走 `XZhenqi.data(actor)`）与 `tianqi_brand_realm.gd:1216`（兜底 `d.has("daofa")`）；
  - 待调怪卡完成后，用 `走线.py cloud --real` 跑四条线×五档难度到 36 层。
- 用户试玩说明：无（纯开发测试与云端量数工具，未改游戏本体）。
- 需要用户决定：无。

## 进度账

- 无主进度表变化（测试与量数基础设施增强，不改游戏功能完成度）。

## 可优化（流程／工具／效率）

- 已做：`走线.py` 新增 `verify-clean` 子命令，可直接验证任意真打 JSON 经 `云端量数.clean()` 后是否丢字段（删去该子命令即可回退）。
- 建议：把 `tianqi_runewords.gd:316` 改为通过 `XZhenqi.data(actor)` 写入，并在 `tianqi_brand_realm.gd:1216` 补齐 `if not d.has("daofa")` 兜底（归游戏本体核心修复车道）。

## 动了的共用函数和开关

无（未改游戏本体代码；`git diff main -- 03_再刷重制_Godot/01_Godot工程/modes/` 为空）。

## 云端真打实跑汇总（验收项 5）

- 运行链接：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52689764789
- 样本：饥荒·寻常，种子 1（单种子冒烟验证，全部计入，未剔除）
- 结果：到达第 **17** 层（已通过 **16** 层），走到结局：否，收工：`过不去（单层真打超时）`，脚本耗时 3210.4 秒，云端任务耗时 3223 秒，错误 0，阵容合法性（本档超强上限 0）：全部合法。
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
| 17 | 过不去 | 2／2 | 4 次（刷90／副26） | Lv45.0 血211979 攻5556｜技3.8 修38 浸2 符0 珠18 印0 卷0 秘7 道8 渊0 | 过不去（单层真打超时）（敌群901，打掉0%，峰值86%） |

## 本分支提交

- `062d7c4d2` T995 走线机器人真打：补十条养成、智能换装、合法阵容、真打汇总表与云端 --real
- `ff6ca3e8d` T995 修正非胜层采样回合与敌群编号不被同层心魔战覆盖
