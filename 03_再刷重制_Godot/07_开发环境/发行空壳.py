#!/usr/bin/env python3
"""发行空壳（cc 2026-11-13，漩涡异化设计稿外泄后加）：发行包里的天启篇脚本换成同名空壳，逻辑、文字、数值都不进包。

西游代码里四百多处直接按类名调天启篇（XTianqi*、XRiftAlien），删掉脚本就编译不过；西游代码一行不改，
出发行包时在工程的克隆里把这些脚本换成空壳：类名、继承、西游代码用到的函数和常量照留，函数体换成
「天启篇没开放时」的结果（发行构建里天启篇都关着，真脚本在西游存档上走的也是这条路）。开发版、测试、Kyo 本地照旧用真脚本。

  python3 发行空壳.py tree <输出目录>      克隆工程（APFS cp -c，含 .godot 缓存）并换上空壳，打印目录；发行出包.py、发布补丁.py 从这里导出
  python3 发行空壳.py tree --src <工程目录> <输出目录>
                                            同上，但克隆的是指定的工程目录（如发行提交的临时 git worktree 里的 01_Godot工程）；
                                            空壳规则（特例表、手写空壳、DENY）仍用本脚本旁边的。玩家资料包.py 用（T008，cc 11-16）
  python3 发行空壳.py check                 只生成空壳、不落盘：查西游代码用到的每个成员都有，没有就报（检查.sh 用）；
                                            另查两种编译不过的写法（T846）：别名调用（var W := XTianqiFoo 再 W.bar()）、给被清空的常量取下标（XTianqiFoo.SPRITE[0]）
  python3 发行空壳.py smoke <空壳树目录>   在 tree 建好的空壳树里前台开战冒烟（xiyou_battle＋xiyou_battle_ui，T150；发行出包.py、发布补丁.py 导出前自动跑）
  python3 发行空壳.py show <类名>           打印某个类的空壳（核对用）

空壳函数体的来历，按顺序：
  1. 特例表 发行空壳特例.json（"类.成员": "一行 GDScript 表达式" 或 "pass"）；
  2. 真脚本第一句是 `if …: return <参数名或字面量>`：照搬那个返回值（关着时原样返回、返回 1.0／false 之类）；
  3. 按返回类型给空值（被西游代码调用而得到 []／{}／""／null 的，check 要求进特例或特例表「已确认空值安全」，T149）：bool→false、int→0、float→0.0、String→""、Array→[]、Dictionary→{}、Color→透明、其余→null。
常量和 static var：数字、布尔照留（不透露设计），字符串→""，数组→[]，字典→{}，其余表达式→特例表或 null。
验收：发行模式（ReleaseEntry.simulate_release 改 true）下真脚本工程和空壳工程各跑一遍西游测试，PASS/FAIL 行一致（开发模式下天启篇开着，两边本来就不同，不能拿来比）。
新加天启篇脚本被西游代码引用：check 会列出缺的成员，照真脚本发行时的行为加进特例表或确认默认值对。
"""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent / '01_Godot工程'
OVERRIDES = HERE / '发行空壳特例.json'
CLASS_RE = re.compile(r'^class_name (\w+)\b', re.M)
PREFIX_RE = re.compile(r'^X(?:Tianqi\w*|RiftAlien)$')  # 天启篇模块按惯例的类名
# 类名不带天启篇前缀、但整份只在天启篇用的脚本（显式名单；cc 11-14 release-stub-gojo：XGojo 曾漏在名单外）
EXTRA = {
    'XGojo',            # 五条悟 180（只在天启篇，modes/xiyou/core/gojo.gd）
    'XGuardianRework',  # 守层者按新成长重算（只管天启篇存档）
}
KEEP = {'XTianqiTitle', 'XRiftAlien'}  # 发行包要用的真脚本：标题画面；漩涡怪物异化（T455，Kyo 11-24 事项49 三阶段整包对玩家打开）：不换
SCAN_DIRS = ('modes', 'core', 'scenes', 'addons')
MARK = '## 发行空壳'
# 编进包里也认得出的空壳标记（注释导出时会去掉，字符串常量不会）：发行内容审计.py 解开包里的 .gdc 找它
STUB_TAG = 'xiyou-release-stub-v1'
STUB_TAG_LINE = f'const _RELEASE_STUB := "{STUB_TAG}"'
# 天启篇专属的迹象（suspects 用）：文件名、头注释里的说法
SUSPECT_NAME = re.compile(r'tianqi|gojo|qiyin|horsem', re.I)
SUSPECT_HEAD = re.compile(r'只在天启篇|只管天启篇|只进天启篇|天启篇专属|只用于天启篇')
# 有迹象、但确认是西游也要用的真脚本（路径 → 理由）；加这里要写清为什么能带真脚本进包
MIXED_OK = {
    'modes/xiyou/ui/tianqi_title.gd': '标题画面，发行包要用（KEEP）',
    'modes/xiyou/core/xdb.gd': '数据库总表；只有 content/gojo 贴图路径一行，图在 DENY 里不进包',
    'modes/xiyou/core/appearance.gd': '西游使用通用外观解析；T684 新战斗图只在 XTianqi.active 为真且资源存在时加载，贴图由 content/tianqi/* 排除',
    'modes/xiyou/core/text_fix.gd': '原版文字错的加载时修正（XDB 读表／地图每次都走它，西游档也靠它改错字）；头注释的「只在天启篇」是指其中 tianqi_dict 一条，'
        '由 DICT 开关＋天启篇存档才套用，发行包里西游档恒不套（T101，cc）。发行克隆里 rules.json 的 tianqi_dict 由 make_tree 剔掉（scrub_rules）',
    'modes/xiyou/ui/skin/ui_skin.gd': '新界面皮肤开关（ui-skin-p0）：XWindowStyle／XUI 每次画都问 on()，发行包里恒为 false（天启篇发行门）；'
        '字体与法阵在 DENY 里不进包，缺了落回原字体',
    'modes/xiyou/ui/skin/skin_4a.gd': '新界面 4A（地图 HUD、铺满、战斗可读性）开关：地图、战斗、虚拟键每次画都问 XUiSkin.on()，发行包里恒为 false；'
        'content/ui_skin/hud/ 的替换图在 DENY 里不进包，缺了走程序画',
    'modes/xiyou/ui/skin/skin_art.gd': '新界面第一期正式美术（背景、烟色面板、选中条、环高亮）：只在 XUiSkin.on() 的画法里调，发行包里恒为 false；'
        'content/ui_skin/phase01/ 在 DENY 里不进包，缺图时 part()／bg_texture() 给 null、走程序画',
    'modes/xiyou/ui/skin/skin_boss_arc.gd': '首领血弧：只在 XSkinBattle.on()（XUiSkin.on()）时创建，发行包里恒为 false；铜印贴图走 ResourceLoader.exists 守卫，在 DENY 里不进包',
    'modes/xiyou/ui/skin/skin_seal_dial.gd': '新界面 2C 卡 B 印盘（T267）：只在 XSkin2C.meter_on()／combo_on()（XUiSkin.on()）时创建，发行包里恒为 false；骑士徽记 content/tianqi/qiyin/icons/badge_ 走 ResourceLoader.exists 守卫，在 DENY 里不进包',
    'modes/xiyou/ui/skin/skin_six_dim_radar.gd': '六维雷达纯绘制控件（T278）：人物图鉴 actor_book、状态页 skin_status_page 只在 XTianqiSixDim.active() 为真时调用 paint，图鉴 six_line 也在同一守卫内；发行包里 XTianqiSixDim 换空壳 active() 恒 false，走不到；带真脚本是为了 DIMS／DIM_NAMES 常量引用能编译',
    'modes/xiyou/ui/skin/skin_battle_2c.gd': '新界面 2C 结算落印／全灭灭印（T265）：只在 XSkin2C.on()（XUiSkin.on()）时走，发行包里恒为 false；本线底图 content/ui_skin/phase01/bg/ 走 ResourceLoader.exists 守卫，在 DENY 里不进包',
    'modes/xiyou/ui/drop_fx.gd': '全游戏统一稀有掉落特效（T823，D451）：西游与天启篇共用渲染与入口，天启篇分表 modes/xiyou/tianqi_data/drop_fx.json 走 XDataFile.missing 守卫＋XTianqi.active 门控，发行包里恒不加载',
}
# T385（cc 11-22）：混合脚本（带真脚本进包、不换空壳）里写着天启篇玩法名的字符串字面量。走不到（都在天启篇开关后面），
# 但字随真脚本进包、解包能看到。只认天启篇独有的说法：心魔、骑士、炼狱、权能、异化原版就有，单字不算；「天启篇」是发行包应用名，不算。
# 「重铸」是天启篇才有的，但 alien_workshop.gd 的按钮样式正则 PRIMARY_RE 里也有（换掉会让西游档按钮全变主色），所以只认带上下文的说法。
# 查不到的：没有固定玩法名的天启篇规则长文（如 guide.gd milestone_intro／advice 的天启篇分支），见 交付/luiluu_t385.md。
TIANQI_WORDS = re.compile(r'号卷|封卷|七印|烙印|刻印|天启之路|天启篇词条|异化核|骑士遗物|毕业武器|炼狱、证道|证道难度|炼狱难度'
    r'|装备重铸|重铸第|重铸哪件|已重铸|不能重铸|不会重铸|重铸词条|洗其余'
    r'|侵染、蚀骨|本线异化图鉴|确认取核|战商|装备环纹|秘籍格|启封秘籍|词条吸取|吸取词条|吸取来的|吸取次数|能当材料的武器')  # T388：T385 核 P2-1 补；单独「取核」在 alien_workshop DANGER_RE 里，只收「确认取核」；T446 补秘籍格守卫
