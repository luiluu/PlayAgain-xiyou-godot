# 交付：luiluu/t966

- 车道／工作者：T966 启封宝珠新名字接进游戏（返修 1＋D553 补充：小A，gemini-4-hydrogen；最后三处收口：cc，claude-sonnet-5-6＋medium；返修 3：小o；返修 4：cc，claude-opus-5-6＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-27 【小A·T966·未经审查】启封宝珠命名、五色品阶展示与面板收口（dev.待定）

- 玩家可见：
  - **命名与图标（D551＋D553）**：启封 90 颗新宝珠名只留本名（「斩铁」「黑岩」「秘瞳」「暴风眼」等），去掉「宝珠·」前缀与名字里的品阶；5 枚神秘珠（「神秘珠·尘封／微醒／深藏／圣封／原初」）与 170（「引雷髓」）、709 启封商店下架保持已定方案；西游档与旧 91 颗宝珠零变动。
  - **五阶品质色（D553，沿用 `XUiSkin.QUALITY[1..5]`）**：裂纹（绿 `#8fdc5a`）、粗粝（蓝 `#39b9ff`）、明净（紫 `#9d88ff`）、无瑕（橙 `#ffa040`）、神耀（金 `#ffd65a`）直接用于列表、背包、装备动作栏／插槽、掉落、商店、图鉴等名字上色，不改 `meta.quality`、品质归档、掉落光效或出售判定。**品阶色并排回报**：`XUiSkin.QUALITY[4]`（无瑕 `#ffa040` 橙）与 `QUALITY[5]`（神耀 `#ffd65a` 金）在黑底／红底选中条上对比偏近，其余三色（绿／蓝／紫）对比鲜明，已附 5 色并排图待 Kyo 定夺。
  - **品阶名与同色（D553 第 3 条）**：五阶名仅留在详情卡名字下方副标题行（`宝珠 · 神耀` 等，按对应品阶上色）与共鸣图谱详情「品阶」行（`裂纹 / 粗粝 / 明净 / 无瑕 / 神耀`，逐阶按同一品质色上色）。
  - **列表排序与纯文字兜底**：背包、镶嵌候选列表、宝珠坊分解／鉴定结果、商店出售列表、仓库储存列表均按同族聚集、高阶在前（神耀→裂纹）；按物品 ID 独立储存、绝不合并同名五阶。不带颜色的确认框、背包空间提示与纯文字记录写成「黑岩（神耀）」；批量分解确认窗清楚标出「斩铁（神耀）」与分解数量／残片。
  - **装备菜单、卡片与术语统一**：装备菜单显示「武器孔：斩铁」「防具孔：黑岩」（`武器孔：` 金色＋宝珠按品阶上色）；神秘珠鉴定完成页右侧显示当前选中宝珠与背包同款详情卡；宝珠坊首页与 10 组共鸣详情全部改为技能面板口径 `kv_rows` 一项一行（十组机制数字已逐套核对 `tianqi_orb_sets.gd` 代码，去举例与废话，护盾共鸣用「铁岩盾」）；启封内所有「套装」统一改为「共鸣」（西游档「套装」照旧）。
  - **最后三处收口（cc）**：①两件／三件的五档数逐个用品阶色（跟「品阶」行对上），整串不拆行，放不下整串换行；②并列元素写全并各自上色：「物理、大地、神圣伤害」「火焰、雷电伤害」「物理、奥术伤害」，「寒冰伤」「雷电伤」补成「伤害」。物理用全局的物理橙（元素表里物理那格近白，看不出上色）；③宝珠卡属性一项一行。
  - **原版界面的宝珠说明卡**：属性和所属共鸣各写一遍，「品阶」紧跟在名字下面并带品阶色，正文从上到下是部位、上限、属性、共鸣；同号的武器、防具、技能不再冒出共鸣行。背包筛选宝珠后打开操作菜单，标题仍是「物品（已筛选）」。
