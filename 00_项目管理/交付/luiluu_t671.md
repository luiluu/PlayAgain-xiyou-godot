# 交付：luiluu/t671

- 车道／工作者：T671（T013 2D 套装机制：9 套 2D 招牌套过渡接管堵漏＋五档三种子拆旧顶消融＋《2D 十二套招牌套候选》）／小A（Gemini 4 Neon + high，P8）
- 状态：可合并
- 依据：Kyo 12-03 事项 73；协调 12-09 批复选方案 A（`msg_c4e3301cadf0`）；`重制设定/天启篇_原版养成线重做方案_v0.3.md`（第三节第 3 条）；`重制设定/天启篇_全局数值预算_v0.16.md`＋D290；D332（攻击套装合一条线、18 人记攻·本系例外）；D334（宝珠线按约 +50% 记账）；`协作交接/派单/T513_二三期拆卡.md`；`协作交接/拆卡草稿/T522_后续卡草稿.md`；公共规矩 v1.8＋附则 A、E。

## 一、「4 套等 Kyo」核查结论与查重

1. **查重**：`git log github/main` 确认 2D 招牌套无人做过；T694 已把除 2D 招牌套外的全部 100 套真实可穿多件套铺进 `suit_template.json`（保留 143 豁免空套共 101 套）。
2. **「4 套等 Kyo」准确出处**：
   - `重制设定/天启篇_原版养成线重做方案_v0.3.md` 第 312 行：原定 **12 套招牌套**，初步名单只列了 **8 个名字**（不死蚩尤、奥数璀璨、红魔、冰冷、云压、龙人传说、秘术绸缎、幸运女神赐福），「另外几套等逐套看完再定」；`T513_二三期拆卡.md` 第 35／79～82／144 行与 `T522_后续卡草稿.md` 第 92 行标为「4 套等 Kyo」。
   - `待Kyo拍板.json` 与 `待Kyo拍板_归档.json` 中至今无拍板记录，且初步 8 名（对应 **9 个真实套装 ID**：`6 秘术绸缎`、`12/217 幸运女神赐福`、`164 奥数璀璨`、`187 蚩尤`、`196 冰冷套装`、`201 红魔套装`、`210 云压套装`、`220 龙人传说`）的具体重做玩法与数值也未定稿。
3. **拆旧顶漏口查实（T687 关 `CAP_NINE` 后）**：
   - `201 红魔`（3 件）：状态 `713 铁头娃II` 走 `POOL_SUIT` 直漏 **+100% 终伤**进③池（`split_caps.lines.suit` 无 `bonus_pct` 顶）；
   - `187 蚩尤`（2／4／6 件）：T564 压后仍累计生效，6 件给 **+25% 生命**与 `passiveSPBST6/7` **−25% 绕池承伤**（`pdr/mdr` 累加 `−10% + −15%`，绕过词条与守套 −15%／−19% 上限）；
   - `12 / 217 幸运女神赐福`（2 件）：同时带 `bResultPlus[2]`（落档 +10%／+15%）与技能 `498 / 4817`（`general_books` +8%／+10%），在 `XTianqiDrop.sources_of` 双计为 **+18% / +25% 掉率**（超单件 ≤10% 线）；
   - `6 秘术绸缎`（+20% 全元素伤）、`164 奥数璀璨`（奥术 +5%＋奥术波动 `SkillPass` +25%）、`210 云压`（暗 +10%＋20% 挂 +10% 暗易伤）、`220 龙人传说`（全九系 +10%）均直进①②池且无 `suit` 分池顶，未走套装独立乘区。
4. **按协调批复方案 A 执行**：本卡只动独占文件 `tianqi_suits.gd`、`suit_template.json`（同步 `天启篇数据校验.py` 与单元测试，加专项与消融脚本），先用独立开关 `SIGNATURE_INTERIM` 按类型模板过渡接管 9 个 2D ID 堵死全部漏口、跑完五档三种子拆旧顶消融，并单独交《2D 十二套招牌套候选》供转 Kyo 拍板。

## 变更记录草稿

