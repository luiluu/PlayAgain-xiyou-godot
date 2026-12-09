# 交付：luiluu/xa-t784

- 车道／工作者：T784（西游档装备品质取词条最高档，含老档）／小A（派单配 Gemini 4 Neon＋high；本会话实际由 Claude Opus 5.5 执行）
- 状态：可合并
- 依据：D345 Kyo 12-09 事项 157（玩家截图「星辰耀光·洪荒」带混沌神话特效只显示★★，Kyo 选「改，新掉落和老存档里的装备都按最高品质算」）；公共规矩 v1.8＋附则 A。

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T784 西游档装备品质取底子与词条里最高的那档，老存档读档时只升不降重算（dev.待定）

- 玩家可见：带混沌神话词条的装备显示★★★、品质行「神话（混沌特效）」；带神话特效词条的不会再被后合的低档词条压低。老存档读档时已有装备按同一规则重算（只升不降），词条、数值、锁定、插槽、强化都不动。
- 代码：`modes/xiyou/core/gear.gd` 新增开关 `XGear.QUALITY_TOP_V784`（默认 true，false 回旧行为）、`quality_rank`／`top_quality`／`quality_exempt`／`migrate_top_quality`；`roll_item` 末尾取最高档；`modes/xiyou/core/xstate.gd` `from_dict` 在 `revert_exclusive_affixes` 后调迁移。天启篇（`XTianqi.active`）掉落与读档都不走这里。
- 测试：新增 `tests/xiyou_t784_quality_top`（32 项）；`tests/xiyou_equipment` 原版对照段关开关比；`tests/xiyou_merchant29` `keep.plain_unprotected` 改成开关关时断言、另加 `keep.plain_top_t784`。

### 原版对照（只为记录）

原版一样：`js/plugins/DreamX_RandomPrefixesSuffixes.js:1258-1259` 合词条是 `for (var notetag in prefixSuffixItem.meta) newItem.meta[notetag] = prefixSuffixItem.meta[notetag];`，逐键覆盖，最后合进的那条词条的 `<quality:N>` 定整件品质；v0.62 的 codex 运行时也没有事后取最大的包装（`meta.quality =` 只在三法宝、魔冠、心钢等自己的装备上写死）。Godot `XGear.combine` 的 `item.meta.merge(meta, true)` 是照搬。星辰耀光·洪荒（Armor 4485，底子 9）最后三行都是神话特效（14）／混沌神话（15）混池，先中混沌、后中两条神话特效就落回 14。

### 规则口径

- 「最高」按七档再按旧档比（`grade_of(q)×16＋q`，与 `XSafeSell.rank` 同序）：12 超·神器（神话）高于 13 Mod专属（不朽），15＞14＞12。只比数字会把 12 的装备「升」成 13，七档反而掉一档，所以不用纯数字。
- 候选：底子模板的 meta、`affixIds` 里每条词条的 meta、装备现在的品质（只升不降）。比现值高才改；ici 跟最高那条走（那条没有 ici 就去掉）；同档留现值。
- 不耗随机数：只读 `affixIds` 和数据库，掉落的随机序列、下一件装备都逐位不变（专项 `drop/no_extra_rng`）。
- `note` 里的 `<quality:N>` 标签不动（原本就是底子＋各词条备注拼起来的）。

### 读档迁移

- 范围：背包 `s.gear`、全部角色身上（`raw_equip_list`）、全部仓库的武器防具；按 `is_same` 去重。
- 跳过：天启篇档（`is_tq`）整段不跑；没有 `affixIds`、`meta` 不是字典、底子模板找不到的跳过不报错；未知词条号查不到 meta 就不算候选。
- 豁免（品质有意自定，不重算）：天启篇实例（`tianqi_affixes`／`qiyin`／`tq_reward`）、云裳天衣（`XYunshang.is_robe`，`yunshang_orders.gd:434` 有意保天衣自己的品质）、魔冠（`XDemonCrown.is_gear`，`demon_crown.gd:207-227` 自定 12／14／15）、三法宝（`XThreeGrowth.spec_of`，固定 9）。
- 其余会改 `meta.quality` 的地方：`test_mode.gd:195`（测试模式加速词条，只升到 ≥13 的最高档，与新规则同向）、`tianqi_qiyin_equip.gd:87`、`tianqi_jinran.gd:1188`（天启篇）、`fest_ring.gd`（冠军戒指没有 affixIds，迁移不碰）。
- 幂等：迁移后 `top_quality` 对每件都返回空，再存再读不变（专项 `save/idempotent`）。
- 计数：迁移把「读前偏低件数／已升件数／迁移后仍偏低件数／跳过件数」记在 `XGear.last_quality_migrate`，有改动时打一行日志 `[T784] 装备品质重算：扫描 N 件，读前偏低 N 件，已升 N 件，迁移后仍偏低 0 件，跳过 N 件`。专项里的样例档：扫描 7 件，读前偏低 3 件（背包、身上、仓库各一件改前掉的星辰耀光·洪荒），已升 3 件，迁移后仍偏低 0 件，跳过 1 件（底子不存在的坏件）。没拿到玩家真实存档，真实档的件数没量。

