#!/usr/bin/env python3
"""发布补丁.py 离线部分（自动更新第③批）：清单合并规则、说明里的内部信息、签名与公钥核对、--stage 的两次提交与固定到提交的地址。
用临时密钥、临时 git 仓库和假的补丁导出，不碰真私钥、真发版仓库，不联网、不推送。真导出手动跑。"""
import importlib.util
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('发布补丁', HERE / '发布补丁.py')
M = importlib.util.module_from_spec(spec)
spec.loader.exec_module(M)


def sh(*a, cwd=None):
    return subprocess.run(a, cwd=cwd, capture_output=True, text=True, check=True).stdout.strip()


class Base(unittest.TestCase):
    def setUp(self):
        self.td = tempfile.TemporaryDirectory()
        self.t = Path(self.td.name)
        self.key = self.t / 'k.pem'
        sh('openssl', 'genpkey', '-algorithm', 'RSA', '-pkeyopt', 'rsa_keygen_bits:2048', '-out', str(self.key))
        self.pub = M.public_of(self.key)
        self._saved = (M.embedded_public_key, M.export_patch, M.current_code, M.NEW_TREE, M.save_gate)
        self.gate_calls = []
        self.gate_result = []
        M.save_gate = lambda *a: (self.gate_calls.append(a), list(self.gate_result))[1]  # 存档门禁要跑真 mac 包：离线测试打桩
        M.embedded_public_key = lambda: self.pub
        M.current_code = lambda: 470
        self.patch_bytes = b'PATCH' * 1000

        def fake_export(base, out, dry):
            d = out / '_export'
            d.mkdir(parents=True, exist_ok=True)
            (d / 'Windows.pck').write_bytes(self.patch_bytes)
            return d / 'Windows.pck'
        M.export_patch = fake_export
        self.base = self.t / 'base.pck'
        self.base.write_bytes(b'BASE')
        # 补丁文件清单用的假工程目录：新版本（当前工程的替身）和各底包的工程目录
        self.new_tree = self.t / 'tree_new'
        self._tree(self.new_tree, 0)
        (self.new_tree / 'core/changed.gd').write_text('v2\n')
        (self.new_tree / 'tests/only_in_tests.gd').parent.mkdir(parents=True)
        (self.new_tree / 'tests/only_in_tests.gd').write_text('不进发行包\n')
        M.NEW_TREE = self.new_tree
        self.repos = []
        for name, url in (('gitee', 'git@gitee.com:someone/some-repo.git'), ('github', 'https://github.com/someone/updates.git')):
            r = self.t / name
            r.mkdir()
            sh('git', 'init', '-q', '-b', 'main', cwd=r)
            sh('git', 'config', 'user.email', 't@example.invalid', cwd=r)
            sh('git', 'config', 'user.name', 't', cwd=r)
            sh('git', 'remote', 'add', 'origin', url, cwd=r)
            (r / 'README.md').write_text('x\n')
            sh('git', 'add', '-A', cwd=r)
            sh('git', 'commit', '-q', '-m', 'init', cwd=r)
            self.repos.append(r)

    def _tree(self, root, code):
        (root / 'core').mkdir(parents=True, exist_ok=True)
        (root / 'content').mkdir(parents=True, exist_ok=True)
        (root / 'core/boot_patch.gd').write_text('extends Node\n')
        (root / 'core/changed.gd').write_text('v1\n')
        (root / 'content/build_info.json').write_text(json.dumps({'developmentVersion': f'dev.{code}'}))
        return root

    def old_tree(self, code):
        return self._tree(self.t / f'tree_{code}', code)

    def tearDown(self):
        M.embedded_public_key, M.export_patch, M.current_code, M.NEW_TREE, M.save_gate = self._saved
        M.ALLOW_REMOVAL[:] = []
        M.SKIP_SAVE_GATE = ''
        self.td.cleanup()

    def run_tool(self, *args):
        if '--stage' in args and '--base-code' in args and '--no-files-manifest' not in args and '--old-tree' not in args:
            args = (*args, '--old-tree', str(self.old_tree(int(args[args.index('--base-code') + 1]))))
        return M.main(['--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]), '--out', str(self.t / 'out'),
                       '--date', '2026-11-20', *args])


