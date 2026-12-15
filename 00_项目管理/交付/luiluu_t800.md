# 交付：luiluu/t800

- 车道／工作者：T800 圣诞E 活动结算、保底与套装掉落／cc（Opus＋medium，P8）
- 状态：可合并
- 依据：D353～D374；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md`（第三节套装效果、坐骑掉落）；接口审 `协作交接/核查报告/圣诞_接口审_小o.md`（P1-5、P1-6、P2-4、3.5、第六节 E 行）；`圣诞_设计审_小A.md` P1-7
- 前置：从 `luiluu/t798` 切出，已合入 `luiluu/t796`（R2，`1b79d66f6`）和 `luiluu/t799`（R2，`61fd6455f`），三处合并都没有冲突。没改 `xmas.gd`／`xmas_records.gd`／`xmas_gear.gd`／`xmas_trial.gd`
- 查重：`git log --all` 里没有 T800／xmas_rewards 的提交

## 变更记录草稿

## 2026-12-15 【cc·T800·未经审查】圣诞活动 E 卡：树顶坐骑固定率与按档保底、树根热红酒、圣诞老人套装八维与掉落效果（dev.待定）

- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_rewards.gd`（`XXmasRewards`，经 `XXmasRecords` 自动发现注册）：
  - 套装 351「圣诞老人套装」表外记录：4 件全属性 ×1.1、6 件再 ×1.25（满足的档位都生效）。套装表里**不放 bResult**：原版 `team_drop_factor` 用 `s.members()` 含替补累计套装掉率，圣诞套的掉落效果改由本模块只看出战者。
  - 2／4 件掉率：出战者里件数最高那人决定档位（全队取最高，不相加），+30%／+60%（4 件是总数）。只放大单独掷概率的行（`dropItems` 原始分母 > 1、`<Enemy Drops>` 低于 100%）；分母 ≤ 1／100% 的行算数据上的必掉，不放大，行上打 `xmas_sure`。首通、奖杯、洪荒奖励、元素之王赐福、活动坐骑、热红酒都不走这些行。
  - 4 件「打败首领多掷一次」：胜利结算时每只打败的首领（`XEnemy.boss_id`）把普通概率行再掷一次（独立子流 `<敌人>|xmas_extra`，每场只掷一次、结果缓存），照常过挂机／屏蔽过滤；倒下即发锁着时也在胜利时发（`xmas_extra`）。不含活动坐骑。
  - 6 件品质上浮：胜利或倒下入包的非活动装备 15% 在七档上升一档，最高不朽；神话不动不降，活动件不动，词缀不重掷，只改 `meta.quality`／`meta.ici`。
  - 树顶坐骑（固定率，不吃任何掉率、不吃 4 件多掷）：雪橇犬任何难度 1/50；麋鹿困难起 1/120；麋鹿王只第三档天灾 1/500、真洪荒 1/300；雪橇只第三档天灾 1/888、真洪荒 1/666。四只各自独立掷、各自记保底，天灾和洪荒分开记，保底存档 `flags.xmas_2026.rewards.pity`。连续 N−1 次合格胜利没出，第 N 次必出。难度按 T799 开战快照：困难起看夹过的难度（真洪荒算 8），天灾只认存档难度正好是 6，洪荒只认 `XHonghuang.is_honghuang`（事件改出的 7／8／9 难度不给麋鹿王和雪橇）。
  - 只算不写：`rewards()` 算出本场结果放 meta（再调不重掷）；`grant` 时 `commit` 才用 `XXmasGear.grant` 发进背包，**实例真入包**才清保底、记本档获得史 `history.mounts`（I 卡「驯鹿成群」读，合成消费不删）；没入包（掉落被别处清掉）按没出记。只写一次；输、逃不经过 `grant`，不写。
  - 树根胜利给热红酒：第一～三档每胜 1／2／3（占位），结算页加一行「获得热红酒 ×N」。
- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd`：`rewards` 追加坐骑与 4 件多掷；`drop_chances` 乘圣诞套倍率（只普通概率行）；`gain_drops` 跳过坐骑项（改由 commit 发）、6 件时给新入包装备掷上浮；`grant` 锁着时照发 `xmas_extra`，并调 `XXmasRewards.commit`。
- 修改 `core/map_transfer.gd`：`drops`（地图传送预览、怪物图鉴都走它）同口径乘圣诞套倍率。`ui/enemy_book.gd` 走 `XMapTransfer.drops`，不用改。
- 修改 `core/equip_suits.gd`：`suit_bonuses` 能读表外套装（id 超出原表时走 `XDB.rec`，按档过滤；启封档读不到）。
- 修改 `ui/gear_info.gd`（一行挂点，派单没列，见「偏离」）：圣诞套装的装备详情照招牌套写实际效果，不然 2 件显示「无额外加成」。
- 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xmas_rewards.gd`（及 `.tscn`），74 项。
- 玩家可见：活动期间打赢树根拿热红酒、打赢树顶有几率拿坐骑；穿圣诞老人套装时掉率、多掷、品质上浮生效。入口在 B 卡大厅树。

