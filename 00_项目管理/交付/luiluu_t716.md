# 交付：luiluu/t716

- 车道／工作者：T716 种族档接境支种族加成（T677 合并遗留；返修 R1）（小A，Gemini 4 Neon＋high，职级 P8）
- 状态：可合并
- 依据：总装 12-05 合并 T677（dev.1023）回报遗留项（T676 已先合，`XRace.effective_rank` 接 `XTianqiBrandRealm.race_rank_bonus(a)` 一行未写）；小o 核 R1（P2-1 `race.gd:42` 显式档未透传给髓火查询、P2-2 `race_menu.gd:93` 界面当前加成与下一阶预览按存档阶位查表）；公共规矩 v1.8＋附则 A。

## 变更记录草稿

### 2026-12-05 【小A·T716·未经审查】种族有效阶位接境支髓火加成与界面按生效阶位显示（dev.待定）
- 玩家可见：天启篇选定「铸骨·髓火」分支后，种族祝福按高一阶生效（满七阶封顶七阶），种族祝福菜单的当前加成、下一阶预览、角色页与换族／进阶确认同步按生效阶位显示；西游原版存档零改动。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/race.gd`：`XRace.effective_rank` 接入 `XTianqiBrandRealm.race_rank_bonus(a, st)`，新增 `XRace.effective_rank_for(a, rank, s = null)` 供菜单／预览按指定存档阶位叠算髓火并封顶 7 阶，`XRace.effects(r, rank, s = null)` 支持显式档 `s`；未选族仍返回 0，西游档与 `XRaceBattle.TIANQI_3D=false` 恒返原阶位。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_brand_realm.gd`：`active_branch`、`has_branch`、`branch_effect`、`race_rank_bonus`、`race_effective_rank`、`race_rank_via_xrace` 新增可选显式档参数 `s = null` 并向下透传给 `links_on(s)`／`on(s)`／`XRace.effective_rank(a, s)`，不再在显式传档时回读 `XState.current`。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/race_menu.gd`：`member_card`（当前加成与下一阶预览）、`actor_page`、`_actor_row`（进阶确认）、`race_page` 与 `_race_confirm`（换族预览／确认）全部改按生效阶位（`XRace.effective_rank`／`XRace.effective_rank_for`）并传入 `s()` 查表显示；西游档零改动。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t677_race_3d.gd`：新增 `t1_suihuo_effective_rank`、`t1_suihuo_explicit_state`（P2-1 小o 探针：显式传天启三阶＋髓火、当前为西游档得 4 阶／8%，及反向校验）、`t5_race_menu_suihuo_effective_rank`（P2-2 小o 探针：神族三阶＋髓火在 `member_card` 显示 +8%／下一阶 +10%，及 `actor_page`／进阶确认／换族确认／6 阶封顶 7 阶／关开关回退／西游档零改动），并在 `t6_xiyou_zero_change` 补西游档髓火零改动断言（22/22）。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_brand_realm.gd`：新增 `t716.suihuo_effective_rank` 与 `t716.suihuo_explicit_state`（P2-1 小o 探针：当前为西游档时显式传天启三阶＋髓火，验 `race_rank_bonus`／`race_effective_rank`／`race_rank_via_xrace`／`XRace.effective_rank`／`XRace.rate` 全得 4 阶与 8%）（86/86）。

## 交接板

- 下一步：无。
- 用户试玩说明：天启篇角色达到铸骨境并选择「髓火」分支后，种族祝福按高一阶生效（满七阶封顶七阶），种族祝福界面当前加成与下一阶预览同步显示实际生效数值；西游原版存档无变化。
- 需要用户决定：无。

## 进度账

- T013 3D×3B 种族有效阶位接境支髓火（T677 合并遗留，含 R1 返修）：0% → 100%，`XRace.effective_rank`／`effective_rank_for`、`XTianqiBrandRealm` 髓火显式档透传与 `XRaceMenu` 生效阶位显示均已接通，本机四项专项与云端选测全通过。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XRace.effective_rank` | 调用方 25 处＋动态调用 1 处（`git grep -nE '[^[:alnum:]_]effective_rank[[:space:]]*\(' -- '*.gd'` 去掉定义 1 处和注释 3 处共 25 处，另含 `tianqi_brand_realm.gd:434` 动态 `call("effective_rank", a, s)` 1 处） | 调用方 26 处逐处结论：`core/race.gd:143`（`XRace.rate`）1 处、`core/race_battle.gd:49,57,68,76,82,435` 6 处、`ui/race_menu.gd:93,210`（`member_card`、`actor_page`）2 处与 `core/tianqi_brand_realm.gd:434`（`race_rank_via_xrace`）1 处均按设计走含髓火的有效阶位并封顶 7 阶，西游档及回退关闭恒返原阶；`tests/xiyou_t677_race_3d.gd`（12 处）与 `tests/xiyou_tianqi_brand_realm.gd`（4 处）共 16 处测试调用均已验通。 |
| `XRace.effective_rank_for` | 调用方 5 处（`git grep -nE '[^[:alnum:]_]effective_rank_for[[:space:]]*\(' -- '*.gd'` 去掉定义 1 处共 5 处） | 新增入口：`core/race.gd:51`（`effective_rank`）1 处与 `ui/race_menu.gd:97,180,187,226`（下一阶预览、换族页、换族确认、进阶确认）4 处，按显式存档 `s` 叠算髓火并封顶 7 阶，西游档与回退开关关着恒返夹紧后的原阶位。 |
| `XRace.effects` | 调用方 26 处（`git grep -nE 'XRace\.effects[[:space:]]*\(' -- '*.gd'` 共 26 处） | 仅新增默认参数 `s: XState = null`，原 2 参调用完全兼容；`ui/race_menu.gd` 7 处（94,99,108,163,188,210,228）全部传入 `s()` 且改按生效阶位查表；`tests/xiyou_t677_race_3d.gd` 18 处与 `tests/xiyou_ui_skin_card_k.gd:425` 1 处均已验通。 |
| `XTianqiBrandRealm.active_branch`／`has_branch`／`branch_effect` | 调用方 `active_branch` 2 处、`has_branch` 0 处、`branch_effect` 21 处（`git grep -nE '[^[:alnum:]_](active_branch\|has_branch\|branch_effect)[[:space:]]*\(' -- '*.gd'` 去掉定义 3 处） | 均仅追加默认参数 `s = null` 并向下透传至 `links_on(s)`，现有 2 参调用默认回读 `XState.current` 行为不变；髓火入口 `race_rank_bonus`／`race_effective_rank` 显式透传 `s` 后不再误读 `XState.current`。 |
| `XTianqiBrandRealm.race_rank_bonus`／`race_effective_rank`／`race_rank_via_xrace` | 调用方 `race_rank_bonus` 7 处、`race_effective_rank` 5 处、`race_rank_via_xrace` 8 处（`git grep -nE '[^[:alnum:]_](race_rank_bonus\|race_effective_rank\|race_rank_via_xrace)[[:space:]]*\(' -- '*.gd'` 去掉定义 3 处和注释 3 处） | 均仅追加默认参数 `s = null` 并透传至 `links_on(s)`／`on(s)`／`branch_effect(..., s)`／`XRace.effective_rank(a, s)`；`core/race.gd:35` 传显式 `st` 消除显式档与 `XState.current` 错位；其余测试调用均已验通。 |

