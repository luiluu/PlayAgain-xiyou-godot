"""起一次无头 Godot 取数：临时 HOME、占一个共用槽、带时限、不出声。"""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
ENV = ROOT / '07_开发环境'
PROJ = ROOT / '01_Godot工程'


def run(cfg, out, limit=1500, script='取数.gd'):
    out = Path(out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory() as home:
        inp = Path(home) / 'in.json'
        inp.write_text(json.dumps(cfg, ensure_ascii=False), encoding='utf-8')
        r = subprocess.run([sys.executable, str(ENV / '占槽.py'), '--label', 'T612', '--', 'perl', '-e', 'alarm shift; exec @ARGV', str(limit),
                            str(ENV / '当前Godot.app/Contents/MacOS/Godot'), '--headless', '--audio-driver', 'Dummy', '--path', str(PROJ),
                            '-s', str(HERE / script), '--', str(inp), str(out)],
                           env={**os.environ, 'HOME': home}, capture_output=True, text=True)
    log = r.stdout + r.stderr
    out.with_suffix('.log').write_text(log, encoding='utf-8')
    if not out.exists() or 'SCRIPT ERROR' in log or 'DUMP_OK' not in log:
        sys.exit('取数失败（日志 %s）：\n%s' % (out.with_suffix('.log'), log[-2500:]))
    return json.loads(out.read_text(encoding='utf-8'))
