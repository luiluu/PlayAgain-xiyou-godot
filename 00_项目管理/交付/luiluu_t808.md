# 交付：luiluu/t808

- 车道／工作者：T808 圣诞三项小改／小A（Gemini 4 Neon High）
- 状态：可合并
- 底座：`batch/xmas-1216a`（`c708075a2`）；只改西游档的圣诞相关代码，天启篇零改动
- 查重：`git log github/batch/xmas-1216a --oneline | grep -iE 'T808|GM.*圣诞|拒收'` 无 T808、GM 圣诞日期或红袜拒收相关提交

## 变更记录草稿

## 2026-12-16 【小A·未经审查】T808 圣诞三项调整：GM 圣诞活动日期开关、红袜子禁作吸取材料、平安夜扩展至持续伤害致死（dev.待定）

- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/test_mode.gd`、`modes/xiyou/ui/test_mode_scene.gd`、`modes/xiyou/core/xmas.gd`、`modes/xiyou/core/xmas_clock.gd`：
  - **GM 工具「圣诞活动日期」开关**：仅在本机测试模式解锁并开启、且当前为西游存档时于设置 → GM 工具显示并生效（天启篇不显示且 API 拒切）。
  - 7 档预设全部由 `XXmas` 阶段常量（`START`、`SANTA_START`、`SOCK_WINDOW_START`、`END_DATE`、`GRACE_DAYS`）派生：真实时间（默认）、12-20（树出现）、12-24 白天（圣诞老人到、商店开）、12-24 23:40（红袜子窗口内）、12-26（活动中）、1-3 之后（残树、只兑换）、1-6 之后（全部结束）。
  - 经由 `XXmas.NOW_OVERRIDE` 注入（`XXmas.now_dict()` 在无外部注入时自动同步），选择写入与 `test_mode_state` 同目录的 `user://modes/xiyou/test_mode_state_xmas_date`（不进存档、不进 Git、命中 `.gitignore` 与 `export_presets.cfg` 的 `*test_mode_state*` 不进导出包）；测试模式一关（`set_enabled(false)`）即清除自身注入恢复真实时间。
  - `XXmasClock._process`／`tick_now` 感知 `NOW_OVERRIDE` 变化（含切回真实时间）与忙态跨段并挂 `_pending_lobby_refresh`，关菜单回到大厅空闲首帧即按 `refresh_xmas_lobby()` 重折大厅；红袜子账本按 `save_identity(s)`（`orb_seed`＋固定槽位）严格按档隔离，确认不会串写到其他存档。
- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/affix_absorb.gd`：
  - **红袜子不可作为别的专武的吸取材料**：新增 `_stocking_material_blocked(e)`（直接看 `XXmas.is_stocking(real(e))`，不受 `STOCKING` 回退开关影响），`materials()` 过滤排除，`absorb()` 拒收并提示「此物不可作为材料。」，不扣材料、不改目标专武；红袜子自身吸取其他装备的规则不变。
- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_stocking_battle.gd`、`modes/xiyou/core/resource_context.gd`、`modes/xiyou/core/rift_alien.gd`、`modes/xiyou/core/alien_battle.gd`：
  - **平安夜扩展至持续伤害致死**：统一挂在 `XResourceContext._set_resource`（与 `XTianqiGojoTrial.final_loss`／`XFleeSpirit.final_loss` 同层，在护盾账本、Boss 输出缩放、原生护盾吸收之后调用 `XXmasStockingBattle.final_loss`，并在 `_gain`／`set_resource` 收尾调 `after_guard`；`after_guard` 改用独立 `lg._new_lifecycle_resources()`，不覆写外层伤害结果槽与 `boss_output` 栈），一次性覆盖全部 41 个 `YEP_X_ExtDoT` 持续伤害（`XExtDot.tick`：中毒／出血／火海等）与全部 25 个 `XStateEffects` `regenerate`／`turn_end` 脚本持续伤害（叠毒等），同时在两处绕过 `XResourceContext` 直写 HP 的西游持续伤害（`XRiftAlien.end_turn` 漩涡毒腺中毒、`XAlienBattle._lose_hp` 异化腐蚀）复用同一 `lethal_guard`／`after_guard`。
  - 留 1 点生命、全队存活队员回复 50% 最大生命、每场战斗全队仍仅一次、穿戴者 99 级起被挡者下回合必定先手（`turn_end` 中 `first[saved] = turn + 1 > turn` 保留至下回合，次末正常摘除）；护盾足量吸收不耗次数；机制即死（挂满树 `XXmasTreeBattle.all_hung`、直接附加死亡状态 1、丧钟即死等）不走上述扣血入口，照旧不挡。
