#!/bin/bash
# 自建测试机的 VM 启动脚本（T792）：随 VM 元数据下发，每次开机以 root 跑一遍，可重复执行。说明见 ../云端测试.md「自建测试机」。
# 本文件是公开的，而且 VM 上的任务能从元数据服务读到它：不许写任何令牌、口令、密钥。
# runner 凭据由本机 自建机.py 现生成一次性 JIT 配置，经 IAP SSH 的标准输入写进 /run（内存盘），一份只能跑一个任务，关机即没。
set -euo pipefail
SLOTS=4
IDLE_MINUTES=30      # 连续这么久没有任务就关机
MONTH_HOURS=180      # 每月最多开这么多小时（预算停机：按非抢占价算也不到 60 欧）
LIB=/usr/local/lib/xiyou-ci

install -d -m 755 $LIB
install -d -m 700 /run/xiyou-ci /run/xiyou-ci/queue /run/xiyou-ci/claimed /var/lib/xiyou-ci
touch /run/xiyou-ci/last_busy
cat > $LIB/conf <<CONF
SLOTS=$SLOTS
IDLE_MINUTES=$IDLE_MINUTES
MONTH_HOURS=$MONTH_HOURS
CONF

# ---- 看门：每分钟跑一次。空闲到点关机；本月开机时数用完关机（计数只有 root 能改）----
cat > $LIB/watchdog <<'W'
#!/bin/bash
set -u
. /usr/local/lib/xiyou-ci/conf
if pgrep -f 'bin/Runner[.]Worker' >/dev/null; then touch /run/xiyou-ci/last_busy; fi
m=/var/lib/xiyou-ci/minutes-$(date -u +%Y%m)
used=$(( $(cat "$m" 2>/dev/null || echo 0) + 1 )); echo "$used" > "$m"
idle=$(( ($(date +%s) - $(stat -c %Y /run/xiyou-ci/last_busy)) / 60 ))
if [ "$used" -ge $((MONTH_HOURS * 60)) ]; then
  echo "xiyou-ci：本月已开 $used 分钟，到上限，关机" | tee /dev/console; systemctl poweroff
elif [ "$idle" -ge "$IDLE_MINUTES" ]; then
  echo "xiyou-ci：空闲 $idle 分钟，关机" | tee /dev/console; systemctl poweroff
fi
W

# ---- 一个槽：取一份 JIT 配置 → 清空该槽用户的家 → 以非 root 用户跑一个任务 → 再取 ----
cat > $LIB/slot <<'S'
#!/bin/bash
set -u
n=$1; u=run$n; home=/home/$u; R=/run/xiyou-ci
while :; do
  f=$(ls $R/queue 2>/dev/null | head -1)
  if [ -z "$f" ] || [ ! -d /opt/xiyou-ci/current ] || ! mv "$R/queue/$f" "$R/claimed/$n" 2>/dev/null; then sleep 3; continue; fi
  pkill -KILL -u "$u" 2>/dev/null
  find "$home" -mindepth 1 -delete
  cp -a /opt/xiyou-ci/current/. "$home/"; chown -R "$u:$u" "$home"; chmod 700 "$home"
  (umask 077; printf 'ACTIONS_RUNNER_INPUT_JITCONFIG=%s\n' "$(cat $R/claimed/$n)" > $R/env.$n)
  rm -f "$R/claimed/$n"
  echo "槽 $n：开始一个 runner"
  # 环境文件由 systemd（root）读入，任务用户读不到文件；NoNewPrivileges 使 sudo／setuid 失效；
  # 禁访元数据服务的地址；单元结束时 cgroup 里的进程全部清掉。
  systemd-run --quiet --wait --collect --pipe --unit="xiyou-job-$n" \
    -p User="$u" -p Group="$u" -p WorkingDirectory="$home" -p EnvironmentFile=$R/env.$n \
    -p NoNewPrivileges=yes -p ProtectSystem=strict -p ReadWritePaths="$home" -p PrivateTmp=yes \
    -p TemporaryFileSystem=/dev/shm -p ProtectProc=invisible -p PrivateDevices=yes \
    -p ProtectKernelTunables=yes -p ProtectControlGroups=yes -p RestrictSUIDSGID=yes \
    -p CapabilityBoundingSet= -p IPAddressDeny=169.254.169.254 -p MemoryMax=14G -p OOMPolicy=continue \
    --setenv=HOME="$home" --setenv=USER="$u" --setenv=LANG=C.UTF-8 \
    "$home/run.sh" </dev/null
  echo "槽 $n：runner 退出（$?）"
  rm -f $R/env.$n
  find "$home" -mindepth 1 -delete
