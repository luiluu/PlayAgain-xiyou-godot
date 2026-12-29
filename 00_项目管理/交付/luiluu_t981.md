# 交付：luiluu/t981

- 车道／工作者：T981 瘦身第二批：死代码和重复编译（含返修 1 与 T985；小A，gemini-4-neon-high）
- 状态：可合并

## 变更记录草稿

## 2026-12-29 【小A·T981·未经审查】瘦身第二批：死代码清理、XPower 固定正则缓存与写盘原子核对加固（dev.待定）

- 依据 `协作交接/核查报告/T970_瘦身体检.md` 第二节第 3～10 条及核查返修意见（`协作交接/核查报告/T981_核查.md`），每条单独提交：
  - **第 3 条（`521e16d2e`）**：删除正式代码 0 引用的 `modes/xiyou/ui/xtext.gd`（及 `.uid`、`切档缓存豁免.json` 过期项 `XText._colors`），将 `tests/xiyou_text_fix.gd` 与 `tests/xiyou_actor_change.gd` 中 2 处 `XText` 断言改用 `XMVText`；将第 0 期演示页 `modes/xiyou/ui/skin/skin_showcase.gd` 移入 `tests/lib/skin_showcase.gd`（去掉 `class_name`）并在 `tests/xiyou_ui_skin.gd` 改为 `preload`。
  - **第 4 条（`8f4f535da`）**：删除 `modes/xiyou/core/tianqi.gd` 中 9 个过期随机转发函数（`save_stream`／`save_roll`／`seeds_on`／`has_seed_id`／`on_register`／`before_renumber`／`assign_all`／`seed_id`／`item_roll`），同步将 `tests/xiyou_tianqi_seed_fix.gd` 与 `tests/xiyou_tianqi_random.gd` 改为直接调 `XTianqiRandom`。复核发现并行分支 `luiluu/t976`（`tests/virtual_player/vp_line_walk.gd`）正在新增 3 处 `XTianqi.all_gear` 调用，暂留 `XTianqi.all_gear` 待 T976 合批后迁清。
  - **第 5 条（`c021a87eb`）**：逐一复核全仓及 T969／T976／T977／T980 四条并行分支后，删除 27 个非西游脚本中 34 个 0 引用死函数（净删 223 行）；保留预留入口 `modes/xiyou/ui/tianqi_title.gd` `skip_entrance`。
  - **第 7 条（`ebaa79e76`）**：为 `modes/xiyou/core/power.gd` 新增固定字面正则缓存 `_rx_cache`／`_rx()`（并在 `07_开发环境/切档缓存豁免.json` 登记 `XPower._rx_cache`），将 22 处固定 pattern 的 `RegEx.create_from_string` 改用 `_rx()`；核查实测：装备评分冷算省约 7.4%（中位 26.87 → 24.88 ms），整页看不出差别（连开 20 次开战力状态页 41195.89 → 40355.72 ms、范围重叠；单算 20 次角色战力 23873.04 → 23847.82 ms，差 -0.1%）。
  - **第 10 条＋返修 1＋T985（`52273f026`、`78e8aed22`）**：修复 Godot 小文件写盘失败时 `get_error()` 仍报 OK 的根因，所有涉及处统一改为「先写同目录 `.tmp` 临时文件 → 关闭 → 读回逐字节比对 → 核对通过再原子 `rename_absolute` 替换」，写不进时删 `.tmp`、告警且原文件一字节不动：
    - `modes/xiyou/core/xconfig_transfer.gd`（P1-1、P3-1）：备份走 `.tmp` 写完关闭逐字节核对再改名，核对或改名失败时删 `.tmp`、保留旧备份、中止导入、原 `options.json` 一个字节不动，界面如实提示「无法备份当前设置，没有导入。」；`export_file` 同步补关后逐字节核对，写不成删空文件并返回 `""`。
    - `core/boot_patch.gd`（P2-1、P2-2、卡 T985）：完全自包含不引用任何 `class_name` 类；`_write` 改为 `.tmp`＋关后逐字节核对＋改名返回 `bool`；`prepare`／`confirm` 改为返回 `bool`；启动计数或自动退回写／删登记失败时记录 `_skip_paths[state_path]`，`apply` 识别后消费该标记并直接返回未载入、走底包，彻底断开坏补丁连环重启。
    - `modes/xiyou/core/xconfig.gd`（派单第 4 条）：`XConfig._write` 改为 `.tmp`＋关后逐字节核对＋改名，写不进时旧 `options.json` 原字节保留；西游档与启封档正常路径写出内容与写盘次数零变化。
    - `core/touch_controls.gd`、`core/update_client.gd`、`modes/xiyou/core/xdb.gd`、`modes/xiyou/battle/battle_perf.gd`：全部改用 `.tmp` 写完关闭后 `FileAccess.get_file_as_bytes` 逐字节核对再改名替换，写不进时删 `.tmp` 并 `push_warning`。
    - `tests/xiyou_boot_patch.gd`（31/31）与 `tests/xiyou_config_transfer.gd`（73/73）：新增打得开但写出 0 字节／半截的写盘失败断言、旧备份与原设置逐字节未动断言、`XConfigTransferScene` 界面失败提示断言、`BootPatch` 退回与计数写盘失败跳过载入断言及 `XConfig._write` 截断保护断言。
