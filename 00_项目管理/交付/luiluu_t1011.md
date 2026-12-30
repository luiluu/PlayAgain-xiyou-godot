# 交付：luiluu/t1011

- 车道／工作者：T1011 旧宝珠下架商店＋漏改的五组技能补齐／小A（gemini-4-neon-high）
- 状态：可合并

## 变更记录草稿

## 2026-12-30 【小A·T1011·未经审查】启封商店下架旧宝珠与宝物专用精华液、补齐漏改套装被动与同级比值专项（dev.待定）

- **旧宝珠与已删宝物栏精华液商店下架（全途径核查与双层封堵）**：
  - `modes/xiyou/core/tianqi_orbs.gd`：新增 `DEAD_UPGRADES := [270, 271, 272, 273, 455]` 与 `shop_goods(goods)`（`if not on(): return goods` 守卫，西游档与 `TABLE = false` 原样返回），在启封商店商品表中过滤全部 91 颗原作旧宝珠（含 5 张深渊地图 `758/759` 与 `Map095`/`Map117` 的 `441～451`）以及天启篇已删宝物栏（`armorTypes=[6]`）不可镶嵌的 5 种宝物专用精华液（`270～273` 初～特级精华液、`455` 神圣精华液，原仍在 `Map004 EV2`、`Map096 EV1`、`Map116 EV3` 出售，下架后三店其余强化石仍在售且不为空）。
  - `modes/xiyou/core/shop_stock.gd`：`prepare_policy(goods)` 接入 `XTianqiOrbs.shop_goods(out)`。
  - `modes/xiyou/map/map_scene.gd`、`tests/virtual_player/vp_shopper.gd`：`open_shop` 在 `prepare_policy` 前先按原始货单判 `XItemMarks.shop_orb_only(goods)`，确保 7 处纯旧宝珠商店（`Map095 EV2`、`Map117 EV4` 及 `Map110/113/141/167/168` 的 `758/759` 分支；全库 0 家地图商店有新宝珠定价口径，按派单空着并列于报告）继续触发 `XItemMarks.ORB_SHOP_TEXT` 提示并关闭，不进入空店界面。
  - 核查全地图 `126` 事件、公共事件、宝箱、任务奖励、当铺变身卡、敌人掉落、制作配方与神秘珠鉴定：全部 91 颗旧宝珠与不可用旧镶嵌物在启封均已封堵。
- **漏改技能补齐与全库引用核实**：
  - `modes/xiyou/tianqi_data/skill_rework.json`：补入 4 条原 T564 漏网套装被动（均 `actor_only: true`，对应套装 14/23/188 已由 `XTianqiSuits` 模板接管不受连带，且精确扫描确认当铺变身卡 `I2495～I2520` 并未引用 `S585`，系 T1010 粗搜误中买价标签）：
    - `S576`（套装:高阶火焰(3)）：`passiveELUP02` 45% → 10%（对齐 `S577～S584`）。
    - `S585`（套装:圣殿骑士(3)）：`passiveELUP01..09` 全系 25% → 10%（对齐 `S816/945/946/1739`）。
    - `S3869`（套装:无双战魂(3)）：`ConsumeReduceZj` 35% → 10%。
    - `S3870`（套装:无双战魂(5)）：`SkillTypesDvupA/B/C` 35% → 10%、`ConsumeReduceZj` 15% → 5%（与 `S3869` 合计 −15%），并清除 `<pos>` 残留的「战技再次释放+10%」。
  - 核实 `S2668`（诺登的旧约）与 `S2669`（努茨的祝福）已在 `modes/xiyou/tianqi_data/general_books.json`（C4 模板）重标生效为 +12%（非原版 50%，与全档 +10% 比值 1.2× ≤ 1.5×，且 `xiyou_tianqi_t939` 断言 +12%、`天启篇数据校验.py` 禁两表重叠），保持 +12% 不动并在专项写死验证。
  - 列出两招叠加偏高的四颗旧宝珠（`I2030` 黑色厄运、`I2031` 魔法水晶、`I2001` 秘术绸缎、`I2043` 绮丽秘术）：启封均不可得，按派单不改。
- **专项与旧测适配**：
  - 新增 `tests/xiyou_t1011_legacy_orbs_and_skills.gd/.tscn`（52/52）：校验启封全途径 0 旧宝珠与 0 已删宝物精华液、五组技能实效与西游档/模板隔离、同级有效数值 `max/min <= 1.5` 通用红线。
  - 适配过时断言：`tests/xiyou_t549_gear_skills.gd:321`（`actor_only` 470 → 474，实跑 2522/2522 全过）；`tests/xiyou_t868_judgment.gd:480`（`no_visible_empty_vendor` 跳过已由 `XItemMarks.shop_orb_only` 弹提示关闭的纯宝珠商店，实跑 74/74 全过）。
- **全员重量（`main` `948f8a6a2`）影响**：0 格受影响，无需补量（详细清单见 `/Users/kyo/orca/workspaces/t1011_交接/T1011_报告.md`）。
- 玩家可见：启封档强化商店（方桌大厅、强化研究所、20 层喜乐天）不再上架已删宝物栏无法镶嵌的 5 种精华液；纯旧宝珠商店稳定弹宝珠坊提示并关闭；`S576/S585/S3869/S3870` 被动说明与实效同步至启封口径。（文字为小A 按既有同类被动格式编写，待 cc 核代码与文字）

