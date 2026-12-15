# 交付：luiluu/t796

- 车道／工作者：T796 圣诞A 公共状态日历表外注册／小A（Neon＋high，P8）
- 状态：可合并
- 依据：D353～D374；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md`；接口审 `协作交接/核查报告/圣诞_接口审_小o.md`（P1-2、第五节、第六节 A 行）

## 变更记录草稿

## 2026-12-15 【小A·未经审查】T796 圣诞活动 A 卡：公共状态、日历、表外注册与大厅覆盖路由（dev.待定）

- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas.gd`（`XXmas`）：锁定圣诞活动总开关（`ENABLED`）、日历配置（`2026-12-20` 起、`2026-12-24` 圣诞老人到达、`2027-01-03` 结束留残树、`GRACE_DAYS=3` 收尾至 `01-05`、`01-06` 离开；红袜子在线窗口左闭右开 `[2026-12-24 23:30, 2026-12-25 00:30)`）、可注入测试时钟（`TODAY_OVERRIDE`／`NOW_OVERRIDE`）、西游档身份守卫（`is_xiyou_save`／`db_xiyou_allowed`）、只读空 `flags["xmas_2026"]` 读写接口、全部表外号段与 B～I 共用识别助手。
- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_records.gd`（`XXmasRecords`）：独立表外注册中心与大厅 Map004 覆盖路由。不改动共享 `XDB.table` 长度，按档身份过滤返回，区分永久常驻（装备／坐骑／红袜／套装／配套技能与状态，与日期及 `ENABLED` 解耦）与活动门控（敌人／敌群），双重真实源冲突校验拒绝覆盖正式源；大厅缓存键纳入档模式、总开关、活动阶段与覆盖层签名，跨模式切换与跨日自动失效重读；支持全局类自动发现，B～I 后续卡无须再改 `xdb.gd`。
- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xdb.gd`：在 `XDB.rec`（仅 `id >= t.size()` 表外分支）接入 `XXmasRecords.has_out_rec/out_rec`，在 `XDB.map`（仅 `map_id == 4`）接入 `XXmasRecords.lobby_cache_stale/patch_lobby_map`；表内快路 `_rec_xiyou` 与共享表长零改动。
- 新增 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xmas_core.gd`（及 `.tscn`）：覆盖日期边界、小时级红袜窗口、非法日期防护、空档与启封档守卫、只读空 flags 不建键、表外注册与永久／门控解耦、真实源冲突拒覆盖、冷启动读档兼容、大厅跨模式缓存切换（西游 ↔ 启封 ↔ 空档），以及真实 `Kit.new_game()` 天启篇零影响夹具（`to_dict`、Map004、表外查询与启封随机流零变化）。

## 交接板

- 下一步：合并 T796 后，并行推进圣诞活动 B（大厅／在线袜／商店／合成）、C（常驻装备／全职业／D370／绑定）、D（树根树顶六场与挂树）、I（成就／称号／文案）四条车道；各卡直接复用下文公共签名与号段表，无须再编辑 `xdb.gd`。
- 用户试玩说明：底层基础接口卡，玩家侧暂无直接可见玩法变化。
- 需要用户决定：无。

## 进度账

- 圣诞活动（西游档，天启篇零影响）：0% → 11%（A 卡公共状态、日历、表外注册与大厅路由完成并验过，待 B～I 逐卡接入）。

## 可优化（流程／工具／效率）

- 已做：`XXmasRecords` 提供静态／惰性注册与按全局类自动发现（`AUTO_RECORD_CLASSES`／`AUTO_LOBBY_CLASSES`），B～I 后续 8 张卡只需按约定提供静态注册钩子即可自动接入 `XDB.rec` 与 `XDB.map(4)`，彻底避免多车道串行抢改 `xdb.gd`（回退：将 `XXmas.ENABLED = false` 并移除对应注册项即可）。

## 给 B～I 卡的公共接口与号段名册

### 一、锁定表外号段表（全仓实测零冲突）

| 类型／表 | 正式源表长基准 | 圣诞保留号段 | 已分配明细 | 永久／门控 |
| --- | ---: | --- | --- | --- |
| `Weapons` | 4005 (`0..4004`) | `4101～4110` | `4101` 天灾圣诞树（70级武器、不朽）；`4102` 圣诞老人的礼物袋（50级武器、传说、套装件，与 4101 互斥） | 永久常驻（仅守西游档） |
| `Armors` | 8001（表内追至 8013） | `8201～8230` | 套装 `8201` 帽子、`8202` 红袍、`8203` 厚绒裤、`8204` 雪地靴、`8205` 圣诞老人之影（形态 19、D370）；散件 `8206` 冬青棘环、`8207` 冻铃、`8208` 雪绒护手、`8209` 姜饼人、`8210` 枯冬青花冠；坐骑（坐骑栏 16、全 D370）`8211` 凛冬巨型雪橇犬、`8212` 圣冬麋鹿、`8213` 圣冬麋鹿王、`8214` 圣诞老人的雪橇、`8215` 圣冬雪夜灵影（禁被吸）；特别礼物 `8216` 圣诞老人的红袜子（神武栏 17） | 永久常驻（仅守西游档） |
| `Items` | 3064 (`0..3063`) | `3601～3620` | 预留（热红酒默认记在 `flags["xmas_2026"]["wine"]`，不占 Items 编号） | 永久常驻 |
| `Enemies` | 2028 (`0..2027`) | `9701～9730` | 树根三档 `9701～9703`；树顶噬冬古树三档 `9704～9706`；树顶冻枝三档 `9707～9709`；`9710～9730` 预留 | 受 `ENABLED` 门控（不锁日期，保护跨日结算） |
| `Troops` | 2030 (`0..2029`) | `9701～9720` | 树根敌群 `9701～9703`；树顶敌群 `9704～9706` | 受 `ENABLED` 门控 |
| `Skills` | 10634 (`0..10633`) | `19701～19740` | `19701` 挂灯引爆、`19702` 之影寒冰、`19703` 雪原冲撞、`19704` 鹿角回击、`19705` 挂树冻住、`19706` 古树主攻、`19707` 冻枝技能；`19708～19740` 预留 | 永久常驻 |
| `States` | 2792 (`0..2791`) | `19701～19740` | `19701` 挂灯、`19702` 挂树冻住、`19703` 冻铃降敏、`19704` 鹿角减疗、`19705` 冬王威压、`19706` 礼物雨减伤、`19707` 姜饼人复活标记、`19708` 平安夜99级先手、`19709～19712` 冬青棘环四选一预留 | 永久常驻 |
| `EquipSuits` | 301 (`0..300`) | `351～355` | `351` 圣诞老人套装（6 件：`4102` + `8201～8205`） | 永久常驻 |
| `Achievements` | 141（额外 142～147） | `148～156` | `148` 树下来客、`149` 雪林伐木工、`150` 凛冬之主、`151` 驯鹿成群、`152` 圣夜驭者、`153` 满身红装、`154` 熟客、`155` 守岁、`156` 满袜 | 仅西游档触发与展示 |
| `Designations` | 30（额外 31、41～47、51～53） | `61～64` | `61` 守岁人（`#f4c95d`）、`62` 凛冬之主（`#6ecbff`）、`63` 圣夜驭者（`#e5484d`）、`64` 圣诞老人的熟客（`#f5f7fa`） | 纯展示全局共享（v0.6） |
| `Map004 Events` | 78（补丁占至 83 及 201～210） | `84～89` | `84` 诡异圣诞树／残树、`85` 圣诞老人、`86` 树旁预告、`87～89` 多格占位预留 | 仅西游档且 `lobby_visible` |
| `Icons` | 最高 340001 | `350000～350099` | 圣诞装备／坐骑／红袜／成就／称号独立 PNG 图标段（称号预留 `350081～350084`） | 按需 |

