#!/usr/bin/env python3
"""云端选测：Godot 测试场景放到 GitHub Actions 上分片并行跑（用户 2026-10-30 同意把选测移出 Mac）。

工作流是 .github/workflows/godot-tests.yml（名为「云端选测」），说明见 云端测试.md「GitHub Actions 分片并行」。本脚本两头都用：

Mac 端（总装、车道）
  upload [--branch 名]          把本工作树的转换产物（modes/xiyou/generated，不入 Git）做成快照，
                                推到 GitHub 的 refs/ci/generated/<分支>；内容与上次相同就不推。
  run [--full] [--branch 名]    先 upload，再把 HEAD 推到 ci/<分支>（--full 时 ci-full/<分支>），触发云端选测；
                                基准是 GitHub 上的 main（取分叉点）。打印要等的提交号。
  estimate [--base 基准] [--full]  只估算：会选哪些场景、分几片、约用多少分钟额度（不推送）
  wait [提交] [--timeout 秒]    等云端结果 refs/ci/results/<提交>/<affected|full>，打印汇总。
                                通过返回 0，失败 1，超时 124；运行结束没结果 3，没启动任何任务 4（多半额度用完），
                                GitHub 因账单拒绝启动 5（付款失败／花费上限，见 billing_blocked）。
CI 端（工作流调用，本机一般不用）
  godot / fetch / plan / shard / report

为什么这样传：转换产物 1.4 GB、几份 slice 单个超过 GitHub 100 MB 的上限，又不能进普通分支。快照按文件存成
Git 对象（大文件切成 CHUNK 大小的段），放在 refs/ci/ 下：clone 和普通 fetch 只取 refs/heads 与 tags，
不会把它拉到任何工作区；Git 按内容去重，下次只传改了的文件。快照对象另存在 <git-common-dir>/xiyou_ci_generated.git
（裸库），不往主工作区 .git 里塞 1 GB 对象，不用了可以整个删掉。云端结果也放在 refs/ci/results/ 下，
Mac 只用 git ls-remote / fetch 就能读，不需要 GitHub 令牌。
"""
import argparse
import datetime
import hashlib
import importlib.util
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from 推送重试 import retry_push  # noqa: E402
ROOT = HERE.parent.parent
PROJECT_REL = '03_再刷重制_Godot/01_Godot工程'
GENERATED_REL = PROJECT_REL + '/modes/xiyou/generated'
SEED = HERE / '云端测试耗时.json'
LEGACY_XIYOU_LIST = HERE / '西游专用测试.json'
CHUNK = 45 * 1024 * 1024  # GitHub 单个对象上限 100 MB，超过 50 MB 会警告
PART = '.ci-part-'  # 大文件分段名：<文件名>.ci-part-000、-001 …
GEN_PREFIX = 'refs/ci/generated/'
RESULT_PREFIX = 'refs/ci/results/'
VERIFYING_MODES = ('affected', 'full', 'all')  # 只有这些结果算「该提交已验证」；scenes、xiyou_only 不冒充整轮通过（tools60，T1000）


def legacy_xiyou_scenes(path=LEGACY_XIYOU_LIST, respect_env=True):
    """西游专用测试清单（T1000，D572）：默认移出整套与选测的场景集合；respect_env=True 且设 XIYOU_INCLUDE_LEGACY_TESTS=1 时返回空集合。"""
    if (respect_env and os.environ.get('XIYOU_INCLUDE_LEGACY_TESTS') == '1') or not Path(path).is_file():
        return set()
    data = json.loads(Path(path).read_text(encoding='utf-8'))
    rows = data.get('scenes') if isinstance(data, dict) else None
    return set(rows.keys()) if isinstance(rows, dict) else set()


def validate_legacy_xiyou_scenes(legacy, all_scenes, path=LEGACY_XIYOU_LIST):
    """T1000 P3-2：清单里出现 tests/*.tscn 中不存在的名字时直接报错，不静默忽略。"""
    unknown = sorted(set(legacy) - set(all_scenes))
    if unknown:
        raise SystemExit('错误：%s 包含不存在的场景（%d 个）：%s' % (Path(path).name, len(unknown), '、'.join(unknown[:10])))
BOT = {'GIT_AUTHOR_NAME': 'xiyou-ci', 'GIT_AUTHOR_EMAIL': 'xiyou-ci@localhost',
       'GIT_COMMITTER_NAME': 'xiyou-ci', 'GIT_COMMITTER_EMAIL': 'xiyou-ci@localhost'}
TEST_TIMEOUT = 1200  # 云端单核比 Mac 慢，xiyou_rules 在 Mac 并行时已近 390 秒；本机 并行测试.py 仍是 600


def log(*a):
    print('[云端选测]', *a, file=sys.stderr, flush=True)


def git(*args, cwd=ROOT, git_dir=None, input=None, env=None, check=True, text=True):
    cmd = ['git'] + (['--git-dir', str(git_dir)] if git_dir else ['-C', str(cwd)]) + ['-c', 'core.quotepath=false'] + list(args)
    p = subprocess.run(cmd, input=input, capture_output=True, text=text, env=dict(os.environ, **(env or {})))
    if check and p.returncode:
        err = p.stderr if text else p.stderr.decode(errors='replace')
        raise RuntimeError('git %s 失败：%s' % (' '.join(args[:3]), err.strip()[-400:]))
    return p.stdout.strip() if text else p.stdout


def remote_name():
    names = git('remote').split()
    for n in ('github', 'origin'):  # Mac 主工作区的 GitHub 远端叫 github，云端容器与 Actions 里叫 origin
        if n in names:
            return n
    raise RuntimeError('没有 github／origin 远端')


def cache_repo():
    common = Path(git('rev-parse', '--path-format=absolute', '--git-common-dir'))
    bare = common / 'xiyou_ci_generated.git'
    if not (bare / 'HEAD').exists():
        subprocess.run(['git', 'init', '-q', '--bare', str(bare)], check=True)
    return bare


def current_branch():
    b = git('rev-parse', '--abbrev-ref', 'HEAD')
    if b == 'HEAD':
        raise RuntimeError('HEAD 不在分支上，用 --branch 指定')
    return b


def ls_remote(remote, *refs, git_dir=None):
    out = git('ls-remote', remote, *refs, git_dir=git_dir) if git_dir else git('ls-remote', remote, *refs)
    return {line.split('\t')[1]: line.split('\t')[0] for line in out.splitlines() if '\t' in line}


# ---------- 产物快照 ----------

def blob_sha(data):
    return hashlib.sha1(b'blob %d\0' % len(data) + data).hexdigest()


def snapshot(generated, bare):
    """把 generated 目录写成 Git 树（只写库里没有的对象），返回 (树号, 分段表)。"""
    entries = {}  # 目录相对路径 → [(模式, 类型, 号, 名字)]
    pending = []  # (号, 数据) 待写
    parts = {}
    for path in sorted(generated.rglob('*')):
        if path.is_dir() or path.name == '.DS_Store' or path.name.startswith('._'):
            continue
        rel = path.relative_to(generated)
        if PART in rel.name:
            raise RuntimeError('产物里有与分段名冲突的文件：%s' % rel)
        data = path.read_bytes()
        chunks = [data] if len(data) <= CHUNK else [data[i:i + CHUNK] for i in range(0, len(data), CHUNK)]
        if len(chunks) > 1:
            parts[str(rel)] = len(chunks)
        for i, chunk in enumerate(chunks):
            name = rel.name if len(chunks) == 1 else '%s%s%03d' % (rel.name, PART, i)
            sha = blob_sha(chunk)
            mode = '100755' if os.access(path, os.X_OK) and len(chunks) == 1 else '100644'
            entries.setdefault(str(rel.parent), []).append((mode, 'blob', sha, name))
            pending.append((sha, chunk))
    if not pending:
        raise RuntimeError('产物目录是空的：%s' % generated)
    have = git('cat-file', '--batch-check', git_dir=bare, input=''.join(s + '\n' for s, _ in pending)).splitlines()
    missing = {line.split()[0] for line in have if line.endswith(' missing')}
    written = 0
    for sha, chunk in pending:
        if sha in missing:
            got = git('hash-object', '-w', '--stdin', git_dir=bare, input=chunk, text=False).decode().strip()
            assert got == sha, (got, sha)
            missing.discard(sha)
            written += len(chunk)
    log('产物 %d 个对象，新写 %.1f MB' % (len(pending), written / 1e6))

    def tree(node):
        rows = list(node.get(None, []))
        rows += [('040000', 'tree', tree(child), name) for name, child in sorted((k, v) for k, v in node.items() if k is not None)]
        return git('mktree', '-z', git_dir=bare, input=''.join('%s %s %s\t%s\0' % r for r in rows))
    root = {}
    for rel, rows in entries.items():
        node = root
        for name in ([] if rel == '.' else Path(rel).parts):
            node = node.setdefault(name, {})
        node.setdefault(None, []).extend(rows)
    return tree(root), parts


