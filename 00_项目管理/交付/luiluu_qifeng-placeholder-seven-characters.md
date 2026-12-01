# 交付：luiluu/qifeng-placeholder-seven-characters

- 车道／工作者：天启篇启封占位七人（事项 116，卡号待协调补登）／cc（claude-opus-5-5＋medium）
- 状态：返修待复核（小o 核查退回 P1×1、P2×2、P3×1，已逐条改）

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
- `天启篇数据校验.py` 加 `placeholders` 检查（四张表的 placeholders 段正好是七个号、每行是对象且名字同 actor_names、不进改名表／图鉴／base_line 与 six_dim 的 actors、不再有 pending 段），`测试天启篇数据校验.py` 加 `PlaceholdersK116`（现表通过＋13 种坏表都报）。
- 存档（返修 P1-1）：占位人绝不进存档。`XState.actor(id)` 遇到隐藏的占位号给临时对象、不记进 actors（不套全员学技、不登记装备）；战斗事件扫全角色的三处（`battle_event_runner` 两处、`mv_event_core` 两处）把隐藏占位当不存在（原版表到 180，181 起本来就是 null，行为同原版）；`to_dict` 不写隐藏占位行；`from_dict` 读完 flags 后丢掉隐藏占位行；占位模块关着（Actors 表没这七个号）时 `XSave.valid_data`／`from_dict` 放过并跳过预留号 181～187 的行（`XTianqiPlaceholders.reserved`，不看开关），旧档不会变坏档。
- 西游档：记录补进表里但一直隐藏（跟五条悟在西游档一样），西游玩法零变化；发行包里 `XTianqiPlaceholders` 换空壳、`tianqi_data` 不进包，不补记录。
- 专项 `xiyou_tianqi_placeholders`（41 项，返修加 12 项存档回归）；`xiyou_hidden_actors`、`xiyou_actor_book` 的槽数算式减去占位角色数。

## 交接板

- 下一步：留给后续卡补的（占位里没做的）：
  - 芙空、咩咩子：进 `skill_rework.json` 超强者名单（17→19，改 `天启篇数据校验.py` 第 1233 行写死的 17）、体质表（芙空空间）、技能（K2、K3）、解锁（K4，`codexTianqiFukong`／`codexTianqiMiemiezi` 接 `XTianqiPlaceholders.unlocked`）、美术（`Fukong_v1`／`Miemiezi_v1`）、文字（K7、T625）。
  - 轮回者·里德：六维出稿后从 `six_dim.json` pending 挪进 actors；速度档要设计定；技能「六道」、开放条件「用里德通关炼狱并进入轮回」接 `unlocked`。
  - 四骑士入队版：档位、职责、速度、六维都待定（`base_line`／`six_dim` 的 pending）；入队时机按主线大纲 Q4 进「审判」后；名字是暂名（取游戏选线卡的原身名，大纲 Q4 写饥荒原身是吕茂，这里用游戏现用的「小镇做题家」）。
  - 七人现在都用 11 里德的职业、图和特性当底子，开放前要换成各自的。
- 用户试玩说明：无（玩家看不到）。
- 需要用户决定：无（饥荒骑士入队版叫「小镇做题家」还是「吕茂」，按默认用小镇做题家，可改 `actor_names.json` placeholders 一处）。

## 核查回应（小o，核查_启封占位七人_小o.md）

