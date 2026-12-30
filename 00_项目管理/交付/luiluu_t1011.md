# 交付：luiluu/t1011

- 车道／工作者：T1011 旧宝珠下架商店＋漏改的五组技能补齐（含返修 1）＋T1013 四件镶不上的强化石修好／小A（gemini-4-neon-high）
- 状态：可合并

## 变更记录草稿

## 2026-12-30 【小A·T1011·未经审查】启封旧宝珠与宝物精华液全途径封堵、七处商店改造、三件装备改饰品类与漏改技能补齐（dev.待定）

- **旧宝珠与宝物精华液全途径封堵（含返修 1 P1-1）**：
  - `modes/xiyou/core/tianqi_orbs.gd`：新增 `DEAD_UPGRADES := [270, 271, 272, 273, 455]` 与 `shop_goods(goods)`，接入 `modes/xiyou/core/shop_stock.gd:prepare_policy`，在启封商店过滤 91 颗原作旧宝珠与 5 种宝物专用精华液（`Map004 EV2`、`Map096 EV1`、`Map116 EV3` 下架精华液后其余强化石仍在售且不为空）；西游档与 `TABLE = false` 原样。
  - `modes/xiyou/core/tianqi_orbs.gd`、`modes/xiyou/core/treasure_map.gd`：新增 `TREASURE_SWAP` 与 `XTianqiOrbs.treasure_item_id(s, id)` 接入 `_dig`，封堵藏宝图（Spots 1～69）挖出旧宝珠 `56/57` 与精华液 `270～273`：
    - `56/57` → `3027 神秘珠·尘封`（1～6 层最低档神秘珠，与原初级宝珠同档等价，原 2/44 份额 1:1 保留）；
    - `270/271/272`（1000/3000/10000 金）→ 同档同价 `266/267/268`（轻/中/重型护甲片）；`273`（20000 金）→ 同档同价可用 `261 古磨刀石`（原版 `269 古代护甲片` 备注 `<Upgrade ArmorEffect>` 缺空格致不可镶嵌）；`455` 兜底 → `454 神圣护甲片`。
  - 倒查全库 `modes/xiyou/` 全部 82 处 `gain_item(` 入口，确认商店、藏宝图、地图 `126`（78 处转宝珠残片）、敌人掉落（`dropItems`＋`_extra_drops` 共 3 条：`E34→56`、`E35→57`、`E535→2052` 全滤）、制作配方（63 条全拦）、神秘珠鉴定（`legacyShare=0`）及其他全部系统均无旧宝珠与宝物精华液漏网。
- **七处清空旧宝珠商店改造（返修 1 第 4 条）**：
  - `modes/xiyou/core/tianqi_orbs.gd:patch_map`、`modes/xiyou/map/map_scene.gd:open_orb_shop`、`modes/xiyou/map/mv_script.gd`：
    - 世界之眼 `Map095 EV2`、21 层 `Map117 EV4` 神秘使者：对话改一句书面短句（「宝珠已改由副本产出，此处不再出售。要鉴定神秘珠或兑换残片，可直接进宝珠坊。」），选「购买物品」后走 `CodexOrbs.open()` 直接打开现成 `XOrbShop`。
    - 深渊 5 图（`Map110 EV7`、`Map113 EV8`、`Map141 EV7`、`Map167 EV7`、`Map168 EV8`）克苏鲁的化身：商店 `758 → 756`（诺登的旧约被动书）、`759 → 760`（努茨的祝福被动书），沿用 23 层同名商人现成价格（58 不朽灵魂）。
  - `modes/xiyou/map/map_scene.gd`、`tests/virtual_player/vp_shopper.gd`：`open_shop` 先按原货单判 `shop_orb_only`，兜底其余纯旧宝珠货单不进空店。
- **三件原宝物类装备启封改为饰品类（返修 1 P2-1）**：
  - `modes/xiyou/core/tianqi_gear.gd`、`modes/xiyou/core/xdb.gd`：核实 `3696 总兵官印`、`3751 奥数璀璨腰带`、`3770 北斗神拳腰带` 均在启封可掉可穿且全职业对饰品（5）与宝物（6）权限完全一致；通过 `XTianqiGear.accessory_atype_rec` 在 `XDB.rec("Armors", id)` 将三件在启封统一改为 `atypeId = 5`（饰品），令栏位、穿戴、镶嵌（可镶护甲片/符石/神文，不吃精华液）、掉落详情与图鉴同步一致；西游档与 `CLEAN_DELETED = false` 保持原 `6`。
