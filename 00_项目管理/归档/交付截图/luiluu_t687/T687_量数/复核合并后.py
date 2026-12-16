#!/usr/bin/env python3
"""T687：合进 main 68ad83b3a 后的抽样复跑（复核_合并后/）与合并前量数逐场、逐人比。"""
import json,os,glob
H=os.path.dirname(os.path.abspath(__file__)); P=lambda *a:os.path.join(H,*a); J=lambda *a:json.load(open(P(*a)))
def cases(f): return {(fl,c['team_idx'],c['seed'],c['line']):c for v in f['results'].values() for fl,fv in v['floors'].items() for c in fv['cases']}
tot=dif=0
for t in 'XABCD':
    A,B=cases(J('五档_浸染',f'jinran_{t}.json')),cases(J('复核_合并后',f'jinran_{t}.json'))
    ks=[k for k in B if k in A]; d=[k for k in ks if A[k]!=B[k]]; tot+=len(ks); dif+=len(d)
    print('基准队',t,'复跑',len(B),'场，可比',len(ks),'不同',len(d))
    for k in d:
        a,b=A[k],B[k]; print('  ',k,{x:(a.get(x),b.get(x)) for x in b if a.get(x)!=b.get(x)} if len(d)<6 else [(x[x.keys().__iter__().__next__()] if 0 else (x.get('state'),x.get('turns'),round(sum(x['dealt'].values())))) for x in(a,b)])
print('基准队合计 可比',tot,'不同',dif)
old={r['actor']:r for i in range(1,5) for r in J('拆顶木桩',f'p{i}.json')}
for r in J('复核_合并后','dummy.json'):
    o=old[r['actor']]; print('木桩',r['actor'],'同' if all(r[k]==o[k] for k in('cap','uncap','acts')) else ('不同',o['cap'],r['cap'],o['uncap'],r['uncap']))