| 编号 | 回应 | 怎么验 |
| --- | --- | --- |
| P1-1 战斗事件把占位写进存档、关占位后读不了 | 改了。五层：`XState.actor` 不给隐藏占位建对象（临时对象、不进 actors，全员学技 `add_actor_op` 只套已建的，所以也学不到）；战斗事件扫全角色处当不存在；`to_dict` 不落盘；`from_dict` 读档丢掉；关占位时 `valid_data`／`from_dict` 放过预留号的行。已产生的受影响档：开着占位读进来就丢、下次存档清掉；关了占位也读得了。 | 专项新增：真跑公共事件 17（水流，扫 1～998）后七人零创建；`add_actor_op` 后再取不建；人为塞进一行后 `to_dict` 与 `XSave.save(1)` 落盘零行；漏存档开着占位 `valid_data` 过、读后零行；`ENABLED=false` 重读 Actors 表后 `valid_data` 过、读后零行、别的角色在。去掉守卫时 5 项失败（ce17_no_create、actor_transient、actor_op_no_create、to_dict_drops、disk_no_rows），证明回归有效。 |
| P2-1 六维打分 KeyError '181' | 改了：base_line 的 181～183 挪出 `actors` 进新段 `placeholders`（184～187 原 pending 段并进来）；`六维打分.py --write` 只换 actors／_note，placeholders 段原样保留。 | `六维打分.py` 无参数跑通（156 人，四种口径都出）；校验禁止占位号进 actors。 |
| P2-2 R4 超强者算进两份草稿、对账报缺 peak | 改了：six_dim 的 181、182 也挪进 `placeholders`，actors 回到 156 人。 | `天启篇数据校验.py` R4 super 回到 17 份、均值 26；`启封数值对账.py` 不再报芙空、咩咩子（D209 名次榜里「轮回者·里德不在 six_dim 名单」是设计稿名单本来就有的，跟本单无关）。 |
| P3-1 占位校验漏报 | 改了：每行必须是对象、名字一致；actor_notes／base_line／six_dim 的 placeholders 段核对精确号集合；补「行换字符串」「备注段加现役号」「进 actors」「还留 pending」等负例。 | `测试天启篇数据校验.py` PlaceholdersK116 13 种坏表都报。 |

## 进度账

- 无

## 可优化（流程／工具／效率）

- 建议：测试里「图鉴槽数＝表长 − 五条悟 − 占位数」这种算式在两份测试里各写一遍，以后再加重制新角色可以收成 `XActorBook` 一个函数（小，归下一张碰图鉴的卡）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XImportedBalance.is_hidden_actor` | 3 处（`git grep -n 'is_hidden_actor' -- '*.gd'`） | 只多认七个占位号；这七个号以前不存在，原有角色结果不变 |
| `XImportedBalance.is_disabled_actor` | 多处（`git grep -n 'is_disabled_actor' -- '*.gd'`） | 同上，只对 181～187 多返回真 |
| `XTier.tier_of`／`XTier.ids` | 多处 | 占位号返回空；占位记录备注没有 `<KyoTier>`，本来就不在缓存里，只是保险 |
| `XChangeClothes.list`、`mv_script` 天道注视、`XTianqiSect` 羁绊、`XTianqiNoDiffPassive` 全角色循环 | 各 1 处 | 跳过隐藏的占位号；其余角色照旧 |
| `XDB.table("Actors")` | 全工程 | 表长 181→188（同五条悟补 180 的做法）；按表长算槽数的两份测试已改 |

## 验证

- `检查.sh --affected github/main --cloud`：通过（选测 715 个场景云端全过，提交 0b1568394；改了 XDB Actors 表所以面很宽；工具回归、语法检查、文档登记照常本机过）。
- `天启篇数据校验.py`：全部通过；`测试天启篇数据校验.py`：179 项通过（含 PlaceholdersK116）。
- `发行空壳.py check`：90 个脚本、883 个函数都有（XTianqiPlaceholders 空壳齐；警告列的 return true 函数都是旧有的，不含本单）。
- 专项 `xiyou_tianqi_placeholders`（41 项，返修加 12 项存档回归）随选测通过。

## 本分支提交

- faff38447 WIP: 启封占位七人（181～187）：XTianqiPlaceholders、四张天启篇表占位行、隐藏接线、专项与数据校验
- a097f8ac0 启封占位：事件对照、轮回入口两份测试的原版参照不算占位角色
- 合并 github/main（f3bee9427）＋本交付单收尾
