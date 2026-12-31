#!/usr/bin/env python3
"""T1017：拿「地图事件＋公共事件＋职业学习表＋进阶表＋启封改写表」反查台子给人配的招和道具，不看生成配装的 kit_need.gd。

  python3 配装反查.py <t1017_kit_table.gd 导出的 jsonl>…

两个方向都查：
- 多给：台子给了，但这一层、这个等级还拿不到（来源在后面的楼层、等级不够、哪里都没有来源）；
- 漏给：过了的楼层里只要这个人就能学的招，台子没给（后来被换掉的不算）；入队那段给的招也算。
进阶给的招按这个人实际进了几阶核（导出里的 rank）；招的备注写着几级、几阶才准用的（CodexUnlock…），以备注为准，职业表写 1 级也不算数；事件里写着「会了甲才给乙」的，甲要在身上，或者甲本来就是这几阶里给过、又被这个事件换掉的。
查不死的（只在代码里给、公共事件里给）单列出来给人看，不算错。退出码：有没解释的多给或漏给＝1。
"""
import collections
import json
import re
import sys
from pathlib import Path

G = Path(__file__).resolve().parents[1] / '01_Godot工程/modes/xiyou'
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / '03_转换工具/启封调怪'))
DB = G / 'generated/db'
# 逐条看过、确实该这样的：(角色, 招) → 原因
KNOWN = {
    (177, 10340): '璇的星谱初值，开局就有（tusu_xuan.gd 的 CHART）',
    (177, 10343): '同上',
    (177, 10346): '同上',
}


def load(p):
    return json.loads(Path(p).read_text(encoding='utf-8'))


