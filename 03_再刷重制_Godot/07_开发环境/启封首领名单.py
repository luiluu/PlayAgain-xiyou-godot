#!/usr/bin/env python3
"""启封首领名单（T944）：把启封能遇到的每一只敌人归成「首领」或「不是」，给专项 xiyou_t944_boss_list 当标准答案。

  启封首领名单.py          # 重新核对：入口清单（战斗入口.py）里出现、名单里没有的敌人列出来，有就退出 1
  启封首领名单.py --write  # 把没归类的写进名单的 todo（专项会一直红），人看过以后手工挪到 boss 或 mob

名单 01_Godot工程/tests/t944_boss_list.json：{"boss": {号: 名}, "mob": {号: 名}, "todo": {号: 名}}。
不从游戏里的判定函数导出：它是用来核那个函数的，导出来就成了自己核自己。
"""
import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / '01_Godot工程/tests/t944_boss_list.json'


def reachable() -> dict:
    p = ROOT / '03_转换工具/启封调怪/战斗入口.py'
    spec = importlib.util.spec_from_file_location('entry', p)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    enemies = json.loads((mod.DB / 'Enemies.json').read_text(encoding='utf-8'))
    troops = json.loads((mod.DB / 'Troops.json').read_text(encoding='utf-8'))
    ids = set()
    for j in mod.Entry().jobs():
        t = j['troop']
        if t < len(troops) and troops[t]:
            ids |= {m['enemyId'] for m in troops[t]['members']}
            ids |= set(transforms(troops[t].get('pages')))
    return {str(i): enemies[i]['name'] for i in sorted(ids)}


def transforms(o):
    """敌群事件页里「敌人变身」的目标"""
    if isinstance(o, dict):
        if o.get('code') == 336:
            yield o['parameters'][1]
        for v in o.values():
            yield from transforms(v)
    elif isinstance(o, list):
        for v in o:
            yield from transforms(v)


def unlisted(d=None) -> dict:
    """打得到、名单里没有（或名字对不上）的敌人；检查.sh 的 天启篇数据校验.py 也调它"""
    d = d or json.loads(OUT.read_text(encoding='utf-8'))
    known = d['boss'] | d['mob']
    return {i: n for i, n in reachable().items() if known.get(i) != n}


def main() -> int:
    d = json.loads(OUT.read_text(encoding='utf-8'))
    known = d['boss'] | d['mob']
    todo = unlisted(d)
    for i, n in todo.items():
        print(f'没归类：{i} {n}' + (f'（名单里叫 {known[i]}）' if i in known else ''))
    print(f'启封首领名单：首领 {len(d["boss"])}、不是 {len(d["mob"])}、没归类 {len(todo)}')
    if '--write' in sys.argv:
        d['todo'] = todo
        OUT.write_text(json.dumps(d, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    return 1 if todo else 0


if __name__ == '__main__':
    sys.exit(main())
