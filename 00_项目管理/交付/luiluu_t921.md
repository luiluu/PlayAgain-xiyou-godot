# 交付：luiluu/t921

- 车道／工作者：T921 卡四 灭龙之荒魂掉落与咩咩子棘王进阶（初版 `d0f9d5565` 由 cc 起草，小A `gemini-4-neon+high` 接手审查加固、补专项、反证、双端截图、顺手收 T920 复核 P3-1／P3-2，并按 `T921_复核.md` 合入 `1a9f7b8d0` 完成 P2-1～P2-3、倒下拦截及 P3-1～P3-5 全部返修；公共规矩 v1.12＋附则 A）
- 状态：可合并
- 范围：灭龙之荒魂（3425）掉落、保底、雾火与稀有掉落特效；奉神老妪「进阶」页咩咩子棘王进阶、新旧两套界面风格确认框、原子结算与自动存档、自适应身形的棘王演出；`XStatText` 非治疗「恢复」词排除；仓库提示「取出来」统一改为「取出」；读档／开新局清理 `XTianqiQiyin` 静态状态。

## 变更记录草稿

## 2026-12-25 【小A·T921·未经审查】灭龙之荒魂掉落和咩咩子棘王进阶（dev.待定）

- 启封新增表外物品「灭龙之荒魂」（3425）：只从 19 层副本「古龙祭坛」（地图 54）最终首领普拉顿（敌群 221）在副本内掉落，借用同一敌群／地图的七首之龙与七印祭坛不掉。按副本四档每趟攒 1／2／3／4 点进度、每点 0.25% 直接出、满 400 点必出（王者最多 100 趟）；不吃掉率和难度加成；换档、败退、离开不清零；咩咩子未开放、不在队、已有（含方桌仓库，清掉后会接着掉）、已进阶都不掉；读档重打结果一致；换档／开新局自动清掉七印祭坛运行态标记。掉出时播黑紫雾火动画再接 2 档稀有掉落特效（与进阶石同档）。
- 奉神老妪「进阶」页给咩咩子加一阶棘王进阶：50 级、精魂 100,000（启封第一阶现行价）、灭龙之荒魂 ×1；49 级、缺钱、缺荒魂、荒魂在仓库、咩咩子倒下均明确提示且不动存档。新界面与原版界面风格的确认框均写清消耗与「不可恢复」且默认停取消；取消、返回、点框外不扣东西；连点只扣一次；同步完成写棘王、扣精魂、扣荒魂、换技能、换万龙头骨图标与卡面（身上／背包／仓库同步）并写自动存档后再播 1.5 秒棘王演出（棘刺与落点按战斗图可见像素高度自适应贴身）与新技能卡，跳过演出或演出中途读档均不丢不重扣。棘王只认存档 `flags.tianqi.miemiezi.king` 一处，不另记 `actor_advance`。
- 启封自动标色（`XStatText`）排除「不可恢复」「无法恢复」「不能恢复」「不恢复」「恢复后再来」「恢复默认」「恢复原样」「恢复生效」「请恢复……」等非治疗用法，真正治疗／回复词照旧标绿，西游档标色逐字不变；仓库提示统一改为「请先从仓库取出……」（咩咩子、芙空、奈叶三处同步）。
- 咩咩子尚未开放，正常玩家看不到入口、掉落与提示；西游档无 3425、古龙祭坛不掉、进阶页与战斗逐字节不变。顺手收口 T920 复核测试小项（P3-1 点框外判空、P3-2 显式开孔实镶宝珠）。

## 交接板

- 下一步：由同一位 cc 核查 T921 返修增量（`d373373f9..HEAD`）。
- 用户试玩说明：无（咩咩子未开放）。
- 需要用户决定：无。

## 进度账

