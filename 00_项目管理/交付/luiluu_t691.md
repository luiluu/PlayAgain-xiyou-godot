# 交付：luiluu/t691

- 车道／工作者：小A（Gemini 4 Neon＋high，职级 P8）· T691 天启篇奥尔夫尼台词去捕捉网＋丹房仙丹换方案 A 实装
- 状态：可合并
- 公共规矩 v1.8＋附则 A
- 基线：`main` `91b524c7f`
- 依据：Kyo 12-04 事项 129（来源 `luiluu/t688` 交付单两问；Kyo 12-04 拍板丹房选方案 A）

## 变更记录草稿

## 2026-12-04 【小A·T691·未经审查】天启篇奥尔夫尼开档台词查重核实＋丹房偷仙丹换方案 A 实装（dev.待定）

- **奥尔夫尼开档台词去捕捉网（查重核实，零重复改码）**：
  - 核查 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_hall_text.gd:32-36`（T133，O-561，已合入 `main`）：`XTianqiHallText.MSG_RULES[1]` 已通过 `mv_event_core.gd:276` 在运行时改写 `Map004` EV1 Page 0 与 Page 1 开档台词，由 `XTianqiHallText.on(s)`（`ENABLED and s != null and XTianqi.active(s)`）守卫；天启篇实机显示为「又来一位新面孔。想打听什么可以来问我，不过路还得你自己走。这点精魂先拿着。」，不含「捕捉网」与模式名；Page 2／3 亦已改完；西游档原句不动。全仓复扫无残留。
- **丹房（Map181）偷仙丹换方案 A 实装（Kyo 12-04 拍板）**：
  - 在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_orbs.gd`（`XTianqiOrbs.patch_map` → `_patch_danfang`）中，针对天启篇读入 `Map181` 缓存副本时替换 `EV2` 清风（Page 0）、`EV3` 明月（Page 0）、`EV4` 天尊投影（Page 0～3）共 6 处胜后 1/101 彩蛋：
    - `EV2` 清风（原 `1726 养神丹 ×1`）、`EV3` 明月（原 `1727 融灵丹 ×1`）→ `126` 换成 `2531 宝珠残片 ×33`，紧跟 `355` 吐司换成 `丹炉余烬里摸出了 33 枚宝珠残片！`；
    - `EV4` 天尊投影 Page 0～3（原 `1728 破厄丹 ×1`）→ `126` 换成 `3031 神秘珠·太初 ×1`，紧跟 `355` 吐司换成 `趁乱从丹炉里摸出一颗神秘珠·太初！`。
  - 守卫与回退：独立回退开关 `XTianqiOrbs.DANFANG_REWARD := true`（与 `XTianqiOrbs.TABLE` 正交独立），并由 `XTianqi.active(XState.current)` 守卫；不改 `generated/maps/Map181.json`，换档由 `XTextFix.sync_mode()` 清地图缓存重读，西游档零改动。
  - 吐司文字不含「天启篇」「西游档」「仙丹」字样，与实际入包物品和数量完全一致，不再出现「偷到仙丹」但背包空手（**玩家可见文字待换家文字审**）。
  - 新增专项测试 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_t691.gd`（61/61 通过），覆盖全 6 处真执行（实际入包＝弹窗＝吐司提示）、`DANFANG_REWARD` 与 `TABLE` 独立性、西游档原样对照。
- 玩家可见：天启篇 26 层丹房击败清风、明月或天尊投影触发 1% 彩蛋时，不再提示偷取到无法入包的仙丹，改为直接获得 33 枚宝珠残片（清风／明月）或 1 颗神秘珠·太初（天尊投影）并显示对应提示。

## 验收

1. ✓ **天启篇奥尔夫尼开档台词不再提捕捉网（`XTianqi.active` 守卫，西游档原句不动）**：已核实由 T133（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_hall_text.gd:32-36`，O-561）在 `main` 落地，全仓无残留，`xiyou_tianqi_hall` 74/74、`xiyou_tianqi_t688` 233/233 通过。
2. ✓ **丹房方案 A 实装（Map181 EV2～EV4 的 126 发奖与紧跟 355 吐司同步替换，实际入包＝提示）**：`XTianqiOrbs._patch_danfang`（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_orbs.gd:433-468`）替换全部 6 处（EV2 p0、EV3 p0 → `2531 ×33`；EV4 p0～p3 → `3031 ×1`）及紧跟 `355` 吐司，专项 `xiyou_tianqi_t691` 逐页真跑 `MVInterpreter` 验证实际入包数＝`treasure_popup`＝吐司文案（61/61 通过）。
3. ✓ **西游档零改动＋仅在 `XTianqi.active` 下生效**：不改 `Map181.json`，`XTianqiOrbs._patch_danfang` 由 `DANFANG_REWARD and st is XState and XTianqi.active(st)` 守卫；`xiyou_tianqi_t691` 与 `xiyou_tianqi_t688` 均有西游档对照（1726～1728 照旧入包、照旧弹原吐司）。
4. ✓ **吐司文字规范**：两条新吐司（`丹炉余烬里摸出了 33 枚宝珠残片！`、`趁乱从丹炉里摸出一颗神秘珠·太初！`）均不含「天启篇」「西游档」字样，已标**待换家文字审**。

## 玩家可见文字（待换家文字审）

以下为本单新增玩家可见吐司文案（均在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_orbs.gd:35-39`），不含模式名，**待换家文字审**：
- EV2 清风／EV3 明月：`丹炉余烬里摸出了 33 枚宝珠残片！`（对应实际入包 `2531 宝珠残片 ×33`）
- EV4 天尊投影（Page 0～3）：`趁乱从丹炉里摸出一颗神秘珠·太初！`（对应实际入包 `3031 神秘珠·太初 ×1`）

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiOrbs.patch_map` | 生产 1 处（`modes/xiyou/core/xdb.gd:311`）；同名 `patch_map` 全仓调用 14 处（`git grep -nE '[^[:alnum:]_]patch_map[[:space:]]*\(' -- '*.gd'`，其余 13 处属其他类） | 函数签名保持 `(map_id: int, data) -> void` 不变（仅将未用参数 `_map_id` 改名 `map_id`）。非 181 号图完全走原逻辑；181 号图仅在 `DANFANG_REWARD` 开启且 `XTianqi.active(XState.current)` 为真时进入 `_patch_danfang` 改缓存副本，西游档及关开关时零影响；旧宝珠换残片逻辑照旧受 `on()`（`TABLE`）控制 |
| `XTianqiOrbs.DANFANG_REWARD`（新增独立回退开关） | 仅本文件 `_patch_danfang` 与专项 `tests/xiyou_tianqi_t691.gd` 共 2 处 | 默认 `true`；设 `false` 回退 Map181 原事件（专项已测回退值）；与 `XTianqiOrbs.TABLE` 正交独立，互不影响 |

## 验证

- **本机专项**（前台，`--headless --audio-driver Dummy`，临时 `HOME`）：
  - `xiyou_tianqi_t691`：`61/61` 通过（覆盖 Map181 EV2～EV4 全 6 页读图与 `MVInterpreter` 真执行、实际入包＝弹窗＝吐司、无禁忌词、`DANFANG_REWARD = false` 回退、`TABLE = false` 正交独立、西游档原样对照）。
  - `xiyou_tianqi_t688`：`233/233` 通过。
  - `xiyou_tianqi_hall`：`74/74` 通过（含 `live_ev1_p0_t133` 与全页扫描 `npcs_no_xiyou_leaks`）。
  - `xiyou_tianqi_orbs`：`56/56` 通过。
- **静态与发行检查**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1330 个 `.gd`，0 个问题，通过。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（99 个脚本，1005 个函数都有）。
- **云端选测**：
  - 提交 `0ee2e7be64`（`ci/luiluu/t691`，基准 `85cbd702e54311faaea95583f96b7e669a7096ff`），727 个场景、16 片，最长一片 18.0 分钟，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47419230299 。
  - 结果：**723/727 通过**（含 `xiyou_tianqi_t691.tscn`、`xiyou_tianqi_t688.tscn`、`xiyou_tianqi_hall.tscn`、`xiyou_tianqi_orbs.tscn` 全部通过）。
  - 失败 4 个场景（`xiyou_floor_run.tscn`、`xiyou_floor_run_b.tscn`、`xiyou_floor_run_c.tscn`、`xiyou_flow.tscn`）经下载日志核实为**同一既有跨日基线问题，与 T691 无关**：`XFest` 冠军庆典（`modes/xiyou/core/fest.gd:16-20`，`START = "2026-11-16"`，`DAYS = 15`，`GRACE_DAYS = 3`）于 2026-12-03 结束，今日 2026-12-04 起 `XFest.visible()` 变为 `false`，新档 `flags` 不含 `fest_champion`，而读档过程往 `flags` 写入了空的 `"fest_champion": {}`，导致 4 处存档往返比对失败（`f1_load_state_same`／`f13_load_state_same`／`f21_load_state_same`／`save_roundtrip`）。本单遵守边界不越界改 `fest*`。
  - 注：推产物时提示总装正在合并 `luiluu/t602`、`generated/` 沿用快速补齐副本；本单不改转换器与切片。
- **截图**：无（未改动界面布局，仅改写事件发奖与吐司文字；交付单不列截图）。

## 交接板

- 下一步：
  1. 两条丹房吐司文字过换家文字审；
  2. 另单修复 `XFest` 在 2026-12-04 庆典结束后读档写入空 `flags.fest_champion: {}` 导致的 4 个存档往返基线测试失败。
- 用户试玩说明：天启篇开档奥尔夫尼台词已不含捕捉网；26 层丹房击败清风、明月、天尊投影触发 1% 彩蛋时，分别直接获得 33 枚宝珠残片或 1 颗神秘珠·太初并弹出对应提示。
- 需要用户决定：无（丹房方案 A 已由 Kyo 12-04 拍板）。

## 进度账

- T691 天启篇奥尔夫尼台词去捕捉网＋丹房仙丹换方案 A 实装：0% → 100%（T133 查重核实通过；丹房方案 A 实装＋`xiyou_tianqi_t691` 61/61、`xiyou_tianqi_t688` 233/233、`xiyou_tianqi_hall` 74/74、`xiyou_tianqi_orbs` 56/56、云端选测 723/727 通过，余 4 项为 12-04 `XFest` 跨日基线问题）。

## 可优化（流程／工具／效率）

- 建议（归西游／庆典维护单）：`modes/xiyou/core/fest.gd` 冠军庆典于 2026-12-03 结束后，读档路径无条件在 `flags` 中创建了空表 `"fest_champion": {}`，导致 `xiyou_flow`、`xiyou_floor_run`、`xiyou_floor_run_b`、`xiyou_floor_run_c` 存档往返比对自 2026-12-04 起全量报红；建议读档迁移时仅在已有 `fest_champion` 键或确有数据迁移时才写回，避免空键污染 `flags`。

## 本分支提交

- `674167853` T691 交付单：奥尔夫尼开档台词查重核实（T133已改）＋丹房仙丹换奖励三套方案
- `0ee2e7be6` T691 实装天启篇丹房方案 A：Map181 EV2～EV4 仙丹换宝珠残片/神秘珠·太初与同步吐司＋专项 xiyou_tianqi_t691
- 交付单更新提交见 `git log`
