# 交付：luiluu/t627

- 车道／工作者：T627 证道全灭即删档（只天启篇）／cc（Opus 5.5＋high，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【cc·T627·未经审查】天启篇证道全灭即删档、选证道二次确认（dev.待定）

- 依据：Kyo 11-29 事项 120「要，建卡做（只管天启篇）」；口径照私密设计仓 `重制设定/数值重构方案_草稿.md` 第五节「证道：一命通关」（战斗全灭即删这一局的存档、单个角色倒下不算；删的只是这一局；选难度时二次确认、写清楚「全灭即删档」；删档＝删掉这一个存档位的文件，做成开关）。t117 交付单记的「证道全灭即删档没找到实现」由本条补上。
- 新模块 `XTianqiZhengdaoWipe`（`modes/xiyou/core/tianqi_zhengdao_wipe.gd`）。只管天启篇证道档：`XTianqi.active(s)` 且 `flags.tianqi.difficulty == "zhengdao"`；西游档、天启篇别的四档一律不进来。
- 删什么：这一局绑定的存档位（`XSave.current_slot`，开局选的那格）＋同一局的自动存档 `save_auto`（切后台／开战前检查点，不删的话标题「继续」能把这局读回来）。
- 防误删：每个文件删前从盘上读回来核三条——能读、校验没失败；是天启篇证道；存档种子 `orbSeed` 等于内存里这一局的 `orb_seed`（开局随机，一局一个）。任何一条不对就不删、记原因、打警告。`current_slot` 是「最近一次存／读的格」，新局还没首存时会被 `new_game_blank` 清成 0，指着别的局时靠种子认出来。不碰别的存档位（含 11～30 备份格）、局外设置、存档目录里别的文件。
- 什么时候删：`XMapScene.game_over()` 一开头、任何 await 之前（结束画面期间杀进程也逃不掉）；单文件 `DirAccess.remove_absolute`，先存档位后自动存档。删完先出消息窗说明（两行：「证道失败：队伍全灭。」「存档 N 已删除，即将返回标题。」；没存过档、没删成各有一句），再出原来的结束画面、回标题。证道档不走 `GAME_OVER_TO_LOBBY`（档都删了不能回大厅接着玩）。
- 全灭的口径：只认走到结束画面的那些（不可败战斗输了、随机遇敌输了、战斗里 353 游戏结束）；可败战斗输了照原版回 1 血往下走，不算全灭、不删。
- 选证道二次确认：新界面在难度页弹统一确认弹窗（危险样式，光标默认停「再想想」；取消键只关弹窗）；设置「界面风格」原版的旧窗口画法弹一页确认（焦点默认停「再想想」）。确定才进阵容页；别的难度不弹。
- 回退：`XTianqiZhengdaoWipe.ENABLED = false`＝证道全灭照常回标题、不删任何文件，选证道也不弹确认。
- 发行空壳：`发行空壳特例.json` 加 `on_wipe` 返回 `{"applies": false}`，`confirm_title`／`confirm_body`／`notice_lines` 登记「已确认空值安全」（发行里走不到）。
- 专项 `xiyou_tianqi_zhengdao_wipe`（新增，45 条）：只在临时存档目录 `user://test_xiyou_tianqi_zhengdao_wipe` 里建档，设置文件也改到临时路径，跑完整目录删掉。
- 玩家可见：天启篇选「证道」时多一个确认框；证道全灭时先出两行说明再回标题，那一局的存档被删（证道目前仍锁着，只有 Kyo 本机的 zhengdao_unlock 打开时看得到）。

## 验收（卡上 3 条）

1. ✓ 天启篇证道全灭删这一局的存档位（＋同一局的自动存档，见下「偏离」）。不碰：天启篇别的难度档、西游档、另一局证道档、11～30 备份格、存档目录里别的文件、局外设置文件（逐字节比对）；`current_slot` 指着别的局／别的模式不删；同种子但文件不是证道不删；坏档不删。专项 `wipe_slot_deleted`、`wipe_auto_deleted`、`wipe_others_untouched`、`wipe_other_saves_still_load`、`stale_slot_other_run_kept`、`stale_slot_other_mode_kept`、`same_seed_not_zhengdao_kept`、`no_slot_auto_deleted`、`auto_other_run_kept`、`bad_file_kept`、`not_zhengdao_noop_jianxian`、`not_zhengdao_noop_xiyou`、`switch_off_noop`。
2. ✓ 选证道二次确认（两种画法，取消／再想想／取消键留在难度页、确定才进阵容页、别的难度不弹、开关关掉不弹）；全灭先出说明再出结束画面再回标题，结束画面出来时文件已删（`map_zhengdao_deleted_before_screen`、`map_zhengdao_notice_before_screen`）。
3. ✓ 西游档零改动：西游档全灭照旧、存档和自动存档逐字节不变、不出证道说明（`map_xiyou_unchanged`、`not_zhengdao_noop_xiyou`）；`xiyou_game_over` 全过。发行空壳 check 0、交付自检见下、相关专项与云端选测见「验证」。

## 偏离与要 Kyo 定