## 交接板

- 下一步：cc 核查本单后随 `luiluu/t1010` 一并合批；提醒复核或合批 T1010 时在 `07_开发环境/发行空壳特例.json` 补 `"XTianqiRunewords.unlock_floor": "0"`（上游 T1010 遗留，非本单文件范围）。
- 用户试玩说明：启封档方桌大厅、强化研究所与 20 层强化商店不再出售无栏位可镶的宝物精华液；纯旧宝珠商店均会弹宝珠坊提示并关闭，不进空店。
- 需要用户决定：无（7 处纯旧宝珠商店无现成新宝珠定价口径，已按派单空着并列于 `/Users/kyo/orca/workspaces/t1011_交接/T1011_报告.md` 备查）。

## 进度账

- 无变化（属启封既有宝珠／技能／商店口径补漏）。

## 可优化（流程／工具／效率）

- 建议：为 `luiluu/t1010` 新增的 `XTianqiRunewords.unlock_floor` 补 `"XTianqiRunewords.unlock_floor": "0"` 到 `07_开发环境/发行空壳特例.json`（本单跑 `发行空壳.py check` 发现该上游遗留；本单新增的 `XTianqiOrbs.shop_goods` 已自动通过空壳检查）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XShopStock.prepare_policy` | 24 处（`git grep -nE '[^[:alnum:]_]prepare_policy[[:space:]]*\(' -- '*.gd'`，不含自身定义与本单新测） | 调用方 24 处逐处结论：`map_scene.gd:2622` 与 `vp_shopper.gd:53`（已在调用前先判 `shop_orb_only`，纯宝珠店稳定弹提示关闭）；`xiyou_shop_stock.gd:49,284,291,304,307,309,312`（西游档 56/56 全过）；`xiyou_t762_suit_end.gd:100,105,109`（34/34 全过）；`xiyou_t868_judgment.gd:482,515`（已适配跳过 `shop_orb_only` 商店，74/74 全过）；`xiyou_tianqi_gear2.gd:104,109,315`（52/52 全过）；`xiyou_tianqi_orbs.gd:369,509,512`（94/94 全过）；`xiyou_tianqi_gongfa_shop.gd:492,519,538` 与 `xiyou_tianqi_t790_fabao_xiandao.gd:126`（分别测功法店与法宝 28，不含旧宝珠与 270～273/455，不受影响）。 |
| `XMapScene.open_shop` | 6 处（`git grep -nE '[^[:alnum:]_]open_shop[[:space:]]*\(' -- '*.gd'` 中调宿主 `open_shop` 的调用点，不含各测试本地 stub 与 `xiyou_ui_skin_shop.gd` 辅助函数） | 调用方 6 处逐处结论：`mv_interpreter.gd:392`（事件 302 进店，纯宝珠店先判 `orb_only` 弹提示关闭，混卖精华液店滤除 270～273/455 后照常开店）；`tianqi_secrets.gd:2369`、`tianqi_sect.gd:259`、`tianqi_trim.gd:160`（天启自建商店，不含旧宝珠与宝物精华液，不受影响）；`xiyou_flow.gd:284`、`xiyou_shop_exit_menu.gd:84`（西游档商品 1/2，不受影响）。 |

## 验证

- **本机单 Godot 串行专项与相关回归（重量在跑，严格单槽、`--audio-driver Dummy`）**：
  - `tests/xiyou_t1011_legacy_orbs_and_skills.tscn`：52/52 通过
  - `tests/xiyou_tianqi_orbs.tscn`：94/94 通过
  - `tests/xiyou_t549_gear_skills.tscn`：2522/2522 通过（已更新 `actor_only` 470 → 474）
  - `tests/xiyou_t564_gear_passives.tscn`：91/91 通过
  - `tests/xiyou_t979_words.tscn`：157/157 通过
  - `tests/xiyou_tianqi_t939.tscn`：130/130 通过
  - `tests/xiyou_tianqi_suit_template.tscn`：75/75 通过
  - `tests/xiyou_t868_judgment.tscn`：74/74 通过（已适配跳过纯宝珠商店）
  - `tests/xiyou_shop_stock.tscn`：56/56 通过
  - `tests/xiyou_shop_buy.tscn`：8479/8479 通过
  - `tests/xiyou_tianqi_gear2.tscn`：52/52 通过
  - `tests/xiyou_t762_suit_end.tscn`：34/34 通过
- **静态与工具检查**：
  - `03_转换工具/天启篇数据校验.py`：全部通过
  - `07_开发环境/启封用词扫描.py`：命中 15 处，未豁免 0 处，问题 0 个
  - `07_开发环境/语法检查.py`：1840 个 `.gd`，0 个问题
  - `07_开发环境/测试发行空壳.py`：34 tests OK（skipped=4）
  - `07_开发环境/发行空壳.py check`：本单新增 `XTianqiOrbs.shop_goods` 通过（报 1 项上游 `luiluu/t1010` 遗留 `XTianqiRunewords.unlock_floor`，见可优化节）

## 云端

- 没跑云端：重量在跑，派单明确要求「本机最多 1 个 Godot，不推云端」，其余选测留给合批。

## 本分支提交

- `1cccb96bc` T1011：启封商店下架旧宝珠与已删宝物精华液＋补齐四条漏改套装技能
- 本交付单提交（见最新 HEAD）
