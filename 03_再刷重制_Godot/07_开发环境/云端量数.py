#!/usr/bin/env python3
"""云端量数：一条命令把长量数搬到 GitHub Actions（T875，D504）。用法见 云端测试.md「云端量数」。

Mac 端
  run <场景> --name 名 --seeds 1-4 --shards 4 [--each 键=值,值] [--add 文件] -- 探针参数…
      传产物快照 → 推 ci-bench/<名> → 先跑 2 片和本机同种子逐位比（对不上就停）→ 跑其余 → 合并 JSON → 删分支和附件
  wait <名>    接着等（断网、前台超时后用同一条）
  rerun <名>   只补跑没出结果的
CI 端（工作流 .github/workflows/cloud-bench.yml 调用）：plan、shard

探针参数里 {SEED} 换种子、{键} 换 --each 的值、{OUT} 换输出路径前缀；没写 {SEED}／{OUT} 时自动补 --seed={SEED}、--out={OUT}.json。
返回码：0 全部出齐，1 有任务没出结果（rerun），2 出错，3 本机和云端对不上，124 还没跑完（wait）。
"""
import argparse
import itertools
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
PROJECT_REL = '03_再刷重制_Godot/01_Godot工程'
TOOL_REL = '03_再刷重制_Godot/07_开发环境/云端量数.py'
FLOW_REL = '.github/workflows/cloud-bench.yml'
JOB_REL = '.ci-bench/job.json'
STATE_ROOT = ROOT / '04_验证/本地结果/云端量数'
FLOW_NAME = '云端量数'
FLOW_FILE = Path(FLOW_REL).name
BRANCH_PREFIX = 'ci-bench/'
MAX_SHARDS = 12  # 所有量数加起来同时最多这么多片，给总装全量留位置
CHECK_JOBS = 2
CJK = re.compile('[\u3000-\u9fff\uff00-\uffef]')


class Pending(Exception):
    """云端还没跑完。"""


def say(*a):
    print('[云端量数]', *a, flush=True)


def sh(cmd, check=True, timeout=120, **kw):
    """每条都带时限：网络抖的时候 gh／git 会一直挂着。超时当失败（124）。"""
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, **kw)
    except subprocess.TimeoutExpired:
        p = subprocess.CompletedProcess(cmd, 124, '', '超过 %d 秒没返回' % timeout)
    if check and p.returncode:
        raise RuntimeError('%s 失败：%s' % (' '.join(map(str, cmd[:4])), p.stderr.strip()[-400:]))
    return p


def git(*args, root=None, **kw):
    return sh(['git', '-C', str(root or ROOT), '-c', 'core.quotepath=false'] + list(args), **kw).stdout.strip()


def remote_name():
    names = git('remote').split()
    for n in ('github', 'origin'):
        if n in names:
            return n
    raise RuntimeError('没有 github／origin 远端')


# ---------- 任务表 ----------

def parse_seeds(text):
    out = []
    for part in text.split(','):
        lo, _, hi = part.partition('-')
        out += range(int(lo), int(hi or lo) + 1)
    if not out or len(set(out)) != len(out):
        raise RuntimeError('种子范围写错了：%s' % text)
    return out


def make_jobs(seeds, each, args):
    """种子 × 每个 --each 值的组合。任务号只用字母数字（云端日志只打编号）。"""
    args = list(args)
    if not any('{SEED}' in a for a in args):
        args.append('--seed={SEED}')
    if not any('{OUT}' in a for a in args):
        args.append('--out={OUT}.json')
    keys, values = [], []
    for e in each:
        k, sep, v = e.partition('=')
        if not sep or not v:
            raise RuntimeError('--each 写成 键=值,值：%s' % e)
        if not any('{%s}' % k in a for a in args):
            raise RuntimeError('探针参数里没有 {%s}' % k)
        keys.append(k)
        values.append(v.split(','))
    jobs = []
    for seed in seeds:
        for n, combo in enumerate(itertools.product(*values)):
            sub = {'SEED': str(seed), **dict(zip(keys, combo))}
            done = []
            for a in args:
                for k, v in sub.items():
                    a = a.replace('{%s}' % k, v)
                done.append(a)
            jobs.append({'id': 's%d%s' % (seed, 'e%d' % n if keys else ''), 'seed': seed, 'each': dict(zip(keys, combo)), 'args': done})
    return jobs