done
S

# ---- 本机经 IAP SSH 以 sudo 调：标准输入第一行是 runner 版本与 SHA256，其余每行一份 JIT 配置 ----
cat > /usr/local/sbin/xiyou-ci <<'C'
#!/bin/bash
set -euo pipefail
. /usr/local/lib/xiyou-ci/conf
R=/run/xiyou-ci
case "${1:-}" in
supply)
  IFS=' ' read -r ver sha
  [[ $ver =~ ^[0-9.]+$ && $sha =~ ^[0-9a-f]{64}$ ]] || { echo '版本行不对' >&2; exit 2; }
  touch $R/last_busy
  exec 9>$R/lock; flock 9
  d=/opt/xiyou-ci/$ver
  if [ ! -x $d/run.sh ]; then
    t=$(mktemp -d /opt/xiyou-ci/.tmp.XXXX)
    curl -fsSL --retry 5 --retry-all-errors -o $t/r.tgz "https://github.com/actions/runner/releases/download/v$ver/actions-runner-linux-x64-$ver.tar.gz"
    echo "$sha  $t/r.tgz" | sha256sum -c --quiet
    mkdir $t/x; tar -xzf $t/r.tgz -C $t/x; rm -f $t/r.tgz; chown -R root:root $t/x; rm -rf $d; mv $t/x $d; rmdir $t
  fi
  ln -sfn $d /opt/xiyou-ci/current
  find /opt/xiyou-ci -mindepth 1 -maxdepth 1 -type d ! -name "$ver" -exec rm -rf {} +
  i=0; umask 077
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    i=$((i+1)); p=$R/queue/$(date +%s%N)-$(printf %03d $i); printf '%s' "$line" > $R/.new; mv $R/.new $p
  done
  touch $R/last_busy
  echo "收到 $i 份，排队 $(ls $R/queue | wc -l) 份" ;;
status)
  echo "排队 $(ls $R/queue | wc -l) 份；在跑任务 $(pgrep -fc 'bin/Runner[.]Worker' || true) 个；空闲 $(( ($(date +%s) - $(stat -c %Y $R/last_busy)) / 60 )) 分钟；本月已开 $(cat /var/lib/xiyou-ci/minutes-$(date -u +%Y%m) 2>/dev/null || echo 0) 分钟（上限 $((MONTH_HOURS*60))）" ;;
*) echo '用法：xiyou-ci supply|status' >&2; exit 64 ;;
esac
C
chmod 755 $LIB/watchdog $LIB/slot /usr/local/sbin/xiyou-ci

# 看门先起来，后面装依赖卡住也会按时关机
cat > /etc/systemd/system/xiyou-watchdog.service <<'U'
[Service]
Type=oneshot
ExecStart=/usr/local/lib/xiyou-ci/watchdog
U
cat > /etc/systemd/system/xiyou-watchdog.timer <<'U'
[Timer]
OnActiveSec=60
OnUnitActiveSec=60
AccuracySec=1s
U
cat > /etc/systemd/system/xiyou-slot@.service <<'U'
[Service]
ExecStart=/usr/local/lib/xiyou-ci/slot %i
ExecStopPost=-/usr/bin/systemctl stop xiyou-job-%i.service
Restart=always
RestartSec=5
U
systemctl daemon-reload
systemctl start xiyou-watchdog.timer

# ---- 依赖：只在第一次开机装 ----
if [ ! -f /var/lib/xiyou-ci/deps-v1 ]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get -o DPkg::Lock::Timeout=300 update -qq
  # 文泉驿：云端选测.py godot 见到中文字体就不再用 sudo 装；zstd：actions/cache 解包；libicu：runner 自己要
  apt-get -o DPkg::Lock::Timeout=300 install -y -qq --no-install-recommends \
    git curl ca-certificates python3 unzip xz-utils zstd tar jq procps fontconfig fonts-wqy-zenhei fonts-dejavu-core \
    libicu74 libssl3 zlib1g libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libgl1 libasound2t64 zsh nodejs
  for n in $(seq $SLOTS); do id run$n >/dev/null 2>&1 || useradd -m -s /bin/bash run$n; chmod 700 /home/run$n; done
  touch /var/lib/xiyou-ci/deps-v1
fi
install -d -m 755 /opt/xiyou-ci
for n in $(seq $SLOTS); do systemctl start xiyou-slot@$n; done
touch /run/xiyou-ci/ready
echo 'xiyou-ci：就绪'
