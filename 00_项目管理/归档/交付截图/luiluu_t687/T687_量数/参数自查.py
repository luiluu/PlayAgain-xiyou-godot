#!/usr/bin/env python3
"""T687 R2 自查：把 jobs*.txt 里每条量数命令的参数拆开逐条对照，同一批（同输出目录＋同场景）互相比，再和基准口径比；并核「命令点名的人」是否都出了数。
输出 参数自查_输出.md。只读命令单和已有 JSON。重复登记的命令（续跑清单）按输出文件去重，参数不同会报出来。"""
import glob,json,os,re
from collections import defaultdict,OrderedDict
H=os.path.dirname(os.path.abspath(__file__)); os.chdir(H)
J=OrderedDict(); clash=[]
for f in sorted(glob.glob('jobs*.txt'),key=os.path.getmtime):
    for l in open(f,encoding='utf-8'):
        p=l.rstrip('\n').split('\t')
        if len(p)<3 or l.startswith('#'): continue
        k=p[1]; v=(p[2].split('/')[-1][:-5],tuple(p[3:]))
        if k in J and J[k][1]!=v: clash.append((k,J[k][0],f))
        J[k]=(f,v)
COMMON=['--tier=all','--book-build=lianyu','--noisy','--force-all-tiers']
def opt(a,n):
    for x in a:
        if x.startswith(n+'='): return x.split('=',1)[1]
G=defaultdict(list)
for k,(f,(sc,a)) in J.items():
    G[(k.split('/')[0],sc)].append((k,f,a))
print('# T687 量数命令参数自查（脚本输出）\n')
print(f'命令单 {len(glob.glob("jobs*.txt"))} 份，去重后 {len(J)} 条；同一输出登记过两次而参数不同：{clash or "无"}\n')
print('## 一、峰值探针逐条（t687_peak_probe）\n\n基准：`--tier=all --book-build=lianyu --noisy --force-all-tiers`（职级、炼狱配装 75 级 35 层由 lianyu 定，各条一样），`--cap-nine` 0＝拆顶、1＝旧顶。\n')
print('| 输出 | 种子 | 旧顶 | 点名人数 | 出数人数 | 没出数的人 | 武器 | 多出来的参数 | 缺的参数 |\n|---|---|---|---|---|---|---|---|---|')
nmiss=0
for k,(f,(sc,a)) in J.items():
    if sc!='t687_peak_probe': continue
    ac=[int(x) for x in opt(a,'--actors').split(',')]
    have='—'; no=''
    if os.path.exists(k+'.json'):
        r={x['actor'] for x in json.load(open(k+'.json'))['rows'] if 'peak' in x}; have=str(len(r&set(ac))); no='、'.join(str(x) for x in ac if x not in r)
    else: have='没有 JSON'
    miss=[c for c in COMMON if c not in a]; nmiss+=bool(miss)
    ext=[x for x in a if x not in COMMON and not x.startswith(('--out','--actors','--seed','--cap-nine'))]
    wp='法杖／书' if '--mat-weapon' in a else ('放开法杖' if '--staff-180' in a else '探针默认')
    print(f"| {k} | {opt(a,'--seed')} | {opt(a,'--cap-nine')} | {len(ac)} | {have} | {no} | {wp} | {' '.join(ext)} | {'**'+' '.join(miss)+'**' if miss else '无'} |")
print(f'\n缺参数的共 {nmiss} 条。\n')
print('## 二、其它量数台，同一批里参数列开比\n\n| 批 | 场景 | 条数 | 档位/对象 | 层 | 种子 | 每档队数 | 回合上限 | 模式 | 其它 |\n|---|---|---|---|---|---|---|---|---|---|')
for (d,sc),L in G.items():
    if sc=='t687_peak_probe': continue
    c=lambda n:'；'.join(sorted({(opt(a,n) or '缺省') for _,_,a in L}))
    two=lambda n:'；'.join(sorted({f"{opt(a,'--templates') or ''}:{opt(a,n) or '缺省'}" for _,_,a in L})) if sc=='t687_recount_bench' else c(n)
    known=('--templates','--floors','--seeds','--teams','--max-turns','--modes','--out','--tag','--ids','--actors','--key','--actors-only')
    oth='；'.join(sorted({x for _,_,a in L for x in a if not x.startswith(known)})) or '—'
    who=c('--templates') if sc=='t687_recount_bench' else (f"{len({i for _,_,a in L for i in (opt(a,'--ids') or opt(a,'--actors') or opt(a,'--actors-only') or '').split(',') if i})} 人" if sc!='t687_weapon_bench' else c('--key')+'／'+c('--actors-only'))
    print(f"| {d} | {sc} | {len(L)} | {who} | {c('--floors')} | {c('--seeds')} | {two('--teams')} | {two('--max-turns')} | {c('--modes')} | {oth} |")