### 二、活动日历阶段口径

- 配置变量：`XXmas.ENABLED`（默认 `true`）、`START="2026-12-20"`、`SANTA_START="2026-12-24"`、`END_DATE="2027-01-03"`、`GRACE_DAYS=3`、`SOCK_WINDOW_START="2026-12-24 23:30"`、`SOCK_WINDOW_END="2026-12-25 00:30"`。
- 测试时钟注入：`XXmas.TODAY_OVERRIDE`（`"YYYY-MM-DD"`）与 `XXmas.NOW_OVERRIDE`（`"YYYY-MM-DD HH:MM"` 或 `"YYYY-MM-DD HH:MM:SS"`，优先于 `TODAY_OVERRIDE`）；收尾调 `XXmas.reset_clock_overrides()`。
- 阶段迁移（西游档且 `ENABLED=true`）：
  - `12-19` 及以前：`PHASE_BEFORE`（大厅零改动）
  - `12-20～12-23`：`PHASE_PRE_SANTA`（`active/trial_open/pre_santa/tree_alive/lobby_visible = true`；圣诞老人未到）
  - `12-24～01-02`：`PHASE_SANTA`（`active/trial_open/santa_arrived/welcome_gift_open/shop_open/tree_alive/craft_open/lobby_visible = true`）
  - `01-03～01-05`：`PHASE_GRACE`（树枯萎留残树，`in_grace/santa_arrived/shop_open/stump_visible/craft_open/lobby_visible = true`，挑战与见面礼关）
  - `01-06` 起：`PHASE_ENDED`（圣诞老人离开，仅 `stump_visible/craft_open/lobby_visible = true`）
