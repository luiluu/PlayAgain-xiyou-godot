# 交付：luiluu/t823

- 车道／工作者：T823 稀有掉落特效接进游戏（含 R1 复核返修）／小A（ag）
- 状态：可合并
- 随附分档总表（供 Kyo 过目，游戏内名称无编号）：`00_项目管理/交付/luiluu_t823_分档总表.md`

## 变更记录草稿

## 2026-12-16 【ag·小A·未经审查】T823 稀有掉落像素特效全游统一接入与 R1 返修（D450／D451／D453）（dev.待定）

- 玩家可见：全游戏稀有装备与精选稀缺道具统一升级为四档像素特效（珍稀／秘宝／神话／绝世），2 档黑金印章重砸、3 档双印破晶、4 档流星碎晶＋大图标手动停住待按键方便截图；挂机、自动战斗、快进一律不停顿改走顶部紧凑小条；批量开启过程不停、开完后最多停一次只展最好那件；设置页新增「稀有掉落特效」（完整／柔和去闪／仅横幅／关）随时可调。
- 分档规则与异化／破印映射（P1-1／P2-5／P2-6）：
  - 移除人道意志碎片及全部 100% 掉落、消耗货币、普通材料、药水（肝帝积分兑换券与抽奖券、深渊派对邀请函、奖碑、异化能量／异化石、异源、破印铁、普通药水等一律 0 档不触发）；
  - 彻底取消道具品质兜底与 `<dh>` 抬档，道具严格只认明确名单且按名单锁档（6 种角色进阶石／残核均锁 1 档，补齐漏掉的甚尔进阶石、咒王进阶石）；
  - 装备显式表锁档并补齐光明独角兽、嘶风逐日驹为 2 档，异化装备改读真实字段分档（天启 `alien.tq.level`、漩涡 `alien.rift` 均为侵染 1／蚀骨 2／化形 2／终焉 3，原版 `alien.origin` 为 mob 1／boss 2），破印兵器改读真实字段 `breaker.stage`（trial 1／seal 2）。
- 停顿、队列、音效与去重（P2-1／P2-2／P2-3／P2-4／P2-7／P2-8）：
  - 挂机、自动战斗、快进全部绝不停顿并改走顶部小条；第 4 档停住期间不被低档顶掉，新来低档合并排队待按掉后转顶部小条；
  - 战斗胜利装备以真实入包 `instanceId` 为准精确去重（同一把只算 1 件，真掉两把算 2 件）；
  - BGM 压低基准永按当前配置音量计算，采用单状态机未截断实秒平滑回升，连续连发、半路再触发、战斗退出、切场景、节点退出均必精确恢复；
  - 第 4 档顶部小条删去虚假的「已记入挂机战报」字样并换像素朱印「绝」；`REPLACE_LEGACY = false` 一键回退时旧至臻与旧 `<dh>` 装备直接早退 0 档绝不双闪。
- 健壮性与 P3 顺手优化（P3-1～P3-5 ＋ 云端 922 场景暴露项）：
  - P3-1：第 4 档按掉后 180ms 吞掉残余触摸抬起与模拟鼠标事件，且仅第 4 档拦截输入（1～3 档不截胡 ESC／ENTER），全部改走 `XKeyMap.handled(self)`；
  - P3-2：32×32 图标按 `iconIndex` 缓存消除大图重复回读；
  - P3-3：`item_scene.gd` 藏宝图批量增加页面退出 `XDropFx.abort_batch("treasure")` 兜底清理；
  - P3-4：`tests/xiyou_drop_fx.gd` 扩充至 58 条断言，补齐真战斗掉落、自动战斗、快进、批量、停住保护、BGM 恢复、全表扫描与回退测试；
  - P3-5：收窄道具白名单后，普通商店买入保持静默抑制，打造／成就／事件兑换不再误触常规道具，高阶装备与极稀有合成里程碑正常出货演出；
  - 另修正 `ensure()` 在 `_ready()` 建树期延迟挂树防 `Parent node is busy`、结算后台线程 `XMainThread.defer` 守卫、`XUiSkin.ds` 文本绘制规范与切场景清残留演出。

