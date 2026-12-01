# 交付：luiluu/t627

- 车道／工作者：T627 证道全灭即删档（只天启篇）＋证道局只许存回绑定格＋小o 核查返修／cc（Opus 5.5＋high，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【cc·T627·未经审查】天启篇证道全灭即删档、只许存回绑定格、选证道二次确认（dev.待定）

- 依据：Kyo 11-29 事项 120「要，建卡做（只管天启篇）」；Kyo 12-01 事项 120 选 A「证道档只许存回绑定格」。口径照私密设计仓 `重制设定/数值重构方案_草稿.md` 第五节「证道：一命通关」（战斗全灭即删这一局的存档、单个角色倒下不算；删的只是这一局；只能有一个存档位、不能复制存档位回滚；选难度时二次确认；做成开关）。t117 交付单记的「证道全灭即删档没找到实现」由本条补上。
- 新模块 `XTianqiZhengdaoWipe`（`modes/xiyou/core/tianqi_zhengdao_wipe.gd`）。只管天启篇证道档：`XTianqi.active(s)` 且 `flags.tianqi.difficulty == "zhengdao"`；西游档、天启篇别的四档一律不进来。
- 删什么：这一局**开局绑定的存档位** `XState.fixed_save_slot()`（开局指令开的 161～165／276～280 开关，随存档，只会是 1～10；不看最近存读格 `current_slot`）＋同一局的自动存档 `save_auto`。每份都看 `.ksv`（封存）和 `.json`（封存迁移后留下的明文备份，关掉封存开关时又能读）两个文件，各自核过才删。
- 防误删：删前从盘上**只读、无副作用地**读（不经 `XSave.path`／`XSave.read_file`，它们会触发整目录封存迁移；直接读字节，`.ksv` 验签解开），内容要过读档校验 `XSave.valid_data`、是天启篇证道、`orbSeed` 是整数且等于内存里这一局的种子；任何一条不对就不删、记原因、打警告。不碰别的存档位（含 11～30 备份格）、局外设置、存档目录里别的文件。
- 什么时候删：不可败战斗（随机遇敌、挂机快速战斗、301 不可败）**判输的那一刻**，在「被击败了」消息和淡出之前（`XBattleScene` 调 `on_defeat`）；兜底在 `XMapScene.game_over()` 一开头、任何 await 之前（取战斗里那次的结果，不重删）。随后先出两行说明，再出原来的结束画面、回标题；证道档不走 `GAME_OVER_TO_LOBBY`。
- 只许存回绑定格：证道局 `XSave.save` 存到别的格直接返回 false、不写（一键存档、事件 Autosave、挂机定时存、固定存档位存档都经这里）；存档页别的格「保存」灰掉，按了提示「证道只能存在存档 N。」；地图「存档备份」不备份、提示同一句。绑定格还没定（开局指令没跑完）时不拦。
- 选证道二次确认：新界面在难度页弹统一确认弹窗（危险样式，光标默认停「再想想」；取消键只关弹窗）；旧窗口画法弹一页确认（焦点默认停「再想想」）。确定才进阵容页；别的难度不弹。
- 回退：`XTianqiZhengdaoWipe.ENABLED = false`＝证道全灭照常回标题、不删任何文件、不限格、不弹确认；`XTianqiZhengdaoWipe.ONE_SLOT = false`＝只放开限格（删档照旧）。
- 发行空壳：`发行空壳特例.json` 加 `on_wipe`／`take_result` 返回 `{"applies": false}`、`bound_slot` 返回 0；`confirm_title`／`confirm_body`／`notice_lines`／`one_slot_text` 登记「已确认空值安全」（发行里走不到）。
- 专项 `xiyou_tianqi_zhengdao_wipe`（新增，79 条）：只在临时存档目录 `user://test_xiyou_tianqi_zhengdao_wipe` 里建档，设置文件也改到临时路径，跑完整目录删掉。
- 玩家可见：天启篇选「证道」时多一个确认框；证道局只能存回开局选的那一格（别的格保存灰掉、备份不让）；证道全灭时先出两行说明再回标题，那一局的存档被删（证道目前仍锁着，只有 Kyo 本机的 zhengdao_unlock 打开时看得到）。

## 验收

卡 1（T627，3 条）：

