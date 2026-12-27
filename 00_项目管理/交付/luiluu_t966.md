# 交付：luiluu/t966

- 车道／工作者：T966 启封宝珠新名字接进游戏（小A，gemini-4-hydrogen）
- 状态：可合并

## 变更记录草稿

## 2026-12-27 【小A·T966·未经审查】启封宝珠命名、图标与说明接线（dev.待定）

- 玩家可见：天启篇全部 90 颗宝珠（18 族 × 5 阶）、5 枚神秘珠与 10 套宝珠共鸣启用全新命名与对应元素图标；五阶统一为「裂纹／粗粝／明净／无瑕／神耀」，护盾共鸣（原坤岳）启用「铁岩盾」；170 在天启篇更名为「引雷髓」，709 从天启篇商店下架；修正宝珠共鸣组件行漏缺与错写、神秘珠 3030／3031 掉落层段说明，并将「水系伤害／风系伤害」统一为「水伤害／风伤害」。西游档与旧版 91 颗宝珠零改动。
- 唯一真源与只读改写：不改母表 `CodexOrbs.json`、`Items.json` 与地图文件；所有启封命名与图标集中定义在 `modes/xiyou/core/tianqi_orbs.gd`（`TQ_TIERS`、`TQ_BANDS`、`TQ_SETS`、`TQ_FAMILIES`、`NEW_FAMILIES`、`UPGRADE_170_NAME`），通过 `XTianqiOrbs.config`、`item_view`、`new_rec` 在天启篇读表时生效；`orb_shop.gd`、`tianqi_orb_sets.gd`、`guide.gd`、`tianqi_hall_text.gd`、`tianqi_drop.gd` 与 Map181 吐司全部改为读表或动态取名。将 `family_name_by_key` 与 `armor_family_names` 置于 `XOrbs`（`modes/xiyou/core/orbs.gd`），避免西游三平台发行空壳返回空值。修复 `XTianqiOrbSets.set_name` 与 Godot `Resource.set_name` 同名冲突并更名为 `orb_set_name`。
- 同步更新 `tests/xiyou_tianqi_orbs.gd`（含 90＋5 颗逐颗对表、十组共鸣名、启封全部界面／说明／向导／Map181 语料防泄漏、西游档逐条不变）、`tests/xiyou_tianqi_t674_orb_sets.gd`、`tests/xiyou_tianqi_t764_orb_sets.gd`、`tests/xiyou_tianqi_t691.gd`、`tests/xiyou_ui_skin_card_k.gd`、`tests/xiyou_drop_fx.gd`、`tests/virtual_player/t674_orb_sets_ablation.gd`、`tests/virtual_player/t687_recount_bench.gd`、`tests/virtual_player/t764_orb_sets_bench.gd`；西游档专属断言（`xiyou_orb_shop_ui`、`xiyou_orbs`、`xiyou_tianqi_guardian_gift` 等）保持原样。
- 验证：`语法检查.py`（1792 个 `.gd`）、`启封用词扫描.py`、`发行空壳.py check`、`测试发行空壳.py`（34/34）、`天启篇数据校验.py` 全过；13 个直接相关专项全绿（`xiyou_tianqi_orbs` 70/70、`xiyou_tianqi_t674_orb_sets` 24/24、`xiyou_tianqi_t764_orb_sets` 29/29、`xiyou_tianqi_t691` 61/61、`xiyou_drop_fx` 77/77、`xiyou_orb_shop_ui` 27/27、`xiyou_orbs` 63/63、`xiyou_ui_skin_card_k` 97/97、`xiyou_orb_shop` 22/22、`xiyou_guide` 93/93、`xiyou_tianqi_hall` 74/74、`xiyou_tianqi_drop` 120/120、`xiyou_tianqi_guardian_gift` 180/180）；实机截图 6 张已核无文字挤出框。

## 交接板

- 下一步：总装按常规核查合并（待小A／小o核查玩家可见文字与核心改写）。
- 用户试玩说明：启封宝珠坊、神秘珠、共鸣图谱、背包宝珠与装备镶孔已全面启用新命名与元素图标（含五阶「裂纹／粗粝／明净／无瑕／神耀」与护盾共鸣「铁岩盾」），170 改称「引雷髓」，709 在启封商店下架；西游档保持原样。
- 需要用户决定：无（D551 已定）。

## 进度账

