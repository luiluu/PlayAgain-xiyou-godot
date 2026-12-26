#!/usr/bin/env python3
"""切档缓存登记检查（T948 P3-1）：modes/xiyou 下运行时会被写入的 static var 字典／数组，
必须在切档统一清理链（XState.reset_save_caches → 各 clear／XTianqiSave.reset_runtime_caches）里重置，
或在 切档缓存豁免.json 写明不需切档清理的理由；新加未登记的直接退出 1，防止 P2-1（XCostumes）类漏清复发。

扫描口径（不误伤常量表）：
  - 只查顶层 `static var` 中声明为 Dictionary／Array（含类型注解或初值 `{}`／`[]`），以及初值 `= null` 且后续被赋值为容器／`XDB.`／`JSON.parse_string` 的延迟初始化表；
  - 跳过声明后在文件内从未被写入修改的只读常量表，以及 RegEx／Callable／preload 等非缓存对象；
  - 清理链从 `XState.reset_save_caches()` 递归追踪其调用的同类／跨类清理函数，精确提取被 `.clear()`／`.assign()`／重新赋值的 `(类, 变量)`，不会因同文件有 `clear_cache()` 而放过新加漏清的变量；
  - 豁免表里的空理由、已进清理链或源码已删除的过期项也会报出。

用法：
  python3 切档缓存登记.py             检查，未登记或过期豁免逐条打出，退出码 1
  python3 切档缓存登记.py --list      打印清理链与豁免表汇总
"""
import argparse
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent / '01_Godot工程'
DEFAULT_EXEMPT = HERE / '切档缓存豁免.json'
ROOT_CLASS = 'XState'
ROOT_FUNC = 'reset_save_caches'

MUTATE_PAT = (
    r'(?:\[[^\]]+\]\s*=(?!=)'
    r'|\.(?:clear|append|append_array|push_back|push_front|insert|merge|erase|assign|pop_front|pop_back|remove_at|resize|fill|sort)\s*\('
    r'|\s*=(?!=))'
)
SKIP_OWN_KEYWORDS = {'var', 'const', 'return', 'if', 'elif', 'else', 'for', 'while', 'match', 'pass', 'break', 'continue'}


def strip_comment(line: str) -> str:
    """去掉行内非字符串中的 # 注释。"""
    in_s = None
    esc = False
    for idx, ch in enumerate(line):
        if esc:
            esc = False
            continue
        if ch == '\\' and in_s:
            esc = True
            continue
        if ch in ('"', "'"):
            if in_s is None:
                in_s = ch
            elif in_s == ch:
                in_s = None
        elif ch == '#' and in_s is None:
            return line[:idx]
    return line


def _func_body(text: str, name: str) -> str:
    m = re.search(rf'^static func {re.escape(name)}\b[^\n]*\n((?:[ \t]+[^\n]*\n|\n)*)', text, re.M)
    return m.group(1) if m else ''


def _load_xiyou_scripts(project: Path):
    """返回 (files_list, class_map)。files_list 元素为 (rel_posix, class_or_none, text)。"""
    base = project / 'modes' / 'xiyou'
    files = []
    class_map = {}
    if not base.is_dir():
        return files, class_map
    for p in sorted(base.rglob('*.gd')):
        rel = p.relative_to(project).as_posix()
        text = p.read_text(encoding='utf-8')
        cm = re.search(r'^class_name\s+(\w+)', text, re.M)
        cname = cm.group(1) if cm else None
        files.append((rel, cname, text))
        if cname:
            class_map[cname] = (rel, text)
    return files, class_map


def collect_cleared(class_map: dict, root_class: str = ROOT_CLASS, root_func: str = ROOT_FUNC) -> set:
    """从统一清理入口递归追踪所有被重置的 (ClassName, var_name)。"""
    cleared = set()
    visited = set()

    def visit(cname: str, fname: str):
        key = (cname, fname)
        if key in visited or cname not in class_map:
            return
        visited.add(key)
        _, text = class_map[cname]
        body = _func_body(text, fname)
        if not body:
            return
        for raw in body.splitlines():
            code = strip_comment(raw)
            # 1) Class.var.clear() / Class.var.assign(...) / Class.var = ...
            for m in re.finditer(r'\b([A-Z]\w*)\.(\w+)\s*(?:\.(?:clear|assign)\(|=(?!=))', code):
                cleared.add((m.group(1), m.group(2)))
            # 2) 同类自身静态变量：var.clear() / var.assign(...) / var = ...
            for m in re.finditer(r'^\s*(\w+)\s*(?:\.(?:clear|assign)\(|=(?!=))', code):
                ident = m.group(1)
                if ident not in SKIP_OWN_KEYWORDS:
                    cleared.add((cname, ident))
            # 3) 跨类清理函数调用：Class.helper(...)
            for m in re.finditer(r'\b([A-Z]\w*)\.(\w+)\s*\(', code):
                tc, tf = m.group(1), m.group(2)
                if tc in class_map:
                    visit(tc, tf)
            # 4) 同类清理函数调用：helper(...)
            for m in re.finditer(r'^\s*([a-z_]\w*)\s*\(', code):
                fn = m.group(1)
                if fn not in SKIP_OWN_KEYWORDS:
                    visit(cname, fn)

    visit(root_class, root_func)
    return cleared