# 登记过的混合脚本：路径 →（命中的字面量条数, 为什么走不到）。make_tree 在发行克隆里把这些文件命中的字面量换成只剩格式符的占位
# （"%s 的烙印加深至「%s」" → "%s%s"，% 运算照样不报错），游戏脚本本身一字不改；没登记的文件有命中、或条数变多，check 报错。
MIXED_STR = {
    'modes/xiyou/core/zhenqi.gd': (11, '闭关页天启篇烙印分支（T117／T140）：都在 XTianqiBrand.on(s) 后面，空壳恒 false'),
    'modes/xiyou/core/guide.gd': (2, '354 烙印标题在 XTianqiBrand.status_rows 非空时（空壳给 []）；470 在 _tianqi_milestone_on（XTianqi.active，空壳 false）'),
    'modes/xiyou/core/power_books.gd': (4, '号卷说法都是 XTianqiTrumpet.on() 的真分支，空壳恒 false'),
    'modes/xiyou/ui/power_forget.gd': (8, '号卷／封卷说法都是 tq＝XTianqiTrumpet.on() 的真分支，空壳恒 false'),
    'modes/xiyou/ui/skin/skin_alien_workshop.gd': (3, 'T892：异化核刻印确认弹窗，仅天启篇新皮肤异化工坊进入，发行里新皮肤与异化核均关'),
    'modes/xiyou/ui/alien_workshop.gd': (24, 'T772 吸取六条在 _absorb_section／_absorb（XTianqiWeaponAbsorb.on 才调，空壳恒 false）和 _reforge 里吸取来的条的确认，R1 新增「七印原生，不能重铸」在 _reforge_section（XTianqiReforge.on 才调）；215 在 tq_on 分支（空本线怪池）、264／266 确认取核在 confirming_core、450 本线异化图鉴在 XTianqiAlienCodex.on 才调；216、265 在 confirming_core（只由天启篇取核钮置真）、379/381 在 _core_section（tq_on 才调）、'
        '399～422 在 _reforge_section（XTianqiReforge.on 才调），434/442 是该节按钮回调的报错；XTianqiAlienGear／XTianqiReforge 空壳恒 false'),
    'modes/xiyou/ui/skin/ui_skin.gd': (1, '工坊菜单「异化工坊」说明，只在新界面菜单显示，发行恒关（XUiSkin.on false）'),
    'modes/xiyou/ui/save_scene.gd': (1, '「天启之路」行在 save_line(d) 非空时，XTianqiLook.line_of_save 空壳给 ""'),
    'modes/xiyou/ui/skin/skin_save_page.gd': (1, 'T_LINE 只在天启篇存档行用；新界面发行恒关（XUiSkin.on false）'),
    'modes/xiyou/ui/skin/skin_main_menu.gd': (2, '七印行在 seal_states 非空时，XTianqiQiyin.allowed 空壳 false；新界面发行恒关'),
    'modes/xiyou/core/boss_status.gd': (2, '战商档位行（T388）：six_summary 在 XTianqiSixDim.active() 守卫内，空壳恒 false'),
    'modes/xiyou/ui/options_scene.gd': (1, '装备环纹选项名（T388）：RING_STYLE_OPTION 只在新界面开着时列入（XUiSkin.on，发行恒 false）'),
    'modes/xiyou/ui/skin/skin_six_dim_radar.gd': (1, '六维名「战商」（T388）：DIM_NAMES 只在 XTianqiSixDim.active() 为真时被引用，发行恒 false；占位成空串不影响编译'),
    'modes/xiyou/ui/skin/skin_options_page.gd': (1, '装备环纹说明只在新界面设置页显示，发行恒关'),
}
_STR_LIT = re.compile(r'(?<![&^\w])r?"(?:[^"\\\n]|\\.)*"|(?<![&^\w])r?\'(?:[^\'\\\n]|\\.)*\'')
_FMT_TOKEN = re.compile(r'%[-+ 0#]*(?:\d+|\*)?(?:\.(?:\d+|\*))?[scdoxXfv%]')


