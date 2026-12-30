# 交付：luiluu/t1010

- 车道／工作者：T1010 符文之语图鉴配方改成启封的＋查高阶火焰宝珠／小A（gemini-4-neon-high）
- 状态：可合并

## 变更记录草稿

## 2026-12-30 【小A·T1010·未经审查】启封镶嵌图鉴直读 36 条符文之语真源与高阶火焰宝珠全库核查（dev.待定）

- **改动前核实**：在启封档第 30 层按旧图鉴（仍读原版 `Runewords.json`）顺序对 36 条启封符文之语逐条真镶，确认 T1009 发现属实——24 条材料或顺序对不上、2 条部位错位/多列（`163 祭礼` 原版仅防具实为武器、`100 卓越` 原版两页均列实仅武器）；实镶结果 **10 条直接失败或歪成别条**（`163 祭礼` 缺武器页、`26 石心` 歪成铜墙铁壁、`11 扉页` 含不可镶材料 `182 不朽残渣`、另 7 条过短不成），**14 条多列 1～4 颗多余材料**（前缀提前触发、误导多挖孔），且原版八项固定属性、原版效果、光耀度底注在启封下均不适用。
- **启封图鉴直读唯一真源**（西游档与 `XTianqiRunewords.ENABLED = false` 回退原版 117 武器＋115 防具，零改动）：
  - `modes/xiyou/tianqi_data/runewords.json`：为 36 条符文之语补齐与 `tianqi_runeword_sigs.gd` 实际代码逐条核对后的书面短句 `signature_desc`；同步在 `03_转换工具/天启篇数据校验.py` 增加 `signature_name`／`signature_desc` 非空校验。
  - `modes/xiyou/core/tianqi_runewords.gd`：新增 `book_recipes()`、`slot_types(rec)`、`tier_label(rec)`、`stat_line(rec)`、`effect_lines(rec)` 与 `BOOK_NOTE`（均带 `if not on():` 守卫以通过发行空壳校验），作为图鉴唯一真源，不另抄表。
  - `modes/xiyou/ui/inlay_book.gd`：`recipes()` 在 `XTianqiRunewords.on()` 时返回 `XTianqiRunewords.book_recipes()`（武器 21 条、防具 15 条）；`status_ops()` 在启封配方下走 `_tianqi_status_ops()`，按真源输出解锁层数与颗数、数段＋招牌＋全队同名不叠、可镶部位（任意武器或 `armor_etypes` 9 部位）、材料顺序与启封底注（不画无意义的 8 项 0 属性与光耀度底注）。
  - `modes/xiyou/ui/skin/skin_book_page.gd`：`inlay_row()`、`inlay_info()`、`_draw_inlay()` 接入启封配方展示（首颗材料图标、三档品质色、行尾解锁层数、右上档位与颗数、自动折行部位行、效果分色渲染、材料顺序与启封底注）。
