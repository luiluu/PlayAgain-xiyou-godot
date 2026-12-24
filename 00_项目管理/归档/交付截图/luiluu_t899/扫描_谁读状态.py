import re,json
exec(open('04_验证/本地结果/t899/scan.py').read())
ids=[345,266,935,467,110,122,121,123,964,965,966,967,950,1030,1049,1597,2168,2174,1771,1789,1770,1142,1062,471,58,59,76,126,1027,954,955,956,1599,237,109,108,1663,1672,1673,1674,1676,1677,1679,2,235,115,116,2720,957,959]
def nums(x,acc,key=''):
    if isinstance(x,dict):
        for k,v in x.items():
            if not k.startswith('_') and k not in('desc','name','mult','per','cap','turns'): nums(v,acc,k)
    elif isinstance(x,list):
        for v in x: nums(v,acc,key)
    elif isinstance(x,(int,float)) and ('state' in key or key in('extend','consume','ids','remove')): acc.add(int(x))
ref={}
for sec in('actors','skills','gear','attack_line'):
    for k,v in R[sec].items():
        a=set();nums(v,a)
        for i in a: ref.setdefault(i,[]).append(sec[0]+k)
def notes(D): 
    return {k:re.sub(r'(?i)(add|remove)[_ ]state [\d, ]+','',r.get('note','')) for k,r in D.items()}
NS,NT=notes(S),notes(ST)
WA={n:{str(r['id']):r.get('note','') for r in json.load(open(f'01_Godot工程/modes/xiyou/generated/db/{n}.json')) if r} for n in('Weapons','Armors')}
ces=json.dumps(CE)
for i in ids:
    p=re.compile(r'(?:includes|StateAffected|removeState|addState|stateTurns|getStateCounter\w*|<\w+State\w*:?)\(? ?%d\b'%i)
    sc=[k for k,r in S.items() if any(re.search(r'\b%d\b'%i,str(e[0])) for q in (r.get('yepSeq') or {}).values() if isinstance(q,list) for e in q if str(e[0]).lower().startswith(('if','else')))]
    print(i,ST.get(str(i),{}).get('name'),'|表',ref.get(i,[])[:8],'|技',[k for k,n in NS.items() if p.search(n)][:6],'|态',[k for k,n in NT.items() if p.search(n)][:6],'|装',[a[0]+k for a in WA for k,n in WA[a].items() if p.search(n)][:5],'|序列条件',sc[:8],'|CE',[k for k,c in CE.items() if re.search(r'includes\(%d\)|StateAffected\(%d\)'%(i,i),json.dumps(c))][:4])
