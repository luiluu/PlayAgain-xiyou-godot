# 交付：luiluu/xa-t786

- 车道／工作者：T786（主菜单兑换码入口＋每周四锻造锤码）／小A（Gemini 4 Neon，P8）
- 状态：可合并
- 依据：D346 Kyo 12-09 事项 159；公共规矩 v1.8。

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T786 主菜单「兑换码」入口＋通用兑换码模块与每周四锻造锤码（dev.待定）

- 玩家可见：主菜单新增「兑换码」入口（旧皮肤与新皮肤均有），可输入通用兑换码领取奖励；原有洪荒称号兑换码也可直接从主菜单兑换（大厅洪荒碑旧入口照常保留）；新增每周四锻造锤通用兑换码，每周四可领取锻造锤×5（按设备每周限领一次，奖励直接放入当前背包）。

### 查重结论

查 `git log --all --grep="兑换"`、`--grep="锻造锤"`、`--grep="T786"`：此前仅有 T493／T508 的洪荒三款称号兑换码系统（`modes/xiyou/core/honghuang_titles.gd`、`modes/xiyou/honghuang_redeem.json`、`07_开发环境/洪荒兑换码.py`）以及 `growth_forge.gd` 里的锻造锤（Item 2867）掉落／打造；主菜单兑换码入口与每周周期通用兑换码此前无实现。

### 设计与实现要点

1. **通用兑换码核心模块**（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/redeem_code.gd`，类名 `XRedeemCode`）：
   - **统一配置表**（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/redeem_codes.json`，取代旧 `honghuang_redeem.json`）：仅存 64 位小写 SHA-256 哈希与规则（`rule: "once_device" | "weekly"`、`salt`、`weekday`、`items`／`titles`），零明文码。洪荒称号既有哈希（`salt: "honghuang-redeem-v2"`）原样迁入，`XHonghuangTitles.CODES_PATH` 同步指向该表并新增 `redeem_entry` 供主菜单通用入口委托，洪荒碑旧入口与原有行为保持不变。
   - **每周四锻造锤码**：按设备本地日期经 Fliegel–Van Flandern 儒略日纯整数算法计算 ISO 星期（1=周一…4=周四…7=周日）与 ISO 年＋周号（`"YYYY-Www"`，含跨年周边界）。仅周四可兑，兑一次发放 Item 2867（锻造锤）×5 至当前存档背包；满包时不消耗本周次数。
   - **本机封存防重**（`<存档目录>/redeem_records.ksv`）：沿用 `XSaveSeal` AES＋HMAC 封存，带 `machine = sha256("redeem-machine-v1|" + OS.get_unique_id())`，结构 `{weekly: {hash: [week_key, ...]}, once: [hash, ...], machine}`，已兑周号列表只追加，不进存档。
   - **安全边界**：本机记录文件作为防重黑名单，文件不存在才视作首次兑换；文件存在但翻字节／明文替换／JSON 损坏／拷自其他设备（`machine` 不匹配）时一律拒绝兑换、不发奖、不动原文件；设备 ID 取不到、无封存密钥或写盘失败时先写盘后发奖（写不了则不发奖、提示稍后重试）。单机不作联网校时（Kyo 知情）。
   - **模式与回退开关**：仅西游档生效；天启篇（`XTianqi.active`）不显示入口、不能兑换。独立回退开关 `XRedeemCode.ENABLED = false` 可关闭主菜单入口与兑换逻辑（本机封存文件原样留存）。
