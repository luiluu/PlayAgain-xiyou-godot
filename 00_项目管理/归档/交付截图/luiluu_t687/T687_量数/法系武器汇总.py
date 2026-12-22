#!/usr/bin/env python3
"""T687 R2：吃魔攻的人换法杖／书的对照与全角色取数。等效＝显示÷0.4，万；中位。
口径（R2 改，原来「原武器 10 种子中位」和「法杖 3 种子中位」直接取大，会挑高，已废）：
1. 武器事先定，不看量出来谁高：主招＝原武器各种子里出现最多的峰值招；它的公式魔攻系数 > 物攻系数，且职业能拿法杖／书 → 用法杖／书；其余（物攻、双攻相等、吃生命或防御）→ 用原武器。
2. 一人只用一把武器的数，用这把武器的全部种子；按第 1 条选中的那组种子数不少于另一组（下面有断言），所以同时也是样本量最大的一组。
3. 「比」只拿两把武器都有的种子配对算。
数据：原武器 峰值/cap0_*＋补*；法杖 法系武器_r2/（全部带 --force-all-tiers）。法系武器/ 是 R1 漏参数的旧批，只在末节对照，不进结论。"""
import json,glob,re,statistics as st,os
from collections import Counter
H=os.path.dirname(os.path.abspath(__file__))
G=os.path.join(H,'../../../../../03_再刷重制_Godot/01_Godot工程/modes/xiyou/')
ACT={x['id']:x['name'] for x in json.load(open(G+'generated/db/Actors.json')) if x}; ACT.update({180:'五条悟',181:'芙空',182:'咩咩子'})
J=json.load(open(G+'tianqi_data/skill_rework.json'))
AGAIN={167,71,82,18,29,30,34,36,46,51,52,54,61,64,72,73,77,78,91,97,98,105}  # T826 方案 2.2 节 R2
def load(fs):
    o={}
    for g in sorted(fs):
        s=int(re.search(r'(?:^|_)s(\d+)',os.path.basename(g)).group(1))
        for r in json.load(open(g))['rows']:
            if 'peak' in r: o.setdefault(r['actor'],{})[s]=r
    return o
def stats(sid):
    d=dict(J['skills'].get(str(sid),{}).get('damage') or {})
    for v in J['tune'].values():
        d.update(((v.get('skills') or {}).get(str(sid),{}) if isinstance(v,dict) else {}).get('damage') or {})
    return {k:v for k,v in (d.get('stats') or {}).items() if v}
old=load(glob.glob(H+'/峰值/cap0_s*_*.json')+glob.glob(H+'/峰值/补*cap0*.json')); new=load(glob.glob(H+'/法系武器_r2/s*_*.json')); r1=load(glob.glob(H+'/法系武器/s*_p*.json'))
val=lambda r,a:(r['peak_base'] if a==179 else r['peak'])/4e3
base=lambda r:r.get('peak_base',r['peak'])/4e3
med=lambda d,f:st.median(f(r) for r in d.values())
tier={a:(lambda r:r.get('battle_tier') or r.get('tier'))(next(iter(s.values()))) for a,s in old.items()}
def mainskill(d): return Counter((r['skill'],r['skill_name']) for r in d.values()).most_common(1)[0][0]
LIM={'弱者':(75,125),'强者':(149,225),'超强者':(252,348)}
rows=[]; use={}
for a in old: use[a]=('原',old[a])
for a in sorted(new):
    sk=mainskill(old[a]); w=stats(sk[0]); mg=w.get('mat',0)>w.get('atk',0); ss=sorted(set(new[a])&set(old[a]))
    if mg:
        assert len(new[a])>=len(old[a]),(a,len(new[a]),len(old[a])); use[a]=('法杖',new[a])
    o=st.median(val(old[a][s],a) for s in ss); n=st.median(val(new[a][s],a) for s in ss); k2=mainskill(new[a])
    rows.append((mg,n/o if o else 0,a,o,n,sk,k2,w,len(ss),len(old[a]),len(new[a])))