class StageTests(Base):
    def test_stage_commits_package_then_channel_and_pins_urls(self):
        rc = self.run_tool('--base', str(self.base), '--base-code', '453', '--note', '修了一处', '--stage')
        self.assertEqual(rc, 0)
        for r in self.repos:
            log = sh('git', 'log', '--format=%s', cwd=r).splitlines()
            self.assertEqual(log[:2], ['重制版清单指向 0.470', '重制版 0.470 补丁（底包 0.453）'])
            self.assertEqual(sh('git', 'status', '--porcelain', cwd=r), '')
            self.assertEqual((r / 'godot2/patch_453_470.pck').read_bytes(), self.patch_bytes)
        m = json.loads((self.repos[0] / 'godot2/channel.json').read_text(encoding='utf-8'))
        self.assertEqual(m['latest'], {'version': '0.470', 'code': 470, 'date': '2026-11-20', 'notes': ['修了一处']})
        p = m['bases']['453']['patch']
        self.assertEqual((p['code'], p['size'], p['sha256']), (470, len(self.patch_bytes), M.sha256(self.repos[0] / 'godot2/patch_453_470.pck')))
        gitee_pkg = sh('git', 'rev-parse', 'HEAD~1', cwd=self.repos[0])
        github_pkg = sh('git', 'rev-parse', 'HEAD~1', cwd=self.repos[1])
        self.assertEqual(p['urls'][0], f'https://gitee.com/someone/some-repo/raw/{gitee_pkg}/godot2/patch_453_470.pck')
        self.assertIn(f'https://cdn.jsdelivr.net/gh/someone/updates@{github_pkg}/godot2/patch_453_470.pck', p['urls'])
        # T153：gh-proxy（GitHub raw 加前缀）排第二，在 jsDelivr 前；置空 GH_PROXY 就不写
        self.assertEqual(p['urls'][1], f'https://gh-proxy.com/https://raw.githubusercontent.com/someone/updates/{github_pkg}/godot2/patch_453_470.pck')
        self.assertTrue(p['urls'][2].startswith('https://cdn.jsdelivr.net/'))
        self.assertIn(f'https://raw.githubusercontent.com/someone/updates/{github_pkg}/godot2/patch_453_470.pck', p['urls'])
        self.assertTrue(all(u.startswith('https://') and '/main/' not in u and '@main' not in u for u in p['urls']))
        # 两个仓库里的清单逐字节相同，签名用公钥验得过
        self.assertEqual((self.repos[0] / 'godot2/channel.json').read_bytes(), (self.repos[1] / 'godot2/channel.json').read_bytes())
        self.assertTrue(M.verify(self.pub, self.repos[1] / 'godot2/channel.json', self.repos[1] / 'godot2/channel.sig'))
        # 清单改一个字节就验不过
        bad = self.t / 'bad.json'
        bad.write_bytes((self.repos[0] / 'godot2/channel.json').read_bytes().replace(b'470', b'471', 1))
        self.assertFalse(M.verify(self.pub, bad, self.repos[0] / 'godot2/channel.sig'))

    def test_next_patch_replaces_old_file_and_keeps_other_bases(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '460', '--stage'), 0)
        M.current_code = lambda: 475
        self.patch_bytes = b'NEWER' * 500
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage', '--revoke', '470'), 0)
        r = self.repos[0]
        self.assertFalse((r / 'godot2/patch_453_470.pck').exists())
        self.assertTrue((r / 'godot2/patch_453_475.pck').exists())
        self.assertTrue((r / 'godot2/patch_460_470.pck').exists())
        m = json.loads((r / 'godot2/channel.json').read_text(encoding='utf-8'))
        self.assertEqual(sorted(m['bases']), ['453', '460'])
        self.assertEqual(m['bases']['453']['patch']['code'], 475)
        self.assertEqual(m['latest']['code'], 475)
        self.assertEqual(m['revoked'], [470])

    def test_never_pushes(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        for r in self.repos:  # 远端是假的地址，没有任何远端跟踪分支＝没推过
            self.assertEqual(sh('git', 'branch', '-r', cwd=r), '')

    def test_dirty_repo_refused(self):
        (self.repos[1] / 'x.txt').write_text('脏')
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 1)
        self.assertFalse((self.repos[0] / 'godot').exists())

    def test_full_only(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        M.current_code = lambda: 480
        self.assertEqual(self.run_tool('--full-only', '--min-base', '480', '--drop-base', '453', '--stage'), 0)
        m = json.loads((self.repos[0] / 'godot2/channel.json').read_text(encoding='utf-8'))
        self.assertEqual((m['latest']['code'], m['bases'], m['min_base']), (480, {}, 480))


class FilesManifestTests(Base):
    """Kyo 11-11「接」：--stage 顺带调 生成更新清单.py，签名的补丁文件清单和补丁同一提交进发版仓库。"""
    def test_files_manifest_committed_with_package(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        for r in self.repos:
            pkg_commit_files = sh('git', 'show', '--name-only', '--format=', 'HEAD~1', cwd=r).splitlines()
            self.assertEqual(sorted(pkg_commit_files), ['godot2/patch_453_470.files.json', 'godot2/patch_453_470.files.sig', 'godot2/patch_453_470.pck'])
        r = self.repos[0]
        fm = json.loads((r / 'godot2/patch_453_470.files.json').read_text(encoding='utf-8'))
        self.assertEqual((fm['kind'], fm['code'], fm['base_code'], fm['min_base']), ('xiyou-patch-files', 470, 453, 453))
        paths = [f['path'] for f in fm['files']]
        self.assertIn('core/changed.gd', paths)
        self.assertNotIn('tests/only_in_tests.gd', paths, '发行预设排除的 tests/ 不该进补丁文件清单')
        self.assertTrue(M.verify(self.pub, r / 'godot2/patch_453_470.files.json', r / 'godot2/patch_453_470.files.sig'))

    def test_next_patch_replaces_old_files_manifest(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        M.current_code = lambda: 475
        self.patch_bytes = b'NEWER' * 500
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        names = sorted(x.name for x in (self.repos[0] / 'godot2').iterdir())
        self.assertEqual(names, ['channel.json', 'channel.sig', 'patch_453_475.files.json', 'patch_453_475.files.sig', 'patch_453_475.pck'])

    def test_stage_without_old_tree_refused(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage', '--no-files-manifest'), 0)
        self.assertFalse(list((self.repos[0] / 'godot').glob('*.files.*')))
        M.current_code = lambda: 475
        rc = M.main(['--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]), '--out', str(self.t / 'out'),
                     '--base', str(self.base), '--base-code', '453', '--stage'])
        self.assertEqual(rc, 1)
        self.assertEqual(sh('git', 'log', '-1', '--format=%s', cwd=self.repos[0]), '重制版清单指向 0.470', '被拒时不该有新提交')

    def test_old_tree_of_other_base_refused(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage', '--old-tree', str(self.old_tree(450))), 1)
        self.assertFalse((self.repos[0] / 'godot').exists())

    def test_without_stage_written_locally(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--old-tree', str(self.old_tree(453))), 0)
        self.assertTrue((self.t / 'out/文件清单/patch_manifest.json').exists())
        self.assertTrue((self.t / 'out/文件清单/patch_manifest.sig').exists())
        self.assertFalse((self.repos[0] / 'godot').exists())

    def test_release_excludes_read_from_presets(self):
        ex = M.release_excludes()
        self.assertIn('tests/*', ex)
        self.assertIn('modes/xiyou/generated/oracle/*', ex)


class RuleTests(Base):
    def test_without_stage_urls_are_placeholder(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453'), 0)
        m = json.loads((self.t / 'out/channel.json').read_text(encoding='utf-8'))
        self.assertTrue(m['bases']['453']['patch']['urls'][0].startswith('https://example.invalid/'))
        self.assertFalse((self.repos[0] / 'godot').exists())

    def test_wrong_key_refused(self):
        other = self.t / 'other.pem'
        sh('openssl', 'genpkey', '-algorithm', 'RSA', '-pkeyopt', 'rsa_keygen_bits:2048', '-out', str(other))
        rc = M.main(['--key', str(other), '--repos', str(self.repos[0]), str(self.repos[1]), '--out', str(self.t / 'out'),
                     '--base', str(self.base), '--base-code', '453'])
        self.assertEqual(rc, 1)
        self.assertFalse((self.t / 'out/channel.json').exists())

    def test_base_not_older_refused(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '470'), 1)

    def test_big_patch_refused(self):
        self.patch_bytes = b'x' * (M.MAX_PATCH + 1)
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453'), 1)
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--allow-big'), 0)

    def test_internal_words_in_notes_refused(self):
        for bad in ('修了 dev.453 的问题', '见 O-123', '改了 core/x.gd', '掉率提高'):
            self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--note', bad), 1, bad)

    def test_latest_cannot_go_back(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        M.current_code = lambda: 465
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 1)

    def test_base_from_release_dir(self):
        d = self.t / 'dev453_三平台发行' / 'windows'
        d.mkdir(parents=True)
        (d / '再刷一把_天启篇.pck').write_bytes(b'BASE')
        p, code = M.resolve_base(str(d.parent), None)
        self.assertEqual((p.name, code), ('再刷一把_天启篇.pck', 453))

    def _channel(self):
        return json.loads((self.repos[0] / 'godot2/channel.json').read_text(encoding='utf-8'))

    def test_min_playable_default_unchanged(self):
        # 强制更新（Kyo 11-14）：不给参数就不写、也不改原值
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        self.assertNotIn('min_playable', self._channel())
        self.assertNotIn('download_url', self._channel())
        M.current_code = lambda: 475
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage', '--min-playable', '470',
                                       '--download-url', 'https://example.invalid/dl'), 0)
        self.assertEqual((self._channel()['min_playable'], self._channel()['download_url']), (470, 'https://example.invalid/dl'))
        M.current_code = lambda: 480
        self.assertEqual(self.run_tool('--full-only', '--stage'), 0)
        self.assertEqual((self._channel()['min_playable'], self._channel()['download_url']), (470, 'https://example.invalid/dl'))

    def test_min_playable_latest_zero_and_limits(self):
        # 没给下载页且原清单无 min_playable：默认填 Gitee 发行版页面（Kyo 11-14）
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage', '--min-playable', 'latest'), 0)
        self.assertEqual(self._channel()['download_url'], M.DEFAULT_DOWNLOAD_URL)
        self.assertTrue(M.DEFAULT_DOWNLOAD_URL.startswith('https://gitee.com/') and M.DEFAULT_DOWNLOAD_URL.endswith('/releases'))
        self.assertEqual(self._channel()['min_playable'], 470)
        M.current_code = lambda: 475
        self.assertEqual(self.run_tool('--full-only', '--stage', '--min-playable', '0', '--download-url', 'none'), 0)
        self.assertNotIn('min_playable', self._channel())
        self.assertNotIn('download_url', self._channel())
        self.assertEqual(self.run_tool('--full-only', '--min-playable', '476'), 1)   # 比本次发布还大：会一直卡住
        self.assertEqual(self.run_tool('--full-only', '--min-playable', 'abc'), 1)
        self.assertEqual(self.run_tool('--full-only', '--download-url', 'http://example.invalid/dl'), 1)
        self.assertEqual(self.run_tool('--full-only', '--min-playable', 'dev.475'), 0)   # 清单里已去掉 min_playable：重新开启时默认补上
        self.assertEqual(json.loads((self.t / 'out/channel.json').read_text(encoding='utf-8'))['download_url'], M.DEFAULT_DOWNLOAD_URL)
        self.assertEqual(self.run_tool('--full-only', '--min-playable', 'dev.475', '--download-url', 'https://example.invalid/dl'), 0)
        self.assertEqual(json.loads((self.t / 'out/channel.json').read_text(encoding='utf-8'))['min_playable'], 475)

    def test_min_playable_allows_empty_download_url_none(self):
        # T457（Kyo 11-24「download_url 留空指 QQ 群」）：--min-playable 允许搭配 --download-url none 或空串
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage', '--min-playable', 'latest',
                                       '--download-url', 'none'), 0)
        ch = self._channel()
        self.assertEqual(ch['min_playable'], 470)
        self.assertNotIn('download_url', ch)
        # 已有 min_playable 且留空 download_url 时，后续不传 --download-url 应保持留空，不偷偷回填 Gitee URL
        M.current_code = lambda: 475
        self.assertEqual(self.run_tool('--full-only', '--stage'), 0)
        ch = self._channel()
        self.assertEqual(ch['min_playable'], 470)
        self.assertNotIn('download_url', ch)
        # 传入空串 "" 同样允许搭配 --min-playable
        self.assertEqual(self.run_tool('--full-only', '--min-playable', 'dev.475', '--download-url', ''), 0)
        out_ch = json.loads((self.t / 'out/channel.json').read_text(encoding='utf-8'))
        self.assertEqual(out_ch['min_playable'], 475)
        self.assertNotIn('download_url', out_ch)
        # 原清单带 download_url 时，搭配 --min-playable 与 --download-url none 应清掉原链接
        self.assertEqual(self.run_tool('--full-only', '--stage', '--min-playable', '475',
                                       '--download-url', 'https://example.invalid/dl'), 0)
        self.assertEqual(self._channel()['download_url'], 'https://example.invalid/dl')
        M.current_code = lambda: 480
        self.assertEqual(self.run_tool('--full-only', '--stage', '--min-playable', '480', '--download-url', 'none'), 0)
        ch = self._channel()
        self.assertEqual(ch['min_playable'], 480)
        self.assertNotIn('download_url', ch)

    def test_embedded_key_is_read_from_game_code(self):
        self.assertIn('BEGIN PUBLIC KEY', self._saved[0]())


def fake_pck(path: Path, entries) -> Path:
    """造一个只有目录的 Godot pck（格式 3）：entries＝[(名字, 标志)]。"""
    import struct
    d = bytearray(struct.pack('<I', len(entries)))
    for name, fl in entries:
        n = ('res://' + name).encode()
        n += b'\0' * ((4 - len(n) % 4) % 4)
        d += struct.pack('<I', len(n)) + n + struct.pack('<QQ', 0, 0 if fl & 2 else 10) + b'\0' * 16 + struct.pack('<I', fl)
    head = b'GDPC' + struct.pack('<IIIIIQQ', 3, 4, 7, 2, 2, 0, 104) + b'\0' * 64
    path.write_bytes(head + bytes(d))
    return path


class T489Tests(Base):
    """v0.04.01 事故：补丁把底包里的存档密钥记成删除，玩家 .ksv 存档全看不见。"""
    def test_removal_entry_refused_unless_allowed(self):
        pck = fake_pck(self.t / 'p.pck', [('content/build_info.json', 1), ('content/save_seal_key.json', 2)])
        probs = M.removal_problems(pck)
        self.assertEqual(len(probs), 1)
        self.assertIn('content/save_seal_key.json', probs[0])
        self.assertEqual(M.removal_problems(pck, ['content/save_seal_key.json']), [])
        self.assertEqual(M.removal_problems(fake_pck(self.t / 'q.pck', [('a.gd', 1), ('b.json', 0)])), [])

    def test_check_patch_refuses_removal(self):
        d = self.t / 'exp'
        d.mkdir()
        fake_pck(d / 'Windows.pck', [('content/save_seal_key.json', 2)])
        with self.assertRaises(M.Fail) as cm:
            M._check_patch(d, False, {'a': 'x', 'b': 'x'})
        self.assertIn('删除条目', str(cm.exception))

    def test_base_key_detected_and_injected(self):
        import os
        key = self.t / 'save_seal_key.json'
        key.write_text(json.dumps({'current': 1, 'keys': {'1': 'ab' * 32}}))
        old = os.environ.get('XIYOU_SAVE_KEY')
        os.environ['XIYOU_SAVE_KEY'] = str(key)
        try:
            src = self.t / 'src'
            (src / 'content').mkdir(parents=True)
            no_key = fake_pck(self.t / 'b0.pck', [('content/build_info.json', 1)])
            with_key = fake_pck(self.t / 'b1.pck', [('content/build_info.json', 1), ('content/save_seal_key.json', 1)])
            self.assertFalse(M.base_has_save_key(no_key))
            self.assertIsNone(M.inject_save_key(src, no_key))  # 底包没密钥（加密前的旧整包）：不往补丁里加
            self.assertTrue(M.base_has_save_key(with_key))
            got = M.inject_save_key(src, with_key)
            self.assertEqual(got.read_bytes(), key.read_bytes())
            key.write_text('{"current": 1}')  # 格式不对：不出包
            with self.assertRaises(M.Fail):
                M.inject_save_key(src, with_key)
        finally:
            if old is None:
                os.environ.pop('XIYOU_SAVE_KEY', None)
            else:
                os.environ['XIYOU_SAVE_KEY'] = old

    def test_save_gate_runs_and_blocks(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453'), 0)
        self.assertEqual(len(self.gate_calls), 1)
        self.gate_result = ['存档门禁：装补丁后读不到发行密钥封存的存档']
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453'), 1)

    def test_skip_save_gate_needs_reason(self):
        self.gate_result = ['不该跑到']
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--skip-save-gate', '本机不是 Mac'), 0)
        self.assertEqual(self.gate_calls, [])
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--skip-save-gate', '  '), 1)

    def test_sign_guard_blocks_dangerous_targets_and_positional_args(self):
        data = self.t / 'channel.json'
        data.write_text('{"schema": 1}\n', encoding='utf-8')
        key_bytes = self.key.read_bytes()

        # 1. 强制关键字参数：禁止位置参数（防传反顺序）
        with self.assertRaises(TypeError):
            M.sign(self.key, data, self.t / 'pos.sig')

        # 2. 禁止 -out 指向 .pem / .key 等敏感后缀，且不截断原私钥
        with self.assertRaises(M.Fail):
            M.sign(key=self.key, data=data, sig=self.key)
        self.assertEqual(self.key.read_bytes(), key_bytes)
        with self.assertRaises(M.Fail):
            M.sign(key=self.key, data=data, sig=self.t / 'other.PEM')

        # 3. 禁止 -out 落入「发版密钥」目录
        fake_key_dir = self.t / '发版密钥'
        fake_key_dir.mkdir()
        with self.assertRaises(M.Fail):
            M.sign(key=self.key, data=data, sig=fake_key_dir / 'channel.sig')
        self.assertFalse((fake_key_dir / 'channel.sig').exists())

        # 4. 无 .pem 后缀但与 key 或 data 同路径也必须拦截且不改原文件
        plain_key = self.t / 'priv_raw'
        plain_key.write_bytes(key_bytes)
        with self.assertRaises(M.Fail):
            M.sign(key=plain_key, data=data, sig=plain_key)
        self.assertEqual(plain_key.read_bytes(), key_bytes)
        with self.assertRaises(M.Fail):
            M.sign(key=self.key, data=data, sig=data)
        self.assertEqual(data.read_text(encoding='utf-8'), '{"schema": 1}\n')

        # 5. 非私钥文件 / 损坏私钥 / data 是私钥均拦截，且不破坏已有 sig（原子替换）
        existing_sig = self.t / 'existing.sig'
        existing_sig.write_bytes(b'KEEP_ME')
        with self.assertRaises(M.Fail):
            M.sign(key=data, data=data, sig=existing_sig)
        self.assertEqual(existing_sig.read_bytes(), b'KEEP_ME')
        bad_key = self.t / 'broken.pem'
        bad_key.write_text('-----BEGIN PRIVATE KEY-----\nBROKEN\n-----END PRIVATE KEY-----\n', encoding='utf-8')
        with self.assertRaises(M.Fail):
            M.sign(key=bad_key, data=data, sig=existing_sig)
        self.assertEqual(existing_sig.read_bytes(), b'KEEP_ME')
        self.assertEqual(list(self.t.glob('.sig_*.tmp')), [])
        with self.assertRaises(M.Fail):
            M.sign(key=self.key, data=self.key, sig=existing_sig)
        self.assertEqual(existing_sig.read_bytes(), b'KEEP_ME')

        # 6. 正常按名传参签出有效签名并验签通过
        ok_sig = self.t / 'ok.sig'
        M.sign(key=self.key, data=data, sig=ok_sig)
        self.assertTrue(M.verify(self.pub, data, ok_sig))
        self.assertEqual(list(self.t.glob('.sig_*.tmp')), [])

    def test_explicit_version_flag(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--version', 'v0.04.05'), 0)
        m = json.loads((self.t / 'out/channel.json').read_text(encoding='utf-8'))
        self.assertEqual(m['latest']['version'], '0.04.05')


class T763ReleaseBaseTests(Base):
    """T763：--release-base 写工作区 content/build_info.json 的 releaseBase 与 releaseVersion（不传不动、大于 code 报错、不自动提交）。"""
    def setUp(self):
        super().setUp()
        self._saved_project = M.PROJECT
        self.proj = self.t / 'proj'
        (self.proj / 'content').mkdir(parents=True)
        self.bi = self.proj / 'content/build_info.json'
        self.bi.write_text(json.dumps({'developmentVersion': 'dev.900', 'releaseVersion': '0.04.05', 'kind': '工具'},
                                      ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        M.PROJECT = self.proj
        M.current_code = lambda: 900

    def tearDown(self):
        M.PROJECT = self._saved_project
        super().tearDown()

    def test_display_version_matches_gdscript(self):
        self.assertEqual(M.display_version(894, '0.04', 894), '0.04')
        self.assertEqual(M.display_version(899, '0.04.05', 894), '0.04.10')
        self.assertEqual(M.display_version(900, '0.05.01', 900), '0.05.01')
        self.assertEqual(M.display_version(901, '0.05.01', 900), '0.05.02')
        self.assertEqual(M.display_version(899, '0.05.01', 900), '0.899')

    def test_no_release_base_leaves_build_info_untouched(self):
        before = self.bi.read_bytes()
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '894', '--version', '0.05.01'), 0)
        self.assertEqual(self.bi.read_bytes(), before)

    def test_release_base_writes_build_info_and_channel(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '894',
                                       '--version', 'v0.05.01', '--release-base', '900'), 0)
        d = json.loads(self.bi.read_text(encoding='utf-8'))
        self.assertEqual(d['releaseVersion'], '0.05.01')
        self.assertEqual(d['releaseBase'], 900)
        m = json.loads((self.t / 'out/channel.json').read_text(encoding='utf-8'))
        self.assertEqual(m['latest']['version'], '0.05.01')

    def test_release_base_current_keyword(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '894',
                                       '--version', '0.06.01', '--release-base', 'current'), 0)
        d = json.loads(self.bi.read_text(encoding='utf-8'))
        self.assertEqual((d['releaseVersion'], d['releaseBase']), ('0.06.01', 900))

    def test_release_base_greater_than_code_or_invalid_rejected_without_touching_files(self):
        before = self.bi.read_bytes()
        for bad in ('901', '0', '-1', 'abc', '900.5'):
            self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '894',
                                           '--version', '0.05.01', '--release-base', bad), 1, bad)
            self.assertEqual(self.bi.read_bytes(), before, bad)
            self.assertFalse((self.t / 'out/channel.json').exists(), bad)

    def test_dry_run_does_not_write_build_info(self):
        before = self.bi.read_bytes()
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '894',
                                       '--version', '0.05.01', '--release-base', 'current', '--dry-run'), 0)
        self.assertEqual(self.bi.read_bytes(), before)