1. ✓ 删的是开局绑定格＋同局自动存档；别的档（天启篇别难度、西游档、另一局证道、11～30 备份格）、目录里别的文件、局外设置逐字节不变（`wipe_bound_slot_deleted`、`wipe_auto_deleted`、`wipe_backup_copy_kept`、`wipe_others_untouched`、`wipe_other_saves_still_load`、`bound_slot_other_run_kept`、`same_seed_not_zhengdao_kept`、`no_slot_auto_deleted`、`auto_other_run_kept`、`bad_file_kept`、`sealed_partial_kept`、`seed_type_checked`、`ksv_and_json_both_deleted`、`json_other_run_kept`、`unmigrated_dir_untouched`）。
2. ✓ 选证道二次确认（两种画法）；不可败战斗在「被击败了」出来时盘上已删、结束画面还没出（`battle_deleted_at_defeat`），再出说明、结束画面、回标题（`battle_notice_then_screen`、`battle_to_title`、`map_zhengdao_*`）。
3. ✓ 西游档零改动（`map_xiyou_unchanged`、`not_zhengdao_noop_xiyou`、`one_slot_xiyou_free`、`one_slot_map_backup_xiyou`）；发行空壳 check 0、交付自检、云端选测见「验证」。

卡 2（事项 120 A：只许存回绑定格）：

1. ✓ 证道局 `XSave.save` 别的格不写、绑定格照存、真实 `XSave.backup()` 不写（`one_slot_other_refused`、`one_slot_bound_ok`、`one_slot_backup_refused`）。
2. ✓ 存档页旧画法和新界面：别的格「保存」灰掉、按了出提示不写，绑定格能存（`page_other_save_dim`、`page_other_save_notice`、`page_bound_*`、`skin_other_save_notice`、`skin_bound_save_enabled`）；地图备份出提示、11～30 不多文件（`one_slot_map_backup_refused`）。
3. ✓ 天启篇别难度、西游档、绑定格未定、两个开关关掉都照旧能存任意格（`one_slot_jianxian_free`、`one_slot_xiyou_free`、`one_slot_unbound_free`、`one_slot_switch_off_free`、`one_slot_wipe_off_free`）。

## 小o 核查（核 2e329b0bc，退回）逐条回应

- **P1-1 备份改了最近存读格、删错格**：改了。删档目标改成开局绑定格 `XState.fixed_save_slot()`，候选严格 1～10，不看 `current_slot`。回归用真实 `XSave.backup()`：先存 3 号、再备份到 11 号（`current_slot` 变成 11），删的仍是 3 号＋同局自动存档，11 号留着（`backup_moves_current_slot`、`wipe_bound_slot_deleted`、`wipe_backup_copy_kept`）。和限格的交互：限格后证道局备份、另存都写不进别的格；限格之前已经存在别的格的同局副本（只可能在本机开证道的开发档里）不删，也照样能读——要删就得按种子扫所有格（当初的 B 方案，风险大），没做。
- **P1-2 战败演出期间两份档都在**：改了。不可败战斗判输那一刻、`_defeat()`（战败消息、ME、淡出）之前就删（`battle_scene.gd` `is_lost` 分支，只在 `not can_lose`）；地图 `game_over` 只取结果出说明。回归走真实随机遇敌（挂机快速战斗同一条路）：「被击败了」出现那一帧盘上两份都已没了、还在战斗里、结束画面没出（`battle_deleted_at_defeat`）。301 不可败和随机遇敌走同一个分支。只倒一个角色不是 `is_lost`，主动逃跑结果是 1，都不进来；340 中止同帧全灭照原版不去结束画面、不删；**可败战斗里 353 游戏结束**没在战斗里删（调用方不一定去结束画面，战斗里认不出来），由 `game_over` 兜底删，这一种仍有演出窗口。
- **P1-3 读盘走封存迁移、改写别局档**：改了。删前读盘改成 `_peek`：直接读字节、`.ksv` 验签解开、`.json` 当明文，不调 `XSave.path`／`XSave.read_file`／`XSaveSeal.read`，路径用 `XSave.dir()` 拼。回归：去掉迁移记号、放一份只有明文 `.json` 的西游 9 号（任何经 XSaveSeal 的读都会把它封成 `.ksv`），删档后除了本局四个候选文件，目录清单和每个文件的字节都不变（`unmigrated_dir_untouched`；反向验证把读盘改回 `XSave.read_file` 这条会挂）。正常读档的迁移流程没动。
- **P2-1 封存包着的残缺 JSON 也删**：改了。`same_run` 先过 `XSave.valid_data`，种子要求是整数（int，或没有小数部分的 float）。回归 `sealed_partial_kept`（合法封存、只有 flags＋orbSeed）、`seed_type_checked`（字符串、带小数的种子不认）。
- **P2-2 迁移留下的同格明文 .json 能被读回**：改了，没走「落败记录」：同一格的 `.ksv` 和 `.json` 各自按内容核（同局同种子、过读档校验）才删，不凭同名；`.json` 是别的局就留着（`ksv_and_json_both_deleted`、`json_other_run_kept`）。自动存档同样两份都看。
- **P2-3 可败战斗输了不删**：没改，**要 Kyo 定**（见下）。
- **P3-1 说明不分自动存档**：改了。说明按两份结果分开：绑定格删了→「存档 N 已删除」；只删了自动存档→「这一局的自动存档已删除」；都没有→「这一局还没有存档」；有没删成的→「有存档没能删除」（`notice_lines`）。
- 第 3 点「两次删除之间断电可能留下同局自动存档」：没做落败记录（要改读档、继续、存档页三处入口识别，范围大），照写进已知窟窿。
- 第 2 点「新界面变异后访问已释放页面」：这次专项把弹窗是否存在先记成布尔再判，不再拿已释放对象比较。