def _is_writable_cache_decl(var: str, rest: str, other_code: str, full_code: str) -> bool:
    """判断一个 static var 是否是运行时可写的字典／数组缓存（排除只读常量表与 RegEx/Callable/preload）。"""
    if 'RegEx.' in rest or ': RegEx' in rest or 'Callable(' in rest or 'preload(' in rest:
        return False
    is_dict_arr = bool(re.match(r'^(?::\s*(?:Dictionary|Array)(?:\[[^\]]+\])?\s*(?:=\s*.*)?|:?=\s*[\{\[].*)$', rest))
    is_null_container = False
    if not is_dict_arr and re.match(r'^(?::\s*\w+\s*)?:?=\s*null$', rest):
        if re.search(rf'(?<![.\w]){re.escape(var)}\s*=\s*(?:[\{{\[]|XDB\.|JSON\.parse_string\()', full_code):
            is_null_container = True
    if not (is_dict_arr or is_null_container):
        return False
    if re.search(rf'(?<![.\w]){re.escape(var)}\s*{MUTATE_PAT}', other_code):
        return True
    for am in re.finditer(rf'\bvar\s+(\w+)\b[^=\n]*=\s*{re.escape(var)}\b', other_code):
        alias = am.group(1)
        if re.search(
            rf'(?<![.\w]){re.escape(alias)}\s*(?:\[[^\]]+\]\s*=(?!=)|\.(?:clear|append|append_array|push_back|push_front|insert|merge|erase|assign)\s*\()',
            other_code,
        ):
            return True
    return False


def scan_candidates(files: list) -> list:
    """扫描 modes/xiyou 下所有运行时可写的 static var 容器，返回 [(key, rel, line_no, cname, var)]。"""
    out = []
    for rel, cname, text in files:
        lines = text.splitlines()
        stripped = [strip_comment(l) for l in lines]
        full_code = '\n'.join(stripped)
        for i, line in enumerate(lines, 1):
            m = re.match(r'^static var\s+(\w+)(.*)$', line)
            if not m:
                continue
            var = m.group(1)
            rest = strip_comment(m.group(2)).strip()
            other_code = '\n'.join(s for idx, s in enumerate(stripped, 1) if idx != i)
            if not _is_writable_cache_decl(var, rest, other_code, full_code):
                continue
            key = f'{cname}.{var}' if cname else f'{rel}:{var}'
            out.append((key, rel, i, cname, var))
    return out


def load_exempt(path: Path) -> dict:
    if not path.is_file():
        return {}
    raw = json.loads(path.read_text(encoding='utf-8'))
    exempt = raw.get('exempt', {})
    return exempt if isinstance(exempt, dict) else {}


def check(project: Path = PROJECT, exempt_path: Path = DEFAULT_EXEMPT):
    files, class_map = _load_xiyou_scripts(project)
    cleared = collect_cleared(class_map)
    candidates = scan_candidates(files)
    exempt = load_exempt(exempt_path)

    bad = []
    candidate_keys = set()
    cleared_keys = set()

    for key, rel, line_no, cname, var in candidates:
        candidate_keys.add(key)
        is_cleared = (cname, var) in cleared if cname else False
        if is_cleared:
            cleared_keys.add(key)
            if key in exempt:
                bad.append(f'{exempt_path.name}: {key} 已在切档统一清理链里，请从豁免表删除')
            continue
        if key not in exempt:
            bad.append(f'{rel}:{line_no} {key} 没在 XState.reset_save_caches 清理链或 {exempt_path.name} 登记')
        else:
            reason = exempt.get(key)
            if not isinstance(reason, str) or not reason.strip():
                bad.append(f'{exempt_path.name}: {key} 豁免理由为空')

    for k in sorted(exempt.keys()):
        if k not in candidate_keys:
            bad.append(f'{exempt_path.name}: {k} 在源码中不存在或不再是可写静态容器，请清理过期豁免')

    return bad, sorted(cleared_keys), sorted(exempt.keys())


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--list', action='store_true')
    ap.add_argument('--project', type=Path, default=PROJECT)
    ap.add_argument('--exempt', type=Path, default=DEFAULT_EXEMPT)
    a = ap.parse_args(argv)
    bad, cleared_keys, exempt_keys = check(a.project, a.exempt)
    if a.list:
        print(f'统一清理链覆盖：{len(cleared_keys)} 项')
        print(f'豁免表登记：{len(exempt_keys)} 项')
        return 0
    for b in bad:
        print('  ✗ ' + b)
    if not bad:
        print(f'  ✓ 切档缓存登记通过（清理链 {len(cleared_keys)} 项，豁免 {len(exempt_keys)} 项）')
        return 0
    print(f'切档缓存登记：{len(bad)} 处问题（在 XState.reset_save_caches／XTianqiSave.reset_runtime_caches 清掉，或在 {a.exempt.name} 写明理由）')
    return 1


if __name__ == '__main__':
    sys.exit(main())
