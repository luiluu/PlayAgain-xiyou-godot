import json,glob,re,statistics
exec(open('r2base.py').read())
def load2(pat):
    o={}
    for g in glob.glob(pat):
        s=int(re.search(r's(\d+)_',g.split('/')[-1]).group(1))
        for r in json.load(open(g))['rows']:
            if 'peak' in r: o.setdefault(r['actor'],{})[s]=r
    return o
aft=load2('改后/s*_*.json'); bef=load2('改前/s*_*.json')
names={162:'诛仙',153:'惠惠',120:'希格雯',182:'咩咩子',28:'桑克莱',32:'涅斐莉',4:'窃格瓦拉',107:'钟离',175:'谷雨',180:'五条悟'}
med=statistics.median
for a in names:
    v=[aft[a][s]['peak']/4e3 for s in sorted(aft.get(a,{}))]
    b=base(a); bv=[b[s]['peak']/4e3 for s in sorted(b)]
    bb=[bef[a][s]['peak']/4e3 for s in sorted(bef.get(a,{}))]
    sk={}
    for s in aft.get(a,{}): k=aft[a][s].get('skill_name'); sk[k]=sk.get(k,0)+1
    print(names[a],a,'n',len(v),'改后中位',round(med(v),1),'范围',round(min(v)),round(max(v)),'R2改前中位',round(med(bv),1),'改前复跑s1-3',[round(x) for x in bb],'R2 s1-3',[round(x) for x in bv[:3]],sk)
