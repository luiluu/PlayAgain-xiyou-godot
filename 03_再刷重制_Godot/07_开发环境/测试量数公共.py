#!/usr/bin/env python3
"""T725 量数公共.sh 回归测试：失效锁回收、pgrep -x Godot 整机≤4守卫、任一子进程失败即非零退出（不打 ALL_DONE）、基线指纹校验与 Bash 3.2/Zsh 兼容。"""
import os
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
LIB = HERE / '量数公共.sh'


def make_exec(path: Path, body: str) -> Path:
    path.write_text(body, encoding='utf-8')
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    return path


class BenchCommonTests(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix='t725_bench_test_'))
        self.addCleanup(lambda: shutil.rmtree(self.tmp, ignore_errors=True))

    def _base_env(self, extra=None):
        env = os.environ.copy()
        env.update({
            'BENCH_LOCKDIR': str(self.tmp / 'spawn.lock'),
            'BENCH_POLL_SEC': '0.1',
            'BENCH_SPAWN_GRACE': '0',
            'BENCH_LOCK_WAIT_SEC': '0.1',
            'BENCH_LOCK_INIT_GRACE': '1',
            'BENCH_QUEUE_POLL': '0.1',
        })
        if extra:
            env.update(extra)
        return env

    def test_bash32_and_zsh_syntax_and_source(self):
        for sh in ['/bin/bash', '/bin/zsh']:
            if not Path(sh).exists():
                continue
            for lc in ['C', 'en_US.UTF-8']:
                env = self._base_env({'LC_ALL': lc})
                p = subprocess.run(
                    [sh, '-c', f'set -euo pipefail; source "{LIB}"; echo "max=$(bench_max_godot)"'],
                    capture_output=True, text=True, env=env, timeout=15,
                )
                self.assertEqual(p.returncode, 0, f'{sh} LC_ALL={lc} failed: {p.stderr}')
                self.assertIn('max=4', p.stdout)

    def test_max_godot_clamped_to_4(self):
        for raw, want in [('1', '1'), ('2', '2'), ('4', '4'), ('8', '4'), ('99', '4'), ('0', '1'), ('bad', '4')]:
            p = subprocess.run(
                ['/bin/bash', '-c', f'source "{LIB}"; bench_max_godot'],
                capture_output=True, text=True, env=self._base_env({'BENCH_MAX_GODOT': raw}), timeout=10,
            )
            self.assertEqual(p.returncode, 0, p.stderr)
            self.assertEqual(p.stdout.strip(), want, f'raw={raw}')

    def test_stale_lock_reclaimed_after_sigkill(self):
        lockdir = self.tmp / 'killed.lock'
        env = self._base_env({'BENCH_LOCKDIR': str(lockdir)})
        holder = subprocess.Popen(
            ['/bin/bash', '-c', f'source "{LIB}"; bench_acquire_lock "{lockdir}"; echo ACQUIRED; sleep 30'],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env,
        )
        line = holder.stdout.readline().strip()
        self.assertEqual(line, 'ACQUIRED')
        self.assertTrue((lockdir / 'pid').is_file())
        # 模拟被强杀（SIGKILL），无法触发 trap 释放锁
        holder.send_signal(signal.SIGKILL)
        holder.wait(timeout=5)
        holder.stdout.close()
        holder.stderr.close()
        self.assertTrue(lockdir.is_dir(), 'SIGKILL 后锁应残留')
        holder.stdout.close()
        holder.stderr.close()

        # 新调用者应识别死 PID 并自动回收锁，顺利完成并释放
        p = subprocess.run(
            ['/bin/bash', '-c', f'set -euo pipefail; source "{LIB}"; bench_acquire_lock "{lockdir}"; bench_release_lock "{lockdir}"; echo RECLAIMED_OK'],
            capture_output=True, text=True, env=env, timeout=10,
        )
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertIn('RECLAIMED_OK', p.stdout)
        self.assertIn('回收失效锁', p.stderr)
        self.assertFalse(lockdir.exists(), '释放后锁目录应已清理')

    def test_stale_empty_lock_reclaimed_after_grace(self):
        lockdir = self.tmp / 'empty.lock'
        lockdir.mkdir()
        old_ts = time.time() - 10
        os.utime(lockdir, (old_ts, old_ts))
        env = self._base_env({'BENCH_LOCKDIR': str(lockdir), 'BENCH_LOCK_INIT_GRACE': '2'})
        p = subprocess.run(
            ['/bin/bash', '-c', f'set -euo pipefail; source "{LIB}"; bench_acquire_lock "{lockdir}"; bench_release_lock "{lockdir}"; echo EMPTY_OK'],
            capture_output=True, text=True, env=env, timeout=10,
        )
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertIn('EMPTY_OK', p.stdout)
        self.assertIn('回收失效锁', p.stderr)

    def test_live_lock_is_not_stolen(self):
        lockdir = self.tmp / 'live.lock'
        env = self._base_env({'BENCH_LOCKDIR': str(lockdir)})
        holder = subprocess.Popen(
            ['/bin/bash', '-c', f'source "{LIB}"; bench_acquire_lock "{lockdir}"; echo HELD; sleep 1.2; bench_release_lock "{lockdir}"'],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env,
        )
        self.assertEqual(holder.stdout.readline().strip(), 'HELD')
        t0 = time.monotonic()
        p = subprocess.run(
            ['/bin/bash', '-c', f'set -euo pipefail; source "{LIB}"; bench_acquire_lock "{lockdir}"; bench_release_lock "{lockdir}"; echo WAITED_OK'],
            capture_output=True, text=True, env=env, timeout=10,
        )
        elapsed = time.monotonic() - t0
        holder.wait(timeout=5)
        holder.stdout.close()
        holder.stderr.close()
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertIn('WAITED_OK', p.stdout)
        self.assertNotIn('回收失效锁', p.stderr)
        self.assertGreaterEqual(elapsed, 0.8, '有效锁不应被提前抢占')

    def test_pgrep_x_godot_gate_waits_when_4_running(self):
        # 假 pgrep：严格断言收到 -x Godot；前 2 次返回 4 个 PID，第 3 次返回 3 个 PID
        fakebin = self.tmp / 'bin'
        fakebin.mkdir()
        counter = self.tmp / 'pgrep_cnt'
        counter.write_text('0')
        make_exec(fakebin / 'pgrep', f'''#!/bin/sh
if [ "$1" != "-x" ] || [ "$2" != "Godot" ]; then
  echo "BAD_PGREP_ARGS:$*" >&2
  exit 99
fi
n=$(cat "{counter}")
n=$((n + 1))
echo "$n" > "{counter}"
if [ "$n" -le 2 ]; then
  printf '101\\n102\\n103\\n104\\n'
else
  printf '101\\n102\\n103\\n'
fi
''')
        fake_godot = make_exec(self.tmp / 'fake_godot', '''#!/bin/sh
out=""
has_dummy=0
prev=""
for a in "$@"; do
  if [ "$prev" = "--audio-driver" ] && [ "$a" = "Dummy" ]; then has_dummy=1; fi
  case "$a" in --out=*) out="${a#--out=}" ;; esac
  prev="$a"
done
echo "HOME=$HOME"
echo "DUMMY=$has_dummy"
[ -n "$out" ] && echo '{"ok":true}' > "$out"
exit 0
''')
        proj = self.tmp / 'proj'
        proj.mkdir()
        (proj / 'project.godot').write_text('')
        logf = self.tmp / 'run.log'
        outf = self.tmp / 'run.json'
        env = self._base_env({'PATH': f'{fakebin}:{os.environ["PATH"]}'})
        p = subprocess.run(
            ['/bin/bash', str(LIB), 'run',
             '--godot', str(fake_godot), '--proj', str(proj), '--name', 'gate_test',
             '--scene', 'res://tests/fake.tscn', '--log', str(logf), '--out', str(outf)],
            capture_output=True, text=True, env=env, timeout=15,
        )
        self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
        self.assertGreaterEqual(int(counter.read_text().strip()), 3)
        log_txt = logf.read_text()
        self.assertIn('DUMMY=1', log_txt)
        home_line = [ln for ln in log_txt.splitlines() if ln.startswith('HOME=')][0]
        used_home = home_line.split('=', 1)[1]
        self.assertNotEqual(used_home, os.environ.get('HOME', ''))
        self.assertFalse(Path(used_home).exists(), '临时 HOME 应在结束后删除')

    def test_failure_conditions_exit_nonzero(self):
        proj = self.tmp / 'proj'
        proj.mkdir()
        (proj / 'project.godot').write_text('')
        fakebin = self.tmp / 'bin_zero'
        fakebin.mkdir()
        make_exec(fakebin / 'pgrep', '#!/bin/sh\nexit 1\n')
        env = self._base_env({'PATH': f'{fakebin}:{os.environ["PATH"]}'})

        cases = [
            ('exit_nonzero', '#!/bin/sh\necho boom\nexit 7\n', 7),
            ('script_error', '#!/bin/sh\necho "SCRIPT ERROR: oops"\nfor a in "$@"; do case "$a" in --out=*) echo "{}" > "${a#--out=}";; esac; done\nexit 0\n', 5),
            ('vp_not_isolated', '#!/bin/sh\necho "VP_TEST_MODE|entry=x|real=true|isolated=true"\nfor a in "$@"; do case "$a" in --out=*) echo "{}" > "${a#--out=}";; esac; done\nexit 0\n', 6),
            ('vp_isolated_ok', '#!/bin/sh\necho "VP_TEST_MODE|entry=x|real=false|isolated=false"\nfor a in "$@"; do case "$a" in --out=*) echo "{}" > "${a#--out=}";; esac; done\nexit 0\n', 0),
            ('missing_json', '#!/bin/sh\necho ok\nexit 0\n', 4),
        ]
        for tag, body, want_rc in cases:
            fg = make_exec(self.tmp / f'godot_{tag}', body)
            logf = self.tmp / f'{tag}.log'
            outf = self.tmp / f'{tag}.json'
            p = subprocess.run(
                ['/bin/bash', str(LIB), 'run',
                 '--godot', str(fg), '--proj', str(proj), '--name', tag,
                 '--scene', 'res://tests/fake.tscn', '--log', str(logf), '--out', str(outf)],
                capture_output=True, text=True, env=env, timeout=15,
            )
            self.assertEqual(p.returncode, want_rc, f'{tag}: {p.stdout}\n{p.stderr}')

    def test_parallel_fail_fast_no_all_done(self):
        marker = self.tmp / 'ran.txt'
        script = f'''
set -euo pipefail
source "{LIB}"
bench_run_parallel 2 \
  "echo j1 >> '{marker}'; exit 9" \
  "sleep 0.3; echo j2 >> '{marker}'; exit 0" \
  "echo j3 >> '{marker}'; exit 0" \
  "echo j4 >> '{marker}'; exit 0"
echo ALL_DONE
'''
        p = subprocess.run(['/bin/bash', '-c', script], capture_output=True, text=True, env=self._base_env(), timeout=15)
        self.assertNotEqual(p.returncode, 0)
        self.assertNotIn('ALL_DONE', p.stdout)
        ran = marker.read_text().splitlines() if marker.exists() else []
        self.assertNotIn('j3', ran, f'失败后不应继续派发 j3，实际运行：{ran}')
        self.assertNotIn('j4', ran, f'失败后不应继续派发 j4，实际运行：{ran}')

    def test_fp_check_pass_and_mismatch_under_bash32(self):
        repo = self.tmp / 'repo'
        proj = repo / '03_再刷重制_Godot/01_Godot工程'
        (proj / 'modes').mkdir(parents=True)
        (proj / 'project.godot').write_text('config_version=5\n')
        (proj / 'modes/a.gd').write_text('const X := 1\n')
        subprocess.run(['git', 'init', '-q'], cwd=repo, check=True)
        subprocess.run(['git', 'config', 'user.email', 't@t.local'], cwd=repo, check=True)
        subprocess.run(['git', 'config', 'user.name', 't'], cwd=repo, check=True)
        subprocess.run(['git', 'add', '.'], cwd=repo, check=True)
        subprocess.run(['git', 'commit', '-q', '-m', 'init'], cwd=repo, check=True)

        # 正常通过（含 LC_ALL=C 测 Bash 3.2 UTF-8 括号拼接）
        for lc in ['C', 'en_US.UTF-8']:
            p = subprocess.run(
                ['/bin/bash', str(LIB), 'fp-check', str(repo), str(proj), 'HEAD', 'modes/a.gd'],
                capture_output=True, text=True, env=self._base_env({'LC_ALL': lc}), timeout=10,
            )
            self.assertEqual(p.returncode, 0, f'LC_ALL={lc}: {p.stderr}')
            self.assertIn('指纹通过', p.stdout)

        # 修改文件后应返回 3
        (proj / 'modes/a.gd').write_text('const X := 2\n')
        p2 = subprocess.run(
            ['/bin/bash', str(LIB), 'fp-check', str(repo), str(proj), 'HEAD', 'modes/a.gd'],
            capture_output=True, text=True, env=self._base_env(), timeout=10,
        )
        self.assertEqual(p2.returncode, 3, p2.stdout + p2.stderr)
        self.assertIn('基线指纹不符', p2.stderr)

    def test_t692_and_t678_scripts_use_common_lib(self):
        targets = [
            ROOT / '00_项目管理/归档/交付截图/luiluu_t692/量数/run.sh',
            ROOT / '00_项目管理/交付截图/luiluu_t678/T678_量数/r1/run_r1.sh',
            ROOT / '00_项目管理/交付截图/luiluu_t678/T678_量数/r2/run_r2.sh',
        ]
        for path in targets:
            txt = path.read_text(encoding='utf-8')
            self.assertIn('量数公共.sh', txt, f'{path.name} 未引用量数公共.sh')
            self.assertIn('set -euo pipefail', txt, f'{path.name} 未开 set -euo pipefail')
            self.assertNotIn('$rev（', txt, f'{path.name} 含未加花括号的 $rev（')
            p = subprocess.run(['/bin/bash', '-n', str(path)], capture_output=True, text=True, timeout=10)
            self.assertEqual(p.returncode, 0, f'{path.name} bash -n 失败: {p.stderr}')


if __name__ == '__main__':
    unittest.main()
