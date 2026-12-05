# 交付：luiluu/t716

- 车道／工作者：T716 种族档接境支种族加成（T677 合并遗留）（小A，Gemini 4 Neon＋high，职级 P8）
- 状态：可合并
- 依据：总装 12-05 合并 T677（dev.1023）回报遗留项（T676 已先合，`XRace.effective_rank` 接 `XTianqiBrandRealm.race_rank_bonus(a)` 一行未写）；公共规矩 v1.8＋附则 A。

## 变更记录草稿

### 2026-12-05 【小A·T716·未经审查】种族有效阶位接境支髓火加成（dev.待定）
- 玩家可见：天启篇选定「铸骨·髓火」分支后，种族祝福按高一阶生效（满七阶封顶七阶）；西游原版存档零改动。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/race.gd`：`XRace.effective_rank` 接入 `XTianqiBrandRealm.race_rank_bonus(a)`；满 7 阶封顶 7 阶不扩第 8 阶，未选族仍返回 0，西游档与 `XRaceBattle.TIANQI_3D=false` 提前返回原阶位，`XTianqiBrandRealm.LINKS_ENABLED=false` 时加成为 0。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t677_race_3d.gd`：新增 `t1_suihuo_effective_rank` 验未选族仍 0、1～6 阶叠髓火全阶高一阶（含 `rate_of` / `rate` / `raw_rate_of` / `human_rate_of` / `demon_base_rate_of` / `demon_blood_rate_of`）、7 阶封顶 7 阶、`LINKS_ENABLED=false` / `TIANQI_3D=false` / 非髓火支归原阶，并在 `t6_xiyou_zero_change` 补西游档写有境 2＋髓火仍返原阶断言（20/20）。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_brand_realm.gd`：新增 `t716.suihuo_effective_rank` 验 `XRace.effective_rank` 与 `XTianqiBrandRealm.race_rank_via_xrace` 在 3 阶叠髓火得 4、7 阶封顶 7、关 `LINKS_ENABLED` 退回 3（85/85）。

## 交接板

- 下一步：无。
- 用户试玩说明：天启篇角色达到铸骨境并选择「髓火」分支后，种族祝福按高一阶生效（满七阶封顶七阶）；西游原版存档无变化。
- 需要用户决定：无。

## 进度账

- T013 3D×3B 种族有效阶位接境支髓火（T677 合并遗留）：0% → 100%，`XRace.effective_rank` 接通 `XTianqiBrandRealm.race_rank_bonus(a)`，两专项与云端选测 181 场景全通过。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XRace.effective_rank` | 调用方 20 处＋动态调用 1 处（`git grep -nE '[^[:alnum:]_]effective_rank[[:space:]]*\(' -- '*.gd'` 去掉定义 1 处和注释 3 处共 20 处，另含 `tianqi_brand_realm.gd:434` 动态 `call("effective_rank", a)` 1 处） | 调用方 21 处逐处结论：`core/race.gd:135`（`XRace.rate`）1 处与 `core/race_battle.gd:49,57,68,76,82,435`（`rate_of`、`raw_rate_of`、`human_rate_of`、`demon_base_rate_of`、`demon_blood_rate_of`、`limit_loss`）6 处按设计在天启篇选髓火时统一升一阶并封顶 7 阶，`XRaceBattle.param` 及 `XTianqiGrowth.unrace` 自动一致，西游档及回退关闭恒返原阶；`core/tianqi_brand_realm.gd:434`（`race_rank_via_xrace`）1 处按设计转发含髓火的有效阶位；`tests/xiyou_t677_race_3d.gd`（10 处）与 `tests/xiyou_tianqi_brand_realm.gd`（3 处）共 13 处测试调用均已验通。 |

## 验证结果

- **本机单跑（`--headless --audio-driver Dummy`，临时 HOME，跑前 `ps` 确认整机 Godot ≤ 2 个）**：
  - `xiyou_t677_race_3d.tscn`：`20/20`（EXIT 0）
  - `xiyou_tianqi_brand_realm.tscn`：`85/85`（EXIT 0）
- **静态与工具回归**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1343 个 `.gd`，0 个问题（EXIT 0）
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：24 项全部通过（EXIT 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：100 个脚本，1020 个函数都有（EXIT 0）
- **云端选测（快车道）**：
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47508908948
  - 提交：`93e851d7c0`（`ci/luiluu/t716`，基准 `f648736fc5d9071c4ee608b68f21a8120c97306b`），181 个场景、16 片，最长一片 11.3 分钟，全部通过。
- **截图**：无（本单仅补 1 行战斗数值接线与回归断言，无画面改动）。

## 本分支提交

- `93e851d7c` T716 种族有效阶位接境支髓火加成（T677 合并遗留）
