#!/usr/bin/env python3
"""T984 / T890 全员重量汇总脚本（返修 1）：读取 A/B/C/D 四组输出，按作业清单逐格严格核对并产出 汇总.md 与 汇总.json。

核心约束（P1-5 / P2-2 / P2-3 / P3-1 / P3-2 / P3-3 / 派单第 6 条）：
1. 绝不放过任何数据缺口，全部点名并返回退出码 1：
   - 缺种子（覆盖 A 全员、炭治郎双呼、芙空、奈叶 2×2、T898、5777、B、C、D）
   - 缺预期角色（默认带全员名单，可经 --plan / --expect-actors 覆盖）
   - 重复作业 / 同实体同种子喂两遍
   - 单位写错（如把原始数写成等效万 250，落入异常低量级或与同档中位差 ≥100 倍）
   - 峰值全 0 或单行 peak <= 0
   - 整组缺失或整组空表（按作业清单或 --expect-groups 逐组核对）
   - 首领某一层/某一项整格缺失（按 difficulty + suite + floor 逐格核对）
   - 云端作业失败或成功但行数为 0
   - 中止场（aborted）、脚本报错（err）
   - D 组缺失 ratio 字段（绝不按 0 倍算没超线）
   - 带 --allow-pre-merge 放行参数或 pre_merge_missing 非空的结果（默认严格拒收、退出非 0）
2. 口径输出：
   - 组 A 同时输出原始数与「等效万」（÷4000），同时输出 T867/D148 三档区间（超 252～348 万、强 149～225 万、弱 75～125 万）
     与同档中位 0.65×～1.35× 两种离群判法；单独输出重点角色单列表（含 30 西凉女帝、104 天虎令、106 甘雨、吃生命 4 人、5777 3 人等）。
   - 组 B 按「难度＋专项＋楼层」分格供 T608 调怪直读；T594 代表人汇总剔除护盾专项，护盾专项单列。
   - 每个数旁边写误差（95% 半宽 1.96×SE；单种子标 None 并附参考离散）；同种子配对算配对比率与误差；
     自动列出「离线或离档在误差以内、判不准」的名单，并生成只给这些项补种子的 重量台子.py 命令。
"""
import argparse
import collections
import json
import math
import statistics
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

TIER_LABEL = {'super': '超强者', 'strong': '强者', 'weak': '弱者', '超强者': '超强者', '强者': '强者', '弱者': '弱者'}
TIER_NORM = {'super': 'super', 'strong': 'strong', 'weak': 'weak', '超强者': 'super', '强者': 'strong', '弱者': 'weak'}
EQUIV_WAN_DIV = 4000.0
OUTLIER_HI = 1.35
OUTLIER_LO = 0.65
# T867 / D148 三档等效万区间（原始数 ÷ 4000）
T867_BANDS_WAN = {
    'super': (252.0, 348.0),
    'strong': (149.0, 225.0),
    'weak': (75.0, 125.0),
}
UNIT_MIN_RAW_PEAK = 5000.0  # 正常炼狱原始单招峰值在数万～数百万量级，低于 5000 视为单位写错（如误写等效万）

# T983 清账重点单列角色（含 P3-1 补齐：30 西凉女帝、104 天虎令、106 甘雨、吃生命 4 人、5777 三人等）
SPOTLIGHT_ACTORS = {
    1: '狗逍遥', 30: '西凉女帝', 48: '莉娜', 49: '疾风丸', 58: '小青', 78: '酒剑仙', 89: '虎姐',
    93: '炭治郎', 97: '赤狐', 98: '金狐', 102: '碧霄', 104: '天虎令', 106: '甘雨', 107: '岩王爷(吃生命)',
    108: '奈叶', 117: '绯红蔷薇(5777)', 120: '希格雯(吃生命/护士长)', 127: '小铃兰(5777)', 128: '张楚岚(5777)',
    152: '徐凤年', 167: '渡鸦', 168: '米拉', 170: '镜流', 171: '伏黑甚尔', 174: '云裳',
    175: '谷雨(吃生命)', 176: '屠苏(吃生命)', 177: '璇', 181: '芙空', 182: '咩咩子', 183: '里德',
}


def parse_seeds(spec):
    if not spec:
        return []
    out = []
    for part in str(spec).split(','):
        part = part.strip()
        if not part:
            continue
        if '-' in part:
            lo, hi = part.split('-', 1)
            out.extend(range(int(lo), int(hi) + 1))
        else:
            out.append(int(part))
    return sorted(set(out))


def to_wan(v):
    if v is None:
        return None
    return round(float(v) / EQUIV_WAN_DIV, 2)


def median_or_none(vals):
    clean = [float(v) for v in vals if v is not None]
    if not clean:
        return None
    return round(statistics.median(clean), 3)


def err_half_95(vals):
    """样本均值的 95% 置信半宽（1.96 * s / sqrt(n)）；n < 2 返回 None。"""
    clean = [float(v) for v in vals if v is not None]
    n = len(clean)
    if n < 2:
        return None
    sd = statistics.stdev(clean)
    return round(1.96 * sd / math.sqrt(n), 3)


def fmt_val_err(val, err, unit=''):
    if val is None:
        return 'null'
    if err is None:
        return f'{val}{unit} (±单种子)'
    return f'{val}{unit} (±{err}{unit})'


def doc_row_count(doc):
    total = len(doc.get('rows', []) or [])
    for k in ('tanjiro_forms', 'fukong_t924', 'nanoha_2x2', 't898_mul_skills', 'realm_5777'):
        total += len(doc.get(k, []) or [])
    return total


