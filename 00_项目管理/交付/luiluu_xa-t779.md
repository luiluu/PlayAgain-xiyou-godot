# 交付：luiluu/xa-t779

- 车道／工作者：T779（西游档徐凤年专武吸取消失）／小A（Gemini 4 Neon + high，P8）
- 状态：可合并
- 依据：Kyo 12-09「西游档徐凤年的专武吸取怎么没有了」；进 0.05.02；只改西游档、天启篇零变化；公共规矩 v1.8。

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T779 修复西游档老档徐凤年「专武·特效吸取」缺失并修复跨档读档 absorb_owners 缓存失效（dev.待定）

- 玩家可见：西游档老存档读档后，徐凤年（及其他已解放开放专武角色如利姆露）会自动补齐「专武·特效吸取」技能，技能页「其他」栏可正常打开并选择绣冬／天外天·{绣冬·春雷}合一，已吸取的专武特效完整保留。
- **根因定位**：
  1. **主因（引入提交 `fdde72b1b`，2026-11-06；在 T411 `683a51ed3` / `295217248` 2026-11-23 解放徐凤年后暴露）**：原版冻结源 `js/codex/runtime/installIntegratedV029Runtime.js` 有两处教技能 10455「专武·特效吸取」——第 89 行 `Game_Actor.setup` 与第 80／87 行 `DataManager.extractSaveContents` → `U.sync()`（读档遍历已建角色给缺失的开放专武所属角色补学 10455）。提交 `fdde72b1b` 只移植了 `actor.gd:41-42` 的 `setup` 与 `actor.gd:710-711` 的 `skills()` 过滤，漏移了读档 `U.sync()`；而 `xstate.gd` 的 `from_dict` 在 `setup` 之后立刻用 `row.skills` 覆盖 `skill_ids`。西游档开局选难度、全员学技等事件会提前建出全表角色（含当时尚未解放、在禁用名单中的 152 徐凤年与 166 利姆露）并落盘，T411 解放徐凤年后老西游档读档／招募不会重新走 `setup`、读档也不补学，导致徐凤年持有 W76 绣冬或 W94 合一时技能页「其他」下永远缺少 10455。
  2. **连带缓存缺陷（引入提交 `fdde72b1b`，在 T708 `f4ec83338` 2026-12-08 引入按档位门控的 `_rimuru_mode_open` 后暴露）**：`XActor.absorb_owners` 原先只按 `XDB.table("Weapons")` 数组引用缓存，且向 `XImportedBalance.is_disabled_actor` 不传目标档位。天启篇切读西游档时，`from_dict` 在 `_become_current(s)` 之前就触发 `setup` → `absorb_owners(0)`，此时 `XState.current` 仍是旧天启档，缓存误判禁用（如 166 利姆露 W93 变空），且切回西游档后不再重建缓存。
