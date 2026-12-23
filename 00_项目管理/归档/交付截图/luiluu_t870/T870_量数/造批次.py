#!/usr/bin/env python3
"""T870 批次表 → jobs.txt：全员单招峰值种子 1～10，加炭治郎两支。人、武器、参数同 T867（luiluu_t867/T867_量数）。"""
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
for s in range(1, 11): peak(s)
for b in ('sun', 'water'):
    L.append([f'tj_{b}', f'峰值93/{b}', 'now', 'res://tests/virtual_player/t760_tanjiro_t687_probe.tscn', '--book-build=lianyu', '--noisy', '--force-all-tiers', f'--branch={b}', '--seeds=1,2,3,4,5,6,7,8,9,10', '--out={OUT}.json'])
# 补量（协调 12-23：公共事件、强制行动出伤的漏了）：ev1＝全员种子 1 带 --event-tail，找出谁受影响；fx＝荒天弟压系数后 10 种子
ALL = [('o', ORI, 13), ('m', MAT, 2)]
for t, xs, n in ALL:
    for c in range(n):
        L.append([f'ev1{t}{c}', f'事件/s1_{t}{c}', 'now', K, '--tier=all', '--actors=' + ','.join(map(str, xs[c::n])), '--book-build=lianyu', '--noisy', '--seed=1', '--cap-nine=0', '--force-all-tiers', '--raw-fallback', '--event-tail', '--out={OUT}.json'] + (['--mat-weapon'] if t == 'm' else []))
for s in range(1, 11):
    L.append([f'fx{s}o83', f'峰值补/s{s}_o83', 'now', K, '--tier=all', '--actors=83', '--book-build=lianyu', '--noisy', f'--seed={s}', '--cap-nine=0', '--force-all-tiers', '--raw-fallback', '--out={OUT}.json'])
# eq＝有事件强制段的人（ev1 扫出 16 人，另加 ev1 没扫的 93），改前改后各 10 种子，一人一场（同场多人时静态数据会串，124 差过 7%）
EV = [5, 13, 14, 16, 61, 79, 81, 84, 85, 94, 96, 100, 108, 117, 123, 127, 149, 93]
for a in EV:
    for s in range(1, 11):
        for f in (0, 1):
            L.append([f'eq{a}s{s}f{f}', f'事件10/{a}_s{s}_f{f}', 'now', K, '--tier=all', f'--actors={a}', '--book-build=lianyu', '--noisy', f'--seed={s}', '--cap-nine=0', '--force-all-tiers', '--raw-fallback', '--event-tail', f'--fold={f}', '--out={OUT}.json'] + (['--mat-weapon'] if a in MAT else []))
# cu＝收口（协调 12-23）：祈求者连放牌打折，外加系数改成合规整数的 4 人，各 10 种子，一人一场，都带事件段
for a in (149, 165, 147, 156, 179, 49):  # 49 疾风丸：小A 复核 P2-1，「物攻、敏捷取高」补上折算后重量
    for s in range(1, 11):
        L.append([f'cu{a}s{s}', f'收口/{a}_s{s}', 'now', K, '--tier=all', f'--actors={a}', '--book-build=lianyu', '--noisy', f'--seed={s}', '--cap-nine=0', '--force-all-tiers', '--raw-fallback', '--event-tail', '--out={OUT}.json'])
(H / 'jobs.txt').write_text('\n'.join('\t'.join(x) for x in L) + '\n')
print(len(L), '条', len(ORI) + len(MAT), '人＋93')
