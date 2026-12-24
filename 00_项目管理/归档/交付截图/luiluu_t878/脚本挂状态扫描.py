#!/usr/bin/env python3
"""T878 粗扫（只读）：启封改写过的招里，动作脚本（yepSeq）还挂着哪些状态，改写表和效果表里都没有。给 T899 逐个对设计稿用。

  python3 脚本挂状态扫描.py [--out 名单.md]

口径：改写表 skills（叠上 tune）里的行；四个键（seq、setup_seq、follow_seq、finish_seq）按段生效后剩下的 Add State N；
N 不在改后的 effects（code 21）、也不在本行任何字段里 → 列出。原版卡面写没写、设计稿留没留都不判断，只是候选。
第三张表：效果里接的公共事件给全队加东西的招。第二张表：脚本里点名全队（actors／friends／allies／all actors／party／all alive）加状态、加血蓝能量的招，不走 XTianqiBrand.filter_group，烙印过 55% 的人照样收到。
"""
import importlib.util
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[4]
TOOLS = ROOT / '03_再刷重制_Godot' / '03_转换工具'
sys.path.insert(0, str(TOOLS))
spec = importlib.util.spec_from_file_location('tianqi_check', TOOLS / '天启篇数据校验.py')
chk = importlib.util.module_from_spec(spec)
spec.loader.exec_module(chk)

DB = chk.PROJECT / 'modes' / 'xiyou' / 'generated' / 'db'
skills = json.loads((DB / 'Skills.json').read_text(encoding='utf-8'))
states = {int(x['id']): x for x in json.loads((DB / 'States.json').read_text(encoding='utf-8')) if x}
raw = chk._read_table('skill_rework.json')
table = chk.apply_skill_tune(raw)
KEY = {'setup': 'setup_seq', 'whole': 'seq', 'target': 'seq', 'follow': 'follow_seq', 'finish': 'finish_seq'}
ADD = re.compile(r'(?i)^add[ _]state (\d+(?:\s*,\s*\d+)*)')
GAIN = re.compile(r'(?i)^(hp|mp|tp) \+')
TEAM = {'actors', 'existing actors', 'alive actors', 'actors all', 'all actors', 'party', 'friend', 'friends', 'allies', 'all alive'}


def after(cmds, ops):
    """改写后的命令；只认按名字删、换和整段删条件块，别的操作不影响加状态命令。返回 [(命令名, 对象, 所在条件)]。"""
    cmds = [list(c) for c in cmds if isinstance(c, list) and c]
    for o in ops:
        if o.get('op') == 'drop_cmd':
            cmds = [c for c in cmds if c[0] != o.get('match')]
        elif o.get('op') == 'replace_cmd':
            for c in cmds:
                if c[0] == o.get('match'):
                    c[0] = o.get('to')
        elif o.get('op') in ('drop_if', 'if_to_effects'):
            out, i = [], 0
            while i < len(cmds):
                if cmds[i][0].startswith('if ') and (not o.get('match') or o['match'] in cmds[i][0]):
                    depth, i = 1, i + 1
                    while i < len(cmds) and depth:
                        depth += cmds[i][0].startswith('if ') - (cmds[i][0] == 'end')
                        i += 1
                    continue
                out.append(cmds[i])
                i += 1
            cmds = out
    res, conds = [], []
    for c in cmds:
        low = str(c[0]).lower()
        if low.startswith('if '):
            conds.append(str(c[0])[3:])
        elif low == 'end' and conds:
            conds.pop()
        else:
            res.append((str(c[0]), ','.join(map(str, c[1])) if len(c) > 1 and isinstance(c[1], list) else '', ' 且 '.join(conds)))
    return res


def big(st):
    """备注里的大额数字标签，方便先看哪条（原文照抄，不换算）。"""
    return ' '.join(re.findall(r'<passive(?:HarmRi|CrHarmRi|HarmRe|HarmDef)[^>]*>', str(st.get('note', ''))))[:110]


ces = json.loads((DB / 'CommonEvents.json').read_text(encoding='utf-8'))