def split(jobs, shards):
    n = max(1, min(shards, MAX_SHARDS, len(jobs)))
    return [[j['id'] for j in jobs[i::n]] for i in range(n)]


# ---------- 结果 ----------

def clean(x):
    """去掉带中文的键和字符串：附件公开可下，只留编号和数字。"""
    if isinstance(x, dict):
        return {k: clean(v) for k, v in x.items() if not CJK.search(k) and not (isinstance(v, str) and CJK.search(v))}
    if isinstance(x, list):
        return [clean(v) for v in x if not (isinstance(v, str) and CJK.search(v))]
    return x


def collect(raw, job_id, rc, log_text, seconds):
    result, ok = {}, True
    for f in sorted(Path(raw).glob(job_id + '.*')):
        try:
            if f.suffix == '.json':
                result[f.name] = clean(json.loads(f.read_text()))
            elif f.suffix == '.jsonl':
                result[f.name] = [clean(json.loads(line)) for line in f.read_text().splitlines() if line.strip()]
        except ValueError:
            ok = False
    errors = log_text.count('SCRIPT ERROR')
    empty = any(not v or (isinstance(v, dict) and v.get('rows') == []) for v in result.values())
    ok = ok and rc == 0 and errors == 0 and bool(result) and not empty
    return {'ok': ok, 'rc': rc, 'seconds': round(seconds), 'errors': errors, 'result': result}


def first_diff(a, b, ignore, path=''):
    """逐位比；返回第一处不同的位置，相同返回 None。"""
    if isinstance(a, dict) and isinstance(b, dict):
        for k in sorted(set(a) | set(b)):
            if k in ignore:
                continue
            if k not in a or k not in b:
                return '%s/%s（只有一边有）' % (path, k)
            d = first_diff(a[k], b[k], ignore, path + '/' + k)
            if d:
                return d
        return None
    if isinstance(a, list) and isinstance(b, list):
        if len(a) != len(b):
            return '%s（长度 %d／%d）' % (path, len(a), len(b))
        for i, (x, y) in enumerate(zip(a, b)):
            d = first_diff(x, y, ignore, '%s/%d' % (path, i))
            if d:
                return d
        return None
    return None if type(a) is type(b) and a == b else '%s（%r／%r）' % (path, a, b)


def godot_cmd(godot, project, scene, args):
    return [godot, '--headless', '--audio-driver', 'Dummy', '--path', str(project),
            '-s', 'res://tests/test_main_loop.gd', scene, '--'] + args


def run_jobs(jobs, scene, godot, work, parallel, timeout, wrap=None):
    """同时跑 parallel 条；每条单独的 HOME（不碰真实存档）。出一条写一条 work/out/<号>.json。"""
    raw, out = Path(work) / 'raw', Path(work) / 'out'
    raw.mkdir(parents=True, exist_ok=True)
    out.mkdir(parents=True, exist_ok=True)
    todo, live, done = list(jobs), {}, {}
    try:
        while todo or live:
            while todo and len(live) < parallel:
                j = todo.pop(0)
                home = raw / ('home_' + j['id'])
                home.mkdir(exist_ok=True)
                cmd = godot_cmd(godot, ROOT / PROJECT_REL, scene, [a.replace('{OUT}', str(raw / j['id'])) for a in j['args']])
                cmd = ['perl', '-e', 'alarm shift; exec @ARGV', str(timeout)] + cmd
                log = open(raw / (j['id'] + '.log'), 'w')
                live[j['id']] = (subprocess.Popen(wrap(cmd) if wrap else cmd, stdout=log, stderr=subprocess.STDOUT,
                                                  env=dict(os.environ, HOME=str(home))), time.time())
                log.close()
            for jid, (p, start) in list(live.items()):
                if p.poll() is None:
                    continue
                del live[jid]
                text = (raw / (jid + '.log')).read_text(errors='ignore')
                r = done[jid] = collect(raw, jid, p.returncode, text, time.time() - start)
                (out / (jid + '.json')).write_text(json.dumps(r))
                say(jid, 'ok' if r['ok'] else 'BAD', 'rc=%d' % r['rc'], 'sec=%d' % r['seconds'], 'err=%d' % r['errors'])
                for at in re.findall(r'res://[A-Za-z0-9_./]+:\d+', text)[:3] if not r['ok'] else []:
                    say('  ', at)
            time.sleep(1)
    finally:
        for p, _ in live.values():
            p.terminate()  # 只停自己起的
    return done


