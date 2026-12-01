# 交付：luiluu/qifeng-placeholder-seven-characters

- 车道／工作者：天启篇启封占位七人（事项 116，卡号待协调补登）／cc（claude-opus-5-5＋medium）初版与首轮返修；小A（Antigravity）接手复核补强与验收
- 状态：可合并（小o 核查退回 P1×1、P2×2、P3×1，已逐条改完并补强回归）

## 变更记录草稿

## 2026-11-29 【cc·未经审查】启封占位：芙空、咩咩子、轮回者·里德、四骑士入队版七个角色号接进数据（dev.待定）

- 依据：Kyo 11-29「你把这几个角色先接进启封占位吧，还有超里德以及四骑士。」占位＝数据和系统认得出、玩家看不到也拿不到；技能、美术、解锁机制都不在这一单。
- 新模块 `modes/xiyou/core/tianqi_placeholders.gd`（`XTianqiPlaceholders`，开关 `ENABLED`）：
  - 七个号：**181 芙空、182 咩咩子、183 轮回者·里德、184 勇者、185 莉co、186 小镇做题家、187 混子**（184～187 是四骑士入队版，跟 36 层首领那份 `horsemen.json`／`XTianqiHorsemen` 分开，首领一字没动）。正式源 Actors 表到 179，五条悟 180，181～187 是空号。
  - 档位：181～183 超强者；184～187 待定（设计稿没定）。`tier_of(id)` 读得到。
  - 记录：XDB 打开 Actors 表时照五条悟补进去（`XGojo.patch_actors` 后面一行），底子抄 11 里德（职业 11、图、特性都是里德的，占位用），名字读 `actor_names.json` 的 `placeholders` 段，备注清空（不带 `<KyoTier>`，XTier、超强者缓存认不到）；号被占用时报错不覆盖。
  - 隐藏：`hidden(id)`＝没开放或不是天启篇存档。接在五条悟 `XGojo.hidden` 的同一批地方：`XImportedBalance.is_hidden_actor`（图鉴目录、仓库）、`is_disabled_actor`（不能入队、天启篇候选池）、`XTier.tier_of／ids`、换装目录、`mv_script` 天道注视全角色循环；另补天启篇两处全角色学技能循环（`tianqi_sect` 羁绊、`tianqi_no_diff_passive`）不给占位角色建对象，存档里不会多出这七个人。
  - 开放接口：`unlocked(id)` 现在恒否（测试用 `unlock_override`），以后的解锁卡把条件接这里；开放了也只在天启篇存档里显示。
  - 不进候选池：`skill_rework.json` 档位名单没动（`天启篇数据校验.py` 超强者写死 17 人，芙空、咩咩子进名单留给 K1 后续，见下）。
- 数据表（只在天启篇读）：
  - `actor_names.json`：新段 `placeholders`（七个名字）；不进 `names`（天启篇改名表，57 人不变）。
  - `base_line.json`：新段 `placeholders` 放七人（`actors` 不动，返修 P2-1）：181 芙空 输出／快、182 咩咩子 输出／中（设定 v0.7 K1）、183 轮回者·里德 均衡／中（技能重构 v0.2 第 11 节「均衡型」，速度稿里没写、先照里德）、184～187 职责速度「待定」。
  - `six_dim.json`：新段 `placeholders` 放七人（`actors` 不动、仍 156 人，返修 P2-2）：181、182 是设定 v0.7 §8.1 草稿（芙空 S/D/SS/A/C/E、咩咩子 S/B/B/B/A/E，各 24 分）；183 超强者、六维待定；184～187 档位、六维待定。`knights` 首领段没动。
  - `actor_notes.json`：新段 `placeholders`（名字＋故事、特点两行留空）；不进 `actors`（图鉴全员 163 人不变）。