### 按品质判断的地方逐个查

| 位置 | 读的是什么 | 新品质下的结论 |
| --- | --- | --- |
| 安全出售／一键出售 `safe_sell.gd:186-200` `plan` | 筛选按 `XQuality.legacy(e)`（读 `meta.quality`）在不在所选档；保留原因另按各词条品质（`affix_info` 读 `affixIds`）比门槛 | 带混沌词条的件旧档变 15：挂机只开到「神话★★及以下」（旧档 0～14）时连筛选都进不去，不会卖（专项 `sell/tier_off_old_sold_new_kept`：改前那件门槛关掉会被卖、改后不卖）；门槛「神话特效★★及以上」两边都留（`sell/tier7_neither_sold`）；一键出售神话档、默认门槛照旧保留（`sell/onekey_myth_kept`） |
| 挂机自动卖出 `hang_up_auto.gd:428-440` `sell_legacy`／`after_battle_sell` | 同上 `SellWeapon.quality0～15`＋`XSafeSell.plan` | 同上，按新旧档走 |
| 关掉安全出售时的旧筛法 `XItemMarks.sellable_gear` | `meta.quality` | 同向，按新档 |
| 屏蔽 `pingbi.gd:52-63` `filter_drops`、挂机屏蔽 `hang_up.gd:195-201` | **掉落表模板**的 `meta.quality`（`{kind,id}`，掷词条之前） | 不受影响也改不了：屏蔽发生在掷词条前，那时还不知道会出什么词条；要按成品品质屏蔽就得先掷再筛，随机数消耗和掉落顺序都会变。见「异议」 |
| 排序 `gear_query.gd`（`XGear.quality`）、列表名色 `XQuality.list_color`、星级 `XQuality.stars`、品质行 `XQuality.label` | `meta.quality` | 全部按新档；`gear_query` 缓存签名里带 `quality(item)`，不会读到旧值 |
| 法宝喂养 `fabao_feed.gd:27` `grade_of`／`eligible` | `meta.quality` 的七档，**按档精确归桶**（不是「这一档及以下」） | 带混沌词条、原来落在不朽桶的件现在进神话桶：喂「全部不朽装备」不会再把它吃掉，只会更保护 |
| 魔冠 `demon_crown.gd:207` | 自己按备注里 14／15 取大 | 已豁免，不动 |
| 成长锻造 `growth_forge.gd:256` | 只拿 `quality_name` 显示 | 显示跟新档 |
| 天启篇各处（`tianqi_drop`、`tianqi_gear`、`tianqi_affix_roll`、`tianqi_ring_style`） | — | 天启篇不走新规则，零变化（专项 `tianqi/*`） |

### 测试与验证

- 本机专项（`--headless --audio-driver Dummy`，`并行测试.py --jobs 2`）：`xiyou_t784_quality_top` 32/32；`xiyou_equipment` 1254/1254；`xiyou_merchant29` 141/141；首轮同批另跑 `xiyou_determinism`、`xiyou_yunshang`、`xiyou_yunshang_shop`、`xiyou_test_mode`、`xiyou_demon_crown`、`xiyou_battle_drop`、`xiyou_hangup_auto`、`xiyou_item_marks`、`xiyou_sell_lag`、`xiyou_three_growth`、`xiyou_affix_rate`、`xiyou_quality_icons`、`xiyou_gear_ui`、`xiyou_tianqi_drop`、`xiyou_tianqi_affix_roll`、`xiyou_save_transfer`、`xiyou_fabao_rework`、`xiyou_t683_abyss_drop_lock`、`xiyou_shop_multi_sell` 全过（`xiyou_equipment`、`xiyou_merchant29` 首轮挂在旧断言上，改断言后重跑通过，见上）。
- 专项覆盖：截图那件掉落复现（改前 14 ★★「神话（神话特效）」，改后 15 ★★★「神话（混沌特效）」、ici 15、名色神话色）、除品质外逐位一致且不多耗随机数、随机掷 200 件都等于底子与各词条最高档；12 高于 13、底子 9 不被 8 档词条压低；老档背包／身上／仓库三处升档、其余字段（含「[锁定]」名、插槽、强化次数）不变、开关开关读同一档只差品质、比词条高的不降、坏件跳过、天衣／魔冠／三法宝豁免、幂等、天启篇档不迁移；卖出三种配置；法宝喂养归桶；天启篇掉落开关开／关逐位一致（含 8 档词条压底子的情形）；开关关掉落照旧★★、读档不动。
- 反向验证（`07_开发环境/反向验证.py`，6 项都咬住）：掉落不取最高、按旧档数字比、读档不迁移、天启篇也取最高、迁移会降档、天衣不豁免。
- `语法检查.py`：1388 个 .gd 0 个问题；`发行空壳.py check`：退出码 0（102 个脚本，1087 个函数都有）；`工具回归.py`：全部通过。
- 云端选测（`--affected`，基准 `a3b10d632`）：第一轮 run 48277298247（提交 `a666e44be`）802 个场景只挂截图工具 `t784_shots`（真窗口工具在无头下没跳过，卡到超时），补上和 `t777_shots` 一样的无头跳过后第二轮提交 `d61e2859a` 802 个场景、16 片全部通过（最长一片 16.3 分钟）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48289077179
- 全量云端（`--mode full`）：没跑，照 12-09 安排由总装合批统一跑。