# ---------- 状态与推送 ----------

def state_dir(name):
    return STATE_ROOT / name


def save(st):
    d = state_dir(st['name'])
    d.mkdir(parents=True, exist_ok=True)
    (d / 'state.json').write_text(json.dumps(st, ensure_ascii=False, indent=1))
    merged = {'name': st['name'], 'scene': st['scene'], 'head': st['head'],
              'jobs': {j['id']: {'seed': j['seed'], 'each': j['each'], **st['done'].get(j['id'], {'ok': False})} for j in st['jobs']}}
    (d / 'merged.json').write_text(json.dumps(merged, ensure_ascii=False, indent=1))


def load(name):
    f = state_dir(name) / 'state.json'
    if not f.is_file():
        raise RuntimeError('没有叫 %s 的量数（%s）' % (name, f))
    return json.loads(f.read_text())


def make_commit(head, files, message, root=None):
    """在 head 上叠几个文件做一个提交。用临时索引，不动工作区、分支和暂存区。files：{仓内路径: blob 号}。"""
    with tempfile.TemporaryDirectory() as tmp:
        env = dict(os.environ, GIT_INDEX_FILE=os.path.join(tmp, 'index'))
        git('read-tree', head, root=root, env=env)
        for path, blob in files.items():
            git('update-index', '--add', '--cacheinfo', '100644,%s,%s' % (blob, path), root=root, env=env)
        tree = git('write-tree', root=root, env=env)
        return git('commit-tree', tree, '-p', head, '-m', message, root=root)


def upload_generated():
    p = sh([sys.executable, str(HERE / '云端选测.py'), 'upload'], cwd=ROOT, timeout=3600)
    m = re.search(r'^GENERATED_REF=(\S+) (\S+)$', p.stdout, re.M)
    if not m:
        raise RuntimeError('产物快照没传成：%s' % p.stderr.strip()[-300:])
    return m.group(1), m.group(2)


def gh_json(*args):
    """gh 读接口；断网等失败返回 None，调用处接着等。"""
    p = sh(['gh'] + list(args), check=False, cwd=ROOT)
    try:
        return json.loads(p.stdout) if p.returncode == 0 else None
    except ValueError:
        return None


def free_slots(branch):
    """别的量数在跑的片数从 12 里扣掉（片数写在提交标题末尾 p<N>）。查不到按没有别人算。"""
    runs = gh_json('run', 'list', '-L', '50', '--json', 'workflowName,status,headBranch,displayTitle') or []
    used = 0
    for r in runs:
        m = re.search(r' p(\d+)$', r.get('displayTitle', ''))
        if m and r.get('workflowName') == FLOW_NAME and r.get('status') != 'completed' and r.get('headBranch') != branch:
            used += int(m.group(1))
    return MAX_SHARDS - used


def check_branch(st, branch):
    """强推前看远端同名分支：不是本机这次量数推的就停（别的机器撞名，强推会盖掉人家的）。返回远端现在的提交，没有是空串。"""
    out = sh(['git', '-C', str(ROOT), 'ls-remote', remote_name(), 'refs/heads/' + branch]).stdout.split()
    if out and out[0] not in st.get('commits', []):
        raise RuntimeError('远端已有 %s（%s），不是这次量数推的：换个 --name，或确认没人用后手动删' % (branch, out[0][:9]))
    return out[0] if out else ''