## 2026-12-09 【小A·T671·未经审查】天启篇 2D 招牌套（9 个 ID）模板过渡接管堵漏、五档三种子拆旧顶消融与十二套候选方案（dev.待定）

- 玩家可见：无（天启篇尚未开放；仅天启篇 9 个 2D 招牌套 ID 过渡按类型模板生效并堵住拆旧顶数值漏口，不改玩家界面文案；西游档零改动）。
- **数据表与校验（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/suit_template.json`、`03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`、`测试天启篇数据校验.py`）**：
  - `suit_template.json` 保持原有 `suits` 101 套模板套不动、与 2D 零重叠，新增顶层 `signature_interim` 节，登记全部 9 个 2D 招牌套 ID 过渡归类：`6 秘术绸缎`（`atk_final`）、`12 / 217 幸运女神赐福`（`drop`，单件封 ≤10% 且去双计）、`164 奥数璀璨`（`atk_element:arcane`）、`187 蚩尤`（每档一类 `tiers`：2 件 `func_regen` 封 5%／4 件 `def_hp` +10%／6 件 `def_reduce` −15%）、`196 冰冷套装`（`atk_element:ice`）、`201 红魔套装`（`atk_final`）、`210 云压套装`（`atk_element:dark`）、`220 龙人传说`（`atk_final`）。
  - 同步 `天启篇数据校验.py` 校验 `signature_interim` 必须精确覆盖全部 9 个 2D ID、与 `suits` 零重叠、字段规则与真实成员部位校验同 `suits`；`测试天启篇数据校验.py` 补 `test_t671_signature_interim` 单元测试（6/6 通过）。
- **核心规则（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_suits.gd`，西游档零改动）**：
  - 新增独立回退开关 `XTianqiSuits.SIGNATURE_INTERIM := true`（`O-待定`）及 `signature_interim_on`、`signature_interim_of`、`is_signature_2d`，与 `TEMPLATE`／`ENABLED` 解耦；仅当 `XTianqi.active(XState.current)` 为真时生效。
  - `bonuses_of` 对 `signature_interim` 条目强制 `bonus_p = 0, max_st = 5`（3B 金骨件数 +1 不作用于招牌套），合成档 `tqTemplate` 带 `signature_interim: true` 标记，替换原版多件档（彻底清除状态 `713` 与旧技能 `348/349/498/946/3607-3609/3864-3866/4533/4538/4547/4817`）；`attack_mult` 与 `affix_entries` 同步认 `signature_interim_on`。
- **专项、消融与十二套候选方案**：
  - 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_t671_suit_signatures.{gd,tscn}`（21/21），覆盖 9 套逐套堵漏（拆旧顶 `CAP_NINE=false` 实算伤害／承伤／掉率）、总账守卫零违规、3B 金骨 +1 不作用于招牌套、独立回退开关解耦、词条层关闭防白板及西游档零改动。
  - 新增消融脚本 `03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t671_suit_signatures_ablation.{gd,tscn}`，按 D271 五档（X/A/B/C/D）× 33 层 × 3 种子拆旧顶口径跑完 30 场实打对照（0 中止、0 报错），数据与汇总入仓 `00_项目管理/交付截图/luiluu_t671/ablation_{legacy_2d_uncap,interim_2d_uncap}.json` 与 `ablation_compare.md`。
  - 十二套招牌套候选方案已入仓 `00_项目管理/交付截图/luiluu_t671/T671_2D十二套招牌套候选.md`（初步 8 套重做草案＋从 100 套模板套挑出的 4 套：#200 蓝染、#181 九天玄女、#182 古代遗迹、#160 剑来＋每套额度归属，全部待定且没测），供转 Kyo 拍板。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/tianqi_suits.gd` `XTianqiSuits.SIGNATURE_INTERIM`（`signature_interim_on`、`signature_interim_of`、`bonuses_of`、`attack_mult`、`affix_entries`） | 9 个未入模板表的 2D 招牌套 ID 在天启篇拆旧顶后直漏旧效果（201 红魔 +100% 终伤、187 蚩尤 −25% 绕池承伤、12/217 幸运女神双计 +18%/+25% 掉率、6/164/210/220 直漏①②池） | 新增独立开关 `SIGNATURE_INTERIM` 按 `suit_template.json` 的 `signature_interim` 过渡接管 9 个 2D ID（不吃 3B 金骨 +1，西游档零改动），堵住拆旧顶漏口，待 Kyo 定案 2D 十二套后再换正式玩法 | 解除 T687 拆旧封顶的套装侧硬漏口，同时保持 9 套不白板且可一键回退（协调 12-09 批复方案 A，T671） | `XTianqiSuits.SIGNATURE_INTERIM = false` | 小A（T671） | 保留 |