- 无变化（文案／命名／图标接线与专项对齐）。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XGuide.panel_suggestions` | 调用方 6 处逐处核（`git grep -nE '[^[:alnum:]_]panel_suggestions[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅把 `"宝珠·鹰眼"` 改为调 `XOrbs.family_name_by_key("aim", s)`：西游档仍得 `"鹰眼"`，启封档得 `"猎瞳"`，返回结构与键名未变，所有调用方无破坏 |
| `XTianqiHallText.rewrite_message` | 调用方 36 处逐处核（`git grep -nE '[^[:alnum:]_]rewrite_message[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅对 `event_id == 71`（方桌大厅向导）且启封激活时展开 `{ORB_*}` 占位符；西游档直接提前返回，其余事件与模块不受影响 |
| `XTianqiOrbSets.spec_by_index` / `spec_by_key` / `tier_name` / `shop_detail_lines` | 调用方 7 / 1 / 42 / 3 处逐处核（`git grep -nE '[^[:alnum:]_](spec_by_index\|spec_by_key\|tier_name\|shop_detail_lines)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | `spec_by_index`／`spec_by_key` 返回浅拷贝并从 `XOrbs.config().sets` 动态填 `name`；`tier_name` 与 `shop_detail_lines` 从 `XOrbs.config().tiers` 读五阶名；全部分支（`orb_shop.gd`、测试）均只读其字典字段，行为一致 |
| `XTianqiOrbs.config` / `new_rec` / `touches_item` / `item_view` / `_patch_danfang` | 调用方 2 / 14 / 8 / 2 / 1 处逐处核（`git grep -nE '[^[:alnum:]_](config\|new_rec\|touches_item\|item_view\|_patch_danfang)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 全部严格以 `on()`（`TABLE && XTianqi.active`）为守卫：西游档与 `TABLE=false` 完全回退原表与原名；启封档在读时覆写名字、图标、描述、`<pos>` 说明行与 Map181 吐司，保留原有 `<Augment>` 镶嵌标签与数值逻辑 |
| `XTianqiDrop.orb_tier_table` | 调用方 2 处逐处核（`git grep -nE '[^[:alnum:]_]orb_tier_table[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 启封下 `name` 改为同步读取 `XTianqiOrbs.band_spec(iid)`，其余字段（`floor`、`item_id`、`min_rank`、`max_rank`、`weights`）完全不变 |
| `XOrbs` 新增 `family_name_by_key` / `armor_family_names` | 新增函数（未改已有函数签名与逻辑） | 供 `guide.gd`、`orb_shop.gd`、`tianqi_hall_text.gd` 共用；避免西游三平台发行空壳对 `XTianqiOrbs` 返回空串／空数组 |

## 实机截图

已用 `tests/t966_shots.tscn` 实机出图并逐张检查，无文字挤出框、无残余旧名（含 20:9 手机宽度）：
- `00_项目管理/交付截图/luiluu_t966/01_orb_shop_home.png`（1280×720 宝珠坊首页）
- `00_项目管理/交付截图/luiluu_t966/02_orb_set_guide.png`（1280×720 共鸣图谱「铁岩盾」详情）
- `00_项目管理/交付截图/luiluu_t966/03_bag_orb_card.png`（1280×720 背包宝珠说明：新图标＋新名＋组件行）
- `00_项目管理/交付截图/luiluu_t966/04_equip_sockets.png`（1280×720 装备镶孔动作栏与属性面板）
- `00_项目管理/交付截图/luiluu_t966/05_identify_result.png`（1280×720 神秘珠·原初鉴定结果）
- `00_项目管理/交付截图/luiluu_t966/06_mobile_orb_set.png`（1000×450 20:9 手机宽度共鸣图谱详情，无字挤出框）

## 同名留存说明（非宝珠／非启封对象，核查勿误删）

- 符文之语「鹰眼」（`runewords.json`、`tianqi_runeword_sigs.gd`）、武器／防具「厚土盾剑」「寒霜之杖」「秘法天球」「麒麟啸风甲」「沧澜水剑」「太初断界剑」、技能「雷霆万钧」「怒焰」／「烈焰」、秘籍「《厚土镇世典》」「《幽影噬魂咒》」「《沧澜控水诀》」、心法「寂灭长生」及物品 `170` 在西游档原名「雷电宝珠」均为其他系统或西游档自有名称，按规则保持原样；另外 `tests/xiyou_orb_shop_ui.gd`、`tests/xiyou_orbs.gd` 等西游档测试及启封测试中的西游对照组断言均保留原名。

## 云端

没跑云端：按派单「只跑专项和直接相关几场，不推云端」执行，已在本机单槽逐场跑通 13 个直接相关专项。

## 本分支提交

见 `git log ac82e80c7..luiluu/t966`。
