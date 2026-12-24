"""能放却从不被选：每人每招把各场次数加起来。用法 seen.py merged.json [--ai off]"""
import json,sys,collections
sys.argv=[sys.argv[0]]+sys.argv[1:]
exec(open(__import__('os').path.join(__import__('os').path.dirname(__file__), '汇总.py')).read().split("def stat")[0].replace("sys.argv[1:]","sys.argv[1:2]"))
S=json.load(open(G+'Skills.json')); S=S if isinstance(S,list) else list(S.values()); SN={s['id']:s['name'] for s in S if s}
T=collections.defaultdict(lambda:[0,0,0.0,0.0])
for r in rows:
    for k,(a,b,c,d) in r['seen'].items():
        t=T[(r['ai'],r['actor'],int(k))]; t[0]+=a;t[1]+=b
        if c>t[2]: t[2]=c;t[3]=d
out={}
for (v,a,k),t in T.items(): out.setdefault((a,k),{})[v]=t
n=collections.Counter()
for (a,k),d in sorted(out.items()):
    o,b=d.get('off'),d.get('base')
    st=lambda x: x and x[0]>=4 and x[1]==0
    n['off从不']+=bool(st(o)); n['base从不']+=bool(st(b)); n['修好']+=bool(st(o) and b and b[1]>0); n['新掉']+=bool(st(b) and o and o[1]>0)
    if (st(o) or st(b)) and k>2: print(a,name(a),k,SN.get(k,'?'),'改前',o,'改后',b,sep='\t')
print(dict(n))