2. **主菜单入口与输入弹窗**（`modes/xiyou/ui/menu.gd`、`modes/xiyou/ui/skin/ui_skin.gd`、`modes/xiyou/ui/redeem_dialog.gd`）：
   - 旧皮肤主菜单在「设置」与「返回标题」之间增加「兑换码」（`cmd = "redeem"`），天启篇或回退开关关闭时自动隐藏；
   - 新皮肤主菜单在「系统」组增加「兑换码」（`hide: "redeem"`），天启篇或开关关闭时隐藏，西游档开启新皮肤时展开 5 项不溢出中块面板；
   - `XRedeemDialog` 同时适配旧皮肤（MV 深蓝实底框＋主次按钮）与新皮肤（红乙炭黑面板＋主次按钮），支持桌面回车提交、一键清除、手机虚拟键盘（`virtual_keyboard_enabled = true`、根据 `DisplayServer.virtual_keyboard_get_height()` 自动避让软键盘、关闭时收起键盘）与 `XKeyMap.popup_cancel`（打字 X／K／0 不误关弹窗，Esc／返回键／手柄 B／右键／点关闭或遮罩可关）；输入规范化为大写并去除空格、横线等非字母数字字符。
3. **通用生成与登记工具**（`03_再刷重制_Godot/07_开发环境/洪荒兑换码.py`）：
   - 扩展支持 `--kind titles|weekly|once`、`--weekday`、`--items` 与 `--from-file`（从已有权限 600 本机私密码文件首行算哈希写入配置，绝不打印码原文），兼容原有 `--titles`／`--out`（0600 强制收紧、普通文件校验）／`--check-file` 全部用法。已从本机私密文件算出每周四锻造锤码哈希写入 `redeem_codes.json` 并经 `--check-file` 核对通过。

### 玩家可见文字清单（含 R1 调整，全部不含「西游档」与「西游」）

| 编号 | 位置（常量） | 文字内容 |
| --- | --- | --- |
| 1 | `modes/xiyou/core/redeem_code.gd` `ENTRY_NAME` / `menu.gd` / `ui_skin.gd` | `兑换码` |
| 2 | `modes/xiyou/core/redeem_code.gd` `ENTRY_DESC` / `ui_skin.gd` | `输入兑换码领取奖励` |
| 3 | `modes/xiyou/core/redeem_code.gd` `DIALOG_TITLE` | `兑换码` |
| 4 | `modes/xiyou/core/redeem_code.gd` `INPUT_PLACEHOLDER` | `请输入兑换码` |
| 5 | `modes/xiyou/core/redeem_code.gd` `BTN_REDEEM` | `兑换` |
| 6 | `modes/xiyou/core/redeem_code.gd` `BTN_CLOSE` | `关闭` |
| 7 | `modes/xiyou/core/redeem_code.gd` `MSG_OK_ITEMS` | `兑换成功！获得锻造锤×5。\n奖励已放入当前背包，请记得存档。`（通用模板：`兑换成功！获得%s。\n奖励已放入当前背包，请记得存档。`） |
| 8 | `modes/xiyou/core/redeem_code.gd` `MSG_WRONG_DAY` | `该兑换码仅限每周四使用。`（通用模板：`该兑换码仅限每%s使用。`） |
| 9 | `modes/xiyou/core/redeem_code.gd` `MSG_USED_WEEK` | `本机本周已兑换过该兑换码，请下周四再来。`（通用模板：`本机本周已兑换过该兑换码，请下%s再来。`；R1 补「本机」） |
| 10 | `modes/xiyou/core/redeem_code.gd` `MSG_USED_ONCE` | `本机已兑换过该兑换码。` |
| 11 | `modes/xiyou/core/redeem_code.gd` `MSG_INVALID` | `兑换码不正确，请核对后重试。` |
| 12 | `modes/xiyou/core/redeem_code.gd` `MSG_RETRY` | `兑换记录暂时无法保存，请稍后重试。` |
| 13 | `modes/xiyou/core/redeem_code.gd` `MSG_TAMPERED` | `兑换记录校验异常，暂时无法兑换，请稍后重试。`（R1 补重试引导） |
| 14 | `modes/xiyou/core/redeem_code.gd` `MSG_BAG_FULL` | `背包中该物品数量已达上限，请清理后再试。` |
| 15 | `modes/xiyou/core/redeem_code.gd` `MSG_UNAVAILABLE` | `当前无法使用兑换码。` |
| 16 | `modes/xiyou/core/honghuang_titles.gd:76` `MSG_OK` | `兑换成功！获得称号：%s。\n本机的存档都可佩戴。到大厅找奥尔夫尼，选择「更换称号」。`（R1 去旧文案「西游」） |