## 交接板

- 下一步：请复核 R1 返修与 `00_项目管理/交付/luiluu_t823_分档总表.md`（给 Kyo 过目）后合批。
- 用户试玩说明：刷怪出高阶装备／坐骑、开藏宝图／赌场批量、合成「圣冬雪夜灵影」均触发新版四档像素掉落特效；仅手动操作下第 4 档「绝世」停住画面等按键方便截图，挂机／自动战斗／快进一律不停只出顶部小条；可在设置页「稀有掉落特效」随时切「完整／柔和去闪／仅横幅／关」。
- 需要用户决定：请 Kyo 过目 `00_项目管理/交付/luiluu_t823_分档总表.md`（若个别物品想微调档位，直接改规则 JSON 即可）。

## 进度账

- 稀有掉落特效重做（T823）：设计样片 100% → 游戏实装与 R1 复核全项返修 100%（云端 922 场景与本机专项全绿）。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTreasureBatch.is_prestige` | 3 处（`git grep -nE '[^[:alnum:]_]is_prestige[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：`gear.gd:103` 至臻词条补全排除七印借底材件更准确；`treasure_batch.gd:146` 自身定义；`tests/xiyou_treasure_batch.gd:133` 普通至臻件不带 `qiyin` 标记结果不变。 |
| `XTreasureBatch.note_gain` | 2 处（`git grep -nE '[^[:alnum:]_]note_gain[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：`xstate.gd:874` 新增可选末参 `inst` 传入当前装备实例，兼容默认空字典；`treasure_batch.gd:153` 自身定义保留 `serial` 计数，仅在 `REPLACE_LEGACY=true` 时分流至 `XDropFx`。 |
| `XDropPopup.white_flash` | 2 处（`git grep -nE '[^[:alnum:]_]white_flash[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：`drop_popup.gd:62` 与 `252` 仅同文件内部自调，新特效接管时关掉旧单帧白闪避免重影，`REPLACE_LEGACY=false` 还原。 |
| `XDropPopup.draw_skin_under` | 2 处（`git grep -nE '[^[:alnum:]_]draw_skin_under[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：`drop_popup.gd:57` 与 `256` 仅同文件内部自调，保留脚下影子与小七印环，新特效接管时收敛旧 96px 细光柱，不影响 `xiyou_ui_skin_2c`。 |
| `XState.gain_item` | 525 处（`git grep -nE '[^[:alnum:]_]gain_item[[:space:]]*\(' -- '*.gd'`） | 调用方 525 处逐处结论：不改返回值与入包逻辑、不碰逻辑随机数，仅在 `gained > 0` 且 `self == XState.current` 时通知 `XDropFx.on_state_item_gain`；非白名单道具立即 `tier==0` 早退，战斗／批量／商店抑制态不弹窗，后台线程走 `XMainThread.defer`。 |
| `XState.gain_gear` | 240 处（`git grep -nE '[^[:alnum:]_]gain_gear[[:space:]]*\(' -- '*.gd'`） | 调用方 240 处逐处结论：不改装备实例化、注册与随机流，仅在入包后把 `inst` 传给 `note_gain` 与 `XDropFx.on_state_gear_gain`；普通商店买入包了 `suppress_push/pop`，后台线程走 `XMainThread.defer`，`_ready()` 建树期延迟挂树零报错。 |
| `XBattleLogic.grant` | 20+ 处（战斗胜利与专项测试） | 调用方逐处结论：仅在发奖前后记录 `state.gear.size()` 切片写入纯显示数组 `rare_fx_drops`，不改经验、金币、掉落判定、保底和任何逻辑随机数；云端 `xiyou_determinism` 与全套战斗专项全绿。 |
| `XXmasShop.craft_spirit_mount` | 13 处（`git grep -nE '[^[:alnum:]_]craft_spirit_mount[[:space:]]*\(' -- '*.gd'`） | 调用方 13 处逐处结论：仅在事务 4 步全部成功返回前加一行 `XDropFx.emit_drop`，不改返回值、扣件或回滚；圣诞全套专项全绿。 |

## 验证与截图

- **云端选测（922 个受影响场景，16 片，100% 通过）**：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49881365219 （提交 `35583a361e`，基准 `9c66547622`，覆盖掉落、异化、破印、挂机、自动战斗、批量开图、赌场、圣诞、存档、确定性、输入处理、新界面等全部 922 个受影响场景，含 1 项偶发单跑通过 `xiyou_tianqi_brand.tscn`）。
- **本机单跑核心专项**：`xiyou_drop_fx.tscn`（提交 `35583a361`）→ **58/58 全绿**（覆盖 P1-1、P2-1～P2-8、P3-1～P3-3 全部断言）。
- **语法检查**：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py --root .` → 1,483 个 `.gd` 0 问题通过。
- **发行空壳**：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → 117 个脚本、1,286 个函数通过。
- **工具回归**：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → 25/25 全绿；`测试选测.py` 全绿。
- **三屏真机渲染截图（均已逐张目视复核，含新版去掉虚假战报字样＋像素朱印「绝」的第 4 档顶部小条，零裁切零重叠）**：
  - 16:9（1280×720）：`00_项目管理/归档/交付截图/luiluu_t823/16x9_t1.png`、`00_项目管理/归档/交付截图/luiluu_t823/16x9_t2.png`、`00_项目管理/归档/交付截图/luiluu_t823/16x9_t3.png`（含多件同出紧凑附列）、`00_项目管理/归档/交付截图/luiluu_t823/16x9_t4.png`（副标题仅「坐骑」）、`00_项目管理/归档/交付截图/luiluu_t823/16x9_hangup.png`
  - 20:9（1600×720）：`00_项目管理/归档/交付截图/luiluu_t823/20x9_t1.png`、`00_项目管理/归档/交付截图/luiluu_t823/20x9_t2.png`、`00_项目管理/归档/交付截图/luiluu_t823/20x9_t3.png`、`00_项目管理/归档/交付截图/luiluu_t823/20x9_t4.png`、`00_项目管理/归档/交付截图/luiluu_t823/20x9_hangup.png`
  - 手机竖屏（720×1280，移动端 50% 半粒子）：`00_项目管理/归档/交付截图/luiluu_t823/portrait_t1.png`、`00_项目管理/归档/交付截图/luiluu_t823/portrait_t2.png`、`00_项目管理/归档/交付截图/luiluu_t823/portrait_t3.png`、`00_项目管理/归档/交付截图/luiluu_t823/portrait_t4.png`、`00_项目管理/归档/交付截图/luiluu_t823/portrait_hangup.png`