def unwrap_inputs(paths):
    """展开本机单文件和云端量数 merged.json，返回 (docs, job_anomalies)。"""
    docs = []
    job_anomalies = []
    seen_job_keys = set()
    for raw_p in paths:
        p = Path(raw_p)
        if not p.is_file():
            job_anomalies.append({'kind': 'missing_file', 'source': str(p), 'detail': '输入文件不存在'})
            continue
        try:
            data = json.loads(p.read_text(encoding='utf-8'))
        except ValueError as e:
            job_anomalies.append({'kind': 'bad_json', 'source': str(p), 'detail': str(e)})
            continue
        if isinstance(data, dict) and 'jobs' in data and isinstance(data['jobs'], dict):
            batch_name = str(data.get('name', p.name))
            for jid, jinfo in sorted(data['jobs'].items()):
                jkey = (batch_name, str(jid))
                if jkey in seen_job_keys:
                    job_anomalies.append({'kind': 'duplicate_job', 'source': f'{p.name}:{jid}', 'detail': f'云端作业 {batch_name}:{jid} 被重复喂入'})
                seen_job_keys.add(jkey)
                if not jinfo.get('ok', False) or int(jinfo.get('errors', 0)) > 0 or int(jinfo.get('rc', 0)) != 0:
                    job_anomalies.append({
                        'kind': 'failed_job',
                        'source': f'{p.name}:{jid}',
                        'seed': jinfo.get('seed'),
                        'rc': jinfo.get('rc'),
                        'errors': jinfo.get('errors', 0),
                        'detail': f"云端作业 {jid} 失败(ok={jinfo.get('ok')}, rc={jinfo.get('rc')}, errors={jinfo.get('errors')})",
                    })
                res = jinfo.get('result', {})
                if not res:
                    if jinfo.get('ok', False):
                        job_anomalies.append({'kind': 'empty_job', 'source': f'{p.name}:{jid}', 'seed': jinfo.get('seed'), 'detail': f'作业 {jid} 结果为空'})
                    continue
                job_rows = 0
                for fname, doc in res.items():
                    if isinstance(doc, dict):
                        job_rows += doc_row_count(doc)
                        docs.append((f'{p.name}:{jid}/{fname}', doc))
                if jinfo.get('ok', False) and job_rows == 0:
                    job_anomalies.append({'kind': 'empty_job', 'source': f'{p.name}:{jid}', 'seed': jinfo.get('seed'), 'detail': f'云端作业 {jid} 成功但行数为 0'})
        elif isinstance(data, dict):
            if doc_row_count(data) == 0 and not data.get('err'):
                job_anomalies.append({'kind': 'empty_job', 'source': p.name, 'detail': f'输入文档 {p.name} 行数为 0'})
            docs.append((p.name, data))
        else:
            job_anomalies.append({'kind': 'bad_format', 'source': str(p), 'detail': '顶层不是 JSON 对象'})
    return docs, job_anomalies