### R1 返修（针对小o核查报告与小A文字审）

1. **P2 输入框吞键与 Esc 一次关窗**（`modes/xiyou/ui/redeem_dialog.gd`）：
   - **根因**：`XKeyMap.EXTRA` 将 `KEY_X`、`KEY_K`、`KEY_INSERT`、`KEY_KP_0` 绑定至 `ui_cancel`（另将 `W/A/S/D`、`Z/J`、`KP_2/4/6/8` 绑定至方向与确认），Godot 4 `LineEdit._gui_input` 收到匹配 `ui_cancel` 的键时会先执行 `unedit()` 并吞掉按键；同时原 `_unhandled_input` 位于 `LineEdit` 之后，导致首次按 Esc 只退出编辑、按第二次才关弹窗。
   - **修复**：在 `XRedeemDialog._input`（先于 `LineEdit._gui_input`）接管键盘事件，不改动全局 `XKeyMap`：
     - 打开弹窗自动 `grab_focus()`＋`edit()`，开启 `keep_editing_on_text_submit = true`；
     - Esc 始终一次直接关闭弹窗；
     - 输入框有焦点时，主键盘回车／小键盘回车直接提交；所有无 `Ctrl/Alt/Meta` 修饰键的可打印文字键（A～Z、a～z、0～9、小键盘 0～9、横线、空格及安卓软键盘纯 `unicode` 键）直接替换选区并调用 `edit.insert_text_at_caret(ch)`、标已处理，保证输入完整且持续保持 `edit.is_editing()`；`KEY_INSERT` 不退出编辑、不关闭弹窗；`Backspace`、方向键与 `Ctrl/Cmd` 快捷键照常放行给 `LineEdit`；
     - 非键盘 `ui_cancel`（虚拟取消键、安卓返回键、手柄 B）及输入框未聚焦时的取消键仍走 `XKeyMap.popup_cancel` 关闭弹窗。
2. **P3 封存校验失败提示**（`modes/xiyou/core/redeem_code.gd:49` `MSG_TAMPERED`）：补上可操作重试引导「请稍后重试」。
3. **小A·文字审 P3**（`modes/xiyou/core/redeem_code.gd:45` `MSG_USED_WEEK`）：补上「本机」，与 `MSG_USED_ONCE` 口径对齐。
4. **旧文字清理**（`modes/xiyou/core/honghuang_titles.gd:76` `MSG_OK`）：去掉玩家可见文案里的「西游」字样。

#### R1 玩家可见文字改前／改后对照

| 位置 | 改前 | 改后 |
| --- | --- | --- |
| `modes/xiyou/core/redeem_code.gd:49` `MSG_TAMPERED` | `兑换记录校验异常，暂时无法兑换。` | `兑换记录校验异常，暂时无法兑换，请稍后重试。` |
| `modes/xiyou/core/redeem_code.gd:45` `MSG_USED_WEEK` | `本周已兑换过该兑换码，请下%s再来。` | `本机本周已兑换过该兑换码，请下%s再来。` |
| `modes/xiyou/core/honghuang_titles.gd:76` `MSG_OK` | `兑换成功！获得称号：%s。\n本机的西游存档都可佩戴。到大厅找奥尔夫尼，选择「更换称号」。` | `兑换成功！获得称号：%s。\n本机的存档都可佩戴。到大厅找奥尔夫尼，选择「更换称号」。` |