## 偏离、要 Kyo 定、已知窟窿

- 偏离（我定的，小o 核查认可）：同一局的自动存档 `save_auto` 也一起删，否则标题「继续」能读回这一局。
- **要 Kyo 定：可败战斗输了算不算全灭**。设计稿写「战斗全灭即删这一局的存档」，没列可败豁免；现在照原版：可败战斗（剧情战、34 层鸿钧、龙隙、七印、四线骑士壳等，`start_battle(..., can_lose=true)`）输了回 1 血往下走，不删档（专项 `can_lose_not_deleted` 钉住现状）。A 照现在，可败不算（推荐：这些战斗本来设计成能输，输了删档会很冲）；B 可败也删，要在战斗判定统一处理并改各调用方的收尾。不回就按 A。
- 要 Kyo 定（小）：设计稿写「读档界面给证道存档加标记」，读档页没加；不在卡上，没做。
- 已知窟窿：① 可败战斗里 353 游戏结束只在 `game_over` 兜底删，演出期间强退能逃；② 存档位、自动存档两次删除之间断电，可能留下同局自动存档（没做落败记录）；③ 限格之前已存在别的格的同局副本不删。

## 文字（待小A 审）

- 确认框标题：`选择「证道」？`
- 确认框正文：`证道一命通关：战斗中队伍全灭，存档 N 会被立即删除，无法恢复。` ＋ 换行 `其他存档位不受影响。`
- 按钮：`确定，选证道`／`再想想`
- 全灭说明（消息窗两行）：`证道失败：队伍全灭。`／第二行四选一：`存档 N 已删除，即将返回标题。`、`这一局的自动存档已删除，即将返回标题。`、`这一局还没有存档，即将返回标题。`、`有存档没能删除，即将返回标题。`
- 限格提示（存档页提示框、地图备份消息窗）：`证道只能存在存档 N。`
- 注意：世界观 v0.2 把「删档」列为剧情对白禁词；这里是系统提示、卡上原话就要写「全灭即删档」，难度卡说明原来就是「一命通关，全灭即删档」，所以照写，请小A 一并看要不要换说法。
- 没截图（只加了确认框、提示框和消息窗，原文都在上面）。

## 交接板

- 下一步：可败战斗算不算全灭等 Kyo 定（A 不算／B 也删）。
- 用户试玩说明：本机开了证道时，选证道会弹确认；证道局只能存回开局选的那一格；证道全灭（不可败战斗）在「被击败了」出来前就删档，标题读档页那格变空。
- 需要用户决定：可败战斗输了算不算全灭（A 不算，推荐／B 也删）。

## 进度账

