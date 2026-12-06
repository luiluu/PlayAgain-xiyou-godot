# 交付：luiluu/t719

- 车道／工作者：T719 黄金腰包与律法之鞋旧掉率备注清理（小A，Neon＋medium，P8）
- 状态：可合并
- 依据：T717 复核 R3 P3-3（黄金腰包 A2543 详情仍写掉率与精魂加成，单穿实测无任何来源）；T717（dev.1034）交付另记黄金律法之鞋（A3985）备注「物品掉落+30%」原版空套（#172）无效果。
- 查重：`git log github/main --grep="T719\|黄金腰包\|A2543" --oneline -n 20` 仅见 `c527a7548`（T672 返修 R1，固有特效标题去占位），无 T719 重复提交。

## 变更记录草稿

### 2026-12-06 【小A·T719·未经审查】清理黄金腰包与黄金律法之鞋无实效旧掉率／精魂备注（dev.待定）

- 玩家可见：移除「黄金腰包」说明中无实际效果的物品掉落率与精魂获取率旧描述，以及「黄金律法之鞋」说明中无实际效果的物品掉落+30% 旧描述；两件装备原有的命中、暴击、闪避、魔闪、全属性伤害、爆伤、多件套装说明及独立词缀均原样保留。
- 更新 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_suit_fixed.gd`：新增常量 `STALE_DROP_SUITS := [135, 172]`，并在 `note_view` 里将 `#135`（黄金腰包 A2543）与 `#172`（黄金律法之鞋 A3985）并入与 `drop_money` 同一条 `note_view`／`gear_note_views` 备注清理链；两件成员旧备注中无实际来源的掉率／精魂片段由显示层移除（去掉后仅剩空括号的整行不显示），同件其他词条与合入的独立词缀原样保留；仍由 `XTianqiSuitFixed.on()`（`ENABLED and XTianqi.active`）守卫，西游档零改动。
- 更新 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_suit_fixed.gd`：更新 `#172` 正式详情断言，新增 `t719_belt_and_law_shoe_stale_drop_cleaned` 专项验证（单穿实测掉率／精魂加值全 0、`detail_rows` 与 `content` 清理旧文案、保留其他词条与独立 Mod 词缀、`ARMOR_FINAL` 视图联动、关开关回退），并在 `xiyou_zero_change` 补充 A2543 与 A3985 在西游档 `detail_rows`／`content` 开关逐行相等且保留原备注的断言（35/35 全通过）。
- 实机截图入仓：`00_项目管理/归档/交付截图/luiluu_t719/t719_equip_belt.png`（黄金腰包正式装备页详情）、`00_项目管理/归档/交付截图/luiluu_t719/t719_equip_shoe.png`（黄金律法之鞋正式装备页详情）。
- 回退：沿用 `XTianqiSuitFixed.ENABLED = false`（O-709），一键退回原样；西游档全程不触发。

## 验收逐条

1. **两件旧备注里无实际来源的掉率／精魂说法删掉或改成实况，同装备其他词条保留**：✓。
   - **黄金腰包（A2543，#135 战斗类）**：单穿实测 `XTianqiDrop.party_bonus`、`XTianqiMoney.income_bonus` 增量均为 0、`XTianqiDrop.sources_of` 新增 0 条；正式详情与说明卡移除旧行「特效：黄金腰包(物品掉落率+15%，精魂获取率+30%)」，保留基础属性、命中率+10%、暴击率+10%、闪避率+10%、等级需求：55、固有特效：重伤与鱼咒（暂无实际战斗效果）以及独立 Mod 词缀。
   - **黄金律法之鞋（A3985，#172 空套）**：单穿实测掉率／精魂增量均为 0；经 `gear_note_views`（含 `elem_amp_view`）与 `note_view` 同一条链移除「，物品掉落+30%」，保留「特效：全属性伤害+15%，爆伤+15%」（`ARMOR_FINAL=true` 时亦正确保留「特效：全属性伤害+2%，爆伤+15%」）、闪避、魔闪+15%、套装(3)、套装(5)、等级需求：70 与独立 Mod 词缀，且不补空的固有特效标题。
