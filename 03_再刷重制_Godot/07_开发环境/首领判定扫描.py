#!/usr/bin/env python3
"""首领判定扫描（T945）：启封的首领规则只能问 XTianqiCombat.is_boss／boss_or，不许各处自己判。

各处自己判漏过很多次：原版血条表只录双首领的第一只，<boss> 备注全启封只有 1 只带，名字前缀少收求道者等。
  首领判定扫描.py            打印没进白名单的写法；有就退出 1（检查.sh guards 组用）
  首领判定扫描.py --all      连白名单里的一起列（附理由）
  首领判定扫描.py --json     机器可读

怎么判：扫 01_Godot工程 里 tests/ 以外的 .gd，去掉注释，再挖掉 boss_or( … ) 整个括号（里面是西游档的原判定，正当），
剩下的代码出现下面 RULES 任一写法就算一处。扫描分不出西游档还是启封档，只在西游档走的也要进白名单写明。
自动放过：声明 boss_difficulty_boss 字段、给它赋值（只放过等号左边，右边照查）；boss_difficulty_boss 和 boss_hyper_armor 同一行（霸体只认原标记，已定不放宽）。
白名单 首领判定白名单.json：{"文件::函数::写法": {"count": 处数, "why": 理由}}。处数对不上、理由空、已经没有的条目都报错。
WRAPPERS 是可以直接调的包装，扫描会核它们里面确实问了统一函数。
漏得掉的：把判定结果先存进变量或表、再到别处用；用新名字另抄一份首领编号表；
按名字前缀查数据表分稀有度的（XTianqiSegAlien.class_of、XRiftAlien），那是异化档位，不是首领规则。
"""
import argparse
import json
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent / '01_Godot工程'
WHITE = HERE / '首领判定白名单.json'

TAGS = '首领|守层者|守护者|被封印者|未知存在|古神|旧古神|超级Boo?ss?|霸主|远古首领|终焉恐惧|前所未见|求道者|神兵'
RULES = [
    ('meta.boss', re.compile(r'''\bmeta\b["'\w.,()\[\]{} ]*\.has\(\s*["'][bB]oss["']\s*\)|["'][bB]oss["']\s+in\s+[\w.]*meta\b|\bmeta(?:\.get\(\s*["'][bB]oss["']|\[["'][bB]oss["']\](?!\s*=[^=])|\.[bB]oss\b)''')),
    ('is_boss_enemy', re.compile(r'(?<!XTianqiElements\.)\bis_boss_enemy\b')),
    ('XBossStatus.is_boss', re.compile(r'\bXBossStatus\.is_boss\b')),
    ('boss_difficulty_boss', re.compile(r'(?<!\bvar )\bboss_difficulty_boss\b(?!\s*=[^=])')),
    ('boss_id', re.compile(r'(?<![\w.])(?:XEnemy\.)?boss_id\s*\(')),
    ('血条表', re.compile(r'''plugin\(\s*["']MOG_BossHP["']|\bXBossHpBar\.is_listed\b|\.is_meter\s*\(|\.is_extended_enemy\s*\(|\bboss_meter\b''')),
    ('名字前缀', re.compile(r'''(?:contains|begins_with|find|create_from_string|search)\(\s*["'][^"']*【\(?(?:%s)|["']【\(["']\s*\+|\bBOSS_TAGS\b|_boss_re\(\)''' % TAGS)),
]
## 可以直接调的包装 → (文件, 函数)
WRAPPERS = {
    'XTianqiElements.is_boss_enemy': ('modes/xiyou/core/tianqi_elements.gd', 'is_boss_enemy'),
    'XBattleEval.is_boss': ('modes/xiyou/battle/battle_eval.gd', 'is_boss'),
}
FUNC = re.compile(r'^\s*(?:static\s+)?func\s+(\w+)\s*\(')


def strip_comment(s):
    q, out = None, []
    i = 0
    while i < len(s):
        ch = s[i]
        if q:
            out.append(ch)
            if ch == '\\' and i + 1 < len(s):
                out.append(s[i + 1])
                i += 1
            elif ch == q:
                q = None
        elif ch in '"\'':
            q = ch
            out.append(ch)
        elif ch == '#':
            break
        else:
            out.append(ch)
        i += 1
    return ''.join(out)