5. **手机软键盘说明与 Godot 虚拟键盘模拟**：
   - **实机说明**：本机未连接安卓真机或模拟器，手机端实体软键盘未能实机测试。
   - **Godot 模拟测试**（已在 `tests/xiyou_t786_redeem_code.gd` 实跑通过）：
     - 模拟安卓软键盘纯 `unicode` 事件流（`keycode = KEY_NONE`、`physical_keycode = KEY_NONE`、`unicode = ch`）逐字输入含 `x`、`k`、`0` 的假码并回车提交，验证内容完整、保持编辑且发奖成功；
     - 通过 `XRedeemDialog.virtual_keyboard_height_override` 模拟软键盘弹出 320px 与收起 0px，验证弹窗面板自动上移避让软键盘、收起后恢复居中（并修复无头模式 `window_get_size().y == 0` 的兜底计算）；
     - 模拟安卓返回键／虚拟取消键（`InputEventAction("ui_cancel")`）在输入框聚焦时照常关闭弹窗。

#### R1 测试与验证

- **语法检查**：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` → 1393 个 `.gd`，0 个问题。
- **发行空壳检查**：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → 退出码 0（102 个脚本，1087 个函数都有）。
- **工具快速回归**：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → 25/25 全部通过（187 秒）。
- **零明文码核对**：对 `git diff main` 与 `git log main..HEAD` 逐字符扫描本机私密码原文及大小写／无横线变体 → `SECRET_LEAK_CHECK=CLEAN`；新增测试假码 `XK05-HAMM-ER28-67K0`（含 `X`、`K`、`0`）并重拍全部 5 张假码截图核验无截断、无明文真码。
- **本机核心专项**（`--headless --audio-driver Dummy`，单实例串行，开前核实 `MacOS/Godot` ≤ 3）：
  - `tests/xiyou_t786_redeem_code.tscn`：**68/68 通过**（显式验证 `XKeyMap.apply()` 后 `ui_cancel` 确含 `KEY_X`/`KEY_K`/`KEY_KP_0`；旧皮肤与新皮肤各自逐键发送 A～Z、0～9、小键盘 0～9、小写 a～z、无 unicode 小键盘 0～9、Backspace 与选区替换，断言内容完整且始终 `is_editing()`；两套皮肤分别逐键输入含 `X`、`K`、小键盘 `0`、主键盘 `0` 的假码 `XK05-HAMM-ER28-67K0` 并以主键盘回车／小键盘回车实际提交领奖，以及编辑态下一次 Esc 立即关窗；另有安卓软键盘模拟、虚拟键盘避让、三条 R1 文案断言）。
  - 既有回归：`tests/xiyou_honghuang_titles.tscn` **95/95**、`tests/xiyou_ui_skin_menu.tscn` **99/99**、`tests/xiyou_ui_skin.tscn` **111/111**、`tests/xiyou_alien_hide.tscn` **77/77**、`tests/xiyou_flow.tscn` **50/50**、`tests/xiyou_ui_input.tscn` **29/29**、`tests/xiyou_input_handled.tscn` **10/10** 全部通过。
- **云端选测（`--affected`）**：
  - 提交 `fab22fc333`（分支 `ci/luiluu/xa-t786`，基准 `4ffa07e5c03dc053dc263508f1efb0040d0674c5`）：**9 个场景、1 片全部通过**，最长一片 5.5 分钟。
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48298964102
  - （首轮选测提交 `3334c614d8` 145 场景、2 片全部通过：[run 48288213690](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48288213690)；按 Kyo 12-09 新定，全量云端改由总装合批统一跑。）

### 零明文码核对

- 对 `git diff main..HEAD` 与 `git log main..HEAD` 逐字符扫描本机私密文件原文及其大小写变体：0 命中（`SECRET_LEAK_CHECK=CLEAN`）。
- 仓库 `modes/xiyou/redeem_codes.json` 仅存 2 条 64 位 SHA-256 哈希；测试代码与全部 5 张交付截图仅使用假码 `THU5-HAMM-ER28-67XY`、`XK05-HAMM-ER28-67K0`、`ABCD-2345-EFGH-6789`、`ONCE-GIFT-2867-TEST`。

### 测试与验证

- **语法检查**：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` → 1389 个 `.gd`，0 个问题。
- **发行空壳检查**：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → 退出码 0（102 个脚本，1087 个函数都有）。
- **工具快速回归**：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → 25/25 全部通过。
- **生成工具自测**：验证 `--from-file` 写入、`--check-file` 核对本机私密码返回 0、临时目录 `--out` 覆写 0644 文件后收紧至 `0o600` 且终端不输出码原文。
- **本机核心专项**（`--headless --audio-driver Dummy`，单实例串行）：
  - 新增 `tests/xiyou_t786_redeem_code.tscn`：**49/49 通过**（覆盖规范化与 Python 固定向量哈希、ISO 星期与跨年周边界、周四兑换锻造锤×5、非周四六天全拦截、同周二次拦截、换存档／新开档／删档重开同周拦截、下周四与跨年周四可兑且周号只追加、满包不吞次数、码错与空码、设备 ID 取不到／写盘失败／无封存密钥、文件翻字节／明文替换／拷自其他设备拒兑且不动原文件、一次性道具码、主菜单兑洪荒称号码、天启篇隐藏与拒兑、回退开关 `XRedeemCode.ENABLED = false`、旧／新皮肤主菜单交互与 `XRedeemDialog` 手机键盘与 `popup_cancel`）。
  - 既有回归：`tests/xiyou_honghuang_titles.tscn` **95/95**、`tests/xiyou_ui_skin_menu.tscn` **99/99**、`tests/xiyou_ui_skin.tscn` **111/111**、`tests/xiyou_alien_hide.tscn` **77/77**、`tests/xiyou_notice_options.tscn` **73/73**、`tests/xiyou_text_batch23.tscn` **28/28**、`tests/xiyou_flow.tscn` **50/50** 全部通过。