## 交接板

- 下一步：
  - **T687（拆旧封顶）**：9 个未入表 2D 招牌套 ID 的拆旧顶漏口（201 +100% 终伤、187 −25% 绕池承伤、12/217 双计掉率、6/164/210/220 直漏①②池）已由 `XTianqiSuits.SIGNATURE_INTERIM = true` 全部堵上。
  - **2D-续（十二套招牌套正式玩法实装）**：待 Kyo 对 `00_项目管理/交付截图/luiluu_t671/T671_2D十二套招牌套候选.md` 拍板后另开子卡（需授战斗钩子独占）实装正式机制。
- 用户试玩说明：天启篇暂未开放；本卡只做天启篇 2D 招牌套过渡止血与消融，西游档零改动。
- 需要用户决定：请 Kyo 审阅并拍板 `00_项目管理/交付截图/luiluu_t671/T671_2D十二套招牌套候选.md`（① 另挑 4 套名单：#200 蓝染、#181 九天玄女、#182 古代遗迹、#160 剑来；② 十二套各自的触发、效果与整数数值；③ 幸运女神普通／至臻合并为 1 套、掉率 5%／8% 口径）。

## 进度账

- 部件 9（数值总账与养成·2D 招牌套止血过渡与十二套候选方案）：推进 +0.08（9 套拆旧顶漏口全部堵住并完成五档三种子消融，十二套候选方案就绪；余 +0.07 待 Kyo 拍板后由正式玩法实装子卡完成）。

## 可优化（流程／工具／效率）