- 唯一真源与只读改写：不改母表 `CodexOrbs.json`、`Items.json` 与地图文件；90＋5 颗命名／图标定义集中于 `modes/xiyou/core/tianqi_orbs.gd`，五阶品质色（`tier_color`／`orb_name_color`）、品阶名（`tier_name`）、纯文字带阶名（`plain_name`）与同族高阶排序（`sort_key`／`sort_item_ids`）置于 `XOrbs`（`modes/xiyou/core/orbs.gd`）并由 `XTianqiOrbs.on` 守卫，西游发行空壳零风险。
- 同步更新 `tests/xiyou_tianqi_orbs.gd`（新增五阶色、高阶排序、双处品阶着色、纯文字确认、两列 90 颗零省略号、`武器孔：`、禁止词扩展扫查，75/75）、`tests/xiyou_tianqi_t674_orb_sets.gd`（24/24）、`tests/xiyou_tianqi_t764_orb_sets.gd`（29/29）、`tests/xiyou_ui_skin_card_k.gd`（97/97）、`tests/t966_shots.gd`；西游档专属断言（`xiyou_orb_shop_ui`、`xiyou_orbs` 等）保持原样。
- 验证：`语法检查.py`（1792 个 `.gd`，0 问题）、`启封用词扫描.py`（问题 0）、`发行空壳.py check`（163 脚本 1784 函数全部通过）、`测试发行空壳.py`（34/34）、`天启篇数据校验.py`（全部通过）、`工具回归.py --jobs 1`（29 项全过，371 秒）与 14 个直接相关专项＋2 个关联场景全绿：`xiyou_tianqi_orbs`（75/75）、`xiyou_tianqi_t674_orb_sets`（24/24）、`xiyou_tianqi_t764_orb_sets`（29/29）、`xiyou_ui_skin_card_k`（97/97）、`xiyou_tianqi_t691`（61/61）、`xiyou_drop_fx`（77/77）、`xiyou_orb_shop_ui`（27/27）、`xiyou_orbs`（63/63）、`xiyou_orb_shop`（22/22）、`xiyou_guide`（93/93）、`xiyou_tianqi_hall`（74/74）、`xiyou_tianqi_drop`（120/120）、`xiyou_tianqi_guardian_gift`（180/180）、`xiyou_ui_skin_1b`（85/85）、`xiyou_tianqi_t854_gear_spend`（73/73）、`t966_shots`（1/1）。

## 交接板

- 下一步：总装按常规核查合并（待小A／小o核查玩家可见文字与核心改写）；并请转报 Kyo 看 `09_five_tier_colors.png`（第 4 阶无瑕 `#ffa040` 橙与第 5 阶神耀 `#ffd65a` 金对比偏近）。
- 用户试玩说明：启封宝珠仅显示本名并用绿/蓝/紫/橙/金（`QUALITY[1..5]`）区分五阶；同族宝珠高阶在前排列；卡片副标题与共鸣图谱「品阶」行按对应品阶着色；分解／批量确认带「（品阶）」后缀；装备动作菜单写「武器孔：斩铁」／「防具孔：黑岩」；宝珠坊首页与共鸣详情均为一项一行；西游档保持原样。
- 需要用户决定：`09_five_tier_colors.png` 中 `XUiSkin.QUALITY[4]`（无瑕 `#ffa040` 橙）与 `QUALITY[5]`（神耀 `#ffd65a` 金）并排略近，是否沿用或改档位请 Kyo 定（本单按要求未改动品质表常量）。

## 进度账

