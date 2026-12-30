#!/bin/zsh
# 共用提交前检查：Claude 与 Codex 每次提交前都跑这一条。
# 用法：03_再刷重制_Godot/07_开发环境/检查.sh [--oracle] [--xiyou-gates] [--include-xiyou | --xiyou-only] [--full] [--affected <基准提交> [--cloud]]
#   在 worktree（多会话车道）里也可运行：测试自动只并行 2 个；交付单／开发编号占位检查只在主工作区做
#   --oracle  手动开启原版 MV 参照相关检查（boot_check、验证西游来源、探针登记检查；T1000 D572 起默认改手动）
#   --xiyou-gates  手动开启西游发行空壳门槛（发行空壳.py check，也可 CHECK_XIYOU_GATES=1；T1000 D572 起默认改手动）
#   --include-xiyou  整轮 Godot 测试包含 西游专用测试.json 里的西游专用场景（默认跳过）
#   --xiyou-only     手动入口：只跑 西游专用测试.json 里的西游专用场景
#   --release-keys  另外导出「macOS 发行」包、在包里按确认／取消键冒烟（发行入口冒烟.py --keys，约 3～5 分钟；也可 CHECK_RELEASE_KEYS=1）。
#             默认不跑；手动单跑：python3 03_再刷重制_Godot/07_开发环境/发行入口冒烟.py --keys
#   --full    Godot 测试整轮重跑，不沿用上轮通过结果（也可 CHECK_FULL=1；沿用条件见 并行测试.py 文件头）
#   --affected <基准>  选测（三级检查②）：按 选测对照.json 只跑与「基准到工作区」改动相关的 Godot 场景和非 Godot 检查，
#             先打印选了什么、为什么；文档与登记检查照常；有拿不准的改动就整轮。不加时行为不变（全量）
#             选中的场景按工程指纹沿用上次通过结果（并行测试.py --reuse；--full 不沿用）
#             rules／smart_ai 每 4 段抽 1 段（选测.py 抽样，XIYOU_SAMPLE=0 关）；车道交付测过、差异没波及的场景沿用车道结果
#             （沿用车道.py，XIYOU_REUSE_LANE=0 关；tools43）
#   --cloud   只和 --affected 用：选中的 Godot 场景改在 GitHub Actions 云端跑（云端选测.py run＋wait，只测提交（工作区未提交改动自动做成临时快照提交，BK）、
#             基准是 GitHub 上的 main；文档、守卫、工具回归等非 Godot 检查照旧在本机跑）。云端不可用（推送失败、超时）直接判失败并提示
#             去掉 --cloud 改本机跑，不静默降级。例外（tools29）：GitHub 根本没启动任务——账单问题（付款失败、花费上限）或本月额度用完——
#             时明说原因（不是代码问题），自动改用本机跑同一批场景（CHECK_JOBS 默认 3）；CHECK_CLOUD_FALLBACK=0 回到判失败。
#             环境变量：CHECK_CLOUD_NO_UPLOAD=1 不重传转换产物，CHECK_CLOUD_TIMEOUT=秒（默认 2700）
#   天启篇默认模式（Kyo 2026-11-14 RPGMV 停更，正式源永久定在 冻结正式源/v0.62.12）：不跑、不提示正式源同步／跟进冻结后改动；
#             --oracle 照旧非默认（改原版移植来的底层逻辑时手动加），原版对照探针与专项照旧在选测里。
#             XIYOU_LEGACY_SYNC=1 回到重制期旧提示（选测选中同源检查却没加 --oracle 时提醒）；合并工具同一开关另见 合并车道.py check_cmd
#   --keep-going  文档与登记检查（JSON／链接／开发编号）失败后仍跑 Godot 测试与其余检查（默认此时立即失败退出，免得白跑几十分钟）
set -u
ENV_DIR=${0:A:h}
ROOT=${ENV_DIR:h:h}
if [[ ${XIYOU_LONG_TASK_MANAGED:-0} != 1 ]]; then
  task_log=${XIYOU_TASK_LOG:-$ROOT/03_再刷重制_Godot/04_验证/本地结果/任务/check-$(date +%Y%m%d_%H%M%S)-$$.log}
  exec python3 "$ENV_DIR/长任务.py" run "$task_log" -- "${0:A}" "$@"
