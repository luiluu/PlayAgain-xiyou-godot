#!/usr/bin/env python3
"""T984 / T890 全员重量汇总脚本：读取 A/B/C/D 四组输出（本机 JSON 或云端 merged.json），输出汇总.md 与汇总.json。

特点：
1. 绝不默默剔除异常：任何缺种子、缺角色、带中止场（aborted）、带脚本报错（err/errors>0/ok=false）、或缺失 T977/T978/T718 前置字段，
   全部点名列进报告与 JSON 的 anomalies 清单，并返回退出码 1（仍完整写出 md/json 方便排查）。
2. 直接输出可供 T594（六维打分.py）和 T608（调怪表.py / 量基准.py）消费的结构化字段：
   - for_t594_six_dim
   - for_t608_foe_tune

用法：
  python3 03_再刷重制_Godot/07_开发环境/重量汇总.py \
    --expect-a-seeds 1-10 --expect-b-seeds 1-5 --expect-c-seeds 1-5 --expect-d-seeds 1-3 \
    --out-md 04_验证/本地结果/t984/汇总.md --out-json 04_验证/本地结果/t984/汇总.json \
    输入1.json 输入2.json ...
"""
import argparse
import collections
import json
import statistics
import sys
from pathlib import Path

TIER_LABEL = {'super': '超强者', 'strong': '强者', 'weak': '弱者', '超强者': '超强者', '强者': '强者', '弱者': '弱者'}
TIER_NORM = {'super': 'super', 'strong': 'strong', 'weak': 'weak', '超强者': 'super', '强者': 'strong', '弱者': 'weak'}
OUTLIER_HI = 1.35
OUTLIER_LO = 0.65

