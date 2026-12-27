# 交付：luiluu/t957

- 车道／工作者：T957 状态弹窗按谁身上写数／小A（gemini-4-neon＋high，树 t957）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·T957·未经审查】启封状态弹窗按行对象写封顶后的数并清零 T946 五件豁免（dev.待定）

- **复用 T946 统一换算按对象输出**：`XTianqiGearCard.state_text(st, holder, target)` 新增可选参数 `target`（仅 `holder == null` 时生效）：`"self"` 按自己封顶且不写首领封顶，`"ally"` 按队友实得（不走 self 线封顶）且不写首领封顶，`"enemy"` 按敌人实得（不走 self 线封顶、走敌方暴击率上限与首领扣血封顶），`""`（分不清对象）写状态本身的数、不猜。有实人 `holder`（我方状态页、首领面板、战斗侧栏）逻辑完全不变。
- **打通装备卡、技能卡与详情弹窗对象透传**：
  - `XTianqiGearCard.push_rows` 按已算出的 `is_self`／`to_enemy` 写入行级 `state_target`（并随行保留本行精确 `sid`，顺带解决 `W:4002` 同名「碎魂斩邪」839／840 互相串点）；非 `push_rows` 行仅在文本明确指出对象时由 `XTianqiStateTip.infer_text_target` 标注，分不清留空。
  - `XTianqiSkillCategory.build_skill_card`、`_fill`、`_append_state_details` 共用 `XTianqiStateTip.skill_state_target`（结合 `self_states`、`yepSeq`、明确文本主语与技能 `scope`），确保技能卡主栏点击弹窗、完整说明与实战口径一致。
  - `XSkinCard` 与 `XSkinGearDetail` 在状态热区记录 `"target"` 并在点击／键盘打开状态弹窗时透传给 `XTianqiStateTip.popup_data(state_id, turns_override, target)`；新增参数均位于末尾且有默认值，向后兼容并行合批的 T959（合并 T959 时只需在 T959 新增的 `skin_card.gd:try_tap_at` 补传第 5 参数 `str(st_hit.get("target", ""))`，并在 `skin_gear_detail.gd` 第 514 行保留 `row_hints` 与 T959 的 `not bool(r.get("flavor", false))`）。
- **清零豁免与专项全扫描**：清零 `xiyou_tianqi_state_text.gd` 中 T946 的 5 件豁免名单 `TIP_OTHER`（W:2003、W:1658、W:4002、A:3843、A:3864），新增专项 `xiyou_t957_state_tip_target.tscn` 逐件断言 5 件「卡面＝弹窗＝实战」，并全量扫描全装备卡（含表外深渊武器，404 条 exact 行、453 处可点）与全技能卡（300+ 条完整说明、500+ 处可点），对不上的均为 0；同时验证状态页照旧、分不清对象不猜、西游档零变动。
- **返修 1 收尾（P2-1／P2-2／P3-1）**：
  - **P2-1 全队双口径**：新增 `XTianqiStateTip.TARGET_PARTY := "party"`，对 `scope 7/8/12`（含施放者本人）在 `XTianqiGearCard.state_text` 里分别按 `self` 与 `ally` 计算，封顶后相同照旧写一行，不同写成「自己 X，队友 Y」。全库普查启封 `scope 7/8/12`（启封下 8028 已改 scope 9，无 scope 12 技能）中自己≠队友的共 4 招 5 状态：5738 恢复→1529 狐火渺然、5783 圣光救赎·圣·治愈→1555 所有伤害300%、7062 妖狐之舞→1599 妖狐舞、10549 麒麟天护→2757 麒麟神气 / 2758 麒麟之气；均已实战施放逐一验证施放者与队友实得数，自己＝队友的招（73/329/320/561/921）照旧写一行。
  - **P2-2 反击／受击对象识别**：全库搜查反击／受击文案用词，在 `XTianqiStateTip.infer_text_target` 中识别给「攻击者／来袭者／进犯者／进攻者／来犯者／攻击方／目标／敌人」附状态的写法按 `enemy` 算，同时排除受击自挂增益与「攻击者物攻」伤害基数词。
  - **P3-1 真施放对照**：在 `xiyou_t957_state_tip_target.gd` 中新增 `_test_p31_real_cast_by_scope`，覆盖启封实际出现的全部 11 种 scope（1～9、11 每种 3～4 招；scope 10 全库仅 5727、8021 共 2 招在启封下真实附状态，全量覆盖，合计 33 招），用训练用木桩（Troop 70）真实施放验证落人与实人 `state_text`＝弹窗。