- **实测没变快、按规则未改的 3 条（第 6、8、9 条）**：`help_card.gd`、`orbs.gd`/`zhenqi.gd`、`designation.gd` 在小量数下无整页加速，均已还原不改。
- **双档零差异探针**：改前（`a5e9f246a`）与改后同一份确定性探针对西游档＋启封档采集说明卡、战力、称号表、宝珠孔位，473,003 字节 SHA-256 均为 `6aa7f51ca1f24cd9fc19fe9f9a6937e3322fbdb03c25f78e00d39245b7e09ed0`，逐字节 0 差异。

## 返修 1（第 10 条、T985 与 XConfig._write）

- **逐号回应核查报告（`T981_核查.md`）**：
  - **P1-1 / P3-1**：`xconfig_transfer.gd` 备份改走 `.tmp` 临时文件 → 关闭 → 逐字节核对 → `rename_absolute`；失败删 `.tmp`、保留原旧备份与原设置并中止导入，界面实测提示「无法备份当前设置，没有导入。」且不含撤回字样。
  - **P2-1**：`boot_patch.gd`、及 `touch_controls.gd`、`update_client.gd`、`xdb.gd`、`battle_perf.gd` 与 `xconfig.gd` 全部改为写 `.tmp` → 关闭 → 读回逐字节核对 → 改名替换。
  - **P2-2（卡 T985）**：`boot_patch.gd` 在 `prepare` 写计数、退回写 `prev` 或无 `prev` 删 `active.json` 失败时返回 `false` 并置 `_skip_paths[state_path]`；紧接着 `apply` 跳过本次补丁载入直接走底包，不连环重启；`confirm` 写失败返回 `false` 且不误标 `confirmed=true`。未引用任何补丁类或 `class_name` 类。
  - **P2-3**：交付单第 7 条改为核查实测数（装备评分冷算省约 7.4%，整页看不出差别），删去「稳定提速」。
  - **P3-2**：补全打得开但写出 0 字节／半截的回归断言（`write_limit_for_tests`），同时用真实 0 字节满盘 FAT16 磁盘映像做了先红后绿实测。
- **真实 0 字节满盘 FAT16 磁盘映像实测（空临时 HOME，用完已卸载删除）**：
  - 修前（`d108fdf29`）**1/5（4 项全红）**：`XConfig._write` 误返 `true` 且原 53B `options.json` 变 0B；`XConfigTransfer.apply` 误返 `ok=true` 且原 53B 设置与 18B 旧备份全变 0B；`BootPatch._write` 误返 `true`；`BootPatch.prepare` 后 `apply` 仍载入补丁（`loaded=true`）。
  - 修后（`78e8aed22`）**5/5 全绿**：`XConfig._write` 返 `false` 且旧设置 53B 原字节不动；`XConfigTransfer.apply` 返 `ok=false` 且旧设置 53B 与旧备份 18B 原字节不动；`BootPatch._write` 返 `false` 且原 357B `active.json` 不动；`BootPatch.prepare` 失败后 `apply` 返回 `loaded=false`（原因「登记写入失败，已改用底包」）。
- **返修 1 验证（空临时 HOME，本机单槽 8 场全绿，共 732/732）**：
  - `xiyou_boot_patch` 31/31、`xiyou_config_transfer` 73/73、`xiyou_options_basic` 148/148、`xiyou_update_check` 116/116、`xiyou_update_install` 69/69、`xiyou_json_cache` 106/106、`xiyou_platform` 162/162、`xiyou_t785_hot_gate` 27/27。
  - `切档缓存登记.py`（通过，清理链 144 项、豁免 580 项）、`发行空壳.py check`（通过，163 脚本 1811 函数）、`语法检查.py`（通过，1798 个 `.gd` 0 问题）。

## 全仓只看 get_error 或未读回核对的写盘清单与风险（仅盘点、未改）

