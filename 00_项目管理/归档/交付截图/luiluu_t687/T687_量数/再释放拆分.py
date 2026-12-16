#!/usr/bin/env python3
"""T687：峰值里抽到「再释放」（AgainUse／流萤过载再释放，段数翻倍）的人，拆出不含再释放的口径（同探针 peak_base：20 次抽样里段数最少的一次）。等效＝÷0.4，万；每人取全部种子中位。T826 再动/再释放稀有化定了以后要重量的就是这批。"""
import json,glob,statistics as st,os
H=os.path.dirname(os.path.abspath(__file__))
ACT={x['id']:x['name'] for x in json.load(open(os.path.join(H,'../../../../../03_再刷重制_Godot/01_Godot工程/modes/xiyou/generated/db/Actors.json'))) if x}
pk={}
for g in glob.glob(H+'/峰值/cap0_s*_*.json')+glob.glob(H+'/峰值/补*cap0*.json'):
    for r in json.load(open(g))['rows']: pk.setdefault(r['actor'],[]).append(r)
print('| 角色 | 档 | 主招 | 段数（抽中／没抽中） | 等效峰值 | 不含再释放 | 比 |'); print('|---|---|---|---|---|---|---|')
for a,rs in sorted(pk.items()):
    rs=[x for x in rs if 'segs_base' in x and 'peak' in x]
    if not rs or not rs[0]['segs_base'] or len(rs[0]['segments'])<=rs[0]['segs_base']: continue
    p=st.median(x['peak'] for x in rs)/4e3; b=st.median(x['peak_base'] for x in rs)/4e3; r=rs[0]
    print(f"| {a} {ACT.get(a,'')} | {r['battle_tier']} | {r['skill_name']} | {len(r['segments'])}／{r['segs_base']} | {p:.0f} | {b:.0f} | {b/p:.2f} |")
