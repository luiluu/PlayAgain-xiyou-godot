#!/usr/bin/env python3
"""T984 / T890 全员重量汇总：读 A/B/C/D 四组输出（本机单文件或云端 merged.json），逐行对清单，出 汇总.md 与 汇总.json。

核对：清单来自 重量台子.py（--plan，不给就用内置的全量清单），写到「哪张表、哪一行、哪几个种子」。下面任何一样都点名并退出 1，不默默剔除：
  作业失败或 0 行、整条或个别种子没交、重复喂入、中止、报错、门禁没过或没记录、带放行参数或缺前置字段、
  字段缺了、多了、类型或范围不对、互相矛盾（每个字段的规矩写在 重量字段表.py）、单位差一个数量级、档位和名单不符、奈叶凤霞两格本人伤害一样、
  台子的全员名单和清单逐人对不上、D 组白板自查没过。数值坏的行点名后不进后面的统计。
输出：
  组 A 原始数与等效万（÷4000），T867 三档区间和同档中位 0.65～1.35 倍两种离群；组 B 按「子集＋难度＋楼层」分格（T608），护盾专项单列、不混进 T594；
  组 C 同种子配对倍率；组 D 判超线只看旧口径，整套附加对白板只作参考。每个数带筛查半宽（1.96×标准误，围着中位写，只用来挑要补种子的，不是中位数的 95% 置信区间）；判不准的列名单，并给只补这些项的命令。
"""
import argparse
import collections
import functools
import json
import math
import re
import statistics
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import 重量字段表 as SPEC
from 重量字段表 import is_num

TIER_LABEL = {'super': '超强者', 'strong': '强者', 'weak': '弱者'}
EQUIV_WAN_DIV = 4000.0
DB = HERE.parent / '01_Godot工程/modes/xiyou/generated/db'   # 只拿名字，没有也能出报告
PARAM_DOWN = ('生命降', '魔法降', '物攻降', '物防降', '魔攻降', '魔防降', '敏捷降', '幸运降')
IMMUNE_FILE = Path(__file__).resolve().parent.parent / '01_Godot工程/tests/virtual_player/t984_b3b_immune.json'  # t984_immune_export.tscn 导出
OUTLIER_HI = 1.35
OUTLIER_LO = 0.65
# T867 / D148 三档等效万区间（原始数 ÷ 4000），除掉了当时表里的我方伤害系数；用的时候乘清单带来的那一版系数，表改了区间跟着走
T867_BANDS_PER_K = {
    'super': (504.0, 696.0),
    'strong': (298.0, 450.0),
    'weak': (150.0, 250.0),
}


def bands_of(manifest):
    k = float(manifest['base_damage'])  # balance_table.json combat_rules.base_damage
    return {t: (lo * k, hi * k) for t, (lo, hi) in T867_BANDS_PER_K.items()}


# 「单位写错」不看离档位多远（真有很弱的人），看行里自己的依据：峰值 ÷ 本人物攻魔攻里高的那个。全员 156 人和五张专项表实测 1.1～227，
# 写成万或多乘 4000，比值一定掉出 0.1～1000。全员表另核「峰值＝各段之和」（重量字段表.py）。同一人两个种子差 6 倍以上也算写错。
# 几个种子、各段一起少写一个零的，和真弱分不开：不判失败，第四节顶上和结尾点名
UNIT_PANEL = (0.1, 1000.0)
UNIT_X_SEEDS = 6.0
UNIT_X_TIER = (6.0, 3.0)  # 整档中位：低于下沿的六分之一、高于上沿 3 倍。实际偏低的人多，往下放宽些
UNIT_TIER_MIN = 3  # 这一档不到 3 个人时中位就是某个人，不判
LOW_BAND = 1 / 3  # 极低：不到本档下沿三分之一，或不到同档中位四分之一
LOW_REL = 0.25
ROLE_LOW = {'辅助', '坦克'}  # 这两种定位判「偏低」不拿输出的下限比，只跟同档同定位的中位比，低于一半才列名（协调 2026-12-31，T1017）；偏高照旧判
LOW_ROLE = 0.5
CLEAR_PCT = 0.10  # 倍率要分得清 10%：误差半宽大于均值的一成就算判不准
REFILL_MAX = 30  # 单项最多补到多少个种子

# T983 清账重点单列角色（含 P3-1 补齐：30 西凉女帝、104 天虎令、106 甘雨、吃生命 4 人、5777 三人等）
SPOTLIGHT_ACTORS = {
    1: '狗逍遥', 30: '西凉女帝', 47: '酒剑仙', 48: '莉娜', 49: '疾风丸', 58: '小青', 78: '十三娘', 89: '虎姐',
    93: '炭治郎', 97: '赤狐', 98: '金狐', 102: '碧霄', 104: '天虎令', 106: '甘雨', 107: '钟离(吃生命)',
    108: '奈叶', 117: '绯红蔷薇(5777)', 120: '希格雯(吃生命/护士长)', 127: '小铃兰(5777)', 128: '张楚岚(5777)',
    152: '徐凤年', 167: '渡鸦', 168: '米拉', 170: '镜流', 171: '伏黑甚尔', 174: '云裳',
    175: '谷雨(吃生命)', 176: '屠苏(吃生命)', 177: '璇', 181: '芙空', 182: '咩咩子', 183: '里德',
}


def _nanoha(r):
    return f"nanoha:{r.get('grow_mp')}/{r.get('grow_hp')}:ph{r.get('phoenix_pct')}"


# 表名：(文档里的键, 组, 行号写法)。字段的类型、范围、互相对得上在 重量字段表.py
TABLES = {
    'A': ('rows', 'A', lambda r: f"actor:{r.get('actor')}"),
    'A_tanjiro': ('tanjiro_forms', 'A', lambda r: f"tanjiro:{r.get('branch')}"),
    'A_fukong': ('fukong_t924', 'A', lambda r: f"actor:{r.get('actor')}:{r.get('form')}:{r.get('arm')}"),
    'A_nanoha': ('nanoha_2x2', 'A', _nanoha),
    'A_t898': ('t898_mul_skills', 'A', lambda r: f"t898:{r.get('actor')}:{r.get('skill')}"),
    'A_5777': ('realm_5777', 'A', lambda r: f"realm5777:{r.get('actor')}"),
    'B': ('rows', 'B', lambda r: f"{r.get('suite')}|{r.get('diff')}|{r.get('case')}@f{r.get('floor')}"),
    'C': ('rows', 'C', lambda r: f"{r.get('suite')}:{r.get('case')}"),
    'D': ('rows', 'D', lambda r: f"{r.get('suite')}:{r.get('key')}"),
}
# 倍率不能照字面读的两格（返修 3，P2-15）：不算专属净增幅，不套 115% 线
READINGS = {
    'b3b_27_hold': '不戴那侧也硬憋着不放主动招，分母被压低，倍率偏高；真实净增幅看 b3b_27_std，或「攒着戴 ÷ 照常不戴」',
    'b3b_89_guard': '换打法＋强制先手的治疗上界：戴着一直防御、个人输出 0，对不戴照常出招；四个数一起看，我方受伤里含防御自带的减伤',
}
# T1017 之前台子站错了层（行里没有 stand＝实际站的层）：这些场打的不是那一层，点出来单列，不进 T608、T594 和任何胜率、伤害统计
GROW_ACTORS = {108, 167, 179}  # 奈叶、渡鸦、流萤：7～33 层被判成不算成长
WRONG_31 = '台子按 30 层取，31 层首领打成弱一档的那位'
WRONG_GROW = '7～33 层被判成不算成长，这人少算了'


def wrong_scene(table, r):
    """这一行是不是站错层量的；空＝没问题。带 stand 的由台子自检和字段表管，这里只管旧行。"""
    if isinstance(r.get('stand'), dict):
        return ''
    if table == 'B':
        return WRONG_31 if r['floor'] == 31 else WRONG_GROW if r['focus'] in GROW_ACTORS and 7 <= r['floor'] <= 33 else ''
    return WRONG_31 if table == 'C' and r['suite'] in ('ally', 'aoe3') else ''  # 光环、三敌照 31 层建档


PEER_SUITES = ('abyss28', 't928', 't941', 't946')


def parse_seeds(spec):
    out = []
    for part in str(spec).split(','):
        lo, _, hi = part.strip().partition('-')
        out.extend(range(int(lo), int(hi or lo) + 1))
    return sorted(set(out))


def to_wan(v):
    if v is None:
        return None
    return round(float(v) / EQUIV_WAN_DIV, 2)


def mean_or_none(vals):
    return round(statistics.fmean(vals), 2) if vals else None


def median_or_none(vals):
    clean = [float(v) for v in vals if is_num(v)]
    if not clean:
        return None
    return round(statistics.median(clean), 3)


def err_half_95(vals):
    """筛查半宽：1.96 * s / sqrt(n)；n < 2 返回 None。算的是均值的标准误，配着中位写，只拿来挑「碰线、要补种子」的，不当置信区间。"""
    clean = [float(v) for v in vals if is_num(v)]
    n = len(clean)
    if n < 2:
        return None
    sd = statistics.stdev(clean)
    return round(1.96 * sd / math.sqrt(n), 3)


