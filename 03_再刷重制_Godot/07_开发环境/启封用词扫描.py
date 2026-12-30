#!/usr/bin/env python3
"""启封用词扫描（T955）：启封玩家可见文字统一按方案 A——「减益」作总称、「净化」清减益、「元素异常」放行。

  启封用词扫描.py            打印没进豁免表的旧词命中；有就退出 1（检查.sh guards 组用）
  启封用词扫描.py --all      连豁免表里的一起列（附理由）
  启封用词扫描.py --json     机器可读

怎么判：
1. 扫 01_Godot工程/modes/xiyou/tianqi_data/*.json 里的玩家可见字符串（跳过 _note／说明／reason／source／chance_source／state_kind／_from 等内部元数据字段）；
2. 扫 01_Godot工程/modes/xiyou/{core,battle,ui}/**/*.gd 里的非注释字符串字面量（跳过正则识别原版备注的字符类写法）。
3. 出现 RULES 任一旧词（「异常状态」「异常抵抗／异常抗性」「异常或减益」「属性异常／诅咒类异常」「无异常」「驱散／清除／解除减益」「负面状态」「不可驱散」）就算命中；
   「元素异常」放行。确实属于西游档原版分支、回退开关旧文案或原版备注解析的，写进 启封用词豁免.json 并写理由与精确处数。
"""
import argparse
import json
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent / '01_Godot工程'
TIANQI_DATA = PROJECT / 'modes' / 'xiyou' / 'tianqi_data'
XIYOU_ROOT = PROJECT / 'modes' / 'xiyou'
ALLOW = HERE / '启封用词豁免.json'

SKIP_JSON_KEYS = {
    '_note', '说明', 'reason', 'source', 'chance_source', 'state_kind', '_from',
    'boss_note', 'note',
}

RULES = [
    ('异常状态', re.compile(r'(?<!元素)异常状态')),
    ('异常抵抗', re.compile(r'异常抵抗|异常抗性')),
    ('异常或减益', re.compile(r'异常或减益|减益或异常')),
    ('属性/诅咒异常', re.compile(r'属性异常|诅咒类异常')),
    ('无异常', re.compile(r'无异常|当前没有异常')),
    ('驱散减益', re.compile(r'驱散[^"。\n；;，,]{0,12}减益|可驱散减益')),
    ('清除减益', re.compile(r'清除[^"。\n；;，,]{0,12}减益|可清除减益')),
    ('解除减益', re.compile(r'解除[^"。\n；;，,]{0,12}减益|可解除减益')),
    ('负面状态', re.compile(r'负面状态')),
    ('不可驱散', re.compile(r'不可驱散')),
]

# T979：启封自己写的字里不再出现的旧词（敏捷由 XStatText 画字时换，数据里照旧，由专项 xiyou_t979_words 查画出来的字）。
# 只扫启封数据和 tianqi*、skin 下的脚本：别处的源句两档共用，西游档照原文
TQ_RULES = [
    ('攻击次数', re.compile(r'攻击次数')),
    ('再释放', re.compile(r'再次?释放')),
    ('攻速', re.compile(r'攻速')),
    ('最大法力', re.compile(r'最大法力')),
    # T1001：定稿停用的口语写法，只收启封里没有正当用处的词
    ('多打一套', re.compile(r'多打一[套段下]')),
    ('给技能', re.compile(r'给技能')),
    ('至多', re.compile(r'至多\s*[+＋\-−]')),
    ('立刻再动', re.compile(r'立刻再(?:行动|动)')),
    ('不吃增伤', re.compile(r'不吃增伤')),
    ('存活至', re.compile(r'存活至')),
    ('对它', re.compile(r'对它(?!们)')),
    ('回蓝', re.compile(r'回蓝')),
    ('盯上', re.compile(r'盯[上紧]')),
]
TQ_SKIP_KEYS = {'note_sub', 'note_remove', 'subs', '_war_note'}  # 拿原版备注做替换的原句
TQ_PATH_RE = re.compile(r'(?:^|/)(?:tianqi[^/]*\.gd|skin/(?!stat_words)[^/]*\.gd)$')  # stat_words.gd 是换词表，左边就是旧词

FUNC_RE = re.compile(r'^\s*(?:static\s+)?func\s+(\w+)\s*\(')
STR_RE = re.compile(r'"([^"\\]*(?:\\.[^"\\]*)*)"')


def strip_comment(line: str) -> str:
    q, out = None, []
    i = 0
    while i < len(line):
        ch = line[i]
        if q:
            out.append(ch)
            if ch == '\\' and i + 1 < len(line):
                out.append(line[i + 1])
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


