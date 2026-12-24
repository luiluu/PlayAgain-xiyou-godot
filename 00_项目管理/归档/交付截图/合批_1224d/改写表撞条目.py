"""列出 skill_rework.json 里两张以上的卡写了同一条目的地方（git 不会报冲突的叠加）。
用法：改写表撞条目.py 名字=底..头 [名字=底..头 …]。每张卡自己改了哪些字段，按「头相对底」逐字段比。
字段层名：底表写 base，tune 层写层名。同一条目两张卡都动就列；最后一列是合好的工作树里生效的层序。"""
import json, subprocess, sys
P = '03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_rework.json'
SEC = ('skills', 'states', 'actors', 'gear', 'attack_line')


def rows(t):
    out = {}
    for layer, d in [('base', t)] + [(k, v) for k, v in t.get('tune', {}).items() if isinstance(v, dict)]:
        for sec in SEC:
            for k, v in (d.get(sec) or {}).items():
                out[(sec, k, layer)] = v if isinstance(v, dict) else {'': v}
    return out


def at(rev):
    return rows(json.loads(subprocess.check_output(['git', 'show', rev + ':' + P])))


root = subprocess.check_output(['git', 'rev-parse', '--show-toplevel'], text=True).strip()
now = rows(json.load(open(root + '/' + P)))
touched = {}
for a in sys.argv[1:]:
    name, rng = a.split('=')
    lo, hi = map(at, rng.split('..'))
    for key in set(lo) | set(hi):
        x, y = lo.get(key, {}), hi.get(key, {})
        f = sorted(k for k in set(x) | set(y) if x.get(k) != y.get(k) and not str(k).startswith('_'))
        if f:
            touched.setdefault(key[:2], {}).setdefault(name, {})[key[2]] = f
n = 0
for key, by in sorted(touched.items()):
    if len(by) > 1:
        n += 1
        print('%s/%s' % key, json.dumps(by, ensure_ascii=False), '｜生效层序', [k[2] for k in now if k[:2] == key])
print('撞条目 %d 处' % n)
if any(a.startswith('T899') for a in sys.argv):
    print('--- T899 层和更早的层写了同一字段（后写的盖前面的）')
    for (sec, k, layer), v in now.items():
        if layer == 'T899':
            for (s2, k2, l2), v2 in now.items():
                same = sorted(f for f in v if f in v2 and not f.startswith('_')) if (s2, k2) == (sec, k) and l2 not in ('T899',) else []
                if same:
                    print('%s/%s %s：%s' % (sec, k, l2, ','.join(same)))