- **漏改技能补齐与全库引用核实**：
  - `modes/xiyou/tianqi_data/skill_rework.json`：补入 4 条原 T564 漏网套装被动（均 `actor_only: true`，14/23/188 号套装由 `XTianqiSuits` 模板接管不受连带，核查已证实当铺变身卡不引用 `S585`）：`S576`（火焰 45%→10%）、`S585`（全系 25%→10%）、`S3869`（战技消耗 −35%→−10%）、`S3870`（技能伤 35%→10%、战技消耗 −15%→−5%，清残留再释放文案）。
  - `S2668`/`S2669` 核查已证实由 `general_books.json` 重标为 +12%，保持不动；四颗双招叠加偏高旧宝珠（`2030/2031/2001/2043`）启封不可得，不改。
- **专项与旧测适配（含返修 1 P2-2、P3-1/2/3）**：
  - `tests/xiyou_t1011_legacy_orbs_and_skills.gd/.tscn`（77/77）：含 21 种藏宝图×300 次＝6300 次实挖 0 漏与替换产出验证、三件装备改饰品类与镶嵌验证、63 条制作配方按 `result.type/id` 真学会拦截验证、7 处商店改造与实走 `MVInterpreter`/`open_shop` 验证、敌人 `dropItems+_extra_drops` 全 3 条拦截验证、全系组 9 系 45 项 `max/min <= 1.5` 通用红线。
  - 适配旧测：`tests/xiyou_t549_gear_skills.gd:321`（`actor_only` 470 → 474，2522/2522）；`tests/xiyou_t868_judgment.gd:480`（跳过 `shop_orb_only` 商店，74/74）。
- **T1013 四件镶不上的强化石修好、内丹牌面部位修正与神秘使者选项调整（同分支合批，含补 1）**：
  - `modes/xiyou/core/tianqi_gear.gd`、`modes/xiyou/core/xdb.gd`：在启封数据覆盖层新增 `UPGRADE_ITEM_FIX`、`touches_upgrade_item`、`upgrade_item_rec`（不动 `generated/` 与转换器，西游档与 `ENABLED = false` 原样），修好 4 件原版备注 `<Upgrade ArmorEffect>` 缺空格致 `upgrade=null` 镶不上的护甲片：`269 古代护甲片`（双防 +12、最大生命 +60）、`773 龙皮护甲片`（双防 +8、最大生命 +50）、`275 食人魔护甲片`（物攻 +2、双防 +8、照牌面定最大生命 +40）、`276 飞蛇护甲片`（魔攻 +2、双防 +8、照牌面定最大生命 +40）；并同步修通通用断言扫出的 `307 神文:焱` 武器元素误配（`element 1 → 2` 火焰伤害 +1%，与牌面及另八系神文一致）。藏宝图 `273 → 261` 照派单不变。
  - `modes/xiyou/text_fix/rules.json`（补 1）：在 `tianqi_note_by_id.Items`（仅启封档生效，西游档保持「灵兽」）将内丹 `1668～1673` 牌面「镶嵌部位:灵兽」改为实际可镶的「镶嵌部位:轻甲」，数值不动。已核查 `luiluu/t1009`（`00bd4a59a`）：其 `text_fix/overrides.json` 仅改这 6 件的 `description` 与 `1670～1672` 的 `镶嵌效果` 行、未改 `镶嵌部位:灵兽`，且本单未碰 `overrides.json`，在 `rules.json` 插在 `Skills` 与 `Weapons` 之间避开 `t1009` 改动行，合批不打架。
  - `modes/xiyou/core/tianqi_orbs.gd:_patch_orb_envoy`：`Map095 EV2`、`Map117 EV4` 神秘使者选项「购买物品」改为「进宝珠坊」。
  - `tests/xiyou_t1011_legacy_orbs_and_skills.gd`（92/92）：内丹 `1668～1673` 移出 `skip_ids`，启封全部可获取的 35 件强化石、9 件神文、6 件内丹、26 件符石、90 颗新宝珠（共 166 件）条条都能真镶至少一个保留部位，且牌面写的属性项与数值均与真涨一致（附 267 放大十倍必红自证）。