- 红袜子窗口：`XXmas.in_sock_window(s)` 采用左闭右开 `[2026-12-24 23:30:00, 2026-12-25 00:30:00)`（23:29 否、23:30 是、00:29 是、00:30 否）。

### 三、`XXmas`（`modes/xiyou/core/xmas.gd`）公共函数签名

- 档身份守卫：
  - `is_xiyou_save(s) -> bool`（显式看 `s is XState and not XTianqi.active(s)`；空档和启封档均返回 `false`）
  - `current_is_xiyou() -> bool`（仅给无 `s` 边界层）
  - `db_xiyou_allowed() -> bool`（供 `XDB.rec`/`XDB.map`，感知 `XTextFix._loading_tq` 兼容冷启动读档）
  - `save_mode_tag(s = null) -> String`（`"xiyou"`／`"tianqi"`／`"none"`）
- 时钟与日历：
  - `reset_clock_overrides() -> void`
  - `day_number(date: String) -> int`、`parse_datetime(text: String) -> Dictionary`、`datetime_unix(text: String) -> int`
  - `now_dict() -> Dictionary`、`today() -> String`、`now_unix() -> int`、`day_index(date := "") -> int`
  - `phase(s) -> String`、`current_phase() -> String`
  - `active(s) -> bool`、`trial_open(s) -> bool`、`pre_santa(s) -> bool`、`santa_arrived(s) -> bool`、`welcome_gift_open(s) -> bool`、`shop_open(s) -> bool`、`in_grace(s) -> bool`、`tree_alive(s) -> bool`、`stump_visible(s) -> bool`、`craft_open(s) -> bool`、`lobby_visible(s) -> bool`、`current_lobby_visible() -> bool`、`in_sock_window(s) -> bool`
- 只读空 flags 与受守卫读写（统一在 `s.flags["xmas_2026"]`）：
  - 只读（绝不建键）：`has_data(s) -> bool`、`peek_data(s) -> Dictionary`、`peek_section(s, key: String, default_val = null) -> Variant`、`wine(s) -> int`、`flag(s, key: String, default_val: Variant = false) -> Variant`、`has_history(s, bucket: String, entry: Variant) -> bool`
  - 写入（仅西游档落盘，非西游档返回脱离临时容器或 `false`/`0`）：`ensure_data(s) -> Dictionary`、`ensure_section(s, key: String, is_array := false) -> Variant`、`add_wine(s, delta: int) -> int`、`spend_wine(s, cost: int) -> bool`、`set_flag(s, key: String, value: Variant) -> bool`、`record_history(s, bucket: String, entry: Variant) -> bool`（兼容 JSON 读档后的 int/float 等值去重）
- 号段与类型识别助手：
  - `in_db_range(table_name: String, id: int) -> bool`、`is_lobby_event_id(ev_id: int) -> bool`
  - `is_xmas_gear_base(kind: String, base_id: int) -> bool`、`is_xmas_gear(rec) -> bool`
  - `is_seal_1691_exempt(rec) -> bool`、`is_xmas_weapon_conflict(rec_a, rec_b) -> bool`
  - `is_stocking(rec) -> bool`、`is_spirit_mount(rec) -> bool`、`is_xmas_mount(rec) -> bool`
  - `is_xmas_troop(troop_id: int) -> bool`、`tier_info(tier: int) -> Dictionary`、`title_def(title_id: int) -> Dictionary`