- 玩家可见：启封档中从装备卡或技能卡点开状态说明弹窗时，弹窗内的属性与封顶数值现在按该行实际施加对象（自己、队友或敌人）显示，全队类技能在自己与队友封顶后不同时分写「自己 X，队友 Y」，与卡面和实战一致；西游档无变动。

## 交接板

- 下一步：合批 T957（已并入本机 `batch/qifeng-1226g` `da062f077` 并完成返修 1 三处收尾）
- 用户试玩说明：在启封档背包或装备页查看腾云斡旋势（2003）、名刀黑日（1658）、极光剑一（4002）、"治疗大师"（3843）、"治疗之神"（3864）等装备并点开状态名弹窗，以及在技能页查看麒麟天护（10549）、恢复（5738）、妖狐之舞（7062）等全队技能的状态弹窗，弹窗数值已与卡面及实战实得数一致。
- 需要用户决定：无

## 进度账

- 启封状态弹窗对象对齐（T957）：0% → 100%，5 件原豁免装备卡面＝弹窗＝实战，全装备卡与全技能卡扫描 0 处对不上，返修 1（P2-1／P2-2／P3-1）全部收口，西游档零变动。

## 验证与云端说明

- **本机专项与直接相关回归（单机每次 1 个 Godot，均带 `--audio-driver Dummy`）**：
  - 返修 1 回归 4 场全过：
    - `xiyou_t957_state_tip_target.tscn`：29/29 通过（含 P2-1 全库 4 招 5 状态双口径实战验证＋一致招单行、P2-2 反击／受击给攻击者按敌人算＋反例 0 误伤、P3-1 全部 11 种 scope 33 招真施放对照）
    - `xiyou_tianqi_state_text.tscn`：99/99 通过（`TIP_OTHER` 豁免名单清零，兼容全队双口径）
    - `xiyou_tianqi_skill_category.tscn`：77/77 通过
    - `xiyou_tianqi_gear_card.tscn`：138/138 通过
  - 合批接线回归（上一轮已过）：`xiyou_t959_drop_detail.tscn` 55/55、`xiyou_transfer.tscn` 53/53、`xiyou_t960_gear_book_fx.tscn` 46/46（初版另已跑过 `xiyou_skill_list_tap.tscn` 66/66、`xiyou_tianqi_t566.tscn` 20/20、`xiyou_tianqi_shuxing_rule.tscn` 61/61）。
- **语法与发行空壳检查**：`语法检查.py` 1788 个 `.gd` 0 问题；`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` 退出码 0（163 个脚本，1773 个函数都有）。
- **云端**：没跑云端。原因：派单与公共规矩 v1.13 要求本单只跑专项和直接相关几场，整套回归留给合批。

## 实机截图（已入仓，均已逐张核对）

- `03_再刷重制_Godot/06_归档/交付截图/luiluu_t957/pc_01_W2003_斡旋造化.jpg`（电脑 1280×720：腾云斡旋势治疗行点开「斡旋造化」，弹窗显示 `六维 +35%，爆伤 +200%，每段承伤 −3000`）
- `03_再刷重制_Godot/06_归档/交付截图/luiluu_t957/pc_02_W4002_天之帝王.jpg`（电脑 1280×720：极光剑一展开页命中行点开「天之帝王」，卡面与弹窗同屏显示 `暴击率提高到上限`）
- `03_再刷重制_Godot/06_归档/交付截图/luiluu_t957/mobile_01_W1658_黑日.jpg`（手机 2340×1080 触屏：名刀黑日命中行点开「黑日」，弹窗显示 `伤害 +50%`）
- `03_再刷重制_Godot/06_归档/交付截图/luiluu_t957/mobile_02_A3864_神明级疗愈.jpg`（手机 2340×1080 触屏："治疗之神"治疗行点开「破阵——神明级疗愈」，弹窗显示 `六维 +27%，爆伤 +75%`）

## 可优化（流程／工具／效率）

