#!/usr/bin/env python3
"""T725 量数公共.sh 回归测试：失效锁回收、pgrep -x Godot 整机≤4守卫、任一子进程失败即非零退出（不打 ALL_DONE）、基线指纹校验与 Bash 3.2/Zsh 兼容。"""
import json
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

    def test_stale_output_not_accepted_and_fresh_output_published(self):
        proj = self.tmp / 'proj'
        proj.mkdir()
        (proj / 'project.godot').write_text('')
        fakebin = self.tmp / 'bin_zero_stale'
        fakebin.mkdir()
        make_exec(fakebin / 'pgrep', '#!/bin/sh\nexit 1\n')
        env = self._base_env({'PATH': f'{fakebin}:{os.environ["PATH"]}'})

        out_dir = self.tmp / 'out_stale'
        out_dir.mkdir()
        outf = out_dir / 'res.json'
        outf.write_text('{"stale": true}\n', encoding='utf-8')

        # 1) 旧文件残留，本次替身退出 0 但不写 --out：必须失败退出 4，且不破坏原文件、不留暂存目录
        fg_nowrite = make_exec(self.tmp / 'godot_nowrite', '#!/bin/sh\necho ok\nexit 0\n')
        p = subprocess.run(
            ['/bin/bash', str(LIB), 'run',
             '--godot', str(fg_nowrite), '--proj', str(proj), '--name', 'stale_nowrite',
             '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / 'stale_nowrite.log'), '--out', str(outf)],
            capture_output=True, text=True, env=env, timeout=15,
        )
        self.assertEqual(p.returncode, 4, p.stdout + p.stderr)
        self.assertEqual(json.loads(outf.read_text(encoding='utf-8')), {'stale': True})
        self.assertEqual(list(out_dir.glob('.bench_stage_*')), [])

        # 2) 同名重跑写入合法新 JSON（同时覆盖 /bin/bash 与 /bin/zsh）：必须发布新内容且清理暂存目录
        fg_fresh = make_exec(
            self.tmp / 'godot_fresh',
            '#!/bin/sh\nfor a in "$@"; do case "$a" in --out=*) echo \'{"fresh": 2}\' > "${a#--out=}";; esac; done\nexit 0\n',
        )
        p2 = subprocess.run(
            ['/bin/bash', str(LIB), 'run',
             '--godot', str(fg_fresh), '--proj', str(proj), '--name', 'fresh_ok',
             '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / 'fresh_ok.log'), '--out', str(outf)],
            capture_output=True, text=True, env=env, timeout=15,
        )
        self.assertEqual(p2.returncode, 0, p2.stdout + p2.stderr)
        self.assertEqual(json.loads(outf.read_text(encoding='utf-8')), {'fresh': 2})
        self.assertEqual(list(out_dir.glob('.bench_stage_*')), [])

        if Path('/bin/zsh').exists():
            outf_zsh = out_dir / 'res_zsh.json'
            outf_zsh.write_text('{"stale": true}\n', encoding='utf-8')
            pz = subprocess.run(
                ['/bin/zsh', '-c',
                 f'set -euo pipefail; source "{LIB}"; bench_run_godot --godot "{fg_fresh}" --proj "{proj}" '
                 f'--name zsh_fresh --scene res://tests/fake.tscn --log "{self.tmp / "zsh_fresh.log"}" --out "{outf_zsh}"'],
                capture_output=True, text=True, env=env, timeout=15,
            )
            self.assertEqual(pz.returncode, 0, pz.stdout + pz.stderr)
            self.assertEqual(json.loads(outf_zsh.read_text(encoding='utf-8')), {'fresh': 2})

    def test_invalid_json_exits_nonzero_and_blocks_all_done(self):
        proj = self.tmp / 'proj'
        proj.mkdir()
        (proj / 'project.godot').write_text('')
        fakebin = self.tmp / 'bin_zero_badjson'
        fakebin.mkdir()
        make_exec(fakebin / 'pgrep', '#!/bin/sh\nexit 1\n')
        env = self._base_env({'PATH': f'{fakebin}:{os.environ["PATH"]}'})

        bad_payloads = [
            ('literal_invalid', 'invalid JSON'),
            ('truncated', '{"ok": true'),
            ('whitespace_only', '   \n  '),
            ('nan_constant', '{"x": NaN}'),
        ]
        for tag, payload in bad_payloads:
            outf = self.tmp / f'bad_{tag}.json'
            outf.write_text('{"keep_old": 1}\n', encoding='utf-8')
            fg = make_exec(
                self.tmp / f'godot_bad_{tag}',
                f'#!/bin/sh\nfor a in "$@"; do case "$a" in --out=*) printf \'%s\\n\' \'{payload}\' > "${{a#--out=}}";; esac; done\nexit 0\n',
            )
            p = subprocess.run(
                ['/bin/bash', str(LIB), 'run',
                 '--godot', str(fg), '--proj', str(proj), '--name', tag,
                 '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / f'bad_{tag}.log'), '--out', str(outf)],
                capture_output=True, text=True, env=env, timeout=15,
            )
            self.assertEqual(p.returncode, 8, f'{tag}: {p.stdout}\n{p.stderr}')
            # 坏 JSON 不得覆盖已有旧结果
            self.assertEqual(json.loads(outf.read_text(encoding='utf-8')), {'keep_old': 1})

        # 并行队列里首个产出坏 JSON：非零退出、停派后续、不打 ALL_DONE
        marker = self.tmp / 'bad_par_ran.txt'
        fg_bad = make_exec(
            self.tmp / 'godot_par_bad',
            f'#!/bin/sh\necho ran >> "{marker}"\nfor a in "$@"; do case "$a" in --out=*) echo "invalid JSON" > "${{a#--out=}}";; esac; done\nexit 0\n',
        )
        script = f'''
set -euo pipefail
source "{LIB}"
bench_run_parallel 1 \
  "'{LIB}' run --godot '{fg_bad}' --proj '{proj}' --name b1 --scene res://tests/fake.tscn --log '{self.tmp / "b1.log"}' --out '{self.tmp / "b1.json"}'" \
  "'{LIB}' run --godot '{fg_bad}' --proj '{proj}' --name b2 --scene res://tests/fake.tscn --log '{self.tmp / "b2.log"}' --out '{self.tmp / "b2.json"}'"
echo ALL_DONE
'''
        p_par = subprocess.run(['/bin/bash', '-c', script], capture_output=True, text=True, env=env, timeout=15)
        self.assertEqual(p_par.returncode, 8, p_par.stdout + p_par.stderr)
        self.assertNotIn('ALL_DONE', p_par.stdout)
        self.assertEqual(len(marker.read_text().splitlines()), 1, '首场坏 JSON 后不应继续派发第二场')

    def test_t692_run_sh_rejects_stale_and_invalid_json_without_all_done(self):
        t692_run = ROOT / '00_项目管理/归档/交付截图/luiluu_t692/量数/run.sh'
        fakebin = self.tmp / 'bin_zero_t692'
        fakebin.mkdir()
        make_exec(fakebin / 'pgrep', '#!/bin/sh\nexit 1\n')

        # 场景 A：目录已有旧 JSON，替身返回 0 且不写 --out -> 必须非零退出 4、停派 C_32、无 ALL_DONE
        out_stale = self.tmp / 't692_stale'
        out_stale.mkdir()
        (out_stale / 'C_31.json').write_text('{"old": 31}\n', encoding='utf-8')
        (out_stale / 'C_32.json').write_text('{"old": 32}\n', encoding='utf-8')
        calls_a = self.tmp / 't692_calls_a.txt'
        fg_nowrite = make_exec(self.tmp / 't692_fg_nowrite', f'#!/bin/sh\necho "$*" >> "{calls_a}"\nexit 0\n')
        env_a = self._base_env({
            'PATH': f'{fakebin}:{os.environ["PATH"]}',
            'BENCH_GODOT': str(fg_nowrite),
            'T692_OUT': str(out_stale),
            'TPLS': 'C',
            'FLOORS': '31 32',
            'P': '1',
        })
        pa = subprocess.run(['/bin/bash', str(t692_run), 'test_stale'], capture_output=True, text=True, env=env_a, timeout=20)
        self.assertEqual(pa.returncode, 4, pa.stdout + pa.stderr)
        self.assertNotIn('ALL_DONE', pa.stdout)
        self.assertEqual(len(calls_a.read_text().splitlines()), 1, 'C_31 缺新产物后不应派发 C_32')

        # 场景 B：替身写出字面文本 invalid JSON -> 必须非零退出 8、停派 C_32、无 ALL_DONE
        out_bad = self.tmp / 't692_bad'
        out_bad.mkdir()
        calls_b = self.tmp / 't692_calls_b.txt'
        fg_bad = make_exec(
            self.tmp / 't692_fg_bad',
            f'#!/bin/sh\necho "$*" >> "{calls_b}"\nfor a in "$@"; do case "$a" in --out=*) echo "invalid JSON" > "${{a#--out=}}";; esac; done\nexit 0\n',
        )
        env_b = self._base_env({
            'PATH': f'{fakebin}:{os.environ["PATH"]}',
            'BENCH_GODOT': str(fg_bad),
            'T692_OUT': str(out_bad),
            'TPLS': 'C',
            'FLOORS': '31 32',
            'P': '1',
        })
        pb = subprocess.run(['/bin/bash', str(t692_run), 'test_bad'], capture_output=True, text=True, env=env_b, timeout=20)
        self.assertEqual(pb.returncode, 8, pb.stdout + pb.stderr)
        self.assertNotIn('ALL_DONE', pb.stdout)
        self.assertEqual(len(calls_b.read_text().splitlines()), 1, 'C_31 写出坏 JSON 后不应派发 C_32')
        self.assertFalse((out_bad / 'C_31.json').exists(), '坏 JSON 不得发布到最终路径')

    def test_pgrep_error_treated_as_unknown_not_zero(self):
        proj = self.tmp / 'proj'
        proj.mkdir()
        (proj / 'project.godot').write_text('')

        # 1) pgrep 持续返回错误码 3：godot-count 必须非零且不输出 0；run 必须拒绝启动 Godot 并退出 9
        fakebin_err = self.tmp / 'bin_pgrep_err3'
        fakebin_err.mkdir()
        make_exec(fakebin_err / 'pgrep', '#!/bin/sh\nexit 3\n')
        ran_flag = self.tmp / 'should_not_run.txt'
        fg = make_exec(
            self.tmp / 'godot_pgrep_err',
            f'#!/bin/sh\necho RAN > "{ran_flag}"\nfor a in "$@"; do case "$a" in --out=*) echo "{{}}" > "${{a#--out=}}";; esac; done\nexit 0\n',
        )
        env_err = self._base_env({
            'PATH': f'{fakebin_err}:{os.environ["PATH"]}',
            'BENCH_PGREP_MAX_RETRIES': '2',
            'BENCH_PGREP_RETRY_SEC': '0.05',
        })
        pc = subprocess.run(['/bin/bash', str(LIB), 'godot-count'], capture_output=True, text=True, env=env_err, timeout=10)
        self.assertEqual(pc.returncode, 3, pc.stdout + pc.stderr)
        self.assertEqual(pc.stdout.strip(), '', 'pgrep 出错时 godot-count 不得伪报 0')

        pr = subprocess.run(
            ['/bin/bash', str(LIB), 'run',
             '--godot', str(fg), '--proj', str(proj), '--name', 'pgrep_err3',
             '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / 'pgrep_err3.log'), '--out', str(self.tmp / 'pgrep_err3.json')],
            capture_output=True, text=True, env=env_err, timeout=15,
        )
        self.assertEqual(pr.returncode, 9, pr.stdout + pr.stderr)
        self.assertFalse(ran_flag.exists(), 'pgrep 持续失败时绝不能拉起 Godot')

        # 2) pgrep 返回非数字脏输出：同样视为故障
        fakebin_corrupt = self.tmp / 'bin_pgrep_corrupt'
        fakebin_corrupt.mkdir()
        make_exec(fakebin_corrupt / 'pgrep', '#!/bin/sh\necho "not_a_pid"\nexit 0\n')
        env_corrupt = self._base_env({
            'PATH': f'{fakebin_corrupt}:{os.environ["PATH"]}',
            'BENCH_PGREP_MAX_RETRIES': '1',
            'BENCH_PGREP_RETRY_SEC': '0.05',
        })
        pc2 = subprocess.run(['/bin/bash', str(LIB), 'godot-count'], capture_output=True, text=True, env=env_corrupt, timeout=10)
        self.assertNotEqual(pc2.returncode, 0)
        self.assertEqual(pc2.stdout.strip(), '')

        # 3) pgrep 瞬时故障 2 次后恢复（返回 3 个 PID）：等待重试并正常拉起
        fakebin_flaky = self.tmp / 'bin_pgrep_flaky'
        fakebin_flaky.mkdir()
        fcnt = self.tmp / 'flaky_cnt'
        fcnt.write_text('0')
        make_exec(fakebin_flaky / 'pgrep', f'''#!/bin/sh
if [ "$1" != "-x" ] || [ "$2" != "Godot" ]; then exit 99; fi
n=$(cat "{fcnt}")
n=$((n + 1))
echo "$n" > "{fcnt}"
if [ "$n" -le 2 ]; then
  exit 3
fi
printf '101\\n102\\n103\\n'
exit 0
''')
        env_flaky = self._base_env({
            'PATH': f'{fakebin_flaky}:{os.environ["PATH"]}',
            'BENCH_PGREP_MAX_RETRIES': '3',
            'BENCH_PGREP_RETRY_SEC': '0.05',
        })
        pr2 = subprocess.run(
            ['/bin/bash', str(LIB), 'run',
             '--godot', str(fg), '--proj', str(proj), '--name', 'pgrep_flaky_ok',
             '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / 'pgrep_flaky.log'), '--out', str(self.tmp / 'pgrep_flaky.json')],
            capture_output=True, text=True, env=env_flaky, timeout=15,
        )
        self.assertEqual(pr2.returncode, 0, pr2.stdout + pr2.stderr)
        self.assertTrue(ran_flag.exists())
        self.assertGreaterEqual(int(fcnt.read_text().strip()), 3)

    def test_slow_startup_race_hard_caps_at_4(self):
        # 复现并闭环 P1-2：已有 3 个外部 Godot，两个同锁启动，首个在启动 0.9s 后才出现在 pgrep 中并继续存活 0.7s；
        # 第二个在 0.25s（首个尚未可见时）发起。依赖跨车道启动预留，总并发（含启动中）恒 ≤ 4，绝不冲到 5。
        proj = self.tmp / 'proj'
        proj.mkdir()
        (proj / 'project.godot').write_text('')

        fakebin = self.tmp / 'bin_slow_race'
        fakebin.mkdir()
        visible_dir = self.tmp / 'visible_pids'
        visible_dir.mkdir()
        live_dir = self.tmp / 'live_pids'
        live_dir.mkdir()
        peak_log = self.tmp / 'peaks.txt'

        make_exec(fakebin / 'pgrep', f'''#!/bin/sh
if [ "$1" != "-x" ] || [ "$2" != "Godot" ]; then
  echo "BAD_PGREP_ARGS:$*" >&2
  exit 99
fi
printf '101\\n102\\n103\\n'
for f in "{visible_dir}"/*; do
  [ -f "$f" ] && basename "$f"
done
exit 0
''')

        fg_slow = make_exec(self.tmp / 'godot_slow', f'''#!/bin/sh
me="$$"
touch "{live_dir}/$me"
live_n=$(ls -1 "{live_dir}" | wc -l | tr -d ' ')
echo "LIVE=$((3 + live_n))" >> "{peak_log}"
sleep 0.9
touch "{visible_dir}/$me"
vis_n=$(ls -1 "{visible_dir}" | wc -l | tr -d ' ')
echo "VIS=$((3 + vis_n))" >> "{peak_log}"
sleep 0.7
rm -f "{visible_dir}/$me" "{live_dir}/$me"
for a in "$@"; do
  case "$a" in --out=*) echo '{{"pid":'"$me"'}}' > "${{a#--out=}}";; esac
done
exit 0
''')

        env = self._base_env({
            'PATH': f'{fakebin}:{os.environ["PATH"]}',
            'BENCH_POLL_SEC': '0.1',
            'BENCH_MAX_GODOT': '4',
        })
        p1 = subprocess.Popen(
            ['/bin/bash', str(LIB), 'run',
             '--godot', str(fg_slow), '--proj', str(proj), '--name', 'slow1',
             '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / 'slow1.log'), '--out', str(self.tmp / 'slow1.json')],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env,
        )
        time.sleep(0.25)
        p2 = subprocess.Popen(
            ['/bin/bash', str(LIB), 'run',
             '--godot', str(fg_slow), '--proj', str(proj), '--name', 'slow2',
             '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / 'slow2.log'), '--out', str(self.tmp / 'slow2.json')],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env,
        )
        out1, err1 = p1.communicate(timeout=20)
        out2, err2 = p2.communicate(timeout=20)
        self.assertEqual(p1.returncode, 0, out1 + err1)
        self.assertEqual(p2.returncode, 0, out2 + err2)

        lines = peak_log.read_text().splitlines()
        self.assertTrue(lines, '应记录并发观测值')
        max_live = max(int(ln.split('=')[1]) for ln in lines if ln.startswith('LIVE='))
        max_vis = max(int(ln.split('=')[1]) for ln in lines if ln.startswith('VIS='))
        self.assertLessEqual(max_live, 4, f'含启动中进程的整机并发超 4：{lines}')
        self.assertLessEqual(max_vis, 4, f'pgrep 可见进程数超 4：{lines}')

    def test_concurrent_burst_hard_caps_at_4_with_slot_reservation(self):
        # 0 个外部进程，6 个并发同时发起，均延迟 0.4s 才出现在 pgrep 中；峰值并发恒 ≤ 4
        proj = self.tmp / 'proj'
        proj.mkdir()
        (proj / 'project.godot').write_text('')

        fakebin = self.tmp / 'bin_burst'
        fakebin.mkdir()
        visible_dir = self.tmp / 'burst_vis'
        visible_dir.mkdir()
        live_dir = self.tmp / 'burst_live'
        live_dir.mkdir()
        peak_log = self.tmp / 'burst_peaks.txt'

        make_exec(fakebin / 'pgrep', f'''#!/bin/sh
if [ "$1" != "-x" ] || [ "$2" != "Godot" ]; then exit 99; fi
found=0
for f in "{visible_dir}"/*; do
  if [ -f "$f" ]; then
    basename "$f"
    found=1
  fi
done
[ "$found" -eq 1 ] && exit 0
exit 1
''')

        fg_burst = make_exec(self.tmp / 'godot_burst', f'''#!/bin/sh
me="$$"
touch "{live_dir}/$me"
live_n=$(ls -1 "{live_dir}" | wc -l | tr -d ' ')
echo "$live_n" >> "{peak_log}"
sleep 0.4
touch "{visible_dir}/$me"
sleep 0.4
rm -f "{visible_dir}/$me" "{live_dir}/$me"
for a in "$@"; do
  case "$a" in --out=*) echo '{{"ok":true}}' > "${{a#--out=}}";; esac
done
exit 0
''')

        env = self._base_env({
            'PATH': f'{fakebin}:{os.environ["PATH"]}',
            'BENCH_POLL_SEC': '0.1',
            'BENCH_MAX_GODOT': '4',
        })
        procs = [
            subprocess.Popen(
                ['/bin/bash', str(LIB), 'run',
                 '--godot', str(fg_burst), '--proj', str(proj), '--name', f'b{i}',
                 '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / f'b{i}.log'), '--out', str(self.tmp / f'b{i}.json')],
                stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env,
            )
            for i in range(6)
        ]
        for idx, p in enumerate(procs):
            out, err = p.communicate(timeout=25)
            self.assertEqual(p.returncode, 0, f'b{idx} failed: {out}\n{err}')

        peaks = [int(x) for x in peak_log.read_text().splitlines() if x.strip()]
        self.assertEqual(len(peaks), 6)
        self.assertLessEqual(max(peaks), 4, f'6 并发突发峰值超过 4：{peaks}')

    def test_orphaned_slot_after_sigkill_protects_until_child_exits(self):
        # 已有 3 个外部 Godot；启动器 1 拉起慢子进程后遭 SIGKILL；子进程活着期间预留槽继续挡住启动器 2；
        # 子进程退出后启动器 2 自动回收孤儿预留槽并顺利通过。
        proj = self.tmp / 'proj'
        proj.mkdir()
        (proj / 'project.godot').write_text('')

        fakebin = self.tmp / 'bin_orphan'
        fakebin.mkdir()
        make_exec(fakebin / 'pgrep', '#!/bin/sh\nif [ "$1" != "-x" ] || [ "$2" != "Godot" ]; then exit 99; fi\nprintf "101\\n102\\n103\\n"\nexit 0\n')

        child_pid_file = self.tmp / 'orphan_child.pid'
        fg_orphan = make_exec(self.tmp / 'godot_orphan', f'''#!/bin/sh
echo "$$" > "{child_pid_file}"
sleep 1.2
exit 0
''')
        fg_next = make_exec(self.tmp / 'godot_next', '''#!/bin/sh
for a in "$@"; do case "$a" in --out=*) echo '{"ok":true}' > "${a#--out=}";; esac; done
exit 0
''')

        env = self._base_env({
            'PATH': f'{fakebin}:{os.environ["PATH"]}',
            'BENCH_POLL_SEC': '0.1',
            'BENCH_MAX_GODOT': '4',
        })
        p1 = subprocess.Popen(
            ['/bin/bash', str(LIB), 'run',
             '--godot', str(fg_orphan), '--proj', str(proj), '--name', 'orphan1',
             '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / 'orphan1.log')],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env,
        )
        # 等子进程真正启动（拿到 child PID 且预留槽已落盘）
        deadline = time.monotonic() + 5.0
        while not child_pid_file.exists() and time.monotonic() < deadline:
            time.sleep(0.05)
        self.assertTrue(child_pid_file.exists(), 'orphan1 子进程未启动')
        time.sleep(0.15)
        # 强杀启动器 1（不杀孤儿子进程）
        p1.send_signal(signal.SIGKILL)
        p1.wait(timeout=5)
        p1.stdout.close()
        p1.stderr.close()

        t0 = time.monotonic()
        p2 = subprocess.run(
            ['/bin/bash', str(LIB), 'run',
             '--godot', str(fg_next), '--proj', str(proj), '--name', 'after_orphan',
             '--scene', 'res://tests/fake.tscn', '--log', str(self.tmp / 'after_orphan.log'), '--out', str(self.tmp / 'after_orphan.json')],
            capture_output=True, text=True, env=env, timeout=15,
        )
        elapsed = time.monotonic() - t0
        self.assertEqual(p2.returncode, 0, p2.stdout + p2.stderr)
        self.assertGreaterEqual(elapsed, 0.7, f'孤儿子进程尚未退出时不应提前放行（仅等了 {elapsed:.2f}s）')


if __name__ == '__main__':
    unittest.main()