## 交接板

- 下一步：`battle_logic.gd` 交给 G 卡。I 卡读：`XXmas.has_history(s, "mounts", 底号)`（驯鹿成群）、`XXmasRewards.pity_of(s, key)`；「雪林伐木工」用 T799 的 `root_wins`。
- 需要用户决定：见下「要 Kyo 定」。

## 要 Kyo 定（按占位先做了，都是 `xmas_rewards.gd` 顶部常量）

1. 树根热红酒每胜：第一～三档 1／2／3（商店全买约 1580 酒，见 T797 `xmas_shop.gd`），不按难度加。
2. 套装 2 件掉率 +30%、4 件 +60%（总数），6 件品质上浮 15%；八维 4 件 ×1.1、6 件再 ×1.25。
3. 必掉的口径：数据上分母 ≤ 1（或 `<Enemy Drops>` 100%）的行算必掉、不放大；它们实战仍带原版 0.2 底倍率，不是真 100%。
4. 天灾／洪荒的麋鹿王、雪橇保底分开记（接口审建议）；麋鹿「困难起」含地狱、天灾、洪荒。
5. 6 件上浮只给有品质标记的装备，从史诗升到传说时写旧档 6，从传说升到不朽时写旧档 8（颜色 9，与原表多数一致）。

## 没做／偏离

- 改了派单没列的 `ui/gear_info.gd`（一行，只对 351 生效），理由见上。
- `enemy_book.gd` 没改：它走 `XMapTransfer.drops`，在那里统一改了。
- 合成灵影、成就奖励不在本卡（P2-5 归 B／C 卡、I 卡）。

## 进度账

- 圣诞活动（西游档，天启篇零影响）：22% → 33%（E 卡结算、保底、套装掉落完成并验过；入口等 B 卡、成就等 I 卡）。

## 可优化（流程／工具／效率）