def tables():
    from 战斗入口 import parse_floor
    infos = load(DB / 'MapInfos.json')

    def floor_of(m):   # 地图名写着第几层；没写的顺着上级地图找
        for _ in range(6):
            r = infos[m] if m < len(infos) else None
            if not r:
                return 0
            f = parse_floor(r['name'])
            if f:
                return f
            m = r['parentId']
        return 0

    actors, classes, items = load(DB / 'Actors.json'), load(DB / 'Classes.json'), load(DB / 'Items.json')
    level = collections.defaultdict(dict)   # 角色 → 招 → 学会等级
    for a in actors:
        if a:
            for r in (classes[a['classId']] or {}).get('learnings', []):
                level[a['id']][r['skillId']] = min(r['level'], level[a['id']].get(r['skillId'], 999))
    after = {}
    for a, rows in load(G / 'tianqi_data/skill_rework.json')['learn'].items():
        for lv, sid in rows:
            level[int(a)][sid] = min(lv if isinstance(lv, int) else 1, level[int(a)].get(sid, 999))
            if not isinstance(lv, int):
                after[(int(a), sid)] = int(lv[1:])   # 's123'＝会了 123 才学会
    adv = load(DB / 'Plugins.json')['Star_ActorAdvanced']
    rise = collections.defaultdict(dict)   # 进阶给的：招 → (等级, 要进到第几阶)
    gone = collections.defaultdict(set)   # 会被换掉、忘掉的
    for k, raw in adv.items():
        if re.fullmatch(r'Advanced \d+', k) and str(raw).strip():
            d = json.loads(raw)
            a = int(d['AdvancedActId'])
            for sid in re.findall(r'\d+', d['AdvancedSkiId'] or ''):
                rise[a][int(sid)] = min((int(d['AdvancedActLevel']), int(d['AdvancedActNum']) + 1), rise[a].get(int(sid), (999, 99)))
            gone[a] |= {int(x) for x in re.findall(r'\d+', d['AdvancedForId'] or '')}
    ev = collections.defaultdict(list)   # (角色, 招) → [(层, 在哪, 有没有别的条件)]
    pages = []
    for p in sorted((G / 'generated/maps').glob('Map*.json')):
        m = int(p.stem[3:])
        for e in load(p).get('events', []):
            for i, pg in enumerate(e['pages'] if e else []):
                c = pg['conditions']
                cond = [k for k in ('switch1Valid', 'switch2Valid', 'variableValid', 'itemValid') if c[k]]
                pages.append((floor_of(m), 'Map%03d/%d/%d' % (m, e['id'], i + 1), pg['list'], bool(cond)))
    for c in load(DB / 'CommonEvents.json'):
        if c:
            pages.append((None, '公共事件 %d' % c['id'], c['list'], True))
    gate = {}   # (角色, 招, 在哪) → 要先会的招（套着的「某角色会某招」分支）
    entry = collections.defaultdict(set)   # 角色 → 入队那个公共事件里给的招
    for f, where, cmds, cond in pages:
        inner = {}   # 缩进 → 这一层分支要先会的 (角色, 招)
        joins = {x['parameters'][0] for x in cmds if x['code'] == 129 and x['parameters'][1] == 0}
        for x in cmds:
            p = x['parameters']
            inner = {k: v for k, v in inner.items() if k < x['indent']}   # 分支里的指令比条件多缩进一格；「否则」、收尾跟条件平级，到那儿就清掉
            if x['code'] == 111 and p[0] == 4 and p[2] == 3:
                inner[x['indent']] = (p[1], p[3])
            if x['code'] == 318 and p[0] == 0 and p[2] == 0:
                gate[(p[1], p[3], where)] = {k for who, k in inner.values() if who == p[1]}
                if f is None and p[1] in joins and x['indent'] == 0:
                    entry[p[1]].add(p[3])
            if x['code'] == 318 and p[0] == 0:
                if p[2] == 0:
                    ev[(p[1], p[3])].append((f, where, cond or x['indent'] > 0))
                else:
                    gone[p[1]].add(p[3])
    books = {e['dataId'] for it in items if it for e in it['effects'] if e['code'] == 43}
    code = {int(x) for p in (G / 'core').glob('*.gd') for x in re.findall(r'\b(\d{3,5})\b', p.read_text(encoding='utf-8'))}
    names = {int(k): v.get('name', '') for k, v in load(G / 'tianqi_data/skill_rework.json').get('new_skills', {}).items() if str(k).isdigit()}
    worn = {t['dataId'] for n in ('Weapons', 'Armors') for r in load(DB / (n + '.json')) if r for t in r['traits'] if t['code'] == 43}
    for i, s in enumerate(load(DB / 'Skills.json')):
        if s:
            names.setdefault(i, s['name'])
            if s['name'].startswith('装备:') or s['name'].startswith('道法·'):
                worn.add(i)
    worn |= {int(x) for x in re.findall(r'\b\d{4,5}\b', (G / 'tianqi_data/secret_books.json').read_text(encoding='utf-8'))}   # 心法秘籍
    worn |= {int(x) for x in re.findall(r'"LeadSkiId":"(\d+)"', ''.join(map(str, load(DB / 'Plugins.json')['Star_LeadActor'].values())))}   # 领袖技
    worn |= {int(x) for n in ('Weapons', 'Armors') for r in load(DB / (n + '.json')) if r for x in re.findall(r'<ShareLearnSkill:(\d+)>', r['note'])}   # 穿上就共享的
    note = lambda s, k, no: int((re.findall(r'<CodexUnlock%s:\s*(\d+)>' % k, s['note']) or [no])[0])
    ranked = {i: (note(s, 'Level', 1), note(s, 'Rank', 0), note(s, 'MaxRank', 99)) for i, s in enumerate(load(DB / 'Skills.json')) if s and '<CodexUnlockRank:' in s['note']}   # 招 → (等级, 最少几阶, 最多几阶)；养成比例没到就是没有
    return level, rise, gone, ev, books | worn, code, names, after, ranked, gate, entry


def had(t, r, k, seen=()):
    """k 这招他手里有，或者有过：升到新一档时原事件会把旧一档忘掉，旧档不在身上不算没学。旧档自己也得走得到——等级、进阶次数、它的前置逐层查上去"""
    level, rise, gone, ev, gate = t
    a = r['id']
    if k in r['skills']:
        return True
    if k not in gone[a] or k in seen:
        return False
    up = rise[a].get(k, (999, 99))
    if level[a].get(k, 999) <= r['lv'] or up[0] <= r['lv'] and up[1] <= r['rank']:
        return True
    return any(all(had(t, r, g, (*seen, k)) for g in gate.get((a, k, w), ())) for _, w, _ in ev.get((a, k), []))


