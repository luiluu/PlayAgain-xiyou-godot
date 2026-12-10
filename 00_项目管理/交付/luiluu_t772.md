# 交付：luiluu/t772

- 车道／工作者：C 规则·数值／cc 车道（Opus＋medium，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-10 【cc·T772·未经审查】启封随机词条 1～7 条、全武器词条吸取、七印七条（dev.待定）

- 随机词条数按品质 1／2／3／4／5／6／7；每件特效／传说上限按品质：史诗、传说 2／0，不朽 3／1，神话 3／2（`affix_table.json` `qualities.per_item_max`）。掷到的层满了只往低层退，低层空了才往高层找，且难度几率为 0 的层不给（原来特效满了会先爬到传说）。
- 新增 `XTianqiWeaponAbsorb`（异化工坊「武器词条吸取」页）：传说 1、不朽 2、神话 3 次；材料是背包里没穿、没锁、没占用的武器或副手；只换 `tianqi_affixes`／`qiyin.affixes` 里的一条，原样带阶、成色、变体，加记 `absorbed: true`；次数用完后只能覆盖已吸取的条。
- 重铸默认跳过吸取来的条，主动点要二次确认，洗完释放一次；锁一条洗其余时不洗、不收钱。说明行标〔吸〕。
- 【返修 R1】七印毕业武器吸取过的条可在工坊确认重铸、释放名额：只开放被吸取的槽，七印原生词条、真印前 3 极和印记不动；定价、二次确认同普通武器；七印装备不做「锁一条洗其余」。祭坛熔炼换入后检查每件特效／传说层上限（神话 3／2），菜单和结算都拒，拒后两件和印屑不动。工坊下拉里同名装备后缀「（N条，吸M）」。
- 七印武器和套装件七条；真印前 3 条极、后 4 条保底上品、极 6%。祭坛熔炼只收套装件。
- 数据门禁：`天启篇数据校验.py` 新增 `affix_slots`。
- 玩家可见：启封没开放，正式版看不到变化。

## 交接板

- 下一步：T687 复量按本单的新配装重算进攻面（见下「T687 复量输入」）；与 T771 合并时留意 `tianqi_qiyin_equip.gd`（两条车道都会碰，本单没动刻印代码）。
- 用户试玩说明：启封装备按品质带 1～7 条词条；大厅异化工坊多一页「武器词条吸取」。
- 需要用户决定：吸取的精魂价（草案，没核）＝这条阶的重铸起步价 × 层倍数 1／2／3（基础／特效／传说），只在 `affix_table.json` `absorb_cost` 一处，不随重铸次数涨价。
  取整口径：先用未取整的场钱起步价（`_line_units × 层倍数 × 场钱 × 难度价格倍数`）一次乘完，再整体取两位有效数字；不是「已显示的重铸价再乘倍数」（后者最大差约 5.3%）。以此为准，待 Kyo 拍板价。

## 验收（设计稿第八节卡 B 五条）

| 条 | 结果 | 依据 |
| --- | --- | --- |
| 1 条数 1～7、层上限、零重复零空槽、门禁 | 过 | `xiyou_tianqi_weapon_absorb` `slots_1_to_7`（七档 × 五栏位 × 四阶 × 五难度各 12 件）、`caps_reached`、两条溢出退层；`天启篇数据校验.py` 退出码 0；`AffixSlotRules` 6 条反例测试 |
| 2 吸取硬规则 | 过 | 同场景 `low_refused_*`、`cap_*`、`overwrite_ok`、`mat_*`、`tier_block`、`dup_block`、`special_cap`、`legendary_cap`、`fixed_untouched`、`qiyin_absorb`（印记不变）、`poor_rollback` |
| 3 重铸联动、说明卡〔吸〕 | 过 | `reforge_skip`、`lock_skips_absorbed`、`page_reforge_ask／do`、`desc_mark`、截图 |
| 4 七印衔接 | 过 | `true_grades`（2000 件抽检）、`qiyin_seven`、`melt_weapon_refused`、`xiyou_tianqi_qiyin_drop` |
| 5 西游隔离、T687 交接 | 过 | `plain_none`、`xiyou_affix_absorb`、`xiyou_determinism`、`xiyou_alien_workshop` 通过；全量云端由总装兑现 |

## T687 复量输入（不沿用 v0.17 旧估数）

- 四件进攻位（武器、副手、项链、戒指）从 3 条扩到 6～7 条：特效每件最多 3 条，合计最多 12 条（原 8 条）；传说每件神话 2 条、不朽 1 条，同名仍只生效最高一条。单个进攻词条仍是每件最多 1 条、四件合计 4 条。
- 武器可定向吸取 1／2／3 条，复量的毕业配装要按「武器带指定的极品条」算。
- 七印真印装备由 3 条全极变成 3 极＋4 上品（极 6%）。
- 重铸「锁一条洗其余」按条数收钱，七条装备一次要付 6 条的 3 倍价，比原来三条贵约 3 倍。经济复量时一并看。
- v0.17 的 +112% 作废。

