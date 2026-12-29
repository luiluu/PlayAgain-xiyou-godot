#!/usr/bin/env python3
"""启封独立包的本机测试包（T989，D555／D556）：从工程克隆里导出「启封」预设，再装一份西游版在旁边实跑，查两边互不串。

  python3 启封测试包.py build <目录> [mac] [windows] [android] [xiyou-mac]   导出（不写哪个就是 mac、android、xiyou-mac）
  python3 启封测试包.py verify <目录>                                       静态查标识＋把两个 mac 包放进同一个临时 HOME 实跑

只给本机试：明文包（导出用的克隆里关掉资源加密）、不注入存档封存密钥、安卓用本机 Godot 调试签名。签名、更新、加密、存档密钥一律不碰，
产物不发给玩家、不进仓库、不上传。正式的启封整包以后走 发行出包.py，那时再配密钥。
xiyou-mac＝同一份代码出的西游发行包（换空壳，跟 发行出包.py 一样），用来验证它仍然锁着启封。
实跑用临时 HOME，不碰本机真实存档。
"""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
QIFENG_DIR = 'KYO/再刷天启篇_启封'
XIYOU_DIR = 'KYO/再刷重制'
SLOT = 'modes/xiyou/save_1.json'
# 目标 → (预设, 产物, 要不要换空壳)
TARGETS = {
    'mac': ('macOS 启封', '再刷天启篇_启封_mac.zip', False),
    'windows': ('Windows 启封', 'windows/再刷天启篇_启封.exe', False),
    'android': ('安卓 启封', '再刷天启篇_启封_安卓.apk', False),
    'xiyou-mac': ('macOS 发行', '西游对照_mac.zip', True),
}
# 开新档：存档位 → 难度 → 阵容（下移到「就是他们了」）→ 大厅，引路人事件里自动存档
NEW_KEYS = 'wait:200,accept,accept,accept,down,accept,wait:200,' + ','.join(['accept'] * 40)


def mod(name: str):
    spec = importlib.util.spec_from_file_location(name, HERE / f'{name}.py')
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def export(out: Path, target: str) -> str:
    preset, product, stub = TARGETS[target]
    pack, enc, shell = mod('发行出包'), mod('资源加密'), mod('发行空壳')
    dest = out / product
    dest.parent.mkdir(parents=True, exist_ok=True)
    tree = out / f'.工程_{target}'
    if tree.exists():
        shutil.rmtree(tree)
    try:
        if stub:
            shell.make_tree(tree)
        else:
            subprocess.run(['cp', '-cR', str(pack.PROJECT), str(tree)], check=True)
        enc.strip_encryption(tree / 'export_presets.cfg')
        env = dict(os.environ)
        if target == 'android':
            ce = mod('云端导出')
            reg = json.loads((HERE / '环境登记.json').read_text(encoding='utf-8'))
            main_env = pack.main_root() / '03_再刷重制_Godot' / '07_开发环境'
            ce.install_build_template(main_env / '导出模板' / enc.TEMPLATE_VERSION / enc.ANDROID_SOURCE, tree, reg['templateVersion'])
            rel = 'addons/xiyou_export/android/xiyou_bgidle.aar'
            if not (tree / rel).is_file():
                (tree / rel).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(pack.main_root() / '03_再刷重制_Godot' / '01_Godot工程' / rel, tree / rel)
            ks, pw = mod('发行入口冒烟').editor_debug_keystore()
            if ks is None:
                return f'{target}：找不到本机调试 keystore'
            env.update(GODOT_ANDROID_KEYSTORE_RELEASE_PATH=ks, GODOT_ANDROID_KEYSTORE_RELEASE_USER='androiddebugkey',
                       GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=pw)
        log = out / f'导出_{target}.log'
        rc = pack.run([str(pack.GODOT), '--headless', '--audio-driver', 'Dummy', '--path', str(tree), '--export-release', preset, str(dest)], log, env=env)
        return '' if rc == 0 and dest.is_file() else f'{target}：导出失败，看 {log}'
    finally:
        shutil.rmtree(tree, ignore_errors=True)


def digest(root: Path) -> dict:
    return {p.relative_to(root).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(root.rglob('*')) if p.is_file()}


def unpack(zip_path: Path, dest: Path) -> Path:
    subprocess.run(['ditto', '-x', '-k', str(zip_path), str(dest)], check=True)
    return next(p for p in dest.glob('*.app') if p.name.startswith('再刷'))