PUSH_TUNING = ['http.postBuffer=2147483648', 'http.version=HTTP/1.1', 'http.lowSpeedLimit=1000', 'http.lowSpeedTime=600']


def push_tuning():
    """产物快照推送的 git 网络设置（tools56）：约 1.1 GB 的 refs/ci/generated/main 第一次推送被 HTTP 408 超时；
    加大 postBuffer、走 HTTP/1.1、慢速上限放宽到 600 秒后推过了。回退：环境变量 XIYOU_CI_PUSH_TUNING=0（用 git 默认设置）。"""
    if os.environ.get('XIYOU_CI_PUSH_TUNING') == '0':
        return []
    return [x for c in PUSH_TUNING for x in ('-c', c)]


PARENT_MAX = 30  # 快照链最多连续挂这么多层，到了就重新起一个无父提交的快照（整份重传一次），免得远端把每个旧版本的对象都留着


def snapshot_parent(bare, remote_has, ref):
    """产物快照提交该挂在哪个父提交上（tools58）。返回 (父提交或 None, 新深度)。
    原来每次都是无父提交：git push 打包时只有「新提交的父提交」才算边界，远端已有的树和文件不会被排除，
    所以只改了 4 个文件，也把整份约 1.1 GB（压缩后约 381 MB）重新打包上传。挂上远端当前那份快照作父提交后，
    只传变了的文件（同一份快照实测 381 MB → 25 KB）。父提交取远端这个 ref 当前指向的，新分支取远端 main 的；
    本地裸库没有它（换了机器、被清掉）、链已满 PARENT_MAX、或 XIYOU_CI_PARENT=0 时回到无父提交。"""
    if os.environ.get('XIYOU_CI_PARENT') == '0':
        return None, 0
    parent = remote_has.get(ref) or remote_has.get(GEN_PREFIX + 'main')
    if not parent:
        return None, 0
    try:
        git('cat-file', '-e', parent + '^{commit}', git_dir=bare)
        body = git('cat-file', 'commit', parent, git_dir=bare).partition('\n\n')[2].partition('\n\n')[2]
        depth = int(json.loads(body).get('depth', 0)) + 1
    except (RuntimeError, ValueError):
        return None, 0
    return (parent, depth) if depth < PARENT_MAX else (None, 0)


def git_push(*args, **kw):
    """git push 加服务端临时故障重试（tools61；见 推送重试.py）。"""
    retry_push(lambda: git(*args, **kw), label='git push ' + ' '.join(a for a in args if not a.startswith('-'))[:60])


def push_generated(url, bare, commit, ref):
    git_push(*push_tuning(), 'push', '--force', '--no-verify', url, '%s:%s' % (commit, ref), git_dir=bare, env={'GIT_TERMINAL_PROMPT': '0'})


def warn_stale_generated(generated):
    """推产物快照前比对本树 generated/ 与主工作区（tools64：补齐跳过了刷新、参照停在旧版，云端选测的
    xiyou_state_effects 等因 oracle_present 假挂，白等一轮 CI）。只提示不拦；XIYOU_SKIP_GENERATED_CHECK=1 不提示。"""
    if os.environ.get('XIYOU_SKIP_GENERATED_CHECK') == '1':
        return
    tool = Path(__file__).resolve().parent / '参照批次.py'
    common = git('rev-parse', '--path-format=absolute', '--git-common-dir', check=False)
    top = git('rev-parse', '--path-format=absolute', '--show-toplevel', check=False)
    if not common or not top or Path(common).parent.resolve() == Path(top).resolve():
        return  # 主工作区自己
    main_gen = Path(common).parent / GENERATED_REL
    if not tool.is_file() or not main_gen.is_dir():
        return
    flux = subprocess.run([sys.executable, str(tool), 'flux', common], capture_output=True, text=True)
    if flux.returncode == 4:
        log('提示：' + flux.stdout.strip())
    cmp = subprocess.run([sys.executable, str(tool), 'compare', str(generated), str(main_gen)], capture_output=True, text=True)
    if cmp.returncode == 3:
        log('⚠ 产物快照落后主工作区，云端选测可能因参照过期假挂：' + cmp.stdout.strip().replace('\n', ' ')
            + '（补齐后重跑上传；确认要照现状推就忽略本条）')
    elif (generated / 'oracle_pending.json').is_file():
        log('⚠ 上次 --补齐 时总装正在合并，没刷新参照；合并收尾后重跑 新建工作树.sh --补齐 再推产物')


def cmd_upload(a):
    branch = a.branch or current_branch()
    generated = ROOT / GENERATED_REL
    if not (generated / 'manifest.json').is_file():
        raise RuntimeError('本工作树没有转换产物（%s）' % generated)
    warn_stale_generated(generated)
    bare, remote = cache_repo(), remote_name()
    url = git('remote', 'get-url', remote)
    stamp = json.loads((generated / 'sync_stamp.json').read_text()) if (generated / 'sync_stamp.json').is_file() else {}
    tree_sha, parts = snapshot(generated, bare)
    ref = GEN_PREFIX + branch
    remote_has = ls_remote(url, ref, GEN_PREFIX + 'main', git_dir=bare)

    def same(r):  # 远端那份快照的树与本次相同（本地裸库没有那个提交时当作不同）
        return r in remote_has and git('rev-parse', '--verify', '-q', remote_has[r] + '^{tree}', git_dir=bare, check=False) == tree_sha
    if same(ref) or (branch != 'main' and ref not in remote_has and same(GEN_PREFIX + 'main')):
        r = ref if same(ref) else GEN_PREFIX + 'main'
        log('产物与远端 %s 相同，不用推（%s）' % (r, remote_has[r][:10]))
        print('GENERATED_REF=%s %s' % (r, remote_has[r]))
        return 0
    meta = {'branch': branch, 'source': git('rev-parse', 'HEAD'), 'time': datetime.datetime.now().astimezone().isoformat(timespec='seconds'),
            'syncStamp': stamp, 'parts': parts, 'chunk': CHUNK}
    parent, meta['depth'] = snapshot_parent(bare, remote_has, ref)
    commit = git('commit-tree', tree_sha, *(['-p', parent] if parent else []), git_dir=bare, env=BOT,
                 input='ci generated snapshot %s\n\n%s\n' % (branch, json.dumps(meta, ensure_ascii=False, indent=1)))
    git('update-ref', ref, commit, git_dir=bare)
    log('推送 %s → %s（%s）' % (commit[:10], ref, '接在远端当前快照上，只传改了的文件' if parent else '无父提交，整份重传（约 400 MB）'))
    push_generated(url, bare, commit, ref)
    # 只留每个分支最后一次快照：旧对象随 gc 清掉，裸库不会越攒越大
    git('-c', 'gc.pruneExpire=now', 'gc', '--auto', '--quiet', git_dir=bare, check=False)
    print('GENERATED_REF=%s %s' % (ref, commit))
    return 0


BASE_PREFIX = 'refs/ci/base/'
SKIP_PREFIX = 'refs/ci/skip/'  # 合并沿用车道结果（tools43）：Mac 端算出的不用再跑的场景，计划步骤从选测里去掉