def dispatch(st, ids, shards, deadline):
    branch = BRANCH_PREFIX + st['name']
    check_branch(st, branch)  # 先查一次，免得传完产物才发现撞名
    jobs = [j for j in st['jobs'] if j['id'] in ids]
    groups = split(jobs, shards)
    while True:
        free = free_slots(branch)
        if free >= 1:
            break
        if time.time() > deadline:
            raise Pending('别的量数占着 %d 片，还没轮到' % MAX_SHARDS)
        say('别的量数占满 %d 片，等一分钟' % MAX_SHARDS)
        time.sleep(60)
    parallel = min(len(groups), free)
    gen_ref, gen = upload_generated()
    spec = {'scene': st['scene'], 'jobs': jobs, 'shards': groups, 'parallel': parallel, 'per_shard': st['per_shard'],
            'timeout': st['timeout'], 'generated_ref': gen_ref, 'generated_commit': gen}
    blob = sh(['git', '-C', str(ROOT), 'hash-object', '-w', '--stdin'], input=json.dumps(spec, ensure_ascii=False, indent=1)).stdout.strip()
    files = dict(st['overlay'])
    files[JOB_REL] = blob
    commit = make_commit(st['head'], files, 'ci bench %s p%d' % (st['name'], parallel))
    lease = '--force-with-lease=refs/heads/%s:%s' % (branch, check_branch(st, branch))  # 查完到推之间别人抢先建了也不会盖
    st.setdefault('commits', []).append(commit)  # 先记账再推：推完断网时下次还认得是自己的
    save(st)
    sh(['git', '-C', str(ROOT), 'push', lease, '--no-verify', remote_name(), '%s:refs/heads/%s' % (commit, branch)], timeout=900)
    st['pushed'] = {'branch': branch, 'commit': commit, 'time': time.time()}
    save(st)
    say('已推 %s：%d 条，分 %d 片（同时 %d 片）' % (branch, len(jobs), len(groups), parallel))


def fetch_results(st, deadline, interval):
    """等这一轮跑完，下载附件并入 st['done']，再删分支和附件。"""
    pushed = st['pushed']
    warned = False
    while True:
        runs = gh_json('run', 'list', '--workflow', FLOW_FILE, '--commit', pushed['commit'], '--json', 'databaseId,status,url')
        if runs and runs[0]['status'] == 'completed':
            run = runs[0]
            arts = gh_json('api', 'repos/{owner}/{repo}/actions/runs/%d/artifacts?per_page=100' % run['databaseId'])
            if arts is not None:
                with tempfile.TemporaryDirectory() as tmp:
                    if not arts['artifacts'] or sh(['gh', 'run', 'download', str(run['databaseId']), '-D', tmp], check=False, cwd=ROOT, timeout=600).returncode == 0:
                        got = {f.stem: json.loads(f.read_text()) for f in Path(tmp).rglob('*.json')}
                        break
        elif runs == [] and time.time() - pushed['time'] > 600:
            st['pushed'] = None
            save(st)
            raise RuntimeError('推上去 10 分钟还没有运行记录，看 GitHub Actions「云端量数」（额度、账单、工作流）')
        if runs is None and not warned:
            say('暂时连不上 GitHub，接着等')
            warned = True
        if time.time() > deadline:
            raise Pending('云端还在跑%s' % ('：' + runs[0]['url'] if runs else ''))
        time.sleep(interval)
    st['done'].update({k: v for k, v in got.items() if v.get('ok') or not st['done'].get(k, {}).get('ok')})
    say('运行结束，收回 %d 条：%s' % (len(got), run['url']))
    for a in arts['artifacts']:
        if sh(['gh', 'api', '-X', 'DELETE', 'repos/{owner}/{repo}/actions/artifacts/%d' % a['id']], check=False, cwd=ROOT).returncode:
            say('附件 %d 没删掉（保留 1 天自动过期）' % a['id'])
    if sh(['git', '-C', str(ROOT), 'push', '--no-verify', remote_name(), '--delete', pushed['branch']], check=False).returncode:
        say('分支 %s 没删掉，稍后手动删' % pushed['branch'])
    st['pushed'] = None
    save(st)


