#!/usr/bin/env python3
"""【小A·T550】全 158 角色 × 6 层段 × 3 种子宝珠矩阵分片运行与合并脚本。

约束：
- 同时最多 2 个 Godot 进程（--workers <= 2）
- 每片 timeout 300 秒（单人仍超时自动二分拆层段，每批仍严格 timeout 300 秒）
- 一律 --headless --audio-driver Dummy 与独立临时 HOME，不碰真实存档
- 逐片检查 VP_TEST_MODE|...|real=false|isolated=false 与退出码 0，合并为单一归档 JSON
"""

import argparse
import concurrent.futures
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
GODOT = ROOT / "03_再刷重制_Godot/07_开发环境/godot"
PROJECT = ROOT / "03_再刷重制_Godot/01_Godot工程"
BASE_LINE = PROJECT / "modes/xiyou/tianqi_data/base_line.json"
DEFAULT_OUT = ROOT / "00_项目管理/归档/交付截图/luiluu_t550/matrix_all_r1.json"


def load_all_actor_ids() -> list[int]:
    data = json.loads(BASE_LINE.read_text(encoding="utf-8"))
    ids = {int(k) for k in data.get("actors", {}).keys()}
    ids.update([181, 182])
    return sorted(ids)


ALL_SEGMENTS = ["seg1", "seg2", "seg3", "seg4", "seg5", "grad"]
# 实测 71 诸葛孔明、88 西西卡单人 6 层段超 300 秒，预拆成每批 2 层段（如仍超时继续二分至单层段）
SPLIT_SEGMENT_ACTORS = {71, 88}
# 多系高耗时角色单独成片，避免连带同片超时重跑
HEAVY_ACTORS = {71, 88, 94, 124, 149}


def build_shards(ids: list[int], shard_size: int = 10) -> list[list[int]]:
    # 176 屠苏（4 形态）与多系高耗时角色单独成片，避免单片接近 300s
    shards: list[list[int]] = []
    cur: list[int] = []
    weight = 0
    for aid in ids:
        if aid in HEAVY_ACTORS:
            if cur:
                shards.append(cur)
                cur = []
                weight = 0
            shards.append([aid])
            continue
        w = 4 if aid == 176 else 1
        if cur and weight + w > shard_size:
            shards.append(cur)
            cur = []
            weight = 0
        cur.append(aid)
        weight += w
    if cur:
        shards.append(cur)
    return shards


def merge_segment_rows(part_rows_list: list[list[dict]]) -> list[dict]:
    merged: dict[tuple[int, str], dict] = {}
    for rows in part_rows_list:
        for r in rows:
            key = (int(r["actor_id"]), str(r.get("form", "")))
            if key not in merged:
                merged[key] = {
                    "actor_id": r["actor_id"],
                    "form": r.get("form", ""),
                    "name": r["name"],
                    "role": r["role"],
                    "tier": r["tier"],
                    "weapon_slots_grad": r.get("weapon_slots_grad", 3),
                    "art_fallback": bool(r.get("art_fallback", False)),
                    "segments": {},
                }
            dst = merged[key]
            dst["art_fallback"] = bool(dst["art_fallback"]) or bool(r.get("art_fallback", False))
            for sk, sv in (r.get("segments") or {}).items():
                dst["segments"][sk] = sv
                if sk == "grad":
                    dst["weapon_slots_grad"] = r.get("weapon_slots_grad", dst["weapon_slots_grad"])
    out = []
    for key in sorted(merged.keys()):
        row = merged[key]
        ordered_segs = {sk: row["segments"][sk] for sk in ALL_SEGMENTS if sk in row["segments"]}
        row["segments"] = ordered_segs
        out.append(row)
    return out