# T983 清账重点单列角色（吃生命/天虎令/甘雨/徐凤年/赤狐/护士长/疾风丸/渡鸦/甚尔/西凉女帝/碧霄/半步圣人等）
SPOTLIGHT_ACTORS = {
    1: '主角', 48: '莉娜', 49: '疾风丸', 78: '酒剑仙', 89: '虎姐', 93: '炭治郎',
    97: '赤狐', 98: '金狐', 102: '碧霄', 108: '奈叶', 117: '绯红蔷薇', 120: '希格雯',
    152: '北凉柿子', 155: '小铃兰', 158: '张楚岚', 167: '渡鸦', 168: '米拉',
    170: '镜流', 171: '伏黑甚尔', 174: '云裳', 176: '屠苏', 177: '璇', 181: '芙空', 182: '咩咩子', 183: '里德',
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


def median_or_none(vals):
    clean = [float(v) for v in vals if v is not None]
    if not clean:
        return None
    return round(statistics.median(clean), 2)


def unwrap_inputs(paths):
    """展开本机单文件和云端量数 merged.json，返回 (docs, job_anomalies)。"""
    docs = []
    job_anomalies = []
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
            # 云端量数.py 的 merged.json
            for jid, jinfo in sorted(data['jobs'].items()):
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
                for fname, doc in res.items():
                    if isinstance(doc, dict):
                        docs.append((f'{p.name}:{jid}/{fname}', doc))
        elif isinstance(data, dict):
            docs.append((p.name, data))
        else:
            job_anomalies.append({'kind': 'bad_format', 'source': str(p), 'detail': '顶层不是 JSON 对象'})
    return docs, job_anomalies


def aggregate(docs, job_anomalies, expect_seeds, expect_actors=None):
    anomalies = {
        'failed_jobs': list(job_anomalies),
        'missing_seeds': [],
        'missing_actors': [],
        'aborted_rows': [],
        'error_rows': [],
        'preflight_missing': [],
    }
    pf_seen = set()

    group_a_rows = []
    group_a_tanjiro = []
    group_a_fukong = []
    group_a_nanoha = []
    group_a_t898 = []
    group_b_rows = []
    group_c_rows = []
    group_d_rows = []

    for src, doc in docs:
        grp = str(doc.get('group', '')).upper()
        if not grp:
            # 兼容旧 t867/t687 峰值报告
            if 'rows' in doc and 'tiers' in doc:
                grp = 'A'
        for m in doc.get('pre_merge_missing', []) or []:
            key = (grp, str(m))
            if key not in pf_seen:
                pf_seen.add(key)
                anomalies['preflight_missing'].append({'group': grp, 'code': str(m), 'source': src})
        if doc.get('err'):
            anomalies['error_rows'].append({'group': grp, 'source': src, 'id': 'doc', 'seed': doc.get('seed'), 'err': str(doc.get('err'))})

        rows = doc.get('rows', [])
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
        elif grp == 'B':
            for r in rows:
                group_b_rows.append(dict(r, _source=src))
        elif grp == 'C':
            for r in rows:
                group_c_rows.append(dict(r, _source=src))
        elif grp == 'D':
            for r in rows:
                group_d_rows.append(dict(r, _source=src))

    # 1. 扫描所有行的中止场和脚本报错（绝不默默剔掉！）
    def scan_row_defects(grp, rows, id_fn):
        contaminated_keys = set()
        for r in rows:
            rid = id_fn(r)
            sd = r.get('seed')
            ab = r.get('aborted', '')
            if ab not in ('', None, False):
                anomalies['aborted_rows'].append({'group': grp, 'id': rid, 'seed': sd, 'aborted': str(ab), 'source': r.get('_source', '')})
                contaminated_keys.add(rid)
            err = r.get('err', '')
            if err not in ('', None, False):
                anomalies['error_rows'].append({'group': grp, 'id': rid, 'seed': sd, 'err': str(err), 'source': r.get('_source', '')})
                contaminated_keys.add(rid)
        return contaminated_keys

    contam_a = scan_row_defects('A', group_a_rows, lambda r: f"actor:{r.get('actor')}")
    scan_row_defects('A_fukong', group_a_fukong, lambda r: f"actor:{r.get('actor')}:{r.get('form')}:{r.get('arm')}")
    scan_row_defects('A_nanoha', group_a_nanoha, lambda r: f"nanoha:{r.get('grow_mp')}/{r.get('grow_hp')}:ph{r.get('phoenix_pct')}")
    contam_b = scan_row_defects('B', group_b_rows, lambda r: f"{r.get('case')}@f{r.get('floor')}")
    scan_row_defects('C', group_c_rows, lambda r: f"{r.get('suite')}:{r.get('case', r.get('actor', ''))}")
    scan_row_defects('D', group_d_rows, lambda r: f"{r.get('suite')}:{r.get('key')}")

    # 2. 检查缺种子（按组逐实体核对）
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
    check_seeds('A_fukong', group_a_fukong, lambda r: f"actor:{r.get('actor')}:{r.get('form')}:{r.get('arm')}", expect_seeds.get('A', []))
    check_seeds('B', group_b_rows, lambda r: f"{r.get('case')}@f{r.get('floor')}", expect_seeds.get('B', []))
    check_seeds('C', group_c_rows, lambda r: f"{r.get('suite')}:{r.get('case', r.get('actor', ''))}", expect_seeds.get('C', []))
    check_seeds('D', group_d_rows, lambda r: f"{r.get('suite')}:{r.get('key')}", expect_seeds.get('D', []))

    # 3. 检查缺角色
    seen_a_actors = {int(r['actor']) for r in group_a_rows if r.get('actor') is not None}
    if expect_actors:
        for aid in sorted(set(expect_actors) - seen_a_actors):
            anomalies['missing_actors'].append({'group': 'A', 'actor': aid})

    # 4. 组 A 汇总：每人逐种子、三档中位、超÷弱比、离群名单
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
        atk_med = median_or_none(atk_peaks)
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
            'peak_min': round(min(peaks), 2) if peaks else None,
            'peak_max': round(max(peaks), 2) if peaks else None,
            'peak_seeds': [round(v, 2) for v in peaks],
            'best_skill': int(rs[0].get('input_skill', rs[0].get('skill', 0)) or 0),
            'attack_peak_median': atk_med,
            'attack_speed_pct': median_or_none(spd_vals),  # 没合 T977 时为 None，绝不悄悄填 0
            'echo_phys_pct': median_or_none(ep_vals),      # 没合 T978 时为 None，绝不悄悄填 0
            'echo_magic_pct': median_or_none(em_vals),
            'peak_with_echo_median': median_or_none(pwe_vals),
            'contaminated': f'actor:{aid}' in contam_a,
        }

    tier_medians = {}
    for t in ('super', 'strong', 'weak'):
        tier_medians[t] = {
            'n': len(tier_peaks[t]),
            'peak_median': median_or_none(tier_peaks[t]),
            'attack_peak_median': median_or_none(tier_atk_peaks[t]),
        }
    sup_m = tier_medians['super']['peak_median']
    wk_m = tier_medians['weak']['peak_median']
    super_to_weak = round(sup_m / wk_m, 3) if (sup_m and wk_m and wk_m > 0) else None

    outliers = []
    for aid_s, info in actors_summary.items():
        tmed = tier_medians.get(info['tier'], {}).get('peak_median')
        if tmed and tmed > 0 and info['peak_median'] is not None:
            ratio = round(info['peak_median'] / tmed, 3)
            info['ratio_to_tier'] = ratio
            if ratio > OUTLIER_HI or ratio < OUTLIER_LO:
                outliers.append({
                    'actor': info['actor'],
                    'tier': info['tier'],
                    'peak_median': info['peak_median'],
                    'tier_median': tmed,
                    'ratio': ratio,
                    'side': 'high' if ratio > OUTLIER_HI else 'low',
                    'peak_seeds': info['peak_seeds'],
                    'contaminated': info['contaminated'],
                })
    outliers.sort(key=lambda x: -x['ratio'])

    # 5. 组 B 汇总（按角色＋按楼层，给 T594 生存/实战输出、T608 调怪基准）
    boss_by_actor = collections.defaultdict(list)
    boss_by_floor = collections.defaultdict(list)
    t945_rows = []
    for r in group_b_rows:
        fl = int(r.get('floor', 0) or 0)
        boss_by_floor[fl].append(r)
        if int(r.get('focus', 0) or 0) > 0:
            boss_by_actor[int(r['focus'])].append(r)
        if str(r.get('suite', '')) == 't945':
            t945_rows.append(r)

    boss_floor_summary = {}
    for fl in sorted(boss_by_floor):
        rs = boss_by_floor[fl]
        wins = sum(1 for r in rs if r.get('won'))
        boss_floor_summary[str(fl)] = {
            'n': len(rs),
            'win_rate': round(wins / len(rs), 3) if rs else None,
            'turns_median': median_or_none([r.get('turns') for r in rs]),
            'team_dpt_median': median_or_none([r.get('team_dpt') for r in rs]),
            'focus_dpt_median': median_or_none([r.get('focus_dpt') for r in rs if int(r.get('focus', 0) or 0) > 0]),
            'deaths_median': median_or_none([r.get('deaths') for r in rs]),
            'aborted_count': sum(1 for r in rs if r.get('aborted', '') not in ('', None, False)),
        }

    # 6. 组 D 超线总账（按 key 跨种子取中位）
    by_gear = collections.defaultdict(list)
    for r in group_d_rows:
        by_gear[(str(r.get('suite', '')), str(r.get('key', '')))].append(r)

    over_line_ledger = []
    for (st, key), rs in sorted(by_gear.items()):
        ratios = [float(r.get('ratio', 0.0)) for r in rs]
        cap_line = float(rs[0].get('cap_line', 1.15))
        rmed = median_or_none(ratios)
        over = rmed is not None and rmed > cap_line
        over_line_ledger.append({
            'suite': st,
            'key': key,
            'n_seeds': len(rs),
            'seeds': [r.get('seed') for r in rs],
            'ratio_median': rmed,
            'ratio_seeds': [round(x, 3) for x in ratios],
            'cap_line': cap_line,
            'over_line': over,
            'suggest_mult': round(cap_line / rmed, 3) if (over and rmed and rmed > 0) else 1.0,
            'contaminated': any(r.get('aborted', '') not in ('', None, False) or r.get('err', '') not in ('', None, False) for r in rs),
        })
    over_line_ledger.sort(key=lambda x: -(x['ratio_median'] or 0.0))

    # 7. 给 T594（六维打分）和 T608（调怪）直接消费的顶层字段
    for_t594 = {}
    all_aids = sorted(set(by_actor.keys()) | set(boss_by_actor.keys()))
    for aid in all_aids:
        a_info = actors_summary.get(str(aid), {})
        b_rs = boss_by_actor.get(aid, [])
        for_t594[str(aid)] = {
            'actor': aid,
            'tier': a_info.get('tier'),
            'peak_median': a_info.get('peak_median'),
            'peak_seeds': a_info.get('peak_seeds', []),
            'best_skill': a_info.get('best_skill'),
            'attack_peak_median': a_info.get('attack_peak_median'),
            'attack_speed_pct': a_info.get('attack_speed_pct'),
            'echo_phys_pct': a_info.get('echo_phys_pct'),
            'echo_magic_pct': a_info.get('echo_magic_pct'),
            'peak_with_echo_median': a_info.get('peak_with_echo_median'),
            'boss_dpt_median': median_or_none([r.get('focus_dpt') for r in b_rs]),
            'boss_win_rate': round(sum(1 for r in b_rs if r.get('won')) / len(b_rs), 3) if b_rs else None,
            'heal_per_turn_median': median_or_none([r.get('heal_per_turn') for r in b_rs]),
            'lifesteal_per_turn_median': median_or_none([r.get('lifesteal_per_turn') for r in b_rs]),
            'max_shield_median': median_or_none([r.get('max_shield') for r in b_rs]),
            'contaminated': bool(a_info.get('contaminated', False)) or any(f"{r.get('case')}@f{r.get('floor')}" in contam_b for r in b_rs),
        }

    for_t608 = {
        'tier_medians': tier_medians,
        'super_to_weak_ratio': super_to_weak,
        'boss_by_floor': boss_floor_summary,
        't945_count': len(t945_rows),
        'pre_merge_missing': [x['code'] for x in anomalies['preflight_missing']],
    }

    has_defect = any(bool(anomalies[k]) for k in ('failed_jobs', 'missing_seeds', 'missing_actors', 'aborted_rows', 'error_rows'))
    summary = {
        'ok': not has_defect,
        'has_preflight_missing': bool(anomalies['preflight_missing']),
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
        'outliers': outliers,
        'over_line_ledger': over_line_ledger,
        'tanjiro_forms': group_a_tanjiro,
        'fukong_t924': group_a_fukong,
        'nanoha_2x2': group_a_nanoha,
        't898_mul_skills': group_a_t898,
        'group_c_rows': group_c_rows,
        'for_t594_six_dim': for_t594,
        'for_t608_foe_tune': for_t608,
    }
    return summary