### 四、`XXmasRecords`（`modes/xiyou/core/xmas_records.gd`）公共函数签名

- 表外记录注册与查询（C/D/E/F/G/I 卡可调 `register_*` 或实现静态 `xmas_register_records()` 由自动发现懒加载）：
  - `register_rec(table_name: String, id: int, rec: Dictionary, permanent = null) -> bool`
  - `unregister_rec(table_name: String, id: int) -> void`
  - `register_provider(table_name: String, key: String, provider: Callable, permanent = null) -> bool`
  - `unregister_provider(table_name: String, key: String) -> void`
  - `has_out_rec(table_name: String, id: int, base_table: Array = [], s = null) -> bool`
  - `out_rec(table_name: String, id: int, base_table: Array = [], s = null) -> Dictionary`
  - `source_conflicts(table_name: String, id: int, base_table: Array = []) -> bool`
  - `audit_collisions() -> Array`
  - `clear_cache() -> void`、`reset_all() -> void`
- 大厅 Map004 覆盖路由（B 卡 `XXmasLobby` 实现静态 `xmas_register_lobby()` 调用 `register_lobby_overlay`，无须再改 `xdb.gd`）：
  - `register_lobby_overlay(key: String, hooks: Dictionary) -> bool`（`hooks` 含可选 `"patch_map": Callable(map_id, data, phase)`、`"keep_event": Callable(map_id, ev_id, s) -> bool`、`"cache_extra": Callable() -> String`）
  - `unregister_lobby_overlay(key: String) -> void`
  - `lobby_cache_key(s = null) -> String`、`lobby_cache_stale() -> bool`、`reload_lobby_map() -> void`
  - `patch_lobby_map(map_id: int, data) -> void`、`lobby_keep_event(map_id: int, ev_id: int, s = null) -> bool`、`lobby_event_slot_free(events: Array, ev_id: int) -> bool`

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDB.rec` | 4040 处（`git grep -nE 'XDB\.rec[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`；裸名 `rec(` 4077 处含其他类同名方法） | 调用方 4040 处逐处结论：新增分支严格位于 `id >= t.size()` 且位于全部既有表外分派之后；所有表内记录（快路 `_rec_xiyou` 与慢路）零变动（`xiyou_t574_lag` 全表 43141 条逐条比对 bad=0、`xiyou_t785_hot_gate` 27/27）；既有表外号段与天启篇／空档完全不命中圣诞号段，原样返回。 |
| `XDB.map` | 234 处（`git grep -nE 'XDB\.map[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`；裸名 `map(` 3454 处多为 `Array.map`） | 调用方 234 处逐处结论：仅在 `map_id == 4` 时检查 `XXmasRecords.lobby_cache_stale()` 与转发 `patch_lobby_map`；其余 200+ 地图零改动；Map004 在天启篇、空档、活动开始前或总开关关闭时一个字节不改，跨模式切档时缓存键变化自动作废重读（`xiyou_xmas_core`、`xiyou_fest_lobby` 均通过）。 |

## 验证

### 本机验证（前台单跑，全部带 `--audio-driver Dummy`）

- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1455 个 `.gd`，0 个问题
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：116 个脚本，1284 个函数都有（退出码 0）
- `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：25/25 全部通过
- `xiyou_xmas_core`：50/50 通过
- `xiyou_tianqi_save`：82/82 通过
- `xiyou_save_cold_load`：27/27 通过
- `xiyou_t574_lag`：44/44 通过（全表 43141 条快慢路 bad=0）
- `xiyou_t785_hot_gate`：27/27 通过
- `xiyou_fest_lobby`：155/155 通过
- `xiyou_json_cache`：106/106 通过（独立临时 HOME）

### 云端选测（`--affected`，751 个场景，分 16 片）

- Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49504063192 （已触发，按协调员指示未等跑完；全量云端由总装合批统一跑）

## 截图

- 本卡为底层接口卡，无 UI／美术变更，不涉及截图。

## 本分支提交

- `da2608767` T796 圣诞A：公共状态、日历、表外注册与大厅覆盖路由（天启篇零影响）