def aggregate(
    docs,
    job_anomalies,
    expect_seeds,
    expect_actors=None,
    expect_groups=None,
    expect_a_subs=None,
    expect_b_cells=None,
    expect_c_suites=None,
    expect_d_suites=None,
    allow_pre_merge_preview=False,
):
    anomalies = {
        'failed_jobs': [x for x in job_anomalies if x.get('kind') not in ('empty_job', 'duplicate_job')],
        'empty_jobs': [x for x in job_anomalies if x.get('kind') == 'empty_job'],
        'duplicate_rows': [x for x in job_anomalies if x.get('kind') == 'duplicate_job'],
        'missing_groups': [],
        'missing_cells': [],
        'missing_seeds': [],
        'missing_actors': [],
        'aborted_rows': [],
        'error_rows': [],
        'zero_peak_rows': [],
        'unit_suspect_rows': [],
        'missing_ratio_rows': [],
        'preflight_missing': [],
        'pre_merge_allowed': [],
    }
    pf_seen = set()

    group_a_rows = []
    group_a_tanjiro = []
    group_a_fukong = []
    group_a_nanoha = []
    group_a_t898 = []
    group_a_realm5777 = []
    group_b_rows = []
    group_c_rows = []
    group_d_rows = []
    seen_groups = set()

    for src, doc in docs:
        grp = str(doc.get('group', '')).upper()
        if not grp and 'rows' in doc and 'tiers' in doc:
            grp = 'A'
        if grp:
            seen_groups.add(grp)
        pf = doc.get('preflight') if isinstance(doc.get('preflight'), dict) else {}
        if bool(pf.get('allow_pre_merge', False)):
            anomalies['pre_merge_allowed'].append({'group': grp, 'source': src, 'detail': '结果带 --allow-pre-merge 放行参数，不得作为正式汇总通过'})
        for m in doc.get('pre_merge_missing', []) or []:
            key = (grp, str(m))
            if key not in pf_seen:
                pf_seen.add(key)
                anomalies['preflight_missing'].append({'group': grp, 'code': str(m), 'source': src})
        if doc.get('err'):
            anomalies['error_rows'].append({'group': grp, 'source': src, 'id': 'doc', 'seed': doc.get('seed'), 'err': str(doc.get('err'))})

        rows = doc.get('rows', []) or []
        if grp == 'A':
            doc_seed = doc.get('seed')
            for r in rows:
                row = dict(r)
                if 'seed' not in row and doc_seed is not None:
                    row['seed'] = doc_seed
                row['_source'] = src
                group_a_rows.append(row)
            for r in doc.get('tanjiro_forms', []) or []:
                group_a_tanjiro.append(dict(r, _source=src))
            for r in doc.get('fukong_t924', []) or []:
                group_a_fukong.append(dict(r, _source=src))
            for r in doc.get('nanoha_2x2', []) or []:
                group_a_nanoha.append(dict(r, _source=src))
            for r in doc.get('t898_mul_skills', []) or []:
                group_a_t898.append(dict(r, _source=src))
            for r in doc.get('realm_5777', []) or []:
                group_a_realm5777.append(dict(r, _source=src))
        elif grp == 'B':
            for r in rows:
                group_b_rows.append(dict(r, _source=src))
        elif grp == 'C':
            for r in rows:
                group_c_rows.append(dict(r, _source=src))
        elif grp == 'D':
            for r in rows:
                group_d_rows.append(dict(r, _source=src))

    # 1. 检查整组缺失或整组空表
    group_counts = {
        'A': len(group_a_rows) + len(group_a_tanjiro) + len(group_a_fukong) + len(group_a_nanoha) + len(group_a_t898) + len(group_a_realm5777),
        'B': len(group_b_rows),
        'C': len(group_c_rows),
        'D': len(group_d_rows),
    }
    if expect_groups:
        for g in expect_groups:
            gu = str(g).upper()
            if gu not in seen_groups:
                anomalies['missing_groups'].append({'group': gu, 'detail': f'整组 {gu} 未提交'})
            elif group_counts.get(gu, 0) == 0:
                anomalies['missing_groups'].append({'group': gu, 'detail': f'组 {gu} 为空表（0 行）'})
            elif gu == 'A' and len(group_a_rows) == 0:
                anomalies['missing_groups'].append({'group': 'A', 'detail': '组 A 全员主表 rows 为空（0 行）'})

    # 检查组 A 专项子表缺失
    a_sub_map = {
        'tanjiro_forms': group_a_tanjiro,
        'fukong_t924': group_a_fukong,
        'nanoha_2x2': group_a_nanoha,
        't898_mul_skills': group_a_t898,
        'realm_5777': group_a_realm5777,
    }
    if expect_a_subs:
        for subk in expect_a_subs:
            if not a_sub_map.get(subk):
                anomalies['missing_cells'].append({'group': 'A', 'cell': subk, 'detail': f'组 A 子表 {subk} 缺失或为空'})

    # 2. 扫描所有子表的中止场、脚本报错与重复行（同一实体同种子喂两遍）
    def scan_rows(grp, rows, id_fn):
        contaminated = set()
        seen_pair = {}
        for r in rows:
            rid = id_fn(r)
            sd = r.get('seed')
            pair = (rid, sd)
            if pair in seen_pair:
                anomalies['duplicate_rows'].append({
                    'kind': 'duplicate_row', 'group': grp, 'id': rid, 'seed': sd,
                    'first_source': seen_pair[pair], 'second_source': r.get('_source', ''),
                    'detail': f'组 {grp} {rid} 种子 {sd} 重复喂入（{seen_pair[pair]} 与 {r.get("_source", "")}）',
                })
                contaminated.add(rid)
            else:
                seen_pair[pair] = r.get('_source', '')
            ab = r.get('aborted', '')
            if ab not in ('', None, False):
                anomalies['aborted_rows'].append({'group': grp, 'id': rid, 'seed': sd, 'aborted': str(ab), 'source': r.get('_source', '')})
                contaminated.add(rid)
            err = r.get('err', '')
            if err not in ('', None, False):
                anomalies['error_rows'].append({'group': grp, 'id': rid, 'seed': sd, 'err': str(err), 'source': r.get('_source', '')})
                contaminated.add(rid)
        return contaminated

    contam_a = scan_rows('A', group_a_rows, lambda r: f"actor:{r.get('actor')}")
    scan_rows('A_tanjiro', group_a_tanjiro, lambda r: f"tanjiro:{r.get('branch')}")
    scan_rows('A_fukong', group_a_fukong, lambda r: f"actor:{r.get('actor')}:{r.get('form')}:{r.get('arm')}")
    scan_rows('A_nanoha', group_a_nanoha, lambda r: f"nanoha:{r.get('grow_mp')}/{r.get('grow_hp')}:ph{r.get('phoenix_pct')}")
    scan_rows('A_t898', group_a_t898, lambda r: f"t898:{r.get('actor', '')}:{r.get('skill')}")
    scan_rows('A_5777', group_a_realm5777, lambda r: f"realm5777:{r.get('actor')}")
    contam_b = scan_rows('B', group_b_rows, lambda r: f"{r.get('suite', 'rep')}|{r.get('diff', 'lianyu')}|{r.get('case')}@f{r.get('floor')}")
    scan_rows('C', group_c_rows, lambda r: f"{r.get('suite')}:{r.get('case', r.get('actor', ''))}")
    scan_rows('D', group_d_rows, lambda r: f"{r.get('suite')}:{r.get('key')}")

    # 3. 检查缺种子（全部子表逐实体核对）
    def check_seeds(grp, rows, key_fn, expected):
        if not expected:
            return
        by_key = collections.defaultdict(set)
        for r in rows:
            if r.get('seed') is not None:
                by_key[key_fn(r)].add(int(r['seed']))
        if not by_key:
            return
        exp_set = set(expected)
        for k in sorted(by_key):
            miss = sorted(exp_set - by_key[k])
            if miss:
                anomalies['missing_seeds'].append({'group': grp, 'id': k, 'got': sorted(by_key[k]), 'missing': miss})

    check_seeds('A', group_a_rows, lambda r: f"actor:{r.get('actor')}", expect_seeds.get('A', []))
    check_seeds('A_tanjiro', group_a_tanjiro, lambda r: f"tanjiro:{r.get('branch')}", expect_seeds.get('A', []))
    check_seeds('A_fukong', group_a_fukong, lambda r: f"actor:{r.get('actor')}:{r.get('form')}:{r.get('arm')}", expect_seeds.get('A', []))
    check_seeds('A_nanoha', group_a_nanoha, lambda r: f"nanoha:{r.get('grow_mp')}/{r.get('grow_hp')}:ph{r.get('phoenix_pct')}", expect_seeds.get('A', []))
    check_seeds('A_t898', group_a_t898, lambda r: f"t898:{r.get('actor', '')}:{r.get('skill')}", expect_seeds.get('A', []))
    check_seeds('A_5777', group_a_realm5777, lambda r: f"realm5777:{r.get('actor')}", expect_seeds.get('A', []))
    check_seeds('B', group_b_rows, lambda r: f"{r.get('suite', 'rep')}|{r.get('diff', 'lianyu')}|{r.get('case')}@f{r.get('floor')}", expect_seeds.get('B', []))
    check_seeds('C', group_c_rows, lambda r: f"{r.get('suite')}:{r.get('case', r.get('actor', ''))}", expect_seeds.get('C', []))
    check_seeds('D', group_d_rows, lambda r: f"{r.get('suite')}:{r.get('key')}", expect_seeds.get('D', []))

    # 4. 检查缺角色与 B/C/D 整格缺失
    seen_a_actors = {int(r['actor']) for r in group_a_rows if r.get('actor') is not None}
    if expect_actors:
        for aid in sorted(set(expect_actors) - seen_a_actors):
            anomalies['missing_actors'].append({'group': 'A', 'actor': aid})

    seen_b_cells = {f"{r.get('suite', 'rep')}|{r.get('diff', 'lianyu')}|{int(r.get('floor', 0) or 0)}" for r in group_b_rows}
    if expect_b_cells:
        for cell in expect_b_cells:
            if cell not in seen_b_cells:
                anomalies['missing_cells'].append({'group': 'B', 'cell': cell, 'detail': f'组 B 首领格 {cell} 整格缺失'})

    seen_c_suites = {str(r.get('suite', '')) for r in group_c_rows}
    if expect_c_suites:
        for cs in expect_c_suites:
            if cs not in seen_c_suites:
                anomalies['missing_cells'].append({'group': 'C', 'cell': cs, 'detail': f'组 C 子集 {cs} 整格缺失'})

    seen_d_suites = {str(r.get('suite', '')) for r in group_d_rows}
    if expect_d_suites:
        for ds in expect_d_suites:
            if ds not in seen_d_suites:
                anomalies['missing_cells'].append({'group': 'D', 'cell': ds, 'detail': f'组 D 子集 {ds} 整格缺失'})

    # 5. 检查 A 组全 0 峰值与单位疑似写错（例如写成等效万 250）
    for r in group_a_rows:
        pk = r.get('peak')
        if pk is None or float(pk) <= 0.0:
            anomalies['zero_peak_rows'].append({'group': 'A', 'id': f"actor:{r.get('actor')}", 'seed': r.get('seed'), 'peak': pk, 'source': r.get('_source', '')})
        elif float(pk) < UNIT_MIN_RAW_PEAK:
            anomalies['unit_suspect_rows'].append({
                'group': 'A', 'id': f"actor:{r.get('actor')}", 'seed': r.get('seed'), 'peak': pk,
                'source': r.get('_source', ''),
                'detail': f'原始峰值 {pk} < {int(UNIT_MIN_RAW_PEAK)}，疑似把原始数写成了等效万等错误单位',
            })

    # 6. 检查 D 组缺失倍率字段（绝不按 0 倍算没超线）
    for r in group_d_rows:
        if 'ratio' not in r or r.get('ratio') is None or not isinstance(r.get('ratio'), (int, float)):
            anomalies['missing_ratio_rows'].append({
                'group': 'D', 'id': f"{r.get('suite')}:{r.get('key')}", 'seed': r.get('seed'),
                'source': r.get('_source', ''), 'detail': 'D 组行缺失数值型 ratio 字段，禁止按 0 倍算没超线',
            })

    # 7. 组 A 汇总：每人逐种子、误差半宽、原始数＋等效万、三档中位、两种离群判法
    by_actor = collections.defaultdict(list)
    for r in group_a_rows:
        if r.get('actor') is not None:
            by_actor[int(r['actor'])].append(r)

    actors_summary = {}
    tier_peaks = collections.defaultdict(list)
    tier_atk_peaks = collections.defaultdict(list)
    for aid in sorted(by_actor):
        rs = sorted(by_actor[aid], key=lambda x: int(x.get('seed', 0) or 0))
        tier = TIER_NORM.get(str(rs[0].get('tier', 'weak')), 'weak')
        peaks = [float(r.get('peak', 0)) for r in rs]
        atk_peaks = [r.get('attack_peak') for r in rs if r.get('attack_peak') is not None]
        spd_vals = [r.get('attack_speed_pct') for r in rs if r.get('attack_speed_pct') is not None]
        ep_vals = [r.get('echo_phys_pct') for r in rs if r.get('echo_phys_pct') is not None]
        em_vals = [r.get('echo_magic_pct') for r in rs if r.get('echo_magic_pct') is not None]
        pwe_vals = [r.get('peak_with_echo') for r in rs if r.get('peak_with_echo') is not None]
        pk_med = median_or_none(peaks)
        pk_err = err_half_95(peaks)
        atk_med = median_or_none(atk_peaks)
        atk_err = err_half_95(atk_peaks)
        if pk_med is not None:
            tier_peaks[tier].append(pk_med)
        if atk_med is not None:
            tier_atk_peaks[tier].append(atk_med)
        actors_summary[str(aid)] = {
            'actor': aid,
            'tier': tier,
            'n_seeds': len(rs),
            'seeds': [r.get('seed') for r in rs],
            'peak_median': pk_med,
            'peak_err_95': pk_err,
            'peak_wan': to_wan(pk_med),
            'peak_wan_err_95': to_wan(pk_err),
            'peak_min': round(min(peaks), 2) if peaks else None,
            'peak_max': round(max(peaks), 2) if peaks else None,
            'peak_seeds': [round(v, 2) for v in peaks],
            'best_skill': int(rs[0].get('input_skill', rs[0].get('skill', 0)) or 0),
            'attack_peak_median': atk_med,
            'attack_peak_err_95': atk_err,
            'attack_peak_wan': to_wan(atk_med),
            'attack_speed_pct': median_or_none(spd_vals),
            'echo_phys_pct': median_or_none(ep_vals),
            'echo_magic_pct': median_or_none(em_vals),
            'peak_with_echo_median': median_or_none(pwe_vals),
            'peak_with_echo_wan': to_wan(median_or_none(pwe_vals)),
            'contaminated': f'actor:{aid}' in contam_a,
        }

    tier_medians = {}
    for t in ('super', 'strong', 'weak'):
        tmed = median_or_none(tier_peaks[t])
        terr = err_half_95(tier_peaks[t])
        lo_w, hi_w = T867_BANDS_WAN[t]
        tier_medians[t] = {
            'n': len(tier_peaks[t]),
            'peak_median': tmed,
            'peak_err_95': terr,
            'peak_wan': to_wan(tmed),
            'peak_wan_err_95': to_wan(terr),
            't867_band_wan': [lo_w, hi_w],
            'attack_peak_median': median_or_none(tier_atk_peaks[t]),
            'attack_peak_wan': to_wan(median_or_none(tier_atk_peaks[t])),
        }
    sup_m = tier_medians['super']['peak_median']
    wk_m = tier_medians['weak']['peak_median']
    super_to_weak = round(sup_m / wk_m, 3) if (sup_m and wk_m and wk_m > 0) else None

    # 补充跨同档中位 100 倍单位错查（防有超高/超低单位混入）
    for aid_s, info in actors_summary.items():
        tmed = tier_medians.get(info['tier'], {}).get('peak_median')
        if tmed and tmed >= UNIT_MIN_RAW_PEAK and info['peak_median'] is not None and info['peak_median'] > 0:
            if tmed / info['peak_median'] >= 100.0 or info['peak_median'] / tmed >= 100.0:
                if not any(x['id'] == f"actor:{info['actor']}" for x in anomalies['unit_suspect_rows']):
                    anomalies['unit_suspect_rows'].append({
                        'group': 'A', 'id': f"actor:{info['actor']}", 'seed': info['seeds'], 'peak': info['peak_median'],
                        'detail': f"峰值 {info['peak_median']} 与同档中位 {tmed} 相差 ≥100 倍，疑似单位错误",
                    })

    # 两种离群判法都出（P3-3）+ 边界模糊名单（派单第 6 条）
    outliers_relative = []
    outliers_band = []
    borderline_a = []
    for aid_s, info in actors_summary.items():
        t = info['tier']
        tmed = tier_medians.get(t, {}).get('peak_median')
        pk = info['peak_median']
        pk_wan = info['peak_wan']
        pk_err = info['peak_err_95']
        wan_err = info['peak_wan_err_95']
        lo_w, hi_w = T867_BANDS_WAN[t]
        if tmed and tmed > 0 and pk is not None:
            ratio = round(pk / tmed, 3)
            info['ratio_to_tier'] = ratio
            if ratio > OUTLIER_HI or ratio < OUTLIER_LO:
                outliers_relative.append({
                    'actor': info['actor'], 'tier': t, 'peak_median': pk, 'peak_wan': pk_wan,
                    'peak_wan_err_95': wan_err, 'tier_median': tmed, 'tier_median_wan': to_wan(tmed),
                    'ratio': ratio, 'side': 'high' if ratio > OUTLIER_HI else 'low',
                    'peak_seeds': info['peak_seeds'], 'contaminated': info['contaminated'],
                })
        if pk_wan is not None:
            in_band = lo_w <= pk_wan <= hi_w
            info['t867_band_status'] = 'in' if in_band else ('high' if pk_wan > hi_w else 'low')
            if not in_band:
                outliers_band.append({
                    'actor': info['actor'], 'tier': t, 'peak_median': pk, 'peak_wan': pk_wan,
                    'peak_wan_err_95': wan_err, 'band_wan': [lo_w, hi_w],
                    'side': 'high' if pk_wan > hi_w else 'low',
                    'peak_seeds': info['peak_seeds'], 'contaminated': info['contaminated'],
                })
            # 判不准：离 T867 区间边沿或离 0.65/1.35 中位线的距离 <= 误差半宽（单种子按 T867 先验离散 10.2% 估）
            eff_wan_err = wan_err if wan_err is not None else round(pk_wan * 0.102, 2)
            dist_band = min(abs(pk_wan - lo_w), abs(pk_wan - hi_w))
            near_band = dist_band <= eff_wan_err
            near_rel = False
            dist_rel_wan = None
            if tmed and tmed > 0:
                tmed_w = tmed / EQUIV_WAN_DIV
                dist_rel_wan = min(abs(pk_wan - tmed_w * OUTLIER_LO), abs(pk_wan - tmed_w * OUTLIER_HI))
                near_rel = dist_rel_wan <= eff_wan_err
            if near_band or near_rel:
                borderline_a.append({
                    'actor': info['actor'], 'tier': t, 'n_seeds': info['n_seeds'],
                    'peak_wan': pk_wan, 'err_wan': eff_wan_err, 'err_is_prior': wan_err is None,
                    'dist_band_wan': round(dist_band, 2),
                    'dist_rel_wan': round(dist_rel_wan, 2) if dist_rel_wan is not None else None,
                    'reason': '离档界在误差内' if near_band else '离0.65/1.35线在误差内',
                })
    outliers_relative.sort(key=lambda x: -x['ratio'])
    outliers_band.sort(key=lambda x: -x['peak_wan'])
    borderline_a.sort(key=lambda x: x['actor'])

    # 单列重点角色表（P3-1）
    spotlight_rows = []
    for aid, label in sorted(SPOTLIGHT_ACTORS.items()):
        info = actors_summary.get(str(aid))
        spotlight_rows.append({
            'actor': aid, 'name': label, 'present': info is not None,
            'tier': info['tier'] if info else None,
            'peak_median': info['peak_median'] if info else None,
            'peak_wan': info['peak_wan'] if info else None,
            'peak_wan_err_95': info['peak_wan_err_95'] if info else None,
            'attack_peak_wan': info['attack_peak_wan'] if info else None,
            'attack_speed_pct': info['attack_speed_pct'] if info else None,
            't867_band_status': info.get('t867_band_status') if info else None,
            'ratio_to_tier': info.get('ratio_to_tier') if info else None,
        })

    # 8. 组 B 汇总：按 难度＋专项＋楼层 分格（P2-2），T594 代表人与护盾专项彻底分开（P2-3）
    boss_rep_by_actor = collections.defaultdict(list)
    boss_by_cell = collections.defaultdict(list)
    shield_rows = []
    nanoha_boss_rows = []
    t945_rows = []
    for r in group_b_rows:
        st = str(r.get('suite', 'rep'))
        df = str(r.get('diff', 'lianyu'))
        fl = int(r.get('floor', 0) or 0)
        cell = f'{st}|{df}|{fl}'
        boss_by_cell[cell].append(r)
        if st == 'rep' and int(r.get('focus', 0) or 0) > 0:
            boss_rep_by_actor[int(r['focus'])].append(r)
        elif st == 'shield':
            shield_rows.append(r)
        elif st == 'nanoha2x2':
            nanoha_boss_rows.append(r)
        elif st == 't945':
            t945_rows.append(r)

    boss_cell_summary = {}
    for cell in sorted(boss_by_cell):
        rs = boss_by_cell[cell]
        st, df, fl_s = cell.split('|', 2)
        wins = sum(1 for r in rs if r.get('won'))
        t_vals = [r.get('turns') for r in rs if r.get('turns') is not None]
        td_vals = [r.get('team_dpt') for r in rs if r.get('team_dpt') is not None]
        fd_vals = [r.get('focus_dpt') for r in rs if int(r.get('focus', 0) or 0) > 0 and r.get('focus_dpt') is not None]
        boss_cell_summary[cell] = {
            'suite': st, 'diff': df, 'floor': int(fl_s), 'n': len(rs),
            'win_rate': round(wins / len(rs), 3) if rs else None,
            'turns_median': median_or_none(t_vals), 'turns_err_95': err_half_95(t_vals),
            'team_dpt_median': median_or_none(td_vals), 'team_dpt_err_95': err_half_95(td_vals),
            'focus_dpt_median': median_or_none(fd_vals), 'focus_dpt_err_95': err_half_95(fd_vals),
            'deaths_median': median_or_none([r.get('deaths') for r in rs]),
            'aborted_count': sum(1 for r in rs if r.get('aborted', '') not in ('', None, False)),
        }

    # 护盾专项单独汇总（P2-1 / P2-3）
    shield_by_key = collections.defaultdict(list)
    for r in shield_rows:
        shield_by_key[(int(r.get('focus', 0) or 0), int(r.get('floor', 0) or 0))].append(r)
    shield_special_summary = []
    for (aid, fl), rs in sorted(shield_by_key.items()):
        sh_turns = [r.get('shield_turns') for r in rs if r.get('shield_turns') is not None]
        tsh_turns = [r.get('self_team_shield_turns') for r in rs if r.get('self_team_shield_turns') is not None]
        turns_l = [r.get('turns') for r in rs if r.get('turns') is not None]
        src_keys = sorted({k for r in rs for k in (r.get('shield_sources') or {}).keys()})
        shield_special_summary.append({
            'actor': aid, 'floor': fl, 'n': len(rs),
            'turns_median': median_or_none(turns_l),
            'self_shield_turns_median': median_or_none(sh_turns),
            'self_team_shield_turns_median': median_or_none(tsh_turns),
            'max_self_shield_median': median_or_none([r.get('max_shield') for r in rs]),
            'shield_sources': src_keys,
        })

    # 9. 组 D 超线总账（旧口径判线 + 新白板倍率双列 + 配对误差 + 边界模糊名单）
    by_gear = collections.defaultdict(list)
    for r in group_d_rows:
        by_gear[(str(r.get('suite', '')), str(r.get('key', '')))].append(r)

    over_line_ledger = []
    borderline_d = []
    for (st, key), rs in sorted(by_gear.items()):
        ratios = [float(r['ratio']) for r in rs if isinstance(r.get('ratio'), (int, float))]
        plain_ratios = [float(r['plain_ratio']) for r in rs if isinstance(r.get('plain_ratio'), (int, float))]
        cap_line = float(rs[0].get('cap_line', 1.15))
        rmed = median_or_none(ratios)
        rerr = err_half_95(ratios)
        pmed = median_or_none(plain_ratios)
        over = rmed is not None and rmed > cap_line
        over_line_ledger.append({
            'suite': st, 'key': key, 'denom_mode': rs[0].get('denom_mode', 'unknown'),
            'n_seeds': len(rs), 'seeds': [r.get('seed') for r in rs],
            'ratio_median': rmed, 'ratio_err_95': rerr,
            'ratio_seeds': [round(x, 3) for x in ratios],
            'plain_ratio_median': pmed,
            'cap_line': cap_line, 'over_line': over,
            'suggest_mult': round(cap_line / rmed, 3) if (over and rmed and rmed > 0) else 1.0,
            'contaminated': any(r.get('aborted', '') not in ('', None, False) or r.get('err', '') not in ('', None, False) for r in rs),
        })
        if rmed is not None:
            eff_err = rerr if rerr is not None else round(rmed * 0.09, 3)
            if abs(rmed - cap_line) <= eff_err:
                borderline_d.append({
                    'suite': st, 'key': key, 'n_seeds': len(rs),
                    'ratio_median': rmed, 'cap_line': cap_line,
                    'err': eff_err, 'err_is_prior': rerr is None,
                    'dist': round(abs(rmed - cap_line), 3),
                })
    over_line_ledger.sort(key=lambda x: -(x['ratio_median'] or 0.0))

    # 10. 组 C 配对汇总（同种子配对误差）
    by_c = collections.defaultdict(list)
    for r in group_c_rows:
        by_c[(str(r.get('suite', '')), str(r.get('case', r.get('actor', ''))))].append(r)
    group_c_summary = []
    for (st, ck), rs in sorted(by_c.items()):
        ratios = [float(r['ratio']) for r in rs if isinstance(r.get('ratio'), (int, float))]
        group_c_summary.append({
            'suite': st, 'case': ck, 'n_seeds': len(rs),
            'ratio_median': median_or_none(ratios), 'ratio_err_95': err_half_95(ratios),
            'ratio_seeds': [round(x, 3) for x in ratios],
            'contaminated': any(r.get('aborted', '') not in ('', None, False) or r.get('err', '') not in ('', None, False) for r in rs),
        })

    # 11. 补种子命令（只给离线或离档在误差内判不准的项补种子）
    refill_commands = []
    if borderline_a:
        a_ids = ','.join(str(x['actor']) for x in borderline_a)
        max_sd_a = max((int(s) for r in group_a_rows if r.get('seed') is not None for s in [r['seed']]), default=10)
        refill_commands.append(
            f'python3 03_再刷重制_Godot/07_开发环境/重量台子.py A --cloud --name t890-a-refill --sub roster --actors {a_ids} --seeds {max_sd_a + 1}-{max_sd_a + 20} --shards 12'
        )
    if borderline_d:
        d_suites = ','.join(sorted({x['suite'] for x in borderline_d}))
        d_keys = ','.join(sorted({x['key'].replace('_1foe', '').replace('_3foe', '') for x in borderline_d}))
        max_sd_d = max((int(r['seed']) for r in group_d_rows if r.get('seed') is not None), default=3)
        refill_commands.append(
            f'python3 03_再刷重制_Godot/07_开发环境/重量台子.py D --cloud --name t890-d-refill --suite {d_suites} --only {d_keys} --seeds {max_sd_d + 1}-{max_sd_d + 10} --shards 8'
        )

    # 12. 给 T594（六维打分，仅代表人 rep，不含护盾专项）和 T608（调怪，按难度＋专项＋楼层分格）直读字段
    for_t594 = {}
    all_aids = sorted(set(by_actor.keys()) | set(boss_rep_by_actor.keys()))
    for aid in all_aids:
        a_info = actors_summary.get(str(aid), {})
        b_rs = boss_rep_by_actor.get(aid, [])
        for_t594[str(aid)] = {
            'actor': aid,
            'tier': a_info.get('tier'),
            'peak_median': a_info.get('peak_median'),
            'peak_err_95': a_info.get('peak_err_95'),
            'peak_wan': a_info.get('peak_wan'),
            'peak_wan_err_95': a_info.get('peak_wan_err_95'),
            'peak_seeds': a_info.get('peak_seeds', []),
            'best_skill': a_info.get('best_skill'),
            'attack_peak_median': a_info.get('attack_peak_median'),
            'attack_peak_wan': a_info.get('attack_peak_wan'),
            'attack_speed_pct': a_info.get('attack_speed_pct'),
            'echo_phys_pct': a_info.get('echo_phys_pct'),
            'echo_magic_pct': a_info.get('echo_magic_pct'),
            'peak_with_echo_median': a_info.get('peak_with_echo_median'),
            'peak_with_echo_wan': a_info.get('peak_with_echo_wan'),
            'boss_dpt_median': median_or_none([r.get('focus_dpt') for r in b_rs]),
            'boss_dpt_err_95': err_half_95([r.get('focus_dpt') for r in b_rs]),
            'boss_win_rate': round(sum(1 for r in b_rs if r.get('won')) / len(b_rs), 3) if b_rs else None,
            'heal_per_turn_median': median_or_none([r.get('heal_per_turn') for r in b_rs]),
            'lifesteal_per_turn_median': median_or_none([r.get('lifesteal_per_turn') for r in b_rs]),
            'self_shield_turns_median': median_or_none([r.get('shield_turns') for r in b_rs]),
            'max_shield_median': median_or_none([r.get('max_shield') for r in b_rs]),
            'contaminated': bool(a_info.get('contaminated', False)) or any(f"rep|{r.get('diff', 'lianyu')}|{r.get('case')}@f{r.get('floor')}" in contam_b for r in b_rs),
        }

    for_t608 = {
        'tier_medians': tier_medians,
        'super_to_weak_ratio': super_to_weak,
        'boss_by_cell': boss_cell_summary,
        't945_count': len(t945_rows),
        'pre_merge_missing': [x['code'] for x in anomalies['preflight_missing']],
    }

    blocking_keys = [
        'failed_jobs', 'empty_jobs', 'duplicate_rows', 'missing_groups', 'missing_cells',
        'missing_seeds', 'missing_actors', 'aborted_rows', 'error_rows',
        'zero_peak_rows', 'unit_suspect_rows', 'missing_ratio_rows',
    ]
    if not allow_pre_merge_preview:
        blocking_keys += ['preflight_missing', 'pre_merge_allowed']
    has_defect = any(bool(anomalies[k]) for k in blocking_keys)

    return {
        'ok': not has_defect,
        'has_preflight_missing': bool(anomalies['preflight_missing']) or bool(anomalies['pre_merge_allowed']),
        'counts': {
            'group_a_rows': len(group_a_rows),
            'group_a_actors': len(actors_summary),
            'group_b_rows': len(group_b_rows),
            'group_c_rows': len(group_c_rows),
            'group_d_rows': len(group_d_rows),
        },
        'anomalies': anomalies,
        'tier_medians': tier_medians,
        'super_to_weak_ratio': super_to_weak,
        'outliers': outliers_relative,
        'outliers_relative': outliers_relative,
        'outliers_band': outliers_band,
        'spotlight_actors': spotlight_rows,
        'over_line_ledger': over_line_ledger,
        'tanjiro_forms': group_a_tanjiro,
        'fukong_t924': group_a_fukong,
        'nanoha_2x2': group_a_nanoha,
        'nanoha_2x2_boss': nanoha_boss_rows,
        't898_mul_skills': group_a_t898,
        'realm_5777': group_a_realm5777,
        'shield_special': shield_special_summary,
        'group_c_summary': group_c_summary,
        'group_c_rows': group_c_rows,
        'borderline_need_more_seeds': {'group_a': borderline_a, 'group_d': borderline_d},
        'refill_commands': refill_commands,
        'for_t594_six_dim': for_t594,
        'for_t608_foe_tune': for_t608,
    }