- **返修 1（照核查报告 `T1010_核查.md` 全部改齐）**：
  - **P2-1（持续伤害真吃加成、只乘一次、同池相加，保留文字）**：核查私密设计仓 `重制设定/天启篇_原版养成线重做方案_v0.2.md`（第三节第 2 条十门表「缠蚀｜自己挂上去的持续伤害（中毒、灼烧、流血这一类）｜伤害 +10／+15／+20%」，并明言与七印白印 2 件「持续伤害 +20%」为同一种加成、同池相加）及 `v0.3.md`（第三节第 2 条数段照 v0.2 口径，#6 入殓师「持续伤害 +10%」、#15 致残之毒「持续伤害 +15%」，分工段重申与白印同池相加）、`待Kyo拍板_归档.json` `D290`（仅改为独立乘算、未改作用于持续伤害本身之原意），确认原意即加强持续伤害每一跳而非直击。故保留「持续伤害 +10%／+15%」文字，并将 `XTianqiRunewords.attack_mult` 对 `stat_kind == "dot"` 返回 `1.0`（直击不乘，彻底杜绝直击与其派生的元素灼烧／寄生／冻伤双重乘算），新增 `XTianqiRunewords.dot_bonus_pct(a)`／`dot_mult(a)` 接入全部持续伤害跳伤路径：`XExtDot._one`／`expected_tick`、`XStateEffects._gain(dot)`／`_poison_tick`、`XTianqiElementEffects.dot_record`（与余烬枝同池相加，仍受 5% 上限）、`XTianqiBreaker._apply_fire_or_ice`（冻伤与余烬枝同池相加，仍受 5% 上限）、`XTianqiQiyinEffects.plague_tick`（与白印 `dot_dealt_pct`、余烬枝同池相加）、`XEnemy.regen_rates`／`regen_audit_parts`（我方施加的中毒／灼伤／湮灭等负 HP 再生持续伤害，在 `cap_neg_hrg` 前累加，不破首领 5% 封顶）。
  - **P2-2（未解锁灰显标层＋镶嵌前确认提示）**：`skin_book_page.gd`（`inlay_row`／`inlay_info`／`_draw_inlay`）与 `inlay_book.gd`（`_paint_index`／`_tianqi_status_ops`）用现成 `XTianqiRunewords.tier_unlocked` 判定：未解锁仍列全 36 条，行灰显并标警示色「第 N 层解锁」，详情写「未解锁：到达第 N 层后镶嵌才生效。」；`XTianqiRunewords.locked_recipe_if_inlay` 预检镶嵌结果，`item_scene.gd`（与 `skin_item_page.gd` 同步拦截）在凑成未解锁启封配方、扣材料前复用现成统一确认弹窗 `XSkinConfirm`（危险橙边、默认光标停「取消」），取消不扣材料与孔位，确认才继续镶嵌。
  - **P2-3（捆仙绳首领减速切实影响下回合出手顺序）**：`tianqi_runeword_sigs.gd` 在捆仙绳命中首领施加 `rope_boss_slow[t] = 1`（行动速度 −20%，照现有上限不加数）后，调用 `_reposition_next_order_slow` 按降速后速度比例重排 `logic.next_order`（不耗 RNG、不越过已有置顶顺序），使下一回合 `current_order` 切实后移；本回合末 `rope_boss_slow` 到期清零，再下一回合恢复原速与原序，严格按卡面 1 回合走。
  - **P3-1～P3-6**：`runewords.json` 补齐 162 捆仙绳招牌名「捆仙」与「首领改为行动速度 −20%，1 回合」（同步 `rope_skill().description` 去旧词「敏捷」对齐 T1001）、83 起誓补「每次行动判定 1 次」、65 碎甲与 119 冻血补「每次行动至多 1 层」、`stat_kinds.guard` 改为「防御或掩护时承伤」、125 夺力改为「使目标双攻 −5%、自身双攻 +5%」；`tianqi_runewords.gd` `BOOK_NOTE` 去掉「默认」改为「取最靠前栏位」；P3-6 四件特例装备按核查建议只登记不改：`A4541 花与鸟之矢`（副手 `etypeId=2, atypeId=13`）、`A3751 奥数璀璨腰带`（腰带 `etypeId=8, atypeId=6`）、`A3770 北斗神拳腰带`（腰带 `etypeId=8, atypeId=6`）、`A3696 总兵官印`（戒指 `etypeId=10, atypeId=6`），因防具类型不在符石 `armorTypes` 列表内而无法镶符石。
- **对全员重量（主线 `948f8a6a2`）的影响**：**0 格受影响**。已核 `tests/virtual_player/t984_group_{a_probe,b_boss,c_team,d_gear}.gd`、`t984_auto_cast_audit.gd`、`t867_boss_bench.gd`、`t867_peak_probe.gd`、`t438_d271_benchmark.gd` 及 `07_开发环境/重量台子.py`：全员重量 A／B／C／D 全部台子均未穿戴任何符文之语（连旧 T687/T856/T883 配装也仅选 `187/169/163/100/15/119`，未选 `13 入殓师`、`54 致残之毒`、`162 捆仙绳`），故 P2-1 与 P2-3 两处战斗结算修正不影响全员重量的任何一格。
- **专项与旧测适配**：
  - `tests/xiyou_t1010_inlay_book.gd/.tscn`（扩至 18/18）：在原 36 条真镶／双屏截图基础上，补齐 P2-1 写死数（直击 `attack_mult==1.0`、XExtDot 骨毒 1.10/1.15、元素灼烧 1000→1100/1150 及与余烬枝同池相加 1300、白印疫同池相加 1.35/1.20、中毒负再生 −0.10→−0.115 与首领 5% 封顶）、P2-2 1/10 层灰显与「第 N 层解锁」及 5/6 层 `XItemScene` 真确认框流程（取消不扣、确认才扣、6 层直成）、P2-3 首领 4100→3280 下一回合出手顺序真实后移且第 3 回合恢复、P3-1～P3-5 文案写死断言。
  - 适配过时断言 `tests/xiyou_tianqi_gem_power.gd`（60/60）：原版图鉴光耀度底注与 80 级换算比断言归入 `XTianqiRunewords.ENABLED = false` 回退路径；启封默认开启下明确断言图鉴画 `XTianqiRunewords.BOOK_NOTE`、不画「光耀」。
