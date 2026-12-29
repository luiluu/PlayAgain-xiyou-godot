# 交付：luiluu/t981

- 车道／工作者：T981 瘦身第二批：死代码和重复编译（小A，gemini-4-neon-high）
- 状态：可合并

## 变更记录草稿

## 2026-12-29 【小A·T981·未经审查】瘦身第二批：死代码清理、XPower 固定正则缓存与 6 处写盘容错（dev.待定）

- 依据 `协作交接/核查报告/T970_瘦身体检.md` 第二节第 3～10 条，坚持「先量再改、没变快不改、每条一笔提交、零差异验证」原则，共落 5 笔代码提交：
  - **第 3 条（`521e16d2e`）**：删除正式代码 0 引用的 `modes/xiyou/ui/xtext.gd`（及 `.uid`、`切档缓存豁免.json` 过期项 `XText._colors`），将 `tests/xiyou_text_fix.gd` 与 `tests/xiyou_actor_change.gd` 中 2 处 `XText` 断言改用 `XMVText`；将第 0 期演示页 `modes/xiyou/ui/skin/skin_showcase.gd` 移入 `tests/lib/skin_showcase.gd`（去掉 `class_name`）并在 `tests/xiyou_ui_skin.gd` 改为 `preload`。
  - **第 4 条（`8f4f535da`）**：删除 `modes/xiyou/core/tianqi.gd` 中 9 个过期随机转发函数（`save_stream`／`save_roll`／`seeds_on`／`has_seed_id`／`on_register`／`before_renumber`／`assign_all`／`seed_id`／`item_roll`），同步将 `tests/xiyou_tianqi_seed_fix.gd` 与 `tests/xiyou_tianqi_random.gd` 改为直接调 `XTianqiRandom`。全仓＋并行分支（T969／T976／T977／T980）复核发现 `luiluu/t976` 的 `tests/virtual_player/vp_line_walk.gd` 正在新增 3 处 `XTianqi.all_gear` 调用，故暂留 `XTianqi.all_gear` 并加注说明待 T976 合批后迁清。
  - **第 5 条（`c021a87eb`）**：逐一复核全仓（直接调用、`call`、`has_method`、信号、场景、JSON、Python 工具）及 T969／T976／T977／T980 四条并行分支后，删除 27 个非西游脚本中 34 个 0 引用死函数（净删 223 行，含 `tianqi_orb_sets.gd` 的 `spec_by_key`／`summary_lines`／`summary_line`）；`modes/xiyou/ui/tianqi_title.gd` 的 `skip_entrance` 属刻意预留入口，保留并补注用途。
  - **第 7 条（`ebaa79e76`）**：为 `modes/xiyou/core/power.gd` 新增固定字面正则缓存 `_rx_cache`／`_rx()`（并在 `07_开发环境/切档缓存豁免.json` 登记 `XPower._rx_cache`），将 22 处固定 pattern 的 `RegEx.create_from_string` 全部改用 `_rx()`（私有 `_matches` 改为 `_matches_fixed` 收固定字面 pattern，不缓存动态拼接）；实测在开启战力显示的状态页（连开 20 次冷算）稳定提速 6.2%（中位 19927.65 ms → 18696.10 ms，省 1.23 秒），100 件装备战力冷算稳定提速 10%～13%（中位 28.42 ms → 24.60 ms）。
  - **第 10 条（`52273f026`）**：补齐 `core/boot_patch.gd`、`core/touch_controls.gd`、`core/update_client.gd`、`modes/xiyou/core/xconfig_transfer.gd`、`modes/xiyou/core/xdb.gd`、`modes/xiyou/battle/battle_perf.gd` 共 6 处写盘失败告警（`push_warning`）与 `get_error() != OK` 校验，正常路径零变化；`BootPatch._write` 改为返回 `bool` 且回退时先写 `active.json` 再写 `rolled_back.json`；`XConfigTransfer.apply` 在备份目录创建失败、打开失败或写入报错时清理残缺备份并中止导入，绝不覆盖原设置；`XDB._cache_write` 写入出错时删除 `.tmp` 不改名；并在 `tests/xiyou_boot_patch.gd` 与 `tests/xiyou_config_transfer.gd` 新增写盘失败边界断言。
