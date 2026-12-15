# 交付：luiluu/t798

- 车道／工作者：T798 圣诞C 常驻装备全职业绑定／cc 车道（Opus＋medium，P8）
- 状态：可合并
- 依据：D353～D374；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md` 第一节、第三节；接口审 `协作交接/核查报告/圣诞_接口审_小o.md` P1-3、P1-9、P2-3、3.2、3.5、第五节、第六节 C 行
- 底座：已 fast-forward 合入 `luiluu/t796`（b1172975b，T796 圣诞A 公共底座）；没改 `xmas.gd`／`xmas_records.gd`／`xdb.gd`

## 变更记录草稿

## 2026-12-15 【cc·未经审查】T798 圣诞活动 C 卡：常驻装备定义、全职业、D370 难度适应豁免、两武器互斥、绑定三口拒收（dev.待定）

- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_gear.gd`（`XXmasGear`）：
  - 18 件活动装备（武器 4101、4102，防具 8201～8216）定义经 `XXmasRecords.register_provider` 表外注册（永久，不看日期和 `XXmas.ENABLED`，只在西游档查得到），由 A 卡自动发现接入 `XDB.rec`；共享表长度不变。
  - 每件照同部位原版件复制结构（头 3760、甲 3761、裤 3763、鞋 1857、护手 1095、项链 1097、戒指 3754、灵兽 4236、护符 3008、形态 5203、坐骑 4472、神武 4536、礼物袋 1093、圣诞树 1414），字段全部重写：名字、说明、部位、品质（史诗 4／传说 6／不朽 8／神话 14）、等级需求（50／70／不限）、`<PushDct>`、成长 `customParams`（99 级封顶）、套装标签（礼物袋＋帽袍裤靴＋之影挂 351），只沿用模板的随机词缀行；注册时剔掉会改坏活动件身份的词缀（专属角色、换武器／防具类型、别家套装、改等级需求；礼物袋模板因此去掉 10 个专属词缀）。模板灵兽的学技能特性 43 和形态模板的 `SvPngFd` 放大都不带进来。
  - `create/grant`：照常掷随机行；圣冬雪夜灵影另从深渊商人混沌池（10 条）随机强加三条不重复的混沌神话；冬青棘环领时四选一记在实例 `meta.xmas_holly`（效果由 F 卡实装）。生成后 `finalize` 兜底：写死 `PushDct`、恢复设计等级需求、清专属角色、去掉词缀带进来的别家套装、默认锁定。
  - 全职业 `any_class`、D370 `seal_ok`／`only_seal_1691`、两武器互斥 `weapon_conflict`／`release_conflict`、绑定 `is_bound`、档守卫 `blocks_gain`／`wear_allowed`。
- 修改 `core/actor.gd`：`can_equip` 先过档守卫（启封、空档不能穿活动件；读档期按目标档）；特性 54 封印对之影和五坐骑只豁免状态 1691 来源（别的状态、装备给的同槽封印照旧）；活动件跳过特性 51／52 类型门槛（等级、槽型、专属角色照旧）。`release_unequippable` 末尾接两武器互斥卸下。
- 修改 `core/equipment.gd`：`can_change` 在坐骑／形态格只被 1691 封、且身上或背包有豁免件时开放（没有豁免件时照旧封着，无活动路径零变化）；`dual_blocked` 先判两把活动武器互斥（装备页变灰、`change` 拒绝、最强装备跳过同一出口）。
- 修改 `core/xstate.gd`：`gain_gear` 对非西游档拒发活动件；西游档活动件改走 `XXmasGear.create`（其余装备仍 `create_prestige_drop`）。
- 修改 `core/item_marks.gd`：`can_sell`、`sellable_gear`（一键出售、旧挂机卖）排除活动件；`sell` 写入端兜底拒收（不给钱、不拿走）；`selling_price` 对活动件报 0（多选出售合计不虚报）。
- 修改 `core/safe_sell.gd`：`reason` 对活动件返回「圣诞限定」，排在锁定前（解锁后照样留下；新版一键出售、挂机、多选标记都走它）。
- 星级仓库、法宝喂养沿用实例 `meta.PushDct` 的既有拒收，不改代码。
- 新增专项 `tests/xiyou_xmas_gear.gd`（42 项）。
- 玩家可见：活动装备的名字、说明、特效行草稿（`xmas_gear.gd` 的 `DEFS`／`note_of`）待小A 文字审；玩法入口（商店、掉落、合成）在 B／D／E 卡，本卡合入后玩家还拿不到。

## 交接板

- 下一步：B（商店／见面礼／合成）用 `XXmasGear.grant(s, kind, base, {"holly": n})` 发件、`XXmasGear.create` 造灵影；E（坐骑掉落）同用 `grant`；F 卡按 `XXmasGear.holly_choice` 实装冬青棘环四选一效果；H（红袜吸取）按 `XXmas.is_stocking`／`is_spirit_mount` 接；图标到位后在 `XUI.icon_texture` 加 350000 段分流并把 `XXmasGear.USE_ART_ICONS` 打开（`art_path` 已按 `content/xiyou/img/christmas/<art>.png` 留名）。
- 用户试玩说明：本卡是装备底层，玩家侧暂无直接可见变化。
- 需要用户决定：见「要 Kyo 定」。

### 要 Kyo 定

