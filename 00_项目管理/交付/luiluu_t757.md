# 交付：luiluu/t757

- 车道／工作者：小A（Neon＋high，P8）
- 状态：可合并

## 变更记录草稿

### 2026-12-08 【小A·未经审查】T757：西游档锻造书修复（补非天 461 与光明独角兽 463 配方、迁麒麟对剑至 466/467 与老档迁移、3058 无害化）（dev.待定）

- 依据：Kyo 12-08 D330 及 D330 补充；私密仓 `协作交接/核查报告/T756_锻造书排查.md`（方案 A 与第五节）。
- 玩家可见：修复西游档《神魔锻造之书：极光剑一【非天专用】》与《神驹培养手册：光明独角兽》使用后制作列表中未出现对应配方的问题（已使用过的老存档读档即可直接生效），修复《神魔锻造之书：极光剑一》误解锁其他配方的问题并将其调整为纪念收藏品，同时修正天海麒麟星专武图纸与培养手册的配方冲突并兼容老存档；天启篇不受影响。
- 新增核心模块：`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xiyou_forge_books.gd`（`XXiyouForgeBooks`，含 `.gd.uid`）。仅西游档生效（`XState.current != null and not XTianqi.active(XState.current)`），不改冻结正式源与 `XDB.table` 共享原表，天启篇零改动。
- 独立回退开关：`XXiyouForgeBooks.ENABLED = false`（配合 `clear_cache()`）可单独回退 T757，同一开关同时控制 461/463 补方、Item 3058／CE 9037 收藏书覆写、老档迁移，以及麒麟对剑的配方查找、制作列表与 `CE 1298/1299` 图纸学习号（关闭时同步回到 T702 的 `463/464`，存档里已学键 `463/464/466/467` 一律保留不删）；并已接入 `XCanglong.original_data()`，原版参照测试零影响。
- 逐项改动：
  1. **非天 `Item 3047`《神魔锻造之书：极光剑一【非天专用】》**：按 T702 同构架构补西游档表外配方 `461`（珠宝 1 级，`goldCost: 0`，`Weapon 4002 极光剑一 ×1 + Item 2530 人道意志碎片 ×200 + Item 2867 锻造锤 ×5 → Weapon 4003 极光剑一*剑道`）。不改数值、不改掉率；老档 `known["461"]` 已为 `true` 的读档自动生效。
  2. **光明独角兽 `Item 3045`《神驹培养手册：光明独角兽》与麒麟对剑迁号**：
     - 全库核查原版 `crafting learn` 最大号为 `465`，将 `XQilinxing.RECIPE_W74 / RECIPE_W75` 从 `463 / 464` 迁至无冲突表外号段 `466 / 467`（`CE 1298 / 1299` 同步切换为 `crafting learn 466 / 467`）。
     - 归还表外配方 `463` 给 `Item 3045`（`CE 9019`）：补珠宝 1 级配方 `Armor 4472 白马 ×1 + Item 2530 人道意志碎片 ×200 + Item 2867 锻造锤 ×5 → Armor 7997 光明独角兽`，不改数值、不改掉率。
     - **老档 `known["463"/"464"]` 一次性幂等迁移**（`XXiyouForgeBooks.after_load`，版本标记 `flags._t757RecipeMigrate = 1`，遵循「宁多给、不收回」）：
       - 仅西游档且未记迁移版本且 `known` 含 `463` 或 `464` 时触发（干净旧档不写 `flags`，保护 `save_roundtrip`）；新开西游档与新版内经 `crafting learn 463` 学到光明独角兽时自动记版本，避免后续误迁。
       - `known["464"]` 为真 → 补点亮 `467`（不清 `464`）。
       - `known["463"]` 为真且满足「`enemy_book.defeat["584"] > 0` 或 `known["464"]` 为真或包／装备／普通仓库／星级仓库持有 `Weapon 74/75`」→ 补点亮 `466`。
       - `known["463"]` 一律不清（作为光明独角兽配方保留）。
  3. **极光剑一残卷 `Item 3058`《神魔锻造之书：极光剑一》**：
     - 西游档拦截 `CE 9037`，移除 `crafting learn 458`，不再误点亮 `458 杰作无我`；老档已误点亮的 `known["458"]` 不收回（杰作无我保持可用）。
     - 西游档将 `Item 3058` 说明改为纪念收藏品口吻且 `consumable = false`（翻阅不消耗），掉落（`E2020`）不动。
  4. **`Item 3050`《王键死霸装制作手册》**（`CE 9027 → crafting learn 465`）：按任务要求只记录不动。

## 物品说明与提示文案改前／改后对照（Item 3058，仅西游档）