- 测试里按种子重建同一场战斗时，敌人的神话判定用的是世界随机流，结果会不一样（本卡专项第一版因此在并行时偶发失败一次，已改成直接用找到的那一场）。写掉落专项时要先固定 `elite_roll`，或者复用同一批敌人。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic.drop_chances` | 27 处，非测试 4 处（`git grep -nE 'drop_chances[[:space:]]*\(' -- '*.gd'`） | 倍率 `XXmasRewards.drop_mult` 在启封档、天启篇掉落（`tq_drop`）、没出战者穿 2 件以上时都是 1.0，这时行不变、也不加 `xmas_sure` 键（专项 `no_suit_rows_identical` 逐字比对）。`XTianqiAlienGear` 只在启封档调，不受影响。 |
| `XBattleLogic.gain_drops` | 15 处，非测试 5 处（同上，换函数名） | 新增：跳过 `xmas_mount` 项（只有本模块会产出）；6 件出战时对新入包装备掷上浮，否则不取随机数。倒下即发（`resolve_collapse`）、胜利发奖两条路结果一致。 |
| `XBattleLogic.rewards`／`grant` | rewards 非测试 1 处；grant 非测试 18 处（多是别的模块同名 `grant`） | 非圣诞场 `battle_drops` 第一步返回空、不取随机数；没穿 4 件 `extra_drops` 返回空。`commit` 没有本场 meta 时直接返回、不建键（专项 `plain_no_flags`、`plain_rewards_identical`）。 |
| `XEquipSuits.suit_bonuses` | 3 处（`git grep -nE 'suit_bonuses[[:space:]]*\(' -- '*.gd'`） | 表内 id 照旧；超出原表才走 `XDB.rec`，启封档读不到圣诞号段，返回空，和原来一样。`XTianqiSuitFixed` 那一处只在启封档调。 |
| `XMapTransfer.drops` | 13 处，非测试 2 处（`git grep -nE 'XMapTransfer\.drops[[:space:]]*\(' -- '*.gd'`） | 启封档或招牌掉落路径时倍率为 1.0；西游档没穿套也是 1.0，预览数不变（`xiyou_enemy_book` 通过）。 |

## 验证

### 本机（`--audio-driver` 由并行测试.py 统一处理，无窗口，Godot 并发 2）

- `语法检查.py`：0 个问题；`发行空壳.py check` 退出码 0（116 个脚本，1284 个函数都有）
- `xiyou_xmas_rewards` 74/74（新专项；修好偶发后单独连跑 3 次都通过）
- 19 个场景全部通过（日志 `04_验证/本地结果/并行测试/20261215_125058_vo7f0t87`）：xiyou_xmas_rewards、xiyou_xmas_trial、xiyou_xmas_core、xiyou_xmas_gear、xiyou_elemental_king、xiyou_battle_drop、xiyou_honghuang_reward、xiyou_t683_abyss_drop_lock、xiyou_tianqi_rewards、xiyou_determinism、xiyou_enemy_book、xiyou_drop_record、xiyou_drop_dh、xiyou_tianqi_drop、xiyou_tianqi_suit_fixed、xiyou_tianqi_t778_suit_signatures、xiyou_tianqi_suit_cap、xiyou_t762_suit_end、xiyou_fest_road。其中 `xiyou_xmas_rewards` 并行时失败了 1 次（`extra_granted_under_drop_lock`），单独重跑通过；原因是测试按种子重建战斗，已在 `333fce683` 改掉。

### 云端选测

- 通过：提交 `2d977da3c`，基准 `1c873170b`（T798 合并点），467 个场景、16 片，最长一片 18.7 分钟；`gh run watch` 已前台确认跑完。Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49533705830
- 之后的 `333fce683` 只改了专项测试文件，没有重跑云端。

## 截图

- 本卡只有结算逻辑，入口在 B 卡；没有截图。

## 本分支提交

- 合并：`luiluu/t796`、`luiluu/t799`
- `a1be20de6` WIP：XXmasRewards 与接线
- `2d977da3c` 专项 xiyou_xmas_rewards
- `333fce683` 专项偶发修正
- 本提交：交付单

## R1 返修（cc，2026-12-15；对应小o 复核 `T800_复核.md` d7581707）

本单配 cc claude-opus-5-5＋medium：原执行方返修，随机流隔离。

### P2-1 圣诞取数改独立随机流

- `XBattleRandom.xmas_for(key)`（`battle_random.gd`）：没钉住（西游档）时每个键一条 `derive(master_seed, "xmas|" + key)` 的独立流（domain `xmas`），不再从共享 `reward` 取数；钉住（天启篇）时照旧 `reward_for(key)`，圣诞结算在启封档本来就关着，行为不变。
- 快照：只在用过圣诞子流时多一个 `xmas` 键，没用过的与原来逐字节相同；`restore` 认这个键（domain 须为 `xmas`）。
- `xmas_rewards.gd` 三处（4 件多掷、6 件上浮、树顶坐骑）`reward_for` → `xmas_for`，键名不变。
- **`battle_logic.gd` 没动**（T802 可直接合）。
- 回归（`xiyou_xmas_rewards` 第七节）：第二层深渊（图 38）、穿 4 件、表外首领倒下即发锁着（真走 `resolve_collapses` 上锁）→ `rewards` → `grant`。共享奖励流用替身：关圣诞时赐福那一次及之前给 0、之后给 0.5。开／关圣诞结算：共享流取数序列（序号、原因、事件）逐条相同；赐福都读第 7 个值、显示 1 件、入包 1 件；圣诞子流另有取数，关时为 0；快照往返与「按种子重建取数相同、不碰 reward」。
- 反向验证：临时让 `xmas_for` 一律返回共享流，5 条挂，其中 `iso_king_same_value` 读到 `[6,9,1,0,…]`，即复核说的「第 7 个值 → 第 10 个值，入包 1 → 0」；已还原。

### P3-1 套装效果接正式详情

- `XXmasRewards.suit_note_view(obj)`：照 T778 招牌套写法把 2／4／6 件三行（`suit_lines`，文字未改）以 `<pos=APs …>` 追加进备注；`help_card.gd` `_content` 在 `signature_note_view` 后加一行调用，`detail_rows`（`gear_detail.gd`、`skin_gear_detail.gd`）与 `content`（悬浮说明卡）都走这里。启封档、不是套装 351 件、套装记录没登记的原样返回。
- 显示顺序 2→4→6（APs 后插在前，所以倒着追加）。旧 `XGearInfo.details` 不读备注，不会重复。
- 专项第八节：帽子的正式详情、说明卡都有三档、各只出现一次、顺序对；普通防具 `suit_note_view` 原样。
- **玩家可见文字待小A 审**：三行原文见 `xmas_rewards.gd` `suit_lines`，渲染出来是「套装：圣诞老人套装（2件）掉落率 +30%（只算出战的人）」「（4件）全属性 +10%；掉落率改为 +60%；打败首领多掷一次掉落」「（6件）全属性再 +25%；掉到的装备有 15% 几率品质上浮一档（最高不朽）」。

### 天启篇

- 零改动：`xmas_for` 钉住分支即原调用；`suit_note_view` 启封档首行返回。

### 验证（本机，Godot 并发 2）

- `语法检查.py` 0 问题；`发行空壳.py check` 通过（116 个脚本，1284 个函数都有）。
- xiyou_xmas_rewards 86/86、xiyou_battle_drop 19/19、xiyou_t683_abyss_drop_lock 23/23、xiyou_elemental_king 1107/1107、xiyou_determinism 372/372。
- `检查.sh --affected 1c873170b --cloud` 通过：云端选测提交 `cf79670bc`（增量基准 2d977da3c，173 个场景、3 片，16 个沿用车道结果），事件对照空绿无基线外新增。Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49582828044

### R1 提交

- `3050ebf9e` P2-1 独立子流＋隔离回归
- `cf79670bc` P3-1 套装行接正式详情
- 本提交：交付单 R1 节

可合并（待换家复核 R1）。
