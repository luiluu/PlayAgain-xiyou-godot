# 交付：luiluu/t980

- 车道／工作者：T980 在线更新写盘错＋回归减负（cc，Sonnet 5.6＋medium）
- 状态：可合并
- 公共规矩：v1.15
- 云端：没跑云端，留给合批。选测 `--list` 算出 80 场（超过 60）；其中 70 场只因 `mv_oracle/real/actor_book_real.cjs` 改了一行注释里的路径。

## 变更记录草稿

## 2026-12-29 【cc·T980·未经审查】在线更新写盘失败的两处修复；工具场景移出回归（dev.待定）

- 玩家可见：在线更新时磁盘写不进，现在会停下并提示，不再崩溃、丢已下的部分或反复重下；清出空间后接着下。
- 退回（`XUpdateInstall.rollback`）：登记改成功后才写「已退回」记号；改不成则告警、返回仍在用的编号、现场不动（`rollback_failed`）。写登记走临时文件再改名。
- 续传（`_append`／新 `_replace`）：全部写完且没报错才删续传块；写一半失败把 `.part` 截回原长度。`.part`、`.chunk`、正式文件任一写不进，`download()` 停下返回失败（`write_failed`），不换地址。旧代码在「.part 只读」「正式文件换不上」两种情况下是原地死循环。
- `tests/` 顶层 69 个不断言的截图／量数／探针场景移进 `tests/tools/`；正式场次 1135 → 1066，少的恰好是这 69 个。`选测对照.json` 加 `test_tools` 组。
- 应用图标目录里的原图（天穹巨眼，jpeg）移到私密设计仓 `重制设定/美术原图/`（该仓 d6079306，SHA-256 与原件一致）。

## 玩家可见新文字（小A 已审定稿）

- 下载失败：「写入失败，请检查剩余存储空间。」
- 手动退回按钮：「退回失败，点击重试」
- 撤回时退不回：「当前版本已被撤回，但没能退回（无法写入存储空间）。请清理空间后重试或重开游戏。」

## 核查后收口（小A 核过，T980_核查）

- P2-1：`download()` 早退前先清 `write_failed`，补一条断言；P2-2：三句换定稿；P2-3：`mira_art` 组删掉 `xiyou_actor_sv_compare.tscn`，别的组没有移走场景的旧名。
- P3-1：续传块删不掉时截成空（没有稳定复现办法，没加断言）。P3-2、P3-3 和 `boot_patch.gd` 既有隐患没改。
- 复跑：`xiyou_update_install` 91/91、`xiyou_t369_update_skin` 60/60、`测试选测.py` 150/150。`xiyou_sv_smooth` 两红经核查是本机设置泄漏，不是游戏问题。

## 交接板

- 下一步：无
- 用户试玩说明：正常更新流程没有变化。
- 需要用户决定：无
- 给总装：自检分到慢车道只因 `actor_book_real.cjs` 改了一行注释路径，量具逻辑和产物都没变，合并可设 `XIYOU_MERGE_SYNC=skip`。

## 进度账

- 无

## 测试

- 先红：旧代码只加两个测试用截断钩子后跑新断言，续传 13 条红并在「正式文件换不上」处死循环（超时杀掉）；跳过那段后退回 4 条红，含 `store_string on a null value` 崩溃。
- `xiyou_update_install` 90/90、`xiyou_boot_patch` 23/23、`xiyou_update_check` 116/116、`xiyou_force_update` 55/55、`xiyou_t369_update_skin` 60/60
- `xiyou_t960_gear_book_fx` 46/46、`xiyou_t962_fix1` 57/57、`xiyou_t962_gear_book_fx` 37/37、`xiyou_t361_unslop` 44/44、`xiyou_whats_new` 80/80、`xiyou_status_power_panel` 11/11
- `xiyou_sv_smooth` 138/140：`on.176.smooth`、`on.176.scale_side` 红，基线 186e87af0 上同样两条，与本单无关。
- 69 个移走的场景逐个 load＋实例化 69/69；没有逐个实跑。
- 工具回归、语法检查（1798 个 .gd 0 问题）、切档缓存登记、回退开关覆盖、切场景后调用扫描、启封用词扫描、发行空壳 check 退出码 0。

## 第 4 条：留在顶层没移的 4 个（有失败条件）

- `t566_shots`：给了输出目录时按「列表里找到几个状态」判过不过。
- `t907_gear_dump`：导出条数为 0 判失败（`装备卡核数.py` 也按这个路径调）。
- `t939_audit`：导出条数为 0 判失败。
- `t892_west_diff`：有一句 `assert`（确认是西游档）。

比报告的清单多移了 1 个：`xiyou_actor_sv_compare`（同类对照工具）。

## 没做／偏离

- 报告第 2 条说原图会打进安装包，不成立：`content/app_icon/` 有 `.gdignore`，Godot 不导入也不导出，也没有 `.import`。仍按派单移走。
- 写盘失败的复现用了只读权限、同名目录和两个测试用字节上限（`append_limit_for_tests`、`chunk_limit_for_tests`）；没在真的写满的磁盘上试，没在 Windows／安卓上试。
- `register()` 仍是直接覆盖写 `active.json`，派单没要求改。

## 可优化（流程／工具／效率）

- 建议：`t566_shots` 等 4 个若认为只是工具，可去掉失败条件后再移（归瘦身车道）。
- 建议：`选测.py` 对只改注释的 `.cjs` 也按转换器选 70 场。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XUpdateInstall.rollback` | 生产代码 3 处（`git grep -n 'XUpdateInstall.rollback(' -- '*.gd' ':!*tests*'`） | 调用方 3 处逐处结论：`update_client.gd` 静默撤回不用返回值，失败时函数内告警、现场不动；`update_page.gd` 撤回分支和手动退回分支都改为看 `rollback_failed`，失败不再显示「已退回」 |
| `XUpdateInstall._append` | 3 处（`git grep -n '_append(' -- '*/core/update_install.gd'`，去掉定义） | 调用方 3 处逐处结论：开头接续传块、206、206 半路断，均在失败时置 `write_failed` 停下 |

## 本分支提交

- 386b77a41 在线更新两处写盘错
- 6eb9c042a 工具场景移出回归、图标原图移出
