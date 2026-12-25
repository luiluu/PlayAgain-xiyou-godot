# 交付：luiluu/t921

- 车道／工作者：T921 卡四 灭龙之荒魂掉落与咩咩子棘王进阶（初版 `d0f9d5565` 由 cc 起草，本单由小A `gemini-4-neon+high` 接手审查加固、补专项、反证、西游档对照、双端截图与收尾，顺手收 T920 复核 P3-1／P3-2；公共规矩 v1.12＋附则 A）
- 状态：可合并
- 范围：灭龙之荒魂（3425）掉落、保底、雾火与稀有掉落特效；奉神老妪「进阶」页咩咩子棘王进阶、危险确认框、原子结算与自动存档、棘王演出；T920 复核 P3-1／P3-2 测试加固。本单只在 `b3e99a0ba`（T918～T920 核过点）之上新增提交，未改写历史、未改动 T918～T920 游戏代码。

## 变更记录草稿

## 2026-12-25 【小A·T921·未经审查】灭龙之荒魂掉落和咩咩子棘王进阶（dev.待定）

- 启封新增表外物品「灭龙之荒魂」（3425）：只从 19 层副本「古龙祭坛」（地图 54）最终首领普拉顿（敌群 221）在副本内掉落，借用同一敌群／地图的七首之龙与七印祭坛不掉。按副本四档每趟攒 1／2／3／4 点进度、每点 0.25% 直接出、满 400 点必出（王者最多 100 趟）；不吃掉率和难度加成；换档、败退、离开不清零；咩咩子未开放、不在队、已有（含方桌仓库，清掉后会接着掉）、已进阶都不掉；读档重打结果一致。掉出时播黑紫雾火动画再接 2 档稀有掉落特效（与进阶石同档）。
- 奉神老妪「进阶」页给咩咩子加一阶棘王进阶：50 级、精魂 100,000（启封第一阶现行价）、灭龙之荒魂 ×1；49 级、缺钱、缺荒魂、荒魂在仓库均明确提示且不动存档。确认框设为危险操作默认停「取消」；取消、返回、点框外不扣东西；连点只扣一次；同步完成写棘王、扣精魂、扣荒魂、换技能、换万龙头骨图标与卡面（身上／背包／仓库同步）并写自动存档后再播 1.5 秒棘王演出与新技能卡，跳过演出或演出中途读档均不丢不重扣。棘王只认存档 `flags.tianqi.miemiezi.king` 一处，不另记 `actor_advance`。
- 咩咩子尚未开放，正常玩家看不到入口、掉落与提示；西游档无 3425、古龙祭坛不掉、进阶页与战斗逐字节不变。顺手收口 T920 复核测试小项（P3-1 点框外判空、P3-2 显式开孔实镶宝珠）。

## 交接板

- 下一步：派 cc 核查 T921（提交 `d0f9d5565..HEAD`，含 T920 复核 P3-1／P3-2 测试小修）；T918～T920 仍可按 `b3e99a0ba` 单独先合。
- 用户试玩说明：无（咩咩子未开放）。
- 需要用户决定：无。

## 进度账