def main(paths):
    level, rise, gone, ev, books, code, title_of, after, ranked, gate, entry = tables()
    names = load(DB / 'Actors.json')
    over, less, look, people = collections.defaultdict(list), collections.defaultdict(list), collections.defaultdict(list), set()
    data = [json.loads(ln) for path in paths for ln in Path(path).read_text(encoding='utf-8').split('\n') if ln]
    holders = collections.defaultdict(set)
    for r in data:
        for sid in r['skills']:
            holders[sid].add(r['id'])
    personal = {s for d in (level, rise) for a in d for s in d[a]} | {s for _, s in ev}
    common = {s for s, who in holders.items() if len(who) >= 5 and s not in personal}   # 坐骑、种族、真气、符文、号卷这些系统给的，不归配装表管
    print('通用系统给的 %d 个招不查：%s' % (len(common), ' '.join(map(str, sorted(common)))))
    for r in data:
        f, lv, a = int(re.sub(r'\D', '', r['b'])), r['lv'], r['id']
        people.add(a)
        has = set(r['skills'])
        for sid in has - set(r['shared']) - common:
            src = ev.get((a, sid), [])
            if (a, sid) in after and after[(a, sid)] not in has | gone[a]:
                over[(a, sid, '前置的 %d 没学' % after[(a, sid)])].append(f)
                continue
            up = rise[a].get(sid, (999, 99))
            need = ranked.get(sid)
            if need and not (need[0] <= lv and need[1] <= r['rank'] <= need[2]):
                over[(a, sid, '备注写着 %d 级、第 %d 阶才有%s，他 %d 级、%d 阶' % (need[0], need[1], '（过了第 %d 阶就换掉）' % need[2] if need[2] < 99 else '', lv, r['rank']))].append(f)
                continue
            if up[0] <= lv and up[1] > r['rank'] and level[a].get(sid, 999) > lv and not src and sid not in books:
                over[(a, sid, '要进到第 %d 阶，只进了 %d 阶' % (up[1], r['rank']))].append(f)
                continue
            lack = [k for _, w, _ in src for k in gate.get((a, sid, w), ()) if not had((level, rise, gone, ev, gate), r, k)]
            if lack and all(gate.get((a, sid, w)) for _, w, _ in src) and level[a].get(sid, 999) > lv and up[1] > r['rank']:
                over[(a, sid, '要先会 %s，他还没有' % '、'.join(map(str, sorted(set(lack)))))].append(f)
                continue
            if min(level[a].get(sid, 999), up[0]) <= lv or sid in books and (a, sid) not in ev and sid not in level[a]:
                continue
            if any(x is not None and x < f for x, _, _ in src):
                continue
            if any(x is None for x, _, _ in src):
                look[(a, sid, src[0][1])].append(f)
            elif src or sid in level[a] or sid in rise[a]:
                over[(a, sid, '；'.join('%s（%s 层）' % (w, x) for x, w, _ in src) or '%s 级学' % min(level[a].get(sid, 999), up[0]))].append(f)
            elif sid in code:
                look[(a, sid, '只在代码里')].append(f)
            else:
                over[(a, sid, '哪里都没有来源')].append(f)
        for sid, need in level[a].items():
            if sid in ranked or after.get((a, sid)) not in has | {None}:
                continue
            if need <= lv and sid not in has | gone[a]:
                less[(a, sid, '%s 级学' % need)].append(f)
        for sid in entry[a] - has - gone[a]:
            less[(a, sid, '入队就给')].append(f)
        for (who, sid), src in ev.items():
            if who == a and sid not in has | gone[a]:
                hit = [(x, w) for x, w, cond in src if x and x < f and not cond]
                if hit:
                    less[(a, sid, '%s（%d 层）' % (hit[0][1], hit[0][0]))].append(f)
    bad = 0
    for title, d in (('多给', over), ('漏给', less), ('请人看', look)):
        rows = [(k, v) for k, v in sorted(d.items()) if k[:2] not in KNOWN]
        print('== %s %d 条' % (title, len(rows)))
        for (a, sid, why), fs in rows:
            nm = title_of.get(sid, '?')
            print('%s|%d %s|%d %s|%s|%s 层' % (title, a, names[a]['name'] if a < len(names) and names[a] else '', sid, nm, why, ','.join(map(str, sorted(set(fs))))))
        bad += len(rows) if title != '请人看' else 0
    print('查了 %d 人，多给和漏给共 %d 条' % (len(people), bad))
    return bad > 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