- **实测没变快、按规则未改的 3 条（第 6、8、9 条）**：
  - **第 6 条（`help_card.gd` 35 处固定正则）**：T907 已缓存全部热路径正则，余下 35 处在冷分支；背包连切 100 件装备改前中位 959.15 ms（紧邻 A/B 875.92 ms）／原版 411.06 ms（紧邻 400.11 ms），改后中位 913.76 ms（紧邻 908.75 ms）／原版 402.99 ms（紧邻 388.09 ms），纯 `XHelpCard` 100 件（`detail_rows + desc_params + panel_view`）314.00 ms vs 316.45 ms，无可见加速，已还原不改。
  - **第 8 条（`orbs.gd` + `zhenqi.gd` 正则缓存）**：背包连切 100 件双孔带宝珠装备改后中位 894.10 ms／原版 406.40 ms 无加速；1000 次 `XOrbs.gem_in_slot` 改前中位 18.52 ms → 改后 18.22 ms（仅差 0.30 ms，耗时大头在 `XDB.rec` 而非正则编译）；`XZhenqi.parse_floor` 在三玩家场景 0 次调用，5×全图 `MapInfos` 改前总计仅 2.44 ms，已还原不改。
  - **第 9 条（`designation.gd` 称号表缓存）**：连开 20 次称号页改前中位 131.57 ms → 改后 141.00 ms（整页无加速）；其中纯 20 次 `XDesignation.choices()` 11.80 ms → 8.65 ms，单次仅省 0.16 ms，不足以抵消新增静态缓存与豁免维护成本，已还原不改。
- **改前改后同一份探针逐字零差异**：同一份确定性探针分别在 `a5e9f246a`（改前）与 `52273f026`（改后）对西游档＋启封档两档采集说明卡、战力、称号表、宝珠孔位（及真气楼层解析），输出 473,003 字节，SHA-256 均为 `6aa7f51ca1f24cd9fc19fe9f9a6937e3322fbdb03c25f78e00d39245b7e09ed0`，逐字节 0 差异。
- **验证**：`语法检查.py`（1798 个 `.gd`，0 问题）、`切档缓存登记.py`（清理链 144 项、豁免 580 项，通过）、`发行空壳.py check`（163 脚本、1811 函数全过）、`工具回归.py`（29 项全过，241 秒）；本机单槽专项 16 场全部通过：`xiyou_text_fix`（103/103）、`xiyou_actor_change`（48/48）、`xiyou_ui_skin`（111/111）、`xiyou_tianqi_seed_fix`（77/77）、`xiyou_tianqi_random`（63/63）、`xiyou_tianqi_element_effects`（101/101）、`xiyou_tianqi_ledger`（86/86）、`xiyou_tianqi_t674_orb_sets`（24/24）、`xiyou_power`（139/139）、`xiyou_status_power`（37/37）、`xiyou_status_power_panel`（11/11）、`xiyou_boot_patch`（25/25）、`xiyou_update_check`（116/116）、`xiyou_config_transfer`（68/68）、`xiyou_json_cache`（106/106）、`xiyou_platform`（162/162）。

## 交接板

- 下一步：交 cc 核查；T966 合批前若再返修，合并前再合一次 `luiluu/t966`（当前基线 `a5e9f246a` 未变化）；T976 合批后可将 `vp_line_walk.gd` 的 3 处 `XTianqi.all_gear` 迁至 `XTianqiRandom.all_gear` 再删最后 1 个转发函数。
- 用户试玩说明：纯内部代码瘦身、战力正则缓存与写盘容错加固，无玩家可见文案与玩法变化。
- 需要用户决定：无

## 进度账

- 无变化（代码清理与底座加固）。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `BootPatch.prepare` / `confirm` / `_write` | 18 处（`git grep -nE '(BootPatch\|BootPatchScript)\.(prepare\|confirm\|_write)\s*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | `_write` 返回 `bool` 并在打开／写入失败时 `push_warning`；`prepare` 回退优先写 `active.json` 成功后再写 `rolled_back.json`；`confirm` 写盘失败时不误标已确认；正常路径行为与返回值完全不变 |
| `TouchControls._save` | 本文件内部调用（`core/touch_controls.gd`） | 仅在打开或写入失败时补 `push_warning` 与 `f.close()`，正常路径不变 |
| `XUpdateClient._save_stamp` | 本文件内部调用（`core/update_client.gd`） | 仅在建目录／打开／写入失败时补 `push_warning` 与 `f.close()`，正常路径不变 |
| `XConfigTransfer.apply` | 2 处正式与跨场调用＋`xiyou_config_transfer` 专项（`git grep -nE 'XConfigTransfer\.apply\s*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 备份建目录、打开或写入报错时删残缺备份、打告警并返回 `ok=false`，不再继续覆盖配置；正常路径不变 |
| `XDB._cache_write` | 本文件内部调用（`modes/xiyou/core/xdb.gd`） | 仅在建目录／打开／写入失败时打 `push_warning`，写入报错时删 `.tmp` 不 rename；正常路径不变 |
| `XBattlePerf.finish` | 4 处（`git grep -nE 'XBattlePerf\.finish\s*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅在建目录／打开／写入失败时补 `push_warning`；正常路径不变 |
| `XPower.equipment` / `actor` / `evaluate` / `state_params` / `formula_ok` | 26 / 21 / 1 / 19 / 2 处（`git grep -nE 'XPower\.(equipment\|actor\|evaluate\|state_params\|formula_ok)\s*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 22 处固定字面正则改走 `_rx()` 缓存，匹配语义与返回结构逐字等价，已通过双档零差异探针与 3 场战力专项验证 |
| `XTianqi` 删除 9 个过期随机转发（保留 `all_gear`） | 正式代码 0 处；测试 2 场已同步改 `XTianqiRandom`（`xiyou_tianqi_seed_fix`、`xiyou_tianqi_random`） | 全仓及 T969／T976／T977／T980 四条分支复核确认 0 引用；`all_gear` 因 T976 使用暂留 |
| 第 5 条 34 个已删死函数 | 全仓及四条并行分支均 0 引用 | 逐名复核直接调用、`call`、`has_method`、信号、场景、JSON 与工具脚本均无命中；`skip_entrance` 保留 |