def local_check(st, ids):
    """本机跑同样的任务（占共用槽），和云端逐位比。"""
    if git('rev-parse', 'HEAD') != st['head']:
        raise RuntimeError('HEAD 已经不是推上去的 %s，本机对照会对错版本；切回去再 wait' % st['head'][:9])
    godot = os.environ.get('GODOT') or str(HERE / 'godot')
    work = state_dir(st['name']) / 'local'
    shutil.rmtree(work, ignore_errors=True)
    wrap = lambda cmd: [sys.executable, str(HERE / '占槽.py'), '--label', st['name'], '--'] + cmd
    say('本机跑同样的 %d 条做对照' % len(ids))
    local = run_jobs([j for j in st['jobs'] if j['id'] in ids], st['scene'], godot, work, 1, st['timeout'], wrap)
    return compare(st, ids, local)


def compare(st, ids, local):
    ignore = set(st['ignore'])
    bad = False
    for jid in ids:
        if not local[jid]['ok']:
            raise RuntimeError('本机这条没跑出结果：%s（日志 %s）' % (jid, state_dir(st['name']) / 'local/raw'))
        d = first_diff(local[jid]['result'], st['done'][jid]['result'], ignore)
        say(jid, '本机＝云端' if d is None else '对不上 %s' % d)
        bad = bad or d is not None
    return not bad


def advance(st, a):
    deadline = time.time() + a.wait
    while True:
        check_ids = [j['id'] for j in st['jobs'][:CHECK_JOBS]]
        if st['pushed']:
            fetch_results(st, deadline, a.interval)
        missing = [j['id'] for j in st['jobs'] if not st['done'].get(j['id'], {}).get('ok')]
        if st['mismatch']:
            say('本机和云端对不上，已停。看 %s；忽略计时类字段用 --ignore 换个 --name 重跑' % (state_dir(st['name']) / 'merged.json'))
            return 3
        if not st['checked'] and all(st['done'].get(i, {}).get('ok') for i in check_ids):
            if local_check(st, check_ids):
                st['checked'] = True
                st['sent'] = False
                save(st)
                continue
            st['mismatch'] = True
            save(st)
            continue
        if not missing:
            say('全部 %d 条出齐：%s' % (len(st['jobs']), state_dir(st['name']) / 'merged.json'))
            return 0
        if st['sent']:
            say('没出结果 %d 条：%s。补跑：python3 %s rerun %s' % (len(missing), ' '.join(missing), TOOL_REL, st['name']))
            return 1
        ids = [i for i in check_ids if i in missing] if not st['checked'] else missing  # 对照片里已出结果的不重跑
        dispatch(st, ids, len(ids) if not st['checked'] else st['shards'], deadline)
        st['sent'] = True
        save(st)


def check_picked(name):
    """第二段没选上的名字不许开跑：直接拿以前存下的命令跑也一样拦（选单只认 重量第二段.json，由 重量台子.py 读）"""
    sys.path.insert(0, str(HERE))
    import 重量台子
    if name in 重量台子.STAGE2_OFF:
        raise RuntimeError('%s 没选进第二段（重量第二段.json），没有开跑：先加进去再重出计划' % name)


def cmd_run(a):
    check_picked(a.name)
    if not re.fullmatch(r'[a-z0-9][a-z0-9_-]{0,40}', a.name):
        raise RuntimeError('--name 只用小写字母、数字、横线，如 t875-peak')
    if (state_dir(a.name) / 'state.json').exists():
        raise RuntimeError('%s 已经有了：接着等用 wait，补跑用 rerun，重新量换个 --name' % a.name)
    scene = a.scene if a.scene.startswith('res://') else 'res://' + a.scene
    if not (ROOT / PROJECT_REL / scene[6:]).is_file():
        raise RuntimeError('没有这个场景：%s' % scene)
    overlay = {}
    for path in [ROOT / TOOL_REL, ROOT / FLOW_REL] + [Path(p).resolve() for p in a.add]:
        overlay[path.relative_to(ROOT).as_posix()] = git('hash-object', '-w', str(path))
    changed = git('diff', '--name-only', 'HEAD', '--', PROJECT_REL).splitlines()
    changed += git('ls-files', '--others', '--exclude-standard', '--', PROJECT_REL).splitlines()
    extra = [p for p in changed if p not in overlay and not p.endswith('.uid')]
    if extra:
        raise RuntimeError('工程里有没提交、也没 --add 的改动，云端和本机会量两份东西：%s' % ' '.join(extra[:5]))
    st = {'name': a.name, 'scene': scene, 'head': git('rev-parse', 'HEAD'), 'overlay': overlay,
          'jobs': make_jobs(parse_seeds(a.seeds), a.each, a.args), 'shards': a.shards, 'per_shard': a.jobs,
          'timeout': a.timeout, 'ignore': a.ignore.split(','), 'checked': a.no_check, 'mismatch': False,
          'sent': False, 'pushed': None, 'done': {}}
    save(st)
    say('%d 条任务' % len(st['jobs']))
    return advance(st, a)