- 建议：装备卡 `_space(t)` 会在「妖影1重」「神话2·减爆闪」等带数字的状态名内插半角空格，导致 `find_spans` 无法按原名点开这 7 行（W:1848、A:4772/4774/4857/4859）；因涉及装备卡文本格式断言及 T959 改动区，不在本单改动，建议后续由装备卡／状态提示清理单统一处理。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiGearCard.state_text` | 14 处（`git grep -nE '[^[:alnum:]_]state_text[[:space:]]*\(' -- '*.gd'`） | 调用方 14 处逐处结论：末尾新增可选参数 `target := ""` 仅在 `holder == null` 时生效；`party_status_panel.gd`（1 处）、`boss_status.gd`（1 处）、`t946_shots.gd`（2 处）、`xiyou_tianqi_t566.gd`（2 处）与 `xiyou_tianqi_state_text.gd`（6 处）传 `holder` 或做同类自比，均不受破坏；`side_status.gd`（1 处）仅判空；`tianqi_state_tip.gd`（1 处）已改传 `target`。 |
| `XTianqiGearCard.push_rows` | 10 处（`git grep -nE '[^[:alnum:]_]push_rows[[:space:]]*\(' -- '*.gd'`） | 调用方 10 处逐处结论：仅在返回行字典新增 `"state_target"` 键，原有键与文案均不变；`tianqi_gear_card.gd`（3 处）、`xiyou_tianqi_state_text.gd`（3 处）与其他测试／导出脚本（4 处）全部兼容。 |
| `XTianqiStateTip.effect_text` | 27 处（`git grep -nE 'XTianqiStateTip\.effect_text[[:space:]]*\(' -- '*.gd'`） | 调用方 27 处逐处结论：末尾新增可选参数 `target := ""`，不传时表示分不清对象写状态本身的数；`tianqi_state_tip.gd`（4 处，内部判断非空／`popup_data` 已透传 `target`）、`tianqi_skill_category.gd`（3 处，已改传明确对象）、`xiyou_tianqi_state_text.gd`（17 处，已同步自挂与按行对象断言并清零豁免）、`xiyou_tianqi_skill_category.gd`（3 处）与 `xiyou_tianqi_shuxing_rule.gd`（2 处）均已验证全过。 |
| `XTianqiStateTip.popup_data` | 21 处（`git grep -nE '[^[:alnum:]_]popup_data[[:space:]]*\(' -- '*.gd'`） | 调用方 21 处逐处结论：末尾新增可选参数 `target := ""` 并在返回字典附 `"target"` 字段；`skin_card.gd`（1 处）已透传 `target`；`xiyou_tianqi_skill_category.gd`（13 处）与 `xiyou_t957_state_tip_target.gd`（7 处）均已实跑全过。 |
| `XSkinCard.open_state_popup` | 18 处（`git grep -nE '[^[:alnum:]_]open_state_popup[[:space:]]*\(' -- '*.gd'`） | 调用方 18 处逐处结论：末尾新增可选参数 `target := ""`，旧调用全兼容；`skin_card.gd` 全部 7 处点击／键盘入口与 `skin_gear_detail.gd` 1 处点击入口已透传 `hit.target`；其余测试脚本（10 处）沿用默认空串或显式传参，全过。 |
| `XSkinCard._paragraph` / `_draw_state_decor` | 9 处 / 2 处（`git grep -nE '[^[:alnum:]_]_paragraph[[:space:]]*\(' -- '*.gd'`） | 调用方 9 处 / 2 处逐处结论：均为 `skin_card.gd` 内部私有方法，新增末尾可选参数 `row_hints := []`、`state_target := ""`，仅 `sec_rows` 与 `_kv_rows` 透传行级 `sid` 与 `state_target`，其余调用走默认值，无副作用。 |
| `XTianqiSkillCategory._append_state_details` | 4 处（`git grep -nE '[^[:alnum:]_]_append_state_details[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：签名不变，内部改为按 `XTianqiStateTip.skill_state_target(obj, st_id)` 查 `effect_text`，使完整说明与弹窗同源；`tianqi_skill_category.gd`（1 处）、`xiyou_tianqi_state_text.gd`（2 处）、`xiyou_t957_state_tip_target.gd`（1 处）全过。 |

## 本分支提交

- `480fb3287` T957：启封状态弹窗按行对象写封顶后的数并清零 T946 五件豁免
- `43a394f5a` T957：补充交付单 luiluu_t957.md
- `e17507ca0` T957：补齐新增测试脚本 .gd.uid 并更新交付单
- `a2097c124` T957：合并 batch/qifeng-1226g（da062f077）并完成 T959 语义接线与掉落详情弹窗断言
- （本提交）T957 返修 1：收尾 P2-1 全队双口径、P2-2 反击攻击者识别、P3-1 全部 11 种 scope 真施放对照