- **修复改动（仅西游档生效，天启篇零变化）**：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/affix_absorb.gd`：新增 `SYNC_ON_LOAD := true`（可回退开关）、`sync_actor(a, s)` 与 `after_load(s)`；当且仅当非天启篇（`not XTianqi.active(s)`）且开关开启时，给 `is_absorb_actor(a.actor_id)` 且缺失 10455 的角色补学 10455 并刷新被动。天启篇直接返回 `false`/`0`。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xstate.gd`：`from_dict` 末尾（`_become_current(s)` 之后）调用 `XAffixAbsorb.after_load(s)`；`add_actor` 在西游档角色首次入队时调用 `XAffixAbsorb.sync_actor(actor(id), self)`。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/actor.gd`：`absorb_owners` 缓存键并入当前目标档位 `XTextFix.tq_on()`、四个解放开关（`RELEASE_CANGLONG`、`RELEASE_XUFENG`、`RELEASE_RIMURU`、`RIMURU_TIANQI`）与 `probe_enabled`，并向 `is_disabled_actor(aid, null, tq)` 显式传递 `tq`；命中缓存零分配。
- **专项回归**：
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_affix_absorb.gd` 扩至 70/70：覆盖 T411 前老西游档徐凤年（152）与利姆露（166）读档补学 10455、禁用角色（161 胡桃）不误学、未持专武仍隐藏 10455、持有 W76 绣冬／W94 合一时技能页「其他」可见可用并打开吸取页选到两把专武、W76 已吸取特效经存读档往返＋`XXufeng.after_load` 完整保留并可继续吸取第二槽、其他专武角色（122 狂刀、163 拳一）不受影响、天启篇零变化、天启篇→西游档跨档读档不污染 `absorb_owners` 缓存，以及 `SYNC_ON_LOAD = false` 回退支。
- **验证**：
  - 本机专项（`--headless --audio-driver Dummy`、临时 `HOME`、`XIYOU_TEST_MODE=0`，单进程顺序跑完）：
    - `tests/xiyou_affix_absorb.tscn`：70/70 通过
    - `tests/xiyou_t777_worn_first.tscn`（变基到含 T777 的 `main` 后复测）：47/47 通过
    - `tests/xiyou_t574_lag.tscn`：44/44 通过
    - `tests/xiyou_xufeng_release.tscn`：28/28 通过
    - `tests/xiyou_xufeng_t585.tscn`：29/29 通过
    - `tests/xiyou_tianqi_xufeng.tscn`：31/31 通过
    - `tests/xiyou_rimuru_rework.tscn -- --no-bench`：124/124 通过
    - `tests/xiyou_xufeng_rework.tscn`：66/66 通过
    - `tests/xiyou_determinism.tscn`：372/372 通过
  - `语法检查.py`：通过（1386 个 `.gd`，0 个问题）
  - `发行空壳.py check`：通过（退出码 0，102 个脚本，1087 个函数都有）
  - `工具回归.py`：25/25 项全部通过（205 秒）
  - 云端选测（提交 `15e101cfa`，分支 `ci/luiluu/xa-t779`，基准 `cb254c2ccec3f3ec342cddb7b141270a58e6de6d`）：870 个场景、16 片（19/19 作业）全部通过，最长一片 20.6 分钟，运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48254849931
- **前后对比截图（均已入仓）**：
  - 改前（老西游档徐凤年持有 W76/W94，技能页「其他」栏空无 10455）：`00_项目管理/交付截图/luiluu_xa-t779/01_before_old_save_skill_page.png`
  - 改后（老西游档读档自愈，技能页「其他」栏显示「专武·特效吸取」及说明卡）：`00_项目管理/交付截图/luiluu_xa-t779/02_after_old_save_skill_page.png`
  - 改后（点开「专武·特效吸取」页，列出 W94 合一与已保留 1 条特效的 W76 绣冬）：`00_项目管理/交付截图/luiluu_xa-t779/03_after_absorb_targets.png`

## 返修 R1（小o 换家核查 P2×2＋P3×1；代码由小A 改、cc 接手核实与验证）

- **P2-1 补学后技能表顺序：原版本来就排序，保持现状。** 证据（冻结源 `v0.62.12/app.nw/js/`）：
  - `rpg_οbjects.js:4105-4112` `Game_Actor.prototype.learnSkill`：未学时 `this._skills.push(skillId); this._skills.sort(function (a, b) { return a - b; });`
  - 实际生效的 `plugins/YEP_CoreEngine.js:1578-1585` 覆盖版同样 push 后升序排序；其余包装（`YEP_AutoPassiveStates.js:591`、`dsPassiveSkill.js:422`、`installLiuyingRuntime.js:723`、`installNativeTojiRuntime.js:163`、`installWeakChallengeRuntime.js:28`、`installStrongActorClassificationRuntime.js:47`、`installNativeEconomyRuntime.js:70` 等）都透传给原函数，没有改顺序。
  - 原版读档补学 `codex/runtime/installIntegratedV029Runtime.js:80` 调的就是 `a.learnSkill(U.absorb)`，`:87` 挂在 `extractSaveContents` 上，所以原版读档补学后整张技能表也会被排成升序。
  - 断言 `t779.r1.p2_1_mv_sort`：合成旧档徐凤年 `[6216, 8, 1]`（过 `XSave.valid_data`）补学后 `[1, 8, 6216, 10455]`，与原版排序规则一致；`t779.r1.p2_1_off_order`：开关关时保留 `[6216, 8, 1]`（同父提交）。
