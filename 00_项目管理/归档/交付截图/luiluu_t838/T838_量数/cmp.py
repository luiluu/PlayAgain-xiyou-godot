"""汇总启封十种子峰值。请从 T838_量数 目录运行。"""
from pathlib import Path
from statistics import median, mean, pstdev

from r2base import base, load, old

NAMES = {
    162: "诛仙", 153: "惠惠", 120: "希格雯", 182: "咩咩子", 28: "桑克莱",
    32: "涅斐莉", 4: "窃格瓦拉", 107: "钟离", 175: "谷雨", 180: "五条悟",
}
after = load(Path("改后").glob("s*_*.json"))
last = load(Path("改后2").glob("s*_*.json"))
before = load(Path("改前").glob("s*_*.json"))
print("| 角色 | 改前中位 | 改后中位 | 改后均值 | 改后范围 | 改后标准差 | 改后逐种子（1～10） |")
print("| --- | ---: | ---: | ---: | ---: | ---: | --- |")
for actor, name in NAMES.items():
    baseline = old[actor] if actor == 180 else base(actor)
    final = last.get(actor, {}) if actor in (162, 4) else after[actor]
    prev = [baseline[s]["peak"] / 4000 for s in range(1, 11)]
    if not all(s in final for s in range(1, 11)):
        print(f"| {name} | {median(prev):.1f} | 补跑中 | | | | {len(final)}/10 |")
        continue
    values = [final[s]["peak"] / 4000 for s in range(1, 11)]
    print(f"| {name} | {median(prev):.1f} | {median(values):.1f} | {mean(values):.1f} | "
          f"{min(values):.1f}～{max(values):.1f} | {pstdev(values):.1f} | "
          + " / ".join(f"{p:.1f}" for p in values) + " |")

print("\n改前三种子对照（实测 − R2，对应单次伤害）：")
for actor, name in NAMES.items():
    baseline = old[actor] if actor == 180 else base(actor)
    print(name, [before[actor][s]["peak"] - baseline[s]["peak"] for s in range(1, 4)])