全仓扫描 `core/` 与 `modes/` 全部 `FileAccess.WRITE`／`store_string`／`store_buffer` 调用，结果如下：

1. **主存档链已安全（无需改）**：
   - `modes/xiyou/core/save_seal.gd:323-355` `XSaveSeal.write_file`（主存档 `save_*.ksv`、星辰仓库、全局开关变量 `xglobal_vars`、兑换码、洪荒称号、存档导入写盘均走这里）：已走 `.tmp` 临时文件 → 关闭 → `_verify()` 逐字节读回核对（封存格式另 `unseal` 核对原文）→ `rename_absolute`。
   - `modes/xiyou/core/xsave.gd:79-108` `XSave.write_text_safely`：封存账本转调 `XSaveSeal.write_file`；明文分支（目前仅用于 `save_slim.gd` 瘦身日志）已走临时文件 → 关闭后检查 `check.get_length() == text.to_utf8_buffer().size()` → 改名，仅未逐字节比内容（风险：**极低**）。
2. **本单之外仍存在「只看 `get_error()` 或未读回核对」的写盘点（未改，仅供排期参考）**：
   - **`modes/xiyou/core/save_transfer.gd:94-103` `XSaveTransfer.write_file(path, text)`**（存档导出写盘）｜风险：**中～高**。现状为 `store_string` → `flush` → `get_error()` → `close`，无关闭后读回核对。满盘导出时可能提示「导出成功」但落盘为 0 字节空文件，玩家误以为备份妥当后删档／换机导致丢档。（注：安卓端写入 `content://` URI 不可用同目录 `.tmp`+`rename`，需区分桌面原子写与安卓关后核对。）
   - **`core/update_install.gd:311-315` `XUpdateInstall.register()`**（归 T980，本单未碰）｜风险：**中**。T980 已将 `rollback()` 改用 `_save_state` 原子写，但 `register()` 仍是直接 `FileAccess.open(state_path(), WRITE)` → `store_string` → `close` 无读回核对；满盘登记新补丁时可能把 `active.json` 写空却返回 `true` 并清掉旧包。
   - **`core/update_install.gd:379-383` `XUpdateInstall.rollback()` 写 `rolled_back.json`**（归 T980，本单未碰）｜风险：**低**。直接写未读回，失败仅丢失重启后的退回提示条。
   - **`core/whats_new.gd:54-61` `XWhatsNew._write()`**｜风险：**低**。直接写未读回，满盘只影响更新说明已读标记（可能重复弹或漏弹一次公告）。
   - **`modes/xiyou/core/test_mode.gd:93-96, 478-481`** 与 **`modes/xiyou/core/tianqi_enemy_line.gd:721`**｜风险：**极低**。分别为开发测试开关和诊断影子日志，发行版玩家不走。

## 交接板

- 下一步：交 cc 复核第 10 条（含 `XConfig._write` 与 T985）；另请关注清单中 `save_transfer.gd:94`（存档导出）与 `update_install.gd:311`（`register`）两处中～高风险写盘点，建议后续另开小卡加固。T976 合批后可将 `vp_line_walk.gd` 的 3 处 `XTianqi.all_gear` 迁至 `XTianqiRandom.all_gear` 再删最后 1 个转发函数。
- 用户试玩说明：纯内部代码瘦身、战力正则缓存与写盘容错加固，无玩家可见文案与玩法变化。
- 需要用户决定：无

## 进度账

- 无变化（代码清理与底座加固）。

## 可优化（流程／工具／效率）

