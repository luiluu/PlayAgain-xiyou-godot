import json,re,sys
O='04_验证/本地结果/t899/'
S=json.load(open(O+'Skills.json'));ST=json.load(open(O+'States.json'))
R=json.load(open('01_Godot工程/modes/xiyou/tianqi_data/skill_rework.json'))
CE={c['id']:c for c in json.load(open('01_Godot工程/modes/xiyou/generated/db/CommonEvents.json')) if c}
BE='01_Godot工程/modes/xiyou/'
CMD=re.compile(r'(?i)^(ADD[_ ]STATE|REMOVE[_ ]STATE)\s+[\d, ]+|^(HP|MP|TP) |^(ADD|REMOVE) .* (BUFF|DEBUFF)|^COMMON EVENT|^CHANGE (VAR|SWITCH)|^(EVAL|SCRIPT)|COOLDOWN|ACTION TIMES|FORCE')
def cmds(r):
    out=[]
    q=r.get('yepSeq') or {}
    for ph in ('setup','whole','target','follow','finish'):
        stack=[]
        for e in q.get(ph,[]):
            n=str(e[0]);a=e[1] if len(e)>1 else []
            u=n.strip()
            if re.match(r'(?i)if ',u): stack.append(u[3:]);continue
            if re.match(r'(?i)else',u): 
                if stack: stack[-1]='NOT/ELSE '+stack[-1]+(' '+u if len(u)>5 else '')
                continue
            if u.lower()=='end': 
                if stack: stack.pop()
                continue
            if CMD.search(u): out.append((ph,u,a,list(stack)))
    return out
P=['生命','魔法','攻','防','魔攻','魔防','敏','幸']
XP=['命中','闪避','暴击','暴闪','魔闪','魔反','反击','HP再生','MP再生','TP再生']
SP=['仇恨','防御率','回复率','药理','MP耗','TP蓄','物伤率','魔伤率','地形','经验']
def st(i):
    r=ST.get(str(i))
    if not r: return f'{i}?'
    t=[]
    for x in r.get('traits',[]):
        c,d,v=int(x['code']),int(x['dataId']),x['value']
        n={11:f'元素{d}受×',13:f'状态{d}率×',21:(P[d] if d<8 else str(d))+'×',22:(XP[d] if d<10 else str(d))+'+',23:(SP[d] if d<10 else str(d))+'×',31:f'攻击元素{d} ',32:f'攻附状态{d}+',61:'行动次数+',62:f'特殊旗{d} '}.get(c,f'c{c}/{d} ')
        t.append(f'{n}{v:g}')
    n=re.sub(r'(?s)<StateNote>.*?</StateNote>','',r.get('note',''))
    n=re.sub(r'\s+',' ',n)
    sn=re.search(r'(?s)<StateNote>(.*?)</StateNote>',r.get('note',''))
    f='表' if str(i) in R['states'] else '原'
    return f"{i}「{r.get('name')}」[{f}] 回合{r.get('minTurns')}/auto{r.get('autoRemovalTiming')} 限{r.get('restriction')} {','.join(t)} | {n[:330]} | 说明:{(sn[1].strip().replace(chr(10),'/')[:140] if sn else '-')}"+(f" | eff:{json.dumps(r['effects'],ensure_ascii=False)[:260]}" if r.get('effects') else '')
def desc(r):
    n=r.get('note','')
    m=re.findall(r'(?s)<(?:Skill ?Help|Info Text[^>]*|Help Description|Custom Description)>(.*?)</',n)
    return ' / '.join(x.strip().replace('\n',' / ') for x in m)
def card(r):
    n=r.get('note','')
    L=re.findall(r'<pos=APs text=(.*?) size=',n)
    return [re.sub(r'\\c\[\d+\]','',x) for x in L if x.startswith('\\c')]
def effs(r):
    o=[]
    for e in r.get('effects',[]):
        c,d=int(e['code']),int(e['dataId'])
        o.append({21:f'挂{d}{ST.get(str(d),{}).get("name","")}@{e["value1"]:g}',22:f'解{d}',44:f'CE{d}{CE.get(d,{}).get("name","")}',43:f'学{d}',11:f'HP{e["value1"]:g}/{e["value2"]:g}',12:f'MP{e["value1"]:g}/{e["value2"]:g}',13:f'TP{e["value1"]:g}'}.get(c,f'e{c}/{d}/{e["value1"]:g}'))
    return o
NM=json.load(open('01_Godot工程/modes/xiyou/tianqi_data/actor_names.json'))
