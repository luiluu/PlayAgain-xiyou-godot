"""血量弹性（T992 返修2）：掉血逐条拆不开的格，直接量「血量表管不管得住回合数」。只算数，不起 Godot；由 调怪验场.py 调用。

同队同种子把敌人开场血乘 0.8、1、1.25 各打一遍，取打掉同样几成血要的我方行动数 N，弹性 ＝ ln(N 比) ÷ ln(血量比)。
每回合掉血 ＝ 常数 ＋ 比例 p × 开场血、N 回合打死时，弹性 ＝ 1 − pN。掉血过半那条线数的是目标回合 T 内的 pT（跟血多厚无关），
所以打的时候先把血调到差不多 T 回合打死，弹性低于 0.5 就是过半；实际回合跟 T 对不齐的，按 份额 × T/N 折一下再判。
输入一行 ＝ tune_field.gd --elastic 的一行：{scale, aim: T, turns: N, enrage, runs: [{k, h, won, turns, units, curve: [[行动数, 净掉血, 其中回血, 在场编号], …]}, … 三档]}
"""
import math
import statistics as st

LINE = 0.5
KS = (0.8, 1.0, 1.25)
LR = math.log(KS[2] / KS[0])
LEVELS = (1.0, 0.75, 0.5)   # 量到打掉几成血；打不死的退一级，不到一半不量
LOOKS = (6, 12, 18)         # 种子数一批批加，最多看三次
ALPHA = 0.05 / len(LOOKS)   # 看三次就把 5% 分成三份，免得多看几眼把假的看成真的
MIN_ACTS = 9                # 低血那档不到 9 次行动（四人队两回合多一点）取整太粗，不量


def t_quant(p, df):
    """学生 t 分位数，二分数值积分"""
    c = math.exp(math.lgamma((df + 1) / 2) - math.lgamma(df / 2)) / math.sqrt(df * math.pi)
    def cdf(x):
        n = 400
        h = x / n
        f = lambda u: c * (1 + u * u / df) ** (-(df + 1) / 2)
        return 0.5 + h / 3 * (f(0) + f(x) + sum((4 if i % 2 else 2) * f(i * h) for i in range(1, n)))
    lo, hi = 0.0, 200.0
    for _ in range(60):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if cdf(mid) < p else (lo, mid)
    return hi


def points(run):
    """累计（行动数, 净掉血）。打死的那一回合按伤害折成小数：剩血 ÷ 前三回合平均每回合掉血，再夹在「最后一击之前」和「最后一击」之间"""
    c, pts, n, lost = run['curve'], [(0.0, 0.0)], 0.0, 0.0
    for i, (acts, loss, _, _) in enumerate(c):
        if run['won'] and i == len(c) - 1:
            prev = [x for x in c[max(0, i - 3):i] if x[0] > 0]
            rate = sum(x[1] for x in prev) / sum(x[0] for x in prev) if prev else 0.0
            acts = min(max(loss / rate, acts - 1), acts) if rate > 0 else acts
        n, lost = n + acts, lost + loss
        pts.append((n, lost))
    return pts


def reach(pts, goal):
    """第一次掉到 goal 时用了几次行动；没掉到返回 None"""
    for (n0, a), (n1, b) in zip(pts, pts[1:]):
        if b >= goal * (1 - 1e-9):
            return n0 + (n1 - n0) * max(0.0, goal - a) / (b - a) if b > a else n1
    return None


def goal(run, x):
    """打死的，x＝1 时照实际掉的血（召唤、换形态的血也要打掉）"""
    return x * (points(run)[-1][1] if run['won'] else run['h'])


def got(run, x):
    return reach(points(run), goal(run, x))


def seen(run, n):
    """用掉 n 次行动之前见过哪些敌人编号；血量一改多出、少掉一个就是转阶段或召唤对不上"""
    out, used = {u[0] for u in run['units'] if u[1] == 0}, 0.0
    for i, (acts, _, _, ids) in enumerate(run['curve']):
        if used > n:
            break
        out |= set(ids) | {u[0] for u in run['units'] if u[1] <= i + 1}
        used += acts
    return out


def shape_of(run, x):
    """掉血曲线的形状：从六成多打到头，ln(行动数比) ÷ ln(掉血比)。匀速 1，越打越疼小于 1，开场猛后面疲大于 1。
    几只怪一起挨群攻的，死一只就少掉一份，这种疲是跟着血量走的、不算数：把每回合掉血除以回合初在场只数再算一遍，取小的"""
    def slope(pts, goal_):
        a, b = reach(pts, goal_ * KS[0] / KS[2]), reach(pts, goal_)
        return math.log(max(b, a + 1e-6) / a) / LR if a and b else 1.0
    end, pts = got(run, x), points(run)
    raw = slope(pts, goal(run, x))
    alive, per, total = max(1, sum(u[1] == 0 for u in run['units'])), [(0.0, 0.0)], 0.0
    for (n0, a), (n1, b), c in zip(pts, pts[1:], run['curve']):
        part = min(1.0, (end - n0) / (n1 - n0)) if n1 > n0 else 1.0
        total += (b - a) * part / alive
        per.append((min(n1, end), total))
        alive = max(1, len(c[3]))
        if n1 >= end:
            break
    return min(raw, slope(per, total)) if total > 0 else raw