- 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xmas_t808.gd`／`.tscn`（70/70）。
- 玩家可见：西游档专武吸取特效拒收「圣诞老人的红袜子」作为材料（提示「此物不可作为材料。」）；「平安夜」现在也会挡下中毒、灼烧、流血等持续伤害造成的致死（每场仍仅一次、机制即死照旧不挡）。

## 平安夜持续伤害挂点说明

- **统一主挂点**：`modes/xiyou/core/resource_context.gd`
  - `XResourceContext._set_resource`：在 `boss_output.loss_value`、`b.absorb_shield` 之后，与 `XTianqiGojoTrial.final_loss`、`XFleeSpirit.final_loss` 同层调用 `XXmasStockingBattle.final_loss(null, b, old - value, not preview and in_battle)`；
  - `XResourceContext._gain` 与 `XResourceContext.set_resource` 末尾：在 `resource == "hp" and not preview and in_battle` 时调用 `XXmasStockingBattle.after_guard()`；
  - `XXmasStockingBattle` 通过 `battle_setup`／`end_battle` 维护战斗弱引用 `_logic_ref`（同 `XTianqiGojoTrial`／`XAlienBattle` 等既有模式），且 `after_guard` 使用独立的 `_new_lifecycle_resources()` 避免覆写外层 `XExtDot`／`XStateEffects`／`_execute_hp_damage` 的结果槽。
  - 该单一入口自动覆盖全部 `YEP_X_ExtDoT`（`XExtDot.tick`，41 个持续伤害状态）与全部 `XStateEffects` `regenerate`／`turn_end` 脚本扣血（25 个叠毒等状态），无需逐个效果打补丁，也不必修改 `battle_logic.gd`。
- **绕过资源上下文的两处西游持续伤害补齐**：
  - `modes/xiyou/core/rift_alien.gd` `end_turn`（漩涡毒腺中毒扣血行，不动下方丧钟即死 `a.hp = 0.0`）
  - `modes/xiyou/core/alien_battle.gd` `_lose_hp`（异化腐蚀等直接扣血行）
- **机制即死不走上述入口**：挂满树机制败北（`XXmasTreeBattle.all_hung`）、直接 `add_state(1)`、丧钟即死均不触发平安夜、不消耗次数。

## 新增玩家／GM 可见文字清单（待小A 文字审）

| 文件 | 位置／用途 | 现文 | 可见范围 |
| --- | --- | --- | --- |
| `modes/xiyou/core/affix_absorb.gd` | 专武吸取拒收红袜子材料 | `此物不可作为材料。` | 西游档玩家可见 |
| `modes/xiyou/ui/test_mode_scene.gd` | GM 工具小节标题 | `圣诞活动日期` | 仅本机测试模式解锁并开启时可见 |
| `modes/xiyou/core/test_mode.gd` | GM 工具下拉选项 1 | `真实时间（默认）` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 工具下拉选项 2 | `12-20（树出现）` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 工具下拉选项 3 | `12-24 白天（圣诞老人到、商店开）` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 工具下拉选项 4 | `12-24 23:40（红袜子窗口内）` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 工具下拉选项 5 | `12-26（活动中）` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 工具下拉选项 6 | `1-3 之后（残树、只兑换）` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 工具下拉选项 7 | `1-6 之后（全部结束）` | 同上 |
| `modes/xiyou/ui/test_mode_scene.gd` | GM 工具当前日期说明（真实时间） | `当前：真实时间（关闭测试模式自动恢复）` | 同上 |
| `modes/xiyou/ui/test_mode_scene.gd` | GM 工具当前日期说明（模拟时间） | `当前：%s（%s，关闭测试模式自动恢复）` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 切换成功（恢复真实时间） | `圣诞活动日期已恢复为真实时间。` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 切换成功（模拟时间） | `圣诞活动日期已切换为：%s（%s）。` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 切换拒绝（非西游档） | `仅西游存档可切换圣诞活动日期。` | 同上 |
| `modes/xiyou/core/test_mode.gd` | GM 切换拒绝（非法键） | `请选择有效的圣诞活动日期。` | 同上 |

## 交接板

- 下一步：上述新增文字交小A 文字审；合入 `batch/xmas-1216a`。
- 用户试玩说明：本机解锁并开启测试模式后，可在设置 → GM 工具中切换圣诞活动各阶段日期并实时刷新大厅（关闭测试模式即恢复真实时间）；红袜子不可被其他专武当作吸取材料；平安夜现同时挡直接受击与持续伤害致死。
- 需要用户决定：无。

## 进度账

- 圣诞活动（西游档，天启篇零影响）：T808 三项补丁与专项测试全部完成并通过本机验收。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTestMode.set_enabled` | 4 处（`git grep -nE '[^[:alnum:]_]set_enabled[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 调用方 4 处逐处结论：仅 `options_scene.gd` 开关测试模式处与本类内部；尾部追加 `sync_xmas_date()`，未解锁／未设过日期时零副作用，关闭时立即清除自身注入的 `XXmas.NOW_OVERRIDE`。 |
| `XXmas.now_dict` | 4 处（`git grep -nE '[^[:alnum:]_]now_dict[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 调用方 4 处逐处结论：仅 `xmas.gd` 内部 `today()`／`now_unix()`；仅在 `NOW_OVERRIDE == "" and TODAY_OVERRIDE == ""` 时调 `XTestMode.sync_xmas_date()`，非西游档与外部注入均不走此处。 |
| `XAffixAbsorb.materials`／`absorb` | 16 处／7 处（`git grep -nE '[^[:alnum:]_](materials\|absorb)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`，其中 `XAffixAbsorb` 调用各 1 处在 `merchant29_page.gd`） | 调用方逐处结论：仅新增 `_stocking_material_blocked(e)` 拦截红袜子当材料；专武吸取其他材料与红袜子吸取其他装备路径均不变（`xiyou_affix_absorb` 82/82、`xiyou_xmas_absorb` 66/66）。 |
| `XResourceContext._set_resource`／`_gain`／`set_resource` | 3 处／7 处／6 处（`git grep -nE '[^[:alnum:]_](_set_resource\|_gain\|set_resource)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 调用方逐处结论：仅在 `resource == "hp"`、非预览、战斗中且存在西游档出战红袜穿戴者时触发 `XXmasStockingBattle.final_loss`／`after_guard`；其余情况 O(1) 返回原值、不建 meta、不触随机流（`xiyou_determinism` 372/372、`xiyou_dot` 2259/2259、`xiyou_battle_state_batch` 54/54）。 |
| `XXmasStockingBattle.lethal_guard`／`after_guard` | 5 处／6 处（`git grep -nE '[^[:alnum:]_](lethal_guard\|after_guard)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 调用方逐处结论：`battle_logic.gd`、`resource_context.gd`、`rift_alien.gd`、`alien_battle.gd` 与本类内部；新增默认参数 `live := true`／`logic = null`，完全向后兼容原调用签名，`after_guard` 改用独立资源上下文不污染外层伤害槽。 |
| `XRiftAlien.end_turn`／`XAlienBattle._lose_hp` | 1 处（`battle_logic.gd:1972`）／2 处（`alien_battle.gd:420,556`） | 调用方逐处结论：毒腺中毒与异化腐蚀／镜骸反噬在扣血前经 `lethal_guard`、记录 `lost` 后调 `after_guard`，无红袜时恒返回原值；丧钟即死行（`rift_alien.gd:500`）未动。 |

