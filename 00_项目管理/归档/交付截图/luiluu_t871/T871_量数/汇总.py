import json,statistics as st,sys,os
from collections import defaultdict
# 用法：先解开 原始数据.tar.xz，再 python3 汇总.py 峰值批(逗号隔开) 首领批 木桩批 量数目录
R=sys.argv[4].rstrip('/')+'/'
def jobs(n):
    f=R+n+'/merged.json'
    if not os.path.exists(f): return
    d=json.load(open(f)); J=d['jobs']; print('##',n,d.get('head','')[:9],len(J),'ok',sum(bool(j['ok']) for j in J.values()),'err',sum(j.get('errors') or 0 for j in J.values()))
    for j in J.values():
        if j['ok']: yield j
def md(x): return st.median(x) if x else 0
pk=sys.argv[1].split(','); boss=sys.argv[2].split(','); foes=sys.argv[3].split(',')
P=defaultdict(dict); SK=defaultdict(lambda:defaultdict(list)); W=defaultdict(set)
for n in pk:
    for j in jobs(n):
        for d in j['result'].values():
            for r in d['rows']:
                k=(r['actor'],str(j['each'].get('on',j['each'].get('mode','新')))); m=r['peak']/4000; W[k].add((round(r['atk']),round(r['mat'] if 'mat' in r else 0)) if len(W[k])<1 else list(W[k])[0])
                L=r.get('lianyu') or {}
                for q in('cast_peaks','forced_main'):
                    for c in L.get(q,[]): SK[k][c['skill']].append(c['peak']/4000)
                for c in d.get('event_casts',[]):
                    v=max([(b+e)/4000 for b,e,h in zip(c['base'],c['ev'],c['hits']) if h] or [0])
                    if v: SK[k]['事%d'%c['skill']].append(v); m=max(m,v)
                P[k][j['seed']]=m
for k in sorted(P): x=P[k]; print(k,'中位 %.1f [%.0f~%.0f] n%d'%(md(x.values()),min(x.values()),max(x.values()),len(x)),[round(x[s]) for s in sorted(x)],'| '+'  '.join('%s:%.0f'%(s,md(v)) for s,v in sorted(SK[k].items(),key=lambda z:-md(z[1]))[:6]))
B=defaultdict(dict)
for n in boss:
    for j in jobs(n):
        for f in j['result'].values():
            for r in f:
                a=int(r['case'][1:]); B[a,r['mode'],r['floor']][r['seed']]=r
for k in sorted(B):
    x=B[k]; o=[x[s] for s in sorted(x)]
    c=defaultdict(int)
    for r in o:
        for z,v in r['casts'].items():
            if z.startswith('%d:'%k[0]): c[z.split(':')[1]]+=v
    print(k,'每回合万',[round(r['focus_dpt']/4000,1) for r in o],'奶',[round(r.get('heal',0)/1000) for r in o],'回合',[('胜' if r['won'] else '')+str(r['turns']) for r in o],'倒',[r['deaths'] for r in o],dict(sorted(c.items(),key=lambda z:-z[1])[:6]))
for n in foes:
    for j in jobs(n):
        for d in j['result'].values():
            for r in d['rows']: print(r['actor'],j['each']['mode'],{f:([round(v/4000,1) for v in r[f]]) for f in('f1','f3') if f in r},r.get('wtype'))

for n,t in(('t871-r2p99','小明 唐门の屌丝'),('t871-r2w21d','御风术 木桩'),('t871-r2w21b','御风术 首领')):
    A=defaultdict(dict)
    for j in jobs(n):
        for d in j['result'].values():
            for b in (d if isinstance(d,list) else [d]):
                for r in b['rows']:
                    if 'on' in r: A['开÷关'][r['seed']]=r['on']['own']/r['off']['own']; A['关 万'][r['seed']]=r['off']['own']/4000; A['开 万'][r['seed']]=r['on']['own']/4000
                    else: A[j['each']['wear']][j['seed']]=r['peak']/4000
    for k,x in A.items(): print(t,k,'中位 %.2f'%md(x.values()),[round(x[i],2) for i in sorted(x)])
