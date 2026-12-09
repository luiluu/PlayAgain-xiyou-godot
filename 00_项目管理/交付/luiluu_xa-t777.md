# 交付：luiluu/xa-t777

- 车道／工作者：T777（装备列表优先显示身上穿着的）／小A（Gemini 4 Neon，P8）
- 状态：可合并
- 依据：Kyo 12-09「装备显示优先显示穿戴在身上的装备」；公共规矩 v1.8。

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T777 装备列表优先显示身上穿着的（物品页／检索／专武吸取／成长锻造／七印熔炼，两档生效）（dev.待定）

- 玩家可见：在背包装备页（含强化、镶宝珠、法宝喂入的选装备列表）、装备检索／排序面板、专武·特效吸取目标列表、制作页成长装备锻造原件（心之钢／狂妄）以及七印祭坛熔炼选主件中，身上穿着的装备会优先排在最前面（在有当前角色的界面里，当前角色穿着的排最前，其次是队里其他人穿着的，再其次是背包里的），同组内其余排序规则照旧，不改装备数据与存档，西游档与启封档两档均生效。

### 查重与全游戏装备列表盘点

先查 `git log --grep="排序"` 与 `git log --grep="装备"`：此前无「穿戴优先」排序改动（仅有原版 Codex 装备检索／排序与排序键性能优化 O-381／O-382）。全工程凡列出装备的界面逐一盘点如下：

| 序号 | 界面／选择框 | 代码位置 | 是否同时列「身上穿着」与「背包」 | 改前排序 | 本次处理 |
| --- | --- | --- | --- | --- | --- |
| 1 | 背包装备页（物品页·武器／护甲；兼作装备强化、宝珠镶嵌、法宝吞噬选装备入口） | `modes/xiyou/ui/item_scene.gd`、`ui/skin/skin_item_page.gd`、`core/gear_query.gd` | **是**（`bag_gear`＋`s.members()` 身上） | 背包在前＋队员身上在后，再按 `XGearQuery`（默认品质高→低）混排 | **已改**：穿着排最前（组内按所选排序照旧），背包序号 `carry` 不变；西游／启封两档生效 |
| 2 | 装备检索／排序面板（物品页／装备页右上角打开） | `modes/xiyou/ui/gear_search.gd`、`ui/skin/skin_gear_search.gd`、`ui/equip_scene.gd`、`core/gear_query.gd` | **是**（`XGearQuery.collection`：非候选态含背包＋全角色身上） | 背包在前＋按 `actor_id` 角色身上在后，再按 `XGearQuery.compare` 混排 | **已改**：当前角色穿着(0) → 在队其他人穿着(1) → 离队角色穿着(2) → 背包(3)，组内排序照旧；从装备页打开时传入当前 `actor().actor_id`；两档生效 |
| 3 | 专武·特效吸取 — 选目标专武 | `modes/xiyou/core/affix_absorb.gd`、`ui/merchant29_page.gd`、`ui/skin/skin_merchant_page.gd`、`ui/skill_scene.gd` | **是**（`s.gear`＋`s.members()` 身上开放专武） | 背包武器在前、队员身上在后 | **已改**：从技能页打开传入 `actor().actor_id`，当前角色穿着排最前 → 队里其他人穿着 → 背包；两档生效 |
| 4 | 制作页 — 成长装备锻造选原件（457 杰作利维坦选心之钢／458 杰作无我选狂妄） | `modes/xiyou/core/growth_forge.gd`、`ui/crafting.gd`、`ui/skin/skin_crafting_page.gd` | **是**（`s.gear`＋`s.members()` 身上原件，行末标「· 已装备／· 背包」） | 背包原件在前、队员身上原件在后 | **已改**：队员身上穿着的原件排最前（按队伍顺序），背包原件排在后面；两档生效 |
| 5 | 七印祭坛 — 熔炼选主件（启封档） | `modes/xiyou/core/tianqi_qiyin_equip.gd` | **是**（`in_bag(s)`＋`worn(s)`） | `in_bag(s) + worn(s)`（背包在前，身上按字典散列序在后） | **已改**：身上穿着排最前（在队成员按队伍顺序在前，离队角色按编号其次），背包在后 |
| 6 | 换装候选列表（装备页选槽位后） | `modes/xiyou/ui/equip_scene.gd` `_raw_candidates()`、`ui/skin/skin_equip_page.gd` | 否（仅背包可装件＋末行「卸载」） | 仅背包件按 `XGearQuery` 排，末行卸载 | 不用动 |
| 7 | 方桌大厅装备道具仓库 | `modes/xiyou/core/warehouse.gd`、`ui/warehouse.gd` | 否（储存仅列背包件，取出列仓库件） | 背包原序／存入序 | 不用动 |
| 8 | 黄金大厅星级通用仓库 | `modes/xiyou/core/star_warehouse.gd`、`ui/star_warehouse.gd` | 否（存放仅列背包件，取出列跨档仓库件） | 背包防具＋武器原序／存入序 | 不用动 |
| 9 | 商店买入／出售／一键出售 | `modes/xiyou/ui/shop.gd`、`ui/skin/skin_shop_page.gd` | 否（出售与一键出售仅列背包件） | 背包原序 | 不用动 |
| 10 | 异化工坊（异化装备、异化核刻印、装备重铸、吞器供体） | `modes/xiyou/ui/alien_workshop.gd`、`core/alienation.gd`、`core/tianqi_alien_gear.gd`、`core/tianqi_reforge.gd` | 否（均仅列背包未装备件，已装备不可操作） | 背包按获得序 | 不用动 |
| 11 | 专武·特效吸取 — 选消耗材料 | `modes/xiyou/core/affix_absorb.gd` `materials()` | 否（仅背包未锁定未装备材料） | 背包武器＋防具 | 不用动 |
| 12 | 法宝吞噬 — 喂入材料 | `modes/xiyou/core/fabao_feed.gd` `eligible()` | 否（选法宝走第 1 项物品页，材料按品质批量喂背包件） | 背包顺序 | 选法宝已随第 1 项生效，材料不用动 |
| 13 | 七印祭坛 — 熔炼副件／分解／献武器 | `modes/xiyou/core/tianqi_qiyin_equip.gd` | 否（均仅列 `in_bag(s)` 背包件） | 背包顺序 | 不用动 |
| 14 | 深渊／不朽商人装备池 | `modes/xiyou/ui/merchant29_page.gd` `pool_rows()` | 否（副本掉落池数据库原件） | 池表顺序 | 不涉及 |
| 15 | 装备页槽位／状态页装备栏／角色战力已装备／天衣铺神纹 | `equip_scene.gd`、`status_page.gd`、`power_panel.gd`、`yunshang_shop.gd` | 否（仅列已穿戴装备） | 槽位／队伍顺序 | 不用动 |
| 16 | 宝珠坊／镶嵌图鉴／更衣室／屠苏器谱 | `orb_shop.gd`、`inlay_book.gd`、`change_clothes.gd`、`tusu_forge.gd` | 否（非装备实例列表） | — | 不涉及 |

