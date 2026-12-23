#!/usr/bin/env python3
"""T687：T815（苍龙破晓移出抽取池）合进 main 后，五档基准队按新池重抽。寻常 X／艰险 A／九死 B 三档每档 3 队 × 种子 1～3（五档_新池/），
炼狱 C、证道 D 新旧池同队同结果（复核_合并后 逐场比过，只有助力位记录名不同），沿用 五档_浸染/。全部是「叠满、拆顶、浸染开」口径。
艰险 31～34 层取首跑日志（会话中断，jinran_A_31到35部分.log；日志顺序＝JSON 顺序，已用寻常档核过），35／36 层取 jinran_A3536.json；
35 层首跑已出的 24 场与补跑逐场比对，打印不同场数。"""
import json,os,statistics as st
H=os.path.dirname(os.path.abspath(__file__)); P=lambda *a:os.path.join(H,*a)
NAME={'X':'寻常','A':'艰险','B':'九死','C':'炼狱','D':'证道'}
def jcases(f,t):
    r=json.load(open(P(f)))['results'][t]
    return r, [dict(f=fl,team=c['team_idx'],s=c['seed'],line=c['line'],state=c['state'],turns=c['turns'],aborted=c.get('aborted',False)) for fl in sorted(r['floors']) for c in r['floors'][fl]['cases']]
def logcases(f):
    L=[dict(x.split('=',1) for x in l.strip().split('|')[1:]) for l in open(P(f)) if l.startswith('T687_CASE')]
    out=[];prev=None;team=-1;seen={}
    for l in L:
        k=(l['f']); seen.setdefault(k,[]).append(l)
    for fl,ls in seen.items():
        per=3 if fl in('31','32','33','34') else 12
        for i,l in enumerate(ls): out.append(dict(f=fl,team=i//per,s=int(l['s']),line=l['line'],state=l['state'],turns=int(l['turns']),aborted=l['state']=='aborted'))
    return out
data={}; teams={}
for t in 'XB':
    r,c=jcases(f'五档_新池/jinran_{t}.json',t); data[t]=c; teams[t]=r['teams']
r,c35=jcases('五档_新池/jinran_A3536.json','A'); teams['A']=r['teams']
old=logcases('五档_新池/jinran_A_31到35部分.log')
key=lambda x:(x['f'],x['team'],x['s'],x['line'])
m={key(x):x for x in c35}; ov=[x for x in old if x['f']=='35']
print('艰险 35 层首跑', len(ov), '场与补跑不同', sum(1 for x in ov if (m[key(x)]['state'],m[key(x)]['turns'])!=(x['state'],x['turns'])))
data['A']=[x for x in old if x['f'] in('31','32','33','34')]+c35
for t,f in (('C','五档_浸染/jinran_C.json'),('D','五档_浸染/jinran_D.json')):
    r,c=jcases(f,t); data[t]=c; teams[t]=r['teams']
print('\n队伍：'); 
for t in 'XABCD': print(NAME[t], '；'.join(f"{'、'.join(map(str,x.get('names',[])))}＋助力 {x.get('helper_name')}" for x in teams[t]))
print('\n| 档 | 层 | 胜／场（回合中位） | 中止 |\n|---|---|---|---|')
tot=[0,0,0]
for t in 'XABCD':
    for fl in ('31','32','33','34','35','36'):
        cs=[x for x in data[t] if x['f']==fl]; w=sum(x['state']=='won' for x in cs); ab=sum(x['aborted'] for x in cs)
        tot[0]+=w; tot[1]+=len(cs); tot[2]+=ab
        print(f"| {NAME[t]} | {fl} | {w}/{len(cs)}（{st.median([x['turns'] for x in cs]):g}） | {ab} |")
print(f"| **合计** | | **{tot[0]}/{tot[1]}** | {tot[2]} |")
print('\n按队（胜／场）：')
for t in 'XAB':
    print(NAME[t], [f"队{i}: {sum(x['state']=='won' for x in data[t] if x['team']==i)}/{sum(1 for x in data[t] if x['team']==i)}" for i in range(3)])
print('\n按种子（胜／场）：')
for t in 'XAB':
    print(NAME[t], [f"种子{s}: {sum(x['state']=='won' for x in data[t] if x['s']==s)}/{sum(1 for x in data[t] if x['s']==s)}" for s in (1,2,3)])