## 验证

没跑云端：派单明确要求「本机跑，Godot 同时最多 2 个，不跑云端」。

### 本机验证

- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1478 个 `.gd`，0 个问题，通过。
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：117 个脚本，1285 个函数全部通过。
- `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：25/25 全部通过（200 秒）。
- 本机专项（`并行测试.py --jobs 2`，全部 `--audio-driver Dummy`，0 失败、0 偶发）：
  - 全部 11 项圣诞专项：`xiyou_xmas_absorb` 66/66、`xiyou_xmas_achievements` 81/81、`xiyou_xmas_art` 26/26、`xiyou_xmas_core` 59/59、`xiyou_xmas_gear` 76/76、`xiyou_xmas_gear_battle` 65/65、`xiyou_xmas_lobby` 153/153、`xiyou_xmas_mount_battle` 90/90、`xiyou_xmas_rewards` 86/86、`xiyou_xmas_t808`（新）70/70、`xiyou_xmas_trial` 72/72。
  - 必跑与回归专项：`xiyou_lobby_stage4_transform` 95/95、`xiyou_battle_state_batch` 54/54、`xiyou_determinism` 372/372、`xiyou_test_mode` 83/83、`xiyou_affix_absorb` 82/82、`xiyou_dot` 2259/2259。
- 本机选测：`CHECK_JOBS=2 03_再刷重制_Godot/07_开发环境/检查.sh --affected c708075a2`：
  - 选中 160 个 Godot 场景全部通过（0 失败、0 偶发），非 Godot 守卫（文档与登记、回退开关覆盖、探针登记、天启篇存档字段登记、随机守卫、MV 文件守卫 16/16、界面参照服务守卫 12/12、导出包排除检查、发行空壳 check、切场景后调用扫描 0 处）全部通过。

## 截图

- 不涉及（仅 GM 内部工具加下拉项与逻辑改动，无玩家新界面布局或美术改动）。

## 本分支提交

- 见本分支最新提交（`luiluu/t808` 相对 `batch/xmas-1216a` `c708075a2`）。