### 实现要点与可回退开关

- 在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/gear_query.gd` 新增静态开关 `XGearQuery.WORN_FIRST := true`（设为 `false` 一键回退至原排序）与穿戴优先档位函数 `XGearQuery.worn_rank_of(entry, f)`（`0` 当前角色穿着、`1` 队里其他人穿着、`2` 离队角色穿着、`3` 背包）。
- `XGearQuery.filter_entries` 在 `PRESORT_KEYS = true/false` 两条路径及 `sort == "original"` 下均先按 `worn_rank` 升序、再按原比较规则稳定排序，末行「卸载」保留在最后；`XItemScene` 缓存键纳入 `XGearQuery.WORN_FIRST`。
- `XGearQuery.collection(s, actor_id := 0)` 与 `XGearSearch.results` 按 `worn_rank` 优先排列；`XEquipScene.open_search()` 传入当前角色 `actor().actor_id`。
- `XAffixAbsorb.targets(s, actor_id := 0)`、`XMerchant29Page.absorb_rows(s, actor_id := 0)` 与 `XSkillScene.open_absorb()` 将当前角色穿着的开放专武排最前、队友穿着其次、背包最后。
- `XGrowthForge.owned_gear(s, id)` 与 `XTianqiQiyinEquip.melt_mains(s)`（并固化 `worn(s)` 为队伍顺序优先于离队角色）将身上穿着的装备排在背包前。
- 全程仅改显示排序，不改任何装备实例字段、背包序号或存档内容；不引入新玩家可见文案。

### 测试与验证

- **语法检查**：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` → 1385 个 `.gd` 0 个问题（通过）。
- **发行空壳检查**：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → 退出码 0（102 个脚本，1087 个函数都有）。
- **工具快速回归**：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → 25/25 全部通过。
- **本机核心专项**（`--headless --audio-driver Dummy`，单实例串行）：
  - 新增 `tests/xiyou_t777_worn_first.tscn`：47/47 通过（覆盖物品页两档、全部排序方式与 `PRESORT_KEYS` 一致性、背包序号不变、检索面板四档优先级、专武吸取、成长锻造 457/458、七印熔炼、存档零改动与 `WORN_FIRST = false` 回退）。
  - `tests/xiyou_gear_ui.tscn`：50/50 通过（同步更新 `weapon_rows_quality_sorted` 断言为穿着在前且组内品质降序）。
  - `tests/xiyou_item_list.tscn`：38/38 通过（原版 oracle 对照关 `WORN_FIRST = false` 并在末尾恢复）。
  - `tests/xiyou_gear_search.tscn`：68/68、`tests/xiyou_gear_query_cache.tscn`：11/11、`tests/xiyou_affix_absorb.tscn`：45/45、`tests/xiyou_growth_forge.tscn`：544/544、`tests/xiyou_tianqi_qiyin_equip.tscn`：105/105、`tests/xiyou_t368_gear_r9.tscn`：105/105、`tests/xiyou_ui_skin_1b.tscn`：85/85、`tests/xiyou_ui_skin_1c.tscn`：84/84、`tests/xiyou_ui_skin_card_k.tscn`：97/97、`tests/xiyou_ui_skin_card_n.tscn`：99/99 全部通过。