2. **天启篇正式详情实测；西游档零改动**：✓。
   - 正式装备页实机截图（测试模式关、`--audio-driver Dummy`、临时 `HOME`）与 `XHelpCard.detail_rows`／`XHelpCard.content` 逐行核对均与预期一致；见 `00_项目管理/归档/交付截图/luiluu_t719/t719_equip_belt.png`、`00_项目管理/归档/交付截图/luiluu_t719/t719_equip_shoe.png`。
   - 西游档由 `XTianqiSuitFixed.on()`（`XTianqi.active`）守卫，`xiyou_zero_change` 验证 A2543 与 A3985 在西游档下 `ENABLED=false` 与 `ENABLED=true` 的 `detail_rows` 及 `content` 逐行完全相等，且原版旧备注文字原样保留。

## 验证

- 本机语法检查：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` → 1359 个 `.gd`，0 个问题（退出码 0）。
- 发行空壳检查：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → 101 个脚本，1029 个函数都有（退出码 0）。
- 工具快速回归：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → 24/24 全部通过（退出码 0）。
- 本机专项（单 Godot、`--headless --audio-driver Dummy`、临时 `HOME`、起前 `pgrep -x Godot` 为 3）：`xiyou_tianqi_suit_fixed.tscn` → `35/35` 全通过。
- 实机正式详情截图（单 Godot、`--audio-driver Dummy`、临时 `HOME`、测试模式关、起前 `pgrep -x Godot` 为 3）：
  - `00_项目管理/归档/交付截图/luiluu_t719/t719_equip_belt.png`
  - `00_项目管理/归档/交付截图/luiluu_t719/t719_equip_shoe.png`
- 云端选测（提交 `5cc99d8a93`，基准 `8d92a307f9`，7 个场景、2 片，最长一片 3.7 分钟，含 `xiyou_event_compare`／`b`／`c`／`d`、`xiyou_tianqi_nine_off`、`xiyou_tianqi_suit_cap`、`xiyou_tianqi_suit_fixed`）：通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47592699795

## 交接板

- 下一步：黄金腰包与黄金律法之鞋旧掉率／精魂备注已清理完毕，可关闭 T717 复核 R3 P3-3 挂账。
- 用户试玩说明：「黄金腰包」与「黄金律法之鞋」的装备说明已移除无实际效果的旧掉率与精魂加成文字，其余词条与套装效果显示不变。
- 需要用户决定：无。

## 进度账

- 天启篇套装线（2E）：单件套旧掉率备注清理尾项（黄金腰包 A2543、黄金律法之鞋 A3985）完成。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSuitFixed.note_view` | 3 处（`git grep -nF 'XTianqiSuitFixed.note_view' -- '*.gd'`：正式入口 `ui/help_card.gd:161` 1 处，专项 `tests/xiyou_tianqi_suit_fixed.gd:498,575` 2 处） | 仅将 `STALE_DROP_SUITS`（`[135, 172]`）并入既有 `dm_sids` 清理列表；正式入口 `XHelpCard._content`（服务 `content` 与 `detail_rows`）仅在天启篇开启 `XTianqiSuitFixed.on()` 且装备带 `#135`/`#172` 时移除该成员旧掉率／精魂片段，保留同件其他词条与独立词缀，西游档与关开关原样返回；专项 2 处仅测 `drop_money` 成员不受影响，35/35 全通过。 |
| 开关 `XTianqiSuitFixed.ENABLED`（O-709） | — | 沿用 T672 既有回退开关，未改语义；`false` 一键退回原样。 |

## 本分支提交

- 5cc99d8a9 T719 清理黄金腰包（A2543）与黄金律法之鞋（A3985）无实效旧掉率／精魂备注
