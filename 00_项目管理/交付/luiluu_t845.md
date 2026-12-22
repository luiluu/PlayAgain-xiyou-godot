# 交付：luiluu/t845

- 车道／工作者：T845 启封称号／小A（gemini-4-neon-high）；R1 收尾：cc（claude-sonnet-5-6＋medium）
- 状态：可合并（待小A 复核 R1）

## 变更记录草稿

## 2026-12-22 【小A·未经审查】T845 启封称号：25 条零数值跨档称号与存档列表、大厅头顶、选线显示（dev.待定）

- 玩家可见：启封篇新增 25 枚纯外观跨存档称号（四条线×五档难度通关称号、全弱者通关、七号齐鸣、七印集齐、五件七印神器集齐与骑士无伤），全部不加任何数值；证道通关称号带专属圣金流光；佩戴称号现可在存档列表、方桌大厅头顶与选线画面中直接看见。
- 新增 `XTianqiTitles`（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_titles.gd`，开关 `XTianqiTitles.ENABLED` 可回退）：
  - 编号 `71～95`（避开原版 `1～30`、kyo 专属 `31`、庆典 `41～47`、洪荒 `51～53`、圣诞 `61～64`），记入全局 `XConfig.designations()`，全部零数值、跨存档共用；仅在天启篇存档（`XTianqi.active`）且非发行构建或 `XTianqi.RELEASE_OPEN == true` 时开放，西游档零改动。
  - 20 条四线×五档通关称号（`71～90`，草案叫法「已清除异化·<线名>线〔<档名>〕」）：36 层决战 `XTianqiLine.run_final` 胜利即时解锁；4 条证道通关称号（`75/80/85/90`）带专属 `FLOW_ZHENGDAO` 圣金炽辉流光与暖金呼吸描边，最显眼。
  - 5 条挑战称号（`91～95`，名字 Kyo 12-22 定，D483）：
    - `91`「负归无名」：36 层全弱者通关（`XTianqiWeakClear.reward`）。
    - `92`「七卷之主」：出战 4 人学齐七卷号卷（`XTianqiTrumpet.start` 开战时发；地图空闲时对已学齐的档补发）。
    - `93`「印灵」：七印七套（42 件）全部揭齐（`XTianqiQiyinLook.note`）。
    - `94`「神兵归」：五件七印神器全部入手（单档或跨存档累计 `XConfig.tianqi_artifacts`）。
    - `95`「小小骑士，可笑可笑」：36 层四骑士本体战获胜且全程没被骑士打掉血、无人阵亡（D484：中毒、灼烧这类持续掉血算受伤，自己技能扣血不算；护盾全吸收算无伤；生存战、35 层影子不触发）。
  - 91～95 达成提示：和通关称号一样弹对话框「获得称号：X」；战斗里达成的回到地图空闲时才弹，只弹一次（挂机中、菜单开着时先留着）。待弹名单只在内存里，弹出前退出游戏就不再弹（称号本身已记下）。
  - 全部条件幂等去重、不重复发；大厅空闲每 30 帧由 `XMapScene._check_honghuang_clear` 调 `XTianqiTitles.check_idle` 自动补发老天启档已达成的称号并弹 toast。
  - 原版 30 条与老存档已解锁的称号全部保留、照常选用。
- 三处界面显示佩戴称号（均只对天启档生效，西游档零改动）：
  - 存档列表：新界面 `XSkinSavePage` 左列表每格显示称号色紧凑小标（如「战·证道」「负归无名」；95 号放不下，用短写「可笑可笑」），有小标时地名不再接在后面（地点看右牌大标题），右大牌新增「称号」行带图标＋全名＋证道流光；旧界面 `XSaveScene` 右信息窗与左列表同步显示天启档佩戴称号。
  - 大厅头顶：`XDesignationPlate` 接入 `XTianqiTitles` 证道专属圣金流光与暖金呼吸描边（画面特效关时停静态帧）。
  - 选线画面：`XTianqiLineCards` 右上角安全区显示当前佩戴称号胶囊铭牌（带图标、颜色与证道流光，避开顶部居中成就弹窗、不压主标题与竖卡，宽屏自适应）。
- 并行冲突规避：未改动 `tianqi_ledger.gd`、词条表、`skill_rework.json`、`battle_logic.gd`（与 T826、T838、T830-C1 零冲突）。
- 实机验收截图（均已入仓，`00_项目管理/交付截图/luiluu_t845/`）：
  - `01_save_list_titles.png`／`01_save_list_titles_1600x720.png`：存档列表（文件 1「战·证道」、2「负归无名」、3 西游档、4「可笑可笑」）。
  - `05_save_card_knight.png`：95 号右牌全名。
  - `02_hall_plate_zhengdao.png`：大厅头顶名牌对照（单独名牌对照图，不是大厅实景）。
  - `03_line_cards_title.png`：选线画面证道铭牌；`04_line_cards_knight.png`／`04_line_cards_knight_1600x720.png`：选线画面 95 号长名。
  - 称号选择菜单没截图：它是原版选项窗按最长项定宽，95 号（9 字）比 71～90 号通关称号（13 字）短。
- R1 验证（cc）：`xiyou_tianqi_titles` 1280×720、1600×720 两种窗口各 80/80（含真地图上提示只弹一次；1280 有一次跑到截图阶段被限时结束、退出码 242、原因没查，原样重跑通过）；`语法检查.py` 0 问题；`发行空壳.py check`。下面小A 原来列的其余专项 R1 没重跑。
- 验证：
  - 没跑云端（按派单要求本机通过 `占槽.py` 跑通专项与受影响核心回归，全量云端留给合批）。
  - 静态与工具：`语法检查.py`（1497 个 `.gd` 0 问题）、`发行空壳.py check`（120 个脚本 1323 个函数，rc=0）、`天启篇存档登记.py`（rc=0）、`工具回归.py`（24/25 直接过，唯一需 HEAD 对齐的 `测试量数公共.py` 于代码提交后复跑 20/20 通过）。
  - 本机专项与受影响核心回归（全部串行占槽＋`--audio-driver Dummy`＋`perl alarm 600`）：
    - `xiyou_tianqi_titles` 73/73（全 25 称号条件、发行／证道／回退门控、零数值、原版 30 条与老档保留、西游零改动、三处 UI＋3 张截图）
    - `xiyou_designation` 24/24、`xiyou_designation_plate` 2/2、`xiyou_honghuang_titles` 95/95、`xiyou_xmas_achievements` 81/81、`xiyou_save_page` 42/42、`xiyou_config_transfer` 67/67、`xiyou_ui_skin` 111/111
    - `xiyou_ui_skin_3b` 42/42、`xiyou_tianqi_ending` 24/24、`xiyou_tianqi_weak_clear` 46/46、`xiyou_tianqi_trumpet` 161/161、`xiyou_tianqi_qiyin_art` 68/68、`xiyou_tianqi_qiyin_altar` 172/172、`xiyou_tianqi_horsemen` 96/96、`xiyou_tianqi_look` 59/59（干净配置下）、`xiyou_tianqi_qiyin_dragon_run` 89/89、`xiyou_tianqi_save` 82/82（共 18 场景 1334/1334 全绿）。

## 启封新称号清单（91～95 名字已定；71～90 带档名叫法仍是草案）

| 编号 | 类别 | 名称 | 图标号 | 视觉样式 | 获得条件 |
| --- | --- | --- | --- | --- | --- |
| 71～75 | 战争线通关×五档 | 已清除异化·战争线〔寻常／艰险／九死／炼狱／证道〕 | 310801 | 银蓝／天蓝／紫罗兰／烈焰橙／**圣金炽辉流光** | 对应难度击败 36 层战争骑士 |
| 76～80 | 饥荒线通关×五档 | 已清除异化·饥荒线〔寻常／艰险／九死／炼狱／证道〕 | 310802 | 同上，75/80/85/90 证道档最显眼 | 对应难度击败 36 层饥荒骑士 |
| 81～85 | 瘟疫线通关×五档 | 已清除异化·瘟疫线〔寻常／艰险／九死／炼狱／证道〕 | 310803 | 同上 | 对应难度击败 36 层瘟疫骑士 |
| 86～90 | 死亡线通关×五档 | 已清除异化·死亡线〔寻常／艰险／九死／炼狱／证道〕 | 310800 | 同上 | 对应难度击败 36 层死亡骑士 |
| 91 | 全弱者通关 | 负归无名 | 310602 | 青碧 `#7ae6c4` | 以全弱者阵容通关 36 层骑士决战 |
| 92 | 七卷号卷 | 七卷之主 | 310302 | 煌金 `#ffd269` | 出战的 4 人学齐全部七卷号卷 |
| 93 | 七印集齐 | 印灵 | 310300 | 印紫 `#d29aff` | 七印七套套装（42 件）全部揭齐 |
| 94 | 五件七印神器 | 神兵归 | 310200 | 炽红 `#ff785a` | 集齐全部五件七印神器（单档或跨档累计） |
| 95 | 骑士无伤 | 小小骑士，可笑可笑 | 310701 | 冰蓝 `#6ee7ff` | 36 层四骑士本体战获胜且全程没被骑士打掉血、无人阵亡（自己技能扣血不算） |