- **云端选测**（提交 `d4871aeb78`，分支 `ci/luiluu/xa-t777`，基准 `9d39c869a670d8815ed8f2fc6df5593311549aa6`）：104 个场景、3 片全部通过（最长一片 9.6 分钟），运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48248496611

### 改前／改后对比截图（全部 18 张均已入仓）

- 物品页·武器（西游档）：改前 `00_项目管理/交付截图/luiluu_xa-t777/01_item_xiyou_before.png` ｜ 改后 `00_项目管理/交付截图/luiluu_xa-t777/01_item_xiyou_after.png`
- 物品页·武器（启封档新皮肤）：改前 `00_项目管理/交付截图/luiluu_xa-t777/02_item_tianqi_before.png` ｜ 改后 `00_项目管理/交付截图/luiluu_xa-t777/02_item_tianqi_after.png`
- 装备检索／排序（西游档，从装备页打开）：改前 `00_项目管理/交付截图/luiluu_xa-t777/03_search_xiyou_before.png` ｜ 改后 `00_项目管理/交付截图/luiluu_xa-t777/03_search_xiyou_after.png`
- 装备检索／排序（启封档 R9 新皮肤，从装备页打开）：改前 `00_项目管理/交付截图/luiluu_xa-t777/04_search_tianqi_before.png` ｜ 改后 `00_项目管理/交付截图/luiluu_xa-t777/04_search_tianqi_after.png`
- 专武·特效吸取（西游档）：改前 `00_项目管理/交付截图/luiluu_xa-t777/05_absorb_xiyou_before.png` ｜ 改后 `00_项目管理/交付截图/luiluu_xa-t777/05_absorb_xiyou_after.png`
- 专武·特效吸取（启封档新皮肤）：改前 `00_项目管理/交付截图/luiluu_xa-t777/06_absorb_tianqi_before.png` ｜ 改后 `00_项目管理/交付截图/luiluu_xa-t777/06_absorb_tianqi_after.png`
- 制作页·成长装备锻造选原件（西游档）：改前 `00_项目管理/交付截图/luiluu_xa-t777/07_forge_xiyou_before.png` ｜ 改后 `00_项目管理/交付截图/luiluu_xa-t777/07_forge_xiyou_after.png`
- 制作页·成长装备锻造选原件（启封档新皮肤）：改前 `00_项目管理/交付截图/luiluu_xa-t777/08_forge_tianqi_before.png` ｜ 改后 `00_项目管理/交付截图/luiluu_xa-t777/08_forge_tianqi_after.png`
- 七印祭坛·熔炼选主件（启封档）：改前 `00_项目管理/交付截图/luiluu_xa-t777/09_qiyin_melt_before.png` ｜ 改后 `00_项目管理/交付截图/luiluu_xa-t777/09_qiyin_melt_after.png`

## 交接板

- 下一步：合并 `luiluu/xa-t777` 后即可关闭 T777。
- 用户试玩说明：在物品页（武器／护甲，含强化、镶宝珠、法宝喂入入口）、装备检索／排序面板、专武·特效吸取、成长装备锻造选原件与七印熔炼选主件里，身上穿着的装备现在都会优先排在最前面，西游档与启封档同时生效，不改任何装备数据与存档。
- 需要用户决定：无

## 进度账

