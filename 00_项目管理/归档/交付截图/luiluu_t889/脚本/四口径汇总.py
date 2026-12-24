import json,sys,glob,collections,statistics as st
T={'超强者':[95,107,108,122,152,163,167,169,171,172,173,179],'强者':[162,158,45,59,82,102,104,106,131,150,170,124],'弱者':[57,78,66,10,17,27,39,61,65,74,76,86]}
G='03_再刷重制_Godot/01_Godot工程/modes/xiyou/'
A={x['id']:x['name'] for x in json.load(open(G+'generated/db/Actors.json')) if x}
rows={}
def walk(j):
    if isinstance(j,dict):
        if 'rows' in j:
            for r in j['rows']: rows[(r['actor'],r['floor'],r['seed'])]=r
        else:
            for v in j.values(): walk(v)
    elif isinstance(j,list):
        for v in j: walk(v)
for p in sys.argv[2:]: walk(json.load(open(p)))
C=['main','fold','res','kinds']; N={'main':'main','fold':'1223c','res':'新公式','kinds':'再加归类'}
d=collections.defaultdict(lambda:collections.defaultdict(list))
for r in rows.values():
    for c in C: d[(r['actor'],r['floor'])][c].append((r['seed'],r[c]))
F=sorted({k[1] for k in d}); med=st.median
def m(a,f,c,i=0): return med([x[1][i] for x in d[(a,f)][c]]) if (a,f) in d else None
o=[];w=o.append
w('## 打出：三档中位（每人先取 10 种子中位，再取档内中位）\n\n| 层 | 档 | '+' | '.join(N[c] for c in C)+' | 新公式÷1223c | 归类÷新公式 |\n| --- '*1+'| --- '*7+'|')
rat=lambda x,y:x/y if y else float('nan')
def pr(a,f,c,c0,i=0):  # 同种子先比，再取中位
    p=dict(d[(a,f)][c]); q=dict(d[(a,f)][c0]); return med([rat(p[s][i],q[s][i]) if q[s][i] else 1.0 for s in p])
for f in F:
    md={}
    for t,ids in T.items():
        v={c:med([m(a,f,c) for a in ids if (a,f) in d]) for c in C}; md[t]=v
        w('| %d | %s | %s | %.2f | %.2f |'%(f,t,' | '.join('%.0f'%v[c] for c in C),med([pr(a,f,'res','fold') for a in ids if (a,f) in d]),med([pr(a,f,'kinds','res') for a in ids if (a,f) in d])))
    w('| %d | 超÷弱 | %s | | |'%(f,' | '.join('%.2f'%rat(md['超强者'][c],md['弱者'][c]) for c in C)))
w('\n## 逐人：相对 1223c（各层中位比）\n\n| 档 | 人 | '+' | '.join('%d 层 公式／归类'%f for f in F)+' |\n| --- | --- |'+' --- |'*len(F))
big=[]
for t,ids in T.items():
    for a in ids:
        cs=[]
        for f in F:
            if (a,f) not in d: cs.append('没量'); continue
            x=pr(a,f,'res','fold'); y=pr(a,f,'kinds','fold'); cs.append('%+.0f%%／%+.0f%%'%(x*100-100,y*100-100))
            if abs(y-1)>.15 or abs(x-1)>.15: big.append((a,f,x,y))
        w('| %s | %d %s | %s |'%(t,a,A[a],' | '.join(cs)))
K={'纯物攻':[95,163,173,162,57,152],'物攻带生命':[122,169,171,172],'纯魔攻':[167,158,78,66],'魔攻带魔法上限、双攻':[108,124,179],'敏捷':[59,106,150,10],'幸运':[45,82,61],'敏捷＋幸运':[17,65,76],'生命':[107,104,170,27],'防御':[102,131,39,74],'六项都吃':[86]}
assert sorted(sum(K.values(),[]))==sorted(sum(T.values(),[]))
w('\n## 按吃哪项属性看：新公式＋归类 相对 1223c 和 main（组内每人先取同种子比值中位，再取组内中位；括号里是组内最低～最高）\n\n| 主要吃 | 人数 | '+' | '.join('%d 层 对 1223c'%f for f in F)+' | '+' | '.join('%d 层 对 main'%f for f in F)+' |\n| --- | --- |'+' --- |'*(2*len(F)))
for g,ids in K.items():
    cs=[]
    for c0 in ('fold','main'):
        for f in F:
            v=[pr(a,f,'kinds',c0)*100-100 for a in ids]; cs.append('%+.0f%%（%+.0f～%+.0f）'%(med(v),min(v),max(v)))
    w('| %s | %d | %s |'%(g,len(ids),' | '.join(cs)))
w('\n## 挨打（5 种防守位，每回合；相对 1223c）\n\n| 人 | '+' | '.join('%d 层 main→1223c→新公式→归类'%f for f in F)+' |\n| --- |'+' --- |'*len(F))
for a in (102,107,27,131,78): w('| %d %s | %s |'%(a,A[a],' | '.join('→'.join('%.0f'%m(a,f,c,1) for c in C) if (a,f) in d else '没量' for f in F)))
al=[]
for f in F:
    v=[(pr(a,f,'res','fold',1),pr(a,f,'kinds','fold',1)) for t in T for a in T[t] if (a,f) in d and m(a,f,'fold',1)]
    al.append('%d 层 公式 %.2f、归类 %.2f'%(f,med([x[0] for x in v]),med([x[1] for x in v])))
w('\n36 人挨打÷1223c 的中位：'+'；'.join(al)+'。')
w('\n## 变动超过 15%% 的（%d 处）\n'%len(big)); w('、'.join('%d %s %d 层 %+.0f%%／%+.0f%%'%(a,A[a],f,x*100-100,y*100-100) for a,f,x,y in big))
open(sys.argv[1],'w').write('\n'.join(o)+'\n'); print('\n'.join(o))
import csv
with open(sys.argv[1].replace('.md','_逐种子.csv'),'w',newline='',encoding='utf-8') as fh:
    c=csv.writer(fh); c.writerow(['角色号','名字','层','种子']+[N[x]+k for x in C for k in ('·每回合打出','·每回合挨打')]+['百分比伤害按真实血量重打'])
    for (a,f,s_),r in sorted(rows.items()): c.writerow([a,A[a],f,s_]+[r[x][i] for x in C for i in (0,1)]+['是' if len(r['fold'])>3 and r['fold'][3]==1 else ''])