- **任务 2 调查（只查不改）**：查明 `I2005 宝珠:高阶火焰` +45%（同级其余八系 +10%）是 T515 首批 5 套模板（含 14 号高阶火焰 `S576`、23 号所有伤害板甲 `S585`、188 号战魂 `S3869/3870`）导致 T564 批 3 跳过 `suit_template_replaced` 套装技能且未扫旧宝珠 `<ShareLearnSkill>` 所致，拍板与归档均未定过保留。同类全库扫描见下方专节与独立报告 `/Users/kyo/orca/workspaces/t1010_交接/T1010_核查与调查报告.md`。
- 玩家可见：启封档打开镶嵌图鉴，现直接列出全部 36 条启封符文之语（武器 21 种、防具 15 种）的解锁层数、可镶部位、实际数段与招牌效果、正确符石／神文镶嵌顺序及生效规则。（文字已由小A 书面短句定稿，待 cc 核代码与文字）

## 交接板

- 下一步：合并本单后，待全员重量结束另开小单处理任务 2 查出的旧宝珠漏网项（优先堵住深渊／世界之眼／21 层商店卖旧宝珠的口子，并补齐 `S576`、`S585`、`S3869/3870`、`S2668/2669` 进 `skill_rework.json`）。
- 用户试玩说明：启封档在魂灯商人处打开「镶嵌图鉴」，可按武器（21 种）／防具（15 种）查阅全部 36 条启封符文之语的解锁层数、可镶部位、数段与招牌效果及准确镶嵌顺序，照图鉴顺序镶嵌即可生效。
- 需要用户决定：无（任务 2 只查不改，建议见报告，待重量结束后由协调按需排卡）。

## 进度账

- 无变化（属启封既有功能修正与排查）。

## 可优化（流程／工具／效率）