## 会静默交互的地方（给复核和总装）

- **`XGear.quality_exempt`**：它把带 `tianqi_affixes` 的装备排除在品质重算外。以前普通品质不带词条、会被重算，现在也排除了（和优秀以上一致）。只影响天启篇存档。
- **装备随机流**：每件装备掷的次数变多，同一存档种子掉出来的词条会和以前不同；装备本体、名字、`tq_seed_id` 不变（`xiyou_tianqi_random` 的 `r2_merchant_items` 按新规则重录，核对过这四项相同）。
- **防御封顶**：T530 的减伤、单系抗、回复、再释放封顶在 `personal_parts` 汇总处，七条装备照吃，不用改。
- **九线账**：`bucket_of` 不看词条条数，不受影响。
- **被动缓存 `_pm_base`**：签名不含 `tianqi_affixes`；词条不进这张表（攻击力等走 `param_rate` 现读），吸取后另对全队 `refresh_passive`。
- **T771**：它若退掉刻印 `qiyin.kind="engrave"`，本单 `XTianqiWeaponAbsorb` 认的是 `qiyin` 字典里的 `affixes`，没有词条的刻印武器本来就不能当目标，合起来不会多出路径。
- **卡 C（破印兵器）**：固有特效不要写进 `tianqi_affixes`，否则会被吸取换掉。

## 进度账

- 部分：天启篇不进主表，无

## 可优化（流程／工具／效率）

- 建议：工坊列表里同名武器分不清（截图里三把同名），加一行品质／条数；原来重铸页就这样，归界面车道。
- 已做：祭坛熔炼选副件时只显示条数和成色小计（七条全列会超出选项框）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiAffixRoll.set_affixes` | 4 处（`git grep -nF 'XTianqiAffixRoll.set_affixes' -- '*.gd'`，不算测试） | 重铸 2 处、系别法宝说明 1 处、本单吸取 1 处；只多了〔吸〕标记，没吸取过的文字不变 |
| `XTianqiReforge.reforge` | 1 处 | 工坊按钮；新参数 `redo_absorbed` 缺省 false，普通条照旧 |
| `XTianqiReforge.reforge_locked`／`can_lock` | 各 1 处 | 工坊按钮；没有吸取条时行为不变 |
| `XTianqiMoney.lock_price` | 2 处 | 工坊标价、重铸扣钱，同一个口径 |
| `XTianqiQiyinDrop.melt_check` | 2 处 | 都在 `XTianqiQiyinEquip`；武器一律 `kind_mismatch` |
| `XTianqiQiyinDrop._roll_grades` | 7 处 | 掉落、兑换、七首之龙；真印多抽 4 次随机数 |
| `XTianqiQiyinEquip.roll_affixes`／`affix_line` | 4 处／6 处 | 条数跟 `grades`；词条不带阶时照旧按四阶 |
| `XTianqiAffixRoll.ensure_affix` | 1 处 | 深渊商人珍藏：神话可留 2 条传说 |
| `XAlienWorkshop.set_value`／`_cancel_confirm` | 页面内部 | 只多清一个 `confirming_tq`；西游档不会置它 |

开关：`XTianqiWeaponAbsorb.ENABLED`（false＝没有吸取，已吸好的照旧生效）。

## 截图

- `03_再刷重制_Godot/04_验证/t772_shots/absorb.jpg`
- `03_再刷重制_Godot/04_验证/t772_shots/absorb_confirm.jpg`
- `03_再刷重制_Godot/04_验证/t772_shots/reforge_confirm.jpg`（顶上那行「已有同名词条」是截图脚本强按灰钮留下的，正常点不到）

## 验证

- 没跑云端：派单要求本机只跑相关专项，复核后由总装合批统一跑全量。
- 本机：49 个相关场景（含 `xiyou_determinism`、`xiyou_affix_absorb`、`xiyou_alien_workshop`、`xiyou_tianqi_qiyin*` 主要几个），48 个一次过，`xiyou_tianqi_random` 1 条旧金样重录后通过。合 main 后再跑 5 个场景全过。
- `xiyou_tianqi_weapon_absorb` 67/67。`选测.py HEAD --list` 里没跑的：事件对照四份、几个截图工具场景和与本单无关的界面场景（总装全量会跑）。
- `天启篇数据校验.py` 0、`工具回归.py` 全过、`发行空壳.py check` 0、语法检查过。

## 本分支提交

- 8885b0a19 词条 1～7 条、吸取、七印七条
- 其后一条：截图、发行空壳登记、商人金样重录