def cloud_passed_base(url, bare, limit=300, results=None):
    """HEAD 的祖先里最近一个云端已通过的提交（refs/ci/results/<提交>/{affected,full} 里 passed）；没有返回 None。"""
    results = ls_remote(url, RESULT_PREFIX + '*', git_dir=bare) if results is None else results
    by_sha = verifying_results(results)
    head = git('rev-parse', 'HEAD')
    for sha in git('rev-list', '-n', str(limit), 'HEAD').splitlines():
        if sha == head or sha not in by_sha:
            continue
        if result_passed(bare, url, by_sha[sha]):
            return sha
    return None


def verifying_results(results):
    """refs/ci/results/<提交>/<模式> → {提交: [ref…]}，只留 affected、full（scenes 不算验证过）。"""
    by_sha = {}
    for ref in results:
        sha, _, mode = ref[len(RESULT_PREFIX):].partition('/')
        if mode in VERIFYING_MODES:
            by_sha.setdefault(sha, []).append(ref)
    return by_sha


def result_passed(bare, url, refs):
    for ref in refs:
        try:
            git('fetch', '-q', '--no-tags', url, '+%s:%s' % (ref, ref), git_dir=bare)
            if json.loads(git('cat-file', '-p', ref + ':result.json', git_dir=bare)).get('passed'):
                return True
        except (RuntimeError, ValueError):
            continue
    return False


RELEASE_FILES = {'03_再刷重制_Godot/开发编号.json', '03_再刷重制_Godot/01_Godot工程/project.godot',
                 '03_再刷重制_Godot/01_Godot工程/content/build_info.json'}


def release_only(files):
    """收尾提交相对合并提交只改了版本号、登记、文档（开发编号、project.godot、build_info.json，以及 00_项目管理/、03_再刷重制_Godot/00_设计/ 下的 .md／.json、.uid）。"""
    return all(f in RELEASE_FILES or f.endswith('.uid') or (f.startswith(('00_项目管理/', '03_再刷重制_Godot/00_设计/')) and f.endswith(('.md', '.json')))
               for f in files)


VERIFIED_RE = re.compile(r'^验证: (选测|全量)(?:（基准 ([0-9a-f]{7,40})[，）])?', re.M)
DOCS_DIR = '00_项目管理/'


def local_verified_base(url, bare, limit=300, results=None):
    """HEAD 第一父链上最近一个「本机已验」的提交（tools58，选测基准认本机已验的合并）。
    合并车道.py 在 --finish --affected 通过后才写收尾提交的「验证: 选测（基准 B，…）」尾注（全量写「验证: 全量」），
    所以带尾注的收尾提交 X 说明 B..X 的选测已在本机通过。基准链要能接上才算：
    X 的 B 必须自己也是云端通过的提交、带尾注且 B 的基准又接上、或是只改 00_项目管理/ 下 .md 的文档提交落在这样的提交之上；
    断了就不认（防漏）。找不到返回 None。回退：环境变量 XIYOU_CI_BASE=cloud 只认云端通过的提交。"""
    if os.environ.get('XIYOU_CI_BASE') == 'cloud':
        return None
    results = ls_remote(url, RESULT_PREFIX + '*', git_dir=bare) if results is None else results
    by_sha = verifying_results(results)
    memo, soft = {}, set()

    def docs_only(c):
        parents = git('rev-list', '--parents', '-n', '1', c).split()[1:]
        if len(parents) != 1:
            return False
        files = git('diff', '--name-only', parents[0], c).splitlines()
        return bool(files) and all(f.startswith(DOCS_DIR) and f.endswith('.md') for f in files)

    def connected(c, depth=0):
        if c in memo:
            return memo[c]
        memo[c] = False  # 环或过深当作断开
        if depth > limit:
            return False
        ok = False
        if c in by_sha and result_passed(bare, url, by_sha[c]):
            ok = True
        else:
            m = VERIFIED_RE.search(git('log', '-1', '--format=%B', c))
            if m and m.group(1) == '全量':
                ok = True
            elif m and m.group(2):
                base = git('rev-parse', '--verify', '-q', m.group(2) + '^{commit}', check=False)
                ok = bool(base) and connected(base, depth + 1)
                parents = git('rev-list', '--parents', '-n', '1', c).split()[1:]
                hand_tested = '手补已验:' in git('log', '-1', '--format=%B', c)   # 手补随快照在云端测过（BK2）
                if ok and not hand_tested and (len(parents) != 1 or not release_only(git('diff', '--name-only', parents[0], c).splitlines())):
                    # 收尾提交带了手补的代码（如 67dce91f 补 power.gd）：测的是「合并提交＋手补」，提交本身不当基准，
                    # 退回它的第一父（合并提交）：基准取合并提交，手补的改动留在差异里会被再选测（tools60，审查 37 P2-3）
                    soft.add(parents[0])
                    ok = False
            elif docs_only(c):
                ok = connected(git('rev-parse', c + '^'), depth + 1)
        memo[c] = ok
        return ok
    head = git('rev-parse', 'HEAD')
    for c in git('rev-list', '--first-parent', '-n', str(limit), 'HEAD').splitlines():
        if c != head and (connected(c) or c in soft):
            return c
    return None


def verified_base_info(url, bare, limit=300):
    """选测基准：(提交, 来源)。云端通过的祖先与本机已验的合并取较新的那个（后者是前者的后代才取后者）；都没有返回 (None, '')。"""
    results = ls_remote(url, RESULT_PREFIX + '*', git_dir=bare)
    cloud = cloud_passed_base(url, bare, limit, results)
    local = local_verified_base(url, bare, limit, results)
    if local and local != cloud:
        try:
            if cloud:
                git('merge-base', '--is-ancestor', cloud, local)
            return local, '本机已验的合并'
        except RuntimeError:  # 云端通过的提交更新：用它
            pass
    return (cloud, '上次云端通过的祖先') if cloud else (None, '')


def verified_base(url, bare, limit=300):
    """选测基准提交（见 verified_base_info）；基准取 GitHub main 的分叉点时，本地 main 领先未推送的合并（早在云端测过）会全被算进来，
    战斗核心之类的改动一多就扩成整轮（每轮约 140～155 分钟额度），所以取已验证的祖先。"""
    return verified_base_info(url, bare, limit)[0]


def print_estimate(base, full, include_xiyou=False, xiyou_only=False):
    """推送前打印预计用多少分钟额度（不拦，只让人心里有数）；算不出来不影响推送。"""
    try:
        a = argparse.Namespace(base=base, full=full, include_xiyou=include_xiyou, xiyou_only=xiyou_only, jobs=2, target=600, max_shards=16)
        cmd_estimate(a)
    except Exception as e:  # noqa: BLE001 估算失败不挡推送
        log('预计分钟数算不出来：%s' % e)