## 交接板

- 下一步：小A 复核 R1；合批云端全量选测通过后并入主线。
- 用户试玩说明：启封篇新增 25 个纯外观跨档称号（零数值）；拿到挑战称号会弹对话框提示；证道称号带专属圣金流光；存档列表、大厅头顶、选线画面都能看到佩戴的称号。
- 需要用户决定：无（91～95 名字见 D483，无伤口径见 D484；71～90 沿用草案叫法，要改另说）。

## 进度账

- 启封称号系统（原版养成线重做方案 v0.3 第 6 节）：0% → 100%，25 条新称号条件、零数值跨档解锁、原版与老档保留、西游零改动及三处显示已落地并经 18 项本机专项与实机截图验收。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDesignation.table` | 13 处（`git grep -nE 'XDesignation\.table\s*\(' -- '*.gd'`） | 调用方 13 处逐处结论：仅在天启篇存档且 `XTianqiTitles.on()` 为真时于末尾追加 71～95；西游档返回原列表一字不变（`xiyou_designation` 24/24、`xiyou_honghuang_titles` 95/95、`xiyou_xmas_achievements` 81/81 全过）。 |
| `XTianqiLine.run_final` | 46 处（`git grep -nE '[^[:alnum:]_]run_final\s*\(' -- '*.gd'`） | 调用方 46 处逐处结论：仅在胜利分支（`r == 0`）追加幂等调用 `XTianqiTitles.on_line_clear(s, key)` 与首次解锁提示；不改返回值、不改战斗逻辑和原存档字段（`xiyou_tianqi_ending` 24/24、`xiyou_tianqi_titles` 73/73 全过）。 |
| `XTianqiWeakClear.reward` | 1 处（`git grep -nE '[^[:alnum:]_]reward\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_weak_clear.gd'`） | 调用方 1 处逐处结论：原为空桩 `pass`，现于全弱者首通时解锁 91 号称号，不给数值与物品（`xiyou_tianqi_weak_clear` 46/46 全过）。 |
| `XTianqiTrumpet.start` | 11 处（`git grep -nE 'XTianqiTrumpet\.start\s*\(' -- '*.gd'`） | 调用方 11 处逐处结论：仅在 `chorus` 为真时幂等解锁 92 号称号，不改战斗数据与伤害计算（`xiyou_tianqi_trumpet` 161/161 全过）。 |
| `XTianqiQiyinLook.note` | 5 处（`git grep -nE 'XTianqiQiyinLook\.note\s*\(' -- '*.gd'`） | 调用方 5 处逐处结论：仅在七套全解锁时幂等触发 93 号称号，不改原有印记记录与返回值（`xiyou_tianqi_qiyin_art` 68/68、`xiyou_tianqi_qiyin_altar` 172/172 全过）。 |
| `XTianqiHorsemen.start`／`end`／`hp_damage`／`end_turn`／`_strike`／`_lose_hp`／`after_action` | 9 处（`git grep -nE 'XTianqiHorsemen\.(start\|end\|hp_damage)\s*\(' -- '*.gd'`） | 调用方 9 处逐处结论：仅在内部战斗状态字典 `f` 增记 `no_damage`／`hp_snap`／`enemy_hit_pending` 只读追踪，绝不改任何伤害值、行动顺序、随机数消耗或返回结构（`xiyou_tianqi_horsemen` 96/96 全过）。 |
| `XDesignationPlate.refresh`／`_paint`／`_flow_line` | 9 处（`git grep -nE 'XDesignationPlate' -- '*.gd'`） | 调用方 9 处逐处结论：西游档与洪荒流光路径零改动，仅扩展支持 `XTianqiTitles.FLOW_ZHENGDAO` 流光；未新增裸 `draw_string`（`xiyou_designation_plate` 2/2、`xiyou_ui_skin` 111/111 全过）。 |
| `XSkinSavePage.slot_row`／`card_info`／`_draw_body` | 19 处（`git grep -nE '[^[:alnum:]_](slot_row\|card_info)\s*\(' -- '*.gd'`） | 调用方 19 处逐处结论：西游档与未佩戴称号的天启档输出与绘制均不变，仅对佩戴称号的天启档在左列表展示紧凑称号标、右大牌新增「称号」行（`xiyou_ui_skin_3b` 42/42、`xiyou_tianqi_titles` 73/73 全过）。 |
| `XSaveScene._paint_list`／`_paint_info` | 6 处（`git grep -nE '_paint_(list\|info)\s*\(' -- '*.gd'`） | 调用方 6 处逐处结论：`XTianqiTitles.save_designation(d)` 对西游档恒返 `{}`，西游档绘制与 `dark_rects` 零改动（`xiyou_save_page` 42/42 全过）。 |
| `XConfig.DEFAULTS`／`XConfigTransfer.PROGRESS` | 2 处（`git grep -nE 'codexTianqiArtifacts' -- '*.gd'`） | 调用方 2 处逐处结论：新增跨存档只读图鉴键 `codexTianqiArtifacts`（默认 `[]`）并列入 `XConfigTransfer.PROGRESS`，旧配置缺键自动补空，导入导出设置不受影响（`xiyou_config_transfer` 67/67 全过）。 |

## 本分支提交

- `a39c773b3` T845：启封称号（25 条零数值跨档称号与存档列表、大厅头顶、选线显示）
- R1 收尾提交（定名 D483、达成提示、存档行地名、92 条件文字）
- 交付单入仓提交（本文件提交）
