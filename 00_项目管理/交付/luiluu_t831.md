# 交付：luiluu/t831

- 车道／工作者：下个补丁三件小修（T831＋T828＋T829）／小A（ag，gemini-4-neon high）
- 状态：可合并

## 变更记录草稿

## 2026-12-17 【ag·小A·未经审查】下个补丁三件小修：掉落特效分档收口（T831）、装备候选列表列宽自适应（T828）、重复编号天衣防吞件与自然恢复（T829）（dev.待定）

- 玩家可见：稀有掉落特效最高档「绝世」收口为圣冬雪夜灵影、元素之王的赐福、嘶风逐日驹·洪荒、小天使·洪荒四件（白马·洪荒与星辰耀光·洪荒调至「神话」档，掉率零改动）；装备候选列表右侧差值与主属性改按实际内容动态留宽，四位数以上、大数与科学计数法在横屏／竖屏下均不再叠字或裁字；老存档里编号重复的云裳天衣读入后两件都会保住并恢复各自独立，卖出、存仓、穿脱、强化或进阶只会动选中的那一件，不再卖一件少两件。
- T831 掉落特效分档（D462，Kyo 12-17）：
  - 实读 `modes/xiyou/generated/db/Armors.json` 及代码表核对编号：`armor:8215`（圣冬雪夜灵影）、`armor:8013`（元素之王的赐福）、`armor:4486`（嘶风逐日驹·洪荒）、`armor:4484`（小天使·洪荒）、`armor:4483`（白马·洪荒）、`armor:4485`（星辰耀光·洪荒）。
  - `modes/xiyou/drop_fx_rules.json` 最高档（4）只留上述 4 件，`armor:4483` 与 `armor:4485` 降至 3 档；掉率一字未动。
  - 同步更新 `tests/xiyou_drop_fx.gd` 分档断言（增加 4 档精确白名单四件不变量与四件洪荒防具逐件核验，调整第 3／4 档测试样本），77/77 通过。
- T828 装备候选列表数字叠字修复：
  - `modes/xiyou/ui/skin/skin_equip_page.gd`：新增 `right2_width_for` 按当前候选列表实际差值字符串像素宽动态计算 `list.right2_w`（全空返 0 不白占宽，非空保底 `58.0` 并留出 `12.0` 像素列间距），`_sync_list` 与 `relayout` 同步刷新；`signed` 与 `candidate_row` 差值接入 `XXiyouNumber.integer`（启封档与西游档 `< 1e6` 逐字符不变，西游档大数自动支持科学计数法与中文单位）。
  - `modes/xiyou/ui/skin/skin_list.gd`：新增纯几何函数 `compute_right_columns` 统一测算 `right2`／`right` 占位与最小间隙，超长数字或窄屏／竖屏下优先回收多余留白、再同比微缩右列字号（最低 12／11 号），硬保不叠字、不裁字、左侧名字留出可读宽；同时引入 `right2_flexible`（默认 `false`，仅 `XSkinEquipPage` 置 `true`），确保队伍页／角色仓库等用空 `right2` 给自绘血蓝条留白的页面逐像素零改动。
  - 新增专项 `tests/xiyou_t828_equip_list_width`（18/18 像素几何断言通过）并产出修复前后实机对比截图 7 张（16:9 横屏、20:9 宽屏、西游科学计数法、720×1280 竖屏）。
- T829 重复 `_yunUid` 天衣卖一件少两件修复与老存档自然恢复（甲档）：
  - 根因：`XState.lose_gear` 调 `XYunshangOrders.lost` 记入账本并立即 `replay → remove_uid`，但 `remove_uid` 忽略记下的 `instanceId`，调 `find_uid(s, uid)` 删掉了同 `_yunUid` 的第一件；回到 `lose_gear` 时选中的第二件仍在背包，紧接着又被 `gear.remove_at` 删掉，造成「卖一件少两件」。
  - `modes/xiyou/core/yunshang_orders.gd`：
    - `remove_uid` 改为 `_find_remove_target`：优先按本次事务显式目标引用（`is_same`）命中，其次按记下的 `instanceId`（背包与身上均查，先匹配同 `_yunUid`，再兼容无 `_yunUid` 按底子补号）精准定位，仅找不到对应实例时才退回 `find_uid`。
    - `lost` 与 `advance` 写账本前若发现本档（身上／背包／方桌仓库）仍有另一件同 `_yunUid` 天衣，先为离档件分派独立新 `_yunUid` 再写 `remove`，既保证本次只动选中件，也防止账本记录在后续读旧档重放时误伤留下的另一件。
    - 新增 `dedup_uids` 在 `after_load`（包含无 `_yunProfile` 的档及有账本档 `replay` 之后）按「穿着优先 → 背包实例先后 → 方桌仓库」保留首件原 `_yunUid`，将其余重复件拆为全新独立 `_yunUid`（避开存档与账本已有编号）；两件都保住、不删不吞，且原样保留各自属性、词条、宝珠、强化与锁定。
    - 新增 `ensure_unique_uid`，在 `modes/xiyou/core/star_warehouse.gd` `withdraw_gear` 取出天衣（`on_star_withdraw` 补全词条之后、入包之前）检测若本档已有同 `_yunUid` 天衣则自动给刚取出的那件分派独立新 `_yunUid`（正常存取无冲突时原样保留原号）。
  - 新增专项 `tests/xiyou_t829_yunshang_dup_uid`（改前实测 49/69 复现必挂，改后 70/70 全绿），全程使用 `user://` 隔离测试目录（绝不碰玩家真实存档），覆盖西游与启封双档的星级仓库复现、卖第 1／2 件、穿 1 卖 1、方桌仓库（`WAREHOUSE_KEEP` 开／关）、穿脱、强化、进阶及多种老存档冷读恢复与幂等性。