def cmd_run(a):
    branch = a.branch or current_branch()
    if not a.no_upload:
        a.branch = branch
        cmd_upload(a)
    remote = remote_name()
    xiyou_only = getattr(a, 'xiyou_only', False)
    include_xiyou = getattr(a, 'include_xiyou', False)
    if xiyou_only:
        prefix, wait_mode, label = 'ci-xiyou/', 'xiyou_only', '，西游专用测试（手动）'
    elif a.full and include_xiyou:
        prefix, wait_mode, label = 'ci-all/', 'all', '，全部（含西游专用）'
    elif a.full:
        prefix, wait_mode, label = 'ci-full/', 'full', '，启封＋共用整轮'
    else:
        prefix, wait_mode, label = 'ci/', 'affected', ''
    target = prefix + branch
    head = git('rev-parse', a.commit) if a.commit else git('rev-parse', 'HEAD')
    if not a.commit and git('status', '--porcelain', '--untracked-files=no'):
        log('注意：工作区有未提交改动，云端只测已提交的 HEAD（检查.sh --cloud 会自动做临时快照提交，直接用 --commit）')
    base = ''
    if wait_mode == 'affected':
        url = git('remote', 'get-url', remote)
        base, why = (a.base, '指定') if a.base else verified_base_info(url, cache_repo())
        base = base or ''
        if base:
            log('选测基准：%s（%s）' % (base[:10], why))
            # 基准提交已在 GitHub 上（它有云端结果）；先推基准ref，计划步骤据它取 refs/ci/base/<HEAD>
            git_push('push', '--force', '--no-verify', remote, '%s:%s%s' % (base, BASE_PREFIX, head), env={'GIT_TERMINAL_PROMPT': '0'})
    if a.skip and wait_mode == 'affected':
        blob = git('hash-object', '-w', '--stdin', input=json.dumps(sorted(a.skip.split()), ensure_ascii=False) + '\n')
        tree = git('mktree', input='100644 blob %s\tskip.json\n' % blob)
        commit = git('commit-tree', tree, input='ci skip %s\n' % head, env=BOT)
        git_push('push', '--force', '--no-verify', remote, '%s:%s%s' % (commit, SKIP_PREFIX, head), env={'GIT_TERMINAL_PROMPT': '0'})
        log('沿用车道结果：%d 个场景不在云端重跑' % len(a.skip.split()))
    print_estimate(base or None, a.full, include_xiyou=include_xiyou, xiyou_only=xiyou_only)
    git_push('push', '--force', '--no-verify', remote, head + ':refs/heads/' + target, env={'GIT_TERMINAL_PROMPT': '0'})
    print('已推送 %s → %s，云端开始选测（基准 %s%s）' % (head[:10], target, base[:10] if base else 'GitHub main 的分叉点', label))
    print('等结果：python3 %s wait %s%s' % (Path(__file__).relative_to(ROOT), head, '' if wait_mode == 'affected' else ' --mode ' + wait_mode))
    return 0


def local_report(sha):
    """云端 report 任务没起来（多半是 spending limit 挡了）但各片都跑完时：下载 plan 与全部 result-shard 工件，在本机算 report。
    工件齐全才算（plan 的提交号对得上、每个分片都有结果），返回通过(0)／失败(1)；不齐或下不到返回 None。不写 refs/ci/results。"""
    gh = os.environ.get('XIYOU_GH') or shutil.which('gh')
    if not gh:
        return None
    p = subprocess.run([gh, 'run', 'list', '--commit', sha, '--json', 'databaseId', '--limit', '20'], cwd=ROOT, capture_output=True, text=True)
    try:
        ids = sorted((x['databaseId'] for x in json.loads(p.stdout)), reverse=True) if p.returncode == 0 else []
    except (ValueError, KeyError, TypeError):
        return None
    for run_id in ids:
        tmp = tempfile.mkdtemp(prefix='xiyou_cloud_report_')
        try:
            d = subprocess.run([gh, 'run', 'download', str(run_id), '-D', tmp, '--pattern', 'plan', '--pattern', 'result-shard-*'],
                               cwd=ROOT, capture_output=True, text=True)
            plan_file = Path(tmp) / 'plan' / 'plan.json'
            if d.returncode or not plan_file.is_file():
                continue
            plan = json.loads(plan_file.read_text())
            want = {x['shard'] for x in plan.get('shards', [])}
            got = {json.loads(f.read_text()).get('shard') for f in Path(tmp).glob('**/shard-*.json')}
            if plan.get('sha') != sha or not want or want - got:
                continue
            print('（云端 report 任务没起来，下面的汇总由本机用云端各片的结果工件算出，没有写 refs/ci/results；运行 %d）' % run_id)
            return cmd_report(argparse.Namespace(plan=str(plan_file), results=tmp, timings=None, job_status='success', mode=None, publish=False))
        except (ValueError, KeyError, OSError):
            continue
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
    return None


def actions_blocked(sha):
    """已结束却没有结果的运行里，有没有「一个任务都没启动」的（多半是本月 Actions 额度用完或账户被挡）。查不到返回 False。"""
    gh = os.environ.get('XIYOU_GH') or shutil.which('gh')
    if not gh:
        return False
    p = subprocess.run([gh, 'run', 'list', '--commit', sha, '--json', 'databaseId,conclusion', '--limit', '20'],
                       cwd=ROOT, capture_output=True, text=True)
    try:
        runs = json.loads(p.stdout) if p.returncode == 0 else []
    except ValueError:
        return False
    for run in runs:
        if run.get('conclusion') == 'startup_failure':
            return True
        v = subprocess.run([gh, 'run', 'view', str(run.get('databaseId')), '--json', 'jobs'], cwd=ROOT, capture_output=True, text=True)
        try:
            info = json.loads(v.stdout) if v.returncode == 0 else None
        except ValueError:
            info = None
        if isinstance(info, dict) and not info.get('jobs'):
            return True
    return False


## GitHub 因账单拒绝启动任务时写在注解里的话（10-31 实测：「The job was not started because recent account payments have failed
## or your spending limit needs to be increased.」，任务在、结论 failure、一步都没有）
BILLING_RE = re.compile(r'payments? have failed|spending limit', re.I)


def billing_blocked(sha):
    """这个提交的运行里有没有被账单挡下的（gh run view 的 ANNOTATIONS 里有付款失败／花费上限那句）：有就返回那句话，否则空串。"""
    gh = os.environ.get('XIYOU_GH') or shutil.which('gh')
    if not gh:
        return ''
    p = subprocess.run([gh, 'run', 'list', '--commit', sha, '--json', 'databaseId', '--limit', '20'], cwd=ROOT, capture_output=True, text=True)
    try:
        ids = [x['databaseId'] for x in json.loads(p.stdout)] if p.returncode == 0 else []
    except (ValueError, KeyError, TypeError):
        return ''
    for run_id in ids:
        v = subprocess.run([gh, 'run', 'view', str(run_id)], cwd=ROOT, capture_output=True, text=True)
        for line in (v.stdout or '').splitlines():
            if BILLING_RE.search(line):
                return line.strip().lstrip('X').strip()
    return ''


def actions_finished(sha):
    """GitHub Actions 上这个提交的「云端选测」运行是否都已结束：True／False；查不到（没装 gh、没网、没有运行记录）返回 None。
    结果ref只在运行最后一步写出，运行已结束还没有结果ref，就是计划被跳过、准备失败或被取消，再等下去不会有结果。"""
    gh = os.environ.get('XIYOU_GH') or shutil.which('gh')
    if not gh:
        return None
    p = subprocess.run([gh, 'run', 'list', '--commit', sha, '--json', 'status', '--limit', '20'], cwd=ROOT, capture_output=True, text=True)
    try:
        runs = json.loads(p.stdout) if p.returncode == 0 else []
    except ValueError:
        return None
    return all(r.get('status') == 'completed' for r in runs) if runs else None


def cmd_adopt(a):
    """云端快照提交的通过结果过户给 main 上的收尾提交（BK2）。合并收尾时检查.sh --cloud 测的是工作区快照提交，收尾提交的 sha 没有云端结果，
    下一轮 cloud_passed_base 就找不到它，基准一路退到更早的云端通过点（整轮 431 个、约 169 分钟）。
    条件：快照有通过的 affected／full 结果，且收尾提交的树与快照一致（或只差版本号、登记、文档、.uid，即 release_only）；
    满足就把 refs/ci/results/<快照>/<模式> 复制成 refs/ci/results/<收尾>/<模式>。不满足或出错只打印，返回 0（不挡收尾）。"""
    snap, final = git('rev-parse', a.snapshot), git('rev-parse', a.commit)
    bare, remote = cache_repo(), remote_name()
    url = git('remote', 'get-url', remote)
    if snap != final and git('rev-parse', snap + '^{tree}') != git('rev-parse', final + '^{tree}'):
        files = git('diff', '--name-only', snap, final).splitlines()
        if not release_only(files):
            print('不过户：收尾提交 %s 相对快照 %s 还改了代码（%s…）' % (final[:9], snap[:9], '、'.join(files[:3])))
            return 0
    refs = [RESULT_PREFIX + snap + '/' + m for m in VERIFYING_MODES]
    found = ls_remote(url, *refs, git_dir=bare)
    ok = [r for r in refs if r in found and result_passed(bare, url, [r])]
    if not ok:
        print('不过户：快照 %s 没有通过的云端结果' % snap[:9])
        return 0
    for ref in ok:
        mode = ref.rsplit('/', 1)[1]
        git_push('push', '--force', '--no-verify', url, '%s:%s%s/%s' % (ref, RESULT_PREFIX, final, mode), git_dir=bare, env={'GIT_TERMINAL_PROMPT': '0'})
    print('云端结果已过户：%s → %s（%s）' % (snap[:9], final[:9], '、'.join(r.rsplit('/', 1)[1] for r in ok)))
    return 0