- 建议：为 `modes/xiyou/core/save_transfer.gd:94` 存档导出与 `core/update_install.gd:311` 补丁登记补关闭后读回校验（归后续小卡／T980）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `BootPatch.prepare` / `confirm` / `_write` | 18 处（`git grep -nE '(BootPatch\|BootPatchScript)\.(prepare\|confirm\|_write)\s*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | `_write` 走 `.tmp`＋关后逐字节核对＋改名返回 `bool`；`prepare`／`confirm` 写盘失败返回 `false`，`prepare` 失败记 `_skip_paths` 使本次 `apply` 直接走底包防连环重启；正常路径行为不变 |
| `TouchControls._save` | 本文件内部调用（`core/touch_controls.gd`） | 改走 `.tmp`＋关后逐字节核对＋改名，失败删 `.tmp` 并 `push_warning`，保护旧触屏设置不被写空 |
| `XUpdateClient._save_stamp` | 本文件内部调用（`core/update_client.gd`） | 改走 `.tmp`＋关后逐字节核对＋改名，失败删 `.tmp` 并 `push_warning` |
| `XConfig._write` | 23 处（`git grep -nE '[^[:alnum:]_]_write[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xconfig.gd'`） | 改走 `.tmp`＋关后逐字节核对＋改名，失败删 `.tmp` 并返 `false`，旧 `options.json` 原字节保留；西游与启封正常路径文件内容与写盘次数零变化 |
| `XConfigTransfer.apply` / `export_file` | 2 处 / 1 处（`git grep -nE 'XConfigTransfer\.(apply\|export_file)\s*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 备份改走 `.tmp`＋关后逐字节核对＋改名，失败保留旧备份与原设置并中止导入；`export_file` 关后逐字节核对，写不成删空文件返 `""` |
| `XDB._cache_write` | 本文件内部调用（`modes/xiyou/core/xdb.gd`） | 写 `.tmp` 后关闭并逐字节核对再改名，失败删 `.tmp` 并 `push_warning` |
| `XBattlePerf.finish` | 4 处（`git grep -nE 'XBattlePerf\.finish\s*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 改走 `.tmp`＋关后逐字节核对＋改名，失败删 `.tmp` 并 `push_warning` |
| `XPower.equipment` / `actor` / `evaluate` / `state_params` / `formula_ok` | 26 / 21 / 1 / 19 / 2 处（`git grep -nE 'XPower\.(equipment\|actor\|evaluate\|state_params\|formula_ok)\s*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 22 处固定字面正则改走 `_rx()` 缓存，匹配语义与返回结构逐字等价，已通过双档零差异探针与 3 场战力专项验证 |
| `XTianqi` 删除 9 个过期随机转发（保留 `all_gear`） | 正式代码 0 处；测试 2 场已同步改 `XTianqiRandom` | 全仓及 T969／T976／T977／T980 四条分支复核确认 0 引用；`all_gear` 因 T976 使用暂留 |
| 第 5 条 34 个已删死函数 | 全仓及四条并行分支均 0 引用 | 逐名复核均无命中；`skip_entrance` 保留 |

## 实测小量数（改前改后各 3 遍中位数，不入回归）

- 第 7 条（`power.gd`，采用 cc 核查交替实测数，4 人 99 级西游队）：
  - 冷算 100 件装备评分：改前 26.87／27.61／26.41（中位 26.87 ms）→ 改后 25.59／23.91／24.88（中位 24.88 ms，省 1.99 ms / 约 7.4%）。
  - 连开 20 次状态页（开战力）：改前 41195.89／42325.77／39974.67（中位 41195.89 ms）→ 改后 39991.07／41251.12／40355.72（中位 40355.72 ms，范围重叠，整页看不出差别）。
  - 单算 20 次角色战力：改前 23873.04／24999.79／23859.59（中位 23873.04 ms）→ 改后 24070.96／23657.22／23847.82（中位 23847.82 ms，差 -0.1%）。
- 第 6、8、9 条（本机 3 遍实测无整页加速，均已还原不改）：
  - 第 6 条（`help_card.gd`）：背包连切 100 件新皮肤改前中位 959.15 ms → 改后 913.76 ms（紧邻 A/B 875.92 vs 908.75 ms，纯 `XHelpCard` 314.00 vs 316.45 ms）。
  - 第 8 条（`orbs.gd`＋`zhenqi.gd`）：背包连切 100 件无加速，1000 次 `gem_in_slot` 18.52 → 18.22 ms；`parse_floor` 三场景 0 次调用、5×全图仅 2.44 ms。
  - 第 9 条（`designation.gd`）：连开 20 次称号页中位 131.57 → 141.00 ms 整页无加速（纯 `choices()` 单次仅省 0.16 ms）。

## 云端

没跑云端：按派单「只跑相关的场，本机最多 1 个 Godot，不推云端」执行，且 `选测.py main --list` 超过 60 场，整套留给合批。

## 本分支提交

- `521e16d2e` T981 瘦身第3条：删除 0 引用的 XText 并将 XSkinShowcase 移入 tests/lib
- `8f4f535da` T981 瘦身第4条：删除 XTianqi 9 个过期随机转发（暂留 all_gear 给并行分支 T976）
- `c021a87eb` T981 瘦身第5条：清理 34 个全仓及并行分支 0 引用的死函数（保留 skip_entrance）
- `ebaa79e76` T981 瘦身第7条：XPower 22 处固定正则改用 _rx 缓存并登记豁免
- `52273f026` T981 瘦身第10条：6处写盘失败补告警/返回失败，配置备份写不成中止导入
- `d108fdf29` T981 提交交付单
- `78e8aed22` T981 返修第10条（含T985与XConfig._write）：临时文件+关后逐字节核对+原子改名，退回失败跳过坏补丁