def _str_scan(src: str, fix: bool = False):
    """src 里非注释代码中命中 TIANQI_WORDS 的字符串字面量：返回 (改后的源码, [(行号, 字面量)])。
    fix 为真时把命中的字面量换成只剩格式符的同引号占位；带三引号的行不动（只报不改）。"""
    hits, out = [], []
    for i, line in enumerate(src.split('\n'), 1):
        if line.lstrip().startswith('#'):
            out.append(line)
            continue
        code = _strip_comment(line)
        tail = line[len(code):]

        def sub(m):
            lit = m.group(0)
            if not TIANQI_WORDS.search(lit):
                return lit
            hits.append((i, lit))
            pre = 'r' if lit[0] == 'r' else ''  # T388：原始字符串 r"..." 保留前缀
            q = lit[len(pre)]
            return pre + q + ''.join(_FMT_TOKEN.findall(lit[len(pre) + 1:-1])) + q
        new = _STR_LIT.sub(sub, code)
        out.append((new if fix and '"""' not in code and "'''" not in code else code) + tail)
    return '\n'.join(out), hits


def tianqi_string_hits(root: Path = PROJECT, tg: dict = None) -> dict:
    """不换空壳的脚本里命中天启篇玩法名的字符串：路径 → [(行号, 字面量)]（tests、.godot 不算）。"""
    tg = targets(root) if tg is None else tg
    done = {str(p) for p in tg.values()}
    out = {}
    for d in SCAN_DIRS:
        base = root / d
        if not base.exists():
            continue
        for p in sorted(base.rglob('*.gd')):
            rel = str(p.relative_to(root))
            if rel in done or rel.startswith(('tests/', '.godot/')):
                continue
            _, h = _str_scan(p.read_text(encoding='utf-8', errors='replace'))
            if h:
                out[rel] = h
    return out


def string_errors(hits: dict) -> list:
    """没登记的混合脚本有天启篇玩法名字符串，或登记过的条数变多：报错（T385）。"""
    bad = []
    for rel, h in sorted(hits.items()):
        n = MIXED_STR.get(rel, (0, ''))[0]
        if len(h) > n:
            bad.append(f'{rel}（{len(h)} 条，登记 {n}；如第 {h[0][0]} 行 {h[0][1][:40]}）')
    if not bad:
        return []
    return ['发行空壳：这些不换空壳的脚本里有天启篇玩法名字符串，会随真脚本进包（T385）。确认都在天启篇开关后面后，'
            '在 发行空壳.py 的 MIXED_STR 登记条数和理由（make_tree 会在发行克隆里换成占位），或把文字挪进 XTianqi* 模块：' + '；'.join(bad)]


def scrub_strings(root: Path) -> int:
    """发行克隆里把 MIXED_STR 登记文件命中的字面量换成占位，返回换掉的条数。"""
    n = 0
    for rel in MIXED_STR:
        f = Path(root) / rel
        if not f.is_file():
            continue
        new, h = _str_scan(f.read_text(encoding='utf-8'), fix=True)
        if h:
            f.write_text(new, encoding='utf-8')
            n += len(h)
    return n


HAND = HERE / '发行空壳手写'  # 手写空壳：<类名>.gd，整份照用（要保留部分发行功能的，如漩涡二阶画面）
NUMERIC = set()  # 返回 int／float 的成员（check 要求它们不靠按类型空值）
PASSTHRU = set()  # 返回字典／数组、真脚本会原样传回同类型参数的成员（如消耗表 c）：按类型给空值会把参数吞掉，check 要求写特例
EMPTY_RET = set()  # 被西游代码调用、空壳按类型给了容器／空值（[]、{}、""、null）的成员（T149：check 要求进特例或「已确认空值安全」）
COPIED_TRUE = set()  # 规则 2 照搬出 return true 的成员（check 要求在 发行空壳特例.json「已确认放行」名单里）


def _strip_comment(line: str) -> str:
    out, q = [], None
    for i, ch in enumerate(line):
        if q:
            out.append(ch)
            if ch == q:
                n = 0  # T388：引号前连续反斜杠数为偶数才是真收尾
                while n < i and line[i - 1 - n] == '\\':
                    n += 1
                if n % 2 == 0:
                    q = None
        elif ch in '"\'':
            q = ch
            out.append(ch)
        elif ch == '#':
            break
        else:
            out.append(ch)
    return ''.join(out)


def targets(root: Path = PROJECT) -> dict:
    """要换成空壳的脚本：类名 → 路径（相对 root）。"""
    out = {}
    for d in ('modes',):
        for p in sorted((root / d).rglob('*.gd')):
            m = CLASS_RE.search(p.read_text(encoding='utf-8'))
            if m and (PREFIX_RE.match(m.group(1)) or m.group(1) in EXTRA) and m.group(1) not in KEEP:
                out[m.group(1)] = p.relative_to(root)
    return out


def external_refs(root: Path, tg: dict) -> dict:
    """西游代码（不算 tests、不算被换掉的脚本自己）用到的成员：类名 → {成员名}。"""
    names = sorted(tg, key=len, reverse=True)
    pat = re.compile(r'\b(' + '|'.join(names) + r')\b(?:\.(\w+))?')
    skip = {root / p for p in tg.values()}
    refs = {c: set() for c in tg}
    for d in SCAN_DIRS:
        base = root / d
        if not base.exists():
            continue
        for p in base.rglob('*'):
            if p.suffix not in ('.gd', '.tscn', '.tres') or p in skip:
                continue
            for line in p.read_text(encoding='utf-8', errors='replace').splitlines():
                if line.lstrip().startswith('#'):
                    continue
                for m in pat.finditer(_strip_comment(line)):
                    if m.group(2):
                        refs[m.group(1)].add(m.group(2))
    return refs


# ---- 读真脚本的顶层声明 ----

def _balance(s: str) -> int:
    s = re.sub(r'"(\\.|[^"\\])*"|\'(\\.|[^\'\\])*\'', '', _strip_comment(s))
    return sum(s.count(c) for c in '([{') - sum(s.count(c) for c in ')]}')