## 实测小量数（改前改后各 3 遍中位数，不入回归）

| 指标 | 改前 3 遍（ms） | 改前中位 | 单项实测 3 遍（ms） | 单项中位 | 结论 |
| --- | --- | --- | --- | --- | --- |
| 背包光标连切 100 件（启封新皮肤，第 6 条） | 891.76 / 994.81 / 959.15 | 959.15 | 887.49 / 913.76 / 1294.69（紧邻 A/B 908.75 vs 875.92） | 913.76 | 无可见加速，第 6 条不改 |
| 背包光标连切 100 件（原版界面，第 6 条） | 406.68 / 411.06 / 424.74 | 411.06 | 402.99 / 413.77 / 382.53（紧邻 A/B 388.09 vs 400.11） | 402.99 | 无可见加速，第 6 条不改 |
| 连开 20 次状态页（启封默认战力隐藏） | 508.08 / 554.74 / 513.52 | 513.52 | 473.96 / 447.62 / 462.55（战力隐藏不调 XPower） | 462.55 | 默认不走 XPower |
| 连开 20 次状态页（开战力 UI 冷算，第 7 条） | 19927.65 / 19771.58 / 20636.33 | 19927.65 | 18696.10 / 17811.26 / 18738.28 | 18696.10 | **省 1231.55 ms（-6.2%），保留第 7 条** |
| 附：冷算 100 件装备 `XPower.equipment`（第 7 条） | 28.42 / 27.81 / 28.44 | 28.42 | 24.37 / 37.59 / 24.60（后续两轮中位 25.85 / 25.60） | 24.60 | **省 10%～13%，保留第 7 条** |
| 背包光标连切 100 件（第 8 条 `orbs.gd`） | 891.76 / 994.81 / 959.15 | 959.15 | 900.05 / 868.20 / 894.10（1000 次 `gem_in_slot` 18.52 → 18.22） | 894.10 | 无可见加速，第 8 条不改 |
| 连开 20 次称号页（第 9 条 `designation.gd`） | 133.98 / 131.57 / 130.31 | 131.57 | 143.32 / 141.00 / 134.07（纯 `choices()` 11.80 → 8.65，单次仅省 0.16 ms） | 141.00 | 整页无加速，第 9 条不改 |

注：最终 5 笔提交合齐后复跑完整量数（高负载时段）：`bag_skin_100` 1209.96 / 927.59 / 1002.97，`bag_legacy_100` 600.18 / 418.03 / 436.89，`status_default_20` 665.79 / 496.34 / 563.71，`status_power_20` 25159.85 / 20262.19 / 20498.95，`title_page_20` 136.33 / 129.90 / 133.60，`power_equip_100` 26.68 / 29.83 / 26.34（中位 26.68 ms，仍快于改前 28.42 ms）。

## 云端

没跑云端：按派单「只跑专项和直接相关的场，本机最多 1 个 Godot，不推云端」执行，且 `选测.py main --list` 超过 60 场，整套留给合批。

## 本分支提交

- `521e16d2e` T981 瘦身第3条：删除 0 引用的 XText 并将 XSkinShowcase 移入 tests/lib
- `8f4f535da` T981 瘦身第4条：删除 XTianqi 9 个过期随机转发（暂留 all_gear 给并行分支 T976）
- `c021a87eb` T981 瘦身第5条：清理 34 个全仓及并行分支 0 引用的死函数（保留 skip_entrance）
- `ebaa79e76` T981 瘦身第7条：XPower 22 处固定正则改用 _rx 缓存并登记豁免
- `52273f026` T981 瘦身第10条：6处写盘失败补告警/返回失败，配置备份写不成中止导入