- 无变化（文案／命名／图标／面板与着色接线）。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSkinText._in_token`（经 `wrap_ranges`） | 全部新皮肤折行共用（`git grep -n 'wrap_ranges' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 只在启封生效（`XTianqi.active`）：「数/数」连写（含「3/5/6/8/10%」、「379/482」这类）不再从斜杠处拆行；西游档折行不变 |
| `XTianqiOrbs.item_view`／`new_rec` 的 `description` | 宝珠卡、鉴定结果卡读取 | 属性由「；」串接改为一项一行，只启封 |
| `XGuide.panel_suggestions` | 调用方 6 处逐处核（`git grep -nE '[^[:alnum:]_]panel_suggestions[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 启封下写 `「猎瞳」`，西游档仍写 `「宝珠·鹰眼」`，返回结构与键名未变 |
| `XTianqiHallText.rewrite_message` | 调用方 36 处逐处核（`git grep -nE '[^[:alnum:]_]rewrite_message[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅 `event_id == 71`（方桌大厅向导）且启封激活时展开 `{ORB_*}` 占位符并将「可查组件…」改写为「共鸣图谱与当前配装」 |
| `XTianqiOrbSets.spec_by_index` / `spec_by_key` / `tier_name` / `shop_detail_lines` / `shop_detail_kv` | 调用方 7 / 1 / 42 / 3 / 4 处逐处核（`git grep -nE '[^[:alnum:]_]shop_detail_kv[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 新增 `shop_detail_kv` 供宝珠坊与测试读取一项一行数据，并在「品阶」行附五阶逐字上色 `spans`；其余返回值与旧签名兼容 |
| `XTianqiOrbs.config` / `new_rec` / `touches_item` / `item_view` / `_patch_danfang` | 调用方 2 / 14 / 8 / 2 / 1 处逐处核（`git grep -nE '[^[:alnum:]_](config\|new_rec\|touches_item\|item_view\|_patch_danfang)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | `on()` 守卫：西游档完全原貌；启封 90 颗新宝珠 `name` 只留本名、去 `description` 品阶词、`5` 枚神秘珠保持原方案 |
| `XOrbs` 新增 `tier_name` / `tier_color` / `orb_name_color` / `plain_name` / `sort_key` / `sort_item_ids` / `family_name_by_key` / `armor_family_names` | 仅启封调用处走新路径（内部全部受 `XTianqiOrbs.on` 守卫） | 集中于 `orbs.gd` 供 UI／核心／测试读取，避免西游发行空壳返回空值 |
| `XOrbs.is_item_rec` / `spec_of` / `seal_of`（返修 4 新增） | 见下「返修 4」清单 | 「这条记录是不是宝珠」只在这里判：带 `itypeId` 的物品记录才查，同号武器、防具、技能一律返回空 |
| `XTianqiOrbSets.card_rows` | 说明卡 2 处（`XHelpCard.content`、`detail_rows`） | 宝珠卡不再补「所属共鸣」，只留「当前生效」；装备卡不变 |
| `XHelpCard.panel_view` / `section_tags` | 全部说明卡共用 | 抬头行多认「品阶：」；西游档数据里没有这个词，本命法宝那行以「◆品阶」开头，不受影响 |
| `XQuality.list_color` | 调用方 41 处逐处核（`git grep -nE '[^[:alnum:]_]list_color[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 全为名称显示色；仅启封激活且为 90 颗新宝珠时返回 `XOrbs.orb_name_color`（`QUALITY[1..5]`），不改 `grade`／`show_grade` |
| `XTreasurePopup.name_color` | 调用方 2 处逐处核（`git grep -nE '[^[:alnum:]_]name_color[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/map/*.gd'`） | 宝箱拾取浮字遇到启封宝珠时优先返回 `XOrbs.orb_name_color`，其余装备与物品完全不变 |
| `XItemScene.augment_actions` | 调用方 3 处逐处核（`git grep -nE '[^[:alnum:]_]augment_actions[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 启封下显示 `「武器孔：」「防具孔：」` 并去冗余空格，不改动 `augmentSlots` 存档原值，西游档保持原格式 |
| `XGearDetail.socket_rows` | 调用方 11 处逐处核（`git grep -nE '[^[:alnum:]_]socket_rows[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 启封下孔位标签写 `「武器孔」「防具孔」` 且已镶宝珠行按品阶上色，西游档原样 |
| `XSkinItemPage.card_data` | 调用方 95 处逐处核（`git grep -nE '[^[:alnum:]_]card_data[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅启封宝珠物品在 `subtitle` 写 `「宝珠 · <品阶>」` 并附 `subtitle_spans` 着色；新增字段默认空，其余调用方零影响 |
| `XSkinCard.setup`（新增 `subtitle_spans`） | 可选属性（默认空数组，每次 `setup` 重置） | 仅当设置 `subtitle_spans` 且副标题未截断时按 `spans` 逐段上色，未设置时与改前逐像素一致 |
| `XSkinMenuTreePage.row_item` | `XOrbShop` / `XRaceMenu` 等菜单页共用 | 若行数据带显式非透明 `color` 则保留到列表项（给 `XOrbShop` 分解／鉴定结果上色） |
| `XWarehouse.carried` / `XShop.multi_rows` / `XSkinShopPage.confirm_data` | 调用方 11 / 7 / 8 处逐处核（`git grep -nE '[^[:alnum:]_](carried\|multi_rows\|confirm_data)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仓库／出售物品列表按 `XOrbs.sort_item_ids` 排序；商店批量确认若含启封宝珠补充 `XOrbs.plain_name`（「名字（品阶）」）提示；无宝珠时原样 |
| `XTianqiDrop.orb_tier_table` | 调用方 2 处逐处核 | 启封下 `name` 改为读取 `XTianqiOrbs.band_spec(iid)` |

## 实机截图

已用 `tests/t966_shots.tscn` 重出并逐张目检 9 张实机图（1280×720 及 1000×450 手机宽度，无文字挤出框、无旧名／截断省略号）：
- `00_项目管理/交付截图/luiluu_t966/01_orb_shop_home.png`（1280×720 宝珠坊首页 `kv_rows`）
- `00_项目管理/交付截图/luiluu_t966/02_orb_set_guide.png`（1280×720 共鸣图谱「铁岩盾」详情＋五阶着色品阶行）
- `00_项目管理/交付截图/luiluu_t966/03_bag_orb_card.png`（1280×720 背包同族「斩铁」五阶并列高阶在前＋右卡品阶着色副标题）
- `00_项目管理/交付截图/luiluu_t966/04_equip_sockets.png`（1280×720 装备动作菜单「武器孔：斩铁／秘瞳／棱镜」）
- `00_项目管理/交付截图/luiluu_t966/05_identify_result.png`（1280×720 神秘珠·原初鉴定完成页＋右卡品阶着色详情）
- `00_项目管理/交付截图/luiluu_t966/06_mobile_orb_set.png`（1000×450 20:9 手机宽度共鸣图谱详情，无字挤出框）
- `00_项目管理/交付截图/luiluu_t966/07_bag_longest_orb.png`（1280×720 背包最长族名「暴风眼」＋两列无省略号）
- `00_项目管理/交付截图/luiluu_t966/08_longest_set.png`（1280×720 十套文字最长「圣岩重誓」详情）
- `00_项目管理/交付截图/luiluu_t966/09_five_tier_colors.png`（1280×720 五阶品质色 `QUALITY[1..5]` 黑底并排对照图）

## 同名留存说明（非宝珠／非启封对象，核查勿误删）

- 符文之语「鹰眼」（`runewords.json`、`tianqi_runeword_sigs.gd`）、武器／防具「厚土盾剑」「寒霜之杖」「秘法天球」「麒麟啸风甲」「沧澜水剑」「太初断界剑」、技能「雷霆万钧」「怒焰」／「烈焰」、秘籍「《厚土镇世典》」「《幽影噬魂咒》」「《沧澜控水诀》」、心法「寂灭长生」及物品 `170` 在西游档原名「雷电宝珠」均为其他系统或西游档自有名称，按规则保持原样；`tests/xiyou_orb_shop_ui.gd`、`tests/xiyou_orbs.gd` 等西游档测试及启封测试中的西游对照组断言均保留原名。

## 最后三处收口的验证（cc）

语法检查 0 问题；`xiyou_tianqi_orbs` 77/77（加五档数分色、任意宽度不拆行、元素分色、属性一行一项四类断言）、`xiyou_tianqi_t764_orb_sets` 29/29、`xiyou_tianqi_t674_orb_sets` 24/24、`xiyou_ui_skin_card_k` 97/97、`xiyou_skin_text` 21/21、`xiyou_t361_unslop` 44/44、`xiyou_tianqi_gear_card` 138/138。截图 02、03、05、06、07、08 已重出并逐张看过。上文「验证」里其余场次与工具回归是小A 上一版跑的，这一版没重跑。

## 返修 3（小o，待小A核查）

- P2-1：`XOrbs.orb_name_color` 先认物品记录类型，再查族和品阶。专项分别核对宝珠、同号武器、同号防具的列表色与掉落浮字。
- P2-2：启封仓库取出和宝珠坊暂存领取使用背包的 `XOrbs.sort_key`，同族连排，高阶在前。西游档专项对照存入或暂存顺序。
- P2-3：启封背包「物品」分类按 X 或点「检索宝珠」，复用现有单行输入框按本名或品阶筛选。取消保留上次查询，提交空字清除。装备检索继续走原有面板。专项实走输入、提交和清除，覆盖两种查询及西游档对照。
- P2-4：原版界面的启封宝珠悬停显示带品阶色的「品阶：神耀」等，西游档继续显示原品质。
- P3-1：鉴定结果卡精确核对选中宝珠的本名、图标、品阶、色及说明。共鸣图谱核标题、五行正文和完整面包屑。
- 三张实机图均已打开查看。新界面背包按「神耀」筛选，仓库取出显示斩铁五阶降序，原版界面显示金色神耀品阶。
  - `00_项目管理/交付截图/luiluu_t966/10_bag_orb_search.png`
  - `00_项目管理/交付截图/luiluu_t966/11_warehouse_withdraw.png`
  - `00_项目管理/交付截图/luiluu_t966/12_legacy_orb_hover.png`
- 九场复跑共 566/566。 `xiyou_tianqi_orbs` 90/90、`xiyou_orbs` 63/63、`xiyou_tianqi_t764_orb_sets` 29/29、`xiyou_tianqi_t674_orb_sets` 24/24、`xiyou_ui_skin_card_k` 97/97、`xiyou_skin_text` 21/21、`xiyou_tianqi_gear_card` 138/138、`xiyou_orb_shop_ui` 27/27、`xiyou_drop_fx` 77/77。语法检查 1792 个脚本零问题，发行空壳检查 163 个脚本、1784 个函数全部通过，工具快速回归 29 项全过。

## 返修 4（cc，待小A核查）

**合并 main（186e87af0）**：只有 `skin_text.gd` 的 `_in_token` 冲突。采用 main 的 T956 结构（短引号名、数跟着名走），把 T966 的「五档数 3/5/6/8/10% 整串不拆行」作为一条判断放进同一个启封分支；重复的 `_KEEP_PAIRS` 判断只留一份。两边规则都在。

- **P2-5**：重复来自三处：宝珠的 `description`、备注 `<pos>` 行、`card_rows`。改在源头：宝珠记录带上现成的 `_tq_note_says_all`（T949 深渊六式同款），原版说明卡只读备注行；`card_rows` 不再补「所属共鸣」，有生效共鸣时只加一行「当前生效」。新皮肤卡片照旧读 `description`。
- **P2-6**：`panel_view`、`section_tags` 认「品阶：」，回到标题下的抬头块，17 号字、带品阶色，后面空一行。
- **P3-2（同号误判）**：收成 `XOrbs.is_item_rec`／`spec_of`／`seal_of`。
- **P3-3**：标题的「（已筛选）」改按当前分类和检索词判，进操作菜单不再跳变。
- **顺手改的一处**：原版说明卡把同一位置的行倒着排，宝珠正文一直是「成长」在最上、「镶嵌部位」在最下。按 T949 的办法在 `XTianqiOrbs._orb_pos_lines` 里倒着写，卡上就顺了；两套宝珠（老 80 颗、水风 10 颗）共用这一个函数。神秘珠的说明没动。

**拿编号查 `spec`／`seal` 的入口清单（全仓搜过，tests 除外）**

| 处理 | 位置 |
| --- | --- |
| 换成 `spec_of`／`seal_of`（手里有记录） | `help_card.gd` `desc_params`；`tianqi_orb_sets.gd` `card_rows` 两处；`tianqi_orbs.gd` `slot_lines`；`skin_item_page.gd` 取下镶嵌物、`card_data` 两处；`skin_drop_detail.gd` 品阶字、`_type_label` 两处；`item_scene.gd` `entries` 检索；`orbs.gd` `can_attach` 两处、`apply`、`install_to_slot`、`active_sets`、`orb_name_color` |
| 保留按编号查（编号只可能是物品号，手里没有记录） | `orbs.gd` `slot_of`、`plain_name`、`sort_key`、`refund`、`is_orb_item`、`probabilities`、`possible`、鉴定与神秘珠暂存；`orb_shop.gd` 说明、排序、结果页、神秘珠页（编号来自背包或鉴定产出）；`shop.gd` `marked_orb_summary`（背包物品的键）；`tianqi_drop.gd` `orb_tier_table`；`xdb.gd` `touches_item`（前面已限定 `Items` 表） |

**断言**（`xiyou_tianqi_orbs`，94/94）
- `t966_hover_90_orbs`：老 80 颗＋水风 10 颗，有、无生效共鸣各扫一遍（180 张）：每条属性一遍、「所属共鸣」一遍、「当前生效」有生效才有且一行、品阶紧跟标题（字号、颜色、后接空行、抬头分节）、正文行序。
- `t966_hover_same_id`：95 个编号（含 5 枚神秘珠）的同号武器、防具、技能，说明卡、详情、新皮肤卡片都不含「所属共鸣／当前生效／品阶：／宝珠／裂纹」。
- `t966_search_title_kept`：检索后进操作菜单标题不变。

**西游档对照 main**：同一份探针在 `186e87af0` 与本分支各跑一次，999 项逐字相同、0 差异。范围：物品、武器、防具、技能各约 270 个编号的说明卡、分节、列表色、掉落浮字色、新皮肤卡片、详情与类别；镶嵌、替换、拒镶、可镶列表、共鸣、插槽页、装备动作栏；背包顺序；折行。探针没入库。

**实机图**（已逐张看过）
- `00_项目管理/交付截图/luiluu_t966/12_legacy_orb_hover.png`（原版悬停，斩铁·神耀，重截）
- `00_项目管理/交付截图/luiluu_t966/13_legacy_water_hover.png`（原版悬停，水族深潮·明净）
- `00_项目管理/交付截图/luiluu_t966/03_bag_orb_card.png`（新皮肤卡片，重截）

**测试**：18 场共 2182/2182，本机单槽：`xiyou_drop_fx` 77/77、`xiyou_help_card` 1075/1075、`xiyou_orb_shop` 22/22、`xiyou_orb_shop_ui` 27/27、`xiyou_orb_ui` 39/39、`xiyou_orbs` 63/63、`xiyou_skin_text` 21/21、`xiyou_t361_unslop` 44/44、`xiyou_t949_abyss_six` 116/116、`xiyou_t956_ce_book_bag` 80/80、`xiyou_tianqi_gear_card` 140/140、`xiyou_tianqi_orbs` 94/94、`xiyou_tianqi_t674_orb_sets` 24/24、`xiyou_tianqi_t691` 61/61、`xiyou_tianqi_t764_orb_sets` 29/29、`xiyou_ui_skin_1c` 84/84、`xiyou_ui_skin_5c` 89/89、`xiyou_ui_skin_card_k` 97/97。含复核报告那五场（orbs 专项、card_k、orbs、orb_shop_ui、drop_fx），其余是折行、说明卡和宝珠直接相关的。语法检查 1799 个脚本 0 问题；发行空壳 check 通过（163 脚本、1812 函数）；启封用词扫描问题 0；天启篇数据校验通过；工具回归全过。选测对 main 的名单 400 多场，超过 60 场，整套留给合批。

## 云端

没跑云端：按派单「只跑专项和直接相关几场，不推云端」执行，已在本机单槽逐场跑通 14 个直接相关专项＋2 个关联场景与工具回归。

## 本分支提交

见 `git log ac82e80c7..luiluu/t966`。