def ce_team(cid):
    """公共事件里直接给全队加状态、回血蓝的指令（313／311／312／326 角色 0＝全队；脚本里 $gameParty 加 addState／gainHp）。不追子事件。"""
    ce = ces[cid] if 0 < cid < len(ces) else None
    got = []
    for c in (ce or {}).get('list', []):
        p, code = c.get('parameters', []), int(c.get('code', 0))
        if code == 313 and len(p) >= 4 and p[0] == 0 and p[1] == 0 and p[2] == 0:
            got.append('加状态 %s' % p[3])
        elif code in (311, 312, 326) and len(p) >= 3 and p[0] == 0 and p[1] == 0 and p[2] == 0:
            got.append({311: '回血', 312: '回蓝', 326: '回能量'}[code])
        elif code in (355, 655) and p and 'gameParty' in str(p[0]) and re.search(r'addState|gainHp|gainMp|gainTp', str(p[0])):
            got.append('脚本 ' + str(p[0])[:80])
    return got


left, team, by_ce = [], [], []
for sid, row in table['skills'].items():
    if not str(sid).isdigit() or int(sid) >= len(skills) or not skills[int(sid)]:
        continue
    db = skills[int(sid)]
    cut = {(int(e[0]), int(e[1])) for e in row.get('effects_remove', [])}
    for e in db.get('effects', []):
        cid = int(e.get('dataId', 0))
        if int(e.get('code', 0)) == 44 and (44, cid) not in cut and ce_team(cid):
            by_ce.append((row.get('actor', ''), int(sid), row.get('name') or db.get('name'), cid, '；'.join(ce_team(cid))))
    seqs = db.get('yepSeq')
    if not isinstance(seqs, dict):
        continue
    gone = {(int(e[0]), int(e[1])) for e in row.get('effects_remove', [])}
    keep = {int(e.get('dataId', 0)) for e in db.get('effects', []) if int(e.get('code', 0)) == 21 and (21, int(e.get('dataId', 0))) not in gone}
    blob = json.dumps({k: v for k, v in row.items() if k not in KEY.values()}, ensure_ascii=False)
    nums = set(map(int, re.findall(r'\d+', blob)))
    who, name = row.get('actor', ''), row.get('name') or db.get('name')
    for ph, cmds in seqs.items():
        if ph not in KEY or not isinstance(cmds, list):
            continue
        for cmd, to, cond in after(cmds, row.get(KEY[ph]) or []):
            m = ADD.match(cmd)
            if to.lower() in TEAM and (m or GAIN.match(cmd)):
                team.append((who, int(sid), name, ph, cmd, to, cond))
            for st in (map(int, re.findall(r'\d+', m.group(1))) if m else ()):
                if st not in keep and st not in nums and st in states:
                    left.append((who, int(sid), name, ph, st, states[st].get('name', ''), to, cond, big(states[st])))

key = lambda r: (int(r[0]) if str(r[0]).isdigit() else 9999, r[1])
esc = lambda x: str(x).replace('|', '／').replace('\n', ' ')
out = ['# 启封：动作脚本里还挂着、改写表没提到的状态（粗扫候选）', '',
       '由 `脚本挂状态扫描.py` 生成。只是候选：哪些该留、哪些是漏删没有判断。涉及 %d 招、%d 条。' % (len({r[1] for r in left}), len(left)), '',
       '| 角色 | 技能 | 名字 | 段 | 状态 | 状态名 | 对象 | 条件 | 备注里的伤害类标签 |', '| --- | --- | --- | --- | --- | --- | --- | --- | --- |']
out += ['| %s |' % ' | '.join(map(esc, r)) for r in sorted(left, key=key)]
out += ['', '# 脚本里点名全队的命令（绕过烙印「过 55% 收不到队友的全体增益」）', '',
        '涉及 %d 招、%d 条。命中的条件块照原样列出。' % (len({r[1] for r in team}), len(team)), '',
        '| 角色 | 技能 | 名字 | 段 | 命令 | 对象 | 条件 |', '| --- | --- | --- | --- | --- | --- | --- |']
out += ['| %s |' % ' | '.join(map(esc, r)) for r in sorted(team, key=key)]
out += ['', '# 效果里接的公共事件给全队加东西的招（同样不过 filter_group；只看事件本体，不追子事件）', '',
        '涉及 %d 招。' % len({r[1] for r in by_ce}), '', '| 角色 | 技能 | 名字 | 公共事件 | 内容 |', '| --- | --- | --- | --- | --- |']
out += ['| %s |' % ' | '.join(map(esc, r)) for r in sorted(by_ce, key=key)]
text = '\n'.join(out) + '\n'
if '--out' in sys.argv:
    Path(sys.argv[sys.argv.index('--out') + 1]).write_text(text, encoding='utf-8')
print('公共事件给全队 %d 招；候选 %d 招 %d 条；点名全队 %d 招 %d 条' % (len({r[1] for r in by_ce}), len({r[1] for r in left}), len(left), len({r[1] for r in team}), len(team)))