- 无变化

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XAdvance.rank`／`row`／`missing`／`advance` | `modes/xiyou/core/advance.gd` 内 4 处转发到 `XTianqiMiemieziSoul` | 只在 `XTianqiMiemieziSoul.owns(s, actor_id)`（启封档且咩咩子已开放）或 `item_id == 3425` 时走新分支；其余角色与西游档恒走原路 |
| `XDungeon.battle_finished` | 2 处：`mv_interpreter.gd` 指令 301、`tianqi_trim.gd` 牢妲（`git grep -nE 'XDungeon\.battle_finished *\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 胜利后多调 `XTianqiMiemieziSoul.after_run`；只认地图 54、敌群 221、副本内且不在七印祭坛（`XTianqiQiyin.current() == ""`）；牢妲、七首之龙、七印祭坛与西游档均早退 |
| `XActorAdvancedScene` | 奉神老妪进阶页（`modes/xiyou/ui/actor_advanced.gd`） | 只在 `_king_row()`（未进阶的咩咩子）为真时开危险确认框并走 `_king_confirm()`（结算→自动存档→演出）；新增 `show_layer` 态防护与 `_close_confirm()` 立即 `close()` 弹窗防同帧连点，其他角色与西游档行为不变 |
| `XTianqiAwakenShow` | `ui/tianqi_awaken_page.gd`、`ui/actor_advanced.gd` | 新增 `kind == "king"` 演出分支（吞荒魂＋竖金属刺），原 `red`／`alien` 不变 |
| `XTianqiFukongParts.ITEMS` | `modes/xiyou/core/tianqi_fukong_parts.gd` | 增补 `SOUL := 3425`，只在启封档经 `XDB.rec` 读得到；`xiyou_tianqi_fukong_parts` 重跑 95/95 通过 |
| `XDropFx` 规则表 | `modes/xiyou/tianqi_data/drop_fx.json` | 顶层 `tiers` 与 `v10.tiers` 均补登记 `"item:3425": 2`，与进阶石同属 2 档 |
| `XTianqiMiemieziSoul.ENABLED` | 本模块总开关（默认 `true`） | 设为 `false` 时不掉落、不接管进阶行，完整回退 |

## 初版审查与加固记录（`d0f9d5565` 之上）

接手通读 `d0f9d5565` 对照设计稿核出并补齐 5 处边界：
1. `modes/xiyou/core/tianqi_miemiezi_soul.gd`：`after_run` 增加 `XTianqiQiyin.current() != ""` 双重隔离，确保借用 Map054 的七印祭坛与默印里副本任何途径都不会触发荒魂掉落。
2. `modes/xiyou/core/tianqi_miemiezi_soul.gd`：`XTianqiSoulWisp.play` 回调增加 `is_same(s, XState.current)` 守卫，防 1.3 秒雾火动画期间读档或回标题后拿旧档发稀有掉落特效。
3. `modes/xiyou/core/tianqi_miemiezi_soul.gd`：`advance` 入口补全 `a == null or not owns(s, a.actor_id)` 与 `row(s) == null` 显式校验。
4. `modes/xiyou/ui/actor_advanced.gd`：`_close_confirm()` 中立即调 `skin.dialog.close()`（置 `_spent = true`）并在 `dlg.chosen`／`dlg.cancelled` 回调及 `ok()`／`cancel()` 加 `mode != "confirm"` 与 `show_layer != null` 守卫，堵住 `queue_free()` 帧末前的同帧连点透传。
5. `modes/xiyou/tianqi_data/drop_fx.json`：顶层 `tiers` 同步补 `"item:3425": 2`，确保 `TIANQI_SEPARATE_RULES` 回退时荒魂仍为 2 档。

## 核对项

- `XTianqiMoney.advance_gold(s, 0)`：已核对 `modes/xiyou/tianqi_data/money_table.json`（`"advance": {"gold": [100000, 300000, 600000, 1000000]}`）并实测，`advance_gold(s, 0) == 100000`（不乘难度价格倍数），且金钱重构开关关闭时兜底常量 `GOLD` 亦为 `100000`，符合设计 10 万。

## 验证

- 新专项：`tests/xiyou_tianqi_miemiezi_soul.tscn` **94/94**（0 警告、0 SCRIPT ERROR）。覆盖荒魂物品与 2 档特效、四档进度与满 400／王者第 100 趟必出、换档／败退／离开不清零、不吃掉率与难度加成、七首之龙与七印祭坛隔离、证道助力位在队、仓库持有／清仓恢复、读档重打 60 趟一致、真实 `Map054 EV15` 副本事件、49 级／缺钱／缺荒魂／仓库荒魂／非当前档／二次进阶全拒、头骨身上／背包／仓库三位置同步、挂真实 `XMapScene` 的确认框默认停取消／返回键／点框外／同帧连点只扣一次／演出前写自动存档与中途读回一致／跳过演出进技能卡与收起、西游档无改动。
- 反向验证：`03_再刷重制_Godot/04_验证/反向验证清单/xiyou_tianqi_miemiezi_soul.json` **20/20 全部咬住**（单 Godot 串行实跑，全部精确报红并字节还原；修正第 15 条为「49级也能进阶」并加固 `_test_ui` 判空后，补跑第 15／17／20 条均 0 脚本错误精准报红）。
- T920 复核小修验证：`tests/xiyou_tianqi_fukong_forge.tscn` **128/128**（含 P3-1 点框外判空、P3-2 显式开孔并实镶 451 号宝珠）。
- 相关专项回归（全部单 Godot 串行实跑，0 错误）：
  - `tests/xiyou_tianqi_fukong_parts.tscn` **95/95**
  - `tests/xiyou_actor_advanced.tscn` **35/35**
  - `tests/xiyou_tianqi_miemiezi_k4.tscn` **70/70**
  - `tests/xiyou_tianqi_fukong_relic.tscn` **74/74**
  - `tests/xiyou_drop_fx.tscn` **77/77**