def parse(src: str) -> dict:
    """顶层：class_name、extends、signal、const／var、func（签名＋函数体前几行）。内部类整块跳过。"""
    lines = src.split('\n')
    info = {'class_name': '', 'extends': 'RefCounted', 'signals': [], 'vars': {}, 'funcs': {}, 'inner': []}
    i = 0
    while i < len(lines):
        ln = lines[i]
        if not ln or ln[0] in ' \t#':
            i += 1
            continue
        if ln.startswith('class_name '):
            info['class_name'] = ln.split()[1]
        elif ln.startswith('extends '):
            info['extends'] = ln.split()[1].rstrip(':')
        elif ln.startswith('signal '):
            info['signals'].append(_strip_comment(ln).strip())
        elif ln.startswith('class '):
            info['inner'].append(re.match(r'class\s+(\w+)', ln).group(1))
            i += 1
            while i < len(lines) and (not lines[i] or lines[i][0] in ' \t'):
                i += 1
            continue
        else:
            m = re.match(r'^(?:@\w+(?:\([^)]*\))?\s+)*(static\s+)?(const|var)\s+(\w+)\s*(?::(?!=)\s*([\w\[\]., ]+?))?\s*(:?=|$)\s*(.*)$', _strip_comment(ln).rstrip())
            f = re.match(r'^(static\s+)?func\s+(\w+)\s*\((.*)\)\s*(?:->\s*([\w\[\]., ]+))?\s*:', _strip_comment(ln))
            if m:
                expr = m.group(6) or ''
                bal = _balance(expr)
                j = i
                while bal > 0 and j + 1 < len(lines):
                    j += 1
                    expr += '\n' + lines[j]
                    bal += _balance(lines[j])
                info['vars'][m.group(3)] = {'static': bool(m.group(1)) or m.group(2) == 'const', 'kind': m.group(2),
                                            'type': (m.group(4) or '').strip(), 'expr': _strip_comment(expr).strip()}
                i = j + 1
                continue
            if f:
                body = []
                j = i + 1
                while j < len(lines) and (not lines[j] or lines[j][0] in ' \t'):
                    if lines[j].strip() and not lines[j].strip().startswith('#'):
                        body.append(lines[j].strip())
                    j += 1
                info['funcs'][f.group(2)] = {'static': bool(f.group(1)), 'params': f.group(3), 'ret': (f.group(4) or '').strip(),
                                             'sig': f"{'static ' if f.group(1) else ''}func {f.group(2)}({f.group(3)})" + (f' -> {f.group(4).strip()}' if f.group(4) else '') + ':',
                                             'body': body or [_strip_comment(ln).split(':', 1 + (1 if f.group(4) else 0))[-1].strip()]}
                i = j
                continue
        i += 1
    return info


def _param_names(params: str) -> list:
    out, depth, cur = [], 0, ''
    for ch in params:
        if ch in '([{':
            depth += 1
        elif ch in ')]}':
            depth -= 1
        if ch == ',' and depth == 0:
            out.append(cur)
            cur = ''
        else:
            cur += ch
    if cur.strip():
        out.append(cur)
    return [re.match(r'\s*(\w+)', p).group(1) for p in out if re.match(r'\s*(\w+)', p)]


EMPTY = {'bool': 'false', 'int': '0', 'float': '0.0', 'String': '""', 'StringName': '&""', 'Array': '[]', 'Dictionary': '{}',
         'Color': 'Color(0, 0, 0, 0)', 'Vector2': 'Vector2.ZERO', 'Vector2i': 'Vector2i.ZERO', 'Rect2': 'Rect2()', 'Callable': 'Callable()'}


def _empty_of(t: str) -> str:
    if t.startswith('Array['):
        return '[]'
    if t.startswith('Dictionary['):
        return '{}'
    return EMPTY.get(t, 'null')


CONST_EMPTY = ('[]', '{}', '""', '&""', 'null')  # 空壳里被清空的常量／变量值（T846）
CONTAINER_EMPTY = ('[]', '{}', '""', '&""', 'null')  # 「空容器」：西游代码拿到它会当成「没有」，而真脚本在西游档可能给的是西游自己的结果
LITERAL = re.compile(r'^(-?\d+(\.\d+)?|true|false|null|\[\]|\{\}|""|-?INF)$')


def func_body(cls: str, name: str, f: dict, over: dict) -> tuple:
    """返回 (函数体一行, 来历)。"""
    key = f'{cls}.{name}'
    if key in over:
        v = over[key]
        if v.startswith('BODY:'):
            return v[len('BODY:'):].strip().replace('\n', '\n\t'), '特例'
        return ('pass' if v == 'pass' else ('return ' + v if f['ret'] != 'void' else v)), '特例'
    if f['ret'] == 'void' or name == '_init':
        return 'pass', '无返回'
    params = _param_names(f['params'])
    # 真脚本里第一句「if …: return 简单值」（简单值＝参数、字面量、它们拼的数组）：天启篇关着时走的就是这条
    for k, line in enumerate(f['body'][:8]):
        m = re.match(r'^if (.*):\s*return (.+)$', line)
        v = m.group(2).strip() if m else (f['body'][k + 1][len('return'):].strip() if line.startswith('if ') and line.endswith(':')
                                           and k + 1 < len(f['body']) and f['body'][k + 1].startswith('return') else None)
        if v is not None:
            v = _strip_comment(v).strip()
            if _simple(v, params):
                return 'return ' + v, '照搬关着时的返回'
            break
    return 'return ' + _empty_of(f['ret']), '按类型空值'


def _simple(v: str, params: list) -> bool:
    v = _strip_comment(v).strip()
    if LITERAL.match(v) or v in params:
        return True
    if v.startswith('[') and v.endswith(']'):
        return all(_simple(x, params) for x in v[1:-1].split(',')) if v[1:-1].strip() else True
    return False


def var_value(cls: str, name: str, v: dict, over: dict) -> str:
    key = f'{cls}.{name}'
    if key in over:
        return over[key]
    e = v['expr']
    if re.fullmatch(r'-?\d+(\.\d+)?|true|false', e):
        return e
    if v['type']:
        return _empty_of(v['type'])
    if e.startswith('['):
        return '[]'
    if e.startswith('{'):
        return '{}'
    if e.startswith('"') or e.startswith("'"):
        return e if e.isascii() else '""'  # 英文键名（比对用）照留，中文说明文字不进包
    if re.fullmatch(r'-?\d+(\.\d+)?\s*[-+*/]\s*-?\d+(\.\d+)?', e):
        return e
    return 'null'