- `天启篇数据校验.py` 加 `placeholders` 检查（四张表的 placeholders 段正好是七个号、每行是对象且名字同 actor_names、不进改名表／图鉴／base_line 与 six_dim 的 actors、不再有 pending 段；R2 返修 P3-2 复用 `base_line` 职责／速度／tweak 与 `six_dim_row_rules` 六维字母与 R1～R3 校验，明确允许待定行并仍排除于 R4 与对账统计），`测试天启篇数据校验.py` 加 `PlaceholdersK116`（现表通过＋21 种坏表全报）。
- 存档（返修 P1-1 含 R2）：占位人及其种族记录绝不进存档。`XTianqiPlaceholders.drop_from_save(id, is_tianqi)` 统一判定应丢弃的占位号（占位关着且表空，或占位开着且隐藏）；`XState.actor(id)` 遇到隐藏占位号给临时对象、不记进 actors（不套全员学技、不登记装备、不建种族记录）；`XState.add_actor_op` 跳过隐藏占位；战斗事件与地图事件（`battle_event_runner`、`mv_event_core`、`mv_script`）把隐藏占位当不存在；`to_dict` 不落盘隐藏占位行与占位种族记录；`from_dict` 在角色恢复和装备登记前就用 `drop_from_save` 排除应丢弃的占位行，并清理旧档 `race.actors` 里的残留占位种族记录；`XRace.on_actor_created`／`set_default` 亦显式跳过无效或隐藏占位号；占位模块关着时 `XSave.valid_data` 放过预留号 181～187 的字典行（非字典损坏行仍拒收），旧档读档页摘要不丢、选默认祝福后再存冷读全通。
- 西游档：记录补进表里但一直隐藏（跟五条悟在西游档一样），西游玩法零变化；发行包里 `XTianqiPlaceholders` 换空壳、`tianqi_data` 不进包，不补记录。
- 专项 `xiyou_tianqi_placeholders`（55 项，含 R1／R2 存档、双状态 CE17、全员学技、读档页摘要，以及含 7 条占位种族记录的旧档「读档→关占位→选开局默认祝福→再存→冷读」完整链路回归）；`xiyou_hidden_actors`、`xiyou_actor_book` 的槽数算式减去占位角色数；`xiyou_honghuang_curse`、`xiyou_honghuang_reward`、`xiyou_tianqi_no_diff_passive` 的全角色期望排除未开放占位。

## 交接板

- 下一步：留给后续卡补的（占位里没做的）：
  - 芙空、咩咩子：进 `skill_rework.json` 超强者名单（17→19，改 `天启篇数据校验.py` 第 1233 行写死的 17）、体质表（芙空空间）、技能（K2、K3）、解锁（K4，`codexTianqiFukong`／`codexTianqiMiemiezi` 接 `XTianqiPlaceholders.unlocked`）、美术（`Fukong_v1`／`Miemiezi_v1`）、文字（K7、T625）。
  - 轮回者·里德：六维出稿后从 `six_dim.json` 的 `placeholders` 挪进 `actors`；速度档要设计定；技能「六道」、开放条件「用里德通关炼狱并进入轮回」接 `unlocked`。
  - 四骑士入队版：档位、职责、速度、六维都待定（`base_line`／`six_dim` 的 `placeholders`）；入队时机按主线大纲 Q4 进「审判」后；名字是暂名（取游戏选线卡的原身名，大纲 Q4 写饥荒原身是吕茂，这里用游戏现用的「小镇做题家」）。
  - 七人现在都用 11 里德的职业、图和特性当底子，开放前要换成各自的。
- 用户试玩说明：无（玩家看不到）。
- 需要用户决定：无（饥荒骑士入队版叫「小镇做题家」还是「吕茂」，按默认用小镇做题家，可改 `actor_names.json` placeholders 一处）。

## 核查回应（小o，核查_启封占位七人_小o.md）

