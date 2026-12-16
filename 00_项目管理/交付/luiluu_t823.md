# 交付：luiluu/t823

- 车道／工作者：T823 稀有掉落特效接进游戏／小A（ag）
- 状态：可合并

## 变更记录草稿

## 2026-12-16 【ag·小A·未经审查】T823 稀有掉落像素特效全游统一接入（D450／D451／D453）（dev.待定）

- 玩家可见：全游戏稀有装备与物品掉落统一升级为四档像素特效（珍稀／秘宝／神话／绝世），2 档黑金印章重砸、3 档双印破晶、4 档流星碎晶＋大图标停住待按键方便截图；挂机时绝不暂停且收成顶部小条并记入挂机战报；设置页新增「稀有掉落特效」（完整／柔和去闪／仅横幅／关）随时可调。
- 新增统一引擎与规则表：`modes/xiyou/ui/drop_fx.gd`（`XDropFx`，独立视觉 RNG、真实时间驱动、2px 像素网格、WCAG 350ms 闪光限频、低画质／移动端粒子减半、16:9／20:9／手机竖屏自适应、现有 `.ogg` 分层音效与 4 档 BGM 压低 12dB）、`modes/xiyou/drop_fx_rules.json` 与 `modes/xiyou/tianqi_data/drop_fx.json`（走 `XDataFile.missing` 守卫并在 `发行空壳.py` 登记 `MIXED_OK`）。
- 接入 6 处掉落入口：战斗倒下（`battle_scene.gd` `_enemy_collapsed`，解绑旧默认关开关）、战斗胜利总发奖（`battle_logic.gd` `grant` 收集常规＋圣诞／元素之王／异化／破印兵器等全部入包件，`battle_scene.gd` `_victory` 统一合并播一次、挂机走顶部小条绝不等按键）、藏宝图批量（`item_scene.gd`）与赌场批量（`casino_batch.gd`）收官汇总、地图与事件直得（`xstate.gd` `gain_item`/`gain_gear`）、里程碑合成（`xmas_shop.gd` `craft_spirit_mount`）、普通商店抑制防误触（`shop.gd`）。
- 旧特效退场与七印误闪修复：`drop_popup.gd` 在 `XDropFx.replaces_legacy_dh` 开启时停用旧 `<dh:N>` 模糊动画与 2C 细光柱／白闪；`treasure_batch.gd` 保留 `serial` 计数但将至臻闪光分流到 `XDropFx`（`REPLACE_LEGACY = false` 一键回退）；`XTreasureBatch.is_prestige`／`note_gain` 与 `XDropFx.classify` 均先排除 `XTianqiQiyinEquip.is_qiyin`，根治 9 个借用至臻底材的祭坛件误闪与双闪。
- 总开关与双设置页：`XDropFx.ENABLED`／`REPLACE_LEGACY`／`CLASSIC_ENABLED`／`TIANQI_ENABLED`；`xconfig.gd` 新增 `"rareDropFxMode": 0` 并登记 `xconfig_transfer.gd`；`options_scene.gd` 与 `skin_options_page.gd` 新增「稀有掉落特效」4 档选项（联动 `XUiSkin.motion()`）。
- 文案与截图：四档名「珍稀／秘宝／神话／绝世」，第 4 档副标题只写物品类别（如「坐骑」），全玩家文案不含西游档／启封／天启篇与任何概率数字；已实机渲染 16:9（1280×720）、20:9（1600×720）、手机竖屏（720×1280）各 5 张共 15 张截图并目视验收。

## 交接板

- 下一步：请复核后总装合批跑云端全量选测；Kyo 实玩体验四档节奏与音效手感。
- 用户试玩说明：刷怪出稀有装备/坐骑、开藏宝图/赌场批量、合成「圣冬雪夜灵影」均会触发全新 4 档像素掉落特效；4 档「绝世」停住画面等按键/点击方便截图，挂机时不停只出顶部小条；可在设置页「稀有掉落特效」随时切「完整／柔和去闪／仅横幅／关」。
- 需要用户决定：无（D450、D451、D453 均已拍板）。

## 进度账