- 无

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/tianqi_zhengdao_wipe.gd` `XTianqiZhengdaoWipe.ENABLED`（`on_wipe`、`on_defeat`、`take_result`、`confirm_needed`；`battle_scene.gd` 判输、`map_scene.gd` `game_over`、`tianqi_start_page.gd` 难度卡、`entry.gd` `_tq_difficulty`） | （天启篇卡）证道全灭照常回标题，存档留着可读回；选证道不确认 | 证道不可败战斗判输即删本局绑定格与同局自动存档（只读核对：读档校验、证道、整数种子），先出说明再回标题；选证道二次确认 | Kyo 11-29 事项 120；数值重构方案第五节「证道一命通关、全灭即删档、做成开关」 | `XTianqiZhengdaoWipe.ENABLED = false` | cc（T627） | 保留 |
| O-待定 | `modes/xiyou/core/tianqi_zhengdao_wipe.gd` `XTianqiZhengdaoWipe.ONE_SLOT`（`save_blocked`、`backup_blocked`；`xsave.gd` `save`、`save_scene.gd` 保存钮、`map_scene.gd` `backup_game`） | （天启篇卡）证道局能存到任意格、能备份，留后路回滚 | 证道局只许存回开局绑定格：别的格保存灰掉并提示、备份提示不写、`XSave.save` 兜底不写 | Kyo 12-01 事项 120 选 A；数值重构方案第五节「不能复制存档位回滚」 | `XTianqiZhengdaoWipe.ONE_SLOT = false` | cc（T627） | 保留 |

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSave.save` | 非测试 5 处（`git grep -nE 'XSave\.(save\|backup)\(' -- '*.gd' ':!tests'`） | 调用方 5 处逐处结论：`mv_event_core.gd` Autosave、`map_scene.gd` `save_game`（固定存档位）和挂机定时存、`menu.gd` 一键存档、`save_scene.gd` 存档页——新加的一句只在证道局、绑定格已定、存的不是绑定格时返回 false；各调用方本来就处理 false（提示存档失败／不出成功提示）。西游档和非证道档 `save_blocked` 第一步就返回 false，行为不变 |
| `XSave.backup` | 1 处（`map_scene.gd` `backup_game`） | 证道局在地图那边先拦、出提示；`backup()` 本身没改（经 `save` 兜底） |
| `XMapScene.game_over` | 非测试 2 处＋测试 3 个文件（`git grep -nE '(\.\|^\|[^[:alnum:]_])game_over\(\)' -- '*.gd'`） | 调用方 2 处逐处结论：`map_scene.gd` `_encounter`、`mv_interpreter.gd` 301／战斗里 353——都 await，新加的消息窗在结束画面之前、同样 await，busy 照锁；非证道档 `take_result` 只读开关就返回。`xiyou_dungeon` 覆写后 super、`xiyou_event_compare` 覆写不调 super、`xiyou_game_over` 全过 |
| `XBattleScene` 判输分支（`is_lost`） | 1 处 | 只多一句 `if not can_lose: on_defeat(...)`，非证道档第一步返回、不改战斗状态和随机数；可败战斗不进 |
| `XSaveScene.action_enabled`／`ok` | 旧页、新界面（`XSkinSavePage.press_action`／按钮 disabled） | 只在证道局、存档模式、非绑定格时：保存钮灰、按了出提示；读档模式、删除、别的档不变（`xiyou_save_page` 全过） |
| `XTianqiStartPage.build_difficulty`（证道卡按下）、`entry.gd` `_tq_difficulty`、`XTianqiStartPage._input` | 各 1 处 | 签名不变；只在证道没锁、开关开着时多弹确认；弹窗关着时 `_input` 直接返回（`xiyou_tianqi_opening`、`xiyou_input_handled` 全过） |

## 验证

- 专项 `xiyou_tianqi_zhengdao_wipe` 79/79（本地 `--full` 连跑两次都过）。之前并行时一次「偶发失败」查过是用例全过、退出时报「4 resources still in use」被判失败；收尾改成先放掉当前场景、等几帧再退出，之后没再出现。
- 反向验证（`反向验证.py`，各轮对当时的代码）共 21 处改坏全部咬住：首轮 7 处（不核种子、不核证道、不删自动存档、所有天启篇难度都删、地图不调删档、新旧界面不弹确认）；限格 5 处（XSave 不兜底、地图备份不拦、存档页不灰、存档页不提示、非证道也拦）；返修 9 处（删档认 current_slot、读盘走迁移、不过读档校验、不核种子类型、只看 .ksv、战斗里不删、可败也删、结果不复用、说明不分自动存档）。
- 本地 `并行测试.py`（限格提交 fde512109 时）：存档／挂机／菜单相关 21 个场景全过（xiyou_dungeon_inside_flag、xiyou_flow、xiyou_hangup、xiyou_hangup_options、xiyou_hangup_stop、xiyou_hud、xiyou_list_paging、xiyou_party_skills、xiyou_panels、xiyou_pause_save、xiyou_save_seal、xiyou_save_page、xiyou_step_encounter_stop、xiyou_tianqi_look、xiyou_tianqi_title_flow、xiyou_ui_skin_card_j、xiyou_window_rects、xiyou_game_over、xiyou_save_events、xiyou_tianqi_opening、xiyou_tianqi_zhengdao_wipe）。
- `语法检查.py` 0 问题；`发行空壳.py check` 退出码 0。
- 云端选测：首轮（a20e6db010，185 场景）全过 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46534721164 ；返修轮（b6fc133ab，基准 2e329b0bc，370 场景、9 片）：全过 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46540204184 （`gh run watch` 前台等完，退出码 0）
- 没碰真实存档：专项全程 `XSave.dir_override`＋`XConfig.path_override` 指临时目录，跑完删目录。

## 本分支提交

- 44fccb396、a20e6db01、2e329b0bc：首轮（小o 已核 2e329b0bc，退回）
- fde512109：只许存回绑定格（Kyo 12-01 事项 120 A）
- b6fc133ab：小o 核查返修（P1×3、P2-1、P2-2、P3-1）
- 交付单提交见 `git log main..luiluu/t627`