- 偏离（我定的，理由）：卡上写「只删这个证道档」，我把**同一局的自动存档**（`save_auto`，安卓切后台／开战前检查点，单独一个文件）也一起删了。不删的话标题「继续」能把这一局读回来，删档就没意义了；它和存档位一样过三条核对，别的局的自动存档不删（`auto_other_run_kept`）。
- 要 Kyo 定：**证道档能不能手动存到别的格**。设计稿写「只能有一个自动存档位：不能手动存读，也不能复制存档位回滚」，但现在存档页对证道档没有限制，玩家能把同一局存到别的格（或用 11～30 备份格）留后路，全灭只删绑定的那格。要不要：A 证道档存档页只许存回绑定格（推荐，堵得最干净）；B 全灭时把同种子的所有格都删（会删到玩家自己手动复制的格，风险大）；C 先不管。不回我就按 C，本单没做。
- 要 Kyo 定（小）：设计稿还写了「读档界面给证道存档加标记」，开局选存档位页已显示难度徽记，读档页没加；没在卡上，没做。
- 已知窟窿：全灭判定到 `game_over()` 之间有战败演出和淡出（约 1～2 秒），这段时间强退游戏，存档还在（下次读回开战前）。要堵得在战斗里判全灭时就删，牵涉可败战斗、事件战等多处分支，本单没做。

## 文字（待小A 审）

- 确认框标题：`选择「证道」？`
- 确认框正文：`证道一命通关：战斗中队伍全灭，存档 N 会被立即删除，无法恢复。` ＋ 换行 `其他存档位不受影响。`
- 按钮：`确定，选证道`／`再想想`
- 全灭说明（消息窗两行）：`证道失败：队伍全灭。`／`存档 N 已删除，即将返回标题。`（没存过档：`这一局还没有存档，即将返回标题。`；没删成：`存档 N 没能删除，即将返回标题。`）
- 注意：世界观 v0.2 把「删档」列为剧情对白禁词；这里是系统提示、卡上原话就要写「全灭即删档」，难度卡说明原来就是「一命通关，全灭即删档」，所以照写，请小A 一并看要不要换说法。
- 没截图（只加了确认框和一条消息窗，原文都在上面）。

## 交接板

- 下一步：证道档手动存档限制（见「要 Kyo 定」）等 Kyo 定。
- 用户试玩说明：本机开了证道时，选证道会弹确认；证道全灭后那一局的存档没了，标题读档页那格变空。
- 需要用户决定：证道档能不能手动存到别的格（A 只许存回绑定格／B 全删同种子格／C 先不管）。

## 进度账

- 无

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/tianqi_zhengdao_wipe.gd` `XTianqiZhengdaoWipe.ENABLED`（`on_wipe`、`confirm_needed`；`map_scene.gd` `game_over`、`tianqi_start_page.gd` 难度卡、`entry.gd` `_tq_difficulty`） | （天启篇卡）证道全灭照常回标题，存档留着可读回；选证道不确认 | 证道全灭删本局存档位与同局自动存档（种子核对），先出说明再回标题；选证道二次确认 | Kyo 11-29 事项 120；数值重构方案第五节「证道一命通关、全灭即删档、做成开关」 | `XTianqiZhengdaoWipe.ENABLED = false` | cc（T627） | 保留 |

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XMapScene.game_over` | 非测试 2 处＋测试 3 个文件（`git grep -nE '(\.\|^\|[^[:alnum:]_])game_over\(\)' -- '*.gd'`） | 调用方 2 处逐处结论：`map_scene.gd` `_encounter`（随机遇敌、挂机快速战斗）、`mv_interpreter.gd` 301 不可败／战斗里 353——两处都 await，新加的消息窗在结束画面之前、同样 await，busy 照锁；非证道档 `on_wipe` 只读两个开关就返回，行为与原来逐行相同。测试：`xiyou_dungeon` 覆写后 super 调用、`xiyou_event_compare` 覆写不调 super（不受影响）、`xiyou_game_over` 全过 |
| `XTianqiStartPage.build_difficulty`（证道卡按下） | 1 处（`entry.gd` `_tq_difficulty`） | 签名不变；只在证道卡没锁、开关开着时多弹一层确认；锁着时照旧抖一下出提示（`xiyou_tianqi_opening` 全过） |
| `entry.gd` `_tq_difficulty`（旧窗口画法） | 证道按钮改绑 `_tq_zhengdao_confirm` | 证道锁着时按钮 disabled 照旧；别的四档照旧直进阵容页 |
| `XTianqiStartPage._input`（新增） | 页面上 | 只在确认弹窗开着时吞键；弹窗关着直接返回（`xiyou_input_handled` 过：用的是 `XKeyMap.handled`） |

## 验证

- 新专项 `xiyou_tianqi_zhengdao_wipe` 45/45。反向验证（`反向验证.py`，7 处改坏）全部咬住：不核种子、不核证道、不删自动存档、所有天启篇难度都删、地图不调删档、新界面不弹确认、旧窗口不弹确认。
- 本地 `并行测试.py`：xiyou_game_over、xiyou_tianqi_opening、xiyou_tianqi_title_flow、xiyou_newgame_back、xiyou_input_handled、xiyou_entry_release、xiyou_flow、xiyou_tianqi_zhengdao_wipe、xiyou_tianqi_title、xiyou_save_page 10/10 全过。
- `语法检查.py` 0 问题；`发行空壳.py check` 退出码 0；`工具回归.py` 全过。
- 云端选测（`选测.py main --list` 的 185 个场景，6 片，提交 a20e6db010）：全过。运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46534721164 （`gh run watch` 前台等完，退出码 0）
- 没碰真实存档：专项全程 `XSave.dir_override`＋`XConfig.path_override` 指临时目录，跑完删目录；没在本机真实目录跑过删档。

## 本分支提交

- 见 `git log main..luiluu/t627`