def cmd_trust(a):
    """人工锚点（总装确认过的提交）：写一条通过的 refs/ci/results/<提交>/affected，让选测基准从它起算。只在基准链断了、
    而这个提交确实已经靠本机选测＋云端验证过时用，结果里带 manual 标记；不要拿来给没测过的提交放行。"""
    sha = git('rev-parse', a.commit)
    blob = git('hash-object', '-w', '--stdin', input=json.dumps({'passed': True, 'manual': True, 'reason': a.reason, 'sha': sha}, ensure_ascii=False) + '\n')
    tree = git('mktree', input='100644 blob %s\tresult.json\n' % blob)
    commit = git('commit-tree', tree, input='manual trust %s\n' % sha, env=BOT)
    remote = remote_name()
    git_push('push', '--force', '--no-verify', remote, '%s:%s%s/affected' % (commit, RESULT_PREFIX, sha), env={'GIT_TERMINAL_PROMPT': '0'})
    print('已记人工锚点：%s（%s）' % (sha[:10], a.reason))
    return 0


def cmd_wait(a):
    sha = git('rev-parse', a.commit or 'HEAD')
    bare, remote = cache_repo(), remote_name()
    url = git('remote', 'get-url', remote)
    # 选测扩成整轮时（改了共用文件、或基准落后很多）结果写在 /full：整轮（及 all）覆盖选测，等选测的也认它
    modes = ['affected', 'full', 'all'] if a.mode in (None, 'affected') else (['full', 'all'] if a.mode == 'full' else [a.mode])
    refs = [RESULT_PREFIX + sha + '/' + m for m in modes]
    deadline = time.time() + a.timeout
    finished_seen = 0
    while True:
        found = ls_remote(url, *refs, git_dir=bare)
        if found:
            ref = next(r for r in refs if r in found)
            git('fetch', '-q', '--no-tags', url, '+%s:%s' % (ref, ref), git_dir=bare)
            res = json.loads(git('cat-file', '-p', ref + ':result.json', git_dir=bare))
            print(git('cat-file', '-p', ref + ':summary.md', git_dir=bare))
            return 0 if res.get('passed') else 1
        if time.time() > deadline:
            print('等了 %d 秒还没有 %s 的云端结果（看 GitHub Actions「云端选测」）' % (a.timeout, sha[:10]))
            return 124
        # 运行已结束却没有结果：连续两次都是结束状态（留出结果ref写出的时间）才判定，免得白等到超时
        finished_seen = finished_seen + 1 if actions_finished(sha) else 0
        if finished_seen >= 2:
            local = local_report(sha)
            if local is not None:
                return local
            # 各片跑完、只有 report 被账单挡下时上面已由本机算出结果；到这里是一片都没跑
            billing = billing_blocked(sha)
            if billing:
                print('GitHub 拒绝启动云端选测：是账单问题，不是代码问题（%s 没有拿到结果）。GitHub 原话：%s\n'
                      '到 GitHub Settings → Billing & plans 处理付款或调高花费上限；检查.sh 会自动改用本机跑这批场景' % (sha[:10], billing))
                return 5
            if actions_blocked(sha):
                print('云端运行没有启动任何任务，多半是本月 GitHub Actions 额度用完（或账户被挡）：%s 没有结果；检查.sh 会自动改用本机跑这批场景（CHECK_CLOUD_FALLBACK=0 时手动去掉 --cloud）' % sha[:10])
                return 4
            print('云端运行已结束，但没有 %s 的结果（可能被取消、计划被跳过或准备失败），看 GitHub Actions「云端选测」' % sha[:10])
            return 3
        time.sleep(a.interval)


# ---------- CI 端 ----------

def gh_output(**kv):
    out = os.environ.get('GITHUB_OUTPUT')
    lines = ''.join('%s=%s\n' % (k, v) for k, v in kv.items())
    if out:
        with open(out, 'a') as f:
            f.write(lines)
    else:
        sys.stdout.write(lines)


def summary(text):
    out = os.environ.get('GITHUB_STEP_SUMMARY')
    if out:
        with open(out, 'a') as f:
            f.write(text + '\n')
    else:
        print(text)


def godot_version():
    return json.loads((HERE / '环境登记.json').read_text())['version']


DOWNLOAD_DOWN = 'GitHub 下载暂不可用（下载服务临时故障，不是代码问题），稍后重跑即可：%s'


def download(url, dest=None):
    """curl 下载：404／5xx 等一律重试 5 次，间隔 XIYOU_DL_DELAY 秒（默认 10）；都失败就报清楚，不抛一串 curl 退出码。
    dest 给了就落盘、返回 None；没给就返回内容字节。"""
    cmd = ['curl', '-fsSL', '--retry', '5', '--retry-all-errors', '--retry-delay', os.environ.get('XIYOU_DL_DELAY', '10')]
    if dest:
        cmd += ['-o', str(dest)]
    r = subprocess.run(cmd + [url], stdout=None if dest else subprocess.PIPE)
    if r.returncode:
        raise SystemExit(DOWNLOAD_DOWN % url)
    return r.stdout


def cmd_godot(a):
    """与 云端准备.sh 相同：官方 Linux 版，按官方 SHA512 清单校验。"""
    ver = godot_version()
    gdir = Path.home() / '.cache/xiyou-godot' / ver
    exe = gdir / ('Godot_v%s-stable_linux.x86_64' % ver)
    if not exe.is_file():
        gdir.mkdir(parents=True, exist_ok=True)
        base = 'https://github.com/godotengine/godot-builds/releases/download/%s-stable/' % ver
        z = 'Godot_v%s-stable_linux.x86_64.zip' % ver
        download(base + z, gdir / z)
        sums = download(base + 'SHA512-SUMS.txt').decode()
        want = next(l.split()[0] for l in sums.splitlines() if l.endswith(' ' + z))
        if hashlib.sha512((gdir / z).read_bytes()).hexdigest() != want:
            raise RuntimeError('Godot 下载包 SHA512 不符')
        with zipfile.ZipFile(gdir / z) as zf:
            zf.extract(exe.name, gdir)
        (gdir / z).unlink()
        exe.chmod(0o755)
    print(subprocess.run([str(exe), '--headless', '--version'], capture_output=True, text=True).stdout.strip(), file=sys.stderr)
    if os.environ.get('GITHUB_ACTIONS') == 'true':
        cjk_font(gdir.parent / 'fonts')
    gh_output(godot=str(exe))
    return 0


def cjk_font(cache):
    """GitHub 的 Ubuntu 机器没有中文字体：core/game_font.gd 的回退字体是 PingFang SC／Microsoft YaHei UI／sans-serif，
    Linux 上落到无中文的字体，生僻字（如「燚」）宽度和换行就变了（xiyou_inlay_book、xiyou_status_power 因此失败）。
    装文泉驿正黑后这两项与 Mac 一样通过（2026-10-30 云端容器实测）。字体文件随 Godot 一起进 Actions 缓存，各片不用再装。"""
    if subprocess.run(['fc-list', ':lang=zh'], capture_output=True, text=True).stdout.strip():
        return
    ttc = cache / 'wqy-zenhei.ttc'
    if not ttc.is_file():
        subprocess.run('sudo apt-get update -qq && sudo apt-get install -y -qq --no-install-recommends fonts-wqy-zenhei',
                       shell=True, check=True, stdout=subprocess.DEVNULL)
        cache.mkdir(parents=True, exist_ok=True)
        shutil.copy('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', ttc)
    else:
        subprocess.run(['sudo', 'install', '-D', '-m', '644', str(ttc), '/usr/local/share/fonts/wqy-zenhei.ttc'], check=True)
        subprocess.run(['fc-cache', '-f'], check=True, stdout=subprocess.DEVNULL)
    log('中文字体：' + subprocess.run(['fc-match', 'sans-serif:lang=zh-cn'], capture_output=True, text=True).stdout.strip())