fi
# T108：11-16 三次有车道为重起自己的检查跑 pkill -f 检查.sh，把全机别的车道和总装的检查一起杀了
[[ -z ${XIYOU_LONG_TASK_LOG:-} ]] || print -r -- "要停这轮检查只用：python3 $ENV_DIR/长任务.py stop $XIYOU_LONG_TASK_LOG（或 停止任务.sh；别 pkill／killall 检查.sh、并行测试.py、godot：按名字会杀掉别的车道）"
PROJECT=$ROOT/03_再刷重制_Godot/01_Godot工程
GODOT=${GODOT:-$ENV_DIR/godot}   # 云端等没有本机 Godot.app 时用环境变量指定（见 云端测试.md）
FAIL=0
RELEASE_KEYS=${CHECK_RELEASE_KEYS:-0}
XIYOU_GATES=${CHECK_XIYOU_GATES:-0}
ORACLE=0; TEST_ARGS=(); AFFECTED=; KEEP_GOING=0; CLOUD=0; INCLUDE_XIYOU=0; XIYOU_ONLY=0
CLOUD_SCRIPT=${XIYOU_CLOUD_SCRIPT:-$ENV_DIR/云端选测.py}
while (( $# )); do
  case $1 in
    --oracle) ORACLE=1 ;;
    --release-keys) RELEASE_KEYS=1 ;;
    --xiyou-gates) XIYOU_GATES=1 ;;
    --include-xiyou) INCLUDE_XIYOU=1; TEST_ARGS+=(--include-xiyou) ;;
    --xiyou-only) XIYOU_ONLY=1; TEST_ARGS+=(--xiyou-only) ;;
    --full) TEST_ARGS+=(--full) ;;
    --keep-going) KEEP_GOING=1 ;;
    --cloud) CLOUD=1 ;;
    --affected) (( $# >= 2 )) || { print -r -- "--affected 要跟基准提交"; exit 2; }; AFFECTED=$2; shift ;;
    *) print -r -- "未知参数：$1（只认 --oracle、--release-keys、--xiyou-gates、--include-xiyou、--xiyou-only、--full、--keep-going、--affected <基准>、--cloud）"; exit 2 ;;
  esac
  shift
done
CLOUD_FULL=0
(( ! CLOUD )) || [[ -n $AFFECTED ]] || CLOUD_FULL=1   # --cloud 不带 --affected＝整轮在云端跑（run --full，ci-full/<分支>；tools73）
ok()   { print -r -- "  ✓ $1"; }
bad()  { print -r -- "  ✗ $1"; FAIL=1; FAIL_ITEMS+=("$1"); }
FAIL_ITEMS=()  # 收尾汇总用（哪吒_7 t4：失败项夹在长日志中间难找，Godot 场景带日志路径）
# xiyou_rules 按编号过滤只给车道专项用：检查（尤其整轮会被记作通过、下轮沿用）里不许带着它跑
if [[ -n ${RULES_ONLY_TROOPS:-}${RULES_ONLY_ACTORS:-} ]]; then
  print -r -- "环境里设了 RULES_ONLY_TROOPS／RULES_ONLY_ACTORS（只给车道专项用），先 unset 再跑检查"; exit 2
fi
# 选测：SEL_FULL=1 时与不加 --affected 完全相同；否则只跑 SEL_SCENES 与 SEL_CHECKS 选中的部分
SEL_FULL=1; SEL_SCENES=(); SEL_CHECKS=()
if [[ -n $AFFECTED ]]; then
  sel_out=$(python3 "$ENV_DIR/选测.py" "$AFFECTED" --root "$ROOT" --shell) || { print -r -- "选测失败，未运行检查"; exit 2; }
  eval "$sel_out"
fi
want() { (( SEL_FULL )) || (( ${SEL_CHECKS[(Ie)$1]} )); }

print "== 文档与登记"
python3 - "$ROOT" <<'PY' || FAIL=1
import json, re, subprocess, sys
from pathlib import Path
root = Path(sys.argv[1]); bad = []
# 历史只追加：防止合并交付单时把变更记录整页替换成当批条目；分卷＋当前卷连起来与 HEAD 比（规则：文件职责与记录「变更记录分卷」）
tools = root / '03_再刷重制_Godot/07_开发环境'
history = subprocess.run([sys.executable, str(tools / '变更记录分卷.py'), '--check', '--root', str(root)], capture_output=True, text=True)
if history.returncode: bad.append(history.stdout.strip().removeprefix('✗ ') or '变更记录分卷检查失败：' + history.stderr.strip()[-200:])
volumes = '00_项目管理/变更记录卷/'  # 只读分卷：链接与占位检查只扫当前卷
gd = subprocess.run(['git', 'rev-parse', '--path-format=absolute', '--git-dir', '--git-common-dir'], cwd=root, capture_output=True, text=True).stdout.split('\n')
in_worktree = len(gd) > 1 and gd[0] != gd[1]
main_root = Path(gd[1]).parent if in_worktree else root  # worktree 里不入 Git 的本地证据（验证与备份、本地结果）只在主工作区
files = subprocess.run(['git', '-c', 'core.quotePath=false', 'ls-files', '--cached', '--others', '--exclude-standard'],
                       cwd=root, capture_output=True, text=True).stdout.splitlines()
for rel in files:
    p = root / rel
    if not p.is_file() or rel.startswith(volumes):
        continue
    if p.suffix == '.json':
        try: json.loads(p.read_text())
        except Exception as e: bad.append(f'JSON 无效 {rel}: {e}')
    if p.suffix == '.md':
        for m in re.finditer(r'\]\((<[^>]+>|[^)\s]+)\)', p.read_text()):
            ref = m.group(1).strip('<>').split('#', 1)[0]
            if not ref or '://' in ref or ref.startswith('~'):
                continue
            if len(ref) <= 2 and not re.search(r'[/.]', ref):
                continue  # 正文方括号后跟 (a) 之类不是路径（如表格里「变身[萧萧](a)」，唐僧_13 2026-10-26）
            target = Path(ref) if ref.startswith('/') else p.parent / ref
            if not target.exists() and in_worktree and not ref.startswith('/'):
                try: target = main_root / (p.parent / ref).resolve().relative_to(root.resolve())
                except ValueError: pass
            if not target.exists(): bad.append(f'失效链接 {rel} -> {ref}')
dev = json.loads((root / '03_再刷重制_Godot/开发编号.json').read_text())['current']
proj = re.search(r'config/version="([^"]+)"', (root / '03_再刷重制_Godot/01_Godot工程/project.godot').read_text()).group(1)
build = json.loads((root / '03_再刷重制_Godot/01_Godot工程/content/build_info.json').read_text())['developmentVersion']
if not dev == proj == build:
    bad.append(f'开发编号不一致：开发编号.json={dev} project.godot={proj} build_info={build}')
state = json.loads((root / '00_项目管理/当前状态.json').read_text())
source = json.loads((root / '00_项目管理/来源登记.json').read_text())
remake = next(s for s in source['sources'] if s['id'] == 'new_godot_remake')
if state['godot']['developmentVersion'] != dev or remake['developmentVersion'] != dev:
    bad.append('当前状态／来源登记的开发编号与工程不一致')
# 多会话并行（AGENTS.md）：主工作区不应留有未并入的交付单或开发编号占位
if not in_worktree:
    left = [f for f in files if f.startswith('00_项目管理/交付/') and f != '00_项目管理/交付/README.md']
    if left: bad.append('交付单未并入：' + '、'.join(left))
    marker = 'dev.' + '待定'
    exempt = {'AGENTS.md', '00_项目管理/交付/README.md'}
    hits = [f for f in files if f not in exempt and f.endswith(('.md', '.json', '.gd', '.py', '.sh')) and (root / f).is_file()
            and marker in (root / f).read_text(errors='ignore')]
    if hits: bad.append(marker + ' 未替换：' + '、'.join(hits))
# 执行—核查双轨流程：待交叉核查由提交尾注生成，超过 10 批时提示（用户 2026-10-15 由 4 改 10）（不判失败，超限期间仍要能收工修复）
review = subprocess.run([sys.executable, str(tools / '待核查.py'), '--root', str(root), '--limit', '10'], capture_output=True, text=True)
print(review.stdout.rstrip() if review.returncode == 0 else '  ⚠ 待核查清单生成失败：' + review.stderr.strip()[-200:])
for b in bad: print('  ✗ ' + b)
print(f'  ✓ JSON、链接、开发编号（{dev}）' if not bad else f'  共 {len(bad)} 项问题')
sys.exit(1 if bad else 0)
PY
(( FAIL )) && FAIL_ITEMS+=("文档与登记（见上方 == 文档与登记 段）")
# 优化开关的回退支有没有测试设过回退值（tools26，75% 审查 G3）：只警告不挡，已知缺口在 回退开关豁免.json
python3 "$ENV_DIR/回退开关覆盖.py" || true
# mv_oracle 探针登记检查（tools31）：T1000（D572 西游档冻结）起改到 --oracle 手动运行
if (( ORACLE )); then
  if ! python3 "$ENV_DIR/探针登记检查.py"; then FAIL=1; FAIL_ITEMS+=("探针登记（见上方 ✗）"); fi
fi
# 天启篇存档字段都要在存档门面 XTianqiSave 登记（cc/save-rng-facade；新字段绕过门面就报）
if ! python3 "$ENV_DIR/天启篇存档登记.py"; then FAIL=1; FAIL_ITEMS+=("天启篇存档登记（见上方 ✗）"); fi
# 天启篇脚本不许用全局随机（cc/save-rng-facade R1；读档后不该变的随机走 XTianqiRandom）
if ! python3 "$ENV_DIR/随机守卫.py"; then FAIL=1; FAIL_ITEMS+=("随机守卫（见上方 ✗）"); fi

if (( FAIL && ! KEEP_GOING )); then
  print "文档与登记检查失败：先修好再跑（未运行 Godot 测试与其余检查；要照旧全跑加 --keep-going）"
  exit 1
fi

# event_states.json 是同步才生成的产物，新工作树／没同步过的 main 里没有：先补量（缺失才跑，约 10 秒），免得默认整套的 xiyou_event_compare 与事件空绿扫描撞缺文件（审查 41 P2-1；T1000 P2-1 保留默认）
python3 "$ENV_DIR/补跑事件状态探针.py" || FAIL=1
if [[ -n $AFFECTED ]] && (( INCLUDE_XIYOU || XIYOU_ONLY )); then
  print "  · 提示：--affected 按改动选测传点名名单，--include-xiyou / --xiyou-only 对点名名单不起作用（全量请去掉 --affected，或设 XIYOU_INCLUDE_LEGACY_TESTS=1）"
fi
print "== Godot 测试"
(( SEL_FULL )) || TEST_ARGS+=(--reuse)
CLOUD_FALLBACK=0
# 合并沿用车道结果（tools43）：车道交付时测过（本机或云端）、到现在的差异又没波及的场景不再跑；说明写进收尾尾注（合并车道.py 读）
# XIYOU_REUSE_LANE=0 关；拿不准（记录对不上、判不出差异）一律照跑
REUSE_COUNT=0; REUSE_SKIP=()
if [[ -n $AFFECTED ]] && (( ! SEL_FULL && ${#SEL_SCENES} )) && [[ ${XIYOU_REUSE_LANE:-1} != 0 ]]; then
  if reuse_out=$(python3 "$ENV_DIR/沿用车道.py" "$AFFECTED" --root "$ROOT" --godot "$GODOT" --project "$PROJECT" --shell "${SEL_SCENES[@]}"); then
    eval "$reuse_out"
    if (( REUSE_COUNT )); then
      REUSE_SKIP=(${SEL_SCENES:|REUSE_KEEP})
      SEL_SCENES=("${REUSE_KEEP[@]}")
    fi
  else
    print "  ⚠ 沿用车道结果判断失败，选中的场景全部照跑"
  fi
fi
if (( ! SEL_FULL && ${#SEL_SCENES} == 0 )); then
  print "  （选测：没有要跑的 Godot 场景，跳过导入与测试）"
elif (( CLOUD )); then
  # 云端选测：推 HEAD 到 ci/<分支> 触发 GitHub Actions，等结果（汇总里有失败场景）；只测已提交的 HEAD
  print "  （--cloud：选中的 ${#SEL_SCENES} 个场景交给云端，本机不跑 Godot；云端只测已提交的提交，未提交改动自动做成临时快照提交）"
  cloud_head=$(git -C "$ROOT" rev-parse HEAD)
  cloud_run=(python3 "$CLOUD_SCRIPT" run); cloud_mode=affected
  if (( XIYOU_ONLY )); then
    cloud_run+=(--xiyou-only); cloud_mode=xiyou_only; print "  （--cloud --xiyou-only：西游专用场景交给云端 ci-xiyou/<分支>）"
  elif (( CLOUD_FULL )); then
    cloud_run+=(--full); cloud_mode=full
    if (( INCLUDE_XIYOU )); then cloud_run+=(--include-xiyou); cloud_mode=all; print "  （--cloud --include-xiyou 整轮：全部 Godot 场景含西游专用交给云端 ci-all/<分支>）"
    else print "  （--cloud 整轮：启封＋共用 Godot 场景交给云端 ci-full/<分支>）"; fi
  fi
  # 补跑事件状态探针.py 重量了 event_states.json 会留标记：产物变了，不管合并工具怎么设 CHECK_CLOUD_NO_UPLOAD 都要重传（BK2）
  upload_mark="$(git -C "$ROOT" rev-parse --path-format=absolute --git-dir)/xiyou_cloud_upload_needed"
  if [[ -e $upload_mark ]]; then print "  （--cloud：转换产物比云端新（补跑过事件状态探针），重传产物）"
  elif (( ${CHECK_CLOUD_NO_UPLOAD:-0} )); then cloud_run+=(--no-upload); fi
  # 工作区有未提交的手改（合并收尾的 --also、版本号等；只收已跟踪的，新文件要先 git add -N，未跟踪文件不进快照）：云端只认提交，所以把工作区做成临时快照提交（父为 HEAD，不动分支、不动索引），
  # 推到 ci/<分支> 测它，wait 读它的结果；通过后收尾提交的内容与它一致（BK，总装二十五手工做过）
  snap_note="$(git -C "$ROOT" rev-parse --path-format=absolute --git-dir)/xiyou_cloud_snapshot"; rm -f "$snap_note"
  snap_idx=$(mktemp "${TMPDIR:-/tmp}/xiyou_snap_idx.XXXXXX")
  cp "$(git -C "$ROOT" rev-parse --path-format=absolute --git-path index)" "$snap_idx" 2>/dev/null
  snap_tree=$(cd "$ROOT" && GIT_INDEX_FILE=$snap_idx git add -u >/dev/null 2>&1 && GIT_INDEX_FILE=$snap_idx git write-tree 2>/dev/null)
  rm -f "$snap_idx"
  if [[ -n $snap_tree && $snap_tree != $(git -C "$ROOT" rev-parse 'HEAD^{tree}') ]]; then
    snap_head=$(cd "$ROOT" && GIT_AUTHOR_NAME=ci-snapshot GIT_AUTHOR_EMAIL=ci@localhost GIT_COMMITTER_NAME=ci-snapshot GIT_COMMITTER_EMAIL=ci@localhost \
      git commit-tree "$snap_tree" -p HEAD -m "ci snapshot of uncommitted changes")
    if [[ -n $snap_head ]]; then
      print "  （--cloud：工作区有未提交改动，做成临时快照提交 $snap_head[1,9] 推到云端测，不进 main）"
      cloud_head=$snap_head
      print -r -- "$snap_head" > "$snap_note"   # 合并工具收尾提交后据它把云端结果过户给收尾提交（云端选测.py adopt，BK2）
      cloud_run+=(--commit "$snap_head")
    fi
  fi
  (( ${#REUSE_SKIP} )) && cloud_run+=(--skip "${REUSE_SKIP[*]}")
  if ! "${cloud_run[@]}"; then
    bad "云端选测触发失败（网络、权限或额度）；去掉 --cloud 改用本机跑"
  elif python3 "$CLOUD_SCRIPT" wait "$cloud_head" --mode $cloud_mode --timeout ${CHECK_CLOUD_TIMEOUT:-2700}; then
    ok "云端选测通过（$cloud_head[1,9]）"
    rm -f "$upload_mark"
  else
    cloud_rc=$?
    if (( cloud_rc == 124 )); then bad "云端选测超时没有结果（$cloud_head[1,9]）；看 GitHub Actions「云端选测」，或去掉 --cloud 改用本机跑"
    elif (( cloud_rc == 4 || cloud_rc == 5 )); then
      # 任务一个都没启动：不是代码的事，同一批场景改在本机跑（tools29；CHECK_CLOUD_FALLBACK=0 回到判失败）
      if (( cloud_rc == 5 )); then why="GitHub 拒绝启动云端选测：是账单问题（最近付款失败或花费上限不够），不是代码问题；到 GitHub Settings → Billing & plans 处理"
      else why="云端没有启动（多半是本月 GitHub Actions 额度用完），不是代码问题"; fi
      if (( ${CHECK_CLOUD_FALLBACK:-1} )); then
        export CHECK_JOBS=${CHECK_JOBS:-3}
        print "  ⚠ $why（$cloud_head[1,9]）。改用本机跑这 ${#SEL_SCENES} 个场景（CHECK_JOBS=$CHECK_JOBS）"
        CLOUD_FALLBACK=1
      else bad "$why（$cloud_head[1,9]）；去掉 --cloud 改用本机跑选测"; fi
    elif (( cloud_rc == 3 )); then bad "云端运行已结束但没有结果（$cloud_head[1,9]）；看 GitHub Actions「云端选测」，或去掉 --cloud 改用本机跑"
    else bad "云端选测未通过（$cloud_head[1,9]），失败场景见上方汇总"; fi
  fi
fi
if (( (SEL_FULL || ${#SEL_SCENES}) && (! CLOUD || CLOUD_FALLBACK) )); then
# 车道 worktree：补齐带进来的主工作区参照与本分支切片不同批时提示（不判失败，见 参照批次.py）
python3 "$ENV_DIR/参照批次.py" check "$PROJECT/modes/xiyou/generated" || true
# 导入是重进程：先占共用槽（占槽.py），排队心跳经 fd 3 送回本日志
import_out=$(python3 "$ENV_DIR/占槽.py" --label "godot --import" --notice-fd 3 -- perl -e 'alarm 300; exec @ARGV' "$GODOT" --headless --path "$PROJECT" --import 3>&2 2>&1); import_rc=$?
if (( import_rc != 0 )) || print -r -- "$import_out" | grep -qE 'SCRIPT ERROR|^ERROR:'; then
  bad "Godot 导入失败 (rc=$import_rc)"; print -r -- "$import_out" | grep -E 'ERROR|FAIL' | head -8
fi
# 测试并行运行（每个测试独立临时 HOME，互不干扰、不碰真实用户数据）；CHECK_JOBS=1 时逐个运行
# 慢的先跑、各工作树共用并发上限、工程未变时沿用上轮通过结果（--full 强制整轮），见 并行测试.py 文件头
# 先只载工程查一遍语法（语法检查.py，约 10 秒，不占测试槽）：有 Parse Error 就不排测试队列（tools28）；CHECK_SYNTAX=0 跳过这一步
syntax_ok=1
if (( ${CHECK_SYNTAX:-1} )); then
  if python3 "$ENV_DIR/语法检查.py" --root "$ROOT"; then ok "语法检查"; else syntax_ok=0; bad "语法检查不通过（见上方 ✗ 行），未运行 Godot 测试"; fi
fi
failed_file=$(mktemp -t xiyou_check_failed)
if (( ! syntax_ok )); then
  :
elif ! CHECK_FAILED_FILE=$failed_file python3 "$ENV_DIR/并行测试.py" "$GODOT" "$PROJECT" "${TEST_ARGS[@]}" "${SEL_SCENES[@]}"; then
  FAIL=1
  scene_rows=("${(@f)$(<$failed_file)}")
  for row in ${scene_rows:#}; do FAIL_ITEMS+=("Godot 场景 ${row%%$'\t'*}  日志 ${row#*$'\t'}"); done
  (( ${#${scene_rows:#}} )) || FAIL_ITEMS+=("Godot 测试（未写出失败场景，见上方 == Godot 测试 段）")
fi
rm -f "$failed_file"
fi

print "== 参照工具访问守卫"
# 事件对照空绿（八戒 events2，约 4 分钟）：xiyou_event_compare 留在默认整套，空绿扫描照常默认跑，并与下方 guards/tools/content 并行执行（T1000 P2-1）
eg_pid=0; eg_log=""
if want content; then
  eg_log=$(mktemp -t xiyou_empty_green)
  python3 "$ROOT/03_再刷重制_Godot/03_转换工具/事件空绿扫描.py" --check >"$eg_log" 2>&1 &
  eg_pid=$!
fi
want guards && { if node "$ROOT/03_再刷重制_Godot/03_转换工具/mv_oracle/guard_check.cjs"; then ok "MV 文件守卫"; else bad "MV 文件守卫"; fi; }
want guards && { if python3 "$ROOT/03_再刷重制_Godot/03_转换工具/ui_reference/guard_check.py"; then ok "界面参照服务守卫"; else bad "界面参照服务守卫"; fi; }
want tools && { if python3 "$ENV_DIR/测试工作树清理.py" >/dev/null; then ok "工作树清理保护"; else bad "工作树清理保护"; fi; }
want tools && { if python3 "$ENV_DIR/测试参照批次.py" >/dev/null 2>&1; then ok "车道参照与切片同批提示"; else bad "参照批次工具回归失败，单跑 07_开发环境/测试参照批次.py 看详情"; fi; }
want guards && { if python3 "$ENV_DIR/测试导出过滤.py"; then ok "导出包排除测试与参照数据"; else bad "导出过滤没挡住测试或参照数据"; fi; }
# 发行空壳 check（西游包隐藏天启脚本门槛）：T1000（D572 西游档冻结）起改手动（--xiyou-gates 或 CHECK_XIYOU_GATES=1），脚本与特例表保留给 T971
if (( XIYOU_GATES )) && want guards; then
  if python3 "$ENV_DIR/发行空壳.py" check >/dev/null; then ok "发行空壳覆盖西游代码用到的天启篇成员"; else bad "发行空壳缺成员：跑 07_开发环境/发行空壳.py check，照真脚本发行时的行为补 发行空壳特例.json"; fi
fi
want guards && { if python3 "$ENV_DIR/切场景后调用扫描.py" --check; then ok "切场景后不再取视口／场景树（发行版空指针闪退同类）"; else bad "有切场景后还取视口／场景树的写法（发行版会闪退），见上方清单；确认安全的行尾写「# 离树后安全：理由」"; fi; }
want guards && { if python3 "$ENV_DIR/切档缓存登记.py"; then ok "modes/xiyou 静态缓存已纳入切档清理或豁免表（T948）"; else bad "有未登记的静态缓存，见上方 ✗（在 XState.reset_save_caches 清掉或写进 切档缓存豁免.json）"; fi; }
want guards && { if python3 "$ENV_DIR/首领判定扫描.py" >/dev/null; then ok "启封首领判定只走统一函数"; else bad "有地方自己判首领（或白名单过期）：跑 07_开发环境/首领判定扫描.py 看清单，改用 XTianqiCombat.boss_or"; fi; }
want guards && { if python3 "$ENV_DIR/启封用词扫描.py" >/dev/null; then ok "启封用词统一（减益／净化／元素异常）"; else bad "启封玩家可见文字出现旧词（或豁免表过期）：跑 07_开发环境/启封用词扫描.py 看清单"; fi; }
want tools && { if python3 "$ENV_DIR/测试共性验收.py"; then ok "共性参照对照工具保护"; else bad "共性验收工具回归失败"; fi; }
# 共性参照完整性（默认场 xiyou_rules_d3 / event_compare / troop_events / zhenqi 仍依赖 generated/oracle/，耗时 <1 秒，T1000 P3-4 保留默认）
want content && { if python3 "$ROOT/03_再刷重制_Godot/03_转换工具/共性参照验收.py"; then ok "共性参照完整性（尚非Godot实现验收）"; else bad "共性参照缺失或异常"; fi; }
want tools && { if python3 "$ENV_DIR/测试反向验证.py" >/dev/null 2>&1 && python3 "$ENV_DIR/测试合并工具.py"; then ok "新增用例、进度账与合并保护"; else bad "合并工具回归失败"; fi; }
want tools && { if python3 "$ENV_DIR/测试公式程序.py"; then ok "结构化公式编译边界"; else bad "公式编译边界失败"; fi; }
want tools && { if python3 "$ENV_DIR/测试天启篇存档登记.py" >/dev/null 2>&1; then ok "天启篇存档登记检查"; else bad "天启篇存档登记检查回归失败，单跑 07_开发环境/测试天启篇存档登记.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试随机守卫.py" >/dev/null 2>&1; then ok "随机守卫检查"; else bad "随机守卫检查回归失败，单跑 07_开发环境/测试随机守卫.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试状态js翻译.py" >/dev/null 2>&1; then ok "状态效果 js 再翻译整块边界"; else bad "状态 js 翻译边界失败，单跑 07_开发环境/测试状态js翻译.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试转换器写入.py"; then ok "转换器增量写入与中断恢复"; else bad "转换器写入回归失败"; fi; }
want tools && { if python3 "$ENV_DIR/测试资源加密.py" >/dev/null 2>&1; then ok "资源加密工具与发行内容审计"; else bad "资源加密专项回归失败，单跑 07_开发环境/测试资源加密.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试记录工具.py" >/dev/null 2>&1; then ok "变更记录分卷与待核查清单工具"; else bad "记录工具回归失败"; fi; }
want tools && { if python3 "$ENV_DIR/测试云端量数.py" >/dev/null 2>&1; then ok "云端量数（分片、逐位比、只补跑）"; else bad "云端量数回归失败，单跑 07_开发环境/测试云端量数.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试启封数值对账.py" >/dev/null 2>&1; then ok "启封数值对账漏项一节（各查各的表、未豁免数）"; else bad "启封数值对账回归失败，单跑 07_开发环境/测试启封数值对账.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试启封量基准.py" >/dev/null 2>&1; then ok "启封量基准合成（段内插值、难度比、混批拦截）"; else bad "启封量基准回归失败，单跑 07_开发环境/测试启封量基准.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试调怪验场.py" >/dev/null 2>&1; then ok "调怪验场判线（五档过线、各条报警、缺数不出结论）"; else bad "调怪验场回归失败，单跑 07_开发环境/测试调怪验场.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试血量弹性.py" >/dev/null 2>&1; then ok "血量弹性（已知答案的模拟场，判反率、几种骗人的情形）"; else bad "血量弹性回归失败，单跑 07_开发环境/测试血量弹性.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试云端准备.py" && python3 "$ENV_DIR/测试推送重试.py"; then ok "云端导入失败保护、推送重试"; else bad "云端导入保护回归失败"; fi; }
want tools && { if python3 "$ENV_DIR/测试发布补丁.py"; then ok "发布补丁工具（清单、签名、两次提交）"; else bad "发布补丁工具回归失败，单跑 07_开发环境/测试发布补丁.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试生成更新清单.py"; then ok "生成更新清单工具（比对、基线、签名）"; else bad "生成更新清单工具回归失败，单跑 07_开发环境/测试生成更新清单.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试导出冒烟.py" >/dev/null 2>&1; then ok "导出冒烟工具（结果解析与报告）"; else bad "导出冒烟工具回归失败"; fi; }
want tools && { if python3 "$ENV_DIR/测试切场景后调用扫描.py" >/dev/null 2>&1; then ok "切场景后调用扫描工具"; else bad "切场景后调用扫描工具回归失败，单跑 07_开发环境/测试切场景后调用扫描.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试切档缓存登记.py" >/dev/null 2>&1; then ok "切档缓存登记检查工具"; else bad "切档缓存登记检查回归失败，单跑 07_开发环境/测试切档缓存登记.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试首领判定扫描.py" >/dev/null 2>&1; then ok "首领判定扫描工具"; else bad "首领判定扫描工具回归失败，单跑 07_开发环境/测试首领判定扫描.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试启封用词扫描.py" >/dev/null 2>&1; then ok "启封用词扫描工具"; else bad "启封用词扫描工具回归失败，单跑 07_开发环境/测试启封用词扫描.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试临时探针.py" >/dev/null 2>&1; then ok "临时探针车道标签、clone 里 --补齐 转用主工作区脚本"; else bad "临时探针工具回归失败，单跑 07_开发环境/测试临时探针.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试快速补齐.py" >/dev/null 2>&1; then ok "新建工作树 --快速（引擎软链、generated 克隆）"; else bad "快速补齐回归失败，单跑 07_开发环境/测试快速补齐.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试导入超时.py" >/dev/null 2>&1; then ok "补齐整轮重导入走长任务"; else bad "导入超时工具回归失败，单跑 07_开发环境/测试导入超时.py 看详情"; fi; }
want tools && { if python3 "$ROOT/03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py" >/dev/null 2>&1 && python3 "$ROOT/03_再刷重制_Godot/03_转换工具/天启篇数据校验.py" >/dev/null; then ok "天启篇数据表校验（规则自检与回归）"; else bad "天启篇数据表校验失败，单跑 03_转换工具/天启篇数据校验.py 看详情"; fi; }
want tools && { if python3 "$ROOT/03_再刷重制_Godot/03_转换工具/天启篇技能归并生成.py" --check >/dev/null 2>&1; then ok "天启篇技能归并表没过期"; else bad "天启篇技能归并表过期或有错（改了招式要重跑）：python3 03_转换工具/天启篇技能归并生成.py，再加 --check 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试发行入口冒烟.py" >/dev/null 2>&1; then ok "发行入口冒烟安卓分支"; else bad "发行入口冒烟工具回归失败，单跑 07_开发环境/测试发行入口冒烟.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试发行出包.py" >/dev/null 2>&1; then ok "发行出包（发行说明、旧目录、体积表）"; else bad "发行出包工具回归失败，单跑 07_开发环境/测试发行出包.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试发行预设排除检查.py" >/dev/null 2>&1; then ok "发行预设排除检查与出包实跑门禁"; else bad "发行预设排除检查回归失败，单跑 07_开发环境/测试发行预设排除检查.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试玩家资料包.py" >/dev/null 2>&1; then ok "玩家资料包工具"; else bad "玩家资料包工具回归失败，单跑 07_开发环境/测试玩家资料包.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试发行空壳.py" >/dev/null 2>&1; then ok "发行空壳生成"; else bad "发行空壳工具回归失败，单跑 07_开发环境/测试发行空壳.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试Windows实机冒烟.py" >/dev/null 2>&1; then ok "Windows 实机冒烟（假 exe：入口、按键、存档目录）"; else bad "Windows 实机冒烟工具回归失败，单跑 07_开发环境/测试Windows实机冒烟.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试安卓实机冒烟.py" >/dev/null 2>&1; then ok "安卓实机冒烟（假 adb：返回键、新游戏、切后台、崩溃行、不碰真机）"; else bad "安卓实机冒烟工具回归失败，单跑 07_开发环境/测试安卓实机冒烟.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试内容覆盖.py" >/dev/null 2>&1; then ok "内容覆盖检查工具"; else bad "内容覆盖检查工具回归失败"; fi; }
want tools && { if python3 "$ENV_DIR/测试插件备注覆盖.py" >/dev/null 2>&1; then ok "插件备注覆盖工具"; else bad "插件备注覆盖工具回归失败，单跑 07_开发环境/测试插件备注覆盖.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试回退开关覆盖.py" >/dev/null 2>&1; then ok "优化开关回退支覆盖检查"; else bad "回退开关覆盖检查回归失败，单跑 07_开发环境/测试回退开关覆盖.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试量数公共.py" >/dev/null 2>&1; then ok "量数公共脚本（失效锁回收、pgrep -x Godot ≤4、失败即退、基线指纹）"; else bad "量数公共脚本回归失败，单跑 07_开发环境/测试量数公共.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试探针登记检查.py" >/dev/null 2>&1; then ok "探针五乘区检查"; else bad "探针五乘区检查回归失败，单跑 07_开发环境/测试探针登记检查.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试工具回归.py" >/dev/null 2>&1; then ok "工具快速回归门禁（门禁清单与早停）"; else bad "工具快速回归门禁回归失败，单跑 07_开发环境/测试工具回归.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试提交守卫.py" >/dev/null 2>&1; then ok "主工作区 main 提交守卫"; else bad "提交守卫回归失败，单跑 07_开发环境/测试提交守卫.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试交付自检.py" >/dev/null 2>&1; then ok "交付自检与待合看板（只读、试合并、快慢分道）"; else bad "交付自检／待合看板回归失败，单跑 07_开发环境/测试交付自检.py 看详情"; fi; }
want tools && { if python3 "$ENV_DIR/测试长任务停止.py" >/dev/null 2>&1; then ok "长任务只停自己（停止任务.sh、外来 SIGTERM 留痕、按名杀进程守卫）"; else bad "长任务停止回归失败，单跑 07_开发环境/测试长任务停止.py 看详情"; fi; }
# 测试选测满载偶发 1 项失败、单跑复现不了：失败时打出用例名，整份输出留在 本地结果/选测回归/ 当证据（tools22）
if want tools; then
  sel_log=$(mktemp -t xiyou_sel_test)
  if python3 "$ENV_DIR/测试选测.py" >"$sel_log" 2>&1; then
    ok "选测对照与 检查.sh --affected"
  else
    sel_keep=$ROOT/03_再刷重制_Godot/04_验证/本地结果/选测回归/$(date +%Y%m%d_%H%M%S)-$$.log
    mkdir -p "${sel_keep:h}" && cp "$sel_log" "$sel_keep"
    sel_cases=(${(f)"$(sed -n 's/^FAILED_CASE=\([^	]*\).*/\1/p' "$sel_log")"})
    grep '^FAILED_CASE=' "$sel_log" | sed 's/^FAILED_CASE=/    /' | head -5
    bad "选测回归失败：${${(j:、:)sel_cases}:-未打出用例名}；日志 $sel_keep（满载偶发时先单跑 07_开发环境/测试选测.py 对照）"
  fi
  rm -f "$sel_log"
fi
want tools && { if python3 "$ENV_DIR/测试角色同步提速.py" >/dev/null 2>&1; then ok "扩角色同步提速（缓存携带、手动种子隔离、六难度共用并发池）"; else bad "扩角色同步提速回归失败，单跑 07_开发环境/测试角色同步提速.py 看详情"; fi; }
want tools && { es_log=$(mktemp -t es_probe_test); if python3 "$ENV_DIR/测试事件探针分段.py" >"$es_log" 2>&1; then ok "事件探针分段并行（均衡分组、拼回顺序逐字相同）"; else grep -A8 "^FAIL:\|^ERROR:" "$es_log" | head -24 | sed "s/^/    /"; bad "事件探针分段回归失败，单跑 07_开发环境/测试事件探针分段.py 看详情"; fi; rm -f "$es_log"; }
# 内容覆盖（沙僧协助计划第 8 项）：缺素材／无效引用／未翻译不得出现基线外的新问题；修好或接受后 --update-baseline
want content && { if python3 "$ROOT/03_再刷重制_Godot/03_转换工具/内容覆盖检查.py" --check; then ok "内容覆盖（无基线外新问题）"; else bad "内容覆盖出现新问题，见 04_验证/本地结果/内容覆盖/报告.json"; fi; }

# 汇合并行启动的事件对照空绿扫描结果（T1000 P2-1）
if (( eg_pid )); then
  if wait "$eg_pid"; then ok "事件对照空绿（无基线外新增，变体与产物对得上）"
  else cat "$eg_log"; bad "事件对照空绿检查失败，单跑 03_转换工具/事件空绿扫描.py --check 看详情"; fi
  rm -f "$eg_log"
fi

if (( ORACLE )); then
  print "== MV 参照引擎"
  oracle=$ROOT/03_再刷重制_Godot/03_转换工具/mv_oracle
  if [[ -d $oracle/node_modules ]]; then
    res=$(cd "$oracle" && node boot_check.cjs); oracle_rc=$?
    if (( oracle_rc == 0 )) && python3 -c 'import json,sys; d=json.loads(sys.argv[1]); sys.exit(0 if d.get("db") is True and d.get("modulesFailed")==[] and d.get("errors")==[] else 1)' "$res"; then ok "$res" | cut -c1-120; else bad "参照引擎启动异常：$res"; fi
    if want same_source; then
      if python3 "$ROOT/03_再刷重制_Godot/03_转换工具/验证西游来源.py"; then ok "当前西游来源、转换产物、六难度参照同源"; else bad "西游来源/转换/参照不一致"; fi
    fi
  else
    bad "mv_oracle 未安装依赖（在该目录运行 npm install）"
  fi
fi

# 发行包按键冒烟（platform-crash1）：发行模板才有的空指针闪退（11-06 标题按空格/J），调试版测试抓不到；导出一次发行包，默认不跑
if [[ $RELEASE_KEYS == 1 ]]; then
  print "== 发行包按键冒烟"
  if python3 "$ENV_DIR/发行入口冒烟.py" --keys; then ok "发行包入口与按键冒烟"; else bad "发行包入口／按键冒烟失败，见上方 FAIL 行与日志目录"; fi
fi

# 重制期提醒：同源检查（验证西游来源.py）只在 --oracle 下跑。天启篇默认不提示（正式源已永久冻结，同源只在改原版移植逻辑时手动 --oracle 核）
if [[ ${XIYOU_LEGACY_SYNC:-0} == 1 ]] && (( ! ORACLE && ! SEL_FULL && ${SEL_CHECKS[(Ie)same_source]} )); then
  print -r -- "  ⚠ 选测选中了同源检查，但没加 --oracle，未跑（合并车道.sh --affected 会带 --oracle）"
fi

if (( ${#FAIL_ITEMS} )); then
  print -r -- "== 失败项汇总（${#FAIL_ITEMS} 项）"
  for item in "${FAIL_ITEMS[@]}"; do print -r -- "  ✗ $item"; done
fi
print "== Git"
git -C "$ROOT" -c core.quotePath=false status --short | sed 's/^/  /'
if [[ -n $AFFECTED ]] && (( ! SEL_FULL )); then
  (( FAIL == 0 )) && print "选测全部通过（基准 $AFFECTED；当天全量前算「选测已验」）" || print "有失败项，请先处理再提交"
else
  (( FAIL == 0 )) && print "全部通过" || print "有失败项，请先处理再提交"
fi
exit $FAIL