1. 各件基础面板和每级成长是占位：基础面板抄模板件，成长按侧重项每级生命 +30、魔力 +10、其余 +3（史诗 ×0.8、传说 ×1、不朽 ×1.5、神话 ×2），99 级封顶（接口审 P3-2 也标了待落表）。
2. 模板件选择（决定随机词缀池的样子）：坐骑都用白马 4472 的 12 行、红袜用神魔战纹 4536、之影用特殊[泰坦] 5203 的 1 行；武器模板词缀行少（礼物袋 1 行、圣诞树 2 行）。要更多行就得另配词池。
3. 灵影三条混沌按 v0.6「从西游档全部混沌神话随机三条」做（池 10 条，含接口审第四节建议排除的再动／爆率／三回合不死／结算 ×1.5 类）；如 Kyo 改走接口审建议的三条固定，只改 `spirit_chaos`。

## 进度账

- 圣诞活动（西游档，天启篇零影响）：11% → 22%（C 卡常驻装备、全职业、D370、互斥与绑定完成并验过；入口与特效待 B／D／E／F／G／H／I）。

## 可优化（流程／工具／效率）

- 建议：`XUI.icon_texture` 给 350000～350099 加一条按 `XXmasGear.art_path` 读独立 PNG 的分流（同 `XElementalKing`），美术到位一次接上；归 B 卡或美术接入卡（`xui.gd` 不在本卡独占文件）。
- 建议：`star_warehouse.gd` 取出／导入时对非西游档挡活动底号（接口审 3.5「必要时」），本卡没做：启封档本来拿不到、穿不上活动件，风险低；要做归 C 后续或 H。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XActor.can_equip` | 13 处（`git grep -nE '[^_]can_equip[[:space:]]*\(' -- '*.gd'`，不含 tests） | 调用方 13 处逐处结论：新增三处判断都先看 `XXmas.is_xmas_gear(item)`／`seal_1691_exempt`，非活动件走原路径不变；1691 豁免只在格子已被封且物品是之影／活动坐骑时才查来源。`xiyou_equipment` 1254/1254、`xiyou_equipment_admission` 7/7。 |
| `XActor.release_unequippable` | 7 处（`git grep -nE 'release_unequippable[[:space:]]*\(' -- '*.gd'`） | 调用方 7 处逐处结论：末尾追加的 `release_conflict` 只在两个武器栏同时是 4101 和 4102 时卸下，其余情况返回空。 |
| `XEquipment.can_change` | 14 处（`git grep -nE 'can_change[[:space:]]*\(' -- '*.gd'`） | 调用方 14 处逐处结论：只有被 1691 封、且身上或背包有之影／活动坐骑时，坐骑／形态格才变成可换；没有活动件的存档照旧封着（专项 `d370_slots_closed_without_exempt`）；宝宝、圣器格不受影响。 |
| `XEquipment.dual_blocked` | 7 处（`git grep -nE 'dual_blocked[[:space:]]*\(' -- '*.gd'`） | 调用方 7 处逐处结论：新增分支只对 4101／4102 两把活动武器生效，其余武器原逻辑。 |
| `XState.gain_gear` | 34 处（`git grep -nE 'gain_gear[[:space:]]*\(' -- '*.gd'`） | 调用方 34 处逐处结论：只对活动底号（4101～4102、8201～8216）改走 `XXmasGear.create` 或拒发；其他底号随机流与原来一致（`xiyou_tianqi_equip_roundtrip` 7/7、`xiyou_tianqi_save` 82/82）。 |
| `XItemMarks.can_sell`／`sell`／`selling_price`／`sellable_gear` | 6／5／13／4 处（`git grep -nE 'XItemMarks\.can_sell[[:space:]]*\(' -- '*.gd'` 等） | 调用方 28 处逐处结论：新增判断只认活动件，普通装备与物品价格、出售路径不变（`xiyou_shop_multi_sell` 95/95）。 |
| `XSafeSell.reason` | 3 处（`git grep -nE 'XSafeSell\.reason[[:space:]]*\(' -- '*.gd'` 及内部调用） | 调用方 3 处逐处结论：新增最前一条只认活动件，其余保留原因顺序不变。 |
| `XXmasGear.ENABLED`（新开关） | 新增 | 关掉＝不注册定义、不拦；回退用。 |

## 验证

### 本机（前台，全部 `--audio-driver Dummy`，Godot 同时最多 2 个）

- `xiyou_xmas_gear`（新专项）：42/42
- `xiyou_equipment`：1254/1254
- `xiyou_equipment_admission`：7/7
- `xiyou_star_warehouse`：99/99
- `xiyou_shop_multi_sell`：95/95
- `xiyou_fabao_rework`：113/113
- `xiyou_tianqi_equip_roundtrip`：7/7
- `xiyou_xmas_core`：50/50
- `xiyou_save_cold_load`：27/27
- `xiyou_tianqi_save`：82/82
- `语法检查.py`：1457 个 .gd，0 个问题；`发行空壳.py check`：116 个脚本、1284 个函数都有
- 第二个提交（D370 开格收紧）后重跑了 `xiyou_xmas_gear` 42/42、`xiyou_equipment` 1254/1254；其余场景是第一个提交上跑的（第二个提交只改 `xmas_gear.gd` 的开格判断和专项）。

### 云端选测（`--affected`，905 个场景，分 16 片）

- Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49517362918 （提交 296f60e2f，`gh run watch` 前台等完：completed success；`云端选测.py wait` 汇总：905 个场景、16 片全部通过）

## 截图

- 底层装备卡，无界面／美术变更，不涉及截图。

## 本分支提交

- `d57fa8c94` T798 圣诞C：常驻装备定义、全职业、D370 难度适应豁免、两武器互斥、绑定三口拒收（天启篇零影响）
- `296f60e2f` T798 圣诞C：D370 开格只在身上或背包有豁免件时（无活动路径坐骑／形态格照旧封着）