def generated_ref(branch):
    """CI 跑的分支用哪份产物：ci/<分支>、ci-full/<分支> 先找 <分支> 自己的，没有就用 main 的。"""
    if os.environ.get('XIYOU_CI_GENERATED'):  # 指定某份快照（refs/ci/generated/… 或提交号），试跑与对照用
        want = os.environ['XIYOU_CI_GENERATED']
        return want, ls_remote('origin', want).get(want, want)
    src = re.sub(r'^ci(-full|-xiyou|-all)?/', '', branch)
    found = ls_remote('origin', GEN_PREFIX + src, GEN_PREFIX + 'main')
    for ref in (GEN_PREFIX + src, GEN_PREFIX + 'main'):
        if ref in found:
            return ref, found[ref]
    return '', ''


def cmd_fetch(a):
    ref = a.ref
    target = ROOT / GENERATED_REL
    git('fetch', '-q', '--no-tags', 'origin', '+%s:refs/xiyou-ci/generated' % ref)
    commit = git('rev-parse', 'refs/xiyou-ci/generated')
    marker = ROOT / PROJECT_REL / '.godot/xiyou_ci_snapshot'
    if marker.is_file() and marker.read_text().strip() == commit and (target / 'manifest.json').is_file():
        log('缓存里的产物就是 %s，不用重新解开' % commit[:10])
        return 0
    shutil.rmtree(target, ignore_errors=True)
    target.mkdir(parents=True)
    archive = subprocess.Popen(['git', '-C', str(ROOT), 'archive', '--format=tar', commit], stdout=subprocess.PIPE)
    subprocess.run(['tar', '-x', '-C', str(target)], stdin=archive.stdout, check=True)
    if archive.wait():
        raise RuntimeError('git archive 失败')
    for first in sorted(target.rglob('*' + PART + '000')):
        whole = first.with_name(first.name[:-len(PART + '000')])
        segs = sorted(first.parent.glob(glob_escape(whole.name) + PART + '[0-9][0-9][0-9]'))
        with open(whole, 'wb') as out:
            for s in segs:
                out.write(s.read_bytes())
                s.unlink()
    marker.parent.mkdir(parents=True, exist_ok=True)
    marker.write_text(commit + '\n')
    msg = git('log', '-1', '--format=%B', commit)
    log('产物 %s 已解开：%s' % (commit[:10], ' '.join(msg.split())[:300]))
    return 0