| 编号 | 回应 | 怎么验 |
| --- | --- | --- |
| P1-1（含 R2）战斗事件把占位与种族记录写进存档、关占位后读不了或选默认祝福再存失败 | 改了。新增统一判定 `XTianqiPlaceholders.drop_from_save(id, is_tianqi)`（关占位表空或开占位隐藏）。七层：`XState.actor` 不给隐藏占位建对象（返回临时对象、不进 `actors`、不套 `actor_ops`、不登记装备、不建种族记录）；`XState.add_actor_op` 显式跳过隐藏占位；战斗与地图事件脚本（`battle_event_runner`、`mv_event_core`、`mv_script`）把隐藏占位当不存在；`to_dict` 落盘同时排除隐藏占位行与占位 `race.actors`；`from_dict` 提前解析 `is_tq`，在角色恢复与装备登记 `register_gear` 之前就按 `drop_from_save` 排除应丢弃占位行，并清理旧档 `race.actors` 里的占位记录；`XRace.on_actor_created` 与 `XRace.set_default` 亦跳过无效／隐藏占位号；关占位时 `XSave.valid_data` 放过预留号（`XTianqiPlaceholders.reserved`）的字典行（非字典坏行仍拒）。 | 专项 `xiyou_tianqi_placeholders`（55/55）：西游档与天启篇档双状态实跑公共事件 17 后七人零创建、种族零新增且落盘零行；`add_actor_op` 对已混入隐藏占位不学技、再取临时对象不建不学；真实写盘含 7 名占位行＋7 条 `race.actors` 种族记录的旧档至槽位 3，开着占位 `valid_data`/`summary_dict`/`load_slot` 全过且 `next_gear_id` 不因占位递增、再存落盘零残留；`ENABLED=false` 重读 `Actors` 表后走完「`valid_data` → `summary_dict(3)` → `load_slot(3)` → `XRace.set_default(s, 2)` → `XSave.save(5)` → 冷读 `XSave.load_slot(5)`」全链路通过且零报错，11 里德与人族祝福完好、非字典坏行仍拒；`xiyou_race_menu` 66/66 通过。 |
| P2-1 六维打分 KeyError '181' | 改了（R2 复核已过）：`base_line.json` 的 181～183 挪出 `actors` 进新段 `placeholders`（184～187 原 pending 段并进来）；`六维打分.py --write` 只换 `actors`／`_note`，`placeholders` 段原样保留。 | `六维打分.py` 无参数跑通（156 人，A／B／B2／B6／C 五种口径全出，超强者 B2 均 26.6）；校验禁止占位号进 `actors`。 |
| P2-2 R4 超强者算进两份草稿、对账报缺 peak | 改了（R2 复核已过）：`six_dim.json` 的 181、182 也挪进 `placeholders`，`actors` 回到 156 人。 | `天启篇数据校验.py` R4 super 回到 17 份、均值 26；`启封数值对账.py` 只读跑通、不再报芙空／咩咩子（181～187 零出现）。 |
| P3-1 占位校验漏报 | 改了（R2 复核已过）：`placeholder_rules` 要求每行必须是对象、名字一致；`actor_notes`／`base_line`／`six_dim` 的 `placeholders` 段核对精确号集合、禁止 `pending` 段；补负例。 | `测试天启篇数据校验.py` PlaceholdersK116 负例全报。 |
| P3-2（R2 新增）占位草稿职责和六维评级漏校验 | 改了：`placeholder_rules` 对 `base_line.placeholders` 复用 `ROLE_NAMES`／`SPEED_NAMES`／`tweak` 校验（允许 `'待定'`），对 `six_dim.placeholders` 校验 `class`（允许 `weak/strong/super/待定`），明确允许 `dims=="待定"` 且不带六维键的待定行，对已填草稿复用 `six_dim_row_rules`（六维齐全、字母在 `SIX_LETTERS`、过 R1～R3），仍排除于 R4 与对账统计。 | `天启篇数据校验.py` 全过（R4 super 仍 17 份均值 26）；`测试天启篇数据校验.py` PlaceholdersK116 新增 8 类草稿坏表负例（共 21 种坏表全报，全套 179/179 通过）。 |

## 进度账

- 无

## 可优化（流程／工具／效率）