- 稀有掉落特效重做（T823）：设计样片 100% → 游戏实装与本机专项验收 100%（等复核后合批）。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTreasureBatch.is_prestige` | 3 处（`git grep -nE '[^[:alnum:]_]is_prestige[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：`gear.gd:103` 至臻词条补全排除七印借底材件更准确；`treasure_batch.gd:146` 自身定义；`tests/xiyou_treasure_batch.gd:133` 普通至臻件不带 `qiyin` 标记结果不变。 |
| `XTreasureBatch.note_gain` | 2 处（`git grep -nE '[^[:alnum:]_]note_gain[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：`xstate.gd:874` 新增可选末参 `inst` 传入当前装备实例，兼容默认空字典；`treasure_batch.gd:153` 自身定义保留 `serial` 计数，仅在 `REPLACE_LEGACY=true` 时分流至 `XDropFx`。 |
| `XDropPopup.white_flash` | 2 处（`git grep -nE '[^[:alnum:]_]white_flash[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：`drop_popup.gd:62` 与 `252` 仅同文件内部自调，新特效接管时关掉旧单帧白闪避免重影，`REPLACE_LEGACY=false` 还原。 |
| `XDropPopup.draw_skin_under` | 2 处（`git grep -nE '[^[:alnum:]_]draw_skin_under[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：`drop_popup.gd:57` 与 `256` 仅同文件内部自调，保留脚下影子与小七印环，新特效接管时收敛旧 96px 细光柱，不影响 `xiyou_ui_skin_2c`（181/181 通过）。 |
| `XState.gain_item` | 525 处（`git grep -nE '[^[:alnum:]_]gain_item[[:space:]]*\(' -- '*.gd'`） | 调用方 525 处逐处结论：不改返回值与入包逻辑、不碰逻辑随机数，仅在 `gained > 0` 且 `self == XState.current` 时通知 `XDropFx.on_state_item_gain`；普通低档物品立即 `tier==0` 早退，战斗/批量/商店抑制态不弹窗。 |
| `XState.gain_gear` | 240 处（`git grep -nE '[^[:alnum:]_]gain_gear[[:space:]]*\(' -- '*.gd'`） | 调用方 240 处逐处结论：不改装备实例化、注册与随机流，仅在入包后把 `inst` 传给 `note_gain` 与 `XDropFx.on_state_gear_gain`；普通商店买入处包了 `suppress_push/pop`，零破坏既有调用方。 |
| `XBattleLogic.grant` | 20+ 处（战斗胜利与专项测试） | 调用方逐处结论：仅在发奖前后记录 `state.gear.size()` 切片写入纯显示数组 `rare_fx_drops`，不改经验、金币、掉落判定、保底和任何逻辑随机数；`xiyou_determinism` 372/372 全绿。 |
| `XXmasShop.craft_spirit_mount` | 13 处（`git grep -nE '[^[:alnum:]_]craft_spirit_mount[[:space:]]*\(' -- '*.gd'`） | 调用方 13 处逐处结论：仅在事务 4 步全部成功返回前加一行 `XDropFx.emit_drop`，不改返回值、扣件或回滚；`xiyou_xmas_lobby` 172/172、`xiyou_xmas_achievements` 81/81 全绿。 |

## 验证与截图

- **云端选测**：没跑云端（派单明确要求全量云端留给复核过后总装合批跑；本机已跑新增专项＋核心受影响专项共 36 个场景）。
- **语法检查**：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py --root .` → 1,483 个 `.gd` 0 问题通过。
- **发行空壳**：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → 117 个脚本、1,286 个函数通过。
- **工具回归**：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → 25/25 全绿。
- **本机 Godot 专项（36 个场景，3,393 条断言，100% 全绿）**：
  - 新增专项：`xiyou_drop_fx`（36/36）
  - 掉落／dh／至臻／批量（11 项）：`xiyou_battle_drop`（19/19）、`xiyou_drop_dh`（12/12）、`xiyou_drop_record`（26/26）、`xiyou_t683_abyss_drop_lock`（23/23）、`xiyou_tianqi_drop`（116/116）、`xiyou_tianqi_qiyin_drop`（149/149）、`xiyou_treasure_batch`（41/41）、`xiyou_casino_batch`（273/273）、`xiyou_battle_stream`（44/44）、`xiyou_victory_text_flow`（4/4）、`xiyou_determinism`（372/372）
  - 设置与配置（4 项）：`xiyou_options_basic`（148/148）、`xiyou_options_misc`（112/112）、`xiyou_config_transfer`（67/67）、`xiyou_hangup_options`（58/58）
  - 挂机（4 项）：`xiyou_hangup`（55/55）、`xiyou_hangup_auto`（239/239）、`xiyou_hangup_heartsteel`（100/100）、`xiyou_hangup_stop`（11/11）
  - 圣诞活动（7 项）：`xiyou_xmas_core`（59/59）、`xiyou_xmas_gear`（88/88）、`xiyou_xmas_rewards`（86/86）、`xiyou_xmas_lobby`（172/172）、`xiyou_xmas_achievements`（81/81）、`xiyou_xmas_gear_battle`（65/65）、`xiyou_xmas_mount_battle`（90/90）
  - 存档／新界面／数据校验（9 项）：`xiyou_autosave`（10/10）、`xiyou_save_events`（31/31）、`xiyou_save_slim`（126/126）、`xiyou_tianqi_save`（82/82）、`xiyou_ui_skin_2c`（181/181）、`xiyou_ui_skin_5c`（88/88）、`xiyou_ui_skin_shop`（124/124）、`xiyou_json_cache`（106/106）、`xiyou_tianqi_balance`（99/99）