def stub(cls: str, path: Path, need: set, over: dict, root: Path = PROJECT) -> tuple:
    """返回 (空壳源码, 缺的成员, 每个函数的来历)。"""
    info = parse((root / path).read_text(encoding='utf-8'))
    out = [f'class_name {cls}', f'extends {info["extends"]}', f'{MARK}：发行包里天启篇没开放，这里只留西游代码用到的名字（07_开发环境/发行空壳.py 生成）。', STUB_TAG_LINE, '']
    node = info['extends'] not in ('RefCounted', 'Object', 'Resource')
    out += info['signals']
    missing, how = [], {}
    want = set(need)
    if node:  # 界面类：西游代码可能按实例调，公开函数都留
        want |= {n for n in info['funcs'] if not n.startswith('_')} | {n for n, v in info['vars'].items() if not n.startswith('_') and v['kind'] == 'var'}
    if '_init' in info['funcs']:
        want.add('_init')
    # 特例表里写了的成员也留（西游代码没用到、但发行验收要跑的西游测试读它，如 XGojo.ENABLED）
    want |= {k.split('.', 1)[1] for k in over if k.startswith(cls + '.') and k.split('.', 1)[1] in info['vars'] | info['funcs'].keys()}
    # 内部类整块不进空壳：类型标注里用到内部类的换成 Variant（cc 11-15 update-whatsnew 冷启动发现：XTianqiTable 的
    # `var chip: _Chip` 照抄进空壳、_Chip 没了，发行包里 map_scene 及依赖它的三十多个脚本全部编译失败）
    def de_inner(t: str) -> str:
        for c in info.get('inner', []):
            t = re.sub(rf'\b{re.escape(c)}\b', 'Variant', t)
        return t
    for n in sorted(want):
        if n in info['vars']:
            v = info['vars'][n]
            kw = ('static var' if v['kind'] == 'var' and v['static'] else v['kind'])
            t = f': {de_inner(v["type"])}' if v['type'] else ''
            val = var_value(cls, n, v, over)
            if not t and val == 'null':
                out.append(f'{kw} {n} = null')
            else:
                out.append(f'{kw} {n}{t} {"=" if t else ":="} {val}' if val != 'null' or t else f'{kw} {n} = null')
        elif n in info['funcs']:
            f = info['funcs'][n]
            body, src = func_body(cls, n, f, over)
            how[n] = src
            if src == '照搬关着时的返回' and body.strip() == 'return true':
                COPIED_TRUE.add(f'{cls}.{n}')
            sig = de_inner(f['sig'])
            if f['params'] and body != 'pass' or True:
                # 参数没用到会报警告（发行包不在意），参数名前加下划线会改签名，所以照留
                pass
            out += ['', sig, '\t' + body]
        elif n in ('new', 'get_script', 'free'):
            continue
        else:
            missing.append(n)
    return '\n'.join(out) + '\n', missing, how


def load_overrides() -> dict:
    if not OVERRIDES.is_file():
        return {}
    d = json.loads(OVERRIDES.read_text(encoding='utf-8'))
    return {k: v for k, v in d.items() if not k.startswith('_') and k not in ('已确认放行', '已确认空值安全')}


def load_allow_true() -> dict:
    """特例表里「已确认放行」的 return true 名单：类.成员 → 放行理由。"""
    if not OVERRIDES.is_file():
        return {}
    d = json.loads(OVERRIDES.read_text(encoding='utf-8'))
    raw = d.get('已确认放行') or d.get('_已确认放行') or {}
    if not isinstance(raw, dict):
        return {}
    return {k: v.strip() for k, v in raw.items() if isinstance(k, str) and isinstance(v, str) and v.strip()}


def load_allow_empty() -> dict:
    """特例表里「已确认空值安全」名单：类.成员 → 理由（逐个核对过西游代码的调用处，拿到空容器也没事）。"""
    if not OVERRIDES.is_file():
        return {}
    raw = json.loads(OVERRIDES.read_text(encoding='utf-8')).get('已确认空值安全') or {}
    if not isinstance(raw, dict):
        return {}
    return {k: v.strip() for k, v in raw.items() if isinstance(k, str) and isinstance(v, str) and v.strip()}


def _passes_through(f: dict) -> bool:
    """返回 Dictionary／Array，函数体里有「return … 参数」（含 `… else 参数`）且该参数同类型。"""
    base = f['ret'].split('[')[0]
    if base not in ('Dictionary', 'Array'):
        return False
    same = [n for n, t in re.findall(r'(\w+)\s*:\s*([\w\[\]]+)', f['params']) if t.split('[')[0] == base]
    return any(re.search(r'^return\b.*\b' + n + r'\s*$', ln) for n in same for ln in f['body'])


def build_all(root: Path = PROJECT) -> tuple:
    NUMERIC.clear()
    PASSTHRU.clear()
    COPIED_TRUE.clear()
    EMPTY_RET.clear()
    tg = targets(root)
    refs = external_refs(root, tg)
    over = load_overrides()
    stubs, missing, how = {}, [], {}
    for c, p in tg.items():
        if (HAND / f'{c}.gd').is_file():  # 手写空壳：只核西游用到的成员都在
            s = (HAND / f'{c}.gd').read_text(encoding='utf-8')
            info = parse(s)
            stubs[p] = s
            missing += [f'{c}.{m}' for m in refs[c] if m not in info['funcs'] and m not in info['vars'] and m not in ('new',)]
            if STUB_TAG not in s:
                missing.append(f'{c}.{STUB_TAG_LINE}（手写空壳要带这行，发行内容审计靠它认空壳）')
            how.update({f'{c}.{k}': '手写' for k in info['funcs']})
            continue
        s, miss, h = stub(c, p, refs[c], over, root)
        stubs[p] = s
        missing += [f'{c}.{m}' for m in miss]
        how.update({f'{c}.{k}': v for k, v in h.items()})
        info = parse((root / p).read_text(encoding='utf-8'))
        NUMERIC.update(f'{c}.{k}' for k in h if info['funcs'][k]['ret'] in ('int', 'float'))
        PASSTHRU.update(f'{c}.{k}' for k in h if _passes_through(info['funcs'][k]))
        EMPTY_RET.update(f'{c}.{k}' for k in h if k in refs[c] and h[k] == '按类型空值'
                         and _empty_of(info['funcs'][k]['ret']) in CONTAINER_EMPTY)
    EMPTY_RET.difference_update(PASSTHRU)  # 原样传回参数的已由上一条（PASSTHRU）单独报，不重复
    return stubs, missing, how


def _literal_paths(src: str) -> list:
    """代码（不算注释）里的 res:// 路径字面量。"""
    out = []
    for line in src.splitlines():
        if line.lstrip().startswith('#'):
            continue
        out += re.findall(r'"res://([^"%]+)', _strip_comment(line))
    return out


