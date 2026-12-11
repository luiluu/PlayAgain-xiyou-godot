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