- 建议：商店货单过滤链（`shop_goods`）补充统一过滤 `XTianqiOrbs.legacy(id)`，一劳永逸堵住原版地图商店仍出售旧宝珠（含 `I758`/`I759` +50% 技能伤与 `I441～I451`）的漏网口子；等全员重量收工后另开小单执行。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSkinBookPage.inlay_info` | 2 处（`git grep -nE '[^[:alnum:]_]inlay_info[[:space:]]*\(' -- '*.gd'`，不含自身定义与本单新测） | 调用方 2 处逐处结论：`skin_book_page.gd:422`（`_sync_inlay` 渲染右大牌，已同步适配 `_draw_inlay`）；`tests/xiyou_ui_skin_card_p.gd:563`（`_inlay_reachable` 核与 `status_ops` 可达性，实跑 105/105 全过）；西游档与 `ENABLED=false` 原样不改。 |
| `XSkinBookPage.inlay_row` | 1 处（`git grep -nE '[^[:alnum:]_]inlay_row[[:space:]]*\(' -- '*.gd'`，不含自身定义） | 调用方 1 处逐处结论：`skin_book_page.gd:416`（`_sync_inlay` 填左目录行，启封行带首颗材料图标、档位品质色与解锁层数右标，西游档原样）。 |
| `XInlayBook.recipes` | 6 处（`git grep -nE '[^[:alnum:]_]recipes[[:space:]]*\(' -- '*.gd' \| grep -E 'inlay_book\|XInlayBook'`，不含自身定义与本单新测） | 调用方 6 处逐处结论：`inlay_book.gd:51`（页面初始化，实测过）；`tests/xiyou_inlay_book.gd:136`（西游档，19/19 全过）；`tests/xiyou_tianqi_gem_power.gd:91,119,226,230`（已更新区分原版回退与启封态，60/60 全过）。 |
| `XInlayBook.status_ops` | 10 处（`git grep -nE 'XInlayBook\.status_ops[[:space:]]*\(' -- '*.gd'` 加 `inlay_book.gd:304`，不含自身定义与本单新测） | 调用方 10 处逐处结论：`inlay_book.gd:304`（旧画布选中刷新）；`tests/xiyou_inlay_book.gd:145`（西游档 19/19 全过）；`tests/xiyou_ui_skin_card_p.gd:562`（105/105 全过）；`tests/xiyou_tianqi_gem_power.gd:91,119,226,231,239,318,328`（60/60 全过）。 |
| `XTianqiRunewords.attack_mult` | 6 处（`git grep -nE 'XTianqiRunewords\.attack_mult[[:space:]]*\(' -- '*.gd'`，不含自身定义与本单新测） | 调用方 6 处逐处结论：`core/damage.gd:698`（战斗直击伤害计算，`stat_kind=="dot"` 改为返回 1.0 不再乘直击）；`tests/xiyou_tianqi_runewords.gd:145,338,492`（49/49 全过）；`tests/xiyou_tianqi_t681_3c.gd:458,460`（测 single 冻血，不受影响）。 |
| `XTianqiElementEffects.dot_record` | 13 处（`git grep -nE '[^[:alnum:]_]dot_record[[:space:]]*\(' -- '*.gd'`，不含自身定义与本单新测） | 调用方 13 处逐处结论：`tianqi_element_effects.gd:745`（灼烧／寄生挂状态，实跑 `xiyou_tianqi_element_effects` 101/101 全过）；`tianqi_breaker_weapons.gd:2129`（余烬枝／燃霜火分支，实跑 `xiyou_tianqi_breaker_c2` 117/117 全过）；`tests/xiyou_t538_hp_audit.gd`（9 处，无 dot 符文时增量 0）；`tests/xiyou_t944_boss_dot.gd:284`（无 dot 符文时增量 0）；`tests/xiyou_tianqi_breaker_c2.gd:359`（117/117 全过）。 |
| `XTianqiQiyinEffects.plague_tick` | 1 处（`git grep -nE '[^[:alnum:]_]plague_tick[[:space:]]*\(' -- '*.gd'`，不含自身定义与本单新测） | 调用方 1 处逐处结论：`tianqi_qiyin_effects.gd:396`（白印疫回合末跳伤，与白印／余烬枝同池相加，实跑 `xiyou_tianqi_qiyin_effects` 71/71 全过）。 |
| `XEnemy.regen_rates` | 12 处（`git grep -nE '[^[:alnum:]_]regen_rates[[:space:]]*\(' -- '*.gd'`，不含自身定义与本单新测） | 调用方 12 处逐处结论：`battle_logic.gd:4998`（回合末再生结算，未穿 dot 符文时增量为 0、首领仍受 5% 封顶）；`enemy.gd:446`（`regen_audit_parts` 同步适配）；`tests/xiyou_guardian_burn_regen.gd`（4 处）、`tests/xiyou_tianqi_extdot_cap.gd`（3 处）、`tests/xiyou_tianqi_heal_rec.gd`（2 处）、`tests/xiyou_tianqi_state_text.gd`（1 处），均不穿 dot 符文，零改动。 |

## 验证

- **返修 1 本机单 Godot 串行专项（重量在跑，严格单槽、`--audio-driver Dummy`）**：
  - `tests/xiyou_t1010_inlay_book.tscn`：18/18 通过（36 条真镶＋P2-1 持续伤害写死数＋P2-2 未解锁灰显与真确认框＋P2-3 捆仙绳首领下回合顺序＋P3-1～P3-5 文案写死）
  - `tests/xiyou_tianqi_runewords.tscn`：49/49 通过
  - `tests/xiyou_tianqi_runeword_sigs.tscn`：48/48 通过
  - `tests/xiyou_ui_skin_card_p.tscn`：105/105 通过
  - `tests/xiyou_tianqi_gem_power.tscn`：60/60 通过
  - `tests/xiyou_inlay_book.tscn`：19/19 通过
  - `tests/xiyou_tianqi_element_effects.tscn`：101/101 通过
  - `tests/xiyou_tianqi_qiyin_effects.tscn`：71/71 通过
  - `tests/xiyou_tianqi_breaker_c2.tscn`：117/117 通过
  - `tests/xiyou_dot.tscn`：2259/2259 通过
  - `tests/xiyou_gear_ui.tscn`：50/50 通过
  - `tests/xiyou_state_effects.tscn`：32816/32816 通过
- **静态与工具检查**：
  - `07_开发环境/语法检查.py`：1839 个 `.gd`，0 问题
  - `03_转换工具/天启篇数据校验.py`：全部通过
  - `07_开发环境/启封用词扫描.py`：未豁免 0 处，问题 0 个
  - `07_开发环境/测试发行空壳.py`：34 tests OK（skipped=4）
- **截图自检**：
  - `/Users/kyo/orca/workspaces/t1010_交接/inlay_book_16x9.png`（800×450，武器页签「战争呐喊」：6 颗顺序、数段＋招牌＋全队同名不叠、档位、底注清晰无裁切）
  - `/Users/kyo/orca/workspaces/t1010_交接/inlay_book_20x9.png`（1000×450，防具页签「庇护者」：9 部位、6 颗顺序、数段＋招牌＋全队同名不叠、底注清晰无溢出）

## 云端

- 没跑云端：重量在跑，派单明确要求「本机最多 1 个 Godot，不推云端」，其余选测留给合批。

## 任务 2 调查摘要（只查不改）

- **高阶火焰宝珠（`I2005` +45% vs 其余八系 +10%）**：原版九系（`I2005～I2013`，关联 `S576～S584`）均为 +45%。T515 首批 5 套样板模板含 14 号高阶火焰（`S576`）、23 号所有伤害板甲（`S585`）、188 号战魂（`S3869/3870`）；T564（12-03，dev.1018）批量压套装被动入 `skill_rework.json` 时按 `suit_template_replaced` 跳过已进模板的套装技能且未扫旧宝珠 `Items.json`，导致其余八系（当时未进模板）全部压成 +10%，唯独 `S576` 遗漏。`待Kyo拍板.json` 与归档及交付记录均未定过保留。
- **同类全库扫描**：
  - 新宝珠 90 颗（18 族 × 5 阶）与其余 83 件镶嵌石（磨刀石、晶片、护甲片、精华液、漆油、晶石、内丹、庚金／陨铁／补天石、符石、神文）同级数值齐整，无差几倍异常（附注：`I307 神文:焱` 武器效果在原版误配成元素 1 物理 +1% 而非元素 2 火焰 +1%）。
  - 旧宝珠 91 颗中另有 **4 颗同级差 2.5×～5× 漏网**：同根因的 `I2014 宝珠:圣殿队长`（`S585` 全系 +25%，兼被 8 号当铺变身卡引用）、`I2053 宝珠:无双战魂`（`S3869/3870` 战技消耗 −50%、技能伤 +35%、残留再释放）；非套装漏扫的 `I758 宝珠:诺登的旧约`（`S2668` 凡技 +50%）、`I759 宝珠:努茨的祝福`（`S2669` 玄技／天技 +50%）——**且 `I758`/`I759` 仍在 5 张深渊地图商店（Map110/113/141/167/168）直接可买**，`I441～I451` 仍在 `Map095`/`Map117` 商店可买。
- 详细清单与处理建议见 `/Users/kyo/orca/workspaces/t1010_交接/T1010_核查与调查报告.md`；本单未改任何数值。

## 本分支提交

- `6eb435b61` T1010：启封镶嵌图鉴直读符文之语真源（36条配方/部位/效果）与真镶专项
- `51e86fdaf` T1010：补齐交付单 luiluu_t1010.md
- 返修 1 提交（见最新 HEAD，只往前追加不改写历史）