def suspects(root: Path = PROJECT, tg: dict = None) -> list:
    """看着是天启篇专属、却既不换空壳也不在 MIXED_OK 的脚本：[(路径, 理由)]。空＝都归了类。
    迹象：文件名带 tianqi／gojo／qiyin／horsem；头注释（第一段代码前）说只在／只管／只进天启篇；
    代码里有指向没发行内容（发行内容审计.DENY）的 res:// 路径。"""
    tg = targets(root) if tg is None else tg
    done = {str(p) for p in tg.values()}
    try:
        import importlib.util
        sp = importlib.util.spec_from_file_location('发行内容审计', HERE / '发行内容审计.py')
        audit = importlib.util.module_from_spec(sp)
        sp.loader.exec_module(audit)
        denied = audit.denied
    except Exception:  # noqa: BLE001
        denied = lambda _p: False  # noqa: E731
    out = []
    for d in SCAN_DIRS:
        base = root / d
        if not base.exists():
            continue
        for p in sorted(base.rglob('*.gd')):
            rel = str(p.relative_to(root))
            if rel in done or rel in MIXED_OK or rel.startswith(('tests/', '.godot/')):
                continue
            src = p.read_text(encoding='utf-8', errors='replace')
            head = []
            for ln in src.splitlines():
                if ln.startswith('#') or ln.startswith('class_name') or ln.startswith('extends') or not ln.strip():
                    head.append(ln)
                    continue
                break
            why = []
            if SUSPECT_NAME.search(p.name):
                why.append('文件名')
            if SUSPECT_HEAD.search('\n'.join(head)):
                why.append('头注释说只在天启篇')
            bad = [x for x in _literal_paths(src) if denied(x)]
            if bad:
                why.append('引用没发行内容 ' + bad[0])
            if why:
                out.append((rel, '、'.join(why)))
    return out


# ---- T846：空壳里有名字、但西游代码的写法照样编译不过（或漏生成）的两类 ----
_ANY_STR = re.compile(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'')
# 类名前面是这些＝类型标注／判断／转换，不是把类当值用
_TYPE_BEFORE = re.compile(r'(?:->|\bis|\bis\s+not|\bas|\bextends|\b(?:var|const|for)\s+\w+\s*:|[(,]\s*\w+\s*:|^\s*\w+\s*:|\b(?:Array|Dictionary)\[(?:\s*\w+\s*,)?)\s*$')
NODE_FREE = ('RefCounted', 'Object', 'Resource')  # 这些基类的空壳只留被「类名.成员」点到的成员


def _code_lines(root: Path, tg: dict):
    """不换空壳的 .gd 逐行：(相对路径, 行号, 去注释的代码)。tests 不算。"""
    skip = {str(p) for p in tg.values()}
    for d in SCAN_DIRS:
        base = root / d
        if not base.exists():
            continue
        for p in sorted(base.rglob('*.gd')):
            rel = str(p.relative_to(root))
            if rel in skip or rel.startswith(('tests/', '.godot/')):
                continue
            for i, line in enumerate(p.read_text(encoding='utf-8', errors='replace').splitlines(), 1):
                if not line.lstrip().startswith('#'):
                    yield rel, i, _strip_comment(line)


def alias_uses(root: Path, tg: dict) -> list:
    """西游代码把天启篇类当值用（var W := XTianqiFoo 再 W.bar()、preload 它的脚本、当参数传），或拿着非节点类的实例：
    external_refs 只认「类名.成员」，这样用到的成员不会进空壳，发行包编译不过。返回 [(路径, 行号, 代码)]。"""
    if not tg:
        return []
    pat = re.compile(r'\b(' + '|'.join(sorted(tg, key=len, reverse=True)) + r')\b(?!\s*\.\s*\w)')
    new = re.compile(r'\b(' + '|'.join(sorted(tg, key=len, reverse=True)) + r')\s*\.\s*new\s*\(')
    plain = {c for c, p in tg.items() if parse((root / p).read_text(encoding='utf-8'))['extends'] in NODE_FREE}
    paths = {'res://' + p.as_posix() for p in tg.values()}
    out = []
    for rel, i, code in _code_lines(root, tg):
        bare = _ANY_STR.sub('""', code)
        hit = any(x in code for x in paths) or any(m.group(1) in plain for m in new.finditer(bare))
        for m in pat.finditer(bare):
            before = bare[:m.start()]
            if re.search(r'\bclass_name\s+$', before):
                continue
            typed = bool(_TYPE_BEFORE.search(before))
            hit = hit or not typed or (m.group(1) in plain and not re.search(r'\bis(\s+not)?\s*$', before))
        if hit:
            out.append((rel, i, code.strip()))
    return out


def emptied_index_uses(root: Path, tg: dict, stubs: dict) -> list:
    """西游代码直接给空壳里被清空的常量／变量取下标或取键（XTianqiFoo.SPRITE[0]、XTianqiFoo.SPEC.damage；先存进本文件的名字再取也算）：
    常量是编译错，变量是运行时错。返回 [(路径, 行号, 代码)]。"""
    if not tg:
        return []
    empty = {}
    for c, p in tg.items():
        for n, v in parse(stubs[p])['vars'].items():
            if v['expr'] in CONST_EMPTY:
                empty[(c, n)] = v['expr']
    names = '|'.join(sorted(tg, key=len, reverse=True))
    use = re.compile(r'\b(' + names + r')\s*\.\s*(\w+)\b(.*)$')
    keep = re.compile(r'\b(?:var|const)\s+(\w+)\s*(?::[^=]*)?=\s*(' + names + r')\s*\.\s*(\w+)\s*$')

    def bad(val: str, rest: str) -> bool:
        if re.match(r'\s*\[', rest):
            return True
        if val == 'null':
            return bool(re.match(r'\s*\.', rest))
        return val == '{}' and bool(re.match(r'\s*\.\s*\w+\b(?!\s*\()', rest))

    out, held, last = [], {}, None
    for rel, i, code in _code_lines(root, tg):
        if rel != last:
            held, last = {}, rel
        bare = _ANY_STR.sub('""', code)
        if re.match(r'(static\s+)?func\b', bare):
            held = {n: v for n, v in held.items() if v[1]}  # 出了函数，局部名字作废
        pos, hit = 0, False
        while (m := use.search(bare, pos)):
            val = empty.get((m.group(1), m.group(2)))
            hit = hit or (val is not None and bad(val, m.group(3)))
            pos = m.start(3)
        for n, (val, _) in held.items():
            hit = hit or any(bad(val, bare[m.end():]) for m in re.finditer(r'(?<![\w.])' + n + r'\b', bare))
        d = re.search(r'\b(?:var|const)\s+(\w+)', bare)
        if d:
            held.pop(d.group(1), None)
        k = keep.search(bare)
        if k and (k.group(2), k.group(3)) in empty:
            held[k.group(1)] = (empty[(k.group(2), k.group(3))], not bare[:1].isspace())
        if hit:
            out.append((rel, i, code.strip()))
    return out