def drop_boss_or(text):
    """挖掉 boss_or( … )，括号可以跨行（换行留着，行号不动）；字符串里的括号不算。"""
    out, i = [], 0
    while True:
        m = re.compile(r'\bboss_or\s*\(').search(text, i)
        if not m:
            return ''.join(out) + text[i:]
        out.append(text[i:m.start()])
        depth, q, j = 1, None, m.end()
        while j < len(text) and depth:
            ch = text[j]
            if q:
                if ch == '\\':
                    j += 1
                elif ch == q:
                    q = None
            elif ch in '"\'':
                q = ch
            elif ch == '(':
                depth += 1
            elif ch == ')':
                depth -= 1
            j += 1
        out.append('BOSS_OK' + '\n' * text.count('\n', m.start(), j))
        i = j


def scan(root=PROJECT):
    hits, bodies = [], {}
    for p in sorted(root.rglob('*.gd')):
        rel = p.relative_to(root).as_posix()
        if rel.startswith(('tests/', '.godot/')):
            continue
        raw = p.read_text(encoding='utf-8').splitlines()
        code = drop_boss_or('\n'.join(strip_comment(l) for l in raw)).split('\n')
        func = '(顶层)'
        for i, l in enumerate(code):
            m = FUNC.match(l)
            if m:
                func = m.group(1)
            elif l.strip() and not l[0].isspace():
                func = '(顶层)'
            bodies.setdefault((rel, func), []).append(l)
            for name, rx in RULES:
                if name == 'is_boss_enemy' and rel == WRAPPERS['XTianqiElements.is_boss_enemy'][0]:
                    continue  # 同文件里不带类名调的就是那个包装
                if m and name == 'is_boss_enemy' and func == 'is_boss_enemy' or m and name == 'boss_id' and func == 'boss_id':
                    continue  # 定义行本身
                if name == 'boss_difficulty_boss' and 'boss_hyper_armor' in l:
                    continue
                for _ in rx.finditer(l):
                    hits.append({'key': f'{rel}::{func}::{name}', 'file': rel, 'line': i + 1, 'func': func, 'rule': name, 'code': raw[i].strip()[:200]})
    return hits, bodies


def judge(hits, bodies, white, wrappers=WRAPPERS):
    """返回 (要报的命中, 白名单和包装的问题)"""
    count = {}
    for h in hits:
        count[h['key']] = count.get(h['key'], 0) + 1
    bad = [h for h in hits if h['key'] not in white]
    errs = []
    for k, w in white.items():
        if not str(w.get('why', '')).strip():
            errs.append(f'白名单 {k} 没写理由')
        if k not in count:
            errs.append(f'白名单 {k} 已经没有这处了，删掉这条')
        elif count[k] != w.get('count'):
            errs.append(f'白名单 {k} 登记 {w.get("count")} 处，现在 {count[k]} 处：逐处看过再改数')
    for name, (rel, func) in wrappers.items():
        if 'BOSS_OK' not in '\n'.join(bodies.get((rel, func), [])):
            errs.append(f'包装 {name} 里没问 XTianqiCombat.boss_or')
    return bad, errs


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--all', action='store_true')
    ap.add_argument('--json', action='store_true')
    a = ap.parse_args()
    hits, bodies = scan()
    white = json.loads(WHITE.read_text(encoding='utf-8')) if WHITE.exists() else {}
    bad, errs = judge(hits, bodies, white)
    if a.json:
        print(json.dumps({'bad': bad, 'errors': errs}, ensure_ascii=False, indent=1))
    else:
        for h in (hits if a.all else bad):
            why = white.get(h['key'], {}).get('why', '')
            print(f"{h['file']}:{h['line']}  {h['func']}()  [{h['rule']}]  {why or h['code']}")
        for e in errs:
            print('✗ ' + e)
        print(f'首领判定扫描：命中 {len(hits)} 处，没进白名单 {len(bad)} 处，白名单 {len(white)} 条、问题 {len(errs)} 个')
        if bad:
            print('改成 XTianqiCombat.boss_or(敌人, 西游档原判定)；确实不是首领规则的，写进 07_开发环境/首领判定白名单.json 并写理由')
    return 1 if bad or errs else 0


if __name__ == '__main__':
    sys.exit(main())
