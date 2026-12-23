#!/usr/bin/env python3
"""T867 批次表 → jobs.txt。先种子 1～3 峰值，再首领 now／old，再拆账，最后种子 4～10 峰值；头两条是冒烟。"""
import pathlib
H = pathlib.Path(__file__).resolve().parent
Q = H.parents[1] / 'luiluu_t687/T687_量数/峰值/actors.txt'
# 141 女儿国王、161 胡桃停用没量；22 个主招吃魔攻的发法杖／书（T687 3.6 节）；93 分两支另量；180 探针自己就发法杖
MAT = [16, 34, 40, 46, 71, 73, 77, 78, 82, 84, 85, 89, 96, 98, 99, 100, 118, 124, 127, 128, 153, 158]
ids = sorted(int(x) for l in open(Q) for x in l.strip().split(',') if x)
ORI = [i for i in ids if i not in MAT and i not in (141, 161, 93)]
SOLO = [97, 180, 150, 122, 147, 99, 93, 95, 171, 179, 169, 167, 108, 162, 153, 1, 170, 3, 18, 28, 78, 30, 54, 52]
B, K = 'res://tests/virtual_player/t867_boss_bench.tscn', 'res://tests/virtual_player/t867_peak_probe.tscn'
L = []
def peak(s):
    for t, xs, n in (('o', ORI, 11), ('m', MAT, 2)):
        for c in range(n):
            L.append([f'pk{s}{t}{c}', f'峰值/s{s}_{t}{c}', 'now', K, '--tier=all', '--actors=' + ','.join(map(str, xs[c::n])), '--book-build=lianyu', '--noisy', f'--seed={s}', '--cap-nine=0', '--force-all-tiers', '--raw-fallback', '--out={OUT}.json'] + (['--mat-weapon'] if t == 'm' else []))
def boss(mode, seeds, turns, floors='28,31,36', solo=SOLO, teams=range(6), n=2):
    proj = mode if mode in ('old', 'act') else 'now'
    solo, teams = list(solo), list(teams)
    for i in range(0, len(solo), n):
        a = ','.join(map(str, solo[i:i + n]))
        L.append([f'b_{mode}_a{a.replace(",", "_")}', f'首领/{mode}_a{a.replace(",", "_")}', proj, B, f'--mode={mode}', f'--actors={a}', f'--floors={floors}', f'--seeds={seeds}', f'--max-turns={turns}', '--out={OUT}.jsonl'])
    for i in teams:
        L.append([f'b_{mode}_t{i}', f'首领/{mode}_t{i}', proj, B, f'--mode={mode}', f'--teams={i}', f'--floors={floors}', f'--seeds={seeds}', f'--max-turns={turns}', '--out={OUT}.jsonl'])
for m in ('act', 'armor'):  # 冒烟
    L.append([f'smoke_{m}', f'冒烟/{m}', m if m == 'act' else 'now', B, f'--mode={m}', '--actors=180', '--floors=36', '--seeds=1', '--max-turns=8', '--out={OUT}.jsonl'])
L.append(['smoke_old', '冒烟/old', 'old', B, '--mode=old', '--actors=97', '--floors=28,36', '--seeds=1', '--max-turns=25', '--out={OUT}.jsonl'])
for s in (1, 2, 3): peak(s)
for b in ('sun', 'water'):
    L.append([f'tj_{b}', f'峰值93/{b}', 'now', 'res://tests/virtual_player/t760_tanjiro_t687_probe.tscn', '--book-build=lianyu', '--noisy', '--force-all-tiers', f'--branch={b}', '--seeds=1,2,3,4,5,6,7,8,9,10', '--out={OUT}.json'])
i0 = len(L); boss('now', '1-5', 25); i1 = len(L); boss('old', '1-5', 25)
A, C = L[i0:i1], L[i1:]; L[i0:] = [x for p in zip(A, C) for x in p]
for m in ('act', 'armor', 'weapon'): boss(m, '1-5', 8)
boss('tune', '1-5', 8, solo=[162, 153, 28, 180], teams=[])
for m in ('cap', 'jinran'): boss(m, '1-3', 8, n=4)
for s in range(4, 11): peak(s)
(H / 'jobs.txt').write_text('\n'.join('\t'.join(x) for x in L) + '\n')
print(len(L), '条', len(ORI) + len(MAT), '人＋93')
