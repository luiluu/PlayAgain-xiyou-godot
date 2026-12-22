#!/usr/bin/env python3
"""T838 跑批器：按 jobs.txt 逐条起 Godot，全机 headless Godot 进程数到上限就等（Kyo 规矩：同时最多 4 个）。
每条：<名字>\t<输出前缀>\t<godot 场景>\t<参数…>。输出 JSON 已在（或 .done 标记在）就跳过；日志写 <前缀>.log。用法：queue.py jobs.txt [上限 4] [自己最多几个 3]
上限写 slot：不自己数进程，改走 占槽.py 的全机共用槽排队（先来先得），自己同时最多 [自己最多几个] 个。
第 4 个参数：每条命令的时限（秒，从占到槽、真正开跑算起），到时杀掉、.done 记非 0；不写不限（R2 起必写）。
R2 起开跑前先核参数：t687_peak_probe 的命令必须带 COMMON 里每一项，缺一项就整批不跑（R1 漏 --force-all-tiers 的教训）。"""
import subprocess, sys, time, os, tempfile, pathlib
here = pathlib.Path(__file__).resolve().parent
root = here.parents[4] / "03_再刷重制_Godot"
jobs = [l.rstrip("\n").split("\t") for l in open(sys.argv[1], encoding="utf-8") if l.strip() and not l.startswith("#")]
SLOT = len(sys.argv) > 2 and sys.argv[2] == "slot"
cap = 4 if SLOT else (int(sys.argv[2]) if len(sys.argv) > 2 else 4)
mine_cap = int(sys.argv[3]) if len(sys.argv) > 3 else 3
LIMIT = int(sys.argv[4]) if len(sys.argv) > 4 else 0
COMMON = ["--tier=all", "--book-build=lianyu", "--noisy", "--force-all-tiers", "--cap-nine=", "--seed=", "--actors=", "--out="]
bad = [(j[0], c) for j in jobs if "t687_peak_probe" in j[2] for c in COMMON if not any(a == c or (c.endswith("=") and a.startswith(c)) for a in j[3:])]
bad += [(j[0], "--force-all-tiers") for j in jobs
        if "t687_peak_probe" not in j[2] and "--force-all-tiers" not in j[3:]]
if bad:
    sys.exit("参数不齐，不跑：" + "；".join("%s 缺 %s" % b for b in bad))
def godots():
    out = subprocess.run(["pgrep", "-f", "MacOS/Godot --headless"], capture_output=True, text=True).stdout.split()  # 门禁豁免：pgrep 只数进程，不起 Godot
    return len(out)
running = {}
pending = [j for j in jobs if not (here / (j[1] + ".done")).exists()]
while pending or running:
    for n, p in list(running.items()):
        if p.poll() is not None:
            pre = running_pre[n]
            (here / (pre + ".done")).write_text(str(p.returncode))
            print(time.strftime("%H:%M:%S"), "DONE", n, "exit", p.returncode, flush=True)
            del running[n]
    if pending and len(running) < mine_cap and (SLOT or godots() < cap):
        name, pre, scene, *args = pending.pop(0)
        (here / pre).parent.mkdir(parents=True, exist_ok=True)
        args = [a.replace("{OUT}", str(here / pre)).replace("{DIR}", str((here / pre).parent)) for a in args]
        env = dict(os.environ, HOME=tempfile.mkdtemp(prefix="t687h_"))
        log = open(here / (pre + ".log"), "w")
        cmd = [str(root / "07_开发环境/godot"), "--headless", "--audio-driver", "Dummy", "--path", str(root / "01_Godot工程"),
               "-s", "res://tests/test_main_loop.gd", scene, "--"] + args
        if LIMIT:
            cmd = ["/usr/bin/perl", "-e", "alarm shift; exec @ARGV or die", str(LIMIT)] + cmd
        if SLOT:
            cmd = [sys.executable, str(root / "07_开发环境/占槽.py"), "--label", "T838 " + name, "--"] + cmd
        running[name] = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env)
        globals().setdefault("running_pre", {})[name] = pre
        print(time.strftime("%H:%M:%S"), "START", name, flush=True)
        time.sleep(8)
        continue
    time.sleep(15)
print("ALL_DONE", flush=True)
