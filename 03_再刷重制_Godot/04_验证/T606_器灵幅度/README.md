# T606 器灵幅度复跑

基线是 GitHub 主线 `6910d1c7f`（dev.1078）。装齐正常项目导入缓存与转换产物后，在项目根目录执行：

```sh
python3 '03_再刷重制_Godot/07_开发环境/长任务.py' start /tmp/t606-35.log --idle-timeout 10800 -- python3 '03_再刷重制_Godot/04_验证/T606_器灵幅度/run.py' --jobs 2 --suite packs lines runes singles --floors 35 --out /tmp/t606-35 --max-turns 17
python3 '03_再刷重制_Godot/07_开发环境/长任务.py' start /tmp/t606-2030.log --idle-timeout 10800 -- python3 '03_再刷重制_Godot/04_验证/T606_器灵幅度/run.py' --jobs 2 --suite packs singles --floors 20,30 --out /tmp/t606-2030 --max-turns 17
```

上一条结束后再跑下一条。脚手架每次最多开两个 Godot，公共锁也限制整机 Godot 总数为四个，使用量数入口的隔离用户目录。每场重新读同一套内存队伍初始配置并设战斗种子，候选数据只放在进程内。输出是逐种子的 JSON 数组，各分片通过后发布。

- `packs` 是各难度同品阶无器灵、现幅、稳档、有感档。
- `singles` 是十条现幅单独加入；满盈和聚异对单随击，其余对空词条。
- `lines` 是炼狱／证道 35 层的异痕参照、同级常规装和浓条压力样本。
- `runes` 在 `lines` 的同级常规装上给四个出战位各镶一条生效符文，同种子对 `no_seals`。第一次在七印装备旁找常规带孔装备的对照未装入任何符文，该批从有效统计中剔除。
- `pilot` 有两次空词条，可用 `--seeds 1` 做短冒烟。同一输出目录只放同一轮参数的结果。

`summarize.py` 接受所有分片 JSON 或归档的 JSONL gzip，检查场次配对，以第 1～20 种子为默认最小样本。传 `--archive 逐种子.jsonl.gz` 可生成合并归档。完整报告见[方案](../../../00_项目管理/设计草稿/天启篇_法宝浸染_词条幅度_方案.md)。

[先导逐种子归档](逐种子_先导.jsonl.gz)收录配装快照固定前的四个场景各 1 种子。其胜负上限为 10 回合，`summarize.py --min-seeds 1` 可核对空白组重跑；它单独留存，正式 20 种子汇总从后续分片产生。

[正式逐种子归档](逐种子.jsonl.gz)收录 1,760 场。共 13 格，每个试验臂是种子 1～20。20 层单条两格各接续 1～12 与 13～20；30 层单条接续 1～10 与 11～20。首轮实际零装入的 40 场符文测试作废，归档使用四条符文都生效的 40 场。详见[配对汇总](配对汇总.md)。

## 稳档第二轮

[二轮报告](../../../00_项目管理/设计草稿/天启篇_法宝浸染_词条幅度_二轮.md)记录预先锁定的门槛和方案。下列命令在本分支从项目根运行。现幅参照来自固定基线数表，正式表加载对照 `release` 直接使用当前分支自带的数据。每条量数进程先经公共槽限制，再用隔离用户目录启动。

```sh
T='03_再刷重制_Godot'
R="$T/04_验证/T606_器灵幅度/run.py"
git show "6910d1c7f:$T/01_Godot工程/modes/xiyou/tianqi_data/jinran.json" > /tmp/t606-dev1078-stock.json
python3 "$R" --jobs 1 --suite round2 --templates C --floors 30 --seeds 10 --max-turns 17 --stock /tmp/t606-dev1078-stock.json --out /tmp/t606r2-30a
python3 "$R" --jobs 1 --suite round2 --templates C --floors 30 --seed-from 11 --seeds 10 --max-turns 17 --stock /tmp/t606-dev1078-stock.json --out /tmp/t606r2-30b
python3 "$R" --jobs 1 --suite round2 --templates C --floors 35 --max-turns 17 --stock /tmp/t606-dev1078-stock.json --out /tmp/t606r2-35
python3 "$R" --jobs 1 --suite audit --templates X,A,C --floors 35 --max-turns 17 --stock /tmp/t606-dev1078-stock.json --out /tmp/t606r2-audit
python3 "$R" --jobs 1 --suite quality --templates C --floors 35 --max-turns 17 --stock /tmp/t606-dev1078-stock.json --out /tmp/t606r2-quality
python3 "$R" --jobs 1 --suite tables --out /tmp/t606r2-tables
python3 "$R" --jobs 1 --suite release --templates C --floors 30 --seeds 1 --max-turns 17 --out /tmp/t606r2-release
```

`summarize_round2.py` 验证每臂种子、配对队伍、配装底本和逐人账本，再产出 Markdown。`quality` 另检查正式装备视图的品质、法宝加成与战斗初始化时四人的生命、物攻、法攻面板。同种子、同品阶的不朽组四人生命上限须高于史诗组。验完后使用公共入口发布的 JSON。返修归档仅替换 `quality` 的 80 场，既有 `round2` 的 180 场沿用原证据。 [二轮逐种子 260 场](逐种子_二轮.jsonl.gz) · [二轮配对汇总](配对汇总_二轮.md)

[二轮核查明细](二轮核查明细.json.gz) 保留 15 场异常复核的直接命中明细 `direct_hits`、1 场正式表加载对照，以及 13 件专属装备视图与 5 档共 425 个宝点检查结果。

挂机与副本走地图正常速度、自动战斗和实际结算。命令按上文定义的 `T` 从项目根运行。各批的种子均为默认的 `20261212`。

[异源刷量明细](异源刷量_二轮.json.gz) 保留计时、胜场、开关和停机原因。

```sh
RT="$T/04_验证/T606_器灵幅度/run_rates.py"
python3 "$RT" --out /tmp/t606-rates --secs 90 --cases all25 5:zhengdao:std 5:zhengdao:fast 25:zhengdao:fast
python3 "$RT" --out /tmp/t606-endpoints --secs 180 --cases 21:zhengdao:std 27:zhengdao:std
python3 "$RT" --out /tmp/t606-boost2 --secs 90 --boost 2 --cases 28:zhengdao:event 25:zhengdao:std
python3 "$RT" --out /tmp/t606-boost4 --secs 120 --boost 4 --cases 28:zhengdao:event 25:zhengdao:std
python3 "$RT" --out /tmp/t606-dungeon-wipe --boost 8 --cases 25:zhengdao:dungeon4
python3 "$RT" --out /tmp/t606-trained --trained --secs 90 --cases 25:zhengdao:dungeon4 25:zhengdao:std
```