def render_md(s):
    lines = ['# T984 / T890 全员重量汇总报告', '']
    an = s['anomalies']
    status = '通过（全部作业格齐全、无缺种子、无重复、无单位异常、无中止/报错、无放行降级）' if s['ok'] else '发现数据缺陷（已逐条点名并退出非 0，未做任何默默剔除）'
    lines.append(f"- **完整度判定**：{status}")
    lines.append(f"- **样本计数**：组A {s['counts']['group_a_rows']} 条（{s['counts']['group_a_actors']} 人）｜组B {s['counts']['group_b_rows']} 条｜组C {s['counts']['group_c_rows']} 条｜组D {s['counts']['group_d_rows']} 条")
    lines.append('')

    lines.append('## 一、数据缺陷与异常点名清单（禁止默默剔除）')
    lines.append('')
    any_issue = False
    for label, key in [
        ('失败作业', 'failed_jobs'), ('空行作业', 'empty_jobs'), ('重复作业/重复行', 'duplicate_rows'),
        ('整组缺失/空表', 'missing_groups'), ('整格缺失', 'missing_cells'), ('缺种子', 'missing_seeds'),
        ('缺角色', 'missing_actors'), ('中止场', 'aborted_rows'), ('脚本报错', 'error_rows'),
        ('零峰值', 'zero_peak_rows'), ('单位疑似错误', 'unit_suspect_rows'), ('缺倍率字段', 'missing_ratio_rows'),
        ('带放行参数', 'pre_merge_allowed'), ('前置字段缺失', 'preflight_missing'),
    ]:
        for item in an[key]:
            any_issue = True
            lines.append(f"- **[{label}]** `{json.dumps(item, ensure_ascii=False)}`")
    if not any_issue:
        lines.append('- 无任何缺陷。')
    lines.append('')

    lines.append('## 二、三档中位（组 A，同时列原始数与等效万 ÷4000 及 T867 区间）')
    lines.append('')
    lines.append('| 档位 | 人数 | 单招峰值中位(原始) | 等效万(÷4000) | T867三档区间(万) | 主动普攻中位(等效万) |')
    lines.append('|---|---:|---:|---:|---|---:|')
    for t in ('super', 'strong', 'weak'):
        tm = s['tier_medians'][t]
        lo_w, hi_w = tm['t867_band_wan']
        lines.append(f"| {TIER_LABEL[t]} | {tm['n']} | {fmt_val_err(tm['peak_median'], tm['peak_err_95'])} | {fmt_val_err(tm['peak_wan'], tm['peak_wan_err_95'], '万')} | {lo_w:.0f}～{hi_w:.0f}万 | {tm['attack_peak_wan']}万 |")
    lines.append(f"\n- 超强者 ÷ 弱者中位比：`{s['super_to_weak_ratio']}`")
    lines.append('')

    lines.append('## 三、重点单列名单（P3-1）')
    lines.append('')
    lines.append('| ID | 角色 | 档位 | 等效万(±95%误差) | 普攻等效万 | 攻速% | T867区间判定 | 相对同档中位 |')
    lines.append('|---:|---|---|---:|---:|---:|---|---:|')
    for r in s['spotlight_actors']:
        if not r['present']:
            lines.append(f"| {r['actor']} | {r['name']} | — | 缺失 | — | — | — | — |")
        else:
            lines.append(f"| {r['actor']} | {r['name']} | {TIER_LABEL.get(r['tier'], r['tier'])} | {fmt_val_err(r['peak_wan'], r['peak_wan_err_95'], '万')} | {r['attack_peak_wan']}万 | {r['attack_speed_pct']} | {r['t867_band_status']} | {r['ratio_to_tier']}× |")
    lines.append('')

    lines.append('## 四、离群名单（两种判法都出：T867 三档区间 + 同档中位 0.65×～1.35×）')
    lines.append('')
    lines.append('### 4.1 按 T867 三档区间（超 252～348万 / 强 149～225万 / 弱 75～125万）')
    if not s['outliers_band']:
        lines.append('- 无越界角色。')
    else:
        lines.append('| 角色ID | 档位 | 等效万(±误差) | 区间(万) | 方向 | 原始中位 | 异常标记 |')
        lines.append('|---:|---|---:|---|---|---:|---|')
        for o in s['outliers_band']:
            lines.append(f"| {o['actor']} | {TIER_LABEL[o['tier']]} | {fmt_val_err(o['peak_wan'], o['peak_wan_err_95'], '万')} | {o['band_wan'][0]:.0f}～{o['band_wan'][1]:.0f} | {o['side']} | {o['peak_median']} | {'有缺陷' if o['contaminated'] else '正常'} |")
    lines.append('')
    lines.append('### 4.2 按同档中位相对线（>1.35× 或 <0.65×）')
    if not s['outliers_relative']:
        lines.append('- 无相对离群角色。')
    else:
        lines.append('| 角色ID | 档位 | 等效万(±误差) | 同档中位(万) | 倍数 | 方向 | 异常标记 |')
        lines.append('|---:|---|---:|---:|---:|---|---|')
        for o in s['outliers_relative']:
            lines.append(f"| {o['actor']} | {TIER_LABEL[o['tier']]} | {fmt_val_err(o['peak_wan'], o['peak_wan_err_95'], '万')} | {o['tier_median_wan']}万 | {o['ratio']}× | {o['side']} | {'有缺陷' if o['contaminated'] else '正常'} |")
    lines.append('')

    lines.append('## 五、首领实战分格汇总（组 B：按 难度＋专项＋楼层 分格，供 T608 调怪）')
    lines.append('')
    bc = s['for_t608_foe_tune']['boss_by_cell']
    if not bc:
        lines.append('- 暂无组 B 数据。')
    else:
        lines.append('| 专项 | 难度 | 楼层 | 场次 | 胜率 | 回合中位(±误差) | 全队DPT中位(±误差) | 单人DPT中位(±误差) | 阵亡中位 | 中止 |')
        lines.append('|---|---|---:|---:|---:|---:|---:|---:|---:|---:|')
        for cell, info in bc.items():
            lines.append(f"| {info['suite']} | {info['diff']} | {info['floor']} | {info['n']} | {info['win_rate']} | {fmt_val_err(info['turns_median'], info['turns_err_95'])} | {fmt_val_err(info['team_dpt_median'], info['team_dpt_err_95'])} | {fmt_val_err(info['focus_dpt_median'], info['focus_dpt_err_95'])} | {info['deaths_median']} | {info['aborted_count']} |")
    lines.append('')

    if s['shield_special']:
        lines.append('### 5.1 屠苏／璇 13 级护盾专项（独立列出，不混入 T594 代表人）')
        lines.append('')
        lines.append('| 角色ID | 楼层 | 场次 | 回合中位 | 自己盾回合中位 | 全队自己盾回合中位 | 自己盾峰值中位 | 护盾来源 |')
        lines.append('|---:|---:|---:|---:|---:|---:|---:|---|')
        for r in s['shield_special']:
            lines.append(f"| {r['actor']} | {r['floor']} | {r['n']} | {r['turns_median']} | {r['self_shield_turns_median']} | {r['self_team_shield_turns_median']} | {r['max_self_shield_median']} | `{','.join(r['shield_sources'])}` |")
        lines.append('')

    lines.append('## 六、武器／装备／书特效超线总账（组 D，双分母输出，判超线与压回仅按旧口径）')
    lines.append('')
    if not s['over_line_ledger']:
        lines.append('- 暂无组 D 数据。')
    else:
        lines.append('| 子集 | 条目 | 分母口径 | 种子 | 旧口径倍率(±误差) | 白板倍率 | 线 | 超线 | 建议压回 | 逐种子旧口径 |')
        lines.append('|---|---|---|---:|---:|---:|---:|---|---:|---|')
        for r in s['over_line_ledger']:
            lines.append(f"| {r['suite']} | `{r['key']}` | {r['denom_mode']} | {r['n_seeds']} | {fmt_val_err(r['ratio_median'], r['ratio_err_95'], '×')} | {r['plain_ratio_median']}× | {r['cap_line']}× | {'超线' if r['over_line'] else '正常'} | {r['suggest_mult']}× | `{r['ratio_seeds']}` |")
    lines.append('')

    lines.append('## 七、离线或离档在误差以内、判不准名单与补种子命令')
    lines.append('')
    ba = s['borderline_need_more_seeds']['group_a']
    bd = s['borderline_need_more_seeds']['group_d']
    if not ba and not bd:
        lines.append('- 当前无边界模糊项。')
    else:
        if ba:
            lines.append(f"- 组 A 判不准（{len(ba)} 人）：" + '、'.join(f"{x['actor']}({x['peak_wan']}±{x['err_wan']}万,{x['reason']})" for x in ba))
        if bd:
            lines.append(f"- 组 D 判不准（{len(bd)} 项）：" + '、'.join(f"{x['suite']}:{x['key']}({x['ratio_median']}±{x['err']}× vs {x['cap_line']}×)" for x in bd))
        lines.append('')
        lines.append('### 补种子命令（仅对上述边界模糊项补跑）')
        for cmd in s['refill_commands']:
            lines.append(f'- `{cmd}`')
    lines.append('')
    return '\n'.join(lines) + '\n'


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('files', nargs='+', help='组 A/B/C/D 的 JSON 或云端 merged.json')
    ap.add_argument('--plan', default='', help='由 重量台子.py plan --out-json 导出的作业核对清单')
    ap.add_argument('--expect-groups', default='', help='期望到齐的组（如 A,B,C,D；默认若无 --plan 仍按 A,B,C,D，或用 --groups-present 放宽）')
    ap.add_argument('--expect-seeds', default='', help='通用期望种子范围')
    ap.add_argument('--expect-a-seeds', default='')
    ap.add_argument('--expect-b-seeds', default='')
    ap.add_argument('--expect-c-seeds', default='')
    ap.add_argument('--expect-d-seeds', default='')
    ap.add_argument('--expect-actors', default='', help='期望组 A 角色 ID 逗号列表（默认从全员名单读取；传 none 跳过）')
    ap.add_argument('--expect-b-cells', default='', help='期望组 B 格（逗号分隔 suite|diff|floor；传 none 跳过）')
    ap.add_argument('--expect-c-suites', default='', help='期望组 C 子集（传 none 跳过）')
    ap.add_argument('--expect-d-suites', default='', help='期望组 D 子集（传 none 跳过）')
    ap.add_argument('--expect-a-subs', default='', help='期望组 A 专项子表（传 none 跳过）')
    ap.add_argument('--allow-pre-merge-preview', action='store_true', help='仅限基线排查预览：不把 pre_merge_allowed/preflight_missing 判为非 0')
    ap.add_argument('--out-md', default='')
    ap.add_argument('--out-json', default='')
    a = ap.parse_args(argv)

    manifest = {}
    if a.plan:
        manifest = json.loads(Path(a.plan).read_text(encoding='utf-8'))
    else:
        try:
            import 重量台子 as bench_mod
            manifest = bench_mod.build_manifest()
        except Exception:
            manifest = {}

    common = parse_seeds(a.expect_seeds)
    m_seeds = manifest.get('expected_seeds', {})
    expect_seeds = {
        'A': parse_seeds(a.expect_a_seeds) or common or (parse_seeds(m_seeds.get('A', '')) if a.plan else []),
        'B': parse_seeds(a.expect_b_seeds) or common or (parse_seeds(m_seeds.get('B', '')) if a.plan else []),
        'C': parse_seeds(a.expect_c_seeds) or common or (parse_seeds(m_seeds.get('C', '')) if a.plan else []),
        'D': parse_seeds(a.expect_d_seeds) or common or (parse_seeds(m_seeds.get('D', '')) if a.plan else []),
    }

    if a.expect_groups.lower() == 'none':
        expect_groups = []
    elif a.expect_groups:
        expect_groups = [x.strip().upper() for x in a.expect_groups.split(',') if x.strip()]
    else:
        expect_groups = manifest.get('expected_groups', ['A', 'B', 'C', 'D'])

    if a.expect_actors.lower() == 'none':
        expect_actors = None
    elif a.expect_actors:
        expect_actors = [int(x) for x in a.expect_actors.split(',') if x.strip()]
    else:
        expect_actors = manifest.get('expected_actors') or None

    def resolve_list(arg_val, m_key):
        if arg_val.lower() == 'none':
            return []
        if arg_val:
            return [x.strip() for x in arg_val.split(',') if x.strip()]
        return manifest.get(m_key, []) if (a.plan or not a.expect_groups) else []

    expect_a_subs = resolve_list(a.expect_a_subs, 'expected_a_subs')
    expect_b_cells = resolve_list(a.expect_b_cells, 'expected_b_cells')
    expect_c_suites = resolve_list(a.expect_c_suites, 'expected_c_suites')
    expect_d_suites = resolve_list(a.expect_d_suites, 'expected_d_suites')

    docs, job_anomalies = unwrap_inputs(a.files)
    summary = aggregate(
        docs, job_anomalies, expect_seeds,
        expect_actors=expect_actors,
        expect_groups=expect_groups,
        expect_a_subs=expect_a_subs,
        expect_b_cells=expect_b_cells,
        expect_c_suites=expect_c_suites,
        expect_d_suites=expect_d_suites,
        allow_pre_merge_preview=a.allow_pre_merge_preview,
    )
    md = render_md(summary)

    if a.out_md:
        Path(a.out_md).parent.mkdir(parents=True, exist_ok=True)
        Path(a.out_md).write_text(md, encoding='utf-8')
    if a.out_json:
        Path(a.out_json).parent.mkdir(parents=True, exist_ok=True)
        Path(a.out_json).write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding='utf-8')

    print(f"[重量汇总] ok={summary['ok']} a={summary['counts']['group_a_rows']} b={summary['counts']['group_b_rows']} c={summary['counts']['group_c_rows']} d={summary['counts']['group_d_rows']}")
    if not summary['ok']:
        an = summary['anomalies']
        counts_s = ' '.join(f'{k}={len(v)}' for k, v in an.items() if v)
        print(f'[重量汇总] 发现缺陷：{counts_s}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