- **P2-2 缓存修复纳入总回退。** `XActor.absorb_owners` 在 `XAffixAbsorb.SYNC_ON_LOAD = false` 时走改前口径（只按 Weapons 表引用缓存、`is_disabled_actor(aid)` 不传档位，与父提交 `a3b10d632` 逐行同义）。两组父提交对照写成专项：`t779.r1.p2_2_fixed_off`（固定开关关：不补学、技能序不变）；`t779.r1.p2_2_warm_off`＋`t779.r1.p2_2_toggle_off_parent`（同进程先关徐凤年解放预热 W76 缓存→再开解放→新建西游档入队 152：W76 所属为空、152 未学 10455，与父提交一致）；开关开时同一序列 `t779.r1.p2_2_toggle_on_fixed` 得 `[152]`＋学会 10455。
- **P3 资格查询用目标档位。** `absorb_owners`／`is_absorb_actor` 加可选参数 `tq_override`（默认 null＝沿用当前档，原调用方不变）；`XAffixAbsorb.sync_actor` 有目标状态时传 `false`（天启篇已先行返回），不再读当前档 `tq_on()`。双状态反例 `t779.r1.p3_*`：西游状态建缺 10455 的利姆露→当前档切天启→对原西游状态 `add_actor(166)` 补学成功，且当前天启档 `absorb_owners(93)` 仍为空。
- **R1 验证**（12-09 新规矩：本机专项＋云端 --affected，不跑全量，复核过后再跑全量）：
  - `语法检查.py`：1386 个 .gd，0 个问题。
  - 本机专项（`并行测试.py --jobs 2`，12 个场景全部通过，183 秒）：`xiyou_affix_absorb` 82/82、`xiyou_t777_worn_first`、`xiyou_t574_lag`、`xiyou_xufeng_release`、`xiyou_xufeng_t585`、`xiyou_tianqi_xufeng`、`xiyou_rimuru_rework`、`xiyou_save_corrupt`、`xiyou_save_cold_load`、`xiyou_save_transfer`、`xiyou_tianqi_save`、`xiyou_test_env_isolate`。
  - 云端选测 `检查.sh --affected a3b10d632 --cloud`（提交 `bd5f6f645`，选测基准 `a18844e2f`，沿用本机 12 个，云端 527 个场景、16 片 19/19 作业全部通过）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48274971524
  - 未跑全量（按 12-09 新规矩，等小o 复核过后再跑）。

## 交接板

- 下一步：合并 `luiluu/xa-t779` 进 0.05.02 补丁并关闭 T779。
- 用户试玩说明：西游档老存档读档后，徐凤年等开放专武角色的「专武·特效吸取」会自动恢复显示并正常吸取，已有专武特效不丢失。
- 需要用户决定：无

## 进度账