- 无变化

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XAdvance.rank`／`row`／`missing`／`advance` | `modes/xiyou/core/advance.gd` 内 5 处转发到 `XTianqiMiemieziSoul`（含倒下校验 `lack`） | 只在 `XTianqiMiemieziSoul.owns(s, actor_id)`（启封档且咩咩子已开放）或 `item_id == 3425` 时走新分支；其余角色与西游档恒走原路 |
| `XDungeon.battle_finished` | 2 处：`mv_interpreter.gd` 指令 301、`tianqi_trim.gd` 牢妲（`git grep -nE 'XDungeon\.battle_finished *\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 胜利后多调 `XTianqiMiemieziSoul.after_run`；只认地图 54、敌群 221、副本内且不在七印祭坛（`XTianqiQiyin.current() == ""`）；牢妲、七首之龙、七印祭坛与西游档均早退 |
| `XActorAdvancedScene` | 奉神老妪进阶页（`modes/xiyou/ui/actor_advanced.gd`） | 只在 `_king_row()`（未进阶的咩咩子）为真时开危险确认框（原版界面风格下也放宽确认窗写清消耗与「不可恢复」、默认停「否」）并走 `_king_confirm()`；新增 `show_layer` 态防护与 `_close_confirm()` 立即 `close()` 弹窗防同帧连点，其他角色与西游档行为及窗口尺寸逐像素不变 |
| `XTianqiAwakenShow` | `ui/tianqi_awaken_page.gd`、`ui/actor_advanced.gd` | 新增 `kind == "king"` 演出分支，按侧视战斗图第 1 格实际可见像素边界与缩放系数动态计算落点与刺根，不写死高度；原 `red`／`alien` 不变（双端复看通过） |
| `XStatText._WORDS` | `modes/xiyou/ui/skin/stat_text.gd` | `heal` 规则排除非治疗用法的「恢复」（`不可／无法／不能／不／请` 前缀及 `后再来／默认／原／为／生效／成长／对应／配套` 后缀），真正治疗／恢复词照旧标绿，西游档 `XStatText.on()` 为假逐字不变 |
| `XState._become_current` | `modes/xiyou/core/xstate.gd` | 读档／开新局切当前状态时顺带 `XTianqiQiyin.set_current("")`，清掉七印祭坛静态残留 |
| `XTianqiFukongForge`／`XTianqiJinranForge` | 芙空、奈叶法宝升阶仓库提示 | 统一由「先把……从仓库取出来」改为「请先从仓库取出……」，与咩咩子同句式，专项断言同步 |
| `XTianqiFukongParts.ITEMS` | `modes/xiyou/core/tianqi_fukong_parts.gd` | 增补 `SOUL := 3425`，只在启封档经 `XDB.rec` 读得到；`xiyou_tianqi_fukong_parts` 95/95 通过 |
| `XDropFx` 规则表 | `modes/xiyou/tianqi_data/drop_fx.json` | 顶层 `tiers` 与 `v10.tiers` 均登记 `"item:3425": 2`，与进阶石同属 2 档 |
| `XTianqiMiemieziSoul.ENABLED` | 本模块总开关（默认 `true`） | 设为 `false` 时不掉落、不接管进阶行，完整回退 |

## T921 复核返修逐条对照（`T921_复核.md`）

1. **合入 `batch/qifeng-1225c` `1a9f7b8d0`**：已无冲突合并（`29e4fa7f4`），获得 T934 新图；未动 `xiyou_actor_advanced` 的里德 `rows_count 494`（留给总装）。
2. **P2-1（`stat_text.gd`）**：全仓盘点所有玩家可见含「恢复」词组，用正则按词排除 `(?<!不可)(?<!无法)(?<!不能)(?<!不)(?<!请)恢复(?!后再来|默认|原|为|生效|成长|对应|配套)量?`；「不可恢复」「无法恢复」「不能恢复」「不恢复」「恢复后再来」「恢复默认」「请恢复成长记录」均不标绿，真正治疗／回复词照旧标绿，西游档逐字不变；在 `xiyou_tianqi_stat_text`（634/634）和 `xiyou_tianqi_miemiezi_soul` 均补断言。
3. **P2-2（`tianqi_awaken_show.gd`）**：新增 `_battler_metrics(name, max_h)` 动态扫描 `sv_actors` 第 1 格非透明可见高度（新图 `TianqiMiemiezi_SV` 实测可见高 103px），按 `h` 比例定位 `mouth = base_y - h * 0.60`（62px）、刺根 `base_y - h * 0.48`（49.4px）、半径 `h * 0.21`（21.6px）、刺长 `h * (1.16 + 0.17*(i%2))`、半宽 `h * 0.068`（7px）。双端高清复看棘刺贴身、头顶无黑半圆，芙空红光／异化中段均正常。
4. **P2-3（`actor_advanced.gd`）**：界面风格选「原版」时，启封未进阶咩咩子的 `confirm_win` 切为居中 `KING_CONFIRM_RECT`（540×208）并逐行画出 `confirm_body`（「消耗「灭龙之荒魂」×1，不可恢复。」＋「花费精魂 100,000。」），默认停「否」（`confirm_index = 1`），点击行号动态跟随 `_confirm_lines().size()`；西游档与其他角色保持 `CONFIRM_RECT` 与原样逐像素不变。
5. **倒下拦截（P3-2）**：`XTianqiMiemieziSoul.lack` 拦截倒下并返回 `"咩咩子已倒下，恢复后再来"`，接入 `XAdvance.missing`；不加不在队提示（名单已过滤）。
6. **P3-1／P3-3／P3-4／P3-5 全收**：
   - P3-1：`XState._become_current` 清理 `XTianqiQiyin.set_current("")`，补读档与开新局清理断言。
   - P3-3：`xiyou_tianqi_miemiezi_soul` 补固定种子 `roll ∈ [0.01, 0.02)` 必不出与 `roll < 0.01` 必出断言，新增反证「每点几率翻倍」精准咬住。
   - P3-4：演出开着时挂 `sc.closed` 监听并断言调 `sc.cancel()` 后未发 `closed`，新增反证「演出开着时cancel不拦」精准咬住。
   - P3-5：咩咩子、芙空、奈叶三处仓库提示统一改为「请先从仓库取出……」，同步更新 `xiyou_tianqi_fukong_forge` 与 `xiyou_tianqi_miemiezi_soul` 断言。