- **三屏真机渲染截图（均已逐张目视复核，零裁切零重叠）**：
  - 16:9（1280×720）：[16x9_t1.png](../归档/交付截图/luiluu_t823/16x9_t1.png)、[16x9_t2.png](../归档/交付截图/luiluu_t823/16x9_t2.png)、[16x9_t3.png](../归档/交付截图/luiluu_t823/16x9_t3.png)（含多件同出紧凑附列）、[16x9_t4.png](../归档/交付截图/luiluu_t823/16x9_t4.png)（副标题仅「坐骑」）、[16x9_hangup.png](../归档/交付截图/luiluu_t823/16x9_hangup.png)
  - 20:9（1600×720）：[20x9_t1.png](../归档/交付截图/luiluu_t823/20x9_t1.png)、[20x9_t2.png](../归档/交付截图/luiluu_t823/20x9_t2.png)、[20x9_t3.png](../归档/交付截图/luiluu_t823/20x9_t3.png)、[20x9_t4.png](../归档/交付截图/luiluu_t823/20x9_t4.png)、[20x9_hangup.png](../归档/交付截图/luiluu_t823/20x9_hangup.png)
  - 手机竖屏（720×1280，移动端 50% 半粒子）：[portrait_t1.png](../归档/交付截图/luiluu_t823/portrait_t1.png)、[portrait_t2.png](../归档/交付截图/luiluu_t823/portrait_t2.png)、[portrait_t3.png](../归档/交付截图/luiluu_t823/portrait_t3.png)、[portrait_t4.png](../归档/交付截图/luiluu_t823/portrait_t4.png)、[portrait_hangup.png](../归档/交付截图/luiluu_t823/portrait_hangup.png)

## 待交叉核查

- 改动核心文件：`battle_logic.gd`、`battle_scene.gd`、`drop_popup.gd`、`xstate.gd`、`treasure_batch.gd`、`casino_batch.gd`、`xconfig.gd`、`xconfig_transfer.gd`、`xmas_shop.gd`、`item_scene.gd`、`options_scene.gd`、`shop.gd`、`skin_options_page.gd`；新增 `drop_fx.gd`、`drop_fx_rules.json`、`tianqi_data/drop_fx.json`、`xiyou_drop_fx`。请复核重点关注 6 处入口合并收口、挂机不阻塞与 `REPLACE_LEGACY` 回退路径。

## 本分支提交

- 见本分支最新提交（T823 稀有掉落像素特效全游接入、三屏截图与交付单）。
