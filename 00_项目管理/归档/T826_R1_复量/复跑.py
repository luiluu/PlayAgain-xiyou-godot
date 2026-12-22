#!/usr/bin/env python3
"""同一合成队伍存档、同一战斗种子，复跑 T826 的两个基准与 R1。"""

import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[3]
PROJECT = Path("03_再刷重制_Godot/01_Godot工程")
ENV = ROOT / PROJECT.parent / "07_开发环境"
SCENE = "tests/virtual_player/t826_r1_recheck"
OLD = ("aa4bc9a87", "038ed7db6")


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def old_project(rev, tmp):
    dest = tmp / rev
    subprocess.run(["cp", "-cR", str(ROOT / PROJECT), str(dest)], check=True)
    paths = git("diff", "--name-only", "-z", rev, "--", str(PROJECT)).decode().split("\0")
    for path in filter(None, paths):
        relative = Path(path).relative_to(PROJECT)
        if relative.as_posix().startswith(SCENE):
            continue
        out = dest / relative
        blob = subprocess.run(["git", "-C", str(ROOT), "show", f"{rev}:{path}"], capture_output=True)
        if blob.returncode == 0:
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_bytes(blob.stdout)
        elif out.is_file() or out.is_symlink():
            out.unlink()

    # 旧版没有拆账开关，基准只跑原生配置。保留配装、执行、计量代码。
    script = dest / (SCENE + ".gd")
    src = script.read_text()
    start = src.index("func _apply_mode_patch(")
    stop = src.index("## 固定施招优先级", start)
    script.write_text(src[:start] + (
        "func _apply_mode_patch(_cfg: Dictionary) -> Dictionary:\n\treturn {}\n\n"
        "func _restore_mode_patch(_restore: Dictionary) -> void:\n\tpass\n\n"
    ) + src[stop:])
    return dest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True, help="复量结果目录")
    parser.add_argument("--fixture", type=Path, required=True, help="合成存档夹具的路径")
    parser.add_argument("refs", nargs="*", default=["r1", *OLD], choices=["r1", "now", *OLD],
                        help="r1＝当前工作树全部拆账组；now＝当前工作树只跑现行规则")
    parser.add_argument("--seeds", default="1-10", help="种子范围，如 1-20")
    args = parser.parse_args()
    out = args.out.resolve()
    fixture = args.fixture.resolve()
    out.mkdir(parents=True, exist_ok=True)
    fixture.parent.mkdir(parents=True, exist_ok=True)
    for ref in args.refs:
        if ref not in ("r1", "now") and not fixture.is_file():
            parser.error("先运行 r1 生成共用夹具")
        with tempfile.TemporaryDirectory(prefix="t826-replay-") as work:
            tmp = Path(work)
            project = ROOT / PROJECT if ref in ("r1", "now") else old_project(ref, tmp)
            home = tmp / "home"
            home.mkdir()
            options = [] if ref == "r1" else ["--final"] if ref == "now" else [f"--reference={ref}"]
            command = [
                sys.executable, str(ENV / "占槽.py"), "--label", f"T826 {ref}", "--",
                "perl", "-e", "alarm 3300; exec @ARGV", str(ENV / "godot"),
                "--headless", "--audio-driver", "Dummy", "--path", str(project),
                "-s", "res://tests/test_main_loop.gd", f"res://{SCENE}.tscn", "--",
                f"--fixture={fixture}", f"--out={out / (ref + '_results.json')}",
                f"--log={out / (ref + '_boss.jsonl')}", f"--seeds={args.seeds}", *options,
            ]
            subprocess.run(command, cwd=ROOT, check=True, env=dict(os.environ, HOME=str(home)))


if __name__ == "__main__":
    main()