def verify(out: Path) -> list:
    pack, audit = mod('发行出包'), mod('发行内容审计')
    rows = []
    check = lambda name, ok, note='': rows.append((name, bool(ok), str(note)))
    apk = out / TARGETS['android'][1]
    if apk.is_file():
        tools = sorted((Path.home() / 'Library/Android/sdk/build-tools').iterdir())[-1]
        badge = subprocess.run([str(tools / 'aapt2'), 'dump', 'badging', str(apk)], capture_output=True, text=True).stdout
        check('安卓包名', "package: name='local.kyo.qifeng'" in badge, badge.split('\n')[0][:120])
        check('安卓应用名', "application-label:'再刷天启篇：启封'" in badge)
        tree = subprocess.run([str(tools / 'aapt2'), 'dump', 'xmltree', '--file', 'AndroidManifest.xml', str(apk)], capture_output=True, text=True).stdout
        auth = re.findall(r'authorities\([^)]*\)="([^"]+)"', tree)
        check('安卓 provider 不跟西游版重名', auth and all(a.startswith('local.kyo.qifeng') for a in auth), auth)
        check('安卓包带启封数据', any('modes/xiyou/tianqi_data/' in n for n in audit.names(apk)))
        check('安卓包是启封版', audit.edition_problems(apk))
    check('西游发行包锁着启封（发行内容审计）', not (bad := audit.audit(out / TARGETS['xiyou-mac'][1])), bad[:3])
    check('启封 mac 包是启封版', audit.edition_problems(out / TARGETS['mac'][1]))
    work = Path(tempfile.mkdtemp(prefix='qifeng_verify_'))
    try:
        home = work / 'home'
        data = home / 'Library' / 'Application Support'
        apps = home / 'Applications'  # 两个包拖进同一个「应用程序」
        apps.mkdir(parents=True)
        for t in ('xiyou-mac', 'mac'):
            app = unpack(out / TARGETS[t][1], work / t)
            check(f'{t} 不覆盖另一个包', not (apps / app.name).exists(), app.name)
            shutil.move(str(app), str(apps / app.name))
        exe, plist = {}, {}
        for app in apps.glob('*.app'):
            info = plistlib.loads((app / 'Contents' / 'Info.plist').read_bytes())
            t = 'mac' if info['CFBundleIdentifier'] == 'local.kyo.qifeng' else 'xiyou-mac'
            plist[t] = info
            exe[t] = next((app / 'Contents' / 'MacOS').iterdir())
        check('mac 标识', plist['mac']['CFBundleName'] == '再刷天启篇：启封' and plist['xiyou-mac']['CFBundleIdentifier'] == 'local.kyo.remake',
              [(k, v['CFBundleIdentifier'], v['CFBundleName']) for k, v in plist.items()])
        load = pack.RUN_LOAD_KEYS

        def play(t, keys, name):
            rc, text = pack._run_app(exe[t], home, keys, out / f'实跑_{name}.log')
            ok, note = pack.judge_run(name, rc, text, first_not_map=keys == load)
            check(f'{name}：进地图、无脚本错误', ok, note)

        tq = lambda d: int(json.loads((data / d / SLOT).read_text(encoding='utf-8'))['flags'].get('tianqi', {}).get('rules', 0))
        # 西游版先开：旧档、设置、兑换记录、更新登记都摆上
        old = pack.make_old_save(work / 'old', out)
        check('造西游旧档', not old, old)
        xy = data / XIYOU_DIR
        (xy / 'modes' / 'xiyou').mkdir(parents=True)
        shutil.copy2(work / 'old' / 'save_1.json', xy / SLOT)
        for rel in ('modes/xiyou/redeem_records.ksv', 'modes/xiyou/options.json', 'updates/check.json'):
            (xy / rel).parent.mkdir(parents=True, exist_ok=True)
            (xy / rel).write_text('{}', encoding='utf-8')
        play('xiyou-mac', load, '西游版读旧档')
        before = digest(xy)
        play('mac', NEW_KEYS, '启封包开新档')
        qf = data / QIFENG_DIR
        check('启封存档在自己的目录', (qf / SLOT).is_file(), sorted(digest(qf)) if qf.is_dir() else '目录都没有')
        if (qf / SLOT).is_file():
            check('启封包开出来的是启封档', tq(QIFENG_DIR) >= 1)
        play('mac', load, '启封包读档')
        check('西游版目录一个字节没动', digest(xy) == before)
        check('西游版的档不是启封档', tq(XIYOU_DIR) == 0)
        before = digest(qf)
        (xy / SLOT).unlink()
        play('xiyou-mac', pack.RUN_NEW_GAME_KEYS, '西游版开新局')
        check('启封目录一个字节没动', digest(qf) == before)
        check('没有写到别的目录', sorted(p.name for p in (data / 'KYO').iterdir()) == ['再刷天启篇_启封', '再刷重制'], [p.name for p in (data / 'KYO').iterdir()])
    finally:
        shutil.rmtree(work, ignore_errors=True)
    return rows


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('cmd', choices=['build', 'verify'])
    ap.add_argument('out')
    ap.add_argument('targets', nargs='*')
    a = ap.parse_args()
    out = Path(a.out).resolve()
    if a.cmd == 'build':
        out.mkdir(parents=True, exist_ok=True)
        targets = a.targets or ['mac', 'android', 'xiyou-mac']
        bad = [t for t in targets if t not in TARGETS]
        if bad:
            ap.error(f'不认识 {bad}，只有 {list(TARGETS)}')
        # 本机最多 1 个 Godot：一个一个导
        problems = [p for p in (export(out, t) for t in targets) if p]
        for p in problems:
            print('✗ ' + p)
        return 1 if problems else 0
    rows = verify(out)
    for n, ok, note in rows:
        print(('✓ ' if ok else '✗ ') + n + (f'：{note}' if note else ''))
    return 0 if rows and all(ok for _, ok, _ in rows) else 1


if __name__ == '__main__':
    sys.exit(main())