## 验证

- 新专项：`tests/xiyou_tianqi_miemiezi_soul.tscn` **102/102**（0 警告、0 SCRIPT ERROR）。
- 反向验证：`03_再刷重制_Godot/04_验证/反向验证清单/xiyou_tianqi_miemiezi_soul.json` **24/24 全部咬住**（原有 20 条全咬住＋本轮新增 4 条「每点几率翻倍」「演出开着时cancel不拦」「倒下不拦」「原版确认窗不写消耗与不可恢复」全部 0 错误精准报红）。
- 相关专项回归（合并 `1a9f7b8d0` 后全部单 Godot 串行实跑，0 错误）：
  - `tests/xiyou_tianqi_stat_text.tscn` **634/634**
  - `tests/xiyou_tianqi_fukong_forge.tscn` **128/128**
  - `tests/xiyou_tianqi_fukong_parts.tscn` **95/95**
  - `tests/xiyou_tianqi_fukong_face.tscn` **88/88**
  - `tests/tianqi_jinran_t839.tscn` **42/42**
  - 初版已验且本轮未碰相关逻辑：`xiyou_tianqi_miemiezi_k4` 70/70、`xiyou_tianqi_fukong_relic` 74/74、`xiyou_drop_fx` 77/77；西游档 9 场同种子对照与 `b3e99a0ba` 逐字节一致。
  - `xiyou_actor_advanced`：合入 `1a9f7b8d0` 后存在 T915 里德 4 行的 `rows_count 494`（派单明确由总装处理，未动）。
- 静态与门禁检查：
  - `语法检查.py`：0 问题（退出码 0）
  - `天启篇数据校验.py`：全部通过（退出码 0）
  - `发行空壳.py check`：152 个脚本，1644 个函数都有（退出码 0）
  - `交付自检.py`：见回执记录。
- 没跑云端：派单要求本机最多 1 个 Godot、不推云端。
- 没测：真安卓机物理返回键与系统切后台杀进程（headless 模拟验证）；演出连续帧播放观感（固定帧截图核看）。

## 截图

`00_项目管理/交付截图/luiluu_t921/`，电脑 `1280_`（1280×720）与手机横屏 `phone_`（2340×1080）各 12 张，共 24 张（全部用合入 T934 新图后的最终代码重截并放大核看）：
- 掉荒魂雾火＋获得提示 `*_drop_wisp.jpg`
- 荒魂物品卡 `*_item_soul.jpg`
- 咩咩子进阶页（49 级＋仓库新文案 `*_advance_lack.jpg`、条件齐备 `*_advance_ready.jpg`、已进阶 `*_advance_done.jpg`）
- 两种界面风格确认框：新界面 `*_confirm.jpg`（「不可恢复」无绿字、默认停取消）、原版风格 `*_confirm_classic.jpg`（写清消耗与「不可恢复」、无绿字、默认停「否」）
- 棘王演出三帧：扑向吞噬 `*_show_1_gulp.jpg`、竖起金属刺 `*_show_2_spikes.jpg`（棘刺贴住咩咩子新图身形，头顶无黑半圆）、新技能卡 `*_show_3_card.jpg`
- 芙空升阶演出中段：红光 `*_fukong_red_mid.jpg`、异化 `*_fukong_alien_mid.jpg`

截图脚本：`03_再刷重制_Godot/01_Godot工程/tests/t921_shots.tscn`（`t921_shots.gd`）。

## 本单提交（`b3e99a0ba` 之上）

- `d0f9d5565` WIP: T921 灭龙之荒魂掉落、棘王进阶（cc 初版）
- `f8b845598` T920 复核测试收尾：修点框外判空（P3-1）与显式开孔实镶宝珠（P3-2）
- `d373373f9` T921 灭龙之荒魂和棘王进阶收尾：代码加固、专项、20条反证、双端截图与交付单
- `29e4fa7f4` Merge commit `1a9f7b8d0` into `luiluu/t918`
- 最终返修提交：T921 复核返修（P2-1～P2-3、倒下拦截、P3-1～P3-5、双端 24 张重截与交付单更新）