- 西游档专武吸取回归修复（T779）：100%，根因定位到 `fdde72b1b` 漏移 `U.sync` 读档补学与 `absorb_owners` 跨档缓存失效，已修、补 28 条回归断言、入仓前后截图 3 张并通过本机专项与云端 870 场景选测。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XActor.absorb_owners` | 15 处调用（`git grep -nE '[^[:alnum:]_]absorb_owners[[:space:]]*\(' -- '*.gd'`，共 16 行含 1 处定义：`actor.gd:101,110,131,138`、`affix_absorb.gd:45`、`tests/xiyou_affix_absorb.gd:23,24,195,212,283,294,297`、`tests/xiyou_t574_lag.gd:120`） | 签名与返回结构不变；仅将档位 `XTextFix.tq_on()`、四个解放开关与 `probe_enabled` 并入缓存失效判定，避免天启篇切读西游档或切开关后缓存陈旧；命中缓存零分配，天启篇返回值完全一致，15 处调用方均安全受益。 |
| `XActor.is_absorb_actor`（R1 加可选参数 `tq_override`） | 2 处调用（`git grep -nE '[^[:alnum:]_]is_absorb_actor[[:space:]]*\(' -- '*.gd'`：`actor.gd:41`、`affix_absorb.gd:276`） | 默认 null 沿用当前档，`setup` 调用不变；`sync_actor` 传目标档位。`absorb_owners` 同样加默认 null 的 `tq_override`，其余 22 行调用不变。 |
| `XActor._absorb_cache_sig`（新增内部函数） | 1 处内部调用（`git grep -nE '[^[:alnum:]_]_absorb_cache_sig[[:space:]]*\(' -- '*.gd'`，共 2 行含 1 处定义：`actor.gd:70`） | 仅由 `XActor.absorb_owners` 计算 5 位整型缓存签名，纯只读无副作用。 |
| `XAffixAbsorb.SYNC_ON_LOAD`（新增回退开关） | 5 处引用（`git grep -nE 'SYNC_ON_LOAD' -- '*.gd'`：`affix_absorb.gd:19,259,274` 与 `tests/xiyou_affix_absorb.gd:190,215,218,302`） | 默认 `true`；设 `false` 回退到原仅 `setup` 学 10455，专项已覆盖真假两态。 |
| `XAffixAbsorb.sync_actor`（新增） | 2 处调用（`git grep -nE '[^[:alnum:]_]sync_actor[[:space:]]*\(' -- '*.gd'`，共 3 行含 1 处定义：`affix_absorb.gd:278`、`xstate.gd:408`） | 仅在西游档（`not XTianqi.active`）且 `SYNC_ON_LOAD=true` 时给缺失 10455 的开放专武所属角色补学并刷新被动，天启篇直接返回 `false`。 |
| `XAffixAbsorb.after_load`（新增） | 2 处调用（`git grep -nE 'XAffixAbsorb\.after_load' -- '*.gd'`：`xstate.gd:1197`、`tests/xiyou_affix_absorb.gd:293`） | 仅由 `XState.from_dict` 末尾调用，非天启篇遍历已建角色补学 10455，天启篇直接返回 0。 |
| `XState.add_actor` | 665 处调用（`git grep -nE '[^[:alnum:]_]add_actor[[:space:]]*\(' -- '*.gd'`，共 666 行含 1 处定义） | 仅在 `joining and party.has(id)` 且 `not XTianqi.active(self)` 时追加幂等 `XAffixAbsorb.sync_actor`（已有 10455 或非开放专武角色直接无操作），不改签名、不改入队条件、天启篇不执行，665 处调用方零破坏。 |
| `XState.from_dict` | 283 处调用（`git grep -nE '[^[:alnum:]_]from_dict[[:space:]]*\(' -- '*.gd'`，共 284 行含 1 处定义） | 仅在 `_become_current(s)` 之后追加 `XAffixAbsorb.after_load(s)`，西游档幂等补齐缺失 10455（对已学角色与非专武角色零写入），天启篇直接返回 0，283 处调用方及云端 870 场景零破坏。 |

## 本分支提交

- `15e101cfa` T779：西游档读档／入队补学 10455 专武·特效吸取并修 absorb_owners 跨档缓存失效（含回归测试与 3 张前后对比截图）
- `f05c5a1fe` T779 返修 R1（P2-1 原版排序证据与断言、P2-2 缓存修复纳入 SYNC_ON_LOAD 总回退＋两组父提交对照、P3 目标档位透传＋双状态反例）