def glob_escape(s):
    return re.sub(r'([*?\[])', r'[\1]', s)


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def estimates(scenes, timings_file):
    seed = json.loads(SEED.read_text())
    est = {k: v * seed.get('seedFactor', 1.5) for k, v in seed['scenes'].items()}
    if timings_file and Path(timings_file).is_file():
        try:
            est.update({k: float(v) for k, v in json.loads(Path(timings_file).read_text()).items()})
        except (ValueError, AttributeError):
            log('云端耗时缓存读不出，改用种子')
    known = sorted(est[s] for s in scenes if s in est) or [30.0]
    fill = known[len(known) // 2]
    return {s: est.get(s, fill) for s in scenes}


def partition(scenes, est, jobs, target, max_shards):
    """最长的先放、每次放进当前最轻的一片（LPT）；片数按总耗时 ÷（每片并行数 × 目标秒数）取整。"""
    if not scenes:
        return []
    total = sum(est.values())
    n = max(1, min(max_shards, len(scenes), math.ceil(total / (jobs * target))))
    shards = [[0.0, []] for _ in range(n)]
    for s in sorted(scenes, key=lambda s: -est[s]):
        lightest = min(shards, key=lambda x: x[0])
        lightest[0] += est[s] / jobs
        lightest[1].append(s)
    return [sorted(x[1]) for x in shards if x[1]]


def requested_scenes(spec, all_scenes):
    """--scenes 的场景表（tools80）：要写全名带 .tscn、且 tests/ 里有；写错一个就报错停下。原来不带 .tscn 或不存在的名字被静默略过，
    全错时计划是空的，云端「0 个场景全过」显示成功。"""
    names = spec.split()
    if not names:
        raise RuntimeError('--scenes 没给场景名')
    bare = [n for n in names if not n.endswith('.tscn')]
    if bare:
        raise RuntimeError('--scenes 的场景名要带 .tscn：' + '、'.join(bare) + '（如 ' + bare[0] + '.tscn）')
    missing = [n for n in names if n not in all_scenes]
    if missing:
        raise RuntimeError('--scenes 里这些场景在 tests/ 里不存在：' + '、'.join(missing))
    return sorted(set(names))


def cmd_plan(a):
    sha = git('rev-parse', 'HEAD')
    branch = a.branch
    mode = a.mode or ('all' if branch.startswith('ci-all/') else 'xiyou_only' if branch.startswith('ci-xiyou/') else 'full' if branch.startswith('ci-full/') else 'affected')
    project = ROOT / PROJECT_REL
    all_scenes = sorted(p.name for p in (project / 'tests').glob('*.tscn'))
    legacy = legacy_xiyou_scenes()
    legacy_raw = legacy_xiyou_scenes(respect_env=False)
    if legacy_raw:
        validate_legacy_xiyou_scenes(legacy_raw, all_scenes)
    default_full_scenes = [s for s in all_scenes if s not in legacy]
    done = ls_remote('origin', RESULT_PREFIX + sha + '/all', RESULT_PREFIX + sha + '/full', RESULT_PREFIX + sha + '/affected', RESULT_PREFIX + sha + '/xiyou_only')
    covered = [] if a.scenes else [r for r in done if (
        (mode == 'affected' and r.endswith(('/affected', '/full', '/all'))) or
        (mode == 'full' and r.endswith(('/full', '/all'))) or
        (mode == 'all' and r.endswith('/all')) or
        (mode == 'xiyou_only' and r.endswith(('/xiyou_only', '/all')))
    )]
    if covered and not a.force:
        # 只在结果是通过时跳过：总装先推 ci/main 测过、通过后再推 main，main 不用再测一遍
        git('fetch', '-q', '--no-tags', 'origin', '+%s:refs/xiyou-ci/result' % covered[0], check=False)
        res = json.loads(git('cat-file', '-p', 'refs/xiyou-ci/result:result.json', check=False) or '{}')
        if res.get('passed'):
            summary('这个提交（%s）已在云端测过并通过（%s，%s），不再重跑。要重跑就手动触发并勾 force。' % (sha[:10], covered[0], res.get('runUrl', '')))
            gh_output(skip='true', count=0, matrix='{"include":[]}')
            return 0
    reasons = []
    if a.scenes:  # 只跑指定的场景（重跑失败项）
        scenes, base = requested_scenes(a.scenes, all_scenes), ''
        mode = 'scenes'  # 结果写到 refs/ci/results/<提交>/scenes，不冒充选测或整轮通过
        reasons = ['手动指定 %d 个场景' % len(scenes)]
    elif mode == 'all':
        scenes, base = all_scenes, ''
        reasons = ['手动全部整轮（含 %d 个西游专用场景）' % len(legacy & set(all_scenes))]
    elif mode == 'xiyou_only':
        scenes, base = [s for s in all_scenes if s in legacy_raw], ''
        reasons = ['手动西游专用测试（%d 个场景）' % len(scenes)]
    elif mode == 'full':
        scenes, base = default_full_scenes, ''
        if legacy:
            reasons = ['启封＋共用整轮（默认跳过 %d 个西游专用场景）' % (len(all_scenes) - len(scenes))]
    else:
        base = a.base
        pinned = ls_remote('origin', BASE_PREFIX + sha).get(BASE_PREFIX + sha)
        if pinned and git('rev-parse', '--verify', '-q', pinned + '^{commit}', check=False):
            base = pinned   # Mac 端 run 选的：上次云端通过的祖先
        if not base or set(base) == {'0'} or git('rev-parse', '--verify', '-q', base + '^{commit}', check=False) == '':
            base = 'HEAD~1'  # 新分支第一次推送时 before 全 0
        selector = load_module('selector', HERE / '选测.py')
        sel = selector.select(ROOT, base, head=sha)  # 带 head：只算已提交的差异，不把工作区未跟踪文件（缓存的 .ci-timings）当改动（tools60）
        base = sel['base']
        scenes = default_full_scenes if sel['full'] else sel['scenes']
        if sel['full']:
            mode = 'full'
        reasons = ['%s → %s' % (p, why) for p, why, _, _, _ in sel['reasons']]
        skip = skip_list(sha)
        if skip and mode == 'affected':
            scenes = [x for x in scenes if x not in skip]
            reasons.append('沿用车道结果、不再跑 %d 个：%s' % (len(skip), '、'.join(sorted(skip))))
        if sel['checks']:
            reasons.append('（非 Godot 检查 %s 不在云端跑，仍在 Mac 上跑）' % '、'.join(sel['checks']))
    est = estimates(scenes, a.timings)
    shards = partition(scenes, est, a.jobs, a.target, a.max_shards)
    ref, gen = generated_ref(branch) if shards else ('', '')
    if shards and not ref:
        raise RuntimeError('GitHub 上没有转换产物快照（%s main），先在 Mac 上跑 云端选测.py upload' % GEN_PREFIX)
    plan = {'sha': sha, 'branch': branch, 'mode': mode, 'base': base, 'scenes': scenes, 'reasons': reasons,
            'generatedRef': ref, 'generatedCommit': gen, 'estimatedSeconds': round(sum(est.values())),
            'shards': [{'shard': i + 1, 'scenes': s, 'estimatedSeconds': round(sum(est[x] for x in s) / a.jobs)} for i, s in enumerate(shards)]}
    Path(a.out).write_text(json.dumps(plan, ensure_ascii=False, indent=1) + '\n')
    lines = ['## 云端选测计划', '', '- 提交 `%s`（%s），%s' % (sha[:10], branch, {'full': '启封＋共用整轮', 'all': '全部整轮（含西游专用）', 'xiyou_only': '西游专用测试（手动）', 'scenes': '指定场景'}.get(mode, '选测，基准 ' + base)),
             '- 场景 %d 个，分 %d 片，预计用 %d 分钟额度' % (len(scenes), len(shards), billable_minutes(shards, est, a.jobs)),
             '- 产物快照 `%s` %s' % (ref or '（不用）', gen[:10])]
    if reasons:
        lines += ['', '<details><summary>选测理由</summary>', '', *['- ' + r.replace('|', '｜') for r in reasons], '', '</details>']
    summary('\n'.join(lines))
    matrix = {'include': [{'shard': i + 1, 'scenes': ' '.join(s)} for i, s in enumerate(shards)]}
    gh_output(skip='false', count=len(shards), matrix=json.dumps(matrix), generated_ref=ref, generated_commit=gen, mode=mode)
    return 0


def skip_list(sha):
    """Mac 端推来的「沿用车道结果」场景表（refs/ci/skip/<提交>:skip.json）；没有或读不了返回空集合（照跑）。"""
    if not ls_remote('origin', SKIP_PREFIX + sha):
        return set()
    git('fetch', '-q', '--no-tags', 'origin', '+%s%s:refs/xiyou-ci/skip' % (SKIP_PREFIX, sha), check=False)
    try:
        got = json.loads(git('cat-file', '-p', 'refs/xiyou-ci/skip:skip.json', check=False) or '[]')
    except ValueError:
        return set()
    return {x for x in got if isinstance(x, str)} if isinstance(got, list) else set()


def billable_minutes(shards, est, jobs):
    """Actions 按每个任务向上取整到分钟计费：计划、准备、汇总各约 1 分钟（准备要导入时约 3 分钟），每片＝测试时间＋约 1 分钟取缓存。"""
    if not shards:
        return 1
    return 4 + sum(math.ceil(sum(est[x] for x in s) / jobs / 60 + 0.8) for s in shards)


def cmd_estimate(a):
    """不推送，只在本机算一次：按 选测.py 会选哪些场景、分几片、大约用多少分钟额度和多久跑完。"""
    project = ROOT / PROJECT_REL
    all_scenes = sorted(p.name for p in (project / 'tests').glob('*.tscn'))
    legacy = legacy_xiyou_scenes()
    legacy_raw = legacy_xiyou_scenes(respect_env=False)
    if legacy_raw:
        validate_legacy_xiyou_scenes(legacy_raw, all_scenes)
    default_full_scenes = [s for s in all_scenes if s not in legacy]
    if getattr(a, 'xiyou_only', False):
        scenes, why = [s for s in all_scenes if s in legacy_raw], '西游专用测试（手动）'
    elif a.full and getattr(a, 'include_xiyou', False):
        scenes, why = all_scenes, '全部整轮（含西游专用）'
    elif a.full:
        scenes, why = default_full_scenes, '启封＋共用整轮'
    else:
        sel = load_module('selector', HERE / '选测.py').select(ROOT, a.base or remote_name() + '/main')
        scenes, why = (default_full_scenes, '选测结论是整轮（启封＋共用）') if sel['full'] else (sel['scenes'], '选测，基准 ' + sel['base'])
    est = estimates(scenes, None)
    shards = partition(scenes, est, a.jobs, a.target, a.max_shards)
    longest = max([sum(est[x] for x in s) / a.jobs for s in shards] or [0])
    print('%s：%d 个场景，分 %d 片；约用 %d 分钟额度（每月免费 2000），约 %d 分钟跑完（含准备）' % (
        why, len(scenes), len(shards), billable_minutes(shards, est, a.jobs), longest / 60 + 4 if shards else 1))
    return 0


def cmd_shard(a):
    """跑一片：照搬 并行测试.py（同样的判定、偶发重跑、日志），只把单场景超时放宽到 TEST_TIMEOUT。"""
    runner = load_module('parallel_tests', HERE / '并行测试.py')
    runner.TIMEOUT, runner.SLOW = TEST_TIMEOUT, TEST_TIMEOUT // 2
    names = a.scenes.split()
    log_dir = Path(a.log_dir)
    log_dir.mkdir(parents=True, exist_ok=True)
    names_file = log_dir / 'scenes.txt'
    names_file.write_text(''.join(n + '\n' for n in names))
    failed_file = log_dir / 'failed.tsv'
    os.environ.update(CHECK_FAILED_FILE=str(failed_file), CHECK_GLOBAL_JOBS=str(a.jobs),
                      XIYOU_TEST_STATE_DIR=str(log_dir.parent / 'xiyou_test_state'), XIYOU_TEST_HEARTBEAT='120')
    sys.argv = ['并行测试.py', a.godot, str(ROOT / PROJECT_REL), '--jobs', str(a.jobs), '--log-dir', str(log_dir),
                '--names-file', str(names_file)]
    start = time.time()
    rc = runner.main()
    timings = json.loads((log_dir / 'test_timings.json').read_text()) if (log_dir / 'test_timings.json').is_file() else {}
    result = {'shard': a.shard, 'rc': rc, 'wallSeconds': round(time.time() - start, 1), 'scenes': names,
              'timings': {s['name']: s['seconds'] for s in timings.get('scenes', [])},
              'failed': sorted(timings.get('failed', [])), 'flaky': sorted(timings.get('flakyRerunPassed', []))}
    if rc and not result['failed']:
        result['failed'] = [n for n in names if not next((s['passed'] for s in timings.get('scenes', []) if s['name'] == n), False)] or names
    Path(a.out).write_text(json.dumps(result, ensure_ascii=False, indent=1) + '\n')
    return rc


def cmd_report(a):
    plan = json.loads(Path(a.plan).read_text()) if a.plan and Path(a.plan).is_file() else {}
    results = [json.loads(p.read_text()) for p in sorted(Path(a.results).glob('**/shard-*.json'))] if a.results else []
    sha = plan.get('sha') or git('rev-parse', 'HEAD')
    want = {s['shard'] for s in plan.get('shards', [])}
    got = {r['shard'] for r in results}
    failed = sorted({f for r in results for f in r['failed']})
    flaky = sorted({f for r in results for f in r['flaky']})
    lost = sorted(want - got)
    if a.job_status == 'cancelled':
        summary('运行被取消（多半是同一分支又推了新提交），不写结果。')
        return 0
    passed = not failed and not lost and a.job_status in ('success', 'skipped')
    timings = {}
    if a.timings and Path(a.timings).is_file():
        try:
            timings = json.loads(Path(a.timings).read_text())
        except ValueError:
            timings = {}
    for r in results:
        timings.update(r['timings'])
    if a.timings:
        Path(a.timings).parent.mkdir(parents=True, exist_ok=True)
        Path(a.timings).write_text(json.dumps(dict(sorted(timings.items())), ensure_ascii=False, indent=0) + '\n')
    run_url = '%s/%s/actions/runs/%s' % (os.environ.get('GITHUB_SERVER_URL', ''), os.environ.get('GITHUB_REPOSITORY', ''), os.environ.get('GITHUB_RUN_ID', ''))
    walls = [r['wallSeconds'] for r in results]
    res = {'sha': sha, 'branch': plan.get('branch', ''), 'mode': plan.get('mode', a.mode or 'affected'), 'base': plan.get('base', ''),
           'passed': passed, 'scenes': len(plan.get('scenes', [])), 'failed': failed, 'flaky': flaky, 'lostShards': lost,
           'jobStatus': a.job_status, 'shards': len(want), 'longestShardSeconds': max(walls or [0]),
           'testSeconds': round(sum(sum(r['timings'].values()) for r in results)),
           'generatedRef': plan.get('generatedRef', ''), 'generatedCommit': plan.get('generatedCommit', ''), 'runUrl': run_url,
           'sceneNames': plan.get('scenes', []),  # 合并沿用车道结果用（沿用车道.py，tools43）
           'time': datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds')}
    head = '✓ 云端选测通过' if passed else '✗ 云端选测有失败'
    how = {'full': '启封＋共用整轮', 'all': '全部整轮（含西游专用）', 'xiyou_only': '西游专用测试（手动）', 'scenes': '指定场景'}.get(res['mode'], '选测（基准 %s）' % res['base'])
    lines = ['## %s' % head, '', '- 提交 %s（%s），%s，%d 个场景、%d 片，最长一片 %.1f 分钟' % (
        sha[:10], res['branch'], how, res['scenes'], res['shards'], res['longestShardSeconds'] / 60)]
    if failed:
        lines.append('- 失败场景 %d 个：%s（日志在运行页的 logs-shard-* 附件）' % (len(failed), '、'.join(failed)))
    if lost:
        lines.append('- 第 %s 片没有交回结果（任务出错或超时，看运行页）' % '、'.join(map(str, lost)))
    if a.job_status not in ('success', 'skipped') and not failed and not lost:
        lines.append('- 准备或测试任务状态 %s（看运行页）' % a.job_status)
    if flaky:
        lines.append('- 偶发（并行时失败、单跑通过，算通过）：%s' % '、'.join(flaky))
    lines.append('- 运行页：%s' % run_url)
    text = '\n'.join(lines) + '\n'
    summary(text)
    if a.publish:
        tmp = tempfile.mkdtemp()
        idx = dict(os.environ, GIT_INDEX_FILE=os.path.join(tmp, 'index'), **BOT)
        blobs = [(git('hash-object', '-w', '--stdin', input=json.dumps(res, ensure_ascii=False, indent=1) + '\n'), 'result.json'),
                 (git('hash-object', '-w', '--stdin', input=text), 'summary.md')]
        tree = git('mktree', input=''.join('100644 blob %s\t%s\n' % b for b in blobs))
        commit = git('commit-tree', tree, input='ci result %s %s\n' % (sha, res['mode']), env=idx)
        git_push('push', '-q', '--force', 'origin', '%s:%s%s/%s' % (commit, RESULT_PREFIX, sha, res['mode']))
        shutil.rmtree(tmp, ignore_errors=True)
    return 0 if passed else 1


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    p = sub.add_parser('upload'); p.add_argument('--branch')
    p = sub.add_parser('run'); p.add_argument('--branch'); p.add_argument('--full', action='store_true')
    p.add_argument('--include-xiyou', action='store_true', help='与 --full 同用：推 ci-all/<分支>，跑全部场景（含西游专用）')
    p.add_argument('--xiyou-only', action='store_true', help='手动入口：推 ci-xiyou/<分支>，只跑西游专用测试')
    p.add_argument('--base', help='选测基准提交；默认取 HEAD 的祖先里最近一个云端已通过的，没有就用 GitHub main 的分叉点')
    p.add_argument('--no-upload', action='store_true', help='不传产物（用 GitHub 上已有的本分支或 main 的快照）')
    p.add_argument('--commit', help='推这个提交而不是 HEAD（检查.sh --cloud 把工作区未提交改动做成临时快照提交，BK）')
    p.add_argument('--skip', default='', help='沿用车道结果、云端不再跑的场景（空格分隔，检查.sh 据 沿用车道.py 给；tools43）')
    p = sub.add_parser('adopt'); p.add_argument('snapshot'); p.add_argument('commit', nargs='?', default='HEAD')
    p = sub.add_parser('trust'); p.add_argument('commit'); p.add_argument('--reason', required=True)
    p = sub.add_parser('estimate'); p.add_argument('--base', help='默认 <GitHub 远端>/main'); p.add_argument('--full', action='store_true')
    p.add_argument('--include-xiyou', action='store_true'); p.add_argument('--xiyou-only', action='store_true')
    p.add_argument('--jobs', type=int, default=2); p.add_argument('--target', type=int, default=600); p.add_argument('--max-shards', type=int, default=16)
    p = sub.add_parser('wait'); p.add_argument('commit', nargs='?'); p.add_argument('--mode', choices=['affected', 'full', 'xiyou_only', 'all'])
    p.add_argument('--timeout', type=int, default=3600); p.add_argument('--interval', type=int, default=30)
    sub.add_parser('godot')
    p = sub.add_parser('fetch'); p.add_argument('--ref', required=True)
    p = sub.add_parser('plan'); p.add_argument('--branch', required=True); p.add_argument('--mode', choices=['affected', 'full', 'xiyou_only', 'all', ''])
    p.add_argument('--base', default='origin/main'); p.add_argument('--force', action='store_true')
    p.add_argument('--scenes', default='', help='只跑这些场景（空格分隔），不按选测')
    p.add_argument('--timings'); p.add_argument('--jobs', type=int, default=2); p.add_argument('--target', type=int, default=600)
    p.add_argument('--max-shards', type=int, default=16); p.add_argument('--out', default='plan.json')
    p = sub.add_parser('shard'); p.add_argument('--godot', required=True); p.add_argument('--scenes', required=True)
    p.add_argument('--shard', type=int, required=True); p.add_argument('--jobs', type=int, default=2)
    p.add_argument('--log-dir', required=True); p.add_argument('--out', required=True)
    p = sub.add_parser('report'); p.add_argument('--plan'); p.add_argument('--results'); p.add_argument('--timings')
    p.add_argument('--job-status', default='success'); p.add_argument('--mode'); p.add_argument('--publish', action='store_true')
    a = ap.parse_args(argv)
    try:
        return globals()['cmd_' + a.cmd](a)
    except (RuntimeError, OSError, subprocess.CalledProcessError) as error:
        print('云端选测 %s 失败：%s' % (a.cmd, error), file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main())
