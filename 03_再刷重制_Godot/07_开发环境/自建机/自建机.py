#!/usr/bin/env python3
"""自建测试机（T792）：一台 Google Cloud Spot VM，同时跑 4 个一次性 GitHub runner。说明见 ../云端测试.md「自建测试机」。

  自建机.py create            建专用网络、防火墙（只放行 IAP 的 SSH）和 VM
  自建机.py up [--count 16]   开机（已开就跳过），生成 count 份一次性 runner 配置送过去；一份只能跑一个任务
  自建机.py stop / status     停机／看状态
  自建机.py destroy --yes     拆除：VM（连盘）、防火墙、子网、网络、GitHub 上剩下的 runner、SHARD_RUNNER 变量、本机 SSH 密钥

凭据：runner 配置（GitHub 的 JIT config）由本机的 gh 登录现生成，走 SSH 标准输入写进 VM 内存盘；不打印、不落本机盘、
不进命令行参数。VM 上没有 gh 令牌、没有 Google 服务账号。
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = 'project-d699064c-325d-4fdb-a53'
REGION, ZONE = 'europe-west9', os.environ.get('XIYOU_GCE_ZONE', 'europe-west9-a')
NAME = NET = 'xiyou-ci'
REPO, LABEL = 'luiluu/PlayAgain-xiyou-godot', 'xiyou-gce'
KEYDIR = Path.home() / '.config/xiyou-ci'
KEY = KEYDIR / 'ssh_key'
SDK = Path('/opt/homebrew/share/google-cloud-sdk/bin')


class Fail(Exception):
    pass


def tool(name):
    found = shutil.which(name) or next((str(d / name) for d in (SDK, Path('/opt/homebrew/bin')) if (d / name).is_file()), None)
    if not found:
        raise Fail('本机没有 %s' % name)
    return found


def call(cmd, input=None, timeout=300, tries=1):
    """跑命令返回标准输出；失败只报标准错误（标准输出可能是凭据，绝不打印）。网络偶断时重试 tries 次。"""
    for i in range(tries):
        try:
            r = subprocess.run(cmd, input=input, capture_output=True, text=True, timeout=timeout)
        except subprocess.TimeoutExpired:
            err = '超时 %d 秒' % timeout
        else:
            if r.returncode == 0:
                return r.stdout
            err = r.stderr.strip()[-600:]
        if i + 1 < tries:
            time.sleep(3)
    raise Fail('%s 失败：%s' % (' '.join([Path(cmd[0]).name] + cmd[1:4]), err))


def gcloud(*args, tries=3, timeout=300):
    return call([tool('gcloud'), *args, '--project', PROJECT, '--quiet'], timeout=timeout, tries=tries)


def gh(*args, tries=4, input=None):
    return call([tool('gh'), 'api', *args], timeout=60, tries=tries, input=input)


def vm_state():
    out = gcloud('compute', 'instances', 'list', '--filter=name=' + NAME, '--format=json(status,zone)')
    rows = json.loads(out or '[]')
    return rows[0]['status'] if rows else None


def ssh(command, input=None, timeout=120, tries=1):
    proxy = "'%s' compute start-iap-tunnel %s 22 --listen-on-stdin --project %s --zone %s --verbosity=error" % (tool('gcloud'), NAME, PROJECT, ZONE)
    return call(['ssh', '-i', str(KEY), '-o', 'IdentitiesOnly=yes', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=20',
                 '-o', 'StrictHostKeyChecking=accept-new', '-o', 'HostKeyAlias=' + NAME, '-o', 'ForwardAgent=no',
                 '-o', 'UserKnownHostsFile=' + str(KEYDIR / 'known_hosts'), '-o', 'ProxyCommand=' + proxy, 'ops@' + NAME, command],
                input=input, timeout=timeout, tries=tries)


def exists(kind, name, *scope):
    out = gcloud('compute', *kind.split(), 'list', '--filter=name=' + name, '--format=value(name)')
    return bool(out.strip())


def approval_policy():
    return json.loads(gh('repos/%s/actions/permissions/fork-pr-contributor-approval' % REPO))['approval_policy']


def require_approval():
    """公开仓挂自建 runner 的前提：外部贡献者的 PR 工作流一律先审批。没开就不生成 runner 配置。"""
    if approval_policy() != 'all_external_contributors':
        raise Fail('仓库没开「所有外部贡献者的工作流都要审批」，不注册 runner')


def cmd_create(a):
    KEYDIR.mkdir(mode=0o700, parents=True, exist_ok=True)
    if not KEY.is_file():
        call(['ssh-keygen', '-q', '-t', 'ed25519', '-N', '', '-C', 'xiyou-ci', '-f', str(KEY)])
    gcloud('services', 'enable', 'iap.googleapis.com')
    if not exists('networks', NET):
        gcloud('compute', 'networks', 'create', NET, '--subnet-mode=custom')
    if not exists('networks subnets', NET):
        gcloud('compute', 'networks', 'subnets', 'create', NET, '--network=' + NET, '--region=' + REGION, '--range=10.77.0.0/24')
    if not exists('firewall-rules', NET + '-iap-ssh'):
        gcloud('compute', 'firewall-rules', 'create', NET + '-iap-ssh', '--network=' + NET, '--direction=INGRESS',
               '--allow=tcp:22', '--source-ranges=35.235.240.0/20')
    if vm_state() is None:
        meta = 'enable-oslogin=FALSE,block-project-ssh-keys=TRUE,ssh-keys=ops:' + KEY.with_suffix('.pub').read_text().strip()
        gcloud('compute', 'instances', 'create', NAME, '--zone=' + ZONE, '--machine-type=e2-standard-8', '--subnet=' + NET,
               '--provisioning-model=SPOT', '--instance-termination-action=STOP', '--max-run-duration=12h',
               '--no-service-account', '--no-scopes', '--image-family=ubuntu-2404-lts-amd64', '--image-project=ubuntu-os-cloud',
               '--boot-disk-size=60GB', '--boot-disk-type=pd-balanced', '--shielded-secure-boot', '--shielded-vtpm',
               '--metadata=' + meta, '--metadata-from-file=startup-script=' + str(HERE / '启动脚本.sh'), tries=1)
    print('已建好并开机：%s（%s）' % (NAME, ZONE))


def offline_runners():
    out = gh('repos/%s/actions/runners?per_page=100' % REPO, '--paginate', '--jq',
             '.runners[]|select(.status=="offline" and .busy==false)|select(any(.labels[];.name=="%s"))|.id' % LABEL)
    return out.split()


def drop_offline():
    ids = offline_runners()
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(lambda i: gh('-X', 'DELETE', 'repos/%s/actions/runners/%s' % (REPO, i)), ids))
    return len(ids)


def jit_config(i):
    body = {'name': '%s-%d-%02d-%s' % (LABEL, int(time.time()), i, os.urandom(2).hex()), 'runner_group_id': 1, 'labels': [LABEL], 'work_folder': 'work'}
    return json.loads(gh('-X', 'POST', 'repos/%s/actions/runners/generate-jitconfig' % REPO, '--input', '-', input=json.dumps(body)))['encoded_jit_config']


def cmd_up(a):
    t0 = time.time()
    require_approval()
    state = vm_state()
    if state is None:
        raise Fail('VM 还没建，先跑 自建机.py create')
    while state in ('STOPPING', 'SUSPENDING') and time.time() - t0 < 150:
        time.sleep(5)
        state = vm_state()
    if state == 'TERMINATED':
        gcloud('compute', 'instances', 'start', NAME, '--zone=' + ZONE, tries=2)
        drop_offline()  # 上次关机时没用掉的配置已随内存盘消失，GitHub 上的空登记一并清掉
    while True:  # 等启动脚本就绪（第一次开机要装依赖，约 2 分钟）
        try:
            ssh('sudo test -f /run/xiyou-ci/ready', timeout=45)
            break
        except Fail as e:
            if time.time() - t0 > a.timeout:
                raise Fail('等 VM 就绪超时：%s' % e)
            time.sleep(5)
    dl = next(d for d in json.loads(gh('repos/%s/actions/runners/downloads' % REPO)) if d['os'] == 'linux' and d['architecture'] == 'x64')
    version = dl['filename'].removeprefix('actions-runner-linux-x64-').removesuffix('.tar.gz')
    with ThreadPoolExecutor(4) as ex:
        configs = list(ex.map(jit_config, range(a.count)))
    # 本机网络常被重置，送配置也重试；万一重复送到也无害：配置用过即作废，槽会接着取下一份
    out = ssh('sudo /usr/local/sbin/xiyou-ci supply', input='\n'.join(['%s %s' % (version, dl['sha256_checksum']), *configs]) + '\n', timeout=180, tries=4)
    print('自建机就绪（%d 秒）：%s' % (time.time() - t0, out.strip()))


def cmd_stop(a):
    if vm_state() in (None, 'TERMINATED'):
        print('本来就停着')
        return
    gcloud('compute', 'instances', 'stop', NAME, '--zone=' + ZONE)
    print('已停机，清掉 %d 个没用的 runner 登记' % drop_offline())


def cmd_status(a):
    state = vm_state()
    print('VM：%s' % (state or '没建'))
    print('fork PR 审批：%s' % approval_policy())
    if state == 'RUNNING':
        print(ssh('sudo /usr/local/sbin/xiyou-ci status', tries=3).strip())
    print(gh('repos/%s/actions/runners?per_page=100' % REPO, '--jq',
             '"GitHub 上登记的 runner：\\(.total_count)；在线 \\([.runners[]|select(.status=="online")]|length)"').strip())


def cmd_destroy(a):
    if not a.yes:
        raise Fail('会删掉 VM、磁盘和网络，确定就加 --yes')
    if vm_state() is not None:
        gcloud('compute', 'instances', 'delete', NAME, '--zone=' + ZONE, '--delete-disks=all')
    if exists('firewall-rules', NET + '-iap-ssh'):
        gcloud('compute', 'firewall-rules', 'delete', NET + '-iap-ssh')
    if exists('networks subnets', NET):
        gcloud('compute', 'networks', 'subnets', 'delete', NET, '--region=' + REGION)
    if exists('networks', NET):
        gcloud('compute', 'networks', 'delete', NET)
    names = json.loads(gh('repos/%s/actions/variables' % REPO))['variables']
    if any(v['name'] == 'SHARD_RUNNER' for v in names):
        gh('-X', 'DELETE', 'repos/%s/actions/variables/SHARD_RUNNER' % REPO)
    n = drop_offline()
    for f in (KEY, KEY.with_suffix('.pub'), KEYDIR / 'known_hosts'):
        f.unlink(missing_ok=True)
    print('已拆除（另删 %d 个 runner 登记）' % n)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    for name in ('create', 'stop', 'status'):
        sub.add_parser(name)
    p = sub.add_parser('up'); p.add_argument('--count', type=int, default=16, choices=range(1, 33), metavar='1-32')
    p.add_argument('--timeout', type=int, default=420, help='等 VM 就绪最多多少秒')
    p = sub.add_parser('destroy'); p.add_argument('--yes', action='store_true')
    a = ap.parse_args(argv)
    try:
        globals()['cmd_' + a.cmd](a)
    except Fail as e:
        print('自建机 %s 没成：%s' % (a.cmd, e), file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