| 字段 | 改前原文（冻结源原版） | 改后原文（西游档视图） |
| --- | --- | --- |
| `Items[3058].description` | `配方`<br>`上面记载着一些制作的技巧` | `收藏品`<br>`记载着极光剑一锻造之法的残卷，如今只剩收藏价值。` |
| `Items[3058].note` `<pos=APs>` 行 | `<pos=APs text=学习需求:珠宝等级1 size=18 color=rgba(255,255,255,1) line=false align=0>` | `<pos=APs text=纪念收藏品，翻阅不会习得配方 size=18 color=rgba(255,255,255,1) line=false align=0>` |
| `Items[3058].consumable` | `true` | `false`（翻阅不消耗，可留包收藏） |
| `CommonEvents[9037]` | `crafting learn 458` + `$.toaster({ message : '习得 珠宝·极光剑一'});` | 移除 `crafting learn 458`，改为 `$.toaster({ message : '这卷《神魔锻造之书：极光剑一》早已残缺，只剩收藏价值。'});` |

> 说明：上述文字均为小A（Neon）按对外规矩编写（不写掉率、内部 ID 与开关名），按 D276 可由 cc Sonnet 复核。

## 交接板

- 下一步：由 cc 复核 `luiluu/t757` R1 返修（P2-1）并由总装合并；`Item 3050`（`CE 9027 → 465`）已记录、按需另行评估。
- 用户试玩说明：修复西游档《神魔锻造之书：极光剑一【非天专用】》与《神驹培养手册：光明独角兽》使用后制作列表中未出现对应配方的问题（已使用过的老存档读档即可直接生效），修复《神魔锻造之书：极光剑一》误解锁其他配方的问题并将其调整为纪念收藏品，同时修正天海麒麟星专武图纸与培养手册的配方冲突并兼容老存档；天启篇不受影响。
- 需要用户决定：无（`Item 3045` 与 `Item 3058` 均已按 Kyo 12-08 D330 补充定案完成；`Item 3050` 只记录不动）。

## 进度账

- 西游档扩展修复（锻造书 3047 / 3045 / 3058 与麒麟图纸迁号）：完成，不动主表。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XCrafting.recipes` | 16 处（`git grep -nE '[^[:alnum:]_]recipes[[:space:]]*\(' -- '*.gd'`） | 调用方 16 处逐处结论：无存档或天启篇存档均原样返回 458 条 `_recipes`（`xiyou_crafting`、`xiyou_t702_qilinxing` 天启段等零变化）；仅已载入西游档且对应开关开启时附加表外配方并按 `id` 升序排列，`XCraftingScene` 与测试遍历全兼容。 |
| `XCrafting.recipe` | 41 处（`git grep -nE '[^[:alnum:]_]recipe[[:space:]]*\(' -- '*.gd'`） | 调用方 41 处逐处结论：1～458 号原版配方走原有下标直查零变化；459+ 仅在西游档依次查 `XQilinxing`（460/462/466/467）与 `XXiyouForgeBooks`（461/463），天启篇及无存档仍返回 `{}`。 |
| `XCrafting.learn` | 8 处（`git grep -nE 'XCrafting\.learn[[:space:]]*\(' -- '*.gd'`） | 调用方 8 处逐处结论：原有写 `known[str(id)] = on` 行为不变；仅在西游档 `on == true` 且 `id == 463` 时顺手置 `flags._t757RecipeMigrate = 1`，防止早年无 463/464 旧档升版吃 3045 后下次读档被误迁 466，对其余 7 处（成长锻造、插件指令、测试）零副作用。 |
| `XQilinxing.RECIPE_W74` / `RECIPE_W75` 与 `recipe_w74_id` / `recipe_w75_id` | 15 / 6 处（`git grep -nE 'RECIPE_W7[45]([^[:alnum:]_]|$)' -- '*.gd'`、`git grep -nE 'recipe_w7[45]_id[[:space:]]*\(' -- '*.gd'`） | 调用方逐处结论：集中于 `qilinxing.gd`（常量、`recipe_w74_id/recipe_w75_id`、`extra_recipes`、`CE 1298/1299` 覆写及按开关区分的 `_rec_cache` 键）、`xiyou_forge_books.gd`（开启时老档 463/464→466/467 迁移）与 `xiyou_t702_qilinxing.gd`／`xiyou_t757_forge_books.gd`。开启 `XXiyouForgeBooks.ENABLED` 时走空闲号段 466/467（消除与 3045 的 463 冲突），关闭时自动回到 T702 的 463/464 且不删存档已学键。 |
| `XXiyouForgeBooks.clear_cache` | 9 处（`git grep -nE 'XXiyouForgeBooks\.clear_cache[[:space:]]*\(' -- '*.gd'`） | 调用方 9 处逐处结论：除清本模块缓存外级联 `XQilinxing.clear_cache()`（无循环依赖），确保单独切换 `XXiyouForgeBooks.ENABLED` 后麒麟对剑表外配方与 `CE 1298/1299` 缓存同步失效。 |
| `XDB.rec` | 3674 处（`git grep -nE 'XDB\.rec[[:space:]]*\(' -- '*.gd'`） | 调用方 3674 处逐处结论：新增分支仅命中西游档的 `Items[3058]` 与 `CommonEvents[9037]`（两表均不走 `_rec_xiyou` 热路径，经 `xiyou_t574_lag` 全表逐号快慢路一致性 44/44 验证），不修改共享原表，天启篇与其他 3670+ 处调用零影响。 |
| `XState.new_game` / `new_game_blank` / `from_dict` | 646 / 411 / 268 处（`git grep -nE 'XState\.(new_game|new_game_blank|from_dict)[[:space:]]*\(' -- '*.gd'`） | 调用方 1325 处逐处结论：`on_new_game` 仅在非天启篇新开档写入 `_t757RecipeMigrate = 1`（同 `XQilinxing.on_new_game` 模式）；`after_load` 仅在西游档且未迁移且 `known` 含 `463` 或 `464` 时执行并写标志，无相关键时不改 `flags`、`xiyou_flow` 存读档往返 50/50 逐字一致，天启篇零触碰。 |
| `XCanglong.original_data` | 36 处（`git grep -nE 'XCanglong\.original_data[[:space:]]*\(' -- '*.gd'`） | 调用方 36 处逐处结论：追加调用 `XXiyouForgeBooks.original_data()`（关 `ENABLED` 并清缓存），确保全部原版参照测试一键回退至 458 条原版配方与原版 3058/9037 数据。 |

## 验证

### R1 返修验证（提交 `c21456cad`）
- 语法检查：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` → 1377 个 `.gd`，0 问题。
- 发行空壳检查：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → 102 个脚本，1087 个函数全齐，退出码 0。
- 工具快速回归：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → 25/25 通过。
- 本地专项回归（`--headless --audio-driver Dummy`、独立临时 `HOME`／`XDG_*`、单场超时 300 秒、并发 2，未触碰真实存档）：
  - `xiyou_t757_forge_books.tscn`：53/53 通过（含关闭独立开关后配方表／查号／CE 1298/1299 回到 463/464、关闭态读入 T702 老档可见可造、关闭→重开→再关闭→重开两代键 463/464/466/467 全部保留且对应状态均可用）
  - `xiyou_t702_qilinxing.tscn`：148/148 通过
  - `xiyou_crafting.tscn`：49/49 通过
  - `xiyou_save_cold_load.tscn`：27/27 通过
  - `xiyou_tianqi_save.tscn`：82/82 通过
  - `xiyou_script_census.tscn`：31/31 通过
