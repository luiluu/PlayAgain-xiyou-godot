import json,re
L=lambda f:json.load(open(f))
s=L('04_验证/本地结果/t899/Skills.json'); s={int(r['id']):r for r in (s.values() if isinstance(s,dict) else s) if r}
t=L('01_Godot工程/modes/xiyou/tianqi_data/skill_rework.json')
C={c['id']:c for c in L('01_Godot工程/modes/xiyou/generated/db/CommonEvents.json') if c}
ids={int(i) for k,v in t.items() if k in('skills','new_skills') and isinstance(v,dict) for i in v if i.isdigit()}
def ops(c,seen):
    if c in seen or c not in C: return []
    seen.add(c); o=[]
    for x in C[c]['list']:
        k=int(x['code']);p=x['parameters']
        if k==117:o+=ops(int(p[0]),seen)
        if k in(311,312,313,314,315,316,317,318,326,331,332,333,334,335,336,337,342): o.append((c,k,p))
        if k in(355,655) and re.search(r'addState|addParam|gainHp|gainMp|gainTp|setHp|setTp|removeState|addBuff',str(p)): o.append((c,k,p))
    return o
for i in sorted(ids&set(s)):
    r=s[i]
    ce={int(e['dataId']) for e in r.get('effects',[]) if int(e['code'])==44}
    for c in ce:
        o=ops(c,set())
        if o: print(i,r['name'],'角色',t['skills'].get(str(i),{}).get('actor'),'CE',c,len(o),str(o[:8])[:420]); 