## 交接板

- 下一步：请总装安排甲档换家核查（T829 涉及云裳账本与星级仓库取出）及乙档抽核（T831／T828），通过后合入下个补丁。
- 用户试玩说明：
  - 稀有掉落第 4 档「绝世」现在只保留圣冬雪夜灵影、元素之王的赐福、嘶风逐日驹·洪荒、小天使·洪荒四件，白马·洪荒与星辰耀光·洪荒为第 3 档「神话」，所有掉率无变化；
  - 装备页候选列表不再出现五位数以上或大数叠字／裁字；
  - 背包或老存档里若有重复编号的云裳天衣，读档后两件都保留并自然恢复成独立件，卖掉、存仓、穿脱、强化、进阶都只动选中的那一件。
- 需要用户决定：无（关于星级仓库跨档复制天衣的观察记在下方「已知更大复制问题」，本次按要求未收缴玩家已有物品也未封堵复制）。

## 进度账

- 下个补丁三件小修（T831／T828／T829）：0% → 100%，依据：三件独立提交、专项测试与 69 场景云端选测全绿、前后 7 张实机截图齐备。

## 已知更大复制问题（按派单要求仅记录、未顺手修改）

- **星级仓库跨档复制天衣（含进阶消耗复用）**：`XStarWarehouse.deposit_gear` 照原版写盘星级仓库后调 `s.lose_gear(rec, false)` 不记云裳账本，玩家将云裳天衣存入星级仓库后不存档直接读旧档再取出，即可凭空多出一件完整天衣（含高阶词条／强化／宝珠，且本次修复使其自然拆成独立编号防吞件后，还可重复用于云裳 3 件／9 件进阶消耗或直接出售换钱）。此属星级仓库「存放后不存档读旧档」同类跨档复制问题（`star_warehouse.gd` 第 11 行已有说明「照原版不防」），若后续决定针对天衣收紧，可另开专项评估是否比照红袜子／头顶接入账本离档凭条，本次绝不顺手改动、也不回收玩家已有物品。

## 可优化（流程／工具／效率）