- **全员重量（`main` `948f8a6a2`）影响**：T1011 与 T1013（含补 1）均影响 0 格，无需补量（详见 `/Users/kyo/orca/workspaces/t1011_交接/T1011_报告.md` 与 `/Users/kyo/orca/workspaces/t1011_交接/T1013_报告.md`）。
- 玩家可见：启封档强化商店不再上架宝物精华液；世界之眼与 21 层神秘使者改对话、选项改为「进宝珠坊」并直开宝珠坊；深渊五图克苏鲁的化身改为出售诺登的旧约／努茨的祝福被动书（58 不朽灵魂）；藏宝图不再出旧宝珠与精华液；总兵官印、奥数璀璨腰带、北斗神拳腰带改按饰品类镶嵌；古代／龙皮／食人魔／飞蛇四件护甲片现可正常镶嵌防具且食人魔／飞蛇加最大生命 +40，神文:焱武器加成改回火焰伤害 +1%，内丹 1668～1673 镶嵌部位显示改为「轻甲」。（文字均由小A 书面短句定稿，补 1 交总装合批时看 diff）

## 交接板

- 下一步：cc 复核本单（返修 1）后随 `luiluu/t1010` 一并合批；另提醒上游 T1010 的 `XTianqiRunewords.unlock_floor` 需在 `07_开发环境/发行空壳特例.json` 补 `"0"`。
- 用户试玩说明：启封档与世界之眼／21 层神秘使者对话选购买可直接打开宝珠坊；深渊五图克苏鲁的化身随机分支可买诺登的旧约／努茨的祝福被动书；藏宝图与商店不再出现旧宝珠及无用精华液；总兵官印、奥数璀璨腰带、北斗神拳腰带可直接镶嵌护甲片、符石与神文。
- 需要用户决定：无。

## 进度账

- 无变化（属启封既有宝珠／商店／技能口径补漏与返修）。

## 可优化（流程／工具／效率）