### 改前／改后截图（已入仓）

- 改前（开关关的新掉落，与玩家截图一致）：`00_项目管理/交付截图/luiluu_xa-t784/01_drop_before.png`
- 改后·新掉落：`00_项目管理/交付截图/luiluu_xa-t784/02_drop_after.png`
- 改后·老存档读回（改前那件存档、开关开读档）：`00_项目管理/交付截图/luiluu_xa-t784/03_oldsave_after.png`
- 截图工具：`tests/t784_shots.tscn`（真窗口，`--audio-driver Dummy`）

### 更新说明拟稿（待小A·文字审）

- 装备品质现在取底子和所有词条里最高的那档：带混沌神话特效的装备显示★★★，旧存档里的装备读档时也会自动按这个规则提升品质（只升不降，其他属性不变）。

## 异议

- 屏蔽（`pingbi`、挂机屏蔽）没按新品质走：它们在掷词条之前按掉落表模板的品质筛 `{kind,id}`，那一刻成品品质还不存在。要按成品品质屏蔽，得先把被屏蔽的也掷出来再筛，会多耗预掷随机池、改变之后所有掉落的结果，而且被屏蔽档的装备里也可能掷出混沌词条——开了屏蔽「传说」的玩家会开始收到原来不会出现的传说底子＋混沌词条装备。我倾向保持现状（屏蔽＝按底子品质不要这类装备），请 cc／Kyo 定；需要改的话单开一张卡。

## 交接板

- 下一步：cc 复核；0.05.02 全量云端由总装合批统一跑。
- 用户试玩说明：读旧档后，带混沌神话特效的装备从★★变成★★★，品质行写「神话（混沌特效）」；新掉的同类装备直接是★★★。
- 需要用户决定：无

## 进度账

- T784 西游档装备品质取最高档：0% → 100%，掉落与读档迁移完成、专项与截图齐。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XGear.QUALITY_TOP_V784`（新增开关） | 测试 3 个文件（`git grep -n 'QUALITY_TOP_V784' -- '*.gd'`） | `gear.gd` 内 `roll_item`、`migrate_top_quality` 两处受控，false 完全回旧行为；`xiyou_equipment` 原版对照关掉、`xiyou_merchant29` 两态都断言、`xiyou_t784_quality_top` 两态都断言 |
| `XGear.roll_item`（行为变：末尾取最高档，签名没改） | 4 处生产调用（`git grep -nE 'roll_item\(' -- '*.gd' ':!*/tests/*'`）＋ `XGear.create` 经它（共 16 处 `XGear.create\|roll_item`） | `abyss_merchant.gd:425` 深渊商人：T547 已有的 forced 保档照旧，新规则再按七档补一次（12 不再被 13 顶掉）；`gear.gd:94/121/122` 普通掉落与至臻底材：取最高档；`yunshang_orders.gd:441` 云裳天衣：roll 后照旧用 `keep` 还原天衣自己的品质，结果不变（`xiyou_yunshang_shop` 过） |
| `XState.from_dict` 新增 `XGear.migrate_top_quality(s, is_tq)` | 1 处 | 在 `revert_exclusive_affixes` 之后，先还原专武词条再重算；天启篇档不跑 |
| `XGear.quality_rank`／`top_quality`／`quality_exempt`／`migrate_top_quality`（新增） | 只在 `gear.gd` 与 T784 专项里用 | 只读数据库，迁移只写 `meta.quality`／`meta.ici` |

## 本分支提交

- `76a4682f3` WIP: T784 西游档装备品质取底子与词条最高档（掉落＋读档迁移＋专项）
- `b2021e562` T784：原版对照专项关开关比、merchant29 普通掉落改断言；改前改后截图与截图工具
- `a666e44be` T784：补提交测试脚本 .uid
- `d61e2859a` T784：截图工具无头或没给 --out 时跳过；交付单初稿