- T777 装备列表穿戴优先显示：100%，全工程 16 类装备列表盘点完毕，5 处同时含穿戴与背包装备的界面全部完成两档穿戴优先排序、改前改后对比截图、专项单测与云端 104 场景选测。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XGearQuery.WORN_FIRST`（新增开关） | 28 处（`git grep -nE 'XGearQuery\.WORN_FIRST' -- '*.gd'`，另有 `gear_query.gd` 内部 3 处） | 4 处外部生产代码（`affix_absorb.gd:195`、`growth_forge.gd:56`、`tianqi_qiyin_equip.gd:475`、`item_scene.gd:230`）与 `gear_query.gd` 内部 3 处均受此开关控制，`false` 时完全回退至原排序；20 处测试行与 4 处注释均覆盖开／关双态。 |
| `XGearQuery.worn_rank_of`（新增函数） | 2 处（`git grep -nE '[^[:alnum:]_]worn_rank_of[[:space:]]*\(' -- '*.gd'`，不含定义） | 仅由 `gear_query.gd:278` 与 `gear_search.gd:188` 调用，只读列表项的 `worn_rank`／`owner` 返回 0～3 档位，不修改装备实例。 |
| `XGearQuery.filter_entries` | 5 处（`git grep -nE 'XGearQuery\.filter_entries[[:space:]]*\(' -- '*.gd'`） | 调用方 5 处逐处结论：`equip_scene.gd:188,193` 候选全是背包件（`worn_rank` 均为 3），排序与末行卸载不受影响；`item_scene.gd:271` 含 `owner` 与 `carry`，按预期将穿着的排最前且组内排序照旧；`tests/xiyou_gear_query_cache.gd:61,63` 验证 `PRESORT_KEYS` 开关两路完全一致（已通过）。 |
| `XGearQuery.collection` | 13 处（`git grep -nE 'XGearQuery\.collection[[:space:]]*\(' -- '*.gd'`） | 调用方 13 处逐处结论：`equip_scene.gd:114` 传入当前 `actor().actor_id` 使当前角色穿着排最前；`item_scene.gd:166` 走默认 `actor_id = 0` 使在队穿着排最前；11 处测试调用均向后兼容默认参数并通过云端 104 场景选测。 |
| `XAffixAbsorb.targets` | 5 处（`git grep -nE 'XAffixAbsorb\.targets[[:space:]]*\(' -- '*.gd'`） | 调用方 5 处逐处结论：`merchant29_page.gd:386` 传入 `absorb_actor_id`（从 `skill_scene.gd:589` 写入当前角色）实现当前角色→队友→背包排序；4 处测试调用均兼容默认参数并全过。 |
| `XGrowthForge.owned_gear` | 2 处（`git grep -nE '[^[:alnum:]_]owned_gear[[:space:]]*\(' -- '*.gd'`，不含定义） | 调用方 2 处逐处结论：均为 `growth_forge.gd` 内部（`71` 行 `forge_sources` 供制作页选原件与材料计数，`81` 行 `unlock` 仅判 `is_empty()`），不改变拥有集合与锻造逻辑，只把已装备原件排在前面。 |
| `XTianqiQiyinEquip.worn` | 4 处（`git grep -nE '(XTianqiQiyinEquip\.|[^[:alnum:]_])worn[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_qiyin.gd' '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_qiyin_equip.gd' '03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_qiyin_equip.gd'`，不含定义） | 调用方 4 处逐处结论：`tianqi_qiyin.gd:553` 与 `tianqi_qiyin_equip.gd:347` 为集合统计不受遍历序影响；`tianqi_qiyin_equip.gd:475` 供 `melt_mains` 保证在队穿着排在离队与背包之前；`tests/xiyou_tianqi_qiyin_equip.gd:251` 查 `.size() == 2` 通过。 |
| `XTianqiQiyinEquip.melt_mains` | 5 处（`git grep -nE '[^[:alnum:]_]melt_mains[[:space:]]*\(' -- '*.gd'`，不含定义） | 调用方 5 处逐处结论：`tianqi_qiyin_equip.gd:481` `_run_melt` 界面选主件穿着排最前；4 处测试（`t777_shots.gd:239`、`xiyou_t777_worn_first.gd:327,332`、`xiyou_tianqi_qiyin_equip.gd:328`）全过。 |

## 本分支提交

- `2585422c3` T777：装备列表优先显示身上穿着的（物品页／检索／专武吸取／成长锻造／七印熔炼，含专项测试与改前改后截图）
- `d4871aeb7` T777：更新 xiyou_gear_ui 武器列表断言适配穿戴优先排序（穿着在前、组内品质降序）