- 建议：Mac 夜间熄屏时，依赖窗口 `await RenderingServer.frame_post_draw` 的实机截图脚本会无限挂起占槽；本轮改用 `SubViewport`（`UPDATE_ALWAYS`）＋ `RenderingServer.force_draw(false)` 在熄屏状态下数秒稳定出图，后续可推广到其他截图脚本并默认加进程组超时保护。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XYunshangOrders.remove_uid` | 调用方 1 处逐处结论（`git grep -nE '[^[:alnum:]_]remove_uid[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅 `yunshang_orders.gd:replay` 1 处调用；签名不变，改为 `_find_remove_target` 优先命中当前事务目标与 `instanceId`，旧记录 `instance == ""` 时退回 `find_uid`，既有 148/148 `xiyou_yunshang_gear_load` 全过 |
| `XYunshangOrders.after_load` | 调用方 2 处逐处结论（`git grep -n 'XYunshangOrders\.after_load' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | `core/xsave.gd:371` 与 `tests/xiyou_review20_fix.gd:29` 共 2 处；仅追加幂等 `dedup_uids(s)`（无重复时直接返 0 零改动），兼容无账本档与有账本档，不改写存档其他字段 |
| `XYunshangOrders.lost` | 调用方 1 处逐处结论（`git grep -n 'XYunshangOrders\.lost' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅 `core/xstate.gd:895`（`lose_gear`）1 处调用；单件无冲突时走完全相同事务与日志，仅在本档存在另一件同 `_yunUid` 兄弟件时为离档件换独立新号并绑定目标引用防误删 |
| `XYunshangOrders.advance` | 调用方 6 处逐处结论（`git grep -n 'XYunshangOrders\.advance(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 生产仅 `ui/actor_advanced.gd:463` 1 处，其余 5 处为测试（`xiyou_yunshang_shop`、`xiyou_yunshang_gear_load`、`xiyou_tianqi_yunshang_affix`、`xiyou_t829_yunshang_dup_uid`）；签名与返回值不变，仅在选中件与他件同号时拆号并绑定精确移除目标，458/458＋148/148＋146/146＋70/70 全过 |
| `XStarWarehouse.withdraw_gear` | 调用方 3 处生产＋40 处测试逐处结论（`git grep -n 'XStarWarehouse\.withdraw_gear(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 生产为 `ui/star_warehouse.gd:885/1587` 与 `core/star_warehouse.gd:894`（`withdraw_gear_batch`）；仅在 `on_star_withdraw` 之后追加 `XYunshangOrders.ensure_unique_uid(s, rec)`，非天衣或本档无同 `_yunUid` 时零改动，99/99 `xiyou_star_warehouse` 与 146/146 `xiyou_tianqi_yunshang_affix` 全过 |
| `XSkinEquipPage.signed`／`candidate_row`／`_sync_list`／`relayout` | 调用方 2 处测试＋内部调用逐处结论（`git grep -n 'XSkinEquipPage\.\(signed\|candidate_row\)' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 外部仅 `tests/xiyou_ui_skin_1c.gd:146,200`；启封档与西游档 `< 1e6` 输出逐字符不变，西游档大数自动走 `XXiyouNumber.integer`，`list.right2_w` 改按内容动态留宽，84/84 `xiyou_ui_skin_1c` 与 18/18 `xiyou_t828_equip_list_width` 全过 |
| `XSkinList._draw`／新增 `right2_flexible` | 列表绘制共 1 处（含全部 `XSkinList` 宿主页）逐处结论（`git grep -n 'right2_w' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/*.gd'` 共 14 处页面配置） | 新增 `right2_flexible` 默认 `false`，队伍／角色仓库／子页等空 `right2` 血蓝条占位（`right2 == ""`）严格保持 `right2_w` 不动，仅 `XSkinEquipPage` 置 `true`；云端 69 场景含全部 `xiyou_ui_skin*` 回归全绿 |

## 验证与证据

### 1. 本机专项与静态检查
- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1494 个 `.gd`，0 问题。
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：通过（119 个脚本，1315 个函数全齐）。
- `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：25/25 项全部通过（200 秒）。
- 本机专项（均经 `占槽.py`，最多 1 个 Godot）：
  - `xiyou_drop_fx`：77/77 通过（T831）
  - `xiyou_t828_equip_list_width`：18/18 通过（T828 无头像素几何断言）
  - `xiyou_ui_skin_1c`：84/84 通过
  - `xiyou_t829_yunshang_dup_uid`：改前复现 49/69 必挂（西游／启封均复现卖一件剩 0 件），改后 70/70 全绿
  - `xiyou_yunshang_gear_load`：148/148 通过
  - `xiyou_yunshang_shop`：458/458 通过
  - `xiyou_tianqi_yunshang_affix`：146/146 通过
  - `xiyou_star_warehouse`：99/99 通过

### 2. 云端选测（基准 `main` `aa4bc9a87`，受影响 69 个场景）
- 命令：`03_再刷重制_Godot/07_开发环境/检查.sh --affected main --cloud`（因本机 4 槽被两条量数车道占满，按协调指示改走云端选测）
- 结果：**69/69 场景全部通过**（13 片，最长一片 5.4 分钟；偶发重跑通过 1 项：`xiyou_ui_detail_d3.tscn`；文档与登记、天启篇存档字段登记、随机守卫、MV 文件守卫 16/16、界面参照服务守卫 12/12、导出排除、发行空壳、切场景后调用扫描 0 处均通过）
- 云端运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49972437970

### 3. T828 修复前后实机对比截图（均已提交进本分支并人工核眼确认）
- 修复前（可见 `▼35189`、`▼49956`、`▲135189`、`▲3470000`、`▲12450000` 明显盖住左侧主属性数字）：
  - `00_项目管理/归档/交付截图/luiluu_t831/t828_before_16x9.png`（1280×720 横屏）
  - `00_项目管理/归档/交付截图/luiluu_t831/t828_before_20x9.png`（1600×720 宽横屏）
  - `00_项目管理/归档/交付截图/luiluu_t831/t828_before_portrait.png`（720×1280 竖屏）
- 修复后（五位数、七／八位数、科学计数法 `+1.25×10⁷ ▲1.25×10⁷` 在横屏／宽屏／竖屏下均清晰分列、零叠字、零裁字）：
  - `00_项目管理/归档/交付截图/luiluu_t831/t828_after_16x9.png`（1280×720 横屏）
  - `00_项目管理/归档/交付截图/luiluu_t831/t828_after_20x9.png`（1600×720 宽横屏）
  - `00_项目管理/归档/交付截图/luiluu_t831/t828_after_sci_16x9.png`（1280×720 西游科学计数法）
  - `00_项目管理/归档/交付截图/luiluu_t831/t828_after_portrait.png`（720×1280 竖屏）

### 4. 未核项说明
- 按派单要求未合 `main`、未跑全量测试，未跑 `--oracle` 原版对照（未改动战斗公式与原版事件逻辑）。
- 未修改星级仓库跨档复制天衣漏洞本身（见上方「已知更大复制问题」）。

## 本分支提交

- `2d23e26e0` T831（D462）：稀有掉落特效 4 档收口至 4 件，白马与星辰耀光·洪荒降至 3 档
- `500302db3` T828：装备候选列表右两列按实际内容动态留宽并适配横竖屏与大数
- `3abb40dda` T829：修复重复 _yunUid 天衣卖一件少两件并让老存档自然恢复各自独立
- 交付单提交见 HEAD