def render_md(s):
    lines = ['# T984 / T890 全员重量汇总报告', '']
    an = s['anomalies']
    status = '通过（无缺种子、无中止场、无报错）' if s['ok'] else '发现数据缺陷（已逐条点名，未做任何默默剔除）'
    lines.append(f"- **完整度判定**：{status}")
    lines.append(f"- **样本计数**：组A {s['counts']['group_a_rows']} 条（{s['counts']['group_a_actors']} 人）｜组B {s['counts']['group_b_rows']} 条｜组C {s['counts']['group_c_rows']} 条｜组D {s['counts']['group_d_rows']} 条")
    if an['preflight_missing']:
        codes = ', '.join(sorted({x['code'] for x in an['preflight_missing']}))
        lines.append(f"- **前置新字段提示（未按 0 算，已记 null）**：`{codes}`")
    lines.append('')

    lines.append('## 一、数据缺陷与异常点名清单（禁止默默剔除）')
    lines.append('')
    if s['ok']:
        lines.append('- 无缺种子、无缺角色、无中止场、无报错。')
    else:
        for item in an['failed_jobs']:
            lines.append(f"- **[失败作业]** `{item.get('source')}`：{item.get('detail')}")
        for item in an['missing_seeds']:
            lines.append(f"- **[缺种子]** 组 {item['group']} `{item['id']}`：已有种子 `{item['got']}`，**缺种子 `{item['missing']}`**")
        for item in an['missing_actors']:
            lines.append(f"- **[缺角色]** 组 {item['group']} 角色 `{item['actor']}` 整项缺失")
        for item in an['aborted_rows']:
            lines.append(f"- **[中止场]** 组 {item['group']} `{item['id']}` 种子 `{item['seed']}`：`aborted={item['aborted']}`（来源 `{item['source']}`）")
        for item in an['error_rows']:
            lines.append(f"- **[脚本报错]** 组 {item['group']} `{item['id']}` 种子 `{item['seed']}`：`err={item['err']}`（来源 `{item['source']}`）")
    lines.append('')

    lines.append('## 二、三档中位（组 A）')
    lines.append('')
    lines.append('| 档位 | 人数 | 单招峰值中位 | 主动普攻整套中位 |')
    lines.append('|---|---:|---:|---:|')
    for t in ('super', 'strong', 'weak'):
        tm = s['tier_medians'][t]
        lines.append(f"| {TIER_LABEL[t]} | {tm['n']} | {tm['peak_median']} | {tm['attack_peak_median']} |")
    lines.append(f"\n- 超强者 ÷ 弱者中位比：`{s['super_to_weak_ratio']}`")
    lines.append('')

    lines.append('## 三、离群名单（偏离同档中位 >1.35× 或 <0.65×，逐种子列数）')
    lines.append('')
    if not s['outliers']:
        lines.append('- 无离群角色。')
    else:
        lines.append('| 角色ID | 档位 | 峰值中位 | 同档中位 | 倍数 | 方向 | 逐种子峰值 | 异常标记 |')
        lines.append('|---:|---|---:|---:|---:|---|---|---|')
        for o in s['outliers']:
            lines.append(f"| {o['actor']} | {TIER_LABEL[o['tier']]} | {o['peak_median']} | {o['tier_median']} | {o['ratio']}× | {o['side']} | `{o['peak_seeds']}` | {'有缺陷' if o['contaminated'] else '正常'} |")
    lines.append('')

    lines.append('## 四、首领实战分楼层汇总（组 B，供 T608 调怪）')
    lines.append('')
    bf = s['for_t608_foe_tune']['boss_by_floor']
    if not bf:
        lines.append('- 暂无组 B 数据。')
    else:
        lines.append('| 楼层 | 场次 | 胜率 | 回合中位 | 全队DPT中位 | 单人DPT中位 | 阵亡中位 | 中止场数 |')
        lines.append('|---:|---:|---:|---:|---:|---:|---:|---:|')
        for fl, info in bf.items():
            lines.append(f"| {fl} | {info['n']} | {info['win_rate']} | {info['turns_median']} | {info['team_dpt_median']} | {info['focus_dpt_median']} | {info['deaths_median']} | {info['aborted_count']} |")
    lines.append('')

    lines.append('## 五、武器／装备／书特效超线总账（组 D，按实测倍数降序）')
    lines.append('')
    if not s['over_line_ledger']:
        lines.append('- 暂无组 D 数据。')
    else:
        lines.append('| 子集 | 条目 | 种子数 | 实测倍数中位 | 基准线 | 超线 | 建议压回倍率 | 逐种子倍数 |')
        lines.append('|---|---|---:|---:|---:|---|---:|---|')
        for r in s['over_line_ledger']:
            lines.append(f"| {r['suite']} | `{r['key']}` | {r['n_seeds']} | {r['ratio_median']}× | {r['cap_line']}× | {'超线' if r['over_line'] else '正常'} | {r['suggest_mult']}× | `{r['ratio_seeds']}` |")
    lines.append('')
    return '\n'.join(lines) + '\n'


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('files', nargs='+', help='组 A/B/C/D 的 JSON 或云端 merged.json')
    ap.add_argument('--expect-seeds', default='', help='通用期望种子范围（若未按组指定则用于所有出现组）')
    ap.add_argument('--expect-a-seeds', default='')
    ap.add_argument('--expect-b-seeds', default='')
    ap.add_argument('--expect-c-seeds', default='')
    ap.add_argument('--expect-d-seeds', default='')
    ap.add_argument('--expect-actors', default='', help='期望组 A 角色 ID 逗号列表')
    ap.add_argument('--out-md', default='')
    ap.add_argument('--out-json', default='')
    a = ap.parse_args(argv)

    common = parse_seeds(a.expect_seeds)
    expect_seeds = {
        'A': parse_seeds(a.expect_a_seeds) or common,
        'B': parse_seeds(a.expect_b_seeds) or common,
        'C': parse_seeds(a.expect_c_seeds) or common,
        'D': parse_seeds(a.expect_d_seeds) or common,
    }
    expect_actors = [int(x) for x in a.expect_actors.split(',') if x.strip()] if a.expect_actors else None

    docs, job_anomalies = unwrap_inputs(a.files)
    summary = aggregate(docs, job_anomalies, expect_seeds, expect_actors)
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
        print(f"[重量汇总] 发现缺陷：failed_jobs={len(an['failed_jobs'])} missing_seeds={len(an['missing_seeds'])} missing_actors={len(an['missing_actors'])} aborted={len(an['aborted_rows'])} errors={len(an['error_rows'])}", file=sys.stderr)
        for x in an['missing_seeds']:
            print(f"  缺种子: 组{x['group']} {x['id']} 缺 {x['missing']}", file=sys.stderr)
        for x in an['aborted_rows']:
            print(f"  中止场: 组{x['group']} {x['id']} seed={x['seed']} aborted={x['aborted']}", file=sys.stderr)
        for x in an['error_rows']:
            print(f"  报错: 组{x['group']} {x['id']} seed={x['seed']} err={x['err']}", file=sys.stderr)
        for x in an['failed_jobs']:
            print(f"  失败作业: {x['source']} {x['detail']}", file=sys.stderr)
        for x in an['missing_actors']:
            print(f"  缺角色: 组{x['group']} actor={x['actor']}", file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