def run_shard(idx: int, total: int, actor_ids: list[int], seeds: str, cache_dir: Path) -> dict:
    out_file = cache_dir / f"shard_{idx:02d}.json"
    if out_file.is_file():
        payload = json.loads(out_file.read_text(encoding="utf-8"))
        if payload.get("count", 0) >= len(actor_ids):
            print(f"[shard {idx:02d}/{total:02d}] CACHED actors={len(actor_ids)} rows={payload.get('count')}", flush=True)
            return {"idx": idx, "elapsed": 0.0, "payload": payload}
    rows_acc: list[dict] = []
    elapsed_acc = 0.0

    def _run_group(group: list[int], segs: list[str], tag: str) -> tuple[list[dict], float]:
        sub_out = cache_dir / f"sub_{idx:02d}_{tag}.json"
        if sub_out.is_file():
            pl = json.loads(sub_out.read_text(encoding="utf-8"))
            if pl.get("count", 0) >= len(group):
                return pl["rows"], 0.0
        home_dir = Path(tempfile.mkdtemp(prefix=f"t550_home_{idx}_{tag}_"))
        env = os.environ.copy()
        env["HOME"] = str(home_dir)
        actors_arg = ",".join(str(x) for x in group)
        cmd = [
            str(GODOT),
            "--headless",
            "--audio-driver",
            "Dummy",
            "--path",
            str(PROJECT),
            "-s",
            "res://tests/test_main_loop.gd",
            "res://tests/virtual_player/t550_orb_matrix_probe.tscn",
            "--",
            f"--actors={actors_arg}",
            f"--seeds={seeds}",
            f"--out={sub_out}",
        ]
        if len(segs) < len(ALL_SEGMENTS):
            cmd.append(f"--segments={','.join(segs)}")
        t0 = time.monotonic()
        try:
            proc = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=300)
        except subprocess.TimeoutExpired:
            if len(group) > 1:
                mid = len(group) // 2
                print(f"[shard {idx:02d}/{total:02d}] TIMEOUT on {group} -> split actors {group[:mid]} + {group[mid:]}", flush=True)
                r1, e1 = _run_group(group[:mid], segs, f"{tag}a")
                r2, e2 = _run_group(group[mid:], segs, f"{tag}b")
                return r1 + r2, e1 + e2
            if len(segs) > 1:
                mid = len(segs) // 2
                print(f"[shard {idx:02d}/{total:02d}] TIMEOUT on actor {group[0]} segs={segs} -> split segs {segs[:mid]} + {segs[mid:]}", flush=True)
                r1, e1 = _run_group(group, segs[:mid], f"{tag}_s1")
                r2, e2 = _run_group(group, segs[mid:], f"{tag}_s2")
                return merge_segment_rows([r1, r2]), e1 + e2
            raise
        finally:
            shutil.rmtree(home_dir, ignore_errors=True)
        dt = time.monotonic() - t0
        stdout = proc.stdout or ""
        stderr = proc.stderr or ""
        if proc.returncode != 0:
            raise RuntimeError(
                f"shard {idx}/{total} ({group}, segs={segs}) failed (rc={proc.returncode}, {dt:.1f}s)\nSTDOUT:\n{stdout[-1200:]}\nSTDERR:\n{stderr[-1200:]}"
            )
        if "VP_TEST_MODE|entry=t550_orb_matrix_probe|real=false|isolated=false" not in stdout:
            raise RuntimeError(f"shard {idx}/{total} ({group}) missing VP_TEST_MODE guard line:\n{stdout[:600]}")
        if "SCRIPT ERROR:" in stdout or "SCRIPT ERROR:" in stderr:
            raise RuntimeError(f"shard {idx}/{total} ({group}) emitted SCRIPT ERROR:\n{stdout[-1200:]}\n{stderr[-1200:]}")
        if not sub_out.is_file():
            raise RuntimeError(f"shard {idx}/{total} ({group}) did not produce {sub_out}")
        pl = json.loads(sub_out.read_text(encoding="utf-8"))
        return pl["rows"], dt

    if len(actor_ids) == 1 and actor_ids[0] in SPLIT_SEGMENT_ACTORS:
        parts = []
        for pi, seg_batch in enumerate([["seg1", "seg2"], ["seg3", "seg4"], ["seg5", "grad"]], start=1):
            pr, pe = _run_group(actor_ids, seg_batch, f"p{pi}")
            parts.append(pr)
            elapsed_acc += pe
        rows_acc = merge_segment_rows(parts)
    else:
        rows_acc, elapsed_acc = _run_group(actor_ids, ALL_SEGMENTS, "all")
    payload = {"actors_arg": ",".join(str(x) for x in actor_ids), "count": len(rows_acc), "rows": rows_acc}
    out_file.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
    print(f"[shard {idx:02d}/{total:02d}] OK actors={len(actor_ids)} rows={len(rows_acc)} elapsed={elapsed_acc:.1f}s", flush=True)
    return {"idx": idx, "elapsed": round(elapsed_acc, 2), "payload": payload}


