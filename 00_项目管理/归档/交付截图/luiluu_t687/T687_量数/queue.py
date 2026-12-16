#!/usr/bin/env python3
"""T687 跑批器：按 jobs.txt 逐条起 Godot，全机 headless Godot 进程数到上限就等（Kyo 规矩：同时最多 4 个）。
每条：<名字>\t<输出前缀>\t<godot 场景>\t<参数…>。输出 JSON 已在（或 .done 标记在）就跳过；日志写 <前缀>.log。用法：queue.py jobs.txt [上限 4] [自己最多几个 3]
上限写 slot：不自己数进程，改走 占槽.py 的全机共用槽排队（先来先得），自己同时最多 [自己最多几个] 个。"""
import subprocess, sys, time, os, tempfile, pathlib
here = pathlib.Path(__file__).resolve().parent
root = here.parents[4] / "03_再刷重制_Godot"
jobs = [l.rstrip("\n").split("\t") for l in open(sys.argv[1], encoding="utf-8") if l.strip() and not l.startswith("#")]
SLOT = len(sys.argv) > 2 and sys.argv[2] == "slot"
cap = 4 if SLOT else (int(sys.argv[2]) if len(sys.argv) > 2 else 4)
mine_cap = int(sys.argv[3]) if len(sys.argv) > 3 else 3
def godots():
    out = subprocess.run(["pgrep", "-f", "MacOS/Godot --headless"], capture_output=True, text=True).stdout.split()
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
        if SLOT:
            cmd = [sys.executable, str(root / "07_开发环境/占槽.py"), "--label", "T687 " + name, "--"] + cmd
        running[name] = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env)
        globals().setdefault("running_pre", {})[name] = pre
        print(time.strftime("%H:%M:%S"), "START", name, flush=True)
        time.sleep(8)
        continue
    time.sleep(15)
print("ALL_DONE", flush=True)