- 云端全量测试（`云端选测.py wait c21456cadd037b6ec7b869f015ba29523aec0d90 --mode full`，`ci-full/luiluu/t757`）：912/912 全绿通过，16 片最长 24.6 分钟，见 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48149618556 。

### 初版验证（提交 `454b587f8`）
- 语法检查：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` → 1378 个 `.gd`，0 问题。
- 发行空壳检查：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → 102 个脚本，1087 个函数全齐，退出码 0。
- 工具快速回归：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → 25/25 通过。
- 本地专项回归（`--audio-driver Dummy`、独立临时 `HOME`、关测试模式、未触碰真实存档；单跑套 `alarm 300`）：
  - `xiyou_t757_forge_books.tscn`：44/44 通过（覆盖 3047/461、3045/463、3058/9037 无害化与收藏说明及老档 458 不收回、3055/3056 与 3501/3502、老档 463/464 迁移 7 种分支、回退开关与 `original_data`、天启篇零改动）
  - `xiyou_t702_qilinxing.tscn`：148/148 通过
  - `xiyou_crafting.tscn`：49/49 通过
  - `xiyou_determinism.tscn`：372/372 通过
  - `xiyou_flow.tscn`：50/50 通过
  - `xiyou_t574_lag.tscn`：44/44 通过
  - `xiyou_tianqi_t566.tscn`：20/20 通过
  - `xiyou_script_census.tscn`：31/31 通过
- 云端选测（提交 `454b587f81`）：affected 880/880 全绿（https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48114959728 ）；full 912/912 全绿（https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48130368793 ）。

## 本分支提交

- `454b587f8` T757 西游档锻造书：补 461/463 表外配方、迁 W74/W75 至 466/467 与老档迁移、3058 无害化（dev.待定）
- `a0142aed1` T757：交付单 `luiluu_t757.md` 入仓（云端 48114959728 880/880 全绿）（dev.待定）
- `c21456cad` T757 R1 返修：关闭独立开关时麒麟对剑配方与 CE 1298/1299 回到 463/464（dev.待定）
- （本交付单提交）T757 R1 返修：更新交付单 `luiluu_t757.md`（云端全量 48149618556 912/912 全绿）（dev.待定）