- 西游档同种子对照：对比 `b3e99a0ba` 只读基线与当前工作树，3 支队（敌群 2、30、90）× 3 种子共 9 场战斗日志、进阶页数据（`rank`/`row`/`missing`）、古龙祭坛掉落与存档 JSON **逐字节完全一致**（临时脚本已删，未进仓）。
- 静态与门禁检查：
  - `语法检查.py`：全部脚本 0 问题（退出码 0）
  - `天启篇数据校验.py`：全部通过（退出码 0）
  - `发行空壳.py check`：151 个脚本，1593 个函数都有（退出码 0）
  - `交付自检.py`：见回执记录。
- 没跑云端：派单写明本机最多 1 个 Godot、不推云端。
- 没测：真安卓机物理返回键与系统切后台杀进程（专项在 headless 下通过 `ui_cancel` 与 `XPlatform.force_mobile = true`＋`XSave.load_auto()` 模拟验证）；演出连续帧播放观感（截图停在固定时刻核看）。

## 文字核对（小A 审定）

对照 `重制设定/启封文字优化/T930_新稿文字统一.md` 第三节与 `启封用词表.md`（v2.0）：
- T930 定稿逐字吻合：`灭龙之荒魂`、来历句、`荒魂在龙骸深处躁动（进度 %d/400）。`、`获得「灭龙之荒魂」。`、`消耗「灭龙之荒魂」×1，不可恢复。`。
- 自拟三句已审定通过：
  - `花费精魂 100,000。`（`tianqi_miemiezi_soul.gd`：中数空格与全角句号符合规范）
  - `咩咩子已成为棘王，习得以下技能`（`tianqi_miemiezi_soul.gd`：与 T920 芙空副标题同句式）
  - `用于咩咩子进阶。`（`tianqi_fukong_parts.gd`：与 T919 其余物品卡用途句同句式）
  - 仓库提示 `先把「灭龙之荒魂」从仓库取出来` 与 T920 同句式，已过审。

## 截图

`00_项目管理/交付截图/luiluu_t921/`，电脑 `1280_`（1280×720）与手机横屏 `phone_`（2340×1080）各 9 张，共 18 张：
- 掉荒魂雾火＋获得提示 `*_drop_wisp.jpg`
- 荒魂物品卡 `*_item_soul.jpg`
- 咩咩子进阶页（49 级＋仓库缺项 `*_advance_lack.jpg`、条件齐备 `*_advance_ready.jpg`、已进阶 `*_advance_done.jpg`）
- 危险确认框 `*_confirm.jpg`
- 棘王演出两帧（扑向吞噬 `*_show_1_gulp.jpg`、竖起金属刺 `*_show_2_spikes.jpg`）与新技能卡 `*_show_3_card.jpg`

截图脚本：`03_再刷重制_Godot/01_Godot工程/tests/t921_shots.tscn`（`t921_shots.gd`）。18 张均已逐张查看：文字、图标、危险红框默认停「取消」、演出雾火与金属刺、9 项新技能双列排版均清晰，双端无溢出、无截断、无遮挡。

## 本单提交（`b3e99a0ba` 之上）

- `d0f9d5565` WIP: T921 灭龙之荒魂掉落、棘王进阶（cc 初版）
- `f8b845598` T920 复核测试收尾：修点框外判空（P3-1）与显式开孔实镶宝珠（P3-2）
- 后续收尾提交：T921 代码加固、专项、反证清单、双端截图与交付单