def cmd_wait(a):
    return advance(load(a.name), a)


def cmd_rerun(a):
    check_picked(a.name)
    st = load(a.name)
    if st['pushed']:
        raise RuntimeError('上一轮还没收回来，先 wait %s' % a.name)
    st['sent'] = False
    return advance(st, a)


# ---------- CI 端 ----------

def cmd_plan(a):
    spec = json.loads((ROOT / JOB_REL).read_text())
    out = {'matrix': json.dumps({'include': [{'shard': i} for i in range(len(spec['shards']))]}),
           'parallel': spec['parallel'], 'generated_ref': spec['generated_ref'], 'generated_commit': spec['generated_commit']}
    with open(os.environ['GITHUB_OUTPUT'], 'a') as f:
        f.write(''.join('%s=%s\n' % kv for kv in out.items()))
    return 0


def cmd_shard(a):
    spec = json.loads((ROOT / JOB_REL).read_text())
    ids = spec['shards'][a.shard]
    done = run_jobs([j for j in spec['jobs'] if j['id'] in ids], spec['scene'], a.godot, a.work, spec['per_shard'], spec['timeout'])
    return 0 if all(r['ok'] for r in done.values()) else 1


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    rest = []
    if '--' in argv:
        i = argv.index('--')
        argv, rest = argv[:i], argv[i + 1:]
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    p = sub.add_parser('run')
    p.add_argument('scene', help='工程内场景，如 tests/virtual_player/x.tscn')
    p.add_argument('--name', required=True)
    p.add_argument('--seeds', required=True, help='1-10 或 1,3,5')
    p.add_argument('--shards', type=int, default=4, help='分几片（最多 %d）' % MAX_SHARDS)
    p.add_argument('--each', action='append', default=[], help='键=值,值：每个值单独一条任务，参数里写 {键}')
    p.add_argument('--add', action='append', default=[], help='没提交的探针文件，一并带上云端')
    p.add_argument('--jobs', type=int, default=3, help='每片同时跑几条')
    p.add_argument('--timeout', type=int, default=9000, help='单条任务最长秒数')
    p.add_argument('--ignore', default='ms', help='逐位比时忽略的键（逗号分隔，只放计时类）')
    p.add_argument('--no-check', action='store_true', help='跳过本机对照（同一版本同一探针刚对过时）')
    for name in ('wait', 'rerun'):
        sub.add_parser(name).add_argument('name')
    for s in ('run', 'wait', 'rerun'):
        sub.choices[s].add_argument('--wait', type=int, default=540, help='本次最多等多少秒')
        sub.choices[s].add_argument('--interval', type=int, default=60)
    sub.add_parser('plan')
    p = sub.add_parser('shard')
    p.add_argument('--shard', type=int, required=True)
    p.add_argument('--godot', required=True)
    p.add_argument('--work', required=True)
    a = ap.parse_args(argv)
    a.args = rest
    try:
        return globals()['cmd_' + a.cmd](a)
    except Pending as e:
        say('%s。接着等：python3 %s wait %s' % (e, TOOL_REL, a.name))
        return 124
    except (RuntimeError, OSError, ValueError) as e:
        say('%s 失败：%s' % (a.cmd, e))
        return 2


if __name__ == '__main__':
    sys.exit(main())