def one(row, x):
    """一个种子：弹性、前后两段、曲线形状；censored＝血厚的那档没打到，行动数只知道「不止这么多」"""
    lo, mid, hi = sorted(row['runs'], key=lambda r: r['k'])
    n = [got(r, x) for r in (lo, mid, hi)]
    if n[0] is None:
        return None
    if n[0] < MIN_ACTS:
        return {'short': True}
    censored = n[1] is None or n[2] is None
    full = [v if v is not None else max(points(r)[-1][0], n[0]) for v, r in zip(n, (lo, mid, hi))]
    turns = [r['turns'] for r in (lo, mid, hi)]
    e = row.get('enrage') or 0
    shape = [shape_of(r, x) for r, v in zip((lo, mid, hi), n) if v is not None]
    return {'n': full, 'y': math.log(full[2] / full[0]) / LR, 'bend': (math.log(full[2] / full[1]) - math.log(full[1] / full[0])) / math.log(KS[2]),
            'shape': st.mean(shape), 'censored': censored, 'phase': len({frozenset(seen(r, v)) for r, v in zip((lo, mid, hi), full)}) > 1, 'enrage': bool(e) and min(turns) < e <= max(turns)}


def interval(vals, alpha=ALPHA):
    m = st.mean(vals)
    if len(vals) < 3:
        return m, -math.inf, math.inf
    w = t_quant(1 - alpha / 2, len(vals) - 1) * st.stdev(vals) / math.sqrt(len(vals))
    return m, m - w, m + w


def ratio(ys, es, alpha=ALPHA):
    """弹性 ÷ 曲线形状，刀切法给区间"""
    th, n = st.mean(ys) / st.mean(es), len(ys)
    if n < 3:
        return th, -math.inf, math.inf
    j = [(sum(ys) - a) / (sum(es) - b) for a, b in zip(ys, es)]
    w = t_quant(1 - alpha / 2, n - 1) * math.sqrt((n - 1) / n * sum((v - st.mean(j)) ** 2 for v in j))
    return th, th - w, th + w


def side(lo, hi):
    return 1 if lo > LINE else -1 if hi < LINE else 0


def judge(rows, limit=None):
    """→ {verdict: 3 没过半｜1 过半｜2 待判, why, more: 加种子有没有用, eps, lo, hi, …}。verdict 的编号跟 T538 试测一致。
    limit：这一档怪实际该几回合打完（杂兵 2 回合这种，比 T 短）。只拿来拦「过半」：打得比该打的久，份额会偏大"""
    base = {'n': len(rows), 'verdict': 2, 'more': False, 'eps': None, 'lo': None, 'hi': None}
    for x in LEVELS:
        got_ = [one(r, x) for r in rows]
        if all(got_) and sum(bool(g.get('censored')) for g in got_) * 3 <= len(got_):
            break
    else:
        return {**base, 'why': 'stuck'}   # 不到一半血就打不动了：怪回血比挨打多，或者人先倒
    if sum('short' in g for g in got_) * 3 > len(got_):
        return {**base, 'x': x, 'why': 'short'}
    got_ = [g for g in got_ if 'short' not in g]
    if len(got_) < 3:
        return {**base, 'x': x, 'more': True, 'why': 'seeds'}
    ys = [g['y'] for g in got_]
    eps, lo, hi = interval(ys)
    adj, alo, ahi = ratio(ys, [g['shape'] for g in got_])
    bend, blo, bhi = interval([g['bend'] for g in got_])
    scale = st.median(r['scale'] for r in rows)
    turns, aim = st.median(r['turns'] for r in rows), st.median(r['aim'] for r in rows)
    fold = lambda v, q: v if math.isinf(v) else 1 - (1 - v) * q
    out = {**base, 'x': x, 'eps': eps, 'lo': lo, 'hi': hi, 'sd': st.stdev(ys), 'adj': adj, 'alo': alo, 'ahi': ahi, 'bend': bend, 'scale': scale, 'turns': turns, 'aim': aim,
           'censored': sum(g['censored'] for g in got_)}
    for key in ('phase', 'enrage'):
        if sum(g[key] for g in got_) * 3 > len(got_):
            return {**out, 'why': key}
    if abs(bend) > LINE and blo * bhi > 0:
        return {**out, 'more': True, 'why': 'bend'}   # 两段弹性差得多：中间有门槛；种子少时也可能碰巧，先加种子
    a, b = side(lo, hi), side(alo, ahi)
    if a == 0 or b == 0:
        return {**out, 'more': True, 'why': 'straddle'}
    if a != b:
        return {**out, 'why': 'shape'}     # 低弹性是「越打越疼」造成的，或被开场爆发盖住，不是按比例扣血
    if a == -1:
        if out['censored']:
            return {**out, 'why': 'censored'}
        if fold(hi, min(1.0, (limit or aim) / turns)) >= LINE:
            return {**out, 'why': 'longer'}
        return {**out, 'verdict': 1, 'why': ''}
    if fold(lo, max(1.0, aim / turns)) <= LINE:
        return {**out, 'more': True, 'why': 'shorter'}
    return {**out, 'verdict': 3, 'why': ''}


WHY = {'stuck': '有的档连一半血都打不掉', 'short': '行动太少，取整太粗', 'seeds': '能用的种子不够', 'phase': '改血以后转阶段或召唤对不上', 'enrage': '有的档进了狂暴、有的没进',
       'bend': '两段弹性差太多，中间有门槛', 'straddle': '区间跨着 0.5', 'shape': '弹性和掉血曲线的形状说法不一（越打越疼或开场爆发）', 'censored': '血厚的那档没打到底，过半下不了结论',
       'longer': '打得比该打的回合久才过半', 'shorter': '打得比目标回合短，折过去就跨线了'}