- 建议：为上游 `luiluu/t1010` 新增的 `XTianqiRunewords.unlock_floor` 补 `"XTianqiRunewords.unlock_floor": "0"` 进 `07_开发环境/发行空壳特例.json`（T1011 与 T1013 新增函数均已通过发行空壳检查）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XShopStock.prepare_policy` | 24 处（`git grep -nE '[^[:alnum:]_]prepare_policy[[:space:]]*\(' -- '*.gd'`，不含自身定义与本单新测） | 调用方 24 处逐处结论：`map_scene.gd:2622` 与 `vp_shopper.gd:53`（调用前已先判 `shop_orb_only`）；`xiyou_shop_stock.gd` 7 处（56/56 全过）；`xiyou_t762_suit_end.gd` 3 处（34/34 全过）；`xiyou_t868_judgment.gd` 2 处（已适配，74/74 全过）；`xiyou_tianqi_gear2.gd` 3 处（52/52 全过）；`xiyou_tianqi_orbs.gd` 3 处（94/94 全过）；`xiyou_tianqi_gongfa_shop.gd` 3 处与 `xiyou_tianqi_t790_fabao_xiandao.gd:126`（不含旧宝珠与精华液，不受影响）。 |
| `XMapScene.open_shop` | 6 处（`git grep -nE '[^[:alnum:]_]open_shop[[:space:]]*\(' -- '*.gd'` 中宿主调用点，不含测试 stub 与 `xiyou_ui_skin_shop.gd` 辅助函数） | 调用方 6 处逐处结论：`mv_interpreter.gd:392`（事件 302 进店，纯宝珠店弹提示关店，混卖精华液店滤除后正常开店）；`tianqi_secrets.gd:2369`、`tianqi_sect.gd:259`、`tianqi_trim.gd:160`（不含旧宝珠与精华液）；`xiyou_flow.gd:284`、`xiyou_shop_exit_menu.gd:84`（西游档商品 1/2，不受影响）。 |
| `XTianqiOrbs.patch_map` | 1 处（`git grep -nE 'XTianqiOrbs\.patch_map' -- '*.gd'`） | 调用方 1 处逐处结论：`core/xdb.gd:411`（读图缓存补丁，新增仅在 `on()` 为真时改 `Map095 EV2`/`Map117 EV4` 与深渊 5 图，西游档与 `TABLE=false` 零改动；`xiyou_t1011_legacy_orbs_and_skills` 与 `xiyou_tianqi_orbs` 全过）。 |
| `XTreasureMap._dig` | 2 处（内部调用：`treasure_map.gd:116` 与 `treasure_map.gd:153`） | 调用方 2 处逐处结论：原生与 v029 藏宝图挖宝入口，仅在启封档把选出的旧宝珠/精华液换为同档可用物，西游档与 `TABLE=false` 原样；`xiyou_t1011_legacy_orbs_and_skills`（6300 次实挖）、`xiyou_tianqi_t688`（232/232）、`xiyou_treasure_map`（35/35）、`xiyou_treasure_batch`（41/41）、`xiyou_common_scripts`（472/472）全过。 |
| `XDB.rec` | 全库通用读表入口（启封 `Armors` 3696/3751/3770 改 `atypeId: 6 → 5`；启封 `Items` 269/275/276/773 补 `upgrade`、307 改 `weapon[0].element: 1 → 2`） | 调用方影响结论：仅上述 3 件防具与 5 件强化物在启封档下生效，西游档与开关关零改动；`xiyou_t1011_legacy_orbs_and_skills`（89/89）、`xiyou_tianqi_gear2`（52/52）、`xiyou_tianqi_gem_power`（60/60）、`xiyou_tianqi_runewords`（49/49）全过。 |

## 验证

- **本机单 Godot 串行专项与相关回归（重量在跑，严格单槽、`--audio-driver Dummy`）**：
  - `tests/xiyou_t1011_legacy_orbs_and_skills.tscn`：92/92 通过（T1013 补 1 实跑，含 6300 次实挖藏宝图＋全库 166 件强化石/神文/内丹/符石/新宝珠实镶与牌面属性及数值一致性）
  - `tests/xiyou_tianqi_orbs.tscn`：94/94 通过（T1013 实跑）
  - `tests/xiyou_tianqi_gear2.tscn`：52/52 通过（T1013 实跑）
  - `tests/xiyou_tianqi_gem_power.tscn`：60/60 通过（T1013 实跑）
  - `tests/xiyou_tianqi_runewords.tscn`：49/49 通过（T1013 实跑）
  - `tests/xiyou_tianqi_t688.tscn`：232/232 通过（返修 1 实跑）
  - `tests/xiyou_treasure_map.tscn`：35/35 通过（返修 1 实跑）
  - `tests/xiyou_treasure_batch.tscn`：41/41 通过（返修 1 实跑）
  - `tests/xiyou_common_scripts.tscn`：472/472 通过（返修 1 实跑）
  - `tests/xiyou_t868_judgment.tscn`：74/74 通过（返修 1 实跑）
  - `tests/xiyou_shop_stock.tscn`：56/56 通过（返修 1 实跑）
  - `tests/xiyou_shop_buy.tscn`：8479/8479 通过（返修 1 实跑）
  - （初版已过且返修 1 未改动其对应数据：`xiyou_t549_gear_skills` 2522/2522、`xiyou_t564_gear_passives` 91/91、`xiyou_t979_words` 157/157、`xiyou_tianqi_t939` 130/130、`xiyou_tianqi_suit_template` 75/75、`xiyou_t762_suit_end` 34/34）
- **静态与工具检查**：
  - `07_开发环境/启封用词扫描.py`：命中 15 处，未豁免 0 处，问题 0 个
  - `07_开发环境/语法检查.py`：1840 个 `.gd`，0 个问题
  - `07_开发环境/测试发行空壳.py`：34 tests OK（skipped=4）
  - `07_开发环境/发行空壳.py check`：本单全部新增函数通过（仅报上游 T1010 遗留 `XTianqiRunewords.unlock_floor`）

## 云端

- 没跑云端：重量在跑，派单明确要求「本机最多 1 个 Godot，不推云端」，其余选测留给合批。

## 本分支提交

- `1cccb96bc` T1011：启封商店下架旧宝珠与已删宝物精华液＋补齐四条漏改套装技能
- `29488881e` T1011：补齐交付单 luiluu_t1011.md
- `1d93d02b1` T1011 返修 1：藏宝图替换旧宝珠与精华液、三件装备改饰品类、七处商店改造与专项补齐
- `7e41d538a` T1013：启封覆盖层修四件护甲片与神文焱、神秘使者选项改「进宝珠坊」及全库镶嵌通用断言
- T1013 补 1 提交（见最新 HEAD）
