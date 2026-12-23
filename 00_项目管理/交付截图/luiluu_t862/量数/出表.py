# 交付单两张表和「出线点名」：python3 出表.py。数据来源见交付单「量数」。
import statistics as S
from 分析 import load
A={k:v for k,v in load('learn').items() if k[0] not in(56,88)}
A.update(load('learn56')); B=load('learnb'); A.update(B)
for k,v in load('learn3').items(): A[k]=dict(sorted({**A.get(k,{}),**v}.items()))
R=load('r'); A.update(R)
N={**load('none'),**load('noneb')}; T=load('team')
sel=[(21,4893),(21,4507),(79,2836),(79,2837),(79,4374),(79,4383),(79,10722),(79,10723),(148,10536),(148,10539),(148,10540),(148,10528),(149,9954),(149,9956),(149,9959),(149,9962),(149,9963),(149,9960),(56,2092),(56,5494),(45,1188),(82,4938),(85,7313),(85,7327),(88,5888),(88,5890),(88,10725),(1,3632),(1,4751)]
for a in (3,7,8,9,10,11,73,108):
    c=sorted([k for k in A if k[0]==a],key=lambda k:-S.median(A[k].values()))[:2 if a==3 else 1]; sel+=[k[:2] for k in c]
idx={k[:2]:k for k in A}
o=['| 角色 | 招 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 中位 | 均值 | 标准差 | 学/没学（同种子） |','|'+' --- |'*16]
for s in sel:
    k=idx[s]; v=A[k]; n=N.get(k,{}); c=[x for x in v if x in n and n[x]>0]
    r='%.2f'%S.median([v[x]/n[x] for x in c]) if c else '—'
    if s[0] in(45,82,85): r='自带，无对照'
    o.append('| %d | %d %s | %s | %.0f | %.0f | %.0f | %s |'%(s[0],s[1],k[2],' | '.join('%.0f'%v[i] if i in v else '没跑' for i in range(1,11)),S.median(v.values()),S.mean(v.values()),S.pstdev(v.values()),r))
t=['| 角色 | 主招 | 没学 | 只学自己的 | 全拿满（种子 1～3） | 全拿满/只学自己的 | 全拿满/没学 |','|'+' --- |'*7]
W=load('team_压数前')
med=lambda a,b:S.median(a[x]/b[x] for x in (1,2,3))
for s in [(1,3632),(1,1233),(88,5888),(88,10725),(148,10540),(148,10536)]:
    k=idx[s]; f=lambda d:' / '.join('%.0f'%d[k][x] for x in (1,2,3))
    t.append('| %d | %s | %s | %s | %s | ×%.2f | ×%.2f（压数前 ×%.2f） |'%(s[0],k[2],f(N),f(A),f(T),med(T[k],A[k]),med(T[k],N[k]),med(W[k],N[k])))
if __name__=='__main__':
    print('\n'.join(o+['']+t+['','出线（弱者 125、强者 225；108 是超强者，不判）：']))
    for k,v in sorted(A.items()):
        if k[0]==108: cap=1e9
        else: cap=225 if k[0] in(1,45,82,85,148,149) else 125
        if max(v.values())>cap: print(k,'中位 %.0f'%S.median(v.values()),'中位出线' if S.median(v.values())>cap else '只有个别种子出线','出线 %d/%d 颗'%(sum(x>cap for x in v.values()),len(v)),'没学 '+'/'.join('%.0f'%x for x in N[k].values()) if k in N else '')