def _is_regex_pattern(s: str) -> bool:
    return any(tok in s for tok in ('(?i)', '(?:', '<BuffType', '|异常|', '异常抗性|'))


def _scan_json_file(p: Path, root: Path, hits: list) -> None:
    rel = p.relative_to(root).as_posix()
    data = json.loads(p.read_text(encoding='utf-8'))

    def walk(obj, trail):
        if isinstance(obj, dict):
            for k, v in obj.items():
                if k in SKIP_JSON_KEYS:
                    continue
                walk(v, trail + [str(k)])
        elif isinstance(obj, list):
            for idx, v in enumerate(obj):
                walk(v, trail + [str(idx)])
        elif isinstance(obj, str):
            loc = '.'.join(trail[:3]) if trail else '(root)'
            for name, rx in RULES + ([] if TQ_SKIP_KEYS & set(trail) else TQ_RULES):
                for _ in rx.finditer(obj):
                    hits.append({
                        'key': f'{rel}::{loc}::{name}',
                        'file': rel,
                        'line': 0,
                        'loc': loc,
                        'rule': name,
                        'text': obj[:120],
                    })

    walk(data, [])


def _scan_gd_file(p: Path, root: Path, hits: list) -> None:
    rel = p.relative_to(root).as_posix()
    raw = p.read_text(encoding='utf-8').splitlines()
    func = '(顶层)'
    for idx, line in enumerate(raw, 1):
        code = strip_comment(line)
        m = FUNC_RE.match(code)
        if m:
            func = m.group(1)
        elif code.strip() and not code[0].isspace():
            func = '(顶层)'
        for sm in STR_RE.finditer(code):
            s = sm.group(1)
            if _is_regex_pattern(s):
                continue
            for name, rx in RULES + (TQ_RULES if TQ_PATH_RE.search(rel) and '(?' not in s and '|' not in s and '\\\\s' not in s else []):
                for _ in rx.finditer(s):
                    hits.append({
                        'key': f'{rel}::{func}::{name}',
                        'file': rel,
                        'line': idx,
                        'loc': f'{func}()',
                        'rule': name,
                        'text': s[:120],
                    })


def scan(root: Path = PROJECT) -> list:
    hits = []
    tq = root / 'modes' / 'xiyou' / 'tianqi_data'
    if tq.is_dir():
        for p in sorted(tq.glob('*.json')):
            _scan_json_file(p, root, hits)
    xy = root / 'modes' / 'xiyou'
    for sub in ('core', 'battle', 'ui'):
        d = xy / sub
        if not d.is_dir():
            continue
        for p in sorted(d.rglob('*.gd')):
            _scan_gd_file(p, root, hits)
    return hits


def judge(hits: list, allow: dict) -> tuple:
    """返回 (未豁免命中列表, 豁免表错误列表)"""
    counts = {}
    for h in hits:
        counts[h['key']] = counts.get(h['key'], 0) + 1
    bad = [h for h in hits if h['key'] not in allow]
    errs = []
    for k, meta in allow.items():
        if not isinstance(meta, dict) or not str(meta.get('why', '')).strip():
            errs.append(f'豁免 {k} 没写理由')
        if k not in counts:
            errs.append(f'豁免 {k} 已经没有这处了，删掉这条')
        elif counts[k] != meta.get('count'):
            errs.append(f'豁免 {k} 登记 {meta.get("count")} 处，现在 {counts[k]} 处：逐处看过再改数')
    return bad, errs


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--all', action='store_true')
    ap.add_argument('--json', action='store_true')
    a = ap.parse_args()
    hits = scan()
    allow = json.loads(ALLOW.read_text(encoding='utf-8')) if ALLOW.exists() else {}
    bad, errs = judge(hits, allow)
    if a.json:
        print(json.dumps({'bad': bad, 'errors': errs}, ensure_ascii=False, indent=1))
    else:
        for h in (hits if a.all else bad):
            why = allow.get(h['key'], {}).get('why', '')
            loc = f"{h['file']}:{h['line']}" if h['line'] else f"{h['file']}@{h['loc']}"
            print(f"{loc}  [{h['rule']}]  {why or h['text']}")
        for e in errs:
            print('✗ ' + e)
        print(f'启封用词扫描：命中 {len(hits)} 处，未豁免 {len(bad)} 处，豁免 {len(allow)} 条、问题 {len(errs)} 个')
        if bad:
            print('请按《启封用词表》改：减益／净化／元素异常；行动速度、攻击速度、战技回响／魔法回响、再施放；确属西游档或特例的写进 07_开发环境/启封用词豁免.json 并写理由')
    return 1 if bad or errs else 0


if __name__ == '__main__':
    sys.exit(main())