def usage_errors(root: Path, stubs: dict) -> list:
    """T846：别名调用、给被清空的常量取下标（check 和 make_tree 都查）。"""
    tg = targets(root)

    def show(rows):
        return '；'.join(f'{p}:{i} {code[:80]}' for p, i, code in rows)
    errs = []
    rows = alias_uses(root, tg)
    if rows:
        errs.append('发行空壳：这些地方把天启篇类当值用（别名、preload、传参、非节点类的实例），用到的成员不会进空壳、发行包编译不过；'
                    '改成写全名「类名.成员」调用：' + show(rows))
    rows = emptied_index_uses(root, tg, stubs)
    if rows:
        errs.append('发行空壳：这些地方给空壳里被清空的常量／变量直接取下标或取键，发行包编译不过；'
                    '改成调天启篇类的函数（空壳有返回值），或在 发行空壳特例.json 写一个不透露内容的占位值：' + show(rows))
    return errs


def check_errors(missing: list, how: dict, sus: list = None) -> list:
    errs = []
    if sus:
        errs.append('发行空壳：这些脚本像是天启篇专属，却既不换空壳也没登记成西游要用（发行空壳.py 的 EXTRA 或 MIXED_OK 二选一）：'
                    + '；'.join(f'{p}（{w}）' for p, w in sus))
    if missing:
        errs.append('发行空壳缺成员：' + '、'.join(missing))
    # 返回数字的函数按类型给 0 多半不对（倍率该是 1、次数该原样返回）：要在特例表里明确写
    guess = [k for k, v in how.items() if v == '按类型空值' and (k in NUMERIC or k in PASSTHRU)]
    if guess:
        errs.append('发行空壳：这些返回数字（或原样传回参数）的函数没有明确的发行值，照真脚本发行时的行为写进 发行空壳特例.json：' + '、'.join(sorted(guess)))
    allow_true = load_allow_true()
    unapproved_true = sorted(COPIED_TRUE - set(allow_true))
    if unapproved_true:
        errs.append('发行空壳：这些函数由规则 2 照搬出 return true，但不在 发行空壳特例.json 的「已确认放行」名单里（逐个核对调用处后放行或写特例）：' + '、'.join(unapproved_true))
    unapproved_empty = sorted(EMPTY_RET - set(load_allow_empty()))
    if unapproved_empty:
        errs.append('发行空壳：这些函数被西游代码调用，空壳却按类型返回了空容器（[]、{}、""、null）——真脚本在西游档可能给的是西游自己的结果'
                    '（T104 effective_params 返回 []、T148 create_gear 返回 {}、battle_random 返回 null 都是这样漏的）。'
                    '逐个看调用处：要真值的写进 发行空壳特例.json（类.成员），拿到空容器也没事的写进「已确认空值安全」并写理由：'
                    + '、'.join(unapproved_empty))
    return errs


RULES_REL = Path('modes/xiyou/text_fix/rules.json')
# 发行包里 rules.json 只留西游档要用的条目：tianqi_dict（天启篇改名）整表去掉，注释字段（说明／why／ref 会点名天启篇改名）也去掉。
# 运行时 text_fix.gd 对缺 tianqi_dict 按空表处理，西游档文字修正不受影响（T109，cc）
RULES_COMMENT_KEYS = ('_说明', 'why', 'ref')


def scrub_rules_data(d):
    """返回发行用 rules.json 的内容（不改入参）：去掉 tianqi_dict 和注释字段。"""
    def walk(x):
        if isinstance(x, dict):
            return {k: walk(v) for k, v in x.items() if k not in RULES_COMMENT_KEYS}
        if isinstance(x, list):
            return [walk(v) for v in x]
        return x
    return walk({k: v for k, v in d.items() if k != 'tianqi_dict'})


def scrub_rules(root: Path) -> bool:
    f = Path(root) / RULES_REL
    if not f.is_file():
        return False
    d = json.loads(f.read_text(encoding='utf-8'))
    f.write_text(json.dumps(scrub_rules_data(d), ensure_ascii=False, indent=1), encoding='utf-8')
    return True


RIFT_ALIEN_REL = Path('modes/xiyou/rift_alien.json')
# T455 核 P2-1：rift_alien.json 进发行包前清掉 source 与所有 _ 开头注释键（含 _note、_stages_aligned_note、difficulty._note、look._note），不把内部路径与未发行术语带进玩家包。


def _is_rift_alien_comment_key(key: str) -> bool:
    return key == 'source' or key.startswith('_')


def scrub_rift_alien_data(d):
    """返回发行用 rift_alien.json 的内容（不改入参）：递归去掉 source 与 _ 开头注释键。"""
    if isinstance(d, dict):
        return {k: scrub_rift_alien_data(v) for k, v in d.items() if not _is_rift_alien_comment_key(k)}
    if isinstance(d, list):
        return [scrub_rift_alien_data(v) for v in d]
    return d


def _has_rift_alien_comments(d) -> bool:
    if isinstance(d, dict):
        return any(_is_rift_alien_comment_key(k) or _has_rift_alien_comments(v) for k, v in d.items())
    if isinstance(d, list):
        return any(_has_rift_alien_comments(v) for v in d)
    return False


def scrub_rift_alien(root: Path) -> bool:
    f = Path(root) / RIFT_ALIEN_REL
    if not f.is_file():
        return False
    d = json.loads(f.read_text(encoding='utf-8'))
    f.write_text(json.dumps(scrub_rift_alien_data(d), ensure_ascii=False, indent=1), encoding='utf-8')
    return True


def make_tree(out: Path, src: Path = None) -> Path:
    """克隆工程到 out 并换上空壳。out 不能已存在。src：要克隆的工程目录（默认本仓工程 PROJECT）。"""
    if out.exists():
        raise SystemExit(f'{out} 已存在')
    if src is not None and not (Path(src) / 'project.godot').is_file():
        raise SystemExit(f'{src} 不是 Godot 工程（没有 project.godot）')
    src = Path(src).resolve() if src is not None else PROJECT
    stubs, missing, how = build_all(src)
    errs = check_errors(missing, how, suspects(src)) + usage_errors(src, stubs) + string_errors(tianqi_string_hits(src))
    if errs:
        raise SystemExit('\n'.join(errs))
    out.parent.mkdir(parents=True, exist_ok=True)
    r = subprocess.run(['cp', '-cR', str(src), str(out)])
    if r.returncode:
        shutil.copytree(src, out, symlinks=True)
    for p, s in stubs.items():
        (out / p).write_text(s, encoding='utf-8')
    scrub_rules(out)
    scrub_rift_alien(out)
    scrub_strings(out)
    return out