def rebuild_summary(rows: list[dict]) -> dict:
    summary = {}
    for skey in ["seg1", "seg2", "seg3", "seg4", "seg5", "grad"]:
        pass_line_nc = 0
        pass_line_exp = 0
        pass_elem_amp = 0
        pass_attr_nc = 0
        over35_opt_nc = 0
        over35_opt_exp = 0
        over35_bench_nc = 0
        over35_bench_exp = 0
        fail_line_nc = []
        fail_line_exp = []
        fail_elem_amp = []
        fail_attr_nc = []
        for r in rows:
            if int(r["actor_id"]) == 176 and str(r.get("form", "")) != "arm":
                continue
            sr = r["segments"][skey]
            if sr["status_line_nc"] == "过线":
                pass_line_nc += 1
            elif sr["status_line_nc"] == "已开放但没有合格配法":
                fail_line_nc.append({"id": r["actor_id"], "name": r["name"], "role": r["role"], "med": sr["line_2g"]["nc_med"], "dom_eid": sr["dom_eid"], "dom_share": sr["dom_share"]})
            if sr["status_line_exp"] == "过线":
                pass_line_exp += 1
            elif sr["status_line_exp"] == "已开放但没有合格配法":
                fail_line_exp.append({"id": r["actor_id"], "name": r["name"], "role": r["role"], "med": sr["line_2g"]["exp_med"], "dom_eid": sr["dom_eid"], "dom_share": sr["dom_share"]})
            if sr["status_elem_amp"] == "过线":
                pass_elem_amp += 1
            elif sr["status_elem_amp"] == "已开放但没有合格配法":
                fail_elem_amp.append({"id": r["actor_id"], "name": r["name"], "role": r["role"], "med": sr["elem3"]["amp_med"], "dom_eid": sr["dom_eid"], "dom_share": sr["dom_share"]})
            if sr["status_attr_nc"] == "过线":
                pass_attr_nc += 1
            elif sr["status_attr_nc"] == "已开放但没有合格配法":
                fail_attr_nc.append({"id": r["actor_id"], "name": r["name"], "role": r["role"], "med": sr["attr3_nc"]["nc_med"], "dom_eid": sr["dom_eid"]})
            if float(sr["line_2g"]["nc_med"]) > 35.0:
                over35_opt_nc += 1
            if float(sr["line_2g"]["exp_med"]) > 35.0:
                over35_opt_exp += 1
            bench = sr.get("bench") or {}
            if bench:
                if float(bench["line_nc_med"]) > 35.0:
                    over35_bench_nc += 1
                if float(bench["line_exp_med"]) > 35.0:
                    over35_bench_exp += 1
        summary[skey] = {
            "pass_line_nc": pass_line_nc, "fail_line_nc_cnt": len(fail_line_nc),
            "pass_line_exp": pass_line_exp, "fail_line_exp_cnt": len(fail_line_exp),
            "pass_elem_amp": pass_elem_amp, "fail_elem_amp_cnt": len(fail_elem_amp),
            "pass_attr_nc": pass_attr_nc, "fail_attr_nc_cnt": len(fail_attr_nc),
            "over35_opt_nc": over35_opt_nc, "over35_opt_exp": over35_opt_exp,
            "over35_bench_nc": over35_bench_nc, "over35_bench_exp": over35_bench_exp,
            "fail_line_nc": fail_line_nc, "fail_line_exp": fail_line_exp,
            "fail_elem_amp": fail_elem_amp, "fail_attr_nc": fail_attr_nc,
        }
    return summary


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--workers", type=int, default=2)
    ap.add_argument("--shard-size", type=int, default=5)
    ap.add_argument("--seeds", default="1,2,3")
    ap.add_argument("--cache-dir", default="")
    ap.add_argument("--out", default=str(DEFAULT_OUT))
    args = ap.parse_args()

    workers = max(1, min(2, args.workers))
    ids = load_all_actor_ids()
    shards = build_shards(ids, args.shard_size)
    print(f"T550 matrix run: {len(ids)} actors, {len(shards)} shards, max_workers={workers}, seeds={args.seeds}", flush=True)

    t0 = time.monotonic()
    cleanup_cache = False
    if args.cache_dir:
        cache_dir = Path(args.cache_dir)
        cache_dir.mkdir(parents=True, exist_ok=True)
    else:
        cache_dir = Path(tempfile.mkdtemp(prefix="t550_matrix_"))
        cleanup_cache = True
    try:
        results = []
        with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as ex:
            futs = [
                ex.submit(run_shard, i + 1, len(shards), sh, args.seeds, cache_dir)
                for i, sh in enumerate(shards)
            ]
            for fut in concurrent.futures.as_completed(futs):
                results.append(fut.result())
        results.sort(key=lambda x: x["idx"])
        all_rows = []
        for item in results:
            all_rows.extend(item["payload"]["rows"])
        all_rows.sort(key=lambda r: (int(r["actor_id"]), str(r.get("form", ""))))
        wall_sec = round(time.monotonic() - t0, 2)
        out_data = {
            "actors_arg": "all",
            "seeds": [int(x) for x in args.seeds.split(",")],
            "shards": len(shards),
            "workers": workers,
            "wall_sec": wall_sec,
            "count": len(all_rows),
            "summary": rebuild_summary(all_rows),
            "rows": all_rows,
        }
        out_path = Path(args.out)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(out_data, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"DONE: {len(all_rows)} rows written to {out_path} in {wall_sec:.1f}s", flush=True)
        print("GRAD_SUMMARY:", json.dumps({k: v for k, v in out_data["summary"]["grad"].items() if not isinstance(v, list)}, ensure_ascii=False))
    finally:
        if cleanup_cache:
            shutil.rmtree(cache_dir, ignore_errors=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
