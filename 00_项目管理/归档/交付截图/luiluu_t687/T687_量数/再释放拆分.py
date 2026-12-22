#!/usr/bin/env python3
"""T687：峰值里抽到角色自带「再释放」（段数翻倍）的人，拆出不含再释放的口径（同探针 peak_base：20 次抽样里段数最少的那次）。等效＝÷0.4，万；每人取全部种子中位。
R1 返修：原来只看每人第一个文件，漏掉部分种子才抽中的人；现在遍历全部种子，并按来源筛：只收 T826 方案 2.2 节 R2（<AgainUse> 22 人）＋R4（179 流萤过载）。
段数变多但不在名单里的单列（例：171 甚尔多的那段是武器库派生追击，不是再释放）。"""
import json,glob,statistics as st,os
from collections import Counter
H=os.path.dirname(os.path.abspath(__file__))
G=os.path.join(H,'../../../../../03_再刷重制_Godot/01_Godot工程/modes/xiyou/')
ACT={x['id']:x['name'] for x in json.load(open(G+'generated/db/Actors.json')) if x}
R2=[167,71,82,18,29,30,34,36,46,51,52,54,61,64,72,73,77,78,91,97,98,105]; R4=[179]
pk={}
for g in sorted(set(glob.glob(H+'/峰值/cap0_s*_*.json')+glob.glob(H+'/峰值/补*cap0*.json'))):
    for r in json.load(open(g))['rows']:
        if 'peak' in r and r.get('segs_base'): pk.setdefault(r['actor'],[]).append(r)
hit=lambda r:len(r['segments'])>r['segs_base']
def line(a,rs):
    hs=[r for r in rs if hit(r)]; p=st.median(x['peak'] for x in rs)/4e3; b=st.median(x['peak_base'] for x in rs)/4e3
    (sk,n,m),_=Counter((r['skill_name'],len(r['segments']),r['segs_base']) for r in hs).most_common(1)[0]
    tier=rs[0].get('tier') or rs[0].get('battle_tier'); lim={'弱者':125,'强者':225,'超强者':348}.get(tier,0)
    flag='是→否' if p>lim>=b else ('是' if b>lim else '')
    return f"| {a} {ACT.get(a,'')} | {tier} | {sk} | {n}／{m} | {len(hs)}／{len(rs)} | {p:.0f} | {b:.0f} | {b/p:.2f} | {flag} |"
HEAD='| 角色 | 档 | 主招 | 段数（抽中／没抽中） | 抽中的种子 | 等效峰值 | 不含再释放 | 比 | 超上沿 |\n|---|---|---|---|---|---|---|---|---|'
got=[a for a in sorted(pk) if any(map(hit,pk[a]))]
inn=[a for a in got if a in R2+R4]; out=[a for a in got if a not in R2+R4]
print(f'## 抽中再释放的 {len(inn)} 人\n'); print(HEAD)
for a in inn: print(line(a,pk[a]))
print('\n## 段数变多但不是再释放（不收）\n'); print(HEAD)
for a in out: print(line(a,pk[a]))
print('\n## 在 T826 名单里、峰值探针一次没抽中\n')
for a in R2+R4:
    if a not in got: print('-',a,ACT.get(a,''),'：',Counter((r['skill_name'],len(r['segments'])) for r in pk.get(a,[])).most_common(1))
over=[a for a in pk if (pk[a][0].get('tier') or pk[a][0].get('battle_tier'))=='弱者' and st.median(x['peak'] for x in pk[a])/4e3>125]
keep=[a for a in over if a not in inn or st.median(x['peak_base'] for x in pk[a])/4e3>125]
print(f"\n弱者超 125 万 {len(over)} 人；去掉再释放后回到 125 以内 {len(over)-len(keep)} 人：{'、'.join(ACT[a] for a in over if a not in keep)}；仍超 {len(keep)} 人：{'、'.join(ACT[a] for a in keep)}")