- 已做：`tests/virtual_player/t671_suit_signatures_ablation.gd` 支持 `--seed-only=<sd>` 按单种子分片运行慢档（X/A）并保持 `seeds` 与路线顺序不变，确保单场景严格在 300 秒以内（删参数即可回退）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSuits.SIGNATURE_INTERIM`（新增独立开关） | 12 处读写（`git grep -n 'SIGNATURE_INTERIM' -- '*.gd'`，含 `tianqi_suits.gd:41,224` 与本卡专项／消融脚本） | 本卡新增独立回退开关，默认 `true`，仅在 `XTianqi.active(XState.current)` 为真时接管 `signature_interim` 9 个 2D ID；与 `TEMPLATE`／`ENABLED` 解耦；专项 `tests/xiyou_tianqi_t671_suit_signatures.gd` 已显式覆写 `= false` 回退支。 |
| `XTianqiSuits.bonuses_of` | 1 处生产调用＋5 处测试（`git grep -nE '[^[:alnum:]_]bonuses_of[[:space:]]*\(' -- '*.gd'`，不含定义共 6 处：`equip_suits.gd:38`、`xiyou_tianqi_suit_template.gd:636-639`、`xiyou_tianqi_t671_suit_signatures.gd:320`） | ① `equip_suits.gd:38`：天启篇先查 `suits`（101 套 2C 逻辑与金骨 +1 不变），未命中再查 `signature_interim`（9 套 2D 过渡，强制 `bonus_p=0` 不吃金骨）；西游档原样透传；② `xiyou_tianqi_suit_template.gd`（75/75）与 `xiyou_tianqi_t671_suit_signatures.gd`（21/21）全过。 |
| `XTianqiSuits.attack_mult` | 1 处生产调用＋测试（`git grep -nE '[^[:alnum:]_]attack_mult[[:space:]]*\(' -- '*.gd'`，生产仅 `damage.gd:527`） | `damage.gd:527`：仅把守卫条件从 `not template_on(a)` 扩为 `not template_on(a) and not signature_interim_on(a)`，让 `TEMPLATE=false` 时 2D 独立开关仍可生效；西游档两开关均为 `false` 恒返 `1.0`；`xiyou_tianqi_suit_template` 75/75 与 `xiyou_tianqi_t671_suit_signatures` 21/21 全过。 |
| `XTianqiSuits.affix_entries` | 1 处生产调用（`git grep -nE '[^[:alnum:]_]affix_entries[[:space:]]*\(' -- '*.gd'`，不含定义仅 `tianqi_affix_battle.gd:141`） | `tianqi_affix_battle.gd:141`：同步放行 `signature_interim_on(a)`，使 187 蚩尤 2/4/6 过渡词条受 `personal_parts` 回血 5% 与守套 −15%／−19% 上限管控；西游档返回空数组不变。 |

## 数值报告：逐种子分布（D271 五档 × 33 层 × 3 种子拆旧顶消融）

- 口径：D271 五档基准队（X 寻常／A 艰险／B 九死／C 炼狱／D 证道）× 33 层 × 1 队 × 3 种子（`1,2,3` 依次对应 `war/famine/death`），`max_turns=25`，`artifact=none`，拆旧顶（`CAP_NINE=false, SPLIT_CAPS=true, POOL_SUIT=true, LINKS_ENABLED=true`），三态判显式剔除事件中止场；全员同队同种子同配装（输出：201 红魔 3 件＋210 云压 2 件；坦辅：187 蚩尤 6 件＋217 至臻幸运女神 2 件），对照 `legacy_2d_uncap`（`SIGNATURE_INTERIM=false`）vs `interim_2d_uncap`（`SIGNATURE_INTERIM=true`）。
- 完整原始数据与对照表：`00_项目管理/交付截图/luiluu_t671/ablation_compare.md`、`ablation_legacy_2d_uncap.json`、`ablation_interim_2d_uncap.json`（全部分片日志均打印 `VP_TEST_MODE|entry=t438_d271_benchmark|real=false|isolated=false`，0 报错、0 场事件中止）。

### 五档汇总（每模式 15 场，合计 30 场；中止 0，全部计入）

| 档位 | `legacy_2d_uncap` 胜率 | `interim_2d_uncap` 胜率 | 胜率差 | `legacy_2d_uncap` 回合中位（胜场中位） | `interim_2d_uncap` 回合中位（胜场中位） | 回合中位差 | 剔除中止 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| X 寻常 | 3/3 (100.0%) | 1/3 (33.3%) | -66.7pp | 8（8） | 17（17） | +9.0 | 0 |
| A 艰险 | 2/3 (66.7%) | 1/3 (33.3%) | -33.3pp | 10（9） | 11（9） | +1.0 | 0 |
| B 九死 | 2/3 (66.7%) | 2/3 (66.7%) | +0.0pp | 8（9） | 19（19.5） | +11.0 | 0 |
| C 炼狱 | 3/3 (100.0%) | 3/3 (100.0%) | +0.0pp | 6（6） | 8（8） | +2.0 | 0 |
| D 证道 | 3/3 (100.0%) | 3/3 (100.0%) | +0.0pp | 3（3） | 2（2） | -1.0 | 0 |

### 逐种子明细（0 剔除，30 场全部计入）

| 档位 | 种子 | 线 | `legacy_2d_uncap` | `interim_2d_uncap` | 回合差 | 剔除没有、为什么 |
| --- | --- | --- | --- | --- | --- | --- |
| X | 1 | war | 胜 / 7t | 负 / 15t | +8t | 没剔除（全部计入） |
| X | 2 | famine | 胜 / 8t | 胜 / 17t | +9t | 没剔除（全部计入） |
| X | 3 | death | 胜 / 14t | 超时 / 25t | +11t | 没剔除（全部计入） |
| A | 1 | war | 负 / 10t | 负 / 11t | +1t | 没剔除（全部计入） |
| A | 2 | famine | 胜 / 13t | 胜 / 9t | -4t | 没剔除（全部计入） |
| A | 3 | death | 胜 / 5t | 负 / 14t | +9t | 没剔除（全部计入） |
| B | 1 | war | 胜 / 10t | 胜 / 20t | +10t | 没剔除（全部计入） |
| B | 2 | famine | 胜 / 8t | 胜 / 19t | +11t | 没剔除（全部计入） |
| B | 3 | death | 负 / 6t | 负 / 6t | +0t | 没剔除（全部计入） |
| C | 1 | war | 胜 / 6t | 胜 / 8t | +2t | 没剔除（全部计入） |
| C | 2 | famine | 胜 / 4t | 胜 / 5t | +1t | 没剔除（全部计入） |
| C | 3 | death | 胜 / 9t | 胜 / 11t | +2t | 没剔除（全部计入） |
| D | 1 | war | 胜 / 3t | 胜 / 2t | -1t | 没剔除（全部计入） |
| D | 2 | famine | 胜 / 3t | 胜 / 3t | +0t | 没剔除（全部计入） |
| D | 3 | death | 胜 / 1t | 胜 / 2t | +1t | 没剔除（全部计入） |

- **汇总统计量（每模式 15 场有效样本，0 剔除，全部计入）**：
  - `legacy_2d_uncap`：胜率 **13/15（86.7%）**，回合均值 **7.13**／中位数 **7.0**／范围 **1～14**／标准差 **3.58**。
  - `interim_2d_uncap`：胜率 **10/15（66.7%）**，回合均值 **11.13**／中位数 **11.0**／范围 **2～25**／标准差 **6.84**。
- **战前实机快照（输出 30 人次／坦辅 30 人次带数报额）**：
  - `legacy_2d_uncap`：输出 `suit_confirm_add = 1.00..1.00`（201 红魔直漏 +100% 终伤）、`attack_mult(通) = 1.00`、`attack_mult(暗) = 1.00`；坦辅 `sparam(6) pdr = 0.5500..0.7500`（187 蚩尤绕池减伤 −25%）、词条 `affix_dr = 0.7500..1.0000`、`drop_pct = 25.0%..35.0%`（217 双计 +25%）。
  - `interim_2d_uncap`：输出 `suit_confirm_add = 0.00..0.00`（+100% 漏口彻底清零）、`attack_mult(通) = 1.10..1.10`、`attack_mult(暗) = 1.16..1.16`（且金骨 +1 不生效）；坦辅 `sparam(6) pdr = 0.8000..1.0000`（绕池承伤清零）、词条 `affix_dr = 0.6375..0.8500`（`0.75×0.85=0.6375` 受池管控）、`drop_pct = 5.0%..15.0%`（217 精确落回单条 +5.0%）。

## 测试与云端选测

- **本机静态检查与工具回归**：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `PYTHONPATH=03_再刷重制_Godot/03_转换工具 python3 -m unittest 03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py -k SuitTemplateT515`：6/6 通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1382 个 `.gd`，0 个问题（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：102 个脚本，1087 个函数都有（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：105 个天启篇脚本通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/回退开关覆盖.py`：退出码 0（0 新增缺口）
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：25/25 全部通过（退出码 0）
- **本机关联专项（`--headless --audio-driver Dummy`，临时 HOME，单进程前台顺次运行）**：
  - `tests/xiyou_tianqi_t671_suit_signatures.tscn`：**21/21**
  - `tests/xiyou_tianqi_suit_template.tscn`：**75/75**
  - `tests/xiyou_tianqi_suit_cap.tscn`：**42/42**
  - `tests/xiyou_tianqi_suit_fixed.tscn`：**40/40**
  - `tests/xiyou_tianqi_brand_realm.tscn`：**86/86**
- **云端选测（已用 `gh run watch 48238405416 --exit-status` 前台等到完成）**：
  - 提交 `31c717e849`（`ci/luiluu/t671`），选测（基准 `c03bf25e82`），**18 个场景、4 片，全部通过（success）**，最长一片 3.6 分钟
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48238405416

## 本分支提交

- `31c717e84` T671（T013 2D 方案 A）：9 套 2D 招牌套模板过渡接管（SIGNATURE_INTERIM，不吃金骨）、五档三种子拆旧顶消融与十二套候选方案
- 本交付单提交（见最新 `git log -1`）