- 建议：测试里「图鉴槽数＝表长 − 五条悟 − 占位数」这种算式在两份测试里各写一遍，以后再加重制新角色可以收成 `XActorBook` 一个函数（小，归下一张碰图鉴的卡）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XImportedBalance.is_hidden_actor` | 13 处（`git grep -n 'is_hidden_actor' -- '*.gd'`） | 调用方 13 处逐处结论：只多认七个占位号 181～187；原有角色结果不变 |
| `XImportedBalance.is_disabled_actor` | 149 处（`git grep -n 'is_disabled_actor' -- '*.gd'`） | 调用方 149 处逐处结论：只对未开放的 181～187 多返回真，原有角色不变 |
| `XTier.tier_of`／`XTier.ids` | 78／209 处（`git grep -nE 'tier_of\|XTier\.ids' -- '*.gd'`） | 占位号返回空；占位记录备注没有 `<KyoTier>`，原有角色不变 |
| `XChangeClothes.list`、`mv_script` 天道注视与变量角色学技、`XTianqiSect` 羁绊、`XTianqiNoDiffPassive` 全角色循环 | 各 1 处 | 跳过隐藏的占位号；其余角色照旧 |
| `XDB.table("Actors")` | 全工程（500 处 `table(`） | 表长 181→188（同五条悟补 180 的做法）；按表长算槽数和全角色期望的测试已排除未开放占位 |
| `XState.actor`、`XState.add_actor_op`、`XState.to_dict`、`XState.from_dict` | `actor` 全工程／`add_actor_op` 4 处／`to_dict` 7 处／`from_dict` 6 处（`git grep -nE 'add_actor_op\|to_dict\|from_dict' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方逐处结论：只拦截隐藏占位 181～187（返回临时对象、不记 `actors`、不套延期全员操作、不落盘、读档丢弃或关开关时跳过）；所有既有角色与存档读写行为零变化 |
| `XSave.valid_data` | 28 处（`git grep -n 'valid_data' -- '*.gd'`） | 调用方 28 处逐处结论：仅当 `Actors` 表不含 181～187 且对应存档行为字典时放过，损坏非字典行仍拒，原有存档与读档页摘要兼容 |
| `XBattleEventRunner`（5 处）、`MVEventCore`（3 处） | 战斗与地图事件脚本内部调用 | 仅在检查 `XDB.rec("Actors", id)` 时把隐藏占位视作不存在，同原版表长到 180 的行为 |
| `XRace.on_actor_created`、`XRace.set_default` | `on_actor_created` 1 处（`xstate.gd:342`）／`set_default` 2 处（`mv_script.gd:762`、`race_menu.gd:167`） | 调用方 3 处逐处结论：仅跳过无效或隐藏占位号，避免为隐藏占位建种族记录或在关占位后经 `s.actor` 建空对象；所有既有角色种族行为不变 |

## 验证

- `检查.sh --affected github/main --cloud`：全部通过（退出码 0，`选测全部通过（基准 github/main）`）：
  - 本轮 R2 最终代码提交 `83721486e` 云端选测全部通过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46555052555 （749 场景，11 片全绿；前序 R1 最终提交 `4d7412783` 云端选测 755 场景已全过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46547311102 ；`5e274ca56` 云端选测已全过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46545291783 ）
  - 本机检查：文档与登记、探针登记、天启篇存档登记、随机守卫、语法检查（1297 个 `.gd`，0 问题）、工具快速回归（24/24）、`guards` 与 `tools` 全部通过。
- 本机核心专项（`并行测试.py`）：`xiyou_tianqi_placeholders` 55/55、`xiyou_race_menu` 66/66、`xiyou_battle_common_events` 95/95、`xiyou_save_page` 42/42、`xiyou_save_cold_load` 27/27、`xiyou_tianqi_save` 82/82、`xiyou_hidden_actors` 28/28、`xiyou_actor_book` 28/28、`xiyou_honghuang_curse` 885/885、`xiyou_honghuang_reward` 311/311、`xiyou_tianqi_no_diff_passive` 176/176，全部通过且零 ERROR。
- `天启篇数据校验.py`：全部通过（R4 super 17 份，中位 27，均值 26）；`测试天启篇数据校验.py`：179/179 通过（含 PlaceholdersK116 21 种坏表）。
- `六维打分.py`（无参数只读）：156 人五种口径正常算完（B2 超强者均 26.6）；`启封数值对账.py`（只读）：181～187 零出现。
- `发行空壳.py check`：90 个脚本、885 个函数都有（`XTianqiPlaceholders` 含 `reserved`、`drop_from_save` 空壳齐；警告列的 return true 函数均为旧有，不含本单）；`测试发行空壳.py` 29/29 通过。

## 本分支提交

- faff38447 WIP: 启封占位七人（181～187）：XTianqiPlaceholders、四张天启篇表占位行、隐藏接线、专项与数据校验
- a097f8ac0 启封占位：事件对照、轮回入口两份测试的原版参照不算占位角色
- 0b1568394 合并 github/main（f3bee9427）
- f29cb71cf 启封占位七人：交付单补验证与提交，待合并
- 39a7da3cb 启封占位返修（小o 核查 P1～P3）：占位人不建不存、读档容错；占位行挪出 actors；校验收紧
- 5e274ca56 启封占位返修：洪荒诅咒／奖励、难度被动反迁移三份测试的全角色期望不算占位角色
- 4d7412783 启封占位返修补强：延期全员学技与战斗事件边界收紧，补双档位 CE17 与关占位读档页摘要回归
- 63c612a55 启封占位返修：更新交付单核查回应、云端选测与验收结论（可合并）
- 83721486e 启封占位 R2 返修（小o P1-1/P3-2）：读档前排除占位与种族记录、完整存读关占位选祝福再存冷读链路回归；补占位草稿职责/速度/六维 R1～R3 校验
- 本交付单收尾提交