- **云端选测（`--affected`）**：
  - 提交 `3334c614d8`（分支 `ci/luiluu/xa-t786`，基准 `6d9136683cf27660a15ea27fd08e8ec9acd1b79f`）：**145 个场景、2 片全部通过**，最长一片 13.2 分钟。
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48288213690

### 交付截图（全部 5 张已入仓，全用假码）

- 旧皮肤主菜单「兑换码」入口：`00_项目管理/交付截图/luiluu_xa-t786/01_old_menu_entry.png`
- 旧皮肤兑换弹窗（假码周四兑换成功）：`00_项目管理/交付截图/luiluu_xa-t786/02_old_dialog_ok.png`
- 旧皮肤兑换弹窗（假码本周已兑提示）：`00_项目管理/交付截图/luiluu_xa-t786/03_old_dialog_used.png`
- 新皮肤主菜单「系统→兑换码」入口：`00_项目管理/交付截图/luiluu_xa-t786/04_new_menu_entry.png`
- 新皮肤兑换弹窗（假码非周四提示）：`00_项目管理/交付截图/luiluu_xa-t786/05_new_dialog_wrong_day.png`

## 优化登记草稿

| 编号 | 位置 | 原版表现 | 改动 | 依据 | 恢复方法 | 提出／实施 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/redeem_code.gd` `XRedeemCode.ENABLED`、`modes/xiyou/ui/redeem_dialog.gd`、`modes/xiyou/ui/menu.gd`、`modes/xiyou/ui/skin/ui_skin.gd` | （西游档新增）原版主菜单无统一兑换码入口，仅有大厅洪荒碑称号兑换入口 | 主菜单（新／旧皮肤）新增「兑换码」入口与支持手机键盘的通用输入弹窗；通用兑换码表 `redeem_codes.json` 统一承接洪荒称号码与每周四锻造锤码（Item 2867×5，按设备本地周四＋ISO 周号封存限领一次）；天启篇不显示入口且不可兑换 | D346 Kyo 12-09 事项 159（T786） | `XRedeemCode.ENABLED = false` | 小A（T786） | 保留 |

## 交接板

- 下一步：交小o 复核及小A·文字审后跑全量并合并进 `main`（进 0.05.02）。
- 用户试玩说明：主菜单新增「兑换码」入口，可在此兑换每周四锻造锤通用码（每周四每台设备限领 5 个锻造锤，直接入包，记得存档）以及洪荒称号兑换码（大厅洪荒碑旧入口保留）。
- 需要用户决定：无

## 进度账

- 西游档扩展功能（T786 主菜单兑换码入口＋每周四锻造锤码）：完成；不改动原版重制主进度百分比。

## 可优化（流程／工具／效率）

- 已做：扩展 `03_再刷重制_Godot/07_开发环境/洪荒兑换码.py` 为通用码登记／核对工具，支持 `--from-file` 直接读取本机 600 权限私密文件算哈希且不打印原文，避免手工复制码原文进终端历史（回退：`git checkout` 该脚本即可）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XHonghuangTitles.redeem` | 19 处（`git grep -nE '[^[:alnum:]_]redeem[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/honghuang_titles.gd' '03_再刷重制_Godot/01_Godot工程/tests/xiyou_honghuang_titles.gd'`） | 调用方 19 处逐处结论：`honghuang_titles.gd:430`（碑前 `redeem_flow`）及 `xiyou_honghuang_titles.gd` 18 处测试调用；本次仅把命中条目后的执行体抽为 `redeem_entry(s, entry)` 并由 `redeem` 直接调用，返回值与行为 100% 不变（`xiyou_honghuang_titles` 95/95 全过）。 |
| `XUiSkin.hide_rule` | 1 处（`git grep -nE '[^[:alnum:]_]hide_rule[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处逐处结论：`ui_skin.gd:1110`（`visible_items` 内部调用）；仅新增 `"redeem"` 规则分支（返回 `not XRedeemCode.on(s)`），不影响既有的 `"pet"`、`"alien"` 规则（`xiyou_ui_skin` 111/111、`xiyou_ui_skin_menu` 99/99 全过）。 |
| `XMenu.commands` | 10 处（`git grep -nE 'XMenu\.commands[[:space:]]*\(' -- '*.gd'`） | 调用方 10 处逐处结论：`xiyou_alien_hide.gd`（2 处，原版菜单列表对照已加回退开关守卫）、`xiyou_t786_redeem_code.gd`（3 处）、`xiyou_tianqi_e2e.gd`（1 处，天启档不受影响）、`xiyou_tianqi_pet_hide.gd`（3 处，仅查 `pet`/`zhenqi`）、`xiyou_ui_skin_menu.gd`（1 处，动态取长度）；在天启篇与 `XRedeemCode.ENABLED = false` 时返回列表与改前完全一致。 |
| `XMenu.run_command` | 4 处（`git grep -nE '[^[:alnum:]_]run_command[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：`menu.gd:434`、`skin_main_menu.gd:548`、`xiyou_item_transfer_no_talk.gd:194`、`xiyou_t752_step_encounter_stack.gd:153`；仅新增 `"redeem"` 分支打开 `XRedeemDialog`，其余指令分支零改动。 |
| 开关：`XRedeemCode.ENABLED` | 本单新增回退开关（默认 `true`） | 设为 `false` 时旧／新皮肤主菜单自动隐藏「兑换码」入口，`XRedeemCode.redeem` 拒绝兑换，已在 `xiyou_t786_redeem_code.gd` 与 `xiyou_alien_hide.gd` 断言覆盖。 |

## 本分支提交

- `e9f5cbe12` T786：西游档主菜单「兑换码」入口＋通用兑换码模块与每周四锻造锤码
- `3334c614d` Merge branch 'main' into luiluu/xa-t786
- `4ffa07e5c` T786：补齐交付单 luiluu_xa-t786.md（含玩家可见文字表、5 张假码截图与云端 145 场景选测通过 run 48288213690）
- `fab22fc33` T786 R1：修复兑换框吞键（X/K/小键盘0）与 Esc 一次关窗、补校验重试/本机周提示并去旧文案西游字样
- （R1 交付单更新提交附后）