def is_stub_tree(root: Path) -> list:
    """root 里还没换成空壳的天启篇脚本（空＝都换了）：要有头注释 MARK 和编进包的 STUB_TAG。"""
    out = []
    for c, p in targets(root).items():
        s = (root / p).read_text(encoding='utf-8')
        if MARK not in s or STUB_TAG not in s:
            out.append(str(p))
    f = root / RULES_REL
    if f.is_file() and 'tianqi_dict' in json.loads(f.read_text(encoding='utf-8')):
        out.append(f'{RULES_REL}（还带 tianqi_dict）')
    ra = root / RIFT_ALIEN_REL
    if ra.is_file() and _has_rift_alien_comments(json.loads(ra.read_text(encoding='utf-8'))):
        out.append(f'{RIFT_ALIEN_REL}（还带内部注释键）')
    for rel in tianqi_string_hits(root):  # T388：不止登记过的，任何不换空壳的脚本还有天启篇玩法名字符串都算（T385 核 P2-2）
        out.append(f'{rel}（还带天启篇玩法名字符串）')
    return out


SMOKE_SCENES = ('xiyou_battle', 'xiyou_battle_ui')  # 空壳树开战冒烟（T150）：一条不传 random_context 直接开战，一条走地图→开战→战斗界面
SMOKE_TIMEOUT = 300
SMOKE_FATAL = re.compile(r'^SCRIPT ERROR: |^ERROR: Failed to load script ', re.M)


def smoke_battle(tree: Path, godot, logs: Path = None, scenes=SMOKE_SCENES, timeout: int = SMOKE_TIMEOUT) -> list:
    """T150：在已建好的空壳树里前台开战冒烟，返回问题列表（空＝通过）。

    静态检查只能猜「空壳返回 null／[] 后调用处会不会崩」（T149：77 条报 1 条真），真跑一遍开战才可靠。
    各场景并行起 Godot（--headless --audio-driver Dummy，独立临时 HOME，不碰真实存档）；
    要 TEST_RESULT 全过、退出码 0、日志里没有 SCRIPT ERROR 才算通过。
    """
    import tempfile
    import time
    tree = Path(tree)
    loop = ['-s', 'res://tests/test_main_loop.gd'] if (tree / 'tests/test_main_loop.gd').is_file() else []
    tmp = Path(tempfile.mkdtemp(prefix='xiyou_stub_smoke_'))
    procs = []
    for name in scenes:
        (tmp / name).mkdir()
        cmd = [str(godot), '--headless', '--audio-driver', 'Dummy', '--path', str(tree)] + loop + [f'res://tests/{name}.tscn']
        f = open(tmp / f'{name}.log', 'w', encoding='utf-8', errors='replace')
        procs.append((name, f, subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, env=dict(os.environ, HOME=str(tmp / name)))))
    problems, t0, killed = [], time.time(), {}
    try:
        # 空壳返回 null 导致的脚本错误会让 headless Godot 停在原地不退出：看到 SCRIPT ERROR 就杀，不等超时
        while any(p.poll() is None for _, _, p in procs):
            time.sleep(1)
            for name, f, p in procs:
                if p.poll() is None and name not in killed:
                    text = (tmp / f'{name}.log').read_text(encoding='utf-8', errors='replace')
                    if SMOKE_FATAL.search(text):
                        killed[name] = '脚本错误（开战崩了）'
                        p.kill()
                    elif time.time() - t0 > timeout:
                        killed[name] = f'超过 {timeout} 秒'
                        p.kill()
        for name, f, p in procs:
            p.wait()
            f.close()
            out = (tmp / f'{name}.log').read_text(encoding='utf-8', errors='replace')
            if logs is not None:
                Path(logs).mkdir(parents=True, exist_ok=True)
                (Path(logs) / f'空壳冒烟_{name}.log').write_text(out, encoding='utf-8')
            err = next((l for l in out.splitlines() if SMOKE_FATAL.match(l)), '')
            tail = f'；{err[:160]}' if err else ''
            line = next((l for l in out.splitlines() if l.startswith('TEST_RESULT=')), '')
            m = re.search(r'"passed":\s*(\d+).*?"total":\s*(\d+)', line)
            if name in killed:
                problems.append(f'空壳树开战冒烟 {name}：{killed[name]}' + tail)
            elif not m:
                problems.append(f'空壳树开战冒烟 {name}：没有 TEST_RESULT（退出码 {p.returncode}，崩了或没跑完）' + tail)
            elif m.group(1) != m.group(2) or p.returncode != 0:
                problems.append(f'空壳树开战冒烟 {name}：{m.group(1)}/{m.group(2)} 通过，退出码 {p.returncode}' + tail)
            elif err:
                problems.append(f'空壳树开战冒烟 {name}：通过但日志里有脚本错误{tail}')
    finally:
        for _, _, p in procs:
            if p.poll() is None:
                p.kill()
        shutil.rmtree(tmp, ignore_errors=True)
    return problems


def main(argv) -> int:
    if not argv or argv[0] not in ('tree', 'check', 'show', 'report', 'smoke'):
        print(__doc__)
        return 2
    if argv[0] == 'tree':
        rest = list(argv[1:])
        src = None
        if '--src' in rest:
            i = rest.index('--src')
            if i + 1 >= len(rest):
                print('--src 后面要跟工程目录')
                return 2
            src = Path(rest[i + 1]).expanduser().resolve()
            del rest[i:i + 2]
        if len(rest) != 1:
            print(__doc__)
            return 2
        print(make_tree(Path(rest[0]).resolve(), src))
        return 0
    if argv[0] == 'smoke':
        godot = Path(os.environ.get('XIYOU_GODOT') or HERE / 'godot')
        if len(argv) != 2:
            print(__doc__)
            return 2
        probs = smoke_battle(Path(argv[1]).resolve(), godot)
        print('\n'.join(probs) if probs else '空壳树开战冒烟通过：' + '、'.join(SMOKE_SCENES))
        return 1 if probs else 0
    stubs, missing, how = build_all(PROJECT)
    if argv[0] == 'show':
        tg = targets(PROJECT)
        print(stubs[tg[argv[1]]])
        return 0
    if argv[0] == 'report':
        if COPIED_TRUE:
            print('警告：以下函数由规则 2 照搬出 return true：' + '、'.join(sorted(COPIED_TRUE)))
        for k in sorted(how):
            print(f'{k}\t{how[k]}')
        return 0
    if COPIED_TRUE:
        print('警告：以下函数由规则 2 照搬出 return true：' + '、'.join(sorted(COPIED_TRUE)))
    hits = tianqi_string_hits(PROJECT)
    errs = check_errors(missing, how, suspects(PROJECT)) + usage_errors(PROJECT, stubs) + string_errors(hits)
    if errs:
        print('\n'.join(errs))
        return 1
    stale = sorted(r for r, (n, _) in MIXED_STR.items() if len(hits.get(r, [])) < n)
    if stale:
        print('提示：MIXED_STR 登记条数比实际多（文字挪走或删了），可以把条数改小：' + '、'.join(f'{r}（实际 {len(hits.get(r, []))}）' for r in stale))
    print(f'发行空壳：{len(stubs)} 个脚本，{len(how)} 个函数都有')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
