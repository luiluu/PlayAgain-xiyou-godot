#!/usr/bin/env python3
"""T687 R1：主招吃魔攻、量数台却发了物攻武器的人，换法杖／书再量种子 1～3。每个种子取两把里高的那次，和原武器逐种子配对比。等效＝÷0.4，万；中位。"""
import json,glob,re,statistics as st,os
H=os.path.dirname(os.path.abspath(__file__))
G=os.path.join(H,'../../../../../03_再刷重制_Godot/01_Godot工程/modes/xiyou/')
ACT={x['id']:x['name'] for x in json.load(open(G+'generated/db/Actors.json')) if x}
def load(fs):
    o={}
    for g in sorted(fs):
        j=json.load(open(g)); s=int(j['seed']) if 'seed' in j else int(re.search(r'(?:^|_)s(\d+)',os.path.basename(g)).group(1))
        for r in j['rows']:
            if 'peak' in r: o.setdefault(r['actor'],{})[s]=r
    return o
old=load(glob.glob(H+'/峰值/cap0_s*_*.json')+glob.glob(H+'/峰值/补*cap0*.json')); new=load(glob.glob(H+'/法系武器/s*_p*.json'))
val=lambda r,a:(r['peak_base'] if a==179 else r['peak'])/4e3
LIM={'弱者':(75,125),'强者':(149,225),'超强者':(252,348)}
rows=[]; best={}
for a,ss in old.items():
    v=[val(r,a) for r in ss.values()]; best[a]=st.median(v)
for a in sorted(new):
    ss=[s for s in new[a] if s in old.get(a,{})]
    if not ss: continue
    o=st.median(val(old[a][s],a) for s in ss); n=st.median(val(new[a][s],a) for s in ss); m=st.median(max(val(new[a][s],a),val(old[a][s],a)) for s in ss)
    r=new[a][ss[0]]; q=old[a][ss[0]]; best[a]=max(best[a],n)
    rows.append((n/o if o else 0,a,r.get('battle_tier') or r.get('tier'),o,n,q['build']['equips'][0],r['build']['equips'][0],q['skill_name'],r['skill_name'],len(ss)))
rows.sort(reverse=True)
print(f'## 换法杖／书后 ÷ 原武器（{len(rows)} 人，种子 1～3 中位）\n\n| 角色 | 档 | 原武器（万） | 法杖／书（万） | 比 | 原武器名 → 换成 | 主招 | 种子数 |\n|---|---|---|---|---|---|---|---|')
for x,a,t,o,n,w,w2,k,k2,c in rows: print(f"| {a} {ACT.get(a,a)} | {t} | {o:.0f} | {n:.0f} | {x:.2f} | {w} → {w2} | {k if k==k2 else k+' → '+k2} | {c} |")
print(f'\n变高 5% 以上 {sum(x[0]>1.05 for x in rows)} 人；变低 5% 以上 {sum(x[0]<.95 for x in rows)} 人。')
tier={a:(lambda r:r.get('battle_tier') or r.get('tier'))(next(iter(s.values()))) for a,s in old.items()}
print('\n## 每人取两把武器里高的：各档最高和超上沿的人（不含 146）\n')
orig={a:st.median(val(r,a) for r in s.values()) for a,s in old.items()}
for t,(lo,hi) in LIM.items():
    L=[a for a in best if tier[a]==t and a!=146]
    for nm,d in (('原',orig),('取高',best)):
        z=sorted(L,key=lambda a:-d[a]); print(f"- {t}（{nm}）：中位 {st.median(d[a] for a in L):.0f}；超 {hi} 的 "+'、'.join(f'{ACT.get(a,a)} {d[a]:.0f}' for a in z if d[a]>hi))