## 待交叉核查

- 改动核心文件：`drop_fx.gd`、`drop_fx_rules.json`、`tianqi_data/drop_fx.json`、`battle_logic.gd`、`battle_scene.gd`、`drop_popup.gd`、`xstate.gd`、`treasure_batch.gd`、`casino_batch.gd`、`xconfig.gd`、`xconfig_transfer.gd`、`xmas_shop.gd`、`item_scene.gd`、`options_scene.gd`、`shop.gd`、`skin_options_page.gd`；测试：`xiyou_drop_fx`、`xiyou_battle_stream`、`xiyou_drop_dh`、`xiyou_treasure_batch`、`xiyou_hangup_options`；随附分档总表 `00_项目管理/交付/luiluu_t823_分档总表.md`。

## 本分支提交

- `373560564`：T823 稀有掉落像素特效全游接入初版
- `939d9b613`：修正交付单截图仓内路径格式
- `2e06aa4e9`：T823 R1 返修分档规则、异化映射、停顿保护、BGM 恢复与去重并补齐分档总表
- `543d651f6`：更新三屏实机截图（第 4 档顶部小条去虚假战报字样并换像素朱印）
- `7e1275f65`：消除 `xiyou_drop_fx` 中 BGM 平滑回升测试的跨帧 delta 竞态（58/58 全绿）
- `35583a361`：修复云端 922 场景暴露的 7 项兼容与健壮性问题（云端 922/922 ＋本机 58/58 全绿）
- 随附本提交更新交付单与云端选测链接。