## 验证结果

- **本机单跑（`--headless --audio-driver Dummy`，临时 HOME，每次跑前 `ps` 确认整机 Godot 进程数 = 2 ≤ 4）**：
  - `xiyou_t677_race_3d.tscn`：`22/22`（EXIT 0）
  - `xiyou_tianqi_brand_realm.tscn`：`86/86`（EXIT 0）
  - `xiyou_race_menu.tscn`：`66/66`（EXIT 0）
  - `xiyou_ui_skin_card_k.tscn`：`97/97`（EXIT 0）
- **静态与工具回归**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1343 个 `.gd`，0 个问题（EXIT 0）
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：24 项全部通过（EXIT 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：100 个脚本，1020 个函数都有（EXIT 0）
- **云端选测（快车道，`gh run watch 47524807831 -R luiluu/PlayAgain-xiyou-godot --exit-status` 前台等到跑完）**：
  - R1 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47524807831
  - R1 提交：`41471f390c`（`ci/luiluu/t716`，基准 `6df441c3f15d71a91212629dd2ca1464c96d2f54`），24 个场景、2 片，最长一片 5.6 分钟，全部通过（前序提交 `93e851d7c0` 已过 181 场景全选测 run `47508908948`）。
- **截图**：无（本单为数值显式档透传与菜单数值查表口径修正，未改画面版式与文案模板）。

## 本分支提交

- `93e851d7c` T716 种族有效阶位接境支髓火加成（T677 合并遗留）
- `6df441c3f` T716 交付单入仓：记录有效阶位接髓火与云端选测 47508908948 通过结果
- `41471f390` T716 返修 R1：髓火显式档透传与种族菜单按生效阶位显示