def median_range(vals):
    """总体中位数的无分布区间（排序后第 k 小～第 k 大，覆盖率不低于 95% 里最窄的）：(低, 高, 覆盖率)。10 个种子是第 2～9 个、97.85%；不到 6 个种子做不到，返回 None。"""
    v = sorted(vals)
    n, best = len(v), None
    for k in range(1, n // 2 + 1):
        cover = 1 - 2 * sum(math.comb(n, i) for i in range(k)) / 2 ** n
        if cover >= 0.95:
            best = (v[k - 1], v[n - k], round(cover, 4))
    return best


def fmt_val_err(val, err, unit=''):
    if val is None:
        return 'null'
    if err is None:
        return f'{val}{unit} (±单种子)'
    return f'{val}{unit} (±{err}{unit})'


def doc_row_count(doc):
    return sum(len(doc[k]) for k in {spec[0] for spec in TABLES.values()} if isinstance(doc.get(k), list))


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
                jinfo = jinfo if isinstance(jinfo, dict) else {}
                jkey = (batch_name, str(jid))
                if jkey in seen_job_keys:
                    job_anomalies.append({'kind': 'duplicate_job', 'source': f'{p.name}:{jid}', 'detail': f'云端作业 {batch_name}:{jid} 被重复喂入'})
                seen_job_keys.add(jkey)
                if jinfo.get('ok') is not True or jinfo.get('errors', 0) != 0 or jinfo.get('rc', 0) != 0:
                    job_anomalies.append({
                        'kind': 'failed_job',
                        'source': f'{p.name}:{jid}',
                        'seed': jinfo.get('seed'),
                        'rc': jinfo.get('rc'),
                        'errors': jinfo.get('errors', 0),
                        'detail': f"云端作业 {jid} 失败(ok={jinfo.get('ok')}, rc={jinfo.get('rc')}, errors={jinfo.get('errors')})",
                    })
                res = jinfo.get('result', {})
                if not isinstance(res, dict) or not res:
                    if jinfo.get('ok', False):
                        job_anomalies.append({'kind': 'empty_job', 'source': f'{p.name}:{jid}', 'seed': jinfo.get('seed'), 'detail': f'作业 {jid} 结果为空'})
                    continue
                job_rows = 0
                for fname, doc in res.items():
                    if isinstance(doc, dict):
                        job_rows += doc_row_count(doc)
                        docs.append((f'{p.name}:{jid}/{fname}', doc))
                    else:
                        job_anomalies.append({'kind': 'bad_format', 'source': f'{p.name}:{jid}/{fname}', 'detail': '结果不是 JSON 对象'})
                if jinfo.get('ok', False) and job_rows == 0:
                    job_anomalies.append({'kind': 'empty_job', 'source': f'{p.name}:{jid}', 'seed': jinfo.get('seed'), 'detail': f'云端作业 {jid} 成功但行数为 0'})
        elif isinstance(data, dict):
            if doc_row_count(data) == 0 and not data.get('err'):
                job_anomalies.append({'kind': 'empty_job', 'source': p.name, 'detail': f'输入文档 {p.name} 行数为 0'})
            docs.append((p.name, data))
        else:
            job_anomalies.append({'kind': 'bad_format', 'source': str(p), 'detail': '顶层不是 JSON 对象'})
    return docs, job_anomalies


def load_immune(path):
    """免疫实测与 C 组剔除清单。没有证据的异常行照旧拦。"""
    return json.loads(Path(path).read_text(encoding='utf-8')) if Path(path).is_file() else {}


def c_exclusion(row, facts):
    """只核明列且符合实测形态的行，构造用于字段校验的副本。"""
    if row.get('aborted'):
        return '', row
    case = row.get('case')
    seed = row.get('seed')
    suite = row.get('suite')
    if not isinstance(case, str) or not isinstance(seed, int) or isinstance(seed, bool):
        return '', row
    if suite == 'b3b' and seed in facts.get('unpaired', {}).get(case, []):
        pol = row.get('pol')
        ratios = ('ratio', 'team_ratio', 'taken_ratio')
        if (row.get('actor') == 89 and pol in ('std', 'guard') and case == 'b3b_89_' + pol
                and row.get('err') == 'b3b_unpaired:89:' + pol and all(k in row and row[k] is None for k in ratios)):
            return 'unpaired', {**row, **dict.fromkeys(ratios, 1.0)}
    if suite != 'abyss6' or row.get('err'):
        return '', row

    keys = ('actor', 'floor', 'own_best', 'own_skill', 'six_skill', 'six_plain', 'six_best', 'plain_ratio', 'ratio')
    if not all(SPEC.is_num(row.get(k)) for k in keys):
        return '', row
    own, white, best = row['own_best'], row['six_plain'], row['six_best']
    if case != 'a%d_f%d_s%d' % (row['actor'], row['floor'], row['six_skill']):
        return '', row
    if (seed in facts.get('abyss6_immune', {}).get(case, []) and own > 0 and white == best
            and 0 <= best < own / 100 and SPEC.near(row['ratio'], best, own) and SPEC.near(row['plain_ratio'], white, own)):
        return 'immune', {**row, 'six_plain': own, 'six_best': own, 'ratio': 1.0, 'plain_ratio': 1.0}
    if (seed in facts.get('zero_denominator', {}).get(case, []) and own == row['own_skill'] == 0
            and white > 0 and best > 0 and SPEC.near(row['ratio'], best, 1) and SPEC.near(row['plain_ratio'], white, 1)):
        return 'zero_denominator', {**row, 'own_best': 1, 'own_skill': row['six_skill']}
    return '', row


@functools.lru_cache(None)
def _db(table):
    p = DB / (table + '.json')
    return json.loads(p.read_text(encoding='utf-8')) if p.exists() else []


def db_name(table, i):
    rows = _db(table)
    return (rows[i] or {}).get('name', '') if 0 <= i < len(rows) else ''


@functools.lru_cache(None)
def _rework():
    p = DB.parent.parent / 'tianqi_data/skill_rework.json'
    return json.loads(p.read_text(encoding='utf-8')) if p.exists() else {'skills': {}, 'new_skills': {}}


def skill_name(i):
    """招名：启封改招表改过的用改后的，新号没写名的照它抄的那一招，再没有才查原库"""
    d = _rework()
    for row in (d['skills'].get(str(i)), d['new_skills'].get(str(i))):
        if isinstance(row, dict) and row.get('name'):
            return row['name'].split('*')[0]
    new = d['new_skills'].get(str(i))
    return db_name('Skills', int(new['from']) if isinstance(new, dict) and new.get('from') else i)


def at_median(rs, key, high=False):
    """报的是几个种子的中位，招就得是那一行的：取这一栏正好在中间的那一行（双数取低的一个；理论上限取高的）"""
    rs = sorted((r for r in rs if is_num(r.get(key))), key=lambda r: r[key])
    return rs[(len(rs) - (not high)) // 2] if rs else {}


ROLE_MIN = 3   # 同档同定位至少几个人才比中位；正好这么多的标小样本
BASE_FROM = {'natural': '自然出招', 'form': '走到形态再放', 'none': '无可用基线'}


def pool_whole(rs):
    """几个种子的整次样本并在一起，选平均最高的一招；各种子自己选的是谁另记次数。旧行没有样本，全是空。"""
    rs = [r for r in rs if 'whole_by' in r]
    by = collections.defaultdict(list)
    for r in rs:
        for sid, v in r['whole_by'].items():
            by[sid] += v
    by = {k: v for k, v in by.items() if v}
    if not by:
        return {'whole_avg': None, 'whole_max': None, 'whole_skill': None, 'whole_name': '', 'whole_n': 0, 'whole_wins': {}}
    full = {k: v for k, v in by.items() if sum(k in r['whole_by'] and bool(r['whole_by'][k]) for r in rs) == len(rs)} or by   # 只在个别种子里量到的招不和全种子的比
    win = max(full, key=lambda k: statistics.mean(full[k]))
    return {'whole_avg': statistics.mean(by[win]), 'whole_max': max(by[win]), 'whole_skill': int(win), 'whole_n': len(by[win]),
            'whole_name': skill_name(int(win)),   # 行里的名字过云端会被滤掉，照选定的招号从数据取
            'whole_wins': dict(collections.Counter(str(r['whole_skill']) for r in rs).most_common())}


def aggregate(docs, job_anomalies, manifest, allow_pre_merge_preview=False, immune_facts=None, old_stand=False):
    immune_facts = load_immune(IMMUNE_FILE) if immune_facts is None else immune_facts
    immune_rows = []  # 首领正好免疫本人全部出招属性：戴不戴都是 0，不可比，单列不进中位
    c_exclusions = collections.defaultdict(list)
    anomalies = {
        'failed_jobs': [x for x in job_anomalies if x.get('kind') not in ('empty_job', 'duplicate_job')],
        'empty_jobs': [x for x in job_anomalies if x.get('kind') == 'empty_job'],
        'duplicate_rows': [x for x in job_anomalies if x.get('kind') == 'duplicate_job'],
        'missing_rows': [], 'missing_seeds': [], 'unknown_rows': [], 'aborted_rows': [], 'error_rows': [],
        'bad_values': [], 'unit_suspect_rows': [], 'tier_problems': [], 'nanoha_identical': [],
        'no_preflight': [], 'preflight_failed': [], 'preflight_missing': [], 'pre_merge_allowed': [],
    }
    tables = {k: [] for k in TABLES}
    pf_seen = set()

    # 1. 收行、门禁记录
    for src, doc in docs:
        grp = str(doc.get('group', '')).upper()
        if grp not in 'ABCD' or not grp:
            anomalies['unknown_rows'].append({'source': src, 'detail': f'认不出是哪一组：group={doc.get("group")!r}'})
            continue
        pf = doc.get('preflight')
        if not isinstance(pf, dict) or 'ok' not in pf:
            anomalies['no_preflight'].append({'group': grp, 'source': src})
            pf = {}
        else:
            details = pf.get('details')
            failed = sorted({k for k, v in details.items() if v is not True} | {k for k in SPEC.PREFLIGHT_KEYS if k not in details}) if isinstance(details, dict) else ['details']
            listed = pf.get('missing') or doc.get('pre_merge_missing')
            if (pf['ok'] is not True or failed) and not (allow_pre_merge_preview and listed):
                anomalies['preflight_failed'].append({'group': grp, 'source': src, 'ok': str(pf['ok']), 'failed': failed})
        if pf.get('allow_pre_merge') not in (False, None):
            anomalies['pre_merge_allowed'].append({'group': grp, 'source': src, 'detail': '带 --allow-pre-merge 量的，不算正式数'})
        for listed in (doc.get('pre_merge_missing'), pf.get('missing')):
            for m in listed if isinstance(listed, list) else [listed] if listed else []:
                if (grp, str(m)) not in pf_seen:
                    pf_seen.add((grp, str(m)))
                    anomalies['preflight_missing'].append({'group': grp, 'code': str(m), 'source': src})
        if 'seed' in doc and not SPEC.value_ok(doc['seed'], 'int', '>0', ''):
            anomalies['bad_values'].append({'table': grp, 'id': 'doc', 'seed': str(doc['seed']), 'source': src, 'field': 'seed', 'value': '整份的种子不是正整数：%r' % (doc['seed'],)})
        if doc.get('err'):
            anomalies['error_rows'].append({'table': grp, 'source': src, 'id': 'doc', 'seed': doc.get('seed'), 'err': str(doc['err'])})
        if grp == 'A' and 'rows' in doc and doc.get('roster') != {str(k): v for k, v in manifest['tiers'].items()}:  # 台子这次认的全员名单，和清单逐人对
            said, want = doc.get('roster') if isinstance(doc.get('roster'), dict) else {}, {str(k): v for k, v in manifest['tiers'].items()}
            anomalies['tier_problems'].append({'actor': 'roster', 'source': src, 'detail': '台子的全员名单和清单不是同一份',
                                               'diff': {k: [said.get(k), want.get(k)] for k in sorted(set(said) | set(want), key=str) if said.get(k) != want.get(k)}})
        if grp == 'D' and isinstance(doc.get('rows'), list) and any(isinstance(r, dict) and r.get('suite') in PEER_SUITES for r in doc['rows']):
            pc = doc.get('plain_check') if isinstance(doc.get('plain_check'), dict) else {}
            if not is_num(pc.get('on')) or pc['on'] <= 0 or pc['on'] != pc.get('plain'):
                anomalies['bad_values'].append({'table': 'D', 'id': 'plain_check', 'seed': str(doc.get('seed')), 'source': src, 'field': 'plain_check', 'value': '普通武器对自己的白板不是 1：%s' % pc})
        for name, (key, group, _) in TABLES.items():
            if group != grp or key not in doc:
                continue
            for row in doc[key] if isinstance(doc[key], list) else [doc[key]]:
                if not isinstance(row, dict):
                    anomalies['bad_values'].append({'table': name, 'id': key, 'seed': str(doc.get('seed')), 'source': src, 'field': key, 'value': '不是一行数据：%r' % (row,)})
                    continue
                row = dict(row, _source=src)
                if 'seed' in row and 'seed' in doc and row['seed'] != doc['seed']:
                    anomalies['bad_values'].append({'table': name, 'id': TABLES[name][2](row), 'seed': str(row['seed']), 'source': src, 'field': 'seed', 'value': '和这份输出的种子 %r 不一样' % (doc['seed'],)})
                tables[name].append(row)

    # 2. 逐行：照字段表核类型、范围、互相矛盾，再看重复、中止、报错；然后对清单。坏行点名后不进统计
    contaminated = set()
    n_excluded = 0
    for name, rows in tables.items():
        id_fn = TABLES[name][2]
        got = collections.defaultdict(dict)
        good = []
        for row in rows:
            rid, sd = id_fn(row), row.get('seed')
            where = {'table': name, 'id': rid, 'seed': sd if SPEC.is_num(sd) else str(sd), 'source': row['_source']}
            blocked = SPEC.immune_zero(row, immune_facts) if name == 'C' else []
            # 真免疫的行只放过「0÷0」这一处，别的字段照旧核
            reason, checked = c_exclusion(row, immune_facts.get('c_exclusions', {})) if name == 'C' else ('', row)
            if blocked:
                checked = {**row, 'on_dpt': 1, 'off_dpt': 1, 'ratio': 1.0}
            problems = SPEC.check_row(name, checked, allow_pre_merge_preview, old_stand)
            if reason and not problems and (why := wrong_scene(name, row)):
                problems.append(('scene', why))
            for field, value in problems:
                anomalies['bad_values'].append({**where, 'field': field, 'value': value})
            seed_ok = isinstance(sd, int) and not isinstance(sd, bool) and sd > 0
            dup = seed_ok and sd in got[rid]
            if dup:
                anomalies['duplicate_rows'].append({**where, 'first_source': got[rid][sd]['_source']})
            if row.get('aborted') not in ('', None, False):
                anomalies['aborted_rows'].append({**where, 'aborted': str(row['aborted'])})
            if row.get('err') not in ('', None, False) and (reason != 'unpaired' or problems):
                anomalies['error_rows'].append({**where, 'err': str(row['err'])})
            if seed_ok and not dup:
                got[rid][sd] = row
            if problems or dup or row.get('aborted') or (row.get('err') and reason != 'unpaired'):
                contaminated.add((name, rid))
            if blocked and not problems and not dup:
                immune_rows.append({**where, 'actor': row['actor'], 'immune': blocked})
            elif reason and not problems and seed_ok and not dup:
                c_exclusions[(row['suite'], row['case'])].append({**where, 'reason': reason, 'observed_ratio': row['ratio']})
            elif problems or dup:
                n_excluded += 1
            else:
                good.append(row)
        tables[name] = good
        if name == 'C':
            for (suite, case), rejected in c_exclusions.items():
                usable = sum(r['suite'] == suite and r['case'] == case for r in good)
                required = 14 if any(r['reason'] == 'unpaired' for r in rejected) else 1
                if usable < required:
                    anomalies['bad_values'].append({'table': name, 'id': case, 'field': 'seeds', 'value': f'保留种子 {usable}，至少要 {required}'})
        want = manifest['rows'].get(name, {})
        for rid, seeds in want.items():
            miss = sorted(set(parse_seeds(seeds)) - set(got.get(rid, {})))
            if not got.get(rid):
                anomalies['missing_rows'].append({'table': name, 'id': rid, 'seeds': seeds})
            elif miss:
                anomalies['missing_seeds'].append({'table': name, 'id': rid, 'got': sorted(got[rid]), 'missing': miss})
        for rid in {x['id'] for x in immune_rows if x['table'] == name}:
            if all(id_fn(r) != rid for r in good):
                anomalies['bad_values'].append({'table': name, 'id': rid, 'field': 'seeds', 'value': '种子全被免疫剔光，一个有效数都没有，不能算量过'})
        for rid in got:
            if rid not in want:
                anomalies['unknown_rows'].append({'table': name, 'id': rid, 'detail': '清单里没有这一行'})
        by_id = collections.defaultdict(list)
        for row in good:
            by_id[id_fn(row)].append(row)
        for rid, rs in by_id.items():
            for field in SPEC.SAME.get(name, ()):
                vals = sorted({repr(r.get(field)) for r in rs})
                if len(vals) > 1:
                    anomalies['bad_values'].append({'table': name, 'id': rid, 'field': field, 'value': '几个种子写得不一样：' + '、'.join(vals)})
                    contaminated.add((name, rid))
            if name == 'B' and rs[0]['focus'] in manifest['support']:  # 纯奶纯辅本来就可以不打伤害，只看动没动过手
                if all(not r['acts'].get(str(r['focus'])) for r in rs):
                    anomalies['bad_values'].append({'table': name, 'id': rid, 'field': 'acts', 'value': '所有种子都没行动过'})
                    contaminated.add((name, rid))
            elif name == 'B' and rs[0]['focus'] > 0 and rs[0]['suite'] != 'shield' and all(r['focus_dpt'] == 0 for r in rs):  # 单场打不出伤害可能是真的，一个种子都没有就不是；护盾专项的人可以整场只上盾
                anomalies['bad_values'].append({'table': name, 'id': rid, 'field': 'focus_dpt', 'value': '所有种子都是 0'})
                contaminated.add((name, rid))
    a_rows_with_tier = [(name, r) for name in ('A', 'A_5777') for _, doc in docs if str(doc.get('group', '')).upper() == 'A' and isinstance(doc.get(TABLES[name][0]), list)
                        for r in doc[TABLES[name][0]] if isinstance(r, dict)]
    group_a_rows, group_a_tanjiro, group_a_fukong, group_a_nanoha, group_a_t898, group_a_realm5777, group_b_rows, group_c_rows, group_d_rows = tables.values()
    # 站错层的旧行：B 组整行拿走，C 组留着但标出来，都不出补种子命令（要先修台子）
    wrong_rows = [{'table': t, 'suite': r['suite'], 'id': TABLES[t][2](r), 'floor': r.get('floor', 31), 'focus': r.get('focus', r.get('actor', 0)), 'seed': r['seed'], 'why': wrong_scene(t, r)}
                  for t, rows in (('B', group_b_rows), ('C', group_c_rows)) for r in rows if wrong_scene(t, r)]
    group_b_rows = [r for r in group_b_rows if not wrong_scene('B', r)]

    # 3. 奈叶首领实战：同成长、同层、同种子，凤霞 10% 和 5% 本人伤害一样＝姿态没生效（队友伤害会自己浮动，不看）
    cells = collections.defaultdict(dict)
    for row in tables['B']:
        if row.get('suite') == 'nanoha2x2':
            cells[(row.get('grow_mp'), row.get('floor'), row.get('seed'))][row['phoenix_pct']] = row['focus_dpt']
    for k, v in cells.items():
        if len(v) > 1 and len(set(v.values())) == 1:
            anomalies['nanoha_identical'].append({'grow_mp': k[0], 'floor': k[1], 'seed': k[2], 'value': v[min(v)]})

    # 4. 档位以角色名单为准；台子写的英文档位要对得上
    tiers = {int(k): v for k, v in manifest['tiers'].items()}
    bands = bands_of(manifest)
    for name, row in a_rows_with_tier:  # 坏行也要对档位
        said, real = row.get('tier'), tiers.get(row['actor']) if isinstance(row.get('actor'), int) else None
        if real is None or said != real:
            anomalies['tier_problems'].append({'actor': str(row.get('actor')), 'seed': str(row.get('seed')), 'row_tier': str(said), 'list_tier': real})
            contaminated.add((name, TABLES[name][2](row)))

    # 7. 组 A 汇总：每人逐种子、误差半宽、原始数＋等效万、三档中位、两种离群判法
    by_actor = collections.defaultdict(list)
    for r in group_a_rows:
        if r.get('actor') is not None:
            by_actor[int(r['actor'])].append(r)

    roles = {int(k): v for k, v in manifest['roles'].items()}
    support = set(manifest['support'])  # 纯奶、纯辅：单列，不进直伤档位的中位、判线、判不准
    actors_summary = {}
    tier_peaks = collections.defaultdict(list)
    tier_atk_peaks = collections.defaultdict(list)
    tier_all = collections.defaultdict(list)   # 连「至少这么多」的人一起算，只作参考
    for aid in sorted(by_actor):
        rs = sorted(by_actor[aid], key=lambda x: int(x.get('seed', 0) or 0))
        tier = tiers.get(aid)
        if tier is None:  # 名单里没有：上面已点名，不猜档位
            continue
        peaks = [float(r['peak']) for r in rs if r['peak'] is not None]
        atk_peaks = [r.get('attack_peak') for r in rs if r.get('attack_peak') is not None]
        spd_vals = [r.get('attack_speed_pct') for r in rs if r.get('attack_speed_pct') is not None]
        ep_vals = [r.get('echo_phys_pct') for r in rs if r.get('echo_phys_pct') is not None]
        em_vals = [r.get('echo_magic_pct') for r in rs if r.get('echo_magic_pct') is not None]
        pwe_vals = [r.get('peak_with_echo') for r in rs if r.get('peak_with_echo') is not None]
        pk_med = median_or_none(peaks)
        pk_err = err_half_95(peaks)
        atk_med = median_or_none(atk_peaks)
        atk_err = err_half_95(atk_peaks)
        lower = any(r.get('lower_bound') is True for r in rs)   # 固定次序量的：至少这么多，只判高不判低，不进同档、同定位中位
        if pk_med is not None and aid not in support:
            tier_all[tier].append(pk_med)
            if not lower:
                tier_peaks[tier].append(pk_med)
        if atk_med is not None and aid not in support and not lower:
            tier_atk_peaks[tier].append(atk_med)
        actors_summary[str(aid)] = {
            'actor': aid,
            'tier': tier,
            'support': aid in support,
            'n_seeds': len(rs),
            'seeds': [r.get('seed') for r in rs],
            'peak_median': pk_med,
            'peak_err_95': pk_err,
            'peak_wan': to_wan(pk_med),
            'peak_wan_err_95': to_wan(pk_err),
            'peak_min': round(min(peaks), 2) if peaks else None,
            'peak_max': round(max(peaks), 2) if peaks else None,
            'peak_seeds': [round(v, 2) for v in peaks],
            'best_skill': int(at_median(rs, 'peak').get('input_skill') or at_median(rs, 'peak').get('skill') or 0),
            'attack_peak_median': atk_med,
            'attack_peak_err_95': atk_err,
            'attack_peak_wan': to_wan(atk_med),
            'attack_speed_pct': median_or_none(spd_vals),
            'echo_phys_pct': median_or_none(ep_vals),
            'echo_magic_pct': median_or_none(em_vals),
            'peak_with_echo_median': median_or_none(pwe_vals),
            # 整次＝招本身＋自动追加的。几个种子的样本并在一起选一招，均值、最高都是这一招的；最高只作参考，不当常规
            **pool_whole(rs),
            'cap_peak_median': at_median(rs, 'cap_peak', True).get('cap_peak'),
            'cap_skill': at_median(rs, 'cap_peak', True).get('cap_skill'),
            'cap_learned': at_median(rs, 'cap_peak', True).get('cap_learned'),
            'n_no_base': sum(r.get('base_from') == 'none' for r in rs),
            'base_from': sorted({r['base_from'] for r in rs if 'base_from' in r}),
            'role': roles.get(aid),
            'lower_bound': lower,
            'peak_with_echo_wan': to_wan(median_or_none(pwe_vals)),
            'contaminated': ('A', f'actor:{aid}') in contaminated,
        }

    tier_medians = {}
    for t in ('super', 'strong', 'weak'):
        tmed = median_or_none(tier_peaks[t])
        terr = err_half_95(tier_peaks[t])
        lo_w, hi_w = bands[t]
        tier_medians[t] = {
            'n': len(tier_peaks[t]),
            'peak_median': tmed,
            'peak_err_95': terr,
            'peak_wan': to_wan(tmed),
            'peak_wan_err_95': to_wan(terr),
            'n_all': len(tier_all[t]),   # 连「至少这么多」的人一起，只作参考
            'peak_median_all': median_or_none(tier_all[t]),
            'peak_wan_all': to_wan(median_or_none(tier_all[t])),
            't867_band_wan': [lo_w, hi_w],
            'attack_peak_median': median_or_none(tier_atk_peaks[t]),
            'attack_peak_wan': to_wan(median_or_none(tier_atk_peaks[t])),
        }
    sup_m = tier_medians['super']['peak_median']
    wk_m = tier_medians['weak']['peak_median']
    super_to_weak = round(sup_m / wk_m, 3) if (sup_m and wk_m and wk_m > 0) else None

    # 单位像不像写错（判法见 UNIT_PANEL）。拿面板比，纯奶纯辅也不会误报，一样核
    for name in ('A', 'A_tanjiro', 'A_fukong', 'A_nanoha', 'A_t898', 'A_5777'):
        by_id = collections.defaultdict(list)
        for r in tables[name]:
            for field in ('peak', 'off_peak', 'on_peak'):
                if r.get(field) is not None:
                    by_id[(TABLES[name][2](r), field)].append((r[field], r[field] / max(r['atk'], r['mat'], 1)))
        for (rid, field), pairs in by_id.items():
            vals, per_panel = [v for v, _ in pairs], [round(x, 5) for _, x in pairs]
            if min(per_panel) < UNIT_PANEL[0] or max(per_panel) > UNIT_PANEL[1] or max(vals) / min(vals) > UNIT_X_SEEDS:
                anomalies['unit_suspect_rows'].append({'table': name, 'id': rid, 'field': field, 'peak_seeds': vals, 'per_panel': per_panel, 'ok_per_panel': list(UNIT_PANEL), 'detail': '峰值和本人面板不成比例，或种子之间差出 6 倍以上，像是单位写错'})
    for t in ('super', 'strong', 'weak'):  # 整档一起小／大一个数量级，单人那关可能都压线过
        lo_w, hi_w = bands[t]
        wan = tier_medians[t]['peak_wan']
        if tier_medians[t]['n'] >= UNIT_TIER_MIN and not lo_w / UNIT_X_TIER[0] <= wan <= hi_w * UNIT_X_TIER[1]:
            anomalies['unit_suspect_rows'].append({'id': f'tier:{t}', 'peak_wan': wan, 'band_wan': [lo_w, hi_w], 'detail': '整档中位低于 T867 下沿的六分之一或高于上沿 3 倍，像是单位写错'})

    # 两种离群判法都出（P3-3）+ 边界模糊名单（派单第 6 条）
    outliers_relative = []
    outliers_band = []
    borderline_a = []
    very_low = []
    role_low = []
    role_peaks = collections.defaultdict(list)
    role_all = collections.defaultdict(list)   # 连「至少这么多」的人一起算，只作参考
    for info in actors_summary.values():
        if info['role'] in ROLE_LOW and not info['support'] and info['peak_median'] is not None:
            role_all[(info['tier'], info['role'])].append(info['peak_median'])
            if not info['lower_bound']:
                role_peaks[(info['tier'], info['role'])].append(info['peak_median'])
    role_ref = [{'tier': t, 'role': ro, 'n': len(role_peaks.get((t, ro), [])), 'median_wan': to_wan(median_or_none(role_peaks.get((t, ro), []))), 'n_all': len(v), 'median_all_wan': to_wan(median_or_none(v))}
                for (t, ro), v in sorted(role_all.items()) if len(v) > len(role_peaks.get((t, ro), []))]
    support_rows = []
    mates_dpt = lambda r: r['team_dpt'] - r['focus_dpt']
    mates_base = collections.defaultdict(list)  # 直伤代表人的队友在同一层每回合打多少，纯辅的增益跟它比（队友是同一套人）
    for r in group_b_rows:
        if r['suite'] == 'rep' and r['focus'] not in support and r['focus'] not in set(manifest.get('stun', [])):
            mates_base[r['floor']].append(mates_dpt(r))
    mates_base = {fl: median_or_none(v) for fl, v in mates_base.items()}
    for aid_s, info in actors_summary.items():
        t = info['tier']
        tmed = tier_medians.get(t, {}).get('peak_median')
        pk = info['peak_median']
        pk_wan = info['peak_wan']
        pk_err = info['peak_err_95']
        wan_err = info['peak_wan_err_95']
        lo_w, hi_w = bands[t]
        if info['support']:
            b_rs = [r for r in group_b_rows if r['focus'] == info['actor'] and r['suite'] not in ('rune', 'grad')]   # 符文之语配对两边都摘了别人的、毕业队是另一档进度，不混
            support_rows.append({'actor': info['actor'], 'tier': t, 'peak_wan': pk_wan, 'attack_peak_wan': info['attack_peak_wan'], 'b_rows': len(b_rs), 'contaminated': info['contaminated'],
                                 'win_rate': round(sum(r['won'] for r in b_rs) / len(b_rs), 3) if b_rs else None,
                                 'mates_ratio': median_or_none([round(mates_dpt(r) / mates_base[r['floor']], 3) for r in b_rs if mates_base.get(r['floor'])]),
                                 **{k: median_or_none([r[k] for r in b_rs]) for k in ('heal_per_turn', 'max_shield', 'self_team_shield_turns', 'team_dpt')}})
            continue
        by_role = info['role'] in ROLE_LOW
        lower = info['lower_bound']   # 至少这么多：低的那几条线全跳过，高的照判（高的只跟区间、同档中位比，不看同定位够不够三人）
        if by_role and not lower and len(role_peaks[(t, info['role'])]) < ROLE_MIN:   # 同档同定位不到三个人：哪条线都不判，只列人数和原数（role_few）
            info['t867_band_status'] = '不判'
            continue
        if by_role and not lower and pk is not None:
            mates = role_peaks[(t, info['role'])]
            rmed = median_or_none(mates)
            info['ratio_to_role'] = round(pk / rmed, 3)
            if len(mates) >= ROLE_MIN and pk < rmed * LOW_ROLE:
                role_low.append({'actor': info['actor'], 'tier': t, 'role': info['role'], 'peak_wan': pk_wan, 'role_median_wan': to_wan(rmed), 'n_role': len(mates), 'small': len(mates) == ROLE_MIN, 'ratio': info['ratio_to_role'],
                                 'best_skill': info['best_skill'], 'peak_seeds': info['peak_seeds'], 'contaminated': info['contaminated']})
        if not by_role and not lower and pk_wan is not None and (pk_wan < lo_w * LOW_BAND or (tmed and pk < tmed * LOW_REL)):
            very_low.append({'actor': info['actor'], 'tier': t, 'peak_wan': pk_wan, 'peak_seeds': info['peak_seeds'], 'best_skill': info['best_skill'],
                             'x_band_low': round(pk_wan / lo_w, 2), 'x_tier_median': round(pk / tmed, 2) if tmed else None, 'contaminated': info['contaminated']})
        if tmed and tmed > 0 and pk is not None:
            ratio = round(pk / tmed, 3)
            info['ratio_to_tier'] = ratio
            if ratio > OUTLIER_HI or (ratio < OUTLIER_LO and not by_role and not lower):
                outliers_relative.append({
                    'actor': info['actor'], 'tier': t, 'peak_median': pk, 'peak_wan': pk_wan,
                    'peak_wan_err_95': wan_err, 'tier_median': tmed, 'tier_median_wan': to_wan(tmed),
                    'ratio': ratio, 'side': 'high' if ratio > OUTLIER_HI else 'low',
                    'peak_seeds': info['peak_seeds'], 'contaminated': info['contaminated'],
                })
        if pk_wan is not None:
            in_band = lo_w <= pk_wan <= hi_w
            rng = median_range([v / EQUIV_WAN_DIV for v in info['peak_seeds']])
            # 越线的证据稳不稳：总体中位的区间整段在线外才算稳；种子不够算不出就不稳
            info['steady'] = bool(rng and (rng[0] > hi_w or rng[1] < lo_w)) if not in_band else None
            info['median_range_wan'] = [round(rng[0], 2), round(rng[1], 2), rng[2]] if rng else None
            info['t867_band_status'] = 'in' if in_band else ('high' if pk_wan > hi_w else '不判' if lower else 'low')
            if not in_band and not ((by_role or lower) and pk_wan < lo_w):
                outliers_band.append({
                    'actor': info['actor'], 'tier': t, 'peak_median': pk, 'peak_wan': pk_wan,
                    'peak_wan_err_95': wan_err, 'band_wan': [lo_w, hi_w], 'steady': info['steady'], 'median_range_wan': info['median_range_wan'],
                    'side': 'high' if pk_wan > hi_w else 'low',
                    'peak_seeds': info['peak_seeds'], 'contaminated': info['contaminated'],
                })
            # 判不准：离 T867 区间边沿或离 0.65/1.35 中位线的距离 <= 误差半宽（单种子按 T867 先验离散 10.2% 估）
            eff_wan_err = wan_err if wan_err is not None else round(pk_wan * 0.102, 2)
            dist_band = abs(pk_wan - hi_w) if by_role or lower else min(abs(pk_wan - lo_w), abs(pk_wan - hi_w))
            near_band = dist_band <= eff_wan_err
            near_rel = False
            dist_rel_wan = None
            if tmed and tmed > 0:
                tmed_w = tmed / EQUIV_WAN_DIV
                lines_w = [tmed_w * OUTLIER_HI] + ([] if lower else [to_wan(rmed) * LOW_ROLE if by_role else tmed_w * OUTLIER_LO])
                dist_rel_wan = min(abs(pk_wan - x) for x in lines_w)
                near_rel = dist_rel_wan <= eff_wan_err
            if near_band or near_rel:
                borderline_a.append({
                    'actor': info['actor'], 'tier': t, 'n_seeds': info['n_seeds'],
                    'peak_wan': pk_wan, 'err_wan': eff_wan_err, 'err_is_prior': wan_err is None,
                    'dist_band_wan': round(dist_band, 2),
                    'dist_rel_wan': round(dist_rel_wan, 2) if dist_rel_wan is not None else None,
                    'reason': '离档界不到半宽' if near_band else '离 1.35 线不到半宽' if lower else '离同定位一半线或 1.35 线不到半宽' if by_role else '离0.65/1.35线不到半宽',
                    'side': 'in' if in_band else 'out',  # 中位在区间里还是区间外：两种碰线要分开看
                })
    outliers_relative.sort(key=lambda x: -x['ratio'])
    outliers_band.sort(key=lambda x: -x['peak_wan'])
    borderline_a.sort(key=lambda x: x['actor'])
    very_low.sort(key=lambda x: x['x_band_low'])
    role_low.sort(key=lambda x: x['ratio'])
    whole_rows = sorted(({'actor': i['actor'], 'tier': i['tier'], 'peak_wan': i['peak_wan'], 'whole_avg_wan': to_wan(i['whole_avg']), 'whole_max_wan': to_wan(i['whole_max']), 'whole_skill': i['whole_skill'], 'whole_name': i['whole_name'], 'whole_n': i['whole_n'], 'whole_wins': i['whole_wins'],
                          'x_avg': round(i['whole_avg'] / i['peak_median'], 2), 'x_max': round(i['whole_max'] / i['peak_median'], 2)}
                         for i in actors_summary.values() if i['whole_avg'] and i['peak_median'] and i['whole_max'] > i['peak_max'] * 1.05), key=lambda x: -x['x_avg'])

    # 理论上限：不管学没学、放不放得出硬量的最高招。比基线高出三成以上的、基线只是「至少这么多」的列出来给人看，不进判线
    cap_rows = sorted(({'actor': i['actor'], 'tier': i['tier'], 'peak_wan': i['peak_wan'], 'cap_wan': to_wan(i['cap_peak_median']), 'x_cap': round(i['cap_peak_median'] / i['peak_median'], 2),
                        'cap_skill': i['cap_skill'], 'cap_learned': i['cap_learned'], 'base_from': i['base_from']}
                       for i in actors_summary.values() if i['cap_peak_median'] and i['peak_median'] and (i['lower_bound'] or i['cap_peak_median'] > i['peak_median'] * 1.3)), key=lambda x: -x['x_cap'])

    # 自己一招都放不出的：没有基线，不拿硬放的顶替，不进中位、不判线
    no_base = [{'actor': i['actor'], 'tier': i['tier'], 'n': i['n_no_base'], 'n_seeds': i['n_seeds'], 'cap_wan': to_wan(i['cap_peak_median']), 'cap_skill': i['cap_skill'], 'cap_learned': i['cap_learned']}
               for i in actors_summary.values() if i['n_no_base']]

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
    stun = set(manifest.get('stun', []))   # 会自晕的人：不进代表人的中位，分格单列一栏 stun
    boss_rep_by_actor = collections.defaultdict(list)
    boss_by_cell = collections.defaultdict(list)
    shield_rows = []
    nanoha_boss_rows = []
    t945_rows = []
    for r in group_b_rows:
        st = str(r.get('suite', 'rep'))
        df = str(r.get('diff', 'lianyu'))
        fl = int(r.get('floor', 0) or 0)
        cell = f"{'stun' if st == 'rep' and r['focus'] in stun else st}|{df}|{fl}"
        if r['focus'] not in support:  # 纯奶纯辅坐的是输出位，混进来会把调怪用的胜率和伤害中位拉低；他们在 4.3 节单列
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

    split_by = collections.defaultdict(list)
    for r in group_b_rows:
        split_by[(r['suite'], r['diff'], r['case'], r['floor'], (r.get('stand') or {}).get('squad', ''))].append(r)   # case 里带着人、哪条符文开还是关、奈叶哪种组合
    split_cells = {'|'.join(map(str, k)): v for k, v in ((k, SPEC.pool_split(rs, rs[0]['focus'])) for k, rs in sorted(split_by.items(), key=str)) if v}

    # 符文之语逐条：同种子开÷关，逐对算倍率再取中位；胜负、回合一起列
    rune_by = collections.defaultdict(dict)
    for r in group_b_rows:
        if r['suite'] == 'rune':
            rune_by[r['rune'], r['floor']][r['seed'], r['rune_on']] = r
    rune_pairs = []
    for (rid, fl), got in sorted(rune_by.items()):
        both = [(got[sd, True], got[sd, False]) for sd, on in sorted(got) if on and (sd, False) in got]
        if both:
            rs = lambda k: [a[k] / b[k] for a, b in both if b[k] > 0]   # 关着那场他一点没打出来的，除不出倍率
            mid = lambda v: round(statistics.median(v), 3) if v else None
            ons = [a for a, _ in both]
            rune_pairs.append({'rune': rid, 'floor': fl, 'actor': ons[0]['focus'], 'n': len(both), 'n_ratio': len(rs('focus_dpt')), 'ratio': mid(rs('focus_dpt')), 'ratio_err_95': err_half_95(rs('focus_dpt')),
                               'team_ratio': mid(rs('team_dpt')), 'turns': round(statistics.median(a['turns'] - b['turns'] for a, b in both), 1), 'wins': [sum(a['won'] for a in ons), sum(b['won'] for _, b in both)],
                               'casts': sum(a['rune_casts'] for a in ons), 'fired': dict(sum((collections.Counter(a['rune_fired']) for a in ons), collections.Counter())),
                               'used': any(a['rune_casts'] or a['rune_fired'] for a in ons)})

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
        ratios = [float(r['ratio']) for r in rs if is_num(r.get('ratio'))]
        plain_ratios = [float(r['plain_ratio']) for r in rs if is_num(r.get('plain_ratio'))]
        cap_line = float(rs[0].get('cap_line', 1.15))
        # 比同类的三种下场：peer＝主攻一致的同类、每件都存了数，可以判；none＝没有同类，不可比；stale＝T890 返修 1 之前量的，分母混了主攻，待重算
        basis = '' if st not in PEER_SUITES else 'none' if any(r['denom_mode'] == 'no_peer' for r in rs) else 'peer' if all('peer_vals' in r for r in rs) else 'stale'
        rmed = median_or_none(ratios)
        rerr = err_half_95(ratios)
        pmed = median_or_none(plain_ratios)
        over = (rmed is not None and rmed > cap_line + SPEC.CAP_EPS) if basis in ('', 'peer') else None  # None＝现在不能判
        over_line_ledger.append({
            'suite': st, 'key': key, 'denom_mode': rs[0].get('denom_mode', 'unknown'),
            'n_seeds': len(rs), 'seeds': [r.get('seed') for r in rs],
            'ratio_median': rmed, 'ratio_err_95': rerr,
            'ratio_seeds': [round(x, 3) for x in ratios],
            'plain_ratio_median': pmed,
            'cap_line': cap_line, 'over_line': over,
            'over_by': round(rmed / cap_line - 1, 3) if over else None,  # 比线高几成；只说明差多少，不是该乘的系数
            'peer_basis': basis, 'main': rs[0].get('main'), 'peers': rs[0].get('peers'), 'peer_vals': {r['seed']: r['peer_vals'] for r in rs if 'peer_vals' in r},
            'contaminated': any(r.get('aborted', '') not in ('', None, False) or r.get('err', '') not in ('', None, False) for r in rs),
        })
        if rmed is not None and over is not None:
            eff_err = rerr if rerr is not None else round(rmed * 0.09, 3)
            if abs(rmed - cap_line) < eff_err:  # 几个种子一个样（误差 0）就是分得清，压在线上也不用补
                borderline_d.append({
                    'suite': st, 'key': key, 'n_seeds': len(rs),
                    'ratio_median': rmed, 'cap_line': cap_line,
                    'err': eff_err, 'err_is_prior': rerr is None,
                    'dist': round(abs(rmed - cap_line), 3), 'side': 'out' if over else 'in',
                })
    over_line_ledger.sort(key=lambda x: -(x['ratio_median'] or 0.0))

    # 10. 组 C 配对汇总（同种子配对误差）
    by_c = collections.defaultdict(list)
    for r in group_c_rows:
        by_c[(str(r.get('suite', '')), str(r.get('case', r.get('actor', ''))))].append(r)
    group_c_summary = []
    for (st, ck), rs in sorted(by_c.items()):
        ratios = [float(r['ratio']) for r in rs if is_num(r.get('ratio'))]
        group_c_summary.append({
            'suite': st, 'case': ck, 'n_seeds': len(rs), 'wrong_scene': wrong_scene('C', rs[0]),
            'ratio_median': median_or_none(ratios), 'ratio_err_95': err_half_95(ratios),
            'ratio_seeds': [round(x, 3) for x in ratios],
            'contaminated': any(r.get('aborted', '') not in ('', None, False) or r.get('err', '') not in ('', None, False) for r in rs),
        })
        excluded = c_exclusions.get((st, ck), [])
        if excluded:
            immunities = [row['seed'] for row in excluded if row['reason'] == 'immune']
            group_c_summary[-1].update(n_seeds_total=len(rs) + len(excluded),
                                       excluded=sorted(excluded, key=lambda row: row['seed']), immune_seeds=sorted(immunities))
            if immunities:
                group_c_summary[-1]['ratio_median_with_immune'] = median_or_none(ratios + [0.0] * len(immunities))

        group_c_summary[-1].update({k: median_or_none([r.get(k) for r in rs]) for k in ('team_ratio', 'taken_ratio')},
                                   metric=rs[0].get('metric', 'dpt'), reading=READINGS.get(ck, ''), net_gain=ck not in READINGS,
                                   on_dpt=median_or_none([r.get('on_dpt') for r in rs]), off_dpt=median_or_none([r.get('off_dpt') for r in rs]), triggers_median=median_or_none([r.get('trigger_count') for r in rs]))

    # 齐格鲁德「攒着」那格的正经读法：攒着戴 ÷ 照常不戴，同种子配
    c27 = {pol: {r['seed']: r for r in by_c.get(('b3b', 'b3b_27_' + pol), [])} for pol in ('std', 'hold')}
    vs_std = [r['on_dpt'] / c27['std'][sd]['off_dpt'] for sd, r in c27['hold'].items() if c27['std'].get(sd, {}).get('off_dpt')]
    for g in group_c_summary:
        if g['case'] == 'b3b_27_hold':
            g['vs_std_median'], g['vs_std_err_95'] = median_or_none(vs_std), err_half_95(vs_std)

    # 11. 判不准的：组 B 看本人（没有本人就看全队）每回合伤害，组 C 看倍率，误差半宽超过一成就要补；需要的总种子数按这批的离散算
    def unclear(vals):
        vals = [float(v) for v in vals if is_num(v)]
        if len(vals) < 2 or statistics.mean(vals) <= 0:
            return None
        rel = 1.96 * statistics.stdev(vals) / statistics.mean(vals)
        return None if rel / math.sqrt(len(vals)) <= CLEAR_PCT else {
            'n_seeds': len(vals), 'err_pct': round(100 * rel / math.sqrt(len(vals)), 1), 'need_seeds': min(REFILL_MAX, math.ceil((rel / CLEAR_PCT) ** 2))}

    borderline_c, borderline_b = [], []
    for (st, ck), rs in sorted(by_c.items()):
        u = unclear([r.get('ratio') for r in rs])
        if u and not wrong_scene('C', rs[0]):
            borderline_c.append({'suite': st, 'case': ck, 'actor': rs[0].get('actor'), **u})
    by_b = collections.defaultdict(list)
    for r in (x for x in group_b_rows if x['suite'] != 'rune'):   # 符文之语看配对倍率，不按单边判准不准
        by_b[TABLES['B'][2](r)].append(r)
    for rid, rs in sorted(by_b.items()):
        focus = int(rs[0].get('focus') or 0)
        k = 'heal_per_turn' if focus in support else 'focus_dpt' if focus > 0 else 'team_dpt'
        u = unclear([r.get(k) for r in rs])
        if u:
            borderline_b.append({'suite': rs[0].get('suite'), 'id': rid, 'actor': int(rs[0].get('focus') or 0), 'floor': rs[0].get('floor'), **u})

    # 补种子命令：拆片、时限由 重量台子.py 按人数自动算；名字带起始种子，补第二轮不撞名
    tool = 'python3 03_再刷重制_Godot/07_开发环境/重量台子.py'
    csv = lambda xs: ','.join(str(x) for x in sorted(set(xs)))
    refill_commands, refill_capped = [], []

    def refill(xs, rows, id_of, upto, command):
        """判不准的项从自己已有的最后一个种子往后补；补到 REFILL_MAX 还判不准就不再补，写明。"""
        ids = {id_of(x) for x in xs}
        have = collections.defaultdict(int)
        for r in rows:
            if id_of(r) in ids:
                have[id_of(r)] = max(have[id_of(r)], r['seed'])
        refill_capped.extend(str(i) for i in sorted(ids, key=str) if have[i] >= REFILL_MAX)
        groups = collections.defaultdict(list)
        for x in xs:
            if have[id_of(x)] < REFILL_MAX:
                groups[have[id_of(x)] + 1].append(x)
        for s0, part in sorted(groups.items()):
            refill_commands.append(command(part, s0, min(REFILL_MAX, max(s0, upto(part, s0)))))

    need = lambda part, s0: max(x['need_seeds'] for x in part)
    refill(borderline_a, group_a_rows, lambda x: 'actor:%d' % x['actor'], lambda part, s0: s0 + 19,
           lambda part, s0, s1: f"{tool} A --cloud --name t1017-a-refill-s{s0} --sub roster --actors {csv(x['actor'] for x in part)} --seeds {s0}-{s1}")
    for suite in sorted({x['suite'] for x in borderline_b}):
        refill([x for x in borderline_b if x['suite'] == suite], [r for r in group_b_rows if r['suite'] == suite], lambda x: x.get('id') or TABLES['B'][2](x), need,
               lambda part, s0, s1: f"{tool} B --cloud --name t1017-b-refill-{suite}-s{s0} --suite {suite}"
               + (f" --actors {csv(x['actor'] for x in part)}" if suite in ('rep', 'shield') else '')
               + (f" --floors {csv(x['floor'] for x in part)}" if suite != 't945' else '') + f" --seeds {s0}-{s1}")
    for suite in sorted({x['suite'] for x in borderline_c}):
        refill([x for x in borderline_c if x['suite'] == suite], [r for r in group_c_rows if r['suite'] == suite], lambda x: f"{x['suite']}:{x['case']}", need,
               lambda part, s0, s1: f"{tool} C --cloud --name t1017-c-refill-{suite}-s{s0} --suite {suite}"
               + (f" --actors {csv(x['actor'] for x in part)}" if suite in ('b3b', 'aoe3') else '') + f" --seeds {s0}-{s1}")
    refill(borderline_d, group_d_rows, lambda x: f"{x['suite']}:{x['key']}", lambda part, s0: s0 + 9,
           lambda part, s0, s1: f"{tool} D --cloud --name t1017-d-refill-s{s0} --suite {csv(x['suite'] for x in part)} --only {csv(re.sub('_[13]foe$', '', x['key']) for x in part)} --seeds {s0}-{s1}")

    # 12. 给 T594（六维打分，仅代表人 rep，不含护盾专项）和 T608（调怪，按难度＋专项＋楼层分格）直读字段
    for_t594 = {}
    all_aids = sorted(set(by_actor.keys()) | set(boss_rep_by_actor.keys()))
    for aid in all_aids:
        a_info = actors_summary.get(str(aid), {})
        b_rs = boss_rep_by_actor.get(aid, [])
        for_t594[str(aid)] = {
            'actor': aid,
            'tier': a_info.get('tier'),
            'lower_bound': bool(a_info.get('lower_bound')),   # 真：下面的峰值是「至少这么多」，偏弱看首领实战（boss_*）
            'tier_median': tier_medians.get(a_info.get('tier'), {}).get('peak_median'),   # 主中位，不算「至少这么多」的人
            'tier_median_wan': tier_medians.get(a_info.get('tier'), {}).get('peak_wan'),
            'tier_median_all': tier_medians.get(a_info.get('tier'), {}).get('peak_median_all'),   # 含他们的，只作参考
            'tier_median_all_wan': tier_medians.get(a_info.get('tier'), {}).get('peak_wan_all'),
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
            'contaminated': bool(a_info.get('contaminated', False)) or any(('B', TABLES['B'][2](r)) in contaminated for r in b_rs),
        }

    lines_by = collections.defaultdict(list)
    for r in group_b_rows:
        if r['focus'] not in support:
            lines_by[f"{r['suite']}|{r['diff']}|{r['floor']}|{r['line']}"].append(r)
    wrong_by = collections.Counter((x['table'], x['suite'], x['floor'], x['why']) for x in wrong_rows)

    for_t608 = {
        'read_first': ['台子没有天平货（出伤 +10%、部分场次承伤 −10%），胜率、回合、剩血不拿来定难度',
                       '同一层四条线的首领血量不一样，调怪看 boss_by_line，别拿 boss_by_cell 的合并中位当每条线'],
        'excluded': [{'table': t, 'suite': su, 'floor': f, 'rows': n, 'why': why} for (t, su, f, why), n in sorted(wrong_by.items())],
        'boss_by_line': {k: {'n': len(rs), 'won': sum(r['won'] for r in rs), 'lost': sum(r['lost'] for r in rs), 'hp0_median': median_or_none([r['hp0'] for r in rs]),
                             'turns_median': median_or_none([r['turns'] for r in rs]), 'team_dpt_median': median_or_none([r['team_dpt'] for r in rs]),
                             'focus_dpt_median': median_or_none([r['focus_dpt'] for r in rs if r['focus'] > 0])} for k, rs in sorted(lines_by.items())},
        'tier_medians': tier_medians,
        'super_to_weak_ratio': super_to_weak,
        'boss_by_cell': boss_cell_summary,
        'split_by_focus': split_cells,
        't945_count': len(t945_rows),
        'pre_merge_missing': [x['code'] for x in anomalies['preflight_missing']],
    }

    has_defect = any(v for k, v in anomalies.items() if not (allow_pre_merge_preview and k in ('preflight_missing', 'pre_merge_allowed')))

    return {
        'ok': not has_defect,
        'has_preflight_missing': bool(anomalies['preflight_missing']) or bool(anomalies['pre_merge_allowed']),
        'counts': {
            'group_a_rows': len(group_a_rows),
            'group_a_actors': len(actors_summary),
            'group_b_rows': len(group_b_rows),
            'group_c_rows': len(group_c_rows),
            'wrong_scene_rows': len(wrong_rows),
            'group_d_rows': len(group_d_rows),
            'excluded_rows': n_excluded,
        },
        'anomalies': anomalies,
        'tier_medians': tier_medians,
        'super_to_weak_ratio': super_to_weak,
        'very_low': very_low,
        'role_low': role_low,
        'role_few': sorted(({'actor': i['actor'], 'tier': i['tier'], 'role': i['role'], 'peak_wan': i['peak_wan'], 'n_role': len(role_peaks[(i['tier'], i['role'])])} for i in actors_summary.values()
                            if 0 < len(role_peaks.get((i['tier'], i['role']), [])) < ROLE_MIN and not i['support'] and not i['lower_bound']), key=lambda x: x['actor']),
        'role_ref': role_ref,
        'lower_bound': sorted(i['actor'] for i in actors_summary.values() if i['lower_bound'] and i['peak_median'] is not None),
        'whole_cast': whole_rows,
        'rune_pairs': rune_pairs,
        'cap_rows': cap_rows,
        'no_base': no_base,
        'n_rows': [sum(len(r) for r in tables.values()) + n_excluded + len(immune_rows) + sum(map(len, c_exclusions.values())), sum(len(parse_seeds(v)) for t in manifest['rows'].values() for v in t.values())],
        'support_actors': support_rows,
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
        'immune_rows': immune_rows,
        'wrong_scene_rows': wrong_rows,
        'group_c_rows': group_c_rows,
        'borderline_need_more_seeds': {'group_a': borderline_a, 'group_b': borderline_b, 'group_c': borderline_c, 'group_d': borderline_d},
        'refill_commands': refill_commands,
        'refill_capped': refill_capped,
        'for_t594_six_dim': for_t594,
        'for_t608_foe_tune': for_t608,
    }


def low_line(s):
    """报告结尾和终端结尾都用这一句。"""
    return '极低、疑似少写零待核对 %d 人：' % len(s['very_low']) + ('、'.join('%d（%s，%s 万，本档下沿的 %s 倍、同档中位的 %s 倍）' % (
        x['actor'], TIER_LABEL[x['tier']], x['peak_wan'], x['x_band_low'], x['x_tier_median']) for x in s['very_low']) or '无')


def render_md(s):
    lines = ['# T984 / T890 全员重量汇总报告', '']
    least = lambda a: '（至少这么多）' if a in s['lower_bound'] else ''
    an = s['anomalies']
    status = '通过（全部作业格齐全、无缺种子、无重复、无单位异常、无中止/报错、无放行降级）' if s['ok'] else '发现数据缺陷（已逐条点名并退出非 0，未做任何默默剔除）'
    lines.append(f"- **完整度判定**：{status}")
    lines.append(f"- **样本计数**：组A {s['counts']['group_a_rows']} 条（{s['counts']['group_a_actors']} 人）｜组B {s['counts']['group_b_rows']} 条｜组C {s['counts']['group_c_rows']} 条｜组D {s['counts']['group_d_rows']} 条" + (f"｜另有 {s['counts']['excluded_rows']} 条坏行或重复行点名后没进统计" if s['counts']['excluded_rows'] else ''))
    lines.append('- **行数**：收到 %d 行，清单要 %d 行%s' % (*s['n_rows'], '' if s['n_rows'][0] == s['n_rows'][1] else '（对不上，看下面点名）'))
    lines.append('')

    lines.append('## 一、数据缺陷与异常点名清单（禁止默默剔除）')
    lines.append('')
    any_issue = False
    for label, key in [
        ('作业失败', 'failed_jobs'), ('作业 0 行', 'empty_jobs'), ('重复喂入', 'duplicate_rows'), ('整条没交', 'missing_rows'), ('缺种子', 'missing_seeds'),
        ('清单外', 'unknown_rows'), ('中止', 'aborted_rows'), ('报错', 'error_rows'), ('坏数值', 'bad_values'), ('单位像写错', 'unit_suspect_rows'),
        ('档位不对', 'tier_problems'), ('奈叶两格相同', 'nanoha_identical'), ('没有门禁记录', 'no_preflight'), ('门禁没过', 'preflight_failed'), ('带放行参数', 'pre_merge_allowed'), ('前置字段缺失', 'preflight_missing'),
    ]:
        for item in an[key]:
            any_issue = True
            lines.append(f"- **[{label}]** `{json.dumps(item, ensure_ascii=False)}`")
    if not any_issue:
        lines.append('- 无任何缺陷。')
    lines.append('')

    lines.append('## 二、三档中位（组 A，同时列原始数与等效万 ÷4000 及 T867 区间）')
    lines.append('')
    lines.append('| 档位 | 人数 | 单招峰值中位(原始) | 等效万(÷4000) | T867三档区间(万) | 主动普攻中位(等效万) | 连「至少这么多」的人一起(只作参考) |')
    lines.append('|---|---:|---:|---:|---|---:|---|')
    for t in ('super', 'strong', 'weak'):
        tm = s['tier_medians'][t]
        lo_w, hi_w = tm['t867_band_wan']
        lines.append(f"| {TIER_LABEL[t]} | {tm['n']} | {fmt_val_err(tm['peak_median'], tm['peak_err_95'])} | {fmt_val_err(tm['peak_wan'], tm['peak_wan_err_95'], '万')} | {lo_w:.0f}～{hi_w:.0f}万 | {tm['attack_peak_wan']}万 | {'同左' if tm['n_all'] == tm['n'] else '%d 人，%s 万' % (tm['n_all'], tm['peak_wan_all'])} |")
    lines.append(f"\n- 超强者 ÷ 弱者中位比：`{s['super_to_weak_ratio']}`")
    lines.append('')

    lines.append('## 三、重点单列名单（P3-1）')
    lines.append('')
    lines.append('| ID | 角色 | 档位 | 等效万(±筛查半宽) | 普攻等效万 | 攻速% | T867区间判定 | 相对同档中位 |')
    lines.append('|---:|---|---|---:|---:|---:|---|---:|')
    for r in s['spotlight_actors']:
        if not r['present']:
            lines.append(f"| {r['actor']} | {r['name']} | — | 缺失 | — | — | — | — |")
        else:
            ratio_cell = '—' if r['ratio_to_tier'] is None else f"{'≥' if least(r['actor']) else ''}{r['ratio_to_tier']}×"
            lines.append(f"| {r['actor']} | {r['name']}{least(r['actor'])} | {TIER_LABEL.get(r['tier'], r['tier'])} | {fmt_val_err(r['peak_wan'], r['peak_wan_err_95'], '万')} | {r['attack_peak_wan']}万 | {r['attack_speed_pct']} | {r['t867_band_status']} | {ratio_cell} |")
    lines.append('')

    if s['lower_bound']:
        lines += ['- 「至少这么多」：%s。这几个人只照固定次序试过几招，真能打的可能更高；同档、同定位中位都不算他们。低了不判、不据此说偏弱，偏弱看首领实战；高了照判。' % '、'.join(map(str, s['lower_bound'])), '']
    lines.append('## 四、离群名单（两种判法都出：T867 三档区间 + 同档中位 0.65×～1.35×）')
    lines.append('')
    lines.append('### 4.0 极低／疑似少写零待核对（低于本档下沿三分之一，或低于同档中位 0.25×；从低到高）')
    lines.append('')
    if not s['very_low']:
        lines.append('- 无。')
    else:
        lines.append('| 角色ID | 档位 | 等效万 | ÷本档下沿 | ÷同档中位 | 最高那招 | 逐种子(原始) | 异常标记 |')
        lines.append('|---:|---|---:|---:|---:|---:|---|---|')
        for o in s['very_low']:
            lines.append(f"| **{o['actor']}** | {TIER_LABEL[o['tier']]} | {o['peak_wan']}万 | {o['x_band_low']}× | {o['x_tier_median']}× | {o['best_skill']} | `{o['peak_seeds']}` | {'有缺陷' if o['contaminated'] else '正常'} |")
    lines.append('')
    lines.append('### 4.1 按 T867 三档区间（' + ' / '.join('%s %.0f～%.0f万' % (TIER_LABEL[t], *s['tier_medians'][t]['t867_band_wan']) for t in ('super', 'strong', 'weak')) + '）')
    if not s['outliers_band']:
        lines.append('- 无越界角色。')
    else:
        lines.append('| 角色ID | 档位 | 等效万(±筛查半宽) | 区间(万) | 方向 | 原始中位 | 证据 | 异常标记 |')
        lines.append('|---:|---|---:|---|---|---:|---|---|')
        for o in s['outliers_band']:
            lines.append(f"| {o['actor']}{least(o['actor'])} | {TIER_LABEL[o['tier']]} | {fmt_val_err(o['peak_wan'], o['peak_wan_err_95'], '万')} | {o['band_wan'][0]:.0f}～{o['band_wan'][1]:.0f} | {o['side']} | {o['peak_median']} | {'稳' if o['steady'] else '不稳，先补种子'} | {'有缺陷' if o['contaminated'] else '正常'} |")
    lines.append('')
    lines.append('### 4.2 按同档中位相对线（>1.35× 或 <0.65×）')
    if not s['outliers_relative']:
        lines.append('- 无相对离群角色。')
    else:
        lines.append('| 角色ID | 档位 | 等效万(±筛查半宽) | 同档中位(万) | 倍数 | 方向 | 异常标记 |')
        lines.append('|---:|---|---:|---:|---:|---|---|')
        for o in s['outliers_relative']:
            lines.append(f"| {o['actor']}{least(o['actor'])} | {TIER_LABEL[o['tier']]} | {fmt_val_err(o['peak_wan'], o['peak_wan_err_95'], '万')} | {o['tier_median_wan']}万 | {o['ratio']}× | {o['side']} | {'有缺陷' if o['contaminated'] else '正常'} |")
    lines.append('')

    lines.append('### 4.2.1 辅助、坦克偏低（只跟同档同定位的中位比，低于一半才列；不拿输出的下限比）')
    if not s['role_low']:
        lines.append('- 无。')
    else:
        lines.append('| 角色ID | 档位 | 定位 | 等效万 | 同档同定位中位(万) | 参与比的人数 | 倍数 | 最高那招 | 异常标记 |')
        lines.append('|---:|---|---|---:|---:|---:|---:|---:|---|')
        for o in s['role_low']:
            lines.append(f"| {o['actor']} | {TIER_LABEL[o['tier']]} | {o['role']} | {o['peak_wan']}万 | {o['role_median_wan']}万 | {o['n_role']}{'（小样本）' if o['small'] else ''} | {o['ratio']}× | {o['best_skill']} | {'有缺陷' if o['contaminated'] else '正常'} |")
    if s['role_few']:
        lines.append('- 同档同定位不足 %d 人、不判只列数：' % ROLE_MIN + '、'.join('%d（%s%s共 %d 人，%s 万）' % (o['actor'], TIER_LABEL[o['tier']], o['role'], o['n_role'], o['peak_wan']) for o in s['role_few']) + '。要人看，不等于没问题。')
    for o in s['role_ref']:
        lines.append('- %s%s：不算「至少这么多」的 %d 人，中位 %s%s；连他们一起 %d 人，中位 %s 万，只作参考。' % (
            TIER_LABEL[o['tier']], o['role'], o['n'], '无' if o['median_wan'] is None else '%s 万' % o['median_wan'], '（不足 %d 人，不判偏低）' % ROLE_MIN if o['n'] < ROLE_MIN else '', o['n_all'], o['median_all_wan']))
    lines.append('')
    lines.append('### 4.2.2 整次（招本身＋自动追加的招；只列最高比单招高 5% 以上的人）')
    lines.append('- 判线、判离群只看单招。均值、最高、招名都是选定那一招的；最高是采样里抽中最多的一次，只作参考，不当常规。')
    if not s['whole_cast']:
        lines.append('- 无，或这批没有整次两栏。')
    else:
        lines.append('| 角色ID | 档位 | 单招等效万 | 整次均值(万) | ÷单招 | 整次最高(万) | ÷单招 | 选定的招 | 样本数 | 各种子选了谁 |')
        lines.append('|---:|---|---:|---:|---:|---:|---:|---|---:|---|')
        for o in s['whole_cast']:
            lines.append(f"| {o['actor']}{least(o['actor'])} | {TIER_LABEL[o['tier']]} | {o['peak_wan']} | {o['whole_avg_wan']} | {o['x_avg']}× | {o['whole_max_wan']} | {o['x_max']}× | {o['whole_skill']} {o['whole_name']} | {o['whole_n']} | {'、'.join(f'{k}×{v}' for k, v in o['whole_wins'].items())} |")
    lines.append('')

    if s['no_base']:
        lines += ['### 4.2.2.1 无可用基线（开场一招都放不出；不进中位、不判线，下面是硬量的上限，不能当他的强度）', '', '| 角色ID | 档位 | 放不出的种子 | 上限(万) | 上限那招 | 学会了没 |', '|---:|---|---:|---:|---|---|']
        lines += [f"| {o['actor']} | {TIER_LABEL[o['tier']]} | {o['n']}/{o['n_seeds']} | {o['cap_wan']} | {o['cap_skill']} {skill_name(o['cap_skill'])} | {'学会了' if o['cap_learned'] else '没学'} |" for o in s['no_base']] + ['']
    lines.append('### 4.2.3 理论上限（不管学没学、开场放不放得出，硬量的最高招；只列比基线高三成以上的和「至少这么多」的人，不进判线）')
    lines.append('- 学会了的：要攒资源、进形态才放得出，看实战。没学会的：是另一条路线，不能和这套配装算在一起。')
    if not s['cap_rows']:
        lines.append('- 无，或这批没有这一栏。')
    else:
        lines.append('| 角色ID | 档位 | 基线等效万 | 上限(万) | ÷基线 | 上限那招 | 学会了没 | 基线怎么来的 |')
        lines.append('|---:|---|---:|---:|---:|---:|---|---|')
        for o in s['cap_rows']:
            lines.append(f"| {o['actor']}{least(o['actor'])} | {TIER_LABEL[o['tier']]} | {o['peak_wan']} | {o['cap_wan']} | {o['x_cap']}× | {o['cap_skill']} {skill_name(o['cap_skill'])} | {'学会了' if o['cap_learned'] else '没学'} | {'、'.join(BASE_FROM[k] for k in o['base_from'])} |")
    lines.append('')

    lines.append('### 4.3 无直伤技（纯奶、纯辅；不进档位中位、不判线、不判离群，看治疗、护盾、增益）')
    lines.append('')
    if not s['support_actors']:
        lines.append('- 这批没有。')
    else:
        lines.append('| 角色ID | 档位 | 单招等效万 | 普攻等效万 | 首领实战场次 | 胜率 | 每回合治疗 | 自己盾峰值 | 全队有自己盾回合 | 队友伤害倍数 | 全队每回合伤害 |')
        lines.append('|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|')
        for o in s['support_actors']:
            cell = lambda k: '没量' if o[k] is None else o[k]
            lines.append(f"| {o['actor']}{least(o['actor'])} | {TIER_LABEL[o['tier']]} | {o['peak_wan']}万 | {o['attack_peak_wan']}万 | {o['b_rows']} | {cell('win_rate')} | {cell('heal_per_turn')} | {cell('max_shield')} | {cell('self_team_shield_turns')} | {cell('mates_ratio')} | {cell('team_dpt')} |")
        lines.append('')
        lines.append('- 队友伤害倍数（增益）：同一套队友、同一层，队友每回合伤害 ÷ 直伤代表人场次里队友的中位；1 表示没带来增益。')
    lines.append('')

    lines.append('## 五、首领实战分格汇总（组 B：按 难度＋专项＋楼层 分格，供 T608 调怪）')
    lines.append('')
    bc = s['for_t608_foe_tune']['boss_by_cell']
    if not bc:
        lines.append('- 暂无组 B 数据。')
    else:
        lines.append('| 专项 | 难度 | 楼层 | 场次 | 胜率 | 回合中位(±筛查半宽) | 全队DPT中位(±筛查半宽) | 单人DPT中位(±筛查半宽) | 阵亡中位 | 中止 |')
        lines.append('|---|---|---:|---:|---:|---:|---:|---:|---:|---:|')
        for cell, info in bc.items():
            lines.append(f"| {info['suite']} | {info['diff']} | {info['floor']} | {info['n']} | {info['win_rate']} | {fmt_val_err(info['turns_median'], info['turns_err_95'])} | {fmt_val_err(info['team_dpt_median'], info['team_dpt_err_95'])} | {fmt_val_err(info['focus_dpt_median'], info['focus_dpt_err_95'])} | {info['deaths_median']} | {info['aborted_count']} |")
    lines.append('')

    if s['wrong_scene_rows']:
        lines.append('**下面这些行站错了层，没进上面任何一格，也不进 T608、T594**（要修好台子补量）：' + '；'.join(f"{x['table']} 组 {x['suite']} {x['floor']} 层 {x['rows']} 行（{x['why']}）" for x in s['for_t608_foe_tune']['excluded']))
        lines.append('')
    cells = s['for_t608_foe_tune']['split_by_focus']
    if cells:
        nm = lambda k: PARAM_DOWN[int(k[1:])] if k[0] == 'b' else db_name('States', int(k)) or k
        pct = lambda v: f'{v * 100:.1f}%'
        lines += ['### 5.0 分账', '', '首领出手＝自己真出手的次数÷本该行动的次数（被控得没轮到也算本该行动）；场上事件强制它放的招单列，不算在里面。减益在场的分母也是它。首领几栏只算首领自己，召唤出来、陪打的不算。即死只记有明确来源的；「疑似」是战报解释不到一半、又找不到来源的，已经算在前面几类里，只作提示，不许拿它去扣首领的伤害。', '',
                  '| 专项 | 难度 | 人／队、方案 | 楼层 | 队型 | 场次 | 敌人掉血 普通／即死／回合末 | 疑似 | 首领出手 | 事件强制（顶掉自己几格） | 本人没出手的回合 | 减益在场（前五） | 挂上／刷新／挡掉／没掷中／被清／到期 |', '|---|---|---|---:|---|---:|---|---:|---:|---:|---:|---|---|']
        for cell, x in cells.items():
            su, df, who, fl, squad = cell.split('|')
            f, tot = x['foe_loss'], collections.Counter()
            for v in x['put'].values():
                tot.update(v)
            lines.append(f"| {su} | {df} | {who} | {fl} | {SPEC.SQUADS.get(squad, squad)} | {x['n']} | {pct(f['n'])}／{pct(f['i'])}／{pct(f['e'])} | {pct(x['suspect'])} | {x['boss_act']}/{x['boss_can']} | {x['boss_forced']}（{x['boss_forced_took']}） | {x['seal'].get('stuck', 0)}/{x['seal'].get('turns', 0)} | "
                         + '、'.join(f'{nm(k)} {pct(v)}' for k, v in list(x['cover'].items())[:5]) + ' | ' + '／'.join(str(tot[k]) for k in ('add', 'again', 'immune', 'miss', 'gone', 'out')) + ' |')
        lines.append('')
    if s['rune_pairs']:
        lines += ['### 5.0.1 符文之语逐条开关（同种子配对）', '', '| 编号 | 持有人 | 楼层 | 对数（算得出倍率的） | 本人伤害 开÷关(±筛查半宽) | 全队伤害 开÷关 | 回合差 | 胜场 开／关 | 对应的招放了几次 | 招牌触发 |', '|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|']
        for x in s['rune_pairs']:
            lines.append(f"| {x['rune']} | {x['actor']} | {x['floor']} | {x['n']}（{x['n_ratio']}） | {fmt_val_err(x['ratio'], x['ratio_err_95']) if x['n_ratio'] else '算不出：关着时他没打出伤害'} | {x['team_ratio']} | {x['turns']} | {x['wins'][0]}／{x['wins'][1]} | {x['casts']} | "
                         + (json.dumps(x['fired'], ensure_ascii=False) if x['fired'] else '—' if x['used'] else '没用上，比值不算数') + ' |')
        lines.append('')
    if s['shield_special']:
        lines.append('### 5.1 屠苏／璇 13 级护盾专项（独立列出，不混入 T594 代表人）')
        lines.append('')
        lines.append('| 角色ID | 楼层 | 场次 | 回合中位 | 自己盾回合中位 | 全队自己盾回合中位 | 自己盾峰值中位 | 护盾来源 |')
        lines.append('|---:|---:|---:|---:|---:|---:|---:|---|')
        for r in s['shield_special']:
            lines.append(f"| {r['actor']} | {r['floor']} | {r['n']} | {r['turns_median']} | {r['self_shield_turns_median']} | {r['self_team_shield_turns_median']} | {r['max_self_shield_median']} | `{','.join(r['shield_sources'])}` |")
        lines.append('')

    lines.append('## 六、队伍增益、批 3B 专属、深渊六式、三敌（组 C，同种子配对）')
    lines.append('')
    if not s['group_c_summary']:
        lines.append('- 暂无组 C 数据。')
    else:
        if any('immune_seeds' in r and r['immune_seeds'] for r in s['group_c_summary']):
            lines += ['深渊六式的目标随种子抽抗性。非免疫中位与计入免疫零值的中位都列在条目下。', '']
        lines.append('| 子集 | 条目 | 看什么 | 种子 | 倍率中位(±筛查半宽) | 全队伤害 | 我方受伤 | 触发中位 | 逐种子 | 异常标记 | 能不能当专属净增幅 |')
        lines.append('|---|---|---|---:|---:|---:|---:|---:|---|---|---|')
        dash = lambda v, u='': '—' if v is None else f'{v}{u}'
        for r in s['group_c_summary']:
            lines.append(f"| {r['suite']} | `{r['case']}` | {'治疗' if r['metric'] == 'heal' else '伤害'} | {r['n_seeds']} | {fmt_val_err(r['ratio_median'], r['ratio_err_95'], '×')} | "
                         f"{dash(r['team_ratio'], '×')} | {dash(r['taken_ratio'], '×')} | {dash(r['triggers_median'])} | `{r['ratio_seeds']}` | {'有缺陷' if r['contaminated'] else '正常'} | {'错误场景，待补量' if r['wrong_scene'] else '能' if r['net_gain'] else '不能，见下'} |")
        for cid in sorted({x['id'] for x in s['immune_rows']}):
            xs = [x for x in s['immune_rows'] if x['id'] == cid]
            left = next((r['n_seeds'] for r in s['group_c_summary'] if 'b3b:' + r['case'] == cid), 0)
            seeds = '、'.join('%d（免疫属性 %s）' % (x['seed'], '、'.join(map(str, x['immune']))) for x in sorted(xs, key=lambda x: x['seed']))
            lines += ['', f"- **属性全免疫，不可比**：{xs[0]['actor']} 号 `{cid}`，种子 {seeds}。首领免疫他这几场放出来的每一招伤害，戴不戴都是 0。这一格只剩 {left} 个有效种子，中位只用这 {left} 个。"]
        for r in s['group_c_summary']:
            if r.get('excluded'):
                ids = {'immune': '免疫', 'unpaired': '受击轨迹不成对', 'zero_denominator': '自带招为 0'}
                evidence = '、'.join(f"{v['seed']}（{ids[v['reason']]}）" for v in r['excluded'])
                lines += ['', f"- `{r['case']}` 保留 {r['n_seeds']}／{r['n_seeds_total']} 个种子。剔除 {evidence}。"]
                if r.get('immune_seeds'):
                    lines.append(f"  {len(r['immune_seeds'])}／{r['n_seeds_total']} 个种子免疫。非免疫中位 {r['ratio_median']}×，计入免疫零值的中位 {r['ratio_median_with_immune']}×。")
            if r['reading']:
                more = f"；攒着戴 ÷ 照常不戴 {fmt_val_err(r['vs_std_median'], r['vs_std_err_95'], '×')}" if 'vs_std_median' in r else ''
                lines += ['', f"- `{r['case']}` 怎么读：{r['reading']}。倍率 {r['ratio_median']}×、全队伤害 {r['team_ratio']}×、本人伤害 戴 {r['on_dpt']}／不戴 {r['off_dpt']}、我方受伤 {r['taken_ratio']}×{more}。不当专属净增幅，不套 115% 线。"]
    lines.append('')

    lines.append('## 七、武器／装备／书特效超线总账（组 D，判超线只看「倍率」那栏；整套附加对白板＝特效、词条、暴击命中这些全拿掉再比，不是特效净增）')
    lines.append('')
    if not s['over_line_ledger']:
        lines.append('- 暂无组 D 数据。')
    else:
        lines.append('| 子集 | 条目 | 分母口径 | 种子 | 倍率(±筛查半宽) | 整套附加对白板 | 线 | 判定 | 比线高 | 逐种子 |')
        lines.append('|---|---|---|---:|---:|---:|---:|---|---:|---|')
        for r in s['over_line_ledger']:
            lines.append(f"| {r['suite']} | `{r['key']}` | {r['denom_mode']} | {r['n_seeds']} | {fmt_val_err(r['ratio_median'], r['ratio_err_95'], '×')} | {r['plain_ratio_median']}× | {r['cap_line']}× | { {'none': '没有同类，不可比', 'stale': '旧分母，待重算'}.get(r['peer_basis']) or ('超线' if r['over_line'] else '正常')} | {'—' if r['over_by'] is None else format(r['over_by'], '.0%')} | `{r['ratio_seeds']}` |")
    lines.append('')

    lines.append('## 八、判不准名单与补种子命令')
    lines.append('')
    ba = s['borderline_need_more_seeds']['group_a']
    bb = s['borderline_need_more_seeds']['group_b']
    bc = s['borderline_need_more_seeds']['group_c']
    bd = s['borderline_need_more_seeds']['group_d']
    if not (ba or bb or bc or bd):
        lines.append('- 当前无边界模糊项。')
    else:
        if ba:
            for side, what in (('out', '中位已在区间外'), ('in', '中位还在区间里')):
                xs = [x for x in ba if x['side'] == side]
                lines.append(f"- 组 A 碰线、{what}（{len(xs)} 人）：" + ('、'.join(f"{x['actor']}({x['peak_wan']}±{x['err_wan']}万,{x['reason']})" for x in xs) or '无'))
        if bb:
            lines.append(f"- 组 B 半宽超过一成（{len(bb)} 格）：" + '、'.join(f"{x['id']}(±{x['err_pct']}%，要 {x['need_seeds']} 个种子)" for x in bb))
        if bc:
            lines.append(f"- 组 C 半宽超过一成（{len(bc)} 项）：" + '、'.join(f"{x['suite']}:{x['case']}(±{x['err_pct']}%，要 {x['need_seeds']} 个种子)" for x in bc))
        if bd:
            lines.append(f"- 组 D 判不准（{len(bd)} 项）：" + '、'.join(f"{x['suite']}:{x['key']}({x['ratio_median']}±{x['err']}× vs {x['cap_line']}×)" for x in bd))
        lines.append('')
        lines.append('### 补种子命令（仅对上述边界模糊项补跑）')
        for cmd in s['refill_commands']:
            lines.append(f'- `{cmd}`')
        if s['refill_capped']:
            lines.append(f"- 已达上限（{REFILL_MAX} 个种子）不再补，照现有误差读：" + '、'.join(s['refill_capped']))
    lines += ['', '## 九、结尾点名', '', '- ' + low_line(s), '']
    return '\n'.join(lines) + '\n'


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('files', nargs='+', help='组 A/B/C/D 的 JSON 或云端 merged.json')
    ap.add_argument('--plan', default='', help='重量台子.py plan --out-json 导出的核对清单（不给就按内置全量清单核）')
    ap.add_argument('--allow-pre-merge-preview', action='store_true', help='只用来走通：放过「带放行参数」和前置字段缺失')
    ap.add_argument('--immune', default=str(IMMUNE_FILE), help='批 3B 首领免疫表，可带 C 组实测后定下的剔除清单')
    ap.add_argument('--old-stand', action='store_true', help='只收 T1017 之前、没写站位的旧表：单独出一份标明旧站位的报告；新表一律不许混进来，反过来也一样')
    ap.add_argument('--out-md', default='')
    ap.add_argument('--out-json', default='')
    a = ap.parse_args(argv)

    if a.plan:
        manifest = json.loads(Path(a.plan).read_text(encoding='utf-8'))
    else:
        import 重量台子
        manifest = 重量台子.build_manifest()

    docs, job_anomalies = unwrap_inputs(a.files)
    summary = aggregate(docs, job_anomalies, manifest, a.allow_pre_merge_preview, load_immune(a.immune), a.old_stand)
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
    print('[重量汇总] ' + low_line(summary))
    return 0 if summary['ok'] else 1


if __name__ == '__main__':
    sys.exit(main())