class _FakeResp:
    """离线测试用 HTTP 响应替身（支持流式 read、status 与 headers）。"""
    def __init__(self, body: bytes, status: int = 200, content_type: str = 'application/octet-stream'):
        self._body = body
        self._pos = 0
        self.status = status
        self.headers = {'Content-Type': content_type}

    def read(self, n: int = -1) -> bytes:
        if self._pos >= len(self._body):
            return b''
        if n is None or n < 0:
            chunk = self._body[self._pos:]
            self._pos = len(self._body)
            return chunk
        chunk = self._body[self._pos:self._pos + n]
        self._pos += len(chunk)
        return chunk

    def __enter__(self):
        return self

    def __exit__(self, *_a):
        return False


class T824GiteeReleaseTests(Base):
    """T824：Gitee Release 附件直链（签名前匿名核对、--reuse-patch、同号重跑、严格 URL 校验、不加 --stage 留占位）与超 10 MB 预警。"""
    def setUp(self):
        super().setUp()
        self._saved_open = M._open_url
        self.fetched_urls = []
        self.open_handler = lambda url, timeout: _FakeResp(self.patch_bytes)

        def fake_open(url, timeout):
            self.fetched_urls.append((url, timeout))
            return self.open_handler(url, timeout)

        M._open_url = fake_open

    def tearDown(self):
        M._open_url = self._saved_open
        super().tearDown()

    def _heads(self):
        return [sh('git', 'rev-parse', 'HEAD', cwd=r) for r in self.repos]

    def test_gitee_release_tag_auto_stage_skips_gitee_pck_and_sets_release_url(self):
        rc = self.run_tool('--base', str(self.base), '--base-code', '453', '--note', '修了一处',
                           '--stage', '--gitee-release-tag', 'auto')
        self.assertEqual(rc, 0)
        gitee_repo, github_repo = self.repos
        expected_url = 'https://gitee.com/someone/some-repo/releases/download/patch-453-470/patch_453_470.pck'
        self.assertEqual([u for u, _ in self.fetched_urls], [expected_url])
        # Gitee 仓不提交 .pck，保留 .files.* 与 channel.*；GitHub 仓照常提交 .pck
        self.assertFalse((gitee_repo / 'godot2/patch_453_470.pck').exists())
        self.assertTrue((gitee_repo / 'godot2/patch_453_470.files.json').exists())
        self.assertTrue((github_repo / 'godot2/patch_453_470.pck').exists())
        m = json.loads((gitee_repo / 'godot2/channel.json').read_text(encoding='utf-8'))
        p = m['bases']['453']['patch']
        self.assertEqual(p['urls'][0], expected_url)
        github_pkg = sh('git', 'rev-parse', 'HEAD~1', cwd=github_repo)
        self.assertEqual(p['urls'][1], f'https://gh-proxy.com/https://raw.githubusercontent.com/someone/updates/{github_pkg}/godot2/patch_453_470.pck')
        self.assertIn(f'https://cdn.jsdelivr.net/gh/someone/updates@{github_pkg}/godot2/patch_453_470.pck', p['urls'])
        self.assertEqual((gitee_repo / 'godot2/channel.json').read_bytes(), (github_repo / 'godot2/channel.json').read_bytes())
        self.assertTrue(M.verify(self.pub, gitee_repo / 'godot2/channel.json', gitee_repo / 'godot2/channel.sig'))

    def test_gitee_release_explicit_tag_and_no_files_manifest_no_empty_commit(self):
        rc = self.run_tool('--base', str(self.base), '--base-code', '453', '--stage',
                           '--no-files-manifest', '--gitee-release-tag', 'v0.06.01')
        self.assertEqual(rc, 0)
        gitee_repo = self.repos[0]
        self.assertFalse((gitee_repo / 'godot2/patch_453_470.pck').exists())
        log = sh('git', 'log', '--format=%s', cwd=gitee_repo).splitlines()
        self.assertEqual(log[0], '重制版清单指向 0.470')
        m = json.loads((gitee_repo / 'godot2/channel.json').read_text(encoding='utf-8'))
        self.assertEqual(m['bases']['453']['patch']['urls'][0],
                         'https://gitee.com/someone/some-repo/releases/download/v0.06.01/patch_453_470.pck')

    def test_gitee_release_cleans_previous_raw_pck_in_gitee(self):
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        self.assertTrue((self.repos[0] / 'godot2/patch_453_470.pck').exists())
        M.current_code = lambda: 475
        self.patch_bytes = b'BIG' * 600
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage',
                                       '--gitee-release-tag', 'auto'), 0)
        self.assertFalse((self.repos[0] / 'godot2/patch_453_470.pck').exists())
        self.assertFalse((self.repos[0] / 'godot2/patch_453_475.pck').exists())
        self.assertTrue((self.repos[1] / 'godot2/patch_453_475.pck').exists())

    def test_attachment_verification_failures_block_sign_and_stage(self):
        """必改 1：附件 404、200 HTML 页、大小不对、大小对但校验和不对、超时，均返回 1、无新 channel.sig、两仓 HEAD 不变。"""
        import urllib.error
        bad_sha_bytes = bytearray(self.patch_bytes)
        bad_sha_bytes[0] ^= 0xFF
        html_prefix, html_suffix = b'<!DOCTYPE html><html><body>', b'</body></html>'
        same_size_html = html_prefix + b'x' * (len(self.patch_bytes) - len(html_prefix) - len(html_suffix)) + html_suffix
        self.assertEqual(len(same_size_html), len(self.patch_bytes))

        def raise_404(url, _timeout):
            raise urllib.error.HTTPError(url, 404, 'Not Found', {}, None)

        def raise_timeout(_url, _timeout):
            raise TimeoutError('timed out')

        cases = [
            ('404', raise_404),
            ('html_content_type', lambda _u, _t: _FakeResp(b'<html>login</html>', 200, 'text/html; charset=utf-8')),
            ('html_same_size', lambda _u, _t: _FakeResp(same_size_html, 200, 'application/octet-stream')),
            ('wrong_size_short', lambda _u, _t: _FakeResp(self.patch_bytes[:-5], 200)),
            ('wrong_size_long', lambda _u, _t: _FakeResp(self.patch_bytes + b'extra', 200)),
            ('wrong_size_huge', lambda _u, _t: _FakeResp(self.patch_bytes + b'x' * 70000, 200)),
            ('wrong_sha256', lambda _u, _t: _FakeResp(bytes(bad_sha_bytes), 200)),
            ('timeout', raise_timeout),
        ]
        for label, handler in cases:
            with self.subTest(case=label):
                out_dir = self.t / f'out_{label}'
                before_heads = self._heads()
                self.open_handler = handler
                rc = M.main([
                    '--key', str(self.key),
                    '--repos', str(self.repos[0]), str(self.repos[1]),
                    '--out', str(out_dir), '--date', '2026-11-20',
                    '--base', str(self.base), '--base-code', '453',
                    '--old-tree', str(self.old_tree(453)),
                    '--stage', '--gitee-release-tag', 'auto',
                ])
                self.assertEqual(rc, 1, label)
                self.assertFalse((out_dir / 'channel.sig').exists(), label)
                self.assertEqual(self._heads(), before_heads, label)
                for r in self.repos:
                    self.assertEqual(sh('git', 'status', '--porcelain', cwd=r), '', label)
        # 重定向安全守卫：拒绝 https 降级 http 或相对路径跳转
        import urllib.request
        handler = M._StrictHttpsRedirectHandler()
        req = urllib.request.Request('https://gitee.com/someone/some-repo/releases/download/r1/patch_453_470.pck')
        for bad_loc in ('http://foruda.gitee.com/p.pck', '/login'):
            with self.assertRaises(M.Fail):
                handler.redirect_request(req, None, 302, 'Found', {'Location': bad_loc}, bad_loc)

    def test_two_step_reuse_patch_never_reexports_and_verifies_before_sign(self):
        """必改 1 两步流程：先导出 → 上传附件 → --reuse-patch 核对并签名提交（不重新导出，且过导出三道审计）。"""
        # 用合法最小 Godot pck（非加密资源条目，离线可真实跑通删除条目／发行内容审计／加密扫描）
        self.patch_bytes = fake_pck(self.t / '_valid_src.pck', [('icons/ok.png', 0)]).read_bytes()
        # 第一步：本地导出（不加 --stage）
        out1 = self.t / 'out_step1'
        rc1 = M.main([
            '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
            '--out', str(out1), '--date', '2026-11-20',
            '--base', str(self.base), '--base-code', '453', '--note', '两步发布',
        ])
        self.assertEqual(rc1, 0)
        exported_pck = out1 / 'patch_453_470.pck'
        self.assertEqual(exported_pck.read_bytes(), self.patch_bytes)
        self.assertTrue(json.loads((out1 / 'channel.json').read_text(encoding='utf-8'))['bases']['453']['patch']['urls'][0].startswith('https://example.invalid/'))

        # 第二步：禁止 export_patch 再被调用，用同一份 --reuse-patch（且 --out 同目录不报 SameFileError）
        def forbid_export(*_a, **_kw):
            raise AssertionError('使用 --reuse-patch 时不得重新导出补丁')
        M.export_patch = forbid_export

        ok_u = 'https://gitee.com/someone/some-repo/releases/download/v0.06.01/patch_453_470.pck'
        rc2 = M.main([
            '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
            '--out', str(out1), '--date', '2026-11-20',
            '--reuse-patch', str(exported_pck), '--base-code', '453',
            '--skip-save-gate', '第一步导出时已通过存档门禁',
            '--old-tree', str(self.old_tree(453)),
            '--note', '两步发布', '--stage', '--gitee-patch-url', ok_u,
        ])
        self.assertEqual(rc2, 0)
        self.assertEqual((self.repos[1] / 'godot2/patch_453_470.pck').read_bytes(), self.patch_bytes)
        m = json.loads((self.repos[0] / 'godot2/channel.json').read_text(encoding='utf-8'))
        self.assertEqual(m['bases']['453']['patch']['urls'][0], ok_u)
        self.assertTrue(M.verify(self.pub, self.repos[0] / 'godot2/channel.json', self.repos[0] / 'godot2/channel.sig'))

        # --reuse-patch 防呆：无 --base 且无 --skip-save-gate、配 --full-only / --release-base 均拒绝
        for bad_args in (
            ('--reuse-patch', str(exported_pck), '--base-code', '453'),
            ('--full-only', '--reuse-patch', str(exported_pck)),
            ('--reuse-patch', str(exported_pck), '--base', str(self.base), '--base-code', '453', '--version', '0.06.01', '--release-base', 'current'),
        ):
            self.assertEqual(self.run_tool(*bad_args), 1, bad_args)

    def test_reuse_patch_rejects_non_pck_or_corrupted_file(self):
        """R1 P2 补齐（传错文件）：文件名对但内容不是合法 Godot pck 时中止，不签名、不动仓库。"""
        ok_u = 'https://gitee.com/someone/some-repo/releases/download/v0.06.01/patch_453_470.pck'
        for label, payload in (
            ('plain_text', b'NOT_A_GODOT_PCK_' * 100),
            ('too_short', b'bad'),
            ('truncated_gdpc', b'GDPC1234'),
        ):
            with self.subTest(case=label):
                src_dir = self.t / f'bad_content_{label}'
                src_dir.mkdir()
                bad_pck = src_dir / 'patch_453_470.pck'
                bad_pck.write_bytes(payload)
                self.patch_bytes = payload
                out_dir = self.t / f'out_bad_content_{label}'
                before_heads = self._heads()
                rc = M.main([
                    '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
                    '--out', str(out_dir), '--date', '2026-11-20',
                    '--reuse-patch', str(bad_pck), '--base-code', '453',
                    '--skip-save-gate', '测试传错文件',
                    '--old-tree', str(self.old_tree(453)),
                    '--stage', '--gitee-patch-url', ok_u,
                ])
                self.assertEqual(rc, 1, label)
                self.assertFalse((out_dir / 'channel.sig').exists(), label)
                self.assertEqual(self._heads(), before_heads, label)
                for r in self.repos:
                    self.assertEqual(sh('git', 'status', '--porcelain', cwd=r), '', label)

    def test_reuse_patch_requires_exact_patch_filename(self):
        """R1 P2 补齐（文件名不对）：即使内容是合法通过审计的 pck，文件名不是 patch_<底包>_<本次>.pck 一律中止。"""
        ok_u = 'https://gitee.com/someone/some-repo/releases/download/v0.06.01/patch_453_470.pck'
        valid_bytes = fake_pck(self.t / '_valid_name_src.pck', [('icons/ok.png', 0)]).read_bytes()
        self.patch_bytes = valid_bytes
        for bad_name in ('other.pck', 'patch_453_469.pck', 'patch_454_470.pck', 'patch_453_470.pck.bak'):
            with self.subTest(name=bad_name):
                p = self.t / bad_name
                p.write_bytes(valid_bytes)
                out_dir = self.t / f'out_bad_name_{bad_name}'
                before_heads = self._heads()
                rc = M.main([
                    '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
                    '--out', str(out_dir), '--date', '2026-11-20',
                    '--reuse-patch', str(p), '--base-code', '453',
                    '--skip-save-gate', '测试文件名不对',
                    '--old-tree', str(self.old_tree(453)),
                    '--stage', '--gitee-patch-url', ok_u,
                ])
                self.assertEqual(rc, 1, bad_name)
                self.assertFalse((out_dir / 'channel.sig').exists(), bad_name)
                self.assertEqual(self._heads(), before_heads, bad_name)
                for r in self.repos:
                    self.assertEqual(sh('git', 'status', '--porcelain', cwd=r), '', bad_name)

    def test_reuse_patch_runs_removal_audit_and_encryption_checks(self):
        """R1 P2 补齐（审计不过）：复用补丁重跑删除条目检查、发行内容审计、加密扫描，任意一道不过即中止不签名。"""
        ok_u = 'https://gitee.com/someone/some-repo/releases/download/v0.06.01/patch_453_470.pck'
        cases = (
            ('removal_entry', [('icons/ok.png', 0), ('content/save_seal_key.json', 2)]),
            ('denied_release_content', [('icons/ok.png', 0), ('content/gojo/secret.png', 0)]),
            ('unencrypted_script', [('icons/ok.png', 0), ('core/changed.gd', 0)]),
        )
        for label, entries in cases:
            with self.subTest(case=label):
                src_dir = self.t / f'audit_fail_{label}'
                src_dir.mkdir()
                pck = fake_pck(src_dir / 'patch_453_470.pck', entries)
                self.patch_bytes = pck.read_bytes()
                out_dir = self.t / f'out_audit_fail_{label}'
                before_heads = self._heads()
                rc = M.main([
                    '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
                    '--out', str(out_dir), '--date', '2026-11-20',
                    '--reuse-patch', str(pck), '--base-code', '453',
                    '--skip-save-gate', '测试审计不过',
                    '--old-tree', str(self.old_tree(453)),
                    '--stage', '--gitee-patch-url', ok_u,
                ])
                self.assertEqual(rc, 1, label)
                self.assertFalse((out_dir / 'channel.sig').exists(), label)
                self.assertEqual(self._heads(), before_heads, label)
                for r in self.repos:
                    self.assertEqual(sh('git', 'status', '--porcelain', cwd=r), '', label)

    def test_rerun_same_code_without_new_args_fails_cleanly_no_keyerror(self):
        """必改 2：不传新参数，同一编号重跑 --stage 干净报错返回 1（不抛 KeyError、无新签名、两仓 HEAD 不变）。"""
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        before_heads = self._heads()
        out2 = self.t / 'out_rerun_plain'
        rc = M.main([
            '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
            '--out', str(out2), '--date', '2026-11-20',
            '--base', str(self.base), '--base-code', '453',
            '--old-tree', str(self.old_tree(453)), '--stage',
        ])
        self.assertEqual(rc, 1)
        self.assertFalse((out2 / 'channel.sig').exists())
        self.assertEqual(self._heads(), before_heads)
        for r in self.repos:
            self.assertEqual(sh('git', 'status', '--porcelain', cwd=r), '')

    def test_rerun_same_code_switch_to_gitee_release_atomic_on_fail_and_succeeds_when_verified(self):
        """必改 2：同号已用 raw 发过，改走 Gitee Release：附件未传时两仓不动（不删半截），附件核对通过时复用 GitHub 包提交并同步完成。"""
        import urllib.error
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage'), 0)
        orig_heads = self._heads()
        orig_github_pkg = sh('git', 'rev-parse', 'HEAD~1', cwd=self.repos[1])
        self.assertTrue((self.repos[0] / 'godot2/patch_453_470.pck').exists())

        # 1) 附件 404 时：必须拦下，Gitee 仓的旧 pck 不能被删、两仓 HEAD 不变、无新签名
        self.open_handler = lambda u, _t: (_ for _ in ()).throw(urllib.error.HTTPError(u, 404, 'Not Found', {}, None))
        out_bad = self.t / 'out_switch_404'
        rc_bad = M.main([
            '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
            '--out', str(out_bad), '--date', '2026-11-20',
            '--base', str(self.base), '--base-code', '453',
            '--old-tree', str(self.old_tree(453)),
            '--stage', '--gitee-release-tag', 'auto',
        ])
        self.assertEqual(rc_bad, 1)
        self.assertFalse((out_bad / 'channel.sig').exists())
        self.assertEqual(self._heads(), orig_heads)
        self.assertTrue((self.repos[0] / 'godot2/patch_453_470.pck').exists())

        # 2) 附件核对通过后：同号切换成功，Gitee 删旧 pck，GitHub 复用原包提交，两仓清单一致验签通过
        self.open_handler = lambda _u, _t: _FakeResp(self.patch_bytes)
        out_ok = self.t / 'out_switch_ok'
        rc_ok = M.main([
            '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
            '--out', str(out_ok), '--date', '2026-11-20',
            '--base', str(self.base), '--base-code', '453',
            '--old-tree', str(self.old_tree(453)),
            '--stage', '--gitee-release-tag', 'auto',
        ])
        self.assertEqual(rc_ok, 0)
        self.assertFalse((self.repos[0] / 'godot2/patch_453_470.pck').exists())
        self.assertTrue((self.repos[1] / 'godot2/patch_453_470.pck').exists())
        m = json.loads((self.repos[0] / 'godot2/channel.json').read_text(encoding='utf-8'))
        p = m['bases']['453']['patch']
        self.assertEqual(p['urls'][0], 'https://gitee.com/someone/some-repo/releases/download/patch-453-470/patch_453_470.pck')
        self.assertIn(f'/{orig_github_pkg}/godot2/patch_453_470.pck', p['urls'][1])
        self.assertEqual((self.repos[0] / 'godot2/channel.json').read_bytes(), (self.repos[1] / 'godot2/channel.json').read_bytes())
        self.assertTrue(M.verify(self.pub, self.repos[0] / 'godot2/channel.json', self.repos[0] / 'godot2/channel.sig'))

        # 3) 完全相同参数再重跑一次（包和清单均无改动）：干净返回 1、不抛 KeyError、两仓 HEAD 不变
        heads_after_ok = self._heads()
        out_dup = self.t / 'out_switch_dup'
        rc_dup = M.main([
            '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
            '--out', str(out_dup), '--date', '2026-11-20',
            '--base', str(self.base), '--base-code', '453',
            '--old-tree', str(self.old_tree(453)),
            '--stage', '--gitee-release-tag', 'auto',
        ])
        self.assertEqual(rc_dup, 1)
        self.assertFalse((out_dup / 'channel.sig').exists())
        self.assertEqual(self._heads(), heads_after_ok)

    def test_without_stage_keeps_placeholder_url_even_with_gitee_args(self):
        """必改 3：不加 --stage 但传了 --gitee-release-tag / --gitee-patch-url 时，清单仍保留 example.invalid 占位地址。"""
        import urllib.error
        # 附件核对失败时仍拦下不签名
        self.open_handler = lambda u, _t: (_ for _ in ()).throw(urllib.error.HTTPError(u, 404, 'Not Found', {}, None))
        out_fail = self.t / 'out_nostage_404'
        rc_fail = M.main([
            '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
            '--out', str(out_fail), '--date', '2026-11-20',
            '--base', str(self.base), '--base-code', '453',
            '--gitee-release-tag', 'auto',
        ])
        self.assertEqual(rc_fail, 1)
        self.assertFalse((out_fail / 'channel.sig').exists())

        # 附件核对通过时，不加 --stage 仍保留 example.invalid 占位地址
        self.open_handler = lambda _u, _t: _FakeResp(self.patch_bytes)
        out_ok = self.t / 'out_nostage_ok'
        rc_ok = M.main([
            '--key', str(self.key), '--repos', str(self.repos[0]), str(self.repos[1]),
            '--out', str(out_ok), '--date', '2026-11-20',
            '--base', str(self.base), '--base-code', '453',
            '--gitee-release-tag', 'auto',
        ])
        self.assertEqual(rc_ok, 0)
        m = json.loads((out_ok / 'channel.json').read_text(encoding='utf-8'))
        self.assertEqual(m['bases']['453']['patch']['urls'], ['https://example.invalid/godot2/patch_453_470.pck'])

    def test_gitee_patch_url_and_arg_validation(self):
        """必改 4：--gitee-patch-url 严格限定为 https://gitee.com/<发版仓库>/releases/download/<tag>/<本次补丁名>，不许带 @、查询串、#。"""
        ok_u = 'https://gitee.com/someone/some-repo/releases/download/r1/patch_453_470.pck'
        self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453', '--stage',
                                       '--gitee-patch-url', ok_u), 0)
        m = json.loads((self.repos[0] / 'godot2/channel.json').read_text(encoding='utf-8'))
        self.assertEqual(m['bases']['453']['patch']['urls'][0], ok_u)
        # 校验拒绝：首页、别的仓库、别的补丁名、userinfo @、跳转后 foruda 地址、查询串、片段、多段 tag、非 gitee 域、仿冒域名、http、非法 tag、两参数同时传、配 --full-only
        for bad_args in (
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', 'https://gitee.com/'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', 'https://gitee.com/someone/some-repo/releases/download/r1/patch_453_469.pck'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', 'https://gitee.com/other/some-repo/releases/download/r1/patch_453_470.pck'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', 'https://gitee.com:443@evil.io/someone/some-repo/releases/download/r1/patch_453_470.pck'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', 'https://foruda.gitee.com/attach_file/123/patch_453_470.pck?token=abc'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', ok_u + '?token=1'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', ok_u + '#frag'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', 'https://gitee.com/someone/some-repo/releases/download/a/b/patch_453_470.pck'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', 'https://gitcode.com/a/b/p.pck'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', 'https://gitee.com.evil.io/p.pck'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-patch-url', 'http://gitee.com/someone/some-repo/releases/download/r1/patch_453_470.pck'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-release-tag', 'bad/tag'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-release-tag', 'a..b'),
            ('--base', str(self.base), '--base-code', '453', '--gitee-release-tag', 'auto', '--gitee-patch-url', ok_u),
            ('--full-only', '--gitee-release-tag', 'auto'),
        ):
            self.assertEqual(self.run_tool(*bad_args), 1, bad_args)

    def test_over_gitee_raw_max_warns_only_when_using_raw(self):
        import contextlib, io
        old_lim = M.GITEE_RAW_MAX
        M.GITEE_RAW_MAX = 1000
        try:
            buf1 = io.StringIO()
            with contextlib.redirect_stdout(buf1):
                self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453'), 0)
            self.assertIn('超过 Gitee raw 匿名上限', buf1.getvalue())
            buf2 = io.StringIO()
            with contextlib.redirect_stdout(buf2):
                self.assertEqual(self.run_tool('--base', str(self.base), '--base-code', '453',
                                               '--gitee-release-tag', 'auto'), 0)
            self.assertNotIn('超过 Gitee raw 匿名上限', buf2.getvalue())
        finally:
            M.GITEE_RAW_MAX = old_lim


if __name__ == '__main__':
    unittest.main(argv=[sys.argv[0], *sys.argv[1:]])