miss=[a for a in map(int,"4,13,18,25,35,39,43,52,65,73,75,78,82,84,86,89,94,97,99,101,106,115,122,124,128,149,156,159,163,165,12,16,20,34,38,40,46,63,71,74,77,81,83,85,87,90,96,98,100,102,107,118,123,127,129,153,158,162,164".split(',')) if len(set(new.get(a,{}))&{1,2,3})<3]
print(f'量到 {len(new)} 人；种子 1～3 没齐的：{miss or "无"}\n')
LAB={'atk':'物攻','mat':'魔攻','mhp':'生命','mmp':'蓝','def':'物防','mdf':'魔防','agi':'敏','luk':'运'}
fm=lambda w:'＋'.join(LAB[k]+format(v,'g') for k,v in w.items()) or '物攻、魔攻取高的'
for flag,title in ((True,'按规则改用法杖／书的人（主招吃魔攻）'),(False,'按规则仍用原武器的人（换法杖只作对照，不采用）')):
    L=sorted([r for r in rows if r[0]==flag],key=lambda r:-r[1])
    print(f'## {title}：{len(L)} 人\n\n| 角色 | 档 | 主招 | 主招吃什么 | 原武器 | 法杖／书 | 比 | 配对种子 | 法杖下峰值招 | 采用值 | 采用的种子数 | 不含再释放 |\n|---|---|---|---|---|---|---|---|---|---|---|---|')
    for mg,x,a,o,n,sk,k2,w,c,no,nn in L:
        u=use[a][1]; print(f"| {a} {ACT.get(a,a)} | {tier[a]} | {sk[1].strip()} | {fm(w)} | {o:.1f} | {n:.1f} | {x:.2f} | {c} | {'同' if k2==sk else k2[1].strip()} | **{med(u,lambda r:val(r,a)):.1f}** | {len(u)} | {format(med(u,base),'.1f') if a in AGAIN else '—'} |")
    print()
bad=[r for r in rows if not r[0] and r[1]>1.05]; print('按规则用原武器、但法杖配对后高 5% 以上的人（规则可能漏判，列出来不采用）：'+('、'.join(f'{ACT.get(r[2])} {r[3]:.1f}→{r[4]:.1f}' for r in bad) or '无'))
bad=[r for r in rows if r[0] and r[1]<.95]; print('按规则用法杖、但配对后低 5% 以上的人：'+('、'.join(f'{ACT.get(r[2])} {r[3]:.1f}→{r[4]:.1f}' for r in bad) or '无'))
print('\n## 各档（不含 146；采用值＝每人一把武器的全部种子中位）\n')
D={'原武器':{a:med(s,lambda r:val(r,a)) for a,s in old.items()},'采用':{a:med(u[1],lambda r:val(r,a)) for a,u in use.items()},'采用·去再释放':{a:(med(u[1],base) if a in AGAIN else med(u[1],lambda r:val(r,a))) for a,u in use.items()}}
EX={107,175,176,177}
for nm,d in D.items():
    print(f'### {nm}\n')
    tp={}
    for t,(lo,hi) in LIM.items():
        L=sorted([a for a in d if tier[a]==t and a!=146],key=lambda a:-d[a]); tp[t]=L
        ov=[a for a in L if d[a]>hi]; print(f"- {t} {len(L)} 人：中位 {st.median(d[a] for a in L):.1f}；超 {hi} 的 {len(ov)} 人："+'、'.join(f'{ACT.get(a,a)} {d[a]:.1f}' for a in ov))
    s,w=tp['超强者'],tp['弱者']; s2=[a for a in s if a not in EX]
    print(f"- 超÷弱 {d[s[0]]/d[w[0]]:.2f}（{ACT[s[0]]}÷{ACT[w[0]]}）；去四名辅助 {d[s2[0]]/d[w[0]]:.2f}（{ACT[s2[0]]}÷{ACT[w[0]]}）\n")
print('## 补到 10 个种子的人逐种子（法杖／书，等效）\n')
for a in sorted(new):
    if len(new[a])>3: print(f"- {a} {ACT[a]}（{len(new[a])} 种子）："+'／'.join(f'{val(new[a][s],a):.0f}' for s in sorted(new[a]))+(f"；抽中再释放 {sum(len(r['segments'])>r['segs_base'] for r in new[a].values())} 个种子" if a in AGAIN else ''))
g=load(glob.glob(H+'/法杖180_r2/s*.json')).get(180,{})
if g: print(f"- 180 五条悟（放开法杖，只在测试进程里，{len(g)} 种子）："+'／'.join(f'{val(g[s],180):.0f}' for s in sorted(g))+f"；中位 {med(g,lambda r:val(r,180)):.1f}")
print('\n## 和 R1 漏参数旧批比（种子 1～3 中位）\n')
same=0
for a in sorted(new):
    f=lambda d:st.median(val(d[a][s],a) for s in (1,2,3) if s in d[a]) if any(s in d.get(a,{}) for s in (1,2,3)) else None
    x,y=f(r1),f(new)
    if x is not None and abs(x-y)<.05: same+=1
    else: print(f"- {a} {ACT[a]}：{'没出数' if x is None else format(x,'.1f')} → {y:.1f}")
print(f'- 其余 {same} 人不变')
