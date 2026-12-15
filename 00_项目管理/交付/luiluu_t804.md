# 交付：luiluu/t804

- 车道／工作者：T804 圣诞I 成就称号／小A（Sonnet＋medium，P6）
- 状态：可合并
- 依据：D353～D374；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md` 第四、五节；接口审第六节 I 行；底座 T796

## 变更记录草稿

## 2026-12-15 【小A·未经审查】T804 圣诞活动 I 卡：九项成就与四称号（dev.待定）

- 新增 `modes/xiyou/core/xmas_achievements.gd`（`XXmasAchievements`）：成就 148～156 定义、触发入口与奖励；称号 61～64 并入称号表。
- 修改 `core/achievement.gd`：并入圣诞定义；`ids()` 在空档／启封档过滤掉 148～156（计数不变）；`reward()` 非西游档直接返回。
- 修改 `core/designation.gd`：称号表接入 `XXmasAchievements.title_rows()`（已解锁永久可选，全档共享；没解锁的只在西游档活动可见期显示 ???）。
- 新增专项 `tests/xiyou_xmas_achievements`（41 项）；`xiyou_achievement`／`xiyou_designation` 各加一行 `XXmas.ENABLED = false`，让原版逐例对照不受活动日期影响。

## 给 B／C／D／E／H 卡的调用接口（`XXmasAchievements`）

| 成就 | 调用 | 备注 |
| --- | --- | --- |
| 148 树下来客 | `on_enter_tree(s)` | 首次进树 |
| 149 雪林伐木工 | `on_root_clear(s)` | 树根每次通关调一次，累计 1000 触发，返回累计数 |
| 150 凛冬之主 | `on_top_clear(s, tier, hard_or_honghuang)` | tier 2＋天灾／洪荒 |
| 151 驯鹿成群 | `on_mount_obtained(s, base_id)` | 8211～8214 每得一只调；合成用掉不影响 |
| 152 圣夜驭者 | `on_holy_rider(s)` | 合成灵影成功后 |
| 153 满身红装 | `check_all_red(s, worn_bases)` | 传实际穿戴底号，需含 4102、8201～8205 |
| 154 熟客 | `on_shop_gear_owned(s, base_id, shop_bases)` | 含见面礼；shop_bases 为商店全部装备底号（B 卡给） |
| 155 守岁 | `on_stocking_obtained(s)` | 红袜入包后 |
| 156 满袜 | `check_full_stocking(s, filled)` | 三格满；商店关后给精魂 |

先发奖、再记成就，奖励用本档历史账 `ach_paid` 去重，中途异常重试不重复发。称号写全局 `XConfig.designations`，纯展示。

## 要 Kyo 定

- 热红酒数额设计稿只写「少量／大量」，占位：少量 10、一般 30、大量 100；满袜精魂 10 万。改 `xmas_achievements.gd` 顶部常量即可。
- 成就页签暂用「节日」（和冠军庆典同页）；成就图标 350071～350079、称号图标 350081～350084 是占位号，美术出后换。

## 玩家可见文字（草稿，待小A 审）

成就名与说明、奖励行（`ROWS`、`reward_text`）。

## 交接板

- 下一步：B／C／D／E／H 接线调用上表入口；最终联调。
- 用户试玩说明：成就页「节日」页签能看到九项（西游档），触发待各卡接线。
- 需要用户决定：见「要 Kyo 定」。

## 进度账

- 圣诞活动：I 卡成就称号完成，待各卡接线。

## 可优化

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 | 结论 |
| --- | --- | --- |
| `XAchievement.ids` | `git grep -n 'XAchievement\.ids' -- '*.gd'` | 仅在非西游档或总开关关时滤掉 148～156；西游档与原行为一致，原版 1～147 不变 |
| `XAchievement.reward` | 同上 | 仅对 148～156 且非西游档提前返回 |
| `XDesignation.table` | 同上 | 只追加 61～64，且总开关关时无 |

## 验证

本机（均 `--audio-driver Dummy`）：`xiyou_xmas_achievements` 41/41；`xiyou_achievement` 56/56；`xiyou_designation` 24/24；`xiyou_designation_plate` 2/2；`xiyou_xmas_core` 50/50；`xiyou_fest_reward` 56/56；语法检查 0 问题；发行空壳通过。
无截图。云端选测：通过，19 个场景分 4 片，提交 6cbd6c7cf（运行 49515076842，`云端选测.py wait` 前台等到结束）。
